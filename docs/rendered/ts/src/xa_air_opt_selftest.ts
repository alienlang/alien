// [Alien pure view (ts) | 121 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Self-test helper looking up an optimized function record by name in an AIR module. */
export function xaAirOptStFindFn(mod: unknown, fname: unknown): unknown {
  return xaAirOptStFindFnLoop(xaAirModFuncs(mod), fname);
}

/** Tail-recursive function-list search backing xa-air-opt-st-find-fn. */
export function xaAirOptStFindFnLoop(fns: unknown, fname: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else if (al_equal(xaAirFnName(head(fns)), fname)) {
    return head(fns);
  } else {
    return xaAirOptStFindFnLoop(tail(fns), fname);
  }
}

/** Self-test helper counting instructions with a given opcode within a single block. */
export function xaAirOptStCountOpInsts(insts: unknown, i: unknown, n: unknown, opname: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ok = al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), opname);
    return xaAirOptStCountOpInsts(insts, al_wrap((i + 1n)), n, opname, (al_truthy(ok) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Self-test helper counting total occurrences of an opcode across an AIR function. */
export function xaAirOptStCountOp(fn: unknown, opname: unknown): unknown {
  return xaAirOptStCountOpBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname, 0n);
}

/** Self-test helper: true when an instruction is a direct `call`/`call.u` to a specific symbolic callee. */
export function xaAirOptStIsCalleeInsP(ins: unknown, callee: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  return (
    (al_equal(op, "call") || al_equal(op, "call.u")) &&
    (
      pairp(args) &&
      (
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
        al_equal(al_str(xaAirVOpArg1(head(args))), callee)
      )
    )
  );
}

/** Self-test helper: true when a terminator is a `tailcall`/`tailcall.u` to a specific symbolic callee. */
export function xaAirOptStIsCalleeTermP(term: unknown, callee: unknown): unknown {
  if ((term === null)) {
    return null;
  } else {
    const op = al_str(xaAirTermOp(term));
    const targs = xaAirTermArgs(term);
    return (
      (al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) &&
      (
        pairp(targs) &&
        (
          al_eq(xaAirVOpTag(head(targs)), sym("imm-sym")) &&
          al_equal(al_str(xaAirVOpArg1(head(targs))), callee)
        )
      )
    );
  }
}

/** Self-test helper counting `(call|tailcall ... (sym <callee>) ...)` sites across one function. */
export function xaAirOptStCountCalleeInsts(insts: unknown, i: unknown, n: unknown, callee: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptStCountCalleeInsts(insts, al_wrap((i + 1n)), n, callee, (al_truthy(xaAirOptStIsCalleeInsP(al_vec_ref(insts, i), callee)) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Tail-recursive block loop backing xa-air-opt-st-count-callee. */
export function xaAirOptStCountCalleeBlks(blocks: unknown, b: unknown, nb: unknown, callee: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const ic = xaAirOptStCountCalleeInsts(insts, 0n, al_len(insts), callee, acc);
    const tc = (al_truthy(xaAirOptStIsCalleeTermP(term, callee)) ? al_wrap((ic + 1n)) : ic);
    return xaAirOptStCountCalleeBlks(blocks, al_wrap((b + 1n)), nb, callee, tc);
  }
}

/** Self-test helper counting `(call (sym <callee>) ...)` or tail `(tailcall (sym <callee>) ...)` sites across one function. */
export function xaAirOptStCountCallee(fn: unknown, callee: unknown): unknown {
  return xaAirOptStCountCalleeBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), callee, 0n);
}

/** Tail-recursive block loop backing xa-air-opt-st-count-op. */
export function xaAirOptStCountOpBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptStCountOpBlks(blocks, al_wrap((b + 1n)), nb, opname, xaAirOptStCountOpInsts(insts, 0n, al_len(insts), opname, acc));
  }
}

/** Self-test helper returning the first instruction matching an opcode name in a block. */
export function xaAirOptStFindInstOpLoop(insts: unknown, i: unknown, n: unknown, opname: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_equal(al_str(xaAirInstOp(ins)), opname)) {
      return ins;
    } else {
      return xaAirOptStFindInstOpLoop(insts, al_wrap((i + 1n)), n, opname);
    }
  }
}

/** Self-test helper returning the first instruction matching an opcode across a function. */
export function xaAirOptStFindInst(fn: unknown, opname: unknown): unknown {
  return xaAirOptStFindInstBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname);
}

/** Tail-recursive block loop backing xa-air-opt-st-find-inst. */
export function xaAirOptStFindInstBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirOptStFindInstOpLoop(insts, 0n, al_len(insts), opname);
    if ((!(r === null))) {
      return r;
    } else {
      return xaAirOptStFindInstBlks(blocks, al_wrap((b + 1n)), nb, opname);
    }
  }
}

/** Self-test helper counting instructions in a block matching an opcode and (key . val) attribute. */
export function xaAirOptStCountAttrInsts(insts: unknown, i: unknown, n: unknown, opname: unknown, key: unknown, val: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const ah = xaAirVGetAttr(xaAirInstAttrs(ins), key);
    const ok = (
      al_equal(al_str(xaAirInstOp(ins)), opname) &&
      (al_bool((!(ah === null))) && al_equal(tail(ah), val))
    );
    return xaAirOptStCountAttrInsts(insts, al_wrap((i + 1n)), n, opname, key, val, (al_truthy(ok) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*). */
export function xaAirOptStCountAttr(fn: unknown, opname: unknown, key: unknown, val: unknown): unknown {
  return xaAirOptStCountAttrBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname, key, val, 0n);
}

/** Tail-recursive block loop backing xa-air-opt-st-count-attr. */
export function xaAirOptStCountAttrBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown, key: unknown, val: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptStCountAttrBlks(blocks, al_wrap((b + 1n)), nb, opname, key, val, xaAirOptStCountAttrInsts(insts, 0n, al_len(insts), opname, key, val, acc));
  }
}

/** Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer. */
export function xaAirOptStHasConstIP(fn: unknown, val: unknown): unknown {
  return xaAirOptStHasConstBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), val);
}

/** Tail-recursive block loop backing xa-air-opt-st-has-const-i-p. */
export function xaAirOptStHasConstBlks(blocks: unknown, b: unknown, nb: unknown, val: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    if (al_truthy(xaAirOptStHasConstInsts(insts, 0n, al_len(insts), val))) {
      return true;
    } else {
      return xaAirOptStHasConstBlks(blocks, al_wrap((b + 1n)), nb, val);
    }
  }
}

/** Tail-recursive instruction scan checking for (h.const (i val)) inside a single block. */
export function xaAirOptStHasConstInsts(insts: unknown, i: unknown, n: unknown, val: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    if ((al_equal(al_str(xaAirInstOp(ins)), "h.const") &&
      pairp(xaAirInstArgs(ins)) &&
      al_eq(xaAirVOpTag(head(xaAirInstArgs(ins))), sym("imm-i")) &&
      (xaAirVOpArg1(head(xaAirInstArgs(ins))) === val))) {
      return true;
    } else {
      return xaAirOptStHasConstInsts(insts, al_wrap((i + 1n)), n, val);
    }
  }
}

/** Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil). */
export function xaAirOptStAllHeqTrueP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_equal(al_str(xaAirInstOp(ins)), "h.eq")) {
      if (al_equal(xaAirInstArgs(ins), [[sym("imm-nil")], [sym("imm-nil")]])) {
        return xaAirOptStAllHeqTrueP(insts, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    } else {
      return xaAirOptStAllHeqTrueP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Self-test helper returning the target block name of a named block's `jump` terminator, or nil. */
export function xaAirOptStJumpTarget(fn: unknown, bname: unknown): unknown {
  const b = (xaAirFnBlkidx(fn).get(bname) ?? null);
  if ((b === null)) {
    return null;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(fn), b));
    if (((!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "jump") &&
      al_eq(xaAirVOpTag(head(xaAirTermArgs(term))), sym("blk-ref")))) {
      return xaAirVOpArg1(head(xaAirTermArgs(term)));
    } else {
      return null;
    }
  }
}

/** Checks that a threaded false edge reaches its final target after the second AIR-H pass prunes the empty intermediary. */
// local
function xaAirOptStFalseEdgeBypassedP(fn: unknown, from: unknown, bypassed: unknown, target: unknown): unknown {
  if ((fn === null)) {
    return null;
  } else {
    const idx = xaAirFnBlkidx(fn);
    const b = (idx.get(from) ?? null);
    return (
      (!(b === null))
        ? (
          (!idx.has(bypassed))
            ? (() => {
              const term = xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(fn), b));
              return (
                al_equal(xaAirTermOp(term), "br")
                  ? (() => {
                    const edge = nth(2n, xaAirTermArgs(term));
                    return (al_eq(xaAirVOpTag(edge), sym("blk-ref")) && al_equal(xaAirVOpArg1(edge), target));
                  })()
                  : null
              );
            })()
            : null
        )
        : null
    );
  }
}

/**
 * Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
 * tag extraction and masking stay BigInt-safe.
 */
export function xaAirOptStJtBigintP(): unknown {
  return (
    al_equal(xaAirOptJtImmInfo([sym("imm-i"), 144115188075855872n], null), cons(true, 0n)) &&
    (
      al_equal(xaAirOptJtImmInfo([sym("imm-i"), -144115188075855872n], null), cons(sym("b"), -1152921504606846976n)) &&
      (
        al_bool((xaAirOptJtImmInfo([sym("imm-i"), 1152921504606846976n], true) === null)) &&
        (
          al_bool((xaAirOptJtLow3(-9223372036854775807n) === 1n)) &&
          (
            al_equal(xaAirOptJtAndInfo(cons(sym("b"), 9223372036854775807n), cons(sym("b"), 7n)), cons(sym("b"), 7n)) &&
            al_bool((xaAirOptJtAndInfo(cons(sym("b"), 9223372036854775807n), cons(sym("b"), 12n)) === null))
          )
        )
      )
    )
  );
}

/** Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise. */
export function xaAirOptStJtFixWordP(): unknown {
  const cst = cons(new Map(), new Map());
  return (
    al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("imm-i"), 7n]], null, cst, "val", null), cons(sym("b"), 0n)) &&
    (
      al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("imm-i"), 13n]], null, cst, "val", null), cons(sym("b"), 8n)) &&
      al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("var"), "w"]], [cons("w", cons(true, 5n))], cst, "val", "i64"), cons(true, 0n))
    )
  );
}

/** Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width. */
export function xaAirOptStJtNarrowP(): unknown {
  const cst = cons(new Map(), new Map());
  const big = [[sym("imm-i"), 2147483647n], [sym("imm-i"), 1n]];
  const cmp = [[sym("imm-i"), 2147483648n], [sym("imm-i"), 0n]];
  return (
    al_bool((xaAirOptJtEvalOp("l.add", big, null, cst, "i32", "i32") === null)) &&
    (
      al_equal(xaAirOptJtEvalOp("l.add", big, null, cst, "i64", "i64"), cons(sym("b"), 2147483648n)) &&
      (
        al_bool((xaAirOptJtEvalOp("l.lt", cmp, null, cst, "b1", "i32") === null)) &&
        (
          al_equal(xaAirOptJtEvalOp("l.lt", cmp, null, cst, "b1", "i64"), cons(sym("b"), 0n)) &&
          al_bool((xaAirOptJtEvalOp("l.eq", cmp, null, cst, "b1", "i8") === null))
        )
      )
    )
  );
}

/**
 * Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
 * join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
 */
export function xaAirOptStWideBlks(i: bigint, n: bigint, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const si = al_str(i);
    const line = (
      (i === n)
        ? ("    (block t" + si + " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n")
        : ("    (block t" + si + " ()\n      (= (k" + si + " val) (h.const (i " + si + ")))\n      (= (c" + si + " b1) (h.eq x k" + si + "))\n      (br c" + si + " (j y) t" + al_str(al_wrap((i + 1n))) + "))\n")
    );
    return xaAirOptStWideBlks(al_wrap((i + 1n)), n, (acc + line));
  }
}

/**
 * Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
 * `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
 */
export function xaAirOptStJtDom(fn: unknown, bn: unknown, on: unknown, sn: unknown, un: unknown, fuel: bigint): unknown {
  const blocks = xaAirFnBlocks(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const rr = xaAirOptBlksRpoOpt(blocks, blkidx, null);
  const pm = xaAirOptGvnPredsOpt(head(rr), blocks, blkidx, new Map(), true);
  const idom = xaAirOptJtIdom(head(rr), pm, tail(rr), new Map(), 6n);
  return cons(
    (
      (!(idom === null))
        ? xaAirOptJtDomOkP(
          (blkidx.get(bn) ?? null),
          (blkidx.get(on) ?? null),
          (blkidx.get(sn) ?? null),
          [(blkidx.get(un) ?? null)],
          cons(idom, pm)
        )
        : null
    ),
    fuel
  );
}

/**
 * Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
 * function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
 * (no fuel spent) instead of the whole dominator chain.
 */
export function xaAirOptStJtWideJoinP(): unknown {
  const n = 600n;
  const src = ("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n" + xaAirOptStWideBlks(0n, n, "") + "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n" + "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block some () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const fn0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "w"));
  const dr = ((fn0 === null) ? null : xaAirOptStJtDom(fn0, "j", "some", "none", "some", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const fn = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "w"));
  return (
    pairp(dr)
      ? (
        al_eq(head(dr), true)
          ? (
            (tail(dr) === 100n)
              ? xaAirOptStFalseEdgeBypassedP(fn, ("t" + al_str(al_wrap((n - 1n)))), ("t" + al_str(n)), "none")
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
 * merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
 */
export function xaAirOptStJtMergeUseP(): unknown {
  const src = ("(air-module jt_merge\n" + "  (func m ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n" + "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n" + "    (block tail ((k val)) (ret v)))\n" + "  (func d ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n" + "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n" + "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n" + "    (block fj ((k val)) (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "m"));
  const d0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "d"));
  const mr = ((m0 === null) ? null : xaAirOptStJtDom(m0, "join", "full", "empty", "tail", 100n));
  const dr = ((d0 === null) ? null : xaAirOptStJtDom(d0, "join", "full", "empty", "fj", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const vr = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const m1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "m"));
  const d1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "d"));
  return (
    pairp(mr)
      ? (
        (head(mr) === null)
          ? (
            pairp(dr)
              ? (
                al_eq(head(dr), true)
                  ? (
                    (!(head(vr) === null))
                      ? (
                        (!(m1 === null))
                          ? (
                            (!(d1 === null))
                              ? (
                                al_equal(xaAirOptStJumpTarget(m1, "notp"), "join")
                                  ? xaAirOptStFalseEdgeBypassedP(d1, "entry", "notp", "empty")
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

/**
 * Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
 * its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
 */
export function xaAirOptStRefoldE2eP(): unknown {
  const h0 = xaAirLowerStr(
    "opt_refold",
    ("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))" + " (rf 1)")
  );
  const h1 = (al_truthy(xaAirErrP(h0)) ? h0 : xaAirOptHMod(tail(h0)));
  const hv = (al_truthy(xaAirErrP(h1)) ? [null, null] : xaAirVerifyMod(tail(h1)));
  const l0 = (al_truthy(xaAirErrP(h1)) ? h1 : xaAirH2lMod(tail(h1)));
  const l1 = (al_truthy(xaAirErrP(l0)) ? l0 : xaAirOptLMod(tail(l0)));
  const lv = (al_truthy(xaAirErrP(l1)) ? [null, null] : xaAirVerifyMod(tail(l1)));
  const fn = (al_truthy(xaAirErrP(h1)) ? null : xaAirOptStFindFn(tail(h1), "rf"));
  return (
    al_bool((!(head(hv) === null))) &&
    (
      al_bool((!(head(lv) === null))) &&
      (al_bool((!(fn === null))) && al_bool((xaAirOptStCountOp(fn, "h.is") === 0n)))
    )
  );
}

/**
 * Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
 * verify and function `fname` keeps no h.is type test.
 */
export function xaAirOptStSrcFoldsP(modName: unknown, src: unknown, fname: unknown): unknown {
  const h0 = xaAirLowerStr(modName, src);
  const h1 = (al_truthy(xaAirErrP(h0)) ? h0 : xaAirOptHMod(tail(h0)));
  const hv = (al_truthy(xaAirErrP(h1)) ? [null, null] : xaAirVerifyMod(tail(h1)));
  const l0 = (al_truthy(xaAirErrP(h1)) ? h1 : xaAirH2lMod(tail(h1)));
  const l1 = (al_truthy(xaAirErrP(l0)) ? l0 : xaAirOptLMod(tail(l0)));
  const lv = (al_truthy(xaAirErrP(l1)) ? [null, null] : xaAirVerifyMod(tail(l1)));
  const fn = (al_truthy(xaAirErrP(h1)) ? null : xaAirOptStFindFn(tail(h1), fname));
  return (
    al_bool((!(head(hv) === null))) &&
    (
      al_bool((!(head(lv) === null))) &&
      (al_bool((!(fn === null))) && al_bool((xaAirOptStCountOp(fn, "h.is") === 0n)))
    )
  );
}

/**
 * Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
 * keeps a single live predecessor only once the previous stage's test folds.
 */
export function xaAirOptStCascadeLets(i: bigint, n: bigint, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const pv = ("v" + al_str(al_wrap((i - 1n))));
    return xaAirOptStCascadeLets(al_wrap((i + 1n)), n, (acc + " (let ((v" + al_str(i) + " (if (i64-vecp " + pv + ") y (cons " + pv + " z))))"));
  }
}

/** Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade). */
export function xaAirOptStRepeatStr(s: unknown, k: bigint, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirOptStRepeatStr(s, al_wrap((k - 1n)), (acc + s));
  }
}

/** Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it). */
export function xaAirOptStCascadeSrc(n: bigint): unknown {
  const vn = ("v" + al_str(n));
  return ("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0" + xaAirOptStCascadeLets(1n, n, "") + " (if (i64-vecp " + vn + ") 1 (if (pairp " + vn + ") (car " + vn + ") 3))" + xaAirOptStRepeatStr(")", n, "") + "))) (casc nil 1 2)");
}

/**
 * Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
 * type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
 * AIR-L verifies instead of rejecting a header load on a statically known pair.
 */
export function xaAirOptStRefoldCascadeP(): unknown {
  return (
    al_truthy(xaAirOptStSrcFoldsP("opt_refold2", ("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0" + " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))" + " (worker nil 1 2)"), "worker"))
      ? xaAirOptStSrcFoldsP("opt_refold24", xaAirOptStCascadeSrc(24n), "casc")
      : null
  );
}

/**
 * Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
 * false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
 * included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
 * `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
 */
export function xaAirOptStFactsDeadEdgeP(): unknown {
  const src = ("(air-module dedge\n" + "  (func f ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (c1 b1) (h.is (kind i64-vec) p))\n" + "      (br c1 a b))\n" + "    (block a () (jump a2))\n" + "    (block a2 () (jump (j y)))\n" + "    (block b ()\n" + "      (= (k val) (h.check (kind pair) z))\n" + "      (= (q val) (h.cons p k))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (k2 val) (h.check (kind pair) z))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret k2))\n" + "    (block f2 () (ret v)))\n" + "  (func g ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (c1 b1) (h.is (kind i64-vec) x))\n" + "      (br c1 a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b ()\n" + "      (= (q val) (h.cons x z))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const f0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "f"));
  const g0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "g"));
  const f1 = ((f0 === null) ? null : xaAirOptHFacts(f0));
  const g1 = ((g0 === null) ? null : xaAirOptHFacts(g0));
  const vr = (
    ((f1 === null) || (g1 === null))
      ? [null, null]
      : xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), [f1, g1], xaAirModAttrs(m0)))
  );
  return (
    al_bool((!(head(vr) === null))) &&
    (
      al_bool((xaAirOptStCountOp(f1, "h.is") === 0n)) &&
      (
        al_bool((xaAirOptStCountOp(f1, "h.check") === 1n)) &&
        al_bool((xaAirOptStCountOp(g1, "h.is") === 2n))
      )
    )
  );
}

/**
 * Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
 * constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
 * one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
 */
export function xaAirOptStRefoldRepeatP(): unknown {
  const src = ("(air-module rrep\n" + "  (func g ((x val) (y val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (cp b1) (h.is (kind pair) p))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c b1) (h.eq k1 k2))\n" + "      (br c a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b () (jump (j p)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const f0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "g"));
  const rf = ((f0 === null) ? null : xaAirOptHRefold(xaAirFnBlocks(f0), xaAirFnBlkidx(f0)));
  const f1 = (pairp(rf) ? xaAirOptRebuildFn(f0, head(rf)) : null);
  const vr = (
    (f1 === null)
      ? [null, null]
      : xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), [f1], xaAirModAttrs(m0)))
  );
  return (
    pairp(rf) &&
    (
      al_eq(tail(rf), true) &&
      (
        al_bool((!(head(vr) === null))) &&
        (
          al_bool((xaAirOptStCountOp(f1, "h.is") === 0n)) &&
          al_bool(((xaAirFnBlkidx(f1).get("a") ?? null) === null))
        )
      )
    )
  );
}

/**
 * Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
 * here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
 * successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
 */
export function xaAirOptStJtEntryOtherP(): unknown {
  const src = ("(air-module ce1\n" + "  (func bad_entry ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap div))\n" + "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n" + "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n" + "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n" + "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n" + "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n" + "    (block u () (ret k))))\n");
  const pr = xaAirParseStr(src);
  const v0 = (al_truthy(xaAirErrP(pr)) ? [null, null] : xaAirVerifyMod(tail(pr)));
  const f0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "bad_entry"));
  const dr = ((f0 === null) ? null : xaAirOptStJtDom(f0, "join", "entry", "s", "u", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const v1 = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const f1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "bad_entry"));
  return (
    al_bool((!(head(v0) === null))) &&
    (
      pairp(dr) &&
      (
        al_bool((head(dr) === null)) &&
        (
          al_bool((!(head(v1) === null))) &&
          (al_bool((!(f1 === null))) && al_equal(xaAirOptStJumpTarget(f1, "notp"), "join"))
        )
      )
    )
  );
}

/** Converts a self-test boolean assertion into nil on pass or the check's name string on failure. */
export function xaAirOptStCheck(ok: unknown, name: unknown): unknown {
  if (al_truthy(ok)) {
    return null;
  } else {
    return name;
  }
}

/** Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops. */
export function xaAirOptStChainBlks(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const si = al_str(i);
    const sn = al_str(al_wrap((i + 1n)));
    const line = (
      (i === n)
        ? ("    (block b" + si + " ((p" + si + " i64)) (ret p" + si + ")))\n")
        : ("    (block b" + si + " ((p" + si + " i64)) (jump (b" + sn + " p" + si + ")))\n")
    );
    return xaAirOptStChainBlks(al_wrap((i + 1n)), n, (acc + line));
  }
}

/** Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification. */
export function xaAirOptStLongChainP(): unknown {
  const src = ("(air-module chain68\n  (func f ((x i64)) -> (i64)\n" + "    (block entry ((x i64)) (jump (b1 x)))\n" + xaAirOptStChainBlks(1n, 68n, "") + ")\n");
  const pr = xaAirParseStr(src);
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const vr = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const fn = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "f"));
  return (
    al_bool((!(head(vr) === null))) &&
    (al_bool((!(fn === null))) && al_bool((al_len(xaAirFnBlocks(fn)) === 1n)))
  );
}

/** Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks. */
export function xaAirOptStCallSpecializationP(): unknown {
  const r = xaAirLowerStr(
    "call-test",
    ("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n" + "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n" + "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n" + "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n" + "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n" + "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n" + "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
  );
  const fs = (al_truthy(xaAirErrP(r)) ? null : xaAirModFuncs(tail(r)));
  const f1 = xaAirOptHKnownCloLocal(fs);
  const m = xaAirMkMod("call-test", null, f1, null);
  const s = xaAirOptStFindFn(m, "s");
  const tt = xaAirOptStFindFn(m, "tt");
  const gg = xaAirOptStFindFn(m, "gg");
  const cap = xaAirOptStFindFn(m, "cap");
  const bad = xaAirOptStFindFn(m, "bad");
  const mv = xaAirOptStFindFn(m, "mv");
  const keep = xaAirOptStFindFn(m, "keep");
  return (
    al_truthy(s)
      ? (
        al_truthy(tt)
          ? (
            al_truthy(gg)
              ? (
                al_truthy(cap)
                  ? (
                    al_truthy(bad)
                      ? (
                        al_truthy(mv)
                          ? (
                            al_truthy(keep)
                              ? (
                                al_bool((xaAirOptStCountOp(s, "call") === 1n)) &&
                                (
                                  al_bool((xaAirOptStCountOp(s, "h.clo.new") === 0n)) &&
                                  (
                                    al_equal(xaAirTermOp(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(tt), 0n))), "tailcall") &&
                                    (
                                      al_bool((xaAirTermAttrs(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(tt), 0n))) === null)) &&
                                      (
                                        al_equal(xaAirTermAttrs(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(gg), 0n))), [["ret-guard", "fix"]]) &&
                                        (
                                          al_bool((xaAirOptStCountOp(cap, "h.clo.new") === 1n)) &&
                                          (
                                            al_bool((xaAirOptStCountOp(bad, "h.clo.new") === 1n)) &&
                                            (
                                              al_bool((xaAirOptStCountOp(mv, "h.clo.new") === 1n)) &&
                                              al_bool((xaAirOptStCountOp(keep, "h.clo.new") === 1n))
                                            )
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

/** Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion. */
export function xaAirOptStDceVectorP(): unknown {
  const keep1 = xaAirMkInst([["v1", "i64"]], "l.add", [[sym("imm-i"), 1n], [sym("imm-i"), 2n]], null, null, null);
  const dead = xaAirMkInst([["v2", "i64"]], "l.add", [[sym("imm-i"), 3n], [sym("imm-i"), 4n]], null, null, null);
  const keep2 = xaAirMkInst([["v3", "i64"]], "l.add", [[sym("imm-i"), 5n], [sym("imm-i"), 6n]], null, null, null);
  const keep3 = xaAirMkInst([["v4", "i64"]], "l.add", [[sym("imm-i"), 7n], [sym("imm-i"), 8n]], null, null, null);
  const insts = [keep1, dead, keep2, keep3];
  const uses = new Map<any, any>([["v1", 1n], ["v3", 1n], ["v4", 1n]]);
  const filtered = xaAirOptDceFilterRev(insts, 3n, uses, null, null);
  const kept = xaAirOptDceFilterRev(insts, 3n, mapPut(uses, "v2", 1n), null, null);
  return (
    al_equal(head(filtered), [keep1, keep2, keep3]) &&
    (al_eq(head(kept), insts) && al_bool((nth(2n, kept) === null)))
  );
}

/** Check every current shortcut member against the authoritative effects/flags, not the optimized path itself. */
export function xaAirOptStShortcutsP(ops: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const op = head(ops);
    const info = xaAirOpInfo(op);
    const pure = xaAirOptDcePureFastP(op);
    return (
      (!(info === null))
        ? (
          al_truthy(xaAirOptGvnNonbarrierFastP(op))
            ? (
              (!(al_truthy(xaAirOptGvnBarrierP(op, [sym("test-metadata")]))))
                ? (
                  ((!al_truthy(pure)) ||
                    ((nth(4n, info) === 0n) && (nth(5n, info) === 0n) && (!al_truthy(xaAirOptProtectedOpP(op)))))
                    ? xaAirOptStShortcutsP(tail(ops))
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

/** Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset. */
export function xaAirOptStOpShortcutsP(): unknown {
  return xaAirOptStShortcutsP([
    "h.const",
    "h.car",
    "h.cdr",
    "h.eq",
    "h.fx.add",
    "h.fx.sub",
    "h.fx.mul",
    "h.fx.and",
    "h.fx.or",
    "h.fx.xor",
    "h.fx.shl",
    "h.fx.shr",
    "h.fx.eq",
    "h.fx.lt",
    "h.fx.gt",
    "h.fx.le",
    "h.fx.ge",
    "h.is",
    "h.null?",
    "h.refine",
    "h.str.len",
    "h.str.byte",
    "h.vec.len",
    "h.vec.ref",
    "l.add",
    "l.and",
    "l.add.ovf",
    "l.eq",
    "l.fix.word",
    "l.fadd",
    "l.fsub",
    "l.fmul",
    "l.fdiv",
    "l.fsqrt",
    "l.fma",
    "l.fcmp",
    "l.gt",
    "l.ge",
    "l.load",
    "l.loadx",
    "l.load.imm",
    "l.lt",
    "l.le",
    "l.mul",
    "l.mul.ovf",
    "l.ne",
    "l.neg",
    "l.not",
    "l.or",
    "l.sub",
    "l.sub.ovf",
    "l.shl",
    "l.shr",
    "l.sar",
    "l.select",
    "l.sext",
    "l.tag",
    "l.tc.load",
    "l.ult",
    "l.ule",
    "l.ugt",
    "l.uge",
    "l.val.bits",
    "l.xor",
    "l.zext"
  ]);
}

/** Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge. */
export function xaAirOptStGvnPrecomputedComplementP(): unknown {
  const lt = "h.fxcmp.lt:vi:x:0";
  const ge = "h.fxcmp.ge:vi:x:0";
  const av = xaAirOptPmapAdd(
    xaAirOptPmapAdd(xaAirOptPmapEmpty(), lt, ["lt", "b1", null]),
    ge,
    ["ge", "b1", null]
  );
  const state = cons(av, [lt, "taken", "untaken"]);
  const tests = new Map<any, any>([["lt", lt], ["ge", ge]]);
  const term = xaAirMkTerm(
    "br",
    [
      [sym("var"), "ge"],
      [sym("blk-ref"), "yes", [[sym("var"), "x"]]],
      [sym("blk-ref"), "no", [[sym("var"), "y"]]]
    ],
    null,
    null
  );
  const yes = xaAirOptGvnInEdge(state, "untaken");
  const no = xaAirOptGvnInEdge(state, "taken");
  const jyes = xaAirOptGvnTerm(term, yes, tests);
  const jno = xaAirOptGvnTerm(term, no, tests);
  return (
    al_equal(xaAirTermOp(jyes), "jump") &&
    (
      al_equal(xaAirTermArgs(jyes), [[sym("blk-ref"), "yes", [[sym("var"), "x"]]]]) &&
      (
        al_equal(xaAirTermOp(jno), "jump") &&
        (
          al_equal(xaAirTermArgs(jno), [[sym("blk-ref"), "no", [[sym("var"), "y"]]]]) &&
          al_eq(term, xaAirOptGvnTerm(term, xaAirOptPmapInter(yes, no), tests))
        )
      )
    )
  );
}

/** Verify that two successive fusions keep all three joins' edge values in SSA order. */
export function xaAirOptStFdChainP(): unknown {
  const src = ("(air-module fd_chain\n" + "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n" + "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n" + "    (block h1 () (jump j1 x))\n" + "    (block c1 () (jump j1 y))\n" + "    (block j1 ((a i64)) (br test h2 c2))\n" + "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n" + "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n" + "    (block j2 ((b i64)) (br test h3 c3))\n" + "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n" + "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n" + "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))");
  const pr = xaAirParseStr(src);
  const m = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const fn = ((m === null) ? null : xaAirOptStFindFn(m, "f"));
  return (
    al_truthy(fn)
      ? (
        al_truthy(head(xaAirVerifyMod(m)))
          ? (() => {
            const idx = xaAirFnBlkidx(fn);
            const fd = xaAirOptLFuseDiamondsCore(xaAirFnBlocks(fn), idx, null, null);
            const p = xaAirOptPruneUnreachableCore(head(fd), idx);
            const f = xaAirOptRebuildFn(fn, nth(0n, p));
            const j = (xaAirFnBlkidx(f).get("j3") ?? null);
            return (
              al_truthy(tail(fd))
                ? (
                  (al_len(xaAirFnBlocks(f)) === 4n)
                    ? (
                      (!(j === null))
                        ? (
                          al_equal(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(f), j)), [["a", "i64", null], ["b", "i64", null], ["r", "i64", null]])
                            ? head(xaAirVerifyMod(xaAirMkMod("fd_chain", null, [f], null)))
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            );
          })()
          : null
      )
      : null
  );
}

/** Supply AIR-H cases for propagation, branch-local refinements, and join threading. */
// local
function xaAirOptStHFlowSrc(): unknown {
  return ("  (func h_facts ((a val) (b val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (s val) (h.fx.add a b))\n" + "      (= (s2 val) (h.check (kind fix) s))\n" + "      (= (c0 b1) (h.is (kind fix) s2))\n" + "      (br c0 ok dead))\n" + "    (block ok ()\n" + "      (= (p val) (h.cons s2 b))\n" + "      (= (p2 val) (h.check (kind pair) p))\n" + "      (= (np b1) (h.null? p2))\n" + "      (br np dead ok2))\n" + "    (block ok2 ()\n" + "      (= (v val) (h.vec.new s2 b))\n" + "      (= (v2 val) (h.check (kind vec) v))\n" + "      (ret v2))\n" + "    (block dead ()\n" + "      (= (z val) (h.const (i 99)))\n" + "      (ret z)))\n" + "  (func h_refine_no_hoist ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 then_b else_b))\n" + "    (block then_b ()\n" + "      (= (xr val) (h.refine x (fact (kind pair))))\n" + "      (= (xc val) (h.check (kind pair) xr))\n" + "      (ret xc))\n" + "    (block else_b ()\n" + "      (= (xe val) (h.check (kind pair) x))\n" + "      (ret xe)))\n" + "  (func h_caret_names ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (^r b1) (h.null? x))\n" + "      (= (r val) (h.cdr x))\n" + "      (br ^r none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some () (ret r)))\n" + "  (func h_jt_join ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n" + "      (= (hd val) (h.car x))\n" + "      (jump (join hd)))\n" + "    (block notp ()\n" + "      (= (nv val) (h.const nil))\n" + "      (jump (join nv)))\n" + "    (block join ((v val))\n" + "      (= (z b1) (h.null? v))\n" + "      (br z empty full))\n" + "    (block empty ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block full () (ret v)))\n" + "  (func h_jt_loop ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (z val) (h.const (i 0)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (empty val) (h.const nil))\n" + "      (= (start b1) (h.eq z z))\n" + "      (= (gate b1) (h.null? x))\n" + "      (br gate skip (head start empty z)))\n" + "    (block skip () (ret z))\n" + "    (block head ((prev b1) (v val) (n val))\n" + "      (= (next b1) (h.null? v))\n" + "      (br prev body (done n)))\n" + "    (block body ()\n" + "      (= (m val) (h.add n one))\n" + "      (jump (head next z m)))\n" + "    (block done ((total val)) (ret total)))\n" + "  (func h_cc_chain ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (r val) (h.cdr x))\n" + "      (= (z b1) (h.null? r))\n" + "      (br z none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a)))\n");
}

/** Supply AIR-H cases for value numbering, constant folding, and catch isolation. */
// local
function xaAirOptStHFoldSrc(): unknown {
  return ("  (func h_eq_facts ((x val) (y val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons y y))\n" + "      (= (e b1) (h.eq x p))\n" + "      (br e same diff))\n" + "    (block same ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a))\n" + "    (block diff () (ret y)))\n" + "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n" + "    (block entry ((x val) (f b1))\n" + "      (= (a val) (h.car x))\n" + "      (br f yes no))\n" + "    (block yes () (jump join))\n" + "    (block no () (jump join))\n" + "    (block join ()\n" + "      (= (b val) (h.car x))\n" + "      (ret a b)))\n" + "  (func h_gvn_false ((x val)) -> (b1)\n" + "    (block entry ((x val))\n" + "      (= (a b1) (h.is (kind pair) x))\n" + "      (br a yes no))\n" + "    (block yes () (ret a))\n" + "    (block no ()\n" + "      (= (b b1) (h.is (kind pair) x))\n" + "      (ret b)))\n" + "  (func h_cfold_wrap ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (hi val) (h.const (i 1152921504606846975)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (w val) (h.fx.add hi one))\n" + "      (= (big val) (h.add hi one))\n" + "      (= (c0 b1) (h.fx.lt w one))\n" + "      (br c0 yes_b no_b))\n" + "    (block yes_b ()\n" + "      (= (s val) (h.fx.add w big))\n" + "      (ret s))\n" + "    (block no_b ()\n" + "      (ret big)))\n" + "  (func h_catch_keep () -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ()\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (c b1) (h.eq nil nil))\n" + "      (br c ok dead))\n" + "    (block ok ()\n" + "      (h.catch.exit)\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block dead ()\n" + "      (h.catch.exit)\n" + "      (= (d val) (h.const (i 8)))\n" + "      (ret d))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (ret hv)))\n" + "  (func catch_leak ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((x val))\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (r val) (call may_throw))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (h.catch.exit)\n" + "      (ret xf))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (= (x2 val) (h.check (kind fix) x))\n" + "      (ret x2)))\n" + "  (func vec_subkind ((s val)) -> (b1)\n" + "    (attrs (effects trap))\n" + "    (block entry ((s val))\n" + "      (= (v val) (h.check (kind vec) s))\n" + "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n" + "      (ret is_rf)))\n" + "  (func h_eq_t_sym () -> (b1 b1)\n" + "    (block entry ()\n" + "      (= (ct val) (h.const t))\n" + "      (= (cst val) (h.const (sym t)))\n" + "      (= (e1 b1) (h.eq ct cst))\n" + "      (= (cfoo_u val) (h.const (sym FOO)))\n" + "      (= (cfoo_l val) (h.const (sym foo)))\n" + "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n" + "      (ret e1 e2)))\n");
}

/** Supply AIR-H caller and callee cases for inlining and runtime return facts. */
// local
function xaAirOptStHInlineSrc(): unknown {
  return ("  (func h_inl_leaf ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (c1 val) (h.const (i 1)))\n" + "      (= (r val) (h.fx.add x c1))\n" + "      (ret r)))\n" + "  (func h_inl_ret_nil ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (ret nil)))\n" + "  (func h_inl_noinline ((x val)) -> (val)\n" + "    (attrs noinline)\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_cap_io ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_2blk ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y)))\n" + "  (func h_inl_diamond ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (= (c b1) (h.null? x))\n" + "      (br c tb fb))\n" + "    (block tb ()\n" + "      (= (t0 val) (h.const (i 10)))\n" + "      (jump (join t0)))\n" + "    (block fb ()\n" + "      (= (f0 val) (h.const (i 20)))\n" + "      (jump (join f0)))\n" + "    (block join ((res val))\n" + "      (ret res)))\n" + "  (func h_inl_loop ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (hdr x)))\n" + "    (block hdr ((v val))\n" + "      (= (c b1) (h.null? v))\n" + "      (br c done hdr_loop))\n" + "    (block hdr_loop ()\n" + "      (jump (hdr v)))\n" + "    (block done ()\n" + "      (ret x)))\n" + "  (func h_inl_mv ((x val)) -> (val val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y x)))\n" + "  (func h_inl_caller ((a val) (b val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (r1 val) (call (sym h_inl_leaf) a))\n" + "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n" + "      (= (r3 val) (call (sym h_inl_noinline) r1))\n" + "      (= (r4 val) (call (sym h_inl_2blk) r2))\n" + "      (= (r5 val) (call (sym h_inl_diamond) r4))\n" + "      (= (r6 val) (h.cons r3 r5))\n" + "      (ret r6 r1)))\n" + "  (func h_inl_rej_multi ((x val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (a val) (call (sym h_inl_loop) x))\n" + "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n" + "      (ret b c)))\n" + "  (func h_fxshr_add_fix ((x val)) -> (val val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (sh val) (h.fx.shr xf k1))\n" + "      (= (c1 val) (h.const (i 10)))\n" + "      (= (c5 val) (h.const (i 5)))\n" + "      (= (s1 val) (h.add sh c1))\n" + "      (= (s2 val) (h.sub c5 sh))\n" + "      (= (c2 val) (h.check (kind fix) s1))\n" + "      (= (c3 val) (h.check (kind fix) s2))\n" + "      (ret c2 c3)))\n" + "  (func h_inl_self ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_inl_self) n))\n" + "      (ret r)))\n" + "  (func h_inl_cap_ok ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps io))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym h_inl_cap_io) a))\n" + "      (ret r)))\n" + "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n" + "    (attrs (effects read write alloc move hp trap div sync))\n" + "    (block entry ((a val) (b val))\n" + "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n" + "      (= (fc val) (h.check (kind f64) f))\n" + "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n" + "      (= (sc val) (h.check (kind string) s))\n" + "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n" + "      (= (nc val) (h.check (kind fix) n))\n" + "      (= (m val) (call.rt (sym rt_b_make_map)))\n" + "      (= (mc val) (h.check (kind map) m))\n" + "      (= (y val) (call.rt (sym rt_b_sym) sc))\n" + "      (= (yc val) (h.check (kind symbol) y))\n" + "      (ret fc sc nc mc yc)))\n" + "  (func h_tc_cold ((n val)) -> (val)\n" + "    (block entry ((n val))\n" + "      (= (c val) (h.const (i 9)))\n" + "      (ret c)))\n" + "  (func h_tc_fast ((n val)) -> (val)\n" + "    (block entry ((n val))\n" + "      (= (c b1) (h.null? n))\n" + "      (br c cold fast))\n" + "    (block fast ()\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block cold ()\n" + "      (tailcall (sym h_tc_cold) n)))\n" + "  (func h_tc_caller ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_tc_fast) n))\n" + "      (ret r)))\n" + "  (func h_tc_self ((n val)) -> (val)\n" + "    (attrs (effects div trap))\n" + "    (block entry ((n val))\n" + "      (= (c b1) (h.null? n))\n" + "      (br c done rec))\n" + "    (block rec ()\n" + "      (tailcall (sym h_tc_self) n))\n" + "    (block done ()\n" + "      (ret n)))\n" + "  (func h_tc_self_caller ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_tc_self) n))\n" + "      (ret r)))");
}

/** Assemble the shared AIR-H fixture as one module for optimization and verification. */
// local
function xaAirOptStHSrc(): unknown {
  return ("(air-module opt_h_test\n" + xaAirOptStHFlowSrc() + xaAirOptStHFoldSrc() + xaAirOptStHInlineSrc() + ")\n");
}

/** Supply AIR-L cases for allocation coalescing and integer strength reduction. */
// local
function xaAirOptStLStrengthSrc(): unknown {
  return ("  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (w0 i64) (l.val.bits fv))\n" + "      (= (w1 i64) (l.mul x (i 8)))\n" + "      (= (w2 i64) (l.add w0 w1))\n" + "      (= (w3 i64) (l.add w2 (i 0)))\n" + "      (= (fx0 val) (l.fix.word w3))\n" + "      (= (rt1 i64) (l.val.bits fx0))\n" + "      (= (rt2 val) (l.fix.word w0))\n" + "      (= (dead i64) (l.add (i 10) (i 20)))\n" + "      (= (cmp b1) (l.lt (i 3) (i 5)))\n" + "      (br cmp pt deadb))\n" + "    (block pt ()\n" + "      (jump (done fx0 rt2 rt1)))\n" + "    (block deadb ()\n" + "      (= (z i64) (l.sdiv x (i 0)))\n" + "      (ret fv fv x))\n" + "    (block done ((r0 val) (r1 val) (r2 i64))\n" + "      (ret r0 r1 r2)))\n" + "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ((a val) (b val) (c val))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) c)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((a val) (b val) (d i64) (d2 i64))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (q i64) (l.sdiv d d2))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) b)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_valbits_const ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c8 val) (h.const (i 8)))\n" + "      (= (w8 i64) (l.val.bits c8))\n" + "      (= (m i64) (l.mul x w8))\n" + "      (= (c0 val) (h.const (i 0)))\n" + "      (= (w0 i64) (l.val.bits c0))\n" + "      (= (r i64) (l.add m w0))\n" + "      (= (cn val) (h.const nil))\n" + "      (= (wn i64) (l.val.bits cn))\n" + "      (= (rn b1) (l.eq wn (i 7)))\n" + "      (br rn then_b else_b))\n" + "    (block then_b ()\n" + "      (ret r))\n" + "    (block else_b ()\n" + "      (ret x)))\n" + "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (y i32))\n" + "      (= (q8 i64) (l.udiv x (i 8)))\n" + "      (= (r8 i64) (l.urem x (i 8)))\n" + "      (= (q3 i64) (l.udiv x (i 3)))\n" + "      (= (r7 i64) (l.urem x (i 7)))\n" + "      (= (q0 i64) (l.udiv x (i 0)))\n" + "      (= (q32 i32) (l.udiv y (i 3)))\n" + "      (ret q8 r8 q3 r7 q0 q32)))\n");
}

/** Supply AIR-L cases for select/branch folding, tag extraction, and f64 forwarding. */
// local
function xaAirOptStLSelectBoxSrc(): unknown {
  return ("  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n" + "    (block entry ((a f64) (b f64) (flag b1))\n" + "      (br flag fast slow))\n" + "    (block fast ()\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block slow ()\n" + "      (= (k b1) (l.fcmp (sym olt) a b))\n" + "      (= (vt2 val) (h.const t))\n" + "      (= (vn2 val) (h.const nil))\n" + "      (= (sv val) (l.select k vt2 vn2))\n" + "      (jump (join sv)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret (i 1)))\n" + "    (block f_blk ()\n" + "      (ret (i 0))))\n" + "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n" + "    (block entry ((a f64) (b f64))\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret r0))\n" + "    (block f_blk ()\n" + "      (ret r0)))\n" + "  (func l_tag_valbits_and7 () -> (i64)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ()\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (b i64) (l.val.bits v))\n" + "      (= (tg i64) (l.and b (i 7)))\n" + "      (= (c b1) (l.eq tg (i 5)))\n" + "      (br c ok bad))\n" + "    (block ok ()\n" + "      (ret tg))\n" + "    (block bad ()\n" + "      (ret (i 0))))\n" + "  (func l_f64_box_fwd ((x f64)) -> (f64)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (= (z f64) (l.fadd y x))\n" + "      (ret z)))\n" + "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64) (k i64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type i64) p2 (i 8) k)\n" + "      (= (v2 val) (l.tag p2 (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (ret y v2)))\n");
}

/** Supply AIR-L cases for arithmetic rewrites, guarded reuse, and load barriers. */
// local
function xaAirOptStLArithGvnSrc(): unknown {
  return ("  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n" + "    (block entry ((b8 i8) (u i64))\n" + "      (= (z i64) (l.zext (type i64) b8))\n" + "      (= (s1 i64) (l.shl z (i 3)))\n" + "      (= (r1 i64) (l.sar s1 (i 3)))\n" + "      (= (s2 i64) (l.shl u (i 3)))\n" + "      (= (r2 i64) (l.sar s2 (i 3)))\n" + "      (ret r1 r2)))\n" + "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n" + "    (block entry ((x i64) (n i64) (w i32))\n" + "      (= (m i64) (l.and (i 63) n))\n" + "      (jump (shift)))\n" + "    (block shift ()\n" + "      (= (a i64) (l.shr x m))\n" + "      (= (b i32) (l.sar w m))\n" + "      (ret a b m)))\n" + "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (q2 i64) (l.sdiv x (i 2)))\n" + "      (= (r4 i64) (l.srem x (i 4)))\n" + "      (= (q3 i64) (l.sdiv x (i 3)))\n" + "      (= (r7 i64) (l.srem x (i 7)))\n" + "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n" + "      (= (wb i64) (l.val.bits fv))\n" + "      (= (tg0 i64) (l.and wb (i 7)))\n" + "      (ret q2 r4 q3 r7 q1b tg0)))\n" + "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n" + "    (block entry ((x i64))\n" + "      (= (a1 i64) (l.add x (i 8)))\n" + "      (= (a2 i64) (l.add a1 (i 16)))\n" + "      (= (b1 i64) (l.add x (i 10)))\n" + "      (= (b2 i64) (l.sub b1 (i 10)))\n" + "      (= (c1 i64) (l.add x (i 5)))\n" + "      (= (c2 i64) (l.sub c1 (i 12)))\n" + "      (= (d1 i64) (l.add x (i 2000000000)))\n" + "      (= (d2 i64) (l.add d1 (i 2000000000)))\n" + "      (ret a2 b2 c2 d2)))\n" + "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n" + "    (block entry ((x i64) (n i64))\n" + "      (= (a b1) (l.ult x n))\n" + "      (br a yes no))\n" + "    (block yes ()\n" + "      (= (yt b1) (l.ult x n))\n" + "      (br yt (out (i 1)) wrong))\n" + "    (block no ()\n" + "      (= (nt b1) (l.ult x n))\n" + "      (br nt wrong (out (i 2))))\n" + "    (block wrong () (ret (i 3)))\n" + "    (block out ((v i64)) (ret v)))\n" + "  (func l_gvn_valload ((v val)) -> (i64 i64)\n" + "    (block entry ((v val))\n" + "      (= (a i64) (l.load (type i64) v (i -5)))\n" + "      (= (b i64) (l.load (type i64) v (i -5)))\n" + "      (ret a b)))\n" + "  (func l_jt_noparam ((x i64) (z i64)) -> (i64)\n" + "    (block entry ((x i64) (z i64))\n" + "      (= (c b1) (l.eq x (i 7)))\n" + "      (br c pa j))\n" + "    (block pa ()\n" + "      (= (y i64) (l.add x (i 1)))\n" + "      (= (e b1) (l.eq z (i 9)))\n" + "      (br e out j))\n" + "    (block out () (ret y))\n" + "    (block j ()\n" + "      (= (d b1) (l.eq x (i 7)))\n" + "      (br d yes no))\n" + "    (block yes () (ret (i 1)))\n" + "    (block no () (ret (i 2))))\n" + "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n" + "    (block entry ((p ptr))\n" + "      (= (a i64) (l.load (type i64) p (i 0)))\n" + "      (l.store (type i64) p (i 0) (i 42))\n" + "      (= (b i64) (l.load (type i64) p (i 0)))\n" + "      (ret a b)))\n" + "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (a i64) (l.val.bits v))\n" + "      (br flag call_arm join))\n" + "    (block call_arm ()\n" + "      (= (w val) (call.rt (sym rt_b_cons) v v))\n" + "      (jump join))\n" + "    (block join ()\n" + "      (= (b i64) (l.val.bits v))\n" + "      (ret a b)))\n" + "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n" + "    (block entry ((v val (immutable)))\n" + "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n" + "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n" + "      (ret a b)))\n");
}

/** Supply AIR-L cases for CFG cleanup and metadata preservation across block rewrites. */
// local
function xaAirOptStLCfgSrc(): unknown {
  return ("  (func l_zext_cmp ((f b1)) -> (b1)\n" + "    (block entry ((f b1))\n" + "      (= (w i64) (l.zext (type i64) f))\n" + "      (= (p b1) (l.eq (i 1) w))\n" + "      (ret p)))\n" + "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (b0 i64) (l.val.bits v))\n" + "      (= (t0 i64) (l.and b0 (i 7)))\n" + "      (br flag single_p other_p))\n" + "    (block single_p ()\n" + "      (= (b1 i64) (l.val.bits v))\n" + "      (= (t1 i64) (l.and b1 (i 7)))\n" + "      (jump (join t1)))\n" + "    (block other_p ()\n" + "      (jump (join t0)))\n" + "    (block join ((jv i64))\n" + "      (= (b2 i64) (l.val.bits v))\n" + "      (ret jv b2)))\n" + "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n" + "    (block entry ((x val) (n i64))\n" + "      (jump (hdr x n)))\n" + "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n" + "      (= (c b1) (l.gt pn (i 0)))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (n1 i64) (l.sub pn (i 1)))\n" + "      (jump (hdr px n1)))\n" + "    (block done ()\n" + "      (ret px pn)))\n" + "  (func l_merge_chain ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (a i64) (l.add x (i 1)))\n" + "      (jump (b1 a)))\n" + "    (block b1 ((p1 i64))\n" + "      (= (b i64) (l.add p1 (i 2)))\n" + "      (jump (b2 b)))\n" + "    (block b2 ((p2 i64))\n" + "      (ret p2)))\n" + "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n" + "    (block entry ((x i64) (f b1))\n" + "      (br f hot_b cold_pre))\n" + "    (block hot_b ()\n" + "      (jump cold_dst))\n" + "    (block cold_pre ()\n" + "      (ret x))\n" + "    (block cold_dst () (attrs cold)\n" + "      (ret (i 0))))\n" + "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((x val (immutable)) (v val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_const_keep ((v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((v val))\n" + "      (= (c val) (h.const (i 0)))\n" + "      (jump (b1 c)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n" + "    (attrs (effects) (caps))\n" + "    (block entry ((x val))\n" + "      (= (k i64) (l.val.bits x))\n" + "      (jump b1))\n" + "    (block b1 ()\n" + "      (= (rx val) (h.refine x (fact fix)))\n" + "      (ret rx k)))\n" + "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((x val) (a i64) (b i64))\n" + "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n" + "      (jump (t1 a)))\n" + "    (block t1 ((p i64))\n" + "      (ret p)))\n" + "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n" + "    (attrs (effects read) (caps))\n" + "    (block entry ((x val) (base ptr))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n" + "      (ret n)))\n" + "  (func l_sc_atomic_tag ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (tag 1)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))\n" + "  (func l_sc_atomic_kind ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (kind pair)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))");
}

/** Assemble the shared AIR-L fixture as one module for optimization and verification. */
// local
function xaAirOptStLSrc(): unknown {
  return ("(air-module opt_l_test\n" + xaAirOptStLStrengthSrc() + xaAirOptStLSelectBoxSrc() + xaAirOptStLArithGvnSrc() + xaAirOptStLCfgSrc() + ")\n");
}

/** Optimize the capability-rejected caller for the inlining check, or return nil on error. */
// local
function xaAirOptStCapRejFn(): unknown {
  const capSrc = ("(air-module cap_rej_test\n" + "  (func cap_callee ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func cap_caller ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym cap_callee) a))\n" + "      (ret r))))\n");
  const capP = xaAirParseStr(capSrc);
  const capO = (al_truthy(xaAirErrP(capP)) ? capP : xaAirOptHMod(tail(capP)));
  const fnCapRej = (al_truthy(xaAirErrP(capO)) ? null : xaAirOptStFindFn(tail(capO), "cap_caller"));
  return fnCapRej;
}

/** Capture the verifier result and optimized caller for the unprivileged effect check. */
// local
function xaAirOptStUnprivEffResults(): unknown {
  const effSrc = ("(air-module unpriv_eff_test\n" + "  (func f ((a val) (b val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n" + "      (ret p))))\n");
  const effP = xaAirParseStr(effSrc);
  const effO = (al_truthy(xaAirErrP(effP)) ? effP : xaAirOptLMod(tail(effP)));
  const effV = (al_truthy(xaAirErrP(effO)) ? [null, null] : xaAirVerifyMod(tail(effO)));
  const fnEffUnpriv = (al_truthy(xaAirErrP(effO)) ? null : xaAirOptStFindFn(tail(effO), "f"));
  return cons(effV, fnEffUnpriv);
}

/** Check optimizer primitives and AIR-H facts, folding, and catch isolation in suite order. */
// local
function xaAirOptStHChecks(hver: unknown, fnHf: unknown, fxInst: unknown, consInst: unknown, vecInst: unknown, fnHn: unknown, fnHc: unknown, fnHk: unknown, fnCl: unknown, clHndChkKept: unknown, fnVs: unknown, refinedFlist: unknown, fnEq: unknown, eqInsts: unknown): unknown {
  return [
    xaAirOptStCheck(xaAirOptStDceVectorP(), "dce-vector-reuse"),
    xaAirOptStCheck(xaAirOptStOpShortcutsP(), "op-shortcuts-match-metadata"),
    xaAirOptStCheck(xaAirOptStGvnPrecomputedComplementP(), "h-gvn-precomputed-complement"),
    xaAirOptStCheck(xaAirOptStFdChainP(), "l-fuse-diamond-chain"),
    xaAirOptStCheck(al_bool((!(head(hver) === null))), "h-verify"),
    xaAirOptStCheck((al_bool((!(fnHf === null))) && al_bool((xaAirOptStCountOp(fnHf, "h.check") === 0n))), "h-check-elided"),
    xaAirOptStCheck((al_bool((!(fnHf === null))) && al_bool((al_len(xaAirFnBlocks(fnHf)) === 3n))), "h-dead-blk-pruned"),
    xaAirOptStCheck(((!(fxInst === null)) ? xaAirVHasFactP(xaAirInstFacts(fxInst), "fix") : null), "h-fact-fix"),
    xaAirOptStCheck(((!(consInst === null)) ? xaAirOptListHasEqP(xaAirInstFacts(consInst), ["kind", "pair"]) : null), "h-fact-pair"),
    xaAirOptStCheck(((!(vecInst === null)) ? xaAirOptListHasEqP(xaAirInstFacts(vecInst), ["kind", "vec"]) : null), "h-fact-vec"),
    xaAirOptStCheck((al_bool((!(fnHn === null))) && al_bool((xaAirOptStCountOp(fnHn, "h.check") === 1n))), "h-no-hoist-refine"),
    xaAirOptStCheck(((!(fnHc === null)) ? xaAirOptStHasConstIP(fnHc, -1152921504606846976n) : null), "h-fx-wrap-fold"),
    xaAirOptStCheck((al_bool((!(fnHc === null))) && al_bool((xaAirOptStCountOp(fnHc, "h.add") === 1n))), "h-bigint-kept"),
    xaAirOptStCheck((al_bool((!(fnHc === null))) && al_bool((al_len(xaAirFnBlocks(fnHc)) === 2n))), "h-br-folded"),
    xaAirOptStCheck((al_bool((!(fnHk === null))) && al_bool((al_len(xaAirFnBlocks(fnHk)) === 3n))), "h-catch-kept"),
    xaAirOptStCheck((
      (!(fnCl === null))
        ? (al_truthy(clHndChkKept) ? al_bool((xaAirOptStCountOp(fnCl, "h.check") === 2n)) : null)
        : null
    ), "h-catch-no-leak"),
    xaAirOptStCheck((
      (!(fnVs === null))
        ? (
          (xaAirOptStCountOp(fnVs, "h.is") === 1n)
            ? (
              (xaAirOptHFactsDisjointP([["kind", "vec"]], "raw-f64-struct") === null)
                ? (
                  al_truthy(xaAirOptHFactsSatisfyP([["kind", "raw-f64-struct"]], "vec"))
                    ? (
                      al_truthy(xaAirOptHFactsSatisfyP(refinedFlist, "raw-f64-struct"))
                        ? xaAirOptHFactsDisjointP(refinedFlist, "raw-i64-struct")
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    ), "h-vec-subkind-sym"),
    xaAirOptStCheck((
      (!(fnEq === null))
        ? (
          (!(eqInsts === null))
            ? (
              (xaAirOptStCountOp(fnEq, "h.eq") === 2n)
                ? xaAirOptStAllHeqTrueP(eqInsts, 0n, al_len(eqInsts))
                : null
            )
            : null
        )
        : null
    ), "h-eq-t-sym-fold")
  ];
}

/** Check AIR-L strength reduction, allocation batching, and select rewrites in suite order. */
// local
function xaAirOptStLStrengthChecks(lver: unknown, fnLs: unknown, fnLc: unknown, fnLb: unknown, fnLvc: unknown, shlLvc: unknown, fnLms: unknown, fnSum2: unknown, fnLud: unknown, fnCbr: unknown, fnCbk: unknown): unknown {
  return [
    xaAirOptStCheck(al_bool((!(head(lver) === null))), "l-verify"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.mul") === 0n))), "l-sr-mul-to-shl"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.shl") === 1n))), "l-sr-shl-emitted"),
    xaAirOptStCheck((
      al_bool((!(fnLs === null))) &&
      al_bool((xaAirOptStCountAttr(fnLs, "l.fix.word", "tag0", true) === 1n))
    ), "l-tag0-fixword"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.val.bits") === 1n))), "l-roundtrip-valbits"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.fix.word") === 1n))), "l-roundtrip-fixword"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((al_len(xaAirFnBlocks(fnLs)) === 1n))), "l-jump-thread-prune"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool(((xaAirFnEffects(fnLs) & 32n) === 0n))), "l-fix-effects"),
    xaAirOptStCheck((
      al_bool((!(fnLc === null))) &&
      al_bool((xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-total", 48n) === 1n))
    ), "l-coalesce-leader"),
    xaAirOptStCheck((
      al_bool((!(fnLc === null))) &&
      al_bool((xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-member", true) === 1n))
    ), "l-coalesce-member"),
    xaAirOptStCheck((
      al_bool((!(fnLb === null))) &&
      al_bool((xaAirOptStCountAttr(fnLb, "l.alloc", "alloc-batch-member", true) === 0n))
    ), "l-coalesce-barrier"),
    xaAirOptStCheck((
      al_bool((!(fnLvc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLvc, "l.val.bits") === 0n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLvc, "l.mul") === 0n)) &&
          al_bool((xaAirOptStCountOp(fnLvc, "l.add") === 0n))
        )
      )
    ), "l-valbits-const-fold"),
    xaAirOptStCheck((al_bool((!(shlLvc === null))) && al_equal(nth(1n, xaAirInstArgs(shlLvc)), [sym("imm-i"), 6n])), "l-valbits-const-shl6"),
    xaAirOptStCheck((
      al_bool((!(fnLms === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLms, "l.and") === 1n)) &&
        (
          al_equal(nth(1n, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.shr"))), [sym("var"), "n"]) &&
          al_equal(nth(1n, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.sar"))), [sym("var"), "n"])
        )
      )
    ), "l-bypass-mod64-shift-count-only"),
    xaAirOptStCheck((al_bool((!(fnLvc === null))) && al_bool((al_len(xaAirFnBlocks(fnLvc)) === 1n))), "l-valbits-nil-prune"),
    xaAirOptStCheck((al_bool((!(fnSum2 === null))) && al_bool((xaAirOptStCountOp(fnSum2, "l.val.bits") === 2n))), "e2e-sum2-const-valbits"),
    xaAirOptStCheck((
      al_bool((!(fnLud === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLud, "l.udiv") === 2n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLud, "l.urem") === 0n)) &&
          (
            al_bool((xaAirOptStCountOp(fnLud, "l.umulh") === 2n)) &&
            al_bool((xaAirOptStCountOp(fnLud, "l.and") === 1n))
          )
        )
      )
    ), "l-udivrem-sr"),
    xaAirOptStCheck((
      al_bool((!(fnCbr === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnCbr, "l.select") === 0n)) &&
        al_bool((xaAirOptStCountOp(fnCbr, "l.val.bits") === 0n))
      )
    ), "l-cbr-select-elim"),
    xaAirOptStCheck((al_bool((!(fnCbk === null))) && al_bool((xaAirOptStCountOp(fnCbk, "l.select") === 1n))), "l-cbr-keep-multi-use")
  ];
}

/** Check which AIR-H calls inline and which checks survive propagation in suite order. */
// local
function xaAirOptStHInlineChecks(fnInlc: unknown, fnInlrj: unknown, fnFxshr: unknown, fnInls: unknown, fnInlio: unknown, fnCapRej: unknown, fnRtf: unknown, fnTcc: unknown, fnTcs: unknown): unknown {
  return [
    xaAirOptStCheck(xaAirOptStCallSpecializationP(), "h-known-call-specialization"),
    xaAirOptStCheck((al_bool((!(fnTcc === null))) && al_bool((xaAirOptStCountCallee(fnTcc, "h_tc_fast") === 0n))), "h-inline-cold-tailcall-helper"),
    xaAirOptStCheck((al_bool((!(fnTcs === null))) && al_bool((xaAirOptStCountCallee(fnTcs, "h_tc_self") >= 1n))), "h-inline-no-self-tailcall"),
    xaAirOptStCheck((
      al_bool((!(fnInlc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnInlc, "call") === 1n)) &&
        (
          al_bool((al_len(xaAirFnBlocks(fnInlc)) >= 5n)) &&
          al_bool((xaAirOptStCountOp(fnInlc, "h.fx.add") === 1n))
        )
      )
    ), "h-inline-leaf-multiblk"),
    xaAirOptStCheck((
      al_truthy(fnInlrj)
        ? (
          al_bool((xaAirOptStCountOp(fnInlrj, "call") === 1n)) &&
          al_equal(xaAirVOpArg1(head(xaAirInstArgs(xaAirOptStFindInst(fnInlrj, "call")))), "h_inl_loop")
        )
        : null
    ), "h-inline-reject-loop-accept-mv"),
    xaAirOptStCheck((al_bool((!(fnFxshr === null))) && al_bool((xaAirOptStCountOp(fnFxshr, "h.check") === 1n))), "h-fxshr-add-fix"),
    xaAirOptStCheck((al_bool((!(fnInls === null))) && al_bool((xaAirOptStCountOp(fnInls, "call") === 1n))), "h-inline-no-self"),
    xaAirOptStCheck((al_bool((!(fnInlio === null))) && al_bool((xaAirOptStCountOp(fnInlio, "call") === 0n))), "h-inline-caps-ok"),
    xaAirOptStCheck((al_bool((!(fnCapRej === null))) && al_bool((xaAirOptStCountOp(fnCapRej, "call") === 1n))), "h-inline-caps-reject"),
    xaAirOptStCheck((al_bool((!(fnRtf === null))) && al_bool((xaAirOptStCountOp(fnRtf, "h.check") === 0n))), "h-rt-proven-facts")
  ];
}

/** Check AIR-L numeric and tagged-value rewrites in suite order. */
// local
function xaAirOptStLNumericChecks(fnLtg: unknown, fnLff: unknown, fnLfb: unknown, fnLss: unknown, fnLsd: unknown, fnLas: unknown, fnLtc: unknown): unknown {
  return [
    xaAirOptStCheck((
      al_bool((!(fnLtg === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLtg, "l.and") === 0n)) &&
        al_bool((al_len(xaAirFnBlocks(fnLtg)) === 1n))
      )
    ), "l-tag-valbits-and7"),
    xaAirOptStCheck((al_bool((!(fnLff === null))) && al_bool((xaAirOptStCountOp(fnLff, "l.load") === 0n))), "l-f64-box-fwd"),
    xaAirOptStCheck((al_bool((!(fnLfb === null))) && al_bool((xaAirOptStCountOp(fnLfb, "l.load") === 1n))), "l-f64-box-barrier"),
    xaAirOptStCheck((
      al_bool((!(fnLss === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLss, "l.sar") === 1n)) &&
        al_bool((xaAirOptStCountOp(fnLss, "l.shl") === 1n))
      )
    ), "l-sar-shl-61"),
    xaAirOptStCheck((
      al_bool((!(fnLsd === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLsd, "l.sdiv") === 0n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLsd, "l.srem") === 0n)) &&
          (
            al_bool((xaAirOptStCountOp(fnLsd, "l.mulh") === 3n)) &&
            al_bool((xaAirOptStCountOp(fnLsd, "l.and") === 0n))
          )
        )
      )
    ), "l-sdivrem-sr-tag0"),
    xaAirOptStCheck((
      al_bool((!(fnLas === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLas, "l.add") === 3n)) &&
        al_bool((xaAirOptStCountOp(fnLas, "l.sub") === 1n))
      )
    ), "l-add-sub-reassoc"),
    xaAirOptStCheck((
      al_bool((!(fnLtc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLtc, "l.val.bits") === 1n)) &&
        al_bool((xaAirOptStCountOp(fnLtc, "l.and") === 1n))
      )
    ), "l-tag-cse-at-join")
  ];
}

/** Check value numbering, edge facts, and jump threading across both IR levels in suite order. */
// local
function xaAirOptStEdgeChecks(fnGvh: unknown, fnGvf: unknown, fnGvg: unknown, fnGvs: unknown, fnGva: unknown, fnGvi: unknown, fnJtj: unknown, fnJtloop: unknown, fnCcc: unknown, fnEqf: unknown, fnGvv: unknown, fnJtl: unknown, fnCrt: unknown): unknown {
  return [
    xaAirOptStCheck((al_truthy(fnGvh) ? al_bool((xaAirOptStCountOp(fnGvh, "h.car") === 1n)) : null), "h-gvn-diamond"),
    xaAirOptStCheck((
      al_truthy(fnGvf)
        ? (
          al_bool((xaAirOptStCountOp(fnGvf, "h.is") === 1n)) &&
          al_bool((xaAirOptStCountOp(fnGvf, "h.eq") === 1n))
        )
        : null
    ), "h-gvn-false-edge"),
    xaAirOptStCheck((
      al_truthy(fnGvg)
        ? (
          al_bool((xaAirOptStCountOp(fnGvg, "l.ult") === 1n)) &&
          al_bool(((xaAirFnBlkidx(fnGvg).get("wrong") ?? null) === null))
        )
        : null
    ), "l-gvn-both-bounds-edges"),
    xaAirOptStCheck((al_truthy(fnGvs) ? al_bool((xaAirOptStCountOp(fnGvs, "l.load") === 2n)) : null), "l-gvn-mutable-load"),
    xaAirOptStCheck((al_truthy(fnGva) ? al_bool((xaAirOptStCountOp(fnGva, "l.val.bits") === 2n)) : null), "l-gvn-safepoint-arm"),
    xaAirOptStCheck((al_truthy(fnGvi) ? al_bool((xaAirOptStCountOp(fnGvi, "l.load.imm") === 1n)) : null), "l-gvn-immutable-load"),
    xaAirOptStCheck((
      al_truthy(xaAirOptStFalseEdgeBypassedP(fnJtj, "entry", "notp", "empty"))
        ? al_bool((xaAirOptStCountOp(fnJtj, "h.null?") === 1n))
        : null
    ), "h-jt-decided-nil-edge"),
    xaAirOptStCheck((al_truthy(fnJtloop) ? al_equal(xaAirOptStJumpTarget(fnJtloop, "body"), "head") : null), "h-jt-unannotated-loop"),
    xaAirOptStCheck((al_truthy(fnCcc) ? al_bool((xaAirOptStCountAttr(fnCcc, "h.car", "k0", "pair") === 1n)) : null), "h-cdr-non-nil-pair-src"),
    xaAirOptStCheck((al_truthy(fnEqf) ? al_bool((xaAirOptStCountAttr(fnEqf, "h.car", "k0", "pair") === 1n)) : null), "h-eq-edge-shares-facts"),
    xaAirOptStCheck((al_truthy(fnGvv) ? al_bool((xaAirOptStCountOp(fnGvv, "l.load") === 1n)) : null), "l-gvn-val-base-load"),
    xaAirOptStCheck((
      al_truthy(fnJtl)
        ? (
          al_bool(((xaAirFnBlkidx(fnJtl).get("j") ?? null) === null)) &&
          al_bool((xaAirOptStCountOp(fnJtl, "l.eq") === 2n))
        )
        : null
    ), "l-jt-paramless-join"),
    xaAirOptStCheck((al_truthy(fnCrt) ? al_bool((xaAirOptStCountOp(fnCrt, "h.cdr") === 1n)) : null), "h-caret-ssa-names"),
    xaAirOptStCheck(xaAirOptStJtBigintP(), "jt-bigint-words"),
    xaAirOptStCheck(xaAirOptStJtFixWordP(), "jt-fix-word-masks"),
    xaAirOptStCheck(xaAirOptStJtNarrowP(), "jt-narrow-int-no-fold"),
    xaAirOptStCheck(xaAirOptStJtWideJoinP(), "jt-wide-join-region-walk"),
    xaAirOptStCheck(xaAirOptStJtMergeUseP(), "jt-merge-use-not-threaded"),
    xaAirOptStCheck(xaAirOptStRefoldE2eP(), "h-refold-single-pred-kind"),
    xaAirOptStCheck(xaAirOptStJtEntryOtherP(), "jt-entry-other-not-threaded"),
    xaAirOptStCheck(xaAirOptStRefoldCascadeP(), "h-refold-cascade-fixpoint"),
    xaAirOptStCheck(xaAirOptStRefoldRepeatP(), "h-refold-repeat-after-cfold"),
    xaAirOptStCheck(xaAirOptStFactsDeadEdgeP(), "h-facts-dead-edge-joins")
  ];
}

/** Check AIR-L block simplification and the diamond fusion safety gates in suite order. */
// local
function xaAirOptStCfgChecks(fnZb: unknown, fnInvp: unknown, fnMch: unknown, fnMcs: unknown, lenofLd: unknown): unknown {
  return [
    xaAirOptStCheck((
      al_truthy(fnZb)
        ? (
          al_bool((xaAirOptStCountOp(fnZb, "l.zext") === 0n)) &&
          al_bool((xaAirOptStCountOp(fnZb, "l.eq") === 0n))
        )
        : null
    ), "l-zext-b1-cmp"),
    xaAirOptStCheck((
      al_truthy(fnInvp)
        ? al_bool((xaListLen(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(fnInvp), 1n))) === 1n))
        : null
    ), "l-inv-bparam-elim"),
    xaAirOptStCheck((al_truthy(fnMch) ? al_bool((al_len(xaAirFnBlocks(fnMch)) === 1n)) : null), "l-merge-chain-1blk"),
    xaAirOptStCheck((
      al_truthy(fnMcs)
        ? al_bool((!((xaAirFnBlkidx(fnMcs).get("cold_dst") ?? null) === null)))
        : null
    ), "l-merge-cold-kept"),
    xaAirOptStCheck((al_truthy(lenofLd) ? xaAirOptListHasEqP(xaAirInstFacts(lenofLd), ["len-of", "x"]) : null), "l-sc-lenof-renamed"),
    xaAirOptStCheck(xaAirOptStLongChainP(), "l-sc-chain68"),
    xaAirOptStCheck(xaAirOptStW8OptP(), "w8-h-jt-pre-nan-l-fuse-dia"),
    xaAirOptStCheck(xaAirOptStW8FdGatesP(), "w8-l-fuse-dia-safety-gates")
  ];
}

