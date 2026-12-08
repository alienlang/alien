// [Alien pure view (rust) | 136 fns, 0 structs | 0 effectful]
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

/// True when `fn` carries the `-O2` `loop-opt` attribute.
pub fn xa_air_ipa_loop_opt_p(fn_: Val) -> Val {
    xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt")
}

/// True when any block of `blocks` from `b` carries a `handler` attribute.
pub fn xa_air_ipa_has_handler_p(blocks: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) {
        true
    } else {
        xa_air_ipa_has_handler_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// True when `fn` is eligible as an IPA callee within `max-insts` total instructions.
pub fn xa_air_ipa_callee_ok_p(fn_: Val, max_insts: i64) -> Val {
    if (fn_.is_none() || al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_)))) {
        None
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let nb = blks.len();
        (
            (nb > 0) &&
            (
                (xa_list_len(xa_air_blk_params(blks[0])) == xa_list_len(xa_air_fn_params(fn_))) &&
                (
                    (!(al_truthy(&(xa_air_ipa_has_handler_p(blks, 0, nb))))) &&
                    (xa_air_opt_h_inline_count_insts_blks(blks, 0, nb, 0) <= max_insts)
                )
            )
        )
    }
}

/// True when a `call` instruction has no attributes or facts blocking IPA specialization.
pub fn xa_air_ipa_call_ok_p(ins: Val, vt: Val) -> Val {
    let attrs = xa_air_inst_attrs(ins);
    let facts = xa_air_inst_facts(ins);
    (
        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "noinline"))))) &&
        (
            (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "ret-guard"))))) &&
            (
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cap"))))) &&
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "caps"))))) &&
                    (
                        (!(al_truthy(&(xa_air_v_has_fact_p(facts, "unique"))))) &&
                        (
                            (!(al_truthy(&(xa_air_v_has_fact_p(facts, "consuming"))))) &&
                            (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))))
                        )
                    )
                )
            )
        )
    )
}

/// Returns the originating source function name of `fn`, preserving any existing `ipa-owner` attribute.
pub fn xa_air_ipa_origin_name(fn_: Val) -> Val {
    let a = xa_air_v_get_attr(xa_air_fn_attrs(fn_), "ipa-owner");
    if (pairp(a) && stringp(tail(a))) {
        tail(a)
    } else {
        xa_air_fn_name(fn_)
    }
}

/// Strips `entry`, `ffi-export`, and `ipa-owner` attributes from `attrs` for a specialized clone.
pub fn xa_air_ipa_strip_clone_attrs(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else if al_truthy(&({
        let a = head(attrs);
        if (a == "entry") {
            true
        } else {
            if (a == "ffi-export") {
                true
            } else {
                if pairp(a) {
                    {
                        let k = head(a).to_string();
                        ((k == "entry") || ((k == "ffi-export") || (k == "ipa-owner")))
                    }
                } else {
                    None
                }
            }
        }
    })) {
        xa_air_ipa_strip_clone_attrs(tail(attrs), acc)
    } else {
        xa_air_ipa_strip_clone_attrs(tail(attrs), cons(head(attrs), acc))
    }
}

/// Builds clone function attributes from `attrs`, `caller-attrs`, and originating source name `own`:
/// strips `entry`/`ffi-export`, copies `loop-opt`/`no-loop-vec`/`acr-preempt` from `caller-attrs`, and attaches `ipa-owner`.
pub fn xa_air_ipa_clone_attrs(attrs: Val, caller_attrs: Val, own: Val) -> Val {
    let base = xa_air_ipa_strip_clone_attrs(attrs, None);
    let a1 = if al_truthy(&(xa_air_opt_licm_tag_p(base, "loop-opt"))) {
        base
    } else {
        cons("loop-opt", base)
    };
    let a2 = if (al_truthy(&(xa_air_opt_licm_tag_p(caller_attrs, "no-loop-vec"))) &&
            (!(al_truthy(&(xa_air_opt_licm_tag_p(a1, "no-loop-vec")))))) {
        cons("no-loop-vec", a1)
    } else {
        a1
    };
    let a3 = if (al_truthy(&(xa_air_opt_licm_tag_p(caller_attrs, "acr-preempt"))) &&
            (!(al_truthy(&(xa_air_opt_licm_tag_p(a2, "acr-preempt")))))) {
        cons("acr-preempt", a2)
    } else {
        a2
    };
    cons(vec![sym("ipa-owner"), own], a3)
}

/// Drops any `(bmask ...)` attribute from `attrs` (argument positions change when HOF calls are specialized).
pub fn xa_air_ipa_drop_bmask(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else if (pairp(head(attrs)) && (head(head(attrs)).to_string() == "bmask")) {
        xa_air_ipa_drop_bmask(tail(attrs), acc)
    } else {
        xa_air_ipa_drop_bmask(tail(attrs), cons(head(attrs), acc))
    }
}

/// Allocates a fresh ASCII-safe module-private function name `__ipa_<pfx>_<id>` not in `fm`.
pub fn xa_air_ipa_fresh_name(pfx: Val, id: i64, fm: Val) -> Val {
    let cand = concat("__ipa_", concat(pfx, concat("_", id.to_string())));
    if fm.contains_key(cand) {
        xa_air_ipa_fresh_name(pfx, al_wrap((id + 1)), fm)
    } else {
        cons(cand, al_wrap((id + 1)))
    }
}

/// True when every operand of `ops` has type `val` in `vt` and carries neither `unique` nor `consuming`.
pub fn xa_air_ipa_val_caps_ok_p(ops: Val, vt: Val) -> Val {
    if ops.is_none() {
        true
    } else if (!(al_eq(xa_air_v_op_tag(head(ops)), sym("var")))) {
        None
    } else {
        let nm = xa_air_v_op_arg1(head(ops));
        let ty = xa_air_v_op_type(head(ops), vt);
        let fs = xa_air_v_val_facts(nm, vt);
        if ((!ty.is_none()) &&
            (ty.to_string() == "val") &&
            (!(al_truthy(&(xa_air_v_has_fact_p(fs, "unique"))))) &&
            (!(al_truthy(&(xa_air_v_has_fact_p(fs, "consuming")))))) {
            xa_air_ipa_val_caps_ok_p(tail(ops), vt)
        } else {
            None
        }
    }
}

/// True when every operand of `ops` has type `val` in `vt`.
pub fn xa_air_ipa_ops_all_val_p(ops: Val, vt: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let ty = xa_air_v_op_type(head(ops), vt);
        if ((!ty.is_none()) && (ty.to_string() == "val")) {
            xa_air_ipa_ops_all_val_p(tail(ops), vt)
        } else {
            None
        }
    }
}

/// True when any operand of `ops` references a variable in `vset` (recursing into blk-ref/sw-arm).
pub fn xa_air_ipa_ops_ref_p(ops: Val, vset: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            if vset.contains_key(nth(1, op)) {
                true
            } else {
                xa_air_ipa_ops_ref_p(tail(ops), vset)
            }
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_ipa_ops_ref_p(xa_append_fast(nth(2, op), tail(ops)), vset)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_ipa_ops_ref_p(cons(nth(2, op), tail(ops)), vset)
        } else {
            xa_air_ipa_ops_ref_p(tail(ops), vset)
        }
    }
}

/// True when any operand of `ops` except index `skip` references a variable in `vset`.
pub fn xa_air_ipa_ops_ref_except_p(ops: Val, i: i64, skip: i64, vset: Val) -> Val {
    if ops.is_none() {
        None
    } else if (i == skip) {
        xa_air_ipa_ops_ref_except_p(tail(ops), al_wrap((i + 1)), skip, vset)
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) &&
        vset.contains_key(xa_air_v_op_arg1(head(ops)))) {
        true
    } else {
        xa_air_ipa_ops_ref_except_p(tail(ops), al_wrap((i + 1)), skip, vset)
    }
}

/// Builds a list of `n` copies of `v`.
pub fn xa_air_ipa_repeat(n: i64, v: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_air_ipa_repeat(al_wrap((n - 1)), v, cons(v, acc))
    }
}

/// Gets the integer count for `k` in map `m`, defaulting to 0.
pub fn xa_air_ipa_get_cnt(m: Val, k: Val) -> Val {
    let v = m.get(k);
    if v.is_none() {
        0
    } else {
        v
    }
}

/// Resolves `opnd` to a known local `h.clo.new` closure `(lam-name lam-fn caps k)` in `caller`, or nil.
pub fn xa_air_ipa_clo_origin(opnd: Val, caller: Val, fm: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let vt = xa_air_fn_valtbl(caller);
        let ve = vt.get(xa_air_v_op_arg1(opnd));
        if (ve.is_none() || (!(nth(5, ve) == "h.clo.new"))) {
            None
        } else {
            let ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(caller), nth(3, ve))), nth(4, ve));
            let args = xa_air_inst_args(ins);
            let lname = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
                xa_air_v_op_arg1(head(args)).to_string()
            } else {
                None
            };
            let lfn = (if lname.is_none() { None } else { fm.get(lname) });
            let caps = (if pairp(args) { tail(args) } else { None });
            let nc = xa_list_len(caps);
            if (lfn.is_none() ||
                (nc > 4) ||
                (!al_truthy(&(xa_air_sroa_lam_ok_p(lfn)))) ||
                (!(al_truthy(&(xa_air_ipa_val_caps_ok_p(caps, vt)))))) {
                None
            } else {
                let lblks = xa_air_fn_blocks(lfn);
                let lnb = lblks.len();
                let ok = if (nc == 0) {
                    ((xa_air_sroa_self_scan(lblks, 0, lnb, HashMap::new())).len() == 0)
                } else {
                    (!(al_truthy(&(xa_air_opt_h_inline_entry_has_pred_p(lblks, 0, lnb, xa_air_fn_blkidx(lfn))))))
                };
                if al_truthy(&(ok)) {
                    vec![lname, lfn, caps, nc]
                } else {
                    None
                }
            }
        }
    }
}

/// Records incoming block-reference argument lists for each target block name into `inc`.
pub fn xa_air_ipa_add_inc_ops(ops: Val, inc: Val) -> Val {
    if ops.is_none() {
        inc
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            let bn = nth(1, op);
            xa_air_ipa_add_inc_ops(tail(ops), map_put(inc, bn, cons(nth(2, op), inc.get(bn))))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_ipa_add_inc_ops(cons(nth(2, op), tail(ops)), inc)
        } else {
            xa_air_ipa_add_inc_ops(tail(ops), inc)
        }
    }
}

/// Collects all incoming edge argument lists per block name across `blocks`.
pub fn xa_air_ipa_collect_inc(blocks: Val, b: i64, nb: i64, inc: Val) -> Val {
    if (b >= nb) {
        inc
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, b));
        xa_air_ipa_collect_inc(blocks, al_wrap((b + 1)), nb, (if term.is_none() { inc } else { xa_air_ipa_add_inc_ops(xa_air_term_args(term), inc) }))
    }
}

/// True when every incoming edge list in `edges` passes a variable in `aset` at index `pos`.
pub fn xa_air_ipa_edges_all_in_p(edges: Val, pos: i64, aset: Val) -> Val {
    if edges.is_none() {
        true
    } else {
        let a = nth(pos, head(edges));
        if ((!a.is_none()) &&
            al_eq(xa_air_v_op_tag(a), sym("var")) &&
            aset.contains_key(xa_air_v_op_arg1(a))) {
            xa_air_ipa_edges_all_in_p(tail(edges), pos, aset)
        } else {
            None
        }
    }
}

/// Seeds candidate alias set with `root` and every non-entry block parameter of type `val`.
pub fn xa_air_ipa_seed_bp(params: Val, j: i64, bname: Val, pinfo: Val, aset: Val) -> Val {
    if params.is_none() {
        cons(pinfo, aset)
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p).to_string();
        if (ty == "val") {
            xa_air_ipa_seed_bp(tail(params), al_wrap((j + 1)), bname, map_put(pinfo, nm, cons(bname, j)), map_put(aset, nm, true))
        } else {
            xa_air_ipa_seed_bp(tail(params), al_wrap((j + 1)), bname, pinfo, aset)
        }
    }
}

/// Seeds candidate alias block parameters across blocks `1..nb-1`.
pub fn xa_air_ipa_seed_blks(blocks: Val, b: i64, nb: i64, pinfo: Val, aset: Val) -> Val {
    if (b >= nb) {
        cons(pinfo, aset)
    } else {
        let blk = al_vec_ref(blocks, b);
        let r = xa_air_ipa_seed_bp(xa_air_blk_params(blk), 0, xa_air_blk_name(blk), pinfo, aset);
        xa_air_ipa_seed_blks(blocks, al_wrap((b + 1)), nb, head(r), tail(r))
    }
}

/// Prunes one round of candidate block parameters whose incoming edges are not all in `aset`.
pub fn xa_air_ipa_prune_bp(ks: Val, pinfo: Val, inc: Val, aset: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(aset, chg)
    } else {
        let nm = head(ks);
        let pj = pinfo.get(nm);
        let edges = inc.get(head(pj));
        let ok = (if pairp(edges) { xa_air_ipa_edges_all_in_p(edges, tail(pj), aset) } else { None });
        if al_truthy(&(ok)) {
            xa_air_ipa_prune_bp(tail(ks), pinfo, inc, aset, chg)
        } else {
            xa_air_ipa_prune_bp(tail(ks), pinfo, inc, map_del(aset, nm), true)
        }
    }
}

/// Greatest-fixed-point computation of block-parameter aliases of entry parameter `root`.
pub fn xa_air_ipa_alias_gfp(pinfo: Val, inc: Val, aset: Val, fuel: i64) -> Val {
    if (fuel <= 0) {
        aset
    } else {
        let r = xa_air_ipa_prune_bp(map_keys(pinfo), pinfo, inc, aset, None);
        if al_truthy(&(tail(r))) {
            xa_air_ipa_alias_gfp(pinfo, inc, head(r), al_wrap((fuel - 1)))
        } else {
            head(r)
        }
    }
}

/// Computes the alias set of entry parameter `idx` in `hof`, or nil if entry back-edges break it.
pub fn xa_air_ipa_hof_aliases(hof: Val, idx: i64) -> Val {
    let blocks = xa_air_fn_blocks(hof);
    let nb = blocks.len();
    let e = blocks[0];
    let p = nth(idx, xa_air_blk_params(e));
    if (p.is_none() || (!(xa_air_v_param_type(p).to_string() == "val"))) {
        None
    } else {
        let root = xa_air_v_param_name(p);
        let inc = xa_air_ipa_collect_inc(blocks, 0, nb, HashMap::new());
        let sd = xa_air_ipa_seed_blks(blocks, 1, nb, HashMap::new(), map_put(HashMap::new(), root, true));
        let aset = xa_air_ipa_alias_gfp(head(sd), inc, tail(sd), al_wrap((head(sd).len() + 2)));
        let e_edges = inc.get(xa_air_blk_name(e));
        if (e_edges.is_none() || al_truthy(&(xa_air_ipa_edges_all_in_p(e_edges, idx, aset)))) {
            aset
        } else {
            None
        }
    }
}

