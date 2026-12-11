#!/usr/bin/env bash
# Fail-closed OSS provenance and hygiene gate for Native Unboxed u64 waves.
#
# Runs:
#   1. Repository doc-link & hygiene verifier (tools/scripts/sync-doc-links.aln --check)
#   2. Repository test & Lean wiring check (tools/scripts/check-test-hygiene.aln)
#   3. Fail-closed diff, metadata, template, and fixture scanner printing IP_HITS=<N>
#      and exiting nonzero whenever N != 0.
#
# Coverage:
#   - git diff <base>..HEAD across ALL tracked changes (including generated templates)
#   - Commit author & committer identity of HEAD
#   - All untracked files under bench/u64/ and tests/regress/
#   - Structural checks: local/absolute user paths, private hostnames/TLDs/IPs,
#     non-allowlisted URL/email domains, non-upstream kernel tags in results.json,
#     algorithm provenance coverage in bench/u64/README.md, and optional external
#     OSS_HYGIENE_DENYLIST pattern file (kept strictly outside the repository).
#
# Usage: ./bench/u64/check_hygiene.sh [base_ref]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BASE="${1:-origin/main}"
cd "$ROOT"

export PATH="$ROOT/build:$PATH"

./tools/scripts/sync-doc-links.aln --check
./tools/scripts/check-test-hygiene.aln

python3 - "$BASE" "${OSS_HYGIENE_DENYLIST:-}" << 'PY'
import json
import pathlib
import re
import subprocess
import sys

base = sys.argv[1]
extra_deny_path = sys.argv[2]

ALLOWED_DOMAINS = {
    "github.com",
    "alienlang.org",
    "alienlang.github.io",
    "gnu.org",
    "gcc.gnu.org",
    "llvm.org",
    "clang.llvm.org",
    "lean-lang.org",
    "w3.org",
    "ietf.org",
    "unicode.org",
    "example.com",
    "example.org",
    "localhost",
    "prng.di.unimi.it",
    "xxhash.com",
    "cyan4973.github.io",
    "raw.githubusercontent.com",
}

LOCAL_PATH_RE = re.compile(r"(?:^|[\s\"'(=:,])(/(?:home|Users|data|root)/[A-Za-z0-9._-]+|[A-Za-z]:\\Users\\)")
PRIVATE_HOST_RE = re.compile(
    r"\b(?:[a-z0-9-]+\.(?:internal|corp|localdomain|local)|"
    r"(?:10|192\.168|172\.(?:1[6-9]|2[0-9]|3[0-1]))\.[0-9]+\.[0-9]+(?:\.[0-9]+)?)\b",
    re.IGNORECASE,
)
URL_DOMAIN_RE = re.compile(r"https?://([A-Za-z0-9.-]+)")
EMAIL_DOMAIN_RE = re.compile(r"\b[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})\b")

extra_patterns = []
if extra_deny_path:
    p = pathlib.Path(extra_deny_path)
    if not p.is_file():
        print(f"[ERROR] OSS_HYGIENE_DENYLIST file not found: {extra_deny_path}", file=sys.stderr)
        print("IP_HITS=1")
        sys.exit(1)
    for line in p.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            extra_patterns.append(re.compile(line, re.IGNORECASE))

hits = []

def domain_ok(dom: str) -> bool:
    d = dom.lower().rstrip(".")
    return d in ALLOWED_DOMAINS or any(d.endswith("." + a) for a in ALLOWED_DOMAINS)

def scan_text(source: str, text: str, check_domains: bool = True):
    for lineno, line in enumerate(text.splitlines(), 1):
        if LOCAL_PATH_RE.search(line):
            hits.append(f"{source}:{lineno}: local/user path detected")
        if PRIVATE_HOST_RE.search(line):
            hits.append(f"{source}:{lineno}: private hostname/IP detected")
        if check_domains:
            for m in URL_DOMAIN_RE.finditer(line):
                if not domain_ok(m.group(1)):
                    hits.append(f"{source}:{lineno}: unallowlisted URL domain {m.group(1)}")
            for m in EMAIL_DOMAIN_RE.finditer(line):
                if not domain_ok(m.group(1)):
                    hits.append(f"{source}:{lineno}: unallowlisted email domain {m.group(1)}")
        for pat in extra_patterns:
            if pat.search(line):
                hits.append(f"{source}:{lineno}: external denylist match")

# 1. Commit metadata check (HEAD author & committer)
meta = subprocess.check_output(
    ["git", "show", "-s", "--format=%an <%ae>\n%cn <%ce>\n%B", "HEAD"], text=True
)
scan_text("git-head-meta", meta)

# 2. Full diff vs base across all tracked files (including generated templates)
diff = subprocess.check_output(["git", "diff", f"{base}..HEAD"], text=True, errors="replace")
cur_file = "<diff>"
for raw in diff.splitlines():
    if raw.startswith("+++ b/"):
        cur_file = raw[6:]
        continue
    if not raw.startswith("+") or raw.startswith("+++"):
        continue
    # Avoid self-matching check_hygiene.sh's own structural regex declarations.
    if cur_file == "bench/u64/check_hygiene.sh":
        continue
    scan_text(cur_file, raw[1:])

# 3. Working-tree untracked files under bench/u64 and tests/regress
untracked = subprocess.check_output(
    ["git", "ls-files", "--others", "--exclude-standard", "bench/u64", "tests/regress"], text=True
).splitlines()
for rel in untracked:
    if rel == "bench/u64/check_hygiene.sh":
        continue
    p = pathlib.Path(rel)
    if p.is_file():
        scan_text(rel, p.read_text(errors="replace"))

# 4. Fixture metadata & provenance checks
res_path = pathlib.Path("bench/u64/results.json")
if res_path.is_file():
    res = json.loads(res_path.read_text())
    kern = str(res.get("env", {}).get("kernel", ""))
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", kern):
        hits.append(f"bench/u64/results.json: non-upstream kernel string {kern!r}")

readme_path = pathlib.Path("bench/u64/README.md")
if readme_path.is_file():
    rd = readme_path.read_text()
    for alg in ("SplitMix64", "TwangMix64", "MurmurHash64A", "xxHash64"):
        if alg not in rd:
            hits.append(f"bench/u64/README.md: missing provenance entry for {alg}")

for h in hits:
    print(f"[HYGIENE-HIT] {h}", file=sys.stderr)

print(f"IP_HITS={len(hits)}")
sys.exit(0 if len(hits) == 0 else 1)
PY