/** Check end-to-end verification and optimizer boundary cases in suite order. */
// local
function xaAirOptStE2eChecks(e2eHv: unknown, e2eLv: unknown, effResults: unknown): unknown {
  const effV = head(effResults);
  const fnEffUnpriv = tail(effResults);
  return [
    xaAirOptStCheck(al_bool((!(head(e2eHv) === null))), "e2e-h-verify"),
    xaAirOptStCheck(al_bool((!(head(e2eLv) === null))), "e2e-l-verify"),
    xaAirOptStCheck((
      al_bool((!(head(effV) === null))) &&
      (al_bool((!(fnEffUnpriv === null))) && al_bool((xaAirFnEffects(fnEffUnpriv) === 127n)))
    ), "l-unpriv-callrt-no-eff-forge"),
    xaAirOptStCheck((() => {
      const er = xaAirOptBlksRpoOpt([], null, null);
      return (al_bool((head(er) === null)) && al_bool((xaAirOptRnCount(tail(er)) === 0n)));
    })(), "rpo-empty-blocks"),
    xaAirOptStCheck(xaAirOptStHcaseKeptP(), "h-l-hcase-targets-kept")
  ];
}

/** Check that known runtime returns lose their guards without misclassifying byte strings or wide integers. */
// local
function xaAirOptStFfiFactsP(): unknown {
  const p = xaAirParseStr(("(air-module ffi_facts (func f ((p val) (q val) (n val)) -> (val val val val) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((p val) (q val) (n val)) " + "(= (a val) (call.rt (sym rt_b_bytes_find_json_special) p q n)) (= (aa val) (h.check (kind fix) a)) " + "(= (b val) (call.rt (sym rt_ffi_read_u8) p q)) (= (bb val) (h.check (kind fix) b)) " + "(= (c val) (call.rt (sym rt_ffi_memcpy) p q n)) (= (cc val) (h.check (kind fix) c)) " + "(= (d val) (call.rt (sym rt_b_bytes_byte) n)) (= (dd val) (h.check (kind string) d)) " + "(ret aa bb cc dd))))"));
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptHMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? (
        al_bool((xaAirOptStCountOp(fn, "h.check") === 0n)) &&
        (
          al_equal(xaAirOptHRtProvenFact("rt_b_bytes_byte"), ["kind", "string"]) &&
          (
            al_bool((xaAirOptHRtProvenFact("rt_ffi_read_i64") === null)) &&
            (
              al_bool((xaAirOptHRtProvenFact("rt_ffi_ptr_add") === null)) &&
              (
                al_bool((xaAirOptHRtProvenFact("rt_ffi_read_cstr") === null)) &&
                (
                  al_bool((xaAirOptHRtProvenFact("rt_b_bytes_i64_at") === null)) &&
                  al_bool((xaAirOptHRtProvenFact("rt_b_bytes_u64_at") === null))
                )
              )
            )
          )
        )
      )
      : null
  );
}

