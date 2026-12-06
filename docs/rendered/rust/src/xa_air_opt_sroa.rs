// [Alien pure view (rust) | 101 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Integer key of instruction `i` of block `b` in the per-function action maps.
pub fn xa_air_sroa_key(b: Val, i: Val) -> Val {
    al_wrap((al_wrap((b * 1048576)) + i))
}

/// Variable name of a `(var name)` operand, or nil for any other operand.
pub fn xa_air_sroa_vname(op: Val) -> Val {
    if (pairp(op) && al_eq(head(op), sym("var"))) {
        nth(1, op)
    } else {
        None
    }
}

/// Fixnum payload of an `(imm-i k)` operand, or nil (also for a 64-bit literal outside the fixnum range, so constant
/// folding never feeds a BigInt to the `fx*` ops).
pub fn xa_air_sroa_imm_int(op: Val) -> Val {
    if (pairp(op) &&
        al_eq(head(op), sym("imm-i")) &&
        numberp(nth(1, op)) &&
        (!(f64p(nth(1, op)))) &&
        al_truthy(&(xa_air_l_fixnum_fits(nth(1, op))))) {
        nth(1, op)
    } else {
        None
    }
}

/// Type string of an `(imm-type T)` operand, or nil.
pub fn xa_air_sroa_imm_type(op: Val) -> Val {
    if (pairp(op) && al_eq(head(op), sym("imm-type"))) {
        (nth(1, op)).to_string()
    } else {
        None
    }
}

/// Single destination name of an instruction, or nil when it has none or several.
pub fn xa_air_sroa_dst1(ins: Val) -> Val {
    let dsts = xa_air_inst_dsts(ins);
    if (pairp(dsts) && tail(dsts).is_none()) {
        xa_air_v_dst_name(head(dsts))
    } else {
        None
    }
}

/// True when a field operand of AIR type `ty` can stand in for a read: a variable, or an immediate one instruction
/// rematerializes (`h.const` for `val`, `l.add k 0` for `i64`).
pub fn xa_air_sroa_op_ok_p(op: Val, ty: Val) -> Val {
    let tag = (if pairp(op) { head(op) } else { None });
    if al_eq(tag, sym("var")) {
        true
    } else if (ty == "i64") {
        al_eq(tag, sym("imm-i"))
    } else if (ty == "val") {
        (
            al_eq(tag, sym("imm-i")) ||
            (al_eq(tag, sym("imm-nil")) || (al_eq(tag, sym("imm-t")) || al_eq(tag, sym("imm-sym"))))
        )
    } else {
        None
    }
}

/// Root record of one candidate: (kind tag hdr slots elems ptr def-key del-keys). `slots` maps a tagged byte offset to
/// `(type . operand)`, `elems` holds the pair fields `(car cdr)`, `ptr` names the raw allocation (or nil), `def-key`
/// keys the defining instruction and `del-keys` the allocation and its initializing stores.
pub fn xa_air_sroa_mk_root(kind: Val, tag: Val, hdr: Val, slots: Val, elems: Val, ptr: Val, def_key: Val, del_keys: Val) -> Val {
    vec![kind, tag, hdr, slots, elems, ptr, def_key, del_keys]
}

/// Kind name of a root record.
pub fn xa_air_sroa_r_kind(r: Val) -> Val {
    nth(0, r)
}

/// Pointer tag of a root record.
pub fn xa_air_sroa_r_tag(r: Val) -> Val {
    nth(1, r)
}

/// Header word of a root record (nil for a pair).
pub fn xa_air_sroa_r_hdr(r: Val) -> Val {
    nth(2, r)
}

/// Tagged-offset slot map of a root record.
pub fn xa_air_sroa_r_slots(r: Val) -> Val {
    nth(3, r)
}

/// Pair fields `(car cdr)` of a root record.
pub fn xa_air_sroa_r_elems(r: Val) -> Val {
    nth(4, r)
}

/// Header kind name of a scalar-replaceable raw allocation (raw i64/f64 struct or boxed vector), or nil.
pub fn xa_air_sroa_hdr_kind(hdr: Val) -> Val {
    let k = (hdr & 255);
    if (k == 152) {
        "raw-i64-struct"
    } else if (k == 120) {
        "raw-f64-struct"
    } else if (k == 104) {
        "vec"
    } else {
        None
    }
}

/// Static result of an `h.is` / `h.check` kind test on a root ('yes, 'no, or nil when undecided), evaluated exactly as
/// H-to-L lowers the test (`xa-air-h2l-kind-spec`): a pair has pointer tag 1, every other root pointer tag 5 and the
/// header subtag of its kind (so `vec` also holds for a raw struct), and a fresh record is never nil or a number.
pub fn xa_air_sroa_kind_test(r: Val, k: Val) -> Val {
    let spec = xa_air_h2l_kind_spec(k);
    let tag = xa_air_sroa_r_tag(r);
    let hdr = xa_air_sroa_r_hdr(r);
    let sub = (if hdr.is_none() { None } else { (hdr & 248) });
    if spec.is_none() {
        None
    } else if al_eq(head(spec), sym("word")) {
        sym("no")
    } else if al_eq(head(spec), sym("tag")) {
        if (tail(spec) == tag) {
            sym("yes")
        } else {
            sym("no")
        }
    } else if al_eq(head(spec), sym("subtags")) {
        if ((tag == 5) && (!sub.is_none()) && al_truthy(&(xa_air_sroa_int_in_p(sub, tail(spec))))) {
            sym("yes")
        } else {
            sym("no")
        }
    } else if al_eq(head(spec), sym("number")) {
        sym("no")
    } else if al_eq(head(spec), sym("list")) {
        if (tag == 1) {
            sym("yes")
        } else {
            sym("no")
        }
    } else {
        None
    }
}

/// Static truth of an `h.refine` / `h.check` fact on a root: kind and pointer-tag facts are decided, any other fact is not.
pub fn xa_air_sroa_fact_test(r: Val, f: Val) -> Val {
    if (pairp(f) && (head(f) == "kind")) {
        xa_air_sroa_kind_test(r, nth(1, f))
    } else if (pairp(f) && (head(f) == "tag")) {
        if (nth(1, f) == xa_air_sroa_r_tag(r)) {
            sym("yes")
        } else {
            sym("no")
        }
    } else {
        None
    }
}

/// Adds one to `cnt[name]` for each `(var name)` of `ops` (block-reference arguments included) that `keys` holds.
pub fn xa_air_sroa_count_refs(ops: Val, keys: Val, cnt: Val) -> Val {
    if ops.is_none() {
        cnt
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            let nm = nth(1, op);
            let c = cnt.get(nm);
            xa_air_sroa_count_refs(tail(ops), keys, if keys.contains_key(nm) {
                map_put(cnt, nm, al_wrap(((if c.is_none() { 0 } else { c }) + 1)))
            } else {
                cnt
            })
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_count_refs(xa_append_fast(nth(2, op), tail(ops)), keys, cnt)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_count_refs(cons(nth(2, op), tail(ops)), keys, cnt)
        } else {
            xa_air_sroa_count_refs(tail(ops), keys, cnt)
        }
    }
}

/// Pass A over one block: indexes `l.alloc` results as `name -> (blk idx size hdr)`.
pub fn xa_air_sroa_scan_allocs(insts: Val, i: Val, n: Val, b: Val, allocs: Val) -> Val {
    if (i >= n) {
        allocs
    } else {
        let ins = al_vec_ref(insts, i);
        let args = xa_air_inst_args(ins);
        let d0 = xa_air_sroa_dst1(ins);
        let ok = (
            (!d0.is_none()) &&
            (
                (xa_air_inst_op(ins).to_string() == "l.alloc") &&
                (
                    (xa_list_len(args) == 2) &&
                    (
                        (!(xa_air_sroa_imm_int(nth(0, args))).is_none()) &&
                        (!(xa_air_sroa_imm_int(nth(1, args))).is_none())
                    )
                )
            )
        );
        xa_air_sroa_scan_allocs(insts, al_wrap((i + 1)), n, b, if al_truthy(&(ok)) {
            map_put(allocs, d0, vec![b, i, xa_air_sroa_imm_int(nth(0, args)), xa_air_sroa_imm_int(nth(1, args))])
        } else {
            allocs
        })
    }
}

/// Pass B over one block: for every `l.alloc` pointer, records its `l.store`s `(b i type off val)` and `l.tag`s
/// `(b i dst tag)` and counts every reference. Returns `(stores tags refs)`.
pub fn xa_air_sroa_scan_ptr_uses(insts: Val, i: Val, n: Val, b: Val, allocs: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let p = if pairp(args) {
            xa_air_sroa_vname((if (op == "l.tag") { head(args) } else { nth(1, args) }))
        } else {
            None
        };
        let hit = ((!p.is_none()) && allocs.contains_key(p));
        let refs = xa_air_sroa_count_refs(args, allocs, nth(2, st));
        let stores = if (al_truthy(&(hit)) &&
                (op == "l.store") &&
                (xa_list_len(args) == 4) &&
                (!(xa_air_sroa_imm_type(nth(0, args))).is_none()) &&
                (!(xa_air_sroa_imm_int(nth(2, args))).is_none())) {
            map_put(nth(0, st), p, cons(
                vec![b, i, xa_air_sroa_imm_type(nth(0, args)), xa_air_sroa_imm_int(nth(2, args)), nth(3, args)],
                (nth(0, st)).get(p)
            ))
        } else {
            nth(0, st)
        };
        let tags = if (al_truthy(&(hit)) &&
                (op == "l.tag") &&
                (xa_list_len(args) == 2) &&
                (!xa_air_sroa_dst1(ins).is_none()) &&
                (!(xa_air_sroa_imm_int(nth(1, args))).is_none())) {
            map_put(nth(1, st), p, cons(vec![b, i, xa_air_sroa_dst1(ins), xa_air_sroa_imm_int(nth(1, args))], (nth(1, st)).get(p)))
        } else {
            nth(1, st)
        };
        xa_air_sroa_scan_ptr_uses(insts, al_wrap((i + 1)), n, b, allocs, vec![stores, tags, refs])
    }
}

