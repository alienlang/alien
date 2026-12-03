#!/bin/sh
# act_auth_check.sh -- negative authentication tests for the TCP actor transport handshake (needs python3 and a built
# build/alien-compiler). All sockets are on 127.0.0.1 (random high ports or ephemeral ports); nothing leaves the host.
#   Listener side (a real node-listen process, a python client speaks the wire protocol by hand):
#     good handshake delivers a message; wrong cookie, a single flipped bit in the first / last MAC byte, a MAC with the
#     wrong direction label (reflection), swapped nonce order, a replayed response from an earlier session, random garbage,
#     truncated responses (peer closes, and peer stalls until the 5 s handshake timeout) are all rejected and nothing sent
#     after the failed handshake is ever delivered; 40 failed handshakes plus 40 idle half-open peers (more than the 32
#     pre-auth slots) do not stop a legitimate connector.
#   Connector side (a real node-connect process against a python fake listener): a wrong-cookie server MAC, wrong magic,
#     reflected MAC, zeroed MAC, truncated greeting, immediate close, short server MAC and a silent listener each make
#     node-connect raise with the matching diagnostic and the connector never sends a frame to the unauthenticated peer.
#   Cookie env: missing, 15-byte and 257-byte ALIEN_NODE_COOKIE are refused by node-listen and node-connect (16 and 256 work);
#     an invalid ALIEN_NODE_BIND is refused.
# Usage: [BACKEND=elf|air-m4b|aarch64] sh tests/act_auth_check.sh [--backend elf|air-m4b|aarch64] [work-dir]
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
case "$BACKEND" in
  elf) COMP_CALL="xa-compile-to-elf-packed" ;;
  air-m4b) COMP_CALL="xa-compile-air-m4b-elf-packed" ;;
  aarch64)
    COMP_CALL="xa-compile-air-a64-to-elf-packed"
    if command -v qemu-aarch64 >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64)"
    elif command -v qemu-aarch64-static >/dev/null 2>&1; then RUN_PFX="$(command -v qemu-aarch64-static)"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64"
    elif [ -n "${HOME:-}" ] && [ -x "$HOME/.local/bin/qemu-aarch64-static" ]; then RUN_PFX="$HOME/.local/bin/qemu-aarch64-static"
    else echo "[SKIP] act_auth_check (aarch64): qemu-aarch64 not found"; exit 0
    fi ;;
  *) echo "ERROR: unknown BACKEND '$BACKEND' (expected elf, air-m4b, or aarch64)" >&2; exit 2 ;;
esac
if ! command -v python3 >/dev/null 2>&1; then
  echo "[SKIP] act_auth_check ($BACKEND): python3 not found"; exit 0
