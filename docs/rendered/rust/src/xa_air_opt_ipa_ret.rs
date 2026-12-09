// [Alien pure view (rust) | 147 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Finds the instruction index defining SSA variable `nm` in `insts`, or -1.
pub fn xa_air_ipa_find_def_idx(insts: Val, i: i64, n: i64, nm: Val) -> Val {
    if (i >= n) {
        -1
    } else if (xa_air_sroa_dst1(al_vec_ref(insts, i)) == nm) {
        i
    } else {
        xa_air_ipa_find_def_idx(insts, al_wrap((i + 1)), n, nm)
    }
}

/// Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil.
pub fn xa_air_ipa_const_sym_of(opnd: Val, fn_: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let ve = xa_air_fn_valtbl(fn_).get(xa_air_v_op_arg1(opnd));
        if (ve.is_none() || (!(nth(5, ve) == "h.const"))) {
            None
        } else {
            let ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(fn_), nth(3, ve))), nth(4, ve));
            let args = xa_air_inst_args(ins);
            if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
                xa_air_v_op_arg1(head(args)).to_string()
            } else {
                None
            }
        }
    }
}

/// Scans the instructions between `alloc-idx+1` and `tag-idx-1` for the stores of raw struct `pnm` whose `nf` fields
/// have type `fty`. Returns `(sym-name slots-map del-map store-cnt)` or nil on any other use.
pub fn xa_air_ipa_scan_raw_stores(insts: Val, i: i64, end: i64, pnm: Val, nf: i64, fty: Val, fn_: Val, sym_nm: Val, slots: Val, dels: Val, scnt: i64) -> Val {
    if (i >= end) {
        if ((!sym_nm.is_none()) && (slots.len() == nf) && (scnt == al_wrap((nf + 1)))) {
            vec![sym_nm, slots, dels, scnt]
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let p_used = xa_air_ipa_ops_ref_p(args, map_put(HashMap::new(), pnm, true));
        if (!al_truthy(&(p_used))) {
            xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn_, sym_nm, slots, dels, scnt)
        } else if (!((op == "l.store") &&
            (xa_list_len(args) == 4) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, args)) == pnm) &&
            (!(al_truthy(&(xa_air_ipa_ops_ref_p(vec![nth(3, args)], map_put(HashMap::new(), pnm, true)))))))) {
            None
        } else {
            let sty = xa_air_sroa_imm_type(nth(0, args));
            let off = xa_air_sroa_imm_int(nth(2, args));
            let val_op = nth(3, args);
            if ((sty == "val") && (!off.is_none()) && (off == 8) && sym_nm.is_none()) {
                let sn = xa_air_ipa_const_sym_of(val_op, fn_);
                if sn.is_none() {
                    None
                } else {
                    xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn_, sn, slots, map_put(dels, i, true), al_wrap((scnt + 1)))
                }
            } else if ((sty == fty) && (!off.is_none()) && (off >= 16) && (al_mod(al_wrap((off - 16)), 8) == 0)) {
                let slot = al_wrap(al_div(al_wrap((off - 16)), 8));
                if ((slot < 0) || (slot >= nf) || slots.contains_key(slot)) {
                    None
                } else {
                    xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn_, sym_nm, map_put(slots, slot, val_op), map_put(dels, i, true), al_wrap((scnt + 1)))
                }
            } else {
                None
            }
        }
    }
}

/// Collects ordered slot operands `0..nf-1` from `slots-map`.
pub fn xa_air_ipa_slots_list(slots: Val, k: i64, nf: i64, acc: Val) -> Val {
    if (k >= nf) {
        reverse(acc)
    } else {
        xa_air_ipa_slots_list(slots, al_wrap((k + 1)), nf, cons(slots.get(k), acc))
    }
}

/// Recognizes a fresh raw `i64` (header subtag 152) or `f64` (120) struct of 1..4 fields tagged at `tag-idx` of
/// `insts`, returning the site record `('raw fops fty (size hdr sym) nil dels)` or nil.
pub fn xa_air_ipa_match_raw_ret(insts: Val, tag_idx: i64, tag_ins: Val, fn_: Val, use_cnt: Val) -> Val {
    let targs = xa_air_inst_args(tag_ins);
    if (!((xa_list_len(targs) == 2) &&
        al_eq(xa_air_v_op_tag(head(targs)), sym("var")) &&
        (xa_air_sroa_imm_int(nth(1, targs)) == 5))) {
        None
    } else {
        let pnm = xa_air_v_op_arg1(head(targs));
        let aidx = xa_air_ipa_find_def_idx(insts, 0, tag_idx, pnm);
        if (aidx < 0) {
            None
        } else {
            let ains = al_vec_ref(insts, aidx);
            let aop = xa_air_inst_op(ains).to_string();
            let aargs = xa_air_inst_args(ains);
            let sz = if ((aop == "l.alloc") && (xa_list_len(aargs) == 2)) {
                xa_air_sroa_imm_int(nth(0, aargs))
            } else {
                None
            };
            let hdr = (if (!sz.is_none()) { xa_air_sroa_imm_int(nth(1, aargs)) } else { None });
            let sub = (if hdr.is_none() { -1 } else { (hdr & 255) });
            let fty = (if (sub == 152) { "i64" } else { (if (sub == 120) { "f64" } else { None }) });
            let nf = if ((!sz.is_none()) && (sz >= 24) && (al_mod(al_wrap((sz - 16)), 8) == 0)) {
                al_wrap(al_div(al_wrap((sz - 16)), 8))
            } else {
                -1
            };
            if ((nf < 1) ||
                (nf > 4) ||
                fty.is_none() ||
                (!(xa_air_ipa_get_cnt(use_cnt, pnm) == al_wrap((nf + 2))))) {
                None
            } else {
                let sr = xa_air_ipa_scan_raw_stores(insts, al_wrap((aidx + 1)), tag_idx, pnm, nf, fty, fn_, None, HashMap::new(), map_put(map_put(HashMap::new(), aidx, true), tag_idx, true), 0);
                if sr.is_none() {
                    None
                } else {
                    vec![
                        sym("raw"),
                        xa_air_ipa_slots_list(nth(1, sr), 0, nf, None),
                        fty,
                        vec![sz, hdr, nth(0, sr)],
                        None,
                        nth(2, sr)
                    ]
                }
            }
        }
    }
}

/// True when `ops` are exactly `(var p)` of the parameters `ps`, in order.
pub fn xa_air_ipa_ops_are_params_p(ops: Val, ps: Val) -> Val {
    if (ops.is_none() && ps.is_none()) {
        true
    } else if (ops.is_none() || ps.is_none()) {
        None
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) &&
        (xa_air_v_op_arg1(head(ops)) == xa_air_v_param_name(head(ps)))) {
        xa_air_ipa_ops_are_params_p(tail(ops), tail(ps))
    } else {
        None
    }
}

/// Return-join role of block `b` for `n` return slots: `t` for a root (an instruction-free, non-entry, non-handler block
/// of `n` parameters whose `ret` returns exactly them), the parent block name for an inner join (one that `jump`s
/// exactly its parameters to another block), or nil.
pub fn xa_air_ipa_rj_role(blk: Val, b: i64, n: i64) -> Val {
    let term = xa_air_blk_term(blk);
    let op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
    let ps = xa_air_blk_params(blk);
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if ((b == 0) ||
        (xa_air_blk_insts(blk).len() > 0) ||
        (!(xa_list_len(ps) == n)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))) {
        None
    } else if (op == "ret") {
        if al_truthy(&(xa_air_ipa_ops_are_params_p(targs, ps))) {
            true
        } else {
            None
        }
    } else if ((op == "jump") &&
        pairp(targs) &&
        tail(targs).is_none() &&
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) &&
        al_truthy(&(xa_air_ipa_ops_are_params_p(xa_air_v_op_arg2(head(targs)), ps)))) {
        xa_air_v_op_arg1(head(targs))
    } else {
        None
    }
}

/// Records each block-reference target of the operands `ops` of block `b` in `inc` (name -> list of `(b kind args)`,
/// `kind` 'j for a `jump` and 'o for any other terminator or instruction).
pub fn xa_air_ipa_inc_ops(ops: Val, b: i64, kind: Val, inc: Val) -> Val {
    if ops.is_none() {
        inc
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) {
        let nm = xa_air_v_op_arg1(head(ops));
        xa_air_ipa_inc_ops(tail(ops), b, kind, map_put(inc, nm, cons(vec![b, kind, xa_air_v_op_arg2(head(ops))], inc.get(nm))))
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("sw-arm")) {
        xa_air_ipa_inc_ops(cons(nth(2, head(ops)), tail(ops)), b, kind, inc)
    } else {
        xa_air_ipa_inc_ops(tail(ops), b, kind, inc)
    }
}

/// Incoming edges of every block (`xa-air-ipa-inc-ops`); targets of instruction operands (handlers, `h.case` arms) get
/// `(-1 o nil)` edges, so they never count as return joins or single-edge blocks.
pub fn xa_air_ipa_inc_blks(blocks: Val, b: i64, nb: i64, inc: Val) -> Val {
    if (b >= nb) {
        inc
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let k = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "jump")) {
            sym("j")
        } else {
            sym("o")
        };
        let inc1 = (if term.is_none() { inc } else { xa_air_ipa_inc_ops(xa_air_term_args(term), b, k, inc) });
        xa_air_ipa_inc_blks(blocks, al_wrap((b + 1)), nb, xa_air_ipa_inc_insts(xa_air_blk_insts(blk), 0, inc1))
    }
}

/// Records the block-reference targets of instruction operands as `(-1 o nil)` edges.
pub fn xa_air_ipa_inc_insts(insts: Val, i: i64, inc: Val) -> Val {
    if (i >= insts.len()) {
        inc
    } else {
        xa_air_ipa_inc_insts(insts, al_wrap((i + 1)), xa_air_ipa_inc_ops(xa_air_inst_args(al_vec_ref(insts, i)), -1, sym("o"), inc))
    }
}

/// True when every edge of `es` comes from a `jump` terminator.
pub fn xa_air_ipa_all_jumps_p(es: Val) -> Val {
    if es.is_none() {
        true
    } else if (!(al_eq(nth(1, head(es)), sym("j")))) {
        None
    } else {
        xa_air_ipa_all_jumps_p(tail(es))
    }
}

/// Candidate return joins of `blocks` from `b`: block name -> role for each block with a role whose incoming edges are
/// all `jump`s.
pub fn xa_air_ipa_rj_cands(blocks: Val, b: i64, nb: i64, n: i64, inc: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let role = xa_air_ipa_rj_role(blk, b, n);
        let es = (if role.is_none() { None } else { inc.get(xa_air_blk_name(blk)) });
        xa_air_ipa_rj_cands(blocks, al_wrap((b + 1)), nb, n, inc, if ((!role.is_none()) && pairp(es) && al_truthy(&(xa_air_ipa_all_jumps_p(es)))) {
            map_put(acc, xa_air_blk_name(blk), role)
        } else {
            acc
        })
    }
}

/// True when following the parent roles from join `nm` reaches a root within `fuel` steps.
pub fn xa_air_ipa_rj_rooted_p(nm: Val, cands: Val, fuel: i64) -> Val {
    let role = cands.get(nm);
    if al_eq(role, true) {
        true
    } else if (role.is_none() || (fuel <= 0)) {
        None
    } else {
        xa_air_ipa_rj_rooted_p(role, cands, al_wrap((fuel - 1)))
    }
}

/// The candidate joins of `ks` whose parent chain reaches a root.
pub fn xa_air_ipa_rj_keep(ks: Val, cands: Val, fuel: i64, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_ipa_rj_keep(tail(ks), cands, fuel, if al_truthy(&(xa_air_ipa_rj_rooted_p(head(ks), cands, fuel))) {
            map_put(acc, head(ks), cands.get(head(ks)))
        } else {
            acc
        })
    }
}

/// Return sites of `blocks` from `b`: returns `(sites fwds)` with sites `(b ops)` (the block whose `ret`, or `jump` into
/// a return join of `joins`, supplies the slot operands `ops`) and fwds `(b callee args)` (a plain `tailcall` of a
/// direct callee), or nil when a path ends in any other terminator.
pub fn xa_air_ipa_ret_sites(blocks: Val, b: i64, nb: i64, joins: Val, sites: Val, fwds: Val) -> Val {
    if (b >= nb) {
        vec![sites, fwds]
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        let j_p = joins.contains_key(xa_air_blk_name(blk));
        if ((op == "trap") || (op == "unreachable") || (op == "br") || (op == "switch")) {
            xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, sites, fwds)
        } else if (op == "jump") {
            let tgt = xa_air_v_op_arg1(head(targs));
            xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, if (joins.contains_key(tgt) && (!al_truthy(&(j_p)))) {
                cons(vec![b, xa_air_v_op_arg2(head(targs))], sites)
            } else {
                sites
            }, fwds)
        } else if (op == "ret") {
            xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, (if al_truthy(&(j_p)) { sites } else { cons(vec![b, targs], sites) }), fwds)
        } else if ((op == "tailcall") &&
            xa_air_term_attrs(term).is_none() &&
            pairp(targs) &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym"))) {
            xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, sites, cons(vec![b, xa_air_v_op_arg1(head(targs)).to_string(), tail(targs)], fwds))
        } else {
            None
        }
    }
}

/// Sole incoming argument lists: block name -> arguments, for every non-entry block of `ks` with exactly one incoming
/// terminator edge.
pub fn xa_air_ipa_inc1(ks: Val, inc: Val, entry: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let es = inc.get(head(ks));
        xa_air_ipa_inc1(tail(ks), inc, entry, if (pairp(es) && tail(es).is_none() && (nth(0, head(es)) >= 0) && (!(head(ks) == entry))) {
            map_put(acc, head(ks), nth(2, head(es)))
        } else {
            acc
        })
    }
}

/// Index of parameter `nm` in `ps`, or -1.
pub fn xa_air_ipa_param_idx(ps: Val, nm: Val, j: i64) -> Val {
    if ps.is_none() {
        -1
    } else if (xa_air_v_param_name(head(ps)) == nm) {
        j
    } else {
        xa_air_ipa_param_idx(tail(ps), nm, al_wrap((j + 1)))
    }
}

/// Defining instruction of variable `nm` under value table `vt` (nil for a parameter or an unknown name).
pub fn xa_air_ipa_def_inst(nm: Val, vt: Val, blocks: Val) -> Val {
    let ve = vt.get(nm);
    if (ve.is_none() || (!(numberp(nth(4, ve)))) || (nth(4, ve) < 0) || (nth(3, ve) >= blocks.len())) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, nth(3, ve)));
        if (nth(4, ve) >= insts.len()) {
            None
        } else {
            al_vec_ref(insts, nth(4, ve))
        }
    }
}

