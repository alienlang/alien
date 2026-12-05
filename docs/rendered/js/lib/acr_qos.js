// [Alien pure view (js) | 178 fns, 22 structs | 96 effectful]
// effects: sys-exec=1, spawn=8
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_qos

// export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

// import acr_supervisor as sup

// import result as res

/** Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t. */
// local
/** @returns {boolean} */
function acr_qos__qosBuildFlagP() {
  return null;
}

/** Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values. */
class AcrQos__QosConfig {
  constructor(enabled, source, pinWorkers, heapQuotaKb, mboxWatermark) {
    this.enabled = enabled;
    this.source = source;
    this.pinWorkers = pinWorkers;
    this.heapQuotaKb = heapQuotaKb;
    this.mboxWatermark = mboxWatermark;
    Object.freeze(this);
  }
}

/**
 * Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
 * oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function acr_qos__qosParseUintLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n) && (acc < 100000000000n))) {
    return acr_qos__qosParseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((((acc < 0n) ? 0n : acc) * 10n)) + al_wrap((al_at(s, i) - 48n)))));
  } else {
    return -1n;
  }
}

/** Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty. */
// local
/** @param {(string | null)} s @returns {bigint} */
function acr_qos__qosParseUint(s) {
  if (((s === null) || (al_len(s) === 0n))) {
    return -1n;
  } else {
    return acr_qos__qosParseUintLoop(s, 0n, al_len(s), -1n);
  }
}

/** Index of the first NUL byte at or after i in s, or n when none remains. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function acr_qos__qosNulAt(s, i, n) {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) === 0n)) {
    return i;
  } else {
    return acr_qos__qosNulAt(s, al_wrap((i + 1n)), n);
  }
}

/** Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx. */
// local
/** @param {string} env @param {string} pfx @param {bigint} i @param {bigint} n @returns {(string | null)} */
function acr_qos__qosEnvironScan(env, pfx, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const e = acr_qos__qosNulAt(env, i, n);
    if (al_truthy(stringEqAt(env, i, pfx))) {
      return al_sub(env, al_wrap((i + al_len(pfx))), e);
    } else {
      return acr_qos__qosEnvironScan(env, pfx, al_wrap((e + 1n)), n);
    }
  }
}

/** Look up one variable in a raw /proc/self/environ image (exact name match), or nil. */
// local
/** @param {string} env @param {string} name @returns {(string | null)} */
function acr_qos__qosEnvironGet(env, name) {
  return acr_qos__qosEnvironScan(env, (name + "="), 0n, al_len(env));
}

/**
 * Build the effective configuration from a raw environ image and the compile-time stamp; the
 * knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
 */
/** @param {string} env @param {boolean} buildFlag @returns {AcrQos__QosConfig} */
function acr_qos__qosConfigFromEnviron(env, buildFlag) {
  const onEnv = al_equal(acr_qos__qosEnvironGet(env, "ALIEN_ACR_RT_QOS"), "1");
  const enabled = (al_truthy(buildFlag) ? buildFlag : onEnv);
  const src = (al_truthy(buildFlag) ? sym(":flag") : (al_truthy(onEnv) ? sym(":env") : sym(":off")));
  const pin = (
    al_truthy(enabled)
      ? al_equal(acr_qos__qosEnvironGet(env, "ALIEN_ACR_PIN_WORKERS"), "1")
      : null
  );
  const qkb = acr_qos__qosParseUint(acr_qos__qosEnvironGet(env, "ALIEN_ACR_HEAP_QUOTA_KB"));
  const wm = acr_qos__qosParseUint(acr_qos__qosEnvironGet(env, "ALIEN_ACR_MBOX_WATERMARK"));
  return acr_qos__makeQosconfig(
    enabled,
    src,
    pin,
    ((al_truthy(enabled) && (qkb > 0n)) ? qkb : 0n),
    ((al_truthy(enabled) && (wm > 0n)) ? wm : 0n)
  );
}

/**
 * Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
 * non-regular path is trapped and reads as an empty environment instead of raising.
 */
/** @param {string} path @param {boolean} buildFlag @caps (!fs-ro !try) @returns {AcrQos__QosConfig} */
function acr_qos__qosConfigFromFile(path, buildFlag) {
  const env = acr_qos__qosReadProc(path);
  return acr_qos__qosConfigFromEnviron(((env === null) ? "" : env), buildFlag);
}

/** Effective rt-qos configuration of the running process. */
/** @caps (!fs-ro !try) @returns {AcrQos__QosConfig} */
function acr_qos__qosConfig() {
  return acr_qos__qosConfigFromFile("/proc/self/environ", acr_qos__qosBuildFlagP());
}

/** True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1. */
/** @caps (!fs-ro !try) @returns {boolean} */
function acr_qos__qosEnabledP() {
  return acr_qos__qosconfigEnabled(acr_qos__qosConfig());
}

/** Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below). */
// local
/** @returns {bigint} */
function acr_qos__qosCpuIdMax() {
  return 65535n;
}

/** Push lo..hi (inclusive, ascending) onto a reversed accumulator. */
// local
/** @param {bigint} lo @param {bigint} hi @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_qos__qosAddRange(lo, hi, acc) {
  if ((lo > hi)) {
    return acc;
  } else {
    return acr_qos__qosAddRange(al_wrap((lo + 1n)), hi, cons(lo, acc));
  }
}

/**
 * Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
 * exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @param {boolean} any @returns {[bigint, bigint]} */
function acr_qos__qosCpuNum(s, i, n, acc, any) {
  if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    const v = al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n))));
    if ((v > acr_qos__qosCpuIdMax())) {
      return cons(-1n, i);
    } else {
      return acr_qos__qosCpuNum(s, al_wrap((i + 1n)), n, v, true);
    }
  } else {
    return cons((al_truthy(any) ? acc : -1n), i);
  }
}

/**
 * Parse comma-separated `a` / `a-b` tokens strictly from i; nil on any malformed token (signs,
 * stray bytes, empty fields, reversed ranges) or once more than qos-cpu-id-max + 1 ids accumulate.
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly bigint[]} acc @param {bigint} cnt @returns {(readonly bigint[] | null)} */
function acr_qos__qosCpuTokens(s, i, n, acc, cnt) {
  const a = acr_qos__qosCpuNum(s, i, n, 0n, null);
  const lo = head(a);
  const j = tail(a);
  if ((lo < 0n)) {
    return null;
  } else {
    const rng = (al_bool((j < n)) && al_bool((al_at(s, j) === 45n)));
    const b = (al_truthy(rng) ? acr_qos__qosCpuNum(s, al_wrap((j + 1n)), n, 0n, null) : cons(lo, j));
    const hi = head(b);
    const k = tail(b);
    const cnt1 = al_wrap((cnt + al_wrap((al_wrap((hi - lo)) + 1n))));
    if (((hi < 0n) || (lo > hi) || (cnt1 > al_wrap((acr_qos__qosCpuIdMax() + 1n))))) {
      return null;
    } else if ((k === n)) {
      return acr_qos__qosAddRange(lo, hi, acc);
    } else if (((al_at(s, k) === 44n) && (al_wrap((k + 1n)) < n))) {
      return acr_qos__qosCpuTokens(s, al_wrap((k + 1n)), n, acr_qos__qosAddRange(lo, hi, acc), cnt1);
    } else {
      return null;
    }
  }
}

/** End of s with trailing newline, carriage return, space, and tab bytes trimmed. */
// local
/** @param {string} s @param {bigint} n @returns {bigint} */
function acr_qos__qosTrimEnd(s, n) {
  if (((n > 0n) &&
    ((al_at(s, al_wrap((n - 1n))) === 10n) ||
      (al_at(s, al_wrap((n - 1n))) === 13n) ||
      (al_at(s, al_wrap((n - 1n))) === 32n) ||
      (al_at(s, al_wrap((n - 1n))) === 9n)))) {
    return acr_qos__qosTrimEnd(s, al_wrap((n - 1n)));
  } else {
    return n;
  }
}

/** Merge two ascending id lists. */
// local
/** @param {readonly bigint[]} a @param {readonly bigint[]} b @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_qos__qosMerge(a, b, acc) {
  if ((a === null)) {
    return append(reverse(acc), b);
  } else if ((b === null)) {
    return append(reverse(acc), a);
  } else if ((head(a) <= head(b))) {
    return acr_qos__qosMerge(tail(a), b, cons(head(a), acc));
  } else {
    return acr_qos__qosMerge(a, tail(b), cons(head(b), acc));
  }
}

/** Deal a list alternately into two halves. */
// local
/** @param {readonly bigint[]} xs @param {readonly bigint[]} a @param {readonly bigint[]} b @returns {[readonly bigint[], readonly bigint[]]} */
function acr_qos__qosSplit(xs, a, b) {
  if ((xs === null)) {
    return cons(a, b);
  } else {
    return acr_qos__qosSplit(tail(xs), cons(head(xs), b), a);
  }
}

/** O(n log n) merge sort of an id list (recursion depth is log2 n). */
// local
/** @param {readonly bigint[]} xs @returns {readonly bigint[]} */
function acr_qos__qosMsort(xs) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    const p = acr_qos__qosSplit(xs, null, null);
    return acr_qos__qosMerge(acr_qos__qosMsort(head(p)), acr_qos__qosMsort(tail(p)), null);
  }
}

/** Drop adjacent duplicates of an ascending list. */
// local
/** @param {readonly bigint[]} xs @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_qos__qosDedup(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (((!(acc === null)) && (head(xs) === head(acc)))) {
    return acr_qos__qosDedup(tail(xs), acc);
  } else {
    return acr_qos__qosDedup(tail(xs), cons(head(xs), acc));
  }
}

/** Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly. */
// local
/** @param {readonly bigint[]} xs @returns {readonly bigint[]} */
function acr_qos__qosCpuSet(xs) {
  return acr_qos__qosDedup(acr_qos__qosMsort(xs), null);
}

/**
 * Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
 * CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
 */
/** @param {string} s @returns {readonly bigint[]} */
function acr_qos__qosParseCpuList(s) {
  const n = acr_qos__qosTrimEnd(s, al_len(s));
  if ((n === 0n)) {
    return null;
  } else {
    const r = acr_qos__qosCpuTokens(s, 0n, n, null, 0n);
    if ((r === null)) {
      return null;
    } else {
      return acr_qos__qosCpuSet(r);
    }
  }
}

/** Render a CPU id list as a comma-separated cpulist accepted by taskset -c. */
/** @param {readonly bigint[]} cpus @returns {string} */
function acr_qos__qosFormatCpuList(cpus) {
  return stringJoin(acr_qos__qosCpuStrs(cpus, null), ",");
}

/** Convert CPU ids to decimal strings, preserving order. */
// local
/** @param {readonly bigint[]} cpus @param {readonly string[]} acc @returns {readonly string[]} */
function acr_qos__qosCpuStrs(cpus, acc) {
  if ((cpus === null)) {
    return reverse(acc);
  } else {
    return acr_qos__qosCpuStrs(tail(cpus), cons(al_str(head(cpus)), acc));
  }
}

/**
 * Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
 * (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
 */
/** @param {string} target @param {string} name @returns {bigint} */
function acr_qos__qosAffinitySyscallNr(target, name) {
  if (al_eq(target, sym(":x86-64"))) {
    if (al_eq(name, sym(":sched_setaffinity"))) {
      return 203n;
    } else if (al_eq(name, sym(":sched_getaffinity"))) {
      return 204n;
    } else if (al_eq(name, sym(":getcpu"))) {
      return 309n;
    } else {
      return -1n;
    }
  } else if (al_eq(target, sym(":aarch64"))) {
    if (al_eq(name, sym(":sched_setaffinity"))) {
      return 122n;
    } else if (al_eq(name, sym(":sched_getaffinity"))) {
      return 123n;
    } else if (al_eq(name, sym(":getcpu"))) {
      return 168n;
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/** Verdict sent by a one-shot liveness proxy. */
/** @typedef {{ tag: "AcrQos__QosProbe", ref: bigint, alive: boolean }} AcrQos__QosProbeMsg */
/** @param {bigint} ref @param {boolean} alive @returns {AcrQos__QosProbeMsg} */
function AcrQos__QosProbe(ref, alive) { return { tag: "AcrQos__QosProbe", ref, alive }; }

/** Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds). */
// local
/** @param {bigint} t0 @caps !io @returns {boolean} */
function acr_qos__qosTickPast(t0) {
  if ((sysTimeNs() > t0)) {
    return true;
  } else {
    return acr_qos__qosTickPast(t0);
  }
}

/**
 * Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
 * clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
 * requester pid, which makes (pid, ref) unique across actors too.
 */
// local
/** @caps !io @returns {bigint} */
function acr_qos__qosFreshRef() {
  const t0 = sysTimeNs();
  acr_qos__qosTickPast(t0);
  return t0;
}

/**
 * Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
 * unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
 */
// local
/** @template M @param {Pid<M>} p @param {Pid<AcrQos__QosProbeMsg>} to_2 @param {bigint} ref @caps !actors @returns {boolean} */
function acr_qos__qosProbeBody(p, to_2, ref) {
  sup.trapExit(true);
  sup.link(p);
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    sup.unlink(p);
    send(to_2, AcrQos__QosProbe(ref, true));
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const q = head(tail(__xar_m));
      if (al_equal(q, p)) {
        send(to_2, AcrQos__QosProbe(ref, null));
        return true;
      }
    }
    return null;
  }
}

/** True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths. */
// local
/** @template M @param {Pid<M>} p @caps (!io !actors) @returns {boolean} */
function acr_qos__qosAliveP(p) {
  const ref = acr_qos__qosFreshRef();
  const me = self();
  spawn(
    (() => {
      return acr_qos__qosProbeBody(p, me, ref);
    }),
    null
  );
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosProbe")) {
      const r2 = __xar_m.ref;
      const alive = __xar_m.alive;
      if ((r2 === ref)) {
        return alive;
      }
    }
    return null;
  }
}

/** Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000. */
// local
/** @param {bigint} s @returns {bigint} */
function acr_qos__qosNextSlice(s) {
  if ((s >= 1000n)) {
    return 2000n;
  } else {
    return al_wrap((s * 2n));
  }
}

/**
 * Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
 * remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
 */
// local
/** @param {bigint} deadline @caps !io @returns {bigint} */
function acr_qos__qosMsLeft(deadline) {
  const rem = al_wrap((deadline - sysTimeNs()));
  if ((rem <= 0n)) {
    return 0n;
  } else {
    return al_wrap((1n + al_wrap(al_div(al_wrap((rem - 1n)), 1000000n))));
  }
}

/** Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none). */
// local
/** @param {bigint} slice @param {bigint} deadline @caps !io @returns {bigint} */
function acr_qos__qosSliceWait(slice, deadline) {
  if ((deadline < 0n)) {
    return slice;
  } else {
    const left = acr_qos__qosMsLeft(deadline);
    if ((left < slice)) {
      return left;
    } else {
      return slice;
    }
  }
}

/**
 * Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
 * depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
 * a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
 */