/** Test tag-mask and comparison elimination through bitwise operations and dynamic left shifts. */
// local
function xaAirOptStFfiTag0P(): unknown {
  const p = xaAirParseStr(("(air-module tag0_bits (func f ((x i64) (y i64)) -> (i64) (block entry ((x i64) (y i64)) " + "(= (a i64) (l.shl x (i 3))) (= (b i64) (l.shl y (i 4))) " + "(= (c i64) (l.or a b)) (= (d i64) (l.xor c b)) " + "(= (e i64) (l.and d y)) (= (f0 i64) (l.mul e x)) (= (g i64) (l.shl f0 y)) " + "(= (mask i64) (l.and g (i 7))) (= (ok b1) (l.eq mask (i 0))) " + "(br ok good bad)) (block good () (ret g)) (block bad () (ret y))))"));
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? (
        al_bool((xaAirOptStCountOp(fn, "l.and") === 1n)) &&
        al_bool((xaAirOptStCountOp(fn, "l.eq") === 0n))
      )
      : null
  );
}

/** Run the same guard diamond with or without an intervening effect on one arm. */
// local
function xaAirOptStFfiSandboxP(cmp: unknown, arm: unknown, loads: unknown): unknown {
  const p = xaAirParseStr(("(air-module sb_guard " + (al_truthy(stringEqAt(arm, 0n, "(l.tc.store")) ? "(attrs privileged) " : "") + "(func f ((x i64) (flag b1) (ptr0 ptr)) -> (i64) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((x i64) (flag b1) (ptr0 ptr)) " + "(= (sb i64) (l.tc.load (type i64) (sym sandbox))) (= (s b1) (l.eq sb (i 2))) (br s cold fast)) " + "(block fast () (= (p b1) (" + cmp + " x (i 0))) (br p split cold)) " + "(block split () (br flag dirty clean)) (block dirty () " + arm + " (jump join)) " + "(block clean () (jump join)) (block join () " + "(= (p2 b1) (" + cmp + " x (i 0))) (br p2 check cold)) " + "(block check () (= (sb2 i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (s2 b1) (l.eq sb2 (i 2))) (br s2 cold done)) " + "(block cold () (ret (i 0))) (block done () (ret (i 1)))))"));
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? (
        (xaAirOptStCountOp(fn, "l.tc.load") === loads)
          ? (
            (xaAirOptStCountOp(fn, "l.eq") === loads)
              ? (
                ((loads === 2n) || (xaAirOptStCountOp(fn, cmp) === 1n))
                  ? head(xaAirVerifyModOpts(tail(r), true))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** A catch handler and a loop header reached after a call both need a fresh sandbox read. */
// local
function xaAirOptStFfiSandboxAbnormalP(): unknown {
  const p = xaAirParseStr(("(air-module sb_paths " + "(func catches () -> (i64) (attrs (effects read write alloc move hp trap div sync)) " + "(block entry () (= (s i64) (l.tc.load (type i64) (sym sandbox))) " + "(h.catch.enter (blk handler0)) (call.rt (sym rt_sandbox_tick)) (h.catch.exit) (ret s)) " + "(block handler0 ((err val)) (attrs handler) " + "(= (s2 i64) (l.tc.load (type i64) (sym sandbox))) (ret s2))) " + "(func loops ((again b1)) -> (i64) (attrs (effects read write alloc move hp trap div sync)) " + "(block entry ((again b1)) (= (s i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (c b1) (l.eq s (i 2))) (br c cold loop)) " + "(block loop () (= (s2 i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (d b1) (l.eq s2 (i 2))) (br d cold go)) " + "(block go () (br again back done)) (block back () (call.rt (sym rt_sandbox_tick)) (jump loop)) " + "(block cold () (ret (i 2))) (block done () (ret (i 0)))))"));
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const h = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "catches"));
  const l = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "loops"));
  return (
    al_truthy(h)
      ? (
        al_truthy(l)
          ? (
            al_bool((xaAirOptStCountOp(h, "l.tc.load") === 2n)) &&
            al_bool((xaAirOptStCountOp(l, "l.tc.load") === 2n))
          )
          : null
      )
      : null
  );
}

/** Only the canonical one-slot access can share the sandbox key, never an explicit base or another slot/type. */
// local
function xaAirOptStFfiSandboxKeyP(): unknown {
  return (
    al_truthy(xaAirOptGvnSandboxKey([[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], null))
      ? (
        al_bool((xaAirOptGvnSandboxKey(
          [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"], [sym("var"), "p"]],
          null
        ) === null)) &&
        (
          al_bool((xaAirOptGvnSandboxKey([[sym("imm-type"), "i32"], [sym("imm-sym"), "sandbox"]], null) === null)) &&
          al_bool((xaAirOptGvnSandboxKey([[sym("imm-type"), "i64"], [sym("imm-sym"), "fuel"]], null) === null))
        )
      )
      : null
  );
}

/** Check full result binding for valid calls and defensive rejection of malformed guard/arity shapes. */
// local
function xaAirOptStMvInlineP(rets: unknown, dests: unknown, guard: unknown, calls: unknown): unknown {
  const p = xaAirParseStr(("(air-module mv_inline (func callee ((c b1) (a val) (b val) (v val)) -> (" + rets + ") " + "(block entry ((c b1) (a val) (b val) (v val)) (br c lhs rhs)) " + "(block lhs () (ret a b" + (al_equal(rets, "val val") ? "" : " v") + ")) " + "(block rhs () (ret b a" + (al_equal(rets, "val val") ? "" : " a") + "))) " + "(func caller ((c b1) (a val) (b val) (v val)) -> (val val) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((c b1) (a val) (b val) (v val)) " + "(= (" + dests + ") (call (sym callee) c a b v) " + guard + ") (ret r s))))"));
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptHMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "caller"));
  return (
    al_truthy(fn)
      ? (
        (xaAirOptStCountOp(fn, "call") === calls)
          ? ((calls === 1n) ? true : head(xaAirVerifyMod(tail(r))))
          : null
      )
      : null
  );
}

/**
 * Verify AIR-H inliner refuses to inline an `!ffi` callee into a pure (`caps == 0`) caller, while inlining it
 * into an `!ffi` caller (cap-subset soundness + real `(cap ffi)` call.rt acceptance).
 */
// local
function xaAirOptStFfiCapIsolatedP(): unknown {
  const src = ("(air-module t (attrs)\n" + "  (func f_leaf ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps ffi))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call.rt (sym rt_ffi_find_json_special) p lo hi) (cap ffi))\n" + "      (ret r)))\n" + "  (func pure_caller ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call (sym f_leaf) p lo hi))\n" + "      (ret r)))\n" + "  (func ffi_caller ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps ffi))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call (sym f_leaf) p lo hi))\n" + "      (ret r))))\n");
  const p = xaAirParseStr(src);
  const m = (al_truthy(xaAirErrP(p)) ? null : xaAirOptHInlineMod(tail(p)));
  const fp = ((m === null) ? null : xaAirOptStFindFn(m, "pure_caller"));
  const ff = ((m === null) ? null : xaAirOptStFindFn(m, "ffi_caller"));
  return (
    al_truthy(fp)
      ? (
        al_truthy(ff)
          ? (
            al_bool((xaAirOptStCountOp(fp, "call") === 1n)) &&
            (
              al_bool((xaAirOptStCountOp(ff, "call") === 0n)) &&
              al_bool((xaAirOptStCountOp(ff, "call.rt") === 1n))
            )
          )
          : null
      )
      : null
  );
}

