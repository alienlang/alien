// [Alien pure view (js) | 36 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`). */
/** @param {readonly unknown[]} rtTbls @returns {boolean} */
function xavRtStrictUnprivP(rtTbls) {
  return (al_bool((xavListLen(rtTbls) >= 7n)) && al_bool((!(nth(6n, rtTbls) === null))));
}

/** Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr). */
/** @param {boolean} strictUnpriv @returns {readonly unknown[]} */
function xavMakeRtTablesOpts(strictUnpriv) {
  return append(xavMakeRtTables(), [new Map(), strictUnpriv]);
}

/** Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests. */
/** @param {XaiStrIntMap} acc @returns {XaiStrIntMap} */
function xavAmirBuildJspanMap(jtbls, acc) {
  if ((!pairp(jtbls))) {
    return acc;
  } else {
    const jt = head(jtbls);
    if ((pairp(jt) && stringp(head(jt)))) {
      return xavAmirBuildJspanMap(tail(jtbls), mapPut(acc, head(jt), xavListLen(tail(jt))));
    } else {
      return xavAmirBuildJspanMap(tail(jtbls), acc);
    }
  }
}

/** Delete a single register `r`'s exclusive unsigned upper bound from `(ubnds, um)` in O(1). */
/** @param {XaiIntIntMap} ubnds @param {bigint} um @param {bigint} r @returns {[XaiIntIntMap, bigint]} */
function xavUbndDelReg(ubnds, um, r) {
  const bit = xavBitm(r);
  if (((um & bit) === 0n)) {
    return [ubnds, um];
  } else {
    return [mapDel(ubnds, r), (um & (bit ^ 65535n))];
  }
}

/** Delete every register whose bit is set in `kill` from `ubnds`, stopping as soon as `kill` reaches zero. */
// local
/** @param {XaiIntIntMap} ubnds @param {bigint} kill @param {bigint} r @returns {XaiIntIntMap} */
function xavUbndDelKillLoop(ubnds, kill, r) {
  if ((kill === 0n)) {
    return ubnds;
  } else if (((kill & 1n) === 0n)) {
    return xavUbndDelKillLoop(ubnds, (kill >> 1n), al_wrap((r + 1n)));
  } else {
    return xavUbndDelKillLoop(mapDel(ubnds, r), (kill >> 1n), al_wrap((r + 1n)));
  }
}

/** Clear all unsigned upper bounds in bitmask `mask` from `(ubnds, um)`, skipping in O(1) when disjoint. */
/** @param {XaiIntIntMap} ubnds @param {bigint} um @param {bigint} mask @returns {[XaiIntIntMap, bigint]} */
function xavUbndDelMask(ubnds, um, mask) {
  const kill = (um & mask);
  if ((kill === 0n)) {
    return [ubnds, um];
  } else {
    return [xavUbndDelKillLoop(ubnds, kill, 0n), (um & (kill ^ 65535n))];
  }
}

/** Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`. */
/** @param {XaiIntIntMap} ubnds @param {bigint} um @param {bigint} r @param {bigint} u @returns {[XaiIntIntMap, bigint]} */
function xavUbndTighten(ubnds, um, r, u) {
  if (((r < 0n) || (r >= 16n) || (u <= 0n))) {
    return [ubnds, um];
  } else {
    const bit = xavBitm(r);
    if ((!((um & bit) === 0n))) {
      const old = ubnds.get(r);
      if ((u < old)) {
        return [mapPut(ubnds, r, u), um];
      } else {
        return [ubnds, um];
      }
    } else {
      return [mapPut(ubnds, r, u), (um | bit)];
    }
  }
}

/** Compare active unsigned upper bounds for bitmask `m` across two maps without generic HAMT NaN scans. */
// local
/** @param {XaiIntIntMap} u1 @param {XaiIntIntMap} u2 @param {bigint} m @param {bigint} r @returns {boolean} */
function xavUbndEqLoop(u1, u2, m, r) {
  if ((m === 0n)) {
    return true;
  } else if (((m & 1n) === 0n)) {
    return xavUbndEqLoop(u1, u2, (m >> 1n), al_wrap((r + 1n)));
  } else if ((u1.get(r) === u2.get(r))) {
    return xavUbndEqLoop(u1, u2, (m >> 1n), al_wrap((r + 1n)));
  } else {
    return null;
  }
}

/** Fast pointer- and bitmask-first equality for separate `(ubnds, um)` pairs. */
/** @param {XaiIntIntMap} u1 @param {bigint} m1 @param {XaiIntIntMap} u2 @param {bigint} m2 @returns {boolean} */
function xavUbndEqP(u1, m1, u2, m2) {
  if ((!(m1 === m2))) {
    return null;
  } else if (((m1 === 0n) || al_eq(u1, u2))) {
    return true;
  } else {
    return xavUbndEqLoop(u1, u2, m1, 0n);
  }
}

/** Update common keys in `acc` (started from `u1` with dropped keys removed) to `max(u1[r], u2[r])`. */
// local
/** @param {XaiIntIntMap} acc @param {XaiIntIntMap} u2 @param {bigint} common @param {bigint} r @returns {XaiIntIntMap} */
function xavUbndMergeCommon(acc, u2, common, r) {
  if ((common === 0n)) {
    return acc;
  } else if (((common & 1n) === 0n)) {
    return xavUbndMergeCommon(acc, u2, (common >> 1n), al_wrap((r + 1n)));
  } else {
    const va = acc.get(r);
    const vb = u2.get(r);
    return xavUbndMergeCommon(((vb > va) ? mapPut(acc, r, vb) : acc), u2, (common >> 1n), al_wrap((r + 1n)));
  }
}

/** Merge two `(ubnds, um)` pairs at a CFG join (`max` on common registers, drop others), keeping `u1` eq when unchanged. */
/** @param {XaiIntIntMap} u1 @param {bigint} m1 @param {XaiIntIntMap} u2 @param {bigint} m2 @returns {[XaiIntIntMap, bigint]} */
function xavUbndMerge(u1, m1, u2, m2) {
  if (((m1 === m2) && al_eq(u1, u2))) {
    return [u1, m1];
  } else {
    const common = (m1 & m2);
    if ((common === 0n)) {
      return [((m1 === 0n) ? u1 : ((m2 === 0n) ? u2 : new Map())), 0n];
    } else {
      const drop = (m1 & (common ^ 65535n));
      const u1d = ((drop === 0n) ? u1 : xavUbndDelKillLoop(u1, drop, 0n));
      return [xavUbndMergeCommon(u1d, u2, common, 0n), common];
    }
  }
}

/** Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`). */
// local
/** @param {bigint} sh @returns {bigint} */
function xavUbndPow2(sh) {
  return al_wrap((1n << (sh & 63n)));
}

/**
 * Advance per-GPR exclusive unsigned upper bounds `(ubnds, um)` across one MIR instruction.
 * Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
 * 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
 * 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
 */
