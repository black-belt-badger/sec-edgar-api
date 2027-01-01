{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE RoleAnnotations #-}

-- | Prepare an EDGAR GET and interpret a supplied status and body offline.
--
-- Start with a t'SEC.Edgar.Cik' from 'SEC.Edgar.parseCik' or a ticker lookup.
-- Keep the t'Operation' returned by 'prepareSubmissions'. Inspect its
-- 'operationRequest' and pass the same operation, HTTP status and body to
-- 'interpretResponse'. The caller supplies the status and bytes.
--
-- In the source archive, start at @manual/README.md@ and run the Submissions
-- quickstart with @examples/EdgarData.hs@. The five recorded inputs are under
-- @examples\/responses\/@ with their
-- <https://github.com/black-belt-badger/sec-edgar-api/blob/5fb540bb558b923f6df2f5a29f87457e69fd9c70/examples/responses/README.md#capture-and-excerpt-boundaries SEC capture attribution>.
-- For live requests, use the
-- <https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/live-setup.md Client HTTPS walkthrough>.
--
-- In this source preview, see @derived\/user\/index.md@ for offline tasks and
-- @derived\/developer\/index.md@ for declaration owners. Hosted preview pending.
module SEC.Edgar.Operations
  ( -- * Prepared requests and response handling
    Operation, operationRequest, interpretResponse, OperationError(..)
    -- * Ticker table and submissions
  , prepareTickerTable, TickerTable, lookupTicker, TickerMatch(..), Issuer(..)
  , prepareSubmissions, preparePrimaryDocumentIndex
  , prepareCompleteSubmissionIndex, CompleteSubmissionLink, completeSubmissionUrl, prepareCompleteSubmission
  , prepareSubmissionsIndex, SubmissionsIndex, indexRecent, indexFiles
  , HistoricalFile, historicalFileName, prepareHistoricalFile
    -- * Company Concept and Company Facts
  , prepareCompanyConcept, prepareCompanyFacts, Concept(..)
  , UnitObservations, CompanyFacts, Observation(..), Measurement(..), Period(..)
    -- * Calendar Frames
  , prepareFrame, FramePeriod, parseFramePeriod, Frame(..), FrameRow(..)
  ) where

import Data.Aeson (eitherDecode, withObject, (.:), (.:?))
import qualified Data.Aeson.Key as Key
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Object, Parser, Value, parseEither)
import Data.ByteString (ByteString)
import qualified Data.ByteString.Char8 as Char8
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (chr, ord)
import Data.List.NonEmpty (NonEmpty(..))
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Scientific (Scientific)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (encodeUtf8)
import Data.Time.Calendar (Day)
import Network.HTTP.Client (Request, defaultRequest, host, method, path, port, secure)
import Network.HTTP.Types.Status (Status, status200, statusCode)
import Network.HTTP.Types.URI (urlEncode)
import SEC.Edgar (Cik, Filing, accession, renderCik)
import SEC.Edgar.Submission.Header (checkSubmissionHeader)
import SEC.Edgar.DocumentIndex (resolveIndex, completeLink)
import SEC.Edgar.Internal (filingIssuer, archiveDirectory, legacyIndexPath, checkFiler, parseFilingRows, parseNumericCik, parseSubmissions)

-- | A request paired with its response decoder. The result type is tied to
-- the operation that prepared the request.
type role Operation nominal
data Operation a = Operation Request (Status -> Lazy.ByteString -> Either OperationError a)

-- | Failure interpreting an HTTP response supplied by the caller.
data OperationError
  = UnsuccessfulStatus Status -- ^ A status outside 200 through 299.
  | InvalidJson String -- ^ The successful reply body could not be decoded as JSON.
  | InvalidPayload String -- ^ A JSON value, filing index or complete text failed the operation's checks.
  deriving (Eq, Show)

-- | The HTTPS GET, with no identifying User-Agent set.
operationRequest :: Operation a -> Request
operationRequest (Operation request _) = request

-- | Reject unsuccessful HTTP statuses before examining the body. For a
-- successful status, apply the operation's decoder and identity checks.
interpretResponse :: Operation a -> Status -> Lazy.ByteString -> Either OperationError a
interpretResponse (Operation _ parser) status bytes =
  selectResponse (statusCode status) (Left (UnsuccessfulStatus status)) (parser status bytes)

{-@ selectResponse :: code:Int -> unsuccessful:a -> decoded:a
      -> {v:a | if 200 <= code && code <= 299 then v = decoded else v = unsuccessful} @-}
selectResponse :: Int -> a -> a -> a
selectResponse code unsuccessful decoded
  | 200 <= code && code <= 299 = decoded
  | otherwise = unsuccessful