/**
 * Backtrace-frame regression: `xa-air-opt-h-inline-mod` (the default, JIT, AArch64 and ACR pipelines) keeps a callee
 * whose non-tail direct call keeps its frame live (`kf_wrap` stays called, so `kf_wrap` shows in backtraces raised
 * under `kf_slow`), still splices a tailcall-only fast path (`kf_tc`), while the x86-64 `-O2` M4b path inlines both.
 */
// local
function xaAirOptStKeepFramesP(): unknown {
  const src = ("(air-module kf " + "(func kf_slow ((x val)) -> (val) (attrs noinline) (block entry ((x val)) (ret x))) " + "(func kf_wrap ((x val)) -> (val) (block entry ((x val)) " + "(= (r val) (call (sym kf_slow) x)) (= (c val) (h.cons x r)) (ret c))) " + "(func kf_tc ((x val)) -> (val) (block entry ((x val)) (= (n b1) (h.null? x)) (br n fast cold)) " + "(block fast () (ret x)) (block cold () (tailcall (sym kf_slow) x))) " + "(func kf_caller ((x val)) -> (val val) (attrs (effects read write alloc move hp trap div)) " + "(block entry ((x val)) (= (a val) (call (sym kf_wrap) x)) (= (b val) (call (sym kf_tc) x)) (ret a b))))");
  const p = xaAirParseStr(src);
  const m1 = (al_truthy(xaAirErrP(p)) ? null : xaAirOptHInlineMod(tail(p)));
  const f1 = ((m1 === null) ? null : xaAirOptStFindFn(m1, "kf_caller"));
  const fs2 = (
    al_truthy(xaAirErrP(p))
      ? null
      : xaAirOptHInlineM4bFns(
        xaAirModFuncs(tail(p)),
        xaAirOptHInlineBuildDataKinds(xaAirModData(tail(p)), new Map())
      )
  );
  const f2 = xaAirOptStFindFnLoop(fs2, "kf_caller");
  return (
    al_truthy(f1)
      ? (
        al_truthy(f2)
          ? (
            al_bool((xaAirOptStCountCallee(f1, "kf_wrap") === 1n)) &&
            (
              al_bool((xaAirOptStCountCallee(f1, "kf_tc") === 0n)) &&
              (
                al_bool((xaAirOptStCountCallee(f2, "kf_wrap") === 0n)) &&
                al_bool((xaAirOptStCountCallee(f2, "kf_tc") === 0n))
              )
            )
          )
          : null
      )
      : null
  );
}

/**
 * W8A regression: `xa-air-opt-h-fn-slot-fix-build` proves every slot fix for a mv helper whose only `ret`
 * returns fixnum-fitting `imm-i` operands (soundness positive); a mixed-ret helper where one slot returns
 * `nil` leaves that slot unproven (soundness negative).
 */
// local
function xaAirOptStW8aFnFixMapP(): unknown {
  const src = ("(air-module w8a_fix " + "(func mv_fix ((x i64)) -> (val val) " + "(block entry ((x i64)) (ret (i 1) (i 2)))) " + "(func mv_mix ((x i64)) -> (val val) " + "(block entry ((x i64)) (= (c b1) (l.eq x (i 0))) (br c t0 f0)) " + "(block t0 () (ret (i 3) (i 4))) " + "(block f0 () (ret (i 5) nil))))");
  const p = xaAirParseStr(src);
  const mod = (al_truthy(xaAirErrP(p)) ? null : tail(p));
  const funcs = ((mod === null) ? null : xaAirModFuncs(mod));
  const fm = ((funcs === null) ? new Map() : xaAirOptHFnSlotFixBuild(funcs));
  const fixBs = (fm.get("mv_fix") ?? null);
  const mixBs = (fm.get("mv_mix") ?? null);
  const csrc = ("(air-module w8a_chain " + "(func f0 ((x i64)) -> (val val) (block e ((x i64)) (= (c b1) (l.eq x (i 0))) (br c t0 f0b)) (block t0 () (ret (i 1) (i 2))) (block f0b () (tailcall (sym f1) x))) " + "(func f1 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f2) x))) " + "(func f2 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f3) x))) " + "(func f3 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f4) x))) " + "(func f4 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f5) x))) " + "(func f5 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f6) x))) " + "(func f6 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f7) x))) " + "(func f7 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f8) x))) " + "(func f8 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f9) x))) " + "(func f9 ((x i64)) -> (val val) (block e ((x i64)) (ret (i 1) nil))))");
  const cp = xaAirParseStr(csrc);
  const cfm = (al_truthy(xaAirErrP(cp)) ? null : xaAirOptHFnSlotFixBuild(xaAirModFuncs(tail(cp))));
  const f0Bs = ((cfm === null) ? [true, true] : (cfm.get("f0") ?? null));
  return (
    al_bool((!(fixBs === null))) &&
    (
      al_bool((!(mixBs === null))) &&
      (
        al_equal(fixBs, [true, true]) &&
        (
          al_equal(mixBs, [true, null]) &&
          (al_bool((f0Bs === null)) || al_bool((!(al_truthy(nth(1n, f0Bs))))))
        )
      )
    )
  );
}

/** W8A regression: `xa-air-opt-l-sbpos-init-fix-v-params` seeds entry fix-v from (facts fix) params. */
// local
function xaAirOptStW8aInitFixVP(): unknown {
  const m = xaAirOptLSbposInitFixVParams(
    [["p", sym("i64"), ["fix"]], ["q", sym("i64")], ["r", sym("val"), ["kind", "vec"]]],
    new Map()
  );
  return (al_bool((al_len(m) === 1n)) && al_bool(m.has("p")));
}

/**
 * W8A regression: new FFI builtins (`rt_ffi_scan_copy_json_str`, `rt_ffi_parse_i64_to`,
 * `rt_ffi_parse_f64_to`) propagate nz facts on their pointer slots (slots 0 and 3).
 */
// local
function xaAirOptStW8aRtNzArgsP(): unknown {
  const args = [
    [sym("imm-sym"), "rt_ffi_scan_copy_json_str"],
    [sym("var"), "p"],
    [sym("var"), "i"],
    [sym("var"), "n"],
    [sym("var"), "dst"],
    [sym("var"), "cap"],
    [sym("var"), "pos"]
  ];
  const m = xaAirOptLSbposRtNzArgs("rt_ffi_scan_copy_json_str", args, new Map(), new Map());
  const args2 = [
    [sym("imm-sym"), "rt_ffi_parse_i64_to"],
    [sym("var"), "src"],
    [sym("var"), "i"],
    [sym("var"), "n"],
    [sym("var"), "out"],
    [sym("var"), "neg"]
  ];
  const m2 = xaAirOptLSbposRtNzArgs("rt_ffi_parse_i64_to", args2, new Map(), new Map());
  const args3 = [
    [sym("imm-sym"), "rt_ffi_parse_f64_to"],
    [sym("var"), "src"],
    [sym("var"), "i"],
    [sym("var"), "n"],
    [sym("var"), "out"],
    [sym("var"), "neg"]
  ];
  const m3 = xaAirOptLSbposRtNzArgs("rt_ffi_parse_f64_to", args3, new Map(), new Map());
  return (
    al_bool(m.has("p")) &&
    (
      al_bool(m.has("dst")) &&
      (
        al_bool((al_len(m) === 2n)) &&
        (
          al_bool(m2.has("src")) &&
          (
            al_bool(m2.has("out")) &&
            (
              al_bool((al_len(m2) === 2n)) &&
              (al_bool(m3.has("src")) && (al_bool(m3.has("out")) && al_bool((al_len(m3) === 2n))))
            )
          )
        )
      )
    )
  );
}

/**
 * W8A regression: the `l.gt > 0` guard on a `(p i64)` param with `(facts fix)` folds to a b1 constant after
 * a gated FFI runtime call, because init-fix-v is now seeded from parameter facts.
 */
// local
function xaAirOptStW8aSbposParamFoldP(): unknown {
  const src = ("(air-module w8a_fold " + "(func f ((p i64 fix) (lo i64) (hi i64)) -> (i64) " + "(attrs (effects read write alloc move hp trap div sync) (caps ffi)) " + "(block entry ((p i64 fix) (lo i64) (hi i64)) " + "(= (sb i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (s b1) (l.eq sb (i 2))) (br s cold fast)) " + "(block fast () (= (r0 val) (call.rt (sym rt_ffi_skip_json_ws) p lo hi) (cap ffi)) " + "(= (pb i64) (l.val.bits p)) (= (gt b1) (l.gt pb (i 0))) (br gt use cold)) " + "(block use () (ret (i 1))) (block cold () (ret (i 0)))))");
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.gt") === 0n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/** W9A: `l.store` + gated `call.rt` preserves both `sb-not2` and `nz`, folding second guards. */
// local
function xaAirOptStW9aStorePreservesSbP(): unknown {
  return xaAirOptStFfiSandboxP("l.gt", "(l.store (type i64) ptr0 (i 0) x) (= (q val) (call.rt (sym rt_ffi_write_i64) x x x))", 1n);
}

/** W9A negative: `l.tc.store` STILL kills `sb-not2` (delegates to existing ffi-guard-tc-store-diamond). */
// local
function xaAirOptStW9aTcStoreKillsSbP(): unknown {
  return xaAirOptStFfiSandboxP("l.gt", "(l.tc.store (type i64) (sym sandbox) x)", 2n);
}

/** W9A: `rt_ffi_write_i64` with non-zero offset unconditionally marks `p1` as `nz`. */
// local
function xaAirOptStW9aNzUnconditionalP(): unknown {
  const args = [[sym("imm-sym"), "rt_ffi_write_i64"], [sym("var"), "p"], [sym("var"), "off"], [sym("var"), "v"]];
  const m = xaAirOptLSbposRtNzArgs("rt_ffi_write_i64", args, new Map(), new Map());
  const args2 = [[sym("imm-sym"), "rt_ffi_ptr_add"], [sym("var"), "q"], [sym("var"), "d"]];
  const m2 = xaAirOptLSbposRtNzArgs("rt_ffi_ptr_add", args2, new Map(), new Map());
  return (
    al_bool(m.has("p")) &&
    (al_bool((al_len(m) === 1n)) && (al_bool(m2.has("q")) && al_bool((al_len(m2) === 1n))))
  );
}

/** W9A positive: `(facts fix)` param and `rt_ffi_scan_copy_json_str` return fold `(l.eq (l.and (l.val.bits v) 7) 0)` to true. */
// local
function xaAirOptStW9aFixTagFoldP(): unknown {
  const src = "(air-module w9a_fixtag (func f ((p i64 fix)) -> (i64) (attrs (effects read trap)) (block entry ((p i64 fix)) (= (vb i64) (l.val.bits p)) (= (a7 i64) (l.and vb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg ok cold)) (block ok () (ret (i 1))) (block cold () (ret (i 0)))) (func g ((a val) (b val) (c val) (d val) (e val) (h val)) -> (i64) (attrs (effects read write trap)) (block entry ((a val) (b val) (c val) (d val) (e val) (h val)) (= (rv val) (call.rt (sym rt_ffi_scan_copy_json_str) a b c d e h)) (jump (join rv))) (block join ((jv val fix)) (= (rb i64) (l.val.bits jv)) (= (a7 i64) (l.and rb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg ok cold)) (block ok () (ret (i 1))) (block cold () (ret (i 0)))))";
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  const gn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "g"));
  return (
    al_truthy(fn)
      ? (
        al_truthy(gn)
          ? (
            (xaAirOptStCountOp(fn, "l.and") === 0n)
              ? ((xaAirOptStCountOp(gn, "l.and") === 0n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** W9A: `(l.ne (l.and (l.val.bits v) 7) 0)` folds to false when v is known fix. */
// local
function xaAirOptStW9aNfixTagFoldP(): unknown {
  const src = "(air-module w9a_nfix (func f ((p i64 fix)) -> (i64) (attrs (effects read trap)) (block entry ((p i64 fix)) (= (pb i64) (l.val.bits p)) (= (a7 i64) (l.and pb (i 7))) (= (tg b1) (l.ne a7 (i 0))) (br tg cold done)) (block done () (ret (i 1))) (block cold () (ret (i 0)))))";
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.ne") === 0n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/** W9A negative: an unknown `val` param does NOT fold fixnum tag checks. */
// local
function xaAirOptStW9aUnknownNoFoldP(): unknown {
  const src = "(air-module w9a_unk (func f ((v val)) -> (i64) (attrs (effects read trap)) (block entry ((v val)) (= (vb i64) (l.val.bits v)) (= (a7 i64) (l.and vb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg done cold)) (block done () (ret (i 1))) (block cold () (ret (i 0)))))";
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.eq") === 1n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/**
 * W10B positive: diamond join where one arm refines an unknown `val` via a fixnum branch guard and the other
 * passes a fixnum constant folds the join param's redundant fixnum tag check to true.
 */
// local
function xaAirOptStW10bJoinDiamondP(): unknown {
  const src = ("(air-module w10b_dia (func f ((x val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((x val)) (= (xb i64) (l.val.bits x)) (= (xa i64) (l.and xb (i 7))) " + "(= (isx b1) (l.eq xa (i 0))) (br isx (join x) armf)) " + "(block armf () (= (c0 val) (h.const (i 42))) (jump (join c0))) " + "(block join ((p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg ok cold)) " + "(block ok () (ret (i 1))) (block cold () (ret (i 0)))))");
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.eq") === 1n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/**
 * W10B positive: loop header whose preheader passes a fixnum and whose backedges pass self-param or l.fix.word
 * folds the loop param's fixnum tag test to true.
 */
// local
function xaAirOptStW10bJoinLoopP(): unknown {
  const src = ("(air-module w10b_lp (func f ((n i64)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z))) " + "(block hdr ((k i64) (p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (= (e b1) (l.eq k1 (i 1))) " + "(= (p1 val) (l.fix.word (i 8))) (br e (hdr k1 p) (hdr k1 p1))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))");
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.and") === 0n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/**
 * W10B negative: a loop header with a fixnum preheader but an unproven backedge MUST keep its fixnum tag check
 * (verifying stale loop-header facts from sweep 1 are cleared on non-fix backedges).
 */
// local
function xaAirOptStW10bBadBackedgeP(): unknown {
  const src = ("(air-module w10b_neg1 (func f ((n i64) (u val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64) (u val)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z))) " + "(block hdr ((k i64) (p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (jump (hdr k1 u))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))");
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.eq") === 1n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/** W10B negative: a loop header with swapped params (p1, p0) from (fix, unknown) MUST keep its fixnum tag check. */
// local
function xaAirOptStW10bSwapParamsP(): unknown {
  const src = ("(air-module w10b_neg2 (func f ((n i64) (u val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64) (u val)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z u))) " + "(block hdr ((k i64) (p0 val) (p1 val)) (= (pb i64) (l.val.bits p0)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (jump (hdr k1 p1 p0))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))");
  const p = xaAirParseStr(src);
  const r = (al_truthy(xaAirErrP(p)) ? p : xaAirOptLMod(tail(p)));
  const fn = (al_truthy(xaAirErrP(r)) ? null : xaAirOptStFindFn(tail(r), "f"));
  return (
    al_truthy(fn)
      ? ((xaAirOptStCountOp(fn, "l.eq") === 1n) ? head(xaAirVerifyModOpts(tail(r), true)) : null)
      : null
  );
}

/** Collect optimizer regressions for correctly classified runtime returns, FFI guards, and multi-value calls. */
// local
function xaAirOptStFfiMvChecks(): unknown {
  return [
    xaAirOptStCheck(xaAirOptStFfiFactsP(), "ffi-rt-facts"),
    xaAirOptStCheck(xaAirOptStFfiTag0P(), "ffi-bitwise-tag0"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.gt", "", 1n), "ffi-guards-clean-diamond"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.ge", "", 1n), "ffi-guards-nonnegative"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.gt", "(call.rt (sym rt_sandbox_tick))", 2n), "ffi-guard-call-diamond"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.gt", "(call.rt (sym rt_ffi_find_json_special) x x x)", 2n), "ffi-guard-leaf-rt-call-diamond"),
    xaAirOptStCheck(xaAirOptGvnKeyMemP("l.load:var:0:i64:p"), "gvn-mem-l-load"),
    xaAirOptStCheck(xaAirOptGvnKeyMemP("l.loadx:var:0:i64:p"), "gvn-mem-l-loadx"),
    xaAirOptStCheck(xaAirOptGvnKeyMemP("l.tc.load:sandbox"), "gvn-mem-tc-load"),
    xaAirOptStCheck(al_bool((!al_truthy(xaAirOptGvnKeyMemP("l.gt:i0:wp")))), "gvn-pure-l-gt"),
    xaAirOptStCheck(al_bool((!al_truthy(xaAirOptGvnKeyMemP("l.and:7:wp")))), "gvn-pure-l-and"),
    xaAirOptStCheck(al_bool((!al_truthy(xaAirOptGvnKeyMemP("l.load.imm:data:0:val:cst")))), "gvn-pure-l-load-imm"),
    xaAirOptStCheck(xaAirOptStFfiCapIsolatedP(), "ffi-inline-cap-isolated"),
    xaAirOptStCheck(xaAirOptStKeepFramesP(), "h-inline-keep-frames"),
    xaAirOptStCheck(xaAirOptHInlineLeafRtP("rt_ffi_find_json_special"), "h-inline-leaf-rt-ffi"),
    xaAirOptStCheck(al_bool((!al_truthy(xaAirOptHInlineLeafRtP("rt_sandbox_tick")))), "h-inline-leaf-rt-not-tick"),
    xaAirOptStCheck(al_bool((!al_truthy(xaAirOptHInlineLeafRtP("rt_b_char_code_at")))), "h-inline-leaf-rt-not-non-ffi"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.gt", "(l.store (type i64) ptr0 (i 0) x)", 1n), "ffi-guard-store-diamond"),
    xaAirOptStCheck(xaAirOptStFfiSandboxP("l.gt", "(l.tc.store (type i64) (sym sandbox) x)", 2n), "ffi-guard-tc-store-diamond"),
    xaAirOptStCheck(xaAirOptStFfiSandboxAbnormalP(), "ffi-guard-handler-loop"),
    xaAirOptStCheck(xaAirOptStFfiSandboxKeyP(), "ffi-guard-canonical-key"),
    xaAirOptStCheck(xaAirOptStMvInlineP("val val", "(r val) (s val)", "", 0n), "inline-two-results"),
    xaAirOptStCheck(xaAirOptStMvInlineP("val val val", "(r val) (s val) (t0 val)", "", 0n), "inline-three-results"),
    xaAirOptStCheck(xaAirOptStMvInlineP("val val", "(r val) (s val)", "(attr ret-guard fix)", 1n), "inline-ret-guard-kept"),
    xaAirOptStCheck(xaAirOptStMvInlineP("val val val", "(r val) (s val)", "", 1n), "inline-arity-mismatch"),
    xaAirOptStCheck(xaAirOptStW8aFnFixMapP(), "w8a-fn-slot-fix-map"),
    xaAirOptStCheck(xaAirOptStW8aInitFixVP(), "w8a-init-fix-v-params"),
    xaAirOptStCheck(xaAirOptStW8aRtNzArgsP(), "w8a-rt-nz-args-new-ffi"),
    xaAirOptStCheck(xaAirOptStW8aSbposParamFoldP(), "w8a-sbpos-param-fix-fold"),
    xaAirOptStCheck(xaAirOptStW9aStorePreservesSbP(), "w9a-store-preserves-sb"),
    xaAirOptStCheck(xaAirOptStW9aTcStoreKillsSbP(), "w9a-tc-store-kills-sb"),
    xaAirOptStCheck(xaAirOptStW9aNzUnconditionalP(), "w9a-nz-unconditional"),
    xaAirOptStCheck(xaAirOptStW9aFixTagFoldP(), "w9a-fix-tag-fold"),
    xaAirOptStCheck(xaAirOptStW9aNfixTagFoldP(), "w9a-nfix-tag-fold"),
    xaAirOptStCheck(xaAirOptStW9aUnknownNoFoldP(), "w9a-unknown-no-fold"),
    xaAirOptStCheck(xaAirOptStW10bJoinDiamondP(), "w10b-join-diamond-fix"),
    xaAirOptStCheck(xaAirOptStW10bJoinLoopP(), "w10b-join-loop-fix"),
    xaAirOptStCheck(xaAirOptStW10bBadBackedgeP(), "w10b-bad-backedge-kept"),
    xaAirOptStCheck(xaAirOptStW10bSwapParamsP(), "w10b-swap-params-kept"),
    xaAirOptStCheck(al_bool((xaAirWproofSelftest() === null)), "w13c-wproof"),
    xaAirOptStCheck(xaWordLoopPostSelftest(), "word-loop-post-sound")
  ];
}

/** Run the AIR-H, AIR-L, and H-to-L optimizer regressions and report the count or failed labels. */
export function xaAirOptSelftest(): unknown {
  const hSrc = xaAirOptStHSrc();
  const hp = xaAirParseStr(hSrc);
  const hr = (al_truthy(xaAirErrP(hp)) ? hp : xaAirOptHMod(tail(hp)));
  const hmod = (al_truthy(xaAirErrP(hr)) ? null : tail(hr));
  const hver = ((hmod === null) ? [null, ["parse/opt error"]] : xaAirVerifyMod(hmod));
  const fnHf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_facts"));
  const fnHn = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_refine_no_hoist"));
  const fnHc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_cfold_wrap"));
  const fnHk = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_catch_keep"));
  const fnCl = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "catch_leak"));
  const fnVs = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "vec_subkind"));
  const fnEq = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_eq_t_sym"));
  const fnInlc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_caller"));
  const fnInls = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_self"));
  const fnInlio = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_cap_ok"));
  const fnInlrj = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_rej_multi"));
  const fnTcCaller = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_tc_caller"));
  const fnTcSelfc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_tc_self_caller"));
  const fnFxshr = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_fxshr_add_fix"));
  const fnRtf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_rt_facts"));
  const clHndInsts = (
    ((!(fnCl === null)) && (al_len(xaAirFnBlocks(fnCl)) >= 2n))
      ? xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(fnCl), 1n))
      : null
  );
  const clHndChkKept = (
    al_bool((!(clHndInsts === null))) &&
    al_bool((xaAirOptStCountOpInsts(clHndInsts, 0n, al_len(clHndInsts), "h.check", 0n) === 1n))
  );
  const eqInsts = (
    ((!(fnEq === null)) && (al_len(xaAirFnBlocks(fnEq)) >= 1n))
      ? xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(fnEq), 0n))
      : null
  );
  const refinedFlist = [["kind", "vec"], ["kind", "raw-f64-struct"]];
  const fxInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.fx.add"));
  const consInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.cons"));
  const vecInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.vec.new"));
  const lSrc = xaAirOptStLSrc();
  const lp = xaAirParseStr(lSrc);
  const lr = (al_truthy(xaAirErrP(lp)) ? lp : xaAirOptLMod(tail(lp)));
  const lmod = (al_truthy(xaAirErrP(lr)) ? null : tail(lr));
  const lver = ((lmod === null) ? [null, ["parse/opt error"]] : xaAirVerifyMod(lmod));
  const fnLs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sr_tag0"));
  const fnLc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_coalesce_ok"));
  const fnLb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_coalesce_barrier"));
  const fnLvc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_valbits_const"));
  const fnLud = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_udivrem_sr"));
  const fnCbr = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_cbr_select"));
  const fnCbk = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_cbr_keep_multi"));
  const fnLtg = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_tag_valbits_and7"));
  const fnLff = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_f64_box_fwd"));
  const fnLfb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_f64_box_barrier"));
  const fnLss = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sar_shl_61"));
  const fnLsd = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sdivrem_sr"));
  const fnLms = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_masked_shifts"));
  const fnLas = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_add_sub_reassoc"));
  const fnLtc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_tag_cse_spred"));
  const fnGvh = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_gvn_diamond"));
  const fnGvf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_gvn_false"));
  const fnGvg = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_guard"));
  const fnGvs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_store"));
  const fnGva = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_safepoint"));
  const fnGvi = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_immutable"));
  const fnJtj = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_jt_join"));
  const fnJtloop = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_jt_loop"));
  const fnCrt = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_caret_names"));
  const fnCcc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_cc_chain"));
  const fnEqf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_eq_facts"));
  const fnGvv = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_valload"));
  const fnJtl = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_jt_noparam"));
  const fnZb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_zext_cmp"));
  const fnInvp = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_inv_bparam"));
  const fnMch = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_merge_chain"));
  const fnMcs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_merge_cold_split"));
  const fnLenof = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sc_lenof_rename"));
  const lenofLd = ((fnLenof === null) ? null : xaAirOptStFindInst(fnLenof, "l.load"));
  const shlLvc = ((fnLvc === null) ? null : xaAirOptStFindInst(fnLvc, "l.shl"));
  const e2eSrc = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)";
  const e2eH0 = xaAirLowerStr("opt_e2e", e2eSrc);
  const e2eH1 = (al_truthy(xaAirErrP(e2eH0)) ? e2eH0 : xaAirOptHMod(tail(e2eH0)));
  const e2eHv = (al_truthy(xaAirErrP(e2eH1)) ? [null, null] : xaAirVerifyMod(tail(e2eH1)));
  const e2eL0 = (al_truthy(xaAirErrP(e2eH1)) ? e2eH1 : xaAirH2lMod(tail(e2eH1)));
  const e2eL1 = (al_truthy(xaAirErrP(e2eL0)) ? e2eL0 : xaAirOptLMod(tail(e2eL0)));
  const e2eLv = (al_truthy(xaAirErrP(e2eL1)) ? [null, null] : xaAirVerifyMod(tail(e2eL1)));
  const fnSum2 = (al_truthy(xaAirErrP(e2eL1)) ? null : xaAirOptStFindFn(tail(e2eL1), "sum2"));
  const fnCapRej = xaAirOptStCapRejFn();
  const effResults = xaAirOptStUnprivEffResults();
  const hChecks = xaAirOptStHChecks(hver, fnHf, fxInst, consInst, vecInst, fnHn, fnHc, fnHk, fnCl, clHndChkKept, fnVs, refinedFlist, fnEq, eqInsts);
  const lChecks = xaAirOptStLStrengthChecks(lver, fnLs, fnLc, fnLb, fnLvc, shlLvc, fnLms, fnSum2, fnLud, fnCbr, fnCbk);
  const inlineChecks = xaAirOptStHInlineChecks(fnInlc, fnInlrj, fnFxshr, fnInls, fnInlio, fnCapRej, fnRtf, fnTcCaller, fnTcSelfc);
  const numericChecks = xaAirOptStLNumericChecks(fnLtg, fnLff, fnLfb, fnLss, fnLsd, fnLas, fnLtc);
  const edgeChecks = xaAirOptStEdgeChecks(fnGvh, fnGvf, fnGvg, fnGvs, fnGva, fnGvi, fnJtj, fnJtloop, fnCcc, fnEqf, fnGvv, fnJtl, fnCrt);
  const cfgChecks = xaAirOptStCfgChecks(fnZb, fnInvp, fnMch, fnMcs, lenofLd);
  const e2eChecks = xaAirOptStE2eChecks(e2eHv, e2eLv, effResults);
  const checks = append(
    hChecks,
    append(
      lChecks,
      append(
        inlineChecks,
        append(
          numericChecks,
          append(edgeChecks, append(cfgChecks, append(e2eChecks, xaAirOptStFfiMvChecks())))
        )
      )
    )
  );
  const fails = append(
    xaAirOptStCollectFails(append(checks, append(xaAirOptStLoopRp8c3Checks(), xaAirOptStW6cChecks())), null),
    append(
      xaAirOptLicmSelftest(),
      append(
        xaAirOptKbSelftest(),
        append(
          xaAirOptLoopSelftest(),
          append(
            xaAirOptLvSelftest(),
            append(xaAirSroaSelftest(), append(xaAirIpaSelftest(), xaAirOptStScanIvSelftest()))
          )
        )
      )
    )
  );
  if ((fails === null)) {
    return [true, "xa-air-opt-selftest", al_wrap((xaListLen(checks) + 2n))];
  } else {
    return [null, "xa-air-opt-selftest", fails];
  }
}

/** Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean. */
// local
function xaAirOptStHcaseKeptP(): unknown {
  const src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))";
  const pr = xaAirParseStr(src);
  const ho = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const hv = (al_truthy(xaAirErrP(ho)) ? [null, null] : xaAirVerifyMod(tail(ho)));
  const hfn = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "f"));
  const lo = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const lfn = (al_truthy(xaAirErrP(lo)) ? null : xaAirOptStFindFn(tail(lo), "f"));
  return (
    (!(head(hv) === null))
      ? (
        (!(hfn === null))
          ? (
            (al_len(xaAirFnBlocks(hfn)) === 3n)
              ? (
                (!(head(lv) === null))
                  ? (
                    (!(lfn === null))
                      ? ((al_len(xaAirFnBlocks(lfn)) === 3n) ? xaAirIpa2SoundnessStP() : null)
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

/**
 * Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
 * comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
 */
export function xaAirOptStW8OptP(): unknown {
  const hsrc = ("(air-module w8_h\n" + "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n" + "      (= (c1 b1) (h.lt i0 n))\n" + "      (br c1 and_2 els_1))\n" + "    (block and_2 ()\n" + "      (= (v2 val) (h.str.byte s i0))\n" + "      (= (v3 val) (h.const (i 59)))\n" + "      (= (c4 b1) (h.num.eq v2 v3))\n" + "      (br c4 thn_0 els_1))\n" + "    (block thn_0 ()\n" + "      (= (v5 val) (h.const (i 1)))\n" + "      (= (r5 val) (h.fx.add i0 v5))\n" + "      (jump ifj_3 r5))\n" + "    (block els_1 ()\n" + "      (jump ifj_3 i0))\n" + "    (block ifj_3 ((mr val))\n" + "      (= (c7 b1) (h.ge mr n))\n" + "      (br c7 thn_4 els_5))\n" + "    (block thn_4 ()\n" + "      (= (z val) (h.const (i 0)))\n" + "      (ret z))\n" + "    (block els_5 ()\n" + "      (= (v9 val) (h.str.byte s mr))\n" + "      (ret v9)))\n" + "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n" + "      (br flag e1 p3))\n" + "    (block p3 () (jump b2 y))\n" + "    (block e1 ()\n" + "      (= (c0 b1) (h.lt x n))\n" + "      (br c0 p1 p2))\n" + "    (block p1 () (jump b x))\n" + "    (block p2 () (jump b y))\n" + "    (block b ((mr val))\n" + "      (= (cb b1) (h.ge mr n))\n" + "      (br cb (b2 mr) s))\n" + "    (block s () (ret mr))\n" + "    (block b2 ((k val))\n" + "      (= (c2 b1) (h.lt k n))\n" + "      (br c2 t2 (o2 k)))\n" + "    (block t2 () (ret x))\n" + "    (block o2 ((r val)) (ret r)))\n" + "  (func nan_safe ((a val) (b val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (c1 b1) (h.lt a b))\n" + "      (br c1 t1 f1))\n" + "    (block t1 ()\n" + "      (= (r1 val) (h.const (i 1)))\n" + "      (ret r1))\n" + "    (block f1 ()\n" + "      (= (c2 b1) (h.ge a b))\n" + "      (br c2 t2 f2))\n" + "    (block t2 ()\n" + "      (= (r2 val) (h.const (i 2)))\n" + "      (ret r2))\n" + "    (block f2 ()\n" + "      (= (r3 val) (h.const (i 3)))\n" + "      (ret r3))))");
  const hp = xaAirParseStr(hsrc);
  const ho = (al_truthy(xaAirErrP(hp)) ? hp : xaAirOptHModOpts(tail(hp), true));
  const hv = (al_truthy(xaAirErrP(ho)) ? [null, null] : xaAirVerifyMod(tail(ho)));
  const fPre = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "jt_pre"));
  const fNan = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "nan_safe"));
  const lsrc = ("(air-module w8_l\n" + "  (func fuse_dia ((x val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b () (attrs cold)\n" + "      (= (b1 val) (l.load (type val) x (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (a2 val) (l.load (type val) x (i 27)))\n" + "      (jump j2 a2))\n" + "    (block c2b () (attrs cold)\n" + "      (= (b2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 b2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1))))");
  const lp = xaAirParseStr(lsrc);
  const lo = (al_truthy(xaAirErrP(lp)) ? lp : xaAirOptLMod(tail(lp)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const fFd = (al_truthy(xaAirErrP(lo)) ? null : xaAirOptStFindFn(tail(lo), "fuse_dia"));
  return (
    al_bool((!(hv === null))) &&
    (
      al_bool((!(head(hv) === null))) &&
      (
        al_bool((!(fPre === null))) &&
        (
          al_bool(((xaAirFnBlkidx(fPre).get("els_1") ?? null) === null)) &&
          (
            al_bool((xaListLen(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(fPre), (xaAirFnBlkidx(fPre).get("els_5") ?? null)))) === 2n)) &&
            (
              al_bool((!(fNan === null))) &&
              (
                al_bool((xaAirOptStCountOp(fNan, "h.lt") === 1n)) &&
                (
                  al_bool((xaAirOptStCountOp(fNan, "h.ge") === 1n)) &&
                  (
                    al_bool((!(lv === null))) &&
                    (
                      al_bool((!(head(lv) === null))) &&
                      (
                        al_bool((!(fFd === null))) &&
                        (
                          al_bool(((xaAirFnBlkidx(fFd).get("j1") ?? null) === null)) &&
                          al_bool((xaAirOptStCountOp(fFd, "l.eq") === 1n))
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
 * Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
 * non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
 * reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
 * alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
 */
export function xaAirOptStW8FdGatesP(): unknown {
  const src = ("(air-module w8_fd_gates\n" + "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (h.arena.enter)\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 7)))\n" + "      (= (r1 val) (h.arena.exit v1))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 15)))\n" + "      (= (r2 val) (h.arena.exit k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 ptr) (l.addr x))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 ptr) (l.addr y))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 ptr))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (idx val (fix)) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0 (i 8) (i 2))\n" + "      (l.store (type val) p0 (i 16) x)\n" + "      (l.store (type val) p0 (i 24) x)\n" + "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0b (i 8) (i 2))\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (l.store (type val) p0b (i 24) idx)\n" + "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (unique)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0 (i 8) x)\n" + "      (l.store (type val) p0 (i 16) y)\n" + "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0b (i 8) y)\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (young)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1)))\n" + "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (l.load (type val) y (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (h.refine p1 (tag 0)))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2))))");
  const pr = xaAirParseStr(src);
  const pv = (al_truthy(xaAirErrP(pr)) ? [null, null] : xaAirVerifyMod(tail(pr)));
  const lo = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const names = ["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"];
  return (
    (!(head(pv) === null))
      ? (
        (!al_truthy(xaAirErrP(lo)))
          ? ((!(head(lv) === null)) ? xaAirOptStW8FdJoinsKeptP(tail(lo), names) : null)
          : null
      )
      : null
  );
}

/** Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran. */
export function xaAirOptStW8FdJoinsKeptP(m: unknown, names: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = xaAirOptStFindFn(m, head(names));
    if (((fn === null) || ((xaAirFnBlkidx(fn).get("j1") ?? null) === null))) {
      return null;
    } else {
      return xaAirOptStW8FdJoinsKeptP(m, tail(names));
    }
  }
}

/** Filters a list of self-test check outcomes to collect only non-nil failure names. */
export function xaAirOptStCollectFails(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirOptStCollectFails(tail(xs), ((head(xs) === null) ? acc : cons(head(xs), acc)));
  }
}

/**
 * rp8c3 loop-pass fixture: a tagged-IV vector loop with a safepoint (`rt_b_cons`) whose limit `n` is `(fix)` when
 * `nfix` holds and an unproven `val` (possibly a heap pointer) otherwise.
 */
export function xaAirOptStLpGcbSrc(fname: unknown, nfix: unknown): unknown {
  return ("  (func " + fname + " ((v val ((kind i64-vec))) (i val (fix)) (n val" + (al_truthy(nfix) ? " (fix)" : "") + ") (acc val (fix))) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val" + (al_truthy(nfix) ? " (fix)" : "") + ") (acc val (fix)))\n" + "      (jump (hdr i acc)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.lt x lim))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult ix ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11)))\n" + "      (= (cc val) (call.rt (sym rt_b_cons) ba ba))\n" + "      (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba))\n" + "      (= (s i64) (l.add ab ws))\n" + "      (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret ba)))\n");
}

/**
 * rp8c3 loop-pass fixture: the header carries the vector `hv` and its length `hl` with a `(len-of hv)` fact, both
 * loop invariant, so the versioning dispatch block copies a `len-of` parameter fact.
 */
export function xaAirOptStLpLenofSrc(): unknown {
  return ("  (func lp_lenof ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix)))\n" + "      (= (l0 i64) (l.load (type i64) v (i 3)) (facts (len-of v)))\n" + "      (jump (hdr i acc v l0)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix)) (hv val ((kind i64-vec))) (hl i64 ((len-of hv))))\n" + "      (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.lt x lim))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) hv (i 3)))\n" + "      (= (ok b1) (l.ult ix ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) hv ix (i 8) (i 11)))\n" + "      (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba))\n" + "      (= (s i64) (l.add ab ws))\n" + "      (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na hv hl)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret ba)))\n");
}

/** First block of `fn` whose name contains `part`, or nil. */
export function xaAirOptStBlkNamedLike(fn: unknown, part: unknown): unknown {
  return xaAirOptStBlkLikeLoop(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), part);
}

/** Tail-recursive block loop backing xa-air-opt-st-blk-named-like. */
export function xaAirOptStBlkLikeLoop(blocks: unknown, i: unknown, n: unknown, part: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if ((stringFind(al_str(xaAirBlkName(al_vec_ref(blocks, i))), part, 0n) >= 0n)) {
    return al_vec_ref(blocks, i);
  } else {
    return xaAirOptStBlkLikeLoop(blocks, al_wrap((i + 1n)), n, part);
  }
}

/**
 * True when the BCE phase versions `lp_lenof` (before any cleanup) with a dispatch block whose length parameter's
 * `len-of` fact names the dispatch block's own vector parameter, not the header's `hv`.
 */
export function xaAirOptStLpLenofDispP(fn0: unknown): unknown {
  const f1 = ((fn0 === null) ? null : nth(0n, xaAirOptLoopPhase(sym("bce"), fn0, new Map(), 0n, 6n)));
  const d = ((f1 === null) ? null : xaAirOptStBlkNamedLike(f1, "_lvd"));
  const ps = ((d === null) ? null : xaAirBlkParams(d));
  return (
    al_bool((xaListLen(ps) === 4n)) &&
    (
      al_bool((!(al_equal(nth(0n, nth(2n, ps)), "hv")))) &&
      al_equal(nth(2n, nth(3n, ps)), [["len-of", nth(0n, nth(2n, ps))]])
    )
  );
}

/** True when every block-parameter `len-of` fact of `fn` names a value of its value table (no dangling referent). */
export function xaAirOptStParamLenofOkP(fn: unknown): unknown {
  return xaAirOptStParamLenofBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), xaAirFnValtbl(fn));
}

/** Tail-recursive block loop backing xa-air-opt-st-param-lenof-ok-p. */
export function xaAirOptStParamLenofBlks(blocks: unknown, i: unknown, n: unknown, vt: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((!(al_truthy(xaAirOptStParamLenofPs(xaAirBlkParams(al_vec_ref(blocks, i)), vt))))) {
    return null;
  } else {
    return xaAirOptStParamLenofBlks(blocks, al_wrap((i + 1n)), n, vt);
  }
}

/** True when no parameter of the list has a `len-of` fact naming a value missing from `vt`. */
export function xaAirOptStParamLenofPs(ps: unknown, vt: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xaAirOptStDanglingLenofP(nth(2n, head(ps)), vt))) {
    return null;
  } else {
    return xaAirOptStParamLenofPs(tail(ps), vt);
  }
}

/** True when a fact list holds a `len-of` fact naming a value missing from `vt`. */
export function xaAirOptStDanglingLenofP(facts: unknown, vt: unknown): unknown {
  if ((!pairp(facts))) {
    return null;
  } else if ((pairp(head(facts)) &&
    al_equal(head(head(facts)), "len-of") &&
    (!(pairp((vt.get(nth(1n, head(facts))) ?? null)))))) {
    return true;
  } else {
    return xaAirOptStDanglingLenofP(tail(facts), vt);
  }
}

/**
 * rp8c3 regressions for the loop pass: no stale pre-GC pointer bits materialized at the loop entry across a loop
 * safepoint (with a `(fix)` positive control), and dispatch parameter `len-of` facts renamed to dispatch names and
 * never left dangling after the cleanup, with the transformed module verifier clean.
 */
export function xaAirOptStLoopRp8c3Checks(): unknown {
  const src = ("(air-module loop_rp8c3 (attrs privileged)\n" + xaAirOptStLpGcbSrc("lp_gcb_ptr", null) + xaAirOptStLpGcbSrc("lp_gcb_fix", true) + xaAirOptStLpLenofSrc() + ")\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const m = ((m0 === null) ? null : xaAirOptLoopMod(m0));
  const fp = ((m === null) ? null : xaAirOptStFindFn(m, "lp_gcb_ptr"));
  const ff = ((m === null) ? null : xaAirOptStFindFn(m, "lp_gcb_fix"));
  const fl = ((m === null) ? null : xaAirOptStFindFn(m, "lp_lenof"));
  return [
    xaAirOptStCheck((al_truthy(m0) ? head(xaAirVerifyModOpts(m0, true)) : null), "loop-rp8c3-fixture-verify"),
    xaAirOptStCheck((al_truthy(m) ? head(xaAirVerifyModOpts(m, true)) : null), "loop-rp8c3-out-verify"),
    xaAirOptStCheck((al_truthy(fp) ? al_eq(fp, xaAirOptStFindFn(m0, "lp_gcb_ptr")) : null), "loop-valbits-ptr-not-materialized"),
    xaAirOptStCheck((al_truthy(ff) ? al_bool((!(xaAirOptStBlkNamedLike(ff, "_lf") === null))) : null), "loop-valbits-fix-versioned"),
    xaAirOptStCheck((al_truthy(m0) ? xaAirOptStLpLenofDispP(xaAirOptStFindFn(m0, "lp_lenof")) : null), "loop-disp-lenof-renamed"),
    xaAirOptStCheck((
      al_truthy(fl)
        ? ((!(xaAirOptStBlkNamedLike(fl, "_lf") === null)) ? xaAirOptStParamLenofOkP(fl) : null)
        : null
    ), "loop-lenof-versioned-no-dangling")
  ];
}

/** Returns the target block name of arm `arm-i` (1=true, 2=false) of a `br` terminator in `bname`, or nil. */
// local
function xaAirOptStBrArmTarget(fn: unknown, bname: unknown, armI: bigint): unknown {
  const b = (xaAirFnBlkidx(fn).get(bname) ?? null);
  if ((b === null)) {
    return null;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(fn), b));
    if (((!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "br") &&
      al_eq(xaAirVOpTag(nth(armI, xaAirTermArgs(term))), sym("blk-ref")))) {
      return xaAirVOpArg1(nth(armI, xaAirTermArgs(term)));
    } else {
      return null;
    }
  }
}

/**
 * Regression tests for W6-C soundness fixes: signed-negative unsigned-cmp edge bounds and AIR-L jump-threading
 * purity (`l.load.vol`, `l.store`, `l.sdiv`) and join-parameter dominance checks.
 */
// local
function xaAirOptStW6cChecks(): unknown {
  const src = ("(air-module w6c_sound (attrs privileged)\n" + "  (func l_dp_ult_neg_no ((a i64) (b i64)) -> (i64)\n" + "    (block entry ((a i64) (b i64))\n" + "      (= (c1 b1) (l.ge b (i -5)))\n" + "      (br c1 chk_hi bad))\n" + "    (block chk_hi () (= (c2 b1) (l.le b (i 10))) (br c2 chk_u bad))\n" + "    (block chk_u () (= (cu b1) (l.ult a b)) (br cu inner bad))\n" + "    (block inner () (= (ca b1) (l.lt a (i 10))) (br ca ok bad))\n" + "    (block ok () (ret (i 1))) (block bad () (ret (i 0))))\n" + "  (func l_jt_vol_no ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects read sync))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (v i64) (l.load.vol (type i64) p (i 0))) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_store_no ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects write))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (l.store (type i64) p (i 0) (i 9)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_trap_no ((x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (q i64) (l.sdiv x r)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_param_use_no ((x i64) (f2 b1)) -> (i64)\n" + "    (block entry ((x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j x)))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret r)))\n" + "  (func l_jt_param_ok ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects write))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j x)))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (l.store (type i64) p (i 0) (i 7)) (ret (i 7)))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const r = ((m0 === null) ? null : xaAirOptLMod(m0));
  const m = (((r === null) || al_truthy(xaAirErrP(r))) ? null : tail(r));
  const fnUlt = ((m === null) ? null : xaAirOptStFindFn(m, "l_dp_ult_neg_no"));
  const fnVol = ((m === null) ? null : xaAirOptStFindFn(m, "l_jt_vol_no"));
  const fnSt = ((m === null) ? null : xaAirOptStFindFn(m, "l_jt_store_no"));
  const fnTr = ((m === null) ? null : xaAirOptStFindFn(m, "l_jt_trap_no"));
  const fnPu = ((m === null) ? null : xaAirOptStFindFn(m, "l_jt_param_use_no"));
  const fnOk = ((m === null) ? null : xaAirOptStFindFn(m, "l_jt_param_ok"));
  return [
    xaAirOptStCheck((al_truthy(m) ? head(xaAirVerifyModOpts(m, true)) : null), "w6c-sound-verify"),
    xaAirOptStCheck((al_truthy(fnUlt) ? al_bool((xaAirOptStCountOp(fnUlt, "l.lt") === 1n)) : null), "w6c-dp-ult-neg-no-fold"),
    xaAirOptStCheck((
      al_truthy(fnVol)
        ? (
          al_bool((xaAirOptStCountOp(fnVol, "l.load.vol") === 1n)) &&
          al_equal(xaAirOptStBrArmTarget(fnVol, "pa", 2n), "j")
        )
        : null
    ), "w6c-jt-vol-no-bypass"),
    xaAirOptStCheck((
      al_truthy(fnSt)
        ? (
          al_bool((xaAirOptStCountOp(fnSt, "l.store") === 1n)) &&
          al_equal(xaAirOptStBrArmTarget(fnSt, "pa", 2n), "j")
        )
        : null
    ), "w6c-jt-store-no-bypass"),
    xaAirOptStCheck((
      al_truthy(fnTr)
        ? (
          al_bool((xaAirOptStCountOp(fnTr, "l.sdiv") === 1n)) &&
          al_equal(xaAirOptStBrArmTarget(fnTr, "pa", 2n), "j")
        )
        : null
    ), "w6c-jt-trap-no-bypass"),
    xaAirOptStCheck((al_truthy(fnPu) ? al_equal(xaAirOptStBrArmTarget(fnPu, "pa", 2n), "j") : null), "w6c-jt-param-use-no-bypass"),
    xaAirOptStCheck((al_truthy(fnOk) ? al_equal(xaAirOptStBrArmTarget(fnOk, "pa", 2n), "pos") : null), "w6c-jt-param-ok-threaded")
  ];
}

/**
 * Box-forwarding fixtures, part 1: unboxes of a raw parameter's box in two blocks (forwarded, box deleted), a
 * value-only re-box of a proven `f64` join parameter (replaced), the same re-box returned, consed or `eq`-compared
 * (kept), and a re-box of a parameter not proven `f64` (kept with its unbox). Each re-boxed value is a parameter of a
 * block the entry jumps to, so only the identity and proof rules can keep its box.
 */
export function xaAirSroaStBxSrcA(): unknown {
  const hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const rb = "      (= (u f64) (h.f64.unbox v))\n      (= (b val) (h.f64.box u) (facts (kind f64)))\n";
  const e1 = ("    (block entry ((v0 val ((kind f64))))\n      (jump k v0))\n    (block k ((v val ((kind f64))))\n" + rb);
  const e2 = "      (jump k v0))\n    (block k ((v val";
  return ("  (func bx_fwd ((x f64) (c b1)) -> (f64)\n" + hd + "    (block entry ((x f64) (c b1))\n" + "      (= (b val) (h.f64.box x) (facts (kind f64)))\n      (br c l r))\n" + "    (block l ()\n      (= (u f64) (h.f64.unbox b))\n      (ret u))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2)))\n" + "  (func bx_rebox ((v0 val ((kind f64))) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (w val ((kind f64))))\n" + e2 + " ((kind f64))))\n" + rb + "      (= (r val) (call.rt (sym rt_b_f64_add) b w))\n      (ret r)))\n" + "  (func bx_ret ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (ret b)))\n" + "  (func bx_cons ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (= (p val) (h.cons b v))\n      (ret p)))\n" + "  (func bx_eq ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (= (e b1) (h.eq b v))\n      (br e y n))\n" + "    (block y ()\n      (= (t1 val) (h.const t))\n      (ret t1))\n" + "    (block n ()\n      (= (n1 val) (h.const nil))\n      (ret n1)))\n" + "  (func bx_unproven ((v0 val) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val) (w val ((kind f64))))\n" + e2 + "))\n" + rb + "      (= (r val) (call.rt (sym rt_b_f64_add) b w))\n      (ret r)))\n");
}

/**
 * Box-forwarding fixtures, part 2: re-boxes merged at a join whose parameter only feeds an `f64` multiply (replaced)
 * or is returned (kept), an unbox through an `h.check` alias (forwarded), a two-level box chain (forwarded to the raw
 * value), an unbox of a re-box re-targeted to the boxed source in its own block, the re-box of a checked field read
 * (not raw-available: kept, its unbox not re-targeted), and the same chain without `loop-opt` (untouched).
 */
export function xaAirSroaStBxSrcB(): unknown {
  const hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const arms = ("    (block entry ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1))\n      (jump k v0 w0))\n" + "    (block k ((v val ((kind f64))) (w val ((kind f64))))\n      (br c l r))\n" + "    (block l ()\n      (= (u1 f64) (h.f64.unbox v))\n      (= (b1 val) (h.f64.box u1))\n      (jump j b1))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox w))\n      (= (b2 val) (h.f64.box u2))\n      (jump j b2))\n");
  const chain = ("    (block entry ((x f64))\n      (= (b1 val) (h.f64.box x))\n      (= (u1 f64) (h.f64.unbox b1))\n" + "      (= (b2 val) (h.f64.box u1))\n      (jump j))\n" + "    (block j ()\n      (= (u2 f64) (h.f64.unbox b2))\n      (ret u2)))\n");
  return ("  (func bx_join ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + arms + "    (block j ((p val))\n      (= (s val) (call.rt (sym rt_b_f64_mul) p p))\n      (= (o f64) (h.f64.unbox s))\n" + "      (ret o)))\n" + "  (func bx_join_ret ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1)) -> (val)\n" + hd + arms + "    (block j ((p val))\n      (ret p)))\n" + "  (func bx_alias ((x f64)) -> (f64)\n" + hd + "    (block entry ((x f64))\n" + "      (= (b val) (h.f64.box x) (facts (kind f64)))\n      (= (c val) (h.check (kind f64) b))\n" + "      (= (u f64) (h.f64.unbox c))\n      (ret u)))\n" + "  (func bx_chain ((x f64)) -> (f64)\n" + hd + chain + "  (func bx_retarget ((v0 val) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val) (c b1))\n      (jump k v0))\n" + "    (block k ((v val))\n      (= (u f64) (h.f64.unbox v))\n      (= (b val) (h.f64.box u))\n      (br c l r))\n" + "    (block l ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2))\n    (block r ()\n      (ret u)))\n" + "  (func bx_loaded ((p val) (w val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((p val) (w val ((kind f64))) (c b1))\n" + "      (= (f val) (l.load (type val) p (i 19)))\n      (= (g val) (h.check (kind f64) f))\n" + "      (= (u f64) (h.f64.unbox g))\n      (= (b val) (h.f64.box u) (facts (kind f64)))\n      (br c l r))\n" + "    (block l ()\n      (= (s val) (call.rt (sym rt_b_f64_add) b w))\n      (= (o f64) (h.f64.unbox s))\n      (ret o))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2)))\n" + "  (func bx_noattr ((x f64)) -> (f64)\n    (attrs (effects read write alloc move hp trap div))\n" + chain);
}

/** Text of the chained value-only re-boxes `u_i = unbox b_(i-1)`, `b_i = box u_i` for `i` from `i` to `n`. */
export function xaAirSroaStBxChain(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    return xaAirSroaStBxChain(al_wrap((i + 1n)), n, (acc + "      (= (u" + al_str(i) + " f64) (h.f64.unbox b" + al_str(al_wrap((i - 1n))) + "))\n      (= (b" + al_str(i) + " val) (h.f64.box u" + al_str(i) + ") (facts (kind f64)))\n"));
  }
}

/**
 * Box-forwarding fixtures, part 3: a chain of 65 value-only re-boxes (every use resolves to the chain's root, not to a
 * deleted link), and `unique` re-boxes merged into a `unique` join parameter (kept: the parameter's edges must stay
 * unique).
 */
export function xaAirSroaStBxSrcC(): unknown {
  const hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  return ("  (func bx_deep ((v0 val ((kind f64))) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (w val ((kind f64))))\n      (jump k v0))\n    (block k ((b0 val ((kind f64))))\n" + xaAirSroaStBxChain(1n, 65n, "") + "      (= (r val) (call.rt (sym rt_b_f64_add) b65 w))\n      (ret r)))\n" + "  (func bx_unique ((v0 val ((kind f64))) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (jump k v0))\n    (block k ((v val ((kind f64))))\n      (br c l r))\n" + "    (block l ()\n      (= (u1 f64) (h.f64.unbox v))\n      (= (b1 val) (h.f64.box u1) (facts (kind f64) unique))\n      (jump j b1))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox v))\n      (= (b2 val) (h.f64.box u2) (facts (kind f64) unique))\n      (jump j b2))\n" + "    (block j ((p val ((kind f64) unique)))\n      (= (s val) (call.rt (sym rt_b_f64_add) p p))\n      (ret s)))\n");
}

/** Instruction `op` of function `fname` reads variable `vn` in some operand. */
export function xaAirSroaStReadsP(m: unknown, fname: unknown, op: unknown, vn: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m, fname);
  return (
    (!(fn === null))
      ? xaAirSroaStReadsBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), op, vn)
      : null
  );
}