/// Folds a raw allocation's stores into a tagged-offset slot map plus the keys to delete, or nil when a store is not an
/// 8-byte aligned in-bounds i64/val/f64 field write between the allocation `ai` and the tag `ti` of block `ab`, writes a
/// slot twice, or stores a value no read can rematerialize.
pub fn xa_air_sroa_store_slots(sts: Val, ab: Val, ai: Val, ti: Val, size: Val, tag: Val, slots: Val, dels: Val) -> Val {
    if sts.is_none() {
        cons(slots, dels)
    } else {
        let s = head(sts);
        let ty = nth(2, s);
        let off = nth(3, s);
        let key = al_wrap((off - tag));
        if ((nth(0, s) == ab) &&
            (nth(1, s) > ai) &&
            (nth(1, s) < ti) &&
            ((ty == "i64") || (ty == "val") || (ty == "f64")) &&
            (off >= 8) &&
            (al_wrap((off + 8)) <= size) &&
            (al_mod(off, 8) == 0) &&
            (!slots.contains_key(key)) &&
            al_truthy(&(xa_air_sroa_op_ok_p(nth(4, s), ty)))) {
            xa_air_sroa_store_slots(tail(sts), ab, ai, ti, size, tag, map_put(slots, key, cons(ty, nth(4, s))), cons(xa_air_sroa_key(nth(0, s), nth(1, s)), dels))
        } else {
            None
        }
    }
}

/// Root record `(name . record)` of one tagged raw allocation, or nil when its tag, header, stores or reference count
/// (every reference must be one of its own initializing stores or its single `l.tag`) disqualify it.
pub fn xa_air_sroa_alloc_root(p: Val, ainfo: Val, stores: Val, tags: Val, refs: Val) -> Val {
    let tg = tags.get(p);
    let sts = stores.get(p);
    let nref = refs.get(p);
    let ab = nth(0, ainfo);
    let ai = nth(1, ainfo);
    let size = nth(2, ainfo);
    let hdr = nth(3, ainfo);
    let kind = xa_air_sroa_hdr_kind(hdr);
    if (pairp(tg) &&
        tail(tg).is_none() &&
        (!kind.is_none()) &&
        (nth(3, head(tg)) == 5) &&
        (nth(0, head(tg)) == ab) &&
        (al_wrap(al_div(hdr, 256)) == size) &&
        (!nref.is_none()) &&
        (nref == al_wrap((xa_list_len(sts) + 1)))) {
        let sr = xa_air_sroa_store_slots(sts, ab, ai, nth(1, head(tg)), size, 5, HashMap::new(), None);
        if sr.is_none() {
            None
        } else {
            cons(
                nth(2, head(tg)),
                xa_air_sroa_mk_root(kind, 5, hdr, head(sr), None, p, xa_air_sroa_key(ab, nth(1, head(tg))), cons(xa_air_sroa_key(ab, ai), tail(sr)))
            )
        }
    } else {
        None
    }
}

/// Element slots of an `h.vec.new` root (element k at tagged offset 11+8k), or nil when an element cannot be read back.
pub fn xa_air_sroa_vec_slots(args: Val, k: Val, slots: Val) -> Val {
    if args.is_none() {
        slots
    } else if (!(al_truthy(&(xa_air_sroa_op_ok_p(head(args), "val"))))) {
        None
    } else {
        xa_air_sroa_vec_slots(tail(args), al_wrap((k + 1)), map_put(slots, al_wrap((11 + al_wrap((k * 8)))), cons("val", head(args))))
    }
}

/// Root record of a fresh composite value instruction (`h.vec.new` boxed vector or `h.cons` pair), or nil.
pub fn xa_air_sroa_value_root(op: Val, args: Val, key: Val) -> Val {
    if ((op == "h.cons") &&
        (xa_list_len(args) == 2) &&
        al_truthy(&(xa_air_sroa_op_ok_p(nth(0, args), "val"))) &&
        al_truthy(&(xa_air_sroa_op_ok_p(nth(1, args), "val")))) {
        xa_air_sroa_mk_root("pair", 1, None, HashMap::new(), args, None, key, None)
    } else if ((op == "h.vec.new") && pairp(args)) {
        let n = xa_list_len(args);
        let slots = xa_air_sroa_vec_slots(args, 0, map_put(HashMap::new(), 3, cons("i64", vec![sym("imm-i"), n])));
        if slots.is_none() {
            None
        } else {
            xa_air_sroa_mk_root("vec", 5, al_wrap((al_wrap((al_wrap((16 + al_wrap((n * 8)))) * 256)) + 104)), slots, None, None, key, None)
        }
    } else {
        None
    }
}

/// Pass C over one block: collects composite value roots, the `h.refine` / `h.check` forwarding pairs `(dst . src)` and
/// `h.const` integer and symbol constants. Returns `(roots names fwds)`.
pub fn xa_air_sroa_scan_values(insts: Val, i: Val, n: Val, b: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let d0 = xa_air_sroa_dst1(ins);
        let r = (if d0.is_none() { None } else { xa_air_sroa_value_root(op, args, xa_air_sroa_key(b, i)) });
        let src = (if d0.is_none() { None } else { (if (op == "h.refine") { xa_air_sroa_vname(head(args)) } else { (if (op == "h.check") { xa_air_sroa_vname(nth(1, args)) } else { None }) }) });
        xa_air_sroa_scan_values(insts, al_wrap((i + 1)), n, b, vec![
            (if r.is_none() { nth(0, acc) } else { map_put(nth(0, acc), d0, r) }),
            (if r.is_none() { nth(1, acc) } else { cons(d0, nth(1, acc)) }),
            (if src.is_none() { nth(2, acc) } else { cons(cons(d0, src), nth(2, acc)) })
        ])
    }
}

/// Adds the raw allocation roots of `ps` (allocation pointer names) to `(roots names fwds)`.
pub fn xa_air_sroa_add_alloc_roots(ps: Val, allocs: Val, st: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let pr = xa_air_sroa_alloc_root(head(ps), allocs.get(head(ps)), nth(0, st), nth(1, st), nth(2, st));
        xa_air_sroa_add_alloc_roots(tail(ps), allocs, st, if pr.is_none() {
            acc
        } else {
            vec![map_put(nth(0, acc), head(pr), tail(pr)), cons(head(pr), nth(1, acc)), nth(2, acc)]
        })
    }
}

/// Discovery pass C over all blocks: composite value roots and forwarding pairs. Returns `(roots names fwds)`.
pub fn xa_air_sroa_values_loop(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_values_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_scan_values(insts, 0, insts.len(), b, acc))
    }
}

/// Discovery pass B over all blocks (terminators included in the reference counts). Returns `(stores tags refs)`.
pub fn xa_air_sroa_ptr_loop(blocks: Val, b: Val, nb: Val, allocs: Val, st: Val) -> Val {
    if (b >= nb) {
        st
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let st1 = xa_air_sroa_scan_ptr_uses(insts, 0, insts.len(), b, allocs, st);
        let refs = xa_air_sroa_count_refs(xa_air_term_args(xa_air_blk_term(blk)), allocs, nth(2, st1));
        xa_air_sroa_ptr_loop(blocks, al_wrap((b + 1)), nb, allocs, vec![nth(0, st1), nth(1, st1), refs])
    }
}

/// Collects the `l.alloc` pointers of all blocks as `name -> (blk idx size hdr)`.
pub fn xa_air_sroa_allocs_loop(blocks: Val, b: Val, nb: Val, allocs: Val) -> Val {
    if (b >= nb) {
        allocs
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_allocs_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_scan_allocs(insts, 0, insts.len(), b, allocs))
    }
}

/// Runs candidate discovery over a function's blocks. Returns `(roots names fwds)`.
pub fn xa_air_sroa_discover(blocks: Val, nb: Val) -> Val {
    let acc = xa_air_sroa_values_loop(blocks, 0, nb, vec![HashMap::new(), None, None]);
    let allocs = xa_air_sroa_allocs_loop(blocks, 0, nb, HashMap::new());
    if (allocs.len() == 0) {
        acc
    } else {
        let st = xa_air_sroa_ptr_loop(blocks, 0, nb, allocs, vec![HashMap::new(), HashMap::new(), HashMap::new()]);
        xa_air_sroa_add_alloc_roots(map_keys(nth(1, st)), allocs, st, acc)
    }
}

/// Records every block-reference target of `ops` (and its argument list) into `inc` (name -> list of arg lists).
pub fn xa_air_sroa_edges(ops: Val, inc: Val) -> Val {
    if ops.is_none() {
        inc
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_edges(tail(ops), map_put(inc, nth(1, op), cons(nth(2, op), inc.get(nth(1, op)))))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_edges(cons(nth(2, op), tail(ops)), inc)
        } else {
            xa_air_sroa_edges(tail(ops), inc)
        }
    }
}

/// Marks block-reference targets of instruction operands (handlers) as ineligible for parameter aliasing.
pub fn xa_air_sroa_inst_targets(insts: Val, i: Val, n: Val, badt: Val) -> Val {
    if (i >= n) {
        badt
    } else {
        xa_air_sroa_inst_targets(insts, al_wrap((i + 1)), n, xa_air_sroa_mark_edge_targets(xa_air_inst_args(al_vec_ref(insts, i)), badt))
    }
}

