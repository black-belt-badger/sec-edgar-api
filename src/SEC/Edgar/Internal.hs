{-# LANGUAGE OverloadedStrings #-}
{-@ LIQUID "--reflection" @-}
{-@ LIQUID "--ple-local" @-}

module SEC.Edgar.Internal
  ( Cik, parseCik, renderCik
  , cikAsciiDigits, cikPaddingSpec
  , rowAccessions, rowForms, rowDates, rowDocuments
  , Filing, accession, form, filedOn, documentUrl, filingIssuer, archiveDirectory, legacyIndexPath, withDocumentUrl
  , parseSubmissions, parseFilingRows, parseNumericCik, checkFiler
  ) where

import Control.Applicative ((<|>))
import Data.Aeson (parseJSON, withObject, (.:))
import Data.Aeson.Types (Object, Parser, Value)
import Data.Char (isAsciiLower, isAsciiUpper, ord)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time.Calendar (Day)

-- | A positive SEC Central Index Key. 'parseCik' removes leading zeros.
-- 'Eq' compares the remaining digits for equality and 'Ord' compares them
-- lexicographically. Thus @2@ and @0000000002@ share a map key or set
-- element, and @10@ sorts before @2@. For numeric order, compare the
-- ten-digit values returned by 'renderCik'.
--
-- >>> :set -XOverloadedStrings
-- >>> import SEC.Edgar (parseCik, renderCik)
-- >>> Just two <- pure (parseCik "2")
-- >>> Just padded <- pure (parseCik "0000000002")
-- >>> Just ten <- pure (parseCik "10")
-- >>> two == padded
-- True
-- >>> compare two padded
-- EQ
-- >>> compare two ten
-- GT
-- >>> compare (renderCik two) (renderCik ten)
-- LT
newtype Cik = Cik Text deriving (Eq, Ord, Show)

digit :: Char -> Bool
digit c = c >= '0' && c <= '9'

-- | Accept one to ten ASCII digits for a positive Central Index Key.
parseCik :: Text -> Maybe Cik
-- Keep an eleventh character so the worker can reject overlong input.
parseCik input = Cik . T.pack <$> parseCikDigits (take 11 (T.unpack input))

{-@ opaque-reflect ord @-}
{-@ reflect cikAsciiDigits @-}
cikAsciiDigits :: String -> Bool
cikAsciiDigits [] = True
cikAsciiDigits (c : rest) =
  let code = ord c
  in 48 <= code && code <= 57 && cikAsciiDigits rest

{-@
measure cikAccepted :: Maybe a -> Bool
  cikAccepted (Just value) = true
  cikAccepted Nothing = false
@-}

{-@ allCikAsciiDigits :: input:String -> {ok:Bool | ok <=> cikAsciiDigits input} @-}
{-@ ple allCikAsciiDigits @-}
allCikAsciiDigits :: String -> Bool
allCikAsciiDigits [] = True
allCikAsciiDigits (c : rest) =
  let code = ord c
  in 48 <= code && code <= 57 && allCikAsciiDigits rest

{-@ parseCikDigits :: input:String
      -> {out:Maybe String | cikAccepted out <=>
          (0 < len input && len input <= 10 && cikAsciiDigits input && len (stripCikZeros input) > 0)} @-}
parseCikDigits :: String -> Maybe String
parseCikDigits input
  | null input || length input > 10 || not (allCikAsciiDigits input) = Nothing
  | null unpadded = Nothing
  | otherwise = Just unpadded
  where unpadded = stripCikZeros input

-- | Render ten ASCII digits padded with leading zeros for SEC data routes.
renderCik :: Cik -> Text
renderCik (Cik number) = T.pack (padCikDigits (T.unpack number))

-- The model describes a prefix of exactly n zeros followed by the same suffix.
-- It is exported only from this hidden module for the refinement.
{-@ reflect cikPaddingSpec @-}
{-@ cikPaddingSpec :: n:Nat -> String -> String / [n] @-}
cikPaddingSpec :: Int -> String -> String
cikPaddingSpec n suffix
  | n == 0 = suffix
  | otherwise = '0' : cikPaddingSpec (n - 1) suffix

-- The original list is exactly the removed zeros followed by the result.
-- A nonempty result cannot be obtained by prefixing its tail with a zero.
{-@ reflect stripCikZeros @-}
{-@ stripCikZeros :: input:String
      -> {out:String | len out <= len input
                    && (len out > 0 => out /= cikPaddingSpec 1 (tail out))
                    && input == cikPaddingSpec (len input - len out) out} @-}
{-@ ple stripCikZeros @-}
stripCikZeros :: String -> String
stripCikZeros [] = []
stripCikZeros digits@(first : rest)
  | first == '0' = stripCikZeros rest
  | otherwise = digits

{-@ prependCikZeros :: n:Nat -> suffix:String
      -> {out:String | len out == n + len suffix && out == cikPaddingSpec n suffix} / [n] @-}
{-@ ple prependCikZeros @-}
prependCikZeros :: Int -> String -> String
prependCikZeros n suffix
  | n == 0 = suffix
  | otherwise = '0' : prependCikZeros (n - 1) suffix

{-@ padCikDigits :: digits:[Char]
      -> {out:[Char] | len out == (if len digits <= 10 then 10 else len digits)
                    && (len digits < 10 => out == cikPaddingSpec (10 - len digits) digits)
                    && (len digits >= 10 => out == cikPaddingSpec 0 digits)} @-}
padCikDigits :: String -> String
padCikDigits digits = prependCikZeros (max 0 (10 - length digits)) digits

-- | A validated filing from Submissions. Use the accessors in
-- "SEC.Edgar" to inspect the row.
data Filing = Filing
  { accession :: Text
  , form :: Text
  , filedOn :: Day
  , filingIssuer :: Cik
  , legacyIndexPath :: Maybe (Cik, Text)
  , documentUrl :: Maybe Text
  } deriving (Eq, Show)

-- Check the numeric CIK range before converting the integer to decimal text.
{-@ numericCikInRange :: n:Integer -> {ok:Bool | ok <=> (1 <= n && n <= 9999999999)} @-}
numericCikInRange :: Integer -> Bool
numericCikInRange n = 1 <= n && n <= 9999999999

parseNumericCik :: Value -> Parser Cik
parseNumericCik value = do
  number <- parseJSON value :: Parser Integer
  if numericCikInRange number
    then maybe (fail "invalid numeric CIK") pure (parseCik (T.pack (show number)))
    else fail "invalid numeric CIK"

checkFiler :: Cik -> Value -> Parser ()
checkFiler cik reported = do
  company <- parseJSON reported <|> (T.pack . show <$> (parseJSON reported :: Parser Integer))
  if parseCik company == Just cik then pure () else fail "unexpected filer CIK"

-- Leave filings.files untouched for the recent-only operation.
parseSubmissions :: Cik -> Value -> Parser ([Filing], Object)
parseSubmissions cik = withObject "submissions" $ \root -> do
  checkFiler cik =<< root .: "cik"
  filings <- root .: "filings"
  recent <- parseFilingRows cik "recent" =<< filings .: "recent"
  pure (recent, filings)

parseFilingRows :: Cik -> String -> Object -> Parser [Filing]
parseFilingRows cik source columns = do
  numbers <- columns .: "accessionNumber"
  forms <- columns .: "form"
  dates <- columns .: "filingDate"
  documents <- columns .: "primaryDocument"
  let rows FilingEnd = pure []
      rows (FilingRow n f d p rest) = do
        url <- archiveUrl cik n p
        let index = if p == "0001.txt" then Just (cik, archiveDirectory cik n <> n <> "-index.htm") else Nothing
            corrected = verifiedDocumentUrl cik n f p <|> url
        (Filing n f d cik index corrected :) <$> rows rest
      rows FilingMismatch = fail (source <> " filing columns have different lengths")
  rows (alignFilingRows numbers forms dates documents)

-- Keep the mismatch at the end of the aligned prefix so that a bad accession
-- or path in that prefix retains its diagnostic precedence.
data FilingRows a b c d
  = FilingEnd
  | FilingMismatch
  | FilingRow a b c d (FilingRows a b c d)

{-@ measure filingRowsComplete :: FilingRows a b c d -> Bool {
      filingRowsComplete FilingEnd = True;
      filingRowsComplete FilingMismatch = False;
      filingRowsComplete (FilingRow n f d p rest) = filingRowsComplete rest;
    } @-}

{-@ measure filingRowCount :: FilingRows a b c d -> Int {
      filingRowCount FilingEnd = 0;
      filingRowCount FilingMismatch = 0;
      filingRowCount (FilingRow n f d p rest) = 1 + filingRowCount rest;
    } @-}

-- Project each column for the refinement. The decoder only walks FilingRows.
{-@ measure rowAccessions @-}
rowAccessions :: FilingRows a b c d -> [a]
rowAccessions FilingEnd = []
rowAccessions FilingMismatch = []
rowAccessions (FilingRow n _ _ _ rest) = n : rowAccessions rest

{-@ measure rowForms @-}
rowForms :: FilingRows a b c d -> [b]
rowForms FilingEnd = []
rowForms FilingMismatch = []
rowForms (FilingRow _ f _ _ rest) = f : rowForms rest

{-@ measure rowDates @-}
rowDates :: FilingRows a b c d -> [c]
rowDates FilingEnd = []
rowDates FilingMismatch = []
rowDates (FilingRow _ _ d _ rest) = d : rowDates rest

{-@ measure rowDocuments @-}
rowDocuments :: FilingRows a b c d -> [d]
rowDocuments FilingEnd = []
rowDocuments FilingMismatch = []
rowDocuments (FilingRow _ _ _ p rest) = p : rowDocuments rest

{-@ alignFilingRows :: ns:[a] -> fs:[b] -> ds:[c] -> ps:[d]
      -> {v:FilingRows a b c d |
           (filingRowsComplete v <=> (len ns == len fs && len ns == len ds && len ns == len ps))
        && (filingRowsComplete v => (filingRowCount v == len ns
             && rowAccessions v == ns && rowForms v == fs
             && rowDates v == ds && rowDocuments v == ps))}
      / [len ns] @-}
alignFilingRows :: [a] -> [b] -> [c] -> [d] -> FilingRows a b c d
alignFilingRows [] [] [] [] = FilingEnd
alignFilingRows (n:ns) (f:fs) (d:ds) (p:ps) =
  FilingRow n f d p (alignFilingRows ns fs ds ps)
alignFilingRows _ _ _ _ = FilingMismatch

archiveUrl :: Cik -> Text -> Text -> Parser (Maybe Text)
archiveUrl cik acc document
  | map T.length pieces /= [10, 2, 6] || not (all (T.all digit) pieces) =
      fail "invalid accession number"
  | T.null document = pure Nothing
  | all safePart (T.splitOn "/" document) =
      pure (Just ("https://www.sec.gov" <> archiveDirectory cik acc <> document))
  | otherwise = fail "invalid archive document path"
  where
    pieces = T.splitOn "-" acc
    safePart part = not (T.null part) && part /= "." && part /= ".." &&
                    T.all (\c -> isAsciiLower c || isAsciiUpper c || digit c ||
                                c `elem` ("._-" :: String)) part

archiveDirectory :: Cik -> Text -> Text
archiveDirectory (Cik number) acc =
  "/Archives/edgar/data/" <> number <> "/" <> T.filter (/= '-') acc <> "/"

withDocumentUrl :: Filing -> Text -> Filing
withDocumentUrl filing url = filing { documentUrl = Just url }

-- Recorded sequence-1 index links. The owner is the directory in the actual
-- href, which can differ from both the subject and the accession prefix.
verifiedDocumentUrl :: Cik -> Text -> Text -> Text -> Maybe Text
verifiedDocumentUrl (Cik issuer) acc typ "0001.txt" = ("https://www.sec.gov" <>) <$> lookup (issuer, acc, typ)
  [ (("21344", "0000021344-00-000024", "10-Q"),
      "/Archives/edgar/data/21344/000002134400000024/0000021344-00-000024-0001.txt")
  , (("51143", "0001005477-00-005771", "10-Q"),
      "/Archives/edgar/data/51143/000100547700005771/0001005477-00-005771-0001.txt")
  , (("789019", "0001032210-00-500038", "10-Q"),
      "/Archives/edgar/data/789019/000103221000500038/0001032210-00-500038-0001.txt")
  , (("320193", "0000950144-01-000951", "SC 13G/A"),
      "/Archives/edgar/data/320193/000095014401000951/0000950144-01-000951-0001.txt")
  , (("829224", "0000017283-01-000271", "SC 13G/A"),
      "/Archives/edgar/data/17283/000001728301000271/0000017283-01-000271-0001.txt")
  ]
verifiedDocumentUrl _ _ _ _ = Nothing
