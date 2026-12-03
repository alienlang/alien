#!/bin/sh
# act_tcp_check.sh -- raw-socket checks for the TCP actor transport (needs python3 and a built build/alien-compiler).
#   1. wire tag 1 (int) outside the 61-bit fixnum range [-2^60, 2^60-1] is rejected like any malformed frame
#      (boundary values are delivered unchanged, out-of-range values close the connection).
#   2. remote mailbox backpressure: a peer flooding a listener whose actor does not receive keeps the listener's RSS
#      bounded (per-connection cap xa-rt-act-remote-conn-max = 16 MiB of queued remote messages; 256 MiB process-wide).
#   3. no head-of-line blocking: one connection pinning its per-connection budget on an actor that never receives does
#      not delay a second connection's message to a healthy actor.
#   4. no accounting leak: ~1.5 GiB (several times the global cap) of 1 MiB frames through a consuming receiver all
#      arrive, interleaved with frames to a dead pid and to an actor that exits early (their reservations are released).
#   5. per-connection accounting survives 260 closed connections that left undelivered bytes (slot generations: a slot is
#      reusable once its connection is gone), so a later flooding connection still cannot starve a quiet one.
#   6. fair outer cap: 20 flooding connections that fill the 256 MiB process-wide cap do not starve a quiet peer's small
#      message (a connection holding under 256 KiB is always admitted).
#   7. abandoned blocked readers are bounded: 150 connections whose reader is blocked on backpressure behind unread data and
#      whose peer is gone are closed after the 30 s no-progress timeout, freeing their threads and handshake budget.
#   8. total queued remote bytes are hard-bounded even with orphans: 2000 connections that each queue 64 small frames (256 KiB
#      charged) on an actor that never receives and then close would grow the listener without limit (~500 MiB); the process-wide
#      cap plus the shared 32 MiB small-connection pool keeps max RSS under 340 MiB (stated bound 288 MiB + runtime); the
#      refused/closed late connections are expected.
#   Scenarios 5..8 run in the background alongside 1..4 (their servers/clients use their own ports).
# Usage: [BACKEND=elf|air-m4b|aarch64] sh tests/act_tcp_check.sh [--backend elf|air-m4b|aarch64] [work-dir]
set -eu
usage() { echo "Usage: $0 [--backend elf|air-m4b|aarch64] [work-dir]"; }
BACKEND="${BACKEND:-elf}"
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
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
FLOOD_RSS_MAX=80000
STALE_RSS_MAX=348160
case "$BACKEND" in
  elf) COMP_CALL="xa-compile-to-elf-packed" ;;
  air-m4b) COMP_CALL="xa-compile-air-m4b-elf-packed" ;;
  aarch64)
    COMP_CALL="xa-compile-air-a64-to-elf-packed"
    if command -v qemu-aarch64 >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64)"
    elif command -v qemu-aarch64-static >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64-static)"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64-static" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64-static"
    else echo "[SKIP] act_tcp_check (aarch64): qemu-aarch64 not found"; exit 0
    fi
    FLOOD_RSS_MAX=160000
    STALE_RSS_MAX=430080 ;;
  *) echo "ERROR: unknown BACKEND '$BACKEND' (expected elf, air-m4b, or aarch64)" >&2; exit 2 ;;
esac
if ! command -v python3 >/dev/null 2>&1; then
  echo "[SKIP] act_tcp_check ($BACKEND): python3 not found"; exit 0
fi
if [ "$#" -gt 1 ]; then usage >&2; exit 2; fi
if [ ! -x /usr/bin/time ]; then
  echo "[SKIP] act_tcp_check ($BACKEND): /usr/bin/time not found"; exit 0
