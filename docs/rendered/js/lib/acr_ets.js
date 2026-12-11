// [Alien pure view (js) | 40 fns, 3 structs | 26 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_ets

// export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

// import acr_ref as ref

/** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p). */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_ets____acr_rt_pid_alive(p) {
  const _s = self();
  if (al_eq(p, _s)) {
    return true;
  } else {
    return pidp(p);
  }
}

/** Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime). */
// local
/** @caps (!io !actors) @returns {bigint} */
function acr_ets__etsFreshRef() {
  const r = ref.acrMakeRef();
  if ((r === null)) {
    return sysTimeNs();
  } else {
    return r;
  }
}

/** Reply messages sent from a shard actor back to the calling actor. */
/** @typedef {{ tag: "AcrEts__EtsReplyOk", ref: bigint } | { tag: "AcrEts__EtsReplyVal", ref: bigint, val: (string | null) } | { tag: "AcrEts__EtsReplyBool", ref: bigint, flag: boolean } | { tag: "AcrEts__EtsReplyInt", ref: bigint, num: bigint } | { tag: "AcrEts__EtsReplyKeys", ref: bigint, ks: readonly string[] } | { tag: "AcrEts__EtsReplyMany", ref: bigint, entries: readonly [string, string][] } | { tag: "AcrEts__EtsReplyErr", ref: bigint, reason: string }} AcrEts__EtsShardReply */
/** @param {bigint} ref @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyOk(ref) { return { tag: "AcrEts__EtsReplyOk", ref }; }
/** @param {bigint} ref @param {(string | null)} val @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyVal(ref, val) { return { tag: "AcrEts__EtsReplyVal", ref, val }; }
/** @param {bigint} ref @param {boolean} flag @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyBool(ref, flag) { return { tag: "AcrEts__EtsReplyBool", ref, flag }; }
/** @param {bigint} ref @param {bigint} num @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyInt(ref, num) { return { tag: "AcrEts__EtsReplyInt", ref, num }; }
/** @param {bigint} ref @param {readonly string[]} ks @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyKeys(ref, ks) { return { tag: "AcrEts__EtsReplyKeys", ref, ks }; }
/** @param {bigint} ref @param {readonly [string, string][]} entries @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyMany(ref, entries) { return { tag: "AcrEts__EtsReplyMany", ref, entries }; }
/** @param {bigint} ref @param {string} reason @returns {AcrEts__EtsShardReply} */
function AcrEts__EtsReplyErr(ref, reason) { return { tag: "AcrEts__EtsReplyErr", ref, reason }; }

/** Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none). */
/** @typedef {{ tag: "AcrEts__EtsCmdPut", key: string, val: string, replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdGet", key: string, replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdHas", key: string, replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdDel", key: string, replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdUpdateCounter", key: string, delta: bigint, replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdSize", replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdKeys", replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdGetMany", keys: readonly string[], replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdPutMany", entries: readonly [string, string][], replyTo: Pid<AcrEts__EtsShardReply>, ref: bigint, deadline: bigint } | { tag: "AcrEts__EtsCmdStop" }} AcrEts__EtsShardCmd */
/** @param {string} key @param {string} val @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdPut(key, val, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdPut", key, val, replyTo, ref, deadline }; }
/** @param {string} key @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdGet(key, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdGet", key, replyTo, ref, deadline }; }
/** @param {string} key @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdHas(key, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdHas", key, replyTo, ref, deadline }; }
/** @param {string} key @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdDel(key, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdDel", key, replyTo, ref, deadline }; }
/** @param {string} key @param {bigint} delta @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdUpdateCounter(key, delta, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdUpdateCounter", key, delta, replyTo, ref, deadline }; }
/** @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdSize(replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdSize", replyTo, ref, deadline }; }
/** @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdKeys(replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdKeys", replyTo, ref, deadline }; }
/** @param {readonly string[]} keys @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdGetMany(keys, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdGetMany", keys, replyTo, ref, deadline }; }
/** @param {readonly [string, string][]} entries @param {Pid<AcrEts__EtsShardReply>} replyTo @param {bigint} ref @param {bigint} deadline @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdPutMany(entries, replyTo, ref, deadline) { return { tag: "AcrEts__EtsCmdPutMany", entries, replyTo, ref, deadline }; }
/** @returns {AcrEts__EtsShardCmd} */
function AcrEts__EtsCmdStop() { return { tag: "AcrEts__EtsCmdStop" }; }

