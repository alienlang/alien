// [Alien pure view (js) | 73 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_map_fold(fn, init, m) { // unordered fold calling fn(acc, k, v) for each entry
  if (typeof fn !== "function") throw new TypeError("map-fold: expected function");
  if (!(m instanceof Map)) throw new TypeError("map-fold: expected map");
  let acc = init;
  for (const [k, v] of m.entries()) acc = fn(acc, k, v);
  return acc;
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

/** Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs). */
function xclShimOps() {
  return [
    ["alien_aes128_gcm_seal", "rt_zc_aes128_gcm_seal_ctx", "crypto_cabi/alien-aes128-gcm-seal", 12n],
    ["alien_aes128_gcm_open", "rt_zc_aes128_gcm_open_ctx", "crypto_cabi/alien-aes128-gcm-open", 12n],
    [
      "alien_aes128_gcm_open_noclobb",
      "rt_zc_aes128_gcm_open_noclobb_ctx",
      "crypto_cabi/alien-aes128-gcm-open-noclobb",
      12n
    ],
    ["alien_aes256_gcm_seal", "rt_zc_aes256_gcm_seal_ctx", "crypto_cabi/alien-aes256-gcm-seal", 12n],
    ["alien_aes256_gcm_open", "rt_zc_aes256_gcm_open_ctx", "crypto_cabi/alien-aes256-gcm-open", 12n],
    [
      "alien_aes256_gcm_open_noclobb",
      "rt_zc_aes256_gcm_open_noclobb_ctx",
      "crypto_cabi/alien-aes256-gcm-open-noclobb",
      12n
    ],
    [
      "alien_chacha20_poly1305_seal",
      "rt_zc_chacha20_poly1305_seal_ctx",
      "crypto_cabi/alien-chacha20-poly1305-seal",
      12n
    ],
    [
      "alien_chacha20_poly1305_open",
      "rt_zc_chacha20_poly1305_open_ctx",
      "crypto_cabi/alien-chacha20-poly1305-open",
      12n
    ],
    [
      "alien_chacha20_poly1305_open_noclobb",
      "rt_zc_chacha20_poly1305_open_noclobb_ctx",
      "crypto_cabi/alien-chacha20-poly1305-open-noclobb",
      12n
    ],
    ["alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", 4n],
    ["alien_hmac_sha256", "rt_zc_hmac_sha256_raw", "crypto_cabi/alien-hmac-sha256", 6n],
    [
      "alien_hmac_sha256_trunc",
      "rt_zc_hmac_sha256_trunc_raw",
      "crypto_cabi/alien-hmac-sha256-trunc",
      6n
    ],
    ["alien_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw", "crypto_cabi/alien-aes128-ecb-block", 6n],
    ["alien_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw", "crypto_cabi/alien-aes256-ecb-block", 6n],
    ["alien_chacha20_block", "rt_zc_chacha20_block_raw", "crypto_cabi/alien-chacha20-block", 7n],
    ["alien_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw", "crypto_cabi/alien-chacha20-hp-mask", 6n],
    ["alien_chacha20_xor", "rt_zc_chacha20_xor_raw", "crypto_cabi/alien-chacha20-xor", 9n],
    [
      "alien_aes128_ecb_ctx_init",
      "rt_zc_aes128_ecb_ctx_init",
      "crypto_cabi/alien-aes128-ecb-ctx-init",
      3n
    ],
    [
      "alien_aes128_ecb_ctx_encrypt_block",
      "rt_zc_aes128_ecb_ctx_encrypt_block",
      "crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
      5n
    ],
    [
      "alien_aes128_ecb_ctx_hp_mask",
      "rt_zc_aes128_ecb_ctx_hp_mask",
      "crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
      5n
    ],
    [
      "alien_aes128_ecb_ctx_wipe",
      "rt_zc_aes128_ecb_ctx_wipe",
      "crypto_cabi/alien-aes128-ecb-ctx-wipe",
      1n
    ],
    [
      "alien_aes256_ecb_ctx_init",
      "rt_zc_aes256_ecb_ctx_init",
      "crypto_cabi/alien-aes256-ecb-ctx-init",
      3n
    ],
    [
      "alien_aes256_ecb_ctx_encrypt_block",
      "rt_zc_aes256_ecb_ctx_encrypt_block",
      "crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
      5n
    ],
    [
      "alien_aes256_ecb_ctx_hp_mask",
      "rt_zc_aes256_ecb_ctx_hp_mask",
      "crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
      5n
    ],
    [
      "alien_aes256_ecb_ctx_wipe",
      "rt_zc_aes256_ecb_ctx_wipe",
      "crypto_cabi/alien-aes256-ecb-ctx-wipe",
      1n
    ],
    [
      "alien_aes128_gcm_ctx_init",
      "rt_zc_aes128_gcm_ctx_init",
      "crypto_cabi/alien-aes128-gcm-ctx-init",
      3n
    ],
    [
      "alien_aes128_gcm_ctx_seal",
      "rt_zc_aes128_gcm_ctx_seal_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-seal",
      11n
    ],
    [
      "alien_aes128_gcm_ctx_open",
      "rt_zc_aes128_gcm_ctx_open_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-open",
      11n
    ],
    [
      "alien_aes128_gcm_ctx_open_noclobb",
      "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
      "crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
      11n
    ],
    [
      "alien_aes128_gcm_ctx_wipe",
      "rt_zc_aes128_gcm_ctx_wipe",
      "crypto_cabi/alien-aes128-gcm-ctx-wipe",
      1n
    ],
    [
      "alien_aes256_gcm_ctx_init",
      "rt_zc_aes256_gcm_ctx_init",
      "crypto_cabi/alien-aes256-gcm-ctx-init",
      3n
    ],
    [
      "alien_aes256_gcm_ctx_seal",
      "rt_zc_aes256_gcm_ctx_seal_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-seal",
      11n
    ],
    [
      "alien_aes256_gcm_ctx_open",
      "rt_zc_aes256_gcm_ctx_open_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-open",
      11n
    ],
    [
      "alien_aes256_gcm_ctx_open_noclobb",
      "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
      "crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
      11n
    ],
    [
      "alien_aes256_gcm_ctx_wipe",
      "rt_zc_aes256_gcm_ctx_wipe",
      "crypto_cabi/alien-aes256-gcm-ctx-wipe",
      1n
    ],
    [
      "alien_hkdf_sha256_extract",
      "rt_zc_hkdf_sha256_extract_raw",
      "crypto_cabi/alien-hkdf-sha256-extract",
      6n
    ],
    [
      "alien_hkdf_sha256_expand",
      "rt_zc_hkdf_sha256_expand_raw",
      "crypto_cabi/alien-hkdf-sha256-expand",
      6n
    ],
    [
      "alien_hkdf_sha256_expand_label",
      "rt_zc_hkdf_sha256_expand_label_raw",
      "crypto_cabi/alien-hkdf-sha256-expand-label",
      8n
    ]
  ];
}

/** Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication). */
/** @returns {ReadonlyMap<unknown, unknown>} */
function xclShimOpsMap() {
  return xavListFold(
    ((m, row) => {
      return mapPut(m, head(row), row);
    }),
    new Map(),
    xclShimOps()
  );
}

/** Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name. */
// local
/** @param {string} base */
function xclShimOpFindIn(rows, base) {
  if ((rows === null)) {
    return null;
  } else if (al_equal(caar(rows), base)) {
    return head(rows);
  } else {
    return xclShimOpFindIn(tail(rows), base);
  }
}

/** Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth). */
// local
/** @param {string} base */
function xclShimOpLookup(base, smap) {
  if (mapp(smap)) {
    return (smap.get(base) ?? null);
  } else {
    return xclShimOpFindIn(xclShimOps(), base);
  }
}

/** True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`). */
/** @param {bigint} v @returns {boolean} */
function xclCsP(v) {
  return (al_bool(((v & 7n) === 7n)) && al_bool((v >= 23n)));
}

/** Encode incoming identity for register key `r`. */
/** @param {bigint} r @returns {bigint} */
function xclCsId(r) {
  return al_wrap((23n + al_wrap((8n * r))));
}

/** True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum). */
/** @param {bigint} v @returns {boolean} */
function xclVerdictP(v) {
  return (al_bool((v === 22n)) || al_bool((v === 30n)));
}

/** True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`). */
/** @param {bigint} v @returns {boolean} */
function xclTcbHiP(v) {
  return al_bool(((v & 63n) === 51n));
}

/** Tag `TCB_HI` with exact byte offset `off >= 0`. */
/** @param {bigint} off @returns {bigint} */
function xclTcbHiWithOff(off) {
  return al_wrap((51n + al_wrap((64n * al_wrap((off + 1n))))));
}

/** Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged. */
/** @param {bigint} v @returns {bigint} */
function xclTcbHiOff(v) {
  if ((al_truthy(xclTcbHiP(v)) && (v > 51n))) {
    return al_wrap(((v >> 6n) - 1n));
  } else {
    return -1n;
  }
}

/** Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1. */
/** @returns {bigint} */
function xclEaTcbOff(ea) {
  if (((ea === null) || (!(al_at(ea, 0n) === 2n)))) {
    return -1n;
  } else {
    const d = al_at(ea, 1n);
    const sub = al_at(ea, 2n);
    if ((sub === 11n)) {
      return d;
    } else if (al_truthy(xclTcbHiP(sub))) {
      const bo = xclTcbHiOff(sub);
      if ((bo >= 0n)) {
        return al_wrap((bo + d));
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/** Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1. */
/** @param {bigint} slot @returns {bigint} */
function xclA64TcSlotTcb(slot) {
  switch (slot) {
    case 0n:
    {
      return 208n;
    }
    case 1n:
    {
      return 63392n;
    }
    case 2n:
    {
      return 320n;
    }
    case 3n:
    {
      return 504n;
    }
    case 4n:
    {
      return 344n;
    }
    case 5n:
    {
      return 352n;
    }
    case 6n:
    {
      return 360n;
    }
    case 7n:
    {
      return 376n;
    }
    case 8n:
    {
      return 384n;
    }
    case 9n:
    {
      return 392n;
    }
    case 10n:
    {
      return 65496n;
    }
    case 11n:
    {
      return 200n;
    }
    case 12n:
    {
      return 216n;
    }
    case 13n:
    {
      return 224n;
    }
    case 14n:
    {
      return 70064n;
    }
    default:
    {
      return -1n;
    }
  }
}

/** Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1. */
/** @param {bigint} tcbOff @returns {bigint} */
function xclA64TcbToSlot(tcbOff) {
  switch (tcbOff) {
    case 208n:
    {
      return 0n;
    }
    case 63392n:
    {
      return 1n;
    }
    case 320n:
    {
      return 2n;
    }
    case 504n:
    {
      return 3n;
    }
    case 344n:
    {
      return 4n;
    }
    case 352n:
    {
      return 5n;
    }
    case 360n:
    {
      return 6n;
    }
    case 376n:
    {
      return 7n;
    }
    case 384n:
    {
      return 8n;
    }
    case 392n:
    {
      return 9n;
    }
    case 65496n:
    {
      return 10n;
    }
    case 200n:
    {
      return 11n;
    }
    case 216n:
    {
      return 12n;
    }
    case 224n:
    {
      return 13n;
    }
    case 70064n:
    {
      return 14n;
    }
    default:
    {
      return -1n;
    }
  }
}

/** True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`. */
/** @param {bigint} d @returns {boolean} */
function xclA64FastSaveOffP(d) {
  return (
    al_bool((d === 16n)) ||
    (
      al_bool((d === 24n)) ||
      (al_bool((d === 80n)) || (al_bool((d === 96n)) || al_bool((d === 128n))))
    )
  );
}

/**
 * Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
 * `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
 */
/** @param {string} arch */
function xclShimCsRegs(arch, pol) {
  const pk = al_at(pol, 0n);
  const sub = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
  if ((pk < 4n)) {
    return null;
  } else if (al_equal(arch, "aarch64")) {
    if ((pk === 7n)) {
      return [19n, 20n, 21n, 22n, 23n, 24n, 25n, 26n, 27n, 29n, 30n, 40n, 41n, 42n, 43n, 44n, 45n, 46n, 47n];
    } else if (((pk === 8n) && (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r"))))) {
      return [23n, 24n, 25n, 26n, 27n, 30n, 40n, 41n, 42n, 43n, 44n, 45n, 46n, 47n];
    } else if ((pk === 8n)) {
      return [19n, 20n, 21n, 22n, 23n, 24n, 25n, 26n, 27n, 30n, 40n, 41n, 42n, 43n, 44n, 45n, 46n, 47n];
    } else {
      return [19n, 20n, 21n, 22n, 23n, 24n, 25n, 26n, 27n, 28n, 29n, 30n, 40n, 41n, 42n, 43n, 44n, 45n, 46n, 47n];
    }
  } else {
    return [3n, 5n, 12n, 13n, 14n, 15n];
  }
}

/** Initial `(key . cs-id)` entry bindings for shim policy `pol`. */
/** @param {string} arch */
function xclShimCsInit(arch, pol) {
  return xclMapl(
    ((r) => {
      return cons(r, xclCsId(r));
    }),
    xclShimCsRegs(arch, pol)
  );
}

/**
 * Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
 * `pk 7..8` helpers) still holds its exact incoming identity at exit.
 */
/** @param {bigint} i */
function xclShimCsCheck(cx, i, st) {
  const pol = (cx.get("pol") ?? null);
  const pk = al_at(pol, 0n);
  const bad = xclShimCsBad(st, xclShimCsRegs((cx.get("arch") ?? null), pol), null);
  const cx1 = (
    (bad === null)
      ? cx
      : xclErrK(
        cx,
        i,
        "cs-id",
        ("callee-saved/link register not preserved at shim exit: " + stringJoin(
          xclMapl(
            ((k) => {
              return xclKname(cx, k);
            }),
            bad
          ),
          ","
        ))
      )
  );
  if (((pk === 7n) && ((!(xclRv(st, 28n) === 11n)) || (!(xclRv(st, 9n) === 35n))))) {
    return xclErrK(cx1, i, "cs-sp", "special pointer register (x28/x9) not preserved at TC helper exit");
  } else if (((pk === 8n) && ((!(xclRv(st, 28n) === 11n)) || (!(xclRv(st, 29n) === 59n))))) {
    return xclErrK(cx1, i, "cs-sp", "special pointer register (x28/x29) not preserved at outlined helper exit");
  } else {
    return cx1;
  }
}

/** Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`. */
// local
function xclShimCsBad(st, ks, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else if ((xclRv(st, head(ks)) === xclCsId(head(ks)))) {
    return xclShimCsBad(st, tail(ks), acc);
  } else {
    return xclShimCsBad(st, tail(ks), cons(head(ks), acc));
  }
}

/**
 * Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
 * `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
 * is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
 */
/** @param {string} sym_2 */
function xclShimTcHelperTrack(stPre, stPost, ins, sym_2) {
  const mem = al_at(ins, 4n);
  const dsts = al_at(ins, 2n);
  const zd = ((al_at(ins, 8n) === null) ? null : al_at(ins, 8n));
  const srcs = al_at(ins, 3n);
  const ea = ((mem === null) ? null : xclEa(stPre, mem));
  const saveP = al_equal(sym_2, "__xa_a64_tramp_tc_save");
  const restP = al_equal(sym_2, "__xa_a64_tramp_tc_rest");
  if (((!(ea === null)) &&
    (al_at(ea, 0n) === 2n) &&
    (al_at(mem, 4n) === 1n) &&
    (al_at(mem, 3n) === 8n) &&
    al_equal(dsts, [16n]))) {
    const sub = al_at(ea, 2n);
    const d = al_at(ea, 1n);
    if ((al_truthy(saveP) && ((sub === 11n) || al_truthy(xclTcbHiP(sub))))) {
      return xclSet(stPost, 88n, xclA64TcbToSlot(xclEaTcbOff(ea)));
    } else if ((al_truthy(restP) && (sub === 35n) && (d >= 0n) && (d < 120n) && ((d & 7n) === 0n))) {
      return xclSet(stPost, 88n, (d >> 3n));
    } else {
      return xclSet(stPost, 88n, -1n);
    }
  } else if (((!(ea === null)) &&
    (al_at(ea, 0n) === 2n) &&
    (al_at(mem, 4n) === 2n) &&
    (al_at(mem, 3n) === 8n) &&
    al_equal(srcs, [16n]))) {
    const sub = al_at(ea, 2n);
    const d = al_at(ea, 1n);
    const tag = xclRv(stPre, 88n);
    if ((al_truthy(saveP) &&
      (sub === 35n) &&
      (d >= 0n) &&
      (d < 120n) &&
      ((d & 7n) === 0n) &&
      (tag === (d >> 3n)))) {
      return xclSet(stPost, 87n, (xclRv(stPost, 87n) | al_wrap((1n << (tag & 63n)))));
    } else if ((al_truthy(restP) &&
      ((sub === 11n) || al_truthy(xclTcbHiP(sub))) &&
      (tag >= 0n) &&
      (tag < 15n) &&
      (xclEaTcbOff(ea) === xclA64TcSlotTcb(tag)))) {
      return xclSet(stPost, 87n, (xclRv(stPost, 87n) | al_wrap((1n << (tag & 63n)))));
    } else {
      return stPost;
    }
  } else if ((al_truthy(xclIntInP(16n, dsts)) || al_truthy(xclIntInP(16n, zd)))) {
    return xclSet(stPost, 88n, -1n);
  } else {
    return stPost;
  }
}

/**
 * Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
 * Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
 * 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
 */
/** @returns {bigint} */
function xclShimP8ReqMask(sub) {
  if (al_eq(sub, sym("entry"))) {
    return 12522508n;
  } else if (al_eq(sub, sym("exit"))) {
    return 5111808n;
  } else if (al_eq(sub, sym("catch-f"))) {
    return 120460300n;
  } else if (al_eq(sub, sym("catch-r"))) {
    return 123600896n;
  } else {
    return -1n;
  }
}

/** Clear bitmask `bits` from `m`. */
// local
/** @param {bigint} m @param {bigint} bits @returns {bigint} */
function xclBitClr(m, bits) {
  return (m & (-1n ^ bits));
}

/** Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`. */
/** @param {bigint} lo @param {bigint} end */
function xclShimInvalSbTok(st, lo, end) {
  const bv3 = al_map_get_or(al_at(st, 1n), -3n, -1n);
  const hit = (
    (xclK(bv3) === 5n)
      ? (() => {
        const blo = xclSplo(bv3);
        return (
          (al_bool((lo < al_wrap((blo + 120n)))) && al_bool((end > blo))) ||
          (al_bool((lo < al_wrap((blo + 136n)))) && al_bool((end > al_wrap((blo + 128n)))))
        );
      })()
      : null
  );
  if (al_truthy(hit)) {
    return [al_at(st, 0n), mapDel(al_at(st, 1n), -3n)];
  } else {
    return st;
  }
}

/** Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil. */
/** @param {bigint} d @param {bigint} w */
function xclShimP8BufLoadErr(st, pol, d, w) {
  const pk = ((pol === null) ? 0n : al_at(pol, 0n));
  const sub = (((!(pol === null)) && (al_len(pol) > 2n)) ? al_at(pol, 2n) : null);
  if ((pk === 7n)) {
    if (((d >= 0n) && (al_wrap((d + w)) <= 120n))) {
      return null;
    } else {
      return "TC save buffer load outside valid range";
    }
  } else if ((!(pk === 8n))) {
    return "TC save buffer load outside valid range";
  } else if (al_eq(sub, sym("entry"))) {
    return "TC save buffer load forbidden in outlined entry helper";
  } else if ((!(((d >= 0n) && (al_wrap((d + w)) <= 120n)) || ((d >= 128n) && (al_wrap((d + w)) <= 136n))))) {
    return "TC save buffer load outside valid range";
  } else if ((al_eq(sub, sym("catch-f")) || (al_eq(sub, sym("exit")) && (!(xclRv(st, 85n) === 1n))))) {
    const fastOk = al_or(
      ((w === 8n) ? xclA64FastSaveOffP(d) : null),
      () => (
        (w === 16n)
          ? (al_truthy(xclA64FastSaveOffP(d)) ? xclA64FastSaveOffP(al_wrap((d + 8n))) : null)
          : null
      )
    );
    if (al_truthy(fastOk)) {
      return null;
    } else if (al_eq(sub, sym("exit"))) {
      return "non-fast-slot TC save buffer load without proven buf[128] != 0";
    } else {
      return "TC save buffer load outside fast-path slots in catch_f";
    }
  } else {
    return null;
  }
}

/**
 * Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
 * when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
 */
/** @param {bigint} d @param {bigint} w @param {bigint} v */
function xclShimP8Tcb360Store(st, d, w, v) {
  const fl = xclRv(st, 85n);
  const m = xclRv(st, 87n);
  if ((!((d === 360n) && (w === 8n)))) {
    return cons(st, "partial or misaligned store to TCB trap IP [TCB+360]");
  } else if ((fl === 3n)) {
    if ((!(v === 155n))) {
      return cons(st, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]");
    } else if ((!((m & 5132n) === 5132n))) {
      return cons(
        st,
        "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]"
      );
    } else {
      return cons(xclSet(st, 87n, (m | 1048576n)), null);
    }
  } else if ((fl === 1n)) {
    if ((!(v === 219n))) {
      return cons(
        st,
        "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]"
      );
    } else if ((!((m & 32767n) === 32767n))) {
      return cons(
        st,
        "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]"
      );
    } else {
      return cons(xclSet(st, 87n, (m | 1048576n)), null);
    }
  } else {
    return cons(st, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]");
  }
}

/**
 * Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
 * and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
 */
/** @param {bigint} d @param {bigint} w @param {bigint} v @param {boolean} pubSc */
function xclShimP8BufStore(st, d, w, v, pubSc, sub) {
  const m0 = xclRv(st, 87n);
  const fl = xclRv(st, 85n);
  if ((!(al_eq(sub, sym("entry"))))) {
    return cons(st, "TC save buffer store forbidden outside outlined entry helper");
  } else if (((d === 128n) && (w === 8n))) {
    if ((v === xclPv(0n))) {
      return cons(xclSet(xclSet(st, 85n, 3n), 87n, (xclBitClr(m0, 1048576n) | 8454144n)), null);
    } else if (((v === 6n) || (v === 14n))) {
      const m1 = (xclBitClr(m0, 9437184n) | 65536n);
      const m2 = (((m1 & 32767n) === 32767n) ? (m1 | 8388608n) : m1);
      return cons(xclSet(xclSet(st, 85n, 1n), 87n, m2), null);
    } else {
      return cons(
        xclSet(xclSet(st, 85n, 2n), 87n, xclBitClr(m0, 9502720n)),
        "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag"
      );
    }
  } else if (((d < 136n) && (al_wrap((d + w)) > 128n))) {
    return cons(st, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag");
  } else if ((!((d >= 0n) && (al_wrap((d + w)) <= 120n)))) {
    return cons(st, "TC save buffer store outside valid range");
  } else if ((!(((d === 0n) && ((v === 19n) || al_truthy(pubSc))) ||
    ((d === 48n) && (al_truthy(xclGlobalP(v)) || al_truthy(pubSc))) ||
    al_truthy(pubSc)))) {
    return cons(st, "invalid value stored to TC save buffer");
  } else {
    const s0 = (d >> 3n);
    const s1 = (al_wrap((d + al_wrap((w - 1n)))) >> 3n);
    const smask = al_wrap((al_wrap((1n << (al_wrap((s1 + 1n)) & 63n))) - al_wrap((1n << (s0 & 63n)))));
    const clr = ((fl === 1n) ? (smask | 9437184n) : smask);
    return cons(xclSet(st, 87n, xclBitClr(m0, clr)), null);
  }
}

/** Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0. */
// local
/** @param {bigint} to_2 @returns {bigint} */
function xclShimP8TcbBit(sub, to_2) {
  if ((to_2 === 70040n)) {
    return 131072n;
  } else if ((to_2 === 208n)) {
    if (al_eq(sub, sym("catch-r"))) {
      return 0n;
    } else {
      return 2097152n;
    }
  } else if (al_eq(sub, sym("entry"))) {
    if ((to_2 === 344n)) {
      return 262144n;
    } else if ((to_2 === 352n)) {
      return 524288n;
    } else {
      return 0n;
    }
  } else {
    if ((to_2 === 70016n)) {
      return 262144n;
    } else if ((to_2 === 70024n)) {
      return 524288n;
    } else if ((al_eq(sub, sym("catch-r")) && (to_2 === 70048n))) {
      return 1048576n;
    } else {
      return 0n;
    }
  }
}

/** Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`). */
function xclShimP8Track(stPre, stPost, ins, sub) {
  const mem = al_at(ins, 4n);
  const dsts = al_at(ins, 2n);
  const zd = ((al_at(ins, 8n) === null) ? null : al_at(ins, 8n));
  const srcs = al_at(ins, 3n);
  const ea = ((mem === null) ? null : xclEa(stPre, mem));
  const entP = al_eq(sub, sym("entry"));
  const rstP = (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-f")));
  if (((!(ea === null)) &&
    (al_at(ea, 0n) === 2n) &&
    (al_at(mem, 4n) === 1n) &&
    (al_at(mem, 3n) === 8n) &&
    al_equal(dsts, [16n]))) {
    const s = al_at(ea, 2n);
    const d = al_at(ea, 1n);
    if ((al_truthy(entP) && ((s === 11n) || al_truthy(xclTcbHiP(s))))) {
      return xclSet(stPost, 88n, xclA64TcbToSlot(xclEaTcbOff(ea)));
    } else if ((al_truthy(rstP) && (s === 35n) && (d >= 0n) && (d < 120n) && ((d & 7n) === 0n))) {
      return xclSet(stPost, 88n, (d >> 3n));
    } else {
      return xclSet(stPost, 88n, -1n);
    }
  } else if (((!(ea === null)) &&
    (al_at(ea, 0n) === 2n) &&
    (al_at(mem, 4n) === 2n) &&
    (al_at(mem, 3n) === 8n))) {
    const s = al_at(ea, 2n);
    const d = al_at(ea, 1n);
    const tag = xclRv(stPre, 88n);
    const m0 = xclRv(stPost, 87n);
    if ((al_truthy(entP) &&
      (s === 35n) &&
      (d >= 0n) &&
      (d < 120n) &&
      ((d & 7n) === 0n) &&
      al_equal(srcs, [16n]) &&
      (tag === (d >> 3n)))) {
      const m1 = (m0 | al_wrap((1n << (tag & 63n))));
      return xclSet(stPost, 87n, (((m1 & 32767n) === 32767n) ? (m1 | 8388608n) : m1));
    } else if (((s === 11n) || al_truthy(xclTcbHiP(s)))) {
      const to_2 = xclEaTcbOff(ea);
      const cb = xclShimP8TcbBit(sub, to_2);
      const sb = (
        (al_truthy(rstP) &&
          al_equal(srcs, [16n]) &&
          (tag >= 0n) &&
          (tag < 15n) &&
          (to_2 === xclA64TcSlotTcb(tag)))
          ? al_wrap((1n << (tag & 63n)))
          : 0n
      );
      const m1 = (m0 | (cb | sb));
      const m2 = (
        (al_eq(sub, sym("exit")) && (xclRv(stPre, 85n) === 3n) && ((m1 & 2102284n) === 2102284n))
          ? (m1 | 4194304n)
          : m1
      );
      if ((m2 === m0)) {
        return stPost;
      } else {
        return xclSet(stPost, 87n, m2);
      }
    } else {
      return stPost;
    }
  } else if ((al_truthy(xclIntInP(16n, dsts)) || al_truthy(xclIntInP(16n, zd)))) {
    return xclSet(stPost, 88n, -1n);
  } else {
    return stPost;
  }
}

/** True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`. */
/** @param {bigint} i @param {bigint} n @returns {boolean} */
function xclShimHasCallKindP(im, i, n, wantCk) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const ins = (im.get(i) ?? null);
    return (
      al_bool((!(ins === null))) &&
      (al_bool((al_at(ins, 1n) === 18n)) && al_eq(al_at(ins, 10n), wantCk))
    );
  })())) {
    return true;
  } else {
    return xclShimHasCallKindP(im, al_wrap((i + 1n)), n, wantCk);
  }
}

/** Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil. */
/** @param {string} arch @param {string} name */
function xclShimPolicyWith(arch, name, smap) {
  if ((al_equal(arch, "aarch64") &&
    (al_equal(name, "__xa_a64_tramp_tc_save") || al_equal(name, "__xa_a64_tramp_tc_rest")))) {
    return [7n, 0n, null];
  } else if ((al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_entry"))) {
    return [8n, 0n, sym("entry")];
  } else if ((al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_exit"))) {
    return [8n, 0n, sym("exit")];
  } else if ((al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_catch_f"))) {
    return [8n, 0n, sym("catch-f")];
  } else if ((al_equal(arch, "aarch64") && al_equal(name, "__xa_a64_tramp_catch_r"))) {
    return [8n, 0n, sym("catch-r")];
  } else if (((al_len(name) > 11n) && al_equal(al_sub(name, 0n, 11n), "xa_lf_fast_"))) {
    const row = xclShimOpLookup(al_sub(name, 11n, al_len(name)), smap);
    if ((row === null)) {
      return null;
    } else {
      return [5n, 0n, row];
    }
  } else if (((al_len(name) > 11n) && al_equal(al_sub(name, 0n, 11n), "xa_lf_slow_"))) {
    const row = xclShimOpLookup(al_sub(name, 11n, al_len(name)), smap);
    if ((row === null)) {
      return null;
    } else {
      return [6n, 0n, row];
    }
  } else {
    const row = xclShimOpLookup(name, smap);
    if ((row === null)) {
      return null;
    } else {
      return [4n, 0n, row];
    }
  }
}

/** Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil. */
/** @param {string} arch @param {string} name */
function xclShimPolicy(arch, name) {
  return xclShimPolicyWith(arch, name, null);
}

/** List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery. */
/** @param {string} arch */
function xclShimKnownNames(arch) {
  return xclShimKnownLoop(xclShimOps(), (
    al_equal(arch, "aarch64")
      ? [
        "__xa_a64_tramp_entry",
        "__xa_a64_tramp_exit",
        "__xa_a64_tramp_catch_f",
        "__xa_a64_tramp_catch_r",
        "__xa_a64_tramp_tc_save",
        "__xa_a64_tramp_tc_rest"
      ]
      : null
  ));
}

/** Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`. */
// local
function xclShimKnownLoop(rows, acc) {
  if ((rows === null)) {
    return acc;
  } else {
    const b = caar(rows);
    return xclShimKnownLoop(tail(rows), cons(b, cons(("xa_lf_fast_" + b), cons(("xa_lf_slow_" + b), acc))));
  }
}

/** True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`). */
/** @param {bigint} v @returns {boolean} */
function xclGlobalP(v) {
  return al_bool(((v & 63n) === 27n));
}

/** Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged. */
/** @param {bigint} v @returns {bigint} */
function xclGlobalCi(v) {
  if ((al_truthy(xclGlobalP(v)) && (v > 27n))) {
    return al_wrap(((v >> 6n) - 1n));
  } else {
    return -1n;
  }
}

/** Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`). */
/** @param {bigint} ci @returns {bigint} */
function xclGlobalWithCi(ci) {
  return al_wrap((27n + al_wrap((64n * al_wrap((ci + 1n))))));
}

/**
 * Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
 * (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
 */
/** @param {bigint} wantShndx */
function xclAddrSymMapSec(syms, wantShndx) {
  return al_map_fold(((acc, nm, e) => {
    if ((vecp(e) && ((wantShndx < 0n) || ((al_len(e) > 3n) && (al_at(e, 3n) === wantShndx))))) {
      const a = al_at(e, 1n);
      const prev = (acc.get(a) ?? null);
      const nv = ((prev === null) ? nm : (al_equal(prev, nm) ? nm : sym("dup")));
      return mapPut(acc, a, nv);
    } else {
      return acc;
    }
  }), new Map(), syms);
}

/** Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering. */
function xclAddrSymMap(syms) {
  return xclAddrSymMapSec(syms, -1n);
}

/** Find section index matching `name` in ELF section header string table with strict bounds checking, or -1. */
// local
/** @param {string} s @param {bigint} shoff @param {bigint} shnum @param {bigint} shstrOff @param {bigint} i @param {string} name @returns {bigint} */
function xclFindSecNamed(s, shoff, shnum, shstrOff, i, name) {
  if ((i >= shnum)) {
    return -1n;
  } else {
    const noff = bytesU32At(s, al_wrap((shoff + al_wrap((i * 64n)))));
    const p = al_wrap((shstrOff + noff));
    if (((noff >= 0n) && (p < al_len(s)) && al_equal(xclCstr(s, p), name))) {
      return i;
    } else {
      return xclFindSecNamed(s, shoff, shnum, shstrOff, al_wrap((i + 1n)), name);
    }
  }
}

/**
 * Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
 * each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
 * Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
 */
/** @param {string} s @param {bigint} shoff @param {bigint} shnum @param {bigint} etype */
function xclElfTextRelas(s, shoff, shnum, etype) {
  const symIdx = xclFindSymtab(s, shoff, 0n, shnum);
  if ((symIdx < 0n)) {
    return [etype, new Map()];
  } else {
    const ssh = xclShdr(s, shoff, symIdx);
    const soff = al_at(ssh, 3n);
    const ssz = al_at(ssh, 4n);
    const sent = al_at(ssh, 7n);
    if (((soff < 0n) ||
      (ssz < 0n) ||
      (!(sent === 24n)) ||
      (!(al_mod(ssz, 24n) === 0n)) ||
      (al_wrap((soff + ssz)) > al_len(s)))) {
      return [etype, sym("bad")];
    } else {
      return [etype, xclElfSecRelasLoop(s, shoff, shnum, symIdx, 0n, new Map())];
    }
  }
}

/**
 * Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
 * validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
 */
// local
/** @param {string} s @param {bigint} shoff @param {bigint} shnum @param {bigint} symIdx @param {bigint} i */
function xclElfSecRelasLoop(s, shoff, shnum, symIdx, i, acc) {
  if ((i >= shnum)) {
    return acc;
  } else {
    const sh = xclShdr(s, shoff, i);
    const sty = al_at(sh, 0n);
    const roff = al_at(sh, 3n);
    const rsz = al_at(sh, 4n);
    const lk = al_at(sh, 5n);
    const info = al_at(sh, 6n);
    const rent = al_at(sh, 7n);
    if ((sty === 9n)) {
      return xclElfSecRelasLoop(s, shoff, shnum, symIdx, al_wrap((i + 1n)), mapPut(acc, info, sym("rel-bad")));
    } else if ((sty === 4n)) {
      const prev = (acc.get(info) ?? null);
      const lkOk = (al_bool((lk >= 0n)) && (al_bool((lk < shnum)) && al_bool((lk === symIdx))));
      const lsh = (al_truthy(lkOk) ? xclShdr(s, shoff, lk) : null);
      const lOk = (
        al_truthy(lkOk)
          ? (
            al_bool((al_at(lsh, 0n) === 2n)) &&
            (
              al_bool((al_at(lsh, 7n) === 24n)) &&
              (
                al_bool((al_at(lsh, 3n) >= 0n)) &&
                (
                  al_bool((al_at(lsh, 4n) >= 0n)) &&
                  (
                    al_bool((al_mod(al_at(lsh, 4n), 24n) === 0n)) &&
                    al_bool((al_wrap((al_at(lsh, 3n) + al_at(lsh, 4n))) <= al_len(s)))
                  )
                )
              )
            )
          )
          : null
      );
      const rOk = (
        al_bool((rent === 24n)) &&
        (
          al_bool((roff >= 0n)) &&
          (
            al_bool((rsz >= 0n)) &&
            (al_bool((al_mod(rsz, 24n) === 0n)) && al_bool((al_wrap((roff + rsz)) <= al_len(s))))
          )
        )
      );
      if ((al_eq(prev, sym("bad")) ||
        al_eq(prev, sym("rel-bad")) ||
        (!al_truthy(lOk)) ||
        (!al_truthy(rOk)))) {
        return xclElfSecRelasLoop(s, shoff, shnum, symIdx, al_wrap((i + 1n)), mapPut(acc, info, sym("bad")));
      } else {
        const rs = xclElfRelaLoop(s, roff, al_wrap(al_div(rsz, 24n)), al_at(lsh, 3n), al_wrap(al_div(al_at(lsh, 4n), 24n)), 0n, null);
        return xclElfSecRelasLoop(s, shoff, shnum, symIdx, al_wrap((i + 1n)), mapPut(acc, info, ((prev === null) ? rs : xavAppendFast(prev, rs))));
      }
    } else {
      return xclElfSecRelasLoop(s, shoff, shnum, symIdx, al_wrap((i + 1n)), acc);
    }
  }
}

/** Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`). */
// local
/** @param {string} s @param {bigint} roff @param {bigint} rn @param {bigint} soff @param {bigint} sn @param {bigint} i */
function xclElfRelaLoop(s, roff, rn, soff, sn, i, acc) {
  if ((i >= rn)) {
    return reverse(acc);
  } else {
    const e = al_wrap((roff + al_wrap((i * 24n))));
    const off = bytesU64At(s, e);
    const rt = bytesU32At(s, al_wrap((e + 8n)));
    const si = bytesU32At(s, al_wrap((e + 12n)));
    const addend = bytesI64At(s, al_wrap((e + 16n)));
    if ((!(al_truthy(fixnump(off)) &&
      al_truthy(fixnump(addend)) &&
      (off >= 0n) &&
      (si >= 0n) &&
      (si < sn)))) {
      return xclElfRelaLoop(s, roff, rn, soff, sn, al_wrap((i + 1n)), cons([-1n, rt, -1n, -1n, 0n, 0n], acc));
    } else {
      const se = al_wrap((soff + al_wrap((si * 24n))));
      const stType = (al_at(s, al_wrap((se + 4n))) & 15n);
      const stShndx = bytesU16At(s, al_wrap((se + 6n)));
      const stVal = bytesU64At(s, al_wrap((se + 8n)));
      if ((!al_truthy(fixnump(stVal)))) {
        return xclElfRelaLoop(s, roff, rn, soff, sn, al_wrap((i + 1n)), cons([off, rt, -1n, -1n, 0n, 0n], acc));
      } else {
        return xclElfRelaLoop(s, roff, rn, soff, sn, al_wrap((i + 1n)), cons([off, rt, stType, stShndx, stVal, addend], acc));
      }
    }
  }
}

/** Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1. */
// local
/** @param {bigint} lo @param {bigint} hi @param {bigint} relOff @returns {bigint} */
function xclFindInsBsearch(im, lo, hi, relOff) {
  if ((lo > hi)) {
    return -1n;
  } else {
    const mid = (al_wrap((lo + hi)) >> 1n);
    const ins = (im.get(mid) ?? null);
    const ioff = al_at(ins, 11n);
    const ilen = al_at(ins, 0n);
    if ((relOff < ioff)) {
      return xclFindInsBsearch(im, lo, al_wrap((mid - 1n)), relOff);
    } else if ((relOff >= al_wrap((ioff + ilen)))) {
      return xclFindInsBsearch(im, al_wrap((mid + 1n)), hi, relOff);
    } else {
      return mid;
    }
  }
}

/** Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1. */
// local
/** @param {bigint} n @param {bigint} relOff @returns {bigint} */
function xclFindInsAtOff(im, om, n, relOff) {
  const exact = (om.get(relOff) ?? null);
  if (al_truthy(fixnump(exact))) {
    return exact;
  } else {
    return xclFindInsBsearch(im, 0n, al_wrap((n - 1n)), relOff);
  }
}

/**
 * Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
 * (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
 * intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
 */
/** @param {bigint} symShndx @param {bigint} n @param {bigint} addr @param {bigint} size @param {string} arch @param {bigint} pk */
function xclShimCheckRelas(relInfo, symShndx, im, om, n, addr, size, arch, pk, asym) {
  if (((relInfo === null) || (!vecp(relInfo)))) {
    return [new Map(), null, null];
  } else {
    const etype = al_at(relInfo, 0n);
    const secMap = al_at(relInfo, 1n);
    if ((!(etype === 1n))) {
      return [new Map(), null, null];
    } else if (al_eq(secMap, sym("bad"))) {
      return [new Map(), null, [": corrupt relocation/symtab section in ET_REL object"]];
    } else if ((symShndx < 0n)) {
      return [new Map(), null, null];
    } else {
      const relas = (secMap.get(symShndx) ?? null);
      if (al_eq(relas, sym("bad"))) {
        return [new Map(), null, [": corrupt SHT_RELA section in ET_REL object"]];
      } else if (al_eq(relas, sym("rel-bad"))) {
        return [new Map(), null, [": unsupported SHT_REL section targeting shim section (fail closed)"]];
      } else {
        return xclShimRelaLoop(relas, symShndx, im, om, n, addr, al_wrap((addr + size)), arch, pk, asym, new Map(), new Map(), null, null);
      }
    }
  }
}

/** Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection). */
// local
/** @param {string} arch @param {bigint} rt @returns {bigint} */
function xclRelaPatchWidth(arch, rt) {
  if ((rt === 0n)) {
    return 0n;
  } else if (al_equal(arch, "aarch64")) {
    if (((rt === 258n) || (rt === 262n) || ((rt >= 273n) && (rt <= 313n)))) {
      return 4n;
    } else {
      return 8n;
    }
  } else if (((rt === 14n) || (rt === 15n))) {
    return 1n;
  } else if (((rt === 12n) || (rt === 13n))) {
    return 2n;
  } else if (((rt === 2n) ||
    (rt === 3n) ||
    (rt === 4n) ||
    (rt === 9n) ||
    (rt === 10n) ||
    (rt === 11n) ||
    (rt === 41n) ||
    (rt === 42n))) {
    return 4n;
  } else {
    return 8n;
  }
}

/**
 * True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
 * of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
 */
// local
/** @param {boolean} a64 @param {bigint} rt @param {bigint} stTy @param {bigint} stSh @param {bigint} textIdx @param {bigint} relOff @param {bigint} pwid @returns {boolean} */
function xclShimRelaFieldOkP(a64, rt, stTy, stSh, textIdx, relOff, pwid, ins) {
  if (((ins === null) || (!(stTy === 3n)))) {
    return null;
  } else {
    const op = al_at(ins, 1n);
    const mem = al_at(ins, 4n);
    const txt = al_at(ins, 6n);
    const ioff = al_at(ins, 11n);
    const ilen = al_at(ins, 0n);
    return (
      (relOff >= ioff)
        ? (
          (al_wrap((relOff + pwid)) <= al_wrap((ioff + ilen)))
            ? (
              al_truthy(a64)
                ? (
                  al_bool((relOff === ioff)) &&
                  (
                    al_bool((ilen === 4n)) &&
                    (
                      (al_bool((rt === 275n)) && (al_bool((op === 12n)) && al_equal(txt, "adrp"))) ||
                      (al_bool((rt === 277n)) && (al_bool((op === 11n)) && al_equal(txt, "add")))
                    )
                  )
                )
                : (
                  al_bool((rt === 2n)) &&
                  (
                    al_bool((pwid === 4n)) &&
                    (
                      al_bool((relOff === al_wrap((al_wrap((ioff + ilen)) - 4n)))) &&
                      (
                        al_bool((!(mem === null))) &&
                        (
                          al_bool((al_at(mem, 0n) === -2n)) &&
                          (
                            (
                              al_bool((op === 12n)) ||
                              (al_bool((op === 1n)) || (al_bool((op === 0n)) && al_equal(txt, "mov")))
                            ) &&
                            (al_bool((!(stSh === textIdx))) || al_bool((op === 12n)))
                          )
                        )
                      )
                    )
                  )
                )
            )
            : null
        )
        : null
    );
  }
}

/** Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation. */
// local
/** @param {bigint} textIdx @param {bigint} n @param {bigint} addr @param {bigint} end @param {string} arch @param {bigint} pk */
function xclShimRelaLoop(relas, textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs) {
  if ((relas === null)) {
    return [cm, leaders, reverse(errs)];
  } else {
    const r = head(relas);
    const roff = al_at(r, 0n);
    const rt = al_at(r, 1n);
    const stTy = al_at(r, 2n);
    const stSh = al_at(r, 3n);
    const stVal = al_at(r, 4n);
    const addend = al_at(r, 5n);
    const pwid = xclRelaPatchWidth(arch, rt);
    const rend = ((roff < 0n) ? -1n : al_wrap((roff + pwid)));
    if ((roff < 0n)) {
      return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", errs));
    } else if (((pwid <= 0n) || (roff >= end) || (rend <= addr))) {
      return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs);
    } else if (((roff < addr) || (rend > end))) {
      return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
        (": SHT_RELA patch span [0x" + xclHex(roff) + "..0x" + xclHex(rend) + ") partially overlaps audited symbol boundary"),
        errs
      ));
    } else {
      const relOff = al_wrap((roff - addr));
      const ii = xclFindInsAtOff(im, om, n, relOff);
      const ins = ((ii >= 0n) ? (im.get(ii) ?? null) : null);
      const op = ((ins === null) ? -1n : al_at(ins, 1n));
      const a64 = al_equal(arch, "aarch64");
      const kindOk = xclShimRelaFieldOkP(a64, rt, stTy, stSh, textIdx, relOff, pwid, ins);
      if ((!al_truthy(kindOk))) {
        return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
          ("+0x" + xclHex(relOff) + ": forbidden or unmodeled SHT_RELA relocation (type " + al_str(rt) + ", sym-type " + al_str(stTy) + ") on op " + al_str(op)),
          errs
        ));
      } else if ((stSh === textIdx)) {
        const tgt = (al_truthy(a64) ? al_wrap((stVal + addend)) : al_wrap((al_wrap((stVal + addend)) + 4n)));
        const tnm = ((asym === null) ? null : (asym.get(tgt) ?? null));
        const inFn = (al_bool((tgt > addr)) && al_bool((tgt < end)));
        const ti = (al_truthy(inFn) ? (om.get(al_wrap((tgt - addr))) ?? null) : null);
        if ((!((pk === 6n) || (pk === 8n)))) {
          return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(("+0x" + xclHex(relOff) + ": .text relocation forbidden outside slow shim"), errs));
        } else if ((al_truthy(inFn) && (!(ti === null)))) {
          const seenP = al_bool(lset.has(ti));
          return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, mapPut(cm, ii, ti), (al_truthy(seenP) ? lset : mapPut(lset, ti, true)), (al_truthy(seenP) ? leaders : cons(ti, leaders)), errs);
        } else if (al_equal(tnm, "rt_bad_ret")) {
          return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs);
        } else {
          return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(("+0x" + xclHex(relOff) + ": unallowlisted .text relocation target 0x" + xclHex(tgt)), errs));
        }
      } else {
        return xclShimRelaLoop(tail(relas), textIdx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs);
      }
    }
  }
}

/** Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0. */
/** @returns {bigint} */
function xclShimNargs(pol) {
  const pk = al_at(pol, 0n);
  if ((((pk === 5n) || (pk === 6n)) && (al_len(pol) > 2n) && (!(al_at(pol, 2n) === null)))) {
    return nth(3n, al_at(pol, 2n));
  } else {
    return 0n;
  }
}

/** True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`. */
/** @param {string} arch @param {bigint} lo @param {bigint} end @returns {boolean} */
function xclShimStackArgOkP(arch, pol, lo, end) {
  const na = xclShimNargs(pol);
  if (al_equal(arch, "aarch64")) {
    return (
      al_bool((na > 8n)) &&
      (
        al_bool((lo >= 0n)) &&
        (
          al_bool((end <= al_wrap((8n * al_wrap((na - 8n)))))) &&
          (
            al_bool(((lo & 7n) === 0n)) &&
            (al_bool((al_wrap((end - lo)) === 8n)) || al_bool((al_wrap((end - lo)) === 16n)))
          )
        )
      )
    );
  } else {
    return (
      al_bool((na > 6n)) &&
      (
        al_bool((lo >= 8n)) &&
        (
          al_bool((end <= al_wrap((8n + al_wrap((8n * al_wrap((na - 6n)))))))) &&
          (al_bool(((lo & 7n) === 0n)) && al_bool((al_wrap((end - lo)) === 8n)))
        )
      )
    );
  }
}

