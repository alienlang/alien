// [Alien pure view (ts) | 119 fns, 4 structs | 11 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
type AlRecord<T> = ReadonlyMap<symbol, T[keyof T]>;
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

import * as acr_net from "./acr_net";

import * as acr_tls_crypto from "./acr_tls_crypto";

import * as acr_tls_asn1 from "./acr_tls_asn1";

import * as acr_tls_psk from "./acr_tls_psk";

import * as res from "./result";

import * as kem from "./crypto_mlkem";

export namespace acr_tls_msg {
  // export: number-to-string, tlsrecord, tlsmeta, make-tlsmeta, tlsmeta-update-owed, tlsmeta-cipher, tlsmeta-alpn, tlsmeta-peer-cert, tlsclientcfg, make-tlsclientcfg, tlsclientcfg-sni, tlsclientcfg-pin, tlsclientcfg-ca-pem, tlsclientcfg-require-ca, tlsclientcfg-ciphers, tlsclientcfg-alpn, tlsclientcfg-cert-chain, tlsclientcfg-key, tlsclientcfg-key-kind, tlsclientcfg-groups, tlsclientcfg-insecure, tlsclientcfg-with-insecure, tlshello, tlshandshake, tls-header, tls-plain-record, tls-write-record, tls-seq-ok, tls-seq-next, tls-seq-zero, tls-nonce, tls-deadline, tls-ms-left, tls-record-header-ok, tls-read-record, tls-strip-inner, tls-dummy-ccs, tls-hs-type-ok, tls-chunk-end, tls-abort, tls-alpn-csv-ok, tls-alpn-csv, tls-alpn-wire, tls-alpn-parse, tls-alpn-select, tls-build-client-hello, tls-build-server-hello, tls-build-server-hello-psk, tls-ext-at, tls-id-offered, i64-member, tls-parse-client-hello, tls-ch-psk-info, tls-key-scheme, tls-hrr-random, tls-build-hrr, tls-parse-server-hello, tls-parse-server-hello-psk, be-words, tls-negotiation-self-check, tls-cert-msg-self-check, tls-build-ee, tls-build-cert, tls-build-cert-request, tls-build-finished, tls-ee-cache, tls-ee-cache-get, tls-client-cfg, tls-opt-ms, tls-client-suites, tls-server-suite, tls-client-identity, tls-cv-context, tls-ee-alpn, tls-parse-cert-request, tls-finished-ok, tls-opt-flag, tls-empty-cert-msg, tls-max-client-chain, tls-max-peer-chain, tls-ticket-ok, tls-ph-split, httpsworkermsg, tlshttpsreapermsg, acr-https-accept-loop, httpacc, httpacc-total, httpacc-want, http-acc-new, http-acc-bytes, tlshttpreq, tlshttpresp, http-acc-push, call-http-handler, build-http-resp, find-http-body-start, parse-http-content-length, https-wire-atom-p, https-self-check, https-host-header, tlsposths, tls-group-x25519, tls-group-hybrid, tls-groups-opt, tls-kem-client-share, tls-kem-server-encaps, tls-kem-client-decaps, tls-record-limit, tls-seq-count, tls-kex-self-check, tls-client-trust-ok, tls-system-ca-pem, tls-hello-share, tls-group-with-share, tls-group-supported, tls-client-groups-default, tls-sigalgs-wire, tls-key-kind-opt

  /** Format a decimal length or HTTP status on the wire. */
  export function numberToString(n: bigint): string {
    return al_str(n);
  }

  /** Record tuple preserves the exact transmitted header for AEAD additional data. */
  export type TLSRecord = [bigint, string, string];

  /**
   * Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
   * 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
   */
  export interface TLSMeta {
    readonly updateOwed: boolean;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
  }

  /**
   * Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
   * suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
   * exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
   */
  export interface TLSClientCfg {
    readonly sni: string;
    readonly pin: string;
    readonly caPem: string;
    readonly requireCa: boolean;
    readonly ciphers: readonly bigint[];
    readonly alpn: readonly string[];
    readonly certChain: readonly string[];
    readonly key: string;
    readonly keyKind: string;
    readonly groups: readonly bigint[];
    readonly insecure: boolean;
  }

  /**
   * Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
   * client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
   * ("" when absent) and the supported_groups vector.
   */
  export type TLSHello = [string, string, readonly bigint[], readonly string[], string, string, string];

  /** One reassembled handshake message, unconsumed data, and the next record sequence number. */
  export type TLSHandshake = [string, string, Word64];

  /** Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1. */
  export type TLSPostHs = [readonly string[], readonly string[], bigint, bigint];

  /** Build one record header, shared by framing and AEAD. */
  export function tlsHeader(ct: bigint, n: bigint): string {
    return (bytesByte(ct) + bytesByte(3n) + bytesByte(3n) + bytesU16Be(n));
  }

  /** Frame a nonempty TLSPlaintext record, or return nil if its length is out of range. */
  export function tlsPlainRecord(ct: bigint, body: string): string | null {
    const n = al_len(body);
    if (((n > 0n) && (n <= 16384n))) {
      return (tlsHeader(ct, n) + body);
    } else {
      return null;
    }
  }

  /** Write a bounded nonempty TLSPlaintext record. */
  /** @caps !io */
  export function tlsWriteRecord(fd: bigint, ct: bigint, body: string): bigint | null {
    const wire = tlsPlainRecord(ct, body);
    if ((wire === null)) {
      return null;
    } else {
      return acrTcpWrite(fd, wire, 10000n);
    }
  }

  /** Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping. */
  export function tlsSeqOk(seq: Word64): boolean {
    return al_bool((!((word64Hi(seq) === 4294967295n) && (word64Lo(seq) === 4294967295n))));
  }

  /** Advance one record after checking the sequence is not exhausted. */
  export function tlsSeqNext(seq: Word64): Word64 {
    return word64Add(seq, makeWord64(0n, 1n));
  }

  /** The first record at each encryption level uses the all-zero sequence number. */
  export function tlsSeqZero(): Word64 {
    return makeWord64(0n, 0n);
  }

  /** XOR the 96-bit IV with four zero bytes followed by the network-order sequence number. */
  export function tlsNonce(iv: string, seq: Word64): string {
    return bytesXor(iv, (bytesU32(0n) + word64Be(seq)));
  }

