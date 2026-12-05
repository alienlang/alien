// [Alien pure view (ts) | 178 fns, 22 structs | 96 effectful]
// effects: sys-exec=1, spawn=8
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as sup from "./acr_supervisor";

import * as res from "./result";

export namespace acr_qos {
  // export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

  /** Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t. */
  // local
  function qosBuildFlagP(): boolean {
    return null;
  }

  /** Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values. */
  export interface QosConfig {
    readonly enabled: boolean;
    readonly source: string;
    readonly pinWorkers: boolean;
    readonly heapQuotaKb: bigint;
    readonly mboxWatermark: bigint;
  }

  /**
   * Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
   * oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
   */
  // local
  function qosParseUintLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n) && (acc < 100000000000n))) {
      return qosParseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((((acc < 0n) ? 0n : acc) * 10n)) + al_wrap((al_at(s, i) - 48n)))));
    } else {
      return -1n;
    }
  }

  /** Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty. */
  // local
  function qosParseUint(s: string | null): bigint {
    if (((s === null) || (al_len(s) === 0n))) {
      return -1n;
    } else {
      return qosParseUintLoop(s, 0n, al_len(s), -1n);
    }
  }

  /** Index of the first NUL byte at or after i in s, or n when none remains. */
  // local
  function qosNulAt(s: string, i: bigint, n: bigint): bigint {
    if ((i >= n)) {
      return n;
    } else if ((al_at(s, i) === 0n)) {
      return i;
    } else {
      return qosNulAt(s, al_wrap((i + 1n)), n);
    }
  }

  /** Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx. */
  // local
  function qosEnvironScan(env: string, pfx: string, i: bigint, n: bigint): string | null {
    if ((i >= n)) {
      return null;
    } else {
      const e = qosNulAt(env, i, n);
      if (al_truthy(stringEqAt(env, i, pfx))) {
        return al_sub(env, al_wrap((i + al_len(pfx))), e);
      } else {
        return qosEnvironScan(env, pfx, al_wrap((e + 1n)), n);
      }
    }
  }

  /** Look up one variable in a raw /proc/self/environ image (exact name match), or nil. */
  // local
  function qosEnvironGet(env: string, name: string): string | null {
    return qosEnvironScan(env, (name + "="), 0n, al_len(env));
  }

  /**
   * Build the effective configuration from a raw environ image and the compile-time stamp; the
   * knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
   */
  export function qosConfigFromEnviron(env: string, buildFlag: boolean): QosConfig {
    const onEnv = al_equal(qosEnvironGet(env, "ALIEN_ACR_RT_QOS"), "1");
    const enabled = (al_truthy(buildFlag) ? buildFlag : onEnv);
    const src = (al_truthy(buildFlag) ? sym(":flag") : (al_truthy(onEnv) ? sym(":env") : sym(":off")));
    const pin = (al_truthy(enabled) ? al_equal(qosEnvironGet(env, "ALIEN_ACR_PIN_WORKERS"), "1") : null);
    const qkb = qosParseUint(qosEnvironGet(env, "ALIEN_ACR_HEAP_QUOTA_KB"));
    const wm = qosParseUint(qosEnvironGet(env, "ALIEN_ACR_MBOX_WATERMARK"));
    return makeQosconfig(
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
  /** @caps (!fs-ro !try) */
  export function qosConfigFromFile(path: string, buildFlag: boolean): QosConfig {
    const env = qosReadProc(path);
    return qosConfigFromEnviron(((env === null) ? "" : env), buildFlag);
  }

  /** Effective rt-qos configuration of the running process. */
  /** @caps (!fs-ro !try) */
  export function qosConfig(): QosConfig {
    return qosConfigFromFile("/proc/self/environ", qosBuildFlagP());
  }

  /** True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1. */
  /** @caps (!fs-ro !try) */
  export function qosEnabledP(): boolean {
    return qosconfigEnabled(qosConfig());
  }

  /** Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below). */
  // local
  function qosCpuIdMax(): bigint {
    return 65535n;
  }

  /** Push lo..hi (inclusive, ascending) onto a reversed accumulator. */
  // local
  function qosAddRange(lo: bigint, hi: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((lo > hi)) {
      return acc;
    } else {
      return qosAddRange(al_wrap((lo + 1n)), hi, cons(lo, acc));
    }
  }

  /**
   * Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
   * exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
   */
  // local
  function qosCpuNum(s: string, i: bigint, n: bigint, acc: bigint, any: boolean): [bigint, bigint] {
    if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
      const v = al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n))));
      if ((v > qosCpuIdMax())) {
        return cons(-1n, i);
      } else {
        return qosCpuNum(s, al_wrap((i + 1n)), n, v, true);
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
  function qosCpuTokens(s: string, i: bigint, n: bigint, acc: readonly bigint[], cnt: bigint): readonly bigint[] | null {
    const a = qosCpuNum(s, i, n, 0n, null);
    const lo = head(a);
    const j = tail(a);
    if ((lo < 0n)) {
      return null;
    } else {
      const rng = (al_bool((j < n)) && al_bool((al_at(s, j) === 45n)));
      const b = (al_truthy(rng) ? qosCpuNum(s, al_wrap((j + 1n)), n, 0n, null) : cons(lo, j));
      const hi = head(b);
      const k = tail(b);
      const cnt1 = al_wrap((cnt + al_wrap((al_wrap((hi - lo)) + 1n))));
      if (((hi < 0n) || (lo > hi) || (cnt1 > al_wrap((qosCpuIdMax() + 1n))))) {
        return null;
      } else if ((k === n)) {
        return qosAddRange(lo, hi, acc);
      } else if (((al_at(s, k) === 44n) && (al_wrap((k + 1n)) < n))) {
        return qosCpuTokens(s, al_wrap((k + 1n)), n, qosAddRange(lo, hi, acc), cnt1);
      } else {
        return null;
      }
    }
  }

  /** End of s with trailing newline, carriage return, space, and tab bytes trimmed. */
  // local
  function qosTrimEnd(s: string, n: bigint): bigint {
    if (((n > 0n) &&
      ((al_at(s, al_wrap((n - 1n))) === 10n) ||
        (al_at(s, al_wrap((n - 1n))) === 13n) ||
        (al_at(s, al_wrap((n - 1n))) === 32n) ||
        (al_at(s, al_wrap((n - 1n))) === 9n)))) {
      return qosTrimEnd(s, al_wrap((n - 1n)));
    } else {
      return n;
    }
  }

  /** Merge two ascending id lists. */
  // local
  function qosMerge(a: readonly bigint[], b: readonly bigint[], acc: readonly bigint[]): readonly bigint[] {
    if ((a === null)) {
      return append(reverse(acc), b);
    } else if ((b === null)) {
      return append(reverse(acc), a);
    } else if ((head(a) <= head(b))) {
      return qosMerge(tail(a), b, cons(head(a), acc));
    } else {
      return qosMerge(a, tail(b), cons(head(b), acc));
    }
  }

  /** Deal a list alternately into two halves. */
  // local
  function qosSplit(xs: readonly bigint[], a: readonly bigint[], b: readonly bigint[]): [readonly bigint[], readonly bigint[]] {
    if ((xs === null)) {
      return cons(a, b);
    } else {
      return qosSplit(tail(xs), cons(head(xs), b), a);
    }
  }

  /** O(n log n) merge sort of an id list (recursion depth is log2 n). */
  // local
  function qosMsort(xs: readonly bigint[]): readonly bigint[] {
    if (((xs === null) || (tail(xs) === null))) {
      return xs;
    } else {
      const p = qosSplit(xs, null, null);
      return qosMerge(qosMsort(head(p)), qosMsort(tail(p)), null);
    }
  }

  /** Drop adjacent duplicates of an ascending list. */
  // local
  function qosDedup(xs: readonly bigint[], acc: readonly bigint[]): readonly bigint[] {
    if ((xs === null)) {
      return reverse(acc);
    } else if (((!(acc === null)) && (head(xs) === head(acc)))) {
      return qosDedup(tail(xs), acc);
    } else {
      return qosDedup(tail(xs), cons(head(xs), acc));
    }
  }

  /** Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly. */
  // local
  function qosCpuSet(xs: readonly bigint[]): readonly bigint[] {
    return qosDedup(qosMsort(xs), null);
  }

  /**
   * Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
   * CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
   */
  export function qosParseCpuList(s: string): readonly bigint[] {
    const n = qosTrimEnd(s, al_len(s));
    if ((n === 0n)) {
      return null;
    } else {
      const r = qosCpuTokens(s, 0n, n, null, 0n);
      if ((r === null)) {
        return null;
      } else {
        return qosCpuSet(r);
      }
    }
  }

  /** Render a CPU id list as a comma-separated cpulist accepted by taskset -c. */
  export function qosFormatCpuList(cpus: readonly bigint[]): string {
    return stringJoin(qosCpuStrs(cpus, null), ",");
  }

  /** Convert CPU ids to decimal strings, preserving order. */
  // local
  function qosCpuStrs(cpus: readonly bigint[], acc: readonly string[]): readonly string[] {
    if ((cpus === null)) {
      return reverse(acc);
    } else {
      return qosCpuStrs(tail(cpus), cons(al_str(head(cpus)), acc));
    }
  }

  /**
   * Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
   * (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
   */
  export function qosAffinitySyscallNr(target: string, name: string): bigint {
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
  export type QosProbeMsg = { tag: "QosProbe"; ref: bigint; alive: boolean };
  export function QosProbe(ref: bigint, alive: boolean): QosProbeMsg { return { tag: "QosProbe", ref, alive }; }

  /** Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds). */
  // local
  /** @caps !io */
  function qosTickPast(t0: bigint): boolean {
    if ((sysTimeNs() > t0)) {
      return true;
    } else {
      return qosTickPast(t0);
    }
  }

  /**
   * Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
   * clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
   * requester pid, which makes (pid, ref) unique across actors too.
   */
  // local
  /** @caps !io */
  function qosFreshRef(): bigint {
    const t0 = sysTimeNs();
    qosTickPast(t0);
    return t0;
  }

  /**
   * Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
   * unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
   */
  // local
  /** @caps !actors */
  function qosProbeBody<M>(p: Pid<M>, to_2: Pid<QosProbeMsg>, ref: bigint): boolean {
    sup.trapExit(true);
    sup.link(p);
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      sup.unlink(p);
      send(to_2, QosProbe(ref, true));
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const q = head(tail(__xar_m));
        if (al_equal(q, p)) {
          send(to_2, QosProbe(ref, null));
          return true;
        }
      }
      return null;
    }
  }

  /** True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths. */
  // local
  /** @caps (!io !actors) */
  function qosAliveP<M>(p: Pid<M>): boolean {
    const ref = qosFreshRef();
    const me: Pid<QosProbeMsg> = self();
    spawn(
      (() => {
        return qosProbeBody(p, me, ref);
      }),
      null
    );
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosProbe")) {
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
  function qosNextSlice(s: bigint): bigint {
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
  /** @caps !io */
  function qosMsLeft(deadline: bigint): bigint {
    const rem = al_wrap((deadline - sysTimeNs()));
    if ((rem <= 0n)) {
      return 0n;
    } else {
      return al_wrap((1n + al_wrap(al_div(al_wrap((rem - 1n)), 1000000n))));
    }
  }

  /** Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none). */
  // local
  /** @caps !io */
  function qosSliceWait(slice: bigint, deadline: bigint): bigint {
    if ((deadline < 0n)) {
      return slice;
    } else {
      const left = qosMsLeft(deadline);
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
  /** @caps (!actors !try) */
  function qosSend<M>(p: Pid<M>, msg: M): boolean {
    const r = xaTry(
      ((): boolean => {
        return send(p, msg);
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Skip spaces and tabs from i. */
  // local
  function qosSkipWs(s: string, i: bigint, n: bigint): bigint {
    if (((i < n) && ((al_at(s, i) === 32n) || (al_at(s, i) === 9n)))) {
      return qosSkipWs(s, al_wrap((i + 1n)), n);
    } else {
      return i;
    }
  }

  /** Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent. */
  // local
  function qosStatusField(text: string, key: string): string | null {
    const pfx = (key + ":");
    const p0 = (al_truthy(stringEqAt(text, 0n, pfx)) ? 0n : stringFind(text, ("\n" + pfx), 0n));
    const start = ((p0 < 0n) ? -1n : ((p0 === 0n) ? al_len(pfx) : al_wrap((p0 + al_wrap((1n + al_len(pfx)))))));
    if ((start < 0n)) {
      return null;
    } else {
      const n = al_len(text);
      const v0 = qosSkipWs(text, start, n);
      const nl = stringFind(text, "\n", v0);
      return al_sub(text, v0, ((nl < 0n) ? n : nl));
    }
  }

  /**
   * Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
   * exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
   */
  // local
  /** @caps (!fs-ro !try) */
  function qosReadProc(path: string): string | null {
    const r = xaTry(
      ((): string => {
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
  function qosAffinityOf(text: string | null): res.Result<readonly bigint[], string> {
    const v = ((text === null) ? null : qosStatusField(text, "Cpus_allowed_list"));
    if ((v === null)) {
      return res.err(sym(":affinity_unavailable"));
    } else {
      const cpus = qosParseCpuList(v);
      if ((cpus === null)) {
        return res.err(sym(":affinity_unavailable"));
      } else {
        return res.ok(cpus);
      }
    }
  }

  /** CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets). */
  /** @caps (!fs-ro !try) */
  export function qosGetAffinity(): res.Result<readonly bigint[], string> {
    return qosAffinityOf(qosReadProc("/proc/self/status"));
  }

  /** CPUs one OS thread of this process may run on, or Err :no_such_thread. */
  /** @caps (!fs-ro !try) */
  export function qosThreadAffinity(tid: bigint): res.Result<readonly bigint[], string> {
    const text = qosReadProc(("/proc/self/task/" + al_str(tid) + "/status"));
    if ((text === null)) {
      return res.err(sym(":no_such_thread"));
    } else {
      return qosAffinityOf(text);
    }
  }

  /** Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1). */
  /** @caps (!fs-ro !try) */
  export function qosCpuCount(): bigint {
    const __xar_m = qosGetAffinity();
    if (false) {
      return al_len(cpus);
    }
    if (false) {
      const on = qosReadProc("/sys/devices/system/cpu/online");
      const n = ((on === null) ? 0n : al_len(qosParseCpuList(on)));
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
  function qosTidsOf(names: readonly string[], acc: readonly bigint[]): readonly bigint[] {
    if ((names === null)) {
      return acc;
    } else {
      const v = qosParseUint(head(names));
      return qosTidsOf(tail(names), ((v > 0n) ? cons(v, acc) : acc));
    }
  }

  /** Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor). */
  /** @caps (!fs-ro !try) */
  export function qosThreads(): readonly bigint[] {
    const r = xaTry(
      ((): readonly string[] => {
        return sysReaddir("/proc/self/task");
      })
    );
    if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")))) {
      return qosCpuSet(qosTidsOf(al_at(r, 1n), null));
    } else {
      return null;
    }
  }

  /** Index of the last ')' in s (end of the comm field of a stat line), or -1. */
  // local
  function qosLastParen(s: string, i: bigint): bigint {
    if ((i < 0n)) {
      return -1n;
    } else if ((al_at(s, i) === 41n)) {
      return i;
    } else {
      return qosLastParen(s, al_wrap((i - 1n)));
    }
  }

  /** Return the k-th space-separated field of s starting at i, or nil. */
  // local
  function qosNthField(s: string, i: bigint, n: bigint, k: bigint): string | null {
    const b = qosSkipWs(s, i, n);
    const e = stringFind(s, " ", b);
    const e1 = ((e < 0n) ? n : e);
    if ((b >= n)) {
      return null;
    } else if ((k === 0n)) {
      return al_sub(s, b, e1);
    } else {
      return qosNthField(s, e1, n, al_wrap((k - 1n)));
    }
  }

  /** CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1. */
  /** @caps (!fs-ro !try) */
  export function qosThreadCpu(tid: bigint): bigint {
    const st = qosReadProc(("/proc/self/task/" + al_str(tid) + "/stat"));
    if ((st === null)) {
      return -1n;
    } else {
      const rp = qosLastParen(st, al_wrap((al_len(st) - 1n)));
      if ((rp < 0n)) {
        return -1n;
      } else {
        const f = qosNthField(st, al_wrap((rp + 1n)), al_len(st), 36n);
        return qosParseUint(f);
      }
    }
  }

  /** True when path is a regular file with at least one execute bit (directories never qualify). */
  // local
  /** @caps (!fs-ro !try) */
  function qosExecFileP(path: string): boolean {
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
  /** @caps (!fs-ro !try) */
  export function qosPinTool(): string | null {
    if (al_truthy(qosExecFileP("/usr/bin/taskset"))) {
      return "/usr/bin/taskset";
    } else if (al_truthy(qosExecFileP("/bin/taskset"))) {
      return "/bin/taskset";
    } else if (al_truthy(qosExecFileP("/usr/local/bin/taskset"))) {
      return "/usr/local/bin/taskset";
    } else {
      return null;
    }
  }

  /** True when every element of xs is a member of allowed. */
  // local
  function qosAllMember(xs: readonly bigint[], allowed: readonly bigint[]): boolean {
    if ((xs === null)) {
      return true;
    } else if ((member(head(xs), allowed) === null)) {
      return null;
    } else {
      return qosAllMember(tail(xs), allowed);
    }
  }

  /**
   * Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
   * deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
   * :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
   * :pin_denied, :pin_unverified.
   */
  /** @caps (!fs-ro !exec !try) */
  export function qosSetThreadAffinity(tid: bigint, cpus0: readonly bigint[]): res.Result<readonly bigint[], string> {
    const cpus = qosCpuSet(cpus0);
    if ((cpus === null)) {
      return res.err(sym(":empty_cpu_set"));
    } else {
      const __xar_m = qosGetAffinity();
      if (false) {
        return res.err(e);
      }
      if (false) {
        if ((!(al_truthy(qosAllMember(cpus, allowed))))) {
          return res.err(sym(":cpu_not_allowed"));
        } else if (al_truthy(res.errP(qosThreadAffinity(tid)))) {
          return res.err(sym(":no_such_thread"));
        } else {
          const tool = qosPinTool();
          if ((tool === null)) {
            return res.err(sym(":pin_tool_missing"));
          } else {
            const ex = sysExec([tool, "-p", "-c", qosFormatCpuList(cpus), al_str(tid)], "");
            if ((!(nth(0n, ex) === 0n))) {
              if (al_truthy(res.errP(qosThreadAffinity(tid)))) {
                return res.err(sym(":no_such_thread"));
              } else {
                return res.err(sym(":pin_denied"));
              }
            } else {
              const __xar_m_2 = qosThreadAffinity(tid);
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
  /** @caps (!fs-ro !exec !try) */
  export function qosPinWorker(tid: bigint, cpu: bigint): res.Result<bigint, string> {
    const __xar_m = qosSetThreadAffinity(tid, [cpu]);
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
  /** @caps (!fs-ro !exec !try) */
  function qosPinRollback(saved: readonly [bigint, readonly bigint[]][]): boolean {
    if ((saved === null)) {
      return true;
    } else {
      qosSetThreadAffinity(head(head(saved)), tail(head(saved)));
      return qosPinRollback(tail(saved));
    }
  }

  /**
   * Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
   * any other error restores every thread already pinned to its original mask and is returned.
   */
  // local
  /** @caps (!fs-ro !exec !try) */
  function qosPinLoop(tids: readonly bigint[], cpus: readonly bigint[], all: readonly bigint[], acc: readonly [bigint, bigint][], saved: readonly [bigint, readonly bigint[]][]): res.Result<readonly [bigint, bigint][], string> {
    if ((tids === null)) {
      return res.ok(reverse(acc));
    } else {
      const tid = head(tids);
      const cpu = ((cpus === null) ? head(all) : head(cpus));
      const rest = ((cpus === null) ? tail(all) : tail(cpus));
      const __xar_m = qosThreadAffinity(tid);
      if (false) {
        return qosPinLoop(tail(tids), cpus, all, acc, saved);
      }
      if (false) {
        const __xar_m_2 = qosPinWorker(tid, cpu);
        if (false) {
          return qosPinLoop(tail(tids), rest, all, cons(cons(tid, cpu), acc), cons(cons(tid, orig), saved));
        }
        if (false) {
          if (al_eq(e, sym(":no_such_thread"))) {
            return qosPinLoop(tail(tids), cpus, all, acc, saved);
          } else {
            qosPinRollback(cons(cons(tid, orig), saved));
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
  function qosDropId(xs: readonly bigint[], id: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((xs === null)) {
      return reverse(acc);
    } else if ((head(xs) === id)) {
      return qosDropId(tail(xs), id, acc);
    } else {
      return qosDropId(tail(xs), id, cons(head(xs), acc));
    }
  }

  /**
   * Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
   * returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
   */
  /** @caps (!fs-ro !exec !try) */
  export function qosPinWorkers(): res.Result<readonly [bigint, bigint][], string> {
    const __xar_m = qosGetAffinity();
    if (false) {
      return res.err(e);
    }
    if (false) {
      const selfLink = sysReadlink("/proc/self");
      const mainTid = ((selfLink === null) ? -1n : qosParseUint(selfLink));
      const all = qosThreads();
      const tids = ((mainTid > 0n) ? qosDropId(all, mainTid, null) : ((all === null) ? null : tail(all)));
      if ((all === null)) {
        return res.err(sym(":no_such_thread"));
      } else {
        return qosPinLoop(tids, allowed, allowed, null, null);
      }
    }
    return null;
  }

  /** Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal). */
  export function qosLaneNorm(lane: string): string {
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
  export type QosStats = ReadonlyMap<string, bigint>;

  /**
   * One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
   * submitter's sys-time-ns stamp.
   */
  export interface QosTask<A, R> {
    readonly id: bigint;
    readonly lane: string;
    readonly arg: A;
    readonly replyTo: Pid<QosReply<R>>;
    readonly submitNs: bigint;
  }

  /**
   * Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
   * QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
   * scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
   */
  export type QosReply<R> = { tag: "QosDone"; sched: Pid<string>; id: bigint; lane: string; val: R; waitNs: bigint; runNs: bigint } | { tag: "QosFailed"; sched: Pid<string>; id: bigint; lane: string } | { tag: "QosSubmitted"; ref: bigint; id: bigint; ok: boolean } | { tag: "QosPrioAck"; ref: bigint; found: boolean } | { tag: "QosCancelAck"; ref: bigint; state: string } | { tag: "QosStatsAck"; ref: bigint; stats: QosStats } | { tag: "QosLaneAck"; ref: bigint; count: bigint } | { tag: "QosStopAck"; ref: bigint; clean: boolean };
  export function QosDone<R>(sched: Pid<string>, id: bigint, lane: string, val: R, waitNs: bigint, runNs: bigint): QosReply<R> { return { tag: "QosDone", sched, id, lane, val, waitNs, runNs }; }
  export function QosFailed<R>(sched: Pid<string>, id: bigint, lane: string): QosReply<R> { return { tag: "QosFailed", sched, id, lane }; }
  export function QosSubmitted<R>(ref: bigint, id: bigint, ok: boolean): QosReply<R> { return { tag: "QosSubmitted", ref, id, ok }; }
  export function QosPrioAck<R>(ref: bigint, found: boolean): QosReply<R> { return { tag: "QosPrioAck", ref, found }; }
  export function QosCancelAck<R>(ref: bigint, state: string): QosReply<R> { return { tag: "QosCancelAck", ref, state }; }
  export function QosStatsAck<R>(ref: bigint, stats: QosStats): QosReply<R> { return { tag: "QosStatsAck", ref, stats }; }
  export function QosLaneAck<R>(ref: bigint, count: bigint): QosReply<R> { return { tag: "QosLaneAck", ref, count }; }
  export function QosStopAck<R>(ref: bigint, clean: boolean): QosReply<R> { return { tag: "QosStopAck", ref, clean }; }

  /** Commands accepted by a lane worker actor. */
  export type QosWorkerCmd<A, R> = { tag: "QosRun"; task: QosTask<A, R> };
  export function QosRun<A, R>(task: QosTask<A, R>): QosWorkerCmd<A, R> { return { tag: "QosRun", task }; }

  /**
   * Commands accepted by the QoS dispatcher actor (workers report results through it, so the
   * dispatcher alone decides each task's terminal outcome).
   */
  export type QosCmd<A, R> = { tag: "QosSubmit"; ref: bigint; lane: string; arg: A; replyTo: Pid<QosReply<R>>; submitNs: bigint } | { tag: "QosResult"; worker: Pid<QosWorkerCmd<A, R>>; id: bigint; val: R; waitNs: bigint; runNs: bigint } | { tag: "QosSetPrio"; ref: bigint; id: bigint; lane: string; replyTo: Pid<QosReply<R>> } | { tag: "QosCancel"; ref: bigint; id: bigint; replyTo: Pid<QosReply<R>> } | { tag: "QosAddLane"; ref: bigint; lane: string; count: bigint; replyTo: Pid<QosReply<R>> } | { tag: "QosStatsReq"; ref: bigint; replyTo: Pid<QosReply<R>> } | { tag: "QosSchedStop"; ref: bigint; replyTo: Pid<QosReply<R>> };
  export function QosSubmit<A, R>(ref: bigint, lane: string, arg: A, replyTo: Pid<QosReply<R>>, submitNs: bigint): QosCmd<A, R> { return { tag: "QosSubmit", ref, lane, arg, replyTo, submitNs }; }
  export function QosResult<A, R>(worker: Pid<QosWorkerCmd<A, R>>, id: bigint, val: R, waitNs: bigint, runNs: bigint): QosCmd<A, R> { return { tag: "QosResult", worker, id, val, waitNs, runNs }; }
  export function QosSetPrio<A, R>(ref: bigint, id: bigint, lane: string, replyTo: Pid<QosReply<R>>): QosCmd<A, R> { return { tag: "QosSetPrio", ref, id, lane, replyTo }; }
  export function QosCancel<A, R>(ref: bigint, id: bigint, replyTo: Pid<QosReply<R>>): QosCmd<A, R> { return { tag: "QosCancel", ref, id, replyTo }; }
  export function QosAddLane<A, R>(ref: bigint, lane: string, count: bigint, replyTo: Pid<QosReply<R>>): QosCmd<A, R> { return { tag: "QosAddLane", ref, lane, count, replyTo }; }
  export function QosStatsReq<A, R>(ref: bigint, replyTo: Pid<QosReply<R>>): QosCmd<A, R> { return { tag: "QosStatsReq", ref, replyTo }; }
  export function QosSchedStop<A, R>(ref: bigint, replyTo: Pid<QosReply<R>>): QosCmd<A, R> { return { tag: "QosSchedStop", ref, replyTo }; }

  /** Persistent two-list FIFO of queued tasks with its length. */
  export interface QosQueue<A, R> {
    readonly front: readonly QosTask<A, R>[];
    readonly back: readonly QosTask<A, R>[];
    readonly n: bigint;
  }

  /**
   * Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
   * assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
   * per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
   */
  export interface QosSt<A, R> {
    readonly hi: QosQueue<A, R>;
    readonly nm: QosQueue<A, R>;
    readonly lo: QosQueue<A, R>;
    readonly idle: ReadonlyMap<string, readonly Pid<QosWorkerCmd<A, R>>[]>;
    readonly busy: ReadonlyMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>;
    readonly classes: ReadonlyMap<Pid<QosWorkerCmd<A, R>>, string>;
    readonly ctr: ReadonlyMap<string, bigint>;
    readonly streak: bigint;
    readonly agingNs: bigint;
    readonly burst: bigint;
    readonly cap: bigint;
    readonly seq: bigint;
    readonly abandoned: ReadonlyMap<bigint, boolean>;
  }

  /** Empty task queue. */
  // local
  function qosQEmpty<A, R>(): QosQueue<A, R> {
    return makeQosqueue(null, null, 0n);
  }

  /** Append a task at the back of a queue. */
  // local
  function qosQPush<A, R>(q: QosQueue<A, R>, t0: QosTask<A, R>): QosQueue<A, R> {
    return makeQosqueue(qosqueueFront(q), cons(t0, qosqueueBack(q)), al_wrap((qosqueueN(q) + 1n)));
  }

  /** Normalize a queue so a non-empty queue always has a non-empty front. */
  // local
  function qosQNorm<A, R>(q: QosQueue<A, R>): QosQueue<A, R> {
    if (((qosqueueFront(q) === null) && (!(qosqueueBack(q) === null)))) {
      return makeQosqueue(reverse(qosqueueBack(q)), null, qosqueueN(q));
    } else {
      return q;
    }
  }

  /** Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm). */
  // local
  function qosQHead<A, R>(q: QosQueue<A, R>): QosTask<A, R> | null {
    if ((qosqueueFront(q) === null)) {
      return null;
    } else {
      return head(qosqueueFront(q));
    }
  }

  /** Normalized queue without its oldest task. */
  // local
  function qosQPop<A, R>(q: QosQueue<A, R>): QosQueue<A, R> {
    const q1 = qosQNorm(q);
    if ((qosqueueFront(q1) === null)) {
      return q1;
    } else {
      return qosQNorm(makeQosqueue(tail(qosqueueFront(q1)), qosqueueBack(q1), al_wrap((qosqueueN(q1) - 1n))));
    }
  }

  /**
   * Remove the first task with id from a list, returning (pair found-task remaining-list).
   * Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
   */
  // local
  function qosBoundedMs(ms: bigint): bigint {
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
  function qosTakeIdFor<A, R>(xs: readonly QosTask<A, R>[], id: bigint, owner: Pid<QosReply<R>> | null, pre: readonly QosTask<A, R>[]): [QosTask<A, R> | null, readonly QosTask<A, R>[]] {
    if ((xs === null)) {
      return cons(null, reverse(pre));
    } else if (((qostaskId(head(xs)) === id) &&
      ((owner === null) || al_equal(qostaskReplyTo(head(xs)), owner)))) {
      return cons(head(xs), append(reverse(pre), tail(xs)));
    } else {
      return qosTakeIdFor(tail(xs), id, owner, cons(head(xs), pre));
    }
  }

  /** Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue). */
  // local
  function qosQRemoveFor<A, R>(q: QosQueue<A, R>, id: bigint, owner: Pid<QosReply<R>> | null): [QosTask<A, R> | null, QosQueue<A, R>] {
    const all = append(qosqueueFront(q), reverse(qosqueueBack(q)));
    const hit = qosTakeIdFor(all, id, owner, null);
    if ((head(hit) === null)) {
      return cons(null, q);
    } else {
      return cons(head(hit), makeQosqueue(tail(hit), null, al_wrap((qosqueueN(q) - 1n))));
    }
  }

  /** Add delta to one named counter. */
  // local
  function qosBump(ctr: ReadonlyMap<string, bigint>, k: string, delta: bigint): ReadonlyMap<string, bigint> {
    return mapPut(ctr, k, al_wrap((al_map_get_or(ctr, k, 0n) + delta)));
  }

  /** Raise one named counter to at least v. */
  // local
  function qosRaise(ctr: ReadonlyMap<string, bigint>, k: string, v: bigint): ReadonlyMap<string, bigint> {
    if ((v > al_map_get_or(ctr, k, 0n))) {
      return mapPut(ctr, k, v);
    } else {
      return ctr;
    }
  }

  /** Short lane label used in counter keys. */
  // local
  function qosLaneKey(lane: string): string {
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
  function qosStQueue<A, R>(st: QosSt<A, R>, lane: string): QosQueue<A, R> {
    if (al_eq(lane, sym(":high"))) {
      return qosstHi(st);
    } else if (al_eq(lane, sym(":low"))) {
      return qosstLo(st);
    } else {
      return qosstNm(st);
    }
  }

  /** Replace all three lane queues. */
  // local
  function qosStSetQueues<A, R>(st: QosSt<A, R>, hi: QosQueue<A, R>, nm: QosQueue<A, R>, lo: QosQueue<A, R>): QosSt<A, R> {
    return makeQosst(
      hi,
      nm,
      lo,
      qosstIdle(st),
      qosstBusy(st),
      qosstClasses(st),
      qosstCtr(st),
      qosstStreak(st),
      qosstAgingNs(st),
      qosstBurst(st),
      qosstCap(st),
      qosstSeq(st),
      qosstAbandoned(st)
    );
  }

  /** Replace the queue of one lane. */
  // local
  function qosStSetQueue<A, R>(st: QosSt<A, R>, lane: string, q: QosQueue<A, R>): QosSt<A, R> {
    return qosStSetQueues(st, (al_eq(lane, sym(":high")) ? q : qosstHi(st)), (al_eq(lane, sym(":normal")) ? q : qosstNm(st)), (al_eq(lane, sym(":low")) ? q : qosstLo(st)));
  }

  /** Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)). */
  // local
  function qosStNorm<A, R>(st: QosSt<A, R>): QosSt<A, R> {
    return qosStSetQueues(st, qosQNorm(qosstHi(st)), qosQNorm(qosstNm(st)), qosQNorm(qosstLo(st)));
  }

  /** Replace the worker bookkeeping maps. */
  // local
  function qosStSetWorkers<A, R>(st: QosSt<A, R>, idle: ReadonlyMap<string, readonly Pid<QosWorkerCmd<A, R>>[]>, busy: ReadonlyMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>, classes: ReadonlyMap<Pid<QosWorkerCmd<A, R>>, string>): QosSt<A, R> {
    return makeQosst(
      qosstHi(st),
      qosstNm(st),
      qosstLo(st),
      idle,
      busy,
      classes,
      qosstCtr(st),
      qosstStreak(st),
      qosstAgingNs(st),
      qosstBurst(st),
      qosstCap(st),
      qosstSeq(st),
      qosstAbandoned(st)
    );
  }

  /** Replace the counters and streak. */
  // local
  function qosStSetCtr<A, R>(st: QosSt<A, R>, ctr: ReadonlyMap<string, bigint>, streak: bigint): QosSt<A, R> {
    return makeQosst(
      qosstHi(st),
      qosstNm(st),
      qosstLo(st),
      qosstIdle(st),
      qosstBusy(st),
      qosstClasses(st),
      ctr,
      streak,
      qosstAgingNs(st),
      qosstBurst(st),
      qosstCap(st),
      qosstSeq(st),
      qosstAbandoned(st)
    );
  }

  /** Replace the last assigned id and the abandoned set. */
  // local
  function qosStSetIds<A, R>(st: QosSt<A, R>, seq: bigint, abandoned: ReadonlyMap<bigint, boolean>): QosSt<A, R> {
    return makeQosst(
      qosstHi(st),
      qosstNm(st),
      qosstLo(st),
      qosstIdle(st),
      qosstBusy(st),
      qosstClasses(st),
      qosstCtr(st),
      qosstStreak(st),
      qosstAgingNs(st),
      qosstBurst(st),
      qosstCap(st),
      seq,
      abandoned
    );
  }

  /** Bump one counter, keeping the streak. */
  // local
  function qosStBump<A, R>(st: QosSt<A, R>, k: string): QosSt<A, R> {
    return qosStSetCtr(st, qosBump(qosstCtr(st), k, 1n), qosstStreak(st));
  }

  /** Idle worker list of one class. */
  // local
  function qosIdleOf<A, R>(st: QosSt<A, R>, cls: string): readonly Pid<QosWorkerCmd<A, R>>[] {
    return al_map_get_or(qosstIdle(st), cls, null);
  }

  /**
   * Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
   * never reads as empty), or -1 strictly for an empty queue.
   */
  // local
  function qosHeadWait<A, R>(q: QosQueue<A, R>, now: bigint): bigint {
    const h = qosQHead(q);
    if ((h === null)) {
      return -1n;
    } else {
      const w = al_wrap((now - qostaskSubmitNs(h)));
      if ((w < 0n)) {
        return 0n;
      } else {
        return w;
      }
    }
  }

  /** The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher). */
  // local
  /** @caps !actors */
  function qosMe(): Pid<string> {
    return self();
  }

  /** Terminal failure reply for task tk. */
  // local
  /** @caps (!actors !try) */
  function qosSendFailed<A, R>(tk: QosTask<A, R>): boolean {
    return qosSend(qostaskReplyTo(tk), QosFailed(qosMe(), qostaskId(tk), qostaskLane(tk)));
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
  function qosPickLane<A, R>(st: QosSt<A, R>, now: bigint): [string | null, string] {
    const wh = qosHeadWait(qosstHi(st), now);
    const wn = qosHeadWait(qosstNm(st), now);
    const wl = qosHeadWait(qosstLo(st), now);
    const share = al_bool((qosstStreak(st) >= qosstBurst(st)));
    const lower = (((wl >= 0n) && (wl >= wn)) ? sym(":low") : ((wn >= 0n) ? sym(":normal") : null));
    if ((wh >= 0n)) {
      if ((al_truthy(share) && (!(lower === null)))) {
        return cons(lower, sym(":burst"));
      } else {
        return cons(sym(":high"), sym(":strict"));
      }
    } else if (((wn >= 0n) && (wl >= 0n))) {
      if (((wl >= qosstAgingNs(st)) && (qosstStreak(st) >= 1n))) {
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
  /** @caps (!io !actors !try) */
  function qosDispatch<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, task: QosTask<A, R>, now: bigint): QosSt<A, R> {
    if ((!(al_truthy(qosSend(w, QosRun(task)))))) {
      qosSendFailed(task);
      return qosAssign(qosStBump(st, "undeliverable"), w, al_map_get_or(qosstClasses(st), w, sym(":any")));
    } else {
      const lane = qostaskLane(task);
      const k = qosLaneKey(lane);
      const ctr = qosRaise(qosBump(qosstCtr(st), ("dispatched." + k), 1n), ("maxwait_us." + k), al_wrap(al_div(al_wrap((now - qostaskSubmitNs(task))), 1000n)));
      return qosStSetWorkers(qosStSetCtr(st, ctr, qosstStreak(st)), qosstIdle(st), mapPut(qosstBusy(st), w, task), qosstClasses(st));
    }
  }

  /** Park an idle worker of class cls on its idle list. */
  // local
  function qosParkIdle<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, cls: string): QosSt<A, R> {
    const idle = qosstIdle(st);
    return qosStSetWorkers(st, mapPut(idle, cls, cons(w, al_map_get_or(idle, cls, null))), mapDel(qosstBusy(st), w), qosstClasses(st));
  }

  /** Give an idle worker of class cls its next task, or park it on the idle list for its class. */
  // local
  /** @caps (!io !actors !try) */
  function qosAssign<A, R>(st0: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, cls: string): QosSt<A, R> {
    const st = qosStNorm(st0);
    const now = sysTimeNs();
    const pick = (al_eq(cls, sym(":any")) ? qosPickLane(st, now) : cons(cls, sym(":strict")));
    const lane0 = head(pick);
    if ((lane0 === null)) {
      return qosParkIdle(st, w, cls);
    } else {
      const lane = qosLaneNorm(lane0);
      const q = qosStQueue(st, lane);
      const task = qosQHead(q);
      if ((task === null)) {
        return qosParkIdle(st, w, cls);
      } else {
        const st1 = qosStSetQueue(st, lane, qosQPop(q));
        const others = (al_eq(lane, sym(":high")) ? al_wrap((qosqueueN(qosstNm(st1)) + qosqueueN(qosstLo(st1)))) : (al_eq(lane, sym(":normal")) ? qosqueueN(qosstLo(st1)) : 0n));
        const reason = tail(pick);
        const streak = ((!(al_eq(cls, sym(":any")))) ? qosstStreak(st1) : ((al_eq(reason, sym(":strict")) && (others > 0n)) ? al_wrap((qosstStreak(st1) + 1n)) : 0n));
        const ctr0 = qosstCtr(st1);
        const ctr = (al_eq(reason, sym(":aged")) ? qosBump(ctr0, "aged", 1n) : (al_eq(reason, sym(":burst")) ? qosBump(ctr0, "burst", 1n) : ctr0));
        return qosDispatch(qosStSetCtr(st1, ctr, streak), w, task, now);
      }
    }
  }

  /** Re-offer queued work to each worker in ws (each is parked again when nothing suits it). */
  // local
  /** @caps (!io !actors !try) */
  function qosAssignAll<A, R>(st: QosSt<A, R>, ws: readonly Pid<QosWorkerCmd<A, R>>[], cls: string): QosSt<A, R> {
    if ((ws === null)) {
      return st;
    } else {
      return qosAssignAll(qosAssign(st, head(ws), cls), tail(ws), cls);
    }
  }

  /** Re-offer queued work to every idle worker of the given classes, in order. */
  // local
  /** @caps (!io !actors !try) */
  function qosPumpClasses<A, R>(st: QosSt<A, R>, cs: readonly string[]): QosSt<A, R> {
    if ((cs === null)) {
      return st;
    } else {
      const cls = head(cs);
      const ws = qosIdleOf(st, cls);
      const st1 = qosStSetWorkers(st, mapPut(qosstIdle(st), cls, null), qosstBusy(st), qosstClasses(st));
      return qosPumpClasses(qosAssignAll(st1, ws, cls), tail(cs));
    }
  }

  /**
   * Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
   * run after a task changes lane so an idle reserved worker picks it up at once.
   */
  // local
  /** @caps (!io !actors !try) */
  function qosPump<A, R>(st: QosSt<A, R>): QosSt<A, R> {
    return qosPumpClasses(st, [sym(":high"), sym(":normal"), sym(":low"), sym(":any")]);
  }

  /**
   * Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
   * the dispatcher, which relays the single terminal reply to the submitter.
   */
  // local
  /** @caps (!io !actors !e) */
  function qosWorkerLoop<A, R>(sched: Pid<QosCmd<A, R>>, workerFn: ((a0: A) => R)): string {
    const me: Pid<QosWorkerCmd<A, R>> = self();
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosRun")) {
      const task = __xar_msg.task;
      const t0 = sysTimeNs();
      const v = workerFn(qostaskArg(task));
      const t1 = sysTimeNs();
      send(
        sched,
        QosResult(me, qostaskId(task), v, al_wrap((t0 - qostaskSubmitNs(task))), al_wrap((t1 - t0)))
      );
      return qosWorkerLoop(sched, workerFn);
    }
    return qosWorkerLoop(sched, workerFn);
  }

  /** Spawn one worker linked to the exit-trapping dispatcher. */
  // local
  /** @caps (!io !actors !e) */
  function qosSpawnWorker<A, R>(sched: Pid<QosCmd<A, R>>, workerFn: ((a0: A) => R)): Pid<QosWorkerCmd<A, R>> {
    const w: Pid<QosWorkerCmd<A, R>> = spawn(
      (() => {
        return qosWorkerLoop(sched, workerFn);
      }),
      null
    );
    sup.link(w);
    return w;
  }

  /** Spawn n workers of class cls, registering each and offering it queued work. */
  // local
  /** @caps (!io !actors !try !e) */
  function qosAddWorkers<A, R>(st: QosSt<A, R>, sched: Pid<QosCmd<A, R>>, workerFn: ((a0: A) => R), cls: string, n: bigint): QosSt<A, R> {
    if ((n <= 0n)) {
      return st;
    } else {
      const w = qosSpawnWorker(sched, workerFn);
      const st1 = qosStSetWorkers(st, qosstIdle(st), qosstBusy(st), mapPut(qosstClasses(st), w, cls));
      return qosAddWorkers(qosAssign(st1, w, cls), sched, workerFn, cls, al_wrap((n - 1n)));
    }
  }

  /**
   * Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
   * Returns (pair class-or-nil worker-list).
   */
  // local
  function qosFindIdle<A, R>(st: QosSt<A, R>, lane: string): [string | null, readonly Pid<QosWorkerCmd<A, R>>[]] {
    const ded = qosIdleOf(st, lane);
    if ((!(ded === null))) {
      return cons(lane, ded);
    } else {
      const gen = qosIdleOf(st, sym(":any"));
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
  /** @caps (!io !actors !try) */
  function qosAdmit<A, R>(st0: QosSt<A, R>, ref: bigint, task0: QosTask<A, R>): QosSt<A, R> {
    const now = sysTimeNs();
    const task = (
      (qostaskSubmitNs(task0) > now)
        ? makeQostask(qostaskId(task0), qostaskLane(task0), qostaskArg(task0), qostaskReplyTo(task0), now)
        : task0
    );
    const lane = qostaskLane(task);
    const id = qostaskId(task);
    const from = qostaskReplyTo(task);
    const st = qosStSetIds(qosStBump(st0, ("submitted." + qosLaneKey(lane))), id, qosstAbandoned(st0));
    const hit = qosFindIdle(st, lane);
    const cls = head(hit);
    if (((cls === null) && (qosqueueN(qosStQueue(st, lane)) >= qosstCap(st)))) {
      qosSend(from, QosSubmitted(ref, id, null));
      qosSendFailed(task);
      return qosStBump(st, "rejected");
    } else if ((cls === null)) {
      qosSend(from, QosSubmitted(ref, id, true));
      return qosStSetQueue(st, lane, qosQPush(qosStQueue(st, lane), task));
    } else {
      qosSend(from, QosSubmitted(ref, id, true));
      const ws = tail(hit);
      const st2 = qosStSetWorkers(st, mapPut(qosstIdle(st), cls, tail(ws)), qosstBusy(st), qosstClasses(st));
      return qosDispatch(st2, head(ws), task, sysTimeNs());
    }
  }

  /** Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it. */
  // local
  function qosRemoveAnyFor<A, R>(st: QosSt<A, R>, id: bigint, owner: Pid<QosReply<R>> | null): [QosTask<A, R> | null, QosSt<A, R>] {
    const h = qosQRemoveFor(qosstHi(st), id, owner);
    if ((!(head(h) === null))) {
      return cons(head(h), qosStSetQueue(st, sym(":high"), tail(h)));
    } else {
      const n = qosQRemoveFor(qosstNm(st), id, owner);
      if ((!(head(n) === null))) {
        return cons(head(n), qosStSetQueue(st, sym(":normal"), tail(n)));
      } else {
        const l = qosQRemoveFor(qosstLo(st), id, owner);
        if ((!(head(l) === null))) {
          return cons(head(l), qosStSetQueue(st, sym(":low"), tail(l)));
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
  function qosReprio<A, R>(st: QosSt<A, R>, id: bigint, lane: string, from: Pid<QosReply<R>>): [string, QosSt<A, R>] {
    const rm = qosRemoveAnyFor(st, id, from);
    const found = head(rm);
    if ((found === null)) {
      return cons(sym(":missing"), st);
    } else if (al_eq(qostaskLane(found), lane)) {
      return cons(sym(":same"), st);
    } else if ((qosqueueN(qosStQueue(st, lane)) >= qosstCap(st))) {
      return cons(sym(":capped"), qosStBump(st, "reprio_rejected"));
    } else {
      const st1 = qosStBump(tail(rm), "reprioritized");
      const moved = makeQostask(
        qostaskId(found),
        lane,
        qostaskArg(found),
        qostaskReplyTo(found),
        qostaskSubmitNs(found)
      );
      return cons(sym(":moved"), qosStSetQueue(st1, lane, qosQPush(qosStQueue(st1, lane), moved)));
    }
  }

  /** True when some busy worker in ws runs the task with id owned by owner. */
  // local
  function qosBusyIdForP<A, R>(ws: readonly Pid<QosWorkerCmd<A, R>>[], busy: ReadonlyMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>, id: bigint, owner: Pid<QosReply<R>>): boolean {
    if ((ws === null)) {
      return null;
    } else if (al_truthy((() => {
      const tsk = busy.get(head(ws));
      return (al_bool((qostaskId(tsk) === id)) && al_equal(qostaskReplyTo(tsk), owner));
    })())) {
      return true;
    } else {
      return qosBusyIdForP(tail(ws), busy, id, owner);
    }
  }

  /** Count all idle workers across classes. */
  // local
  function qosIdleCount<A, R>(idle: ReadonlyMap<string, readonly Pid<QosWorkerCmd<A, R>>[]>): bigint {
    return al_wrap((al_wrap((al_len(al_map_get_or(idle, sym(":any"), null)) + al_len(al_map_get_or(idle, sym(":high"), null)))) + al_wrap((al_len(al_map_get_or(idle, sym(":normal"), null)) + al_len(al_map_get_or(idle, sym(":low"), null))))));
  }

  /** Telemetry snapshot of the dispatcher state. */
  // local
  function qosSnapshot<A, R>(st: QosSt<A, R>): QosStats {
    return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(qosstCtr(st), "queued.high", qosqueueN(qosstHi(st))), "queued.normal", qosqueueN(qosstNm(st))), "queued.low", qosqueueN(qosstLo(st))), "workers", al_len(qosstClasses(st))), "idle", qosIdleCount(qosstIdle(st))), "abandoned", al_len(qosstAbandoned(st))), "cap", qosstCap(st));
  }

  /** Reply QosFailed to every task in a list. */
  // local
  /** @caps (!actors !try) */
  function qosFailList<A, R>(xs: readonly QosTask<A, R>[]): boolean {
    if ((xs === null)) {
      return true;
    } else {
      qosSendFailed(head(xs));
      return qosFailList(tail(xs));
    }
  }

  /** Fail every queued task of a queue. */
  // local
  /** @caps (!actors !try) */
  function qosFailQueue<A, R>(q: QosQueue<A, R>): boolean {
    qosFailList(qosqueueFront(q));
    return qosFailList(reverse(qosqueueBack(q)));
  }

  /** Remove one pid from a worker list. */
  // local
  function qosRemovePid<A, R>(ws: readonly Pid<QosWorkerCmd<A, R>>[], w: Pid<QosWorkerCmd<A, R>>, acc: readonly Pid<QosWorkerCmd<A, R>>[]): readonly Pid<QosWorkerCmd<A, R>>[] {
    if ((ws === null)) {
      return reverse(acc);
    } else if (al_equal(head(ws), w)) {
      return qosRemovePid(tail(ws), w, acc);
    } else {
      return qosRemovePid(tail(ws), w, cons(head(ws), acc));
    }
  }

  /**
   * Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
   * it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
   */
  // local
  /** @caps (!actors !try) */
  function qosComplete<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, id: bigint, v: R, wait: bigint, run: bigint): [boolean, QosSt<A, R>] {
    const busy = qosstBusy(st);
    if ((busy.has(w) && (qostaskId(busy.get(w)) === id))) {
      const tk = busy.get(w);
      const abd = qosstAbandoned(st);
      const lane = qostaskLane(tk);
      if (abd.has(id)) {
        null;
      } else {
        qosSend(qostaskReplyTo(tk), QosDone(qosMe(), id, lane, v, wait, run));
      }
      return cons(
        true,
        qosStSetIds(qosStSetWorkers(qosStBump(st, ("done." + qosLaneKey(lane))), qosstIdle(st), mapDel(busy, w), qosstClasses(st)), qosstSeq(st), mapDel(abd, id))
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
  /** @caps (!actors !try) */
  function qosFailBusy<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>): QosSt<A, R> {
    const busy = qosstBusy(st);
    if (busy.has(w)) {
      const tk = busy.get(w);
      const id = qostaskId(tk);
      const abd = qosstAbandoned(st);
      if (abd.has(id)) {
        null;
      } else {
        qosSendFailed(tk);
      }
      return qosStSetIds(qosStSetWorkers(qosStBump(st, "failed"), qosstIdle(st), mapDel(busy, w), qosstClasses(st)), qosstSeq(st), mapDel(abd, id));
    } else {
      return st;
    }
  }

  /** Forget a dead worker: drop it from its idle list and the class map. */
  // local
  function qosForgetWorker<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>): QosSt<A, R> {
    const cls = al_map_get_or(qosstClasses(st), w, sym(":any"));
    const idle = qosstIdle(st);
    return qosStSetWorkers(st, mapPut(idle, cls, qosRemovePid(al_map_get_or(idle, cls, null), w, null)), qosstBusy(st), mapDel(qosstClasses(st), w));
  }

  /** Fail the tasks of every worker in ws. */
  // local
  /** @caps (!actors !try) */
  function qosFailAllBusy<A, R>(st: QosSt<A, R>, ws: readonly Pid<QosWorkerCmd<A, R>>[]): QosSt<A, R> {
    if ((ws === null)) {
      return st;
    } else {
      return qosFailAllBusy(qosFailBusy(st, head(ws)), tail(ws));
    }
  }

  /** Send an untrappable kill to every worker (they stay linked, so each death is reported back). */
  // local
  /** @caps !actors */
  function qosKillAll<A, R>(ws: readonly Pid<QosWorkerCmd<A, R>>[]): boolean {
    if ((ws === null)) {
      return true;
    } else {
      sup.exitActor(head(ws), sym("kill"));
      return qosKillAll(tail(ws));
    }
  }

  /**
   * Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
   * may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
   * result is discarded (:abandoned), anything else is :gone.
   */
  // local
  /** @caps (!actors !try) */
  function qosOnCancel<A, R>(st: QosSt<A, R>, ref: bigint, id: bigint, from: Pid<QosReply<R>>): QosSt<A, R> {
    const rm = qosRemoveAnyFor(st, id, from);
    if ((!(head(rm) === null))) {
      qosSend(from, QosCancelAck(ref, sym(":removed")));
      return qosStBump(tail(rm), "canceled");
    } else if (al_truthy(qosBusyIdForP(mapKeys(qosstBusy(st)), qosstBusy(st), id, from))) {
      qosSend(from, QosCancelAck(ref, sym(":abandoned")));
      return qosStSetIds(st, qosstSeq(st), mapPut(qosstAbandoned(st), id, true));
    } else {
      qosSend(from, QosCancelAck(ref, sym(":gone")));
      return st;
    }
  }

  /**
   * After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
   * controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
   */
  // local
  /** @caps (!io !actors !try) */
  function qosStopDrain<A, R>(st: QosSt<A, R>, stoppers: readonly [bigint, Pid<QosReply<R>>][]): readonly [bigint, Pid<QosReply<R>>][] {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return stoppers;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSubmit")) {
        const ref = __xar_m.ref;
        const lane = __xar_m.lane;
        const from = __xar_m.replyTo;
        const id = al_wrap((qosstSeq(st) + 1n));
        qosSend(from, QosSubmitted(ref, id, null));
        qosSend(from, QosFailed(qosMe(), id, qosLaneNorm(lane)));
        return qosStopDrain(qosStSetIds(st, id, qosstAbandoned(st)), stoppers);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSetPrio")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        qosSend(from, QosPrioAck(ref, null));
        return qosStopDrain(st, stoppers);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosCancel")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        qosSend(from, QosCancelAck(ref, sym(":gone")));
        return qosStopDrain(st, stoppers);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosAddLane")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        qosSend(from, QosLaneAck(ref, -1n));
        return qosStopDrain(st, stoppers);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStatsReq")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        qosSend(from, QosStatsAck(ref, qosSnapshot(st)));
        return qosStopDrain(st, stoppers);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSchedStop")) {
        const ref = __xar_m.ref;
        const from = __xar_m.replyTo;
        return qosStopDrain(st, cons(cons(ref, from), stoppers));
      }
      return qosStopDrain(st, stoppers);
    }
  }

  /** Acknowledge every stop requester with whether all workers were confirmed dead. */
  // local
  /** @caps (!actors !try) */
  function qosAckStoppers<R>(xs: readonly [bigint, Pid<QosReply<R>>][], clean: boolean): boolean {
    if ((xs === null)) {
      return true;
    } else {
      qosSend(tail(head(xs)), QosStopAck(head(head(xs)), clean));
      return qosAckStoppers(tail(xs), clean);
    }
  }

  /**
   * Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
   * kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
   */
  // local
  /** @caps (!io !actors !try) */
  function qosStopWait<A, R>(st: QosSt<A, R>, deadline: bigint, stoppers: readonly [bigint, Pid<QosReply<R>>][]): string {
    if ((al_len(qosstClasses(st)) === 0n)) {
      qosAckStoppers(qosStopDrain(st, stoppers), true);
      return sym("stopped");
    } else {
      const left = al_wrap(al_div(al_wrap((deadline - sysTimeNs())), 1000000n));
      const __xar_msg = recvTimeout(((left < 0n) ? 0n : left)); // recv-match
      if (__xar_msg === null) {
        const st1 = qosFailAllBusy(st, mapKeys(qosstBusy(st)));
        qosAckStoppers(qosStopDrain(st1, stoppers), null);
        return sym("stopped");
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosResult")) {
          const w = __xar_m.worker;
          const id = __xar_m.id;
          const v = __xar_m.val;
          const wait = __xar_m.waitNs;
          const run = __xar_m.runNs;
          return qosStopWait(tail(qosComplete(st, w, id, v, wait, run)), deadline, stoppers);
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const dead = head(tail(__xar_m));
          if ((al_truthy(pidp(dead)) && qosstClasses(st).has(dead))) {
            return qosStopWait(qosForgetWorker(qosFailBusy(st, dead), dead), deadline, stoppers);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSchedStop")) {
          const ref = __xar_m.ref;
          const from = __xar_m.replyTo;
          return qosStopWait(st, deadline, cons(cons(ref, from), stoppers));
        }
        return null;
      }
    }
  }

  /** Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits. */
  // local
  /** @caps (!io !actors !try) */
  function qosStopBegin<A, R>(st: QosSt<A, R>, ref: bigint, from: Pid<QosReply<R>>): string {
    qosFailQueue(qosstHi(st));
    qosFailQueue(qosstNm(st));
    qosFailQueue(qosstLo(st));
    qosKillAll(mapKeys(qosstClasses(st)));
    return qosStopWait(qosStSetQueues(st, qosQEmpty(), qosQEmpty(), qosQEmpty()), al_wrap((sysTimeNs() + 5000000000n)), [cons(ref, from)]);
  }

  /**
   * Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
   * cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
   * gets QosFailed), and stop.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function qosSchedLoop<A, R>(me: Pid<QosCmd<A, R>>, workerFn: ((a0: A) => R), st: QosSt<A, R>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosSubmit")) {
      const ref = __xar_msg.ref;
      const lane = __xar_msg.lane;
      const arg = __xar_msg.arg;
      const from = __xar_msg.replyTo;
      const subNs = __xar_msg.submitNs;
      return qosSchedLoop(me, workerFn, qosAdmit(st, ref, makeQostask(al_wrap((qosstSeq(st) + 1n)), qosLaneNorm(lane), arg, from, subNs)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosResult")) {
      const w = __xar_msg.worker;
      const id = __xar_msg.id;
      const v = __xar_msg.val;
      const wait = __xar_msg.waitNs;
      const run = __xar_msg.runNs;
      const c = qosComplete(st, w, id, v, wait, run);
      return qosSchedLoop(me, workerFn, (
        al_truthy(head(c))
          ? qosAssign(tail(c), w, al_map_get_or(qosstClasses(st), w, sym(":any")))
          : tail(c)
      ));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosSetPrio")) {
      const ref = __xar_msg.ref;
      const id = __xar_msg.id;
      const lane = __xar_msg.lane;
      const from = __xar_msg.replyTo;
      const rp = qosReprio(st, id, qosLaneNorm(lane), from);
      const out = head(rp);
      qosSend(from, QosPrioAck(ref, (al_eq(out, sym(":moved")) || al_eq(out, sym(":same")))));
      return qosSchedLoop(me, workerFn, (al_eq(out, sym(":moved")) ? qosPump(tail(rp)) : tail(rp)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosCancel")) {
      const ref = __xar_msg.ref;
      const id = __xar_msg.id;
      const from = __xar_msg.replyTo;
      return qosSchedLoop(me, workerFn, qosOnCancel(st, ref, id, from));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosAddLane")) {
      const ref = __xar_msg.ref;
      const lane = __xar_msg.lane;
      const n = __xar_msg.count;
      const from = __xar_msg.replyTo;
      const cls = (al_eq(lane, sym(":any")) ? sym(":any") : qosLaneNorm(lane));
      const st1 = qosAddWorkers(st, me, workerFn, cls, n);
      qosSend(from, QosLaneAck(ref, al_len(qosstClasses(st1))));
      return qosSchedLoop(me, workerFn, st1);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosStatsReq")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      qosSend(from, QosStatsAck(ref, qosSnapshot(st)));
      return qosSchedLoop(me, workerFn, st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosSchedStop")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      return qosStopBegin(st, ref, from);
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const dead = head(tail(__xar_msg));
      if ((al_truthy(pidp(dead)) && qosstClasses(st).has(dead))) {
        const cls = qosstClasses(st).get(dead);
        const st1 = qosForgetWorker(qosFailBusy(st, dead), dead);
        return qosSchedLoop(me, workerFn, qosAddWorkers(st1, me, workerFn, cls, 1n));
      } else {
        return qosSchedLoop(me, workerFn, st);
      }
    }
    return qosSchedLoop(me, workerFn, st);
  }

  /**
   * Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
   * dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
   * consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
   * per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
   * scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
   */
  /** @caps (!io !fs-ro !exec !try !actors !e) */
  export function qosSchedStartCapped<A, R>(general: bigint, reserved: bigint, agingMs: bigint, burst: bigint, cap: bigint, workerFn: ((a0: A) => R)): Pid<QosCmd<A, R>> {
    const cfg = qosConfig();
    const ng = ((general < 1n) ? 1n : general);
    const nr = ((reserved < 0n) ? 0n : reserved);
    const age = al_wrap((qosBoundedMs(((agingMs < 1n) ? 1n : agingMs)) * 1000000n));
    const bst = ((burst < 1n) ? 1n : burst);
    const lcap = ((cap < 1n) ? 1n : cap);
    return spawn(
      (() => {
        sup.trapExit(true);
        const me: Pid<QosCmd<A, R>> = self();
        const pinned = (
          al_truthy(qosconfigPinWorkers(cfg))
            ? (() => {
              const __xar_m = qosPinWorkers();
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
        const st0 = makeQosst(
          qosQEmpty(),
          qosQEmpty(),
          qosQEmpty(),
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
        const st1 = qosAddWorkers(st0, me, workerFn, sym(":any"), ng);
        const st2 = qosAddWorkers(st1, me, workerFn, sym(":high"), nr);
        return qosSchedLoop(me, workerFn, st2);
      }),
      null
    );
  }

  /** qos-sched-start-capped with the default per-lane cap of 65536 queued tasks. */
  /** @caps (!io !fs-ro !exec !try !actors !e) */
  export function qosSchedStartOpts<A, R>(general: bigint, reserved: bigint, agingMs: bigint, burst: bigint, workerFn: ((a0: A) => R)): Pid<QosCmd<A, R>> {
    return qosSchedStartCapped(general, reserved, agingMs, burst, 65536n, workerFn);
  }

  /** Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8. */
  /** @caps (!io !fs-ro !exec !try !actors !e) */
  export function qosSchedStart<A, R>(workers: bigint, workerFn: ((a0: A) => R)): Pid<QosCmd<A, R>> {
    return qosSchedStartOpts(workers, 1n, 5n, 8n, workerFn);
  }

  /** Take an already-queued dispatcher reply for ref without waiting, or nil. */
  // local
  /** @caps !actors */
  function qosCtlDrain<R>(ref: bigint): QosReply<R> | null {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSubmitted")) {
        const r2 = __xar_m.ref;
        const i = __xar_m.id;
        const o = __xar_m.ok;
        if ((r2 === ref)) {
          return QosSubmitted(r2, i, o);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosPrioAck")) {
        const r2 = __xar_m.ref;
        const f = __xar_m.found;
        if ((r2 === ref)) {
          return QosPrioAck(r2, f);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosCancelAck")) {
        const r2 = __xar_m.ref;
        const s = __xar_m.state;
        if ((r2 === ref)) {
          return QosCancelAck(r2, s);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStatsAck")) {
        const r2 = __xar_m.ref;
        const s = __xar_m.stats;
        if ((r2 === ref)) {
          return QosStatsAck(r2, s);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosLaneAck")) {
        const r2 = __xar_m.ref;
        const c = __xar_m.count;
        if ((r2 === ref)) {
          return QosLaneAck(r2, c);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStopAck")) {
        const r2 = __xar_m.ref;
        const c = __xar_m.clean;
        if ((r2 === ref)) {
          return QosStopAck(r2, c);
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
  /** @caps (!io !actors) */
  function qosCtlWait<A, R>(sched: Pid<QosCmd<A, R>>, ref: bigint, slice: bigint): QosReply<R> | null {
    const __xar_msg = recvTimeout(slice); // recv-match
    if (__xar_msg === null) {
      if (al_truthy(qosAliveP(sched))) {
        return qosCtlWait(sched, ref, qosNextSlice(slice));
      } else {
        return qosCtlDrain(ref);
      }
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSubmitted")) {
        const r2 = __xar_m.ref;
        const i = __xar_m.id;
        const o = __xar_m.ok;
        if ((r2 === ref)) {
          return QosSubmitted(r2, i, o);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosPrioAck")) {
        const r2 = __xar_m.ref;
        const f = __xar_m.found;
        if ((r2 === ref)) {
          return QosPrioAck(r2, f);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosCancelAck")) {
        const r2 = __xar_m.ref;
        const s = __xar_m.state;
        if ((r2 === ref)) {
          return QosCancelAck(r2, s);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStatsAck")) {
        const r2 = __xar_m.ref;
        const s = __xar_m.stats;
        if ((r2 === ref)) {
          return QosStatsAck(r2, s);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosLaneAck")) {
        const r2 = __xar_m.ref;
        const c = __xar_m.count;
        if ((r2 === ref)) {
          return QosLaneAck(r2, c);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStopAck")) {
        const r2 = __xar_m.ref;
        const c = __xar_m.clean;
        if ((r2 === ref)) {
          return QosStopAck(r2, c);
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
  /** @caps (!io !actors) */
  export function qosSubmit<A, R>(sched: Pid<QosCmd<A, R>>, lane: string, arg: A): bigint {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosSubmit(ref, qosLaneNorm(lane), arg, me, sysTimeNs()));
    const rep: QosReply<R> | null = qosCtlWait(sched, ref, 25n);
    if ((rep === null)) {
      return -1n;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosSubmitted")) {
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
  /** @caps !actors */
  function qosAwaitDrain<A, R>(sched: Pid<QosCmd<A, R>>, id: bigint): [string, QosReply<R> | null] {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return cons(sym(":dead"), null);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosDone")) {
        const s = __xar_m.sched;
        const i = __xar_m.id;
        const l = __xar_m.lane;
        const v = __xar_m.val;
        const w = __xar_m.waitNs;
        const x = __xar_m.runNs;
        if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
          return cons(sym(":ok"), QosDone(s, i, l, v, w, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosFailed")) {
        const s = __xar_m.sched;
        const i = __xar_m.id;
        const l = __xar_m.lane;
        if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
          return cons(sym(":ok"), QosFailed(s, i, l));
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
  /** @caps (!io !actors) */
  function qosAwaitLoop<A, R>(sched: Pid<QosCmd<A, R>>, id: bigint, slice: bigint, deadline: bigint): [string, QosReply<R> | null] {
    const __xar_msg = recvTimeout(qosSliceWait(slice, deadline)); // recv-match
    if (__xar_msg === null) {
      if (((deadline >= 0n) && (sysTimeNs() >= deadline))) {
        return cons(sym(":timeout"), null);
      } else if (al_truthy(qosAliveP(sched))) {
        return qosAwaitLoop(sched, id, qosNextSlice(slice), deadline);
      } else {
        return qosAwaitDrain(sched, id);
      }
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosDone")) {
        const s = __xar_m.sched;
        const i = __xar_m.id;
        const l = __xar_m.lane;
        const v = __xar_m.val;
        const w = __xar_m.waitNs;
        const x = __xar_m.runNs;
        if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
          return cons(sym(":ok"), QosDone(s, i, l, v, w, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosFailed")) {
        const s = __xar_m.sched;
        const i = __xar_m.id;
        const l = __xar_m.lane;
        if ((al_equal(s, sched) && ((id < 0n) || (i === id)))) {
          return cons(sym(":ok"), QosFailed(s, i, l));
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
  /** @caps (!io !actors) */
  export function qosAwait<A, R>(sched: Pid<QosCmd<A, R>>, id: bigint, timeoutMs: bigint): QosReply<R> | null {
    return tail(qosAwaitLoop(sched, id, 25n, qosDeadline(timeoutMs)));
  }

  /** Value of a QosDone reply, or nil. */
  // local
  function qosReplyVal<R>(rep: QosReply<R>): R | null {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosDone")) {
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
  /** @caps (!io !actors) */
  function qosCallAbandon<A, R>(sched: Pid<QosCmd<A, R>>, id: bigint): R | null {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosCancel(ref, id, me));
    qosCtlWait(sched, ref, 25n);
    const late: QosReply<R> | null = tail(qosAwaitDrain(sched, id));
    if ((late === null)) {
      return null;
    } else {
      return qosReplyVal(late);
    }
  }

  /**
   * Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
   * leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
   */
  /** @caps (!io !actors) */
  export function qosCall<A, R>(sched: Pid<QosCmd<A, R>>, lane: string, arg: A, timeoutMs: bigint): R | null {
    const id = qosSubmit(sched, lane, arg);
    if ((id < 0n)) {
      return null;
    } else {
      const w = qosAwaitLoop(sched, id, 25n, qosDeadline(timeoutMs));
      const rep: QosReply<R> | null = tail(w);
      if ((!(rep === null))) {
        return qosReplyVal(rep);
      } else if (al_eq(head(w), sym(":dead"))) {
        return null;
      } else {
        return qosCallAbandon(sched, id);
      }
    }
  }

  /**
   * Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
   * returns the total worker count, or -1 when the scheduler is gone or stopping.
   */
  /** @caps (!io !actors) */
  export function qosSpawnLane<A, R>(sched: Pid<QosCmd<A, R>>, lane: string, count: bigint): bigint {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosAddLane(ref, lane, count, me));
    const rep = qosCtlWait(sched, ref, 25n);
    if ((rep === null)) {
      return -1n;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosLaneAck")) {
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
  /** @caps (!io !actors) */
  export function qosSetPriority<A, R>(sched: Pid<QosCmd<A, R>>, id: bigint, lane: string): boolean {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosSetPrio(ref, id, lane, me));
    const rep = qosCtlWait(sched, ref, 25n);
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosPrioAck")) {
        const f = __xar_m.found;
        return f;
      }
      return null;
    }
  }

  /** Dispatcher telemetry snapshot (an empty map when the scheduler is gone). */
  /** @caps (!io !actors) */
  export function qosStats<A, R>(sched: Pid<QosCmd<A, R>>): QosStats {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosStatsReq(ref, me));
    const rep = qosCtlWait(sched, ref, 25n);
    if ((rep === null)) {
      return new Map();
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStatsAck")) {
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
  /** @caps (!io !actors) */
  export function qosSchedStop<A, R>(sched: Pid<QosCmd<A, R>>): boolean {
    const me: Pid<QosReply<R>> = self();
    const ref = qosFreshRef();
    send(sched, QosSchedStop(ref, me));
    const rep = qosCtlWait(sched, ref, 25n);
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosStopAck")) {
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
  export type QosGuardMsg = { tag: "QosUsage"; used: bigint; peak: bigint; over: boolean };
  export function QosUsage(used: bigint, peak: bigint, over: boolean): QosGuardMsg { return { tag: "QosUsage", used, peak, over }; }

  /**
   * Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
   * :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
   * :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
   */
  export type QosNotice = { tag: "QosDown"; id: string; reason: string; used: bigint; peak: bigint; quota: bigint };
  export function QosDown(id: string, reason: string, used: bigint, peak: bigint, quota: bigint): QosNotice { return { tag: "QosDown", id, reason, used, peak, quota }; }

  /** Guard-to-notifier messages: the usage shadow after each report, then the final notice fields. */
  export type QosNotifyMsg = { tag: "QosShadow"; used: bigint; peak: bigint } | { tag: "QosFinal"; reason: string; used: bigint; peak: bigint };
  export function QosShadow(used: bigint, peak: bigint): QosNotifyMsg { return { tag: "QosShadow", used, peak }; }
  export function QosFinal(reason: string, used: bigint, peak: bigint): QosNotifyMsg { return { tag: "QosFinal", reason, used, peak }; }

  /**
   * Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
   * (invariant 0 <= used <= quota) and every change is reported to the guard.
   */
  export interface QosMeter {
    readonly guard: Pid<QosGuardMsg>;
    readonly quota: bigint;
    readonly used: bigint;
    readonly peak: bigint;
    readonly charges: bigint;
  }

  /** Start-up handoff from a freshly spawned quota-guarded actor to its creator. */
  export type QosHandoff<M> = { tag: "QosHandoffMsg"; ref: bigint; worker: Pid<M>; guard: Pid<QosGuardMsg> };
  export function QosHandoffMsg<M>(ref: bigint, worker: Pid<M>, guard: Pid<QosGuardMsg>): QosHandoff<M> { return { tag: "QosHandoffMsg", ref, worker, guard }; }

  /** Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard. */
  export interface QosHandle<M> {
    readonly id: string;
    readonly worker: Pid<M>;
    readonly guard: Pid<QosGuardMsg>;
  }

  /** Largest fixnum, the saturation point of usage telemetry. */
  // local
  function qosFixMax(): bigint {
    return 1152921504606846975n;
  }

  /** Largest of three byte counts. */
  // local
  function qosMax3(a: bigint, b: bigint, c: bigint): bigint {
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
  /** @caps (!actors !try) */
  function qosReport(g: Pid<QosGuardMsg>, used: bigint, peak: bigint, over: boolean, tries: bigint): boolean {
    if (al_truthy(qosSend(g, QosUsage(used, peak, over)))) {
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
      return qosReport(g, used, peak, over, al_wrap((tries - 1n)));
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
  /** @caps (!actors !try) */
  export function qosCharge(m: QosMeter, bytes: bigint): QosMeter {
    const used0 = qosmeterUsed(m);
    const room = al_wrap((qosmeterQuota(m) - used0));
    if ((bytes < 0n)) {
      throw new Error("qos: negative byte count");
    } else if ((bytes > room)) {
      const sat = ((bytes > al_wrap((qosFixMax() - used0))) ? qosFixMax() : al_wrap((used0 + bytes)));
      qosReport(qosmeterGuard(m), sat, sat, true, 5000n);
      throw new Error("heap_quota_exceeded");
    } else {
      const used = al_wrap((used0 + bytes));
      const peak = ((used > qosmeterPeak(m)) ? used : qosmeterPeak(m));
      if ((bytes > 0n)) {
        qosReport(qosmeterGuard(m), used, peak, null, 0n);
      }
      return makeQosmeter(qosmeterGuard(m), qosmeterQuota(m), used, peak, al_wrap((qosmeterCharges(m) + 1n)));
    }
  }

  /**
   * Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
   * the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
   */
  /** @caps (!actors !try) */
  export function qosRelease(m: QosMeter, bytes: bigint): QosMeter {
    if ((bytes < 0n)) {
      throw new Error("qos: negative byte count");
    } else {
      const used = ((bytes > qosmeterUsed(m)) ? 0n : al_wrap((qosmeterUsed(m) - bytes)));
      if ((used < qosmeterUsed(m))) {
        qosReport(qosmeterGuard(m), used, qosmeterPeak(m), null, 0n);
      }
      return makeQosmeter(qosmeterGuard(m), qosmeterQuota(m), used, qosmeterPeak(m), qosmeterCharges(m));
    }
  }

  /**
   * True when charging bytes more would still fit the quota (nil for a negative count, matching
   * qos-charge); overflow-free because it compares against the remaining capacity.
   */
  export function qosCheckQuota(m: QosMeter, bytes: bigint): boolean {
    return (al_bool((bytes >= 0n)) && al_bool((bytes <= al_wrap((qosmeterQuota(m) - qosmeterUsed(m))))));
  }

  /** Meter telemetry: "used", "peak", "quota", "remaining", "charges". */
  export function qosQuotaStats(m: QosMeter): ReadonlyMap<string, bigint> {
    return mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "used", qosmeterUsed(m)), "peak", qosmeterPeak(m)), "quota", qosmeterQuota(m)), "remaining", al_wrap((qosmeterQuota(m) - qosmeterUsed(m)))), "charges", qosmeterCharges(m));
  }

  /** Map a local exit reason onto the notice reason vocabulary. */
  // local
  function qosDownReason(why: string, over: boolean): string {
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
  /** @caps (!actors !try) */
  function qosGuardFinal<M>(w: Pid<M>, quota: bigint, nt: Pid<QosNotifyMsg>, used: bigint, peak: bigint, over: boolean, why: string): string {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      qosSend(nt, QosFinal((al_truthy(over) ? sym(":heap_quota_exceeded") : why), used, peak));
      return sym("done");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosUsage")) {
        const u = __xar_m.used;
        const p = __xar_m.peak;
        const o = __xar_m.over;
        return qosGuardFinal(w, quota, nt, u, qosMax3(peak, p, u), (al_truthy(over) ? over : (al_truthy(o) ? o : al_bool((u > quota)))), why);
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
  /** @caps (!io !actors !try) */
  function qosGuardLoop<M>(w: Pid<M>, quota: bigint, nt: Pid<QosNotifyMsg>, used: bigint, peak: bigint, over: boolean): string {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      if (al_truthy(qosAliveP(w))) {
        return qosGuardLoop(w, quota, nt, used, peak, over);
      } else {
        return qosGuardFinal(w, quota, nt, used, peak, over, sym(":unknown"));
      }
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosUsage")) {
        const u = __xar_m.used;
        const p = __xar_m.peak;
        const o = __xar_m.over;
        const nowOver = (al_truthy(over) ? over : (al_truthy(o) ? o : al_bool((u > quota))));
        const pk = qosMax3(peak, p, u);
        if ((al_truthy(nowOver) && (!al_truthy(over)))) {
          sup.exitActor(w, sym("kill"));
        }
        qosSend(nt, QosShadow(u, pk));
        return qosGuardLoop(w, quota, nt, u, pk, nowOver);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const why = head(tail(tail(__xar_m)));
        if ((al_truthy(pidp(p)) && al_equal(p, w))) {
          return qosGuardFinal(w, quota, nt, used, peak, over, qosDownReason((symbolp(why) ? why : sym("error")), null));
        }
      }
      return qosGuardLoop(w, quota, nt, used, peak, over);
    }
  }

  /**
   * Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
   * final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
   * the guarded actor, which could otherwise keep running without a quota.
   */
  // local
  /** @caps (!actors !try) */
  function qosNotifyLoop<M>(id: string, w: Pid<M>, g: Pid<QosGuardMsg>, quota: bigint, supPid: Pid<QosNotice>, used: bigint, peak: bigint, wDead: boolean): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosShadow")) {
      const u = __xar_msg.used;
      const p = __xar_msg.peak;
      return qosNotifyLoop(id, w, g, quota, supPid, u, p, wDead);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosFinal")) {
      const why = __xar_msg.reason;
      const u = __xar_msg.used;
      const p = __xar_msg.peak;
      qosSend(supPid, QosDown(id, why, u, p, quota));
      return sym("done");
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const q = head(tail(__xar_msg));
      if ((al_truthy(pidp(q)) && al_equal(q, w))) {
        return qosNotifyLoop(id, w, g, quota, supPid, used, peak, true);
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
        qosSend(supPid, QosDown(id, sym(":guard_down"), used, peak, quota));
        return sym("guard-down");
      }
    }
    return qosNotifyLoop(id, w, g, quota, supPid, used, peak, wDead);
  }

  /**
   * Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
   * hidden notifier, then release the actor's start gate.
   */
  // local
  /** @caps (!io !actors !try) */
  function qosGuardStart<M>(id: string, w: Pid<M>, gate: Pid<QosGuardMsg>, quota: bigint, supPid: Pid<QosNotice>): string {
    sup.trapExit(true);
    sup.link(w);
    const g: Pid<QosGuardMsg> = self();
    const nt: Pid<QosNotifyMsg> = spawn(
      (() => {
        sup.trapExit(true);
        sup.link(g);
        monitor(w);
        return qosNotifyLoop(id, w, g, quota, supPid, 0n, 0n, null);
      }),
      null
    );
    qosSend(gate, QosUsage(0n, 0n, null));
    return qosGuardLoop(w, quota, nt, 0n, 0n, null);
  }

  /**
   * Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
   * else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
   * receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
   * crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
   */
  /** @caps (!io !fs-ro !actors !try !e) */
  export function qosSpawnQuota<M, R>(supPid: Pid<QosNotice>, id: string, quota: bigint, body: ((a0: QosMeter) => R)): QosHandle<M> {
    const qkb = ((quota > 0n) ? 0n : qosconfigHeapQuotaKb(qosConfig()));
    const q = ((quota > 0n) ? quota : ((qkb > 0n) ? al_wrap((qkb * 1024n)) : 67108864n));
    const ref = qosFreshRef();
    const me: Pid<QosHandoff<M>> = self();
    const w0: Pid<M> = spawn(
      (() => {
        const wg: Pid<QosGuardMsg> = self();
        const wm: Pid<M> = self();
        const g: Pid<QosGuardMsg> = spawn(
          (() => {
            return qosGuardStart(id, wm, wg, q, supPid);
          }),
          null
        );
        {
          const __xar_msg = recvTimeout(10000n); // recv-match
          if (__xar_msg === null) {
            throw new Error("qos-spawn-quota: guard failed to start");
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosUsage")) {
              true;
            }
          }
        }
        send(me, QosHandoffMsg(ref, wm, g));
        return body(makeQosmeter(g, q, 0n, 0n, 0n));
      }),
      null
    );
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      throw new Error("qos-spawn-quota: actor failed to start");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosHandoffMsg")) {
        const r2 = __xar_m.ref;
        const w = __xar_m.worker;
        const g = __xar_m.guard;
        if (((r2 === ref) && al_equal(w, w0))) {
          return makeQoshandle(id, w, g);
        }
      }
      return null;
    }
  }

  /** Outcome of a send attempt. */
  export type QosSendResult = { tag: "QosAccepted"; depth: bigint } | { tag: "QosFull"; depth: bigint } | { tag: "QosTimedOut" } | { tag: "QosDeadConsumer" } | { tag: "QosClosed" };
  export function QosAccepted(depth: bigint): QosSendResult { return { tag: "QosAccepted", depth }; }
  export function QosFull(depth: bigint): QosSendResult { return { tag: "QosFull", depth }; }
  export function QosTimedOut(): QosSendResult { return { tag: "QosTimedOut" }; }
  export function QosDeadConsumer(): QosSendResult { return { tag: "QosDeadConsumer" }; }
  export function QosClosed(): QosSendResult { return { tag: "QosClosed" }; }

  /** Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer). */
  export type QosRecvResult<V> = { tag: "QosGot"; val: V } | { tag: "QosEmpty" } | { tag: "QosRecvTimedOut" } | { tag: "QosRecvClosed" } | { tag: "QosRecvDenied" };
  export function QosGot<V>(val: V): QosRecvResult<V> { return { tag: "QosGot", val }; }
  export function QosEmpty<V>(): QosRecvResult<V> { return { tag: "QosEmpty" }; }
  export function QosRecvTimedOut<V>(): QosRecvResult<V> { return { tag: "QosRecvTimedOut" }; }
  export function QosRecvClosed<V>(): QosRecvResult<V> { return { tag: "QosRecvClosed" }; }
  export function QosRecvDenied<V>(): QosRecvResult<V> { return { tag: "QosRecvDenied" }; }

  /**
   * Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
   * "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
   * "pruned", "denied", "bind_rejected", "dead", "closed".
   */
  export type QosChanStats = ReadonlyMap<string, bigint>;

  /**
   * Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
   * QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
   * could send can be delivered; QosRItem carries the other receive outcomes.
   */
  export type QosChanReply<V> = { tag: "QosRSent"; ref: bigint; res: QosSendResult } | { tag: "QosRGot"; ref: bigint; val: V } | { tag: "QosRCancelAck"; ref: bigint; canceled: boolean } | { tag: "QosRItem"; ref: bigint; res: QosRecvResult<V> } | { tag: "QosRStats"; ref: bigint; stats: QosChanStats } | { tag: "QosRBind"; ref: bigint; ok: boolean } | { tag: "QosRAck"; ref: bigint };
  export function QosRSent<V>(ref: bigint, res: QosSendResult): QosChanReply<V> { return { tag: "QosRSent", ref, res }; }
  export function QosRGot<V>(ref: bigint, val: V): QosChanReply<V> { return { tag: "QosRGot", ref, val }; }
  export function QosRCancelAck<V>(ref: bigint, canceled: boolean): QosChanReply<V> { return { tag: "QosRCancelAck", ref, canceled }; }
  export function QosRItem<V>(ref: bigint, res: QosRecvResult<V>): QosChanReply<V> { return { tag: "QosRItem", ref, res }; }
  export function QosRStats<V>(ref: bigint, stats: QosChanStats): QosChanReply<V> { return { tag: "QosRStats", ref, stats }; }
  export function QosRBind<V>(ref: bigint, ok: boolean): QosChanReply<V> { return { tag: "QosRBind", ref, ok }; }
  export function QosRAck<V>(ref: bigint): QosChanReply<V> { return { tag: "QosRAck", ref }; }

  /** Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to). */
  export type QosChanCmd<V> = { tag: "QosPut"; ref: bigint; val: V; block: boolean; replyTo: Pid<QosChanReply<V>> } | { tag: "QosPutCancel"; ref: bigint; replyTo: Pid<QosChanReply<V>> } | { tag: "QosTake"; ref: bigint; block: boolean; replyTo: Pid<QosChanReply<V>> } | { tag: "QosTakeCancel"; ref: bigint; replyTo: Pid<QosChanReply<V>> } | { tag: "QosBind"; ref: bigint; consumer: Pid<QosChanReply<V>> } | { tag: "QosCStats"; ref: bigint; replyTo: Pid<QosChanReply<V>> } | { tag: "QosCClose"; ref: bigint; replyTo: Pid<QosChanReply<V>> } | { tag: "QosWatchDown"; who: Pid<QosChanReply<V>> };
  export function QosPut<V>(ref: bigint, val: V, block: boolean, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosPut", ref, val, block, replyTo }; }
  export function QosPutCancel<V>(ref: bigint, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosPutCancel", ref, replyTo }; }
  export function QosTake<V>(ref: bigint, block: boolean, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosTake", ref, block, replyTo }; }
  export function QosTakeCancel<V>(ref: bigint, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosTakeCancel", ref, replyTo }; }
  export function QosBind<V>(ref: bigint, consumer: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosBind", ref, consumer }; }
  export function QosCStats<V>(ref: bigint, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosCStats", ref, replyTo }; }
  export function QosCClose<V>(ref: bigint, replyTo: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosCClose", ref, replyTo }; }
  export function QosWatchDown<V>(who: Pid<QosChanReply<V>>): QosChanCmd<V> { return { tag: "QosWatchDown", who }; }

  /** Commands for a channel's death watcher (reference-counted links to parked producers and the consumer). */
  export type QosWatchCmd<V> = { tag: "QosWatch"; who: Pid<QosChanReply<V>> } | { tag: "QosUnwatch"; who: Pid<QosChanReply<V>> };
  export function QosWatch<V>(who: Pid<QosChanReply<V>>): QosWatchCmd<V> { return { tag: "QosWatch", who }; }
  export function QosUnwatch<V>(who: Pid<QosChanReply<V>>): QosWatchCmd<V> { return { tag: "QosUnwatch", who }; }

  /** A blocked producer waiting for the depth to fall to the low watermark. */
  export interface QosParked<V> {
    readonly ref: bigint;
    readonly val: V;
    readonly replyTo: Pid<QosChanReply<V>>;
  }

  /** The bound consumer's blocked take. */
  export interface QosWaiter<V> {
    readonly ref: bigint;
    readonly replyTo: Pid<QosChanReply<V>>;
  }

  /**
   * Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
   * consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
   */
  export interface QosChanSt<V> {
    readonly front: readonly V[];
    readonly back: readonly V[];
    readonly depth: bigint;
    readonly high: bigint;
    readonly low: bigint;
    readonly bp: boolean;
    readonly pfront: readonly QosParked<V>[];
    readonly pback: readonly QosParked<V>[];
    readonly npark: bigint;
    readonly waiter: QosWaiter<V> | null;
    readonly consumer: Pid<QosChanReply<V>> | null;
    readonly watcher: Pid<QosWatchCmd<V>>;
    readonly dead: boolean;
    readonly closed: boolean;
    readonly ctr: ReadonlyMap<string, bigint>;
  }

  /** Replace the item FIFO and depth, tracking the depth high-water mark. */
  // local
  function qosCsItems<V>(st: QosChanSt<V>, front: readonly V[], back: readonly V[], depth: bigint): QosChanSt<V> {
    return makeQoschanst(
      front,
      back,
      depth,
      qoschanstHigh(st),
      qoschanstLow(st),
      qoschanstBp(st),
      qoschanstPfront(st),
      qoschanstPback(st),
      qoschanstNpark(st),
      qoschanstWaiter(st),
      qoschanstConsumer(st),
      qoschanstWatcher(st),
      qoschanstDead(st),
      qoschanstClosed(st),
      qosRaise(qoschanstCtr(st), "max_depth", depth)
    );
  }

  /** Replace the back-pressure flag and counters. */
  // local
  function qosCsFlow<V>(st: QosChanSt<V>, bp: boolean, ctr: ReadonlyMap<string, bigint>): QosChanSt<V> {
    return makeQoschanst(
      qoschanstFront(st),
      qoschanstBack(st),
      qoschanstDepth(st),
      qoschanstHigh(st),
      qoschanstLow(st),
      bp,
      qoschanstPfront(st),
      qoschanstPback(st),
      qoschanstNpark(st),
      qoschanstWaiter(st),
      qoschanstConsumer(st),
      qoschanstWatcher(st),
      qoschanstDead(st),
      qoschanstClosed(st),
      ctr
    );
  }

  /** Replace the parked-producer FIFO. */
  // local
  function qosCsPark<V>(st: QosChanSt<V>, pf: readonly QosParked<V>[], pb: readonly QosParked<V>[], n: bigint): QosChanSt<V> {
    return makeQoschanst(
      qoschanstFront(st),
      qoschanstBack(st),
      qoschanstDepth(st),
      qoschanstHigh(st),
      qoschanstLow(st),
      qoschanstBp(st),
      pf,
      pb,
      n,
      qoschanstWaiter(st),
      qoschanstConsumer(st),
      qoschanstWatcher(st),
      qoschanstDead(st),
      qoschanstClosed(st),
      qoschanstCtr(st)
    );
  }

  /** Replace the consumer's blocked take. */
  // local
  function qosCsWait<V>(st: QosChanSt<V>, w: QosWaiter<V> | null): QosChanSt<V> {
    return makeQoschanst(
      qoschanstFront(st),
      qoschanstBack(st),
      qoschanstDepth(st),
      qoschanstHigh(st),
      qoschanstLow(st),
      qoschanstBp(st),
      qoschanstPfront(st),
      qoschanstPback(st),
      qoschanstNpark(st),
      w,
      qoschanstConsumer(st),
      qoschanstWatcher(st),
      qoschanstDead(st),
      qoschanstClosed(st),
      qoschanstCtr(st)
    );
  }

  /** Replace the bound consumer and terminal flags. */
  // local
  function qosCsTerm<V>(st: QosChanSt<V>, consumer: Pid<QosChanReply<V>> | null, dead: boolean, closed: boolean): QosChanSt<V> {
    return makeQoschanst(
      qoschanstFront(st),
      qoschanstBack(st),
      qoschanstDepth(st),
      qoschanstHigh(st),
      qoschanstLow(st),
      qoschanstBp(st),
      qoschanstPfront(st),
      qoschanstPback(st),
      qoschanstNpark(st),
      qoschanstWaiter(st),
      consumer,
      qoschanstWatcher(st),
      dead,
      closed,
      qoschanstCtr(st)
    );
  }

  /** Bump one broker counter by delta. */
  // local
  function qosCsBump<V>(st: QosChanSt<V>, k: string, delta: bigint): QosChanSt<V> {
    return qosCsFlow(st, qoschanstBp(st), qosBump(qoschanstCtr(st), k, delta));
  }

  /** All parked producers in FIFO order. */
  // local
  function qosCsParked<V>(st: QosChanSt<V>): readonly QosParked<V>[] {
    return append(qoschanstPfront(st), reverse(qoschanstPback(st)));
  }

  /** Append one item, engaging back-pressure when the depth reaches the high watermark. */
  // local
  function qosCsEnqueue<V>(st: QosChanSt<V>, x: V): QosChanSt<V> {
    const d = al_wrap((qoschanstDepth(st) + 1n));
    const st1 = qosCsItems(st, qoschanstFront(st), cons(x, qoschanstBack(st)), d);
    const engage = (al_bool((!al_truthy(qoschanstBp(st1)))) && al_bool((d >= qoschanstHigh(st1))));
    return qosCsFlow(st1, al_or(qoschanstBp(st1), () => engage), qosBump((al_truthy(engage) ? qosBump(qoschanstCtr(st1), "bp_episodes", 1n) : qoschanstCtr(st1)), "sent", 1n));
  }

  /**
   * Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
   * so an accepted item is never lost).
   */
  // local
  /** @caps (!actors !try) */
  function qosCsOffer<V>(st: QosChanSt<V>, x: V): QosChanSt<V> {
    const w = qoschanstWaiter(st);
    if ((w === null)) {
      return qosCsEnqueue(st, x);
    } else if (al_truthy(qosSend(qoswaiterReplyTo(w), QosRGot(qoswaiterRef(w), x)))) {
      return qosCsBump(qosCsBump(qosCsWait(st, null), "sent", 1n), "received", 1n);
    } else {
      return qosCsEnqueue(qosCsWait(st, null), x);
    }
  }

  /** Admit parked producers in FIFO order while back-pressure is released, releasing their watch. */
  // local
  /** @caps (!actors !try) */
  function qosCsAdmit<V>(st: QosChanSt<V>): QosChanSt<V> {
    const pf0 = qoschanstPfront(st);
    const pf = ((pf0 === null) ? reverse(qoschanstPback(st)) : pf0);
    const pb = ((pf0 === null) ? null : qoschanstPback(st));
    if (((pf === null) || al_truthy(qoschanstBp(st)))) {
      return st;
    } else {
      const p = head(pf);
      const st1 = qosCsOffer(qosCsPark(st, tail(pf), pb, al_wrap((qoschanstNpark(st) - 1n))), qosparkedVal(p));
      qosSend(qosparkedReplyTo(p), QosRSent(qosparkedRef(p), QosAccepted(qoschanstDepth(st1))));
      qosSend(qoschanstWatcher(st), QosUnwatch(qosparkedReplyTo(p)));
      return qosCsAdmit(st1);
    }
  }

  /** Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek. */
  // local
  function qosCsNorm<V>(st: QosChanSt<V>): QosChanSt<V> {
    if (((qoschanstFront(st) === null) && (!(qoschanstBack(st) === null)))) {
      return qosCsItems(st, reverse(qoschanstBack(st)), null, qoschanstDepth(st));
    } else {
      return st;
    }
  }

  /**
   * Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
   * nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
   */
  // local
  /** @caps (!actors !try) */
  function qosCsPop<V>(st: QosChanSt<V>): [readonly V[], QosChanSt<V>] {
    const front0 = qoschanstFront(st);
    const front = ((front0 === null) ? reverse(qoschanstBack(st)) : front0);
    const back = ((front0 === null) ? null : qoschanstBack(st));
    if ((front === null)) {
      return cons(null, st);
    } else {
      const d = al_wrap((qoschanstDepth(st) - 1n));
      const st1 = qosCsItems(st, tail(front), back, d);
      const release = (al_truthy(qoschanstBp(st1)) ? al_bool((d <= qoschanstLow(st1))) : null);
      const st2 = qosCsFlow(st1, (al_truthy(qoschanstBp(st1)) ? al_bool((!al_truthy(release))) : null), qosBump(qoschanstCtr(st1), "received", 1n));
      return cons([head(front)], (al_truthy(release) ? qosCsAdmit(st2) : st2));
    }
  }

  /** Wake every parked producer with res and release its watch, returning how many were woken. */
  // local
  /** @caps (!actors !try) */
  function qosWakeParked<V>(ps: readonly QosParked<V>[], res: QosSendResult, watcher: Pid<QosWatchCmd<V>>, n: bigint): bigint {
    if ((ps === null)) {
      return n;
    } else {
      qosSend(qosparkedReplyTo(head(ps)), QosRSent(qosparkedRef(head(ps)), res));
      qosSend(watcher, QosUnwatch(qosparkedReplyTo(head(ps))));
      return qosWakeParked(tail(ps), res, watcher, al_wrap((n + 1n)));
    }
  }

  /** Wake the consumer's blocked take, if any, with res. */
  // local
  /** @caps (!actors !try) */
  function qosWakeWaiter<V>(w: QosWaiter<V> | null, res: QosRecvResult<V>): boolean {
    if ((w === null)) {
      return null;
    } else {
      qosSend(qoswaiterReplyTo(w), QosRItem(qoswaiterRef(w), res));
      return true;
    }
  }

  /** Remove the parked producer matching (ref, from), returning (pair found new-list). */
  // local
  function qosUnpark<V>(ps: readonly QosParked<V>[], ref: bigint, from: Pid<QosChanReply<V>>, pre: readonly QosParked<V>[]): [boolean, readonly QosParked<V>[]] {
    if ((ps === null)) {
      return cons(null, reverse(pre));
    } else if (((qosparkedRef(head(ps)) === ref) && al_equal(qosparkedReplyTo(head(ps)), from))) {
      return cons(true, append(reverse(pre), tail(ps)));
    } else {
      return qosUnpark(tail(ps), ref, from, cons(head(ps), pre));
    }
  }

  /** Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list). */
  // local
  function qosPrune<V>(ps: readonly QosParked<V>[], who: Pid<QosChanReply<V>>, n: bigint, acc: readonly QosParked<V>[]): [bigint, readonly QosParked<V>[]] {
    if ((ps === null)) {
      return cons(n, reverse(acc));
    } else if (al_equal(qosparkedReplyTo(head(ps)), who)) {
      return qosPrune(tail(ps), who, al_wrap((n + 1n)), acc);
    } else {
      return qosPrune(tail(ps), who, n, cons(head(ps), acc));
    }
  }

  /** Bind c as the consumer and watch it so its death wakes blocked producers. */
  // local
  /** @caps (!actors !try) */
  function qosCsBind<V>(st: QosChanSt<V>, c: Pid<QosChanReply<V>>): QosChanSt<V> {
    qosSend(qoschanstWatcher(st), QosWatch(c));
    return qosCsTerm(st, c, qoschanstDead(st), qoschanstClosed(st));
  }

  /** Telemetry snapshot of a broker. */
  // local
  function qosCsSnapshot<V>(st: QosChanSt<V>): QosChanStats {
    return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(qoschanstCtr(st), "depth", qoschanstDepth(st)), "high", qoschanstHigh(st)), "low", qoschanstLow(st)), "backpressure", (al_truthy(qoschanstBp(st)) ? 1n : 0n)), "blocked", qoschanstNpark(st)), "waiting", ((qoschanstWaiter(st) === null) ? 0n : 1n)), "dead", (al_truthy(qoschanstDead(st)) ? 1n : 0n)), "closed", (al_truthy(qoschanstClosed(st)) ? 1n : 0n));
  }

  /**
   * Answer one put request according to the channel state; a blocking put that must wait is parked
   * and its producer watched, so a producer that dies while parked is pruned.
   */
  // local
  /** @caps (!actors !try) */
  function qosCsPut<V>(st: QosChanSt<V>, ref: bigint, x: V, block: boolean, from: Pid<QosChanReply<V>>): QosChanSt<V> {
    if (al_truthy(qoschanstClosed(st))) {
      qosSend(from, QosRSent(ref, QosClosed()));
      return st;
    } else if (al_truthy(qoschanstDead(st))) {
      qosSend(from, QosRSent(ref, QosDeadConsumer()));
      return st;
    } else if ((!al_truthy(qoschanstBp(st)))) {
      const st1 = qosCsOffer(st, x);
      qosSend(from, QosRSent(ref, QosAccepted(qoschanstDepth(st1))));
      return st1;
    } else if (al_truthy(block)) {
      qosSend(qoschanstWatcher(st), QosWatch(from));
      return qosCsPark(st, qoschanstPfront(st), cons(makeQosparked(ref, x, from), qoschanstPback(st)), al_wrap((qoschanstNpark(st) + 1n)));
    } else {
      qosSend(from, QosRSent(ref, QosFull(qoschanstDepth(st))));
      return qosCsBump(st, "full", 1n);
    }
  }

  /**
   * Answer one take request. Only the bound consumer may take (the first taker binds when nobody
   * is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
   * The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
   */
  // local
  /** @caps (!actors !try) */
  function qosCsTake<V>(st0: QosChanSt<V>, ref: bigint, block: boolean, from: Pid<QosChanReply<V>>): QosChanSt<V> {
    const c = qoschanstConsumer(st0);
    if (al_truthy(qoschanstDead(st0))) {
      qosSend(from, QosRItem(ref, QosRecvClosed()));
      return st0;
    } else if (((!(c === null)) && (!(al_equal(c, from))))) {
      qosSend(from, QosRItem(ref, QosRecvDenied()));
      return qosCsBump(st0, "denied", 1n);
    } else {
      const st = qosCsNorm((((c === null) && (!al_truthy(qoschanstClosed(st0)))) ? qosCsBind(st0, from) : st0));
      const front = qoschanstFront(st);
      if ((!(front === null))) {
        if (al_truthy(qosSend(from, QosRGot(ref, head(front))))) {
          return tail(qosCsPop(st));
        } else {
          return st;
        }
      } else if (al_truthy(qoschanstClosed(st))) {
        qosSend(from, QosRItem(ref, QosRecvClosed()));
        return st;
      } else if (al_truthy(block)) {
        return qosCsWait(st, makeQoswaiter(ref, from));
      } else {
        qosSend(from, QosRItem(ref, QosEmpty()));
        return st;
      }
    }
  }

  /**
   * React to a watched actor's death: the consumer's death drops queued items and wakes parked
   * producers with QosDeadConsumer; a dead producer's parked puts are pruned.
   */
  // local
  /** @caps (!actors !try) */
  function qosCsDown<V>(st: QosChanSt<V>, who: Pid<QosChanReply<V>>): QosChanSt<V> {
    const c = qoschanstConsumer(st);
    if (((!(c === null)) && al_equal(c, who) && (!al_truthy(qoschanstDead(st))))) {
      const n = qosWakeParked(qosCsParked(st), QosDeadConsumer(), qoschanstWatcher(st), 0n);
      const ctr = qosBump(qosBump(qoschanstCtr(st), "dead_wakes", n), "dropped", qoschanstDepth(st));
      const st1 = qosCsWait(qosCsPark(qosCsItems(st, null, null, 0n), null, null, 0n), null);
      return qosCsTerm(qosCsFlow(st1, null, ctr), c, true, qoschanstClosed(st1));
    } else {
      const pr = qosPrune(qosCsParked(st), who, 0n, null);
      if ((head(pr) === 0n)) {
        return st;
      } else {
        return qosCsBump(qosCsPark(st, tail(pr), null, al_wrap((qoschanstNpark(st) - head(pr)))), "pruned", head(pr));
      }
    }
  }

  /**
   * Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
   * stay receivable and the broker exits once the FIFO is empty.
   */
  // local
  /** @caps (!actors !try) */
  function qosCsClose<V>(st: QosChanSt<V>): QosChanSt<V> {
    qosWakeParked(qosCsParked(st), QosClosed(), qoschanstWatcher(st), 0n);
    qosWakeWaiter(qoschanstWaiter(st), QosRecvClosed());
    return qosCsTerm(qosCsWait(qosCsPark(st, null, null, 0n), null), qoschanstConsumer(st), qoschanstDead(st), true);
  }

  /**
   * Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
   * once the channel is closed and drained.
   */
  // local
  /** @caps (!actors !try) */
  function qosChanNext<V>(st: QosChanSt<V>): string {
    if ((al_truthy(qoschanstClosed(st)) && (qoschanstDepth(st) === 0n))) {
      return sym("closed");
    } else {
      return qosChanLoop(st);
    }
  }

  /** Broker recv-match TCO loop. */
  // local
  /** @caps (!actors !try) */
  function qosChanLoop<V>(st: QosChanSt<V>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosPut")) {
      const ref = __xar_msg.ref;
      const x = __xar_msg.val;
      const block = __xar_msg.block;
      const from = __xar_msg.replyTo;
      return qosChanNext(qosCsPut(st, ref, x, block, from));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosPutCancel")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const hit = qosUnpark(qosCsParked(st), ref, from, null);
      qosSend(from, QosRCancelAck(ref, head(hit)));
      if (al_truthy(head(hit))) {
        qosSend(qoschanstWatcher(st), QosUnwatch(from));
        return qosChanNext(qosCsBump(qosCsPark(st, tail(hit), null, al_wrap((qoschanstNpark(st) - 1n))), "timeouts", 1n));
      } else {
        return qosChanNext(st);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosTake")) {
      const ref = __xar_msg.ref;
      const block = __xar_msg.block;
      const from = __xar_msg.replyTo;
      return qosChanNext(qosCsTake(st, ref, block, from));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosTakeCancel")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const w = qoschanstWaiter(st);
      const hit = (
        al_bool((!(w === null))) &&
        (al_bool((qoswaiterRef(w) === ref)) && al_equal(qoswaiterReplyTo(w), from))
      );
      qosSend(from, QosRCancelAck(ref, hit));
      return qosChanNext((al_truthy(hit) ? qosCsBump(qosCsWait(st, null), "timeouts", 1n) : st));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosBind")) {
      const ref = __xar_msg.ref;
      const c = __xar_msg.consumer;
      const cur = qoschanstConsumer(st);
      if ((al_truthy(qoschanstDead(st)) || al_truthy(qoschanstClosed(st)))) {
        qosSend(c, QosRBind(ref, null));
        return qosChanNext(st);
      } else if ((cur === null)) {
        qosSend(c, QosRBind(ref, true));
        return qosChanNext(qosCsBind(st, c));
      } else if (al_equal(cur, c)) {
        qosSend(c, QosRBind(ref, true));
        return qosChanNext(st);
      } else {
        qosSend(c, QosRBind(ref, null));
        return qosChanNext(qosCsBump(st, "bind_rejected", 1n));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosCStats")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      qosSend(from, QosRStats(ref, qosCsSnapshot(st)));
      return qosChanNext(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosCClose")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const st1 = qosCsClose(st);
      qosSend(from, QosRAck(ref));
      return qosChanNext(st1);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosWatchDown")) {
      const who = __xar_msg.who;
      return qosChanNext(qosCsDown(st, who));
    }
    return qosChanNext(st);
  }

  /** Unlink every watched actor. */
  // local
  /** @caps !actors */
  function qosUnlinkAll<V>(ps: readonly Pid<QosChanReply<V>>[]): boolean {
    if ((ps === null)) {
      return true;
    } else {
      sup.unlink(head(ps));
      return qosUnlinkAll(tail(ps));
    }
  }

  /**
   * Death watcher loop: reference-counted trapped links to the consumer and parked producers report
   * each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
   * closed channel leaves no actor, link, or monitor behind.
   */
  // local
  /** @caps (!actors !try) */
  function qosWatchLoop<V>(broker: Pid<QosChanCmd<V>>, cnt: ReadonlyMap<Pid<QosChanReply<V>>, bigint>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosWatch")) {
      const p = __xar_msg.who;
      const c = al_map_get_or(cnt, p, 0n);
      if ((c === 0n)) {
        sup.link(p);
      }
      return qosWatchLoop(broker, mapPut(cnt, p, al_wrap((c + 1n))));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "QosUnwatch")) {
      const p = __xar_msg.who;
      const c = al_map_get_or(cnt, p, 0n);
      if ((c <= 0n)) {
        return qosWatchLoop(broker, cnt);
      } else if ((c === 1n)) {
        sup.unlink(p);
        return qosWatchLoop(broker, mapDel(cnt, p));
      } else {
        return qosWatchLoop(broker, mapPut(cnt, p, al_wrap((c - 1n))));
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const q = head(tail(__xar_msg));
      if (al_truthy(pidp(q))) {
        if (al_equal(q, broker)) {
          qosUnlinkAll(mapKeys(cnt));
          return sym("done");
        } else if (cnt.has(q)) {
          qosSend(broker, QosWatchDown(q));
          return qosWatchLoop(broker, mapDel(cnt, q));
        } else {
          return qosWatchLoop(broker, cnt);
        }
      }
    }
    return qosWatchLoop(broker, cnt);
  }

  /** Watcher entry: trap exits and link the broker (a broker that already exited reports noproc). */
  // local
  /** @caps (!actors !try) */
  function qosWatchStart<V>(broker: Pid<QosChanCmd<V>>): string {
    sup.trapExit(true);
    sup.link(broker);
    return qosWatchLoop(broker, new Map());
  }

  /**
   * Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
   * ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
   */
  /** @caps (!fs-ro !actors !try) */
  export function qosChanNew<V>(high: bigint, low: bigint): Pid<QosChanCmd<V>> {
    const wm = ((high > 0n) ? 0n : qosconfigMboxWatermark(qosConfig()));
    const h = ((high > 0n) ? high : ((wm > 0n) ? wm : 1024n));
    const l = ((low < 0n) ? 0n : ((low >= h) ? al_wrap((h - 1n)) : low));
    return spawn(
      (() => {
        const me: Pid<QosChanCmd<V>> = self();
        const w: Pid<QosWatchCmd<V>> = spawn(
          (() => {
            return qosWatchStart(me);
          }),
          null
        );
        return qosChanLoop(makeQoschanst(null, null, 0n, h, l, null, null, null, 0n, null, null, w, null, null, new Map()));
      }),
      null
    );
  }

  /** Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil). */
  // local
  /** @caps !actors */
  function qosCwDrain<V>(ref: bigint): [string, QosChanReply<V> | null] {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return cons(sym(":dead"), null);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRSent")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.res;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRSent(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRGot")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.val;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRGot(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRCancelAck")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.canceled;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRCancelAck(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRItem")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.res;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRItem(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRStats")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.stats;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRStats(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRBind")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.ok;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRBind(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRAck")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRAck(r2));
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
  /** @caps (!io !actors) */
  function qosCwWait<V>(ch: Pid<QosChanCmd<V>>, ref: bigint, slice: bigint, deadline: bigint): [string, QosChanReply<V> | null] {
    const __xar_msg = recvTimeout(qosSliceWait(slice, deadline)); // recv-match
    if (__xar_msg === null) {
      if (((deadline >= 0n) && (sysTimeNs() >= deadline))) {
        if (al_truthy(qosAliveP(ch))) {
          return cons(sym(":timeout"), null);
        } else {
          return qosCwDrain(ref);
        }
      } else if (al_truthy(qosAliveP(ch))) {
        return qosCwWait(ch, ref, qosNextSlice(slice), deadline);
      } else {
        return qosCwDrain(ref);
      }
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRSent")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.res;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRSent(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRGot")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.val;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRGot(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRCancelAck")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.canceled;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRCancelAck(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRItem")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.res;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRItem(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRStats")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.stats;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRStats(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRBind")) {
        const r2 = __xar_m.ref;
        const x = __xar_m.ok;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRBind(r2, x));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRAck")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref)) {
          return cons(sym(":ok"), QosRAck(r2));
        }
      }
      return null;
    }
  }

  /** Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one. */
  // local
  /** @caps !io */
  function qosDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs < 0n)) {
      return -1n;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((qosBoundedMs(timeoutMs) * 1000000n))));
    }
  }

  /** Send result carried by a reply, or QosClosed for anything else. */
  // local
  function qosSentOf<V>(rep: QosChanReply<V> | null): QosSendResult {
    if ((rep === null)) {
      return QosClosed();
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRSent")) {
        const x = __xar_m.res;
        return x;
      }
      return QosClosed();
    }
  }

  /** Receive result carried by a reply, or QosRecvClosed for anything else. */
  // local
  function qosItemOf<V>(rep: QosChanReply<V> | null): QosRecvResult<V> {
    if ((rep === null)) {
      return QosRecvClosed();
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRGot")) {
        const x = __xar_m.val;
        return QosGot(x);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRItem")) {
        const x = __xar_m.res;
        return x;
      }
      return QosRecvClosed();
    }
  }

  /**
   * Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
   * first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
   * the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
   * timed-out value is never admitted behind the caller's back.
   */
  // local
  /** @caps (!io !actors) */
  function qosSendSettle<V>(ch: Pid<QosChanCmd<V>>, ref: bigint, got: QosSendResult | null, acked: boolean): QosSendResult {
    const w = qosCwWait(ch, ref, 25n, -1n);
    const rep = tail(w);
    if (((!(al_eq(head(w), sym(":ok")))) || (rep === null))) {
      if ((got === null)) {
        return QosClosed();
      } else {
        return got;
      }
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRSent")) {
        const x = __xar_m.res;
        if (al_truthy(acked)) {
          return x;
        } else {
          return qosSendSettle(ch, ref, x, null);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRCancelAck")) {
        const canceled = __xar_m.canceled;
        if (al_truthy(canceled)) {
          return QosTimedOut();
        } else if ((!(got === null))) {
          return got;
        } else {
          return qosSendSettle(ch, ref, null, true);
        }
      }
      return qosSendSettle(ch, ref, got, acked);
    }
  }

  /**
   * Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
   * is returned, never silently consumed.
   */
  // local
  /** @caps (!io !actors) */
  function qosRecvSettle<V>(ch: Pid<QosChanCmd<V>>, ref: bigint, got: QosRecvResult<V> | null, acked: boolean): QosRecvResult<V> {
    const w = qosCwWait(ch, ref, 25n, -1n);
    const rep = tail(w);
    if (((!(al_eq(head(w), sym(":ok")))) || (rep === null))) {
      if ((got === null)) {
        return QosRecvClosed();
      } else {
        return got;
      }
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRGot")) {
        const x = __xar_m.val;
        if (al_truthy(acked)) {
          return QosGot(x);
        } else {
          return qosRecvSettle(ch, ref, QosGot(x), null);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRItem")) {
        const x = __xar_m.res;
        if (al_truthy(acked)) {
          return x;
        } else {
          return qosRecvSettle(ch, ref, x, null);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRCancelAck")) {
        const canceled = __xar_m.canceled;
        if (al_truthy(canceled)) {
          return QosRecvTimedOut();
        } else if ((!(got === null))) {
          return got;
        } else {
          return qosRecvSettle(ch, ref, null, true);
        }
      }
      return qosRecvSettle(ch, ref, got, acked);
    }
  }

  /**
   * Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
   * QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
   * is closed or dead, or the broker is gone.
   */
  /** @caps (!io !actors) */
  export function qosChanBind<V>(ch: Pid<QosChanCmd<V>>): boolean {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosBind(ref, me));
    const w = qosCwWait(ch, ref, 25n, -1n);
    const rep = tail(w);
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRBind")) {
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
  /** @caps (!io !actors) */
  export function qosTrySend<V>(ch: Pid<QosChanCmd<V>>, x: V): QosSendResult {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosPut(ref, x, null, me));
    return qosSentOf(tail(qosCwWait(ch, ref, 25n, -1n)));
  }

  /**
   * Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
   * falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
   * means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
   */
  /** @caps (!io !actors) */
  export function qosSendBackpressure<V>(ch: Pid<QosChanCmd<V>>, x: V, timeoutMs: bigint): QosSendResult {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosPut(ref, x, true, me));
    const w = qosCwWait(ch, ref, 25n, qosDeadline(timeoutMs));
    if (al_eq(head(w), sym(":timeout"))) {
      send(ch, QosPutCancel(ref, me));
      return qosSendSettle(ch, ref, null, null);
    } else {
      return qosSentOf(tail(w));
    }
  }

  /**
   * Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
   * timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
   * the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
   */
  /** @caps (!io !actors) */
  export function qosRecv<V>(ch: Pid<QosChanCmd<V>>, timeoutMs: bigint): QosRecvResult<V> {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosTake(ref, al_bool((!(timeoutMs === 0n))), me));
    const w = qosCwWait(ch, ref, 25n, ((timeoutMs > 0n) ? qosDeadline(timeoutMs) : -1n));
    if (al_eq(head(w), sym(":timeout"))) {
      send(ch, QosTakeCancel(ref, me));
      return qosRecvSettle(ch, ref, null, null);
    } else {
      return qosItemOf(tail(w));
    }
  }

  /** Channel telemetry snapshot (an empty map when the broker is gone). */
  /** @caps (!io !actors) */
  export function qosChanStats<V>(ch: Pid<QosChanCmd<V>>): QosChanStats {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosCStats(ref, me));
    const rep = tail(qosCwWait(ch, ref, 25n, -1n));
    if ((rep === null)) {
      return new Map();
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QosRStats")) {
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
  /** @caps (!io !actors) */
  export function qosChanClose<V>(ch: Pid<QosChanCmd<V>>): boolean {
    const me: Pid<QosChanReply<V>> = self();
    const ref = qosFreshRef();
    send(ch, QosCClose(ref, me));
    qosCwWait(ch, ref, 25n, -1n);
    return true;
  }

}

