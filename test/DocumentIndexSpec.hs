{-# LANGUAGE OverloadedStrings #-}

module DocumentIndexSpec (spec) where

import Control.Exception (ErrorCall(..), evaluate, throw)
import Control.Monad (forM_, unless, (>=>))
import Data.Aeson (encode, object, (.=))
import Data.ByteString (ByteString)
import qualified Data.ByteString.Lazy as L
import qualified Data.ByteString.Lazy.Char8 as LC
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)
import Network.HTTP.Client (Request, host, method, path, port, queryString, requestHeaders, secure)
import Network.HTTP.Types.Header (hUserAgent)
import Network.HTTP.Types.Status (Status, mkStatus, status200, status206, status404)
import SEC.Edgar
import SEC.Edgar.Operations
import SEC.Edgar.Submission (parseSubmission)
import Test.Hspec (Spec, context, describe, errorCall, expectationFailure, it, shouldBe, shouldNotBe, shouldReturn, shouldSatisfy, shouldThrow)

-- Issuer, accession, form, filing date and archive owner from the ledger.
cases :: [(Text, Text, Text, Text, Text)]
cases =
  [ ("21344","0000021344-00-000024","10-Q","2000-07-27","21344")
  , ("51143","0001005477-00-005771","10-Q","2000-08-14","51143")
  , ("789019","0001032210-00-500038","10-Q","2000-11-14","789019")
  , ("320193","0000950144-01-000951","SC 13G/A","2001-01-10","320193")
  , ("829224","0000017283-01-000271","SC 13G/A","2001-02-12","17283")
  ]

