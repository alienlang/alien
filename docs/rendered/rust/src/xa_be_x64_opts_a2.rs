// [Alien pure view (rust) | 100 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
pub fn xa_be_x64_stub_body(xs: Val, k: Val, acc: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 7) && (k > 0)) {
            cons(reverse(acc), nth(1, ins))
        } else if ((k >= 4) ||
            (op == 0) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 9) ||
            (op == 21) ||
            (op == 51) ||
            (op == 191) ||
            (op == 59) ||
            (op == 60) ||
            (op == 75) ||
            (op == 186)) {
            None
        } else {
            xa_be_x64_stub_body(tail(xs), al_wrap((k + 1)), cons(ins, acc))
        }
    }
}

/// Find possible hoistable stubs before allocating the full reference and fallthrough tables.
/// A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
// local
fn xa_be_x64_stub_candidates(xs: Val, prev_term: Val, keep_lbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = head(tail(ins));
                let sb = if (al_truthy(&(prev_term)) && al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) && (!(l == keep_lbl))) {
                    xa_be_x64_stub_body(rest, 0, None)
                } else {
                    None
                };
                let dst = (if al_truthy(&(sb)) { tail(sb) } else { None });
                xa_be_x64_stub_candidates(rest, None, keep_lbl, if (al_truthy(&(sb)) &&
                        al_truthy(&(xa_be_x64_peep_local_lbl_p(dst))) &&
                        (!(l == dst)) &&
                        (!(dst == keep_lbl))) {
                    cons(cons(l, sb), acc)
                } else {
                    acc
                })
            }
            7 | 8 | 21 | 60 => {
                xa_be_x64_stub_candidates(rest, true, keep_lbl, acc)
            }
            _ => {
                xa_be_x64_stub_candidates(rest, None, keep_lbl, acc)
            }
        }
    }
}

/// Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
/// Process them in source order so conflicting candidates keep the original winner.
// local
fn xa_be_x64_stub_collect(cands: Val, ref_cnt: Val, fall_m: Val, bad_m: Val, drop_m: Val, redir_m: Val, splice_m: Val, used_m: Val) -> Val {
    if cands.is_none() {
        vec![drop_m, redir_m, splice_m]
    } else {
        let entry = head(cands);
        let ls = head(entry);
        let sb = tail(entry);
        let lt = tail(sb);
        let sc = ref_cnt.get(ls);
        if ((!sc.is_none()) &&
            (sc >= 1) &&
            (ref_cnt.get(lt) == 1) &&
            (!fall_m.contains_key(ls)) &&
            (!bad_m.contains_key(ls)) &&
            (!used_m.contains_key(ls)) &&
            (!fall_m.contains_key(lt)) &&
            (!bad_m.contains_key(lt)) &&
            (!used_m.contains_key(lt))) {
            xa_be_x64_stub_collect(tail(cands), ref_cnt, fall_m, bad_m, map_put(drop_m, ls, true), map_put(redir_m, ls, lt), map_put(splice_m, lt, head(sb)), map_put(map_put(used_m, ls, true), lt, true))
        } else {
            xa_be_x64_stub_collect(tail(cands), ref_cnt, fall_m, bad_m, drop_m, redir_m, splice_m, used_m)
        }
    }
}

/// Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
pub fn xa_be_x64_stub_skip(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 7) {
        tail(xs)
    } else {
        xa_be_x64_stub_skip(tail(xs))
    }
}

/// Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
pub fn xa_be_x64_stub_rewrite(xs: Val, drop_m: Val, redir_m: Val, splice_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 0) && drop_m.contains_key(nth(1, ins))) {
            xa_be_x64_stub_rewrite(xa_be_x64_stub_skip(tail(xs)), drop_m, redir_m, splice_m, acc)
        } else if ((op == 0) && splice_m.contains_key(nth(1, ins))) {
            xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, xa_rev_prepend(splice_m.get(nth(1, ins)), cons(ins, acc)))
        } else if (((op == 5) || (op == 6)) && redir_m.contains_key(nth(2, ins))) {
            xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons(vec![op, nth(1, ins), redir_m.get(nth(2, ins))], acc))
        } else if (((op == 7) || (op == 8)) && redir_m.contains_key(nth(1, ins))) {
            xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons(vec![op, redir_m.get(nth(1, ins))], acc))
        } else {
            xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons(ins, acc))
        }
    }
}

/// Collect branch/address references and the only label shapes that may need CFG cleanup.
/// Keep candidate trampolines until all RIP-relative references are known, including forward ones.
// local
fn xa_be_x64_ddb_index(xs: Val, after_term: Val, all_m: Val, addr_m: Val, dead: Val, tramps: Val) -> Val {
    if xs.is_none() {
        vec![all_m, addr_m, dead, tramps]
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = nth(1, ins);
                if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    let next = (if rest.is_none() { None } else { head(rest) });
                    let dst = (if (pairp(next) && (head(next) == 7)) { nth(1, next) } else { None });
                    xa_be_x64_ddb_index(rest, after_term, all_m, addr_m, (if (al_truthy(&(after_term)) && (!all_m.contains_key(l))) { cons(l, dead) } else { dead }), if ((!dst.is_none()) && al_truthy(&(xa_be_x64_peep_local_lbl_p(dst))) && (!(l == dst))) {
                        map_put(tramps, l, dst)
                    } else {
                        tramps
                    })
                } else {
                    xa_be_x64_ddb_index(rest, None, all_m, addr_m, dead, tramps)
                }
            }
            5 | 6 | 7 | 8 | 15 | 16 | 17 | 47 => {
                let l = (if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) { nth(2, ins) } else { nth(1, ins) });
                let loc_p = xa_be_x64_peep_local_lbl_p(l);
                let all1 = if (al_truthy(&(loc_p)) && (!all_m.contains_key(l))) {
                    map_put(all_m, l, true)
                } else {
                    all_m
                };
                let addr1 = if (al_truthy(&(loc_p)) &&
                        ((op == 15) || (op == 16) || (op == 17) || (op == 47)) &&
                        (!addr_m.contains_key(l))) {
                    map_put(addr_m, l, true)
                } else {
                    addr_m
                };
                let dead1 = if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                };
                xa_be_x64_ddb_index(rest, ((op == 7) || (op == 8)), all1, addr1, dead1, tramps)
            }
            21 | 60 | 75 => {
                xa_be_x64_ddb_index(rest, true, all_m, addr_m, if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                }, tramps)
            }
            51 | 191 => {
                xa_be_x64_ddb_index(rest, after_term, all_m, addr_m, dead, tramps)
            }
            _ => {
                xa_be_x64_ddb_index(rest, None, all_m, addr_m, if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                }, tramps)
            }
        }
    }
}

/// xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
/// instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
// local
// !unique: sb: !i64-vec
fn xa_be_x64_ddb_index_bs(xs: Val, after_term: Val, all_m: Val, sb: Vec<i64>, lo: i64, hi: i64, addr_m: Val, dead: Val, tramps: Val) -> Val {
    if xs.is_none() {
        vec![all_m, addr_m, dead, tramps, sb]
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = nth(1, ins);
                if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    let next = (if rest.is_none() { None } else { head(rest) });
                    let dst = (if (pairp(next) && (head(next) == 7)) { nth(1, next) } else { None });
                    let dead1 = if (al_truthy(&(after_term)) &&
                            (!(al_truthy(&(if (numberp(l) && (l >= lo) && (l <= hi)) {
                                (al_vec_ref(sb, al_wrap((l - lo))) == 1)
                            } else {
                                all_m.contains_key(l)
                            }))))) {
                        cons(l, dead)
                    } else {
                        dead
                    };
                    xa_be_x64_ddb_index_bs(rest, after_term, all_m, sb, lo, hi, addr_m, dead1, if ((!dst.is_none()) && al_truthy(&(xa_be_x64_peep_local_lbl_p(dst))) && (!(l == dst))) {
                        map_put(tramps, l, dst)
                    } else {
                        tramps
                    })
                } else {
                    xa_be_x64_ddb_index_bs(rest, None, all_m, sb, lo, hi, addr_m, dead, tramps)
                }
            }
            5 | 6 | 7 | 8 | 15 | 16 | 17 | 47 => {
                let l = (if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) { nth(2, ins) } else { nth(1, ins) });
                let term_p = ((op == 7) || (op == 8));
                let dead1 = if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                };
                let addr_m1 = if ((op == 15) || (op == 16) || (op == 17) || (op == 47)) {
                    if (al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) && (!addr_m.contains_key(l))) {
                        map_put(addr_m, l, true)
                    } else {
                        addr_m
                    }
                } else {
                    addr_m
                };
                if (numberp(l) && (l >= lo) && (l <= hi)) {
                    xa_be_x64_ddb_index_bs(rest, term_p, all_m, i64_vec_set(sb, al_wrap((l - lo)), 1), lo, hi, addr_m1, dead1, tramps)
                } else {
                    xa_be_x64_ddb_index_bs(rest, term_p, if (al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) && (!all_m.contains_key(l))) {
                        map_put(all_m, l, true)
                    } else {
                        all_m
                    }, sb, lo, hi, addr_m1, dead1, tramps)
                }
            }
            21 | 60 | 75 => {
                xa_be_x64_ddb_index_bs(rest, true, all_m, sb, lo, hi, addr_m, if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                }, tramps)
            }
            51 | 191 => {
                xa_be_x64_ddb_index_bs(rest, after_term, all_m, sb, lo, hi, addr_m, dead, tramps)
            }
            _ => {
                xa_be_x64_ddb_index_bs(rest, None, all_m, sb, lo, hi, addr_m, if (al_truthy(&(after_term)) && (dead.is_none() || (!(al_eq(head(dead), sym("unlabeled-dead")))))) {
                    cons(sym("unlabeled-dead"), dead)
                } else {
                    dead
                }, tramps)
            }
        }
    }
}

/// Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs).
// local
// !unique: sb: !i64-vec, -> !i64-vec
fn xa_be_x64_ddb_seed_bits(ks: Val, sb: Vec<i64>, lo: i64, hi: i64) -> Vec<i64> {
    if ks.is_none() {
        sb
    } else if al_truthy(&({
        let k = head(ks);
        (numberp(k) && ((k >= lo) && (k <= hi)))
    })) {
        xa_be_x64_ddb_seed_bits(tail(ks), i64_vec_set(sb, al_wrap((head(ks) - lo)), 1), lo, hi)
    } else {
        xa_be_x64_ddb_seed_bits(tail(ks), sb, lo, hi)
    }
}

/// xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`).
pub fn xa_be_x64_ddb_unreferenced_bs_p(candidates: Val, refs: Val, sb: Val, lo: Val, hi: Val) -> Val {
    if candidates.is_none() {
        None
    } else if al_truthy(&({
        let c = head(candidates);
        (!(al_truthy(&(if (numberp(c) && (c >= lo) && (c <= hi)) {
            (al_vec_ref(sb, al_wrap((c - lo))) == 1)
        } else {
            refs.contains_key(c)
        }))))
    })) {
        true
    } else {
        xa_be_x64_ddb_unreferenced_bs_p(tail(candidates), refs, sb, lo, hi)
    }
}

/// If every candidate is referenced, no local block can trigger dead-block reachability.
// local
fn xa_be_x64_ddb_unreferenced_p(candidates: Val, refs: Val) -> Val {
    if candidates.is_none() {
        None
    } else if (!refs.contains_key(head(candidates))) {
        true
    } else {
        xa_be_x64_ddb_unreferenced_p(tail(candidates), refs)
    }
}

/// True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler).
pub fn xa_be_x64_ddb_root_lbls_p(lbls: Val, root_m: Val) -> Val {
    if lbls.is_none() {
        None
    } else if al_truthy(&({
        let l = nth(1, head(lbls));
        ((!al_truthy(&(xa_be_x64_peep_local_lbl_p(l)))) || root_m.contains_key(l))
    })) {
        true
    } else {
        xa_be_x64_ddb_root_lbls_p(tail(lbls), root_m)
    }
}

/// Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
/// then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
// !unique: reach: !map
pub fn xa_be_x64_ddb_seed(blks: Val, i: Val, nb: Val, root_m: Val, l2b: Val, work: Val, reach: HashMap<Val, Val>) -> Val {
    if (i >= nb) {
        xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach)
    } else if ((i == 0) || al_truthy(&(xa_be_x64_ddb_root_lbls_p(al_at(al_vec_ref(blks, i), 1), root_m)))) {
        xa_be_x64_ddb_seed(blks, al_wrap((i + 1)), nb, root_m, l2b, cons(i, work), map_put(reach, i, true))
    } else {
        xa_be_x64_ddb_seed(blks, al_wrap((i + 1)), nb, root_m, l2b, work, reach)
    }
}

/// Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids.
// !unique: reach: !map
pub fn xa_be_x64_ddb_bfs(blks: Val, nb: Val, l2b: Val, work: Val, reach: HashMap<Val, Val>) -> Val {
    if work.is_none() {
        reach
    } else {
        let bid = head(work);
        let b = al_vec_ref(blks, bid);
        xa_be_x64_ddb_bfs_ins(al_at(b, 2), al_at(b, 3), al_wrap((bid + 1)), blks, nb, l2b, tail(work), reach)
    }
}

/// Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`.
// local
// !unique: reach: !map
fn xa_be_x64_ddb_bfs_ins(rev_ins: Val, ft_p: Val, ft_id: Val, blks: Val, nb: Val, l2b: Val, work: Val, reach: HashMap<Val, Val>) -> Val {
    if rev_ins.is_none() {
        if (al_truthy(&(ft_p)) && (ft_id < nb) && (!reach.contains_key(ft_id))) {
            xa_be_x64_ddb_bfs(blks, nb, l2b, cons(ft_id, work), map_put(reach, ft_id, true))
        } else {
            xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach)
        }
    } else {
        let ins = head(rev_ins);
        let op = head(ins);
        let tgt = (if ((op == 5) || (op == 6)) { nth(2, ins) } else { (if ((op == 7) || (op == 8)) { nth(1, ins) } else { None }) });
        let tbid = (if tgt.is_none() { None } else { l2b.get(tgt) });
        if ((!tbid.is_none()) && (!reach.contains_key(tbid))) {
            xa_be_x64_ddb_bfs_ins(tail(rev_ins), ft_p, ft_id, blks, nb, l2b, cons(tbid, work), map_put(reach, tbid, true))
        } else {
            xa_be_x64_ddb_bfs_ins(tail(rev_ins), ft_p, ft_id, blks, nb, l2b, work, reach)
        }
    }
}

/// Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
/// that `lv-split` separated immediately before a reachable block header.
pub fn xa_be_x64_ddb_emit(blks: Val, i: Val, nb: Val, reach: Val, acc: Val) -> Val {
    if (i >= nb) {
        reverse(acc)
    } else if reach.contains_key(i) {
        let b = al_vec_ref(blks, i);
        let __th_1 = acc;
        let __th_2 = xa_rev_prepend(al_at(b, 1), __th_1);
        let __th_3 = xa_rev_prepend(reverse(al_at(b, 2)), __th_2);
        xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, __th_3)
    } else if ((al_wrap((i + 1)) < nb) &&
        reach.contains_key(al_wrap((i + 1))) &&
        al_truthy(&({
            let b = al_vec_ref(blks, i);
            (
                (al_at(b, 1)).is_none() &&
                ((al_at(b, 2) == vec![vec![51]]) || (al_at(b, 2) == vec![vec![191]]))
            )
        }))) {
        xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, cons(head(al_at(al_vec_ref(blks, i), 2)), acc))
    } else {
        xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, acc)
    }
}

/// Exclude address-taken trampoline labels and caller-supplied roots from threading.
// local
fn xa_be_x64_ddb_prune_tramps(labels: Val, root_m: Val, tramps: Val) -> Val {
    if labels.is_none() {
        tramps
    } else {
        let l = head(labels);
        xa_be_x64_ddb_prune_tramps(tail(labels), root_m, (if root_m.contains_key(l) { map_del(tramps, l) } else { tramps }))
    }
}

/// Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles).
pub fn xa_be_x64_ddb_resolve(lbl: Val, tramp_m: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (!tramp_m.contains_key(lbl))) {
        lbl
    } else {
        let nxt = tramp_m.get(lbl);
        if (nxt == lbl) {
            lbl
        } else {
            xa_be_x64_ddb_resolve(nxt, tramp_m, al_wrap((fuel - 1)))
        }
    }
}

/// Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`.
pub fn xa_be_x64_ddb_apply_tramps(xs: Val, tramp_m: Val, chg: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), chg)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 5) || (op == 6)) && tramp_m.contains_key(nth(2, ins))) {
            let nt = xa_be_x64_ddb_resolve(nth(2, ins), tramp_m, 8);
            if (nt == nth(2, ins)) {
                xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))
            } else {
                xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, true, cons(vec![op, nth(1, ins), nt], acc))
            }
        } else if (((op == 7) || (op == 8)) && tramp_m.contains_key(nth(1, ins))) {
            let nt = xa_be_x64_ddb_resolve(nth(1, ins), tramp_m, 8);
            if (nt == nth(1, ins)) {
                xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))
            } else {
                xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, true, cons(vec![op, nt], acc))
            }
        } else {
            xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))
        }
    }
}

/// Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
/// exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
/// verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
pub fn xa_be_x64_drop_dead_blks(ir: Val, ref0: Val) -> Val {
    if ir.is_none() {
        ir
    } else {
        let r0 = (if ref0.is_none() { HashMap::new() } else { ref0 });
        let rg = xa_be_x64_peep_def_lbl_span(ir, 0, 0, None);
        let bs_p = ((!rg.is_none()) && (al_wrap((tail(rg) - head(rg))) <= 65535));
        let lo = (if al_truthy(&(bs_p)) { head(rg) } else { 0 });
        let hi = (if al_truthy(&(bs_p)) { tail(rg) } else { -1 });
        let idx = if al_truthy(&(bs_p)) {
            xa_be_x64_ddb_index_bs(ir, None, r0, xa_be_x64_ddb_seed_bits((if (r0.len() == 0) { None } else { map_keys(r0) }), vec![0; (al_wrap((al_wrap((hi - lo)) + 1))) as usize], lo, hi), lo, hi, r0, None, HashMap::new())
        } else {
            xa_be_x64_ddb_index(ir, None, r0, r0, None, HashMap::new())
        };
        let tm0 = nth(3, idx);
        let tm = if (tm0.len() == 0) {
            tm0
        } else {
            xa_be_x64_ddb_prune_tramps(map_keys(tm0), nth(1, idx), tm0)
        };
        let tr = (if (tm.len() == 0) { cons(ir, None) } else { xa_be_x64_ddb_apply_tramps(ir, tm, None, None) });
        let ir1 = head(tr);
        if (!(al_truthy(&(tail(tr))) ||
            al_truthy(&(if al_truthy(&(bs_p)) {
                xa_be_x64_ddb_unreferenced_bs_p(nth(2, idx), nth(0, idx), nth(4, idx), lo, hi)
            } else {
                xa_be_x64_ddb_unreferenced_p(nth(2, idx), nth(0, idx))
            })))) {
            ir1
        } else {
            let sp = xa_be_x64_lv_split(ir1, None, None, 0, None, None, None, None, None, HashMap::new());
            let blks_raw = nth(0, sp);
            let l2b = nth(1, sp);
            if blks_raw.is_none() {
                ir1
            } else {
                let blks = xa_air_list_to_vec(blks_raw);
                let nb = blks.len();
                let reach = xa_be_x64_ddb_seed(blks, 0, nb, nth(1, idx), l2b, None, HashMap::new());
                if (reach.len() == nb) {
                    ir1
                } else {
                    xa_be_x64_ddb_emit(blks, 0, nb, reach, None)
                }
            }
        }
    }
}

/// Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
pub fn xa_be_x64_post_lv_br_clean(ir: Val, ref0: Val, cold_first: Val, counted_p: Val) -> Val {
    let keep_lbl = (if (pairp(cold_first) && (head(cold_first) == 0)) { nth(1, cold_first) } else { None });
    let bc1 = xa_be_x64_br_clean(ir);
    let ir1 = head(bc1);
    let cands = if al_truthy(&(tail(bc1))) {
        xa_be_x64_stub_candidates(ir1, None, keep_lbl, None)
    } else {
        None
    };
    let ir2 = if cands.is_none() {
        ir1
    } else {
        {
            let sc = xa_be_x64_stub_scan(ir1, None, HashMap::new(), HashMap::new(), ref0);
            let col = xa_be_x64_stub_collect(cands, nth(0, sc), nth(1, sc), nth(2, sc), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
            if ((nth(0, col)).len() == 0) {
                ir1
            } else {
                head(xa_be_x64_br_clean(xa_be_x64_stub_rewrite(ir1, nth(0, col), nth(1, col), nth(2, col), None)))
            }
        }
    };
    xa_be_x64_drop_dead_blks(ir2, if keep_lbl.is_none() {
        ref0
    } else {
        map_put((if ref0.is_none() { HashMap::new() } else { ref0 }), keep_lbl, true)
    })
}

/// Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
pub fn xa_be_x64_dss_mark_span(off: Val, n: Val, used_m: Val) -> Val {
    if (n <= 0) {
        used_m
    } else {
        xa_be_x64_dss_mark_span(al_wrap((off + 8)), al_wrap((n - 8)), (if used_m.contains_key(off) { used_m } else { map_put(used_m, off, true) }))
    }
}

/// Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`.
// local
fn xa_be_x64_dss_nhr_q(q: Val, used_m: Val) -> Val {
    if ((q >= 2) && (q <= 6)) {
        map_put(used_m, al_wrap((0 - al_wrap((q << 3)))), true)
    } else {
        used_m
    }
}

/// Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
/// trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
// local
fn xa_be_x64_dss_nhr_mark(h: Val, used_m: Val) -> Val {
    if (numberp(h) && ((h & -256) == 1515870720)) {
        xa_be_x64_dss_nhr_q((h & 15), xa_be_x64_dss_nhr_q(((h >> 4) & 15), used_m))
    } else {
        used_m
    }
}

/// Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
/// xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
pub fn xa_be_x64_dss_scan(xs: Val, used_m: Val) -> Val {
    if xs.is_none() {
        used_m
    } else {
        let ins = head(xs);
        let op = head(ins);
        match op {
            20 => {
                xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_nhr_mark(nth(1, ins), used_m))
            }
            2 | 38 | 135 | 143 | 245 => {
                if (nth(2, ins) == 5) {
                    let off = nth(3, ins);
                    if (off < 0) {
                        if (!((off & 7) == 0)) {
                            sym("bail")
                        } else {
                            xa_be_x64_dss_scan(tail(xs), (if used_m.contains_key(off) { used_m } else { map_put(used_m, off, true) }))
                        }
                    } else {
                        xa_be_x64_dss_scan(tail(xs), used_m)
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            95 | 114 => {
                if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
                    if (!((nth(3, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), map_put(used_m, nth(3, ins), true))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            81 | 97 | 111 | 126 | 134 | 171 => {
                if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
                    if (!((nth(3, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(3, ins), 16, used_m))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            106 | 121 | 127 => {
                if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
                    if (!((nth(3, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(3, ins), 32, used_m))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            98 | 151 => {
                if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
                    if (!((nth(2, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(2, ins), 16, used_m))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            107 | 122 | 128 => {
                if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
                    if (!((nth(2, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(2, ins), 32, used_m))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            39 | 136 | 144 | 96 | 115 => {
                if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
                    if (!((nth(2, ins) & 7) == 0)) {
                        sym("bail")
                    } else {
                        xa_be_x64_dss_scan(tail(xs), map_put(used_m, nth(2, ins), true))
                    }
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            14 | 148 => {
                if ((nth(2, ins) == 5) && ((if (op == 14) { nth(3, ins) } else { nth(5, ins) }) < 0)) {
                    sym("bail")
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            40 | 42 | 44 | 187 | 196 | 197 | 120 | 246 | 247 => {
                if (nth(2, ins) == 5) {
                    sym("bail")
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            41 | 43 | 45 | 188 | 190 | 248 | 72 | 73 | 74 => {
                if (nth(1, ins) == 5) {
                    sym("bail")
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            210 => {
                if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
                    sym("bail")
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            211 => {
                if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
                    sym("bail")
                } else {
                    xa_be_x64_dss_scan(tail(xs), used_m)
                }
            }
            _ => {
                xa_be_x64_dss_scan(tail(xs), used_m)
            }
        }
    }
}

/// Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
pub fn xa_be_x64_dss_filter(xs: Val, gc_floor: Val, safe_slot_min: Val, used_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 3) || (op == 142)) &&
            (nth(1, ins) == 5) &&
            al_truthy(&({
                let off = nth(2, ins);
                ((off < gc_floor) && ((off >= safe_slot_min) && (!used_m.contains_key(off))))
            }))) {
            xa_be_x64_dss_filter(tail(xs), gc_floor, safe_slot_min, used_m, acc)
        } else {
            xa_be_x64_dss_filter(tail(xs), gc_floor, safe_slot_min, used_m, cons(ins, acc))
        }
    }
}

/// Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
pub fn xa_be_x64_dead_slot_stores(ir: Val, fr: Val, safe_slot_min: Val, has_fp_get_p: Val) -> Val {
    let gc_floor = if al_truthy(&(xa_be_x64_fr_counted_p(fr))) {
        al_wrap((-8 - al_wrap((8 * xa_be_x64_fr_n_tot(fr)))))
    } else {
        -8
    };
    if (al_truthy(&(has_fp_get_p)) ||
        al_truthy(&(xa_be_x64_fr_frameless_p(fr))) ||
        (safe_slot_min >= gc_floor) ||
        (al_wrap((0 - xa_be_x64_fr_tot_bytes(fr))) >= gc_floor)) {
        ir
    } else {
        let used_m = xa_be_x64_dss_scan(ir, HashMap::new());
        if (al_eq(used_m, sym("bail")) ||
            (!(al_truthy(&(xa_be_x64_dss_any_dead_p(ir, gc_floor, safe_slot_min, used_m)))))) {
            ir
        } else {
            xa_be_x64_dss_filter(ir, gc_floor, safe_slot_min, used_m, None)
        }
    }
}

/// True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list).
pub fn xa_be_x64_dss_any_dead_p(xs: Val, gc_floor: Val, safe_slot_min: Val, used_m: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        let op = head(ins);
        if ((op == 3) || (op == 142)) {
            if (nth(1, ins) == 5) {
                {
                    let off = nth(2, ins);
                    ((off < gc_floor) && ((off >= safe_slot_min) && (!used_m.contains_key(off))))
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_x64_dss_any_dead_p(tail(xs), gc_floor, safe_slot_min, used_m)
    }
}

/// Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
pub fn xa_be_x64_lcse_kill(lm: Val, r: Val, acc: Val) -> Val {
    if lm.is_none() {
        acc
    } else if ((head(head(lm)) == r) || (head(tail(head(lm))) == r)) {
        xa_be_x64_lcse_kill(tail(lm), r, acc)
    } else {
        xa_be_x64_lcse_kill(tail(lm), r, cons(head(lm), acc))
    }
}

/// One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
/// lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
/// drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
pub fn xa_be_x64_ll_prescan(xs: Val, n: Val, a16: Val, jm: Val) -> Val {
    if xs.is_none() {
        vec![a16, (n <= 0), jm]
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 7) {
            xa_be_x64_ll_prescan(tail(xs), n, a16, map_put(jm, nth(1, ins), true))
        } else if ((op == 51) || (op == 191)) {
            xa_be_x64_ll_prescan(tail(xs), n, true, jm)
        } else if ((op == 14) &&
            (!(nth(1, ins) == nth(2, ins))) &&
            (!(nth(2, ins) == 4)) &&
            (!(nth(2, ins) == 5))) {
            xa_be_x64_ll_prescan(tail(xs), al_wrap((n - 1)), a16, jm)
        } else {
            xa_be_x64_ll_prescan(tail(xs), n, a16, jm)
        }
    }
}

/// Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
/// exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
/// fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
/// transfers, calls and any instruction whose GPR writes are not known exactly.
pub fn xa_be_x64_lea_cse(xs: Val, ref_: Val, lm: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 1) || (op == 2) || (op == 4)) {
            xa_be_x64_lea_cse(r1, ref_, (if lm.is_none() { lm } else { xa_be_x64_lcse_kill(lm, nth(1, ins), None) }), cons(ins, acc))
        } else if (op == 3) {
            xa_be_x64_lea_cse(r1, ref_, lm, cons(ins, acc))
        } else if (op == 0) {
            xa_be_x64_lea_cse(r1, ref_, if (ref_.contains_key(nth(1, ins)) || (!(al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, ins))))))) {
                None
            } else {
                lm
            }, cons(ins, acc))
        } else if al_truthy(&({
            match op {
                5 | 6 | 10 | 13 | 22 | 28 | 51 | 191 | 91 => {
                    true
                }
                _ => {
                    None
                }
            }
        })) {
            xa_be_x64_lea_cse(r1, ref_, lm, cons(ins, acc))
        } else if (op == 14) {
            let d = nth(1, ins);
            let b = nth(2, ins);
            let disp = nth(3, ins);
            if ((!(d == b)) &&
                (!(b == 4)) &&
                (!(b == 5)) &&
                al_truthy(&({
                    let h = xa_be_x64_peep_al_get(d, lm);
                    (pairp(h) && ((head(h) == b) && (tail(h) == disp)))
                }))) {
                xa_be_x64_lea_cse(r1, ref_, lm, acc)
            } else if ((d == b) || (b == 4) || (b == 5) || (d == 4) || (d == 5)) {
                xa_be_x64_lea_cse(r1, ref_, xa_be_x64_lcse_kill(lm, d, None), cons(ins, acc))
            } else {
                xa_be_x64_lea_cse(r1, ref_, cons(cons(d, cons(b, disp)), xa_be_x64_lcse_kill(lm, d, None)), cons(ins, acc))
            }
        } else if al_truthy(&({
            match op {
                39 | 41 | 43 | 45 | 188 | 190 | 248 | 71 | 96 | 98 | 107 | 115 | 122 | 128 | 136 | 142 | 144 | 150 | 151 => {
                    true
                }
                _ => {
                    None
                }
            }
        })) {
            xa_be_x64_lea_cse(r1, ref_, lm, cons(ins, acc))
        } else if (al_truthy(&(xa_be_x64_peep_single_gpr_def_p(op))) || (op == 163)) {
            xa_be_x64_lea_cse(r1, ref_, (if lm.is_none() { lm } else { xa_be_x64_lcse_kill(lm, nth(1, ins), None) }), cons(ins, acc))
        } else if ((op == 76) || (op == 140) || (op == 145)) {
            xa_be_x64_lea_cse(r1, ref_, (if lm.is_none() { lm } else { xa_be_x64_lcse_kill(lm, nth(2, ins), None) }), cons(ins, acc))
        } else if al_truthy(&({
            match op {
                79 | 81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 92 | 94 | 95 | 97 | 99 | 100 | 101 | 102 | 105 | 106 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 116 | 117 | 118 | 119 | 121 | 123 | 124 | 125 | 126 | 127 | 129 | 130 | 131 | 133 | 134 | 152 | 153 | 154 | 155 | 156 | 157 | 158 | 159 | 160 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 171 | 172 | 173 | 174 | 175 | 176 | 179 | 180 | 181 | 184 | 185 | 192 | 193 | 194 | 195 | 196 | 197 | 198 | 199 | 200 | 201 | 202 | 203 | 204 | 205 | 206 | 208 | 209 | 210 | 211 | 212 | 213 | 214 | 215 | 216 | 217 | 218 | 219 | 220 | 221 | 222 | 223 | 224 | 225 | 226 => {
                    true
                }
                _ => {
                    None
                }
            }
        })) {
            xa_be_x64_lea_cse(r1, ref_, lm, cons(ins, acc))
        } else {
            xa_be_x64_lea_cse(r1, ref_, None, cons(ins, acc))
        }
    }
}

/// True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
pub fn xa_be_x64_invertible_cc_p(cc: Val) -> Val {
    (
        stringp(cc) &&
        (
            (cc == "e") ||
            (
                (cc == "ne") ||
                (
                    (cc == "l") ||
                    (
                        (cc == "ge") ||
                        (
                            (cc == "le") ||
                            (
                                (cc == "g") ||
                                (
                                    (cc == "b") ||
                                    (
                                        (cc == "ae") ||
                                        (
                                            (cc == "be") ||
                                            ((cc == "a") || ((cc == "o") || ((cc == "no") || ((cc == "s") || (cc == "ns")))))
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
}

/// True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
/// branch, call, return, pause, syscall, data or alignment directive.
pub fn xa_be_x64_rot_plain_op_p(op: Val) -> Val {
    match op {
        0 | 5 | 6 | 7 | 8 | 9 | 21 | 46 | 47 | 48 | 49 | 50 | 51 | 191 | 53 | 59 | 60 | 75 | 186 => {
            None
        }
        _ => {
            true
        }
    }
}

/// Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
/// invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
/// `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
pub fn xa_be_x64_rot_hdr(xs: Val, k: Val, acc: Val) -> Val {
    if (xs.is_none() || (k > 12)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 5) &&
            (k > 0) &&
            al_truthy(&(xa_be_x64_invertible_cc_p(nth(1, ins)))) &&
            al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(2, ins)))) &&
            pairp(tail(xs)) &&
            (head(head(tail(xs))) == 0) &&
            al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, head(tail(xs)))))) &&
            (!(nth(1, head(tail(xs))) == nth(2, ins)))) {
            vec![acc, nth(1, ins), nth(2, ins), nth(1, head(tail(xs))), tail(tail(xs))]
        } else if al_truthy(&(xa_be_x64_rot_plain_op_p(op))) {
            xa_be_x64_rot_hdr(tail(xs), al_wrap((k + 1)), cons(ins, acc))
        } else {
            None
        }
    }
}

/// Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
/// calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
pub fn xa_be_x64_rot_last_back(xs: Val, h: Val, cold_first: Val, i: Val, calls: Val, best: Val) -> Val {
    if (xs.is_none() ||
        (pairp(cold_first) && al_eq(head(head(xs)), head(cold_first)) && (head(xs) == cold_first))) {
        best
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 7) && (nth(1, ins) == h)) {
            xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), calls, vec![i, calls])
        } else if ((op == 9) || (op == 59)) {
            xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), al_wrap((calls + 1)), best)
        } else {
            xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), calls, best)
        }
    }
}

/// Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
pub fn xa_be_x64_rot_split(xs: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        cons(acc, xs)
    } else {
        xa_be_x64_rot_split(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))
    }
}

/// True when the last emitted instruction `(car acc)` can fall through into what follows it.
pub fn xa_be_x64_rot_falls_p(acc: Val) -> Val {
    if acc.is_none() {
        true
    } else {
        let op = head(head(acc));
        (!((op == 7) || (op == 8) || (op == 21) || (op == 60)))
    }
}

/// Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
/// `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
/// jump back.
pub fn xa_be_x64_rot_latches(rev: Val, h: Val, rtest: Val, inv_cc: Val, b1: Val, e_lbl: Val, acc: Val) -> Val {
    if rev.is_none() {
        acc
    } else if ((head(head(rev)) == 7) && (nth(1, head(rev)) == h)) {
        xa_be_x64_rot_latches(tail(rev), h, rtest, inv_cc, b1, e_lbl, xa_rev_prepend(rtest, cons(vec![5, inv_cc, b1], cons(vec![7, e_lbl], acc))))
    } else {
        xa_be_x64_rot_latches(tail(rev), h, rtest, inv_cc, b1, e_lbl, cons(head(rev), acc))
    }
}

/// Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
///   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
/// Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
/// fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
/// now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
/// their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
/// edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
/// region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
pub fn xa_be_x64_rotate_loops(xs: Val, ref_: Val, cold_first: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), ref_)
    } else if ((head(head(xs)) == 51) &&
        pairp(tail(xs)) &&
        (head(head(tail(xs))) == 0) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, head(tail(xs))))))) {
        let h = nth(1, head(tail(xs)));
        let hdr = xa_be_x64_rot_hdr(tail(tail(xs)), 0, None);
        let scan_from = (if hdr.is_none() { tail(tail(xs)) } else { nth(4, hdr) });
        let lb = xa_be_x64_rot_last_back(scan_from, h, cold_first, 0, 0, None);
        if ((!lb.is_none()) && (nth(1, lb) > 0)) {
            xa_be_x64_rotate_loops(tail(xs), ref_, cold_first, acc)
        } else if (hdr.is_none() || lb.is_none()) {
            xa_be_x64_rotate_loops(tail(xs), ref_, cold_first, cons(head(xs), acc))
        } else {
            let cc = nth(1, hdr);
            let e_lbl = nth(2, hdr);
            let b1 = nth(3, hdr);
            let sp = xa_be_x64_rot_split(nth(4, hdr), nth(0, lb), None);
            let tail_2 = tail(tail(sp));
            let acc1 = (if al_truthy(&(xa_be_x64_rot_falls_p(acc))) { cons(vec![7, h], acc) } else { acc });
            let acc2 = cons(vec![0, b1], cons(vec![51], acc1));
            let inv = xa_be_x64_invert_cc(cc);
            let body = if al_truthy(&(xa_be_x64_list_longer_p(nth(0, hdr), 6))) {
                reverse(head(sp))
            } else {
                xa_be_x64_rot_latches(head(sp), h, nth(0, hdr), inv, b1, e_lbl, None)
            };
            let moved = cons(vec![0, h], xa_rev_prepend(nth(0, hdr), cons(vec![5, inv, b1], cons(vec![7, e_lbl], tail_2))));
            xa_be_x64_rotate_loops(xa_append_fast(body, moved), map_put(ref_, b1, true), cold_first, acc2)
        }
    } else {
        xa_be_x64_rotate_loops(tail(xs), ref_, cold_first, cons(head(xs), acc))
    }
}

