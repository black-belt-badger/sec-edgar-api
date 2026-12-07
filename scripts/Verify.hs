{-# LANGUAGE CPP #-}

-- Compatibility entry point for existing checkouts and automation.
import System.Environment (getArgs)
import System.Exit (exitWith)
import System.FilePath (takeDirectory, (</>))
import System.Process (rawSystem)

main :: IO ()
main = do
  args <- getArgs
  let verifier = takeDirectory __FILE__ </> ".." </> "ci" </> "Verify.hs"
  rawSystem "runghc" (verifier : args) >>= exitWith
