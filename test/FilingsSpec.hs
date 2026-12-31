{-# LANGUAGE OverloadedStrings #-}

module FilingsSpec (spec) where

import qualified Data.Set as Set
import qualified Data.Text as T
import SEC.Edgar
import Test.Hspec
import Test.QuickCheck

spec :: Spec
spec = do

  describe "company identifiers" $ do
    it "keeps one key for 2 and 0000000002 and orders 10 before 2" $ do
      Just two <- pure (parseCik "2")
      Just padded <- pure (parseCik "0000000002")
      Just ten <- pure (parseCik "10")
      two `shouldBe` padded
      compare two padded `shouldBe` EQ
      compare two ten `shouldBe` GT
      let keys = Set.fromList [two, padded, ten]
      map renderCik (Set.toAscList keys) `shouldBe` ["0000000010", "0000000002"]
      compare (renderCik two) (renderCik ten) `shouldBe` LT
    it "orders CIKs by unpadded digits and their renderings by number" $ property $
      forAll cikNumber $ \a -> forAll cikNumber $ \b ->
        case (parseCik (T.pack (show a)), parseCik (T.pack (show b))) of
          (Just x, Just y) -> conjoin
            [ compare x y === compare (show a) (show b)
            , compare (renderCik x) (renderCik y) === compare a b
            ]
          _ -> counterexample "failed to parse a valid CIK" False
    it "round trips valid identifiers through exactly ten digits" $ property $
      forAll cikNumber $ \n ->
        case parseCik (T.pack (show n)) of
          Nothing -> False
          Just c -> T.length (renderCik c) == 10 && parseCik (renderCik c) == Just c
    it "prefixes only zeros and preserves the digits at every valid width" $
      mapM_ (\digits -> do
        Just cik <- pure (parseCik digits)
        let expected = T.replicate (10 - T.length digits) "0" <> digits
        renderCik cik `shouldBe` expected)
        [T.take width "1234567890" | width <- [1..10]]
    it "strips only leading zeros and keeps zeros within the suffix" $ do
      Just normalized <- pure (parseCik "1020300")
      parseCik "0001020300" `shouldBe` Just normalized
      renderCik normalized `shouldBe` "0001020300"
      parseCik "00001020300" `shouldBe` Nothing
    it "rejects zero, excessive length and non-ASCII digits" $
      map parseCik ["", "000", "-1", "12345678901", "１２３"] `shouldBe` replicate 5 Nothing

-- Sample each width equally so comparisons regularly span different lengths.
cikNumber :: Gen Integer
cikNumber = do
  lower <- elements (take 10 (iterate (* 10) 1))
  chooseInteger (lower, 10 * lower - 1)
