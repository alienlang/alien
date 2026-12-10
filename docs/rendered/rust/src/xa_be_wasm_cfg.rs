// [Alien pure view (rust) | 79 fns, 0 structs | 1 effectful]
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

/// Append unique elements of `xs` onto `acc` (preserving order of first appearance).
// local
fn xa_be_wasm_scfg_uniq(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (!seen.get(head(xs)).is_none()) {
        xa_be_wasm_scfg_uniq(tail(xs), seen, acc)
    } else {
        xa_be_wasm_scfg_uniq(tail(xs), map_put(seen, head(xs), true), cons(head(xs), acc))
    }
}

/// Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`.
// local
fn xa_be_wasm_scfg_succs(blks: Val, i: Val, nb: Val, bidx: Val, m: Val) -> Val {
    if (i >= nb) {
        m
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
        let s0 = if tm.is_none() {
            None
        } else {
            xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(tm), bidx, None)
        };
        xa_be_wasm_scfg_succs(blks, al_wrap((i + 1)), nb, bidx, map_put(m, i, xa_be_wasm_scfg_uniq(s0, HashMap::new(), None)))
    }
}

/// Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`.
// local
fn xa_be_wasm_scfg_dfs_kids(u: Val, kids: Val, vis: Val, on_stk: Val, push_rev: Val, back: Val) -> Val {
    if kids.is_none() {
        cons(push_rev, back)
    } else {
        let v = head(kids);
        if (!on_stk.get(v).is_none()) {
            xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, push_rev, cons(cons(u, v), back))
        } else if vis.get(v).is_none() {
            xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, cons(cons(sym("enter"), v), push_rev), back)
        } else {
            xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, push_rev, back)
        }
    }
}

/// Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`).
// local
fn xa_be_wasm_scfg_push_rev(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        ys
    } else {
        xa_be_wasm_scfg_push_rev(tail(xs), cons(head(xs), ys))
    }
}

/// Iterative DFS from block 0 producing `(list rpo vis back-edges)`.
// local
fn xa_be_wasm_scfg_dfs(stk: Val, succs: Val, vis: Val, on_stk: Val, rpo: Val, back: Val) -> Val {
    if stk.is_none() {
        vec![rpo, vis, back]
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let u = tail(top);
        if al_eq(tag, sym("exit")) {
            xa_be_wasm_scfg_dfs(rem, succs, vis, map_put(on_stk, u, None), cons(u, rpo), back)
        } else if (!vis.get(u).is_none()) {
            xa_be_wasm_scfg_dfs(rem, succs, vis, on_stk, rpo, back)
        } else {
            let vis1 = map_put(vis, u, true);
            let on1 = map_put(on_stk, u, true);
            let kr = xa_be_wasm_scfg_dfs_kids(u, succs.get(u), vis1, on1, None, back);
            let stk1 = xa_be_wasm_scfg_push_rev(reverse(head(kr)), cons(cons(sym("exit"), u), rem));
            xa_be_wasm_scfg_dfs(stk1, succs, vis1, on1, rpo, tail(kr))
        }
    }
}

/// Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map.
// local
fn xa_be_wasm_scfg_rpo_pos(rpo: Val, i: Val, m: Val) -> Val {
    if rpo.is_none() {
        m
    } else {
        xa_be_wasm_scfg_rpo_pos(tail(rpo), al_wrap((i + 1)), map_put(m, head(rpo), i))
    }
}

/// Remap a single successor list from original block indices to RPO indices.
// local
fn xa_be_wasm_scfg_map_idxs(xs: Val, rpos: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ri = rpos.get(head(xs));
        xa_be_wasm_scfg_map_idxs(tail(xs), rpos, (if ri.is_none() { acc } else { cons(ri, acc) }))
    }
}

/// Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`.
// local
fn xa_be_wasm_scfg_add_preds(u: Val, vs: Val, rpreds: Val) -> Val {
    if vs.is_none() {
        rpreds
    } else {
        let v = head(vs);
        let cur = rpreds.get(v);
        xa_be_wasm_scfg_add_preds(u, tail(vs), map_put(rpreds, v, cons(u, (if cur.is_none() { None } else { cur }))))
    }
}

/// Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`.
// local
fn xa_be_wasm_scfg_rgraph(rpo: Val, ri: Val, rpos: Val, succs: Val, rsuccs: Val, rpreds: Val) -> Val {
    if rpo.is_none() {
        cons(rsuccs, rpreds)
    } else {
        let vs = xa_be_wasm_scfg_map_idxs(succs.get(head(rpo)), rpos, None);
        xa_be_wasm_scfg_rgraph(tail(rpo), al_wrap((ri + 1)), rpos, succs, map_put(rsuccs, ri, vs), xa_be_wasm_scfg_add_preds(ri, vs, rpreds))
    }
}

/// Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet.
// local
fn xa_be_wasm_scfg_dom_inter(a: Val, b: Val, idom: Val) -> Val {
    if (a == b) {
        a
    } else if (a > b) {
        xa_be_wasm_scfg_dom_inter(idom.get(a), b, idom)
    } else {
        xa_be_wasm_scfg_dom_inter(a, idom.get(b), idom)
    }
}

/// Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`.
// local
fn xa_be_wasm_scfg_idom_node(ps: Val, idom: Val, cur: Val) -> Val {
    if ps.is_none() {
        cur
    } else {
        let p = head(ps);
        if idom.get(p).is_none() {
            xa_be_wasm_scfg_idom_node(tail(ps), idom, cur)
        } else if cur.is_none() {
            xa_be_wasm_scfg_idom_node(tail(ps), idom, p)
        } else {
            xa_be_wasm_scfg_idom_node(tail(ps), idom, xa_be_wasm_scfg_dom_inter(p, cur, idom))
        }
    }
}

/// One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`.
// local
fn xa_be_wasm_scfg_idom_sweep(i: Val, nr: Val, rpreds: Val, idom: Val, changed: Val) -> Val {
    if (i >= nr) {
        cons(idom, changed)
    } else {
        let ni = xa_be_wasm_scfg_idom_node(rpreds.get(i), idom, None);
        let old = idom.get(i);
        let ch = ((!ni.is_none()) && (!(ni == old)));
        xa_be_wasm_scfg_idom_sweep(al_wrap((i + 1)), nr, rpreds, (if al_truthy(&(ch)) { map_put(idom, i, ni) } else { idom }), (if al_truthy(&(changed)) { changed } else { ch }))
    }
}

/// Iterate dominator sweeps until fixed point.
// local
fn xa_be_wasm_scfg_idom_fix(nr: Val, rpreds: Val, idom: Val) -> Val {
    let r = xa_be_wasm_scfg_idom_sweep(1, nr, rpreds, idom, None);
    if al_truthy(&(tail(r))) {
        xa_be_wasm_scfg_idom_fix(nr, rpreds, head(r))
    } else {
        head(r)
    }
}

/// True when RPO node `a` dominates RPO node `b` in dominator tree `idom`.
// local
fn xa_be_wasm_scfg_dom_p(a: Val, b: Val, idom: Val) -> Val {
    if (a == b) {
        true
    } else if ((b < a) || (b == 0)) {
        None
    } else {
        xa_be_wasm_scfg_dom_p(a, idom.get(b), idom)
    }
}

/// Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`.
// local
fn xa_be_wasm_scfg_red_p(back: Val, rpos: Val, idom: Val) -> Val {
    if back.is_none() {
        true
    } else if al_truthy(&(xa_be_wasm_scfg_dom_p(rpos.get(tail(head(back))), rpos.get(head(head(back))), idom))) {
        xa_be_wasm_scfg_red_p(tail(back), rpos, idom)
    } else {
        None
    }
}

/// Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`).
// local
fn xa_be_wasm_scfg_split_u(u: Val, vs: Val, idom: Val, dacc: Val, indeg: Val, nbacks: Val) -> Val {
    if vs.is_none() {
        vec![reverse(dacc), indeg, nbacks]
    } else {
        let v = head(vs);
        if al_truthy(&(xa_be_wasm_scfg_dom_p(v, u, idom))) {
            xa_be_wasm_scfg_split_u(u, tail(vs), idom, dacc, indeg, cons(cons(u, v), nbacks))
        } else {
            let c = indeg.get(v);
            xa_be_wasm_scfg_split_u(u, tail(vs), idom, cons(v, dacc), map_put(indeg, v, (if c.is_none() { 1 } else { al_wrap((c + 1)) })), nbacks)
        }
    }
}

/// Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`.
// local
fn xa_be_wasm_scfg_split_edges(i: Val, nr: Val, rsuccs: Val, idom: Val, dsuccs: Val, indeg: Val, nbacks: Val) -> Val {
    if (i >= nr) {
        vec![dsuccs, indeg, nbacks]
    } else {
        let r = xa_be_wasm_scfg_split_u(i, rsuccs.get(i), idom, None, indeg, nbacks);
        xa_be_wasm_scfg_split_edges(al_wrap((i + 1)), nr, rsuccs, idom, map_put(dsuccs, i, nth(0, r)), nth(1, r), nth(2, r))
    }
}

/// Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`.
// local
fn xa_be_wasm_scfg_loop_bfs(wl: Val, rpreds: Val, body: Val) -> Val {
    if wl.is_none() {
        body
    } else {
        let ps = rpreds.get(head(wl));
        xa_be_wasm_scfg_loop_bfs_ps(ps, tail(wl), rpreds, body)
    }
}

/// Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set.
// local
fn xa_be_wasm_scfg_loop_bfs_ps(ps: Val, wl: Val, rpreds: Val, body: Val) -> Val {
    if ps.is_none() {
        xa_be_wasm_scfg_loop_bfs(wl, rpreds, body)
    } else {
        let p = head(ps);
        if body.get(p).is_none() {
            xa_be_wasm_scfg_loop_bfs_ps(tail(ps), cons(p, wl), rpreds, map_put(body, p, true))
        } else {
            xa_be_wasm_scfg_loop_bfs_ps(tail(ps), wl, rpreds, body)
        }
    }
}

/// Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`.
// local
fn xa_be_wasm_scfg_build_loops(nbacks: Val, rpreds: Val, loops: Val) -> Val {
    if nbacks.is_none() {
        loops
    } else {
        let u = head(head(nbacks));
        let h = tail(head(nbacks));
        let cur = {
            let b = loops.get(h);
            if b.is_none() {
                map_put(HashMap::new(), h, true)
            } else {
                b
            }
        };
        let b1 = if cur.get(u).is_none() {
            xa_be_wasm_scfg_loop_bfs(vec![u], rpreds, map_put(cur, u, true))
        } else {
            cur
        };
        xa_be_wasm_scfg_build_loops(tail(nbacks), rpreds, map_put(loops, h, b1))
    }
}

/// Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level).
// local
fn xa_be_wasm_scfg_parent_of(x: Val, hs: Val, loops: Val, best: Val, best_sz: Val) -> Val {
    if hs.is_none() {
        best
    } else {
        let h = head(hs);
        let b = loops.get(h);
        let sz = b.len();
        if ((!(h == x)) && (!b.get(x).is_none()) && (sz < best_sz)) {
            xa_be_wasm_scfg_parent_of(x, tail(hs), loops, h, sz)
        } else {
            xa_be_wasm_scfg_parent_of(x, tail(hs), loops, best, best_sz)
        }
    }
}

/// Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header).
// local
fn xa_be_wasm_scfg_parents(i: Val, nr: Val, hs: Val, loops: Val, m: Val) -> Val {
    if (i >= nr) {
        m
    } else {
        xa_be_wasm_scfg_parents(al_wrap((i + 1)), nr, hs, loops, map_put(m, i, xa_be_wasm_scfg_parent_of(i, hs, loops, -1, 1000000000)))
    }
}

/// Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index.
// local
fn xa_be_wasm_scfg_pick_best(rq: Val, cold: Val, dsuccs: Val, best: Val) -> Val {
    if rq.is_none() {
        best
    } else {
        let x = head(rq);
        let xc = ((!cold.get(x).is_none()) && dsuccs.get(x).is_none());
        let bc = if best.is_none() {
            true
        } else {
            ((!cold.get(best).is_none()) && dsuccs.get(best).is_none())
        };
        let better = if best.is_none() {
            true
        } else {
            al_or((if (!al_truthy(&(xc))) { bc } else { None }), || (al_eq(xc, bc) && (x < best)))
        };
        xa_be_wasm_scfg_pick_best(tail(rq), cold, dsuccs, (if al_truthy(&(better)) { x } else { best }))
    }
}

/// Remove element `target` from list `xs`.
// local
fn xa_be_wasm_scfg_del(xs: Val, target: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == target) {
        xa_be_wasm_scfg_push_rev(acc, tail(xs))
    } else {
        xa_be_wasm_scfg_del(tail(xs), target, cons(head(xs), acc))
    }
}

/// Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue.
// local
fn xa_be_wasm_scfg_release(vs: Val, indeg: Val, ready: Val, parents: Val) -> Val {
    if vs.is_none() {
        cons(indeg, ready)
    } else {
        let v = head(vs);
        let d = al_wrap((indeg.get(v) - 1));
        let ind1 = map_put(indeg, v, d);
        if (d == 0) {
            let sc = parents.get(v);
            let rq = ready.get(sc);
            xa_be_wasm_scfg_release(tail(vs), ind1, map_put(ready, sc, cons(v, (if rq.is_none() { None } else { rq }))), parents)
        } else {
            xa_be_wasm_scfg_release(tail(vs), ind1, ready, parents)
        }
    }
}

/// Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`.
// local
fn xa_be_wasm_scfg_kahn(active: Val, ready: Val, indeg: Val, dsuccs: Val, loops: Val, parents: Val, cold: Val, pos: Val, emitted: Val, lstart: Val, lend: Val) -> Val {
    if active.is_none() {
        vec![reverse(emitted), lstart, lend]
    } else {
        let sc = head(active);
        let rq = ready.get(sc);
        if rq.is_none() {
            xa_be_wasm_scfg_kahn(tail(active), ready, indeg, dsuccs, loops, parents, cold, pos, emitted, lstart, (if (sc >= 0) { map_put(lend, sc, al_wrap((pos - 1))) } else { lend }))
        } else {
            let u = xa_be_wasm_scfg_pick_best(rq, cold, dsuccs, None);
            let rdy0 = map_put(ready, sc, xa_be_wasm_scfg_del(rq, u, None));
            let rel = xa_be_wasm_scfg_release(dsuccs.get(u), indeg, rdy0, parents);
            let is_hdr = (!loops.get(u).is_none());
            xa_be_wasm_scfg_kahn((if al_truthy(&(is_hdr)) { cons(u, active) } else { active }), tail(rel), head(rel), dsuccs, loops, parents, cold, al_wrap((pos + 1)), cons(u, emitted), (if al_truthy(&(is_hdr)) { map_put(lstart, u, pos) } else { lstart }), lend)
        }
    }
}

/// Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`.
// local
fn xa_be_wasm_scfg_cold_map(rpo: Val, ri: Val, blks: Val, m: Val) -> Val {
    if rpo.is_none() {
        m
    } else {
        let b = xa_air_v_blk_at(blks, head(rpo));
        xa_be_wasm_scfg_cold_map(tail(rpo), al_wrap((ri + 1)), blks, if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold"))) {
            map_put(m, ri, true)
        } else {
            m
        })
    }
}

/// Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`.
// local
fn xa_be_wasm_scfg_reorder_blks(ord: Val, rpo_vec: Val, blks: Val, acc: Val) -> Val {
    if ord.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_be_wasm_scfg_reorder_blks(tail(ord), rpo_vec, blks, cons(xa_air_v_blk_at(blks, al_vec_ref(rpo_vec, head(ord))), acc))
    }
}

/// Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`.
// local
fn xa_be_wasm_scfg_remap_loops(hs: Val, lstart: Val, lend: Val, m: Val) -> Val {
    if hs.is_none() {
        m
    } else {
        let h = head(hs);
        let s = lstart.get(h);
        let e = lend.get(h);
        xa_be_wasm_scfg_remap_loops(tail(hs), lstart, lend, (if (s.is_none() || e.is_none()) { m } else { map_put(m, s, e) }))
    }
}

/// Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`.
// local
fn xa_be_wasm_scfg_cert_vs(u: Val, vs: Val, lend: Val) -> Val {
    if vs.is_none() {
        true
    } else if (head(vs) > u) {
        xa_be_wasm_scfg_cert_vs(u, tail(vs), lend)
    } else if al_truthy(&({
        let e = lend.get(head(vs));
        ((!e.is_none()) && (u <= e))
    })) {
        xa_be_wasm_scfg_cert_vs(u, tail(vs), lend)
    } else {
        None
    }
}

/// Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant.
// local
fn xa_be_wasm_scfg_cert_edges(i: Val, nr: Val, succs1: Val, lend: Val) -> Val {
    if (i >= nr) {
        true
    } else if al_truthy(&(xa_be_wasm_scfg_cert_vs(i, succs1.get(i), lend))) {
        xa_be_wasm_scfg_cert_edges(al_wrap((i + 1)), nr, succs1, lend)
    } else {
        None
    }
}

/// Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`).
// local
fn xa_be_wasm_scfg_cert_pair(h1: Val, e1: Val, hs: Val, lend: Val) -> Val {
    if hs.is_none() {
        true
    } else {
        let h2 = head(hs);
        let e2 = lend.get(h2);
        let ok = (if (h1 == h2) { true } else { (if (h1 < h2) { ((e1 < h2) || (e2 <= e1)) } else { ((e2 < h1) || (e1 <= e2)) }) });
        if al_truthy(&(ok)) {
            xa_be_wasm_scfg_cert_pair(h1, e1, tail(hs), lend)
        } else {
            None
        }
    }
}

/// Certify all loop intervals in `hs` are properly nested.
// local
fn xa_be_wasm_scfg_cert_loops(hs: Val, all_hs: Val, lend: Val) -> Val {
    if hs.is_none() {
        true
    } else if al_truthy(&(xa_be_wasm_scfg_cert_pair(head(hs), lend.get(head(hs)), all_hs, lend))) {
        xa_be_wasm_scfg_cert_loops(tail(hs), all_hs, lend)
    } else {
        None
    }
}

/// Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins.
// local
fn xa_be_wasm_scfg_mark_vs(vs: Val, min_j: Val, skip_j: Val, m: Val) -> Val {
    if vs.is_none() {
        m
    } else {
        let v = head(vs);
        xa_be_wasm_scfg_mark_vs(tail(vs), min_j, skip_j, (if ((v >= min_j) && (!(v == skip_j))) { map_put(m, v, true) } else { m }))
    }
}

/// Collect all forward label targets across blocks `i..nr-1` of `blks1`.
// local
fn xa_be_wasm_scfg_need_lbls(blks1: Val, succs1: Val, inlif: Val, i: Val, nr: Val, m: Val) -> Val {
    if (i >= nr) {
        m
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks1, i));
        let min_j = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch")) {
            al_wrap((i + 1))
        } else {
            al_wrap((i + 2))
        };
        let il = inlif.get(i);
        let skip_j = (if il.is_none() { None } else { nth(1, il) });
        xa_be_wasm_scfg_need_lbls(blks1, succs1, inlif, al_wrap((i + 1)), nr, xa_be_wasm_scfg_mark_vs(succs1.get(i), min_j, skip_j, m))
    }
}

/// Build a set of block indices that are the closing end of any loop in `lend`.
// local
fn xa_be_wasm_scfg_end_set(hs: Val, lend: Val, m: Val) -> Val {
    if hs.is_none() {
        m
    } else {
        xa_be_wasm_scfg_end_set(tail(hs), lend, map_put(m, lend.get(head(hs)), true))
    }
}

/// True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`.
// local
fn xa_be_wasm_scfg_inlif_tm_ok_p(tm: Val, bidx1: Val, mid: Val, join: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        if ((op == "trap") || (op == "ret") || (op == "unreachable")) {
            true
        } else if (op == "jump") {
            (bidx1.get(xa_air_v_op_arg1(head(args))) == join)
        } else if (op == "br") {
            let bt = nth(1, args);
            let bf = nth(2, args);
            let ti = bidx1.get(xa_air_v_op_arg1(bt));
            let fi = bidx1.get(xa_air_v_op_arg1(bf));
            (
                ((ti == join) && ((!(fi == join)) && ((!(fi == mid)) && xa_air_v_op_arg2(bf).is_none()))) ||
                ((fi == join) && ((!(ti == join)) && ((!(ti == mid)) && xa_air_v_op_arg2(bt).is_none())))
            )
        } else {
            None
        }
    }
}

/// Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission.
// local
fn xa_be_wasm_scfg_inlif_scan(blks1: Val, bidx1: Val, preds1: Val, lend: Val, ends: Val, i: Val, nr: Val, inlif: Val, skip: Val) -> Val {
    if (al_wrap((i + 2)) >= nr) {
        cons(inlif, skip)
    } else if (!skip.get(i).is_none()) {
        xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)
    } else {
        let bi = i;
        let mid = al_wrap((i + 1));
        let join = al_wrap((i + 2));
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks1, bi));
        let ok0 = if (!tm.is_none()) {
            if (xa_air_term_op(tm).to_string() == "br") {
                if (preds1.get(mid) == vec![bi]) {
                    if (xa_air_blk_params(xa_air_v_blk_at(blks1, mid))).is_none() {
                        if lend.get(mid).is_none() {
                            if lend.get(join).is_none() {
                                if ends.get(bi).is_none() {
                                    if ends.get(mid).is_none() {
                                        xa_be_wasm_scfg_inlif_tm_ok_p(xa_air_blk_term(xa_air_v_blk_at(blks1, mid)), bidx1, mid, join)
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
        };
        if (!al_truthy(&(ok0))) {
            xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)
        } else {
            let args = xa_air_term_args(tm);
            let bt = nth(1, args);
            let bf = nth(2, args);
            let ti = bidx1.get(xa_air_v_op_arg1(bt));
            let fi = bidx1.get(xa_air_v_op_arg1(bf));
            let case1 = ((ti == join) && ((fi == mid) && xa_air_v_op_arg2(bf).is_none()));
            let case2 = ((fi == join) && ((ti == mid) && xa_air_v_op_arg2(bt).is_none()));
            if (al_truthy(&(case1)) || al_truthy(&(case2))) {
                let ej = (if al_truthy(&(case1)) { bt } else { bf });
                let inv_p = case1;
                xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 2)), nr, map_put(inlif, bi, vec![mid, join, ej, inv_p]), map_put(skip, mid, true))
            } else {
                xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)
            }
        }
    }
}

/// Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`.
// local
fn xa_be_wasm_scfg_inlif_plan(blks1: Val, bidx1: Val, succs1: Val, lend: Val, nr: Val) -> Val {
    let preds1 = xa_be_wasm_scfg_preds_from_succs(0, nr, succs1, HashMap::new());
    let ends = xa_be_wasm_scfg_end_set(map_keys(lend), lend, HashMap::new());
    xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, 0, nr, HashMap::new(), HashMap::new())
}

/// Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`.
// local
fn xa_be_wasm_scfg_preds_from_succs(i: Val, nr: Val, succs: Val, preds: Val) -> Val {
    if (i >= nr) {
        preds
    } else {
        xa_be_wasm_scfg_preds_from_succs(al_wrap((i + 1)), nr, succs, xa_be_wasm_scfg_add_preds(i, succs.get(i), preds))
    }
}

/// Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`.
// local
fn xa_be_wasm_scfg_emit_mid_term(tm: Val, mid: Val, join: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_term_op(tm).to_string();
    let args = xa_air_term_args(tm);
    if (op == "jump") {
        xa_be_wasm_edge_copy(head(args), join, fx, mc, acc)
    } else if (op == "br") {
        let c0 = nth(0, args);
        let bt = nth(1, args);
        let bf = nth(2, args);
        let ti = xa_be_wasm_edge_idx(bt, fx);
        let other = (if (ti == join) { bf } else { bt });
        let jedge = (if (ti == join) { bt } else { bf });
        let r0 = xa_be_wasm_push_br_cond(c0, (ti == join), fx, mc, acc);
        let a1 = xa_be_wasm_brif(other, mid, 1, fx, head(r0));
        xa_be_wasm_edge_copy(jedge, join, fx, tail(r0), a1)
    } else {
        xa_be_wasm_lower_term(tm, mid, fx, mc, acc)
    }
}

/// Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`.
// local
fn xa_be_wasm_scfg_emit_inlif(blks: Val, bi: Val, il: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let mid = nth(0, il);
    let join = nth(1, il);
    let ej = nth(2, il);
    let inv_p = nth(3, il);
    let b0 = xa_air_v_blk_at(blks, bi);
    let i0 = xa_air_blk_insts(b0);
    let r0 = xa_be_wasm_emit_insts(i0, 0, xa_air_v_ninsts(i0), bi, fx, mc, acc);
    let r1 = xa_be_wasm_edge_copy(ej, join, fx, tail(r0), head(r0));
    let c0 = nth(0, xa_air_term_args(xa_air_blk_term(b0)));
    let r2 = xa_be_wasm_push_br_cond(c0, inv_p, fx, tail(r1), head(r1));
    let bm = xa_air_v_blk_at(blks, mid);
    let im = xa_air_blk_insts(bm);
    let r3 = xa_be_wasm_emit_insts(
        im,
        0,
        xa_air_v_ninsts(im),
        mid,
        map_put(fx, "cur-bi", mid),
        tail(r2),
        xa_obj_wasm_if(64, head(r2))
    );
    let r4 = xa_be_wasm_scfg_emit_mid_term(xa_air_blk_term(bm), mid, join, map_put(fx, "cur-bi", mid), tail(r3), head(r3));
    cons(xa_obj_wasm_end(head(r4)), tail(r4))
}

/// Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope.
// local
fn xa_be_wasm_scfg_owner(t0: Val, hs: Val, lend: Val, best: Val) -> Val {
    if hs.is_none() {
        best
    } else {
        let h = head(hs);
        let e = lend.get(h);
        xa_be_wasm_scfg_owner(t0, tail(hs), lend, (if ((h < t0) && (t0 <= e) && (h > best)) { h } else { best }))
    }
}

/// Insert integer `x` into descending-sorted list `xs`.
// local
fn xa_be_wasm_scfg_ins_desc(x: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_be_wasm_scfg_push_rev(acc, vec![x])
    } else if (x > head(xs)) {
        xa_be_wasm_scfg_push_rev(acc, cons(x, xs))
    } else {
        xa_be_wasm_scfg_ins_desc(x, tail(xs), cons(head(xs), acc))
    }
}

/// Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost).
// local
fn xa_be_wasm_scfg_scope_tgts(ts: Val, hs: Val, lend: Val, m: Val) -> Val {
    if ts.is_none() {
        m
    } else {
        let t0 = head(ts);
        let ow = xa_be_wasm_scfg_owner(t0, hs, lend, -1);
        let cur = {
            let c = m.get(ow);
            if c.is_none() {
                None
            } else {
                c
            }
        };
        xa_be_wasm_scfg_scope_tgts(tail(ts), hs, lend, map_put(m, ow, xa_be_wasm_scfg_ins_desc(t0, cur, None)))
    }
}

/// Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`.
// local
fn xa_be_wasm_scfg_in_loop_range(i: Val, e: Val, blks1: Val, m: Val) -> Val {
    if (i > e) {
        m
    } else {
        let b = xa_air_v_blk_at(blks1, i);
        xa_be_wasm_scfg_in_loop_range(al_wrap((i + 1)), e, blks1, if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold"))) {
            m
        } else {
            map_put(m, i, true)
        })
    }
}

/// Build set of non-cold loop blocks across all loop headers `hs`.
// local
fn xa_be_wasm_scfg_in_loops(hs: Val, lend: Val, blks1: Val, m: Val) -> Val {
    if hs.is_none() {
        m
    } else {
        xa_be_wasm_scfg_in_loops(tail(hs), lend, blks1, xa_be_wasm_scfg_in_loop_range(head(hs), lend.get(head(hs)), blks1, m))
    }
}

/// Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`.
pub fn xa_be_wasm_scfg_plan(blks: Val, nb: Val, has_hnd: Val) -> Val {
    if (al_truthy(&(has_hnd)) || (nb <= 0)) {
        None
    } else {
        let bidx0 = xa_be_wasm_bidx_loop(blks, 0, nb, HashMap::new());
        let succs0 = xa_be_wasm_scfg_succs(blks, 0, nb, bidx0, HashMap::new());
        let dr = xa_be_wasm_scfg_dfs(vec![cons(sym("enter"), 0)], succs0, HashMap::new(), HashMap::new(), None, None);
        let rpo = nth(0, dr);
        let nr = xa_list_len(rpo);
        let rpos = xa_be_wasm_scfg_rpo_pos(rpo, 0, HashMap::new());
        let rg = xa_be_wasm_scfg_rgraph(rpo, 0, rpos, succs0, HashMap::new(), HashMap::new());
        let idom = xa_be_wasm_scfg_idom_fix(nr, tail(rg), map_put(HashMap::new(), 0, 0));
        if (!(al_truthy(&(xa_be_wasm_scfg_red_p(nth(2, dr), rpos, idom))))) {
            None
        } else {
            let sp = xa_be_wasm_scfg_split_edges(0, nr, head(rg), idom, HashMap::new(), HashMap::new(), None);
            let loops = xa_be_wasm_scfg_build_loops(nth(2, sp), tail(rg), HashMap::new());
            let hs = map_keys(loops);
            let parents = xa_be_wasm_scfg_parents(0, nr, hs, loops, HashMap::new());
            let cold = xa_be_wasm_scfg_cold_map(rpo, 0, blks, HashMap::new());
            let kr = xa_be_wasm_scfg_kahn(vec![-1], map_put(HashMap::new(), -1, vec![0]), nth(1, sp), nth(0, sp), loops, parents, cold, 0, None, HashMap::new(), HashMap::new());
            let ord = nth(0, kr);
            if (!((xa_list_len(ord) == nr) && pairp(ord) && (head(ord) == 0))) {
                None
            } else {
                let blks1 = xa_be_wasm_scfg_reorder_blks(ord, xa_air_list_to_vec(rpo), blks, None);
                let lend = xa_be_wasm_scfg_remap_loops(hs, nth(1, kr), nth(2, kr), HashMap::new());
                let bidx1 = xa_be_wasm_bidx_loop(blks1, 0, nr, HashMap::new());
                let succs1 = xa_be_wasm_scfg_succs(blks1, 0, nr, bidx1, HashMap::new());
                let lhs = map_keys(lend);
                if (al_truthy(&(xa_be_wasm_scfg_cert_edges(0, nr, succs1, lend))) &&
                    al_truthy(&(xa_be_wasm_scfg_cert_loops(lhs, lhs, lend)))) {
                    let ilp = xa_be_wasm_scfg_inlif_plan(blks1, bidx1, succs1, lend, nr);
                    let nlbl = xa_be_wasm_scfg_need_lbls(blks1, succs1, head(ilp), 0, nr, HashMap::new());
                    let stgts = xa_be_wasm_scfg_scope_tgts(map_keys(nlbl), lhs, lend, HashMap::new());
                    let ilb = xa_be_wasm_scfg_in_loops(lhs, lend, blks1, HashMap::new());
                    vec![blks1, lend, nlbl, stgts, ilb, head(ilp), tail(ilp)]
                } else {
                    None
                }
            }
        }
    }
}

/// Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`.
pub fn xa_be_wasm_scfg_depth(kind: Val, target: Val, d: Val, lstack: Val) -> Val {
    if lstack.is_none() {
        panic!("{}", concat("xa-be-wasm: missing structured label ", target.to_string()));
    } else if (al_eq(head(head(lstack)), kind) && (tail(head(lstack)) == target)) {
        d
    } else {
        xa_be_wasm_scfg_depth(kind, target, al_wrap((d + 1)), tail(lstack))
    }
}

/// Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`.
// local
fn xa_be_wasm_scfg_open_blks(ts: Val, lstack: Val, acc: Val) -> Val {
    if ts.is_none() {
        cons(lstack, acc)
    } else {
        xa_be_wasm_scfg_open_blks(tail(ts), cons(cons(sym("blk"), head(ts)), lstack), xa_obj_wasm_block(64, acc))
    }
}