fi
if [ "$#" -gt 1 ]; then usage >&2; exit 2; fi
. "$(dirname -- "$0")/act_harness_common.sh"
act_init "${1:-${TMPDIR:-/tmp}}"
COMP="${COMPILER:-build/alien-compiler}"
export ALIEN_NODE_COOKIE="${ALIEN_NODE_COOKIE:-0123456789abcdef0123456789abcdef}"
cat > "$W/srv.aln" <<'AL'
(def loop () (!actors !io)
  (let ((m (recv-timeout 40000)))
    (if m
      (progn (print (list 'got (cdr m))) (if (equal (cdr m) 222) 'done (loop)))
      'timeout)))
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (loop))
AL
cat > "$W/cl.aln" <<'AL'
(def main ((port i64)) (!actors !net !io)
  (node-connect 1 "127.0.0.1" port)
  (print 'connected))
AL
cat > "$W/ln.aln" <<'AL'
(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (print 'listening))
AL
cat > "$W/srv_cases.py" <<'PY'
import socket,struct,hmac,hashlib,os,sys,time
port=int(sys.argv[1]); COOKIE=os.environ['ALIEN_NODE_COOKIE'].encode()
PID=(1<<32)|1
def frame(v): p=b'\x01'+struct.pack('<q',v); return struct.pack('<IQ',len(p),PID)+p
def mac(c,l,a,b): return hmac.new(c,l+a+b,hashlib.sha256).digest()
def recvn(s,n):
    d=b''
    while len(d)<n:
        x=s.recv(n-len(d))
        if not x: break
        d+=x
    return d
def attempt(resp, check_server_mac=True, close_after=True, wait=8):
    """returns (greeting_ok, server_mac_or_None). resp(ns,nc)->bytes sent after the greeting."""
    s=socket.create_connection(('127.0.0.1',port),timeout=wait)
    g=recvn(s,40)
    assert g[:8]==b'ALNODE02' and len(g)==40, 'bad greeting'
    ns=g[8:]; nc=os.urandom(32)
    data=resp(ns,nc)
    if data: s.sendall(data)
    if close_after is False:
        pass
    try: r=recvn(s,32)
    except (socket.timeout,OSError): r=b''
    # whatever happened, try to push a message through; it must never be delivered unless r is the valid server MAC
    ok = (len(r)==32 and r==mac(COOKIE,b'ALNODE-S',nc,ns))
    try: s.sendall(frame(666 if not ok else 111))
    except OSError: pass
    time.sleep(0.05); s.close()
    return ok,len(r)
bad=0
def expect(name,got,want):
    global bad
    if got!=want: print('FAIL:',name,'got',got,'want',want); bad=1
    else: print('ok:',name)
good=lambda ns,nc: nc+mac(COOKIE,b'ALNODE-C',ns,nc)
# 1 good handshake
expect('good handshake',attempt(good)[0],True)
replay={}
def rec(ns,nc):
    d=good(ns,nc); replay['d']=d; return d
attempt(rec)
# 2 negative cases: each must be rejected (no 32-byte server MAC, nothing delivered)
def flip(i):
    def f(ns,nc):
        m=bytearray(mac(COOKIE,b'ALNODE-C',ns,nc)); m[i]^=1; return nc+bytes(m)
    return f
cases=[
 ('wrong cookie', lambda ns,nc: nc+mac(b'X'*32,b'ALNODE-C',ns,nc)),
 ('wrong cookie, same length prefix', lambda ns,nc: nc+mac(COOKIE[:-1]+bytes([COOKIE[-1]^1]),b'ALNODE-C',ns,nc)),
 ('flip bit in first MAC byte', flip(0)),
 ('flip bit in middle MAC byte', flip(16)),
 ('flip bit in last MAC byte', flip(31)),
 ('reflection (S label)', lambda ns,nc: nc+mac(COOKIE,b'ALNODE-S',ns,nc)),
 ('reflection (S label, Nc|Ns)', lambda ns,nc: nc+mac(COOKIE,b'ALNODE-S',nc,ns)),
 ('swapped nonce order', lambda ns,nc: nc+mac(COOKIE,b'ALNODE-C',nc,ns)),
 ('replayed response of an earlier session', lambda ns,nc: replay['d']),
 ('all-zero MAC', lambda ns,nc: nc+bytes(32)),
 ('random garbage', lambda ns,nc: os.urandom(64)),
 ('empty response then close', lambda ns,nc: b''),
 ('10 bytes then close', lambda ns,nc: nc[:10]),
 ('nonce only (32 bytes) then close', lambda ns,nc: nc),
 ('63 of 64 bytes then close', lambda ns,nc: good(ns,nc)[:63]),
]
for name,fn in cases:
    ok,n=attempt(fn)
    expect(name+' rejected',(ok,n),(False,0))
# 3 truncated response while the peer stalls (server must give up at its 5 s handshake timeout, not hang)
def stall():
    s=socket.create_connection(('127.0.0.1',port),timeout=9)
    g=recvn(s,40); ns=g[8:]; nc=os.urandom(32)
    s.sendall(good(ns,nc)[:40]); t=time.time()
    try: r=s.recv(32)
    except OSError: r=b''
    return r==b'' and time.time()-t<8.5
expect('stalled truncated response times out',stall(),True)
# 4 slot exhaustion: 40 failed handshakes and 40 idle half-open peers must not lock out a legitimate connector
for i in range(40): attempt(flip(i%32))
idle=[]
for i in range(40):
    try: idle.append(socket.create_connection(('127.0.0.1',port),timeout=5))
    except OSError: pass
time.sleep(0.3)
okc=0
for i in range(5):
    try:
        if attempt(good)[0]: okc+=1; break
    except Exception: time.sleep(0.5)
expect('legitimate connector succeeds with 40 idle half-open peers',okc>0,True)
for s in idle: s.close()
time.sleep(6)
# 4b R3-5: unauthenticated stalled sockets must not consume rt_tcp_conn_cnt (100 auth + 28 stalled unauth -> 5/5 legit auth)
def open_auth():
    s=socket.create_connection(('127.0.0.1',port),timeout=5)
    g=recvn(s,40)
    if len(g)!=40 or g[:8]!=b'ALNODE02': s.close(); return None
    ns=g[8:]; nc=os.urandom(32)
    s.sendall(good(ns,nc))
    r=recvn(s,32)
    if len(r)!=32 or r!=mac(COOKIE,b'ALNODE-S',nc,ns): s.close(); return None
    return s
auths=[]; stalled=[]
for _ in range(100):
    sk=open_auth()
    if sk: auths.append(sk)
for _ in range(28):
    try: stalled.append(socket.create_connection(('127.0.0.1',port),timeout=5))
    except OSError: pass
time.sleep(0.2)
legit_ok=0
for _ in range(5):
    sk=open_auth()
    if sk: legit_ok+=1; auths.append(sk)
expect('pre-auth stalled sockets do not exhaust conn budget (100 auth + 28 unauth -> 5/5 legit)',(len(auths)>=100 and legit_ok==5),True)
for s in auths+stalled: s.close()
time.sleep(0.3)
# 5 final authenticated message ends the listener
s=socket.create_connection(('127.0.0.1',port),timeout=8)
g=recvn(s,40); ns=g[8:]; nc=os.urandom(32); s.sendall(good(ns,nc)); recvn(s,32); s.sendall(frame(222)); time.sleep(0.3); s.close()
sys.exit(bad)
PY
cat > "$W/cl_cases.py" <<'PY'
import socket,hmac,hashlib,os,sys,subprocess,threading,time
CL=sys.argv[1]; RUNNER=[sys.argv[2]] if len(sys.argv)>2 and sys.argv[2] else []; COOKIE=os.environ['ALIEN_NODE_COOKIE'].encode()
def mac(c,l,a,b): return hmac.new(c,l+a+b,hashlib.sha256).digest()
bad=0
def recvn(s,n):
    d=b''
    while len(d)<n:
        x=s.recv(n-len(d))
        if not x: break
        d+=x
    return d
def run(name,behave,want,want_rc_ok):
    global bad
    ls=socket.socket(); ls.bind(('127.0.0.1',0)); ls.listen(1); ls.settimeout(0.2); port=ls.getsockname()[1]
    extra=[]
    accept_errors=[]
    connector_done=threading.Event()
    def srv():
        try:
            while True:
                try:
                    c,_=ls.accept(); break
                except socket.timeout:
                    if connector_done.is_set():
                        accept_errors.append('connector exited before connecting'); return
                except OSError as e:
                    accept_errors.append(str(e)); return
            c.settimeout(8)
            try: behave(c,extra)
            except (OSError,AssertionError): pass
            # anything the connector sends after its (at most 64-byte) response is a protocol violation toward an unauthenticated peer
            try:
                c.settimeout(0.5); x=c.recv(4096)
                extra.append(len(x))
            except OSError: pass
            c.close()
        finally: ls.close()
    t=threading.Thread(target=srv); t.start()
    try:
        p=subprocess.run(RUNNER+[CL,'--call','main','--args','(%d)'%port],capture_output=True,text=True,timeout=40)
    finally:
        connector_done.set()
        t.join()
    out=p.stdout+p.stderr
    okmsg=(want in out)
    okrc=((p.returncode==0)==want_rc_ok)
    leaked=[x for x in extra if x>0]
    if not (okmsg and okrc) or leaked or accept_errors:
        bad=1; print('FAIL:',name,'rc',p.returncode,'out',out[:200].replace('\n',' '),'extra',extra,'accept error',accept_errors)
    else: print('ok:',name)
def greet(c):
    ns=os.urandom(32); c.sendall(b'ALNODE02'+ns); return ns
def resp(c):
    r=recvn(c,64); return r[:32],r[32:]
def good(c,x):
    ns=greet(c); nc,m=resp(c)
    if m==mac(COOKIE,b'ALNODE-C',ns,nc): c.sendall(mac(COOKIE,b'ALNODE-S',nc,ns))
AUTH='failed ALIEN_NODE_COOKIE authentication'
run('good fake listener accepted',good,'connected',True)
# Stop after the first case for the startup-error probe; do not run the wire cases against a missing fixture.
if len(sys.argv)>3 and sys.argv[3]=='--startup-only': sys.exit(bad)
def wrongcookie(c,x):
    ns=greet(c); nc,m=resp(c); c.sendall(mac(b'Z'*32,b'ALNODE-S',nc,ns))
run('wrong-cookie server MAC rejected',wrongcookie,AUTH,False)
def flipserver(i):
    def f(c,x):
        ns=greet(c); nc,m=resp(c); b=bytearray(mac(COOKIE,b'ALNODE-S',nc,ns)); b[i]^=1; c.sendall(bytes(b))
    return f
run('server MAC first byte flipped rejected',flipserver(0),AUTH,False)
run('server MAC last byte flipped rejected',flipserver(31),AUTH,False)
def wrongmagic(c,x): c.sendall(b'ALNODE01'+os.urandom(32))
run('wrong magic rejected',wrongmagic,AUTH,False)
def reflect(c,x):
    ns=greet(c); nc,m=resp(c); c.sendall(m)
run('reflected client MAC rejected',reflect,AUTH,False)
def swapped(c,x):
    ns=greet(c); nc,m=resp(c); c.sendall(mac(COOKIE,b'ALNODE-S',ns,nc))
run('server MAC with swapped nonce order rejected',swapped,AUTH,False)
def zero(c,x):
    greet(c); resp(c); c.sendall(bytes(32))
run('all-zero server MAC rejected',zero,AUTH,False)
def trunc(c,x): c.sendall(b'ALNODE02'+os.urandom(12))
run('truncated greeting',trunc,'truncated handshake greeting',False)
run('listener closes immediately',lambda c,x: None,'listener closed or refused',False)
def shortmac(c,x):
    ns=greet(c); nc,m=resp(c); c.sendall(mac(COOKIE,b'ALNODE-S',nc,ns)[:16])
run('short server MAC (capacity diagnostic)',shortmac,'at capacity',False)
def magiconly(c,x):
    ns=greet(c); resp(c); c.sendall(b'ALNODE02')
run('magic-only reply (capacity diagnostic)',magiconly,'at capacity',False)
def silent(c,x): time.sleep(7)
run('silent listener times out',silent,'timed out waiting',False)
sys.exit(bad)
PY
fail=0
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/srv.aln" --out-elf "$W/srv" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/cl.aln" --out-elf "$W/cl" >/dev/null
"$COMP" --call "$COMP_CALL" --aln-file-arg "$W/ln.aln" --out-elf "$W/ln" >/dev/null
# --- listener side ---
act_listen "$W/srv.out" "$W/srv"
SP=$ACT_PID
if ! python3 -I "$W/srv_cases.py" "$ACT_PORT"; then
  fail=1
  kill "$SP" 2>/dev/null || :
fi
if ! act_wait "$SP"; then echo "FAIL: listener exited unsuccessfully"; fail=1; fi
for v in 111 222; do
  grep -q "^(got $v)\$" "$W/srv.out" || { echo "FAIL: authenticated message $v not delivered (srv.out: $(head -c 200 "$W/srv.out"))"; fail=1; }
done
if grep -q "^(got 666)" "$W/srv.out"; then echo "FAIL: a frame from a peer that failed the handshake was delivered"; fail=1; fi
[ "$(grep -c '^(got' "$W/srv.out")" -eq 4 ] || { echo "FAIL: unexpected number of delivered messages ($(grep -c '^(got' "$W/srv.out"), want 4: 111 three times + 222)"; fail=1; }
# --- connector side ---
# Regress the early-exit case separately: a connector that never calls connect must not hang the test thread.
probe_rc=0
python3 -I "$W/cl_cases.py" /bin/false '' --startup-only > "$W/startup.out" 2>&1 || probe_rc=$?
if [ "$probe_rc" -ne 1 ] || ! grep -q 'connector exited before connecting' "$W/startup.out"; then
  echo "FAIL: connector startup failure was not reported (log: $(head -c 400 "$W/startup.out"))"; fail=1
fi
python3 -I "$W/cl_cases.py" "$W/cl" "$RUN_PFX" || fail=1
# --- cookie / bind env validation (no sockets are opened when the check fails) ---
envchk() { # name cookie-or-UNSET binary want-substring want-ok
  rc=0; port=$PORTX
  [ "$3" != "$W/cl" ] || port=1 # A legal connector port; cookie validation comes before dialing.
  if [ "$2" = UNSET ]; then out=$(env -u ALIEN_NODE_COOKIE ${RUN_PFX:+"$RUN_PFX"} "$3" --call main --args "($port)" 2>&1) || rc=$?
  else out=$(env ALIEN_NODE_COOKIE="$2" ${RUN_PFX:+"$RUN_PFX"} "$3" --call main --args "($port)" 2>&1) || rc=$?; fi
  case "$out" in *"$4"*) if [ "$rc" -eq "$5" ]; then echo "ok: $1"; return; fi ;; esac
  echo "FAIL: $1 (rc=$rc, got: $(printf %s "$out" | head -c 160))"; fail=1
}
# A successful listener can use an ephemeral port; rejected connectors never dial.
PORTX=0
c15=$(printf 'a%.0s' $(seq 1 15)); c16=$(printf 'a%.0s' $(seq 1 16)); c256=$(printf 'a%.0s' $(seq 1 256)); c257=$(printf 'a%.0s' $(seq 1 257))
envchk "node-listen without cookie refused" UNSET "$W/ln" "require env ALIEN_NODE_COOKIE" 1
envchk "node-connect without cookie refused" UNSET "$W/cl" "require env ALIEN_NODE_COOKIE" 1
envchk "node-listen 15-byte cookie refused" "$c15" "$W/ln" "require env ALIEN_NODE_COOKIE" 1
envchk "node-connect 257-byte cookie refused" "$c257" "$W/cl" "require env ALIEN_NODE_COOKIE" 1
envchk "node-listen 257-byte cookie refused" "$c257" "$W/ln" "require env ALIEN_NODE_COOKIE" 1
envchk "node-listen 16-byte cookie accepted" "$c16" "$W/ln" "listening" 0
envchk "node-listen 256-byte cookie accepted" "$c256" "$W/ln" "listening" 0
out=$(ALIEN_NODE_BIND=999.1.1.1 ${RUN_PFX:+"$RUN_PFX"} "$W/ln" --call main --args "($PORTX)" 2>&1 || true)
case "$out" in *"ALIEN_NODE_BIND must be a dotted-quad"*) echo "ok: invalid ALIEN_NODE_BIND refused";; *) echo "FAIL: invalid ALIEN_NODE_BIND (got: $(printf %s "$out" | head -c 160))"; fail=1;; esac
[ $fail -eq 0 ] && echo "act_auth_check ($BACKEND): PASS"
exit $fail