// local
/** @template M @param {Pid<M>} p @param {M} msg @caps (!actors !try) @returns {boolean} */
function acr_qos__qosSend(p, msg) {
  const r = xaTry(
    (() => {
      return send(p, msg);
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Skip spaces and tabs from i. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function acr_qos__qosSkipWs(s, i, n) {
  if (((i < n) && ((al_at(s, i) === 32n) || (al_at(s, i) === 9n)))) {
    return acr_qos__qosSkipWs(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent. */
// local
/** @param {string} text @param {string} key @returns {(string | null)} */
function acr_qos__qosStatusField(text, key) {
  const pfx = (key + ":");
  const p0 = (al_truthy(stringEqAt(text, 0n, pfx)) ? 0n : stringFind(text, ("\n" + pfx), 0n));
  const start = ((p0 < 0n) ? -1n : ((p0 === 0n) ? al_len(pfx) : al_wrap((p0 + al_wrap((1n + al_len(pfx)))))));
  if ((start < 0n)) {
    return null;
  } else {
    const n = al_len(text);
    const v0 = acr_qos__qosSkipWs(text, start, n);
    const nl = stringFind(text, "\n", v0);
    return al_sub(text, v0, ((nl < 0n) ? n : nl));
  }
}

/**
 * Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
 * exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
 */
// local
/** @param {string} path @caps (!fs-ro !try) @returns {(string | null)} */
function acr_qos__qosReadProc(path) {
  const r = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")) && stringp(al_at(r, 1n)))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Parse Cpus_allowed_list from a status image into an Ok CPU list, or Err :affinity_unavailable. */
// local
/** @param {(string | null)} text @returns {res.Result<readonly bigint[], string>} */
function acr_qos__qosAffinityOf(text) {
  const v = ((text === null) ? null : acr_qos__qosStatusField(text, "Cpus_allowed_list"));
  if ((v === null)) {
    return res.err(sym(":affinity_unavailable"));
  } else {
    const cpus = acr_qos__qosParseCpuList(v);
    if ((cpus === null)) {
      return res.err(sym(":affinity_unavailable"));
    } else {
      return res.ok(cpus);
    }
  }
}

/** CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets). */
/** @caps (!fs-ro !try) @returns {res.Result<readonly bigint[], string>} */
function acr_qos__qosGetAffinity() {
  return acr_qos__qosAffinityOf(acr_qos__qosReadProc("/proc/self/status"));
}

/** CPUs one OS thread of this process may run on, or Err :no_such_thread. */
/** @param {bigint} tid @caps (!fs-ro !try) @returns {res.Result<readonly bigint[], string>} */
function acr_qos__qosThreadAffinity(tid) {
  const text = acr_qos__qosReadProc(("/proc/self/task/" + al_str(tid) + "/status"));
  if ((text === null)) {
    return res.err(sym(":no_such_thread"));
  } else {
    return acr_qos__qosAffinityOf(text);
  }
}

/** Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1). */
/** @caps (!fs-ro !try) @returns {bigint} */
function acr_qos__qosCpuCount() {
  const __xar_m = acr_qos__qosGetAffinity();
  if (false) {
    return al_len(cpus);
  }
  if (false) {
    const on = acr_qos__qosReadProc("/sys/devices/system/cpu/online");
    const n = ((on === null) ? 0n : al_len(acr_qos__qosParseCpuList(on)));
    if ((n > 0n)) {
      return n;
    } else {
      return 1n;
    }
  }
  return null;
}

/** Parse decimal directory names into thread ids, ignoring anything else. */
// local
/** @param {readonly string[]} names @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_qos__qosTidsOf(names, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const v = acr_qos__qosParseUint(head(names));
    return acr_qos__qosTidsOf(tail(names), ((v > 0n) ? cons(v, acc) : acc));
  }
}

/** Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor). */
/** @caps (!fs-ro !try) @returns {readonly bigint[]} */
function acr_qos__qosThreads() {
  const r = xaTry(
    (() => {
      return sysReaddir("/proc/self/task");
    })
  );
  if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")))) {
    return acr_qos__qosCpuSet(acr_qos__qosTidsOf(al_at(r, 1n), null));
  } else {
    return null;
  }
}

/** Index of the last ')' in s (end of the comm field of a stat line), or -1. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_qos__qosLastParen(s, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 41n)) {
    return i;
  } else {
    return acr_qos__qosLastParen(s, al_wrap((i - 1n)));
  }
}

/** Return the k-th space-separated field of s starting at i, or nil. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} k @returns {(string | null)} */
function acr_qos__qosNthField(s, i, n, k) {
  const b = acr_qos__qosSkipWs(s, i, n);
  const e = stringFind(s, " ", b);
  const e1 = ((e < 0n) ? n : e);
  if ((b >= n)) {
    return null;
  } else if ((k === 0n)) {
    return al_sub(s, b, e1);
  } else {
    return acr_qos__qosNthField(s, e1, n, al_wrap((k - 1n)));
  }
}

/** CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1. */
/** @param {bigint} tid @caps (!fs-ro !try) @returns {bigint} */
function acr_qos__qosThreadCpu(tid) {
  const st = acr_qos__qosReadProc(("/proc/self/task/" + al_str(tid) + "/stat"));
  if ((st === null)) {
    return -1n;
  } else {
    const rp = acr_qos__qosLastParen(st, al_wrap((al_len(st) - 1n)));
    if ((rp < 0n)) {
      return -1n;
    } else {
      const f = acr_qos__qosNthField(st, al_wrap((rp + 1n)), al_len(st), 36n);
      return acr_qos__qosParseUint(f);
    }
  }
}

/** True when path is a regular file with at least one execute bit (directories never qualify). */
// local
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function acr_qos__qosExecFileP(path) {
  const r = xaTry(
    (() => {
      return sysStat(path);
    })
  );
  if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))) {
    const mode = nth(2n, al_at(r, 1n));
    return (numberp(mode) && (al_bool(((mode & 61440n) === 32768n)) && al_bool((!((mode & 73n) === 0n)))));
  } else {
    return null;
  }
}

/** First executable regular taskset among the trusted system bin directories, or nil. */
/** @caps (!fs-ro !try) @returns {(string | null)} */
function acr_qos__qosPinTool() {
  if (al_truthy(acr_qos__qosExecFileP("/usr/bin/taskset"))) {
    return "/usr/bin/taskset";
  } else if (al_truthy(acr_qos__qosExecFileP("/bin/taskset"))) {
    return "/bin/taskset";
  } else if (al_truthy(acr_qos__qosExecFileP("/usr/local/bin/taskset"))) {
    return "/usr/local/bin/taskset";
  } else {
    return null;
  }
}

/** True when every element of xs is a member of allowed. */
// local
/** @param {readonly bigint[]} xs @param {readonly bigint[]} allowed @returns {boolean} */
function acr_qos__qosAllMember(xs, allowed) {
  if ((xs === null)) {
    return true;
  } else if ((member(head(xs), allowed) === null)) {
    return null;
  } else {
    return acr_qos__qosAllMember(tail(xs), allowed);
  }
}

/**
 * Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
 * deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
 * :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
 * :pin_denied, :pin_unverified.
 */
/** @param {bigint} tid @param {readonly bigint[]} cpus0 @caps (!fs-ro !exec !try) @returns {res.Result<readonly bigint[], string>} */
function acr_qos__qosSetThreadAffinity(tid, cpus0) {
  const cpus = acr_qos__qosCpuSet(cpus0);
  if ((cpus === null)) {
    return res.err(sym(":empty_cpu_set"));
  } else {
    const __xar_m = acr_qos__qosGetAffinity();
    if (false) {
      return res.err(e);
    }
    if (false) {
      if ((!(al_truthy(acr_qos__qosAllMember(cpus, allowed))))) {
        return res.err(sym(":cpu_not_allowed"));
      } else if (al_truthy(res.errP(acr_qos__qosThreadAffinity(tid)))) {
        return res.err(sym(":no_such_thread"));
      } else {
        const tool = acr_qos__qosPinTool();
        if ((tool === null)) {
          return res.err(sym(":pin_tool_missing"));
        } else {
          const ex = sysExec([tool, "-p", "-c", acr_qos__qosFormatCpuList(cpus), al_str(tid)], "");
          if ((!(nth(0n, ex) === 0n))) {
            if (al_truthy(res.errP(acr_qos__qosThreadAffinity(tid)))) {
              return res.err(sym(":no_such_thread"));
            } else {
              return res.err(sym(":pin_denied"));
            }
          } else {
            const __xar_m_2 = acr_qos__qosThreadAffinity(tid);
            if (false) {
              if (al_equal(now, cpus)) {
                return res.ok(now);
              } else {
                return res.err(sym(":pin_unverified"));
              }
            }
            if (false) {
              return res.err(e);
            }
            return null;
          }
        }
      }
    }
    return null;
  }
}

/** Pin one OS thread (an ACR worker) to a single CPU. */
/** @param {bigint} tid @param {bigint} cpu @caps (!fs-ro !exec !try) @returns {res.Result<bigint, string>} */
function acr_qos__qosPinWorker(tid, cpu) {
  const __xar_m = acr_qos__qosSetThreadAffinity(tid, [cpu]);
  if (false) {
    return res.ok(cpu);
  }
  if (false) {
    return res.err(e);
  }
  return null;
}

/** Best-effort restore of saved (tid . original-cpus) affinities after a partial pin failure. */
// local
/** @param {readonly [bigint, readonly bigint[]][]} saved @caps (!fs-ro !exec !try) @returns {boolean} */
function acr_qos__qosPinRollback(saved) {
  if ((saved === null)) {
    return true;
  } else {
    acr_qos__qosSetThreadAffinity(head(head(saved)), tail(head(saved)));
    return acr_qos__qosPinRollback(tail(saved));
  }
}

/**
 * Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
 * any other error restores every thread already pinned to its original mask and is returned.
 */
// local
/** @param {readonly bigint[]} tids @param {readonly bigint[]} cpus @param {readonly bigint[]} all @param {readonly [bigint, bigint][]} acc @param {readonly [bigint, readonly bigint[]][]} saved @caps (!fs-ro !exec !try) @returns {res.Result<readonly [bigint, bigint][], string>} */
function acr_qos__qosPinLoop(tids, cpus, all, acc, saved) {
  if ((tids === null)) {
    return res.ok(reverse(acc));
  } else {
    const tid = head(tids);
    const cpu = ((cpus === null) ? head(all) : head(cpus));
    const rest = ((cpus === null) ? tail(all) : tail(cpus));
    const __xar_m = acr_qos__qosThreadAffinity(tid);
    if (false) {
      return acr_qos__qosPinLoop(tail(tids), cpus, all, acc, saved);
    }
    if (false) {
      const __xar_m_2 = acr_qos__qosPinWorker(tid, cpu);
      if (false) {
        return acr_qos__qosPinLoop(tail(tids), rest, all, cons(cons(tid, cpu), acc), cons(cons(tid, orig), saved));
      }
      if (false) {
        if (al_eq(e, sym(":no_such_thread"))) {
          return acr_qos__qosPinLoop(tail(tids), cpus, all, acc, saved);
        } else {
          acr_qos__qosPinRollback(cons(cons(tid, orig), saved));
          return res.err(e);
        }
      }
      return null;
    }
    return null;
  }
}

/** Remove one id from an ascending id list. */
// local
/** @param {readonly bigint[]} xs @param {bigint} id @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_qos__qosDropId(xs, id, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === id)) {
    return acr_qos__qosDropId(tail(xs), id, acc);
  } else {
    return acr_qos__qosDropId(tail(xs), id, cons(head(xs), acc));
  }
}

/**
 * Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
 * returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
 */
/** @caps (!fs-ro !exec !try) @returns {res.Result<readonly [bigint, bigint][], string>} */
function acr_qos__qosPinWorkers() {
  const __xar_m = acr_qos__qosGetAffinity();
  if (false) {
    return res.err(e);
  }
  if (false) {
    const selfLink = sysReadlink("/proc/self");
    const mainTid = ((selfLink === null) ? -1n : acr_qos__qosParseUint(selfLink));
    const all = acr_qos__qosThreads();
    const tids = ((mainTid > 0n) ? acr_qos__qosDropId(all, mainTid, null) : ((all === null) ? null : tail(all)));
    if ((all === null)) {
      return res.err(sym(":no_such_thread"));
    } else {
      return acr_qos__qosPinLoop(tids, allowed, allowed, null, null);
    }
  }
  return null;
}

/** Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal). */
/** @param {string} lane @returns {string} */
function acr_qos__qosLaneNorm(lane) {
  if (al_eq(lane, sym(":high"))) {
    return sym(":high");
  } else if (al_eq(lane, sym(":low"))) {
    return sym(":low");
  } else {
    return sym(":normal");
  }
}

/**
 * Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
 * "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
 * "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
 */
/** @typedef {ReadonlyMap<string, bigint>} AcrQos__QosStats */

/**
 * One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
 * submitter's sys-time-ns stamp.
 */
/** @template A, R */
class AcrQos__QosTask {
  constructor(id, lane, arg, replyTo, submitNs) {
    this.id = id;
    this.lane = lane;
    this.arg = arg;
    this.replyTo = replyTo;
    this.submitNs = submitNs;
    Object.freeze(this);
  }
}

/**
 * Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
 * QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
 * scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
 */
/** @template R @typedef {{ tag: "AcrQos__QosDone", sched: Pid<string>, id: bigint, lane: string, val: R, waitNs: bigint, runNs: bigint } | { tag: "AcrQos__QosFailed", sched: Pid<string>, id: bigint, lane: string } | { tag: "AcrQos__QosSubmitted", ref: bigint, id: bigint, ok: boolean } | { tag: "AcrQos__QosPrioAck", ref: bigint, found: boolean } | { tag: "AcrQos__QosCancelAck", ref: bigint, state: string } | { tag: "AcrQos__QosStatsAck", ref: bigint, stats: AcrQos__QosStats } | { tag: "AcrQos__QosLaneAck", ref: bigint, count: bigint } | { tag: "AcrQos__QosStopAck", ref: bigint, clean: boolean }} AcrQos__QosReply */
/** @param {Pid<string>} sched @param {bigint} id @param {string} lane @param {R} val @param {bigint} waitNs @param {bigint} runNs @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosDone(sched, id, lane, val, waitNs, runNs) { return { tag: "AcrQos__QosDone", sched, id, lane, val, waitNs, runNs }; }
/** @param {Pid<string>} sched @param {bigint} id @param {string} lane @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosFailed(sched, id, lane) { return { tag: "AcrQos__QosFailed", sched, id, lane }; }
/** @param {bigint} ref @param {bigint} id @param {boolean} ok @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosSubmitted(ref, id, ok) { return { tag: "AcrQos__QosSubmitted", ref, id, ok }; }
/** @param {bigint} ref @param {boolean} found @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosPrioAck(ref, found) { return { tag: "AcrQos__QosPrioAck", ref, found }; }
/** @param {bigint} ref @param {string} state @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosCancelAck(ref, state) { return { tag: "AcrQos__QosCancelAck", ref, state }; }
/** @param {bigint} ref @param {AcrQos__QosStats} stats @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosStatsAck(ref, stats) { return { tag: "AcrQos__QosStatsAck", ref, stats }; }
/** @param {bigint} ref @param {bigint} count @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosLaneAck(ref, count) { return { tag: "AcrQos__QosLaneAck", ref, count }; }
/** @param {bigint} ref @param {boolean} clean @template R @returns {AcrQos__QosReply<R>} */
function AcrQos__QosStopAck(ref, clean) { return { tag: "AcrQos__QosStopAck", ref, clean }; }

/** Commands accepted by a lane worker actor. */
/** @template A, R @typedef {{ tag: "AcrQos__QosRun", task: AcrQos__QosTask<A, R> }} AcrQos__QosWorkerCmd */
/** @param {AcrQos__QosTask<A, R>} task @template A, R @returns {AcrQos__QosWorkerCmd<A, R>} */
function AcrQos__QosRun(task) { return { tag: "AcrQos__QosRun", task }; }

/**
 * Commands accepted by the QoS dispatcher actor (workers report results through it, so the
 * dispatcher alone decides each task's terminal outcome).
 */
/** @template A, R @typedef {{ tag: "AcrQos__QosSubmit", ref: bigint, lane: string, arg: A, replyTo: Pid<AcrQos__QosReply<R>>, submitNs: bigint } | { tag: "AcrQos__QosResult", worker: Pid<AcrQos__QosWorkerCmd<A, R>>, id: bigint, val: R, waitNs: bigint, runNs: bigint } | { tag: "AcrQos__QosSetPrio", ref: bigint, id: bigint, lane: string, replyTo: Pid<AcrQos__QosReply<R>> } | { tag: "AcrQos__QosCancel", ref: bigint, id: bigint, replyTo: Pid<AcrQos__QosReply<R>> } | { tag: "AcrQos__QosAddLane", ref: bigint, lane: string, count: bigint, replyTo: Pid<AcrQos__QosReply<R>> } | { tag: "AcrQos__QosStatsReq", ref: bigint, replyTo: Pid<AcrQos__QosReply<R>> } | { tag: "AcrQos__QosSchedStop", ref: bigint, replyTo: Pid<AcrQos__QosReply<R>> }} AcrQos__QosCmd */
/** @param {bigint} ref @param {string} lane @param {A} arg @param {Pid<AcrQos__QosReply<R>>} replyTo @param {bigint} submitNs @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosSubmit(ref, lane, arg, replyTo, submitNs) { return { tag: "AcrQos__QosSubmit", ref, lane, arg, replyTo, submitNs }; }
/** @param {Pid<AcrQos__QosWorkerCmd<A, R>>} worker @param {bigint} id @param {R} val @param {bigint} waitNs @param {bigint} runNs @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosResult(worker, id, val, waitNs, runNs) { return { tag: "AcrQos__QosResult", worker, id, val, waitNs, runNs }; }
/** @param {bigint} ref @param {bigint} id @param {string} lane @param {Pid<AcrQos__QosReply<R>>} replyTo @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosSetPrio(ref, id, lane, replyTo) { return { tag: "AcrQos__QosSetPrio", ref, id, lane, replyTo }; }
/** @param {bigint} ref @param {bigint} id @param {Pid<AcrQos__QosReply<R>>} replyTo @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosCancel(ref, id, replyTo) { return { tag: "AcrQos__QosCancel", ref, id, replyTo }; }
/** @param {bigint} ref @param {string} lane @param {bigint} count @param {Pid<AcrQos__QosReply<R>>} replyTo @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosAddLane(ref, lane, count, replyTo) { return { tag: "AcrQos__QosAddLane", ref, lane, count, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosReply<R>>} replyTo @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosStatsReq(ref, replyTo) { return { tag: "AcrQos__QosStatsReq", ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosReply<R>>} replyTo @template A, R @returns {AcrQos__QosCmd<A, R>} */
function AcrQos__QosSchedStop(ref, replyTo) { return { tag: "AcrQos__QosSchedStop", ref, replyTo }; }

/** Persistent two-list FIFO of queued tasks with its length. */
/** @template A, R */
class AcrQos__QosQueue {
  constructor(front, back, n) {
    this.front = front;
    this.back = back;
    this.n = n;
    Object.freeze(this);
  }
}

/**
 * Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
 * assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
 * per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
 */
/** @template A, R */
class AcrQos__QosSt {
  constructor(hi, nm, lo, idle, busy, classes, ctr, streak, agingNs, burst, cap, seq, abandoned) {
    this.hi = hi;
    this.nm = nm;
    this.lo = lo;
    this.idle = idle;
    this.busy = busy;
    this.classes = classes;
    this.ctr = ctr;
    this.streak = streak;
    this.agingNs = agingNs;
    this.burst = burst;
    this.cap = cap;
    this.seq = seq;
    this.abandoned = abandoned;
    Object.freeze(this);
  }
}

/** Empty task queue. */
// local
/** @template A, R @returns {AcrQos__QosQueue<A, R>} */
function acr_qos__qosQEmpty() {
  return acr_qos__makeQosqueue(null, null, 0n);
}

/** Append a task at the back of a queue. */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @param {AcrQos__QosTask<A, R>} t0 @returns {AcrQos__QosQueue<A, R>} */
function acr_qos__qosQPush(q, t0) {
  return acr_qos__makeQosqueue(
    acr_qos__qosqueueFront(q),
    cons(t0, acr_qos__qosqueueBack(q)),
    al_wrap((acr_qos__qosqueueN(q) + 1n))
  );
}

/** Normalize a queue so a non-empty queue always has a non-empty front. */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @returns {AcrQos__QosQueue<A, R>} */
function acr_qos__qosQNorm(q) {
  if (((acr_qos__qosqueueFront(q) === null) && (!(acr_qos__qosqueueBack(q) === null)))) {
    return acr_qos__makeQosqueue(reverse(acr_qos__qosqueueBack(q)), null, acr_qos__qosqueueN(q));
  } else {
    return q;
  }
}

/** Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm). */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @returns {(AcrQos__QosTask<A, R> | null)} */
function acr_qos__qosQHead(q) {
  if ((acr_qos__qosqueueFront(q) === null)) {
    return null;
  } else {
    return head(acr_qos__qosqueueFront(q));
  }
}

/** Normalized queue without its oldest task. */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @returns {AcrQos__QosQueue<A, R>} */
function acr_qos__qosQPop(q) {
  const q1 = acr_qos__qosQNorm(q);
  if ((acr_qos__qosqueueFront(q1) === null)) {
    return q1;
  } else {
    return acr_qos__qosQNorm(acr_qos__makeQosqueue(
      tail(acr_qos__qosqueueFront(q1)),
      acr_qos__qosqueueBack(q1),
      al_wrap((acr_qos__qosqueueN(q1) - 1n))
    ));
  }
}

/**
 * Remove the first task with id from a list, returning (pair found-task remaining-list).
 * Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
 */
// local
/** @param {bigint} ms @returns {bigint} */
function acr_qos__qosBoundedMs(ms) {
  if ((ms <= 0n)) {
    return 0n;
  } else if ((ms > 1000000000n)) {
    return 1000000000n;
  } else {
    return ms;
  }
}

/** Remove the task with id owned by owner (when owner is non-nil) from xs. */
// local
/** @template A, R @param {readonly AcrQos__QosTask<A, R>[]} xs @param {bigint} id @param {(Pid<AcrQos__QosReply<R>> | null)} owner @param {readonly AcrQos__QosTask<A, R>[]} pre @returns {[(AcrQos__QosTask<A, R> | null), readonly AcrQos__QosTask<A, R>[]]} */
function acr_qos__qosTakeIdFor(xs, id, owner, pre) {
  if ((xs === null)) {
    return cons(null, reverse(pre));
  } else if (((acr_qos__qostaskId(head(xs)) === id) &&
    ((owner === null) || al_equal(acr_qos__qostaskReplyTo(head(xs)), owner)))) {
    return cons(head(xs), append(reverse(pre), tail(xs)));
  } else {
    return acr_qos__qosTakeIdFor(tail(xs), id, owner, cons(head(xs), pre));
  }
}

/** Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue). */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @param {bigint} id @param {(Pid<AcrQos__QosReply<R>> | null)} owner @returns {[(AcrQos__QosTask<A, R> | null), AcrQos__QosQueue<A, R>]} */
function acr_qos__qosQRemoveFor(q, id, owner) {
  const all = append(acr_qos__qosqueueFront(q), reverse(acr_qos__qosqueueBack(q)));
  const hit = acr_qos__qosTakeIdFor(all, id, owner, null);
  if ((head(hit) === null)) {
    return cons(null, q);
  } else {
    return cons(head(hit), acr_qos__makeQosqueue(tail(hit), null, al_wrap((acr_qos__qosqueueN(q) - 1n))));
  }
}

/** Add delta to one named counter. */
// local
/** @param {ReadonlyMap<string, bigint>} ctr @param {string} k @param {bigint} delta @returns {ReadonlyMap<string, bigint>} */
function acr_qos__qosBump(ctr, k, delta) {
  return mapPut(ctr, k, al_wrap((al_map_get_or(ctr, k, 0n) + delta)));
}

/** Raise one named counter to at least v. */
// local
/** @param {ReadonlyMap<string, bigint>} ctr @param {string} k @param {bigint} v @returns {ReadonlyMap<string, bigint>} */
function acr_qos__qosRaise(ctr, k, v) {
  if ((v > al_map_get_or(ctr, k, 0n))) {
    return mapPut(ctr, k, v);
  } else {
    return ctr;
  }
}

/** Short lane label used in counter keys. */
// local
/** @param {string} lane @returns {string} */
function acr_qos__qosLaneKey(lane) {
  if (al_eq(lane, sym(":high"))) {
    return "high";
  } else if (al_eq(lane, sym(":low"))) {
    return "low";
  } else {
    return "normal";
  }
}

/** Queue of one lane. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {string} lane @returns {AcrQos__QosQueue<A, R>} */
function acr_qos__qosStQueue(st, lane) {
  if (al_eq(lane, sym(":high"))) {
    return acr_qos__qosstHi(st);
  } else if (al_eq(lane, sym(":low"))) {
    return acr_qos__qosstLo(st);
  } else {
    return acr_qos__qosstNm(st);
  }
}

/** Replace all three lane queues. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {AcrQos__QosQueue<A, R>} hi @param {AcrQos__QosQueue<A, R>} nm @param {AcrQos__QosQueue<A, R>} lo @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStSetQueues(st, hi, nm, lo) {
  return acr_qos__makeQosst(
    hi,
    nm,
    lo,
    acr_qos__qosstIdle(st),
    acr_qos__qosstBusy(st),
    acr_qos__qosstClasses(st),
    acr_qos__qosstCtr(st),
    acr_qos__qosstStreak(st),
    acr_qos__qosstAgingNs(st),
    acr_qos__qosstBurst(st),
    acr_qos__qosstCap(st),
    acr_qos__qosstSeq(st),
    acr_qos__qosstAbandoned(st)
  );
}

/** Replace the queue of one lane. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {string} lane @param {AcrQos__QosQueue<A, R>} q @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStSetQueue(st, lane, q) {
  return acr_qos__qosStSetQueues(st, (al_eq(lane, sym(":high")) ? q : acr_qos__qosstHi(st)), (al_eq(lane, sym(":normal")) ? q : acr_qos__qosstNm(st)), (al_eq(lane, sym(":low")) ? q : acr_qos__qosstLo(st)));
}

/** Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)). */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStNorm(st) {
  return acr_qos__qosStSetQueues(st, acr_qos__qosQNorm(acr_qos__qosstHi(st)), acr_qos__qosQNorm(acr_qos__qosstNm(st)), acr_qos__qosQNorm(acr_qos__qosstLo(st)));
}

/** Replace the worker bookkeeping maps. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {ReadonlyMap<string, readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]>} idle @param {ReadonlyMap<Pid<AcrQos__QosWorkerCmd<A, R>>, AcrQos__QosTask<A, R>>} busy @param {ReadonlyMap<Pid<AcrQos__QosWorkerCmd<A, R>>, string>} classes @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStSetWorkers(st, idle, busy, classes) {
  return acr_qos__makeQosst(
    acr_qos__qosstHi(st),
    acr_qos__qosstNm(st),
    acr_qos__qosstLo(st),
    idle,
    busy,
    classes,
    acr_qos__qosstCtr(st),
    acr_qos__qosstStreak(st),
    acr_qos__qosstAgingNs(st),
    acr_qos__qosstBurst(st),
    acr_qos__qosstCap(st),
    acr_qos__qosstSeq(st),
    acr_qos__qosstAbandoned(st)
  );
}

/** Replace the counters and streak. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {ReadonlyMap<string, bigint>} ctr @param {bigint} streak @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStSetCtr(st, ctr, streak) {
  return acr_qos__makeQosst(
    acr_qos__qosstHi(st),
    acr_qos__qosstNm(st),
    acr_qos__qosstLo(st),
    acr_qos__qosstIdle(st),
    acr_qos__qosstBusy(st),
    acr_qos__qosstClasses(st),
    ctr,
    streak,
    acr_qos__qosstAgingNs(st),
    acr_qos__qosstBurst(st),
    acr_qos__qosstCap(st),
    acr_qos__qosstSeq(st),
    acr_qos__qosstAbandoned(st)
  );
}

/** Replace the last assigned id and the abandoned set. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} seq @param {ReadonlyMap<bigint, boolean>} abandoned @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStSetIds(st, seq, abandoned) {
  return acr_qos__makeQosst(
    acr_qos__qosstHi(st),
    acr_qos__qosstNm(st),
    acr_qos__qosstLo(st),
    acr_qos__qosstIdle(st),
    acr_qos__qosstBusy(st),
    acr_qos__qosstClasses(st),
    acr_qos__qosstCtr(st),
    acr_qos__qosstStreak(st),
    acr_qos__qosstAgingNs(st),
    acr_qos__qosstBurst(st),
    acr_qos__qosstCap(st),
    seq,
    abandoned
  );
}

/** Bump one counter, keeping the streak. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {string} k @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosStBump(st, k) {
  return acr_qos__qosStSetCtr(st, acr_qos__qosBump(acr_qos__qosstCtr(st), k, 1n), acr_qos__qosstStreak(st));
}

/** Idle worker list of one class. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {string} cls @returns {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} */
function acr_qos__qosIdleOf(st, cls) {
  return al_map_get_or(acr_qos__qosstIdle(st), cls, null);
}

/**
 * Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
 * never reads as empty), or -1 strictly for an empty queue.
 */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @param {bigint} now @returns {bigint} */
function acr_qos__qosHeadWait(q, now) {
  const h = acr_qos__qosQHead(q);
  if ((h === null)) {
    return -1n;
  } else {
    const w = al_wrap((now - acr_qos__qostaskSubmitNs(h)));
    if ((w < 0n)) {
      return 0n;
    } else {
      return w;
    }
  }
}

/** The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher). */
// local
/** @caps !actors @returns {Pid<string>} */
function acr_qos__qosMe() {
  return self();
}

/** Terminal failure reply for task tk. */
// local
/** @template A, R @param {AcrQos__QosTask<A, R>} tk @caps (!actors !try) @returns {boolean} */
function acr_qos__qosSendFailed(tk) {
  return acr_qos__qosSend(acr_qos__qostaskReplyTo(tk), AcrQos__QosFailed(acr_qos__qosMe(), acr_qos__qostaskId(tk), acr_qos__qostaskLane(tk)));
}

/**
 * Choose the lane a general worker serves next (weighted round-robin with aging) from a state
 * whose queues are normalized. While :high work waits it wins, except that after `burst`
 * consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
 * so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
 * work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
 * :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
 * :strict, or a nil lane when every queue is empty.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} now @returns {[(string | null), string]} */
function acr_qos__qosPickLane(st, now) {
  const wh = acr_qos__qosHeadWait(acr_qos__qosstHi(st), now);
  const wn = acr_qos__qosHeadWait(acr_qos__qosstNm(st), now);
  const wl = acr_qos__qosHeadWait(acr_qos__qosstLo(st), now);
  const share = al_bool((acr_qos__qosstStreak(st) >= acr_qos__qosstBurst(st)));
  const lower = (((wl >= 0n) && (wl >= wn)) ? sym(":low") : ((wn >= 0n) ? sym(":normal") : null));
  if ((wh >= 0n)) {
    if ((al_truthy(share) && (!(lower === null)))) {
      return cons(lower, sym(":burst"));
    } else {
      return cons(sym(":high"), sym(":strict"));
    }
  } else if (((wn >= 0n) && (wl >= 0n))) {
    if (((wl >= acr_qos__qosstAgingNs(st)) && (acr_qos__qosstStreak(st) >= 1n))) {
      return cons(sym(":low"), sym(":aged"));
    } else if (al_truthy(share)) {
      return cons(sym(":low"), sym(":burst"));
    } else {
      return cons(sym(":normal"), sym(":strict"));
    }
  } else if ((wn >= 0n)) {
    return cons(sym(":normal"), sym(":strict"));
  } else if ((wl >= 0n)) {
    return cons(sym(":low"), sym(":strict"));
  } else {
    return cons(null, sym(":strict"));
  }
}

/**
 * Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
 * forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
 * "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @param {AcrQos__QosTask<A, R>} task @param {bigint} now @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosDispatch(st, w, task, now) {
  if ((!(al_truthy(acr_qos__qosSend(w, AcrQos__QosRun(task)))))) {
    acr_qos__qosSendFailed(task);
    return acr_qos__qosAssign(acr_qos__qosStBump(st, "undeliverable"), w, al_map_get_or(acr_qos__qosstClasses(st), w, sym(":any")));
  } else {
    const lane = acr_qos__qostaskLane(task);
    const k = acr_qos__qosLaneKey(lane);
    const ctr = acr_qos__qosRaise(acr_qos__qosBump(acr_qos__qosstCtr(st), ("dispatched." + k), 1n), ("maxwait_us." + k), al_wrap(al_div(al_wrap((now - acr_qos__qostaskSubmitNs(task))), 1000n)));
    return acr_qos__qosStSetWorkers(acr_qos__qosStSetCtr(st, ctr, acr_qos__qosstStreak(st)), acr_qos__qosstIdle(st), mapPut(acr_qos__qosstBusy(st), w, task), acr_qos__qosstClasses(st));
  }
}

/** Park an idle worker of class cls on its idle list. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @param {string} cls @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosParkIdle(st, w, cls) {
  const idle = acr_qos__qosstIdle(st);
  return acr_qos__qosStSetWorkers(st, mapPut(idle, cls, cons(w, al_map_get_or(idle, cls, null))), mapDel(acr_qos__qosstBusy(st), w), acr_qos__qosstClasses(st));
}

/** Give an idle worker of class cls its next task, or park it on the idle list for its class. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st0 @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @param {string} cls @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosAssign(st0, w, cls) {
  const st = acr_qos__qosStNorm(st0);
  const now = sysTimeNs();
  const pick = (al_eq(cls, sym(":any")) ? acr_qos__qosPickLane(st, now) : cons(cls, sym(":strict")));
  const lane0 = head(pick);
  if ((lane0 === null)) {
    return acr_qos__qosParkIdle(st, w, cls);
  } else {
    const lane = acr_qos__qosLaneNorm(lane0);
    const q = acr_qos__qosStQueue(st, lane);
    const task = acr_qos__qosQHead(q);
    if ((task === null)) {
      return acr_qos__qosParkIdle(st, w, cls);
    } else {
      const st1 = acr_qos__qosStSetQueue(st, lane, acr_qos__qosQPop(q));
      const others = (al_eq(lane, sym(":high")) ? al_wrap((acr_qos__qosqueueN(acr_qos__qosstNm(st1)) + acr_qos__qosqueueN(acr_qos__qosstLo(st1)))) : (al_eq(lane, sym(":normal")) ? acr_qos__qosqueueN(acr_qos__qosstLo(st1)) : 0n));
      const reason = tail(pick);
      const streak = ((!(al_eq(cls, sym(":any")))) ? acr_qos__qosstStreak(st1) : ((al_eq(reason, sym(":strict")) && (others > 0n)) ? al_wrap((acr_qos__qosstStreak(st1) + 1n)) : 0n));
      const ctr0 = acr_qos__qosstCtr(st1);
      const ctr = (al_eq(reason, sym(":aged")) ? acr_qos__qosBump(ctr0, "aged", 1n) : (al_eq(reason, sym(":burst")) ? acr_qos__qosBump(ctr0, "burst", 1n) : ctr0));
      return acr_qos__qosDispatch(acr_qos__qosStSetCtr(st1, ctr, streak), w, task, now);
    }
  }
}

/** Re-offer queued work to each worker in ws (each is parked again when nothing suits it). */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} ws @param {string} cls @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosAssignAll(st, ws, cls) {
  if ((ws === null)) {
    return st;
  } else {
    return acr_qos__qosAssignAll(acr_qos__qosAssign(st, head(ws), cls), tail(ws), cls);
  }
}

/** Re-offer queued work to every idle worker of the given classes, in order. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {readonly string[]} cs @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosPumpClasses(st, cs) {
  if ((cs === null)) {
    return st;
  } else {
    const cls = head(cs);
    const ws = acr_qos__qosIdleOf(st, cls);
    const st1 = acr_qos__qosStSetWorkers(st, mapPut(acr_qos__qosstIdle(st), cls, null), acr_qos__qosstBusy(st), acr_qos__qosstClasses(st));
    return acr_qos__qosPumpClasses(acr_qos__qosAssignAll(st1, ws, cls), tail(cs));
  }
}

/**
 * Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
 * run after a task changes lane so an idle reserved worker picks it up at once.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosPump(st) {
  return acr_qos__qosPumpClasses(st, [sym(":high"), sym(":normal"), sym(":low"), sym(":any")]);
}

/**
 * Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
 * the dispatcher, which relays the single terminal reply to the submitter.
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {((a0: A) => R)} workerFn @caps (!io !actors !e) @returns {string} */
function acr_qos__qosWorkerLoop(sched, workerFn) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosRun")) {
    const task = __xar_msg.task;
    const t0 = sysTimeNs();
    const v = workerFn(acr_qos__qostaskArg(task));
    const t1 = sysTimeNs();
    send(
      sched,
      AcrQos__QosResult(
        me,
        acr_qos__qostaskId(task),
        v,
        al_wrap((t0 - acr_qos__qostaskSubmitNs(task))),
        al_wrap((t1 - t0))
      )
    );
    return acr_qos__qosWorkerLoop(sched, workerFn);
  }
  return acr_qos__qosWorkerLoop(sched, workerFn);
}

/** Spawn one worker linked to the exit-trapping dispatcher. */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {((a0: A) => R)} workerFn @caps (!io !actors !e) @returns {Pid<AcrQos__QosWorkerCmd<A, R>>} */
function acr_qos__qosSpawnWorker(sched, workerFn) {
  const w = spawn(
    (() => {
      return acr_qos__qosWorkerLoop(sched, workerFn);
    }),
    null
  );
  sup.link(w);
  return w;
}

/** Spawn n workers of class cls, registering each and offering it queued work. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {((a0: A) => R)} workerFn @param {string} cls @param {bigint} n @caps (!io !actors !try !e) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosAddWorkers(st, sched, workerFn, cls, n) {
  if ((n <= 0n)) {
    return st;
  } else {
    const w = acr_qos__qosSpawnWorker(sched, workerFn);
    const st1 = acr_qos__qosStSetWorkers(st, acr_qos__qosstIdle(st), acr_qos__qosstBusy(st), mapPut(acr_qos__qosstClasses(st), w, cls));
    return acr_qos__qosAddWorkers(acr_qos__qosAssign(st1, w, cls), sched, workerFn, cls, al_wrap((n - 1n)));
  }
}

/**
 * Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
 * Returns (pair class-or-nil worker-list).
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {string} lane @returns {[(string | null), readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]]} */
function acr_qos__qosFindIdle(st, lane) {
  const ded = acr_qos__qosIdleOf(st, lane);
  if ((!(ded === null))) {
    return cons(lane, ded);
  } else {
    const gen = acr_qos__qosIdleOf(st, sym(":any"));
    if ((gen === null)) {
      return cons(null, null);
    } else {
      return cons(sym(":any"), gen);
    }
  }
}

/**
 * Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
 * dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
 * (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
 * dispatcher's clock is clamped to now, so reported waits are never negative.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st0 @param {bigint} ref @param {AcrQos__QosTask<A, R>} task0 @caps (!io !actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosAdmit(st0, ref, task0) {
  const now = sysTimeNs();
  const task = (
    (acr_qos__qostaskSubmitNs(task0) > now)
      ? acr_qos__makeQostask(
        acr_qos__qostaskId(task0),
        acr_qos__qostaskLane(task0),
        acr_qos__qostaskArg(task0),
        acr_qos__qostaskReplyTo(task0),
        now
      )
      : task0
  );
  const lane = acr_qos__qostaskLane(task);
  const id = acr_qos__qostaskId(task);
  const from = acr_qos__qostaskReplyTo(task);
  const st = acr_qos__qosStSetIds(acr_qos__qosStBump(st0, ("submitted." + acr_qos__qosLaneKey(lane))), id, acr_qos__qosstAbandoned(st0));
  const hit = acr_qos__qosFindIdle(st, lane);
  const cls = head(hit);
  if (((cls === null) && (acr_qos__qosqueueN(acr_qos__qosStQueue(st, lane)) >= acr_qos__qosstCap(st)))) {
    acr_qos__qosSend(from, AcrQos__QosSubmitted(ref, id, null));
    acr_qos__qosSendFailed(task);
    return acr_qos__qosStBump(st, "rejected");
  } else if ((cls === null)) {
    acr_qos__qosSend(from, AcrQos__QosSubmitted(ref, id, true));
    return acr_qos__qosStSetQueue(st, lane, acr_qos__qosQPush(acr_qos__qosStQueue(st, lane), task));
  } else {
    acr_qos__qosSend(from, AcrQos__QosSubmitted(ref, id, true));
    const ws = tail(hit);
    const st2 = acr_qos__qosStSetWorkers(st, mapPut(acr_qos__qosstIdle(st), cls, tail(ws)), acr_qos__qosstBusy(st), acr_qos__qosstClasses(st));
    return acr_qos__qosDispatch(st2, head(ws), task, sysTimeNs());
  }
}

/** Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} id @param {(Pid<AcrQos__QosReply<R>> | null)} owner @returns {[(AcrQos__QosTask<A, R> | null), AcrQos__QosSt<A, R>]} */
function acr_qos__qosRemoveAnyFor(st, id, owner) {
  const h = acr_qos__qosQRemoveFor(acr_qos__qosstHi(st), id, owner);
  if ((!(head(h) === null))) {
    return cons(head(h), acr_qos__qosStSetQueue(st, sym(":high"), tail(h)));
  } else {
    const n = acr_qos__qosQRemoveFor(acr_qos__qosstNm(st), id, owner);
    if ((!(head(n) === null))) {
      return cons(head(n), acr_qos__qosStSetQueue(st, sym(":normal"), tail(n)));
    } else {
      const l = acr_qos__qosQRemoveFor(acr_qos__qosstLo(st), id, owner);
      if ((!(head(l) === null))) {
        return cons(head(l), acr_qos__qosStSetQueue(st, sym(":low"), tail(l)));
      } else {
        return cons(null, st);
      }
    }
  }
}

/**
 * Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
 * stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
 * :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} id @param {string} lane @param {Pid<AcrQos__QosReply<R>>} from @returns {[string, AcrQos__QosSt<A, R>]} */
function acr_qos__qosReprio(st, id, lane, from) {
  const rm = acr_qos__qosRemoveAnyFor(st, id, from);
  const found = head(rm);
  if ((found === null)) {
    return cons(sym(":missing"), st);
  } else if (al_eq(acr_qos__qostaskLane(found), lane)) {
    return cons(sym(":same"), st);
  } else if ((acr_qos__qosqueueN(acr_qos__qosStQueue(st, lane)) >= acr_qos__qosstCap(st))) {
    return cons(sym(":capped"), acr_qos__qosStBump(st, "reprio_rejected"));
  } else {
    const st1 = acr_qos__qosStBump(tail(rm), "reprioritized");
    const moved = acr_qos__makeQostask(
      acr_qos__qostaskId(found),
      lane,
      acr_qos__qostaskArg(found),
      acr_qos__qostaskReplyTo(found),
      acr_qos__qostaskSubmitNs(found)
    );
    return cons(
      sym(":moved"),
      acr_qos__qosStSetQueue(st1, lane, acr_qos__qosQPush(acr_qos__qosStQueue(st1, lane), moved))
    );
  }
}

/** True when some busy worker in ws runs the task with id owned by owner. */
// local
/** @template A, R @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} ws @param {ReadonlyMap<Pid<AcrQos__QosWorkerCmd<A, R>>, AcrQos__QosTask<A, R>>} busy @param {bigint} id @param {Pid<AcrQos__QosReply<R>>} owner @returns {boolean} */
function acr_qos__qosBusyIdForP(ws, busy, id, owner) {
  if ((ws === null)) {
    return null;
  } else if (al_truthy((() => {
    const tsk = busy.get(head(ws));
    return (al_bool((acr_qos__qostaskId(tsk) === id)) && al_equal(acr_qos__qostaskReplyTo(tsk), owner));
  })())) {
    return true;
  } else {
    return acr_qos__qosBusyIdForP(tail(ws), busy, id, owner);
  }
}

/** Count all idle workers across classes. */
// local
/** @template A, R @param {ReadonlyMap<string, readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]>} idle @returns {bigint} */
function acr_qos__qosIdleCount(idle) {
  return al_wrap((al_wrap((al_len(al_map_get_or(idle, sym(":any"), null)) + al_len(al_map_get_or(idle, sym(":high"), null)))) + al_wrap((al_len(al_map_get_or(idle, sym(":normal"), null)) + al_len(al_map_get_or(idle, sym(":low"), null))))));
}

/** Telemetry snapshot of the dispatcher state. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @returns {AcrQos__QosStats} */
function acr_qos__qosSnapshot(st) {
  return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(acr_qos__qosstCtr(st), "queued.high", acr_qos__qosqueueN(acr_qos__qosstHi(st))), "queued.normal", acr_qos__qosqueueN(acr_qos__qosstNm(st))), "queued.low", acr_qos__qosqueueN(acr_qos__qosstLo(st))), "workers", al_len(acr_qos__qosstClasses(st))), "idle", acr_qos__qosIdleCount(acr_qos__qosstIdle(st))), "abandoned", al_len(acr_qos__qosstAbandoned(st))), "cap", acr_qos__qosstCap(st));
}