/**
 * Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
 * Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
 */
/** @param {bigint} op @returns {bigint} */
function xclShimExtBranchKind(pol, op, tnm) {
  const pk = al_at(pol, 0n);
  const row = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
  if (((tnm === null) || (!stringp(tnm)) || (pk < 4n))) {
    return -1n;
  } else if (((pk === 4n) &&
    ((op === 3n) || (op === 4n)) &&
    (!(row === null)) &&
    al_equal(tnm, ("xa_lf_slow_" + nth(0n, row))))) {
    return -2n;
  } else if (((pk === 5n) &&
    (op === 5n) &&
    (!(row === null)) &&
    (nth(3n, row) <= 6n) &&
    al_equal(tnm, nth(1n, row)))) {
    return -2n;
  } else if ((((pk === 6n) || (pk === 8n)) && al_equal(tnm, "rt_err_catch_depth"))) {
    return -3n;
  } else {
    return -1n;
  }
}

/**
 * Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
 * Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
 */
/** @param {string} arch */
function xclShimCallKind(arch, pol, tnm) {
  const pk = al_at(pol, 0n);
  const row = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
  if (((tnm === null) || (!stringp(tnm)))) {
    return null;
  } else if (((pk === 5n) && (!(row === null)) && (nth(3n, row) > 6n) && al_equal(tnm, nth(1n, row)))) {
    return sym("rt-zc");
  } else if (((pk === 8n) && al_equal(arch, "aarch64"))) {
    const sub = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
    if (al_eq(sub, sym("entry"))) {
      return null;
    } else if ((al_equal(tnm, "__xa_a64_tramp_tc_rest") &&
      (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-r"))))) {
      return sym("tc-rest");
    } else if (((al_equal(tnm, "rt_ffi_set_last_err_val") || al_equal(tnm, "rt_ffi_set_last_err_val_h")) &&
      (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r"))))) {
      return sym("cleanup-err");
    } else if ((al_equal(tnm, "rt_arena_unwind_to_depth") &&
      (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r"))))) {
      return sym("cleanup-arena");
    } else if (al_equal(tnm, "rt_ffi_cleanup_unwind")) {
      return sym("cleanup-unw");
    } else if ((al_equal(tnm, "rt_lib_exit_maybe_trim") && al_eq(sub, sym("exit")))) {
      return sym("cleanup-trim");
    } else {
      return null;
    }
  } else if ((!(pk === 6n))) {
    return null;
  } else if ((al_equal(tnm, "rt_lib_enter") || al_equal(tnm, "rt_lib_attach_tc"))) {
    return sym("tc-init");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_tc_save"))) {
    return sym("tc-save");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_tc_rest"))) {
    return sym("tc-rest");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_entry"))) {
    return sym("tramp-entry");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_exit"))) {
    return sym("tramp-exit");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_catch_f"))) {
    return sym("tramp-catch-f");
  } else if ((al_equal(arch, "aarch64") && al_equal(tnm, "__xa_a64_tramp_catch_r"))) {
    return sym("tramp-catch-r");
  } else if ((al_equal(tnm, "rt_ffi_u64_to_val") || al_equal(tnm, "rt_ffi_i64_to_val"))) {
    return sym("ffi-box");
  } else if (al_equal(tnm, "rt_ffi_val_to_i64")) {
    return sym("ffi-unbox");
  } else if (((!(row === null)) && al_equal(tnm, nth(2n, row)))) {
    if ((al_truthy(xavStrEndsWithP(tnm, "-open")) || al_truthy(xavStrEndsWithP(tnm, "-open-noclobb")))) {
      return sym("export-open");
    } else {
      return sym("export");
    }
  } else if ((al_equal(tnm, "rt_ffi_set_last_err_val") || al_equal(tnm, "rt_ffi_set_last_err_val_h"))) {
    return sym("cleanup-err");
  } else if (al_equal(tnm, "rt_arena_unwind_to_depth")) {
    return sym("cleanup-arena");
  } else if (al_equal(tnm, "rt_ffi_cleanup_unwind")) {
    return sym("cleanup-unw");
  } else {
    return null;
  }
}

/** Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch). */
/** @param {bigint} x @returns {boolean} */
function xclIntInP(x, xs) {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === x)) {
    return true;
  } else {
    return xclIntInP(x, tail(xs));
  }
}

/** True when any element of `xs` equals `a` or `b`. */
// local
/** @param {bigint} a @param {bigint} b @returns {boolean} */
function xclIntIn2P(a, b, xs) {
  if ((xs === null)) {
    return null;
  } else if (((head(xs) === a) || (head(xs) === b))) {
    return true;
  } else {
    return xclIntIn2P(a, b, tail(xs));
  }
}

/**
 * Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
 * `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
 */
/** @param {string} arch @param {bigint} pk */
function xclShimTcRegErr(arch, pk, ins) {
  if ((!((pk === 4n) || (pk === 5n)))) {
    return null;
  } else {
    const mem = al_at(ins, 4n);
    const ds = al_at(ins, 2n);
    const ss = al_at(ins, 3n);
    if (al_equal(arch, "aarch64")) {
      if ((al_truthy(xclIntIn2P(28n, 18n, ds)) ||
        al_truthy(xclIntIn2P(28n, 18n, ss)) ||
        ((!(mem === null)) &&
          ((al_at(mem, 0n) === 28n) ||
            (al_at(mem, 0n) === 18n) ||
            (al_at(mem, 1n) === 28n) ||
            (al_at(mem, 1n) === 18n))))) {
        return "TC-free shim must not read or write x28/x18";
      } else {
        return null;
      }
    } else if ((al_truthy(xclIntInP(15n, ds)) ||
      al_truthy(xclIntInP(15n, ss)) ||
      ((!(mem === null)) && ((al_at(mem, 0n) === 15n) || (al_at(mem, 1n) === 15n))))) {
      return "TC-free shim must not read or write r15";
    } else {
      return null;
    }
  }
}

/**
 * Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
 * (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
 */
function xclShimTcHelperErr(pol, ins) {
  const pk = al_at(pol, 0n);
  const sub = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
  const ds = al_at(ins, 2n);
  const zd = ((al_at(ins, 8n) === null) ? null : al_at(ins, 8n));
  if ((pk === 7n)) {
    if ((al_truthy(xclShimDstsP7Ok(ds)) && al_truthy(xclShimDstsP7Ok(zd)))) {
      return null;
    } else {
      return "TC save/restore helper must only write x16/x17/flags";
    }
  } else if (((pk === 8n) && al_eq(sub, sym("entry")))) {
    if ((al_truthy(xclShimDstsP8eOk(ds)) && al_truthy(xclShimDstsP8eOk(zd)))) {
      return null;
    } else {
      return "outlined tramp entry helper must only write x9..x12/x16/x17/flags";
    }
  } else {
    return null;
  }
}

/** True when every destination key in `ds` is in `{16, 17, 80}`. */
// local
/** @returns {boolean} */
function xclShimDstsP7Ok(ds) {
  if ((ds === null)) {
    return true;
  } else if (al_truthy((() => {
    const k = head(ds);
    return (al_bool((k === 16n)) || (al_bool((k === 17n)) || al_bool((k === 80n))));
  })())) {
    return xclShimDstsP7Ok(tail(ds));
  } else {
    return null;
  }
}

/** True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`. */
// local
/** @returns {boolean} */
function xclShimDstsP8eOk(ds) {
  if ((ds === null)) {
    return true;
  } else if (al_truthy((() => {
    const k = head(ds);
    return (
      (al_bool((k >= 9n)) && al_bool((k <= 12n))) ||
      (al_bool((k === 16n)) || (al_bool((k === 17n)) || al_bool((k === 80n))))
    );
  })())) {
    return xclShimDstsP8eOk(tail(ds));
  } else {
    return null;
  }
}

/** Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`). */
/** @returns {boolean} */
function xclShimFallthroughOkP(cx) {
  const pol = (cx.get("pol") ?? null);
  const pk = al_at(pol, 0n);
  const row = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
  const asym = (cx.get("asym") ?? null);
  return (
    al_bool((pk === 4n)) &&
    (
      al_bool((!(row === null))) &&
      (
        al_bool((asym === null)) ||
        al_equal((asym.get(al_wrap(((cx.get("addr") ?? null) + (cx.get("size") ?? null)))) ?? null), ("xa_lf_fast_" + nth(0n, row)))
      )
    )
  );
}

/** Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call. */
// local
function xclShimClobber(st, ks) {
  if ((ks === null)) {
    return st;
  } else {
    return xclShimClobber(xclSet(st, head(ks), 15n), tail(ks));
  }
}

/** Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call. */
// local
/** @param {boolean} allowVd @returns {boolean} */
function xclShimArgBadP(st, ks, allowVd) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy((() => {
    const v = xclRv(st, head(ks));
    return ((v === 2n) ? true : ((v === 15n) ? true : ((!al_truthy(allowVd)) ? xclVerdictP(v) : null)));
  })())) {
    return true;
  } else {
    return xclShimArgBadP(st, tail(ks), allowVd);
  }
}

/** All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64. */
// local
/** @param {boolean} a64 */
function xclShimCallClob(a64) {
  if (al_truthy(a64)) {
    return xavAppendFast(
      [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n, 16n, 17n, 30n, 80n],
      xavAppendFast(xclRange(32n, 40n, null), xclRange(48n, 64n, null))
    );
  } else {
    return xavAppendFast([0n, 1n, 2n, 6n, 7n, 8n, 9n, 10n, 11n, 80n], xclRange(16n, 80n, null));
  }
}

/**
 * Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
 * when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
 */
// local
/** @param {boolean} spOk @param {bigint} spOff */
function xclShimKillBelowSp(st, spOk, spOff) {
  const cm = al_at(st, 1n);
  const cm1 = (
    (al_len(cm) === 0n)
      ? cm
      : al_map_fold(((acc, c, v) => {
        if (((c >= 0n) && ((!al_truthy(spOk)) || (xclCoff(c) < spOff)))) {
          return mapDel(acc, c);
        } else if (((c === -3n) && ((!al_truthy(spOk)) || ((xclK(v) === 5n) && (xclSplo(v) < spOff))))) {
          return mapDel(acc, -3n);
        } else {
          return acc;
        }
      }), cm, cm)
  );
  return [al_at(st, 0n), cm1];
}

/** Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}). */
// local
/** @param {boolean} a64 */
function xclShimExportArgRegs(a64, pol) {
  const na = xclShimNargs(pol);
  if ((na === 1n)) {
    if (al_truthy(a64)) {
      return [0n];
    } else {
      return [7n];
    }
  } else if ((na === 3n)) {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n];
    } else {
      return [7n, 6n, 2n];
    }
  } else if ((na === 4n)) {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n, 3n];
    } else {
      return [7n, 6n, 2n, 1n];
    }
  } else if ((na === 5n)) {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n, 3n, 4n];
    } else {
      return [7n, 6n, 2n, 1n, 8n];
    }
  } else if ((na === 6n)) {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n, 3n, 4n, 5n];
    } else {
      return [7n, 6n, 2n, 1n, 8n, 9n];
    }
  } else if ((na === 7n)) {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n, 3n, 4n, 5n, 6n];
    } else {
      return [7n, 6n, 2n, 1n, 8n, 9n];
    }
  } else {
    if (al_truthy(a64)) {
      return [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n];
    } else {
      return [7n, 6n, 2n, 1n, 8n, 9n];
    }
  }
}

