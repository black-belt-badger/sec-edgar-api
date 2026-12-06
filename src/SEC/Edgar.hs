{-# LANGUAGE OverloadedStrings #-}

-- | On-demand access to the SEC's recent submissions and primary documents.
module SEC.Edgar
  ( Cik, parseCik, renderCik
  , Filing, accession, form, filedOn, documentUrl
  , Client, newClient, clientWithFetcher, recentFilings, readPrimaryDocument
  ) where

import Control.Applicative ((<|>))
import Control.Concurrent (modifyMVar_, newMVar, threadDelay)
import Control.Exception (throwIO)
import Data.Aeson (parseJSON, eitherDecode, withObject, (.:))
import Data.Aeson.Types (Parser, Value, parseEither)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as Lazy
import Data.Char (isAsciiLower, isAsciiUpper)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time.Calendar (Day)
import GHC.Clock (getMonotonicTimeNSec)
import Network.HTTP.Client
import Network.HTTP.Client.TLS (tlsManagerSettings)

newtype Cik = Cik Text deriving (Eq, Show)

digit :: Char -> Bool
digit c = c >= '0' && c <= '9'

-- | Accept one to ten ASCII digits for a positive Central Index Key.
parseCik :: Text -> Maybe Cik
parseCik input
  | T.null input || T.length input > 10 || not (T.all digit input) = Nothing
  | T.null unpadded = Nothing
  | otherwise = Just (Cik unpadded)
  where unpadded = T.dropWhile (== '0') input

renderCik :: Cik -> Text
renderCik (Cik number) = T.justifyRight 10 '0' number

data Filing = Filing
  { accession :: Text
  , form :: Text
  , filedOn :: Day
  , documentUrl :: Maybe Text
  } deriving (Eq, Show)

newtype Client = Client (Text -> IO Lazy.ByteString)

-- | Supply a transport, e.g. a lookup in a set of recorded responses.
clientWithFetcher :: (Text -> IO Lazy.ByteString) -> Client
clientWithFetcher = Client

-- | Supply an identifying User-Agent with an organization and contact email.
-- Reuse the client across requests. Request starts are spaced within this client.
newClient :: ByteString -> IO Client
newClient agent = do
  if BS.null agent || BS.any (\c -> c < 32 || c > 126) agent
    then ioError (userError "Expected a printable, identifying SEC User-Agent")
    else pure ()
  manager <- newManager tlsManagerSettings
  nextStart <- newMVar 0
  pure $ Client $ \url -> do
    req <- parseRequest (T.unpack url)
    modifyMVar_ nextStart $ \earliest -> do
      now <- getMonotonicTimeNSec
      if earliest > now
        then threadDelay (fromIntegral ((earliest - now + 999) `div` 1000))
        else pure ()
      (+ 125000000) <$> getMonotonicTimeNSec
    let identified = req { requestHeaders = [("User-Agent", agent)], redirectCount = 0
                         , checkResponse = throwErrorStatusCodes }
    responseBody <$> httpLbs identified manager

recentFilings :: Client -> Cik -> IO [Filing]
recentFilings (Client fetch) cik = do
  bytes <- fetch ("https://data.sec.gov/submissions/CIK" <> renderCik cik <> ".json")
  either (throwIO . userError . ("Invalid SEC submissions: " ++)) pure
    (eitherDecode bytes >>= parseEither (parseSubmissions cik))

readPrimaryDocument :: Client -> Filing -> IO (Maybe Lazy.ByteString)
readPrimaryDocument (Client fetch) filing = traverse fetch (documentUrl filing)

parseSubmissions :: Cik -> Value -> Parser [Filing]
parseSubmissions cik = withObject "submissions" $ \root -> do
  reported <- root .: "cik"
  company <- parseJSON reported <|> (T.pack . show <$> (parseJSON reported :: Parser Integer))
  if parseCik company /= Just cik then fail "unexpected filer CIK" else pure ()
  filings <- root .: "filings"
  recent <- filings .: "recent"
  numbers <- recent .: "accessionNumber"
  forms <- recent .: "form"
  dates <- recent .: "filingDate"
  documents <- recent .: "primaryDocument"
  let rows [] [] [] [] = pure []
      rows (n:ns) (f:fs) (d:ds) (p:ps) = do
        url <- archiveUrl cik n p
        (Filing n f d url :) <$> rows ns fs ds ps
      rows _ _ _ _ = fail "recent filing columns have different lengths"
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
