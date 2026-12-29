{-# LANGUAGE OverloadedStrings #-}

module SEC.Edgar.Internal
  ( Cik, parseCik, renderCik
  , Filing, accession, form, filedOn, documentUrl
  , parseSubmissions, parseFilingRows, parseNumericCik, checkFiler
  ) where

import Control.Applicative ((<|>))
import Data.Aeson (parseJSON, withObject, (.:))
import Data.Aeson.Types (Object, Parser, Value)
import Data.Char (isAsciiLower, isAsciiUpper)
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
parseCik input
  | T.null input || T.length input > 10 || not (T.all digit input) = Nothing
  | T.null unpadded = Nothing
  | otherwise = Just (Cik unpadded)
  where unpadded = T.dropWhile (== '0') input

-- | Render ten ASCII digits padded with leading zeros for SEC data routes.
renderCik :: Cik -> Text
renderCik (Cik number) = T.justifyRight 10 '0' number

-- | A validated filing from Submissions. Use the accessors in
-- "SEC.Edgar" to inspect the row.
data Filing = Filing
  { accession :: Text
  , form :: Text
  , filedOn :: Day
  , documentUrl :: Maybe Text
  } deriving (Eq, Show)

parseNumericCik :: Value -> Parser Cik
parseNumericCik value = do
  number <- parseJSON value :: Parser Integer
  maybe (fail "invalid numeric CIK") pure (parseCik (T.pack (show number)))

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
  let rows [] [] [] [] = pure []
      rows (n:ns) (f:fs) (d:ds) (p:ps) = do
        url <- archiveUrl cik n p
        (Filing n f d url :) <$> rows ns fs ds ps
      rows _ _ _ _ = fail (source <> " filing columns have different lengths")
  rows numbers forms dates documents

archiveUrl :: Cik -> Text -> Text -> Parser (Maybe Text)
archiveUrl (Cik number) acc document
  | map T.length pieces /= [10, 2, 6] || not (all (T.all digit) pieces) =
      fail "invalid accession number"
  | T.null document = pure Nothing
  | all safePart (T.splitOn "/" document) =
      pure (Just ("https://www.sec.gov/Archives/edgar/data/" <> number <> "/" <>
                  T.concat pieces <> "/" <> document))
  | otherwise = fail "invalid archive document path"
  where
    pieces = T.splitOn "-" acc
    safePart part = not (T.null part) && part /= "." && part /= ".." &&
                    T.all (\c -> isAsciiLower c || isAsciiUpper c || digit c ||
                                c `elem` ("._-" :: String)) part