/** Reply QosFailed to every task in a list. */
// local
/** @template A, R @param {readonly AcrQos__QosTask<A, R>[]} xs @caps (!actors !try) @returns {boolean} */
function acr_qos__qosFailList(xs) {
  if ((xs === null)) {
    return true;
  } else {
    acr_qos__qosSendFailed(head(xs));
    return acr_qos__qosFailList(tail(xs));
  }
}

/** Fail every queued task of a queue. */
// local
/** @template A, R @param {AcrQos__QosQueue<A, R>} q @caps (!actors !try) @returns {boolean} */
function acr_qos__qosFailQueue(q) {
  acr_qos__qosFailList(acr_qos__qosqueueFront(q));
  return acr_qos__qosFailList(reverse(acr_qos__qosqueueBack(q)));
}

/** Remove one pid from a worker list. */
// local
/** @template A, R @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} ws @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} acc @returns {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} */
function acr_qos__qosRemovePid(ws, w, acc) {
  if ((ws === null)) {
    return reverse(acc);
  } else if (al_equal(head(ws), w)) {
    return acr_qos__qosRemovePid(tail(ws), w, acc);
  } else {
    return acr_qos__qosRemovePid(tail(ws), w, cons(head(ws), acc));
  }
}

/**
 * Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
 * it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @param {bigint} id @param {R} v @param {bigint} wait @param {bigint} run @caps (!actors !try) @returns {[boolean, AcrQos__QosSt<A, R>]} */