/// Operand whose value `op` carries: walks `h.check` / `h.refine` sources and the parameters of single-edge blocks
/// (`inc1`) for at most `fuel` steps.
pub fn xa_air_ipa_resolve(op: Val, vt: Val, blocks: Val, inc1: Val, fuel: i64) -> Val {
    if ((fuel <= 0) || (!(al_eq(xa_air_v_op_tag(op), sym("var"))))) {
        op
    } else {
        let nm = xa_air_v_op_arg1(op);
        let ve = vt.get(nm);
        let dop = (if ve.is_none() { "" } else { nth(5, ve) });
        if (dop == "param") {
            let blk = al_vec_ref(blocks, nth(3, ve));
            let args = inc1.get(xa_air_blk_name(blk));
            let j = (if args.is_none() { -1 } else { xa_air_ipa_param_idx(xa_air_blk_params(blk), nm, 0) });
            if ((j < 0) || (j >= xa_list_len(args))) {
                op
            } else {
                xa_air_ipa_resolve(nth(j, args), vt, blocks, inc1, al_wrap((fuel - 1)))
            }
        } else if ((dop == "h.check") || (dop == "h.refine")) {
            let ins = xa_air_ipa_def_inst(nm, vt, blocks);
            let args = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
            let src = (if (dop == "h.check") { nth(1, args) } else { head(args) });
            if src.is_none() {
                op
            } else {
                xa_air_ipa_resolve(src, vt, blocks, inc1, al_wrap((fuel - 1)))
            }
        } else {
            op
        }
    }
}

/// Box class of slot operand `op` (`ctx` = `(vt blocks inc1 dk)`): 'fresh for an `h.f64.box` result or an `f64`
/// runtime result that H-to-L boxes (`rt_b_f64*`, `rt_b_f32_vec*`), 'const for an `f64` datum, 'f64 for any other
/// proven `f64` (a parameter or field passed through, whose box already exists), or nil.
pub fn xa_air_ipa_f64_class(op: Val, ctx: Val) -> Val {
    let r = xa_air_ipa_resolve(op, nth(0, ctx), nth(1, ctx), nth(2, ctx), 16);
    if (!(al_eq(xa_air_v_op_tag(r), sym("var")))) {
        None
    } else {
        let nm = xa_air_v_op_arg1(r);
        let ve = (nth(0, ctx)).get(nm);
        let ins = xa_air_ipa_def_inst(nm, nth(0, ctx), nth(1, ctx));
        if ve.is_none() {
            None
        } else if ins.is_none() {
            if al_truthy(&(xa_air_opt_h_facts_satisfy_p(nth(2, ve), "f64"))) {
                sym("f64")
            } else {
                None
            }
        } else {
            let opstr = xa_air_inst_op(ins).to_string();
            let args = xa_air_inst_args(ins);
            if (!(al_truthy(&(xa_air_sroa_bx_def_f64_p(ins, opstr, args, nth(3, ctx)))))) {
                None
            } else if ((opstr == "h.f64.box") ||
                ((opstr == "call.rt") && al_truthy(&(xa_air_sroa_bx_raw_def_p(opstr, args, true))))) {
                sym("fresh")
            } else if (opstr == "h.const") {
                sym("const")
            } else {
                sym("f64")
            }
        }
    }
}

/// True when an operand of box class `c` may travel as a raw `f64` lane: a fresh box or an `f64` datum (unboxing a box
/// that already exists and re-boxing it at the call site would add an allocation).
pub fn xa_air_ipa_unboxable_p(c: Val) -> Val {
    (al_eq(c, sym("fresh")) || al_eq(c, sym("const")))
}

/// Constant immediate a field operand stands for (a fixnum, symbol, nil or t immediate, or the `h.const` of one), or nil.
pub fn xa_air_ipa_const_imm(op: Val, ctx: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if (al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t"))) {
        op
    } else if al_eq(tag, sym("imm-i")) {
        if xa_air_sroa_imm_int(op).is_none() {
            None
        } else {
            op
        }
    } else if al_eq(tag, sym("var")) {
        let ins = xa_air_ipa_def_inst(xa_air_v_op_arg1(op), nth(0, ctx), nth(1, ctx));
        if ((!ins.is_none()) &&
            (xa_air_inst_op(ins).to_string() == "h.const") &&
            pairp(xa_air_inst_args(ins)) &&
            (!(al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("var"))))) {
            xa_air_ipa_const_imm(head(xa_air_inst_args(ins)), ctx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Record a site returns in its single slot: `(kind fops fty rinfo nil dels)` for an `h.cons` (`pair`), an
/// `h.vec.new` of 1..8 elements (`vec`) or a raw struct (`raw`), defined in the site block `b` and used only by the
/// site; `dels` holds the indices of its construction. Nil otherwise.
pub fn xa_air_ipa_site_rec(op: Val, b: i64, fn_: Val, use_cnt: Val) -> Val {
    let nm = (if al_eq(xa_air_v_op_tag(op), sym("var")) { xa_air_v_op_arg1(op) } else { None });
    let ve = (if nm.is_none() { None } else { xa_air_fn_valtbl(fn_).get(nm) });
    if (ve.is_none() ||
        (!(nth(3, ve) == b)) ||
        (!(numberp(nth(4, ve)))) ||
        (nth(4, ve) < 0) ||
        (!(xa_air_ipa_get_cnt(use_cnt, nm) == 1))) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(fn_), b));
        let didx = nth(4, ve);
        let ins = al_vec_ref(insts, didx);
        let opstr = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let na = xa_list_len(args);
        if ((opstr == "h.cons") && (na == 2)) {
            vec![sym("pair"), args, None, None, None, map_put(HashMap::new(), didx, true)]
        } else if ((opstr == "h.vec.new") && (na >= 1) && (na <= 8)) {
            vec![sym("vec"), args, None, None, None, map_put(HashMap::new(), didx, true)]
        } else if (opstr == "l.tag") {
            xa_air_ipa_match_raw_ret(insts, didx, ins, fn_, use_cnt)
        } else {
            None
        }
    }
}

/// Site records of every site of `sites` (in order), or nil when one site returns no fresh record of the first one's
/// kind, arity and raw layout.
pub fn xa_air_ipa_site_recs(sites: Val, fn_: Val, use_cnt: Val, r0: Val, acc: Val) -> Val {
    if sites.is_none() {
        reverse(acc)
    } else {
        let s = head(sites);
        let ops = nth(1, s);
        let r = if (pairp(ops) && tail(ops).is_none()) {
            xa_air_ipa_site_rec(head(ops), nth(0, s), fn_, use_cnt)
        } else {
            None
        };
        if (r.is_none() ||
            ((!r0.is_none()) &&
                (!(al_eq(nth(0, r), nth(0, r0)) &&
                    (xa_list_len(nth(1, r)) == xa_list_len(nth(1, r0))) &&
                    (nth(2, r) == nth(2, r0)) &&
                    (nth(3, r) == nth(3, r0)))))) {
            None
        } else {
            xa_air_ipa_site_recs(tail(sites), fn_, use_cnt, (if r0.is_none() { r } else { r0 }), cons(r, acc))
        }
    }
}

/// Field operands `k` of every site record of `recs`.
pub fn xa_air_ipa_field_ops(recs: Val, k: i64, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        xa_air_ipa_field_ops(tail(recs), k, cons(nth(k, nth(1, head(recs))), acc))
    }
}

/// True when every element of `xs` is non-nil and `equal` to `x0`.
pub fn xa_air_ipa_all_same_p(xs: Val, x0: Val) -> Val {
    if xs.is_none() {
        true
    } else if (head(xs).is_none() || (!(head(xs) == x0))) {
        None
    } else {
        xa_air_ipa_all_same_p(tail(xs), x0)
    }
}

/// True when no element of `xs` is nil.
pub fn xa_air_ipa_all_some_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if head(xs).is_none() {
        None
    } else {
        xa_air_ipa_all_some_p(tail(xs))
    }
}

/// Mapping over `ops`: the constant immediate of each operand (`xa-air-ipa-const-imm`).
pub fn xa_air_ipa_map_const(ops: Val, ctx: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_ipa_map_const(tail(ops), ctx, cons(xa_air_ipa_const_imm(head(ops), ctx), acc))
    }
}

/// Mapping over `ops`: `t` for each operand that may travel as a raw `f64` lane (`xa-air-ipa-unboxable-p`), else nil.
pub fn xa_air_ipa_map_f64(ops: Val, ctx: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_ipa_map_f64(tail(ops), ctx, cons(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(head(ops), ctx)), acc))
    }
}

/// Tags (`tags`, one per site) whose sites hold an unboxable `f64` (`fs`) when the tags decide the class consistently:
/// returns `(ftags . ok)`.
pub fn xa_air_ipa_mix_tags(tags: Val, fs: Val, ftags: Val, vtags: Val) -> Val {
    if tags.is_none() {
        cons(ftags, true)
    } else if (!head(fs).is_none()) {
        if al_truthy(&(xa_air_v_in_list_p(head(tags), vtags))) {
            cons(None, None)
        } else {
            xa_air_ipa_mix_tags(tail(tags), tail(fs), if al_truthy(&(xa_air_v_in_list_p(head(tags), ftags))) {
                ftags
            } else {
                cons(head(tags), ftags)
            }, vtags)
        }
    } else {
        if al_truthy(&(xa_air_v_in_list_p(head(tags), ftags))) {
            cons(None, None)
        } else {
            xa_air_ipa_mix_tags(tail(tags), tail(fs), ftags, if al_truthy(&(xa_air_v_in_list_p(head(tags), vtags))) {
                vtags
            } else {
                cons(head(tags), vtags)
            })
        }
    }
}

/// Class of field `k` of record kind `kind` over the site operands `ops` (`tags` = the per-site constant tags of field
/// 0, or nil when one is not constant).
pub fn xa_air_ipa_field_cls(kind: Val, k: i64, fty: Val, ops: Val, tags: Val, ctx: Val) -> Val {
    if al_eq(kind, sym("raw")) {
        if (fty == "i64") {
            vec![sym("i64")]
        } else {
            vec![sym("rf64")]
        }
    } else {
        let cs = xa_air_ipa_map_const(ops, ctx, None);
        let fs = xa_air_ipa_map_f64(ops, ctx, None);
        if al_truthy(&(xa_air_ipa_all_same_p(cs, head(cs)))) {
            vec![sym("const"), head(cs)]
        } else if al_truthy(&(xa_air_ipa_all_some_p(fs))) {
            vec![sym("f64")]
        } else if (al_eq(kind, sym("vec")) &&
            (k > 0) &&
            al_truthy(&(xa_air_ipa_all_some_p(tags))) &&
            (!(al_truthy(&(xa_air_ipa_all_same_p(tags, head(tags))))))) {
            let mt = xa_air_ipa_mix_tags(tags, fs, None, None);
            if (al_truthy(&(tail(mt))) && pairp(head(mt))) {
                vec![sym("mix"), head(mt)]
            } else {
                vec![sym("val")]
            }
        } else {
            vec![sym("val")]
        }
    }
}

/// Classes of fields `k..nf-1` of the site records `recs`.
pub fn xa_air_ipa_fields_cls(recs: Val, kind: Val, k: i64, nf: i64, fty: Val, tags: Val, ctx: Val, acc: Val) -> Val {
    if (k >= nf) {
        reverse(acc)
    } else {
        xa_air_ipa_fields_cls(recs, kind, al_wrap((k + 1)), nf, fty, tags, ctx, cons(xa_air_ipa_field_cls(kind, k, fty, xa_air_ipa_field_ops(recs, k, None), tags, ctx), acc))
    }
}

/// Distinct elements of `xs` in first-seen order.
pub fn xa_air_ipa_distinct(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_air_v_in_list_p(head(xs), acc))) {
        xa_air_ipa_distinct(tail(xs), acc)
    } else {
        xa_air_ipa_distinct(tail(xs), cons(head(xs), acc))
    }
}

/// True when some field class of `fcls` is `mix`.
pub fn xa_air_ipa_has_mix_p(fcls: Val) -> Val {
    if fcls.is_none() {
        None
    } else if al_eq(head(head(fcls)), sym("mix")) {
        true
    } else {
        xa_air_ipa_has_mix_p(tail(fcls))
    }
}

/// Return lane types of a spec: one per `val` / `f64` / `i64` / `rf64` lane, two for `mix`, none for `const`.
pub fn xa_air_ipa_spec_rets(sp: Val) -> Val {
    if al_eq(head(sp), sym("mv")) {
        xa_air_ipa_mv_rets(nth(1, sp), None)
    } else {
        xa_air_ipa_agg_rets(nth(3, sp), None)
    }
}

/// Lane types of `mv` slot classes.
pub fn xa_air_ipa_mv_rets(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        xa_air_ipa_mv_rets(tail(cls), cons((if al_eq(head(cls), sym("f64")) { "f64" } else { "val" }), acc))
    }
}

/// Lane types of aggregate field classes.
pub fn xa_air_ipa_agg_rets(fcls: Val, acc: Val) -> Val {
    if fcls.is_none() {
        reverse(acc)
    } else {
        let c = head(head(fcls));
        xa_air_ipa_agg_rets(tail(fcls), (if al_eq(c, sym("const")) { acc } else { (if al_eq(c, sym("mix")) { cons("f64", cons("val", acc)) } else { (if (al_eq(c, sym("f64")) || al_eq(c, sym("rf64"))) { cons("f64", acc) } else { (if al_eq(c, sym("i64")) { cons("i64", acc) } else { cons("val", acc) }) }) }) }))
    }
}

/// Number of lanes of type `f64` (`fp` true) or of any other type among `rets`.
pub fn xa_air_ipa_count_lanes(rets: Val, fp: Val, n: i64) -> Val {
    if rets.is_none() {
        n
    } else {
        xa_air_ipa_count_lanes(tail(rets), fp, (if al_eq((head(rets) == "f64"), fp) { al_wrap((n + 1)) } else { n }))
    }
}

/// True when the lanes of spec `sp` fit every target's return registers (1..4 GPR-class and 0..4 `f64` lanes; the
/// x86-64, AArch64 and wasm32 conventions all return up to 4 of each without spilling).
pub fn xa_air_ipa_lanes_ok_p(sp: Val) -> Val {
    let rets = xa_air_ipa_spec_rets(sp);
    (
        pairp(rets) &&
        ((xa_air_ipa_count_lanes(rets, None, 0) <= 4) && (xa_air_ipa_count_lanes(rets, true, 0) <= 4))
    )
}

/// Per-site tags `cs` when every one is a fixnum immediate (an ADT constructor tag, compared by value), else nil, so a
/// `mix` field never has to tell two spellings of one symbol apart.
pub fn xa_air_ipa_fix_tags(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else if (!(al_eq(xa_air_v_op_tag(head(cs)), sym("imm-i")))) {
        None
    } else {
        xa_air_ipa_fix_tags(tail(cs), cons(head(cs), acc))
    }
}

/// Aggregate spec of the site records `recs`, or nil (more than 4 tags, or no lane to return).
pub fn xa_air_ipa_agg_spec(recs: Val, ctx: Val) -> Val {
    let r0 = head(recs);
    let kind = nth(0, r0);
    let nf = xa_list_len(nth(1, r0));
    let tags = if al_eq(kind, sym("vec")) {
        xa_air_ipa_fix_tags(xa_air_ipa_map_const(xa_air_ipa_field_ops(recs, 0, None), ctx, None), None)
    } else {
        None
    };
    let fcls = xa_air_ipa_fields_cls(recs, kind, 0, nf, nth(2, r0), tags, ctx, None);
    let dtags = (if al_truthy(&(xa_air_ipa_has_mix_p(fcls))) { xa_air_ipa_distinct(tags, None) } else { None });
    let sp = vec![sym("agg"), kind, nf, fcls, nth(3, r0), dtags];
    if ((xa_list_len(dtags) > 4) || (!al_truthy(&(xa_air_ipa_lanes_ok_p(sp))))) {
        None
    } else {
        sp
    }
}