get :: ByteString -> ByteString -> (Value -> Parser a) -> Operation a
get destination route parser = Operation (requestTo destination route) $ \_ bytes -> do
  value <- either (Left . InvalidJson) Right (eitherDecode bytes)
  either (Left . InvalidPayload) Right (parseEither parser value)

requestTo :: ByteString -> ByteString -> Request
requestTo destination route =
  case getTarget destination route of
    GetTarget verb tls authority service resource -> defaultRequest
      { method = Char8.pack verb, secure = tls, host = authority, port = service, path = resource }

{-@ data GetTarget = GetTarget
      { getVerb :: {v:String | v = "GET"}
      , getTls :: {v:Bool | v}
      , getAuthority :: ByteString
      , getPort :: {v:Int | v = 443}
      , getPath :: ByteString
      } @-}
data GetTarget = GetTarget String Bool ByteString Int ByteString

{-@ getTarget :: destination:ByteString -> route:ByteString
      -> {v:GetTarget | getAuthority v = destination && getPath v = route} @-}
getTarget :: ByteString -> ByteString -> GetTarget
getTarget destination route = GetTarget "GET" True destination 443 route

dataApi :: ByteString -> (Value -> Parser a) -> Operation a
dataApi = get "data.sec.gov"

cikPath :: Cik -> ByteString
cikPath cik = "CIK" <> encodeUtf8 (renderCik cik)

-- | A catalogue indexed by ticker and CIK for use with 'lookupTicker'.
newtype TickerTable = TickerTable (Map Text (Map Cik Issuer))
  deriving (Eq, Show)

-- | The filer identifier, ticker spelling and title from a catalogue row.
data Issuer = Issuer
  { issuerCik :: Cik
  , issuerTicker :: Text
  , issuerTitle :: Text
  } deriving (Eq, Ord, Show)

-- | Ticker lookup grouped by distinct filer CIKs.
data TickerMatch
  = NoMatch -- ^ No matching row.
  | UniqueMatch Issuer -- ^ A single filer.
  | AmbiguousMatch (NonEmpty Issuer) -- ^ At least two distinct filers from 'lookupTicker'.
  deriving (Eq, Show)

-- | Prepare a GET for @www.sec.gov\/files\/company_tickers.json@.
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
foldTicker = T.map (chr . foldTickerCode . ord)

{-@ foldTickerCode :: code:Int
      -> {v:Int | if 65 <= code && code <= 90 then v = code + 32 else v = code} @-}
foldTickerCode :: Int -> Int
foldTickerCode code
  | 65 <= code && code <= 90 = code + 32
  | otherwise = code

-- | Require the requested CIK and aligned recent accession, form, filing date
-- and primary document columns. Preserve the row order in @filings.recent@.
-- Ignore @filings.files@. Use 'prepareSubmissionsIndex' to read it too.
prepareSubmissions :: Cik -> Operation [Filing]
prepareSubmissions cik = submissionsRoot cik (fmap fst . parseSubmissions cik)

-- | Prepare an explicit filing-index GET for a row displaying @0001.txt@.
-- Interpret the response to obtain the same filing with its verified document
-- URL. Missing, ambiguous or unrelated index evidence yields 'InvalidPayload'.
-- Other filenames (including an absent name) require no such request.
preparePrimaryDocumentIndex :: Filing -> Maybe (Operation Filing)
preparePrimaryDocumentIndex filing = do
  (issuer, route) <- legacyIndexPath filing
  pure $ Operation (requestTo "www.sec.gov" (encodeUtf8 route)) $ \_ ->
    either (Left . InvalidPayload) Right . resolveIndex issuer filing

-- | An index-validated archive path, accession and expected complete byte count.
data CompleteSubmissionLink = CompleteSubmissionLink Text Text Integer deriving (Eq, Show)

-- | Canonical HTTPS URL actually advertised by the index.
completeSubmissionUrl :: CompleteSubmissionLink -> Text
completeSubmissionUrl (CompleteSubmissionLink _ route _) = "https://www.sec.gov" <> route

-- | Request the index even when the primary filename is empty. Bind the
-- complete-text row to the accession and a participant named by the index.
prepareCompleteSubmissionIndex :: Filing -> Operation CompleteSubmissionLink
prepareCompleteSubmissionIndex filing = Operation (requestTo "www.sec.gov" (encodeUtf8 route)) $ \status bytes -> do
  if status /= status200 then Left (InvalidPayload "incomplete filing index") else Right ()
  (target, size) <- either (Left . InvalidPayload) Right (completeLink issuer filing bytes)
  pure (CompleteSubmissionLink acc target size)
  where
    issuer = filingIssuer filing
    acc = accession filing
    route = archiveDirectory issuer acc <> acc <> "-index.htm"