spec :: Spec
spec = describe "legacy primary documents" $ do
  forM_ cases $ \(issuer, acc, typ, date, owner) ->
    let witness = if issuer == "829224" then "[ownership] [primary-owner] " else ""
    in it (witness <> "matches the recorded sequence-1 index href for " <> T.unpack acc) $ do
      filing <- row issuer acc typ date "0001.txt"
      html <- indexBytes acc
      let directory cik = "/Archives/edgar/data/" <> cik <> "/" <> T.filter (/= '-') acc <> "/"
          old = directory issuer <> "0001.txt"
          target = directory owner <> acc <> "-0001.txt"
      old `shouldNotBe` target
      documentUrl filing `shouldBe` Just ("https://www.sec.gov" <> target)
      Just op <- pure (preparePrimaryDocumentIndex filing)
      expectArchiveGet (encodeUtf8 (directory issuer <> acc <> "-index.htm")) (operationRequest op)
      forM_ [status200, status206] $ \status ->
        fmap (\f -> (accession f, documentUrl f)) (interpretResponse op status html)
          `shouldBe` Right (acc, documentUrl filing)
      interpretResponse op status404 html `shouldBe` Left (UnsuccessfulStatus status404)
  context "shared filing index envelope" $ do
    let header = "<div id=\"secNum\">"
        table = "summary=\"Document Format Files\""
        columns = "<th scope=\"col\">Size</th>"
        ambiguous part = "missing or ambiguous filing index " <> part
        faults =
          [ ("no-accession", replaceIndex header "<div>", ambiguous "accession header")
          , ("two-accessions", replaceIndex header (header <> "</div>" <> header), ambiguous "accession header")
          , ("no-table", replaceIndex table "", ambiguous "document table")
          , ("two-tables", replaceIndex "</table>" ("</table><table " <> table <> "></table>"), ambiguous "document table")
          , ("no-headings", replaceIndex "<th " "<td " >=> replaceIndex "</th>" "</td>", ambiguous "column header")
          , ("two-headings", replaceIndex columns (columns <> "</tr><tr>" <> columns), ambiguous "column header")
          , ("wrong-columns", replaceIndex columns "<th>Length</th>", "unexpected index columns")
          , ("bad-utf8", pure . L.cons 255, "invalid filing index encoding")
          ]
    forM_ faults $ \(label, change, reason) -> do
      let acc = "0000017283-01-000271"
          check op expected = do
            bytes <- indexBytes acc
            interpretResponse op status200 bytes `shouldBe` Right expected
            bad <- change bytes
            bad `shouldNotBe` bytes
            interpretResponse op status200 bad `shouldBe` Left (InvalidPayload reason)
          subject = row "829224" acc "SC 13G/A" "2001-02-12" "0001.txt"
      it ("primary-" <> label) $ do
        filing <- subject
        Just op <- pure (preparePrimaryDocumentIndex filing)
        check op filing
      it ("complete-" <> label) $ do
        op <- prepareCompleteSubmissionIndex <$> subject
        bytes <- indexBytes acc
        Right link <- pure (interpretResponse op status200 bytes)
        completeSubmissionUrl link `shouldBe`
          "https://www.sec.gov/Archives/edgar/data/17283/000001728301000271/0000017283-01-000271.txt"
        check op link
  context "requires a unique matching sequence, document, accession and issuer" $ do
    let acc = "0000021344-00-000024"
        mutations =
          [ ("primary-no-sequence", ">1</td>", ">8</td>")
          , ("primary-duplicate", ">2</td>", ">1</td>")
          , ("primary-form", ">10-Q</td>", ">EX-99</td>")
          , ("primary-label", ">0001.txt</a>", ">unrelated</a>")
          , ("primary-anchor", ">0001.txt</a>", "></a>0001.txt")
          , ("primary-header", "</strong> " <> acc, "</strong> 0000021344-00-000023")
          , ("primary-company-link", "CIK=0000021344&amp;action=getcompany", "CIK=0000000007&amp;action=getcompany")
          , ("primary-company-display", "0000021344 (see all", "0000000007 (see all")
          , ("primary-participant", "/data/21344/", "/data/7/")
          , ("primary-folder", "000002134400000024/", "000002134400000023/")
          , ("primary-filename", "000024-0001.txt", "000024-0002.txt")
          , ("primary-unprefixed-mismatch", "000024-0001.txt", "000024.txt")
          ]
    forM_ mutations $ \(label, before, after) ->
      it label $ do
        (op, bytes) <- primaryIndexFixture
        expectArchiveGet "/Archives/edgar/data/21344/000002134400000024/0000021344-00-000024-index.htm"
          (operationRequest op)
        html <- replaceIndex before after bytes
        let observed = interpretResponse op status200 html
        case label of
          "primary-company-link" -> observed `shouldBe` Left (InvalidPayload "issuer missing from filing index")
          _ | label == "primary-duplicate" || label == "primary-no-sequence" ->
                observed `shouldBe` Left (InvalidPayload "missing or ambiguous filing index sequence 1")
            | otherwise -> observed `shouldSatisfy` invalid
  context "resolves a new accession only with matching index evidence" $ do
    let old = "0000021344-00-000024"
        new = "0000021344-00-000025"
        directory = "/Archives/edgar/data/21344/000002134400000025/"
        prefix = "https://www.sec.gov" <> directory
    forM_ [("primary-prefixed", new <> "-0001.txt"), ("primary-plain", "0001.txt")] $
      \(label, filename) -> it label $ do
        filing <- row "21344" new "10-Q" "2000-07-27" "0001.txt"
        documentUrl filing `shouldBe` Just (prefix <> "0001.txt")
        Just op <- pure (preparePrimaryDocumentIndex filing)
        expectArchiveGet (encodeUtf8 (directory <> new <> "-index.htm")) (operationRequest op)
        html <- indexBytes old
          >>= replaceIndex "000002134400000024" "000002134400000025"
          >>= replaceIndex old new
          >>= replaceIndex (new <> "-0001.txt") filename
        fmap (\f -> (accession f, documentUrl f)) (interpretResponse op status200 html)
          `shouldBe` Right (new, Just (prefix <> filename))
  context "uses the recorded owner only for the matching issuer, accession, form and primary" $ do
    let acc = "0000017283-01-000271"
        nearby = "0000017283-01-000272"
        directory issuer number = "/Archives/edgar/data/" <> issuer <> "/" <> T.filter (/= '-') number <> "/"
    forM_ [("ownership-accession", "829224", nearby, "SC 13G/A", "0001.txt"),
           ("ownership-form", "829224", acc, "SC 13G", "0001.txt"),
           ("ownership-name", "829224", acc, "SC 13G/A", "other.txt"),
           ("ownership-issuer", "123", acc, "SC 13G/A", "0001.txt")] $
      \(label, issuer, number, typ, name) -> it label $ do
        filing <- row issuer number typ "2001-02-12" name
        accession filing `shouldBe` number
        documentUrl filing `shouldBe` Just ("https://www.sec.gov" <> directory issuer number <> name)
        if name == "0001.txt"
          then do
            Just op <- pure (preparePrimaryDocumentIndex filing)
            expectArchiveGet (encodeUtf8 (directory issuer number <> number <> "-index.htm")) (operationRequest op)
          else fmap (const ()) (preparePrimaryDocumentIndex filing) `shouldBe` Nothing
  context "preserves ordinary, nested and blank primary names" $ do
    let proxy = "0001032210-99-001374"
        prefix = "https://www.sec.gov/Archives/edgar/data/789019/000103221099001374/"
    forM_ [("ordinary", proxy <> "-d1.html"), ("nested", "nested/file.htm")] $ \(label, name) ->
      it label $ do
        filing <- row "789019" proxy "DEF 14A" "1999-09-28" name
        accession filing `shouldBe` proxy
        documentUrl filing `shouldBe` Just (prefix <> name)
        fmap (const ()) (preparePrimaryDocumentIndex filing) `shouldBe` Nothing
    it "keeps the recorded blank Starbucks filing" $ do
      blank <- row "829224" "0000887557-96-000023" "10-K" "1996-12-26" ""
      documentUrl blank `shouldBe` Nothing
      fmap (const ()) (preparePrimaryDocumentIndex blank) `shouldBe` Nothing
  it "[complete-flat] resolves the advertised flat link with a blank primary" $ do
    (op, html) <- completeIndexFixture
    expectArchiveGet "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm"
      (operationRequest op)
    Right link <- pure (interpretResponse op status200 html)
    completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
    adjacent <- replaceIndex ">528013</td>" ">528014</td>" html
    Right other <- pure (interpretResponse op status200 adjacent)
    completeSubmissionUrl other `shouldBe` completeSubmissionUrl link
    other `shouldNotBe` link
  context "complete submission fetch from the recorded flat index" $ do
    let name = "0000021344-96-000006"
        other = "0000021344-96-000007"
        bytes = completeBytes
        incomplete = Left (InvalidPayload "incomplete submission response")
    it "[fetch-opaque] prepares the advertised GET and returns exact bytes before enumeration" $ do
      (op, html) <- completeIndexFixture
      expectArchiveGet "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm"
        (operationRequest op)
      Right link <- pure (interpretResponse op status200 html)
      completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
      interpretResponse op status206 html `shouldSatisfy` invalid
      let download = prepareCompleteSubmission link
      expectArchiveGet "/Archives/edgar/data/21344/0000021344-96-000006.txt" (operationRequest download)
      interpretResponse download status200 bytes `shouldBe` Right bytes
      interpretResponse download (mkStatus 200 "Custom reason") bytes `shouldBe` Right bytes
      parseSubmission (decodeUtf8 (L.toStrict name)) bytes `shouldBe` Left "expected DOCUMENT or end of submission"
    it "[fetch-status] classifies 404 without forcing the body" $ do
      download <- completeTextFixture
      interpretResponse download status404 "truncated" `shouldBe` Left (UnsuccessfulStatus status404)
      let message = "404 forced the response body"
          body = throw (ErrorCall message) :: L.ByteString
      evaluate body `shouldThrow` errorCall message
      interpretResponse download status404 body
        `shouldBe` Left (UnsuccessfulStatus status404)
    forM_ [ ("[fetch-partial] rejects 206 at exact length", status206, bytes)
          , ("[fetch-short] rejects one byte below the indexed length", status200, L.take 528012 bytes)
          , ("[fetch-long] rejects one byte above the indexed length", status200, bytes <> " ")
          ] $ \(label, status, supplied) ->
      it label $ do
        download <- completeTextFixture
        interpretResponse download status supplied `shouldBe` incomplete
    forM_ [ ("[fetch-document] rejects a different SEC-DOCUMENT accession",
              completeHeader other name name "1", "unexpected SEC-DOCUMENT accession")
          , ("[fetch-header] rejects a different SEC-HEADER accession",
              completeHeader name other name "1", "missing SEC-HEADER")
          , ("[fetch-accession] rejects a different reported accession",
              completeHeader name name other "1", "unexpected header accession")
          , ("[fetch-count] rejects zero public documents", completeHeader name name name "0",
              "decimal field out of range")
          ] $ \(label, prefix, diagnostic) ->
      it label $ do
        download <- completeTextFixture
        interpretResponse download status200 (withIndexedLength prefix)
          `shouldBe` Left (InvalidPayload diagnostic)
  it "[complete-partial] rejects a complete-index response with HTTP 206" $ do
    (op, html) <- completeIndexFixture
    interpretResponse op status206 html `shouldBe` Left (InvalidPayload "incomplete filing index")
  context "checks the complete-text row and advertised participant for a subject filing" $ do
    let acc = "0000017283-01-000271"
        subjectIndex name = do
          filing <- row "829224" acc "SC 13G/A" "2001-02-12" name
          let op = prepareCompleteSubmissionIndex filing
          expectArchiveGet "/Archives/edgar/data/829224/000001728301000271/0000017283-01-000271-index.htm"
            (operationRequest op)
          bytes <- indexBytes acc
          pure (op, bytes)
        nestedUrl = "https://www.sec.gov/Archives/edgar/data/17283/000001728301000271/0000017283-01-000271.txt"
    it "[complete-nested] uses the advertised participant folder" $ do
      (op, html) <- subjectIndex "0001.txt"
      fmap completeSubmissionUrl (interpretResponse op status200 html) `shouldBe` Right nestedUrl
    let incomplete = "<tr><td></td><td>Complete submission text file</td><td></td><td></td></tr></table>"
        mutations =
          [ ("malformed competing row", "</table>", incomplete)
          , ("complete-duplicate", "Complete submission files archive", "Complete submission text file")
          , ("complete-participant", "/data/17283/", "/data/99999/")
          , ("misbound company link", "0000017283 (see all", "0000017284 (see all")
          , ("complete-header", "</strong> " <> acc, "</strong> 0000017283-01-000270")
          , ("complete-filename", "0000017283-01-000271.txt", "0000017283-01-000270.txt")
          ]
    forM_ mutations $ \(label, before, after) ->
      it label $ do
        (op, bytes) <- subjectIndex ""
        html <- replaceIndex before after bytes
        let observed = interpretResponse op status200 html
        if label == "complete-duplicate"
          then observed `shouldBe` Left (InvalidPayload "missing or ambiguous filing index complete submission row")
          else observed `shouldSatisfy` invalid
    it "[complete-missing] rejects an index without the complete row" $ do
      (op, bytes) <- subjectIndex ""
      html <- replaceIndex "Complete submission text file" "Other file" bytes
      interpretResponse op status200 html
        `shouldBe` Left (InvalidPayload "missing or ambiguous filing index complete submission row")
    let readSize size = do
          (op, bytes) <- subjectIndex ""
          T.count ">9571</td>" (decodeUtf8 (L.toStrict bytes)) `shouldBe` 1
          html <- replaceIndex ">9571</td>" (">" <> size <> "</td>") bytes
          pure (interpretResponse op status200 html)
    it "[size-one] accepts a size of one" $ do
      fmap (fmap completeSubmissionUrl) (readSize "1") `shouldReturn` Right nestedUrl
    it "[size-max] binds all nineteen decimal digits" $ do
      Right smallest <- readSize "1"
      Right largest <- readSize (T.replicate 19 "9")
      Right preceding <- readSize (T.replicate 18 "9" <> "8")
      completeSubmissionUrl largest `shouldBe` nestedUrl
      smallest `shouldNotBe` largest
      preceding `shouldNotBe` largest
    it "[size-padded] binds the same size as its unpadded spelling" $ do
      Right smallest <- readSize "1"
      readSize "0001" `shouldReturn` Right smallest
    forM_ [("size-empty", ""), ("size-zero", "0"), ("padded zero", "000"),
           ("negative", "-1"), ("fraction", "1.5"), ("internal space", "1 5"),
           ("size-nonascii", "１"), ("size-wide", T.replicate 19 "0" <> "1")] $
      \(label, size) -> it label $
        readSize size `shouldReturn` Left (InvalidPayload "unexpected complete submission path or size")

  describe "Pass 3 archive requests" $ do
    it "primary-index" $ do
      (op, _) <- primaryIndexFixture
      expectArchiveGet "/Archives/edgar/data/21344/000002134400000024/0000021344-00-000024-index.htm"
        (operationRequest op)
    it "complete-index" $ do
      (op, _) <- completeIndexFixture
      expectArchiveGet "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm"
        (operationRequest op)
    it "complete-text" $ do
      op <- completeTextFixture
      expectArchiveGet "/Archives/edgar/data/21344/0000021344-96-000006.txt" (operationRequest op)
  describe "Pass 3 archive responses" $
    forM_ [(199, False), (200, True), (206, True), (299, True), (300, False), (429, False)] $
      \(code, accepted) -> context (show (code :: Int)) $ do
        let status = mkStatus code "Pass 3 replay"
            primaryUrl = Just "https://www.sec.gov/Archives/edgar/data/21344/000002134400000024/0000021344-00-000024-0001.txt"
            completeUrl = "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
        it "primary / valid" $ do
          (op, html) <- primaryIndexFixture
          checkArchiveCase accepted status (Just primaryUrl) (documentUrl <$> interpretResponse op status html)
        it "primary / schema" $ do
          (op, _) <- primaryIndexFixture
          checkArchiveCase accepted status Nothing (interpretResponse op status "<html></html>")
        it "complete-index / valid" $ do
          (op, html) <- completeIndexFixture
          let expected = if code == 200 then Just completeUrl else Nothing
          checkArchiveCase accepted status expected (completeSubmissionUrl <$> interpretResponse op status html)
        it "complete-index / schema" $ do
          (op, _) <- completeIndexFixture
          checkArchiveCase accepted status Nothing (interpretResponse op status "<html></html>")
        it "complete-text / valid" $ do
          op <- completeTextFixture
          let expected = if code == 200 then Just completeBytes else Nothing
          checkArchiveCase accepted status expected (interpretResponse op status completeBytes)
        it "complete-text / schema" $ do
          op <- completeTextFixture
          checkArchiveCase accepted status Nothing (interpretResponse op status (L.take 528012 completeBytes))
  where
    invalid (Left (InvalidPayload _)) = True
    invalid _ = False

