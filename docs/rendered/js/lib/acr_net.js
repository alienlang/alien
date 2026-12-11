// [Alien pure view (js) | 125 fns, 0 structs | 74 effectful]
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
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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

// module acr_net

// export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp-peer-addr, acr-signal-arm, acr-signal-wait, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-net-uring-shards, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, udp-recv-batch, udp-send-batch, acr-udp-set-gro, acr-udp-send-gso, acr-udp-recv-gro, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns, acr-tcp-owner-cas

/** Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls. */
/** @typedef {[bigint, bigint]} AcrNet__FdPort */

/** UDP datagram list carrying payload string, peer IP string, and peer port integer. */
/** @typedef {[string, [string, readonly bigint[]]]} AcrNet__UdpDatagram */

/** Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length). */
/** @typedef {[bigint, bigint]} AcrNet__ParsePosVal */

/** Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings. */
/** @typedef {[bigint, readonly string[]]} AcrNet__DnsAnswersRes */

/** Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings. */
/** @typedef {[string, readonly string[]]} AcrNet__DnsParsedResp */

/** Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch. */
// macro
function acr_net__acrNetCompat(call) {
  return [sym("let"), [[sym("v#"), [sym("if"), [sym("fx="), 0n, 1n], [sym("quote"), sym("compat")], call]]], sym("v#")];
}

/**
 * Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
 * Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
 */
// macro
function acr_net__acrNetHookIf(extra, success) {
  if ((extra === null)) {
    return [sym("let"), [[sym("_t#"), [stringToSymbol("sys-time-ns")]]], [sym("if"), [sym("fx="), sym("_t#"), 0n], null, success]];
  } else {
    return [sym("let"), [[sym("_t#"), [stringToSymbol("sys-time-ns")]]], [sym("if"), [sym("or"), [sym("fx="), sym("_t#"), 0n], extra], null, success]];
  }
}

/**
 * Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
 * Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
 */
