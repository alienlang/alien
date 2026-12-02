#!/bin/sh
# node_auth_check.sh -- negative authentication test for the TCP actor handshake (no python): a listener started with
# ALIEN_NODE_COOKIE=<good> must answer the correct MAC with its own MAC, and must REJECT (close without answering) a MAC made
# with a wrong cookie and a correct MAC with a single flipped bit in any of several bytes (this exercises rt_nsec_ct_eq).
# The wire client is bash's /dev/tcp; the MACs are computed by tests/node_auth_mac.aln with the hmac-sha256 builtin.
# Usage: sh tests/node_auth_check.sh [work-dir]    (loopback; run from the repository root; needs bash)
set -eu
if ! command -v bash >/dev/null 2>&1; then echo "[SKIP] node-auth-negative: bash not found"; exit 0; fi
W="${1:-build/node_auth_check}"; mkdir -p "$W"
COMP="${COMPILER:-build/alien-compiler}"
ROOT=$(pwd)
exec bash -s -- "$W" "$COMP" "$ROOT" <<'BASH'
set -eu
W="$1"; COMP="$2"; ROOT="$3"
case "$COMP" in /*) ;; *) COMP="$ROOT/$COMP" ;; esac
mkdir -p "$W"; W=$(cd "$W" && pwd)
cat > "$W/srv.aln" <<'AL'
(def loop ((i i64)) (!actors !io)
  (let ((m (recv-timeout 2500)))
    (if m (progn (print (list 'got m)) (loop (+ i 1))) 'done)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (loop 0))
AL
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/srv.aln" --out-elf "$W/srv" >/dev/null
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$ROOT/tests/node_auth_mac.aln" --out-elf "$W/mac" >/dev/null
GOOD=0123456789abcdef0123456789abcdef
BAD=xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
PORT=$(( 20000 + (RANDOM % 20000) ))
ALIEN_NODE_COOKIE=$GOOD "$W/srv" --call main --args "($PORT)" >"$W/srv.log" 2>&1 &
SPID=$!
trap 'kill $SPID 2>/dev/null || true' EXIT
sleep 1
fail=0
# attempt NAME COOKIE FLIP EXPECT(ok|rejected)
attempt() {
  name=$1; cookie=$2; flip=$3; want=$4
  printf '%s' "$cookie" > "$W/cookie.txt"
  : > "$W/g.bin"; : > "$W/reply.bin"
  exec 3<>/dev/tcp/127.0.0.1/$PORT
  timeout 5 head -c 40 <&3 > "$W/g.bin" || true
  if [ "$(stat -c %s "$W/g.bin")" != 40 ]; then echo "FAIL: $name: no 40-byte greeting"; exec 3>&-; fail=1; return; fi
  ( cd "$W" && "$W/mac" --call resp --args "($flip)" >/dev/null )
  cat "$W/resp.bin" >&3
  timeout 3 head -c 32 <&3 > "$W/reply.bin" || true
  exec 3>&-
  got=$(stat -c %s "$W/reply.bin")
  if [ "$want" = ok ]; then
    if [ "$got" = 32 ] && cmp -s "$W/reply.bin" "$W/expect.bin"; then echo "ok: $name accepted (server MAC verified)"
    else echo "FAIL: $name: expected the server MAC, got $got bytes"; fail=1; fi
  else
    if [ "$got" = 0 ]; then echo "ok: $name rejected (connection closed, no reply)"
    else echo "FAIL: $name: a forged MAC was ANSWERED ($got bytes)"; fail=1; fi
  fi
}
attempt good "$GOOD" -1 ok
attempt wrong-cookie "$BAD" -1 rejected
for b in 0 7 15 16 31; do attempt "flipped-bit-in-mac-byte-$b" "$GOOD" $b rejected; done
attempt good-again "$GOOD" -1 ok
exit $fail
BASH
