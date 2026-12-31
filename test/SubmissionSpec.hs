{-# LANGUAGE OverloadedStrings #-}
module SubmissionSpec (spec) where

import Control.Monad (forM_)
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as L
import Data.Either (isLeft)
import Test.Hspec
import SEC.Edgar.Submission

-- Synthetic bytes include mixed line endings, opaque payload, a trailing
-- page label, repeated exhibit types and optional metadata.
spec :: Spec
spec = describe "complete submission extraction" $ do
  let acc = "0000320193-96-000023"
      open = "<SEC-DOCUMENT>0000320193-96-000023.txt\n"
      meta = "<SEC-HEADER>0000320193-96-000023.hdr.sgml\nACCESSION NUMBER: 0000320193-96-000023\nPUBLIC DOCUMENT COUNT: "
      header n = open <> meta <> n <> "\n</SEC-HEADER>\n"
      wrapped fields text = "<DOCUMENT>\r\n" <> fields <> "<TEXT>\r\n" <> text
      close = "  </TEXT>\r\n\nPAGE 4\n  </DOCUMENT>\r\n"
      kind = "<TYPE>EX-10\n"
      opt = "<FILENAME>ex.txt\n<DESCRIPTION>Second exhibit\n"
      fields3 = kind <> "<SEQUENCE>3\n" <> opt
      block n name = wrapped (kind <> "<SEQUENCE>" <> n <> "\n" <> name) payload <> close
      payload = B.pack ['<','p','>','\xff','\r','\n','\0','\n'] <> "- -opaque\n"
      a = block "7" ""
      b = block "3" opt
      end = "</SEC-DOCUMENT>\n"
      closing = "-----END PRIVACY-ENHANCED MESSAGE-----"
      signed = "-----BEGIN PRIVACY-ENHANCED MESSAGE-----\r\n" <> header "1" <> a <> end
      parse = parseSubmission acc . L.fromStrict
      two = header "2" <> a <> b <> end
  it "[parse-order] preserves nonascending sequences, repeated type and optional fields" $ do
    Right sub <- pure (parse two)
    submissionAccession sub `shouldBe` acc
    map sequenceNumber (submissionDocuments sub) `shouldBe` [7,3]
    map documentType (submissionDocuments sub) `shouldBe` ["EX-10","EX-10"]
    map filename (submissionDocuments sub) `shouldBe` [Nothing,Just "ex.txt"]
    map description (submissionDocuments sub) `shouldBe` [Nothing,Just "Second exhibit"]
  it "[slice-exact] selects sequence 3 and preserves its complete block and exact payload" $ do
    Right sub <- pure (parse two)
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentBlock (selectDocument 3 sub) `shouldBe` Just b
    fmap documentText (selectDocument 3 sub) `shouldBe` Just payload
  it "[slice-gap] returns no document for sequence 4" $ do
    Right sub <- pure (parse two)
    selectDocument 4 sub `shouldBe` Nothing
  it "[slice-signed-final] preserves dash escaping with an unterminated envelope end line" $ do
    Right sub <- pure (parse (signed <> closing))
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentText (selectDocument 7 sub) `shouldBe` Just payload
  it "[slice-unsigned-final] accepts an unterminated final SEC-DOCUMENT line" $ do
    Right sub <- pure (parse (header "1" <> a <> "</SEC-DOCUMENT>"))
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentText (selectDocument 7 sub) `shouldBe` Just payload
  forM_ [ ("[slice-signed-no-end] rejects an unclosed envelope", signed)
        , ("[slice-unsigned-end] rejects an envelope closer without an opener", header "1" <> a <> end <> closing)
        , ("[slice-trailing] rejects a nonblank trailer after the SEC-DOCUMENT closer", header "1" <> a <> end <> "junk\n")
        ] $ \(label, source) ->
    it label $ parse source `shouldBe` Left "unexpected submission trailer"
  it "matches only the final path component and keeps an unterminated last line" $ do
    let withName name = parse ("<SEC-DOCUMENT>" <> name <> "\n" <> meta <> "1\n</SEC-HEADER>\n" <> a <> "</SEC-DOCUMENT>")
    fmap (map documentBlock . submissionDocuments) (withName "edgar/0000320193-96-000023.txt")
      `shouldBe` Right [a]
    withName "0000320193-96-000023.txt/" `shouldSatisfy` isLeft
    withName "other0000320193-96-000023.txt" `shouldSatisfy` isLeft
  forM_ [ ("[parse-count-short] rejects fewer blocks than declared", header "2" <> a <> end, "document count mismatch")
        , ("[parse-count-long] rejects more blocks than declared", header "1" <> a <> b <> end, "document count mismatch")
        , ("[parse-duplicate] rejects a repeated sequence", header "2" <> a <> a <> end, "duplicate sequence")
        , ("[parse-later] rejects a later block with a missing sequence",
            header "2" <> a <> wrapped (kind <> opt) payload <> close <> end, "missing <SEQUENCE>")
        , ("[parse-unclosed-document] rejects a later block without a DOCUMENT close",
            header "2" <> a <> "<DOCUMENT>\r\n" <> kind, "unterminated DOCUMENT")
        , ("[parse-nested-document] rejects a nested later DOCUMENT",
            header "2" <> a <> "<DOCUMENT>\n" <> b <> end, "ambiguous document boundary")
        , ("[parse-nested-text] rejects a nested later TEXT",
            header "2" <> a <> wrapped fields3 "<TEXT>\r\n" <> close <> end, "ambiguous TEXT boundary")
        , ("[parse-unclosed-text] rejects a later TEXT without its close",
            header "2" <> a <> wrapped fields3 payload <> "  </DOCUMENT>\r\n" <> end, "ambiguous TEXT boundary")
        , ("[parse-no-end] rejects a missing SEC-DOCUMENT close", header "1" <> a, "expected DOCUMENT or end of submission")
        ] $ \(label, source, diagnostic) ->
    it label $ parse source `shouldBe` Left diagnostic
  it "rejects a later block truncated within its metadata and nested LF-delimited TEXT" $ do
    parse (header "2" <> a <> B.take 40 b) `shouldBe` Left "unterminated DOCUMENT"
    let nestedText = "<DOCUMENT>\n<TYPE>EX-10\n<SEQUENCE>3\n<TEXT>\n<TEXT>\n</TEXT>\n</DOCUMENT>\n"
    parse (header "2" <> a <> nestedText <> end) `shouldBe` Left "ambiguous TEXT boundary"
  it "rejects invalid header boundaries, sequence fields and accessions" $ do
    mapM_ (\source -> parse source `shouldSatisfy` isLeft)
      [ header "1" <> "<DOCUMENT>\n<SEC-DOCUMENT>other.txt\n" <> B.drop 12 a <> end
      , header "1" <> block "" "" <> end
      , header "1" <> block "7" "<SEQUENCE>3\n" <> end
      , open <> meta <> "1\n" <> a <> "</SEC-HEADER>\n" <> b <> end
      , "<SEC-DOCUMENT>0000320193-96-000024.txt\n" <> meta <> "1\n</SEC-HEADER>\n" <> b <> end ]
