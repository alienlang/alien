// [Alien pure view (ts) | 294 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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

/** Integer key of instruction `i` of block `b` in the per-function action maps. */
export function xaAirSroaKey(b: unknown, i: unknown): unknown {
  return al_wrap((al_wrap((b * 1048576n)) + i));
}

/** Variable name of a `(var name)` operand, or nil for any other operand. */
export function xaAirSroaVname(op: unknown): unknown {
  if ((pairp(op) && al_eq(head(op), sym("var")))) {
    return nth(1n, op);
  } else {
    return null;
  }
}

/**
 * Fixnum payload of an `(imm-i k)` operand, or nil (also for a 64-bit literal outside the fixnum range, so constant
 * folding never feeds a BigInt to the `fx*` ops).
 */
export function xaAirSroaImmInt(op: unknown): unknown {
  if ((pairp(op) &&
    al_eq(head(op), sym("imm-i")) &&
    numberp(nth(1n, op)) &&
    (!(f64p(nth(1n, op)))) &&
    al_truthy(xaAirLFixnumFits(nth(1n, op))))) {
    return nth(1n, op);
  } else {
    return null;
  }
}

/** Type string of an `(imm-type T)` operand, or nil. */
export function xaAirSroaImmType(op: unknown): unknown {
  if ((pairp(op) && al_eq(head(op), sym("imm-type")))) {
    return al_str(nth(1n, op));
  } else {
    return null;
  }
}

/** Single destination name of an instruction, or nil when it has none or several. */
export function xaAirSroaDst1(ins: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  if ((pairp(dsts) && (tail(dsts) === null))) {
    return xaAirVDstName(head(dsts));
  } else {
    return null;
  }
}

/**
 * True when a field operand of AIR type `ty` can stand in for a read: a variable, or an immediate one instruction
 * rematerializes (`h.const` for `val`, `l.add k 0` for `i64`).
 */
export function xaAirSroaOpOkP(op: unknown, ty: unknown): unknown {
  const tag = (pairp(op) ? head(op) : null);
  if (al_eq(tag, sym("var"))) {
    return true;
  } else if (al_equal(ty, "i64")) {
    return al_eq(tag, sym("imm-i"));
  } else if (al_equal(ty, "val")) {
    return (
      al_eq(tag, sym("imm-i")) ||
      (al_eq(tag, sym("imm-nil")) || (al_eq(tag, sym("imm-t")) || al_eq(tag, sym("imm-sym"))))
    );
  } else {
    return null;
  }
}

/**
 * Root record of one candidate: (kind tag hdr slots elems ptr def-key del-keys). `slots` maps a tagged byte offset to
 * `(type . operand)`, `elems` holds the pair fields `(car cdr)`, `ptr` names the raw allocation (or nil), `def-key`
 * keys the defining instruction and `del-keys` the allocation and its initializing stores.
 */
export function xaAirSroaMkRoot(kind: unknown, tag: unknown, hdr: unknown, slots: unknown, elems: unknown, ptr: unknown, defKey: unknown, delKeys: unknown): unknown {
  return [kind, tag, hdr, slots, elems, ptr, defKey, delKeys];
}

/** Kind name of a root record. */
export function xaAirSroaRKind(r: unknown): unknown {
  return nth(0n, r);
}

/** Pointer tag of a root record. */
export function xaAirSroaRTag(r: unknown): unknown {
  return nth(1n, r);
}

/** Header word of a root record (nil for a pair). */
export function xaAirSroaRHdr(r: unknown): unknown {
  return nth(2n, r);
}

/** Tagged-offset slot map of a root record. */
export function xaAirSroaRSlots(r: unknown): unknown {
  return nth(3n, r);
}

/** Pair fields `(car cdr)` of a root record. */
export function xaAirSroaRElems(r: unknown): unknown {
  return nth(4n, r);
}

/** Header kind name of a scalar-replaceable raw allocation (raw i64/f64 struct or boxed vector), or nil. */
export function xaAirSroaHdrKind(hdr: unknown): unknown {
  const k = (hdr & 255n);
  if ((k === 152n)) {
    return "raw-i64-struct";
  } else if ((k === 120n)) {
    return "raw-f64-struct";
  } else if ((k === 104n)) {
    return "vec";
  } else {
    return null;
  }
}

/**
 * Static result of an `h.is` / `h.check` kind test on a root ('yes, 'no, or nil when undecided), evaluated exactly as
 * H-to-L lowers the test (`xa-air-h2l-kind-spec`): a pair has pointer tag 1, every other root pointer tag 5 and the
 * header subtag of its kind (so `vec` also holds for a raw struct), and a fresh record is never nil or a number.
 */
export function xaAirSroaKindTest(r: unknown, k: unknown): unknown {
  const spec = xaAirH2lKindSpec(k);
  const tag = xaAirSroaRTag(r);
  const hdr = xaAirSroaRHdr(r);
  const sub = ((hdr === null) ? null : (hdr & 248n));
  if ((spec === null)) {
    return null;
  } else if (al_eq(head(spec), sym("word"))) {
    return sym("no");
  } else if (al_eq(head(spec), sym("tag"))) {
    if (al_equal(tail(spec), tag)) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(head(spec), sym("subtags"))) {
    if ((al_equal(tag, 5n) && (!(sub === null)) && al_truthy(xaAirSroaIntInP(sub, tail(spec))))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else if (al_eq(head(spec), sym("number"))) {
    return sym("no");
  } else if (al_eq(head(spec), sym("list"))) {
    if (al_equal(tag, 1n)) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else {
    return null;
  }
}

/** Static truth of an `h.refine` / `h.check` fact on a root: kind and pointer-tag facts are decided, any other fact is not. */
export function xaAirSroaFactTest(r: unknown, f: unknown): unknown {
  if ((pairp(f) && al_equal(head(f), "kind"))) {
    return xaAirSroaKindTest(r, nth(1n, f));
  } else if ((pairp(f) && al_equal(head(f), "tag"))) {
    if (al_equal(nth(1n, f), xaAirSroaRTag(r))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  } else {
    return null;
  }
}

/** Adds one to `cnt[name]` for each `(var name)` of `ops` (block-reference arguments included) that `keys` holds. */
export function xaAirSroaCountRefs(ops: unknown, keys: unknown, cnt: unknown): unknown {
  if ((ops === null)) {
    return cnt;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("var"))) {
      const nm = nth(1n, op);
      const c = (cnt.get(nm) ?? null);
      return xaAirSroaCountRefs(tail(ops), keys, (keys.has(nm) ? mapPut(cnt, nm, al_wrap((((c === null) ? 0n : c) + 1n))) : cnt));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaCountRefs(xaAppendFast(nth(2n, op), tail(ops)), keys, cnt);
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaCountRefs(cons(nth(2n, op), tail(ops)), keys, cnt);
    } else {
      return xaAirSroaCountRefs(tail(ops), keys, cnt);
    }
  }
}

/** Pass A over one block: indexes `l.alloc` results as `name -> (blk idx size hdr)`. */
export function xaAirSroaScanAllocs(insts: unknown, i: unknown, n: unknown, b: unknown, allocs: unknown): unknown {
  if ((i >= n)) {
    return allocs;
  } else {
    const ins = al_vec_ref(insts, i);
    const args = xaAirInstArgs(ins);
    const d0 = xaAirSroaDst1(ins);
    const ok = (
      al_bool((!(d0 === null))) &&
      (
        al_equal(al_str(xaAirInstOp(ins)), "l.alloc") &&
        (
          al_bool((xaListLen(args) === 2n)) &&
          (
            al_bool((!(xaAirSroaImmInt(nth(0n, args)) === null))) &&
            al_bool((!(xaAirSroaImmInt(nth(1n, args)) === null)))
          )
        )
      )
    );
    return xaAirSroaScanAllocs(insts, al_wrap((i + 1n)), n, b, (
      al_truthy(ok)
        ? mapPut(allocs, d0, [b, i, xaAirSroaImmInt(nth(0n, args)), xaAirSroaImmInt(nth(1n, args))])
        : allocs
    ));
  }
}

/**
 * Pass B over one block: for every `l.alloc` pointer, records its `l.store`s `(b i type off val)` and `l.tag`s
 * `(b i dst tag)` and counts every reference. Returns `(stores tags refs)`.
 */
export function xaAirSroaScanPtrUses(insts: unknown, i: unknown, n: unknown, b: unknown, allocs: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const p = (pairp(args) ? xaAirSroaVname((al_equal(op, "l.tag") ? head(args) : nth(1n, args))) : null);
    const hit = (al_bool((!(p === null))) && al_bool(allocs.has(p)));
    const refs = xaAirSroaCountRefs(args, allocs, nth(2n, st));
    const stores = (
      (al_truthy(hit) &&
        al_equal(op, "l.store") &&
        (xaListLen(args) === 4n) &&
        (!(xaAirSroaImmType(nth(0n, args)) === null)) &&
        (!(xaAirSroaImmInt(nth(2n, args)) === null)))
        ? mapPut(nth(0n, st), p, cons(
          [b, i, xaAirSroaImmType(nth(0n, args)), xaAirSroaImmInt(nth(2n, args)), nth(3n, args)],
          ((nth(0n, st)).get(p) ?? null)
        ))
        : nth(0n, st)
    );
    const tags = (
      (al_truthy(hit) &&
        al_equal(op, "l.tag") &&
        (xaListLen(args) === 2n) &&
        (!(xaAirSroaDst1(ins) === null)) &&
        (!(xaAirSroaImmInt(nth(1n, args)) === null)))
        ? mapPut(nth(1n, st), p, cons([b, i, xaAirSroaDst1(ins), xaAirSroaImmInt(nth(1n, args))], ((nth(1n, st)).get(p) ?? null)))
        : nth(1n, st)
    );
    return xaAirSroaScanPtrUses(insts, al_wrap((i + 1n)), n, b, allocs, [stores, tags, refs]);
  }
}

/**
 * Folds a raw allocation's stores into a tagged-offset slot map plus the keys to delete, or nil when a store is not an
 * 8-byte aligned in-bounds i64/val/f64 field write between the allocation `ai` and the tag `ti` of block `ab`, writes a
 * slot twice, or stores a value no read can rematerialize.
 */
export function xaAirSroaStoreSlots(sts: unknown, ab: unknown, ai: unknown, ti: unknown, size: unknown, tag: unknown, slots: unknown, dels: unknown): unknown {
  if ((sts === null)) {
    return cons(slots, dels);
  } else {
    const s = head(sts);
    const ty = nth(2n, s);
    const off = nth(3n, s);
    const key = al_wrap((off - tag));
    if (((nth(0n, s) === ab) &&
      (nth(1n, s) > ai) &&
      (nth(1n, s) < ti) &&
      (al_equal(ty, "i64") || al_equal(ty, "val") || al_equal(ty, "f64")) &&
      (off >= 8n) &&
      (al_wrap((off + 8n)) <= size) &&
      (al_mod(off, 8n) === 0n) &&
      (!slots.has(key)) &&
      al_truthy(xaAirSroaOpOkP(nth(4n, s), ty)))) {
      return xaAirSroaStoreSlots(tail(sts), ab, ai, ti, size, tag, mapPut(slots, key, cons(ty, nth(4n, s))), cons(xaAirSroaKey(nth(0n, s), nth(1n, s)), dels));
    } else {
      return null;
    }
  }
}

/**
 * Root record `(name . record)` of one tagged raw allocation, or nil when its tag, header, stores or reference count
 * (every reference must be one of its own initializing stores or its single `l.tag`) disqualify it.
 */
export function xaAirSroaAllocRoot(p: unknown, ainfo: unknown, stores: unknown, tags: unknown, refs: unknown): unknown {
  const tg = (tags.get(p) ?? null);
  const sts = (stores.get(p) ?? null);
  const nref = (refs.get(p) ?? null);
  const ab = nth(0n, ainfo);
  const ai = nth(1n, ainfo);
  const size = nth(2n, ainfo);
  const hdr = nth(3n, ainfo);
  const kind = xaAirSroaHdrKind(hdr);
  if ((pairp(tg) &&
    (tail(tg) === null) &&
    (!(kind === null)) &&
    (nth(3n, head(tg)) === 5n) &&
    (nth(0n, head(tg)) === ab) &&
    (al_wrap(al_div(hdr, 256n)) === size) &&
    (!(nref === null)) &&
    (nref === al_wrap((xaListLen(sts) + 1n))))) {
    const sr = xaAirSroaStoreSlots(sts, ab, ai, nth(1n, head(tg)), size, 5n, new Map(), null);
    if ((sr === null)) {
      return null;
    } else {
      return cons(
        nth(2n, head(tg)),
        xaAirSroaMkRoot(kind, 5n, hdr, head(sr), null, p, xaAirSroaKey(ab, nth(1n, head(tg))), cons(xaAirSroaKey(ab, ai), tail(sr)))
      );
    }
  } else {
    return null;
  }
}

/** Element slots of an `h.vec.new` root (element k at tagged offset 11+8k), or nil when an element cannot be read back. */
export function xaAirSroaVecSlots(args: unknown, k: unknown, slots: unknown): unknown {
  if ((args === null)) {
    return slots;
  } else if ((!(al_truthy(xaAirSroaOpOkP(head(args), "val"))))) {
    return null;
  } else {
    return xaAirSroaVecSlots(tail(args), al_wrap((k + 1n)), mapPut(slots, al_wrap((11n + al_wrap((k * 8n)))), cons("val", head(args))));
  }
}

/** Root record of a fresh composite value instruction (`h.vec.new` boxed vector or `h.cons` pair), or nil. */
export function xaAirSroaValueRoot(op: unknown, args: unknown, key: unknown): unknown {
  if ((al_equal(op, "h.cons") &&
    (xaListLen(args) === 2n) &&
    al_truthy(xaAirSroaOpOkP(nth(0n, args), "val")) &&
    al_truthy(xaAirSroaOpOkP(nth(1n, args), "val")))) {
    return xaAirSroaMkRoot("pair", 1n, null, new Map(), args, null, key, null);
  } else if ((al_equal(op, "h.vec.new") && pairp(args))) {
    const n = xaListLen(args);
    const slots = xaAirSroaVecSlots(args, 0n, mapPut(new Map(), 3n, cons("i64", [sym("imm-i"), n])));
    if ((slots === null)) {
      return null;
    } else {
      return xaAirSroaMkRoot("vec", 5n, al_wrap((al_wrap((al_wrap((16n + al_wrap((n * 8n)))) * 256n)) + 104n)), slots, null, null, key, null);
    }
  } else {
    return null;
  }
}

/**
 * Pass C over one block: collects composite value roots, the `h.refine` / `h.check` forwarding pairs `(dst . src)` and
 * `h.const` integer and symbol constants. Returns `(roots names fwds)`.
 */
export function xaAirSroaScanValues(insts: unknown, i: unknown, n: unknown, b: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const d0 = xaAirSroaDst1(ins);
    const r = ((d0 === null) ? null : xaAirSroaValueRoot(op, args, xaAirSroaKey(b, i)));
    const src = ((d0 === null) ? null : (al_equal(op, "h.refine") ? xaAirSroaVname(head(args)) : (al_equal(op, "h.check") ? xaAirSroaVname(nth(1n, args)) : null)));
    return xaAirSroaScanValues(insts, al_wrap((i + 1n)), n, b, [
      ((r === null) ? nth(0n, acc) : mapPut(nth(0n, acc), d0, r)),
      ((r === null) ? nth(1n, acc) : cons(d0, nth(1n, acc))),
      ((src === null) ? nth(2n, acc) : cons(cons(d0, src), nth(2n, acc)))
    ]);
  }
}

/** Adds the raw allocation roots of `ps` (allocation pointer names) to `(roots names fwds)`. */
export function xaAirSroaAddAllocRoots(ps: unknown, allocs: unknown, st: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pr = xaAirSroaAllocRoot(head(ps), (allocs.get(head(ps)) ?? null), nth(0n, st), nth(1n, st), nth(2n, st));
    return xaAirSroaAddAllocRoots(tail(ps), allocs, st, (
      (pr === null)
        ? acc
        : [mapPut(nth(0n, acc), head(pr), tail(pr)), cons(head(pr), nth(1n, acc)), nth(2n, acc)]
    ));
  }
}

/** Discovery pass C over all blocks: composite value roots and forwarding pairs. Returns `(roots names fwds)`. */
export function xaAirSroaValuesLoop(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaValuesLoop(blocks, al_wrap((b + 1n)), nb, xaAirSroaScanValues(insts, 0n, al_len(insts), b, acc));
  }
}

/** Discovery pass B over all blocks (terminators included in the reference counts). Returns `(stores tags refs)`. */
export function xaAirSroaPtrLoop(blocks: unknown, b: unknown, nb: unknown, allocs: unknown, st: unknown): unknown {
  if ((b >= nb)) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const st1 = xaAirSroaScanPtrUses(insts, 0n, al_len(insts), b, allocs, st);
    const refs = xaAirSroaCountRefs(xaAirTermArgs(xaAirBlkTerm(blk)), allocs, nth(2n, st1));
    return xaAirSroaPtrLoop(blocks, al_wrap((b + 1n)), nb, allocs, [nth(0n, st1), nth(1n, st1), refs]);
  }
}

/** Collects the `l.alloc` pointers of all blocks as `name -> (blk idx size hdr)`. */
export function xaAirSroaAllocsLoop(blocks: unknown, b: unknown, nb: unknown, allocs: unknown): unknown {
  if ((b >= nb)) {
    return allocs;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaAllocsLoop(blocks, al_wrap((b + 1n)), nb, xaAirSroaScanAllocs(insts, 0n, al_len(insts), b, allocs));
  }
}

/** Runs candidate discovery over a function's blocks. Returns `(roots names fwds)`. */
export function xaAirSroaDiscover(blocks: unknown, nb: unknown): unknown {
  const acc = xaAirSroaValuesLoop(blocks, 0n, nb, [new Map(), null, null]);
  const allocs = xaAirSroaAllocsLoop(blocks, 0n, nb, new Map());
  if ((al_len(allocs) === 0n)) {
    return acc;
  } else {
    const st = xaAirSroaPtrLoop(blocks, 0n, nb, allocs, [new Map(), new Map(), new Map()]);
    return xaAirSroaAddAllocRoots(mapKeys(nth(1n, st)), allocs, st, acc);
  }
}

/** Records every block-reference target of `ops` (and its argument list) into `inc` (name -> list of arg lists). */
export function xaAirSroaEdges(ops: unknown, inc: unknown): unknown {
  if ((ops === null)) {
    return inc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaEdges(tail(ops), mapPut(inc, nth(1n, op), cons(nth(2n, op), (inc.get(nth(1n, op)) ?? null))));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaEdges(cons(nth(2n, op), tail(ops)), inc);
    } else {
      return xaAirSroaEdges(tail(ops), inc);
    }
  }
}

/** Marks block-reference targets of instruction operands (handlers) as ineligible for parameter aliasing. */
export function xaAirSroaInstTargets(insts: unknown, i: unknown, n: unknown, badt: unknown): unknown {
  if ((i >= n)) {
    return badt;
  } else {
    return xaAirSroaInstTargets(insts, al_wrap((i + 1n)), n, xaAirSroaMarkEdgeTargets(xaAirInstArgs(al_vec_ref(insts, i)), badt));
  }
}

/** Adds every block-reference target name of `ops` to the set `badt`. */
export function xaAirSroaMarkEdgeTargets(ops: unknown, badt: unknown): unknown {
  if ((ops === null)) {
    return badt;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaMarkEdgeTargets(tail(ops), mapPut(badt, nth(1n, op), true));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaMarkEdgeTargets(cons(nth(2n, op), tail(ops)), badt);
    } else {
      return xaAirSroaMarkEdgeTargets(tail(ops), badt);
    }
  }
}

/**
 * Builds `(inc . badt)`: the terminator edges into each block and the blocks whose parameters may not alias (entry,
 * handler blocks and instruction-level targets).
 */
export function xaAirSroaCfgLoop(blocks: unknown, b: unknown, nb: unknown, inc: unknown, badt: unknown): unknown {
  if ((b >= nb)) {
    return cons(inc, badt);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const badt1 = (
      ((b === 0n) || al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))
        ? mapPut(badt, xaAirBlkName(blk), true)
        : badt
    );
    return xaAirSroaCfgLoop(blocks, al_wrap((b + 1n)), nb, xaAirSroaEdges(xaAirTermArgs(xaAirBlkTerm(blk)), inc), xaAirSroaInstTargets(insts, 0n, al_len(insts), badt1));
  }
}

/** Forwards aliases through `h.refine` / `h.check` pairs. Returns `(alias . changed)`. */
export function xaAirSroaAliasFwds(fwds: unknown, alias: unknown, chg: unknown): unknown {
  if ((fwds === null)) {
    return cons(alias, chg);
  } else {
    const f = head(fwds);
    const r = (alias.get(tail(f)) ?? null);
    if (((r === null) || alias.has(head(f)))) {
      return xaAirSroaAliasFwds(tail(fwds), alias, chg);
    } else {
      return xaAirSroaAliasFwds(tail(fwds), mapPut(alias, head(f), r), true);
    }
  }
}

/** Common root of argument `j` over every incoming argument list, or nil when one is missing or not an alias of it. */
export function xaAirSroaCommonRoot(arglists: unknown, j: unknown, alias: unknown, root: unknown): unknown {
  if ((arglists === null)) {
    return root;
  } else {
    const nm = xaAirSroaVname(nth(j, head(arglists)));
    const r = ((nm === null) ? null : (alias.get(nm) ?? null));
    if (((r === null) || ((!(root === null)) && (!(al_equal(r, root)))))) {
      return null;
    } else {
      return xaAirSroaCommonRoot(tail(arglists), j, alias, r);
    }
  }
}

/**
 * Aliases each parameter of one block whose incoming arguments all alias one root; records it in `pmap`
 * (name -> (block . index)). Returns `(alias pmap changed)`.
 */
export function xaAirSroaAliasBparams(ps: unknown, j: unknown, bname: unknown, arglists: unknown, nps: unknown, alias: unknown, pmap: unknown, chg: unknown): unknown {
  if ((ps === null)) {
    return [alias, pmap, chg];
  } else {
    const nm = xaAirVParamName(head(ps));
    const r = ((alias.has(nm) || (arglists === null)) ? null : xaAirSroaCommonRoot(arglists, j, alias, null));
    const lensOk = xaAirSroaArgLensP(arglists, nps);
    if (((!(r === null)) && al_truthy(lensOk))) {
      return xaAirSroaAliasBparams(tail(ps), al_wrap((j + 1n)), bname, arglists, nps, mapPut(alias, nm, r), mapPut(pmap, nm, cons(bname, j)), true);
    } else {
      return xaAirSroaAliasBparams(tail(ps), al_wrap((j + 1n)), bname, arglists, nps, alias, pmap, chg);
    }
  }
}

/** True when every incoming argument list has exactly `n` entries. */
export function xaAirSroaArgLensP(arglists: unknown, n: unknown): unknown {
  if ((arglists === null)) {
    return true;
  } else if ((!(xaListLen(head(arglists)) === n))) {
    return null;
  } else {
    return xaAirSroaArgLensP(tail(arglists), n);
  }
}