/**
 * Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
 * the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
 */
// local
/** @param {bigint} lo @param {bigint} fpv @param {bigint} sp @param {bigint} ciF @param {bigint} ciR */
function xclShimTrampEntrySt(st, lo, fpv, sp, ciF, ciR) {
  const st0 = xavListFold(
    ((acc, off) => {
      const a = al_wrap((lo + off));
      return xclCstore(acc, xclCkey(a), xclCkey(al_wrap((a + 7n))), a, al_wrap((a + 8n)), 1n, true);
    }),
    st,
    [16n, 24n, 80n, 96n, 128n]
  );
  const st1 = xclCput(xclCput(xclCput(st0, -1n, fpv), -2n, sp), -3n, xclSpv(lo, lo));
  return xclSet(xclSet(st1, 86n, ciF), 88n, ciR);
}

/**
 * True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
 * active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
 */
// local
/** @param {bigint} lo @returns {boolean} */
function xclShimTrampExitOk(st, lo) {
  return (
    (al_map_get_or(al_at(st, 1n), -3n, -1n) === xclSpv(lo, lo))
      ? (
        al_truthy(xavListAllP(
          ((off) => {
            const cj = xclCjoinRange(st, xclCkey(al_wrap((lo + off))), xclCkey(al_wrap((lo + al_wrap((off + 7n))))), 1n);
            return (
              al_bool((!(cj === 2n))) &&
              (al_bool((!(cj === 15n))) && al_bool((!al_truthy(xclVerdictP(cj)))))
            );
          }),
          [16n, 24n, 80n, 96n, 128n]
        ))
          ? al_map_fold(((ok, c, v) => {
            return (
              al_truthy(ok)
                ? (
                  (((c >= xclCkey(lo)) && (c <= xclCkey(al_wrap((lo + 119n))))) ||
                    ((c >= xclCkey(al_wrap((lo + 128n)))) && (c <= xclCkey(al_wrap((lo + 135n))))))
                    ? (al_bool((!(v === 2n))) && (al_bool((!(v === 15n))) && al_bool((!al_truthy(xclVerdictP(v))))))
                    : true
                )
                : null
            );
          }), true, al_at(st, 1n))
          : null
      )
      : null
  );
}