/** Sharded ETS table handle holding the list of typed shard actor pids. */
class AcrEts__EtsTable {
  constructor(shards, nShards) {
    this.shards = shards;
    this.nShards = nShards;
    Object.freeze(this);
  }
}

/** Accumulate a DJB2-style hash one byte at a time for string keys. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} h @returns {bigint} */
function acr_ets__hashBytesLoop(s, i, n, h) {
  if ((i >= n)) {
    return h;
  } else {
    return acr_ets__hashBytesLoop(s, al_wrap((i + 1n)), n, (al_wrap((al_wrap((al_wrap((h << 5n)) + h)) + al_at(s, i))) & 2147483647n));
  }
}

/** Deterministic non-negative shard index for a string key. */
// local
/** @param {string} key @param {bigint} nShards @returns {bigint} */
function acr_ets__etsHashKey(key, nShards) {
  return al_mod(acr_ets__hashBytesLoop(key, 0n, al_len(key), 5381n), nShards);
}

/** Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap. */
// local
/** @returns {bigint} */
function acr_ets__etsFxMax() {
  return 1152921504606846975n;
}

/** Smallest 61-bit fixnum. */
// local
/** @returns {bigint} */
function acr_ets__etsFxMin() {
  return -1152921504606846976n;
}

/**
 * Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
 * nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {(bigint | null)} */
function acr_ets__etsParseDigits(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const b = al_at(s, i);
    if (((b < 48n) || (b > 57n))) {
      return null;
    } else {
      const d = al_wrap((b - 48n));
      if ((acc > al_wrap(al_div(al_wrap((acr_ets__etsFxMax() - d)), 10n)))) {
        return null;
      } else {
        return acr_ets__etsParseDigits(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
      }
    }
  }
}

/**
 * Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
 * The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
 */
