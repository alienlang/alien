// [Alien pure view (ts) | 136 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when `fn` carries the `-O2` `loop-opt` attribute. */
export function xaAirIpaLoopOptP(fn: unknown): unknown {
  return xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt");
}

/** True when any block of `blocks` from `b` carries a `handler` attribute. */
export function xaAirIpaHasHandlerP(blocks: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "handler"))) {
    return true;
  } else {
    return xaAirIpaHasHandlerP(blocks, al_wrap((b + 1n)), nb);
  }
}

/** True when `fn` is eligible as an IPA callee within `max-insts` total instructions. */
export function xaAirIpaCalleeOkP(fn: unknown, maxInsts: bigint): unknown {
  if (((fn === null) || al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn)))) {
    return null;
  } else {
    const blks = xaAirFnBlocks(fn);
    const nb = al_len(blks);
    return (
      al_bool((nb > 0n)) &&
      (
        al_bool((xaListLen(xaAirBlkParams(al_vec_ref(blks, 0n))) === xaListLen(xaAirFnParams(fn)))) &&
        (
          al_bool((!(al_truthy(xaAirIpaHasHandlerP(blks, 0n, nb))))) &&
          al_bool((xaAirOptHInlineCountInstsBlks(blks, 0n, nb, 0n) <= maxInsts))
        )
      )
    );
  }
}

/** True when a `call` instruction has no attributes or facts blocking IPA specialization. */
export function xaAirIpaCallOkP(ins: unknown, vt: unknown): unknown {
  const attrs = xaAirInstAttrs(ins);
  const facts = xaAirInstFacts(ins);
  return (
    al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "noinline"))))) &&
    (
      al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "ret-guard"))))) &&
      (
        al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "cap"))))) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "caps"))))) &&
          (
            al_bool((!(al_truthy(xaAirVHasFactP(facts, "unique"))))) &&
            (
              al_bool((!(al_truthy(xaAirVHasFactP(facts, "consuming"))))) &&
              al_bool((!(al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt)))))
            )
          )
        )
      )
    )
  );
}

/** Returns the originating source function name of `fn`, preserving any existing `ipa-owner` attribute. */
export function xaAirIpaOriginName(fn: unknown): unknown {
  const a = xaAirVGetAttr(xaAirFnAttrs(fn), "ipa-owner");
  if ((pairp(a) && stringp(tail(a)))) {
    return tail(a);
  } else {
    return xaAirFnName(fn);
  }
}

/** Strips `entry`, `ffi-export`, and `ipa-owner` attributes from `attrs` for a specialized clone. */
export function xaAirIpaStripCloneAttrs(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else if (al_truthy((() => {
    const a = head(attrs);
    return (
      al_equal(a, "entry")
        ? true
        : (
          al_equal(a, "ffi-export")
            ? true
            : (
              pairp(a)
                ? (() => {
                  const k = al_str(head(a));
                  return (al_equal(k, "entry") || (al_equal(k, "ffi-export") || al_equal(k, "ipa-owner")));
                })()
                : null
            )
        )
    );
  })())) {
    return xaAirIpaStripCloneAttrs(tail(attrs), acc);
  } else {
    return xaAirIpaStripCloneAttrs(tail(attrs), cons(head(attrs), acc));
  }
}

/**
 * Builds clone function attributes from `attrs`, `caller-attrs`, and originating source name `own`:
 * strips `entry`/`ffi-export`, copies `loop-opt`/`no-loop-vec`/`acr-preempt` from `caller-attrs`, and attaches `ipa-owner`.
 */
export function xaAirIpaCloneAttrs(attrs: unknown, callerAttrs: unknown, own: unknown): unknown {
  const base = xaAirIpaStripCloneAttrs(attrs, null);
  const a1 = (al_truthy(xaAirOptLicmTagP(base, "loop-opt")) ? base : cons("loop-opt", base));
  const a2 = (
    (al_truthy(xaAirOptLicmTagP(callerAttrs, "no-loop-vec")) &&
      (!(al_truthy(xaAirOptLicmTagP(a1, "no-loop-vec")))))
      ? cons("no-loop-vec", a1)
      : a1
  );
  const a3 = (
    (al_truthy(xaAirOptLicmTagP(callerAttrs, "acr-preempt")) &&
      (!(al_truthy(xaAirOptLicmTagP(a2, "acr-preempt")))))
      ? cons("acr-preempt", a2)
      : a2
  );
  return cons([sym("ipa-owner"), own], a3);
}

/** Drops any `(bmask ...)` attribute from `attrs` (argument positions change when HOF calls are specialized). */
export function xaAirIpaDropBmask(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else if ((pairp(head(attrs)) && al_equal(al_str(head(head(attrs))), "bmask"))) {
    return xaAirIpaDropBmask(tail(attrs), acc);
  } else {
    return xaAirIpaDropBmask(tail(attrs), cons(head(attrs), acc));
  }
}

/** Allocates a fresh ASCII-safe module-private function name `__ipa_<pfx>_<id>` not in `fm`. */
export function xaAirIpaFreshName(pfx: unknown, id: bigint, fm: unknown): unknown {
  const cand = ("__ipa_" + (pfx + ("_" + al_str(id))));
  if (fm.has(cand)) {
    return xaAirIpaFreshName(pfx, al_wrap((id + 1n)), fm);
  } else {
    return cons(cand, al_wrap((id + 1n)));
  }
}

/** True when every operand of `ops` has type `val` in `vt` and carries neither `unique` nor `consuming`. */
export function xaAirIpaValCapsOkP(ops: unknown, vt: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if ((!(al_eq(xaAirVOpTag(head(ops)), sym("var"))))) {
    return null;
  } else {
    const nm = xaAirVOpArg1(head(ops));
    const ty = xaAirVOpType(head(ops), vt);
    const fs = xaAirVValFacts(nm, vt);
    if (((!(ty === null)) &&
      al_equal(al_str(ty), "val") &&
      (!(al_truthy(xaAirVHasFactP(fs, "unique")))) &&
      (!(al_truthy(xaAirVHasFactP(fs, "consuming")))))) {
      return xaAirIpaValCapsOkP(tail(ops), vt);
    } else {
      return null;
    }
  }
}

/** True when every operand of `ops` has type `val` in `vt`. */
export function xaAirIpaOpsAllValP(ops: unknown, vt: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const ty = xaAirVOpType(head(ops), vt);
    if (((!(ty === null)) && al_equal(al_str(ty), "val"))) {
      return xaAirIpaOpsAllValP(tail(ops), vt);
    } else {
      return null;
    }
  }
}

/** True when any operand of `ops` references a variable in `vset` (recursing into blk-ref/sw-arm). */
export function xaAirIpaOpsRefP(ops: unknown, vset: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      if (vset.has(nth(1n, op))) {
        return true;
      } else {
        return xaAirIpaOpsRefP(tail(ops), vset);
      }
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirIpaOpsRefP(xaAppendFast(nth(2n, op), tail(ops)), vset);
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirIpaOpsRefP(cons(nth(2n, op), tail(ops)), vset);
    } else {
      return xaAirIpaOpsRefP(tail(ops), vset);
    }
  }
}

/** True when any operand of `ops` except index `skip` references a variable in `vset`. */
export function xaAirIpaOpsRefExceptP(ops: unknown, i: bigint, skip: bigint, vset: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if ((i === skip)) {
    return xaAirIpaOpsRefExceptP(tail(ops), al_wrap((i + 1n)), skip, vset);
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("var")) && vset.has(xaAirVOpArg1(head(ops))))) {
    return true;
  } else {
    return xaAirIpaOpsRefExceptP(tail(ops), al_wrap((i + 1n)), skip, vset);
  }
}

/** Builds a list of `n` copies of `v`. */
export function xaAirIpaRepeat(n: bigint, v: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAirIpaRepeat(al_wrap((n - 1n)), v, cons(v, acc));
  }
}

/** Gets the integer count for `k` in map `m`, defaulting to 0. */
export function xaAirIpaGetCnt(m: unknown, k: unknown): unknown {
  const v = (m.get(k) ?? null);
  if ((v === null)) {
    return 0n;
  } else {
    return v;
  }
}

/** Resolves `opnd` to a known local `h.clo.new` closure `(lam-name lam-fn caps k)` in `caller`, or nil. */
export function xaAirIpaCloOrigin(opnd: unknown, caller: unknown, fm: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const vt = xaAirFnValtbl(caller);
    const ve = (vt.get(xaAirVOpArg1(opnd)) ?? null);
    if (((ve === null) || (!(al_equal(nth(5n, ve), "h.clo.new"))))) {
      return null;
    } else {
      const ins = al_vec_ref(xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(caller), nth(3n, ve))), nth(4n, ve));
      const args = xaAirInstArgs(ins);
      const lname = (
        (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
          ? al_str(xaAirVOpArg1(head(args)))
          : null
      );
      const lfn = ((lname === null) ? null : (fm.get(lname) ?? null));
      const caps = (pairp(args) ? tail(args) : null);
      const nc = xaListLen(caps);
      if (((lfn === null) ||
        (nc > 4n) ||
        (!al_truthy(xaAirSroaLamOkP(lfn))) ||
        (!(al_truthy(xaAirIpaValCapsOkP(caps, vt)))))) {
        return null;
      } else {
        const lblks = xaAirFnBlocks(lfn);
        const lnb = al_len(lblks);
        const ok = (
          (nc === 0n)
            ? al_bool((al_len(xaAirSroaSelfScan(lblks, 0n, lnb, new Map())) === 0n))
            : al_bool((!(al_truthy(xaAirOptHInlineEntryHasPredP(lblks, 0n, lnb, xaAirFnBlkidx(lfn))))))
        );
        if (al_truthy(ok)) {
          return [lname, lfn, caps, nc];
        } else {
          return null;
        }
      }
    }
  }
}

/** Records incoming block-reference argument lists for each target block name into `inc`. */
export function xaAirIpaAddIncOps(ops: unknown, inc: unknown): unknown {
  if ((ops === null)) {
    return inc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      const bn = nth(1n, op);
      return xaAirIpaAddIncOps(tail(ops), mapPut(inc, bn, cons(nth(2n, op), (inc.get(bn) ?? null))));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirIpaAddIncOps(cons(nth(2n, op), tail(ops)), inc);
    } else {
      return xaAirIpaAddIncOps(tail(ops), inc);
    }
  }
}

/** Collects all incoming edge argument lists per block name across `blocks`. */
export function xaAirIpaCollectInc(blocks: unknown, b: bigint, nb: bigint, inc: unknown): unknown {
  if ((b >= nb)) {
    return inc;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    return xaAirIpaCollectInc(blocks, al_wrap((b + 1n)), nb, ((term === null) ? inc : xaAirIpaAddIncOps(xaAirTermArgs(term), inc)));
  }
}

/** True when every incoming edge list in `edges` passes a variable in `aset` at index `pos`. */
export function xaAirIpaEdgesAllInP(edges: unknown, pos: bigint, aset: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else {
    const a = nth(pos, head(edges));
    if (((!(a === null)) && al_eq(xaAirVOpTag(a), sym("var")) && aset.has(xaAirVOpArg1(a)))) {
      return xaAirIpaEdgesAllInP(tail(edges), pos, aset);
    } else {
      return null;
    }
  }
}

/** Seeds candidate alias set with `root` and every non-entry block parameter of type `val`. */
export function xaAirIpaSeedBp(params: unknown, j: bigint, bname: unknown, pinfo: unknown, aset: unknown): unknown {
  if ((params === null)) {
    return cons(pinfo, aset);
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const ty = al_str(xaAirVParamType(p));
    if (al_equal(ty, "val")) {
      return xaAirIpaSeedBp(tail(params), al_wrap((j + 1n)), bname, mapPut(pinfo, nm, cons(bname, j)), mapPut(aset, nm, true));
    } else {
      return xaAirIpaSeedBp(tail(params), al_wrap((j + 1n)), bname, pinfo, aset);
    }
  }
}

/** Seeds candidate alias block parameters across blocks `1..nb-1`. */
export function xaAirIpaSeedBlks(blocks: unknown, b: bigint, nb: bigint, pinfo: unknown, aset: unknown): unknown {
  if ((b >= nb)) {
    return cons(pinfo, aset);
  } else {
    const blk = al_vec_ref(blocks, b);
    const r = xaAirIpaSeedBp(xaAirBlkParams(blk), 0n, xaAirBlkName(blk), pinfo, aset);
    return xaAirIpaSeedBlks(blocks, al_wrap((b + 1n)), nb, head(r), tail(r));
  }
}

/** Prunes one round of candidate block parameters whose incoming edges are not all in `aset`. */
export function xaAirIpaPruneBp(ks: unknown, pinfo: unknown, inc: unknown, aset: unknown, chg: unknown): unknown {
  if ((ks === null)) {
    return cons(aset, chg);
  } else {
    const nm = head(ks);
    const pj = (pinfo.get(nm) ?? null);
    const edges = (inc.get(head(pj)) ?? null);
    const ok = (pairp(edges) ? xaAirIpaEdgesAllInP(edges, tail(pj), aset) : null);
    if (al_truthy(ok)) {
      return xaAirIpaPruneBp(tail(ks), pinfo, inc, aset, chg);
    } else {
      return xaAirIpaPruneBp(tail(ks), pinfo, inc, mapDel(aset, nm), true);
    }
  }
}

/** Greatest-fixed-point computation of block-parameter aliases of entry parameter `root`. */
export function xaAirIpaAliasGfp(pinfo: unknown, inc: unknown, aset: unknown, fuel: bigint): unknown {
  if ((fuel <= 0n)) {
    return aset;
  } else {
    const r = xaAirIpaPruneBp(mapKeys(pinfo), pinfo, inc, aset, null);
    if (al_truthy(tail(r))) {
      return xaAirIpaAliasGfp(pinfo, inc, head(r), al_wrap((fuel - 1n)));
    } else {
      return head(r);
    }
  }
}

/** Computes the alias set of entry parameter `idx` in `hof`, or nil if entry back-edges break it. */
export function xaAirIpaHofAliases(hof: unknown, idx: bigint): unknown {
  const blocks = xaAirFnBlocks(hof);
  const nb = al_len(blocks);
  const e = al_vec_ref(blocks, 0n);
  const p = nth(idx, xaAirBlkParams(e));
  if (((p === null) || (!(al_equal(al_str(xaAirVParamType(p)), "val"))))) {
    return null;
  } else {
    const root = xaAirVParamName(p);
    const inc = xaAirIpaCollectInc(blocks, 0n, nb, new Map());
    const sd = xaAirIpaSeedBlks(blocks, 1n, nb, new Map(), mapPut(new Map(), root, true));
    const aset = xaAirIpaAliasGfp(head(sd), inc, tail(sd), al_wrap((al_len(head(sd)) + 2n)));
    const eEdges = (inc.get(xaAirBlkName(e)) ?? null);
    if (((eEdges === null) || al_truthy(xaAirIpaEdgesAllInP(eEdges, idx, aset)))) {
      return aset;
    } else {
      return null;
    }
  }
}