function acr_qos__qosComplete(st, w, id, v, wait, run) {
  const busy = acr_qos__qosstBusy(st);
  if ((busy.has(w) && (acr_qos__qostaskId(busy.get(w)) === id))) {
    const tk = busy.get(w);
    const abd = acr_qos__qosstAbandoned(st);
    const lane = acr_qos__qostaskLane(tk);
    if (abd.has(id)) {
      null;
    } else {
      acr_qos__qosSend(acr_qos__qostaskReplyTo(tk), AcrQos__QosDone(acr_qos__qosMe(), id, lane, v, wait, run));
    }
    return cons(
      true,
      acr_qos__qosStSetIds(acr_qos__qosStSetWorkers(acr_qos__qosStBump(st, ("done." + acr_qos__qosLaneKey(lane))), acr_qos__qosstIdle(st), mapDel(busy, w), acr_qos__qosstClasses(st)), acr_qos__qosstSeq(st), mapDel(abd, id))
    );
  } else {
    return cons(null, st);
  }
}

/**
 * Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
 * gave up, counted "failed"; w is no longer busy.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @caps (!actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosFailBusy(st, w) {
  const busy = acr_qos__qosstBusy(st);
  if (busy.has(w)) {
    const tk = busy.get(w);
    const id = acr_qos__qostaskId(tk);
    const abd = acr_qos__qosstAbandoned(st);
    if (abd.has(id)) {
      null;
    } else {
      acr_qos__qosSendFailed(tk);
    }
    return acr_qos__qosStSetIds(acr_qos__qosStSetWorkers(acr_qos__qosStBump(st, "failed"), acr_qos__qosstIdle(st), mapDel(busy, w), acr_qos__qosstClasses(st)), acr_qos__qosstSeq(st), mapDel(abd, id));
  } else {
    return st;
  }
}

/** Forget a dead worker: drop it from its idle list and the class map. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {Pid<AcrQos__QosWorkerCmd<A, R>>} w @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosForgetWorker(st, w) {
  const cls = al_map_get_or(acr_qos__qosstClasses(st), w, sym(":any"));
  const idle = acr_qos__qosstIdle(st);
  return acr_qos__qosStSetWorkers(st, mapPut(idle, cls, acr_qos__qosRemovePid(al_map_get_or(idle, cls, null), w, null)), acr_qos__qosstBusy(st), mapDel(acr_qos__qosstClasses(st), w));
}

/** Fail the tasks of every worker in ws. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} ws @caps (!actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosFailAllBusy(st, ws) {
  if ((ws === null)) {
    return st;
  } else {
    return acr_qos__qosFailAllBusy(acr_qos__qosFailBusy(st, head(ws)), tail(ws));
  }
}

/** Send an untrappable kill to every worker (they stay linked, so each death is reported back). */
// local
/** @template A, R @param {readonly Pid<AcrQos__QosWorkerCmd<A, R>>[]} ws @caps !actors @returns {boolean} */
function acr_qos__qosKillAll(ws) {
  if ((ws === null)) {
    return true;
  } else {
    sup.exitActor(head(ws), sym("kill"));
    return acr_qos__qosKillAll(tail(ws));
  }
}

/**
 * Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
 * may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
 * result is discarded (:abandoned), anything else is :gone.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} ref @param {bigint} id @param {Pid<AcrQos__QosReply<R>>} from @caps (!actors !try) @returns {AcrQos__QosSt<A, R>} */
function acr_qos__qosOnCancel(st, ref, id, from) {
  const rm = acr_qos__qosRemoveAnyFor(st, id, from);
  if ((!(head(rm) === null))) {
    acr_qos__qosSend(from, AcrQos__QosCancelAck(ref, sym(":removed")));
    return acr_qos__qosStBump(tail(rm), "canceled");
  } else if (al_truthy(acr_qos__qosBusyIdForP(mapKeys(acr_qos__qosstBusy(st)), acr_qos__qosstBusy(st), id, from))) {
    acr_qos__qosSend(from, AcrQos__QosCancelAck(ref, sym(":abandoned")));
    return acr_qos__qosStSetIds(st, acr_qos__qosstSeq(st), mapPut(acr_qos__qosstAbandoned(st), id, true));
  } else {
    acr_qos__qosSend(from, AcrQos__QosCancelAck(ref, sym(":gone")));
    return st;
  }
}

/**
 * After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
 * controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {readonly [bigint, Pid<AcrQos__QosReply<R>>][]} stoppers @caps (!io !actors !try) @returns {readonly [bigint, Pid<AcrQos__QosReply<R>>][]} */
function acr_qos__qosStopDrain(st, stoppers) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return stoppers;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSubmit")) {
      const ref = __xar_m.ref;
      const lane = __xar_m.lane;
      const from = __xar_m.replyTo;
      const id = al_wrap((acr_qos__qosstSeq(st) + 1n));
      acr_qos__qosSend(from, AcrQos__QosSubmitted(ref, id, null));
      acr_qos__qosSend(from, AcrQos__QosFailed(acr_qos__qosMe(), id, acr_qos__qosLaneNorm(lane)));
      return acr_qos__qosStopDrain(acr_qos__qosStSetIds(st, id, acr_qos__qosstAbandoned(st)), stoppers);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSetPrio")) {
      const ref = __xar_m.ref;
      const from = __xar_m.replyTo;
      acr_qos__qosSend(from, AcrQos__QosPrioAck(ref, null));
      return acr_qos__qosStopDrain(st, stoppers);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosCancel")) {
      const ref = __xar_m.ref;
      const from = __xar_m.replyTo;
      acr_qos__qosSend(from, AcrQos__QosCancelAck(ref, sym(":gone")));
      return acr_qos__qosStopDrain(st, stoppers);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosAddLane")) {
      const ref = __xar_m.ref;
      const from = __xar_m.replyTo;
      acr_qos__qosSend(from, AcrQos__QosLaneAck(ref, -1n));
      return acr_qos__qosStopDrain(st, stoppers);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStatsReq")) {
      const ref = __xar_m.ref;
      const from = __xar_m.replyTo;
      acr_qos__qosSend(from, AcrQos__QosStatsAck(ref, acr_qos__qosSnapshot(st)));
      return acr_qos__qosStopDrain(st, stoppers);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSchedStop")) {
      const ref = __xar_m.ref;
      const from = __xar_m.replyTo;
      return acr_qos__qosStopDrain(st, cons(cons(ref, from), stoppers));
    }
    return acr_qos__qosStopDrain(st, stoppers);
  }
}

/** Acknowledge every stop requester with whether all workers were confirmed dead. */
// local
/** @template R @param {readonly [bigint, Pid<AcrQos__QosReply<R>>][]} xs @param {boolean} clean @caps (!actors !try) @returns {boolean} */
function acr_qos__qosAckStoppers(xs, clean) {
  if ((xs === null)) {
    return true;
  } else {
    acr_qos__qosSend(tail(head(xs)), AcrQos__QosStopAck(head(head(xs)), clean));
    return acr_qos__qosAckStoppers(tail(xs), clean);
  }
}

/**
 * Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
 * kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
 */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} deadline @param {readonly [bigint, Pid<AcrQos__QosReply<R>>][]} stoppers @caps (!io !actors !try) @returns {string} */
function acr_qos__qosStopWait(st, deadline, stoppers) {
  if ((al_len(acr_qos__qosstClasses(st)) === 0n)) {
    acr_qos__qosAckStoppers(acr_qos__qosStopDrain(st, stoppers), true);
    return sym("stopped");
  } else {
    const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
    const __xar_msg = recvTimeout(((left < 0n) ? 0n : left)); // recv-match
    if (__xar_msg === null) {
      const st1 = acr_qos__qosFailAllBusy(st, mapKeys(acr_qos__qosstBusy(st)));
      acr_qos__qosAckStoppers(acr_qos__qosStopDrain(st1, stoppers), null);
      return sym("stopped");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosResult")) {
        const w = __xar_m.worker;
        const id = __xar_m.id;
        const v = __xar_m.val;
        const wait = __xar_m.waitNs;
        const run = __xar_m.runNs;
        return acr_qos__qosStopWait(tail(acr_qos__qosComplete(st, w, id, v, wait, run)), deadline, stoppers);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const dead = head(tail(__xar_m));
        if ((al_truthy(pidp(dead)) && acr_qos__qosstClasses(st).has(dead))) {
          return acr_qos__qosStopWait(acr_qos__qosForgetWorker(acr_qos__qosFailBusy(st, dead), dead), deadline, stoppers);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSchedStop")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        return acr_qos__qosStopWait(st, deadline, cons(cons(ref, from), stoppers));
      }
      return null;
    }
  }
}

/** Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits. */
// local
/** @template A, R @param {AcrQos__QosSt<A, R>} st @param {bigint} ref @param {Pid<AcrQos__QosReply<R>>} from @caps (!io !actors !try) @returns {string} */
function acr_qos__qosStopBegin(st, ref, from) {
  acr_qos__qosFailQueue(acr_qos__qosstHi(st));
  acr_qos__qosFailQueue(acr_qos__qosstNm(st));
  acr_qos__qosFailQueue(acr_qos__qosstLo(st));
  acr_qos__qosKillAll(mapKeys(acr_qos__qosstClasses(st)));
  return acr_qos__qosStopWait(acr_qos__qosStSetQueues(st, acr_qos__qosQEmpty(), acr_qos__qosQEmpty(), acr_qos__qosQEmpty()), al_wrap((sysTimeNs() + 5000000000n)), [cons(ref, from)]);
}

