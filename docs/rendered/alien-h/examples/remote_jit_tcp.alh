//! examples/remote_jit_tcp.aln -- 2-process horizontal TCP actors + remote code shipping, safe by construction
//!
//! Security model (read before copying this pattern):
//!   * node-listen binds 127.0.0.1 only (set ALIEN_NODE_BIND=<ipv4> to opt in to another interface).
//!   * Every TCP connection runs a mutual HMAC-SHA256 challenge-response keyed by env ALIEN_NODE_COOKIE (>= 16
//!     bytes, random); the cookie itself never crosses the wire, a fake listener cannot pass as the server, and
//!     node-listen / node-connect raise a Lisp error if it is missing or too short. Frames after the handshake
//!     are NOT encrypted or MACed (an on-path attacker can hijack the stream), so tunnel it (SSH/WireGuard) off-host.
//!   * Even an authenticated peer's code is never trusted: it runs in (xa-jit-sandbox ...) with caps "none"
//!     and hard max-bytes / max-steps limits, NOT in the unrestricted (xa-jit-call ...). Never grant such code
//!     the "net" capability: node-connect would turn this process into an HMAC oracle for any host it dials.
//!     The wire decoder additionally caps AST nesting depth at 256 and frames at 16 MiB.
//!   * The message shape is validated before use, so a malformed request is dropped instead of crashing the server.
//!   * The ports are random: the handshake has no channel binding, so a local user who pre-squats a predictable port
//!     could relay the (authenticated) conversation; random ports only make that harder, a tunnel/loopback-only
//!     deployment is the real answer. The server script uses mode 0600 inside a private 0700 directory,
//!     which the demo removes before propagating a launch or exchange error.
//!
//! Run: build/alien --file examples/remote_jit_tcp.aln --out-elf build/ex_remote_jit
//!      ALIEN_NODE_COOKIE="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
//!        build/ex_remote_jit --call demo --args '("build/alien-compiler")'

/// TCP port number used for local loopback actor node communication.
type port = i64;

/// Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
type astworkitem = (any, i64);

/// Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
type astworkstack = list<astworkitem>;

/// Symbol-keyed map holding untrusted remote request arguments.
type payloadmap = map<sym, any>;

/// Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
/// The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
/// no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
/// integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
enum jitmsg { jitreq(`reply-pid`: jitpid, `reply-port`: port, code: list<any>, `fn-name`: str, payload: payloadmap), jitresp(tag: sym, worker: jitpid, ans: any), jitbye() }

/// Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
type jitpid = pid<jitmsg>;

/// sys-exec reply list: the server exit code followed by its captured stdout and stderr.
type execresult = list<i64 | str>;

/// Handle to the actor collecting the launched server's ExecResult.
type execpid = pid<execresult>;

/// Pure 0-tag helpers
/// Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
fn `ast-push-vec`(v: vec, i: i64, n: i64, d: i64, stk: astworkstack) -> astworkstack {
  if `fx>=`(i, n) { stk } else { `ast-push-vec`(v, `fx+`(i, 1), n, d, cons([v[i], d], stk)) }
}

/// Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
fn `ast-bounded-loop`(stk: astworkstack, rem: i64, `max-depth`: i64) -> bool {
  cond {
    `fx<`(rem, 0) => nil,
    null(stk) => t,
    t => {
      let item = car(stk);
      let rest = cdr(stk);
      let node = item[0];
      let d = item[1];
      cond {
        `fx>`(d, `max-depth`) => nil,
        pairp(node) => `ast-bounded-loop`(cons([car(node), `fx+`(d, 1)], cons([cdr(node), d], rest)), `fx-`(rem, 1), `max-depth`),
        vecp(node) => let_par { n = len(node) } {
          if `fx>`(n, rem) { nil } else {
            `ast-bounded-loop`(`ast-push-vec`(node, 0, n, `fx+`(d, 1), rest), `fx-`(rem, 1), `max-depth`)
          }
        },
        stringp(node) => if `fx>`(len(node), 65536) { nil } else { `ast-bounded-loop`(rest, `fx-`(rem, 1), `max-depth`) },
        t => `ast-bounded-loop`(rest, `fx-`(rem, 1), `max-depth`),
      }
    },
  }
}

/// Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
fn `ast-bounded-p`(form, `max-nodes`: i64, `max-depth`: i64) -> bool { `ast-bounded-loop`(list([form, 0]), `max-nodes`, `max-depth`) }

/// Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
/// so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
/// a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
/// here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
fn `valid-req-fields-p`(`reply-pid`, `reply-port`, code, `fn-name`) -> bool {
  and(pidp(`reply-pid`), fixnump(`reply-port`), `fx>=`(`reply-port`, 1024), `fx<=`(`reply-port`, 65535), pairp(code), `ast-bounded-p`(code, 4096, 64), stringp(`fn-name`), `fx>`(len(`fn-name`), 0), `fx<=`(len(`fn-name`), 128))
}

/// Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
fn `rstrip-nl-loop`(s: str, end: i64) -> str {
  if `fx<=`(end, 0) { "" } else {
    let_par { cc = s[`fx-`(end, 1)] } {
      if `fx=`(cc, 10) || `fx=`(cc, 13) { `rstrip-nl-loop`(s, `fx-`(end, 1)) } else { sub(s, 0, end) }
    }
  }
}

/// Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
fn `parse-port-pair`(p1: port, `p2-raw`: port) -> values(port, port) {
  `values`(p1, if `fx=`(`p2-raw`, p1) { if `fx<`(p1, 31999) { `fx+`(p1, 1) } else { 20000 } } else { `p2-raw` })
}

/// Server & Client shell functions with explicit minimal effect tags
/// Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
/// and replies with JitResp until JitBye or a 5-second idle timeout.
sexp("(def srv-loop () (!actors !net !jit !try)\n  (recv-match\n    (JitBye 'bye)\n    ((JitReq reply-pid reply-port code fn-name payload)\n     :when (valid-req-fields-p reply-pid reply-port code fn-name)\n     ;; W^X JIT-compile the Lisp AST received over TCP inside a zero-cap sandbox!\n     ;; Result is #(ok value) or #(err message); looping / allocating / effectful code is stopped.\n     (let* ((sb-res (xa-jit-sandbox code fn-name (list payload) \"none\" 1048576 100000))\n            (jit-ans (if (and (vecp sb-res) (eq (at sb-res 0) 'ok))\n                       (at sb-res 1)\n                       (list 'sandbox-err sb-res))))\n       (xa-try (lambda ()\n         (node-connect 2 \"127.0.0.1\" reply-port)\n         (send reply-pid (JitResp 'remote-jit-ok (self) jit-ans))))\n       (srv-loop)))\n    (_ (srv-loop))\n    ((:after 5000) 'timeout)))")

/// Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
pub fn `run-server`(port: port, ready: str) (!actors !net !jit !try !fs) {
  `node-listen`(1, port);
  `write-file`(ready, "ready");
  `srv-loop`()
}

/// Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
sexp("(def run-client ((srv-port Port) (cli-port Port)) -> (list any) (!actors !net)\n  (node-connect 1 \"127.0.0.1\" srv-port)\n  (let* (((remote-main JitPid) (make-pid 1 1))\n         (code '((def agent-task (m)\n                   (list (get m 'kind)\n                         (* (get m 'n) 2)\n                         (len (get m 'v))))))\n         ((m PayloadMap) (map 'kind 'shipped-ast\n                              'n 1000000000000000000000000000000\n                              'v #(10 20 30 40)))\n         (_s (send remote-main (JitReq (self) cli-port code \"agent-task\" m)))\n         (ans (recv-match\n                ((JitResp tag worker res) (list tag worker res))\n                ((:after 5000) (error \"Remote JIT client timed out\")))))\n    (send remote-main (JitBye))\n    ans))")

/// Launches the separate JIT server process and reports its exit tuple to the parent.
pub fn `spawn-srv`(parent: execpid, comp: str, `srv-lp`: str, port: port, ready: str) (!actors !exec) {
  send(parent, `sys-exec`(list(comp, "--jit-aln", `srv-lp`, "--call", "run-server", "--args", `format-sexp`(list(port, ready))), ""))
}

/// Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
sexp("(def- wait-srv-ready ((ready str) (deadline i64)) (!actors !io !fs-ro !try)\n  (cond\n    ((not (null (sys-lstat ready))) t)\n    ((>= (sys-time-ns) deadline)\n     (error \"remote JIT server did not become ready within 10 seconds\"))\n    (t\n     (recv-match\n       ((list rc _out err) (server-exit-error rc err))\n       ((:after 20) (wait-srv-ready ready deadline))))))")

/// Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
fn `try-mk-priv-dir`() -> ?str !exec {
  let ex = `sys-exec`(list("/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""), "");
  let rc = nth(0, ex);
  let td = `rstrip-nl-loop`(nth(1, ex), len(nth(1, ex)));
  if and(`fx=`(rc, 0), `fx>`(len(td), 0), `fx=`(td[0], 47)) { td } else { nil }
}

/// Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
fn `mk-priv-dir`() -> str !exec {
  let_par { td = `try-mk-priv-dir`() } {
    if !null(td) { td } else { error("failed to create private temp dir") }
  }
}

/// Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
fn `try-random-port`() -> ?port !exec {
  let r = `sys-exec`(list("/bin/sh", "-c", "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"), "");
  let out = `rstrip-nl-loop`(nth(1, r), len(nth(1, r)));
  if `fx=`(nth(0, r), 0) && `fx>`(len(out), 0) { int(out) } else { nil }
}

/// Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
fn `random-port`() -> port !exec {
  let_par { p = `try-random-port`() } { if !null(p) { p } else { error("no random port") } }
}

/// Report the launched server's exit status and stderr instead of a backend-specific client error.
fn `server-exit-error`(rc: i64, err: str) {
  error(cat("Remote JIT server exited (rc=", str(rc), "): ", err))
}

/// Invokes a client callback against server and client ports while tracking its static effect set.
fn `run-client-fn`(f: fn(port, port) (!actors !net) -> list<any>, p1: port, p2: port) -> list<any> (!actors !net) { f(p1, p2) }

/// Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
sexp("(def- run-demo ((compiler-bin str) (td str) (p1 Port) (p2 Port)) -> (list any) (!actors !io !net !fs !exec !try)\n  (let* ((srv-lp (cat td \"/srv.aln\"))\n         (ready (cat td \"/ready\"))\n         (_w (bytes-write-file (read-file \"examples/remote_jit_tcp.aln\") srv-lp 384))\n         (_l (node-listen 2 p2))\n         (_bg (spawn spawn-srv (list (self) compiler-bin srv-lp p1 ready)))\n         (_wait (wait-srv-ready ready (+ (sys-time-ns) 10000000000)))\n         (attempt (xa-try (lambda () -> (list any)\n                            (run-client-fn (lambda ((sp Port) (cp Port)) -> (list any) (run-client sp cp)) p1 p2)))))\n    (recv-match\n      ((list rc _out err) (if (fx= rc 0) nil (server-exit-error rc err)))\n      ((:after 2000) nil))\n    (if (eq (at attempt 0) 'ok) (at attempt 1) (error (at attempt 1)))))")

/// Orchestrates the two-process demo and removes its private staging directory on success or error.
pub fn demo(`compiler-bin`: str) -> list<any> (!actors !io !net !fs !exec !try) {
  let (p1: port, p2: port) = `parse-port-pair`(`random-port`(), `random-port`());
  {
    let td = `mk-priv-dir`();
    let res = `xa-try`(|| -> list<any> { `run-demo`(`compiler-bin`, td, p1, p2) });
    let cleanup = `sys-exec`(list("/bin/rm", "-rf", "--", td), "");
    cond {
      !eq(res[0], 'ok) => error(res[1]),
      !`fx=`(car(cleanup), 0) => error(cat("Could not remove remote JIT scratch directory: ", td)),
      t => res[1],
    }
  }
}