/** Block walk of `xa-air-sroa-st-reads-p`. */
export function xaAirSroaStReadsBlks(blocks: unknown, b: unknown, nb: unknown, op: unknown, vn: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirSroaStReadsInsts(xaAirBlkInsts(al_vec_ref(blocks, b)), 0n, op, vn))) {
    return true;
  } else {
    return xaAirSroaStReadsBlks(blocks, al_wrap((b + 1n)), nb, op, vn);
  }
}

/** Instruction walk of `xa-air-sroa-st-reads-p`. */
export function xaAirSroaStReadsInsts(insts: unknown, i: unknown, op: unknown, vn: unknown): unknown {
  if ((i >= al_len(insts))) {
    return null;
  } else if ((al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), op) &&
    al_truthy(xaAirVInListP([sym("var"), vn], xaAirInstArgs(al_vec_ref(insts, i)))))) {
    return true;
  } else {
    return xaAirSroaStReadsInsts(insts, al_wrap((i + 1n)), op, vn);
  }
}

/**
 * Box-forwarding fixtures, part 4: unreachable block and unreachable cycle with non-f64 facts (excluded from
 * xa-air-opt-edge-fed-params), reachable contradicting h.refine and block-param facts (kept for l.load offset window),
 * and a reachable all-f64 loop feeding rt_b_f64_vec_set (forwarded).
 */
// local
function xaAirSroaStBxSrcD(): unknown {
  const hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  return ("  (func bx_dead_efp ((v0 val ((kind f64)))) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox v0))\n      (ret u0))\n" + "    (block dead ((p val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld)))\n" + "  (func bx_dead_cyc_efp ((v0 val ((kind f64)))) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox v0))\n      (ret u0))\n" + "    (block dead1 ((p1 val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p1))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (jump dead2 p1))\n" + "    (block dead2 ((p2 val ((kind pair) (tag 0))))\n      (jump dead1 p2)))\n" + "  (func bx_refine_win ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (p1 val) (h.refine p (fact (kind pair))))\n" + "      (= (pr val) (h.refine p1 (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + "    (block exit ((z val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox z))\n      (ret u0)))\n" + "  (func bx_param_win ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + "    (block exit ((z val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox z))\n      (ret u0)))\n" + "  (func bx_efp_fset ((v0 val ((kind f64))) (fv val) (ix val) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (fv val) (ix val) (c b1))\n      (jump lp v0 fv))\n" + "    (block lp ((p val) (cur val))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n" + "      (= (nv val) (call.rt (sym rt_b_f64_vec_set) cur ix b1))\n      (br c (lp p nv) (done nv)))\n" + "    (block done ((r val))\n      (ret r)))\n");
}

/**
 * Box-forwarding fixtures, part 5: payload loads through `h.refine` alias chains of forwarded boxes (F1 alias kind over
 * tag-0 parent, F2 pair parent under tag-5 alias, F3 fact-free box under tag-2 alias, F4 transitive two-box chain where
 * only the outer box can forward), plus a load-free `h.refine` alias feeding `rt_b_f64_vec_set` (forwarded).
 */
// local
function xaAirSroaStBxSrcE(): unknown {
  const hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const ex = "    (block exit ((z val ((kind f64))))\n      (= (u9 f64) (h.f64.unbox z))\n      (ret u9)))\n";
  return ("  (func bx_f1_alias_kind ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (kind f64))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f2_pair_tag5 ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pk val) (h.refine p (fact (kind pair))))\n      (= (u1 f64) (h.f64.unbox pk))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (tag 5))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f3_nofacts_tag2 ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val ((kind f64))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (tag 2))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f4_trans ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u0 f64) (h.f64.unbox pr))\n" + "      (= (b0 val) (h.f64.box u0) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (w val) (h.refine b0 (fact (kind f64))))\n      (= (u1 f64) (h.f64.unbox w))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f6_lane_alias ((v0 val ((kind f64))) (fv val) (ix val) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (fv val) (ix val) (c b1))\n      (br c (k v0) (exit fv)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (kind f64))))\n" + "      (= (nv val) (call.rt (sym rt_b_f64_vec_set) fv ix b2))\n      (ret nv))\n" + "    (block exit ((z val))\n      (ret z)))\n");
}

/** Runs the box-forwarding self-test over the five fixture parts. Returns the failing check names. */
export function xaAirSroaBxSelftest(): unknown {
  const pr = xaAirParseStr(("(air-module st_bx\n" + xaAirSroaStBxSrcA() + xaAirSroaStBxSrcB() + xaAirSroaStBxSrcC() + xaAirSroaStBxSrcD() + xaAirSroaStBxSrcE() + ")\n"));
  if (al_truthy(xaAirErrP(pr))) {
    return [("bx-parse: " + al_str(tail(pr)))];
  } else {
    const m0 = tail(pr);
    const m = xaAirMkMod(
      xaAirModName(m0),
      xaAirModData(m0),
      xaAirSroaStMap(xaAirModFuncs(m0), null),
      xaAirModAttrs(m0)
    );
    const v0 = xaAirVerifyMod(m0);
    const v1 = xaAirVerifyMod(m);
    return xaAirOptLicmStFails(
      [
        xaAirOptLicmStCheck(al_bool((!(head(v0) === null))), "bx-fixture-verify"),
        xaAirOptLicmStCheck(al_bool((!(head(v1) === null))), "bx-out-verify"),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "bx_fwd", "h.f64.box") === 0n)) &&
            al_bool((xaAirSroaStN(m, "bx_fwd", "h.f64.unbox") === 0n))
          ),
          "bx-unbox-forwarded"
        ),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_rebox", "h.f64.box") === 0n)
              ? (
                (xaAirSroaStN(m, "bx_rebox", "h.f64.unbox") === 0n)
                  ? xaAirSroaStReadsP(m, "bx_rebox", "call.rt", "v")
                  : null
              )
              : null
          ),
          "bx-rebox-replaced"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "bx_ret", "h.f64.box") === 1n)), "bx-returned-kept"),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "bx_cons", "h.f64.box") === 1n)), "bx-consed-kept"),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_eq", "h.f64.box") === 1n)
              ? xaAirSroaStReadsP(m, "bx_eq", "h.eq", "b")
              : null
          ),
          "bx-identity-kept"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "bx_unproven", "h.f64.box") === 1n)) &&
            al_bool((xaAirSroaStN(m, "bx_unproven", "h.f64.unbox") === 1n))
          ),
          "bx-unproven-kept"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "bx_join", "h.f64.box") === 0n)), "bx-join-replaced"),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_join_ret", "h.f64.box") === 2n)),
          "bx-join-escape-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_alias", "h.f64.unbox") === 0n)),
          "bx-alias-forwarded"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "bx_chain", "h.f64.box") === 0n)) &&
            al_bool((xaAirSroaStN(m, "bx_chain", "h.f64.unbox") === 0n))
          ),
          "bx-chain-forwarded"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "bx_retarget", "h.f64.box") === 0n)) &&
            (
              al_bool((xaAirSroaStN(m, "bx_retarget", "h.f64.unbox") === 2n)) &&
              al_bool((!(al_truthy(xaAirSroaStReadsP(m, "bx_retarget", "h.f64.unbox", "b")))))
            )
          ),
          "bx-unbox-retargeted"
        ),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_loaded", "h.f64.box") === 1n)
              ? (
                al_truthy(xaAirSroaStReadsP(m, "bx_loaded", "h.f64.unbox", "b"))
                  ? xaAirSroaStReadsP(m, "bx_loaded", "call.rt", "b")
                  : null
              )
              : null
          ),
          "bx-loaded-rebox-kept"
        ),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_deep", "h.f64.box") === 0n)
              ? xaAirSroaStReadsP(m, "bx_deep", "call.rt", "b0")
              : null
          ),
          "bx-deep-chain-resolved"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_unique", "h.f64.box") === 2n)),
          "bx-unique-param-kept"
        ),
        xaAirOptLicmStCheck(
          al_eq(xaAirOptLicmStFindFn(m, "bx_noattr"), xaAirOptLicmStFindFn(m0, "bx_noattr")),
          "bx-no-attr-untouched"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_dead_efp", "h.f64.box") === 1n)),
          "bx-dead-efp-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_dead_cyc_efp", "h.f64.box") === 1n)),
          "bx-dead-cyc-efp-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_refine_win", "h.f64.box") === 1n)),
          "bx-refine-win-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_param_win", "h.f64.box") === 1n)),
          "bx-param-win-kept"
        ),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_efp_fset", "h.f64.box") === 0n)
              ? xaAirSroaStReadsP(m, "bx_efp_fset", "call.rt", "p")
              : null
          ),
          "bx-efp-fset-forwarded"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_f1_alias_kind", "h.f64.box") === 1n)),
          "bx-f1-alias-kind-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_f2_pair_tag5", "h.f64.box") === 1n)),
          "bx-f2-pair-tag5-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_f3_nofacts_tag2", "h.f64.box") === 1n)),
          "bx-f3-nofacts-tag2-kept"
        ),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "bx_f4_trans", "h.f64.box") === 1n)
              ? xaAirSroaStReadsP(m, "bx_f4_trans", "l.load", "w")
              : null
          ),
          "bx-f4-trans-inner-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "bx_f6_lane_alias", "h.f64.box") === 0n)),
          "bx-f6-lane-alias-forwarded"
        )
      ],
      null
    );
  }
}