/** Classifies one instruction's uses of `aset` inside `hof`; returns updated `sites` or nil on escape. */
export function xaAirIpaHofClsInst(ins: unknown, key: unknown, hofName: unknown, hofParams: unknown, hofRets: unknown, idx: bigint, larity: bigint, vt: unknown, aset: unknown, sites: unknown): unknown {
  const args = xaAirInstArgs(ins);
  if ((!(al_truthy(xaAirIpaOpsRefP(args, aset))))) {
    return sites;
  } else {
    const op = al_str(xaAirInstOp(ins));
    const dsts = xaAirInstDsts(ins);
    if ((al_equal(op, "call.clo") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      aset.has(xaAirVOpArg1(head(args))) &&
      (!(al_truthy(xaAirIpaOpsRefP(tail(args), aset)))) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(al_str(xaAirVDstType(head(dsts))), "val") &&
      al_truthy(xaAirSroaCloAttrsOk(xaAirInstAttrs(ins))) &&
      (xaListLen(tail(args)) === larity) &&
      al_truthy(xaAirIpaOpsAllValP(tail(args), vt)))) {
      return mapPut(sites, key, sym("clo"));
    } else if ((al_equal(op, "call.rt") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_equal(xaAirVCalleeName(args), "rt_b_funcall") &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      aset.has(xaAirVOpArg1(nth(1n, args))) &&
      (!(al_truthy(xaAirIpaOpsRefP(tail(tail(args)), aset)))) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(al_str(xaAirVDstType(head(dsts))), "val") &&
      al_truthy(xaAirSroaCloAttrsOk(xaAirInstAttrs(ins))) &&
      (xaListLen(tail(tail(args))) === larity) &&
      al_truthy(xaAirIpaOpsAllValP(tail(tail(args)), vt)))) {
      return mapPut(sites, key, sym("fc"));
    } else if ((al_equal(op, "call") &&
      pairp(args) &&
      al_equal(xaAirVCalleeName(args), hofName) &&
      al_truthy(xaAirIpaCallOkP(ins, vt)) &&
      al_truthy(xaAirOptHInlineArgsMatchP(tail(args), hofParams, vt)) &&
      al_truthy(xaAirOptHInlineDstsMatchP(dsts, hofRets)) &&
      al_truthy((() => {
        const a = nth(idx, tail(args));
        return (
          al_bool((!(a === null))) &&
          (al_eq(xaAirVOpTag(a), sym("var")) && al_bool(aset.has(xaAirVOpArg1(a))))
        );
      })()) &&
      (!(al_truthy(xaAirIpaOpsRefExceptP(tail(args), 0n, idx, aset)))))) {
      return mapPut(sites, key, sym("self"));
    } else {
      return null;
    }
  }
}

/** Classifies all instructions of block `b` inside `hof`. */
export function xaAirIpaHofClsInsts(insts: unknown, i: bigint, n: bigint, b: bigint, hofName: unknown, hofParams: unknown, hofRets: unknown, idx: bigint, larity: bigint, vt: unknown, aset: unknown, sites: unknown): unknown {
  if ((sites === null)) {
    return null;
  } else if ((i >= n)) {
    return sites;
  } else {
    const ns = xaAirIpaHofClsInst(al_vec_ref(insts, i), xaAirSroaKey(b, i), hofName, hofParams, hofRets, idx, larity, vt, aset, sites);
    return xaAirIpaHofClsInsts(insts, al_wrap((i + 1n)), n, b, hofName, hofParams, hofRets, idx, larity, vt, aset, ns);
  }
}

/** Checks that every edge argument in `bargs` that belongs to `aset` lands on a target param in `aset`. */
export function xaAirIpaHofEdgeOkP(bargs: unknown, tparams: unknown, aset: unknown): unknown {
  if (((bargs === null) && (tparams === null))) {
    return true;
  } else if (((bargs === null) || (tparams === null))) {
    return null;
  } else {
    const a = head(bargs);
    const tp = head(tparams);
    if ((al_eq(xaAirVOpTag(a), sym("var")) &&
      aset.has(xaAirVOpArg1(a)) &&
      (!aset.has(xaAirVParamName(tp))))) {
      return null;
    } else {
      return xaAirIpaHofEdgeOkP(tail(bargs), tail(tparams), aset);
    }
  }
}

/** Checks all `blk-ref` targets of a jump/br/switch terminator for `aset` escapes. */
export function xaAirIpaHofBranchOkP(ops: unknown, blocks: unknown, blkidx: unknown, aset: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      if (aset.has(nth(1n, op))) {
        return null;
      } else {
        return xaAirIpaHofBranchOkP(tail(ops), blocks, blkidx, aset);
      }
    } else if (al_eq(tag, sym("blk-ref"))) {
      const bi = (blkidx.get(nth(1n, op)) ?? null);
      if (((bi === null) ||
        (!(al_truthy(xaAirIpaHofEdgeOkP(nth(2n, op), xaAirBlkParams(al_vec_ref(blocks, bi)), aset)))))) {
        return null;
      } else {
        return xaAirIpaHofBranchOkP(tail(ops), blocks, blkidx, aset);
      }
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirIpaHofBranchOkP(cons(nth(2n, op), tail(ops)), blocks, blkidx, aset);
    } else {
      return xaAirIpaHofBranchOkP(tail(ops), blocks, blkidx, aset);
    }
  }
}

/** Classifies one block's terminator for `aset`; returns updated `tsites` or nil on escape. */
export function xaAirIpaHofClsTerm(term: unknown, b: bigint, blocks: unknown, blkidx: unknown, hofName: unknown, hofParams: unknown, hofRets: unknown, idx: bigint, larity: bigint, vt: unknown, aset: unknown, tsites: unknown): unknown {
  if ((term === null)) {
    return tsites;
  } else {
    const args = xaAirTermArgs(term);
    if ((!(al_truthy(xaAirIpaOpsRefP(args, aset))))) {
      return tsites;
    } else {
      const op = al_str(xaAirTermOp(term));
      if ((al_equal(op, "jump") || al_equal(op, "br") || al_equal(op, "switch"))) {
        if (al_truthy(xaAirIpaHofBranchOkP(args, blocks, blkidx, aset))) {
          return tsites;
        } else {
          return null;
        }
      } else if ((al_equal(op, "tailcall.clo") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        aset.has(xaAirVOpArg1(head(args))) &&
        (!(al_truthy(xaAirIpaOpsRefP(tail(args), aset)))) &&
        al_equal(hofRets, ["val"]) &&
        al_truthy(xaAirSroaCloAttrsOk(xaAirTermAttrs(term))) &&
        (xaListLen(tail(args)) === larity) &&
        al_truthy(xaAirIpaOpsAllValP(tail(args), vt)))) {
        return mapPut(tsites, b, sym("tail-clo"));
      } else if ((al_equal(op, "tailcall") &&
        pairp(args) &&
        al_equal(xaAirVCalleeName(args), hofName) &&
        (xaAirTermAttrs(term) === null) &&
        al_truthy(xaAirOptHInlineArgsMatchP(tail(args), hofParams, vt)) &&
        al_truthy((() => {
          const a = nth(idx, tail(args));
          return (
            al_bool((!(a === null))) &&
            (al_eq(xaAirVOpTag(a), sym("var")) && al_bool(aset.has(xaAirVOpArg1(a))))
          );
        })()) &&
        (!(al_truthy(xaAirIpaOpsRefExceptP(tail(args), 0n, idx, aset)))))) {
        return mapPut(tsites, b, sym("tail-self"));
      } else {
        return null;
      }
    }
  }
}

/** True when `sites` or `tsites` contains at least one actual closure invocation (`clo`/`fc`/`tail-clo`). */
export function xaAirIpaHasInvokeP(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (al_truthy((() => {
    const v = (m.get(head(ks)) ?? null);
    return (al_eq(v, sym("clo")) || (al_eq(v, sym("fc")) || al_eq(v, sym("tail-clo"))));
  })())) {
    return true;
  } else {
    return xaAirIpaHasInvokeP(tail(ks), m);
  }
}

/** Walks all blocks of `hof` classifying uses of `aset`; returns `(aset sites tsites)` or nil. */
export function xaAirIpaHofScanBlks(blocks: unknown, b: bigint, nb: bigint, blkidx: unknown, hofName: unknown, hofParams: unknown, hofRets: unknown, idx: bigint, larity: bigint, vt: unknown, aset: unknown, sites: unknown, tsites: unknown): unknown {
  if ((b >= nb)) {
    if ((al_truthy(xaAirIpaHasInvokeP(mapKeys(sites), sites)) ||
      al_truthy(xaAirIpaHasInvokeP(mapKeys(tsites), tsites)))) {
      return [aset, sites, tsites];
    } else {
      return null;
    }
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const s1 = xaAirIpaHofClsInsts(insts, 0n, al_len(insts), b, hofName, hofParams, hofRets, idx, larity, vt, aset, sites);
    if ((s1 === null)) {
      return null;
    } else {
      const t1 = xaAirIpaHofClsTerm(xaAirBlkTerm(blk), b, blocks, blkidx, hofName, hofParams, hofRets, idx, larity, vt, aset, tsites);
      if ((t1 === null)) {
        return null;
      } else {
        return xaAirIpaHofScanBlks(blocks, al_wrap((b + 1n)), nb, blkidx, hofName, hofParams, hofRets, idx, larity, vt, aset, s1, t1);
      }
    }
  }
}

/** Analyzes whether `hof` can be specialized for parameter `idx` with a lambda of arity `larity`. */
export function xaAirIpaHofAnalyze(hof: unknown, idx: bigint, larity: bigint): unknown {
  const aset = xaAirIpaHofAliases(hof, idx);
  if ((aset === null)) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(hof);
    return xaAirIpaHofScanBlks(blocks, 0n, al_len(blocks), xaAirFnBlkidx(hof), xaAirFnName(hof), xaAirFnParams(hof), xaAirFnRets(hof), idx, larity, xaAirFnValtbl(hof), aset, new Map(), new Map());
  }
}

/** Drops parameters whose names belong to `aset` from `params`. */
export function xaAirIpaDropAliasParams(params: unknown, aset: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const p = head(params);
    return xaAirIpaDropAliasParams(tail(params), aset, (aset.has(xaAirVParamName(p)) ? acc : cons(p, acc)));
  }
}

/** Drops edge arguments corresponding to target block parameters in `aset`. */
export function xaAirIpaDropAliasArgs(bargs: unknown, tparams: unknown, aset: unknown, acc: unknown): unknown {
  if (((bargs === null) || (tparams === null))) {
    return reverse(acc);
  } else {
    return xaAirIpaDropAliasArgs(tail(bargs), tail(tparams), aset, (aset.has(xaAirVParamName(head(tparams))) ? acc : cons(head(bargs), acc)));
  }
}

/** Rewrites one `blk-ref` operand for a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges. */
export function xaAirIpaHofRwBlkRef(op: unknown, blocks: unknown, blkidx: unknown, entryName: unknown, capVars: unknown, aset: unknown): unknown {
  const bn = nth(1n, op);
  const bi = (blkidx.get(bn) ?? null);
  const tparams = xaAirBlkParams(al_vec_ref(blocks, bi));
  const kept = xaAirIpaDropAliasArgs(nth(2n, op), tparams, aset, null);
  const nargs = (al_equal(bn, entryName) ? xaAppendFast(capVars, kept) : kept);
  return [sym("blk-ref"), bn, nargs];
}

/** Rewrites `blk-ref` / `sw-arm` operands in a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges. */
export function xaAirIpaHofRwTermOps(ops: unknown, blocks: unknown, blkidx: unknown, entryName: unknown, capVars: unknown, aset: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirIpaHofRwTermOps(tail(ops), blocks, blkidx, entryName, capVars, aset, cons(xaAirIpaHofRwBlkRef(op, blocks, blkidx, entryName, capVars, aset), acc));
    } else if (al_eq(tag, sym("sw-arm"))) {
      const tgt = nth(2n, op);
      const nr = (
        (pairp(tgt) && al_eq(head(tgt), sym("blk-ref")))
          ? xaAirIpaHofRwBlkRef(tgt, blocks, blkidx, entryName, capVars, aset)
          : tgt
      );
      return xaAirIpaHofRwTermOps(tail(ops), blocks, blkidx, entryName, capVars, aset, cons([sym("sw-arm"), nth(1n, op), nr], acc));
    } else {
      return xaAirIpaHofRwTermOps(tail(ops), blocks, blkidx, entryName, capVars, aset, cons(op, acc));
    }
  }
}

/** Rewrites one block's instructions for a specialized HOF clone. */
export function xaAirIpaHofRwInsts(insts: unknown, i: bigint, n: bigint, b: bigint, sites: unknown, lamTgt: unknown, newName: unknown, capVars: unknown, idx: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const s = (sites.get(xaAirSroaKey(b, i)) ?? null);
    const args = xaAirInstArgs(ins);
    const nins = (al_eq(s, sym("clo")) ? xaAirMkInst(
      xaAirInstDsts(ins),
      "call",
      cons([sym("imm-sym"), lamTgt], xaAppendFast(capVars, tail(args))),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      null
    ) : (al_eq(s, sym("fc")) ? xaAirMkInst(
      xaAirInstDsts(ins),
      "call",
      cons([sym("imm-sym"), lamTgt], xaAppendFast(capVars, tail(tail(args)))),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      null
    ) : (al_eq(s, sym("self")) ? xaAirMkInst(
      xaAirInstDsts(ins),
      "call",
      cons([sym("imm-sym"), newName], xaAppendFast(capVars, xaAirSroaDropNth(tail(args), idx, null))),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirIpaDropBmask(xaAirInstAttrs(ins), null)
    ) : ins)));
    return xaAirIpaHofRwInsts(insts, al_wrap((i + 1n)), n, b, sites, lamTgt, newName, capVars, idx, cons(nins, acc));
  }
}

