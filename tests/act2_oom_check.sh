#!/bin/sh
# act2_oom_check.sh -- an actor that exhausts its heap with a huge LIVE structure dies alone: its monitor gets (down pid error)
# and the process continues (the unwound actor's heap is reset before the exit cleanup allocates the (down ...) message).
# Needs a built build/alien-compiler; runs the program under `ulimit -v 1200000`.  Usage: sh tests/act2_oom_check.sh [work-dir]
set -eu
W="${1:-build/act2_oom_check}"; mkdir -p "$W"
COMP="${COMPILER:-build/alien-compiler}"
cat > "$W/oom.aln" <<'AL'
(def mk ((i i64) (n i64) (acc list)) (if (>= i n) acc (mk (+ i 1) n (cons i acc))))
(def hog ((p pid) (n i64)) !actors (len (mk 0 n nil)))
(def main ((n i64)) (!actors !io)
  (let* ((b (spawn hog (list (self) n))) (_m (monitor b)) (r (recv-timeout 60000))) (list r (len (mk 0 1000 nil)))))
AL
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/oom.aln" --out-elf "$W/oom" >/dev/null
out=$(sh -c "ulimit -v 1200000; \"$W/oom\" --call main --args '(60000000)' 2>&1" || true)
echo "$out" | head -3
case "$out" in
  "((ok down #<pid:"*" error) 1000)") echo "act2_oom_check: PASS" ;;
  *) echo "FAIL: expected the monitor to get (down pid error) and the process to survive"; exit 1 ;;
esac