/** Fixtures for l.i64.to.ptr CSE, GVN l.le threading, loop-IV Tarski interval prover, and 4x scan-loop unrolling. */
// local
function xaAirOptStScanIvSrc(): unknown {
  return ("(air-module st_scan_iv (attrs privileged)\n" + "  (func si_i2p_cse ((b i64)) -> (i64) (attrs (effects read write) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p1 ptr) (l.i64.to.ptr b)) (l.store (type i64) p1 (i 0) (i 7))\n" + "      (= (p2 ptr) (l.i64.to.ptr b)) (= (v i64) (l.load (type i64) p2 (i 8))) (ret v)))\n" + "  (func si_i2p_sp ((b i64) (x val)) -> (i64) (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((b i64) (x val)) (= (p1 ptr) (l.i64.to.ptr b)) (= (v1 i64) (l.load (type i64) p1 (i 0)))\n" + "      (= (r val) (call.rt (sym rt_b_cons) x x)) (= (p2 ptr) (l.i64.to.ptr b))\n" + "      (= (v2 i64) (l.load (type i64) p2 (i 8))) (= (s i64) (l.add v1 v2)) (ret s)))\n" + "  (func si_iv_bce ((b i64) (n i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 4168)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (lp (i 0) (i 0))))\n" + "    (block lp ((i i64) (acc i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp rd))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block rd () (= (w i64) (l.load (type i64) p i)) (= (a2 i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 8))) (= (go b1) (l.le i2 (i 4088))) (br go (lp i2 a2) (dn a2)))\n" + "    (block dn ((res i64)) (ret res)))\n" + "  (func si_iv_neg_keep ((b i64) (n i64) (i0 i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64) (i0 i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 4168)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (lp i0 (i 0))))\n" + "    (block lp ((i i64) (acc i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp rd))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block rd () (= (w i64) (l.load (type i64) p i)) (= (a2 i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 8))) (= (go b1) (l.le i2 (i 4088))) (br go (lp i2 a2) (dn a2)))\n" + "    (block dn ((res i64)) (ret res)))\n" + "  (func si_ctz_nn ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (lp (i 0))))\n" + "    (block lp ((off i64)) (attrs loop-header) (= (w i64) (l.load (type i64) p off))\n" + "      (= (ne b1) (l.ne w (i -1))) (br ne hit nxt))\n" + "    (block hit () (= (sh i64) (l.shl off (i 3))) (= (nw i64) (l.xor w (i -1)))\n" + "      (= (tz i64) (l.ctz nw)) (= (r i64) (l.add sh tz)) (jump (chk r)))\n" + "    (block nxt () (= (o2 i64) (l.add off (i 8))) (= (go b1) (l.le o2 (i 1016))) (br go (lp o2) miss))\n" + "    (block miss () (ret (i -3)))\n" + "    (block chk ((v i64)) (= (neg b1) (l.lt v (i 0))) (br neg miss (ok v)))\n" + "    (block ok ((v2 i64)) (ret v2)))\n" + "  (func si_gvn_le_jt ((x i64) (y i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((x i64) (y i64)) (= (c0 b1) (l.le x (i 4064))) (br c0 b1 jn))\n" + "    (block b1 () (= (c1 b1) (l.eq y (i 0))) (br c1 ret0 jn))\n" + "    (block ret0 () (ret (i 0)))\n" + "    (block jn () (= (c2 b1) (l.le x (i 4064))) (br c2 t2 f2))\n" + "    (block t2 () (ret (i 1)))\n" + "    (block f2 () (ret (i 2))))\n" + "  (func si_scan_u4 ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (hdr (i 0))))\n" + "    (block hdr ((g i64)) (attrs loop-header) (= (c b1) (l.le g (i 4064))) (br c body (dn (i -1))))\n" + "    (block body () (= (w0 i64) (l.load (type i64) p g)) (= (g1 i64) (l.add g (i 8)))\n" + "      (= (w1 i64) (l.load (type i64) p g1)) (= (o0 i64) (l.or w0 w1))\n" + "      (= (z b1) (l.eq o0 (i 0))) (br z lat hit))\n" + "    (block lat () (= (g2 i64) (l.add g (i 32))) (jump (hdr g2)))\n" + "    (block hit () (= (r1 i64) (l.add g (i 1))) (jump (dn r1)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_scan_vol_keep ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (hdr (i 0))))\n" + "    (block hdr ((g i64)) (attrs loop-header) (= (c b1) (l.le g (i 4064))) (br c body (dn (i -1))))\n" + "    (block body () (= (w0 i64) (l.load (type i64) p g) (attr volatile t))\n" + "      (= (z b1) (l.eq w0 (i 0))) (br z lat hit))\n" + "    (block lat () (= (g2 i64) (l.add g (i 32))) (jump (hdr g2)))\n" + "    (block hit () (= (r1 i64) (l.add g (i 1))) (jump (dn r1)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_irred_keep ((b i64) (n i64) (f i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64) (f i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 100)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp disp))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block disp () (= (cf b1) (l.eq f (i 0))) (br cf (ba i) (bb (i 200))))\n" + "    (block ba ((x i64)) (= (lt10 b1) (l.lt x (i 10))) (br lt10 (bb (i 500)) (hdr x)))\n" + "    (block bb ((y i64)) (= (gt300 b1) (l.gt y (i 300))) (br gt300 (ba y) (dn y)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_same_tgt_keep ((c i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((c i64)) (= (b b1) (l.eq c (i 0))) (br b (jn (i 0)) (jn (i 100))))\n" + "    (block jn ((x i64)) (= (lt b1) (l.lt x (i 10))) (br lt t1 f1))\n" + "    (block t1 () (ret (i 1)))\n" + "    (block f1 () (ret (i 2))))\n" + "  (func si_gvn_attr_keep ((x i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((x i64)) (= (c1 b1) (l.le x (i 10)) (attr ct secret))\n" + "      (= (c2 b1) (l.le x (i 10)) (attr ct secret)) (br c1 b1 b2))\n" + "    (block b1 () (br c2 t1 f1))\n" + "    (block b2 () (ret (i 0)))\n" + "    (block t1 () (ret (i 1)))\n" + "    (block f1 () (ret (i 2)))))\n");
}

/** Unit checks for signed 64-bit interval arithmetic overflow guards at +-2^62 and INT64_MIN/MAX. */
// local
function xaAirOptStSrngBinopChecks(): unknown {
  const p62 = 4611686018427387904n;
  const n62 = -4611686018427387904n;
  const imax = 9223372036854775807n;
  const imin = -9223372036854775808n;
  return [
    xaAirOptLicmStCheck(
      al_equal(xaAirOptLDpSrngBinop(null, cons(0n, p62), cons(0n, (p62 - 1n))), cons(0n, imax)),
      "srng-add-2p62-ok"
    ),
    xaAirOptLicmStCheck(
      al_bool((xaAirOptLDpSrngBinop(null, cons(0n, p62), cons(0n, p62)) === null)),
      "srng-add-2p62-ovf"
    ),
    xaAirOptLicmStCheck(
      al_equal(xaAirOptLDpSrngBinop(null, cons(n62, 0n), cons(n62, 0n)), cons(imin, 0n)),
      "srng-add-n2p62-ok"
    ),
    xaAirOptLicmStCheck(
      al_bool((xaAirOptLDpSrngBinop(null, cons(imin, 0n), cons(-1n, 0n)) === null)),
      "srng-add-imin-ovf"
    ),
    xaAirOptLicmStCheck(
      al_equal(xaAirOptLDpSrngBinop(true, cons(-1n, -1n), cons(imin, imin)), cons(imax, imax)),
      "srng-sub-imin-ok"
    ),
    xaAirOptLicmStCheck(
      al_bool((xaAirOptLDpSrngBinop(true, cons(0n, 0n), cons(imin, imin)) === null)),
      "srng-sub-imin-ovf"
    ),
    xaAirOptLicmStCheck(
      al_bool((xaAirOptLDpSrngBinop(true, cons(-2n, 0n), cons(0n, imax)) === null)),
      "srng-sub-imax-ovf"
    ),
    xaAirOptLicmStCheck(
      al_bool((xaAirOptLDpSrngBinop(null, cons(10n, 5n), cons(0n, 1n)) === null)),
      "srng-inv-lo-hi-reject"
    )
  ];
}

/** Regression checks for l.i64.to.ptr CSE, GVN l.le threading, loop-IV BCE/ctz proofs, and 4x scan unrolling. */
export function xaAirOptStScanIvSelftest(): unknown {
  const pr = xaAirParseStr(xaAirOptStScanIvSrc());
  if (al_truthy(xaAirErrP(pr))) {
    return [("scan-iv-parse: " + al_str(tail(pr)))];
  } else {
    const m0 = tail(pr);
    const v0 = xaAirVerifyModOpts(m0, true);
    const lo = xaAirOptLMod(m0);
    const m = (al_truthy(xaAirErrP(lo)) ? null : tail(lo));
    const v1 = ((m === null) ? [null, null] : xaAirVerifyModOpts(m, true));
    const fCse = ((m === null) ? null : xaAirOptStFindFn(m, "si_i2p_cse"));
    const fSp = ((m === null) ? null : xaAirOptStFindFn(m, "si_i2p_sp"));
    const fBce = ((m === null) ? null : xaAirOptStFindFn(m, "si_iv_bce"));
    const fNeg = ((m === null) ? null : xaAirOptStFindFn(m, "si_iv_neg_keep"));
    const fCtz = ((m === null) ? null : xaAirOptStFindFn(m, "si_ctz_nn"));
    const fGjt = ((m === null) ? null : xaAirOptStFindFn(m, "si_gvn_le_jt"));
    const fU4 = ((m === null) ? null : xaAirOptStFindFn(m, "si_scan_u4"));
    const fVol = ((m === null) ? null : xaAirOptStFindFn(m, "si_scan_vol_keep"));
    const fIrr = ((m === null) ? null : xaAirOptStFindFn(m, "si_irred_keep"));
    const fSame = ((m === null) ? null : xaAirOptStFindFn(m, "si_same_tgt_keep"));
    const fAttr = ((m === null) ? null : xaAirOptStFindFn(m, "si_gvn_attr_keep"));
    return xaAirOptLicmStFails(
      append(
        [
          xaAirOptLicmStCheck(al_bool((!(head(v0) === null))), "scan-iv-in-verify"),
          xaAirOptLicmStCheck(al_bool((!(head(v1) === null))), "scan-iv-out-verify"),
          xaAirOptLicmStCheck(
            (al_truthy(fCse) ? al_bool((xaAirOptStCountOp(fCse, "l.i64.to.ptr") === 1n)) : null),
            "scan-iv-i2p-cse"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fSp) ? al_bool((xaAirOptStCountOp(fSp, "l.i64.to.ptr") === 2n)) : null),
            "scan-iv-i2p-sp-kept"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fBce) ? al_bool((xaAirOptStCountOp(fBce, "l.ugt") === 0n)) : null),
            "scan-iv-bce-folded"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fNeg) ? al_bool((xaAirOptStCountOp(fNeg, "l.ugt") === 1n)) : null),
            "scan-iv-neg-kept"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fCtz) ? al_bool((xaAirOptStCountOp(fCtz, "l.lt") === 0n)) : null),
            "scan-iv-ctz-nn-folded"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fGjt) ? al_bool((xaAirOptStCountOp(fGjt, "l.le") === 1n)) : null),
            "scan-iv-gvn-le-jt"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fU4) ? al_bool((xaAirOptStCountOp(fU4, "l.load") === 10n)) : null),
            "scan-iv-unroll4"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fVol) ? al_bool((xaAirOptStCountOp(fVol, "l.load") === 1n)) : null),
            "scan-iv-vol-kept"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fIrr) ? al_bool((xaAirOptStCountOp(fIrr, "l.ugt") === 1n)) : null),
            "scan-iv-irred-kept"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fSame) ? al_bool((xaAirOptStCountOp(fSame, "l.lt") === 1n)) : null),
            "scan-iv-same-tgt-kept"
          ),
          xaAirOptLicmStCheck(
            (al_truthy(fAttr) ? al_bool((xaAirOptStCountOp(fAttr, "l.le") === 2n)) : null),
            "scan-iv-gvn-attr-kept"
          ),
          xaAirOptLicmStCheck(
            al_equal(xaBeX64DropDeadBlks(
              [
                [0n, "fn"],
                [5n, "e", 10n],
                [4n, 0n, 1n],
                [21n],
                [4n, 0n, 99n],
                [21n],
                [0n, 10n],
                [4n, 0n, 2n],
                [21n]
              ],
              null
            ), [[0n, "fn"], [5n, "e", 10n], [4n, 0n, 1n], [21n], [0n, 10n], [4n, 0n, 2n], [21n]]),
            "x64-ddb-unlabeled-bs"
          ),
          xaAirOptLicmStCheck(
            al_equal(xaBeX64DropDeadBlks(
              [
                [0n, "fn"],
                [5n, "e", 100000n],
                [0n, 1n],
                [4n, 0n, 1n],
                [21n],
                [4n, 0n, 99n],
                [21n],
                [0n, 100000n],
                [4n, 0n, 2n],
                [21n]
              ],
              null
            ), [[0n, "fn"], [5n, "e", 100000n], [0n, 1n], [4n, 0n, 1n], [21n], [0n, 100000n], [4n, 0n, 2n], [21n]]),
            "x64-ddb-unlabeled-map"
          ),
          xaAirOptLicmStCheck(
            al_equal(xaBeX64DropDeadBlks(
              [[0n, "fn"], [4n, 0n, 1n], [21n], [0n, 70000n], [4n, 0n, 7n], [21n]],
              mapPut(new Map(), 70000n, true)
            ), [[0n, "fn"], [4n, 0n, 1n], [21n], [0n, 70000n], [4n, 0n, 7n], [21n]]),
            "x64-ddb-ref0-kept"
          ),
          xaAirOptLicmStCheck(
            (() => {
              const p = xaAirParseStr(("(air-module o2fold " + "(func l ((a val) (b val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((a val) (b val)) (= (a1 val) (h.check (kind fix) a)) (= (b1 val) (h.check (kind fix) b)) (jump b0 a1 b1)) " + "(block b0 ((p0 val) (p1 val)) (= (r val) (h.fx.add p0 p1)) (ret r))) " + "(func m ((x val) (y val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((x val) (y val)) (= (x1 val) (h.check (kind fix) x)) (= (y1 val) (h.check (kind fix) y)) (jump b0 x1 y1)) " + "(block b0 ((q0 val) (q1 val)) (= (r val) (call (sym l) q0 q1)) (ret r))) " + "(func c ((z val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((z val)) (= (k val) (h.const (i 7))) (jump b1)) " + "(block b1 () (= (k2 val) (h.refine k (fact fix))) (= (z2 val) (h.refine z (fact fix))) (= (r val) (call (sym m) k2 z2)) (ret r))))"));
              const hm = ((head(p) === null) ? null : tail(p));
              const fs = ((hm === null) ? null : xaAirOptHInlineLocalFns(xaAirModFuncs(hm), new Map()));
              const fc = ((fs === null) ? null : xaAirOptStFindFnLoop(fs, "c"));
              const vr = ((fs === null) ? null : xaAirVerifyMod(xaAirMkMod("o2fold", null, fs, null)));
              return (
                (!(fc === null))
                  ? (
                    (!(vr === null))
                      ? (
                        al_truthy(head(vr))
                          ? (
                            al_bool((xaAirOptStCountCallee(fc, "m") === 0n)) &&
                            al_bool((xaAirOptStCountCallee(fc, "l") === 0n))
                          )
                          : null
                      )
                      : null
                  )
                  : null
              );
            })(),
            "o2-interpass-fold-3hop-verified"
          )
        ],
        xaAirOptStSrngBinopChecks()
      ),
      append(xaAirOptSuSelftest(), xaAirOptKdSelftest())
    );
  }
}

/**
 * W13-C `wproof` revalidation regressions on in-memory AIR-L (clauses cannot be parsed): the certified site stays on
 * its twin, and every weakening (another compared value, opposite polarity, another constant or peer, operand
 * substitution, a kill or a hoist above the guard, a W3 clause outside a twin or with a wrong fact, a clause-less or
 * address-taken worker) is demoted to the checked same-rep partner and rejected by the strict backstop; the AIR-L
 * peer drop removes stale `len-of` facts. Returns the failing labels (nil when all pass).
 */
export function xaAirWproofSelftest(): unknown {
  const site = "      (tailcall (sym __air_u_f) a b d))";
  const w1 = [[0n, "w12", cons(1n, [cons(1n, 1n)])]];
  const w2 = [[0n, "w12", cons(2n, [cons(1n, 1n)])]];
  const tw = [cons(0n, cons(1n, [cons(1n, 1n)]))];
  const fOk = xaAirWproofStFn(xaAirWproofStSrc("s", "ok bad", "", site));
  const f3 = xaAirWproofStFn(xaAirWproofStSrc("r1", "ok bad", "", site));
  const w3 = [[0n, "w3", cons(1n, [cons(1n, 1n)])]];
  const cs = [
    cons("pos", xaAirWproofStCaseP(fOk, w1, null, true, null)),
    cons(
      "other-value",
      xaAirWproofStCaseP(xaAirWproofStFn(xaAirWproofStSrc("r1", "ok bad", "", site)), w1, null, null, "f")
    ),
    cons(
      "polarity",
      xaAirWproofStCaseP(xaAirWproofStFn(xaAirWproofStSrc("s", "bad ok", "", site)), w1, null, null, "f")
    ),
    cons("constant", xaAirWproofStCaseP(fOk, w2, null, null, "f")),
    cons(
      "substitution",
      xaAirWproofStCaseP(
        xaAirWproofStFn(xaAirWproofStSrc("s", "ok bad", "", "      (tailcall (sym __air_u_f) b a d))")),
        w1,
        null,
        null,
        "f"
      )
    ),
    cons(
      "kill",
      xaAirWproofStCaseP(
        xaAirWproofStFn(xaAirWproofStSrc("s", "ok bad", "      (= (k val) (call (sym g) a))\n", site)),
        w1,
        null,
        null,
        "f"
      )
    ),
    cons(
      "no-clause",
      xaAirWproofStCaseP(xaAirWproofStStrip(xaAirWproofStAttach(fOk, w1)), null, true, null, "f")
    ),
    cons(
      "user-name",
      (() => {
        const l = xaAirWproofLCheck(fOk);
        return (
          al_equal(xaAirWproofStCallee(l, "ok"), "__air_u_f") &&
          al_bool((xaAirWproofVerifyMod([fOk], null) === null))
        );
      })()
    ),
    cons("w3-twin", xaAirWproofStCaseP(xaAirWproofStTwin(f3, tw), w3, null, true, null)),
    cons("w3-checked", xaAirWproofStCaseP(f3, w3, null, null, "f")),
    cons("w3-constant", xaAirWproofStCaseP(xaAirWproofStTwin(f3, tw), w2, null, null, "f")),
    cons(
      "w3-peer",
      xaAirWproofStCaseP(xaAirWproofStTwin(f3, [cons(0n, cons(1n, [cons(2n, 1n)]))]), w3, null, null, "f")
    ),
    cons(
      "partners",
      (
        al_equal(xaAirWproofPartner("__air_u_f"), "f") &&
        al_equal(xaAirWproofPartner("__air_lamu_f_f64"), "__air_lam_f_f64")
      )
    ),
    cons(
      "u2",
      pairp(
        xaAirWproofVerifyMod(
          [
            xaAirWproofStFn(
              xaAirWproofStSrc(
                "s",
                "ok bad",
                "      (= (k val) (l.sym.addr (sym __air_u_f)))\n",
                "      (ret k))"
              )
            ),
            xaAirWproofStCalleeTwin()
          ],
          null
        )
      )
    ),
    cons(
      "cert-parse",
      al_bool((head(xaAirParseStr(
        xaAirWproofStSrc(
          "s",
          "ok bad",
          "      (= (k val) (h.const (i 0)) (facts (cert (len-lin 1))))\n",
          "      (ret k))"
        )
      )) === null))
    ),
    cons("bounds", xaAirWproofStBoundsP()),
    cons("peer-drop", xaAirWproofStPeerDropP()),
    cons("ipa-partner", xaAirWproofIpaStP())
  ];
  return xaAirWproofStFails(cs, null);
}

/** Labels of the failing `(label . ok)` cases of `cs`. */
export function xaAirWproofStFails(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return reverse(acc);
  } else if (al_truthy(tail(head(cs)))) {
    return xaAirWproofStFails(tail(cs), acc);
  } else {
    return xaAirWproofStFails(tail(cs), cons(head(head(cs)), acc));
  }
}

