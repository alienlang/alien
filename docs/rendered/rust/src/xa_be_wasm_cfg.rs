// [Alien pure view (rust) | 155 fns, 0 structs | 4 effectful]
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
        (op == "l.store.wb") ||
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

/// Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated).
// local
fn xa_be_wasm_mchk_xkey(bnm: Val, inm: Val, sc: Val) -> Val {
    concat(bnm.to_string(), concat(bytes_byte(0), concat(inm.to_string(), concat(bytes_byte(0), sc.to_string()))))
}

/// Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`.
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
            vec![xa_air_v_op_arg1(bop).to_string(), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), true]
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
            vec![xa_air_v_op_arg1(bop).to_string(), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), None]
        } else {
            None
        }
    } else if (op == "l.loadx") {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let bop = nth(0, rest);
        let iop = nth(1, rest);
        let sop = nth(2, rest);
        let off = (if (xa_list_len(rest) >= 4) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
        let d = head(xa_air_inst_dsts(ins));
        let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) &&
            al_eq(xa_air_v_op_tag(iop), sym("var")) &&
            al_eq(xa_air_v_op_tag(sop), sym("imm-i")) &&
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) &&
            (xa_air_v_op_arg1(off) >= -2147483648) &&
            (xa_air_v_op_arg1(off) <= 2147483647)) {
            vec![
                xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(bop), xa_air_v_op_arg1(iop), xa_air_v_op_arg1(sop)),
                xa_air_v_op_arg1(off),
                xa_be_wasm_mem_width(mty),
                None
            ]
        } else {
            None
        }
    } else if (op == "l.storex") {
        let args = xa_air_inst_args(ins);
        let ty = xa_be_wasm_imm_type(args);
        let rest = (if ty.is_none() { args } else { tail(args) });
        let n = xa_list_len(rest);
        let bop = nth(0, rest);
        let iop = nth(1, rest);
        let sop = nth(2, rest);
        let off = (if (n >= 5) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
        let vop = nth(al_wrap((n - 1)), rest);
        let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)) } else { ty });
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) &&
            al_eq(xa_air_v_op_tag(iop), sym("var")) &&
            al_eq(xa_air_v_op_tag(sop), sym("imm-i")) &&
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) &&
            (xa_air_v_op_arg1(off) >= -2147483648) &&
            (xa_air_v_op_arg1(off) <= 2147483647)) {
            vec![
                xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(bop), xa_air_v_op_arg1(iop), xa_air_v_op_arg1(sop)),
                xa_air_v_op_arg1(off),
                xa_be_wasm_mem_width(mty),
                None
            ]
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

/// Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops).
// local
fn xa_be_wasm_unchecked_addr(base: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let a1 = xa_obj_wasm_op(167, head(r0));
    cons(
        (if ((k >= 0) && (k <= 4096)) { a1 } else { xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a1)) }),
        tail(r0)
    )
}

/// Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`.
// local
fn xa_be_wasm_unchecked_moff(k: Val) -> Val {
    if ((k >= 0) && (k <= 4096)) {
        k
    } else {
        0
    }
}

/// Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096).
// local
fn xa_be_wasm_unchecked_addrx(base: Val, idx: Val, scale: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
    let a0 = xa_obj_wasm_op(167, head(r0));
    let r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), a0);
    let a1 = xa_obj_wasm_op(167, head(r1));
    let sk = (if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) { xa_air_v_op_arg1(scale) } else { 0 });
    let a2 = (if (sk == 1) { a1 } else { (if (sk == 2) { xa_obj_wasm_op(116, xa_obj_wasm_i32_const(1, a1)) } else { (if (sk == 4) { xa_obj_wasm_op(116, xa_obj_wasm_i32_const(2, a1)) } else { (if (sk == 8) { xa_obj_wasm_op(116, xa_obj_wasm_i32_const(3, a1)) } else { xa_obj_wasm_op(108, xa_obj_wasm_i32_const(sk, a1)) }) }) }) });
    let a3 = xa_obj_wasm_op(106, a2);
    cons(
        (if ((k >= 0) && (k <= 4096)) { a3 } else { xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a3)) }),
        tail(r1)
    )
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
        let k = xa_air_v_op_arg1(off);
        let r = xa_be_wasm_unchecked_addr(nth(0, rest), k, fx, mc, acc);
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r))
            ),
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
        let k = xa_air_v_op_arg1(off);
        let r0 = xa_be_wasm_unchecked_addr(nth(0, rest), k, fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r1)), tail(r1))
    } else if al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
        let r0 = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    } else {
        xa_be_wasm_emit_store(ins, fx, mc, acc)
    }
}

/// Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
pub fn xa_be_wasm_emit_loadx_opt(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let off = (if (xa_list_len(rest) >= 4) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let key = al_wrap((al_wrap((bi * 4294967296)) + ii));
    let skip = fx.get("mchk-skip");
    if ((!skip.is_none()) && (!skip.get(key).is_none())) {
        let k = xa_air_v_op_arg1(off);
        let r = xa_be_wasm_unchecked_addrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx, mc, acc);
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r))
            ),
            tail(r)
        )
    } else if al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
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
    } else {
        xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)
    }
}

/// Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
pub fn xa_be_wasm_emit_storex_opt(ins: Val, bi: Val, ii: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let n = xa_list_len(rest);
    let vop = nth(al_wrap((n - 1)), rest);
    let off = (if (n >= 5) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let key = al_wrap((al_wrap((bi * 4294967296)) + ii));
    let skip = fx.get("mchk-skip");
    if ((!skip.is_none()) && (!skip.get(key).is_none())) {
        let k = xa_air_v_op_arg1(off);
        let r0 = xa_be_wasm_unchecked_addrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r1)), tail(r1))
    } else if al_truthy(&(xa_be_wasm_inline_mem_p(bi, fx, mc))) {
        let r0 = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc);
        let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
        cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    } else {
        xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)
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

/// Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`.
// local
fn xa_be_wasm_q_need_list(xs: Val, d: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_be_wasm_q_need_list(tail(xs), d, cons(cons(al_wrap((d + 1)), head(xs)), stk))
    }
}

/// Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward.
// local
fn xa_be_wasm_q_need_vec(xs: Val, k: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_be_wasm_q_need_vec(tail(xs), al_wrap((k + 1)), cons(cons(k, head(xs)), stk))
    }
}

/// Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed).
pub fn xa_be_wasm_q_vec_fill(rev_elems: Val, d: Val, i: Val, rest: Val) -> Val {
    if rev_elems.is_none() {
        rest
    } else {
        xa_be_wasm_q_vec_fill(tail(rev_elems), d, al_wrap((i - 1)), cons(vec![sym("visit"), al_wrap((d + 1)), head(rev_elems)], cons(vec![sym("vset"), d, i], rest)))
    }
}

/// Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity.
pub fn xa_be_wasm_q_check_cap(nslots: Val, mc: Val) -> Val {
    let need = al_wrap((8 * al_wrap((nslots + 2))));
    let avail = al_wrap((al_wrap((xa_be_wasm_shadow_hi(mc) - xa_be_wasm_shadow_soft())) - 16384));
    if (need > avail) {
        panic!("{}", concat("unsupported on wasm32: quoted literal requires ", nslots.to_string(), " startup shadow slots (exceeds shadow stack capacity)"));
    } else {
        true
    }
}

/// Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`.
// local
fn xa_be_wasm_q_need_loop(stk: Val, mx: Val) -> Val {
    if stk.is_none() {
        mx
    } else {
        let top = head(stk);
        let d = head(top);
        let qv = tail(top);
        let rem = tail(stk);
        let mx1 = (if (al_wrap((d + 1)) > mx) { al_wrap((d + 1)) } else { mx });
        if (pairp(qv) && al_eq(head(qv), sym("__xa_vec_lit"))) {
            let n = xa_list_len(tail(qv));
            if (n >= 32) {
                let mx2 = (if (al_wrap((d + 2)) > mx1) { al_wrap((d + 2)) } else { mx1 });
                xa_be_wasm_q_need_loop(xa_be_wasm_q_need_list(tail(qv), d, rem), mx2)
            } else {
                let need = al_wrap((al_wrap((d + n)) + 1));
                let mx2 = (if (need > mx1) { need } else { mx1 });
                xa_be_wasm_q_need_loop(xa_be_wasm_q_need_vec(tail(qv), al_wrap((d + 1)), rem), mx2)
            }
        } else if (pairp(qv) && al_eq(head(qv), sym("__xa_map_lit"))) {
            xa_be_wasm_q_need_loop(cons(cons(al_wrap((d + 1)), tail(qv)), rem), mx1)
        } else if pairp(qv) {
            let sp = xa_qpair_split(qv, None);
            xa_be_wasm_q_need_loop(cons(cons(d, tail(sp)), xa_be_wasm_q_need_list(head(sp), d, rem)), mx1)
        } else {
            xa_be_wasm_q_need_loop(rem, mx1)
        }
    }
}

/// Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`.
pub fn xa_be_wasm_q_need_slots(quos: Val) -> Val {
    xa_be_wasm_q_need_all(quos, 16)
}

/// Accumulate peak shadow-slot count across quote entries `quos` into `mx`.
// local
fn xa_be_wasm_q_need_all(quos: Val, mx: Val) -> Val {
    if quos.is_none() {
        mx
    } else {
        xa_be_wasm_q_need_all(tail(quos), xa_be_wasm_q_need_loop(vec![cons(0, tail(head(quos)))], mx))
    }
}

/// Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
/// `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
// local
fn xa_be_wasm_qs_src_word(lbl: Val, tag: Val, st: Val) -> Val {
    let hit = (al_at(st, 1)).get(lbl);
    if hit.is_none() {
        let idx = al_at(st, 3);
        if (idx >= 536870912) {
            panic!("{}", "xa-be-wasm-qs: source table exceeds 29-bit index limit");
        } else {
            let st1 = map_put(map_put(map_put(st, 1, map_put(al_at(st, 1), lbl, idx)), 2, cons(lbl, al_at(st, 2))), 3, al_wrap((idx + 1)));
            cons((al_wrap((idx << 3)) | tag), st1)
        }
    } else {
        cons((al_wrap((hit << 3)) | tag), st)
    }
}

/// Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes.
// local
fn xa_be_wasm_qs_wide_word(x: Val, st: Val) -> Val {
    let hit = (al_at(st, 4)).get(x);
    if (!hit.is_none()) {
        xa_be_wasm_qs_src_word(hit, 2, st)
    } else {
        let wi = al_at(st, 6);
        let lbl = xa_obj_sym("xqw_", wi, al_at(st, 0));
        let st1 = map_put(map_put(map_put(st, 4, map_put(al_at(st, 4), x, lbl)), 5, cons(cons(lbl, (x * 8)), al_at(st, 5))), 6, al_wrap((wi + 1)));
        xa_be_wasm_qs_src_word(lbl, 2, st1)
    }
}

/// Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`.
// local
fn xa_be_wasm_qs_f64_word(x: Val, st: Val) -> Val {
    let bits = xa_be_a64_f64_to_bits(x);
    let hit = (al_at(st, 7)).get(bits);
    if (!hit.is_none()) {
        xa_be_wasm_qs_src_word(hit, 5, st)
    } else {
        let fi = al_at(st, 9);
        let lbl = xa_obj_sym("xbw_qsf64_", fi, al_at(st, 0));
        let st1 = map_put(map_put(map_put(st, 7, map_put(al_at(st, 7), bits, lbl)), 8, cons(cons(lbl, bits), al_at(st, 8))), 9, al_wrap((fi + 1)));
        xa_be_wasm_qs_src_word(lbl, 5, st1)
    }
}

/// Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`.
// local
fn xa_be_wasm_qs_enc_atom(x: Val, st: Val) -> Val {
    if x.is_none() {
        cons(7, st)
    } else if f64p(x) {
        xa_be_wasm_qs_f64_word(x, st)
    } else if numberp(x) {
        if ((x >= -268435456) && (x <= 268435455)) {
            let w0 = al_wrap((x * 8));
            cons((if (w0 < 0) { (w0 + 4294967296) } else { w0 }), st)
        } else if al_truthy(&(xa_be_a64_fixnum_fits(x))) {
            xa_be_wasm_qs_wide_word(x, st)
        } else {
            let pr = xa_cmod_intern_big(number_to_string(x), al_at(st, 0));
            xa_be_wasm_qs_src_word(xa_obj_sym("xbig_", head(pr), tail(pr)), 2, map_put(st, 0, tail(pr)))
        }
    } else if stringp(x) {
        if (x.len() == 0) {
            xa_be_wasm_qs_src_word("rt_val_empty_str", 2, st)
        } else {
            let pr = xa_cmod_intern_str(x, al_at(st, 0));
            xa_be_wasm_qs_src_word(xa_obj_sym("xstr_", head(pr), tail(pr)), 4, map_put(st, 0, tail(pr)))
        }
    } else {
        let low = string_downcase(x.to_string());
        if (low == "t") {
            xa_be_wasm_qs_src_word("rt_val_t", 2, st)
        } else {
            let pr = xa_cmod_intern_sym(low, al_at(st, 0));
            xa_be_wasm_qs_src_word(xa_obj_sym("xsym_", head(pr), tail(pr)), 2, map_put(st, 0, tail(pr)))
        }
    }
}

/// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
fn xa_be_wasm_qs_push_cell(car_w: Val, cdr_w: Val, acc: Val) -> Val {
    if (cdr_w < 268435456) {
        cons(bytes_u64((car_w | al_wrap((cdr_w << 32)))), acc)
    } else {
        cons(bytes_u32(cdr_w), cons(bytes_u32(car_w), acc))
    }
}

/// Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`.
// local
fn xa_be_wasm_qs_intern_pair(car_w: Val, cdr_w: Val, st: Val) -> Val {
    let fast_p = ((car_w < 1073741824) && (cdr_w < 1073741824));
    let k = if al_truthy(&(fast_p)) {
        (al_wrap((car_w << 30)) | cdr_w)
    } else {
        ((car_w * 4294967296) + cdr_w)
    };
    let slot = (if al_truthy(&(fast_p)) { 10 } else { 11 });
    let tbl = al_at(st, slot);
    let hit = tbl.get(k);
    if (!hit.is_none()) {
        cons((al_wrap((hit << 3)) | 1), st)
    } else {
        let idx = al_at(st, 13);
        if (idx >= 536870912) {
            panic!("{}", "xa-be-wasm-qs: static DAG exceeds 29-bit cell limit");
        } else {
            let b1 = xa_be_wasm_qs_push_cell(car_w, cdr_w, al_at(st, 12));
            let st1 = map_put(map_put(map_put(st, slot, map_put(tbl, k, idx)), 12, b1), 13, al_wrap((idx + 1)));
            cons((al_wrap((idx << 3)) | 1), st1)
        }
    }
}

/// Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`.
// local
fn xa_be_wasm_qs_hc_loop(stk: Val, w_stk: Val, st: Val) -> Val {
    if stk.is_none() {
        cons((head(w_stk) >> 3), st)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        if (head(top) == 0) {
            let x = tail(top);
            if pairp(x) {
                xa_be_wasm_qs_hc_loop(cons(cons(0, head(x)), cons(cons(0, tail(x)), cons(cons(1, None), rem))), w_stk, st)
            } else {
                let r = xa_be_wasm_qs_enc_atom(x, st);
                xa_be_wasm_qs_hc_loop(rem, cons(head(r), w_stk), tail(r))
            }
        } else {
            let cdr_w = head(w_stk);
            let car_w = head(tail(w_stk));
            let r = xa_be_wasm_qs_intern_pair(car_w, cdr_w, st);
            xa_be_wasm_qs_hc_loop(rem, cons(head(r), tail(tail(w_stk))), tail(r))
        }
    }
}

/// Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`.
// local
fn xa_be_wasm_qs_images_loop(sq: Val, roots_rev: Val, st: Val) -> Val {
    if sq.is_none() {
        cons(reverse(roots_rev), st)
    } else {
        let ent = head(sq);
        let r = xa_be_wasm_qs_hc_loop(vec![cons(0, tail(ent))], None, st);
        xa_be_wasm_qs_images_loop(tail(sq), cons(cons(head(ent), head(r)), roots_rev), tail(r))
    }
}

/// Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`.
// local
fn xa_be_wasm_qs_wide_items(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        let w = head(ws);
        xa_be_wasm_qs_wide_items(tail(ws), cons(vec![48, xa_qs_word_bytes(tail(w))], cons(vec![0, head(w)], acc)))
    }
}

/// Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`.
// local
fn xa_be_wasm_qs_f64_items(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let f = head(fs);
        xa_be_wasm_qs_f64_items(tail(fs), cons(vec![46, tail(f)], cons(vec![46, 4312], cons(vec![0, head(f)], cons(vec![50], acc)))))
    }
}

/// Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`.
// local
fn xa_be_wasm_qs_root_items(roots: Val, mod_: Val, acc: Val) -> Val {
    if roots.is_none() {
        acc
    } else {
        let r = head(roots);
        xa_be_wasm_qs_root_items(tail(roots), mod_, cons(
            vec![47, xa_obj_sym("xq_", head(r), mod_)],
            cons(vec![46, al_wrap((al_wrap((tail(r) * 24)) + 1))], acc)
        ))
    }
}