// local
/** @param {string} s @returns {(bigint | null)} */
function acr_ets__etsParseFixnum(s) {
  const n = al_len(s);
  const neg = (al_bool((n > 0n)) && al_bool((al_at(s, 0n) === 45n)));
  const start = (al_truthy(neg) ? 1n : 0n);
  if ((start >= n)) {
    return null;
  } else if (al_equal(s, "-1152921504606846976")) {
    return acr_ets__etsFxMin();
  } else {
    const mag = acr_ets__etsParseDigits(s, start, n, 0n);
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
/** @param {(string | null)} curText @param {bigint} delta @returns {(bigint | string)} */
function acr_ets__etsCounterAdd(curText, delta) {
  const cur = ((curText === null) ? 0n : acr_ets__etsParseFixnum(curText));
  if ((cur === null)) {
    return sym("badarg");
  } else if (((delta > 0n) && (cur > al_wrap((acr_ets__etsFxMax() - delta))))) {
    return sym("overflow");
  } else if (((delta < 0n) && (cur < al_wrap((acr_ets__etsFxMin() - delta))))) {
    return sym("overflow");
  } else {
    return al_wrap((cur + delta));
  }
}

/** True when a request deadline has passed, so the shard drops it without applying it. */
// local
/** @param {bigint} deadline @caps !io @returns {boolean} */
function acr_ets__etsExpiredP(deadline) {
  return (al_bool((deadline > 0n)) && al_bool((sysTimeNs() > deadline)));
}

/** Collect only present keys without a separate membership probe. */
// local
/** @param {ReadonlyMap<string, string>} data @param {readonly string[]} keys @param {readonly [string, string][]} acc @returns {readonly [string, string][]} */
function acr_ets__etsReadEntries(data, keys, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    const key = head(keys);
    const value = al_map_get_or(data, key, null);
    return acr_ets__etsReadEntries(data, tail(keys), ((value === null) ? acc : cons(cons(key, value), acc)));
  }
}

/** Apply writes in list order so later duplicate keys win. */
// local
/** @param {ReadonlyMap<string, string>} data @param {readonly [string, string][]} entries @returns {ReadonlyMap<string, string>} */
function acr_ets__etsWriteEntries(data, entries) {
  if ((entries === null)) {
    return data;
  } else {
    const entry = head(entries);
    return acr_ets__etsWriteEntries(mapPut(data, head(entry), tail(entry)), tail(entries));
  }
}

/** Shard actor recv-match TCO loop managing one partition of the key-value table. */
// local
/** @param {ReadonlyMap<string, string>} data @caps (!io !actors) @returns {string} */
function acr_ets__etsShardLoop(data) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdPut")) {
    const key = __xar_msg.key;
    const val = __xar_msg.val;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      return acr_ets__etsShardLoop(data);
    } else {
      send(from, AcrEts__EtsReplyOk(ref_2));
      return acr_ets__etsShardLoop(mapPut(data, key, val));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdGet")) {
    const key = __xar_msg.key;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      null;
    } else {
      send(from, AcrEts__EtsReplyVal(ref_2, al_map_get_or(data, key, null)));
    }
    return acr_ets__etsShardLoop(data);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdHas")) {
    const key = __xar_msg.key;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      null;
    } else {
      send(from, AcrEts__EtsReplyBool(ref_2, al_bool(data.has(key))));
    }
    return acr_ets__etsShardLoop(data);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdDel")) {
    const key = __xar_msg.key;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      return acr_ets__etsShardLoop(data);
    } else {
      const data1 = (data.has(key) ? mapDel(data, key) : data);
      send(from, AcrEts__EtsReplyOk(ref_2));
      return acr_ets__etsShardLoop(data1);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdUpdateCounter")) {
    const key = __xar_msg.key;
    const delta = __xar_msg.delta;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      return acr_ets__etsShardLoop(data);
    } else {
      const res = acr_ets__etsCounterAdd(al_map_get_or(data, key, null), delta);
      if (symbolp(res)) {
        send(from, AcrEts__EtsReplyErr(ref_2, res));
        return acr_ets__etsShardLoop(data);
      } else {
        const newVal = res;
        send(from, AcrEts__EtsReplyInt(ref_2, newVal));
        return acr_ets__etsShardLoop(mapPut(data, key, al_str(newVal)));
      }
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdSize")) {
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      null;
    } else {
      send(from, AcrEts__EtsReplyInt(ref_2, al_len(data)));
    }
    return acr_ets__etsShardLoop(data);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdKeys")) {
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      null;
    } else {
      send(from, AcrEts__EtsReplyKeys(ref_2, mapKeys(data)));
    }
    return acr_ets__etsShardLoop(data);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdGetMany")) {
    const keys = __xar_msg.keys;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      null;
    } else {
      send(from, AcrEts__EtsReplyMany(ref_2, acr_ets__etsReadEntries(data, keys, null)));
    }
    return acr_ets__etsShardLoop(data);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdPutMany")) {
    const entries = __xar_msg.entries;
    const from = __xar_msg.replyTo;
    const ref_2 = __xar_msg.ref;
    const dl = __xar_msg.deadline;
    if (al_truthy(acr_ets__etsExpiredP(dl))) {
      return acr_ets__etsShardLoop(data);
    } else {
      const data1 = acr_ets__etsWriteEntries(data, entries);
      send(from, AcrEts__EtsReplyOk(ref_2));
      return acr_ets__etsShardLoop(data1);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrEts__EtsCmdStop")) {
    return sym("stopped");
  }
  return acr_ets__etsShardLoop(data);
}