/**
 * Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
 * cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
 * gets QosFailed), and stop.
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} me @param {((a0: A) => R)} workerFn @param {AcrQos__QosSt<A, R>} st @caps (!io !actors !try !e) @returns {string} */
function acr_qos__qosSchedLoop(me, workerFn, st) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosSubmit")) {
    const ref = __xar_msg.ref;
    const lane = __xar_msg.lane;
    const arg = __xar_msg.arg;
    const from = __xar_msg.replyTo;
    const subNs = __xar_msg.submitNs;
    return acr_qos__qosSchedLoop(me, workerFn, acr_qos__qosAdmit(st, ref, acr_qos__makeQostask(
      al_wrap((acr_qos__qosstSeq(st) + 1n)),
      acr_qos__qosLaneNorm(lane),
      arg,
      from,
      subNs
    )));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosResult")) {
    const w = __xar_msg.worker;
    const id = __xar_msg.id;
    const v = __xar_msg.val;
    const wait = __xar_msg.waitNs;
    const run = __xar_msg.runNs;
    const c = acr_qos__qosComplete(st, w, id, v, wait, run);
    return acr_qos__qosSchedLoop(me, workerFn, (
      al_truthy(head(c))
        ? acr_qos__qosAssign(tail(c), w, al_map_get_or(acr_qos__qosstClasses(st), w, sym(":any")))
        : tail(c)
    ));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosSetPrio")) {
    const ref = __xar_msg.ref;
    const id = __xar_msg.id;
    const lane = __xar_msg.lane;
    const from = __xar_msg.replyTo;
    const rp = acr_qos__qosReprio(st, id, acr_qos__qosLaneNorm(lane), from);
    const out = head(rp);
    acr_qos__qosSend(from, AcrQos__QosPrioAck(ref, (al_eq(out, sym(":moved")) || al_eq(out, sym(":same")))));
    return acr_qos__qosSchedLoop(me, workerFn, (al_eq(out, sym(":moved")) ? acr_qos__qosPump(tail(rp)) : tail(rp)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosCancel")) {
    const ref = __xar_msg.ref;
    const id = __xar_msg.id;
    const from = __xar_msg.replyTo;
    return acr_qos__qosSchedLoop(me, workerFn, acr_qos__qosOnCancel(st, ref, id, from));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosAddLane")) {
    const ref = __xar_msg.ref;
    const lane = __xar_msg.lane;
    const n = __xar_msg.count;
    const from = __xar_msg.replyTo;
    const cls = (al_eq(lane, sym(":any")) ? sym(":any") : acr_qos__qosLaneNorm(lane));
    const st1 = acr_qos__qosAddWorkers(st, me, workerFn, cls, n);
    acr_qos__qosSend(from, AcrQos__QosLaneAck(ref, al_len(acr_qos__qosstClasses(st1))));
    return acr_qos__qosSchedLoop(me, workerFn, st1);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosStatsReq")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    acr_qos__qosSend(from, AcrQos__QosStatsAck(ref, acr_qos__qosSnapshot(st)));
    return acr_qos__qosSchedLoop(me, workerFn, st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosSchedStop")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    return acr_qos__qosStopBegin(st, ref, from);
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const dead = head(tail(__xar_msg));
    if ((al_truthy(pidp(dead)) && acr_qos__qosstClasses(st).has(dead))) {
      const cls = acr_qos__qosstClasses(st).get(dead);
      const st1 = acr_qos__qosForgetWorker(acr_qos__qosFailBusy(st, dead), dead);
      return acr_qos__qosSchedLoop(me, workerFn, acr_qos__qosAddWorkers(st1, me, workerFn, cls, 1n));
    } else {
      return acr_qos__qosSchedLoop(me, workerFn, st);
    }
  }
  return acr_qos__qosSchedLoop(me, workerFn, st);
}

/**
 * Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
 * dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
 * consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
 * per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
 * scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
 */
/** @template A, R @param {bigint} general @param {bigint} reserved @param {bigint} agingMs @param {bigint} burst @param {bigint} cap @param {((a0: A) => R)} workerFn @caps (!io !fs-ro !exec !try !actors !e) @returns {Pid<AcrQos__QosCmd<A, R>>} */
function acr_qos__qosSchedStartCapped(general, reserved, agingMs, burst, cap, workerFn) {
  const cfg = acr_qos__qosConfig();
  const ng = ((general < 1n) ? 1n : general);
  const nr = ((reserved < 0n) ? 0n : reserved);
  const age = al_wrap((acr_qos__qosBoundedMs(((agingMs < 1n) ? 1n : agingMs)) * 1000000n));
  const bst = ((burst < 1n) ? 1n : burst);
  const lcap = ((cap < 1n) ? 1n : cap);
  return spawn(
    (() => {
      sup.trapExit(true);
      const me = self();
      const pinned = (
        al_truthy(acr_qos__qosconfigPinWorkers(cfg))
          ? (() => {
            const __xar_m = acr_qos__qosPinWorkers();
            if (false) {
              return al_len(ps);
            }
            if (false) {
              return -1n;
            }
            return null;
          })()
          : 0n
      );
      const st0 = acr_qos__makeQosst(
        acr_qos__qosQEmpty(),
        acr_qos__qosQEmpty(),
        acr_qos__qosQEmpty(),
        new Map(),
        new Map(),
        new Map(),
        mapPut(new Map(), "pinned", pinned),
        0n,
        age,
        bst,
        lcap,
        0n,
        new Map()
      );
      const st1 = acr_qos__qosAddWorkers(st0, me, workerFn, sym(":any"), ng);
      const st2 = acr_qos__qosAddWorkers(st1, me, workerFn, sym(":high"), nr);
      return acr_qos__qosSchedLoop(me, workerFn, st2);
    }),
    null
  );
}

/** qos-sched-start-capped with the default per-lane cap of 65536 queued tasks. */
/** @template A, R @param {bigint} general @param {bigint} reserved @param {bigint} agingMs @param {bigint} burst @param {((a0: A) => R)} workerFn @caps (!io !fs-ro !exec !try !actors !e) @returns {Pid<AcrQos__QosCmd<A, R>>} */
function acr_qos__qosSchedStartOpts(general, reserved, agingMs, burst, workerFn) {
  return acr_qos__qosSchedStartCapped(general, reserved, agingMs, burst, 65536n, workerFn);
}

/** Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8. */
/** @template A, R @param {bigint} workers @param {((a0: A) => R)} workerFn @caps (!io !fs-ro !exec !try !actors !e) @returns {Pid<AcrQos__QosCmd<A, R>>} */
function acr_qos__qosSchedStart(workers, workerFn) {
  return acr_qos__qosSchedStartOpts(workers, 1n, 5n, 8n, workerFn);
}

/** Take an already-queued dispatcher reply for ref without waiting, or nil. */
// local
/** @template R @param {bigint} ref @caps !actors @returns {(AcrQos__QosReply<R> | null)} */
function acr_qos__qosCtlDrain(ref) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSubmitted")) {
      const r2 = __xar_m.ref;
      const i = __xar_m.id;
      const o = __xar_m.ok;
      if ((r2 === ref)) {
        return AcrQos__QosSubmitted(r2, i, o);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosPrioAck")) {
      const r2 = __xar_m.ref;
      const f = __xar_m.found;
      if ((r2 === ref)) {
        return AcrQos__QosPrioAck(r2, f);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosCancelAck")) {
      const r2 = __xar_m.ref;
      const s = __xar_m.state;
      if ((r2 === ref)) {
        return AcrQos__QosCancelAck(r2, s);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStatsAck")) {
      const r2 = __xar_m.ref;
      const s = __xar_m.stats;
      if ((r2 === ref)) {
        return AcrQos__QosStatsAck(r2, s);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosLaneAck")) {
      const r2 = __xar_m.ref;
      const c = __xar_m.count;
      if ((r2 === ref)) {
        return AcrQos__QosLaneAck(r2, c);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStopAck")) {
      const r2 = __xar_m.ref;
      const c = __xar_m.clean;
      if ((r2 === ref)) {
        return AcrQos__QosStopAck(r2, c);
      }
    }
    return null;
  }
}

/**
 * Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
 * the dispatcher is gone with no reply queued (a live dispatcher always answers).
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} ref @param {bigint} slice @caps (!io !actors) @returns {(AcrQos__QosReply<R> | null)} */
function acr_qos__qosCtlWait(sched, ref, slice) {
  const __xar_msg = recvTimeout(slice); // recv-match
  if (__xar_msg === null) {
    if (al_truthy(acr_qos__qosAliveP(sched))) {
      return acr_qos__qosCtlWait(sched, ref, acr_qos__qosNextSlice(slice));
    } else {
      return acr_qos__qosCtlDrain(ref);
    }
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSubmitted")) {
      const r2 = __xar_m.ref;
      const i = __xar_m.id;
      const o = __xar_m.ok;
      if ((r2 === ref)) {
        return AcrQos__QosSubmitted(r2, i, o);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosPrioAck")) {
      const r2 = __xar_m.ref;
      const f = __xar_m.found;
      if ((r2 === ref)) {
        return AcrQos__QosPrioAck(r2, f);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosCancelAck")) {
      const r2 = __xar_m.ref;
      const s = __xar_m.state;
      if ((r2 === ref)) {
        return AcrQos__QosCancelAck(r2, s);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStatsAck")) {
      const r2 = __xar_m.ref;
      const s = __xar_m.stats;
      if ((r2 === ref)) {
        return AcrQos__QosStatsAck(r2, s);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosLaneAck")) {
      const r2 = __xar_m.ref;
      const c = __xar_m.count;
      if ((r2 === ref)) {
        return AcrQos__QosLaneAck(r2, c);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStopAck")) {
      const r2 = __xar_m.ref;
      const c = __xar_m.clean;
      if ((r2 === ref)) {
        return AcrQos__QosStopAck(r2, c);
      }
    }
    return null;
  }
}

/**
 * Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
 * -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
 * in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {string} lane @param {A} arg @caps (!io !actors) @returns {bigint} */
function acr_qos__qosSubmit(sched, lane, arg) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosSubmit(ref, acr_qos__qosLaneNorm(lane), arg, me, sysTimeNs()));
  const rep = acr_qos__qosCtlWait(sched, ref, 25n);
  if ((rep === null)) {
    return -1n;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosSubmitted")) {
      const id = __xar_m.id;
      return id;
    }
    return -1n;
  }
}

/**
 * Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
 * (pair :ok reply), or (pair :dead nil) when there is none.
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} id @caps !actors @returns {[string, (AcrQos__QosReply<R> | null)]} */
function acr_qos__qosAwaitDrain(sched, id) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return cons(sym(":dead"), null);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosDone")) {
      const s = __xar_m.sched;
      const i = __xar_m.id;
      const l = __xar_m.lane;
      const v = __xar_m.val;
      const w = __xar_m.waitNs;
      const x = __xar_m.runNs;
      if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
        return cons(sym(":ok"), AcrQos__QosDone(s, i, l, v, w, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosFailed")) {
      const s = __xar_m.sched;
      const i = __xar_m.id;
      const l = __xar_m.lane;
      if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
        return cons(sym(":ok"), AcrQos__QosFailed(s, i, l));
      }
    }
    return null;
  }
}

/**
 * Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
 * only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
 * (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} id @param {bigint} slice @param {bigint} deadline @caps (!io !actors) @returns {[string, (AcrQos__QosReply<R> | null)]} */
function acr_qos__qosAwaitLoop(sched, id, slice, deadline) {
  const __xar_msg = recvTimeout(acr_qos__qosSliceWait(slice, deadline)); // recv-match
  if (__xar_msg === null) {
    if (((deadline >= 0n) && (sysTimeNs() >= deadline))) {
      return cons(sym(":timeout"), null);
    } else if (al_truthy(acr_qos__qosAliveP(sched))) {
      return acr_qos__qosAwaitLoop(sched, id, acr_qos__qosNextSlice(slice), deadline);
    } else {
      return acr_qos__qosAwaitDrain(sched, id);
    }
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosDone")) {
      const s = __xar_m.sched;
      const i = __xar_m.id;
      const l = __xar_m.lane;
      const v = __xar_m.val;
      const w = __xar_m.waitNs;
      const x = __xar_m.runNs;
      if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
        return cons(sym(":ok"), AcrQos__QosDone(s, i, l, v, w, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosFailed")) {
      const s = __xar_m.sched;
      const i = __xar_m.id;
      const l = __xar_m.lane;
      if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
        return cons(sym(":ok"), AcrQos__QosFailed(s, i, l));
      }
    }
    return null;
  }
}

/**
 * Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
 * dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
 * Replies from other schedulers are never taken, even when their ids collide.
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} id @param {bigint} timeoutMs @caps (!io !actors) @returns {(AcrQos__QosReply<R> | null)} */
function acr_qos__qosAwait(sched, id, timeoutMs) {
  return tail(acr_qos__qosAwaitLoop(sched, id, 25n, acr_qos__qosDeadline(timeoutMs)));
}

/** Value of a QosDone reply, or nil. */
// local
/** @template R @param {AcrQos__QosReply<R>} rep @returns {(R | null)} */
function acr_qos__qosReplyVal(rep) {
  const __xar_m = rep;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosDone")) {
    const v = __xar_m.val;
    return v;
  }
  return null;
}

/**
 * After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
 * id can arrive later, so a completion that raced the timeout is collected here instead of leaking
 * into a later qos-await.
 */
// local
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} id @caps (!io !actors) @returns {(R | null)} */
function acr_qos__qosCallAbandon(sched, id) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosCancel(ref, id, me));
  acr_qos__qosCtlWait(sched, ref, 25n);
  const late = tail(acr_qos__qosAwaitDrain(sched, id));
  if ((late === null)) {
    return null;
  } else {
    return acr_qos__qosReplyVal(late);
  }
}

/**
 * Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
 * leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {string} lane @param {A} arg @param {bigint} timeoutMs @caps (!io !actors) @returns {(R | null)} */
function acr_qos__qosCall(sched, lane, arg, timeoutMs) {
  const id = acr_qos__qosSubmit(sched, lane, arg);
  if ((id < 0n)) {
    return null;
  } else {
    const w = acr_qos__qosAwaitLoop(sched, id, 25n, acr_qos__qosDeadline(timeoutMs));
    const rep = tail(w);
    if ((!(rep === null))) {
      return acr_qos__qosReplyVal(rep);
    } else if (al_eq(head(w), sym(":dead"))) {
      return null;
    } else {
      return acr_qos__qosCallAbandon(sched, id);
    }
  }
}

/**
 * Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
 * returns the total worker count, or -1 when the scheduler is gone or stopping.
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {string} lane @param {bigint} count @caps (!io !actors) @returns {bigint} */
function acr_qos__qosSpawnLane(sched, lane, count) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosAddLane(ref, lane, count, me));
  const rep = acr_qos__qosCtlWait(sched, ref, 25n);
  if ((rep === null)) {
    return -1n;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosLaneAck")) {
      const c = __xar_m.count;
      return c;
    }
    return -1n;
  }
}

/**
 * Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
 * t when it was found queued and the target lane had room.
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @param {bigint} id @param {string} lane @caps (!io !actors) @returns {boolean} */
function acr_qos__qosSetPriority(sched, id, lane) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosSetPrio(ref, id, lane, me));
  const rep = acr_qos__qosCtlWait(sched, ref, 25n);
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosPrioAck")) {
      const f = __xar_m.found;
      return f;
    }
    return null;
  }
}

/** Dispatcher telemetry snapshot (an empty map when the scheduler is gone). */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @caps (!io !actors) @returns {AcrQos__QosStats} */
function acr_qos__qosStats(sched) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosStatsReq(ref, me));
  const rep = acr_qos__qosCtlWait(sched, ref, 25n);
  if ((rep === null)) {
    return new Map();
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStatsAck")) {
      const s = __xar_m.stats;
      return s;
    }
    return new Map();
  }
}

/**
 * Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
 * outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
 * every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
 * scheduler was already gone.
 */
/** @template A, R @param {Pid<AcrQos__QosCmd<A, R>>} sched @caps (!io !actors) @returns {boolean} */
function acr_qos__qosSchedStop(sched) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(sched, AcrQos__QosSchedStop(ref, me));
  const rep = acr_qos__qosCtlWait(sched, ref, 25n);
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosStopAck")) {
      const c = __xar_m.clean;
      return c;
    }
    return null;
  }
}

/**
 * Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
 * (releases included), so the guard's final view is exact; over marks a refused overrun.
 */
/** @typedef {{ tag: "AcrQos__QosUsage", used: bigint, peak: bigint, over: boolean }} AcrQos__QosGuardMsg */
/** @param {bigint} used @param {bigint} peak @param {boolean} over @returns {AcrQos__QosGuardMsg} */
function AcrQos__QosUsage(used, peak, over) { return { tag: "AcrQos__QosUsage", used, peak, over }; }

/**
 * Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
 * :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
 * :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
 */
/** @typedef {{ tag: "AcrQos__QosDown", id: string, reason: string, used: bigint, peak: bigint, quota: bigint }} AcrQos__QosNotice */
/** @param {string} id @param {string} reason @param {bigint} used @param {bigint} peak @param {bigint} quota @returns {AcrQos__QosNotice} */
function AcrQos__QosDown(id, reason, used, peak, quota) { return { tag: "AcrQos__QosDown", id, reason, used, peak, quota }; }

/** Guard-to-notifier messages: the usage shadow after each report, then the final notice fields. */
/** @typedef {{ tag: "AcrQos__QosShadow", used: bigint, peak: bigint } | { tag: "AcrQos__QosFinal", reason: string, used: bigint, peak: bigint }} AcrQos__QosNotifyMsg */
/** @param {bigint} used @param {bigint} peak @returns {AcrQos__QosNotifyMsg} */
function AcrQos__QosShadow(used, peak) { return { tag: "AcrQos__QosShadow", used, peak }; }
/** @param {string} reason @param {bigint} used @param {bigint} peak @returns {AcrQos__QosNotifyMsg} */
function AcrQos__QosFinal(reason, used, peak) { return { tag: "AcrQos__QosFinal", reason, used, peak }; }

/**
 * Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
 * (invariant 0 <= used <= quota) and every change is reported to the guard.
 */
class AcrQos__QosMeter {
  constructor(guard, quota, used, peak, charges) {
    this.guard = guard;
    this.quota = quota;
    this.used = used;
    this.peak = peak;
    this.charges = charges;
    Object.freeze(this);
  }
}

/** Start-up handoff from a freshly spawned quota-guarded actor to its creator. */
/** @template M @typedef {{ tag: "AcrQos__QosHandoffMsg", ref: bigint, worker: Pid<M>, guard: Pid<AcrQos__QosGuardMsg> }} AcrQos__QosHandoff */
/** @param {bigint} ref @param {Pid<M>} worker @param {Pid<AcrQos__QosGuardMsg>} guard @template M @returns {AcrQos__QosHandoff<M>} */
function AcrQos__QosHandoffMsg(ref, worker, guard) { return { tag: "AcrQos__QosHandoffMsg", ref, worker, guard }; }

/** Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard. */
/** @template M */
class AcrQos__QosHandle {
  constructor(id, worker, guard) {
    this.id = id;
    this.worker = worker;
    this.guard = guard;
    Object.freeze(this);
  }
}

/** Largest fixnum, the saturation point of usage telemetry. */
// local
/** @returns {bigint} */
function acr_qos__qosFixMax() {
  return 1152921504606846975n;
}

