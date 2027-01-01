{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (forM_, unless)
import Data.Aeson (Value(Object), eitherDecodeStrict', encode, object, withObject, (.:), (.=))
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString.Char8 as BS
import qualified Data.ByteString.Lazy.Char8 as LBS
import Data.Char (ord)
import Data.List (inits, zipWith4)
import Data.Text (Text)
import qualified Data.Text as Text
import System.Environment (getArgs)
import System.Exit (ExitCode(..), die)
import Verification.Quint

-- Use the entire recent object for the payload comparison, including any
-- unexpected columns. Rows must come from the same original column position.
fixtureStates :: [Int] -> Value -> Parser ([Value], [Value])
fixtureStates lengths = withObject "submissions fixture" $ \response -> do
  cik <- response .: "cik"
  filings <- response .: "filings"
  recent <- filings .: "recent"
  numbers <- recent .: "accessionNumber"
  forms <- recent .: "form"
  days <- recent .: "filingDate"
  documents <- recent .: "primaryDocument"
  let actual = map length [numbers, forms, days, documents]
  unless (actual == lengths) $
    fail ("Unexpected column lengths: expected " ++ show lengths ++ ", observed " ++ show actual)
  let issuer = "123" :: Text
      payload = Object (KeyMap.union (KeyMap.fromList
        ["requested" .= issuer, "reported" .= Text.dropWhile (== '0') cik]) recent)
      row :: Int -> (Text, Text, Text, Text) -> Value
      row index (number, form, day, document) =
        let url = [object ["issuer" .= issuer, "number" .= number, "document" .= document]
                  | not (Text.null document)]
        in object ["index" .= index, "number" .= number, "form" .= form, "day" .= day, "url" .= url]
      rows = zipWith row [0..] (zipWith4 (,,,) numbers forms days documents)
      state :: Text -> [Value] -> Value
      state phase prefix = object ["payload" .= payload, "phase" .= phase, "rows" .= prefix]
  pure (map (state "reading") (inits rows) ++ [state "accepted" rows], rows)

traceStates :: Value -> Parser [Value]
traceStates = withObject "trace" $ \trace -> do
  counterexample <- trace .: "counterexample"
  entries <- counterexample .: "state" :: Parser [(Int, Value)]
  pure (map snd entries)

check :: Model -> String -> String -> [String] -> IO Result
check model start step properties = do
  putStrLn ("Checking " ++ start ++ ", " ++ step ++ " against " ++ unwords properties)
  result <- runCheck model (Check start step properties ["-workers","1","-fp","0"])
  case coverage result of
    Just c | generated c > 0 && distinct c > 0 && queued c >= 0 ->
      putStrLn (show (generated c) ++ " states generated, " ++ show (distinct c) ++
                " distinct states found, " ++ show (queued c) ++ " states left on queue.")
    _ -> reject result
  pure result

reject :: Result -> IO a
reject result = die ("Unexpected TLC result (" ++ show (exitCode result) ++ ")\n" ++ BS.unpack (diagnostics result))

replay :: Model -> String -> String -> String -> FilePath -> [Int] -> IO ()
replay model start step property fixture lengths = do
  result <- check model start step [property]
  requireViolation property result
  let path = "examples/responses/submissions-" ++ fixture ++ ".json"
      invalid message = die (path ++ ": " ++ message)
  bytes <- BS.readFile path
  (expected, rows) <- either invalid pure (eitherDecodeStrict' bytes >>= parseEither (fixtureStates lengths))
  trace <- maybe (invalid "missing TLC trace") pure (traceJSON result)
  observed <- either invalid pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  unless (observed == expected) $
    invalid ("Unexpected trace\nExpected " ++ LBS.unpack (encode expected) ++ "\nObserved " ++ LBS.unpack (encode observed))
  putStrLn ("Expected violation of " ++ property ++ " (TLC exit 12)")
  putStrLn (path ++ " lengths " ++ show lengths ++ ", matched " ++ show (length observed) ++ " states")
  LBS.putStrLn ("Accepted rows: " <> encode rows)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> checkSubmissions
    ["--request-response"] -> checkRequestResponse
    ["--cik-ticker"] -> checkCikTicker
    ["--submissions-history"] -> checkSubmissionsHistory
    ["--xbrl"] -> checkXbrl
    ["--document-index"] -> checkDocumentIndex
    ["--complete-submission"] -> checkCompleteSubmission
    _ -> die "Usage: check-submissions [--request-response | --cik-ticker | --submissions-history | --xbrl | --document-index | --complete-submission]"

checkSubmissions :: IO ()
checkSubmissions = withCompiledModel "design/submissions/Submissions.qnt" $ \model -> do
  result <- check model "init" "step" ["issuerMatches","equalLengths","validRows","allOrNothing","sourceOrder","ownDocument"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 55375 37537 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  replay model "sameDayInit" "step" "noSameDay" "same-day" [3,3,3,3]
  replay model "shortInit" "faultyStep" "equalLengths" "misaligned" [3,3,3,2]
  putStrLn "All submissions checks passed"

checkRequestResponse :: IO ()
checkRequestResponse = withCompiledModel "design/request-response/RequestResponse.qnt" $ \model -> do
  result <- check model "init" "step"
    ["requestPrepared", "statusFirst", "jsonClassification", "primaryClassification", "completeClassification"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 216 144 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(trigger, fault, property, input, good, bad) -> do
    trace <- checkViolation model "step" ("no" ++ trigger ++ "Trigger") input good
    faulty <- checkViolation model fault property input bad
    putStrLn ("Reachable " ++ trigger ++ " and rejected " ++ fault ++ " at " ++ property)
    LBS.putStrLn (encode (object ["allowed" .= trace, "faulty" .= faulty]))
  putStrLn "All request/response checks passed"
  where
    controls :: [(String, String, String, (Text, Int, Text), Text, Text)]
    controls =
      [ ("Route", "wrongRoute", "requestPrepared", ("concept-escaped", 0, "request"), "data.sec.gov", "www.sec.gov")
      , ("Precedence", "wrongPrecedence", "statusFirst", ("json", 429, "malformed"), "UnsuccessfulStatus", "InvalidJson")
      , ("UpperBound", "wrongUpperBound", "statusFirst", ("json", 299, "valid"), "Success", "UnsuccessfulStatus")
      , ("Json", "wrongJson", "jsonClassification", ("json", 200, "malformed"), "InvalidJson", "InvalidPayload")
      , ("Primary", "wrongPrimary", "primaryClassification", ("primary", 206, "valid"), "Success", "InvalidPayload")
      , ("CompleteIndex", "wrongCompleteIndex", "completeClassification", ("complete-index", 206, "valid"), "InvalidPayload", "Success")
      , ("CompleteText", "wrongCompleteText", "completeClassification", ("complete-text", 206, "valid"), "InvalidPayload", "Success")
      ]

checkViolation :: Model -> String -> String -> (Text, Int, Text) -> Text -> IO Value
checkViolation model step property (operation, code, body) answer = do
  result <- check model "init" step [property]
  let expectedInput = object ["operation" .= operation, "code" .= code, "body" .= body]
      parseState = withObject "request/response state" $ \fields -> do
        observedInput <- fields .: "input"
        done <- fields .: "done"
        observed <- if body == "request"
          then fields .: "target" >>= withObject "request target" (.: "host")
          else fields .: "result"
        pure (observedInput, done, observed)
  requireViolation property result
  trace <- maybe (reject result) pure (traceJSON result)
  states <- either die pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  observed <- either die pure (traverse (parseEither parseState) states)
  let initial = if body == "request" then "" else "pending"
  case states of
    [_, terminal] | observed == [(expectedInput, False, initial), (expectedInput, True, answer)] ->
      pure terminal
    _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))

requireViolation :: String -> Result -> IO ()
requireViolation property result = do
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ property ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result

type CikTickerResult = (Text, [Int], [Integer])

checkCikTicker :: IO ()
checkCikTicker = withCompiledModel "design/cik-ticker/CikTicker.qnt" $ \model -> do
  result <- check model "init" "step" ["textNormalization", "numericBoundary", "tickerLookup"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 90 60 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(trigger, property, caseId, good, bad) -> do
    let reachability = "no" ++ trigger ++ "Trigger"
        fault = "wrong" ++ trigger
    allowed <- checkCikTickerTrace model "step" reachability caseId good
    faulty <- checkCikTickerTrace model fault property caseId bad
    putStrLn ("Reachable " ++ trigger ++ " and rejected " ++ fault ++ " at " ++ property)
    LBS.putStrLn (encode (object ["allowed" .= allowed, "faulty" .= faulty]))
  putStrLn "All CIK/ticker checks passed"
  where
    controls :: [(String, String, Text, CikTickerResult, CikTickerResult)]
    controls =
      [ ("RawWidth", "textNormalization", "eleven-leading-zero", ("RejectedCik", [], []), rendered "0000000002")
      , ("Suffix", "textNormalization", "suffix-padded", rendered "0001020300", rendered "0001020301")
      , ("NumericMaximum", "numericBoundary", "numeric-maximum", unique 9999999999, invalid)
      , ("FoldZ", "tickerLookup", "ascii-edges", unique 7, ("NoMatch", [], []))
      , ("Prefix", "tickerLookup", "prefix", ("NoMatch", [], []), ambiguous [7,8,9])
      , ("Duplicate", "tickerLookup", "duplicate-cik", unique 7, ambiguous [7,7])
      , ("Distinct", "tickerLookup", "distinct-ciks", ambiguous [7,8], unique 7)
      , ("Malformed", "tickerLookup", "malformed-required", invalid, unique 7)
      ]
    rendered value = ("Cik", map ord value, [])
    unique cik = ("UniqueMatch", [], [cik])
    ambiguous ciks = ("AmbiguousMatch", [], ciks)
    invalid = ("InvalidPayload", [], [])

checkCikTickerTrace :: Model -> String -> String -> Text -> CikTickerResult -> IO Value
checkCikTickerTrace model step property caseId answer = do
  result <- check model "init" step [property]
  requireViolation property result
  trace <- maybe (reject result) pure (traceJSON result)
  states <- either die pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  observed <- either die pure (traverse (parseEither parseState) states)
  case states of
    [_, terminal] | observed == [(caseId, False, ("Pending", [], [])), (caseId, True, answer)] ->
      pure terminal
    _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))
  where
    parseState = withObject "CIK/ticker state" $ \fields -> do
      observedId <- fields .: "id"
      done <- fields .: "done"
      observed <- fields .: "result" >>= withObject "CIK/ticker result" (\output -> do
        issuers <- output .: "ciks" >>= traverse parseCikNumber
        (,,) <$> output .: "kind" <*> output .: "digits" <*> pure issuers)
      pure (observedId, done, observed)
    parseCikNumber = withObject "CIK number" $ \fields ->
      (\billions remainder -> billions * 1000000000 + remainder)
        <$> fields .: "billions" <*> fields .: "remainder"

type HistoryResult = (Text, Text, [Text], [Text], [Text])

checkSubmissionsHistory :: IO ()
checkSubmissionsHistory = withCompiledModel "design/submissions/SubmissionsHistory.qnt" $ \model -> do
  result <- check model "init" "step" ["operationContract"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 99 66 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(start, fault, caseId, operation, good, bad) -> do
    allowed <- checkHistoryTrace model start "step" "unfinished" caseId operation good
    faulty <- checkHistoryTrace model start fault "operationContract" caseId operation bad
    putStrLn ("Reachable " ++ Text.unpack caseId ++ "/" ++ Text.unpack operation ++ " and rejected " ++ fault)
    LBS.putStrLn (encode (object ["allowed" .= allowed, "faulty" .= faulty]))
  putStrLn "All Submissions history checks passed"
  where
    controls :: [(String, String, Text, Text, HistoryResult, HistoryResult)]
    controls =
      [ ("recentInit", "wrongRecent", "files-missing", "recent", recent [], rootError)
      , ("identityInit", "wrongIdentity", "wrong-empty-root", "index", rootError, success root [] [] [])
      , ("recentShapeInit", "wrongRecentShape", "short-recent", "recent", rootError,
          success root (take 2 recentNumbers) ["123", "123"] [])
      , ("arrayInit", "wrongArray", "files-null", "index", rootError, recent [])
      , ("laterInit", "wrongLater", "bad-later", "index", rootError, recent [first])
      , ("nameInit", "wrongName", "foreign-name", "index", rootError, recent [first, older])
      , ("orderInit", "wrongOrder", "duplicates", "index", recent [second, first, second], recent [second, first])
      , ("metadataInit", "wrongMetadata", "metadata", "index", recent [second, first, second], recent [])
      , ("targetInit", "wrongTarget", "echo-match", "historical", historical older "829224",
          historical "CIK0000829224-submissions-001.json" "829224")
      , ("optionalInit", "wrongOptional", "echo-absent", "historical", historical older "829224", refused older)
      , ("echoInit", "wrongEcho", "echo-null", "historical", refused older, historical older "829224")
      , ("historyShapeInit", "wrongHistoryShape", "short-history", "historical", refused older,
          success older ["0000000123-20-000002"] ["829224"] [])
      , ("optionalInit", "wrongUrl", "echo-absent", "historical", historical older "829224", historical older "123")
      ]
    root = "CIK0000000123.json"
    first = "CIK0000000123-submissions-001.json"
    second = "CIK0000000123-submissions-002.json"
    older = "CIK0000829224-submissions-002.json"
    recentNumbers = ["0000000123-24-000002", "0000000123-24-000001", "0000000123-24-000003"]
    recent = success root recentNumbers ["123", "123", ""]
    historical file issuer = success file ["0000000123-20-000002", "0000829224-20-000001"] [issuer, ""] []
    success file numbers issuers names = ("Success", file, numbers, issuers, names)
    rootError = refused root
    refused file = ("InvalidPayload", file, [], [], [])

checkHistoryTrace :: Model -> String -> String -> String -> Text -> Text -> HistoryResult -> IO Value
checkHistoryTrace model start step property caseId operation expected = do
  result <- check model start step [property]
  requireViolation property result
  trace <- maybe (reject result) pure (traceJSON result)
  states <- either die pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  observed <- either die pure (traverse (parseEither parseState) states)
  case states of
    [_, terminal] | observed ==
      [ ((caseId, operation), False, ("Pending", "", [], [], []))
      , ((caseId, operation), True, expected)
      ] -> pure terminal
    _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))
  where
    parseState = withObject "Submissions history state" $ \fields -> do
      c <- fields .: "input" >>= withObject "operation case" (\x -> (,) <$> x .: "id" <*> x .: "operation")
      done <- fields .: "done"
      result <- fields .: "result" >>= withObject "operation result" (\output -> do
        rows <- output .: "rows" >>= traverse (withObject "filing row" (\r -> (,) <$> r .: "number" <*> r .: "issuer"))
        (,,,,) <$> output .: "kind" <*> output .: "filename"
          <*> pure (map fst rows) <*> pure (map snd rows) <*> output .: "names")
      pure (c, done, result)

checkXbrl :: IO ()
checkXbrl = withCompiledModel "design/xbrl/Xbrl.qnt" $ \model -> do
  result <- check model "init" "step" ["operationContract"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 90 60 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(start, fault, caseId, allowedKind, faultyKind) -> do
    (initial, allowed, allowedResult) <- trace model start "step" "unfinished" caseId allowedKind
    (faultInitial, faulty, faultyResult) <- trace model start fault "operationContract" caseId faultyKind
    unless (initial == faultInitial && allowedResult /= faultyResult) $
      die ("Unexpected mutation outcome for " ++ Text.unpack caseId ++ " / " ++ fault)
    putStrLn ("Reachable " ++ Text.unpack caseId ++ " and rejected " ++ fault)
    LBS.putStrLn (encode (object ["allowed" .= allowed, "faulty" .= faulty]))
  putStrLn "All XBRL checks passed"
  where
    controls =
      [ ("conceptCikInit", "wrongCik", "concept-cik", "InvalidPayload", "Success")
      , ("conceptTaxonomyInit", "wrongTaxonomy", "concept-taxonomy", "InvalidPayload", "Success")
      , ("conceptUnitsInit", "wrongDuplicates", "concept-units", "Success", "Success")
      , ("factsGroupsInit", "wrongFacts", "facts-groups", "Success", "Success")
      , ("factsCikInit", "wrongCik", "facts-cik", "InvalidPayload", "Success")
      , ("conceptUnitsInit", "wrongDates", "concept-units", "Success", "Success")
      , ("conceptUnitsInit", "wrongValue", "concept-units", "Success", "Success")
      , ("conceptUnitsInit", "wrongProvenance", "concept-units", "Success", "Success")
      , ("fifthQuarterInit", "wrongQuarter", "CY2024Q5", "InvalidPeriod", "Success")
      , ("trailingInit", "wrongTrailing", "CY2024Q4II", "InvalidPeriod", "Success")
      , ("frameUnitInit", "wrongEcho", "frame-unit", "InvalidPayload", "Success")
      , ("ratioInit", "wrongWire", "frame-ratio-wire", "Success", "Success")
      , ("countInit", "wrongCount", "frame-count", "Success", "Success")
      , ("sharedDateInit", "wrongRows", "frame-shared-date", "Success", "Success")
      ]

    trace model start step property caseId expectedKind = do
      result <- check model start step [property]
      requireViolation property result
      bytes <- maybe (reject result) pure (traceJSON result)
      states <- either die pure (eitherDecodeStrict' bytes >>= parseEither traceStates)
      observed <- either die pure (traverse (parseEither parseState) states)
      case (states, observed) of
        ([initial, terminal], [(before, False, "Pending", _), (after, True, kind, output)])
          | before == caseId && after == caseId && kind == expectedKind ->
            pure (initial, terminal, output)
        _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))

    parseState :: Value -> Parser (Text, Bool, Text, Value)
    parseState = withObject "XBRL state" $ \fields -> do
      output <- fields .: "result"
      kind <- withObject "XBRL result" (.: "kind") output
      (,,,) <$> fields .: "input" <*> fields .: "done" <*> pure kind <*> pure output

checkDocumentIndex :: IO ()
checkDocumentIndex = withCompiledModel "design/document-index/DocumentIndex.qnt" $ \model -> do
  result <- check model "init" "step" ["operationContract"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 171 114 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(start, fault, caseId, good, bad) -> do
    allowed <- trace model start "step" "unfinished" caseId good
    faulty <- trace model start fault "operationContract" caseId bad
    putStrLn ("Reachable " ++ Text.unpack caseId ++ " and rejected " ++ fault)
    LBS.putStrLn (encode (object ["allowed" .= allowed, "faulty" .= faulty]))
  putStrLn "All document index checks passed"
  where
    controls =
      [ ("nonasciiInit", "wrongAscii", "nonascii-accession",
          invalid [], output "Filing" "0000000000-00-00000１" [] [] [])
      , ("correctionInit", "wrongCorrection", "ownership-form",
          subjectFiling subjectRequest ["829224", subjectFolder, "0001.txt"],
          subjectFiling subjectRequest ownerTarget)
      , ("subjectInit", "wrongRequest", "ownership",
          subjectFiling subjectRequest ownerTarget,
          subjectFiling ["17283", subjectFolder, subjectIndex] ownerTarget)
      , ("primaryDuplicateInit", "wrongUniqueness", "primary-duplicate", invalid legacyRequest,
          output "Primary" "0000021344-00-000024" legacyRequest
            ["21344", "000002134400000024", "0000021344-00-000024-0001.txt"] [])
      , ("primaryParticipantInit", "wrongCompanyLink", "primary-company-link", invalid legacyRequest,
          output "Primary" "0000021344-00-000024" legacyRequest
            ["21344", "000002134400000024", "0000021344-00-000024-0001.txt"] [])
      , ("partialInit", "wrongStatus", "complete-partial", invalid flatRequest, flatResult)
      , ("independentInit", "wrongPrimaryDependency", "complete-flat", flatResult, invalid flatRequest)
      , ("completeDuplicateInit", "wrongUniqueness", "complete-duplicate",
          invalid subjectRequest, subjectComplete [9, 5, 7, 1])
      , ("wideInit", "wrongWidth", "size-wide", invalid subjectRequest, subjectComplete [1])
      , ("headingsInit", "wrongUniqueness", "primary-two-headings", invalid subjectRequest,
          output "Primary" "0000017283-01-000271" subjectRequest ownerTarget [])
      , ("encodingInit", "wrongEncoding", "complete-bad-utf8", invalid subjectRequest, subjectComplete [9, 5, 7, 1])
      , ("zeroInit", "wrongZero", "size-zero", invalid subjectRequest, subjectComplete [0])
      ]
    subjectFolder = "000001728301000271"
    subjectIndex = "0000017283-01-000271-index.htm"
    subjectRequest = ["829224", subjectFolder, subjectIndex]
    ownerTarget = ["17283", subjectFolder, "0000017283-01-000271-0001.txt"]
    legacyRequest = ["21344", "000002134400000024", "0000021344-00-000024-index.htm"]
    flatRequest = ["21344", "000002134496000006", "0000021344-96-000006-index.htm"]
    flatResult = output "Complete" "0000021344-96-000006" flatRequest
      ["21344", "0000021344-96-000006.txt"] [5, 2, 8, 0, 1, 3]
    subjectFiling request target = output "Filing" "0000017283-01-000271" request target []
    subjectComplete = output "Complete" "0000017283-01-000271" subjectRequest
      ["17283", subjectFolder, "0000017283-01-000271.txt"]
    invalid request = output "InvalidPayload" "" request [] []

    output :: Text -> Text -> [Text] -> [Text] -> [Int] -> Value
    output kind number request target digits = object
      ["kind" .= kind, "accession" .= number, "request" .= request, "target" .= target, "size" .= digits]

    trace :: Model -> String -> String -> String -> Text -> Value -> IO Value
    trace model start next property caseId expected = do
      result <- check model start next [property]
      requireViolation property result
      bytes <- maybe (reject result) pure (traceJSON result)
      states <- either die pure (eitherDecodeStrict' bytes >>= parseEither traceStates)
      observed <- either die pure (traverse (parseEither parseState) states)
      case (states, observed) of
        ([_, terminal], [(before, False, initial), (after, True, final)])
          | before == caseId && after == caseId
            && initial == output "Pending" "" [] [] [] && final == expected -> pure terminal
        _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))

    parseState :: Value -> Parser (Text, Bool, Value)
    parseState = withObject "document index state" $ \fields ->
      (,,) <$> fields .: "input" <*> fields .: "done" <*> fields .: "result"

checkCompleteSubmission :: IO ()
checkCompleteSubmission = withCompiledModel "design/complete-submission/CompleteSubmission.qnt" $ \model -> do
  result <- check model "init" "step" ["operationContract"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 78 52 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  forM_ controls $ \(start, fault, caseId, good, bad) -> do
    unless (good /= bad) $ die ("Indistinguishable complete-submission control: " ++ fault)
    allowed <- trace model start "step" "unfinished" caseId good
    faulty <- trace model start fault "operationContract" caseId bad
    putStrLn ("Reachable " ++ Text.unpack caseId ++ " (unfinished) and rejected " ++ fault ++
              " (operationContract), both TLC exit 12")
    LBS.putStrLn (encode (object ["allowed" .= allowed, "faulty" .= faulty]))
  putStrLn "All complete submission checks passed"
  where
    controls :: [(String, String, Text, Value, Value)]
    controls =
      [ ("statusInit", "wrongStatus", "fetch-status", output "UnsuccessfulStatus" "404" [] [] [], incomplete)
      , ("partialInit", "wrongPartial", "fetch-partial", incomplete, original)
      , ("sizeInit", "wrongSize", "fetch-short", incomplete, bytes flat flat flat "count-one" "space-fill-short")
      , ("documentInit", "wrongDocument", "fetch-document", invalid "unexpected SEC-DOCUMENT accession",
          bytes foreignAcc flat flat "count-one" "space-fill")
      , ("headerInit", "wrongHeader", "fetch-header", invalid "missing SEC-HEADER",
          bytes flat foreignAcc flat "count-one" "space-fill")
      , ("accessionInit", "wrongAccession", "fetch-accession", invalid "unexpected header accession",
          bytes flat flat foreignAcc "count-one" "space-fill")
      , ("positiveInit", "wrongPositive", "fetch-count", invalid "decimal field out of range",
          bytes flat flat flat "count-zero" "space-fill")
      , ("opaqueInit", "wrongEnumeration", "fetch-opaque", original, invalid "expected DOCUMENT or end of submission")
      , ("countInit", "wrongCount", "parse-count-long", refused "document count mismatch", parsed [a, b] [])
      , ("orderInit", "wrongOrder", "parse-order", parsed [a, b] [], parsed [b, a] [])
      , ("duplicateInit", "wrongDuplicate", "parse-duplicate", refused "duplicate sequence", parsed [a, a] [])
      , ("laterInit", "wrongLater", "parse-unclosed-text", refused "ambiguous TEXT boundary", parsed [a] [])
      , ("sliceInit", "wrongWrapped", "slice-exact", parsed [a, b] [b],
          parsed [normalized 7 [], normalized 3 optional] [normalized 3 optional])
      , ("sliceInit", "wrongPayload", "slice-exact", parsed [a, b] [b],
          parsed [withPage 7 [], withPage 3 optional] [withPage 3 optional])
      , ("gapInit", "wrongGap", "slice-gap", parsed [a, b] [], parsed [a, b] [a])
      , ("trailerInit", "wrongTrailer", "slice-signed-no-end", refused "unexpected submission trailer", parsed [a] [a])
      ]

    flat = "0000021344-96-000006"
    foreignAcc = "0000021344-96-000007"
    original = bytes flat flat flat "count-one" "space-fill"
    incomplete = invalid "incomplete submission response"
    bytes doc hdr reported count fill = output "Bytes" "" [doc, hdr, reported, count, "opaque-00-ff", fill] [] []
    invalid message = output "InvalidPayload" message [] [] []
    refused message = output "Left" message [] [] []
    parsed = output "Parsed" "" []

    a = document 7 [] "indent-end-document-crlf" payload
    b = document 3 optional "indent-end-document-crlf" payload
    normalized n fields = document n fields "end-document-lf" payload
    withPage n fields = document n fields "indent-end-document-crlf" (payload ++ page)
    optional = ["filename-lf", "description-lf"]
    payload = ["opaque-ff-crlf", "nul-lf", "dash-lf"]
    page = ["blank-lf", "page-lf"]

    document :: Int -> [Text] -> Text -> [Text] -> Value
    document n fields ending text = object
      [ "sequence" .= n, "form" .= ("EX-10" :: Text)
      , "filename" .= ["ex.txt" :: Text | "filename-lf" `elem` fields]
      , "description" .= ["Second exhibit" :: Text | "description-lf" `elem` fields]
      , "wrapped" .= (["document-crlf", "ex-10-lf", "sequence-" <> Text.pack (show n) <> "-lf"] ++
                      fields ++ ["text-crlf"] ++ payload ++ ["indent-end-text-crlf"] ++ page ++ [ending])
      , "payload" .= text
      ]

    output :: Text -> Text -> [Text] -> [Value] -> [Value] -> Value
    output kind diagnostic body docs selected = object
      ["kind" .= kind, "diagnostic" .= diagnostic, "body" .= body, "documents" .= docs, "selected" .= selected]

    trace :: Model -> String -> String -> String -> Text -> Value -> IO Value
    trace model start next property caseId expected = do
      result <- check model start next [property]
      requireViolation property result
      bytesJSON <- maybe (reject result) pure (traceJSON result)
      states <- either die pure (eitherDecodeStrict' bytesJSON >>= parseEither traceStates)
      observed <- either die pure (traverse (parseEither parseState) states)
      case (states, observed) of
        ([_, terminal], [(before, False, initial), (after, True, final)])
          | before == caseId && after == caseId
            && initial == output "Pending" "" [] [] [] && final == expected -> pure terminal
        _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))

    parseState :: Value -> Parser (Text, Bool, Value)
    parseState = withObject "complete submission state" $ \fields ->
      (,,) <$> fields .: "input" <*> fields .: "done" <*> fields .: "result"
