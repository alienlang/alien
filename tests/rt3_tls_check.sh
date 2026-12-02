#!/bin/sh
# rt3_tls_check.sh -- the TLS layout no longer overlaps: error-message scratch / sort-keys pointer vs the catch-return table.
#   Tier-1 sandbox (xa-jit-sandbox, `alien --jit-aln F --sandbox`) and Tier-2 (xa-jit-sandbox-isolated) guests running
#   map-keys at catch-return depth 1700 (used to segfault the host), in -O1-JIT and GC64K.
# Usage: sh tests/rt3_tls_check.sh [work-dir]    (run from the repository root; needs build/alien and build/alien-compiler)
set -eu
W="${1:-build/rt3_tls_check}"; mkdir -p "$W"
COMP="${COMPILER:-build/alien-compiler}"; CLI="${CLI:-build/alien}"
cat > "$W/sk.aln" <<'AL'
(def crec ((n i64) m) (if (= n 0) (map-keys m) (catch-return (let ((r (crec (- n 1) m))) r))))
(def main () (list (crec 1700 (map 3 1 1 2 2 3))))
AL
cat > "$W/sb.aln" <<'AL'
(def guest (n) !jit
  (list (xa-jit-sandbox '((def crec (n m) (if (= n 0) (map-keys m) (catch-return (let ((r (crec (- n 1) m))) r))))
                          (def main (n) (crec n (map 3 1 1 2 2 3))))
                        "main" (list n) "none" 16777216 100000000)
        (xa-jit-sandbox-isolated '((def crec (n m) (if (= n 0) (map-keys m) (catch-return (let ((r (crec (- n 1) m))) r))))
                                   (def main (n) (crec n (map 3 1 1 2 2 3))))
                                 "main" (list n) "none" 16777216 100000000 20000)))
(def main () !jit (list (guest 10) (guest 1650) (guest 1700)))
AL
fail=0
exp='((1 2 3))'
got=$("$CLI" --jit-aln "$W/sk.aln" --sandbox --run main 2>&1 | head -1) || true
[ "$got" = "$exp" ] || { echo "FAIL: Tier-1 --sandbox map-keys at depth 1700: $got"; fail=1; }
exp='((#(ok (1 2 3)) #(ok (1 2 3))) (#(ok (1 2 3)) #(ok (1 2 3))) (#(ok (1 2 3)) #(ok (1 2 3))))'
for g in "" "--gc-size 65536"; do
  got=$("$COMP" $g --jit-aln "$W/sb.aln" --call main 2>&1 | head -1) || true
  [ "$got" = "$exp" ] || { echo "FAIL: sandbox tiers map-keys at depth ($g): $got"; fail=1; }
done
[ $fail -eq 0 ] && echo "rt3_tls_check: PASS"
exit $fail
