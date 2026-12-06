// [Alien pure view (ts) | 101 fns, 0 structs | 0 effectful]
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
      al_bool((rn === null)) ||
      (
        al_bool((!good.has(rn))) ||
        (
          al_bool((!(pn === null))) &&
          (al_bool((nth(4n, ctx)).has(pn)) && al_equal(((nth(1n, ctx)).get(pn) ?? null), rn))
        )
      )
    );
    return xaAirSroaClassifyEdge(bname, tail(args), al_wrap((j + 1n)), ctx, good, (al_truthy(ok) ? bad : mapPut(bad, rn, true)));
  }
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
  if ((al_truthy(tail(dr)) && (fuel > 0n) && (al_len(head(dr)) > 0n))) {
    return xaAirSroaSolve(ctx, head(dr), al_wrap((fuel - 1n)));
  } else {
    return [(al_truthy(tail(dr)) ? new Map() : good), cs, reach, nth(1n, cr)];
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

/** Substitutes operands, dropping the arguments of removed parameters inside block references. */
export function xaAirSroaSubstOps(ops: unknown, subst: unknown, drop: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    return xaAirSroaSubstOps(tail(ops), subst, drop, cons(
      (al_eq(tag, sym("var")) ? xaAirSroaResolve(op, subst, 64n) : (al_eq(tag, sym("blk-ref")) ? xaAirSroaSubstBlkRef(op, subst, drop) : ((al_eq(tag, sym("sw-arm")) && al_eq(xaAirVOpTag(nth(2n, op)), sym("blk-ref"))) ? [sym("sw-arm"), nth(1n, op), xaAirSroaSubstBlkRef(nth(2n, op), subst, drop)] : op))),
      acc
    ));
  }
}

/** Block reference with the arguments of its target's removed parameters dropped and the rest substituted. */
export function xaAirSroaSubstBlkRef(op: unknown, subst: unknown, drop: unknown): unknown {
  return [
    sym("blk-ref"),
    nth(1n, op),
    xaAirSroaDropArgs(nth(2n, op), 0n, (drop.get(nth(1n, op)) ?? null), subst, null)
  ];
}

/** Block-reference argument list without the dropped indices, the rest substituted. */
export function xaAirSroaDropArgs(args: unknown, j: unknown, dj: unknown, subst: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else if (al_truthy(xaAirSroaIntInP(j, dj))) {
    return xaAirSroaDropArgs(tail(args), al_wrap((j + 1n)), dj, subst, acc);
  } else {
    return xaAirSroaDropArgs(tail(args), al_wrap((j + 1n)), dj, subst, cons(xaAirSroaResolve(head(args), subst, 64n), acc));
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
          xaAirSroaSubstOps(xaAirInstArgs(ins), subst, nth(3n, tbl), null),
          xaAirSroaFacts(xaAirInstFacts(ins), subst, nth(2n, tbl), null),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        ),
        acc
      ));
    }
  }
}

/** Block parameters without the dropped indices, the `len-of` facts of the rest renamed like instruction facts. */
export function xaAirSroaRwParams(ps: unknown, j: unknown, dj: unknown, tbl: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_truthy(xaAirSroaIntInP(j, dj))) {
    return xaAirSroaRwParams(tail(ps), al_wrap((j + 1n)), dj, tbl, acc);
  } else {
    const p = head(ps);
    return xaAirSroaRwParams(tail(ps), al_wrap((j + 1n)), dj, tbl, cons(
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
        xaAirSroaSubstOps(xaAirTermArgs(term), nth(1n, tbl), nth(3n, tbl), null),
        xaAirTermSrc(term),
        xaAirTermAttrs(term)
      );
      const nblk = xaAirMkBlk(
        xaAirBlkId(blk),
        bname,
        xaAirSroaRwParams(xaAirBlkParams(blk), 0n, ((nth(3n, tbl)).get(bname) ?? null), tbl, null),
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
 * One SROA round over a function: discovery, aliasing, the escape fixed point and the rewrite. Returns `fn` itself when
 * no root survives.
 */
export function xaAirSroaRound(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const disc = xaAirSroaDiscover(blocks, nb);
  const names = nth(1n, disc);
  if ((names === null)) {
    return fn;
  } else {
    const cfg = xaAirSroaCfgLoop(blocks, 0n, nb, new Map(), new Map());
    const af = xaAirSroaAliasFix(blocks, head(cfg), tail(cfg), nth(2n, disc), xaAirSroaSeedAlias(names, new Map()), new Map(), 8n);
    const blkidx = xaAirSroaBlkidx(blocks, 0n, nb, new Map());
    const ctx = [nth(0n, disc), head(af), blocks, blkidx, tail(af), names];
    const sv = xaAirSroaSolve(ctx, xaAirSroaAllGood(names, new Map()), al_wrap((xaListLen(names) + 1n)));
    const good = nth(0n, sv);
    if ((al_len(good) === 0n)) {
      return fn;
    } else {
      const t0 = xaAirSroaPlan(names, ctx, good, nth(3n, sv), [new Map(), new Map(), new Map(), new Map()]);
      const dd = xaAirSroaPlanAliases(mapKeys(head(af)), ctx, good, new Map(), new Map());
      const tbl = [nth(0n, t0), nth(1n, t0), head(dd), tail(dd)];
      return xaAirOptRebuildFn(
        fn,
        xaAirSroaRwBlocks(blocks, 0n, nb, nth(2n, sv), nth(2n, nth(1n, sv)), tbl, null)
      );
    }
  }
}

/**
 * Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
 * `Rect`) is replaced once its container is gone.
 */
export function xaAirSroaFnLoop(fn: unknown, fuel: bigint): unknown {
  if ((fuel <= 0n)) {
    return fn;
  } else {
    const r = xaAirSroaRound(fn);
    if (al_eq(r, fn)) {
      return fn;
    } else {
      return xaAirSroaFnLoop(r, al_wrap((fuel - 1n)));
    }
  }
}

/**
 * Public per-function entry: scalar-replaces non-escaping fresh records of `-O2` (`loop-opt`) functions, returning
 * other functions (the runtime, `-O1` code) unchanged.
 */
export function xaAirOptSroaFn(fn: unknown): unknown {
  if (al_truthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt"))) {
    return xaAirSroaFnLoop(fn, 4n);
  } else {
    return fn;
  }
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
        (al_equal(rtName, "rt_i64_to_val") || al_equal(rtName, "rt_b_vec_ref"))
      )
    )
  );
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
 * function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier. Returns nil on success or
 * the failing check names.
 */
export function xaAirSroaSelftest(): unknown {
  const pr = xaAirParseStr(("(air-module st_sroa\n" + (xaAirSroaStSrcA() + (xaAirSroaStSrcB() + xaAirSroaStSrcC()))));
  if (al_truthy(xaAirErrP(pr))) {
    return [("sroa-parse: " + al_str(tail(pr)))];
  } else {
    const m0 = tail(pr);
    const fns = xaAirSroaStMap(xaAirModFuncs(m0), null);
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
        )
      ],
      null
    );
  }
}

