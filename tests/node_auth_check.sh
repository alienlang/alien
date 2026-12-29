#!/bin/sh
# node_auth_check.sh -- negative authentication test for the TCP actor handshake (no python): a listener started with
# ALIEN_NODE_COOKIE=<good> must answer the correct MAC with its own MAC, and must REJECT (close without answering) a MAC made
# with a wrong cookie and a correct MAC with a single flipped bit in any of several bytes (this exercises rt_nsec_ct_eq).
# The wire client is bash's /dev/tcp; the MACs are computed by tests/node_auth_mac.aln with the hmac-sha256 builtin.
# Usage: [TARGET=x86-64|aarch64] sh tests/node_auth_check.sh [--target x86-64|aarch64] [work-dir]
set -eu
TARGET="${TARGET:-x86-64}"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --target)
      [ "$#" -ge 2 ] || { echo "ERROR: --target requires x86-64|aarch64" >&2; exit 2; }
      TARGET="$2"; shift 2 ;;
    --target=*) TARGET="${1#--target=}"; shift ;;
    --) shift; break ;;
    -*) echo "ERROR: unknown option '$1'" >&2; exit 2 ;;
    *) break ;;
  esac
done
RUN_PFX=""
case "$TARGET" in
  x86-64) COMP_CALL="xa-compile-air-m4b-elf-packed" ;;
  aarch64)
    COMP_CALL="xa-compile-air-a64-to-elf-packed"
    if command -v qemu-aarch64 >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64)"
    elif command -v qemu-aarch64-static >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64-static)"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64-static" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64-static"
    else echo "[SKIP] node_auth_check (aarch64): qemu-aarch64 not found"; exit 0
    fi ;;
  *) echo "ERROR: unknown TARGET '$TARGET' (expected x86-64 or aarch64)" >&2; exit 2 ;;
esac
if ! command -v bash >/dev/null 2>&1; then echo "[SKIP] node-auth-negative ($TARGET): bash not found"; exit 0; fi
if [ "$TARGET" = x86-64 ]; then W_DEF="build/node_auth_check"; else W_DEF="build/node_auth_check_$TARGET"; fi
W="${1:-$W_DEF}"; mkdir -p "$W"
COMP="${COMPILER:-build/alien-compiler}"
ROOT=$(pwd)
exec bash -s -- "$W" "$COMP" "$ROOT" "$TARGET" "$COMP_CALL" "$RUN_PFX" <<'BASH'
set -eu
W="$1"; COMP="$2"; ROOT="$3"; TARGET="$4"; COMP_CALL="$5"; RUN_PFX="$6"
RUN_ARR=(); [ -n "$RUN_PFX" ] && RUN_ARR=("$RUN_PFX")
case "$COMP" in /*) ;; *) COMP="$ROOT/$COMP" ;; esac
mkdir -p "$W"; W=$(cd "$W" && pwd)
cat > "$W/srv.aln" <<'AL'
(def loop ((i i64)) (!actors !io)
  (let ((m (recv-timeout 2500)))
    (if m (progn (print (list 'got m)) (loop (+ i 1))) 'done)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (print "LISTENING")
  (loop 0))
AL
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/srv.aln" --out-elf "$W/srv" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$ROOT/tests/node_auth_mac.aln" --out-elf "$W/mac" >/dev/null
GOOD=0123456789abcdef0123456789abcdef
BAD=xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
# The port can be taken: a server that ends without its post-listen marker gets another one, up to five times.
for try in 1 2 3 4 5; do
  PORT=$(( 20000 + (RANDOM % 20000) ))
  exec 4< <(export ALIEN_NODE_COOKIE=$GOOD ALIEN_NODE_BIND=127.0.0.1; exec "${RUN_ARR[@]}" "$W/srv" --call main --args "($PORT)" 2>"$W/srv.log")
  SPID=$!; trap 'kill "$SPID" 2>/dev/null || true; wait "$SPID" 2>/dev/null || true' EXIT
  rc=0; ready=; IFS= read -r -t 10 ready <&4 || rc=$?; [ "$ready" != LISTENING ] || break
  echo "node-auth listener did not start on port $PORT (try $try, read status $rc)" >&2; cat "$W/srv.log" >&2
  # Status 1 is the end of its output. A server that hangs or says something else is an error at once.
  if [ "$try" = 5 ] || [ "$rc" != 1 ] || [ -n "$ready" ]; then echo "FAIL: node-auth listener did not start" >&2; exit 1; fi
done
fail=0
# attempt NAME COOKIE FLIP EXPECT(ok|rejected)
attempt() {
  name=$1; cookie=$2; flip=$3; want=$4
  printf '%s' "$cookie" > "$W/cookie.txt"
  : > "$W/g.bin"; : > "$W/reply.bin"
  exec 3<>/dev/tcp/127.0.0.1/$PORT
  timeout 5 head -c 40 <&3 > "$W/g.bin" || true
  if [ "$(stat -c %s "$W/g.bin")" != 40 ]; then echo "FAIL: $name: no 40-byte greeting"; exec 3>&-; fail=1; return; fi
  ( cd "$W" && "${RUN_ARR[@]}" "$W/mac" --call resp --args "($flip)" >/dev/null )
  cat "$W/resp.bin" >&3
  # A rejected MAC must make the server CLOSE the connection: a read that times out (124) means it hung instead.
  rrc=0; timeout 3 head -c 32 <&3 > "$W/reply.bin" || rrc=$?
  exec 3>&-
  got=$(stat -c %s "$W/reply.bin")
  if [ "$want" = ok ]; then
    if [ "$got" = 32 ] && cmp -s "$W/reply.bin" "$W/expect.bin"; then echo "ok: $name accepted (server MAC verified)"
    else echo "FAIL: $name: expected the server MAC, got $got bytes"; fail=1; fi
  else
    if [ "$rrc" -eq 124 ]; then echo "FAIL: $name: the server neither answered nor closed the connection within 3 s"; fail=1
    elif [ "$got" = 0 ]; then echo "ok: $name rejected (connection closed, no reply)"
    else echo "FAIL: $name: a forged MAC was ANSWERED ($got bytes)"; fail=1; fi
  fi
}
attempt good "$GOOD" -1 ok
attempt wrong-cookie "$BAD" -1 rejected
for b in 0 7 15 16 31; do attempt "flipped-bit-in-mac-byte-$b" "$GOOD" $b rejected; done
attempt good-again "$GOOD" -1 ok
[ "$fail" -eq 0 ] && echo "node_auth_check ($TARGET): PASS"
exit $fail
BASH
