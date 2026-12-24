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

FILES=(DwArenaProofs.lean DwRelSemanticsProofs.lean DwRadixBoundsProofs.lean DwHashJoinProofs.lean DwPqQuantProofs.lean diff_planner_check.lean)

for f in "${FILES[@]}"; do
  if sed -e 's/--.*$//' -e '/^\/-/,/-\//d' "$DIR/$f" | grep -Eq '^\s*(axiom|opaque)\b|\bsorry\b|\badmit\b|\bnative_decide\b'; then
    echo "ERROR: forbidden sorry/admit/axiom/native_decide in $f" >&2; exit 1
  fi
done

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

for f in "${FILES[@]:0:5}"; do
  (cd "$DIR" && lean -DwarningAsError=true -o "$TMPDIR/${f%.lean}.olean" "$f")
done
(cd "$DIR" && LEAN_PATH="$TMPDIR" lean -DwarningAsError=true -o "$TMPDIR/diff_planner_check.olean" diff_planner_check.lean)

# Extract the 78 declared public theorems and verify an exact 1-to-1 bijection in the elaborated Environment.
PUB_LIST="$(python3 - "$DIR" <<'PY'
import glob, os, re, sys
d, names = sys.argv[1], []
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
  let env <- getEnv
  let mods := #[\`DwArenaProofs, \`DwRelSemanticsProofs, \`DwRadixBoundsProofs, \`DwHashJoinProofs, \`DwPqQuantProofs, \`diff_planner_check]
  let expectedPublic : Array Name := #[${PUB_LIST}]
  let expectedSet : NameSet := expectedPublic.foldl (fun s n => s.insert n) {}
  let allowed : Array Name := #[\`propext, \`Classical.choice, \`Quot.sound]
  let mut thmCount : Nat := 0
  let mut srcPublic : NameSet := {}
  for m in mods do
    let some idx := env.getModuleIdx? m | throwError "missing compiled module {m}"
    for n in env.header.moduleData[idx.toNat]!.constNames do
      match env.find? n with
      | some (.axiomInfo _) => throwError "forbidden axiom declaration {n} in module {m}"
      | some (.opaqueInfo _) => throwError "forbidden opaque declaration {n} in module {m}"
      | some (.thmInfo _) =>
        for a in (<- collectAxioms n) do
          if !allowed.contains a then throwError "forbidden axiom {a} in theorem {n} (module {m})"
        if !n.isInternal then thmCount := thmCount + 1
        if privateToUserName n == n && (<- findDeclarationRanges? n).isSome && !env.isProjectionFn n then
          srcPublic := srcPublic.insert n
          if !expectedSet.contains n then throwError "unexpected public theorem {n} in module {m}"
      | _ => pure ()
  if expectedPublic.size != 78 || expectedSet.size != 78 then throwError "expected inventory {expectedPublic.size}/{expectedSet.size} != 78"
  for pn in expectedPublic do
    if !srcPublic.contains pn then throwError "public theorem {pn} missing from elaborated Environment"
  if srcPublic.size != 78 then throwError "source public theorem count {srcPublic.size} != 78"
  IO.println s!"ELABORATED_ENV_AUDIT_OK public={srcPublic.size} theorems={thmCount}"
LEAN

AUDIT_OUT="$(LEAN_PATH="$TMPDIR" lean "$TMPDIR/audit_env.lean" 2>&1)" || { echo "$AUDIT_OUT" >&2; exit 1; }
echo "$AUDIT_OUT"
echo "$AUDIT_OUT" | grep -Eq "^ELABORATED_ENV_AUDIT_OK public=78 theorems=[0-9]+$" || { echo "ERROR: elaborated environment audit failed" >&2; exit 1; }
echo "[PASS] AlienDW-GPU Lean 4 proofs verified via elaborated Environment audit (exact 78/78 public bijection, 0 sorry, 0 native_decide, 0 custom axioms, strict 3-axiom allowlist)."
