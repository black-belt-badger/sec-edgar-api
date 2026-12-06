{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import qualified Data.ByteString.Lazy as Bytes
import Data.IORef
import qualified Data.Text as T
import qualified OperationsSpec
import ReadFiling (firstEightK)
import SEC.Edgar
import Test.Hspec
import Test.QuickCheck

main :: IO ()
main = hspec $ do
  OperationsSpec.spec

  describe "company identifiers" $ do
    it "round trips valid identifiers through exactly ten digits" $ property $
      forAll (chooseInteger (1, 9999999999)) $ \n ->
        case parseCik (T.pack (show n)) of
          Nothing -> False
          Just c -> T.length (renderCik c) == 10 && parseCik (renderCik c) == Just c
    it "rejects zero, excessive length and non-ASCII digits" $
      map parseCik ["", "000", "-1", "12345678901", "１２３"] `shouldBe` replicate 5 Nothing

  describe "reading a filing" $ do
    let submissions = "https://data.sec.gov/submissions/CIK0000829224.json"
        archive = "https://www.sec.gov/Archives/edgar/data/829224/000000000126000001/sample.htm"
        cik = maybe (error "invalid fixture CIK") id (parseCik "829224")
        fromBytes body = clientWithFetcher (const (pure body))
        columns docs = "{\"cik\":829224,\"filings\":{\"recent\":{\"accessionNumber\":[\"0001234567-24-000001\"],\"form\":[\"8-K\"],\"filingDate\":[\"2024-08-13\"],\"primaryDocument\":" <> docs <> "}}}"
    it "runs the documented example and fetches only the requested document" $ do
      seen <- newIORef []
      let fetch url = do
            modifyIORef' seen (++ [url])
            if url == submissions then Bytes.readFile "test/fixtures/recent.json"
              else if url == archive then pure "fixture document"
              else ioError (userError "unexpected URL")
      firstEightK (clientWithFetcher fetch) cik `shouldReturn` Just "fixture document"
      readIORef seen `shouldReturn` [submissions, archive]
    it "returns no document when no readable 8-K is present" $
      firstEightK (fromBytes (columns "[\"\"]")) cik `shouldReturn` Nothing
    it "rejects misaligned filings and unsafe archive paths" $
      mapM_ (\docs -> recentFilings (fromBytes (columns docs)) cik `shouldThrow` anyIOException)
        ["[]", "[\"../elsewhere\"]", "[\"a%2fb\"]"]
    it "propagates retrieval failures to the caller" $
      firstEightK (clientWithFetcher (const (ioError (userError "unavailable")))) cik
        `shouldThrow` anyIOException