/// Classifies one instruction's uses of `aset` inside `hof`; returns updated `sites` or nil on escape.
pub fn xa_air_ipa_hof_cls_inst(ins: Val, key: Val, hof_name: Val, hof_params: Val, hof_rets: Val, idx: i64, larity: i64, vt: Val, aset: Val, sites: Val) -> Val {
    let args = xa_air_inst_args(ins);
    if (!(al_truthy(&(xa_air_ipa_ops_ref_p(args, aset))))) {
        sites
    } else {
        let op = xa_air_inst_op(ins).to_string();
        let dsts = xa_air_inst_dsts(ins);
        if ((op == "call.clo") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
            aset.contains_key(xa_air_v_op_arg1(head(args))) &&
            (!(al_truthy(&(xa_air_ipa_ops_ref_p(tail(args), aset))))) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (xa_air_v_dst_type(head(dsts)).to_string() == "val") &&
            al_truthy(&(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(ins)))) &&
            (xa_list_len(tail(args)) == larity) &&
            al_truthy(&(xa_air_ipa_ops_all_val_p(tail(args), vt)))) {
            map_put(sites, key, sym("clo"))
        } else if ((op == "call.rt") &&
            pairp(args) &&
            pairp(tail(args)) &&
            (xa_air_v_callee_name(args) == "rt_b_funcall") &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            aset.contains_key(xa_air_v_op_arg1(nth(1, args))) &&
            (!(al_truthy(&(xa_air_ipa_ops_ref_p(tail(tail(args)), aset))))) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (xa_air_v_dst_type(head(dsts)).to_string() == "val") &&
            al_truthy(&(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(ins)))) &&
            (xa_list_len(tail(tail(args))) == larity) &&
            al_truthy(&(xa_air_ipa_ops_all_val_p(tail(tail(args)), vt)))) {
            map_put(sites, key, sym("fc"))
        } else if ((op == "call") &&
            pairp(args) &&
            (xa_air_v_callee_name(args) == hof_name) &&
            al_truthy(&(xa_air_ipa_call_ok_p(ins, vt))) &&
            al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), hof_params, vt))) &&
            al_truthy(&(xa_air_opt_h_inline_dsts_match_p(dsts, hof_rets))) &&
            al_truthy(&({
                let a = nth(idx, tail(args));
                (
                    (!a.is_none()) &&
                    (al_eq(xa_air_v_op_tag(a), sym("var")) && aset.contains_key(xa_air_v_op_arg1(a)))
                )
            })) &&
            (!(al_truthy(&(xa_air_ipa_ops_ref_except_p(tail(args), 0, idx, aset)))))) {
            map_put(sites, key, sym("self"))
        } else {
            None
        }
    }
}

/// Classifies all instructions of block `b` inside `hof`.
pub fn xa_air_ipa_hof_cls_insts(insts: Val, i: i64, n: i64, b: i64, hof_name: Val, hof_params: Val, hof_rets: Val, idx: i64, larity: i64, vt: Val, aset: Val, sites: Val) -> Val {
    if sites.is_none() {
        None
    } else if (i >= n) {
        sites
    } else {
        let ns = xa_air_ipa_hof_cls_inst(al_vec_ref(insts, i), xa_air_sroa_key(b, i), hof_name, hof_params, hof_rets, idx, larity, vt, aset, sites);
        xa_air_ipa_hof_cls_insts(insts, al_wrap((i + 1)), n, b, hof_name, hof_params, hof_rets, idx, larity, vt, aset, ns)
    }
}

/// Checks that every edge argument in `bargs` that belongs to `aset` lands on a target param in `aset`.
pub fn xa_air_ipa_hof_edge_ok_p(bargs: Val, tparams: Val, aset: Val) -> Val {
    if (bargs.is_none() && tparams.is_none()) {
        true
    } else if (bargs.is_none() || tparams.is_none()) {
        None
    } else {
        let a = head(bargs);
        let tp = head(tparams);
        if (al_eq(xa_air_v_op_tag(a), sym("var")) &&
            aset.contains_key(xa_air_v_op_arg1(a)) &&
            (!aset.contains_key(xa_air_v_param_name(tp)))) {
            None
        } else {
            xa_air_ipa_hof_edge_ok_p(tail(bargs), tail(tparams), aset)
        }
    }
}

/// Checks all `blk-ref` targets of a jump/br/switch terminator for `aset` escapes.
pub fn xa_air_ipa_hof_branch_ok_p(ops: Val, blocks: Val, blkidx: Val, aset: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            if aset.contains_key(nth(1, op)) {
                None
            } else {
                xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)
            }
        } else if al_eq(tag, sym("blk-ref")) {
            let bi = blkidx.get(nth(1, op));
            if (bi.is_none() ||
                (!(al_truthy(&(xa_air_ipa_hof_edge_ok_p(nth(2, op), xa_air_blk_params(al_vec_ref(blocks, bi)), aset)))))) {
                None
            } else {
                xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)
            }
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_ipa_hof_branch_ok_p(cons(nth(2, op), tail(ops)), blocks, blkidx, aset)
        } else {
            xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)
        }
    }
}

/// Classifies one block's terminator for `aset`; returns updated `tsites` or nil on escape.
pub fn xa_air_ipa_hof_cls_term(term: Val, b: i64, blocks: Val, blkidx: Val, hof_name: Val, hof_params: Val, hof_rets: Val, idx: i64, larity: i64, vt: Val, aset: Val, tsites: Val) -> Val {
    if term.is_none() {
        tsites
    } else {
        let args = xa_air_term_args(term);
        if (!(al_truthy(&(xa_air_ipa_ops_ref_p(args, aset))))) {
            tsites
        } else {
            let op = xa_air_term_op(term).to_string();
            if ((op == "jump") || (op == "br") || (op == "switch")) {
                if al_truthy(&(xa_air_ipa_hof_branch_ok_p(args, blocks, blkidx, aset))) {
                    tsites
                } else {
                    None
                }
            } else if ((op == "tailcall.clo") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
                aset.contains_key(xa_air_v_op_arg1(head(args))) &&
                (!(al_truthy(&(xa_air_ipa_ops_ref_p(tail(args), aset))))) &&
                (hof_rets == vec!["val"]) &&
                al_truthy(&(xa_air_sroa_clo_attrs_ok(xa_air_term_attrs(term)))) &&
                (xa_list_len(tail(args)) == larity) &&
                al_truthy(&(xa_air_ipa_ops_all_val_p(tail(args), vt)))) {
                map_put(tsites, b, sym("tail-clo"))
            } else if ((op == "tailcall") &&
                pairp(args) &&
                (xa_air_v_callee_name(args) == hof_name) &&
                xa_air_term_attrs(term).is_none() &&
                al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), hof_params, vt))) &&
                al_truthy(&({
                    let a = nth(idx, tail(args));
                    (
                        (!a.is_none()) &&
                        (al_eq(xa_air_v_op_tag(a), sym("var")) && aset.contains_key(xa_air_v_op_arg1(a)))
                    )
                })) &&
                (!(al_truthy(&(xa_air_ipa_ops_ref_except_p(tail(args), 0, idx, aset)))))) {
                map_put(tsites, b, sym("tail-self"))
            } else {
                None
            }
        }
    }
}

/// True when `sites` or `tsites` contains at least one actual closure invocation (`clo`/`fc`/`tail-clo`).
pub fn xa_air_ipa_has_invoke_p(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(&({
        let v = m.get(head(ks));
        (al_eq(v, sym("clo")) || (al_eq(v, sym("fc")) || al_eq(v, sym("tail-clo"))))
    })) {
        true
    } else {
        xa_air_ipa_has_invoke_p(tail(ks), m)
    }
}

/// Walks all blocks of `hof` classifying uses of `aset`; returns `(aset sites tsites)` or nil.
pub fn xa_air_ipa_hof_scan_blks(blocks: Val, b: i64, nb: i64, blkidx: Val, hof_name: Val, hof_params: Val, hof_rets: Val, idx: i64, larity: i64, vt: Val, aset: Val, sites: Val, tsites: Val) -> Val {
    if (b >= nb) {
        if (al_truthy(&(xa_air_ipa_has_invoke_p(map_keys(sites), sites))) ||
            al_truthy(&(xa_air_ipa_has_invoke_p(map_keys(tsites), tsites)))) {
            vec![aset, sites, tsites]
        } else {
            None
        }
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let s1 = xa_air_ipa_hof_cls_insts(insts, 0, insts.len(), b, hof_name, hof_params, hof_rets, idx, larity, vt, aset, sites);
        if s1.is_none() {
            None
        } else {
            let t1 = xa_air_ipa_hof_cls_term(xa_air_blk_term(blk), b, blocks, blkidx, hof_name, hof_params, hof_rets, idx, larity, vt, aset, tsites);
            if t1.is_none() {
                None
            } else {
                xa_air_ipa_hof_scan_blks(blocks, al_wrap((b + 1)), nb, blkidx, hof_name, hof_params, hof_rets, idx, larity, vt, aset, s1, t1)
            }
        }
    }
}

/// Analyzes whether `hof` can be specialized for parameter `idx` with a lambda of arity `larity`.
pub fn xa_air_ipa_hof_analyze(hof: Val, idx: i64, larity: i64) -> Val {
    let aset = xa_air_ipa_hof_aliases(hof, idx);
    if aset.is_none() {
        None
    } else {
        let blocks = xa_air_fn_blocks(hof);
        xa_air_ipa_hof_scan_blks(blocks, 0, blocks.len(), xa_air_fn_blkidx(hof), xa_air_fn_name(hof), xa_air_fn_params(hof), xa_air_fn_rets(hof), idx, larity, xa_air_fn_valtbl(hof), aset, HashMap::new(), HashMap::new())
    }
}

/// Drops parameters whose names belong to `aset` from `params`.
pub fn xa_air_ipa_drop_alias_params(params: Val, aset: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let p = head(params);
        xa_air_ipa_drop_alias_params(tail(params), aset, (if aset.contains_key(xa_air_v_param_name(p)) { acc } else { cons(p, acc) }))
    }
}

/// Drops edge arguments corresponding to target block parameters in `aset`.
pub fn xa_air_ipa_drop_alias_args(bargs: Val, tparams: Val, aset: Val, acc: Val) -> Val {
    if (bargs.is_none() || tparams.is_none()) {
        reverse(acc)
    } else {
        xa_air_ipa_drop_alias_args(tail(bargs), tail(tparams), aset, if aset.contains_key(xa_air_v_param_name(head(tparams))) {
            acc
        } else {
            cons(head(bargs), acc)
        })
    }
}

/// Rewrites one `blk-ref` operand for a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
pub fn xa_air_ipa_hof_rw_blk_ref(op: Val, blocks: Val, blkidx: Val, entry_name: Val, cap_vars: Val, aset: Val) -> Val {
    let bn = nth(1, op);
    let bi = blkidx.get(bn);
    let tparams = xa_air_blk_params(al_vec_ref(blocks, bi));
    let kept = xa_air_ipa_drop_alias_args(nth(2, op), tparams, aset, None);
    let nargs = (if (bn == entry_name) { xa_append_fast(cap_vars, kept) } else { kept });
    vec![sym("blk-ref"), bn, nargs]
}

/// Rewrites `blk-ref` / `sw-arm` operands in a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
pub fn xa_air_ipa_hof_rw_term_ops(ops: Val, blocks: Val, blkidx: Val, entry_name: Val, cap_vars: Val, aset: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons(xa_air_ipa_hof_rw_blk_ref(op, blocks, blkidx, entry_name, cap_vars, aset), acc))
        } else if al_eq(tag, sym("sw-arm")) {
            let tgt = nth(2, op);
            let nr = if (pairp(tgt) && al_eq(head(tgt), sym("blk-ref"))) {
                xa_air_ipa_hof_rw_blk_ref(tgt, blocks, blkidx, entry_name, cap_vars, aset)
            } else {
                tgt
            };
            xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons(vec![sym("sw-arm"), nth(1, op), nr], acc))
        } else {
            xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons(op, acc))
        }
    }
}

/// Rewrites one block's instructions for a specialized HOF clone.
pub fn xa_air_ipa_hof_rw_insts(insts: Val, i: i64, n: i64, b: i64, sites: Val, lam_tgt: Val, new_name: Val, cap_vars: Val, idx: i64, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let s = sites.get(xa_air_sroa_key(b, i));
        let args = xa_air_inst_args(ins);
        let nins = (if al_eq(s, sym("clo")) { xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons(vec![sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(args))),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            None
        ) } else { (if al_eq(s, sym("fc")) { xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons(vec![sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(tail(args)))),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            None
        ) } else { (if al_eq(s, sym("self")) { xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons(
                vec![sym("imm-sym"), new_name],
                xa_append_fast(cap_vars, xa_air_sroa_drop_nth(tail(args), idx, None))
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_ipa_drop_bmask(xa_air_inst_attrs(ins), None)
        ) } else { ins }) }) });
        xa_air_ipa_hof_rw_insts(insts, al_wrap((i + 1)), n, b, sites, lam_tgt, new_name, cap_vars, idx, cons(nins, acc))
    }
}

/// Rewrites all blocks of `hof` into its specialized clone body.
pub fn xa_air_ipa_hof_rw_blks(blocks: Val, b: i64, nb: i64, blkidx: Val, entry_name: Val, pre: Val, cap_vars: Val, idx: i64, lam_tgt: Val, new_name: Val, aset: Val, sites: Val, tsites: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ninsts = xa_air_ipa_hof_rw_insts(insts, 0, insts.len(), b, sites, lam_tgt, new_name, cap_vars, idx, None);
        let bparams0 = xa_air_ipa_drop_alias_params(xa_air_blk_params(blk), aset, None);
        let nbparams = (if (b == 0) { xa_append_fast(pre, bparams0) } else { bparams0 });
        let t0 = xa_air_blk_term(blk);
        let ts = tsites.get(b);
        let nterm = (if al_eq(ts, sym("tail-clo")) { xa_air_mk_term(
            "tailcall",
            cons(vec![sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(xa_air_term_args(t0)))),
            xa_air_term_src(t0),
            None
        ) } else { (if al_eq(ts, sym("tail-self")) { xa_air_mk_term(
            "tailcall",
            cons(
                vec![sym("imm-sym"), new_name],
                xa_append_fast(cap_vars, xa_air_sroa_drop_nth(tail(xa_air_term_args(t0)), idx, None))
            ),
            xa_air_term_src(t0),
            None
        ) } else { (if t0.is_none() { t0 } else { xa_air_mk_term(
            xa_air_term_op(t0),
            xa_air_ipa_hof_rw_term_ops(xa_air_term_args(t0), blocks, blkidx, entry_name, cap_vars, aset, None),
            xa_air_term_src(t0),
            xa_air_term_attrs(t0)
        ) }) }) });
        xa_air_ipa_hof_rw_blks(blocks, al_wrap((b + 1)), nb, blkidx, entry_name, pre, cap_vars, idx, lam_tgt, new_name, aset, sites, tsites, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nbparams,
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Clones `hof` specialized for parameter `idx` -> direct calls to `lam-tgt` with `ncaps` leading capture params.
pub fn xa_air_ipa_hof_clone(hof: Val, idx: i64, new_name: Val, lam_tgt: Val, ncaps: i64, an: Val, caller_attrs: Val) -> Val {
    let blocks = xa_air_fn_blocks(hof);
    let nb = blocks.len();
    let blkidx = xa_air_fn_blkidx(hof);
    let entry_name = xa_air_blk_name(blocks[0]);
    let pre = xa_air_sroa_cap_params(
        ncaps,
        0,
        xa_air_sroa_defnames(blocks, 0, nb, HashMap::new()),
        HashMap::new(),
        None
    );
    let cap_vars = xa_air_sroa_param_vars(pre, None);
    let nblks = xa_air_ipa_hof_rw_blks(blocks, 0, nb, blkidx, entry_name, pre, cap_vars, idx, lam_tgt, new_name, nth(0, an), nth(1, an), nth(2, an), None);
    let nparams = xa_append_fast(pre, xa_air_sroa_drop_nth(xa_air_fn_params(hof), idx, None));
    let nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(hof), caller_attrs, xa_air_ipa_origin_name(hof));
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            nparams,
            xa_air_fn_rets(hof),
            xa_air_fn_effects(hof),
            xa_air_fn_caps(hof),
            nblks,
            HashMap::new(),
            None,
            HashMap::new(),
            nattrs
        ),
        nblks
    )
}

