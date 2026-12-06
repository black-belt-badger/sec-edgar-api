{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE RoleAnnotations #-}

-- | Prepare an EDGAR GET and interpret a supplied status and body offline.
-- See @examples/EdgarData.hs@ for a fixture-backed example of each operation.
module SEC.Edgar.Operations
  ( Operation, operationRequest, interpretResponse, OperationError(..)
  , prepareTickerTable, TickerTable, lookupTicker, TickerMatch(..), Issuer(..)
  , prepareSubmissions
  , prepareCompanyConcept, prepareCompanyFacts, Concept(..)
  , UnitObservations, CompanyFacts, Observation(..), Measurement(..), Period(..)
  , prepareFrame, FramePeriod, parseFramePeriod, Frame(..), FrameRow(..)
  ) where

import Data.Aeson (eitherDecode, withObject, (.:), (.:?))
import qualified Data.Aeson.Key as Key
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Object, Parser, Value, parseEither)
import Data.ByteString (ByteString)
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (isAsciiUpper, toLower)
import Data.List.NonEmpty (NonEmpty(..))
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Scientific (Scientific)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (encodeUtf8)
import Data.Time.Calendar (Day)
import Network.HTTP.Client (Request, defaultRequest, host, method, path, port, secure)
import Network.HTTP.Types.Status (Status, statusIsSuccessful)
import Network.HTTP.Types.URI (urlEncode)
import SEC.Edgar.Internal (Cik, Filing, checkFiler, parseNumericCik, parseSubmissions, renderCik)

-- | A request paired with its response decoder.
type role Operation nominal
data Operation a = Operation Request (Value -> Parser a)

data OperationError
  = UnsuccessfulStatus Status
  | InvalidJson String
  | InvalidPayload String
  deriving (Eq, Show)

-- | The HTTPS GET, with no identifying User-Agent set.
operationRequest :: Operation a -> Request
operationRequest (Operation request _) = request

-- | Check HTTP status first, then decode and check the response's identity.
interpretResponse :: Operation a -> Status -> Lazy.ByteString -> Either OperationError a
interpretResponse (Operation _ parser) status bytes
  | not (statusIsSuccessful status) = Left (UnsuccessfulStatus status)
  | otherwise = do
      value <- either (Left . InvalidJson) Right (eitherDecode bytes)
      either (Left . InvalidPayload) Right (parseEither parser value)

get :: ByteString -> ByteString -> (Value -> Parser a) -> Operation a
get destination route = Operation defaultRequest
  { method = "GET", secure = True, host = destination, port = 443, path = route }

dataApi :: ByteString -> (Value -> Parser a) -> Operation a
dataApi = get "data.sec.gov"

cikPath :: Cik -> ByteString
cikPath cik = "CIK" <> encodeUtf8 (renderCik cik)

-- | The numerical row keys in the SEC catalogue have no lookup semantics.
newtype TickerTable = TickerTable (Map Text (Map Cik Issuer))
  deriving (Eq, Show)

data Issuer = Issuer
  { issuerCik :: Cik
  , issuerTicker :: Text
  , issuerTitle :: Text
  } deriving (Eq, Ord, Show)

data TickerMatch
  = NoMatch
  | UniqueMatch Issuer
  | AmbiguousMatch (NonEmpty Issuer)
  deriving (Eq, Show)

prepareTickerTable :: Operation TickerTable
prepareTickerTable = get "www.sec.gov" "/files/company_tickers.json" $
  withObject "ticker table" $ \rows -> do
    issuers <- traverse parseIssuer (KeyMap.elems rows)
    pure $ TickerTable $ Map.fromListWith (Map.unionWith min)
      [(foldTicker (issuerTicker issuer), Map.singleton (issuerCik issuer) issuer)
      | issuer <- issuers]
  where
    parseIssuer = withObject "issuer" $ \row -> Issuer
      <$> (parseNumericCik =<< row .: "cik_str")
      <*> row .: "ticker"
      <*> row .: "title"

-- | Match the whole ticker, ignoring ASCII letter case. Retain one row per CIK.
lookupTicker :: Text -> TickerTable -> TickerMatch
lookupTicker ticker (TickerTable table) =
  case maybe [] Map.elems (Map.lookup (foldTicker ticker) table) of
    [] -> NoMatch
    [issuer] -> UniqueMatch issuer
    first : second : rest -> AmbiguousMatch (first :| (second : rest))

foldTicker :: Text -> Text
foldTicker = T.map (\c -> if isAsciiUpper c then toLower c else c)

-- | Read the recent filings in the order reported by the SEC.
prepareSubmissions :: Cik -> Operation [Filing]
prepareSubmissions cik =
  dataApi ("/submissions/" <> cikPath cik <> ".json") (parseSubmissions cik)

-- | A taxonomy and tag, in that order. Both names are case-sensitive.
data Concept = Concept Text Text
  deriving (Eq, Ord, Show)

-- | Reported observations grouped by the SEC's unit key, in source order.
type UnitObservations = Map Text [Observation]

type CompanyFacts = Map Concept UnitObservations

data Period = Instant Day | Duration Day Day
  deriving (Eq, Show)

data Measurement = Measurement
  { measurementPeriod :: Period
  , measurementValue :: Scientific
  } deriving (Eq, Show)