/** Largest of three byte counts. */
// local
/** @param {bigint} a @param {bigint} b @param {bigint} c @returns {bigint} */
function acr_qos__qosMax3(a, b, c) {
  const ab = ((a > b) ? a : b);
  if ((ab > c)) {
    return ab;
  } else {
    return c;
  }
}

/**
 * Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
 * mailbox); a raised send failure never escapes. t once the runtime took the report.
 */
// local
/** @param {Pid<AcrQos__QosGuardMsg>} g @param {bigint} used @param {bigint} peak @param {boolean} over @param {bigint} tries @caps (!actors !try) @returns {boolean} */
function acr_qos__qosReport(g, used, peak, over, tries) {
  if (al_truthy(acr_qos__qosSend(g, AcrQos__QosUsage(used, peak, over)))) {
    return true;
  } else if ((tries <= 0n)) {
    return null;
  } else {
    {
      const __xar_msg = recvTimeout(1n); // recv-match
      if (__xar_msg === null) {
        true;
      } else {
      }
    }
    return acr_qos__qosReport(g, used, peak, over, al_wrap((tries - 1n)));
  }
}

/**
 * Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
 * before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
 * overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
 * catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
 * enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
 * untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
 */
/** @param {AcrQos__QosMeter} m @param {bigint} bytes @caps (!actors !try) @returns {AcrQos__QosMeter} */
function acr_qos__qosCharge(m, bytes) {
  const used0 = acr_qos__qosmeterUsed(m);
  const room = al_wrap((acr_qos__qosmeterQuota(m) - used0));
  if ((bytes < 0n)) {
    throw new Error("qos: negative byte count");
  } else if ((bytes > room)) {
    const sat = (
      (bytes > al_wrap((acr_qos__qosFixMax() - used0)))
        ? acr_qos__qosFixMax()
        : al_wrap((used0 + bytes))
    );
    acr_qos__qosReport(acr_qos__qosmeterGuard(m), sat, sat, true, 5000n);
    throw new Error("heap_quota_exceeded");
  } else {
    const used = al_wrap((used0 + bytes));
    const peak = ((used > acr_qos__qosmeterPeak(m)) ? used : acr_qos__qosmeterPeak(m));
    if ((bytes > 0n)) {
      acr_qos__qosReport(acr_qos__qosmeterGuard(m), used, peak, null, 0n);
    }
    return acr_qos__makeQosmeter(
      acr_qos__qosmeterGuard(m),
      acr_qos__qosmeterQuota(m),
      used,
      peak,
      al_wrap((acr_qos__qosmeterCharges(m) + 1n))
    );
  }
}

/**
 * Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
 * the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
 */
/** @param {AcrQos__QosMeter} m @param {bigint} bytes @caps (!actors !try) @returns {AcrQos__QosMeter} */
function acr_qos__qosRelease(m, bytes) {
  if ((bytes < 0n)) {
    throw new Error("qos: negative byte count");
  } else {
    const used = ((bytes > acr_qos__qosmeterUsed(m)) ? 0n : al_wrap((acr_qos__qosmeterUsed(m) - bytes)));
    if ((used < acr_qos__qosmeterUsed(m))) {
      acr_qos__qosReport(acr_qos__qosmeterGuard(m), used, acr_qos__qosmeterPeak(m), null, 0n);
    }
    return acr_qos__makeQosmeter(
      acr_qos__qosmeterGuard(m),
      acr_qos__qosmeterQuota(m),
      used,
      acr_qos__qosmeterPeak(m),
      acr_qos__qosmeterCharges(m)
    );
  }
}

/**
 * True when charging bytes more would still fit the quota (nil for a negative count, matching
 * qos-charge); overflow-free because it compares against the remaining capacity.
 */
/** @param {AcrQos__QosMeter} m @param {bigint} bytes @returns {boolean} */
function acr_qos__qosCheckQuota(m, bytes) {
  return (
    al_bool((bytes >= 0n)) &&
    al_bool((bytes <= al_wrap((acr_qos__qosmeterQuota(m) - acr_qos__qosmeterUsed(m)))))
  );
}

/** Meter telemetry: "used", "peak", "quota", "remaining", "charges". */
/** @param {AcrQos__QosMeter} m @returns {ReadonlyMap<string, bigint>} */
function acr_qos__qosQuotaStats(m) {
  return mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "used", acr_qos__qosmeterUsed(m)), "peak", acr_qos__qosmeterPeak(m)), "quota", acr_qos__qosmeterQuota(m)), "remaining", al_wrap((acr_qos__qosmeterQuota(m) - acr_qos__qosmeterUsed(m)))), "charges", acr_qos__qosmeterCharges(m));
}

/** Map a local exit reason onto the notice reason vocabulary. */
// local
/** @param {string} why @param {boolean} over @returns {string} */
function acr_qos__qosDownReason(why, over) {
  if (al_truthy(over)) {
    return sym(":heap_quota_exceeded");
  } else if (al_eq(why, sym("normal"))) {
    return sym(":normal");
  } else {
    return sym(":error");
  }
}

/**
 * Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
 * which delivers it, so the notice still goes out exactly once if this guard dies right after.
 */
// local
/** @template M @param {Pid<M>} w @param {bigint} quota @param {Pid<AcrQos__QosNotifyMsg>} nt @param {bigint} used @param {bigint} peak @param {boolean} over @param {string} why @caps (!actors !try) @returns {string} */
function acr_qos__qosGuardFinal(w, quota, nt, used, peak, over, why) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    acr_qos__qosSend(nt, AcrQos__QosFinal((al_truthy(over) ? sym(":heap_quota_exceeded") : why), used, peak));
    return sym("done");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosUsage")) {
      const u = __xar_m.used;
      const p = __xar_m.peak;
      const o = __xar_m.over;
      return acr_qos__qosGuardFinal(w, quota, nt, u, acr_qos__qosMax3(peak, p, u), (al_truthy(over) ? over : (al_truthy(o) ? o : al_bool((u > quota)))), why);
    }
    return null;
  }
}

/**
 * Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
 * (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
 * liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
 */
// local
/** @template M @param {Pid<M>} w @param {bigint} quota @param {Pid<AcrQos__QosNotifyMsg>} nt @param {bigint} used @param {bigint} peak @param {boolean} over @caps (!io !actors !try) @returns {string} */
function acr_qos__qosGuardLoop(w, quota, nt, used, peak, over) {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    if (al_truthy(acr_qos__qosAliveP(w))) {
      return acr_qos__qosGuardLoop(w, quota, nt, used, peak, over);
    } else {
      return acr_qos__qosGuardFinal(w, quota, nt, used, peak, over, sym(":unknown"));
    }
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosUsage")) {
      const u = __xar_m.used;
      const p = __xar_m.peak;
      const o = __xar_m.over;
      const nowOver = (al_truthy(over) ? over : (al_truthy(o) ? o : al_bool((u > quota))));
      const pk = acr_qos__qosMax3(peak, p, u);
      if ((al_truthy(nowOver) && (!al_truthy(over)))) {
        sup.exitActor(w, sym("kill"));
      }
      acr_qos__qosSend(nt, AcrQos__QosShadow(u, pk));
      return acr_qos__qosGuardLoop(w, quota, nt, u, pk, nowOver);
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const p = head(tail(__xar_m));
      const why = head(tail(tail(__xar_m)));
      if ((al_truthy(pidp(p)) && al_equal(p, w))) {
        return acr_qos__qosGuardFinal(w, quota, nt, used, peak, over, acr_qos__qosDownReason((symbolp(why) ? why : sym("error")), null));
      }
    }
    return acr_qos__qosGuardLoop(w, quota, nt, used, peak, over);
  }
}

/**
 * Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
 * final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
 * the guarded actor, which could otherwise keep running without a quota.
 */
// local
/** @template M @param {string} id @param {Pid<M>} w @param {Pid<AcrQos__QosGuardMsg>} g @param {bigint} quota @param {Pid<AcrQos__QosNotice>} supPid @param {bigint} used @param {bigint} peak @param {boolean} wDead @caps (!actors !try) @returns {string} */
function acr_qos__qosNotifyLoop(id, w, g, quota, supPid, used, peak, wDead) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosShadow")) {
    const u = __xar_msg.used;
    const p = __xar_msg.peak;
    return acr_qos__qosNotifyLoop(id, w, g, quota, supPid, u, p, wDead);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosFinal")) {
    const why = __xar_msg.reason;
    const u = __xar_msg.used;
    const p = __xar_msg.peak;
    acr_qos__qosSend(supPid, AcrQos__QosDown(id, why, u, p, quota));
    return sym("done");
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const q = head(tail(__xar_msg));
    if ((al_truthy(pidp(q)) && al_equal(q, w))) {
      return acr_qos__qosNotifyLoop(id, w, g, quota, supPid, used, peak, true);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const q = head(tail(__xar_msg));
    if ((al_truthy(pidp(q)) && al_equal(q, g))) {
      sup.exitActor(w, sym("kill"));
      if (al_truthy(wDead)) {
        true;
      } else {
        const __xar_msg_2 = recvTimeout(5000n); // recv-match
        if (__xar_msg_2 === null) {
          true;
        } else {
          const __xar_m = __xar_msg_2[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((q2) => (al_truthy(pidp(q2)) && al_equal(q2, w)))(head(tail(__xar_m))))) {
            const q2 = head(tail(__xar_m));
            true;
          }
        }
      }
      acr_qos__qosSend(supPid, AcrQos__QosDown(id, sym(":guard_down"), used, peak, quota));
      return sym("guard-down");
    }
  }
  return acr_qos__qosNotifyLoop(id, w, g, quota, supPid, used, peak, wDead);
}

/**
 * Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
 * hidden notifier, then release the actor's start gate.
 */
// local
/** @template M @param {string} id @param {Pid<M>} w @param {Pid<AcrQos__QosGuardMsg>} gate @param {bigint} quota @param {Pid<AcrQos__QosNotice>} supPid @caps (!io !actors !try) @returns {string} */
function acr_qos__qosGuardStart(id, w, gate, quota, supPid) {
  sup.trapExit(true);
  sup.link(w);
  const g = self();
  const nt = spawn(
    (() => {
      sup.trapExit(true);
      sup.link(g);
      monitor(w);
      return acr_qos__qosNotifyLoop(id, w, g, quota, supPid, 0n, 0n, null);
    }),
    null
  );
  acr_qos__qosSend(gate, AcrQos__QosUsage(0n, 0n, null));
  return acr_qos__qosGuardLoop(w, quota, nt, 0n, 0n, null);
}

/**
 * Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
 * else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
 * receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
 * crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
 */
/** @template M, R @param {Pid<AcrQos__QosNotice>} supPid @param {string} id @param {bigint} quota @param {((a0: AcrQos__QosMeter) => R)} body @caps (!io !fs-ro !actors !try !e) @returns {AcrQos__QosHandle<M>} */
function acr_qos__qosSpawnQuota(supPid, id, quota, body) {
  const qkb = ((quota > 0n) ? 0n : acr_qos__qosconfigHeapQuotaKb(acr_qos__qosConfig()));
  const q = ((quota > 0n) ? quota : ((qkb > 0n) ? al_wrap((qkb * 1024n)) : 67108864n));
  const ref = acr_qos__qosFreshRef();
  const me = self();
  const w0 = spawn(
    (() => {
      const wg = self();
      const wm = self();
      const g = spawn(
        (() => {
          return acr_qos__qosGuardStart(id, wm, wg, q, supPid);
        }),
        null
      );
      {
        const __xar_msg = recvTimeout(10000n); // recv-match
        if (__xar_msg === null) {
          throw new Error("qos-spawn-quota: guard failed to start");
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosUsage")) {
            true;
          }
        }
      }
      send(me, AcrQos__QosHandoffMsg(ref, wm, g));
      return body(acr_qos__makeQosmeter(g, q, 0n, 0n, 0n));
    }),
    null
  );
  const __xar_msg = recvTimeout(10000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("qos-spawn-quota: actor failed to start");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosHandoffMsg")) {
      const r2 = __xar_m.ref;
      const w = __xar_m.worker;
      const g = __xar_m.guard;
      if (((r2 === ref) && al_equal(w, w0))) {
        return acr_qos__makeQoshandle(id, w, g);
      }
    }
    return null;
  }
}

/** Outcome of a send attempt. */
/** @typedef {{ tag: "AcrQos__QosAccepted", depth: bigint } | { tag: "AcrQos__QosFull", depth: bigint } | { tag: "AcrQos__QosTimedOut" } | { tag: "AcrQos__QosDeadConsumer" } | { tag: "AcrQos__QosClosed" }} AcrQos__QosSendResult */
/** @param {bigint} depth @returns {AcrQos__QosSendResult} */
function AcrQos__QosAccepted(depth) { return { tag: "AcrQos__QosAccepted", depth }; }
/** @param {bigint} depth @returns {AcrQos__QosSendResult} */
function AcrQos__QosFull(depth) { return { tag: "AcrQos__QosFull", depth }; }
/** @returns {AcrQos__QosSendResult} */
function AcrQos__QosTimedOut() { return { tag: "AcrQos__QosTimedOut" }; }
/** @returns {AcrQos__QosSendResult} */
function AcrQos__QosDeadConsumer() { return { tag: "AcrQos__QosDeadConsumer" }; }
/** @returns {AcrQos__QosSendResult} */
function AcrQos__QosClosed() { return { tag: "AcrQos__QosClosed" }; }

/** Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer). */
/** @template V @typedef {{ tag: "AcrQos__QosGot", val: V } | { tag: "AcrQos__QosEmpty" } | { tag: "AcrQos__QosRecvTimedOut" } | { tag: "AcrQos__QosRecvClosed" } | { tag: "AcrQos__QosRecvDenied" }} AcrQos__QosRecvResult */
/** @param {V} val @template V @returns {AcrQos__QosRecvResult<V>} */
function AcrQos__QosGot(val) { return { tag: "AcrQos__QosGot", val }; }
/** @template V @returns {AcrQos__QosRecvResult<V>} */
function AcrQos__QosEmpty() { return { tag: "AcrQos__QosEmpty" }; }
/** @template V @returns {AcrQos__QosRecvResult<V>} */
function AcrQos__QosRecvTimedOut() { return { tag: "AcrQos__QosRecvTimedOut" }; }
/** @template V @returns {AcrQos__QosRecvResult<V>} */
function AcrQos__QosRecvClosed() { return { tag: "AcrQos__QosRecvClosed" }; }
/** @template V @returns {AcrQos__QosRecvResult<V>} */
function AcrQos__QosRecvDenied() { return { tag: "AcrQos__QosRecvDenied" }; }

/**
 * Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
 * "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
 * "pruned", "denied", "bind_rejected", "dead", "closed".
 */
/** @typedef {ReadonlyMap<string, bigint>} AcrQos__QosChanStats */

/**
 * Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
 * QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
 * could send can be delivered; QosRItem carries the other receive outcomes.
 */
/** @template V @typedef {{ tag: "AcrQos__QosRSent", ref: bigint, res: AcrQos__QosSendResult } | { tag: "AcrQos__QosRGot", ref: bigint, val: V } | { tag: "AcrQos__QosRCancelAck", ref: bigint, canceled: boolean } | { tag: "AcrQos__QosRItem", ref: bigint, res: AcrQos__QosRecvResult<V> } | { tag: "AcrQos__QosRStats", ref: bigint, stats: AcrQos__QosChanStats } | { tag: "AcrQos__QosRBind", ref: bigint, ok: boolean } | { tag: "AcrQos__QosRAck", ref: bigint }} AcrQos__QosChanReply */
/** @param {bigint} ref @param {AcrQos__QosSendResult} res @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRSent(ref, res) { return { tag: "AcrQos__QosRSent", ref, res }; }
/** @param {bigint} ref @param {V} val @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRGot(ref, val) { return { tag: "AcrQos__QosRGot", ref, val }; }
/** @param {bigint} ref @param {boolean} canceled @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRCancelAck(ref, canceled) { return { tag: "AcrQos__QosRCancelAck", ref, canceled }; }
/** @param {bigint} ref @param {AcrQos__QosRecvResult<V>} res @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRItem(ref, res) { return { tag: "AcrQos__QosRItem", ref, res }; }
/** @param {bigint} ref @param {AcrQos__QosChanStats} stats @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRStats(ref, stats) { return { tag: "AcrQos__QosRStats", ref, stats }; }
/** @param {bigint} ref @param {boolean} ok @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRBind(ref, ok) { return { tag: "AcrQos__QosRBind", ref, ok }; }
/** @param {bigint} ref @template V @returns {AcrQos__QosChanReply<V>} */
function AcrQos__QosRAck(ref) { return { tag: "AcrQos__QosRAck", ref }; }

/** Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to). */
/** @template V @typedef {{ tag: "AcrQos__QosPut", ref: bigint, val: V, block: boolean, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosPutCancel", ref: bigint, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosTake", ref: bigint, block: boolean, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosTakeCancel", ref: bigint, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosBind", ref: bigint, consumer: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosCStats", ref: bigint, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosCClose", ref: bigint, replyTo: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosWatchDown", who: Pid<AcrQos__QosChanReply<V>> }} AcrQos__QosChanCmd */
/** @param {bigint} ref @param {V} val @param {boolean} block @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosPut(ref, val, block, replyTo) { return { tag: "AcrQos__QosPut", ref, val, block, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosPutCancel(ref, replyTo) { return { tag: "AcrQos__QosPutCancel", ref, replyTo }; }
/** @param {bigint} ref @param {boolean} block @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosTake(ref, block, replyTo) { return { tag: "AcrQos__QosTake", ref, block, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosTakeCancel(ref, replyTo) { return { tag: "AcrQos__QosTakeCancel", ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} consumer @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosBind(ref, consumer) { return { tag: "AcrQos__QosBind", ref, consumer }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosCStats(ref, replyTo) { return { tag: "AcrQos__QosCStats", ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} replyTo @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosCClose(ref, replyTo) { return { tag: "AcrQos__QosCClose", ref, replyTo }; }
/** @param {Pid<AcrQos__QosChanReply<V>>} who @template V @returns {AcrQos__QosChanCmd<V>} */
function AcrQos__QosWatchDown(who) { return { tag: "AcrQos__QosWatchDown", who }; }