/// Finds the first argument index `idx` of `cargs` backed by a known local closure whose HOF parameter is specializable.
/// Returns `(idx lam-name lam-fn caps nc an)` or nil.
pub fn xa_air_ipa_pick_hof_arg(cargs: Val, idx: i64, caller: Val, hof: Val, fm: Val) -> Val {
    if cargs.is_none() {
        None
    } else {
        let orig = xa_air_ipa_clo_origin(head(cargs), caller, fm);
        if orig.is_none() {
            xa_air_ipa_pick_hof_arg(tail(cargs), al_wrap((idx + 1)), caller, hof, fm)
        } else {
            let lfn = nth(1, orig);
            let hcaps = {
                let c = xa_air_fn_caps(hof);
                if numberp(c) {
                    c
                } else {
                    0
                }
            };
            let lcaps = {
                let c = xa_air_fn_caps(lfn);
                if numberp(c) {
                    c
                } else {
                    0
                }
            };
            let an = if al_truthy(&(xa_air_cap_allowed_p(lcaps, hcaps))) {
                xa_air_ipa_hof_analyze(hof, idx, xa_list_len(xa_air_fn_params(lfn)))
            } else {
                None
            };
            if (!an.is_none()) {
                vec![idx, nth(0, orig), lfn, nth(2, orig), nth(3, orig), an]
            } else {
                xa_air_ipa_pick_hof_arg(tail(cargs), al_wrap((idx + 1)), caller, hof, fm)
            }
        }
    }
}

/// Obtains or builds the unpacked lambda target for `(lam-name lfn nc)` in HOF pass state `st`.
/// State `st` is `(fm lam-cache hof-cache per-cnt tot-cnt next-id new-fns)`. Returns `(tgt-name . st2)` or nil.
pub fn xa_air_ipa_get_lam_tgt(lname: Val, lfn: Val, nc: i64, caller_attrs: Val, st: Val) -> Val {
    if (nc == 0) {
        cons(lname, st)
    } else {
        let lcache = nth(1, st);
        let lkey = concat(lname, concat(":", nc.to_string()));
        let hit = lcache.get(lkey);
        if (!hit.is_none()) {
            cons(hit, st)
        } else {
            let fr = xa_air_ipa_fresh_name("lam", nth(5, st), nth(0, st));
            let enm = head(fr);
            let nid = tail(fr);
            let ef0 = xa_air_sroa_env_fn(lfn, nc, enm);
            if ef0.is_none() {
                None
            } else {
                let ef = xa_air_mk_fn(
                    xa_air_fn_name(ef0),
                    xa_air_fn_params(ef0),
                    xa_air_fn_rets(ef0),
                    xa_air_fn_effects(ef0),
                    xa_air_fn_caps(ef0),
                    xa_air_fn_blocks(ef0),
                    xa_air_fn_valtbl(ef0),
                    xa_air_fn_valord(ef0),
                    xa_air_fn_blkidx(ef0),
                    xa_air_ipa_clone_attrs(xa_air_fn_attrs(ef0), caller_attrs, xa_air_ipa_origin_name(lfn))
                );
                let st2 = vec![
                    map_put(nth(0, st), enm, ef),
                    map_put(lcache, lkey, enm),
                    nth(2, st),
                    nth(3, st),
                    nth(4, st),
                    nid,
                    cons(ef, nth(6, st))
                ];
                cons(enm, st2)
            }
        }
    }
}

/// Obtains or builds the specialized HOF clone for `(hof idx lname lfn nc an)` within clone budgets (<=4/callee, <=24/mod).
/// Returns `(spec-name . st2)` or nil. The cache key `<idx>:<nc>:<len hname>:<hname><lname>` is injective (decimal
/// integers, length-prefixed `hname`), so no function-name text can make two specializations share one clone.
pub fn xa_air_ipa_get_hof_spec(hof: Val, idx: i64, lname: Val, lfn: Val, nc: i64, an: Val, caller_attrs: Val, st: Val) -> Val {
    let hname = xa_air_fn_name(hof);
    let hcache = nth(2, st);
    let hkey = concat(idx.to_string(), concat(":", concat(nc.to_string(), concat(":", concat(hname.len().to_string(), concat(":", concat(hname, lname)))))));
    let hit = hcache.get(hkey);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let pc = xa_air_ipa_get_cnt(nth(3, st), hname);
        let tc = nth(4, st);
        if ((pc >= 4) || (tc >= 24)) {
            None
        } else {
            let lr = xa_air_ipa_get_lam_tgt(lname, lfn, nc, caller_attrs, st);
            if lr.is_none() {
                None
            } else {
                let ltgt = head(lr);
                let st1 = tail(lr);
                let fr = xa_air_ipa_fresh_name("hof", nth(5, st1), nth(0, st1));
                let snm = head(fr);
                let nid = tail(fr);
                let sfn = xa_air_ipa_hof_clone(hof, idx, snm, ltgt, nc, an, caller_attrs);
                let st2 = vec![
                    map_put(nth(0, st1), snm, sfn),
                    nth(1, st1),
                    map_put(nth(2, st1), hkey, snm),
                    map_put(nth(3, st1), hname, al_wrap((pc + 1))),
                    al_wrap((tc + 1)),
                    nid,
                    cons(sfn, nth(6, st1))
                ];
                cons(snm, st2)
            }
        }
    }
}

/// Attempts to specialize one `call` instruction in `caller`; returns `(new-inst st2 changed)`.
pub fn xa_air_ipa_hof_rw_call(ins: Val, caller: Val, caller_caps: Val, st: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let vt = xa_air_fn_valtbl(caller);
    if (!((op == "call") &&
        pairp(args) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
        al_truthy(&(xa_air_ipa_call_ok_p(ins, vt))))) {
        vec![ins, st, None]
    } else {
        let hname = xa_air_v_op_arg1(head(args)).to_string();
        let hof = (if (hname == xa_air_fn_name(caller)) { None } else { (nth(0, st)).get(hname) });
        if (hof.is_none() ||
            (!(al_truthy(&(xa_air_ipa_callee_ok_p(hof, 180))))) ||
            (!(al_truthy(&(xa_air_cap_allowed_p(
                {
                    let c = xa_air_fn_caps(hof);
                    if numberp(c) {
                        c
                    } else {
                        0
                    }
                },
                caller_caps
            ))))) ||
            (!(al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hof), vt))))) ||
            (!(al_truthy(&(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(ins), xa_air_fn_rets(hof))))))) {
            vec![ins, st, None]
        } else {
            let pick = xa_air_ipa_pick_hof_arg(tail(args), 0, caller, hof, nth(0, st));
            if pick.is_none() {
                vec![ins, st, None]
            } else {
                let sr = xa_air_ipa_get_hof_spec(hof, nth(0, pick), nth(1, pick), nth(2, pick), nth(4, pick), nth(5, pick), xa_air_fn_attrs(caller), st);
                if sr.is_none() {
                    vec![ins, st, None]
                } else {
                    let snm = head(sr);
                    let nargs = cons(
                        vec![sym("imm-sym"), snm],
                        xa_append_fast(nth(3, pick), xa_air_sroa_drop_nth(tail(args), nth(0, pick), None))
                    );
                    let nins = xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        "call",
                        nargs,
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        xa_air_ipa_drop_bmask(xa_air_inst_attrs(ins), None)
                    );
                    vec![nins, tail(sr), true]
                }
            }
        }
    }
}

/// Attempts to specialize one `tailcall` terminator in `caller`; returns `(new-term st2 changed)`.
pub fn xa_air_ipa_hof_rw_tail(term: Val, caller: Val, caller_caps: Val, st: Val) -> Val {
    if (term.is_none() ||
        (!(xa_air_term_op(term).to_string() == "tailcall")) ||
        (!xa_air_term_attrs(term).is_none())) {
        vec![term, st, None]
    } else {
        let args = xa_air_term_args(term);
        let vt = xa_air_fn_valtbl(caller);
        if (!(pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))) {
            vec![term, st, None]
        } else {
            let hname = xa_air_v_op_arg1(head(args)).to_string();
            let hof = (if (hname == xa_air_fn_name(caller)) { None } else { (nth(0, st)).get(hname) });
            if (hof.is_none() ||
                (!(al_truthy(&(xa_air_ipa_callee_ok_p(hof, 180))))) ||
                (!(al_truthy(&(xa_air_cap_allowed_p(
                    {
                        let c = xa_air_fn_caps(hof);
                        if numberp(c) {
                            c
                        } else {
                            0
                        }
                    },
                    caller_caps
                ))))) ||
                (!(al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hof), vt))))) ||
                (!(xa_air_fn_rets(hof) == xa_air_fn_rets(caller)))) {
                vec![term, st, None]
            } else {
                let pick = xa_air_ipa_pick_hof_arg(tail(args), 0, caller, hof, nth(0, st));
                if pick.is_none() {
                    vec![term, st, None]
                } else {
                    let sr = xa_air_ipa_get_hof_spec(hof, nth(0, pick), nth(1, pick), nth(2, pick), nth(4, pick), nth(5, pick), xa_air_fn_attrs(caller), st);
                    if sr.is_none() {
                        vec![term, st, None]
                    } else {
                        let snm = head(sr);
                        let nargs = cons(
                            vec![sym("imm-sym"), snm],
                            xa_append_fast(nth(3, pick), xa_air_sroa_drop_nth(tail(args), nth(0, pick), None))
                        );
                        let nterm = xa_air_mk_term("tailcall", nargs, xa_air_term_src(term), None);
                        vec![nterm, tail(sr), true]
                    }
                }
            }
        }
    }
}

/// Rewrites instructions of one caller block for HOF specialization.
pub fn xa_air_ipa_hof_caller_insts(insts: Val, i: i64, n: i64, caller: Val, caller_caps: Val, st: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), st, chg]
    } else {
        let r = xa_air_ipa_hof_rw_call(al_vec_ref(insts, i), caller, caller_caps, st);
        xa_air_ipa_hof_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, nth(1, r), cons(nth(0, r), acc), (if al_truthy(&(chg)) { chg } else { nth(2, r) }))
    }
}

/// Rewrites all blocks of `caller` for HOF specialization.
pub fn xa_air_ipa_hof_caller_blks(blocks: Val, b: i64, nb: i64, caller: Val, caller_caps: Val, st: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), st, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_ipa_hof_caller_insts(insts, 0, insts.len(), caller, caller_caps, st, None, None);
        let tr = xa_air_ipa_hof_rw_tail(xa_air_blk_term(blk), caller, caller_caps, nth(1, ir));
        let bchg = al_or(nth(2, ir), || nth(2, tr));
        let nblk = if al_truthy(&(bchg)) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nth(0, tr),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_ipa_hof_caller_blks(blocks, al_wrap((b + 1)), nb, caller, caller_caps, nth(1, tr), cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Drops unused `h.clo.new` instructions in one block after HOF specialization.
pub fn xa_air_ipa_drop_dead_clo_insts(insts: Val, i: i64, n: i64, uses: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), chg)
    } else {
        let ins = al_vec_ref(insts, i);
        let d0 = xa_air_sroa_dst1(ins);
        let dead = (
            (!d0.is_none()) &&
            ((xa_air_inst_op(ins).to_string() == "h.clo.new") && (!uses.contains_key(d0)))
        );
        xa_air_ipa_drop_dead_clo_insts(insts, al_wrap((i + 1)), n, uses, (if al_truthy(&(dead)) { acc } else { cons(ins, acc) }), (if al_truthy(&(chg)) { chg } else { dead }))
    }
}

/// Drops unused `h.clo.new` instructions across all blocks of a rewritten caller.
pub fn xa_air_ipa_drop_dead_clo_blks(blocks: Val, b: i64, nb: i64, uses: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        if al_truthy(&(chg)) {
            xa_air_list_to_vec(reverse(acc))
        } else {
            blocks
        }
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_ipa_drop_dead_clo_insts(insts, 0, insts.len(), uses, None, None);
        let nblk = if al_truthy(&(tail(r))) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_ipa_drop_dead_clo_blks(blocks, al_wrap((b + 1)), nb, uses, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// True when `fn` is a synthetic one-shot top-level init function (`__air_top_init` or `__air_top_init_<N>`).
pub fn xa_air_ipa_top_init_p(fn_: Val) -> Val {
    let nm = xa_air_fn_name(fn_);
    let n = nm.len();
    if (nm == "__air_top_init") {
        true
    } else {
        (if (n > 15) { string_eq_at(nm, 0, "__air_top_init_") } else { None })
    }
}

/// True when a block of `blocks` from `b` makes a closure (`h.clo.new`): every HOF specialization needs a known local
/// closure argument (xa-air-ipa-clo-origin), so a caller without one is skipped before any call site is screened.
pub fn xa_air_ipa_blks_clo_new_p(blocks: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_ipa_insts_clo_new_p(insts, 0, insts.len())
    })) {
        true
    } else {
        xa_air_ipa_blks_clo_new_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// True when an instruction of `insts` from `i` is an `h.clo.new`.
pub fn xa_air_ipa_insts_clo_new_p(insts: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else if ((xa_air_inst_op(al_vec_ref(insts, i))).to_string() == "h.clo.new") {
        true
    } else {
        xa_air_ipa_insts_clo_new_p(insts, al_wrap((i + 1)), n)
    }
}

/// Specializes HOF call sites inside one `-O2` (`loop-opt`) caller function, skipping one-shot `__air_top_init`.
pub fn xa_air_ipa_hof_caller(fn_: Val, st: Val) -> Val {
    if ((!al_truthy(&(xa_air_ipa_loop_opt_p(fn_)))) ||
        al_truthy(&(xa_air_ipa_top_init_p(fn_))) ||
        (!(al_truthy(&(xa_air_ipa_blks_clo_new_p(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len())))))) {
        cons(fn_, st)
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let ccaps = {
            let c = xa_air_fn_caps(fn_);
            if numberp(c) {
                c
            } else {
                0
            }
        };
        let r = xa_air_ipa_hof_caller_blks(blocks, 0, nb, fn_, ccaps, st, None, None);
        if (!(al_truthy(&(nth(2, r))))) {
            cons(fn_, nth(1, r))
        } else {
            let b1 = nth(0, r);
            let uses = xa_air_opt_count_uses_blks(b1, 0, nb, HashMap::new());
            let b2 = xa_air_ipa_drop_dead_clo_blks(b1, 0, nb, uses, None, None);
            cons(xa_air_opt_rebuild_fn(fn_, b2), nth(1, r))
        }
    }
}

/// Iterates Pass A across all module functions, returning `(funcs . final-st)`.
pub fn xa_air_ipa_spec_hof_loop(fs: Val, orig: Val, st: Val, acc: Val, chg: Val) -> Val {
    if fs.is_none() {
        if (!al_truthy(&(chg))) {
            cons(orig, st)
        } else {
            cons(xa_append_fast(reverse(acc), reverse(nth(6, st))), st)
        }
    } else {
        let fn_ = head(fs);
        let r = xa_air_ipa_hof_caller(fn_, st);
        let nfn = head(r);
        xa_air_ipa_spec_hof_loop(tail(fs), orig, tail(r), cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nfn, fn_))) }))
    }
}

