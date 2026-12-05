// [Alien pure view (js) | 95 fns, 0 structs | 55 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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

// export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns

/** Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls. */
/** @typedef {[bigint, bigint]} AcrNet__FdPort */

/** UDP datagram list carrying payload string, peer IP string, and peer port integer. */
/** @typedef {[string, [string, readonly bigint[]]]} AcrNet__UdpDatagram */

/** Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length). */
/** @typedef {[bigint, bigint]} AcrNet__ParsePosVal */

/** Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings. */
/** @typedef {[string, readonly string[]]} AcrNet__DnsParsedResp */

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp_listen(port) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return cons(port, 0n);
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} lfd @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_accept(lfd, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if ((timeoutMs < 0n)) {
    return lfd;
  } else {
    return 0n;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_connect(host, port, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if ((stringp(host) && (timeoutMs >= -1n))) {
    return port;
  } else {
    return 0n;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(string | null)} */
function acr_net____acr_rt_tcp_read(fd, maxBytes, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if (((fd >= 0n) && (maxBytes >= 0n) && (timeoutMs >= -1n))) {
    return "";
  } else {
    return null;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {(string | AcrNet__XferSpec)} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_write(fd, data, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if (((fd >= 0n) && stringp(data) && (timeoutMs >= -1n))) {
    return 0n;
  } else {
    return null;
  }
}

/**
 * Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
 * spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
 */
// local
/** @param {bigint} fd @param {AcrNet__XferSpec} spec @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(bigint | null)} */
function acr_net____acr_rt_tcp_sendfile(fd, spec, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if (((fd >= 0n) && (al_at(spec, 0n) === 1n) && (timeoutMs >= -1n))) {
    return 0n;
  } else {
    return null;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net____acr_rt_tcp_close(fd) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return al_bool((fd >= 0n));
  }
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

/** Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen. */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp_listen_reuseport(port) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return cons(port, 0n);
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp6_listen(port) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return cons(port, 0n);
  }
}

/** Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen. */
// local
/** @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_tcp6_listen_reuseport(port) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return cons(port, 0n);
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_tcp6_connect(host, port, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if ((stringp(host) && (timeoutMs >= -1n))) {
    return port;
  } else {
    return 0n;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {string} host @param {bigint} port @caps !io @returns {(AcrNet__FdPort | null)} */
function acr_net____acr_rt_udp_bind(host, port) {
  const _t = sysTimeNs();
  if (((_t === 0n) || (!stringp(host)))) {
    return null;
  } else {
    return cons(port, 0n);
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} timeoutMs @caps !io @returns {(bigint | null)} */
function acr_net____acr_rt_udp_send_to(fd, host, port, data, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if (((fd >= 0n) && stringp(host) && (port > 0n) && stringp(data) && (timeoutMs >= -1n))) {
    return 0n;
  } else {
    return null;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {(AcrNet__UdpDatagram | null)} */
function acr_net____acr_rt_udp_recv_from(fd, maxBytes, timeoutMs) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else if (((fd >= 0n) && (maxBytes >= 0n) && (timeoutMs >= -1n))) {
    return cons("", cons("", cons(0n, null)));
  } else {
    return null;
  }
}

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
 * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net____acr_rt_udp_close(fd) {
  const _t = sysTimeNs();
  if ((_t === 0n)) {
    return null;
  } else {
    return al_bool((fd >= 0n));
  }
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
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_listen_reuseport(port));
  return v;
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
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp6_listen_reuseport(port));
  return v;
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
 * Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
 * Returns (cons listener-fd bound-port) on success, or nil on error.
 */
/** @template R @param {bigint} port @caps !io @returns {R} */
function acr_net__acrTcpListen(port) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_listen(port));
  return v;
}

/**
 * Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
 * Returns client fd on success, or nil on timeout/error.
 */
/** @template R @param {bigint} lfd @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpAccept(lfd, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_accept(lfd, timeoutMs));
  return v;
}

/**
 * Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
 * Returns connected client fd on success, or nil on timeout/error.
 */
/** @template R @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpConnect(host, port, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_connect(host, port, timeoutMs));
  return v;
}

/**
 * Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
 * Returns a string ("" on EOF), or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpRead(fd, maxBytes, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_read(fd, maxBytes, timeoutMs));
  return v;
}

/**
 * Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
 * Returns total bytes written on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {string} data @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcpWrite(fd, data, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp_write(fd, data, timeoutMs));
  return v;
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
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp6_listen(port));
  return v;
}

/**
 * Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
 * Returns connected client fd on success, or nil on timeout/error.
 */
/** @template R @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrTcp6Connect(host, port, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_tcp6_connect(host, port, timeoutMs));
  return v;
}

/**
 * Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
 * Returns (cons fd bound-port) on success, or nil on error.
 */
/** @template R @param {string} host @param {bigint} port @caps !io @returns {R} */
function acr_net__acrUdpBind(host, port) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_udp_bind(host, port));
  return v;
}

/**
 * Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
 * Returns bytes sent on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {string} host @param {bigint} port @param {string} data @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrUdpSendTo(fd, host, port, data, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_udp_send_to(fd, host, port, data, timeoutMs));
  return v;
}

/**
 * Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
 * Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
 */
/** @template R @param {bigint} fd @param {bigint} maxBytes @param {bigint} timeoutMs @caps !io @returns {R} */
function acr_net__acrUdpRecvFrom(fd, maxBytes, timeoutMs) {
  const v = ((0n === 1n) ? sym("compat") : acr_net____acr_rt_udp_recv_from(fd, maxBytes, timeoutMs));
  return v;
}

/** Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd. */
/** @param {bigint} fd @caps !io @returns {boolean} */
function acr_net__acrUdpClose(fd) {
  return acr_net____acr_rt_udp_close(fd);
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

/** Check whether s[pos..n) consists of rem remaining dotted-decimal IPv4 octets. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {bigint} oct @returns {boolean} */
function acr_net__ipv4LitLoop(s, pos, n, oct) {
  const r = acr_net__ipv4ParseOct(s, pos, n, 0n, 0n);
  if ((r === null)) {
    return null;
  } else {
    const npos = head(r);
    if ((oct === 3n)) {
      return al_bool((npos === n));
    } else if (((npos < n) && (al_at(s, npos) === 46n))) {
      return acr_net__ipv4LitLoop(s, al_wrap((npos + 1n)), n, al_wrap((oct + 1n)));
    } else {
      return null;
    }
  }
}

/** Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1"). */
// local
/** @param {string} s @returns {boolean} */
function acr_net__ipv4LiteralP(s) {
  const n = al_len(s);
  if (((n < 7n) || (n > 15n))) {
    return null;
  } else {
    return acr_net__ipv4LitLoop(s, 0n, n, 0n);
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

/** Scan 1..4 hex digits starting at pos, returning (cons next-pos count) or nil if > 4 digits. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {bigint} nd @returns {(AcrNet__ParsePosVal | null)} */
function acr_net__ipv6ScanHex(s, pos, n, nd) {
  if ((pos >= n)) {
    if ((nd > 0n)) {
      return cons(pos, nd);
    } else {
      return null;
    }
  } else if (al_truthy(acr_net__hexDigitP(al_at(s, pos)))) {
    if ((nd >= 4n)) {
      return null;
    } else {
      return acr_net__ipv6ScanHex(s, al_wrap((pos + 1n)), n, al_wrap((nd + 1n)));
    }
  } else if ((nd > 0n)) {
    return cons(pos, nd);
  } else {
    return null;
  }
}

/** Validate IPv6 groups starting at pos with ng groups seen and has-dc tracking "::". */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {bigint} ng @param {boolean} hasDc @returns {boolean} */
function acr_net__ipv6LitLoop(s, pos, n, ng, hasDc) {
  if ((pos >= n)) {
    if (al_truthy(hasDc)) {
      return al_bool((ng < 8n));
    } else {
      return al_bool((ng === 8n));
    }
  } else if ((ng >= 8n)) {
    return null;
  } else {
    const r = acr_net__ipv6ScanHex(s, pos, n, 0n);
    if ((r === null)) {
      return null;
    } else {
      const npos = head(r);
      if (((npos < n) && (al_at(s, npos) === 46n))) {
        return (
          al_truthy(((ng > 0n) ? true : hasDc))
            ? (
              (ng <= 6n)
                ? (
                  al_truthy(acr_net__ipv4LiteralP(al_sub(s, pos, n)))
                    ? (al_truthy(hasDc) ? al_bool((al_wrap((ng + 2n)) < 8n)) : al_bool((al_wrap((ng + 2n)) === 8n)))
                    : null
                )
                : null
            )
            : null
        );
      } else if ((npos === n)) {
        if (al_truthy(hasDc)) {
          return al_bool((al_wrap((ng + 1n)) < 8n));
        } else {
          return al_bool((al_wrap((ng + 1n)) === 8n));
        }
      } else if ((!(al_at(s, npos) === 58n))) {
        return null;
      } else if ((al_wrap((npos + 1n)) === n)) {
        return null;
      } else if ((al_at(s, al_wrap((npos + 1n))) === 58n)) {
        if (al_truthy(hasDc)) {
          return null;
        } else {
          return acr_net__ipv6LitLoop(s, al_wrap((npos + 2n)), n, al_wrap((ng + 1n)), true);
        }
      } else {
        return acr_net__ipv6LitLoop(s, al_wrap((npos + 1n)), n, al_wrap((ng + 1n)), hasDc);
      }
    }
  }
}

/** Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped). */
// local
/** @param {string} s @returns {boolean} */
function acr_net__ipv6LiteralP(s) {
  const n = al_len(s);
  if (((n < 2n) || (n > 45n))) {
    return null;
  } else if ((al_at(s, 0n) === 58n)) {
    if ((al_at(s, 1n) === 58n)) {
      return acr_net__ipv6LitLoop(s, 2n, n, 0n, true);
    } else {
      return null;
    }
  } else {
    return acr_net__ipv6LitLoop(s, 0n, n, 0n, null);
  }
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

/** Split s[pos..end) on horizontal whitespace into a list of non-empty tokens. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsSplitWs(s, pos, end, acc) {
  const p0 = acr_net__dnsSkipWs(s, pos, end);
  if ((p0 >= end)) {
    return reverse(acc);
  } else {
    const p1 = acr_net__dnsScanTok(s, p0, end);
    return acr_net__dnsSplitWs(s, p1, end, cons(al_sub(s, p0, p1), acc));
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

/** Return t iff any hostname token in names matches target-lc case-insensitively. */
// local
/** @param {string} targetLc @param {readonly string[]} names @returns {boolean} */
function acr_net__dnsHostMatchP(targetLc, names) {
  if ((names === null)) {
    return null;
  } else if (al_equal(targetLc, stringDowncase(head(names)))) {
    return true;
  } else {
    return acr_net__dnsHostMatchP(targetLc, tail(names));
  }
}

/** Scan /etc/hosts lines collecting all IP addresses matching target-lc. */
// local
/** @param {string} txt @param {bigint} pos @param {bigint} n @param {string} targetLc @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsHostsLoop(txt, pos, n, targetLc, acc) {
  if ((pos >= n)) {
    return reverse(acc);
  } else {
    const nl = acr_net__dnsFindNl(txt, pos, n);
    const lim = acr_net__dnsStripComment(txt, pos, nl, null);
    const toks = acr_net__dnsSplitWs(txt, pos, lim, null);
    const nextPos = ((nl < n) ? al_wrap((nl + 1n)) : n);
    if ((pairp(toks) &&
      pairp(tail(toks)) &&
      (al_truthy(acr_net__ipv4LiteralP(head(toks))) || al_truthy(acr_net__ipv6LiteralP(head(toks)))) &&
      al_truthy(acr_net__dnsHostMatchP(targetLc, tail(toks))) &&
      (!(al_truthy(acr_net__dnsStrMemP(head(toks), acc)))))) {
      return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, cons(head(toks), acc));
    } else {
      return acr_net__dnsHostsLoop(txt, nextPos, n, targetLc, acc);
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
    return acr_net__dnsHostsLoop(txt, 0n, al_len(txt), stringDowncase(host), null);
  }
}

/** Scan /etc/resolv.conf lines collecting valid nameserver IP strings. */
// local
/** @param {string} txt @param {bigint} pos @param {bigint} n @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsResolvLoop(txt, pos, n, acc) {
  if ((pos >= n)) {
    return reverse(acc);
  } else {
    const nl = acr_net__dnsFindNl(txt, pos, n);
    const lim = acr_net__dnsStripComment(txt, pos, nl, true);
    const toks = acr_net__dnsSplitWs(txt, pos, lim, null);
    const nextPos = ((nl < n) ? al_wrap((nl + 1n)) : n);
    if ((pairp(toks) &&
      pairp(tail(toks)) &&
      al_equal(head(toks), "nameserver") &&
      (al_truthy(acr_net__ipv4LiteralP(nth(1n, toks))) ||
        al_truthy(acr_net__ipv6LiteralP(nth(1n, toks)))) &&
      (!(al_truthy(acr_net__dnsStrMemP(nth(1n, toks), acc)))))) {
      return acr_net__dnsResolvLoop(txt, nextPos, n, cons(nth(1n, toks), acc));
    } else {
      return acr_net__dnsResolvLoop(txt, nextPos, n, acc);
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

/** Encode an unsigned 16-bit integer as a 2-byte big-endian string. */
// local
/** @param {bigint} v @returns {string} */
function acr_net__dnsU16Bytes(v) {
  return bytesConcat([bytesByte(((v >> 8n) & 255n)), bytesByte((v & 255n))]);
}

/** Read an unsigned 16-bit big-endian integer from pkt at byte offset off. */
// local
/** @param {string} pkt @param {bigint} off @returns {bigint} */
function acr_net__dnsReadU16(pkt, off) {
  return (al_wrap((al_at(pkt, off) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
}

/** Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks. */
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
    if (((llen <= 0n) || (llen > 63n))) {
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

/** Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname or empty labels. */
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

/** Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1). */
// local
/** @param {bigint} txid @param {string} host @param {bigint} qtype @returns {(string | null)} */
function acr_net__dnsBuildQuery(txid, host, qtype) {
  const qname = acr_net__dnsEncodeQname(host);
  if ((qname === null)) {
    return null;
  } else {
    return bytesConcat(
      [
        acr_net__dnsU16Bytes(txid),
        acr_net__dnsU16Bytes(256n),
        acr_net__dnsU16Bytes(1n),
        acr_net__dnsU16Bytes(0n),
        acr_net__dnsU16Bytes(0n),
        acr_net__dnsU16Bytes(0n),
        qname,
        acr_net__dnsU16Bytes(qtype),
        acr_net__dnsU16Bytes(1n)
      ]
    );
  }
}

/** Validate a DNS name chain at off (>= 12, outside header) with bounded compression jumps (max 16). */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} jumps @returns {boolean} */
function acr_net__dnsValidateName(pkt, off, plen, jumps) {
  if (((off < 12n) || (off >= plen) || (jumps > 16n))) {
    return null;
  } else {
    const b = al_at(pkt, off);
    if ((b === 0n)) {
      return true;
    } else if (((b & 192n) === 192n)) {
      if ((al_wrap((off + 1n)) >= plen)) {
        return null;
      } else {
        const ptr = (al_wrap(((b & 63n) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
        return acr_net__dnsValidateName(pkt, ptr, plen, al_wrap((jumps + 1n)));
      }
    } else if (((b & 192n) === 0n)) {
      const next = al_wrap((al_wrap((off + 1n)) + b));
      if ((next > plen)) {
        return null;
      } else {
        return acr_net__dnsValidateName(pkt, next, plen, jumps);
      }
    } else {
      return null;
    }
  }
}

/** Skip an RFC-1035 domain name (handling 0xC0 compression pointers safely), returning next offset or -1. */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} jumps @returns {bigint} */
function acr_net__dnsSkipName(pkt, off, plen, jumps) {
  if (((off < 12n) || (off >= plen) || (jumps > 16n))) {
    return -1n;
  } else {
    const b = al_at(pkt, off);
    if ((b === 0n)) {
      return al_wrap((off + 1n));
    } else if (((b & 192n) === 192n)) {
      if ((al_wrap((off + 1n)) >= plen)) {
        return -1n;
      } else {
        const ptr = (al_wrap(((b & 63n) << 8n)) | al_at(pkt, al_wrap((off + 1n))));
        if (al_truthy(acr_net__dnsValidateName(pkt, ptr, plen, al_wrap((jumps + 1n))))) {
          return al_wrap((off + 2n));
        } else {
          return -1n;
        }
      }
    } else if (((b & 192n) === 0n)) {
      const next = al_wrap((al_wrap((off + 1n)) + b));
      if ((next > plen)) {
        return -1n;
      } else {
        return acr_net__dnsSkipName(pkt, next, plen, jumps);
      }
    } else {
      return -1n;
    }
  }
}

/** Skip rem DNS question entries starting at off, returning next offset or -1 on error. */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} rem @returns {bigint} */
function acr_net__dnsSkipQuestions(pkt, off, plen, rem) {
  if ((rem <= 0n)) {
    return off;
  } else {
    const off1 = acr_net__dnsSkipName(pkt, off, plen, 0n);
    if (((off1 < 0n) || (al_wrap((off1 + 4n)) > plen))) {
      return -1n;
    } else {
      return acr_net__dnsSkipQuestions(pkt, al_wrap((off1 + 4n)), plen, al_wrap((rem - 1n)));
    }
  }
}

/** Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string. */
// local
/** @param {string} pkt @param {bigint} off @returns {string} */
function acr_net__dnsFmtIpv4Rdata(pkt, off) {
  return (String(al_at(pkt, off)) + "." + String(al_at(pkt, al_wrap((off + 1n)))) + "." + String(al_at(pkt, al_wrap((off + 2n)))) + "." + String(al_at(pkt, al_wrap((off + 3n)))));
}

/** Format a 16-bit integer v in lowercase hexadecimal without leading zeros. */
// local
/** @param {bigint} v @param {bigint} sh @param {boolean} started @param {readonly string[]} acc @returns {string} */
function acr_net__dnsHex16Loop(v, sh, started, acc) {
  if ((sh < 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    const nib = ((v >> (sh & 63n)) & 15n);
    if (((!(nib === 0n)) || al_truthy(started) || (sh === 0n))) {
      const ch = ((nib < 10n) ? al_wrap((48n + nib)) : al_wrap((87n + nib)));
      return acr_net__dnsHex16Loop(v, al_wrap((sh - 4n)), true, cons(bytesByte(ch), acc));
    } else {
      return acr_net__dnsHex16Loop(v, al_wrap((sh - 4n)), null, acc);
    }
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

/** Emit canonical RFC-5952 IPv6 text chunks from 8 16-bit groups. */
// local
/** @param {readonly bigint[]} ws @param {bigint} i @param {bigint} bpos @param {bigint} blen @param {readonly string[]} acc @returns {string} */
function acr_net__dnsFmtIpv6Loop(ws, i, bpos, blen, acc) {
  if ((i >= 8n)) {
    return bytesConcat(reverse(acc));
  } else if (((blen >= 2n) && (i === bpos))) {
    return acr_net__dnsFmtIpv6Loop(ws, al_wrap((i + blen)), bpos, blen, cons("::", acc));
  } else {
    const sep = (((i > 0n) && (!((blen >= 2n) && (i === al_wrap((bpos + blen)))))) ? ":" : "");
    const grp = acr_net__dnsHex16Loop(nth(i, ws), 12n, null, null);
    const acc1 = ((al_len(sep) > 0n) ? cons(grp, cons(sep, acc)) : cons(grp, acc));
    return acr_net__dnsFmtIpv6Loop(ws, al_wrap((i + 1n)), bpos, blen, acc1);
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

/**
 * Parse rem DNS answer RRs starting at off, collecting matching A/AAAA IP strings.
 * Rejects the whole response (returns nil) if any answer RR is truncated or malformed.
 */
// local
/** @param {string} pkt @param {bigint} off @param {bigint} plen @param {bigint} rem @param {bigint} wantQtype @param {readonly string[]} acc @returns {readonly string[]} */
function acr_net__dnsParseAnswers(pkt, off, plen, rem, wantQtype, acc) {
  if ((rem <= 0n)) {
    return reverse(acc);
  } else {
    const off1 = acr_net__dnsSkipName(pkt, off, plen, 0n);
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
      } else {
        const acc1 = (((rclass === 1n) &&
          (rtype === 1n) &&
          (rdlen === 4n) &&
          ((wantQtype === 0n) || (wantQtype === 1n))) ? (() => {
          const ip = acr_net__dnsFmtIpv4Rdata(pkt, rdata);
          if (al_truthy(acr_net__dnsStrMemP(ip, acc))) {
            return acc;
          } else {
            return cons(ip, acc);
          }
        })() : (((rclass === 1n) &&
          (rtype === 28n) &&
          (rdlen === 16n) &&
          ((wantQtype === 0n) || (wantQtype === 28n))) ? (() => {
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
 * Rejects truncated (TC=1) and error (RCODE != 0) packets with empty result.
 */
// local
/** @param {string} pkt @param {bigint} expectedTxid @param {bigint} wantQtype @returns {(AcrNet__DnsParsedResp | null)} */
function acr_net__dnsParseResponse(pkt, expectedTxid, wantQtype) {
  const plen = al_len(pkt);
  if ((plen < 12n)) {
    return null;
  } else {
    const txid = acr_net__dnsReadU16(pkt, 0n);
    const flags = acr_net__dnsReadU16(pkt, 2n);
    if (((!(txid === expectedTxid)) || ((flags & 32768n) === 0n))) {
      return null;
    } else if (((!((flags & 15n) === 0n)) || (!((flags & 512n) === 0n)))) {
      return cons(sym("ok"), null);
    } else {
      const qdcount = acr_net__dnsReadU16(pkt, 4n);
      const ancount = acr_net__dnsReadU16(pkt, 6n);
      const aoff = acr_net__dnsSkipQuestions(pkt, 12n, plen, qdcount);
      if ((aoff < 0n)) {
        return cons(sym("ok"), null);
      } else {
        return cons(sym("ok"), acr_net__dnsParseAnswers(pkt, aoff, plen, ancount, wantQtype, null));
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
    const r = acr_net__ipv6ScanHex(s, pos, n, 0n);
    if ((r === null)) {
      return cons(head_2, tail_2);
    } else {
      const npos = head(r);
      if (((npos < n) && (al_at(s, npos) === 46n))) {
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
}

/**
 * Canonicalize a nameserver literal into the text rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 report for its
 * replies: dotted decimal without leading zeros for IPv4 ("localhost" as 127.0.0.1) and RFC-5952
 * lowercase form for IPv6. Non-literals are returned unchanged.
 */
// local
/** @param {string} ip @returns {string} */
function acr_net__dnsCanonicalIp(ip) {
  if (al_equal(ip, "localhost")) {
    return "127.0.0.1";
  } else if (al_truthy(acr_net__ipv4LiteralP(ip))) {
    const os = acr_net__ipv4Octets(ip, 0n, al_len(ip), null);
    return (String(nth(0n, os)) + "." + String(nth(1n, os)) + "." + String(nth(2n, os)) + "." + String(nth(3n, os)));
  } else if ((!al_truthy(acr_net__ipv6LiteralP(ip)))) {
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

/**
 * Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
 * Accepts only datagrams whose peer equals server-ip (already canonicalized) and server-port.
 */
// local
/** @param {bigint} fd @param {bigint} txid @param {bigint} qtype @param {string} serverIp @param {bigint} serverPort @param {bigint} deadlineNs @caps !io @returns {readonly string[]} */
function acr_net__dnsRecvLoop(fd, txid, qtype, serverIp, serverPort, deadlineNs) {
  const now = sysTimeNs();
  const remNs = al_wrap((deadlineNs - now));
  if ((remNs <= 0n)) {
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
        return acr_net__dnsRecvLoop(fd, txid, qtype, serverIp, serverPort, deadlineNs);
      } else {
        const parsed = acr_net__dnsParseResponse(head(rec), txid, qtype);
        if (pairp(parsed)) {
          return tail(parsed);
        } else {
          return acr_net__dnsRecvLoop(fd, txid, qtype, serverIp, serverPort, deadlineNs);
        }
      }
    }
  }
}

/**
 * Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
 * Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/error.
 */
/** @param {string} host @param {string} serverIp @param {bigint} serverPort @param {bigint} qtype @param {bigint} timeoutMs @caps !io @returns {readonly string[]} */
function acr_net__acrDnsQueryServer(host, serverIp, serverPort, qtype, timeoutMs) {
  const tmo = ((timeoutMs <= 0n) ? 2000n : timeoutMs);
  const now = sysTimeNs();
  const txid0 = ((now >> 4n) & 65535n);
  const txid = ((txid0 === 0n) ? 1n : txid0);
  const pkt = acr_net__dnsBuildQuery(txid, host, qtype);
  if ((pkt === null)) {
    return null;
  } else {
    const canonSrv = acr_net__dnsCanonicalIp(serverIp);
    const bindHost = (al_truthy(acr_net__ipv6LiteralP(serverIp)) ? "::" : "0.0.0.0");
    const bp = acr_net__acrUdpBindOpt(bindHost, 0n);
    if ((bp === null)) {
      return null;
    } else {
      const fd = head(bp);
      const sent = acr_net__acrUdpSendToOpt(fd, serverIp, serverPort, pkt, tmo);
      if ((sent === null)) {
        acr_net__acrUdpClose(fd);
        return null;
      } else {
        const res = acr_net__dnsRecvLoop(fd, txid, qtype, canonSrv, serverPort, al_wrap((sysTimeNs() + al_wrap((tmo * 1000000n)))));
        acr_net__acrUdpClose(fd);
        return res;
      }
    }
  }
}

/** Append elements of ys not already in xs (preserving order). */
// local
/** @param {readonly string[]} xs @param {readonly string[]} ys @returns {readonly string[]} */
function acr_net__dnsMergeIps(xs, ys) {
  if ((ys === null)) {
    return xs;
  } else if (al_truthy(acr_net__dnsStrMemP(head(ys), xs))) {
    return acr_net__dnsMergeIps(xs, tail(ys));
  } else {
    return acr_net__dnsMergeIps(append(xs, [head(ys)]), tail(ys));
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
      const perMs0 = al_wrap(al_div(al_wrap((remNs + al_wrap((al_wrap((slots4 * 1000000n)) - 1n)))), al_wrap((slots4 * 1000000n))));
      const perMs = ((perMs0 < 1n) ? 1n : perMs0);
      const srv = head(servers);
      const ips4 = acr_net__acrDnsQueryServer(host, srv, 53n, 1n, perMs);
      const rem2Ns = al_wrap((deadlineNs - sysTimeNs()));
      const slots6 = al_wrap((slots4 - 1n));
      const ips6 = (
        (rem2Ns > 0n)
          ? (() => {
            const m2 = al_wrap(al_div(al_wrap((rem2Ns + al_wrap((al_wrap((slots6 * 1000000n)) - 1n)))), al_wrap((slots6 * 1000000n))));
            const t2 = ((m2 < 1n) ? 1n : m2);
            return acr_net__acrDnsQueryServer(host, srv, 53n, 28n, t2);
          })()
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
  if ((al_truthy(acr_net__ipv4LiteralP(host)) || al_truthy(acr_net__ipv6LiteralP(host)))) {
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
        const tmo = ((timeoutMs <= 0n) ? 3000n : timeoutMs);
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
 * The ACR reactor always uses epoll, so this is informational and needs no fallback.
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

