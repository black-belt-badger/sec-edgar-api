{-# LANGUAGE CPP #-}

-- Compatibility entry point for existing archive review commands.
import System.Environment (getArgs)
import System.Exit (exitWith)
import System.FilePath (takeDirectory, (</>))
import System.Process (rawSystem)

main :: IO ()
main = do
  args <- getArgs
  let ci = takeDirectory __FILE__ </> ".." </> "ci"
  rawSystem "runghc" (["-package=zlib", "-i" ++ ci, ci </> "ReviewArchive.hs"] ++ args) >>= exitWith
