{-# LANGUAGE OverloadedStrings #-}

module FilingsSpec (spec) where

import qualified Data.Text as T
import SEC.Edgar
import Test.Hspec
import Test.QuickCheck

spec :: Spec
spec = do

  describe "company identifiers" $ do
    it "round trips valid identifiers through exactly ten digits" $ property $
      forAll (chooseInteger (1, 9999999999)) $ \n ->
        case parseCik (T.pack (show n)) of
          Nothing -> False
          Just c -> T.length (renderCik c) == 10 && parseCik (renderCik c) == Just c
    it "rejects zero, excessive length and non-ASCII digits" $
      map parseCik ["", "000", "-1", "12345678901", "１２３"] `shouldBe` replicate 5 Nothing
