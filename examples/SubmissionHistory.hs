{-# LANGUAGE OverloadedStrings #-}

module SubmissionHistory (main, indexExample, fileExample) where

import qualified Data.ByteString.Lazy as Bytes
import qualified Data.Text as T
import qualified Data.Text.IO as Text
import Network.HTTP.Client (getUri)
import Network.HTTP.Types.Status (status200)
import SEC.Edgar (Cik, Filing, accession, parseCik)
import SEC.Edgar.Operations
import System.Exit (die)

-- Supply a local response to the same operation whose GET we display.
fixture :: FilePath -> Operation a -> IO a
fixture name operation = do
  putStrLn ("GET " ++ show (getUri (operationRequest operation)))
  bytes <- Bytes.readFile ("examples/responses/" ++ name)
  either (die . show) pure (interpretResponse operation status200 bytes)

indexExample :: Cik -> IO SubmissionsIndex
indexExample cik = fixture "submissions-history.json" (prepareSubmissionsIndex cik)

fileExample :: HistoricalFile -> IO [Filing]
fileExample file = fixture (T.unpack (historicalFileName file)) (prepareHistoricalFile file)

main :: IO ()
main = do
  Just cik <- pure (parseCik "829224")
  index <- indexExample cik
  let printRows = mapM_ (Text.putStrLn . accession)
  printRows (indexRecent index)
  mapM_ (\file -> fileExample file >>= printRows) (indexFiles index)