/** Rewrites all blocks of `hof` into its specialized clone body. */
export function xaAirIpaHofRwBlks(blocks: unknown, b: bigint, nb: bigint, blkidx: unknown, entryName: unknown, pre: unknown, capVars: unknown, idx: bigint, lamTgt: unknown, newName: unknown, aset: unknown, sites: unknown, tsites: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ninsts = xaAirIpaHofRwInsts(insts, 0n, al_len(insts), b, sites, lamTgt, newName, capVars, idx, null);
    const bparams0 = xaAirIpaDropAliasParams(xaAirBlkParams(blk), aset, null);
    const nbparams = ((b === 0n) ? xaAppendFast(pre, bparams0) : bparams0);
    const t0 = xaAirBlkTerm(blk);
    const ts = (tsites.get(b) ?? null);
    const nterm = (al_eq(ts, sym("tail-clo")) ? xaAirMkTerm(
      "tailcall",
      cons([sym("imm-sym"), lamTgt], xaAppendFast(capVars, tail(xaAirTermArgs(t0)))),
      xaAirTermSrc(t0),
      null
    ) : (al_eq(ts, sym("tail-self")) ? xaAirMkTerm(
      "tailcall",
      cons(
        [sym("imm-sym"), newName],
        xaAppendFast(capVars, xaAirSroaDropNth(tail(xaAirTermArgs(t0)), idx, null))
      ),
      xaAirTermSrc(t0),
      null
    ) : ((t0 === null) ? t0 : xaAirMkTerm(
      xaAirTermOp(t0),
      xaAirIpaHofRwTermOps(xaAirTermArgs(t0), blocks, blkidx, entryName, capVars, aset, null),
      xaAirTermSrc(t0),
      xaAirTermAttrs(t0)
    ))));
    return xaAirIpaHofRwBlks(blocks, al_wrap((b + 1n)), nb, blkidx, entryName, pre, capVars, idx, lamTgt, newName, aset, sites, tsites, cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nbparams, ninsts, nterm, xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

/** Clones `hof` specialized for parameter `idx` -> direct calls to `lam-tgt` with `ncaps` leading capture params. */
export function xaAirIpaHofClone(hof: unknown, idx: bigint, newName: unknown, lamTgt: unknown, ncaps: bigint, an: unknown, callerAttrs: unknown): unknown {
  const blocks = xaAirFnBlocks(hof);
  const nb = al_len(blocks);
  const blkidx = xaAirFnBlkidx(hof);
  const entryName = xaAirBlkName(al_vec_ref(blocks, 0n));
  const pre = xaAirSroaCapParams(ncaps, 0n, xaAirSroaDefnames(blocks, 0n, nb, new Map()), new Map(), null);
  const capVars = xaAirSroaParamVars(pre, null);
  const nblks = xaAirIpaHofRwBlks(blocks, 0n, nb, blkidx, entryName, pre, capVars, idx, lamTgt, newName, nth(0n, an), nth(1n, an), nth(2n, an), null);
  const nparams = xaAppendFast(pre, xaAirSroaDropNth(xaAirFnParams(hof), idx, null));
  const nattrs = xaAirIpaCloneAttrs(xaAirFnAttrs(hof), callerAttrs, xaAirIpaOriginName(hof));
  return xaAirOptRebuildFn(
    xaAirMkFn(
      newName,
      nparams,
      xaAirFnRets(hof),
      xaAirFnEffects(hof),
      xaAirFnCaps(hof),
      nblks,
      new Map(),
      null,
      new Map(),
      nattrs
    ),
    nblks
  );
}

/**
 * Finds the first argument index `idx` of `cargs` backed by a known local closure whose HOF parameter is specializable.
 * Returns `(idx lam-name lam-fn caps nc an)` or nil.
 */
export function xaAirIpaPickHofArg(cargs: unknown, idx: bigint, caller: unknown, hof: unknown, fm: unknown): unknown {
  if ((cargs === null)) {
    return null;
  } else {
    const orig = xaAirIpaCloOrigin(head(cargs), caller, fm);
    if ((orig === null)) {
      return xaAirIpaPickHofArg(tail(cargs), al_wrap((idx + 1n)), caller, hof, fm);
    } else {
      const lfn = nth(1n, orig);
      const hcaps = (() => {
        const c = xaAirFnCaps(hof);
        if (numberp(c)) {
          return c;
        } else {
          return 0n;
        }
      })();
      const lcaps = (() => {
        const c = xaAirFnCaps(lfn);
        if (numberp(c)) {
          return c;
        } else {
          return 0n;
        }
      })();
      const an = (
        al_truthy(xaAirCapAllowedP(lcaps, hcaps))
          ? xaAirIpaHofAnalyze(hof, idx, xaListLen(xaAirFnParams(lfn)))
          : null
      );
      if ((!(an === null))) {
        return [idx, nth(0n, orig), lfn, nth(2n, orig), nth(3n, orig), an];
      } else {
        return xaAirIpaPickHofArg(tail(cargs), al_wrap((idx + 1n)), caller, hof, fm);
      }
    }
  }
}

/**
 * Obtains or builds the unpacked lambda target for `(lam-name lfn nc)` in HOF pass state `st`.
 * State `st` is `(fm lam-cache hof-cache per-cnt tot-cnt next-id new-fns)`. Returns `(tgt-name . st2)` or nil.
 */
export function xaAirIpaGetLamTgt(lname: unknown, lfn: unknown, nc: bigint, callerAttrs: unknown, st: unknown): unknown {
  if ((nc === 0n)) {
    return cons(lname, st);
  } else {
    const lcache = nth(1n, st);
    const lkey = (lname + (":" + al_str(nc)));
    const hit = (lcache.get(lkey) ?? null);
    if ((!(hit === null))) {
      return cons(hit, st);
    } else {
      const fr = xaAirIpaFreshName("lam", nth(5n, st), nth(0n, st));
      const enm = head(fr);
      const nid = tail(fr);
      const ef0 = xaAirSroaEnvFn(lfn, nc, enm);
      if ((ef0 === null)) {
        return null;
      } else {
        const ef = xaAirMkFn(
          xaAirFnName(ef0),
          xaAirFnParams(ef0),
          xaAirFnRets(ef0),
          xaAirFnEffects(ef0),
          xaAirFnCaps(ef0),
          xaAirFnBlocks(ef0),
          xaAirFnValtbl(ef0),
          xaAirFnValord(ef0),
          xaAirFnBlkidx(ef0),
          xaAirIpaCloneAttrs(xaAirFnAttrs(ef0), callerAttrs, xaAirIpaOriginName(lfn))
        );
        const st2 = [
          mapPut(nth(0n, st), enm, ef),
          mapPut(lcache, lkey, enm),
          nth(2n, st),
          nth(3n, st),
          nth(4n, st),
          nid,
          cons(ef, nth(6n, st))
        ];
        return cons(enm, st2);
      }
    }
  }
}

/**
 * Obtains or builds the specialized HOF clone for `(hof idx lname lfn nc an)` within clone budgets (<=4/callee, <=24/mod).
 * Returns `(spec-name . st2)` or nil. The cache key `<idx>:<nc>:<len hname>:<hname><lname>` is injective (decimal
 * integers, length-prefixed `hname`), so no function-name text can make two specializations share one clone.
 */
export function xaAirIpaGetHofSpec(hof: unknown, idx: bigint, lname: unknown, lfn: unknown, nc: bigint, an: unknown, callerAttrs: unknown, st: unknown): unknown {
  const hname = xaAirFnName(hof);
  const hcache = nth(2n, st);
  const hkey = (al_str(idx) + (":" + (al_str(nc) + (":" + (al_str(al_len(hname)) + (":" + (hname + lname)))))));
  const hit = (hcache.get(hkey) ?? null);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else {
    const pc = xaAirIpaGetCnt(nth(3n, st), hname);
    const tc = nth(4n, st);
    if (((pc >= 4n) || (tc >= 24n))) {
      return null;
    } else {
      const lr = xaAirIpaGetLamTgt(lname, lfn, nc, callerAttrs, st);
      if ((lr === null)) {
        return null;
      } else {
        const ltgt = head(lr);
        const st1 = tail(lr);
        const fr = xaAirIpaFreshName("hof", nth(5n, st1), nth(0n, st1));
        const snm = head(fr);
        const nid = tail(fr);
        const sfn = xaAirIpaHofClone(hof, idx, snm, ltgt, nc, an, callerAttrs);
        const st2 = [
          mapPut(nth(0n, st1), snm, sfn),
          nth(1n, st1),
          mapPut(nth(2n, st1), hkey, snm),
          mapPut(nth(3n, st1), hname, al_wrap((pc + 1n))),
          al_wrap((tc + 1n)),
          nid,
          cons(sfn, nth(6n, st1))
        ];
        return cons(snm, st2);
      }
    }
  }
}

/** Attempts to specialize one `call` instruction in `caller`; returns `(new-inst st2 changed)`. */
export function xaAirIpaHofRwCall(ins: unknown, caller: unknown, callerCaps: unknown, st: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const vt = xaAirFnValtbl(caller);
  if ((!(al_equal(op, "call") &&
    pairp(args) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    al_truthy(xaAirIpaCallOkP(ins, vt))))) {
    return [ins, st, null];
  } else {
    const hname = al_str(xaAirVOpArg1(head(args)));
    const hof = (al_equal(hname, xaAirFnName(caller)) ? null : ((nth(0n, st)).get(hname) ?? null));
    if (((hof === null) ||
      (!(al_truthy(xaAirIpaCalleeOkP(hof, 180n)))) ||
      (!(al_truthy(xaAirCapAllowedP(
        (() => {
          const c = xaAirFnCaps(hof);
          if (numberp(c)) {
            return c;
          } else {
            return 0n;
          }
        })(),
        callerCaps
      )))) ||
      (!(al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(hof), vt)))) ||
      (!(al_truthy(xaAirOptHInlineDstsMatchP(xaAirInstDsts(ins), xaAirFnRets(hof))))))) {
      return [ins, st, null];
    } else {
      const pick = xaAirIpaPickHofArg(tail(args), 0n, caller, hof, nth(0n, st));
      if ((pick === null)) {
        return [ins, st, null];
      } else {
        const sr = xaAirIpaGetHofSpec(hof, nth(0n, pick), nth(1n, pick), nth(2n, pick), nth(4n, pick), nth(5n, pick), xaAirFnAttrs(caller), st);
        if ((sr === null)) {
          return [ins, st, null];
        } else {
          const snm = head(sr);
          const nargs = cons(
            [sym("imm-sym"), snm],
            xaAppendFast(nth(3n, pick), xaAirSroaDropNth(tail(args), nth(0n, pick), null))
          );
          const nins = xaAirMkInst(
            xaAirInstDsts(ins),
            "call",
            nargs,
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            xaAirIpaDropBmask(xaAirInstAttrs(ins), null)
          );
          return [nins, tail(sr), true];
        }
      }
    }
  }
}

/** Attempts to specialize one `tailcall` terminator in `caller`; returns `(new-term st2 changed)`. */
export function xaAirIpaHofRwTail(term: unknown, caller: unknown, callerCaps: unknown, st: unknown): unknown {
  if (((term === null) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "tailcall"))) ||
    (!(xaAirTermAttrs(term) === null)))) {
    return [term, st, null];
  } else {
    const args = xaAirTermArgs(term);
    const vt = xaAirFnValtbl(caller);
    if ((!(pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))))) {
      return [term, st, null];
    } else {
      const hname = al_str(xaAirVOpArg1(head(args)));
      const hof = (al_equal(hname, xaAirFnName(caller)) ? null : ((nth(0n, st)).get(hname) ?? null));
      if (((hof === null) ||
        (!(al_truthy(xaAirIpaCalleeOkP(hof, 180n)))) ||
        (!(al_truthy(xaAirCapAllowedP(
          (() => {
            const c = xaAirFnCaps(hof);
            if (numberp(c)) {
              return c;
            } else {
              return 0n;
            }
          })(),
          callerCaps
        )))) ||
        (!(al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(hof), vt)))) ||
        (!(al_equal(xaAirFnRets(hof), xaAirFnRets(caller)))))) {
        return [term, st, null];
      } else {
        const pick = xaAirIpaPickHofArg(tail(args), 0n, caller, hof, nth(0n, st));
        if ((pick === null)) {
          return [term, st, null];
        } else {
          const sr = xaAirIpaGetHofSpec(hof, nth(0n, pick), nth(1n, pick), nth(2n, pick), nth(4n, pick), nth(5n, pick), xaAirFnAttrs(caller), st);
          if ((sr === null)) {
            return [term, st, null];
          } else {
            const snm = head(sr);
            const nargs = cons(
              [sym("imm-sym"), snm],
              xaAppendFast(nth(3n, pick), xaAirSroaDropNth(tail(args), nth(0n, pick), null))
            );
            const nterm = xaAirMkTerm("tailcall", nargs, xaAirTermSrc(term), null);
            return [nterm, tail(sr), true];
          }
        }
      }
    }
  }
}

/** Rewrites instructions of one caller block for HOF specialization. */
export function xaAirIpaHofCallerInsts(insts: unknown, i: bigint, n: bigint, caller: unknown, callerCaps: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), st, chg];
  } else {
    const r = xaAirIpaHofRwCall(al_vec_ref(insts, i), caller, callerCaps, st);
    return xaAirIpaHofCallerInsts(insts, al_wrap((i + 1n)), n, caller, callerCaps, nth(1n, r), cons(nth(0n, r), acc), (al_truthy(chg) ? chg : nth(2n, r)));
  }
}

/** Rewrites all blocks of `caller` for HOF specialization. */
export function xaAirIpaHofCallerBlks(blocks: unknown, b: bigint, nb: bigint, caller: unknown, callerCaps: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), st, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ir = xaAirIpaHofCallerInsts(insts, 0n, al_len(insts), caller, callerCaps, st, null, null);
    const tr = xaAirIpaHofRwTail(xaAirBlkTerm(blk), caller, callerCaps, nth(1n, ir));
    const bchg = al_or(nth(2n, ir), () => nth(2n, tr));
    const nblk = (
      al_truthy(bchg)
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, ir),
          nth(0n, tr),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirIpaHofCallerBlks(blocks, al_wrap((b + 1n)), nb, caller, callerCaps, nth(1n, tr), cons(nblk, acc), (al_truthy(chg) ? chg : bchg));
  }
}

/** Drops unused `h.clo.new` instructions in one block after HOF specialization. */
export function xaAirIpaDropDeadCloInsts(insts: unknown, i: bigint, n: bigint, uses: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), chg);
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    const dead = (
      al_bool((!(d0 === null))) &&
      (al_equal(al_str(xaAirInstOp(ins)), "h.clo.new") && al_bool((!uses.has(d0))))
    );
    return xaAirIpaDropDeadCloInsts(insts, al_wrap((i + 1n)), n, uses, (al_truthy(dead) ? acc : cons(ins, acc)), (al_truthy(chg) ? chg : dead));
  }
}

/** Drops unused `h.clo.new` instructions across all blocks of a rewritten caller. */
export function xaAirIpaDropDeadCloBlks(blocks: unknown, b: bigint, nb: bigint, uses: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    if (al_truthy(chg)) {
      return xaAirListToVec(reverse(acc));
    } else {
      return blocks;
    }
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const r = xaAirIpaDropDeadCloInsts(insts, 0n, al_len(insts), uses, null, null);
    const nblk = (
      al_truthy(tail(r))
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirIpaDropDeadCloBlks(blocks, al_wrap((b + 1n)), nb, uses, cons(nblk, acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/** True when `fn` is a synthetic one-shot top-level init function (`__air_top_init` or `__air_top_init_<N>`). */
export function xaAirIpaTopInitP(fn: unknown): unknown {
  const nm = xaAirFnName(fn);
  const n = al_len(nm);
  return (
    al_equal(nm, "__air_top_init")
      ? true
      : ((n > 15n) ? stringEqAt(nm, 0n, "__air_top_init_") : null)
  );
}

/**
 * True when a block of `blocks` from `b` makes a closure (`h.clo.new`): every HOF specialization needs a known local
 * closure argument (xa-air-ipa-clo-origin), so a caller without one is skipped before any call site is screened.
 */
export function xaAirIpaBlksCloNewP(blocks: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirIpaInstsCloNewP(insts, 0n, al_len(insts));
  })())) {
    return true;
  } else {
    return xaAirIpaBlksCloNewP(blocks, al_wrap((b + 1n)), nb);
  }
}

/** True when an instruction of `insts` from `i` is an `h.clo.new`. */
export function xaAirIpaInstsCloNewP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), "h.clo.new")) {
    return true;
  } else {
    return xaAirIpaInstsCloNewP(insts, al_wrap((i + 1n)), n);
  }
}

/** Specializes HOF call sites inside one `-O2` (`loop-opt`) caller function, skipping one-shot `__air_top_init`. */
export function xaAirIpaHofCaller(fn: unknown, st: unknown): unknown {
  if (((!al_truthy(xaAirIpaLoopOptP(fn))) ||
    al_truthy(xaAirIpaTopInitP(fn)) ||
    (!(al_truthy(xaAirIpaBlksCloNewP(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)))))))) {
    return cons(fn, st);
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const ccaps = (() => {
      const c = xaAirFnCaps(fn);
      if (numberp(c)) {
        return c;
      } else {
        return 0n;
      }
    })();
    const r = xaAirIpaHofCallerBlks(blocks, 0n, nb, fn, ccaps, st, null, null);
    if ((!(al_truthy(nth(2n, r))))) {
      return cons(fn, nth(1n, r));
    } else {
      const b1 = nth(0n, r);
      const uses = xaAirOptCountUsesBlks(b1, 0n, nb, new Map());
      const b2 = xaAirIpaDropDeadCloBlks(b1, 0n, nb, uses, null, null);
      return cons(xaAirOptRebuildFn(fn, b2), nth(1n, r));
    }
  }
}

/** Iterates Pass A across all module functions, returning `(funcs . final-st)`. */
export function xaAirIpaSpecHofLoop(fs: unknown, orig: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((fs === null)) {
    if ((!al_truthy(chg))) {
      return cons(orig, st);
    } else {
      return cons(xaAppendFast(reverse(acc), reverse(nth(6n, st))), st);
    }
  } else {
    const fn = head(fs);
    const r = xaAirIpaHofCaller(fn, st);
    const nfn = head(r);
    return xaAirIpaSpecHofLoop(tail(fs), orig, tail(r), cons(nfn, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nfn, fn))))));
  }
}

/** Pass A entry point: specializes HOF call sites in `-O2` (`loop-opt`) callers (up to 2 rounds, <= 24 HOF clones total). */
export function xaAirIpaSpecHof(funcs: unknown, dataKinds: unknown): unknown {
  const fm = xaAirSroaFnMap(funcs, new Map());
  const st = [fm, new Map(), new Map(), new Map(), 0n, 0n, null];
  const p1 = xaAirIpaSpecHofLoop(funcs, funcs, st, null, null);
  const r1 = head(p1);
  const st1 = tail(p1);
  if (al_eq(r1, funcs)) {
    return funcs;
  } else {
    const fm2 = xaAirSroaFnMap(r1, new Map());
    const st2 = [fm2, nth(1n, st1), nth(2n, st1), nth(3n, st1), nth(4n, st1), nth(5n, st1), null];
    return head(xaAirIpaSpecHofLoop(r1, r1, st2, null, null));
  }
}