/// True when list `xs` has more than `n` elements (stops after n + 1).
pub fn xa_be_x64_list_longer_p(xs: Val, n: Val) -> Val {
    if xs.is_none() {
        None
    } else if (n <= 0) {
        true
    } else {
        xa_be_x64_list_longer_p(tail(xs), al_wrap((n - 1)))
    }
}

/// True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps.
// local
fn xa_be_x64_tight_b1_p(xs: Val, h: Val, k: Val) -> Val {
    if (xs.is_none() || (k <= 0)) {
        None
    } else if ((head(head(xs)) == 7) && (nth(1, head(xs)) == h)) {
        true
    } else if al_truthy(&({
        let op = head(head(xs));
        ((op == 9) || ((op == 59) || (op == 60)))
    })) {
        None
    } else {
        xa_be_x64_tight_b1_p(tail(xs), h, al_wrap((k - 1)))
    }
}

/// Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
/// into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
pub fn xa_be_x64_dup_back_edges(xs: Val, hdrs: Val, seen: Val, cold_first: Val, in_cold: Val, acc: Val, ref_: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), ref_)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let cold1 = if al_truthy(&(in_cold)) {
            in_cold
        } else {
            (pairp(cold_first) && (al_eq(head(ins), head(cold_first)) && (ins == cold_first)))
        };
        if al_truthy(&(cold1)) {
            cons(xa_rev_prepend(acc, xs), ref_)
        } else if ((op == 0) && hdrs.contains_key(nth(1, ins))) {
            let lbl = nth(1, ins);
            let b1 = nth(3, hdrs.get(lbl));
            let s0 = map_put(seen, lbl, true);
            let s1 = if (s0.contains_key(sym("no-align")) || al_eq(s0.get(b1), true)) {
                s0
            } else {
                map_put(s0, b1, cons(sym("b1"), lbl))
            };
            xa_be_x64_dup_back_edges(tail(xs), hdrs, s1, cold_first, cold1, cons(ins, acc), ref_)
        } else if ((op == 0) &&
            pairp(seen.get(nth(1, ins))) &&
            al_eq(head(seen.get(nth(1, ins))), sym("b1")) &&
            (!(pairp(acc) && ((head(head(acc)) == 51) || (head(head(acc)) == 191)))) &&
            al_truthy(&(xa_be_x64_tight_b1_p(tail(xs), tail(seen.get(nth(1, ins))), 64)))) {
            xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, cons(ins, cons(vec![51], acc)), ref_)
        } else if ((op == 7) && (!al_truthy(&(cold1))) && al_eq(seen.get(nth(1, ins)), true)) {
            let h = hdrs.get(nth(1, ins));
            let b1 = nth(3, h);
            let acc1 = cons(
                vec![7, nth(2, h)],
                cons(vec![5, xa_be_x64_invert_cc(nth(1, h)), b1], xa_append_fast(nth(0, h), acc))
            );
            xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, acc1, map_put(ref_, b1, true))
        } else {
            xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, cons(ins, acc), ref_)
        }
    }
}

/// One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
/// loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
/// test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
/// small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
/// included). Headers stop at `cold-first` (rotation never moves cold code); return
/// blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
/// duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
/// Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
/// it collected here changes and none appears. Returns `(hdrs . rets)`.
// local
fn xa_be_x64_hdr_ret_scan(xs: Val, cold_first: Val, prev_op: i64, in_cold: Val, jm: Val, hdrs: Val, rets: Val) -> Val {
    if xs.is_none() {
        cons(hdrs, rets)
    } else {
        let ins = head(xs);
        let cold1 = if al_truthy(&(in_cold)) {
            in_cold
        } else {
            (pairp(cold_first) && (al_eq(head(ins), head(cold_first)) && (ins == cold_first)))
        };
        if ((head(ins) == 0) && al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, ins))))) {
            let lbl = nth(1, ins);
            let tgt_p = jm.contains_key(lbl);
            let hdr = if (al_truthy(&(cold1)) || (prev_op == 51) || (!al_truthy(&(tgt_p)))) {
                None
            } else {
                xa_be_x64_rot_hdr(tail(xs), 0, None)
            };
            let body = xa_be_x64_ret_body(tail(xs), 0, None);
            xa_be_x64_hdr_ret_scan(tail(xs), cold_first, 0, cold1, jm, if ((!hdr.is_none()) && (!(al_truthy(&(xa_be_x64_list_longer_p(nth(0, hdr), 6)))))) {
                map_put(hdrs, lbl, vec![nth(0, hdr), nth(1, hdr), nth(2, hdr), nth(3, hdr)])
            } else {
                hdrs
            }, (if body.is_none() { rets } else { map_put(rets, lbl, body) }))
        } else {
            xa_be_x64_hdr_ret_scan(tail(xs), cold_first, head(ins), cold1, jm, hdrs, rets)
        }
    }
}

/// Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
/// may copy, so no edge is lost by duplicating a block that only ends a function path.
// local
fn xa_be_x64_rets_for_tgts(ks: Val, rets: Val, jm: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        xa_be_x64_rets_for_tgts(tail(ks), rets, jm, (if jm.contains_key(k) { map_put(m, k, rets.get(k)) } else { m }))
    }
}

/// Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
pub fn xa_be_x64_ret_body(xs: Val, k: Val, acc: Val) -> Val {
    if (xs.is_none() || (k > 4)) {
        None
    } else if (head(head(xs)) == 21) {
        reverse(cons(head(xs), acc))
    } else if al_truthy(&(xa_be_x64_rot_plain_op_p(head(head(xs))))) {
        xa_be_x64_ret_body(tail(xs), al_wrap((k + 1)), cons(head(xs), acc))
    } else {
        None
    }
}

/// Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
pub fn xa_be_x64_dup_ret_jumps(xs: Val, rets: Val, cold_first: Val, in_cold: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let cold1 = if al_truthy(&(in_cold)) {
            in_cold
        } else {
            (pairp(cold_first) && (al_eq(head(ins), head(cold_first)) && (ins == cold_first)))
        };
        if al_truthy(&(cold1)) {
            xa_rev_prepend(acc, xs)
        } else if ((head(ins) == 7) && rets.contains_key(nth(1, ins))) {
            xa_be_x64_dup_ret_jumps(tail(xs), rets, cold_first, cold1, xa_rev_prepend(rets.get(nth(1, ins)), acc))
        } else {
            xa_be_x64_dup_ret_jumps(tail(xs), rets, cold_first, cold1, cons(ins, acc))
        }
    }
}

/// Collect local jump/address references for liveness label stripping. Global labels are never stripped.
pub fn xa_be_x64_collect_ref_lbls(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let ins = head(xs);
        let op = head(ins);
        match op {
            5 | 6 | 15 | 16 => {
                let lbl = nth(2, ins);
                xa_be_x64_collect_ref_lbls(tail(xs), (if al_truthy(&(xa_be_x64_peep_local_lbl_p(lbl))) { map_put(m, lbl, true) } else { m }))
            }
            7 | 8 | 17 | 47 => {
                let lbl = head(tail(ins));
                xa_be_x64_collect_ref_lbls(tail(xs), (if al_truthy(&(xa_be_x64_peep_local_lbl_p(lbl))) { map_put(m, lbl, true) } else { m }))
            }
            _ => {
                xa_be_x64_collect_ref_lbls(tail(xs), m)
            }
        }
    }
}

/// Collect the labels targeted by an unconditional `(7 L)` into map `m`.
pub fn xa_be_x64_jmp_tgts(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else if (head(head(xs)) == 7) {
        xa_be_x64_jmp_tgts(tail(xs), map_put(m, nth(1, head(xs)), true))
    } else {
        xa_be_x64_jmp_tgts(tail(xs), m)
    }
}

/// Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
pub fn xa_be_x64_hdr_exits(ks: Val, hdrs: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_be_x64_hdr_exits(tail(ks), hdrs, map_put(m, nth(2, hdrs.get(head(ks))), true))
    }
}

/// Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
/// loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
/// `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
/// (`eq`) when nothing applied.
pub fn xa_be_x64_loop_layout(xs: Val, ref_: Val, cold_first: Val, has51_p: Val, jm0: Val) -> Val {
    let rot = if al_truthy(&(has51_p)) {
        xa_be_x64_rotate_loops(xs, ref_, cold_first, None)
    } else {
        cons(xs, ref_)
    };
    let jm = (if al_truthy(&(has51_p)) { xa_be_x64_jmp_tgts(head(rot), HashMap::new()) } else { jm0 });
    let hr = if (jm.len() == 0) {
        cons(jm, jm)
    } else {
        xa_be_x64_hdr_ret_scan(head(rot), cold_first, 0, None, jm, HashMap::new(), HashMap::new())
    };
    let hdrs = head(hr);
    let rets0 = tail(hr);
    let no_hdr = (hdrs.len() == 0);
    let dup = if al_truthy(&(no_hdr)) {
        rot
    } else {
        xa_be_x64_dup_back_edges(head(rot), hdrs, if (pairp(xs) &&
                (head(head(xs)) == 0) &&
                stringp(nth(1, head(xs))) &&
                al_truthy(&(string_eq_at(nth(1, head(xs)), 0, "rt_")))) {
            map_put(HashMap::new(), sym("no-align"), true)
        } else {
            HashMap::new()
        }, cold_first, None, None, tail(rot))
    };
    let jm2 = (if al_truthy(&(no_hdr)) { jm } else { xa_be_x64_hdr_exits(map_keys(hdrs), hdrs, jm) });
    let rets = if (jm2.len() == 0) {
        jm2
    } else {
        xa_be_x64_rets_for_tgts(map_keys(rets0), rets0, jm2, HashMap::new())
    };
    if (rets.len() == 0) {
        dup
    } else {
        cons(xa_be_x64_dup_ret_jumps(head(dup), rets, cold_first, None, None), tail(dup))
    }
}

/// Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
/// Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
// local
fn xa_be_x64_fcs_write_cs_mask(ins: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 3 | 5 | 6 | 7 | 8 | 9 | 10 | 13 | 17 | 18 | 20 | 21 | 22 | 28 | 39 | 41 | 43 | 45 | 50 | 51 | 52 | 63 | 64 | 65 | 66 | 238 | 71 | 75 | 79 | 81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 94 | 95 | 96 | 97 | 98 | 99 | 100 | 101 | 102 | 105 | 106 | 107 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 115 | 116 | 117 | 118 | 119 | 121 | 122 | 123 | 124 | 125 | 126 | 127 | 128 | 129 | 130 | 131 | 133 | 134 | 136 | 142 | 144 | 150 | 151 | 152 | 153 | 154 | 155 | 156 | 157 | 158 | 159 | 160 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 171 | 172 | 173 | 174 | 175 | 176 | 178 | 179 | 180 | 181 | 184 | 185 | 186 | 188 | 190 | 191 | 192 | 248 | 193 | 194 | 195 | 196 | 197 | 198 | 199 | 200 | 201 | 202 | 203 | 204 | 205 | 206 | 208 | 209 | 210 | 211 | 212 | 213 | 214 | 215 | 216 | 217 | 218 | 219 | 220 | 221 | 222 | 223 | 224 | 225 | 226 => {
            0
        }
        1 | 2 | 4 | 11 | 12 | 14 | 15 | 16 | 19 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 207 | 139 | 141 | 143 | 148 | 163 | 177 | 183 | 187 | 189 | 245 | 246 | 247 => {
            let r = nth(1, ins);
            if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
                al_wrap((1 << (r & 63)))
            } else {
                0
            }
        }
        76 | 140 | 145 => {
            let r = nth(2, ins);
            if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
                al_wrap((1 << (r & 63)))
            } else {
                0
            }
        }
        72 | 73 | 74 => {
            let r = nth(3, ins);
            if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
                al_wrap((1 << (r & 63)))
            } else {
                0
            }
        }
        _ => {
            61448
        }
    }
}

/// Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil.
pub fn xa_be_x64_fcs_split_pro(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 0) {
        xa_be_x64_fcs_split_pro(tail(xs), cons(head(xs), acc))
    } else if ((head(xs) == vec![18, 5]) &&
        pairp(tail(xs)) &&
        (head(tail(xs)) == vec![1, 5, 4]) &&
        pairp(tail(tail(xs))) &&
        pairp(head(tail(tail(xs)))) &&
        (head(head(tail(tail(xs)))) == 20)) {
        let a1 = cons(head(tail(tail(xs))), cons(head(tail(xs)), cons(head(xs), acc)));
        let r0 = tail(tail(tail(xs)));
        let has_sub = (pairp(r0) && (pairp(head(r0)) && ((head(head(r0)) == 12) && (nth(1, head(r0)) == 4))));
        let a2 = (if al_truthy(&(has_sub)) { cons(head(r0), a1) } else { a1 });
        let r1 = (if al_truthy(&(has_sub)) { tail(r0) } else { r0 });
        xa_be_x64_fcs_match_saves(r1, HashMap::new(), None, a2)
    } else {
        None
    }
}

/// Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`.
// local
fn xa_be_x64_fcs_match_saves(xs: Val, seen: Val, saves: Val, acc: Val) -> Val {
    if (pairp(xs) &&
        pairp(head(xs)) &&
        (head(head(xs)) == 3) &&
        (nth(1, head(xs)) == 5) &&
        (nth(2, head(xs)) < -8) &&
        al_truthy(&({
            let r = nth(3, head(xs));
            (
                ((r == 3) || ((r == 12) || ((r == 13) || ((r == 14) || (r == 15))))) &&
                (!seen.contains_key(r))
            )
        }))) {
        let off = nth(2, head(xs));
        let r = nth(3, head(xs));
        xa_be_x64_fcs_match_saves(tail(xs), map_put(seen, r, true), cons(cons(off, r), saves), cons(head(xs), acc))
    } else if saves.is_none() {
        None
    } else {
        vec![acc, reverse(saves), xs]
    }
}

/// Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
/// and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
// local
fn xa_be_x64_fcs_scan_entry(xs: Val, ref_lbls: Val, saved_cs: Val, saved_offs: Val, safe_min: Val, val_m: Val, slot_m: Val, cs_m: Val, cs_ord: Val, acc: Val) -> Val {
    if xs.is_none() {
        vec![acc, slot_m, cs_m, xs, reverse(cs_ord)]
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 0) && (!(ref_lbls.contains_key(nth(1, ins))))) {
            xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, val_m, slot_m, cs_m, cs_ord, cons(ins, acc))
        } else if ((op == 3) &&
            (nth(1, ins) == 5) &&
            (nth(2, ins) < -8) &&
            (nth(2, ins) >= safe_min) &&
            (!(saved_offs.contains_key(nth(2, ins)))) &&
            (!(nth(3, ins) == 4)) &&
            (!(nth(3, ins) == 5))) {
            let off = nth(2, ins);
            let src = nth(3, ins);
            let orig = (if val_m.contains_key(src) { val_m.get(src) } else { src });
            let sm1 = map_put(slot_m, off, (if slot_m.contains_key(off) { -1 } else { orig }));
            xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, val_m, sm1, cs_m, cs_ord, cons(ins, acc))
        } else if ((op == 1) &&
            (!(nth(1, ins) == 4)) &&
            (!(nth(1, ins) == 5)) &&
            (!(nth(2, ins) == 4)) &&
            (!(nth(2, ins) == 5))) {
            let dst = nth(1, ins);
            let src = nth(2, ins);
            let orig = (if val_m.contains_key(src) { val_m.get(src) } else { src });
            let vm1 = map_put(val_m, dst, orig);
            let is_cs = saved_cs.contains_key(dst);
            let cm1 = if al_truthy(&(is_cs)) {
                map_put(cs_m, dst, (if cs_m.contains_key(dst) { -1 } else { orig }))
            } else {
                cs_m
            };
            let co1 = (if (al_truthy(&(is_cs)) && (!cs_m.contains_key(dst))) { cons(dst, cs_ord) } else { cs_ord });
            xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, vm1, slot_m, cm1, co1, cons(ins, acc))
        } else {
            vec![acc, slot_m, cs_m, xs, reverse(cs_ord)]
        }
    }
}

/// Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin.
// local
fn xa_be_x64_fcs_build_cands(offs: Val, slot_m: Val, cs_ks: Val, cs_m: Val, acc: Val) -> Val {
    if offs.is_none() {
        acc
    } else {
        let off = head(offs);
        let orig = slot_m.get(off);
        let hit = (if (orig < 0) { -1 } else { xa_be_x64_fcs_find_cs(cs_ks, cs_m, orig) });
        xa_be_x64_fcs_build_cands(tail(offs), slot_m, cs_ks, cs_m, (if (hit >= 0) { map_put(acc, off, hit) } else { acc }))
    }
}

/// Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1.
// local
fn xa_be_x64_fcs_find_cs(ks: Val, cs_m: Val, orig: Val) -> Val {
    if ks.is_none() {
        -1
    } else if (cs_m.get(head(ks)) == orig) {
        head(ks)
    } else {
        xa_be_x64_fcs_find_cs(tail(ks), cs_m, orig)
    }
}

/// Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`).
// local
fn xa_be_x64_fcs_epi_tail(xs: Val, save_m: Val, n: Val) -> Val {
    if (n > 6) {
        None
    } else if (pairp(xs) &&
        (head(xs) == vec![1, 4, 5]) &&
        pairp(tail(xs)) &&
        (head(tail(xs)) == vec![19, 5]) &&
        pairp(tail(tail(xs))) &&
        (head(tail(tail(xs))) == vec![21])) {
        tail(tail(tail(xs)))
    } else if (pairp(xs) &&
        (head(head(xs)) == 2) &&
        (nth(2, head(xs)) == 5) &&
        al_truthy(&({
            let r = nth(1, head(xs));
            let off = nth(3, head(xs));
            (save_m.contains_key(r) && (save_m.get(r) == off))
        }))) {
        xa_be_x64_fcs_epi_tail(tail(xs), save_m, al_wrap((n + 1)))
    } else {
        None
    }
}

/// Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`.
// local
fn xa_be_x64_fcs_prune(ks: Val, cands: Val, d: Val, sz: Val, wmask: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let off = head(ks);
        let cs = cands.get(off);
        let slot_hit = ((!d.is_none()) && ((al_wrap((d + sz)) > off) && (d < al_wrap((off + 8)))));
        let reg_hit = (!((wmask & al_wrap((1 << (cs & 63)))) == 0));
        xa_be_x64_fcs_prune(tail(ks), cands, d, sz, wmask, (if (al_truthy(&(slot_hit)) || al_truthy(&(reg_hit))) { acc } else { map_put(acc, off, cs) }))
    }
}

/// Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written.
// local
fn xa_be_x64_fcs_validate(xs: Val, cands: Val, save_m: Val) -> Val {
    if (xs.is_none() || (cands.len() == 0)) {
        cands
    } else if (!(xa_be_x64_fcs_epi_tail(xs, save_m, 0)).is_none()) {
        xa_be_x64_fcs_validate(xa_be_x64_fcs_epi_tail(xs, save_m, 0), cands, save_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 14) && (nth(2, ins) == 5)) {
            HashMap::new()
        } else if ((op == 148) && ((nth(2, ins) == 5) || (nth(3, ins) == 5))) {
            HashMap::new()
        } else if (((op == 41) ||
                (op == 43) ||
                (op == 45) ||
                (op == 188) ||
                (op == 190) ||
                (op == 211) ||
                (op == 248)) &&
            ((nth(1, ins) == 5) || (nth(2, ins) == 5))) {
            HashMap::new()
        } else {
            let st_bp = if al_truthy(&({
                    match op {
                        3 | 39 | 136 | 144 | 142 | 72 | 73 | 74 | 96 | 98 | 115 | 151 | 107 | 122 | 128 => {
                            true
                        }
                        _ => {
                            None
                        }
                    }
                })) {
                (nth(1, ins) == 5)
            } else {
                None
            };
            let d = (if al_truthy(&(st_bp)) { nth(2, ins) } else { None });
            let sz = (if (!al_truthy(&(st_bp))) { 0 } else { (if ((op == 107) || (op == 122) || (op == 128)) { 32 } else { (if ((op == 98) || (op == 151)) { 16 } else { 8 }) }) });
            let wm = xa_be_x64_fcs_write_cs_mask(ins);
            let c1 = if (al_truthy(&(st_bp)) || (!(wm == 0))) {
                xa_be_x64_fcs_prune(map_keys(cands), cands, d, sz, wm, HashMap::new())
            } else {
                cands
            };
            xa_be_x64_fcs_validate(tail(xs), c1, save_m)
        }
    }
}

/// Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`.
// local
fn xa_be_x64_fcs_rewrite(xs: Val, cands: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if ((head(ins) == 2) && (nth(2, ins) == 5) && cands.contains_key(nth(3, ins))) {
            xa_be_x64_fcs_rewrite(tail(xs), cands, cons(vec![1, nth(1, ins), cands.get(nth(3, ins))], acc))
        } else {
            xa_be_x64_fcs_rewrite(tail(xs), cands, cons(ins, acc))
        }
    }
}

/// Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`.
pub fn xa_be_x64_fcs_save_maps(saves: Val, csm: Val, offm: Val) -> Val {
    if saves.is_none() {
        cons(csm, offm)
    } else {
        xa_be_x64_fcs_save_maps(tail(saves), map_put(csm, tail(head(saves)), head(head(saves))), map_put(offm, head(head(saves)), true))
    }
}

/// Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin.
// local
fn xa_be_x64_fcs_build_dup_cs(ks: Val, cs_m: Val, seen: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let cs = head(ks);
        let orig = cs_m.get(cs);
        if (orig < 0) {
            xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, seen, acc)
        } else if seen.contains_key(orig) {
            xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, seen, map_put(acc, cs, seen.get(orig)))
        } else {
            xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, map_put(seen, orig, cs), acc)
        }
    }
}

/// Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`.
// local
fn xa_be_x64_fcs_subst_reg(r: Val, dup_m: Val) -> Val {
    if (numberp(r) && dup_m.contains_key(r)) {
        dup_m.get(r)
    } else {
        r
    }
}

/// Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
/// Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
/// `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
// local
fn xa_be_x64_fcs_subst_ins(ins: Val, dup_m: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 5 | 6 | 7 | 8 | 9 | 20 | 21 | 50 | 51 | 52 | 75 | 150 | 186 | 191 => {
            cons(true, ins)
        }
        1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 139 | 189 | 163 => {
            cons(
                true,
                vec![op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)]
            )
        }
        2 | 14 | 38 | 135 | 143 | 245 => {
            cons(
                true,
                vec![
                    op,
                    xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                    xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                    nth(3, ins)
                ]
            )
        }
        3 | 39 | 136 | 144 | 72 | 73 | 74 => {
            cons(
                true,
                vec![
                    op,
                    xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                    nth(2, ins),
                    xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)
                ]
            )
        }
        4 | 10 | 11 | 12 | 13 | 31 | 32 | 33 | 34 | 35 | 36 | 137 | 183 => {
            cons(true, vec![op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins)])
        }
        57 | 58 | 61 | 62 | 63 | 64 | 65 | 66 | 238 | 67 | 138 | 207 | 141 => {
            cons(true, vec![op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m)])
        }
        142 => {
            cons(true, vec![op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins), nth(3, ins)])
        }
        15 | 16 | 70 => {
            cons(true, vec![op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins)])
        }
        17 | 71 => {
            cons(true, vec![op, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)])
        }
        40 | 42 | 44 | 120 | 187 | 41 | 43 | 45 | 188 | 246 | 247 | 248 => {
            let a1 = xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m);
            let a2 = xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m);
            let a3 = xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m);
            cons(
                true,
                if pairp(tail(tail(tail(tail(ins))))) {
                    vec![op, a1, a2, a3, nth(4, ins)]
                } else {
                    vec![op, a1, a2, a3]
                }
            )
        }
        148 | 190 => {
            cons(
                true,
                vec![
                    op,
                    xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                    xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                    xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m),
                    nth(4, ins),
                    nth(5, ins)
                ]
            )
        }
        76 | 145 => {
            cons(
                true,
                vec![
                    op,
                    nth(1, ins),
                    xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                    xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)
                ]
            )
        }
        77 => {
            cons(
                true,
                vec![
                    op,
                    xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                    xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                    nth(3, ins)
                ]
            )
        }
        140 => {
            cons(true, vec![op, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)])
        }
        _ => {
            cons(None, ins)
        }
    }
}

/// Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues).
// local
fn xa_be_x64_fcs_val_dup(xs: Val, dup_m: Val, save_m: Val) -> Val {
    if (xs.is_none() || (dup_m.len() == 0)) {
        dup_m
    } else if (!(xa_be_x64_fcs_epi_tail(xs, save_m, 0)).is_none()) {
        xa_be_x64_fcs_val_dup(xa_be_x64_fcs_epi_tail(xs, save_m, 0), dup_m, save_m)
    } else {
        let ins = head(xs);
        let wm = xa_be_x64_fcs_write_cs_mask(ins);
        let d1 = if (wm == 0) {
            dup_m
        } else {
            xa_be_x64_fcs_prune_dup(map_keys(dup_m), dup_m, wm, HashMap::new())
        };
        xa_be_x64_fcs_val_dup(tail(xs), d1, save_m)
    }
}

/// Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`.
// local
fn xa_be_x64_fcs_prune_dup(ks: Val, dup_m: Val, wmask: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let c1 = head(ks);
        let c2 = dup_m.get(c1);
        xa_be_x64_fcs_prune_dup(tail(ks), dup_m, wmask, if (((wmask & al_wrap((1 << (c1 & 63)))) == 0) && ((wmask & al_wrap((1 << (c2 & 63)))) == 0)) {
            map_put(acc, c1, c2)
        } else {
            acc
        })
    }
}

/// Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op.
// local
fn xa_be_x64_fcs_rewrite_dup(xs: Val, dup_m: Val, save_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (!(xa_be_x64_fcs_epi_tail(xs, save_m, 0)).is_none()) {
        let et = xa_be_x64_fcs_epi_tail(xs, save_m, 0);
        xa_be_x64_fcs_rewrite_dup(et, dup_m, save_m, xa_be_x64_fcs_push_until(xs, et, acc))
    } else {
        let sr = xa_be_x64_fcs_subst_ins(head(xs), dup_m);
        if head(sr).is_none() {
            None
        } else {
            xa_be_x64_fcs_rewrite_dup(tail(xs), dup_m, save_m, cons(tail(sr), acc))
        }
    }
}

/// Push elements of `xs` onto `acc` until `eq` to `stop`.
// local
fn xa_be_x64_fcs_push_until(xs: Val, stop: Val, acc: Val) -> Val {
    if (xs.is_none() || al_eq(xs, stop)) {
        acc
    } else {
        xa_be_x64_fcs_push_until(tail(xs), stop, cons(head(xs), acc))
    }
}

/// Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
/// and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
// local
fn xa_be_x64_fcs_drop_dup_entry(rev_ent: Val, dup_m: Val, acc: Val) -> Val {
    if rev_ent.is_none() {
        acc
    } else {
        let ins = head(rev_ent);
        let op = head(ins);
        if ((op == 1) && dup_m.contains_key(nth(1, ins))) {
            xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, acc)
        } else if (op == 1) {
            xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons(vec![1, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)], acc))
        } else if (op == 3) {
            xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons(vec![3, nth(1, ins), nth(2, ins), xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)], acc))
        } else {
            xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons(ins, acc))
        }
    }
}

/// Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
/// and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
/// Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
/// `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
pub fn xa_be_x64_fwd_const_slots(ir_list: Val, ref_lbls: Val, fr: Val, safe_slot_min: Val, has_fp_get_p: Val) -> Val {
    if (ir_list.is_none() ||
        al_truthy(&(has_fp_get_p)) ||
        al_truthy(&(xa_be_x64_fr_counted_p(fr))) ||
        (!(xa_be_x64_fr_n_tot(fr) == 0)) ||
        al_truthy(&(xa_be_x64_fr_frameless_p(fr)))) {
        ir_list
    } else {
        let sp = xa_be_x64_fcs_split_pro(ir_list, None);
        if sp.is_none() {
            ir_list
        } else {
            let sms = xa_be_x64_fcs_save_maps(nth(1, sp), HashMap::new(), HashMap::new());
            let er = xa_be_x64_fcs_scan_entry(nth(2, sp), ref_lbls, head(sms), tail(sms), safe_slot_min, HashMap::new(), HashMap::new(), HashMap::new(), None, None);
            let cs_ord = nth(4, er);
            let c0 = xa_be_x64_fcs_build_cands(map_keys(nth(1, er)), nth(1, er), cs_ord, nth(2, er), HashMap::new());
            let c1 = (if (c0.len() == 0) { c0 } else { xa_be_x64_fcs_validate(nth(3, er), c0, head(sms)) });
            let b1 = (if (c1.len() == 0) { nth(3, er) } else { xa_be_x64_fcs_rewrite(nth(3, er), c1, None) });
            let d0 = xa_be_x64_fcs_build_dup_cs(cs_ord, nth(2, er), HashMap::new(), HashMap::new());
            let d1 = (if (d0.len() == 0) { d0 } else { xa_be_x64_fcs_val_dup(b1, d0, head(sms)) });
            let b2 = (if (d1.len() == 0) { None } else { xa_be_x64_fcs_rewrite_dup(b1, d1, head(sms), None) });
            if (!b2.is_none()) {
                xa_rev_prepend(nth(0, sp), xa_append_fast(xa_be_x64_fcs_drop_dup_entry(nth(0, er), d1, None), b2))
            } else if (c1.len() > 0) {
                xa_rev_prepend(nth(0, sp), xa_rev_prepend(nth(0, er), b1))
            } else {
                ir_list
            }
        }
    }
}

/// True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop).
pub fn xa_be_x64_pp_tight_loop_p(lbl: Val, xs: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 5) || (op == 6)) && (nth(2, ins) == lbl)) {
            true
        } else if (((op == 7) || (op == 8)) && (nth(1, ins) == lbl)) {
            true
        } else if ((op == 9) || (op == 21) || (op == 59) || (op == 60)) {
            None
        } else {
            xa_be_x64_pp_tight_loop_p(lbl, tail(xs), al_wrap((fuel - 1)))
        }
    }
}

/// Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`.
// local
fn xa_be_x64_crf_rd(r: Val, cs: Val) -> Val {
    if (r == cs) {
        1
    } else if (r == 11) {
        8
    } else {
        0
    }
}

/// Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`.
// local
fn xa_be_x64_crf_wk(r: Val, cs: Val) -> Val {
    if (r == cs) {
        6
    } else if (r == 11) {
        48
    } else {
        0
    }
}

/// Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`.
// local
fn xa_be_x64_crf_wr(r: Val, cs: Val) -> Val {
    if (r == cs) {
        2
    } else if (r == 11) {
        16
    } else {
        0
    }
}

/// Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
/// bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
// local
fn xa_be_x64_crf_rw11(ins: Val, cs: Val, save_off: Val) -> Val {
    let op = head(ins);
    if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == save_off) && (nth(3, ins) == cs)) {
        0
    } else if ((op == 2) && (nth(1, ins) == cs) && (nth(2, ins) == 5) && (nth(3, ins) == save_off)) {
        0
    } else if ((ins == vec![18, 5]) || (ins == vec![19, 5]) || (op == 20)) {
        0
    } else {
        match op {
            0 | 5 | 6 | 7 | 8 | 21 | 50 | 51 | 52 | 75 | 186 | 191 => {
                0
            }
            9 => {
                let tgt = nth(1, ins);
                if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
                    0
                } else if ((tgt == "rt_tail_guard") || (tgt == "rt_tail_guard_chk")) {
                    -1
                } else {
                    112
                }
            }
            27 | 163 => {
                let d = nth(1, ins);
                let s = nth(2, ins);
                if (d == s) {
                    xa_be_x64_crf_wk(d, cs)
                } else {
                    (xa_be_x64_crf_wk(d, cs) | (xa_be_x64_crf_rd(d, cs) | xa_be_x64_crf_rd(s, cs)))
                }
            }
            4 | 15 | 16 => {
                xa_be_x64_crf_wk(nth(1, ins), cs)
            }
            1 | 2 | 14 | 38 | 56 | 69 | 77 | 135 | 143 | 245 | 189 => {
                (xa_be_x64_crf_wk(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
            }
            78 | 139 => {
                (xa_be_x64_crf_wr(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs)))
            }
            40 | 42 | 44 | 120 | 148 | 187 | 246 | 247 => {
                (xa_be_x64_crf_wk(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
            }
            23 | 24 | 25 | 26 | 29 | 30 | 37 => {
                (xa_be_x64_crf_wk(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs)))
            }
            11 | 12 | 31 | 32 | 33 | 34 | 35 | 36 | 57 | 58 | 61 | 62 | 67 | 137 | 138 | 207 | 141 | 183 => {
                (xa_be_x64_crf_wk(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(1, ins), cs))
            }
            10 | 13 | 63 | 64 | 65 | 66 | 238 | 142 => {
                xa_be_x64_crf_rd(nth(1, ins), cs)
            }
            22 | 28 => {
                (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
            }
            3 | 39 | 136 | 144 | 74 => {
                (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs))
            }
            41 | 43 | 45 | 188 | 190 | 248 => {
                (xa_be_x64_crf_rd(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
            }
            17 => {
                if (nth(2, ins) == cs) {
                    -1
                } else {
                    xa_be_x64_crf_rd(nth(2, ins), cs)
                }
            }
            72 | 73 => {
                (xa_be_x64_crf_rd(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(3, ins), cs) | xa_be_x64_crf_wk(nth(3, ins), cs)))
            }
            76 => {
                (xa_be_x64_crf_wr(nth(2, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
            }
            140 => {
                (xa_be_x64_crf_wr(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
            }
            145 => {
                (xa_be_x64_crf_wk(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs))
            }
            _ => {
                -1
            }
        }
    }
}

/// Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated.
// local
fn xa_be_x64_crf_lbl_idx(v: Val, i: Val, n: Val, lbl_m: Val) -> Val {
    if (i >= n) {
        lbl_m
    } else {
        let ins = al_vec_ref(v, i);
        if (head(ins) == 0) {
            let lbl = nth(1, ins);
            if lbl_m.contains_key(lbl) {
                None
            } else {
                xa_be_x64_crf_lbl_idx(v, al_wrap((i + 1)), n, map_put(lbl_m, lbl, i))
            }
        } else {
            xa_be_x64_crf_lbl_idx(v, al_wrap((i + 1)), n, lbl_m)
        }
    }
}

/// Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch.
// local
// !unique: rw: !i64-vec
fn xa_be_x64_crf_fill_rw(v: Val, i: Val, n: Val, cs: Val, save_off: Val, rw: Vec<i64>) -> Val {
    if (i >= n) {
        rw
    } else {
        let m = xa_be_x64_crf_rw11(al_vec_ref(v, i), cs, save_off);
        if ((m < 0) || ((!((m & 7) == 0)) && (!((m & 56) == 0)))) {
            None
        } else {
            xa_be_x64_crf_fill_rw(v, al_wrap((i + 1)), n, cs, save_off, i64_vec_set(rw, i, m))
        }
    }
}

/// Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow.
// local
fn xa_be_x64_crf_live_out(v: Val, i: Val, n: Val, lbl_m: Val, live_in: Val) -> Val {
    let ins = al_vec_ref(v, i);
    let op = head(ins);
    let next = al_wrap((i + 1));
    if (op == 21) {
        0
    } else if ((op == 9) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
        0
    } else if ((op == 7) || (op == 8)) {
        let tgt = nth(1, ins);
        if lbl_m.contains_key(tgt) {
            al_vec_ref(live_in, lbl_m.get(tgt))
        } else if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
            0
        } else {
            -1
        }
    } else if ((op == 5) || (op == 6)) {
        let tgt = nth(2, ins);
        let t_in = (if lbl_m.contains_key(tgt) { al_vec_ref(live_in, lbl_m.get(tgt)) } else { (if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) { 0 } else { -1 }) });
        if ((t_in < 0) || (next >= n)) {
            -1
        } else {
            (al_vec_ref(live_in, next) | t_in)
        }
    } else if (next < n) {
        al_vec_ref(live_in, next)
    } else if (op == 75) {
        0
    } else {
        -1
    }
}

/// Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil.
// local
// !unique: live_in: !i64-vec
fn xa_be_x64_crf_lv_sweep(v: Val, i: Val, n: Val, lbl_m: Val, rw: Val, live_in: Vec<i64>, iter: Val, chg: Val) -> Val {
    if (i < 0) {
        if (!al_truthy(&(chg))) {
            live_in
        } else if (iter >= al_wrap((n + 4))) {
            None
        } else {
            xa_be_x64_crf_lv_sweep(v, al_wrap((n - 1)), n, lbl_m, rw, live_in, al_wrap((iter + 1)), None)
        }
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        let next = al_wrap((i + 1));
        let out = (if (op == 21) { 0 } else { (if ((op == 9) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) { 0 } else { (if ((op == 7) || (op == 8)) { {
            let tgt = nth(1, ins);
            if lbl_m.contains_key(tgt) {
                al_vec_ref(live_in, lbl_m.get(tgt))
            } else if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
                0
            } else {
                -1
            }
        } } else { (if ((op == 5) || (op == 6)) { {
            let tgt = nth(2, ins);
            let t_in = (if lbl_m.contains_key(tgt) { al_vec_ref(live_in, lbl_m.get(tgt)) } else { (if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) { 0 } else { -1 }) });
            if ((t_in < 0) || (next >= n)) {
                -1
            } else {
                (al_vec_ref(live_in, next) | t_in)
            }
        } } else { (if (next < n) { al_vec_ref(live_in, next) } else { (if (op == 75) { 0 } else { -1 }) }) }) }) }) });
        if (out < 0) {
            None
        } else {
            let m = al_vec_ref(rw, i);
            let rd = ((if (!((m & 1) == 0)) { 1 } else { 0 }) | (if (!((m & 8) == 0)) { 2 } else { 0 }));
            let kl = ((if (!((m & 4) == 0)) { 1 } else { 0 }) | (if (!((m & 32) == 0)) { 2 } else { 0 }));
            let nin = ((out & (kl ^ 3)) | rd);
            let old = al_vec_ref(live_in, i);
            if (nin == old) {
                xa_be_x64_crf_lv_sweep(v, al_wrap((i - 1)), n, lbl_m, rw, live_in, iter, chg)
            } else {
                xa_be_x64_crf_lv_sweep(v, al_wrap((i - 1)), n, lbl_m, rw, i64_vec_set(live_in, i, nin), iter, true)
            }
        }
    }
}

/// Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`.
// local
fn xa_be_x64_crf_no_conflict_p(v: Val, i: Val, n: Val, lbl_m: Val, rw: Val, live_in: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let in_ = al_vec_ref(live_in, i);
        let out = xa_be_x64_crf_live_out(v, i, n, lbl_m, live_in);
        let m = al_vec_ref(rw, i);
        if ((out < 0) ||
            (in_ == 3) ||
            (out == 3) ||
            ((!((m & 2) == 0)) && (!((out & 2) == 0))) ||
            ((!((m & 16) == 0)) && (!((out & 1) == 0))) ||
            ((!((m & 64) == 0)) && (!((out & 1) == 0)))) {
            None
        } else {
            xa_be_x64_crf_no_conflict_p(v, al_wrap((i + 1)), n, lbl_m, rw, live_in)
        }
    }
}

/// Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
/// `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
// local
fn xa_be_x64_crf_subst_all(xs: Val, cs: Val, save_off: Val, dup_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == save_off) && (nth(3, ins) == cs)) ||
            ((op == 2) && (nth(1, ins) == cs) && (nth(2, ins) == 5) && (nth(3, ins) == save_off)) ||
            (ins == vec![18, 5]) ||
            (ins == vec![19, 5])) {
            xa_be_x64_crf_subst_all(tail(xs), cs, save_off, dup_m, cons(ins, acc))
        } else {
            let sr = xa_be_x64_fcs_subst_ins(ins, dup_m);
            if al_truthy(&(head(sr))) {
                xa_be_x64_crf_subst_all(tail(xs), cs, save_off, dup_m, cons(tail(sr), acc))
            } else {
                None
            }
        }
    }
}

/// True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops).
pub fn xa_be_x64_pp_flags_dead_p(xs: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 9) ||
            (op == 21) ||
            (op == 10) ||
            (op == 11) ||
            (op == 12) ||
            (op == 13) ||
            (op == 22) ||
            (op == 23) ||
            (op == 24) ||
            (op == 25) ||
            (op == 26) ||
            (op == 27) ||
            (op == 28) ||
            (op == 31) ||
            (op == 32) ||
            (op == 33) ||
            (op == 163)) {
            true
        } else if ((op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 76) ||
            (op == 140) ||
            (op == 29) ||
            (op == 30)) {
            None
        } else if ((op == 0) ||
            (op == 1) ||
            (op == 2) ||
            (op == 3) ||
            (op == 4) ||
            (op == 14) ||
            (op == 38) ||
            (op == 39) ||
            (op == 40) ||
            (op == 41) ||
            (op == 42) ||
            (op == 43) ||
            (op == 44) ||
            (op == 45) ||
            (op == 51) ||
            (op == 186) ||
            (op == 191) ||
            (op == 135) ||
            (op == 136) ||
            (op == 142) ||
            (op == 143) ||
            (op == 144) ||
            (op == 148) ||
            (op == 187) ||
            (op == 188) ||
            (op == 245) ||
            (op == 246) ||
            (op == 247) ||
            (op == 248)) {
            xa_be_x64_pp_flags_dead_p(tail(xs), al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots.
// local
fn xa_be_x64_framed_used_cs(xs: Val, save_m: Val, used: Val) -> Val {
    if xs.is_none() {
        used
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 2) &&
            (nth(2, ins) == 5) &&
            save_m.contains_key(nth(1, ins)) &&
            (save_m.get(nth(1, ins)) == nth(3, ins))) {
            xa_be_x64_framed_used_cs(tail(xs), save_m, used)
        } else if ((ins == vec![1, 4, 5]) || (ins == vec![19, 5]) || (ins == vec![18, 5])) {
            xa_be_x64_framed_used_cs(tail(xs), save_m, used)
        } else {
            xa_be_x64_framed_used_cs(tail(xs), save_m, (used | xa_be_x64_crf_ins_cs_mask(ins)))
        }
    }
}

/// Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
/// entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
// local
fn xa_be_x64_crf_demote_one(xs: Val, cs: Val, save_off: Val, _lt_m: Val, _acc: Val) -> Val {
    let v = xa_air_list_to_vec(xs);
    let n = v.len();
    let lbl_m = (if (n <= 0) { None } else { xa_be_x64_crf_lbl_idx(v, 0, n, HashMap::new()) });
    let rw = if lbl_m.is_none() {
        None
    } else {
        xa_be_x64_crf_fill_rw(v, 0, n, cs, save_off, vec![0; (n) as usize])
    };
    let live_in = if rw.is_none() {
        None
    } else {
        xa_be_x64_crf_lv_sweep(v, al_wrap((n - 1)), n, lbl_m, rw, vec![0; (n) as usize], 0, None)
    };
    if ((!live_in.is_none()) &&
        (live_in[0] == 0) &&
        al_truthy(&(xa_be_x64_crf_no_conflict_p(v, 0, n, lbl_m, rw, live_in)))) {
        xa_be_x64_crf_subst_all(xs, cs, save_off, map_put(HashMap::new(), cs, 11), None)
    } else {
        None
    }
}

/// Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`.
pub fn xa_be_x64_crf_demote_loop(ir: Val, kept: Val, lt_m: Val, acc_kept: Val) -> Val {
    if kept.is_none() {
        cons(ir, reverse(acc_kept))
    } else {
        let sv = head(kept);
        let dem = xa_be_x64_crf_demote_one(ir, tail(sv), head(sv), lt_m, None);
        if dem.is_none() {
            xa_be_x64_crf_demote_loop(ir, tail(kept), lt_m, cons(sv, acc_kept))
        } else {
            xa_be_x64_crf_demote_loop(dem, tail(kept), lt_m, acc_kept)
        }
    }
}

/// Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag.
// local
fn xa_be_x64_framed_strip_cs(xs: Val, drop_m: Val, new_hdr: Val, done_pro: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((!al_truthy(&(done_pro))) && (op == 20)) {
            xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, true, cons(vec![20, new_hdr], acc))
        } else if ((op == 3) &&
            (nth(1, ins) == 5) &&
            drop_m.contains_key(nth(3, ins)) &&
            (drop_m.get(nth(3, ins)) == nth(2, ins))) {
            xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, acc)
        } else if ((op == 2) &&
            (nth(2, ins) == 5) &&
            drop_m.contains_key(nth(1, ins)) &&
            (drop_m.get(nth(1, ins)) == nth(3, ins))) {
            xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, acc)
        } else {
            xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, cons(ins, acc))
        }
    }
}

/// Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
/// Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
// local
fn xa_be_x64_framed_split_cs(saves: Val, used_cs: Val, drop_m: Val, kept: Val) -> Val {
    if saves.is_none() {
        cons(drop_m, reverse(kept))
    } else {
        let sv = head(saves);
        let off = head(sv);
        let r = tail(sv);
        if ((used_cs & al_wrap((1 << (r & 63)))) == 0) {
            xa_be_x64_framed_split_cs(tail(saves), used_cs, map_put(drop_m, r, off), kept)
        } else {
            let rn = (if (r == 3) { "rbx" } else { (if (r == 12) { "r12" } else { (if (r == 13) { "r13" } else { (if (r == 14) { "r14" } else { (if (r == 15) { "r15" } else { None }) }) }) }) });
            let q = (al_wrap((0 - off)) >> 3);
            if (rn.is_none() || (((r == 12) || (r == 13)) && ((!((off & 7) == 0)) || (q < 2) || (q > 6)))) {
                None
            } else {
                xa_be_x64_framed_split_cs(tail(saves), used_cs, drop_m, cons(cons(rn, off), kept))
            }
        }
    }
}

/// Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire).
pub fn xa_be_x64_trim_framed_cs(ir: Val) -> Val {
    let sp = xa_be_x64_fcs_split_pro(ir, None);
    if sp.is_none() {
        ir
    } else {
        let saves = nth(1, sp);
        let sm = head(xa_be_x64_fcs_save_maps(saves, HashMap::new(), HashMap::new()));
        let used = xa_be_x64_framed_used_cs(nth(2, sp), sm, 0);
        let sd = xa_be_x64_framed_split_cs(saves, used, HashMap::new(), None);
        if (sd.is_none() || (head(sd).len() == 0)) {
            ir
        } else {
            xa_be_x64_framed_strip_cs(ir, head(sd), xa_be_x64_nhr_hdr_tag(tail(sd)), None, None)
        }
    }
}

