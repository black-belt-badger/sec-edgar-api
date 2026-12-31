{-# LANGUAGE OverloadedStrings #-}

module FilingAlignmentSpec (spec) where

import Data.Aeson (Value(..), eitherDecode, encode, object, toJSON, withObject, (.:), (.=))
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Object, parseEither)
import qualified Data.ByteString.Lazy as Bytes
import Data.Either (isLeft)
import Data.Time.Calendar (fromGregorian)
import Network.HTTP.Types.Status (status200)
import SEC.Edgar (Cik, Filing, accession, documentUrl, filedOn, form, parseCik)
import SEC.Edgar.Operations (OperationError(InvalidPayload), interpretResponse, prepareSubmissions)
import Test.Hspec

-- A bounded experiment on recent filings. An omitted row occupies its original
-- slot, so a caller cannot receive a partial result as an ordinary [Filing].
data RowProblem = NullFilingDate Int deriving (Eq, Show)

spec :: Spec
spec = describe "offline filing alignment" $ do
  it "rejects a null middle date strictly and diagnoses its original row in the probe" $ do
    Just cik <- pure (parseCik "123")
    (issuer, columns) <- sameDayColumns
    let broken = KeyMap.insert "filingDate"
          (toJSON [String "2024-11-20", Null, String "2024-11-19"]) columns
        bytes = envelope issuer broken
    strict cik bytes `shouldSatisfy` invalidPayload
    slots <- either (fail . show) pure (diagnose cik bytes)
    let fields = fmap (\f -> (accession f, form f, filedOn f, documentUrl f))
    map fields slots `shouldBe`
      [ Right ("0000000123-24-000002", "10-K/A", fromGregorian 2024 11 20,
          Just "https://www.sec.gov/Archives/edgar/data/123/000000012324000002/amended.htm")
      , Left (NullFilingDate 1)
      , Right ("0000000123-24-000003", "8-K", fromGregorian 2024 11 19, Nothing)
      ]
  it "refuses a second defect in the row with the null date" $ do
    Just cik <- pure (parseCik "123")
    (issuer, columns) <- sameDayColumns
    let dates = toJSON [String "2024-11-20", Null, String "2024-11-19"]
        numbers = toJSON [String "0000000123-24-000002", String "invalid", String "0000000123-24-000003"]
        broken = KeyMap.insert "filingDate" dates (KeyMap.insert "accessionNumber" numbers columns)
        bytes = envelope issuer broken
    strict cik bytes `shouldSatisfy` invalidPayload
    diagnose cik bytes `shouldSatisfy` isLeft
  it "agrees with the strict decoder on all three original rows" $ do
    Just cik <- pure (parseCik "123")
    bytes <- fixture "submissions-same-day.json"
    filings <- either (fail . show) pure (strict cik bytes)
    diagnose cik bytes `shouldBe` Right (map Right filings)
  it "rejects a null cell or missing key in any required column" $ do
    Just cik <- pure (parseCik "123")
    (issuer, columns) <- sameDayColumns
    let check key = do
          cells <- either fail pure (parseEither (.: key) columns)
          [first, _, lastCell] <- pure cells
          let nullCell = KeyMap.insert key (toJSON [first, Null, lastCell]) columns
          strict cik (envelope issuer nullCell) `shouldSatisfy` invalidPayload
          strict cik (envelope issuer (KeyMap.delete key columns)) `shouldSatisfy` invalidPayload
    mapM_ check ["accessionNumber", "form", "filingDate", "primaryDocument"]
  it "refuses the whole payload when lengths, required keys or issuer are uncertain" $ do
    Just cik <- pure (parseCik "123")
    short <- fixture "submissions-misaligned.json"
    (issuer, columns) <- sameDayColumns
    let refuse bytes = do
          strict cik bytes `shouldSatisfy` invalidPayload
          diagnose cik bytes `shouldSatisfy` isLeft
    mapM_ refuse
      [ short
      , envelope issuer (KeyMap.delete "form" columns)
      , envelope (String "456") columns
      , envelope Null columns
      ]

fixture :: FilePath -> IO Bytes.ByteString
fixture name = Bytes.readFile ("examples/responses/" ++ name)

sameDayColumns :: IO (Value, Object)
sameDayColumns = fixture "submissions-same-day.json" >>= either fail pure . readColumns

readColumns :: Bytes.ByteString -> Either String (Value, Object)
readColumns bytes = eitherDecode bytes >>= parseEither (withObject "submissions" $ \root -> do
  issuer <- root .: "cik"
  filings <- root .: "filings"
  recent <- filings .: "recent"
  pure (issuer, recent))

envelope :: Value -> Object -> Bytes.ByteString
envelope issuer columns =
  encode (object ["cik" .= issuer, "filings" .= object ["recent" .= columns]])

strict :: Cik -> Bytes.ByteString -> Either OperationError [Filing]
strict cik = interpretResponse (prepareSubmissions cik) status200

invalidPayload :: Either OperationError a -> Bool
invalidPayload (Left (InvalidPayload _)) = True
invalidPayload _ = False

-- Check identity with the public decoder even for empty input. Require all
-- four columns and return slots only if all four end together.
diagnose :: Cik -> Bytes.ByteString -> Either String [Either RowProblem Filing]
diagnose cik bytes = do
  (issuer, columns) <- readColumns bytes
  let decodeColumns :: [Value] -> [Value] -> [Value] -> [Value] -> Either String [Filing]
      decodeColumns numbers forms dates documents = either (Left . show) Right $
        strict cik (envelope issuer (KeyMap.fromList
          [ ("accessionNumber", toJSON numbers), ("form", toJSON forms)
          , ("filingDate", toJSON dates), ("primaryDocument", toJSON documents)
          ]))
      readColumn key = parseEither (.: key) columns :: Either String [Value]
  _ <- decodeColumns [] [] [] []
  ns <- readColumn "accessionNumber"
  fs <- readColumn "form"
  ds <- readColumn "filingDate"
  ps <- readColumn "primaryDocument"
  let walk _ [] [] [] [] = Right []
      walk i (n:nn) (f:ff) (d:dd) (p:pp) = do
        -- A valid stand-in date checks the three remaining cells even on the
        -- omitted row. The resulting synthetic filing is never returned.
        let checkedDate = if d == Null then String "2000-01-01" else d
        one <- decodeColumns [n] [f] [checkedDate] [p]
        slot <- case one of
          [filing] -> Right (if d == Null then Left (NullFilingDate i) else Right filing)
          _ -> Left "expected one filing"
        (slot :) <$> walk (i + 1) nn ff dd pp
      walk _ _ _ _ _ = Left "unequal column lengths"
  walk 0 ns fs ds ps