/// Adds every block-reference target name of `ops` to the set `badt`.
pub fn xa_air_sroa_mark_edge_targets(ops: Val, badt: Val) -> Val {
    if ops.is_none() {
        badt
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_mark_edge_targets(tail(ops), map_put(badt, nth(1, op), true))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_mark_edge_targets(cons(nth(2, op), tail(ops)), badt)
        } else {
            xa_air_sroa_mark_edge_targets(tail(ops), badt)
        }
    }
}

/// Builds `(inc . badt)`: the terminator edges into each block and the blocks whose parameters may not alias (entry,
/// handler blocks and instruction-level targets).
pub fn xa_air_sroa_cfg_loop(blocks: Val, b: Val, nb: Val, inc: Val, badt: Val) -> Val {
    if (b >= nb) {
        cons(inc, badt)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let badt1 = if ((b == 0) || al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))) {
            map_put(badt, xa_air_blk_name(blk), true)
        } else {
            badt
        };
        xa_air_sroa_cfg_loop(blocks, al_wrap((b + 1)), nb, xa_air_sroa_edges(xa_air_term_args(xa_air_blk_term(blk)), inc), xa_air_sroa_inst_targets(insts, 0, insts.len(), badt1))
    }
}

/// Forwards aliases through `h.refine` / `h.check` pairs. Returns `(alias . changed)`.
pub fn xa_air_sroa_alias_fwds(fwds: Val, alias: Val, chg: Val) -> Val {
    if fwds.is_none() {
        cons(alias, chg)
    } else {
        let f = head(fwds);
        let r = alias.get(tail(f));
        if (r.is_none() || alias.contains_key(head(f))) {
            xa_air_sroa_alias_fwds(tail(fwds), alias, chg)
        } else {
            xa_air_sroa_alias_fwds(tail(fwds), map_put(alias, head(f), r), true)
        }
    }
}

/// Common root of argument `j` over every incoming argument list, or nil when one is missing or not an alias of it.
pub fn xa_air_sroa_common_root(arglists: Val, j: Val, alias: Val, root: Val) -> Val {
    if arglists.is_none() {
        root
    } else {
        let nm = xa_air_sroa_vname(nth(j, head(arglists)));
        let r = (if nm.is_none() { None } else { alias.get(nm) });
        if (r.is_none() || ((!root.is_none()) && (!(r == root)))) {
            None
        } else {
            xa_air_sroa_common_root(tail(arglists), j, alias, r)
        }
    }
}

/// Aliases each parameter of one block whose incoming arguments all alias one root; records it in `pmap`
/// (name -> (block . index)). Returns `(alias pmap changed)`.
pub fn xa_air_sroa_alias_bparams(ps: Val, j: Val, bname: Val, arglists: Val, nps: Val, alias: Val, pmap: Val, chg: Val) -> Val {
    if ps.is_none() {
        vec![alias, pmap, chg]
    } else {
        let nm = xa_air_v_param_name(head(ps));
        let r = if (alias.contains_key(nm) || arglists.is_none()) {
            None
        } else {
            xa_air_sroa_common_root(arglists, j, alias, None)
        };
        let lens_ok = xa_air_sroa_arg_lens_p(arglists, nps);
        if ((!r.is_none()) && al_truthy(&(lens_ok))) {
            xa_air_sroa_alias_bparams(tail(ps), al_wrap((j + 1)), bname, arglists, nps, map_put(alias, nm, r), map_put(pmap, nm, cons(bname, j)), true)
        } else {
            xa_air_sroa_alias_bparams(tail(ps), al_wrap((j + 1)), bname, arglists, nps, alias, pmap, chg)
        }
    }
}

/// True when every incoming argument list has exactly `n` entries.
pub fn xa_air_sroa_arg_lens_p(arglists: Val, n: Val) -> Val {
    if arglists.is_none() {
        true
    } else if (!(xa_list_len(head(arglists)) == n)) {
        None
    } else {
        xa_air_sroa_arg_lens_p(tail(arglists), n)
    }
}