/// Slot classes of an `mv` spec over `sites` from slot `j`: 'f64 when every site's operand is a fresh box.
pub fn xa_air_ipa_mv_cls(sites: Val, j: i64, n: i64, ctx: Val, acc: Val) -> Val {
    if (j >= n) {
        reverse(acc)
    } else {
        xa_air_ipa_mv_cls(sites, al_wrap((j + 1)), n, ctx, cons(
            (if al_truthy(&(xa_air_ipa_sites_fresh_p(sites, j, ctx))) { sym("f64") } else { sym("val") }),
            acc
        ))
    }
}

/// True when slot `j` of every site of `sites` is a fresh `f64` box.
pub fn xa_air_ipa_sites_fresh_p(sites: Val, j: i64, ctx: Val) -> Val {
    if sites.is_none() {
        true
    } else if (!(al_eq(xa_air_ipa_f64_class(nth(j, nth(1, head(sites))), ctx), sym("fresh")))) {
        None
    } else {
        xa_air_ipa_sites_fresh_p(tail(sites), j, ctx)
    }
}

/// True when every site of `sites` supplies exactly `n` operands.
pub fn xa_air_ipa_sites_arity_p(sites: Val, n: i64) -> Val {
    if sites.is_none() {
        true
    } else if (!(xa_list_len(nth(1, head(sites))) == n)) {
        None
    } else {
        xa_air_ipa_sites_arity_p(tail(sites), n)
    }
}

/// Spec of the local return sites `sites` of a function with `n` slots: an aggregate spec when `n` = 1 and every site
/// returns a fresh record, else an `mv` spec when some slot unboxes; nil otherwise.
pub fn xa_air_ipa_sites_spec(sites: Val, n: i64, fn_: Val, use_cnt: Val, ctx: Val) -> Val {
    if (!(al_truthy(&(xa_air_ipa_sites_arity_p(sites, n))))) {
        None
    } else {
        let recs = (if (n == 1) { xa_air_ipa_site_recs(sites, fn_, use_cnt, None, None) } else { None });
        if pairp(recs) {
            xa_air_ipa_agg_spec(recs, ctx)
        } else {
            let cls = xa_air_ipa_mv_cls(sites, 0, n, ctx, None);
            let sp = vec![sym("mv"), cls];
            if (al_truthy(&(xa_air_v_in_list_p(sym("f64"), cls))) && al_truthy(&(xa_air_ipa_lanes_ok_p(sp)))) {
                sp
            } else {
                None
            }
        }
    }
}

/// Local return analysis of `fn`: `(sites fwds joins spec ctx use-cnt)` (`spec` from the local sites alone, nil when they
/// do not agree on one), or nil when `fn` returns a non-`val` slot, holds a handler, exceeds 600 instructions or ends a
/// path in an unsupported terminator.
pub fn xa_air_ipa_ret_local(fn_: Val, dk: Val) -> Val {
    let rets = xa_air_fn_rets(fn_);
    if (rets.is_none() ||
        (!al_truthy(&(xa_air_ipa_all_val_p(rets)))) ||
        (xa_list_len(rets) > 4) ||
        (!(al_truthy(&(xa_air_ipa_callee_ok_p(fn_, 600)))))) {
        None
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let n = xa_list_len(rets);
        let inc = xa_air_ipa_inc_blks(blocks, 0, nb, HashMap::new());
        let rc = xa_air_ipa_rj_cands(blocks, 0, nb, n, inc, HashMap::new());
        let joins = xa_air_ipa_rj_keep(map_keys(rc), rc, al_wrap((rc.len() + 1)), HashMap::new());
        let sf = xa_air_ipa_ret_sites(blocks, 0, nb, joins, None, None);
        if (sf.is_none() || ((nth(0, sf)).is_none() && (nth(1, sf)).is_none())) {
            None
        } else {
            let vt = xa_air_fn_valtbl(fn_);
            let use_cnt = xa_air_opt_count_uses_blks(blocks, 0, nb, HashMap::new());
            let ctx = vec![
                vt,
                blocks,
                xa_air_ipa_inc1(map_keys(inc), inc, xa_air_blk_name(blocks[0]), HashMap::new()),
                dk
            ];
            let sp = if (nth(0, sf)).is_none() {
                None
            } else {
                xa_air_ipa_sites_spec(nth(0, sf), n, fn_, use_cnt, ctx)
            };
            vec![nth(0, sf), nth(1, sf), joins, sp, ctx, use_cnt]
        }
    }
}

/// True when every type of `tys` is `val`.
pub fn xa_air_ipa_all_val_p(tys: Val) -> Val {
    if tys.is_none() {
        true
    } else if (!(head(tys).to_string() == "val")) {
        None
    } else {
        xa_air_ipa_all_val_p(tail(tys))
    }
}

/// Spec of a function from its local analysis `lc` and the specs `specs` known so far: 'pending while a forwarding
/// target is unresolved, 'none when no spec exists, else the spec its own sites and every target agree on.
pub fn xa_air_ipa_fn_spec(nm: Val, lc: Val, specs: Val, fm: Val, lcs: Val) -> Val {
    let fw = xa_air_ipa_fwd_spec(nth(1, lc), nm, specs, fm, lcs, None);
    let own = nth(3, lc);
    if al_eq(fw, sym("none")) {
        sym("none")
    } else if al_eq(fw, sym("pending")) {
        sym("pending")
    } else if fw.is_none() {
        if own.is_none() {
            sym("none")
        } else {
            own
        }
    } else if (nth(0, lc)).is_none() {
        fw
    } else if (own == fw) {
        fw
    } else {
        sym("none")
    }
}

/// Common spec of the forwarding sites `fwds` of function `nm` (self-forwards skipped): nil without other targets,
/// 'pending while one is unknown, 'none when one disagrees or is ineligible, else the spec.
pub fn xa_air_ipa_fwd_spec(fwds: Val, nm: Val, specs: Val, fm: Val, lcs: Val, acc: Val) -> Val {
    if fwds.is_none() {
        acc
    } else {
        let g = nth(1, head(fwds));
        let gs = specs.get(g);
        let gfn = fm.get(g);
        if (g == nm) {
            xa_air_ipa_fwd_spec(tail(fwds), nm, specs, fm, lcs, acc)
        } else if (gfn.is_none() ||
            lcs.get(g).is_none() ||
            al_eq(gs, sym("none")) ||
            (!(xa_air_fn_rets(gfn) == xa_air_fn_rets(fm.get(nm)))) ||
            (!(al_truthy(&(xa_air_opt_h_inline_args_match_p(
                nth(2, head(fwds)),
                xa_air_fn_params(gfn),
                xa_air_fn_valtbl(fm.get(nm))
            )))))) {
            sym("none")
        } else if (gs.is_none() || al_eq(gs, sym("pending"))) {
            sym("pending")
        } else if ((!acc.is_none()) && (!(acc == gs))) {
            sym("none")
        } else {
            xa_air_ipa_fwd_spec(tail(fwds), nm, specs, fm, lcs, gs)
        }
    }
}

/// Direct callees named by `call` instructions of the `loop-opt` functions of `fs` (the only sites Pass B rewrites).
pub fn xa_air_ipa_called_names(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let fn_ = head(fs);
        xa_air_ipa_called_names(tail(fs), if al_truthy(&(xa_air_ipa_loop_opt_p(fn_))) {
            xa_air_ipa_called_blks(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), acc)
        } else {
            acc
        })
    }
}

/// Adds the direct `call` callees of `blocks` from `b` to the set `acc`.
pub fn xa_air_ipa_called_blks(blocks: Val, b: i64, nb: i64, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_ipa_called_blks(blocks, al_wrap((b + 1)), nb, xa_air_ipa_called_insts(insts, 0, insts.len(), acc))
    }
}

/// Adds the direct `call` callees of `insts` from `i` to the set `acc`.
pub fn xa_air_ipa_called_insts(insts: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let args = xa_air_inst_args(ins);
        xa_air_ipa_called_insts(insts, al_wrap((i + 1)), n, if ((xa_air_inst_op(ins).to_string() == "call") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            map_put(acc, xa_air_v_op_arg1(head(args)).to_string(), true)
        } else {
            acc
        })
    }
}

/// Local analyses of the functions named in `work` and, transitively, of their forwarding targets: name -> analysis
/// (absent when ineligible). `seen` bounds the walk.
pub fn xa_air_ipa_ret_locals(work: Val, fm: Val, dk: Val, seen: Val, acc: Val) -> Val {
    if work.is_none() {
        acc
    } else if seen.contains_key(head(work)) {
        xa_air_ipa_ret_locals(tail(work), fm, dk, seen, acc)
    } else {
        let nm = head(work);
        let fn_ = fm.get(nm);
        let lc = (if fn_.is_none() { None } else { xa_air_ipa_ret_local(fn_, dk) });
        xa_air_ipa_ret_locals((if lc.is_none() { tail(work) } else { xa_air_ipa_fwd_names(nth(1, lc), tail(work)) }), fm, dk, map_put(seen, nm, true), (if lc.is_none() { acc } else { map_put(acc, nm, lc) }))
    }
}

/// Pushes the forwarding target names of `fwds` onto `work`.
pub fn xa_air_ipa_fwd_names(fwds: Val, work: Val) -> Val {
    if fwds.is_none() {
        work
    } else {
        xa_air_ipa_fwd_names(tail(fwds), cons(nth(1, head(fwds)), work))
    }
}

/// One resolution round over `ks`: records every spec or 'none that can now be decided. Returns `(specs . changed)`.
pub fn xa_air_ipa_spec_round(ks: Val, lcs: Val, specs: Val, fm: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(specs, chg)
    } else {
        let nm = head(ks);
        let cur = specs.get(nm);
        if ((!cur.is_none()) && (!(al_eq(cur, sym("pending"))))) {
            xa_air_ipa_spec_round(tail(ks), lcs, specs, fm, chg)
        } else {
            let sp = xa_air_ipa_fn_spec(nm, lcs.get(nm), specs, fm, lcs);
            xa_air_ipa_spec_round(tail(ks), lcs, map_put(specs, nm, sp), fm, (if al_truthy(&(chg)) { chg } else { (!(sp == cur)) }))
        }
    }
}

/// Specs of every analyzed function: rounds until stable (bounded by `fuel`); a still-pending forwarder gets 'none.
pub fn xa_air_ipa_spec_fix(ks: Val, lcs: Val, specs: Val, fm: Val, fuel: i64) -> Val {
    let r = xa_air_ipa_spec_round(ks, lcs, specs, fm, None);
    if (al_truthy(&(tail(r))) && (fuel > 0)) {
        xa_air_ipa_spec_fix(ks, lcs, head(r), fm, al_wrap((fuel - 1)))
    } else {
        xa_air_ipa_spec_settle(ks, head(r))
    }
}

/// Replaces every 'pending spec of `ks` by 'none.
pub fn xa_air_ipa_spec_settle(ks: Val, specs: Val) -> Val {
    if ks.is_none() {
        specs
    } else if al_eq(specs.get(head(ks)), sym("pending")) {
        xa_air_ipa_spec_settle(tail(ks), map_put(specs, head(ks), sym("none")))
    } else {
        xa_air_ipa_spec_settle(tail(ks), specs)
    }
}

/// Fresh SSA name `base` + n in neither `vt` nor `taken`; returns `(name . taken2)`.
pub fn xa_air_ipa_fresh(base: Val, vt: Val, taken: Val) -> Val {
    let nm = xa_air_opt_licm_fresh(base, "", 0, vt, taken);
    cons(nm, map_put(taken, nm, true))
}

/// Unboxes operand `op` into a fresh `f64` lane. Returns `(lane-op insts-rev taken)`.
pub fn xa_air_ipa_unbox_lane(op: Val, src: Val, vt: Val, taken: Val, acc: Val) -> Val {
    let fr = xa_air_ipa_fresh("ipa_u", vt, taken);
    vec![
        vec![sym("var"), head(fr)],
        cons(xa_air_mk_inst(vec![vec![head(fr), "f64"]], "h.f64.unbox", vec![op], None, src, None), acc),
        tail(fr)
    ]
}

/// Materializes a raw `0.0` lane (the unused `f64` lane of a `mix` field holding a `val`). Returns `(lane-op insts-rev
/// taken)`.
pub fn xa_air_ipa_zero_lane(src: Val, vt: Val, taken: Val, acc: Val) -> Val {
    let fr = xa_air_ipa_fresh("ipa_z", vt, taken);
    vec![
        vec![sym("var"), head(fr)],
        cons(
            xa_air_mk_inst(
                vec![vec![head(fr), "f64"]],
                "l.bitcast",
                vec![vec![sym("imm-type"), "f64"], vec![sym("imm-i"), 0]],
                None,
                src,
                None
            ),
            acc
        ),
        tail(fr)
    ]
}

/// Lanes of an `mv` site: slot operands `ops` under classes `cls`. Returns `(lanes-rev insts-rev taken)`.
pub fn xa_air_ipa_mv_lanes(cls: Val, ops: Val, src: Val, vt: Val, taken: Val, lanes: Val, acc: Val) -> Val {
    if cls.is_none() {
        vec![lanes, acc, taken]
    } else if al_eq(head(cls), sym("f64")) {
        let u = xa_air_ipa_unbox_lane(head(ops), src, vt, taken, acc);
        xa_air_ipa_mv_lanes(tail(cls), tail(ops), src, vt, nth(2, u), cons(nth(0, u), lanes), nth(1, u))
    } else {
        xa_air_ipa_mv_lanes(tail(cls), tail(ops), src, vt, taken, cons(head(ops), lanes), acc)
    }
}

/// Lanes of an aggregate site: the field operands `fops` under the field classes `fcls` (`ctx` decides each `mix`
/// operand's lane). Returns `(lanes-rev insts-rev taken)`.
pub fn xa_air_ipa_agg_lanes(fcls: Val, fops: Val, ctx: Val, src: Val, vt: Val, taken: Val, lanes: Val, acc: Val) -> Val {
    if fcls.is_none() {
        vec![lanes, acc, taken]
    } else {
        let c = head(head(fcls));
        let o = head(fops);
        if al_eq(c, sym("const")) {
            xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, taken, lanes, acc)
        } else if al_eq(c, sym("f64")) {
            let u = xa_air_ipa_unbox_lane(o, src, vt, taken, acc);
            xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, u), cons(nth(0, u), lanes), nth(1, u))
        } else if al_eq(c, sym("mix")) {
            if (!(al_truthy(&(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(o, ctx)))))) {
                let z = xa_air_ipa_zero_lane(src, vt, taken, acc);
                xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, z), cons(nth(0, z), cons(o, lanes)), nth(1, z))
            } else {
                let u = xa_air_ipa_unbox_lane(o, src, vt, taken, acc);
                xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, u), cons(nth(0, u), cons(vec![sym("imm-nil")], lanes)), nth(1, u))
            }
        } else {
            xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, taken, cons(o, lanes), acc)
        }
    }
}

