module Main (main) where

import Control.Exception (bracket)
import Control.Monad (unless, void, when)
import Data.List (isInfixOf, isPrefixOf)
import System.Directory (createDirectory, doesFileExist, removeFile, removePathForcibly)
import System.Environment (getArgs, getEnvironment, lookupEnv)
import System.Exit (ExitCode(..), die)
import System.FilePath ((</>))
import System.Posix.Temp (mkdtemp)
import System.Process (callProcess, env, proc, readCreateProcess, readCreateProcessWithExitCode, readProcess)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [work, cabal, stack] -> verify work cabal stack
    _ -> die "Usage: runghc ci/PythonGuard.hs WORK CABAL_SDIST STACK_SDIST"

verify :: FilePath -> FilePath -> FilePath -> IO ()
verify work cabal stack = do
  target <- lookupEnv "PYTHON_GUARD_BASE"
  ci <- lookupEnv "GITHUB_ACTIONS"
  base <- case target of
    Just sha | not (null sha) -> pure sha
    Nothing | ci /= Just "true" -> gitLine ["rev-parse", "HEAD"]
    _ -> die "Expected PYTHON_GUARD_BASE to identify the comparison commit"
  putStrLn ("Checking Python inventory against " ++ base)
  -- The only pre-policy base is the reviewed main tip. Local validation
  -- alone would let the adopting PR approve its own additions.
  mode <- if base == "ed8c7f4ec68168c7cd9a0de33a842e6f7511bcc3"
    then do
      callProcess "git" ["--no-replace-objects", "cat-file", "-e", base ++ "^{commit}"]
      blob <- gitLine ["rev-parse", "--verify", ":.python-guard.jsonl"]
      unless (blob == "d0c167620e673deb58ad3b1c3688454decb31653") $
        die "Initial Python policy differs from the reviewed .python-guard.jsonl"
      pure ["validate", "."]
    else pure ["check", ".", base]
  let plan = ["--stack-yaml", "ci/python-guard/stack.yaml", "--system-ghc",
              "--no-install-ghc", "--lock-file", "error-on-write"]
  snapshot <- readProcess "stack" (plan ++ ["path", "--snapshot-install-root"]) "" >>= oneLine
  let guard = snapshot </> "bin" </> "python-guard"
  -- Reuse only this locked snapshot's binary. Rebuilding an installed
  -- executable-only extra dependency can download the whole Hackage index.
  installed <- doesFileExist guard
  unless installed $ callProcess "stack" (plan ++ ["build", "--no-copy-bins", "python-guard"])
  observed <- readProcess guard (mode ++ archives cabal stack) ""
  writeFile (work </> "python-guard.jsonl") observed
  bracket (mkdtemp (work </> "guard-")) removePathForcibly (fixtures guard)
  where
    gitLine args = readProcess "git" ("--no-replace-objects" : args) "" >>= oneLine

oneLine :: String -> IO String
oneLine value = case lines value of
  [x] | not (null x) -> pure x
  _ -> die "Expected one nonempty output line"

archives :: FilePath -> FilePath -> [String]
archives cabal stack = ["--archive", "cabal", cabal, "--archive", "stack", stack]

-- Use real Git history and tar members. Require the intended diagnostic,
-- so an unrelated failure cannot satisfy a negative test.
fixtures :: FilePath -> FilePath -> IO ()
fixtures guard scratch = do
  inherited <- getEnvironment
  let isolated = [("GIT_CONFIG_GLOBAL", "/dev/null"), ("GIT_CONFIG_NOSYSTEM", "1")]
                 ++ filter (not . isPrefixOf "GIT_" . fst) inherited
      child tool args = (proc tool args) {env = Just isolated}
      root = scratch </> "repo"
      dist = scratch </> "dist"
      cabal = scratch </> "cabal.tar.gz"
      stack = scratch </> "stack.tar.gz"
      pack file = callProcess "tar" ["-czf", file, "-C", dist, "."]
      git args = readCreateProcess (child "git" (["-C", root] ++ args)) ""
      stage path contents = writeFile (root </> path) contents >> void (git ["add", "--", path])
      invoke args = child guard (args ++ archives cabal stack)
      inventory = readCreateProcess (invoke ["inventory", root]) ""
      policy = ".python-guard.jsonl"
      verifier = "ci/Verify.hs"
      launch = "  callProcess \"python3\" [\"-B\", \"ci/legacy.py\"]\n"
      scriptPath = "ci/check"
  createDirectory root
  createDirectory (root </> "ci")
  createDirectory dist
  void (git ["init", "-q"])
  stage verifier launch
  stage scriptPath "echo ok\n"
  pack cabal
  pack stack
  inventory >>= stage policy
  void (git ["-c", "user.name=Guard fixture", "-c", "user.email=fixture@example.invalid",
             "commit", "-qm", "Synthetic pre-port caller"])
  base <- git ["rev-parse", "HEAD"] >>= oneLine
  let check = readCreateProcessWithExitCode (invoke ["check", root, base]) ""
      accept = do
        (code, _, err) <- check
        unless (code == ExitSuccess) (die ("Expected clean guard fixture: " ++ err))
      reject needles = do
        (code, _, err) <- check
        when (code == ExitSuccess || not (all (`isInfixOf` err) needles)) $
          die ("Expected guard refusal " ++ show needles ++ ", got " ++ show code ++ " " ++ err)
  accept
  stage verifier (launch ++ launch)
  reject [verifier, "callProcess", "expected 1, found 2"]
  inventory >>= stage policy
  reject [verifier, "not approved by target"]
  void (git ["restore", "--source=HEAD", "--staged", "--worktree", "--", policy, verifier])
  stage scriptPath "python3 - <<'PY'\npass\nPY\n"
  reject [scriptPath, "added", "python3"]
  stage scriptPath "echo ok\n"
  stage ".hidden.py" "pass\n"
  reject [".hidden.py", "added"]
  void (git ["rm", "-qf", "--", ".hidden.py"])
  let extra = dist </> "helper"
      unexpected label archive = do
        writeFile extra "#!/usr/bin/env python3\n"
        pack archive
        reject [label, "helper", "shebang", "added"]
        removeFile extra
        pack archive
  unexpected "cabal" cabal
  unexpected "stack" stack
  accept
  stage verifier ""
  reject [verifier, "stale"]
  inventory >>= stage policy
  accept
  putStrLn "Python guard fixtures passed (duplicate, policy, heredoc, hidden file, both archives, retirement)"