/// One parameter-aliasing sweep over all eligible blocks. Returns `(alias pmap changed)`.
pub fn xa_air_sroa_alias_blocks(blocks: Val, b: Val, nb: Val, inc: Val, badt: Val, alias: Val, pmap: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![alias, pmap, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let ps = xa_air_blk_params(blk);
        if (ps.is_none() || badt.contains_key(bname)) {
            xa_air_sroa_alias_blocks(blocks, al_wrap((b + 1)), nb, inc, badt, alias, pmap, chg)
        } else {
            let r = xa_air_sroa_alias_bparams(ps, 0, bname, inc.get(bname), xa_list_len(ps), alias, pmap, chg);
            xa_air_sroa_alias_blocks(blocks, al_wrap((b + 1)), nb, inc, badt, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// Alias fixpoint over forwarding instructions and block parameters (bounded by `fuel` sweeps).
/// Returns `(alias . pmap)`, `alias` mapping every alias name (roots included) to its root name.
pub fn xa_air_sroa_alias_fix(blocks: Val, inc: Val, badt: Val, fwds: Val, alias: Val, pmap: Val, fuel: i64) -> Val {
    let fr = xa_air_sroa_alias_fwds(fwds, alias, None);
    let br = xa_air_sroa_alias_blocks(blocks, 0, blocks.len(), inc, badt, head(fr), pmap, None);
    if ((fuel > 0) && (al_truthy(&(tail(fr))) || al_truthy(&(nth(2, br))))) {
        xa_air_sroa_alias_fix(blocks, inc, badt, fwds, nth(0, br), nth(1, br), al_wrap((fuel - 1)))
    } else {
        cons(nth(0, br), nth(1, br))
    }
}

/// Seeds the alias map with each root naming itself.
pub fn xa_air_sroa_seed_alias(names: Val, alias: Val) -> Val {
    if names.is_none() {
        alias
    } else {
        xa_air_sroa_seed_alias(tail(names), map_put(alias, head(names), head(names)))
    }
}

/// Active root record of an operand (an alias of a root in `good`), or nil.
pub fn xa_air_sroa_op_root(op: Val, ctx: Val, good: Val) -> Val {
    let nm = xa_air_sroa_vname(op);
    let rn = (if nm.is_none() { None } else { (nth(1, ctx)).get(nm) });
    if ((!rn.is_none()) && good.contains_key(rn)) {
        (nth(0, ctx)).get(rn)
    } else {
        None
    }
}

/// Known i64 integer of an operand (`imm-i` or a propagated i64 constant), or nil.
pub fn xa_air_sroa_ci_of(op: Val, ci: Val) -> Val {
    let k = xa_air_sroa_imm_int(op);
    if (!k.is_none()) {
        k
    } else {
        let nm = xa_air_sroa_vname(op);
        if nm.is_none() {
            None
        } else {
            ci.get(nm)
        }
    }
}

/// Known val constant of an operand as `(i . k)` or `(s . name)`, or nil.
pub fn xa_air_sroa_cv_of(op: Val, cv: Val) -> Val {
    let tag = (if pairp(op) { head(op) } else { None });
    if al_eq(tag, sym("imm-i")) {
        if xa_air_sroa_imm_int(op).is_none() {
            None
        } else {
            cons(sym("i"), nth(1, op))
        }
    } else if al_eq(tag, sym("imm-sym")) {
        cons(sym("s"), (nth(1, op)).to_string())
    } else if al_eq(tag, sym("var")) {
        cv.get(nth(1, op))
    } else {
        None
    }
}

/// 2^k for 0 <= k < 62.
pub fn xa_air_sroa_pow2(k: i64, acc: i64) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_air_sroa_pow2(al_wrap((k - 1)), al_wrap((acc * 2)))
    }
}

/// Folds an `l.shr` / `l.and` of a non-negative known i64 by a small immediate, or nil.
pub fn xa_air_sroa_fold_i64(op: Val, args: Val, ci: Val) -> Val {
    let a = xa_air_sroa_ci_of(nth(0, args), ci);
    let k = xa_air_sroa_imm_int(nth(1, args));
    if (a.is_none() || k.is_none() || (a < 0) || (k < 0)) {
        None
    } else if ((op == "l.shr") && (k < 62)) {
        al_wrap(al_div(a, xa_air_sroa_pow2(k, 1)))
    } else if (op == "l.and") {
        (a & k)
    } else {
        None
    }
}

/// Folds an integer comparison of two non-negative known i64 operands to 'true / 'false, or nil.
pub fn xa_air_sroa_fold_cmp(op: Val, args: Val, ci: Val) -> Val {
    let a = xa_air_sroa_ci_of(nth(0, args), ci);
    let b = xa_air_sroa_ci_of(nth(1, args), ci);
    if (a.is_none() || b.is_none() || (a < 0) || (b < 0)) {
        None
    } else {
        let r = (if (op == "l.eq") { (a == b) } else { (if (op == "l.ne") { (!(a == b)) } else { (if ((op == "l.uge") || (op == "l.ge")) { (a >= b) } else { (if ((op == "l.ugt") || (op == "l.gt")) { (a > b) } else { (if ((op == "l.ule") || (op == "l.le")) { (a <= b) } else { (if ((op == "l.ult") || (op == "l.lt")) { (a < b) } else { sym("none") }) }) }) }) }) });
        if al_eq(r, sym("none")) {
            None
        } else if al_truthy(&(r)) {
            sym("true")
        } else {
            sym("false")
        }
    }
}

/// Folds a fixnum comparison or identity test of two known val constants to 'true / 'false, or nil.
pub fn xa_air_sroa_fold_vcmp(op: Val, args: Val, cv: Val) -> Val {
    let a = xa_air_sroa_cv_of(nth(0, args), cv);
    let b = xa_air_sroa_cv_of(nth(1, args), cv);
    if (a.is_none() || b.is_none()) {
        None
    } else if (op == "h.eq") {
        if (al_eq(head(a), head(b)) && (tail(a) == tail(b))) {
            sym("true")
        } else {
            sym("false")
        }
    } else if (!(al_eq(head(a), sym("i")) && al_eq(head(b), sym("i")))) {
        None
    } else if (op == "h.fx.eq") {
        if (tail(a) == tail(b)) {
            sym("true")
        } else {
            sym("false")
        }
    } else if (op == "h.fx.lt") {
        if (tail(a) < tail(b)) {
            sym("true")
        } else {
            sym("false")
        }
    } else if (op == "h.fx.le") {
        if (tail(a) <= tail(b)) {
            sym("true")
        } else {
            sym("false")
        }
    } else if (op == "h.fx.gt") {
        if (tail(a) > tail(b)) {
            sym("true")
        } else {
            sym("false")
        }
    } else if (op == "h.fx.ge") {
        if (tail(a) >= tail(b)) {
            sym("true")
        } else {
            sym("false")
        }
    } else {
        None
    }
}

/// Field operand a read of root `r` yields, or nil: `l.load` (type `ty`, tagged offset), `h.car` / `h.cdr`, or
/// `h.vec.ref` with a known non-negative index. A header read is resolved separately.
pub fn xa_air_sroa_field_op(r: Val, op: Val, args: Val, ci: Val, cv: Val) -> Val {
    if (op == "l.load") {
        let ty = xa_air_sroa_imm_type(nth(0, args));
        let off = xa_air_sroa_imm_int(nth(2, args));
        let s = if (ty.is_none() || off.is_none() || (!(xa_list_len(args) == 3))) {
            None
        } else {
            xa_air_sroa_r_slots(r).get(off)
        };
        if (pairp(s) && (head(s) == ty)) {
            tail(s)
        } else {
            None
        }
    } else if ((op == "h.car") && (xa_air_sroa_r_kind(r) == "pair")) {
        nth(0, xa_air_sroa_r_elems(r))
    } else if ((op == "h.cdr") && (xa_air_sroa_r_kind(r) == "pair")) {
        nth(1, xa_air_sroa_r_elems(r))
    } else if ((op == "h.vec.ref") && (xa_air_sroa_r_kind(r) == "vec") && (xa_list_len(args) == 2)) {
        let kc = xa_air_sroa_cv_of(nth(1, args), cv);
        let k = (if (pairp(kc) && al_eq(head(kc), sym("i"))) { tail(kc) } else { None });
        let s = if (k.is_none() || (k < 0)) {
            None
        } else {
            xa_air_sroa_r_slots(r).get(al_wrap((11 + al_wrap((k * 8)))))
        };
        if (pairp(s) && (head(s) == "val")) {
            tail(s)
        } else {
            None
        }
    } else {
        None
    }
}

/// True when an `l.load` of root `r` reads its header word.
pub fn xa_air_sroa_hdr_load_p(r: Val, args: Val) -> Val {
    (
        (!xa_air_sroa_r_hdr(r).is_none()) &&
        (
            (xa_list_len(args) == 3) &&
            (
                (xa_air_sroa_imm_type(nth(0, args)) == "i64") &&
                (xa_air_sroa_imm_int(nth(2, args)) == al_wrap((0 - xa_air_sroa_r_tag(r))))
            )
        )
    )
}

/// Vector length of an active vector root, from its length slot, or nil.
pub fn xa_air_sroa_vec_len(r: Val) -> Val {
    let s = xa_air_sroa_r_slots(r).get(3);
    if ((xa_air_sroa_r_kind(r) == "vec") && pairp(s) && (head(s) == "i64")) {
        xa_air_sroa_imm_int(tail(s))
    } else {
        None
    }
}

/// Records the constant facts one instruction defines given the active roots: header and field reads, kind tests,
/// vector lengths and the comparisons over them. Returns `(ci cv cb)`.
pub fn xa_air_sroa_const_inst(ins: Val, ctx: Val, good: Val, cs: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let d0 = xa_air_sroa_dst1(ins);
    let ci = nth(0, cs);
    let cv = nth(1, cs);
    let cb = nth(2, cs);
    let r0 = (if pairp(args) { xa_air_sroa_op_root(head(args), ctx, good) } else { None });
    let r1 = if (pairp(args) && pairp(tail(args))) {
        xa_air_sroa_op_root(nth(1, args), ctx, good)
    } else {
        None
    };
    if (d0.is_none() || ci.contains_key(d0) || cv.contains_key(d0) || cb.contains_key(d0)) {
        cs
    } else if (op == "h.const") {
        let c = xa_air_sroa_cv_of(head(args), cv);
        if c.is_none() {
            cs
        } else {
            vec![ci, map_put(cv, d0, c), cb]
        }
    } else if ((!r1.is_none()) && (op == "l.load") && al_truthy(&(xa_air_sroa_hdr_load_p(r1, args)))) {
        vec![map_put(ci, d0, xa_air_sroa_r_hdr(r1)), cv, cb]
    } else if ((!r1.is_none()) && (op == "l.load")) {
        let f = xa_air_sroa_field_op(r1, op, args, ci, cv);
        let ty = xa_air_sroa_imm_type(nth(0, args));
        if f.is_none() {
            cs
        } else if (ty == "i64") {
            let k = xa_air_sroa_ci_of(f, ci);
            if k.is_none() {
                cs
            } else {
                vec![map_put(ci, d0, k), cv, cb]
            }
        } else if (ty == "val") {
            let c = xa_air_sroa_cv_of(f, cv);
            if c.is_none() {
                cs
            } else {
                vec![ci, map_put(cv, d0, c), cb]
            }
        } else {
            cs
        }
    } else if ((!r1.is_none()) && (op == "h.is") && al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))) {
        let k = xa_air_sroa_kind_test(r1, (nth(1, head(args))).to_string());
        if k.is_none() {
            cs
        } else {
            vec![ci, cv, map_put(cb, d0, (if al_eq(k, sym("yes")) { sym("true") } else { sym("false") }))]
        }
    } else if ((!r0.is_none()) && (op == "h.null?")) {
        vec![ci, cv, map_put(cb, d0, sym("false"))]
    } else if ((!r0.is_none()) && (op == "h.vec.len")) {
        let n = xa_air_sroa_vec_len(r0);
        if n.is_none() {
            cs
        } else {
            vec![ci, map_put(cv, d0, cons(sym("i"), n)), cb]
        }
    } else if ((!r0.is_none()) && ((op == "h.car") || (op == "h.cdr") || (op == "h.vec.ref"))) {
        let f = xa_air_sroa_field_op(r0, op, args, ci, cv);
        let c = (if f.is_none() { None } else { xa_air_sroa_cv_of(f, cv) });
        if c.is_none() {
            cs
        } else {
            vec![ci, map_put(cv, d0, c), cb]
        }
    } else if ((op == "l.shr") || (op == "l.and")) {
        let k = xa_air_sroa_fold_i64(op, args, ci);
        if k.is_none() {
            cs
        } else {
            vec![map_put(ci, d0, k), cv, cb]
        }
    } else if ((op.len() > 2) &&
        ((&op[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "l.") &&
        (xa_list_len(args) == 2)) {
        let t1 = xa_air_sroa_fold_cmp(op, args, ci);
        if t1.is_none() {
            cs
        } else {
            vec![ci, cv, map_put(cb, d0, t1)]
        }
    } else if ((op.len() > 2) &&
        ((&op[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "h.") &&
        (xa_list_len(args) == 2)) {
        let t1 = xa_air_sroa_fold_vcmp(op, args, cv);
        if t1.is_none() {
            cs
        } else {
            vec![ci, cv, map_put(cb, d0, t1)]
        }
    } else {
        cs
    }
}

/// Constant sweep over one block's instructions.
pub fn xa_air_sroa_const_insts(insts: Val, i: Val, n: Val, ctx: Val, good: Val, cs: Val) -> Val {
    if (i >= n) {
        cs
    } else {
        xa_air_sroa_const_insts(insts, al_wrap((i + 1)), n, ctx, good, xa_air_sroa_const_inst(al_vec_ref(insts, i), ctx, good, cs))
    }
}

/// Constant sweeps over all blocks, repeated (bounded by `fuel`) until no new fact appears. Returns `(ci cv cb)`.
pub fn xa_air_sroa_consts(blocks: Val, b: Val, nb: Val, ctx: Val, good: Val, cs: Val, fuel: i64, n0: i64) -> Val {
    if (b >= nb) {
        let n1 = al_wrap(((nth(0, cs)).len() + al_wrap(((nth(1, cs)).len() + (nth(2, cs)).len()))));
        if ((fuel > 0) && (!(n1 == n0))) {
            xa_air_sroa_consts(blocks, 0, nb, ctx, good, cs, al_wrap((fuel - 1)), n1)
        } else {
            cs
        }
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_consts(blocks, al_wrap((b + 1)), nb, ctx, good, xa_air_sroa_const_insts(insts, 0, insts.len(), ctx, good, cs), fuel, n0)
    }
}

/// Successor block names of one block under the decided branches of `cb` (instruction-level targets included).
pub fn xa_air_sroa_succ_names(blk: Val, cb: Val) -> Val {
    let term = xa_air_opt_cfold_term(xa_air_blk_term(blk), cb);
    let insts = xa_air_blk_insts(blk);
    xa_air_sroa_inst_succs(insts, 0, insts.len(), xa_air_sroa_edge_names(xa_air_term_args(term), None))
}

/// Appends the instruction-level block-reference targets of `insts` to `acc`.
pub fn xa_air_sroa_inst_succs(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_sroa_inst_succs(insts, al_wrap((i + 1)), n, xa_air_sroa_edge_names(xa_air_inst_args(al_vec_ref(insts, i)), acc))
    }
}

/// Prepends the block-reference target names of `ops` to `acc`.
pub fn xa_air_sroa_edge_names(ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_edge_names(tail(ops), cons(nth(1, op), acc))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_edge_names(cons(nth(2, op), tail(ops)), acc)
        } else {
            xa_air_sroa_edge_names(tail(ops), acc)
        }
    }
}

/// Worklist reachability from the entry block over decided edges. Returns the set of reachable block names.
pub fn xa_air_sroa_reach(work: Val, blocks: Val, blkidx: Val, cb: Val, seen: Val) -> Val {
    if work.is_none() {
        seen
    } else {
        let nm = head(work);
        if seen.contains_key(nm) {
            xa_air_sroa_reach(tail(work), blocks, blkidx, cb, seen)
        } else {
            let bi = blkidx.get(nm);
            if bi.is_none() {
                xa_air_sroa_reach(tail(work), blocks, blkidx, cb, seen)
            } else {
                xa_air_sroa_reach(xa_append_fast(xa_air_sroa_succ_names(al_vec_ref(blocks, bi), cb), tail(work)), blocks, blkidx, cb, map_put(seen, nm, true))
            }
        }
    }
}

/// Positions of the operands of `args` that alias an active root, as a list of `(pos . root-name)`. An alias nested in
/// a `blk-ref` or `sw-arm` operand (an `h.case` target argument) gets position -1, which no use action accepts.
pub fn xa_air_sroa_alias_args(args: Val, j: Val, ctx: Val, good: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let op = head(args);
        let tag = (if pairp(op) { head(op) } else { None });
        let nm = xa_air_sroa_vname(op);
        let rn = (if nm.is_none() { None } else { (nth(1, ctx)).get(nm) });
        xa_air_sroa_alias_args(tail(args), al_wrap((j + 1)), ctx, good, (if (al_eq(tag, sym("blk-ref")) || al_eq(tag, sym("sw-arm"))) { xa_air_sroa_alias_nested(vec![op], ctx, good, acc) } else { (if ((!rn.is_none()) && good.contains_key(rn)) { cons(cons(j, rn), acc) } else { acc }) }))
    }
}