/// Rewrites site block `blk` (index `b`, slot operands `ops`) of the clone: the record construction is dropped and its
/// terminator returns or forwards the lanes of spec `sp`. Returns `(block . taken)`.
pub fn xa_air_ipa_clone_site(blk: Val, b: i64, ops: Val, sp: Val, lc: Val, fn_: Val, taken: Val) -> Val {
    let vt = xa_air_fn_valtbl(fn_);
    let term = xa_air_blk_term(blk);
    let src = xa_air_term_src(term);
    let agg_p = al_eq(head(sp), sym("agg"));
    let rec = (if al_truthy(&(agg_p)) { xa_air_ipa_site_rec(head(ops), b, fn_, nth(5, lc)) } else { None });
    let lr = if al_truthy(&(agg_p)) {
        xa_air_ipa_agg_lanes(nth(3, sp), nth(1, rec), nth(4, lc), src, vt, taken, None, None)
    } else {
        xa_air_ipa_mv_lanes(nth(1, sp), ops, src, vt, taken, None, None)
    };
    let insts = xa_air_blk_insts(blk);
    let kept = if al_truthy(&(agg_p)) {
        xa_air_ipa_drop_inst_idxs(insts, 0, insts.len(), nth(5, rec), None)
    } else {
        insts
    };
    let ninsts = xa_air_list_to_vec(
        xa_append_fast(
            xa_air_opt_licm_vec_to_list(kept, al_wrap((kept.len() - 1)), None),
            reverse(nth(1, lr))
        )
    );
    let lanes = reverse(nth(0, lr));
    let targs = xa_air_term_args(term);
    let nterm = if (xa_air_term_op(term).to_string() == "ret") {
        xa_air_mk_term("ret", lanes, src, None)
    } else {
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), xa_air_v_op_arg1(head(targs)), lanes]], src, None)
    };
    cons(
        xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            ninsts,
            nterm,
            xa_air_blk_attrs(blk)
        ),
        nth(2, lr)
    )
}

/// Fresh return-join parameters for the lane types `tys`. Returns `(params vars taken)`.
pub fn xa_air_ipa_join_params(tys: Val, vt: Val, taken: Val, ps: Val, vs: Val) -> Val {
    if tys.is_none() {
        vec![reverse(ps), reverse(vs), taken]
    } else {
        let fr = xa_air_ipa_fresh("ipa_j", vt, taken);
        xa_air_ipa_join_params(tail(tys), vt, tail(fr), cons(vec![head(fr), head(tys)], ps), cons(vec![sym("var"), head(fr)], vs))
    }
}

/// Rewrites return join `blk` (role `role`) of the clone to carry the lanes `tys`. Returns `(block . taken)`.
pub fn xa_air_ipa_clone_join(blk: Val, role: Val, tys: Val, vt: Val, taken: Val) -> Val {
    let jp = xa_air_ipa_join_params(tys, vt, taken, None, None);
    let src = xa_air_term_src(xa_air_blk_term(blk));
    let nterm = if al_eq(role, true) {
        xa_air_mk_term("ret", nth(1, jp), src, None)
    } else {
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), role, nth(1, jp)]], src, None)
    };
    cons(
        xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            nth(0, jp),
            xa_air_blk_insts(blk),
            nterm,
            xa_air_blk_attrs(blk)
        ),
        nth(2, jp)
    )
}

/// Map of the blocks of `xs` (`(b ...)` records) by block index.
pub fn xa_air_ipa_by_blk(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_ipa_by_blk(tail(xs), map_put(acc, nth(0, head(xs)), head(xs)))
    }
}

/// Rewrites every block of `fn` from `b` for its clone: sites (`sm`), return joins (`joins`) and forwarding tail calls
/// (`fwm`, retargeted through `names`). Returns the block list (reversed in `acc`).
pub fn xa_air_ipa_clone_blks(blocks: Val, b: i64, nb: i64, fn_: Val, sp: Val, lc: Val, sm: Val, fwm: Val, names: Val, tys: Val, taken: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let site = sm.get(b);
        let fwd = fwm.get(b);
        let role = (nth(2, lc)).get(xa_air_blk_name(blk));
        let r = (if (!site.is_none()) { xa_air_ipa_clone_site(blk, b, nth(1, site), sp, lc, fn_, taken) } else { (if (!role.is_none()) { xa_air_ipa_clone_join(blk, role, tys, xa_air_fn_valtbl(fn_), taken) } else { (if (!fwd.is_none()) { {
            let t0 = xa_air_blk_term(blk);
            cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_mk_term(
                        "tailcall",
                        cons(vec![sym("imm-sym"), names.get(nth(1, fwd))], nth(2, fwd)),
                        xa_air_term_src(t0),
                        None
                    ),
                    xa_air_blk_attrs(blk)
                ),
                taken
            )
        } } else { cons(blk, taken) }) }) });
        xa_air_ipa_clone_blks(blocks, al_wrap((b + 1)), nb, fn_, sp, lc, sm, fwm, names, tys, tail(r), cons(head(r), acc))
    }
}

/// Clones `fn` (local analysis `lc`, spec `sp`) into `new-name` returning the lanes of `sp`; forwarding tail calls
/// target the clones named in `names` (original name -> clone name).
pub fn xa_air_ipa_ret_clone(fn_: Val, new_name: Val, sp: Val, lc: Val, names: Val, caller_attrs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let tys = xa_air_ipa_spec_rets(sp);
    let nblks = xa_air_ipa_clone_blks(blocks, 0, blocks.len(), fn_, sp, lc, xa_air_ipa_by_blk(nth(0, lc), HashMap::new()), xa_air_ipa_by_blk(nth(1, lc), HashMap::new()), names, tys, HashMap::new(), None);
    let nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(fn_), caller_attrs, xa_air_ipa_origin_name(fn_));
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            xa_air_fn_params(fn_),
            tys,
            if al_truthy(&(xa_air_ipa_spec_unbox_p(sp))) {
                (xa_air_fn_effects(fn_) | xa_air_eff_bit("trap"))
            } else {
                xa_air_fn_effects(fn_)
            },
            xa_air_fn_caps(fn_),
            nblks,
            HashMap::new(),
            None,
            HashMap::new(),
            nattrs
        ),
        nblks
    )
}

/// True when a clone under spec `sp` unboxes a site value into an `f64` lane (`h.f64.unbox`, which carries the trap
/// effect): an `f64` slot of an `mv` spec, or an `f64` or `mix` field of an aggregate one.
pub fn xa_air_ipa_spec_unbox_p(sp: Val) -> Val {
    if al_eq(head(sp), sym("mv")) {
        (!(xa_air_ipa_memq_sym(sym("f64"), nth(1, sp))).is_none())
    } else {
        xa_air_ipa_fcls_unbox_p(nth(3, sp))
    }
}

/// True when a field class of `fcls` is `f64` or `mix`.
pub fn xa_air_ipa_fcls_unbox_p(fcls: Val) -> Val {
    if fcls.is_none() {
        None
    } else if (al_eq(head(head(fcls)), sym("f64")) || al_eq(head(head(fcls)), sym("mix"))) {
        true
    } else {
        xa_air_ipa_fcls_unbox_p(tail(fcls))
    }
}

/// Tail of `xs` starting at the symbol `x`, or nil.
pub fn xa_air_ipa_memq_sym(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(xs), x) {
        xs
    } else {
        xa_air_ipa_memq_sym(x, tail(xs))
    }
}

/// Drops instruction indices in `dels` from `insts`.
pub fn xa_air_ipa_drop_inst_idxs(insts: Val, i: i64, n: i64, dels: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ipa_drop_inst_idxs(insts, al_wrap((i + 1)), n, dels, (if dels.contains_key(i) { acc } else { cons(al_vec_ref(insts, i), acc) }))
    }
}

/// Names of `fs` not yet cloned (`rc`) plus, transitively, their forwarding targets, in discovery order.
pub fn xa_air_ipa_clone_closure(work: Val, lcs: Val, rc: Val, seen: Val, acc: Val) -> Val {
    if work.is_none() {
        reverse(acc)
    } else if (seen.contains_key(head(work)) || rc.contains_key(head(work))) {
        xa_air_ipa_clone_closure(tail(work), lcs, rc, seen, acc)
    } else {
        let lc = lcs.get(head(work));
        xa_air_ipa_clone_closure(xa_air_ipa_fwd_names(nth(1, lc), tail(work)), lcs, rc, map_put(seen, head(work), true), cons(head(work), acc))
    }
}

/// Total instruction count of the functions named by `ns`.
pub fn xa_air_ipa_names_insts(ns: Val, fm: Val, acc: i64) -> Val {
    if ns.is_none() {
        acc
    } else {
        let blks = xa_air_fn_blocks(fm.get(head(ns)));
        xa_air_ipa_names_insts(tail(ns), fm, al_wrap((acc + xa_air_opt_h_inline_count_insts_blks(blks, 0, blks.len(), 0))))
    }
}

/// Allocates a fresh clone name for each of `ns`. Returns `(names . next-id)`.
pub fn xa_air_ipa_alloc_names(ns: Val, fm: Val, names: Val, id: i64) -> Val {
    if ns.is_none() {
        cons(names, id)
    } else {
        let fr = xa_air_ipa_fresh_name("ret", id, fm);
        xa_air_ipa_alloc_names(tail(ns), map_put(fm, head(fr), true), map_put(names, head(ns), head(fr)), tail(fr))
    }
}

/// Builds the clones of `ns` under `names`, adding them to `fm` and `new-fns`. Returns `(fm . new-fns)`.
pub fn xa_air_ipa_build_clones(ns: Val, st: Val, names: Val, caller_attrs: Val, fm: Val, new_fns: Val) -> Val {
    if ns.is_none() {
        cons(fm, new_fns)
    } else {
        let nm = head(ns);
        let cf = xa_air_ipa_ret_clone((nth(0, st)).get(nm), names.get(nm), (nth(1, st)).get(nm), (nth(7, st)).get(nm), names, caller_attrs);
        xa_air_ipa_build_clones(tail(ns), st, names, caller_attrs, map_put(fm, xa_air_fn_name(cf), cf), cons(cf, new_fns))
    }
}

/// Obtains or builds the unboxed clone of `hname` (and of the forwarding targets it reaches) in state
/// `st = (fm specs rcache nclones ninsts next-id new-fns lcs)`, within 64 clones and 24000 cloned instructions per module.
/// Returns `(clone-name . st2)` or nil.
pub fn xa_air_ipa_get_ret_spec(hname: Val, caller_attrs: Val, st: Val) -> Val {
    let hit = (nth(2, st)).get(hname);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let ns = xa_air_ipa_clone_closure(vec![hname], nth(7, st), nth(2, st), HashMap::new(), None);
        let ni = xa_air_ipa_names_insts(ns, nth(0, st), 0);
        if ((al_wrap((nth(3, st) + xa_list_len(ns))) > 64) || (al_wrap((nth(4, st) + ni)) > 24000)) {
            None
        } else {
            let an = xa_air_ipa_alloc_names(ns, nth(0, st), nth(2, st), nth(5, st));
            let bc = xa_air_ipa_build_clones(ns, st, head(an), caller_attrs, nth(0, st), nth(6, st));
            cons(
                head(an).get(hname),
                vec![
                    head(bc),
                    nth(1, st),
                    head(an),
                    al_wrap((nth(3, st) + xa_list_len(ns))),
                    al_wrap((nth(4, st) + ni)),
                    tail(an),
                    tail(bc),
                    nth(7, st)
                ]
            )
        }
    }
}

/// True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`).
pub fn xa_air_ipa_var_escapes_insts_p(insts: Val, i: i64, n: i64, vset: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        if (((op == "call") ||
                (op == "call.u") ||
                (op == "call.rt") ||
                (op == "call.clo") ||
                (op == "h.mv.call") ||
                (op == "h.eq")) &&
            al_truthy(&(xa_air_ipa_ops_ref_p(xa_air_inst_args(ins), vset)))) {
            true
        } else {
            xa_air_ipa_var_escapes_insts_p(insts, al_wrap((i + 1)), n, vset)
        }
    }
}

/// True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`).
pub fn xa_air_ipa_var_escapes_p(blocks: Val, b: i64, nb: i64, vset: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let cold_p = xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold");
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if ((!al_truthy(&(cold_p))) &&
            (al_truthy(&(xa_air_ipa_var_escapes_insts_p(insts, 0, insts.len(), vset))) ||
                (((top == "ret") || (top == "tailcall") || (top == "tailcall.u") || (top == "tailcall.clo")) &&
                    al_truthy(&(xa_air_ipa_ops_ref_p(xa_air_term_args(term), vset)))))) {
            true
        } else {
            xa_air_ipa_var_escapes_p(blocks, al_wrap((b + 1)), nb, vset)
        }
    }
}

/// Allocates fresh SSA destination specs `(name ty)` for each lane type in `ftys`.
pub fn xa_air_ipa_fresh_dsts(ftys: Val, used: Val, cnt: i64, dsts: Val, vars: Val) -> Val {
    if ftys.is_none() {
        vec![reverse(dsts), reverse(vars), used, cnt]
    } else {
        let fr = xa_air_opt_fresh_var("ipa_f", cnt, used);
        let nm = head(fr);
        let ncnt = tail(fr);
        xa_air_ipa_fresh_dsts(tail(ftys), map_put(used, nm, true), ncnt, cons(vec![nm, head(ftys)], dsts), cons(vec![sym("var"), nm], vars))
    }
}

/// Element of field class `c` rebuilt from `lanes`: a fresh `h.const` for `const`, a fresh box for `f64`, else the lane.
/// Returns `(elem lanes-rest insts-rev used cnt)`.
pub fn xa_air_ipa_recon_elem(c: Val, lanes: Val, src: Val, used: Val, cnt: i64, acc: Val) -> Val {
    let k = head(c);
    if al_eq(k, sym("const")) {
        let fr = xa_air_opt_fresh_var("ipa_s", cnt, used);
        vec![
            vec![sym("var"), head(fr)],
            lanes,
            cons(xa_air_mk_inst(vec![vec![head(fr), "val"]], "h.const", vec![nth(1, c)], None, src, None), acc),
            map_put(used, head(fr), true),
            tail(fr)
        ]
    } else if al_eq(k, sym("f64")) {
        let fr = xa_air_opt_fresh_var("ipa_b", cnt, used);
        vec![
            vec![sym("var"), head(fr)],
            tail(lanes),
            cons(
                xa_air_mk_inst(
                    vec![vec![head(fr), "val"]],
                    "h.f64.box",
                    vec![head(lanes)],
                    vec![vec!["kind", "f64"]],
                    src,
                    None
                ),
                acc
            ),
            map_put(used, head(fr), true),
            tail(fr)
        ]
    } else {
        vec![head(lanes), tail(lanes), acc, used, cnt]
    }
}

