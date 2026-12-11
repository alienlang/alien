// [Alien pure view (js) | 19 fns, 1 structs | 12 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** TCP port number used for local loopback actor node communication. */
/** @typedef {bigint} Port */

/** Iterative AST-validator worklist item pairing a subexpression with its nesting depth. */
/** @typedef {[unknown, bigint]} AstWorkItem */

/** Explicit stack of pending `AstWorkItem` nodes for bounded AST validation. */
/** @typedef {readonly AstWorkItem[]} AstWorkStack */

/** Symbol-keyed map holding untrusted remote request arguments. */
/** @typedef {ReadonlyMap<string, unknown>} PayloadMap */

/**
 * Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
 * The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
 * no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
 * integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
 */
/** @typedef {{ _tag: "JitReq", replyPid: JitPid, replyPort: Port, code: readonly unknown[], fnName: string, payload: PayloadMap } | { _tag: "JitResp", tag: string, worker: JitPid, ans: unknown } | { _tag: "JitBye" }} JitMsg */
/** @param {JitPid} replyPid @param {Port} replyPort @param {readonly unknown[]} code @param {string} fnName @param {PayloadMap} payload @returns {JitMsg} */
function JitReq(replyPid, replyPort, code, fnName, payload) { return { _tag: "JitReq", replyPid, replyPort, code, fnName, payload }; }
/** @param {string} tag @param {JitPid} worker @param {unknown} ans @returns {JitMsg} */
function JitResp(tag, worker, ans) { return { _tag: "JitResp", tag, worker, ans }; }
/** @returns {JitMsg} */
function JitBye() { return { _tag: "JitBye" }; }

/** Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked. */
/** @typedef {Pid<JitMsg>} JitPid */

/** sys-exec reply list: the server exit code followed by its captured stdout and stderr. */
/** @typedef {readonly (bigint | string)[]} ExecResult */

/** Handle to the actor collecting the launched server's ExecResult. */
/** @typedef {Pid<ExecResult>} ExecPid */

/**
 * Pure 0-tag helpers
 * Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
 */
// local
/** @param {readonly unknown[]} v @param {bigint} i @param {bigint} n @param {bigint} d @param {AstWorkStack} stk @returns {AstWorkStack} */
function astPushVec(v, i, n, d, stk) {
  if ((i >= n)) {
    return stk;
  } else {
    return astPushVec(v, al_wrap((i + 1n)), n, d, cons([al_at(v, i), d], stk));
  }
}

/** Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings. */
// local
/** @param {AstWorkStack} stk @param {bigint} rem @param {bigint} maxDepth @returns {boolean} */
function astBoundedLoop(stk, rem, maxDepth) {
  if ((rem < 0n)) {
    return null;
  } else if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rest = tail(stk);
    const node = al_at(item, 0n);
    const d = al_at(item, 1n);
    if ((d > maxDepth)) {
      return null;
    } else if (pairp(node)) {
      return astBoundedLoop(cons([head(node), al_wrap((d + 1n))], cons([tail(node), d], rest)), al_wrap((rem - 1n)), maxDepth);
    } else if (vecp(node)) {
      const n = al_len(node);
      if ((n > rem)) {
        return null;
      } else {
        return astBoundedLoop(astPushVec(node, 0n, n, al_wrap((d + 1n)), rest), al_wrap((rem - 1n)), maxDepth);
      }
    } else if (stringp(node)) {
      if ((al_len(node) > 65536n)) {
        return null;
      } else {
        return astBoundedLoop(rest, al_wrap((rem - 1n)), maxDepth);
      }
    } else {
      return astBoundedLoop(rest, al_wrap((rem - 1n)), maxDepth);
    }
  }
}

/** Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds. */
// local
/** @param {bigint} maxNodes @param {bigint} maxDepth @returns {boolean} */
function astBoundedP(form, maxNodes, maxDepth) {
  return astBoundedLoop([[form, 0n]], maxNodes, maxDepth);
}

/**
 * Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
 * so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
 * a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
 * here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
 */