/** One parameter-aliasing sweep over all eligible blocks. Returns `(alias pmap changed)`. */
export function xaAirSroaAliasBlocks(blocks: unknown, b: unknown, nb: unknown, inc: unknown, badt: unknown, alias: unknown, pmap: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [alias, pmap, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    if (((ps === null) || badt.has(bname))) {
      return xaAirSroaAliasBlocks(blocks, al_wrap((b + 1n)), nb, inc, badt, alias, pmap, chg);
    } else {
      const r = xaAirSroaAliasBparams(ps, 0n, bname, (inc.get(bname) ?? null), xaListLen(ps), alias, pmap, chg);
      return xaAirSroaAliasBlocks(blocks, al_wrap((b + 1n)), nb, inc, badt, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/**
 * Alias fixpoint over forwarding instructions and block parameters (bounded by `fuel` sweeps).
 * Returns `(alias . pmap)`, `alias` mapping every alias name (roots included) to its root name.
 */
export function xaAirSroaAliasFix(blocks: unknown, inc: unknown, badt: unknown, fwds: unknown, alias: unknown, pmap: unknown, fuel: bigint): unknown {
  const fr = xaAirSroaAliasFwds(fwds, alias, null);
  const br = xaAirSroaAliasBlocks(blocks, 0n, al_len(blocks), inc, badt, head(fr), pmap, null);
  if (((fuel > 0n) && (al_truthy(tail(fr)) || al_truthy(nth(2n, br))))) {
    return xaAirSroaAliasFix(blocks, inc, badt, fwds, nth(0n, br), nth(1n, br), al_wrap((fuel - 1n)));
  } else {
    return cons(nth(0n, br), nth(1n, br));
  }
}

/** Seeds the alias map with each root naming itself. */
export function xaAirSroaSeedAlias(names: unknown, alias: unknown): unknown {
  if ((names === null)) {
    return alias;
  } else {
    return xaAirSroaSeedAlias(tail(names), mapPut(alias, head(names), head(names)));
  }
}

/** Active root record of an operand (an alias of a root in `good`), or nil. */
export function xaAirSroaOpRoot(op: unknown, ctx: unknown, good: unknown): unknown {
  const nm = xaAirSroaVname(op);
  const rn = ((nm === null) ? null : ((nth(1n, ctx)).get(nm) ?? null));
  if (((!(rn === null)) && good.has(rn))) {
    return ((nth(0n, ctx)).get(rn) ?? null);
  } else {
    return null;
  }
}

/** Known i64 integer of an operand (`imm-i` or a propagated i64 constant), or nil. */
export function xaAirSroaCiOf(op: unknown, ci: unknown): unknown {
  const k = xaAirSroaImmInt(op);
  if ((!(k === null))) {
    return k;
  } else {
    const nm = xaAirSroaVname(op);
    if ((nm === null)) {
      return null;
    } else {
      return (ci.get(nm) ?? null);
    }
  }
}

/** Known val constant of an operand as `(i . k)` or `(s . name)`, or nil. */
export function xaAirSroaCvOf(op: unknown, cv: unknown): unknown {
  const tag = (pairp(op) ? head(op) : null);
  if (al_eq(tag, sym("imm-i"))) {
    if ((xaAirSroaImmInt(op) === null)) {
      return null;
    } else {
      return cons(sym("i"), nth(1n, op));
    }
  } else if (al_eq(tag, sym("imm-sym"))) {
    return cons(sym("s"), al_str(nth(1n, op)));
  } else if (al_eq(tag, sym("var"))) {
    return (cv.get(nth(1n, op)) ?? null);
  } else {
    return null;
  }
}

/** 2^k for 0 <= k < 62. */
export function xaAirSroaPow2(k: bigint, acc: bigint): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirSroaPow2(al_wrap((k - 1n)), al_wrap((acc * 2n)));
  }
}

/** Folds an `l.shr` / `l.and` of a non-negative known i64 by a small immediate, or nil. */
export function xaAirSroaFoldI64(op: unknown, args: unknown, ci: unknown): unknown {
  const a = xaAirSroaCiOf(nth(0n, args), ci);
  const k = xaAirSroaImmInt(nth(1n, args));
  if (((a === null) || (k === null) || (a < 0n) || (k < 0n))) {
    return null;
  } else if ((al_equal(op, "l.shr") && (k < 62n))) {
    return al_wrap(al_div(a, xaAirSroaPow2(k, 1n)));
  } else if (al_equal(op, "l.and")) {
    return (a & k);
  } else {
    return null;
  }
}

/** Folds an integer comparison of two non-negative known i64 operands to 'true / 'false, or nil. */
export function xaAirSroaFoldCmp(op: unknown, args: unknown, ci: unknown): unknown {
  const a = xaAirSroaCiOf(nth(0n, args), ci);
  const b = xaAirSroaCiOf(nth(1n, args), ci);
  if (((a === null) || (b === null) || (a < 0n) || (b < 0n))) {
    return null;
  } else {
    const r = (al_equal(op, "l.eq") ? al_bool((a === b)) : (al_equal(op, "l.ne") ? al_bool((!(a === b))) : ((al_equal(op, "l.uge") || al_equal(op, "l.ge")) ? al_bool((a >= b)) : ((al_equal(op, "l.ugt") || al_equal(op, "l.gt")) ? al_bool((a > b)) : ((al_equal(op, "l.ule") || al_equal(op, "l.le")) ? al_bool((a <= b)) : ((al_equal(op, "l.ult") || al_equal(op, "l.lt")) ? al_bool((a < b)) : sym("none")))))));
    if (al_eq(r, sym("none"))) {
      return null;
    } else if (al_truthy(r)) {
      return sym("true");
    } else {
      return sym("false");
    }
  }
}

/** Folds a fixnum comparison or identity test of two known val constants to 'true / 'false, or nil. */
export function xaAirSroaFoldVcmp(op: unknown, args: unknown, cv: unknown): unknown {
  const a = xaAirSroaCvOf(nth(0n, args), cv);
  const b = xaAirSroaCvOf(nth(1n, args), cv);
  if (((a === null) || (b === null))) {
    return null;
  } else if (al_equal(op, "h.eq")) {
    if ((al_eq(head(a), head(b)) && al_equal(tail(a), tail(b)))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if ((!(al_eq(head(a), sym("i")) && al_eq(head(b), sym("i"))))) {
    return null;
  } else if (al_equal(op, "h.fx.eq")) {
    if ((tail(a) === tail(b))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if (al_equal(op, "h.fx.lt")) {
    if ((tail(a) < tail(b))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if (al_equal(op, "h.fx.le")) {
    if ((tail(a) <= tail(b))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if (al_equal(op, "h.fx.gt")) {
    if ((tail(a) > tail(b))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if (al_equal(op, "h.fx.ge")) {
    if ((tail(a) >= tail(b))) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else {
    return null;
  }
}

/**
 * Field operand a read of root `r` yields, or nil: `l.load` (type `ty`, tagged offset), `h.car` / `h.cdr`, or
 * `h.vec.ref` with a known non-negative index. A header read is resolved separately.
 */
export function xaAirSroaFieldOp(r: unknown, op: unknown, args: unknown, ci: unknown, cv: unknown): unknown {
  if (al_equal(op, "l.load")) {
    const ty = xaAirSroaImmType(nth(0n, args));
    const off = xaAirSroaImmInt(nth(2n, args));
    const s = (
      ((ty === null) || (off === null) || (!(xaListLen(args) === 3n)))
        ? null
        : (xaAirSroaRSlots(r).get(off) ?? null)
    );
    if ((pairp(s) && al_equal(head(s), ty))) {
      return tail(s);
    } else {
      return null;
    }
  } else if ((al_equal(op, "h.car") && al_equal(xaAirSroaRKind(r), "pair"))) {
    return nth(0n, xaAirSroaRElems(r));
  } else if ((al_equal(op, "h.cdr") && al_equal(xaAirSroaRKind(r), "pair"))) {
    return nth(1n, xaAirSroaRElems(r));
  } else if ((al_equal(op, "h.vec.ref") && al_equal(xaAirSroaRKind(r), "vec") && (xaListLen(args) === 2n))) {
    const kc = xaAirSroaCvOf(nth(1n, args), cv);
    const k = ((pairp(kc) && al_eq(head(kc), sym("i"))) ? tail(kc) : null);
    const s = (
      ((k === null) || (k < 0n))
        ? null
        : (xaAirSroaRSlots(r).get(al_wrap((11n + al_wrap((k * 8n))))) ?? null)
    );
    if ((pairp(s) && al_equal(head(s), "val"))) {
      return tail(s);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when an `l.load` of root `r` reads its header word. */
export function xaAirSroaHdrLoadP(r: unknown, args: unknown): unknown {
  return (
    al_bool((!(xaAirSroaRHdr(r) === null))) &&
    (
      al_bool((xaListLen(args) === 3n)) &&
      (
        al_equal(xaAirSroaImmType(nth(0n, args)), "i64") &&
        al_equal(xaAirSroaImmInt(nth(2n, args)), al_wrap((0n - xaAirSroaRTag(r))))
      )
    )
  );
}

/** Vector length of an active vector root, from its length slot, or nil. */
export function xaAirSroaVecLen(r: unknown): unknown {
  const s = (xaAirSroaRSlots(r).get(3n) ?? null);
  if ((al_equal(xaAirSroaRKind(r), "vec") && pairp(s) && al_equal(head(s), "i64"))) {
    return xaAirSroaImmInt(tail(s));
  } else {
    return null;
  }
}

/**
 * Records the constant facts one instruction defines given the active roots: header and field reads, kind tests,
 * vector lengths and the comparisons over them. Returns `(ci cv cb)`.
 */
export function xaAirSroaConstInst(ins: unknown, ctx: unknown, good: unknown, cs: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const d0 = xaAirSroaDst1(ins);
  const ci = nth(0n, cs);
  const cv = nth(1n, cs);
  const cb = nth(2n, cs);
  const r0 = (pairp(args) ? xaAirSroaOpRoot(head(args), ctx, good) : null);
  const r1 = ((pairp(args) && pairp(tail(args))) ? xaAirSroaOpRoot(nth(1n, args), ctx, good) : null);
  if (((d0 === null) || ci.has(d0) || cv.has(d0) || cb.has(d0))) {
    return cs;
  } else if (al_equal(op, "h.const")) {
    const c = xaAirSroaCvOf(head(args), cv);
    if ((c === null)) {
      return cs;
    } else {
      return [ci, mapPut(cv, d0, c), cb];
    }
  } else if (((!(r1 === null)) && al_equal(op, "l.load") && al_truthy(xaAirSroaHdrLoadP(r1, args)))) {
    return [mapPut(ci, d0, xaAirSroaRHdr(r1)), cv, cb];
  } else if (((!(r1 === null)) && al_equal(op, "l.load"))) {
    const f = xaAirSroaFieldOp(r1, op, args, ci, cv);
    const ty = xaAirSroaImmType(nth(0n, args));
    if ((f === null)) {
      return cs;
    } else if (al_equal(ty, "i64")) {
      const k = xaAirSroaCiOf(f, ci);
      if ((k === null)) {
        return cs;
      } else {
        return [mapPut(ci, d0, k), cv, cb];
      }
    } else if (al_equal(ty, "val")) {
      const c = xaAirSroaCvOf(f, cv);
      if ((c === null)) {
        return cs;
      } else {
        return [ci, mapPut(cv, d0, c), cb];
      }
    } else {
      return cs;
    }
  } else if (((!(r1 === null)) && al_equal(op, "h.is") && al_eq(xaAirVOpTag(head(args)), sym("imm-kind")))) {
    const k = xaAirSroaKindTest(r1, al_str(nth(1n, head(args))));
    if ((k === null)) {
      return cs;
    } else {
      return [ci, cv, mapPut(cb, d0, (al_eq(k, sym("yes")) ? sym("true") : sym("false")))];
    }
  } else if (((!(r0 === null)) && al_equal(op, "h.null?"))) {
    return [ci, cv, mapPut(cb, d0, sym("false"))];
  } else if (((!(r0 === null)) && al_equal(op, "h.vec.len"))) {
    const n = xaAirSroaVecLen(r0);
    if ((n === null)) {
      return cs;
    } else {
      return [ci, mapPut(cv, d0, cons(sym("i"), n)), cb];
    }
  } else if (((!(r0 === null)) &&
    (al_equal(op, "h.car") || al_equal(op, "h.cdr") || al_equal(op, "h.vec.ref")))) {
    const f = xaAirSroaFieldOp(r0, op, args, ci, cv);
    const c = ((f === null) ? null : xaAirSroaCvOf(f, cv));
    if ((c === null)) {
      return cs;
    } else {
      return [ci, mapPut(cv, d0, c), cb];
    }
  } else if ((al_equal(op, "l.shr") || al_equal(op, "l.and"))) {
    const k = xaAirSroaFoldI64(op, args, ci);
    if ((k === null)) {
      return cs;
    } else {
      return [mapPut(ci, d0, k), cv, cb];
    }
  } else if (((al_len(op) > 2n) && al_equal(al_sub(op, 0n, 2n), "l.") && (xaListLen(args) === 2n))) {
    const t1 = xaAirSroaFoldCmp(op, args, ci);
    if ((t1 === null)) {
      return cs;
    } else {
      return [ci, cv, mapPut(cb, d0, t1)];
    }
  } else if (((al_len(op) > 2n) && al_equal(al_sub(op, 0n, 2n), "h.") && (xaListLen(args) === 2n))) {
    const t1 = xaAirSroaFoldVcmp(op, args, cv);
    if ((t1 === null)) {
      return cs;
    } else {
      return [ci, cv, mapPut(cb, d0, t1)];
    }
  } else {
    return cs;
  }
}

/** Constant sweep over one block's instructions. */
export function xaAirSroaConstInsts(insts: unknown, i: unknown, n: unknown, ctx: unknown, good: unknown, cs: unknown): unknown {
  if ((i >= n)) {
    return cs;
  } else {
    return xaAirSroaConstInsts(insts, al_wrap((i + 1n)), n, ctx, good, xaAirSroaConstInst(al_vec_ref(insts, i), ctx, good, cs));
  }
}

/** Constant sweeps over all blocks, repeated (bounded by `fuel`) until no new fact appears. Returns `(ci cv cb)`. */
export function xaAirSroaConsts(blocks: unknown, b: unknown, nb: unknown, ctx: unknown, good: unknown, cs: unknown, fuel: bigint, n0: bigint): unknown {
  if ((b >= nb)) {
    const n1 = al_wrap((al_len(nth(0n, cs)) + al_wrap((al_len(nth(1n, cs)) + al_len(nth(2n, cs))))));
    if (((fuel > 0n) && (!(n1 === n0)))) {
      return xaAirSroaConsts(blocks, 0n, nb, ctx, good, cs, al_wrap((fuel - 1n)), n1);
    } else {
      return cs;
    }
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaConsts(blocks, al_wrap((b + 1n)), nb, ctx, good, xaAirSroaConstInsts(insts, 0n, al_len(insts), ctx, good, cs), fuel, n0);
  }
}

/** Successor block names of one block under the decided branches of `cb` (instruction-level targets included). */
export function xaAirSroaSuccNames(blk: unknown, cb: unknown): unknown {
  const term = xaAirOptCfoldTerm(xaAirBlkTerm(blk), cb);
  const insts = xaAirBlkInsts(blk);
  return xaAirSroaInstSuccs(insts, 0n, al_len(insts), xaAirSroaEdgeNames(xaAirTermArgs(term), null));
}

/** Appends the instruction-level block-reference targets of `insts` to `acc`. */
export function xaAirSroaInstSuccs(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirSroaInstSuccs(insts, al_wrap((i + 1n)), n, xaAirSroaEdgeNames(xaAirInstArgs(al_vec_ref(insts, i)), acc));
  }
}

/** Prepends the block-reference target names of `ops` to `acc`. */
export function xaAirSroaEdgeNames(ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaEdgeNames(tail(ops), cons(nth(1n, op), acc));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaEdgeNames(cons(nth(2n, op), tail(ops)), acc);
    } else {
      return xaAirSroaEdgeNames(tail(ops), acc);
    }
  }
}

/** Worklist reachability from the entry block over decided edges. Returns the set of reachable block names. */
export function xaAirSroaReach(work: unknown, blocks: unknown, blkidx: unknown, cb: unknown, seen: unknown): unknown {
  if ((work === null)) {
    return seen;
  } else {
    const nm = head(work);
    if (seen.has(nm)) {
      return xaAirSroaReach(tail(work), blocks, blkidx, cb, seen);
    } else {
      const bi = (blkidx.get(nm) ?? null);
      if ((bi === null)) {
        return xaAirSroaReach(tail(work), blocks, blkidx, cb, seen);
      } else {
        return xaAirSroaReach(xaAppendFast(xaAirSroaSuccNames(al_vec_ref(blocks, bi), cb), tail(work)), blocks, blkidx, cb, mapPut(seen, nm, true));
      }
    }
  }
}

/**
 * Positions of the operands of `args` that alias an active root, as a list of `(pos . root-name)`. An alias nested in
 * a `blk-ref` or `sw-arm` operand (an `h.case` target argument) gets position -1, which no use action accepts.
 */
export function xaAirSroaAliasArgs(args: unknown, j: unknown, ctx: unknown, good: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const op = head(args);
    const tag = (pairp(op) ? head(op) : null);
    const nm = xaAirSroaVname(op);
    const rn = ((nm === null) ? null : ((nth(1n, ctx)).get(nm) ?? null));
    return xaAirSroaAliasArgs(tail(args), al_wrap((j + 1n)), ctx, good, ((al_eq(tag, sym("blk-ref")) || al_eq(tag, sym("sw-arm"))) ? xaAirSroaAliasNested([op], ctx, good, acc) : (((!(rn === null)) && good.has(rn)) ? cons(cons(j, rn), acc) : acc)));
  }
}

/** Worklist walk of nested `blk-ref` / `sw-arm` operands: every active alias found is recorded at position -1. */
export function xaAirSroaAliasNested(ops: unknown, ctx: unknown, good: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    const nm = xaAirSroaVname(op);
    const rn = ((nm === null) ? null : ((nth(1n, ctx)).get(nm) ?? null));
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaAliasNested(xaAppendFast(nth(2n, op), tail(ops)), ctx, good, acc);
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaAliasNested(cons(nth(2n, op), tail(ops)), ctx, good, acc);
    } else if (((!(rn === null)) && good.has(rn))) {
      return xaAirSroaAliasNested(tail(ops), ctx, good, cons(cons(-1n, rn), acc));
    } else {
      return xaAirSroaAliasNested(tail(ops), ctx, good, acc);
    }
  }
}

/** Marks every root of a `(pos . root)` list bad. */
export function xaAirSroaMarkBad(hits: unknown, bad: unknown): unknown {
  if ((hits === null)) {
    return bad;
  } else {
    return xaAirSroaMarkBad(tail(hits), mapPut(bad, tail(head(hits)), true));
  }
}

/**
 * Rewrite action for one use of root `r` at operand `pos` of instruction `ins`, or nil when the use escapes:
 * 'del (a decided forwarding check whose result `alias` maps to the same root `rn`), `(rep inst)` or
 * `(val dst type operand)` for a field read.
 */
export function xaAirSroaUseAction(r: unknown, rn: unknown, pos: unknown, ins: unknown, cs: unknown, alias: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const src = xaAirInstSrc(ins);
  const ci = nth(0n, cs);
  const cv = nth(1n, cs);
  if ((pos < 0n)) {
    return null;
  } else if ((!(pairp(dsts) && (tail(dsts) === null)))) {
    return null;
  } else if (((al_equal(op, "h.refine") || al_equal(op, "h.check")) &&
    (!(al_equal((alias.get(xaAirVDstName(head(dsts))) ?? null), rn))))) {
    return null;
  } else if ((al_equal(op, "h.refine") && (pos === 0n) && al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-fact")))) {
    if (al_eq(xaAirSroaFactTest(r, nth(1n, nth(1n, args))), sym("yes"))) {
      return sym("del");
    } else {
      return null;
    }
  } else if ((al_equal(op, "h.check") && (pos === 1n) && al_eq(xaAirVOpTag(head(args)), sym("imm-kind")))) {
    if (al_eq(xaAirSroaKindTest(r, al_str(nth(1n, head(args)))), sym("yes"))) {
      return sym("del");
    } else {
      return null;
    }
  } else if ((al_equal(op, "h.is") && (pos === 1n) && al_eq(xaAirVOpTag(head(args)), sym("imm-kind")))) {
    const k = xaAirSroaKindTest(r, al_str(nth(1n, head(args))));
    if ((k === null)) {
      return null;
    } else {
      return [sym("rep"), xaAirOptHB1FoldInst(dsts, src, null, al_eq(k, sym("yes")))];
    }
  } else if ((al_equal(op, "h.null?") && (pos === 0n))) {
    return [sym("rep"), xaAirOptHB1FoldInst(dsts, src, null, null)];
  } else if ((al_equal(op, "l.load") && (pos === 1n) && al_truthy(xaAirSroaHdrLoadP(r, args)))) {
    return [
      sym("rep"),
      xaAirMkInst(dsts, "l.add", [[sym("imm-i"), xaAirSroaRHdr(r)], [sym("imm-i"), 0n]], null, src, null)
    ];
  } else if ((al_equal(op, "h.vec.len") && (pos === 0n) && (!(xaAirSroaVecLen(r) === null)))) {
    const c = [sym("imm-i"), xaAirSroaVecLen(r)];
    return [sym("rep"), xaAirMkInst(dsts, "h.const", [c], ["fix"], src, null)];
  } else if (((al_equal(op, "l.load") && (pos === 1n)) ||
    ((pos === 0n) && (al_equal(op, "h.car") || al_equal(op, "h.cdr") || al_equal(op, "h.vec.ref"))))) {
    const f = xaAirSroaFieldOp(r, op, args, ci, cv);
    const ty = (al_equal(op, "l.load") ? xaAirSroaImmType(nth(0n, args)) : "val");
    if ((f === null)) {
      return null;
    } else {
      return [sym("val"), xaAirVDstName(head(dsts)), ty, f];
    }
  } else {
    return null;
  }
}

/**
 * Classifies the instructions of one reachable block. Returns `(bad acts)`, `acts` mapping a root name to its list of
 * `(key . action)`.
 */
export function xaAirSroaClassifyInsts(insts: unknown, i: unknown, n: unknown, b: unknown, ctx: unknown, good: unknown, cs: unknown, bad: unknown, acts: unknown): unknown {
  if ((i >= n)) {
    return [bad, acts];
  } else {
    const ins = al_vec_ref(insts, i);
    const hits = xaAirSroaAliasArgs(xaAirInstArgs(ins), 0n, ctx, good, null);
    if ((hits === null)) {
      return xaAirSroaClassifyInsts(insts, al_wrap((i + 1n)), n, b, ctx, good, cs, bad, acts);
    } else if (pairp(tail(hits))) {
      return xaAirSroaClassifyInsts(insts, al_wrap((i + 1n)), n, b, ctx, good, cs, xaAirSroaMarkBad(hits, bad), acts);
    } else {
      const rn = tail(head(hits));
      const a = xaAirSroaUseAction(((nth(0n, ctx)).get(rn) ?? null), rn, head(head(hits)), ins, cs, nth(1n, ctx));
      if ((a === null)) {
        return xaAirSroaClassifyInsts(insts, al_wrap((i + 1n)), n, b, ctx, good, cs, mapPut(bad, rn, true), acts);
      } else {
        return xaAirSroaClassifyInsts(insts, al_wrap((i + 1n)), n, b, ctx, good, cs, bad, mapPut(acts, rn, cons(cons(xaAirSroaKey(b, i), a), (acts.get(rn) ?? null))));
      }
    }
  }
}

/**
 * Checks the block-reference arguments of a reachable terminator: an active alias may only flow into a parameter that
 * aliases the same root. Returns the updated bad set.
 */
export function xaAirSroaClassifyEdge(bname: unknown, args: unknown, j: unknown, ctx: unknown, good: unknown, bad: unknown): unknown {
  if ((args === null)) {
    return bad;
  } else {
    const nm = xaAirSroaVname(head(args));
    const rn = ((nm === null) ? null : ((nth(1n, ctx)).get(nm) ?? null));
    const pn = xaAirSroaParamNameAt(ctx, bname, j);
    const ok = (
      (rn === null)
        ? true
        : (
          (!good.has(rn))
            ? true
            : (
              ((!(pn === null)) && (nth(4n, ctx)).has(pn) && al_equal(((nth(1n, ctx)).get(pn) ?? null), rn))
                ? true
                : xaAirSroaGrpEdgeP(ctx, good, pn, rn)
            )
        )
    );
    return xaAirSroaClassifyEdge(bname, tail(args), al_wrap((j + 1n)), ctx, good, (al_truthy(ok) ? bad : mapPut(bad, rn, true)));
  }
}

/** True when root `rn` may flow into active phi-group parameter `pn`: a parameter or feeding root of the same group. */
export function xaAirSroaGrpEdgeP(ctx: unknown, good: unknown, pn: unknown, rn: unknown): unknown {
  const gid = ((pn === null) ? null : ((nth(6n, ctx)).get(pn) ?? null));
  return (
    (!(gid === null))
      ? (
        good.has(pn)
          ? (
            al_equal(((nth(6n, ctx)).get(rn) ?? null), gid)
              ? true
              : xaAirSroaIntInP(gid, ((nth(7n, ctx)).get(rn) ?? null))
          )
          : null
      )
      : null
  );
}

/** Name of parameter `j` of block `bname`, or nil. */
export function xaAirSroaParamNameAt(ctx: unknown, bname: unknown, j: unknown): unknown {
  const bi = ((nth(3n, ctx)).get(bname) ?? null);
  if ((bi === null)) {
    return null;
  } else {
    const p = nth(j, xaAirBlkParams(al_vec_ref(nth(2n, ctx), bi)));
    if ((p === null)) {
      return null;
    } else {
      return xaAirVParamName(p);
    }
  }
}

/** Checks all operands of a reachable terminator (decided branches folded first): a direct alias operand escapes. */
export function xaAirSroaClassifyTerm(ops: unknown, ctx: unknown, good: unknown, bad: unknown): unknown {
  if ((ops === null)) {
    return bad;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaClassifyTerm(tail(ops), ctx, good, xaAirSroaClassifyEdge(nth(1n, op), nth(2n, op), 0n, ctx, good, bad));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaClassifyTerm(cons(nth(2n, op), tail(ops)), ctx, good, bad);
    } else {
      return xaAirSroaClassifyTerm(tail(ops), ctx, good, xaAirSroaMarkBad(xaAirSroaAliasArgs([op], 0n, ctx, good, null), bad));
    }
  }
}

/** Classifies every reachable block. Returns `(bad acts)`. */
export function xaAirSroaClassify(blocks: unknown, b: unknown, nb: unknown, ctx: unknown, good: unknown, cs: unknown, reach: unknown, bad: unknown, acts: unknown): unknown {
  if ((b >= nb)) {
    return [bad, acts];
  } else {
    const blk = al_vec_ref(blocks, b);
    if ((!reach.has(xaAirBlkName(blk)))) {
      return xaAirSroaClassify(blocks, al_wrap((b + 1n)), nb, ctx, good, cs, reach, bad, acts);
    } else {
      const insts = xaAirBlkInsts(blk);
      const r = xaAirSroaClassifyInsts(insts, 0n, al_len(insts), b, ctx, good, cs, bad, acts);
      const term = xaAirOptCfoldTerm(xaAirBlkTerm(blk), nth(2n, cs));
      const bad2 = xaAirSroaClassifyTerm(xaAirTermArgs(term), ctx, good, nth(0n, r));
      return xaAirSroaClassify(blocks, al_wrap((b + 1n)), nb, ctx, good, cs, reach, bad2, nth(1n, r));
    }
  }
}

/** Removes the roots of `names` that `bad` holds from the active set. Returns `(good . removed-any)`. */
export function xaAirSroaDropBad(names: unknown, bad: unknown, good: unknown, chg: unknown): unknown {
  if ((names === null)) {
    return cons(good, chg);
  } else if ((bad.has(head(names)) && good.has(head(names)))) {
    return xaAirSroaDropBad(tail(names), bad, mapDel(good, head(names)), true);
  } else {
    return xaAirSroaDropBad(tail(names), bad, good, chg);
  }
}

/**
 * Shrinks the active root set to a fixed point: constant facts and reachability come from the active roots only, and a
 * root with an escaping use in a reachable block leaves the set. Returns `(good cs reach acts)`.
 */
export function xaAirSroaSolve(ctx: unknown, good: unknown, fuel: bigint): unknown {
  const blocks = nth(2n, ctx);
  const nb = al_len(blocks);
  const cs = xaAirSroaConsts(blocks, 0n, nb, ctx, good, [new Map(), new Map(), new Map()], 6n, 0n);
  const reach = xaAirSroaReach([xaAirBlkName(al_vec_ref(blocks, 0n))], blocks, nth(3n, ctx), nth(2n, cs), new Map());
  const cr = xaAirSroaClassify(blocks, 0n, nb, ctx, good, cs, reach, new Map(), new Map());
  const dr = xaAirSroaDropBad(nth(5n, ctx), nth(0n, cr), good, null);
  const gp = xaAirSroaGrpProp(mapKeys(nth(8n, ctx)), nth(8n, ctx), head(dr), null);
  const chg = al_or(tail(dr), () => tail(gp));
  if ((al_truthy(chg) && (fuel > 0n) && (al_len(head(gp)) > 0n))) {
    return xaAirSroaSolve(ctx, head(gp), al_wrap((fuel - 1n)));
  } else {
    return [(al_truthy(chg) ? new Map() : good), cs, reach, nth(1n, cr)];
  }
}

/**
 * Drops every parameter of a phi group that has a parameter or feeding root outside the active set. Returns
 * `(good . removed-any)`.
 */
export function xaAirSroaGrpProp(gids: unknown, gmem: unknown, good: unknown, chg: unknown): unknown {
  if ((gids === null)) {
    return cons(good, chg);
  } else {
    const m = (gmem.get(head(gids)) ?? null);
    const dead = (
      al_bool((!(al_truthy(xaAirSroaAllInP(head(m), good))))) ||
      al_bool((!(al_truthy(xaAirSroaAllInP(tail(m), good)))))
    );
    const live = xaAirSroaAnyInP(head(m), good);
    if ((al_truthy(dead) && al_truthy(live))) {
      return xaAirSroaGrpProp(tail(gids), gmem, xaAirSroaDelAll(head(m), good), true);
    } else {
      return xaAirSroaGrpProp(tail(gids), gmem, good, chg);
    }
  }
}

/** True when the set `s` holds every name of `xs`. */
export function xaAirSroaAllInP(xs: unknown, s: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!s.has(head(xs)))) {
    return null;
  } else {
    return xaAirSroaAllInP(tail(xs), s);
  }
}

/** True when the set `s` holds some name of `xs`. */
export function xaAirSroaAnyInP(xs: unknown, s: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (s.has(head(xs))) {
    return true;
  } else {
    return xaAirSroaAnyInP(tail(xs), s);
  }
}

/** Removes every name of `xs` from the set `s`. */
export function xaAirSroaDelAll(xs: unknown, s: unknown): unknown {
  if ((xs === null)) {
    return s;
  } else {
    return xaAirSroaDelAll(tail(xs), (s.has(head(xs)) ? mapDel(s, head(xs)) : s));
  }
}

/**
 * Builds the rewrite tables of the surviving roots: `(act subst dead drop)` with `act` (key -> action), `subst`
 * (field read dst -> variable), `dead` (alias names) and `drop` (block name -> dropped parameter indices).
 */
export function xaAirSroaPlan(names: unknown, ctx: unknown, good: unknown, acts: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else {
    const rn = head(names);
    if ((!good.has(rn))) {
      return xaAirSroaPlan(tail(names), ctx, good, acts, tbl);
    } else {
      const r = ((nth(0n, ctx)).get(rn) ?? null);
      const act0 = xaAirSroaPlanDels(cons(nth(6n, r), nth(7n, r)), nth(0n, tbl));
      const st = xaAirSroaPlanActs((acts.get(rn) ?? null), act0, nth(1n, tbl));
      return xaAirSroaPlan(tail(names), ctx, good, acts, [head(st), tail(st), nth(2n, tbl), nth(3n, tbl)]);
    }
  }
}

/** Marks the defining, allocation and store instruction keys of a surviving root for deletion. */
export function xaAirSroaPlanDels(keys: unknown, act: unknown): unknown {
  if ((keys === null)) {
    return act;
  } else if ((head(keys) === null)) {
    return xaAirSroaPlanDels(tail(keys), act);
  } else {
    return xaAirSroaPlanDels(tail(keys), mapPut(act, head(keys), sym("del")));
  }
}

/** Adds one root's use actions to `act`, routing variable field reads into `subst`. Returns `(act . subst)`. */
export function xaAirSroaPlanActs(as: unknown, act: unknown, subst: unknown): unknown {
  if ((as === null)) {
    return cons(act, subst);
  } else {
    const k = head(head(as));
    const a = tail(head(as));
    if ((pairp(a) && al_eq(head(a), sym("val")) && al_eq(xaAirVOpTag(nth(3n, a)), sym("var")))) {
      return xaAirSroaPlanActs(tail(as), mapPut(act, k, sym("del")), mapPut(subst, nth(1n, a), nth(3n, a)));
    } else {
      return xaAirSroaPlanActs(tail(as), mapPut(act, k, a), subst);
    }
  }
}

/** Collects the dead alias names and dropped block parameters of the surviving roots by walking the alias names. */
export function xaAirSroaPlanAliases(anames: unknown, ctx: unknown, good: unknown, dead: unknown, drop: unknown): unknown {
  if ((anames === null)) {
    return cons(dead, drop);
  } else {
    const nm = head(anames);
    const rn = ((nth(1n, ctx)).get(nm) ?? null);
    const pp = ((nth(4n, ctx)).get(nm) ?? null);
    if ((!good.has(rn))) {
      return xaAirSroaPlanAliases(tail(anames), ctx, good, dead, drop);
    } else {
      return xaAirSroaPlanAliases(tail(anames), ctx, good, mapPut(dead, nm, true), ((pp === null) ? drop : mapPut(drop, head(pp), cons(tail(pp), (drop.get(head(pp)) ?? null)))));
    }
  }
}

/** Resolves an operand through the substitution map (bounded chain walk). */
export function xaAirSroaResolve(op: unknown, subst: unknown, fuel: bigint): unknown {
  const nm = xaAirSroaVname(op);
  const rep = ((nm === null) ? null : (subst.get(nm) ?? null));
  if (((rep === null) || (fuel <= 0n))) {
    return op;
  } else {
    return xaAirSroaResolve(rep, subst, al_wrap((fuel - 1n)));
  }
}

/** True when integer `j` occurs in list `xs`. */
export function xaAirSroaIntInP(j: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === j)) {
    return true;
  } else {
    return xaAirSroaIntInP(j, tail(xs));
  }
}

/** Substitutes operands under the plan `tbl`, dropping or expanding the arguments of removed or split parameters. */
export function xaAirSroaSubstOps(ops: unknown, tbl: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    return xaAirSroaSubstOps(tail(ops), tbl, cons(
      (al_eq(tag, sym("var")) ? xaAirSroaResolve(op, nth(1n, tbl), 64n) : (al_eq(tag, sym("blk-ref")) ? xaAirSroaSubstBlkRef(op, tbl) : ((al_eq(tag, sym("sw-arm")) && al_eq(xaAirVOpTag(nth(2n, op)), sym("blk-ref"))) ? [sym("sw-arm"), nth(1n, op), xaAirSroaSubstBlkRef(nth(2n, op), tbl)] : op))),
      acc
    ));
  }
}

/** Block reference with the arguments of its target's removed parameters dropped, split ones expanded, rest substituted. */
export function xaAirSroaSubstBlkRef(op: unknown, tbl: unknown): unknown {
  return [
    sym("blk-ref"),
    nth(1n, op),
    xaAirSroaDropArgs(nth(2n, op), 0n, ((nth(3n, tbl)).get(nth(1n, op)) ?? null), ((nth(4n, tbl)).get(nth(1n, op)) ?? null), tbl, null)
  ];
}

/** Block-reference argument list without the dropped indices `dj`, split indices `sp` expanded, the rest substituted. */
export function xaAirSroaDropArgs(args: unknown, j: unknown, dj: unknown, sp: unknown, tbl: unknown, acc: unknown): unknown {
  const se = ((args === null) ? null : xaAirSroaAssq(j, sp));
  if ((args === null)) {
    return reverse(acc);
  } else if (al_truthy(xaAirSroaIntInP(j, dj))) {
    return xaAirSroaDropArgs(tail(args), al_wrap((j + 1n)), dj, sp, tbl, acc);
  } else if ((!(se === null))) {
    return xaAirSroaDropArgs(tail(args), al_wrap((j + 1n)), dj, sp, tbl, xaAirSroaExpand(head(args), tail(se), tbl, acc));
  } else {
    return xaAirSroaDropArgs(tail(args), al_wrap((j + 1n)), dj, sp, tbl, cons(xaAirSroaResolve(head(args), nth(1n, tbl), 64n), acc));
  }
}

/** Entry `(j . specs)` of a split list, or nil. */
export function xaAirSroaAssq(j: unknown, sp: unknown): unknown {
  if ((sp === null)) {
    return null;
  } else if ((head(head(sp)) === j)) {
    return head(sp);
  } else {
    return xaAirSroaAssq(j, tail(sp));
  }
}

/** Pushes the field operands (spec order) of the root an argument into a split parameter aliases onto `acc`. */
export function xaAirSroaExpand(op: unknown, specs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return acc;
  } else {
    const ctx = nth(5n, tbl);
    const r = ((nth(0n, ctx)).get(((nth(1n, ctx)).get(xaAirSroaVname(op)) ?? null)) ?? null);
    const k = nth(0n, head(specs));
    const f = ((k === -1n) ? nth(0n, xaAirSroaRElems(r)) : ((k === -2n) ? nth(1n, xaAirSroaRElems(r)) : tail((xaAirSroaRSlots(r).get(k) ?? null))));
    return xaAirSroaExpand(op, tail(specs), tbl, cons(xaAirSroaResolve(f, nth(1n, tbl), 64n), acc));
  }
}

/** Facts with `len-of` references renamed through `subst` and dropped when they name a dead alias or a non-variable. */
export function xaAirSroaFacts(facts: unknown, subst: unknown, dead: unknown, acc: unknown): unknown {
  if ((facts === null)) {
    return reverse(acc);
  } else {
    const f = head(facts);
    if ((pairp(f) && al_equal(head(f), "len-of") && pairp(tail(f)))) {
      const rep = xaAirSroaResolve([sym("var"), nth(1n, f)], subst, 64n);
      return xaAirSroaFacts(tail(facts), subst, dead, (
        ((!(al_eq(head(rep), sym("var")))) || dead.has(nth(1n, rep)))
          ? acc
          : cons(["len-of", nth(1n, rep)], acc)
      ));
    } else {
      return xaAirSroaFacts(tail(facts), subst, dead, cons(f, acc));
    }
  }
}

/** Materializes a non-variable field operand read into `dst` of type `ty` (`h.const` or `l.add k 0`). */
export function xaAirSroaRemat(dst: unknown, ty: unknown, op: unknown, src: unknown): unknown {
  if (al_equal(ty, "i64")) {
    return xaAirMkInst([[dst, "i64"]], "l.add", [op, [sym("imm-i"), 0n]], null, src, null);
  } else {
    return xaAirMkInst([[dst, "val"]], "h.const", [op], null, src, null);
  }
}

/** Rewrites one block's instructions under the plan. Returns the new instruction list (reversed in `acc`). */
export function xaAirSroaRwInsts(insts: unknown, i: unknown, n: unknown, b: unknown, tbl: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(insts, i);
    const a = ((nth(0n, tbl)).get(xaAirSroaKey(b, i)) ?? null);
    const subst = nth(1n, tbl);
    if (al_eq(a, sym("del"))) {
      return xaAirSroaRwInsts(insts, al_wrap((i + 1n)), n, b, tbl, acc);
    } else if ((pairp(a) && al_eq(head(a), sym("rep")))) {
      return xaAirSroaRwInsts(insts, al_wrap((i + 1n)), n, b, tbl, cons(nth(1n, a), acc));
    } else if ((pairp(a) && al_eq(head(a), sym("val")))) {
      return xaAirSroaRwInsts(insts, al_wrap((i + 1n)), n, b, tbl, cons(
        xaAirSroaRemat(nth(1n, a), nth(2n, a), xaAirSroaResolve(nth(3n, a), subst, 64n), xaAirInstSrc(ins)),
        acc
      ));
    } else {
      return xaAirSroaRwInsts(insts, al_wrap((i + 1n)), n, b, tbl, cons(
        xaAirMkInst(
          xaAirInstDsts(ins),
          xaAirInstOp(ins),
          xaAirSroaSubstOps(xaAirInstArgs(ins), tbl, null),
          xaAirSroaFacts(xaAirInstFacts(ins), subst, nth(2n, tbl), null),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        ),
        acc
      ));
    }
  }
}

/**
 * Block parameters without the dropped indices, split ones replaced by their field parameters, the `len-of` facts of
 * the rest renamed like instruction facts.
 */
export function xaAirSroaRwParams(ps: unknown, j: unknown, dj: unknown, sp: unknown, tbl: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_truthy(xaAirSroaIntInP(j, dj))) {
    return xaAirSroaRwParams(tail(ps), al_wrap((j + 1n)), dj, sp, tbl, acc);
  } else if ((!(xaAirSroaAssq(j, sp) === null))) {
    return xaAirSroaRwParams(tail(ps), al_wrap((j + 1n)), dj, sp, tbl, xaAirSroaSpecParams(tail(xaAirSroaAssq(j, sp)), acc));
  } else {
    const p = head(ps);
    return xaAirSroaRwParams(tail(ps), al_wrap((j + 1n)), dj, sp, tbl, cons(
      (
        (pairp(tail(p)) && pairp(tail(tail(p))))
          ? [nth(0n, p), nth(1n, p), xaAirSroaFacts(nth(2n, p), nth(1n, tbl), nth(2n, tbl), null)]
          : p
      ),
      acc
    ));
  }
}

/** Rewrites every reachable block (decided branches become jumps) and drops the unreachable ones. */
export function xaAirSroaRwBlocks(blocks: unknown, b: unknown, nb: unknown, reach: unknown, cb: unknown, tbl: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    if ((!reach.has(bname))) {
      return xaAirSroaRwBlocks(blocks, al_wrap((b + 1n)), nb, reach, cb, tbl, acc);
    } else {
      const insts = xaAirBlkInsts(blk);
      const term = xaAirOptCfoldTerm(xaAirBlkTerm(blk), cb);
      const nterm = xaAirMkTerm(
        xaAirTermOp(term),
        xaAirSroaSubstOps(xaAirTermArgs(term), tbl, null),
        xaAirTermSrc(term),
        xaAirTermAttrs(term)
      );
      const nblk = xaAirMkBlk(
        xaAirBlkId(blk),
        bname,
        xaAirSroaRwParams(xaAirBlkParams(blk), 0n, ((nth(3n, tbl)).get(bname) ?? null), ((nth(4n, tbl)).get(bname) ?? null), tbl, null),
        xaAirListToVec(xaAirSroaRwInsts(insts, 0n, al_len(insts), b, tbl, null)),
        nterm,
        xaAirBlkAttrs(blk)
      );
      return xaAirSroaRwBlocks(blocks, al_wrap((b + 1n)), nb, reach, cb, tbl, cons(nblk, acc));
    }
  }
}

/** Block-name index of a block vector, rebuilt here because an inliner may leave the function's own index stale. */
export function xaAirSroaBlkidx(blocks: unknown, b: unknown, nb: unknown, idx: unknown): unknown {
  if ((b >= nb)) {
    return idx;
  } else {
    return xaAirSroaBlkidx(blocks, al_wrap((b + 1n)), nb, mapPut(idx, xaAirBlkName(al_vec_ref(blocks, b)), b));
  }
}

/** Initial active set: every discovered root. */
export function xaAirSroaAllGood(names: unknown, good: unknown): unknown {
  if ((names === null)) {
    return good;
  } else {
    return xaAirSroaAllGood(tail(names), mapPut(good, head(names), true));
  }
}

/**
 * One SROA round over a function, retried on a loop-versioned copy when nothing changes (extending the guard tails of
 * this pass invocation only when `tails-ok`). Returns `fn` itself when no root survives.
 */
export function xaAirSroaRound(fn: unknown, tailsOk: unknown): unknown {
  const r = xaAirSroaRoundCore(fn);
  if (al_eq(r, fn)) {
    return xaAirSroaVersionTry(fn, tailsOk);
  } else {
    return r;
  }
}

/**
 * One SROA round without loop versioning: discovery, aliasing, loop-carried phi groups, the escape fixed point and
 * the rewrite. Returns `fn` itself when no root survives.
 */
export function xaAirSroaRoundCore(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const disc = xaAirSroaDiscover(blocks, nb);
  const names = nth(1n, disc);
  if ((names === null)) {
    return fn;
  } else {
    const cfg = xaAirSroaCfgLoop(blocks, 0n, nb, new Map(), new Map());
    const af0 = xaAirSroaAliasFix(blocks, head(cfg), tail(cfg), nth(2n, disc), xaAirSroaSeedAlias(names, new Map()), new Map(), 8n);
    const gx = xaAirSroaGx(blocks, nb, cfg, head(af0), disc);
    const af = (
      (nth(5n, gx) === null)
        ? af0
        : xaAirSroaAliasFix(blocks, head(cfg), tail(cfg), nth(2n, disc), xaAirSroaSeedAlias(nth(1n, gx), new Map()), new Map(), 8n)
    );
    const blkidx = xaAirSroaBlkidx(blocks, 0n, nb, new Map());
    const ctx = [
      nth(0n, gx),
      head(af),
      blocks,
      blkidx,
      tail(af),
      nth(1n, gx),
      nth(2n, gx),
      nth(3n, gx),
      nth(4n, gx)
    ];
    const sv = xaAirSroaSolve(ctx, xaAirSroaAllGood(nth(1n, gx), new Map()), al_wrap((2n * al_wrap((xaListLen(nth(1n, gx)) + 1n)))));
    if ((al_len(nth(0n, sv)) === 0n)) {
      return fn;
    } else {
      return xaAirSroaApply(fn, blocks, nb, ctx, af, gx, sv);
    }
  }
}

/** Rewrites `fn` under the solved active set `sv`: deletions, field substitutions, dropped and split parameters. */
export function xaAirSroaApply(fn: unknown, blocks: unknown, nb: unknown, ctx: unknown, af: unknown, gx: unknown, sv: unknown): unknown {
  const good = nth(0n, sv);
  const t0 = xaAirSroaPlan(nth(5n, ctx), ctx, good, nth(3n, sv), [new Map(), new Map(), new Map(), new Map()]);
  const dd = xaAirSroaPlanAliases(mapKeys(head(af)), ctx, good, new Map(), new Map());
  const tbl = [
    nth(0n, t0),
    nth(1n, t0),
    head(dd),
    tail(dd),
    xaAirSroaPlanSplit(nth(5n, gx), good, new Map()),
    ctx
  ];
  return xaAirOptRebuildFn(
    fn,
    xaAirSroaRwBlocks(blocks, 0n, nb, nth(2n, sv), nth(2n, nth(1n, sv)), tbl, null)
  );
}

/** Split table of the surviving group parameters `(p bname j specs)`: block name -> list of `(j . specs)`. */
export function xaAirSroaPlanSplit(ps: unknown, good: unknown, spl: unknown): unknown {
  if ((ps === null)) {
    return spl;
  } else {
    const e = head(ps);
    return xaAirSroaPlanSplit(tail(ps), good, (
      good.has(nth(0n, e))
        ? mapPut(spl, nth(1n, e), cons(cons(nth(2n, e), nth(3n, e)), (spl.get(nth(1n, e)) ?? null)))
        : spl
    ));
  }
}

/** Field parameters `(name type)` of one split parameter's specs `((slot type name) ...)`, pushed onto `acc`. */
export function xaAirSroaSpecParams(specs: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return acc;
  } else {
    return xaAirSroaSpecParams(tail(specs), cons([nth(2n, head(specs)), nth(1n, head(specs)), null], acc));
  }
}