-- | Accept a full HTTP 200 response with the indexed decoded byte length and
-- the requested accession in the SEC header. Preserve all original bytes.
prepareCompleteSubmission :: CompleteSubmissionLink -> Operation Lazy.ByteString
prepareCompleteSubmission (CompleteSubmissionLink acc route size) =
  Operation (requestTo "www.sec.gov" (encodeUtf8 route)) $ \status bytes ->
    if not (completeResponseSize (statusCode status) (toInteger (Lazy.length bytes)) size)
      then Left (InvalidPayload "incomplete submission response")
      else case checkSubmissionHeader acc bytes of
        Left err -> Left (InvalidPayload err)
        Right () -> Right bytes

{-@ completeResponseSize :: code:Int -> actual:Integer -> indexed:Integer
      -> {v:Bool | v <=> (code == 200 && actual == indexed)} @-}
completeResponseSize :: Int -> Integer -> Integer -> Bool
completeResponseSize code actual indexed = code == 200 && actual == indexed

submissionsRoot :: Cik -> (Value -> Parser a) -> Operation a
submissionsRoot cik = dataApi ("/submissions/" <> cikPath cik <> ".json")

-- | Recent rows and references to older files, each in response order.
data SubmissionsIndex = SubmissionsIndex
  { indexRecent :: [Filing] -- ^ The same rows as 'prepareSubmissions'.
  , indexFiles :: [HistoricalFile] -- ^ Empty when the issuer advertises no files.
  } deriving (Eq, Show)

-- | A filename validated against the issuer of a Submissions index.
data HistoricalFile = HistoricalFile Cik Text deriving (Eq, Show)

-- | Identify the file, for example when reporting a failed request.
historicalFileName :: HistoricalFile -> Text
historicalFileName (HistoricalFile _ name) = name

-- | Read the same root as 'prepareSubmissions', requiring a @filings.files@
-- array. Each name must match @CIK{padded CIK}-submissions-NNN.json@
-- with three ASCII digits. A bad entry rejects the whole index.
prepareSubmissionsIndex :: Cik -> Operation SubmissionsIndex
prepareSubmissionsIndex cik = submissionsRoot cik $ \root -> do
  (recent, filings) <- parseSubmissions cik root
  files <- filings .: "files"
  SubmissionsIndex recent <$> traverse parseFile files
  where
    prefix = "CIK" <> renderCik cik <> "-submissions-"
    parseFile = withObject "historical file" $ \entry -> do
      name <- entry .: "name"
      case T.stripPrefix prefix name >>= T.stripSuffix ".json" of
        Just digits | T.length digits == 3 && T.all asciiDigit digits ->
          pure (HistoricalFile cik name)
        _ -> fail "invalid historical submissions filename for requested CIK"

-- | Prepare one advertised GET under @https://data.sec.gov/submissions/@.
-- Decode the top-level columns in source order using the index issuer for
-- archive URLs. A historical file need not echo @cik@. If present it must match.
prepareHistoricalFile :: HistoricalFile -> Operation [Filing]
prepareHistoricalFile (HistoricalFile cik name) =
  dataApi ("/submissions/" <> encodeUtf8 name) $
    withObject "historical submissions" $ \columns -> do
      mapM_ (checkFiler cik) (KeyMap.lookup "cik" columns)
      parseFilingRows cik "historical" columns

asciiDigit :: Char -> Bool
asciiDigit c = c >= '0' && c <= '9'

-- | A taxonomy and tag, in that order. Both names are case-sensitive.
data Concept = Concept Text Text
  deriving (Eq, Ord, Show)

-- | Reported observations grouped by the SEC's unit key, in source order.
type UnitObservations = Map Text [Observation]

-- | Unit groups indexed by taxonomy and tag.
type CompanyFacts = Map Concept UnitObservations

-- | Measurement dates from the response.
data Period
  = Instant Day -- ^ The reported end date, with no supplied start date.
  | Duration Day Day -- ^ The reported start and end dates in that order.
  deriving (Eq, Show)

-- | A reported period and its exact decimal @Scientific@ value.
data Measurement = Measurement
  { measurementPeriod :: Period
  , measurementValue :: Scientific
  } deriving (Eq, Show)

-- | A measurement with the available filing provenance and fiscal context.
-- The optional fields correspond to @accn@, @filed@, @form@, @fy@, @fp@
-- and @frame@ in the SEC response.
data Observation = Observation
  { observationMeasurement :: Measurement
  , observationAccession :: Maybe Text
  , observationFiledOn :: Maybe Day
  , observationForm :: Maybe Text
  , observationFiscalYear :: Maybe Int
  , observationFiscalPeriod :: Maybe Text
  , observationFrame :: Maybe Text
  } deriving (Eq, Show)