/** Finds the instruction index defining SSA variable `nm` in `insts`, or -1. */
export function xaAirIpaFindDefIdx(insts: unknown, i: bigint, n: bigint, nm: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else if (al_equal(xaAirSroaDst1(al_vec_ref(insts, i)), nm)) {
    return i;
  } else {
    return xaAirIpaFindDefIdx(insts, al_wrap((i + 1n)), n, nm);
  }
}

/** Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil. */
export function xaAirIpaConstSymOf(opnd: unknown, fn: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const ve = (xaAirFnValtbl(fn).get(xaAirVOpArg1(opnd)) ?? null);
    if (((ve === null) || (!(al_equal(nth(5n, ve), "h.const"))))) {
      return null;
    } else {
      const ins = al_vec_ref(xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(fn), nth(3n, ve))), nth(4n, ve));
      const args = xaAirInstArgs(ins);
      if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
        return al_str(xaAirVOpArg1(head(args)));
      } else {
        return null;
      }
    }
  }
}

/**
 * Scans instructions between `alloc-idx+1` and `tag-idx-1` for stores into raw-i64-struct `pnm`.
 * Returns `(sym-name slots-map del-map store-cnt)` or nil on mismatch.
 */
export function xaAirIpaScanRawStores(insts: unknown, i: bigint, end: bigint, pnm: unknown, nf: bigint, fn: unknown, symNm: unknown, slots: unknown, dels: unknown, scnt: bigint): unknown {
  if ((i >= end)) {
    if (((!(symNm === null)) && (al_len(slots) === nf) && (scnt === al_wrap((nf + 1n))))) {
      return [symNm, slots, dels, scnt];
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const pUsed = xaAirIpaOpsRefP(args, mapPut(new Map(), pnm, true));
    if ((!al_truthy(pUsed))) {
      return xaAirIpaScanRawStores(insts, al_wrap((i + 1n)), end, pnm, nf, fn, symNm, slots, dels, scnt);
    } else if ((!(al_equal(op, "l.store") &&
      (xaListLen(args) === 4n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(1n, args)), pnm)))) {
      return null;
    } else {
      const sty = xaAirSroaImmType(nth(0n, args));
      const off = xaAirSroaImmInt(nth(2n, args));
      const valOp = nth(3n, args);
      if ((al_equal(sty, "val") && (!(off === null)) && (off === 8n) && (symNm === null))) {
        const sn = xaAirIpaConstSymOf(valOp, fn);
        if ((sn === null)) {
          return null;
        } else {
          return xaAirIpaScanRawStores(insts, al_wrap((i + 1n)), end, pnm, nf, fn, sn, slots, mapPut(dels, i, true), al_wrap((scnt + 1n)));
        }
      } else if ((al_equal(sty, "i64") &&
        (!(off === null)) &&
        (off >= 16n) &&
        (al_mod(al_wrap((off - 16n)), 8n) === 0n))) {
        const slot = al_wrap(al_div(al_wrap((off - 16n)), 8n));
        if (((slot < 0n) || (slot >= nf) || slots.has(slot))) {
          return null;
        } else {
          return xaAirIpaScanRawStores(insts, al_wrap((i + 1n)), end, pnm, nf, fn, symNm, mapPut(slots, slot, valOp), mapPut(dels, i, true), al_wrap((scnt + 1n)));
        }
      } else {
        return null;
      }
    }
  }
}

/** Collects ordered slot operands `0..nf-1` from `slots-map`. */
export function xaAirIpaSlotsList(slots: unknown, k: bigint, nf: bigint, acc: unknown): unknown {
  if ((k >= nf)) {
    return reverse(acc);
  } else {
    return xaAirIpaSlotsList(slots, al_wrap((k + 1n)), nf, cons((slots.get(k) ?? null), acc));
  }
}

/** Recognizes a fresh `raw-i64-struct` allocation ending at `tag-idx` in `insts`, returning `(shape ftys fops dels)` or nil. */
export function xaAirIpaMatchRawRet(insts: unknown, tagIdx: bigint, tagIns: unknown, fn: unknown, useCnt: unknown): unknown {
  const targs = xaAirInstArgs(tagIns);
  if ((!((xaListLen(targs) === 2n) &&
    al_eq(xaAirVOpTag(head(targs)), sym("var")) &&
    al_equal(xaAirSroaImmInt(nth(1n, targs)), 5n)))) {
    return null;
  } else {
    const pnm = xaAirVOpArg1(head(targs));
    const aidx = xaAirIpaFindDefIdx(insts, 0n, tagIdx, pnm);
    if ((aidx < 0n)) {
      return null;
    } else {
      const ains = al_vec_ref(insts, aidx);
      const aop = al_str(xaAirInstOp(ains));
      const aargs = xaAirInstArgs(ains);
      const sz = (
        (al_equal(aop, "l.alloc") && (xaListLen(aargs) === 2n))
          ? xaAirSroaImmInt(nth(0n, aargs))
          : null
      );
      const hdr = ((!(sz === null)) ? xaAirSroaImmInt(nth(1n, aargs)) : null);
      const nf = (
        ((!(sz === null)) && (sz >= 24n) && (al_mod(al_wrap((sz - 16n)), 8n) === 0n))
          ? al_wrap(al_div(al_wrap((sz - 16n)), 8n))
          : -1n
      );
      if (((nf < 1n) ||
        (nf > 4n) ||
        (hdr === null) ||
        (!((hdr & 255n) === 152n)) ||
        (!(xaAirIpaGetCnt(useCnt, pnm) === al_wrap((nf + 2n)))))) {
        return null;
      } else {
        const sr = xaAirIpaScanRawStores(insts, al_wrap((aidx + 1n)), tagIdx, pnm, nf, fn, null, new Map(), mapPut(mapPut(new Map(), aidx, true), tagIdx, true), 0n);
        if ((sr === null)) {
          return null;
        } else {
          return [
            [sym("raw-i64"), sz, hdr, nth(0n, sr), nf],
            xaAirIpaRepeat(nf, "i64", null),
            xaAirIpaSlotsList(nth(1n, sr), 0n, nf, null),
            nth(2n, sr)
          ];
        }
      }
    }
  }
}

/** Recognizes a single `ret` block's fresh aggregate return `(shape ftys fops dels)` or nil. */
export function xaAirIpaMatchRetBlk(blk: unknown, fn: unknown, useCnt: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const targs = xaAirTermArgs(term);
  if ((!(pairp(targs) && (tail(targs) === null) && al_eq(xaAirVOpTag(head(targs)), sym("var"))))) {
    return null;
  } else {
    const rv = xaAirVOpArg1(head(targs));
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const didx = ((xaAirIpaGetCnt(useCnt, rv) === 1n) ? xaAirIpaFindDefIdx(insts, 0n, ni, rv) : -1n);
    if ((didx < 0n)) {
      return null;
    } else {
      const ins = al_vec_ref(insts, didx);
      const op = al_str(xaAirInstOp(ins));
      const args = xaAirInstArgs(ins);
      const na = xaListLen(args);
      if ((al_equal(op, "h.cons") && (na === 2n))) {
        return [[sym("cons")], ["val", "val"], args, mapPut(new Map(), didx, true)];
      } else if ((al_equal(op, "h.vec.new") && (na >= 1n) && (na <= 5n))) {
        const sym0 = ((na >= 2n) ? xaAirIpaConstSymOf(head(args), fn) : null);
        if ((!(sym0 === null))) {
          return [
            [sym("vec"), na, sym0],
            xaAirIpaRepeat(al_wrap((na - 1n)), "val", null),
            tail(args),
            mapPut(new Map(), didx, true)
          ];
        } else if ((na <= 4n)) {
          return [[sym("vec"), na, null], xaAirIpaRepeat(na, "val", null), args, mapPut(new Map(), didx, true)];
        } else {
          return null;
        }
      } else if (al_equal(op, "l.tag")) {
        return xaAirIpaMatchRawRet(insts, didx, ins, fn, useCnt);
      } else {
        return null;
      }
    }
  }
}

/** Walks all blocks of `fn` verifying every `ret` returns the same fresh aggregate shape; returns `(shape ftys rmap)` or nil. */
export function xaAirIpaRetScanBlks(blocks: unknown, b: bigint, nb: bigint, fn: unknown, useCnt: unknown, shape: unknown, ftys: unknown, rmap: unknown): unknown {
  if ((b >= nb)) {
    if (((shape === null) || (al_len(rmap) === 0n))) {
      return null;
    } else {
      return [shape, ftys, rmap];
    }
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const op = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    if ((al_equal(op, "jump") || al_equal(op, "br") || al_equal(op, "switch") || al_equal(op, "trap"))) {
      return xaAirIpaRetScanBlks(blocks, al_wrap((b + 1n)), nb, fn, useCnt, shape, ftys, rmap);
    } else if (al_equal(op, "ret")) {
      const m = xaAirIpaMatchRetBlk(blk, fn, useCnt);
      if (((m === null) || ((!(shape === null)) && (!(al_equal(shape, nth(0n, m))))))) {
        return null;
      } else {
        return xaAirIpaRetScanBlks(blocks, al_wrap((b + 1n)), nb, fn, useCnt, nth(0n, m), nth(1n, m), mapPut(rmap, b, cons(nth(2n, m), nth(3n, m))));
      }
    } else {
      return null;
    }
  }
}

/**
 * True when every terminator of `blocks` from `b` is a `jump` / `br` / `switch` / `trap`, or a `ret` of one variable
 * its own block defines by `h.cons`, `h.vec.new` or `l.tag`: the use-count-free shape test xa-air-ipa-ret-scan-blks
 * needs to pass, so the whole-function use count is only taken for a function that can still match.
 */
export function xaAirIpaRetShapeP(blocks: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return true;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const op = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    if ((al_equal(op, "jump") || al_equal(op, "br") || al_equal(op, "switch") || al_equal(op, "trap"))) {
      return xaAirIpaRetShapeP(blocks, al_wrap((b + 1n)), nb);
    } else if ((!(al_equal(op, "ret")))) {
      return null;
    } else {
      const targs = xaAirTermArgs(term);
      const insts = xaAirBlkInsts(blk);
      const di = (
        (pairp(targs) && (tail(targs) === null) && al_eq(xaAirVOpTag(head(targs)), sym("var")))
          ? xaAirIpaFindDefIdx(insts, 0n, al_len(insts), xaAirVOpArg1(head(targs)))
          : -1n
      );
      const dop = ((di < 0n) ? "" : al_str(xaAirInstOp(al_vec_ref(insts, di))));
      if ((al_equal(dop, "h.cons") || al_equal(dop, "h.vec.new") || al_equal(dop, "l.tag"))) {
        return xaAirIpaRetShapeP(blocks, al_wrap((b + 1n)), nb);
      } else {
        return null;
      }
    }
  }
}

/** Analyzes `fn` as a single-shape fresh-aggregate returner; returns `(shape ftys rmap)` or nil. */
export function xaAirIpaRetAnalyze(fn: unknown): unknown {
  if (((!(al_equal(xaAirFnRets(fn), ["val"]))) ||
    (!(al_truthy(xaAirIpaRetShapeP(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)))))) ||
    (!(al_truthy(xaAirIpaCalleeOkP(fn, 600n)))))) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const useCnt = xaAirOptCountUsesBlks(blocks, 0n, nb, new Map());
    return xaAirIpaRetScanBlks(blocks, 0n, nb, fn, useCnt, null, null, new Map());
  }
}

/** Drops instruction indices in `dels` from `insts`. */
export function xaAirIpaDropInstIdxs(insts: unknown, i: bigint, n: bigint, dels: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirIpaDropInstIdxs(insts, al_wrap((i + 1n)), n, dels, (dels.has(i) ? acc : cons(al_vec_ref(insts, i), acc)));
  }
}

/** Rewrites blocks of `fn` into its unboxed multi-return clone body. */
export function xaAirIpaRetCloneBlks(blocks: unknown, b: bigint, nb: bigint, rmap: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const ri = (rmap.get(b) ?? null);
    if ((ri === null)) {
      return xaAirIpaRetCloneBlks(blocks, al_wrap((b + 1n)), nb, rmap, cons(blk, acc));
    } else {
      const insts = xaAirBlkInsts(blk);
      const ninsts = xaAirIpaDropInstIdxs(insts, 0n, al_len(insts), tail(ri), null);
      const t0 = xaAirBlkTerm(blk);
      const nterm = xaAirMkTerm("ret", head(ri), xaAirTermSrc(t0), null);
      return xaAirIpaRetCloneBlks(blocks, al_wrap((b + 1n)), nb, rmap, cons(
        xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          ninsts,
          nterm,
          xaAirBlkAttrs(blk)
        ),
        acc
      ));
    }
  }
}

/** Clones `fn` into an unboxed multi-return function `new-name` returning `ftys`. */
export function xaAirIpaRetClone(fn: unknown, newName: unknown, ftys: unknown, rmap: unknown, callerAttrs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nblks = xaAirIpaRetCloneBlks(blocks, 0n, al_len(blocks), rmap, null);
  const nattrs = xaAirIpaCloneAttrs(xaAirFnAttrs(fn), callerAttrs, xaAirIpaOriginName(fn));
  return xaAirOptRebuildFn(
    xaAirMkFn(
      newName,
      xaAirFnParams(fn),
      ftys,
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      nblks,
      new Map(),
      null,
      new Map(),
      nattrs
    ),
    nblks
  );
}

/** True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`). */
export function xaAirIpaVarEscapesInstsP(insts: unknown, i: bigint, n: bigint, vset: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if (((al_equal(op, "call") ||
        al_equal(op, "call.u") ||
        al_equal(op, "call.rt") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        al_equal(op, "h.eq")) &&
      al_truthy(xaAirIpaOpsRefP(xaAirInstArgs(ins), vset)))) {
      return true;
    } else {
      return xaAirIpaVarEscapesInstsP(insts, al_wrap((i + 1n)), n, vset);
    }
  }
}

/** True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`). */
export function xaAirIpaVarEscapesP(blocks: unknown, b: bigint, nb: bigint, vset: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const coldP = xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold");
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    if (((!al_truthy(coldP)) &&
      (al_truthy(xaAirIpaVarEscapesInstsP(insts, 0n, al_len(insts), vset)) ||
        ((al_equal(top, "ret") ||
            al_equal(top, "tailcall") ||
            al_equal(top, "tailcall.u") ||
            al_equal(top, "tailcall.clo")) &&
          al_truthy(xaAirIpaOpsRefP(xaAirTermArgs(term), vset)))))) {
      return true;
    } else {
      return xaAirIpaVarEscapesP(blocks, al_wrap((b + 1n)), nb, vset);
    }
  }
}

/** Allocates fresh SSA destination specs `(name ty)` for each field type in `ftys`. */
export function xaAirIpaFreshDsts(ftys: unknown, used: unknown, cnt: bigint, dsts: unknown, vars: unknown): unknown {
  if ((ftys === null)) {
    return [reverse(dsts), reverse(vars), used, cnt];
  } else {
    const fr = xaAirOptFreshVar("ipa_f", cnt, used);
    const nm = head(fr);
    const ncnt = tail(fr);
    return xaAirIpaFreshDsts(tail(ftys), mapPut(used, nm, true), ncnt, cons([nm, head(ftys)], dsts), cons([sym("var"), nm], vars));
  }
}

/** Emits raw-i64-struct field stores `off = 16 + 8*k` onto reversed `acc`. */
export function xaAirIpaEmitRawStores(fvars: unknown, pvar: unknown, k: bigint, src: unknown, acc: unknown): unknown {
  if ((fvars === null)) {
    return acc;
  } else {
    return xaAirIpaEmitRawStores(tail(fvars), pvar, al_wrap((k + 1n)), src, cons(
      xaAirMkInst(
        null,
        "l.store",
        [[sym("imm-type"), "i64"], pvar, [sym("imm-i"), al_wrap((16n + al_wrap((k * 8n))))], head(fvars)],
        null,
        src,
        null
      ),
      acc
    ));
  }
}