/** Records the `h.const` symbol or fixnum operand of each destination of one block's instructions into `cvm`. */
export function xaAirSroaCvInsts(insts: unknown, i: unknown, n: unknown, cvm: unknown): unknown {
  if ((i >= n)) {
    return cvm;
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    const args = xaAirInstArgs(ins);
    const a0 = (pairp(args) ? head(args) : null);
    const ok = (
      al_bool((!(d0 === null))) &&
      (
        al_equal(al_str(xaAirInstOp(ins)), "h.const") &&
        (pairp(a0) && (al_eq(head(a0), sym("imm-sym")) || al_bool((!(xaAirSroaImmInt(a0) === null)))))
      )
    );
    return xaAirSroaCvInsts(insts, al_wrap((i + 1n)), n, (al_truthy(ok) ? mapPut(cvm, d0, a0) : cvm));
  }
}

/** Symbol and fixnum constants of every `h.const` destination of a function. */
export function xaAirSroaCvScan(blocks: unknown, b: unknown, nb: unknown, cvm: unknown): unknown {
  if ((b >= nb)) {
    return cvm;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaCvScan(blocks, al_wrap((b + 1n)), nb, xaAirSroaCvInsts(insts, 0n, al_len(insts), cvm));
  }
}

/** Constant immediate a field operand stands for (a symbol or fixnum immediate, or an `h.const` of one), or nil. */
export function xaAirSroaOpConst(op: unknown, cvm: unknown): unknown {
  const tag = (pairp(op) ? head(op) : null);
  if (al_eq(tag, sym("var"))) {
    return (cvm.get(nth(1n, op)) ?? null);
  } else if (al_eq(tag, sym("imm-sym"))) {
    return op;
  } else if ((!(xaAirSroaImmInt(op) === null))) {
    return op;
  } else {
    return null;
  }
}