// macro
function acr_net__acrNetHookCond(guard, success, failure) {
  return [sym("let"), [[sym("_t#"), [stringToSymbol("sys-time-ns")]]], [sym("cond"), [[sym("fx="), sym("_t#"), 0n], null], [guard, success], [true, failure]]];
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp_listen(port) {
  return acr_net__acrNetHookIf(null, cons(port, 0n));
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} lfd @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_accept(lfd, timeoutMs) {
  return acr_net__acrNetHookCond(al_bool((timeoutMs < 0n)), lfd, 0n);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_connect(host, port, timeoutMs) {
  return acr_net__acrNetHookCond((stringp(host) && al_bool((timeoutMs >= -1n))), port, 0n);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(string | null)} */
function acr_net____acr_rt_tcp_read(fd, maxBytes, timeoutMs) {
  return acr_net__acrNetHookCond((al_bool((fd >= 0n)) && (al_bool((maxBytes >= 0n)) && al_bool((timeoutMs >= -1n)))), "", null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {(string | AcrNet__XferSpec)} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_write(fd, data, timeoutMs) {
  return acr_net__acrNetHookCond((al_bool((fd >= 0n)) && (stringp(data) && al_bool((timeoutMs >= -1n)))), 0n, null);
}

/**
 * Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
 * spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
 */
// local
/** @param {bigint} fd @param {AcrNet__XferSpec} spec @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_sendfile(fd, spec, timeoutMs) {
  return acr_net__acrNetHookCond((al_bool((fd >= 0n)) && (al_bool((al_at(spec, 0n) === 1n)) && al_bool((timeoutMs >= -1n)))), 0n, null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net____acr_rt_tcp_close(fd) {
  return acr_net__acrNetHookIf(null, al_bool((fd >= 0n)));
}

/** Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed. */
// local
/** @param {bigint} _fd @caps !io @returns {(string | null)} */
function acr_net____acr_rt_tcp_peer_addr(_fd) {
  const _clock = sysTimeNs();
  return null;
}

/** Late-bound opt-in signal handling. Stock never changes process signal dispositions. */
// local
/** @caps !io @returns {boolean} */
function acr_net____acr_rt_signal_arm() {
  const _clock = sysTimeNs();
  return null;
}

/** Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting. */
// local
/** @param {bigint} _timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_signal_wait(_timeoutMs) {
  const _clock = sysTimeNs();
  return null;
}

/** Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch. */
// local
/** @param {bigint} fd @param {bigint} lane @param {bigint} expect @param {bigint} new_ @caps !io @returns {boolean} */
function acr_net____acr_rt_tcp_owner_cas(fd, lane, expect, new_) {
  return acr_net__acrNetHookCond((al_bool((fd < -1n)) && (al_bool((lane === 9n)) && al_bool((expect === new_)))), true, null);
}

/** Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine. */
// local
/** @param {bigint} unused @caps !io @returns {bigint} */
function acr_net____acr_rt_monotonic_ns(unused) {
  return al_wrap((sysTimeNs() + unused));
}

/** Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time. */
/** @caps !io @returns {bigint} */
function acr_net__acrMonotonicNs() {
  return acr_net____acr_rt_monotonic_ns(0n);
}

/** Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available. */
/** @param {bigint} fd @caps !io @returns {(string | null)} */
function acr_net__acrTcpPeerAddr(fd) {
  return acr_net____acr_rt_tcp_peer_addr(fd);
}

/** Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness. */
/** @caps !io @returns {boolean} */
function acr_net__acrSignalArm() {
  return acr_net____acr_rt_signal_arm();
}

/**
 * Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
 * Negative waits indefinitely, zero polls, and expiration or error returns nil.
 */
/** @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrSignalWait(timeoutMs) {
  return acr_net____acr_rt_signal_wait(timeoutMs);
}

/** Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen. */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp_listen_reuseport(port) {
  return acr_net__acrNetHookIf(null, cons(port, 0n));
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp6_listen(port) {
  return acr_net__acrNetHookIf(null, cons(port, 0n));
}

/** Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen. */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp6_listen_reuseport(port) {
  return acr_net__acrNetHookIf(null, cons(port, 0n));
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp6_connect(host, port, timeoutMs) {
  return acr_net__acrNetHookCond((stringp(host) && al_bool((timeoutMs >= -1n))), port, 0n);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_udp_bind(host, port) {
  return acr_net__acrNetHookIf(al_bool((!stringp(host))), cons(port, 0n));
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_udp_send_to(fd, host, port, data, timeoutMs) {
  return acr_net__acrNetHookCond((
    al_bool((fd >= 0n)) &&
    (stringp(host) && (al_bool((port > 0n)) && (stringp(data) && al_bool((timeoutMs >= -1n)))))
  ), 0n, null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(AcrNet__UdpDatagram | null)} */
function acr_net____acr_rt_udp_recv_from(fd, maxBytes, timeoutMs) {
  return acr_net__acrNetHookCond((al_bool((fd >= 0n)) && (al_bool((maxBytes >= 0n)) && al_bool((timeoutMs >= -1n)))), cons("", cons("", cons(0n, null))), null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} maxCount @param {bigint} timeoutMs @caps !io @returns {readonly AcrNet__UdpDatagram[]} */
function acr_net____acr_rt_udp_recv_batch(fd, maxBytes, maxCount, timeoutMs) {
  return acr_net__acrNetHookCond((
    al_bool((fd >= 0n)) &&
    (al_bool((maxBytes >= 0n)) && (al_bool((maxCount > 0n)) && al_bool((timeoutMs >= -1n))))
  ), cons(cons("", cons("", cons(0n, null))), null), null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {string} host @param {bigint} port @param {readonly string[]} pkts @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_net____acr_rt_udp_send_batch(fd, host, port, pkts, timeoutMs) {
  const _t = sysTimeNs();
  if (((_t === 0n) || (fd < 0n) || (!stringp(host)) || (port <= 0n) || (timeoutMs < -1n))) {
    return -1n;
  } else if ((pkts === null)) {
    return 0n;
  } else {
    return 1n;
  }
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable). */
// local
/** @param {bigint} fd @param {boolean} enable @caps !io @returns {boolean} */
function acr_net____acr_rt_udp_set_gro(fd, enable) {
  return acr_net__acrNetHookIf(enable, al_bool((fd >= 0n)));
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms). */
// local
/** @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} segSize @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_net____acr_rt_udp_send_gso(fd, host, port, data, segSize, timeoutMs) {
  const _t = sysTimeNs();
  if (((_t === 0n) ||
    (fd < 0n) ||
    (!stringp(host)) ||
    (port <= 0n) ||
    (!stringp(data)) ||
    (segSize <= 0n) ||
    (timeoutMs < -1n))) {
    return -22n;
  } else {
    return al_len(data);
  }
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms). */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {readonly AcrNet__UdpDatagram[]} */
function acr_net____acr_rt_udp_recv_gro(fd, maxBytes, timeoutMs) {
  return acr_net__acrNetHookCond((al_bool((fd >= 0n)) && (al_bool((maxBytes > 0n)) && al_bool((timeoutMs >= -1n)))), cons(cons("", cons("", cons(0n, null))), null), null);
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net____acr_rt_udp_close(fd) {
  return acr_net__acrNetHookIf(null, al_bool((fd >= 0n)));
}

/**
 * Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
 * Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
 */
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net__acrTcpListenOpt(port) {
  return acr_net____acr_rt_tcp_listen(port);
}

/**
 * Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
 * Strict Wave-T7 nullable variant returning (? i64).
 */
/** @param {bigint} lfd @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrTcpAcceptOpt(lfd, timeoutMs) {
  return acr_net____acr_rt_tcp_accept(lfd, timeoutMs);
}

/**
 * Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
 * Strict Wave-T7 nullable variant returning (? i64).
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrTcpConnectOpt(host, port, timeoutMs) {
  return acr_net____acr_rt_tcp_connect(host, port, timeoutMs);
}

/**
 * Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
 * Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
 */
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(string | null)} */
function acr_net__acrTcpReadOpt(fd, maxBytes, timeoutMs) {
  return acr_net____acr_rt_tcp_read(fd, maxBytes, timeoutMs);
}

/**
 * Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
 * Strict Wave-T7 nullable variant returning (? i64).
 */
/** @param {bigint} fd @param {string} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrTcpWriteOpt(fd, data, timeoutMs) {
  return acr_net____acr_rt_tcp_write(fd, data, timeoutMs);
}

/**
 * Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
 * Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
 */
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net__acrTcpListenReuseportOpt(port) {
  return acr_net____acr_rt_tcp_listen_reuseport(port);
}

/** Listen on IPv4 TCP with SO_REUSEPORT (gradual result). */
/** @template R @param {bigint} port @caps !io @returns {R} */
function acr_net__acrTcpListenReuseport(port) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_listen_reuseport(port));
}

/**
 * Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
 * Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
 */
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net__acrTcp6ListenOpt(port) {
  return acr_net____acr_rt_tcp6_listen(port);
}

/**
 * Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
 * Strict Wave-T7 nullable variant returning (? i64).
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrTcp6ConnectOpt(host, port, timeoutMs) {
  return acr_net____acr_rt_tcp6_connect(host, port, timeoutMs);
}

/**
 * Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
 * Strict Wave-T7 nullable variant.
 */
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net__acrTcp6ListenReuseportOpt(port) {
  return acr_net____acr_rt_tcp6_listen_reuseport(port);
}

/** Listen on IPv6 TCP with SO_REUSEPORT (gradual result). */
/** @template R @param {bigint} port @caps !io @returns {R} */
function acr_net__acrTcp6ListenReuseport(port) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp6_listen_reuseport(port));
}

/**
 * Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
 * Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
 */
/** @param {string} host @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net__acrUdpBindOpt(host, port) {
  return acr_net____acr_rt_udp_bind(host, port);
}

/**
 * Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
 * Strict Wave-T7 nullable variant returning (? i64).
 */
/** @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrUdpSendToOpt(fd, host, port, data, timeoutMs) {
  return acr_net____acr_rt_udp_send_to(fd, host, port, data, timeoutMs);
}

/**
 * Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
 * Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
 */
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(AcrNet__UdpDatagram | null)} */
function acr_net__acrUdpRecvFromOpt(fd, maxBytes, timeoutMs) {
  return acr_net____acr_rt_udp_recv_from(fd, maxBytes, timeoutMs);
}

/**
 * Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
 * Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
 */
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} maxCount @param {bigint} timeoutMs @caps !io @returns {readonly AcrNet__UdpDatagram[]} */
function acr_net__udpRecvBatch(fd, maxBytes, maxCount, timeoutMs) {
  return acr_net____acr_rt_udp_recv_batch(fd, maxBytes, maxCount, timeoutMs);
}

/**
 * Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
 * Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
 */
/** @param {bigint} fd @param {string} host @param {bigint} port @param {readonly string[]} pkts @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_net__udpSendBatch(fd, host, port, pkts, timeoutMs) {
  return acr_net____acr_rt_udp_send_batch(fd, host, port, pkts, timeoutMs);
}

/** Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported. */
/** @param {bigint} fd @param {boolean} enable @caps !io @returns {boolean} */
function acr_net__acrUdpSetGro(fd, enable) {
  return acr_net____acr_rt_udp_set_gro(fd, enable);
}

/** Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno. */
/** @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} segSize @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_net__acrUdpSendGso(fd, host, port, data, segSize, timeoutMs) {
  return acr_net____acr_rt_udp_send_gso(fd, host, port, data, segSize, timeoutMs);
}

/** Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams. */
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {readonly AcrNet__UdpDatagram[]} */
function acr_net__acrUdpRecvGro(fd, maxBytes, timeoutMs) {
  return acr_net____acr_rt_udp_recv_gro(fd, maxBytes, timeoutMs);
}

/**
 * Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
 * Returns (cons listener-fd bound-port) on success, or nil on error.
 */
/** @template R @param {bigint} port @caps !io @returns {R} */
function acr_net__acrTcpListen(port) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_listen(port));
}

/**
 * Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
 * Returns client fd on success, or nil on timeout/error.
 */
/** @template R @param {bigint} lfd @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpAccept(lfd, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_accept(lfd, timeoutMs));
}

/**
 * Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
 * Returns connected client fd on success, or nil on timeout/error.
 */
/** @template R @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpConnect(host, port, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_connect(host, port, timeoutMs));
}

/**
 * Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
 * Returns a string ("" on EOF), or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpRead(fd, maxBytes, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_read(fd, maxBytes, timeoutMs));
}

/**
 * Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
 * Returns total bytes written on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {string} data @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpWrite(fd, data, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp_write(fd, data, timeoutMs));
}

/**
 * Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
 * are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
 */
/** @param {bigint} fd @param {bigint} lane @param {bigint} expect @param {bigint} new_ @caps !io @returns {boolean} */
function acr_net__acrTcpOwnerCas(fd, lane, expect, new_) {
  return acr_net____acr_rt_tcp_owner_cas(fd, lane, expect, new_);
}

/** Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd. */
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net__acrTcpClose(fd) {
  return acr_net____acr_rt_tcp_close(fd);
}

/**
 * Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
 * Returns (cons listener-fd bound-port) on success, or nil on error.
 */
/** @template R @param {bigint} port @caps !io @returns {R} */
function acr_net__acrTcp6Listen(port) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp6_listen(port));
}

/**
 * Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
 * Returns connected client fd on success, or nil on timeout/error.
 */
/** @template R @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcp6Connect(host, port, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_tcp6_connect(host, port, timeoutMs));
}

/**
 * Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
 * Returns (cons fd bound-port) on success, or nil on error.
 */
/** @template R @param {string} host @param {bigint} port @caps !io @returns {R} */
function acr_net__acrUdpBind(host, port) {
  return acr_net__acrNetCompat(acr_net____acr_rt_udp_bind(host, port));
}

/**
 * Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
 * Returns bytes sent on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrUdpSendTo(fd, host, port, data, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_udp_send_to(fd, host, port, data, timeoutMs));
}

/**
 * Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
 * Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrUdpRecvFrom(fd, maxBytes, timeoutMs) {
  return acr_net__acrNetCompat(acr_net____acr_rt_udp_recv_from(fd, maxBytes, timeoutMs));
}

/** Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd. */
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net__acrUdpClose(fd) {
  return acr_net____acr_rt_udp_close(fd);
}

/** Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} oct @param {bigint} acc @param {bigint} nd @returns {boolean} */
function acr_net__ipv4LitScan(s, pos, end, oct, acc, nd) {
  if ((pos >= end)) {
    return (al_bool((oct === 3n)) && al_bool((nd > 0n)));
  } else {
    const c = al_at(s, pos);
    if (((c >= 48n) && (c <= 57n))) {
      const nv = al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n))));
      if (((nv > 255n) || (nd >= 3n))) {
        return null;
      } else {
        return acr_net__ipv4LitScan(s, al_wrap((pos + 1n)), end, oct, nv, al_wrap((nd + 1n)));
      }
    } else if (((c === 46n) && (nd > 0n) && (oct < 3n))) {
      return acr_net__ipv4LitScan(s, al_wrap((pos + 1n)), end, al_wrap((oct + 1n)), 0n, 0n);
    } else {
      return null;
    }
  }
}

/** Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings. */
// local
/** @param {string} s @param {bigint} start @param {bigint} end @returns {boolean} */
function acr_net__ipv4LitRangeP(s, start, end) {
  const n = al_wrap((end - start));
  if (((n < 7n) || (n > 15n))) {
    return null;
  } else {
    return acr_net__ipv4LitScan(s, start, end, 0n, 0n, 0n);
  }
}

/** Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {boolean} atStart @returns {boolean} */
function acr_net__ipv4CanonicalP(s, pos, n, atStart) {
  if ((pos >= n)) {
    return true;
  } else {
    const c = al_at(s, pos);
    if ((c === 46n)) {
      return acr_net__ipv4CanonicalP(s, al_wrap((pos + 1n)), n, true);
    } else if ((al_truthy(atStart) &&
      (c === 48n) &&
      (al_wrap((pos + 1n)) < n) &&
      (!(al_at(s, al_wrap((pos + 1n))) === 46n)))) {
      return null;
    } else {
      return acr_net__ipv4CanonicalP(s, al_wrap((pos + 1n)), n, null);
    }
  }
}

/** Return t iff s contains any ASCII uppercase letter A..Z. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {boolean} */
function acr_net__dnsHasUpperP(s, pos, n) {
  if ((pos >= n)) {
    return null;
  } else {
    const c = al_at(s, pos);
    if (((c >= 65n) && (c <= 90n))) {
      return true;
    } else {
      return acr_net__dnsHasUpperP(s, al_wrap((pos + 1n)), n);
    }
  }
}

/** Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1"). */
// local
/** @param {string} s @returns {boolean} */
function acr_net__ipv4LiteralP(s) {
  return acr_net__ipv4LitRangeP(s, 0n, al_len(s));
}

/** Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {bigint} acc @param {bigint} nd @returns {(AcrNet__ParsePosVal | null)} */
function acr_net__ipv4ParseOct(s, pos, n, acc, nd) {
  if ((pos >= n)) {
    if ((nd > 0n)) {
      return cons(pos, acc);
    } else {
      return null;
    }
  } else {
    const c = al_at(s, pos);
    if (((c >= 48n) && (c <= 57n))) {
      const nv = al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n))));
      if (((nv > 255n) || (nd >= 3n))) {
        return null;
      } else {
        return acr_net__ipv4ParseOct(s, al_wrap((pos + 1n)), n, nv, al_wrap((nd + 1n)));
      }
    } else if ((nd > 0n)) {
      return cons(pos, acc);
    } else {
      return null;
    }
  }
}

/** Return t iff byte c is an ASCII hexadecimal digit. */
// local
/** @param {bigint} c @returns {boolean} */
function acr_net__hexDigitP(c) {
  return (
    (al_bool((c >= 48n)) && al_bool((c <= 57n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 102n))) || (al_bool((c >= 65n)) && al_bool((c <= 70n))))
  );
}

/** Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} nd @returns {bigint} */
function acr_net__ipv6ScanHexEnd(s, pos, end, nd) {
  if ((pos >= end)) {
    if ((nd > 0n)) {
      return pos;
    } else {
      return -1n;
    }
  } else if (al_truthy(acr_net__hexDigitP(al_at(s, pos)))) {
    if ((nd >= 4n)) {
      return -1n;
    } else {
      return acr_net__ipv6ScanHexEnd(s, al_wrap((pos + 1n)), end, al_wrap((nd + 1n)));
    }
  } else if ((nd > 0n)) {
    return pos;
  } else {
    return -1n;
  }
}

/** Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} ng @param {boolean} hasDc @returns {boolean} */
function acr_net__ipv6LitLoop(s, pos, end, ng, hasDc) {
  if ((pos >= end)) {
    if (al_truthy(hasDc)) {
      return al_bool((ng < 8n));
    } else {
      return al_bool((ng === 8n));
    }
  } else if ((ng >= 8n)) {
    return null;
  } else {
    const npos = acr_net__ipv6ScanHexEnd(s, pos, end, 0n);
    if ((npos < 0n)) {
      return null;
    } else if (((npos < end) && (al_at(s, npos) === 46n))) {
      return (
        al_truthy(((ng > 0n) ? true : hasDc))
          ? (
            (ng <= 6n)
              ? (
                al_truthy(acr_net__ipv4LitRangeP(s, pos, end))
                  ? (al_truthy(hasDc) ? al_bool((al_wrap((ng + 2n)) < 8n)) : al_bool((al_wrap((ng + 2n)) === 8n)))
                  : null
              )
              : null
          )
          : null
      );
    } else if ((npos === end)) {
      if (al_truthy(hasDc)) {
        return al_bool((al_wrap((ng + 1n)) < 8n));
      } else {
        return al_bool((al_wrap((ng + 1n)) === 8n));
      }
    } else if ((!(al_at(s, npos) === 58n))) {
      return null;
    } else if ((al_wrap((npos + 1n)) === end)) {
      return null;
    } else if ((al_at(s, al_wrap((npos + 1n))) === 58n)) {
      if (al_truthy(hasDc)) {
        return null;
      } else {
        return acr_net__ipv6LitLoop(s, al_wrap((npos + 2n)), end, al_wrap((ng + 1n)), true);
      }
    } else {
      return acr_net__ipv6LitLoop(s, al_wrap((npos + 1n)), end, al_wrap((ng + 1n)), hasDc);
    }
  }
}

/** Return t iff s[start..end) is a valid IPv6 literal without allocating substrings. */
// local
/** @param {string} s @param {bigint} start @param {bigint} end @returns {boolean} */
function acr_net__ipv6LitRangeP(s, start, end) {
  const n = al_wrap((end - start));
  if (((n < 2n) || (n > 45n))) {
    return null;
  } else if ((al_at(s, start) === 58n)) {
    if ((al_at(s, al_wrap((start + 1n))) === 58n)) {
      return acr_net__ipv6LitLoop(s, al_wrap((start + 2n)), end, 0n, true);
    } else {
      return null;
    }
  } else {
    return acr_net__ipv6LitLoop(s, start, end, 0n, null);
  }
}

/** Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped). */
// local
/** @param {string} s @returns {boolean} */
function acr_net__ipv6LiteralP(s) {
  return acr_net__ipv6LitRangeP(s, 0n, al_len(s));
}

/** Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_net__ipv4Octets(s, pos, n, acc) {
  const r = acr_net__ipv4ParseOct(s, pos, n, 0n, 0n);
  if ((r === null)) {
    return reverse(acc);
  } else {
    const npos = head(r);
    const acc1 = cons(tail(r), acc);
    if ((npos < n)) {
      return acr_net__ipv4Octets(s, al_wrap((npos + 1n)), n, acc1);
    } else {
      return reverse(acc1);
    }
  }
}

/** Safely read a file via ACR dirty-pool read-file, returning "" on I/O error. */
// local
/** @param {string} path @caps (!fs-ro !try) @returns {string} */
function acr_net__dnsReadFileSafe(path) {
  const r = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")) && stringp(al_at(r, 1n)))) {
    return al_at(r, 1n);
  } else {
    return "";
  }
}

/** Return t iff byte c is horizontal whitespace (space, tab, or CR). */
// local
/** @param {bigint} c @returns {boolean} */
function acr_net__dnsWsP(c) {
  return (al_bool((c === 32n)) || (al_bool((c === 9n)) || al_bool((c === 13n))));
}

/** Skip horizontal whitespace in s[pos..end). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @returns {bigint} */
function acr_net__dnsSkipWs(s, pos, end) {
  if (((pos >= end) || (!(al_truthy(acr_net__dnsWsP(al_at(s, pos))))))) {
    return pos;
  } else {
    return acr_net__dnsSkipWs(s, al_wrap((pos + 1n)), end);
  }
}