/** Emits local reconstruction of `r-dst` from unboxed field vars `fvars` according to `shape`, onto reversed `acc`. */
export function xaAirIpaEmitRecon(shape: unknown, rDst: unknown, fvars: unknown, src: unknown, used: unknown, cnt: bigint, acc: unknown): unknown {
  const kind = head(shape);
  if (al_eq(kind, sym("cons"))) {
    return [cons(xaAirMkInst([rDst], "h.cons", fvars, null, src, null), acc), used, cnt];
  } else if (al_eq(kind, sym("vec"))) {
    const sym0 = nth(2n, shape);
    if ((sym0 === null)) {
      return [cons(xaAirMkInst([rDst], "h.vec.new", fvars, null, src, null), acc), used, cnt];
    } else {
      const fr = xaAirOptFreshVar("ipa_s", cnt, used);
      const snm = head(fr);
      const ncnt = tail(fr);
      const u1 = mapPut(used, snm, true);
      const cins = xaAirMkInst([[snm, "val"]], "h.const", [[sym("imm-sym"), sym0]], null, src, null);
      const vins = xaAirMkInst([rDst], "h.vec.new", cons([sym("var"), snm], fvars), null, src, null);
      return [cons(vins, cons(cins, acc)), u1, ncnt];
    }
  } else if (al_eq(kind, sym("raw-i64"))) {
    const sz = nth(1n, shape);
    const hdr = nth(2n, shape);
    const sym0 = nth(3n, shape);
    const f1 = xaAirOptFreshVar("ipa_s", cnt, used);
    const snm = head(f1);
    const u1 = mapPut(used, snm, true);
    const f2 = xaAirOptFreshVar("ipa_p", tail(f1), u1);
    const pnm = head(f2);
    const u2 = mapPut(u1, pnm, true);
    const pvar = [sym("var"), pnm];
    const cins = xaAirMkInst([[snm, "val"]], "h.const", [[sym("imm-sym"), sym0]], null, src, null);
    const ains = xaAirMkInst([[pnm, "ptr"]], "l.alloc", [[sym("imm-i"), sz], [sym("imm-i"), hdr]], null, src, null);
    const s0 = xaAirMkInst(
      null,
      "l.store",
      [[sym("imm-type"), "val"], pvar, [sym("imm-i"), 8n], [sym("var"), snm]],
      null,
      src,
      null
    );
    const acc1 = xaAirIpaEmitRawStores(fvars, pvar, 0n, src, cons(s0, cons(ains, cons(cins, acc))));
    const tins = xaAirMkInst([rDst], "l.tag", [pvar, [sym("imm-i"), 5n]], null, src, null);
    return [cons(tins, acc1), u2, tail(f2)];
  } else {
    return [acc, used, cnt];
  }
}

/** Obtains or builds the unboxed multi-return clone of `helper` in state `st = (fm ret-info rcache tot next-id new-fns)`. */
export function xaAirIpaGetRetSpec(hname: unknown, hfn: unknown, info: unknown, callerAttrs: unknown, st: unknown): unknown {
  const rcache = nth(2n, st);
  const hit = (rcache.get(hname) ?? null);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else if ((nth(3n, st) >= 24n)) {
    return null;
  } else {
    const fr = xaAirIpaFreshName("ret", nth(4n, st), nth(0n, st));
    const snm = head(fr);
    const nid = tail(fr);
    const sfn = xaAirIpaRetClone(hfn, snm, nth(1n, info), nth(2n, info), callerAttrs);
    const st2 = [
      mapPut(nth(0n, st), snm, sfn),
      nth(1n, st),
      mapPut(rcache, hname, snm),
      al_wrap((nth(3n, st) + 1n)),
      nid,
      cons(sfn, nth(5n, st))
    ];
    return cons(snm, st2);
  }
}

/** Rewrites eligible fresh-aggregate return calls in one caller block. */
export function xaAirIpaRetCallerInsts(insts: unknown, i: bigint, n: bigint, caller: unknown, callerCaps: unknown, cblocks: unknown, cnb: unknown, st: unknown, used: unknown, cnt: bigint, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), st, used, cnt, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    const vt = xaAirFnValtbl(caller);
    const hname = (
      (al_equal(op, "call") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
        pairp(dsts) &&
        (tail(dsts) === null) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "val") &&
        al_truthy(xaAirIpaCallOkP(ins, vt)))
        ? al_str(xaAirVOpArg1(head(args)))
        : null
    );
    const info = (
      ((hname === null) || al_equal(hname, xaAirFnName(caller)))
        ? null
        : ((nth(1n, st)).get(hname) ?? null)
    );
    const hfn = ((info === null) ? null : ((nth(0n, st)).get(hname) ?? null));
    if (((hfn === null) ||
      (!(al_truthy(xaAirCapAllowedP(
        (() => {
          const c = xaAirFnCaps(hfn);
          if (numberp(c)) {
            return c;
          } else {
            return 0n;
          }
        })(),
        callerCaps
      )))) ||
      (!(al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(hfn), vt)))) ||
      al_truthy(xaAirIpaVarEscapesP(cblocks, 0n, cnb, mapPut(new Map(), xaAirVDstName(head(dsts)), true))))) {
      return xaAirIpaRetCallerInsts(insts, al_wrap((i + 1n)), n, caller, callerCaps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg);
    } else {
      const sr = xaAirIpaGetRetSpec(hname, hfn, info, xaAirFnAttrs(caller), st);
      if ((sr === null)) {
        return xaAirIpaRetCallerInsts(insts, al_wrap((i + 1n)), n, caller, callerCaps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg);
      } else {
        const snm = head(sr);
        const st2 = tail(sr);
        const ftys = nth(1n, info);
        const fd = xaAirIpaFreshDsts(ftys, used, cnt, null, null);
        const cattrs = ((xaListLen(ftys) >= 2n) ? [["mv-exact", true]] : null);
        const cins = xaAirMkInst(
          nth(0n, fd),
          "call",
          cons([sym("imm-sym"), snm], tail(args)),
          null,
          xaAirInstSrc(ins),
          cattrs
        );
        const rc = xaAirIpaEmitRecon(nth(0n, info), head(dsts), nth(1n, fd), xaAirInstSrc(ins), nth(2n, fd), nth(3n, fd), cons(cins, acc));
        return xaAirIpaRetCallerInsts(insts, al_wrap((i + 1n)), n, caller, callerCaps, cblocks, cnb, st2, nth(1n, rc), nth(2n, rc), nth(0n, rc), true);
      }
    }
  }
}

/** Rewrites all blocks of `caller` for return-value SROA. */
export function xaAirIpaRetCallerBlks(blocks: unknown, b: bigint, nb: bigint, caller: unknown, callerCaps: unknown, st: unknown, used: unknown, cnt: bigint, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), st, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ir = xaAirIpaRetCallerInsts(insts, 0n, al_len(insts), caller, callerCaps, blocks, nb, st, used, cnt, null, null);
    const nblk = (
      al_truthy(nth(4n, ir))
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, ir),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirIpaRetCallerBlks(blocks, al_wrap((b + 1n)), nb, caller, callerCaps, nth(1n, ir), nth(2n, ir), nth(3n, ir), cons(nblk, acc), (al_truthy(chg) ? chg : nth(4n, ir)));
  }
}

/** Applies return-value SROA call-site rewriting to one `-O2` (`loop-opt`) caller. */
export function xaAirIpaRetCaller(fn: unknown, st: unknown): unknown {
  if ((!al_truthy(xaAirIpaLoopOptP(fn)))) {
    return cons(fn, st);
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const ccaps = (() => {
      const c = xaAirFnCaps(fn);
      if (numberp(c)) {
        return c;
      } else {
        return 0n;
      }
    })();
    const used = (() => {
      const v = xaAirFnValtbl(fn);
      if (mapp(v)) {
        return v;
      } else {
        return new Map();
      }
    })();
    const r = xaAirIpaRetCallerBlks(blocks, 0n, nb, fn, ccaps, st, used, 0n, null, null);
    if (al_truthy(nth(2n, r))) {
      return cons(xaAirOptRebuildFn(fn, nth(0n, r)), nth(1n, r));
    } else {
      return cons(fn, nth(1n, r));
    }
  }
}

/** Builds the map of single-shape fresh-aggregate returners across `funcs`. */
export function xaAirIpaBuildRetInfo(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    const fn = head(fs);
    const an = xaAirIpaRetAnalyze(fn);
    return xaAirIpaBuildRetInfo(tail(fs), ((an === null) ? acc : mapPut(acc, xaAirFnName(fn), an)));
  }
}

/** Iterates Pass B across all module functions, appending cloned unboxed return helpers. */
export function xaAirIpaRetSroaLoop(fs: unknown, orig: unknown, st: unknown, acc: unknown, chg: unknown): unknown {
  if ((fs === null)) {
    if ((!al_truthy(chg))) {
      return orig;
    } else {
      return xaAppendFast(reverse(acc), reverse(nth(5n, st)));
    }
  } else {
    const fn = head(fs);
    const r = xaAirIpaRetCaller(fn, st);
    const nfn = head(r);
    return xaAirIpaRetSroaLoop(tail(fs), orig, tail(r), cons(nfn, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nfn, fn))))));
  }
}

/** Pass B entry point: specializes fresh-aggregate returners for `-O2` (`loop-opt`) callers. */
export function xaAirIpaRetSroa(funcs: unknown, dataKinds: unknown): unknown {
  const rinfo = xaAirIpaBuildRetInfo(funcs, new Map());
  if ((al_len(rinfo) === 0n)) {
    return funcs;
  } else {
    const fm = xaAirSroaFnMap(funcs, new Map());
    const st = [fm, rinfo, new Map(), 0n, 0n, null];
    return xaAirIpaRetSroaLoop(funcs, funcs, st, null, null);
  }
}

/**
 * The callee map of xa-air-opt-h-inline-build-cands over `new`, given the map `cands` it returned for the same-length,
 * same-order `old` list: a pass that keeps a function `eq` keeps its candidacy (callee-ok-p reads only the function and
 * `data-kinds`, and no pass changes a signature, so the return map is the same), so only rewritten functions are
 * screened again. Returns `cands` itself when no function changed.
 */
export function xaAirOptHInlineUpdateCands(old: unknown, new_: unknown, dataKinds: unknown, retsMap: unknown, cands: unknown): unknown {
  if (((old === null) || (new_ === null))) {
    return cands;
  } else if (al_eq(head(old), head(new_))) {
    return xaAirOptHInlineUpdateCands(tail(old), tail(new_), dataKinds, retsMap, cands);
  } else {
    const fn = head(new_);
    const nm = xaAirFnName(fn);
    const r = xaAirOptHInlineBuildCandsLoop([fn], dataKinds, retsMap, new Map());
    const nc = (r.has(nm) ? mapPut(cands, nm, (r.get(nm) ?? null)) : (cands.has(nm) ? mapDel(cands, nm) : cands));
    return xaAirOptHInlineUpdateCands(tail(old), tail(new_), dataKinds, retsMap, nc);
  }
}

/**
 * True when a block of `blocks` from `b` holds a direct `call` to a `cand-map` name other than `self`: the only sites
 * xa-air-opt-h-inline-insts can splice, so a caller without one skips the RPO walk and name seeding.
 */
export function xaAirOptHInlineHasSiteP(blocks: unknown, b: bigint, nb: bigint, candMap: unknown, self: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptHInlineInstsSiteP(insts, 0n, al_len(insts), candMap, self);
  })())) {
    return true;
  } else {
    return xaAirOptHInlineHasSiteP(blocks, al_wrap((b + 1n)), nb, candMap, self);
  }
}

/** True when an instruction of `insts` from `i` is a direct `call` to a `cand-map` name other than `self`. */
export function xaAirOptHInlineInstsSiteP(insts: unknown, i: bigint, n: bigint, candMap: unknown, self: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const args = xaAirInstArgs(ins);
    if ((al_equal(al_str(xaAirInstOp(ins)), "call") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
      al_truthy((() => {
        const cn = al_str(xaAirVOpArg1(head(args)));
        return (al_bool(candMap.has(cn)) && al_bool((!(al_equal(cn, self)))));
      })()))) {
      return true;
    } else {
      return xaAirOptHInlineInstsSiteP(insts, al_wrap((i + 1n)), n, candMap, self);
    }
  }
}