  /** Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day). */
  /** @caps !io */
  export function tlsDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs < 0n)) {
      return -1n;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
    }
  }

  /**
   * Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
   * attempt that only consumes bytes already received), otherwise at least 1.
   */
  /** @caps !io */
  export function tlsMsLeft(deadline: bigint): bigint {
    if ((deadline < 0n)) {
      return -1n;
    } else {
      const left = al_wrap((deadline - sysTimeNs()));
      if ((left <= 0n)) {
        return 0n;
      } else {
        return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
      }
    }
  }

  /**
   * Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
   * peer that trickles bytes cannot keep the read alive past it.
   */
  // local
  /** @caps !io */
  function tcpReadExactLoop(fd: bigint, remaining: bigint, deadline: bigint, acc: readonly string[]): string | null {
    if ((remaining <= 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      const chunk = acrTcpRead(fd, remaining, tlsMsLeft(deadline));
      if (((chunk === null) || al_equal(chunk, ""))) {
        return null;
      } else {
        return tcpReadExactLoop(fd, al_wrap((remaining - al_len(chunk))), deadline, cons(chunk, acc));
      }
    }
  }

  /** Check the framing bounds before allocating or reading an untrusted record body. */
  export function tlsRecordHeaderOk(hdr: string): boolean {
    if ((!(al_len(hdr) === 5n))) {
      return null;
    } else {
      const ct = al_at(hdr, 0n);
      const n = u16BeAt(hdr, 3n);
      if ((ct === 20n)) {
        return al_bool((n === 1n));
      } else if ((ct === 21n)) {
        return al_bool((n === 2n));
      } else if ((ct === 22n)) {
        return (al_bool((n > 0n)) && al_bool((n <= 16384n)));
      } else if ((ct === 23n)) {
        return (al_bool((u16BeAt(hdr, 1n) === 771n)) && (al_bool((n >= 17n)) && al_bool((n <= 16640n))));
      } else {
        return null;
      }
    }
  }

  /** Read exactly one bounded record before deadline, retaining the original five header bytes. */
  /** @caps !io */
  export function tlsReadRecord(fd: bigint, deadline: bigint): TLSRecord | null {
    const hdr = tcpReadExactLoop(fd, 5n, deadline, null);
    if (((hdr === null) || (!al_truthy(tlsRecordHeaderOk(hdr))))) {
      return null;
    } else {
      const body = tcpReadExactLoop(fd, u16BeAt(hdr, 3n), deadline, null);
      if ((body === null)) {
        return null;
      } else {
        return [al_at(hdr, 0n), hdr, body];
      }
    }
  }

  /** Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid. */
  export function tlsStripInner(inner: string, i: bigint): [bigint, string] | null {
    if ((i < 0n)) {
      return null;
    } else {
      const ct = al_at(inner, i);
      if ((ct === 0n)) {
        return tlsStripInner(inner, al_wrap((i - 1n)));
      } else if (((i > 16384n) || ((!(ct === 23n)) && (i === 0n)))) {
        return null;
      } else if (((ct === 21n) || (ct === 22n) || (ct === 23n))) {
        return cons(ct, al_sub(inner, 0n, i));
      } else {
        return null;
      }
    }
  }

  /** Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only. */
  export function tlsDummyCcs(rec: TLSRecord): boolean {
    return (al_bool((al_at(rec, 0n) === 20n)) && al_bool((al_at(al_at(rec, 2n), 0n) === 1n)));
  }

  /** Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11). */
  export function tlsHsTypeOk(got: bigint, want: bigint): boolean {
    return (
      al_bool((got === want)) ||
      (al_bool((want === 1311n)) && (al_bool((got === 13n)) || al_bool((got === 11n))))
    );
  }

  /** Bound an outgoing record to at most 16 KiB of source bytes. */
  export function tlsChunkEnd(data: string, off: bigint): bigint {
    const end = al_wrap((off + 16384n));
    if ((end < al_len(data))) {
      return end;
    } else {
      return al_len(data);
    }
  }

  /** Close an unsuccessful handshake exactly once and return failure to its owner. */
  /** @caps !io */
  export function tlsAbort<R>(fd: bigint): R | null {
    acrTcpClose(fd);
    return null;
  }

  /** Encode u16 identifiers in order. */
  // local
  function tlsU16List(ids: readonly bigint[], acc: readonly string[]): string {
    if ((ids === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsU16List(tail(ids), cons(bytesU16Be(head(ids)), acc));
    }
  }

  /** A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries. */
  export function tlsAlpnCsvOk(s: string, off: bigint): boolean {
    return (
      (al_len(s) === 0n)
        ? true
        : (() => {
          const comma = bytesFindByte(s, off, 44n);
          const stop = ((comma < 0n) ? al_len(s) : comma);
          const n = al_wrap((stop - off));
          return (
            (n > 0n)
              ? ((n <= 255n) ? ((comma < 0n) ? true : tlsAlpnCsvOk(s, al_wrap((comma + 1n)))) : null)
              : null
          );
        })()
    );
  }

  /** Split a validated comma-separated ALPN option into protocol names in order. */
  export function tlsAlpnCsv(s: string, off: bigint, acc: readonly string[]): readonly string[] {
    if ((al_len(s) === 0n)) {
      return null;
    } else {
      const comma = bytesFindByte(s, off, 44n);
      if ((comma < 0n)) {
        return reverse(cons(al_sub(s, off, al_len(s)), acc));
      } else {
        return tlsAlpnCsv(s, al_wrap((comma + 1n)), cons(al_sub(s, off, comma), acc));
      }
    }
  }

  /** RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes. */
  export function tlsAlpnWire(names: readonly string[], acc: readonly string[]): string {
    if ((names === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsAlpnWire(tail(names), cons((bytesByte(al_len(head(names))) + head(names)), acc));
    }
  }

  /** The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty. */
  // local
  function tlsAlpnExt(names: readonly string[]): string {
    if ((names === null)) {
      return "";
    } else {
      const body = tlsAlpnWire(names, null);
      return (bytesU16Be(16n) + bytesU16Be(al_wrap((2n + al_len(body)))) + bytesU16Be(al_len(body)) + body);
    }
  }

  /** Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector. */
  // local
  function tlsAlpnNames(s: string, off: bigint, end: bigint, acc: readonly string[]): readonly string[] | null {
    if ((off === end)) {
      return reverse(acc);
    } else {
      const n = al_at(s, off);
      const next = al_wrap((al_wrap((off + 1n)) + n));
      if (((n === 0n) || (next > end))) {
        return null;
      } else {
        return tlsAlpnNames(s, next, end, cons(al_sub(s, al_wrap((off + 1n)), next), acc));
      }
    }
  }

  /** Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil. */
  export function tlsAlpnParse(body: string): readonly string[] | null {
    const n = al_len(body);
    if (((n < 3n) || (!(u16BeAt(body, 0n) === al_wrap((n - 2n)))))) {
      return null;
    } else {
      return tlsAlpnNames(body, 2n, n, null);
    }
  }

  /** Exact string membership. */
  // local
  function strMember(x: string, xs: readonly string[]): boolean {
    return ((!(xs === null)) ? (al_equal(x, head(xs)) ? true : strMember(x, tail(xs))) : null);
  }

  /** RFC 7301 server selection: the first server protocol the client also offered, else "". */
  export function tlsAlpnSelect(server: readonly string[], client: readonly string[]): string {
    if ((server === null)) {
      return "";
    } else if (al_truthy(strMember(head(server), client))) {
      return head(server);
    } else {
      return tlsAlpnSelect(tail(server), client);
    }
  }

  /** KeyShareEntry vector body for (group . key_exchange) shares in order. */
  // local
  function tlsShareEntries(shares: readonly [bigint, string][], acc: readonly string[]): string {
    if ((shares === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const e = head(shares);
      return tlsShareEntries(tail(shares), cons((bytesU16Be(e[0]) + bytesU16Be(al_len(e[1])) + e[1]), acc));
    }
  }

  /** Group identifiers of shares, in order. */
  // local
  function tlsShareGroups(shares: readonly [bigint, string][], acc: readonly bigint[]): readonly bigint[] {
    if ((shares === null)) {
      return reverse(acc);
    } else {
      return tlsShareGroups(tail(shares), cons(head(shares)[0], acc));
    }
  }

  /**
   * Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
   * lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
   * empty or IP-literal hosts.
   */
  export function tlsBuildClientHello(random: string, shares: readonly [bigint, string][], sniHost: string, cipherIds: readonly bigint[], alpn: readonly string[]): string {
    const ciphers = (bytesU16Be(al_wrap((2n * al_len(cipherIds)))) + tlsU16List(cipherIds, null));
    const comp = (bytesByte(1n) + bytesByte(0n));
    const extVer = (bytesU16Be(43n) + bytesU16Be(3n) + bytesByte(2n) + bytesByte(3n) + bytesByte(4n));
    const gids = tlsU16List(tlsShareGroups(shares, null), null);
    const extGrp = (bytesU16Be(10n) + bytesU16Be(al_wrap((2n + al_len(gids)))) + bytesU16Be(al_len(gids)) + gids);
    const extSig = (bytesU16Be(13n) + bytesU16Be(14n) + bytesU16Be(12n) + tlsSigalgsWire());
    const ke = tlsShareEntries(shares, null);
    const extKs = (bytesU16Be(51n) + bytesU16Be(al_wrap((2n + al_len(ke)))) + bytesU16Be(al_len(ke)) + ke);
    const extSni = (
      ((al_len(sniHost) === 0n) || al_truthy(hostnameIpLiteral(sniHost)))
        ? ""
        : (() => {
          const sniE = (bytesByte(0n) + bytesU16Be(al_len(sniHost)) + sniHost);
          return (bytesU16Be(0n) + bytesU16Be(al_wrap((2n + al_len(sniE)))) + bytesU16Be(al_len(sniE)) + sniE);
        })()
    );
    const exts = (extSni + extVer + extGrp + extSig + extKs + tlsAlpnExt(alpn));
    const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(1n) + bytesU24Be(al_len(chBody)) + chBody);
  }

  /** Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41). */
  export function tlsBuildServerHelloPsk(random: string, group: bigint, share: string, sessionId: string, cipher: bigint, pskIdx: bigint): string {
    const extVer = (bytesU16Be(43n) + bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
    const extKs = (bytesU16Be(51n) + bytesU16Be(al_wrap((4n + al_len(share)))) + bytesU16Be(group) + bytesU16Be(al_len(share)) + share);
    const extPsk = ((pskIdx < 0n) ? "" : (bytesU16Be(41n) + bytesU16Be(2n) + bytesU16Be(pskIdx)));
    const exts = (extVer + extKs + extPsk);
    const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesU16Be(cipher) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(2n) + bytesU24Be(al_len(shBody)) + shBody);
  }

  /** Build ServerHello selecting cipher and answering with this server's share for group (no PSK). */
  export function tlsBuildServerHello(random: string, group: bigint, share: string, sessionId: string, cipher: bigint): string {
    return tlsBuildServerHelloPsk(random, group, share, sessionId, cipher, -1n);
  }

  /** Parse a vector of TLS extensions into a duplicate-free map of its raw contents. */
  // local
  function tlsExtensions(s: string, off: bigint, end: bigint, out: ReadonlyMap<bigint, string>): ReadonlyMap<bigint, string> | null {
    if ((off === end)) {
      return out;
    } else if ((al_wrap((off + 4n)) > end)) {
      return null;
    } else {
      const tag = u16BeAt(s, off);
      const start = al_wrap((off + 4n));
      const next = al_wrap((start + u16BeAt(s, al_wrap((off + 2n)))));
      if (((next > end) || out.has(tag))) {
        return null;
      } else {
        return tlsExtensions(s, next, end, mapPut(out, tag, al_sub(s, start, next)));
      }
    }
  }

  /** Read the extension vector only when it consumes the remainder of the enclosing message. */
  export function tlsExtAt(s: string, off: bigint): ReadonlyMap<bigint, string> | null {
    const start = al_wrap((off + 2n));
    if (((start > al_len(s)) || (!(u16BeAt(s, off) === al_wrap((al_len(s) - start)))))) {
      return null;
    } else {
      return tlsExtensions(s, start, al_len(s), new Map());
    }
  }

  /** Scan aligned big-endian identifiers in a vector that has already been bounds checked. */
  // local
  function tlsU16Member(s: string, off: bigint, end: bigint, code: bigint): boolean {
    return (
      (off < end)
        ? ((u16BeAt(s, off) === code) ? true : tlsU16Member(s, al_wrap((off + 2n)), end, code))
        : null
    );
  }

  /** Validate a one- or two-byte length prefixed vector of identifiers and check membership. */
  export function tlsIdOffered(wire: string, prefix: bigint, id: bigint): boolean {
    const n = al_len(wire);
    return (
      (n >= al_wrap((prefix + 2n)))
        ? (
          ((al_wrap((n - prefix)) & 1n) === 0n)
            ? (
              (((prefix === 1n) ? al_at(wire, 0n) : u16BeAt(wire, 0n)) === al_wrap((n - prefix)))
                ? tlsU16Member(wire, prefix, n, id)
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
   * for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
   * or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
   */
  // local
  function tlsChShare(s: string, off: bigint, xs: string, hs: string, seen: ReadonlyMap<bigint, boolean>): [string, string] | null {
    const end = al_len(s);
    const start = al_wrap((off + 4n));
    if ((off === end)) {
      return cons(xs, hs);
    } else if ((start > end)) {
      return null;
    } else {
      const group = u16BeAt(s, off);
      const n = u16BeAt(s, al_wrap((off + 2n)));
      const next = al_wrap((start + n));
      if (((next > end) ||
        (n === 0n) ||
        seen.has(group) ||
        ((group === 29n) && (!(n === 32n))) ||
        ((group === 4588n) && (!(n === 1216n))))) {
        return null;
      } else {
        return tlsChShare(s, next, ((group === 29n) ? al_sub(s, start, next) : xs), ((group === 4588n) ? al_sub(s, start, next) : hs), mapPut(seen, group, true));
      }
    }
  }

  /** Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order. */
  // local
  function tlsSupportedSuites(s: string, off: bigint, end: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((off >= end)) {
      return reverse(acc);
    } else {
      const id = u16BeAt(s, off);
      return tlsSupportedSuites(s, al_wrap((off + 2n)), end, (((id >= 4865n) && (id <= 4867n) && (!(al_truthy(i64Member(id, acc))))) ? cons(id, acc) : acc));
    }
  }

  /** Fixnum membership. */
  export function i64Member(x: bigint, xs: readonly bigint[]): boolean {
    return ((!(xs === null)) ? ((x === head(xs)) ? true : i64Member(x, tail(xs))) : null);
  }

  /**
   * Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
   * list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
   * A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
   * vector, rejects the hello; the caller checks the offered schemes against its key.
   */
  export function tlsParseClientHello(ch: string): TLSHello | null {
    if (((al_len(ch) < 45n) || (!(u16BeAt(ch, 4n) === 771n)))) {
      return null;
    } else {
      const sidLen = al_at(ch, 38n);
      const off = al_wrap((39n + sidLen));
      const csStart = al_wrap((off + 2n));
      if (((sidLen > 32n) || (csStart > al_len(ch)))) {
        return null;
      } else {
        const csLen = u16BeAt(ch, off);
        const cm = al_wrap((csStart + csLen));
        const suites = ((cm > al_len(ch)) ? null : tlsSupportedSuites(ch, csStart, cm, null));
        if (((csLen < 2n) ||
          ((csLen & 1n) === 1n) ||
          (al_wrap((cm + 4n)) > al_len(ch)) ||
          (suites === null) ||
          (!(u16BeAt(ch, cm) === 256n)))) {
          return null;
        } else {
          const ext = tlsExtAt(ch, al_wrap((cm + 2n)));
          if (((ext === null) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 43n, ""), 1n, 772n)))) ||
            (!(al_truthy(tlsIdOffered(al_map_get_or(ext, 10n, ""), 2n, 29n)) ||
              al_truthy(tlsIdOffered(al_map_get_or(ext, 10n, ""), 2n, 4588n)))) ||
            (!(al_truthy(tlsSigalgsOk(al_map_get_or(ext, 13n, ""))))) ||
            (!(al_truthy(tlsChPskValid(ch, ext)))))) {
            return null;
          } else {
            const shares = al_map_get_or(ext, 51n, "");
            const pub = (
              ((al_len(shares) >= 2n) && (u16BeAt(shares, 0n) === al_wrap((al_len(shares) - 2n))))
                ? tlsChShare(shares, 2n, "", "", new Map())
                : null
            );
            const alpn = (ext.has(16n) ? tlsAlpnParse((ext.get(16n) ?? null)) : null);
            if (((pub === null) || (ext.has(16n) && (alpn === null)))) {
              return null;
            } else {
              return [
                head(pub),
                al_sub(ch, 39n, off),
                suites,
                alpn,
                (ext.get(13n) ?? null),
                tail(pub),
                (ext.get(10n) ?? null)
              ];
            }
          }
        }
      }
    }
  }

  /** A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body. */
  // local
  function tlsSigalgsOk(body: string): boolean {
    const n = al_len(body);
    return (
      al_bool((n >= 4n)) &&
      (al_bool(((n & 1n) === 0n)) && al_bool((u16BeAt(body, 0n) === al_wrap((n - 2n)))))
    );
  }

  /**
   * The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
   * mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
   */
  export function tlsKeyScheme(kind: string): bigint {
    if (al_eq(kind, sym("p256"))) {
      return 1027n;
    } else if (al_eq(kind, sym("mldsa44"))) {
      return 2308n;
    } else if (al_eq(kind, sym("mldsa65"))) {
      return 2309n;
    } else if (al_eq(kind, sym("mldsa87"))) {
      return 2310n;
    } else {
      return 2055n;
    }
  }

  /**
   * Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
   * ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
   */
  export function tlsSigalgsWire(): string {
    return (bytesU16Be(2055n) + bytesU16Be(1027n) + bytesU16Be(2052n) + bytesU16Be(2308n) + bytesU16Be(2309n) + bytesU16Be(2310n));
  }

  /** Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise. */
  export function tlsKeyKindOpt(s: string): string {
    if (al_equal(s, "ed25519")) {
      return sym("ed25519");
    } else if (al_equal(s, "p256")) {
      return sym("p256");
    } else if (al_equal(s, "mldsa44")) {
      return sym("mldsa44");
    } else if (al_equal(s, "mldsa65")) {
      return sym("mldsa65");
    } else if (al_equal(s, "mldsa87")) {
      return sym("mldsa87");
    } else {
      return sym("none");
    }
  }

  /** RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest"). */
  export function tlsHrrRandom(): string {
    return bytesConcat(
      [
        bytesByte(207n),
        bytesByte(33n),
        bytesByte(173n),
        bytesByte(116n),
        bytesByte(229n),
        bytesByte(154n),
        bytesByte(97n),
        bytesByte(17n),
        bytesByte(190n),
        bytesByte(29n),
        bytesByte(140n),
        bytesByte(2n),
        bytesByte(30n),
        bytesByte(101n),
        bytesByte(184n),
        bytesByte(145n),
        bytesByte(194n),
        bytesByte(162n),
        bytesByte(17n),
        bytesByte(22n),
        bytesByte(122n),
        bytesByte(187n),
        bytesByte(140n),
        bytesByte(94n),
        bytesByte(7n),
        bytesByte(158n),
        bytesByte(9n),
        bytesByte(226n),
        bytesByte(200n),
        bytesByte(168n),
        bytesByte(51n),
        bytesByte(156n)
      ]
    );
  }

  /**
   * Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
   * Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
   * The suite is the one the ServerHello will repeat.
   */
  export function tlsBuildHrr(sessionId: string, cipher: bigint, group: bigint): string {
    const exts = (bytesU16Be(43n) + bytesU16Be(2n) + bytesU16Be(772n) + bytesU16Be(51n) + bytesU16Be(2n) + bytesU16Be(group));
    const body = (bytesU16Be(771n) + tlsHrrRandom() + bytesByte(al_len(sessionId)) + sessionId + bytesU16Be(cipher) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(2n) + bytesU24Be(al_len(body)) + body);
  }

  /** Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels. */
  // local
  function tlsShRandomOk(sh: string): boolean {
    const rand = al_sub(sh, 6n, 38n);
    const tail8 = al_sub(sh, 30n, 38n);
    return (
      al_bool((!(al_equal(rand, tlsHrrRandom())))) &&
      (
        al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(1n)))))) &&
        al_bool((!(al_equal(tail8, ("DOWNGRD" + bytesByte(0n))))))
      )
    );
  }

  /**
   * Reject malformed PSK offers even when resumption is disabled. A well-framed modes
   * extension need not offer DHE; that only makes its PSKs ineligible for selection.
   */
  // local
  function tlsChPskValid(ch: string, ext: ReadonlyMap<bigint, string>): boolean {
    return (
      (!ext.has(41n))
        ? true
        : (() => {
          const modes = al_map_get_or(ext, 45n, "");
          const n = al_len(modes);
          return (
            (n >= 2n)
              ? (
                (al_at(modes, 0n) === al_wrap((n - 1n)))
                  ? (
                    al_truthy(tlsPskCheckLastExt(ch))
                      ? al_bool((!(tlsPskParseChExt(ch, (ext.get(41n) ?? null)) === null)))
                      : null
                  )
                  : null
              )
              : null
          );
        })()
    );
  }

  /** Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke). */
  // local
  function tlsKexModeDheLoop(s: string, i: bigint, end: bigint): boolean {
    return (
      (i < end)
        ? ((al_at(s, i) === 1n) ? true : tlsKexModeDheLoop(s, al_wrap((i + 1n)), end))
        : null
    );
  }

  /** Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered. */
  export function tlsChPskInfo(ch: string): [boolean, string] {
    const sidLen = al_at(ch, 38n);
    const csOff = al_wrap((39n + sidLen));
    const compOff = al_wrap((al_wrap((csOff + 2n)) + u16BeAt(ch, csOff)));
    const extOff = al_wrap((al_wrap((compOff + 1n)) + al_at(ch, compOff)));
    const ext = tlsExtAt(ch, extOff);
    if (((ext === null) || (!ext.has(41n)))) {
      return cons(null, "");
    } else {
      const modes = al_map_get_or(ext, 45n, "");
      const mn = al_len(modes);
      const dheOk = (
        (mn >= 2n)
          ? ((al_at(modes, 0n) === al_wrap((mn - 1n))) ? tlsKexModeDheLoop(modes, 1n, mn) : null)
          : null
      );
      return cons(dheOk, (ext.get(41n) ?? null));
    }
  }

  /**
   * Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
   * true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
   */
  export function tlsParseServerHelloPsk(sh: string, offered: readonly bigint[], groups: readonly bigint[], pskOffered: boolean): [bigint, bigint, string, boolean] | null {
    if (((al_len(sh) < 44n) ||
      (!(u16BeAt(sh, 4n) === 771n)) ||
      (!(al_at(sh, 38n) === 0n)) ||
      (!(al_truthy(i64Member(u16BeAt(sh, 39n), offered)))) ||
      (!(al_at(sh, 41n) === 0n)) ||
      (!al_truthy(tlsShRandomOk(sh))))) {
      return null;
    } else {
      const ext = tlsExtAt(sh, 42n);
      if (((ext === null) || (!(al_equal(al_map_get_or(ext, 43n, ""), bytesU16Be(772n)))))) {
        return null;
      } else {
        const n = al_len(ext);
        const hasPsk = al_bool(ext.has(41n));
        const pskOk = (
          al_truthy(pskOffered)
            ? (
              al_truthy(hasPsk)
                ? (al_bool((n === 3n)) && al_equal((ext.get(41n) ?? null), bytesU16Be(0n)))
                : null
            )
            : null
        );
        const fullOk = (al_bool((!al_truthy(hasPsk))) && al_bool((n === 2n)));
        const share = al_map_get_or(ext, 51n, "");
        const sn = al_len(share);
        const group = ((sn >= 4n) ? u16BeAt(share, 0n) : 0n);
        const want = ((group === 29n) ? 32n : 1120n);
        if (((al_truthy(pskOk) || al_truthy(fullOk)) &&
          (sn >= 4n) &&
          al_truthy(i64Member(group, groups)) &&
          ((group === 29n) || (group === 4588n)) &&
          (u16BeAt(share, 2n) === want) &&
          (sn === al_wrap((4n + want))))) {
          return [u16BeAt(sh, 39n), group, al_sub(share, 4n, sn), pskOk];
        } else {
          return null;
        }
      }
    }
  }

  /** Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK). */
  export function tlsParseServerHello(sh: string, offered: readonly bigint[], groups: readonly bigint[]): [bigint, bigint, string] | null {
    const r = tlsParseServerHelloPsk(sh, offered, groups, null);
    if ((r === null)) {
      return null;
    } else {
      return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
    }
  }

  /** Pack four big-endian 32-bit words, for fixed test vectors. */
  export function beWords(a: bigint, b: bigint, c: bigint, d: bigint): string {
    return (bytesU32Be(a) + bytesU32Be(b) + bytesU32Be(c) + bytesU32Be(d));
  }

  /**
   * Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
   * ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
   */
  export function tlsNegotiationSelfCheck(): boolean {
    const h2 = tlsAlpnExt(["h2"]);
    const h2Body = al_sub(h2, 4n, al_len(h2));
    const two = tlsAlpnExt(["h2", "http/1.1"]);
    const twoBody = al_sub(two, 4n, al_len(two));
    const sh = tlsBuildServerHello(zeroBytes(32n), 29n, zeroBytes(32n), "", 4865n);
    const cr = tlsBuildCertRequest();
    return (
      al_equal(tlsEeAlpn(new Map(), null), "")
        ? (
          al_equal(tlsEeAlpn(new Map(), ["h2"]), "")
            ? (
              al_equal(tlsEeAlpn(new Map<any, any>([[16n, h2Body]]), ["http/1.1", "h2"]), "h2")
                ? (
                  (tlsEeAlpn(new Map<any, any>([[16n, h2Body]]), ["http/1.1"]) === null)
                    ? (
                      (tlsEeAlpn(new Map<any, any>([[16n, h2Body]]), null) === null)
                        ? (
                          (tlsEeAlpn(new Map<any, any>([[16n, twoBody]]), ["h2", "http/1.1"]) === null)
                            ? (
                              (tlsEeAlpn(new Map<any, any>([[5n, ""]]), null) === null)
                                ? (
                                  (!(tlsParseServerHello(sh, [4867n, 4865n], [29n]) === null))
                                    ? (
                                      (tlsParseServerHello(sh, [4867n], [29n]) === null)
                                        ? (
                                          (tlsParseServerHello(sh, [4867n, 4865n], [4588n]) === null)
                                            ? (
                                              al_equal(tlsParseCertRequest(cr), al_sub(cr, 11n, al_len(cr)))
                                                ? (
                                                  (tlsParseCertRequest((al_sub(cr, 0n, 4n) + bytesByte(1n) + al_sub(cr, 5n, al_len(cr)))) === null)
                                                    ? (
                                                      (tlsParseCertRequest((bytesByte(13n) + bytesU24Be(3n) + bytesByte(0n) + bytesU16Be(0n))) === null)
                                                        ? (
                                                          al_truthy(tlsEmptyCertMsg(tlsBuildCert(null)))
                                                            ? al_bool((!al_truthy(tlsEmptyCertMsg(tlsBuildCert(["x"])))))
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector. */
  // local
  function tlsCertMsgFixture(der: string, ext: string): string {
    const entry = (bytesU24Be(al_len(der)) + der + bytesU16Be(al_len(ext)) + ext);
    const body = (bytesByte(0n) + bytesU24Be(al_len(entry)) + entry);
    return (bytesByte(11n) + bytesU24Be(al_len(body)) + body);
  }

  /** A Certificate entry may not carry extensions this client never requested; an empty vector is accepted. */
  export function tlsCertMsgSelfCheck(): boolean {
    const der = (bytesByte(48n) + bytesByte(1n) + bytesByte(0n));
    return (
      al_equal(tlsExtractLeafCert(tlsCertMsgFixture(der, "")), der) &&
      (
        al_bool((tlsExtractLeafCert(tlsCertMsgFixture(der, (bytesU16Be(18n) + bytesU16Be(0n)))) === null)) &&
        al_bool((tlsExtractCertChain(tlsCertMsgFixture(der, (bytesU16Be(5n) + bytesU16Be(0n)))) === null))
      )
    );
  }

  /**
   * Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
   * so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
   */
  // local
  function tlsEeCacheLoop(names: readonly string[], acc: readonly [string, string][]): readonly [string, string][] {
    if ((names === null)) {
      return reverse(acc);
    } else {
      return tlsEeCacheLoop(tail(names), cons(cons(head(names), tlsBuildEe(head(names))), acc));
    }
  }

  /** Cache the no-ALPN message as well as the server's configured ALPN choices. */
  export function tlsEeCache(names: readonly string[]): readonly [string, string][] {
    return cons(cons("", tlsBuildEe("")), tlsEeCacheLoop(names, null));
  }

  /**
   * Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
   * selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
   */
  export function tlsEeCacheGet(cache: readonly [string, string][], alpn: string): string {
    if ((cache === null)) {
      return tlsBuildEe(alpn);
    } else if (al_equal(head(cache)[0], alpn)) {
      return head(cache)[1];
    } else {
      return tlsEeCacheGet(tail(cache), alpn);
    }
  }

  /** Build EncryptedExtensions carrying only the selected ALPN protocol, if any. */
  export function tlsBuildEe(alpn: string): string {
    const exts = (al_equal(alpn, "") ? "" : tlsAlpnExt([alpn]));
    const body = (bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(8n) + bytesU24Be(al_len(body)) + body);
  }

  /** CertificateEntry list for a leaf-first DER chain, each with an empty extension vector. */
  // local
  function tlsCertEntries(ders: readonly string[], acc: readonly string[]): string {
    if ((ders === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return tlsCertEntries(tail(ders), cons((bytesU24Be(al_len(head(ders))) + head(ders) + bytesU16Be(0n)), acc));
    }
  }

  /** Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate". */
  export function tlsBuildCert(ders: readonly string[]): string {
    const entries = tlsCertEntries(ders, null);
    const clist = (bytesByte(0n) + bytesU24Be(al_len(entries)) + entries);
    return (bytesByte(11n) + bytesU24Be(al_len(clist)) + clist);
  }

  /** CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire). */
  export function tlsBuildCertRequest(): string {
    const algs = (bytesU16Be(12n) + tlsSigalgsWire());
    const exts = (bytesU16Be(13n) + bytesU16Be(al_len(algs)) + algs);
    const body = (bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(13n) + bytesU24Be(al_len(body)) + body);
  }

  /** Build Finished message. */
  export function tlsBuildFinished(baseKey: string, th: string): string {
    const verify = tls13FinishedVerify(baseKey, th);
    return (bytesByte(20n) + bytesU24Be(al_len(verify)) + verify);
  }

  /**
   * Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
   * no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
   */
  export function tlsClientCfg(sni: string, pin: string, caPem: string, requireCa: boolean): TLSClientCfg {
    return makeTlsclientcfg(
      sni,
      pin,
      caPem,
      requireCa,
      [4867n, 4865n, 4866n],
      null,
      null,
      "",
      sym("none"),
      tlsClientGroupsDefault(),
      null
    );
  }

  /**
   * Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
   * negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
   */
  export function tlsClientGroupsDefault(): readonly bigint[] {
    return [4588n, 29n];
  }

  /** Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits. */
  export function tlsOptMs(opts: ReadonlyMap<string, string>, key: string, default_: bigint): bigint {
    const s = al_map_get_or(opts, key, "");
    if ((al_len(s) === 0n)) {
      return default_;
    } else if (((al_len(s) > 9n) || (!(al_truthy(httpDigitsOk(s, 0n)))))) {
      return -2n;
    } else {
      return decimalAt(s, 0n, 0n);
    }
  }

  /** Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "". */
  // local
  /** @caps !fs-ro */
  function tlsLoadPemArgument(pemOrPath: string): string {
    if ((al_len(pemOrPath) === 0n)) {
      return "";
    } else if ((stringFind(pemOrPath, "-----BEGIN ", 0n) >= 0n)) {
      return pemOrPath;
    } else {
      return readFile(pemOrPath);
    }
  }

  /**
   * Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
   * "chacha20" offer one; nil if unknown.
   */
  export function tlsClientSuites(s: string): readonly bigint[] | null {
    if (al_equal(s, "")) {
      return [4867n, 4865n, 4866n];
    } else if (al_equal(s, "aes128gcm")) {
      return [4865n];
    } else if (al_equal(s, "aes256gcm")) {
      return [4866n];
    } else if (al_equal(s, "chacha20")) {
      return [4867n];
    } else {
      return null;
    }
  }

  /** Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown. */
  export function tlsServerSuite(s: string): bigint {
    if (al_equal(s, "")) {
      return 0n;
    } else if (al_equal(s, "aes128gcm")) {
      return 4865n;
    } else if (al_equal(s, "aes256gcm")) {
      return 4866n;
    } else if (al_equal(s, "chacha20")) {
      return 4867n;
    } else {
      return -1n;
    }
  }

  /** TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7). */
  export function tlsGroupX25519(): bigint {
    return 29n;
  }

  /** TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519. */
  export function tlsGroupHybrid(): bigint {
    return 4588n;
  }

  /** Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids. */
  // local
  function tlsGroupsCsv(s: string, off: bigint, acc: readonly bigint[]): readonly bigint[] | null {
    const comma = bytesFindByte(s, off, 44n);
    const stop = ((comma < 0n) ? al_len(s) : comma);
    const name = bytesAsciiDowncase(al_sub(s, off, stop));
    const id = (al_equal(name, "x25519") ? 29n : (al_equal(name, "x25519mlkem768") ? 4588n : 0n));
    if (((id === 0n) || al_truthy(i64Member(id, acc)))) {
      return null;
    } else if ((comma < 0n)) {
      return reverse(cons(id, acc));
    } else {
      return tlsGroupsCsv(s, al_wrap((comma + 1n)), cons(id, acc));
    }
  }

  /** Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name. */
  export function tlsGroupsOpt(s: string, default_: readonly bigint[]): readonly bigint[] | null {
    if (al_equal(s, "")) {
      return default_;
    } else {
      return tlsGroupsCsv(s, 0n, null);
    }
  }

  /**
   * X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
   * scalar; nil when either input is malformed.
   */
  export function tlsKemClientShare(seed: string, xSk: string): string | null {
    const __xar_m = kem.x25519Mlkem768ClientShare(seed, xSk);
    if (false) {
      return share;
    }
    if (false) {
      return null;
    }
    return null;
  }

  /**
   * Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
   * malformed or non-canonical client ek or an all-zero X25519 secret.
   */
  export function tlsKemServerEncaps(share: string, m: string, xSk: string): [string, string] | null {
    const __xar_m = kem.x25519Mlkem768ServerEncaps(share, m, xSk);
    if (false) {
      return cons(kem.kemencCt(enc), kem.kemencSs(enc));
    }
    if (false) {
      return null;
    }
    return null;
  }

  /**
   * Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
   * wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
   */
  export function tlsKemClientDecaps(seed: string, xSk: string, share: string): string | null {
    const __xar_m = kem.x25519Mlkem768ClientDecaps(seed, xSk, share);
    if (false) {
      return ss;
    }
    if (false) {
      return null;
    }
    return null;
  }

  /** Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow. */
  export function tlsSeqCount(seq: Word64): bigint {
    if ((word64Hi(seq) >= 16n)) {
      return 68719476736n;
    } else {
      return al_wrap((al_wrap((word64Hi(seq) * 4294967296n)) + word64Lo(seq)));
    }
  }

  /**
   * Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
   * for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
   */
  export function tlsRecordLimit(keyLen: bigint, _rx: boolean): bigint {
    if (((keyLen === 16n) || (keyLen === 33n))) {
      return 8388608n;
    } else {
      return 68719476736n;
    }
  }

  /** Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds. */
  export function tlsKexSelfCheck(): boolean {
    const seed = ("alien-kex-seed" + zeroBytes(50n));
    const cx = (bytesByte(7n) + zeroBytes(31n));
    const sx = (bytesByte(9n) + zeroBytes(31n));
    const m = (bytesByte(3n) + zeroBytes(31n));
    const share = tlsKemClientShare(seed, cx);
    const enc = ((share === null) ? null : tlsKemServerEncaps(share, m, sx));
    const ss = ((enc === null) ? null : tlsKemClientDecaps(seed, cx, head(enc)));
    return (
      al_equal(tlsGroupsOpt("", [29n]), [29n]) &&
      (
        al_equal(tlsGroupsOpt("X25519MLKEM768,x25519", null), [4588n, 29n]) &&
        (
          al_bool((tlsGroupsOpt("x25519,x25519", null) === null)) &&
          (
            al_bool((tlsGroupsOpt("x25519,", null) === null)) &&
            (
              al_bool((tlsGroupsOpt("secp256r1", null) === null)) &&
              (
                al_bool((tlsRecordLimit(16n, null) === 8388608n)) &&
                (
                  al_bool((tlsRecordLimit(32n, null) === 68719476736n)) &&
                  (
                    al_bool((tlsRecordLimit(16n, true) === 8388608n)) &&
                    (
                      al_bool((tlsRecordLimit(32n, true) === 68719476736n)) &&
                      (
                        al_bool((tlsRecordLimit(33n, null) === 8388608n)) &&
                        (
                          al_bool((tlsRecordLimit(33n, true) === 8388608n)) &&
                          (
                            al_bool((tlsSeqCount(makeWord64(4294967295n, 4294967295n)) === 68719476736n)) &&
                            (
                              al_bool((tlsSeqCount(makeWord64(1n, 5n)) === 4294967301n)) &&
                              (
                                al_bool((!(share === null))) &&
                                (
                                  al_bool((al_len(share) === 1216n)) &&
                                  (
                                    al_bool((!(enc === null))) &&
                                    (
                                      al_bool((al_len(head(enc)) === 1120n)) &&
                                      (
                                        al_bool((al_len(tail(enc)) === 64n)) &&
                                        (
                                          al_equal(ss, tail(enc)) &&
                                          (
                                            al_bool((tlsKemServerEncaps(al_sub(share, 0n, 1215n), m, sx) === null)) &&
                                            al_bool((tlsKemClientDecaps(seed, cx, al_sub(head(enc), 0n, 1119n)) === null))
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    );
  }

  /**
   * Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
   * identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
   * the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
   */
  export function tlsClientTrustOk(cfg: TLSClientCfg): boolean {
    if (al_truthy(tlsclientcfgRequireCa(cfg))) {
      return (
        al_truthy(httpsWireAtomP(tlsclientcfgSni(cfg)))
          ? (
            al_bool((!(al_equal(tlsclientcfgCaPem(cfg), "")))) &&
            al_bool((!(x509ParseRoots(pemParseCerts(tlsclientcfgCaPem(cfg)), null) === null)))
          )
          : null
      );
    } else {
      return ((al_len(tlsclientcfgPin(cfg)) === 32n) ? true : tlsclientcfgInsecure(cfg));
    }
  }

  /** System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable. */
  /** @caps !fs-ro */
  export function tlsSystemCaPem(): string {
    if ((!(sysStat("/etc/ssl/certs/ca-certificates.crt") === null))) {
      return readFile("/etc/ssl/certs/ca-certificates.crt");
    } else if ((!(sysStat("/etc/pki/tls/certs/ca-bundle.crt") === null))) {
      return readFile("/etc/pki/tls/certs/ca-bundle.crt");
    } else {
      return "";
    }
  }

  /** The client's key share for group ("" when it sent none). */
  export function tlsHelloShare(hello: TLSHello, group: bigint): string {
    if ((group === tlsGroupHybrid())) {
      return al_at(hello, 5n);
    } else {
      return al_at(hello, 0n);
    }
  }

  /**
   * First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
   * as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
   */
  export function tlsGroupWithShare(hello: TLSHello, groups: readonly bigint[]): [bigint, string] | null {
    if ((groups === null)) {
      return null;
    } else if (((!(al_equal(tlsHelloShare(hello, head(groups)), ""))) &&
      al_truthy(tlsIdOffered(al_at(hello, 6n), 2n, head(groups))))) {
      return cons(head(groups), tlsHelloShare(hello, head(groups)));
    } else {
      return tlsGroupWithShare(hello, tail(groups));
    }
  }

  /** First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest. */
  export function tlsGroupSupported(hello: TLSHello, groups: readonly bigint[]): [bigint, string] | null {
    if ((groups === null)) {
      return null;
    } else if (al_truthy(tlsIdOffered(al_at(hello, 6n), 2n, head(groups)))) {
      return cons(head(groups), "");
    } else {
      return tlsGroupSupported(hello, tail(groups));
    }
  }

  /**
   * Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
   * (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
   * identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
   */
  /** @caps !fs-ro */
  export function tlsClientIdentity(opts: ReadonlyMap<string, string>): [[string, string], readonly string[]] | null {
    const certPem = tlsLoadPemArgument(al_map_get_or(opts, sym("client-cert-pem"), ""));
    const keyPem = tlsLoadPemArgument(al_map_get_or(opts, sym("client-key-pem"), ""));
    const certDer = al_map_get_or(opts, sym("client-cert-der"), "");
    const rawKey = al_map_get_or(opts, sym("client-key"), "");
    const kindS = al_map_get_or(opts, sym("client-key-kind"), "");
    const rawKind = tlsKeyKindOpt((al_equal(kindS, "") ? "ed25519" : kindS));
    const chain = (al_equal(certPem, "") ? (al_equal(certDer, "") ? null : [certDer]) : pemParseCerts(certPem));
    const key = ((!(al_equal(keyPem, ""))) ? pemParseEcKey(keyPem) : (al_equal(rawKey, "") ? null : (al_eq(rawKind, sym("none")) ? null : cons(rawKind, rawKey))));
    if (((chain === null) && al_equal(keyPem, "") && al_equal(rawKey, ""))) {
      return cons(cons(sym("none"), ""), null);
    } else if (((chain === null) || (key === null) || (!(al_len(tail(key)) === 32n)))) {
      return null;
    } else if ((al_eq(head(key), sym("p256")) && (!al_truthy(p256ScalarOk(tail(key)))))) {
      return null;
    } else {
      return cons(key, chain);
    }
  }

  /** Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash. */
  export function tlsCvContext(thHash: string, client: boolean): string {
    return ("                                                                " + (al_truthy(client) ? "TLS 1.3, client CertificateVerify" : "TLS 1.3, server CertificateVerify") + bytesByte(0n) + thHash);
  }

  /**
   * Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
   * supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
   * protocol ("" when none) or nil to reject.
   */
  export function tlsEeAlpn(ext: ReadonlyMap<bigint, string>, offered: readonly string[]): string | null {
    const sni = al_bool(ext.has(0n));
    const groups = al_bool(ext.has(10n));
    const alpn = al_bool(ext.has(16n));
    if (((al_len(ext) === al_wrap((al_wrap(((al_truthy(sni) ? 1n : 0n) + (al_truthy(groups) ? 1n : 0n))) + (al_truthy(alpn) ? 1n : 0n)))) &&
      ((!al_truthy(sni)) || al_equal((ext.get(0n) ?? null), "")) &&
      ((!al_truthy(groups)) ||
        al_truthy((() => {
          const ids = (ext.get(10n) ?? null);
          const n = al_len(ids);
          return (
            al_bool((n >= 4n)) &&
            (al_bool(((n & 1n) === 0n)) && al_bool((u16BeAt(ids, 0n) === al_wrap((n - 2n)))))
          );
        })())))) {
      if ((!al_truthy(alpn))) {
        return "";
      } else {
        const names = tlsAlpnParse((ext.get(16n) ?? null));
        if (((!(names === null)) && (tail(names) === null) && al_truthy(strMember(head(names), offered)))) {
          return head(names);
        } else {
          return null;
        }
      }
    } else {
      return null;
    }
  }

  /**
   * Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
   * signature_algorithms. Returns that extension body, or nil to reject.
   */
  export function tlsParseCertRequest(msg: string): string | null {
    if (((al_len(msg) < 7n) || (!(al_at(msg, 4n) === 0n)))) {
      return null;
    } else {
      const ext = tlsExtAt(msg, 5n);
      if (((!(ext === null)) && ext.has(13n) && al_truthy(tlsSigalgsOk((ext.get(13n) ?? null))))) {
        return (ext.get(13n) ?? null);
      } else {
        return null;
      }
    }
  }

  /**
   * Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
   * Comparison always scans every verify byte.
   */
  export function tlsFinishedOk(msg: string, key: string, th: string): boolean {
    const n = al_wrap((4n + al_len(key)));
    return ((al_len(msg) === n) ? bytesCtEq(al_sub(msg, 4n, n), tls13FinishedVerify(key, th)) : null);
  }

  /** A boolean option is set unless absent, "0", "false" or "no". */
  export function tlsOptFlag(opts: ReadonlyMap<string, string>, key: string): boolean {
    const s = al_map_get_or(opts, key, "");
    return al_bool((!(al_equal(s, "") || al_equal(s, "0") || al_equal(s, "false") || al_equal(s, "no"))));
  }

  /** True for the mTLS "no certificate" Certificate: empty context and empty certificate_list. */
  export function tlsEmptyCertMsg(msg: string): boolean {
    return (
      al_bool((al_len(msg) === 8n)) &&
      (al_bool((al_at(msg, 4n) === 0n)) && al_bool((u24BeAt(msg, 5n) === 0n)))
    );
  }

  /**
   * Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
   * path-building work done before any client signature is checked.
   */
  export function tlsMaxClientChain(): bigint {
    return 5n;
  }

  /**
   * Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
   * chain of colliding CA candidates cannot drive path building at all.
   */
  export function tlsMaxPeerChain(): bigint {
    return 16n;
  }

  /** Validate one NewSessionTicket's vectors. This profile intentionally discards tickets. */
  export function tlsTicketOk(msg: string): boolean {
    const n = al_len(msg);
    return (
      (n >= 17n)
        ? (() => {
          const ticket = al_wrap((13n + al_at(msg, 12n)));
          return (
            (al_wrap((ticket + 2n)) <= n)
              ? (() => {
                const size = u16BeAt(msg, ticket);
                return (
                  al_bool((size > 0n)) &&
                  al_bool((!(tlsExtAt(msg, al_wrap((al_wrap((ticket + 2n)) + size))) === null)))
                );
              })()
              : null
          );
        })()
        : null
    );
  }

  /**
   * Split one post-handshake record into complete messages, holding at most one partial message as
   * fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
   * KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
   */
  export function tlsPhSplit(body: string, off: bigint, pend: readonly string[], have: bigint, want: bigint, msgs: readonly string[], client: boolean): TLSPostHs | null {
    const n = al_len(body);
    if ((off === n)) {
      return [reverse(msgs), pend, have, want];
    } else if ((want < 0n)) {
      const take = ((al_wrap((n - off)) < al_wrap((4n - have))) ? al_wrap((n - off)) : al_wrap((4n - have)));
      const hdr = (bytesConcat(reverse(pend)) + al_sub(body, off, al_wrap((off + take))));
      if ((al_len(hdr) < 4n)) {
        return [reverse(msgs), [hdr], al_len(hdr), -1n];
      } else {
        const typ = al_at(hdr, 0n);
        const total = al_wrap((4n + u24BeAt(hdr, 1n)));
        if ((((typ === 4n) && al_truthy(client) && (total <= 131850n)) || ((typ === 24n) && (total === 5n)))) {
          return tlsPhSplit(body, al_wrap((off + take)), [hdr], 4n, total, msgs, client);
        } else {
          return null;
        }
      }
    } else {
      const take = ((al_wrap((n - off)) < al_wrap((want - have))) ? al_wrap((n - off)) : al_wrap((want - have)));
      const pend_2 = cons(al_sub(body, off, al_wrap((off + take))), pend);
      const have_2 = al_wrap((have + take));
      if ((have_2 < want)) {
        return [reverse(msgs), pend_2, have_2, want];
      } else {
        return tlsPhSplit(body, al_wrap((off + take)), null, 0n, -1n, cons(bytesConcat(reverse(pend_2)), msgs), client);
      }
    }
  }

  /** Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default). */
  // local
  function httpsMaxHeader(): bigint {
    return 65536n;
  }

  /** Empty mailbox marker for an HTTPS worker actor monitored by https-reaper. */
  export type HttpsWorkerMsg = { tag: "HttpsWorkerUnused" };
  export function HttpsWorkerUnused(): HttpsWorkerMsg { return { tag: "HttpsWorkerUnused" }; }

  /** Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid). */
  export type TlsHttpsReaperMsg = string | readonly (string | bigint | Pid<HttpsWorkerMsg>)[];

  /**
   * Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
   * still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
   * silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
   */
  /** @caps (!io !actors) */
  export function acrHttpsAcceptLoop(lfd: bigint, reaper: Pid<TlsHttpsReaperMsg>): boolean {
    const fd = acrTcpAccept(lfd, -1n);
    if ((!(fd === null))) {
      send(reaper, cons(sym("accept"), cons(fd, null)));
      return acrHttpsAcceptLoop(lfd, reaper);
    } else if ((acrTcpRead(lfd, 0n, 0n) === null)) {
      send(reaper, sym("stop"));
      return true;
    } else {
      {
        const __xar_msg = recvTimeout(20n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
        }
      }
      return acrHttpsAcceptLoop(lfd, reaper);
    }
  }

  /**
   * Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
   * seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
   */
  export interface HttpAcc {
    readonly chunks: readonly string[];
    readonly total: bigint;
    readonly tail: string;
    readonly bodyStart: bigint;
    readonly want: bigint;
  }

  /** An empty reader. */
  export function httpAccNew(): HttpAcc {
    return makeHttpacc(null, 0n, "", -1n, -1n);
  }

  /**
   * Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
   * Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
   */
  // local
  function httpAccFindEnd(tail_2: string, data: string, base: bigint): bigint {
    const j = stringFind((tail_2 + al_sub(data, 0n, ((al_len(data) < 3n) ? al_len(data) : 3n))), "\r\n\r\n", 0n);
    if ((j >= 0n)) {
      return al_wrap((al_wrap((base - al_len(tail_2))) + al_wrap((j + 4n))));
    } else {
      const k = stringFind(data, "\r\n\r\n", 0n);
      if ((k < 0n)) {
        return -1n;
      } else {
        return al_wrap((base + al_wrap((k + 4n))));
      }
    }
  }

  /** The last three stream bytes after appending data. */
  // local
  function httpAccTail(tail_2: string, data: string): string {
    if ((al_len(data) >= 3n)) {
      return al_sub(data, al_wrap((al_len(data) - 3n)), al_len(data));
    } else {
      const j = (tail_2 + data);
      return al_sub(j, ((al_len(j) > 3n) ? al_wrap((al_len(j) - 3n)) : 0n), al_len(j));
    }
  }

  /** Join the received chunks once. */
  export function httpAccBytes(a: HttpAcc): string {
    return bytesConcat(reverse(httpaccChunks(a)));
  }

  /**
   * Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
   * An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
   * rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
   * Transfer-Encoding.
   */
  export function httpAccPush(a: HttpAcc, data: string, maxLen: bigint): HttpAcc | null {
    if ((al_len(data) === 0n)) {
      return a;
    } else {
      const base = httpaccTotal(a);
      const total = al_wrap((base + al_len(data)));
      const chunks = cons(data, httpaccChunks(a));
      if ((total > maxLen)) {
        return null;
      } else if ((httpaccBodyStart(a) >= 0n)) {
        return makeHttpacc(chunks, total, "", httpaccBodyStart(a), httpaccWant(a));
      } else {
        const bs = httpAccFindEnd(httpaccTail(a), data, base);
        if ((bs < 0n)) {
          if ((total > httpsMaxHeader())) {
            return null;
          } else {
            return makeHttpacc(chunks, total, httpAccTail(httpaccTail(a), data), -1n, -1n);
          }
        } else if ((bs > httpsMaxHeader())) {
          return null;
        } else {
          const buf = bytesConcat(reverse(chunks));
          const cl = parseHttpContentLength(buf, 0n, bs, -2n);
          if ((cl === -1n)) {
            return null;
          } else if ((cl === -2n)) {
            return makeHttpacc([buf], total, "", bs, -2n);
          } else if ((al_wrap((bs + cl)) > maxLen)) {
            return null;
          } else {
            return makeHttpacc([buf], total, "", bs, al_wrap((bs + cl)));
          }
        }
      }
    }
  }

  /** Request record passed to legacy HTTPS handlers (headers are not exposed by this profile). */
  export type TlsHttpReq = AlRecord<{ ":body": string; ":method": string; ":path": string; ":query": string }>;

  /** Response record accepted by build-http-resp; invalid status or header values still fail closed to 500. */
  export type TlsHttpResp = ReadonlyMap<unknown, unknown>;

  /** Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types. */
  // local
  function toTlsResp<R>(m: ReadonlyMap<string, R>): TlsHttpResp {
    const stOk = (
      (!m.has(sym(":status")))
        ? true
        : (() => {
          const s = (m.get(sym(":status")) ?? null);
          return ((numberp(s) && al_bool((!f64p(s)))) || stringp(s));
        })()
    );
    const bOk = (al_bool((!m.has(sym(":body")))) || stringp((m.get(sym(":body")) ?? null)));
    const ctOk = (al_bool((!m.has(sym(":content-type")))) || stringp((m.get(sym(":content-type")) ?? null)));
    if ((!(al_truthy(stOk) && al_truthy(bOk) && al_truthy(ctOk)))) {
      return new Map<any, any>([[sym(":status"), -1n]]);
    } else {
      const r0 = (
        m.has(sym(":status"))
          ? (() => {
            const s = (m.get(sym(":status")) ?? null);
            if (stringp(s)) {
              return new Map<any, any>([[sym(":status"), s]]);
            } else if ((numberp(s) && (!f64p(s)) && (s >= 100n) && (s <= 999n))) {
              return new Map<any, any>([[sym(":status"), al_int(s)]]);
            } else {
              return new Map<any, any>([[sym(":status"), -1n]]);
            }
          })()
          : new Map<any, any>([[sym(":status"), 200n]])
      );
      const r1 = (
        m.has(sym(":body"))
          ? (() => {
            const b = (m.get(sym(":body")) ?? null);
            if (stringp(b)) {
              return mapPut(r0, sym(":body"), b);
            } else {
              return r0;
            }
          })()
          : r0
      );
      const r2 = (
        m.has(sym(":content-type"))
          ? (() => {
            const c = (m.get(sym(":content-type")) ?? null);
            if (stringp(c)) {
              return mapPut(r1, sym(":content-type"), c);
            } else {
              return r1;
            }
          })()
          : r1
      );
      return r2;
    }
  }

  /** Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile. */
  /** @caps !e */
  export function callHttpHandler<R>(handler: ((a0: TlsHttpReq) => ReadonlyMap<string, R>), data: string): TlsHttpResp {
    const nl = stringFind(data, "\r\n", 0n);
    const line = ((nl < 0n) ? "" : al_sub(data, 0n, nl));
    const sp1 = bytesFindByte(line, 0n, 32n);
    const sp2 = ((sp1 < 0n) ? -1n : bytesFindByte(line, al_wrap((sp1 + 1n)), 32n));
    const method = ((sp1 < 0n) ? "" : al_sub(line, 0n, sp1));
    const fpath = ((sp2 < 0n) ? "" : al_sub(line, al_wrap((sp1 + 1n)), sp2));
    const qpos = bytesFindByte(fpath, 0n, 63n);
    const path = ((qpos < 0n) ? fpath : al_sub(fpath, 0n, qpos));
    const query = ((qpos < 0n) ? "" : al_sub(fpath, al_wrap((qpos + 1n)), al_len(fpath)));
    const start = findHttpBodyStart(data, 0n);
    const body = ((start < 0n) ? "" : al_sub(data, start, al_len(data)));
    return toTlsResp(handler(new Map<any, any>([
      [sym(":method"), method],
      [sym(":path"), path],
      [sym(":query"), query],
      [sym(":body"), body]
    ])));
  }

  /** Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF. */
  // local
  function httpValueOk(s: string, i: bigint): boolean {
    return (
      (i >= al_len(s))
        ? true
        : (() => {
          const c = al_at(s, i);
          return (((c === 9n) || ((c >= 32n) && (!(c === 127n)))) ? httpValueOk(s, al_wrap((i + 1n))) : null);
        })()
    );
  }

  /** True when s[i..) is all ASCII digits. */
  // local
  function httpDigitsOk(s: string, i: bigint): boolean {
    return (
      (i >= al_len(s))
        ? true
        : (
          (al_at(s, i) >= 48n)
            ? ((al_at(s, i) <= 57n) ? httpDigitsOk(s, al_wrap((i + 1n))) : null)
            : null
        )
    );
  }

  /** Standard reason phrases for common codes; other valid codes get a neutral phrase. */
  // local
  function httpReason(code: bigint): string {
    if ((code === 200n)) {
      return "OK";
    } else if ((code === 201n)) {
      return "Created";
    } else if ((code === 204n)) {
      return "No Content";
    } else if ((code === 301n)) {
      return "Moved Permanently";
    } else if ((code === 302n)) {
      return "Found";
    } else if ((code === 304n)) {
      return "Not Modified";
    } else if ((code === 400n)) {
      return "Bad Request";
    } else if ((code === 401n)) {
      return "Unauthorized";
    } else if ((code === 403n)) {
      return "Forbidden";
    } else if ((code === 404n)) {
      return "Not Found";
    } else if ((code === 405n)) {
      return "Method Not Allowed";
    } else if ((code === 413n)) {
      return "Content Too Large";
    } else if ((code === 500n)) {
      return "Internal Server Error";
    } else if ((code === 503n)) {
      return "Service Unavailable";
    } else {
      return "Status";
    }
  }

  /** Serialize a validated status line, Content-Type, exact Content-Length and body. */
  // local
  function httpRespWire(code: bigint, ct: string, body: string): string {
    return ("HTTP/1.1 " + numberToString(code) + " " + httpReason(code) + "\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
  }

  /**
   * Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
   * that is not one header field value becomes a 500, so handler output that echoes request data can never
   * split the response or inject headers.
   */
  export function buildHttpResp(resp: TlsHttpResp): string {
    const status = (resp.has(sym(":status")) ? alRec70823c46GetStatus(resp) : 200n);
    const body = (resp.has(sym(":body")) ? alRec07af93edGetBody(resp) : "");
    const ct = (resp.has(sym(":content-type")) ? alRecf99827adGetContentType(resp) : "text/plain");
    const code = ((numberp(status) && (status >= 100n) && (status <= 999n)) ? status : ((stringp(status) &&
      (al_len(status) === 3n) &&
      al_truthy(httpDigitsOk(status, 0n)) &&
      (!(al_at(status, 0n) === 48n))) ? decimalAt(status, 0n, 0n) : -1n));
    if (((code > 0n) && (al_len(ct) > 0n) && al_truthy(httpValueOk(ct, 0n)))) {
      return httpRespWire(code, ct, body);
    } else {
      return httpRespWire(500n, "text/plain", "Internal Server Error");
    }
  }

  /** Find the offset after the HTTP header terminator, or -1 when incomplete. */
  export function findHttpBodyStart(resp: string, i: bigint): bigint {
    const end = stringFind(resp, "\r\n\r\n", i);
    if ((end < 0n)) {
      return -1n;
    } else {
      return al_wrap((end + 4n));
    }
  }

  /** Accept only trailing spaces/tabs after the decimal header value. */
  // local
  function httpOwsOnly(s: string, i: bigint, end: bigint): boolean {
    return (
      (i === end)
        ? true
        : (() => {
          const c = al_at(s, i);
          return (((c === 32n) || (c === 9n)) ? httpOwsOnly(s, al_wrap((i + 1n)), end) : null);
        })()
    );
  }

  /** Parse a bounded decimal Content-Length with optional whitespace on either side. */
  // local
  function parseClDigits(s: string, i: bigint, end: bigint, acc: bigint, seen: boolean): bigint {
    if ((i >= end)) {
      if (al_truthy(seen)) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      const c = al_at(s, i);
      if (((c >= 48n) && (c <= 57n))) {
        if ((acc > 419430n)) {
          return -1n;
        } else {
          const v = al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n))));
          if ((v > 4194304n)) {
            return -1n;
          } else {
            return parseClDigits(s, al_wrap((i + 1n)), end, v, true);
          }
        }
      } else if (((c === 32n) || (c === 9n))) {
        if (al_truthy(seen)) {
          if (al_truthy(httpOwsOnly(s, al_wrap((i + 1n)), end))) {
            return acc;
          } else {
            return -1n;
          }
        } else {
          return parseClDigits(s, al_wrap((i + 1n)), end, acc, null);
        }
      } else {
        return -1n;
      }
    }
  }

  /** Case-insensitive prefix check for "content-length:" at s[i..end). */
  // local
  function isClHeaderAt(s: string, i: bigint, end: bigint, pat: string, j: bigint): boolean {
    if ((j >= al_len(pat))) {
      return true;
    } else if ((al_wrap((i + j)) >= end)) {
      return null;
    } else {
      const c = al_at(s, al_wrap((i + j)));
      const lc = (((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c);
      if ((lc === al_at(pat, j))) {
        return isClHeaderAt(s, i, end, pat, al_wrap((j + 1n)));
      } else {
        return null;
      }
    }
  }

  /**
   * Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
   * Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
   */
  export function parseHttpContentLength(hdrs: string, i: bigint, end: bigint, found: bigint): bigint {
    if ((i >= end)) {
      return found;
    } else {
      const nl0 = bytesFindByte(hdrs, i, 10n);
      const nextI = (((nl0 < 0n) || (nl0 >= end)) ? end : al_wrap((nl0 + 1n)));
      if (al_truthy(isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0n))) {
        return -1n;
      } else if (al_truthy(isClHeaderAt(hdrs, i, end, "content-length:", 0n))) {
        if ((!(found === -2n))) {
          return -1n;
        } else {
          const v = (
            ((nl0 < al_wrap((i + 16n))) || (!(al_at(hdrs, al_wrap((nl0 - 1n))) === 13n)))
              ? -1n
              : parseClDigits(hdrs, al_wrap((i + 15n)), al_wrap((nl0 - 1n)), 0n, null)
          );
          if ((v < 0n)) {
            return -1n;
          } else {
            return parseHttpContentLength(hdrs, nextI, end, v);
          }
        }
      } else {
        return parseHttpContentLength(hdrs, nextI, end, found);
      }
    }
  }

  /** Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host). */
  // local
  function httpsWireAtomLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b <= 32n)) || al_bool((b === 127n)));
    })())) {
      return null;
    } else {
      return httpsWireAtomLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes. */
  export function httpsWireAtomP(s: string): boolean {
    return ((al_len(s) > 0n) ? httpsWireAtomLoop(s, 0n, al_len(s)) : null);
  }

  /**
   * A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
   * empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
   * request or response line.
   */
  export function httpsSelfCheck(): boolean {
    const a1 = httpAccPush(httpAccNew(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304n);
    const a2 = ((a1 === null) ? null : httpAccPush(a1, "\n\r", 4194304n));
    const a3 = ((a2 === null) ? null : httpAccPush(a2, "\nab", 4194304n));
    const a4 = ((a3 === null) ? null : httpAccPush(a3, "c", 4194304n));
    const a5 = ((a4 === null) ? null : httpAccPush(a4, "", 4194304n));
    const badCt = buildHttpResp(new Map<any, any>([
      [sym(":status"), "200"],
      [sym(":content-type"), "text/html\r\nSet-Cookie: a=b"],
      [sym(":body"), "x"]
    ]));
    const ok = buildHttpResp(new Map<any, any>([[sym(":status"), "404"], [sym(":body"), "none"]]));
    return (
      (!(a2 === null))
        ? (
          (httpaccBodyStart(a2) < 0n)
            ? (
              (!(a3 === null))
                ? (
                  (httpaccBodyStart(a3) === 37n)
                    ? (
                      (httpaccWant(a3) === 40n)
                        ? (
                          (httpaccTotal(a3) === 39n)
                            ? (
                              (!(a4 === null))
                                ? (
                                  al_equal(al_sub(httpAccBytes(a4), 0n, 40n), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc")
                                    ? (
                                      (!(a5 === null))
                                        ? (
                                          (httpaccTotal(a5) === 40n)
                                            ? (
                                              (al_len(httpaccChunks(a5)) === al_len(httpaccChunks(a4)))
                                                ? (
                                                  (httpAccPush(httpAccNew(), zeroBytes(65537n), 4194304n) === null)
                                                    ? (
                                                      (httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304n) === null)
                                                        ? (
                                                          (httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304n) === null)
                                                            ? (
                                                              (stringFind(badCt, "HTTP/1.1 500 ", 0n) === 0n)
                                                                ? (
                                                                  (stringFind(badCt, "Set-Cookie", 0n) < 0n)
                                                                    ? (
                                                                      (stringFind(ok, "HTTP/1.1 404 Not Found\r\n", 0n) === 0n)
                                                                        ? (
                                                                          (stringFind(
                                                                            buildHttpResp(new Map<any, any>([[sym(":status"), "2x0"], [sym(":body"), ""]])),
                                                                            "HTTP/1.1 500 ",
                                                                            0n
                                                                          ) === 0n)
                                                                            ? (
                                                                              al_truthy(httpsWireAtomP("/ok?x=1"))
                                                                                ? (
                                                                                  al_bool((!(al_truthy(httpsWireAtomP("/a\r\nX: y"))))) &&
                                                                                  al_bool((!(al_truthy(httpsWireAtomP("GE T")))))
                                                                                )
                                                                                : null
                                                                            )
                                                                            : null
                                                                        )
                                                                        : null
                                                                    )
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110. */
  export function httpsHostHeader(sni: string): string {
    if (((bytesFindByte(sni, 0n, 58n) >= 0n) &&
      (!((al_len(sni) >= 2n) &&
        (al_at(sni, 0n) === 91n) &&
        (al_at(sni, al_wrap((al_len(sni) - 1n))) === 93n))))) {
      return ("[" + sni + "]");
    } else {
      return sni;
    }
  }

}

function alRec70823c46GetStatus(r: ReadonlyMap<unknown, unknown>): bigint | string | null {
  return (r.get(sym(":status")) ?? null) as bigint | string | null;
}

function alRec07af93edGetBody(r: ReadonlyMap<unknown, unknown>): string | null {
  return (r.get(sym(":body")) ?? null) as string | null;
}

function alRecf99827adGetContentType(r: ReadonlyMap<unknown, unknown>): string | null {
  return (r.get(sym(":content-type")) ?? null) as string | null;
}

