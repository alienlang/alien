// [Alien pure view (js) | 9 fns, 1 structs | 7 effectful]
// effects: sys-exec=1, spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_list_head_or(xs, d) { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

/** Valid TCP port number (1..65535) used for local loopback actor node communication. */
/** @typedef {bigint} Port */

/** Closed singleton reply tag carried by verified TcpOk messages. */
/** @typedef {"tcp-actors-ok"} TcpOkTag */

/** Integer vector payload transmitted inside TCP actor request messages. */
/** @typedef {readonly bigint[]} PayloadVec */

/** Reply fields carry the doubled value as an exact `int`, which no 61-bit `i64` guard would admit. */
/** @typedef {[string, bigint, bigint]} TcpReplyTuple */

/**
 * Demo result list of the TcpOk fields. `(or sym int)` closes the union only because `int` is exact at
 * every width: the same union over `i64` would reject the BigInt this exchange carries.
 */
/** @typedef {readonly (string | bigint)[]} TcpReplyList */

/**
 * Message protocol ADT exchanged between the TCP server and client actor nodes.
 * The n/doubled payloads are exact `int`: the wire carries arbitrary-precision integers that an
 * i64 guard, and therefore any closed union over i64, would reject.
 */
/** @typedef {{ _tag: "TcpReq", n: bigint, values: PayloadVec } | { _tag: "TcpOk", tag: TcpOkTag, doubled: bigint, count: bigint }} TcpMsg */
/** @param {bigint} n @param {PayloadVec} values @returns {TcpMsg} */
function TcpReq(n, values) { return { _tag: "TcpReq", n, values }; }
/** @param {TcpOkTag} tag @param {bigint} doubled @param {bigint} count @returns {TcpMsg} */
function TcpOk(tag, doubled, count) { return { _tag: "TcpOk", tag, doubled, count }; }

/** Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked. */
/** @typedef {Pid<TcpMsg>} TcpPid */

/** sys-exec reply list: the child exit code followed by its captured stdout and stderr. */
/** @typedef {readonly (bigint | string)[]} ExecResult */

/** Handle to the actor collecting the launched server's ExecResult. */
/** @typedef {Pid<ExecResult>} ExecPid */

/**
 * Pure 0-tag helpers
 * Builds the TcpOk reply carrying twice the received integer and the vector's element count.
 */
// local
/** @param {bigint} n @param {PayloadVec} vals @returns {TcpMsg} */
function buildTcpReply(n, vals) {
  return TcpOk(sym("tcp-actors-ok"), (n * 2n), al_len(vals));
}

/** Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp. */
// local
/** @param {bigint} now @returns {[Port, Port]} */
function choosePorts(now) {
  const serverPort = (22000n + al_mod(al_div(now, 1000n), 10000n));
  return [serverPort, (serverPort + 1n)];
}

/**
 * TCP / Actor shell functions
 * Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
 * The shape test is inline rather than a typed helper: a peer can put any value on the wire (field guards
 * run at construction, not on receive), so a helper's `int` parameter guard would trap where this drops.
 */
/** @param {Port} serverPort @param {Port} clientPort @caps (!actors !net) @returns {boolean} */
function runServer(serverPort, clientPort) {
  nodeListen(1n, serverPort);
  const __xar_msg = recvTimeout(2000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("Actor server timed out");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TcpReq")) {
      const n = __xar_m.n;
      const vals = __xar_m.values;
      if ((numberp(n) && (!f64p(n)) && vecp(vals))) {
        nodeConnect(2n, "127.0.0.1", clientPort);
        const peer = makePid(2n, 1n);
        send(peer, buildTcpReply(n, vals));
        return true;
      }
    }
    throw new Error("Invalid actor request");
  }
}

/** Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple. */
/** @param {Port} serverPort @caps (!actors !net) @returns {TcpReplyTuple} */
function runClient(serverPort) {
  nodeConnect(1n, "127.0.0.1", serverPort);
  {
    const server = makePid(1n, 1n);
    send(server, TcpReq(1000000000000000000000000000000n, [10n, 20n, 30n, 40n]));
  }
  const __xar_msg = recvTimeout(2000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("Actor client timed out");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "TcpOk")) {
      const tag = __xar_m.tag;
      const doubled = __xar_m.doubled;
      const count = __xar_m.count;
      if (al_eq(tag, sym("tcp-actors-ok"))) {
        return [tag, doubled, count];
      }
    }
    return null;
  }
}

/** Waits up to timeout-ms for the background server actor exit code, returning nil on timeout. */
// local
/** @param {bigint} timeoutMs @caps !actors @returns {(bigint | null)} */
function awaitServerExit(timeoutMs) {
  const __xar_msg = recvTimeout(timeoutMs); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && true && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const rc = head(__xar_m);
      const _out = head(tail(__xar_m));
      const _err = head(tail(tail(__xar_m)));
      return rc;
    }
    return null;
  }
}

/** Invokes an effect-annotated client runner against server-port without requiring !dyn. */
// local
/** @param {((a0: Port) => TcpReplyTuple)} f @param {Port} serverPort @caps (!actors !net) @returns {TcpReplyTuple} */
function callClient(f, serverPort) {
  return f(serverPort);
}

/** Background actor that launches a server command and forwards its exit tuple. */
/** @param {ExecPid} parent @param {readonly string[]} argv @param {Port} serverPort @param {Port} clientPort @caps (!actors !exec) @returns {boolean} */
function spawnServer(parent, argv, serverPort, clientPort) {
  send(
    parent,
    sysExec(
      append(
        argv,
        ["--call", "run-server", "--args", ("(" + al_str(serverPort) + " " + al_str(clientPort) + ")")]
      ),
      ""
    )
  );
  return true;
}

/** Runs the loopback exchange with either a compiled server or an evaluator command prefix. */
/** @param {readonly string[]} argv @caps (!io !net !exec !actors) @returns {TcpReplyList} */
function demoWithServer(argv) {
  const [serverPort, clientPort] = choosePorts(sysTimeNs());
  const _ = nodeListen(2n, clientPort);
  const parent = self();
  const _worker = spawn(spawnServer, [parent, argv, serverPort, clientPort]);
  const earlyRc = awaitServerExit(200n);
  if ((!(earlyRc === null))) {
    throw new Error(("Actor server exited early with code " + al_str(earlyRc)));
  } else {
    const reply = callClient(((p) => {
      return runClient(p);
    }), serverPort);
    const serverRc = awaitServerExit(2000n);
    if ((al_eq(al_at(reply, 0n), sym("tcp-actors-ok")) && (!(serverRc === null)) && (serverRc === 0n))) {
      return [al_at(reply, 0n), al_at(reply, 1n), al_at(reply, 2n)];
    } else {
      throw new Error("Actor exchange did not complete");
    }
  }
}

/** Re-executes the current native program as the server, preserving the default demo entry point. */
/** @caps (!io !net !exec !actors) @returns {TcpReplyList} */
function demo() {
  return demoWithServer([al_list_head_or(sysArgv(), "")]);
}