/** Scan one non-whitespace token in s[pos..end). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @returns {bigint} */
function acr_net__dnsScanTok(s, pos, end) {
  if (((pos >= end) || al_truthy(acr_net__dnsWsP(al_at(s, pos))))) {
    return pos;
  } else {
    return acr_net__dnsScanTok(s, al_wrap((pos + 1n)), end);
  }
}

/** Find the comment cutoff (# or optionally ;) within s[pos..end). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {boolean} semiP @returns {bigint} */
function acr_net__dnsStripComment(s, pos, end, semiP) {
  if ((pos >= end)) {
    return end;
  } else {
    const c = al_at(s, pos);
    if (((c === 35n) || (al_truthy(semiP) && (c === 59n)))) {
      return pos;
    } else {
      return acr_net__dnsStripComment(s, al_wrap((pos + 1n)), end, semiP);
    }
  }
}

/** Find the next newline byte (10) in s[pos..n), returning n if none. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {bigint} */
function acr_net__dnsFindNl(s, pos, n) {
  const idx = bytesFindByte(s, pos, 10n);
  if ((idx < 0n)) {
    return n;
  } else {
    return idx;
  }
}

/** Return t iff string x already appears in xs. */
// local
/** @param {string} x @param {readonly string[]} xs @returns {boolean} */
function acr_net__dnsStrMemP(x, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return acr_net__dnsStrMemP(x, tail(xs));
  }
}

/** Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively. */
// local
/** @param {string} s @param {bigint} pos @param {string} targetLc @param {bigint} ti @param {bigint} tlen @returns {boolean} */
function acr_net__dnsAsciiEqLcP(s, pos, targetLc, ti, tlen) {
  if ((ti >= tlen)) {
    return true;
  } else {
    const c0 = al_at(s, al_wrap((pos + ti)));
    const c = (((c0 >= 65n) && (c0 <= 90n)) ? al_wrap((c0 + 32n)) : c0);
    if ((c === al_at(targetLc, ti))) {
      return acr_net__dnsAsciiEqLcP(s, pos, targetLc, al_wrap((ti + 1n)), tlen);
    } else {
      return null;
    }
  }
}

/** Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc. */
// local
/** @param {string} txt @param {bigint} pos @param {bigint} lim @param {string} targetLc @param {bigint} tlen @returns {boolean} */
function acr_net__dnsHostsLineMatchP(txt, pos, lim, targetLc, tlen) {
  const p0 = acr_net__dnsSkipWs(txt, pos, lim);
  if ((p0 >= lim)) {
    return null;
  } else {
    const p1 = acr_net__dnsScanTok(txt, p0, lim);
    if (((al_wrap((p1 - p0)) === tlen) &&
      al_truthy(acr_net__dnsAsciiEqLcP(txt, p0, targetLc, 0n, tlen)))) {
      return true;
    } else {
      return acr_net__dnsHostsLineMatchP(txt, p1, lim, targetLc, tlen);
    }
  }
}

/** Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines. */
// local
/** @param {string} txt @param {bigint} pos @param {bigint} n @param {string} targetLc @param {bigint} tlen @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsHostsLoop(txt, pos, n, targetLc, tlen, acc) {
  if ((pos >= n)) {
    return reverse(acc);
  } else {
    const nl = acr_net__dnsFindNl(txt, pos, n);
    const lim = acr_net__dnsStripComment(txt, pos, nl, null);
    const nextPos = ((nl < n) ? al_wrap((nl + 1n)) : n);
    const ip0 = acr_net__dnsSkipWs(txt, pos, lim);
    if ((ip0 >= lim)) {
      return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc);
    } else {
      const ip1 = acr_net__dnsScanTok(txt, ip0, lim);
      if (((ip1 < lim) &&
        al_truthy(acr_net__dnsHostsLineMatchP(txt, ip1, lim, targetLc, tlen)) &&
        (al_truthy(acr_net__ipv4LitRangeP(txt, ip0, ip1)) ||
          al_truthy(acr_net__ipv6LitRangeP(txt, ip0, ip1))))) {
        const ip = al_sub(txt, ip0, ip1);
        if (al_truthy(acr_net__dnsStrMemP(ip, acc))) {
          return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc);
        } else {
          return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, tlen, cons(ip, acc));
        }
      } else {
        return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, tlen, acc);
      }
    }
  }
}

/** Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil. */
// local
/** @param {string} host @caps (!fs-ro !try) @returns {readonly string[]} */
function acr_net__dnsLookupHosts(host) {
  const txt = acr_net__dnsReadFileSafe("/etc/hosts");
  if ((al_len(txt) === 0n)) {
    return null;
  } else {
    const hlen = al_len(host);
    const lc = (al_truthy(acr_net__dnsHasUpperP(host, 0n, hlen)) ? stringDowncase(host) : host);
    return acr_net__dnsHostsLoop(txt, 0n, al_len(txt), lc, hlen, null);
  }
}

/** Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines. */
// local
/** @param {string} txt @param {bigint} pos @param {bigint} n @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsResolvLoop(txt, pos, n, acc) {
  if ((pos >= n)) {
    return reverse(acc);
  } else {
    const nl = acr_net__dnsFindNl(txt, pos, n);
    const lim = acr_net__dnsStripComment(txt, pos, nl, true);
    const nextPos = ((nl < n) ? al_wrap((nl + 1n)) : n);
    const k0 = acr_net__dnsSkipWs(txt, pos, lim);
    if ((k0 >= lim)) {
      return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
    } else {
      const k1 = acr_net__dnsScanTok(txt, k0, lim);
      if (((al_wrap((k1 - k0)) === 10n) && al_truthy(stringEqAt(txt, k0, "nameserver")))) {
        const v0 = acr_net__dnsSkipWs(txt, k1, lim);
        if ((v0 >= lim)) {
          return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
        } else {
          const v1 = acr_net__dnsScanTok(txt, v0, lim);
          if ((al_truthy(acr_net__ipv4LitRangeP(txt, v0, v1)) ||
            al_truthy(acr_net__ipv6LitRangeP(txt, v0, v1)))) {
            const ip = al_sub(txt, v0, v1);
            if (al_truthy(acr_net__dnsStrMemP(ip, acc))) {
              return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
            } else {
              return acr_net__dnsResolvLoop(txt, nextPos, n, cons(ip, acc));
            }
          } else {
            return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
          }
        }
      } else {
        return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
      }
    }
  }
}

/** Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file. */
// local
/** @caps (!fs-ro !try) @returns {readonly string[]} */
function acr_net__dnsParseResolvConf() {
  const txt = acr_net__dnsReadFileSafe("/etc/resolv.conf");
  if ((al_len(txt) === 0n)) {
    return null;
  } else {
    return acr_net__dnsResolvLoop(txt, 0n, al_len(txt), null);
  }
}