fi
. "$(dirname -- "$0")/act_harness_common.sh"
act_init "${1:-${TMPDIR:-/tmp}}"
COMP="${COMPILER:-build/alien-compiler}"
export ALIEN_NODE_COOKIE="${ALIEN_NODE_COOKIE:-0123456789abcdef0123456789abcdef}"
cat > "$W/srv.aln" <<'AL'
(def loop ((i i64)) (!actors !io)
  (let ((m (recv-timeout 20000)))
    (if m (progn (print (list 'got m)) (loop (+ i 1))) 'done)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (loop 0))
AL
cat > "$W/slow.aln" <<'AL'
(def spin ((until i64)) !io (if (> (sys-time-ns) until) 0 (spin until)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (let* ((_ (spin (+ (sys-time-ns) 6000000000)))) 'done))
AL
cat > "$W/cl.py" <<'PY'
import socket,struct,hmac,hashlib,os,sys
def hs(port,cookie=os.environ['ALIEN_NODE_COOKIE'].encode()):
    s=socket.create_connection(('127.0.0.1',port),timeout=8)
    g=b''
    while len(g)<40:
        d=s.recv(40-len(g))
        if not d: raise Exception('eof')
        g+=d
    assert g[:8]==b'ALNODE02'
    ns=g[8:]; nc=os.urandom(32)
    s.sendall(nc+hmac.new(cookie,b'ALNODE-C'+ns+nc,hashlib.sha256).digest())
    r=b''
    while len(r)<32:
        d=s.recv(32-len(r))
        if not d: raise Exception('eof2')
        r+=d
    assert r==hmac.new(cookie,b'ALNODE-S'+nc+ns,hashlib.sha256).digest()
    return s
PID=(1<<32)|1
def frame(payload): return struct.pack('<IQ',len(payload),PID)+payload
PY
cat > "$W/ints.py" <<'PY'
import sys,struct,socket
sys.path.insert(0,sys.argv[2]); from cl import hs,frame
port=int(sys.argv[1])
for v in [int(x) for x in sys.argv[3:]]:
    s=hs(port); s.sendall(frame(b'\x01'+struct.pack('<q',v))); s.settimeout(1.2)
    try: st='closed' if s.recv(10)==b'' else 'open'
    except socket.timeout: st='open'
    except OSError: st='closed'
    print(v,st); s.close()
PY
cat > "$W/flood.py" <<'PY'
import sys,struct,time
sys.path.insert(0,sys.argv[2]); from cl import hs,frame
s=hs(int(sys.argv[1])); one=frame(b'\x01'+struct.pack('<q',1)); n=0
try:
    for k in range(3000): s.sendall(one*1000); n+=1000
except Exception as e: print('send stopped after',n,'frames:',e)
PY
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/srv.aln" --out-elf "$W/srv" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/slow.aln" --out-elf "$W/slow" >/dev/null
fail=0
# --- 5..7 (started now, collected at the end): slot generations, fair outer cap, abandoned blocked readers ---
cat > "$W/hol2.aln" <<'AL'
(def spin ((until i64)) !io (if (> (sys-time-ns) until) 0 (spin until)))
(def b ((p pid)) (!actors !io) (let ((m (recv-timeout 45000))) (print (list 'B-got (if m (len (cdr m)) 'none)))))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (let* ((bp (spawn b (list (self)))) (_2 (spin (+ (sys-time-ns) 50000000000)))) 'done))
AL
cat > "$W/long.aln" <<'AL'
(def spin ((until i64)) !io (if (> (sys-time-ns) until) 0 (spin until)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (spin (+ (sys-time-ns) 120000000000)))
AL
cat > "$W/slot0.py" <<'PY'
import sys,struct,time
sys.path.insert(0,sys.argv[2]); from cl import hs
port=int(sys.argv[1])
def fr(pid,p): return struct.pack('<IQ',len(p),pid)+p
small=b'\x03'+struct.pack('<I',10)+b'a'*10
for i in range(260):
    s=hs(port); s.sendall(fr((1<<32)|1,small)); time.sleep(0.002); s.close()
time.sleep(0.5)
s1=hs(port); s1.settimeout(3)
fb=fr((1<<32)|1,b'\x03'+struct.pack('<I',1<<20)+b'a'*(1<<20))
try:
    for i in range(60): s1.sendall(fb)
except Exception as e: print('conn1 blocked after',i,'MiB')
s2=hs(port)
s2.sendall(fr((1<<32)|2,b'\x03'+struct.pack('<I',1<<20)+b'z'*(1<<20)))
time.sleep(6)
PY
cat > "$W/outer.py" <<'PY'
import sys,struct,time,threading
sys.path.insert(0,sys.argv[2]); from cl import hs
port=int(sys.argv[1])
def fr(pid,p): return struct.pack('<IQ',len(p),pid)+p
fb=fr((1<<32)|1,b'\x03'+struct.pack('<I',(1<<24)-64)+b'a'*((1<<24)-64))
def hog():
    s=hs(port); s.settimeout(4)
    try:
        for i in range(4): s.sendall(fb)
    except Exception: pass
ts=[threading.Thread(target=hog) for _ in range(20)]
for t in ts: t.start()
for t in ts: t.join()
s2=hs(port)
s2.sendall(fr((1<<32)|2,b'\x03'+struct.pack('<I',1000)+b'z'*1000))
time.sleep(8)
PY
cat > "$W/aband.py" <<'PY'
import sys,struct,time,os
sys.path.insert(0,sys.argv[2]); from cl import hs
port=int(sys.argv[1]); pd='/proc/'+sys.argv[3]
def fr(pid,p): return struct.pack('<IQ',len(p),pid)+p
f=fr((1<<32)|1,b'\x03'+struct.pack('<I',(1<<24)-64)+b'a'*((1<<24)-64))
for i in range(150):
    try: s=hs(port)
    except Exception: continue
    s.settimeout(0.1)
    try: s.sendall(f); s.sendall(f[:5000000])
    except Exception: pass
    s.close()
print('threads after abandon',len(os.listdir(pd+'/task')),flush=True)
time.sleep(35)
print('threads after 35s',len(os.listdir(pd+'/task')),flush=True)
try: hs(port).close(); print('handshake after timeout: OK')
except Exception as e: print('handshake after timeout FAILED',e)
PY
cat > "$W/stale.aln" <<'AL'
(def spin ((until i64)) !io (if (> (sys-time-ns) until) 0 (spin until)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (spin (+ (sys-time-ns) 20000000000))
  'done)
AL
cat > "$W/stale.py" <<'PY'
import sys,struct,time
sys.path.insert(0,sys.argv[2]); from cl import hs,frame
port=int(sys.argv[1]); one=frame(b'\x01'+struct.pack('<q',1)); ok=0
for i in range(2000):
    try: s=hs(port); s.sendall(one*64); ok+=1
    except Exception: time.sleep(0.01); continue
    time.sleep(0.003); s.close()
print('accepted',ok)
PY
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/stale.aln" --out-elf "$W/stale" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/hol2.aln" --out-elf "$W/hol2" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/long.aln" --out-elf "$W/long" >/dev/null
act_listen "$W/stale.out" "$W/stale" timed; SPD=$ACT_PID; SD=$ACT_SERVER
python3 -I "$W/stale.py" "$ACT_PORT" "$W" > "$W/stale.cl" 2>&1 & CLD=$!; act_track "$CLD"
act_listen "$W/slot0.out" "$W/hol2"; SPA=$ACT_PID
python3 -I "$W/slot0.py" "$ACT_PORT" "$W" > "$W/slot0.cl" 2>&1 & CLA=$!; act_track "$CLA"
act_listen "$W/outer.out" "$W/hol2"; SPB=$ACT_PID
python3 -I "$W/outer.py" "$ACT_PORT" "$W" > "$W/outer.cl" 2>&1 & CLB=$!; act_track "$CLB"
act_listen "$W/long.out" "$W/long"; SPC=$ACT_PID
python3 -I "$W/aband.py" "$ACT_PORT" "$W" "$ACT_SERVER" > "$W/aband.cl" 2>&1 & CLC=$!; act_track "$CLC"
act_listen "$W/srv.out" "$W/srv"; SP=$ACT_PID; P=$ACT_PORT
python3 -I "$W/ints.py" "$P" "$W" 5 -7 1152921504606846975 -1152921504606846976 \
  1152921504606846976 -1152921504606846977 4611686018427387904 9223372036854775807 > "$W/ints.out"
# The integer fixture stays alive for all client cases, then is stopped intentionally.
kill "$SP" 2>/dev/null || { echo "FAIL: integer listener exited before the checks completed"; fail=1; }
act_wait "$SP" 2>/dev/null || :
for v in 5 -7 1152921504606846975 -1152921504606846976; do
  grep -q "^(got (ok \. $v))\$" "$W/srv.out" || { echo "FAIL: in-range int $v not delivered"; fail=1; }
done
for v in 1152921504606846976 -1152921504606846977 4611686018427387904 9223372036854775807; do
  grep -q "^$v closed\$" "$W/ints.out" || { echo "FAIL: out-of-range int $v not rejected"; fail=1; }
  grep -q "(got (ok \. [-0-9]*))" "$W/srv.out" && [ "$(grep -c '^(got' "$W/srv.out")" -ne 4 ] && { echo "FAIL: extra message delivered"; fail=1; }
done
act_listen "$W/slow.out" "$W/slow" timed
SP=$ACT_PID; SS=$ACT_SERVER
python3 -I "$W/flood.py" "$ACT_PORT" "$W"
act_wait_server "$SP" "$SS"
rss=$(sed -n 's/.*Maximum resident set size (kbytes): //p' "$W/slow.out")
echo "flooded listener max RSS ($BACKEND): ${rss} KiB"
[ "${rss:-999999999}" -lt "$FLOOD_RSS_MAX" ] || { echo "FAIL: listener RSS not bounded by the remote backpressure cap"; fail=1; }
# --- 3. head-of-line blocking: connection 1 floods the busy main actor (never receives), connection 2 sends 2 MiB to actor B ---
cat > "$W/hol.aln" <<'AL'
(def spin ((until i64)) !io (if (> (sys-time-ns) until) 0 (spin until)))
(def b ((p pid)) (!actors !io) (let ((m (recv-timeout 12000))) (print (list 'B-got (len (cdr m))))))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (let* ((bp (spawn b (list (self)))) (_2 (spin (+ (sys-time-ns) 9000000000)))) 'done))
AL
cat > "$W/hol.py" <<'PY'
import sys,struct,time
sys.path.insert(0,sys.argv[2]); from cl import hs
port=int(sys.argv[1])
def fr(pid,p): return struct.pack('<IQ',len(p),pid)+p
s1=hs(port); s1.settimeout(3)
body=b'\x03'+struct.pack('<I',1<<20)+b'a'*(1<<20)
try:
    for i in range(100): s1.sendall(fr((1<<32)|1,body))
except Exception as e: print('conn1 blocked after',i,'MiB')
s2=hs(port)
s2.sendall(fr((1<<32)|2,b'\x03'+struct.pack('<I',2<<20)+b'z'*(2<<20)))
time.sleep(3)
PY
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/hol.aln" --out-elf "$W/hol" >/dev/null
act_listen "$W/hol.out" "$W/hol"; SP=$ACT_PID
if ! python3 -I "$W/hol.py" "$ACT_PORT" "$W" > "$W/hol.cl" 2>&1; then
  echo "FAIL: head-of-line client (log: $(head -c 400 "$W/hol.cl"))"; fail=1
fi
act_wait "$SP"
grep -q "conn1 blocked" "$W/hol.cl" || { echo "FAIL: connection 1 was never back-pressured"; fail=1; }
grep -q "^(b-got 2097152)\$" "$W/hol.out" || { echo "FAIL: head-of-line blocking: B did not get its message (hol.out: $(head -c 200 "$W/hol.out"))"; fail=1; }
# --- 4. accounting leak: 1500 x 1 MiB to a consuming receiver, mixed with frames to a dead pid and an exited actor ---
cat > "$W/leak.aln" <<'AL'
(def early ((p pid)) (!actors) (recv-timeout 3000))
(def count ((n i64)) (!actors !io)
  (let ((m (recv-timeout 4000))) (if m (count (+ n 1)) n)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (let* ((e (spawn early (list (self)))) (n (count 0))) (print (list 'count n))))
AL
cat > "$W/leak.py" <<'PY'
import sys,struct,time,threading
sys.path.insert(0,sys.argv[2]); from cl import hs
port=int(sys.argv[1])
def fr(pid,p): return struct.pack('<IQ',len(p),pid)+p
body=b'\x03'+struct.pack('<I',1<<20)+b'q'*(1<<20)
def run(pid,n):
    s=hs(port)
    for i in range(n): s.sendall(fr(pid,body))
ts=[threading.Thread(target=run,args=((1<<32)|1,500)) for _ in range(3)]
ts.append(threading.Thread(target=run,args=((1<<32)|999,200)))
for t in ts: t.start()
time.sleep(0.3)
ts.append(threading.Thread(target=run,args=((1<<32)|2,100))); ts[-1].start()
for t in ts: t.join()
PY
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/leak.aln" --out-elf "$W/leak" >/dev/null
act_listen "$W/leak.out" "$W/leak"; SP=$ACT_PID
if ! python3 -I "$W/leak.py" "$ACT_PORT" "$W" > "$W/leak.cl" 2>&1; then
  echo "FAIL: accounting client (log: $(head -c 400 "$W/leak.cl"))"; fail=1
fi
act_wait "$SP"
grep -q "^(count 1500)\$" "$W/leak.out" || { echo "FAIL: accounting leak or lost messages (leak.out: $(head -c 200 "$W/leak.out"))"; fail=1; }
for job in "slot0:$CLA" "outer:$CLB" "aband:$CLC" "stale:$CLD"; do
  name=${job%%:*}; pid=${job#*:}
  if ! act_wait "$pid"; then
    echo "FAIL: $name client (log: $(head -c 400 "$W/$name.cl"))"; fail=1
  fi
done
act_wait "$SPA"; act_wait "$SPB"
kill "$SPC" 2>/dev/null || : # This listener deliberately outlives the abandoned-reader check.
act_wait "$SPC" 2>/dev/null || :
act_wait_server "$SPD" "$SD"
grep -q "conn1 blocked" "$W/slot0.cl" || { echo "FAIL: slot scenario: connection 1 was never back-pressured"; fail=1; }
grep -q "^(b-got 1048576)\$" "$W/slot0.out" || { echo "FAIL: pinned slots starve a new connection (slot0.out: $(head -c 200 "$W/slot0.out"))"; fail=1; }
grep -q "^(b-got 1000)\$" "$W/outer.out" || { echo "FAIL: outer cap head-of-line blocking (outer.out: $(head -c 200 "$W/outer.out"))"; fail=1; }
grep -q "^handshake after timeout: OK\$" "$W/aband.cl" || { echo "FAIL: abandoned readers exhaust the connection budget (aband.cl: $(tr '\n' ' ' < "$W/aband.cl" | head -c 300))"; fail=1; }
at=$(sed -n 's/^threads after 35s //p' "$W/aband.cl")
[ "${at:-9999}" -lt 30 ] || { echo "FAIL: abandoned reader threads not released ($at left)"; fail=1; }
srss=$(sed -n 's/.*Maximum resident set size (kbytes): //p' "$W/stale.out")
echo "stale-orphan listener max RSS ($BACKEND): ${srss} KiB"
[ "${srss:-999999999}" -lt "$STALE_RSS_MAX" ] || { echo "FAIL: orphaned remote bytes not hard-bounded (RSS ${srss} KiB, $(cat "$W/stale.cl" 2>/dev/null))"; fail=1; }
[ $fail -eq 0 ] && echo "act_tcp_check ($BACKEND): PASS"
exit $fail
