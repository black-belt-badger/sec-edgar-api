{-# LANGUAGE OverloadedStrings #-}

module DocumentIndexSpec (spec) where

import Control.Monad (forM_, unless)
import Data.Aeson (encode, object, (.=))
import qualified Data.ByteString.Lazy as L
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (decodeUtf8, encodeUtf8)
import Network.HTTP.Client (host, method, path, secure)
import Network.HTTP.Types.Status (status200, status206, status404)
import SEC.Edgar
import SEC.Edgar.Operations
import Test.Hspec (Spec, describe, expectationFailure, it, shouldBe, shouldNotBe, shouldSatisfy)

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
      let req = operationRequest op
      (method req, secure req, host req, path req) `shouldBe`
        ("GET", True, "www.sec.gov", encodeUtf8 (directory issuer <> acc <> "-index.htm"))
      fmap documentUrl (interpretResponse op status200 html) `shouldBe` Right (documentUrl filing)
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
    fmap documentUrl (interpretResponse op status200 (L.fromStrict (encodeUtf8 changed)))
      `shouldBe` Right (Just (prefix <> new <> "-0001.txt"))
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
    let acc = "0000021344-96-000006"
    filing <- row "21344" acc "10-K405" "1996-03-14" ""
    html <- indexBytes acc
    let op = prepareCompleteSubmissionIndex filing
    Right link <- pure (interpretResponse op status200 html)
    completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
    interpretResponse op status206 html `shouldSatisfy` invalid
    interpretResponse (prepareCompleteSubmission link) status200 "truncated" `shouldSatisfy` invalid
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
    readIndex (T.replace "0000017283-01-000271.txt" "0000017283-01-000270.txt" html) `shouldSatisfy` invalid
  where
    invalid (Left (InvalidPayload _)) = True
    invalid _ = False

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
