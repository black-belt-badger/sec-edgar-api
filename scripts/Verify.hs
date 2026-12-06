{-# LANGUAGE CPP #-}

module Main (main) where

import System.Directory (setCurrentDirectory)
import System.Exit (exitWith)
import System.FilePath (takeDirectory, (</>))
import System.Process (callProcess, rawSystem)

main :: IO ()
main = do
  setCurrentDirectory (takeDirectory __FILE__ </> "..")
  let stackFlags = ["--system-ghc", "--no-install-ghc", "--lock-file", "error-on-write"]
  callProcess "stack" (stackFlags ++
    ["exec", "--package", "zlib", "--", "runghc", "-package=zlib",
     "-iscripts", "scripts/ReviewArchive.hs", "--self-test"])
  result <- rawSystem "stack" (stackFlags ++ ["test", "--ghc-options=-Werror"])
  exitWith result
