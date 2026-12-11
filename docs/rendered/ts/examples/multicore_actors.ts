// [Alien pure view (ts) | 10 fns, 1 structs | 8 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

/** Integer identifier assigned to each spawned Fibonacci worker actor. */
export type WorkerId = bigint;

/** Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors. */
export type EchoTuple = [bigint, bigint, string, Float32Array, Uint8Array];

/** Summary tuple carrying worker count, worker total, and combined total with future result. */
export type WorkerSummary = [bigint, bigint, bigint];

/** Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums. */
export type ZeroCopySummary = [bigint, boolean, boolean, bigint, bigint];

/** Top-level result tuple returned by demo combining worker and zero-copy summaries. */
export type ActorDemoResult = [string, WorkerSummary, ZeroCopySummary];

/** Message protocol ADT exchanged between the demo parent and worker/echo actors. */
export type ActorMsg = { tag: "WorkResult"; id: WorkerId; val: bigint } | { tag: "BinBatch"; buf: string; f32s: Float32Array; u8s: Uint8Array } | { tag: "EchoReply"; nbytes: bigint; b0: bigint; buf: string; f32s: Float32Array; u8s: Uint8Array };
export function WorkResult(id: WorkerId, val: bigint): ActorMsg { return { tag: "WorkResult", id, val }; }
export function BinBatch(buf: string, f32s: Float32Array, u8s: Uint8Array): ActorMsg { return { tag: "BinBatch", buf, f32s, u8s }; }
export function EchoReply(nbytes: bigint, b0: bigint, buf: string, f32s: Float32Array, u8s: Uint8Array): ActorMsg { return { tag: "EchoReply", nbytes, b0, buf, f32s, u8s }; }

/** Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN. */
export type ParentMsg = ActorMsg | string;

/** Handle to the demo parent actor, which accepts ParentMsg. */
export type ParentPid = Pid<ParentMsg>;

/** Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol. */
export type WorkerPid = Pid<ActorMsg>;

/** Ordered list of spawned worker actor PIDs. */
export type WorkerPids = readonly WorkerPid[];

/**
 * Pure 0-tag compute helpers
 * Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
 */
// local
function fib(n: bigint, a: bigint, b: bigint): bigint {
  if ((n <= 0n)) {
    return a;
  } else {
    return fib((n - 1n), b, (a + b));
  }
}

/** Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload. */
// local
function dblStr(s: string, k: bigint): string {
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
/** @caps !actors */
function spawnFibFuture(n: bigint): Promise<bigint> {
  return future(fib(n, 0n, 1n));
}

/** Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent. */
// local
/** @caps !actors */
function awaitOptFuture(f: Promise<bigint> | null): bigint {
  if (al_truthy(futurep(f))) {
    return force(f);
  } else {
    return 0n;
  }
}

/** Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent. */
// local
/** @caps !actors */
function worker(parent: ParentPid, id: WorkerId, n: bigint): string {
  send(parent, WorkResult(id, fib(n, 0n, 1n)));
  return sym("sent");
}

/** Spawns one Fibonacci worker actor per worker id and returns their collected pids. */
// local
/** @caps !actors */
function spawnFibWorkers(parent: ParentPid, ids: readonly WorkerId[], n: bigint, acc: WorkerPids): WorkerPids {
  if ((ids === null)) {
    return reverse(acc);
  } else {
    return spawnFibWorkers(parent, tail(ids), n, cons(spawn(worker, [parent, head(ids), n]), acc));
  }
}

/** Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout. */
// local
/** @caps !actors */
function collectResults(k: bigint, acc: bigint): bigint {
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
/** @caps !actors */
function echoBin(parent: ParentPid): string {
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
/** @caps !actors */
function recvEcho(): EchoTuple {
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
/** @caps !actors */
export function demo(): ActorDemoResult {
  const me: ParentPid = self();
  const futFib: Promise<bigint> = spawnFibFuture(30n);
  const _workers = spawnFibWorkers(me, [1n, 2n, 3n, 4n], 30n, null);
  const total = collectResults(4n, 0n);
  const futVal = awaitOptFuture(futFib);
  const combine = ((a: bigint, b: bigint): bigint => {
    return (a + b);
  });
  const grandTotal = combine(total, futVal);
  const big = dblStr("ALIEN001", 17n);
  const _p = send(me, big);
  const sb = recv();
  const fv = new Float32Array([f64(1n), f64(2n), f64(3n), f64(4n)]);
  const uv = Uint8Array.from([65n, 76n, 73n, 69n, 78n], Number);
  const w1: WorkerPid = spawn(echoBin, [me]);
  const w2: WorkerPid = spawn(echoBin, [me]);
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