/**
 * Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
 * Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
 * secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
 */
function xclShimStepCall(st, ins, cx) {
  const arch = (cx.get("arch") ?? null);
  const a64 = al_equal(arch, "aarch64");
  const pol = (cx.get("pol") ?? null);
  const pk = al_at(pol, 0n);
  const ck = al_at(ins, 10n);
  const clob = xclShimCallClob(a64);
  const spK = (al_truthy(a64) ? 31n : 4n);
  const sp = xclRv(st, spK);
  const spOff = ((xclK(sp) === 5n) ? xclSplo(sp) : 1n);
  const spOk = (
    al_bool((xclK(sp) === 5n)) &&
    (
      al_bool((spOff === xclSphi(sp))) &&
      (al_bool((spOff <= 0n)) && al_bool(((spOff & 15n) === (al_truthy(a64) ? 0n : 8n))))
    )
  );
  const cs = xclSecCells(st);
  const vecKs = xclSecKeys(st, al_at((cx.get("av") ?? null), 2n), null);
  const gprKs = xclSecKeys(st, xclRange(0n, (al_truthy(a64) ? 31n : 16n), [80n]), null);
  const e0 = ((!al_truthy(spOk)) ? ["call with untracked, positive, or misaligned stack pointer"] : ((!(cs === null)) ? ["secret left on stack across shim call"] : ((!(vecKs === null)) ? ["secret left in vector register across shim call"] : ((!(gprKs === null)) ? ["secret left in GPR/flags across shim call"] : null))));
  const stK = xclShimKillBelowSp(st, spOk, spOff);
  if (al_eq(ck, sym("rt-zc"))) {
    const argk = (al_truthy(a64) ? 0n : 7n);
    const av = xclRv(st, argk);
    const lo = ((xclK(av) === 5n) ? xclSplo(av) : 1n);
    const csz = al_wrap((8n * xclShimNargs(pol)));
    const ctxOk = (
      (csz > 0n)
        ? (
          (xclK(av) === 5n)
            ? (
              (xclSplo(av) === xclSphi(av))
                ? (
                  al_truthy(spOk)
                    ? (
                      al_bool((lo >= spOff)) &&
                      (
                        al_bool((al_wrap((lo + csz)) <= 0n)) &&
                        (
                          al_bool(((lo & 3n) === 0n)) &&
                          al_bool((xclK(xclCjoinRange(stK, xclCkey(lo), xclCkey(al_wrap((lo + al_wrap((csz - 1n))))), 1n)) === 1n))
                        )
                      )
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    const e1 = (
      al_truthy(ctxOk)
        ? e0
        : cons(
          ("untracked, out-of-frame, frame-aliasing, or uninitialized/secret " + al_str(csz) + "B ctx passed to rt_zc_*"),
          e0
        )
    );
    const rv = (
      ((al_len(pol) > 2n) &&
        (!(al_at(pol, 2n) === null)) &&
        (al_truthy(xavStrEndsWithP(nth(2n, al_at(pol, 2n)), "-open")) ||
          al_truthy(xavStrEndsWithP(nth(2n, al_at(pol, 2n)), "-open-noclobb"))))
        ? 22n
        : 1n
    );
    const st1 = xclSet(xclSet(xclShimClobber(stK, clob), 0n, rv), 87n, 1n);
    return cons(xclSet(st1, 81n, -1n), e1);
  } else if (al_eq(ck, sym("tc-init"))) {
    const st0 = xclSet(xclSet(xclShimClobber(stK, clob), 0n, 11n), 87n, 1n);
    const st1 = (al_truthy(a64) ? st0 : xclSet(xclSet(st0, 2n, 43n), 85n, 1n));
    return cons(xclSet(st1, 81n, -1n), e0);
  } else if ((al_eq(ck, sym("tc-save")) || al_eq(ck, sym("tc-rest")))) {
    const sv = xclRv(st, 9n);
    const sub = ((al_len(pol) > 2n) ? al_at(pol, 2n) : null);
    const isP8Buf = (
      al_bool((pk === 8n)) &&
      (
        al_eq(ck, sym("tc-rest")) &&
        (al_bool((sv === 35n)) && (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-r"))))
      )
    );
    const p8ReentOk = (
      al_bool((!al_truthy(isP8Buf))) ||
      (al_bool((!(al_eq(sub, sym("exit"))))) || al_bool((xclRv(st, 85n) === 1n)))
    );
    const lo = ((xclK(sv) === 5n) ? xclSplo(sv) : 1n);
    const bufOk = (
      (xclRv(st, 28n) === 11n)
        ? (
          al_truthy(isP8Buf)
            ? isP8Buf
            : (
              (xclK(sv) === 5n)
                ? (
                  (xclSplo(sv) === xclSphi(sv))
                    ? (
                      al_truthy(spOk)
                        ? (
                          al_bool((lo >= spOff)) &&
                          (al_bool((al_wrap((lo + 120n)) <= 0n)) && al_bool(((lo & 7n) === 0n)))
                        )
                        : null
                    )
                    : null
                )
                : null
            )
        )
        : null
    );
    const restOk = (
      al_eq(ck, sym("tc-save"))
        ? true
        : (
          al_truthy(isP8Buf)
            ? isP8Buf
            : (
              al_truthy(bufOk)
                ? (() => {
                  const cj = xclCjoinRange(stK, xclCkey(lo), xclCkey(al_wrap((lo + 119n))), 1n);
                  return (al_bool((!(cj === 2n))) && al_bool((!(cj === 15n))));
                })()
                : null
            )
        )
    );
    const e1 = ((!al_truthy(bufOk)) ? cons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", e0) : ((!al_truthy(p8ReentOk)) ? cons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", e0) : ((!al_truthy(restOk)) ? cons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", e0) : e0)));
    const st0 = (
      (al_eq(ck, sym("tc-save")) && al_truthy(bufOk) && (!al_truthy(isP8Buf)))
        ? xclShimInvalSbTok(xclCstore(stK, xclCkey(lo), xclCkey(al_wrap((lo + 119n))), lo, al_wrap((lo + 120n)), 1n, true), lo, al_wrap((lo + 120n)))
        : stK
    );
    const st0b = (
      (al_truthy(isP8Buf) && al_truthy(p8ReentOk))
        ? xclSet(st0, 87n, (xclRv(st0, 87n) | 4194304n))
        : st0
    );
    const st1 = xclShimClobber(st0b, [16n, 17n, 30n, 80n]);
    return cons(xclSet(st1, 81n, -1n), e1);
  } else if (al_eq(ck, sym("tramp-entry"))) {
    const sv = xclRv(st, 9n);
    const fpv = xclRv(st, 29n);
    const v11 = xclRv(st, 11n);
    const v12 = xclRv(st, 12n);
    const ciF = xclGlobalCi(v11);
    const ciR = xclGlobalCi(v12);
    const lo = ((xclK(sv) === 5n) ? xclSplo(sv) : 1n);
    const ok = (
      (xclRv(st, 28n) === 11n)
        ? (
          (xclK(fpv) === 5n)
            ? (
              (xclK(sv) === 5n)
                ? (
                  (xclSplo(sv) === xclSphi(sv))
                    ? (
                      al_truthy(spOk)
                        ? (
                          al_bool((lo >= spOff)) &&
                          (
                            al_bool((al_wrap((lo + 136n)) <= 0n)) &&
                            (al_bool(((lo & 7n) === 0n)) && (al_bool((ciF >= 0n)) && al_bool((ciR >= 0n))))
                          )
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
    const e1 = (
      al_truthy(ok)
        ? e0
        : cons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", e0)
    );
    const st2 = (al_truthy(ok) ? xclShimTrampEntrySt(stK, lo, fpv, sp, ciF, ciR) : stK);
    return cons(xclSet(xclShimClobber(st2, [9n, 10n, 11n, 12n, 16n, 17n, 30n, 80n]), 81n, -1n), e1);
  } else if ((al_eq(ck, sym("tramp-exit")) ||
    al_eq(ck, sym("tramp-catch-f")) ||
    al_eq(ck, sym("tramp-catch-r")))) {
    const sv = xclRv(st, 9n);
    const lo = ((xclK(sv) === 5n) ? xclSplo(sv) : 1n);
    const bufOk = (
      (xclRv(st, 28n) === 11n)
        ? (
          (xclK(sv) === 5n)
            ? (
              (xclSplo(sv) === xclSphi(sv))
                ? (
                  al_truthy(spOk)
                    ? (
                      (lo >= spOff)
                        ? (
                          (al_wrap((lo + 136n)) <= 0n)
                            ? (((lo & 7n) === 0n) ? xclShimTrampExitOk(stK, lo) : null)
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
    const argBad = ((!(al_eq(ck, sym("tramp-exit")))) ? xclShimArgBadP(st, [0n], null) : null);
    const e1 = ((!al_truthy(bufOk)) ? cons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", e0) : (al_truthy(argBad) ? cons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", e0) : e0));
    const clob2 = (al_eq(ck, sym("tramp-exit")) ? clob : xavAppendFast([19n, 20n, 21n, 22n], clob));
    return cons(xclSet(xclShimClobber(stK, clob2), 81n, -1n), e1);
  } else if (al_eq(ck, sym("ffi-unbox"))) {
    const argk = (al_truthy(a64) ? 0n : 7n);
    const av = xclRv(st, argk);
    const e1 = ((av === 15n) ? cons("call-clobbered value passed to rt_ffi_val_to_i64", e0) : e0);
    const rv = ((al_truthy(xclVerdictP(av)) || (av === 2n)) ? 22n : 1n);
    return cons(xclSet(xclSet(xclShimClobber(stK, clob), 0n, rv), 81n, -1n), e1);
  } else if ((al_eq(ck, sym("export-open")) || al_eq(ck, sym("export")))) {
    const e1 = (
      al_truthy(xclShimArgBadP(st, xclShimExportArgRegs(a64, pol), null))
        ? cons("secret verdict or clobbered arg passed to crypto export call", e0)
        : e0
    );
    const rv = (al_eq(ck, sym("export-open")) ? 30n : 1n);
    return cons(xclSet(xclSet(xclShimClobber(stK, clob), 0n, rv), 81n, -1n), e1);
  } else if (al_eq(ck, sym("ffi-box"))) {
    const e1 = (
      al_truthy(xclShimArgBadP(st, (al_truthy(a64) ? [0n] : [7n]), null))
        ? cons("secret verdict or clobbered arg passed to public call", e0)
        : e0
    );
    return cons(xclSet(xclSet(xclShimClobber(stK, clob), 0n, 1n), 81n, -1n), e1);
  } else if ((al_eq(ck, sym("cleanup-err")) ||
    al_eq(ck, sym("cleanup-arena")) ||
    al_eq(ck, sym("cleanup-unw")) ||
    al_eq(ck, sym("cleanup-trim")))) {
    const aks = (al_eq(ck, sym("cleanup-trim")) ? null : (al_eq(ck, sym("cleanup-arena")) ? (al_truthy(a64) ? [0n, 1n] : [7n, 6n]) : (al_truthy(a64) ? [0n] : [7n])));
    const e1 = (
      al_truthy(xclShimArgBadP(st, aks, null))
        ? cons("secret verdict or clobbered arg passed to cleanup call", e0)
        : e0
    );
    const bit = (al_eq(ck, sym("cleanup-err")) ? 16777216n : (al_eq(ck, sym("cleanup-arena")) ? 33554432n : (al_eq(ck, sym("cleanup-unw")) ? 67108864n : 0n)));
    const st1 = xclShimClobber(stK, clob);
    const st2 = (((pk === 8n) && (bit > 0n)) ? xclSet(st1, 87n, (xclRv(st1, 87n) | bit)) : st1);
    return cons(xclSet(st2, 81n, -1n), e1);
  } else {
    return cons(stK, cons("unallowlisted call target in shim", e0));
  }
}

/** Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry). */
/** @param {bigint} i */
function xclShimPropCatch(cx, i, ins, stPost) {
  const pol = (cx.get("pol") ?? null);
  const pk = al_at(pol, 0n);
  const ck = al_at(ins, 10n);
  const ci = xclRv(stPost, 86n);
  const ci2 = xclRv(stPost, 88n);
  if ((!((pk === 6n) &&
    al_truthy((() => {
      switch (ck) {
        case sym("ffi-box"):
        case sym("ffi-unbox"):
        case sym("export"):
        case sym("export-open"):
        case sym("cleanup-err"):
        case sym("cleanup-arena"):
        case sym("cleanup-unw"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })()) &&
    (ci >= 0n)))) {
    return cx;
  } else {
    const a64 = al_equal((cx.get("arch") ?? null), "aarch64");
    const tfp = al_map_get_or(al_at(stPost, 1n), -1n, 1n);
    const tsp = al_map_get_or(al_at(stPost, 1n), -2n, 1n);
    if ((!((xclK(tfp) === 5n) && (xclK(tsp) === 5n)))) {
      return xclErr(cx, i, "throwing call with untracked TCB_TRAP_FP/SP for catch handler");
    } else {
      const st0 = xclSet(xclSet(stPost, 0n, 1n), 81n, -1n);
      const st1 = (al_truthy(a64) ? st0 : xclSet(xclSet(st0, 5n, tfp), 4n, tsp));
      const cx1 = xclProp(cx, ci, st1);
      if ((al_truthy(a64) && (ci2 >= 0n) && (!(ci2 === ci)))) {
        return xclProp(cx1, ci2, st1);
      } else {
        return cx1;
      }
    }
  }
}

/**
 * Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
 * `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
 */
// local
/** @param {bigint} i */
function xclShimStepSyscall(st, i, cx) {
  const im = (cx.get("ins") ?? null);
  const lead = (cx.get("lead") ?? null);
  const i1 = ((i >= 1n) ? (im.get(al_wrap((i - 1n))) ?? null) : null);
  const i2 = ((i >= 2n) ? (im.get(al_wrap((i - 2n))) ?? null) : null);
  const seqOk = (
    al_bool((!(i1 === null))) &&
    (
      al_bool((!(i2 === null))) &&
      (
        al_bool((!lead.has(i))) &&
        (
          al_bool((!(lead.has(al_wrap((i - 1n)))))) &&
          (
            al_bool((al_at(i2, 1n) === 2n)) &&
            (
              al_equal(al_at(i2, 2n), [0n]) &&
              (
                al_bool((al_at(i2, 9n) === 158n)) &&
                (
                  al_bool((al_at(i1, 1n) === 2n)) &&
                  (
                    al_equal(al_at(i1, 2n), [7n]) &&
                    (al_bool((al_at(i1, 9n) === 4097n)) && al_bool((xclRv(st, 6n) === 43n)))
                  )
                )
              )
            )
          )
        )
      )
    )
  );
  const cs = xclSecCells(st);
  const vs = xclSecKeys(st, al_at((cx.get("av") ?? null), 2n), null);
  const gs = xclSecKeys(st, xclRange(0n, 16n, [80n]), null);
  const st1 = xclSet(xclShimClobber(st, [0n, 1n, 11n, 80n]), 85n, (al_truthy(seqOk) ? 0n : 2n));
  if ((!al_truthy(seqOk))) {
    return cons(st1, ["syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"]);
  } else if (((!(cs === null)) || (!(vs === null)) || (!(gs === null)))) {
    return cons(st1, ["secret live across arch_prctl syscall"]);
  } else {
    return cons(xclSet(st1, 81n, -1n), null);
  }
}

/** Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`). */
// local
function xclShimStepGs(st, ins, av) {
  const mem = al_at(ins, 4n);
  const dir = al_at(mem, 4n);
  const disp = al_at(mem, 2n);
  const ss = al_at(ins, 3n);
  if ((!(xclRv(st, 85n) === 1n))) {
    return cons(st, ["%gs: access when %gs.base is not proven to be TCB"]);
  } else if ((dir === 1n)) {
    const lv = ((disp === 0n) ? 11n : ((disp === 208n) ? 19n : ((disp === 344n) ? al_map_get_or(al_at(st, 1n), -1n, 1n) : ((disp === 352n) ? al_map_get_or(al_at(st, 1n), -2n, 1n) : ((disp === 360n) ? 27n : ((disp === 70032n) ? 43n : 1n))))));
    return xclFinish(st, vecSet(ins, 4n, null), lv, av, null);
  } else {
    const sv = ((ss === null) ? xclPv(al_at(ins, 9n)) : xclJkeys(st, ss, -1n));
    const r = xclStoreEx(st, [2n, disp, 11n], 8n, sv, xclRv(st, 4n), 6n);
    return cons(head(r), ((tail(r) === null) ? null : [tail(r)]));
  }
}

/**
 * Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
 * `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
 */
/** @param {bigint} i */
function xclShimStepOp(st, ins, i, cx) {
  const op = al_at(ins, 1n);
  const pol = (cx.get("pol") ?? null);
  const pk = al_at(pol, 0n);
  const av = (cx.get("av") ?? null);
  const arch = (cx.get("arch") ?? null);
  const txt = al_at(ins, 6n);
  if ((op === 19n)) {
    if ((!(pk === 6n))) {
      return cons(st, ["push imm8 is only permitted in slow trampolines"]);
    } else {
      const sp = xclRv(st, 4n);
      if ((!((xclK(sp) === 5n) && (xclSplo(sp) === xclSphi(sp))))) {
        return cons(st, ["push imm8 with untracked stack pointer"]);
      } else {
        const o = al_wrap((xclSplo(sp) - 8n));
        return xclFinish(
          xclSet(st, 4n, xclSpv(o, o)),
          [0n, 0n, null, null, [4n, -1n, 0n, 8n, 2n, 1n], -1n, "", null, null, 0n, null, 0n],
          xclPv(al_at(ins, 9n)),
          av,
          null
        );
      }
    }
  } else if ((op === 20n)) {
    if ((!(pk === 6n))) {
      return cons(st, ["TC-free shim must not access %gs:"]);
    } else {
      return xclShimStepGs(st, ins, av);
    }
  } else if ((op === 21n)) {
    if ((!(pk === 6n))) {
      return cons(st, ["TC-free shim must not execute wrgsbase/syscall/lock"]);
    } else if (al_equal(txt, "syscall")) {
      return xclShimStepSyscall(st, i, cx);
    } else if (al_equal(txt, "wrgsbase")) {
      const sv = xclRv(st, head(al_at(ins, 3n)));
      if ((!(sv === 43n))) {
        return cons(xclSet(st, 85n, 2n), ["wrgsbase requires OLD_GS provenance from rt_lib_enter"]);
      } else {
        return cons(xclSet(st, 85n, 0n), null);
      }
    } else if (al_equal(txt, "rdgsbase")) {
      if ((!(xclRv(st, 85n) === 0n))) {
        return cons(
          st,
          ["rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"]
        );
      } else {
        return xclFinish(st, vecSet(ins, 4n, null), 43n, av, null);
      }
    } else if (al_equal(txt, "lock xadd")) {
      const mem = al_at(ins, 4n);
      const ea = xclEa(st, mem);
      const sv = xclRv(st, head(al_at(ins, 3n)));
      const okM = (
        (al_at(ea, 0n) === 2n)
          ? (al_truthy(xclGlobalP(al_at(ea, 2n))) ? al_bool((al_at(ea, 1n) === 0n)) : null)
          : null
      );
      const okV = (
        al_bool((!al_truthy(xclVerdictP(sv)))) &&
        (
          al_bool((!(sv === 15n))) &&
          (
            al_bool((xclK(sv) === 1n)) ||
            (al_bool((sv === 6n)) || (al_bool((sv === 14n)) || al_bool((sv === 38n))))
          )
        )
      );
      if ((!al_truthy(okM))) {
        return cons(st, ["lock xadd must target a public GLOBAL address"]);
      } else if ((!al_truthy(okV))) {
        return cons(st, ["lock xadd operand must be a public scalar"]);
      } else {
        return xclFinish(st, vecSet(ins, 4n, null), 1n, av, null);
      }
    } else {
      return cons(st, [("unmodeled op 21: " + txt)]);
    }
  } else if ((op === 22n)) {
    if ((!((pk === 5n) || (pk === 6n) || (pk === 8n)))) {
      return cons(st, ["writeback stp/ldp is only permitted in shims"]);
    } else {
      return xclShimStepA64Pair(st, ins, pol, arch);
    }
  } else if ((op === 23n)) {
    if ((!((pk === 6n) || (pk === 8n)))) {
      return cons(st, ["ldaxr/stlxr is only permitted in slow trampolines"]);
    } else {
      const rn = head(al_at(ins, 3n));
      const bv = xclRv(st, rn);
      const sv = (pairp(tail(al_at(ins, 3n))) ? xclRv(st, head(tail(al_at(ins, 3n)))) : 1n);
      const okV = (
        al_bool((!al_truthy(xclVerdictP(sv)))) &&
        (
          al_bool((!(sv === 15n))) &&
          (
            al_bool((xclK(sv) === 1n)) ||
            (al_bool((sv === 6n)) || (al_bool((sv === 14n)) || al_bool((sv === 38n))))
          )
        )
      );
      if ((!al_truthy(xclGlobalP(bv)))) {
        return cons(st, ["ldaxr/stlxr must target a public GLOBAL address"]);
      } else if ((!al_truthy(okV))) {
        return cons(st, ["stlxr operand must be a public scalar"]);
      } else {
        return xclFinish(st, vecSet(ins, 4n, null), 1n, av, null);
      }
    }
  } else if ((op === 24n)) {
    if ((pk < 4n)) {
      return cons(st, ["ldar/ldarb is only permitted in shims"]);
    } else {
      const fe = xclA64FrameErr(st, ins, av);
      const ml = xclMloadEx(st, ins, null, pol, arch);
      const lv = head(ml);
      const err = (al_truthy(fe) ? fe : tail(ml));
      const e0 = ((err === null) ? null : [err]);
      return xclFinish(st, vecSet(ins, 4n, null), ((lv === -1n) ? 1n : lv), av, e0);
    }
  } else {
    return cons(st, [("unmodeled shim op " + al_str(op))]);
  }
}

/**
 * Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
 * enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
 */
// local
/** @param {string} arch */
function xclShimStepA64Pair(st, ins, pol, arch) {
  const mem = al_at(ins, 4n);
  const dir = al_at(mem, 4n);
  const imm = al_at(ins, 9n);
  const pair = al_at(ins, 10n);
  const pk = al_at(pol, 0n);
  const sp = xclRv(st, 31n);
  if ((!(vecp(pair) && (al_at(mem, 0n) === 31n) && (xclK(sp) === 5n) && (xclSplo(sp) === xclSphi(sp))))) {
    return cons(st, ["writeback stp/ldp with non-sp or untracked stack pointer"]);
  } else {
    const cur = xclSplo(sp);
    const nlo = al_wrap((cur + imm));
    const rt = al_at(pair, 0n);
    const rt2 = al_at(pair, 1n);
    if ((!(((cur & 15n) === 0n) && ((nlo & 15n) === 0n) && (nlo <= 0n)))) {
      return cons(st, ["writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"]);
    } else if ((dir === 2n)) {
      if ((imm >= 0n)) {
        return cons(st, ["stp-pre must decrement sp"]);
      } else {
        const st1 = xclSet(st, 31n, xclSpv(nlo, nlo));
        const v0 = ((rt === 31n) ? xclPv(0n) : xclRv(st1, rt));
        const v1 = ((rt2 === 31n) ? xclPv(0n) : xclRv(st1, rt2));
        const r0 = xclStorePol(st1, [0n, nlo, nlo], 8n, v0, xclSpv(nlo, nlo), pol);
        const r1 = xclStorePol(head(r0), [0n, al_wrap((nlo + 8n)), al_wrap((nlo + 8n))], 8n, v1, xclSpv(nlo, nlo), pol);
        const e0 = ((tail(r0) === null) ? null : [tail(r0)]);
        const e1 = ((tail(r1) === null) ? e0 : cons(tail(r1), e0));
        return cons(head(r1), e1);
      }
    } else {
      const rdOk = (
        (imm > 0n)
          ? ((al_wrap((cur + 16n)) <= 0n) ? true : xclShimStackArgOkP(arch, pol, cur, al_wrap((cur + 16n))))
          : null
      );
      if ((!al_truthy(rdOk))) {
        return cons(st, ["ldp-post reads outside frame/stack-arg window or has non-positive imm"]);
      } else {
        const inArg = al_bool((al_wrap((cur + 16n)) > 0n));
        const v0a = (al_truthy(inArg) ? 1n : xclLoadEx(st, [0n, cur, cur], 8n, null, pk));
        const v1a = (
          al_truthy(inArg)
            ? 1n
            : xclLoadEx(st, [0n, al_wrap((cur + 8n)), al_wrap((cur + 8n))], 8n, null, pk)
        );
        const v0 = (((v0a === 6n) && (!(pk === 6n))) ? 1n : v0a);
        const v1 = (((v1a === 6n) && (!(pk === 6n))) ? 1n : v1a);
        const st1 = ((rt === 31n) ? st : xclSet(st, rt, v0));
        const st2 = ((rt2 === 31n) ? st1 : xclSet(st1, rt2, v1));
        return cons(xclSet(xclSet(st2, 31n, xclSpv(nlo, nlo)), 81n, -1n), null);
      }
    }
  }
}

/**
 * Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
 * Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
 */
/** @param {string} code @param {bigint} p0 @param {bigint} q @param {bigint} end @param {bigint} pf @param {bigint} rex @param {bigint} b */
function xclX86GsDec(code, p0, q, end, pf, rex, b) {
  if ((!(pf === 8n))) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "forbidden extra prefix with %gs:");
  } else if (((rex & 8n) === 0n)) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "non-64-bit %gs: mov (REX.W required)");
  } else if ((!((b === 137n) || (b === 139n) || (b === 199n)))) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "unmodeled %gs:-prefixed instruction");
  } else {
    const mr = xclModrm(code, al_wrap((q + 1n)), end, rex);
    if (((mr === null) || (al_at(mr, 1n) === 3n))) {
      return xclBad(0n, "truncated or register %gs: mov");
    } else {
      const isz = ((b === 199n) ? 4n : 0n);
      const ip = al_wrap((al_wrap((q + 1n)) + al_at(mr, 0n)));
      const n = al_wrap((al_wrap((ip - p0)) + isz));
      const gk = al_at(mr, 2n);
      const m = al_at(mr, 4n);
      if ((al_wrap((ip + isz)) > end)) {
        return xclBad(0n, "truncated");
      } else if ((!((al_at(m, 0n) === -1n) && (al_at(m, 1n) === -1n)))) {
        return xclBad(n, "%gs: mov must use absolute [disp32] addressing");
      } else if (((b === 199n) && (!((gk & 7n) === 0n)))) {
        return xclBad(n, "unmodeled %gs: C7");
      } else if ((b === 139n)) {
        return xclIns(n, 20n, [gk], null, xclMemw(m, 8n, 1n), -1n, "mov %gs:,r");
      } else if ((b === 137n)) {
        return xclIns(n, 20n, null, [gk], xclMemw(m, 8n, 2n), -1n, "mov r,%gs:");
      } else {
        return vecSet(xclIns(n, 20n, null, null, xclMemw(m, 8n, 2n), -1n, "movq imm,%gs:"), 9n, xclS32(code, ip));
      }
    }
  }
}

/** Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed. */
/** @param {string} code @param {bigint} p0 @param {bigint} q @param {bigint} end @param {bigint} pf @param {bigint} rex */
function xclX86LockDec(code, p0, q, end, pf, rex) {
  if ((!(pf === 16n))) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "forbidden extra prefix with lock");
  } else if (((rex & 8n) === 0n)) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "non-64-bit lock xadd (REX.W required)");
  } else if (((al_wrap((q + 1n)) >= end) ||
    (!(al_at(code, q) === 15n)) ||
    (!(al_at(code, al_wrap((q + 1n))) === 193n)))) {
    return xclBad(al_wrap((al_wrap((q - p0)) + 1n)), "unmodeled lock-prefixed instruction");
  } else {
    const mr = xclModrm(code, al_wrap((q + 2n)), end, rex);
    if (((mr === null) || (al_at(mr, 1n) === 3n))) {
      return xclBad(0n, "truncated or register lock xadd");
    } else {
      const n = al_wrap((al_wrap((q - p0)) + al_wrap((2n + al_at(mr, 0n)))));
      const gk = al_at(mr, 2n);
      const m = al_at(mr, 4n);
      return xclIns(n, 21n, [gk, 80n], cons(gk, xclMregs(m)), xclMemw(m, 8n, 0n), -1n, "lock xadd");
    }
  }
}