/** Spawn n shard actors and collect their typed pids. */
// local
/** @param {bigint} n @param {readonly Pid<AcrEts__EtsShardCmd>[]} acc @caps (!io !actors) @returns {readonly Pid<AcrEts__EtsShardCmd>[]} */
function acr_ets__etsSpawnShards(n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    const p = spawn(
      (() => {
        return acr_ets__etsShardLoop(new Map());
      }),
      null
    );
    return acr_ets__etsSpawnShards(al_wrap((n - 1n)), cons(p, acc));
  }
}

/** Create a new sharded ETS table with at least 1 actor shard. */
/** @param {bigint} nShards @caps (!io !actors) @returns {AcrEts__EtsTable} */
function acr_ets__etsNew(nShards) {
  const n = ((nShards < 1n) ? 1n : nShards);
  const pids = acr_ets__etsSpawnShards(n, null);
  return acr_ets__makeEtstable(pids, n);
}

/** Route a key to its shard actor pid. */
// local
/** @param {AcrEts__EtsTable} tbl @param {string} key @returns {Pid<AcrEts__EtsShardCmd>} */
function acr_ets__etsShardFor(tbl, key) {
  return nth(acr_ets__etsHashKey(key, acr_ets__etstableNShards(tbl)), acr_ets__etstableShards(tbl));
}

/** Milliseconds a request may wait in a shard queue before it is dropped unapplied. */
// local
/** @returns {bigint} */
function acr_ets__etsTimeoutMs() {
  return 10000n;
}

/** Absolute deadline for a new request. */
// local
/** @caps !io @returns {bigint} */
function acr_ets__etsDeadline() {
  return al_wrap((sysTimeNs() + al_wrap((acr_ets__etsTimeoutMs() * 1000000n))));
}

/** Caller wait: the request deadline plus a grace period for a reply sent just before it. */
// local
/** @returns {bigint} */
function acr_ets__etsWaitMs() {
  return al_wrap((acr_ets__etsTimeoutMs() + 2000n));
}

/** Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current. */
// local
/** @caps !actors @returns {boolean} */
function acr_ets__etsFlushStale() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyOk")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyVal")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyBool")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyInt")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyKeys")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyMany")) {
      return acr_ets__etsFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyErr")) {
      return acr_ets__etsFlushStale();
    }
    return null;
  }
}

