{-# LANGUAGE OverloadedStrings #-}
module SubmissionSpec (spec) where

import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as L
import Data.Either (isLeft)
import Test.Hspec
import SEC.Edgar.Submission

-- Synthetic bytes include mixed line endings, opaque payload, a trailing
-- page label, repeated exhibit types and an optional filename.
spec :: Spec
spec = describe "complete submission extraction" $ do
  let acc = "0000320193-96-000023"
      open = "<SEC-DOCUMENT>0000320193-96-000023.txt\n"
      meta = "<SEC-HEADER>0000320193-96-000023.hdr.sgml\nACCESSION NUMBER: 0000320193-96-000023\nPUBLIC DOCUMENT COUNT: "
      header n = open <> meta <> n <> "\n</SEC-HEADER>\n"
      block n name = "<DOCUMENT>\r\n<TYPE>EX-10\n<SEQUENCE>" <> n <> "\n" <> name <>
                     "<TEXT>\r\n" <> payload <> "  </TEXT>\r\n\nPAGE 4\n  </DOCUMENT>\r\n"
      payload = B.pack ['<','p','>','\xff','\r','\n']
      a = block "3" ""
      b = block "7" "<FILENAME>ex.txt\n<DESCRIPTION>Second exhibit\n"
      end = "</SEC-DOCUMENT>\n"
      parse = parseSubmission acc . L.fromStrict
  it "preserves wrapped and text bytes and selects by sequence" $ do
    Right sub <- pure (parse (header "2" <> a <> b <> end))
    map sequenceNumber (submissionDocuments sub) `shouldBe` [3,7]
    fmap documentBlock (selectDocument 3 sub) `shouldBe` Just a
    fmap documentText (selectDocument 7 sub) `shouldBe` Just payload
    map filename (submissionDocuments sub) `shouldBe` [Nothing,Just "ex.txt"]
    fmap description (selectDocument 7 sub) `shouldBe` Just (Just "Second exhibit")
    selectDocument 1 sub `shouldBe` Nothing
  it "matches only the final path component and keeps an unterminated last line" $ do
    let withName name = parse ("<SEC-DOCUMENT>" <> name <> "\n" <> meta <> "1\n</SEC-HEADER>\n" <> a <> "</SEC-DOCUMENT>")
    fmap (map documentBlock . submissionDocuments) (withName "edgar/0000320193-96-000023.txt")
      `shouldBe` Right [a]
    withName "0000320193-96-000023.txt/" `shouldSatisfy` isLeft
    withName "other0000320193-96-000023.txt" `shouldSatisfy` isLeft
  it "rejects a wrong accession, count, duplicate sequence and incomplete or nested boundaries" $ do
    mapM_ (\source -> parse source `shouldSatisfy` isLeft)
      [ header "2" <> a <> end, header "2" <> a <> a <> end
      , header "1" <> B.take 40 a <> end, header "1" <> a
      , header "1" <> "<DOCUMENT>\n" <> a <> end
      , header "1" <> "<DOCUMENT>\n<SEC-DOCUMENT>other.txt\n" <> B.drop 12 a <> end
      , header "1" <> block "" "" <> end
      , open <> meta <> "1\n" <> a <> "</SEC-HEADER>\n" <> b <> end
      , "<SEC-DOCUMENT>0000320193-96-000024.txt\n" <> meta <> "1\n</SEC-HEADER>\n" <> b <> end ]
