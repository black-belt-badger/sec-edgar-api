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
      payload = B.pack ['<','p','>','\xff','\r','\n','\0','\n'] <> "- -opaque\n"
      a = block "7" ""
      b = block "3" "<FILENAME>ex.txt\n<DESCRIPTION>Second exhibit\n"
      end = "</SEC-DOCUMENT>\n"
      parse = parseSubmission acc . L.fromStrict
  it "preserves wrapped and text bytes and selects by sequence" $ do
    Right sub <- pure (parse (header "2" <> a <> b <> end))
    submissionAccession sub `shouldBe` acc
    map sequenceNumber (submissionDocuments sub) `shouldBe` [7,3]
    map documentType (submissionDocuments sub) `shouldBe` ["EX-10","EX-10"]
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentText (selectDocument 3 sub) `shouldBe` Just payload
    map filename (submissionDocuments sub) `shouldBe` [Nothing,Just "ex.txt"]
    fmap description (selectDocument 3 sub) `shouldBe` Just (Just "Second exhibit")
    selectDocument 4 sub `shouldBe` Nothing
  it "keeps dash escaping within the historical envelope and requires its closing line" $ do
    let signed = "-----BEGIN PRIVACY-ENHANCED MESSAGE-----\r\n" <> header "1" <> a <> end
        closing = "-----END PRIVACY-ENHANCED MESSAGE-----"
    Right sub <- pure (parse (signed <> closing))
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentText (selectDocument 7 sub) `shouldBe` Just payload
    parse signed `shouldBe` Left "unexpected submission trailer"
    parse (header "1" <> a <> end <> closing) `shouldBe` Left "unexpected submission trailer"
  it "matches only the final path component and keeps an unterminated last line" $ do
    let withName name = parse ("<SEC-DOCUMENT>" <> name <> "\n" <> meta <> "1\n</SEC-HEADER>\n" <> a <> "</SEC-DOCUMENT>")
    fmap (map documentBlock . submissionDocuments) (withName "edgar/0000320193-96-000023.txt")
      `shouldBe` Right [a]
    withName "0000320193-96-000023.txt/" `shouldSatisfy` isLeft
    withName "other0000320193-96-000023.txt" `shouldSatisfy` isLeft
  it "rejects count mismatches and invalid later blocks without returning earlier documents" $ do
    parse (header "2" <> a <> end) `shouldBe` Left "document count mismatch"
    parse (header "1" <> a <> b <> end) `shouldBe` Left "document count mismatch"
    parse (header "2" <> a <> a <> end) `shouldBe` Left "duplicate sequence"
    parse (header "2" <> a <> B.take 40 b) `shouldBe` Left "unterminated DOCUMENT"
    parse (header "2" <> a <> "<DOCUMENT>\n" <> b <> end) `shouldBe` Left "ambiguous document boundary"
    let nestedText = "<DOCUMENT>\n<TYPE>EX-10\n<SEQUENCE>3\n<TEXT>\n<TEXT>\n</TEXT>\n</DOCUMENT>\n"
    parse (header "2" <> a <> nestedText <> end) `shouldBe` Left "ambiguous TEXT boundary"
    parse (header "1" <> a) `shouldBe` Left "expected DOCUMENT or end of submission"
  it "rejects invalid header boundaries, sequence fields and accessions" $ do
    mapM_ (\source -> parse source `shouldSatisfy` isLeft)
      [ header "1" <> "<DOCUMENT>\n<SEC-DOCUMENT>other.txt\n" <> B.drop 12 a <> end
      , header "1" <> block "" "" <> end
      , header "1" <> block "7" "<SEQUENCE>3\n" <> end
      , open <> meta <> "1\n" <> a <> "</SEC-HEADER>\n" <> b <> end
      , "<SEC-DOCUMENT>0000320193-96-000024.txt\n" <> meta <> "1\n</SEC-HEADER>\n" <> b <> end ]
