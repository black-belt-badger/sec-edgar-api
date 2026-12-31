{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (forM_, unless)
import Data.Aeson (Value(Object), eitherDecodeStrict', encode, object, withObject, (.:), (.=))
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString.Char8 as BS
import qualified Data.ByteString.Lazy.Char8 as LBS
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
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ property ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result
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
    _ -> die "Usage: check-submissions [--request-response]"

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
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
      expectedInput = object ["operation" .= operation, "code" .= code, "body" .= body]
      parseState = withObject "request/response state" $ \fields -> do
        observedInput <- fields .: "input"
        done <- fields .: "done"
        observed <- if body == "request"
          then fields .: "target" >>= withObject "request target" (.: "host")
          else fields .: "result"
        pure (observedInput, done, observed)
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ property ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result
  trace <- maybe (reject result) pure (traceJSON result)
  states <- either die pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  observed <- either die pure (traverse (parseEither parseState) states)
  let initial = if body == "request" then "" else "pending"
  case states of
    [_, terminal] | observed == [(expectedInput, False, initial), (expectedInput, True, answer)] ->
      pure terminal
    _ -> die ("Unexpected " ++ property ++ " trace: " ++ LBS.unpack (encode states))
