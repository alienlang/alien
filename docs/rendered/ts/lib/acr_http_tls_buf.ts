// [Alien pure view (ts) | 8 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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

import * as tls from "./acr_tls";

export namespace acr_http_tls_buf {
  // export: tls-read-chunk, tls-read-chunk-dl, tls-tail, tls-gather-delim

  /** Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely). */
  // local
  /** @caps !io */
  function tlsChunkDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs < 0n)) {
      return -1n;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
    }
  }

  /** Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired. */
  // local
  /** @caps !io */
  function tlsChunkMsLeft(deadlineNs: bigint): bigint {
    if ((deadlineNs < 0n)) {
      return -1n;
    } else {
      const left = al_wrap((deadlineNs - sysTimeNs()));
      if ((left <= 0n)) {
        return 0n;
      } else {
        return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
      }
    }
  }

  /**
   * Skip legal empty application records under one deadline. TLS reports every terminal failure as nil,
   * so classify expiry by the clock and never read again from a state whose read returned nil.
   */
  // local
  /** @caps !io */
  function tlsReadChunkLoop(conn: tls.Tlsconnection, deadlineNs: bigint, remEmpty: bigint, poll: boolean): [string, tls.Tlsconnection, string] {
    const ms = tlsChunkMsLeft(deadlineNs);
    const rd = (((ms === 0n) && (!al_truthy(poll))) ? null : tls.acrTlsRead(conn, ms));
    if ((rd === null)) {
      return [((tlsChunkMsLeft(deadlineNs) === 0n) ? sym("timeout") : sym("err")), conn, ""];
    } else if (al_eq(tail(rd), sym("eof"))) {
      return [sym("ok"), head(rd), ""];
    } else if ((!stringp(tail(rd)))) {
      return [sym("err"), head(rd), ""];
    } else if ((al_len(tail(rd)) > 0n)) {
      return [sym("ok"), head(rd), tail(rd)];
    } else if ((remEmpty > 0n)) {
      return tlsReadChunkLoop(head(rd), deadlineNs, al_wrap((remEmpty - 1n)), poll);
    } else {
      const _ = tls.acrTlsClose(head(rd));
      return [sym("err"), head(rd), ""];
    }
  }

  /** Read one TLS chunk under an absolute deadline; negative deadlines are already expired, not infinite. */
  /** @caps !io */
  export function tlsReadChunkDl(conn: tls.Tlsconnection, deadlineNs: bigint): [string, tls.Tlsconnection, string] {
    if ((deadlineNs < 0n)) {
      return [sym("timeout"), conn, ""];
    } else {
      return tlsReadChunkLoop(conn, deadlineNs, 16n, null);
    }
  }

  /** Legacy chunk result collapsing timeout and error to nil; zero timeout permits a nonblocking read. */
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) */
  export function tlsReadChunk(conn: tls.Tlsconnection, timeoutMs: bigint): P {
    const r = tlsReadChunkLoop(conn, tlsChunkDeadline(timeoutMs), 16n, al_bool((timeoutMs === 0n)));
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return cons(al_at(r, 1n), al_at(r, 2n));
    } else {
      return null;
    }
  }

  /** The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start. */
  export function tlsTail(s: string, n: bigint): string {
    const m = al_len(s);
    if ((m <= n)) {
      return s;
    } else {
      return al_sub(s, al_wrap((m - n)), m);
    }
  }

  /**
   * Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
   * top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
   */
  // local
  function tlsPiecePush(pieces: readonly string[], s: string): readonly string[] {
    if (((!(pieces === null)) && (al_len(head(pieces)) < al_wrap((2n * al_len(s)))))) {
      return tlsPiecePush(tail(pieces), (head(pieces) + s));
    } else {
      return cons(s, pieces);
    }
  }

  /**
   * Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
   * and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
   * byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
   * 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
   */
  /** @caps !io */
  export function tlsGatherDelim(conn: tls.Tlsconnection, pieces: readonly string[], total: bigint, tail_2: string, delim: string, cap: bigint, timeoutMs: bigint): [string, tls.Tlsconnection, string, bigint] {
    const rd = tlsReadChunk(conn, timeoutMs);
    if ((rd === null)) {
      return [sym("timeout"), conn, "", total];
    } else if ((al_len(tail(rd)) === 0n)) {
      return [sym("eof"), head(rd), "", total];
    } else {
      const data = tail(rd);
      const probe = ((al_len(tail_2) === 0n) ? data : (tail_2 + data));
      const k = stringFind(probe, delim, 0n);
      const n = al_wrap((total + al_len(data)));
      if ((k >= 0n)) {
        return [
          sym("ok"),
          head(rd),
          ((pieces === null) ? data : bytesConcat(reverse(cons(data, pieces)))),
          al_wrap((al_wrap((total - al_len(tail_2))) + k))
        ];
      } else if ((n >= cap)) {
        return [sym("cap"), head(rd), "", n];
      } else {
        return tlsGatherDelim(head(rd), tlsPiecePush(pieces, data), n, tlsTail(probe, al_wrap((al_len(delim) - 1n))), delim, cap, timeoutMs);
      }
    }
  }

}