// local
/** @returns {boolean} */
function validReqFieldsP(replyPid, replyPort, code, fnName) {
  return (
    al_truthy(pidp(replyPid))
      ? (
        al_truthy(fixnump(replyPort))
          ? (
            (replyPort >= 1024n)
              ? (
                (replyPort <= 65535n)
                  ? (
                    pairp(code)
                      ? (
                        al_truthy(astBoundedP(code, 4096n, 64n))
                          ? (stringp(fnName) && (al_bool((al_len(fnName) > 0n)) && al_bool((al_len(fnName) <= 128n))))
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports. */
// local
/** @param {string} s @param {bigint} end @returns {string} */
function rstripNlLoop(s, end) {
  if ((end <= 0n)) {
    return "";
  } else {
    const cc = al_at(s, al_wrap((end - 1n)));
    if (((cc === 10n) || (cc === 13n))) {
      return rstripNlLoop(s, al_wrap((end - 1n)));
    } else {
      return al_sub(s, 0n, end);
    }
  }
}

/** Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999. */
// local
/** @param {Port} p1 @param {Port} p2Raw @returns {[Port, Port]} */
function parsePortPair(p1, p2Raw) {
  return [p1, ((p2Raw === p1) ? ((p1 < 31999n) ? al_wrap((p1 + 1n)) : 20000n) : p2Raw)];
}

/**
 * Server & Client shell functions with explicit minimal effect tags
 * Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
 * and replies with JitResp until JitBye or a 5-second idle timeout.
 */
/** @caps (!actors !net !jit !try) */
function srvLoop() {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return sym("timeout");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "JitBye")) {
      return sym("bye");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "JitReq")) {
      const replyPid = __xar_m.replyPid;
      const replyPort = __xar_m.replyPort;
      const code = __xar_m.code;
      const fnName = __xar_m.fnName;
      const payload = __xar_m.payload;
      if (al_truthy(validReqFieldsP(replyPid, replyPort, code, fnName))) {
        const sbRes = xaJitSandbox(code, fnName, [payload], "none", 1048576n, 100000n);
        const jitAns = (
          (vecp(sbRes) && al_eq(al_at(sbRes, 0n), sym("ok")))
            ? al_at(sbRes, 1n)
            : [sym("sandbox-err"), sbRes]
        );
        xaTry(
          (() => {
            nodeConnect(2n, "127.0.0.1", replyPort);
            return send(replyPid, JitResp(sym("remote-jit-ok"), self(), jitAns));
          })
        );
        return srvLoop();
      }
    }
    return srvLoop();
  }
}

/** Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop. */
/** @param {Port} port @param {string} ready @caps (!actors !net !jit !try !fs) */
function runServer(port, ready) {
  nodeListen(1n, port);
  writeFile(ready, "ready");
  return srvLoop();
}

/** Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye. */
/** @param {Port} srvPort @param {Port} cliPort @caps (!actors !net) @returns {readonly unknown[]} */
function runClient(srvPort, cliPort) {
  nodeConnect(1n, "127.0.0.1", srvPort);
  const remoteMain = makePid(1n, 1n);
  const code = [
    [
      sym("def"),
      sym("agent-task"),
      [sym("m")],
      [
        sym("list"),
        [sym("get"), sym("m"), [sym("quote"), sym("kind")]],
        [sym("*"), [sym("get"), sym("m"), [sym("quote"), sym("n")]], 2n],
        [sym("len"), [sym("get"), sym("m"), [sym("quote"), sym("v")]]]
      ]
    ]
  ];
  const m = new Map([
    [sym("kind"), sym("shipped-ast")],
    [sym("n"), 1000000000000000000000000000000n],
    [sym("v"), [10n, 20n, 30n, 40n]]
  ]);
  const _s = send(remoteMain, JitReq(self(), cliPort, code, "agent-task", m));
  const ans = (() => {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      throw new Error("Remote JIT client timed out");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "JitResp")) {
        const tag = __xar_m.tag;
        const worker = __xar_m.worker;
        const res = __xar_m.ans;
        return [tag, worker, res];
      }
      return null;
    }
  })();
  send(remoteMain, JitBye());
  return ans;
}

/** Launches the separate JIT server process and reports its exit tuple to the parent. */
/** @param {ExecPid} parent @param {string} comp @param {string} srvLp @param {Port} port @param {string} ready @caps (!actors !exec) */
function spawnSrv(parent, comp, srvLp, port, ready) {
  return send(
    parent,
    sysExec([comp, "--jit-aln", srvLp, "--call", "run-server", "--args", formatSexp([port, ready])], "")
  );
}

/** Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout. */
// local
/** @param {string} ready @param {bigint} deadline @caps (!actors !io !fs-ro !try) */
function waitSrvReady(ready, deadline) {
  if ((!(sysLstat(ready) === null))) {
    return true;
  } else if ((sysTimeNs() >= deadline)) {
    throw new Error("remote JIT server did not become ready within 10 seconds");
  } else {
    const __xar_msg = recvTimeout(20n); // recv-match
    if (__xar_msg === null) {
      return waitSrvReady(ready, deadline);
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && true && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const rc = head(__xar_m);
        const _out = head(tail(__xar_m));
        const err = head(tail(tail(__xar_m)));
        return serverExitError(rc, err);
      }
      return null;
    }
  }
}

