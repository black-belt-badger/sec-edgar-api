{-# LANGUAGE OverloadedStrings #-}

module ReadFiling (firstEightK) where

import qualified Data.ByteString.Lazy as Bytes
import Data.List (find)
import SEC.Edgar

firstEightK :: Client -> Cik -> IO (Maybe Bytes.ByteString)
firstEightK client cik = do
  filings <- recentFilings client cik
  case find (\f -> form f == "8-K" && documentUrl f /= Nothing) filings of
    Nothing -> pure Nothing
    Just filing -> readPrimaryDocument client filing