/** Emit a scalar shard call with a fresh ref and dead-shard fast-fail, matching only its reply and optional error. */
// macro
function acr_ets__etsKeyRpc(tbl, key, command, args, reply, field, errorReply) {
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
/** @param {AcrEts__EtsTable} tbl @param {string} key @param {string} val @caps (!io !actors) @returns {boolean} */
function acr_ets__etsPut(tbl, key, val) {
  return acr_ets__etsKeyRpc(tbl, key, acr_ets__etscmdput, val(), acr_ets__etsreplyok, null, null);
}

/** Retrieve the value for a key, or nil if absent. */
/** @param {AcrEts__EtsTable} tbl @param {string} key @caps (!io !actors) @returns {(string | null)} */
function acr_ets__etsGet(tbl, key) {
  return acr_ets__etsKeyRpc(tbl, key, acr_ets__etscmdget, null, acr_ets__etsreplyval, val, null);
}

/** Check whether a key exists in the sharded ETS table. */
/** @param {AcrEts__EtsTable} tbl @param {string} key @caps (!io !actors) @returns {boolean} */
function acr_ets__etsHas(tbl, key) {
  return acr_ets__etsKeyRpc(tbl, key, acr_ets__etscmdhas, null, acr_ets__etsreplybool, flag, null);
}

/** Delete a key from the sharded ETS table. */
/** @param {AcrEts__EtsTable} tbl @param {string} key @caps (!io !actors) @returns {boolean} */
function acr_ets__etsDel(tbl, key) {
  return acr_ets__etsKeyRpc(tbl, key, acr_ets__etscmddel, null, acr_ets__etsreplyok, null, null);
}

/** Atomically add delta to a decimal counter key, returning nil on invalid input, overflow or timeout. */
/** @param {AcrEts__EtsTable} tbl @param {string} key @param {bigint} delta @caps (!io !actors) @returns {(bigint | null)} */
function acr_ets__etsUpdateCounter(tbl, key, delta) {
  return acr_ets__etsKeyRpc(tbl, key, acr_ets__etscmdupdatecounter, delta(), acr_ets__etsreplyint, val, acr_ets__etsreplyerr);
}

/** Group keys by shard; a read does not need to preserve input order. */
// local
/** @param {readonly string[]} keys @param {bigint} n @param {ReadonlyMap<bigint, readonly string[]>} groups @returns {ReadonlyMap<bigint, readonly string[]>} */
function acr_ets__etsGroupKeys(keys, n, groups) {
  if ((keys === null)) {
    return groups;
  } else {
    const key = head(keys);
    const idx = acr_ets__etsHashKey(key, n);
    return acr_ets__etsGroupKeys(tail(keys), n, mapPut(groups, idx, cons(key, al_map_get_or(groups, idx, null))));
  }
}

/** Accumulate writes in reverse input order. Reverse each group before sending. */
// local
/** @param {readonly [string, string][]} entries @param {bigint} n @param {ReadonlyMap<bigint, readonly [string, string][]>} groups @returns {ReadonlyMap<bigint, readonly [string, string][]>} */
function acr_ets__etsGroupEntries(entries, n, groups) {
  if ((entries === null)) {
    return groups;
  } else {
    const entry = head(entries);
    const idx = acr_ets__etsHashKey(head(entry), n);
    return acr_ets__etsGroupEntries(tail(entries), n, mapPut(groups, idx, cons(entry, al_map_get_or(groups, idx, null))));
  }
}

/** Bound each wait against the same batch deadline with the scalar reply grace period. */
// local
/** @param {bigint} deadline @caps !io @returns {bigint} */
function acr_ets__etsBatchWait(deadline) {
  const left = al_wrap((al_wrap((deadline + 2000000000n)) - sysTimeNs()));
  if ((left <= 0n)) {
    return 0n;
  } else {
    return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
  }
}

/** Send one read batch per populated live shard; returns nil immediately if any target shard is dead. */
// local
/** @param {readonly Pid<AcrEts__EtsShardCmd>[]} shards @param {bigint} idx @param {ReadonlyMap<bigint, readonly string[]>} groups @param {Pid<AcrEts__EtsShardReply>} me @param {bigint} ref @param {bigint} deadline @caps !actors @returns {boolean} */
function acr_ets__etsSendReads(shards, idx, groups, me, ref, deadline) {
  if ((shards === null)) {
    return true;
  } else {
    const keys = al_map_get_or(groups, idx, null);
    if ((keys === null)) {
      return acr_ets__etsSendReads(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
    } else if ((!al_truthy(acr_ets____acr_rt_pid_alive(head(shards))))) {
      return null;
    } else {
      send(head(shards), AcrEts__EtsCmdGetMany(keys, me, ref, deadline));
      return acr_ets__etsSendReads(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
    }
  }
}

/** Send each populated live shard one ordered write batch; returns nil immediately if any target shard is dead. */
// local
/** @param {readonly Pid<AcrEts__EtsShardCmd>[]} shards @param {bigint} idx @param {ReadonlyMap<bigint, readonly [string, string][]>} groups @param {Pid<AcrEts__EtsShardReply>} me @param {bigint} ref @param {bigint} deadline @caps !actors @returns {boolean} */
function acr_ets__etsSendWrites(shards, idx, groups, me, ref, deadline) {
  if ((shards === null)) {
    return true;
  } else {
    const entries = al_map_get_or(groups, idx, null);
    if ((entries === null)) {
      return acr_ets__etsSendWrites(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
    } else if ((!al_truthy(acr_ets____acr_rt_pid_alive(head(shards))))) {
      return null;
    } else {
      send(head(shards), AcrEts__EtsCmdPutMany(reverse(entries), me, ref, deadline));
      return acr_ets__etsSendWrites(tail(shards), al_wrap((idx + 1n)), groups, me, ref, deadline);
    }
  }
}

/** Merge shard replies as they arrive, discarding partial read results on timeout. */
// local
/** @param {bigint} n @param {bigint} ref @param {bigint} deadline @param {ReadonlyMap<string, string>} acc @caps (!io !actors) @returns {(ReadonlyMap<string, string> | null)} */
function acr_ets__etsAwaitReads(n, ref, deadline, acc) {
  if ((n === 0n)) {
    return acc;
  } else {
    const __xar_msg = recvTimeout(acr_ets__etsBatchWait(deadline)); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyMany")) {
        const r2 = __xar_m.ref;
        const entries = __xar_m.entries;
        if ((r2 === ref)) {
          return acr_ets__etsAwaitReads(al_wrap((n - 1n)), ref, deadline, acr_ets__etsWriteEntries(acc, entries));
        }
      }
      return null;
    }
  }
}

/** Acknowledge success only after every destination shard completes its batch. */
// local
/** @param {bigint} n @param {bigint} ref @param {bigint} deadline @caps (!io !actors) @returns {boolean} */
function acr_ets__etsAwaitWrites(n, ref, deadline) {
  if ((n === 0n)) {
    return true;
  } else {
    const __xar_msg = recvTimeout(acr_ets__etsBatchWait(deadline)); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyOk")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref)) {
          return acr_ets__etsAwaitWrites(al_wrap((n - 1n)), ref, deadline);
        }
      }
      return null;
    }
  }
}

