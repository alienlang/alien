// [Alien pure view (ts) | 10 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}

/** Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`. */
export function xaAirOptLvU8IdxOff(idx: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const pn = al_vec_ref(iv, 1n);
  const pval = al_vec_ref(iv, 2n);
  const op = xaAirOptLoopDefOp(idx, fx);
  const args = xaAirOptLoopDefArgs(idx, fx);
  if (al_truthy(xaAirOptLoopUP(idx, pn, pval, fx))) {
    return cons(sym("zero"), null);
  } else if ((al_truthy(pval) &&
    al_equal(op, "l.sar") &&
    (xaListLen(args) === 2n) &&
    al_equal(xaAirOptLoopImm(nth(1n, args)), 3n) &&
    al_equal(xaAirOptLoopDefOp(nth(0n, args), fx), "l.add"))) {
    const aa = xaAirOptLoopDefArgs(nth(0n, args), fx);
    if ((al_truthy(xaAirOptLoopXP(nth(0n, aa), pn, true, fx)) &&
      al_truthy(xaAirOptLoopInvI64P(nth(1n, aa), lp, fx)))) {
      return cons(sym("tag"), nth(1n, aa));
    } else if ((al_truthy(xaAirOptLoopXP(nth(1n, aa), pn, true, fx)) &&
      al_truthy(xaAirOptLoopInvI64P(nth(0n, aa), lp, fx)))) {
      return cons(sym("tag"), nth(0n, aa));
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.add") && (xaListLen(args) === 2n))) {
    if ((al_truthy(xaAirOptLoopUP(nth(0n, args), pn, pval, fx)) &&
      al_truthy(xaAirOptLoopInvI64P(nth(1n, args), lp, fx)))) {
      return cons(sym("raw"), nth(1n, args));
    } else if ((al_truthy(xaAirOptLoopUP(nth(1n, args), pn, pval, fx)) &&
      al_truthy(xaAirOptLoopInvI64P(nth(0n, args), lp, fx)))) {
      return cons(sym("raw"), nth(0n, args));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index. */
export function xaAirOptLvU8LoadxOff(a: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const ins = (al_truthy(xaAirOptLicmVarP(a)) ? xaAirOptLoopDef(nth(1n, a), fx) : null);
  const args = (
    ((!(ins === null)) && al_equal(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.loadx"))
      ? xaAirInstArgs(ins)
      : null
  );
  const io = (
    ((xaListLen(args) === 5n) &&
      pairp(nth(0n, args)) &&
      al_eq(head(nth(0n, args)), sym("imm-type")) &&
      al_equal(al_str(nth(1n, nth(0n, args))), "i8") &&
      al_equal(xaAirOptLoopImm(nth(3n, args)), 1n) &&
      al_equal(xaAirOptLoopImm(nth(4n, args)), 11n) &&
      al_truthy(xaAirOptLicmVarP(nth(1n, args))) &&
      al_truthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1n, nth(1n, args)), al_vec_ref(fx, 2n)), "u8-vec")) &&
      al_truthy(xaAirOptLoopInvP(nth(1n, args), lp, fx)))
      ? xaAirOptLvU8IdxOff(nth(2n, args), lp, iv, fx)
      : null
  );
  if ((io === null)) {
    return null;
  } else {
    return cons(nth(1n, args), io);
  }
}

/** Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil. */
export function xaAirOptLvU8ZextOff(a: unknown, tagP: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const op = xaAirOptLoopDefOp(a, fx);
  const args = xaAirOptLoopDefArgs(a, fx);
  const z = ((!al_truthy(tagP)) ? a : ((al_equal(op, "l.shl") &&
    (xaListLen(args) === 2n) &&
    al_equal(xaAirOptLoopImm(nth(1n, args)), 3n)) ? nth(0n, args) : null));
  const za = (
    ((!(z === null)) && al_equal(xaAirOptLoopDefOp(z, fx), "l.zext"))
      ? xaAirOptLoopDefArgs(z, fx)
      : null
  );
  if ((pairp(za) && (xaListLen(za) === 2n))) {
    return xaAirOptLvU8LoadxOff(nth(1n, za), lp, iv, fx);
  } else {
    return null;
  }
}

/** Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`. */
export function xaAirOptLvS8Term(a: unknown, tagP: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const op = xaAirOptLoopDefOp(a, fx);
  const args = xaAirOptLoopDefArgs(a, fx);
  const bias = (al_truthy(tagP) ? 1024n : 128n);
  const a0 = (pairp(args) ? nth(0n, args) : null);
  const a1 = ((xaListLen(args) >= 2n) ? nth(1n, args) : null);
  const k1 = ((a1 === null) ? null : xaAirOptLoopImm(a1));
  if (((!al_truthy(tagP)) && al_equal(op, "l.sar") && al_equal(k1, 3n))) {
    return xaAirOptLvS8Term(a0, true, lp, iv, fx);
  } else if ((al_truthy(tagP) && al_equal(op, "l.shl") && al_equal(k1, 3n))) {
    return xaAirOptLvS8Term(a0, null, lp, iv, fx);
  } else if ((al_equal(op, "l.sub") && al_equal(k1, bias) && al_equal(xaAirOptLoopDefOp(a0, fx), "l.xor"))) {
    const xa = xaAirOptLoopDefArgs(a0, fx);
    const y = (al_equal(xaAirOptLoopImm(nth(1n, xa)), bias) ? nth(0n, xa) : (al_equal(xaAirOptLoopImm(nth(0n, xa)), bias) ? nth(1n, xa) : null));
    const ld = ((y === null) ? null : xaAirOptLvU8ZextOff(y, tagP, lp, iv, fx));
    if ((ld === null)) {
      return null;
    } else {
      return [sym("s8"), head(ld), tail(ld), null];
    }
  } else if (((!al_truthy(tagP)) && al_equal(op, "l.sext") && (xaListLen(args) === 2n))) {
    const ld = xaAirOptLvU8LoadxOff(a1, lp, iv, fx);
    if ((ld === null)) {
      return null;
    } else {
      return [sym("s8"), head(ld), tail(ld), null];
    }
  } else if (((!al_truthy(tagP)) &&
    al_equal(op, "l.sar") &&
    al_equal(k1, 56n) &&
    al_equal(xaAirOptLoopDefOp(a0, fx), "l.shl") &&
    al_equal(xaAirOptLoopImm(nth(1n, xaAirOptLoopDefArgs(a0, fx))), 56n))) {
    const ld = xaAirOptLvU8ZextOff(nth(0n, xaAirOptLoopDefArgs(a0, fx)), null, lp, iv, fx);
    if ((ld === null)) {
      return null;
    } else {
      return [sym("s8"), head(ld), tail(ld), null];
    }
  } else if ((al_equal(op, "l.and") && (xaListLen(args) === 2n))) {
    const k = (numberp(k1) ? k1 : xaAirOptLoopImm(a0));
    const y = (numberp(k1) ? a0 : a1);
    const m = ((!numberp(k)) ? -1n : (al_truthy(tagP) ? (((k & 7n) === 0n) ? (k >> 3n) : -1n) : k));
    const ld = (((m >= 0n) && (m <= 127n)) ? xaAirOptLvU8ZextOff(y, tagP, lp, iv, fx) : null);
    if ((ld === null)) {
      return null;
    } else {
      return [sym("mask"), head(ld), tail(ld), m];
    }
  } else {
    return null;
  }
}

/** Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms. */
export function xaAirOptLvMatchU8Mul(ma: unknown, k: unknown, aval: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const s0 = xaAirOptLvS8Term(nth(0n, ma), null, lp, iv, fx);
  const s1 = ((s0 === null) ? null : xaAirOptLvS8Term(nth(1n, ma), aval, lp, iv, fx));
  const t0 = (
    (al_truthy(aval) && ((s0 === null) || (s1 === null)))
      ? xaAirOptLvS8Term(nth(0n, ma), true, lp, iv, fx)
      : null
  );
  const t1 = ((t0 === null) ? null : xaAirOptLvS8Term(nth(1n, ma), null, lp, iv, fx));
  if (((!(s0 === null)) && (!(s1 === null)))) {
    return [sym("u8sdot"), s0, s1, k, aval];
  } else if (((!(t0 === null)) && (!(t1 === null)))) {
    return [sym("u8sdot"), t0, t1, k, aval];
  } else {
    return null;
  }
}

/** Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term. */
export function xaAirOptLvU8ChkOff(mb: unknown, os: unknown, pr: unknown, b0: unknown, lm1: unknown, iv: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown): unknown {
  const mo = xaAirOptLoopMat(tail(os), lp, fx, am, ms, 0n);
  if ((mo === null)) {
    return null;
  } else {
    const tagP = al_eq(head(os), sym("tag"));
    const u0 = (
      ((!al_truthy(tagP)) && al_truthy(al_vec_ref(iv, 2n)))
        ? xaAirOptLoopEmit(tail(mo), "lv_u0", "i64", "l.sar", [b0, [sym("imm-i"), 3n]], fx)
        : cons(b0, tail(mo))
    );
    const loR = xaAirOptLoopEmit2(tail(u0), "lv_ol", "i64", "lv_ov0", "b1", "l.add.ovf", [head(mo), head(u0)], fx);
    const hiR = xaAirOptLoopEmit2(
      nth(2n, loR),
      "lv_oh",
      "i64",
      "lv_ov1",
      "b1",
      "l.add.ovf",
      [head(mo), (al_truthy(tagP) ? lm1 : al_vec_ref(pr, 3n))],
      fx
    );
    const z0 = xaAirOptLoopEmit(
      nth(2n, hiR),
      "lv_z0",
      "i64",
      "l.zext",
      [[sym("imm-type"), "i64"], nth(1n, loR)],
      fx
    );
    const z1 = xaAirOptLoopEmit(tail(z0), "lv_z1", "i64", "l.zext", [[sym("imm-type"), "i64"], nth(1n, hiR)], fx);
    const zo = xaAirOptLoopEmit(tail(z1), "lv_zo", "i64", "l.or", [head(z0), head(z1)], fx);
    const cOv = xaAirOptLoopEmit(tail(zo), "lv_no", "b1", "l.eq", [head(zo), [sym("imm-i"), 0n]], fx);
    const ilo = (
      al_truthy(tagP)
        ? xaAirOptLoopEmit(tail(cOv), "lv_il", "i64", "l.sar", [nth(0n, loR), [sym("imm-i"), 3n]], fx)
        : cons(nth(0n, loR), tail(cOv))
    );
    const ihi = (
      al_truthy(tagP)
        ? xaAirOptLoopEmit(tail(ilo), "lv_ih", "i64", "l.sar", [nth(0n, hiR), [sym("imm-i"), 3n]], fx)
        : cons(nth(0n, hiR), tail(ilo))
    );
    const cGe = xaAirOptLoopEmit(tail(ihi), "lv_ge", "b1", "l.ge", [head(ilo), [sym("imm-i"), 0n]], fx);
    const cLt = xaAirOptLvChkLen(mb, 3n, head(ihi), tail(cGe), fx);
    const ob = (
      al_truthy(tagP)
        ? xaAirOptLoopEmit(tail(cLt), "lv_ou", "i64", "l.sar", [head(mo), [sym("imm-i"), 3n]], fx)
        : cons(head(mo), tail(cLt))
    );
    const boff = xaAirOptLoopEmit(tail(ob), "lv_bo", "i64", "l.add", [head(ob), [sym("imm-i"), 11n]], fx);
    const cs0 = [head(cOv), head(cGe), head(cLt)];
    if (al_truthy(tagP)) {
      const al = xaAirOptLoopEmit(tail(boff), "lv_oa", "i64", "l.and", [head(mo), [sym("imm-i"), 7n]], fx);
      const cAl = xaAirOptLoopEmit(tail(al), "lv_oc", "b1", "l.eq", [head(al), [sym("imm-i"), 0n]], fx);
      return [head(boff), cons(head(cAl), cs0), tail(cAl)];
    } else {
      return [head(boff), cs0, tail(boff)];
    }
  }
}

/** Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term. */
export function xaAirOptLvU8ChkTerm(term: unknown, pr: unknown, b0: unknown, lm1: unknown, iv: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown): unknown {
  const mb = xaAirOptLoopMat(nth(1n, term), lp, fx, am, ms, 0n);
  const os = nth(2n, term);
  const vbty = [sym("vec"), "i8", 16n];
  const prep = ((mb === null) ? null : (al_eq(head(os), sym("zero")) ? (() => {
    const cl = xaAirOptLvChkLen(head(mb), 3n, al_vec_ref(pr, 3n), tail(mb), fx);
    return [null, [head(cl)], tail(cl)];
  })() : xaAirOptLvU8ChkOff(head(mb), os, pr, b0, lm1, iv, lp, fx, am, tail(mb))));
  if ((prep === null)) {
    return null;
  } else if (al_eq(head(term), sym("mask"))) {
    const vm = xaAirOptLoopEmit(
      nth(2n, prep),
      "lv_vm",
      vbty,
      "v.broadcast",
      [[sym("imm-type"), vbty], [sym("imm-i"), nth(3n, term)]],
      fx
    );
    return [head(mb), nth(0n, prep), head(vm), nth(1n, prep), tail(vm)];
  } else {
    return [head(mb), nth(0n, prep), null, nth(1n, prep), nth(2n, prep)];
  }
}

/** Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil. */
export function xaAirOptLvEmitU8Sdot(fn: unknown, fx: unknown, lp: unknown, iv: unknown, spec: unknown): unknown {
  const dk = xaAirOptLoopDisp(lp, fx, new Map());
  const am = al_vec_ref(dk, 2n);
  const pr = xaAirOptLvPreRange(lp, iv, fx, dk, 16n);
  const b0 = ((pr === null) ? null : xaAirOptLoopB0(iv, dk, al_vec_ref(pr, 4n), fx));
  const lm1 = (
    (b0 === null)
      ? null
      : xaAirOptLoopEmit(tail(b0), "lv_lm", "i64", "l.sub", [al_vec_ref(pr, 2n), [sym("imm-i"), 1n]], fx)
  );
  const tc = (
    (lm1 === null)
      ? null
      : xaAirOptLoopEmit(tail(lm1), "lv_tc", "i64", "l.sub", [al_vec_ref(pr, 2n), head(b0)], fx)
  );
  const cTc = (
    (tc === null)
      ? null
      : xaAirOptLoopEmit(
        tail(tc),
        "lv_cm",
        "b1",
        "l.le",
        [head(tc), [sym("imm-i"), (al_truthy(al_vec_ref(iv, 2n)) ? 4194176n : 524272n)]],
        fx
      )
  );
  const cAl = ((cTc === null) ? null : (al_truthy(al_vec_ref(iv, 2n)) ? (() => {
    const ba = xaAirOptLoopEmit(tail(cTc), "lv_ba", "i64", "l.and", [head(b0), [sym("imm-i"), 7n]], fx);
    return xaAirOptLoopEmit(tail(ba), "lv_bc", "b1", "l.eq", [head(ba), [sym("imm-i"), 0n]], fx);
  })() : cons(null, tail(cTc))));
  const ta = (
    (cAl === null)
      ? null
      : xaAirOptLvU8ChkTerm(al_vec_ref(spec, 1n), pr, head(b0), head(lm1), iv, lp, fx, am, tail(cAl))
  );
  const tb = (
    (ta === null)
      ? null
      : xaAirOptLvU8ChkTerm(al_vec_ref(spec, 2n), pr, head(b0), head(lm1), iv, lp, fx, am, nth(4n, ta))
  );
  if ((tb === null)) {
    return null;
  } else {
    const vty = [sym("vec"), "i32", 4n];
    const vz = xaAirOptLoopEmit(
      nth(4n, tb),
      "lv_vz",
      vty,
      "v.broadcast",
      [[sym("imm-type"), vty], [sym("imm-i"), 0n]],
      fx
    );
    const cs0 = append(nth(3n, ta), append(nth(3n, tb), cons(head(cTc), al_vec_ref(pr, 0n))));
    const all = xaAirOptLoopAll(((head(cAl) === null) ? cs0 : cons(head(cAl), cs0)), tail(vz), fx);
    const tk0 = al_vec_ref(tail(all), 1n);
    const vbNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_vb", 0n, al_vec_ref(fx, 1n), tk0);
    const veNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_ve", 0n, al_vec_ref(fx, 1n), mapPut(tk0, vbNm, true));
    const tk1 = mapPut(mapPut(tk0, vbNm, true), veNm, true);
    const vaN = xaAirOptLicmFresh("lv_va", "_", 0n, al_vec_ref(fx, 2n), tk1);
    const vh = xaAirOptLvMkVhdr(lp, iv, fx, al_vec_ref(pr, 1n), [[vaN, vty]], vbNm, veNm, mapPut(tk1, vaN, true));
    const vbody = xaAirOptLvU8SdotBody(vbNm, nth(1n, vh), nth(2n, vh), nth(3n, vh), nth(4n, vh), ta, tb, iv, fx, nth(5n, vh));
    const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
    const dterm = xaAirMkTerm(
      "br",
      [
        head(all),
        [sym("blk-ref"), nth(1n, vh), append(dps, [head(vz)])],
        [sym("blk-ref"), al_vec_ref(lp, 5n), dps]
      ],
      null,
      null
    );
    return cons(
      xaAirOptLoopAssemble(
        fn,
        fx,
        lp,
        new Map(),
        [
          xaAirOptLoopDispBlk(dk, tail(all), dterm),
          nth(0n, vh),
          head(vbody),
          xaAirOptLvU8SdotExit(veNm, lp, spec, fx, tail(vbody))
        ],
        al_vec_ref(dk, 0n)
      ),
      nth(1n, vh)
    );
  }
}

/** Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`. */
export function xaAirOptLvU8SdotBody(vbNm: unknown, vhNm: unknown, hvars: unknown, evars: unknown, xv: unknown, ta: unknown, tb: unknown, iv: unknown, fx: unknown, taken: unknown): unknown {
  const vbty = [sym("vec"), "i8", 16n];
  const vty = [sym("vec"), "i32", 4n];
  const ms0 = xaAirOptLoopMs(taken);
  const u = (
    al_truthy(al_vec_ref(iv, 2n))
      ? xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3n]], fx)
      : cons(xv, ms0)
  );
  const oa = xaAirOptLoopEmit(
    tail(u),
    "lv_oa",
    "i64",
    "l.add",
    [head(u), ((nth(1n, ta) === null) ? [sym("imm-i"), 11n] : nth(1n, ta))],
    fx
  );
  const ob = (
    ((nth(1n, ta) === null) && (nth(1n, tb) === null))
      ? oa
      : xaAirOptLoopEmit(
        tail(oa),
        "lv_ob",
        "i64",
        "l.add",
        [head(u), ((nth(1n, tb) === null) ? [sym("imm-i"), 11n] : nth(1n, tb))],
        fx
      )
  );
  const la0 = xaAirOptLoopEmit(
    tail(ob),
    "lv_la",
    vbty,
    "v.load",
    [[sym("imm-type"), vbty], nth(0n, ta), head(oa)],
    fx
  );
  const la = (
    (nth(2n, ta) === null)
      ? la0
      : xaAirOptLoopEmit(tail(la0), "lv_ma", vbty, "v.and", [head(la0), nth(2n, ta)], fx)
  );
  const lb0 = xaAirOptLoopEmit(
    tail(la),
    "lv_lb",
    vbty,
    "v.load",
    [[sym("imm-type"), vbty], nth(0n, tb), head(ob)],
    fx
  );
  const lb = (
    (nth(2n, tb) === null)
      ? lb0
      : xaAirOptLoopEmit(tail(lb0), "lv_mb", vbty, "v.and", [head(lb0), nth(2n, tb)], fx)
  );
  const va2 = xaAirOptLoopEmit(tail(lb), "lv_vd", vty, "v.sdot", [nth(0n, evars), head(la), head(lb)], fx);
  const in_ = xaAirOptLvStepIv(xv, iv, 16n, tail(va2), fx);
  const blk = xaAirMkBlk(
    -1n,
    vbNm,
    null,
    xaAirListToVec(reverse(al_vec_ref(tail(in_), 0n))),
    xaAirOptLoopJump(
      [
        sym("blk-ref"),
        vhNm,
        append(xaAirOptLvSetNth(hvars, al_vec_ref(iv, 0n), head(in_), 0n, null), [head(va2)])
      ]
    ),
    null
  );
  return cons(blk, al_vec_ref(tail(in_), 1n));
}

/** Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop. */
export function xaAirOptLvU8SdotExit(veNm: unknown, lp: unknown, spec: unknown, fx: unknown, taken: unknown): unknown {
  const vty = [sym("vec"), "i32", 4n];
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const r = xaAirOptLoopNameVals(hps, fx, new Map(), taken);
  const eps0 = xaAirOptLoopRenParams(hps, head(r), null);
  const hvs = xaAirOptLoopParamVars(eps0, null);
  const vaN = xaAirOptLicmFresh("lv_ea", "_", 0n, al_vec_ref(fx, 2n), tail(r));
  const sm = xaAirOptLvRed4I32([sym("var"), vaN], "l.add", xaAirOptLoopMs(mapPut(tail(r), vaN, true)), fx);
  const aidx = al_vec_ref(spec, 3n);
  const comb = xaAirOptLvAddAcc(head(sm), nth(aidx, hvs), al_vec_ref(spec, 4n), tail(sm), fx);
  return xaAirMkBlk(
    -1n,
    veNm,
    append(eps0, [[vaN, vty]]),
    xaAirListToVec(reverse(al_vec_ref(tail(comb), 0n))),
    xaAirOptLoopJump([sym("blk-ref"), al_vec_ref(lp, 5n), xaAirOptLvSetNth(hvs, aidx, head(comb), 0n, null)]),
    null
  );
}