/** Commands for a channel's death watcher (reference-counted links to parked producers and the consumer). */
/** @template V @typedef {{ tag: "AcrQos__QosWatch", who: Pid<AcrQos__QosChanReply<V>> } | { tag: "AcrQos__QosUnwatch", who: Pid<AcrQos__QosChanReply<V>> }} AcrQos__QosWatchCmd */
/** @param {Pid<AcrQos__QosChanReply<V>>} who @template V @returns {AcrQos__QosWatchCmd<V>} */
function AcrQos__QosWatch(who) { return { tag: "AcrQos__QosWatch", who }; }
/** @param {Pid<AcrQos__QosChanReply<V>>} who @template V @returns {AcrQos__QosWatchCmd<V>} */
function AcrQos__QosUnwatch(who) { return { tag: "AcrQos__QosUnwatch", who }; }

/** A blocked producer waiting for the depth to fall to the low watermark. */
/** @template V */
class AcrQos__QosParked {
  constructor(ref, val, replyTo) {
    this.ref = ref;
    this.val = val;
    this.replyTo = replyTo;
    Object.freeze(this);
  }
}

/** The bound consumer's blocked take. */
/** @template V */
class AcrQos__QosWaiter {
  constructor(ref, replyTo) {
    this.ref = ref;
    this.replyTo = replyTo;
    Object.freeze(this);
  }
}

/**
 * Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
 * consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
 */
/** @template V */
class AcrQos__QosChanSt {
  constructor(front, back, depth, high, low, bp, pfront, pback, npark, waiter, consumer, watcher, dead, closed, ctr) {
    this.front = front;
    this.back = back;
    this.depth = depth;
    this.high = high;
    this.low = low;
    this.bp = bp;
    this.pfront = pfront;
    this.pback = pback;
    this.npark = npark;
    this.waiter = waiter;
    this.consumer = consumer;
    this.watcher = watcher;
    this.dead = dead;
    this.closed = closed;
    this.ctr = ctr;
    Object.freeze(this);
  }
}

/** Replace the item FIFO and depth, tracking the depth high-water mark. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {readonly V[]} front @param {readonly V[]} back @param {bigint} depth @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsItems(st, front, back, depth) {
  return acr_qos__makeQoschanst(
    front,
    back,
    depth,
    acr_qos__qoschanstHigh(st),
    acr_qos__qoschanstLow(st),
    acr_qos__qoschanstBp(st),
    acr_qos__qoschanstPfront(st),
    acr_qos__qoschanstPback(st),
    acr_qos__qoschanstNpark(st),
    acr_qos__qoschanstWaiter(st),
    acr_qos__qoschanstConsumer(st),
    acr_qos__qoschanstWatcher(st),
    acr_qos__qoschanstDead(st),
    acr_qos__qoschanstClosed(st),
    acr_qos__qosRaise(acr_qos__qoschanstCtr(st), "max_depth", depth)
  );
}

/** Replace the back-pressure flag and counters. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {boolean} bp @param {ReadonlyMap<string, bigint>} ctr @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsFlow(st, bp, ctr) {
  return acr_qos__makeQoschanst(
    acr_qos__qoschanstFront(st),
    acr_qos__qoschanstBack(st),
    acr_qos__qoschanstDepth(st),
    acr_qos__qoschanstHigh(st),
    acr_qos__qoschanstLow(st),
    bp,
    acr_qos__qoschanstPfront(st),
    acr_qos__qoschanstPback(st),
    acr_qos__qoschanstNpark(st),
    acr_qos__qoschanstWaiter(st),
    acr_qos__qoschanstConsumer(st),
    acr_qos__qoschanstWatcher(st),
    acr_qos__qoschanstDead(st),
    acr_qos__qoschanstClosed(st),
    ctr
  );
}

/** Replace the parked-producer FIFO. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {readonly AcrQos__QosParked<V>[]} pf @param {readonly AcrQos__QosParked<V>[]} pb @param {bigint} n @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsPark(st, pf, pb, n) {
  return acr_qos__makeQoschanst(
    acr_qos__qoschanstFront(st),
    acr_qos__qoschanstBack(st),
    acr_qos__qoschanstDepth(st),
    acr_qos__qoschanstHigh(st),
    acr_qos__qoschanstLow(st),
    acr_qos__qoschanstBp(st),
    pf,
    pb,
    n,
    acr_qos__qoschanstWaiter(st),
    acr_qos__qoschanstConsumer(st),
    acr_qos__qoschanstWatcher(st),
    acr_qos__qoschanstDead(st),
    acr_qos__qoschanstClosed(st),
    acr_qos__qoschanstCtr(st)
  );
}

/** Replace the consumer's blocked take. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {(AcrQos__QosWaiter<V> | null)} w @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsWait(st, w) {
  return acr_qos__makeQoschanst(
    acr_qos__qoschanstFront(st),
    acr_qos__qoschanstBack(st),
    acr_qos__qoschanstDepth(st),
    acr_qos__qoschanstHigh(st),
    acr_qos__qoschanstLow(st),
    acr_qos__qoschanstBp(st),
    acr_qos__qoschanstPfront(st),
    acr_qos__qoschanstPback(st),
    acr_qos__qoschanstNpark(st),
    w,
    acr_qos__qoschanstConsumer(st),
    acr_qos__qoschanstWatcher(st),
    acr_qos__qoschanstDead(st),
    acr_qos__qoschanstClosed(st),
    acr_qos__qoschanstCtr(st)
  );
}

/** Replace the bound consumer and terminal flags. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {(Pid<AcrQos__QosChanReply<V>> | null)} consumer @param {boolean} dead @param {boolean} closed @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsTerm(st, consumer, dead, closed) {
  return acr_qos__makeQoschanst(
    acr_qos__qoschanstFront(st),
    acr_qos__qoschanstBack(st),
    acr_qos__qoschanstDepth(st),
    acr_qos__qoschanstHigh(st),
    acr_qos__qoschanstLow(st),
    acr_qos__qoschanstBp(st),
    acr_qos__qoschanstPfront(st),
    acr_qos__qoschanstPback(st),
    acr_qos__qoschanstNpark(st),
    acr_qos__qoschanstWaiter(st),
    consumer,
    acr_qos__qoschanstWatcher(st),
    dead,
    closed,
    acr_qos__qoschanstCtr(st)
  );
}

/** Bump one broker counter by delta. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {string} k @param {bigint} delta @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsBump(st, k, delta) {
  return acr_qos__qosCsFlow(st, acr_qos__qoschanstBp(st), acr_qos__qosBump(acr_qos__qoschanstCtr(st), k, delta));
}

/** All parked producers in FIFO order. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @returns {readonly AcrQos__QosParked<V>[]} */
function acr_qos__qosCsParked(st) {
  return append(acr_qos__qoschanstPfront(st), reverse(acr_qos__qoschanstPback(st)));
}

/** Append one item, engaging back-pressure when the depth reaches the high watermark. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {V} x @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsEnqueue(st, x) {
  const d = al_wrap((acr_qos__qoschanstDepth(st) + 1n));
  const st1 = acr_qos__qosCsItems(st, acr_qos__qoschanstFront(st), cons(x, acr_qos__qoschanstBack(st)), d);
  const engage = (
    al_bool((!al_truthy(acr_qos__qoschanstBp(st1)))) &&
    al_bool((d >= acr_qos__qoschanstHigh(st1)))
  );
  return acr_qos__qosCsFlow(st1, al_or(acr_qos__qoschanstBp(st1), () => engage), acr_qos__qosBump((
    al_truthy(engage)
      ? acr_qos__qosBump(acr_qos__qoschanstCtr(st1), "bp_episodes", 1n)
      : acr_qos__qoschanstCtr(st1)
  ), "sent", 1n));
}

/**
 * Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
 * so an accepted item is never lost).
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {V} x @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsOffer(st, x) {
  const w = acr_qos__qoschanstWaiter(st);
  if ((w === null)) {
    return acr_qos__qosCsEnqueue(st, x);
  } else if (al_truthy(acr_qos__qosSend(acr_qos__qoswaiterReplyTo(w), AcrQos__QosRGot(acr_qos__qoswaiterRef(w), x)))) {
    return acr_qos__qosCsBump(acr_qos__qosCsBump(acr_qos__qosCsWait(st, null), "sent", 1n), "received", 1n);
  } else {
    return acr_qos__qosCsEnqueue(acr_qos__qosCsWait(st, null), x);
  }
}

/** Admit parked producers in FIFO order while back-pressure is released, releasing their watch. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsAdmit(st) {
  const pf0 = acr_qos__qoschanstPfront(st);
  const pf = ((pf0 === null) ? reverse(acr_qos__qoschanstPback(st)) : pf0);
  const pb = ((pf0 === null) ? null : acr_qos__qoschanstPback(st));
  if (((pf === null) || al_truthy(acr_qos__qoschanstBp(st)))) {
    return st;
  } else {
    const p = head(pf);
    const st1 = acr_qos__qosCsOffer(acr_qos__qosCsPark(st, tail(pf), pb, al_wrap((acr_qos__qoschanstNpark(st) - 1n))), acr_qos__qosparkedVal(p));
    acr_qos__qosSend(acr_qos__qosparkedReplyTo(p), AcrQos__QosRSent(acr_qos__qosparkedRef(p), AcrQos__QosAccepted(acr_qos__qoschanstDepth(st1))));
    acr_qos__qosSend(acr_qos__qoschanstWatcher(st), AcrQos__QosUnwatch(acr_qos__qosparkedReplyTo(p)));
    return acr_qos__qosCsAdmit(st1);
  }
}

/** Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsNorm(st) {
  if (((acr_qos__qoschanstFront(st) === null) && (!(acr_qos__qoschanstBack(st) === null)))) {
    return acr_qos__qosCsItems(st, reverse(acr_qos__qoschanstBack(st)), null, acr_qos__qoschanstDepth(st));
  } else {
    return st;
  }
}

/**
 * Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
 * nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @caps (!actors !try) @returns {[readonly V[], AcrQos__QosChanSt<V>]} */
function acr_qos__qosCsPop(st) {
  const front0 = acr_qos__qoschanstFront(st);
  const front = ((front0 === null) ? reverse(acr_qos__qoschanstBack(st)) : front0);
  const back = ((front0 === null) ? null : acr_qos__qoschanstBack(st));
  if ((front === null)) {
    return cons(null, st);
  } else {
    const d = al_wrap((acr_qos__qoschanstDepth(st) - 1n));
    const st1 = acr_qos__qosCsItems(st, tail(front), back, d);
    const release = (al_truthy(acr_qos__qoschanstBp(st1)) ? al_bool((d <= acr_qos__qoschanstLow(st1))) : null);
    const st2 = acr_qos__qosCsFlow(st1, (al_truthy(acr_qos__qoschanstBp(st1)) ? al_bool((!al_truthy(release))) : null), acr_qos__qosBump(acr_qos__qoschanstCtr(st1), "received", 1n));
    return cons([head(front)], (al_truthy(release) ? acr_qos__qosCsAdmit(st2) : st2));
  }
}

/** Wake every parked producer with res and release its watch, returning how many were woken. */
// local
/** @template V @param {readonly AcrQos__QosParked<V>[]} ps @param {AcrQos__QosSendResult} res @param {Pid<AcrQos__QosWatchCmd<V>>} watcher @param {bigint} n @caps (!actors !try) @returns {bigint} */
function acr_qos__qosWakeParked(ps, res, watcher, n) {
  if ((ps === null)) {
    return n;
  } else {
    acr_qos__qosSend(acr_qos__qosparkedReplyTo(head(ps)), AcrQos__QosRSent(acr_qos__qosparkedRef(head(ps)), res));
    acr_qos__qosSend(watcher, AcrQos__QosUnwatch(acr_qos__qosparkedReplyTo(head(ps))));
    return acr_qos__qosWakeParked(tail(ps), res, watcher, al_wrap((n + 1n)));
  }
}

/** Wake the consumer's blocked take, if any, with res. */
// local
/** @template V @param {(AcrQos__QosWaiter<V> | null)} w @param {AcrQos__QosRecvResult<V>} res @caps (!actors !try) @returns {boolean} */
function acr_qos__qosWakeWaiter(w, res) {
  if ((w === null)) {
    return null;
  } else {
    acr_qos__qosSend(acr_qos__qoswaiterReplyTo(w), AcrQos__QosRItem(acr_qos__qoswaiterRef(w), res));
    return true;
  }
}

/** Remove the parked producer matching (ref, from), returning (pair found new-list). */
// local
/** @template V @param {readonly AcrQos__QosParked<V>[]} ps @param {bigint} ref @param {Pid<AcrQos__QosChanReply<V>>} from @param {readonly AcrQos__QosParked<V>[]} pre @returns {[boolean, readonly AcrQos__QosParked<V>[]]} */
function acr_qos__qosUnpark(ps, ref, from, pre) {
  if ((ps === null)) {
    return cons(null, reverse(pre));
  } else if (((acr_qos__qosparkedRef(head(ps)) === ref) &&
    al_equal(acr_qos__qosparkedReplyTo(head(ps)), from))) {
    return cons(true, append(reverse(pre), tail(ps)));
  } else {
    return acr_qos__qosUnpark(tail(ps), ref, from, cons(head(ps), pre));
  }
}

/** Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list). */
// local
/** @template V @param {readonly AcrQos__QosParked<V>[]} ps @param {Pid<AcrQos__QosChanReply<V>>} who @param {bigint} n @param {readonly AcrQos__QosParked<V>[]} acc @returns {[bigint, readonly AcrQos__QosParked<V>[]]} */
function acr_qos__qosPrune(ps, who, n, acc) {
  if ((ps === null)) {
    return cons(n, reverse(acc));
  } else if (al_equal(acr_qos__qosparkedReplyTo(head(ps)), who)) {
    return acr_qos__qosPrune(tail(ps), who, al_wrap((n + 1n)), acc);
  } else {
    return acr_qos__qosPrune(tail(ps), who, n, cons(head(ps), acc));
  }
}

/** Bind c as the consumer and watch it so its death wakes blocked producers. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {Pid<AcrQos__QosChanReply<V>>} c @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsBind(st, c) {
  acr_qos__qosSend(acr_qos__qoschanstWatcher(st), AcrQos__QosWatch(c));
  return acr_qos__qosCsTerm(st, c, acr_qos__qoschanstDead(st), acr_qos__qoschanstClosed(st));
}

/** Telemetry snapshot of a broker. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @returns {AcrQos__QosChanStats} */
function acr_qos__qosCsSnapshot(st) {
  return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(acr_qos__qoschanstCtr(st), "depth", acr_qos__qoschanstDepth(st)), "high", acr_qos__qoschanstHigh(st)), "low", acr_qos__qoschanstLow(st)), "backpressure", (al_truthy(acr_qos__qoschanstBp(st)) ? 1n : 0n)), "blocked", acr_qos__qoschanstNpark(st)), "waiting", ((acr_qos__qoschanstWaiter(st) === null) ? 0n : 1n)), "dead", (al_truthy(acr_qos__qoschanstDead(st)) ? 1n : 0n)), "closed", (al_truthy(acr_qos__qoschanstClosed(st)) ? 1n : 0n));
}

/**
 * Answer one put request according to the channel state; a blocking put that must wait is parked
 * and its producer watched, so a producer that dies while parked is pruned.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {bigint} ref @param {V} x @param {boolean} block @param {Pid<AcrQos__QosChanReply<V>>} from @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsPut(st, ref, x, block, from) {
  if (al_truthy(acr_qos__qoschanstClosed(st))) {
    acr_qos__qosSend(from, AcrQos__QosRSent(ref, AcrQos__QosClosed()));
    return st;
  } else if (al_truthy(acr_qos__qoschanstDead(st))) {
    acr_qos__qosSend(from, AcrQos__QosRSent(ref, AcrQos__QosDeadConsumer()));
    return st;
  } else if ((!al_truthy(acr_qos__qoschanstBp(st)))) {
    const st1 = acr_qos__qosCsOffer(st, x);
    acr_qos__qosSend(from, AcrQos__QosRSent(ref, AcrQos__QosAccepted(acr_qos__qoschanstDepth(st1))));
    return st1;
  } else if (al_truthy(block)) {
    acr_qos__qosSend(acr_qos__qoschanstWatcher(st), AcrQos__QosWatch(from));
    return acr_qos__qosCsPark(st, acr_qos__qoschanstPfront(st), cons(acr_qos__makeQosparked(ref, x, from), acr_qos__qoschanstPback(st)), al_wrap((acr_qos__qoschanstNpark(st) + 1n)));
  } else {
    acr_qos__qosSend(from, AcrQos__QosRSent(ref, AcrQos__QosFull(acr_qos__qoschanstDepth(st))));
    return acr_qos__qosCsBump(st, "full", 1n);
  }
}

/**
 * Answer one take request. Only the bound consumer may take (the first taker binds when nobody
 * is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
 * The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st0 @param {bigint} ref @param {boolean} block @param {Pid<AcrQos__QosChanReply<V>>} from @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsTake(st0, ref, block, from) {
  const c = acr_qos__qoschanstConsumer(st0);
  if (al_truthy(acr_qos__qoschanstDead(st0))) {
    acr_qos__qosSend(from, AcrQos__QosRItem(ref, AcrQos__QosRecvClosed()));
    return st0;
  } else if (((!(c === null)) && (!(al_equal(c, from))))) {
    acr_qos__qosSend(from, AcrQos__QosRItem(ref, AcrQos__QosRecvDenied()));
    return acr_qos__qosCsBump(st0, "denied", 1n);
  } else {
    const st = acr_qos__qosCsNorm((
      ((c === null) && (!al_truthy(acr_qos__qoschanstClosed(st0))))
        ? acr_qos__qosCsBind(st0, from)
        : st0
    ));
    const front = acr_qos__qoschanstFront(st);
    if ((!(front === null))) {
      if (al_truthy(acr_qos__qosSend(from, AcrQos__QosRGot(ref, head(front))))) {
        return tail(acr_qos__qosCsPop(st));
      } else {
        return st;
      }
    } else if (al_truthy(acr_qos__qoschanstClosed(st))) {
      acr_qos__qosSend(from, AcrQos__QosRItem(ref, AcrQos__QosRecvClosed()));
      return st;
    } else if (al_truthy(block)) {
      return acr_qos__qosCsWait(st, acr_qos__makeQoswaiter(ref, from));
    } else {
      acr_qos__qosSend(from, AcrQos__QosRItem(ref, AcrQos__QosEmpty()));
      return st;
    }
  }
}

/**
 * React to a watched actor's death: the consumer's death drops queued items and wakes parked
 * producers with QosDeadConsumer; a dead producer's parked puts are pruned.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @param {Pid<AcrQos__QosChanReply<V>>} who @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsDown(st, who) {
  const c = acr_qos__qoschanstConsumer(st);
  if (((!(c === null)) && al_equal(c, who) && (!al_truthy(acr_qos__qoschanstDead(st))))) {
    const n = acr_qos__qosWakeParked(acr_qos__qosCsParked(st), AcrQos__QosDeadConsumer(), acr_qos__qoschanstWatcher(st), 0n);
    const ctr = acr_qos__qosBump(acr_qos__qosBump(acr_qos__qoschanstCtr(st), "dead_wakes", n), "dropped", acr_qos__qoschanstDepth(st));
    const st1 = acr_qos__qosCsWait(acr_qos__qosCsPark(acr_qos__qosCsItems(st, null, null, 0n), null, null, 0n), null);
    return acr_qos__qosCsTerm(acr_qos__qosCsFlow(st1, null, ctr), c, true, acr_qos__qoschanstClosed(st1));
  } else {
    const pr = acr_qos__qosPrune(acr_qos__qosCsParked(st), who, 0n, null);
    if ((head(pr) === 0n)) {
      return st;
    } else {
      return acr_qos__qosCsBump(acr_qos__qosCsPark(st, tail(pr), null, al_wrap((acr_qos__qoschanstNpark(st) - head(pr)))), "pruned", head(pr));
    }
  }
}

/**
 * Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
 * stay receivable and the broker exits once the FIFO is empty.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @caps (!actors !try) @returns {AcrQos__QosChanSt<V>} */
