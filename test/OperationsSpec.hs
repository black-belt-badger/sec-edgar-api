{-# LANGUAGE OverloadedStrings #-}

module OperationsSpec (spec) where

import Control.Monad (forM_)
import Data.Aeson (Value(..), eitherDecode, encode, object, toJSON, (.=))
import qualified Data.Aeson.KeyMap as KeyMap
import Data.ByteString (ByteString)
import qualified Data.ByteString.Lazy.Char8 as Bytes
import Data.List (isInfixOf, sort)
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import Data.Scientific (scientific)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (encodeUtf8)
import Data.Time.Calendar (Day, fromGregorian)
import EdgarData
  ( annualReport2024, conceptExample, factsExample, frameSource, framesExample
  , submissionsExample, tickerExample
  )
import Network.HTTP.Client (Request, host, method, path, port, queryString, requestHeaders, secure)
import Network.HTTP.Types.Header (hUserAgent)
import Network.HTTP.Types.Status (Status, mkStatus, status200, status206, status404, status429)
import SEC.Edgar (Cik, Filing, accession, documentUrl, filedOn, form, parseCik, renderCik)
import SEC.Edgar.Operations
import qualified SubmissionHistory as History
import Test.Hspec
import Test.QuickCheck (forAll, ioProperty, property, shuffle)

spec :: Spec
spec = do
  describe "company ticker table" $ do
    it "runs the documented example and resolves SBUX to its issuer and padded CIK" $ do
      bytes <- fixture "company_tickers.json"
      let (request, result) = tickerExample status200 bytes
      expectGet "www.sec.gov" "/files/company_tickers.json" request
      Just cik <- pure (parseCik "829224")
      result `shouldBe` Right (UniqueMatch (Issuer cik "SBUX" "STARBUCKS CORP"))
      renderCik cik `shouldBe` "0000829224"
    it "folds ASCII case, preserves punctuation and counts distinct CIKs" $ do
      table <- decoded prepareTickerTable (tickerRows collision)
      lookupTicker "BrK.B" table `shouldSatisfy` isCollision
      lookupTicker "brk" table `shouldBe` NoMatch
      lookupTicker "brk-b" table `shouldSatisfy` isUnique
      lookupTicker "ä" table `shouldBe` NoMatch
      lookupTicker "Ä" table `shouldSatisfy` isUnique
      lookupTicker " BRK.B" table `shouldBe` NoMatch
    it "folds A and Z inside a symbol while preserving adjacent punctuation and non-ASCII" $ do
      table <- decoded prepareTickerTable (tickerRows tickerEdgeRows)
      Just cik <- pure (parseCik "7")
      lookupTicker "@az[Ä" table `shouldBe` UniqueMatch (Issuer cik "@AZ[Ä" "Issuer")
      mapM_ (\ticker -> lookupTicker ticker table `shouldBe` NoMatch)
        ["`az[Ä", "@az{Ä", "@az[ä"]
    it "finds a unique filer when duplicate rows all have the same CIK" $ do
      table <- decoded prepareTickerTable $ tickerRows
        ["\"17\":{\"cik_str\":8,\"ticker\":\"ABC\",\"title\":\"First\"}"
        ,"\"9\":{\"cik_str\":8,\"ticker\":\"abc\",\"title\":\"Second\"}"]
      observeTicker (lookupTicker "abc" table) `shouldBe` ("UniqueMatch", ["0000000008"])
    it "returns the same collision candidates regardless of object-key order" $ property $
      forAll (shuffle collision) $ \rows ->
        let lookupIn = fmap (lookupTicker "BrK.B") .
              interpretResponse prepareTickerTable status200 . tickerRows
        in lookupIn rows == lookupIn collision && either (const False) isCollision (lookupIn rows)
    it "rejects the whole table when a required row is malformed" $
      interpretResponse prepareTickerTable status200 (tickerRows
        ["\"1\":{\"cik_str\":7,\"ticker\":\"A\",\"title\":\"A\"}"
        ,"\"7\":{\"cik_str\":1.5,\"ticker\":\"B\",\"title\":\"B\"}"])
        `shouldSatisfy` isInvalidPayload

    it "accepts the numeric CIK endpoints and rejects integers outside them" $ do
      let tickerWithCik value = tickerRows
            ["\"7\":{\"cik_str\":" <> value <> ",\"ticker\":\"A\",\"title\":\"A\"}"]
      mapM_ (\(value, expected) -> do
        table <- decoded prepareTickerTable (tickerWithCik value)
        case lookupTicker "A" table of
          UniqueMatch issuer -> renderCik (issuerCik issuer) `shouldBe` expected
          _ -> expectationFailure "expected one ticker issuer")
        [("1", "0000000001"), ("9999999999", "9999999999")]
      mapM_ (\value ->
        interpretResponse prepareTickerTable status200 (tickerWithCik value)
          `shouldSatisfy` isInvalidPayload)
        ["-1", "0", "10000000000"]

  describe "Pass 3 CIK numeric ticker rows" $
    forM_
      [ ("numeric-negative", "-1", refusedCatalogue)
      , ("numeric-zero", "0", refusedCatalogue)
      , ("numeric-minimum", "1", ("UniqueMatch", ["0000000001"]))
      , ("numeric-maximum", "9999999999", ("UniqueMatch", ["9999999999"]))
      , ("numeric-overflow", "10000000000", refusedCatalogue)
      ] $ \(caseId, value, expected) ->
        it caseId $ expectTickerCase
          ["\"7\":{\"cik_str\":" <> value <> ",\"ticker\":\"A\",\"title\":\"A\"}"] "a" expected

  describe "Pass 3 ticker lookup" $
    forM_
      [ ("empty-catalogue", [], "brk.b", ("NoMatch", []))
      , ("ascii-edges", tickerEdgeRows, "@az[Ä", ("UniqueMatch", ["0000000007"]))
      , ("punctuation-before-a", tickerEdgeRows, "`az[Ä", ("NoMatch", []))
      , ("punctuation-after-z", tickerEdgeRows, "@az{Ä", ("NoMatch", []))
      , ("non-ascii-case", tickerEdgeRows, "@az[ä", ("NoMatch", []))
      , ("punctuation-key", brkRows, "brk-b", ("UniqueMatch", ["0000000009"]))
      , ("prefix", brkRows, "brk", ("NoMatch", []))
      , ("leading-space", brkRows, " brk.b", ("NoMatch", []))
      , ("trailing-space", brkRows, "brk.b ", ("NoMatch", []))
      , ("duplicate-cik", [brkDotRow, brkDuplicateRow], "brk.b", ("UniqueMatch", ["0000000007"]))
      , ("distinct-ciks", brkRows, "BrK.b", ("AmbiguousMatch", ["0000000007", "0000000008"]))
      , ("malformed-required", [brkDotRow, "\"2\":{\"cik_str\":8,\"ticker\":\"B\"}"], "brk.b", refusedCatalogue)
      ] $ \(caseId, rows, query, expected) ->
        it caseId $ expectTickerCase rows query expected

  describe "submissions" $ do
    it "runs the documented example with the lookup CIK and locates the 2024 10-K" $ do
      cik <- starbucksCik
      bytes <- fixture "submissions.json"
      let (request, result) = submissionsExample cik status200 bytes
      expectGet "data.sec.gov" "/submissions/CIK0000829224.json" request
      filings <- requireRight result
      Just report <- pure (annualReport2024 filings)
      accession report `shouldBe` "0000829224-24-000057"
      documentUrl report `shouldBe` Just
        "https://www.sec.gov/Archives/edgar/data/829224/000082922424000057/sbux-20240929.htm"
    it "keeps same-day rows in source order with the amendment and its document" $ do
      Just cik <- pure (parseCik "123")
      bytes <- fixture "submissions-same-day.json"
      filings <- requireRight (snd (submissionsExample cik status200 bytes))
      let day = fromGregorian 2024 11 20
          row f = (accession f, form f, filedOn f, documentUrl f)
      map row filings `shouldBe`
        [ ("0000000123-24-000002", "10-K/A", day,
           Just "https://www.sec.gov/Archives/edgar/data/123/000000012324000002/amended.htm")
        , ("0000000123-24-000001", "10-K", day,
           Just "https://www.sec.gov/Archives/edgar/data/123/000000012324000001/annual.htm")
        , ("0000000123-24-000003", "8-K", day, Nothing)
        ]
    it "keeps repeated filings at their original positions" $ do
      cik <- starbucksCik
      filings <- decoded (prepareSubmissions cik) (submissions
        ["[\"0000829224-24-000057\",\"0000829224-24-000001\",\"0000829224-24-000057\"]",
         "[\"10-K/A\",\"8-K\",\"10-K/A\"]", "[\"2024-11-20\",\"2024-11-19\",\"2024-11-20\"]",
         "[\"amended.htm\",\"\",\"amended.htm\"]"])
      [first, second, repeated] <- pure filings
      map accession filings `shouldBe` ["0000829224-24-000057", "0000829224-24-000001", "0000829224-24-000057"]
      map form [first, second] `shouldBe` ["10-K/A", "8-K"]
      repeated `shouldBe` first
    it "rejects a short document column even after two complete rows" $ do
      Just cik <- pure (parseCik "123")
      bytes <- fixture "submissions-misaligned.json"
      snd (submissionsExample cik status200 bytes)
        `shouldSatisfy` invalidPayloadContaining "recent filing columns have different lengths"
    it "reports an invalid accession in the prefix before a later length mismatch" $ do
      cik <- starbucksCik
      let columns = ["[\"invalid\",\"0000829224-24-000057\"]", "[\"10-K\",\"8-K\"]",
                     "[\"2024-11-20\",\"2024-11-19\"]", "[\"\"]"]
      interpretResponse (prepareSubmissions cik) status200 (submissions columns)
        `shouldSatisfy` invalidPayloadContaining "invalid accession number"
    it "accepts four empty columns only for the requested issuer" $ do
      cik <- starbucksCik
      let empty = submissions (replicate 4 "[]")
      decoded (prepareSubmissions cik) empty `shouldReturn` []
      interpretResponse (prepareSubmissions chipotleCik) status200 empty
        `shouldSatisfy` invalidPayloadContaining "unexpected filer CIK"
    describe "two complete rows" $ do
      let decode cik numbers documents = interpretResponse (prepareSubmissions cik) status200 $
            submissions [numbers, "[\"10-K/A\",\"10-K\"]", "[\"2024-11-20\",\"2024-11-19\"]", documents]
          valid = "[\"0000000123-24-000002\",\"0000000123-24-000001\"]"
      it "rejects the whole response when the second accession or document is invalid" $ do
        cik <- starbucksCik
        decode cik "[\"0000000123-24-000002\",\"invalid\"]" "[\"amended.htm\",\"\"]"
          `shouldSatisfy` invalidPayloadContaining "invalid accession number"
        decode cik valid "[\"amended.htm\",\"../elsewhere\"]"
          `shouldSatisfy` invalidPayloadContaining "invalid archive document path"
      it "uses the requested CIK for both URLs even when the accession prefix differs" $ do
        cik <- starbucksCik
        filings <- requireRight (decode cik valid "[\"amended.htm\",\"annual.htm\"]")
        map (\f -> (filedOn f, documentUrl f)) filings `shouldBe`
          [ (fromGregorian 2024 11 20,
             Just "https://www.sec.gov/Archives/edgar/data/829224/000000012324000002/amended.htm")
          , (fromGregorian 2024 11 19,
             Just "https://www.sec.gov/Archives/edgar/data/829224/000000012324000001/annual.htm")
          ]
    it "retains a filing with an empty primary document" $ do
      cik <- starbucksCik
      let columns = ["[\"0000829224-24-000057\"]", "[\"10-K\"]", "[\"2024-11-20\"]", "[\"\"]"]
      filings <- decoded (prepareSubmissions cik) (submissions columns)
      map documentUrl filings `shouldBe` [Nothing]
    context "requires three ASCII accession fields of widths ten, two and six even for blank primaries" $ do
      let decode cik number = interpretResponse (prepareSubmissions cik) status200 $
            submissions [Bytes.fromStrict (encodeUtf8 ("[\"" <> number <> "\"]")),
                         "[\"10-K\"]", "[\"2024-11-20\"]", "[\"\"]"]
      it "blank" $ do
        cik <- starbucksCik
        filings <- requireRight (decode cik "0000000000-00-000000")
        map (\f -> (accession f, documentUrl f)) filings `shouldBe` [("0000000000-00-000000", Nothing)]
        map (fmap (const ()) . preparePrimaryDocumentIndex) filings `shouldBe` [Nothing]
      mapM_ (\(label, number) -> it label $ do
        cik <- starbucksCik
        decode cik number `shouldSatisfy` invalidPayloadContaining "invalid accession number")
        [("short-prefix", "000000000-00-000000"), ("short-year", "0000000000-0-000000"),
         ("short-serial", "0000000000-00-00000"), ("extra-field", "0000000000-00-000000-0"),
         ("letter", "0000000000-00-00000a"), ("nonascii-accession", "0000000000-00-00000１")]
    it "rejects any unequal consumed column length" $ do
      cik <- starbucksCik
      let columns = ["[\"0000829224-24-000057\"]", "[\"10-K\"]", "[\"2024-11-20\"]", "[\"\"]"]
      mapM_ (\i -> do
        let short = take i columns ++ ["[]"] ++ drop (i + 1) columns
        interpretResponse (prepareSubmissions cik) status200 (submissions short)
          `shouldSatisfy` isInvalidPayload) [0 .. 3]
    it "accepts nested document names and rejects unsafe archive paths" $ do
      cik <- starbucksCik
      let payload document = submissions
            ["[\"0000829224-24-000057\"]", "[\"4\"]", "[\"2024-11-20\"]", document]
          decode = interpretResponse (prepareSubmissions cik) status200 . payload
      filings <- requireRight (decode "[\"xslF345X05/owner.xml\"]")
      map documentUrl filings `shouldBe`
        [Just "https://www.sec.gov/Archives/edgar/data/829224/000082922424000057/xslF345X05/owner.xml"]
      mapM_ (\document -> decode document `shouldSatisfy` invalidPayloadContaining "invalid archive document path")
        ["[\"../elsewhere\"]", "[\"a%2fb\"]", "[\"/elsewhere\"]", "[\"https://other.invalid/doc\"]",
         "[\"nested//file.htm\"]", "[\"nested/./file.htm\"]", "[\"nested/\"]", "[\"nested/file name.htm\"]"]
    it "[invalid-segment] rejects a parent segment in the primary name" $ do
      Just cik <- pure (parseCik "789019")
      let payload = "{\"cik\":789019,\"filings\":{\"recent\":{" <>
            "\"accessionNumber\":[\"0001032210-99-001374\"],\"form\":[\"DEF 14A\"]," <>
            "\"filingDate\":[\"1999-09-28\"],\"primaryDocument\":[\"../elsewhere\"]}}}"
      interpretResponse (prepareSubmissions cik) status200 payload
        `shouldSatisfy` invalidPayloadContaining "invalid archive document path"
    it "rejects an echoed CIK for a different filer" $ do
      bytes <- fixture "submissions.json"
      interpretResponse (prepareSubmissions chipotleCik) status200 bytes
        `shouldSatisfy` invalidPayloadContaining "unexpected filer CIK"
    it "reports the tutorial's unsuccessful status before parsing a plain-text body" $ do
      cik <- starbucksCik
      snd (submissionsExample cik status429 "Too many requests")
        `shouldBe` Left (UnsuccessfulStatus status429)

  describe "submissions history" $ do
    it "finds the missing accession only in the second advertised file" $ do
      cik <- starbucksCik
      root <- fixture "submissions-history.json"
      recent <- decoded (prepareSubmissions cik) root
      map accession recent `shouldBe` ["0000829224-25-000114", "0000829224-24-000057"]
      expectGet "data.sec.gov" "/submissions/CIK0000829224.json"
        (operationRequest (prepareSubmissionsIndex cik))
      index <- History.indexExample cik
      indexRecent index `shouldBe` recent
      [first, second] <- pure (indexFiles index)
      expectGet "data.sec.gov" "/submissions/CIK0000829224-submissions-001.json"
        (operationRequest (prepareHistoricalFile first))
      expectGet "data.sec.gov" "/submissions/CIK0000829224-submissions-002.json"
        (operationRequest (prepareHistoricalFile second))
      earlier <- History.fileExample first
      map accession earlier `shouldBe` ["0000829224-23-000001"]
      oldest <- History.fileExample second
      map accession oldest `shouldBe` ["0000000123-20-000002", "0000829224-20-000001"]
      map form oldest `shouldBe` ["10-K/A", "10-K"]
      map documentUrl oldest `shouldBe`
        [Just "https://www.sec.gov/Archives/edgar/data/829224/000000012320000002/amended.htm", Nothing]
      columns <- fixture "CIK0000829224-submissions-002.json"
      interpretResponse (prepareSubmissions cik) status200 columns
        `shouldSatisfy` invalidPayloadContaining "cik"
    it "returns the recent rows with no advertised files" $ do
      cik <- starbucksCik
      index <- decoded (prepareSubmissionsIndex cik) (historyRoot [])
      indexFiles index `shouldBe` []
      map accession (indexRecent index) `shouldBe` ["0000829224-24-000057"]
    let valid = "CIK0000829224-submissions-001.json"
        names = [valid, "CIK0000829224-submissions-002.json", valid]
    it "preserves descriptor order and repetitions" $ property $
      forAll (shuffle names) $ \order -> ioProperty $ do
        cik <- starbucksCik
        index <- decoded (prepareSubmissionsIndex cik) (historyRoot order)
        pure (map historicalFileName (indexFiles index) == order)
    it "requires the root issuer and an explicit file list" $ do
      cik <- starbucksCik
      bytes <- fixture "submissions.json"
      index <- decoded (prepareSubmissionsIndex cik) bytes
      map historicalFileName (indexFiles index) `shouldBe` [valid]
      interpretResponse (prepareSubmissionsIndex chipotleCik) status200 bytes
        `shouldSatisfy` invalidPayloadContaining "unexpected filer CIK"
      interpretResponse (prepareSubmissionsIndex cik) status200 (submissions (replicate 4 "[]"))
        `shouldSatisfy` isInvalidPayload
    it "ignores absent or malformed files for recent decoding and requires an array for the index" $ do
      cik <- starbucksCik
      let recentRoot = submissions ["[\"0000829224-24-000057\"]", "[\"10-K\"]",
                                    "[\"2024-11-20\"]", "[\"\"]"]
          withFiles files = Bytes.take (Bytes.length recentRoot - 2) recentRoot <>
            ",\"files\":" <> files <> "}}"
      mapM_ (\root -> do
        rows <- decoded (prepareSubmissions cik) root
        map accession rows `shouldBe` ["0000829224-24-000057"]
        interpretResponse (prepareSubmissionsIndex cik) status200 root
          `shouldSatisfy` isInvalidPayload)
        (recentRoot : map withFiles ["null", "{}", "[{\"name\":\"CIK0000829224-submissions-001.json\"},{}]"])
    it "rejects the entire index on a bad later name without changing recent-only decoding" $ do
      cik <- starbucksCik
      mapM_ (\name -> do
        let root = historyRoot [valid, name]
        interpretResponse (prepareSubmissionsIndex cik) status200 root
          `shouldSatisfy` invalidPayloadContaining "filename"
        rows <- decoded (prepareSubmissions cik) root
        map accession rows `shouldBe` ["0000829224-24-000057"])
        ["CIK0001058090-submissions-001.json", "CIK829224-submissions-001.json", "",
         "../" <> valid, "https://other.invalid/" <> valid, valid <> "?x", valid <> "#x",
         "CIK0000829224-submissions-1.json", "CIK0000829224-submissions-００１.json",
         "CIK0000829224-submissions-%2f.json", "CIK0000829224-submissions-../.json"]
    it "rejects a missing, malformed, misaligned or contradictory second response" $ do
      cik <- starbucksCik
      index <- History.indexExample cik
      [_, second] <- pure (indexFiles index)
      let respond = interpretResponse (prepareHistoricalFile second)
      respond status404 "not found" `shouldBe` Left (UnsuccessfulStatus status404)
      respond status200 "{" `shouldSatisfy` isInvalidJson
      short <- fixture "submissions-history-short.json"
      respond status200 short `shouldSatisfy` invalidPayloadContaining "historical filing columns have different lengths"
      columns <- fixture "CIK0000829224-submissions-002.json"
      withoutEcho <- requireRight (respond status200 columns)
      respond status200 ("{\"cik\":\"0000829224\"," <> Bytes.tail columns) `shouldBe` Right withoutEcho
      respond status200 ("{\"cik\":null," <> Bytes.tail columns) `shouldSatisfy` isInvalidPayload
      respond status200 ("{\"cik\":123," <> Bytes.tail columns)
        `shouldSatisfy` invalidPayloadContaining "unexpected filer CIK"
    it "checks historical accessions and paths even after a valid row" $ do
      cik <- starbucksCik
      index <- decoded (prepareSubmissionsIndex cik) (historyRoot [valid])
      [file] <- pure (indexFiles index)
      let decode number document = interpretResponse (prepareHistoricalFile file) status200 $
            "{\"accessionNumber\":[\"0000829224-21-000001\",\"" <> number <> "\"]," <>
            "\"form\":[\"10-K\",\"10-K\"],\"filingDate\":[\"2021-11-20\",\"2020-11-20\"]," <>
            "\"primaryDocument\":[\"annual.htm\",\"" <> document <> "\"]}"
      decode "invalid" "" `shouldSatisfy` invalidPayloadContaining "invalid accession number"
      decode "0000829224-20-000001" "../unsafe" `shouldSatisfy`
        invalidPayloadContaining "invalid archive document path"

  submissionsHistoryReplay

  describe "company concept" $ do
    it "runs the documented Assets example and keeps all five comparative filings" $ do
      cik <- starbucksCik
      bytes <- fixture "companyconcept.json"
      let (request, result) = conceptExample cik status200 bytes
      expectGet "data.sec.gov" "/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json" request
      reports <- requireRight result
      Map.keys reports `shouldBe` ["USD"]
      let usd = Map.findWithDefault [] "USD" reports
      map observationMeasurement usd `shouldBe`
        replicate 5 (Measurement (Instant balanceDate) 31339300000)
      map observationFiledOn usd `shouldBe` map Just
        [fromGregorian 2024 11 20, fromGregorian 2025 1 28, fromGregorian 2025 4 29,
         fromGregorian 2025 7 29, fromGregorian 2025 11 14]
      map observationAccession usd `shouldBe` map Just
        ["0000829224-24-000057", "0000829224-25-000014", "0000829224-25-000034",
         "0000829224-25-000058", "0000829224-25-000114"]
      map observationForm usd `shouldBe` map Just ["10-K", "10-Q", "10-Q", "10-Q", "10-K"]
    it "retains precise decimals with open-ended names and allows omitted or null metadata" $ do
      cik <- starbucksCik
      let operation = prepareCompanyConcept cik (Concept "example-taxonomy" "CamelCaseTag")
      reports <- decoded operation
        ("{\"cik\":829224,\"taxonomy\":\"example-taxonomy\",\"tag\":\"CamelCaseTag\",\"units\":{" <>
         "\"example-unit\":[{\"end\":\"2024-09-29\",\"val\":1.23456789012345678901,\"filed\":null}," <>
         "{\"start\":\"2024-09-29\",\"end\":\"2024-09-29\",\"val\":2}]}}")
      reports `shouldBe` Map.singleton "example-unit"
        [Observation (Measurement (Instant balanceDate) (scientific 123456789012345678901 (-20)))
          Nothing Nothing Nothing Nothing Nothing Nothing
        ,Observation (Measurement (Duration balanceDate balanceDate) 2)
          Nothing Nothing Nothing Nothing Nothing Nothing]
    it "[concept-units] keeps signed decimals, supplied dates, provenance and ordered duplicates by unit" $ do
      cik <- starbucksCik
      let operation = prepareCompanyConcept cik (Concept "us-gaap" "Assets")
          later = "{\"start\":\"2024-07-01\",\"end\":\"2024-09-29\",\"val\":-9.87654321098765432109," <>
            "\"accn\":\"later\",\"filed\":\"2025-11-14\",\"form\":\"10-K\"," <>
            "\"fy\":2024,\"fp\":\"FY\",\"frame\":\"CY2024Q3I\"}"
          earlier = "{\"start\":null,\"end\":\"2024-09-29\",\"val\":1,\"accn\":\"earlier\"}"
          payload = "{\"cik\":829224,\"taxonomy\":\"us-gaap\",\"tag\":\"Assets\",\"units\":{" <>
            "\"USD\":[" <> later <> "," <> earlier <> "," <> earlier <> "]," <>
            "\"EUR\":[{\"end\":\"2024-09-29\",\"val\":2}]}}"
          reported = Observation
            (Measurement (Duration (fromGregorian 2024 7 1) balanceDate)
              (scientific (-987654321098765432109) (-20)))
            (Just "later") (Just (fromGregorian 2025 11 14)) (Just "10-K")
            (Just 2024) (Just "FY") (Just "CY2024Q3I")
          partial = Observation (Measurement (Instant balanceDate) 1) (Just "earlier")
            Nothing Nothing Nothing Nothing Nothing
          euros = Observation (Measurement (Instant balanceDate) 2)
            Nothing Nothing Nothing Nothing Nothing Nothing
      decoded operation payload `shouldReturn`
        Map.fromList [("USD", [reported, partial, partial]), ("EUR", [euros])]
    it "keeps input names within their respective path segments" $ do
      cik <- starbucksCik
      expectGet "data.sec.gov" "/api/xbrl/companyconcept/CIK0000829224/custom%2Fname/Tag%3F%23.json"
        (operationRequest (prepareCompanyConcept cik (Concept "custom/name" "Tag?#")))
    forM_ [("concept-cik", pure chipotleCik, Concept "us-gaap" "Assets", "unexpected filer CIK")
          ,("concept-taxonomy", starbucksCik, Concept "US-GAAP" "Assets", "unexpected taxonomy")
          ,("concept-tag", starbucksCik, Concept "us-gaap" "assets", "unexpected tag")] $
      \(caseId, loadIssuer, concept, diagnostic) -> it ("[" ++ caseId ++ "] rejects the mismatched echo") $ do
        issuer <- loadIssuer
        bytes <- fixture "companyconcept.json"
        interpretResponse (prepareCompanyConcept issuer concept) status200 bytes
          `shouldSatisfy` invalidPayloadContaining diagnostic
    it "rejects unrelated concept names as well as case changes" $ do
      cik <- starbucksCik
      bytes <- fixture "companyconcept.json"
      mapM_ (\operation -> interpretResponse operation status200 bytes
        `shouldSatisfy` isInvalidPayload)
        [prepareCompanyConcept cik (Concept "ifrs-full" "Assets")
        ,prepareCompanyConcept cik (Concept "us-gaap" "NetIncomeLoss")]

  describe "company facts" $ do
    it "runs the documented discovery, duration and shares examples" $ do
      cik <- starbucksCik
      bytes <- fixture "companyfacts.json"
      let (request, result) = factsExample cik status200 bytes
      expectGet "data.sec.gov" "/api/xbrl/companyfacts/CIK0000829224.json" request
      facts <- requireRight result
      Map.map Map.keys facts `shouldBe` Map.fromList
        [(Concept "us-gaap" "Assets", ["USD"]), (Concept "us-gaap" "NetIncomeLoss", ["USD"]),
         (Concept "dei" "EntityCommonStockSharesOutstanding", ["shares"])]
      let measurements concept unit =
            fmap (map observationMeasurement) (Map.lookup concept facts >>= Map.lookup unit)
      measurements (Concept "us-gaap" "NetIncomeLoss") "USD" `shouldBe` Just
        [Measurement (Duration (fromGregorian 2023 10 2) balanceDate) 3760900000]
      measurements (Concept "dei" "EntityCommonStockSharesOutstanding") "shares" `shouldBe` Just
        [Measurement (Instant (fromGregorian 2024 11 13)) 1133800000]
    it "[facts-groups] keeps taxonomy, tag and unit groups independent" $ do
      cik <- starbucksCik
      let payload =
            "{\"cik\":829224,\"facts\":{" <>
            "\"us-gaap\":{\"Assets\":{\"units\":{\"USD\":[{\"end\":\"2024-09-29\",\"val\":3}],\"EUR\":[]}}," <>
            "\"Liabilities\":{\"units\":{\"USD\":[{\"end\":\"2024-09-29\",\"val\":5}]}}}," <>
            "\"ifrs-full\":{\"Assets\":{\"units\":{\"USD\":[{\"end\":\"2024-09-29\",\"val\":4}]}}}}}"
          observation value = Observation (Measurement (Instant balanceDate) value)
            Nothing Nothing Nothing Nothing Nothing Nothing
      decoded (prepareCompanyFacts cik) payload `shouldReturn` Map.fromList
        [(Concept "us-gaap" "Assets", Map.fromList [("USD", [observation 3]), ("EUR", [])])
        ,(Concept "us-gaap" "Liabilities", Map.singleton "USD" [observation 5])
        ,(Concept "ifrs-full" "Assets", Map.singleton "USD" [observation 4])]
    it "[facts-cik] rejects facts returned for another issuer" $ do
      bytes <- fixture "companyfacts.json"
      interpretResponse (prepareCompanyFacts chipotleCik) status200 bytes
        `shouldSatisfy` invalidPayloadContaining "unexpected filer CIK"

  describe "frames" $ do
    let earnings = Concept "us-gaap" "EarningsPerShareBasic"
        quarterPeriod = framePeriod "CY2024Q3"
    it "[frame-count] runs the documented instant frame and joins the Starbucks row to its filing" $ do
      let period = framePeriod "CY2024Q3I"
      bytes <- fixture "frames.json"
      let (request, result) = framesExample period status200 bytes
      expectGet "data.sec.gov" "/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json" request
      frame <- requireRight result
      cik <- starbucksCik
      frameUnit frame `shouldBe` "USD"
      frameReportedCount frame `shouldBe` Just 5752
      frameRows frame `shouldBe`
        [FrameRow cik (Just "Starbucks Corporation") "0000829224-25-000114"
           (Measurement (Instant balanceDate) 31339300000)
        ,FrameRow chipotleCik (Just "CHIPOTLE MEXICAN GRILL, INC.") "0001058090-24-000050"
           (Measurement (Instant (fromGregorian 2024 9 30)) 9011670000)]
      filings <- decoded (prepareSubmissions cik) =<< fixture "submissions.json"
      map (fmap (\f -> (form f, filedOn f, accession f)) . frameSource cik filings) (frameRows frame)
        `shouldBe` [Just ("10-K", fromGregorian 2025 11 14, "0000829224-25-000114"), Nothing]
    it "requires the same filer even when the frame row has a matching accession" $ do
      cik <- starbucksCik
      filings <- decoded (prepareSubmissions cik) =<< fixture "submissions.json"
      Just report <- pure (annualReport2024 filings)
      let row = FrameRow chipotleCik Nothing (accession report)
            (Measurement (Instant balanceDate) 1)
      frameSource cik filings row `shouldBe` Nothing
    it "uses the SEC ratio path spelling for annual and quarterly duration requests" $ do
      let annual = prepareFrame earnings "USD-per-shares" (framePeriod "CY2024")
          quarter = prepareFrame earnings "USD/shares" quarterPeriod
      expectGet "data.sec.gov" "/api/xbrl/frames/us-gaap/EarningsPerShareBasic/USD-per-shares/CY2024.json"
        (operationRequest annual)
      expectGet "data.sec.gov" "/api/xbrl/frames/us-gaap/EarningsPerShareBasic/USD-per-shares/CY2024Q3.json"
        (operationRequest quarter)
    let ratioPayload =
          "{\"taxonomy\":\"us-gaap\",\"tag\":\"EarningsPerShareBasic\",\"ccp\":\"CY2024Q3\"," <>
          "\"uom\":\"USD/shares\",\"pts\":4907,\"data\":[{\"cik\":829224,\"accn\":\"0000829224-24-000057\"," <>
          "\"start\":\"2024-07-01\",\"end\":\"2024-09-29\",\"val\":0.8}]}"
    forM_ [("frame-ratio-wire", "USD-per-shares"), ("frame-ratio-payload", "USD/shares")] $
      \(caseId, unit) -> it ("[" ++ caseId ++ "] uses the ratio path and returns the full payload") $ do
        cik <- starbucksCik
        let operation = prepareFrame earnings unit quarterPeriod
        expectGet "data.sec.gov" "/api/xbrl/frames/us-gaap/EarningsPerShareBasic/USD-per-shares/CY2024Q3.json"
          (operationRequest operation)
        decoded operation ratioPayload `shouldReturn` Frame "USD/shares" (Just 4907)
          [FrameRow cik Nothing "0000829224-24-000057"
            (Measurement (Duration (fromGregorian 2024 7 1) balanceDate) (scientific 8 (-1)))]
    it "rejects a different ratio" $
      interpretResponse (prepareFrame earnings "EUR-per-shares" quarterPeriod) status200 ratioPayload
        `shouldSatisfy` invalidPayloadContaining "unexpected uom"
    it "[frame-shared-date] leaves omitted count and names absent and keeps ordered rows sharing a date" $ do
      cik <- starbucksCik
      let operation = prepareFrame (Concept "us-gaap" "Assets") "USD" (framePeriod "CY2024Q3I")
          payload = "{\"taxonomy\":\"us-gaap\",\"tag\":\"Assets\",\"ccp\":\"CY2024Q3I\"," <>
            "\"uom\":\"USD\",\"data\":[{\"cik\":1058090,\"accn\":\"chipotle\"," <>
            "\"end\":\"2024-09-29\",\"val\":2},{\"cik\":829224,\"accn\":\"starbucks\"," <>
            "\"end\":\"2024-09-29\",\"val\":1}]}"
      expectGet "data.sec.gov" "/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json" (operationRequest operation)
      decoded operation payload `shouldReturn` Frame "USD" Nothing
        [FrameRow chipotleCik Nothing "chipotle" (Measurement (Instant balanceDate) 2)
        ,FrameRow cik Nothing "starbucks" (Measurement (Instant balanceDate) 1)]
    let instant = framePeriod "CY2024Q3I"
    forM_ [("frame-taxonomy", prepareFrame (Concept "ifrs-full" "Assets") "USD" instant, "unexpected taxonomy")
          ,("frame-tag", prepareFrame (Concept "us-gaap" "AssetsCurrent") "USD" instant, "unexpected tag")
          ,("frame-unit", prepareFrame (Concept "us-gaap" "Assets") "EUR" instant, "unexpected uom")
          ,("frame-period", prepareFrame (Concept "us-gaap" "Assets") "USD" quarterPeriod, "unexpected ccp")] $
      \(caseId, operation, diagnostic) -> it ("[" ++ caseId ++ "] rejects the mismatched echo") $ do
        bytes <- fixture "frames.json"
        interpretResponse operation status200 bytes `shouldSatisfy` invalidPayloadContaining diagnostic
    let suffixes = "" : ["Q" <> q <> ending
            | q <- ["1", "2", "3", "4"], ending <- ["", "I"]]
        codes = [year <> suffix | year <- ["CY0000", "CY9999"], suffix <- suffixes]
    forM_ codes $ \code ->
      it ("[period " ++ T.unpack code ++ "] keeps the accepted spelling in the GET path") $ do
        Just period <- pure (parseFramePeriod code)
        expectGet "data.sec.gov" ("/api/xbrl/frames/us-gaap/Assets/USD/" <> encodeUtf8 code <> ".json")
          (operationRequest (prepareFrame (Concept "us-gaap" "Assets") "USD" period))
    forM_ ["", "cy2024", "CY202", "CY02024", "CY２０２４", "CY2024I", "CY2024Q0",
           "CY2024Q5", "CY2024Q1i", "CY2024Q4II"] $ \code ->
      it ("[period " ++ T.unpack code ++ "] refuses the code") $
        parseFramePeriod code `shouldBe` Nothing
    it "rejects other malformed and trailing calendar input" $ do
      let invalid = ["2024", "CY202:", "CY/024", "CY2024Q", "CY2024Q5I", "CY2024Q١",
            "CY2024Q10", "CY2024Q1/", "CY2024Q4I\n", " CY2024"]
      zip invalid (map parseFramePeriod invalid) `shouldBe` [(code, Nothing) | code <- invalid]

  describe "offline response errors" $ do
    it "checks the HTTP status before trying to decode JSON" $
      interpretResponse prepareTickerTable status429 "<html>rate limited</html>"
        `shouldBe` Left (UnsuccessfulStatus status429)
    it "does not evaluate the body at either unsuccessful boundary or on rate limiting" $
      mapM_ (\status -> interpretResponse prepareTickerTable status (error "body evaluated")
        `shouldBe` Left (UnsuccessfulStatus status))
        [mkStatus 199 "Below success", mkStatus 300 "Above success", status429]
    it "delegates both success endpoints and 206 to the JSON decoder" $ do
      bytes <- fixture "company_tickers.json"
      (_, Right expected) <- pure (tickerExample status200 bytes)
      mapM_ (\status -> snd (tickerExample status bytes) `shouldBe` Right expected)
        [mkStatus 200 "Synthetic OK", status206, mkStatus 299 "Last success"]
    it "distinguishes malformed successful JSON from a wrong payload shape" $ do
      interpretResponse prepareTickerTable status200 "{"
        `shouldSatisfy` isInvalidJson
      interpretResponse prepareTickerTable status200 "[]"
        `shouldSatisfy` isInvalidPayload

  describe "Pass 3 requests" $ do
    let catalogue = "www.sec.gov"
        dataHost = "data.sec.gov"
        get destination route = expectGet destination route . operationRequest
    it "ticker" $
      get catalogue "/files/company_tickers.json" prepareTickerTable
    it "submissions" $ do
      Just cik <- pure (parseCik "829224")
      get dataHost "/submissions/CIK0000829224.json" (prepareSubmissions cik)
    it "history-index" $ do
      Just cik <- pure (parseCik "829224")
      get dataHost "/submissions/CIK0000829224.json" (prepareSubmissionsIndex cik)
    it "history-file" $ do
      Just cik <- pure (parseCik "829224")
      index <- History.indexExample cik
      [_, second] <- pure (indexFiles index)
      get dataHost "/submissions/CIK0000829224-submissions-002.json" (prepareHistoricalFile second)
    it "facts" $ do
      Just cik <- pure (parseCik "829224")
      get dataHost "/api/xbrl/companyfacts/CIK0000829224.json" (prepareCompanyFacts cik)
    it "concept" $ do
      Just cik <- pure (parseCik "829224")
      get dataHost "/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json"
        (prepareCompanyConcept cik (Concept "us-gaap" "Assets"))
    it "concept-escaped" $ do
      Just cik <- pure (parseCik "829224")
      get dataHost "/api/xbrl/companyconcept/CIK0000829224/custom%2Fname/Tag%3F%23.json"
        (prepareCompanyConcept cik (Concept "custom/name" "Tag?#"))
    it "frame" $
      get dataHost "/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json"
        (prepareFrame (Concept "us-gaap" "Assets") "USD" (framePeriod "CY2024Q3I"))
    it "frame-compound" $
      get dataHost "/api/xbrl/frames/us-gaap/EarningsPerShareBasic/USD-per-shares/CY2024Q3.json"
        (prepareFrame (Concept "us-gaap" "EarningsPerShareBasic") "USD/shares" (framePeriod "CY2024Q3"))
    it "detects the wrong concept-escaped authority" $ do
      Just cik <- pure (parseCik "829224")
      let request = operationRequest (prepareCompanyConcept cik (Concept "custom/name" "Tag?#"))
      -- The same request-field comparison distinguishes a substituted host.
      let expected = ("GET", True, dataHost, 443,
                      "/api/xbrl/companyconcept/CIK0000829224/custom%2Fname/Tag%3F%23.json", "")
      requestFields request `shouldBe` expected
      requestFields (request { host = catalogue }) `shouldNotBe` expected

  describe "Pass 3 json" $ do
    forM_ [(199, False), (200, True), (206, True), (299, True), (300, False), (429, False)] $
      \(code, accepted) -> context (show (code :: Int)) $ do
        let status = mkStatus code "Pass 3 replay"
        it "valid" $ do
          bytes <- fixture "company_tickers.json"
          Just cik <- pure (parseCik "829224")
          let observed = lookupTicker "SBUX" <$> interpretResponse prepareTickerTable status bytes
          if accepted
            then observed `shouldBe` Right (UniqueMatch (Issuer cik "SBUX" "STARBUCKS CORP"))
            else observed `shouldBe` Left (UnsuccessfulStatus status)
        it "malformed" $
          checkJsonCase accepted status isInvalidJson prepareTickerTable "{"
        it "schema" $
          checkJsonCase accepted status isInvalidPayload prepareTickerTable "[]"
        it "issuer" $ do
          bytes <- fixture "submissions.json"
          checkJsonCase accepted status isInvalidPayload (prepareSubmissions chipotleCik) bytes
    it "does not force the body for 199, 300 or 429" $
      forM_ [199, 300, 429] $ \code -> do
        let status = mkStatus code "Unsuccessful"
        interpretResponse prepareTickerTable status (error "Pass 3 body evaluated")
          `shouldBe` Left (UnsuccessfulStatus status)
    it "detects the wrong decoder class for malformed JSON at 200" $ do
      let observed = interpretResponse prepareTickerTable status200 "{"
          faulty = case observed of
            Left (InvalidJson diagnostic) -> Left (InvalidPayload diagnostic)
            other -> other
      observed `shouldSatisfy` isInvalidJson
      isInvalidJson faulty `shouldBe` False

-- Case IDs mirror the bounded SubmissionsHistory model. Expected projections
-- below are literal observations of the fixtures, independent of the model.
submissionsHistoryReplay :: Spec
submissionsHistoryReplay = describe "Pass 3 Submissions history replay" $ do
  let first, second :: Text
      first = "CIK0000000123-submissions-001.json"
      second = "CIK0000000123-submissions-002.json"
      advertised = Just . toJSON . map (\name -> object ["name" .= (name :: Text)])
      emptyFiles = advertised []
      invalidName name = advertised [first, name]
      badLater = Just (toJSON [object ["name" .= first], object []])
      rows = Just recentReplayRows
      indexRows names = Just (recentReplayRows, names)
      rootCases =
        [ ("files-empty", emptyFiles, rows, indexRows [])
        , ("files-missing", Nothing, rows, Nothing)
        , ("files-null", Just Null, rows, Nothing)
        , ("files-object", Just (object []), rows, Nothing)
        , ("bad-later", badLater, rows, Nothing)
        , ("foreign-name", invalidName "CIK0000829224-submissions-002.json", rows, Nothing)
        , ("short-name", invalidName "CIK0000000123-submissions-02.json", rows, Nothing)
        , ("unicode-name", invalidName "CIK0000000123-submissions-００２.json", rows, Nothing)
        , ("duplicates", advertised [second, first, second], rows, indexRows [second, first, second])
        , ("wrong-root", emptyFiles, Nothing, Nothing)
        , ("wrong-empty-root", emptyFiles, Nothing, Nothing)
        , ("empty-recent", emptyFiles, Just [], Just ([], []))
        , ("short-recent", emptyFiles, Nothing, Nothing)
        ]
  forM_ rootCases $ \(caseId, files, recentExpected, indexExpected) -> context caseId $ do
    let withRoot check = do
          Just cik <- pure (parseCik "123")
          check cik =<< rootReplayBody caseId files
        expectRoot = expectGet "data.sec.gov" "/submissions/CIK0000000123.json"
    it "recent" $ withRoot $ \cik body -> do
      let operation = prepareSubmissions cik
      expectRoot (operationRequest operation)
      expectReplay recentExpected (map replayRow <$> interpretResponse operation status200 body)
    it "index" $ withRoot $ \cik body -> do
      let operation = prepareSubmissionsIndex cik
          observe index = (map replayRow (indexRecent index), map historicalFileName (indexFiles index))
      expectRoot (operationRequest operation)
      expectReplay indexExpected (observe <$> interpretResponse operation status200 body)
  -- Only these three advertised values vary. Compare the opaque descriptors
  -- as well as their public names and the GET at each position.
  it "metadata / index" $ do
    Just cik <- pure (parseCik "123")
    let names = [second, first, second]
        files count start end = Just (toJSON
          [ object ["name" .= name, "filingCount" .= (count :: Int),
                    "filingFrom" .= (start :: Text), "filingTo" .= (end :: Text)]
          | name <- names ])
        replay values = do
          body <- rootReplayBody "metadata" values
          index <- decoded (prepareSubmissionsIndex cik) body
          map historicalFileName (indexFiles index) `shouldBe` names
          forM_ (zip names (indexFiles index)) $ \(name, file) ->
            expectGet "data.sec.gov" (encodeUtf8 ("/submissions/" <> name))
              (operationRequest (prepareHistoricalFile file))
          pure index
    original <- replay (files 2 "2020-01-01" "2020-12-31")
    changed <- replay (files 0 "1990-01-01" "1990-12-31")
    changed `shouldBe` original
  let historyCases =
        [ ("echo-absent", Nothing, Just historicalReplayRows)
        , ("echo-match", Just (String "0000829224"), Just historicalReplayRows)
        , ("echo-wrong", Just (String "123"), Nothing)
        , ("echo-null", Just Null, Nothing)
        , ("short-history", Nothing, Nothing)
        , ("nested-history", Nothing, Nothing)
        ]
  forM_ historyCases $ \(caseId, echo, expected) -> context caseId $ it "historical" $ do
    Just cik <- pure (parseCik "829224")
    root <- fixture "submissions-history.json"
    index <- decoded (prepareSubmissionsIndex cik) root
    [_, advertisedFile] <- pure (indexFiles index)
    let operation = prepareHistoricalFile advertisedFile
    expectGet "data.sec.gov" "/submissions/CIK0000829224-submissions-002.json" (operationRequest operation)
    raw <- case caseId of
      "nested-history" -> pure root
      "short-history" -> fixture "submissions-history-short.json"
      _ -> fixture "CIK0000829224-submissions-002.json"
    body <- case echo of
      Nothing -> pure raw
      Just value -> do
        Object fields <- requireRight (eitherDecode raw)
        pure (encode (Object (KeyMap.insert "cik" value fields)))
    expectReplay expected (map replayRow <$> interpretResponse operation status200 body)

rootReplayBody :: String -> Maybe Value -> IO Bytes.ByteString
rootReplayBody caseId files = do
  let filename = if caseId == "short-recent" then "submissions-misaligned.json" else "submissions-same-day.json"
  Object root <- requireRight . eitherDecode =<< fixture filename
  Just (Object filings) <- pure (KeyMap.lookup "filings" root)
  let recent = if caseId `elem` ["empty-recent", "wrong-empty-root"]
        then KeyMap.insert "recent" (object
          [key .= ([] :: [Text]) | key <- ["accessionNumber", "form", "filingDate", "primaryDocument"]]) filings
        else filings
      withFiles = maybe (KeyMap.delete "files" recent) (\value -> KeyMap.insert "files" value recent) files
      issuer = if caseId `elem` ["wrong-root", "wrong-empty-root"]
        then KeyMap.insert "cik" (String "0000829224") root
        else root
  pure (encode (Object (KeyMap.insert "filings" (Object withFiles) issuer)))

type ReplayRow = (Text, Text, Day, Maybe Text)

replayRow :: Filing -> ReplayRow
replayRow filing = (accession filing, form filing, filedOn filing, documentUrl filing)

recentReplayRows, historicalReplayRows :: [ReplayRow]
recentReplayRows =
  [ ("0000000123-24-000002", "10-K/A", day,
      Just "https://www.sec.gov/Archives/edgar/data/123/000000012324000002/amended.htm")
  , ("0000000123-24-000001", "10-K", day,
      Just "https://www.sec.gov/Archives/edgar/data/123/000000012324000001/annual.htm")
  , ("0000000123-24-000003", "8-K", day, Nothing)
  ]
  where day = fromGregorian 2024 11 20
historicalReplayRows =
  [ ("0000000123-20-000002", "10-K/A", day,
      Just "https://www.sec.gov/Archives/edgar/data/829224/000000012320000002/amended.htm")
  , ("0000829224-20-000001", "10-K", day, Nothing)
  ]
  where day = fromGregorian 2020 11 20

expectReplay :: (Eq a, Show a) => Maybe a -> Either OperationError a -> Expectation
expectReplay Nothing observed = observed `shouldSatisfy` isInvalidPayload
expectReplay (Just expected) observed = observed `shouldBe` Right expected

checkJsonCase :: (Eq a, Show a) => Bool -> Status -> (Either OperationError a -> Bool)
  -> Operation a -> Bytes.ByteString -> Expectation
checkJsonCase accepted status check op bytes =
  let observed = interpretResponse op status bytes
  in if accepted then observed `shouldSatisfy` check else observed `shouldBe` Left (UnsuccessfulStatus status)

fixture :: FilePath -> IO Bytes.ByteString
fixture name = Bytes.readFile ("examples/responses/" ++ name)

expectGet :: ByteString -> ByteString -> Request -> Expectation
expectGet destination route request = do
  requestFields request `shouldBe` ("GET", True, destination, 443, route, "")
  lookup hUserAgent (requestHeaders request) `shouldBe` Nothing

requestFields :: Request -> (ByteString, Bool, ByteString, Int, ByteString, ByteString)
requestFields request =
  (method request, secure request, host request, port request, path request, queryString request)

requireRight :: Show e => Either e a -> IO a
requireRight = either (fail . show) pure

decoded :: Operation a -> Bytes.ByteString -> IO a
decoded operation = requireRight . interpretResponse operation status200

starbucksCik :: IO Cik
starbucksCik = do
  bytes <- fixture "company_tickers.json"
  UniqueMatch issuer <- requireRight (snd (tickerExample status200 bytes))
  pure (issuerCik issuer)

chipotleCik :: Cik
chipotleCik = maybe (error "invalid fixture CIK") id (parseCik "1058090")

balanceDate :: Day
balanceDate = fromGregorian 2024 9 29

framePeriod :: Text -> FramePeriod
framePeriod = maybe (error "invalid fixture calendar period") id . parseFramePeriod

tickerRows :: [Bytes.ByteString] -> Bytes.ByteString
tickerRows rows = "{" <> Bytes.intercalate "," rows <> "}"

refusedCatalogue :: (String, [Text])
refusedCatalogue = ("InvalidPayload", [])

expectTickerCase :: [Bytes.ByteString] -> Text -> (String, [Text]) -> Expectation
expectTickerCase rows query expected =
  case interpretResponse prepareTickerTable status200 (tickerRows rows) of
    Left (InvalidPayload _) -> refusedCatalogue `shouldBe` expected
    Left other -> expectationFailure ("Unexpected ticker operation error " ++ show other)
    Right table -> observeTicker (lookupTicker query table) `shouldBe` expected

observeTicker :: TickerMatch -> (String, [Text])
observeTicker NoMatch = ("NoMatch", [])
observeTicker (UniqueMatch issuer) = ("UniqueMatch", [renderCik (issuerCik issuer)])
observeTicker (AmbiguousMatch issuers) =
  ("AmbiguousMatch", sort (map (renderCik . issuerCik) (NonEmpty.toList issuers)))

collision :: [Bytes.ByteString]
collision = brkRows ++ ["\"11\":{\"cik_str\":9,\"ticker\":\"\\u00c4\",\"title\":\"Non-ASCII Ticker\"}"]

tickerEdgeRows :: [Bytes.ByteString]
tickerEdgeRows = ["\"1\":{\"cik_str\":7,\"ticker\":\"@AZ[\\u00c4\",\"title\":\"Issuer\"}"]

brkRows :: [Bytes.ByteString]
brkRows =
  [brkDotRow
  ,"\"2\":{\"cik_str\":8,\"ticker\":\"brk.b\",\"title\":\"Issuer Two\"}"
  ,brkDuplicateRow
  ,"\"9\":{\"cik_str\":9,\"ticker\":\"BRK-B\",\"title\":\"Other Ticker\"}"
  ]

brkDotRow, brkDuplicateRow :: Bytes.ByteString
brkDotRow = "\"10\":{\"cik_str\":7,\"ticker\":\"BRK.B\",\"title\":\"Issuer One\"}"
brkDuplicateRow = "\"74\":{\"cik_str\":7,\"ticker\":\"brk.b\",\"title\":\"Same CIK\"}"

isCollision :: TickerMatch -> Bool
isCollision (AmbiguousMatch issuers) =
  map (renderCik . issuerCik) (NonEmpty.toList issuers) == ["0000000007", "0000000008"]
isCollision _ = False

isUnique :: TickerMatch -> Bool
isUnique (UniqueMatch _) = True
isUnique _ = False

historyRoot :: [Text] -> Bytes.ByteString
historyRoot names = Bytes.fromStrict . encodeUtf8 $
  "{\"cik\":829224,\"filings\":{\"recent\":{\"accessionNumber\":[\"0000829224-24-000057\"]," <>
  "\"form\":[\"10-K\"],\"filingDate\":[\"2024-11-20\"],\"primaryDocument\":[\"\"]}," <>
  "\"files\":[" <> T.intercalate "," ["{\"name\":\"" <> name <> "\"}" | name <- names] <> "]}}"

submissions :: [Bytes.ByteString] -> Bytes.ByteString
submissions columns =
  "{\"cik\":829224,\"filings\":{\"recent\":{" <>
    Bytes.intercalate "," (zipWith (\key cells -> key <> ":" <> cells) keys columns) <> "}}}"
  where keys = ["\"accessionNumber\"", "\"form\"", "\"filingDate\"", "\"primaryDocument\""]

isInvalidPayload :: Either OperationError a -> Bool
isInvalidPayload = invalidPayloadContaining ""

invalidPayloadContaining :: String -> Either OperationError a -> Bool
invalidPayloadContaining fragment (Left (InvalidPayload diagnostic)) = fragment `isInfixOf` diagnostic
invalidPayloadContaining _ _ = False

isInvalidJson :: Either OperationError a -> Bool
isInvalidJson (Left (InvalidJson _)) = True
isInvalidJson _ = False
