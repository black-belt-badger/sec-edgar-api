{-# LANGUAGE OverloadedStrings #-}
module SEC.Edgar.Submission.Header
  ( checkSubmissionHeader, submissionHeader, clean, positive, field, required ) where

import Control.Monad (unless)
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as L
import Data.List (unfoldr)
import Data.Text (Text)
import Data.Text.Encoding (encodeUtf8)

type Result a = Either String a

-- Split into original slices, keeping the final unterminated line unchanged.
linesWithEnds :: B.ByteString -> [B.ByteString]
linesWithEnds = unfoldr nextLine
  where
    nextLine bytes
      | B.null bytes = Nothing
      | otherwise =
          let (line, rest) = B.break (== '\n') bytes
          in Just (B.take (B.length line + 1) bytes, B.drop 1 rest)

clean :: B.ByteString -> B.ByteString
clean = B.dropWhile space . B.dropWhileEnd space
  where space c = c `elem` (" \t\r\n" :: String)

positive :: B.ByteString -> Result Int
positive s
  | B.null s || not (B.all (\c -> c >= '0' && c <= '9') s) = Left "invalid decimal field"
  | otherwise = case B.readInteger s of
      Just (n, _) | n > 0 && n <= toInteger (maxBound :: Int) -> Right (fromInteger n)
      _ -> Left "decimal field out of range"

field :: B.ByteString -> [B.ByteString] -> Result (Maybe B.ByteString)
field key rows = case [clean value | row <- rows, Just value <- [B.stripPrefix key (clean row)]] of
  [] -> Right Nothing
  [value] -> Right (Just value)
  _ -> Left ("duplicate " ++ B.unpack key)

required :: B.ByteString -> [B.ByteString] -> Result B.ByteString
required key rows = field key rows >>= maybe (Left ("missing " ++ B.unpack key)) Right

checkSubmissionHeader :: Text -> L.ByteString -> Result ()
checkSubmissionHeader acc bytes = () <$ submissionHeader acc bytes

submissionHeader :: Text -> L.ByteString -> Result (Bool, Int, [B.ByteString])
submissionHeader expected bytes = do
  let rows = linesWithEnds (L.toStrict bytes)
      acc = encodeUtf8 expected
      parts = B.split '-' acc
  unless (map B.length parts == [10,2,6] && all (B.all (\c -> c >= '0' && c <= '9')) parts)
    (Left "invalid expected accession")
  let (prefix, envelope) = break (B.isPrefixOf "<SEC-DOCUMENT>" . clean) rows
      signed = case prefix of
        first:_ -> clean first == "-----BEGIN PRIVACY-ENHANCED MESSAGE-----"
        [] -> False
  unless ((signed && not (any structural prefix)) || all (B.null . clean) prefix) (Left "unexpected submission preamble")
  afterOpen <- case envelope of
    opening:rest | name:_ <- B.words (B.drop 14 (clean opening)),
                   B.takeWhileEnd (/= '/') name == acc <> ".txt" -> Right rest
    _ -> Left "unexpected SEC-DOCUMENT accession"
  afterHeader <- case afterOpen of
    opening:rest | Just suffix <- B.stripPrefix "<SEC-HEADER>" (clean opening),
                   name:_ <- B.words suffix, name == acc <> ".hdr.sgml" -> Right rest
    _ -> Left "missing SEC-HEADER"
  let (header, endHeader) = break ((== "</SEC-HEADER>") . clean) afterHeader
  unless (not (any structural header)) (Left "unexpected marker inside SEC header")
  reported <- required "ACCESSION NUMBER:" header
  unless (reported == acc) (Left "unexpected header accession")
  count <- required "PUBLIC DOCUMENT COUNT:" header >>= positive
  rest <- case endHeader of
    _:rs -> Right rs
    [] -> Left "unterminated SEC-HEADER"
  pure (signed, count, rest)

structural :: B.ByteString -> Bool
structural line = any (\key -> key `B.isPrefixOf` clean line)
  ["<DOCUMENT>", "</DOCUMENT>", "<TEXT>", "</TEXT>", "<SEC-HEADER>", "<SEC-DOCUMENT>", "</SEC-DOCUMENT>"]