checkArchiveCase :: (Eq a, Show a) => Bool -> Status -> Maybe a -> Either OperationError a -> IO ()
checkArchiveCase accepted status expected observed
  | not accepted = observed `shouldBe` Left (UnsuccessfulStatus status)
  | Just value <- expected = observed `shouldBe` Right value
  | otherwise = observed `shouldSatisfy` invalidPayload
  where
    invalidPayload (Left (InvalidPayload _)) = True
    invalidPayload _ = False

primaryIndexFixture :: IO (Operation Filing, L.ByteString)
primaryIndexFixture = do
  let acc = "0000021344-00-000024"
  filing <- row "21344" acc "10-Q" "2000-07-27" "0001.txt"
  Just op <- pure (preparePrimaryDocumentIndex filing)
  html <- indexBytes acc
  pure (op, html)

completeIndexFixture :: IO (Operation CompleteSubmissionLink, L.ByteString)
completeIndexFixture = do
  let acc = "0000021344-96-000006"
  filing <- row "21344" acc "10-K405" "1996-03-14" ""
  accession filing `shouldBe` acc
  documentUrl filing `shouldBe` Nothing
  html <- indexBytes acc
  pure (prepareCompleteSubmissionIndex filing, html)

completeTextFixture :: IO (Operation L.ByteString)
completeTextFixture = do
  (op, html) <- completeIndexFixture
  Right link <- pure (interpretResponse op status200 html)
  pure (prepareCompleteSubmission link)