/** Adds the names one block defines (parameters and destinations) to the set `s`. */
export function xaAirSroaDefsInsts(insts: unknown, i: unknown, n: unknown, s: unknown): unknown {
  if ((i >= n)) {
    return s;
  } else {
    return xaAirSroaDefsInsts(insts, al_wrap((i + 1n)), n, xaAirSroaDefsDsts(xaAirInstDsts(al_vec_ref(insts, i)), s));
  }
}

/** Adds the destination names of `ds` (or block parameters) to the set `s`. */
export function xaAirSroaDefsDsts(ds: unknown, s: unknown): unknown {
  if ((ds === null)) {
    return s;
  } else {
    return xaAirSroaDefsDsts(tail(ds), mapPut(s, nth(0n, head(ds)), true));
  }
}

/** Every SSA name the blocks define (rebuilt here because an inliner may leave the value table stale). */
export function xaAirSroaDefnames(blocks: unknown, b: unknown, nb: unknown, s: unknown): unknown {
  if ((b >= nb)) {
    return s;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    return xaAirSroaDefnames(blocks, al_wrap((b + 1n)), nb, xaAirSroaDefsInsts(insts, 0n, al_len(insts), xaAirSroaDefsDsts(xaAirBlkParams(blk), s)));
  }
}

/** Adds the terminator edges of `ops` leaving block `b` to `inc` as `target -> list of (b . args)`. */
export function xaAirSroaIncEdges(ops: unknown, b: unknown, inc: unknown): unknown {
  if ((ops === null)) {
    return inc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirSroaIncEdges(tail(ops), b, mapPut(inc, nth(1n, op), cons(cons(b, nth(2n, op)), (inc.get(nth(1n, op)) ?? null))));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirSroaIncEdges(cons(nth(2n, op), tail(ops)), b, inc);
    } else {
      return xaAirSroaIncEdges(tail(ops), b, inc);
    }
  }
}

/** Terminator edges into every block with their source block index. */
export function xaAirSroaIncSrc(blocks: unknown, b: unknown, nb: unknown, inc: unknown): unknown {
  if ((b >= nb)) {
    return inc;
  } else {
    return xaAirSroaIncSrc(blocks, al_wrap((b + 1n)), nb, xaAirSroaIncEdges(xaAirTermArgs(xaAirBlkTerm(al_vec_ref(blocks, b))), b, inc));
  }
}

/** True when every incoming edge `(src . args)` of `es` carries exactly `n` arguments. */
export function xaAirSroaSrcLensP(es: unknown, n: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if ((!(xaListLen(tail(head(es))) === n))) {
    return null;
  } else {
    return xaAirSroaSrcLensP(tail(es), n);
  }
}

/** Adds the unaliased `val` parameters of one block to the candidates `cand` (name -> (block . index)). */
export function xaAirSroaGcParams(ps: unknown, j: unknown, bname: unknown, alias: unknown, cand: unknown): unknown {
  if ((ps === null)) {
    return cand;
  } else {
    const nm = xaAirVParamName(head(ps));
    return xaAirSroaGcParams(tail(ps), al_wrap((j + 1n)), bname, alias, (
      (al_equal(al_str(xaAirVParamType(head(ps))), "val") && (!alias.has(nm)))
        ? mapPut(cand, nm, cons(bname, j))
        : cand
    ));
  }
}

/** Candidate phi parameters: unaliased `val` parameters of blocks eligible for aliasing with uniform incoming edges. */
export function xaAirSroaGcBlocks(blocks: unknown, b: unknown, nb: unknown, inc: unknown, badt: unknown, alias: unknown, cand: unknown): unknown {
  if ((b >= nb)) {
    return cand;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    const es = (inc.get(bname) ?? null);
    return xaAirSroaGcBlocks(blocks, al_wrap((b + 1n)), nb, inc, badt, alias, (
      ((ps === null) ||
        (es === null) ||
        badt.has(bname) ||
        (!(al_truthy(xaAirSroaSrcLensP(es, xaListLen(ps))))))
        ? cand
        : xaAirSroaGcParams(ps, 0n, bname, alias, cand)
    ));
  }
}

/**
 * Class of an incoming argument of a candidate: 'param (a candidate), 'root (an alias of a discovered root), 'ext (a
 * variable passed by a source block of the set `ext-ok`, or by any block when it is `t`), or nil.
 */
export function xaAirSroaArgClass(op: unknown, src: unknown, alias: unknown, roots: unknown, cand: unknown, extOk: unknown): unknown {
  const nm = xaAirSroaVname(op);
  if ((nm === null)) {
    return null;
  } else if (cand.has(nm)) {
    return sym("param");
  } else if ((alias.has(nm) && roots.has((alias.get(nm) ?? null)))) {
    return sym("root");
  } else if (((!(extOk === null)) && (al_eq(extOk, true) || extOk.has(src)))) {
    return sym("ext");
  } else {
    return null;
  }
}

/** True when argument `j` of every incoming edge of `es` classifies. */
export function xaAirSroaGcArgsOk(es: unknown, j: unknown, alias: unknown, roots: unknown, cand: unknown, extOk: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if ((xaAirSroaArgClass(nth(j, tail(head(es))), head(head(es)), alias, roots, cand, extOk) === null)) {
    return null;
  } else {
    return xaAirSroaGcArgsOk(tail(es), j, alias, roots, cand, extOk);
  }
}

/** One greatest-fixed-point sweep dropping candidates with an unclassifiable incoming argument. Returns (cand . changed). */
export function xaAirSroaGcSweep(names: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, extOk: unknown, chg: unknown): unknown {
  if ((names === null)) {
    return cons(cand, chg);
  } else {
    const pj = (cand.get(head(names)) ?? null);
    if (((pj === null) ||
      al_truthy(xaAirSroaGcArgsOk((inc.get(head(pj)) ?? null), tail(pj), alias, roots, cand, extOk)))) {
      return xaAirSroaGcSweep(tail(names), inc, alias, roots, cand, extOk, chg);
    } else {
      return xaAirSroaGcSweep(tail(names), inc, alias, roots, mapDel(cand, head(names)), extOk, true);
    }
  }
}

/** Coinductive candidate set: sweeps until stable, or no candidate when `fuel` runs out first. */
export function xaAirSroaGcFix(names: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, extOk: unknown, fuel: bigint): unknown {
  const r = xaAirSroaGcSweep(names, inc, alias, roots, cand, extOk, null);
  if ((!al_truthy(tail(r)))) {
    return head(r);
  } else if ((fuel > 0n)) {
    return xaAirSroaGcFix(names, inc, alias, roots, head(r), extOk, al_wrap((fuel - 1n)));
  } else {
    return new Map();
  }
}

/** Appends `(p . q)` for every incoming argument `j` of `es` that names a candidate `q`. */
export function xaAirSroaGcPairsEs(es: unknown, j: unknown, p: unknown, cand: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else {
    const q = xaAirSroaVname(nth(j, tail(head(es))));
    return xaAirSroaGcPairsEs(tail(es), j, p, cand, (((!(q === null)) && cand.has(q)) ? cons(cons(p, q), acc) : acc));
  }
}

/** Parameter flow pairs `(p . q)`: candidate `q` passed into candidate `p`. */
export function xaAirSroaGcPairs(names: unknown, inc: unknown, cand: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const pj = (cand.get(head(names)) ?? null);
    return xaAirSroaGcPairs(tail(names), inc, cand, (
      (pj === null)
        ? acc
        : xaAirSroaGcPairsEs((inc.get(head(pj)) ?? null), tail(pj), head(names), cand, acc)
    ));
  }
}

/** Initial component labels: the k-th name gets label k. */
export function xaAirSroaLabInit(names: unknown, k: bigint, lab: unknown): unknown {
  if ((names === null)) {
    return lab;
  } else {
    return xaAirSroaLabInit(tail(names), al_wrap((k + 1n)), mapPut(lab, head(names), k));
  }
}

/** One label sweep: both ends of each pair take the smaller label. Returns (lab . changed). */
export function xaAirSroaLabSweep(pairs: unknown, lab: unknown, chg: unknown): unknown {
  if ((pairs === null)) {
    return cons(lab, chg);
  } else {
    const p = head(head(pairs));
    const q = tail(head(pairs));
    const a = (lab.get(p) ?? null);
    const b = (lab.get(q) ?? null);
    if ((a === b)) {
      return xaAirSroaLabSweep(tail(pairs), lab, chg);
    } else if ((a < b)) {
      return xaAirSroaLabSweep(tail(pairs), mapPut(lab, q, a), true);
    } else {
      return xaAirSroaLabSweep(tail(pairs), mapPut(lab, p, b), true);
    }
  }
}

/** Connected-component labels of the flow pairs (bounded sweeps; an unconverged split only forms smaller groups). */
export function xaAirSroaLabFix(pairs: unknown, lab: unknown, fuel: bigint): unknown {
  const r = xaAirSroaLabSweep(pairs, lab, null);
  if ((al_truthy(tail(r)) && (fuel > 0n))) {
    return xaAirSroaLabFix(pairs, head(r), al_wrap((fuel - 1n)));
  } else {
    return head(r);
  }
}

/** Surviving candidates grouped by label: label -> list of names. */
export function xaAirSroaLabGroups(names: unknown, lab: unknown, cand: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if ((!cand.has(head(names)))) {
    return xaAirSroaLabGroups(tail(names), lab, cand, acc);
  } else {
    const l = (lab.get(head(names)) ?? null);
    return xaAirSroaLabGroups(tail(names), lab, cand, mapPut(acc, l, cons(head(names), (acc.get(l) ?? null))));
  }
}

/** Feeding roots of argument `j` of the edges `es` (a set) and whether an entry value feeds it. Returns (fs . ext). */
export function xaAirSroaGfEs(es: unknown, j: unknown, alias: unknown, roots: unknown, cand: unknown, fs: unknown, ext: unknown): unknown {
  if ((es === null)) {
    return cons(fs, ext);
  } else {
    const op = nth(j, tail(head(es)));
    const cl = xaAirSroaArgClass(op, head(head(es)), alias, roots, cand, true);
    return xaAirSroaGfEs(tail(es), j, alias, roots, cand, (al_eq(cl, sym("root")) ? mapPut(fs, (alias.get(xaAirSroaVname(op)) ?? null), true) : fs), (al_truthy(ext) ? ext : al_eq(cl, sym("ext"))));
  }
}

/** Feeding roots and entry-value flag of the parameters `ps` of one group. Returns (fs . ext). */
export function xaAirSroaGf(ps: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pj = (cand.get(head(ps)) ?? null);
    return xaAirSroaGf(tail(ps), inc, alias, roots, cand, xaAirSroaGfEs((inc.get(head(pj)) ?? null), tail(pj), alias, roots, cand, head(acc), tail(acc)));
  }
}

/** True when every slot of `keys` has the same type in slot maps `a` and `b`. */
export function xaAirSroaSlotsMatch(keys: unknown, a: unknown, b: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else if ((!(b.has(head(keys)) &&
    al_equal(head((a.get(head(keys)) ?? null)), head((b.get(head(keys)) ?? null)))))) {
    return null;
  } else {
    return xaAirSroaSlotsMatch(tail(keys), a, b);
  }
}

/** True when every feeding root of `fs` has the kind, pointer tag, header and slot layout of `r0`. */
export function xaAirSroaShapesOk(fs: unknown, roots: unknown, r0: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const r = (roots.get(head(fs)) ?? null);
    return (
      al_equal(xaAirSroaRKind(r), xaAirSroaRKind(r0))
        ? (
          al_equal(xaAirSroaRTag(r), xaAirSroaRTag(r0))
            ? (
              al_equal(xaAirSroaRHdr(r), xaAirSroaRHdr(r0))
                ? (
                  (al_len(xaAirSroaRSlots(r)) === al_len(xaAirSroaRSlots(r0)))
                    ? (
                      al_truthy(xaAirSroaSlotsMatch(mapKeys(xaAirSroaRSlots(r0)), xaAirSroaRSlots(r0), xaAirSroaRSlots(r)))
                        ? xaAirSroaShapesOk(tail(fs), roots, r0)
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
}

/** Constant of slot `k` agreed on by every feeding root of `fs`, or nil. */
export function xaAirSroaSlotConst(fs: unknown, roots: unknown, k: unknown, cvm: unknown, c: unknown): unknown {
  if ((fs === null)) {
    return c;
  } else {
    const x = xaAirSroaOpConst(tail(((xaAirSroaRSlots((roots.get(head(fs)) ?? null))).get(k) ?? null)), cvm);
    if (((x === null) || ((!(c === null)) && (!(al_equal(x, c)))))) {
      return null;
    } else {
      return xaAirSroaSlotConst(tail(fs), roots, k, cvm, x);
    }
  }
}

/**
 * Splits the slots of the group shape into `(consts . fields)`: consts maps a slot to `(type . immediate)`, fields lists
 * the varying `(slot . type)` in slot order.
 */
export function xaAirSroaSlotSplit(keys: unknown, r0: unknown, fs: unknown, roots: unknown, cvm: unknown, consts: unknown, fields: unknown): unknown {
  if ((keys === null)) {
    return cons(consts, reverse(fields));
  } else {
    const k = head(keys);
    const ty = head((xaAirSroaRSlots(r0).get(k) ?? null));
    const c = xaAirSroaSlotConst(fs, roots, k, cvm, null);
    if ((c === null)) {
      return xaAirSroaSlotSplit(tail(keys), r0, fs, roots, cvm, consts, cons(cons(k, ty), fields));
    } else {
      return xaAirSroaSlotSplit(tail(keys), r0, fs, roots, cvm, mapPut(consts, k, cons(ty, c)), fields);
    }
  }
}

/** True when block `bname` lies on a CFG cycle (it is reachable from one of its successors). */
export function xaAirSroaOnCycleP(bname: unknown, blocks: unknown, blkidx: unknown): unknown {
  const bi = (blkidx.get(bname) ?? null);
  return (
    al_bool((!(bi === null))) &&
    al_bool((xaAirSroaReach(xaAirSroaSuccNames(al_vec_ref(blocks, bi), new Map()), blocks, blkidx, new Map(), new Map())).has(bname))
  );
}

/** True when some parameter of `ps` belongs to a block on a CFG cycle (the group is loop-carried). */
export function xaAirSroaLoopGrpP(ps: unknown, cand: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (al_truthy(xaAirSroaOnCycleP(head((cand.get(head(ps)) ?? null)), blocks, blkidx))) {
    return true;
  } else {
    return xaAirSroaLoopGrpP(tail(ps), cand, blocks, blkidx);
  }
}

/**
 * One phi group `(ps fs fields consts r0 ext)` from a component `ps`, or nil without a uniformly shaped feeding root, a
 * parameter on a CFG cycle, or (unless `ext-ok`) with an entry value feeding it.
 */
export function xaAirSroaMkGroup(ps: unknown, bx: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, cvm: unknown, extOk: unknown): unknown {
  const fe = xaAirSroaGf(ps, inc, alias, roots, cand, cons(new Map(), null));
  const fs = mapKeys(head(fe));
  const r0 = ((fs === null) ? null : (roots.get(head(fs)) ?? null));
  if (((r0 === null) ||
    (al_truthy(tail(fe)) && (!al_truthy(extOk))) ||
    (!(al_truthy(xaAirSroaShapesOk(fs, roots, r0)))) ||
    (!(al_truthy(xaAirSroaLoopGrpP(ps, cand, head(bx), tail(bx))))))) {
    return null;
  } else {
    const sp = (
      al_equal(xaAirSroaRKind(r0), "pair")
        ? cons(new Map(), [cons(-1n, "val"), cons(-2n, "val")])
        : xaAirSroaSlotSplit(mapKeys(xaAirSroaRSlots(r0)), r0, fs, roots, cvm, new Map(), null)
    );
    if ((xaListLen(tail(sp)) > 16n)) {
      return null;
    } else {
      return [ps, fs, tail(sp), head(sp), r0, tail(fe)];
    }
  }
}

/** Builds the groups of every component label of `labs`. */
export function xaAirSroaMkGroups(labs: unknown, gm: unknown, bx: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, cvm: unknown, extOk: unknown, acc: unknown): unknown {
  if ((labs === null)) {
    return acc;
  } else {
    const g = xaAirSroaMkGroup((gm.get(head(labs)) ?? null), bx, inc, alias, roots, cand, cvm, extOk);
    return xaAirSroaMkGroups(tail(labs), gm, bx, inc, alias, roots, cand, cvm, extOk, ((g === null) ? acc : cons(g, acc)));
  }
}

/**
 * Phi groups of a function: candidate parameters every incoming edge feeds with a root alias or another candidate
 * (greatest fixed point), split into connected components. Returns `(cand . groups)`.
 */
export function xaAirSroaGroups(blocks: unknown, nb: unknown, inc: unknown, badt: unknown, alias: unknown, roots: unknown, cvm: unknown, extOk: unknown): unknown {
  const cand0 = xaAirSroaGcBlocks(blocks, 0n, nb, inc, badt, alias, new Map());
  const names = mapKeys(cand0);
  const n = al_wrap((xaListLen(names) + 1n));
  if ((names === null)) {
    return cons(cand0, null);
  } else {
    const cand = xaAirSroaGcFix(names, inc, alias, roots, cand0, extOk, n);
    const pairs = xaAirSroaGcPairs(names, inc, cand, null);
    const lab = xaAirSroaLabFix(pairs, xaAirSroaLabInit(names, 0n, new Map()), n);
    const gm = xaAirSroaLabGroups(names, lab, cand, new Map());
    return cons(
      cand,
      xaAirSroaMkGroups(mapKeys(gm), gm, cons(blocks, xaAirSroaBlkidx(blocks, 0n, nb, new Map())), inc, alias, roots, cand, cvm, extOk, null)
    );
  }
}

/** Field specs `((slot type name) ...)` of group parameter `p` with fresh names. Returns (specs . taken). */
export function xaAirSroaFnames(fields: unknown, p: unknown, vt: unknown, taken: unknown, k: bigint, acc: unknown): unknown {
  if ((fields === null)) {
    return cons(reverse(acc), taken);
  } else {
    const nm = xaAirOptLicmFresh(p, "_sr", k, vt, taken);
    return xaAirSroaFnames(tail(fields), p, vt, mapPut(taken, nm, true), al_wrap((k + 1n)), cons([head(head(fields)), tail(head(fields)), nm], acc));
  }
}

/** Slot map of a group parameter's root record: the constants plus one field variable per spec. */
export function xaAirSroaSpecSlots(specs: unknown, slots: unknown): unknown {
  if ((specs === null)) {
    return slots;
  } else {
    return xaAirSroaSpecSlots(tail(specs), mapPut(slots, nth(0n, head(specs)), cons(nth(1n, head(specs)), [sym("var"), nth(2n, head(specs))])));
  }
}

/** Root record of a group parameter: the group shape read through its field variables (no defining instruction). */
export function xaAirSroaPseudoRoot(r0: unknown, consts: unknown, specs: unknown): unknown {
  if (al_equal(xaAirSroaRKind(r0), "pair")) {
    return xaAirSroaMkRoot("pair", 1n, null, new Map(), [[sym("var"), nth(2n, nth(0n, specs))], [sym("var"), nth(2n, nth(1n, specs))]], null, null, null);
  } else {
    return xaAirSroaMkRoot(xaAirSroaRKind(r0), xaAirSroaRTag(r0), xaAirSroaRHdr(r0), xaAirSroaSpecSlots(specs, consts), null, null, null, null);
  }
}

/** Adds the parameters of group `g` (number `gid`) to the extension `(roots names gmap gfeed gmem psplit taken)`. */
export function xaAirSroaGxParams(ps: unknown, g: unknown, gid: unknown, cand: unknown, vt: unknown, gx: unknown): unknown {
  if ((ps === null)) {
    return gx;
  } else {
    const p = head(ps);
    const fr = xaAirSroaFnames(nth(2n, g), p, vt, nth(6n, gx), 0n, null);
    const pj = (cand.get(p) ?? null);
    return xaAirSroaGxParams(tail(ps), g, gid, cand, vt, [
      mapPut(nth(0n, gx), p, xaAirSroaPseudoRoot(nth(4n, g), nth(3n, g), head(fr))),
      cons(p, nth(1n, gx)),
      mapPut(nth(2n, gx), p, gid),
      nth(3n, gx),
      nth(4n, gx),
      cons([p, head(pj), tail(pj), head(fr)], nth(5n, gx)),
      tail(fr)
    ]);
  }
}

/** Records group `gid` as a group of each feeding root of `fs`. */
export function xaAirSroaGxFeed(fs: unknown, gid: unknown, gfeed: unknown): unknown {
  if ((fs === null)) {
    return gfeed;
  } else {
    return xaAirSroaGxFeed(tail(fs), gid, mapPut(gfeed, head(fs), cons(gid, (gfeed.get(head(fs)) ?? null))));
  }
}

/** Adds every group of `gs` to the extension. */
export function xaAirSroaGxLoop(gs: unknown, gid: bigint, cand: unknown, vt: unknown, gx: unknown): unknown {
  if ((gs === null)) {
    return gx;
  } else {
    const g = head(gs);
    const gx1 = xaAirSroaGxParams(nth(0n, g), g, gid, cand, vt, gx);
    return xaAirSroaGxLoop(tail(gs), al_wrap((gid + 1n)), cand, vt, [
      nth(0n, gx1),
      nth(1n, gx1),
      nth(2n, gx1),
      xaAirSroaGxFeed(nth(1n, g), gid, nth(3n, gx1)),
      mapPut(nth(4n, gx1), gid, cons(nth(0n, g), nth(1n, g))),
      nth(5n, gx1),
      nth(6n, gx1)
    ]);
  }
}

/**
 * Phi-group extension of the discovered roots: `(roots names gmap gfeed gmem psplit taken)`, where group parameters
 * become roots of their own read through fresh field variables.
 */
export function xaAirSroaGx(blocks: unknown, nb: unknown, cfg: unknown, alias: unknown, disc: unknown): unknown {
  const gr = xaAirSroaGroups(blocks, nb, xaAirSroaIncSrc(blocks, 0n, nb, new Map()), tail(cfg), alias, nth(0n, disc), xaAirSroaCvScan(blocks, 0n, nb, new Map()), null);
  const gx0 = [nth(0n, disc), nth(1n, disc), new Map(), new Map(), new Map(), null, new Map()];
  if ((tail(gr) === null)) {
    return gx0;
  } else {
    return xaAirSroaGxLoop(tail(gr), 0n, head(gr), xaAirSroaDefnames(blocks, 0n, nb, new Map()), gx0);
  }
}

/** Gives a function whose entry block is a loop header a fresh parameter-passing entry block (`fn` when it is not). */
export function xaAirSroaEntrySplit(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const inc = head(xaAirSroaCfgLoop(blocks, 0n, nb, new Map(), new Map()));
  if ((!(inc.has(xaAirBlkName(al_vec_ref(blocks, 0n)))))) {
    return fn;
  } else {
    return xaAirOptRebuildFn(
      fn,
      xaAirListToVec(
        xaAirOptLicmEntryPre(
          xaAirOptLicmVecToList(blocks, al_wrap((nb - 1n)), null),
          null,
          xaAirSroaBlkidx(blocks, 0n, nb, new Map()),
          xaAirSroaDefnames(blocks, 0n, nb, new Map())
        )
      )
    );
  }
}

/** Versioned group parameters of the groups `gs` fed by an entry value: block name -> (index -> group). */
export function xaAirSroaVpMap(gs: unknown, cand: unknown, vp: unknown): unknown {
  if ((gs === null)) {
    return vp;
  } else {
    return xaAirSroaVpMap(tail(gs), cand, (al_truthy(nth(5n, head(gs))) ? xaAirSroaVpParams(nth(0n, head(gs)), head(gs), cand, vp) : vp));
  }
}

/** Adds each parameter of group `g` to the versioning map. */
export function xaAirSroaVpParams(ps: unknown, g: unknown, cand: unknown, vp: unknown): unknown {
  if ((ps === null)) {
    return vp;
  } else {
    const pj = (cand.get(head(ps)) ?? null);
    const m = (vp.get(head(pj)) ?? null);
    return xaAirSroaVpParams(tail(ps), g, cand, mapPut(vp, head(pj), mapPut(((m === null) ? new Map() : m), tail(pj), g)));
  }
}

/**
 * Versioning plan `(vp alias roots tails)` of a function, or nil when no group needs a guard or the function has
 * handlers or instruction-level block targets. Unknown values may enter from the entry block or from the
 * tail of an earlier version guard (`tails`: block index -> failure edge).
 */
export function xaAirSroaVplan(fn: unknown, tailsOk: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const disc = xaAirSroaDiscover(blocks, nb);
  const cfg = xaAirSroaCfgLoop(blocks, 0n, nb, new Map(), new Map());
  if (((nth(1n, disc) === null) || (!(al_len(tail(cfg)) === 1n)))) {
    return null;
  } else {
    const af = xaAirSroaAliasFix(blocks, head(cfg), tail(cfg), nth(2n, disc), xaAirSroaSeedAlias(nth(1n, disc), new Map()), new Map(), 8n);
    const inc = xaAirSroaIncSrc(blocks, 0n, nb, new Map());
    const tails = (al_truthy(tailsOk) ? xaAirSroaVgTails(blocks, 1n, nb, inc, new Map()) : new Map());
    const gr = xaAirSroaGroups(blocks, nb, inc, tail(cfg), head(af), nth(0n, disc), xaAirSroaCvScan(blocks, 0n, nb, new Map()), mapPut(tails, 0n, true));
    const vp = xaAirSroaVpMap(tail(gr), head(gr), new Map());
    if ((al_len(vp) === 0n)) {
      return null;
    } else {
      return [vp, head(af), nth(0n, disc), tails];
    }
  }
}

/** True when every instruction of `insts` is a side-effect-free guard or copy operation of a version guard chain. */
export function xaAirSroaVgPureP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const op = al_str(xaAirInstOp(al_vec_ref(insts, i)));
    return (
      (al_equal(op, "l.load") ||
        al_equal(op, "h.refine") ||
        al_equal(op, "h.is") ||
        al_equal(op, "h.const") ||
        al_equal(op, "h.car") ||
        al_equal(op, "h.cdr") ||
        al_equal(op, "l.eq") ||
        al_equal(op, "h.eq") ||
        al_equal(op, "l.alloc") ||
        al_equal(op, "l.store") ||
        al_equal(op, "l.tag") ||
        al_equal(op, "h.cons") ||
        al_equal(op, "h.vec.new") ||
        al_equal(op, "l.add"))
        ? xaAirSroaVgPureP(insts, al_wrap((i + 1n)), n)
        : null
    );
  }
}

/**
 * Failure edge of a version guard tail: block `b` named `sroa_vg*` ending in a jump, with one predecessor ending in a
 * guard `br` to it, both holding only guard and copy instructions. Returns the failure edge or nil.
 */
export function xaAirSroaVgTail(blocks: unknown, b: unknown, inc: unknown): unknown {
  const blk = al_vec_ref(blocks, b);
  const bn = xaAirBlkName(blk);
  const es = (inc.get(bn) ?? null);
  const pb = ((pairp(es) && (tail(es) === null)) ? al_vec_ref(blocks, head(head(es))) : null);
  const pt = ((pb === null) ? null : xaAirBlkTerm(pb));
  const pa = ((pt === null) ? null : xaAirTermArgs(pt));
  if (((al_len(bn) > 7n) &&
    al_equal(al_sub(bn, 0n, 7n), "sroa_vg") &&
    al_equal(al_str(xaAirTermOp(xaAirBlkTerm(blk))), "jump") &&
    (!(pt === null)) &&
    al_equal(al_str(xaAirTermOp(pt)), "br") &&
    (xaListLen(pa) === 3n) &&
    al_equal(nth(1n, nth(1n, pa)), bn) &&
    al_eq(xaAirVOpTag(nth(2n, pa)), sym("blk-ref")) &&
    (!(al_equal(nth(1n, nth(2n, pa)), bn))) &&
    al_truthy(xaAirSroaVgPureP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)))) &&
    al_truthy(xaAirSroaVgPureP(xaAirBlkInsts(pb), 0n, al_len(xaAirBlkInsts(pb)))))) {
    return nth(2n, pa);
  } else {
    return null;
  }
}