/// True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
/// (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
pub fn xa_be_x64_pp_dead_at_lbl_p(r: Val, lbl: Val, lt_m: Val, single_ret_p: Val) -> Val {
    let tail_2 = lt_m.get(lbl);
    if (tail_2.is_none() ||
        (r == 3) ||
        (r == 4) ||
        (r == 5) ||
        (r == 12) ||
        (r == 13) ||
        (r == 14) ||
        (r == 15)) {
        None
    } else {
        xa_be_x64_pp_const_ret_p(r, tail_2, 12, single_ret_p)
    }
}

/// True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11).
// local
fn xa_be_x64_pp_non_arg_p(r: Val) -> Val {
    ((r == 0) || ((r == 10) || (r == 11)))
}

/// Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`.
pub fn xa_be_x64_pp_const_ret_p(r: Val, xs: Val, fuel: i64, single_ret_p: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 21) {
            if al_truthy(&(single_ret_p)) {
                (!(r == 0))
            } else {
                ((r == 10) || (r == 11))
            }
        } else if (((op == 7) || (op == 9)) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
            xa_be_x64_pp_non_arg_p(r)
        } else if ((op == 4) && (head(tail(ins)) == r)) {
            true
        } else if (((op == 27) || (op == 163)) && (head(tail(ins)) == r) && (nth(2, ins) == r)) {
            true
        } else if ((op == 4) || (((op == 27) || (op == 163)) && (head(tail(ins)) == nth(2, ins)))) {
            xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        } else if ((op == 2) && (nth(2, ins) == 5) && (!(head(tail(ins)) == r))) {
            xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        } else if ((op == 33) && (!(head(tail(ins)) == r))) {
            xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        } else if ((op == 190) && (!(nth(1, ins) == r)) && (!(nth(2, ins) == r)) && (!(nth(3, ins) == r))) {
            xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        } else if ((ins == vec![1, 4, 5]) || (op == 19) || ((op == 11) && (head(tail(ins)) == 4))) {
            xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        } else {
            None
        }
    }
}

/// True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it.
pub fn xa_be_x64_pp_lbl_overwrites_p(a: Val, lbl: Val, lt_m: Val) -> Val {
    xa_be_x64_pp_first_ow_p(a, lt_m.get(lbl), 4)
}

/// Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
/// Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
// local
fn xa_be_x64_pp_first_ow_p(a: Val, xs: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 0) || (op == 51) || (op == 191)) {
            xa_be_x64_pp_first_ow_p(a, tail(xs), al_wrap((fuel - 1)))
        } else if ((op == 4) && (head(tail(ins)) == a)) {
            true
        } else if (((op == 27) || (op == 163)) && (head(tail(ins)) == a) && (nth(2, ins) == a)) {
            true
        } else if (((op == 1) ||
                (op == 2) ||
                (op == 14) ||
                (op == 38) ||
                (op == 135) ||
                (op == 143) ||
                (op == 245)) &&
            (head(tail(ins)) == a) &&
            (!(nth(2, ins) == a))) {
            true
        } else if (((op == 40) ||
                (op == 42) ||
                (op == 44) ||
                (op == 120) ||
                (op == 148) ||
                (op == 187) ||
                (op == 246) ||
                (op == 247)) &&
            (head(tail(ins)) == a) &&
            (!(nth(2, ins) == a)) &&
            (!(nth(3, ins) == a))) {
            true
        } else {
            None
        }
    }
}

/// Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
/// At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
// local
fn xa_be_x64_pp_ow_work(a: Val, work: Val, lt_m: Val, single_ret_p: Val) -> Val {
    if work.is_none() {
        true
    } else {
        let item = head(work);
        let xs = head(item);
        let fuel = tail(item);
        let rest_w = tail(work);
        if (xs.is_none() || (fuel <= 0)) {
            None
        } else {
            let ins = head(xs);
            let op = head(ins);
            if ((op == 0) || (op == 51) || (op == 191) || (op == 186)) {
                xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            } else if (op == 21) {
                if ((a == 10) ||
                    (a == 11) ||
                    (al_truthy(&(single_ret_p)) && ((a == 1) || (a == 2) || (a == 8) || (a == 9)))) {
                    xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
                } else {
                    None
                }
            } else if (((op == 7) || (op == 9)) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
                if al_truthy(&(xa_be_x64_pp_non_arg_p(a))) {
                    xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
                } else {
                    None
                }
            } else if (((op == 7) || (op == 8)) && lt_m.contains_key(nth(1, ins))) {
                xa_be_x64_pp_ow_work(a, cons(cons(lt_m.get(nth(1, ins)), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            } else if ((((op == 1) ||
                        (op == 2) ||
                        (op == 14) ||
                        (op == 38) ||
                        (op == 135) ||
                        (op == 143) ||
                        (op == 245)) &&
                    (head(tail(ins)) == a) &&
                    (!(nth(2, ins) == a))) ||
                (((op == 40) ||
                        (op == 42) ||
                        (op == 44) ||
                        (op == 120) ||
                        (op == 148) ||
                        (op == 187) ||
                        (op == 246) ||
                        (op == 247)) &&
                    (head(tail(ins)) == a) &&
                    (!(nth(2, ins) == a)) &&
                    (!(nth(3, ins) == a))) ||
                ((op == 4) && (head(tail(ins)) == a)) ||
                (((op == 27) || (op == 163)) && (head(tail(ins)) == a) && (nth(2, ins) == a))) {
                xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
            } else if ((((op == 1) ||
                        (op == 2) ||
                        (op == 14) ||
                        (op == 38) ||
                        (op == 135) ||
                        (op == 143) ||
                        (op == 245)) &&
                    (!(head(tail(ins)) == a)) &&
                    (!(nth(2, ins) == a))) ||
                (((op == 40) ||
                        (op == 42) ||
                        (op == 44) ||
                        (op == 120) ||
                        (op == 148) ||
                        (op == 187) ||
                        (op == 246) ||
                        (op == 247)) &&
                    (!(head(tail(ins)) == a)) &&
                    (!(nth(2, ins) == a)) &&
                    (!(nth(3, ins) == a))) ||
                (((op == 4) ||
                        (op == 10) ||
                        (op == 11) ||
                        (op == 12) ||
                        (op == 13) ||
                        (op == 31) ||
                        (op == 32) ||
                        (op == 33) ||
                        (op == 34) ||
                        (op == 35) ||
                        (op == 36) ||
                        (op == 61) ||
                        (op == 62) ||
                        (op == 137) ||
                        (op == 138) ||
                        (op == 207) ||
                        (op == 141) ||
                        (op == 142) ||
                        (op == 183)) &&
                    (!(head(tail(ins)) == a))) ||
                ((op == 140) && (!(nth(2, ins) == a))) ||
                (((op == 22) ||
                        (op == 25) ||
                        (op == 26) ||
                        (op == 27) ||
                        (op == 23) ||
                        (op == 24) ||
                        (op == 28) ||
                        (op == 163)) &&
                    (!(head(tail(ins)) == a)) &&
                    (!(nth(2, ins) == a))) ||
                (((op == 3) || (op == 39) || (op == 136) || (op == 144)) &&
                    (!(head(tail(ins)) == a)) &&
                    (!(nth(3, ins) == a))) ||
                (((op == 188) || (op == 190) || (op == 248)) &&
                    (!(nth(1, ins) == a)) &&
                    (!(nth(2, ins) == a)) &&
                    (!(nth(3, ins) == a))) ||
                ((op == 77) && (!(head(tail(ins)) == a)) && (!(nth(2, ins) == a)))) {
                xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            } else if ((op == 5) || (op == 6)) {
                let tgt = nth(2, ins);
                if (al_truthy(&(xa_be_x64_pp_dead_at_lbl_p(a, tgt, lt_m, single_ret_p))) ||
                    al_truthy(&(xa_be_x64_pp_lbl_overwrites_p(a, tgt, lt_m)))) {
                    xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
                } else if ((fuel > 12) && lt_m.contains_key(tgt)) {
                    xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), cons(cons(lt_m.get(tgt), al_wrap((fuel - 12))), rest_w)), lt_m, single_ret_p)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`).
pub fn xa_be_x64_pp_overwrites_soon_p(a: Val, xs: Val, lt_m: Val, fuel: i64) -> Val {
    xa_be_x64_pp_ow_work(a, vec![cons(xs, fuel)], lt_m, None)
}

/// Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true.
pub fn xa_be_x64_pp_overwrites_soon_sr_p(a: Val, xs: Val, lt_m: Val, fuel: i64, single_ret_p: Val) -> Val {
    xa_be_x64_pp_ow_work(a, vec![cons(xs, fuel)], lt_m, single_ret_p)
}

/// True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read).
pub fn xa_be_x64_pp_dead_at_tgt_p(r: Val, lbl: Val, lt_m: Val, single_ret_p: Val) -> Val {
    al_or(
        xa_be_x64_pp_dead_at_lbl_p(r, lbl, lt_m, single_ret_p),
        || al_or(
            xa_be_x64_pp_lbl_overwrites_p(r, lbl, lt_m),
            || xa_be_x64_pp_overwrites_soon_sr_p(r, lt_m.get(lbl), lt_m, 36, single_ret_p)
        )
    )
}

/// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
/// whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
// local
fn xa_be_x64_find_fp_pool_lbl(xs: Val, lo: Val, hi: Val, pfx: Val, lim: Val) -> Val {
    if (xs.is_none() || (lim <= 0)) {
        None
    } else {
        let d0 = head(xs);
        let r1 = tail(xs);
        if (pairp(d0) &&
            al_eq(head(d0), 46) &&
            (head(tail(d0)) == hi) &&
            pairp(r1) &&
            pairp(head(r1)) &&
            al_eq(head(head(r1)), 46) &&
            (head(tail(head(r1))) == lo)) {
            let r2 = tail(r1);
            if (pairp(r2) &&
                pairp(head(r2)) &&
                al_eq(head(head(r2)), 0) &&
                stringp(head(tail(head(r2)))) &&
                al_truthy(&({
                    let p = string_find(head(tail(head(r2))), pfx, 0);
                    (numberp(p) && (p >= 0))
                })) &&
                pairp(tail(r2)) &&
                (head(tail(r2)) == vec![50])) {
                head(tail(head(r2)))
            } else {
                xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_wrap((lim - 1)))
            }
        } else {
            xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_wrap((lim - 1)))
        }
    }
}

/// Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
/// reusing any matching `pfx` pool slot already emitted in `cmod`.
pub fn xa_be_x64_emit_pool_v16_load(lo: Val, hi: Val, pfx: Val, xreg: Val, st: Val) -> Val {
    let hit = xa_be_x64_find_fp_pool_lbl(xa_cmod_xcmdata(nth(2, st)), lo, hi, pfx, 512);
    if (!hit.is_none()) {
        xa_be_x64_emit(vec![180, xreg, hit], st)
    } else {
        let lp = xa_be_x64_new_data_lbl(pfx, st);
        let lbl = head(lp);
        let st1 = tail(lp);
        let cm1 = {
            let __th_1 = nth(2, st1);
            let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
            let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
            let __th_4 = xa_cmod_emit_data(vec![46, lo], __th_3);
            xa_cmod_emit_data(vec![46, hi], __th_4)
        };
        xa_be_x64_emit(vec![180, xreg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
    }
}

/// Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`.
pub fn xa_be_x64_emit_f64_bits_xmm(bits: Val, xreg: Val, st: Val) -> Val {
    if (bits == 0) {
        xa_be_x64_emit(vec![168, xreg, xreg], st)
    } else {
        xa_be_x64_emit_pool_v16_load(bits, 0, "xbx_dfk_", xreg, st)
    }
}

/// Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
/// via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
pub fn xa_be_x64_load_op_xmm_pooled(op: Val, ety: Val, xreg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("imm-f")) {
        let bits = xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op));
        if (bits == 0) {
            xa_be_x64_emit(vec![168, xreg, xreg], st)
        } else {
            let st1 = xa_be_x64_emit_pool_v16_load(bits, 0, "xbx_dfk_", xreg, st);
            if (ety == "f32") {
                xa_be_x64_emit(vec![117, xreg, xreg], st1)
            } else {
                st1
            }
        }
    } else {
        let st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st);
        if ((ety == "f32") && (!(al_eq(xa_air_v_op_tag(op), sym("var"))))) {
            xa_be_x64_emit(vec![117, xreg, xreg], st1)
        } else {
            st1
        }
    }
}

