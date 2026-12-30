{-# LANGUAGE OverloadedStrings #-}

-- Replay the published five-issuer ledger using previously saved .txt files.
-- Run from the package root. The command performs no HTTP requests.
module Main (main) where

import Control.Monad (forM_, unless)
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as L
import Data.List (groupBy)
import qualified Data.Text as T
import SEC.Edgar.Submission
import System.Directory (withCurrentDirectory)
import System.Process (readProcess)
import System.Environment (getArgs)

main :: IO ()
main = do
  [directory] <- getArgs
  hashes <- B.readFile "test/fixtures/submissions/sources.sha256"
  _ <- withCurrentDirectory directory (readProcess "sha256sum" ["--check", "--strict", "-"] (B.unpack hashes))
  ledger <- B.readFile "test/fixtures/submissions/documents.tsv"
  let groups = groupBy (\a b -> take 1 a == take 1 b)
        [B.split '\t' line | line <- drop 1 (B.lines ledger)]
  unless (length groups == 18 && sum (map length groups) == 104) (fail "incomplete oracle")
  forM_ groups $ \rows -> do
    acc <- case rows of
      (key:_):_ -> pure key
      _ -> fail "empty oracle row"
    source <- B.readFile (directory ++ "/" ++ B.unpack acc ++ ".txt")
    submission <- either fail pure (parseSubmission (T.pack (B.unpack acc)) (L.fromStrict source))
    let docs = submissionDocuments submission
    unless (length docs == length rows) (fail "incomplete document enumeration")
    forM_ (zip docs rows) $ \(doc, row) -> case row of
      [_, seqNo, typ, name, descr, _, offset, size, textSize, _] -> do
        let integer = read . B.unpack
            expected = B.take (integer size) (B.drop (integer offset) source)
        unless (sequenceNumber doc == integer seqNo && documentType doc == typ &&
                filename doc == optional name && description doc == optional descr &&
                documentBlock doc == expected && B.length (documentText doc) == integer textSize &&
                selectDocument (integer seqNo) submission == Just doc)
          (fail ("document mismatch: " ++ B.unpack acc ++ "/" ++ B.unpack seqNo))
      _ -> fail "malformed oracle"
  putStrLn "Verified all 104 original document blocks in 18 complete submissions"
  where optional s = if B.null s then Nothing else Just s
