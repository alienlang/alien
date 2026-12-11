// [Alien pure view (ts) | 40 fns, 3 structs | 26 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as ref from "./acr_ref";

export namespace acr_ets {
  // export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

  /** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p). */
  // local
  /** @caps !actors */
  function __acr_rt_pid_alive<M>(p: Pid<M>): boolean {
    const _s = self();
    if (al_eq(p, _s)) {
      return true;
    } else {
      return pidp(p);
    }
  }

  /** Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime). */
  // local
  /** @caps (!io !actors) */
  function etsFreshRef(): bigint {
    const r = ref.acrMakeRef();
    if ((r === null)) {
      return sysTimeNs();
    } else {
      return r;
    }
  }

  /** Reply messages sent from a shard actor back to the calling actor. */
  export type EtsShardReply = { tag: "EtsReplyOk"; ref: bigint } | { tag: "EtsReplyVal"; ref: bigint; val: string | null } | { tag: "EtsReplyBool"; ref: bigint; flag: boolean } | { tag: "EtsReplyInt"; ref: bigint; num: bigint } | { tag: "EtsReplyKeys"; ref: bigint; ks: readonly string[] } | { tag: "EtsReplyMany"; ref: bigint; entries: readonly [string, string][] } | { tag: "EtsReplyErr"; ref: bigint; reason: string };
  export function EtsReplyOk(ref: bigint): EtsShardReply { return { tag: "EtsReplyOk", ref }; }
  export function EtsReplyVal(ref: bigint, val: string | null): EtsShardReply { return { tag: "EtsReplyVal", ref, val }; }
  export function EtsReplyBool(ref: bigint, flag: boolean): EtsShardReply { return { tag: "EtsReplyBool", ref, flag }; }
  export function EtsReplyInt(ref: bigint, num: bigint): EtsShardReply { return { tag: "EtsReplyInt", ref, num }; }
  export function EtsReplyKeys(ref: bigint, ks: readonly string[]): EtsShardReply { return { tag: "EtsReplyKeys", ref, ks }; }
  export function EtsReplyMany(ref: bigint, entries: readonly [string, string][]): EtsShardReply { return { tag: "EtsReplyMany", ref, entries }; }
  export function EtsReplyErr(ref: bigint, reason: string): EtsShardReply { return { tag: "EtsReplyErr", ref, reason }; }