/// Build Wasm32 static-quote DAG plan for live quotes `lquos`.
/// Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
pub fn xa_be_wasm_qs_build(lquos: Val, mc: Val) -> Val {
    let sq = xa_qs_static_quos(lquos, None);
    if sq.is_none() {
        vec![lquos, None, None, 0, 0, mc]
    } else {
        let sqm = xa_be_wasm_qs_qid_map(sq, HashMap::new());
        let equos = xa_qs_eager_quos(lquos, sqm, None);
        let st0 = vec![
            mc.get("cmod"),
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            HashMap::new(),
            None,
            0
        ];
        let res = xa_be_wasm_qs_images_loop(sq, None, st0);
        let roots = head(res);
        let st = tail(res);
        let mod_ = al_at(st, 0);
        let ncells = al_at(st, 13);
        let nroots = xa_list_len(roots);
        let bss_bytes = (al_wrap((al_wrap((ncells * 24)) + 15)) & -16);
        let packed = bytes_concat(reverse(al_at(st, 12)));
        let qbss = vec![vec![49, bss_bytes], vec![0, "xa_qs_cells"], vec![51]];
        let qdata = {
            let __th_1 = vec![vec![50]];
            let __th_2 = xa_be_wasm_qs_wide_items(reverse(al_at(st, 5)), __th_1);
            let __th_3 = xa_be_wasm_qs_f64_items(reverse(al_at(st, 8)), __th_2);
            let __th_4 = cons(vec![50], __th_3);
            let __th_5 = cons(vec![0, "xa_qs_src"], __th_4);
            let __th_6 = xa_qs_src_items(reverse(al_at(st, 2)), __th_5);
            let __th_7 = cons(vec![0, "xa_qs_roots"], __th_6);
            let __th_8 = xa_be_wasm_qs_root_items(roots, mod_, __th_7);
            let __th_9 = cons(vec![0, "xqp_all"], __th_8);
            cons(vec![48, packed], __th_9)
        };
        vec![equos, qbss, qdata, ncells, nroots, map_put(mc, "cmod", mod_)]
    }
}

/// Build QID lookup map for static quote entries `sq`.
// local
fn xa_be_wasm_qs_qid_map(sq: Val, m: Val) -> Val {
    if sq.is_none() {
        m
    } else {
        xa_be_wasm_qs_qid_map(tail(sq), map_put(m, head(head(sq)), true))
    }
}

/// Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
/// Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
// local
fn xa_be_wasm_qs_unpack_field(src_off: Val, dst_off: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(6, __th_1);
    let __th_3 = xa_obj_wasm_local_get(1, __th_2);
    let __th_4 = xa_obj_wasm_mem(40, 2, src_off, __th_3);
    let __th_5 = xa_obj_wasm_local_tee(7, __th_4);
    let __th_6 = xa_obj_wasm_i32_const(7, __th_5);
    let __th_7 = xa_obj_wasm_op(113, __th_6);
    let __th_8 = xa_obj_wasm_local_tee(8, __th_7);
    let __th_9 = xa_obj_wasm_i32_const(1, __th_8);
    let __th_10 = xa_obj_wasm_op(70, __th_9);
    let __th_11 = xa_obj_wasm_if(126, __th_10);
    let __th_12 = xa_obj_wasm_local_get(0, __th_11);
    let __th_13 = xa_obj_wasm_local_get(7, __th_12);
    let __th_14 = xa_obj_wasm_i32_const(3, __th_13);
    let __th_15 = xa_obj_wasm_op(118, __th_14);
    let __th_16 = xa_obj_wasm_i32_const(24, __th_15);
    let __th_17 = xa_obj_wasm_op(108, __th_16);
    let __th_18 = xa_obj_wasm_op(106, __th_17);
    let __th_19 = xa_obj_wasm_op(173, __th_18);
    let __th_20 = xa_obj_wasm_i64_const(1, __th_19);
    let __th_21 = xa_obj_wasm_op(132, __th_20);
    let __th_22 = xa_obj_wasm_else(__th_21);
    let __th_23 = xa_obj_wasm_local_get(8, __th_22);
    let __th_24 = xa_obj_wasm_i32_const(2, __th_23);
    let __th_25 = xa_obj_wasm_op(70, __th_24);
    let __th_26 = xa_obj_wasm_if(126, __th_25);
    let __th_27 = xa_obj_wasm_local_get(3, __th_26);
    let __th_28 = xa_obj_wasm_local_get(7, __th_27);
    let __th_29 = xa_obj_wasm_i32_const(-8, __th_28);
    let __th_30 = xa_obj_wasm_op(113, __th_29);
    let __th_31 = xa_obj_wasm_op(106, __th_30);
    let __th_32 = xa_obj_wasm_mem(40, 2, 0, __th_31);
    let __th_33 = xa_obj_wasm_mem(41, 3, 0, __th_32);
    let __th_34 = xa_obj_wasm_else(__th_33);
    let __th_35 = xa_obj_wasm_local_get(8, __th_34);
    let __th_36 = xa_obj_wasm_i32_const(4, __th_35);
    let __th_37 = xa_obj_wasm_op(70, __th_36);
    let __th_38 = xa_obj_wasm_if(126, __th_37);
    let __th_39 = xa_obj_wasm_local_get(3, __th_38);
    let __th_40 = xa_obj_wasm_local_get(7, __th_39);
    let __th_41 = xa_obj_wasm_i32_const(-8, __th_40);
    let __th_42 = xa_obj_wasm_op(113, __th_41);
    let __th_43 = xa_obj_wasm_op(106, __th_42);
    let __th_44 = xa_obj_wasm_mem(40, 2, 0, __th_43);
    let __th_45 = xa_obj_wasm_op(173, __th_44);
    let __th_46 = xa_obj_wasm_i64_const(2, __th_45);
    let __th_47 = xa_obj_wasm_op(132, __th_46);
    let __th_48 = xa_obj_wasm_else(__th_47);
    let __th_49 = xa_obj_wasm_local_get(8, __th_48);
    let __th_50 = xa_obj_wasm_i32_const(5, __th_49);
    let __th_51 = xa_obj_wasm_op(70, __th_50);
    let __th_52 = xa_obj_wasm_if(126, __th_51);
    let __th_53 = xa_obj_wasm_local_get(3, __th_52);
    let __th_54 = xa_obj_wasm_local_get(7, __th_53);
    let __th_55 = xa_obj_wasm_i32_const(-8, __th_54);
    let __th_56 = xa_obj_wasm_op(113, __th_55);
    let __th_57 = xa_obj_wasm_op(106, __th_56);
    let __th_58 = xa_obj_wasm_mem(40, 2, 0, __th_57);
    let __th_59 = xa_obj_wasm_op(173, __th_58);
    let __th_60 = xa_obj_wasm_i64_const(5, __th_59);
    let __th_61 = xa_obj_wasm_op(132, __th_60);
    let __th_62 = xa_obj_wasm_else(__th_61);
    let __th_63 = xa_obj_wasm_local_get(7, __th_62);
    let __th_64 = xa_obj_wasm_op(172, __th_63);
    let __th_65 = xa_obj_wasm_end(__th_64);
    let __th_66 = xa_obj_wasm_end(__th_65);
    let __th_67 = xa_obj_wasm_end(__th_66);
    let __th_68 = xa_obj_wasm_end(__th_67);
    xa_obj_wasm_mem(55, 3, dst_off, __th_68)
}

/// Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs).
pub fn xa_be_wasm_qs_unpack_body() -> Val {
    let a0 = {
        let __th_1 = None;
        let __th_2 = xa_obj_wasm_local_get(0, __th_1);
        let __th_3 = xa_obj_wasm_local_set(6, __th_2);
        let __th_4 = xa_obj_wasm_local_get(2, __th_3);
        let __th_5 = xa_obj_wasm_local_set(9, __th_4);
        let __th_6 = xa_obj_wasm_block(64, __th_5);
        let __th_7 = xa_obj_wasm_loop(64, __th_6);
        let __th_8 = xa_obj_wasm_local_get(9, __th_7);
        let __th_9 = xa_obj_wasm_op(69, __th_8);
        let __th_10 = xa_obj_wasm_br_if(1, __th_9);
        let __th_11 = xa_obj_wasm_local_get(6, __th_10);
        let __th_12 = xa_obj_wasm_i64_const(6152, __th_11);
        xa_obj_wasm_mem(55, 3, 0, __th_12)
    };
    let a1 = xa_be_wasm_qs_unpack_field(4, 16, xa_be_wasm_qs_unpack_field(0, 8, a0));
    let a2 = {
        let __th_1 = a1;
        let __th_2 = xa_obj_wasm_local_get(1, __th_1);
        let __th_3 = xa_obj_wasm_i32_const(8, __th_2);
        let __th_4 = xa_obj_wasm_op(106, __th_3);
        let __th_5 = xa_obj_wasm_local_set(1, __th_4);
        let __th_6 = xa_obj_wasm_local_get(6, __th_5);
        let __th_7 = xa_obj_wasm_i32_const(24, __th_6);
        let __th_8 = xa_obj_wasm_op(106, __th_7);
        let __th_9 = xa_obj_wasm_local_set(6, __th_8);
        let __th_10 = xa_obj_wasm_local_get(9, __th_9);
        let __th_11 = xa_obj_wasm_i32_const(1, __th_10);
        let __th_12 = xa_obj_wasm_op(107, __th_11);
        let __th_13 = xa_obj_wasm_local_set(9, __th_12);
        let __th_14 = xa_obj_wasm_br(0, __th_13);
        let __th_15 = xa_obj_wasm_end(__th_14);
        let __th_16 = xa_obj_wasm_end(__th_15);
        let __th_17 = xa_obj_wasm_local_get(5, __th_16);
        let __th_18 = xa_obj_wasm_local_set(9, __th_17);
        let __th_19 = xa_obj_wasm_block(64, __th_18);
        let __th_20 = xa_obj_wasm_loop(64, __th_19);
        let __th_21 = xa_obj_wasm_local_get(9, __th_20);
        let __th_22 = xa_obj_wasm_op(69, __th_21);
        let __th_23 = xa_obj_wasm_br_if(1, __th_22);
        let __th_24 = xa_obj_wasm_local_get(4, __th_23);
        let __th_25 = xa_obj_wasm_mem(40, 2, 8, __th_24);
        let __th_26 = xa_obj_wasm_local_get(0, __th_25);
        let __th_27 = xa_obj_wasm_local_get(4, __th_26);
        let __th_28 = xa_obj_wasm_mem(40, 2, 0, __th_27);
        let __th_29 = xa_obj_wasm_op(106, __th_28);
        let __th_30 = xa_obj_wasm_op(173, __th_29);
        let __th_31 = xa_obj_wasm_mem(55, 3, 0, __th_30);
        let __th_32 = xa_obj_wasm_local_get(4, __th_31);
        let __th_33 = xa_obj_wasm_i32_const(16, __th_32);
        let __th_34 = xa_obj_wasm_op(106, __th_33);
        let __th_35 = xa_obj_wasm_local_set(4, __th_34);
        let __th_36 = xa_obj_wasm_local_get(9, __th_35);
        let __th_37 = xa_obj_wasm_i32_const(1, __th_36);
        let __th_38 = xa_obj_wasm_op(107, __th_37);
        let __th_39 = xa_obj_wasm_local_set(9, __th_38);
        let __th_40 = xa_obj_wasm_br(0, __th_39);
        let __th_41 = xa_obj_wasm_end(__th_40);
        xa_obj_wasm_end(__th_41)
    };
    vec![vec![127, 127, 127, 127], a2]
}

/// Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`.
// local
fn xa_be_wasm_dw_str(s: Val, st: Val) -> Val {
    let hit = (nth(0, st)).get(s);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let pos = nth(2, st);
        let cs = xa_dw_cstr(s);
        let st1 = vec![map_put(nth(0, st), s, pos), cons(cs, nth(1, st)), al_wrap((pos + cs.len()))];
        cons(pos, st1)
    }
}

/// Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set.
// local
fn xa_be_wasm_dw_user_set(i: Val, end: Val, remap: Val, m: Val) -> Val {
    if (i >= end) {
        m
    } else {
        let ni = remap.get(i);
        xa_be_wasm_dw_user_set(al_wrap((i + 1)), end, remap, (if ni.is_none() { m } else { map_put(m, ni, true) }))
    }
}

/// Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved.
// local
fn xa_be_wasm_dw_fl(nm: Val, lmap: Val) -> Val {
    let k = xa_dw_line_key(nm);
    let h = lmap.get(nm);
    if h.is_none() {
        lmap.get(k)
    } else {
        h
    }
}

/// Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions.
// local
fn xa_be_wasm_dw_subs(spans: Val, names: Val, drows: Val, user_set: Val, lmap: Val, idx: Val, acc: Val) -> Val {
    if spans.is_none() {
        reverse(acc)
    } else {
        let sp = head(spans);
        let low = head(sp);
        let sz = tail(sp);
        let nm = (if pairp(names) { head(names) } else { None });
        let stmts = (if pairp(drows) { head(drows) } else { None });
        let fl = if ((!user_set.get(idx).is_none()) && stringp(nm) && (sz > 0)) {
            xa_be_wasm_dw_fl(nm, lmap)
        } else {
            None
        };
        xa_be_wasm_dw_subs(tail(spans), (if pairp(names) { tail(names) } else { None }), (if pairp(drows) { tail(drows) } else { None }), user_set, lmap, al_wrap((idx + 1)), (if fl.is_none() { acc } else { cons(vec![nm, head(fl), tail(fl), low, sz, stmts], acc) }))
    }
}

/// Compute `(cons min-low max-end)` across subprogram records `subs`.
// local
fn xa_be_wasm_dw_bounds(subs: Val, lo: Val, hi: Val) -> Val {
    if subs.is_none() {
        cons(lo, hi)
    } else {
        let s = head(subs);
        let a = nth(3, s);
        let b = al_wrap((a + nth(4, s)));
        xa_be_wasm_dw_bounds(tail(subs), (if (a < lo) { a } else { lo }), (if (b > hi) { b } else { hi }))
    }
}

/// Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs).
// local
fn xa_be_wasm_dw_abbrev() -> Val {
    xa_dw_join(
        vec![
            xa_dw_u8(1),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(37),
            xa_dw_u8(14),
            xa_dw_u8(19),
            xa_dw_u8(5),
            xa_dw_u8(3),
            xa_dw_u8(14),
            xa_dw_u8(27),
            xa_dw_u8(14),
            xa_dw_u8(16),
            xa_dw_u8(23),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(18),
            xa_dw_u8(6),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(2),
            xa_dw_u8(46),
            xa_dw_u8(0),
            xa_dw_u8(3),
            xa_dw_u8(14),
            xa_dw_u8(58),
            xa_dw_u8(6),
            xa_dw_u8(59),
            xa_dw_u8(6),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(18),
            xa_dw_u8(6),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(0)
        ]
    )
}

/// Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`.
// local
fn xa_be_wasm_dw_sub_dies(subs: Val, st: Val, acc: Val) -> Val {
    if subs.is_none() {
        cons(reverse(acc), st)
    } else {
        let s = head(subs);
        let sr = xa_be_wasm_dw_str(nth(0, s), st);
        let die = xa_dw_join(
            vec![
                xa_dw_u8(2),
                xa_dw_u32(head(sr)),
                xa_dw_u32(nth(1, s)),
                xa_dw_u32(nth(2, s)),
                xa_dw_u32(nth(3, s)),
                xa_dw_u32(nth(4, s))
            ]
        );
        xa_be_wasm_dw_sub_dies(tail(subs), tail(sr), cons(die, acc))
    }
}

/// Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list.
// local
fn xa_be_wasm_dw_line_stmts(stmts: Val, sz: Val, cur_rel: Val, cur_file: Val, cur_line: Val, acc: Val) -> Val {
    if stmts.is_none() {
        cons(cur_rel, acc)
    } else {
        let r = head(stmts);
        let ro = head(r);
        let src = tail(r);
        let f = xa_dws_src_file(src);
        let l = xa_dws_src_line(src);
        if ((ro <= cur_rel) || (ro >= sz) || (f <= 0) || (l <= 0) || ((f == cur_file) && (l == cur_line))) {
            xa_be_wasm_dw_line_stmts(tail(stmts), sz, cur_rel, cur_file, cur_line, acc)
        } else {
            let a1 = (if (f == cur_file) { acc } else { cons(xa_dw_uleb(f), cons(xa_dw_u8(4), acc)) });
            let a2 = if (l == cur_line) {
                a1
            } else {
                cons(xa_dw_sleb(al_wrap((l - cur_line))), cons(xa_dw_u8(3), a1))
            };
            let a3 = cons(xa_dw_u8(1), cons(xa_dw_uleb(al_wrap((ro - cur_rel))), cons(xa_dw_u8(2), a2)));
            xa_be_wasm_dw_line_stmts(tail(stmts), sz, ro, f, l, a3)
        }
    }
}

/// Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs).
// local
fn xa_be_wasm_dw_line_seqs(subs: Val, acc: Val) -> Val {
    if subs.is_none() {
        xa_dw_join(reverse(acc))
    } else {
        let s = head(subs);
        let f = nth(1, s);
        let l = nth(2, s);
        let low = nth(3, s);
        let sz = nth(4, s);
        let stmts = nth(5, s);
        let a0 = cons(
            xa_dw_u8(1),
            cons(
                xa_dw_sleb(al_wrap((l - 1))),
                cons(
                    xa_dw_u8(3),
                    cons(
                        xa_dw_uleb(f),
                        cons(
                            xa_dw_u8(4),
                            cons(xa_dw_u32(low), cons(xa_dw_u8(2), cons(xa_dw_u8(5), cons(xa_dw_u8(0), acc))))
                        )
                    )
                )
            )
        );
        let sr = xa_be_wasm_dw_line_stmts(stmts, sz, 0, f, l, a0);
        let a1 = cons(
            xa_dw_u8(1),
            cons(
                xa_dw_u8(1),
                cons(xa_dw_u8(0), cons(xa_dw_uleb(al_wrap((sz - head(sr)))), cons(xa_dw_u8(2), tail(sr))))
            )
        );
        xa_be_wasm_dw_line_seqs(tail(subs), a1)
    }
}

/// Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`.
// local
fn xa_be_wasm_dw_line(subs: Val, usrcs: Val) -> Val {
    let files = (if usrcs.is_none() { vec!["<alien>"] } else { usrcs });
    let pro = xa_dw_join(
        vec![
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(251),
            xa_dw_u8(14),
            xa_dw_u8(13),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_line_files(files, None)
        ]
    );
    let prog = xa_be_wasm_dw_line_seqs(subs, None);
    let ulen = al_wrap((al_wrap((6 + pro.len())) + prog.len()));
    xa_dw_join(vec![xa_dw_u32(ulen), xa_dw_u16(4), xa_dw_u32(pro.len()), pro, prog])
}

/// Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
/// when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
// !caps: (!fs-ro !try)
pub fn xa_be_wasm_dwarf_customs(funcs: Val, all_names: Val, dbg_rows: Val, nimp: Val, u_start: Val, u_end: Val, remap: Val, dbg: Val) -> Val {
    if dbg.is_none() {
        None
    } else {
        let disp = xa_dw_display(dbg);
        let cdir = al_at(disp, 0);
        let usrcs = al_at(disp, 1);
        let scan = xa_dw_scan_sources(nth(1, dbg));
        let lmap = al_at(scan, 0);
        let spans = xa_obj_wasm_code_spans(funcs);
        let kept = xa_be_wasm_keep_names(all_names, 0, remap, None);
        let fnames = xa_be_wasm_drop_n(kept, nimp);
        let uset = xa_be_wasm_dw_user_set(u_start, u_end, remap, HashMap::new());
        let subs = xa_be_wasm_dw_subs(spans, fnames, dbg_rows, uset, lmap, nimp, None);
        let bnds = (if subs.is_none() { cons(0, 0) } else { xa_be_wasm_dw_bounds(subs, nth(3, head(subs)), 0) });
        let cu_lo = head(bnds);
        let cu_sz = al_wrap((tail(bnds) - cu_lo));
        let st0 = vec![map_put(HashMap::new(), "", 0), vec![xa_dw_u8(0)], 1];
        let p0 = xa_be_wasm_dw_str(xa_dw_producer(), st0);
        let p1 = xa_be_wasm_dw_str((if pairp(usrcs) { head(usrcs) } else { "<alien>" }), tail(p0));
        let p2 = xa_be_wasm_dw_str(cdir, tail(p1));
        let sd = xa_be_wasm_dw_sub_dies(subs, tail(p2), None);
        let cu_die = xa_dw_join(
            vec![
                xa_dw_u8(1),
                xa_dw_u32(head(p0)),
                xa_dw_u16(xa_dw_lang()),
                xa_dw_u32(head(p1)),
                xa_dw_u32(head(p2)),
                xa_dw_u32(0),
                xa_dw_u32(cu_lo),
                xa_dw_u32(cu_sz)
            ]
        );
        let body = xa_dw_join(cons(cu_die, xa_append_fast(head(sd), vec![xa_dw_u8(0)])));
        let info = xa_dw_join(vec![xa_dw_u32(al_wrap((7 + body.len()))), xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(4), body]);
        let abbrev = xa_be_wasm_dw_abbrev();
        let line = xa_be_wasm_dw_line(subs, usrcs);
        let dstr = xa_dw_join(reverse(nth(1, tail(sd))));
        vec![
            vec![".debug_abbrev", abbrev],
            vec![".debug_info", info],
            vec![".debug_line", line],
            vec![".debug_str", dstr]
        ]
    }
}

/// AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses.
// local
fn xa_be_wasm_p4_mchk_fixture() -> Val {
    vec![
        sym("air-module"),
        sym("wasmp4mchk"),
        vec![
            sym("func"),
            sym("rmw_same"),
            vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("read"), sym("write"), sym("trap")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")]],
                vec![
                    sym("="),
                    vec![sym("x"), sym("i64")],
                    vec![
                        sym("l.loadx"),
                        vec![sym("type"), sym("i64")],
                        sym("p"),
                        sym("i"),
                        vec![sym("i"), 8],
                        vec![sym("i"), 16]
                    ]
                ],
                vec![sym("="), vec![sym("y"), sym("i64")], vec![sym("l.add"), sym("x"), vec![sym("i"), 1]]],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i64")],
                    sym("p"),
                    sym("i"),
                    vec![sym("i"), 8],
                    vec![sym("i"), 16],
                    sym("y")
                ],
                vec![sym("ret"), sym("y")]
            ]
        ],
        vec![
            sym("func"),
            sym("rmw_diff"),
            vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")], vec![sym("j"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("read"), sym("write"), sym("trap")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")], vec![sym("j"), sym("i64")]],
                vec![
                    sym("="),
                    vec![sym("x"), sym("i64")],
                    vec![
                        sym("l.loadx"),
                        vec![sym("type"), sym("i64")],
                        sym("p"),
                        sym("i"),
                        vec![sym("i"), 8],
                        vec![sym("i"), 16]
                    ]
                ],
                vec![sym("="), vec![sym("y"), sym("i64")], vec![sym("l.add"), sym("x"), vec![sym("i"), 1]]],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i64")],
                    sym("p"),
                    sym("j"),
                    vec![sym("i"), 8],
                    vec![sym("i"), 16],
                    sym("y")
                ],
                vec![sym("ret"), sym("y")]
            ]
        ],
        vec![
            sym("func"),
            sym("mix_idx"),
            vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("read"), sym("write"), sym("trap")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("ptr")], vec![sym("i"), sym("i64")]],
                vec![
                    sym("="),
                    vec![sym("b"), sym("i8")],
                    vec![
                        sym("l.loadx"),
                        vec![sym("type"), sym("i8")],
                        sym("p"),
                        sym("i"),
                        vec![sym("i"), 1],
                        vec![sym("i"), 16]
                    ]
                ],
                vec![
                    sym("="),
                    vec![sym("x"), sym("i64")],
                    vec![sym("l.zext"), vec![sym("type"), sym("i64")], sym("b")]
                ],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i64")],
                    sym("p"),
                    sym("i"),
                    vec![sym("i"), 1],
                    vec![sym("i"), 16],
                    sym("x")
                ],
                vec![sym("ret"), sym("x")]
            ]
        ],
        vec![
            sym("func"),
            sym("mix_fix"),
            vec![vec![sym("p"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), vec![sym("effects"), sym("read"), sym("write"), sym("trap")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("ptr")]],
                vec![
                    sym("="),
                    vec![sym("b"), sym("i8")],
                    vec![sym("l.load"), vec![sym("type"), sym("i8")], sym("p"), vec![sym("i"), 16]]
                ],
                vec![
                    sym("="),
                    vec![sym("x"), sym("i64")],
                    vec![sym("l.zext"), vec![sym("type"), sym("i64")], sym("b")]
                ],
                vec![sym("l.store"), vec![sym("type"), sym("i64")], sym("p"), vec![sym("i"), 16], sym("x")],
                vec![sym("ret"), sym("x")]
            ]
        ]
    ]
}

/// Count `mchk-skip` entries for AIR function `fn`.
// local
fn xa_be_wasm_p4_skip_cnt(fn_: Val) -> Val {
    let mc = map_put(HashMap::new(), "nogc", HashMap::new());
    let fx = xa_be_wasm_mk_fx(fn_, None, None, None, mc);
    let sk = fx.get("mchk-skip");
    if sk.is_none() {
        0
    } else {
        sk.len()
    }
}

/// CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
/// and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
// !caps: (!io !try)
pub fn xa_be_wasm_p4_selftest_cli() -> Val {
    let parsed = xa_air_parse_mod(xa_be_wasm_p4_mchk_fixture());
    let m = (if al_truthy(&(xa_air_err_p(parsed))) { panic!("{}", tail(parsed)) } else { tail(parsed) });
    let chk = xa_air_verify_mod_opts(m, true);
    let fs = if al_truthy(&(head(chk))) {
        xa_air_mod_funcs(m)
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, chk), ""))
    };
    let c_same = xa_be_wasm_p4_skip_cnt(nth(0, fs));
    let c_diff = xa_be_wasm_p4_skip_cnt(nth(1, fs));
    let c_mixi = xa_be_wasm_p4_skip_cnt(nth(2, fs));
    let c_mixf = xa_be_wasm_p4_skip_cnt(nth(3, fs));
    let mc_cmp = map_put(HashMap::new(), "wo", map_put(HashMap::new(), "compact", true));
    let mc_def = map_put(HashMap::new(), "wo", HashMap::new());
    let _1 = if ((c_same == 1) && (c_diff == 0) && (c_mixi == 0) && (c_mixf == 0)) {
        true
    } else {
        panic!("{}", concat("p4 mchk-skip mismatch: ", format_sexp(vec![c_same, c_diff, c_mixi, c_mixf])))
    };
    let _2 = xa_be_wasm_q_check_cap(16, mc_cmp);
    let _3 = xa_be_wasm_q_check_cap(20000, mc_def);
    let r_cmp = xa_try(
        (|| {
            xa_be_wasm_q_check_cap(20000, mc_cmp)
        })
    );
    let r_def = xa_try(
        (|| {
            xa_be_wasm_q_check_cap(150000, mc_def)
        })
    );
    if (al_eq(al_at(r_cmp, 0), sym("err")) && al_eq(al_at(r_def, 0), sym("err"))) {
        print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test");
        0
    } else {
        panic!("{}", concat("p4 shadow-cap guard did not fail closed: ", format_sexp(vec![r_cmp, r_def])));
    }
}

/// Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
// local
fn xa_be_wasm_gd_adt_cmp_br_p(blk: Val, op: Val, lhs: Val, imm: Val, ok: Val, err: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let c = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(c)) {
            (
                (uc.get(c) == 1) &&
                (
                    (xa_air_inst_op(i0).to_string() == op) &&
                    (
                        (xa_list_len(a0) == 2) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) &&
                            (
                                (xa_air_v_op_arg1(nth(0, a0)) == lhs) &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
                                    (
                                        (xa_air_v_op_arg1(nth(1, a0)) == imm) &&
                                        (
                                            (xa_list_len(ta) == 3) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                (
                                                    (xa_air_v_op_arg1(nth(0, ta)) == c) &&
                                                    (
                                                        (nth(1, nth(1, ta)) == ok) &&
                                                        (
                                                            (nth(2, nth(1, ta))).is_none() &&
                                                            ((nth(1, nth(2, ta)) == err) && (nth(2, nth(2, ta))).is_none())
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
        } else {
            None
        }
    }
}

/// Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
// local
fn xa_be_wasm_gd_adt_rt_br_p(blk: Val, rnm: Val, a0: Val, a1: Val, ok: Val, err: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 3))) {
        None
    } else {
        let is = xa_air_blk_insts(blk);
        let i0 = xa_air_v_inst_at(is, 0);
        let i1 = xa_air_v_inst_at(is, 1);
        let i2 = xa_air_v_inst_at(is, 2);
        let r = xa_be_wasm_gd_dst(i0);
        let w = xa_be_wasm_gd_dst(i1);
        let c = xa_be_wasm_gd_dst(i2);
        let g0 = xa_air_inst_args(i0);
        let g1 = xa_air_inst_args(i1);
        let g2 = xa_air_inst_args(i2);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(r)) {
            if al_truthy(&(w)) {
                if al_truthy(&(c)) {
                    (
                        (uc.get(r) == 1) &&
                        (
                            (uc.get(w) == 1) &&
                            (
                                (uc.get(c) == 1) &&
                                (
                                    (xa_air_inst_op(i0).to_string() == "call.rt") &&
                                    (
                                        (xa_list_len(g0) == 3) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(0, g0)), sym("imm-sym")) &&
                                            (
                                                ((xa_air_v_op_arg1(nth(0, g0))).to_string() == rnm) &&
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(1, g0)), sym("var")) &&
                                                    (
                                                        (xa_air_v_op_arg1(nth(1, g0)) == a0) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(2, g0)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(2, g0)) == a1) &&
                                                                (
                                                                    (xa_air_inst_op(i1).to_string() == "l.val.bits") &&
                                                                    (
                                                                        (xa_list_len(g1) == 1) &&
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(head(g1)), sym("var")) &&
                                                                            (
                                                                                (xa_air_v_op_arg1(head(g1)) == r) &&
                                                                                (
                                                                                    (xa_air_inst_op(i2).to_string() == "l.ne") &&
                                                                                    (
                                                                                        (xa_list_len(g2) == 2) &&
                                                                                        (
                                                                                            al_eq(xa_air_v_op_tag(nth(0, g2)), sym("var")) &&
                                                                                            (
                                                                                                (xa_air_v_op_arg1(nth(0, g2)) == w) &&
                                                                                                (
                                                                                                    al_eq(xa_air_v_op_tag(nth(1, g2)), sym("imm-i")) &&
                                                                                                    (
                                                                                                        (xa_air_v_op_arg1(nth(1, g2)) == 7) &&
                                                                                                        (
                                                                                                            (xa_list_len(ta) == 3) &&
                                                                                                            (
                                                                                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                                                                                (
                                                                                                                    (xa_air_v_op_arg1(nth(0, ta)) == c) &&
                                                                                                                    (
                                                                                                                        (nth(1, nth(1, ta)) == ok) &&
                                                                                                                        (
                                                                                                                            (nth(2, nth(1, ta))).is_none() &&
                                                                                                                            ((nth(1, nth(2, ta)) == err) && (nth(2, nth(2, ta))).is_none())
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
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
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

/// Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
// local
fn xa_be_wasm_gd_adt_hi_ok_p(b14: Val, tv: Val, hi_w: Val, ok: Val, err: Val, bmap: Val, uc: Val) -> Val {
    if (b14.is_none() ||
        pairp(xa_air_blk_params(b14)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b14), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b14)) == 4))) {
        None
    } else {
        let is = xa_air_blk_insts(b14);
        let n0 = xa_air_v_inst_at(is, 0);
        let n1 = xa_air_v_inst_at(is, 1);
        let n2 = xa_air_v_inst_at(is, 2);
        let n3 = xa_air_v_inst_at(is, 3);
        let v21 = xa_be_wasm_gd_dst(n0);
        let w14 = xa_be_wasm_gd_dst(n1);
        let t14 = xa_be_wasm_gd_dst(n2);
        let c14 = xa_be_wasm_gd_dst(n3);
        let a0 = xa_air_inst_args(n0);
        let a1 = xa_air_inst_args(n1);
        let a2 = xa_air_inst_args(n2);
        let a3 = xa_air_inst_args(n3);
        let tm = xa_air_blk_term(b14);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(v21)) {
            if al_truthy(&(w14)) {
                if al_truthy(&(t14)) {
                    if al_truthy(&(c14)) {
                        if (uc.get(v21) == 1) {
                            if (uc.get(w14) == 2) {
                                if (uc.get(t14) == 1) {
                                    if (uc.get(c14) == 1) {
                                        if (xa_air_inst_op(n0).to_string() == "h.const") {
                                            if (xa_list_len(a0) == 1) {
                                                if al_eq(xa_air_v_op_tag(head(a0)), sym("imm-i")) {
                                                    if (xa_air_v_op_arg1(head(a0)) == (hi_w >> 3)) {
                                                        if (xa_air_inst_op(n1).to_string() == "l.val.bits") {
                                                            if (xa_list_len(a1) == 1) {
                                                                if al_eq(xa_air_v_op_tag(head(a1)), sym("var")) {
                                                                    if (xa_air_v_op_arg1(head(a1)) == tv) {
                                                                        if (xa_air_inst_op(n2).to_string() == "l.and") {
                                                                            if (xa_list_len(a2) == 2) {
                                                                                if al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) {
                                                                                    if (xa_air_v_op_arg1(nth(0, a2)) == w14) {
                                                                                        if al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) {
                                                                                            if (xa_air_v_op_arg1(nth(1, a2)) == 7) {
                                                                                                if (xa_air_inst_op(n3).to_string() == "l.eq") {
                                                                                                    if (xa_list_len(a3) == 2) {
                                                                                                        if al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var")) {
                                                                                                            if (xa_air_v_op_arg1(nth(0, a3)) == t14) {
                                                                                                                if al_eq(xa_air_v_op_tag(nth(1, a3)), sym("imm-i")) {
                                                                                                                    if (xa_air_v_op_arg1(nth(1, a3)) == 0) {
                                                                                                                        if (xa_list_len(ta) == 3) {
                                                                                                                            if al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) {
                                                                                                                                if (xa_air_v_op_arg1(nth(0, ta)) == c14) {
                                                                                                                                    if (nth(2, nth(1, ta))).is_none() {
                                                                                                                                        if (nth(2, nth(2, ta))).is_none() {
                                                                                                                                            if al_truthy(&(xa_be_wasm_gd_adt_cmp_br_p(bmap.get(nth(1, nth(1, ta))), "l.lt", w14, hi_w, ok, err, uc))) {
                                                                                                                                                xa_be_wasm_gd_adt_rt_br_p(bmap.get(nth(1, nth(2, ta))), "rt_b_lt", tv, v21, ok, err, uc)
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
    }
}

/// Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
/// (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
pub fn xa_be_wasm_gd_adt_slow_ok_p(b_big: Val, b_j: Val, bj_nm: Val, tv: Val, tb: Val, ta: Val, ct0: Val, lo_w: Val, hi_w: Val, ok: Val, err: Val, bmap: Val, uc: Val) -> Val {
    if (b_big.is_none() ||
        b_j.is_none() ||
        pairp(xa_air_blk_params(b_big)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_big), "handler"))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_j), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b_big)) == 1)) ||
        (!(xa_list_len(xa_air_blk_params(b_j)) == 1)) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b_j)) == 0))) {
        None
    } else {
        let j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), 0);
        let j0d = xa_be_wasm_gd_dst(j0);
        let ja0 = xa_air_inst_args(j0);
        let jp = head(head(xa_air_blk_params(b_j)));
        let tm1 = xa_air_blk_term(b_big);
        let tm2 = xa_air_blk_term(b_j);
        let t2a = if ((!tm2.is_none()) && (xa_air_term_op(tm2).to_string() == "br")) {
            xa_air_term_args(tm2)
        } else {
            None
        };
        let tm2_ok = (
            (uc.get(jp) == 1) &&
            (
                (xa_list_len(t2a) == 3) &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, t2a)), sym("var")) &&
                    (
                        (xa_air_v_op_arg1(nth(0, t2a)) == jp) &&
                        (
                            (nth(2, nth(1, t2a))).is_none() &&
                            ((nth(1, nth(2, t2a)) == err) && (nth(2, nth(2, t2a))).is_none())
                        )
                    )
                )
            )
        );
        let a13_nm = (if al_truthy(&(tm2_ok)) { nth(1, nth(1, t2a)) } else { None });
        let tm1_op = (if tm1.is_none() { "" } else { xa_air_term_op(tm1).to_string() });
        let t1a = (if tm1.is_none() { None } else { xa_air_term_args(tm1) });
        let tm1_ok = if al_truthy(&(j0d)) {
            (
                (uc.get(j0d) == 1) &&
                (
                    (
                        (tm1_op == "jump") &&
                        (
                            (xa_list_len(t1a) == 1) &&
                            (
                                al_eq(head(head(t1a)), sym("blk-ref")) &&
                                (
                                    (nth(1, head(t1a)) == bj_nm) &&
                                    (
                                        (xa_list_len(nth(2, head(t1a))) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) &&
                                            (xa_air_v_op_arg1(head(nth(2, head(t1a)))) == j0d)
                                        )
                                    )
                                )
                            )
                        )
                    ) ||
                    (
                        (tm1_op == "br") &&
                        (
                            (xa_list_len(t1a) == 3) &&
                            (
                                al_eq(xa_air_v_op_tag(nth(0, t1a)), sym("var")) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, t1a)) == j0d) &&
                                    (
                                        (nth(1, nth(1, t1a)) == a13_nm) &&
                                        (
                                            (nth(2, nth(1, t1a))).is_none() &&
                                            ((nth(1, nth(2, t1a)) == err) && (nth(2, nth(2, t1a))).is_none())
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        } else {
            None
        };
        let b_a13 = if (al_truthy(&(tm1_ok)) &&
                al_truthy(&(tm2_ok)) &&
                (xa_air_inst_op(j0).to_string() == "l.eq") &&
                (xa_list_len(ja0) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, ja0)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, ja0)) == ta) &&
                al_eq(xa_air_v_op_tag(nth(1, ja0)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, ja0)) == 6)) {
            bmap.get(a13_nm)
        } else {
            None
        };
        if ((!b_a13.is_none()) &&
            xa_air_blk_params(b_a13).is_none() &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_a13), "handler"))))) &&
            (xa_air_v_ninsts(xa_air_blk_insts(b_a13)) == 1)) {
            let k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), 0);
            let v19 = xa_be_wasm_gd_dst(k0);
            let ka0 = xa_air_inst_args(k0);
            let tm3 = xa_air_blk_term(b_a13);
            let t3a = if ((!tm3.is_none()) && (xa_air_term_op(tm3).to_string() == "br")) {
                xa_air_term_args(tm3)
            } else {
                None
            };
            if (al_truthy(&(v19)) &&
                (uc.get(v19) == 1) &&
                (xa_air_inst_op(k0).to_string() == "h.const") &&
                (xa_list_len(ka0) == 1) &&
                al_eq(xa_air_v_op_tag(head(ka0)), sym("imm-i")) &&
                (xa_air_v_op_arg1(head(ka0)) == (lo_w >> 3)) &&
                (xa_list_len(t3a) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, t3a)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, t3a)) == ct0) &&
                (nth(2, nth(1, t3a))).is_none() &&
                (nth(2, nth(2, t3a))).is_none()) {
                let b12 = bmap.get(nth(1, nth(1, t3a)));
                let bge = bmap.get(nth(1, nth(2, t3a)));
                let t12 = if ((!b12.is_none()) &&
                        (!xa_air_blk_term(b12).is_none()) &&
                        (xa_air_term_op(xa_air_blk_term(b12)).to_string() == "br")) {
                    xa_air_term_args(xa_air_blk_term(b12))
                } else {
                    None
                };
                let b14_nm = (if (xa_list_len(t12) == 3) { nth(1, nth(1, t12)) } else { None });
                if (!b14_nm.is_none()) {
                    if al_truthy(&(xa_be_wasm_gd_adt_cmp_br_p(b12, "l.ge", tb, lo_w, b14_nm, err, uc))) {
                        if al_truthy(&(xa_be_wasm_gd_adt_rt_br_p(bge, "rt_b_ge", tv, v19, b14_nm, err, uc))) {
                            xa_be_wasm_gd_adt_hi_ok_p(bmap.get(b14_nm), tv, hi_w, ok, err, bmap, uc)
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
    }
}

/// Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
// local
fn xa_be_wasm_gd_pred_ops(ops: Val, m: Val) -> Val {
    if ops.is_none() {
        m
    } else {
        let x = head(ops);
        if (pairp(x) && al_eq(head(x), sym("blk-ref"))) {
            let tn = nth(1, x);
            let c = m.get(tn);
            xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else if (pairp(x) &&
            al_eq(head(x), sym("sw-arm")) &&
            pairp(nth(2, x)) &&
            al_eq(head(nth(2, x)), sym("blk-ref"))) {
            let tn = nth(1, nth(2, x));
            let c = m.get(tn);
            xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else {
            xa_be_wasm_gd_pred_ops(tail(ops), m)
        }
    }
}

/// Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
pub fn xa_be_wasm_gd_pred_counts(blks: Val, bi: Val, nb: Val, m: Val) -> Val {
    if (bi >= nb) {
        m
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, bi));
        xa_be_wasm_gd_pred_counts(blks, al_wrap((bi + 1)), nb, (if tm.is_none() { m } else { xa_be_wasm_gd_pred_ops(xa_air_term_args(tm), m) }))
    }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
pub fn xa_be_wasm_dm_load_jump(blk: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let dn = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "jump")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if (al_truthy(&(dn)) &&
            (uc.get(dn) == 1) &&
            (xa_air_inst_op(i0).to_string() == "l.load") &&
            (xa_list_len(a0) == 3) &&
            (xa_air_v_op_arg1(nth(0, a0)) == "val") &&
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
            (xa_list_len(ta) == 1) &&
            al_eq(head(head(ta)), sym("blk-ref")) &&
            (xa_list_len(nth(2, head(ta))) == 1) &&
            al_eq(xa_air_v_op_tag(head(nth(2, head(ta)))), sym("var")) &&
            (xa_air_v_op_arg1(head(nth(2, head(ta)))) == dn)) {
            vec![xa_air_v_op_arg1(nth(1, a0)), xa_air_v_op_arg1(nth(2, a0)), nth(1, head(ta))]
        } else {
            None
        }
    }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
pub fn xa_be_wasm_dm_rt_jump(blk: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let dn = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "jump")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ja = if ((xa_list_len(ta) == 1) && al_eq(head(head(ta)), sym("blk-ref"))) {
            nth(2, head(ta))
        } else {
            None
        };
        let ex = (if pairp(ja) { tail(ja) } else { None });
        if (al_truthy(&(dn)) &&
            (uc.get(dn) == 1) &&
            (xa_air_inst_op(i0).to_string() == "call.rt") &&
            pairp(a0) &&
            al_eq(xa_air_v_op_tag(head(a0)), sym("imm-sym")) &&
            pairp(ja) &&
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")) &&
            (xa_air_v_op_arg1(head(ja)) == dn) &&
            (ex.is_none() ||
                (tail(ex).is_none() &&
                    al_eq(xa_air_v_op_tag(head(ex)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(head(ex)) == 0)))) {
            vec![xa_air_v_op_arg1(head(a0)).to_string(), tail(a0), nth(1, head(ta)), ex]
        } else {
            None
        }
    }
}

/// Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
// local
fn xa_be_wasm_dm_eq_br(blk: Val, lhs: Val, imm: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let c = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if (al_truthy(&(c)) &&
            (uc.get(c) == 1) &&
            (xa_air_inst_op(i0).to_string() == "l.eq") &&
            (xa_list_len(a0) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, a0)) == lhs) &&
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
            (imm.is_none() || (xa_air_v_op_arg1(nth(1, a0)) == imm)) &&
            (xa_list_len(ta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, ta)) == c) &&
            (nth(2, nth(1, ta))).is_none() &&
            (nth(2, nth(2, ta))).is_none()) {
            vec![xa_air_v_op_arg1(nth(1, a0)), nth(1, nth(1, ta)), nth(1, nth(2, ta))]
        } else {
            None
        }
    }
}

/// Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
/// Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
// local
fn xa_be_wasm_gd_match2_check(is: Val, ni: Val, ta: Val, entry: Val, bmap: Val, uc: Val, in_cnt: Val) -> Val {
    if ((ni < 2) ||
        (!(xa_list_len(ta) == 3)) ||
        (!(al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")))) ||
        (!(nth(2, nth(1, ta))).is_none()) ||
        (!(nth(2, nth(2, ta))).is_none())) {
        None
    } else {
        let i0 = xa_air_v_inst_at(is, al_wrap((ni - 2)));
        let i1 = xa_air_v_inst_at(is, al_wrap((ni - 1)));
        let lb = xa_be_wasm_gd_dst(i0);
        let c0 = xa_be_wasm_gd_dst(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let rt0_nm = nth(1, nth(1, ta));
        let err_nm = nth(1, nth(2, ta));
        let rt0 = xa_be_wasm_dm_rt_jump(bmap.get(rt0_nm), uc);
        let mf = xa_be_wasm_gd_err_str(bmap.get(err_nm));
        let bt_nm = (if rt0.is_none() { None } else { nth(2, rt0) });
        let bt = if (al_truthy(&(lb)) &&
                al_truthy(&(c0)) &&
                al_truthy(&(rt0)) &&
                al_truthy(&(mf)) &&
                (uc.get(lb) == 3) &&
                (uc.get(c0) == 1) &&
                (xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                (xa_list_len(a0) == 1) &&
                al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                (xa_air_inst_op(i1).to_string() == "l.ge") &&
                (xa_list_len(a1) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a1)) == lb) &&
                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a1)) == 8) &&
                (xa_air_v_op_arg1(nth(0, ta)) == c0) &&
                (nth(0, rt0) == "rt_wasm_vref0") &&
                (xa_list_len(nth(1, rt0)) == 1) &&
                al_eq(xa_air_v_op_tag(head(nth(1, rt0))), sym("var")) &&
                (nth(3, rt0)).is_none() &&
                (!(bt_nm == entry)) &&
                (in_cnt.get(bt_nm) == 1)) {
            bmap.get(bt_nm)
        } else {
            None
        };
        if ((!bt.is_none()) &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler"))))) &&
            (xa_list_len(xa_air_blk_params(bt)) == 1) &&
            (xa_air_v_ninsts(xa_air_blk_insts(bt)) == 2) &&
            (!xa_air_blk_term(bt).is_none()) &&
            (xa_air_term_op(xa_air_blk_term(bt)).to_string() == "br")) {
            let tp = head(head(xa_air_blk_params(bt)));
            let tis = xa_air_blk_insts(bt);
            let tta = xa_air_term_args(xa_air_blk_term(bt));
            let t0 = xa_air_v_inst_at(tis, 0);
            let t1 = xa_air_v_inst_at(tis, 1);
            let eb = xa_be_wasm_gd_dst(t0);
            let ce0 = xa_be_wasm_gd_dst(t1);
            let ta0 = xa_air_inst_args(t0);
            let ta1 = xa_air_inst_args(t1);
            let bt_ok = if al_truthy(&(eb)) {
                if al_truthy(&(ce0)) {
                    (
                        (uc.get(tp) == 1) &&
                        (
                            (uc.get(eb) == 2) &&
                            (
                                (uc.get(ce0) == 1) &&
                                (
                                    (xa_air_inst_op(t0).to_string() == "l.val.bits") &&
                                    (
                                        (xa_list_len(ta0) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(ta0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(head(ta0)) == tp) &&
                                                (
                                                    (xa_air_inst_op(t1).to_string() == "l.eq") &&
                                                    (
                                                        (xa_list_len(ta1) == 2) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, ta1)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, ta1)) == eb) &&
                                                                (
                                                                    al_eq(xa_air_v_op_tag(nth(1, ta1)), sym("imm-i")) &&
                                                                    (
                                                                        (xa_list_len(tta) == 3) &&
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(nth(0, tta)), sym("var")) &&
                                                                            (
                                                                                (xa_air_v_op_arg1(nth(0, tta)) == ce0) &&
                                                                                ((nth(2, nth(1, tta))).is_none() && (nth(2, nth(2, tta))).is_none())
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
                } else {
                    None
                }
            } else {
                None
            };
            let ch0_nm = (if al_truthy(&(bt_ok)) { nth(1, nth(1, tta)) } else { None });
            let cx1_nm = (if al_truthy(&(bt_ok)) { nth(1, nth(2, tta)) } else { None });
            let m_ch0 = (if al_truthy(&(bt_ok)) { xa_be_wasm_dm_eq_br(bmap.get(ch0_nm), lb, 16, uc) } else { None });
            let m_cx1 = (if (!m_ch0.is_none()) { xa_be_wasm_dm_eq_br(bmap.get(cx1_nm), eb, None, uc) } else { None });
            let ch1_nm = (if ((!m_cx1.is_none()) && (nth(2, m_cx1) == err_nm)) { nth(1, m_cx1) } else { None });
            let m_ch1 = (if ch1_nm.is_none() { None } else { xa_be_wasm_dm_eq_br(bmap.get(ch1_nm), lb, 16, uc) });
            let ma0 = (if m_ch0.is_none() { None } else { xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch0))) });
            let ma1 = (if m_ch1.is_none() { None } else { xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch1))) });
            if (al_truthy(&(ma0)) && (ma1 == ma0)) {
                let arm0 = nth(1, m_ch0);
                let arm1 = nth(1, m_ch1);
                if ((arm0 == rt0_nm) ||
                    (arm0 == bt_nm) ||
                    (arm0 == ch0_nm) ||
                    (arm0 == cx1_nm) ||
                    (arm0 == ch1_nm) ||
                    (arm1 == rt0_nm) ||
                    (arm1 == bt_nm) ||
                    (arm1 == ch0_nm) ||
                    (arm1 == cx1_nm) ||
                    (arm1 == ch1_nm)) {
                    None
                } else {
                    vec![head(nth(1, rt0)), head(a0), xa_air_v_op_arg1(nth(1, ta1)), nth(0, m_cx1), ma0, mf, arm0, arm1]
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
/// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
pub fn xa_be_wasm_gd_match2_blks(blks: Val, bi: Val, nb: Val, entry: Val, bmap: Val, uc: Val, in_cnt: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let is = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(is);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let m2 = if ta.is_none() {
            None
        } else {
            xa_be_wasm_gd_match2_check(is, ni, ta, entry, bmap, uc, in_cnt)
        };
        if m2.is_none() {
            xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt, nid, cons(b, acc))
        } else {
            let tsrc = xa_air_term_src(tm);
            let vma = concat("__wm2a_", nid.to_string());
            let vmf = concat("__wm2f_", nid.to_string());
            let vr = concat("__wm2r_", nid.to_string());
            let vc = concat("__wm2c_", nid.to_string());
            let p0 = xa_be_wasm_gd_prefix_rev(is, 0, al_wrap((ni - 2)), None);
            let p1 = cons(
                xa_air_mk_inst(
                    vec![vec![vc, "b1"]],
                    "l.ne",
                    vec![vec![sym("var"), vr], vec![sym("imm-i"), 0]],
                    None,
                    tsrc,
                    None
                ),
                cons(
                    xa_air_mk_inst(
                        vec![vec![vr, "i64"]],
                        "call.rt",
                        vec![
                            vec![sym("imm-sym"), "rt_wasm_match_adt2"],
                            nth(0, m2),
                            nth(1, m2),
                            vec![sym("imm-i"), nth(2, m2)],
                            vec![sym("imm-i"), nth(3, m2)],
                            vec![sym("var"), vma],
                            vec![sym("var"), vmf]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    cons(
                        xa_air_mk_inst(
                            vec![vec![vmf, "val"]],
                            "h.const",
                            vec![vec![sym("imm-data"), nth(5, m2)]],
                            None,
                            tsrc,
                            None
                        ),
                        cons(
                            xa_air_mk_inst(
                                vec![vec![vma, "val"]],
                                "h.const",
                                vec![vec![sym("imm-data"), nth(4, m2)]],
                                None,
                                tsrc,
                                None
                            ),
                            p0
                        )
                    )
                )
            );
            let vt1 = map_put(map_put(map_put(map_put(vt, vma, vec![vma, "val", None]), vmf, vec![vmf, "val", None]), vr, vec![vr, "i64", None]), vc, vec![vc, "b1", None]);
            xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt1, al_wrap((nid + 1)), cons(
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_list_to_vec(reverse(p1)),
                    xa_air_mk_term(
                        "br",
                        vec![
                            vec![sym("var"), vc],
                            vec![sym("blk-ref"), nth(6, m2), None],
                            vec![sym("blk-ref"), nth(7, m2), None]
                        ],
                        tsrc,
                        None
                    ),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))
        }
    }
}

/// Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
/// `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
// local
fn xa_be_wasm_dm_scan_insts(insts: Val, i: Val, n: Val, icm: Val, hdrm: Val, subm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (i >= n) {
        vec![icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let dn = xa_be_wasm_gd_dst(ins);
        let a = xa_air_inst_args(ins);
        let icm1 = if (al_truthy(&(dn)) &&
                (op == "h.const") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("imm-i")) &&
                numberp(xa_air_v_op_arg1(head(a)))) {
            map_put(icm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            icm
        };
        let hdrm1 = if (al_truthy(&(dn)) &&
                (op == "l.load") &&
                (xa_list_len(a) == 3) &&
                (xa_air_v_op_arg1(nth(0, a)) == "i64") &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(2, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(2, a)) == -5)) {
            map_put(hdrm, dn, xa_air_v_op_arg1(nth(1, a)))
        } else {
            hdrm
        };
        let subm1 = if (al_truthy(&(dn)) &&
                (op == "l.and") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 248)) {
            {
                let v = hdrm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    subm
                } else {
                    map_put(subm, dn, v)
                }
            }
        } else {
            subm
        };
        let s104m1 = if (al_truthy(&(dn)) &&
                (op == "l.eq") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 104)) {
            {
                let v = subm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    s104m
                } else {
                    map_put(s104m, dn, v)
                }
            }
        } else {
            s104m
        };
        let vbitsm1 = if (al_truthy(&(dn)) &&
                (op == "l.val.bits") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("var"))) {
            map_put(vbitsm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            vbitsm
        };
        let usarm1 = if (al_truthy(&(dn)) &&
                (op == "l.sar") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 3)) {
            {
                let v = vbitsm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    usarm
                } else {
                    map_put(usarm, dn, v)
                }
            }
        } else {
            usarm
        };
        let fixm1 = if (al_truthy(&(dn)) &&
                (op == "l.fix.word") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("var"))) {
            map_put(fixm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            fixm
        };
        xa_be_wasm_dm_scan_insts(insts, al_wrap((i + 1)), n, icm1, hdrm1, subm1, s104m1, vbitsm1, usarm1, fixm1)
    }
}

/// Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
// local
fn xa_be_wasm_dm_scan_blks(blks: Val, bi: Val, nb: Val, icm: Val, hdrm: Val, subm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (bi >= nb) {
        vec![icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let r = xa_be_wasm_dm_scan_insts(is, 0, xa_air_v_ninsts(is), icm, hdrm, subm, s104m, vbitsm, usarm, fixm);
        xa_be_wasm_dm_scan_blks(blks, al_wrap((bi + 1)), nb, nth(0, r), nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(5, r), nth(6, r))
    }
}

/// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
// local
fn xa_be_wasm_dm_veclen_arms_p(b104: Val, braw: Val, v: Val, hv: Val, j: Val, uc: Val) -> Val {
    if (b104.is_none() ||
        braw.is_none() ||
        pairp(xa_air_blk_params(b104)) ||
        pairp(xa_air_blk_params(braw)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b104), "handler"))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(braw), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b104)) == 3)) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(braw)) == 3))) {
        None
    } else {
        let is1 = xa_air_blk_insts(b104);
        let tm1 = xa_air_blk_term(b104);
        let is2 = xa_air_blk_insts(braw);
        let tm2 = xa_air_blk_term(braw);
        let p0 = xa_air_v_inst_at(is1, 0);
        let p1 = xa_air_v_inst_at(is1, 1);
        let p2 = xa_air_v_inst_at(is1, 2);
        let q0 = xa_air_v_inst_at(is2, 0);
        let q1 = xa_air_v_inst_at(is2, 1);
        let q2 = xa_air_v_inst_at(is2, 2);
        let d0 = xa_be_wasm_gd_dst(p0);
        let d1 = xa_be_wasm_gd_dst(p1);
        let d2 = xa_be_wasm_gd_dst(p2);
        let e0 = xa_be_wasm_gd_dst(q0);
        let e1 = xa_be_wasm_gd_dst(q1);
        let e2 = xa_be_wasm_gd_dst(q2);
        let t1a = if ((!tm1.is_none()) && (xa_air_term_op(tm1).to_string() == "jump")) {
            xa_air_term_args(tm1)
        } else {
            None
        };
        let t2a = if ((!tm2.is_none()) && (xa_air_term_op(tm2).to_string() == "jump")) {
            xa_air_term_args(tm2)
        } else {
            None
        };
        if al_truthy(&(d0)) {
            if al_truthy(&(d1)) {
                if al_truthy(&(d2)) {
                    if al_truthy(&(e0)) {
                        if al_truthy(&(e1)) {
                            if al_truthy(&(e2)) {
                                (
                                    (uc.get(d0) == 1) &&
                                    (
                                        (uc.get(d1) == 1) &&
                                        (
                                            (uc.get(d2) == 1) &&
                                            (
                                                (uc.get(e0) == 1) &&
                                                (
                                                    (uc.get(e1) == 1) &&
                                                    (
                                                        (uc.get(e2) == 1) &&
                                                        (
                                                            (xa_air_inst_op(p0).to_string() == "l.load") &&
                                                            (
                                                                (xa_list_len(xa_air_inst_args(p0)) == 3) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(p0))) == "i64") &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p0))), sym("var")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(p0))) == v) &&
                                                                            (
                                                                                al_eq(xa_air_v_op_tag(nth(2, xa_air_inst_args(p0))), sym("imm-i")) &&
                                                                                (
                                                                                    (xa_air_v_op_arg1(nth(2, xa_air_inst_args(p0))) == 3) &&
                                                                                    (
                                                                                        (xa_air_inst_op(p1).to_string() == "l.shl") &&
                                                                                        (
                                                                                            (xa_list_len(xa_air_inst_args(p1)) == 2) &&
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(p1))), sym("var")) &&
                                                                                                (
                                                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(p1))) == d0) &&
                                                                                                    (
                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p1))), sym("imm-i")) &&
                                                                                                        (
                                                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(p1))) == 3) &&
                                                                                                            (
                                                                                                                (xa_air_inst_op(p2).to_string() == "l.fix.word") &&
                                                                                                                (
                                                                                                                    (xa_list_len(xa_air_inst_args(p2)) == 1) &&
                                                                                                                    (
                                                                                                                        al_eq(xa_air_v_op_tag(head(xa_air_inst_args(p2))), sym("var")) &&
                                                                                                                        (
                                                                                                                            (xa_air_v_op_arg1(head(xa_air_inst_args(p2))) == d1) &&
                                                                                                                            (
                                                                                                                                (xa_list_len(t1a) == 1) &&
                                                                                                                                (
                                                                                                                                    al_eq(head(head(t1a)), sym("blk-ref")) &&
                                                                                                                                    (
                                                                                                                                        (nth(1, head(t1a)) == j) &&
                                                                                                                                        (
                                                                                                                                            (xa_list_len(nth(2, head(t1a))) == 1) &&
                                                                                                                                            (
                                                                                                                                                al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) &&
                                                                                                                                                (
                                                                                                                                                    (xa_air_v_op_arg1(head(nth(2, head(t1a)))) == d2) &&
                                                                                                                                                    (
                                                                                                                                                        (xa_air_inst_op(q0).to_string() == "l.shr") &&
                                                                                                                                                        (
                                                                                                                                                            (xa_list_len(xa_air_inst_args(q0)) == 2) &&
                                                                                                                                                            (
                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q0))), sym("var")) &&
                                                                                                                                                                (
                                                                                                                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(q0))) == hv) &&
                                                                                                                                                                    (
                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q0))), sym("imm-i")) &&
                                                                                                                                                                        (
                                                                                                                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(q0))) == 8) &&
                                                                                                                                                                            (
                                                                                                                                                                                (xa_air_inst_op(q1).to_string() == "l.sub") &&
                                                                                                                                                                                (
                                                                                                                                                                                    (xa_list_len(xa_air_inst_args(q1)) == 2) &&
                                                                                                                                                                                    (
                                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q1))), sym("var")) &&
                                                                                                                                                                                        (
                                                                                                                                                                                            (xa_air_v_op_arg1(nth(0, xa_air_inst_args(q1))) == e0) &&
                                                                                                                                                                                            (
                                                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q1))), sym("imm-i")) &&
                                                                                                                                                                                                (
                                                                                                                                                                                                    (xa_air_v_op_arg1(nth(1, xa_air_inst_args(q1))) == 8) &&
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (xa_air_inst_op(q2).to_string() == "l.fix.word") &&
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (xa_list_len(xa_air_inst_args(q2)) == 1) &&
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_eq(xa_air_v_op_tag(head(xa_air_inst_args(q2))), sym("var")) &&
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (xa_air_v_op_arg1(head(xa_air_inst_args(q2))) == e1) &&
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (xa_list_len(t2a) == 1) &&
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_eq(head(head(t2a)), sym("blk-ref")) &&
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (nth(1, head(t2a)) == j) &&
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (xa_list_len(nth(2, head(t2a))) == 1) &&
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_eq(xa_air_v_op_tag(head(nth(2, head(t2a)))), sym("var")) &&
                                                                                                                                                                                                                                        (xa_air_v_op_arg1(head(nth(2, head(t2a)))) == e2)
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
    }
}

/// Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
// local
fn xa_be_wasm_dm_sbpush_width(rnm: Val) -> Val {
    if (rnm == "rt_fbip_strbuf_push_byte") {
        1
    } else if (rnm == "rt_fbip_strbuf_push_u16") {
        2
    } else if (rnm == "rt_fbip_strbuf_push_u32") {
        4
    } else if (rnm == "rt_fbip_strbuf_push_u64") {
        8
    } else {
        0
    }
}

/// Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
// local
fn xa_be_wasm_dm_sbpush_raw_p(sis: Val, r_end: Val, raw_op: Val, xv: Val, xc: Val, uc: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (r_end == 0) {
        (
            (
                al_eq(xa_air_v_op_tag(raw_op), sym("imm-i")) &&
                ((!xc.is_none()) && (xa_air_v_op_arg1(raw_op) == xc))
            ) ||
            (al_eq(xa_air_v_op_tag(raw_op), sym("var")) && (usarm.get(xa_air_v_op_arg1(raw_op)) == xv))
        )
    } else if (r_end == 1) {
        let i0 = xa_air_v_inst_at(sis, 0);
        let rv = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        if al_truthy(&(rv)) {
            if (uc.get(rv) == 1) {
                if al_eq(xa_air_v_op_tag(raw_op), sym("var")) {
                    if (xa_air_v_op_arg1(raw_op) == rv) {
                        if (xa_air_inst_op(i0).to_string() == "l.sar") {
                            if (xa_list_len(a0) == 2) {
                                if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) {
                                    if al_truthy(&({
                                            let xw = xa_air_v_op_arg1(nth(0, a0));
                                            ((vbitsm.get(xw) == xv) || (fixm.get(xv) == xw))
                                        })) {
                                        (al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a0)) == 3))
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
        }
    } else if (r_end == 2) {
        let i0 = xa_air_v_inst_at(sis, 0);
        let i1 = xa_air_v_inst_at(sis, 1);
        let xw = xa_be_wasm_gd_dst(i0);
        let rv = xa_be_wasm_gd_dst(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        if al_truthy(&(xw)) {
            if al_truthy(&(rv)) {
                (
                    (uc.get(xw) == 1) &&
                    (
                        (uc.get(rv) == 1) &&
                        (
                            al_eq(xa_air_v_op_tag(raw_op), sym("var")) &&
                            (
                                (xa_air_v_op_arg1(raw_op) == rv) &&
                                (
                                    (xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                                    (
                                        (xa_list_len(a0) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(head(a0)) == xv) &&
                                                (
                                                    (xa_air_inst_op(i1).to_string() == "l.sar") &&
                                                    (
                                                        (xa_list_len(a1) == 2) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, a1)) == xw) &&
                                                                (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == 3))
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

/// Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
// local
fn xa_be_wasm_dm_sbpush_store_p(bst: Val, sb: Val, xv: Val, nr: Val, endr: Val, k: Val, j: Val, ex: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (bst.is_none() ||
        pairp(xa_air_blk_params(bst)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bst), "handler")))) {
        None
    } else {
        let sis = xa_air_blk_insts(bst);
        let sni = xa_air_v_ninsts(sis);
        let stm = xa_air_blk_term(bst);
        let sta = if ((!stm.is_none()) && (xa_air_term_op(stm).to_string() == "jump")) {
            xa_air_term_args(stm)
        } else {
            None
        };
        let ja = if ((xa_list_len(sta) == 1) && al_eq(head(head(sta)), sym("blk-ref")) && (nth(1, head(sta)) == j)) {
            nth(2, head(sta))
        } else {
            None
        };
        let ja_ok = if pairp(ja) {
            if al_eq(xa_air_v_op_tag(head(ja)), sym("var")) {
                if (xa_air_v_op_arg1(head(ja)) == sb) {
                    if ex.is_none() {
                        tail(ja).is_none()
                    } else {
                        (
                            (xa_list_len(ja) == 2) &&
                            (al_eq(xa_air_v_op_tag(nth(1, ja)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, ja)) == 1))
                        )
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
        let st_len = if (al_truthy(&(ja_ok)) && (sni >= 2)) {
            xa_air_v_inst_at(sis, al_wrap((sni - 1)))
        } else {
            None
        };
        let la = (if st_len.is_none() { None } else { xa_air_inst_args(st_len) });
        let n1 = if ((!st_len.is_none()) &&
                xa_air_inst_dsts(st_len).is_none() &&
                (xa_air_inst_op(st_len).to_string() == "l.store") &&
                (xa_list_len(la) == 4) &&
                (xa_air_v_op_arg1(nth(0, la)) == "i64") &&
                al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, la)) == sb) &&
                al_eq(xa_air_v_op_tag(nth(2, la)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(2, la)) == 3) &&
                al_eq(xa_air_v_op_tag(nth(3, la)), sym("var"))) {
            xa_air_v_op_arg1(nth(3, la))
        } else {
            None
        };
        let si = (if n1.is_none() { -1 } else { (if ((!endr.is_none()) && (n1 == endr) && (uc.get(nr) == 2) && (uc.get(endr) == 2)) { al_wrap((sni - 2)) } else { (if ((sni >= 3) && (uc.get(nr) == 3) && (endr.is_none() || (uc.get(endr) == 1))) { {
            let ai = xa_air_v_inst_at(sis, al_wrap((sni - 2)));
            let aa = xa_air_inst_args(ai);
            if ((xa_be_wasm_gd_dst(ai) == n1) &&
                (uc.get(n1) == 1) &&
                (xa_air_inst_op(ai).to_string() == "l.add") &&
                (xa_list_len(aa) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, aa)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, aa)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, aa)) == k)) {
                al_wrap((sni - 3))
            } else {
                -1
            }
        } } else { -1 }) }) });
        let sty = (if (k == 1) { "i8" } else { (if (k == 2) { "i16" } else { (if (k == 4) { "i32" } else { "i64" }) }) });
        let st_v = (if (si >= 0) { xa_air_v_inst_at(sis, si) } else { None });
        let va = (if st_v.is_none() { None } else { xa_air_inst_args(st_v) });
        if ((!st_v.is_none()) &&
            xa_air_inst_dsts(st_v).is_none() &&
            (xa_air_inst_op(st_v).to_string() == "l.storex") &&
            (xa_list_len(va) == 6) &&
            (xa_air_v_op_arg1(nth(0, va)) == sty) &&
            al_eq(xa_air_v_op_tag(nth(1, va)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, va)) == sb) &&
            al_eq(xa_air_v_op_tag(nth(2, va)), sym("var")) &&
            (xa_air_v_op_arg1(nth(2, va)) == nr) &&
            al_eq(xa_air_v_op_tag(nth(3, va)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(3, va)) == 1) &&
            al_eq(xa_air_v_op_tag(nth(4, va)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(4, va)) == 19)) {
            let vop = nth(5, va);
            let xc = icm.get(xv);
            if (k == 8) {
                xa_be_wasm_dm_sbpush_raw_p(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm)
            } else if ((si == 0) && al_eq(xa_air_v_op_tag(vop), sym("imm-i")) && (!xc.is_none())) {
                let mask = (if (k == 1) { 255 } else { (if (k == 2) { 65535 } else { 4294967295 }) });
                ((xa_air_v_op_arg1(vop) & mask) == (xc & mask))
            } else if (si >= 1) {
                let ti = xa_air_v_inst_at(sis, al_wrap((si - 1)));
                let tr = xa_be_wasm_gd_dst(ti);
                let ta = xa_air_inst_args(ti);
                if al_truthy(&(tr)) {
                    if (uc.get(tr) == 1) {
                        if al_eq(xa_air_v_op_tag(vop), sym("var")) {
                            if (xa_air_v_op_arg1(vop) == tr) {
                                if (xa_air_inst_op(ti).to_string() == "l.trunc") {
                                    if (xa_list_len(ta) == 2) {
                                        if (xa_air_v_op_arg1(nth(0, ta)) == sty) {
                                            xa_be_wasm_dm_sbpush_raw_p(sis, al_wrap((si - 1)), nth(1, ta), xv, xc, uc, vbitsm, usarm, fixm)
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
            }
        } else {
            None
        }
    }
}

/// Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
// local
fn xa_be_wasm_dm_sbpush_own(bw: Val, bc_nm: Val, sb: Val, uc: Val, vbitsm: Val) -> Val {
    let wni = if (bw.is_none() ||
            pairp(xa_air_blk_params(bw)) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bw), "handler")))) {
        -1
    } else {
        xa_air_v_ninsts(xa_air_blk_insts(bw))
    };
    if ((!(wni == 3)) && (!(wni == 4))) {
        None
    } else {
        let wis = xa_air_blk_insts(bw);
        let o = al_wrap((wni - 3));
        let w0 = xa_air_v_inst_at(wis, 0);
        let wsub = xa_air_v_inst_at(wis, o);
        let wcall = xa_air_v_inst_at(wis, al_wrap((o + 1)));
        let wne = xa_air_v_inst_at(wis, al_wrap((o + 2)));
        let dsub = xa_be_wasm_gd_dst(wsub);
        let dcall = xa_be_wasm_gd_dst(wcall);
        let dne = xa_be_wasm_gd_dst(wne);
        let asub = xa_air_inst_args(wsub);
        let acall = xa_air_inst_args(wcall);
        let ane = xa_air_inst_args(wne);
        let wtm = xa_air_blk_term(bw);
        let wta = if ((!wtm.is_none()) && (xa_air_term_op(wtm).to_string() == "br")) {
            xa_air_term_args(wtm)
        } else {
            None
        };
        let vw_ok = if (wni == 4) {
            {
                let d0 = xa_be_wasm_gd_dst(w0);
                let a0 = xa_air_inst_args(w0);
                if al_truthy(&(d0)) {
                    (
                        (uc.get(d0) == 1) &&
                        (
                            (xa_air_inst_op(w0).to_string() == "l.val.bits") &&
                            (
                                (xa_list_len(a0) == 1) &&
                                (
                                    al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                                    (
                                        (xa_air_v_op_arg1(head(a0)) == sb) &&
                                        (al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) && (xa_air_v_op_arg1(nth(0, asub)) == d0))
                                    )
                                )
                            )
                        )
                    )
                } else {
                    None
                }
            }
        } else {
            (
                al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) &&
                (vbitsm.get(xa_air_v_op_arg1(nth(0, asub))) == sb)
            )
        };
        if (al_truthy(&(vw_ok)) &&
            al_truthy(&(dsub)) &&
            al_truthy(&(dcall)) &&
            al_truthy(&(dne)) &&
            (uc.get(dsub) == 1) &&
            (uc.get(dcall) == 1) &&
            (uc.get(dne) == 1) &&
            (xa_air_inst_op(wsub).to_string() == "l.sub") &&
            (xa_list_len(asub) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, asub)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, asub)) == 5) &&
            (xa_air_inst_op(wcall).to_string() == "call.rt") &&
            (xa_list_len(acall) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, acall)), sym("imm-sym")) &&
            ((xa_air_v_op_arg1(nth(0, acall))).to_string() == "rt_w1d_vec_writable") &&
            al_eq(xa_air_v_op_tag(nth(1, acall)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, acall)) == dsub) &&
            (xa_air_inst_op(wne).to_string() == "l.ne") &&
            (xa_list_len(ane) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, ane)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, ane)) == dcall) &&
            al_eq(xa_air_v_op_tag(nth(1, ane)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, ane)) == 0) &&
            (xa_list_len(wta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, wta)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, wta)) == dne) &&
            (nth(2, nth(1, wta))).is_none() &&
            (nth(1, nth(2, wta)) == bc_nm) &&
            (nth(2, nth(2, wta))).is_none()) {
            nth(1, nth(1, wta))
        } else {
            None
        }
    }
}

/// Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
fn xa_be_wasm_dm_sbpush_body(bw_nm: Val, bc_nm: Val, k: Val, sb: Val, xv: Val, j: Val, ex: Val, bmap: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    let jb = bmap.get(j);
    let jps = (if jb.is_none() { None } else { xa_air_blk_params(jb) });
    let jp_ok = if (!jb.is_none()) {
        if ex.is_none() {
            (xa_list_len(jps) == 1)
        } else {
            if (xa_list_len(jps) == 2) {
                (if (nth(1, nth(1, jps)) == "i64") { string_eq_at(head(nth(1, jps)), 0, "pwf_") } else { None })
            } else {
                None
            }
        }
    } else {
        None
    };
    let bcap_nm = if al_truthy(&(jp_ok)) {
        xa_be_wasm_dm_sbpush_own(bmap.get(bw_nm), bc_nm, sb, uc, vbitsm)
    } else {
        None
    };
    let bc = (if bcap_nm.is_none() { None } else { bmap.get(bcap_nm) });
    let cni = if (bc.is_none() ||
            pairp(xa_air_blk_params(bc)) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bc), "handler")))) {
        -1
    } else {
        xa_air_v_ninsts(xa_air_blk_insts(bc))
    };
    let want_cni = (if (k == 1) { 3 } else { 4 });
    if (!(cni == want_cni)) {
        None
    } else {
        let cis = xa_air_blk_insts(bc);
        let c0 = xa_air_v_inst_at(cis, 0);
        let c1 = xa_air_v_inst_at(cis, 1);
        let nr = xa_be_wasm_gd_dst(c0);
        let cap = xa_be_wasm_gd_dst(c1);
        let a0 = xa_air_inst_args(c0);
        let a1 = xa_air_inst_args(c1);
        let ctm = xa_air_blk_term(bc);
        let cta = if ((!ctm.is_none()) && (xa_air_term_op(ctm).to_string() == "br")) {
            xa_air_term_args(ctm)
        } else {
            None
        };
        let hdr_ok = if al_truthy(&(nr)) {
            if al_truthy(&(cap)) {
                (
                    (uc.get(cap) == 1) &&
                    (
                        (xa_air_inst_op(c0).to_string() == "l.load") &&
                        (
                            (xa_list_len(a0) == 3) &&
                            (
                                (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                    (
                                        (xa_air_v_op_arg1(nth(1, a0)) == sb) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(2, a0)) == 3) &&
                                                (
                                                    (xa_air_inst_op(c1).to_string() == "l.load") &&
                                                    (
                                                        (xa_list_len(a1) == 3) &&
                                                        (
                                                            (xa_air_v_op_arg1(nth(0, a1)) == "i64") &&
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(1, a1)) == sb) &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(2, a1)), sym("imm-i")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(2, a1)) == 11) &&
                                                                            (
                                                                                (xa_list_len(cta) == 3) &&
                                                                                (
                                                                                    al_eq(xa_air_v_op_tag(nth(0, cta)), sym("var")) &&
                                                                                    (
                                                                                        (nth(2, nth(1, cta))).is_none() &&
                                                                                        ((nth(1, nth(2, cta)) == bc_nm) && (nth(2, nth(2, cta))).is_none())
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
            } else {
                None
            }
        } else {
            None
        };
        let cap_res = (if (!al_truthy(&(hdr_ok))) { None } else { (if (k == 1) { {
            let c2 = xa_air_v_inst_at(cis, 2);
            let cc = xa_be_wasm_gd_dst(c2);
            let a2 = xa_air_inst_args(c2);
            if (al_truthy(&(cc)) &&
                (uc.get(cc) == 1) &&
                (xa_air_v_op_arg1(nth(0, cta)) == cc) &&
                (xa_air_inst_op(c2).to_string() == "l.ult") &&
                (xa_list_len(a2) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a2)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, a2)) == cap)) {
                cons(true, None)
            } else {
                None
            }
        } } else { {
            let c2 = xa_air_v_inst_at(cis, 2);
            let c3 = xa_air_v_inst_at(cis, 3);
            let endr = xa_be_wasm_gd_dst(c2);
            let cc = xa_be_wasm_gd_dst(c3);
            let a2 = xa_air_inst_args(c2);
            let a3 = xa_air_inst_args(c3);
            if (al_truthy(&(endr)) &&
                al_truthy(&(cc)) &&
                (uc.get(cc) == 1) &&
                (xa_air_v_op_arg1(nth(0, cta)) == cc) &&
                (xa_air_inst_op(c2).to_string() == "l.add") &&
                (xa_list_len(a2) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a2)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a2)) == k) &&
                (xa_air_inst_op(c3).to_string() == "l.ule") &&
                (xa_list_len(a3) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a3)) == endr) &&
                al_eq(xa_air_v_op_tag(nth(1, a3)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, a3)) == cap)) {
                cons(true, endr)
            } else {
                None
            }
        } }) });
        if ((!cap_res.is_none()) &&
            al_truthy(&(xa_be_wasm_dm_sbpush_store_p(bmap.get(nth(1, nth(1, cta))), sb, xv, nr, tail(cap_res), k, j, ex, uc, icm, vbitsm, usarm, fixm)))) {
            bcap_nm
        } else {
            None
        }
    }
}