/// Pass A entry point: specializes HOF call sites in `-O2` (`loop-opt`) callers (up to 2 rounds, <= 24 HOF clones total).
pub fn xa_air_ipa_spec_hof(funcs: Val, data_kinds: Val) -> Val {
    let fm = xa_air_sroa_fn_map(funcs, HashMap::new());
    let st = vec![fm, HashMap::new(), HashMap::new(), HashMap::new(), 0, 0, None];
    let p1 = xa_air_ipa_spec_hof_loop(funcs, funcs, st, None, None);
    let r1 = head(p1);
    let st1 = tail(p1);
    if al_eq(r1, funcs) {
        funcs
    } else {
        let fm2 = xa_air_sroa_fn_map(r1, HashMap::new());
        let st2 = vec![fm2, nth(1, st1), nth(2, st1), nth(3, st1), nth(4, st1), nth(5, st1), None];
        head(xa_air_ipa_spec_hof_loop(r1, r1, st2, None, None))
    }
}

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

/// Scans instructions between `alloc-idx+1` and `tag-idx-1` for stores into raw-i64-struct `pnm`.
/// Returns `(sym-name slots-map del-map store-cnt)` or nil on mismatch.
pub fn xa_air_ipa_scan_raw_stores(insts: Val, i: i64, end: i64, pnm: Val, nf: i64, fn_: Val, sym_nm: Val, slots: Val, dels: Val, scnt: i64) -> Val {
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
            xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn_, sym_nm, slots, dels, scnt)
        } else if (!((op == "l.store") &&
            (xa_list_len(args) == 4) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, args)) == pnm))) {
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
                    xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn_, sn, slots, map_put(dels, i, true), al_wrap((scnt + 1)))
                }
            } else if ((sty == "i64") && (!off.is_none()) && (off >= 16) && (al_mod(al_wrap((off - 16)), 8) == 0)) {
                let slot = al_wrap(al_div(al_wrap((off - 16)), 8));
                if ((slot < 0) || (slot >= nf) || slots.contains_key(slot)) {
                    None
                } else {
                    xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn_, sym_nm, map_put(slots, slot, val_op), map_put(dels, i, true), al_wrap((scnt + 1)))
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

/// Recognizes a fresh `raw-i64-struct` allocation ending at `tag-idx` in `insts`, returning `(shape ftys fops dels)` or nil.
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
            let nf = if ((!sz.is_none()) && (sz >= 24) && (al_mod(al_wrap((sz - 16)), 8) == 0)) {
                al_wrap(al_div(al_wrap((sz - 16)), 8))
            } else {
                -1
            };
            if ((nf < 1) ||
                (nf > 4) ||
                hdr.is_none() ||
                (!((hdr & 255) == 152)) ||
                (!(xa_air_ipa_get_cnt(use_cnt, pnm) == al_wrap((nf + 2))))) {
                None
            } else {
                let sr = xa_air_ipa_scan_raw_stores(insts, al_wrap((aidx + 1)), tag_idx, pnm, nf, fn_, None, HashMap::new(), map_put(map_put(HashMap::new(), aidx, true), tag_idx, true), 0);
                if sr.is_none() {
                    None
                } else {
                    vec![
                        vec![sym("raw-i64"), sz, hdr, nth(0, sr), nf],
                        xa_air_ipa_repeat(nf, "i64", None),
                        xa_air_ipa_slots_list(nth(1, sr), 0, nf, None),
                        nth(2, sr)
                    ]
                }
            }
        }
    }
}

/// Recognizes a single `ret` block's fresh aggregate return `(shape ftys fops dels)` or nil.
pub fn xa_air_ipa_match_ret_blk(blk: Val, fn_: Val, use_cnt: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let targs = xa_air_term_args(term);
    if (!(pairp(targs) && tail(targs).is_none() && al_eq(xa_air_v_op_tag(head(targs)), sym("var")))) {
        None
    } else {
        let rv = xa_air_v_op_arg1(head(targs));
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let didx = if (xa_air_ipa_get_cnt(use_cnt, rv) == 1) {
            xa_air_ipa_find_def_idx(insts, 0, ni, rv)
        } else {
            -1
        };
        if (didx < 0) {
            None
        } else {
            let ins = al_vec_ref(insts, didx);
            let op = xa_air_inst_op(ins).to_string();
            let args = xa_air_inst_args(ins);
            let na = xa_list_len(args);
            if ((op == "h.cons") && (na == 2)) {
                vec![vec![sym("cons")], vec!["val", "val"], args, map_put(HashMap::new(), didx, true)]
            } else if ((op == "h.vec.new") && (na >= 1) && (na <= 5)) {
                let sym0 = (if (na >= 2) { xa_air_ipa_const_sym_of(head(args), fn_) } else { None });
                if (!sym0.is_none()) {
                    vec![
                        vec![sym("vec"), na, sym0],
                        xa_air_ipa_repeat(al_wrap((na - 1)), "val", None),
                        tail(args),
                        map_put(HashMap::new(), didx, true)
                    ]
                } else if (na <= 4) {
                    vec![
                        vec![sym("vec"), na, None],
                        xa_air_ipa_repeat(na, "val", None),
                        args,
                        map_put(HashMap::new(), didx, true)
                    ]
                } else {
                    None
                }
            } else if (op == "l.tag") {
                xa_air_ipa_match_raw_ret(insts, didx, ins, fn_, use_cnt)
            } else {
                None
            }
        }
    }
}

/// Walks all blocks of `fn` verifying every `ret` returns the same fresh aggregate shape; returns `(shape ftys rmap)` or nil.
pub fn xa_air_ipa_ret_scan_blks(blocks: Val, b: i64, nb: i64, fn_: Val, use_cnt: Val, shape: Val, ftys: Val, rmap: Val) -> Val {
    if (b >= nb) {
        if (shape.is_none() || (rmap.len() == 0)) {
            None
        } else {
            vec![shape, ftys, rmap]
        }
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if ((op == "jump") || (op == "br") || (op == "switch") || (op == "trap")) {
            xa_air_ipa_ret_scan_blks(blocks, al_wrap((b + 1)), nb, fn_, use_cnt, shape, ftys, rmap)
        } else if (op == "ret") {
            let m = xa_air_ipa_match_ret_blk(blk, fn_, use_cnt);
            if (m.is_none() || ((!shape.is_none()) && (!(shape == nth(0, m))))) {
                None
            } else {
                xa_air_ipa_ret_scan_blks(blocks, al_wrap((b + 1)), nb, fn_, use_cnt, nth(0, m), nth(1, m), map_put(rmap, b, cons(nth(2, m), nth(3, m))))
            }
        } else {
            None
        }
    }
}

/// True when every terminator of `blocks` from `b` is a `jump` / `br` / `switch` / `trap`, or a `ret` of one variable
/// its own block defines by `h.cons`, `h.vec.new` or `l.tag`: the use-count-free shape test xa-air-ipa-ret-scan-blks
/// needs to pass, so the whole-function use count is only taken for a function that can still match.
pub fn xa_air_ipa_ret_shape_p(blocks: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        true
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if ((op == "jump") || (op == "br") || (op == "switch") || (op == "trap")) {
            xa_air_ipa_ret_shape_p(blocks, al_wrap((b + 1)), nb)
        } else if (!(op == "ret")) {
            None
        } else {
            let targs = xa_air_term_args(term);
            let insts = xa_air_blk_insts(blk);
            let di = if (pairp(targs) && tail(targs).is_none() && al_eq(xa_air_v_op_tag(head(targs)), sym("var"))) {
                xa_air_ipa_find_def_idx(insts, 0, insts.len(), xa_air_v_op_arg1(head(targs)))
            } else {
                -1
            };
            let dop = (if (di < 0) { "" } else { (xa_air_inst_op(al_vec_ref(insts, di))).to_string() });
            if ((dop == "h.cons") || (dop == "h.vec.new") || (dop == "l.tag")) {
                xa_air_ipa_ret_shape_p(blocks, al_wrap((b + 1)), nb)
            } else {
                None
            }
        }
    }
}

/// Analyzes `fn` as a single-shape fresh-aggregate returner; returns `(shape ftys rmap)` or nil.
pub fn xa_air_ipa_ret_analyze(fn_: Val) -> Val {
    if ((!(xa_air_fn_rets(fn_) == vec!["val"])) ||
        (!(al_truthy(&(xa_air_ipa_ret_shape_p(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len()))))) ||
        (!(al_truthy(&(xa_air_ipa_callee_ok_p(fn_, 600)))))) {
        None
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let use_cnt = xa_air_opt_count_uses_blks(blocks, 0, nb, HashMap::new());
        xa_air_ipa_ret_scan_blks(blocks, 0, nb, fn_, use_cnt, None, None, HashMap::new())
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

/// Rewrites blocks of `fn` into its unboxed multi-return clone body.
pub fn xa_air_ipa_ret_clone_blks(blocks: Val, b: i64, nb: i64, rmap: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let ri = rmap.get(b);
        if ri.is_none() {
            xa_air_ipa_ret_clone_blks(blocks, al_wrap((b + 1)), nb, rmap, cons(blk, acc))
        } else {
            let insts = xa_air_blk_insts(blk);
            let ninsts = xa_air_ipa_drop_inst_idxs(insts, 0, insts.len(), tail(ri), None);
            let t0 = xa_air_blk_term(blk);
            let nterm = xa_air_mk_term("ret", head(ri), xa_air_term_src(t0), None);
            xa_air_ipa_ret_clone_blks(blocks, al_wrap((b + 1)), nb, rmap, cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    nterm,
                    xa_air_blk_attrs(blk)
                ),
                acc
            ))
        }
    }
}

/// Clones `fn` into an unboxed multi-return function `new-name` returning `ftys`.
pub fn xa_air_ipa_ret_clone(fn_: Val, new_name: Val, ftys: Val, rmap: Val, caller_attrs: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nblks = xa_air_ipa_ret_clone_blks(blocks, 0, blocks.len(), rmap, None);
    let nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(fn_), caller_attrs, xa_air_ipa_origin_name(fn_));
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            xa_air_fn_params(fn_),
            ftys,
            xa_air_fn_effects(fn_),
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

/// Allocates fresh SSA destination specs `(name ty)` for each field type in `ftys`.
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

/// Emits raw-i64-struct field stores `off = 16 + 8*k` onto reversed `acc`.
pub fn xa_air_ipa_emit_raw_stores(fvars: Val, pvar: Val, k: i64, src: Val, acc: Val) -> Val {
    if fvars.is_none() {
        acc
    } else {
        xa_air_ipa_emit_raw_stores(tail(fvars), pvar, al_wrap((k + 1)), src, cons(
            xa_air_mk_inst(
                None,
                "l.store",
                vec![
                    vec![sym("imm-type"), "i64"],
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

/// Emits local reconstruction of `r-dst` from unboxed field vars `fvars` according to `shape`, onto reversed `acc`.
pub fn xa_air_ipa_emit_recon(shape: Val, r_dst: Val, fvars: Val, src: Val, used: Val, cnt: i64, acc: Val) -> Val {
    let kind = head(shape);
    if al_eq(kind, sym("cons")) {
        vec![cons(xa_air_mk_inst(vec![r_dst], "h.cons", fvars, None, src, None), acc), used, cnt]
    } else if al_eq(kind, sym("vec")) {
        let sym0 = nth(2, shape);
        if sym0.is_none() {
            vec![cons(xa_air_mk_inst(vec![r_dst], "h.vec.new", fvars, None, src, None), acc), used, cnt]
        } else {
            let fr = xa_air_opt_fresh_var("ipa_s", cnt, used);
            let snm = head(fr);
            let ncnt = tail(fr);
            let u1 = map_put(used, snm, true);
            let cins = xa_air_mk_inst(vec![vec![snm, "val"]], "h.const", vec![vec![sym("imm-sym"), sym0]], None, src, None);
            let vins = xa_air_mk_inst(vec![r_dst], "h.vec.new", cons(vec![sym("var"), snm], fvars), None, src, None);
            vec![cons(vins, cons(cins, acc)), u1, ncnt]
        }
    } else if al_eq(kind, sym("raw-i64")) {
        let sz = nth(1, shape);
        let hdr = nth(2, shape);
        let sym0 = nth(3, shape);
        let f1 = xa_air_opt_fresh_var("ipa_s", cnt, used);
        let snm = head(f1);
        let u1 = map_put(used, snm, true);
        let f2 = xa_air_opt_fresh_var("ipa_p", tail(f1), u1);
        let pnm = head(f2);
        let u2 = map_put(u1, pnm, true);
        let pvar = vec![sym("var"), pnm];
        let cins = xa_air_mk_inst(vec![vec![snm, "val"]], "h.const", vec![vec![sym("imm-sym"), sym0]], None, src, None);
        let ains = xa_air_mk_inst(
            vec![vec![pnm, "ptr"]],
            "l.alloc",
            vec![vec![sym("imm-i"), sz], vec![sym("imm-i"), hdr]],
            None,
            src,
            None
        );
        let s0 = xa_air_mk_inst(
            None,
            "l.store",
            vec![vec![sym("imm-type"), "val"], pvar, vec![sym("imm-i"), 8], vec![sym("var"), snm]],
            None,
            src,
            None
        );
        let acc1 = xa_air_ipa_emit_raw_stores(fvars, pvar, 0, src, cons(s0, cons(ains, cons(cins, acc))));
        let tins = xa_air_mk_inst(vec![r_dst], "l.tag", vec![pvar, vec![sym("imm-i"), 5]], None, src, None);
        vec![cons(tins, acc1), u2, tail(f2)]
    } else {
        vec![acc, used, cnt]
    }
}

/// Obtains or builds the unboxed multi-return clone of `helper` in state `st = (fm ret-info rcache tot next-id new-fns)`.
pub fn xa_air_ipa_get_ret_spec(hname: Val, hfn: Val, info: Val, caller_attrs: Val, st: Val) -> Val {
    let rcache = nth(2, st);
    let hit = rcache.get(hname);
    if (!hit.is_none()) {
        cons(hit, st)
    } else if (nth(3, st) >= 24) {
        None
    } else {
        let fr = xa_air_ipa_fresh_name("ret", nth(4, st), nth(0, st));
        let snm = head(fr);
        let nid = tail(fr);
        let sfn = xa_air_ipa_ret_clone(hfn, snm, nth(1, info), nth(2, info), caller_attrs);
        let st2 = vec![
            map_put(nth(0, st), snm, sfn),
            nth(1, st),
            map_put(rcache, hname, snm),
            al_wrap((nth(3, st) + 1)),
            nid,
            cons(sfn, nth(5, st))
        ];
        cons(snm, st2)
    }
}

/// Rewrites eligible fresh-aggregate return calls in one caller block.
pub fn xa_air_ipa_ret_caller_insts(insts: Val, i: i64, n: i64, caller: Val, caller_caps: Val, cblocks: Val, cnb: Val, st: Val, used: Val, cnt: i64, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), st, used, cnt, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let vt = xa_air_fn_valtbl(caller);
        let hname = if ((op == "call") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
                pairp(dsts) &&
                tail(dsts).is_none() &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "val") &&
                al_truthy(&(xa_air_ipa_call_ok_p(ins, vt)))) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            None
        };
        let info = if (hname.is_none() || (hname == xa_air_fn_name(caller))) {
            None
        } else {
            (nth(1, st)).get(hname)
        };
        let hfn = (if info.is_none() { None } else { (nth(0, st)).get(hname) });
        if (hfn.is_none() ||
            (!(al_truthy(&(xa_air_cap_allowed_p(
                {
                    let c = xa_air_fn_caps(hfn);
                    if numberp(c) {
                        c
                    } else {
                        0
                    }
                },
                caller_caps
            ))))) ||
            (!(al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hfn), vt))))) ||
            al_truthy(&(xa_air_ipa_var_escapes_p(cblocks, 0, cnb, map_put(HashMap::new(), xa_air_v_dst_name(head(dsts)), true))))) {
            xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg)
        } else {
            let sr = xa_air_ipa_get_ret_spec(hname, hfn, info, xa_air_fn_attrs(caller), st);
            if sr.is_none() {
                xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg)
            } else {
                let snm = head(sr);
                let st2 = tail(sr);
                let ftys = nth(1, info);
                let fd = xa_air_ipa_fresh_dsts(ftys, used, cnt, None, None);
                let cattrs = (if (xa_list_len(ftys) >= 2) { vec![vec!["mv-exact", true]] } else { None });
                let cins = xa_air_mk_inst(
                    nth(0, fd),
                    "call",
                    cons(vec![sym("imm-sym"), snm], tail(args)),
                    None,
                    xa_air_inst_src(ins),
                    cattrs
                );
                let rc = xa_air_ipa_emit_recon(nth(0, info), head(dsts), nth(1, fd), xa_air_inst_src(ins), nth(2, fd), nth(3, fd), cons(cins, acc));
                xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st2, nth(1, rc), nth(2, rc), nth(0, rc), true)
            }
        }
    }
}