  /** Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none). */
  export type EtsShardCmd = { tag: "EtsCmdPut"; key: string; val: string; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdGet"; key: string; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdHas"; key: string; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdDel"; key: string; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdUpdateCounter"; key: string; delta: bigint; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdSize"; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdKeys"; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdGetMany"; keys: readonly string[]; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdPutMany"; entries: readonly [string, string][]; replyTo: Pid<EtsShardReply>; ref: bigint; deadline: bigint } | { tag: "EtsCmdStop" };
  export function EtsCmdPut(key: string, val: string, replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdPut", key, val, replyTo, ref, deadline }; }
  export function EtsCmdGet(key: string, replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdGet", key, replyTo, ref, deadline }; }
  export function EtsCmdHas(key: string, replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdHas", key, replyTo, ref, deadline }; }
  export function EtsCmdDel(key: string, replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdDel", key, replyTo, ref, deadline }; }
  export function EtsCmdUpdateCounter(key: string, delta: bigint, replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdUpdateCounter", key, delta, replyTo, ref, deadline }; }
  export function EtsCmdSize(replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdSize", replyTo, ref, deadline }; }
  export function EtsCmdKeys(replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdKeys", replyTo, ref, deadline }; }
  export function EtsCmdGetMany(keys: readonly string[], replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdGetMany", keys, replyTo, ref, deadline }; }
  export function EtsCmdPutMany(entries: readonly [string, string][], replyTo: Pid<EtsShardReply>, ref: bigint, deadline: bigint): EtsShardCmd { return { tag: "EtsCmdPutMany", entries, replyTo, ref, deadline }; }
  export function EtsCmdStop(): EtsShardCmd { return { tag: "EtsCmdStop" }; }

  /** Sharded ETS table handle holding the list of typed shard actor pids. */
  export interface EtsTable {
    readonly shards: readonly Pid<EtsShardCmd>[];
    readonly nShards: bigint;
  }

  /** Accumulate a DJB2-style hash one byte at a time for string keys. */
  // local
  function hashBytesLoop(s: string, i: bigint, n: bigint, h: bigint): bigint {
    if ((i >= n)) {
      return h;
    } else {
      return hashBytesLoop(s, al_wrap((i + 1n)), n, (al_wrap((al_wrap((al_wrap((h << 5n)) + h)) + al_at(s, i))) & 2147483647n));
    }
  }

  /** Deterministic non-negative shard index for a string key. */
  // local
  function etsHashKey(key: string, nShards: bigint): bigint {
    return al_mod(hashBytesLoop(key, 0n, al_len(key), 5381n), nShards);
  }

  /** Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap. */
  // local
  function etsFxMax(): bigint {
    return 1152921504606846975n;
  }

  /** Smallest 61-bit fixnum. */
  // local
  function etsFxMin(): bigint {
    return -1152921504606846976n;
  }

  /**
   * Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
   * nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
   */
  // local
  function etsParseDigits(s: string, i: bigint, n: bigint, acc: bigint): bigint | null {
    if ((i >= n)) {
      return acc;
    } else {
      const b = al_at(s, i);
      if (((b < 48n) || (b > 57n))) {
        return null;
      } else {
        const d = al_wrap((b - 48n));
        if ((acc > al_wrap(al_div(al_wrap((etsFxMax() - d)), 10n)))) {
          return null;
        } else {
          return etsParseDigits(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
        }
      }
    }
  }

  /**
   * Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
   * The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
   */
  // local
  function etsParseFixnum(s: string): bigint | null {
    const n = al_len(s);
    const neg = (al_bool((n > 0n)) && al_bool((al_at(s, 0n) === 45n)));
    const start = (al_truthy(neg) ? 1n : 0n);
    if ((start >= n)) {
      return null;
    } else if (al_equal(s, "-1152921504606846976")) {
      return etsFxMin();
    } else {
      const mag = etsParseDigits(s, start, n, 0n);
      if ((mag === null)) {
        return null;
      } else if (al_truthy(neg)) {
        return al_wrap((0n - mag));
      } else {
        return mag;
      }
    }
  }

  /**
   * Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
   * the range check runs before the addition so fixnum arithmetic never wraps.
   */
  // local
  function etsCounterAdd(curText: string | null, delta: bigint): bigint | string {
    const cur = ((curText === null) ? 0n : etsParseFixnum(curText));
    if ((cur === null)) {
      return sym("badarg");
    } else if (((delta > 0n) && (cur > al_wrap((etsFxMax() - delta))))) {
      return sym("overflow");
    } else if (((delta < 0n) && (cur < al_wrap((etsFxMin() - delta))))) {
      return sym("overflow");
    } else {
      return al_wrap((cur + delta));
    }
  }

  /** True when a request deadline has passed, so the shard drops it without applying it. */
  // local
  /** @caps !io */
  function etsExpiredP(deadline: bigint): boolean {
    return (al_bool((deadline > 0n)) && al_bool((sysTimeNs() > deadline)));
  }

  /** Collect only present keys without a separate membership probe. */
  // local
  function etsReadEntries(data: ReadonlyMap<string, string>, keys: readonly string[], acc: readonly [string, string][]): readonly [string, string][] {
    if ((keys === null)) {
      return acc;
    } else {
      const key = head(keys);
      const value = al_map_get_or(data, key, null);
      return etsReadEntries(data, tail(keys), ((value === null) ? acc : cons(cons(key, value), acc)));
    }
  }

  /** Apply writes in list order so later duplicate keys win. */
  // local
  function etsWriteEntries(data: ReadonlyMap<string, string>, entries: readonly [string, string][]): ReadonlyMap<string, string> {
    if ((entries === null)) {
      return data;
    } else {
      const entry = head(entries);
      return etsWriteEntries(mapPut(data, entry[0], entry[1]), tail(entries));
    }
  }

  /** Shard actor recv-match TCO loop managing one partition of the key-value table. */
  // local
  /** @caps (!io !actors) */
  function etsShardLoop(data: ReadonlyMap<string, string>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdPut")) {
      const key = __xar_msg.key;
      const val = __xar_msg.val;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        return etsShardLoop(data);
      } else {
        send(from, EtsReplyOk(ref_2));
        return etsShardLoop(mapPut(data, key, val));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdGet")) {
      const key = __xar_msg.key;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        null;
      } else {
        send(from, EtsReplyVal(ref_2, al_map_get_or(data, key, null)));
      }
      return etsShardLoop(data);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdHas")) {
      const key = __xar_msg.key;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        null;
      } else {
        send(from, EtsReplyBool(ref_2, al_bool(data.has(key))));
      }
      return etsShardLoop(data);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdDel")) {
      const key = __xar_msg.key;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        return etsShardLoop(data);
      } else {
        const data1 = (data.has(key) ? mapDel(data, key) : data);
        send(from, EtsReplyOk(ref_2));
        return etsShardLoop(data1);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdUpdateCounter")) {
      const key = __xar_msg.key;
      const delta = __xar_msg.delta;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        return etsShardLoop(data);
      } else {
        const res = etsCounterAdd(al_map_get_or(data, key, null), delta);
        if (symbolp(res)) {
          send(from, EtsReplyErr(ref_2, res));
          return etsShardLoop(data);
        } else {
          const newVal: bigint = res;
          send(from, EtsReplyInt(ref_2, newVal));
          return etsShardLoop(mapPut(data, key, al_str(newVal)));
        }
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdSize")) {
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        null;
      } else {
        send(from, EtsReplyInt(ref_2, al_len(data)));
      }
      return etsShardLoop(data);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdKeys")) {
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        null;
      } else {
        send(from, EtsReplyKeys(ref_2, mapKeys(data)));
      }
      return etsShardLoop(data);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdGetMany")) {
      const keys = __xar_msg.keys;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        null;
      } else {
        send(from, EtsReplyMany(ref_2, etsReadEntries(data, keys, null)));
      }
      return etsShardLoop(data);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdPutMany")) {
      const entries = __xar_msg.entries;
      const from = __xar_msg.replyTo;
      const ref_2 = __xar_msg.ref;
      const dl = __xar_msg.deadline;
      if (al_truthy(etsExpiredP(dl))) {
        return etsShardLoop(data);
      } else {
        const data1 = etsWriteEntries(data, entries);
        send(from, EtsReplyOk(ref_2));
        return etsShardLoop(data1);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "EtsCmdStop")) {
      return sym("stopped");
    }
    return etsShardLoop(data);
  }

  /** Spawn n shard actors and collect their typed pids. */
  // local
  /** @caps (!io !actors) */
  function etsSpawnShards(n: bigint, acc: readonly Pid<EtsShardCmd>[]): readonly Pid<EtsShardCmd>[] {
    if ((n <= 0n)) {
      return acc;
    } else {
      const p: Pid<EtsShardCmd> = spawn(
        (() => {
          return etsShardLoop(new Map());
        }),
        null
      );
      return etsSpawnShards(al_wrap((n - 1n)), cons(p, acc));
    }
  }

  /** Create a new sharded ETS table with at least 1 actor shard. */
  /** @caps (!io !actors) */
  export function etsNew(nShards: bigint): EtsTable {
    const n = ((nShards < 1n) ? 1n : nShards);
    const pids = etsSpawnShards(n, null);
    return makeEtstable(pids, n);
  }

  /** Route a key to its shard actor pid. */
  // local
  function etsShardFor(tbl: EtsTable, key: string): Pid<EtsShardCmd> {
    return nth(etsHashKey(key, etstableNShards(tbl)), etstableShards(tbl));
  }

  /** Milliseconds a request may wait in a shard queue before it is dropped unapplied. */
  // local
  function etsTimeoutMs(): bigint {
    return 10000n;
  }

  /** Absolute deadline for a new request. */
  // local
  /** @caps !io */
  function etsDeadline(): bigint {
    return al_wrap((sysTimeNs() + al_wrap((etsTimeoutMs() * 1000000n))));
  }

  /** Caller wait: the request deadline plus a grace period for a reply sent just before it. */
  // local
  function etsWaitMs(): bigint {
    return al_wrap((etsTimeoutMs() + 2000n));
  }

  /** Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current. */
  // local
  /** @caps !actors */
  function etsFlushStale(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyOk")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyVal")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyBool")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyInt")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyKeys")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyMany")) {
        return etsFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyErr")) {
        return etsFlushStale();
      }
      return null;
    }
  }

  /** Emit a scalar shard call with a fresh ref and dead-shard fast-fail, matching only its reply and optional error. */
  // macro
  export function etsKeyRpc(tbl: unknown, key: unknown, command: unknown, args: unknown, reply: unknown, field: unknown, errorReply: unknown): unknown {
    const guard = [sym("fx="), sym("r2#"), sym("ref#")];
    const pat = (al_truthy(field) ? [reply, sym("r2#"), field] : [reply, sym("r2#")]);
    const ok = [pat, sym(":when"), guard, (al_truthy(field) ? field : true)];
    const timeout = [[sym(":after"), [sym("ets-wait-ms")]], null];
    const clauses = (
      al_truthy(errorReply)
        ? [ok, [[errorReply, sym("r2#"), sym("_")], sym(":when"), guard, null], timeout]
        : [ok, timeout]
    );
    return [
      sym("let"),
      [[sym("sh#"), [sym("ets-shard-for"), tbl, key]]],
      [
        sym("if"),
        [sym("not"), [sym("__acr_rt_pid_alive"), sym("sh#")]],
        null,
        [
          sym("progn"),
          [sym("ets-flush-stale")],
          [
            sym("let*"),
            [
              [[sym("me#"), [sym("pid"), sym("etsshardreply")]], [sym("self")]],
              [sym("ref#"), [sym("ets-fresh-ref")]]
            ],
            [
              sym("send"),
              sym("sh#"),
              cons(command, cons(key, append(args, [sym("me#"), sym("ref#"), [sym("ets-deadline")]])))
            ],
            cons(sym("recv-match"), clauses)
          ]
        ]
      ]
    ];
  }

  /** Insert or update a key-value pair in the sharded ETS table. */
  /** @caps (!io !actors) */
  export function etsPut(tbl: EtsTable, key: string, val: string): boolean {
    return etsKeyRpc(tbl, key, etscmdput, val(), etsreplyok, null, null);
  }

  /** Retrieve the value for a key, or nil if absent. */
  /** @caps (!io !actors) */
  export function etsGet(tbl: EtsTable, key: string): string | null {
    return etsKeyRpc(tbl, key, etscmdget, null, etsreplyval, val, null);
  }

  /** Check whether a key exists in the sharded ETS table. */
  /** @caps (!io !actors) */
  export function etsHas(tbl: EtsTable, key: string): boolean {
    return etsKeyRpc(tbl, key, etscmdhas, null, etsreplybool, flag, null);
  }

  /** Delete a key from the sharded ETS table. */
  /** @caps (!io !actors) */
  export function etsDel(tbl: EtsTable, key: string): boolean {
    return etsKeyRpc(tbl, key, etscmddel, null, etsreplyok, null, null);
  }

  /** Atomically add delta to a decimal counter key, returning nil on invalid input, overflow or timeout. */
  /** @caps (!io !actors) */
  export function etsUpdateCounter(tbl: EtsTable, key: string, delta: bigint): bigint | null {
    return etsKeyRpc(tbl, key, etscmdupdatecounter, delta(), etsreplyint, val, etsreplyerr);
  }

  /** Group keys by shard; a read does not need to preserve input order. */
  // local
  function etsGroupKeys(keys: readonly string[], n: bigint, groups: ReadonlyMap<bigint, readonly string[]>): ReadonlyMap<bigint, readonly string[]> {
    if ((keys === null)) {
      return groups;
    } else {
      const key = head(keys);
      const idx = etsHashKey(key, n);
      return etsGroupKeys(tail(keys), n, mapPut(groups, idx, cons(key, al_map_get_or(groups, idx, null))));
    }
  }

  /** Accumulate writes in reverse input order. Reverse each group before sending. */
  // local
  function etsGroupEntries(entries: readonly [string, string][], n: bigint, groups: ReadonlyMap<bigint, readonly [string, string][]>): ReadonlyMap<bigint, readonly [string, string][]> {
    if ((entries === null)) {
      return groups;
    } else {
      const entry = head(entries);
      const idx = etsHashKey(entry[0], n);
      return etsGroupEntries(tail(entries), n, mapPut(groups, idx, cons(entry, al_map_get_or(groups, idx, null))));
    }
  }

  /** Bound each wait against the same batch deadline with the scalar reply grace period. */
  // local
  /** @caps !io */
  function etsBatchWait(deadline: bigint): bigint {
    const left = al_wrap((al_wrap((deadline + 2000000000n)) - sysTimeNs()));
    if ((left <= 0n)) {
      return 0n;
    } else {
      return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
    }
  }

  /** Send one read batch per populated live shard; returns nil immediately if any target shard is dead. */
  // local
  /** @caps !actors */
  function etsSendReads(shards: readonly Pid<EtsShardCmd>[], idx: bigint, groups: ReadonlyMap<bigint, readonly string[]>, me: Pid<EtsShardReply>, ref: bigint, deadline: bigint): boolean {
    if ((shards === null)) {
      return true;
    } else {
      const keys = al_map_get_or(groups, idx, null);
      if ((keys === null)) {
        return etsSendReads(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
      } else if ((!al_truthy(__acr_rt_pid_alive(head(shards))))) {
        return null;
      } else {
        send(head(shards), EtsCmdGetMany(keys, me, ref, deadline));
        return etsSendReads(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
      }
    }
  }

  /** Send each populated live shard one ordered write batch; returns nil immediately if any target shard is dead. */
  // local
  /** @caps !actors */
  function etsSendWrites(shards: readonly Pid<EtsShardCmd>[], idx: bigint, groups: ReadonlyMap<bigint, readonly [string, string][]>, me: Pid<EtsShardReply>, ref: bigint, deadline: bigint): boolean {
    if ((shards === null)) {
      return true;
    } else {
      const entries = al_map_get_or(groups, idx, null);
      if ((entries === null)) {
        return etsSendWrites(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
      } else if ((!al_truthy(__acr_rt_pid_alive(head(shards))))) {
        return null;
      } else {
        send(head(shards), EtsCmdPutMany(reverse(entries), me, ref, deadline));
        return etsSendWrites(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
      }
    }
  }

  /** Merge shard replies as they arrive, discarding partial read results on timeout. */
  // local
  /** @caps (!io !actors) */
  function etsAwaitReads(n: bigint, ref: bigint, deadline: bigint, acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> | null {
    if ((n === 0n)) {
      return acc;
    } else {
      const __xar_msg = recvTimeout(etsBatchWait(deadline)); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyMany")) {
          const r2 = __xar_m.ref;
          const entries = __xar_m.entries;
          if ((r2 === ref)) {
            return etsAwaitReads(al_wrap((n - 1n)), ref, deadline, etsWriteEntries(acc, entries));
          }
        }
        return null;
      }
    }
  }

  /** Acknowledge success only after every destination shard completes its batch. */
  // local
  /** @caps (!io !actors) */
  function etsAwaitWrites(n: bigint, ref: bigint, deadline: bigint): boolean {
    if ((n === 0n)) {
      return true;
    } else {
      const __xar_msg = recvTimeout(etsBatchWait(deadline)); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyOk")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return etsAwaitWrites(al_wrap((n - 1n)), ref, deadline);
          }
        }
        return null;
      }
    }
  }

  /** Read one snapshot per occupied shard, omitting missing keys. Return nil on dead shard or timeout. */
  /** @caps (!io !actors) */
  export function etsGetMany(tbl: EtsTable, keys: readonly string[]): ReadonlyMap<string, string> | null {
    if ((keys === null)) {
      return new Map();
    } else {
      const groups = etsGroupKeys(keys, etstableNShards(tbl), new Map());
      const _flushed = etsFlushStale();
      const ref_2 = etsFreshRef();
      const deadline = etsDeadline();
      if (al_truthy(etsSendReads(etstableShards(tbl), 0n, groups, self(), ref_2, deadline))) {
        return etsAwaitReads(al_len(groups), ref_2, deadline, new Map());
      } else {
        return null;
      }
    }
  }

  /** Write independently across shards; last duplicate wins. Failure may leave partial writes. */
  /** @caps (!io !actors) */
  export function etsPutMany(tbl: EtsTable, entries: readonly [string, string][]): boolean {
    if ((entries === null)) {
      return true;
    } else {
      const groups = etsGroupEntries(entries, etstableNShards(tbl), new Map());
      const _flushed = etsFlushStale();
      const ref_2 = etsFreshRef();
      const deadline = etsDeadline();
      if (al_truthy(etsSendWrites(etstableShards(tbl), 0n, groups, self(), ref_2, deadline))) {
        return etsAwaitWrites(al_len(groups), ref_2, deadline);
      } else {
        return null;
      }
    }
  }

  /** Accumulate shard sizes by querying each live shard sequentially (skipping dead shards without hanging). */
  // local
  /** @caps (!io !actors) */
  function etsSizeLoop(tbl: EtsTable, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else {
      const shard = nth(i, etstableShards(tbl));
      if ((!al_truthy(__acr_rt_pid_alive(shard)))) {
        return etsSizeLoop(tbl, al_wrap((i + 1n)), n, acc);
      } else {
        const me: Pid<EtsShardReply> = self();
        const ref_2 = etsFreshRef();
        const _s = send(shard, EtsCmdSize(me, ref_2, etsDeadline()));
        const sz = (() => {
          const __xar_msg = recvTimeout(etsWaitMs()); // recv-match
          if (__xar_msg === null) {
            return 0n;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyInt")) {
              const r2 = __xar_m.ref;
              const val = __xar_m.num;
              if ((r2 === ref_2)) {
                return val;
              }
            }
            return null;
          }
        })();
        return etsSizeLoop(tbl, al_wrap((i + 1n)), n, al_wrap((acc + sz)));
      }
    }
  }

  /** Return the total number of entries across all shards (not an atomic cross-shard snapshot). */
  /** @caps (!io !actors) */
  export function etsSize(tbl: EtsTable): bigint {
    etsFlushStale();
    return etsSizeLoop(tbl, 0n, etstableNShards(tbl), 0n);
  }

  /** Accumulate keys from each live shard sequentially (skipping dead shards without hanging). */
  // local
  /** @caps (!io !actors) */
  function etsKeysLoop(tbl: EtsTable, i: bigint, n: bigint, acc: readonly string[]): readonly string[] {
    if ((i >= n)) {
      return acc;
    } else {
      const shard = nth(i, etstableShards(tbl));
      if ((!al_truthy(__acr_rt_pid_alive(shard)))) {
        return etsKeysLoop(tbl, al_wrap((i + 1n)), n, acc);
      } else {
        const me: Pid<EtsShardReply> = self();
        const ref_2 = etsFreshRef();
        const _s = send(shard, EtsCmdKeys(me, ref_2, etsDeadline()));
        const ks = (() => {
          const __xar_msg = recvTimeout(etsWaitMs()); // recv-match
          if (__xar_msg === null) {
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "EtsReplyKeys")) {
              const r2 = __xar_m.ref;
              const val = __xar_m.ks;
              if ((r2 === ref_2)) {
                return val;
              }
            }
            return null;
          }
        })();
        return etsKeysLoop(tbl, al_wrap((i + 1n)), n, append(acc, ks));
      }
    }
  }

  /** Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot). */
  /** @caps (!io !actors) */
  export function etsKeys(tbl: EtsTable): readonly string[] {
    etsFlushStale();
    return etsKeysLoop(tbl, 0n, etstableNShards(tbl), null);
  }

  /** Send stop signal to each shard actor in the list. */
  // local
  /** @caps !actors */
  function etsDeleteShards(shards: readonly Pid<EtsShardCmd>[]): boolean {
    if ((shards === null)) {
      return true;
    } else {
      send(head(shards), EtsCmdStop());
      return etsDeleteShards(tail(shards));
    }
  }

  /** Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier). */
  /** @caps !actors */
  export function etsDeleteTable(tbl: EtsTable): boolean {
    return etsDeleteShards(etstableShards(tbl));
  }

}