/** Runtime routines that read only the `f64` payload of their `val` arguments, never their identity. */
export function xaAirSroaBxRtP(rtn: unknown): unknown {
  return (
    al_equal(rtn, "rt_b_f64_add") ||
    (
      al_equal(rtn, "rt_b_f64_sub") ||
      (
        al_equal(rtn, "rt_b_f64_mul") ||
        (
          al_equal(rtn, "rt_b_f64_div") ||
          (
            al_equal(rtn, "rt_b_f64_lt") ||
            (
              al_equal(rtn, "rt_b_f64_gt") ||
              (
                al_equal(rtn, "rt_b_f64_eq") ||
                (
                  al_equal(rtn, "rt_b_f64_sqrt") ||
                  (
                    al_equal(rtn, "rt_b_f64_to_bits") ||
                    (al_equal(rtn, "rt_b_f64_to_int") || al_equal(rtn, "rt_b_f64_to_str"))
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
 * Identity class of an instruction's variable operands: 'value when each is read only for its numeric value or kind,
 * 'alias for `h.check` / `h.refine` (whose result is the operand itself), 'load for an `f64` payload read at tagged
 * offset 3, 'lane for a packed f64/f32 setter (its lane value stored raw), or nil when an operand may escape.
 */
export function xaAirSroaBxUseClass(opstr: unknown, args: unknown): unknown {
  if ((al_equal(opstr, "h.f64.unbox") ||
    al_equal(opstr, "h.is") ||
    al_equal(opstr, "h.null?") ||
    al_equal(opstr, "h.add") ||
    al_equal(opstr, "h.sub") ||
    al_equal(opstr, "h.mul") ||
    al_equal(opstr, "h.div") ||
    al_equal(opstr, "h.lt") ||
    al_equal(opstr, "h.le") ||
    al_equal(opstr, "h.gt") ||
    al_equal(opstr, "h.ge"))) {
    return sym("value");
  } else if ((al_equal(opstr, "call.rt") &&
    pairp(args) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    al_truthy(xaAirSroaBxRtP(al_str(xaAirVOpArg1(head(args))))))) {
    return sym("value");
  } else if ((al_equal(opstr, "call.rt") &&
    (xaListLen(args) === 4n) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    al_truthy(xaAirOptFsetRtP(al_str(xaAirVOpArg1(head(args))))))) {
    return sym("lane");
  } else if ((al_equal(opstr, "h.check") || al_equal(opstr, "h.refine"))) {
    return sym("alias");
  } else if ((al_equal(opstr, "l.load") &&
    (xaListLen(args) === 3n) &&
    al_equal(xaAirSroaImmType(nth(0n, args)), "f64") &&
    al_equal(xaAirSroaImmInt(nth(2n, args)), 3n))) {
    return sym("load");
  } else {
    return null;
  }
}

/**
 * True when an instruction's single result is a proven `f64`: by its facts, by its defining operation, or as an
 * `h.const` of a datum that the module data kinds `dk` (label -> kind, or nil) declare `f64`.
 */
export function xaAirSroaBxDefF64P(ins: unknown, opstr: unknown, args: unknown, dk: unknown): unknown {
  return al_or(
    xaAirOptHFactsSatisfyP(xaAirInstFacts(ins), "f64"),
    () => al_or(
      (() => {
        const pf = xaAirOptHDefProvenFact(opstr, args);
        return ((!(pf === null)) ? xaAirOptHFactSatisfyP(pf, "f64") : null);
      })(),
      () => (
        al_equal(opstr, "h.const") &&
        (
          mapp(dk) &&
          (
            pairp(args) &&
            (
              al_eq(xaAirVOpTag(head(args)), sym("imm-data")) &&
              al_equal((dk.get(al_str(xaAirVOpArg1(head(args)))) ?? null), "f64")
            )
          )
        )
      )
    )
  );
}

/**
 * True for an op that opens or closes a catch or arena region (the pass leaves such functions alone: values live into a
 * handler or across an arena exit keep the representation the region lowering expects).
 */
export function xaAirSroaBxRegionOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "h.catch.enter") ||
    (
      al_equal(opstr, "h.catch.exit") ||
      (al_equal(opstr, "h.arena.enter") || al_equal(opstr, "h.arena.exit"))
    )
  );
}

/** Adds the parameters whose facts prove `f64` to the set `fs`. */
export function xaAirSroaBxParamF64s(ps: unknown, fs: unknown): unknown {
  if ((ps === null)) {
    return fs;
  } else if ((pairp(tail(head(ps))) &&
    pairp(tail(tail(head(ps)))) &&
    al_truthy(xaAirOptHFactsSatisfyP(nth(2n, head(ps)), "f64")))) {
    return xaAirSroaBxParamF64s(tail(ps), mapPut(fs, nth(0n, head(ps)), true));
  } else {
    return xaAirSroaBxParamF64s(tail(ps), fs);
  }
}

/**
 * Adds every parameter of `ps` (a non-entry block's: H-to-L keeps an `f64` join or loop parameter unboxed, while a
 * boxed function argument is reloaded) to the raw-available set `ra`.
 */
export function xaAirSroaBxParamNames(ps: unknown, ra: unknown): unknown {
  if ((ps === null)) {
    return ra;
  } else {
    return xaAirSroaBxParamNames(tail(ps), mapPut(ra, nth(0n, head(ps)), true));
  }
}

/**
 * True when an instruction's result is a value whose raw payload H-to-L keeps in a register wherever it is used: an
 * `h.const`, an `h.f64.box`, or a proven `f64` result of an `f64` arithmetic or `f64` / `f32` vector read routine
 * (the box producers H-to-L may elide).
 */
export function xaAirSroaBxRawDefP(opstr: unknown, args: unknown, f64P: unknown): unknown {
  return (
    al_equal(opstr, "h.const")
      ? true
      : (
        al_equal(opstr, "h.f64.box")
          ? true
          : (
            al_truthy(f64P)
              ? (
                al_equal(opstr, "call.rt")
                  ? (
                    pairp(args)
                      ? (
                        al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))
                          ? (() => {
                            const rtn = al_str(xaAirVOpArg1(head(args)));
                            return al_or(stringEqAt(rtn, 0n, "rt_b_f64"), () => stringEqAt(rtn, 0n, "rt_b_f32_vec"));
                          })()
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
      )
  );
}

/**
 * Scan over one block's instructions: `h.f64.box` operands `bx` (box -> raw operand), `h.f64.unbox` operands `ub`, alias
 * sources `al` (`h.check` / `h.refine` result -> operand), proven `f64` results `fs`, whether a region op occurs, and
 * the raw-available results `ra`. Returns `(bx ub al fs region ra)`.
 */
export function xaAirSroaBxScanInsts(insts: unknown, i: unknown, n: unknown, dk: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    const opstr = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const a0 = (pairp(args) ? xaAirSroaVname(head(args)) : null);
    const a1 = ((pairp(args) && pairp(tail(args))) ? xaAirSroaVname(nth(1n, args)) : null);
    const one = (al_bool((!(a0 === null))) && al_bool((tail(args) === null)));
    const rg = al_or(nth(4n, st), () => xaAirSroaBxRegionOpP(opstr));
    const f64P = ((!(d0 === null)) ? xaAirSroaBxDefF64P(ins, opstr, args, dk) : null);
    return xaAirSroaBxScanInsts(insts, al_wrap((i + 1n)), n, dk, (
      (d0 === null)
        ? [nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), rg, nth(5n, st)]
        : [
          ((al_truthy(one) && al_equal(opstr, "h.f64.box")) ? mapPut(nth(0n, st), d0, a0) : nth(0n, st)),
          ((al_truthy(one) && al_equal(opstr, "h.f64.unbox")) ? mapPut(nth(1n, st), d0, a0) : nth(1n, st)),
          ((al_equal(opstr, "h.refine") && (!(a0 === null))) ? mapPut(nth(2n, st), d0, a0) : ((al_equal(opstr, "h.check") && (!(a1 === null))) ? mapPut(nth(2n, st), d0, a1) : nth(2n, st))),
          (al_truthy(f64P) ? mapPut(nth(3n, st), d0, true) : nth(3n, st)),
          rg,
          (al_truthy(xaAirSroaBxRawDefP(opstr, args, f64P)) ? mapPut(nth(5n, st), d0, true) : nth(5n, st))
        ]
    ));
  }
}

/**
 * Scan over all blocks (a handler block counts as a region). Returns `(bx ub al fs region bps ra)`, `bps` mapping each
 * block name to its parameter list.
 */
export function xaAirSroaBxScan(blocks: unknown, b: unknown, nb: unknown, dk: unknown, st: unknown, bps: unknown): unknown {
  if ((b >= nb)) {
    return [nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), nth(4n, st), bps, nth(5n, st)];
  } else {
    const blk = al_vec_ref(blocks, b);
    const ps = xaAirBlkParams(blk);
    const insts = xaAirBlkInsts(blk);
    const st1 = [
      nth(0n, st),
      nth(1n, st),
      nth(2n, st),
      xaAirSroaBxParamF64s(ps, nth(3n, st)),
      al_or(nth(4n, st), () => xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")),
      ((b === 0n) ? nth(5n, st) : xaAirSroaBxParamNames(ps, nth(5n, st)))
    ];
    return xaAirSroaBxScan(blocks, al_wrap((b + 1n)), nb, dk, xaAirSroaBxScanInsts(insts, 0n, al_len(insts), dk, st1), mapPut(bps, xaAirBlkName(blk), ps));
  }
}

/** Marks every variable of `ops` (block-reference arguments included) in the set `bad`. */
export function xaAirSroaBxBadOps(ops: unknown, bad: unknown): unknown {
  if ((ops === null)) {
    return bad;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      return xaAirSroaBxBadOps(tail(ops), mapPut(bad, nth(1n, op), true));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaBxBadOps(xaAppendFast(nth(2n, op), tail(ops)), bad);
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaBxBadOps(cons(nth(2n, op), tail(ops)), bad);
    } else {
      return xaAirSroaBxBadOps(tail(ops), bad);
    }
  }
}

/** Adds `n` to the dependents of `m` in `deps` (`n` stays value-only only while `m` does). */
export function xaAirSroaBxDep(deps: unknown, m: unknown, n: unknown): unknown {
  return mapPut(deps, m, cons(n, (deps.get(m) ?? null)));
}

/**
 * True when `facts` pin the identity of their value (`unique` or `young`): the verifier requires every edge into such a
 * parameter to pass a matching value, so neither the value nor what flows into it may be replaced.
 */
export function xaAirSroaBxPinnedP(facts: unknown): unknown {
  return al_or(xaAirVHasFactP(facts, "unique"), () => xaAirVHasFactP(facts, "young"));
}

/** Marks the parameters of `ps` with pinned facts in the set `bad`. */
export function xaAirSroaBxPinnedParams(ps: unknown, bad: unknown): unknown {
  if ((ps === null)) {
    return bad;
  } else if ((pairp(tail(head(ps))) &&
    pairp(tail(tail(head(ps)))) &&
    al_truthy(xaAirSroaBxPinnedP(nth(2n, head(ps)))))) {
    return xaAirSroaBxPinnedParams(tail(ps), mapPut(bad, nth(0n, head(ps)), true));
  } else {
    return xaAirSroaBxPinnedParams(tail(ps), bad);
  }
}

/**
 * Use scan over one block's instructions. `st` is `(bad . deps)`: `bad` holds the names some use may observe by
 * identity (and results with pinned facts), `deps` maps a name to the names that depend on it (alias sources on their
 * results).
 */
export function xaAirSroaBxUseInsts(insts: unknown, i: unknown, n: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const opstr = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const cls = xaAirSroaBxUseClass(opstr, args);
    const d0 = xaAirSroaDst1(ins);
    const w = ((!(al_eq(cls, sym("alias")))) ? null : (al_equal(opstr, "h.refine") ? xaAirSroaVname(head(args)) : xaAirSroaVname(nth(1n, args))));
    const st1 = ((al_eq(cls, sym("value")) || al_eq(cls, sym("load"))) ? st : (al_eq(cls, sym("lane")) ? cons(xaAirSroaBxBadOps([nth(1n, args), nth(2n, args)], head(st)), tail(st)) : ((al_eq(cls, sym("alias")) && (!(d0 === null)) && (!(w === null))) ? cons(head(st), xaAirSroaBxDep(tail(st), d0, w)) : cons(xaAirSroaBxBadOps(args, head(st)), tail(st)))));
    return xaAirSroaBxUseInsts(insts, al_wrap((i + 1n)), n, (
      ((!(d0 === null)) && al_truthy(xaAirSroaBxPinnedP(xaAirInstFacts(ins))))
        ? cons(mapPut(head(st1), d0, true), tail(st1))
        : st1
    ));
  }
}

/**
 * One edge's arguments against its target's parameters `ps`: a variable argument depends on its parameter, and one
 * without a parameter is marked in `bad`.
 */
export function xaAirSroaBxUseEdge(args: unknown, ps: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else {
    const an = xaAirSroaVname(head(args));
    const rest = (pairp(ps) ? tail(ps) : null);
    if ((an === null)) {
      return xaAirSroaBxUseEdge(tail(args), rest, st);
    } else if ((!pairp(ps))) {
      return xaAirSroaBxUseEdge(tail(args), null, cons(mapPut(head(st), an, true), tail(st)));
    } else {
      return xaAirSroaBxUseEdge(tail(args), rest, cons(head(st), xaAirSroaBxDep(tail(st), nth(0n, head(ps)), an)));
    }
  }
}

/**
 * Use scan over a terminator's operands: edge arguments depend on the target parameters (`bps`), every other variable
 * operand (a `ret` or tail-call value, a branch condition) is marked in `bad`.
 */
export function xaAirSroaBxUseTerm(ops: unknown, bps: unknown, st: unknown): unknown {
  if ((ops === null)) {
    return st;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      return xaAirSroaBxUseTerm(tail(ops), bps, cons(mapPut(head(st), nth(1n, op), true), tail(st)));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaBxUseTerm(tail(ops), bps, xaAirSroaBxUseEdge(nth(2n, op), (bps.get(nth(1n, op)) ?? null), st));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaBxUseTerm(cons(nth(2n, op), tail(ops)), bps, st);
    } else {
      return xaAirSroaBxUseTerm(tail(ops), bps, st);
    }
  }
}

/** Use scan over all blocks (parameters with pinned facts are bad). Returns `(bad . deps)`. */
export function xaAirSroaBxUses(blocks: unknown, b: unknown, nb: unknown, bps: unknown, st: unknown): unknown {
  if ((b >= nb)) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const st0 = cons(xaAirSroaBxPinnedParams(xaAirBlkParams(blk), head(st)), tail(st));
    const st1 = xaAirSroaBxUseInsts(insts, 0n, al_len(insts), st0);
    const term = xaAirBlkTerm(blk);
    return xaAirSroaBxUses(blocks, al_wrap((b + 1n)), nb, bps, ((term === null) ? st1 : xaAirSroaBxUseTerm(xaAirTermArgs(term), bps, st1)));
  }
}

/**
 * Closes `bad` under the dependencies: every dependent of a bad name is bad. `work` queues bad names whose dependents
 * are still to visit and `ns` holds the dependents of the name being visited. Linear in the dependency edges.
 */
export function xaAirSroaBxClose(work: unknown, ns: unknown, bad: unknown, deps: unknown): unknown {
  if (pairp(ns)) {
    if (bad.has(head(ns))) {
      return xaAirSroaBxClose(work, tail(ns), bad, deps);
    } else {
      return xaAirSroaBxClose(cons(head(ns), work), tail(ns), mapPut(bad, head(ns), true), deps);
    }
  } else if ((work === null)) {
    return bad;
  } else {
    return xaAirSroaBxClose(tail(work), (deps.get(head(work)) ?? null), bad, deps);
  }
}

/** The names among `ks` that `bad` holds (the seeds of the closure). */
export function xaAirSroaBxSeeds(ks: unknown, bad: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (bad.has(head(ks))) {
    return xaAirSroaBxSeeds(tail(ks), bad, cons(head(ks), acc));
  } else {
    return xaAirSroaBxSeeds(tail(ks), bad, acc);
  }
}

/** Source of `w` through `h.check` / `h.refine` aliases (bounded walk). */
export function xaAirSroaBxRoot(w: unknown, al: unknown, fuel: bigint): unknown {
  const s = (al.get(w) ?? null);
  if (((s === null) || (fuel <= 0n))) {
    return w;
  } else {
    return xaAirSroaBxRoot(s, al, al_wrap((fuel - 1n)));
  }
}

/** True when `w` (or the source it aliases) is a proven `f64`. */
export function xaAirSroaBxProvenP(w: unknown, ctx: unknown): unknown {
  return (
    al_bool((!(w === null))) &&
    (
      al_bool((nth(3n, ctx)).has(w)) ||
      al_bool((nth(3n, ctx)).has(xaAirSroaBxRoot(w, nth(2n, ctx), 16n)))
    )
  );
}

/** True when the source of `w` is raw-available (`ra`, ctx index 6): reading it in any block costs no reload. */
export function xaAirSroaBxRawP(w: unknown, ctx: unknown): unknown {
  return (al_bool((!(w === null))) && al_bool((nth(6n, ctx)).has(xaAirSroaBxRoot(w, nth(2n, ctx), 16n))));
}

/**
 * Forwarding target of an unbox of `b`: `(raw . x)` when `b` resolves through aliases to a box of a raw value `x` that is
 * not itself an unbox result, `(op . w)` when that chain of boxes of unboxes ends at a value `w` the unbox can read
 * instead, or nil when `b` is no box. `hit` says a box was already passed.
 */
export function xaAirSroaBxChase(b: unknown, ctx: unknown, hit: unknown, fuel: bigint): unknown {
  const x = ((nth(0n, ctx)).get(xaAirSroaBxRoot(b, nth(2n, ctx), 16n)) ?? null);
  if ((x === null)) {
    if (al_truthy(hit)) {
      return cons(sym("op"), b);
    } else {
      return null;
    }
  } else if (((fuel <= 0n) || (!(nth(1n, ctx)).has(x)))) {
    return cons(sym("raw"), x);
  } else {
    return xaAirSroaBxChase(((nth(1n, ctx)).get(x) ?? null), ctx, true, al_wrap((fuel - 1n)));
  }
}

/**
 * Plans the unboxes `us`: one whose box chain ends at a raw value is replaced by that value (`subst`), one whose chain
 * ends at a raw-available boxed value reads that value instead (`uop`, unbox -> new operand name). Returns
 * `(subst . uop)`.
 */
export function xaAirSroaBxPlanUb(us: unknown, ctx: unknown, subst: unknown, uop: unknown): unknown {
  if ((us === null)) {
    return cons(subst, uop);
  } else {
    const f = xaAirSroaBxChase(((nth(1n, ctx)).get(head(us)) ?? null), ctx, null, 16n);
    return xaAirSroaBxPlanUb(tail(us), ctx, (
      (pairp(f) && al_eq(head(f), sym("raw")))
        ? mapPut(subst, head(us), [sym("var"), tail(f)])
        : subst
    ), (
      (pairp(f) && al_eq(head(f), sym("op")) && al_truthy(xaAirSroaBxRawP(tail(f), ctx)))
        ? mapPut(uop, head(us), tail(f))
        : uop
    ));
  }
}

/** Replaces each value-only box of `bs` that re-boxes the unbox of a proven, raw-available `f64` value by that value. */
export function xaAirSroaBxPlanBx(bs: unknown, ctx: unknown, bad: unknown, subst: unknown): unknown {
  if ((bs === null)) {
    return subst;
  } else {
    const w = ((nth(1n, ctx)).get(((nth(0n, ctx)).get(head(bs)) ?? null)) ?? null);
    return xaAirSroaBxPlanBx(tail(bs), ctx, bad, (
      ((!(w === null)) &&
        (!bad.has(head(bs))) &&
        al_truthy(xaAirSroaBxProvenP(w, ctx)) &&
        al_truthy(xaAirSroaBxRawP(w, ctx)))
        ? mapPut(subst, head(bs), [sym("var"), w])
        : subst
    ));
  }
}

/** Maps every name of `path` to the operand `op` in `out`. */
export function xaAirSroaBxFlatPut(path: unknown, op: unknown, out: unknown): unknown {
  if ((path === null)) {
    return out;
  } else {
    return xaAirSroaBxFlatPut(tail(path), op, mapPut(out, head(path), op));
  }
}

/**
 * Follows the substitution chain from name `k` (`path` holds the names walked) to its first operand that is not
 * substituted, or to a name `out` already resolved, and maps the whole path there (`fuel` bounds the walk).
 */
export function xaAirSroaBxFlatOne(k: unknown, subst: unknown, out: unknown, path: unknown, fuel: bigint): unknown {
  const op = (subst.get(k) ?? null);
  const nm = xaAirSroaVname(op);
  if (out.has(k)) {
    return xaAirSroaBxFlatPut(path, (out.get(k) ?? null), out);
  } else if (((nm === null) || (!subst.has(nm)) || (fuel <= 0n))) {
    return xaAirSroaBxFlatPut(cons(k, path), op, out);
  } else {
    return xaAirSroaBxFlatOne(nm, subst, out, cons(k, path), al_wrap((fuel - 1n)));
  }
}

/**
 * `subst` with every chain resolved to its final operand (SSA keeps the chains acyclic), so each rewrite and use count
 * reads one step however long a chain of re-boxes is. Linear in the substituted names.
 */
export function xaAirSroaBxFlatten(ks: unknown, subst: unknown, out: unknown): unknown {
  if ((ks === null)) {
    return out;
  } else {
    return xaAirSroaBxFlatten(tail(ks), subst, xaAirSroaBxFlatOne(head(ks), subst, out, null, al_len(subst)));
  }
}

/** Collects base variable names of `f64` payload loads (`l.load (type f64) base (i 3)`) in `insts` from `i`. */
export function xaAirSroaBxLoadsInsts(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const args = xaAirInstArgs(ins);
    const bn = (
      al_eq(xaAirSroaBxUseClass(al_str(xaAirInstOp(ins)), args), sym("load"))
        ? xaAirSroaVname(nth(1n, args))
        : null
    );
    return xaAirSroaBxLoadsInsts(insts, al_wrap((i + 1n)), n, ((bn === null) ? acc : cons(bn, acc)));
  }
}

/** Collects base variable names of all `f64` payload loads across `blocks` from `b` to `nb`. */
export function xaAirSroaBxLoads(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaBxLoads(blocks, al_wrap((b + 1n)), nb, xaAirSroaBxLoadsInsts(insts, 0n, al_len(insts), acc));
  }
}

/**
 * True when verifier kind/tag facts `(kf, tf)` permit an 8-byte `f64` payload load at tagged offset 3 on a `val` base,
 * matching `xa-air-v-offset-window` and `xa-air-v-check-const-offset`.
 */
export function xaAirSroaBxWinOkP(kf: unknown, tf: unknown): unknown {
  if ((kf === null)) {
    return true;
  } else {
    const ki = xaAirKindInfo(tail(kf));
    if ((ki === null)) {
      return true;
    } else {
      const tg = ((tf === null) ? null : tail(tf));
      return (
        (al_bool((!numberp(tg))) || al_bool((tg === nth(1n, ki)))) &&
        (
          al_bool((nth(2n, ki) <= 3n)) &&
          (al_bool((!(nth(4n, ki) === null))) || al_bool((11n <= al_wrap((nth(3n, ki) + 8n)))))
        )
      );
    }
  }
}

/**
 * Walks `cur`'s `h.refine` chain under flattened substitution `subst` (up to 64 steps, cycle-guarded), matching
 * `xa-air-v-chain-get-fact-loop` for both `"kind"` (`kf`) and `"tag"` (`tf`), and recording every substituted box name
 * crossed in `crossed` (deepest first). Returns `(kf tf crossed)`.
 */
export function xaAirSroaBxWalk(cur: unknown, vt: unknown, blocks: unknown, subst: unknown, kf: unknown, tf: unknown, crossed: unknown, vis: unknown, steps: unknown): unknown {
  if (((cur === null) || (steps >= 64n) || al_truthy(xaSbHasP(cur, vis)))) {
    return [kf, tf, crossed];
  } else {
    const vf = xaAirVValFacts(cur, vt);
    const kf1 = ((kf === null) ? xaAirVGetFact(vf, "kind") : kf);
    const tf1 = ((tf === null) ? xaAirVGetFact(vf, "tag") : tf);
    if (((!(kf1 === null)) && (!(tf1 === null)))) {
      return [kf1, tf1, crossed];
    } else {
      const ri = xaAirVRefineInfo(cur, vt, blocks);
      if ((ri === null)) {
        const ve = ((kf1 === null) ? xaAirVValEntry(cur, vt) : null);
        return [
          (((!(ve === null)) && al_equal(al_str(nth(5n, ve)), "h.f64.box")) ? cons(true, "f64") : kf1),
          tf1,
          crossed
        ];
      } else {
        const rf = tail(ri);
        const rfs = ((rf === null) ? null : [rf]);
        const kf2 = (((kf1 === null) && (!(rfs === null))) ? xaAirVGetFact(rfs, "kind") : kf1);
        const tf2 = (((tf1 === null) && (!(rfs === null))) ? xaAirVGetFact(rfs, "tag") : tf1);
        if (((!(kf2 === null)) && (!(tf2 === null)))) {
          return [kf2, tf2, crossed];
        } else {
          const p = head(ri);
          const hit = (al_bool((!(p === null))) && al_bool(subst.has(p)));
          const nxt = (al_truthy(hit) ? xaAirSroaVname((subst.get(p) ?? null)) : p);
          const cr1 = (al_truthy(hit) ? cons(p, crossed) : crossed);
          return xaAirSroaBxWalk(nxt, vt, blocks, subst, kf2, tf2, cr1, xaSbPut(cur, true, vis), al_wrap((steps + 1n)));
        }
      }
    }
  }
}

/**
 * Checks every payload load base in `lds` under flattened `subst`; drops the deepest crossed box from `subst0` for each
 * load whose rewritten offset window fails. Returns `(subst0 . changed-p)`.
 */
export function xaAirSroaBxCheckLoads(lds: unknown, vt: unknown, blocks: unknown, subst: unknown, subst0: unknown, chg: unknown): unknown {
  if ((lds === null)) {
    return cons(subst0, chg);
  } else {
    const bn = head(lds);
    const hit = al_bool(subst.has(bn));
    const cur = (al_truthy(hit) ? xaAirSroaVname((subst.get(bn) ?? null)) : bn);
    const cr0 = (al_truthy(hit) ? [bn] : null);
    const res = xaAirSroaBxWalk(cur, vt, blocks, subst, null, null, cr0, new Map(), 0n);
    const cr = nth(2n, res);
    if ((pairp(cr) && (!(al_truthy(xaAirSroaBxWinOkP(nth(0n, res), nth(1n, res))))))) {
      return xaAirSroaBxCheckLoads(tail(lds), vt, blocks, subst, mapDel(subst0, head(cr)), true);
    } else {
      return xaAirSroaBxCheckLoads(tail(lds), vt, blocks, subst, subst0, chg);
    }
  }
}

/**
 * Iteratively flattens `subst0` and drops any box forwarding whose rewritten payload-load offset window breaks
 * `xa-air-v-check-const-offset`, until every payload load verifies or no offending box substitution remains.
 */
export function xaAirSroaBxPruneLoop(lds: unknown, vt: unknown, blocks: unknown, subst0: unknown): unknown {
  const subst = xaAirSroaBxFlatten(mapKeys(subst0), subst0, new Map());
  const chk = xaAirSroaBxCheckLoads(lds, vt, blocks, subst, subst0, null);
  if (al_truthy(tail(chk))) {
    return xaAirSroaBxPruneLoop(lds, vt, blocks, head(chk));
  } else {
    return subst;
  }
}

/**
 * Flattens `subst0` and prunes box forwardings that would violate a payload load's verifier offset window (including
 * through `h.refine` chains). Functions without `f64` payload loads skip the walk and return the flattened plan directly.
 */
export function xaAirSroaBxPruneLoads(blocks: unknown, nb: unknown, vt: unknown, subst0: unknown): unknown {
  if (((al_len(subst0) === 0n) || (!mapp(vt)))) {
    return xaAirSroaBxFlatten(mapKeys(subst0), subst0, new Map());
  } else {
    const lds = xaAirSroaBxLoads(blocks, 0n, nb, null);
    if ((lds === null)) {
      return xaAirSroaBxFlatten(mapKeys(subst0), subst0, new Map());
    } else {
      return xaAirSroaBxPruneLoop(lds, vt, blocks, subst0);
    }
  }
}

/** Remaining use count of `nm` in `cnt` (0 when absent). */
export function xaAirSroaBxNuse(nm: unknown, cnt: unknown): unknown {
  const c = (cnt.get(nm) ?? null);
  if ((c === null)) {
    return 0n;
  } else {
    return c;
  }
}

/** Adds one use to `cnt` for the substituted name of each variable of `ops` (block-reference arguments included). */
export function xaAirSroaBxCountOps(ops: unknown, subst: unknown, cnt: unknown): unknown {
  if ((ops === null)) {
    return cnt;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      const nm = xaAirSroaVname(xaAirSroaResolve(op, subst, 64n));
      return xaAirSroaBxCountOps(tail(ops), subst, ((nm === null) ? cnt : mapPut(cnt, nm, al_wrap((xaAirSroaBxNuse(nm, cnt) + 1n)))));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaBxCountOps(xaAppendFast(nth(2n, op), tail(ops)), subst, cnt);
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaBxCountOps(cons(nth(2n, op), tail(ops)), subst, cnt);
    } else {
      return xaAirSroaBxCountOps(tail(ops), subst, cnt);
    }
  }
}

