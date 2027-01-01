{-# LANGUAGE OverloadedStrings #-}

-- | Offline extraction from line-delimited EDGAR complete submission text.
--
-- In this source preview, see @derived\/user\/index.md@ for offline tasks and
-- @derived\/developer\/index.md@ for declaration owners. Hosted preview pending.
module SEC.Edgar.Submission
  ( Submission, submissionAccession, submissionDocuments, parseSubmission
  , SubmissionDocument, sequenceNumber, documentType, filename, description
  , documentBlock, documentText, selectDocument
  ) where

import Control.Monad (unless)
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as L
import Data.List (find)
import qualified Data.Set as Set
import Data.Text (Text)
import SEC.Edgar.Submission.Header (submissionHeader, clean, positive, field, required)

-- | A fully checked enumeration in source order.
data Submission = Submission Text [SubmissionDocument] deriving (Eq, Show)

-- | Accession checked against the submission header.
submissionAccession :: Submission -> Text
submissionAccession (Submission acc _) = acc

-- | All documents, including exhibits with repeated types.
submissionDocuments :: Submission -> [SubmissionDocument]
submissionDocuments (Submission _ docs) = docs

-- | Metadata bytes are opaque. The block includes both DOCUMENT lines
-- and their original line endings. The text view excludes the TEXT marker
-- lines and preserves every intervening byte.
data SubmissionDocument = Document
  { storedSequence :: !Int
  , storedDocumentType :: B.ByteString
  , storedFilename :: Maybe B.ByteString
  , storedDescription :: Maybe B.ByteString
  , storedDocumentBlock :: B.ByteString
  , storedDocumentText :: B.ByteString
  } deriving (Eq, Show)

-- | Numeric sequence in the source header.
sequenceNumber :: SubmissionDocument -> Int
sequenceNumber = storedSequence

-- | SEC form or exhibit type from the document header.
documentType :: SubmissionDocument -> B.ByteString
documentType = storedDocumentType

-- | Filename and description, when present in the submission itself.
filename, description :: SubmissionDocument -> Maybe B.ByteString
filename = storedFilename
description = storedDescription

-- | Lossless original DOCUMENT block and the bytes between its TEXT lines.
documentBlock, documentText :: SubmissionDocument -> B.ByteString
documentBlock = storedDocumentBlock
documentText = storedDocumentText

-- | Select within a checked submission. A missing sequence yields Nothing.
selectDocument :: Int -> Submission -> Maybe SubmissionDocument
selectDocument n = find ((== n) . sequenceNumber) . submissionDocuments

type Result a = Either String a

-- | Parse supplied bytes only. Accept an optional historical clear-signed
-- envelope as framing. Signature verification and attachment decoding are
-- outside this operation. Reject partial or ambiguous enumerations.
parseSubmission :: Text -> L.ByteString -> Result Submission
parseSubmission expected bytes = do
  (signed, count, rest) <- submissionHeader expected bytes
  collected <- collect signed [] Set.empty rest
  docs <- checkDocumentCount count collected
  pure (Submission expected docs)

{-@ measure documentCountAccepted :: Either e a -> Bool {
      documentCountAccepted (Left message) = False;
      documentCountAccepted (Right value) = True;
    } @-}

{-@ measure countedDocuments :: Either e a -> a {
      countedDocuments (Right value) = value;
    } @-}

{-@ checkDocumentCount :: count:Int -> docs:[a] -> {v:Either String [a] |
      (documentCountAccepted v <=> len docs == count)
      && (documentCountAccepted v => countedDocuments v == docs)} @-}
checkDocumentCount :: Int -> [a] -> Either String [a]
checkDocumentCount count docs
  | length docs == count = Right docs
  | otherwise = Left "document count mismatch"

collect :: Bool -> [SubmissionDocument] -> Set.Set Int -> [B.ByteString] -> Result [SubmissionDocument]
collect signed acc seen rows = case dropWhile (B.null . clean) rows of
  opening:rest | clean opening == "<DOCUMENT>" -> do
    let (body, end) = break ((== "</DOCUMENT>") . clean) rest
    case end of
      closing:more -> do
        doc <- parseBlock opening body closing
        unless (Set.notMember (sequenceNumber doc) seen) (Left "duplicate sequence")
        collect signed (doc:acc) (Set.insert (sequenceNumber doc) seen) more
      [] -> Left "unterminated DOCUMENT"
  ending:rest | clean ending == "</SEC-DOCUMENT>" -> do
    let trailer = filter (not . B.null) (map clean rest)
    unless (trailer == ["-----END PRIVACY-ENHANCED MESSAGE-----" | signed])
      (Left "unexpected submission trailer")
    pure (reverse acc)
  _ -> Left "expected DOCUMENT or end of submission"

parseBlock :: B.ByteString -> [B.ByteString] -> B.ByteString -> Result SubmissionDocument
parseBlock opening body closing = do
  let structural = ["<DOCUMENT>", "<SEC-DOCUMENT>", "</SEC-DOCUMENT>", "<SEC-HEADER>", "</SEC-HEADER>"]
  unless (not (any (\line -> any (`B.isPrefixOf` clean line) structural) body)) (Left "ambiguous document boundary")
  let (metadata, textStart) = break ((== "<TEXT>") . clean) body
  n <- required "<SEQUENCE>" metadata >>= positive
  typ <- required "<TYPE>" metadata
  unless (not (B.null typ)) (Left "empty document type")
  name <- field "<FILENAME>" metadata
  descr <- field "<DESCRIPTION>" metadata
  within <- case textStart of
    _:rs -> Right rs
    [] -> Left "missing TEXT"
  let (payload, end) = break ((== "</TEXT>") . clean) within
  unless (not (null end) && all ((/= "<TEXT>") . clean) within &&
          all ((/= "</TEXT>") . clean) (drop 1 end) &&
          all ((/= "</TEXT>") . clean) metadata) (Left "ambiguous TEXT boundary")
  pure (Document n typ name descr (B.concat (opening:body ++ [closing])) (B.concat payload))