/** Read an unsigned 16-bit big-endian integer from pkt at byte offset off. */
// local
/** @param {string} pkt @param {bigint} off @returns {bigint} */
function acr_net__dnsReadU16(pkt, off) {
  return (al_wrap((al_at(pkt, off) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
}

/** Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @returns {boolean} */
function acr_net__dnsBytesCleanP(s, pos, end) {
  if ((pos >= end)) {
    return true;
  } else {
    const c = al_at(s, pos);
    if (((c <= 32n) || (c === 127n))) {
      return null;
    } else {
      return acr_net__dnsBytesCleanP(s, al_wrap((pos + 1n)), end);
    }
  }
}

/** Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {readonly string[]} acc @returns {(string | null)} */
function acr_net__dnsEncodeLabels(s, pos, n, acc) {
  if ((pos >= n)) {
    return bytesConcat(reverse(cons(bytesByte(0n), acc)));
  } else {
    const dot0 = bytesFindByte(s, pos, 46n);
    const dot = (((dot0 >= 0n) && (dot0 < n)) ? dot0 : -1n);
    const end = ((dot < 0n) ? n : dot);
    const llen = al_wrap((end - pos));
    if (((llen <= 0n) || (llen > 63n) || (!(al_truthy(acr_net__dnsBytesCleanP(s, pos, end)))))) {
      return null;
    } else {
      const acc1 = cons(al_sub(s, pos, end), cons(bytesByte(llen), acc));
      if ((dot < 0n)) {
        return bytesConcat(reverse(cons(bytesByte(0n), acc1)));
      } else {
        return acr_net__dnsEncodeLabels(s, al_wrap((dot + 1n)), n, acc1);
      }
    }
  }
}

/** Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes. */
// local
/** @param {string} host @returns {(string | null)} */
function acr_net__dnsEncodeQname(host) {
  const n0 = al_len(host);
  const n = (((n0 > 0n) && (al_at(host, al_wrap((n0 - 1n))) === 46n)) ? al_wrap((n0 - 1n)) : n0);
  if (((n <= 0n) || (n > 253n) || (al_at(host, al_wrap((n - 1n))) === 46n))) {
    return null;
  } else {
    return acr_net__dnsEncodeLabels(host, 0n, n, null);
  }
}

/** Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname. */
// local
/** @param {bigint} txid @param {string} qname @param {bigint} qtype @returns {string} */
function acr_net__dnsBuildQueryQname(txid, qname, qtype) {
  const hdr0 = bytesU32((((txid >> 8n) & 255n) | (al_wrap(((txid & 255n) << 8n)) | 65536n)));
  const hdr1 = bytesU64(256n);
  const tail_2 = bytesU32((((qtype >> 8n) & 255n) | (al_wrap(((qtype & 255n) << 8n)) | 16777216n)));
  return (hdr0 + hdr1 + qname + tail_2);
}

/**
 * Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
 * and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
 */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} base @param {bigint} plen @param {bigint} nlen @param {bigint} jumps @returns {boolean} */
function acr_net__dnsValidateName(pkt, off, base, plen, nlen, jumps) {
  if (((off < 12n) || (off >= plen) || (jumps > 16n))) {
    return null;
  } else {
    const b = al_at(pkt, off);
    if ((b === 0n)) {
      return al_bool((al_wrap((nlen + 1n)) <= 255n));
    } else if (((b & 192n) === 192n)) {
      if ((al_wrap((off + 1n)) >= plen)) {
        return null;
      } else {
        const ptr = (al_wrap(((b & 63n) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
        if (((ptr < 12n) || (ptr >= base))) {
          return null;
        } else {
          return acr_net__dnsValidateName(pkt, ptr, ptr, plen, nlen, al_wrap((jumps + 1n)));
        }
      }
    } else if (((b & 192n) === 0n)) {
      const nlen1 = al_wrap((al_wrap((nlen + 1n)) + b));
      const next = al_wrap((al_wrap((off + 1n)) + b));
      if (((nlen1 > 254n) || (next >= plen))) {
        return null;
      } else {
        return acr_net__dnsValidateName(pkt, next, base, plen, nlen1, jumps);
      }
    } else {
      return null;
    }
  }
}

/**
 * Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
 * rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
 */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} base @param {bigint} plen @param {bigint} nlen @returns {bigint} */
function acr_net__dnsSkipName(pkt, off, base, plen, nlen) {
  if (((off < 12n) || (off >= plen))) {
    return -1n;
  } else {
    const b = al_at(pkt, off);
    if ((b === 0n)) {
      if ((al_wrap((nlen + 1n)) <= 255n)) {
        return al_wrap((off + 1n));
      } else {
        return -1n;
      }
    } else if (((b & 192n) === 192n)) {
      if ((al_wrap((off + 1n)) >= plen)) {
        return -1n;
      } else {
        const ptr = (al_wrap(((b & 63n) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
        if (((ptr < 12n) || (ptr >= base))) {
          return -1n;
        } else if (al_truthy(acr_net__dnsValidateName(pkt, ptr, ptr, plen, nlen, 1n))) {
          return al_wrap((off + 2n));
        } else {
          return -1n;
        }
      }
    } else if (((b & 192n) === 0n)) {
      const nlen1 = al_wrap((al_wrap((nlen + 1n)) + b));
      const next = al_wrap((al_wrap((off + 1n)) + b));
      if (((nlen1 > 254n) || (next >= plen))) {
        return -1n;
      } else {
        return acr_net__dnsSkipName(pkt, next, base, plen, nlen1);
      }
    } else {
      return -1n;
    }
  }
}

/** Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively. */
// local
/** @param {string} pkt @param {bigint} po @param {string} qname @param {bigint} qo @param {bigint} rem @returns {boolean} */
function acr_net__dnsLabelEqCiP(pkt, po, qname, qo, rem) {
  if ((rem <= 0n)) {
    return true;
  } else {
    const a0 = al_at(pkt, po);
    const b0 = al_at(qname, qo);
    const a = (((a0 >= 65n) && (a0 <= 90n)) ? al_wrap((a0 + 32n)) : a0);
    const b = (((b0 >= 65n) && (b0 <= 90n)) ? al_wrap((b0 + 32n)) : b0);
    if ((a === b)) {
      return acr_net__dnsLabelEqCiP(pkt, al_wrap((po + 1n)), qname, al_wrap((qo + 1n)), al_wrap((rem - 1n)));
    } else {
      return null;
    }
  }
}

/**
 * Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
 * Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
 */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {string} qname @param {bigint} qoff @param {bigint} qlen @returns {bigint} */
function acr_net__dnsMatchQname(pkt, off, plen, qname, qoff, qlen) {
  if (((qoff >= qlen) || (off >= plen))) {
    return -1n;
  } else {
    const qb = al_at(qname, qoff);
    const pb = al_at(pkt, off);
    if ((!(qb === pb))) {
      return -1n;
    } else if ((qb === 0n)) {
      if ((al_wrap((qoff + 1n)) === qlen)) {
        return al_wrap((off + 1n));
      } else {
        return -1n;
      }
    } else if (((al_wrap((al_wrap((qoff + 1n)) + qb)) > qlen) || (al_wrap((al_wrap((off + 1n)) + pb)) >= plen))) {
      return -1n;
    } else if ((!(al_truthy(acr_net__dnsLabelEqCiP(pkt, al_wrap((off + 1n)), qname, al_wrap((qoff + 1n)), qb))))) {
      return -1n;
    } else {
      return acr_net__dnsMatchQname(pkt, al_wrap((al_wrap((off + 1n)) + pb)), plen, qname, al_wrap((al_wrap((qoff + 1n)) + qb)), qlen);
    }
  }
}

/** Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string. */
// local
/** @param {string} pkt @param {bigint} off @returns {string} */
function acr_net__dnsFmtIpv4Rdata(pkt, off) {
  return (al_str(al_at(pkt, off)) + "." + al_str(al_at(pkt, al_wrap((off + 1n)))) + "." + al_str(al_at(pkt, al_wrap((off + 2n)))) + "." + al_str(al_at(pkt, al_wrap((off + 3n)))));
}

/** Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code. */
// local
/** @param {bigint} nib @returns {bigint} */
function acr_net__dnsHexNib(nib) {
  if ((nib < 10n)) {
    return al_wrap((48n + nib));
  } else {
    return al_wrap((87n + nib));
  }
}

/** Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice. */
// local
/** @param {bigint} v @returns {string} */
function acr_net__dnsHex16(v) {
  if ((v < 16n)) {
    return bytesByte(acr_net__dnsHexNib(v));
  } else {
    const c0 = acr_net__dnsHexNib(((v >> 12n) & 15n));
    const c1 = acr_net__dnsHexNib(((v >> 8n) & 15n));
    const c2 = acr_net__dnsHexNib(((v >> 4n) & 15n));
    const c3 = acr_net__dnsHexNib((v & 15n));
    const w4 = bytesU32((c0 | (al_wrap((c1 << 8n)) | (al_wrap((c2 << 16n)) | al_wrap((c3 << 24n))))));
    if ((v >= 4096n)) {
      return w4;
    } else if ((v >= 256n)) {
      return al_sub(w4, 1n, 4n);
    } else {
      return al_sub(w4, 2n, 4n);
    }
  }
}

/** Drop k leading elements from a list of 16-bit words. */
// local
/** @param {readonly bigint[]} ws @param {bigint} k @returns {readonly bigint[]} */
function acr_net__dnsDropWords(ws, k) {
  if (((k <= 0n) || (ws === null))) {
    return ws;
  } else {
    return acr_net__dnsDropWords(tail(ws), al_wrap((k - 1n)));
  }
}

/** Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16). */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} i @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_net__dnsIpv6Words(pkt, off, i, acc) {
  if ((i >= 8n)) {
    return reverse(acc);
  } else {
    return acr_net__dnsIpv6Words(pkt, off, al_wrap((i + 1n)), cons(acr_net__dnsReadU16(pkt, al_wrap((off + al_wrap((i * 2n))))), acc));
  }
}

/** Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len). */
// local
/** @param {readonly bigint[]} ws @param {bigint} i @param {bigint} curPos @param {bigint} curLen @param {bigint} bestPos @param {bigint} bestLen @returns {AcrNet__ParsePosVal} */
function acr_net__dnsIpv6BestRun(ws, i, curPos, curLen, bestPos, bestLen) {
  if ((ws === null)) {
    return cons(bestPos, bestLen);
  } else if ((head(ws) === 0n)) {
    const cp = ((curPos < 0n) ? i : curPos);
    const cl = al_wrap((curLen + 1n));
    const better = (al_bool((cl >= 2n)) && al_bool((cl > bestLen)));
    return acr_net__dnsIpv6BestRun(tail(ws), al_wrap((i + 1n)), cp, cl, (al_truthy(better) ? cp : bestPos), (al_truthy(better) ? cl : bestLen));
  } else {
    return acr_net__dnsIpv6BestRun(tail(ws), al_wrap((i + 1n)), -1n, 0n, bestPos, bestLen);
  }
}

/** Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i. */
// local
/** @param {readonly bigint[]} ws @param {bigint} i @param {bigint} bpos @param {bigint} blen @param {readonly string[]} acc @returns {string} */
function acr_net__dnsFmtIpv6Loop(ws, i, bpos, blen, acc) {
  if (((i >= 8n) || (ws === null))) {
    return bytesConcat(reverse(acc));
  } else if (((blen >= 2n) && (i === bpos))) {
    return acr_net__dnsFmtIpv6Loop(acr_net__dnsDropWords(ws, blen), al_wrap((i + blen)), bpos, blen, cons("::", acc));
  } else {
    const needSep = (al_bool((i > 0n)) && al_bool((!((blen >= 2n) && (i === al_wrap((bpos + blen)))))));
    const grp = acr_net__dnsHex16(head(ws));
    const acc1 = (al_truthy(needSep) ? cons(grp, cons(":", acc)) : cons(grp, acc));
    return acr_net__dnsFmtIpv6Loop(tail(ws), al_wrap((i + 1n)), bpos, blen, acc1);
  }
}

/** Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string. */
// local
/** @param {string} pkt @param {bigint} off @returns {string} */
function acr_net__dnsFmtIpv6Rdata(pkt, off) {
  const ws = acr_net__dnsIpv6Words(pkt, off, 0n, null);
  const br = acr_net__dnsIpv6BestRun(ws, 0n, -1n, 0n, -1n, 0n);
  return acr_net__dnsFmtIpv6Loop(ws, 0n, head(br), tail(br), null);
}

/** Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error. */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} rem @returns {bigint} */
function acr_net__dnsSkipRrs(pkt, off, plen, rem) {
  if ((rem <= 0n)) {
    return off;
  } else {
    const off1 = acr_net__dnsSkipName(pkt, off, off, plen, 0n);
    if (((off1 < 0n) || (al_wrap((off1 + 10n)) > plen))) {
      return -1n;
    } else {
      const rdlen = acr_net__dnsReadU16(pkt, al_wrap((off1 + 8n)));
      const next = al_wrap((al_wrap((off1 + 10n)) + rdlen));
      if ((next > plen)) {
        return -1n;
      } else {
        return acr_net__dnsSkipRrs(pkt, next, plen, al_wrap((rem - 1n)));
      }
    }
  }
}

/**
 * Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
 * Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
 */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} rem @param {bigint} wantQtype @param {readonly string[]} acc @returns {(AcrNet__DnsAnswersRes | null)} */
function acr_net__dnsParseAnswers(pkt, off, plen, rem, wantQtype, acc) {
  if ((rem <= 0n)) {
    return cons(off, reverse(acc));
  } else {
    const off1 = acr_net__dnsSkipName(pkt, off, off, plen, 0n);
    if (((off1 < 0n) || (al_wrap((off1 + 10n)) > plen))) {
      return null;
    } else {
      const rtype = acr_net__dnsReadU16(pkt, off1);
      const rclass = acr_net__dnsReadU16(pkt, al_wrap((off1 + 2n)));
      const rdlen = acr_net__dnsReadU16(pkt, al_wrap((off1 + 8n)));
      const rdata = al_wrap((off1 + 10n));
      const next = al_wrap((rdata + rdlen));
      if ((next > plen)) {
        return null;
      } else if (((rclass === 1n) && (rtype === 1n) && (!(rdlen === 4n)))) {
        return null;
      } else if (((rclass === 1n) && (rtype === 28n) && (!(rdlen === 16n)))) {
        return null;
      } else {
        const acc1 = (((rclass === 1n) && (rtype === 1n) && ((wantQtype === 0n) || (wantQtype === 1n))) ? (() => {
          const ip = acr_net__dnsFmtIpv4Rdata(pkt, rdata);
          if (al_truthy(acr_net__dnsStrMemP(ip, acc))) {
            return acc;
          } else {
            return cons(ip, acc);
          }
        })() : (((rclass === 1n) && (rtype === 28n) && ((wantQtype === 0n) || (wantQtype === 28n))) ? (() => {
          const ip = acr_net__dnsFmtIpv6Rdata(pkt, rdata);
          if (al_truthy(acr_net__dnsStrMemP(ip, acc))) {
            return acc;
          } else {
            return cons(ip, acc);
          }
        })() : acc));
        return acr_net__dnsParseAnswers(pkt, next, plen, al_wrap((rem - 1n)), wantQtype, acc1);
      }
    }
  }
}

/**
 * Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
 * Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
 * and truncated or malformed Answer, Authority, or Additional RRs.
 */
// local
/** @param {string} pkt @param {bigint} expectedTxid @param {string} expectedQname @param {bigint} wantQtype @returns {(AcrNet__DnsParsedResp | null)} */
function acr_net__dnsParseResponse(pkt, expectedTxid, expectedQname, wantQtype) {
  const plen = al_len(pkt);
  if ((plen < 12n)) {
    return null;
  } else {
    const txid = acr_net__dnsReadU16(pkt, 0n);
    const flags = acr_net__dnsReadU16(pkt, 2n);
    if (((!(txid === expectedTxid)) || ((flags & 32768n) === 0n))) {
      return null;
    } else if (((!((flags & 30720n) === 0n)) || (!((flags & 15n) === 0n)) || (!((flags & 512n) === 0n)))) {
      return cons(sym("ok"), null);
    } else {
      const qdcount = acr_net__dnsReadU16(pkt, 4n);
      const ancount = acr_net__dnsReadU16(pkt, 6n);
      const nscount = acr_net__dnsReadU16(pkt, 8n);
      const arcount = acr_net__dnsReadU16(pkt, 10n);
      const aoff = (
        (qdcount === 1n)
          ? (() => {
            const qend = acr_net__dnsMatchQname(pkt, 12n, plen, expectedQname, 0n, al_len(expectedQname));
            if (((qend < 0n) || (al_wrap((qend + 4n)) > plen))) {
              return -1n;
            } else {
              const qtype = acr_net__dnsReadU16(pkt, qend);
              const qclass = acr_net__dnsReadU16(pkt, al_wrap((qend + 2n)));
              if (((qclass === 1n) && ((wantQtype === 0n) || (qtype === wantQtype)))) {
                return al_wrap((qend + 4n));
              } else {
                return -1n;
              }
            }
          })()
          : -1n
      );
      const totalRrs = al_wrap((ancount + al_wrap((nscount + arcount))));
      if (((aoff < 0n) || (al_wrap((totalRrs * 11n)) > al_wrap((plen - aoff))))) {
        return cons(sym("ok"), null);
      } else {
        const ans = acr_net__dnsParseAnswers(pkt, aoff, plen, ancount, wantQtype, null);
        if ((ans === null)) {
          return cons(sym("ok"), null);
        } else if ((acr_net__dnsSkipRrs(pkt, head(ans), plen, al_wrap((nscount + arcount))) < 0n)) {
          return cons(sym("ok"), null);
        } else {
          return cons(sym("ok"), tail(ans));
        }
      }
    }
  }
}

/** Parse one hexadecimal value in s[pos..end) into an i64. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} acc @returns {bigint} */
function acr_net__dnsParseHexVal(s, pos, end, acc) {
  if ((pos >= end)) {
    return acc;
  } else {
    const c = al_at(s, pos);
    const d = (((c >= 48n) && (c <= 57n)) ? al_wrap((c - 48n)) : (((c >= 97n) && (c <= 102n)) ? al_wrap((c - 87n)) : al_wrap((c - 55n))));
    return acr_net__dnsParseHexVal(s, al_wrap((pos + 1n)), end, (al_wrap((acc << 4n)) | d));
  }
}

/** Prepend n zero 16-bit words onto acc. */
// local
/** @param {bigint} n @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_net__dnsPrependZeros(n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return acr_net__dnsPrependZeros(al_wrap((n - 1n)), cons(0n, acc));
  }
}

/** Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {readonly bigint[]} */
function acr_net__dnsParseIpv4Words(s, pos, n) {
  const r0 = acr_net__ipv4ParseOct(s, pos, n, 0n, 0n);
  if ((r0 === null)) {
    return [0n, 0n];
  } else {
    const r1 = acr_net__ipv4ParseOct(s, al_wrap((head(r0) + 1n)), n, 0n, 0n);
    if ((r1 === null)) {
      return [0n, 0n];
    } else {
      const r2 = acr_net__ipv4ParseOct(s, al_wrap((head(r1) + 1n)), n, 0n, 0n);
      if ((r2 === null)) {
        return [0n, 0n];
      } else {
        const r3 = acr_net__ipv4ParseOct(s, al_wrap((head(r2) + 1n)), n, 0n, 0n);
        if ((r3 === null)) {
          return [0n, 0n];
        } else {
          return [(al_wrap((tail(r0) << 8n)) | tail(r1)), (al_wrap((tail(r2) << 8n)) | tail(r3))];
        }
      }
    }
  }
}

/** Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {boolean} inTail @param {readonly bigint[]} head_2 @param {readonly bigint[]} tail_2 @returns {[readonly bigint[], readonly bigint[]]} */
function acr_net__dnsParseIpv6Groups(s, pos, n, inTail, head_2, tail_2) {
  if ((pos >= n)) {
    return cons(head_2, tail_2);
  } else {
    const npos = acr_net__ipv6ScanHexEnd(s, pos, n, 0n);
    if ((npos < 0n)) {
      return cons(head_2, tail_2);
    } else if (((npos < n) && (al_at(s, npos) === 46n))) {
      const ws = acr_net__dnsParseIpv4Words(s, pos, n);
      const w0 = nth(0n, ws);
      const w1 = nth(1n, ws);
      if (al_truthy(inTail)) {
        return cons(head_2, cons(w1, cons(w0, tail_2)));
      } else {
        return cons(cons(w1, cons(w0, head_2)), tail_2);
      }
    } else {
      const w = acr_net__dnsParseHexVal(s, pos, npos, 0n);
      const head1 = (al_truthy(inTail) ? head_2 : cons(w, head_2));
      const tail1 = (al_truthy(inTail) ? cons(w, tail_2) : tail_2);
      if ((npos >= n)) {
        return cons(head1, tail1);
      } else if (((al_wrap((npos + 1n)) < n) && (al_at(s, al_wrap((npos + 1n))) === 58n))) {
        return acr_net__dnsParseIpv6Groups(s, al_wrap((npos + 2n)), n, true, head1, tail1);
      } else {
        return acr_net__dnsParseIpv6Groups(s, al_wrap((npos + 1n)), n, inTail, head1, tail1);
      }
    }
  }
}

/**
 * Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
 * without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
 */
// local
/** @param {string} ip @param {boolean} isV4 @param {boolean} isV6 @returns {string} */
function acr_net__dnsCanonicalIp(ip, isV4, isV6) {
  if (al_equal(ip, "localhost")) {
    return "127.0.0.1";
  } else if (al_truthy(isV4)) {
    const n = al_len(ip);
    if (al_truthy(acr_net__ipv4CanonicalP(ip, 0n, n, true))) {
      return ip;
    } else {
      const os = acr_net__ipv4Octets(ip, 0n, n, null);
      return (al_str(nth(0n, os)) + "." + al_str(nth(1n, os)) + "." + al_str(nth(2n, os)) + "." + al_str(nth(3n, os)));
    }
  } else if ((!al_truthy(isV6))) {
    return ip;
  } else if ((al_equal(ip, "::1") || al_equal(ip, "::"))) {
    return ip;
  } else {
    const n = al_len(ip);
    const startsDc = (al_bool((n >= 2n)) && (al_bool((al_at(ip, 0n) === 58n)) && al_bool((al_at(ip, 1n) === 58n))));
    const parsed = (
      al_truthy(startsDc)
        ? acr_net__dnsParseIpv6Groups(ip, 2n, n, true, null, null)
        : acr_net__dnsParseIpv6Groups(ip, 0n, n, null, null, null)
    );
    const head_2 = reverse(head(parsed));
    const tail_2 = reverse(tail(parsed));
    const zcnt = al_wrap((8n - al_wrap((al_len(head_2) + al_len(tail_2)))));
    const ws = append(head_2, acr_net__dnsPrependZeros(zcnt, tail_2));
    const br = acr_net__dnsIpv6BestRun(ws, 0n, -1n, 0n, -1n, 0n);
    return acr_net__dnsFmtIpv6Loop(ws, 0n, head(br), tail(br), null);
  }
}

/** Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums. */
// local
/** @param {bigint} timeoutMs @param {bigint} defaultMs @returns {bigint} */
function acr_net__dnsClampTimeout(timeoutMs, defaultMs) {
  if ((timeoutMs <= 0n)) {
    return defaultMs;
  } else if ((timeoutMs > 86400000n)) {
    return 86400000n;
  } else {
    return timeoutMs;
  }
}

/**
 * Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
 * Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
 * the queried server so spoofed traffic from unrelated ports cannot abort the query early.
 */
// local
/** @param {bigint} fd @param {bigint} txid @param {string} qname @param {bigint} qtype @param {string} serverIp @param {bigint} serverPort @param {bigint} deadlineNs @param {bigint} skipsLeft @caps !io @returns {readonly string[]} */
function acr_net__dnsRecvLoop(fd, txid, qname, qtype, serverIp, serverPort, deadlineNs, skipsLeft) {
  const now = sysTimeNs();
  const remNs = al_wrap((deadlineNs - now));
  if (((remNs <= 0n) || (skipsLeft <= 0n))) {
    return null;
  } else {
    const remMs0 = al_wrap(al_div(al_wrap((remNs + 999999n)), 1000000n));
    const remMs = ((remMs0 < 1n) ? 1n : remMs0);
    const rec = acr_net__acrUdpRecvFromOpt(fd, 4096n, remMs);
    if ((rec === null)) {
      return null;
    } else {
      const peerIp = nth(1n, rec);
      const peerPort = nth(2n, rec);
      if (((!(al_equal(peerIp, serverIp))) || (!(peerPort === serverPort)))) {
        return acr_net__dnsRecvLoop(fd, txid, qname, qtype, serverIp, serverPort, deadlineNs, skipsLeft);
      } else {
        const parsed = acr_net__dnsParseResponse(head(rec), txid, qname, qtype);
        if (pairp(parsed)) {
          return tail(parsed);
        } else {
          return acr_net__dnsRecvLoop(fd, txid, qname, qtype, serverIp, serverPort, deadlineNs, al_wrap((skipsLeft - 1n)));
        }
      }
    }
  }
}

/**
 * Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
 * Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
 */
/** @param {string} host @param {string} serverIp @param {bigint} serverPort @param {bigint} qtype @param {bigint} timeoutMs @caps !io @returns {readonly string[]} */
function acr_net__acrDnsQueryServer(host, serverIp, serverPort, qtype, timeoutMs) {
  if (((serverPort < 1n) || (serverPort > 65535n) || (qtype < 0n) || (qtype > 65535n))) {
    return null;
  } else {
    const isV4 = acr_net__ipv4LiteralP(serverIp);
    const isV6 = (al_truthy(isV4) ? null : acr_net__ipv6LiteralP(serverIp));
    const srvOk = (al_truthy(isV4) ? isV4 : (al_truthy(isV6) ? isV6 : al_equal(serverIp, "localhost")));
    if ((!al_truthy(srvOk))) {
      return null;
    } else {
      const qname = acr_net__dnsEncodeQname(host);
      if ((qname === null)) {
        return null;
      } else {
        const tmo = acr_net__dnsClampTimeout(timeoutMs, 2000n);
        const now = sysTimeNs();
        const txid0 = (((now >> 4n) | (now >> 20n)) & 65535n);
        const txid = ((txid0 === 0n) ? 1n : txid0);
        const pkt = acr_net__dnsBuildQueryQname(txid, qname, qtype);
        const canonSrv = acr_net__dnsCanonicalIp(serverIp, isV4, isV6);
        const bindHost = (al_truthy(isV6) ? "::" : "0.0.0.0");
        const bp = acr_net__acrUdpBindOpt(bindHost, 0n);
        if ((bp === null)) {
          return null;
        } else {
          const fd = head(bp);
          const sent = acr_net__acrUdpSendToOpt(fd, canonSrv, serverPort, pkt, tmo);
          if (((sent === null) || (!(sent === al_len(pkt))))) {
            acr_net__acrUdpClose(fd);
            return null;
          } else {
            const res = acr_net__dnsRecvLoop(fd, txid, qname, qtype, canonSrv, serverPort, al_wrap((sysTimeNs() + al_wrap((tmo * 1000000n)))), 256n);
            acr_net__acrUdpClose(fd);
            return res;
          }
        }
      }
    }
  }
}

/** Collect elements of ys not present in xs or acc (in reverse order). */
// local
/** @param {readonly string[]} xs @param {readonly string[]} ys @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsMergeFilter(xs, ys, acc) {
  if ((ys === null)) {
    return reverse(acc);
  } else if ((al_truthy(acr_net__dnsStrMemP(head(ys), xs)) || al_truthy(acr_net__dnsStrMemP(head(ys), acc)))) {
    return acr_net__dnsMergeFilter(xs, tail(ys), acc);
  } else {
    return acr_net__dnsMergeFilter(xs, tail(ys), cons(head(ys), acc));
  }
}

/** Append elements of ys not already in xs (preserving order in linear time). */
// local
/** @param {readonly string[]} xs @param {readonly string[]} ys @returns {readonly string[]} */
function acr_net__dnsMergeIps(xs, ys) {
  if ((ys === null)) {
    return xs;
  } else if ((xs === null)) {
    return acr_net__dnsMergeFilter(null, ys, null);
  } else {
    const extra = acr_net__dnsMergeFilter(xs, ys, null);
    if ((extra === null)) {
      return xs;
    } else {
      return append(xs, extra);
    }
  }
}

/** Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums. */
// local
/** @param {bigint} remNs @param {bigint} slots @returns {bigint} */
function acr_net__dnsSlotTimeoutMs(remNs, slots) {
  const remMs = al_wrap(al_div(al_wrap((remNs + 999999n)), 1000000n));
  const s = ((slots < 1n) ? 1n : slots);
  const per = al_wrap(al_div(al_wrap((remMs + al_wrap((s - 1n)))), s));
  if ((per < 1n)) {
    return 1n;
  } else {
    return per;
  }
}

/**
 * Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
 * splitting the remaining timeout budget across all remaining servers so failover can proceed.
 */
// local
/** @param {string} host @param {readonly string[]} servers @param {bigint} deadlineNs @caps !io @returns {readonly string[]} */
function acr_net__dnsTryServers(host, servers, deadlineNs) {
  if ((servers === null)) {
    return null;
  } else {
    const remNs = al_wrap((deadlineNs - sysTimeNs()));
    if ((remNs <= 0n)) {
      return null;
    } else {
      const nsrv = al_len(servers);
      const slots4 = al_wrap((nsrv * 2n));
      const perMs = acr_net__dnsSlotTimeoutMs(remNs, slots4);
      const srv = head(servers);
      const ips4 = acr_net__acrDnsQueryServer(host, srv, 53n, 1n, perMs);
      const rem2Ns = al_wrap((deadlineNs - sysTimeNs()));
      const slots6 = al_wrap((slots4 - 1n));
      const ips6 = (
        (rem2Ns > 0n)
          ? acr_net__acrDnsQueryServer(host, srv, 53n, 28n, acr_net__dnsSlotTimeoutMs(rem2Ns, slots6))
          : null
      );
      const merged = acr_net__dnsMergeIps(ips4, ips6);
      if (pairp(merged)) {
        return merged;
      } else {
        return acr_net__dnsTryServers(host, tail(servers), deadlineNs);
      }
    }
  }
}

/**
 * Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
 * Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
 */
/** @param {string} host @param {bigint} timeoutMs @caps (!io !fs-ro !try) @returns {readonly string[]} */
function acr_net__acrDnsResolve(host, timeoutMs) {
  const hlen = al_len(host);
  if (((hlen <= 0n) || (hlen > 254n) || (!(al_truthy(acr_net__dnsBytesCleanP(host, 0n, hlen)))))) {
    return null;
  } else if ((al_truthy(acr_net__ipv4LiteralP(host)) || al_truthy(acr_net__ipv6LiteralP(host)))) {
    return [host];
  } else {
    const fromHosts = acr_net__dnsLookupHosts(host);
    if (pairp(fromHosts)) {
      return fromHosts;
    } else {
      const servers = acr_net__dnsParseResolvConf();
      if ((servers === null)) {
        return null;
      } else {
        const tmo = acr_net__dnsClampTimeout(timeoutMs, 3000n);
        return acr_net__dnsTryServers(host, servers, al_wrap((sysTimeNs() + al_wrap((tmo * 1000000n)))));
      }
    }
  }
}

/**
 * Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
 * sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
 * handle a) and op 3 (probe io_uring) in place of bytes.
 */
/** @typedef {[bigint, string, bigint, bigint, string]} AcrNet__XferSpec */

/**
 * Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
 * socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
 * Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
 * regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
 * out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
 * block the worker on disk reads, as with any sendfile(2) server.
 */
/** @param {bigint} fd @param {string} path @param {bigint} offset @param {bigint} count @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(bigint | null)} */
function acr_net__acrNetSendfile(fd, path, offset, count, timeoutMs) {
  return acr_net__acrNetSendfileWithHead(fd, "", path, offset, count, timeoutMs);
}

/**
 * Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
 * it shares packets with the file bytes. head is only written once path proved to be a regular file
 * holding count bytes past offset. Returns head length plus file bytes sent, or nil.
 */
/** @param {bigint} fd @param {string} head_2 @param {string} path @param {bigint} offset @param {bigint} count @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(bigint | null)} */
function acr_net__acrNetSendfileWithHead(fd, head_2, path, offset, count, timeoutMs) {
  const r = acr_net__acrNetSendfileStatus(fd, head_2, path, offset, count, timeoutMs);
  if (((!(r === null)) && (r < 0n))) {
    return null;
  } else {
    return r;
  }
}

/**
 * Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
 * returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
 * offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
 * error response, or nil when the socket fails, times out or the actor is killed.
 */
/** @param {bigint} fd @param {string} head_2 @param {string} path @param {bigint} offset @param {bigint} count @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(bigint | null)} */
function acr_net__acrNetSendfileStatus(fd, head_2, path, offset, count, timeoutMs) {
  if (((offset < 0n) || (al_len(path) === 0n))) {
    return -1n;
  } else {
    return acr_net____acr_rt_tcp_sendfile(fd, [1n, path, offset, count, head_2], timeoutMs);
  }
}

/**
 * Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
 * dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
 * infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
 * EOF first), or nil on error, timeout or a kill of the relaying actor.
 */
/** @param {bigint} srcFd @param {bigint} dstFd @param {bigint} count @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net__acrNetSplice(srcFd, dstFd, count, timeoutMs) {
  if ((srcFd === dstFd)) {
    return null;
  } else {
    return acr_net____acr_rt_tcp_write(dstFd, [2n, "", srcFd, count, ""], timeoutMs);
  }
}

/**
 * Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
 * errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
 * This does not select the backend; use acr-net-uring-shards to check what is running.
 */
/** @caps !io @returns {bigint} */
function acr_net__acrNetUringProbe() {
  const r = acr_net____acr_rt_tcp_write(0n, [3n, "", 0n, 0n, ""], 0n);
  if ((r === null)) {
    return -38n;
  } else {
    return r;
  }
}

/** Count active io_uring shards without initializing the reactor (0 = inactive or all epoll). */
/** @caps !io @returns {bigint} */
function acr_net__acrNetUringShards() {
  const r = acr_net____acr_rt_tcp_write(0n, [4n, "", 0n, 0n, ""], 0n);
  if ((r === null)) {
    return 0n;
  } else {
    return r;
  }
}

