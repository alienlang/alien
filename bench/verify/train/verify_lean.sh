#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
if ! command -v lean >/dev/null 2>&1; then
  echo "ERROR: lean not found in PATH (required for Gate P formal verification)" >&2
  exit 1
fi

echo "=== Verifying AlienTrain-GPU Lean 4 Proofs (0 sorry, 0 native_decide, -DwarningAsError=true) ==="
lean --version

# 1. Static check across ALL 3 files: zero sorry/admit/axiom/native_decide in code (strip comments first)
for f in TrainArenaProofs.lean TrainLoraGrpoProofs.lean diff_planner_check.lean; do
  if sed -e 's/--.*$//' -e '/^\/-/,/-\//d' "$DIR/$f" | grep -Eq '^\s*(axiom|opaque)\b|\bsorry\b|\badmit\b|\bnative_decide\b'; then
    echo "ERROR: forbidden sorry/admit/axiom/native_decide in $f" >&2
    exit 1
  fi
done

# 2. Compile ALL 3 files with -DwarningAsError=true into temporary directory
TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

(cd "$DIR" && lean -DwarningAsError=true -o "$TMPDIR/TrainArenaProofs.olean" TrainArenaProofs.lean)
(cd "$DIR" && lean -DwarningAsError=true -o "$TMPDIR/TrainLoraGrpoProofs.olean" TrainLoraGrpoProofs.lean)
(cd "$DIR" && LEAN_PATH="$TMPDIR" lean -DwarningAsError=true -o "$TMPDIR/diff_planner_check.olean" diff_planner_check.lean)

# 3. Dynamically audit #print axioms for EVERY public theorem across all 3 files
{
  echo "import TrainArenaProofs"
  echo "import TrainLoraGrpoProofs"
  echo "import diff_planner_check"
  grep -oE '^theorem [A-Za-z0-9_]+' "$DIR/TrainArenaProofs.lean" | awk '{print "#print axioms AlienTrain.Arena." $2}'
  grep -oE '^theorem [A-Za-z0-9_]+' "$DIR/TrainLoraGrpoProofs.lean" | awk '{print "#print axioms AlienTrain.LoraGrpo." $2}'
  grep -oE '^theorem [A-Za-z0-9_]+' "$DIR/diff_planner_check.lean" | awk '{print "#print axioms " $2}'
} > "$TMPDIR/audit_axioms.lean"

AXIOM_OUT="$(LEAN_PATH="$TMPDIR" lean "$TMPDIR/audit_axioms.lean" 2>&1)"
if echo "$AXIOM_OUT" | grep -Eq 'sorryAx|unsafe|Lean\.trustCompiler|Lean\.ofReduceBool'; then
  echo "$AXIOM_OUT" >&2
  echo "ERROR: non-standard axiom detected!" >&2
  exit 1
fi

PUB_THEOREMS="$(grep -c '^theorem ' "$DIR/TrainArenaProofs.lean" "$DIR/TrainLoraGrpoProofs.lean" "$DIR/diff_planner_check.lean" | awk -F: '{s+=$2} END{print s}')"
AUDITED="$(echo "$AXIOM_OUT" | grep -c 'depends on\|does not depend')"
if [ "$PUB_THEOREMS" -ne "$AUDITED" ]; then
  echo "ERROR: theorem count ($PUB_THEOREMS) != audited count ($AUDITED)" >&2
  exit 1
fi
echo "[PASS] AlienTrain-GPU Lean 4 proofs verified: $PUB_THEOREMS/$PUB_THEOREMS public theorems audited, 0 sorry, 0 native_decide, standard axioms only."