/// Rewrites all blocks of `caller` for return-value SROA.
pub fn xa_air_ipa_ret_caller_blks(blocks: Val, b: i64, nb: i64, caller: Val, caller_caps: Val, st: Val, used: Val, cnt: i64, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), st, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_ipa_ret_caller_insts(insts, 0, insts.len(), caller, caller_caps, blocks, nb, st, used, cnt, None, None);
        let nblk = if al_truthy(&(nth(4, ir))) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_ipa_ret_caller_blks(blocks, al_wrap((b + 1)), nb, caller, caller_caps, nth(1, ir), nth(2, ir), nth(3, ir), cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { nth(4, ir) }))
    }
}

/// Applies return-value SROA call-site rewriting to one `-O2` (`loop-opt`) caller.
pub fn xa_air_ipa_ret_caller(fn_: Val, st: Val) -> Val {
    if (!al_truthy(&(xa_air_ipa_loop_opt_p(fn_)))) {
        cons(fn_, st)
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let ccaps = {
            let c = xa_air_fn_caps(fn_);
            if numberp(c) {
                c
            } else {
                0
            }
        };
        let used = {
            let v = xa_air_fn_valtbl(fn_);
            if mapp(v) {
                v
            } else {
                HashMap::new()
            }
        };
        let r = xa_air_ipa_ret_caller_blks(blocks, 0, nb, fn_, ccaps, st, used, 0, None, None);
        if al_truthy(&(nth(2, r))) {
            cons(xa_air_opt_rebuild_fn(fn_, nth(0, r)), nth(1, r))
        } else {
            cons(fn_, nth(1, r))
        }
    }
}

/// Builds the map of single-shape fresh-aggregate returners across `funcs`.
pub fn xa_air_ipa_build_ret_info(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let fn_ = head(fs);
        let an = xa_air_ipa_ret_analyze(fn_);
        xa_air_ipa_build_ret_info(tail(fs), (if an.is_none() { acc } else { map_put(acc, xa_air_fn_name(fn_), an) }))
    }
}

/// Iterates Pass B across all module functions, appending cloned unboxed return helpers.
pub fn xa_air_ipa_ret_sroa_loop(fs: Val, orig: Val, st: Val, acc: Val, chg: Val) -> Val {
    if fs.is_none() {
        if (!al_truthy(&(chg))) {
            orig
        } else {
            xa_append_fast(reverse(acc), reverse(nth(5, st)))
        }
    } else {
        let fn_ = head(fs);
        let r = xa_air_ipa_ret_caller(fn_, st);
        let nfn = head(r);
        xa_air_ipa_ret_sroa_loop(tail(fs), orig, tail(r), cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nfn, fn_))) }))
    }
}

/// Pass B entry point: specializes fresh-aggregate returners for `-O2` (`loop-opt`) callers.
pub fn xa_air_ipa_ret_sroa(funcs: Val, data_kinds: Val) -> Val {
    let rinfo = xa_air_ipa_build_ret_info(funcs, HashMap::new());
    if (rinfo.len() == 0) {
        funcs
    } else {
        let fm = xa_air_sroa_fn_map(funcs, HashMap::new());
        let st = vec![fm, rinfo, HashMap::new(), 0, 0, None];
        xa_air_ipa_ret_sroa_loop(funcs, funcs, st, None, None)
    }
}

/// The callee map of xa-air-opt-h-inline-build-cands over `new`, given the map `cands` it returned for the same-length,
/// same-order `old` list: a pass that keeps a function `eq` keeps its candidacy (callee-ok-p reads only the function and
/// `data-kinds`, and no pass changes a signature, so the return map is the same), so only rewritten functions are
/// screened again. Returns `cands` itself when no function changed.
pub fn xa_air_opt_h_inline_update_cands(old: Val, new: Val, data_kinds: Val, rets_map: Val, cands: Val) -> Val {
    if (old.is_none() || new.is_none()) {
        cands
    } else if al_eq(head(old), head(new)) {
        xa_air_opt_h_inline_update_cands(tail(old), tail(new), data_kinds, rets_map, cands)
    } else {
        let fn_ = head(new);
        let nm = xa_air_fn_name(fn_);
        let r = xa_air_opt_h_inline_build_cands_loop(vec![fn_], data_kinds, rets_map, HashMap::new());
        let nc = (if r.contains_key(nm) { map_put(cands, nm, r.get(nm)) } else { (if cands.contains_key(nm) { map_del(cands, nm) } else { cands }) });
        xa_air_opt_h_inline_update_cands(tail(old), tail(new), data_kinds, rets_map, nc)
    }
}

/// True when a block of `blocks` from `b` holds a direct `call` to a `cand-map` name other than `self`: the only sites
/// xa-air-opt-h-inline-insts can splice, so a caller without one skips the RPO walk and name seeding.
pub fn xa_air_opt_h_inline_has_site_p(blocks: Val, b: i64, nb: i64, cand_map: Val, self_: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_opt_h_inline_insts_site_p(insts, 0, insts.len(), cand_map, self_)
    })) {
        true
    } else {
        xa_air_opt_h_inline_has_site_p(blocks, al_wrap((b + 1)), nb, cand_map, self_)
    }
}

/// True when an instruction of `insts` from `i` is a direct `call` to a `cand-map` name other than `self`.
pub fn xa_air_opt_h_inline_insts_site_p(insts: Val, i: i64, n: i64, cand_map: Val, self_: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let args = xa_air_inst_args(ins);
        if ((xa_air_inst_op(ins).to_string() == "call") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
            al_truthy(&({
                let cn = xa_air_v_op_arg1(head(args)).to_string();
                (cand_map.contains_key(cn) && (!(cn == self_)))
            }))) {
            true
        } else {
            xa_air_opt_h_inline_insts_site_p(insts, al_wrap((i + 1)), n, cand_map, self_)
        }
    }
}

