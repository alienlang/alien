// [Alien pure view (js) | 128 fns, 22 structs | 81 effectful]
// effects: spawn=5
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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

// module acr_reload

// export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

// import result as res

// import acr_supervisor as sup

// import acr_otp as otp

/** Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact. */
class AcrReload__XaoInfo {
  constructor(format, objId, arch, flags, textLen, gdataLen, cdataLen, sha256Hex, byteLen) {
    this.format = format;
    this.objId = objId;
    this.arch = arch;
    this.flags = flags;
    this.textLen = textLen;
    this.gdataLen = gdataLen;
    this.cdataLen = cdataLen;
    this.sha256Hex = sha256Hex;
    this.byteLen = byteLen;
    Object.freeze(this);
  }
}

/** Convert a 0..15 nibble integer to its lowercase ASCII hex character code. */
// local
/** @param {bigint} n @returns {bigint} */
function acr_reload__hexNibble(n) {
  if ((n < 10n)) {
    return al_wrap((48n + n));
  } else {
    return al_wrap((87n + n));
  }
}

/** Tail-recursively encode a binary byte string into lowercase hexadecimal. */
// local
/** @param {string} raw @param {bigint} pos @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_reload__bytesToHexLoop(raw, pos, n, acc) {
  if ((pos >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = al_at(raw, pos);
    const hi = bytesByte(acr_reload__hexNibble((b >> 4n)));
    const lo = bytesByte(acr_reload__hexNibble((b & 15n)));
    return acr_reload__bytesToHexLoop(raw, al_wrap((pos + 1n)), n, cons(lo, cons(hi, acc)));
  }
}

/** Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string. */
/** @param {string} raw @returns {string} */
function acr_reload__reloadSha256Hex(raw) {
  const digest = sha256(raw);
  return acr_reload__bytesToHexLoop(digest, 0n, al_len(digest), null);
}

/** Return true when section length v is non-negative and within the 256 MiB XAO cap. */
// local
/** @param {bigint} v @returns {boolean} */
function acr_reload__xaoSecLenOk(v) {
  return (al_bool((v >= 0n)) && al_bool((v <= 268435456n)));
}

/** Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error. */
// local
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} clen @param {bigint} need @returns {bigint} */
function acr_reload__xaoBtblFieldEnd(bin, pos, n, clen, need) {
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
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} clen @returns {boolean} */
function acr_reload__xaoValidateBtbl(bin, pos, n, clen) {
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
          ? ((name < clen) ? acr_reload__xaoValidateBtbl(bin, al_wrap((pos + 8n)), n, clen) : null)
          : null
      );
    } else {
      const p1 = acr_reload__xaoBtblFieldEnd(bin, pos, n, clen, 16n);
      if ((p1 < 0n)) {
        return null;
      } else {
        const p2 = acr_reload__xaoBtblFieldEnd(bin, p1, n, clen, 1n);
        return ((p2 >= 0n) ? acr_reload__xaoValidateBtbl(bin, p2, n, clen) : null);
      }
    }
  }
}

/** Check that a CAP_CHECKED capability bitmask uses only defined capability bits. */
// local
/** @param {bigint} v @returns {boolean} */
function acr_reload__xaoCchkMaskOk(v) {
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
/** @param {string} bin @param {bigint} pos @param {bigint} end @returns {boolean} */
function acr_reload__xaoValidateCchk(bin, pos, end) {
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
            ? (
              al_truthy(acr_reload__xaoCchkMaskOk(bytesU32At(bin, vpos)))
                ? acr_reload__xaoValidateCchk(bin, npos, end)
                : null
            )
            : null
        );
      }
    }
  }
}

/** Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap. */
// local
/** @param {string} raw @param {bigint} idx @param {bigint} acc @returns {bigint} */
function acr_reload__xao7SumSections(raw, idx, acc) {
  if ((idx >= 20n)) {
    return acc;
  } else {
    const v = bytesU32At(raw, al_wrap((8n + al_wrap((idx * 4n)))));
    if ((!al_truthy(acr_reload__xaoSecLenOk(v)))) {
      return -1n;
    } else {
      return acr_reload__xao7SumSections(raw, al_wrap((idx + 1n)), al_wrap((acc + v)));
    }
  }
}

/**
 * Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
 * [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
 */