function acr_qos__qosCsClose(st) {
  acr_qos__qosWakeParked(acr_qos__qosCsParked(st), AcrQos__QosClosed(), acr_qos__qoschanstWatcher(st), 0n);
  acr_qos__qosWakeWaiter(acr_qos__qoschanstWaiter(st), AcrQos__QosRecvClosed());
  return acr_qos__qosCsTerm(acr_qos__qosCsWait(acr_qos__qosCsPark(st, null, null, 0n), null), acr_qos__qoschanstConsumer(st), acr_qos__qoschanstDead(st), true);
}

/**
 * Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
 * once the channel is closed and drained.
 */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @caps (!actors !try) @returns {string} */
function acr_qos__qosChanNext(st) {
  if ((al_truthy(acr_qos__qoschanstClosed(st)) && (acr_qos__qoschanstDepth(st) === 0n))) {
    return sym("closed");
  } else {
    return acr_qos__qosChanLoop(st);
  }
}

/** Broker recv-match TCO loop. */
// local
/** @template V @param {AcrQos__QosChanSt<V>} st @caps (!actors !try) @returns {string} */
function acr_qos__qosChanLoop(st) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosPut")) {
    const ref = __xar_msg.ref;
    const x = __xar_msg.val;
    const block = __xar_msg.block;
    const from = __xar_msg.replyTo;
    return acr_qos__qosChanNext(acr_qos__qosCsPut(st, ref, x, block, from));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosPutCancel")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const hit = acr_qos__qosUnpark(acr_qos__qosCsParked(st), ref, from, null);
    acr_qos__qosSend(from, AcrQos__QosRCancelAck(ref, head(hit)));
    if (al_truthy(head(hit))) {
      acr_qos__qosSend(acr_qos__qoschanstWatcher(st), AcrQos__QosUnwatch(from));
      return acr_qos__qosChanNext(acr_qos__qosCsBump(acr_qos__qosCsPark(st, tail(hit), null, al_wrap((acr_qos__qoschanstNpark(st) - 1n))), "timeouts", 1n));
    } else {
      return acr_qos__qosChanNext(st);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosTake")) {
    const ref = __xar_msg.ref;
    const block = __xar_msg.block;
    const from = __xar_msg.replyTo;
    return acr_qos__qosChanNext(acr_qos__qosCsTake(st, ref, block, from));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosTakeCancel")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const w = acr_qos__qoschanstWaiter(st);
    const hit = (
      al_bool((!(w === null))) &&
      (al_bool((acr_qos__qoswaiterRef(w) === ref)) && al_equal(acr_qos__qoswaiterReplyTo(w), from))
    );
    acr_qos__qosSend(from, AcrQos__QosRCancelAck(ref, hit));
    return acr_qos__qosChanNext((al_truthy(hit) ? acr_qos__qosCsBump(acr_qos__qosCsWait(st, null), "timeouts", 1n) : st));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosBind")) {
    const ref = __xar_msg.ref;
    const c = __xar_msg.consumer;
    const cur = acr_qos__qoschanstConsumer(st);
    if ((al_truthy(acr_qos__qoschanstDead(st)) || al_truthy(acr_qos__qoschanstClosed(st)))) {
      acr_qos__qosSend(c, AcrQos__QosRBind(ref, null));
      return acr_qos__qosChanNext(st);
    } else if ((cur === null)) {
      acr_qos__qosSend(c, AcrQos__QosRBind(ref, true));
      return acr_qos__qosChanNext(acr_qos__qosCsBind(st, c));
    } else if (al_equal(cur, c)) {
      acr_qos__qosSend(c, AcrQos__QosRBind(ref, true));
      return acr_qos__qosChanNext(st);
    } else {
      acr_qos__qosSend(c, AcrQos__QosRBind(ref, null));
      return acr_qos__qosChanNext(acr_qos__qosCsBump(st, "bind_rejected", 1n));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosCStats")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    acr_qos__qosSend(from, AcrQos__QosRStats(ref, acr_qos__qosCsSnapshot(st)));
    return acr_qos__qosChanNext(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosCClose")) {
    const ref = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const st1 = acr_qos__qosCsClose(st);
    acr_qos__qosSend(from, AcrQos__QosRAck(ref));
    return acr_qos__qosChanNext(st1);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosWatchDown")) {
    const who = __xar_msg.who;
    return acr_qos__qosChanNext(acr_qos__qosCsDown(st, who));
  }
  return acr_qos__qosChanNext(st);
}

/** Unlink every watched actor. */
// local
/** @template V @param {readonly Pid<AcrQos__QosChanReply<V>>[]} ps @caps !actors @returns {boolean} */
function acr_qos__qosUnlinkAll(ps) {
  if ((ps === null)) {
    return true;
  } else {
    sup.unlink(head(ps));
    return acr_qos__qosUnlinkAll(tail(ps));
  }
}

/**
 * Death watcher loop: reference-counted trapped links to the consumer and parked producers report
 * each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
 * closed channel leaves no actor, link, or monitor behind.
 */
// local
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} broker @param {ReadonlyMap<Pid<AcrQos__QosChanReply<V>>, bigint>} cnt @caps (!actors !try) @returns {string} */
function acr_qos__qosWatchLoop(broker, cnt) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosWatch")) {
    const p = __xar_msg.who;
    const c = al_map_get_or(cnt, p, 0n);
    if ((c === 0n)) {
      sup.link(p);
    }
    return acr_qos__qosWatchLoop(broker, mapPut(cnt, p, al_wrap((c + 1n))));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrQos__QosUnwatch")) {
    const p = __xar_msg.who;
    const c = al_map_get_or(cnt, p, 0n);
    if ((c <= 0n)) {
      return acr_qos__qosWatchLoop(broker, cnt);
    } else if ((c === 1n)) {
      sup.unlink(p);
      return acr_qos__qosWatchLoop(broker, mapDel(cnt, p));
    } else {
      return acr_qos__qosWatchLoop(broker, mapPut(cnt, p, al_wrap((c - 1n))));
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const q = head(tail(__xar_msg));
    if (al_truthy(pidp(q))) {
      if (al_equal(q, broker)) {
        acr_qos__qosUnlinkAll(mapKeys(cnt));
        return sym("done");
      } else if (cnt.has(q)) {
        acr_qos__qosSend(broker, AcrQos__QosWatchDown(q));
        return acr_qos__qosWatchLoop(broker, mapDel(cnt, q));
      } else {
        return acr_qos__qosWatchLoop(broker, cnt);
      }
    }
  }
  return acr_qos__qosWatchLoop(broker, cnt);
}

/** Watcher entry: trap exits and link the broker (a broker that already exited reports noproc). */
// local
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} broker @caps (!actors !try) @returns {string} */
function acr_qos__qosWatchStart(broker) {
  sup.trapExit(true);
  sup.link(broker);
  return acr_qos__qosWatchLoop(broker, new Map());
}

/**
 * Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
 * ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
 */
/** @template V @param {bigint} high @param {bigint} low @caps (!fs-ro !actors !try) @returns {Pid<AcrQos__QosChanCmd<V>>} */
function acr_qos__qosChanNew(high, low) {
  const wm = ((high > 0n) ? 0n : acr_qos__qosconfigMboxWatermark(acr_qos__qosConfig()));
  const h = ((high > 0n) ? high : ((wm > 0n) ? wm : 1024n));
  const l = ((low < 0n) ? 0n : ((low >= h) ? al_wrap((h - 1n)) : low));
  return spawn(
    (() => {
      const me = self();
      const w = spawn(
        (() => {
          return acr_qos__qosWatchStart(me);
        }),
        null
      );
      return acr_qos__qosChanLoop(acr_qos__makeQoschanst(
        null,
        null,
        0n,
        h,
        l,
        null,
        null,
        null,
        0n,
        null,
        null,
        w,
        null,
        null,
        new Map()
      ));
    }),
    null
  );
}

/** Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil). */
// local
/** @template V @param {bigint} ref @caps !actors @returns {[string, (AcrQos__QosChanReply<V> | null)]} */
function acr_qos__qosCwDrain(ref) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return cons(sym(":dead"), null);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRSent")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.res;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRSent(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRGot")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.val;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRGot(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRCancelAck")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.canceled;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRCancelAck(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRItem")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.res;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRItem(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRStats")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.stats;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRStats(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRBind")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.ok;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRBind(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRAck")) {
      const r2 = __xar_m.ref;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRAck(r2));
      }
    }
    return null;
  }
}

/**
 * Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
 * liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
 * never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
 * :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
 */
// local
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {bigint} ref @param {bigint} slice @param {bigint} deadline @caps (!io !actors) @returns {[string, (AcrQos__QosChanReply<V> | null)]} */
function acr_qos__qosCwWait(ch, ref, slice, deadline) {
  const __xar_msg = recvTimeout(acr_qos__qosSliceWait(slice, deadline)); // recv-match
  if (__xar_msg === null) {
    if (((deadline >= 0n) && (sysTimeNs() >= deadline))) {
      if (al_truthy(acr_qos__qosAliveP(ch))) {
        return cons(sym(":timeout"), null);
      } else {
        return acr_qos__qosCwDrain(ref);
      }
    } else if (al_truthy(acr_qos__qosAliveP(ch))) {
      return acr_qos__qosCwWait(ch, ref, acr_qos__qosNextSlice(slice), deadline);
    } else {
      return acr_qos__qosCwDrain(ref);
    }
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRSent")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.res;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRSent(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRGot")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.val;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRGot(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRCancelAck")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.canceled;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRCancelAck(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRItem")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.res;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRItem(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRStats")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.stats;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRStats(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRBind")) {
      const r2 = __xar_m.ref;
      const x = __xar_m.ok;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRBind(r2, x));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRAck")) {
      const r2 = __xar_m.ref;
      if ((r2 === ref)) {
        return cons(sym(":ok"), AcrQos__QosRAck(r2));
      }
    }
    return null;
  }
}

/** Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one. */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_qos__qosDeadline(timeoutMs) {
  if ((timeoutMs < 0n)) {
    return -1n;
  } else {
    return al_wrap((sysTimeNs() + al_wrap((acr_qos__qosBoundedMs(timeoutMs) * 1000000n))));
  }
}

/** Send result carried by a reply, or QosClosed for anything else. */
// local
/** @template V @param {(AcrQos__QosChanReply<V> | null)} rep @returns {AcrQos__QosSendResult} */
function acr_qos__qosSentOf(rep) {
  if ((rep === null)) {
    return AcrQos__QosClosed();
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRSent")) {
      const x = __xar_m.res;
      return x;
    }
    return AcrQos__QosClosed();
  }
}

/** Receive result carried by a reply, or QosRecvClosed for anything else. */
// local
/** @template V @param {(AcrQos__QosChanReply<V> | null)} rep @returns {AcrQos__QosRecvResult<V>} */
function acr_qos__qosItemOf(rep) {
  if ((rep === null)) {
    return AcrQos__QosRecvClosed();
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRGot")) {
      const x = __xar_m.val;
      return AcrQos__QosGot(x);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRItem")) {
      const x = __xar_m.res;
      return x;
    }
    return AcrQos__QosRecvClosed();
  }
}

/**
 * Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
 * first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
 * the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
 * timed-out value is never admitted behind the caller's back.
 */
// local
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {bigint} ref @param {(AcrQos__QosSendResult | null)} got @param {boolean} acked @caps (!io !actors) @returns {AcrQos__QosSendResult} */
function acr_qos__qosSendSettle(ch, ref, got, acked) {
  const w = acr_qos__qosCwWait(ch, ref, 25n, -1n);
  const rep = tail(w);
  if (((!(al_eq(head(w), sym(":ok")))) || (rep === null))) {
    if ((got === null)) {
      return AcrQos__QosClosed();
    } else {
      return got;
    }
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRSent")) {
      const x = __xar_m.res;
      if (al_truthy(acked)) {
        return x;
      } else {
        return acr_qos__qosSendSettle(ch, ref, x, null);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRCancelAck")) {
      const canceled = __xar_m.canceled;
      if (al_truthy(canceled)) {
        return AcrQos__QosTimedOut();
      } else if ((!(got === null))) {
        return got;
      } else {
        return acr_qos__qosSendSettle(ch, ref, null, true);
      }
    }
    return acr_qos__qosSendSettle(ch, ref, got, acked);
  }
}

/**
 * Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
 * is returned, never silently consumed.
 */
// local
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {bigint} ref @param {(AcrQos__QosRecvResult<V> | null)} got @param {boolean} acked @caps (!io !actors) @returns {AcrQos__QosRecvResult<V>} */
function acr_qos__qosRecvSettle(ch, ref, got, acked) {
  const w = acr_qos__qosCwWait(ch, ref, 25n, -1n);
  const rep = tail(w);
  if (((!(al_eq(head(w), sym(":ok")))) || (rep === null))) {
    if ((got === null)) {
      return AcrQos__QosRecvClosed();
    } else {
      return got;
    }
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRGot")) {
      const x = __xar_m.val;
      if (al_truthy(acked)) {
        return AcrQos__QosGot(x);
      } else {
        return acr_qos__qosRecvSettle(ch, ref, AcrQos__QosGot(x), null);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRItem")) {
      const x = __xar_m.res;
      if (al_truthy(acked)) {
        return x;
      } else {
        return acr_qos__qosRecvSettle(ch, ref, x, null);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRCancelAck")) {
      const canceled = __xar_m.canceled;
      if (al_truthy(canceled)) {
        return AcrQos__QosRecvTimedOut();
      } else if ((!(got === null))) {
        return got;
      } else {
        return acr_qos__qosRecvSettle(ch, ref, null, true);
      }
    }
    return acr_qos__qosRecvSettle(ch, ref, got, acked);
  }
}

/**
 * Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
 * QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
 * is closed or dead, or the broker is gone.
 */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @caps (!io !actors) @returns {boolean} */
function acr_qos__qosChanBind(ch) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosBind(ref, me));
  const w = acr_qos__qosCwWait(ch, ref, 25n, -1n);
  const rep = tail(w);
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRBind")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }
}

/**
 * Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
 * QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
 */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {V} x @caps (!io !actors) @returns {AcrQos__QosSendResult} */
function acr_qos__qosTrySend(ch, x) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosPut(ref, x, null, me));
  return acr_qos__qosSentOf(tail(acr_qos__qosCwWait(ch, ref, 25n, -1n)));
}

/**
 * Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
 * falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
 * means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
 */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {V} x @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrQos__QosSendResult} */
function acr_qos__qosSendBackpressure(ch, x, timeoutMs) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosPut(ref, x, true, me));
  const w = acr_qos__qosCwWait(ch, ref, 25n, acr_qos__qosDeadline(timeoutMs));
  if (al_eq(head(w), sym(":timeout"))) {
    send(ch, AcrQos__QosPutCancel(ref, me));
    return acr_qos__qosSendSettle(ch, ref, null, null);
  } else {
    return acr_qos__qosSentOf(tail(w));
  }
}

/**
 * Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
 * timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
 * the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
 */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrQos__QosRecvResult<V>} */
function acr_qos__qosRecv(ch, timeoutMs) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosTake(ref, al_bool((!(timeoutMs === 0n))), me));
  const w = acr_qos__qosCwWait(ch, ref, 25n, ((timeoutMs > 0n) ? acr_qos__qosDeadline(timeoutMs) : -1n));
  if (al_eq(head(w), sym(":timeout"))) {
    send(ch, AcrQos__QosTakeCancel(ref, me));
    return acr_qos__qosRecvSettle(ch, ref, null, null);
  } else {
    return acr_qos__qosItemOf(tail(w));
  }
}

/** Channel telemetry snapshot (an empty map when the broker is gone). */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @caps (!io !actors) @returns {AcrQos__QosChanStats} */
function acr_qos__qosChanStats(ch) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosCStats(ref, me));
  const rep = tail(acr_qos__qosCwWait(ch, ref, 25n, -1n));
  if ((rep === null)) {
    return new Map();
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQos__QosRStats")) {
      const s = __xar_m.stats;
      return s;
    }
    return new Map();
  }
}

/**
 * Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
 * fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
 * t once closed (including when the broker was already gone).
 */
/** @template V @param {Pid<AcrQos__QosChanCmd<V>>} ch @caps (!io !actors) @returns {boolean} */
function acr_qos__qosChanClose(ch) {
  const me = self();
  const ref = acr_qos__qosFreshRef();
  send(ch, AcrQos__QosCClose(ref, me));
  acr_qos__qosCwWait(ch, ref, 25n, -1n);
  return true;
}