data Observation = Observation
  { observationMeasurement :: Measurement
  , observationAccession :: Maybe Text
  , observationFiledOn :: Maybe Day
  , observationForm :: Maybe Text
  , observationFiscalYear :: Maybe Int
  , observationFiscalPeriod :: Maybe Text
  , observationFrame :: Maybe Text
  } deriving (Eq, Show)

prepareCompanyConcept :: Cik -> Concept -> Operation UnitObservations
prepareCompanyConcept cik concept =
  dataApi ("/api/xbrl/companyconcept/" <> cikPath cik <> conceptPath concept <> ".json") $
    withObject "company concept" $ \root -> do
      checkFiler cik =<< root .: "cik"
      checkConcept concept root
      parseUnits root

prepareCompanyFacts :: Cik -> Operation CompanyFacts
prepareCompanyFacts cik = dataApi ("/api/xbrl/companyfacts/" <> cikPath cik <> ".json") $
  withObject "company facts" $ \root -> do
    checkFiler cik =<< root .: "cik"
    taxonomies <- root .: "facts" :: Parser (Map Text (Map Text Value))
    Map.fromList . concat <$> traverse parseTaxonomy (Map.toList taxonomies)
  where
    parseTaxonomy (taxonomy, tags) = traverse (parseTag taxonomy) (Map.toList tags)
    parseTag taxonomy (tag, value) =
      (,) (Concept taxonomy tag) <$> withObject "fact" parseUnits value

parseUnits :: Object -> Parser UnitObservations
parseUnits root = traverse (traverse parseObservation) =<< root .: "units"

parseMeasurement :: Object -> Parser Measurement
parseMeasurement row = do
  start <- row .:? "start"
  end <- row .: "end"
  Measurement (maybe (Instant end) (`Duration` end) start) <$> row .: "val"

parseObservation :: Value -> Parser Observation
parseObservation = withObject "observation" $ \row -> Observation
  <$> parseMeasurement row
  <*> row .:? "accn"
  <*> row .:? "filed"
  <*> row .:? "form"
  <*> row .:? "fy"
  <*> row .:? "fp"
  <*> row .:? "frame"

-- | A validated SEC calendar-period code.
newtype FramePeriod = FramePeriod Text
  deriving (Eq, Show)

-- | Accept @CYyyyy@, @CYyyyyQq@ or @CYyyyyQqI@, with quarters 1 through 4.
parseFramePeriod :: Text -> Maybe FramePeriod
parseFramePeriod input = do
  code <- T.stripPrefix "CY" input
  let (year, suffix) = T.splitAt 4 code
  if T.length year == 4 && T.all asciiDigit year && validQuarter suffix
    then Just (FramePeriod input)
    else Nothing
  where
    asciiDigit c = c >= '0' && c <= '9'
    validQuarter "" = True
    validQuarter suffix = case T.unpack suffix of
      ['Q', q] -> q `elem` ("1234" :: String)
      ['Q', q, 'I'] -> q `elem` ("1234" :: String)
      _ -> False

data Frame = Frame
  { frameUnit :: Text
  , frameReportedCount :: Maybe Int -- ^ SEC's @pts@ metadata, when supplied.
  , frameRows :: [FrameRow]
  } deriving (Eq, Show)

data FrameRow = FrameRow
  { frameCik :: Cik
  , frameEntityName :: Maybe Text
  , frameAccession :: Text
  , frameMeasurement :: Measurement
  } deriving (Eq, Show)

-- | Accept a ratio unit such as @USD/shares@ or its URL spelling @USD-per-shares@.
-- The returned frame uses the SEC response spelling.
prepareFrame :: Concept -> Text -> FramePeriod -> Operation Frame
prepareFrame concept unit (FramePeriod period) = dataApi route $
  withObject "frame" $ \root -> do
    checkConcept concept root
    checkField root "uom" responseUnit
    checkField root "ccp" period
    Frame responseUnit <$> root .:? "pts" <*> (traverse parseFrameRow =<< root .: "data")
  where
    responseUnit = T.replace "-per-" "/" unit
    routeUnit = T.replace "/" "-per-" responseUnit
    route = "/api/xbrl/frames" <> conceptPath concept
      <> "/" <> segment routeUnit <> "/" <> encodeUtf8 period <> ".json"
    parseFrameRow = withObject "frame row" $ \row -> FrameRow
      <$> (parseNumericCik =<< row .: "cik")
      <*> row .:? "entityName"
      <*> row .: "accn"
      <*> parseMeasurement row

conceptPath :: Concept -> ByteString
conceptPath (Concept taxonomy tag) = "/" <> segment taxonomy <> "/" <> segment tag

segment :: Text -> ByteString
segment "." = "%2E"
segment ".." = "%2E%2E"
segment name = urlEncode True (encodeUtf8 name)

checkConcept :: Concept -> Object -> Parser ()
checkConcept (Concept taxonomy tag) root = do
  checkField root "taxonomy" taxonomy
  checkField root "tag" tag

checkField :: Object -> Text -> Text -> Parser ()
checkField root field expected = do
  -- Keep the echoed field name in the diagnostic.
  actual <- root .: Key.fromText field
  if actual == expected
    then pure ()
    else fail ("unexpected " <> T.unpack field <> ": expected " <> show expected <>
               ", received " <> show (actual :: Text))
