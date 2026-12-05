// [Alien pure view (ts) | 128 fns, 22 structs | 81 effectful]
// effects: spawn=5
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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

import * as res from "./result";

import * as sup from "./acr_supervisor";

import * as otp from "./acr_otp";

export namespace acr_reload {
  // export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

  /** Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact. */
  export interface XaoInfo {
    readonly format: string;
    readonly objId: string;
    readonly arch: string;
    readonly flags: bigint;
    readonly textLen: bigint;
    readonly gdataLen: bigint;
    readonly cdataLen: bigint;
    readonly sha256Hex: string;
    readonly byteLen: bigint;
  }

  /** Convert a 0..15 nibble integer to its lowercase ASCII hex character code. */
  // local
  function hexNibble(n: bigint): bigint {
    if ((n < 10n)) {
      return al_wrap((48n + n));
    } else {
      return al_wrap((87n + n));
    }
  }

  /** Tail-recursively encode a binary byte string into lowercase hexadecimal. */
  // local
  function bytesToHexLoop(raw: string, pos: bigint, n: bigint, acc: readonly string[]): string {
    if ((pos >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const b = al_at(raw, pos);
      const hi = bytesByte(hexNibble((b >> 4n)));
      const lo = bytesByte(hexNibble((b & 15n)));
      return bytesToHexLoop(raw, al_wrap((pos + 1n)), n, cons(lo, cons(hi, acc)));
    }
  }

  /** Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string. */
  export function reloadSha256Hex(raw: string): string {
    const digest = sha256(raw);
    return bytesToHexLoop(digest, 0n, al_len(digest), null);
  }

  /** Return true when section length v is non-negative and within the 256 MiB XAO cap. */
  // local
  function xaoSecLenOk(v: bigint): boolean {
    return (al_bool((v >= 0n)) && al_bool((v <= 268435456n)));
  }

  /** Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error. */
  // local
  function xaoBtblFieldEnd(bin: string, pos: bigint, n: bigint, clen: bigint, need: bigint): bigint {
    const p1 = al_wrap((pos + 4n));
    if ((p1 > n)) {
      return -1n;
    } else {
      const off = bytesU32At(bin, pos);
      if ((off === 4294967295n)) {
        const p2 = al_wrap((p1 + 4n));
        if ((p2 > n)) {
          return -1n;
        } else {
          const end = al_wrap((p2 + bytesU32At(bin, p1)));
          if ((end <= n)) {
            return end;
          } else {
            return -1n;
          }
        }
      } else if ((al_wrap((off + need)) <= clen)) {
        return p1;
      } else {
        return -1n;
      }
    }
  }

  /** Validate packed XAO7 BTBL framing and .cdata offset bounds without raising. */
  // local
  function xaoValidateBtbl(bin: string, pos: bigint, n: bigint, clen: bigint): boolean {
    if ((pos === n)) {
      return true;
    } else if ((al_wrap((pos + 8n)) > n)) {
      return null;
    } else {
      const clo = bytesU32At(bin, pos);
      const name = bytesU32At(bin, al_wrap((pos + 4n)));
      if (((!(clo === 4294967295n)) && (!(name === 4294967295n)))) {
        return (
          (al_wrap((clo + 16n)) <= clen)
            ? ((name < clen) ? xaoValidateBtbl(bin, al_wrap((pos + 8n)), n, clen) : null)
            : null
        );
      } else {
        const p1 = xaoBtblFieldEnd(bin, pos, n, clen, 16n);
        if ((p1 < 0n)) {
          return null;
        } else {
          const p2 = xaoBtblFieldEnd(bin, p1, n, clen, 1n);
          return ((p2 >= 0n) ? xaoValidateBtbl(bin, p2, n, clen) : null);
        }
      }
    }
  }

  /** Check that a CAP_CHECKED capability bitmask uses only defined capability bits. */
  // local
  function xaoCchkMaskOk(v: bigint): boolean {
    return (
      al_bool((v >= 0n)) &&
      (
        al_bool((v <= 131071n)) &&
        (
          al_bool(((v & 66559n) === v)) &&
          (al_bool(((v & 65536n) === 0n)) || al_bool(((v & 1023n) > 0n)))
        )
      )
    );
  }

  /** Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks. */
  // local
  function xaoValidateCchk(bin: string, pos: bigint, end: bigint): boolean {
    if ((pos >= end)) {
      return al_bool((pos === end));
    } else if ((al_wrap((pos + 4n)) > end)) {
      return null;
    } else {
      const slen = bytesU32At(bin, pos);
      if (((slen > 268435456n) || (slen > al_wrap((end - al_wrap((pos + 4n))))))) {
        return null;
      } else {
        const vpos = al_wrap((al_wrap((pos + 4n)) + slen));
        const npos = al_wrap((vpos + 8n));
        if ((npos > end)) {
          return null;
        } else {
          return (
            (bytesU32At(bin, al_wrap((vpos + 4n))) === 0n)
              ? (al_truthy(xaoCchkMaskOk(bytesU32At(bin, vpos))) ? xaoValidateCchk(bin, npos, end) : null)
              : null
          );
        }
      }
    }
  }

  /** Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap. */
  // local
  function xao7SumSections(raw: string, idx: bigint, acc: bigint): bigint {
    if ((idx >= 20n)) {
      return acc;
    } else {
      const v = bytesU32At(raw, al_wrap((8n + al_wrap((idx * 4n)))));
      if ((!al_truthy(xaoSecLenOk(v)))) {
        return -1n;
      } else {
        return xao7SumSections(raw, al_wrap((idx + 1n)), al_wrap((acc + v)));
      }
    }
  }

  /**
   * Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
   * [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
   */
  // local
  function xao7DefsOk(bin: string, pos: bigint, end: bigint, secLen: bigint, data: boolean): boolean {
    if ((pos === end)) {
      return true;
    } else if ((al_wrap((pos + 8n)) > end)) {
      return null;
    } else {
      const off = bytesU32At(bin, pos);
      const slen = bytesU32At(bin, al_wrap((pos + 4n)));
      return (
        (off <= secLen)
          ? (
            (off < 536870912n)
              ? (
                (!(al_truthy(data) && (secLen === 0n)))
                  ? (
                    (slen <= al_wrap((end - al_wrap((pos + 8n)))))
                      ? xao7DefsOk(bin, al_wrap((al_wrap((pos + 8n)) + slen)), end, secLen, data)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    }
  }

  /** Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1. */
  // local
  function xao7SymsCount(bin: string, pos: bigint, end: bigint, n: bigint): bigint {
    if ((pos === end)) {
      return n;
    } else if ((al_wrap((pos + 4n)) > end)) {
      return -1n;
    } else {
      const slen = bytesU32At(bin, pos);
      if ((slen > al_wrap((end - al_wrap((pos + 4n)))))) {
        return -1n;
      } else {
        return xao7SymsCount(bin, al_wrap((al_wrap((pos + 4n)) + slen)), end, al_wrap((n + 1n)));
      }
    }
  }

  /**
   * A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
   * offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
   */
  // local
  function xao7TargetOk(target: bigint, nsyms: bigint, lens: bigint[]): boolean {
    if (((target & 2147483648n) === 0n)) {
      return al_bool((target < nsyms));
    } else {
      return al_bool(((target & 536870911n) <= al_at(lens, ((target >> 29n) & 3n))));
    }
  }

  /**
   * Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
   * 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
   */
  // local
  function xao7RelsOk(bin: string, pos: bigint, end: bigint, secLen: bigint, mode: bigint, nsyms: bigint, lens: bigint[]): boolean {
    if ((pos >= end)) {
      return al_bool((pos === end));
    } else {
      const site = bytesU32At(bin, pos);
      const a64 = al_bool((mode === 2n));
      const kind = (al_truthy(a64) ? (site >> 29n) : 0n);
      const off = (al_truthy(a64) ? (site & 536870911n) : site);
      const need = (((mode === 0n) || (kind === 3n)) ? 8n : 4n);
      return (
        (kind <= 3n)
          ? (
            ((!al_truthy(a64)) || (kind === 3n) || ((off & 3n) === 0n))
              ? (
                (al_wrap((off + need)) <= secLen)
                  ? (
                    al_truthy(xao7TargetOk(bytesU32At(bin, al_wrap((pos + 4n))), nsyms, lens))
                      ? xao7RelsOk(bin, al_wrap((pos + 8n)), end, secLen, mode, nsyms, lens)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    }
  }

  /**
   * Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
   * (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
   */
  // local
  function xao7ExportsOk(bin: string, pos: bigint, end: bigint, clen: bigint): boolean {
    if ((pos === end)) {
      return true;
    } else if ((al_wrap((pos + 4n)) > end)) {
      return null;
    } else {
      const slen = bytesU32At(bin, pos);
      if ((slen > al_wrap((end - al_wrap((pos + 4n)))))) {
        return null;
      } else {
        const p1 = xaoBtblFieldEnd(bin, al_wrap((al_wrap((pos + 4n)) + slen)), end, clen, 16n);
        const p2 = ((p1 < 0n) ? -1n : xaoBtblFieldEnd(bin, p1, end, clen, 8n));
        return (
          (p2 >= 0n)
            ? ((al_wrap((p2 + 4n)) <= end) ? xao7ExportsOk(bin, al_wrap((p2 + 4n)), end, clen) : null)
            : null
        );
      }
    }
  }

  /** Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end). */
  // local
  function xao7U64mapOk(bin: string, pos: bigint, end: bigint): boolean {
    if ((pos === end)) {
      return true;
    } else if ((al_wrap((pos + 12n)) > end)) {
      return null;
    } else {
      const slen = bytesU32At(bin, pos);
      return (
        (slen <= al_wrap((end - al_wrap((pos + 12n)))))
          ? xao7U64mapOk(bin, al_wrap((al_wrap((pos + 12n)) + slen)), end)
          : null
      );
    }
  }

  /**
   * Validate the internal framing the linker parses after decoding: definition tables, relocation
   * tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
   */
  // local
  function xao7TablesOk(raw: string, pos: bigint[], lens: bigint[], isA64: boolean): boolean {
    const nsyms = xao7SymsCount(raw, al_at(pos, 12n), al_at(pos, 13n), 0n);
    return (
      al_truthy(xao7DefsOk(raw, al_at(pos, 6n), al_at(pos, 7n), al_at(lens, 0n), null))
        ? (
          al_truthy(xao7DefsOk(raw, al_at(pos, 7n), al_at(pos, 8n), al_at(lens, 1n), true))
            ? (
              al_truthy(xao7DefsOk(raw, al_at(pos, 8n), al_at(pos, 9n), al_at(lens, 2n), true))
                ? (
                  al_truthy(xao7DefsOk(raw, al_at(pos, 9n), al_at(pos, 10n), al_at(lens, 3n), true))
                    ? (
                      al_truthy(xao7DefsOk(raw, al_at(pos, 14n), al_at(pos, 15n), al_at(lens, 3n), true))
                        ? (
                          (nsyms >= 0n)
                            ? (
                              al_truthy(xao7RelsOk(raw, al_at(pos, 10n), al_at(pos, 11n), al_at(lens, 0n), (al_truthy(isA64) ? 2n : 1n), nsyms, lens))
                                ? (
                                  al_truthy(xao7RelsOk(raw, al_at(pos, 11n), al_at(pos, 12n), al_at(lens, 3n), 0n, nsyms, lens))
                                    ? (
                                      al_truthy(xao7ExportsOk(raw, al_at(pos, 13n), al_at(pos, 14n), al_at(lens, 3n)))
                                        ? (
                                          al_truthy(xao7U64mapOk(raw, al_at(pos, 15n), al_at(pos, 16n)))
                                            ? (
                                              al_truthy(xao7U64mapOk(raw, al_at(pos, 16n), al_at(pos, 17n)))
                                                ? xao7U64mapOk(raw, al_at(pos, 17n), al_at(pos, 18n))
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

  /** Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths. */
  // local
  function xao7Positions(raw: string, idx: bigint, p: bigint, acc: readonly bigint[]): bigint[] {
    if ((idx > 20n)) {
      return [...reverse(acc)];
    } else {
      return xao7Positions(raw, al_wrap((idx + 1n)), ((idx < 20n) ? al_wrap((p + bytesU32At(raw, al_wrap((8n + al_wrap((idx * 4n))))))) : p), cons(p, acc));
    }
  }

  /** Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules. */
  // local
  function validateXao7Bytes(raw: string, actualSha: string, expectedArch: string | null): res.Result<XaoInfo, string> {
    const n = al_len(raw);
    if ((n < 92n)) {
      return res.err("xao7: truncated header (< 92 bytes)");
    } else {
      const flags = bytesU32At(raw, 4n);
      const isA64 = al_bool((!((flags & 16n) === 0n)));
      const arch = (al_truthy(isA64) ? sym("aarch64") : sym("x86-64"));
      const secSum = xao7SumSections(raw, 0n, 0n);
      if ((!((flags & -32n) === 0n))) {
        return res.err("xao7: reserved header flag bits set");
      } else if ((secSum < 0n)) {
        return res.err("xao7: section length exceeds 256 MiB cap");
      } else if ((!(al_wrap((92n + secSum)) === n))) {
        return res.err("xao7: payload length mismatch or truncated");
      } else {
        const lId = bytesU32At(raw, 8n);
        const lIn = bytesU32At(raw, 12n);
        const lTb = bytesU32At(raw, 16n);
        const lGb = bytesU32At(raw, 20n);
        const lMb = bytesU32At(raw, 24n);
        const lCb = bytesU32At(raw, 28n);
        const lTr = bytesU32At(raw, 48n);
        const lCr = bytesU32At(raw, 52n);
        const uteRaw = bytesU32At(raw, 88n);
        const hasUte = al_bool((!(uteRaw === 4294967295n)));
        const pos = xao7Positions(raw, 0n, 92n, null);
        const pCc = al_at(pos, 18n);
        const pBt = al_at(pos, 19n);
        if ((lId === 0n)) {
          return res.err("xao7: empty obj_id");
        } else if ((!(al_eq(al_bool(((flags & 2n) === 0n)), al_bool((lIn === 0n)))))) {
          return res.err("xao7: init flag does not match init_sym length");
        } else if ((al_truthy(isA64) && (!((lTb & 3n) === 0n)))) {
          return res.err("xao7: AArch64 .text length is not 4-byte aligned");
        } else if (((!((lTr & 7n) === 0n)) || (!((lCr & 7n) === 0n)))) {
          return res.err("xao7: relocation table length not a multiple of 8");
        } else if ((al_truthy(hasUte) &&
          ((uteRaw < 0n) || (uteRaw > lTb) || (al_truthy(isA64) && (!((uteRaw & 3n) === 0n)))))) {
          return res.err("xao7: invalid user_text_end");
        } else if ((!(al_truthy(xaoValidateCchk(raw, pCc, pBt))))) {
          return res.err("xao7: malformed cchk capability section");
        } else if ((!(al_truthy(xaoValidateBtbl(raw, pBt, n, lCb))))) {
          return res.err("xao7: malformed btbl section");
        } else if ((!(al_truthy(xao7TablesOk(raw, pos, [...[lTb, lGb, lMb, lCb]], isA64))))) {
          return res.err("xao7: malformed definition, relocation, symbol, export or table section");
        } else if (((!(expectedArch === null)) && (!(al_eq(arch, expectedArch))))) {
          return res.err(("xao7: arch mismatch (got " + al_str(arch) + ", expected " + al_str(expectedArch) + ")"));
        } else {
          return res.ok(
            makeXaoinfo(
              sym("xao7"),
              al_sub(raw, 92n, al_wrap((92n + lId))),
              arch,
              flags,
              lTb,
              lGb,
              lCb,
              actualSha,
              n
            )
          );
        }
      }
    }
  }

  /** Return true when every character in s[pos..end) is an ASCII hexadecimal digit. */
  // local
  function hexCharsOk(s: string, pos: bigint, end: bigint): boolean {
    if ((pos >= end)) {
      return true;
    } else {
      const c = al_at(s, pos);
      if ((((c >= 48n) && (c <= 57n)) || ((c >= 97n) && (c <= 102n)) || ((c >= 65n) && (c <= 70n)))) {
        return hexCharsOk(s, al_wrap((pos + 1n)), end);
      } else {
        return null;
      }
    }
  }

  /** Parse a decimal bounded by cap, checking each digit before multiplying. */
  // local
  function parseNonnegDec(s: string, pos: bigint, acc: bigint, cap: bigint): bigint {
    if ((pos === al_len(s))) {
      return acc;
    } else {
      const d = al_wrap((al_at(s, pos) - 48n));
      if (((d < 0n) || (d > 9n) || (d > cap) || (acc > al_div(al_wrap((cap - d)), 10n)))) {
        return -1n;
      } else {
        return parseNonnegDec(s, al_wrap((pos + 1n)), al_wrap((al_wrap((acc * 10n)) + d)), cap);
      }
    }
  }

  /** Match the linker's horizontal whitespace when tokenizing directives. */
  // local
  function xaoSpace(c: bigint): boolean {
    return (al_bool((c === 32n)) || (al_bool((c === 9n)) || al_bool((c === 13n))));
  }

  /** Walk to the next whitespace/non-whitespace transition within a line. */
  // local
  function xaoTokenEnd(s: string, i: bigint, end: bigint, space: boolean): bigint {
    if (((i >= end) || (!(al_eq(xaoSpace(al_at(s, i)), space))))) {
      return i;
    } else {
      return xaoTokenEnd(s, al_wrap((i + 1n)), end, space);
    }
  }

  /** Read up to the largest legal directive arity, using an extra token to detect overflow. */
  // local
  function xaoTokens(s: string, i: bigint, end: bigint, left: bigint, rev: readonly string[]): readonly string[] {
    const start = xaoTokenEnd(s, i, end, true);
    if (((start === end) || (left === 0n))) {
      return reverse(rev);
    } else {
      const stop = xaoTokenEnd(s, start, end, null);
      return xaoTokens(s, stop, end, al_wrap((left - 1n)), cons(al_sub(s, start, stop), rev));
    }
  }

  /** Keep section lengths and definition/relocation bounds for final cross-checks. */
  export interface Xao1Bound {
    readonly section: string;
    readonly offset: bigint;
    readonly width: bigint;
    readonly arch: string | null;
    readonly reference: string | null;
  }

  /** Accept the same name escapes as the linker without allocating a decoded name. */
  // local
  function xao1NameOk(s: string, pos: bigint): boolean {
    if ((pos === al_len(s))) {
      return true;
    } else if ((!(al_at(s, pos) === 92n))) {
      return xao1NameOk(s, al_wrap((pos + 1n)));
    } else if (al_equal(s, "\\e")) {
      return true;
    } else if ((al_wrap((pos + 1n)) >= al_len(s))) {
      return null;
    } else {
      const c = al_at(s, al_wrap((pos + 1n)));
      return (
        ((c === 92n) || (c === 115n) || (c === 116n) || (c === 110n) || (c === 114n))
          ? xao1NameOk(s, al_wrap((pos + 2n)))
          : null
      );
    }
  }

  /** Classify section offsets so definitions and relocations are checked after scanning. */
  // local
  function xao1Bound(tag: string, a: string, b: string): Xao1Bound | null {
    if ((al_equal(tag, "TEXT_DEF") ||
      al_equal(tag, "GDATA_DEF") ||
      al_equal(tag, "CDATA_DEF") ||
      al_equal(tag, "MDATA_DEF"))) {
      if (al_truthy(xao1NameOk(a, 0n))) {
        return makeXao1bound(
          (al_sub(tag, 0n, al_wrap((al_len(tag) - 3n))) + "HEX"),
          parseNonnegDec(b, 0n, 0n, 268435456n),
          0n,
          null,
          null
        );
      } else {
        return null;
      }
    } else if (al_equal(tag, "CDATA_REL64")) {
      if (al_truthy(xao1NameOk(b, 0n))) {
        return makeXao1bound("CDATA_HEX", parseNonnegDec(a, 0n, 0n, 268435456n), 8n, null, null);
      } else {
        return null;
      }
    } else if (al_equal(tag, "TEXT_REL32")) {
      if (al_truthy(xao1NameOk(b, 0n))) {
        return makeXao1bound("TEXT_HEX", parseNonnegDec(a, 0n, 0n, 268435456n), 4n, sym("x86-64"), null);
      } else {
        return null;
      }
    } else if ((al_equal(tag, "TEXT_REL_A64_CALL26") ||
      al_equal(tag, "TEXT_REL_A64_JUMP26") ||
      al_equal(tag, "TEXT_REL_A64_ADR21") ||
      al_equal(tag, "TEXT_REL_A64_ABS64"))) {
      const off = parseNonnegDec(a, 0n, 0n, 268435456n);
      const abs64 = al_equal(tag, "TEXT_REL_A64_ABS64");
      if ((al_truthy(xao1NameOk(b, 0n)) && (al_truthy(abs64) || ((off & 3n) === 0n)))) {
        return makeXao1bound("TEXT_HEX", off, (al_truthy(abs64) ? 8n : 4n), sym("aarch64"), null);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }

  /** Reject unknown directives, bad arities, and invalid numeric metadata arguments. */
  // local
  function xao1MetadataOk(tag: string, n: bigint, a: string, b: string, args: readonly string[]): boolean {
    if (al_equal(tag, "INIT")) {
      return al_bool((n <= 1n));
    } else if (al_equal(tag, "BTBL")) {
      return ((n === 2n) ? (al_truthy(xao1NameOk(a, 0n)) ? xao1NameOk(b, 0n) : null) : null);
    } else if (al_equal(tag, "EXPORT")) {
      return (
        (n === 4n)
          ? (
            al_truthy(xao1NameOk(a, 0n))
              ? (
                al_truthy(xao1NameOk(b, 0n))
                  ? (
                    al_truthy(xao1NameOk(nth(2n, args), 0n))
                      ? al_bool((parseNonnegDec(nth(3n, args), 0n, 0n, 1000000000000000n) >= 0n))
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_equal(tag, "EFF_ESCAPE") || al_equal(tag, "PURE_IND_CALL"))) {
      return (al_bool((n === 1n)) && (al_equal(a, "0") || al_equal(a, "1")));
    } else if ((al_equal(tag, "UNIQ_EXPORT") ||
      al_equal(tag, "UNIQ_CHECKED") ||
      al_equal(tag, "CAP_EXPORT") ||
      al_equal(tag, "CAP_CHECKED"))) {
      return (
        (n === 2n)
          ? (
            al_truthy(xao1NameOk(a, 0n))
              ? (() => {
                const v = parseNonnegDec(b, 0n, 0n, 1152921504606846975n);
                return ((v >= 0n) ? ((!(al_equal(tag, "CAP_CHECKED"))) ? true : xaoCchkMaskOk(v)) : null);
              })()
              : null
          )
          : null
      );
    } else {
      return null;
    }
  }

  /** Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally. */
  // local
  function xao1RefOffset(name: string, sizes: ReadonlyMap<string, bigint>): bigint {
    if (al_truthy(stringEqAt(name, 0n, "@cdata+"))) {
      if ((al_len(name) === 7n)) {
        return -1n;
      } else {
        return parseNonnegDec(name, 7n, 0n, 268435456n);
      }
    } else {
      return al_map_get_or(sizes, ("CDATA_DEF:" + name), -2n);
    }
  }

  /**
   * Key of a directive or definition name that may appear only once, since the linker silently keeps
   * the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
   */
  // local
  function xao1OnceKey(tag: string, a: string): string | null {
    if ((al_equal(tag, "INIT") || al_equal(tag, "EFF_ESCAPE") || al_equal(tag, "PURE_IND_CALL"))) {
      return tag;
    } else if ((al_equal(tag, "TEXT_DEF") ||
      al_equal(tag, "GDATA_DEF") ||
      al_equal(tag, "CDATA_DEF") ||
      al_equal(tag, "MDATA_DEF"))) {
      return ("DEF:" + a);
    } else if ((al_equal(tag, "UNIQ_EXPORT") ||
      al_equal(tag, "UNIQ_CHECKED") ||
      al_equal(tag, "CAP_EXPORT") ||
      al_equal(tag, "CAP_CHECKED"))) {
      return (tag + ":" + stringDowncase(a));
    } else {
      return null;
    }
  }

  /** Record a once-only key in the scan table. */
  // local
  function xao1Mark(sizes: ReadonlyMap<string, bigint>, key: string | null): ReadonlyMap<string, bigint> {
    if ((key === null)) {
      return sizes;
    } else {
      return mapPut(sizes, key, 1n);
    }
  }

  /** Check deferred section offset bounds and relocation/architecture consistency. */
  // local
  function xao1BoundsOk(bounds: readonly Xao1Bound[], sizes: ReadonlyMap<string, bigint>, arch: string): boolean {
    if ((bounds === null)) {
      return true;
    } else {
      const b = head(bounds);
      const sec = xao1boundSection(b);
      const size = al_map_get_or(sizes, sec, 0n);
      const ref = xao1boundReference(b);
      const off = ((ref === null) ? xao1boundOffset(b) : xao1RefOffset(ref, sizes));
      const kind = xao1boundArch(b);
      return (
        ((off === -2n) ||
          ((off >= 0n) &&
            (al_wrap((off + xao1boundWidth(b))) <= size) &&
            ((size > 0n) || al_equal(sec, "TEXT_HEX"))))
          ? (((kind === null) || al_eq(kind, arch)) ? xao1BoundsOk(tail(bounds), sizes, arch) : null)
          : null
      );
    }
  }

  /** Compare decoded byte counts to declarations, allowing omitted empty data sections. */
  // local
  function xao1SectionOk(sizes: ReadonlyMap<string, bigint>, decl: string, hex: string): boolean {
    return al_bool((al_map_get_or(sizes, decl, al_map_get_or(sizes, hex, 0n)) === al_map_get_or(sizes, hex, 0n)));
  }

  /** Scan XAO1 directives through EOF, rejecting any non-whitespace after END. */
  // local
  function scanXao1Lines(raw: string, pos: bigint, id: string, arch: string | null, sizes: ReadonlyMap<string, bigint>, bounds: readonly Xao1Bound[], done: boolean, sha: string, expected: string | null): res.Result<XaoInfo, string> {
    const n = al_len(raw);
    if ((pos >= n)) {
      const target = ((arch === null) ? sym("x86-64") : arch);
      const text = al_map_get_or(sizes, "TEXT_HEX", -1n);
      const ute = al_map_get_or(sizes, "USER_TEXT_END", 0n);
      if ((!al_truthy(done))) {
        return res.err("xao1: missing END terminator");
      } else if (((text < 0n) ||
        (!sizes.has("TEXT_LEN")) ||
        (!(al_truthy(xao1SectionOk(sizes, "TEXT_LEN", "TEXT_HEX")))) ||
        (!(al_truthy(xao1SectionOk(sizes, "GDATA_LEN", "GDATA_HEX")))) ||
        (!(al_truthy(xao1SectionOk(sizes, "MDATA_LEN", "MDATA_HEX")))) ||
        (!(al_truthy(xao1SectionOk(sizes, "CDATA_LEN", "CDATA_HEX")))))) {
        return res.err("xao1: section length mismatch");
      } else if (((ute > text) ||
        (al_eq(target, sym("aarch64")) && ((!((text & 3n) === 0n)) || (!((ute & 3n) === 0n)))))) {
        return res.err("xao1: invalid text alignment or USER_TEXT_END");
      } else if ((!(al_truthy(xao1BoundsOk(bounds, sizes, target))))) {
        return res.err("xao1: invalid section offset");
      } else if (((!(expected === null)) && (!(al_eq(target, expected))))) {
        return res.err("xao1: arch mismatch");
      } else {
        return res.ok(
          makeXaoinfo(
            sym("xao1"),
            id,
            target,
            0n,
            text,
            al_map_get_or(sizes, "GDATA_HEX", 0n),
            al_map_get_or(sizes, "CDATA_HEX", 0n),
            sha,
            n
          )
        );
      }
    } else {
      const nl = stringFind(raw, "\n", pos);
      const end = ((nl < 0n) ? n : nl);
      const next = ((nl < 0n) ? n : al_wrap((nl + 1n)));
      const tokens = xaoTokens(raw, pos, end, 6n, null);
      if ((tokens === null)) {
        return scanXao1Lines(raw, next, id, arch, sizes, bounds, done, sha, expected);
      } else {
        const tag = head(tokens);
        const args = tail(tokens);
        const argc = al_len(args);
        const a = ((args === null) ? "" : head(args));
        const b = ((argc < 2n) ? "" : nth(1n, args));
        if (al_truthy(done)) {
          return res.err("xao1: trailing tokens after END");
        } else if ((al_equal(tag, "END") && (argc === 0n))) {
          return scanXao1Lines(raw, next, id, arch, sizes, bounds, true, sha, expected);
        } else if (al_equal(tag, "ARCH")) {
          if ((al_truthy(arch) || (!(argc === 1n)))) {
            return res.err("xao1: duplicate or malformed ARCH");
          } else if (al_equal(a, "aarch64")) {
            return scanXao1Lines(raw, next, id, sym("aarch64"), sizes, bounds, null, sha, expected);
          } else if (al_equal(a, "x86_64")) {
            return scanXao1Lines(raw, next, id, sym("x86-64"), sizes, bounds, null, sha, expected);
          } else {
            return res.err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)");
          }
        } else if ((al_equal(tag, "TEXT_LEN") ||
          al_equal(tag, "GDATA_LEN") ||
          al_equal(tag, "CDATA_LEN") ||
          al_equal(tag, "MDATA_LEN") ||
          al_equal(tag, "USER_TEXT_END"))) {
          const v = parseNonnegDec(a, 0n, 0n, 268435456n);
          if ((sizes.has(tag) || (!(argc === 1n)) || (v < 0n))) {
            return res.err(("xao1: duplicate or invalid " + tag));
          } else {
            return scanXao1Lines(raw, next, id, arch, mapPut(sizes, tag, v), bounds, null, sha, expected);
          }
        } else if ((al_equal(tag, "TEXT_HEX") ||
          al_equal(tag, "GDATA_HEX") ||
          al_equal(tag, "CDATA_HEX") ||
          al_equal(tag, "MDATA_HEX"))) {
          const h = al_len(a);
          if ((sizes.has(tag) ||
            (argc > 1n) ||
            (h > 536870912n) ||
            (!((h & 1n) === 0n)) ||
            (!(al_truthy(hexCharsOk(a, 0n, h)))))) {
            return res.err(("xao1: duplicate or invalid " + tag));
          } else {
            return scanXao1Lines(raw, next, id, arch, mapPut(sizes, tag, (h >> 1n)), bounds, null, sha, expected);
          }
        } else {
          const bound = ((argc === 2n) ? xao1Bound(tag, a, b) : null);
          const once = xao1OnceKey(tag, a);
          if (((!(once === null)) && sizes.has(once))) {
            return res.err(("xao1: duplicate " + tag + " " + a));
          } else if (al_truthy(bound)) {
            const table = (al_equal(tag, "CDATA_DEF") ? mapPut(sizes, ("CDATA_DEF:" + a), xao1boundOffset(bound)) : sizes);
            return scanXao1Lines(raw, next, id, arch, xao1Mark(table, once), cons(bound, bounds), null, sha, expected);
          } else if (al_truthy(xao1MetadataOk(tag, argc, a, b, args))) {
            const export_ = al_equal(tag, "EXPORT");
            const checked = (
              (al_truthy(export_) || al_equal(tag, "BTBL"))
                ? cons(
                  makeXao1bound("CDATA_HEX", 0n, 16n, null, (al_truthy(export_) ? b : a)),
                  cons(
                    makeXao1bound(
                      "CDATA_HEX",
                      0n,
                      (al_truthy(export_) ? 8n : 1n),
                      null,
                      (al_truthy(export_) ? nth(2n, args) : b)
                    ),
                    bounds
                  )
                )
                : bounds
            );
            return scanXao1Lines(raw, next, id, arch, xao1Mark(sizes, once), checked, null, sha, expected);
          } else {
            return res.err(("xao1: unknown or malformed directive " + tag));
          }
        }
      }
    }
  }

  /** Validate an XAO1 manifest without decoding or loading executable sections. */
  // local
  function validateXao1Bytes(raw: string, sha: string, expectedArch: string | null): res.Result<XaoInfo, string> {
    const nl = stringFind(raw, "\n", 0n);
    const header = ((nl < 0n) ? null : xaoTokens(raw, 0n, nl, 3n, null));
    const sizes: ReadonlyMap<string, bigint> = new Map();
    if (((al_len(header) === 2n) && al_equal(head(header), "XAO1"))) {
      return scanXao1Lines(raw, al_wrap((nl + 1n)), nth(1n, header), null, sizes, null, null, sha, expectedArch);
    } else {
      return res.err("xao1: malformed header");
    }
  }

  /** Verify an XAO manifest against a required SHA-256 digest and optional target architecture. */
  export function reloadValidateXaoBytes(raw: string, expectedSha256: string | null, expectedArch: string | null): res.Result<XaoInfo, string> {
    if (((expectedSha256 === null) || (al_len(expectedSha256) === 0n))) {
      return res.err("xao: expected sha256 is required");
    } else {
      const actualSha = reloadSha256Hex(raw);
      if ((!(al_equal(actualSha, expectedSha256)))) {
        return res.err("xao: sha256 mismatch");
      } else if (al_truthy(stringEqAt(raw, 0n, "XAO7"))) {
        return validateXao7Bytes(raw, actualSha, expectedArch);
      } else if (al_truthy(stringEqAt(raw, 0n, "XAO1"))) {
        return validateXao1Bytes(raw, actualSha, expectedArch);
      } else {
        return res.err("xao: unrecognized magic (expected XAO7 or XAO1)");
      }
    }
  }

  /**
   * Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
   * the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
   */
  /** @caps (!fs-ro !try) */
  export function reloadValidateXaoFile(path: string, expectedSha256: string | null, expectedArch: string | null): res.Result<XaoInfo, string> {
    if (((expectedSha256 === null) || (al_len(expectedSha256) === 0n))) {
      return res.err("xao: expected sha256 is required");
    } else {
      const r = xaTry(
        ((): string | null => {
          const st = sysStat(path);
          if (((!(st === null)) &&
            ((nth(2n, st) & 61440n) === 32768n) &&
            (head(st) > 0n) &&
            (head(st) <= 67108864n))) {
            return readFile(path);
          } else {
            return null;
          }
        })
      );
      if ((vecp(r) &&
        al_eq(al_at(r, 0n), sym("ok")) &&
        stringp(al_at(r, 1n)) &&
        (al_len(al_at(r, 1n)) <= 67108864n))) {
        return reloadValidateXaoBytes(al_at(r, 1n), expectedSha256, expectedArch);
      } else {
        return res.err(("xao: expected a readable regular file of 1 to 67108864 bytes: " + path));
      }
    }
  }

  /** Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes. */
  export function reloadBuildXao7Bytes(objId: string, arch: string, textBytes: string, gdataBytes: string, cdataBytes: string): string {
    const flags = (al_eq(arch, sym("aarch64")) ? 16n : 0n);
    return bytesConcat(
      [
        "XAO7",
        bytesU32(flags),
        bytesU32(al_len(objId)),
        bytesU32(0n),
        bytesU32(al_len(textBytes)),
        bytesU32(al_len(gdataBytes)),
        bytesU32(0n),
        bytesU32(al_len(cdataBytes)),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(0n),
        bytesU32(4294967295n),
        objId,
        textBytes,
        gdataBytes,
        cdataBytes
      ]
    );
  }

  /**
   * Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
   * The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
   * invokes them through statically checked calls instead of dynamic dispatch.
   */
  export interface VersionSpecE<S, Q, R, K, X> {
    readonly version: string;
    readonly handleCall: ((a0: S, a1: Q) => [S, R]);
    readonly handleCast: ((a0: S, a1: K) => S);
    readonly codeChange: ((a0: string, a1: S, a2: X) => res.Result<S, string>);
    readonly rollbackFn: ((a0: string, a1: string, a2: S) => S) | null;
    readonly healthCheck: ((a0: S) => res.Result<boolean, string>) | null;
    readonly metadata: ReadonlyMap<string, string>;
    readonly xaoInfo: XaoInfo | null;
  }

  /**
   * Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
   * only this instantiation pays for dynamic invocation.
   */
  export type VersionSpec<S, Q, R, K, X> = VersionSpecE<S, Q, R, K, X>;

  /** Stable accessor name for the version symbol at any effect instantiation. */
  /** @caps !e */
  export function versionspecVersion<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>): string {
    return versionspeceVersion(spec);
  }

  /** Stable accessor name for the release metadata at any effect instantiation. */
  /** @caps !e */
  export function versionspecMetadata<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>): ReadonlyMap<string, string> {
    return versionspeceMetadata(spec);
  }

  /** Stable accessor name for the attached artifact record at any effect instantiation. */
  /** @caps !e */
  export function versionspecXaoInfo<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>): XaoInfo | null {
    return versionspeceXaoInfo(spec);
  }

  /** Convenience constructor for a VersionSpecE without an attached XAO artifact. */
  /** @caps !e */
  export function makeVersionSpec<S, Q, R, K, X>(version: string, handleCall: ((a0: S, a1: Q) => [S, R]), handleCast: ((a0: S, a1: K) => S), codeChange: ((a0: string, a1: S, a2: X) => res.Result<S, string>), rollbackFn: ((a0: string, a1: string, a2: S) => S) | null, healthCheck: ((a0: S) => res.Result<boolean, string>) | null, metadata: ReadonlyMap<string, string>): VersionSpecE<S, Q, R, K, X> {
    return makeVersionspece(
      version,
      handleCall,
      handleCast,
      codeChange,
      rollbackFn,
      healthCheck,
      metadata,
      null
    );
  }

  /** Structured audit record capturing every registry and lifecycle reload transition. */
  export interface ReloadAuditEntry {
    readonly seq: bigint;
    readonly timestampNs: bigint;
    readonly action: string;
    readonly fromVsn: string | null;
    readonly toVsn: string;
    readonly outcome: string;
    readonly detail: string;
  }

  /** Point-in-time status snapshot returned by reload-status. */
  export interface ReloadStatus {
    readonly version: string;
    readonly suspended: boolean;
    readonly queuedCount: bigint;
    readonly upgradeCount: bigint;
    readonly downgradeCount: bigint;
    readonly rollbackCount: bigint;
    readonly canaryActive: boolean;
    readonly lastError: string;
    readonly shadowDivergences: bigint;
  }

  /** Per-worker result in input order, including unconfirmed status/restore/resume. */
  export interface FleetWorkerOutcome {
    readonly version: string | null;
    readonly upgrade: string;
    readonly rollback: string;
    readonly resume: string;
    readonly error: string;
  }

  /** Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout. */
  export interface FleetUpgradeReport {
    readonly strategy: string;
    readonly targetVsn: string;
    readonly upgradedCount: bigint;
    readonly rolledBackCount: bigint;
    readonly committed: boolean;
    readonly completed: boolean;
    readonly error: string;
    readonly workers: readonly FleetWorkerOutcome[];
  }

  /** Format a caught xa-try error vector into a human-readable error string. */
  // local
  function tryErrStr<A>(r: A): string {
    if ((vecp(r) && (al_len(r) >= 2n))) {
      const payload = al_vec_ref(r, 1n);
      if (stringp(payload)) {
        return payload;
      } else {
        return formatSexp(payload);
      }
    } else {
      return "unknown exception";
    }
  }

  /** Correlated replies use a one-shot inbox for each public operation. */
  export type ReloadSrvReply<R> = { tag: "SrvCallReply"; ref: bigint; val: R } | { tag: "SrvCallFailed"; ref: bigint; reason: string } | { tag: "SrvUpgradeReply"; ref: bigint; res: res.Result<string, string> } | { tag: "SrvBoolReply"; ref: bigint; ok: boolean } | { tag: "SrvStatusReply"; ref: bigint; status: ReloadStatus } | { tag: "SrvRestored"; ref: bigint; outcome: string } | { tag: "SrvStopped"; ref: bigint } | { tag: "SrvRpcDone"; proxy: Pid<string>; reply: ReloadSrvReply<R> | null };
  export function SrvCallReply<R>(ref: bigint, val: R): ReloadSrvReply<R> { return { tag: "SrvCallReply", ref, val }; }
  export function SrvCallFailed<R>(ref: bigint, reason: string): ReloadSrvReply<R> { return { tag: "SrvCallFailed", ref, reason }; }
  export function SrvUpgradeReply<R>(ref: bigint, res: res.Result<string, string>): ReloadSrvReply<R> { return { tag: "SrvUpgradeReply", ref, res }; }
  export function SrvBoolReply<R>(ref: bigint, ok: boolean): ReloadSrvReply<R> { return { tag: "SrvBoolReply", ref, ok }; }
  export function SrvStatusReply<R>(ref: bigint, status: ReloadStatus): ReloadSrvReply<R> { return { tag: "SrvStatusReply", ref, status }; }
  export function SrvRestored<R>(ref: bigint, outcome: string): ReloadSrvReply<R> { return { tag: "SrvRestored", ref, outcome }; }
  export function SrvStopped<R>(ref: bigint): ReloadSrvReply<R> { return { tag: "SrvStopped", ref }; }
  export function SrvRpcDone<R>(proxy: Pid<string>, reply: ReloadSrvReply<R> | null): ReloadSrvReply<R> { return { tag: "SrvRpcDone", proxy, reply }; }

  /**
   * A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
   * only by the server itself, when an operation could not be forwarded and no user code ran.
   */
  export type WorkValue<S, R> = { tag: "WorkCall"; state: S; reply: R } | { tag: "WorkState"; state: S } | { tag: "WorkHealth" } | { tag: "WorkRefused"; reason: string };
  export function WorkCall<S, R>(state: S, reply: R): WorkValue<S, R> { return { tag: "WorkCall", state, reply }; }
  export function WorkState<S, R>(state: S): WorkValue<S, R> { return { tag: "WorkState", state }; }
  export function WorkHealth<S, R>(): WorkValue<S, R> { return { tag: "WorkHealth" }; }
  export function WorkRefused<S, R>(reason: string): WorkValue<S, R> { return { tag: "WorkRefused", reason }; }

  /** Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late. */
  export type ReloadSrvMsg<S, Q, R, K, X> = { tag: "SrvCall"; ref: bigint; from: Pid<ReloadSrvReply<R>>; req: Q } | { tag: "SrvCast"; msg: K } | { tag: "SrvUpgrade"; ref: bigint; from: Pid<ReloadSrvReply<R>>; targetVsn: string; extra: X; deadline: bigint; canaryMs: bigint; owner: Pid<string> | null; downgrade: boolean } | { tag: "SrvSuspend"; ref: bigint; from: Pid<ReloadSrvReply<R>>; deadline: bigint; lease: bigint; owner: Pid<string> | null; hold: boolean } | { tag: "SrvResume"; ref: bigint; from: Pid<ReloadSrvReply<R>>; owner: Pid<string> | null; commit: boolean } | { tag: "SrvRestoreSnapshot"; ref: bigint; from: Pid<ReloadSrvReply<R>>; owner: Pid<string> } | { tag: "SrvGetStatus"; ref: bigint; from: Pid<ReloadSrvReply<R>> } | { tag: "SrvGetFleetStatus"; ref: bigint; from: Pid<ReloadSrvReply<R>>; owner: Pid<string> } | { tag: "SrvStop"; ref: bigint; from: Pid<ReloadSrvReply<R>> } | { tag: "SrvDrain" } | { tag: "SrvWorkStarted"; ref: bigint; worker: Pid<string> } | { tag: "SrvWorkDone"; ref: bigint; outcome: res.Result<WorkValue<S, R>, string> };
  export function SrvCall<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, req: Q): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvCall", ref, from, req }; }
  export function SrvCast<S, Q, R, K, X>(msg: K): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvCast", msg }; }
  export function SrvUpgrade<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, targetVsn: string, extra: X, deadline: bigint, canaryMs: bigint, owner: Pid<string> | null, downgrade: boolean): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvUpgrade", ref, from, targetVsn, extra, deadline, canaryMs, owner, downgrade }; }
  export function SrvSuspend<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, deadline: bigint, lease: bigint, owner: Pid<string> | null, hold: boolean): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvSuspend", ref, from, deadline, lease, owner, hold }; }
  export function SrvResume<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, owner: Pid<string> | null, commit: boolean): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvResume", ref, from, owner, commit }; }
  export function SrvRestoreSnapshot<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, owner: Pid<string>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvRestoreSnapshot", ref, from, owner }; }
  export function SrvGetStatus<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvGetStatus", ref, from }; }
  export function SrvGetFleetStatus<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>, owner: Pid<string>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvGetFleetStatus", ref, from, owner }; }
  export function SrvStop<S, Q, R, K, X>(ref: bigint, from: Pid<ReloadSrvReply<R>>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvStop", ref, from }; }
  export function SrvDrain<S, Q, R, K, X>(): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvDrain" }; }
  export function SrvWorkStarted<S, Q, R, K, X>(ref: bigint, worker: Pid<string>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvWorkStarted", ref, worker }; }
  export function SrvWorkDone<S, Q, R, K, X>(ref: bigint, outcome: res.Result<WorkValue<S, R>, string>): ReloadSrvMsg<S, Q, R, K, X> { return { tag: "SrvWorkDone", ref, outcome }; }

  /** Typed address for servers carrying the same behavior schema. */
  export type ReloadSrvPid<S, Q, R, K, X> = Pid<ReloadSrvMsg<S, Q, R, K, X>>;

  /** Serializable behavior invocation, executed only inside an isolated worker. */
  export type WorkOp<S, Q, K, X> = { tag: "DoCall"; state: S; req: Q } | { tag: "DoCast"; state: S; msg: K } | { tag: "DoChange"; oldVsn: string; state: S; extra: X } | { tag: "DoHealth"; state: S } | { tag: "DoRollback"; failedVsn: string; oldVsn: string; liveState: S };
  export function DoCall<S, Q, K, X>(state: S, req: Q): WorkOp<S, Q, K, X> { return { tag: "DoCall", state, req }; }
  export function DoCast<S, Q, K, X>(state: S, msg: K): WorkOp<S, Q, K, X> { return { tag: "DoCast", state, msg }; }
  export function DoChange<S, Q, K, X>(oldVsn: string, state: S, extra: X): WorkOp<S, Q, K, X> { return { tag: "DoChange", oldVsn, state, extra }; }
  export function DoHealth<S, Q, K, X>(state: S): WorkOp<S, Q, K, X> { return { tag: "DoHealth", state }; }
  export function DoRollback<S, Q, K, X>(failedVsn: string, oldVsn: string, liveState: S): WorkOp<S, Q, K, X> { return { tag: "DoRollback", failedVsn, oldVsn, liveState }; }

  /** A module actor owns the closures but never executes application code itself. */
  export type ModActorMsg<S, Q, R, K, X> = { tag: "ModWork"; ref: bigint; replyTo: ReloadSrvPid<S, Q, R, K, X>; deadline: bigint; op: WorkOp<S, Q, K, X> } | { tag: "ModStop" };
  export function ModWork<S, Q, R, K, X>(ref: bigint, replyTo: ReloadSrvPid<S, Q, R, K, X>, deadline: bigint, op: WorkOp<S, Q, K, X>): ModActorMsg<S, Q, R, K, X> { return { tag: "ModWork", ref, replyTo, deadline, op }; }
  export function ModStop<S, Q, R, K, X>(): ModActorMsg<S, Q, R, K, X> { return { tag: "ModStop" }; }

  /** Typed address for the dispatch-only module actor. */
  export type ModActorPid<S, Q, R, K, X> = Pid<ModActorMsg<S, Q, R, K, X>>;

  /** Serializable registry entry referencing a stable behavior module actor. */
  export interface RegModEntry<S, Q, R, K, X> {
    readonly version: string;
    readonly modPid: ModActorPid<S, Q, R, K, X>;
    readonly metadata: ReadonlyMap<string, string>;
    readonly xaoInfo: XaoInfo | null;
  }

  /** Round up the remaining budget so a positive sub-millisecond budget is not lost. */
  // local
  /** @caps !io */
  function remainingMs(deadline: bigint): bigint {
    const left = al_wrap((deadline - acrMonotonicNs()));
    if ((left <= 0n)) {
      return 0n;
    } else {
      return al_wrap((1n + al_div(al_wrap((left - 1n)), 1000000n)));
    }
  }

  /** Clamp public budgets before converting to nanoseconds to avoid integer wraparound. */
  // local
  function boundedMs(ms: bigint, fallback: bigint): bigint {
    if ((ms < 0n)) {
      return fallback;
    } else if ((ms > 86400000n)) {
      return 86400000n;
    } else {
      return ms;
    }
  }

  /** Convert a bounded millisecond budget into an absolute monotonic deadline. */
  // local
  /** @caps !io */
  function deadlineIn(ms: bigint): bigint {
    return al_wrap((acrMonotonicNs() + al_wrap((ms * 1000000n))));
  }

  /** Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub. */
  // local
  /** @caps !io */
  function __acr_rt_monotonic_ns(unused: bigint): bigint {
    return al_wrap((sysTimeNs() + unused));
  }

  /** Use the same monotonic clock as ACR timers, not the audit timestamp clock. */
  // local
  /** @caps !io */
  function acrMonotonicNs(): bigint {
    return __acr_rt_monotonic_ns(0n);
  }

  /**
   * Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
   * publishes exactly what the behavior callbacks may do, so every call here is statically checked
   * and the module composes with programs holding escaping effectful closures.
   */
  // local
  /** @caps !e */
  function runWork<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>): res.Result<WorkValue<S, R>, string> {
    const __xar_m = op;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DoCall")) {
      const st = __xar_m.state;
      const req = __xar_m.req;
      const p = versionspeceHandleCall(spec)(st, req);
      return res.ok(WorkCall(head(p), tail(p)));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DoCast")) {
      const st = __xar_m.state;
      const msg = __xar_m.msg;
      return res.ok(WorkState(versionspeceHandleCast(spec)(st, msg)));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DoChange")) {
      const vsn = __xar_m.oldVsn;
      const st = __xar_m.state;
      const extra = __xar_m.extra;
      const __xar_m_2 = versionspeceCodeChange(spec)(vsn, st, extra);
      if (false) {
        return res.ok(WorkState(migrated));
      }
      if (false) {
        return res.err(e);
      }
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DoHealth")) {
      const st = __xar_m.state;
      const check = versionspeceHealthCheck(spec);
      if ((check === null)) {
        return res.ok(WorkHealth());
      } else {
        const __xar_m_2 = check(st);
        if (false) {
          if (al_truthy(ok)) {
            return res.ok(WorkHealth());
          } else {
            return res.err("health-check returned false");
          }
        }
        if (false) {
          return res.err(e);
        }
        return null;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DoRollback")) {
      const failed = __xar_m.failedVsn;
      const old = __xar_m.oldVsn;
      const live = __xar_m.liveState;
      const hook = versionspeceRollbackFn(spec);
      if ((hook === null)) {
        return res.err("no rollback hook");
      } else {
        return res.ok(WorkState(hook(failed, old, live)));
      }
    }
    return null;
  }

  /** Run the operation once the server sent 'run, unless its exit was already queued, and report back. */
  // local
  /** @caps (!io !actors !try !e) */
  function workRun<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to_2: ReloadSrvPid<S, Q, R, K, X>, ref: bigint, deadline: bigint): string {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      if ((remainingMs(deadline) > 0n)) {
        const tr = xaTry(
          (() => {
            return runWork(spec, op);
          })
        );
        send(
          to_2,
          SrvWorkDone(ref, (al_eq(al_at(tr, 0n), sym("ok")) ? al_at(tr, 1n) : res.err(tryErrStr(tr))))
        );
      }
      return sym("done");
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, to_2)) {
          return sym("dead");
        }
      }
      return null;
    }
  }

  /**
   * Park until the server has the pid and monitors it; late workers never enter user code. The worker
   * links the server before parking, trapping exits only while parked, so a server that is already dead
   * (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
   * once running, the untrapped link kills it with its server.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function workLoop<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to_2: ReloadSrvPid<S, Q, R, K, X>, ref: bigint, deadline: bigint): string {
    sup.trapExit(true);
    sup.link(to_2);
    const __xar_msg = recvTimeout(remainingMs(deadline)); // recv-match
    if (__xar_msg === null) {
      return sym("expired");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m === sym("run"))) {
        sup.trapExit(null);
        return workRun(spec, op, to_2, ref, deadline);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, to_2)) {
          return sym("dead");
        }
      }
      return null;
    }
  }

  /**
   * Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
   * caught by the worker's own link); a failed spawn or send never escapes, since every server of this
   * version shares the dispatcher.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function modDispatch<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to_2: ReloadSrvPid<S, Q, R, K, X>, ref: bigint, deadline: bigint): boolean {
    const r = xaTry(
      ((): boolean => {
        const worker: Pid<string> = spawn(
          (() => {
            return workLoop(spec, op, to_2, ref, deadline);
          }),
          null
        );
        if (al_truthy(srvSend(to_2, SrvWorkStarted(ref, worker)))) {
          return true;
        } else {
          return sup.exitActor(worker, sym("kill"));
        }
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Dispatch without invoking user code or waiting for another server's worker. */
  // local
  /** @caps (!io !actors !try !e) */
  function modActorLoop<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ModWork")) {
      const ref = __xar_msg.ref;
      const to_2 = __xar_msg.replyTo;
      const deadline = __xar_msg.deadline;
      const op = __xar_msg.op;
      if ((remainingMs(deadline) > 0n)) {
        modDispatch(spec, op, to_2, ref, deadline);
      }
      return modActorLoop(spec);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ModStop")) {
      return sym("stopped");
    }
    return modActorLoop(spec);
  }

  /**
   * Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
   * servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
   * dispatcher (and with it every other server on the version) down; the exit notices are discarded.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function spawnModActor<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>): ModActorPid<S, Q, R, K, X> {
    return spawn(
      (() => {
        sup.trapExit(true);
        return modActorLoop(spec);
      }),
      null
    );
  }

  /** Synchronous request protocol for the versioned code registry GenServer. */
  export type ReloadRegReq<S, Q, R, K, X> = { tag: "RegRegister"; entry: RegModEntry<S, Q, R, K, X>; action: string; detail: string } | { tag: "RegGetEntry"; vsn: string } | { tag: "RegSetCurrent"; vsn: string; deadline: bigint } | { tag: "RegCommitFleet"; owner: Pid<string>; vsn: string; deadline: bigint } | { tag: "RegFleetCommitted"; owner: Pid<string> } | { tag: "RegForgetFleet"; owner: Pid<string> } | { tag: "RegGetCurrent" } | { tag: "RegRecordAudit"; action: string; fromVsn: string | null; toVsn: string; outcome: string; detail: string } | { tag: "RegGetHistory" } | { tag: "RegShutdownMods" };
  export function RegRegister<S, Q, R, K, X>(entry: RegModEntry<S, Q, R, K, X>, action: string, detail: string): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegRegister", entry, action, detail }; }
  export function RegGetEntry<S, Q, R, K, X>(vsn: string): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegGetEntry", vsn }; }
  export function RegSetCurrent<S, Q, R, K, X>(vsn: string, deadline: bigint): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegSetCurrent", vsn, deadline }; }
  export function RegCommitFleet<S, Q, R, K, X>(owner: Pid<string>, vsn: string, deadline: bigint): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegCommitFleet", owner, vsn, deadline }; }
  export function RegFleetCommitted<S, Q, R, K, X>(owner: Pid<string>): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegFleetCommitted", owner }; }
  export function RegForgetFleet<S, Q, R, K, X>(owner: Pid<string>): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegForgetFleet", owner }; }
  export function RegGetCurrent<S, Q, R, K, X>(): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegGetCurrent" }; }
  export function RegRecordAudit<S, Q, R, K, X>(action: string, fromVsn: string | null, toVsn: string, outcome: string, detail: string): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegRecordAudit", action, fromVsn, toVsn, outcome, detail }; }
  export function RegGetHistory<S, Q, R, K, X>(): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegGetHistory" }; }
  export function RegShutdownMods<S, Q, R, K, X>(): ReloadRegReq<S, Q, R, K, X> { return { tag: "RegShutdownMods" }; }

  /** Synchronous reply protocol returned by the versioned code registry GenServer. */
  export type ReloadRegResp<S, Q, R, K, X> = { tag: "RegOk"; vsn: string } | { tag: "RegErr"; reason: string } | { tag: "RegEntry"; entry: RegModEntry<S, Q, R, K, X> | null } | { tag: "RegCurrent"; vsn: string | null } | { tag: "RegHistory"; entries: readonly ReloadAuditEntry[] };
  export function RegOk<S, Q, R, K, X>(vsn: string): ReloadRegResp<S, Q, R, K, X> { return { tag: "RegOk", vsn }; }
  export function RegErr<S, Q, R, K, X>(reason: string): ReloadRegResp<S, Q, R, K, X> { return { tag: "RegErr", reason }; }
  export function RegEntry<S, Q, R, K, X>(entry: RegModEntry<S, Q, R, K, X> | null): ReloadRegResp<S, Q, R, K, X> { return { tag: "RegEntry", entry }; }
  export function RegCurrent<S, Q, R, K, X>(vsn: string | null): ReloadRegResp<S, Q, R, K, X> { return { tag: "RegCurrent", vsn }; }
  export function RegHistory<S, Q, R, K, X>(entries: readonly ReloadAuditEntry[]): ReloadRegResp<S, Q, R, K, X> { return { tag: "RegHistory", entries }; }

  /** Typed pid alias for a versioned code registry actor. */
  export type ReloadRegPid<S, Q, R, K, X> = Pid<otp.Genmsg<ReloadRegReq<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>, ReloadRegReq<S, Q, R, K, X>>>;

  /** Internal state maintained by the versioned code registry GenServer. */
  export interface RegState<S, Q, R, K, X> {
    readonly entries: ReadonlyMap<string, RegModEntry<S, Q, R, K, X>>;
    readonly current: string | null;
    readonly historyRev: readonly ReloadAuditEntry[];
    readonly nextSeq: bigint;
    readonly committed: readonly Pid<string>[];
  }

  /** Append a timestamped audit entry to the registry state. */
  // local
  /** @caps !io */
  function regAppendAudit<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, action: string, fromVsn: string | null, toVsn: string, outcome: string, detail: string): RegState<S, Q, R, K, X> {
    const seq = regstateNextSeq(st);
    const entry = makeReloadauditentry(seq, sysTimeNs(), action, fromVsn, toVsn, outcome, detail);
    return makeRegstate(
      regstateEntries(st),
      regstateCurrent(st),
      cons(entry, regstateHistoryRev(st)),
      al_wrap((seq + 1n)),
      regstateCommitted(st)
    );
  }

  /** Stop all behavior module actors registered in entries. */
  // local
  /** @caps !actors */
  function regStopModsLoop<S, Q, R, K, X>(ks: readonly string[], entries: ReadonlyMap<string, RegModEntry<S, Q, R, K, X>>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const ent = al_map_get_or(entries, head(ks), null);
      if ((!(ent === null))) {
        send(regmodentryModPid(ent), ModStop());
      }
      return regStopModsLoop(tail(ks), entries);
    }
  }

  /** Handle synchronous registry requests inside the acr_otp GenServer loop. */
  // local
  /** @caps (!io !actors) */
  function regHandleCall<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, req: ReloadRegReq<S, Q, R, K, X>): [RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>] {
    const __xar_m = req;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegRegister")) {
      const entry = __xar_m.entry;
      const action = __xar_m.action;
      const detail = __xar_m.detail;
      const vsn = regmodentryVersion(entry);
      if (regstateEntries(st).has(vsn)) {
        return cons(st, RegErr("reload: version already registered"));
      } else {
        const entries = mapPut(regstateEntries(st), vsn, entry);
        const cur = ((regstateCurrent(st) === null) ? vsn : regstateCurrent(st));
        const next = makeRegstate(entries, cur, regstateHistoryRev(st), regstateNextSeq(st), regstateCommitted(st));
        return cons(regAppendAudit(next, action, regstateCurrent(st), vsn, sym("ok"), detail), RegOk(vsn));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegGetEntry")) {
      const vsn = __xar_m.vsn;
      return cons(st, RegEntry(al_map_get_or(regstateEntries(st), vsn, null)));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegSetCurrent")) {
      const vsn = __xar_m.vsn;
      const deadline = __xar_m.deadline;
      return regPublish(st, vsn, deadline, regstateCommitted(st));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCommitFleet")) {
      const owner = __xar_m.owner;
      const vsn = __xar_m.vsn;
      const deadline = __xar_m.deadline;
      return regPublish(st, vsn, deadline, cons(owner, regstateCommitted(st)));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegFleetCommitted")) {
      const owner = __xar_m.owner;
      return cons(
        st,
        (
          al_truthy(member(owner, regstateCommitted(st)))
            ? RegOk(sym("committed"))
            : RegErr("not committed")
        )
      );
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegForgetFleet")) {
      const owner = __xar_m.owner;
      return cons(
        makeRegstate(
          regstateEntries(st),
          regstateCurrent(st),
          regstateHistoryRev(st),
          regstateNextSeq(st),
          forgetFleet(regstateCommitted(st), owner, null)
        ),
        RegOk(sym("forgotten"))
      );
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegGetCurrent")) {
      return cons(st, RegCurrent(regstateCurrent(st)));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegRecordAudit")) {
      const action = __xar_m.action;
      const fromVsn = __xar_m.fromVsn;
      const toVsn = __xar_m.toVsn;
      const outcome = __xar_m.outcome;
      const detail = __xar_m.detail;
      const st2 = regAppendAudit(st, action, fromVsn, toVsn, outcome, detail);
      return cons(st2, RegOk(toVsn));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegGetHistory")) {
      return cons(st, RegHistory(reverse(regstateHistoryRev(st))));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegShutdownMods")) {
      regStopModsLoop(mapKeys(regstateEntries(st)), regstateEntries(st));
      return cons(st, RegOk(sym("stopped")));
    }
    return null;
  }

  /** Remove a resolved fleet decision after all of its workers acknowledged release. */
  // local
  function forgetFleet(xs: readonly Pid<string>[], owner: Pid<string>, rev: readonly Pid<string>[]): readonly Pid<string>[] {
    if ((xs === null)) {
      return reverse(rev);
    } else if (al_equal(head(xs), owner)) {
      return append(reverse(rev), tail(xs));
    } else {
      return forgetFleet(tail(xs), owner, cons(head(xs), rev));
    }
  }

  /** Publish only a registered version before the request deadline. */
  // local
  /** @caps !io */
  function regPublish<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, vsn: string, deadline: bigint, owners: readonly Pid<string>[]): [RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>] {
    if (((deadline > 0n) && (remainingMs(deadline) === 0n))) {
      return cons(st, RegErr("registry deadline expired"));
    } else if ((!regstateEntries(st).has(vsn))) {
      return cons(st, RegErr("unknown version"));
    } else {
      return cons(
        makeRegstate(regstateEntries(st), vsn, regstateHistoryRev(st), regstateNextSeq(st), owners),
        RegOk(vsn)
      );
    }
  }

  /** Send local audit events without waiting on the registry from inside the server loop. */
  // local
  /** @caps (!actors !try) */
  function regAuditAsync<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, action: string, from: string | null, to_2: string, outcome: string, detail: string): boolean {
    const r = xaTry(
      ((): boolean => {
        return otp.genCast(reg, RegRecordAudit(action, from, to_2, outcome, detail));
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Apply fire-and-forget registry messages through the same state transition as calls. */
  // local
  /** @caps (!io !actors) */
  function regHandleCast<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, msg: ReloadRegReq<S, Q, R, K, X>): RegState<S, Q, R, K, X> {
    return head(regHandleCall(st, msg));
  }

  /** Start a new versioned code registry actor backed by acr_otp GenServer. */
  /** @caps (!io !actors) */
  export function reloadRegistryStart<S, Q, R, K, X>(): ReloadRegPid<S, Q, R, K, X> {
    const emptyEntries: ReadonlyMap<string, RegModEntry<S, Q, R, K, X>> = new Map();
    const emptyHist: readonly ReloadAuditEntry[] = null;
    const init = makeRegstate(emptyEntries, null, emptyHist, 1n, null);
    return otp.genStart(init, regHandleCall, regHandleCast);
  }

  /** Append a lifecycle audit event to the registry. */
  // local
  /** @caps (!io !actors) */
  function regRecordAudit<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, action: string, fromVsn: string | null, toVsn: string, outcome: string, detail: string): boolean {
    const resp = otp.genCall(reg, RegRecordAudit(action, fromVsn, toVsn, outcome, detail), 5000n);
    return al_bool((!(resp === null)));
  }

  /**
   * Register an immutable version identity. Reusing a version name would invalidate saved entries.
   * The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
   * needs no dynamic dispatch.
   */
  /** @caps (!io !actors !try !e) */
  export function reloadRegisterVersion<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, spec: VersionSpecE<S, Q, R, K, X>): res.Result<string, string> {
    const vsn = versionspeceVersion(spec);
    const mpid = spawnModActor(spec);
    const ent = makeRegmodentry(vsn, mpid, versionspeceMetadata(spec), versionspeceXaoInfo(spec));
    const resp = otp.genCall(reg, RegRegister(ent, sym("register"), "registered"), 5000n);
    if ((resp === null)) {
      send(mpid, ModStop());
      return res.err("registry call failed");
    } else {
      const __xar_m = resp;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegOk")) {
        const v = __xar_m.vsn;
        return res.ok(v);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegErr")) {
        const reason = __xar_m.reason;
        send(mpid, ModStop());
        return res.err(reason);
      }
      send(mpid, ModStop());
      return res.err("unexpected registry reply");
    }
  }

  /**
   * Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
   * This neither loads the XAO's code nor proves that the behavior was built from the artifact.
   */
  /** @caps (!io !fs-ro !actors !try !e) */
  export function reloadLoadXaoVersion<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, spec: VersionSpecE<S, Q, R, K, X>, xaoPath: string, expectedSha256: string | null, expectedArch: string | null): res.Result<XaoInfo, string> {
    const vsn = versionspeceVersion(spec);
    const __xar_m = reloadValidateXaoFile(xaoPath, expectedSha256, expectedArch);
    if (false) {
      regRecordAudit(reg, sym("load-xao"), reloadCurrentVersion(reg), vsn, sym("rejected"), reason);
      return res.err(reason);
    }
    if (false) {
      const mpid = spawnModActor(spec);
      const ent = makeRegmodentry(vsn, mpid, versionspeceMetadata(spec), info);
      const detail = ("manifest-only (behavior registered separately): xao=" + xaoinfoObjId(info) + " sha256=" + xaoinfoSha256Hex(info));
      const resp = otp.genCall(reg, RegRegister(ent, sym("load-xao"), detail), 5000n);
      if ((resp === null)) {
        send(mpid, ModStop());
        return res.err("registry call failed");
      } else {
        const __xar_m_2 = resp;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "RegOk")) {
          return res.ok(info);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "RegErr")) {
          const reason = __xar_m_2.reason;
          send(mpid, ModStop());
          return res.err(reason);
        }
        send(mpid, ModStop());
        return res.err("unexpected registry reply");
      }
    }
    return null;
  }

  /** Look up a registered module entry by version symbol, returning nil if absent. */
  /** @caps (!io !actors) */
  export function reloadGetVersion<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, vsn: string): RegModEntry<S, Q, R, K, X> | null {
    const resp = otp.genCall(reg, RegGetEntry(vsn), 5000n);
    if ((resp === null)) {
      return null;
    } else {
      const __xar_m = resp;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegEntry")) {
        const ent = __xar_m.entry;
        return ent;
      }
      return null;
    }
  }

  /** Query the registry's current active version symbol. */
  /** @caps (!io !actors) */
  export function reloadCurrentVersion<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>): string | null {
    const resp = otp.genCall(reg, RegGetCurrent(), 5000n);
    if ((resp === null)) {
      return null;
    } else {
      const __xar_m = resp;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCurrent")) {
        const vsn = __xar_m.vsn;
        return vsn;
      }
      return null;
    }
  }

  /** Return the chronological audit history of all registry and reload events. */
  /** @caps (!io !actors) */
  export function reloadHistory<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>): readonly ReloadAuditEntry[] {
    const resp = otp.genCall(reg, RegGetHistory(), 5000n);
    if ((resp === null)) {
      return null;
    } else {
      const __xar_m = resp;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegHistory")) {
        const entries = __xar_m.entries;
        return entries;
      }
      return null;
    }
  }

  /** Read the entry using only the remaining shared transition budget. */
  // local
  /** @caps (!io !actors) */
  function regGetBefore<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, vsn: string, deadline: bigint): RegModEntry<S, Q, R, K, X> | null {
    const answer = otp.genCall(reg, RegGetEntry(vsn), remainingMs(deadline));
    if ((answer === null)) {
      return null;
    } else {
      const __xar_m = answer;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegEntry")) {
        const ent = __xar_m.entry;
        return ent;
      }
      return null;
    }
  }

  /** Recover the fleet decision, keeping absence distinct from a failed registry query. */
  // local
  /** @caps (!io !actors) */
  function regFleetDecision<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, owner: Pid<string>): string {
    const answer = otp.genCall(reg, RegFleetCommitted(owner), 500n);
    if ((answer === null)) {
      return sym("unknown");
    } else {
      const __xar_m = answer;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegOk")) {
        return sym("committed");
      }
      return sym("aborted");
    }
  }

  /** Record the commit decision atomically with publication. On missing reply, re-read it. */
  // local
  /** @caps (!io !actors) */
  function regCommitFleet<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, owner: Pid<string>, vsn: string, timeout: bigint): string {
    const answer = otp.genCall(reg, RegCommitFleet(owner, vsn, deadlineIn(timeout)), timeout);
    if ((answer === null)) {
      return regFleetDecision(reg, owner);
    } else {
      const __xar_m = answer;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegOk")) {
        return sym("committed");
      }
      return sym("aborted");
    }
  }

  /** Stop all registered behavior module actors and cleanly stop the registry GenServer. */
  /** @caps (!io !actors) */
  export function reloadRegistryStop<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>): boolean {
    otp.genCall(reg, RegShutdownMods(), 5000n);
    return otp.genStop(reg, 5000n);
  }

  /** Buffered business traffic is separate from control messages, with a fixed capacity. */
  export type ReloadPending<Q, R, K> = { tag: "PendCall"; ref: bigint; from: Pid<ReloadSrvReply<R>>; req: Q } | { tag: "PendCast"; msg: K };
  export function PendCall<Q, R, K>(ref: bigint, from: Pid<ReloadSrvReply<R>>, req: Q): ReloadPending<Q, R, K> { return { tag: "PendCall", ref, from, req }; }
  export function PendCast<Q, R, K>(msg: K): ReloadPending<Q, R, K> { return { tag: "PendCast", msg }; }

  /** Two-list FIFO keeps takes and pushes amortized constant time. */
  export interface ReloadQueue<Q, R, K> {
    readonly front: readonly ReloadPending<Q, R, K>[];
    readonly back: readonly ReloadPending<Q, R, K>[];
    readonly count: bigint;
  }

  /** Keep the exact old behavior and state plus a continuously replayed old-schema state. */
  export interface RollbackSnap<S, Q, R, K, X> {
    readonly oldEntry: RegModEntry<S, Q, R, K, X>;
    readonly oldState: S;
    readonly replayedState: S;
    readonly canaryDeadline: bigint;
    readonly restored: boolean;
  }

  /** Reserve a server for a coordinator and release it automatically when its lease expires. */
  export interface Lease {
    readonly owner: Pid<string> | null;
    readonly deadline: bigint;
    readonly hold: boolean;
  }

  /** Complete server state; the receive loop serializes all changes to these fields. */
  export interface SrvState<S, Q, R, K, X> {
    readonly reg: ReloadRegPid<S, Q, R, K, X>;
    readonly entry: RegModEntry<S, Q, R, K, X>;
    readonly app: S;
    readonly lease: Lease | null;
    readonly queue: ReloadQueue<Q, R, K>;
    readonly snap: RollbackSnap<S, Q, R, K, X> | null;
    readonly ups: bigint;
    readonly downs: bigint;
    readonly rollbacks: bigint;
    readonly lastError: string;
    readonly divergences: bigint;
  }

  /** Check whether this lease currently holds business traffic. */
  // local
  function srvHeld<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>): boolean {
    const lease = srvstateLease(st);
    return ((!(lease === null)) ? leaseHold(lease) : null);
  }

  /** Identify a fleet reservation without treating a manual lease as a transaction. */
  // local
  function srvOwner<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>): Pid<string> | null {
    const lease = srvstateLease(st);
    if ((lease === null)) {
      return null;
    } else {
      return leaseOwner(lease);
    }
  }

  /** A local canary can expire; a fleet canary protects writes until the transaction decides. */
  // local
  /** @caps !io */
  function srvCanaryActive<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>): boolean {
    const snap = srvstateSnap(st);
    return (
      al_bool((!(snap === null))) &&
      (
        al_bool((!al_truthy(rollbacksnapRestored(snap)))) &&
        (
          al_bool((!(srvOwner(st) === null))) ||
          al_bool((remainingMs(rollbacksnapCanaryDeadline(snap)) > 0n))
        )
      )
    );
  }

  /** Report committed state, including while an isolated rollback hook is still running. */
  // local
  /** @caps !io */
  function srvMakeStatus<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>): ReloadStatus {
    return makeReloadstatus(
      regmodentryVersion(srvstateEntry(st)),
      srvHeld(st),
      reloadqueueCount(srvstateQueue(st)),
      srvstateUps(st),
      srvstateDowns(st),
      srvstateRollbacks(st),
      srvCanaryActive(st),
      srvstateLastError(st),
      srvstateDivergences(st)
    );
  }

  /** Change only the lease and queue, preserving the exact committed application state. */
  // local
  function srvFlow<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, lease: Lease | null, qu: ReloadQueue<Q, R, K>): SrvState<S, Q, R, K, X> {
    return makeSrvstate(
      srvstateReg(st),
      srvstateEntry(st),
      srvstateApp(st),
      lease,
      qu,
      srvstateSnap(st),
      srvstateUps(st),
      srvstateDowns(st),
      srvstateRollbacks(st),
      srvstateLastError(st),
      srvstateDivergences(st)
    );
  }

  /** Commit application state or update the rollback shadow without changing queue order. */
  // local
  function srvApp<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, app: S, snap: RollbackSnap<S, Q, R, K, X> | null, err: string): SrvState<S, Q, R, K, X> {
    return makeSrvstate(
      srvstateReg(st),
      srvstateEntry(st),
      app,
      srvstateLease(st),
      srvstateQueue(st),
      snap,
      srvstateUps(st),
      srvstateDowns(st),
      srvstateRollbacks(st),
      err,
      srvstateDivergences(st)
    );
  }

  /** Count one canary request the old version could not replay and record why as the last error. */
  // local
  function srvDiverged<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, why: string): SrvState<S, Q, R, K, X> {
    return makeSrvstate(
      srvstateReg(st),
      srvstateEntry(st),
      srvstateApp(st),
      srvstateLease(st),
      srvstateQueue(st),
      srvstateSnap(st),
      srvstateUps(st),
      srvstateDowns(st),
      srvstateRollbacks(st),
      ("canary shadow diverged: " + why),
      al_wrap((srvstateDivergences(st) + 1n))
    );
  }

  /**
   * Send from a long-lived server without letting a failed send (a message nested past the wire
   * encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
   * when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
   */
  // local
  /** @caps (!actors !try) */
  function srvSend<M>(p: Pid<M>, msg: M): boolean {
    const r = xaTry(
      ((): boolean => {
        return send(p, msg);
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Fire-and-forget registry update that can never raise inside the server loop. */
  // local
  /** @caps (!actors !try) */
  function srvRegCast<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, msg: ReloadRegReq<S, Q, R, K, X>): boolean {
    const r = xaTry(
      ((): boolean => {
        return otp.genCast(reg, msg);
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error. */
  // local
  /** @caps (!actors !try) */
  function srvEnqueue<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>): SrvState<S, Q, R, K, X> {
    const qu = srvstateQueue(st);
    if ((reloadqueueCount(qu) >= 4096n)) {
      const err = "reload: suspended queue full";
      {
        const __xar_m = item;
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCall")) {
          const ref = __xar_m.ref;
          const from = __xar_m.from;
          srvSend(from, SrvCallFailed(ref, err));
        } else {
          null;
        }
      }
      return srvApp(st, srvstateApp(st), srvstateSnap(st), err);
    } else {
      return srvFlow(st, srvstateLease(st), makeReloadqueue(
        reloadqueueFront(qu),
        cons(item, reloadqueueBack(qu)),
        al_wrap((reloadqueueCount(qu) + 1n))
      ));
    }
  }

  /** The worker is monitored only once and is always killed on timeout. */
  // local
  /** @caps (!io !actors !try) */
  function srvAwaitWork<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref: bigint, worker: Pid<string>, deadline: bigint, phase: string, statusOk: boolean): res.Result<WorkValue<S, R>, string> {
    const ms = remainingMs(deadline);
    const timeout = (phase + " timed out");
    if ((ms === 0n)) {
      return res.err(timeout);
    } else {
      const __xar_msg = recvTimeout(ms); // recv-match
      if (__xar_msg === null) {
        return res.err(timeout);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvWorkDone")) {
          const got = __xar_m.ref;
          const outcome = __xar_m.outcome;
          if ((got === ref)) {
            return outcome;
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, worker)) {
            const __xar_msg_2 = recvTimeout(0n); // recv-match
            if (__xar_msg_2 === null) {
              return res.err((phase + " worker exited"));
            } else {
              const __xar_m_2 = __xar_msg_2[1];
              if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "SrvWorkDone")) {
                const got = __xar_m_2.ref;
                const outcome = __xar_m_2.outcome;
                if ((got === ref)) {
                  return outcome;
                }
              }
              return null;
            }
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvGetStatus")) {
          const ticket = __xar_m.ref;
          const from = __xar_m.from;
          if (al_truthy(statusOk)) {
            srvSend(from, SrvStatusReply(ticket, srvMakeStatus(st)));
            return srvAwaitWork(st, ref, worker, deadline, phase, statusOk);
          }
        }
        return null;
      }
    }
  }

  /** Watch the dispatcher through a removable link until its parked worker has been announced. */
  // local
  /** @caps (!io !actors !try) */
  function srvAwaitWorker<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref: bigint, mp: ModActorPid<S, Q, R, K, X>, deadline: bigint, statusOk: boolean): Pid<string> | null {
    const ms = remainingMs(deadline);
    if ((ms === 0n)) {
      return null;
    } else {
      const __xar_msg = recvTimeout(ms); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvWorkStarted")) {
          const got = __xar_m.ref;
          const worker = __xar_m.worker;
          if ((got === ref)) {
            return worker;
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, mp)) {
            return null;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvGetStatus")) {
          const ticket = __xar_m.ref;
          const from = __xar_m.from;
          if (al_truthy(statusOk)) {
            srvSend(from, SrvStatusReply(ticket, srvMakeStatus(st)));
            return srvAwaitWorker(st, ref, mp, deadline, statusOk);
          }
        }
        return null;
      }
    }
  }

  /**
   * Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
   * the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvWork<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ent: RegModEntry<S, Q, R, K, X>, ref: bigint, op: WorkOp<S, Q, K, X>, deadline: bigint, phase: string, statusOk: boolean): res.Result<WorkValue<S, R>, string> {
    if ((remainingMs(deadline) === 0n)) {
      return res.err((phase + " timed out"));
    } else {
      const me: ReloadSrvPid<S, Q, R, K, X> = self();
      const mp = regmodentryModPid(ent);
      const _watch = sup.link(mp);
      const sent = xaTry(
        ((): boolean => {
          return send(mp, ModWork(ref, me, deadline, op));
        })
      );
      const refused = al_bool((!(vecp(sent) && al_eq(al_at(sent, 0n), sym("ok")))));
      const worker = (al_truthy(refused) ? null : srvAwaitWorker(st, ref, mp, deadline, statusOk));
      sup.unlink(mp);
      if (al_truthy(refused)) {
        return res.ok(WorkRefused((phase + " request not deliverable: " + tryErrStr(sent))));
      } else if ((worker === null)) {
        return res.err((phase + ((remainingMs(deadline) === 0n) ? " timed out" : " module unavailable")));
      } else if ((remainingMs(deadline) === 0n)) {
        sup.exitActor(worker, sym("kill"));
        return res.err((phase + " timed out"));
      } else {
        monitor(worker);
        send(worker, sym("run"));
        const outcome = srvAwaitWork(st, ref, worker, deadline, phase, statusOk);
        sup.exitActor(worker, sym("kill"));
        if ((remainingMs(deadline) === 0n)) {
          return res.err((phase + " timed out"));
        } else {
          return outcome;
        }
      }
    }
  }

  /**
   * Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
   * sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
   * a successful hook the pre-ack replay shadow is restored.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvRestore<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, snap: RollbackSnap<S, Q, R, K, X>, ref: bigint, reason: string): SrvState<S, Q, R, K, X> {
    const ent = srvstateEntry(st);
    const old = rollbacksnapOldEntry(snap);
    const failed = regmodentryVersion(ent);
    const vsn = regmodentryVersion(old);
    const fallback = rollbacksnapReplayedState(snap);
    const app = (() => {
      const __xar_m = srvWork(st, ent, ref, DoRollback(failed, vsn, srvstateApp(st)), deadlineIn(2000n), "rollback hook", true);
      if (false) {
        return v;
      }
      return fallback;
    })();
    const reg = srvstateReg(st);
    const owner = srvOwner(st);
    const saved = (
      (owner === null)
        ? null
        : makeRollbacksnap(old, rollbacksnapOldState(snap), app, rollbacksnapCanaryDeadline(snap), true)
    );
    if ((owner === null)) {
      srvRegCast(reg, RegSetCurrent(vsn, 0n));
    }
    regAuditAsync(reg, sym("rollback"), failed, vsn, sym("rolled-back"), reason);
    return makeSrvstate(
      reg,
      old,
      app,
      srvstateLease(st),
      srvstateQueue(st),
      saved,
      srvstateUps(st),
      srvstateDowns(st),
      al_wrap((srvstateRollbacks(st) + 1n)),
      reason,
      srvstateDivergences(st)
    );
  }

  /**
   * Replay an operation the new version already served on the old version, advancing the rollback
   * shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
   * reported (second) and the shadow keeps its last replayed state.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvShadow<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, snap: RollbackSnap<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, ref: bigint, deadline: bigint): [RollbackSnap<S, Q, R, K, X>, string | null] {
    const oldApp = rollbacksnapReplayedState(snap);
    const oldOp = (() => {
      const __xar_m = item;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCall")) {
        const req = __xar_m.req;
        return DoCall(oldApp, req);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCast")) {
        const msg = __xar_m.msg;
        return DoCast(oldApp, msg);
      }
      return null;
    })();
    const shadow = srvWork(st, rollbacksnapOldEntry(snap), ref, oldOp, deadline, "canary replay", null);
    const __xar_m = shadow;
    if (false) {
      return cons(srvReplayed(snap, v), null);
    }
    if (false) {
      return cons(srvReplayed(snap, v), null);
    }
    if (false) {
      return cons(snap, why);
    }
    if (false) {
      return cons(snap, "unexpected replay reply");
    }
    if (false) {
      return cons(snap, why);
    }
    return null;
  }

  /** Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window. */
  // local
  function srvReplayed<S, Q, R, K, X>(snap: RollbackSnap<S, Q, R, K, X>, replayed: S): RollbackSnap<S, Q, R, K, X> {
    return makeRollbacksnap(
      rollbacksnapOldEntry(snap),
      rollbacksnapOldState(snap),
      replayed,
      rollbacksnapCanaryDeadline(snap),
      null
    );
  }

  /**
   * Run on the new behavior, then replay each successful operation on the old behavior before
   * acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
   * A handler failure during the canary rolls back and retries on the old version; an operation that
   * could not be forwarded is rejected without a rollback (the new version never saw it).
   */
  // local
  /** @caps (!io !actors !try) */
  function srvBusiness<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, ref: bigint, retry: boolean): SrvState<S, Q, R, K, X> {
    const ent = srvstateEntry(st);
    const app = srvstateApp(st);
    const snap = srvstateSnap(st);
    const canary = ((!(snap === null)) ? srvCanaryActive(st) : null);
    const deadline = deadlineIn(5000n);
    const op = (() => {
      const __xar_m = item;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCall")) {
        const req = __xar_m.req;
        return DoCall(app, req);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCast")) {
        const msg = __xar_m.msg;
        return DoCast(app, msg);
      }
      return null;
    })();
    const result = srvWork(st, ent, ref, op, deadline, "handler", null);
    const __xar_m = result;
    if (false) {
      return srvReject(st, item, why);
    }
    if (false) {
      if ((al_truthy(retry) && al_truthy(canary) && (!(snap === null)))) {
        return srvBusiness(srvRestore(st, snap, al_wrap((ref + 1n)), ("canary-crash: " + reason)), item, al_wrap((ref + 2n)), null);
      } else {
        return srvReject(st, item, reason);
      }
    }
    if (false) {
      if ((al_truthy(canary) && (!(snap === null)))) {
        const sh = srvShadow(st, snap, item, al_wrap((ref + 1n)), deadline);
        const why = tail(sh);
        return srvAccept(((why === null) ? st : srvDiverged(st, why)), item, value, head(sh));
      } else {
        return srvAccept(st, item, value, snap);
      }
    }
    return null;
  }

  /** Report a rejected operation without changing either application state. */
  // local
  /** @caps (!actors !try) */
  function srvReject<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, reason: string): SrvState<S, Q, R, K, X> {
    {
      const __xar_m = item;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PendCall")) {
        const ref = __xar_m.ref;
        const from = __xar_m.from;
        srvSend(from, SrvCallFailed(ref, reason));
      } else {
        null;
      }
    }
    return srvApp(st, srvstateApp(st), srvstateSnap(st), reason);
  }

  /** Publish the result only after both new and rollback states have been computed. */
  // local
  /** @caps (!actors !try) */
  function srvAccept<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, value: WorkValue<S, R>, snap: RollbackSnap<S, Q, R, K, X> | null): SrvState<S, Q, R, K, X> {
    const __xar_m = value;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WorkCall")) {
      const app = __xar_m.state;
      const answer = __xar_m.reply;
      {
        const __xar_m_2 = item;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "PendCall")) {
          const ref = __xar_m_2.ref;
          const from = __xar_m_2.from;
          srvSend(from, SrvCallReply(ref, answer));
        } else {
          null;
        }
      }
      return srvApp(st, app, snap, srvstateLastError(st));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WorkState")) {
      const app = __xar_m.state;
      return srvApp(st, app, snap, srvstateLastError(st));
    }
    return srvReject(st, item, "reload: unexpected handler reply");
  }

  /** Keep the original state on failed validation and record the reason without blocking the server. */
  // local
  /** @caps (!actors !try) */
  function srvTransitionError<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, vsn: string, reason: string): [SrvState<S, Q, R, K, X>, res.Result<string, string>] {
    regAuditAsync(srvstateReg(st), sym("rollback"), regmodentryVersion(srvstateEntry(st)), vsn, sym("rolled-back"), reason);
    return cons(
      makeSrvstate(
        srvstateReg(st),
        srvstateEntry(st),
        srvstateApp(st),
        srvstateLease(st),
        srvstateQueue(st),
        srvstateSnap(st),
        srvstateUps(st),
        srvstateDowns(st),
        al_wrap((srvstateRollbacks(st) + 1n)),
        reason,
        srvstateDivergences(st)
      ),
      res.err(reason)
    );
  }

  /** Registry lookup, migration and health check all share the caller's absolute deadline. */
  // local
  /** @caps (!io !actors !try) */
  function srvRunTransition<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, target: string, extra: X, deadline: bigint, canaryMs: bigint, owner: Pid<string> | null, down: boolean, ref: bigint): [SrvState<S, Q, R, K, X>, res.Result<string, string>] {
    const lease = srvstateLease(st);
    const limit = (
      (al_truthy(owner) && al_truthy(lease) && (leaseDeadline(lease) < deadline))
        ? leaseDeadline(lease)
        : deadline
    );
    const old = srvstateEntry(st);
    const oldVsn = regmodentryVersion(old);
    const app = srvstateApp(st);
    const reg = srvstateReg(st);
    if ((!(al_equal(owner, srvOwner(st))))) {
      return cons(st, res.err("reload: another fleet owns the server"));
    } else if ((remainingMs(limit) === 0n)) {
      return cons(st, res.err("reload: upgrade deadline expired"));
    } else if ((al_truthy(owner) && al_truthy(srvstateSnap(st)))) {
      return cons(st, res.err("reload: fleet already upgraded this server"));
    } else {
      const ent = regGetBefore(reg, target, limit);
      if ((ent === null)) {
        return cons(st, res.err(("reload: target version unavailable: " + al_str(target))));
      } else {
        const __xar_m = srvWork(st, ent, ref, DoChange(oldVsn, app, extra), limit, "code-change", null);
        if (false) {
          return cons(st, res.err(why));
        }
        if (false) {
          return srvTransitionError(st, target, err);
        }
        if (false) {
          const __xar_m_2 = srvWork(st, ent, al_wrap((ref + 1n)), DoHealth(migrated), limit, "health-check", null);
          if (false) {
            return srvTransitionError(st, target, err);
          }
          if (false) {
            return srvTransitionError(st, target, why);
          }
          if (false) {
            const snap = makeRollbacksnap(old, app, app, deadlineIn(canaryMs), null);
            const next = makeSrvstate(
              reg,
              ent,
              migrated,
              lease,
              srvstateQueue(st),
              snap,
              al_wrap((srvstateUps(st) + (al_truthy(down) ? 0n : 1n))),
              al_wrap((srvstateDowns(st) + (al_truthy(down) ? 1n : 0n))),
              srvstateRollbacks(st),
              "",
              srvstateDivergences(st)
            );
            if ((remainingMs(limit) === 0n)) {
              return srvTransitionError(st, target, "reload: upgrade deadline expired");
            } else {
              if ((owner === null)) {
                srvRegCast(reg, RegSetCurrent(target, 0n));
              }
              regAuditAsync(reg, (al_truthy(down) ? sym("downgrade") : sym("upgrade")), oldVsn, target, sym("ok"), "transition committed");
              return cons(next, res.ok(target));
            }
          }
          return srvTransitionError(st, target, "invalid health reply");
        }
        return srvTransitionError(st, target, "invalid migration reply");
      }
    }
  }

  /** A single self-tick drains one pending item, then yields to FIFO mailbox controls. */
  // local
  /** @caps (!actors !try) */
  function srvKick<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>): boolean {
    if ((al_truthy(srvHeld(st)) || (reloadqueueCount(srvstateQueue(st)) === 0n))) {
      return null;
    } else {
      const me: ReloadSrvPid<S, Q, R, K, X> = self();
      return srvSend(me, SrvDrain());
    }
  }

  /**
   * With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
   * snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
   */
  // local
  /** @caps !io */
  function srvHoldUnconfirmed<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, lease: Lease): SrvState<S, Q, R, K, X> {
    return srvApp(srvFlow(st, makeLease(leaseOwner(lease), deadlineIn(1000n), leaseHold(lease)), srvstateQueue(st)), srvstateApp(st), srvstateSnap(st), "reload: fleet decision unconfirmed; holding staged version");
  }

  /**
   * An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
   * staged version on 'committed, and keeps holding while the registry answer is 'unknown.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvExpire<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref: bigint): SrvState<S, Q, R, K, X> {
    const lease = srvstateLease(st);
    const snap = srvstateSnap(st);
    if ((al_truthy(lease) && (remainingMs(leaseDeadline(lease)) === 0n))) {
      const owner = leaseOwner(lease);
      const decision = (
        (al_truthy(owner) && al_truthy(snap) && (!al_truthy(rollbacksnapRestored(snap))))
          ? regFleetDecision(srvstateReg(st), owner)
          : sym("released")
      );
      if (al_eq(decision, sym("unknown"))) {
        return srvHoldUnconfirmed(st, lease);
      } else {
        const old = (
          (al_truthy(snap) && al_eq(decision, sym("aborted")))
            ? srvRestore(st, snap, ref, "fleet lease expired")
            : st
        );
        const released = srvFlow(old, null, srvstateQueue(old));
        const next = (al_truthy(owner) ? srvApp(released, srvstateApp(old), null, srvstateLastError(old)) : released);
        srvKick(next);
        return next;
      }
    } else if ((al_truthy(snap) && (srvOwner(st) === null) && (!al_truthy(srvCanaryActive(st))))) {
      return srvApp(st, srvstateApp(st), null, srvstateLastError(st));
    } else {
      return st;
    }
  }

  /**
   * Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
   * or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
   */
  // local
  /** @caps (!io !actors) */
  function srvNextMsg<S, Q, R, K, X>(lease: Lease | null): ReloadSrvMsg<S, Q, R, K, X> | null {
    if ((lease === null)) {
      const __xar_msg = recv(); // recv-match
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        return null;
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        return null;
      }
      const m = __xar_msg;
      return m;
    } else {
      const __xar_msg = recvTimeout(remainingMs(leaseDeadline(lease))); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          return null;
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          return null;
        }
        const m = __xar_m;
        return m;
      }
    }
  }

  /**
   * Receive all public messages in order; only isolated worker completions use selective receive.
   * Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvLoop<S, Q, R, K, X>(st0: SrvState<S, Q, R, K, X>, ref: bigint): string {
    const st = srvExpire(st0, ref);
    const next = al_wrap((ref + 8n));
    const lease = srvstateLease(st);
    const qu = srvstateQueue(st);
    const hold = srvHeld(st);
    const msg = srvNextMsg(lease);
    if ((msg === null)) {
      return srvLoop(st, next);
    } else {
      const __xar_m = msg;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvCall")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const req = __xar_m.req;
        const item = PendCall(ticket, from, req);
        return srvLoop((
          (al_truthy(hold) || (reloadqueueCount(qu) > 0n))
            ? srvEnqueue(st, item)
            : srvBusiness(st, item, al_wrap((ref + 1n)), true)
        ), next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvCast")) {
        const msg_2 = __xar_m.msg;
        const item = PendCast(msg_2);
        return srvLoop((
          (al_truthy(hold) || (reloadqueueCount(qu) > 0n))
            ? srvEnqueue(st, item)
            : srvBusiness(st, item, al_wrap((ref + 1n)), true)
        ), next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvDrain")) {
        if ((al_truthy(hold) || (reloadqueueCount(qu) === 0n))) {
          return srvLoop(st, next);
        } else {
          const front = ((reloadqueueFront(qu) === null) ? reverse(reloadqueueBack(qu)) : reloadqueueFront(qu));
          const back = ((reloadqueueFront(qu) === null) ? null : reloadqueueBack(qu));
          const rest = makeReloadqueue(tail(front), back, al_wrap((reloadqueueCount(qu) - 1n)));
          const after = srvBusiness(srvFlow(st, lease, rest), head(front), al_wrap((ref + 1n)), true);
          srvKick(after);
          return srvLoop(after, next);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvUpgrade")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const target = __xar_m.targetVsn;
        const extra = __xar_m.extra;
        const deadline = __xar_m.deadline;
        const canary = __xar_m.canaryMs;
        const owner = __xar_m.owner;
        const down = __xar_m.downgrade;
        const tr = srvRunTransition(st, target, extra, deadline, canary, owner, down, al_wrap((ref + 1n)));
        srvSend(from, SrvUpgradeReply(ticket, tail(tr)));
        return srvLoop(head(tr), next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvSuspend")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const deadline = __xar_m.deadline;
        const expires = __xar_m.lease;
        const owner = __xar_m.owner;
        const newHold = __xar_m.hold;
        const ok = (
          al_bool((remainingMs(deadline) > 0n)) &&
          (
            al_bool((remainingMs(expires) > 0n)) &&
            (al_bool((lease === null)) || al_equal(owner, leaseOwner(lease)))
          )
        );
        const base = (
          (al_truthy(ok) && al_truthy(owner) && (lease === null))
            ? srvApp(st, srvstateApp(st), null, srvstateLastError(st))
            : st
        );
        const after = (al_truthy(ok) ? srvFlow(base, makeLease(owner, expires, newHold), qu) : st);
        srvSend(from, SrvBoolReply(ticket, ok));
        if ((al_truthy(ok) && al_truthy(hold) && (!al_truthy(newHold)))) {
          srvKick(after);
        }
        return srvLoop(after, next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvRestoreSnapshot")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const owner = __xar_m.owner;
        const snap = srvstateSnap(st);
        const belongs = al_equal(owner, srvOwner(st));
        const outcome = ((!al_truthy(belongs)) ? sym("restore-failed") : ((snap === null) ? sym("unchanged") : (al_truthy(rollbacksnapRestored(snap)) ? sym("already-restored") : sym("restored"))));
        const after = (
          (al_truthy(snap) && al_eq(outcome, sym("restored")))
            ? srvRestore(st, snap, al_wrap((ref + 1n)), "fleet aborted")
            : st
        );
        srvSend(from, SrvRestored(ticket, outcome));
        return srvLoop(after, next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvResume")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const owner = __xar_m.owner;
        const commit = __xar_m.commit;
        const snap = srvstateSnap(st);
        const ok = (
          al_equal(owner, srvOwner(st))
            ? (
              (owner === null)
                ? true
                : (al_truthy(commit) ? commit : ((snap === null) ? true : rollbacksnapRestored(snap)))
            )
            : null
        );
        const base = (
          (al_truthy(ok) && al_truthy(owner))
            ? srvApp(st, srvstateApp(st), null, srvstateLastError(st))
            : st
        );
        const after = (al_truthy(ok) ? srvFlow(base, null, qu) : st);
        srvSend(from, SrvBoolReply(ticket, ok));
        if ((al_truthy(ok) && al_truthy(hold))) {
          srvKick(after);
        }
        return srvLoop(after, next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvGetStatus")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        srvSend(from, SrvStatusReply(ticket, srvMakeStatus(st)));
        return srvLoop(st, next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvGetFleetStatus")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        const owner = __xar_m.owner;
        if (al_equal(owner, srvOwner(st))) {
          srvSend(from, SrvStatusReply(ticket, srvMakeStatus(st)));
        } else {
          srvSend(from, SrvBoolReply(ticket, null));
        }
        return srvLoop(st, next);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvStop")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        srvSend(from, SrvStopped(ticket));
        return sym("stopped");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvWorkStarted")) {
        const worker = __xar_m.worker;
        sup.exitActor(worker, sym("kill"));
        return srvLoop(st, next);
      }
      return srvLoop(st, next);
    }
  }

  /** Start a server using the registered version and an empty bounded queue. */
  /** @caps (!io !actors !try) */
  export function reloadServerStart<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, initVsn: string, app: S): res.Result<ReloadSrvPid<S, Q, R, K, X>, string> {
    const ent = reloadGetVersion(reg, initVsn);
    if ((ent === null)) {
      return res.err(("reload-server-start: unknown version " + al_str(initVsn)));
    } else {
      const qu: ReloadQueue<Q, R, K> = makeReloadqueue(null, null, 0n);
      const st = makeSrvstate(reg, ent, app, null, qu, null, 0n, 0n, 0n, "", 0n);
      const srv: ReloadSrvPid<S, Q, R, K, X> = spawn(
        (() => {
          sup.trapExit(true);
          return srvLoop(st, 1n);
        }),
        null
      );
      return res.ok(srv);
    }
  }

  /**
   * A one-shot proxy watches the server through a removable link, absorbs late replies and
   * identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
   * the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
   */
  // local
  /** @caps (!io !actors !try) */
  function srvRpcProxy<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, request: ((a0: Pid<ReloadSrvReply<R>>) => boolean), caller: Pid<ReloadSrvReply<R>>, deadline: bigint): string {
    sup.trapExit(true);
    sup.link(srv);
    const me: Pid<ReloadSrvReply<R>> = self();
    const tag: Pid<string> = self();
    const sent = xaTry(
      ((): boolean => {
        return request(me);
      })
    );
    const answer = (
      (vecp(sent) && al_eq(al_at(sent, 0n), sym("ok")))
        ? (() => {
          const __xar_msg = recvTimeout(remainingMs(deadline)); // recv-match
          if (__xar_msg === null) {
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
              const p = head(tail(__xar_m));
              if (al_equal(p, srv)) {
                return null;
              }
            }
            const message = __xar_m;
            return message;
          }
        })()
        : SrvCallFailed(0n, ("reload: request not deliverable: " + tryErrStr(sent)))
    );
    sup.unlink(srv);
    send(caller, SrvRpcDone(tag, answer));
    return sym("done");
  }

  /** Drain stale proxy completions without mistaking one for this operation or resetting its timer. */
  // local
  /** @caps (!io !actors) */
  function srvAwaitRpc<R>(proxy: Pid<string>, deadline: bigint): ReloadSrvReply<R> | null {
    const __xar_msg = recvTimeout(remainingMs(deadline)); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvRpcDone")) {
        const p = __xar_m.proxy;
        const answer = __xar_m.reply;
        if (al_equal(p, proxy)) {
          return answer;
        } else if ((remainingMs(deadline) === 0n)) {
          return null;
        } else {
          return srvAwaitRpc(proxy, deadline);
        }
      }
      return null;
    }
  }

  /** Use a small bounded grace for scheduling the proxy's final reply. */
  // local
  /** @caps (!io !actors !try) */
  function srvRpc<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, request: ((a0: Pid<ReloadSrvReply<R>>) => boolean), deadline: bigint): ReloadSrvReply<R> | null {
    const me: Pid<ReloadSrvReply<R>> = self();
    const proxy: Pid<string> = spawn(
      (() => {
        return srvRpcProxy(srv, request, me, deadline);
      }),
      null
    );
    return srvAwaitRpc(proxy, al_wrap((deadline + 100000000n)));
  }

  /**
   * Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
   * timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
   */
  /** @caps (!io !actors !try) */
  export function reloadCallResult<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, req: Q, timeoutMs: bigint): res.Result<R, string> {
    if ((timeoutMs < 0n)) {
      return res.err("reload: call timeout must be non-negative");
    } else if ((timeoutMs === 0n)) {
      return res.err("reload: call timed out (zero timeout; request not sent)");
    } else {
      const reply = srvRpc(srv, ((from) => {
        return send(srv, SrvCall(0n, from, req));
      }), deadlineIn(boundedMs(timeoutMs, 0n)));
      const err = "reload: call timed out or server unavailable";
      if ((reply === null)) {
        return res.err(err);
      } else {
        const __xar_m = reply;
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvCallReply")) {
          const val = __xar_m.val;
          return res.ok(val);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvCallFailed")) {
          const reason = __xar_m.reason;
          return res.err(reason);
        }
        return res.err(err);
      }
    }
  }

  /** Preserve the optional-value call API, rejecting negative timeouts without sending anything. */
  /** @caps (!io !actors !try) */
  export function reloadCall<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, req: Q, timeoutMs: bigint): R | null {
    const __xar_m = reloadCallResult(srv, req, timeoutMs);
    if (false) {
      return val;
    }
    return null;
  }

  /** Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering. */
  /** @caps !actors */
  export function reloadCast<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, msg: K): boolean {
    return send(srv, SrvCast(msg));
  }

  /** Use the deadline computed before enqueue for both the server and its caller. */
  // local
  /** @caps (!io !actors !try) */
  function requestUpgrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: string, extra: X, timeoutMs: bigint, canary: bigint, owner: Pid<string> | null, down: boolean): res.Result<string, string> {
    const deadline = deadlineIn(boundedMs(timeoutMs, 5000n));
    const window = boundedMs(canary, 0n);
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvUpgrade(0n, from, vsn, extra, deadline, window, owner, down));
    }), al_wrap((deadline + 100000000n)));
    const err = "reload: upgrade reply timed out or server unavailable";
    if ((reply === null)) {
      return res.err(err);
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvUpgradeReply")) {
        const outcome = __xar_m.res;
        return outcome;
      }
      return res.err(err);
    }
  }

  /** Migrate and health-check under one caller deadline, optionally protecting canary writes. */
  /** @caps (!io !actors !try) */
  export function reloadUpgrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: string, extra: X, timeoutMs: bigint, canaryMs: bigint): res.Result<string, string> {
    return requestUpgrade(srv, vsn, extra, timeoutMs, canaryMs, null, null);
  }

  /** Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration. */
  /** @caps (!io !actors !try) */
  export function reloadDowngrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: string, extra: X, timeoutMs: bigint): res.Result<string, string> {
    return requestUpgrade(srv, vsn, extra, timeoutMs, 0n, null, true);
  }

  /** Reserve or suspend only while this request's deadline and requested lease are still live. */
  // local
  /** @caps (!io !actors !try) */
  function requestSuspend<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint, leaseMs: bigint, owner: Pid<string> | null, hold: boolean): boolean {
    const deadline = deadlineIn(boundedMs(timeoutMs, 5000n));
    const lease = deadlineIn(leaseMs);
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvSuspend(0n, from, deadline, lease, owner, hold));
    }), deadline);
    if ((reply === null)) {
      return null;
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvBoolReply")) {
        const ok = __xar_m.ok;
        return ok;
      }
      return null;
    }
  }

  /** Buffer business traffic until explicitly resumed or the positive suspend lease elapses. */
  /** @caps (!io !actors !try) */
  export function reloadSuspendLease<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint, leaseMs: bigint): boolean {
    return ((leaseMs > 0n) ? requestSuspend(srv, timeoutMs, boundedMs(leaseMs, 30000n), null, true) : null);
  }

  /** Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server. */
  /** @caps (!io !actors !try) */
  export function reloadSuspend<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint): boolean {
    return reloadSuspendLease(srv, timeoutMs, 30000n);
  }

  /** End a reservation only for its owner and never release an unrestored abort snapshot. */
  // local
  /** @caps (!io !actors !try) */
  function requestResume<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint, owner: Pid<string> | null, commit: boolean): boolean {
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvResume(0n, from, owner, commit));
    }), deadlineIn(boundedMs(timeoutMs, 5000n)));
    if ((reply === null)) {
      return null;
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvBoolReply")) {
        const ok = __xar_m.ok;
        return ok;
      }
      return null;
    }
  }

  /** Resume pending work in FIFO order without waiting for handlers to finish. */
  /** @caps (!io !actors !try) */
  export function reloadResume<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint): boolean {
    return requestResume(srv, timeoutMs, null, null);
  }

  /** Query committed live status, or return nil if the server does not respond. */
  /** @caps (!io !actors !try) */
  export function reloadStatus<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint): ReloadStatus | null {
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvGetStatus(0n, from));
    }), deadlineIn(boundedMs(timeoutMs, 5000n)));
    if ((reply === null)) {
      return null;
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvStatusReply")) {
        const st = __xar_m.status;
        return st;
      }
      return null;
    }
  }

  /** Stop at the next FIFO control opportunity, even when business traffic is suspended. */
  /** @caps (!io !actors !try) */
  export function reloadServerStop<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeoutMs: bigint): boolean {
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvStop(0n, from));
    }), deadlineIn(boundedMs(timeoutMs, 5000n)));
    if ((reply === null)) {
      return null;
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvStopped")) {
        return true;
      }
      return null;
    }
  }

  /** Kill servers started by a fleet start that failed part-way, so no orphan keeps running. */
  // local
  /** @caps !actors */
  function fleetKillAll<S, Q, R, K, X>(srvs: readonly ReloadSrvPid<S, Q, R, K, X>[]): boolean {
    if ((srvs === null)) {
      return true;
    } else {
      sup.exitActor(head(srvs), sym("kill"));
      return fleetKillAll(tail(srvs));
    }
  }

  /**
   * Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
   * started are killed before the error is returned.
   */
  // local
  /** @caps (!io !actors !try) */
  function fleetStartLoop<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, initVsn: string, initState: S, rem: bigint, acc: readonly ReloadSrvPid<S, Q, R, K, X>[]): res.Result<readonly ReloadSrvPid<S, Q, R, K, X>[], string> {
    if ((rem <= 0n)) {
      return res.ok(reverse(acc));
    } else {
      const __xar_m = reloadServerStart(reg, initVsn, initState);
      if (false) {
        fleetKillAll(acc);
        return res.err(e);
      }
      if (false) {
        return fleetStartLoop(reg, initVsn, initState, al_wrap((rem - 1n)), cons(srv, acc));
      }
      return null;
    }
  }

  /** Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none). */
  /** @caps (!io !actors !try) */
  export function reloadFleetStart<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, initVsn: string, initState: S, count: bigint): res.Result<readonly ReloadSrvPid<S, Q, R, K, X>[], string> {
    if ((count <= 0n)) {
      return res.err("reload-fleet-start: count must be positive");
    } else {
      return fleetStartLoop(reg, initVsn, initState, count, null);
    }
  }

  /** Stop all worker actors in a fleet. */
  /** @caps (!io !actors !try) */
  export function reloadFleetStop<S, Q, R, K, X>(workers: readonly ReloadSrvPid<S, Q, R, K, X>[], timeoutMs: bigint): boolean {
    if ((workers === null)) {
      return true;
    } else {
      reloadServerStop(head(workers), timeoutMs);
      return reloadFleetStop(tail(workers), timeoutMs);
    }
  }

  /** Pair each worker with its rollout state, preserving input order in the final report. */
  export interface FleetItem<S, Q, R, K, X> {
    readonly worker: ReloadSrvPid<S, Q, R, K, X>;
    readonly reserved: boolean;
    readonly upgrade: string;
    readonly error: string;
  }

  /** True when some pid occurs twice in the worker list. */
  // local
  function fleetDupP<S, Q, R, K, X>(workers: readonly ReloadSrvPid<S, Q, R, K, X>[]): boolean {
    if ((workers === null)) {
      return null;
    } else if (al_truthy(member(head(workers), tail(workers)))) {
      return true;
    } else {
      return fleetDupP(tail(workers));
    }
  }

  /** Reserve and query every worker before starting migration; nil status is a failure, not a skip. */
  // local
  /** @caps (!io !actors !try) */
  function fleetReserve<S, Q, R, K, X>(workers: readonly ReloadSrvPid<S, Q, R, K, X>[], owner: Pid<string>, timeout: bigint, leaseMs: bigint, probeFirst: boolean, blocked: boolean, rev: readonly FleetItem<S, Q, R, K, X>[]): readonly FleetItem<S, Q, R, K, X>[] {
    if ((workers === null)) {
      return reverse(rev);
    } else {
      const w = head(workers);
      const status = (al_truthy(blocked) ? null : reloadStatus(w, timeout));
      const reserved = (
        (!(status === null))
          ? requestSuspend(w, timeout, leaseMs, owner, al_bool((!al_truthy(probeFirst))))
          : null
      );
      const err = (al_truthy(blocked) ? "" : ((status === null) ? "worker status unavailable" : ((!al_truthy(reserved)) ? "worker reservation failed" : "")));
      const row = makeFleetitem(w, reserved, sym("not-attempted"), err);
      return fleetReserve(tail(workers), owner, timeout, leaseMs, null, (al_truthy(blocked) ? blocked : al_bool((!al_truthy(reserved)))), cons(row, rev));
    }
  }

  /** Find the first failed phase, retaining other workers' independent outcomes in the report. */
  // local
  function fleetFirstError<S, Q, R, K, X>(items: readonly FleetItem<S, Q, R, K, X>[]): string {
    if ((items === null)) {
      return "";
    } else if ((!(al_equal(fleetitemError(head(items)), "")))) {
      return fleetitemError(head(items));
    } else {
      return fleetFirstError(tail(items));
    }
  }

  /** Catch probe exceptions and verify the canary still serves the new version after the probe. */
  // local
  /** @caps (!io !actors !try) */
  function fleetProbe<S, Q, R, K, X>(w: ReloadSrvPid<S, Q, R, K, X>, target: string, timeout: bigint, probe: ((a0: ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null): string {
    const err = (
      (probe === null)
        ? ""
        : (() => {
          const tr = xaTry(
            (() => {
              return probe(w);
            })
          );
          if (al_eq(al_at(tr, 0n), sym("ok"))) {
            const __xar_m = al_at(tr, 1n);
            if (false) {
              if (al_truthy(ok)) {
                return "";
              } else {
                return "canary probe returned false";
              }
            }
            if (false) {
              return e;
            }
            return null;
          } else {
            return tryErrStr(tr);
          }
        })()
    );
    if ((!(al_equal(err, "")))) {
      return err;
    } else {
      const status = reloadStatus(w, timeout);
      if ((status === null)) {
        return "canary status unavailable";
      } else if ((!(al_eq(target, reloadstatusVersion(status))))) {
        return "canary rolled back";
      } else {
        return "";
      }
    }
  }

  /** Upgrade held workers; only the first canary is allowed to serve traffic before the decision. */
  // local
  /** @caps (!io !actors !try) */
  function fleetMigrate<S, Q, R, K, X>(items: readonly FleetItem<S, Q, R, K, X>[], owner: Pid<string>, target: string, extra: X, timeout: bigint, leaseMs: bigint, canaryMs: bigint, probeFirst: boolean, probe: ((a0: ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null, rev: readonly FleetItem<S, Q, R, K, X>[]): readonly FleetItem<S, Q, R, K, X>[] {
    if ((items === null)) {
      return reverse(rev);
    } else {
      const row = head(items);
      const w = fleetitemWorker(row);
      const __xar_m = requestUpgrade(w, target, extra, timeout, canaryMs, owner, null);
      if (false) {
        return append(reverse(cons(makeFleetitem(w, true, sym("failed"), e), rev)), tail(items));
      }
      if (false) {
        const probeErr = (al_truthy(probeFirst) ? fleetProbe(w, target, timeout, probe) : "");
        const err = (
          (al_truthy(probeFirst) &&
            (!(al_truthy(requestSuspend(w, timeout, leaseMs, owner, true)))) &&
            al_equal(probeErr, ""))
            ? "canary could not be held"
            : probeErr
        );
        const next = makeFleetitem(w, true, sym("upgraded"), err);
        if (al_equal(err, "")) {
          return fleetMigrate(tail(items), owner, target, extra, timeout, leaseMs, canaryMs, null, probe, cons(next, rev));
        } else {
          return append(reverse(cons(next, rev)), tail(items));
        }
      }
      return null;
    }
  }

  /** Ensure the held worker still belongs to this transaction when checking its version. */
  // local
  /** @caps (!io !actors !try) */
  function requestFleetStatus<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, owner: Pid<string>, timeout: bigint): ReloadStatus | null {
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvGetFleetStatus(0n, from, owner));
    }), deadlineIn(timeout));
    if ((reply === null)) {
      return null;
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvStatusReply")) {
        const st = __xar_m.status;
        return st;
      }
      return null;
    }
  }

  /** Check every held worker and reject missing status or uncommitted versions before publication. */
  // local
  /** @caps (!io !actors !try) */
  function fleetReady<S, Q, R, K, X>(items: readonly FleetItem<S, Q, R, K, X>[], owner: Pid<string>, target: string, timeout: bigint, rev: readonly FleetItem<S, Q, R, K, X>[]): readonly FleetItem<S, Q, R, K, X>[] {
    if ((items === null)) {
      return reverse(rev);
    } else {
      const row = head(items);
      const w = fleetitemWorker(row);
      const st = requestFleetStatus(w, owner, timeout);
      const err = ((st === null) ? "worker status unavailable before commit" : ((!al_truthy(reloadstatusSuspended(st))) ? "worker lost its suspension before commit" : (((!(al_eq(reloadstatusVersion(st), target))) || (!al_truthy(reloadstatusCanaryActive(st)))) ? "worker did not retain staged target version" : "")));
      return fleetReady(tail(items), owner, target, timeout, cons(makeFleetitem(w, true, fleetitemUpgrade(row), err), rev));
    }
  }

  /** Ask the worker to restore its own saved entry and state, and distinguish failure from no-op. */
  // local
  /** @caps (!io !actors !try) */
  function requestRestore<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, owner: Pid<string>, timeout: bigint): string {
    const reply = srvRpc(srv, ((from) => {
      return send(srv, SrvRestoreSnapshot(0n, from, owner));
    }), deadlineIn(timeout));
    if ((reply === null)) {
      return sym("restore-failed");
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SrvRestored")) {
        const outcome = __xar_m.outcome;
        return outcome;
      }
      return sym("restore-failed");
    }
  }

  /** Verify restore and resume independently, and report unavailable versions explicitly as nil. */
  // local
  /** @caps (!io !actors !try) */
  function fleetFinish<S, Q, R, K, X>(items: readonly FleetItem<S, Q, R, K, X>[], owner: Pid<string>, timeout: bigint, decision: string, rev: readonly FleetWorkerOutcome[]): readonly FleetWorkerOutcome[] {
    if ((items === null)) {
      return reverse(rev);
    } else {
      const row = head(items);
      const w = fleetitemWorker(row);
      const reserved = fleetitemReserved(row);
      const rollback = (
        (al_truthy(reserved) && al_eq(decision, sym("aborted")))
          ? requestRestore(w, owner, timeout)
          : sym("not-requested")
      );
      const status = reloadStatus(w, timeout);
      const version = ((status === null) ? null : reloadstatusVersion(status));
      const resumed = ((!al_truthy(reserved)) ? sym("not-requested") : (al_eq(decision, sym("unknown")) ? sym("deferred-to-lease") : (al_truthy(requestResume(w, timeout, owner, al_eq(decision, sym("committed")))) ? sym("resumed") : sym("resume-failed"))));
      const outcome = makeFleetworkeroutcome(version, fleetitemUpgrade(row), rollback, resumed, fleetitemError(row));
      return fleetFinish(tail(items), owner, timeout, decision, cons(outcome, rev));
    }
  }

  /** Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report. */
  // local
  function fleetSummary(rows: readonly FleetWorkerOutcome[], ups: bigint, backs: bigint, clean: boolean): [bigint, bigint, boolean] {
    if ((rows === null)) {
      return [ups, backs, clean];
    } else {
      const row = head(rows);
      const rb = fleetworkeroutcomeRollback(row);
      const resume = fleetworkeroutcomeResume(row);
      return fleetSummary(tail(rows), al_wrap((ups + (al_eq(fleetworkeroutcomeUpgrade(row), sym("upgraded")) ? 1n : 0n))), al_wrap((backs + ((al_eq(rb, sym("restored")) || al_eq(rb, sym("already-restored"))) ? 1n : 0n))), (
        al_truthy(clean)
          ? (
            al_bool((!(al_eq(rb, sym("restore-failed"))))) &&
            (
              al_bool((!(al_eq(resume, sym("resume-failed"))))) &&
              al_bool((!(fleetworkeroutcomeVersion(row) === null)))
            )
          )
          : null
      ));
    }
  }

  /**
   * Roll out atomically or canary-first. The fleet canary protects writes through the decision;
   * once committed, individual workers do not roll back independently. Invalid requests return Err.
   * Attempted rollouts return a report in input order. Committed and completed differ if registry
   * publication succeeded but a worker's resume could not be confirmed.
   */
  /** @caps (!io !actors !try) */
  export function reloadFleetUpgrade<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, workers: readonly ReloadSrvPid<S, Q, R, K, X>[], target: string, extra: X, strategy: string, timeoutMs: bigint, canaryMs: bigint, probe: ((a0: ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null): res.Result<FleetUpgradeReport, string> {
    if ((workers === null)) {
      return res.err("reload-fleet-upgrade: empty worker fleet");
    } else if ((!(al_eq(strategy, sym("atomic")) || al_eq(strategy, sym("canary"))))) {
      return res.err("reload-fleet-upgrade: unknown strategy");
    } else if (al_truthy(fleetDupP(workers))) {
      return res.err("reload-fleet-upgrade: duplicate worker pid");
    } else {
      const owner: Pid<string> = spawn(
        (() => {
          return sym("fleet-token");
        }),
        null
      );
      const timeout = ((timeoutMs <= 0n) ? 5000n : boundedMs(timeoutMs, 5000n));
      const leaseMs = boundedMs((30000n + ((8n + (10n * al_len(workers))) * timeout)), 86400000n);
      const canary = al_eq(strategy, sym("canary"));
      const old = reloadCurrentVersion(reg);
      const reserved = fleetReserve(workers, owner, timeout, leaseMs, canary, null, null);
      const migrated = (
        al_equal(fleetFirstError(reserved), "")
          ? fleetMigrate(reserved, owner, target, extra, timeout, leaseMs, canaryMs, canary, probe, null)
          : reserved
      );
      const ready = (
        al_equal(fleetFirstError(migrated), "")
          ? fleetReady(migrated, owner, target, timeout, null)
          : migrated
      );
      const reason = fleetFirstError(ready);
      const decision = (al_equal(reason, "") ? regCommitFleet(reg, owner, target, timeout) : sym("aborted"));
      const committed = al_eq(decision, sym("committed"));
      const rows = fleetFinish(ready, owner, timeout, decision, null);
      const [up, back, clean] = fleetSummary(rows, 0n, 0n, true);
      const err = ((!(al_equal(reason, ""))) ? reason : (al_eq(decision, sym("unknown")) ? "registry decision unconfirmed; cleanup deferred to lease" : ((!al_truthy(committed)) ? "registry rejected commit" : ((!al_truthy(clean)) ? "worker cleanup unconfirmed" : ""))));
      if ((al_truthy(committed) && al_truthy(clean))) {
        otp.genCast(reg, RegForgetFleet(owner));
      }
      regRecordAudit(reg, (al_truthy(committed) ? sym("fleet-upgrade") : sym("fleet-abort")), old, target, (al_truthy(committed) ? sym("ok") : sym("aborted")), (err + "; restored=" + al_str(back)));
      return res.ok(
        makeFleetupgradereport(
          strategy,
          target,
          up,
          back,
          committed,
          (al_truthy(committed) ? clean : null),
          err,
          rows
        )
      );
    }
  }

}