/// Elements of a record rebuilt from `lanes` under the field classes `fcls`; the constant `tag` of a dispatch arm (or
/// nil) decides each `mix` field. Returns `(elems insts-rev used cnt)`.
pub fn xa_air_ipa_recon_elems(fcls: Val, lanes: Val, tag: Val, src: Val, used: Val, cnt: i64, elems: Val, acc: Val) -> Val {
    if fcls.is_none() {
        vec![reverse(elems), acc, used, cnt]
    } else {
        let c = head(fcls);
        let mix_p = al_eq(head(c), sym("mix"));
        let r = (if (!al_truthy(&(mix_p))) { xa_air_ipa_recon_elem(c, lanes, src, used, cnt, acc) } else { (if al_truthy(&(xa_air_v_in_list_p(tag, nth(1, c)))) { xa_air_ipa_recon_elem(vec![sym("f64")], tail(lanes), src, used, cnt, acc) } else { vec![head(lanes), tail(tail(lanes)), acc, used, cnt] }) });
        xa_air_ipa_recon_elems(tail(fcls), nth(1, r), tag, src, nth(3, r), nth(4, r), cons(nth(0, r), elems), nth(2, r))
    }
}

/// Emits raw struct field stores of type `fty` at offsets `16 + 8k` onto reversed `acc`.
pub fn xa_air_ipa_emit_raw_stores(fvars: Val, pvar: Val, k: i64, fty: Val, src: Val, acc: Val) -> Val {
    if fvars.is_none() {
        acc
    } else {
        xa_air_ipa_emit_raw_stores(tail(fvars), pvar, al_wrap((k + 1)), fty, src, cons(
            xa_air_mk_inst(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), fty],
                    pvar,
                    vec![sym("imm-i"), al_wrap((16 + al_wrap((k * 8))))],
                    head(fvars)
                ],
                None,
                src,
                None
            ),
            acc
        ))
    }
}

/// Instructions (reversed onto `acc`) rebuilding record `r-dst` of aggregate spec `sp` from `elems`. Returns
/// `(insts-rev used cnt)`.
pub fn xa_air_ipa_recon_rec(sp: Val, r_dst: Val, elems: Val, src: Val, used: Val, cnt: i64, acc: Val) -> Val {
    let kind = nth(1, sp);
    if al_eq(kind, sym("pair")) {
        vec![cons(xa_air_mk_inst(vec![r_dst], "h.cons", elems, None, src, None), acc), used, cnt]
    } else if al_eq(kind, sym("vec")) {
        vec![cons(xa_air_mk_inst(vec![r_dst], "h.vec.new", elems, None, src, None), acc), used, cnt]
    } else {
        let ri = nth(4, sp);
        let f1 = xa_air_opt_fresh_var("ipa_s", cnt, used);
        let u1 = map_put(used, head(f1), true);
        let f2 = xa_air_opt_fresh_var("ipa_p", tail(f1), u1);
        let pvar = vec![sym("var"), head(f2)];
        let fty = (if al_eq(head(head(nth(3, sp))), sym("i64")) { "i64" } else { "f64" });
        let cins = xa_air_mk_inst(
            vec![vec![head(f1), "val"]],
            "h.const",
            vec![vec![sym("imm-sym"), nth(2, ri)]],
            None,
            src,
            None
        );
        let ains = xa_air_mk_inst(
            vec![vec![head(f2), "ptr"]],
            "l.alloc",
            vec![vec![sym("imm-i"), nth(0, ri)], vec![sym("imm-i"), nth(1, ri)]],
            None,
            src,
            None
        );
        let s0 = xa_air_mk_inst(
            None,
            "l.store",
            vec![vec![sym("imm-type"), "val"], pvar, vec![sym("imm-i"), 8], vec![sym("var"), head(f1)]],
            None,
            src,
            None
        );
        let acc1 = xa_air_ipa_emit_raw_stores(elems, pvar, 0, fty, src, cons(s0, cons(ains, cons(cins, acc))));
        vec![
            cons(xa_air_mk_inst(vec![r_dst], "l.tag", vec![pvar, vec![sym("imm-i"), 5]], None, src, None), acc1),
            map_put(u1, head(f2), true),
            tail(f2)
        ]
    }
}

/// Destinations of an `mv` call (the original `dsts`, with a fresh `f64` lane for each unboxed slot) and the re-boxing
/// of those slots. Returns `(dsts insts-rev used cnt)`.
pub fn xa_air_ipa_mv_dsts(cls: Val, dsts: Val, src: Val, used: Val, cnt: i64, nd: Val, acc: Val) -> Val {
    if cls.is_none() {
        vec![reverse(nd), acc, used, cnt]
    } else if al_eq(head(cls), sym("f64")) {
        let fr = xa_air_opt_fresh_var("ipa_f", cnt, used);
        xa_air_ipa_mv_dsts(tail(cls), tail(dsts), src, map_put(used, head(fr), true), tail(fr), cons(vec![head(fr), "f64"], nd), cons(
            xa_air_mk_inst(
                vec![vec![xa_air_v_dst_name(head(dsts)), "val"]],
                "h.f64.box",
                vec![vec![sym("var"), head(fr)]],
                vec![vec!["kind", "f64"]],
                src,
                None
            ),
            acc
        ))
    } else {
        xa_air_ipa_mv_dsts(tail(cls), tail(dsts), src, used, cnt, cons(head(dsts), nd), acc)
    }
}

/// Call-site entry of `ins` in caller `caller`: `(callee spec)` for a plain direct `call` of a callee with a spec other
/// than `caller` itself, whose capabilities, arguments and `val` results match, or nil.
pub fn xa_air_ipa_site_spec(ins: Val, caller: Val, vt: Val, ccaps: Val, st: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let hname = if ((xa_air_inst_op(ins).to_string() == "call") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
        xa_air_v_op_arg1(head(args)).to_string()
    } else {
        None
    };
    let sp = if (hname.is_none() || (hname == xa_air_fn_name(caller))) {
        None
    } else {
        (nth(1, st)).get(hname)
    };
    let hfn = if ((!pairp(sp)) || al_eq(sp, sym("none")) || al_eq(sp, sym("pending"))) {
        None
    } else {
        (nth(0, st)).get(hname)
    };
    if ((!hfn.is_none()) &&
        al_truthy(&(xa_air_ipa_call_ok_p(ins, vt))) &&
        al_truthy(&(xa_air_cap_allowed_p(
            {
                let c = xa_air_fn_caps(hfn);
                if numberp(c) {
                    c
                } else {
                    0
                }
            },
            ccaps
        ))) &&
        al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hfn), vt))) &&
        al_truthy(&(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(ins), xa_air_fn_rets(hfn))))) {
        vec![hname, sp]
    } else {
        None
    }
}

/// Block under construction `(name params attrs insts-rev)` with `ins` appended.
pub fn xa_air_ipa_rc_push(cur: Val, ins: Val) -> Val {
    vec![nth(0, cur), nth(1, cur), nth(2, cur), cons(ins, nth(3, cur))]
}

/// Block under construction with the reversed instructions `insts-rev` appended.
pub fn xa_air_ipa_rc_push_all(cur: Val, insts_rev: Val) -> Val {
    vec![nth(0, cur), nth(1, cur), nth(2, cur), xa_append_fast(insts_rev, nth(3, cur))]
}

/// Finished block of `cur` ending in `term` (the rebuild renumbers ids).
pub fn xa_air_ipa_rc_close(cur: Val, term: Val) -> Val {
    xa_air_mk_blk(
        0,
        nth(0, cur),
        nth(1, cur),
        xa_air_list_to_vec(reverse(nth(3, cur))),
        term,
        nth(2, cur)
    )
}

/// Fresh block names for `k` blocks. Returns `(names used cnt)`.
pub fn xa_air_ipa_fresh_blks(k: i64, used: Val, cnt: i64, acc: Val) -> Val {
    if (k <= 0) {
        vec![reverse(acc), used, cnt]
    } else {
        let fr = xa_air_opt_fresh_var("ipa_rb", cnt, used);
        xa_air_ipa_fresh_blks(al_wrap((k - 1)), map_put(used, head(fr), true), tail(fr), cons(head(fr), acc))
    }
}

/// Dispatch arm rebuilding the `mix` record with constant `tag` from the call `lanes` (the tag lane first) and jumping
/// to `kname` with it. Returns `(block used cnt)`.
pub fn xa_air_ipa_rc_arm(sp: Val, tag: Val, lanes: Val, aname: Val, kname: Val, src: Val, attrs: Val, used: Val, cnt: i64) -> Val {
    let er = xa_air_ipa_recon_elems(cons(vec![sym("const"), tag], tail(nth(3, sp))), tail(lanes), tag, src, used, cnt, None, None);
    let fr = xa_air_opt_fresh_var("ipa_r", nth(3, er), nth(2, er));
    let rr = xa_air_ipa_recon_rec(sp, vec![head(fr), "val"], nth(0, er), src, map_put(nth(2, er), head(fr), true), tail(fr), nth(1, er));
    let term = xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), kname, vec![vec![sym("var"), head(fr)]]]],
        src,
        None
    );
    vec![xa_air_ipa_rc_close(vec![aname, None, attrs, nth(0, rr)], term), nth(1, rr), nth(2, rr)]
}

/// Test instructions (reversed onto `acc`) and branch of one dispatch step: `tag-lane == tag` goes to `then`.
/// Returns `(insts-rev term used cnt)`.
pub fn xa_air_ipa_rc_test(tag: Val, tag_lane: Val, then: Val, els: Val, src: Val, used: Val, cnt: i64, acc: Val) -> Val {
    let f1 = xa_air_opt_fresh_var("ipa_k", cnt, used);
    let u1 = map_put(used, head(f1), true);
    let f2 = xa_air_opt_fresh_var("ipa_q", tail(f1), u1);
    vec![
        cons(
            xa_air_mk_inst(
                vec![vec![head(f2), "b1"]],
                "h.eq",
                vec![tag_lane, vec![sym("var"), head(f1)]],
                None,
                src,
                None
            ),
            cons(xa_air_mk_inst(vec![vec![head(f1), "val"]], "h.const", vec![tag], None, src, None), acc)
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), head(f2)], vec![sym("blk-ref"), then, None], vec![sym("blk-ref"), els, None]],
            src,
            None
        ),
        map_put(u1, head(f2), true),
        tail(f2)
    ]
}

/// Emits the dispatch of the remaining tags `tags` (arm names `anames`, test block names `tnames`): `cur` is closed with
/// the test of the first tag, the later tests and every arm are added to `out`. Returns `(out used cnt)`.
pub fn xa_air_ipa_rc_chain(sp: Val, tags: Val, anames: Val, tnames: Val, lanes: Val, kname: Val, cur: Val, out: Val, src: Val, attrs: Val, used: Val, cnt: i64) -> Val {
    let ar = xa_air_ipa_rc_arm(sp, head(tags), lanes, head(anames), kname, src, attrs, used, cnt);
    if tail(tags).is_none() {
        vec![
            cons(
                nth(0, ar),
                cons(
                    xa_air_ipa_rc_close(cur, xa_air_mk_term("jump", vec![vec![sym("blk-ref"), head(anames), None]], src, None)),
                    out
                )
            ),
            nth(1, ar),
            nth(2, ar)
        ]
    } else {
        let els = (if tail(tail(tags)).is_none() { head(tail(anames)) } else { head(tnames) });
        let tr = xa_air_ipa_rc_test(head(tags), head(lanes), head(anames), els, src, nth(1, ar), nth(2, ar), nth(3, cur));
        let closed = xa_air_ipa_rc_close(vec![nth(0, cur), nth(1, cur), nth(2, cur), nth(0, tr)], nth(1, tr));
        let out1 = cons(nth(0, ar), cons(closed, out));
        if tail(tail(tags)).is_none() {
            let lr = xa_air_ipa_rc_arm(sp, head(tail(tags)), lanes, head(tail(anames)), kname, src, attrs, nth(2, tr), nth(3, tr));
            vec![cons(nth(0, lr), out1), nth(1, lr), nth(2, lr)]
        } else {
            xa_air_ipa_rc_chain(sp, tail(tags), tail(anames), tail(tnames), lanes, kname, vec![head(tnames), None, attrs, None], out1, src, attrs, nth(2, tr), nth(3, tr))
        }
    }
}

/// Rewrites call `ins` (callee `snm`, spec `sp`) onto block `cur`: an `mv` or plain aggregate site in place; a `mix`
/// site closes `cur` with its tag dispatch and continues in a fresh block taking the record. Returns
/// `(cur out used cnt)`.
pub fn xa_air_ipa_rc_site(ins: Val, snm: Val, sp: Val, cur: Val, out: Val, attrs: Val, used: Val, cnt: i64) -> Val {
    let dsts = xa_air_inst_dsts(ins);
    let src = xa_air_inst_src(ins);
    let tys = xa_air_ipa_spec_rets(sp);
    let cattrs = (if (xa_list_len(tys) >= 2) { vec![vec!["mv-exact", true]] } else { None });
    let cargs = cons(vec![sym("imm-sym"), snm], tail(xa_air_inst_args(ins)));
    if al_eq(head(sp), sym("mv")) {
        let md = xa_air_ipa_mv_dsts(nth(1, sp), dsts, src, used, cnt, None, None);
        let cins = xa_air_mk_inst(nth(0, md), "call", cargs, None, src, cattrs);
        vec![
            xa_air_ipa_rc_push_all(cur, xa_append_fast(nth(1, md), vec![cins])),
            out,
            nth(2, md),
            nth(3, md)
        ]
    } else {
        let fd = xa_air_ipa_fresh_dsts(tys, used, cnt, None, None);
        let cins = xa_air_mk_inst(nth(0, fd), "call", cargs, None, src, cattrs);
        let cur1 = xa_air_ipa_rc_push(cur, cins);
        if (nth(5, sp)).is_none() {
            let er = xa_air_ipa_recon_elems(nth(3, sp), nth(1, fd), None, src, nth(2, fd), nth(3, fd), None, None);
            let rr = xa_air_ipa_recon_rec(sp, head(dsts), nth(0, er), src, nth(2, er), nth(3, er), nth(1, er));
            vec![xa_air_ipa_rc_push_all(cur1, nth(0, rr)), out, nth(1, rr), nth(2, rr)]
        } else {
            let m = xa_list_len(nth(5, sp));
            let bn = xa_air_ipa_fresh_blks(al_wrap((al_wrap((m + al_wrap((m - 2)))) + 1)), nth(2, fd), nth(3, fd), None);
            let names = nth(0, bn);
            let kname = head(names);
            let anames = xa_air_ipa_take(tail(names), m, None);
            let tnames = xa_air_ipa_drop(tail(names), m);
            let cr = xa_air_ipa_rc_chain(sp, nth(5, sp), anames, tnames, nth(1, fd), kname, cur1, out, src, attrs, nth(1, bn), nth(2, bn));
            vec![
                vec![kname, vec![vec![xa_air_v_dst_name(head(dsts)), "val"]], attrs, None],
                nth(0, cr),
                nth(1, cr),
                nth(2, cr)
            ]
        }
    }
}

/// First `k` elements of `xs`.
pub fn xa_air_ipa_take(xs: Val, k: i64, acc: Val) -> Val {
    if ((k <= 0) || xs.is_none()) {
        reverse(acc)
    } else {
        xa_air_ipa_take(tail(xs), al_wrap((k - 1)), cons(head(xs), acc))
    }
}

