{-# LANGUAGE CPP #-}

module Main (main) where

import Control.Monad (forM_, unless, when)
import qualified Data.ByteString as Bytes
import Data.List (isInfixOf, isPrefixOf, isSuffixOf)
import System.Directory
import System.Environment (getArgs, getEnv, lookupEnv, setEnv, unsetEnv)
import System.Exit (ExitCode(..), die, exitSuccess)
import System.FilePath
import System.Posix.Temp (mkdtemp)
import System.Process (callProcess, readProcess, readProcessWithExitCode)

main :: IO ()
main = do
  root <- canonicalizePath (takeDirectory __FILE__ </> "..")
  setCurrentDirectory root
  setEnv "GHC_ENVIRONMENT" "-"
  mapM_ unsetEnv ["GHC_PACKAGE_PATH", "STACK_YAML", "TAR_OPTIONS", "GZIP"]
  args <- getArgs
  version <- case args of
    [] -> pure "9.10.3"
    ["--python-guard"] -> pure "9.10.3"
    [v] | v `elem` supported -> pure v
    _ -> die ("Usage: runghc ci/Verify.hs [--python-guard | " ++ unwords supported ++ "]")
  forM_ [("ghc", version), ("stack", "3.11.1"), ("cabal", "3.16.1.0")] $ \(tool, wanted) -> do
    actual <- output tool ["--numeric-version"]
    require (actual == wanted) ("Expected " ++ tool ++ " " ++ wanted ++ ", found " ++ actual)
  hpack <- output "stack" ["--hpack-numeric-version"]
  require (hpack == "0.39.6") ("Expected bundled Hpack 0.39.6, found " ++ hpack)
  revision <- output "git" ["rev-parse", "HEAD"]
  expected <- lookupEnv "EXPECTED_SHA"
  forM_ expected $ \sha -> do
    require (sha == revision) ("Expected Git revision " ++ sha ++ ", found " ++ revision)
    dirty <- output "git" ["status", "--porcelain"]
    require (null dirty) "Exact revision verification requires a clean checkout"
  let project = root </> if version == "9.10.3" then "stack.yaml" else "ci/stack" </> version <.> "yaml"
      stack = callProcess "stack" . (stackArgs project ++)
      workDir = root </> ".stack-work/verification"
  putStrLn ("Verifying " ++ package ++ " at " ++ revision ++ " with GHC " ++ version)
  createDirectoryIfMissing True workDir
  work <- mkdtemp (workDir </> version ++ "-")
  putStrLn ("Verification artifacts in " ++ work)

  let cabalFile = package <.> "cabal"
  manifest <- Bytes.readFile cabalFile
  -- Stack runs its pinned Hpack with --hpack-force before creating the archive.
  let stackDir = work </> "stack"
      cabalDir = work </> "cabal"
  mapM_ createDirectory [stackDir, cabalDir]
  stack ["--hpack-force", "sdist", "--tar-dir", stackDir]
  generated <- Bytes.readFile cabalFile
  require (generated == manifest) ("Regenerate " ++ cabalFile ++ " with Hpack 0.39.6")
  callProcess "cabal" ["check"]
  callProcess "cabal" ["sdist", "--ignore-project", "--output-directory=" ++ cabalDir]
  stackArchive <- oneArchive stackDir
  cabalArchive <- oneArchive cabalDir
  expectedFiles <- map (dropDotSlash . normalise) . lines <$> output "cabal" ["sdist", "--ignore-project", "--list-only"]
  let inventory = work </> "expected-files.txt"
  writeFile inventory (unlines expectedFiles)
  let archiveChecker = work </> "review-archive"
  stack ["exec", "--package", "zlib", "--", "ghc", "--make", "-Wall", "-Wcompat", "-Werror",
         "-package=zlib", "-ici", "-outputdir", work </> "archive-checker-objects",
         "-o", archiveChecker, "ci/ReviewArchive.hs"]
  let archives = [stackArchive, cabalArchive]
      top = dropExtension . dropExtension . takeFileName
  -- Admit both distributions before handing them to the inventory scanner.
  forM_ archives $ \archive -> do
    let name = top archive
    require ((package ++ "-") `isPrefixOf` name) ("Unexpected archive name " ++ archive)
    callProcess "sha256sum" [archive]
    callProcess archiveChecker ["--check-source", root, name, inventory, archive, takeDirectory archive </> "staged"]
  when (version == "9.10.3") $
    callProcess "runghc" ["ci/PythonGuard.hs", work, cabalArchive, stackArchive]
  when (args == ["--python-guard"]) exitSuccess
  callProcess archiveChecker ["--self-test"]
  verifyArchiveReads root archiveChecker inventory cabalArchive
  stack testArgs
  config <- lines <$> readFile project
  let packagePath = if version == "9.10.3" then "." else "../.."
      packageEntry = "  - " ++ packagePath
  require (length (filter (== packageEntry) config) == 1) "Unexpected Stack project package path"
  forM_ archives $ \archive -> do
    let dir = takeDirectory archive
        name = top archive
        src = dir </> "staged" </> name
        archiveProject = dir </> "stack.yaml"
        unpackedStack = callProcess "stack" . (stackArgs archiveProject ++)
        askStack = output "stack" . (stackArgs archiveProject ++)
    writeFile archiveProject (unlines [if line == packageEntry then "  - staged/" ++ name else line | line <- config])
    copyFile (project ++ ".lock") (archiveProject ++ ".lock")
    withCurrentDirectory dir $ unpackedStack testArgs
    docs <- askStack ["--haddock", "--no-haddock-deps", "path", "--local-doc-root"]
    let docRoot = docs </> name
    forM_ ["index.html", "SEC-Edgar-Submission.html", "SEC-Edgar.html", "SEC-Edgar-Operations.html",
           "src/SEC.Edgar.html", "src/SEC.Edgar.Internal.html", "src/SEC.Edgar.Operations.html",
           "src/SEC.Edgar.Submission.html"] $ \page -> do
      documented <- doesFileExist (docRoot </> page)
      require documented ("Missing Haddock page " ++ page ++ " under " ++ docRoot)
    snapshotDB <- askStack ["path", "--snapshot-pkg-db"]
    installedDB <- askStack ["path", "--local-pkg-db"]
    installRoot <- askStack ["path", "--local-install-root"]
    verifyConsumer dir src [snapshotDB, installedDB] installRoot
  putStrLn ("Verified both archive consumers at Git revision " ++ revision)

oneArchive :: FilePath -> IO FilePath
oneArchive dir = do
  archives <- filter (".tar.gz" `isSuffixOf`) <$> listDirectory dir
  case archives of
    [name] -> pure (dir </> name)
    _ -> die ("Expected one source archive in " ++ dir)

-- Build the shared harness with its own compiler, independently of the
-- matrix compiler used to review the candidate package and its archives.
verifyArchiveReads :: FilePath -> FilePath -> FilePath -> FilePath -> IO ()
verifyArchiveReads root reviewer inventory archive = do
  path <- getEnv "PATH"
  compilerBin <- lookupEnv "SEC_EDGAR_VERIFY_TOOLS_GHC_BIN"
  let toolsPath = maybe path (\bin -> bin ++ [searchPathSeparator] ++ path) compilerBin
      project = root </> "ci/archive-read/stack.yaml"
      tools = callProcess "env" . (["PATH=" ++ toolsPath, "stack"] ++) . (stackArgs project ++)
      top = dropExtension (dropExtension (takeFileName archive))
  tools ["build", "archive-read-check"]
  tools ["exec", "check-archive-reads", "--", reviewer, root, top, inventory, archive]

supported :: [String]
supported = ["9.2.8", "9.4.8", "9.6.7", "9.8.4", "9.10.3", "9.12.4", "9.12.5"]

package :: String
package = "sec-edgar-api"

stackArgs :: FilePath -> [String]
stackArgs project = ["--stack-yaml", project, "--system-ghc", "--no-install-ghc", "--lock-file", "error-on-write"]

testArgs :: [String]
testArgs = ["test", "--run-tests", "--rerun-tests", "--haddock", "--no-haddock-deps",
            "--ghc-options=-Wall -Wcompat -Werror", "--ta", "--seed=9124"]

output :: FilePath -> [String] -> IO String
output cmd args = dropWhileEndNewline <$> readProcess cmd args ""
  where dropWhileEndNewline = reverse . dropWhile (== '\n') . reverse

require :: Bool -> String -> IO ()
require ok message = unless ok (fail message)

dropDotSlash :: FilePath -> FilePath
dropDotSlash ('.':'/':rest) = rest
dropDotSlash path = path

verifyConsumer :: FilePath -> FilePath -> [FilePath] -> FilePath -> IO ()
verifyConsumer dir source dbs _ = do
  let consumer = dir </> "consumer"
      ghcArgs = ["-package-env", "-", "-clear-package-db", "-global-package-db", "-hide-all-packages", "-i"]
        ++ concatMap (\db -> ["-package-db", db]) dbs
      enabled = concatMap (\name -> ["-package", name])
        ["base", package, "bytestring", "containers", "http-client", "http-types", "scientific", "text", "time"]
  createDirectory consumer
  withCurrentDirectory consumer $ do
    forM_ [("EdgarData", "consume"), ("SubmissionHistory", "history")] $ \(example, binary) -> do
      let file = example <.> "hs"
      copyFile (source </> "examples" </> file) file
      callProcess "ghc" (ghcArgs ++ enabled ++ ["-Wall", "-Wcompat", "-Werror",
        "--make", "-main-is", example, file, "-outputdir", "objects", "-o", binary])
    writeFile "Hidden.hs" "module Hidden where\nimport SEC.Edgar.Internal ()\n"
    (code, out, err) <- readProcessWithExitCode "ghc" (ghcArgs ++ enabled ++ ["-fno-code", "Hidden.hs"]) ""
    require (code /= ExitSuccess && all (`isInfixOf` err) ["hidden module", "SEC.Edgar.Internal"]) (out ++ err)
  withCurrentDirectory source $ do
    let exe = consumer </> "consume"
        run = callProcess exe
    run ["submissions", "examples/responses/submissions.json"]
    run ["filings", "123", "examples/responses/submissions-same-day.json"]
    (code, out, err) <- readProcessWithExitCode exe
      ["filings", "123", "examples/responses/submissions-misaligned.json"] ""
    require (code /= ExitSuccess && "InvalidPayload" `isPrefixOf` err &&
             lines out == ["GET https://data.sec.gov/submissions/CIK0000000123.json"])
      ("Expected InvalidPayload without partial filings, got " ++ show (code, out, err))
    run []
    runHistory <- output (consumer </> "history") []
    putStrLn runHistory
    require (lines runHistory ==
      [ "GET https://data.sec.gov/submissions/CIK0000829224.json"
      , "0000829224-25-000114", "0000829224-24-000057"
      , "GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json"
      , "0000829224-23-000001"
      , "GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json"
      , "0000000123-20-000002", "0000829224-20-000001"
      ]) "Unexpected Submissions history requests or accessions"
