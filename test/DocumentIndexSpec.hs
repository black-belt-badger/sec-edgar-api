{-# LANGUAGE OverloadedStrings #-}

module DocumentIndexSpec (spec) where

import Control.Monad (forM_, unless)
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
import Test.Hspec (Spec, context, describe, expectationFailure, it, shouldBe, shouldNotBe, shouldSatisfy)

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
    it ("matches the recorded sequence-1 index href for " <> T.unpack acc) $ do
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
        fmap documentUrl (interpretResponse op status html) `shouldBe` Right (documentUrl filing)
      interpretResponse op status404 html `shouldBe` Left (UnsuccessfulStatus status404)
  it "requires a unique matching sequence, document, accession and issuer" $ do
    let acc = "0000021344-00-000024"
    filing <- row "21344" acc "10-Q" "2000-07-27" "0001.txt"
    Just op <- pure (preparePrimaryDocumentIndex filing)
    html <- decodeUtf8 . L.toStrict <$> indexBytes acc
    let reject before after = do
          unless (before `T.isInfixOf` html) (expectationFailure "fixture mutation missed")
          interpretResponse op status200 (L.fromStrict (encodeUtf8 (T.replace before after html)))
            `shouldSatisfy` invalid
    reject ">1</td>" ">8</td>"
    reject ">2</td>" ">1</td>"
    reject ">10-Q</td>" ">EX-99</td>"
    reject ">0001.txt</a>" ">unrelated</a>"
    reject ">0001.txt</a>" "></a>0001.txt"
    reject ("</strong> " <> acc) "</strong> 0000021344-00-000023"
    reject "0000021344 (see all" "0000000007 (see all"
    reject "/data/21344/" "/data/7/"
    reject "000002134400000024/" "000002134400000023/"
    reject "000024-0001.txt" "000024-0002.txt"
    reject "000024-0001.txt" "000024.txt"
  it "resolves a new accession only with matching index evidence" $ do
    let old = "0000021344-00-000024"
        new = "0000021344-00-000025"
    filing <- row "21344" new "10-Q" "2000-07-27" "0001.txt"
    let prefix = "https://www.sec.gov/Archives/edgar/data/21344/000002134400000025/"
    documentUrl filing `shouldBe` Just (prefix <> "0001.txt")
    Just op <- pure (preparePrimaryDocumentIndex filing)
    html <- decodeUtf8 . L.toStrict <$> indexBytes old
    let changed = T.replace "000002134400000024" "000002134400000025" (T.replace old new html)
        readIndex = fmap documentUrl . interpretResponse op status200 . L.fromStrict . encodeUtf8
    readIndex changed `shouldBe` Right (Just (prefix <> new <> "-0001.txt"))
    readIndex (T.replace (new <> "-0001.txt") "0001.txt" changed)
      `shouldBe` Right (Just (prefix <> "0001.txt"))
  it "uses the recorded owner only for the matching issuer, accession, form and primary" $ do
    let acc = "0000017283-01-000271"
        nearby = "0000017283-01-000272"
        ordinary issuer number name = Just ("https://www.sec.gov/Archives/edgar/data/" <>
          issuer <> "/" <> T.filter (/= '-') number <> "/" <> name)
    forM_ [("829224", nearby, "SC 13G/A", "0001.txt"),
           ("829224", acc, "SC 13G", "0001.txt"),
           ("829224", acc, "SC 13G/A", "other.txt"),
           ("123", acc, "SC 13G/A", "0001.txt")] $ \(issuer, number, typ, name) -> do
      filing <- row issuer number typ "2001-02-12" name
      documentUrl filing `shouldBe` ordinary issuer number name
  it "preserves the named Microsoft proxy, a nested name and the blank Starbucks filing" $ do
    let proxy = "0001032210-99-001374"
        filename = proxy <> "-d1.html"
        prefix = "https://www.sec.gov/Archives/edgar/data/789019/000103221099001374/"
    forM_ [filename, "nested/file.htm"] $ \name -> do
      filing <- row "789019" proxy "DEF 14A" "1999-09-28" name
      documentUrl filing `shouldBe` Just (prefix <> name)
      fmap (const ()) (preparePrimaryDocumentIndex filing) `shouldBe` Nothing
    blank <- row "829224" "0000887557-96-000023" "10-K" "1996-12-26" ""
    documentUrl blank `shouldBe` Nothing
    fmap (const ()) (preparePrimaryDocumentIndex blank) `shouldBe` Nothing
  it "resolves the advertised flat complete text for a filing with an empty primary name" $ do
    (op, html) <- completeIndexFixture
    expectArchiveGet "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm"
      (operationRequest op)
    Right link <- pure (interpretResponse op status200 html)
    completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
    interpretResponse op status206 html `shouldSatisfy` invalid
    let download = prepareCompleteSubmission link
        name = "0000021344-96-000006"
        other = "0000021344-96-000007"
        bytes = completeBytes
        incomplete = Left (InvalidPayload "incomplete submission response")
    expectArchiveGet "/Archives/edgar/data/21344/0000021344-96-000006.txt" (operationRequest download)
    interpretResponse download status200 bytes `shouldBe` Right bytes
    interpretResponse download (mkStatus 200 "Custom reason") bytes `shouldBe` Right bytes
    parseSubmission (decodeUtf8 (L.toStrict name)) bytes `shouldBe` Left "expected DOCUMENT or end of submission"
    interpretResponse download status404 "truncated"
      `shouldBe` Left (UnsuccessfulStatus status404)
    interpretResponse download status206 bytes `shouldBe` incomplete
    interpretResponse download status200 (L.take 528012 bytes) `shouldBe` incomplete
    interpretResponse download status200 (bytes <> " ") `shouldBe` incomplete
    forM_ [(completeHeader other name name "1", "unexpected SEC-DOCUMENT accession"),
           (completeHeader name other name "1", "missing SEC-HEADER"),
           (completeHeader name name other "1", "unexpected header accession"),
           (completeHeader name name name "0", "decimal field out of range")] $ \(prefix, diagnostic) ->
      interpretResponse download status200 (withIndexedLength prefix)
        `shouldBe` Left (InvalidPayload diagnostic)
  it "checks the complete-text row and advertised participant for a subject filing" $ do
    let acc = "0000017283-01-000271"
    filing <- row "829224" acc "SC 13G/A" "2001-02-12" "0001.txt"
    html <- decodeUtf8 . L.toStrict <$> indexBytes acc
    let op = prepareCompleteSubmissionIndex filing
        readIndex = interpretResponse op status200 . L.fromStrict . encodeUtf8
    Right link <- pure (readIndex html)
    completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/17283/000001728301000271/0000017283-01-000271.txt"
    let incomplete = "<tr><td></td><td>Complete submission text file</td><td></td><td></td></tr></table>"
    readIndex (T.replace "</table>" incomplete html) `shouldSatisfy` invalid
    readIndex (T.replace "Complete submission files archive" "Complete submission text file" html) `shouldSatisfy` invalid
    readIndex (T.replace "/data/17283/" "/data/99999/" html) `shouldSatisfy` invalid
    readIndex (T.replace "0000017283 (see all" "0000017284 (see all" html) `shouldSatisfy` invalid
    readIndex (T.replace ("</strong> " <> acc) "</strong> 0000017283-01-000270" html) `shouldSatisfy` invalid
    readIndex (T.replace "0000017283-01-000271.txt" "0000017283-01-000270.txt" html) `shouldSatisfy` invalid
    readIndex (T.replace "Complete submission text file" "Other file" html)
      `shouldBe` Left (InvalidPayload "missing or ambiguous filing index complete submission row")
  it "binds a positive decimal size of at most nineteen digits to the index link" $ do
    let acc = "0000017283-01-000271"
    filing <- row "829224" acc "SC 13G/A" "2001-02-12" ""
    html <- decodeUtf8 . L.toStrict <$> indexBytes acc
    let readSize size = interpretResponse (prepareCompleteSubmissionIndex filing) status200
          (L.fromStrict (encodeUtf8 (T.replace ">9571</td>" (">" <> size <> "</td>") html)))
    T.count ">9571</td>" html `shouldBe` 1
    Right smallest <- pure (readSize "1")
    Right largest <- pure (readSize (T.replicate 19 "9"))
    completeSubmissionUrl smallest `shouldBe` completeSubmissionUrl largest
    smallest `shouldNotBe` largest
    readSize "0001" `shouldBe` Right smallest
    forM_ ["", "0", "000", "-1", "1.5", "1 5", "１", T.replicate 19 "0" <> "1"] $ \size ->
      readSize size `shouldBe` Left (InvalidPayload "unexpected complete submission path or size")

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

row :: Text -> Text -> Text -> Text -> Text -> IO Filing
row issuer acc typ date name = do
  Just cik <- pure (parseCik issuer)
  let cols = object ["accessionNumber" .= [acc], "form" .= [typ],
                     "filingDate" .= [date], "primaryDocument" .= [name]]
      payload = encode (object ["cik" .= issuer, "filings" .= object ["recent" .= cols]])
  Right [filing] <- pure (interpretResponse (prepareSubmissions cik) status200 payload)
  pure filing