/// Close any loops on top of `lstack` whose `lend` equals `bi`.
// local
fn xa_be_wasm_scfg_close_loops(bi: Val, lend: Val, lstack: Val, acc: Val) -> Val {
    if (pairp(lstack) &&
        al_eq(head(head(lstack)), sym("loop")) &&
        (lend.get(tail(head(lstack))) == bi)) {
        xa_be_wasm_scfg_close_loops(bi, lend, tail(lstack), xa_obj_wasm_end(acc))
    } else {
        cons(lstack, acc)
    }
}

/// Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`.
// local
fn xa_be_wasm_scfg_emit_blks(blks: Val, bi: Val, nb: Val, lend: Val, nlbl: Val, stgts: Val, inlif: Val, iskip: Val, lstack: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (bi >= nb) {
        if lstack.is_none() {
            cons(acc, mc)
        } else {
            panic!("{}", "xa-be-wasm: unclosed structured CFG labels at end of function");
        }
    } else if (!iskip.get(bi).is_none()) {
        xa_be_wasm_scfg_emit_blks(blks, al_wrap((bi + 1)), nb, lend, nlbl, stgts, inlif, iskip, lstack, fx, mc, acc)
    } else {
        let close_b = (pairp(lstack) && (al_eq(head(head(lstack)), sym("blk")) && (tail(head(lstack)) == bi)));
        let _chk = if ((!nlbl.get(bi).is_none()) && (!al_truthy(&(close_b)))) {
            panic!("{}", "xa-be-wasm: misaligned structured block label")
        } else {
            true
        };
        let ls1 = (if al_truthy(&(close_b)) { tail(lstack) } else { lstack });
        let a1 = (if al_truthy(&(close_b)) { xa_obj_wasm_end(acc) } else { acc });
        let is_lp = (!lend.get(bi).is_none());
        let ls2 = (if al_truthy(&(is_lp)) { cons(cons(sym("loop"), bi), ls1) } else { ls1 });
        let a2 = (if al_truthy(&(is_lp)) { xa_obj_wasm_loop(64, a1) } else { a1 });
        let opn = if al_truthy(&(is_lp)) {
            xa_be_wasm_scfg_open_blks(stgts.get(bi), ls2, a2)
        } else {
            cons(ls2, a2)
        };
        let fx1 = map_put(map_put(fx, "lstack", head(opn)), "cur-bi", bi);
        let il = inlif.get(bi);
        let r = if il.is_none() {
            xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, bi), bi, fx1, mc, tail(opn))
        } else {
            xa_be_wasm_scfg_emit_inlif(blks, bi, il, fx1, mc, tail(opn))
        };
        let cl = xa_be_wasm_scfg_close_loops(bi, lend, head(opn), head(r));
        xa_be_wasm_scfg_emit_blks(blks, al_wrap((bi + 1)), nb, lend, nlbl, stgts, inlif, iskip, head(cl), fx, tail(r), tail(cl))
    }
}

/// Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`).
pub fn xa_be_wasm_scfg_emit_body(fn_: Val, fx: Val, mc: Val) -> Val {
    let scfg = fx.get("scfg");
    let blks = nth(0, scfg);
    let lend = nth(1, scfg);
    let nlbl = nth(2, scfg);
    let stgts = nth(3, scfg);
    let inlif = nth(5, scfg);
    let iskip = nth(6, scfg);
    let a0 = xa_be_wasm_init_slot_params(
        fn_,
        fx,
        xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn_), mc, None))
    );
    let a0b = if al_truthy(&(fx.get("use-tlim8"))) {
        xa_obj_wasm_local_set(fx.get("tlim8"), xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), a0))
    } else {
        a0
    };
    let opn = xa_be_wasm_scfg_open_blks(stgts.get(-1), None, a0b);
    let r = xa_be_wasm_scfg_emit_blks(blks, 0, fx.get("nb"), lend, nlbl, stgts, inlif, iskip, head(opn), fx, mc, tail(opn));
    cons(xa_obj_wasm_unreachable(head(r)), tail(r))
}

/// AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback.
// local
fn xa_be_wasm_scfg_fixture() -> Val {
    vec![
        sym("air-module"),
        sym("wasmscfg"),
        vec![
            sym("func"),
            sym("nested2"),
            vec![vec![sym("n"), sym("i64")], vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("div")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("n"), sym("i64")], vec![sym("m"), sym("i64")]],
                vec![sym("jump"), vec![sym("outer"), vec![sym("i"), 0], vec![sym("i"), 0]]]
            ],
            vec![
                sym("block"),
                sym("outer"),
                vec![vec![sym("i"), sym("i64")], vec![sym("acc"), sym("i64")]],
                vec![sym("="), vec![sym("co"), sym("b1")], vec![sym("l.lt"), sym("i"), sym("n")]],
                vec![
                    sym("br"),
                    sym("co"),
                    vec![sym("inner"), vec![sym("i"), 0], sym("acc")],
                    vec![sym("done"), sym("acc")]
                ]
            ],
            vec![
                sym("block"),
                sym("inner"),
                vec![vec![sym("j"), sym("i64")], vec![sym("s"), sym("i64")]],
                vec![sym("="), vec![sym("ci"), sym("b1")], vec![sym("l.lt"), sym("j"), sym("m")]],
                vec![sym("br"), sym("ci"), sym("step"), sym("next")]
            ],
            vec![
                sym("block"),
                sym("step"),
                None,
                vec![sym("="), vec![sym("p"), sym("i64")], vec![sym("l.mul"), sym("i"), sym("j")]],
                vec![sym("="), vec![sym("s1"), sym("i64")], vec![sym("l.add"), sym("s"), sym("p")]],
                vec![sym("="), vec![sym("j1"), sym("i64")], vec![sym("l.add"), sym("j"), vec![sym("i"), 1]]],
                vec![sym("jump"), vec![sym("inner"), sym("j1"), sym("s1")]]
            ],
            vec![
                sym("block"),
                sym("next"),
                None,
                vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i"), vec![sym("i"), 1]]],
                vec![sym("jump"), vec![sym("outer"), sym("i1"), sym("s")]]
            ],
            vec![sym("block"), sym("done"), vec![vec![sym("r"), sym("i64")]], vec![sym("ret"), sym("r")]]
        ],
        vec![
            sym("func"),
            sym("irred"),
            vec![vec![sym("c"), sym("b1")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("div")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("c"), sym("b1")], vec![sym("n"), sym("i64")]],
                vec![
                    sym("br"),
                    sym("c"),
                    vec![sym("ba"), sym("n"), vec![sym("i"), 1]],
                    vec![sym("bb"), sym("n"), vec![sym("i"), 2]]
                ]
            ],
            vec![
                sym("block"),
                sym("ba"),
                vec![vec![sym("ka"), sym("i64")], vec![sym("sa"), sym("i64")]],
                vec![sym("="), vec![sym("da"), sym("b1")], vec![sym("l.le"), sym("ka"), vec![sym("i"), 0]]],
                vec![sym("="), vec![sym("ka1"), sym("i64")], vec![sym("l.sub"), sym("ka"), vec![sym("i"), 1]]],
                vec![sym("="), vec![sym("sa1"), sym("i64")], vec![sym("l.add"), sym("sa"), vec![sym("i"), 10]]],
                vec![sym("br"), sym("da"), vec![sym("exit"), sym("sa")], vec![sym("bb"), sym("ka1"), sym("sa1")]]
            ],
            vec![
                sym("block"),
                sym("bb"),
                vec![vec![sym("kb"), sym("i64")], vec![sym("sb"), sym("i64")]],
                vec![sym("="), vec![sym("db"), sym("b1")], vec![sym("l.le"), sym("kb"), vec![sym("i"), 0]]],
                vec![sym("="), vec![sym("kb1"), sym("i64")], vec![sym("l.sub"), sym("kb"), vec![sym("i"), 1]]],
                vec![sym("="), vec![sym("sb1"), sym("i64")], vec![sym("l.add"), sym("sb"), vec![sym("i"), 3]]],
                vec![sym("br"), sym("db"), vec![sym("exit"), sym("sb")], vec![sym("ba"), sym("kb1"), sym("sb1")]]
            ],
            vec![sym("block"), sym("exit"), vec![vec![sym("r"), sym("i64")]], vec![sym("ret"), sym("r")]]
        ],
        vec![
            sym("func"),
            sym("phi_swap"),
            vec![vec![sym("n"), sym("i64")], vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("div")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("n"), sym("i64")], vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
                vec![sym("jump"), vec![sym("hdr"), sym("n"), sym("a"), sym("b")]]
            ],
            vec![
                sym("block"),
                sym("hdr"),
                vec![vec![sym("k"), sym("i64")], vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
                vec![sym("="), vec![sym("z"), sym("b1")], vec![sym("l.le"), sym("k"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("z"), sym("done"), sym("step")]
            ],
            vec![
                sym("block"),
                sym("step"),
                None,
                vec![sym("="), vec![sym("k1"), sym("i64")], vec![sym("l.sub"), sym("k"), vec![sym("i"), 1]]],
                vec![sym("="), vec![sym("ny"), sym("i64")], vec![sym("l.add"), sym("x"), sym("y")]],
                vec![sym("jump"), vec![sym("hdr"), sym("k1"), sym("y"), sym("ny")]]
            ],
            vec![sym("block"), sym("done"), None, vec![sym("ret"), sym("x")]]
        ]
    ]
}

/// Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode.
// local
fn xa_be_wasm_scfg_fixture_fn(fn_: Val, type_i: Val, expect_scfg: Val) -> Val {
    let mc = map_put(HashMap::new(), "nogc", HashMap::new());
    let fx = xa_be_wasm_mk_fx(fn_, None, None, None, mc);
    let has_scfg = (!fx.get("scfg").is_none());
    let has_disp = (!fx.get("dispatch-depths").is_none());
    let _ = if (al_eq(has_scfg, expect_scfg) && al_eq(has_disp, (!al_truthy(&(expect_scfg))))) {
        true
    } else {
        panic!("{}", concat("scfg fixture mode mismatch for ", xa_air_fn_name(fn_).to_string()))
    };
    let r = xa_be_wasm_emit_body(fn_, fx, mc);
    let pv = xa_be_wasm_param_vts(xa_air_fn_params(fn_), None);
    let pp = xa_obj_wasm_pp_body(reverse(head(r)), xa_list_len(pv), reverse(fx.get("ltypes")), vec![126], 0);
    vec![type_i, nth(2, pp), xa_obj_wasm_pp_fix(nth(0, pp), HashMap::new(), nth(3, pp), None)]
}

/// Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`.
// !caps: (!io !fs)
pub fn xa_be_wasm_scfg_selftest_cli() -> Val {
    let av = xa_obj_cli_after_dd(sys_argv());
    let parsed = xa_air_parse_mod(xa_be_wasm_scfg_fixture());
    let m = (if al_truthy(&(xa_air_err_p(parsed))) { panic!("{}", tail(parsed)) } else { tail(parsed) });
    let chk = xa_air_verify_mod_opts(m, true);
    let fs = if al_truthy(&(head(chk))) {
        xa_air_mod_funcs(m)
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, chk), ""))
    };
    let bytes = xa_obj_wasm_emit(
        vec![
            cons(
                sym("types"),
                vec![
                    vec![vec![126, 126], vec![126]],
                    vec![vec![127, 126], vec![126]],
                    vec![vec![126, 126, 126], vec![126]]
                ]
            ),
            cons(
                sym("funcs"),
                vec![
                    xa_be_wasm_scfg_fixture_fn(nth(0, fs), 0, true),
                    xa_be_wasm_scfg_fixture_fn(nth(1, fs), 1, None),
                    xa_be_wasm_scfg_fixture_fn(nth(2, fs), 2, true)
                ]
            ),
            cons(sym("memory"), vec![1, 1]),
            cons(sym("globals"), xa_be_wasm_globals(61440, 0, 0, HashMap::new())),
            cons(
                sym("exports"),
                vec![vec!["nested2", 0, 0], vec!["irred", 0, 1], vec!["phi_swap", 0, 2], vec!["memory", 2, 0]]
            )
        ]
    );
    xa_obj_write_file(head(av), bytes);
    0
}

/// True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted).
pub fn xa_be_wasm_may_grow_p(ins: Val, ng: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    if al_truthy(&(xa_be_wasm_safepoint_p(ins, ng))) {
        true
    } else if ((op == "call.ext.raw") ||
        (op == "l.sys") ||
        (op == "call") ||
        (op == "call.u") ||
        (op == "call.clo")) {
        true
    } else if (op == "call.rt") {
        let nm = xa_air_v_callee_name(xa_air_inst_args(ins));
        (!((nm == "rt_w1d_vec_writable") || (nm == "rt_w1d_in_nursery")))
    } else {
        None
    }
}

/// Extract `(list base-var const-off width is-load)` for a fixed-offset `l.load*`/`l.store*`, or `nil`.
// local
fn xa_be_wasm_mchk_access(ins: Val, valtbl: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    if ((op == "l.load") || (op == "l.load.imm") || (op == "l.load.acq") || (op == "l.load.sc")) {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let bop = nth(0, rest);
        let off = (if pairp(tail(rest)) { nth(1, rest) } else { vec![sym("imm-i"), 0] });
        let d = head(xa_air_inst_dsts(ins));
        let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) &&
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) &&
            (xa_air_v_op_arg1(off) >= -2147483648) &&
            (xa_air_v_op_arg1(off) <= 2147483647)) {
            vec![xa_air_v_op_arg1(bop), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), true]
        } else {
            None
        }
    } else if ((op == "l.store") || (op == "l.store.rel") || (op == "l.store.sc")) {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let bop = nth(0, rest);
        let off = nth(1, rest);
        let vop = nth(2, rest);
        let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)) } else { ty });
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) &&
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) &&
            (xa_air_v_op_arg1(off) >= -2147483648) &&
            (xa_air_v_op_arg1(off) <= 2147483647)) {
            vec![xa_air_v_op_arg1(bop), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), None]
        } else {
            None
        }
    } else {
        None
    }
}

/// True when offset map `om` (`off -> width`) covers `[k, k + w)`.
// local
fn xa_be_wasm_mchk_covered_p(ks: Val, om: Val, k: Val, w: Val) -> Val {
    if ks.is_none() {
        None
    } else {
        let k0 = head(ks);
        let w0 = om.get(k0);
        if ((k0 <= k) && ((k + w) <= (k0 + w0))) {
            true
        } else {
            xa_be_wasm_mchk_covered_p(tail(ks), om, k, w)
        }
    }
}

/// Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`.
// local
fn xa_be_wasm_mchk_add(cm: Val, bnm: Val, k: Val, w: Val) -> Val {
    let om = {
        let v = cm.get(bnm);
        if v.is_none() {
            HashMap::new()
        } else {
            v
        }
    };
    let old = om.get(k);
    map_put(cm, bnm, map_put(om, k, (if (old.is_none() || (w > old)) { w } else { old })))
}

/// Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`).
// local
fn xa_be_wasm_mchk_inter_om(ks: Val, om1: Val, om2: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let w1 = om1.get(k);
        let w2 = om2.get(k);
        xa_be_wasm_mchk_inter_om(tail(ks), om1, om2, (if w2.is_none() { acc } else { map_put(acc, k, (if (w1 < w2) { w1 } else { w2 })) }))
    }
}

/// Intersect two base-check maps `cm1` and `cm2`.
// local
fn xa_be_wasm_mchk_inter(ks: Val, cm1: Val, cm2: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let b = head(ks);
        let om2 = cm2.get(b);
        if om2.is_none() {
            xa_be_wasm_mchk_inter(tail(ks), cm1, cm2, acc)
        } else {
            let om = xa_be_wasm_mchk_inter_om(map_keys(cm1.get(b)), cm1.get(b), om2, HashMap::new());
            xa_be_wasm_mchk_inter(tail(ks), cm1, cm2, (if (om.len() > 0) { map_put(acc, b, om) } else { acc }))
        }
    }
}

/// Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`.
// local
fn xa_be_wasm_mchk_meet(ps: Val, bi: Val, outs: Val, found: Val, cur: Val) -> Val {
    if ps.is_none() {
        if al_truthy(&(found)) {
            cur
        } else {
            HashMap::new()
        }
    } else {
        let p = head(ps);
        if (p >= bi) {
            HashMap::new()
        } else {
            let om = outs.get(p);
            if om.is_none() {
                HashMap::new()
            } else {
                xa_be_wasm_mchk_meet(tail(ps), bi, outs, true, if (!al_truthy(&(found))) {
                    om
                } else {
                    xa_be_wasm_mchk_inter(map_keys(cur), cur, om, HashMap::new())
                })
            }
        }
    }
}