/// True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
// local
fn xa_be_wasm_dm_sandbox_pair_p(i0: Val, i1: Val, cn: Val, uc: Val) -> Val {
    let sv = xa_be_wasm_gd_dst(i0);
    let cv = xa_be_wasm_gd_dst(i1);
    let a0 = xa_air_inst_args(i0);
    let a1 = xa_air_inst_args(i1);
    if al_truthy(&(sv)) {
        if al_truthy(&(cv)) {
            (
                (cv == cn) &&
                (
                    (uc.get(sv) == 1) &&
                    (
                        (uc.get(cv) == 1) &&
                        (
                            (xa_air_inst_op(i0).to_string() == "l.tc.load") &&
                            (
                                (xa_list_len(a0) == 2) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-sym")) &&
                                        (
                                            ((xa_air_v_op_arg1(nth(1, a0))).to_string() == "sandbox") &&
                                            (
                                                (xa_air_inst_op(i1).to_string() == "l.ne") &&
                                                (
                                                    (xa_list_len(a1) == 2) &&
                                                    (
                                                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                        (
                                                            (xa_air_v_op_arg1(nth(0, a1)) == sv) &&
                                                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == 2))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
// local
fn xa_be_wasm_dm_match_sbpush(insts: Val, ni: Val, cn: Val, t1: Val, f1: Val, bmap: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    let rtj = xa_be_wasm_dm_rt_jump(bmap.get(f1), uc);
    let k1 = (if rtj.is_none() { 0 } else { xa_be_wasm_dm_sbpush_width(nth(0, rtj)) });
    if ((ni >= 2) &&
        (k1 > 0) &&
        (xa_list_len(nth(1, rtj)) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj))), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) &&
        al_truthy(&(xa_be_wasm_dm_sandbox_pair_p(xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), cn, uc))) &&
        (!(xa_be_wasm_dm_sbpush_body(t1, f1, k1, xa_air_v_op_arg1(nth(0, nth(1, rtj))), xa_air_v_op_arg1(nth(1, nth(1, rtj))), nth(2, rtj), nth(3, rtj), bmap, uc, icm, vbitsm, usarm, fixm)).is_none())) {
        cons(2, rtj)
    } else if ((ni >= 1) &&
        al_truthy(&({
            let i0 = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
            let pv = xa_be_wasm_gd_dst(i0);
            let a0 = xa_air_inst_args(i0);
            let pwfb = bmap.get(t1);
            if al_truthy(&(pv)) {
                if (pv == cn) {
                    if (uc.get(pv) == 1) {
                        if (xa_air_inst_op(i0).to_string() == "l.eq") {
                            if (xa_list_len(a0) == 2) {
                                if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) {
                                    if al_truthy(&(string_eq_at(xa_air_v_op_arg1(nth(0, a0)), 0, "pwf_"))) {
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(1, a0)) == 0) &&
                                                (
                                                    (!pwfb.is_none()) &&
                                                    (
                                                        xa_air_blk_params(pwfb).is_none() &&
                                                        (
                                                            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(pwfb), "handler"))))) &&
                                                            (
                                                                (xa_air_v_ninsts(xa_air_blk_insts(pwfb)) == 2) &&
                                                                (
                                                                    (!xa_air_blk_term(pwfb).is_none()) &&
                                                                    (xa_air_term_op(xa_air_blk_term(pwfb)).to_string() == "br")
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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
        }))) {
        let pwfb = bmap.get(t1);
        let pta = xa_air_term_args(xa_air_blk_term(pwfb));
        let p0 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 0);
        let p1 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 1);
        let pcn = if ((xa_list_len(pta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, pta)), sym("var")) &&
                (nth(2, nth(1, pta))).is_none() &&
                (nth(2, nth(2, pta))).is_none()) {
            xa_air_v_op_arg1(nth(0, pta))
        } else {
            None
        };
        let rtj2 = (if pcn.is_none() { None } else { xa_be_wasm_dm_rt_jump(bmap.get(nth(1, nth(2, pta))), uc) });
        let k2 = (if rtj2.is_none() { 0 } else { xa_be_wasm_dm_sbpush_width(nth(0, rtj2)) });
        if ((k2 > 0) &&
            (xa_list_len(nth(1, rtj2)) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj2))), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj2))), sym("var")) &&
            al_truthy(&(xa_be_wasm_dm_sandbox_pair_p(p0, p1, pcn, uc))) &&
            (xa_be_wasm_dm_sbpush_body(nth(1, nth(1, pta)), nth(1, nth(2, pta)), k2, xa_air_v_op_arg1(nth(0, nth(1, rtj2))), xa_air_v_op_arg1(nth(1, nth(1, rtj2))), nth(2, rtj2), nth(3, rtj2), bmap, uc, icm, vbitsm, usarm, fixm) == f1)) {
            cons(1, rtj2)
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
// local
fn xa_be_wasm_dm_bounds_blk_p(bt: Val, v: Val, k: Val, j: Val, bmap: Val, uc: Val) -> Val {
    if (bt.is_none() ||
        pairp(xa_air_blk_params(bt)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(bt)) == 2))) {
        None
    } else {
        let bis = xa_air_blk_insts(bt);
        let b0 = xa_air_v_inst_at(bis, 0);
        let b1 = xa_air_v_inst_at(bis, 1);
        let lr = xa_be_wasm_gd_dst(b0);
        let bc = xa_be_wasm_gd_dst(b1);
        let a0 = xa_air_inst_args(b0);
        let a1 = xa_air_inst_args(b1);
        let op1 = xa_air_inst_op(b1).to_string();
        let cmp_ok = (
            (xa_list_len(a1) == 2) &&
            (
                (
                    ((op1 == "l.ult") || (op1 == "l.lt")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-i")) &&
                        (
                            (xa_air_v_op_arg1(nth(0, a1)) == k) &&
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) && (xa_air_v_op_arg1(nth(1, a1)) == lr))
                        )
                    )
                ) ||
                (
                    ((op1 == "l.ugt") || (op1 == "l.gt")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                        (
                            (xa_air_v_op_arg1(nth(0, a1)) == lr) &&
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == k))
                        )
                    )
                )
            )
        );
        let btm = xa_air_blk_term(bt);
        let bta = if ((!btm.is_none()) && (xa_air_term_op(btm).to_string() == "br")) {
            xa_air_term_args(btm)
        } else {
            None
        };
        let lj1 = if ((xa_list_len(bta) == 3) && (nth(2, nth(1, bta))).is_none() && (nth(2, nth(2, bta))).is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(nth(1, nth(1, bta))), uc)
        } else {
            None
        };
        let eb = (if lj1.is_none() { None } else { bmap.get(nth(1, nth(2, bta))) });
        if al_truthy(&(lr)) {
            if al_truthy(&(bc)) {
                if al_truthy(&(cmp_ok)) {
                    (
                        (uc.get(lr) == 1) &&
                        (
                            (uc.get(bc) == 1) &&
                            (
                                (xa_air_inst_op(b0).to_string() == "l.load") &&
                                (
                                    (xa_list_len(a0) == 3) &&
                                    (
                                        (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(1, a0)) == v) &&
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                                    (
                                                        (xa_air_v_op_arg1(nth(2, a0)) == 3) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, bta)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, bta)) == bc) &&
                                                                (
                                                                    (!lj1.is_none()) &&
                                                                    (
                                                                        (nth(0, lj1) == v) &&
                                                                        (
                                                                            (nth(1, lj1) == al_wrap((11 + al_wrap((8 * k))))) &&
                                                                            (
                                                                                (nth(2, lj1) == j) &&
                                                                                (
                                                                                    (!eb.is_none()) &&
                                                                                    (
                                                                                        xa_air_blk_params(eb).is_none() &&
                                                                                        (
                                                                                            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler"))))) &&
                                                                                            (
                                                                                                (xa_air_v_ninsts(xa_air_blk_insts(eb)) == 0) &&
                                                                                                (
                                                                                                    (!xa_air_blk_term(eb).is_none()) &&
                                                                                                    (
                                                                                                        (xa_air_term_op(xa_air_blk_term(eb)).to_string() == "trap") &&
                                                                                                        (
                                                                                                            (xa_list_len(xa_air_term_args(xa_air_blk_term(eb))) == 1) &&
                                                                                                            (xa_air_v_op_arg1(head(xa_air_term_args(xa_air_blk_term(eb)))).to_string() == "bounds")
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
                            )
                        )
                    )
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

/// Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
// local
fn xa_be_wasm_dm_raw_sub_chain(f1: Val, sv: Val, bc_nm: Val, bmap: Val, uc: Val) -> Val {
    let m120 = xa_be_wasm_dm_eq_br(bmap.get(f1), sv, 120, uc);
    if m120.is_none() {
        None
    } else {
        let braw_nm = nth(1, m120);
        let m152 = xa_be_wasm_dm_eq_br(bmap.get(nth(2, m120)), sv, 152, uc);
        if ((!m152.is_none()) && (nth(1, m152) == braw_nm) && (nth(2, m152) == bc_nm)) {
            braw_nm
        } else {
            None
        }
    }
}

/// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
fn xa_be_wasm_dm_match_tag5_vec(v: Val, bsub_nm: Val, bc_nm: Val, bmap: Val, uc: Val, icm: Val) -> Val {
    let rtj = xa_be_wasm_dm_rt_jump(bmap.get(bc_nm), uc);
    let rnm = (if rtj.is_none() { "" } else { nth(0, rtj) });
    let ra = (if rtj.is_none() { None } else { nth(1, rtj) });
    let j = (if rtj.is_none() { None } else { nth(2, rtj) });
    let bsub = bmap.get(bsub_nm);
    if (rtj.is_none() ||
        (!(nth(3, rtj)).is_none()) ||
        bsub.is_none() ||
        pairp(xa_air_blk_params(bsub)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bsub), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(bsub)) == 3)) ||
        xa_air_blk_term(bsub).is_none() ||
        (!(xa_air_term_op(xa_air_blk_term(bsub)).to_string() == "br")) ||
        (!pairp(ra)) ||
        (!(al_eq(xa_air_v_op_tag(head(ra)), sym("var")))) ||
        (!(xa_air_v_op_arg1(head(ra)) == v))) {
        None
    } else {
        let is = xa_air_blk_insts(bsub);
        let ta = xa_air_term_args(xa_air_blk_term(bsub));
        let i0 = xa_air_v_inst_at(is, 0);
        let i1 = xa_air_v_inst_at(is, 1);
        let i2 = xa_air_v_inst_at(is, 2);
        let hv = xa_be_wasm_gd_dst(i0);
        let sv = xa_be_wasm_gd_dst(i1);
        let c1 = xa_be_wasm_gd_dst(i2);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let a2 = xa_air_inst_args(i2);
        let ok_hdr = if al_truthy(&(hv)) {
            if al_truthy(&(sv)) {
                if al_truthy(&(c1)) {
                    (
                        (uc.get(c1) == 1) &&
                        (
                            (xa_air_inst_op(i0).to_string() == "l.load") &&
                            (
                                (xa_list_len(a0) == 3) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(nth(1, a0)) == v) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                                (
                                                    (xa_air_v_op_arg1(nth(2, a0)) == -5) &&
                                                    (
                                                        (xa_air_inst_op(i1).to_string() == "l.and") &&
                                                        (
                                                            (xa_list_len(a1) == 2) &&
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(0, a1)) == hv) &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(1, a1)) == 248) &&
                                                                            (
                                                                                (xa_air_inst_op(i2).to_string() == "l.eq") &&
                                                                                (
                                                                                    (xa_list_len(a2) == 2) &&
                                                                                    (
                                                                                        al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                                                                                        (
                                                                                            (xa_air_v_op_arg1(nth(0, a2)) == sv) &&
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                                                                                                (
                                                                                                    (xa_air_v_op_arg1(nth(1, a2)) == 104) &&
                                                                                                    (
                                                                                                        (xa_list_len(ta) == 3) &&
                                                                                                        (
                                                                                                            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                                                                            (
                                                                                                                (xa_air_v_op_arg1(nth(0, ta)) == c1) &&
                                                                                                                ((nth(2, nth(1, ta))).is_none() && (nth(2, nth(2, ta))).is_none())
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
                                )
                            )
                        )
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let t1 = (if al_truthy(&(ok_hdr)) { nth(1, nth(1, ta)) } else { None });
        let f1 = (if al_truthy(&(ok_hdr)) { nth(1, nth(2, ta)) } else { None });
        if (!al_truthy(&(ok_hdr))) {
            None
        } else if ((rnm == "rt_b_vec_len") && (xa_list_len(ra) == 1) && (uc.get(hv) == 2) && (uc.get(sv) == 3)) {
            let braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
            if ((!braw_nm.is_none()) &&
                al_truthy(&(xa_be_wasm_dm_veclen_arms_p(bmap.get(t1), bmap.get(braw_nm), v, hv, j, uc)))) {
                rtj
            } else {
                None
            }
        } else if ((rnm == "rt_b_vec_ref") &&
            (xa_list_len(ra) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, ra)), sym("var"))) {
            let k0 = icm.get(xa_air_v_op_arg1(nth(1, ra)));
            let k = (if ((!k0.is_none()) && (k0 >= 0)) { k0 } else { None });
            let bt = bmap.get(t1);
            let lj0 = (if k.is_none() { None } else { xa_be_wasm_dm_load_jump(bt, uc) });
            let t_ok = if (!k.is_none()) {
                if ((!lj0.is_none()) &&
                        (nth(0, lj0) == v) &&
                        (nth(1, lj0) == al_wrap((11 + al_wrap((8 * k))))) &&
                        (nth(2, lj0) == j)) {
                    true
                } else {
                    xa_be_wasm_dm_bounds_blk_p(bt, v, k, j, bmap, uc)
                }
            } else {
                None
            };
            if (!al_truthy(&(t_ok))) {
                None
            } else if ((f1 == bc_nm) && (uc.get(hv) == 1) && (uc.get(sv) == 1)) {
                if (k == 1) {
                    vec!["rt_wasm_vref1", vec![head(ra)], j, None]
                } else {
                    rtj
                }
            } else if ((k == 0) && (uc.get(hv) == 1) && (uc.get(sv) == 3)) {
                let braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
                let ljr = (if braw_nm.is_none() { None } else { xa_be_wasm_dm_load_jump(bmap.get(braw_nm), uc) });
                if ((!ljr.is_none()) && (nth(0, ljr) == v) && (nth(1, ljr) == 3) && (nth(2, ljr) == j)) {
                    rtj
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

/// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
fn xa_be_wasm_dm_mk_blk(b: Val, p0: Val, rv: Val, rnm: Val, args: Val, j: Val, ex: Val, tsrc: Val) -> Val {
    let p1 = cons(
        xa_air_mk_inst(
            vec![vec![rv, "val"]],
            "call.rt",
            cons(vec![sym("imm-sym"), rnm], args),
            None,
            tsrc,
            None
        ),
        p0
    );
    xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_list_to_vec(reverse(p1)),
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), j, cons(vec![sym("var"), rv], ex)]], tsrc, None),
        xa_air_blk_attrs(b)
    )
}

/// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
fn xa_be_wasm_dm_pass1(blks: Val, bi: Val, nb: Val, bmap: Val, uc: Val, icm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(insts);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let br_ok = (
            (xa_list_len(ta) == 3) &&
            (
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                ((nth(2, nth(1, ta))).is_none() && (nth(2, nth(2, ta))).is_none())
            )
        );
        let cn = (if al_truthy(&(br_ok)) { xa_air_v_op_arg1(nth(0, ta)) } else { None });
        let t1 = (if al_truthy(&(br_ok)) { nth(1, nth(1, ta)) } else { None });
        let f1 = (if al_truthy(&(br_ok)) { nth(1, nth(2, ta)) } else { None });
        let tsrc = (if tm.is_none() { None } else { xa_air_term_src(tm) });
        let sbm = if al_truthy(&(br_ok)) {
            xa_be_wasm_dm_match_sbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm)
        } else {
            None
        };
        let tt = (if (al_truthy(&(br_ok)) && sbm.is_none()) { xa_be_wasm_gd_tag_tail(insts, ni) } else { None });
        let t5m = if ((!tt.is_none()) && (nth(3, tt) == cn) && (nth(4, tt) == 5)) {
            xa_be_wasm_dm_match_tag5_vec(nth(0, tt), t1, f1, bmap, uc, icm)
        } else {
            None
        };
        let lj1 = if (al_truthy(&(br_ok)) && sbm.is_none() && t5m.is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(t1), uc)
        } else {
            None
        };
        let rtj = (if (!lj1.is_none()) { xa_be_wasm_dm_rt_jump(bmap.get(f1), uc) } else { None });
        let lj2 = if ((!lj1.is_none()) && rtj.is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(f1), uc)
        } else {
            None
        };
        let rv = concat("__wdm_", nid.to_string());
        if (!sbm.is_none()) {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - nth(0, sbm))), None), rv, nth(1, sbm), nth(2, sbm), nth(3, sbm), nth(4, sbm), tsrc),
                acc
            ))
        } else if (!t5m.is_none()) {
            let p0 = xa_be_wasm_gd_keep_tail(
                insts,
                ni,
                nth(1, tt),
                nth(2, tt),
                nth(3, tt),
                uc,
                xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None)
            );
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), al_wrap((nid + 1)), cons(xa_be_wasm_dm_mk_blk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), None, tsrc), acc))
        } else if ((!lj1.is_none()) &&
            (!rtj.is_none()) &&
            (nth(3, rtj)).is_none() &&
            (s104m.get(cn) == nth(0, lj1)) &&
            (nth(0, rtj) == "rt_b_vec_ref") &&
            (xa_list_len(nth(1, rtj)) == 2) &&
            al_eq(xa_air_v_op_tag(head(nth(1, rtj))), sym("var")) &&
            (xa_air_v_op_arg1(head(nth(1, rtj))) == nth(0, lj1)) &&
            (nth(2, rtj) == nth(2, lj1)) &&
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) &&
            al_truthy(&({
                let k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))));
                ((!k.is_none()) && ((k >= 1) && (nth(1, lj1) == al_wrap((11 + al_wrap((8 * k)))))))
            }))) {
            let k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))));
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, (if (k == 1) { "rt_wasm_vref1" } else { "rt_b_vec_ref" }), (if (k == 1) { vec![head(nth(1, rtj))] } else { nth(1, rtj) }), nth(2, lj1), None, tsrc),
                acc
            ))
        } else if ((!lj1.is_none()) &&
            (!lj2.is_none()) &&
            (nth(0, lj1) == s104m.get(cn)) &&
            (nth(0, lj2) == nth(0, lj1)) &&
            (nth(2, lj1) == nth(2, lj2)) &&
            (nth(1, lj1) == 11) &&
            (nth(1, lj2) == 3)) {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, "rt_wasm_vref0", vec![vec![sym("var"), nth(0, lj1)]], nth(2, lj1), None, tsrc),
                acc
            ))
        } else {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, vt, nid, cons(b, acc))
        }
    }
}

/// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
// local
fn xa_be_wasm_dm_pass2(blks: Val, bi: Val, nb: Val, bmap: Val, uc: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(insts);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let hit = if ((ni >= 3) &&
                (xa_list_len(ta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                (nth(2, nth(1, ta))).is_none() &&
                (nth(2, nth(2, ta))).is_none()) {
            {
                let i0 = xa_air_v_inst_at(insts, al_wrap((ni - 3)));
                let i1 = xa_air_v_inst_at(insts, al_wrap((ni - 2)));
                let i2 = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
                let hv = xa_be_wasm_gd_dst(i0);
                let sv = xa_be_wasm_gd_dst(i1);
                let c1 = xa_be_wasm_gd_dst(i2);
                let a0 = xa_air_inst_args(i0);
                let a1 = xa_air_inst_args(i1);
                let a2 = xa_air_inst_args(i2);
                let b104 = bmap.get(nth(1, nth(1, ta)));
                let braw = bmap.get(nth(1, nth(2, ta)));
                let j = if ((!b104.is_none()) &&
                        (!xa_air_blk_term(b104).is_none()) &&
                        (xa_air_term_op(xa_air_blk_term(b104)).to_string() == "jump")) {
                    nth(1, head(xa_air_term_args(xa_air_blk_term(b104))))
                } else {
                    None
                };
                if (al_truthy(&(hv)) &&
                    al_truthy(&(sv)) &&
                    al_truthy(&(c1)) &&
                    al_truthy(&(j)) &&
                    (xa_air_v_op_arg1(nth(0, ta)) == c1) &&
                    (uc.get(hv) == 2) &&
                    (uc.get(sv) == 1) &&
                    (uc.get(c1) == 1) &&
                    (xa_air_inst_op(i0).to_string() == "l.load") &&
                    (xa_list_len(a0) == 3) &&
                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(2, a0)) == -5) &&
                    (xa_air_inst_op(i1).to_string() == "l.and") &&
                    (xa_list_len(a1) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                    (xa_air_v_op_arg1(nth(0, a1)) == hv) &&
                    al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(1, a1)) == 248) &&
                    (xa_air_inst_op(i2).to_string() == "l.eq") &&
                    (xa_list_len(a2) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                    (xa_air_v_op_arg1(nth(0, a2)) == sv) &&
                    al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(1, a2)) == 104) &&
                    al_truthy(&(xa_be_wasm_dm_veclen_arms_p(b104, braw, xa_air_v_op_arg1(nth(1, a0)), hv, j, uc)))) {
                    cons(xa_air_v_op_arg1(nth(1, a0)), j)
                } else {
                    None
                }
            }
        } else {
            None
        };
        if (!hit.is_none()) {
            let rv = concat("__wdm_", nid.to_string());
            xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, map_put(vt, rv, vec![rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None), rv, "rt_b_vec_len", vec![vec![sym("var"), head(hit)]], tail(hit), None, xa_air_term_src(tm)),
                acc
            ))
        } else {
            xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, vt, nid, cons(b, acc))
        }
    }
}

/// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
pub fn xa_be_wasm_diet_diamonds_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let blks0 = xa_air_fn_blocks(fn_);
        let nb = xa_air_v_nblks(blks0);
        xa_be_wasm_diet_diamonds_fns(tail(fns), cons(
            if (nb <= 1) {
                fn_
            } else {
                {
                    let sc0 = xa_be_wasm_gd_scan_blks(blks0, 0, nb, HashMap::new(), HashMap::new());
                    let dm0 = xa_be_wasm_dm_scan_blks(blks0, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
                    let vt0 = {
                        let v = xa_air_fn_valtbl(fn_);
                        if v.is_none() {
                            HashMap::new()
                        } else {
                            v
                        }
                    };
                    let r1 = xa_be_wasm_dm_pass1(blks0, 0, nb, head(sc0), tail(sc0), nth(0, dm0), nth(3, dm0), nth(4, dm0), nth(5, dm0), nth(6, dm0), vt0, 0, None);
                    let sc1 = xa_be_wasm_gd_scan_blks(nth(0, r1), 0, nb, HashMap::new(), HashMap::new());
                    let r2 = xa_be_wasm_dm_pass2(nth(0, r1), 0, nb, head(sc1), tail(sc1), nth(1, r1), nth(2, r1), None);
                    xa_air_mk_fn(
                        xa_air_fn_name(fn_),
                        xa_air_fn_params(fn_),
                        xa_air_fn_rets(fn_),
                        xa_air_fn_effects(fn_),
                        xa_air_fn_caps(fn_),
                        nth(0, r2),
                        nth(1, r2),
                        xa_air_fn_valord(fn_),
                        xa_air_fn_blkidx(fn_),
                        xa_air_fn_attrs(fn_)
                    )
                }
            },
            acc
        ))
    }
}

/// AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
// local
fn xa_be_wasm_diet_neg_fixture_a() -> Val {
    vec![
        sym("air-module"),
        sym("wasmdietnega"),
        vec![
            sym("func"),
            sym("neg_stricter_bounds"),
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")]],
                vec![sym("="), vec![sym("c1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                vec![sym("="), vec![sym("w"), sym("i64")], vec![sym("l.val.bits"), sym("v")]],
                vec![sym("="), vec![sym("tg"), sym("i64")], vec![sym("l.and"), sym("w"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("is5"), sym("b1")], vec![sym("l.eq"), sym("tg"), vec![sym("i"), 5]]],
                vec![sym("br"), sym("is5"), sym("bsub"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bsub"),
                None,
                vec![
                    sym("="),
                    vec![sym("h"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("s"), sym("i64")], vec![sym("l.and"), sym("h"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("i104"), sym("b1")], vec![sym("l.eq"), sym("s"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("i104"), sym("bt"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                None,
                vec![
                    sym("="),
                    vec![sym("ln"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("ok"), sym("b1")], vec![sym("l.ult"), vec![sym("i"), 2], sym("ln")]],
                vec![sym("br"), sym("ok"), sym("bld"), sym("btr")]
            ],
            vec![
                sym("block"),
                sym("bld"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("v"), vec![sym("i"), 19]]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![sym("block"), sym("btr"), None, vec![sym("trap"), vec![sym("sym"), sym("bounds")]]],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r2"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                vec![sym("jump"), sym("bj"), sym("r2")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_k1_unrel"),
            vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
                vec![sym("="), vec![sym("c1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                vec![sym("br"), sym("p"), sym("bld"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bld"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("v"), vec![sym("i"), 19]]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r2"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                vec![sym("jump"), sym("bj"), sym("r2")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_veclen_2arg"),
            vec![vec![sym("v"), sym("val")], vec![sym("ex"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("effects"), sym("read")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("ex"), sym("i64")]],
                vec![
                    sym("="),
                    vec![sym("h"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("s"), sym("i64")], vec![sym("l.and"), sym("h"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("i104"), sym("b1")], vec![sym("l.eq"), sym("s"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("i104"), sym("b104"), sym("braw")]
            ],
            vec![
                sym("block"),
                sym("b104"),
                None,
                vec![
                    sym("="),
                    vec![sym("d0"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("d1"), sym("i64")], vec![sym("l.shl"), sym("d0"), vec![sym("i"), 3]]],
                vec![sym("="), vec![sym("d2"), sym("val")], vec![sym("l.fix.word"), sym("d1")]],
                vec![sym("jump"), sym("bj"), sym("d2"), sym("ex")]
            ],
            vec![
                sym("block"),
                sym("braw"),
                None,
                vec![sym("="), vec![sym("e0"), sym("i64")], vec![sym("l.shr"), sym("h"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e1"), sym("i64")], vec![sym("l.sub"), sym("e0"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e2"), sym("val")], vec![sym("l.fix.word"), sym("e1")]],
                vec![sym("jump"), sym("bj"), sym("e2"), sym("ex")]
            ],
            vec![
                sym("block"),
                sym("bj"),
                vec![vec![sym("res"), sym("val")], vec![sym("y"), sym("i64")]],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_sb_extra"),
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                vec![
                    sym("="),
                    vec![sym("s0"), sym("i64")],
                    vec![sym("l.tc.load"), vec![sym("type"), sym("i64")], vec![sym("sym"), sym("sandbox")]]
                ],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ne"), sym("s0"), vec![sym("i"), 2]]],
                vec![sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bw"),
                None,
                vec![sym("="), vec![sym("vw"), sym("i64")], vec![sym("l.val.bits"), sym("sb")]],
                vec![sym("="), vec![sym("ob"), sym("i64")], vec![sym("l.sub"), sym("vw"), vec![sym("i"), 5]]],
                vec![
                    sym("="),
                    vec![sym("ow"), sym("i64")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                vec![sym("="), vec![sym("cw"), sym("b1")], vec![sym("l.ne"), sym("ow"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bcap"),
                None,
                vec![
                    sym("="),
                    vec![sym("nr"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3]]
                ],
                vec![
                    sym("="),
                    vec![sym("cp"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("cc"), sym("b1")], vec![sym("l.ult"), sym("nr"), sym("cp")]],
                vec![sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bst"),
                None,
                vec![
                    sym("="),
                    vec![sym("b8"), sym("i8")],
                    vec![sym("l.trunc"), vec![sym("type"), sym("i8")], vec![sym("i"), 99]]
                ],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    vec![sym("i"), 1],
                    vec![sym("i"), 19],
                    sym("b8")
                ],
                vec![sym("="), vec![sym("n1"), sym("i64")], vec![sym("l.add"), sym("nr"), vec![sym("i"), 1]]],
                vec![sym("l.store"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3], sym("n1")],
                vec![sym("jump"), sym("bj"), sym("sb")]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_sb_nonpwf"),
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                vec![
                    sym("="),
                    vec![sym("s0"), sym("i64")],
                    vec![sym("l.tc.load"), vec![sym("type"), sym("i64")], vec![sym("sym"), sym("sandbox")]]
                ],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ne"), sym("s0"), vec![sym("i"), 2]]],
                vec![sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bw"),
                None,
                vec![sym("="), vec![sym("vw"), sym("i64")], vec![sym("l.val.bits"), sym("sb")]],
                vec![sym("="), vec![sym("ob"), sym("i64")], vec![sym("l.sub"), sym("vw"), vec![sym("i"), 5]]],
                vec![
                    sym("="),
                    vec![sym("ow"), sym("i64")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                vec![sym("="), vec![sym("cw"), sym("b1")], vec![sym("l.ne"), sym("ow"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bcap"),
                None,
                vec![
                    sym("="),
                    vec![sym("nr"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3]]
                ],
                vec![
                    sym("="),
                    vec![sym("cp"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("cc"), sym("b1")], vec![sym("l.ult"), sym("nr"), sym("cp")]],
                vec![sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bst"),
                None,
                vec![sym("="), vec![sym("xw"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                vec![sym("="), vec![sym("rv"), sym("i64")], vec![sym("l.sar"), sym("xw"), vec![sym("i"), 3]]],
                vec![
                    sym("="),
                    vec![sym("b8"), sym("i8")],
                    vec![sym("l.trunc"), vec![sym("type"), sym("i8")], sym("rv")]
                ],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    vec![sym("i"), 1],
                    vec![sym("i"), 19],
                    sym("b8")
                ],
                vec![sym("="), vec![sym("n1"), sym("i64")], vec![sym("l.add"), sym("nr"), vec![sym("i"), 1]]],
                vec![sym("l.store"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3], sym("n1")],
                vec![sym("jump"), sym("bj"), sym("sb"), vec![sym("i"), 42]]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                vec![sym("jump"), sym("bj"), sym("r"), vec![sym("i"), 0]]
            ],
            vec![
                sym("block"),
                sym("bj"),
                vec![vec![sym("res"), sym("val")], vec![sym("liveflag"), sym("i64")]],
                vec![sym("ret"), sym("res")]
            ]
        ]
    ]
}

/// AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
// local
fn xa_be_wasm_diet_neg_fixture_b() -> Val {
    vec![
        sym("air-module"),
        sym("wasmdietnegb"),
        vec![sym("data"), sym("str_rt"), sym("string"), "Runtime type error"],
        vec![sym("data"), sym("str_ma"), sym("string"), "corrupted ADT arity"],
        vec![sym("data"), sym("str_mf"), sym("string"), "Match failure"],
        vec![
            sym("func"),
            sym("neg_match2_esc"),
            vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
                vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.val.bits"), sym("vl")]],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ge"), sym("lb"), vec![sym("i"), 8]]],
                vec![sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("brt"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_wasm_vref0")], sym("v")]
                ],
                vec![sym("jump"), sym("bt"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                vec![vec![sym("tp"), sym("val")]],
                vec![sym("="), vec![sym("eb"), sym("i64")], vec![sym("l.val.bits"), sym("tp")]],
                vec![sym("="), vec![sym("ce0"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            vec![
                sym("block"),
                sym("ch0"),
                None,
                vec![sym("="), vec![sym("ci0"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            vec![
                sym("block"),
                sym("cx1"),
                None,
                vec![sym("="), vec![sym("xi1"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 88]]],
                vec![sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("ch1"),
                None,
                vec![sym("="), vec![sym("ci1"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            vec![sym("block"), sym("a0"), None, vec![sym("ret"), sym("tp")]],
            vec![sym("block"), sym("a1"), None, vec![sym("ret"), sym("v")]],
            vec![
                sym("block"),
                sym("bma"),
                None,
                vec![sym("="), vec![sym("em"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_ma")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("em")]
            ],
            vec![
                sym("block"),
                sym("bmf"),
                None,
                vec![sym("="), vec![sym("ef"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_mf")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("ef")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_adt_inv"),
            vec![vec![sym("a"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("a"), sym("val")]],
                vec![sym("="), vec![sym("l0"), sym("i64")], vec![sym("l.val.bits"), sym("a")]],
                vec![sym("="), vec![sym("l1"), sym("i64")], vec![sym("l.and"), sym("l0"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("l2"), sym("b1")], vec![sym("l.eq"), sym("l1"), vec![sym("i"), 5]]],
                vec![sym("br"), sym("l2"), sym("lb0"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb0"),
                None,
                vec![
                    sym("="),
                    vec![sym("l3"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("a"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("l4"), sym("i64")], vec![sym("l.and"), sym("l3"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("l5"), sym("b1")], vec![sym("l.eq"), sym("l4"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("l5"), sym("and2"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and2"),
                None,
                vec![
                    sym("="),
                    vec![sym("l8"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("a"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("c8"), sym("b1")], vec![sym("l.ge"), sym("l8"), vec![sym("i"), 1]]],
                vec![sym("br"), sym("c8"), sym("and4"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and4"),
                None,
                vec![
                    sym("="),
                    vec![sym("v10"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("a"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("l11"), sym("i64")], vec![sym("l.val.bits"), sym("v10")]],
                vec![sym("="), vec![sym("l12"), sym("i64")], vec![sym("l.and"), sym("l11"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("c11"), sym("b1")], vec![sym("l.eq"), sym("l12"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("c11"), sym("and6"), sym("lb3")]
            ],
            vec![
                sym("block"),
                sym("and6"),
                None,
                vec![sym("="), vec![sym("c14"), sym("b1")], vec![sym("l.ge"), sym("l11"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("c14"), sym("and7"), vec![sym("lb4"), sym("c11")]]
            ],
            vec![
                sym("block"),
                sym("and7"),
                None,
                vec![sym("="), vec![sym("c16"), sym("b1")], vec![sym("l.lt"), sym("l11"), vec![sym("i"), 96]]],
                vec![sym("br"), sym("c16"), sym("ok"), vec![sym("lb4"), sym("c11")]]
            ],
            vec![
                sym("block"),
                sym("lb3"),
                None,
                vec![sym("="), vec![sym("l18"), sym("b1")], vec![sym("l.eq"), sym("l12"), vec![sym("i"), 6]]],
                vec![sym("br"), sym("l18"), sym("and8"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb4"),
                vec![vec![sym("l19"), sym("b1")]],
                vec![sym("br"), sym("l19"), sym("and8"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and8"),
                None,
                vec![sym("="), vec![sym("v19"), sym("val")], vec![sym("h.const"), vec![sym("i"), 10]]],
                vec![sym("br"), sym("c11"), sym("lb5"), sym("lb6")]
            ],
            vec![
                sym("block"),
                sym("lb5"),
                None,
                vec![sym("="), vec![sym("l26"), sym("b1")], vec![sym("l.ge"), sym("l11"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("l26"), sym("and9"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb6"),
                None,
                vec![
                    sym("="),
                    vec![sym("l27"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_ge")], sym("v10"), sym("v19")]
                ],
                vec![sym("="), vec![sym("l28"), sym("i64")], vec![sym("l.val.bits"), sym("l27")]],
                vec![sym("="), vec![sym("l29"), sym("b1")], vec![sym("l.ne"), sym("l28"), vec![sym("i"), 7]]],
                vec![sym("br"), sym("l29"), sym("and9"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and9"),
                None,
                vec![sym("="), vec![sym("v21"), sym("val")], vec![sym("h.const"), vec![sym("i"), 12]]],
                vec![sym("="), vec![sym("l30"), sym("i64")], vec![sym("l.val.bits"), sym("v10")]],
                vec![sym("="), vec![sym("l31"), sym("i64")], vec![sym("l.and"), sym("l30"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("l32"), sym("b1")], vec![sym("l.eq"), sym("l31"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("l32"), sym("lb8"), sym("lb9")]
            ],
            vec![
                sym("block"),
                sym("lb8"),
                None,
                vec![sym("="), vec![sym("l33"), sym("b1")], vec![sym("l.lt"), sym("l30"), vec![sym("i"), 96]]],
                vec![sym("br"), sym("l33"), sym("ok"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb9"),
                None,
                vec![
                    sym("="),
                    vec![sym("l34"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_lt")], sym("v10"), sym("v21")]
                ],
                vec![sym("="), vec![sym("l35"), sym("i64")], vec![sym("l.val.bits"), sym("l34")]],
                vec![sym("="), vec![sym("l36"), sym("b1")], vec![sym("l.eq"), sym("l35"), vec![sym("i"), 7]]],
                vec![sym("br"), sym("l36"), sym("ok"), sym("els1")]
            ],
            vec![sym("block"), sym("ok"), None, vec![sym("ret"), sym("a")]],
            vec![
                sym("block"),
                sym("els1"),
                None,
                vec![sym("="), vec![sym("er"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_rt")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("er")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_constret_coll"),
            vec![vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("b1")]],
                vec![sym("br"), sym("p"), sym("b0"), sym("b1")]
            ],
            vec![
                sym("block"),
                sym("b0"),
                None,
                vec![sym("="), vec![sym("x0"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("a,s:b")]]],
                vec![sym("="), vec![sym("x1"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("c")]]],
                vec![
                    sym("="),
                    vec![sym("r0"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_alloc_vec2_wasm")], sym("x0"), sym("x1")]
                ],
                vec![sym("ret"), sym("r0")]
            ],
            vec![
                sym("block"),
                sym("b1"),
                None,
                vec![sym("="), vec![sym("y0"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("a")]]],
                vec![sym("="), vec![sym("y1"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("b,s:c")]]],
                vec![
                    sym("="),
                    vec![sym("r1"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_alloc_vec2_wasm")], sym("y0"), sym("y1")]
                ],
                vec![sym("ret"), sym("r1")]
            ]
        ],
        vec![
            sym("func"),
            sym("pos_constret_same"),
            vec![vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("effects")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("b1")]],
                vec![sym("br"), sym("p"), sym("b0"), sym("b1")]
            ],
            vec![
                sym("block"),
                sym("b0"),
                None,
                vec![sym("="), vec![sym("x0"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                vec![sym("ret"), sym("x0")]
            ],
            vec![
                sym("block"),
                sym("b1"),
                None,
                vec![sym("="), vec![sym("x1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                vec![sym("ret"), sym("x1")]
            ]
        ],
        vec![
            sym("func"),
            sym("pos_match2_ok"),
            vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
                vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.val.bits"), sym("vl")]],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ge"), sym("lb"), vec![sym("i"), 8]]],
                vec![sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("brt"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_wasm_vref0")], sym("v")]
                ],
                vec![sym("jump"), sym("bt"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                vec![vec![sym("tp"), sym("val")]],
                vec![sym("="), vec![sym("eb"), sym("i64")], vec![sym("l.val.bits"), sym("tp")]],
                vec![sym("="), vec![sym("ce0"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            vec![
                sym("block"),
                sym("ch0"),
                None,
                vec![sym("="), vec![sym("ci0"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            vec![
                sym("block"),
                sym("cx1"),
                None,
                vec![sym("="), vec![sym("xi1"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 88]]],
                vec![sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("ch1"),
                None,
                vec![sym("="), vec![sym("ci1"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            vec![sym("block"), sym("a0"), None, vec![sym("ret"), sym("v")]],
            vec![sym("block"), sym("a1"), None, vec![sym("ret"), sym("vl")]],
            vec![
                sym("block"),
                sym("bma"),
                None,
                vec![sym("="), vec![sym("em"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_ma")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("em")]
            ],
            vec![
                sym("block"),
                sym("bmf"),
                None,
                vec![sym("="), vec![sym("ef"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_mf")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("ef")]
            ]
        ]
    ]
}

/// Return true iff AIR function `fn` contains a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_fn_calls_p(fn_: Val, callee: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    xa_be_wasm_diet_blks_call_p(blks, 0, nb, callee)
}

/// Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_blks_call_p(blks: Val, bi: Val, nb: Val, callee: Val) -> Val {
    if (bi >= nb) {
        None
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let ni = xa_air_v_ninsts(is);
        if al_truthy(&(xa_be_wasm_diet_insts_call_p(is, 0, ni, callee))) {
            true
        } else {
            xa_be_wasm_diet_blks_call_p(blks, al_wrap((bi + 1)), nb, callee)
        }
    }
}

/// Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_insts_call_p(insts: Val, i: Val, ni: Val, callee: Val) -> Val {
    if (i >= ni) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let a = xa_air_inst_args(ins);
        if ((xa_air_inst_op(ins).to_string() == "call.rt") &&
            pairp(a) &&
            al_eq(xa_air_v_op_tag(head(a)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(a)).to_string() == callee)) {
            true
        } else {
            xa_be_wasm_diet_insts_call_p(insts, al_wrap((i + 1)), ni, callee)
        }
    }
}

/// Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
// local
fn xa_be_wasm_diet_norm_ustr_blks(blks: Val, bi: Val, nb: Val, acc: Val) -> Val {
    if (bi >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "trap")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ntm = if ((xa_list_len(ta) == 2) && (xa_air_v_op_arg1(head(ta)).to_string() == "user_str")) {
            xa_air_mk_term(
                "trap",
                vec![vec![sym("imm-sym"), "user"], nth(1, ta)],
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        } else {
            tm
        };
        xa_be_wasm_diet_norm_ustr_blks(blks, al_wrap((bi + 1)), nb, cons(
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_blk_insts(b),
                ntm,
                xa_air_blk_attrs(b)
            ),
            acc
        ))
    }
}

/// Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
// local
fn xa_be_wasm_diet_norm_ustr_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let bs = xa_air_fn_blocks(fn_);
        xa_be_wasm_diet_norm_ustr_fns(tail(fns), cons(
            xa_air_mk_fn(
                xa_air_fn_name(fn_),
                xa_air_fn_params(fn_),
                xa_air_fn_rets(fn_),
                xa_air_fn_effects(fn_),
                xa_air_fn_caps(fn_),
                xa_be_wasm_diet_norm_ustr_blks(bs, 0, xa_air_v_nblks(bs), None),
                xa_air_fn_valtbl(fn_),
                xa_air_fn_valord(fn_),
                xa_air_fn_blkidx(fn_),
                xa_air_fn_attrs(fn_)
            ),
            acc
        ))
    }
}

/// Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
// local
fn xa_be_wasm_diet_verify_post(m: Val) -> Val {
    let m1 = xa_air_mk_mod(
        xa_air_mod_name(m),
        xa_air_mod_data(m),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(m), None),
        xa_air_mod_attrs(m)
    );
    let chk = xa_air_verify_mod_opts(m1, true);
    if al_truthy(&(head(chk))) {
        true
    } else {
        panic!("{}", concat("post-diet AIR verify failed: ", xa_air_drv_join_errs(nth(1, chk), "")));
    }
}

/// CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
/// counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
// !caps: (!io !try)
pub fn xa_be_wasm_diet_neg_selftest_cli() -> Val {
    let pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a());
    let ma = (if al_truthy(&(xa_air_err_p(pa))) { panic!("{}", tail(pa)) } else { tail(pa) });
    let ca = xa_air_verify_mod_opts(ma, true);
    let _a0 = (if al_truthy(&(head(ca))) { true } else { panic!("{}", xa_air_drv_join_errs(nth(1, ca), "")) });
    let pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b());
    let mb0 = (if al_truthy(&(xa_air_err_p(pb))) { panic!("{}", tail(pb)) } else { tail(pb) });
    let cb = xa_air_verify_mod_opts(mb0, true);
    let _b0 = (if al_truthy(&(head(cb))) { true } else { panic!("{}", xa_air_drv_join_errs(nth(1, cb), "")) });
    let dmb = xa_air_build_data_map_loop(xa_air_mod_data(mb0), HashMap::new());
    let mb = xa_be_wasm_spec_print_mod(mb0, dmb);
    let td_cmp = vec![None, None, None, None, None, None, None, None, map_put(HashMap::new(), "compact", true)];
    let td_dbg = vec![
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        map_put(map_put(HashMap::new(), "compact", true), "dbg", true)
    ];
    let oa = xa_be_wasm_spec_f64_mod(ma, None, td_cmp);
    let ob = xa_be_wasm_spec_f64_mod(mb, None, td_cmp);
    let obd = xa_be_wasm_spec_f64_mod(mb, None, td_dbg);
    let _v1 = xa_be_wasm_diet_verify_post(oa);
    let _v2 = xa_be_wasm_diet_verify_post(ob);
    let _v3 = xa_be_wasm_diet_verify_post(obd);
    let fa = xa_air_mod_funcs(oa);
    let fb = xa_air_mod_funcs(ob);
    let fbd = xa_air_mod_funcs(obd);
    let ok = if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(0, fa), "rt_wasm_vref1"))))) {
        if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(1, fa), "rt_wasm_vref1"))))) {
            if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(2, fa), "rt_b_vec_len"))))) {
                if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fa))) == 6) {
                    if (xa_air_v_nblks(xa_air_fn_blocks(nth(4, fa))) == 6) {
                        if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(0, fb), "rt_wasm_match_adt2"))))) {
                            if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(1, fb), "rt_wasm_chk_adt"))))) {
                                if (xa_air_v_nblks(xa_air_fn_blocks(nth(2, fb))) == 3) {
                                    if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fb))) == 2) {
                                        if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fbd))) == 3) {
                                            xa_be_wasm_diet_fn_calls_p(nth(4, fb), "rt_wasm_match_adt2")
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
            }
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(&(ok)) {
        print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test");
        0
    } else {
        panic!("{}", "wasm compact diet negative/positive assertion failed");
    }
}