/** Version guard tails of blocks `b`..: block index -> failure edge. */
export function xaAirSroaVgTails(blocks: unknown, b: unknown, nb: unknown, inc: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const f = xaAirSroaVgTail(blocks, b, inc);
    return xaAirSroaVgTails(blocks, al_wrap((b + 1n)), nb, inc, ((f === null) ? acc : mapPut(acc, b, f)));
  }
}

/**
 * Second chance for a function the plain round left unchanged: versions its loops whose phi groups an unknown entry
 * value also feeds, kept only when SROA then replaces every guard-built copy.
 */
export function xaAirSroaVersionTry(fn: unknown, tailsOk: unknown): unknown {
  const d = xaAirSroaDiscover(xaAirFnBlocks(fn), al_len(xaAirFnBlocks(fn)));
  if ((nth(1n, d) === null)) {
    return fn;
  } else {
    const fn1 = xaAirSroaEntrySplit(fn);
    const vx = xaAirSroaVplan(fn1, tailsOk);
    if ((vx === null)) {
      return fn;
    } else {
      const b1 = xaAirFnBlocks(fn1);
      const full = xaAirSroaVeAnyP(xaAirTermArgs(xaAirBlkTerm(al_vec_ref(b1, 0n))), vx);
      const vr = ((!al_truthy(full)) ? xaAirSroaChainExtend(fn1, vx) : ((xaAirSroaNInsts(b1, 0n, al_len(b1), 0n) <= 400n) ? xaAirSroaVersion(fn1, vx) : null));
      const r = ((vr === null) ? fn : xaAirSroaRoundCore(head(vr)));
      const bs = xaAirFnBlocks(r);
      if (((!(vr === null)) &&
        (!(al_eq(r, head(vr)))) &&
        (!(al_truthy(xaAirSroaAnyInP(tail(vr), xaAirSroaDefnames(bs, 0n, al_len(bs), new Map()))))))) {
        return r;
      } else {
        return fn;
      }
    }
  }
}

/** Names an instruction list defines, pushed onto `acc`. */
export function xaAirSroaInstsDefs(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirSroaInstsDefs(insts, al_wrap((i + 1n)), n, xaAirSroaDstNames(xaAirInstDsts(al_vec_ref(insts, i)), acc));
  }
}

/** Destination (or parameter) names of `ds`, pushed onto `acc`. */
export function xaAirSroaDstNames(ds: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else {
    return xaAirSroaDstNames(tail(ds), cons(nth(0n, head(ds)), acc));
  }
}

/** Renaming map entries `name -> (var fresh)` for the names `ns`. Returns (vm . taken). */
export function xaAirSroaClNames(ns: unknown, vt: unknown, vm: unknown, taken: unknown): unknown {
  if ((ns === null)) {
    return cons(vm, taken);
  } else {
    const nn = xaAirOptLicmFresh(head(ns), "_ov", 0n, vt, taken);
    return xaAirSroaClNames(tail(ns), vt, mapPut(vm, head(ns), [sym("var"), nn]), mapPut(taken, nn, true));
  }
}

/** Clone maps of blocks `b`.. (block and SSA names to fresh `_ov` names). Returns (vm bm bi taken). */
export function xaAirSroaClMaps(blocks: unknown, b: unknown, nb: unknown, vt: unknown, bi: unknown, vm: unknown, bm: unknown, taken: unknown): unknown {
  if ((b >= nb)) {
    return [vm, bm, bi, taken];
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const bn = xaAirOptLicmFreshBlk((xaAirBlkName(blk) + "_ov"), 0n, bi);
    const r = xaAirSroaClNames(xaAirSroaInstsDefs(insts, 0n, al_len(insts), xaAirSroaDstNames(xaAirBlkParams(blk), null)), vt, vm, taken);
    return xaAirSroaClMaps(blocks, al_wrap((b + 1n)), nb, vt, mapPut(bi, bn, true), head(r), mapPut(bm, xaAirBlkName(blk), bn), tail(r));
  }
}

/** Variable operands renamed through `vm`. */
export function xaAirSroaClVars(ops: unknown, vm: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const r = (al_eq(xaAirVOpTag(head(ops)), sym("var")) ? (vm.get(nth(1n, head(ops))) ?? null) : null);
    return xaAirSroaClVars(tail(ops), vm, cons(((r === null) ? head(ops) : r), acc));
  }
}

/** Block reference retargeted through `bm` with renamed arguments. */
export function xaAirSroaClRef(op: unknown, vm: unknown, bm: unknown): unknown {
  const n = (bm.get(nth(1n, op)) ?? null);
  return [sym("blk-ref"), ((n === null) ? nth(1n, op) : n), xaAirSroaClVars(nth(2n, op), vm, null)];
}

/** Operands renamed through the clone maps (block references and switch arms included). */
export function xaAirSroaClOps(ops: unknown, vm: unknown, bm: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    return xaAirSroaClOps(tail(ops), vm, bm, cons(
      (al_eq(tag, sym("var")) ? head(xaAirSroaClVars([op], vm, null)) : (al_eq(tag, sym("blk-ref")) ? xaAirSroaClRef(op, vm, bm) : ((al_eq(tag, sym("sw-arm")) && al_eq(xaAirVOpTag(nth(2n, op)), sym("blk-ref"))) ? [sym("sw-arm"), nth(1n, op), xaAirSroaClRef(nth(2n, op), vm, bm)] : op))),
      acc
    ));
  }
}

/** Renamed destinations or parameters: the name from `vm`, the type and the facts (`len-of` renamed) kept. */
export function xaAirSroaClDsts(ds: unknown, vm: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return reverse(acc);
  } else {
    const d = head(ds);
    const nn = nth(1n, (vm.get(nth(0n, d)) ?? null));
    const rest = (
      (pairp(tail(d)) && pairp(tail(tail(d))))
        ? [nth(1n, d), xaAirSroaFacts(nth(2n, d), vm, new Map(), null)]
        : tail(d)
    );
    return xaAirSroaClDsts(tail(ds), vm, cons(cons(nn, rest), acc));
  }
}

/** Renamed copy of an instruction vector. */
export function xaAirSroaClInsts(insts: unknown, i: unknown, n: unknown, vm: unknown, bm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirSroaClInsts(insts, al_wrap((i + 1n)), n, vm, bm, cons(
      xaAirMkInst(
        xaAirSroaClDsts(xaAirInstDsts(ins), vm, null),
        xaAirInstOp(ins),
        xaAirSroaClOps(xaAirInstArgs(ins), vm, bm, null),
        xaAirSroaFacts(xaAirInstFacts(ins), vm, new Map(), null),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      ),
      acc
    ));
  }
}

/** Renamed copies of blocks `b`.. (the original loop version a failed entry guard runs). */
export function xaAirSroaClBlocks(blocks: unknown, b: unknown, nb: unknown, vm: unknown, bm: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const insts = xaAirBlkInsts(blk);
    return xaAirSroaClBlocks(blocks, al_wrap((b + 1n)), nb, vm, bm, cons(
      xaAirMkBlk(
        -1n,
        (bm.get(xaAirBlkName(blk)) ?? null),
        xaAirSroaClDsts(xaAirBlkParams(blk), vm, null),
        xaAirSroaClInsts(insts, 0n, al_len(insts), vm, bm, null),
        xaAirMkTerm(
          xaAirTermOp(term),
          xaAirSroaClOps(xaAirTermArgs(term), vm, bm, null),
          xaAirTermSrc(term),
          xaAirTermAttrs(term)
        ),
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/** Guard builder state `(vt taken bi cnt blocks records cur-name cur-insts)`: fresh SSA name `<base><n>`. */
export function xaAirSroaVgFresh(base: unknown, st: unknown): unknown {
  const nm = xaAirOptLicmFresh(base, "", nth(3n, st), nth(0n, st), nth(1n, st));
  return cons(
    nm,
    [
      nth(0n, st),
      mapPut(nth(1n, st), nm, true),
      nth(2n, st),
      al_wrap((nth(3n, st) + 1n)),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st)
    ]
  );
}

/** Fresh guard block name; returns (name . st). */
export function xaAirSroaVgFreshBlk(st: unknown): unknown {
  const nm = xaAirOptLicmFreshBlk("sroa_vg", nth(3n, st), nth(2n, st));
  return cons(
    nm,
    [
      nth(0n, st),
      nth(1n, st),
      mapPut(nth(2n, st), nm, true),
      al_wrap((nth(3n, st) + 1n)),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st)
    ]
  );
}

/** Appends an instruction to the current guard block. */
export function xaAirSroaVgEmit(ins: unknown, st: unknown): unknown {
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nth(5n, st),
    nth(6n, st),
    cons(ins, nth(7n, st))
  ];
}

/** Emits `(= (<fresh> ty) (op args...))`; returns (var . st). */
export function xaAirSroaVgDef(base: unknown, ty: unknown, op: unknown, args: unknown, st: unknown): unknown {
  const nr = xaAirSroaVgFresh(base, st);
  return cons(
    [sym("var"), head(nr)],
    xaAirSroaVgEmit(xaAirMkInst([[head(nr), ty]], op, args, null, null, null), tail(nr))
  );
}

/** Ends the current guard block with `term` and opens block `next` (nil for none). */
export function xaAirSroaVgClose(term: unknown, next: unknown, st: unknown): unknown {
  const blk = xaAirMkBlk(-1n, nth(6n, st), null, xaAirListToVec(reverse(nth(7n, st))), term, null);
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    cons(blk, nth(4n, st)),
    nth(5n, st),
    next,
    null
  ];
}

/** Ends the current guard block with `br cnd next fail` and continues in a fresh block `next`. */
export function xaAirSroaVgBr(cnd: unknown, fail: unknown, st: unknown): unknown {
  const nr = xaAirSroaVgFreshBlk(st);
  return xaAirSroaVgClose(xaAirMkTerm("br", [cnd, [sym("blk-ref"), head(nr), null], fail], null, null), head(nr), tail(nr));
}

/** Emits one equality check per constant slot of `keys` on the refined entry value `ur`, failing to `fail`. */
export function xaAirSroaVgConsts(keys: unknown, consts: unknown, ur: unknown, fail: unknown, st: unknown): unknown {
  if ((keys === null)) {
    return st;
  } else {
    const c = (consts.get(head(keys)) ?? null);
    const ty = head(c);
    const x = xaAirSroaVgDef("sroa_vf", ty, "l.load", [[sym("imm-type"), ty], ur, [sym("imm-i"), head(keys)]], st);
    const e = (
      al_equal(ty, "val")
        ? (() => {
          const y = xaAirSroaVgDef("sroa_vc", "val", "h.const", [tail(c)], tail(x));
          return xaAirSroaVgDef("sroa_vk", "b1", "h.eq", [head(x), head(y)], tail(y));
        })()
        : xaAirSroaVgDef("sroa_vk", "b1", "l.eq", [head(x), tail(c)], tail(x))
    );
    return xaAirSroaVgConsts(tail(keys), consts, ur, fail, xaAirSroaVgBr(head(e), fail, tail(e)));
  }
}

/** Loads the varying fields of the refined entry value `ur`. Returns (slot -> (type . var) . st). */
export function xaAirSroaVgLoads(fields: unknown, ur: unknown, st: unknown, vals: unknown): unknown {
  if ((fields === null)) {
    return cons(vals, st);
  } else {
    const k = head(head(fields));
    const ty = tail(head(fields));
    const x = xaAirSroaVgDef("sroa_vf", ty, "l.load", [[sym("imm-type"), ty], ur, [sym("imm-i"), k]], st);
    return xaAirSroaVgLoads(tail(fields), ur, tail(x), mapPut(vals, k, cons(ty, head(x))));
  }
}

/** Operand `(type . op)` of slot `k` for the copy: a loaded field, an `h.const` of a `val` constant or the immediate. */
export function xaAirSroaVgSlotOp(k: unknown, vals: unknown, consts: unknown, st: unknown): unknown {
  const v = (vals.get(k) ?? null);
  const c = (consts.get(k) ?? null);
  if ((!(v === null))) {
    return cons(v, st);
  } else if (al_equal(head(c), "val")) {
    const r = xaAirSroaVgDef("sroa_vc", "val", "h.const", [tail(c)], st);
    return cons(cons("val", head(r)), tail(r));
  } else {
    return cons(c, st);
  }
}

/** Emits the initializing stores of a raw copy `p` for the slots `keys`. */
export function xaAirSroaVgStores(keys: unknown, p: unknown, vals: unknown, consts: unknown, st: unknown): unknown {
  if ((keys === null)) {
    return st;
  } else {
    const o = xaAirSroaVgSlotOp(head(keys), vals, consts, st);
    return xaAirSroaVgStores(tail(keys), p, vals, consts, xaAirSroaVgEmit(xaAirMkInst(
      null,
      "l.store",
      [[sym("imm-type"), head(head(o))], p, [sym("imm-i"), al_wrap((head(keys) + 5n))], tail(head(o))],
      null,
      null,
      null
    ), tail(o)));
  }
}

/** Emits the elements `k`.. of a boxed vector copy and the `h.vec.new`. Returns (var . st). */
export function xaAirSroaVgVec(n: unknown, k: unknown, vals: unknown, consts: unknown, st: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return xaAirSroaVgDef("sroa_vr", "val", "h.vec.new", reverse(acc), st);
  } else {
    const o = xaAirSroaVgSlotOp(al_wrap((11n + al_wrap((k * 8n)))), vals, consts, st);
    return xaAirSroaVgVec(n, al_wrap((k + 1n)), vals, consts, tail(o), cons(tail(head(o)), acc));
  }
}

/** Emits a fresh record of group `g`'s shape holding the fields of the refined entry value `ur`. Returns (var . st). */
export function xaAirSroaVgBuild(ur: unknown, g: unknown, st: unknown): unknown {
  const r0 = nth(4n, g);
  const ld = xaAirSroaVgLoads(nth(2n, g), ur, st, new Map());
  if ((nth(5n, r0) === null)) {
    return xaAirSroaVgVec(xaAirSroaVecLen(r0), 0n, head(ld), nth(3n, g), tail(ld), null);
  } else {
    const hdr = xaAirSroaRHdr(r0);
    const p = xaAirSroaVgDef("sroa_vp", "ptr", "l.alloc", [[sym("imm-i"), al_wrap(al_div(hdr, 256n))], [sym("imm-i"), hdr]], tail(ld));
    const s1 = xaAirSroaVgStores(mapKeys(xaAirSroaRSlots(r0)), head(p), head(ld), nth(3n, g), tail(p));
    return xaAirSroaVgDef("sroa_vr", "val", "l.tag", [head(p), [sym("imm-i"), 5n]], s1);
  }
}

/**
 * Emits the guard and copy of entry value `u` for group `g`: kind and exact header tests, constant slot checks, field
 * loads and a fresh record of the group shape, any failed test jumping to `fail`. Returns (var . st).
 */
export function xaAirSroaVgExt(u: unknown, g: unknown, fail: unknown, st: unknown): unknown {
  const r0 = nth(4n, g);
  const k = xaAirSroaRKind(r0);
  const c1 = xaAirSroaVgDef("sroa_vk", "b1", "h.is", [[sym("imm-kind"), k], u], st);
  const ur = xaAirSroaVgDef("sroa_vu", "val", "h.refine", [u, [sym("imm-fact"), ["kind", k]]], xaAirSroaVgBr(head(c1), fail, tail(c1)));
  if (al_equal(k, "pair")) {
    const a = xaAirSroaVgDef("sroa_vf", "val", "h.car", [head(ur)], tail(ur));
    const d = xaAirSroaVgDef("sroa_vf", "val", "h.cdr", [head(ur)], tail(a));
    return xaAirSroaVgDef("sroa_vr", "val", "h.cons", [head(a), head(d)], tail(d));
  } else {
    const h = xaAirSroaVgDef("sroa_vh", "i64", "l.load", [[sym("imm-type"), "i64"], head(ur), [sym("imm-i"), al_wrap((0n - xaAirSroaRTag(r0)))]], tail(ur));
    const c2 = xaAirSroaVgDef("sroa_vk", "b1", "l.eq", [head(h), [sym("imm-i"), xaAirSroaRHdr(r0)]], tail(h));
    const s3 = xaAirSroaVgConsts(mapKeys(nth(3n, g)), nth(3n, g), head(ur), fail, xaAirSroaVgBr(head(c2), fail, tail(c2)));
    return xaAirSroaVgBuild(head(ur), g, s3);
  }
}

/** Entry-value positions `(j . group)` of one entry edge: versioned parameters fed a variable that aliases no root. */
export function xaAirSroaVeExts(args: unknown, j: bigint, gm: unknown, vx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const g = ((gm === null) ? null : (gm.get(j) ?? null));
    const nm = xaAirSroaVname(head(args));
    const ext = (
      al_bool((!(g === null))) &&
      (
        al_bool((!(nm === null))) &&
        al_bool((!((nth(1n, vx)).has(nm) && (nth(2n, vx)).has(((nth(1n, vx)).get(nm) ?? null)))))
      )
    );
    return xaAirSroaVeExts(tail(args), al_wrap((j + 1n)), gm, vx, (al_truthy(ext) ? cons(cons(j, g), acc) : acc));
  }
}

/** Guards and copies every entry value of `ex`. Returns (index -> copy var . st), recording the copies in `st`. */
export function xaAirSroaVgExts(ex: unknown, args: unknown, fail: unknown, st: unknown, subs: unknown): unknown {
  if ((ex === null)) {
    return cons(subs, st);
  } else {
    const j = head(head(ex));
    const r = xaAirSroaVgExt(nth(j, args), tail(head(ex)), fail, st);
    const s1 = tail(r);
    return xaAirSroaVgExts(tail(ex), args, fail, [
      nth(0n, s1),
      nth(1n, s1),
      nth(2n, s1),
      nth(3n, s1),
      nth(4n, s1),
      cons(nth(1n, head(r)), nth(5n, s1)),
      nth(6n, s1),
      nth(7n, s1)
    ], mapPut(subs, j, head(r)));
  }
}

/** Edge arguments with the guarded positions replaced by their copies. */
export function xaAirSroaVeSubargs(args: unknown, j: bigint, subs: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const r = (subs.get(j) ?? null);
    return xaAirSroaVeSubargs(tail(args), al_wrap((j + 1n)), subs, cons(((r === null) ? head(args) : r), acc));
  }
}

