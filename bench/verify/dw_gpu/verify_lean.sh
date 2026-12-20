#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.elan/bin:$PATH"
DIR="$(cd "$(dirname "$0")" && pwd)"
if ! command -v lean >/dev/null 2>&1; then
  echo "ERROR: lean not found in PATH (required for Gate P formal verification)" >&2
  exit 1
fi

echo "=== Verifying AlienDW-GPU Lean 4 Proofs (0 sorry, 0 native_decide, -DwarningAsError=true) ==="
lean --version

FILES=(
  DwArenaProofs.lean
  DwRelSemanticsProofs.lean
  DwRadixBoundsProofs.lean
  DwHashJoinProofs.lean
  DwPqQuantProofs.lean
  diff_planner_check.lean
)

for f in "${FILES[@]}"; do
  if sed -e 's/--.*$//' -e '/^\/-/,/-\//d' "$DIR/$f" | grep -Eq '^\s*(axiom|opaque)\b|\bsorry\b|\badmit\b|\bnative_decide\b'; then
    echo "ERROR: forbidden sorry/admit/axiom/native_decide in $f" >&2
    exit 1
  fi
done

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

for f in DwArenaProofs.lean DwRelSemanticsProofs.lean DwRadixBoundsProofs.lean DwHashJoinProofs.lean DwPqQuantProofs.lean; do
  base="${f%.lean}"
  (cd "$DIR" && lean -DwarningAsError=true -o "$TMPDIR/${base}.olean" "$f")
done
(cd "$DIR" && LEAN_PATH="$TMPDIR" lean -DwarningAsError=true -o "$TMPDIR/diff_planner_check.olean" diff_planner_check.lean)

# Extract the exact declared public theorem names (78 expected) and verify EVERY ONE against
# the elaborated .olean Environment alongside the strict 3-axiom allowlist & exact 157 total count.
PUB_LIST="$(python3 - "$DIR" <<'PY'
import glob, os, re, sys
d = sys.argv[1]
names = []
for f in sorted(glob.glob(os.path.join(d, "Dw*.lean")) + [os.path.join(d, "diff_planner_check.lean")]):
    ns = ""
    for line in open(f):
        m_ns = re.match(r'^namespace\s+([A-Za-z0-9_.]+)', line)
        if m_ns: ns = m_ns.group(1) + "."
        if re.match(r'^end\s+', line): ns = ""
        m = re.match(r'^theorem\s+([A-Za-z0-9_]+)', line)
        if m: names.append("`" + ns + m.group(1))
assert len(names) == 78, f"Expected 78 public theorems, found {len(names)}"
print(", ".join(names))
PY
)"

cat > "$TMPDIR/audit_env.lean" <<LEAN
import Lean
import DwArenaProofs
import DwRelSemanticsProofs
import DwRadixBoundsProofs
import DwHashJoinProofs
import DwPqQuantProofs
import diff_planner_check

open Lean in
#eval show MetaM Unit from do
  let env ← getEnv
  let mods := #[\`DwArenaProofs, \`DwRelSemanticsProofs, \`DwRadixBoundsProofs,
                \`DwHashJoinProofs, \`DwPqQuantProofs, \`diff_planner_check]
  let expectedPublic : Array Name := #[${PUB_LIST}]
  let allowed : Array Name := #[\`propext, \`Classical.choice, \`Quot.sound]
  let mut thmCount : Nat := 0
  let mut elabNames : NameSet := {}
  for m in mods do
    let some idx := env.getModuleIdx? m | throwError "missing compiled module {m}"
    let mdata := env.header.moduleData[idx.toNat]!
    for n in mdata.constNames do
      match env.find? n with
      | some (.axiomInfo _) =>
        throwError "forbidden axiom declaration {n} in module {m}"
      | some (.opaqueInfo _) =>
        throwError "forbidden opaque declaration {n} in module {m}"
      | some (.thmInfo _) =>
        let axs ← collectAxioms n
        for a in axs do
          if !allowed.contains a then
            throwError "forbidden axiom {a} in theorem {n} (module {m})"
        if !n.isInternal then
          thmCount := thmCount + 1
          elabNames := elabNames.insert n
      | _ => pure ()
  if expectedPublic.size != 78 then
    throwError "expected public theorem inventory size {expectedPublic.size} != 78"
  for pn in expectedPublic do
    if !elabNames.contains pn then
      throwError "public theorem {pn} missing from elaborated Environment"
  if thmCount != 157 then
    throwError "elaborated theorem count mismatch: got {thmCount}, expected exact 157 (78 public + 79 compiler lemmas)"
  IO.println s!"ELABORATED_ENV_AUDIT_OK public={expectedPublic.size} theorems={thmCount}"
LEAN

AUDIT_OUT="$(LEAN_PATH="$TMPDIR" lean "$TMPDIR/audit_env.lean" 2>&1)"
echo "$AUDIT_OUT"
echo "$AUDIT_OUT" | grep -q "ELABORATED_ENV_AUDIT_OK public=78 theorems=157" || {
  echo "ERROR: elaborated environment audit failed" >&2
  exit 1
}

echo "[PASS] AlienDW-GPU Lean 4 proofs verified via elaborated Environment audit (exact 78 public / 157 elaborated, 0 sorry, 0 native_decide, 0 custom axioms, strict 3-axiom allowlist)."
