// [Alien pure view (ts) | 85 fns, 0 structs | 0 effectful]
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
 * Returns `(spec-name . st2)` or nil.
 */
export function xaAirIpaGetHofSpec(hof: unknown, idx: bigint, lname: unknown, lfn: unknown, nc: bigint, an: unknown, callerAttrs: unknown, st: unknown): unknown {
  const hname = xaAirFnName(hof);
  const hcache = nth(2n, st);
  const hkey = (hname + ("x01" + (al_str(idx) + ("x01" + (lname + ("x01" + al_str(nc)))))));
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