// local
/** @param {string} bin @param {bigint} pos @param {bigint} end @param {bigint} secLen @param {boolean} data @returns {boolean} */
function acr_reload__xao7DefsOk(bin, pos, end, secLen, data) {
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
                    ? acr_reload__xao7DefsOk(bin, al_wrap((al_wrap((pos + 8n)) + slen)), end, secLen, data)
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
/** @param {string} bin @param {bigint} pos @param {bigint} end @param {bigint} n @returns {bigint} */
function acr_reload__xao7SymsCount(bin, pos, end, n) {
  if ((pos === end)) {
    return n;
  } else if ((al_wrap((pos + 4n)) > end)) {
    return -1n;
  } else {
    const slen = bytesU32At(bin, pos);
    if ((slen > al_wrap((end - al_wrap((pos + 4n)))))) {
      return -1n;
    } else {
      return acr_reload__xao7SymsCount(bin, al_wrap((al_wrap((pos + 4n)) + slen)), end, al_wrap((n + 1n)));
    }
  }
}

/**
 * A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
 * offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
 */
// local
/** @param {bigint} target @param {bigint} nsyms @param {bigint[]} lens @returns {boolean} */
function acr_reload__xao7TargetOk(target, nsyms, lens) {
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
/** @param {string} bin @param {bigint} pos @param {bigint} end @param {bigint} secLen @param {bigint} mode @param {bigint} nsyms @param {bigint[]} lens @returns {boolean} */
function acr_reload__xao7RelsOk(bin, pos, end, secLen, mode, nsyms, lens) {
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
                  al_truthy(acr_reload__xao7TargetOk(bytesU32At(bin, al_wrap((pos + 4n))), nsyms, lens))
                    ? acr_reload__xao7RelsOk(bin, al_wrap((pos + 8n)), end, secLen, mode, nsyms, lens)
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
/** @param {string} bin @param {bigint} pos @param {bigint} end @param {bigint} clen @returns {boolean} */
function acr_reload__xao7ExportsOk(bin, pos, end, clen) {
  if ((pos === end)) {
    return true;
  } else if ((al_wrap((pos + 4n)) > end)) {
    return null;
  } else {
    const slen = bytesU32At(bin, pos);
    if ((slen > al_wrap((end - al_wrap((pos + 4n)))))) {
      return null;
    } else {
      const p1 = acr_reload__xaoBtblFieldEnd(bin, al_wrap((al_wrap((pos + 4n)) + slen)), end, clen, 16n);
      const p2 = ((p1 < 0n) ? -1n : acr_reload__xaoBtblFieldEnd(bin, p1, end, clen, 8n));
      return (
        (p2 >= 0n)
          ? (
            (al_wrap((p2 + 4n)) <= end)
              ? acr_reload__xao7ExportsOk(bin, al_wrap((p2 + 4n)), end, clen)
              : null
          )
          : null
      );
    }
  }
}

/** Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end). */
// local
/** @param {string} bin @param {bigint} pos @param {bigint} end @returns {boolean} */
function acr_reload__xao7U64mapOk(bin, pos, end) {
  if ((pos === end)) {
    return true;
  } else if ((al_wrap((pos + 12n)) > end)) {
    return null;
  } else {
    const slen = bytesU32At(bin, pos);
    return (
      (slen <= al_wrap((end - al_wrap((pos + 12n)))))
        ? acr_reload__xao7U64mapOk(bin, al_wrap((al_wrap((pos + 12n)) + slen)), end)
        : null
    );
  }
}

/**
 * Validate the internal framing the linker parses after decoding: definition tables, relocation
 * tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
 */
// local
/** @param {string} raw @param {bigint[]} pos @param {bigint[]} lens @param {boolean} isA64 @returns {boolean} */
function acr_reload__xao7TablesOk(raw, pos, lens, isA64) {
  const nsyms = acr_reload__xao7SymsCount(raw, al_at(pos, 12n), al_at(pos, 13n), 0n);
  return (
    al_truthy(acr_reload__xao7DefsOk(raw, al_at(pos, 6n), al_at(pos, 7n), al_at(lens, 0n), null))
      ? (
        al_truthy(acr_reload__xao7DefsOk(raw, al_at(pos, 7n), al_at(pos, 8n), al_at(lens, 1n), true))
          ? (
            al_truthy(acr_reload__xao7DefsOk(raw, al_at(pos, 8n), al_at(pos, 9n), al_at(lens, 2n), true))
              ? (
                al_truthy(acr_reload__xao7DefsOk(raw, al_at(pos, 9n), al_at(pos, 10n), al_at(lens, 3n), true))
                  ? (
                    al_truthy(acr_reload__xao7DefsOk(raw, al_at(pos, 14n), al_at(pos, 15n), al_at(lens, 3n), true))
                      ? (
                        (nsyms >= 0n)
                          ? (
                            al_truthy(acr_reload__xao7RelsOk(raw, al_at(pos, 10n), al_at(pos, 11n), al_at(lens, 0n), (al_truthy(isA64) ? 2n : 1n), nsyms, lens))
                              ? (
                                al_truthy(acr_reload__xao7RelsOk(raw, al_at(pos, 11n), al_at(pos, 12n), al_at(lens, 3n), 0n, nsyms, lens))
                                  ? (
                                    al_truthy(acr_reload__xao7ExportsOk(raw, al_at(pos, 13n), al_at(pos, 14n), al_at(lens, 3n)))
                                      ? (
                                        al_truthy(acr_reload__xao7U64mapOk(raw, al_at(pos, 15n), al_at(pos, 16n)))
                                          ? (
                                            al_truthy(acr_reload__xao7U64mapOk(raw, al_at(pos, 16n), al_at(pos, 17n)))
                                              ? acr_reload__xao7U64mapOk(raw, al_at(pos, 17n), al_at(pos, 18n))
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
/** @param {string} raw @param {bigint} idx @param {bigint} p @param {readonly bigint[]} acc @returns {bigint[]} */
function acr_reload__xao7Positions(raw, idx, p, acc) {
  if ((idx > 20n)) {
    return [...reverse(acc)];
  } else {
    return acr_reload__xao7Positions(raw, al_wrap((idx + 1n)), ((idx < 20n) ? al_wrap((p + bytesU32At(raw, al_wrap((8n + al_wrap((idx * 4n))))))) : p), cons(p, acc));
  }
}

/** Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules. */
// local
/** @param {string} raw @param {string} actualSha @param {(string | null)} expectedArch @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__validateXao7Bytes(raw, actualSha, expectedArch) {
  const n = al_len(raw);
  if ((n < 92n)) {
    return res.err("xao7: truncated header (< 92 bytes)");
  } else {
    const flags = bytesU32At(raw, 4n);
    const isA64 = al_bool((!((flags & 16n) === 0n)));
    const arch = (al_truthy(isA64) ? sym("aarch64") : sym("x86-64"));
    const secSum = acr_reload__xao7SumSections(raw, 0n, 0n);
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
      const pos = acr_reload__xao7Positions(raw, 0n, 92n, null);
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
      } else if ((!(al_truthy(acr_reload__xaoValidateCchk(raw, pCc, pBt))))) {
        return res.err("xao7: malformed cchk capability section");
      } else if ((!(al_truthy(acr_reload__xaoValidateBtbl(raw, pBt, n, lCb))))) {
        return res.err("xao7: malformed btbl section");
      } else if ((!(al_truthy(acr_reload__xao7TablesOk(raw, pos, [...[lTb, lGb, lMb, lCb]], isA64))))) {
        return res.err("xao7: malformed definition, relocation, symbol, export or table section");
      } else if (((!(expectedArch === null)) && (!(al_eq(arch, expectedArch))))) {
        return res.err(("xao7: arch mismatch (got " + al_str(arch) + ", expected " + al_str(expectedArch) + ")"));
      } else {
        return res.ok(
          acr_reload__makeXaoinfo(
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
/** @param {string} s @param {bigint} pos @param {bigint} end @returns {boolean} */
function acr_reload__hexCharsOk(s, pos, end) {
  if ((pos >= end)) {
    return true;
  } else {
    const c = al_at(s, pos);
    if ((((c >= 48n) && (c <= 57n)) || ((c >= 97n) && (c <= 102n)) || ((c >= 65n) && (c <= 70n)))) {
      return acr_reload__hexCharsOk(s, al_wrap((pos + 1n)), end);
    } else {
      return null;
    }
  }
}

/** Parse a decimal bounded by cap, checking each digit before multiplying. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} acc @param {bigint} cap @returns {bigint} */
function acr_reload__parseNonnegDec(s, pos, acc, cap) {
  if ((pos === al_len(s))) {
    return acc;
  } else {
    const d = al_wrap((al_at(s, pos) - 48n));
    if (((d < 0n) || (d > 9n) || (d > cap) || (acc > al_div(al_wrap((cap - d)), 10n)))) {
      return -1n;
    } else {
      return acr_reload__parseNonnegDec(s, al_wrap((pos + 1n)), al_wrap((al_wrap((acc * 10n)) + d)), cap);
    }
  }
}

/** Match the linker's horizontal whitespace when tokenizing directives. */
// local
/** @param {bigint} c @returns {boolean} */
function acr_reload__xaoSpace(c) {
  return (al_bool((c === 32n)) || (al_bool((c === 9n)) || al_bool((c === 13n))));
}

/** Walk to the next whitespace/non-whitespace transition within a line. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {boolean} space @returns {bigint} */
function acr_reload__xaoTokenEnd(s, i, end, space) {
  if (((i >= end) || (!(al_eq(acr_reload__xaoSpace(al_at(s, i)), space))))) {
    return i;
  } else {
    return acr_reload__xaoTokenEnd(s, al_wrap((i + 1n)), end, space);
  }
}

/** Read up to the largest legal directive arity, using an extra token to detect overflow. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} left @param {readonly string[]} rev @returns {readonly string[]} */
function acr_reload__xaoTokens(s, i, end, left, rev) {
  const start = acr_reload__xaoTokenEnd(s, i, end, true);
  if (((start === end) || (left === 0n))) {
    return reverse(rev);
  } else {
    const stop = acr_reload__xaoTokenEnd(s, start, end, null);
    return acr_reload__xaoTokens(s, stop, end, al_wrap((left - 1n)), cons(al_sub(s, start, stop), rev));
  }
}

/** Keep section lengths and definition/relocation bounds for final cross-checks. */
class AcrReload__Xao1Bound {
  constructor(section, offset, width, arch, reference) {
    this.section = section;
    this.offset = offset;
    this.width = width;
    this.arch = arch;
    this.reference = reference;
    Object.freeze(this);
  }
}

/** Accept the same name escapes as the linker without allocating a decoded name. */
// local
/** @param {string} s @param {bigint} pos @returns {boolean} */
function acr_reload__xao1NameOk(s, pos) {
  if ((pos === al_len(s))) {
    return true;
  } else if ((!(al_at(s, pos) === 92n))) {
    return acr_reload__xao1NameOk(s, al_wrap((pos + 1n)));
  } else if (al_equal(s, "\\e")) {
    return true;
  } else if ((al_wrap((pos + 1n)) >= al_len(s))) {
    return null;
  } else {
    const c = al_at(s, al_wrap((pos + 1n)));
    return (
      ((c === 92n) || (c === 115n) || (c === 116n) || (c === 110n) || (c === 114n))
        ? acr_reload__xao1NameOk(s, al_wrap((pos + 2n)))
        : null
    );
  }
}

/** Classify section offsets so definitions and relocations are checked after scanning. */
// local
/** @param {string} tag @param {string} a @param {string} b @returns {(AcrReload__Xao1Bound | null)} */
function acr_reload__xao1Bound(tag, a, b) {
  if ((al_equal(tag, "TEXT_DEF") ||
    al_equal(tag, "GDATA_DEF") ||
    al_equal(tag, "CDATA_DEF") ||
    al_equal(tag, "MDATA_DEF"))) {
    if (al_truthy(acr_reload__xao1NameOk(a, 0n))) {
      return acr_reload__makeXao1bound(
        (al_sub(tag, 0n, al_wrap((al_len(tag) - 3n))) + "HEX"),
        acr_reload__parseNonnegDec(b, 0n, 0n, 268435456n),
        0n,
        null,
        null
      );
    } else {
      return null;
    }
  } else if (al_equal(tag, "CDATA_REL64")) {
    if (al_truthy(acr_reload__xao1NameOk(b, 0n))) {
      return acr_reload__makeXao1bound(
        "CDATA_HEX",
        acr_reload__parseNonnegDec(a, 0n, 0n, 268435456n),
        8n,
        null,
        null
      );
    } else {
      return null;
    }
  } else if (al_equal(tag, "TEXT_REL32")) {
    if (al_truthy(acr_reload__xao1NameOk(b, 0n))) {
      return acr_reload__makeXao1bound(
        "TEXT_HEX",
        acr_reload__parseNonnegDec(a, 0n, 0n, 268435456n),
        4n,
        sym("x86-64"),
        null
      );
    } else {
      return null;
    }
  } else if ((al_equal(tag, "TEXT_REL_A64_CALL26") ||
    al_equal(tag, "TEXT_REL_A64_JUMP26") ||
    al_equal(tag, "TEXT_REL_A64_ADR21") ||
    al_equal(tag, "TEXT_REL_A64_ABS64"))) {
    const off = acr_reload__parseNonnegDec(a, 0n, 0n, 268435456n);
    const abs64 = al_equal(tag, "TEXT_REL_A64_ABS64");
    if ((al_truthy(acr_reload__xao1NameOk(b, 0n)) && (al_truthy(abs64) || ((off & 3n) === 0n)))) {
      return acr_reload__makeXao1bound("TEXT_HEX", off, (al_truthy(abs64) ? 8n : 4n), sym("aarch64"), null);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Reject unknown directives, bad arities, and invalid numeric metadata arguments. */
// local
/** @param {string} tag @param {bigint} n @param {string} a @param {string} b @param {readonly string[]} args @returns {boolean} */
function acr_reload__xao1MetadataOk(tag, n, a, b, args) {
  if (al_equal(tag, "INIT")) {
    return al_bool((n <= 1n));
  } else if (al_equal(tag, "BTBL")) {
    return (
      (n === 2n)
        ? (al_truthy(acr_reload__xao1NameOk(a, 0n)) ? acr_reload__xao1NameOk(b, 0n) : null)
        : null
    );
  } else if (al_equal(tag, "EXPORT")) {
    return (
      (n === 4n)
        ? (
          al_truthy(acr_reload__xao1NameOk(a, 0n))
            ? (
              al_truthy(acr_reload__xao1NameOk(b, 0n))
                ? (
                  al_truthy(acr_reload__xao1NameOk(nth(2n, args), 0n))
                    ? al_bool((acr_reload__parseNonnegDec(nth(3n, args), 0n, 0n, 1000000000000000n) >= 0n))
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
          al_truthy(acr_reload__xao1NameOk(a, 0n))
            ? (() => {
              const v = acr_reload__parseNonnegDec(b, 0n, 0n, 1152921504606846975n);
              return ((v >= 0n) ? ((!(al_equal(tag, "CAP_CHECKED"))) ? true : acr_reload__xaoCchkMaskOk(v)) : null);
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
/** @param {string} name @param {ReadonlyMap<string, bigint>} sizes @returns {bigint} */
function acr_reload__xao1RefOffset(name, sizes) {
  if (al_truthy(stringEqAt(name, 0n, "@cdata+"))) {
    if ((al_len(name) === 7n)) {
      return -1n;
    } else {
      return acr_reload__parseNonnegDec(name, 7n, 0n, 268435456n);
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
/** @param {string} tag @param {string} a @returns {(string | null)} */
function acr_reload__xao1OnceKey(tag, a) {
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
/** @param {ReadonlyMap<string, bigint>} sizes @param {(string | null)} key @returns {ReadonlyMap<string, bigint>} */
function acr_reload__xao1Mark(sizes, key) {
  if ((key === null)) {
    return sizes;
  } else {
    return mapPut(sizes, key, 1n);
  }
}

/** Check deferred section offset bounds and relocation/architecture consistency. */
// local
/** @param {readonly AcrReload__Xao1Bound[]} bounds @param {ReadonlyMap<string, bigint>} sizes @param {string} arch @returns {boolean} */
function acr_reload__xao1BoundsOk(bounds, sizes, arch) {
  if ((bounds === null)) {
    return true;
  } else {
    const b = head(bounds);
    const sec = acr_reload__xao1boundSection(b);
    const size = al_map_get_or(sizes, sec, 0n);
    const ref = acr_reload__xao1boundReference(b);
    const off = ((ref === null) ? acr_reload__xao1boundOffset(b) : acr_reload__xao1RefOffset(ref, sizes));
    const kind = acr_reload__xao1boundArch(b);
    return (
      ((off === -2n) ||
        ((off >= 0n) &&
          (al_wrap((off + acr_reload__xao1boundWidth(b))) <= size) &&
          ((size > 0n) || al_equal(sec, "TEXT_HEX"))))
        ? (
          ((kind === null) || al_eq(kind, arch))
            ? acr_reload__xao1BoundsOk(tail(bounds), sizes, arch)
            : null
        )
        : null
    );
  }
}

/** Compare decoded byte counts to declarations, allowing omitted empty data sections. */
// local
/** @param {ReadonlyMap<string, bigint>} sizes @param {string} decl @param {string} hex @returns {boolean} */
function acr_reload__xao1SectionOk(sizes, decl, hex) {
  return al_bool((al_map_get_or(sizes, decl, al_map_get_or(sizes, hex, 0n)) === al_map_get_or(sizes, hex, 0n)));
}

/** Scan XAO1 directives through EOF, rejecting any non-whitespace after END. */
// local
/** @param {string} raw @param {bigint} pos @param {string} id @param {(string | null)} arch @param {ReadonlyMap<string, bigint>} sizes @param {readonly AcrReload__Xao1Bound[]} bounds @param {boolean} done @param {string} sha @param {(string | null)} expected @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__scanXao1Lines(raw, pos, id, arch, sizes, bounds, done, sha, expected) {
  const n = al_len(raw);
  if ((pos >= n)) {
    const target = ((arch === null) ? sym("x86-64") : arch);
    const text = al_map_get_or(sizes, "TEXT_HEX", -1n);
    const ute = al_map_get_or(sizes, "USER_TEXT_END", 0n);
    if ((!al_truthy(done))) {
      return res.err("xao1: missing END terminator");
    } else if (((text < 0n) ||
      (!sizes.has("TEXT_LEN")) ||
      (!(al_truthy(acr_reload__xao1SectionOk(sizes, "TEXT_LEN", "TEXT_HEX")))) ||
      (!(al_truthy(acr_reload__xao1SectionOk(sizes, "GDATA_LEN", "GDATA_HEX")))) ||
      (!(al_truthy(acr_reload__xao1SectionOk(sizes, "MDATA_LEN", "MDATA_HEX")))) ||
      (!(al_truthy(acr_reload__xao1SectionOk(sizes, "CDATA_LEN", "CDATA_HEX")))))) {
      return res.err("xao1: section length mismatch");
    } else if (((ute > text) ||
      (al_eq(target, sym("aarch64")) && ((!((text & 3n) === 0n)) || (!((ute & 3n) === 0n)))))) {
      return res.err("xao1: invalid text alignment or USER_TEXT_END");
    } else if ((!(al_truthy(acr_reload__xao1BoundsOk(bounds, sizes, target))))) {
      return res.err("xao1: invalid section offset");
    } else if (((!(expected === null)) && (!(al_eq(target, expected))))) {
      return res.err("xao1: arch mismatch");
    } else {
      return res.ok(
        acr_reload__makeXaoinfo(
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
    const tokens = acr_reload__xaoTokens(raw, pos, end, 6n, null);
    if ((tokens === null)) {
      return acr_reload__scanXao1Lines(raw, next, id, arch, sizes, bounds, done, sha, expected);
    } else {
      const tag = head(tokens);
      const args = tail(tokens);
      const argc = al_len(args);
      const a = ((args === null) ? "" : head(args));
      const b = ((argc < 2n) ? "" : nth(1n, args));
      if (al_truthy(done)) {
        return res.err("xao1: trailing tokens after END");
      } else if ((al_equal(tag, "END") && (argc === 0n))) {
        return acr_reload__scanXao1Lines(raw, next, id, arch, sizes, bounds, true, sha, expected);
      } else if (al_equal(tag, "ARCH")) {
        if ((al_truthy(arch) || (!(argc === 1n)))) {
          return res.err("xao1: duplicate or malformed ARCH");
        } else if (al_equal(a, "aarch64")) {
          return acr_reload__scanXao1Lines(raw, next, id, sym("aarch64"), sizes, bounds, null, sha, expected);
        } else if (al_equal(a, "x86_64")) {
          return acr_reload__scanXao1Lines(raw, next, id, sym("x86-64"), sizes, bounds, null, sha, expected);
        } else {
          return res.err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)");
        }
      } else if ((al_equal(tag, "TEXT_LEN") ||
        al_equal(tag, "GDATA_LEN") ||
        al_equal(tag, "CDATA_LEN") ||
        al_equal(tag, "MDATA_LEN") ||
        al_equal(tag, "USER_TEXT_END"))) {
        const v = acr_reload__parseNonnegDec(a, 0n, 0n, 268435456n);
        if ((sizes.has(tag) || (!(argc === 1n)) || (v < 0n))) {
          return res.err(("xao1: duplicate or invalid " + tag));
        } else {
          return acr_reload__scanXao1Lines(raw, next, id, arch, mapPut(sizes, tag, v), bounds, null, sha, expected);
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
          (!(al_truthy(acr_reload__hexCharsOk(a, 0n, h)))))) {
          return res.err(("xao1: duplicate or invalid " + tag));
        } else {
          return acr_reload__scanXao1Lines(raw, next, id, arch, mapPut(sizes, tag, (h >> 1n)), bounds, null, sha, expected);
        }
      } else {
        const bound = ((argc === 2n) ? acr_reload__xao1Bound(tag, a, b) : null);
        const once = acr_reload__xao1OnceKey(tag, a);
        if (((!(once === null)) && sizes.has(once))) {
          return res.err(("xao1: duplicate " + tag + " " + a));
        } else if (al_truthy(bound)) {
          const table = (
            al_equal(tag, "CDATA_DEF")
              ? mapPut(sizes, ("CDATA_DEF:" + a), acr_reload__xao1boundOffset(bound))
              : sizes
          );
          return acr_reload__scanXao1Lines(raw, next, id, arch, acr_reload__xao1Mark(table, once), cons(bound, bounds), null, sha, expected);
        } else if (al_truthy(acr_reload__xao1MetadataOk(tag, argc, a, b, args))) {
          const export_ = al_equal(tag, "EXPORT");
          const checked = (
            (al_truthy(export_) || al_equal(tag, "BTBL"))
              ? cons(
                acr_reload__makeXao1bound("CDATA_HEX", 0n, 16n, null, (al_truthy(export_) ? b : a)),
                cons(
                  acr_reload__makeXao1bound(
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
          return acr_reload__scanXao1Lines(raw, next, id, arch, acr_reload__xao1Mark(sizes, once), checked, null, sha, expected);
        } else {
          return res.err(("xao1: unknown or malformed directive " + tag));
        }
      }
    }
  }
}

/** Validate an XAO1 manifest without decoding or loading executable sections. */
// local
/** @param {string} raw @param {string} sha @param {(string | null)} expectedArch @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__validateXao1Bytes(raw, sha, expectedArch) {
  const nl = stringFind(raw, "\n", 0n);
  const header = ((nl < 0n) ? null : acr_reload__xaoTokens(raw, 0n, nl, 3n, null));
  const sizes = new Map();
  if (((al_len(header) === 2n) && al_equal(head(header), "XAO1"))) {
    return acr_reload__scanXao1Lines(raw, al_wrap((nl + 1n)), nth(1n, header), null, sizes, null, null, sha, expectedArch);
  } else {
    return res.err("xao1: malformed header");
  }
}

/** Verify an XAO manifest against a required SHA-256 digest and optional target architecture. */
/** @param {string} raw @param {(string | null)} expectedSha256 @param {(string | null)} expectedArch @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__reloadValidateXaoBytes(raw, expectedSha256, expectedArch) {
  if (((expectedSha256 === null) || (al_len(expectedSha256) === 0n))) {
    return res.err("xao: expected sha256 is required");
  } else {
    const actualSha = acr_reload__reloadSha256Hex(raw);
    if ((!(al_equal(actualSha, expectedSha256)))) {
      return res.err("xao: sha256 mismatch");
    } else if (al_truthy(stringEqAt(raw, 0n, "XAO7"))) {
      return acr_reload__validateXao7Bytes(raw, actualSha, expectedArch);
    } else if (al_truthy(stringEqAt(raw, 0n, "XAO1"))) {
      return acr_reload__validateXao1Bytes(raw, actualSha, expectedArch);
    } else {
      return res.err("xao: unrecognized magic (expected XAO7 or XAO1)");
    }
  }
}

/**
 * Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
 * the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
 */
/** @param {string} path @param {(string | null)} expectedSha256 @param {(string | null)} expectedArch @caps (!fs-ro !try) @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__reloadValidateXaoFile(path, expectedSha256, expectedArch) {
  if (((expectedSha256 === null) || (al_len(expectedSha256) === 0n))) {
    return res.err("xao: expected sha256 is required");
  } else {
    const r = xaTry(
      (() => {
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
      return acr_reload__reloadValidateXaoBytes(al_at(r, 1n), expectedSha256, expectedArch);
    } else {
      return res.err(("xao: expected a readable regular file of 1 to 67108864 bytes: " + path));
    }
  }
}

/** Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes. */
/** @param {string} objId @param {string} arch @param {string} textBytes @param {string} gdataBytes @param {string} cdataBytes @returns {string} */
function acr_reload__reloadBuildXao7Bytes(objId, arch, textBytes, gdataBytes, cdataBytes) {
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
/** @template S, Q, R, K, X */
class AcrReload__VersionSpecE {
  constructor(version, handleCall, handleCast, codeChange, rollbackFn, healthCheck, metadata, xaoInfo) {
    this.version = version;
    this.handleCall = handleCall;
    this.handleCast = handleCast;
    this.codeChange = codeChange;
    this.rollbackFn = rollbackFn;
    this.healthCheck = healthCheck;
    this.metadata = metadata;
    this.xaoInfo = xaoInfo;
    Object.freeze(this);
  }
}

/**
 * Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
 * only this instantiation pays for dynamic invocation.
 */
/** @template S, Q, R, K, X @typedef {AcrReload__VersionSpecE<S, Q, R, K, X>} AcrReload__VersionSpec */

/** Stable accessor name for the version symbol at any effect instantiation. */
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps !e @returns {string} */
function acr_reload__versionspecVersion(spec) {
  return acr_reload__versionspeceVersion(spec);
}

/** Stable accessor name for the release metadata at any effect instantiation. */
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps !e @returns {ReadonlyMap<string, string>} */
function acr_reload__versionspecMetadata(spec) {
  return acr_reload__versionspeceMetadata(spec);
}

/** Stable accessor name for the attached artifact record at any effect instantiation. */
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps !e @returns {(AcrReload__XaoInfo | null)} */
function acr_reload__versionspecXaoInfo(spec) {
  return acr_reload__versionspeceXaoInfo(spec);
}

/** Convenience constructor for a VersionSpecE without an attached XAO artifact. */
/** @template S, Q, R, K, X @param {string} version @param {((a0: S, a1: Q) => [S, R])} handleCall @param {((a0: S, a1: K) => S)} handleCast @param {((a0: string, a1: S, a2: X) => res.Result<S, string>)} codeChange @param {(((a0: string, a1: string, a2: S) => S) | null)} rollbackFn @param {(((a0: S) => res.Result<boolean, string>) | null)} healthCheck @param {ReadonlyMap<string, string>} metadata @caps !e @returns {AcrReload__VersionSpecE<S, Q, R, K, X>} */
function acr_reload__makeVersionSpec(version, handleCall, handleCast, codeChange, rollbackFn, healthCheck, metadata) {
  return acr_reload__makeVersionspece(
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
class AcrReload__ReloadAuditEntry {
  constructor(seq, timestampNs, action, fromVsn, toVsn, outcome, detail) {
    this.seq = seq;
    this.timestampNs = timestampNs;
    this.action = action;
    this.fromVsn = fromVsn;
    this.toVsn = toVsn;
    this.outcome = outcome;
    this.detail = detail;
    Object.freeze(this);
  }
}

/** Point-in-time status snapshot returned by reload-status. */
class AcrReload__ReloadStatus {
  constructor(version, suspended, queuedCount, upgradeCount, downgradeCount, rollbackCount, canaryActive, lastError, shadowDivergences) {
    this.version = version;
    this.suspended = suspended;
    this.queuedCount = queuedCount;
    this.upgradeCount = upgradeCount;
    this.downgradeCount = downgradeCount;
    this.rollbackCount = rollbackCount;
    this.canaryActive = canaryActive;
    this.lastError = lastError;
    this.shadowDivergences = shadowDivergences;
    Object.freeze(this);
  }
}

/** Per-worker result in input order, including unconfirmed status/restore/resume. */
class AcrReload__FleetWorkerOutcome {
  constructor(version, upgrade, rollback, resume, error) {
    this.version = version;
    this.upgrade = upgrade;
    this.rollback = rollback;
    this.resume = resume;
    this.error = error;
    Object.freeze(this);
  }
}

/** Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout. */
class AcrReload__FleetUpgradeReport {
  constructor(strategy, targetVsn, upgradedCount, rolledBackCount, committed, completed, error, workers) {
    this.strategy = strategy;
    this.targetVsn = targetVsn;
    this.upgradedCount = upgradedCount;
    this.rolledBackCount = rolledBackCount;
    this.committed = committed;
    this.completed = completed;
    this.error = error;
    this.workers = workers;
    Object.freeze(this);
  }
}

/** Format a caught xa-try error vector into a human-readable error string. */
// local
/** @template A @param {A} r @returns {string} */
function acr_reload__tryErrStr(r) {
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
/** @template R @typedef {{ tag: "AcrReload__SrvCallReply", ref: bigint, val: R } | { tag: "AcrReload__SrvCallFailed", ref: bigint, reason: string } | { tag: "AcrReload__SrvUpgradeReply", ref: bigint, res: res.Result<string, string> } | { tag: "AcrReload__SrvBoolReply", ref: bigint, ok: boolean } | { tag: "AcrReload__SrvStatusReply", ref: bigint, status: AcrReload__ReloadStatus } | { tag: "AcrReload__SrvRestored", ref: bigint, outcome: string } | { tag: "AcrReload__SrvStopped", ref: bigint } | { tag: "AcrReload__SrvRpcDone", proxy: Pid<string>, reply: (AcrReload__ReloadSrvReply<R> | null) }} AcrReload__ReloadSrvReply */
/** @param {bigint} ref @param {R} val @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvCallReply(ref, val) { return { tag: "AcrReload__SrvCallReply", ref, val }; }
/** @param {bigint} ref @param {string} reason @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvCallFailed(ref, reason) { return { tag: "AcrReload__SrvCallFailed", ref, reason }; }
/** @param {bigint} ref @param {res.Result<string, string>} res @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvUpgradeReply(ref, res) { return { tag: "AcrReload__SrvUpgradeReply", ref, res }; }
/** @param {bigint} ref @param {boolean} ok @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvBoolReply(ref, ok) { return { tag: "AcrReload__SrvBoolReply", ref, ok }; }
/** @param {bigint} ref @param {AcrReload__ReloadStatus} status @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvStatusReply(ref, status) { return { tag: "AcrReload__SrvStatusReply", ref, status }; }
/** @param {bigint} ref @param {string} outcome @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvRestored(ref, outcome) { return { tag: "AcrReload__SrvRestored", ref, outcome }; }
/** @param {bigint} ref @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvStopped(ref) { return { tag: "AcrReload__SrvStopped", ref }; }
/** @param {Pid<string>} proxy @param {(AcrReload__ReloadSrvReply<R> | null)} reply @template R @returns {AcrReload__ReloadSrvReply<R>} */
function AcrReload__SrvRpcDone(proxy, reply) { return { tag: "AcrReload__SrvRpcDone", proxy, reply }; }

/**
 * A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
 * only by the server itself, when an operation could not be forwarded and no user code ran.
 */
/** @template S, R @typedef {{ tag: "AcrReload__WorkCall", state: S, reply: R } | { tag: "AcrReload__WorkState", state: S } | { tag: "AcrReload__WorkHealth" } | { tag: "AcrReload__WorkRefused", reason: string }} AcrReload__WorkValue */
/** @param {S} state @param {R} reply @template S, R @returns {AcrReload__WorkValue<S, R>} */
function AcrReload__WorkCall(state, reply) { return { tag: "AcrReload__WorkCall", state, reply }; }
/** @param {S} state @template S, R @returns {AcrReload__WorkValue<S, R>} */
function AcrReload__WorkState(state) { return { tag: "AcrReload__WorkState", state }; }
/** @template S, R @returns {AcrReload__WorkValue<S, R>} */
function AcrReload__WorkHealth() { return { tag: "AcrReload__WorkHealth" }; }
/** @param {string} reason @template S, R @returns {AcrReload__WorkValue<S, R>} */
function AcrReload__WorkRefused(reason) { return { tag: "AcrReload__WorkRefused", reason }; }

/** Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late. */
/** @template S, Q, R, K, X @typedef {{ tag: "AcrReload__SrvCall", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, req: Q } | { tag: "AcrReload__SrvCast", msg: K } | { tag: "AcrReload__SrvUpgrade", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, targetVsn: string, extra: X, deadline: bigint, canaryMs: bigint, owner: (Pid<string> | null), downgrade: boolean } | { tag: "AcrReload__SrvSuspend", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, deadline: bigint, lease: bigint, owner: (Pid<string> | null), hold: boolean } | { tag: "AcrReload__SrvResume", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, owner: (Pid<string> | null), commit: boolean } | { tag: "AcrReload__SrvRestoreSnapshot", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, owner: Pid<string> } | { tag: "AcrReload__SrvGetStatus", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>> } | { tag: "AcrReload__SrvGetFleetStatus", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, owner: Pid<string> } | { tag: "AcrReload__SrvStop", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>> } | { tag: "AcrReload__SrvDrain" } | { tag: "AcrReload__SrvWorkStarted", ref: bigint, worker: Pid<string> } | { tag: "AcrReload__SrvWorkDone", ref: bigint, outcome: res.Result<AcrReload__WorkValue<S, R>, string> }} AcrReload__ReloadSrvMsg */
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {Q} req @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvCall(ref, from, req) { return { tag: "AcrReload__SrvCall", ref, from, req }; }
/** @param {K} msg @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvCast(msg) { return { tag: "AcrReload__SrvCast", msg }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {string} targetVsn @param {X} extra @param {bigint} deadline @param {bigint} canaryMs @param {(Pid<string> | null)} owner @param {boolean} downgrade @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvUpgrade(ref, from, targetVsn, extra, deadline, canaryMs, owner, downgrade) { return { tag: "AcrReload__SrvUpgrade", ref, from, targetVsn, extra, deadline, canaryMs, owner, downgrade }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {bigint} deadline @param {bigint} lease @param {(Pid<string> | null)} owner @param {boolean} hold @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvSuspend(ref, from, deadline, lease, owner, hold) { return { tag: "AcrReload__SrvSuspend", ref, from, deadline, lease, owner, hold }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {(Pid<string> | null)} owner @param {boolean} commit @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvResume(ref, from, owner, commit) { return { tag: "AcrReload__SrvResume", ref, from, owner, commit }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {Pid<string>} owner @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvRestoreSnapshot(ref, from, owner) { return { tag: "AcrReload__SrvRestoreSnapshot", ref, from, owner }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvGetStatus(ref, from) { return { tag: "AcrReload__SrvGetStatus", ref, from }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {Pid<string>} owner @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvGetFleetStatus(ref, from, owner) { return { tag: "AcrReload__SrvGetFleetStatus", ref, from, owner }; }
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvStop(ref, from) { return { tag: "AcrReload__SrvStop", ref, from }; }
/** @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvDrain() { return { tag: "AcrReload__SrvDrain" }; }
/** @param {bigint} ref @param {Pid<string>} worker @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvWorkStarted(ref, worker) { return { tag: "AcrReload__SrvWorkStarted", ref, worker }; }
/** @param {bigint} ref @param {res.Result<AcrReload__WorkValue<S, R>, string>} outcome @template S, Q, R, K, X @returns {AcrReload__ReloadSrvMsg<S, Q, R, K, X>} */
function AcrReload__SrvWorkDone(ref, outcome) { return { tag: "AcrReload__SrvWorkDone", ref, outcome }; }

/** Typed address for servers carrying the same behavior schema. */
/** @template S, Q, R, K, X @typedef {Pid<AcrReload__ReloadSrvMsg<S, Q, R, K, X>>} AcrReload__ReloadSrvPid */

/** Serializable behavior invocation, executed only inside an isolated worker. */
/** @template S, Q, K, X @typedef {{ tag: "AcrReload__DoCall", state: S, req: Q } | { tag: "AcrReload__DoCast", state: S, msg: K } | { tag: "AcrReload__DoChange", oldVsn: string, state: S, extra: X } | { tag: "AcrReload__DoHealth", state: S } | { tag: "AcrReload__DoRollback", failedVsn: string, oldVsn: string, liveState: S }} AcrReload__WorkOp */
/** @param {S} state @param {Q} req @template S, Q, K, X @returns {AcrReload__WorkOp<S, Q, K, X>} */
function AcrReload__DoCall(state, req) { return { tag: "AcrReload__DoCall", state, req }; }
/** @param {S} state @param {K} msg @template S, Q, K, X @returns {AcrReload__WorkOp<S, Q, K, X>} */
function AcrReload__DoCast(state, msg) { return { tag: "AcrReload__DoCast", state, msg }; }
/** @param {string} oldVsn @param {S} state @param {X} extra @template S, Q, K, X @returns {AcrReload__WorkOp<S, Q, K, X>} */
function AcrReload__DoChange(oldVsn, state, extra) { return { tag: "AcrReload__DoChange", oldVsn, state, extra }; }
/** @param {S} state @template S, Q, K, X @returns {AcrReload__WorkOp<S, Q, K, X>} */
function AcrReload__DoHealth(state) { return { tag: "AcrReload__DoHealth", state }; }
/** @param {string} failedVsn @param {string} oldVsn @param {S} liveState @template S, Q, K, X @returns {AcrReload__WorkOp<S, Q, K, X>} */
function AcrReload__DoRollback(failedVsn, oldVsn, liveState) { return { tag: "AcrReload__DoRollback", failedVsn, oldVsn, liveState }; }

/** A module actor owns the closures but never executes application code itself. */
/** @template S, Q, R, K, X @typedef {{ tag: "AcrReload__ModWork", ref: bigint, replyTo: AcrReload__ReloadSrvPid<S, Q, R, K, X>, deadline: bigint, op: AcrReload__WorkOp<S, Q, K, X> } | { tag: "AcrReload__ModStop" }} AcrReload__ModActorMsg */
/** @param {bigint} ref @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} replyTo @param {bigint} deadline @param {AcrReload__WorkOp<S, Q, K, X>} op @template S, Q, R, K, X @returns {AcrReload__ModActorMsg<S, Q, R, K, X>} */
function AcrReload__ModWork(ref, replyTo, deadline, op) { return { tag: "AcrReload__ModWork", ref, replyTo, deadline, op }; }
/** @template S, Q, R, K, X @returns {AcrReload__ModActorMsg<S, Q, R, K, X>} */
function AcrReload__ModStop() { return { tag: "AcrReload__ModStop" }; }

/** Typed address for the dispatch-only module actor. */
/** @template S, Q, R, K, X @typedef {Pid<AcrReload__ModActorMsg<S, Q, R, K, X>>} AcrReload__ModActorPid */

/** Serializable registry entry referencing a stable behavior module actor. */
/** @template S, Q, R, K, X */
class AcrReload__RegModEntry {
  constructor(version, modPid, metadata, xaoInfo) {
    this.version = version;
    this.modPid = modPid;
    this.metadata = metadata;
    this.xaoInfo = xaoInfo;
    Object.freeze(this);
  }
}

/** Round up the remaining budget so a positive sub-millisecond budget is not lost. */
// local
/** @param {bigint} deadline @caps !io @returns {bigint} */
function acr_reload__remainingMs(deadline) {
  const left = al_wrap((deadline - acr_reload__acrMonotonicNs()));
  if ((left <= 0n)) {
    return 0n;
  } else {
    return al_wrap((1n + al_div(al_wrap((left - 1n)), 1000000n)));
  }
}

/** Clamp public budgets before converting to nanoseconds to avoid integer wraparound. */
// local
/** @param {bigint} ms @param {bigint} fallback @returns {bigint} */
function acr_reload__boundedMs(ms, fallback) {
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
/** @param {bigint} ms @caps !io @returns {bigint} */
function acr_reload__deadlineIn(ms) {
  return al_wrap((acr_reload__acrMonotonicNs() + al_wrap((ms * 1000000n))));
}

/** Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub. */
// local
/** @param {bigint} unused @caps !io @returns {bigint} */
function acr_reload____acr_rt_monotonic_ns(unused) {
  return al_wrap((sysTimeNs() + unused));
}

/** Use the same monotonic clock as ACR timers, not the audit timestamp clock. */
// local
/** @caps !io @returns {bigint} */
function acr_reload__acrMonotonicNs() {
  return acr_reload____acr_rt_monotonic_ns(0n);
}

/**
 * Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
 * publishes exactly what the behavior callbacks may do, so every call here is statically checked
 * and the module composes with programs holding escaping effectful closures.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @param {AcrReload__WorkOp<S, Q, K, X>} op @caps !e @returns {res.Result<AcrReload__WorkValue<S, R>, string>} */
function acr_reload__runWork(spec, op) {
  const __xar_m = op;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__DoCall")) {
    const st = __xar_m.state;
    const req = __xar_m.req;
    const p = acr_reload__versionspeceHandleCall(spec)(st, req);
    return res.ok(AcrReload__WorkCall(head(p), tail(p)));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__DoCast")) {
    const st = __xar_m.state;
    const msg = __xar_m.msg;
    return res.ok(AcrReload__WorkState(acr_reload__versionspeceHandleCast(spec)(st, msg)));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__DoChange")) {
    const vsn = __xar_m.oldVsn;
    const st = __xar_m.state;
    const extra = __xar_m.extra;
    const __xar_m_2 = acr_reload__versionspeceCodeChange(spec)(vsn, st, extra);
    if (false) {
      return res.ok(AcrReload__WorkState(migrated));
    }
    if (false) {
      return res.err(e);
    }
    return null;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__DoHealth")) {
    const st = __xar_m.state;
    const check = acr_reload__versionspeceHealthCheck(spec);
    if ((check === null)) {
      return res.ok(AcrReload__WorkHealth());
    } else {
      const __xar_m_2 = check(st);
      if (false) {
        if (al_truthy(ok)) {
          return res.ok(AcrReload__WorkHealth());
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
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__DoRollback")) {
    const failed = __xar_m.failedVsn;
    const old = __xar_m.oldVsn;
    const live = __xar_m.liveState;
    const hook = acr_reload__versionspeceRollbackFn(spec);
    if ((hook === null)) {
      return res.err("no rollback hook");
    } else {
      return res.ok(AcrReload__WorkState(hook(failed, old, live)));
    }
  }
  return null;
}

/** Run the operation once the server sent 'run, unless its exit was already queued, and report back. */
// local
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @param {AcrReload__WorkOp<S, Q, K, X>} op @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} to_2 @param {bigint} ref @param {bigint} deadline @caps (!io !actors !try !e) @returns {string} */
function acr_reload__workRun(spec, op, to_2, ref, deadline) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    if ((acr_reload__remainingMs(deadline) > 0n)) {
      const tr = xaTry(
        (() => {
          return acr_reload__runWork(spec, op);
        })
      );
      send(
        to_2,
        AcrReload__SrvWorkDone(
          ref,
          (al_eq(al_at(tr, 0n), sym("ok")) ? al_at(tr, 1n) : res.err(acr_reload__tryErrStr(tr)))
        )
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
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @param {AcrReload__WorkOp<S, Q, K, X>} op @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} to_2 @param {bigint} ref @param {bigint} deadline @caps (!io !actors !try !e) @returns {string} */
function acr_reload__workLoop(spec, op, to_2, ref, deadline) {
  sup.trapExit(true);
  sup.link(to_2);
  const __xar_msg = recvTimeout(acr_reload__remainingMs(deadline)); // recv-match
  if (__xar_msg === null) {
    return sym("expired");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m === sym("run"))) {
      sup.trapExit(null);
      return acr_reload__workRun(spec, op, to_2, ref, deadline);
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
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @param {AcrReload__WorkOp<S, Q, K, X>} op @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} to_2 @param {bigint} ref @param {bigint} deadline @caps (!io !actors !try !e) @returns {boolean} */
function acr_reload__modDispatch(spec, op, to_2, ref, deadline) {
  const r = xaTry(
    (() => {
      const worker = spawn(
        (() => {
          return acr_reload__workLoop(spec, op, to_2, ref, deadline);
        }),
        null
      );
      if (al_truthy(acr_reload__srvSend(to_2, AcrReload__SrvWorkStarted(ref, worker)))) {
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
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps (!io !actors !try !e) @returns {string} */
function acr_reload__modActorLoop(spec) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrReload__ModWork")) {
    const ref = __xar_msg.ref;
    const to_2 = __xar_msg.replyTo;
    const deadline = __xar_msg.deadline;
    const op = __xar_msg.op;
    if ((acr_reload__remainingMs(deadline) > 0n)) {
      acr_reload__modDispatch(spec, op, to_2, ref, deadline);
    }
    return acr_reload__modActorLoop(spec);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrReload__ModStop")) {
    return sym("stopped");
  }
  return acr_reload__modActorLoop(spec);
}

/**
 * Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
 * servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
 * dispatcher (and with it every other server on the version) down; the exit notices are discarded.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps (!io !actors !try !e) @returns {AcrReload__ModActorPid<S, Q, R, K, X>} */
function acr_reload__spawnModActor(spec) {
  return spawn(
    (() => {
      sup.trapExit(true);
      return acr_reload__modActorLoop(spec);
    }),
    null
  );
}

/** Synchronous request protocol for the versioned code registry GenServer. */
/** @template S, Q, R, K, X @typedef {{ tag: "AcrReload__RegRegister", entry: AcrReload__RegModEntry<S, Q, R, K, X>, action: string, detail: string } | { tag: "AcrReload__RegGetEntry", vsn: string } | { tag: "AcrReload__RegSetCurrent", vsn: string, deadline: bigint } | { tag: "AcrReload__RegCommitFleet", owner: Pid<string>, vsn: string, deadline: bigint } | { tag: "AcrReload__RegFleetCommitted", owner: Pid<string> } | { tag: "AcrReload__RegForgetFleet", owner: Pid<string> } | { tag: "AcrReload__RegGetCurrent" } | { tag: "AcrReload__RegRecordAudit", action: string, fromVsn: (string | null), toVsn: string, outcome: string, detail: string } | { tag: "AcrReload__RegGetHistory" } | { tag: "AcrReload__RegShutdownMods" }} AcrReload__ReloadRegReq */
/** @param {AcrReload__RegModEntry<S, Q, R, K, X>} entry @param {string} action @param {string} detail @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegRegister(entry, action, detail) { return { tag: "AcrReload__RegRegister", entry, action, detail }; }
/** @param {string} vsn @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegGetEntry(vsn) { return { tag: "AcrReload__RegGetEntry", vsn }; }
/** @param {string} vsn @param {bigint} deadline @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegSetCurrent(vsn, deadline) { return { tag: "AcrReload__RegSetCurrent", vsn, deadline }; }
/** @param {Pid<string>} owner @param {string} vsn @param {bigint} deadline @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegCommitFleet(owner, vsn, deadline) { return { tag: "AcrReload__RegCommitFleet", owner, vsn, deadline }; }
/** @param {Pid<string>} owner @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegFleetCommitted(owner) { return { tag: "AcrReload__RegFleetCommitted", owner }; }
/** @param {Pid<string>} owner @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegForgetFleet(owner) { return { tag: "AcrReload__RegForgetFleet", owner }; }
/** @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegGetCurrent() { return { tag: "AcrReload__RegGetCurrent" }; }
/** @param {string} action @param {(string | null)} fromVsn @param {string} toVsn @param {string} outcome @param {string} detail @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegRecordAudit(action, fromVsn, toVsn, outcome, detail) { return { tag: "AcrReload__RegRecordAudit", action, fromVsn, toVsn, outcome, detail }; }
/** @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegGetHistory() { return { tag: "AcrReload__RegGetHistory" }; }
/** @template S, Q, R, K, X @returns {AcrReload__ReloadRegReq<S, Q, R, K, X>} */
function AcrReload__RegShutdownMods() { return { tag: "AcrReload__RegShutdownMods" }; }

/** Synchronous reply protocol returned by the versioned code registry GenServer. */
/** @template S, Q, R, K, X @typedef {{ tag: "AcrReload__RegOk", vsn: string } | { tag: "AcrReload__RegErr", reason: string } | { tag: "AcrReload__RegEntry", entry: (AcrReload__RegModEntry<S, Q, R, K, X> | null) } | { tag: "AcrReload__RegCurrent", vsn: (string | null) } | { tag: "AcrReload__RegHistory", entries: readonly AcrReload__ReloadAuditEntry[] }} AcrReload__ReloadRegResp */
/** @param {string} vsn @template S, Q, R, K, X @returns {AcrReload__ReloadRegResp<S, Q, R, K, X>} */
function AcrReload__RegOk(vsn) { return { tag: "AcrReload__RegOk", vsn }; }
/** @param {string} reason @template S, Q, R, K, X @returns {AcrReload__ReloadRegResp<S, Q, R, K, X>} */
function AcrReload__RegErr(reason) { return { tag: "AcrReload__RegErr", reason }; }
/** @param {(AcrReload__RegModEntry<S, Q, R, K, X> | null)} entry @template S, Q, R, K, X @returns {AcrReload__ReloadRegResp<S, Q, R, K, X>} */
function AcrReload__RegEntry(entry) { return { tag: "AcrReload__RegEntry", entry }; }
/** @param {(string | null)} vsn @template S, Q, R, K, X @returns {AcrReload__ReloadRegResp<S, Q, R, K, X>} */
function AcrReload__RegCurrent(vsn) { return { tag: "AcrReload__RegCurrent", vsn }; }
/** @param {readonly AcrReload__ReloadAuditEntry[]} entries @template S, Q, R, K, X @returns {AcrReload__ReloadRegResp<S, Q, R, K, X>} */
function AcrReload__RegHistory(entries) { return { tag: "AcrReload__RegHistory", entries }; }

/** Typed pid alias for a versioned code registry actor. */
/** @template S, Q, R, K, X @typedef {Pid<otp.Genmsg<AcrReload__ReloadRegReq<S, Q, R, K, X>, AcrReload__ReloadRegResp<S, Q, R, K, X>, AcrReload__ReloadRegReq<S, Q, R, K, X>>>} AcrReload__ReloadRegPid */

/** Internal state maintained by the versioned code registry GenServer. */
/** @template S, Q, R, K, X */
class AcrReload__RegState {
  constructor(entries, current, historyRev, nextSeq, committed) {
    this.entries = entries;
    this.current = current;
    this.historyRev = historyRev;
    this.nextSeq = nextSeq;
    this.committed = committed;
    Object.freeze(this);
  }
}

/** Append a timestamped audit entry to the registry state. */
// local
/** @template S, Q, R, K, X @param {AcrReload__RegState<S, Q, R, K, X>} st @param {string} action @param {(string | null)} fromVsn @param {string} toVsn @param {string} outcome @param {string} detail @caps !io @returns {AcrReload__RegState<S, Q, R, K, X>} */
function acr_reload__regAppendAudit(st, action, fromVsn, toVsn, outcome, detail) {
  const seq = acr_reload__regstateNextSeq(st);
  const entry = acr_reload__makeReloadauditentry(seq, sysTimeNs(), action, fromVsn, toVsn, outcome, detail);
  return acr_reload__makeRegstate(
    acr_reload__regstateEntries(st),
    acr_reload__regstateCurrent(st),
    cons(entry, acr_reload__regstateHistoryRev(st)),
    al_wrap((seq + 1n)),
    acr_reload__regstateCommitted(st)
  );
}

/** Stop all behavior module actors registered in entries. */
// local
/** @template S, Q, R, K, X @param {readonly string[]} ks @param {ReadonlyMap<string, AcrReload__RegModEntry<S, Q, R, K, X>>} entries @caps !actors @returns {boolean} */
function acr_reload__regStopModsLoop(ks, entries) {
  if ((ks === null)) {
    return true;
  } else {
    const ent = al_map_get_or(entries, head(ks), null);
    if ((!(ent === null))) {
      send(acr_reload__regmodentryModPid(ent), AcrReload__ModStop());
    }
    return acr_reload__regStopModsLoop(tail(ks), entries);
  }
}

/** Handle synchronous registry requests inside the acr_otp GenServer loop. */
// local
/** @template S, Q, R, K, X @param {AcrReload__RegState<S, Q, R, K, X>} st @param {AcrReload__ReloadRegReq<S, Q, R, K, X>} req @caps (!io !actors) @returns {[AcrReload__RegState<S, Q, R, K, X>, AcrReload__ReloadRegResp<S, Q, R, K, X>]} */
function acr_reload__regHandleCall(st, req) {
  const __xar_m = req;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegRegister")) {
    const entry = __xar_m.entry;
    const action = __xar_m.action;
    const detail = __xar_m.detail;
    const vsn = acr_reload__regmodentryVersion(entry);
    if (acr_reload__regstateEntries(st).has(vsn)) {
      return cons(st, AcrReload__RegErr("reload: version already registered"));
    } else {
      const entries = mapPut(acr_reload__regstateEntries(st), vsn, entry);
      const cur = ((acr_reload__regstateCurrent(st) === null) ? vsn : acr_reload__regstateCurrent(st));
      const next = acr_reload__makeRegstate(
        entries,
        cur,
        acr_reload__regstateHistoryRev(st),
        acr_reload__regstateNextSeq(st),
        acr_reload__regstateCommitted(st)
      );
      return cons(
        acr_reload__regAppendAudit(next, action, acr_reload__regstateCurrent(st), vsn, sym("ok"), detail),
        AcrReload__RegOk(vsn)
      );
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegGetEntry")) {
    const vsn = __xar_m.vsn;
    return cons(st, AcrReload__RegEntry(al_map_get_or(acr_reload__regstateEntries(st), vsn, null)));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegSetCurrent")) {
    const vsn = __xar_m.vsn;
    const deadline = __xar_m.deadline;
    return acr_reload__regPublish(st, vsn, deadline, acr_reload__regstateCommitted(st));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegCommitFleet")) {
    const owner = __xar_m.owner;
    const vsn = __xar_m.vsn;
    const deadline = __xar_m.deadline;
    return acr_reload__regPublish(st, vsn, deadline, cons(owner, acr_reload__regstateCommitted(st)));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegFleetCommitted")) {
    const owner = __xar_m.owner;
    return cons(
      st,
      (
        al_truthy(member(owner, acr_reload__regstateCommitted(st)))
          ? AcrReload__RegOk(sym("committed"))
          : AcrReload__RegErr("not committed")
      )
    );
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegForgetFleet")) {
    const owner = __xar_m.owner;
    return cons(
      acr_reload__makeRegstate(
        acr_reload__regstateEntries(st),
        acr_reload__regstateCurrent(st),
        acr_reload__regstateHistoryRev(st),
        acr_reload__regstateNextSeq(st),
        acr_reload__forgetFleet(acr_reload__regstateCommitted(st), owner, null)
      ),
      AcrReload__RegOk(sym("forgotten"))
    );
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegGetCurrent")) {
    return cons(st, AcrReload__RegCurrent(acr_reload__regstateCurrent(st)));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegRecordAudit")) {
    const action = __xar_m.action;
    const fromVsn = __xar_m.fromVsn;
    const toVsn = __xar_m.toVsn;
    const outcome = __xar_m.outcome;
    const detail = __xar_m.detail;
    const st2 = acr_reload__regAppendAudit(st, action, fromVsn, toVsn, outcome, detail);
    return cons(st2, AcrReload__RegOk(toVsn));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegGetHistory")) {
    return cons(st, AcrReload__RegHistory(reverse(acr_reload__regstateHistoryRev(st))));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegShutdownMods")) {
    acr_reload__regStopModsLoop(mapKeys(acr_reload__regstateEntries(st)), acr_reload__regstateEntries(st));
    return cons(st, AcrReload__RegOk(sym("stopped")));
  }
  return null;
}

/** Remove a resolved fleet decision after all of its workers acknowledged release. */
// local
/** @param {readonly Pid<string>[]} xs @param {Pid<string>} owner @param {readonly Pid<string>[]} rev @returns {readonly Pid<string>[]} */
function acr_reload__forgetFleet(xs, owner, rev) {
  if ((xs === null)) {
    return reverse(rev);
  } else if (al_equal(head(xs), owner)) {
    return append(reverse(rev), tail(xs));
  } else {
    return acr_reload__forgetFleet(tail(xs), owner, cons(head(xs), rev));
  }
}

/** Publish only a registered version before the request deadline. */
// local
/** @template S, Q, R, K, X @param {AcrReload__RegState<S, Q, R, K, X>} st @param {string} vsn @param {bigint} deadline @param {readonly Pid<string>[]} owners @caps !io @returns {[AcrReload__RegState<S, Q, R, K, X>, AcrReload__ReloadRegResp<S, Q, R, K, X>]} */
function acr_reload__regPublish(st, vsn, deadline, owners) {
  if (((deadline > 0n) && (acr_reload__remainingMs(deadline) === 0n))) {
    return cons(st, AcrReload__RegErr("registry deadline expired"));
  } else if ((!acr_reload__regstateEntries(st).has(vsn))) {
    return cons(st, AcrReload__RegErr("unknown version"));
  } else {
    return cons(
      acr_reload__makeRegstate(
        acr_reload__regstateEntries(st),
        vsn,
        acr_reload__regstateHistoryRev(st),
        acr_reload__regstateNextSeq(st),
        owners
      ),
      AcrReload__RegOk(vsn)
    );
  }
}

/** Send local audit events without waiting on the registry from inside the server loop. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} action @param {(string | null)} from @param {string} to_2 @param {string} outcome @param {string} detail @caps (!actors !try) @returns {boolean} */
function acr_reload__regAuditAsync(reg, action, from, to_2, outcome, detail) {
  const r = xaTry(
    (() => {
      return otp.genCast(reg, AcrReload__RegRecordAudit(action, from, to_2, outcome, detail));
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Apply fire-and-forget registry messages through the same state transition as calls. */
// local
/** @template S, Q, R, K, X @param {AcrReload__RegState<S, Q, R, K, X>} st @param {AcrReload__ReloadRegReq<S, Q, R, K, X>} msg @caps (!io !actors) @returns {AcrReload__RegState<S, Q, R, K, X>} */
function acr_reload__regHandleCast(st, msg) {
  return head(acr_reload__regHandleCall(st, msg));
}

/** Start a new versioned code registry actor backed by acr_otp GenServer. */
/** @template S, Q, R, K, X @caps (!io !actors) @returns {AcrReload__ReloadRegPid<S, Q, R, K, X>} */
function acr_reload__reloadRegistryStart() {
  const emptyEntries = new Map();
  const emptyHist = null;
  const init = acr_reload__makeRegstate(emptyEntries, null, emptyHist, 1n, null);
  return otp.genStart(init, acr_reload__regHandleCall, acr_reload__regHandleCast);
}

/** Append a lifecycle audit event to the registry. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} action @param {(string | null)} fromVsn @param {string} toVsn @param {string} outcome @param {string} detail @caps (!io !actors) @returns {boolean} */
function acr_reload__regRecordAudit(reg, action, fromVsn, toVsn, outcome, detail) {
  const resp = otp.genCall(reg, AcrReload__RegRecordAudit(action, fromVsn, toVsn, outcome, detail), 5000n);
  return al_bool((!(resp === null)));
}

/**
 * Register an immutable version identity. Reusing a version name would invalidate saved entries.
 * The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
 * needs no dynamic dispatch.
 */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @caps (!io !actors !try !e) @returns {res.Result<string, string>} */
function acr_reload__reloadRegisterVersion(reg, spec) {
  const vsn = acr_reload__versionspeceVersion(spec);
  const mpid = acr_reload__spawnModActor(spec);
  const ent = acr_reload__makeRegmodentry(
    vsn,
    mpid,
    acr_reload__versionspeceMetadata(spec),
    acr_reload__versionspeceXaoInfo(spec)
  );
  const resp = otp.genCall(reg, AcrReload__RegRegister(ent, sym("register"), "registered"), 5000n);
  if ((resp === null)) {
    send(mpid, AcrReload__ModStop());
    return res.err("registry call failed");
  } else {
    const __xar_m = resp;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegOk")) {
      const v = __xar_m.vsn;
      return res.ok(v);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegErr")) {
      const reason = __xar_m.reason;
      send(mpid, AcrReload__ModStop());
      return res.err(reason);
    }
    send(mpid, AcrReload__ModStop());
    return res.err("unexpected registry reply");
  }
}

/**
 * Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
 * This neither loads the XAO's code nor proves that the behavior was built from the artifact.
 */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {AcrReload__VersionSpecE<S, Q, R, K, X>} spec @param {string} xaoPath @param {(string | null)} expectedSha256 @param {(string | null)} expectedArch @caps (!io !fs-ro !actors !try !e) @returns {res.Result<AcrReload__XaoInfo, string>} */
function acr_reload__reloadLoadXaoVersion(reg, spec, xaoPath, expectedSha256, expectedArch) {
  const vsn = acr_reload__versionspeceVersion(spec);
  const __xar_m = acr_reload__reloadValidateXaoFile(xaoPath, expectedSha256, expectedArch);
  if (false) {
    acr_reload__regRecordAudit(reg, sym("load-xao"), acr_reload__reloadCurrentVersion(reg), vsn, sym("rejected"), reason);
    return res.err(reason);
  }
  if (false) {
    const mpid = acr_reload__spawnModActor(spec);
    const ent = acr_reload__makeRegmodentry(vsn, mpid, acr_reload__versionspeceMetadata(spec), info);
    const detail = ("manifest-only (behavior registered separately): xao=" + acr_reload__xaoinfoObjId(info) + " sha256=" + acr_reload__xaoinfoSha256Hex(info));
    const resp = otp.genCall(reg, AcrReload__RegRegister(ent, sym("load-xao"), detail), 5000n);
    if ((resp === null)) {
      send(mpid, AcrReload__ModStop());
      return res.err("registry call failed");
    } else {
      const __xar_m_2 = resp;
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrReload__RegOk")) {
        return res.ok(info);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrReload__RegErr")) {
        const reason = __xar_m_2.reason;
        send(mpid, AcrReload__ModStop());
        return res.err(reason);
      }
      send(mpid, AcrReload__ModStop());
      return res.err("unexpected registry reply");
    }
  }
  return null;
}

/** Look up a registered module entry by version symbol, returning nil if absent. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} vsn @caps (!io !actors) @returns {(AcrReload__RegModEntry<S, Q, R, K, X> | null)} */
function acr_reload__reloadGetVersion(reg, vsn) {
  const resp = otp.genCall(reg, AcrReload__RegGetEntry(vsn), 5000n);
  if ((resp === null)) {
    return null;
  } else {
    const __xar_m = resp;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegEntry")) {
      const ent = __xar_m.entry;
      return ent;
    }
    return null;
  }
}

/** Query the registry's current active version symbol. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @caps (!io !actors) @returns {(string | null)} */
function acr_reload__reloadCurrentVersion(reg) {
  const resp = otp.genCall(reg, AcrReload__RegGetCurrent(), 5000n);
  if ((resp === null)) {
    return null;
  } else {
    const __xar_m = resp;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegCurrent")) {
      const vsn = __xar_m.vsn;
      return vsn;
    }
    return null;
  }
}

/** Return the chronological audit history of all registry and reload events. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @caps (!io !actors) @returns {readonly AcrReload__ReloadAuditEntry[]} */
function acr_reload__reloadHistory(reg) {
  const resp = otp.genCall(reg, AcrReload__RegGetHistory(), 5000n);
  if ((resp === null)) {
    return null;
  } else {
    const __xar_m = resp;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegHistory")) {
      const entries = __xar_m.entries;
      return entries;
    }
    return null;
  }
}

/** Read the entry using only the remaining shared transition budget. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} vsn @param {bigint} deadline @caps (!io !actors) @returns {(AcrReload__RegModEntry<S, Q, R, K, X> | null)} */
function acr_reload__regGetBefore(reg, vsn, deadline) {
  const answer = otp.genCall(reg, AcrReload__RegGetEntry(vsn), acr_reload__remainingMs(deadline));
  if ((answer === null)) {
    return null;
  } else {
    const __xar_m = answer;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegEntry")) {
      const ent = __xar_m.entry;
      return ent;
    }
    return null;
  }
}

/** Recover the fleet decision, keeping absence distinct from a failed registry query. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {Pid<string>} owner @caps (!io !actors) @returns {string} */
function acr_reload__regFleetDecision(reg, owner) {
  const answer = otp.genCall(reg, AcrReload__RegFleetCommitted(owner), 500n);
  if ((answer === null)) {
    return sym("unknown");
  } else {
    const __xar_m = answer;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegOk")) {
      return sym("committed");
    }
    return sym("aborted");
  }
}

/** Record the commit decision atomically with publication. On missing reply, re-read it. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {Pid<string>} owner @param {string} vsn @param {bigint} timeout @caps (!io !actors) @returns {string} */
function acr_reload__regCommitFleet(reg, owner, vsn, timeout) {
  const answer = otp.genCall(reg, AcrReload__RegCommitFleet(owner, vsn, acr_reload__deadlineIn(timeout)), timeout);
  if ((answer === null)) {
    return acr_reload__regFleetDecision(reg, owner);
  } else {
    const __xar_m = answer;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__RegOk")) {
      return sym("committed");
    }
    return sym("aborted");
  }
}

/** Stop all registered behavior module actors and cleanly stop the registry GenServer. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @caps (!io !actors) @returns {boolean} */
function acr_reload__reloadRegistryStop(reg) {
  otp.genCall(reg, AcrReload__RegShutdownMods(), 5000n);
  return otp.genStop(reg, 5000n);
}

/** Buffered business traffic is separate from control messages, with a fixed capacity. */
/** @template Q, R, K @typedef {{ tag: "AcrReload__PendCall", ref: bigint, from: Pid<AcrReload__ReloadSrvReply<R>>, req: Q } | { tag: "AcrReload__PendCast", msg: K }} AcrReload__ReloadPending */
/** @param {bigint} ref @param {Pid<AcrReload__ReloadSrvReply<R>>} from @param {Q} req @template Q, R, K @returns {AcrReload__ReloadPending<Q, R, K>} */
function AcrReload__PendCall(ref, from, req) { return { tag: "AcrReload__PendCall", ref, from, req }; }
/** @param {K} msg @template Q, R, K @returns {AcrReload__ReloadPending<Q, R, K>} */
function AcrReload__PendCast(msg) { return { tag: "AcrReload__PendCast", msg }; }

/** Two-list FIFO keeps takes and pushes amortized constant time. */
/** @template Q, R, K */
class AcrReload__ReloadQueue {
  constructor(front, back, count) {
    this.front = front;
    this.back = back;
    this.count = count;
    Object.freeze(this);
  }
}

/** Keep the exact old behavior and state plus a continuously replayed old-schema state. */
/** @template S, Q, R, K, X */
class AcrReload__RollbackSnap {
  constructor(oldEntry, oldState, replayedState, canaryDeadline, restored) {
    this.oldEntry = oldEntry;
    this.oldState = oldState;
    this.replayedState = replayedState;
    this.canaryDeadline = canaryDeadline;
    this.restored = restored;
    Object.freeze(this);
  }
}

/** Reserve a server for a coordinator and release it automatically when its lease expires. */
class AcrReload__Lease {
  constructor(owner, deadline, hold) {
    this.owner = owner;
    this.deadline = deadline;
    this.hold = hold;
    Object.freeze(this);
  }
}

/** Complete server state; the receive loop serializes all changes to these fields. */
/** @template S, Q, R, K, X */
class AcrReload__SrvState {
  constructor(reg, entry, app, lease, queue, snap, ups, downs, rollbacks, lastError, divergences) {
    this.reg = reg;
    this.entry = entry;
    this.app = app;
    this.lease = lease;
    this.queue = queue;
    this.snap = snap;
    this.ups = ups;
    this.downs = downs;
    this.rollbacks = rollbacks;
    this.lastError = lastError;
    this.divergences = divergences;
    Object.freeze(this);
  }
}

/** Check whether this lease currently holds business traffic. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @returns {boolean} */
function acr_reload__srvHeld(st) {
  const lease = acr_reload__srvstateLease(st);
  return ((!(lease === null)) ? acr_reload__leaseHold(lease) : null);
}

/** Identify a fleet reservation without treating a manual lease as a transaction. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @returns {(Pid<string> | null)} */
function acr_reload__srvOwner(st) {
  const lease = acr_reload__srvstateLease(st);
  if ((lease === null)) {
    return null;
  } else {
    return acr_reload__leaseOwner(lease);
  }
}

/** A local canary can expire; a fleet canary protects writes until the transaction decides. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @caps !io @returns {boolean} */
function acr_reload__srvCanaryActive(st) {
  const snap = acr_reload__srvstateSnap(st);
  return (
    al_bool((!(snap === null))) &&
    (
      al_bool((!al_truthy(acr_reload__rollbacksnapRestored(snap)))) &&
      (
        al_bool((!(acr_reload__srvOwner(st) === null))) ||
        al_bool((acr_reload__remainingMs(acr_reload__rollbacksnapCanaryDeadline(snap)) > 0n))
      )
    )
  );
}

/** Report committed state, including while an isolated rollback hook is still running. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @caps !io @returns {AcrReload__ReloadStatus} */
function acr_reload__srvMakeStatus(st) {
  return acr_reload__makeReloadstatus(
    acr_reload__regmodentryVersion(acr_reload__srvstateEntry(st)),
    acr_reload__srvHeld(st),
    acr_reload__reloadqueueCount(acr_reload__srvstateQueue(st)),
    acr_reload__srvstateUps(st),
    acr_reload__srvstateDowns(st),
    acr_reload__srvstateRollbacks(st),
    acr_reload__srvCanaryActive(st),
    acr_reload__srvstateLastError(st),
    acr_reload__srvstateDivergences(st)
  );
}

/** Change only the lease and queue, preserving the exact committed application state. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {(AcrReload__Lease | null)} lease @param {AcrReload__ReloadQueue<Q, R, K>} qu @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvFlow(st, lease, qu) {
  return acr_reload__makeSrvstate(
    acr_reload__srvstateReg(st),
    acr_reload__srvstateEntry(st),
    acr_reload__srvstateApp(st),
    lease,
    qu,
    acr_reload__srvstateSnap(st),
    acr_reload__srvstateUps(st),
    acr_reload__srvstateDowns(st),
    acr_reload__srvstateRollbacks(st),
    acr_reload__srvstateLastError(st),
    acr_reload__srvstateDivergences(st)
  );
}

/** Commit application state or update the rollback shadow without changing queue order. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {S} app @param {(AcrReload__RollbackSnap<S, Q, R, K, X> | null)} snap @param {string} err @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvApp(st, app, snap, err) {
  return acr_reload__makeSrvstate(
    acr_reload__srvstateReg(st),
    acr_reload__srvstateEntry(st),
    app,
    acr_reload__srvstateLease(st),
    acr_reload__srvstateQueue(st),
    snap,
    acr_reload__srvstateUps(st),
    acr_reload__srvstateDowns(st),
    acr_reload__srvstateRollbacks(st),
    err,
    acr_reload__srvstateDivergences(st)
  );
}

/** Count one canary request the old version could not replay and record why as the last error. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {string} why @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvDiverged(st, why) {
  return acr_reload__makeSrvstate(
    acr_reload__srvstateReg(st),
    acr_reload__srvstateEntry(st),
    acr_reload__srvstateApp(st),
    acr_reload__srvstateLease(st),
    acr_reload__srvstateQueue(st),
    acr_reload__srvstateSnap(st),
    acr_reload__srvstateUps(st),
    acr_reload__srvstateDowns(st),
    acr_reload__srvstateRollbacks(st),
    ("canary shadow diverged: " + why),
    al_wrap((acr_reload__srvstateDivergences(st) + 1n))
  );
}

/**
 * Send from a long-lived server without letting a failed send (a message nested past the wire
 * encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
 * when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
 */
// local
/** @template M @param {Pid<M>} p @param {M} msg @caps (!actors !try) @returns {boolean} */
function acr_reload__srvSend(p, msg) {
  const r = xaTry(
    (() => {
      return send(p, msg);
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Fire-and-forget registry update that can never raise inside the server loop. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {AcrReload__ReloadRegReq<S, Q, R, K, X>} msg @caps (!actors !try) @returns {boolean} */
function acr_reload__srvRegCast(reg, msg) {
  const r = xaTry(
    (() => {
      return otp.genCast(reg, msg);
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__ReloadPending<Q, R, K>} item @caps (!actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvEnqueue(st, item) {
  const qu = acr_reload__srvstateQueue(st);
  if ((acr_reload__reloadqueueCount(qu) >= 4096n)) {
    const err = "reload: suspended queue full";
    {
      const __xar_m = item;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCall")) {
        const ref = __xar_m.ref;
        const from = __xar_m.from;
        acr_reload__srvSend(from, AcrReload__SrvCallFailed(ref, err));
      } else {
        null;
      }
    }
    return acr_reload__srvApp(st, acr_reload__srvstateApp(st), acr_reload__srvstateSnap(st), err);
  } else {
    return acr_reload__srvFlow(st, acr_reload__srvstateLease(st), acr_reload__makeReloadqueue(
      acr_reload__reloadqueueFront(qu),
      cons(item, acr_reload__reloadqueueBack(qu)),
      al_wrap((acr_reload__reloadqueueCount(qu) + 1n))
    ));
  }
}

/** The worker is monitored only once and is always killed on timeout. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {bigint} ref @param {Pid<string>} worker @param {bigint} deadline @param {string} phase @param {boolean} statusOk @caps (!io !actors !try) @returns {res.Result<AcrReload__WorkValue<S, R>, string>} */
function acr_reload__srvAwaitWork(st, ref, worker, deadline, phase, statusOk) {
  const ms = acr_reload__remainingMs(deadline);
  const timeout = (phase + " timed out");
  if ((ms === 0n)) {
    return res.err(timeout);
  } else {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return res.err(timeout);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvWorkDone")) {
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
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrReload__SrvWorkDone")) {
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
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvGetStatus")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        if (al_truthy(statusOk)) {
          acr_reload__srvSend(from, AcrReload__SrvStatusReply(ticket, acr_reload__srvMakeStatus(st)));
          return acr_reload__srvAwaitWork(st, ref, worker, deadline, phase, statusOk);
        }
      }
      return null;
    }
  }
}

/** Watch the dispatcher through a removable link until its parked worker has been announced. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {bigint} ref @param {AcrReload__ModActorPid<S, Q, R, K, X>} mp @param {bigint} deadline @param {boolean} statusOk @caps (!io !actors !try) @returns {(Pid<string> | null)} */
function acr_reload__srvAwaitWorker(st, ref, mp, deadline, statusOk) {
  const ms = acr_reload__remainingMs(deadline);
  if ((ms === 0n)) {
    return null;
  } else {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvWorkStarted")) {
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
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvGetStatus")) {
        const ticket = __xar_m.ref;
        const from = __xar_m.from;
        if (al_truthy(statusOk)) {
          acr_reload__srvSend(from, AcrReload__SrvStatusReply(ticket, acr_reload__srvMakeStatus(st)));
          return acr_reload__srvAwaitWorker(st, ref, mp, deadline, statusOk);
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
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__RegModEntry<S, Q, R, K, X>} ent @param {bigint} ref @param {AcrReload__WorkOp<S, Q, K, X>} op @param {bigint} deadline @param {string} phase @param {boolean} statusOk @caps (!io !actors !try) @returns {res.Result<AcrReload__WorkValue<S, R>, string>} */
function acr_reload__srvWork(st, ent, ref, op, deadline, phase, statusOk) {
  if ((acr_reload__remainingMs(deadline) === 0n)) {
    return res.err((phase + " timed out"));
  } else {
    const me = self();
    const mp = acr_reload__regmodentryModPid(ent);
    const _watch = sup.link(mp);
    const sent = xaTry(
      (() => {
        return send(mp, AcrReload__ModWork(ref, me, deadline, op));
      })
    );
    const refused = al_bool((!(vecp(sent) && al_eq(al_at(sent, 0n), sym("ok")))));
    const worker = (al_truthy(refused) ? null : acr_reload__srvAwaitWorker(st, ref, mp, deadline, statusOk));
    sup.unlink(mp);
    if (al_truthy(refused)) {
      return res.ok(AcrReload__WorkRefused((phase + " request not deliverable: " + acr_reload__tryErrStr(sent))));
    } else if ((worker === null)) {
      return res.err((phase + ((acr_reload__remainingMs(deadline) === 0n) ? " timed out" : " module unavailable")));
    } else if ((acr_reload__remainingMs(deadline) === 0n)) {
      sup.exitActor(worker, sym("kill"));
      return res.err((phase + " timed out"));
    } else {
      monitor(worker);
      send(worker, sym("run"));
      const outcome = acr_reload__srvAwaitWork(st, ref, worker, deadline, phase, statusOk);
      sup.exitActor(worker, sym("kill"));
      if ((acr_reload__remainingMs(deadline) === 0n)) {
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
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__RollbackSnap<S, Q, R, K, X>} snap @param {bigint} ref @param {string} reason @caps (!io !actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvRestore(st, snap, ref, reason) {
  const ent = acr_reload__srvstateEntry(st);
  const old = acr_reload__rollbacksnapOldEntry(snap);
  const failed = acr_reload__regmodentryVersion(ent);
  const vsn = acr_reload__regmodentryVersion(old);
  const fallback = acr_reload__rollbacksnapReplayedState(snap);
  const app = (() => {
    const __xar_m = acr_reload__srvWork(st, ent, ref, AcrReload__DoRollback(failed, vsn, acr_reload__srvstateApp(st)), acr_reload__deadlineIn(2000n), "rollback hook", true);
    if (false) {
      return v;
    }
    return fallback;
  })();
  const reg = acr_reload__srvstateReg(st);
  const owner = acr_reload__srvOwner(st);
  const saved = (
    (owner === null)
      ? null
      : acr_reload__makeRollbacksnap(
        old,
        acr_reload__rollbacksnapOldState(snap),
        app,
        acr_reload__rollbacksnapCanaryDeadline(snap),
        true
      )
  );
  if ((owner === null)) {
    acr_reload__srvRegCast(reg, AcrReload__RegSetCurrent(vsn, 0n));
  }
  acr_reload__regAuditAsync(reg, sym("rollback"), failed, vsn, sym("rolled-back"), reason);
  return acr_reload__makeSrvstate(
    reg,
    old,
    app,
    acr_reload__srvstateLease(st),
    acr_reload__srvstateQueue(st),
    saved,
    acr_reload__srvstateUps(st),
    acr_reload__srvstateDowns(st),
    al_wrap((acr_reload__srvstateRollbacks(st) + 1n)),
    reason,
    acr_reload__srvstateDivergences(st)
  );
}

/**
 * Replay an operation the new version already served on the old version, advancing the rollback
 * shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
 * reported (second) and the shadow keeps its last replayed state.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__RollbackSnap<S, Q, R, K, X>} snap @param {AcrReload__ReloadPending<Q, R, K>} item @param {bigint} ref @param {bigint} deadline @caps (!io !actors !try) @returns {[AcrReload__RollbackSnap<S, Q, R, K, X>, (string | null)]} */
function acr_reload__srvShadow(st, snap, item, ref, deadline) {
  const oldApp = acr_reload__rollbacksnapReplayedState(snap);
  const oldOp = (() => {
    const __xar_m = item;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCall")) {
      const req = __xar_m.req;
      return AcrReload__DoCall(oldApp, req);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCast")) {
      const msg = __xar_m.msg;
      return AcrReload__DoCast(oldApp, msg);
    }
    return null;
  })();
  const shadow = acr_reload__srvWork(st, acr_reload__rollbacksnapOldEntry(snap), ref, oldOp, deadline, "canary replay", null);
  const __xar_m = shadow;
  if (false) {
    return cons(acr_reload__srvReplayed(snap, v), null);
  }
  if (false) {
    return cons(acr_reload__srvReplayed(snap, v), null);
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
/** @template S, Q, R, K, X @param {AcrReload__RollbackSnap<S, Q, R, K, X>} snap @param {S} replayed @returns {AcrReload__RollbackSnap<S, Q, R, K, X>} */
function acr_reload__srvReplayed(snap, replayed) {
  return acr_reload__makeRollbacksnap(
    acr_reload__rollbacksnapOldEntry(snap),
    acr_reload__rollbacksnapOldState(snap),
    replayed,
    acr_reload__rollbacksnapCanaryDeadline(snap),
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
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__ReloadPending<Q, R, K>} item @param {bigint} ref @param {boolean} retry @caps (!io !actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvBusiness(st, item, ref, retry) {
  const ent = acr_reload__srvstateEntry(st);
  const app = acr_reload__srvstateApp(st);
  const snap = acr_reload__srvstateSnap(st);
  const canary = ((!(snap === null)) ? acr_reload__srvCanaryActive(st) : null);
  const deadline = acr_reload__deadlineIn(5000n);
  const op = (() => {
    const __xar_m = item;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCall")) {
      const req = __xar_m.req;
      return AcrReload__DoCall(app, req);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCast")) {
      const msg = __xar_m.msg;
      return AcrReload__DoCast(app, msg);
    }
    return null;
  })();
  const result = acr_reload__srvWork(st, ent, ref, op, deadline, "handler", null);
  const __xar_m = result;
  if (false) {
    return acr_reload__srvReject(st, item, why);
  }
  if (false) {
    if ((al_truthy(retry) && al_truthy(canary) && (!(snap === null)))) {
      return acr_reload__srvBusiness(acr_reload__srvRestore(st, snap, al_wrap((ref + 1n)), ("canary-crash: " + reason)), item, al_wrap((ref + 2n)), null);
    } else {
      return acr_reload__srvReject(st, item, reason);
    }
  }
  if (false) {
    if ((al_truthy(canary) && (!(snap === null)))) {
      const sh = acr_reload__srvShadow(st, snap, item, al_wrap((ref + 1n)), deadline);
      const why = tail(sh);
      return acr_reload__srvAccept(((why === null) ? st : acr_reload__srvDiverged(st, why)), item, value, head(sh));
    } else {
      return acr_reload__srvAccept(st, item, value, snap);
    }
  }
  return null;
}

/** Report a rejected operation without changing either application state. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__ReloadPending<Q, R, K>} item @param {string} reason @caps (!actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvReject(st, item, reason) {
  {
    const __xar_m = item;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__PendCall")) {
      const ref = __xar_m.ref;
      const from = __xar_m.from;
      acr_reload__srvSend(from, AcrReload__SrvCallFailed(ref, reason));
    } else {
      null;
    }
  }
  return acr_reload__srvApp(st, acr_reload__srvstateApp(st), acr_reload__srvstateSnap(st), reason);
}

/** Publish the result only after both new and rollback states have been computed. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__ReloadPending<Q, R, K>} item @param {AcrReload__WorkValue<S, R>} value @param {(AcrReload__RollbackSnap<S, Q, R, K, X> | null)} snap @caps (!actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvAccept(st, item, value, snap) {
  const __xar_m = value;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__WorkCall")) {
    const app = __xar_m.state;
    const answer = __xar_m.reply;
    {
      const __xar_m_2 = item;
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrReload__PendCall")) {
        const ref = __xar_m_2.ref;
        const from = __xar_m_2.from;
        acr_reload__srvSend(from, AcrReload__SrvCallReply(ref, answer));
      } else {
        null;
      }
    }
    return acr_reload__srvApp(st, app, snap, acr_reload__srvstateLastError(st));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__WorkState")) {
    const app = __xar_m.state;
    return acr_reload__srvApp(st, app, snap, acr_reload__srvstateLastError(st));
  }
  return acr_reload__srvReject(st, item, "reload: unexpected handler reply");
}

/** Keep the original state on failed validation and record the reason without blocking the server. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {string} vsn @param {string} reason @caps (!actors !try) @returns {[AcrReload__SrvState<S, Q, R, K, X>, res.Result<string, string>]} */
function acr_reload__srvTransitionError(st, vsn, reason) {
  acr_reload__regAuditAsync(acr_reload__srvstateReg(st), sym("rollback"), acr_reload__regmodentryVersion(acr_reload__srvstateEntry(st)), vsn, sym("rolled-back"), reason);
  return cons(
    acr_reload__makeSrvstate(
      acr_reload__srvstateReg(st),
      acr_reload__srvstateEntry(st),
      acr_reload__srvstateApp(st),
      acr_reload__srvstateLease(st),
      acr_reload__srvstateQueue(st),
      acr_reload__srvstateSnap(st),
      acr_reload__srvstateUps(st),
      acr_reload__srvstateDowns(st),
      al_wrap((acr_reload__srvstateRollbacks(st) + 1n)),
      reason,
      acr_reload__srvstateDivergences(st)
    ),
    res.err(reason)
  );
}

/** Registry lookup, migration and health check all share the caller's absolute deadline. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {string} target @param {X} extra @param {bigint} deadline @param {bigint} canaryMs @param {(Pid<string> | null)} owner @param {boolean} down @param {bigint} ref @caps (!io !actors !try) @returns {[AcrReload__SrvState<S, Q, R, K, X>, res.Result<string, string>]} */
function acr_reload__srvRunTransition(st, target, extra, deadline, canaryMs, owner, down, ref) {
  const lease = acr_reload__srvstateLease(st);
  const limit = (
    (al_truthy(owner) && al_truthy(lease) && (acr_reload__leaseDeadline(lease) < deadline))
      ? acr_reload__leaseDeadline(lease)
      : deadline
  );
  const old = acr_reload__srvstateEntry(st);
  const oldVsn = acr_reload__regmodentryVersion(old);
  const app = acr_reload__srvstateApp(st);
  const reg = acr_reload__srvstateReg(st);
  if ((!(al_equal(owner, acr_reload__srvOwner(st))))) {
    return cons(st, res.err("reload: another fleet owns the server"));
  } else if ((acr_reload__remainingMs(limit) === 0n)) {
    return cons(st, res.err("reload: upgrade deadline expired"));
  } else if ((al_truthy(owner) && al_truthy(acr_reload__srvstateSnap(st)))) {
    return cons(st, res.err("reload: fleet already upgraded this server"));
  } else {
    const ent = acr_reload__regGetBefore(reg, target, limit);
    if ((ent === null)) {
      return cons(st, res.err(("reload: target version unavailable: " + al_str(target))));
    } else {
      const __xar_m = acr_reload__srvWork(st, ent, ref, AcrReload__DoChange(oldVsn, app, extra), limit, "code-change", null);
      if (false) {
        return cons(st, res.err(why));
      }
      if (false) {
        return acr_reload__srvTransitionError(st, target, err);
      }
      if (false) {
        const __xar_m_2 = acr_reload__srvWork(st, ent, al_wrap((ref + 1n)), AcrReload__DoHealth(migrated), limit, "health-check", null);
        if (false) {
          return acr_reload__srvTransitionError(st, target, err);
        }
        if (false) {
          return acr_reload__srvTransitionError(st, target, why);
        }
        if (false) {
          const snap = acr_reload__makeRollbacksnap(old, app, app, acr_reload__deadlineIn(canaryMs), null);
          const next = acr_reload__makeSrvstate(
            reg,
            ent,
            migrated,
            lease,
            acr_reload__srvstateQueue(st),
            snap,
            al_wrap((acr_reload__srvstateUps(st) + (al_truthy(down) ? 0n : 1n))),
            al_wrap((acr_reload__srvstateDowns(st) + (al_truthy(down) ? 1n : 0n))),
            acr_reload__srvstateRollbacks(st),
            "",
            acr_reload__srvstateDivergences(st)
          );
          if ((acr_reload__remainingMs(limit) === 0n)) {
            return acr_reload__srvTransitionError(st, target, "reload: upgrade deadline expired");
          } else {
            if ((owner === null)) {
              acr_reload__srvRegCast(reg, AcrReload__RegSetCurrent(target, 0n));
            }
            acr_reload__regAuditAsync(reg, (al_truthy(down) ? sym("downgrade") : sym("upgrade")), oldVsn, target, sym("ok"), "transition committed");
            return cons(next, res.ok(target));
          }
        }
        return acr_reload__srvTransitionError(st, target, "invalid health reply");
      }
      return acr_reload__srvTransitionError(st, target, "invalid migration reply");
    }
  }
}

/** A single self-tick drains one pending item, then yields to FIFO mailbox controls. */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @caps (!actors !try) @returns {boolean} */
function acr_reload__srvKick(st) {
  if ((al_truthy(acr_reload__srvHeld(st)) ||
    (acr_reload__reloadqueueCount(acr_reload__srvstateQueue(st)) === 0n))) {
    return null;
  } else {
    const me = self();
    return acr_reload__srvSend(me, AcrReload__SrvDrain());
  }
}

/**
 * With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
 * snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {AcrReload__Lease} lease @caps !io @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvHoldUnconfirmed(st, lease) {
  return acr_reload__srvApp(acr_reload__srvFlow(st, acr_reload__makeLease(
    acr_reload__leaseOwner(lease),
    acr_reload__deadlineIn(1000n),
    acr_reload__leaseHold(lease)
  ), acr_reload__srvstateQueue(st)), acr_reload__srvstateApp(st), acr_reload__srvstateSnap(st), "reload: fleet decision unconfirmed; holding staged version");
}

/**
 * An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
 * staged version on 'committed, and keeps holding while the registry answer is 'unknown.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st @param {bigint} ref @caps (!io !actors !try) @returns {AcrReload__SrvState<S, Q, R, K, X>} */
function acr_reload__srvExpire(st, ref) {
  const lease = acr_reload__srvstateLease(st);
  const snap = acr_reload__srvstateSnap(st);
  if ((al_truthy(lease) && (acr_reload__remainingMs(acr_reload__leaseDeadline(lease)) === 0n))) {
    const owner = acr_reload__leaseOwner(lease);
    const decision = (
      (al_truthy(owner) && al_truthy(snap) && (!al_truthy(acr_reload__rollbacksnapRestored(snap))))
        ? acr_reload__regFleetDecision(acr_reload__srvstateReg(st), owner)
        : sym("released")
    );
    if (al_eq(decision, sym("unknown"))) {
      return acr_reload__srvHoldUnconfirmed(st, lease);
    } else {
      const old = (
        (al_truthy(snap) && al_eq(decision, sym("aborted")))
          ? acr_reload__srvRestore(st, snap, ref, "fleet lease expired")
          : st
      );
      const released = acr_reload__srvFlow(old, null, acr_reload__srvstateQueue(old));
      const next = (
        al_truthy(owner)
          ? acr_reload__srvApp(released, acr_reload__srvstateApp(old), null, acr_reload__srvstateLastError(old))
          : released
      );
      acr_reload__srvKick(next);
      return next;
    }
  } else if ((al_truthy(snap) &&
    (acr_reload__srvOwner(st) === null) &&
    (!al_truthy(acr_reload__srvCanaryActive(st))))) {
    return acr_reload__srvApp(st, acr_reload__srvstateApp(st), null, acr_reload__srvstateLastError(st));
  } else {
    return st;
  }
}

/**
 * Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
 * or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
 */
// local
/** @template S, Q, R, K, X @param {(AcrReload__Lease | null)} lease @caps (!io !actors) @returns {(AcrReload__ReloadSrvMsg<S, Q, R, K, X> | null)} */
function acr_reload__srvNextMsg(lease) {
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
    const __xar_msg = recvTimeout(acr_reload__remainingMs(acr_reload__leaseDeadline(lease))); // recv-match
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
/** @template S, Q, R, K, X @param {AcrReload__SrvState<S, Q, R, K, X>} st0 @param {bigint} ref @caps (!io !actors !try) @returns {string} */
function acr_reload__srvLoop(st0, ref) {
  const st = acr_reload__srvExpire(st0, ref);
  const next = al_wrap((ref + 8n));
  const lease = acr_reload__srvstateLease(st);
  const qu = acr_reload__srvstateQueue(st);
  const hold = acr_reload__srvHeld(st);
  const msg = acr_reload__srvNextMsg(lease);
  if ((msg === null)) {
    return acr_reload__srvLoop(st, next);
  } else {
    const __xar_m = msg;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvCall")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const req = __xar_m.req;
      const item = AcrReload__PendCall(ticket, from, req);
      return acr_reload__srvLoop((
        (al_truthy(hold) || (acr_reload__reloadqueueCount(qu) > 0n))
          ? acr_reload__srvEnqueue(st, item)
          : acr_reload__srvBusiness(st, item, al_wrap((ref + 1n)), true)
      ), next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvCast")) {
      const msg_2 = __xar_m.msg;
      const item = AcrReload__PendCast(msg_2);
      return acr_reload__srvLoop((
        (al_truthy(hold) || (acr_reload__reloadqueueCount(qu) > 0n))
          ? acr_reload__srvEnqueue(st, item)
          : acr_reload__srvBusiness(st, item, al_wrap((ref + 1n)), true)
      ), next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvDrain")) {
      if ((al_truthy(hold) || (acr_reload__reloadqueueCount(qu) === 0n))) {
        return acr_reload__srvLoop(st, next);
      } else {
        const front = (
          (acr_reload__reloadqueueFront(qu) === null)
            ? reverse(acr_reload__reloadqueueBack(qu))
            : acr_reload__reloadqueueFront(qu)
        );
        const back = ((acr_reload__reloadqueueFront(qu) === null) ? null : acr_reload__reloadqueueBack(qu));
        const rest = acr_reload__makeReloadqueue(tail(front), back, al_wrap((acr_reload__reloadqueueCount(qu) - 1n)));
        const after = acr_reload__srvBusiness(acr_reload__srvFlow(st, lease, rest), head(front), al_wrap((ref + 1n)), true);
        acr_reload__srvKick(after);
        return acr_reload__srvLoop(after, next);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvUpgrade")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const target = __xar_m.targetVsn;
      const extra = __xar_m.extra;
      const deadline = __xar_m.deadline;
      const canary = __xar_m.canaryMs;
      const owner = __xar_m.owner;
      const down = __xar_m.downgrade;
      const tr = acr_reload__srvRunTransition(st, target, extra, deadline, canary, owner, down, al_wrap((ref + 1n)));
      acr_reload__srvSend(from, AcrReload__SrvUpgradeReply(ticket, tail(tr)));
      return acr_reload__srvLoop(head(tr), next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvSuspend")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const deadline = __xar_m.deadline;
      const expires = __xar_m.lease;
      const owner = __xar_m.owner;
      const newHold = __xar_m.hold;
      const ok = (
        al_bool((acr_reload__remainingMs(deadline) > 0n)) &&
        (
          al_bool((acr_reload__remainingMs(expires) > 0n)) &&
          (al_bool((lease === null)) || al_equal(owner, acr_reload__leaseOwner(lease)))
        )
      );
      const base = (
        (al_truthy(ok) && al_truthy(owner) && (lease === null))
          ? acr_reload__srvApp(st, acr_reload__srvstateApp(st), null, acr_reload__srvstateLastError(st))
          : st
      );
      const after = (
        al_truthy(ok)
          ? acr_reload__srvFlow(base, acr_reload__makeLease(owner, expires, newHold), qu)
          : st
      );
      acr_reload__srvSend(from, AcrReload__SrvBoolReply(ticket, ok));
      if ((al_truthy(ok) && al_truthy(hold) && (!al_truthy(newHold)))) {
        acr_reload__srvKick(after);
      }
      return acr_reload__srvLoop(after, next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvRestoreSnapshot")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const owner = __xar_m.owner;
      const snap = acr_reload__srvstateSnap(st);
      const belongs = al_equal(owner, acr_reload__srvOwner(st));
      const outcome = ((!al_truthy(belongs)) ? sym("restore-failed") : ((snap === null) ? sym("unchanged") : (al_truthy(acr_reload__rollbacksnapRestored(snap)) ? sym("already-restored") : sym("restored"))));
      const after = (
        (al_truthy(snap) && al_eq(outcome, sym("restored")))
          ? acr_reload__srvRestore(st, snap, al_wrap((ref + 1n)), "fleet aborted")
          : st
      );
      acr_reload__srvSend(from, AcrReload__SrvRestored(ticket, outcome));
      return acr_reload__srvLoop(after, next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvResume")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const owner = __xar_m.owner;
      const commit = __xar_m.commit;
      const snap = acr_reload__srvstateSnap(st);
      const ok = (
        al_equal(owner, acr_reload__srvOwner(st))
          ? (
            (owner === null)
              ? true
              : (al_truthy(commit) ? commit : ((snap === null) ? true : acr_reload__rollbacksnapRestored(snap)))
          )
          : null
      );
      const base = (
        (al_truthy(ok) && al_truthy(owner))
          ? acr_reload__srvApp(st, acr_reload__srvstateApp(st), null, acr_reload__srvstateLastError(st))
          : st
      );
      const after = (al_truthy(ok) ? acr_reload__srvFlow(base, null, qu) : st);
      acr_reload__srvSend(from, AcrReload__SrvBoolReply(ticket, ok));
      if ((al_truthy(ok) && al_truthy(hold))) {
        acr_reload__srvKick(after);
      }
      return acr_reload__srvLoop(after, next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvGetStatus")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      acr_reload__srvSend(from, AcrReload__SrvStatusReply(ticket, acr_reload__srvMakeStatus(st)));
      return acr_reload__srvLoop(st, next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvGetFleetStatus")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      const owner = __xar_m.owner;
      if (al_equal(owner, acr_reload__srvOwner(st))) {
        acr_reload__srvSend(from, AcrReload__SrvStatusReply(ticket, acr_reload__srvMakeStatus(st)));
      } else {
        acr_reload__srvSend(from, AcrReload__SrvBoolReply(ticket, null));
      }
      return acr_reload__srvLoop(st, next);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvStop")) {
      const ticket = __xar_m.ref;
      const from = __xar_m.from;
      acr_reload__srvSend(from, AcrReload__SrvStopped(ticket));
      return sym("stopped");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvWorkStarted")) {
      const worker = __xar_m.worker;
      sup.exitActor(worker, sym("kill"));
      return acr_reload__srvLoop(st, next);
    }
    return acr_reload__srvLoop(st, next);
  }
}

/** Start a server using the registered version and an empty bounded queue. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} initVsn @param {S} app @caps (!io !actors !try) @returns {res.Result<AcrReload__ReloadSrvPid<S, Q, R, K, X>, string>} */
function acr_reload__reloadServerStart(reg, initVsn, app) {
  const ent = acr_reload__reloadGetVersion(reg, initVsn);
  if ((ent === null)) {
    return res.err(("reload-server-start: unknown version " + al_str(initVsn)));
  } else {
    const qu = acr_reload__makeReloadqueue(null, null, 0n);
    const st = acr_reload__makeSrvstate(reg, ent, app, null, qu, null, 0n, 0n, 0n, "", 0n);
    const srv = spawn(
      (() => {
        sup.trapExit(true);
        return acr_reload__srvLoop(st, 1n);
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
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {((a0: Pid<AcrReload__ReloadSrvReply<R>>) => boolean)} request @param {Pid<AcrReload__ReloadSrvReply<R>>} caller @param {bigint} deadline @caps (!io !actors !try) @returns {string} */
function acr_reload__srvRpcProxy(srv, request, caller, deadline) {
  sup.trapExit(true);
  sup.link(srv);
  const me = self();
  const tag = self();
  const sent = xaTry(
    (() => {
      return request(me);
    })
  );
  const answer = (
    (vecp(sent) && al_eq(al_at(sent, 0n), sym("ok")))
      ? (() => {
        const __xar_msg = recvTimeout(acr_reload__remainingMs(deadline)); // recv-match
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
      : AcrReload__SrvCallFailed(0n, ("reload: request not deliverable: " + acr_reload__tryErrStr(sent)))
  );
  sup.unlink(srv);
  send(caller, AcrReload__SrvRpcDone(tag, answer));
  return sym("done");
}

/** Drain stale proxy completions without mistaking one for this operation or resetting its timer. */
// local
/** @template R @param {Pid<string>} proxy @param {bigint} deadline @caps (!io !actors) @returns {(AcrReload__ReloadSrvReply<R> | null)} */
function acr_reload__srvAwaitRpc(proxy, deadline) {
  const __xar_msg = recvTimeout(acr_reload__remainingMs(deadline)); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvRpcDone")) {
      const p = __xar_m.proxy;
      const answer = __xar_m.reply;
      if (al_equal(p, proxy)) {
        return answer;
      } else if ((acr_reload__remainingMs(deadline) === 0n)) {
        return null;
      } else {
        return acr_reload__srvAwaitRpc(proxy, deadline);
      }
    }
    return null;
  }
}

/** Use a small bounded grace for scheduling the proxy's final reply. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {((a0: Pid<AcrReload__ReloadSrvReply<R>>) => boolean)} request @param {bigint} deadline @caps (!io !actors !try) @returns {(AcrReload__ReloadSrvReply<R> | null)} */
function acr_reload__srvRpc(srv, request, deadline) {
  const me = self();
  const proxy = spawn(
    (() => {
      return acr_reload__srvRpcProxy(srv, request, me, deadline);
    }),
    null
  );
  return acr_reload__srvAwaitRpc(proxy, al_wrap((deadline + 100000000n)));
}

/**
 * Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
 * timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
 */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {Q} req @param {bigint} timeoutMs @caps (!io !actors !try) @returns {res.Result<R, string>} */
function acr_reload__reloadCallResult(srv, req, timeoutMs) {
  if ((timeoutMs < 0n)) {
    return res.err("reload: call timeout must be non-negative");
  } else if ((timeoutMs === 0n)) {
    return res.err("reload: call timed out (zero timeout; request not sent)");
  } else {
    const reply = acr_reload__srvRpc(srv, ((from) => {
      return send(srv, AcrReload__SrvCall(0n, from, req));
    }), acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 0n)));
    const err = "reload: call timed out or server unavailable";
    if ((reply === null)) {
      return res.err(err);
    } else {
      const __xar_m = reply;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvCallReply")) {
        const val = __xar_m.val;
        return res.ok(val);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvCallFailed")) {
        const reason = __xar_m.reason;
        return res.err(reason);
      }
      return res.err(err);
    }
  }
}

/** Preserve the optional-value call API, rejecting negative timeouts without sending anything. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {Q} req @param {bigint} timeoutMs @caps (!io !actors !try) @returns {(R | null)} */
function acr_reload__reloadCall(srv, req, timeoutMs) {
  const __xar_m = acr_reload__reloadCallResult(srv, req, timeoutMs);
  if (false) {
    return val;
  }
  return null;
}

/** Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {K} msg @caps !actors @returns {boolean} */
function acr_reload__reloadCast(srv, msg) {
  return send(srv, AcrReload__SrvCast(msg));
}

/** Use the deadline computed before enqueue for both the server and its caller. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {string} vsn @param {X} extra @param {bigint} timeoutMs @param {bigint} canary @param {(Pid<string> | null)} owner @param {boolean} down @caps (!io !actors !try) @returns {res.Result<string, string>} */
function acr_reload__requestUpgrade(srv, vsn, extra, timeoutMs, canary, owner, down) {
  const deadline = acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 5000n));
  const window = acr_reload__boundedMs(canary, 0n);
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvUpgrade(0n, from, vsn, extra, deadline, window, owner, down));
  }), al_wrap((deadline + 100000000n)));
  const err = "reload: upgrade reply timed out or server unavailable";
  if ((reply === null)) {
    return res.err(err);
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvUpgradeReply")) {
      const outcome = __xar_m.res;
      return outcome;
    }
    return res.err(err);
  }
}

/** Migrate and health-check under one caller deadline, optionally protecting canary writes. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {string} vsn @param {X} extra @param {bigint} timeoutMs @param {bigint} canaryMs @caps (!io !actors !try) @returns {res.Result<string, string>} */
function acr_reload__reloadUpgrade(srv, vsn, extra, timeoutMs, canaryMs) {
  return acr_reload__requestUpgrade(srv, vsn, extra, timeoutMs, canaryMs, null, null);
}

/** Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {string} vsn @param {X} extra @param {bigint} timeoutMs @caps (!io !actors !try) @returns {res.Result<string, string>} */
function acr_reload__reloadDowngrade(srv, vsn, extra, timeoutMs) {
  return acr_reload__requestUpgrade(srv, vsn, extra, timeoutMs, 0n, null, true);
}

/** Reserve or suspend only while this request's deadline and requested lease are still live. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @param {bigint} leaseMs @param {(Pid<string> | null)} owner @param {boolean} hold @caps (!io !actors !try) @returns {boolean} */
function acr_reload__requestSuspend(srv, timeoutMs, leaseMs, owner, hold) {
  const deadline = acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 5000n));
  const lease = acr_reload__deadlineIn(leaseMs);
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvSuspend(0n, from, deadline, lease, owner, hold));
  }), deadline);
  if ((reply === null)) {
    return null;
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvBoolReply")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }
}

/** Buffer business traffic until explicitly resumed or the positive suspend lease elapses. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @param {bigint} leaseMs @caps (!io !actors !try) @returns {boolean} */
function acr_reload__reloadSuspendLease(srv, timeoutMs, leaseMs) {
  return (
    (leaseMs > 0n)
      ? acr_reload__requestSuspend(srv, timeoutMs, acr_reload__boundedMs(leaseMs, 30000n), null, true)
      : null
  );
}

/** Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @caps (!io !actors !try) @returns {boolean} */
function acr_reload__reloadSuspend(srv, timeoutMs) {
  return acr_reload__reloadSuspendLease(srv, timeoutMs, 30000n);
}

/** End a reservation only for its owner and never release an unrestored abort snapshot. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @param {(Pid<string> | null)} owner @param {boolean} commit @caps (!io !actors !try) @returns {boolean} */
function acr_reload__requestResume(srv, timeoutMs, owner, commit) {
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvResume(0n, from, owner, commit));
  }), acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 5000n)));
  if ((reply === null)) {
    return null;
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvBoolReply")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }
}

/** Resume pending work in FIFO order without waiting for handlers to finish. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @caps (!io !actors !try) @returns {boolean} */
function acr_reload__reloadResume(srv, timeoutMs) {
  return acr_reload__requestResume(srv, timeoutMs, null, null);
}

/** Query committed live status, or return nil if the server does not respond. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @caps (!io !actors !try) @returns {(AcrReload__ReloadStatus | null)} */
function acr_reload__reloadStatus(srv, timeoutMs) {
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvGetStatus(0n, from));
  }), acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 5000n)));
  if ((reply === null)) {
    return null;
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvStatusReply")) {
      const st = __xar_m.status;
      return st;
    }
    return null;
  }
}

/** Stop at the next FIFO control opportunity, even when business traffic is suspended. */
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {bigint} timeoutMs @caps (!io !actors !try) @returns {boolean} */
function acr_reload__reloadServerStop(srv, timeoutMs) {
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvStop(0n, from));
  }), acr_reload__deadlineIn(acr_reload__boundedMs(timeoutMs, 5000n)));
  if ((reply === null)) {
    return null;
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvStopped")) {
      return true;
    }
    return null;
  }
}

/** Kill servers started by a fleet start that failed part-way, so no orphan keeps running. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} srvs @caps !actors @returns {boolean} */
function acr_reload__fleetKillAll(srvs) {
  if ((srvs === null)) {
    return true;
  } else {
    sup.exitActor(head(srvs), sym("kill"));
    return acr_reload__fleetKillAll(tail(srvs));
  }
}

/**
 * Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
 * started are killed before the error is returned.
 */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} initVsn @param {S} initState @param {bigint} rem @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} acc @caps (!io !actors !try) @returns {res.Result<readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[], string>} */
function acr_reload__fleetStartLoop(reg, initVsn, initState, rem, acc) {
  if ((rem <= 0n)) {
    return res.ok(reverse(acc));
  } else {
    const __xar_m = acr_reload__reloadServerStart(reg, initVsn, initState);
    if (false) {
      acr_reload__fleetKillAll(acc);
      return res.err(e);
    }
    if (false) {
      return acr_reload__fleetStartLoop(reg, initVsn, initState, al_wrap((rem - 1n)), cons(srv, acc));
    }
    return null;
  }
}

/** Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none). */
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {string} initVsn @param {S} initState @param {bigint} count @caps (!io !actors !try) @returns {res.Result<readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[], string>} */
function acr_reload__reloadFleetStart(reg, initVsn, initState, count) {
  if ((count <= 0n)) {
    return res.err("reload-fleet-start: count must be positive");
  } else {
    return acr_reload__fleetStartLoop(reg, initVsn, initState, count, null);
  }
}

/** Stop all worker actors in a fleet. */
/** @template S, Q, R, K, X @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} workers @param {bigint} timeoutMs @caps (!io !actors !try) @returns {boolean} */
function acr_reload__reloadFleetStop(workers, timeoutMs) {
  if ((workers === null)) {
    return true;
  } else {
    acr_reload__reloadServerStop(head(workers), timeoutMs);
    return acr_reload__reloadFleetStop(tail(workers), timeoutMs);
  }
}

/** Pair each worker with its rollout state, preserving input order in the final report. */
/** @template S, Q, R, K, X */
class AcrReload__FleetItem {
  constructor(worker, reserved, upgrade, error) {
    this.worker = worker;
    this.reserved = reserved;
    this.upgrade = upgrade;
    this.error = error;
    Object.freeze(this);
  }
}

/** True when some pid occurs twice in the worker list. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} workers @returns {boolean} */
function acr_reload__fleetDupP(workers) {
  if ((workers === null)) {
    return null;
  } else if (al_truthy(member(head(workers), tail(workers)))) {
    return true;
  } else {
    return acr_reload__fleetDupP(tail(workers));
  }
}

/** Reserve and query every worker before starting migration; nil status is a failure, not a skip. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} workers @param {Pid<string>} owner @param {bigint} timeout @param {bigint} leaseMs @param {boolean} probeFirst @param {boolean} blocked @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} rev @caps (!io !actors !try) @returns {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} */
function acr_reload__fleetReserve(workers, owner, timeout, leaseMs, probeFirst, blocked, rev) {
  if ((workers === null)) {
    return reverse(rev);
  } else {
    const w = head(workers);
    const status = (al_truthy(blocked) ? null : acr_reload__reloadStatus(w, timeout));
    const reserved = (
      (!(status === null))
        ? acr_reload__requestSuspend(w, timeout, leaseMs, owner, al_bool((!al_truthy(probeFirst))))
        : null
    );
    const err = (al_truthy(blocked) ? "" : ((status === null) ? "worker status unavailable" : ((!al_truthy(reserved)) ? "worker reservation failed" : "")));
    const row = acr_reload__makeFleetitem(w, reserved, sym("not-attempted"), err);
    return acr_reload__fleetReserve(tail(workers), owner, timeout, leaseMs, null, (al_truthy(blocked) ? blocked : al_bool((!al_truthy(reserved)))), cons(row, rev));
  }
}

/** Find the first failed phase, retaining other workers' independent outcomes in the report. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} items @returns {string} */
function acr_reload__fleetFirstError(items) {
  if ((items === null)) {
    return "";
  } else if ((!(al_equal(acr_reload__fleetitemError(head(items)), "")))) {
    return acr_reload__fleetitemError(head(items));
  } else {
    return acr_reload__fleetFirstError(tail(items));
  }
}

/** Catch probe exceptions and verify the canary still serves the new version after the probe. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} w @param {string} target @param {bigint} timeout @param {(((a0: AcrReload__ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null)} probe @caps (!io !actors !try) @returns {string} */
function acr_reload__fleetProbe(w, target, timeout, probe) {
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
          return acr_reload__tryErrStr(tr);
        }
      })()
  );
  if ((!(al_equal(err, "")))) {
    return err;
  } else {
    const status = acr_reload__reloadStatus(w, timeout);
    if ((status === null)) {
      return "canary status unavailable";
    } else if ((!(al_eq(target, acr_reload__reloadstatusVersion(status))))) {
      return "canary rolled back";
    } else {
      return "";
    }
  }
}

/** Upgrade held workers; only the first canary is allowed to serve traffic before the decision. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} items @param {Pid<string>} owner @param {string} target @param {X} extra @param {bigint} timeout @param {bigint} leaseMs @param {bigint} canaryMs @param {boolean} probeFirst @param {(((a0: AcrReload__ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null)} probe @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} rev @caps (!io !actors !try) @returns {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} */
function acr_reload__fleetMigrate(items, owner, target, extra, timeout, leaseMs, canaryMs, probeFirst, probe, rev) {
  if ((items === null)) {
    return reverse(rev);
  } else {
    const row = head(items);
    const w = acr_reload__fleetitemWorker(row);
    const __xar_m = acr_reload__requestUpgrade(w, target, extra, timeout, canaryMs, owner, null);
    if (false) {
      return append(reverse(cons(acr_reload__makeFleetitem(w, true, sym("failed"), e), rev)), tail(items));
    }
    if (false) {
      const probeErr = (al_truthy(probeFirst) ? acr_reload__fleetProbe(w, target, timeout, probe) : "");
      const err = (
        (al_truthy(probeFirst) &&
          (!(al_truthy(acr_reload__requestSuspend(w, timeout, leaseMs, owner, true)))) &&
          al_equal(probeErr, ""))
          ? "canary could not be held"
          : probeErr
      );
      const next = acr_reload__makeFleetitem(w, true, sym("upgraded"), err);
      if (al_equal(err, "")) {
        return acr_reload__fleetMigrate(tail(items), owner, target, extra, timeout, leaseMs, canaryMs, null, probe, cons(next, rev));
      } else {
        return append(reverse(cons(next, rev)), tail(items));
      }
    }
    return null;
  }
}

/** Ensure the held worker still belongs to this transaction when checking its version. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {Pid<string>} owner @param {bigint} timeout @caps (!io !actors !try) @returns {(AcrReload__ReloadStatus | null)} */
function acr_reload__requestFleetStatus(srv, owner, timeout) {
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvGetFleetStatus(0n, from, owner));
  }), acr_reload__deadlineIn(timeout));
  if ((reply === null)) {
    return null;
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvStatusReply")) {
      const st = __xar_m.status;
      return st;
    }
    return null;
  }
}

/** Check every held worker and reject missing status or uncommitted versions before publication. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} items @param {Pid<string>} owner @param {string} target @param {bigint} timeout @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} rev @caps (!io !actors !try) @returns {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} */
function acr_reload__fleetReady(items, owner, target, timeout, rev) {
  if ((items === null)) {
    return reverse(rev);
  } else {
    const row = head(items);
    const w = acr_reload__fleetitemWorker(row);
    const st = acr_reload__requestFleetStatus(w, owner, timeout);
    const err = ((st === null) ? "worker status unavailable before commit" : ((!al_truthy(acr_reload__reloadstatusSuspended(st))) ? "worker lost its suspension before commit" : (((!(al_eq(acr_reload__reloadstatusVersion(st), target))) ||
      (!al_truthy(acr_reload__reloadstatusCanaryActive(st)))) ? "worker did not retain staged target version" : "")));
    return acr_reload__fleetReady(tail(items), owner, target, timeout, cons(acr_reload__makeFleetitem(w, true, acr_reload__fleetitemUpgrade(row), err), rev));
  }
}

/** Ask the worker to restore its own saved entry and state, and distinguish failure from no-op. */
// local
/** @template S, Q, R, K, X @param {AcrReload__ReloadSrvPid<S, Q, R, K, X>} srv @param {Pid<string>} owner @param {bigint} timeout @caps (!io !actors !try) @returns {string} */
function acr_reload__requestRestore(srv, owner, timeout) {
  const reply = acr_reload__srvRpc(srv, ((from) => {
    return send(srv, AcrReload__SrvRestoreSnapshot(0n, from, owner));
  }), acr_reload__deadlineIn(timeout));
  if ((reply === null)) {
    return sym("restore-failed");
  } else {
    const __xar_m = reply;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrReload__SrvRestored")) {
      const outcome = __xar_m.outcome;
      return outcome;
    }
    return sym("restore-failed");
  }
}

/** Verify restore and resume independently, and report unavailable versions explicitly as nil. */
// local
/** @template S, Q, R, K, X @param {readonly AcrReload__FleetItem<S, Q, R, K, X>[]} items @param {Pid<string>} owner @param {bigint} timeout @param {string} decision @param {readonly AcrReload__FleetWorkerOutcome[]} rev @caps (!io !actors !try) @returns {readonly AcrReload__FleetWorkerOutcome[]} */
function acr_reload__fleetFinish(items, owner, timeout, decision, rev) {
  if ((items === null)) {
    return reverse(rev);
  } else {
    const row = head(items);
    const w = acr_reload__fleetitemWorker(row);
    const reserved = acr_reload__fleetitemReserved(row);
    const rollback = (
      (al_truthy(reserved) && al_eq(decision, sym("aborted")))
        ? acr_reload__requestRestore(w, owner, timeout)
        : sym("not-requested")
    );
    const status = acr_reload__reloadStatus(w, timeout);
    const version = ((status === null) ? null : acr_reload__reloadstatusVersion(status));
    const resumed = ((!al_truthy(reserved)) ? sym("not-requested") : (al_eq(decision, sym("unknown")) ? sym("deferred-to-lease") : (al_truthy(acr_reload__requestResume(w, timeout, owner, al_eq(decision, sym("committed")))) ? sym("resumed") : sym("resume-failed"))));
    const outcome = acr_reload__makeFleetworkeroutcome(
      version,
      acr_reload__fleetitemUpgrade(row),
      rollback,
      resumed,
      acr_reload__fleetitemError(row)
    );
    return acr_reload__fleetFinish(tail(items), owner, timeout, decision, cons(outcome, rev));
  }
}

/** Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report. */
// local
/** @param {readonly AcrReload__FleetWorkerOutcome[]} rows @param {bigint} ups @param {bigint} backs @param {boolean} clean @returns {[bigint, bigint, boolean]} */
function acr_reload__fleetSummary(rows, ups, backs, clean) {
  if ((rows === null)) {
    return [ups, backs, clean];
  } else {
    const row = head(rows);
    const rb = acr_reload__fleetworkeroutcomeRollback(row);
    const resume = acr_reload__fleetworkeroutcomeResume(row);
    return acr_reload__fleetSummary(tail(rows), al_wrap((ups + (al_eq(acr_reload__fleetworkeroutcomeUpgrade(row), sym("upgraded")) ? 1n : 0n))), al_wrap((backs + ((al_eq(rb, sym("restored")) || al_eq(rb, sym("already-restored"))) ? 1n : 0n))), (
      al_truthy(clean)
        ? (
          al_bool((!(al_eq(rb, sym("restore-failed"))))) &&
          (
            al_bool((!(al_eq(resume, sym("resume-failed"))))) &&
            al_bool((!(acr_reload__fleetworkeroutcomeVersion(row) === null)))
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
/** @template S, Q, R, K, X @param {AcrReload__ReloadRegPid<S, Q, R, K, X>} reg @param {readonly AcrReload__ReloadSrvPid<S, Q, R, K, X>[]} workers @param {string} target @param {X} extra @param {string} strategy @param {bigint} timeoutMs @param {bigint} canaryMs @param {(((a0: AcrReload__ReloadSrvPid<S, Q, R, K, X>) => res.Result<boolean, string>) | null)} probe @caps (!io !actors !try) @returns {res.Result<AcrReload__FleetUpgradeReport, string>} */
function acr_reload__reloadFleetUpgrade(reg, workers, target, extra, strategy, timeoutMs, canaryMs, probe) {
  if ((workers === null)) {
    return res.err("reload-fleet-upgrade: empty worker fleet");
  } else if ((!(al_eq(strategy, sym("atomic")) || al_eq(strategy, sym("canary"))))) {
    return res.err("reload-fleet-upgrade: unknown strategy");
  } else if (al_truthy(acr_reload__fleetDupP(workers))) {
    return res.err("reload-fleet-upgrade: duplicate worker pid");
  } else {
    const owner = spawn(
      (() => {
        return sym("fleet-token");
      }),
      null
    );
    const timeout = ((timeoutMs <= 0n) ? 5000n : acr_reload__boundedMs(timeoutMs, 5000n));
    const leaseMs = acr_reload__boundedMs((30000n + ((8n + (10n * al_len(workers))) * timeout)), 86400000n);
    const canary = al_eq(strategy, sym("canary"));
    const old = acr_reload__reloadCurrentVersion(reg);
    const reserved = acr_reload__fleetReserve(workers, owner, timeout, leaseMs, canary, null, null);
    const migrated = (
      al_equal(acr_reload__fleetFirstError(reserved), "")
        ? acr_reload__fleetMigrate(reserved, owner, target, extra, timeout, leaseMs, canaryMs, canary, probe, null)
        : reserved
    );
    const ready = (
      al_equal(acr_reload__fleetFirstError(migrated), "")
        ? acr_reload__fleetReady(migrated, owner, target, timeout, null)
        : migrated
    );
    const reason = acr_reload__fleetFirstError(ready);
    const decision = (
      al_equal(reason, "")
        ? acr_reload__regCommitFleet(reg, owner, target, timeout)
        : sym("aborted")
    );
    const committed = al_eq(decision, sym("committed"));
    const rows = acr_reload__fleetFinish(ready, owner, timeout, decision, null);
    const [up, back, clean] = acr_reload__fleetSummary(rows, 0n, 0n, true);
    const err = ((!(al_equal(reason, ""))) ? reason : (al_eq(decision, sym("unknown")) ? "registry decision unconfirmed; cleanup deferred to lease" : ((!al_truthy(committed)) ? "registry rejected commit" : ((!al_truthy(clean)) ? "worker cleanup unconfirmed" : ""))));
    if ((al_truthy(committed) && al_truthy(clean))) {
      otp.genCast(reg, AcrReload__RegForgetFleet(owner));
    }
    acr_reload__regRecordAudit(reg, (al_truthy(committed) ? sym("fleet-upgrade") : sym("fleet-abort")), old, target, (al_truthy(committed) ? sym("ok") : sym("aborted")), (err + "; restored=" + al_str(back)));
    return res.ok(
      acr_reload__makeFleetupgradereport(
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