/**
 * Operands an instruction reads after the rewrite (before substitution): a re-targeted unbox (`uop`, ctx index 5)
 * reads its new operand.
 */
export function xaAirSroaBxInstArgs(ins: unknown, d0: unknown, ctx: unknown): unknown {
  const w = ((d0 === null) ? null : ((nth(5n, ctx)).get(d0) ?? null));
  if ((w === null)) {
    return xaAirInstArgs(ins);
  } else {
    return [[sym("var"), w]];
  }
}

/** Use counts after substitution over one block's surviving instructions (`dd` holds the deleted results). */
export function xaAirSroaBxCountInsts(insts: unknown, i: unknown, n: unknown, ctx: unknown, subst: unknown, dd: unknown, cnt: unknown): unknown {
  if ((i >= n)) {
    return cnt;
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    return xaAirSroaBxCountInsts(insts, al_wrap((i + 1n)), n, ctx, subst, dd, (
      ((!(d0 === null)) && dd.has(d0))
        ? cnt
        : xaAirSroaBxCountOps(xaAirSroaBxInstArgs(ins, d0, ctx), subst, cnt)
    ));
  }
}

/** Use counts after substitution over all blocks, terminators included. */
export function xaAirSroaBxCount(blocks: unknown, b: unknown, nb: unknown, ctx: unknown, subst: unknown, dd: unknown, cnt: unknown): unknown {
  if ((b >= nb)) {
    return cnt;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const c1 = xaAirSroaBxCountInsts(insts, 0n, al_len(insts), ctx, subst, dd, cnt);
    const term = xaAirBlkTerm(blk);
    return xaAirSroaBxCount(blocks, al_wrap((b + 1n)), nb, ctx, subst, dd, ((term === null) ? c1 : xaAirSroaBxCountOps(xaAirTermArgs(term), subst, c1)));
  }
}

/** Substituted operand name of a box or unbox `nm` after the rewrite. */
export function xaAirSroaBxSrc(nm: unknown, ctx: unknown, subst: unknown): unknown {
  const s = ((nth(0n, ctx)).has(nm) ? ((nth(0n, ctx)).get(nm) ?? null) : ((nth(5n, ctx)).has(nm) ? ((nth(5n, ctx)).get(nm) ?? null) : ((nth(1n, ctx)).get(nm) ?? null)));
  if ((s === null)) {
    return null;
  } else {
    return xaAirSroaVname(xaAirSroaResolve([sym("var"), s], subst, 64n));
  }
}

/** True when `nm` is a box, or an unbox of a proven `f64` value (it cannot trap), that is not yet deleted. */
export function xaAirSroaBxDeletableP(nm: unknown, ctx: unknown, subst: unknown, dd: unknown): unknown {
  return (
    (!(nm === null))
      ? (
        (!dd.has(nm))
          ? (
            (nth(0n, ctx)).has(nm)
              ? true
              : ((nth(1n, ctx)).has(nm) ? xaAirSroaBxProvenP(xaAirSroaBxSrc(nm, ctx, subst), ctx) : null)
          )
          : null
      )
      : null
  );
}

/** The names among `ks` that are deletable and have no uses left in `cnt`. */
export function xaAirSroaBxDeadSeeds(ks: unknown, ctx: unknown, subst: unknown, dd: unknown, cnt: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (((xaAirSroaBxNuse(head(ks), cnt) === 0n) &&
    al_truthy(xaAirSroaBxDeletableP(head(ks), ctx, subst, dd)))) {
    return xaAirSroaBxDeadSeeds(tail(ks), ctx, subst, dd, cnt, cons(head(ks), acc));
  } else {
    return xaAirSroaBxDeadSeeds(tail(ks), ctx, subst, dd, cnt, acc);
  }
}

/**
 * Deletes the dead boxes and unboxes queued in `work`, releasing one use of each operand and queueing an operand that
 * is left deletable and unused. Returns the deleted set.
 */
export function xaAirSroaBxDead(work: unknown, ctx: unknown, subst: unknown, dd: unknown, cnt: unknown): unknown {
  if ((work === null)) {
    return dd;
  } else if (dd.has(head(work))) {
    return xaAirSroaBxDead(tail(work), ctx, subst, dd, cnt);
  } else {
    const nm = head(work);
    const dd1 = mapPut(dd, nm, true);
    const s = xaAirSroaBxSrc(nm, ctx, subst);
    const c1 = ((s === null) ? 0n : al_wrap((xaAirSroaBxNuse(s, cnt) - 1n)));
    return xaAirSroaBxDead((
      ((c1 === 0n) && (!(s === null)) && al_truthy(xaAirSroaBxDeletableP(s, ctx, subst, dd1)))
        ? cons(s, tail(work))
        : tail(work)
    ), ctx, subst, dd1, ((s === null) ? cnt : mapPut(cnt, s, ((c1 < 0n) ? 0n : c1))));
  }
}

/** The deleted set: every substituted name, then the boxes and unboxes left without uses. */
export function xaAirSroaBxDels(blocks: unknown, nb: unknown, ctx: unknown, subst: unknown): unknown {
  const del0 = xaAirSroaBxFlatPut(mapKeys(subst), true, new Map());
  const cnt = xaAirSroaBxCount(blocks, 0n, nb, ctx, subst, del0, new Map());
  const ks = xaAppendFast(mapKeys(nth(0n, ctx)), mapKeys(nth(1n, ctx)));
  return xaAirSroaBxDead(xaAirSroaBxDeadSeeds(ks, ctx, subst, del0, cnt, null), ctx, subst, del0, cnt);
}

/**
 * Rewrites one block's instructions: deleted results are dropped, every operand is substituted under the plan `tb`
 * (`xa-air-sroa-subst-ops`), and a re-targeted unbox reads its new operand without the `k0` attribute of the old one.
 */
export function xaAirSroaBxRwInsts(insts: unknown, i: unknown, n: unknown, ctx: unknown, tb: unknown, dd: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    const re = (al_bool((!(d0 === null))) && al_bool((nth(5n, ctx)).has(d0)));
    return xaAirSroaBxRwInsts(insts, al_wrap((i + 1n)), n, ctx, tb, dd, (
      ((!(d0 === null)) && dd.has(d0))
        ? acc
        : cons(
          xaAirMkInst(
            xaAirInstDsts(ins),
            xaAirInstOp(ins),
            xaAirSroaSubstOps(xaAirSroaBxInstArgs(ins, d0, ctx), tb, null),
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            (al_truthy(re) ? xaAirOptAttrsDel(xaAirInstAttrs(ins), "k0") : xaAirInstAttrs(ins))
          ),
          acc
        )
    ));
  }
}