/** Attempts to create a private 0700 temp directory (umask 077), returning nil on failure. */
// local
/** @caps !exec @returns {(string | null)} */
function tryMkPrivDir() {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""
    ],
    ""
  );
  const rc = nth(0n, ex);
  const td = rstripNlLoop(nth(1n, ex), al_len(nth(1n, ex)));
  if (((rc === 0n) && (al_len(td) > 0n) && (al_at(td, 0n) === 47n))) {
    return td;
  } else {
    return null;
  }
}

/** Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring. */
// local
/** @caps !exec @returns {string} */
function mkPrivDir() {
  const td = tryMkPrivDir();
  if ((!(td === null))) {
    return td;
  } else {
    throw new Error("failed to create private temp dir");
  }
}

/** Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure. */
// local
/** @caps !exec @returns {(Port | null)} */
function tryRandomPort() {
  const r = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"
    ],
    ""
  );
  const out = rstripNlLoop(nth(1n, r), al_len(nth(1n, r)));
  if (((nth(0n, r) === 0n) && (al_len(out) > 0n))) {
    return al_int(out);
  } else {
    return null;
  }
}

/** Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring. */
// local
/** @caps !exec @returns {Port} */
function randomPort() {
  const p = tryRandomPort();
  if ((!(p === null))) {
    return p;
  } else {
    throw new Error("no random port");
  }
}

/** Report the launched server's exit status and stderr instead of a backend-specific client error. */
// local
/** @param {bigint} rc @param {string} err */
function serverExitError(rc, err) {
  throw new Error(("Remote JIT server exited (rc=" + al_str(rc) + "): " + err));
}

/** Invokes a client callback against server and client ports while tracking its static effect set. */
// local
/** @param {((a0: Port, a1: Port) => readonly unknown[])} f @param {Port} p1 @param {Port} p2 @caps (!actors !net) @returns {readonly unknown[]} */
function runClientFn(f, p1, p2) {
  return f(p1, p2);
}

/** Runs the client only after the staged server has bound the listener, reporting early server exits cleanly. */
// local
/** @param {string} compilerBin @param {string} td @param {Port} p1 @param {Port} p2 @caps (!actors !io !net !fs !exec !try) @returns {readonly unknown[]} */
function runDemo(compilerBin, td, p1, p2) {
  const srvLp = (td + "/srv.aln");
  const ready = (td + "/ready");
  const _w = bytesWriteFile(readFile("examples/remote_jit_tcp.aln"), srvLp, 384n);
  const _l = nodeListen(2n, p2);
  const _bg = spawn(spawnSrv, [self(), compilerBin, srvLp, p1, ready]);
  const _wait = waitSrvReady(ready, (sysTimeNs() + 10000000000n));
  const attempt = xaTry(
    (() => {
      return runClientFn(((sp, cp) => {
        return runClient(sp, cp);
      }), p1, p2);
    })
  );
  {
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && true && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const rc = head(__xar_m);
        const _out = head(tail(__xar_m));
        const err = head(tail(tail(__xar_m)));
        if ((rc === 0n)) {
          null;
        } else {
          serverExitError(rc, err);
        }
      }
    }
  }
  if (al_eq(al_at(attempt, 0n), sym("ok"))) {
    return al_at(attempt, 1n);
  } else {
    throw new Error(al_at(attempt, 1n));
  }
}

/** Orchestrates the two-process demo and removes its private staging directory on success or error. */
/** @param {string} compilerBin @caps (!actors !io !net !fs !exec !try) @returns {readonly unknown[]} */
function demo(compilerBin) {
  const [p1, p2] = parsePortPair(randomPort(), randomPort());
  const td = mkPrivDir();
  const res = xaTry(
    (() => {
      return runDemo(compilerBin, td, p1, p2);
    })
  );
  const cleanup = sysExec(["/bin/rm", "-rf", "--", td], "");
  if ((!(al_eq(al_at(res, 0n), sym("ok"))))) {
    throw new Error(al_at(res, 1n));
  } else if ((!(head(cleanup) === 0n))) {
    throw new Error(("Could not remove remote JIT scratch directory: " + td));
  } else {
    return al_at(res, 1n);
  }
}