-- | Read one measure for a filer. Check the echoed CIK, taxonomy and tag.
prepareCompanyConcept :: Cik -> Concept -> Operation UnitObservations
prepareCompanyConcept cik concept =
  dataApi ("/api/xbrl/companyconcept/" <> cikPath cik <> conceptPath concept <> ".json") $
    withObject "company concept" $ \root -> do
      checkFiler cik =<< root .: "cik"
      checkConcept concept root
      parseUnits root

-- | Discover measures and units for a filer. Check the echoed CIK.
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
  makeMeasurement start end <$> row .: "val"

{-@
measure periodStart :: Period -> Maybe Day
  periodStart (Instant end) = Nothing
  periodStart (Duration start end) = Just start

measure periodEnd :: Period -> Day
  periodEnd (Instant end) = end
  periodEnd (Duration start end) = end

measure reportedPeriod :: Measurement -> Period
  reportedPeriod (Measurement period value) = period

measure reportedValue :: Measurement -> Scientific
  reportedValue (Measurement period value) = value
@-}

{-@ makeMeasurement :: start:Maybe Day -> end:Day -> value:Scientific
      -> {m:Measurement | periodStart (reportedPeriod m) = start &&
                          periodEnd (reportedPeriod m) = end && reportedValue m = value} @-}
makeMeasurement :: Maybe Day -> Day -> Scientific -> Measurement
makeMeasurement Nothing end value = Measurement (Instant end) value
makeMeasurement (Just start) end value = Measurement (Duration start end) value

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
parseFramePeriod input
  | validFrameCode (map ord (T.unpack input)) = Just (FramePeriod input)
  | otherwise = Nothing

-- The grammar is over code points. 67, 89, 81 and 73 denote C, Y, Q and I.
{-@
predicate FrameYearDigit N = 48 <= N && N <= 57
predicate FrameQuarter N = 49 <= N && N <= 52
predicate FrameSuffix S =
  len S = 0 ||
    (head S = 81 && FrameQuarter (head (tail S)) &&
      (len S = 2 || (len S = 3 && head (tail (tail S)) = 73)))
predicate FrameYearAndSuffix S =
  len S >= 4 &&
    FrameYearDigit (head S) && FrameYearDigit (head (tail S)) &&
    FrameYearDigit (head (tail (tail S))) && FrameYearDigit (head (tail (tail (tail S)))) &&
    FrameSuffix (tail (tail (tail (tail S))))
@-}

{-@ validFrameCode :: code:[Int]
      -> {ok:Bool | ok <=> (len code >= 2 && head code = 67 && head (tail code) = 89 &&
                             FrameYearAndSuffix (tail (tail code)))} @-}
validFrameCode :: [Int] -> Bool
validFrameCode (c : y : rest) = c == 67 && y == 89 && validFrameYearAndSuffix rest
validFrameCode _ = False

{-@ validFrameYearAndSuffix :: code:[Int] -> {ok:Bool | ok <=> FrameYearAndSuffix code} @-}
validFrameYearAndSuffix :: [Int] -> Bool
validFrameYearAndSuffix (a : b : c : d : suffix) =
  frameYearDigit a && frameYearDigit b && frameYearDigit c && frameYearDigit d &&
  validFrameSuffix suffix
validFrameYearAndSuffix _ = False

{-@ frameYearDigit :: digit:Int -> {ok:Bool | ok <=> FrameYearDigit digit} @-}
frameYearDigit :: Int -> Bool
frameYearDigit digit = 48 <= digit && digit <= 57

{-@ validFrameSuffix :: suffix:[Int] -> {ok:Bool | ok <=> FrameSuffix suffix} @-}
validFrameSuffix :: [Int] -> Bool
validFrameSuffix [] = True
validFrameSuffix [tag, q] = tag == 81 && validFrameQuarter q
validFrameSuffix [tag, q, ending] = tag == 81 && validFrameQuarter q && ending == 73
validFrameSuffix _ = False

{-@ validFrameQuarter :: quarter:Int -> {ok:Bool | ok <=> FrameQuarter quarter} @-}
validFrameQuarter :: Int -> Bool
validFrameQuarter quarter = 49 <= quarter && quarter <= 52

-- | Calendar-period results with the checked unit and rows in response order.
data Frame = Frame
  { frameUnit :: Text
  , frameReportedCount :: Maybe Int -- ^ SEC's @pts@ metadata, when supplied.
  , frameRows :: [FrameRow]
  } deriving (Eq, Show)

-- | An issuer's reported frame value. Join to that issuer's Submissions
-- by CIK and accession to find the filing date when available.
data FrameRow = FrameRow
  { frameCik :: Cik
  , frameEntityName :: Maybe Text
  , frameAccession :: Text
  , frameMeasurement :: Measurement
  } deriving (Eq, Show)

-- | Accept a ratio unit such as @USD/shares@ or its URL spelling @USD-per-shares@.
-- Check the echoed taxonomy, tag, unit and calendar period. The returned
-- frame uses the SEC response unit spelling.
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