/** Read one snapshot per occupied shard, omitting missing keys. Return nil on dead shard or timeout. */
/** @param {AcrEts__EtsTable} tbl @param {readonly string[]} keys @caps (!io !actors) @returns {(ReadonlyMap<string, string> | null)} */
function acr_ets__etsGetMany(tbl, keys) {
  if ((keys === null)) {
    return new Map();
  } else {
    const groups = acr_ets__etsGroupKeys(keys, acr_ets__etstableNShards(tbl), new Map());
    const _flushed = acr_ets__etsFlushStale();
    const ref_2 = acr_ets__etsFreshRef();
    const deadline = acr_ets__etsDeadline();
    if (al_truthy(acr_ets__etsSendReads(acr_ets__etstableShards(tbl), 0n, groups, self(), ref_2, deadline))) {
      return acr_ets__etsAwaitReads(al_len(groups), ref_2, deadline, new Map());
    } else {
      return null;
    }
  }
}

/** Write independently across shards; last duplicate wins. Failure may leave partial writes. */
/** @param {AcrEts__EtsTable} tbl @param {readonly [string, string][]} entries @caps (!io !actors) @returns {boolean} */
function acr_ets__etsPutMany(tbl, entries) {
  if ((entries === null)) {
    return true;
  } else {
    const groups = acr_ets__etsGroupEntries(entries, acr_ets__etstableNShards(tbl), new Map());
    const _flushed = acr_ets__etsFlushStale();
    const ref_2 = acr_ets__etsFreshRef();
    const deadline = acr_ets__etsDeadline();
    if (al_truthy(acr_ets__etsSendWrites(acr_ets__etstableShards(tbl), 0n, groups, self(), ref_2, deadline))) {
      return acr_ets__etsAwaitWrites(al_len(groups), ref_2, deadline);
    } else {
      return null;
    }
  }
}

