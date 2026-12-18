#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
LEAN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo lean)}"
mkdir -p build/AlienFSM
VER=$("$LEAN" --version)
echo "$VER"

# M1: Exact full version-field check BEFORE compiling any Lean files
LEAN_VER="$VER" python3 - << 'PY'
import os, re, sys
m = re.search(r"\bversion\s+([^,]+),", os.environ["LEAN_VER"])
if not m or m.group(1).strip() != "4.36.0":
    print(f"FAIL: Expected exact Lean version 4.36.0, got: {os.environ['LEAN_VER']!r}", file=sys.stderr)
    sys.exit(1)
PY

"$LEAN" -R . -o build/AlienFSM/Spec.olean AlienFSM/Spec.lean
LEAN_PATH="$PWD/build" "$LEAN" -R . -o build/AlienFSM/Bitmask.olean AlienFSM/Bitmask.lean
LEAN_PATH="$PWD/build" "$LEAN" -R . -o build/AlienFSM/RollbackSpeculative.olean AlienFSM/RollbackSpeculative.lean
OUT=$(LEAN_PATH="$PWD/build" "$LEAN" -R . AlienFSM/Audit.lean 2>&1)
echo "$OUT"

AUDIT_OUT="$OUT" python3 - << 'PY'
import glob, os, re, sys

expected_theorems = {
    "AlienFSM.canAcceptEof_eq_stackEofOk",
    "AlienFSM.stepByte_fuel_sufficient",
    "AlienFSM.utf8_dfa_sound_complete",
    "AlienFSM.utf8_split_token_composition",
    "AlienFSM.Bitmask.getBit_setBit",
    "AlienFSM.bulk_self_loop_certificate",
    "AlienFSM.mask_soundness",
    "AlienFSM.accepted_seq_sound",
    "AlienFSM.mask_completeness",
    "AlienFSM.delta_cache_insert_lookup_equiv",
    "AlienFSM.low_water_rollback_exact",
    "AlienFSM.failed_accept_zero_mutation",
    "AlienFSM.pruned_subtree_soundness",
    "AlienFSM.speculative_tree_equivalence",
    "AlienFSM.commit_tree_path_equiv",
}
allowed_axioms = {"propext", "Quot.sound", "Classical.choice"}
seen = set()

for line in os.environ["AUDIT_OUT"].splitlines():
    m1 = re.match(r"^'([^']+)' does not depend on any axioms$", line.strip())
    m2 = re.match(r"^'([^']+)' depends on axioms: \[([^\]]*)\]$", line.strip())
    if m1:
        seen.add(m1.group(1))
    elif m2:
        thm = m2.group(1)
        axs = {a.strip() for a in m2.group(2).split(",") if a.strip()}
        bad = axs - allowed_axioms
        if bad:
            print(f"FAIL: {thm} uses disallowed axioms: {bad}", file=sys.stderr)
            sys.exit(1)
        seen.add(thm)

missing = expected_theorems - seen
if missing:
    print(f"FAIL: Missing audited theorems: {sorted(missing)}", file=sys.stderr)
    sys.exit(1)

# M2: Lean-aware lexer preserving whitespace at comment boundaries and handling string + char literals
def strip_lean_comments(src: str) -> str:
    out = []
    i, n = 0, len(src)
    block_depth = 0
    in_str = False
    in_ident = False
    while i < n:
        if block_depth > 0:
            if src[i:i+2] == "/-":
                block_depth += 1; i += 2
            elif src[i:i+2] == "-/":
                block_depth -= 1; i += 2
                if block_depth == 0:
                    out.append(" "); in_ident = False
            else:
                if src[i] == "\n":
                    out.append("\n")
                i += 1
        elif in_str:
            if src[i] == "\\" and i + 1 < n:
                i += 2
            elif src[i] == '"':
                in_str = False; in_ident = False; i += 1
            else:
                i += 1
        else:
            if src[i] == '"':
                in_str = True; in_ident = False; out.append('""'); i += 1
            elif (not in_ident and src[i] == "'" and i + 2 < n
                  and ((src[i+1] == "\\" and i + 3 < n and src[i+3] == "'") or (src[i+1] != "'" and src[i+2] == "'"))):
                step = 4 if src[i+1] == "\\" else 3
                out.append("''"); in_ident = False; i += step
            elif src[i:i+2] == "--":
                out.append(" "); in_ident = False
                while i < n and src[i] != "\n":
                    i += 1
            elif src[i:i+2] == "/-":
                block_depth = 1; out.append(" "); in_ident = False; i += 2
            else:
                ch = src[i]
                in_ident = ch.isalnum() or ch == "_" or (in_ident and ch == "'")
                out.append(ch); i += 1
    return "".join(out)

for path in sorted(glob.glob("AlienFSM/*.lean")):
    code = strip_lean_comments(open(path).read())
    for pat in (r"\bsorry\b", r"\bnative_decide\b", r"\baxiom\s"):
        if re.search(pat, code):
            print(f"FAIL: Prohibited pattern {pat} in {path}", file=sys.stderr)
            sys.exit(1)

print(f"LEAN_AUDIT_PASS: {len(expected_theorems)}/{len(expected_theorems)} theorems verified under exact Lean 4.36.0 with ONLY allowed core axioms {sorted(allowed_axioms)}, 0 sorry, 0 custom axioms, 0 native_decide.")
PY