completeHeader :: L.ByteString -> L.ByteString -> L.ByteString -> L.ByteString -> L.ByteString
completeHeader document headerName reported count =
  "<SEC-DOCUMENT>" <> document <> ".txt\r\n" <>
  "<SEC-HEADER>" <> headerName <> ".hdr.sgml\nACCESSION NUMBER: " <> reported <>
  "\nPUBLIC DOCUMENT COUNT: " <> count <> "\n</SEC-HEADER>\n"

withIndexedLength :: L.ByteString -> L.ByteString
withIndexedLength prefix =
  -- Use the recorded index size, with opaque bytes after a valid header.
  prefix <> "\0\xff" <> LC.replicate (528013 - L.length prefix - 2) ' '

completeBytes :: L.ByteString
completeBytes = withIndexedLength (completeHeader name name name "1")
  where name = "0000021344-96-000006"

expectArchiveGet :: ByteString -> Request -> IO ()
expectArchiveGet route request = do
  (method request, secure request, host request, port request, path request, queryString request)
    `shouldBe` ("GET", True, "www.sec.gov", 443, route, "")
  lookup hUserAgent (requestHeaders request) `shouldBe` Nothing

indexBytes :: Text -> IO L.ByteString
indexBytes acc = L.readFile ("test/fixtures/filing-index/" <> T.unpack acc <> ".htm")

replaceIndex :: Text -> Text -> L.ByteString -> IO L.ByteString
replaceIndex before after bytes = do
  let html = decodeUtf8 (L.toStrict bytes)
  unless (before `T.isInfixOf` html) (expectationFailure "fixture mutation missed")
  pure (L.fromStrict (encodeUtf8 (T.replace before after html)))

row :: Text -> Text -> Text -> Text -> Text -> IO Filing
row issuer acc typ date name = do
  Just cik <- pure (parseCik issuer)
  let cols = object ["accessionNumber" .= [acc], "form" .= [typ],
                     "filingDate" .= [date], "primaryDocument" .= [name]]
      payload = encode (object ["cik" .= issuer, "filings" .= object ["recent" .= cols]])
  Right [filing] <- pure (interpretResponse (prepareSubmissions cik) status200 payload)
  pure filing