/// `xs` without its first `k` elements.
pub fn xa_air_ipa_drop(xs: Val, k: i64) -> Val {
    if ((k <= 0) || xs.is_none()) {
        xs
    } else {
        xa_air_ipa_drop(tail(xs), al_wrap((k - 1)))
    }
}

/// True when an aggregate call site with destination record `r` may be rewritten under spec `sp` in caller context `cx`:
/// the record must not escape, and a `mix` site needs a caller whose blocks may be split.
pub fn xa_air_ipa_agg_site_ok_p(sp: Val, r: Val, cx: Val) -> Val {
    if (!(al_truthy(&(xa_air_ipa_var_escapes_p(nth(2, cx), 0, nth(3, cx), map_put(HashMap::new(), r, true)))))) {
        (if (nth(5, sp)).is_none() { true } else { nth(5, cx) })
    } else {
        None
    }
}

/// Rewrites the call sites of `insts` from `i` in the non-cold caller block `blk` (`cx` = `(caller ccaps cblocks cnb vt
/// split-ok)`): `cur` is the block being built `(name params attrs insts-rev)` and `out` the finished blocks
/// (reversed). Returns `(out st used cnt chg)`.
pub fn xa_air_ipa_rc_insts(insts: Val, i: i64, n: i64, blk: Val, cx: Val, cur: Val, out: Val, st: Val, used: Val, cnt: i64, chg: Val) -> Val {
    if (i >= n) {
        vec![cons(xa_air_ipa_rc_close(cur, xa_air_blk_term(blk)), out), st, used, cnt, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let ss = if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold"))) {
            None
        } else {
            xa_air_ipa_site_spec(ins, nth(0, cx), nth(4, cx), nth(1, cx), st)
        };
        let sp = (if ss.is_none() { None } else { nth(1, ss) });
        let ok = if (!sp.is_none()) {
            if al_eq(head(sp), sym("mv")) {
                true
            } else {
                xa_air_ipa_agg_site_ok_p(sp, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), cx)
            }
        } else {
            None
        };
        let sr = if al_truthy(&(ok)) {
            xa_air_ipa_get_ret_spec(nth(0, ss), xa_air_fn_attrs(nth(0, cx)), st)
        } else {
            None
        };
        if sr.is_none() {
            xa_air_ipa_rc_insts(insts, al_wrap((i + 1)), n, blk, cx, xa_air_ipa_rc_push(cur, ins), out, st, used, cnt, chg)
        } else {
            let r = xa_air_ipa_rc_site(ins, head(sr), sp, cur, out, if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold"))) {
                vec!["cold"]
            } else {
                None
            }, used, cnt);
            xa_air_ipa_rc_insts(insts, al_wrap((i + 1)), n, blk, cx, nth(0, r), nth(1, r), tail(sr), nth(2, r), nth(3, r), true)
        }
    }
}

/// Rewrites the call sites of every block of the caller from `b`. Returns `(blocks-rev st used cnt chg)`.
pub fn xa_air_ipa_rc_blks(blocks: Val, b: i64, nb: i64, cx: Val, st: Val, used: Val, cnt: i64, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![acc, st, used, cnt, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_ipa_rc_insts(insts, 0, insts.len(), blk, cx, vec![xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), None], None, st, used, cnt, None);
        xa_air_ipa_rc_blks(blocks, al_wrap((b + 1)), nb, cx, nth(1, r), nth(2, r), nth(3, r), (if al_truthy(&(nth(4, r))) { xa_append_fast(nth(0, r), acc) } else { cons(blk, acc) }), (if al_truthy(&(chg)) { chg } else { nth(4, r) }))
    }
}

/// True when a caller may have blocks split at call sites: no handler block and no catch, arena or `h.case` op.
pub fn xa_air_ipa_split_ok_p(blocks: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        true
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) {
        None
    } else if al_truthy(&(xa_air_ipa_region_insts_p(xa_air_blk_insts(al_vec_ref(blocks, b)), 0))) {
        None
    } else {
        xa_air_ipa_split_ok_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// True when an instruction of `insts` from `i` opens or closes a catch or arena region or is an `h.case`.
pub fn xa_air_ipa_region_insts_p(insts: Val, i: i64) -> Val {
    if (i >= insts.len()) {
        None
    } else if al_truthy(&({
        let op = (xa_air_inst_op(al_vec_ref(insts, i))).to_string();
        al_or(xa_air_sroa_bx_region_op_p(op), || (op == "h.case"))
    })) {
        true
    } else {
        xa_air_ipa_region_insts_p(insts, al_wrap((i + 1)))
    }
}

/// Adds every block name of `blocks` from `b` to the name set `used`.
pub fn xa_air_ipa_blk_names(blocks: Val, b: i64, nb: i64, used: Val) -> Val {
    if (b >= nb) {
        used
    } else {
        xa_air_ipa_blk_names(blocks, al_wrap((b + 1)), nb, map_put(used, xa_air_blk_name(al_vec_ref(blocks, b)), true))
    }
}

/// Applies return-value rewriting to the call sites of one `-O2` (`loop-opt`) caller.
pub fn xa_air_ipa_ret_caller(fn_: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_ipa_loop_opt_p(fn_)))) {
        cons(fn_, st)
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let vt = xa_air_fn_valtbl(fn_);
        let ccaps = {
            let c = xa_air_fn_caps(fn_);
            if numberp(c) {
                c
            } else {
                0
            }
        };
        let cx = vec![fn_, ccaps, blocks, nb, vt, xa_air_ipa_split_ok_p(blocks, 0, nb)];
        let used = xa_air_ipa_blk_names(blocks, 0, nb, (if mapp(vt) { vt } else { HashMap::new() }));
        let r = xa_air_ipa_rc_blks(blocks, 0, nb, cx, st, used, 0, None, None);
        if al_truthy(&(nth(4, r))) {
            cons(xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(reverse(nth(0, r)))), nth(1, r))
        } else {
            cons(fn_, nth(1, r))
        }
    }
}

/// True when a block of `blocks` from `b` is a `loop-header` (the caller is a loop).
pub fn xa_air_ipa_loop_fn_p(blocks: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "loop-header"))) {
        true
    } else {
        xa_air_ipa_loop_fn_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// One Pass B sweep over `fs` rewriting the callers whose loop-ness is `loops` (loops first, so the module clone
/// budget goes to the call sites that repeat). Returns `(funcs st changed)`.
pub fn xa_air_ipa_ret_sroa_loop(fs: Val, loops: Val, st: Val, acc: Val, chg: Val) -> Val {
    if fs.is_none() {
        vec![reverse(acc), st, chg]
    } else {
        let fn_ = head(fs);
        let blks = xa_air_fn_blocks(fn_);
        let r = if al_eq(loops, xa_air_ipa_loop_fn_p(blks, 0, blks.len())) {
            xa_air_ipa_ret_caller(fn_, st)
        } else {
            cons(fn_, st)
        };
        let nfn = head(r);
        xa_air_ipa_ret_sroa_loop(tail(fs), loops, tail(r), cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nfn, fn_))) }))
    }
}

/// True when some name of `ks` has a spec in `specs`.
pub fn xa_air_ipa_any_spec_p(ks: Val, specs: Val) -> Val {
    if ks.is_none() {
        None
    } else if pairp(specs.get(head(ks))) {
        true
    } else {
        xa_air_ipa_any_spec_p(tail(ks), specs)
    }
}

/// Pass B entry point: unboxes the returns of the callees of `-O2` (`loop-opt`) callers (module data kinds
/// `data-kinds` name the `f64` literals).
pub fn xa_air_ipa_ret_sroa(funcs: Val, data_kinds: Val) -> Val {
    let fm = xa_air_sroa_fn_map(funcs, HashMap::new());
    let lcs = xa_air_ipa_ret_locals(map_keys(xa_air_ipa_called_names(funcs, HashMap::new())), fm, data_kinds, HashMap::new(), HashMap::new());
    if (lcs.len() == 0) {
        funcs
    } else {
        let specs = xa_air_ipa_spec_fix(map_keys(lcs), lcs, HashMap::new(), fm, al_wrap((lcs.len() + 1)));
        if (!(al_truthy(&(xa_air_ipa_any_spec_p(map_keys(specs), specs))))) {
            funcs
        } else {
            let p1 = xa_air_ipa_ret_sroa_loop(funcs, true, vec![fm, specs, HashMap::new(), 0, 0, 0, None, lcs], None, None);
            let p2 = xa_air_ipa_ret_sroa_loop(nth(0, p1), None, nth(1, p1), None, None);
            let c1 = reverse(nth(6, nth(1, p2)));
            let st2 = xa_air_ipa_st_new_fns(nth(1, p2), None);
            let p3 = xa_air_ipa_ret_sroa_loop(c1, true, st2, None, None);
            let p4 = xa_air_ipa_ret_sroa_loop(nth(0, p3), None, nth(1, p3), None, None);
            if (al_truthy(&(nth(2, p1))) || al_truthy(&(nth(2, p2)))) {
                xa_append_fast(nth(0, p2), xa_append_fast(nth(0, p4), reverse(nth(6, nth(1, p4)))))
            } else {
                funcs
            }
        }
    }
}

/// Pass B state `st` with its list of new clones replaced by `fns`.
pub fn xa_air_ipa_st_new_fns(st: Val, fns: Val) -> Val {
    vec![nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), fns, nth(7, st)]
}

/// Operand `op` as a comparable immediate (a fixnum, symbol, `nil` or `t`), or nil.
pub fn xa_air_sroa_tt_imm(op: Val) -> Val {
    let tag = (if pairp(op) { head(op) } else { None });
    if al_eq(tag, sym("imm-i")) {
        if xa_air_sroa_imm_int(op).is_none() {
            None
        } else {
            op
        }
    } else if (al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t"))) {
        op
    } else {
        None
    }
}

/// Value of operand `op` during a thread walk: its binding in `env` (an operand, `(cst imm)` for a skipped `h.const`, or
/// 'true / 'false for a decided test), then the `h.const` immediate `cvm` records for a variable, else the operand.
pub fn xa_air_sroa_tt_val(op: Val, env: Val, cvm: Val) -> Val {
    let nm = xa_air_sroa_vname(op);
    let v0 = (if ((!nm.is_none()) && env.contains_key(nm)) { env.get(nm) } else { op });
    let v = (if (pairp(v0) && al_eq(head(v0), sym("cst"))) { nth(1, v0) } else { v0 });
    let vn = (if symbolp(v) { None } else { xa_air_sroa_vname(v) });
    if ((!vn.is_none()) && cvm.contains_key(vn)) {
        cvm.get(vn)
    } else {
        v
    }
}

/// Truth ('true / 'false) of `h.eq` on two walk values, decided like AIR-H constant folding (`xa-air-opt-h-eval-eq`:
/// symbols compare case-insensitively and `t` is the symbol `t`), or nil unless both are comparable immediates.
pub fn xa_air_sroa_tt_eq(a: Val, b: Val) -> Val {
    let ia = (if symbolp(a) { None } else { xa_air_sroa_tt_imm(a) });
    let ib = (if symbolp(b) { None } else { xa_air_sroa_tt_imm(b) });
    if (ia.is_none() || ib.is_none()) {
        None
    } else {
        let r = xa_air_opt_h_eval_eq(ia, ib, HashMap::new());
        if r.is_none() {
            None
        } else if al_truthy(&(tail(r))) {
            sym("true")
        } else {
            sym("false")
        }
    }
}

/// Walk environment after the constant and test instructions of a skipped block: constants bind `(cst imm)` (their
/// immediate for tests only: an edge argument never becomes an immediate, which a `val` parameter would read as a raw
/// word), decided tests their truth and undecided ones their own name. Returns nil at any other instruction (the walk
/// stops before such a block).
pub fn xa_air_sroa_tt_insts(insts: Val, i: Val, n: Val, env: Val, cvm: Val) -> Val {
    if (i >= n) {
        env
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let d = xa_air_sroa_dst1(ins);
        let args = xa_air_inst_args(ins);
        if (d.is_none() || (!pairp(args))) {
            None
        } else if (op == "h.const") {
            let c = xa_air_sroa_tt_imm(head(args));
            xa_air_sroa_tt_insts(insts, al_wrap((i + 1)), n, map_put(env, d, (if c.is_none() { vec![sym("var"), d] } else { vec![sym("cst"), c] })), cvm)
        } else if (((op == "h.eq") || (op == "h.ne")) && pairp(tail(args))) {
            let r = xa_air_sroa_tt_eq(xa_air_sroa_tt_val(nth(0, args), env, cvm), xa_air_sroa_tt_val(nth(1, args), env, cvm));
            xa_air_sroa_tt_insts(insts, al_wrap((i + 1)), n, map_put(env, d, (if r.is_none() { vec![sym("var"), d] } else { (if (op == "h.eq") { r } else { (if al_eq(r, sym("true")) { sym("false") } else { sym("true") }) }) })), cvm)
        } else {
            None
        }
    }
}

/// Edge arguments `args` under the walk environment (a decided test or a skipped constant stands for its own,
/// region-local, name, which the safety check then rejects).
pub fn xa_air_sroa_tt_args(args: Val, env: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let nm = xa_air_sroa_vname(a);
        let v = (if ((!nm.is_none()) && env.contains_key(nm)) { env.get(nm) } else { a });
        xa_air_sroa_tt_args(tail(args), env, cons((if (symbolp(v) || al_eq(head(v), sym("cst"))) { a } else { v }), acc))
    }
}

/// Successor edge `(name args decided)` of a skipped block's terminator under `env`: a `jump`, or the arm of a `br`
/// whose condition the walk decided. Nil for any other terminator or an undecided `br`.
pub fn xa_air_sroa_tt_next(term: Val, env: Val) -> Val {
    let op = xa_air_term_op(term).to_string();
    let args = xa_air_term_args(term);
    let c = if ((op == "br") && pairp(args)) {
        xa_air_sroa_tt_val(head(args), env, HashMap::new())
    } else {
        None
    };
    let e = (if (op == "jump") { head(args) } else { (if al_eq(c, sym("true")) { nth(1, args) } else { (if al_eq(c, sym("false")) { nth(2, args) } else { None }) }) });
    if al_eq(xa_air_v_op_tag(e), sym("blk-ref")) {
        vec![nth(1, e), xa_air_sroa_tt_args(nth(2, e), env, None), (!(op == "jump"))]
    } else {
        None
    }
}

/// Binds block parameters to the walk values of their edge arguments.
pub fn xa_air_sroa_tt_bind(ps: Val, args: Val, env: Val) -> Val {
    if (ps.is_none() || args.is_none()) {
        env
    } else {
        xa_air_sroa_tt_bind(tail(ps), tail(args), map_put(env, xa_air_v_param_name(head(ps)), head(args)))
    }
}