/**
 * Routes one edge through a guard chain when it feeds an unknown value to a versioned parameter: success copies the
 * value and continues into the loop, failure takes `bm` (a fixed edge, or the clone of the target under the map `bm`).
 * Returns (edge . st).
 */
export function xaAirSroaVeEdge(ref: unknown, vx: unknown, bm: unknown, st: unknown): unknown {
  const ex = xaAirSroaVeExts(nth(2n, ref), 0n, ((nth(0n, vx)).get(nth(1n, ref)) ?? null), vx, null);
  if ((ex === null)) {
    return cons(ref, st);
  } else {
    const nr = xaAirSroaVgFreshBlk(st);
    const s0 = tail(nr);
    const s1 = [nth(0n, s0), nth(1n, s0), nth(2n, s0), nth(3n, s0), nth(4n, s0), nth(5n, s0), head(nr), null];
    const gr = xaAirSroaVgExts(ex, nth(2n, ref), (mapp(bm) ? [sym("blk-ref"), (bm.get(nth(1n, ref)) ?? null), nth(2n, ref)] : bm), s1, new Map());
    const jt = xaAirMkTerm(
      "jump",
      [[sym("blk-ref"), nth(1n, ref), xaAirSroaVeSubargs(nth(2n, ref), 0n, head(gr), null)]],
      null,
      null
    );
    return cons([sym("blk-ref"), head(nr), null], xaAirSroaVgClose(jt, null, tail(gr)));
  }
}

/** Rewrites the entry terminator operands edge by edge. Returns (ops . st). */
export function xaAirSroaVeOps(ops: unknown, vx: unknown, bm: unknown, st: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return cons(reverse(acc), st);
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      const r = xaAirSroaVeEdge(op, vx, bm, st);
      return xaAirSroaVeOps(tail(ops), vx, bm, tail(r), cons(head(r), acc));
    } else if ((al_eq(tag, sym("sw-arm")) && al_eq(xaAirVOpTag(nth(2n, op)), sym("blk-ref")))) {
      const r = xaAirSroaVeEdge(nth(2n, op), vx, bm, st);
      return xaAirSroaVeOps(tail(ops), vx, bm, tail(r), cons([sym("sw-arm"), nth(1n, op), head(r)], acc));
    } else {
      return xaAirSroaVeOps(tail(ops), vx, bm, st, cons(op, acc));
    }
  }
}

/** True when some edge of `ops` feeds an unknown value to a versioned parameter. */
export function xaAirSroaVeAnyP(ops: unknown, vx: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("blk-ref")) &&
    pairp(xaAirSroaVeExts(nth(2n, head(ops)), 0n, ((nth(0n, vx)).get(nth(1n, head(ops))) ?? null), vx, null)))) {
    return true;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("sw-arm"))) {
    return xaAirSroaVeAnyP(cons(nth(2n, head(ops)), tail(ops)), vx);
  } else {
    return xaAirSroaVeAnyP(tail(ops), vx);
  }
}

/**
 * Extends the guard tails of an already versioned function: each tail edge feeding unknown values (fields an earlier
 * copy loaded) to versioned parameters gets its own guard chain failing to the tail's failure edge. Returns
 * (fn . copy-names).
 */
export function xaAirSroaChainExtend(fn: unknown, vx: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const st0 = [
    xaAirSroaDefnames(blocks, 0n, nb, new Map()),
    new Map(),
    xaAirSroaBlkidx(blocks, 0n, nb, new Map()),
    0n,
    null,
    null,
    null,
    null
  ];
  const r = xaAirSroaCeBlocks(blocks, 0n, nb, vx, st0, null);
  return cons(
    xaAirOptRebuildFn(fn, xaAirListToVec(xaAppendFast(head(r), reverse(nth(4n, tail(r)))))),
    nth(5n, tail(r))
  );
}

/** Blocks with every guard tail terminator routed through new guard chains. Returns (blocks . st). */
export function xaAirSroaCeBlocks(blocks: unknown, b: unknown, nb: unknown, vx: unknown, st: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return cons(reverse(acc), st);
  } else {
    const blk = al_vec_ref(blocks, b);
    const f = ((nth(3n, vx)).get(b) ?? null);
    const term = xaAirBlkTerm(blk);
    const er = ((f === null) ? null : xaAirSroaVeOps(xaAirTermArgs(term), vx, f, st, null));
    return xaAirSroaCeBlocks(blocks, al_wrap((b + 1n)), nb, vx, ((er === null) ? st : tail(er)), cons(
      (
        (er === null)
          ? blk
          : xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirBlkInsts(blk),
            xaAirMkTerm(xaAirTermOp(term), head(er), xaAirTermSrc(term), xaAirTermAttrs(term)),
            xaAirBlkAttrs(blk)
          )
      ),
      acc
    ));
  }
}

/**
 * Loop-versioned copy of `fn` under plan `vx`: the entry block, its guard chains, the blocks to optimize and a renamed
 * original copy behind every failed guard. Returns (fn . copy-names).
 */
export function xaAirSroaVersion(fn: unknown, vx: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const vt = xaAirSroaDefnames(blocks, 0n, nb, new Map());
  const cm = xaAirSroaClMaps(blocks, 1n, nb, vt, xaAirSroaBlkidx(blocks, 0n, nb, new Map()), new Map(), new Map(), new Map());
  const e = al_vec_ref(blocks, 0n);
  const term = xaAirBlkTerm(e);
  const er = xaAirSroaVeOps(xaAirTermArgs(term), vx, nth(1n, cm), [vt, nth(3n, cm), nth(2n, cm), 0n, null, null, null, null], null);
  const ne = xaAirMkBlk(
    0n,
    xaAirBlkName(e),
    xaAirBlkParams(e),
    xaAirBlkInsts(e),
    xaAirMkTerm(xaAirTermOp(term), head(er), xaAirTermSrc(term), xaAirTermAttrs(term)),
    xaAirBlkAttrs(e)
  );
  const ob = xaAirSroaClBlocks(blocks, 1n, nb, nth(0n, cm), nth(1n, cm), null);
  const body = tail(xaAirOptLicmVecToList(blocks, al_wrap((nb - 1n)), null));
  return cons(
    xaAirOptRebuildFn(
      fn,
      xaAirListToVec(cons(ne, xaAppendFast(body, xaAppendFast(reverse(nth(4n, tail(er))), ob))))
    ),
    nth(5n, tail(er))
  );
}

/** Name -> function index of a module's functions. */
export function xaAirSroaFnMap(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    return xaAirSroaFnMap(tail(fns), mapPut(m, xaAirFnName(head(fns)), head(fns)));
  }
}

/**
 * True when every attribute of a closure call site is semantic-free for a direct call: `pure`, `cap` (the inliner checks
 * the callee's capabilities) or a `ret-guard` of `any`.
 */
export function xaAirSroaCloAttrsOk(attrs: unknown): unknown {
  if ((attrs === null)) {
    return true;
  } else if ((!pairp(head(attrs)))) {
    return null;
  } else if ((al_equal(head(head(attrs)), "pure") || al_equal(head(head(attrs)), "cap"))) {
    return xaAirSroaCloAttrsOk(tail(attrs));
  } else if ((al_equal(head(head(attrs)), "ret-guard") && al_equal(nth(1n, head(attrs)), "any"))) {
    return xaAirSroaCloAttrsOk(tail(attrs));
  } else {
    return null;
  }
}

/** True when every parameter spec of `ps` has type `val`. */
export function xaAirSroaAllValP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((!(al_equal(al_str(xaAirVParamType(head(ps))), "val")))) {
    return null;
  } else {
    return xaAirSroaAllValP(tail(ps));
  }
}

/**
 * True when `fn` can stand behind a devirtualized closure: one `val` result, `val` parameters, no instrumentation or
 * special entry attribute and no variadic result.
 */
export function xaAirSroaLamOkP(fn: unknown): unknown {
  return (
    (!(fn === null))
      ? (
        al_equal(xaAirFnRets(fn), ["val"])
          ? (
            (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn)))
              ? (
                al_truthy(xaAirSroaAllValP(xaAirFnParams(fn)))
                  ? al_bool((xaListLen(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(fn), 0n))) === xaListLen(xaAirFnParams(fn))))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Collects `l.clo.self` results of one block's instructions into the set `s`. */
export function xaAirSroaSelfInsts(insts: unknown, i: unknown, n: unknown, s: unknown): unknown {
  if ((i >= n)) {
    return s;
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirSroaSelfInsts(insts, al_wrap((i + 1n)), n, (
      (al_equal(al_str(xaAirInstOp(ins)), "l.clo.self") && (!(xaAirSroaDst1(ins) === null)))
        ? mapPut(s, xaAirSroaDst1(ins), true)
        : s
    ));
  }
}

/**
 * Environment rewrite of one block of a lambda: capture loads become cap parameters (`subst`), `l.clo.self` and those
 * loads are deleted (`dels`). Returns `(subst dels)` or nil when the closure itself is used any other way.
 */
export function xaAirSroaEnvInsts(insts: unknown, i: unknown, n: unknown, b: unknown, selfs: unknown, ncaps: unknown, cps: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const hit = al_bool((al_len(xaAirSroaCountRefs(args, selfs, new Map())) > 0n));
    const off = ((xaListLen(args) === 3n) ? xaAirSroaImmInt(nth(2n, args)) : null);
    const k = ((off === null) ? -1n : al_wrap(al_div(al_wrap((off - 36n)), 8n)));
    const capP = (
      al_truthy(hit)
        ? (
          al_equal(op, "l.load") &&
          (
            al_equal(xaAirSroaImmType(head(args)), "val") &&
            (
              al_bool(selfs.has(xaAirSroaVname(nth(1n, args)))) &&
              (
                al_bool((!(off === null))) &&
                (
                  al_bool((off >= 36n)) &&
                  (
                    al_bool((al_mod(al_wrap((off - 36n)), 8n) === 0n)) &&
                    (al_bool((k < ncaps)) && al_bool((!(xaAirSroaDst1(ins) === null))))
                  )
                )
              )
            )
          )
        )
        : null
    );
    if (al_equal(op, "l.clo.self")) {
      return xaAirSroaEnvInsts(insts, al_wrap((i + 1n)), n, b, selfs, ncaps, cps, [nth(0n, st), mapPut(nth(1n, st), xaAirSroaKey(b, i), true)]);
    } else if ((!al_truthy(hit))) {
      return xaAirSroaEnvInsts(insts, al_wrap((i + 1n)), n, b, selfs, ncaps, cps, st);
    } else if (al_truthy(capP)) {
      return xaAirSroaEnvInsts(insts, al_wrap((i + 1n)), n, b, selfs, ncaps, cps, [
        mapPut(nth(0n, st), xaAirSroaDst1(ins), [sym("var"), nth(k, cps)]),
        mapPut(nth(1n, st), xaAirSroaKey(b, i), true)
      ]);
    } else {
      return null;
    }
  }
}

/** Environment rewrite over every block of a lambda (terminators may not use the closure). Returns `(subst dels)` or nil. */
export function xaAirSroaEnvBlocks(blocks: unknown, b: unknown, nb: unknown, selfs: unknown, ncaps: unknown, cps: unknown, st: unknown): unknown {
  if (((st === null) || (b >= nb))) {
    return st;
  } else if ((al_len(xaAirSroaCountRefs(xaAirTermArgs(xaAirBlkTerm(al_vec_ref(blocks, b))), selfs, new Map())) > 0n)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaEnvBlocks(blocks, al_wrap((b + 1n)), nb, selfs, ncaps, cps, xaAirSroaEnvInsts(insts, 0n, al_len(insts), b, selfs, ncaps, cps, st));
  }
}

/** Instructions of one block without the keys of `dels`. */
export function xaAirSroaKeepInsts(insts: unknown, i: unknown, n: unknown, b: unknown, dels: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirSroaKeepInsts(insts, al_wrap((i + 1n)), n, b, dels, (dels.has(xaAirSroaKey(b, i)) ? acc : cons(al_vec_ref(insts, i), acc)));
  }
}

/** Blocks without the deleted instructions; the entry block gets `pre` prepended to its parameters. */
export function xaAirSroaEnvRebuild(blocks: unknown, b: unknown, nb: unknown, dels: unknown, pre: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    return xaAirSroaEnvRebuild(blocks, al_wrap((b + 1n)), nb, dels, pre, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        ((b === 0n) ? xaAppendFast(pre, xaAirBlkParams(blk)) : xaAirBlkParams(blk)),
        xaAirSroaKeepInsts(insts, 0n, al_len(insts), b, dels, null),
        xaAirBlkTerm(blk),
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/** Fresh parameter specs `(name val nil)` for `n` captured values. */
export function xaAirSroaCapParams(n: unknown, k: bigint, vt: unknown, taken: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return reverse(acc);
  } else {
    const nm = xaAirOptLicmFresh("sroa_cap", "", k, vt, taken);
    return xaAirSroaCapParams(n, al_wrap((k + 1n)), vt, mapPut(taken, nm, true), cons([nm, "val", null], acc));
  }
}

/** Builds the function `name` taking `pre` (fresh parameter specs) before the parameters of `fn`, over `blocks`. */
export function xaAirSroaMkLike(fn: unknown, name: unknown, pre: unknown, blocks: unknown): unknown {
  return xaAirOptRebuildFn(
    xaAirMkFn(
      name,
      xaAppendFast(pre, xaAirFnParams(fn)),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      blocks,
      new Map(),
      null,
      new Map(),
      xaAirFnAttrs(fn)
    ),
    blocks
  );
}

/**
 * Environment-unpacked copy `name` of lambda `fn` for `ncaps` captures: the captures become leading parameters and every
 * capture load reads them, or nil when the lambda uses its closure any other way.
 */
export function xaAirSroaEnvFn(fn: unknown, ncaps: unknown, name: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const selfs = xaAirSroaSelfScan(blocks, 0n, nb, new Map());
  const vt = xaAirSroaDefnames(blocks, 0n, nb, new Map());
  const pre = xaAirSroaCapParams(ncaps, 0n, vt, new Map(), null);
  const cps = xaAirSroaDstNames(reverse(pre), null);
  const st = xaAirSroaEnvBlocks(blocks, 0n, nb, selfs, ncaps, cps, [new Map(), new Map()]);
  if ((st === null)) {
    return null;
  } else {
    const bs = xaAirSroaEnvRebuild(blocks, 0n, nb, nth(1n, st), pre, null);
    return xaAirSroaMkLike(fn, name, pre, xaAirOptApplySubstBlks(bs, 0n, nb, nth(0n, st), null));
  }
}

/** `l.clo.self` results of every block. */
export function xaAirSroaSelfScan(blocks: unknown, b: unknown, nb: unknown, s: unknown): unknown {
  if ((b >= nb)) {
    return s;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaSelfScan(blocks, al_wrap((b + 1n)), nb, xaAirSroaSelfInsts(insts, 0n, al_len(insts), s));
  }
}

/** Data kinds under which an unpacked lambda or specialized higher-order function is checked as an inline candidate. */
export function xaAirSroaCloKinds(dk: unknown): unknown {
  return mapPut(mapPut(dk, sym("rt-ok"), true), sym("trap-ok"), true);
}

/** Fresh module-unique name `<base>__sroa_env<k>`. */
export function xaAirSroaCloName(base: unknown, fm: unknown, pend: unknown, k: bigint): unknown {
  const nm = (base + ("__sroa_env" + numberToString(k)));
  if ((fm.has(nm) || pend.has(nm))) {
    return xaAirSroaCloName(base, fm, pend, al_wrap((k + 1n)));
  } else {
    return nm;
  }
}

/** Local closure roots of one block: `name -> (target nparams caps)` for each `h.clo.new` of a known lambda. */
export function xaAirSroaCloInsts(insts: unknown, i: unknown, n: unknown, fm: unknown, roots: unknown): unknown {
  if ((i >= n)) {
    return roots;
  } else {
    const ins = al_vec_ref(insts, i);
    const args = xaAirInstArgs(ins);
    const d0 = xaAirSroaDst1(ins);
    const tgt = (
      ((!(d0 === null)) &&
        al_equal(al_str(xaAirInstOp(ins)), "h.clo.new") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
        ? (fm.get(al_str(nth(1n, head(args)))) ?? null)
        : null
    );
    const ok = (
      (!(tgt === null))
        ? (
          al_truthy(xaAirSroaLamOkP(tgt))
            ? (
              al_bool((!al_truthy(xaAirVIsConsumingP(ins)))) &&
              al_bool((!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))))
            )
            : null
        )
        : null
    );
    return xaAirSroaCloInsts(insts, al_wrap((i + 1n)), n, fm, (
      al_truthy(ok)
        ? mapPut(roots, d0, [xaAirFnName(tgt), xaListLen(xaAirFnParams(tgt)), tail(args)])
        : roots
    ));
  }
}

/** Local closure roots of a function. */
export function xaAirSroaCloRoots(blocks: unknown, b: unknown, nb: unknown, fm: unknown, roots: unknown): unknown {
  if ((b >= nb)) {
    return roots;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaCloRoots(blocks, al_wrap((b + 1n)), nb, fm, xaAirSroaCloInsts(insts, 0n, al_len(insts), fm, roots));
  }
}

/** Aliases each parameter of the components `labs` fed by exactly one closure root. Returns (alias . pmap). */
export function xaAirSroaCloAliasGrps(labs: unknown, gm: unknown, inc: unknown, alias: unknown, roots: unknown, cand: unknown, pmap: unknown): unknown {
  if ((labs === null)) {
    return cons(alias, pmap);
  } else {
    const ps = (gm.get(head(labs)) ?? null);
    const fe = xaAirSroaGf(ps, inc, alias, roots, cand, cons(new Map(), null));
    const fs = mapKeys(head(fe));
    if ((pairp(fs) && (tail(fs) === null) && (!al_truthy(tail(fe))))) {
      return xaAirSroaCloAliasGrps(tail(labs), gm, inc, xaAirSroaCloAliasPs(ps, head(fs), alias), roots, cand, xaAirSroaCloPmap(ps, cand, pmap));
    } else {
      return xaAirSroaCloAliasGrps(tail(labs), gm, inc, alias, roots, cand, pmap);
    }
  }
}

/** Maps every name of `ps` to root `rn`. */
export function xaAirSroaCloAliasPs(ps: unknown, rn: unknown, alias: unknown): unknown {
  if ((ps === null)) {
    return alias;
  } else {
    return xaAirSroaCloAliasPs(tail(ps), rn, mapPut(alias, head(ps), rn));
  }
}

/** Records the `(block . index)` of every parameter of `ps`. */
export function xaAirSroaCloPmap(ps: unknown, cand: unknown, pmap: unknown): unknown {
  if ((ps === null)) {
    return pmap;
  } else {
    return xaAirSroaCloPmap(tail(ps), cand, mapPut(pmap, head(ps), (cand.get(head(ps)) ?? null)));
  }
}

/**
 * Aliases of the closure roots through block parameters every edge feeds with one closure (greatest fixed point, so a
 * closure carried unchanged around a loop stays known). Returns (alias . pmap).
 */
export function xaAirSroaCloAlias(blocks: unknown, nb: unknown, badt: unknown, roots: unknown): unknown {
  const alias = xaAirSroaSeedAlias(mapKeys(roots), new Map());
  const inc = xaAirSroaIncSrc(blocks, 0n, nb, new Map());
  const cand0 = xaAirSroaGcBlocks(blocks, 0n, nb, inc, badt, alias, new Map());
  const names = mapKeys(cand0);
  const n = al_wrap((xaListLen(names) + 1n));
  if ((names === null)) {
    return cons(alias, new Map());
  } else {
    const cand = xaAirSroaGcFix(names, inc, alias, roots, cand0, null, n);
    const pairs = xaAirSroaGcPairs(names, inc, cand, null);
    const gm = xaAirSroaLabGroups(names, xaAirSroaLabFix(pairs, xaAirSroaLabInit(names, 0n, new Map()), n), cand, new Map());
    return xaAirSroaCloAliasGrps(mapKeys(gm), gm, inc, alias, roots, cand, new Map());
  }
}

/**
 * Site of a closure use at operand `pos` of instruction `ins`, or nil when it escapes: 'fc (`rt_b_funcall`), 'clo
 * (`call.clo`) with the target's arity, or `(hof . name)` (the closure passed to a known function).
 */
export function xaAirSroaCloSite(ins: unknown, pos: unknown, info: unknown, fm: unknown, fname: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const one = (
    pairp(dsts) &&
    (al_bool((tail(dsts) === null)) && al_equal(al_str(xaAirVDstType(head(dsts))), "val"))
  );
  const aok = xaAirSroaCloAttrsOk(xaAirInstAttrs(ins));
  const n = xaListLen(args);
  if ((!(al_truthy(one) && al_truthy(aok)))) {
    return null;
  } else if ((al_equal(op, "call.rt") &&
    (pos === 1n) &&
    al_equal(xaAirVCalleeName(args), "rt_b_funcall") &&
    (al_wrap((n - 2n)) === nth(1n, info)))) {
    return sym("fc");
  } else if ((al_equal(op, "call.clo") && (pos === 0n) && (al_wrap((n - 1n)) === nth(1n, info)))) {
    return sym("clo");
  } else if ((al_equal(op, "call") &&
    (pos >= 1n) &&
    (xaAirInstAttrs(ins) === null) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    fm.has(xaAirVCalleeName(args)) &&
    (!(al_equal(xaAirVCalleeName(args), fname))))) {
    return [sym("hof"), xaAirVCalleeName(args), pos];
  } else {
    return null;
  }
}

/** Classifies the closure uses of one block's instructions. Returns `(bad sites)`, sites mapping a root to `(key . site)`. */
export function xaAirSroaCloClsInsts(insts: unknown, i: unknown, n: unknown, b: unknown, cctx: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const good = nth(0n, cctx);
    const hits = xaAirSroaAliasArgs(xaAirInstArgs(ins), 0n, nth(4n, cctx), good, null);
    const rn = ((pairp(hits) && (tail(hits) === null)) ? tail(head(hits)) : null);
    const s = (
      (rn === null)
        ? null
        : xaAirSroaCloSite(ins, head(head(hits)), (good.get(rn) ?? null), nth(2n, cctx), nth(3n, cctx))
    );
    return xaAirSroaCloClsInsts(insts, al_wrap((i + 1n)), n, b, cctx, ((hits === null) ? st : ((s === null) ? [xaAirSroaMarkBad(hits, nth(0n, st)), nth(1n, st)] : [
      nth(0n, st),
      mapPut(nth(1n, st), rn, cons(cons(xaAirSroaKey(b, i), s), ((nth(1n, st)).get(rn) ?? null)))
    ])));
  }
}

/**
 * Classifies a terminator: a `tailcall.clo` of a closure with matching arity is a 'tail site (keyed -1-b); other
 * operands escape unless they are edges into a parameter aliasing the same closure.
 */
export function xaAirSroaCloClsTerm(term: unknown, b: unknown, cctx: unknown, st: unknown): unknown {
  const args = xaAirTermArgs(term);
  const good = nth(0n, cctx);
  const hits = xaAirSroaAliasArgs(args, 0n, nth(4n, cctx), good, null);
  const rn = ((pairp(hits) && (tail(hits) === null) && (head(head(hits)) === 0n)) ? tail(head(hits)) : null);
  if (((!(rn === null)) &&
    al_equal(al_str(xaAirTermOp(term)), "tailcall.clo") &&
    al_truthy(xaAirSroaCloAttrsOk(xaAirTermAttrs(term))) &&
    (al_wrap((xaListLen(args) - 1n)) === nth(1n, (good.get(rn) ?? null))))) {
    return [
      nth(0n, st),
      mapPut(nth(1n, st), rn, cons(cons(al_wrap((-1n - b)), sym("tail")), ((nth(1n, st)).get(rn) ?? null)))
    ];
  } else {
    return [xaAirSroaClassifyTerm(args, nth(4n, cctx), good, nth(0n, st)), nth(1n, st)];
  }
}