/** @param {readonly unknown[]} ins @param {XaiIntIntMap} ubnds @param {bigint} um @returns {[XaiIntIntMap, bigint]} */
function xavUbndStepInst(ins, ubnds, um) {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 10n:
    case 13n:
    case 21n:
    case 22n:
    case 28n:
    case 60n:
    {
      return [ubnds, um];
    }
    case 4n:
    {
      const d = xavI1(ins);
      const imm = xavI2(ins);
      if ((numberp(imm) && (imm >= 0n) && (imm <= 2147483646n))) {
        return [mapPut(ubnds, d, al_wrap((imm + 1n))), (um | xavBitm(d))];
      } else {
        return xavUbndDelReg(ubnds, um, d);
      }
    }
    case 24n:
    case 27n:
    case 163n:
    {
      const d = xavI1(ins);
      if (al_equal(d, xavI2(ins))) {
        return [mapPut(ubnds, d, 1n), (um | xavBitm(d))];
      } else {
        return xavUbndDelReg(ubnds, um, d);
      }
    }
    case 1n:
    {
      const d = xavI1(ins);
      const s = xavI2(ins);
      if ((!((um & xavBitm(s)) === 0n))) {
        return [mapPut(ubnds, d, ubnds.get(s)), (um | xavBitm(d))];
      } else {
        return xavUbndDelReg(ubnds, um, d);
      }
    }
    case 31n:
    {
      const d = xavI1(ins);
      const m = xavI2(ins);
      if ((numberp(m) && (m >= 0n) && (m <= 2147483646n))) {
        return [mapPut(ubnds, d, al_wrap((m + 1n))), (um | xavBitm(d))];
      } else {
        return xavUbndDelReg(ubnds, um, d);
      }
    }
    case 35n:
    {
      const d = xavI1(ins);
      const imm = xavI2(ins);
      const k = (numberp(imm) ? (imm & 63n) : 0n);
      if (((k >= 33n) && (k <= 63n))) {
        return [mapPut(ubnds, d, xavUbndPow2(al_wrap((64n - k)))), (um | xavBitm(d))];
      } else {
        return xavUbndDelReg(ubnds, um, d);
      }
    }
    case 141n:
    {
      const d = xavI1(ins);
      return [mapPut(ubnds, d, 256n), (um | xavBitm(d))];
    }
    case 9n:
    case 59n:
    case 53n:
    {
      return xavUbndDelMask(ubnds, um, 4039n);
    }
    default:
    {
      if ((um === 0n)) {
        return [ubnds, 0n];
      } else {
        return xavUbndDelMask(ubnds, um, xavGprWriteSuperset(ins));
      }
    }
  }
}

/**
 * Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
 * jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
 * Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk */
function xavUbndBranchEdge(imap, s, e, l2b, fallBlk) {
  const i0 = al_wrap((e - 1n));
  if ((i0 < al_wrap((s + 1n)))) {
    return [-1n, -1n, 0n];
  } else {
    const ins0 = al_at(imap, i0);
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    const op0 = head(ins0);
    const op1 = head(ins1);
    if ((!((op1 === 10n) &&
      ((op0 === 5n) || (op0 === 6n)) &&
      numberp(xavI1(ins1)) &&
      (xavI1(ins1) >= 0n) &&
      (xavI1(ins1) < 16n) &&
      numberp(xavI2(ins1)) &&
      (xavI2(ins1) >= 0n) &&
      (xavI2(ins1) <= 2147483646n)))) {
      return [-1n, -1n, 0n];
    } else {
      const r = xavI1(ins1);
      const k = xavI2(ins1);
      const cc = xavI1(ins0);
      const tk = xavLblKey(xavI2(ins0));
      const tblk = (l2b.has(tk) ? l2b.get(tk) : -1n);
      if (((tblk < 0n) || (tblk === fallBlk))) {
        return [-1n, -1n, 0n];
      } else if ((al_equal(cc, "ae") && (k >= 1n))) {
        return [fallBlk, r, k];
      } else if (al_equal(cc, "a")) {
        return [fallBlk, r, al_wrap((k + 1n))];
      } else if ((al_equal(cc, "b") && (k >= 1n))) {
        return [tblk, r, k];
      } else if (al_equal(cc, "be")) {
        return [tblk, r, al_wrap((k + 1n))];
      } else if (al_equal(cc, "e")) {
        return [tblk, r, al_wrap((k + 1n))];
      } else {
        return [-1n, -1n, 0n];
      }
    }
  }
}

/** Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`. */
/** @param {XaiEdgeList} edges @param {bigint} tgtBlk @param {bigint} r @param {bigint} u @param {XaiEdgeList} acc @returns {XaiEdgeList} */
function xavUbndMarkEdges(edges, tgtBlk, r, u, acc) {
  if ((edges === null)) {
    return reverse(acc);
  } else {
    const ed = head(edges);
    const b = head(ed);
    const st = tail(ed);
    if ((b === tgtBlk)) {
      const [nub, num] = xavUbndTighten(al_at(st, 11n), al_at(st, 12n), r, u);
      return xavUbndMarkEdges(tail(edges), tgtBlk, r, u, cons(
        cons(
          b,
          xavAmirMkSt(
            al_at(st, 0n),
            al_at(st, 1n),
            al_at(st, 2n),
            al_at(st, 3n),
            al_at(st, 4n),
            al_at(st, 5n),
            al_at(st, 6n),
            al_at(st, 7n),
            al_at(st, 8n),
            al_at(st, 9n),
            al_at(st, 10n),
            nub,
            num
          )
        ),
        acc
      ));
    } else {
      return xavUbndMarkEdges(tail(edges), tgtBlk, r, u, cons(ed, acc));
    }
  }
}

/**
 * Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
 * returning `(values load-idx tlbl)` or `(values -1 nil)`.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} cur @param {bigint} dstReg @param {bigint} rem */
function xavAmirJtblLoadSite(imap, s, cur, dstReg, rem) {
  if (((cur < s) || (rem < 0n))) {
    return [-1n, null];
  } else {
    const ins = al_at(imap, cur);
    const op = head(ins);
    if (((op === 44n) && (xavI1(ins) === dstReg))) {
      if (((cur > s) && (xavListLen(ins) === 4n))) {
        const i2 = al_at(imap, al_wrap((cur - 1n)));
        if (((head(i2) === 15n) &&
          (xavI1(i2) === xavI2(ins)) &&
          stringp(xavI2(i2)) &&
          al_truthy(xavAmirUserNsP(xavI2(i2), "xjtbl_")))) {
          return [cur, xavI2(i2)];
        } else {
          return [-1n, null];
        }
      } else {
        return [-1n, null];
      }
    } else if (((op === 9n) || (op === 59n) || (op === 53n) || (op === 54n) || (op === 55n))) {
      return [-1n, null];
    } else if ((!((xavGprWriteSuperset(ins) & xavBitm(dstReg)) === 0n))) {
      return [-1n, null];
    } else {
      return xavAmirJtblLoadSite(imap, s, al_wrap((cur - 1n)), dstReg, al_wrap((rem - 1n)));
    }
  }
}

/** Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`. */
/** @param {readonly unknown[]} ins @param {XaiAmirSt} st @param {string} tlbl @param {bigint} span @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirJtblBoundsErr(ins, st, tlbl, span, fnName, idx) {
  const ireg = xavI3(ins);
  const ubnds = al_at(st, 11n);
  const um = al_at(st, 12n);
  if ((span <= 0n)) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " has non-positive span");
  } else if (((um & xavBitm(ireg)) === 0n)) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " index " + xavRegName(ireg) + " not proven in [0, " + al_str(span) + ")");
  } else if ((ubnds.get(ireg) > span)) {
    return (fnName + "@" + al_str(idx) + ": jump-table dispatch " + tlbl + " index " + xavRegName(ireg) + " bound " + al_str(ubnds.get(ireg)) + " exceeds table span " + al_str(span));
  } else {
    return "";
  }
}

/**
 * Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
 * Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation.
 */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtCoreAllowP(lbl) {
  if ((al_len(lbl) < 6n)) {
    return null;
  } else {
    switch (al_at(lbl, 3n)) {
      case 97n:
      {
        return (
          al_equal(lbl, "rt_alloc") ||
          (
            al_equal(lbl, "rt_alloc_slow") ||
            (
              al_equal(lbl, "rt_alloc_clo") ||
              (
                al_equal(lbl, "rt_arena_enter") ||
                (
                  al_equal(lbl, "rt_arena_exit") ||
                  (
                    al_equal(lbl, "rt_arena_exit_mv") ||
                    (
                      al_equal(lbl, "rt_arena_unwind_to") ||
                      (
                        al_equal(lbl, "rt_arena_unwind_to_depth") ||
                        (al_equal(lbl, "rt_add2") || al_equal(lbl, "rt_add2_fold"))
                      )
                    )
                  )
                )
              )
            )
          )
        );
      }
      case 98n:
      {
        return (al_equal(lbl, "rt_bad_ret") || al_equal(lbl, "rt_big_cmp_abs"));
      }
      case 99n:
      {
        return (
          al_equal(lbl, "rt_call_clo") ||
          (
            al_equal(lbl, "rt_call_clo_vec") ||
            (
              al_equal(lbl, "rt_cmp") ||
              (
                al_equal(lbl, "rt_cmp_i") ||
                (al_equal(lbl, "rt_cstr_to_num") || al_equal(lbl, "rt_crc32c_hw"))
              )
            )
          )
        );
      }
      case 100n:
      {
        return (al_equal(lbl, "rt_div_zero") || al_equal(lbl, "rt_div2"));
      }
      case 101n:
      {
        return (al_equal(lbl, "rt_error") || (al_equal(lbl, "rt_equal_bool") || al_equal(lbl, "rt_el_core")));
      }
      case 102n:
      {
        return (
          al_equal(lbl, "rt_fx_ovf") ||
          (
            al_equal(lbl, "rt_fatal_str") ||
            (
              al_equal(lbl, "rt_f64_both") ||
              (
                al_equal(lbl, "rt_f64_box") ||
                (
                  al_equal(lbl, "rt_f64_box_slow") ||
                  (al_equal(lbl, "rt_f64_to_str_raw") || al_equal(lbl, "rt_f64_unbox"))
                )
              )
            )
          )
        );
      }
      case 103n:
      {
        return al_equal(lbl, "rt_gc_oom");
      }
      case 105n:
      {
        return al_equal(lbl, "rt_i64_to_val");
      }
      case 109n:
      {
        return (
          al_equal(lbl, "rt_mul2") ||
          (
            al_equal(lbl, "rt_mul2_fold") ||
            (al_equal(lbl, "rt_mod2") || al_equal(lbl, "rt_map_get_str_range"))
          )
        );
      }
      case 110n:
      {
        return al_equal(lbl, "rt_neg");
      }
      case 114n:
      {
        return (al_equal(lbl, "rt_ryu_ent_mv") || al_equal(lbl, "rt_rem_slot"));
      }
      case 115n:
      {
        return (
          al_equal(lbl, "rt_sandbox_fuel_err") ||
          (
            al_equal(lbl, "rt_sandbox_tick") ||
            (
              al_equal(lbl, "rt_sb_cap_err") ||
              (
                al_equal(lbl, "rt_sb_stack_err") ||
                (
                  al_equal(lbl, "rt_sub2") ||
                  (
                    al_equal(lbl, "rt_sub2_fold") ||
                    (
                      al_equal(lbl, "rt_sha256_blocks_shani") ||
                      (
                        al_equal(lbl, "rt_slice_chk") ||
                        (
                          al_equal(lbl, "rt_str_append2") ||
                          (
                            al_equal(lbl, "rt_str_range_eq") ||
                            (al_equal(lbl, "rt_str_range_to_str") || al_equal(lbl, "rt_str_range_to_sym"))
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
      case 116n:
      {
        return (
          al_equal(lbl, "rt_tail_guard") ||
          (al_equal(lbl, "rt_tail_guard_chk") || al_equal(lbl, "rt_type_err"))
        );
      }
      case 117n:
      {
        return (al_equal(lbl, "rt_unwind_return") || al_equal(lbl, "rt_u64_to_val"));
      }
      case 118n:
      {
        return (
          al_equal(lbl, "rt_val_to_i64") ||
          (
            al_equal(lbl, "rt_val_to_raw_i64") ||
            (al_equal(lbl, "rt_vref_f64s") || al_equal(lbl, "rt_vref_i64s"))
          )
        );
      }
      case 119n:
      {
        return (
          al_equal(lbl, "rt_w1d_in_nursery") ||
          (al_equal(lbl, "rt_w1d_vec_writable") || al_equal(lbl, "rt_w1d_strbuf_writable"))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
 * (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
 */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtAcrAllowP(lbl) {
  if ((al_len(lbl) < 10n)) {
    return null;
  } else {
    switch (al_at(lbl, 7n)) {
      case 100n:
      {
        return al_equal(lbl, "rt_acr_demonitor");
      }
      case 101n:
      {
        return (al_equal(lbl, "rt_acr_exit_signal") || al_equal(lbl, "rt_acr_epoll_wait_fd"));
      }
      case 102n:
      {
        return (al_equal(lbl, "rt_acr_future") || al_equal(lbl, "rt_acr_force"));
      }
      case 105n:
      {
        return stringEqAt(lbl, 0n, "rt_acr_io_");
      }
      case 108n:
      {
        return al_equal(lbl, "rt_acr_link");
      }
      case 109n:
      {
        return (al_equal(lbl, "rt_acr_monitor") || al_equal(lbl, "rt_acr_monotonic_ns"));
      }
      case 110n:
      {
        return stringEqAt(lbl, 0n, "rt_acr_node_");
      }
      case 112n:
      {
        return (
          al_equal(lbl, "rt_acr_poll") ||
          (
            al_equal(lbl, "rt_acr_pid_alive") ||
            (
              al_equal(lbl, "rt_acr_pmap") ||
              (
                al_equal(lbl, "rt_acr_pmap_vec") ||
                (al_equal(lbl, "rt_acr_pfold") || al_equal(lbl, "rt_acr_par_run"))
              )
            )
          )
        );
      }
      case 114n:
      {
        return stringEqAt(lbl, 0n, "rt_acr_recv");
      }
      case 115n:
      {
        return (
          al_equal(lbl, "rt_acr_spawn") ||
          (
            al_equal(lbl, "rt_acr_send") ||
            (al_equal(lbl, "rt_acr_send_move") || al_equal(lbl, "rt_acr_self"))
          )
        );
      }
      case 116n:
      {
        return al_or(stringEqAt(lbl, 0n, "rt_acr_tcp"), () => al_equal(lbl, "rt_acr_trap_exit"));
      }
      case 117n:
      {
        return al_or(
          stringEqAt(lbl, 0n, "rt_acr_udp_"),
          () => al_or(stringEqAt(lbl, 0n, "rt_acr_unix_"), () => al_equal(lbl, "rt_acr_unlink"))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Tier A fast path for an `rt_*` string already cleared by `internal-unwind-p` and `rt-data-lbl-p`. */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtCallableFastP(lbl) {
  if (al_truthy(stringEqAt(lbl, 0n, "rt_b_"))) {
    return true;
  } else if (al_truthy(xavTrapLabelP(lbl))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_err_"))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_prim_"))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_fbip_"))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_ffi_"))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_acr_"))) {
    return xavAmirRtAcrAllowP(lbl);
  } else {
    return xavAmirRtCoreAllowP(lbl);
  }
}

/**
 * Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
 * Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
 * `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
 * `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
 */
/** @returns {boolean} */
function xavAmirRtCallableP(lbl) {
  if ((!stringp(lbl))) {
    return null;
  } else if ((!(al_truthy(stringEqAt(lbl, 0n, "rt_"))))) {
    return true;
  } else if (al_truthy(xavAmirInternalUnwindP(lbl))) {
    return null;
  } else if (al_truthy(xavAmirRtDataLblP(lbl))) {
    return null;
  } else {
    return xavAmirRtCallableFastP(lbl);
  }
}

/**
 * True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
 * Dispatches on the first byte of `suf` so pure builtins reject in 1-4 prefix checks.
 */
// local
/** @param {string} suf @returns {boolean} */
function xavAmirEffectfulBuiltinSuffixP(suf) {
  if ((al_len(suf) === 0n)) {
    return null;
  } else {
    switch (al_at(suf, 0n)) {
      case 97n:
      {
        return stringEqAt(suf, 0n, "append_file");
      }
      case 98n:
      {
        return stringEqAt(suf, 0n, "bytes_write_file");
      }
      case 99n:
      {
        return stringEqAt(suf, 0n, "cli_args");
      }
      case 100n:
      {
        return stringEqAt(suf, 0n, "demonitor");
      }
      case 101n:
      {
        return al_or(
          stringEqAt(suf, 0n, "exit_signal"),
          () => al_or(stringEqAt(suf, 0n, "eval"), () => stringEqAt(suf, 0n, "exit"))
        );
      }
      case 102n:
      {
        return al_or(
          stringEqAt(suf, 0n, "fd_"),
          () => al_or(
            stringEqAt(suf, 0n, "ffi_"),
            () => al_or(stringEqAt(suf, 0n, "future"), () => stringEqAt(suf, 0n, "force"))
          )
        );
      }
      case 103n:
      {
        return stringEqAt(suf, 0n, "getenv");
      }
      case 108n:
      {
        return al_or(stringEqAt(suf, 0n, "link"), () => stringEqAt(suf, 0n, "load"));
      }
      case 109n:
      {
        return al_or(
          stringEqAt(suf, 0n, "mmap_"),
          () => al_or(stringEqAt(suf, 0n, "monitor"), () => stringEqAt(suf, 0n, "monotonic_"))
        );
      }
      case 110n:
      {
        return stringEqAt(suf, 0n, "node_");
      }
      case 112n:
      {
        return al_or(
          stringEqAt(suf, 0n, "proc_"),
          () => al_or(
            stringEqAt(suf, 0n, "print"),
            () => al_or(
              stringEqAt(suf, 0n, "pid_alive"),
              () => al_or(
                stringEqAt(suf, 0n, "par_run"),
                () => al_or(stringEqAt(suf, 0n, "pmap"), () => stringEqAt(suf, 0n, "pfold"))
              )
            )
          )
        );
      }
      case 114n:
      {
        return al_or(stringEqAt(suf, 0n, "read_"), () => stringEqAt(suf, 0n, "recv"));
      }
      case 115n:
      {
        return al_or(
          stringEqAt(suf, 0n, "sys_"),
          () => al_or(
            stringEqAt(suf, 0n, "shm_"),
            () => al_or(
              stringEqAt(suf, 0n, "spawn"),
              () => al_or(
                stringEqAt(suf, 0n, "send"),
                () => al_or(stringEqAt(suf, 0n, "self"), () => stringEqAt(suf, 0n, "sleep"))
              )
            )
          )
        );
      }
      case 116n:
      {
        return al_or(
          stringEqAt(suf, 0n, "tcp_"),
          () => al_or(stringEqAt(suf, 0n, "tcp6_"), () => stringEqAt(suf, 0n, "trap_exit"))
        );
      }
      case 117n:
      {
        return al_or(
          stringEqAt(suf, 0n, "udp_"),
          () => al_or(
            stringEqAt(suf, 0n, "unix_"),
            () => al_or(stringEqAt(suf, 0n, "uring_"), () => stringEqAt(suf, 0n, "unlink"))
          )
        );
      }
      case 119n:
      {
        return al_or(stringEqAt(suf, 0n, "write_"), () => stringEqAt(suf, 0n, "wall_"));
      }
      case 120n:
      {
        return al_or(stringEqAt(suf, 0n, "xa_jit_"), () => stringEqAt(suf, 0n, "xa_try"));
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Tier B fast path for an `rt_*` string already cleared by Tier A (`xav-amir-rt-callable-fast-p`). */
// local
/** @param {string} lbl @returns {boolean} */
function xavAmirRtStrictUnprivFastP(lbl) {
  if (al_truthy(stringEqAt(lbl, 0n, "rt_b_"))) {
    return al_bool((!(al_truthy(xavAmirEffectfulBuiltinSuffixP(al_sub(lbl, 5n, al_len(lbl)))))));
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_ffi_"))) {
    return null;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_fbip_ffi_"))) {
    return null;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_acr_"))) {
    return null;
  } else {
    return true;
  }
}

/**
 * Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
 * Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
 */
/** @returns {boolean} */
function xavAmirRtStrictUnprivP(lbl) {
  if ((!al_truthy(xavAmirRtCallableP(lbl)))) {
    return null;
  } else if ((!stringp(lbl))) {
    return null;
  } else if ((!(al_truthy(stringEqAt(lbl, 0n, "rt_"))))) {
    return true;
  } else {
    return xavAmirRtStrictUnprivFastP(lbl);
  }
}

/** Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized. */
/** @returns {boolean} */
function xavAmirCloStrictUnprivP(lbl) {
  if ((!stringp(lbl))) {
    return true;
  } else if (al_truthy(stringEqAt(lbl, 0n, "rt_acr_clo_"))) {
    return null;
  } else if ((!(al_truthy(stringEqAt(lbl, 0n, "rt_clo_"))))) {
    return true;
  } else {
    return al_bool((!(al_truthy(xavAmirEffectfulBuiltinSuffixP(al_sub(lbl, 7n, al_len(lbl)))))));
  }
}

/** Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`. */
/** @param {string} lbl @returns {boolean} */
function xavAmirRtVariadicP(lbl) {
  return xavRtVariadicNameP(lbl);
}

/**
 * Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
 * unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
 * MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
 * whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
 */
// local
/** @param {XaiAmirSt} st @param {bigint} cntReg @param {bigint} baseReg @param {string} tgt @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirStagedWindowErr(st, cntReg, baseReg, tgt, fnName, idx) {
  const fpm = al_at(st, 10n);
  const ubnds = al_at(st, 11n);
  const um = al_at(st, 12n);
  const flags = al_at(st, 2n);
  const framed = xavFlagPm(flags, 1n);
  const hasPushi = xavFlagPm(flags, 2n);
  const nslots = al_at(st, 1n);
  const be = ((al_len(fpm) === 0n) ? null : al_map_get_or(fpm, baseReg, null));
  if (((um & xavBitm(cntReg)) === 0n)) {
    return (fnName + "@" + al_str(idx) + ": staged-array count in " + xavRegName(cntReg) + " has no proven upper bound for " + tgt);
  } else {
    const maxCnt = al_wrap((ubnds.get(cntReg) - 1n));
    if ((maxCnt <= 0n)) {
      return "";
    } else if (((be === null) || (!al_truthy(framed)) || (!al_truthy(hasPushi)) || (!numberp(be)))) {
      return (fnName + "@" + al_str(idx) + ": staged-array base in " + xavRegName(baseReg) + " is not a counted frame pointer for " + tgt);
    } else {
      const rbpOff = al_wrap((be + 8n));
      const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
      if (((rbpOff < gcLo) || (rbpOff >= -8n) || (!((rbpOff & 7n) === 0n)))) {
        return (fnName + "@" + al_str(idx) + ": staged-array base [rbp" + al_str(rbpOff) + "] outside counted GC window for " + tgt);
      } else if ((al_wrap((rbpOff + al_wrap((8n * maxCnt)))) > -8n)) {
        return (fnName + "@" + al_str(idx) + ": staged-array footprint [rbp" + al_str(rbpOff) + " + " + al_str(al_wrap((8n * maxCnt))) + ") overlaps protected frame header for " + tgt);
      } else {
        return "";
      }
    }
  }
}

/** Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil). */
// local
/** @param {bigint} r @param {XaiFpMap} fpm @param {bigint} allowFrameR @param {bigint} allowElblR @param {bigint} allowTcR @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckArgReg(r, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx) {
  const bit = xavBitm(r);
  if (((!(r === allowTcR)) && fpm.has(al_wrap((r + 16n))))) {
    return (fnName + "@" + al_str(idx) + ": thread-context pointer passed in " + xavRegName(r) + " to " + ((tgt === null) ? "<indirect>" : al_str(tgt)));
  } else if ((!((al_map_get_or(fpm, 36n, 0n) & bit) === 0n))) {
    return (fnName + "@" + al_str(idx) + ": local code label passed in " + xavRegName(r) + " to " + ((tgt === null) ? "<indirect>" : al_str(tgt)));
  } else if (((!(r === allowElblR)) && (!((al_map_get_or(fpm, 37n, 0n) & bit) === 0n)))) {
    return (fnName + "@" + al_str(idx) + ": rip-relative label address passed in " + xavRegName(r) + " to " + ((tgt === null) ? "<indirect>" : al_str(tgt)));
  } else if (((!(r === allowFrameR)) && fpm.has(r))) {
    return (fnName + "@" + al_str(idx) + ": frame pointer passed in " + xavRegName(r) + " to " + ((tgt === null) ? "<indirect>" : al_str(tgt)));
  } else {
    return "";
  }
}

/** Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation. */
// local
/** @param {bigint} n @param {XaiFpMap} fpm @param {bigint} allowFrameR @param {bigint} allowElblR @param {bigint} allowTcR @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckSysvN(n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx) {
  if ((n <= 0n)) {
    return "";
  } else {
    const e1 = xavAmirCheckArgReg(7n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
    if (((!(al_equal(e1, ""))) || (n <= 1n))) {
      return e1;
    } else {
      const e2 = xavAmirCheckArgReg(6n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
      if (((!(al_equal(e2, ""))) || (n <= 2n))) {
        return e2;
      } else {
        const e3 = xavAmirCheckArgReg(2n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
        if (((!(al_equal(e3, ""))) || (n <= 3n))) {
          return e3;
        } else {
          const e4 = xavAmirCheckArgReg(1n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
          if (((!(al_equal(e4, ""))) || (n <= 4n))) {
            return e4;
          } else {
            const e5 = xavAmirCheckArgReg(8n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
            if (((!(al_equal(e5, ""))) || (n <= 5n))) {
              return e5;
            } else {
              return xavAmirCheckArgReg(9n, fpm, tgt, allowFrameR, allowElblR, allowTcR, fnName, idx);
            }
          }
        }
      }
    }
  }
}

/** Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation. */
// local
/** @param {XaiFpMap} fpm @param {bigint} allowFrameR @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckCloRegs(fpm, tgt, allowFrameR, fnName, idx) {
  const e = xavAmirCheckSysvN(3n, fpm, tgt, allowFrameR, -1n, -1n, fnName, idx);
  if ((!(al_equal(e, "")))) {
    return e;
  } else {
    return xavAmirCheckArgReg(10n, fpm, tgt, allowFrameR, -1n, -1n, fnName, idx);
  }
}

/** Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation. */
// local
/** @param {XaiFpMap} fpm @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckTgRegs(fpm, tgt, fnName, idx) {
  const e = xavAmirCheckSysvN(6n, fpm, tgt, -1n, 11n, -1n, fnName, idx);
  if ((!(al_equal(e, "")))) {
    return e;
  } else {
    const e7 = xavAmirCheckArgReg(10n, fpm, tgt, -1n, 11n, -1n, fnName, idx);
    if ((!(al_equal(e7, "")))) {
      return e7;
    } else {
      const e8 = xavAmirCheckArgReg(0n, fpm, tgt, -1n, 11n, -1n, fnName, idx);
      if ((!(al_equal(e8, "")))) {
        return e8;
      } else {
        return xavAmirCheckArgReg(11n, fpm, tgt, -1n, 11n, -1n, fnName, idx);
      }
    }
  }
}

/** Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`). */
// local
/** @param {string} nm @param {bigint} c5 @returns {bigint} */
function xavAmirRtArityBLo(nm, c5) {
  switch (c5) {
    case 97n:
    {
      if (al_equal(nm, "rt_b_assoc")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_append_file")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_at")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 98n:
    {
      if ((al_equal(nm, "rt_b_bytes_byte") ||
        al_equal(nm, "rt_b_bytes_u32") ||
        al_equal(nm, "rt_b_bytes_u64") ||
        al_equal(nm, "rt_b_bytes_concat") ||
        al_equal(nm, "rt_b_bytes_crc32c"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_bytes_u32_at") ||
        al_equal(nm, "rt_b_bytes_u64_at") ||
        al_equal(nm, "rt_b_bytes_i64_at") ||
        al_equal(nm, "rt_b_bytes_u16_at") ||
        al_equal(nm, "rt_b_bytes_u56_at") ||
        al_equal(nm, "rt_b_bytes_u16be_at") ||
        al_equal(nm, "rt_b_bytes_u32be_at") ||
        al_equal(nm, "rt_b_bytes_f64_at") ||
        al_equal(nm, "rt_b_bytes_f32_at") ||
        al_equal(nm, "rt_b_bytes_f64be_at") ||
        al_equal(nm, "rt_b_bytes_skip_ws") ||
        al_equal(nm, "rt_b_bytes_find_non_ascii") ||
        al_equal(nm, "rt_b_bytes_scan_atom"))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_bytes_patch_u32") ||
        al_equal(nm, "rt_b_bytes_write_file") ||
        al_equal(nm, "rt_b_bytes_find_byte"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 99n:
    {
      if (al_equal(nm, "rt_b_cons")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_char_code_at")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_cli_args")) {
        return 0n;
      } else if ((al_equal(nm, "rt_b_car") ||
        al_equal(nm, "rt_b_cdr") ||
        al_equal(nm, "rt_b_cadr") ||
        al_equal(nm, "rt_b_cddr") ||
        al_equal(nm, "rt_b_caar") ||
        al_equal(nm, "rt_b_cdar") ||
        al_equal(nm, "rt_b_char_code"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 101n:
    {
      if ((al_equal(nm, "rt_b_eq") || al_equal(nm, "rt_b_equal") || al_equal(nm, "rt_b_elt"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 102n:
    {
      if ((al_equal(nm, "rt_b_functionp") ||
        al_equal(nm, "rt_b_futurep") ||
        al_equal(nm, "rt_b_f64p") ||
        al_equal(nm, "rt_b_f64_vecp") ||
        al_equal(nm, "rt_b_f32_vecp") ||
        al_equal(nm, "rt_b_f64") ||
        al_equal(nm, "rt_b_f64_to_int") ||
        al_equal(nm, "rt_b_f64_to_str") ||
        al_equal(nm, "rt_b_f64_sqrt") ||
        al_equal(nm, "rt_b_format_sexp") ||
        al_equal(nm, "rt_b_format_program") ||
        al_equal(nm, "rt_b_force") ||
        al_equal(nm, "rt_b_future") ||
        al_equal(nm, "rt_b_f64_vec_from_list") ||
        al_equal(nm, "rt_b_f64_vec_len") ||
        al_equal(nm, "rt_b_f64_vec_sum") ||
        al_equal(nm, "rt_b_f32_vec_from_list") ||
        al_equal(nm, "rt_b_f32_vec_len") ||
        al_equal(nm, "rt_b_f32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_f64_vec_axpy") ||
        al_equal(nm, "rt_b_f64_vec_set") ||
        al_equal(nm, "rt_b_f32_vec_set"))) {
        return 3n;
      } else if ((al_truthy(xavStrStartsWithP(nm, "rt_b_fx")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_f64_")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_f32_")))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 103n:
    {
      if ((al_equal(nm, "rt_b_gt") || al_equal(nm, "rt_b_ge") || al_equal(nm, "rt_b_get"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 104n:
    {
      if ((al_equal(nm, "rt_b_hmac_sha256") || al_equal(nm, "rt_b_has"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 105n:
    {
      if ((al_equal(nm, "rt_b_int") ||
        al_equal(nm, "rt_b_i64_vecp") ||
        al_equal(nm, "rt_b_i32_vecp") ||
        al_equal(nm, "rt_b_i64_vec_from_list") ||
        al_equal(nm, "rt_b_i64_vec_len") ||
        al_equal(nm, "rt_b_i64_vec_sum") ||
        al_equal(nm, "rt_b_i32_vec_from_list") ||
        al_equal(nm, "rt_b_i32_vec_len") ||
        al_equal(nm, "rt_b_i32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_i64_vec_set") || al_equal(nm, "rt_b_i32_vec_set"))) {
        return 3n;
      } else if ((al_truthy(xavStrStartsWithP(nm, "rt_b_i64_vec_")) ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_i32_vec_")))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/** Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`). */
// local
/** @param {string} nm @param {bigint} c5 @returns {bigint} */
function xavAmirRtArityBHi(nm, c5) {
  switch (c5) {
    case 108n:
    {
      if ((al_equal(nm, "rt_b_len") || al_equal(nm, "rt_b_length"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_lt") || al_equal(nm, "rt_b_le"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 109n:
    {
      if (al_equal(nm, "rt_b_make_map")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_monotonic_ns")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_map_put")) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_mapp") ||
        al_equal(nm, "rt_b_map_len") ||
        al_equal(nm, "rt_b_map_keys") ||
        al_equal(nm, "rt_b_map_from_pairs") ||
        al_equal(nm, "rt_b_mmap_file") ||
        al_equal(nm, "rt_b_monitor"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_map_get") ||
        al_equal(nm, "rt_b_map_has") ||
        al_equal(nm, "rt_b_map_del") ||
        al_equal(nm, "rt_b_map_get_raw") ||
        al_equal(nm, "rt_b_map_has_raw") ||
        al_equal(nm, "rt_b_map_get_sym_raw") ||
        al_equal(nm, "rt_b_map_has_sym_raw") ||
        al_equal(nm, "rt_b_map_merge") ||
        al_equal(nm, "rt_b_member") ||
        al_equal(nm, "rt_b_make_pid"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 110n:
    {
      if (al_equal(nm, "rt_b_nth")) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_null") ||
        al_equal(nm, "rt_b_not") ||
        al_equal(nm, "rt_b_numberp") ||
        al_equal(nm, "rt_b_number_to_string"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_num_eq") || al_equal(nm, "rt_b_node_listen"))) {
        return 2n;
      } else if (al_equal(nm, "rt_b_node_connect")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 112n:
    {
      if (al_equal(nm, "rt_b_pvec_new")) {
        return 0n;
      } else if (al_equal(nm, "rt_b_put")) {
        return 3n;
      } else if (al_equal(nm, "rt_b_pfold")) {
        return 4n;
      } else if ((al_equal(nm, "rt_b_pairp") ||
        al_equal(nm, "rt_b_pidp") ||
        al_equal(nm, "rt_b_parse_lisp") ||
        al_equal(nm, "rt_b_par_run") ||
        al_equal(nm, "rt_b_proc_spawn") ||
        al_equal(nm, "rt_b_proc_read_line") ||
        al_equal(nm, "rt_b_proc_wait") ||
        al_equal(nm, "rt_b_pvecp") ||
        al_equal(nm, "rt_b_pvec_len"))) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_pmap") ||
        al_equal(nm, "rt_b_pmap_vec") ||
        al_equal(nm, "rt_b_proc_write") ||
        al_equal(nm, "rt_b_pvec_ref") ||
        al_equal(nm, "rt_b_pvec_push"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 114n:
    {
      if ((al_equal(nm, "rt_b_read_line") ||
        al_equal(nm, "rt_b_recv") ||
        al_equal(nm, "rt_b_recv_stash_take"))) {
        return 0n;
      } else if ((al_equal(nm, "rt_b_reverse") ||
        al_equal(nm, "rt_b_read_file") ||
        al_equal(nm, "rt_b_sys_random_bytes") ||
        al_equal(nm, "rt_b_recv_timeout") ||
        al_equal(nm, "rt_b_recv_deadline") ||
        al_equal(nm, "rt_b_recv_mbox_raw") ||
        al_equal(nm, "rt_b_recv_stash_put"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 115n:
    {
      if ((al_equal(nm, "rt_b_sys_argv") ||
        al_equal(nm, "rt_b_sys_time_ns") ||
        al_equal(nm, "rt_b_sys_getcwd") ||
        al_equal(nm, "rt_b_self") ||
        al_equal(nm, "rt_b_strbuf_new"))) {
        return 0n;
      } else if (al_equal(nm, "rt_b_sys_fd_write_bytes")) {
        return 4n;
      } else if ((al_equal(nm, "rt_b_substring") ||
        al_equal(nm, "rt_b_string_eq_at") ||
        al_equal(nm, "rt_b_string_find") ||
        al_equal(nm, "rt_b_slice") ||
        al_equal(nm, "rt_b_shm_ring_call") ||
        al_equal(nm, "rt_b_sys_fd_read_ptr") ||
        al_equal(nm, "rt_b_sys_fd_read_exact_ptr") ||
        al_equal(nm, "rt_b_sys_fd_write_ptr"))) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_string_ref") ||
        al_equal(nm, "rt_b_string_join") ||
        al_equal(nm, "rt_b_spawn") ||
        al_equal(nm, "rt_b_send") ||
        al_equal(nm, "rt_b_sys_rename") ||
        al_equal(nm, "rt_b_sys_exec") ||
        al_equal(nm, "rt_b_sys_fd_read_bytes") ||
        al_equal(nm, "rt_b_slice_ref") ||
        al_equal(nm, "rt_b_slice_eq") ||
        al_truthy(xavStrStartsWithP(nm, "rt_b_strbuf_push_")))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_symbolp") ||
        al_equal(nm, "rt_b_stringp") ||
        al_equal(nm, "rt_b_slicep") ||
        al_equal(nm, "rt_b_string_length") ||
        al_equal(nm, "rt_b_slice_len") ||
        al_equal(nm, "rt_b_str") ||
        al_equal(nm, "rt_b_sym") ||
        al_equal(nm, "rt_b_string_downcase") ||
        al_equal(nm, "rt_b_string_to_symbol") ||
        al_equal(nm, "rt_b_symbol_to_string") ||
        al_equal(nm, "rt_b_string_to_number") ||
        al_equal(nm, "rt_b_sha256") ||
        al_equal(nm, "rt_b_sys_stat") ||
        al_equal(nm, "rt_b_sys_lstat") ||
        al_equal(nm, "rt_b_sys_readlink") ||
        al_equal(nm, "rt_b_sys_mkdir") ||
        al_equal(nm, "rt_b_sys_unlink") ||
        al_equal(nm, "rt_b_sys_readdir") ||
        al_equal(nm, "rt_b_slice_to_string") ||
        al_equal(nm, "rt_b_slice_to_symbol") ||
        al_equal(nm, "rt_b_shm_ring_attach") ||
        al_equal(nm, "rt_b_shm_ring_close") ||
        al_equal(nm, "rt_b_strbuf_len") ||
        al_equal(nm, "rt_b_strbuf_to_str"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 117n:
    {
      if ((al_equal(nm, "rt_b_unix_read_line_bounded") ||
        al_equal(nm, "rt_b_unix_write_bounded") ||
        al_equal(nm, "rt_b_u8_vec_set") ||
        al_equal(nm, "rt_b_u8_vec_find"))) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_unix_write") ||
        al_equal(nm, "rt_b_u8_vec_make") ||
        al_equal(nm, "rt_b_u8_vec_ref"))) {
        return 2n;
      } else if ((al_equal(nm, "rt_b_unix_listen") ||
        al_equal(nm, "rt_b_unix_accept") ||
        al_equal(nm, "rt_b_unix_connect") ||
        al_equal(nm, "rt_b_unix_read_line") ||
        al_equal(nm, "rt_b_unix_close") ||
        al_equal(nm, "rt_b_u8_vecp") ||
        al_equal(nm, "rt_b_u8_vec_from_list") ||
        al_equal(nm, "rt_b_u8_vec_len") ||
        al_equal(nm, "rt_b_u8_vec_sum"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 118n:
    {
      if (al_equal(nm, "rt_b_vec_ref")) {
        return 2n;
      } else if (al_equal(nm, "rt_b_vec_set")) {
        return 3n;
      } else if ((al_equal(nm, "rt_b_vecp") || al_equal(nm, "rt_b_vec_len"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 119n:
    {
      if (al_equal(nm, "rt_b_write_stdout")) {
        return 1n;
      } else if ((al_equal(nm, "rt_b_write_file") || al_equal(nm, "rt_b_write_elf_raw"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 120n:
    {
      if (al_equal(nm, "rt_b_xa_try")) {
        return 1n;
      } else if (al_equal(nm, "rt_b_xa_jit_call")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Return the fixed SysV argument count (`0..6`) for an `rt_*` target (using exact arity tables to avoid
 * false positives on dead scratch registers left by `h.catch.enter` or prior operations).
 */
// local
/** @param {string} tgt @returns {bigint} */
function xavAmirRtArity(tgt) {
  if (al_truthy(xavTrapLabelP(tgt))) {
    return 0n;
  } else if (((al_len(tgt) >= 6n) && al_truthy(stringEqAt(tgt, 0n, "rt_b_")))) {
    const c5 = al_at(tgt, 5n);
    const ar = ((c5 < 108n) ? xavAmirRtArityBLo(tgt, c5) : xavAmirRtArityBHi(tgt, c5));
    if ((ar >= 0n)) {
      return ar;
    } else {
      return 6n;
    }
  } else if ((al_equal(tgt, "rt_arena_enter") ||
    al_equal(tgt, "rt_arena_exit_mv") ||
    al_equal(tgt, "rt_sandbox_tick") ||
    al_equal(tgt, "rt_acr_poll") ||
    al_equal(tgt, "rt_acr_self") ||
    al_equal(tgt, "rt_freeze_const_globals") ||
    al_equal(tgt, "rt_gc_entry"))) {
    return 0n;
  } else if ((al_equal(tgt, "rt_alloc") ||
    al_equal(tgt, "rt_alloc_slow") ||
    al_equal(tgt, "rt_arena_exit") ||
    al_equal(tgt, "rt_tail_guard_chk") ||
    al_equal(tgt, "rt_unwind_return") ||
    al_equal(tgt, "rt_bad_ret") ||
    al_equal(tgt, "rt_w1d_in_nursery") ||
    al_equal(tgt, "rt_w1d_vec_writable") ||
    al_equal(tgt, "rt_w1d_strbuf_writable") ||
    al_equal(tgt, "rt_f64_box") ||
    al_equal(tgt, "rt_f64_box_slow") ||
    al_equal(tgt, "rt_f64_unbox") ||
    al_equal(tgt, "rt_f64_to_str_raw") ||
    al_equal(tgt, "rt_i64_to_val") ||
    al_equal(tgt, "rt_u64_to_val") ||
    al_equal(tgt, "rt_val_to_i64") ||
    al_equal(tgt, "rt_val_to_raw_i64") ||
    al_equal(tgt, "rt_neg") ||
    al_equal(tgt, "rt_fbip_reverse") ||
    al_equal(tgt, "rt_ffi_alloc_buf"))) {
    return 1n;
  } else if ((al_equal(tgt, "rt_add2") ||
    al_equal(tgt, "rt_add2_fold") ||
    al_equal(tgt, "rt_sub2") ||
    al_equal(tgt, "rt_sub2_fold") ||
    al_equal(tgt, "rt_mul2") ||
    al_equal(tgt, "rt_mul2_fold") ||
    al_equal(tgt, "rt_div2") ||
    al_equal(tgt, "rt_mod2") ||
    al_equal(tgt, "rt_cmp") ||
    al_equal(tgt, "rt_cmp_i") ||
    al_equal(tgt, "rt_equal_bool") ||
    al_equal(tgt, "rt_str_append2") ||
    al_equal(tgt, "rt_rem_slot") ||
    al_equal(tgt, "rt_f64_both") ||
    al_equal(tgt, "rt_arena_unwind_to_depth") ||
    al_equal(tgt, "rt_cstr_to_num") ||
    al_equal(tgt, "rt_ffi_free_buf"))) {
    return 2n;
  } else if ((al_equal(tgt, "rt_fbip_map_put") ||
    al_equal(tgt, "rt_fbip_vec_set") ||
    al_equal(tgt, "rt_slice_chk") ||
    al_equal(tgt, "rt_str_range_to_str") ||
    al_equal(tgt, "rt_str_range_to_sym") ||
    al_equal(tgt, "rt_sha256_blocks_shani") ||
    al_equal(tgt, "rt_crc32c_hw"))) {
    return 3n;
  } else if ((al_equal(tgt, "rt_map_get_str_range") || al_equal(tgt, "rt_str_range_eq"))) {
    return 4n;
  } else {
    return 6n;
  }
}

/**
 * Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
 * (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
 */
// local
/** @param {bigint} treg @param {XaiFpMap} fpm @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCheckIndTgt(treg, fpm, fnName, idx) {
  if ((al_len(fpm) === 0n)) {
    return "";
  } else if (fpm.has(al_wrap((treg + 16n)))) {
    return (fnName + "@" + al_str(idx) + ": forbidden indirect transfer to thread-context pointer in " + xavRegName(treg));
  } else if (fpm.has(treg)) {
    return (fnName + "@" + al_str(idx) + ": forbidden indirect transfer to frame pointer in " + xavRegName(treg));
  } else {
    return "";
  }
}

/**
 * Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
 * Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
 * `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
 */
/** @param {bigint} op @param {XaiAmirSt} st @param {string} fnName @param {bigint} idx @returns {string} */
function xavAmirCallProvErr(op, tgt, st, fnName, idx) {
  const fpm = al_at(st, 10n);
  if (((op === 59n) || (op === 60n))) {
    if (numberp(tgt)) {
      return xavAmirCheckIndTgt(tgt, fpm, fnName, idx);
    } else {
      return "";
    }
  } else if (((!stringp(tgt)) || (!(al_truthy(stringEqAt(tgt, 0n, "rt_")))))) {
    return "";
  } else if (al_truthy(xavTrapLabelP(tgt))) {
    return "";
  } else if (al_equal(tgt, "rt_arena_unwind_to")) {
    return (fnName + "@" + al_str(idx) + ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block");
  } else if (al_equal(tgt, "rt_call_clo")) {
    const we = xavAmirStagedWindowErr(st, 6n, 2n, tgt, fnName, idx);
    if ((!(al_equal(we, "")))) {
      return we;
    } else if ((al_len(fpm) === 0n)) {
      return "";
    } else {
      return xavAmirCheckCloRegs(fpm, tgt, 2n, fnName, idx);
    }
  } else if (al_truthy(xavRtVariadicNameP(tgt))) {
    const we = xavAmirStagedWindowErr(st, 7n, 6n, tgt, fnName, idx);
    if ((!(al_equal(we, "")))) {
      return we;
    } else if ((al_len(fpm) === 0n)) {
      return "";
    } else {
      return xavAmirCheckSysvN(2n, fpm, tgt, 6n, -1n, -1n, fnName, idx);
    }
  } else if ((al_len(fpm) === 0n)) {
    return "";
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    return xavAmirCheckSysvN(4n, fpm, tgt, -1n, 7n, -1n, fnName, idx);
  } else if (al_equal(tgt, "rt_tail_guard")) {
    return xavAmirCheckTgRegs(fpm, tgt, fnName, idx);
  } else if (al_equal(tgt, "rt_call_clo_vec")) {
    return xavAmirCheckCloRegs(fpm, tgt, -1n, fnName, idx);
  } else {
    return xavAmirCheckSysvN(xavAmirRtArity(tgt), fpm, tgt, -1n, -1n, -1n, fnName, idx);
  }
}

