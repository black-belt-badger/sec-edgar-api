{-# LANGUAGE OverloadedStrings #-}

module EdgarData
  ( main, runSubmissions
  , tickerExample, submissionsExample, conceptExample, factsExample, framesExample
  , annualReport2024, frameSource
  ) where

import Control.Monad (forM_)
import qualified Data.ByteString.Char8 as ASCII
import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import qualified Data.Map.Strict as Map
import Data.Scientific (FPFormat(Fixed), formatScientific, isInteger)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as Text
import Data.Time.Calendar (Day, fromGregorian)
import Network.HTTP.Client (Request, getUri, method)
import Network.HTTP.Types.Status (Status, status200, status429, statusCode)
import SEC.Edgar (Cik, Filing, accession, documentUrl, filedOn, form, parseCik, renderCik)
import SEC.Edgar.Operations
import System.Environment (getArgs)
import System.Exit (die)

type Example a = Status -> Bytes.ByteString -> (Request, Either OperationError a)

tickerExample :: Example TickerMatch
tickerExample status bytes =
  let (request, table) = respond prepareTickerTable status bytes
  in (request, lookupTicker "SBUX" <$> table)

submissionsExample :: Cik -> Example [Filing]
submissionsExample cik = respond (prepareSubmissions cik)

conceptExample :: Cik -> Example UnitObservations
conceptExample cik = respond (prepareCompanyConcept cik assets)

factsExample :: Cik -> Example CompanyFacts
factsExample cik = respond (prepareCompanyFacts cik)

framesExample :: FramePeriod -> Example Frame
framesExample period = respond (prepareFrame assets "USD" period)

respond :: Operation a -> Example a
respond operation status bytes =
  (operationRequest operation, interpretResponse operation status bytes)

assets :: Concept
assets = Concept "us-gaap" "Assets"

annualReport2024 :: [Filing] -> Maybe Filing
annualReport2024 = find (\filing -> form filing == "10-K" &&
                                  filedOn filing == fromGregorian 2024 11 20)

frameSource :: Cik -> [Filing] -> FrameRow -> Maybe Filing
frameSource cik filings row
  | cik == frameCik row = find ((== frameAccession row) . accession) filings
  | otherwise = Nothing

runSubmissions :: IO ()
runSubmissions = submissionsWalkthrough "examples/responses/submissions.json"

readFilings :: Cik -> FilePath -> IO [Filing]
readFilings cik fixture = do
  bytes <- Bytes.readFile fixture
  let (request, result) = submissionsExample cik status200 bytes
  printRequest request
  either (die . show) pure result

submissionsWalkthrough :: FilePath -> IO ()
submissionsWalkthrough fixture = do
  Just cik <- pure (parseCik "829224")
  filings <- readFilings cik fixture
  report <- maybe (die "The fixture has no 10-K filed on 2024-11-20.") pure
    (annualReport2024 filings)
  printFiling report

  -- Simulate a rejected request with a plain-text response body.
  case snd (submissionsExample cik status429 "Too many requests") of
    Left (UnsuccessfulStatus status) -> putStrLn ("UnsuccessfulStatus: " ++ show (statusCode status))
    other -> die ("Expected an unsuccessful status, got " ++ show other)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> runAll
    ["submissions", fixture] -> submissionsWalkthrough fixture
    ["filings", number, fixture] -> do
      cik <- maybe (die "Invalid CIK") pure (parseCik (T.pack number))
      readFilings cik fixture >>= mapM_ printFiling
    _ -> die "Usage: edgar-data [submissions FIXTURE | filings CIK FIXTURE]"

runAll :: IO ()
runAll = do
  UniqueMatch issuer <- runFixture "company_tickers.json" tickerExample
  let cik = issuerCik issuer
  let cikNumber = T.dropWhile (== '0') (renderCik cik)
  Text.putStrLn (issuerTicker issuer <> "  " <> issuerTitle issuer <> "  CIK " <> cikNumber)

  filings <- runFixture "submissions.json" (submissionsExample cik)
  Just report <- pure (annualReport2024 filings)
  printFiling report

  concept <- runFixture "companyconcept.json" (conceptExample cik)
  let balanceDate = Instant (fromGregorian 2024 9 29)
  mapM_ (printObservation "USD") $
    filter ((== balanceDate) . measurementPeriod . observationMeasurement)
      (Map.findWithDefault [] "USD" concept)

  facts <- runFixture "companyfacts.json" (factsExample cik)
  forM_ (Map.toList facts) $ \(Concept taxonomy tag, units) ->
    Text.putStrLn (taxonomy <> "/" <> tag <> "  " <> T.intercalate ", " (Map.keys units))
  let incomePeriod = Duration (fromGregorian 2023 10 2) (fromGregorian 2024 9 29)
  putStrLn "NetIncomeLoss"
  mapM_ (printObservation "USD") $
    filter ((== incomePeriod) . measurementPeriod . observationMeasurement)
      (observationsFor (Concept "us-gaap" "NetIncomeLoss") "USD" facts)
  putStrLn "EntityCommonStockSharesOutstanding"
  mapM_ (printObservation "shares") $
    observationsFor (Concept "dei" "EntityCommonStockSharesOutstanding") "shares" facts

  Just period <- pure (parseFramePeriod "CY2024Q3I")
  frame <- runFixture "frames.json" (framesExample period)
  mapM_ (printFrameRow (frameUnit frame)) (frameRows frame)
  Just starbucks <- pure (find ((== cik) . frameCik) (frameRows frame))
  Just source <- pure (frameSource cik filings starbucks)
  putStrLn "Starbucks frame source"
  printFiling source

runFixture :: FilePath -> Example a -> IO a
runFixture fixture run = do
  bytes <- Bytes.readFile ("examples/responses/" ++ fixture)
  let (request, result) = run status200 bytes
  printRequest request
  either (fail . show) pure result

printRequest :: Request -> IO ()
printRequest request = putStrLn (ASCII.unpack (method request) ++ " " ++ show (getUri request))

printFiling :: Filing -> IO ()
printFiling filing = Text.putStrLn $ T.intercalate "  "
  [ form filing, dayText (filedOn filing), accession filing
  , maybe "(no primary document)" id (documentUrl filing)
  ]

printObservation :: Text -> Observation -> IO ()
printObservation unit observation = Text.putStrLn $ T.intercalate "  "
  [ measured unit (observationMeasurement observation)
  , maybe "filing date unavailable" (("filed " <>) . dayText) (observationFiledOn observation)
  , maybe "accession unavailable" id (observationAccession observation)
  ]

printFrameRow :: Text -> FrameRow -> IO ()
printFrameRow unit row = Text.putStrLn $ T.intercalate "  "
  [ maybe (renderCik (frameCik row)) id (frameEntityName row)
  , measured unit (frameMeasurement row)
  , frameAccession row
  ]

measured :: Text -> Measurement -> Text
measured unit (Measurement period value) =
  T.pack (formatScientific Fixed places value) <> " " <> unit <> "  " <> dates
  where
    places = if isInteger value then Just 0 else Nothing
    dates = case period of
      Instant end -> dayText end
      Duration start end -> dayText start <> " through " <> dayText end

dayText :: Day -> Text
dayText = T.pack . show

observationsFor :: Concept -> Text -> CompanyFacts -> [Observation]
observationsFor concept unit facts =
  Map.findWithDefault [] unit (Map.findWithDefault Map.empty concept facts)