/// Worklist walk of nested `blk-ref` / `sw-arm` operands: every active alias found is recorded at position -1.
pub fn xa_air_sroa_alias_nested(ops: Val, ctx: Val, good: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        let nm = xa_air_sroa_vname(op);
        let rn = (if nm.is_none() { None } else { (nth(1, ctx)).get(nm) });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_alias_nested(xa_append_fast(nth(2, op), tail(ops)), ctx, good, acc)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_alias_nested(cons(nth(2, op), tail(ops)), ctx, good, acc)
        } else if ((!rn.is_none()) && good.contains_key(rn)) {
            xa_air_sroa_alias_nested(tail(ops), ctx, good, cons(cons(-1, rn), acc))
        } else {
            xa_air_sroa_alias_nested(tail(ops), ctx, good, acc)
        }
    }
}

/// Marks every root of a `(pos . root)` list bad.
pub fn xa_air_sroa_mark_bad(hits: Val, bad: Val) -> Val {
    if hits.is_none() {
        bad
    } else {
        xa_air_sroa_mark_bad(tail(hits), map_put(bad, tail(head(hits)), true))
    }
}

/// Rewrite action for one use of root `r` at operand `pos` of instruction `ins`, or nil when the use escapes:
/// 'del (a decided forwarding check whose result `alias` maps to the same root `rn`), `(rep inst)` or
/// `(val dst type operand)` for a field read.
pub fn xa_air_sroa_use_action(r: Val, rn: Val, pos: Val, ins: Val, cs: Val, alias: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let src = xa_air_inst_src(ins);
    let ci = nth(0, cs);
    let cv = nth(1, cs);
    if (pos < 0) {
        None
    } else if (!(pairp(dsts) && tail(dsts).is_none())) {
        None
    } else if (((op == "h.refine") || (op == "h.check")) &&
        (!(alias.get(xa_air_v_dst_name(head(dsts))) == rn))) {
        None
    } else if ((op == "h.refine") && (pos == 0) && al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-fact"))) {
        if al_eq(xa_air_sroa_fact_test(r, nth(1, nth(1, args))), sym("yes")) {
            sym("del")
        } else {
            None
        }
    } else if ((op == "h.check") && (pos == 1) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))) {
        if al_eq(xa_air_sroa_kind_test(r, (nth(1, head(args))).to_string()), sym("yes")) {
            sym("del")
        } else {
            None
        }
    } else if ((op == "h.is") && (pos == 1) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind"))) {
        let k = xa_air_sroa_kind_test(r, (nth(1, head(args))).to_string());
        if k.is_none() {
            None
        } else {
            vec![sym("rep"), xa_air_opt_h_b1_fold_inst(dsts, src, None, al_eq(k, sym("yes")))]
        }
    } else if ((op == "h.null?") && (pos == 0)) {
        vec![sym("rep"), xa_air_opt_h_b1_fold_inst(dsts, src, None, None)]
    } else if ((op == "l.load") && (pos == 1) && al_truthy(&(xa_air_sroa_hdr_load_p(r, args)))) {
        vec![
            sym("rep"),
            xa_air_mk_inst(
                dsts,
                "l.add",
                vec![vec![sym("imm-i"), xa_air_sroa_r_hdr(r)], vec![sym("imm-i"), 0]],
                None,
                src,
                None
            )
        ]
    } else if ((op == "h.vec.len") && (pos == 0) && (!xa_air_sroa_vec_len(r).is_none())) {
        let c = vec![sym("imm-i"), xa_air_sroa_vec_len(r)];
        vec![sym("rep"), xa_air_mk_inst(dsts, "h.const", vec![c], vec!["fix"], src, None)]
    } else if (((op == "l.load") && (pos == 1)) ||
        ((pos == 0) && ((op == "h.car") || (op == "h.cdr") || (op == "h.vec.ref")))) {
        let f = xa_air_sroa_field_op(r, op, args, ci, cv);
        let ty = (if (op == "l.load") { xa_air_sroa_imm_type(nth(0, args)) } else { "val" });
        if f.is_none() {
            None
        } else {
            vec![sym("val"), xa_air_v_dst_name(head(dsts)), ty, f]
        }
    } else {
        None
    }
}

/// Classifies the instructions of one reachable block. Returns `(bad acts)`, `acts` mapping a root name to its list of
/// `(key . action)`.
pub fn xa_air_sroa_classify_insts(insts: Val, i: Val, n: Val, b: Val, ctx: Val, good: Val, cs: Val, bad: Val, acts: Val) -> Val {
    if (i >= n) {
        vec![bad, acts]
    } else {
        let ins = al_vec_ref(insts, i);
        let hits = xa_air_sroa_alias_args(xa_air_inst_args(ins), 0, ctx, good, None);
        if hits.is_none() {
            xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, bad, acts)
        } else if pairp(tail(hits)) {
            xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, xa_air_sroa_mark_bad(hits, bad), acts)
        } else {
            let rn = tail(head(hits));
            let a = xa_air_sroa_use_action((nth(0, ctx)).get(rn), rn, head(head(hits)), ins, cs, nth(1, ctx));
            if a.is_none() {
                xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, map_put(bad, rn, true), acts)
            } else {
                xa_air_sroa_classify_insts(insts, al_wrap((i + 1)), n, b, ctx, good, cs, bad, map_put(acts, rn, cons(cons(xa_air_sroa_key(b, i), a), acts.get(rn))))
            }
        }
    }
}

/// Checks the block-reference arguments of a reachable terminator: an active alias may only flow into a parameter that
/// aliases the same root. Returns the updated bad set.
pub fn xa_air_sroa_classify_edge(bname: Val, args: Val, j: Val, ctx: Val, good: Val, bad: Val) -> Val {
    if args.is_none() {
        bad
    } else {
        let nm = xa_air_sroa_vname(head(args));
        let rn = (if nm.is_none() { None } else { (nth(1, ctx)).get(nm) });
        let pn = xa_air_sroa_param_name_at(ctx, bname, j);
        let ok = (
            rn.is_none() ||
            (
                (!good.contains_key(rn)) ||
                ((!pn.is_none()) && ((nth(4, ctx)).contains_key(pn) && ((nth(1, ctx)).get(pn) == rn)))
            )
        );
        xa_air_sroa_classify_edge(bname, tail(args), al_wrap((j + 1)), ctx, good, (if al_truthy(&(ok)) { bad } else { map_put(bad, rn, true) }))
    }
}

/// Name of parameter `j` of block `bname`, or nil.
pub fn xa_air_sroa_param_name_at(ctx: Val, bname: Val, j: Val) -> Val {
    let bi = (nth(3, ctx)).get(bname);
    if bi.is_none() {
        None
    } else {
        let p = nth(j, xa_air_blk_params(al_vec_ref(nth(2, ctx), bi)));
        if p.is_none() {
            None
        } else {
            xa_air_v_param_name(p)
        }
    }
}

/// Checks all operands of a reachable terminator (decided branches folded first): a direct alias operand escapes.
pub fn xa_air_sroa_classify_term(ops: Val, ctx: Val, good: Val, bad: Val) -> Val {
    if ops.is_none() {
        bad
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_classify_term(tail(ops), ctx, good, xa_air_sroa_classify_edge(nth(1, op), nth(2, op), 0, ctx, good, bad))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_classify_term(cons(nth(2, op), tail(ops)), ctx, good, bad)
        } else {
            xa_air_sroa_classify_term(tail(ops), ctx, good, xa_air_sroa_mark_bad(xa_air_sroa_alias_args(vec![op], 0, ctx, good, None), bad))
        }
    }
}

