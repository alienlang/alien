#!/bin/sh
# act2_oom_check.sh -- an actor that exhausts its heap with a huge LIVE structure dies alone: its monitor gets (down pid error)
# and the process continues (the unwound actor's heap is reset before the exit cleanup allocates the (down ...) message).
# Needs a built build/alien-compiler; runs the program under `ulimit -v 1200000` (or qemu -R 1G on aarch64).
# Usage: [BACKEND=elf|air-m4b|aarch64] sh tests/act2_oom_check.sh [--backend elf|air-m4b|aarch64] [work-dir]
set -eu
BACKEND="${BACKEND:-elf}"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --backend)
      [ "$#" -ge 2 ] || { echo "ERROR: --backend requires elf|air-m4b|aarch64" >&2; exit 2; }
      BACKEND="$2"; shift 2 ;;
    --backend=*) BACKEND="${1#--backend=}"; shift ;;
    --) shift; break ;;
    -*) echo "ERROR: unknown option '$1'" >&2; exit 2 ;;
    *) break ;;
  esac
done
RUN_PFX=""
case "$BACKEND" in
  elf) COMP_CALL="xa-compile-to-elf-packed" ;;
  air-m4b) COMP_CALL="xa-compile-air-m4b-elf-packed" ;;
  aarch64)
    COMP_CALL="xa-compile-air-a64-to-elf-packed"
    if command -v qemu-aarch64 >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64)"
    elif command -v qemu-aarch64-static >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64-static)"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64-static" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64-static"
    else echo "[SKIP] act2_oom_check (aarch64): qemu-aarch64 not found"; exit 0
    fi ;;
  *) echo "ERROR: unknown BACKEND '$BACKEND' (expected elf, air-m4b, or aarch64)" >&2; exit 2 ;;
esac
if [ "$BACKEND" = elf ]; then W_DEF="build/act2_oom_check"; else W_DEF="build/act2_oom_check_$BACKEND"; fi
W="${1:-$W_DEF}"; mkdir -p "$W"
COMP="${COMPILER:-build/alien-compiler}"
cat > "$W/oom.aln" <<'AL'
(def mk ((i i64) (n i64) (acc list)) (if (>= i n) acc (mk (+ i 1) n (cons i acc))))
(def hog ((p pid) (n i64)) !actors (len (mk 0 n nil)))
(def main ((n i64)) (!actors !io)
  (let* ((b (spawn hog (list (self) n))) (_m (monitor b)) (r (recv-timeout 60000))) (list r (len (mk 0 1000 nil)))))
AL
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/oom.aln" --out-elf "$W/oom" >/dev/null
if [ "$BACKEND" = aarch64 ]; then
  out=$("$RUN_PFX" -R 1073741824 "$W/oom" --call main --args '(60000000)' 2>&1 || true)
else
  out=$(sh -c "ulimit -v 1200000; \"$W/oom\" --call main --args '(60000000)' 2>&1" || true)
fi
echo "$out" | head -3
case "$out" in
  "((ok down #<pid:"*" error) 1000)") echo "act2_oom_check ($BACKEND): PASS" ;;
  *) echo "FAIL: expected the monitor to get (down pid error) and the process to survive ($BACKEND)"; exit 1 ;;
esac
