{-# LANGUAGE OverloadedStrings #-}

-- | On-demand access to the SEC's recent submissions and primary documents.
module SEC.Edgar
  ( Cik, parseCik, renderCik
  , Filing, accession, form, filedOn, documentUrl
  , Client, newClient, clientWithFetcher, recentFilings, readPrimaryDocument
  ) where

import Control.Concurrent (modifyMVar_, newMVar, threadDelay)
import Control.Exception (throwIO)
import Data.Aeson (eitherDecode)
import Data.Aeson.Types (parseEither)
import Data.ByteString (ByteString)
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as Lazy
import Data.Text (Text)
import qualified Data.Text as T
import GHC.Clock (getMonotonicTimeNSec)
import Network.HTTP.Client
import Network.HTTP.Client.TLS (tlsManagerSettings)
import SEC.Edgar.Internal
import SEC.Edgar.Operations (operationRequest, prepareSubmissions)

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
  let request = operationRequest (prepareSubmissions cik)
  bytes <- fetch (T.pack (show (getUri request)))
  either (throwIO . userError . ("Invalid SEC submissions: " ++)) pure
    (eitherDecode bytes >>= parseEither (parseSubmissions cik))

readPrimaryDocument :: Client -> Filing -> IO (Maybe Lazy.ByteString)
readPrimaryDocument (Client fetch) filing = traverse fetch (documentUrl filing)