/** Classifies the closure uses of every block. Returns `(bad sites)`. */
export function xaAirSroaCloCls(blocks: unknown, b: unknown, nb: unknown, cctx: unknown, st: unknown): unknown {
  if ((b >= nb)) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const s1 = xaAirSroaCloClsInsts(insts, 0n, al_len(insts), b, cctx, st);
    return xaAirSroaCloCls(blocks, al_wrap((b + 1n)), nb, cctx, xaAirSroaCloClsTerm(xaAirBlkTerm(blk), b, cctx, s1));
  }
}

/** Closure analysis of a function: `(roots alias pmap bad sites)` for the closure roots `roots`. */
export function xaAirSroaCloAnalyze(fn: unknown, roots: unknown, fm: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const cfg = xaAirSroaCfgLoop(blocks, 0n, nb, new Map(), new Map());
  const ap = xaAirSroaCloAlias(blocks, nb, tail(cfg), roots);
  const ectx = [
    null,
    head(ap),
    blocks,
    xaAirSroaBlkidx(blocks, 0n, nb, new Map()),
    tail(ap),
    null,
    new Map(),
    new Map(),
    new Map()
  ];
  const cl = xaAirSroaCloCls(blocks, 0n, nb, [roots, head(ap), fm, xaAirFnName(fn), ectx], [new Map(), new Map()]);
  return [roots, head(ap), tail(ap), nth(0n, cl), nth(1n, cl)];
}

/** First closure root of `rns` free of escapes with at least one site, or nil. */
export function xaAirSroaCloPick(rns: unknown, an: unknown): unknown {
  if ((rns === null)) {
    return null;
  } else if (((!(nth(3n, an)).has(head(rns))) && pairp(((nth(4n, an)).get(head(rns)) ?? null)))) {
    return head(rns);
  } else {
    return xaAirSroaCloPick(tail(rns), an);
  }
}

/** First higher-order site `(key . (hof . name))` among `sites`, or nil. */
export function xaAirSroaCloHofSite(sites: unknown): unknown {
  if ((sites === null)) {
    return null;
  } else if (pairp(tail(head(sites)))) {
    return head(sites);
  } else {
    return xaAirSroaCloHofSite(tail(sites));
  }
}

/** Instruction at key `key` of a block vector. */
export function xaAirSroaInstAt(blocks: unknown, key: unknown): unknown {
  return al_vec_ref(xaAirBlkInsts(al_vec_ref(blocks, al_wrap(al_div(key, 1048576n)))), al_mod(key, 1048576n));
}

/** List `xs` without its element at index `k`. */
export function xaAirSroaDropNth(xs: unknown, k: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((k === 0n)) {
    return xaAppendFast(reverse(acc), tail(xs));
  } else {
    return xaAirSroaDropNth(tail(xs), al_wrap((k - 1n)), cons(head(xs), acc));
  }
}

/** Variable operands of parameter specs. */
export function xaAirSroaParamVars(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaAirSroaParamVars(tail(ps), cons([sym("var"), nth(0n, head(ps))], acc));
  }
}

/** Direct call of a devirtualized closure site: `(call (sym tgt) caps... rest...)` with the site's results and facts. */
export function xaAirSroaCloCall(ins: unknown, tgt: unknown, caps: unknown, rest: unknown): unknown {
  return xaAirMkInst(
    xaAirInstDsts(ins),
    "call",
    cons([sym("imm-sym"), tgt], xaAppendFast(caps, rest)),
    xaAirInstFacts(ins),
    xaAirInstSrc(ins),
    null
  );
}

/** Instruction replacements of the direct sites `sites` (key -> inst) for target `tgt` and captured operands `caps`. */
export function xaAirSroaCloReps(sites: unknown, blocks: unknown, tgt: unknown, caps: unknown, reps: unknown): unknown {
  if ((sites === null)) {
    return reps;
  } else {
    const k = head(head(sites));
    const s = tail(head(sites));
    const ins = ((k < 0n) ? null : xaAirSroaInstAt(blocks, k));
    const args = ((ins === null) ? null : xaAirInstArgs(ins));
    return xaAirSroaCloReps(tail(sites), blocks, tgt, caps, (al_eq(s, sym("fc")) ? mapPut(reps, k, xaAirSroaCloCall(ins, tgt, caps, tail(tail(args)))) : (al_eq(s, sym("clo")) ? mapPut(reps, k, xaAirSroaCloCall(ins, tgt, caps, tail(args))) : reps)));
  }
}

/**
 * Terminator replacements of the tail sites (block -> (extra-inst . term)): a direct `tailcall` when `spec`, else a
 * direct call returning its result. Returns (treps . taken).
 */
export function xaAirSroaCloTreps(sites: unknown, blocks: unknown, tgt: unknown, caps: unknown, spec: unknown, vt: unknown, taken: unknown, treps: unknown): unknown {
  if ((sites === null)) {
    return cons(treps, taken);
  } else {
    const k = head(head(sites));
    const b = al_wrap((-1n - k));
    const term = ((k < 0n) ? xaAirBlkTerm(al_vec_ref(blocks, b)) : null);
    const rest = ((term === null) ? null : tail(xaAirTermArgs(term)));
    const cargs = cons([sym("imm-sym"), tgt], xaAppendFast(caps, rest));
    const nm = (((term === null) || al_truthy(spec)) ? null : xaAirOptLicmFresh("sroa_ct", "", b, vt, taken));
    return xaAirSroaCloTreps(tail(sites), blocks, tgt, caps, spec, vt, ((nm === null) ? taken : mapPut(taken, nm, true)), ((term === null) ? treps : (al_truthy(spec) ? mapPut(treps, b, cons(null, xaAirMkTerm("tailcall", cargs, xaAirTermSrc(term), null))) : mapPut(treps, b, cons(
      xaAirMkInst([[nm, "val"]], "call", cargs, null, xaAirTermSrc(term), null),
      xaAirMkTerm("ret", [[sym("var"), nm]], xaAirTermSrc(term), null)
    )))));
  }
}

/** Dropped alias parameters of closure root `rn`: block name -> indices. */
export function xaAirSroaCloDrop(ps: unknown, alias: unknown, pmap: unknown, rn: unknown, drop: unknown): unknown {
  if ((ps === null)) {
    return drop;
  } else {
    const pj = (pmap.get(head(ps)) ?? null);
    return xaAirSroaCloDrop(tail(ps), alias, pmap, rn, (
      al_equal((alias.get(head(ps)) ?? null), rn)
        ? mapPut(drop, head(pj), cons(tail(pj), (drop.get(head(pj)) ?? null)))
        : drop
    ));
  }
}

/** Instructions of one block under the replacements `reps`, reversed onto `acc`. */
export function xaAirSroaCloRwInsts(insts: unknown, i: unknown, n: unknown, b: unknown, reps: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const r = (reps.get(xaAirSroaKey(b, i)) ?? null);
    return xaAirSroaCloRwInsts(insts, al_wrap((i + 1n)), n, b, reps, cons(((r === null) ? al_vec_ref(insts, i) : r), acc));
  }
}

/**
 * Rewrites every block for closure devirtualization: replaced instructions and terminators, alias parameters and
 * their edge arguments dropped.
 */
export function xaAirSroaCloRw(blocks: unknown, b: unknown, nb: unknown, reps: unknown, treps: unknown, drop: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const tr = (treps.get(b) ?? null);
    const tbl = [new Map(), new Map(), new Map(), drop, new Map(), null];
    const ri = xaAirSroaCloRwInsts(insts, 0n, al_len(insts), b, reps, null);
    const t0 = xaAirBlkTerm(blk);
    const term = (
      (tr === null)
        ? xaAirMkTerm(
          xaAirTermOp(t0),
          xaAirSroaSubstOps(xaAirTermArgs(t0), tbl, null),
          xaAirTermSrc(t0),
          xaAirTermAttrs(t0)
        )
        : tail(tr)
    );
    return xaAirSroaCloRw(blocks, al_wrap((b + 1n)), nb, reps, treps, drop, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        bname,
        xaAirSroaRwParams(xaAirBlkParams(blk), 0n, (drop.get(bname) ?? null), null, tbl, null),
        xaAirListToVec(reverse((((!(tr === null)) && (!(head(tr) === null))) ? cons(head(tr), ri) : ri))),
        term,
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/**
 * Devirtualized blocks of closure root `rn` under analysis `an`: every site calls `tgt` with `caps` directly (tail sites
 * as a direct tailcall when `spec`), alias parameters dropped, plus the extra dropped parameters `drop0`.
 */
export function xaAirSroaCloApply(blocks: unknown, an: unknown, rn: unknown, tgt: unknown, caps: unknown, spec: unknown, drop0: unknown): unknown {
  const sites = ((nth(4n, an)).get(rn) ?? null);
  const nb = al_len(blocks);
  const tr = xaAirSroaCloTreps(sites, blocks, tgt, caps, spec, xaAirSroaDefnames(blocks, 0n, nb, new Map()), new Map(), new Map());
  return xaAirSroaCloRw(blocks, 0n, nb, xaAirSroaCloReps(sites, blocks, tgt, caps, new Map()), head(tr), xaAirSroaCloDrop(mapKeys(nth(2n, an)), nth(1n, an), nth(2n, an), rn, drop0), null);
}

/** True when no block of `blocks` ends in a direct or unknown tail call. */
export function xaAirSroaNoTailP(blocks: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return true;
  } else if (al_truthy((() => {
    const op = al_str(xaAirTermOp(xaAirBlkTerm(al_vec_ref(blocks, b))));
    return (al_equal(op, "tailcall") || (al_equal(op, "tailcall.u") || al_equal(op, "tailcall.clo")));
  })())) {
    return null;
  } else {
    return xaAirSroaNoTailP(blocks, al_wrap((b + 1n)), nb);
  }
}

/** True when a site list holds a tail site. */
export function xaAirSroaHasTailP(sites: unknown): unknown {
  if ((sites === null)) {
    return null;
  } else if (al_eq(tail(head(sites)), sym("tail"))) {
    return true;
  } else {
    return xaAirSroaHasTailP(tail(sites));
  }
}

/**
 * Specialization `name` of higher-order function `h` for a closure passed as its parameter `idx`: the parameter becomes
 * leading capture parameters and every call of it a direct call of `tgt`. Nil when `h` uses the closure otherwise.
 */
export function xaAirSroaHofSpec(h: unknown, idx: unknown, tgt: unknown, nparams: unknown, ncaps: unknown, name: unknown, fm: unknown): unknown {
  const blocks = xaAirFnBlocks(h);
  const nb = al_len(blocks);
  const e = al_vec_ref(blocks, 0n);
  const p = nth(idx, xaAirBlkParams(e));
  const v = ((p === null) ? null : xaAirVParamName(p));
  const roots = ((v === null) ? new Map() : mapPut(new Map(), v, [tgt, nparams, null]));
  const an = (((v === null) || (!al_truthy(xaAirSroaLamOkP(h)))) ? null : xaAirSroaCloAnalyze(h, roots, fm));
  const sites = ((an === null) ? null : ((nth(4n, an)).get(v) ?? null));
  if (((an === null) ||
    (nth(3n, an)).has(v) ||
    (sites === null) ||
    (!(xaAirSroaCloHofSite(sites) === null)))) {
    return null;
  } else {
    const pre = xaAirSroaCapParams(ncaps, 0n, xaAirSroaDefnames(blocks, 0n, nb, new Map()), new Map(), null);
    const bs = xaAirSroaCloApply(blocks, an, v, tgt, xaAirSroaParamVars(pre, null), true, mapPut(new Map(), xaAirBlkName(e), [idx]));
    const bs2 = xaAirSroaEnvRebuild(bs, 0n, nb, new Map(), pre, null);
    return xaAirOptRebuildFn(
      xaAirMkFn(
        name,
        xaAppendFast(pre, xaAirSroaDropNth(xaAirFnParams(h), idx, null)),
        xaAirFnRets(h),
        xaAirFnEffects(h),
        xaAirFnCaps(h),
        bs2,
        new Map(),
        null,
        new Map(),
        xaAirFnAttrs(h)
      ),
      bs2
    );
  }
}

/** True when an operand list names one of the functions of `pend` by symbol. */
export function xaAirSroaNamesPendP(ops: unknown, pend: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("imm-sym")) && pend.has(al_str(nth(1n, head(ops)))))) {
    return true;
  } else {
    return xaAirSroaNamesPendP(tail(ops), pend);
  }
}

/** True when some instruction of `insts` names a function of `pend`. */
export function xaAirSroaInstsPendP(insts: unknown, i: bigint, n: bigint, pend: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirSroaNamesPendP(xaAirInstArgs(al_vec_ref(insts, i)), pend))) {
    return true;
  } else {
    return xaAirSroaInstsPendP(insts, al_wrap((i + 1n)), n, pend);
  }
}

/** True when some block still refers to a function of `pend` (an unpacked lambda the inliner did not splice). */
export function xaAirSroaRefsPendP(blocks: unknown, b: bigint, nb: bigint, pend: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    return al_or(
      xaAirSroaInstsPendP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), pend),
      () => al_or(
        xaAirSroaNamesPendP(xaAirTermArgs(xaAirBlkTerm(blk)), pend),
        () => xaAirSroaRefsPendP(blocks, al_wrap((b + 1n)), nb, pend)
      )
    );
  }
}

/** Instructions of one block without the unused `h.clo.new` of the devirtualized closures `names`. */
export function xaAirSroaDeadCloInsts(insts: unknown, i: bigint, n: bigint, names: unknown, uses: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = xaAirSroaDst1(ins);
    const dead = (
      al_bool((!(d0 === null))) &&
      (
        al_bool(names.has(d0)) &&
        (al_equal(al_str(xaAirInstOp(ins)), "h.clo.new") && al_bool((!uses.has(d0))))
      )
    );
    return xaAirSroaDeadCloInsts(insts, al_wrap((i + 1n)), n, names, uses, (al_truthy(dead) ? acc : cons(ins, acc)));
  }
}

/** Blocks without the unused allocations of the devirtualized closures. */
export function xaAirSroaDeadCloBlks(blocks: unknown, b: bigint, nb: bigint, names: unknown, uses: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    return xaAirSroaDeadCloBlks(blocks, al_wrap((b + 1n)), nb, names, uses, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        xaAirSroaDeadCloInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), names, uses, null),
        xaAirBlkTerm(blk),
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/**
 * Devirtualizes the higher-order site `site` of closure `rn` (unpacked lambda `ename`): the callee is specialized for
 * the closure and inlined. Returns the new function, or nil when specialization or inlining fails.
 */
export function xaAirSroaCloHof(fn: unknown, an: unknown, rn: unknown, site: unknown, ename: unknown, fm: unknown, dk: unknown, pend: unknown): unknown {
  const info = ((nth(0n, an)).get(rn) ?? null);
  const hname = nth(1n, tail(site));
  const pos = nth(2n, tail(site));
  const sname = xaAirSroaCloName(hname, fm, pend, 0n);
  const hc = xaAirSroaHofSpec((fm.get(hname) ?? null), al_wrap((pos - 1n)), ename, nth(1n, info), xaListLen(nth(2n, info)), sname, fm);
  if (((hc === null) || (!(al_truthy(xaAirOptHInlineCalleeOkP(hc, xaAirSroaCloKinds(dk))))))) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const ins = xaAirSroaInstAt(blocks, head(site));
    const call = xaAirSroaCloCall(ins, sname, nth(2n, info), xaAirSroaDropNth(tail(xaAirInstArgs(ins)), al_wrap((pos - 1n)), null));
    const bs = xaAirSroaCloRw(blocks, 0n, al_len(blocks), mapPut(new Map(), head(site), call), new Map(), new Map(), null);
    const fn2 = xaAirOptHInlineFn(xaAirOptRebuildFn(fn, bs), mapPut(new Map(), sname, hc), new Map());
    const b2 = xaAirFnBlocks(fn2);
    if (al_truthy(xaAirSroaRefsPendP(b2, 0n, al_len(b2), mapPut(new Map(), sname, true)))) {
      return null;
    } else {
      return fn2;
    }
  }
}

/**
 * One devirtualization step for closure `rn`: its unpacked lambda `ef` replaces either one higher-order site
 * (specialized and inlined) or every direct site. Returns the new function, or nil when the step is not possible.
 */
export function xaAirSroaCloStep(fn: unknown, an: unknown, rn: unknown, ef: unknown, fm: unknown, dk: unknown, pend: unknown): unknown {
  const sites = ((nth(4n, an)).get(rn) ?? null);
  const hs = xaAirSroaCloHofSite(sites);
  const ename = xaAirFnName(ef);
  const eb = xaAirFnBlocks(ef);
  if ((!(al_truthy(xaAirOptHInlineCalleeOkP(ef, xaAirSroaCloKinds(dk)))))) {
    return null;
  } else if ((al_truthy(xaAirSroaHasTailP(sites)) && (!(al_truthy(xaAirSroaNoTailP(eb, 0n, al_len(eb))))))) {
    return null;
  } else if ((!(hs === null))) {
    return xaAirSroaCloHof(fn, an, rn, hs, ename, fm, dk, pend);
  } else {
    return xaAirOptRebuildFn(
      fn,
      xaAirSroaCloApply(xaAirFnBlocks(fn), an, rn, ename, nth(2n, ((nth(0n, an)).get(rn) ?? null)), null, new Map())
    );
  }
}

/**
 * Devirtualizes the local closures of `fn` one step at a time (bounded by `fuel`; closures in `skip` failed). Returns
 * `(fn pend names)`: the unpacked lambdas still to inline and the devirtualized closure names.
 */
export function xaAirSroaCloIter(fn: unknown, fm: unknown, dk: unknown, pend: unknown, names: unknown, skip: unknown, fuel: bigint): unknown {
  const blocks = xaAirFnBlocks(fn);
  const roots = xaAirSroaDelAll(mapKeys(skip), xaAirSroaCloRoots(blocks, 0n, al_len(blocks), fm, new Map()));
  const an = ((al_len(roots) === 0n) ? null : xaAirSroaCloAnalyze(fn, roots, fm));
  const rn = ((an === null) ? null : xaAirSroaCloPick(mapKeys(roots), an));
  if (((rn === null) || (fuel <= 0n))) {
    return [fn, pend, names];
  } else {
    const info = (roots.get(rn) ?? null);
    const ename = xaAirSroaCloName(nth(0n, info), fm, pend, 0n);
    const ef = xaAirSroaEnvFn((fm.get(nth(0n, info)) ?? null), xaListLen(nth(2n, info)), ename);
    const fn2 = ((ef === null) ? null : xaAirSroaCloStep(fn, an, rn, ef, fm, dk, pend));
    if ((fn2 === null)) {
      return xaAirSroaCloIter(fn, fm, dk, pend, names, mapPut(skip, rn, true), al_wrap((fuel - 1n)));
    } else {
      return xaAirSroaCloIter(fn2, fm, dk, mapPut(pend, ename, ef), mapPut(names, rn, true), skip, al_wrap((fuel - 1n)));
    }
  }
}

/**
 * Devirtualizes the escape-free local closures of one `-O2` (`loop-opt`) function: every unpacked lambda is inlined and
 * the dead closure allocations dropped, or `fn` is returned unchanged when any unpacked call would remain.
 */
export function xaAirSroaCloFn(fn: unknown, fm: unknown, dk: unknown): unknown {
  if ((!(al_truthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt"))))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const roots = xaAirSroaCloRoots(blocks, 0n, al_len(blocks), fm, new Map());
    if ((al_len(roots) === 0n)) {
      return fn;
    } else {
      const r = xaAirSroaCloIter(fn, fm, dk, new Map(), new Map(), new Map(), 8n);
      if ((al_len(nth(1n, r)) === 0n)) {
        return fn;
      } else {
        const fn2 = xaAirOptHInlineFn(nth(0n, r), nth(1n, r), new Map());
        const b2 = xaAirFnBlocks(fn2);
        const nb = al_len(b2);
        if (al_truthy(xaAirSroaRefsPendP(b2, 0n, nb, nth(1n, r)))) {
          return fn;
        } else {
          return xaAirOptRebuildFn(
            fn2,
            xaAirSroaDeadCloBlks(b2, 0n, nb, nth(2n, r), xaAirOptCountUsesBlks(b2, 0n, nb, new Map()), null)
          );
        }
      }
    }
  }
}

/** Applies `xa-air-sroa-clo-fn` across `fs`, preserving the list identity `orig` when nothing changes. */
export function xaAirSroaCloFnsLoop(fs: unknown, orig: unknown, fm: unknown, dk: unknown, acc: unknown, chg: unknown): unknown {
  if ((fs === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return orig;
    }
  } else {
    const nf = xaAirSroaCloFn(head(fs), fm, dk);
    return xaAirSroaCloFnsLoop(tail(fs), orig, fm, dk, cons(nf, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nf, head(fs)))))));
  }
}

/**
 * Module entry of closure devirtualization, run before the AIR-H inliner: escape-free local closures of `-O2` functions
 * become direct inlined calls of their lambdas (captures passed as values), and their allocations disappear.
 */
export function xaAirSroaCloFns(fns: unknown, dk: unknown): unknown {
  return xaAirSroaCloFnsLoop(fns, fns, xaAirSroaFnMap(fns, new Map()), ((dk === null) ? new Map() : dk), null, null);
}

/**
 * Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
 * `Rect`) is replaced once its container is gone. Guard tails become extensible once this invocation versions a
 * function that had none, so no other pass can have retargeted their failure edges.
 */
export function xaAirSroaFnLoop(fn: unknown, fuel: bigint, tailsOk: unknown): unknown {
  if ((fuel <= 0n)) {
    return fn;
  } else {
    const r = xaAirSroaRound(fn, tailsOk);
    if (al_eq(r, fn)) {
      return fn;
    } else {
      return xaAirSroaFnLoop(r, al_wrap((fuel - 1n)), (al_truthy(tailsOk) ? tailsOk : ((!al_truthy(xaAirSroaHasVgP(fn))) ? xaAirSroaHasVgP(r) : null)));
    }
  }
}

/** True when some block of `fn` is a loop-version guard block (`sroa_vg*`). */
export function xaAirSroaHasVgP(fn: unknown): unknown {
  const bi = xaAirSroaBlkidx(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), new Map());
  return xaAirSroaVgNameInP(mapKeys(bi));
}

/** True when some name of `ns` starts with `sroa_vg`. */
export function xaAirSroaVgNameInP(ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (((al_len(head(ns)) > 7n) && al_equal(al_sub(head(ns), 0n, 7n), "sroa_vg"))) {
    return true;
  } else {
    return xaAirSroaVgNameInP(tail(ns));
  }
}

/**
 * Public per-function entry without module data kinds: scalar-replaces non-escaping fresh records of `-O2`
 * (`loop-opt`) functions and forwards their `f64` boxes (`xa-air-opt-sroa-fn-dk`), returning other functions unchanged.
 */
export function xaAirOptSroaFn(fn: unknown): unknown {
  return xaAirOptSroaFnDk(fn, null);
}

/**
 * Data-kind table for a multi-block inline candidate. An `-O2` (`loop-opt`) user callee is marked `rt-ok`, admitting
 * the boxing and checked-read slow paths of its inlined struct reads (`xa-air-opt-sroa-inl-rt-p`). It is also marked
 * `trap-ok`, so the AIR-H inliner clones its `trap` exits as the x86-64 M4b inliner does, when those exits are all
 * `cold` (typed-parameter unboxing), the callee returns a record it allocates (a constructor or wrapper whose record
 * SROA can then replace in the caller), or it is tiny (at most 40 instructions: a guarded struct consumer such as a
 * point sum). Larger callees with error exits stay out of line, so hot callers keep their inline budget. Generated
 * struct accessors and updaters (`__xa_sv` first parameter) keep their out-of-line cold error path, and runtime
 * routines (no `loop-opt`) keep the stricter rule.
 */