/// Follows the edge into block `name` carrying `args` (`cx` = `(blocks blkidx inc badt cvm)`). The first block (the
/// join) may have any number of predecessors; each later one is skipped only when the previous block is its sole
/// predecessor and it holds nothing but constants and tests. Returns `(target targs decided region)` for the first block
/// the walk cannot skip, or nil to abort (a loop header, a special block, an arity mismatch, a cycle, or too long a
/// chain). A loop header is never walked through: the retargeted edge would enter its loop below the header, leaving a
/// cycle without one.
pub fn xa_air_sroa_tt_walk(name: Val, args: Val, env: Val, cx: Val, steps: i64, decided: Val, region: Val) -> Val {
    let bi = (nth(1, cx)).get(name);
    let blk = (if bi.is_none() { None } else { al_vec_ref(nth(0, cx), bi) });
    let first = (region.len() == 0);
    if (blk.is_none() ||
        (nth(3, cx)).contains_key(name) ||
        region.contains_key(name) ||
        (steps <= 0) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "loop-header"))) ||
        (!(xa_list_len(xa_air_blk_params(blk)) == xa_list_len(args)))) {
        None
    } else {
        let single = (if al_truthy(&(first)) { first } else { (xa_list_len((nth(2, cx)).get(name)) == 1) });
        let insts = xa_air_blk_insts(blk);
        let env1 = xa_air_sroa_tt_bind(xa_air_blk_params(blk), args, env);
        let env2 = if al_truthy(&(single)) {
            xa_air_sroa_tt_insts(insts, 0, insts.len(), env1, nth(4, cx))
        } else {
            None
        };
        let nx = (if env2.is_none() { None } else { xa_air_sroa_tt_next(xa_air_blk_term(blk), env2) });
        if (!nx.is_none()) {
            xa_air_sroa_tt_walk(nth(0, nx), nth(1, nx), env2, cx, al_wrap((steps - 1)), (if al_truthy(&(decided)) { decided } else { nth(2, nx) }), map_put(region, name, true))
        } else if al_truthy(&(first)) {
            None
        } else {
            vec![name, args, decided, region]
        }
    }
}

/// Adds the parameters and destinations of the region blocks `names` to the set `s`.
pub fn xa_air_sroa_tt_defs(names: Val, cx: Val, s: Val) -> Val {
    if names.is_none() {
        s
    } else {
        let blk = al_vec_ref(nth(0, cx), (nth(1, cx)).get(head(names)));
        xa_air_sroa_tt_defs(tail(names), cx, xa_air_sroa_defs_insts(
            xa_air_blk_insts(blk),
            0,
            xa_air_blk_insts(blk).len(),
            xa_air_sroa_defs_dsts(xa_air_blk_params(blk), s)
        ))
    }
}

/// True when an operand of `ops` (block-reference arguments included) names a member of `rn`.
pub fn xa_air_sroa_tt_ops_use_p(ops: Val, rn: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if (al_eq(tag, sym("var")) && rn.contains_key(nth(1, op))) {
            true
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_tt_ops_use_p(xa_append_fast(nth(2, op), tail(ops)), rn)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_tt_ops_use_p(cons(nth(2, op), tail(ops)), rn)
        } else {
            xa_air_sroa_tt_ops_use_p(tail(ops), rn)
        }
    }
}

/// True when a `len-of` fact of `facts` names a member of `rn`.
pub fn xa_air_sroa_tt_facts_use_p(facts: Val, rn: Val) -> Val {
    if facts.is_none() {
        None
    } else if (pairp(head(facts)) && (head(head(facts)) == "len-of") && rn.contains_key(nth(1, head(facts)))) {
        true
    } else {
        xa_air_sroa_tt_facts_use_p(tail(facts), rn)
    }
}

/// True when an instruction of `insts` from `i` reads a member of `rn`.
pub fn xa_air_sroa_tt_insts_use_p(insts: Val, i: Val, n: Val, rn: Val) -> Val {
    if (i >= n) {
        None
    } else if (al_truthy(&(xa_air_sroa_tt_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), rn))) ||
        al_truthy(&(xa_air_sroa_tt_facts_use_p(xa_air_inst_facts(al_vec_ref(insts, i)), rn)))) {
        true
    } else {
        xa_air_sroa_tt_insts_use_p(insts, al_wrap((i + 1)), n, rn)
    }
}

/// True when the facts of a block parameter of `ps` name a member of `rn` (a `len-of` fact).
pub fn xa_air_sroa_tt_params_use_p(ps: Val, rn: Val) -> Val {
    if ps.is_none() {
        None
    } else if al_truthy(&(xa_air_sroa_tt_facts_use_p((if (pairp(tail(head(ps))) && pairp(tail(tail(head(ps))))) { nth(2, head(ps)) } else { None }), rn))) {
        true
    } else {
        xa_air_sroa_tt_params_use_p(tail(ps), rn)
    }
}

/// Worklist search from the thread target: true when a block reachable without entering the region reads a region
/// name in an instruction, a terminator or a parameter fact (the retargeted edge would bypass its definition).
pub fn xa_air_sroa_tt_unsafe_p(work: Val, cx: Val, region: Val, rn: Val, seen: Val) -> Val {
    if work.is_none() {
        None
    } else {
        let nm = head(work);
        let bi = (nth(1, cx)).get(nm);
        if (seen.contains_key(nm) || region.contains_key(nm) || bi.is_none()) {
            xa_air_sroa_tt_unsafe_p(tail(work), cx, region, rn, seen)
        } else {
            let blk = al_vec_ref(nth(0, cx), bi);
            let insts = xa_air_blk_insts(blk);
            if (al_truthy(&(xa_air_sroa_tt_insts_use_p(insts, 0, insts.len(), rn))) ||
                al_truthy(&(xa_air_sroa_tt_params_use_p(xa_air_blk_params(blk), rn))) ||
                al_truthy(&(xa_air_sroa_tt_ops_use_p(xa_air_term_args(xa_air_blk_term(blk)), rn)))) {
                true
            } else {
                xa_air_sroa_tt_unsafe_p(xa_append_fast(xa_air_sroa_succ_names(blk, HashMap::new()), tail(work)), cx, region, rn, map_put(seen, nm, true))
            }
        }
    }
}

/// Threaded replacement of the edge `e` leaving block `pname`, or nil: the walk must decide a branch, end at an
/// ordinary block other than `pname` that is not a loop header, pass it only values defined outside the region, and no
/// block it reaches without re-entering the region may read a region name.
pub fn xa_air_sroa_tt_edge(e: Val, pname: Val, cx: Val) -> Val {
    let w = if al_eq(xa_air_v_op_tag(e), sym("blk-ref")) {
        xa_air_sroa_tt_walk(nth(1, e), nth(2, e), HashMap::new(), cx, 12, None, HashMap::new())
    } else {
        None
    };
    if (w.is_none() ||
        (!(al_truthy(&(nth(2, w))))) ||
        (nth(0, w) == pname) ||
        (nth(3, w)).contains_key(pname)) {
        None
    } else {
        let tb = al_vec_ref(nth(0, cx), (nth(1, cx)).get(nth(0, w)));
        let rn = xa_air_sroa_tt_defs(map_keys(nth(3, w)), cx, HashMap::new());
        if (al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "loop-header"))) ||
            al_truthy(&(xa_air_sroa_tt_ops_use_p(nth(1, w), rn))) ||
            al_truthy(&(xa_air_sroa_tt_unsafe_p(vec![nth(0, w)], cx, nth(3, w), rn, HashMap::new())))) {
            None
        } else {
            vec![sym("blk-ref"), nth(0, w), nth(1, w)]
        }
    }
}

/// Terminator arguments `ops` with the first threadable block reference replaced. Returns `(ops . changed)`.
pub fn xa_air_sroa_tt_term_ops(ops: Val, pname: Val, cx: Val, acc: Val) -> Val {
    if ops.is_none() {
        cons(reverse(acc), None)
    } else {
        let ne = xa_air_sroa_tt_edge(head(ops), pname, cx);
        if ne.is_none() {
            xa_air_sroa_tt_term_ops(tail(ops), pname, cx, cons(head(ops), acc))
        } else {
            cons(xa_append_fast(reverse(acc), cons(ne, tail(ops))), true)
        }
    }
}

/// Blocks with the first threadable `jump` / `br` edge (from block `b`) retargeted, or nil when no edge threads.
pub fn xa_air_sroa_tt_scan(blocks: Val, b: i64, nb: i64, cx: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let op = xa_air_term_op(term).to_string();
        let r = if ((op == "jump") || (op == "br")) {
            xa_air_sroa_tt_term_ops(xa_air_term_args(term), xa_air_blk_name(blk), cx, None)
        } else {
            None
        };
        if (r.is_none() || (!al_truthy(&(tail(r))))) {
            xa_air_sroa_tt_scan(blocks, al_wrap((b + 1)), nb, cx)
        } else {
            xa_air_opt_h_merge_blks(
                blocks,
                0,
                nb,
                map_put(HashMap::new(), b, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_mk_term(op, head(r), xa_air_term_src(term), xa_air_term_attrs(term)),
                    xa_air_blk_attrs(blk)
                )),
                None
            )
        }
    }
}

/// Threads up to `fuel` edges, one per round over a freshly indexed CFG. Returns the new blocks, or nil if none threads.
pub fn xa_air_sroa_tt_loop(blocks: Val, nb: i64, blkidx: Val, cvm: Val, fuel: i64, chg: Val) -> Val {
    if (fuel <= 0) {
        if al_truthy(&(chg)) {
            blocks
        } else {
            None
        }
    } else {
        let cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, HashMap::new(), HashMap::new());
        let r = xa_air_sroa_tt_scan(blocks, 0, nb, vec![blocks, blkidx, head(cfg), tail(cfg), cvm]);
        if r.is_none() {
            if al_truthy(&(chg)) {
                blocks
            } else {
                None
            }
        } else {
            xa_air_sroa_tt_loop(r, nb, blkidx, cvm, al_wrap((fuel - 1)), true)
        }
    }
}

/// Constant-tag jump threading of a handler-free function of at most 600 blocks (`fn` itself when nothing threads).
pub fn xa_air_sroa_tt_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((nb < 3) || (nb > 600) || al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb)))) {
        fn_
    } else {
        let r = xa_air_sroa_tt_loop(blocks, nb, xa_air_sroa_blkidx(blocks, 0, nb, HashMap::new()), xa_air_sroa_cv_scan(blocks, 0, nb, HashMap::new()), 8, None);
        if r.is_none() {
            fn_
        } else {
            xa_air_opt_rebuild_fn(fn_, r)
        }
    }
}

/// Adds, for each fact-free parameter of `ps` whose argument is a variable, `param -> argument` to `subst` and its index
/// to the dropped list of block `bname` in `drop`. Returns `(subst . drop)`.
pub fn xa_air_sroa_f1_params(ps: Val, args: Val, j: i64, bname: Val, acc: Val) -> Val {
    if (ps.is_none() || args.is_none()) {
        acc
    } else {
        let p = head(ps);
        let a = head(args);
        let ok = (
            (if (pairp(tail(p)) && pairp(tail(tail(p)))) { nth(2, p) } else { None }).is_none() &&
            ((!xa_air_sroa_vname(a).is_none()) && (!(xa_air_sroa_vname(a) == xa_air_v_param_name(p))))
        );
        xa_air_sroa_f1_params(tail(ps), tail(args), al_wrap((j + 1)), bname, if al_truthy(&(ok)) {
            cons(
                map_put(head(acc), xa_air_v_param_name(p), a),
                map_put(tail(acc), bname, cons(j, tail(acc).get(bname)))
            )
        } else {
            acc
        })
    }
}

/// Folding plan of blocks `b`.. with exactly one incoming terminator edge (`inc` maps a block to its incoming argument
/// lists; entry, handler and instruction-target blocks excluded). Returns `(subst . drop)`.
pub fn xa_air_sroa_f1_plan(blocks: Val, b: i64, nb: i64, inc: Val, badt: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let nm = xa_air_blk_name(blk);
        let es = inc.get(nm);
        xa_air_sroa_f1_plan(blocks, al_wrap((b + 1)), nb, inc, badt, if (xa_air_blk_params(blk).is_none() ||
                badt.contains_key(nm) ||
                (!pairp(es)) ||
                (!tail(es).is_none())) {
            acc
        } else {
            xa_air_sroa_f1_params(xa_air_blk_params(blk), head(es), 0, nm, acc)
        })
    }
}

/// Final operand of the substitution chain from `op` (at most `fuel` steps), or nil when the chain does not end within
/// them (a cycle).
pub fn xa_air_sroa_f1_final(op: Val, subst: Val, fuel: i64) -> Val {
    let nm = xa_air_sroa_vname(op);
    let rep = (if nm.is_none() { None } else { subst.get(nm) });
    if rep.is_none() {
        op
    } else if (fuel <= 0) {
        None
    } else {
        xa_air_sroa_f1_final(rep, subst, al_wrap((fuel - 1)))
    }
}

/// `subst` with every chain of `keys` resolved to its final operand, or nil when one does not end. Flattening first
/// keeps the rewrite independent of `xa-air-sroa-resolve`'s fixed step bound, which a longer chain of folded
/// single-predecessor parameters would exceed and leave a dropped parameter in use.
pub fn xa_air_sroa_f1_flatten(keys: Val, subst: Val, out: Val) -> Val {
    if keys.is_none() {
        out
    } else {
        let fin = xa_air_sroa_f1_final(subst.get(head(keys)), subst, subst.len());
        if fin.is_none() {
            None
        } else {
            xa_air_sroa_f1_flatten(tail(keys), subst, map_put(out, head(keys), fin))
        }
    }
}

/// Replaces the fact-free parameters of every single-predecessor block by the arguments of its incoming edge (`fn`
/// itself when none folds, or when a substitution chain is cyclic: unreachable blocks are pruned first, so none is).
pub fn xa_air_sroa_f1_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, HashMap::new(), HashMap::new());
    let pl = xa_air_sroa_f1_plan(blocks, 1, nb, head(cfg), tail(cfg), cons(HashMap::new(), HashMap::new()));
    let flat = if (head(pl).len() == 0) {
        None
    } else {
        xa_air_sroa_f1_flatten(map_keys(head(pl)), head(pl), HashMap::new())
    };
    if flat.is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(
            fn_,
            xa_air_sroa_rw_blocks(
                blocks,
                0,
                nb,
                xa_air_sroa_blkidx(blocks, 0, nb, HashMap::new()),
                HashMap::new(),
                vec![HashMap::new(), flat, HashMap::new(), tail(pl), HashMap::new(), None],
                None
            )
        )
    }
}

/// Parameter folding, constant folding and pruning, repeated (at most `fuel` more times) while one of them changes
/// the function: a dispatch whose tag a fold made constant then loses its dead arm and its join a predecessor.
pub fn xa_air_sroa_tt_settle(fn_: Val, fuel: i64) -> Val {
    let f1 = xa_air_sroa_f1_fn(fn_);
    let cf = xa_air_opt_h_cfold(f1);
    let pr = xa_air_opt_prune_unreachable(cf);
    if ((fuel <= 0) || (al_eq(f1, fn_) && al_eq(cf, f1) && al_eq(pr, cf))) {
        pr
    } else {
        xa_air_sroa_tt_settle(pr, al_wrap((fuel - 1)))
    }
}

/// Constant-tag threading of `fn` followed by the settle loop, or `fn` itself when nothing threads.
pub fn xa_air_sroa_tt_clean(fn_: Val) -> Val {
    let t1 = xa_air_sroa_tt_fn(fn_);
    if al_eq(t1, fn_) {
        fn_
    } else {
        xa_air_sroa_tt_settle(xa_air_opt_prune_unreachable(t1), 4)
    }
}