/// Classifies every reachable block. Returns `(bad acts)`.
pub fn xa_air_sroa_classify(blocks: Val, b: Val, nb: Val, ctx: Val, good: Val, cs: Val, reach: Val, bad: Val, acts: Val) -> Val {
    if (b >= nb) {
        vec![bad, acts]
    } else {
        let blk = al_vec_ref(blocks, b);
        if (!reach.contains_key(xa_air_blk_name(blk))) {
            xa_air_sroa_classify(blocks, al_wrap((b + 1)), nb, ctx, good, cs, reach, bad, acts)
        } else {
            let insts = xa_air_blk_insts(blk);
            let r = xa_air_sroa_classify_insts(insts, 0, insts.len(), b, ctx, good, cs, bad, acts);
            let term = xa_air_opt_cfold_term(xa_air_blk_term(blk), nth(2, cs));
            let bad2 = xa_air_sroa_classify_term(xa_air_term_args(term), ctx, good, nth(0, r));
            xa_air_sroa_classify(blocks, al_wrap((b + 1)), nb, ctx, good, cs, reach, bad2, nth(1, r))
        }
    }
}

/// Removes the roots of `names` that `bad` holds from the active set. Returns `(good . removed-any)`.
pub fn xa_air_sroa_drop_bad(names: Val, bad: Val, good: Val, chg: Val) -> Val {
    if names.is_none() {
        cons(good, chg)
    } else if (bad.contains_key(head(names)) && good.contains_key(head(names))) {
        xa_air_sroa_drop_bad(tail(names), bad, map_del(good, head(names)), true)
    } else {
        xa_air_sroa_drop_bad(tail(names), bad, good, chg)
    }
}

/// Shrinks the active root set to a fixed point: constant facts and reachability come from the active roots only, and a
/// root with an escaping use in a reachable block leaves the set. Returns `(good cs reach acts)`.
pub fn xa_air_sroa_solve(ctx: Val, good: Val, fuel: i64) -> Val {
    let blocks = nth(2, ctx);
    let nb = blocks.len();
    let cs = xa_air_sroa_consts(blocks, 0, nb, ctx, good, vec![HashMap::new(), HashMap::new(), HashMap::new()], 6, 0);
    let reach = xa_air_sroa_reach(vec![xa_air_blk_name(blocks[0])], blocks, nth(3, ctx), nth(2, cs), HashMap::new());
    let cr = xa_air_sroa_classify(blocks, 0, nb, ctx, good, cs, reach, HashMap::new(), HashMap::new());
    let dr = xa_air_sroa_drop_bad(nth(5, ctx), nth(0, cr), good, None);
    if (al_truthy(&(tail(dr))) && (fuel > 0) && (head(dr).len() > 0)) {
        xa_air_sroa_solve(ctx, head(dr), al_wrap((fuel - 1)))
    } else {
        vec![(if al_truthy(&(tail(dr))) { HashMap::new() } else { good }), cs, reach, nth(1, cr)]
    }
}

/// Builds the rewrite tables of the surviving roots: `(act subst dead drop)` with `act` (key -> action), `subst`
/// (field read dst -> variable), `dead` (alias names) and `drop` (block name -> dropped parameter indices).
pub fn xa_air_sroa_plan(names: Val, ctx: Val, good: Val, acts: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let rn = head(names);
        if (!good.contains_key(rn)) {
            xa_air_sroa_plan(tail(names), ctx, good, acts, tbl)
        } else {
            let r = (nth(0, ctx)).get(rn);
            let act0 = xa_air_sroa_plan_dels(cons(nth(6, r), nth(7, r)), nth(0, tbl));
            let st = xa_air_sroa_plan_acts(acts.get(rn), act0, nth(1, tbl));
            xa_air_sroa_plan(tail(names), ctx, good, acts, vec![head(st), tail(st), nth(2, tbl), nth(3, tbl)])
        }
    }
}

/// Marks the defining, allocation and store instruction keys of a surviving root for deletion.
pub fn xa_air_sroa_plan_dels(keys: Val, act: Val) -> Val {
    if keys.is_none() {
        act
    } else {
        xa_air_sroa_plan_dels(tail(keys), map_put(act, head(keys), sym("del")))
    }
}

/// Adds one root's use actions to `act`, routing variable field reads into `subst`. Returns `(act . subst)`.
pub fn xa_air_sroa_plan_acts(as_: Val, act: Val, subst: Val) -> Val {
    if as_.is_none() {
        cons(act, subst)
    } else {
        let k = head(head(as_));
        let a = tail(head(as_));
        if (pairp(a) && al_eq(head(a), sym("val")) && al_eq(xa_air_v_op_tag(nth(3, a)), sym("var"))) {
            xa_air_sroa_plan_acts(tail(as_), map_put(act, k, sym("del")), map_put(subst, nth(1, a), nth(3, a)))
        } else {
            xa_air_sroa_plan_acts(tail(as_), map_put(act, k, a), subst)
        }
    }
}

/// Collects the dead alias names and dropped block parameters of the surviving roots by walking the alias names.
pub fn xa_air_sroa_plan_aliases(anames: Val, ctx: Val, good: Val, dead: Val, drop: Val) -> Val {
    if anames.is_none() {
        cons(dead, drop)
    } else {
        let nm = head(anames);
        let rn = (nth(1, ctx)).get(nm);
        let pp = (nth(4, ctx)).get(nm);
        if (!good.contains_key(rn)) {
            xa_air_sroa_plan_aliases(tail(anames), ctx, good, dead, drop)
        } else {
            xa_air_sroa_plan_aliases(tail(anames), ctx, good, map_put(dead, nm, true), (if pp.is_none() { drop } else { map_put(drop, head(pp), cons(tail(pp), drop.get(head(pp)))) }))
        }
    }
}

/// Resolves an operand through the substitution map (bounded chain walk).
pub fn xa_air_sroa_resolve(op: Val, subst: Val, fuel: i64) -> Val {
    let nm = xa_air_sroa_vname(op);
    let rep = (if nm.is_none() { None } else { subst.get(nm) });
    if (rep.is_none() || (fuel <= 0)) {
        op
    } else {
        xa_air_sroa_resolve(rep, subst, al_wrap((fuel - 1)))
    }
}

/// True when integer `j` occurs in list `xs`.
pub fn xa_air_sroa_int_in_p(j: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == j) {
        true
    } else {
        xa_air_sroa_int_in_p(j, tail(xs))
    }
}

/// Substitutes operands, dropping the arguments of removed parameters inside block references.
pub fn xa_air_sroa_subst_ops(ops: Val, subst: Val, drop: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        xa_air_sroa_subst_ops(tail(ops), subst, drop, cons(
            (if al_eq(tag, sym("var")) { xa_air_sroa_resolve(op, subst, 64) } else { (if al_eq(tag, sym("blk-ref")) { xa_air_sroa_subst_blk_ref(op, subst, drop) } else { (if (al_eq(tag, sym("sw-arm")) && al_eq(xa_air_v_op_tag(nth(2, op)), sym("blk-ref"))) { vec![sym("sw-arm"), nth(1, op), xa_air_sroa_subst_blk_ref(nth(2, op), subst, drop)] } else { op }) }) }),
            acc
        ))
    }
}

/// Block reference with the arguments of its target's removed parameters dropped and the rest substituted.
pub fn xa_air_sroa_subst_blk_ref(op: Val, subst: Val, drop: Val) -> Val {
    vec![
        sym("blk-ref"),
        nth(1, op),
        xa_air_sroa_drop_args(nth(2, op), 0, drop.get(nth(1, op)), subst, None)
    ]
}

/// Block-reference argument list without the dropped indices, the rest substituted.
pub fn xa_air_sroa_drop_args(args: Val, j: Val, dj: Val, subst: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_air_sroa_int_in_p(j, dj))) {
        xa_air_sroa_drop_args(tail(args), al_wrap((j + 1)), dj, subst, acc)
    } else {
        xa_air_sroa_drop_args(tail(args), al_wrap((j + 1)), dj, subst, cons(xa_air_sroa_resolve(head(args), subst, 64), acc))
    }
}

/// Facts with `len-of` references renamed through `subst` and dropped when they name a dead alias or a non-variable.
pub fn xa_air_sroa_facts(facts: Val, subst: Val, dead: Val, acc: Val) -> Val {
    if facts.is_none() {
        reverse(acc)
    } else {
        let f = head(facts);
        if (pairp(f) && (head(f) == "len-of") && pairp(tail(f))) {
            let rep = xa_air_sroa_resolve(vec![sym("var"), nth(1, f)], subst, 64);
            xa_air_sroa_facts(tail(facts), subst, dead, if ((!(al_eq(head(rep), sym("var")))) || dead.contains_key(nth(1, rep))) {
                acc
            } else {
                cons(vec!["len-of", nth(1, rep)], acc)
            })
        } else {
            xa_air_sroa_facts(tail(facts), subst, dead, cons(f, acc))
        }
    }
}

/// Materializes a non-variable field operand read into `dst` of type `ty` (`h.const` or `l.add k 0`).
pub fn xa_air_sroa_remat(dst: Val, ty: Val, op: Val, src: Val) -> Val {
    if (ty == "i64") {
        xa_air_mk_inst(vec![vec![dst, "i64"]], "l.add", vec![op, vec![sym("imm-i"), 0]], None, src, None)
    } else {
        xa_air_mk_inst(vec![vec![dst, "val"]], "h.const", vec![op], None, src, None)
    }
}