export function xaAirOptSroaInlKinds(fn: unknown, dataKinds: unknown): unknown {
  const p0 = head(xaAirFnParams(fn));
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((!(al_truthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")))) ||
    (pairp(p0) && al_equal(al_str(xaAirVParamName(p0)), "__xa_sv")))) {
    return dataKinds;
  } else if ((al_truthy(xaAirSroaTrapsColdP(blocks, 0n, nb)) ||
    al_truthy(xaAirSroaReturnsFreshP(blocks, 0n, nb)) ||
    (xaAirSroaNInsts(blocks, 0n, nb, 0n) <= 40n))) {
    return mapPut(mapPut(dataKinds, sym("rt-ok"), true), sym("trap-ok"), true);
  } else {
    return mapPut(dataKinds, sym("rt-ok"), true);
  }
}

/** Total instruction count of a block vector. */
export function xaAirSroaNInsts(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirSroaNInsts(blocks, al_wrap((b + 1n)), nb, al_wrap((acc + al_len(xaAirBlkInsts(al_vec_ref(blocks, b))))));
  }
}

/** True when every block ending in `trap` is marked `cold`. */
export function xaAirSroaTrapsColdP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return true;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    if (((!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "trap") &&
      (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")))))) {
      return null;
    } else {
      return xaAirSroaTrapsColdP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/** True when some block returns a record it allocates itself (`l.tag`, `h.vec.new` or `h.cons` result). */
export function xaAirSroaReturnsFreshP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const v = (
      ((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "ret"))
        ? xaAirSroaVname(head(xaAirTermArgs(term)))
        : null
    );
    const insts = xaAirBlkInsts(blk);
    if (((!(v === null)) && al_truthy(xaAirSroaDefinedFreshP(insts, 0n, al_len(insts), v)))) {
      return true;
    } else {
      return xaAirSroaReturnsFreshP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/** True when `insts` define `v` by a fresh-record instruction. */
export function xaAirSroaDefinedFreshP(insts: unknown, i: unknown, n: unknown, v: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(xaAirSroaDst1(al_vec_ref(insts, i)), v)) {
    const op = al_str(xaAirInstOp(al_vec_ref(insts, i)));
    return (al_equal(op, "l.tag") || (al_equal(op, "h.vec.new") || al_equal(op, "h.cons")));
  } else {
    return xaAirSroaDefinedFreshP(insts, al_wrap((i + 1n)), n, v);
  }
}

/**
 * Runtime routines an AIR-H inline candidate may call: the leaf FFI whitelist, plus, for an `-O2` callee (`rt-ok`),
 * the scalar boxing/unboxing and checked-read slow paths of typed struct constructors and accessors.
 */
export function xaAirOptSroaInlRtP(rtName: unknown, dataKinds: unknown): unknown {
  return al_or(
    xaAirOptHInlineLeafRtP(rtName),
    () => (
      al_bool((!((dataKinds.get(sym("rt-ok")) ?? null) === null))) &&
      (
        al_equal(rtName, "rt_val_to_raw_i64") ||
        (
          al_equal(rtName, "rt_i64_to_val") ||
          (
            al_equal(rtName, "rt_b_vec_ref") ||
            (
              al_equal(rtName, "rt_b_f64") ||
              (
                al_equal(rtName, "rt_b_f64_add") ||
                (
                  al_equal(rtName, "rt_b_f64_sub") ||
                  (
                    al_equal(rtName, "rt_b_f64_mul") ||
                    (
                      al_equal(rtName, "rt_b_f64_div") ||
                      (
                        al_equal(rtName, "rt_b_f64_lt") ||
                        (
                          al_equal(rtName, "rt_b_f64_gt") ||
                          (
                            al_equal(rtName, "rt_b_f64_eq") ||
                            (
                              al_equal(rtName, "rt_b_f64_sqrt") ||
                              (
                                al_equal(rtName, "rt_b_f64_to_int") ||
                                (
                                  al_equal(rtName, "rt_b_f64_to_bits") ||
                                  (
                                    al_equal(rtName, "rt_b_bits_to_f64") ||
                                    (
                                      al_equal(rtName, "rt_b_f64_vec_ref") ||
                                      (
                                        al_equal(rtName, "rt_b_f32_vec_ref") ||
                                        (
                                          al_equal(rtName, "rt_b_i64_vec_ref") ||
                                          (al_equal(rtName, "rt_b_i32_vec_ref") || al_equal(rtName, "rt_b_u8_vec_ref"))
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
 * `(bx ub al fs bps uop ra)`, `fs` also holding each join or loop parameter every edge feeds a proven `f64`
 * (xa-air-opt-edge-fed-params). Returns `fn` itself when nothing changes.
 */
export function xaAirSroaBxApply(fn: unknown, blocks: unknown, nb: unknown, sc: unknown): unknown {
  const us = xaAirSroaBxUses(blocks, 0n, nb, nth(5n, sc), cons(new Map(), new Map()));
  const bad = xaAirSroaBxClose(xaAirSroaBxSeeds(mapKeys(tail(us)), head(us), null), null, head(us), tail(us));
  const fs = xaAirOptEdgeFedParams(blocks, nb, nth(5n, sc), nth(3n, sc));
  const ctx0 = [nth(0n, sc), nth(1n, sc), nth(2n, sc), fs, nth(5n, sc), new Map(), nth(6n, sc)];
  const pu = xaAirSroaBxPlanUb(mapKeys(nth(1n, sc)), ctx0, new Map(), new Map());
  const ctx = [nth(0n, sc), nth(1n, sc), nth(2n, sc), fs, nth(5n, sc), tail(pu), nth(6n, sc)];
  const subst0 = xaAirSroaBxPlanBx(mapKeys(nth(0n, sc)), ctx, bad, head(pu));
  const subst = xaAirSroaBxFlatten(mapKeys(subst0), subst0, new Map());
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
 * Per-function `-O2` entry with the module data kinds `dk` (or nil): SROA rounds, then f64 box forwarding, on
 * `loop-opt` functions; other functions (the runtime, `-O1` code) are returned unchanged.
 */
export function xaAirOptSroaFnDk(fn: unknown, dk: unknown): unknown {
  if (al_truthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt"))) {
    return xaAirSroaBxFn(xaAirSroaFnLoop(fn, 6n, null), dk);
  } else {
    return fn;
  }
}

/**
 * Optimizes an isolated function (after `-O2` SROA and f64 box forwarding with the module data kinds `dk`, the
 * H-to-L data-kind table its caller lowers with).
 */
export function xaAirOptHFnDk(fn: unknown, dk: unknown): unknown {
  return xaAirOptHFnWithLiterals(xaAirOptSroaFnDk(fn, dk), null);
}

/**
 * Self-test fixture functions, part 1: a raw struct read through a join, its cold slow path and its header check (all
 * replaced), the same struct returned (kept), the same struct in a function without `loop-opt` (untouched), and a
 * `vec` kind test on a raw struct (true, as H-to-L lowers it).
 */
export function xaAirSroaStSrcA(): unknown {
  const alloc = ("      (= (s val) (h.const (sym __struct_pt)))\n      (= (p ptr) (l.alloc (i 32) (i 8344)))\n" + "      (l.store (type val) p (i 8) s)\n      (l.store (type i64) p (i 16) a)\n" + "      (l.store (type i64) p (i 24) b)\n      (= (r val) (l.tag p (i 5)))\n");
  const reads = ("    (block j ((q val))\n      (= (k b1) (h.is (kind raw-i64-struct) q))\n      (br k ok slow))\n" + "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n" + "      (= (h i64) (l.load (type i64) q2 (i -5)))\n      (= (sz i64) (l.shr h (i 8)))\n" + "      (= (big b1) (l.uge sz (i 32)))\n      (br big rd slow))\n" + "    (block rd ()\n      (= (x i64) (l.load (type i64) q2 (i 11)))\n" + "      (= (y i64) (l.load (type i64) q2 (i 19)))\n      (= (z i64) (l.add x y))\n" + "      (= (zv val) (l.fix.word z))\n      (ret zv))\n" + "    (block slow ()\n      (= (one val) (h.const (i 1)))\n" + "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e)))\n");
  return ("  (func sroa_raw ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (jump j r))\n" + reads + "  (func sroa_noattr ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (jump j r))\n" + reads + "  (func sroa_ret ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n" + alloc + "      (ret r)))\n" + "  (func sroa_vecp ((a i64) (b i64) (y val) (n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64) (y val) (n val))\n" + alloc + "      (= (kv b1) (h.is (kind vec) r))\n      (br kv yes no))\n" + "    (block yes ()\n      (ret y))\n    (block no ()\n      (ret n)))\n");
}

/**
 * Self-test fixture functions, part 2: a pair forwarded through a block parameter (replaced), two pairs merged at a join
 * (kept), a pair compared by identity (kept), and a tuple read by constant index and length (replaced).
 */
export function xaAirSroaStSrcB(): unknown {
  return ("  (func sroa_pair ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (jump j c))\n" + "    (block j ((d val))\n      (= (x val) (h.cdr d))\n      (ret x)))\n" + "  (func sroa_merge ((a val) (b val) (f b1)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val) (f b1))\n      (br f l r))\n" + "    (block l ()\n      (= (c1 val) (h.cons a b))\n      (jump j c1))\n" + "    (block r ()\n      (= (c2 val) (h.cons b a))\n      (jump j c2))\n" + "    (block j ((d val))\n      (= (x val) (h.car d))\n      (ret x)))\n" + "  (func sroa_eq ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (= (e b1) (h.eq c c))\n" + "      (br e y n))\n    (block y ()\n      (= (x val) (h.car c))\n      (ret x))\n" + "    (block n ()\n      (ret b)))\n" + "  (func sroa_vec ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val))\n      (= (s val) (h.const (sym __struct_gp)))\n" + "      (= (v val) (h.vec.new s a b))\n      (= (n val) (h.vec.len v))\n      (= (k val) (h.const (i 3)))\n" + "      (= (ok b1) (h.fx.eq n k))\n      (br ok rd bad))\n" + "    (block rd ()\n      (= (i2 val) (h.const (i 2)))\n      (= (x val) (h.vec.ref v i2))\n      (ret x))\n" + "    (block bad ()\n      (ret v)))\n");
}

/**
 * Self-test fixture functions, part 3: a pair passed as an `h.case` target argument (kept: the nested block reference
 * is an escape) and a raw struct holding a non-fixnum 64-bit literal compared by `l.eq` (replaced, never folded).
 */
export function xaAirSroaStSrcC(): unknown {
  return ("  (func sroa_case ((a val) (b val) (x val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" + "    (block entry ((a val) (b val) (x val))\n      (= (c val) (h.cons a b))\n" + "      (h.case x (((i 1) (t1 c))) (default (t1 c)))\n      (jump (t1 c)))\n" + "    (block t1 ((p val))\n      (= (y val) (h.car p))\n      (ret y)))\n" + "  (func sroa_big ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((a i64) (b i64))\n      (= (s val) (h.const (sym __struct_pt)))\n" + "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" + "      (l.store (type i64) p (i 16) (i 4611686018427387904))\n      (l.store (type i64) p (i 24) b)\n" + "      (= (r val) (l.tag p (i 5)))\n      (= (x i64) (l.load (type i64) r (i 11)))\n" + "      (= (e b1) (l.eq x (i 4611686018427387904)))\n      (br e y n))\n" + "    (block y ()\n      (= (av val) (l.fix.word a))\n      (ret av))\n" + "    (block n ()\n      (= (bv val) (l.fix.word b))\n      (ret bv))))\n");
}

/** Self-test fixture text allocating a raw `pt` struct `r<sfx>` from `x<sfx>` and `y<sfx>`. */
export function xaAirSroaStPt(sfx: unknown): unknown {
  return ("      (= (s" + sfx + " val) (h.const (sym __struct_pt)))\n      (= (p" + sfx + " ptr) (l.alloc (i 32) (i 8344)))\n" + "      (l.store (type val) p" + sfx + " (i 8) s" + sfx + ")\n      (l.store (type i64) p" + sfx + " (i 16) x" + sfx + ")\n" + "      (l.store (type i64) p" + sfx + " (i 24) y" + sfx + ")\n      (= (r" + sfx + " val) (l.tag p" + sfx + " (i 5)))\n");
}

/**
 * Self-test fixture functions, part 4: loop-carried phi groups. A raw `pt` struct and a pair accumulator (replaced), the
 * pair returned at loop exit (kept), two struct shapes merged around the loop (kept) and an unknown entry struct
 * (loop-versioned: only the original copy behind the failed guard allocates).
 */
export function xaAirSroaStSrcD(): unknown {
  const pt = xaAirSroaStPt("1");
  const pt0 = xaAirSroaStPt("0");
  const hd = ("    (block hd ((q val) (k i64))\n      (= (kq b1) (h.is (kind raw-i64-struct) q))\n      (br kq ok slow))\n" + "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n" + "      (= (x i64) (l.load (type i64) q2 (i 11)))\n      (= (y i64) (l.load (type i64) q2 (i 19)))\n" + "      (= (c b1) (l.lt k n))\n      (br c bd ex))\n" + "    (block slow ()\n      (= (one val) (h.const (i 1)))\n" + "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e))\n" + "    (block ex ()\n      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv))\n" + "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y k))\n");
  const attrs = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  const consHd = ("    (block hd ((p val) (k i64))\n      (= (x val) (h.car p))\n      (= (y val) (h.cdr p))\n" + "      (= (z b1) (l.eq k (i 0)))\n      (br z ex bd))\n" + "    (block bd ()\n      (= (c1 val) (h.cons y x))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump hd c1 k1))\n");
  return ("  (func phi_pt ((a i64) (n i64)) -> (val)\n" + attrs + "    (block entry ((a i64) (n i64))\n" + "      (= (x0 i64) (l.add a (i 0)))\n      (= (y0 i64) (l.add a (i 1)))\n" + pt0 + "      (jump hd r0 (i 0)))\n" + hd + pt + "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r1 k1)))\n" + "  (func phi_mixed ((a i64) (n i64)) -> (val)\n" + attrs + "    (block entry ((a i64) (n i64))\n" + "      (= (x0 i64) (l.add a (i 0)))\n      (= (y0 i64) (l.add a (i 1)))\n" + pt0 + "      (jump hd r0 (i 0)))\n" + hd + "      (= (p2 ptr) (l.alloc (i 24) (i 6296)))\n      (l.store (type val) p2 (i 8) s0)\n" + "      (l.store (type i64) p2 (i 16) y1)\n      (= (r2 val) (l.tag p2 (i 5)))\n" + "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r2 k1)))\n" + "  (func phi_ver ((q0 val) (n i64)) -> (val)\n" + attrs + "    (block entry ((q0 val) (n i64))\n      (jump hd q0 (i 0)))\n" + hd + pt + "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r1 k1)))\n" + "  (func phi_cons ((a val) (b val) (n i64)) -> (val)\n" + attrs + "    (block entry ((a val) (b val) (n i64))\n" + "      (= (c val) (h.cons a b))\n      (jump hd c n))\n" + consHd + "    (block ex ()\n      (ret x)))\n" + "  (func phi_esc ((a val) (b val) (n i64)) -> (val)\n" + attrs + "    (block entry ((a val) (b val) (n i64))\n" + "      (= (c val) (h.cons a b))\n      (jump hd c n))\n" + consHd + "    (block ex ()\n      (ret p)))\n");
}

/**
 * Self-test fixture functions, part 5: local closures. Called through `rt_b_funcall`, through `call.clo` in a loop, by a
 * tail call and through a known higher-order function (all devirtualized and inlined), returned or stored (kept), and
 * in a function without `loop-opt` (untouched).
 */
export function xaAirSroaStSrcE(): unknown {
  const attrs = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
  return ("  (func clo_lam ((x val)) -> (val)\n    (attrs (effects read trap))\n    (block entry ((x val))\n" + "      (= (s val) (l.clo.self))\n      (= (cp val) (l.load (type val) s (i 36)))\n" + "      (= (y val) (h.fx.add x cp))\n      (ret y)))\n" + "  (func clo_ap ((f val) (x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((f val) (x val))\n      (= (r val) (call.rt (sym rt_b_funcall) f x))\n      (ret r)))\n" + "  (func clo_fc ((a val) (k val)) -> (val)\n" + attrs + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret r)))\n" + "  (func clo_noattr ((a val) (k val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret r)))\n" + "  (func clo_loop ((a val) (k val) (n i64)) -> (val)\n" + attrs + "    (block entry ((a val) (k val) (n i64))\n" + "      (jump hd a (i 0)))\n    (block hd ((acc val) (i i64))\n      (= (z b1) (l.lt i n))\n      (br z bd ex))\n" + "    (block bd ()\n      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.clo c acc) (attr pure t))\n" + "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd r i1))\n    (block ex ()\n      (ret acc)))\n" + "  (func clo_tail ((a val) (k val)) -> (val)\n" + attrs + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (tailcall.clo c a (attr pure t))))\n" + "  (func clo_hof ((a val) (k val)) -> (val)\n" + attrs + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call (sym clo_ap) c a))\n      (ret r)))\n" + "  (func clo_esc ((a val) (k val)) -> (val)\n" + attrs + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret c)))\n" + "  (func clo_st ((a val) (k val)) -> (val)\n" + attrs + "    (block entry ((a val) (k val))\n" + "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.clo c a) (attr pure t))\n      (= (p val) (h.cons r c))\n" + "      (ret p)))\n");
}

/** Number of instructions with opcode `op` over all blocks of a function. */
export function xaAirSroaStCount(blocks: unknown, b: unknown, nb: unknown, op: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirSroaStCount(blocks, al_wrap((b + 1n)), nb, op, xaAirSroaStCountInsts(insts, 0n, al_len(insts), op, acc));
  }
}

/** Instruction walk of `xa-air-sroa-st-count`. */
export function xaAirSroaStCountInsts(insts: unknown, i: unknown, n: unknown, op: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirSroaStCountInsts(insts, al_wrap((i + 1n)), n, op, (al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), op) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Count of opcode `op` in function `fname` of module `m` (-1 when the function is missing). */
export function xaAirSroaStN(m: unknown, fname: unknown, op: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m, fname);
  if ((fn === null)) {
    return -1n;
  } else {
    const bs = xaAirFnBlocks(fn);
    return xaAirSroaStCount(bs, 0n, al_len(bs), op, 0n);
  }
}

/** True when function `fname` of module `m` has a block named `bname`. */
export function xaAirSroaStBlkP(m: unknown, fname: unknown, bname: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m, fname);
  return (
    al_bool((!(fn === null))) &&
    al_bool((xaAirSroaBlkidx(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), new Map())).has(bname))
  );
}

/** Applies `xa-air-opt-sroa-fn` to every function of a module. */
export function xaAirSroaStMap(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirSroaStMap(tail(fns), cons(xaAirOptSroaFn(head(fns)), acc));
  }
}

/**
 * Runs the SROA self-test: replaced fixtures lose their allocations and dead slow paths, escaping ones keep them, a
 * function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier; the box-forwarding checks
 * (`xa-air-sroa-bx-selftest`) run first. Returns nil on success or the failing check names.
 */
export function xaAirSroaSelftest(): unknown {
  const pr = xaAirParseStr(("(air-module st_sroa\n" + (xaAirSroaStSrcA() + (xaAirSroaStSrcB() + (xaAirSroaStSrcD() + (xaAirSroaStSrcE() + xaAirSroaStSrcC()))))));
  if (al_truthy(xaAirErrP(pr))) {
    return [("sroa-parse: " + al_str(tail(pr)))];
  } else {
    const m0 = tail(pr);
    const fns = xaAirSroaStMap(xaAirSroaCloFns(xaAirModFuncs(m0), new Map()), null);
    const m = xaAirMkMod(xaAirModName(m0), xaAirModData(m0), fns, xaAirModAttrs(m0));
    const v0 = xaAirVerifyMod(m0);
    const v1 = xaAirVerifyMod(m);
    return xaAirOptLicmStFails(
      [
        xaAirOptLicmStCheck(al_bool((!(head(v0) === null))), "sroa-fixture-verify"),
        xaAirOptLicmStCheck(al_bool((!(head(v1) === null))), "sroa-out-verify"),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "sroa_raw", "l.alloc") === 0n)), "sroa-raw-alloc-gone"),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "sroa_raw", "l.store") === 0n)),
          "sroa-raw-stores-gone"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "sroa_raw", "call.rt") === 0n)),
          "sroa-raw-slow-path-gone"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "sroa_raw", "l.load") === 0n)), "sroa-raw-loads-gone"),
        xaAirOptLicmStCheck(
          al_eq(xaAirOptLicmStFindFn(m, "sroa_noattr"), xaAirOptLicmStFindFn(m0, "sroa_noattr")),
          "sroa-no-attr-untouched"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "sroa_ret", "l.alloc") === 1n)), "sroa-returned-kept"),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "sroa_vecp", "l.alloc") === 0n)
              ? (
                al_truthy(xaAirSroaStBlkP(m, "sroa_vecp", "yes"))
                  ? al_bool((!(al_truthy(xaAirSroaStBlkP(m, "sroa_vecp", "no")))))
                  : null
              )
              : null
          ),
          "sroa-raw-struct-is-vec"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "sroa_pair", "h.cons") === 0n)),
          "sroa-pair-param-replaced"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "sroa_merge", "h.cons") === 2n)),
          "sroa-merged-pairs-kept"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "sroa_eq", "h.cons") === 1n)), "sroa-identity-kept"),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "sroa_vec", "h.vec.new") === 0n)),
          "sroa-tuple-replaced"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirSroaStN(m, "sroa_case", "h.cons") === 1n)), "sroa-hcase-arg-kept"),
        xaAirOptLicmStCheck(
          (
            (xaAirSroaStN(m, "sroa_big", "l.alloc") === 0n)
              ? (
                (xaAirSroaStN(m, "sroa_big", "l.eq") === 1n)
                  ? (al_truthy(xaAirSroaStBlkP(m, "sroa_big", "y")) ? xaAirSroaStBlkP(m, "sroa_big", "n") : null)
                  : null
              )
              : null
          ),
          "sroa-big-imm-not-folded"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "phi_pt", "l.alloc") === 0n)) &&
            al_bool((xaAirSroaStN(m, "phi_pt", "call.rt") === 0n))
          ),
          "sroa-phi-pt-loop-replaced"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "phi_cons", "h.cons") === 0n)),
          "sroa-phi-cons-loop-replaced"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "phi_esc", "h.cons") === 2n)),
          "sroa-phi-escaping-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "phi_mixed", "l.alloc") === 2n)),
          "sroa-phi-mixed-shape-kept"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "phi_ver", "l.alloc") === 1n)) &&
            al_bool((xaAirSroaStN(m, "phi_ver", "h.is") === 2n))
          ),
          "sroa-phi-entry-versioned"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "clo_fc", "h.clo.new") === 0n)) &&
            (
              al_bool((xaAirSroaStN(m, "clo_fc", "call.rt") === 0n)) &&
              al_bool((xaAirSroaStN(m, "clo_fc", "h.fx.add") === 1n))
            )
          ),
          "sroa-clo-funcall-devirt"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "clo_loop", "h.clo.new") === 0n)) &&
            al_bool((xaAirSroaStN(m, "clo_loop", "call.clo") === 0n))
          ),
          "sroa-clo-loop-devirt"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "clo_tail", "h.clo.new") === 0n)) &&
            al_bool((xaAirSroaStN(m, "clo_tail", "h.fx.add") === 1n))
          ),
          "sroa-clo-tail-devirt"
        ),
        xaAirOptLicmStCheck(
          (
            al_bool((xaAirSroaStN(m, "clo_hof", "h.clo.new") === 0n)) &&
            al_bool((xaAirSroaStN(m, "clo_hof", "call") === 0n))
          ),
          "sroa-clo-hof-devirt"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "clo_noattr", "h.clo.new") === 1n)),
          "sroa-clo-no-attr-untouched"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "clo_esc", "h.clo.new") === 1n)),
          "sroa-clo-returned-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirSroaStN(m, "clo_st", "h.clo.new") === 1n)),
          "sroa-clo-stored-kept"
        )
      ],
      reverse(xaAirSroaBxSelftest())
    );
  }
}