/** Accumulate shard sizes by querying each live shard sequentially (skipping dead shards without hanging). */
// local
/** @param {AcrEts__EtsTable} tbl @param {bigint} i @param {bigint} n @param {bigint} acc @caps (!io !actors) @returns {bigint} */
function acr_ets__etsSizeLoop(tbl, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const shard = nth(i, acr_ets__etstableShards(tbl));
    if ((!al_truthy(acr_ets____acr_rt_pid_alive(shard)))) {
      return acr_ets__etsSizeLoop(tbl, al_wrap((i + 1n)), n, acc);
    } else {
      const me = self();
      const ref_2 = acr_ets__etsFreshRef();
      const _s = send(shard, AcrEts__EtsCmdSize(me, ref_2, acr_ets__etsDeadline()));
      const sz = (() => {
        const __xar_msg = recvTimeout(acr_ets__etsWaitMs()); // recv-match
        if (__xar_msg === null) {
          return 0n;
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyInt")) {
            const r2 = __xar_m.ref;
            const val = __xar_m.num;
            if ((r2 === ref_2)) {
              return val;
            }
          }
          return null;
        }
      })();
      return acr_ets__etsSizeLoop(tbl, al_wrap((i + 1n)), n, al_wrap((acc + sz)));
    }
  }
}

/** Return the total number of entries across all shards (not an atomic cross-shard snapshot). */
/** @param {AcrEts__EtsTable} tbl @caps (!io !actors) @returns {bigint} */
function acr_ets__etsSize(tbl) {
  acr_ets__etsFlushStale();
  return acr_ets__etsSizeLoop(tbl, 0n, acr_ets__etstableNShards(tbl), 0n);
}

/** Accumulate keys from each live shard sequentially (skipping dead shards without hanging). */
// local
/** @param {AcrEts__EtsTable} tbl @param {bigint} i @param {bigint} n @param {readonly string[]} acc @caps (!io !actors) @returns {readonly string[]} */
function acr_ets__etsKeysLoop(tbl, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const shard = nth(i, acr_ets__etstableShards(tbl));
    if ((!al_truthy(acr_ets____acr_rt_pid_alive(shard)))) {
      return acr_ets__etsKeysLoop(tbl, al_wrap((i + 1n)), n, acc);
    } else {
      const me = self();
      const ref_2 = acr_ets__etsFreshRef();
      const _s = send(shard, AcrEts__EtsCmdKeys(me, ref_2, acr_ets__etsDeadline()));
      const ks = (() => {
        const __xar_msg = recvTimeout(acr_ets__etsWaitMs()); // recv-match
        if (__xar_msg === null) {
          return null;
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrEts__EtsReplyKeys")) {
            const r2 = __xar_m.ref;
            const val = __xar_m.ks;
            if ((r2 === ref_2)) {
              return val;
            }
          }
          return null;
        }
      })();
      return acr_ets__etsKeysLoop(tbl, al_wrap((i + 1n)), n, append(acc, ks));
    }
  }
}

/** Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot). */
/** @param {AcrEts__EtsTable} tbl @caps (!io !actors) @returns {readonly string[]} */
function acr_ets__etsKeys(tbl) {
  acr_ets__etsFlushStale();
  return acr_ets__etsKeysLoop(tbl, 0n, acr_ets__etstableNShards(tbl), null);
}

/** Send stop signal to each shard actor in the list. */
// local
/** @param {readonly Pid<AcrEts__EtsShardCmd>[]} shards @caps !actors @returns {boolean} */
function acr_ets__etsDeleteShards(shards) {
  if ((shards === null)) {
    return true;
  } else {
    send(head(shards), AcrEts__EtsCmdStop());
    return acr_ets__etsDeleteShards(tail(shards));
  }
}

/** Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier). */
/** @param {AcrEts__EtsTable} tbl @caps !actors @returns {boolean} */
function acr_ets__etsDeleteTable(tbl) {
  return acr_ets__etsDeleteShards(acr_ets__etstableShards(tbl));
}