/// Rewrites one block's instructions under the plan. Returns the new instruction list (reversed in `acc`).
pub fn xa_air_sroa_rw_insts(insts: Val, i: Val, n: Val, b: Val, tbl: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(insts, i);
        let a = (nth(0, tbl)).get(xa_air_sroa_key(b, i));
        let subst = nth(1, tbl);
        if al_eq(a, sym("del")) {
            xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, acc)
        } else if (pairp(a) && al_eq(head(a), sym("rep"))) {
            xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(nth(1, a), acc))
        } else if (pairp(a) && al_eq(head(a), sym("val"))) {
            xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(
                xa_air_sroa_remat(nth(1, a), nth(2, a), xa_air_sroa_resolve(nth(3, a), subst, 64), xa_air_inst_src(ins)),
                acc
            ))
        } else {
            xa_air_sroa_rw_insts(insts, al_wrap((i + 1)), n, b, tbl, cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_sroa_subst_ops(xa_air_inst_args(ins), subst, nth(3, tbl), None),
                    xa_air_sroa_facts(xa_air_inst_facts(ins), subst, nth(2, tbl), None),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                ),
                acc
            ))
        }
    }
}

/// Block parameters without the dropped indices, the `len-of` facts of the rest renamed like instruction facts.
pub fn xa_air_sroa_rw_params(ps: Val, j: Val, dj: Val, tbl: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_air_sroa_int_in_p(j, dj))) {
        xa_air_sroa_rw_params(tail(ps), al_wrap((j + 1)), dj, tbl, acc)
    } else {
        let p = head(ps);
        xa_air_sroa_rw_params(tail(ps), al_wrap((j + 1)), dj, tbl, cons(
            if (pairp(tail(p)) && pairp(tail(tail(p)))) {
                vec![nth(0, p), nth(1, p), xa_air_sroa_facts(nth(2, p), nth(1, tbl), nth(2, tbl), None)]
            } else {
                p
            },
            acc
        ))
    }
}

/// Rewrites every reachable block (decided branches become jumps) and drops the unreachable ones.
pub fn xa_air_sroa_rw_blocks(blocks: Val, b: Val, nb: Val, reach: Val, cb: Val, tbl: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        if (!reach.contains_key(bname)) {
            xa_air_sroa_rw_blocks(blocks, al_wrap((b + 1)), nb, reach, cb, tbl, acc)
        } else {
            let insts = xa_air_blk_insts(blk);
            let term = xa_air_opt_cfold_term(xa_air_blk_term(blk), cb);
            let nterm = xa_air_mk_term(
                xa_air_term_op(term),
                xa_air_sroa_subst_ops(xa_air_term_args(term), nth(1, tbl), nth(3, tbl), None),
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            );
            let nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                bname,
                xa_air_sroa_rw_params(xa_air_blk_params(blk), 0, (nth(3, tbl)).get(bname), tbl, None),
                xa_air_list_to_vec(xa_air_sroa_rw_insts(insts, 0, insts.len(), b, tbl, None)),
                nterm,
                xa_air_blk_attrs(blk)
            );
            xa_air_sroa_rw_blocks(blocks, al_wrap((b + 1)), nb, reach, cb, tbl, cons(nblk, acc))
        }
    }
}

/// Block-name index of a block vector, rebuilt here because an inliner may leave the function's own index stale.
pub fn xa_air_sroa_blkidx(blocks: Val, b: Val, nb: Val, idx: Val) -> Val {
    if (b >= nb) {
        idx
    } else {
        xa_air_sroa_blkidx(blocks, al_wrap((b + 1)), nb, map_put(idx, xa_air_blk_name(al_vec_ref(blocks, b)), b))
    }
}

/// Initial active set: every discovered root.
pub fn xa_air_sroa_all_good(names: Val, good: Val) -> Val {
    if names.is_none() {
        good
    } else {
        xa_air_sroa_all_good(tail(names), map_put(good, head(names), true))
    }
}

/// One SROA round over a function: discovery, aliasing, the escape fixed point and the rewrite. Returns `fn` itself when
/// no root survives.
pub fn xa_air_sroa_round(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let disc = xa_air_sroa_discover(blocks, nb);
    let names = nth(1, disc);
    if names.is_none() {
        fn_
    } else {
        let cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, HashMap::new(), HashMap::new());
        let af = xa_air_sroa_alias_fix(blocks, head(cfg), tail(cfg), nth(2, disc), xa_air_sroa_seed_alias(names, HashMap::new()), HashMap::new(), 8);
        let blkidx = xa_air_sroa_blkidx(blocks, 0, nb, HashMap::new());
        let ctx = vec![nth(0, disc), head(af), blocks, blkidx, tail(af), names];
        let sv = xa_air_sroa_solve(ctx, xa_air_sroa_all_good(names, HashMap::new()), al_wrap((xa_list_len(names) + 1)));
        let good = nth(0, sv);
        if (good.len() == 0) {
            fn_
        } else {
            let t0 = xa_air_sroa_plan(names, ctx, good, nth(3, sv), vec![HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new()]);
            let dd = xa_air_sroa_plan_aliases(map_keys(head(af)), ctx, good, HashMap::new(), HashMap::new());
            let tbl = vec![nth(0, t0), nth(1, t0), head(dd), tail(dd)];
            xa_air_opt_rebuild_fn(
                fn_,
                xa_air_sroa_rw_blocks(blocks, 0, nb, nth(2, sv), nth(2, nth(1, sv)), tbl, None)
            )
        }
    }
}

/// Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
/// `Rect`) is replaced once its container is gone.
pub fn xa_air_sroa_fn_loop(fn_: Val, fuel: i64) -> Val {
    if (fuel <= 0) {
        fn_
    } else {
        let r = xa_air_sroa_round(fn_);
        if al_eq(r, fn_) {
            fn_
        } else {
            xa_air_sroa_fn_loop(r, al_wrap((fuel - 1)))
        }
    }
}

