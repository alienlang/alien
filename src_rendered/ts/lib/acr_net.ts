// [Alien pure view (ts) | 12 fns, 0 structs | 12 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)

export namespace acr_net {
  // export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close

  /**
   * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
   * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps !io */
  function __acr_rt_tcp_listen(port: unknown): unknown {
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
  /** @caps !io */
  function __acr_rt_tcp_accept(lfd: unknown, timeoutMs: unknown): unknown {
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
  /** @caps !io */
  function __acr_rt_tcp_connect(host: unknown, port: unknown, timeoutMs: unknown): unknown {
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
  /** @caps !io */
  function __acr_rt_tcp_read(fd: unknown, maxBytes: unknown, timeoutMs: unknown): unknown {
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
  /** @caps !io */
  function __acr_rt_tcp_write(fd: unknown, data: unknown, timeoutMs: unknown): unknown {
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
   * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
   * Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps !io */
  function __acr_rt_tcp_close(fd: unknown): unknown {
    const _t = sysTimeNs();
    if ((_t === 0n)) {
      return null;
    } else {
      return al_bool((fd >= 0n));
    }
  }

  /**
   * Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
   * Returns (cons listener-fd bound-port) on success, or nil on error.
   */
  /** @caps !io */
  export function acrTcpListen(port: bigint): unknown {
    return __acr_rt_tcp_listen(port);
  }

  /**
   * Accept one IPv4 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
   * Returns client fd on success, or nil on timeout/error.
   */
  /** @caps !io */
  export function acrTcpAccept(lfd: bigint, timeoutMs: bigint): unknown {
    return __acr_rt_tcp_accept(lfd, timeoutMs);
  }

  /**
   * Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
   * Returns connected client fd on success, or nil on timeout/error.
   */
  /** @caps !io */
  export function acrTcpConnect(host: string, port: bigint, timeoutMs: bigint): unknown {
    return __acr_rt_tcp_connect(host, port, timeoutMs);
  }

  /**
   * Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
   * Returns a string ("" on EOF), or nil on timeout/error.
   */
  /** @caps !io */
  export function acrTcpRead(fd: bigint, maxBytes: bigint, timeoutMs: bigint): unknown {
    return __acr_rt_tcp_read(fd, maxBytes, timeoutMs);
  }

  /**
   * Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
   * Returns total bytes written on success, or nil on timeout/error.
   */
  /** @caps !io */
  export function acrTcpWrite(fd: bigint, data: string, timeoutMs: bigint): unknown {
    return __acr_rt_tcp_write(fd, data, timeoutMs);
  }

  /** Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd. */
  /** @caps !io */
  export function acrTcpClose(fd: bigint): unknown {
    return __acr_rt_tcp_close(fd);
  }

}

