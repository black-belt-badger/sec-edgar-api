{-# LANGUAGE OverloadedStrings #-}

-- Offline consumer of the installed public library. See README.md for the bounds.
module Main (main) where

import Control.Monad (unless)
import Data.Aeson (eitherDecode, encode, object, (.:), (.=))
import Data.Aeson.Types (parseEither)
import qualified Data.ByteString.Lazy as Bytes
import Data.List (sort, zipWith4)
import qualified Data.Set as Set
import Data.Text (Text)
import qualified Data.Text as T
import Network.HTTP.Types.Status (status200)
import SEC.Edgar (Filing, accession, documentUrl, filedOn, form, parseCik)
import SEC.Edgar.Operations (OperationError(..), interpretResponse, prepareSubmissions)
import System.Environment (getArgs)
import System.Exit (die, exitFailure)

data Input = Input
  { requested :: Text, reported :: Text
  , numbers :: [Text], forms :: [Text], dates :: [Text], documents :: [Text]
  } deriving (Eq, Ord, Show)

bounded :: [Input]
bounded =
  [ Input request response ns fs ds ps
  | request <- issuers, response <- issuers
  , ns <- column ["0000000123-24-000002", "invalid"] ["0000000123-24-000001", "invalid"]
  , fs <- column formChoices formChoices
  , ds <- column dayChoices dayChoices
  , ps <- column ["amended.htm", "", "../elsewhere"] ["annual.htm", "", "../elsewhere"]
  ]
  where
    issuers = ["123", "829224"]
    formChoices = ["10-K/A", "10-K"]
    dayChoices = ["2024-11-20", "2024-11-19"]
    column xs ys = [] : [[x] | x <- xs] ++ [[x,y] | x <- xs, y <- ys]

payload :: Input -> Bytes.ByteString
payload input = encode $ object
  [ "cik" .= T.justifyRight 10 '0' (reported input)
  , "filings" .= object ["recent" .= object
      [ "accessionNumber" .= numbers input, "form" .= forms input
      , "filingDate" .= dates input, "primaryDocument" .= documents input
      ]]
  ]

-- Read the oracle columns separately and give the original bytes to the operation.
fixture :: FilePath -> Int -> IO (Input, Bytes.ByteString)
fixture name documentCount = do
  bytes <- Bytes.readFile ("examples/responses/" ++ name)
  input <- case eitherDecode bytes >>= parseEither columns of
    Left err -> die (name ++ ": " ++ err)
    Right value -> pure value
  let lengths = map length [numbers input, forms input, dates input, documents input]
  unless (reported input == "123" && lengths == [3,3,3,documentCount]) $
    die ("Unexpected fixture: " ++ name)
  pure (input, bytes)
  where
    columns root = do
      issuer <- root .: "cik"
      filings <- root .: "filings"
      recent <- filings .: "recent"
      Input "123" (T.dropWhile (== '0') issuer)
        <$> recent .: "accessionNumber" <*> recent .: "form"
        <*> recent .: "filingDate" <*> recent .: "primaryDocument"

type Row = (Text, Text, Text, Maybe Text)

-- Over this alphabet only. Check the whole input before zipping any columns.
expected :: Input -> Maybe [Row]
expected (Input request response ns fs ds ps)
  | request /= response = Nothing
  | any ((/= length ns) . length) [fs, ds, ps] = Nothing
  | "invalid" `elem` ns || "../elsewhere" `elem` ps = Nothing
  | otherwise = Just (zipWith4 row ns fs ds ps)
  where
    row n f d p = (n, f, d, url n p)
    url _ "" = Nothing
    url n p = Just $ T.intercalate "/"
      ["https://www.sec.gov/Archives/edgar/data", request, T.filter (/= '-') n, p]

observed :: Filing -> Row
observed f = (accession f, form f, T.pack (show (filedOn f)), documentUrl f)

data Outcome = Accepted | Invalid | Unexpected deriving (Eq)

check :: ([Filing] -> [Filing]) -> String -> (Input, Bytes.ByteString) -> IO (Outcome, Maybe String)
check transform label (input, bytes) = do
  cik <- maybe (die "Invalid requested CIK") pure (parseCik (requested input))
  let result = interpretResponse (prepareSubmissions cik) status200 bytes
      want = expected input
      mismatch reason got = Just (label ++ ": " ++ reason ++ " for " ++ show input
        ++ "\n  expected " ++ show want ++ "\n  observed " ++ got)
  pure $ case result of
    Left (InvalidPayload _) | want == Nothing -> (Invalid, Nothing)
    Left err@(InvalidPayload _) -> (Invalid, mismatch "unexpected rejection" (show err))
    Left err -> (Unexpected, mismatch "wrong error" (show err))
    Right filings ->
      let actual = map observed (transform filings)
      in (Accepted, case want of
        Nothing -> mismatch "unexpected acceptance" (show actual)
        Just rows
          | rows == actual -> Nothing
          | sort rows == sort actual -> mismatch "row order mismatch" (show actual)
          | otherwise -> mismatch "row value or count mismatch" (show actual))

swapFirstTwo :: [Filing] -> [Filing]
swapFirstTwo (x:y:rest) = y:x:rest
swapFirstTwo rows = rows

main :: IO ()
main = do
  args <- getArgs
  sameDayOrder <- case args of
    [] -> pure id
    ["--swap-rows"] -> pure swapFirstTwo
    _ -> die "Usage: replay [--swap-rows]"
  unless (Set.size (Set.fromList bounded) == 17836) $
    die "Expected 17836 distinct bounded inputs"
  let checkFixture order name size = fixture name size >>= check order name
  generated <- mapM (\input -> check id "bounded" (input, payload input)) bounded
  sameDay <- checkFixture sameDayOrder "submissions-same-day.json" 3
  short <- checkFixture id "submissions-misaligned.json" 2
  let results = sameDay : short : generated
      count outcome = length [() | (actual, _) <- results, actual == outcome]
      errors = [message | (_, Just message) <- results]
  mapM_ putStrLn (take 3 errors)
  putStrLn $ "inputs=" ++ show (length results) ++ " accepted=" ++ show (count Accepted)
    ++ " InvalidPayload=" ++ show (count Invalid) ++ " unexpected=" ++ show (count Unexpected)
    ++ " mismatches=" ++ show (length errors)
  unless (length results == 17838 && count Accepted == 147 && count Invalid == 17691
          && null errors) exitFailure