/// Public per-function entry: scalar-replaces non-escaping fresh records of `-O2` (`loop-opt`) functions, returning
/// other functions (the runtime, `-O1` code) unchanged.
pub fn xa_air_opt_sroa_fn(fn_: Val) -> Val {
    if al_truthy(&(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt"))) {
        xa_air_sroa_fn_loop(fn_, 4)
    } else {
        fn_
    }
}

/// Data-kind table for a multi-block inline candidate. An `-O2` (`loop-opt`) user callee is marked `rt-ok`, admitting
/// the boxing and checked-read slow paths of its inlined struct reads (`xa-air-opt-sroa-inl-rt-p`). It is also marked
/// `trap-ok`, so the AIR-H inliner clones its `trap` exits as the x86-64 M4b inliner does, when those exits are all
/// `cold` (typed-parameter unboxing), the callee returns a record it allocates (a constructor or wrapper whose record
/// SROA can then replace in the caller), or it is tiny (at most 40 instructions: a guarded struct consumer such as a
/// point sum). Larger callees with error exits stay out of line, so hot callers keep their inline budget. Generated
/// struct accessors and updaters (`__xa_sv` first parameter) keep their out-of-line cold error path, and runtime
/// routines (no `loop-opt`) keep the stricter rule.
pub fn xa_air_opt_sroa_inl_kinds(fn_: Val, data_kinds: Val) -> Val {
    let p0 = head(xa_air_fn_params(fn_));
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((!(al_truthy(&(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt"))))) ||
        (pairp(p0) && (xa_air_v_param_name(p0).to_string() == "__xa_sv"))) {
        data_kinds
    } else if (al_truthy(&(xa_air_sroa_traps_cold_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_sroa_returns_fresh_p(blocks, 0, nb))) ||
        (xa_air_sroa_n_insts(blocks, 0, nb, 0) <= 40)) {
        map_put(map_put(data_kinds, sym("rt-ok"), true), sym("trap-ok"), true)
    } else {
        map_put(data_kinds, sym("rt-ok"), true)
    }
}

/// Total instruction count of a block vector.
pub fn xa_air_sroa_n_insts(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_sroa_n_insts(blocks, al_wrap((b + 1)), nb, al_wrap((acc + (xa_air_blk_insts(al_vec_ref(blocks, b))).len())))
    }
}

/// True when every block ending in `trap` is marked `cold`.
pub fn xa_air_sroa_traps_cold_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        true
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        if ((!term.is_none()) &&
            (xa_air_term_op(term).to_string() == "trap") &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")))))) {
            None
        } else {
            xa_air_sroa_traps_cold_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// True when some block returns a record it allocates itself (`l.tag`, `h.vec.new` or `h.cons` result).
pub fn xa_air_sroa_returns_fresh_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let v = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "ret")) {
            xa_air_sroa_vname(head(xa_air_term_args(term)))
        } else {
            None
        };
        let insts = xa_air_blk_insts(blk);
        if ((!v.is_none()) && al_truthy(&(xa_air_sroa_defined_fresh_p(insts, 0, insts.len(), v)))) {
            true
        } else {
            xa_air_sroa_returns_fresh_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// True when `insts` define `v` by a fresh-record instruction.
pub fn xa_air_sroa_defined_fresh_p(insts: Val, i: Val, n: Val, v: Val) -> Val {
    if (i >= n) {
        None
    } else if (xa_air_sroa_dst1(al_vec_ref(insts, i)) == v) {
        let op = (xa_air_inst_op(al_vec_ref(insts, i))).to_string();
        ((op == "l.tag") || ((op == "h.vec.new") || (op == "h.cons")))
    } else {
        xa_air_sroa_defined_fresh_p(insts, al_wrap((i + 1)), n, v)
    }
}

/// Runtime routines an AIR-H inline candidate may call: the leaf FFI whitelist, plus, for an `-O2` callee (`rt-ok`),
/// the scalar boxing/unboxing and checked-read slow paths of typed struct constructors and accessors.
pub fn xa_air_opt_sroa_inl_rt_p(rt_name: Val, data_kinds: Val) -> Val {
    al_or(
        xa_air_opt_h_inline_leaf_rt_p(rt_name),
        || (
            (!data_kinds.get(sym("rt-ok")).is_none()) &&
            (
                (rt_name == "rt_val_to_raw_i64") ||
                ((rt_name == "rt_i64_to_val") || (rt_name == "rt_b_vec_ref"))
            )
        )
    )
}

/// Self-test fixture functions, part 1: a raw struct read through a join, its cold slow path and its header check (all
/// replaced), the same struct returned (kept), the same struct in a function without `loop-opt` (untouched), and a
/// `vec` kind test on a raw struct (true, as H-to-L lowers it).
pub fn xa_air_sroa_st_src_a() -> Val {
    let alloc = concat("      (= (s val) (h.const (sym __struct_pt)))\n      (= (p ptr) (l.alloc (i 32) (i 8344)))\n", "      (l.store (type val) p (i 8) s)\n      (l.store (type i64) p (i 16) a)\n", "      (l.store (type i64) p (i 24) b)\n      (= (r val) (l.tag p (i 5)))\n");
    let reads = concat("    (block j ((q val))\n      (= (k b1) (h.is (kind raw-i64-struct) q))\n      (br k ok slow))\n", "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n", "      (= (h i64) (l.load (type i64) q2 (i -5)))\n      (= (sz i64) (l.shr h (i 8)))\n", "      (= (big b1) (l.uge sz (i 32)))\n      (br big rd slow))\n", "    (block rd ()\n      (= (x i64) (l.load (type i64) q2 (i 11)))\n", "      (= (y i64) (l.load (type i64) q2 (i 19)))\n      (= (z i64) (l.add x y))\n", "      (= (zv val) (l.fix.word z))\n      (ret zv))\n", "    (block slow ()\n      (= (one val) (h.const (i 1)))\n", "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e)))\n");
    concat("  (func sroa_raw ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (jump j r))\n", reads, "  (func sroa_noattr ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (jump j r))\n", reads, "  (func sroa_ret ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (ret r)))\n", "  (func sroa_vecp ((a i64) (b i64) (y val) (n val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64) (y val) (n val))\n", alloc, "      (= (kv b1) (h.is (kind vec) r))\n      (br kv yes no))\n", "    (block yes ()\n      (ret y))\n    (block no ()\n      (ret n)))\n")
}

/// Self-test fixture functions, part 2: a pair forwarded through a block parameter (replaced), two pairs merged at a join
/// (kept), a pair compared by identity (kept), and a tuple read by constant index and length (replaced).
pub fn xa_air_sroa_st_src_b() -> Val {
    concat("  (func sroa_pair ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (jump j c))\n", "    (block j ((d val))\n      (= (x val) (h.cdr d))\n      (ret x)))\n", "  (func sroa_merge ((a val) (b val) (f b1)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val) (f b1))\n      (br f l r))\n", "    (block l ()\n      (= (c1 val) (h.cons a b))\n      (jump j c1))\n", "    (block r ()\n      (= (c2 val) (h.cons b a))\n      (jump j c2))\n", "    (block j ((d val))\n      (= (x val) (h.car d))\n      (ret x)))\n", "  (func sroa_eq ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (= (e b1) (h.eq c c))\n", "      (br e y n))\n    (block y ()\n      (= (x val) (h.car c))\n      (ret x))\n", "    (block n ()\n      (ret b)))\n", "  (func sroa_vec ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (s val) (h.const (sym __struct_gp)))\n", "      (= (v val) (h.vec.new s a b))\n      (= (n val) (h.vec.len v))\n      (= (k val) (h.const (i 3)))\n", "      (= (ok b1) (h.fx.eq n k))\n      (br ok rd bad))\n", "    (block rd ()\n      (= (i2 val) (h.const (i 2)))\n      (= (x val) (h.vec.ref v i2))\n      (ret x))\n", "    (block bad ()\n      (ret v)))\n")
}

/// Self-test fixture functions, part 3: a pair passed as an `h.case` target argument (kept: the nested block reference
/// is an escape) and a raw struct holding a non-fixnum 64-bit literal compared by `l.eq` (replaced, never folded).
pub fn xa_air_sroa_st_src_c() -> Val {
    concat("  (func sroa_case ((a val) (b val) (x val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val) (x val))\n      (= (c val) (h.cons a b))\n", "      (h.case x (((i 1) (t1 c))) (default (t1 c)))\n      (jump (t1 c)))\n", "    (block t1 ((p val))\n      (= (y val) (h.car p))\n      (ret y)))\n", "  (func sroa_big ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n      (= (s val) (h.const (sym __struct_pt)))\n", "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n", "      (l.store (type i64) p (i 16) (i 4611686018427387904))\n      (l.store (type i64) p (i 24) b)\n", "      (= (r val) (l.tag p (i 5)))\n      (= (x i64) (l.load (type i64) r (i 11)))\n", "      (= (e b1) (l.eq x (i 4611686018427387904)))\n      (br e y n))\n", "    (block y ()\n      (= (av val) (l.fix.word a))\n      (ret av))\n", "    (block n ()\n      (= (bv val) (l.fix.word b))\n      (ret bv))))\n")
}

/// Number of instructions with opcode `op` over all blocks of a function.
pub fn xa_air_sroa_st_count(blocks: Val, b: Val, nb: Val, op: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_st_count(blocks, al_wrap((b + 1)), nb, op, xa_air_sroa_st_count_insts(insts, 0, insts.len(), op, acc))
    }
}

/// Instruction walk of `xa-air-sroa-st-count`.
pub fn xa_air_sroa_st_count_insts(insts: Val, i: Val, n: Val, op: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_sroa_st_count_insts(insts, al_wrap((i + 1)), n, op, if ((xa_air_inst_op(al_vec_ref(insts, i))).to_string() == op) {
            al_wrap((acc + 1))
        } else {
            acc
        })
    }
}

/// Count of opcode `op` in function `fname` of module `m` (-1 when the function is missing).
pub fn xa_air_sroa_st_n(m: Val, fname: Val, op: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m, fname);
    if fn_.is_none() {
        -1
    } else {
        let bs = xa_air_fn_blocks(fn_);
        xa_air_sroa_st_count(bs, 0, bs.len(), op, 0)
    }
}

/// True when function `fname` of module `m` has a block named `bname`.
pub fn xa_air_sroa_st_blk_p(m: Val, fname: Val, bname: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m, fname);
    (
        (!fn_.is_none()) &&
        (xa_air_sroa_blkidx(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), HashMap::new())).contains_key(bname)
    )
}

/// Applies `xa-air-opt-sroa-fn` to every function of a module.
pub fn xa_air_sroa_st_map(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_sroa_st_map(tail(fns), cons(xa_air_opt_sroa_fn(head(fns)), acc))
    }
}

/// Runs the SROA self-test: replaced fixtures lose their allocations and dead slow paths, escaping ones keep them, a
/// function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier. Returns nil on success or
/// the failing check names.
pub fn xa_air_sroa_selftest() -> Val {
    let pr = xa_air_parse_str(concat("(air-module st_sroa\n", concat(xa_air_sroa_st_src_a(), concat(xa_air_sroa_st_src_b(), xa_air_sroa_st_src_c()))));
    if al_truthy(&(xa_air_err_p(pr))) {
        vec![concat("sroa-parse: ", tail(pr).to_string())]
    } else {
        let m0 = tail(pr);
        let fns = xa_air_sroa_st_map(xa_air_mod_funcs(m0), None);
        let m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), fns, xa_air_mod_attrs(m0));
        let v0 = xa_air_verify_mod(m0);
        let v1 = xa_air_verify_mod(m);
        xa_air_opt_licm_st_fails(
            vec![
                xa_air_opt_licm_st_check((!head(v0).is_none()), "sroa-fixture-verify"),
                xa_air_opt_licm_st_check((!head(v1).is_none()), "sroa-out-verify"),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_raw", "l.alloc") == 0), "sroa-raw-alloc-gone"),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_raw", "l.store") == 0), "sroa-raw-stores-gone"),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "sroa_raw", "call.rt") == 0),
                    "sroa-raw-slow-path-gone"
                ),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_raw", "l.load") == 0), "sroa-raw-loads-gone"),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "sroa_noattr"), xa_air_opt_licm_st_find_fn(m0, "sroa_noattr")),
                    "sroa-no-attr-untouched"
                ),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_ret", "l.alloc") == 1), "sroa-returned-kept"),
                xa_air_opt_licm_st_check(
                    if (xa_air_sroa_st_n(m, "sroa_vecp", "l.alloc") == 0) {
                        if al_truthy(&(xa_air_sroa_st_blk_p(m, "sroa_vecp", "yes"))) {
                            (!(al_truthy(&(xa_air_sroa_st_blk_p(m, "sroa_vecp", "no")))))
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    "sroa-raw-struct-is-vec"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "sroa_pair", "h.cons") == 0),
                    "sroa-pair-param-replaced"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "sroa_merge", "h.cons") == 2),
                    "sroa-merged-pairs-kept"
                ),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_eq", "h.cons") == 1), "sroa-identity-kept"),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_vec", "h.vec.new") == 0), "sroa-tuple-replaced"),
                xa_air_opt_licm_st_check((xa_air_sroa_st_n(m, "sroa_case", "h.cons") == 1), "sroa-hcase-arg-kept"),
                xa_air_opt_licm_st_check(
                    if (xa_air_sroa_st_n(m, "sroa_big", "l.alloc") == 0) {
                        if (xa_air_sroa_st_n(m, "sroa_big", "l.eq") == 1) {
                            if al_truthy(&(xa_air_sroa_st_blk_p(m, "sroa_big", "y"))) {
                                xa_air_sroa_st_blk_p(m, "sroa_big", "n")
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    "sroa-big-imm-not-folded"
                )
            ],
            None
        )
    }
}