/// True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base.
// local
fn xa_be_wasm_mchk_pure_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    xa_be_wasm_str_case(
        op,
        ("h.const"(
            "h.refine",
            "l.mov",
            "l.val.bits",
            "l.fix.word",
            "l.tag",
            "l.untag",
            "l.addr",
            "l.ptr.add",
            "l.i64.to.ptr",
            "l.ptr.to.i64",
            "l.add",
            "l.sub",
            "l.mul",
            "l.and",
            "l.or",
            "l.xor",
            "l.shl",
            "l.shr",
            "l.sar",
            "l.eq",
            "l.ne",
            "l.lt",
            "l.le",
            "l.gt",
            "l.ge",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "l.select",
            "l.zext",
            "l.sext",
            "l.trunc",
            "l.bitcast",
            "l.not",
            "l.neg",
            "l.clz",
            "l.ctz",
            "l.popcnt",
            "l.bswap",
            "l.fadd",
            "l.fsub",
            "l.fmul",
            "l.fdiv",
            "l.fcmp",
            "l.fmin",
            "l.fmax",
            "l.fsqrt",
            "l.cvt.i64.f64",
            "l.cvt.f64.i64",
            "l.cvt.f32.f64",
            "l.cvt.f64.f32",
            "l.tc.load",
            "l.cpu.has"
        ))(true),
        else_(None)
    )
}

/// Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`.
// local
fn xa_be_wasm_mchk_span_ahead(insts: Val, j: Val, n: Val, bnm: Val, lo: Val, hi: Val, cnt: Val, valtbl: Val) -> Val {
    if (j >= n) {
        if ((cnt >= 2) && ((hi - lo) <= 4096)) {
            cons(lo, (hi - lo))
        } else {
            None
        }
    } else {
        let ins = xa_air_v_inst_at(insts, j);
        let acc = xa_be_wasm_mchk_access(ins, valtbl);
        if ((!acc.is_none()) && al_truthy(&(nth(3, acc))) && (nth(0, acc) == bnm)) {
            let k = nth(1, acc);
            let e = (k + nth(2, acc));
            let nlo = (if (k < lo) { k } else { lo });
            let nhi = (if (e > hi) { e } else { hi });
            if ((nhi - nlo) <= 4096) {
                xa_be_wasm_mchk_span_ahead(insts, al_wrap((j + 1)), n, bnm, nlo, nhi, al_wrap((cnt + 1)), valtbl)
            } else if (cnt >= 2) {
                cons(lo, (hi - lo))
            } else {
                None
            }
        } else if al_truthy(&(xa_be_wasm_mchk_pure_p(ins))) {
            xa_be_wasm_mchk_span_ahead(insts, al_wrap((j + 1)), n, bnm, lo, hi, cnt, valtbl)
        } else {
            if ((cnt >= 2) && ((hi - lo) <= 4096)) {
                cons(lo, (hi - lo))
            } else {
                None
            }
        }
    }
}

/// Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`).
// local
fn xa_be_wasm_mchk_insts(insts: Val, ii: Val, n: Val, bi: Val, cur: Val, skip: Val, spans: Val, ng: Val, valtbl: Val) -> Val {
    if (ii >= n) {
        vec![cur, skip, spans]
    } else {
        let ins = xa_air_v_inst_at(insts, ii);
        if al_truthy(&(xa_be_wasm_safepoint_p(ins, ng))) {
            xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, HashMap::new(), skip, spans, ng, valtbl)
        } else {
            let acc = xa_be_wasm_mchk_access(ins, valtbl);
            if acc.is_none() {
                xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, cur, skip, spans, ng, valtbl)
            } else {
                let bnm = nth(0, acc);
                let k = nth(1, acc);
                let w = nth(2, acc);
                let is_ld = nth(3, acc);
                let om = cur.get(bnm);
                let key = al_wrap((al_wrap((bi * 4294967296)) + ii));
                if ((!om.is_none()) && al_truthy(&(xa_be_wasm_mchk_covered_p(map_keys(om), om, k, w)))) {
                    xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, cur, map_put(skip, key, true), spans, ng, valtbl)
                } else {
                    let sp = if al_truthy(&(is_ld)) {
                        xa_be_wasm_mchk_span_ahead(insts, al_wrap((ii + 1)), n, bnm, k, (k + w), 1, valtbl)
                    } else {
                        None
                    };
                    if ((!sp.is_none()) && (tail(sp) > w)) {
                        xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, xa_be_wasm_mchk_add(cur, bnm, head(sp), tail(sp)), skip, map_put(spans, key, sp), ng, valtbl)
                    } else {
                        xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, xa_be_wasm_mchk_add(cur, bnm, k, w), skip, spans, ng, valtbl)
                    }
                }
            }
        }
    }
}

/// Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`.
// local
fn xa_be_wasm_mchk_blks(blks: Val, bi: Val, nb: Val, preds: Val, lend: Val, outs: Val, skip: Val, spans: Val, ng: Val, valtbl: Val) -> Val {
    if (bi >= nb) {
        cons(skip, spans)
    } else {
        let in_m = if ((bi == 0) || (!lend.get(bi).is_none())) {
            HashMap::new()
        } else {
            xa_be_wasm_mchk_meet(preds.get(bi), bi, outs, None, HashMap::new())
        };
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let r = xa_be_wasm_mchk_insts(insts, 0, xa_air_v_ninsts(insts), bi, in_m, skip, spans, ng, valtbl);
        xa_be_wasm_mchk_blks(blks, al_wrap((bi + 1)), nb, preds, lend, map_put(outs, bi, nth(0, r)), nth(1, r), nth(2, r), ng, valtbl)
    }
}

/// Build `(cons skip-chk span-chk)` bounds-check plan for a function.
pub fn xa_be_wasm_mchk_plan(blks: Val, infos: Val, nb: Val, scfg: Val, ng: Val, valtbl: Val) -> Val {
    let preds = xa_be_wasm_ssync_preds(infos, 0, nb, HashMap::new());
    let lend = (if scfg.is_none() { HashMap::new() } else { nth(1, scfg) });
    xa_be_wasm_mchk_blks(blks, 0, nb, preds, lend, HashMap::new(), HashMap::new(), HashMap::new(), ng, valtbl)
}

/// True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls.
pub fn xa_be_wasm_inline_mem_p(bi: Val, fx: Val, mc: Val) -> Val {
    if (!(al_truthy(&(xa_be_wasm_o(mc, "compact"))))) {
        if (!al_truthy(&(fx.get("rt-p")))) {
            {
                let ilb = fx.get("in-loop-blks");
                ((!ilb.is_none()) && (!ilb.get(bi).is_none()))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active.
pub fn xa_be_wasm_chk_limit_fx(nb: Val, fx: Val, acc: Val) -> Val {
    if ((nb == 8) && al_truthy(&(fx.get("use-tlim8")))) {
        xa_obj_wasm_op(86, xa_obj_wasm_local_get(fx.get("tlim8"), acc))
    } else {
        xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), acc)
    }
}

/// Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`).
pub fn xa_be_wasm_addr_inline(base: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    if al_truthy(&(xa_be_wasm_bias_p(off))) {
        let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        cons(
            {
                let __th_1 = head(r0);
                let __th_2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), __th_1);
                let __th_3 = xa_obj_wasm_op(124, __th_2);
                let __th_4 = xa_obj_wasm_local_tee(ta, __th_3);
                let __th_5 = xa_be_wasm_chk_limit_fx(nb, fx, __th_4);
                let __th_6 = xa_be_wasm_oob_br(__th_5);
                let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
                xa_obj_wasm_op(167, __th_7)
            },
            tail(r0)
        )
    } else {
        let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        let r1 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            r0
        } else {
            {
                let ro = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
                cons(cons(124, head(ro)), tail(ro))
            }
        };
        cons(
            {
                let __th_1 = head(r1);
                let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(4096, __th_2);
                let __th_4 = xa_obj_wasm_op(125, __th_3);
                let __th_5 = xa_be_wasm_chk_limit_fx(nb, fx, __th_4);
                let __th_6 = xa_be_wasm_oob_br(__th_5);
                let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
                xa_obj_wasm_op(167, __th_7)
            },
            tail(r1)
        )
    }
}

/// Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset.
pub fn xa_be_wasm_addrx_inline(base: Val, idx: Val, scale: Val, off: Val, nb: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0));
    let sk = (if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) { xa_air_v_op_arg1(scale) } else { 0 });
    let r2 = (if (sk == 1) { r1 } else { (if (sk == 2) { cons(cons(134, xa_obj_wasm_i64_const(1, head(r1))), tail(r1)) } else { (if (sk == 4) { cons(cons(134, xa_obj_wasm_i64_const(2, head(r1))), tail(r1)) } else { (if (sk == 8) { cons(cons(134, xa_obj_wasm_i64_const(3, head(r1))), tail(r1)) } else { {
        let rs = xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1));
        cons(cons(126, head(rs)), tail(rs))
    } }) }) }) });
    let a2 = cons(124, head(r2));
    if al_truthy(&(xa_be_wasm_bias_p(off))) {
        cons(
            {
                let __th_1 = a2;
                let __th_2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), __th_1);
                let __th_3 = xa_obj_wasm_op(124, __th_2);
                let __th_4 = xa_obj_wasm_local_tee(ta, __th_3);
                let __th_5 = xa_be_wasm_chk_limit_fx(nb, fx, __th_4);
                let __th_6 = xa_be_wasm_oob_br(__th_5);
                let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
                xa_obj_wasm_op(167, __th_7)
            },
            tail(r2)
        )
    } else {
        let r3 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            cons(a2, tail(r2))
        } else {
            {
                let ro = xa_be_wasm_op(off, 126, None, fx, tail(r2), a2);
                cons(cons(124, head(ro)), tail(ro))
            }
        };
        cons(
            {
                let __th_1 = head(r3);
                let __th_2 = xa_obj_wasm_local_tee(ta, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(4096, __th_2);
                let __th_4 = xa_obj_wasm_op(125, __th_3);
                let __th_5 = xa_be_wasm_chk_limit_fx(nb, fx, __th_4);
                let __th_6 = xa_be_wasm_oob_br(__th_5);
                let __th_7 = xa_obj_wasm_local_get(ta, __th_6);
                xa_obj_wasm_op(167, __th_7)
            },
            tail(r3)
        )
    }
}

/// Push an already-proven-safe i32 address `(wrap(base) + k) mod 2^32` (zero bounds check, exact for all 64-bit bases).
// local
fn xa_be_wasm_unchecked_addr(base: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let a1 = xa_obj_wasm_op(167, head(r0));
    cons((if (k == 0) { a1 } else { xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a1)) }), tail(r0))
}

/// Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`.
// local
fn xa_be_wasm_span_addr(base: Val, k_min: Val, span: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ta = fx.get("ta");
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let a1 = {
        let __th_1 = head(r0);
        let __th_2 = xa_obj_wasm_i64_const((k_min - 4096), __th_1);
        let __th_3 = xa_obj_wasm_op(124, __th_2);
        let __th_4 = xa_obj_wasm_local_tee(ta, __th_3);
        let __th_5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_4);
        let __th_6 = xa_be_wasm_chk_span(span, __th_5);
        let __th_7 = xa_be_wasm_oob_br(__th_6);
        let __th_8 = xa_obj_wasm_local_get(ta, __th_7);
        xa_obj_wasm_op(167, __th_8)
    };
    cons(a1, tail(r0))
}

/// Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops.
pub fn xa_be_wasm_emit_load_opt(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let off = (if pairp(tail(rest)) { nth(1, rest) } else { vec![sym("imm-i"), 0] });
    let key = al_wrap((al_wrap((bi * 4294967296)) + ii));
    let skip = fx.get("mchk-skip");
    let spans = fx.get("mchk-span");
    if ((!skip.is_none()) && (!skip.get(key).is_none())) {
        let r = xa_be_wasm_unchecked_addr(nth(0, rest), xa_air_v_op_arg1(off), fx, mc, acc);
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )
    } else if ((!spans.is_none()) && (!spans.get(key).is_none())) {
        let sp = spans.get(key);
        let r = xa_be_wasm_span_addr(nth(0, rest), head(sp), tail(sp), fx, mc, acc);
        let mo = (4096 + (xa_air_v_op_arg1(off) - head(sp)));
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, mo, head(r))
            ),
            tail(r)
        )
    } else if al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
        let r = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
            ),
            tail(r)
        )
    } else {
        xa_be_wasm_emit_load(ins, fx, mc, acc)
    }
}

/// Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops.
pub fn xa_be_wasm_emit_store_opt(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let off = nth(1, rest);
    let vop = nth(2, rest);
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let key = al_wrap((al_wrap((bi * 4294967296)) + ii));
    let skip = fx.get("mchk-skip");
    if ((!skip.is_none()) && (!skip.get(key).is_none())) {
        let r0 = xa_be_wasm_unchecked_addr(nth(0, rest), xa_air_v_op_arg1(off), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
    } else if al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
        let r0 = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    } else {
        xa_be_wasm_emit_store(ins, fx, mc, acc)
    }
}

/// Optimized `l.loadx` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
pub fn xa_be_wasm_emit_loadx_opt(ins: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (!(al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))))) {
        xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)
    } else {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let d = head(xa_air_inst_dsts(ins));
        let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
        let off = (if (xa_list_len(rest) >= 4) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
        let r = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
            ),
            tail(r)
        )
    }
}

/// Optimized `l.storex` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
pub fn xa_be_wasm_emit_storex_opt(ins: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (!(al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))))) {
        xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)
    } else {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let n = xa_list_len(rest);
        let vop = nth(al_wrap((n - 1)), rest);
        let off = (if (n >= 5) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
        let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
        let r0 = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    }
}

/// Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
/// Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
pub fn xa_be_wasm_emit_call_inline(ins: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let nm = xa_air_v_callee_name(args);
    let ds = xa_air_inst_dsts(ins);
    let vw_p = (nm == "rt_w1d_vec_writable");
    let in_p = (nm == "rt_w1d_in_nursery");
    if ((op == "call.rt") &&
        (al_truthy(&(vw_p)) || al_truthy(&(in_p))) &&
        (xa_list_len(args) == 2) &&
        pairp(ds) &&
        tail(ds).is_none() &&
        (!(al_truthy(&(xa_be_wasm_o(mc, "compact"))))) &&
        (!al_truthy(&(fx.get("rt-p"))))) {
        let ta = fx.get("ta");
        let tb = fx.get("tb");
        let b0 = xa_be_wasm_tc_base();
        let ns = (b0 + nth(0, xa_air_tc_slot_info("nursery-start")));
        let ab = (b0 + nth(0, xa_air_tc_slot_info("arena-base")));
        let ne = (b0 + nth(0, xa_air_tc_slot_info("nursery-end")));
        let ad = (b0 + nth(0, xa_air_tc_slot_info("arena-depth")));
        let os = (b0 + nth(0, xa_air_tc_slot_info("old-start")));
        let ob = (b0 + nth(0, xa_air_tc_slot_info("old-bump")));
        let r0 = xa_be_wasm_op(nth(1, args), 126, None, fx, mc, acc);
        let a_nur = xa_be_wasm_asm(
            head(r0),
            ltee(ta),
            i32(ns),
            mem(41, 3, 0),
            op(90),
            lget(ta),
            i32(ab),
            mem(41, 3, 0),
            ltee(tb),
            op(90),
            op(113),
            lget(ta),
            i32(ne),
            mem(41, 3, 0),
            op(84),
            op(113)
        );
        let a_res = if al_truthy(&(in_p)) {
            xa_obj_wasm_op(173, a_nur)
        } else {
            xa_be_wasm_asm(
                a_nur,
                if_(126),
                i64(1),
                else_(),
                lget(tb),
                i32(ad),
                mem(41, 3, 0),
                op(132),
                op(80),
                lget(ta),
                i32(os),
                mem(41, 3, 0),
                op(90),
                op(113),
                lget(ta),
                i32(ob),
                mem(41, 3, 0),
                op(84),
                op(113),
                op(173),
                end()
            )
        };
        cons(xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, a_res), tail(r0))
    } else {
        None
    }
}

