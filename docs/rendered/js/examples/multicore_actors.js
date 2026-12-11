// [Alien pure view (js) | 10 fns, 1 structs | 8 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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

/** Integer identifier assigned to each spawned Fibonacci worker actor. */
/** @typedef {bigint} WorkerId */

/** Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors. */
/** @typedef {[bigint, bigint, string, Float32Array, Uint8Array]} EchoTuple */

/** Summary tuple carrying worker count, worker total, and combined total with future result. */
/** @typedef {[bigint, bigint, bigint]} WorkerSummary */

/** Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums. */
/** @typedef {[bigint, boolean, boolean, bigint, bigint]} ZeroCopySummary */

/** Top-level result tuple returned by demo combining worker and zero-copy summaries. */
/** @typedef {[string, WorkerSummary, ZeroCopySummary]} ActorDemoResult */

/** Message protocol ADT exchanged between the demo parent and worker/echo actors. */
/** @typedef {{ tag: "WorkResult", id: WorkerId, val: bigint } | { tag: "BinBatch", buf: string, f32s: Float32Array, u8s: Uint8Array } | { tag: "EchoReply", nbytes: bigint, b0: bigint, buf: string, f32s: Float32Array, u8s: Uint8Array }} ActorMsg */
/** @param {WorkerId} id @param {bigint} val @returns {ActorMsg} */
function WorkResult(id, val) { return { tag: "WorkResult", id, val }; }
/** @param {string} buf @param {Float32Array} f32s @param {Uint8Array} u8s @returns {ActorMsg} */
function BinBatch(buf, f32s, u8s) { return { tag: "BinBatch", buf, f32s, u8s }; }
/** @param {bigint} nbytes @param {bigint} b0 @param {string} buf @param {Float32Array} f32s @param {Uint8Array} u8s @returns {ActorMsg} */
function EchoReply(nbytes, b0, buf, f32s, u8s) { return { tag: "EchoReply", nbytes, b0, buf, f32s, u8s }; }

/** Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN. */
/** @typedef {(ActorMsg | string)} ParentMsg */

/** Handle to the demo parent actor, which accepts ParentMsg. */
/** @typedef {Pid<ParentMsg>} ParentPid */

/** Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol. */
/** @typedef {Pid<ActorMsg>} WorkerPid */

/** Ordered list of spawned worker actor PIDs. */
/** @typedef {readonly WorkerPid[]} WorkerPids */

/**
 * Pure 0-tag compute helpers
 * Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
 */
// local
/** @param {bigint} n @param {bigint} a @param {bigint} b @returns {bigint} */
function fib(n, a, b) {
  if ((n <= 0n)) {
    return a;
  } else {
    return fib((n - 1n), b, (a + b));
  }
}

/** Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload. */
// local
/** @param {string} s @param {bigint} k @returns {string} */
function dblStr(s, k) {
  if ((k <= 0n)) {
    return s;
  } else {
    return dblStr((s + s), (k - 1n));
  }
}

/**
 * Actor shell functions (!actors)
 * Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
 */
// local
/** @param {bigint} n @caps !actors @returns {Promise<bigint>} */
function spawnFibFuture(n) {
  return future(fib(n, 0n, 1n));
}

/** Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent. */
// local
/** @param {(Promise<bigint> | null)} f @caps !actors @returns {bigint} */
function awaitOptFuture(f) {
  if (al_truthy(futurep(f))) {
    return force(f);
  } else {
    return 0n;
  }
}

/** Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent. */
// local
/** @param {ParentPid} parent @param {WorkerId} id @param {bigint} n @caps !actors @returns {string} */
function worker(parent, id, n) {
  send(parent, WorkResult(id, fib(n, 0n, 1n)));
  return sym("sent");
}

/** Spawns one Fibonacci worker actor per worker id and returns their collected pids. */
// local
/** @param {ParentPid} parent @param {readonly WorkerId[]} ids @param {bigint} n @param {WorkerPids} acc @caps !actors @returns {WorkerPids} */
function spawnFibWorkers(parent, ids, n, acc) {
  if ((ids === null)) {
    return reverse(acc);
  } else {
    return spawnFibWorkers(parent, tail(ids), n, cons(spawn(worker, [parent, head(ids), n]), acc));
  }
}

/** Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout. */
// local
/** @param {bigint} k @param {bigint} acc @caps !actors @returns {bigint} */
function collectResults(k, acc) {
  if ((k <= 0n)) {
    return acc;
  } else {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      throw new Error("Timed out waiting for actor worker result");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WorkResult")) {
        const id = __xar_m.id;
        const val = __xar_m.val;
        if ((id > 0n)) {
          return collectResults((k - 1n), (acc + val));
        }
      }
      return null;
    }
  }
}

/** Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers. */
// local
/** @param {ParentPid} parent @caps !actors @returns {string} */
function echoBin(parent) {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("Timed out waiting for BinBatch");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "BinBatch")) {
      const b = __xar_m.buf;
      const fv = __xar_m.f32s;
      const uv = __xar_m.u8s;
      send(parent, EchoReply(al_len(b), al_at(b, 0n), b, fv, uv));
      return sym("echoed");
    }
    return null;
  }
}

/** Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple. */
// local
/** @caps !actors @returns {EchoTuple} */
function recvEcho() {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("Timed out waiting for EchoReply");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EchoReply")) {
      const nb = __xar_m.nbytes;
      const b0 = __xar_m.b0;
      const buf = __xar_m.buf;
      const fv = __xar_m.f32s;
      const uv = __xar_m.u8s;
      if ((nb > 0n)) {
        return [nb, b0, buf, fv, uv];
      }
    }
    return null;
  }
}

/** Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check. */
/** @caps !actors @returns {ActorDemoResult} */
function demo() {
  const me = self();
  const futFib = spawnFibFuture(30n);
  const _workers = spawnFibWorkers(me, [1n, 2n, 3n, 4n], 30n, null);
  const total = collectResults(4n, 0n);
  const futVal = awaitOptFuture(futFib);
  const combine = ((a, b) => {
    return (a + b);
  });
  const grandTotal = combine(total, futVal);
  const big = dblStr("ALIEN001", 17n);
  const _p = send(me, big);
  const sb = recv();
  const fv = new Float32Array([f64(1n), f64(2n), f64(3n), f64(4n)]);
  const uv = Uint8Array.from([65n, 76n, 73n, 69n, 78n], Number);
  const w1 = spawn(echoBin, [me]);
  const w2 = spawn(echoBin, [me]);
  send(w1, BinBatch(sb, fv, uv));
  send(w2, BinBatch(sb, fv, uv));
  const r1 = recvEcho();
  const r2 = recvEcho();
  const b1 = al_at(r1, 2n);
  const b2 = al_at(r2, 2n);
  const fv1 = al_at(r1, 3n);
  const uv1 = al_at(r1, 4n);
  return [
    sym("actors-ok"),
    [4n, total, grandTotal],
    [
      al_at(r1, 0n),
      al_eq(sb, b1),
      al_eq(b1, b2),
      f64ToInt(fv1.reduce((a, b) => a + b, 0)),
      uv1.reduce((a, b) => a + BigInt(b), 0n)
    ]
  ];
}

