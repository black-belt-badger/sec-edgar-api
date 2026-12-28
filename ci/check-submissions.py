"""Compile the submissions model once, then check safety and both fixture traces."""

import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
from tempfile import TemporaryDirectory
import time

ROOT = Path(__file__).resolve().parents[1]
TOOLS = Path(os.environ.get("QUINT_TOOLS_DIR", ROOT / ".stack-work/submissions-tools"))
QUINT = "0.35.1"
APALACHE = "0.62.4"


def asset(work, repo, version, name, digest):
    cached = TOOLS / name
    target = work / name
    if cached.exists():
        shutil.copyfile(cached, target)
    else:
        url = f"https://github.com/{repo}/releases/download/v{version}/{name}"
        subprocess.run(["curl", "-fsSL", "--retry", "2", "--max-time", "120",
                        "-o", target, url], check=True)
    with target.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise RuntimeError(f"Incorrect SHA-256 for {name}")
    if not cached.exists():
        TOOLS.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(target, cached)
    return target


def compile_model(work):
    quint = asset(work, "quint-co/quint", QUINT, "quint-linux-amd64",
                  "f0fd6a0ce630fe581efb36af075d61a33a1d7070645deaca733d94b7860a6ec5")
    bundle = asset(work, "apalache-mc/apalache", APALACHE, "apalache.tgz",
                   "8ac8488422c30d552735bae11b92a2d014d8e02e8608702acc08f9a2d8a9abb2")
    quint.chmod(0o700)
    dist = work / f"apalache-dist-{APALACHE}"
    dist.mkdir()
    subprocess.run(["tar", "-xzf", bundle, "-C", dist], check=True)
    jar = dist / "apalache/lib/apalache.jar"
    env = dict(os.environ, QUINT_HOME=str(work), APALACHE_JAR=str(jar))
    shutil.copyfile(ROOT / "design/submissions/Submissions.qnt", work / "Submissions.qnt")
    # Keep concurrent runs independent of an existing local Apalache server.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    subprocess.run([quint, "compile", "Submissions.qnt", "--target=tlaplus", "--out=Submissions.tla",
                    f"--apalache-version={APALACHE}", f"--server-endpoint=localhost:{port}"],
                   cwd=work, env=env, check=True, timeout=90)
    return jar


def compare_trace(trace, fixture):
    path = ROOT / f"examples/responses/submissions-{fixture}.json"
    response = json.loads(path.read_text())
    columns = response["filings"]["recent"]
    payload = dict(columns, requested="123", reported=response["cik"].lstrip("0"))
    lengths = [len(columns[key]) for key in ("accessionNumber", "form", "filingDate", "primaryDocument")]
    if lengths != ([3, 3, 3, 2] if fixture == "misaligned" else [3, 3, 3, 3]):
        raise RuntimeError(f"Unexpected column lengths in {path.name}: {lengths}")

    # The faulty trace must accept exactly the two complete rows of the short fixture.
    rows = []
    for i, document in enumerate(columns["primaryDocument"]):
        number = columns["accessionNumber"][i]
        url = [{"issuer": "123", "number": number, "document": document}] if document else []
        rows.append({"index": i, "number": number, "form": columns["form"][i],
                     "day": columns["filingDate"][i], "url": url})
    expected = [{"payload": payload, "phase": "reading", "rows": rows[:i]} for i in range(len(rows) + 1)]
    expected.append({"payload": payload, "phase": "accepted", "rows": rows})
    states = [state for _, state in json.loads(trace.read_text())["counterexample"]["state"]]
    if states != expected:
        raise RuntimeError(f"Unexpected trace for {path.name}: {states}")
    print(f"{path.name} lengths {lengths}: " + " -> ".join(
        f"{state['phase']}({len(state['rows'])})" for state in states))
    print("Accepted rows:", json.dumps(states[-1]["rows"]))


def check(work, jar, init, step, invariants, fixture=None):
    config = work / "Submissions.cfg"
    config.write_text(f"INIT {init}\nNEXT {step}\nINVARIANTS {invariants}\n")
    trace = f"{init}.json"
    print(f"Checking {init}, {step} against {invariants}", flush=True)
    result = subprocess.run(
        ["java", "-XX:+UseParallelGC", "-Xmx512m", "-cp", jar, "tlc2.TLC",
         "-workers", "1", "-fp", "0", "-dumpTrace", "json", trace, "Submissions.tla"],
        cwd=work, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
    log = result.stdout
    coverage = re.search(
        r"^([1-9]\d*) states generated, ([1-9]\d*) distinct states found, (\d+) states left on queue\.$",
        log, re.MULTILINE)
    if not coverage:
        raise RuntimeError(log)
    print(coverage.group())
    if fixture is None:
        if (result.returncode != 0 or "Model checking completed. No error has been found." not in log
                or coverage.groups() != ("55375", "37537", "0")):
            raise RuntimeError(log)
        return

    errors = [line for line in log.splitlines() if line.startswith("Error:")]
    if result.returncode != 12 or errors != [f"Error: Invariant {invariants} is violated.",
                                             "Error: The behavior up to this point is:"]:
        raise RuntimeError(log)
    print(f"Expected violation of {invariants} (TLC exit 12)")
    compare_trace(work / trace, fixture)


def main():
    start = time.monotonic()
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    dirty = subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT)
    java = subprocess.check_output(["java", "--version"], text=True).splitlines()[0]
    if not re.match(r"\S+ 21[. ]", java):
        raise RuntimeError(f"Expected Java 21, found {java}")
    print(f"Revision {revision}{' (modified)' if dirty else ''}")
    print(f"Quint {QUINT}, Apalache {APALACHE} with bundled TLC, {java}", flush=True)
    with TemporaryDirectory() as directory:
        work = Path(directory)
        jar = compile_model(work)
        check(work, jar, "init", "step",
              "issuerMatches equalLengths validRows allOrNothing sourceOrder ownDocument")
        check(work, jar, "sameDayInit", "step", "noSameDay", "same-day")
        check(work, jar, "shortInit", "faultyStep", "equalLengths", "misaligned")
    print(f"All submissions checks passed in {time.monotonic() - start:.1f} s")


if __name__ == "__main__":
    main()
