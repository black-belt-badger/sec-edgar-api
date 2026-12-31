{-# LANGUAGE OverloadedStrings #-}

-- | The narrow Document Format Files layout used by legacy SEC filing indexes.
module SEC.Edgar.DocumentIndex (resolveIndex, completeLink) where

import Control.Monad (unless)
import qualified Data.ByteString.Lazy as Lazy
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (decodeUtf8')
import SEC.Edgar.Internal (Cik, Filing, accession, form, parseCik, withDocumentUrl)
import Text.HTML.TagSoup (innerText)
import Text.HTML.TagSoup.Tree (TagTree(..), flattenTree, parseTree, universeTree)

resolveIndex :: Cik -> Filing -> Lazy.ByteString -> Either String Filing
resolveIndex issuer filing bytes = do
  (companies, rows) <- documentRows issuer filing bytes
  let acc = accession filing
  primary <- one "sequence 1" [ds | row <- rows, let ds = cells "td" row,
                                   firstCell : _ <- [ds], contents firstCell == "1"]
  case primary of
    [_, _, doc, typ, _] | contents typ == form filing && contents doc == "0001.txt" -> do
      (attrs, label) <- one "primary document anchor" [(as, cs) | TagBranch "a" as cs <- universeTree doc]
      unless (contents label == "0001.txt") (Left "unexpected primary document label")
      href <- one "primary document href" [v | ("href", v) <- attrs]
      case T.splitOn "/" href of
        ["","Archives","edgar","data",owner,folder,file]
          | Just cik <- parseCik owner, cik `elem` companies,
            folder == T.filter (/= '-') acc, file `elem` ["0001.txt", acc <> "-0001.txt"] ->
              Right (withDocumentUrl filing ("https://www.sec.gov" <> href))
        _ -> Left "unrelated primary document href"
    _ -> Left "sequence 1 does not identify the requested primary document"

type Row = [TagTree Text]

cells :: Text -> Row -> [Row]
cells tag row = [cs | TagBranch name _ cs <- row, name == tag]

documentRows :: Cik -> Filing -> Lazy.ByteString -> Either String ([Cik], [Row])
documentRows issuer filing bytes = do
  html <- either (const (Left "invalid filing index encoding")) Right (decodeUtf8' (Lazy.toStrict bytes))
  let nodes = universeTree (parseTree html)
      acc = accession filing
  header <- one "accession header" [cs | TagBranch "div" as cs <- nodes, lookup "id" as == Just "secNum"]
  unless (T.words (contents header) == ["SEC", "Accession", "No.", acc]) (Left "unexpected accession")
  let companies = [cik | TagBranch "span" as cs <- nodes, lookup "class" as == Just "companyName",
                         Just cik <- [companyCik cs]]
  unless (issuer `elem` companies) (Left "issuer missing from filing index")
  table <- one "document table" [cs | TagBranch "table" as cs <- nodes,
                                       lookup "summary" as == Just "Document Format Files"]
  let rows = [cs | TagBranch "tr" _ cs <- table]
  headings <- one "column header" [hs | row <- rows, let hs = cells "th" row, not (null hs)]
  unless (map contents headings == ["Seq","Description","Document","Type","Size"]) (Left "unexpected index columns")
  pure (companies, rows)

completeLink :: Cik -> Filing -> Lazy.ByteString -> Either String (Text, Integer)
completeLink issuer filing bytes = do
  (companies, rows) <- documentRows issuer filing bytes
  let acc = accession filing
      file = acc <> ".txt"
  row <- one "complete submission row"
    [columns | entry <- rows, let columns = cells "td" entry, _:label:_ <- [columns],
               contents label == "Complete submission text file"]
  (doc, size) <- case row of
    [_, _, link, _, sizeCell] -> Right (link, contents sizeCell)
    _ -> Left "malformed complete submission row"
  (attrs, label) <- one "complete submission anchor" [(as, cs) | TagBranch "a" as cs <- universeTree doc]
  unless (contents label == file && contents doc == file) (Left "unexpected complete submission label")
  href <- one "complete submission href" [v | ("href", v) <- attrs]
  case T.splitOn "/" href of
    "" : "Archives" : "edgar" : "data" : owner : parts
      | Just cik <- parseCik owner, cik `elem` companies,
        parts == [file] || parts == [T.filter (/= '-') acc, file],
        bytesExpected <- decimalSize size,
        validIndexedSize (T.length size) bytesExpected -> Right (href, bytesExpected)
    _ -> Left "unexpected complete submission path or size"

-- A zero sentinel also rejects nondecimal text. The width check runs before
-- this value is demanded, so read only sees nonempty, bounded ASCII digits.
decimalSize :: Text -> Integer
decimalSize size
  | T.all (\c -> c >= '0' && c <= '9') size = read (T.unpack size)
  | otherwise = 0

{-@ validIndexedSize :: width:Int -> bytes:Integer
      -> {v:Bool | v <=> (1 <= width && width <= 19 && 0 < bytes)} @-}
validIndexedSize :: Int -> Integer -> Bool
validIndexedSize width bytes = 1 <= width && width <= 19 && 0 < bytes

-- Bind the SEC's company link to its displayed CIK in the participant block.
companyCik :: [TagTree Text] -> Maybe Cik
companyCik cs = case [(href, contents label) | TagBranch "a" attrs label <- universeTree cs,
                                               ("href", href) <- attrs] of
  [(href, label)] -> case T.words label of
    digits : _ | href == "/cgi-bin/browse-edgar?CIK=" <> digits <> "&action=getcompany" -> parseCik digits
    _ -> Nothing
  _ -> Nothing

contents :: [TagTree Text] -> Text
contents = T.strip . innerText . flattenTree

{-@ measure indexSelected :: Either e a -> Bool {
      indexSelected (Left message) = False;
      indexSelected (Right value) = True;
    } @-}

{-@ measure indexValue :: Either e a -> a {
      indexValue (Right value) = value;
    } @-}

{-@ measure firstCandidate :: [a] -> a {
      firstCandidate (value : rest) = value;
    } @-}

{-@ one :: String -> candidates:[a] -> {v:Either String a |
      (indexSelected v <=> len candidates == 1)
      && (indexSelected v => indexValue v == firstCandidate candidates)} @-}
one :: String -> [a] -> Either String a
one _ [value] = Right value
one name _ = Left ("missing or ambiguous filing index " <> name)