/// Self-test fixture functions, part 1: an `f64` pair returner, its tailcall forwarder and their callers (unboxed
/// `(f64 f64)` lanes), and a raw-f64-struct constructor read field by field (unboxed fields, no allocation left).
pub fn xa_air_ipa_ret_st_src_a() -> Val {
    let lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
    concat("  (func rmv_loop ((a f64) (b f64)) -> (val val)\n", lo, "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n", "      (ret bx by)))\n", "  (func rmv_fwd ((a f64) (b f64)) -> (val val)\n", lo, "    (block entry ((a f64) (b f64))\n      (tailcall (sym rmv_loop) a b)))\n", "  (func use_rmv ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_fwd) a b) (attr mv-exact t))\n", "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n", "  (func rv2_loop ((a f64) (b f64)) -> (val)\n", lo, "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fmul x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (s val) (h.const (sym __struct_v2)))\n      (= (p ptr) (l.alloc (i 32) (i 8312)))\n", "      (l.store (type val) p (i 8) s)\n      (l.store (type f64) p (i 16) x)\n      (l.store (type f64) p (i 24) y)\n", "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n", "  (func use_rv2 ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= (r val) (call (sym rv2_loop) a b))\n", "      (= (x f64) (l.load (type f64) r (i 11)))\n      (= (y f64) (l.load (type f64) r (i 19)))\n", "      (= (z f64) (l.fadd x y))\n      (ret z)))\n")
}

/// Self-test fixture functions, part 2: a `Result`-shaped returner (`Ok` tag 7 with a fresh `f64` box, `Err` tag 8 with
/// a symbol) read by a caller (a `(val val f64)` clone and a tag dispatch at the call site), the same returner whose
/// record escapes (kept), and a join of two such records dispatched on their constant tags (threaded: no box left).
pub fn xa_air_ipa_ret_st_src_b() -> Val {
    let lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
    concat("  (func rres_loop ((a f64) (n i64)) -> (val)\n", lo, "    (block entry ((a f64) (n i64))\n      (jump lp a n))\n", "    (block lp ((x f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (= (ng b1) (l.lt k1 (i 0)))\n      (br ng er lp2))\n", "    (block lp2 ()\n      (jump lp x k1))\n", "    (block er ()\n      (= (te val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n", "      (= (e val) (h.vec.new te m))\n      (ret e))\n", "    (block dn ()\n      (= (to val) (h.const (i 7)))\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n", "      (= (o val) (h.vec.new to bx))\n      (ret o)))\n", "  (func use_rres ((a f64)) -> (val)\n", lo, "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n", "      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n      (ret pv)))\n", "  (func use_rres_esc ((a f64)) -> (val)\n", lo, "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n      (ret r)))\n", "  (func tt_join ((a f64) (f b1)) -> (f64)\n", lo, "    (block entry ((a f64) (f b1))\n      (br f ok er))\n", "    (block ok ()\n      (= (t1 val) (h.const (i 7)))\n      (= (bx val) (h.f64.box a) (facts (kind f64)))\n", "      (= (r1 val) (h.vec.new t1 bx))\n      (jump j r1))\n", "    (block er ()\n      (= (t2 val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n", "      (= (r2 val) (h.vec.new t2 m))\n      (jump j r2))\n", "    (block j ((r val))\n      (= (i0 val) (h.const (i 0)))\n      (= (tg val) (h.vec.ref r i0))\n      (jump d tg))\n", "    (block d ((g val))\n      (= (k7 val) (h.const (i 7)))\n      (= (c b1) (h.eq g k7))\n      (br c hit miss))\n", "    (block hit ()\n      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n", "      (= (u f64) (h.f64.unbox pv))\n      (ret u))\n", "    (block miss ()\n      (= (w f64) (l.fadd a a))\n      (ret w))))\n")
}

/// Self-test fixture functions, part 3: a loop whose back edge passes the constant its header dispatches on (never
/// threaded past the header), a dispatch whose target block carries a `len-of` fact on a join parameter (never
/// threaded), and an `f64` pair returner declared without the trap effect (its clone unboxes, so it gains it).
pub fn xa_air_ipa_ret_st_src_c() -> Val {
    let lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
    concat("  (func tt_work ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val))\n      (ret x)))\n", "  (func tt_hdr ((k val) (tag val)) -> (val)\n", lo, "    (block entry ((k val) (tag val))\n      (jump hd k tag))\n", "    (block hd ((a val) (tv val))\n      (attrs loop-header)\n      (= (g val) (h.const (sym go)))\n", "      (= (c b1) (h.eq tv g))\n      (br c th el))\n", "    (block th ()\n      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym tt_work) z))\n", "      (= (n val) (h.const (i 999)))\n      (= (d b1) (h.eq r n))\n      (br d dn bk))\n", "    (block dn ()\n      (ret r))\n", "    (block bk ()\n      (= (o val) (h.const (i 1)))\n      (= (g2 val) (h.const (sym go)))\n      (jump hd o g2))\n", "    (block el ()\n      (= (q val) (h.const (i 0)))\n      (ret q)))\n", "  (func tt_lenf ((x val) (c b1)) -> (val)\n", lo, "    (block entry ((x val) (c b1))\n      (br c pa pb))\n", "    (block pa ()\n      (= (k7 val) (h.const (i 7)))\n      (jump jn k7 x))\n", "    (block pb ()\n      (= (k8 val) (h.const (i 8)))\n      (jump jn k8 x))\n", "    (block jn ((tv val) (v val))\n      (= (s7 val) (h.const (i 7)))\n      (= (e b1) (h.eq tv s7))\n", "      (br e (tg x) (ot x)))\n", "    (block tg ((w val ((len-of v))))\n      (ret w))\n", "    (block ot ((u val))\n      (ret u)))\n", "  (func rmv_nt ((a f64) (b f64)) -> (val val)\n    (attrs (effects read write alloc move hp div) loop-opt)\n", "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n", "      (ret bx by)))\n", "  (func use_rmv_nt ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_nt) a b) (attr mv-exact t))\n", "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n")
}

/// Blocks `c<k>`..`c<n>` of the chain fixture, each passing its parameter to the next and the last returning it.
pub fn xa_air_ipa_ret_st_chain_blks(k: i64, n: i64, acc: Val) -> Val {
    if (k > n) {
        acc
    } else {
        let ks = k.to_string();
        let hdr = concat("    (block c", concat(ks, concat(" ((p", concat(ks, " val))\n"))));
        let term = if (k == n) {
            concat("      (ret p", concat(ks, ")))\n"))
        } else {
            concat("      (jump c", concat((al_wrap((k + 1))).to_string(), concat(" p", concat(ks, "))\n"))))
        };
        xa_air_ipa_ret_st_chain_blks(al_wrap((k + 1)), n, concat(acc, concat(hdr, term)))
    }
}

/// Self-test fixture: `f1_chain`, a chain of `n` single-predecessor blocks each forwarding one parameter, longer than
/// the step bound of `xa-air-sroa-resolve`, so folding them must flatten the substitution first.
pub fn xa_air_ipa_ret_st_chain_src(n: i64) -> Val {
    concat("  (func f1_chain ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", concat("    (block entry ((x val))\n      (jump c1 x))\n", xa_air_ipa_ret_st_chain_blks(1, n, "")))
}

/// First block-reference target of the terminator of block `bname` in `fn`, or nil.
pub fn xa_air_ipa_ret_st_target(fn_: Val, bname: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let bi = (xa_air_sroa_blkidx(blocks, 0, blocks.len(), HashMap::new())).get(bname);
    let ops = (if bi.is_none() { None } else { xa_air_term_args(xa_air_blk_term(al_vec_ref(blocks, bi))) });
    let ref_ = xa_air_ipa_ret_st_first_ref(ops);
    if ref_.is_none() {
        None
    } else {
        nth(1, ref_)
    }
}

/// First block reference among the terminator operands `ops`, or nil.
pub fn xa_air_ipa_ret_st_first_ref(ops: Val) -> Val {
    if ops.is_none() {
        None
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) {
        head(ops)
    } else {
        xa_air_ipa_ret_st_first_ref(tail(ops))
    }
}

/// Operand returned by the last block of `fn`.
pub fn xa_air_ipa_ret_st_last_ret(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    head(xa_air_term_args(xa_air_blk_term(al_vec_ref(blocks, al_wrap((blocks.len() - 1))))))
}

/// Second half of the return-slot self-test: a 75-block parameter chain folds to the entry parameter and verifies,
/// threading never passes a loop header or a `len-of` parameter fact naming a skipped value, and a clone that unboxes
/// declares the trap effect. Returns the failing check names consed onto `acc`.
pub fn xa_air_ipa_ret_selftest_b(acc: Val) -> Val {
    let pr = xa_air_parse_str(concat("(air-module st_ipa_ret_b\n", concat(xa_air_ipa_ret_st_src_c(), concat(xa_air_ipa_ret_st_chain_src(75), ")\n"))));
    if al_truthy(&(xa_air_err_p(pr))) {
        cons(concat("ipa-ret-b-parse: ", tail(pr).to_string()), acc)
    } else {
        let m0 = tail(pr);
        let ch = xa_air_sroa_f1_fn(xa_air_opt_licm_st_find_fn(m0, "f1_chain"));
        let hd = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(m0, "tt_hdr"));
        let lf = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(m0, "tt_lenf"));
        let f1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(m0), HashMap::new());
        let nt = xa_air_ipa_ret_st_clone(f1, "rmv_nt");
        let v0 = xa_air_verify_mod(m0);
        let v1 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(m0, vec![xa_air_opt_licm_st_find_fn(m0, "tt_work"), ch, hd, lf]));
        let v2 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(m0, f1));
        xa_append_fast(
            xa_air_opt_licm_st_fails(
                vec![
                    xa_air_opt_licm_st_check((!head(v0).is_none()), "ipa-ret-b-fixture-verify"),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_last_ret(ch) == vec![sym("var"), "x"]),
                        "ipa-ret-f1-chain75-flattened"
                    ),
                    xa_air_opt_licm_st_check((!head(v1).is_none()), "ipa-ret-f1-thread-verify"),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_target(hd, "bk") == "hd"),
                        "ipa-ret-thread-keeps-loop-header"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_target(lf, "pa") == "jn"),
                        "ipa-ret-thread-param-fact-use"
                    ),
                    xa_air_opt_licm_st_check(
                        ((!nt.is_none()) && (!((xa_air_fn_effects(nt) & xa_air_eff_bit("trap")) == 0))),
                        "ipa-ret-clone-trap-effect"
                    ),
                    xa_air_opt_licm_st_check((!head(v2).is_none()), "ipa-ret-b-out-verify")
                ],
                None
            ),
            acc
        )
    }
}

/// Module `m0` with its functions replaced by `fs`.
pub fn xa_air_ipa_ret_st_mod(m0: Val, fs: Val) -> Val {
    xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), fs, xa_air_mod_attrs(m0))
}

/// First Pass B clone in `fns` whose `ipa-owner` is `owner`, or nil.
pub fn xa_air_ipa_ret_st_clone(fns: Val, owner: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_v_get_attr(xa_air_fn_attrs(head(fns)), "ipa-owner") == cons(true, owner)) {
        head(fns)
    } else {
        xa_air_ipa_ret_st_clone(tail(fns), owner)
    }
}

/// Return types of the first function of `fns` whose `ipa-owner` attribute is `owner` (a Pass B clone), or nil.
pub fn xa_air_ipa_ret_st_rets(fns: Val, owner: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_v_get_attr(xa_air_fn_attrs(head(fns)), "ipa-owner") == cons(true, owner)) {
        xa_air_fn_rets(head(fns))
    } else {
        xa_air_ipa_ret_st_rets(tail(fns), owner)
    }
}

/// Runs the return-slot self-test: Pass B over the fixtures (clone lane types, rewritten and kept call sites), SROA
/// after it (no allocation left in the readers), the threading pipeline on the merged dispatch, and the AIR verifier on
/// every result. Returns nil on success or a list of failing check names.
pub fn xa_air_ipa_ret_selftest() -> Val {
    let pr = xa_air_parse_str(concat("(air-module st_ipa_ret\n", concat(xa_air_ipa_ret_st_src_a(), xa_air_ipa_ret_st_src_b())));
    if al_truthy(&(xa_air_err_p(pr))) {
        vec![concat("ipa-ret-parse: ", tail(pr).to_string())]
    } else {
        let m0 = tail(pr);
        let f1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(m0), HashMap::new());
        let f2 = xa_air_sroa_st_map(f1, None);
        let mb = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f1, xa_air_mod_attrs(m0));
        let m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f2, xa_air_mod_attrs(m0));
        let tj = xa_air_opt_h_fn_dk(xa_air_opt_licm_st_find_fn(m0, "tt_join"), HashMap::new());
        let mt = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), vec![tj], xa_air_mod_attrs(m0));
        let v0 = xa_air_verify_mod(m0);
        let v1 = xa_air_verify_mod(m);
        let v2 = xa_air_verify_mod(mt);
        xa_air_opt_licm_st_fails(
            vec![
                xa_air_opt_licm_st_check((!head(v0).is_none()), "ipa-ret-fixture-verify"),
                xa_air_opt_licm_st_check((!head(v1).is_none()), "ipa-ret-out-verify"),
                xa_air_opt_licm_st_check(
                    (xa_air_ipa_ret_st_rets(f1, "rmv_loop") == vec!["f64", "f64"]),
                    "ipa-ret-mv-f64-lanes"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_ipa_ret_st_rets(f1, "rmv_fwd") == vec!["f64", "f64"]),
                    "ipa-ret-mv-forwarder"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(m, "use_rmv", "call") == 1) &&
                        (xa_air_sroa_st_n(m, "use_rmv", "h.f64.box") == 0)
                    ),
                    "ipa-ret-mv-caller-unboxed"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_ipa_ret_st_rets(f1, "rv2_loop") == vec!["f64", "f64"]),
                    "ipa-ret-raw-f64-lanes"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "use_rv2", "l.alloc") == 0),
                    "ipa-ret-raw-f64-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_ipa_ret_st_rets(f1, "rres_loop") == vec!["val", "val", "f64"]),
                    "ipa-ret-mix-lanes"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(mb, "use_rres", "h.vec.new") == 2) &&
                        (xa_air_sroa_st_n(mb, "use_rres", "h.eq") == 1)
                    ),
                    "ipa-ret-mix-tag-dispatch"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "use_rres", "h.vec.new") == 0),
                    "ipa-ret-mix-record-gone"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(mb, "use_rres_esc", "h.vec.new") == 0) &&
                        al_eq(xa_air_opt_licm_st_find_fn(mb, "use_rres_esc"), xa_air_opt_licm_st_find_fn(m0, "use_rres_esc"))
                    ),
                    "ipa-ret-mix-escape-not-rewritten"
                ),
                xa_air_opt_licm_st_check((!head(v2).is_none()), "ipa-ret-thread-verify"),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(mt, "tt_join", "h.f64.box") == 0) &&
                        (xa_air_sroa_st_n(mt, "tt_join", "h.vec.new") == 0)
                    ),
                    "ipa-ret-thread-box-gone"
                )
            ],
            xa_air_ipa_ret_selftest_b(None)
        )
    }
}