/** Rewrites every block under the plan `tb`. */
export function xaAirSroaBxRwBlocks(blocks: unknown, b: unknown, nb: unknown, ctx: unknown, tb: unknown, dd: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const nterm = (
      (term === null)
        ? term
        : xaAirMkTerm(
          xaAirTermOp(term),
          xaAirSroaSubstOps(xaAirTermArgs(term), tb, null),
          xaAirTermSrc(term),
          xaAirTermAttrs(term)
        )
    );
    return xaAirSroaBxRwBlocks(blocks, al_wrap((b + 1n)), nb, ctx, tb, dd, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        xaAirSroaBxRwInsts(insts, 0n, al_len(insts), ctx, tb, dd, null),
        nterm,
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/**
 * Plans and applies the forwarding to a function whose scan `sc` found boxes and no region; `ctx` is
 * `(bx ub al fs bps uop ra)`, `fs` also holding each reachable join or loop parameter every reachable edge feeds a
 * proven `f64` (xa-air-opt-edge-fed-params). Prunes any box forwarding whose rewritten `f64` payload load (including
 * through `h.refine` chains) would break `xa-air-v-check-const-offset`. Returns `fn` itself when nothing changes.
 */
export function xaAirSroaBxApply(fn: unknown, blocks: unknown, nb: unknown, sc: unknown): unknown {
  const us = xaAirSroaBxUses(blocks, 0n, nb, nth(5n, sc), cons(new Map(), new Map()));
  const bad = xaAirSroaBxClose(xaAirSroaBxSeeds(mapKeys(tail(us)), head(us), null), null, head(us), tail(us));
  const fs = xaAirOptEdgeFedParams(blocks, nb, nth(5n, sc), nth(3n, sc));
  const ctx0 = [nth(0n, sc), nth(1n, sc), nth(2n, sc), fs, nth(5n, sc), new Map(), nth(6n, sc)];
  const pu = xaAirSroaBxPlanUb(mapKeys(nth(1n, sc)), ctx0, new Map(), new Map());
  const ctx = [nth(0n, sc), nth(1n, sc), nth(2n, sc), fs, nth(5n, sc), tail(pu), nth(6n, sc)];
  const subst0 = xaAirSroaBxPlanBx(mapKeys(nth(0n, sc)), ctx, bad, head(pu));
  const subst = xaAirSroaBxPruneLoads(blocks, nb, xaAirFnValtbl(fn), subst0);
  const dd = xaAirSroaBxDels(blocks, nb, ctx, subst);
  if (((al_len(dd) === 0n) && (al_len(tail(pu)) === 0n))) {
    return fn;
  } else {
    return xaAirOptRebuildFn(
      fn,
      xaAirSroaBxRwBlocks(blocks, 0n, nb, ctx, [new Map(), subst, new Map(), new Map(), new Map(), null], dd, null)
    );
  }
}

/** True when an instruction of `insts` from `i` is an `h.f64.box`. */
export function xaAirSroaBxHasBoxInsts(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), "h.f64.box")) {
    return true;
  } else {
    return xaAirSroaBxHasBoxInsts(insts, al_wrap((i + 1n)), n);
  }
}

/** True when a block of `blocks` from `b` holds an `h.f64.box` (the allocation-free gate in front of the scan). */
export function xaAirSroaBxHasBoxP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaBxHasBoxInsts(insts, 0n, al_len(insts));
  })())) {
    return true;
  } else {
    return xaAirSroaBxHasBoxP(blocks, al_wrap((b + 1n)), nb);
  }
}

/**
 * f64 box forwarding over one function, with module data kinds `dk` (label -> kind, or nil). Returns `fn` itself when
 * it has no box, has a catch or arena region or a handler block, or nothing changes.
 */
export function xaAirSroaBxFn(fn: unknown, dk: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if ((!(al_truthy(xaAirSroaBxHasBoxP(blocks, 0n, nb))))) {
    return fn;
  } else {
    const sc = xaAirSroaBxScan(blocks, 0n, nb, dk, [new Map(), new Map(), new Map(), new Map(), null, new Map()], new Map());
    if (((al_len(nth(0n, sc)) === 0n) || al_truthy(nth(4n, sc)))) {
      return fn;
    } else {
      return xaAirSroaBxApply(fn, blocks, nb, sc);
    }
  }
}

/**
 * Self-test IR fixture part 1: looping HOF called with a capturing lambda (specialized), a zero-capture
 * function (specialized), a non-`loop-opt` caller (untouched), and a wrong-arity HOF (untouched).
 */
export function xaAirIpaStSrcA(): unknown {
  const lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const nolo = "    (attrs (effects read write alloc move hp trap div))\n";
  return ("  (func hof_loop ((f val) (n i64) (acc val)) -> (val)\n" + lo + "    (block entry ((f val) (n i64) (acc val))\n      (jump hd f (i 0) acc))\n" + "    (block hd ((fp val) (i i64) (a val))\n      (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n      (br c bd ex))\n" + "    (block bd ()\n      (= (iv val) (l.fix.word i))\n" + "      (= (r val) (call.rt (sym rt_b_funcall) fp a iv))\n" + "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd fp i1 r))\n" + "    (block ex ()\n      (ret a)))\n" + "  (func hof_bad_arity ((f val) (a val)) -> (val)\n" + lo + "    (block entry ((f val) (a val))\n      (= (r val) (call.rt (sym rt_b_funcall) f a a))\n      (ret r)))\n" + "  (func lam_cap ((a val) (x val)) -> (val)\n    (attrs (effects read trap))\n" + "    (block entry ((a val) (x val))\n      (= (s val) (l.clo.self))\n" + "      (= (k val) (l.load (type val) s (i 36)))\n      (= (m val) (h.fx.mul x k))\n" + "      (= (y val) (h.fx.add a m))\n      (ret y)))\n" + "  (func fn_add ((a val) (x val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((a val) (x val))\n      (= (y val) (h.fx.add a x))\n      (ret y)))\n" + "  (func fn_one ((a val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((a val))\n      (ret a)))\n" + "  (func call_hof_cap ((n i64) (k val)) -> (val)\n" + lo + "    (block entry ((n i64) (k val))\n      (= (c val) (h.clo.new (sym lam_cap) k))\n" + "      (= (z val) (h.const (i 0)))\n      (tailcall (sym hof_loop) c n z)))\n" + "  (func call_hof_fn ((n i64)) -> (val)\n" + lo + "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" + "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" + "  (func call_hof_noattr ((n i64)) -> (val)\n" + nolo + "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" + "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" + "  (func call_hof_arity ((a val)) -> (val)\n" + lo + "    (block entry ((a val))\n      (= (c val) (h.clo.new (sym fn_one)))\n" + "      (= (r val) (call (sym hof_bad_arity) c a))\n      (ret r)))\n");
}

/**
 * Self-test IR fixture part 2: cyclic fresh-aggregate returners (raw-i64-struct and pair), a mixed-shape
 * returner (kept), a `-O2` loop consumer (0 alloc after SROA), an escaping caller (kept), and non-`loop-opt` (kept).
 */
export function xaAirIpaStSrcB(): unknown {
  const lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const nolo = "    (attrs (effects read write alloc move hp trap div))\n";
  return ("  (func mk_pt_loop ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (jump lp a b (i 2)))\n" + "    (block lp ((x i64) (y i64) (k i64))\n      (attrs loop-header)\n" + "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y (i 2)))\n" + "      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y1 k1))\n" + "    (block dn ()\n      (= (s val) (h.const (sym __struct_pt)))\n" + "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" + "      (l.store (type i64) p (i 16) x)\n      (l.store (type i64) p (i 24) y)\n" + "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n" + "  (func mk_pair_loop ((a val) (b val)) -> (val)\n" + lo + "    (block entry ((a val) (b val))\n      (jump lp a b (i 1)))\n" + "    (block lp ((x val) (y val) (k i64))\n      (attrs loop-header)\n" + "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp y x k1))\n" + "    (block dn ()\n      (= (c val) (h.cons x y))\n      (ret c)))\n" + "  (func mk_mixed ((f b1) (a val) (b val)) -> (val)\n" + lo + "    (block entry ((f b1) (a val) (b val))\n      (br f t1 t2))\n" + "    (block t1 ()\n      (= (c val) (h.cons a b))\n      (ret c))\n" + "    (block t2 ()\n      (= (v val) (h.vec.new a b))\n      (ret v)))\n" + "  (func use_pt ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" + "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (y i64) (l.load (type i64) r (i 19)))\n" + "      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv)))\n" + "  (func use_pair ((a val) (b val)) -> (val)\n" + lo + "    (block entry ((a val) (b val))\n      (= (r val) (call (sym mk_pair_loop) a b))\n" + "      (= (x val) (h.car r))\n      (ret x)))\n" + "  (func use_pt_esc ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n      (ret r)))\n" + "  (func use_pt_noattr ((a i64) (b i64)) -> (val)\n" + nolo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" + "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (xv val) (l.fix.word x))\n      (ret xv)))\n" + "  (func use_mixed ((f b1) (a val) (b val)) -> (val)\n" + lo + "    (block entry ((f b1) (a val) (b val))\n      (= (r val) (call (sym mk_mixed) f a b))\n      (ret r))))\n");
}

/**
 * Runs the IPA self-test: checks HOF specialization, return-value SROA, gating, arity safety, `ipa-owner`,
 * mode-attr propagation (`no-loop-vec`, `acr-preempt`), `bmask` stripping, and AIR verifier.
 * Returns nil on success or a list of failing check names.
 */
export function xaAirIpaSelftest(): unknown {
  const pr = xaAirParseStr(("(air-module st_ipa\n" + (xaAirIpaStSrcA() + xaAirIpaStSrcB())));
  if (al_truthy(xaAirErrP(pr))) {
    return [("ipa-parse: " + al_str(tail(pr)))];
  } else {
    const m0 = tail(pr);
    const f1 = xaAirIpaSpecHof(xaAirModFuncs(m0), new Map());
    const f2 = xaAirIpaRetSroa(f1, new Map());
    const f3 = xaAirSroaStMap(f2, null);
    const m = xaAirMkMod(xaAirModName(m0), xaAirModData(m0), f3, xaAirModAttrs(m0));
    const v0 = xaAirVerifyMod(m0);
    const v1 = xaAirVerifyMod(m);
    const h1 = xaAirOptLicmStFindFn(m, "__ipa_hof_1");
    const l0 = xaAirOptLicmStFindFn(m, "__ipa_lam_0");
    const r0 = xaAirOptLicmStFindFn(m, "__ipa_ret_0");
    const ma = xaAirIpaCloneAttrs(["entry"], ["loop-opt", "no-loop-vec", "acr-preempt"], "orig_fn");
    const bm = xaAirIpaDropBmask([["bmask", 3n], ["pure", true]], null);
    return xaAirOptLicmStFails(
      [
        xaAirOptLicmStCheck(al_bool((!(head(v0) === null))), "ipa-fixture-verify"),
        xaAirOptLicmStCheck(al_bool((!(head(v1) === null))), "ipa-out-verify"),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "call_hof_cap", "h.clo.new") === 0n)),
          "ipa-hof-cap-clo-gone"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "call_hof_fn", "h.clo.new") === 0n)),
          "ipa-hof-fn-clo-gone"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "__ipa_hof_1", "call.rt") === 0n)),
          "ipa-hof-spec1-direct"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "__ipa_hof_2", "call.rt") === 0n)),
          "ipa-hof-spec2-direct"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "call_hof_noattr", "h.clo.new") === 1n)),
          "ipa-hof-noattr-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "call_hof_arity", "h.clo.new") === 1n)),
          "ipa-hof-wrong-arity-kept"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "use_pt", "l.alloc") === 0n)) &&
            al_bool((xaAirSroaStN(m, "__ipa_ret_0", "l.alloc") === 0n))
          ),
          "ipa-ret-pt-zero-alloc"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "use_pair", "h.cons") === 0n)) &&
            al_bool((xaAirSroaStN(m, "__ipa_ret_1", "h.cons") === 0n))
          ),
          "ipa-ret-pair-zero-alloc"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "use_pt_esc", "l.alloc") === 0n)),
          "ipa-ret-esc-not-rewritten"
        ),
        xaAirOptLicmStCheck(
          al_eq(xaAirOptLicmStFindFn(m, "use_pt_noattr"), xaAirOptLicmStFindFn(m0, "use_pt_noattr")),
          "ipa-ret-noattr-untouched"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLicmStFindFn(m, "__ipa_ret_2") === null)),
          "ipa-ret-mixed-not-cloned"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((!(h1 === null))) &&
            (
              al_equal(xaAirVGetAttr(xaAirFnAttrs(h1), "ipa-owner"), cons(true, "hof_loop")) &&
              (
                al_bool((!(l0 === null))) &&
                (
                  al_equal(xaAirVGetAttr(xaAirFnAttrs(l0), "ipa-owner"), cons(true, "lam_cap")) &&
                  (
                    al_bool((!(r0 === null))) &&
                    al_equal(xaAirVGetAttr(xaAirFnAttrs(r0), "ipa-owner"), cons(true, "mk_pt_loop"))
                  )
                )
              )
            )
          ),
          "ipa-owner-attrs"
        ),
        xaAirOptLicmStCheck(
          (
            al_truthy(xaAirOptLicmTagP(ma, "loop-opt"))
              ? (
                al_truthy(xaAirOptLicmTagP(ma, "no-loop-vec"))
                  ? (
                    al_truthy(xaAirOptLicmTagP(ma, "acr-preempt"))
                      ? (
                        al_bool((!(al_truthy(xaAirOptLicmTagP(ma, "entry"))))) &&
                        al_equal(xaAirVGetAttr(ma, "ipa-owner"), cons(true, "orig_fn"))
                      )
                      : null
                  )
                  : null
              )
              : null
          ),
          "ipa-clone-mode-attrs"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirVGetAttr(bm, "bmask") === null)) &&
            al_bool((!(xaAirVGetAttr(bm, "pure") === null)))
          ),
          "ipa-drop-bmask"
        )
      ],
      null
    );
  }
}

/**
 * Blocks of `rpo` (in order) passing the cheap tests both sandbox peelings (try-split-loop / -hdr) require: non-entry,
 * `sb == nil` entry state, >= 2 non-handler preds mixing `sb` states (pred-sb-mix), <= 8 insts ending in `br`. Both
 * skip every other block, so walking only these finds the same first match without per-block name-clash scans.
 */
export function xaAirOptLSbposSplitCands(rpo: unknown, blocks: unknown, preds: unknown, inM: unknown, outM: unknown, blkidx: unknown, info: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return reverse(acc);
  } else {
    const b = head(rpo);
    const st = (inM.get(b) ?? null);
    const ps = (preds.get(b) ?? null);
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const ok = (
      al_bool((!(b === 0n))) &&
      (
        al_bool((!(st === null))) &&
        (
          al_bool((!(al_truthy(nth(0n, st))))) &&
          (
            al_bool((!(al_eq(ps, sym("handler"))))) &&
            (
              pairp(ps) &&
              (
                pairp(tail(ps)) &&
                (
                  al_bool((al_len(xaAirBlkInsts(blk)) <= 8n)) &&
                  (
                    al_bool((!(term === null))) &&
                    (
                      al_equal(al_str(xaAirTermOp(term)), "br") &&
                      al_bool((!(xaAirOptLSbposPredSbMix(ps, b, blocks, outM, blkidx, info, null, null) === null)))
                    )
                  )
                )
              )
            )
          )
        )
      )
    );
    return xaAirOptLSbposSplitCands(tail(rpo), blocks, preds, inM, outM, blkidx, info, (al_truthy(ok) ? cons(b, acc) : acc));
  }
}