/// Runtime routines that read only the `f64` payload of their `val` arguments, never their identity.
pub fn xa_air_sroa_bx_rt_p(rtn: Val) -> Val {
    (
        (rtn == "rt_b_f64_add") ||
        (
            (rtn == "rt_b_f64_sub") ||
            (
                (rtn == "rt_b_f64_mul") ||
                (
                    (rtn == "rt_b_f64_div") ||
                    (
                        (rtn == "rt_b_f64_lt") ||
                        (
                            (rtn == "rt_b_f64_gt") ||
                            (
                                (rtn == "rt_b_f64_eq") ||
                                (
                                    (rtn == "rt_b_f64_sqrt") ||
                                    ((rtn == "rt_b_f64_to_bits") || ((rtn == "rt_b_f64_to_int") || (rtn == "rt_b_f64_to_str")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Identity class of an instruction's variable operands: 'value when each is read only for its numeric value or kind,
/// 'alias for `h.check` / `h.refine` (whose result is the operand itself), 'load for an `f64` payload read at tagged
/// offset 3, 'lane for a packed f64/f32 setter (its lane value stored raw), or nil when an operand may escape.
pub fn xa_air_sroa_bx_use_class(opstr: Val, args: Val) -> Val {
    if ((opstr == "h.f64.unbox") ||
        (opstr == "h.is") ||
        (opstr == "h.null?") ||
        (opstr == "h.add") ||
        (opstr == "h.sub") ||
        (opstr == "h.mul") ||
        (opstr == "h.div") ||
        (opstr == "h.lt") ||
        (opstr == "h.le") ||
        (opstr == "h.gt") ||
        (opstr == "h.ge")) {
        sym("value")
    } else if ((opstr == "call.rt") &&
        pairp(args) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
        al_truthy(&(xa_air_sroa_bx_rt_p(xa_air_v_op_arg1(head(args)).to_string())))) {
        sym("value")
    } else if ((opstr == "call.rt") &&
        (xa_list_len(args) == 4) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
        al_truthy(&(xa_air_opt_fset_rt_p(xa_air_v_op_arg1(head(args)).to_string())))) {
        sym("lane")
    } else if ((opstr == "h.check") || (opstr == "h.refine")) {
        sym("alias")
    } else if ((opstr == "l.load") &&
        (xa_list_len(args) == 3) &&
        (xa_air_sroa_imm_type(nth(0, args)) == "f64") &&
        (xa_air_sroa_imm_int(nth(2, args)) == 3)) {
        sym("load")
    } else {
        None
    }
}

/// True when an instruction's single result is a proven `f64`: by its facts, by its defining operation, or as an
/// `h.const` of a datum that the module data kinds `dk` (label -> kind, or nil) declare `f64`.
pub fn xa_air_sroa_bx_def_f64_p(ins: Val, opstr: Val, args: Val, dk: Val) -> Val {
    al_or(
        xa_air_opt_h_facts_satisfy_p(xa_air_inst_facts(ins), "f64"),
        || al_or(
            {
                let pf = xa_air_opt_h_def_proven_fact(opstr, args);
                (if (!pf.is_none()) { xa_air_opt_h_fact_satisfy_p(pf, "f64") } else { None })
            },
            || (
                (opstr == "h.const") &&
                (
                    mapp(dk) &&
                    (
                        pairp(args) &&
                        (
                            al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) &&
                            (dk.get(xa_air_v_op_arg1(head(args)).to_string()) == "f64")
                        )
                    )
                )
            )
        )
    )
}

/// True for an op that opens or closes a catch or arena region (the pass leaves such functions alone: values live into a
/// handler or across an arena exit keep the representation the region lowering expects).
pub fn xa_air_sroa_bx_region_op_p(opstr: Val) -> Val {
    (
        (opstr == "h.catch.enter") ||
        ((opstr == "h.catch.exit") || ((opstr == "h.arena.enter") || (opstr == "h.arena.exit")))
    )
}

/// Adds the parameters whose facts prove `f64` to the set `fs`.
pub fn xa_air_sroa_bx_param_f64s(ps: Val, fs: Val) -> Val {
    if ps.is_none() {
        fs
    } else if (pairp(tail(head(ps))) &&
        pairp(tail(tail(head(ps)))) &&
        al_truthy(&(xa_air_opt_h_facts_satisfy_p(nth(2, head(ps)), "f64")))) {
        xa_air_sroa_bx_param_f64s(tail(ps), map_put(fs, nth(0, head(ps)), true))
    } else {
        xa_air_sroa_bx_param_f64s(tail(ps), fs)
    }
}

/// Adds every parameter of `ps` (a non-entry block's: H-to-L keeps an `f64` join or loop parameter unboxed, while a
/// boxed function argument is reloaded) to the raw-available set `ra`.
pub fn xa_air_sroa_bx_param_names(ps: Val, ra: Val) -> Val {
    if ps.is_none() {
        ra
    } else {
        xa_air_sroa_bx_param_names(tail(ps), map_put(ra, nth(0, head(ps)), true))
    }
}

/// True when an instruction's result is a value whose raw payload H-to-L keeps in a register wherever it is used: an
/// `h.const`, an `h.f64.box`, or a proven `f64` result of an `f64` arithmetic or `f64` / `f32` vector read routine
/// (the box producers H-to-L may elide).
pub fn xa_air_sroa_bx_raw_def_p(opstr: Val, args: Val, f64_p: Val) -> Val {
    if (opstr == "h.const") {
        true
    } else {
        if (opstr == "h.f64.box") {
            true
        } else {
            if al_truthy(&(f64_p)) {
                if (opstr == "call.rt") {
                    if pairp(args) {
                        if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) {
                            {
                                let rtn = xa_air_v_op_arg1(head(args)).to_string();
                                al_or(string_eq_at(rtn, 0, "rt_b_f64"), || string_eq_at(rtn, 0, "rt_b_f32_vec"))
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Scan over one block's instructions: `h.f64.box` operands `bx` (box -> raw operand), `h.f64.unbox` operands `ub`, alias
/// sources `al` (`h.check` / `h.refine` result -> operand), proven `f64` results `fs`, whether a region op occurs, and
/// the raw-available results `ra`. Returns `(bx ub al fs region ra)`.
pub fn xa_air_sroa_bx_scan_insts(insts: Val, i: Val, n: Val, dk: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = al_vec_ref(insts, i);
        let d0 = xa_air_sroa_dst1(ins);
        let opstr = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let a0 = (if pairp(args) { xa_air_sroa_vname(head(args)) } else { None });
        let a1 = (if (pairp(args) && pairp(tail(args))) { xa_air_sroa_vname(nth(1, args)) } else { None });
        let one = ((!a0.is_none()) && tail(args).is_none());
        let rg = al_or(nth(4, st), || xa_air_sroa_bx_region_op_p(opstr));
        let f64_p = (if (!d0.is_none()) { xa_air_sroa_bx_def_f64_p(ins, opstr, args, dk) } else { None });
        xa_air_sroa_bx_scan_insts(insts, al_wrap((i + 1)), n, dk, if d0.is_none() {
            vec![nth(0, st), nth(1, st), nth(2, st), nth(3, st), rg, nth(5, st)]
        } else {
            vec![
                if (al_truthy(&(one)) && (opstr == "h.f64.box")) {
                    map_put(nth(0, st), d0, a0)
                } else {
                    nth(0, st)
                },
                if (al_truthy(&(one)) && (opstr == "h.f64.unbox")) {
                    map_put(nth(1, st), d0, a0)
                } else {
                    nth(1, st)
                },
                (if ((opstr == "h.refine") && (!a0.is_none())) { map_put(nth(2, st), d0, a0) } else { (if ((opstr == "h.check") && (!a1.is_none())) { map_put(nth(2, st), d0, a1) } else { nth(2, st) }) }),
                (if al_truthy(&(f64_p)) { map_put(nth(3, st), d0, true) } else { nth(3, st) }),
                rg,
                if al_truthy(&(xa_air_sroa_bx_raw_def_p(opstr, args, f64_p))) {
                    map_put(nth(5, st), d0, true)
                } else {
                    nth(5, st)
                }
            ]
        })
    }
}

/// Scan over all blocks (a handler block counts as a region). Returns `(bx ub al fs region bps ra)`, `bps` mapping each
/// block name to its parameter list.
pub fn xa_air_sroa_bx_scan(blocks: Val, b: Val, nb: Val, dk: Val, st: Val, bps: Val) -> Val {
    if (b >= nb) {
        vec![nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), bps, nth(5, st)]
    } else {
        let blk = al_vec_ref(blocks, b);
        let ps = xa_air_blk_params(blk);
        let insts = xa_air_blk_insts(blk);
        let st1 = vec![
            nth(0, st),
            nth(1, st),
            nth(2, st),
            xa_air_sroa_bx_param_f64s(ps, nth(3, st)),
            al_or(nth(4, st), || xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")),
            (if (b == 0) { nth(5, st) } else { xa_air_sroa_bx_param_names(ps, nth(5, st)) })
        ];
        xa_air_sroa_bx_scan(blocks, al_wrap((b + 1)), nb, dk, xa_air_sroa_bx_scan_insts(insts, 0, insts.len(), dk, st1), map_put(bps, xa_air_blk_name(blk), ps))
    }
}

/// Marks every variable of `ops` (block-reference arguments included) in the set `bad`.
pub fn xa_air_sroa_bx_bad_ops(ops: Val, bad: Val) -> Val {
    if ops.is_none() {
        bad
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            xa_air_sroa_bx_bad_ops(tail(ops), map_put(bad, nth(1, op), true))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_bx_bad_ops(xa_append_fast(nth(2, op), tail(ops)), bad)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_bx_bad_ops(cons(nth(2, op), tail(ops)), bad)
        } else {
            xa_air_sroa_bx_bad_ops(tail(ops), bad)
        }
    }
}

/// Adds `n` to the dependents of `m` in `deps` (`n` stays value-only only while `m` does).
pub fn xa_air_sroa_bx_dep(deps: Val, m: Val, n: Val) -> Val {
    map_put(deps, m, cons(n, deps.get(m)))
}

/// True when `facts` pin the identity of their value (`unique` or `young`): the verifier requires every edge into such a
/// parameter to pass a matching value, so neither the value nor what flows into it may be replaced.
pub fn xa_air_sroa_bx_pinned_p(facts: Val) -> Val {
    al_or(xa_air_v_has_fact_p(facts, "unique"), || xa_air_v_has_fact_p(facts, "young"))
}

/// Marks the parameters of `ps` with pinned facts in the set `bad`.
pub fn xa_air_sroa_bx_pinned_params(ps: Val, bad: Val) -> Val {
    if ps.is_none() {
        bad
    } else if (pairp(tail(head(ps))) &&
        pairp(tail(tail(head(ps)))) &&
        al_truthy(&(xa_air_sroa_bx_pinned_p(nth(2, head(ps)))))) {
        xa_air_sroa_bx_pinned_params(tail(ps), map_put(bad, nth(0, head(ps)), true))
    } else {
        xa_air_sroa_bx_pinned_params(tail(ps), bad)
    }
}

/// Use scan over one block's instructions. `st` is `(bad . deps)`: `bad` holds the names some use may observe by
/// identity (and results with pinned facts), `deps` maps a name to the names that depend on it (alias sources on their
/// results).
pub fn xa_air_sroa_bx_use_insts(insts: Val, i: Val, n: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = al_vec_ref(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let cls = xa_air_sroa_bx_use_class(opstr, args);
        let d0 = xa_air_sroa_dst1(ins);
        let w = (if (!(al_eq(cls, sym("alias")))) { None } else { (if (opstr == "h.refine") { xa_air_sroa_vname(head(args)) } else { xa_air_sroa_vname(nth(1, args)) }) });
        let st1 = (if (al_eq(cls, sym("value")) || al_eq(cls, sym("load"))) { st } else { (if al_eq(cls, sym("lane")) { cons(xa_air_sroa_bx_bad_ops(vec![nth(1, args), nth(2, args)], head(st)), tail(st)) } else { (if (al_eq(cls, sym("alias")) && (!d0.is_none()) && (!w.is_none())) { cons(head(st), xa_air_sroa_bx_dep(tail(st), d0, w)) } else { cons(xa_air_sroa_bx_bad_ops(args, head(st)), tail(st)) }) }) });
        xa_air_sroa_bx_use_insts(insts, al_wrap((i + 1)), n, if ((!d0.is_none()) && al_truthy(&(xa_air_sroa_bx_pinned_p(xa_air_inst_facts(ins))))) {
            cons(map_put(head(st1), d0, true), tail(st1))
        } else {
            st1
        })
    }
}

/// One edge's arguments against its target's parameters `ps`: a variable argument depends on its parameter, and one
/// without a parameter is marked in `bad`.
pub fn xa_air_sroa_bx_use_edge(args: Val, ps: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let an = xa_air_sroa_vname(head(args));
        let rest = (if pairp(ps) { tail(ps) } else { None });
        if an.is_none() {
            xa_air_sroa_bx_use_edge(tail(args), rest, st)
        } else if (!pairp(ps)) {
            xa_air_sroa_bx_use_edge(tail(args), None, cons(map_put(head(st), an, true), tail(st)))
        } else {
            xa_air_sroa_bx_use_edge(tail(args), rest, cons(head(st), xa_air_sroa_bx_dep(tail(st), nth(0, head(ps)), an)))
        }
    }
}

/// Use scan over a terminator's operands: edge arguments depend on the target parameters (`bps`), every other variable
/// operand (a `ret` or tail-call value, a branch condition) is marked in `bad`.
pub fn xa_air_sroa_bx_use_term(ops: Val, bps: Val, st: Val) -> Val {
    if ops.is_none() {
        st
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            xa_air_sroa_bx_use_term(tail(ops), bps, cons(map_put(head(st), nth(1, op), true), tail(st)))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_bx_use_term(tail(ops), bps, xa_air_sroa_bx_use_edge(nth(2, op), bps.get(nth(1, op)), st))
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_bx_use_term(cons(nth(2, op), tail(ops)), bps, st)
        } else {
            xa_air_sroa_bx_use_term(tail(ops), bps, st)
        }
    }
}

/// Use scan over all blocks (parameters with pinned facts are bad). Returns `(bad . deps)`.
pub fn xa_air_sroa_bx_uses(blocks: Val, b: Val, nb: Val, bps: Val, st: Val) -> Val {
    if (b >= nb) {
        st
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let st0 = cons(xa_air_sroa_bx_pinned_params(xa_air_blk_params(blk), head(st)), tail(st));
        let st1 = xa_air_sroa_bx_use_insts(insts, 0, insts.len(), st0);
        let term = xa_air_blk_term(blk);
        xa_air_sroa_bx_uses(blocks, al_wrap((b + 1)), nb, bps, (if term.is_none() { st1 } else { xa_air_sroa_bx_use_term(xa_air_term_args(term), bps, st1) }))
    }
}

/// Closes `bad` under the dependencies: every dependent of a bad name is bad. `work` queues bad names whose dependents
/// are still to visit and `ns` holds the dependents of the name being visited. Linear in the dependency edges.
pub fn xa_air_sroa_bx_close(work: Val, ns: Val, bad: Val, deps: Val) -> Val {
    if pairp(ns) {
        if bad.contains_key(head(ns)) {
            xa_air_sroa_bx_close(work, tail(ns), bad, deps)
        } else {
            xa_air_sroa_bx_close(cons(head(ns), work), tail(ns), map_put(bad, head(ns), true), deps)
        }
    } else if work.is_none() {
        bad
    } else {
        xa_air_sroa_bx_close(tail(work), deps.get(head(work)), bad, deps)
    }
}

/// The names among `ks` that `bad` holds (the seeds of the closure).
pub fn xa_air_sroa_bx_seeds(ks: Val, bad: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if bad.contains_key(head(ks)) {
        xa_air_sroa_bx_seeds(tail(ks), bad, cons(head(ks), acc))
    } else {
        xa_air_sroa_bx_seeds(tail(ks), bad, acc)
    }
}

/// Source of `w` through `h.check` / `h.refine` aliases (bounded walk).
pub fn xa_air_sroa_bx_root(w: Val, al: Val, fuel: i64) -> Val {
    let s = al.get(w);
    if (s.is_none() || (fuel <= 0)) {
        w
    } else {
        xa_air_sroa_bx_root(s, al, al_wrap((fuel - 1)))
    }
}

/// True when `w` (or the source it aliases) is a proven `f64`.
pub fn xa_air_sroa_bx_proven_p(w: Val, ctx: Val) -> Val {
    (
        (!w.is_none()) &&
        (
            (nth(3, ctx)).contains_key(w) ||
            (nth(3, ctx)).contains_key(xa_air_sroa_bx_root(w, nth(2, ctx), 16))
        )
    )
}

/// True when the source of `w` is raw-available (`ra`, ctx index 6): reading it in any block costs no reload.
pub fn xa_air_sroa_bx_raw_p(w: Val, ctx: Val) -> Val {
    ((!w.is_none()) && (nth(6, ctx)).contains_key(xa_air_sroa_bx_root(w, nth(2, ctx), 16)))
}

/// Forwarding target of an unbox of `b`: `(raw . x)` when `b` resolves through aliases to a box of a raw value `x` that is
/// not itself an unbox result, `(op . w)` when that chain of boxes of unboxes ends at a value `w` the unbox can read
/// instead, or nil when `b` is no box. `hit` says a box was already passed.
pub fn xa_air_sroa_bx_chase(b: Val, ctx: Val, hit: Val, fuel: i64) -> Val {
    let x = (nth(0, ctx)).get(xa_air_sroa_bx_root(b, nth(2, ctx), 16));
    if x.is_none() {
        if al_truthy(&(hit)) {
            cons(sym("op"), b)
        } else {
            None
        }
    } else if ((fuel <= 0) || (!(nth(1, ctx)).contains_key(x))) {
        cons(sym("raw"), x)
    } else {
        xa_air_sroa_bx_chase((nth(1, ctx)).get(x), ctx, true, al_wrap((fuel - 1)))
    }
}

/// Plans the unboxes `us`: one whose box chain ends at a raw value is replaced by that value (`subst`), one whose chain
/// ends at a raw-available boxed value reads that value instead (`uop`, unbox -> new operand name). Returns
/// `(subst . uop)`.
pub fn xa_air_sroa_bx_plan_ub(us: Val, ctx: Val, subst: Val, uop: Val) -> Val {
    if us.is_none() {
        cons(subst, uop)
    } else {
        let f = xa_air_sroa_bx_chase((nth(1, ctx)).get(head(us)), ctx, None, 16);
        xa_air_sroa_bx_plan_ub(tail(us), ctx, if (pairp(f) && al_eq(head(f), sym("raw"))) {
            map_put(subst, head(us), vec![sym("var"), tail(f)])
        } else {
            subst
        }, if (pairp(f) && al_eq(head(f), sym("op")) && al_truthy(&(xa_air_sroa_bx_raw_p(tail(f), ctx)))) {
            map_put(uop, head(us), tail(f))
        } else {
            uop
        })
    }
}

/// Replaces each value-only box of `bs` that re-boxes the unbox of a proven, raw-available `f64` value by that value.
pub fn xa_air_sroa_bx_plan_bx(bs: Val, ctx: Val, bad: Val, subst: Val) -> Val {
    if bs.is_none() {
        subst
    } else {
        let w = (nth(1, ctx)).get((nth(0, ctx)).get(head(bs)));
        xa_air_sroa_bx_plan_bx(tail(bs), ctx, bad, if ((!w.is_none()) &&
                (!bad.contains_key(head(bs))) &&
                al_truthy(&(xa_air_sroa_bx_proven_p(w, ctx))) &&
                al_truthy(&(xa_air_sroa_bx_raw_p(w, ctx)))) {
            map_put(subst, head(bs), vec![sym("var"), w])
        } else {
            subst
        })
    }
}

/// Maps every name of `path` to the operand `op` in `out`.
pub fn xa_air_sroa_bx_flat_put(path: Val, op: Val, out: Val) -> Val {
    if path.is_none() {
        out
    } else {
        xa_air_sroa_bx_flat_put(tail(path), op, map_put(out, head(path), op))
    }
}

/// Follows the substitution chain from name `k` (`path` holds the names walked) to its first operand that is not
/// substituted, or to a name `out` already resolved, and maps the whole path there (`fuel` bounds the walk).
pub fn xa_air_sroa_bx_flat_one(k: Val, subst: Val, out: Val, path: Val, fuel: i64) -> Val {
    let op = subst.get(k);
    let nm = xa_air_sroa_vname(op);
    if out.contains_key(k) {
        xa_air_sroa_bx_flat_put(path, out.get(k), out)
    } else if (nm.is_none() || (!subst.contains_key(nm)) || (fuel <= 0)) {
        xa_air_sroa_bx_flat_put(cons(k, path), op, out)
    } else {
        xa_air_sroa_bx_flat_one(nm, subst, out, cons(k, path), al_wrap((fuel - 1)))
    }
}

/// `subst` with every chain resolved to its final operand (SSA keeps the chains acyclic), so each rewrite and use count
/// reads one step however long a chain of re-boxes is. Linear in the substituted names.
pub fn xa_air_sroa_bx_flatten(ks: Val, subst: Val, out: Val) -> Val {
    if ks.is_none() {
        out
    } else {
        xa_air_sroa_bx_flatten(tail(ks), subst, xa_air_sroa_bx_flat_one(head(ks), subst, out, None, subst.len()))
    }
}

/// Collects base variable names of `f64` payload loads (`l.load (type f64) base (i 3)`) in `insts` from `i`.
pub fn xa_air_sroa_bx_loads_insts(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let args = xa_air_inst_args(ins);
        let bn = if al_eq(xa_air_sroa_bx_use_class(xa_air_inst_op(ins).to_string(), args), sym("load")) {
            xa_air_sroa_vname(nth(1, args))
        } else {
            None
        };
        xa_air_sroa_bx_loads_insts(insts, al_wrap((i + 1)), n, (if bn.is_none() { acc } else { cons(bn, acc) }))
    }
}

/// Collects base variable names of all `f64` payload loads across `blocks` from `b` to `nb`.
pub fn xa_air_sroa_bx_loads(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_bx_loads(blocks, al_wrap((b + 1)), nb, xa_air_sroa_bx_loads_insts(insts, 0, insts.len(), acc))
    }
}

/// True when verifier kind/tag facts `(kf, tf)` permit an 8-byte `f64` payload load at tagged offset 3 on a `val` base,
/// matching `xa-air-v-offset-window` and `xa-air-v-check-const-offset`.
pub fn xa_air_sroa_bx_win_ok_p(kf: Val, tf: Val) -> Val {
    if kf.is_none() {
        true
    } else {
        let ki = xa_air_kind_info(tail(kf));
        if ki.is_none() {
            true
        } else {
            let tg = (if tf.is_none() { None } else { tail(tf) });
            (
                ((!numberp(tg)) || (tg == nth(1, ki))) &&
                ((nth(2, ki) <= 3) && ((!(nth(4, ki)).is_none()) || (11 <= al_wrap((nth(3, ki) + 8)))))
            )
        }
    }
}

/// Walks `cur`'s `h.refine` chain under flattened substitution `subst` (up to 64 steps, cycle-guarded), matching
/// `xa-air-v-chain-get-fact-loop` for both `"kind"` (`kf`) and `"tag"` (`tf`), and recording every substituted box name
/// crossed in `crossed` (deepest first). Returns `(kf tf crossed)`.
pub fn xa_air_sroa_bx_walk(cur: Val, vt: Val, blocks: Val, subst: Val, kf: Val, tf: Val, crossed: Val, vis: Val, steps: Val) -> Val {
    if (cur.is_none() || (steps >= 64) || al_truthy(&(xa_sb_has_p(cur, vis)))) {
        vec![kf, tf, crossed]
    } else {
        let vf = xa_air_v_val_facts(cur, vt);
        let kf1 = (if kf.is_none() { xa_air_v_get_fact(vf, "kind") } else { kf });
        let tf1 = (if tf.is_none() { xa_air_v_get_fact(vf, "tag") } else { tf });
        if ((!kf1.is_none()) && (!tf1.is_none())) {
            vec![kf1, tf1, crossed]
        } else {
            let ri = xa_air_v_refine_info(cur, vt, blocks);
            if ri.is_none() {
                let ve = (if kf1.is_none() { xa_air_v_val_entry(cur, vt) } else { None });
                vec![
                    if ((!ve.is_none()) && ((nth(5, ve)).to_string() == "h.f64.box")) {
                        cons(true, "f64")
                    } else {
                        kf1
                    },
                    tf1,
                    crossed
                ]
            } else {
                let rf = tail(ri);
                let rfs = (if rf.is_none() { None } else { vec![rf] });
                let kf2 = (if (kf1.is_none() && (!rfs.is_none())) { xa_air_v_get_fact(rfs, "kind") } else { kf1 });
                let tf2 = (if (tf1.is_none() && (!rfs.is_none())) { xa_air_v_get_fact(rfs, "tag") } else { tf1 });
                if ((!kf2.is_none()) && (!tf2.is_none())) {
                    vec![kf2, tf2, crossed]
                } else {
                    let p = head(ri);
                    let hit = ((!p.is_none()) && subst.contains_key(p));
                    let nxt = (if al_truthy(&(hit)) { xa_air_sroa_vname(subst.get(p)) } else { p });
                    let cr1 = (if al_truthy(&(hit)) { cons(p, crossed) } else { crossed });
                    xa_air_sroa_bx_walk(nxt, vt, blocks, subst, kf2, tf2, cr1, xa_sb_put(cur, true, vis), al_wrap((steps + 1)))
                }
            }
        }
    }
}

/// Checks every payload load base in `lds` under flattened `subst`; drops the deepest crossed box from `subst0` for each
/// load whose rewritten offset window fails. Returns `(subst0 . changed-p)`.
pub fn xa_air_sroa_bx_check_loads(lds: Val, vt: Val, blocks: Val, subst: Val, subst0: Val, chg: Val) -> Val {
    if lds.is_none() {
        cons(subst0, chg)
    } else {
        let bn = head(lds);
        let hit = subst.contains_key(bn);
        let cur = (if al_truthy(&(hit)) { xa_air_sroa_vname(subst.get(bn)) } else { bn });
        let cr0 = (if al_truthy(&(hit)) { vec![bn] } else { None });
        let res = xa_air_sroa_bx_walk(cur, vt, blocks, subst, None, None, cr0, HashMap::new(), 0);
        let cr = nth(2, res);
        if (pairp(cr) && (!(al_truthy(&(xa_air_sroa_bx_win_ok_p(nth(0, res), nth(1, res))))))) {
            xa_air_sroa_bx_check_loads(tail(lds), vt, blocks, subst, map_del(subst0, head(cr)), true)
        } else {
            xa_air_sroa_bx_check_loads(tail(lds), vt, blocks, subst, subst0, chg)
        }
    }
}

/// Iteratively flattens `subst0` and drops any box forwarding whose rewritten payload-load offset window breaks
/// `xa-air-v-check-const-offset`, until every payload load verifies or no offending box substitution remains.
pub fn xa_air_sroa_bx_prune_loop(lds: Val, vt: Val, blocks: Val, subst0: Val) -> Val {
    let subst = xa_air_sroa_bx_flatten(map_keys(subst0), subst0, HashMap::new());
    let chk = xa_air_sroa_bx_check_loads(lds, vt, blocks, subst, subst0, None);
    if al_truthy(&(tail(chk))) {
        xa_air_sroa_bx_prune_loop(lds, vt, blocks, head(chk))
    } else {
        subst
    }
}

/// Flattens `subst0` and prunes box forwardings that would violate a payload load's verifier offset window (including
/// through `h.refine` chains). Functions without `f64` payload loads skip the walk and return the flattened plan directly.
pub fn xa_air_sroa_bx_prune_loads(blocks: Val, nb: Val, vt: Val, subst0: Val) -> Val {
    if ((subst0.len() == 0) || (!mapp(vt))) {
        xa_air_sroa_bx_flatten(map_keys(subst0), subst0, HashMap::new())
    } else {
        let lds = xa_air_sroa_bx_loads(blocks, 0, nb, None);
        if lds.is_none() {
            xa_air_sroa_bx_flatten(map_keys(subst0), subst0, HashMap::new())
        } else {
            xa_air_sroa_bx_prune_loop(lds, vt, blocks, subst0)
        }
    }
}

/// Remaining use count of `nm` in `cnt` (0 when absent).
pub fn xa_air_sroa_bx_nuse(nm: Val, cnt: Val) -> Val {
    let c = cnt.get(nm);
    if c.is_none() {
        0
    } else {
        c
    }
}

/// Adds one use to `cnt` for the substituted name of each variable of `ops` (block-reference arguments included).
pub fn xa_air_sroa_bx_count_ops(ops: Val, subst: Val, cnt: Val) -> Val {
    if ops.is_none() {
        cnt
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        if al_eq(tag, sym("var")) {
            let nm = xa_air_sroa_vname(xa_air_sroa_resolve(op, subst, 64));
            xa_air_sroa_bx_count_ops(tail(ops), subst, (if nm.is_none() { cnt } else { map_put(cnt, nm, al_wrap((xa_air_sroa_bx_nuse(nm, cnt) + 1))) }))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_sroa_bx_count_ops(xa_append_fast(nth(2, op), tail(ops)), subst, cnt)
        } else if al_eq(tag, sym("sw-arm")) {
            xa_air_sroa_bx_count_ops(cons(nth(2, op), tail(ops)), subst, cnt)
        } else {
            xa_air_sroa_bx_count_ops(tail(ops), subst, cnt)
        }
    }
}

/// Operands an instruction reads after the rewrite (before substitution): a re-targeted unbox (`uop`, ctx index 5)
/// reads its new operand.
pub fn xa_air_sroa_bx_inst_args(ins: Val, d0: Val, ctx: Val) -> Val {
    let w = (if d0.is_none() { None } else { (nth(5, ctx)).get(d0) });
    if w.is_none() {
        xa_air_inst_args(ins)
    } else {
        vec![vec![sym("var"), w]]
    }
}

/// Use counts after substitution over one block's surviving instructions (`dd` holds the deleted results).
pub fn xa_air_sroa_bx_count_insts(insts: Val, i: Val, n: Val, ctx: Val, subst: Val, dd: Val, cnt: Val) -> Val {
    if (i >= n) {
        cnt
    } else {
        let ins = al_vec_ref(insts, i);
        let d0 = xa_air_sroa_dst1(ins);
        xa_air_sroa_bx_count_insts(insts, al_wrap((i + 1)), n, ctx, subst, dd, if ((!d0.is_none()) && dd.contains_key(d0)) {
            cnt
        } else {
            xa_air_sroa_bx_count_ops(xa_air_sroa_bx_inst_args(ins, d0, ctx), subst, cnt)
        })
    }
}

/// Use counts after substitution over all blocks, terminators included.
pub fn xa_air_sroa_bx_count(blocks: Val, b: Val, nb: Val, ctx: Val, subst: Val, dd: Val, cnt: Val) -> Val {
    if (b >= nb) {
        cnt
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let c1 = xa_air_sroa_bx_count_insts(insts, 0, insts.len(), ctx, subst, dd, cnt);
        let term = xa_air_blk_term(blk);
        xa_air_sroa_bx_count(blocks, al_wrap((b + 1)), nb, ctx, subst, dd, (if term.is_none() { c1 } else { xa_air_sroa_bx_count_ops(xa_air_term_args(term), subst, c1) }))
    }
}

/// Substituted operand name of a box or unbox `nm` after the rewrite.
pub fn xa_air_sroa_bx_src(nm: Val, ctx: Val, subst: Val) -> Val {
    let s = (if (nth(0, ctx)).contains_key(nm) { (nth(0, ctx)).get(nm) } else { (if (nth(5, ctx)).contains_key(nm) { (nth(5, ctx)).get(nm) } else { (nth(1, ctx)).get(nm) }) });
    if s.is_none() {
        None
    } else {
        xa_air_sroa_vname(xa_air_sroa_resolve(vec![sym("var"), s], subst, 64))
    }
}

/// True when `nm` is a box, or an unbox of a proven `f64` value (it cannot trap), that is not yet deleted.
pub fn xa_air_sroa_bx_deletable_p(nm: Val, ctx: Val, subst: Val, dd: Val) -> Val {
    if (!nm.is_none()) {
        if (!dd.contains_key(nm)) {
            if (nth(0, ctx)).contains_key(nm) {
                true
            } else {
                if (nth(1, ctx)).contains_key(nm) {
                    xa_air_sroa_bx_proven_p(xa_air_sroa_bx_src(nm, ctx, subst), ctx)
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// The names among `ks` that are deletable and have no uses left in `cnt`.
pub fn xa_air_sroa_bx_dead_seeds(ks: Val, ctx: Val, subst: Val, dd: Val, cnt: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if ((xa_air_sroa_bx_nuse(head(ks), cnt) == 0) &&
        al_truthy(&(xa_air_sroa_bx_deletable_p(head(ks), ctx, subst, dd)))) {
        xa_air_sroa_bx_dead_seeds(tail(ks), ctx, subst, dd, cnt, cons(head(ks), acc))
    } else {
        xa_air_sroa_bx_dead_seeds(tail(ks), ctx, subst, dd, cnt, acc)
    }
}

/// Deletes the dead boxes and unboxes queued in `work`, releasing one use of each operand and queueing an operand that
/// is left deletable and unused. Returns the deleted set.
pub fn xa_air_sroa_bx_dead(work: Val, ctx: Val, subst: Val, dd: Val, cnt: Val) -> Val {
    if work.is_none() {
        dd
    } else if dd.contains_key(head(work)) {
        xa_air_sroa_bx_dead(tail(work), ctx, subst, dd, cnt)
    } else {
        let nm = head(work);
        let dd1 = map_put(dd, nm, true);
        let s = xa_air_sroa_bx_src(nm, ctx, subst);
        let c1 = (if s.is_none() { 0 } else { al_wrap((xa_air_sroa_bx_nuse(s, cnt) - 1)) });
        xa_air_sroa_bx_dead(if ((c1 == 0) && (!s.is_none()) && al_truthy(&(xa_air_sroa_bx_deletable_p(s, ctx, subst, dd1)))) {
            cons(s, tail(work))
        } else {
            tail(work)
        }, ctx, subst, dd1, (if s.is_none() { cnt } else { map_put(cnt, s, (if (c1 < 0) { 0 } else { c1 })) }))
    }
}

/// The deleted set: every substituted name, then the boxes and unboxes left without uses.
pub fn xa_air_sroa_bx_dels(blocks: Val, nb: Val, ctx: Val, subst: Val) -> Val {
    let del0 = xa_air_sroa_bx_flat_put(map_keys(subst), true, HashMap::new());
    let cnt = xa_air_sroa_bx_count(blocks, 0, nb, ctx, subst, del0, HashMap::new());
    let ks = xa_append_fast(map_keys(nth(0, ctx)), map_keys(nth(1, ctx)));
    xa_air_sroa_bx_dead(xa_air_sroa_bx_dead_seeds(ks, ctx, subst, del0, cnt, None), ctx, subst, del0, cnt)
}

/// Rewrites one block's instructions: deleted results are dropped, every operand is substituted under the plan `tb`
/// (`xa-air-sroa-subst-ops`), and a re-targeted unbox reads its new operand without the `k0` attribute of the old one.
pub fn xa_air_sroa_bx_rw_insts(insts: Val, i: Val, n: Val, ctx: Val, tb: Val, dd: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let d0 = xa_air_sroa_dst1(ins);
        let re = ((!d0.is_none()) && (nth(5, ctx)).contains_key(d0));
        xa_air_sroa_bx_rw_insts(insts, al_wrap((i + 1)), n, ctx, tb, dd, if ((!d0.is_none()) && dd.contains_key(d0)) {
            acc
        } else {
            cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_sroa_subst_ops(xa_air_sroa_bx_inst_args(ins, d0, ctx), tb, None),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    if al_truthy(&(re)) {
                        xa_air_opt_attrs_del(xa_air_inst_attrs(ins), "k0")
                    } else {
                        xa_air_inst_attrs(ins)
                    }
                ),
                acc
            )
        })
    }
}

/// Rewrites every block under the plan `tb`.
pub fn xa_air_sroa_bx_rw_blocks(blocks: Val, b: Val, nb: Val, ctx: Val, tb: Val, dd: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let nterm = if term.is_none() {
            term
        } else {
            xa_air_mk_term(
                xa_air_term_op(term),
                xa_air_sroa_subst_ops(xa_air_term_args(term), tb, None),
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
        };
        xa_air_sroa_bx_rw_blocks(blocks, al_wrap((b + 1)), nb, ctx, tb, dd, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_sroa_bx_rw_insts(insts, 0, insts.len(), ctx, tb, dd, None),
                nterm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Plans and applies the forwarding to a function whose scan `sc` found boxes and no region; `ctx` is
/// `(bx ub al fs bps uop ra)`, `fs` also holding each reachable join or loop parameter every reachable edge feeds a
/// proven `f64` (xa-air-opt-edge-fed-params). Prunes any box forwarding whose rewritten `f64` payload load (including
/// through `h.refine` chains) would break `xa-air-v-check-const-offset`. Returns `fn` itself when nothing changes.
pub fn xa_air_sroa_bx_apply(fn_: Val, blocks: Val, nb: Val, sc: Val) -> Val {
    let us = xa_air_sroa_bx_uses(blocks, 0, nb, nth(5, sc), cons(HashMap::new(), HashMap::new()));
    let bad = xa_air_sroa_bx_close(xa_air_sroa_bx_seeds(map_keys(tail(us)), head(us), None), None, head(us), tail(us));
    let fs = xa_air_opt_edge_fed_params(blocks, nb, nth(5, sc), nth(3, sc));
    let ctx0 = vec![nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), HashMap::new(), nth(6, sc)];
    let pu = xa_air_sroa_bx_plan_ub(map_keys(nth(1, sc)), ctx0, HashMap::new(), HashMap::new());
    let ctx = vec![nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), tail(pu), nth(6, sc)];
    let subst0 = xa_air_sroa_bx_plan_bx(map_keys(nth(0, sc)), ctx, bad, head(pu));
    let subst = xa_air_sroa_bx_prune_loads(blocks, nb, xa_air_fn_valtbl(fn_), subst0);
    let dd = xa_air_sroa_bx_dels(blocks, nb, ctx, subst);
    if ((dd.len() == 0) && (tail(pu).len() == 0)) {
        fn_
    } else {
        xa_air_opt_rebuild_fn(
            fn_,
            xa_air_sroa_bx_rw_blocks(blocks, 0, nb, ctx, vec![HashMap::new(), subst, HashMap::new(), HashMap::new(), HashMap::new(), None], dd, None)
        )
    }
}

/// True when an instruction of `insts` from `i` is an `h.f64.box`.
pub fn xa_air_sroa_bx_has_box_insts(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if ((xa_air_inst_op(al_vec_ref(insts, i))).to_string() == "h.f64.box") {
        true
    } else {
        xa_air_sroa_bx_has_box_insts(insts, al_wrap((i + 1)), n)
    }
}

/// True when a block of `blocks` from `b` holds an `h.f64.box` (the allocation-free gate in front of the scan).
pub fn xa_air_sroa_bx_has_box_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_sroa_bx_has_box_insts(insts, 0, insts.len())
    })) {
        true
    } else {
        xa_air_sroa_bx_has_box_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// f64 box forwarding over one function, with module data kinds `dk` (label -> kind, or nil). Returns `fn` itself when
/// it has no box, has a catch or arena region or a handler block, or nothing changes.
pub fn xa_air_sroa_bx_fn(fn_: Val, dk: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if (!(al_truthy(&(xa_air_sroa_bx_has_box_p(blocks, 0, nb))))) {
        fn_
    } else {
        let sc = xa_air_sroa_bx_scan(blocks, 0, nb, dk, vec![HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, HashMap::new()], HashMap::new());
        if (((nth(0, sc)).len() == 0) || al_truthy(&(nth(4, sc)))) {
            fn_
        } else {
            xa_air_sroa_bx_apply(fn_, blocks, nb, sc)
        }
    }
}

/// Self-test IR fixture part 1: looping HOF called with a capturing lambda (specialized), a zero-capture
/// function (specialized), a non-`loop-opt` caller (untouched), and a wrong-arity HOF (untouched).
pub fn xa_air_ipa_st_src_a() -> Val {
    let lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
    let nolo = "    (attrs (effects read write alloc move hp trap div))\n";
    concat("  (func hof_loop ((f val) (n i64) (acc val)) -> (val)\n", lo, "    (block entry ((f val) (n i64) (acc val))\n      (jump hd f (i 0) acc))\n", "    (block hd ((fp val) (i i64) (a val))\n      (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n      (br c bd ex))\n", "    (block bd ()\n      (= (iv val) (l.fix.word i))\n", "      (= (r val) (call.rt (sym rt_b_funcall) fp a iv))\n", "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd fp i1 r))\n", "    (block ex ()\n      (ret a)))\n", "  (func hof_bad_arity ((f val) (a val)) -> (val)\n", lo, "    (block entry ((f val) (a val))\n      (= (r val) (call.rt (sym rt_b_funcall) f a a))\n      (ret r)))\n", "  (func lam_cap ((a val) (x val)) -> (val)\n    (attrs (effects read trap))\n", "    (block entry ((a val) (x val))\n      (= (s val) (l.clo.self))\n", "      (= (k val) (l.load (type val) s (i 36)))\n      (= (m val) (h.fx.mul x k))\n", "      (= (y val) (h.fx.add a m))\n      (ret y)))\n", "  (func fn_add ((a val) (x val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((a val) (x val))\n      (= (y val) (h.fx.add a x))\n      (ret y)))\n", "  (func fn_one ((a val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((a val))\n      (ret a)))\n", "  (func call_hof_cap ((n i64) (k val)) -> (val)\n", lo, "    (block entry ((n i64) (k val))\n      (= (c val) (h.clo.new (sym lam_cap) k))\n", "      (= (z val) (h.const (i 0)))\n      (tailcall (sym hof_loop) c n z)))\n", "  (func call_hof_fn ((n i64)) -> (val)\n", lo, "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n", "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n", "  (func call_hof_noattr ((n i64)) -> (val)\n", nolo, "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n", "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n", "  (func call_hof_arity ((a val)) -> (val)\n", lo, "    (block entry ((a val))\n      (= (c val) (h.clo.new (sym fn_one)))\n", "      (= (r val) (call (sym hof_bad_arity) c a))\n      (ret r)))\n")
}

/// Self-test IR fixture part 2: cyclic fresh-aggregate returners (raw-i64-struct and pair), a mixed-shape
/// returner (kept), a `-O2` loop consumer (0 alloc after SROA), an escaping caller (kept), and non-`loop-opt` (kept).
pub fn xa_air_ipa_st_src_b() -> Val {
    let lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n";
    let nolo = "    (attrs (effects read write alloc move hp trap div))\n";
    concat("  (func mk_pt_loop ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x i64) (y i64) (k i64))\n      (attrs loop-header)\n", "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y (i 2)))\n", "      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y1 k1))\n", "    (block dn ()\n      (= (s val) (h.const (sym __struct_pt)))\n", "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n", "      (l.store (type i64) p (i 16) x)\n      (l.store (type i64) p (i 24) y)\n", "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n", "  (func mk_pair_loop ((a val) (b val)) -> (val)\n", lo, "    (block entry ((a val) (b val))\n      (jump lp a b (i 1)))\n", "    (block lp ((x val) (y val) (k i64))\n      (attrs loop-header)\n", "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp y x k1))\n", "    (block dn ()\n      (= (c val) (h.cons x y))\n      (ret c)))\n", "  (func mk_mixed ((f b1) (a val) (b val)) -> (val)\n", lo, "    (block entry ((f b1) (a val) (b val))\n      (br f t1 t2))\n", "    (block t1 ()\n      (= (c val) (h.cons a b))\n      (ret c))\n", "    (block t2 ()\n      (= (v val) (h.vec.new a b))\n      (ret v)))\n", "  (func use_pt ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n", "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (y i64) (l.load (type i64) r (i 19)))\n", "      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv)))\n", "  (func use_pair ((a val) (b val)) -> (val)\n", lo, "    (block entry ((a val) (b val))\n      (= (r val) (call (sym mk_pair_loop) a b))\n", "      (= (x val) (h.car r))\n      (ret x)))\n", "  (func use_pt_esc ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n      (ret r)))\n", "  (func use_pt_noattr ((a i64) (b i64)) -> (val)\n", nolo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n", "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (xv val) (l.fix.word x))\n      (ret xv)))\n", "  (func use_mixed ((f b1) (a val) (b val)) -> (val)\n", lo, "    (block entry ((f b1) (a val) (b val))\n      (= (r val) (call (sym mk_mixed) f a b))\n      (ret r))))\n")
}

/// Runs the IPA self-test: checks HOF specialization, return-value SROA, gating, arity safety, `ipa-owner`,
/// mode-attr propagation (`no-loop-vec`, `acr-preempt`), `bmask` stripping, and AIR verifier.
/// Returns nil on success or a list of failing check names.
pub fn xa_air_ipa_selftest() -> Val {
    let pr = xa_air_parse_str(concat("(air-module st_ipa\n", concat(xa_air_ipa_st_src_a(), xa_air_ipa_st_src_b())));
    if al_truthy(&(xa_air_err_p(pr))) {
        vec![concat("ipa-parse: ", tail(pr).to_string())]
    } else {
        let m0 = tail(pr);
        let f1 = xa_air_ipa_spec_hof(xa_air_mod_funcs(m0), HashMap::new());
        let f2 = xa_air_ipa_ret_sroa(f1, HashMap::new());
        let f3 = xa_air_sroa_st_map(f2, None);
        let m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f3, xa_air_mod_attrs(m0));
        let v0 = xa_air_verify_mod(m0);
        let v1 = xa_air_verify_mod(m);
        let h1 = xa_air_opt_licm_st_find_fn(m, "__ipa_hof_1");
        let l0 = xa_air_opt_licm_st_find_fn(m, "__ipa_lam_0");
        let r0 = xa_air_opt_licm_st_find_fn(m, "__ipa_ret_0");
        let ma = xa_air_ipa_clone_attrs(vec!["entry"], vec!["loop-opt", "no-loop-vec", "acr-preempt"], "orig_fn");
        let bm = xa_air_ipa_drop_bmask(vec![vec!["bmask", 3], vec!["pure", true]], None);
        xa_air_opt_licm_st_fails(
            vec![
                xa_air_opt_licm_st_check((!head(v0).is_none()), "ipa-fixture-verify"),
                xa_air_opt_licm_st_check((!head(v1).is_none()), "ipa-out-verify"),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "call_hof_cap", "h.clo.new") == 0),
                    "ipa-hof-cap-clo-gone"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "call_hof_fn", "h.clo.new") == 0),
                    "ipa-hof-fn-clo-gone"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "__ipa_hof_1", "call.rt") == 0),
                    "ipa-hof-spec1-direct"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "__ipa_hof_2", "call.rt") == 0),
                    "ipa-hof-spec2-direct"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "call_hof_noattr", "h.clo.new") == 1),
                    "ipa-hof-noattr-kept"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "call_hof_arity", "h.clo.new") == 1),
                    "ipa-hof-wrong-arity-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(m, "use_pt", "l.alloc") == 0) &&
                        (xa_air_sroa_st_n(m, "__ipa_ret_0", "l.alloc") == 0)
                    ),
                    "ipa-ret-pt-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (xa_air_sroa_st_n(m, "use_pair", "h.cons") == 0) &&
                        (xa_air_sroa_st_n(m, "__ipa_ret_1", "h.cons") == 0)
                    ),
                    "ipa-ret-pair-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_sroa_st_n(m, "use_pt_esc", "l.alloc") == 0),
                    "ipa-ret-esc-not-rewritten"
                ),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "use_pt_noattr"), xa_air_opt_licm_st_find_fn(m0, "use_pt_noattr")),
                    "ipa-ret-noattr-untouched"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_licm_st_find_fn(m, "__ipa_ret_2")).is_none(),
                    "ipa-ret-mixed-not-cloned"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (!h1.is_none()) &&
                        (
                            (xa_air_v_get_attr(xa_air_fn_attrs(h1), "ipa-owner") == cons(true, "hof_loop")) &&
                            (
                                (!l0.is_none()) &&
                                (
                                    (xa_air_v_get_attr(xa_air_fn_attrs(l0), "ipa-owner") == cons(true, "lam_cap")) &&
                                    (
                                        (!r0.is_none()) &&
                                        (xa_air_v_get_attr(xa_air_fn_attrs(r0), "ipa-owner") == cons(true, "mk_pt_loop"))
                                    )
                                )
                            )
                        )
                    ),
                    "ipa-owner-attrs"
                ),
                xa_air_opt_licm_st_check(
                    if al_truthy(&(xa_air_opt_licm_tag_p(ma, "loop-opt"))) {
                        if al_truthy(&(xa_air_opt_licm_tag_p(ma, "no-loop-vec"))) {
                            if al_truthy(&(xa_air_opt_licm_tag_p(ma, "acr-preempt"))) {
                                (
                                    (!(al_truthy(&(xa_air_opt_licm_tag_p(ma, "entry"))))) &&
                                    (xa_air_v_get_attr(ma, "ipa-owner") == cons(true, "orig_fn"))
                                )
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    "ipa-clone-mode-attrs"
                ),
                xa_air_opt_licm_st_check(
                    ((xa_air_v_get_attr(bm, "bmask")).is_none() && (!(xa_air_v_get_attr(bm, "pure")).is_none())),
                    "ipa-drop-bmask"
                )
            ],
            None
        )
    }
}

