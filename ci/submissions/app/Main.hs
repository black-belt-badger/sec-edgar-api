{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (unless)
import Data.Aeson (Value(Object), eitherDecodeStrict', encode, object, withObject, (.:), (.=))
import qualified Data.Aeson.KeyMap as KeyMap
import Data.Aeson.Types (Parser, parseEither)
import qualified Data.ByteString.Char8 as BS
import qualified Data.ByteString.Lazy.Char8 as LBS
import Data.List (inits, zipWith4)
import Data.Text (Text)
import qualified Data.Text as Text
import System.Exit (ExitCode(..), die)
import Verification.Quint

-- Use the entire recent object for the payload comparison, including any
-- unexpected columns. Rows must come from the same original column position.
fixtureStates :: [Int] -> Value -> Parser ([Value], [Value])
fixtureStates lengths = withObject "submissions fixture" $ \response -> do
  cik <- response .: "cik"
  filings <- response .: "filings"
  recent <- filings .: "recent"
  numbers <- recent .: "accessionNumber"
  forms <- recent .: "form"
  days <- recent .: "filingDate"
  documents <- recent .: "primaryDocument"
  let actual = map length [numbers, forms, days, documents]
  unless (actual == lengths) $
    fail ("Unexpected column lengths: expected " ++ show lengths ++ ", observed " ++ show actual)
  let issuer = "123" :: Text
      payload = Object (KeyMap.union (KeyMap.fromList
        ["requested" .= issuer, "reported" .= Text.dropWhile (== '0') cik]) recent)
      row :: Int -> (Text, Text, Text, Text) -> Value
      row index (number, form, day, document) =
        let url = [object ["issuer" .= issuer, "number" .= number, "document" .= document]
                  | not (Text.null document)]
        in object ["index" .= index, "number" .= number, "form" .= form, "day" .= day, "url" .= url]
      rows = zipWith row [0..] (zipWith4 (,,,) numbers forms days documents)
      state :: Text -> [Value] -> Value
      state phase prefix = object ["payload" .= payload, "phase" .= phase, "rows" .= prefix]
  pure (map (state "reading") (inits rows) ++ [state "accepted" rows], rows)

traceStates :: Value -> Parser [Value]
traceStates = withObject "trace" $ \trace -> do
  counterexample <- trace .: "counterexample"
  entries <- counterexample .: "state" :: Parser [(Int, Value)]
  pure (map snd entries)

check :: Model -> String -> String -> [String] -> IO Result
check model start step properties = do
  putStrLn ("Checking " ++ start ++ ", " ++ step ++ " against " ++ unwords properties)
  result <- runCheck model (Check start step properties ["-workers","1","-fp","0"])
  case coverage result of
    Just c | generated c > 0 && distinct c > 0 && queued c >= 0 ->
      putStrLn (show (generated c) ++ " states generated, " ++ show (distinct c) ++
                " distinct states found, " ++ show (queued c) ++ " states left on queue.")
    _ -> reject result
  pure result

reject :: Result -> IO a
reject result = die ("Unexpected TLC result (" ++ show (exitCode result) ++ ")\n" ++ BS.unpack (diagnostics result))

replay :: Model -> String -> String -> String -> FilePath -> [Int] -> IO ()
replay model start step property fixture lengths = do
  result <- check model start step [property]
  let errors = filter ("Error:" `BS.isPrefixOf`) (BS.lines (diagnostics result))
  unless (exitCode result == ExitFailure 12 && errors ==
    [BS.pack ("Error: Invariant " ++ property ++ " is violated."), "Error: The behavior up to this point is:"]) $
    reject result
  let path = "examples/responses/submissions-" ++ fixture ++ ".json"
      invalid message = die (path ++ ": " ++ message)
  bytes <- BS.readFile path
  (expected, rows) <- either invalid pure (eitherDecodeStrict' bytes >>= parseEither (fixtureStates lengths))
  trace <- maybe (invalid "missing TLC trace") pure (traceJSON result)
  observed <- either invalid pure (eitherDecodeStrict' trace >>= parseEither traceStates)
  unless (observed == expected) $
    invalid ("Unexpected trace\nExpected " ++ LBS.unpack (encode expected) ++ "\nObserved " ++ LBS.unpack (encode observed))
  putStrLn ("Expected violation of " ++ property ++ " (TLC exit 12)")
  putStrLn (path ++ " lengths " ++ show lengths ++ ", matched " ++ show (length observed) ++ " states")
  LBS.putStrLn ("Accepted rows: " <> encode rows)

main :: IO ()
main = withCompiledModel "design/submissions/Submissions.qnt" $ \model -> do
  result <- check model "init" "step" ["issuerMatches","equalLengths","validRows","allOrNothing","sourceOrder","ownDocument"]
  unless (exitCode result == ExitSuccess && coverage result == Just (Coverage 55375 37537 0) &&
          "Model checking completed. No error has been found." `BS.isInfixOf` diagnostics result) $
    reject result
  replay model "sameDayInit" "step" "noSameDay" "same-day" [3,3,3,3]
  replay model "shortInit" "faultyStep" "equalLengths" "misaligned" [3,3,3,2]
  putStrLn "All submissions checks passed"