/// Blocks of `rpo` (in order) passing the cheap tests both sandbox peelings (try-split-loop / -hdr) require: non-entry,
/// `sb == nil` entry state, >= 2 non-handler preds mixing `sb` states (pred-sb-mix), <= 8 insts ending in `br`. Both
/// skip every other block, so walking only these finds the same first match without per-block name-clash scans.
pub fn xa_air_opt_l_sbpos_split_cands(rpo: Val, blocks: Val, preds: Val, in_m: Val, out_m: Val, blkidx: Val, info: Val, acc: Val) -> Val {
    if rpo.is_none() {
        reverse(acc)
    } else {
        let b = head(rpo);
        let st = in_m.get(b);
        let ps = preds.get(b);
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let ok = (
            (!(b == 0)) &&
            (
                (!st.is_none()) &&
                (
                    (!(al_truthy(&(nth(0, st))))) &&
                    (
                        (!(al_eq(ps, sym("handler")))) &&
                        (
                            pairp(ps) &&
                            (
                                pairp(tail(ps)) &&
                                (
                                    (xa_air_blk_insts(blk).len() <= 8) &&
                                    (
                                        (!term.is_none()) &&
                                        (
                                            (xa_air_term_op(term).to_string() == "br") &&
                                            (!(xa_air_opt_l_sbpos_pred_sb_mix(ps, b, blocks, out_m, blkidx, info, None, None)).is_none())
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        );
        xa_air_opt_l_sbpos_split_cands(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, (if al_truthy(&(ok)) { cons(b, acc) } else { acc }))
    }
}

