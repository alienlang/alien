# [Alien pure view (python) | 79 fns, 0 structs | 1 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Append unique elements of `xs` onto `acc` (preserving order of first appearance).
# local
def xa_be_wasm_scfg_uniq(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    elif (not (seen.get(head(xs)) is None)):
        return xa_be_wasm_scfg_uniq(tail(xs), seen, acc)
    else:
        return xa_be_wasm_scfg_uniq(tail(xs), map_put(seen, head(xs), True), cons(head(xs), acc))

# Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`.
# local
def xa_be_wasm_scfg_succs(blks, i, nb, bidx, m):
    if (i >= nb):
        return m
    else:
        tm = xa_air_blk_term(xa_air_v_blk_at(blks, i))
        s0 = (None if (tm is None) else xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(tm), bidx, None))
        return xa_be_wasm_scfg_succs(blks, al_wrap((i + 1)), nb, bidx, map_put(m, i, xa_be_wasm_scfg_uniq(s0, {}, None)))

# Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`.
# local
def xa_be_wasm_scfg_dfs_kids(u, kids, vis, on_stk, push_rev, back):
    if (kids is None):
        return cons(push_rev, back)
    else:
        v = head(kids)
        if (not (on_stk.get(v) is None)):
            return xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, push_rev, cons(cons(u, v), back))
        elif (vis.get(v) is None):
            return xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, cons(cons(sym("enter"), v), push_rev), back)
        else:
            return xa_be_wasm_scfg_dfs_kids(u, tail(kids), vis, on_stk, push_rev, back)

# Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`).
# local
def xa_be_wasm_scfg_push_rev(xs, ys):
    if (xs is None):
        return ys
    else:
        return xa_be_wasm_scfg_push_rev(tail(xs), cons(head(xs), ys))

# Iterative DFS from block 0 producing `(list rpo vis back-edges)`.
# local
def xa_be_wasm_scfg_dfs(stk, succs, vis, on_stk, rpo, back):
    if (stk is None):
        return [rpo, vis, back]
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        u = tail(top)
        if al_eq(tag, sym("exit")):
            return xa_be_wasm_scfg_dfs(rem, succs, vis, map_put(on_stk, u, None), cons(u, rpo), back)
        elif (not (vis.get(u) is None)):
            return xa_be_wasm_scfg_dfs(rem, succs, vis, on_stk, rpo, back)
        else:
            vis1 = map_put(vis, u, True)
            on1 = map_put(on_stk, u, True)
            kr = xa_be_wasm_scfg_dfs_kids(u, succs.get(u), vis1, on1, None, back)
            stk1 = xa_be_wasm_scfg_push_rev(reverse(head(kr)), cons(cons(sym("exit"), u), rem))
            return xa_be_wasm_scfg_dfs(stk1, succs, vis1, on1, rpo, tail(kr))

# Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map.
# local
def xa_be_wasm_scfg_rpo_pos(rpo, i, m):
    if (rpo is None):
        return m
    else:
        return xa_be_wasm_scfg_rpo_pos(tail(rpo), al_wrap((i + 1)), map_put(m, head(rpo), i))

# Remap a single successor list from original block indices to RPO indices.
# local
def xa_be_wasm_scfg_map_idxs(xs, rpos, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ri = rpos.get(head(xs))
        return xa_be_wasm_scfg_map_idxs(tail(xs), rpos, (acc if (ri is None) else cons(ri, acc)))

# Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`.
# local
def xa_be_wasm_scfg_add_preds(u, vs, rpreds):
    if (vs is None):
        return rpreds
    else:
        v = head(vs)
        cur = rpreds.get(v)
        return xa_be_wasm_scfg_add_preds(u, tail(vs), map_put(rpreds, v, cons(u, (None if (cur is None) else cur))))

# Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`.
# local
def xa_be_wasm_scfg_rgraph(rpo, ri, rpos, succs, rsuccs, rpreds):
    if (rpo is None):
        return cons(rsuccs, rpreds)
    else:
        vs = xa_be_wasm_scfg_map_idxs(succs.get(head(rpo)), rpos, None)
        return xa_be_wasm_scfg_rgraph(tail(rpo), al_wrap((ri + 1)), rpos, succs, map_put(rsuccs, ri, vs), xa_be_wasm_scfg_add_preds(ri, vs, rpreds))

# Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet.
# local
def xa_be_wasm_scfg_dom_inter(a, b, idom):
    if al_num_eq(a, b):
        return a
    elif (a > b):
        return xa_be_wasm_scfg_dom_inter(idom.get(a), b, idom)
    else:
        return xa_be_wasm_scfg_dom_inter(a, idom.get(b), idom)

# Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`.
# local
def xa_be_wasm_scfg_idom_node(ps, idom, cur):
    if (ps is None):
        return cur
    else:
        p = head(ps)
        if (idom.get(p) is None):
            return xa_be_wasm_scfg_idom_node(tail(ps), idom, cur)
        elif (cur is None):
            return xa_be_wasm_scfg_idom_node(tail(ps), idom, p)
        else:
            return xa_be_wasm_scfg_idom_node(tail(ps), idom, xa_be_wasm_scfg_dom_inter(p, cur, idom))

# One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`.
# local
def xa_be_wasm_scfg_idom_sweep(i, nr, rpreds, idom, changed):
    if (i >= nr):
        return cons(idom, changed)
    else:
        ni = xa_be_wasm_scfg_idom_node(rpreds.get(i), idom, None)
        old = idom.get(i)
        ch = (al_bool((not (ni is None))) and al_bool((not al_equal(ni, old))))
        return xa_be_wasm_scfg_idom_sweep(al_wrap((i + 1)), nr, rpreds, (map_put(idom, i, ni) if al_truthy(ch) else idom), (changed if al_truthy(changed) else ch))

# Iterate dominator sweeps until fixed point.
# local
def xa_be_wasm_scfg_idom_fix(nr, rpreds, idom):
    r = xa_be_wasm_scfg_idom_sweep(1, nr, rpreds, idom, None)
    if al_truthy(tail(r)):
        return xa_be_wasm_scfg_idom_fix(nr, rpreds, head(r))
    else:
        return head(r)

# True when RPO node `a` dominates RPO node `b` in dominator tree `idom`.
# local
def xa_be_wasm_scfg_dom_p(a, b, idom):
    if al_num_eq(a, b):
        return True
    elif ((b < a) or al_num_eq(b, 0)):
        return None
    else:
        return xa_be_wasm_scfg_dom_p(a, idom.get(b), idom)

# Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`.
# local
def xa_be_wasm_scfg_red_p(back, rpos, idom):
    if (back is None):
        return True
    elif al_truthy(xa_be_wasm_scfg_dom_p(rpos.get(tail(head(back))), rpos.get(head(head(back))), idom)):
        return xa_be_wasm_scfg_red_p(tail(back), rpos, idom)
    else:
        return None

# Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`).
# local
def xa_be_wasm_scfg_split_u(u, vs, idom, dacc, indeg, nbacks):
    if (vs is None):
        return [reverse(dacc), indeg, nbacks]
    else:
        v = head(vs)
        if al_truthy(xa_be_wasm_scfg_dom_p(v, u, idom)):
            return xa_be_wasm_scfg_split_u(u, tail(vs), idom, dacc, indeg, cons(cons(u, v), nbacks))
        else:
            c = indeg.get(v)
            return xa_be_wasm_scfg_split_u(u, tail(vs), idom, cons(v, dacc), map_put(indeg, v, (1 if (c is None) else al_wrap((c + 1)))), nbacks)

# Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`.
# local
def xa_be_wasm_scfg_split_edges(i, nr, rsuccs, idom, dsuccs, indeg, nbacks):
    if (i >= nr):
        return [dsuccs, indeg, nbacks]
    else:
        r = xa_be_wasm_scfg_split_u(i, rsuccs.get(i), idom, None, indeg, nbacks)
        return xa_be_wasm_scfg_split_edges(al_wrap((i + 1)), nr, rsuccs, idom, map_put(dsuccs, i, nth(0, r)), nth(1, r), nth(2, r))

# Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`.
# local
def xa_be_wasm_scfg_loop_bfs(wl, rpreds, body):
    if (wl is None):
        return body
    else:
        ps = rpreds.get(head(wl))
        return xa_be_wasm_scfg_loop_bfs_ps(ps, tail(wl), rpreds, body)

# Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set.
# local
def xa_be_wasm_scfg_loop_bfs_ps(ps, wl, rpreds, body):
    if (ps is None):
        return xa_be_wasm_scfg_loop_bfs(wl, rpreds, body)
    else:
        p = head(ps)
        if (body.get(p) is None):
            return xa_be_wasm_scfg_loop_bfs_ps(tail(ps), cons(p, wl), rpreds, map_put(body, p, True))
        else:
            return xa_be_wasm_scfg_loop_bfs_ps(tail(ps), wl, rpreds, body)

# Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`.
# local
def xa_be_wasm_scfg_build_loops(nbacks, rpreds, loops):
    if (nbacks is None):
        return loops
    else:
        u = head(head(nbacks))
        h = tail(head(nbacks))
        cur = (lambda b: (map_put({}, h, True) if (b is None) else b))(loops.get(h))
        b1 = (xa_be_wasm_scfg_loop_bfs([u], rpreds, map_put(cur, u, True)) if (cur.get(u) is None) else cur)
        return xa_be_wasm_scfg_build_loops(tail(nbacks), rpreds, map_put(loops, h, b1))

# Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level).
# local
def xa_be_wasm_scfg_parent_of(x, hs, loops, best, best_sz):
    if (hs is None):
        return best
    else:
        h = head(hs)
        b = loops.get(h)
        sz = al_len(b)
        if ((not al_num_eq(h, x)) and (not (b.get(x) is None)) and (sz < best_sz)):
            return xa_be_wasm_scfg_parent_of(x, tail(hs), loops, h, sz)
        else:
            return xa_be_wasm_scfg_parent_of(x, tail(hs), loops, best, best_sz)

# Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header).
# local
def xa_be_wasm_scfg_parents(i, nr, hs, loops, m):
    if (i >= nr):
        return m
    else:
        return xa_be_wasm_scfg_parents(al_wrap((i + 1)), nr, hs, loops, map_put(m, i, xa_be_wasm_scfg_parent_of(i, hs, loops, -1, 1000000000)))

# Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index.
# local
def xa_be_wasm_scfg_pick_best(rq, cold, dsuccs, best):
    if (rq is None):
        return best
    else:
        x = head(rq)
        xc = (al_bool((not (cold.get(x) is None))) and al_bool((dsuccs.get(x) is None)))
        bc = (
            True
            if (best is None)
            else (al_bool((not (cold.get(best) is None))) and al_bool((dsuccs.get(best) is None)))
        )
        better = (
            True
            if (best is None)
            else al_or((bc if (not al_truthy(xc)) else None), lambda: (al_eq(xc, bc) and al_bool((x < best))))
        )
        return xa_be_wasm_scfg_pick_best(tail(rq), cold, dsuccs, (x if al_truthy(better) else best))

# Remove element `target` from list `xs`.
# local
def xa_be_wasm_scfg_del(xs, target, acc):
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(head(xs), target):
        return xa_be_wasm_scfg_push_rev(acc, tail(xs))
    else:
        return xa_be_wasm_scfg_del(tail(xs), target, cons(head(xs), acc))

# Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue.
# local
def xa_be_wasm_scfg_release(vs, indeg, ready, parents):
    if (vs is None):
        return cons(indeg, ready)
    else:
        v = head(vs)
        d = al_wrap((indeg.get(v) - 1))
        ind1 = map_put(indeg, v, d)
        if al_num_eq(d, 0):
            sc = parents.get(v)
            rq = ready.get(sc)
            return xa_be_wasm_scfg_release(tail(vs), ind1, map_put(ready, sc, cons(v, (None if (rq is None) else rq))), parents)
        else:
            return xa_be_wasm_scfg_release(tail(vs), ind1, ready, parents)

# Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`.
# local
def xa_be_wasm_scfg_kahn(active, ready, indeg, dsuccs, loops, parents, cold, pos, emitted, lstart, lend):
    if (active is None):
        return [reverse(emitted), lstart, lend]
    else:
        sc = head(active)
        rq = ready.get(sc)
        if (rq is None):
            return xa_be_wasm_scfg_kahn(tail(active), ready, indeg, dsuccs, loops, parents, cold, pos, emitted, lstart, (map_put(lend, sc, al_wrap((pos - 1))) if (sc >= 0) else lend))
        else:
            u = xa_be_wasm_scfg_pick_best(rq, cold, dsuccs, None)
            rdy0 = map_put(ready, sc, xa_be_wasm_scfg_del(rq, u, None))
            rel = xa_be_wasm_scfg_release(dsuccs.get(u), indeg, rdy0, parents)
            is_hdr = al_bool((not (loops.get(u) is None)))
            return xa_be_wasm_scfg_kahn((cons(u, active) if al_truthy(is_hdr) else active), tail(rel), head(rel), dsuccs, loops, parents, cold, al_wrap((pos + 1)), cons(u, emitted), (map_put(lstart, u, pos) if al_truthy(is_hdr) else lstart), lend)

# Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`.
# local
def xa_be_wasm_scfg_cold_map(rpo, ri, blks, m):
    if (rpo is None):
        return m
    else:
        b = xa_air_v_blk_at(blks, head(rpo))
        return xa_be_wasm_scfg_cold_map(tail(rpo), al_wrap((ri + 1)), blks, (map_put(m, ri, True) if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold")) else m))

# Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`.
# local
def xa_be_wasm_scfg_reorder_blks(ord, rpo_vec, blks, acc):
    if (ord is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_be_wasm_scfg_reorder_blks(tail(ord), rpo_vec, blks, cons(xa_air_v_blk_at(blks, al_vec_ref(rpo_vec, head(ord))), acc))

# Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`.
# local
def xa_be_wasm_scfg_remap_loops(hs, lstart, lend, m):
    if (hs is None):
        return m
    else:
        h = head(hs)
        s = lstart.get(h)
        e = lend.get(h)
        return xa_be_wasm_scfg_remap_loops(tail(hs), lstart, lend, (m if ((s is None) or (e is None)) else map_put(m, s, e)))

# Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`.
# local
def xa_be_wasm_scfg_cert_vs(u, vs, lend):
    if (vs is None):
        return True
    elif (head(vs) > u):
        return xa_be_wasm_scfg_cert_vs(u, tail(vs), lend)
    elif al_truthy((lambda e: (al_bool((not (e is None))) and al_bool((u <= e))))(lend.get(head(vs)))):
        return xa_be_wasm_scfg_cert_vs(u, tail(vs), lend)
    else:
        return None

# Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant.
# local
def xa_be_wasm_scfg_cert_edges(i, nr, succs1, lend):
    if (i >= nr):
        return True
    elif al_truthy(xa_be_wasm_scfg_cert_vs(i, succs1.get(i), lend)):
        return xa_be_wasm_scfg_cert_edges(al_wrap((i + 1)), nr, succs1, lend)
    else:
        return None

# Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`).
# local
def xa_be_wasm_scfg_cert_pair(h1, e1, hs, lend):
    if (hs is None):
        return True
    else:
        h2 = head(hs)
        e2 = lend.get(h2)
        ok = (True if al_num_eq(h1, h2) else ((al_bool((e1 < h2)) or al_bool((e2 <= e1))) if (h1 < h2) else (al_bool((e2 < h1)) or al_bool((e1 <= e2)))))
        if al_truthy(ok):
            return xa_be_wasm_scfg_cert_pair(h1, e1, tail(hs), lend)
        else:
            return None

# Certify all loop intervals in `hs` are properly nested.
# local
def xa_be_wasm_scfg_cert_loops(hs, all_hs, lend):
    if (hs is None):
        return True
    elif al_truthy(xa_be_wasm_scfg_cert_pair(head(hs), lend.get(head(hs)), all_hs, lend)):
        return xa_be_wasm_scfg_cert_loops(tail(hs), all_hs, lend)
    else:
        return None

# Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins.
# local
def xa_be_wasm_scfg_mark_vs(vs, min_j, skip_j, m):
    if (vs is None):
        return m
    else:
        v = head(vs)
        return xa_be_wasm_scfg_mark_vs(tail(vs), min_j, skip_j, (map_put(m, v, True) if ((v >= min_j) and (not al_equal(v, skip_j))) else m))

# Collect all forward label targets across blocks `i..nr-1` of `blks1`.
# local
def xa_be_wasm_scfg_need_lbls(blks1, succs1, inlif, i, nr, m):
    if (i >= nr):
        return m
    else:
        tm = xa_air_blk_term(xa_air_v_blk_at(blks1, i))
        min_j = (
            al_wrap((i + 1))
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "switch"))
            else al_wrap((i + 2))
        )
        il = inlif.get(i)
        skip_j = (None if (il is None) else nth(1, il))
        return xa_be_wasm_scfg_need_lbls(blks1, succs1, inlif, al_wrap((i + 1)), nr, xa_be_wasm_scfg_mark_vs(succs1.get(i), min_j, skip_j, m))

# Build a set of block indices that are the closing end of any loop in `lend`.
# local
def xa_be_wasm_scfg_end_set(hs, lend, m):
    if (hs is None):
        return m
    else:
        return xa_be_wasm_scfg_end_set(tail(hs), lend, map_put(m, lend.get(head(hs)), True))

# True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`.
# local
def xa_be_wasm_scfg_inlif_tm_ok_p(tm, bidx1, mid, join):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if (al_equal(op, "trap") or al_equal(op, "ret") or al_equal(op, "unreachable")):
            return True
        elif al_equal(op, "jump"):
            return al_bool(al_num_eq(bidx1.get(xa_air_v_op_arg1(head(args))), join))
        elif al_equal(op, "br"):
            bt = nth(1, args)
            bf = nth(2, args)
            ti = bidx1.get(xa_air_v_op_arg1(bt))
            fi = bidx1.get(xa_air_v_op_arg1(bf))
            return (
                (
                    al_bool(al_num_eq(ti, join)) and
                    (
                        al_bool((not al_num_eq(fi, join))) and
                        (al_bool((not al_num_eq(fi, mid))) and al_bool((xa_air_v_op_arg2(bf) is None)))
                    )
                ) or
                (
                    al_bool(al_num_eq(fi, join)) and
                    (
                        al_bool((not al_num_eq(ti, join))) and
                        (al_bool((not al_num_eq(ti, mid))) and al_bool((xa_air_v_op_arg2(bt) is None)))
                    )
                )
            )
        else:
            return None

# Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission.
# local
def xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, i, nr, inlif, skip):
    if (al_wrap((i + 2)) >= nr):
        return cons(inlif, skip)
    elif (not (skip.get(i) is None)):
        return xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)
    else:
        bi = i
        mid = al_wrap((i + 1))
        join = al_wrap((i + 2))
        tm = xa_air_blk_term(xa_air_v_blk_at(blks1, bi))
        ok0 = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_be_wasm_scfg_inlif_tm_ok_p(xa_air_blk_term(xa_air_v_blk_at(blks1, mid)), bidx1, mid, join)
                                        if (ends.get(mid) is None)
                                        else None
                                    )
                                    if (ends.get(bi) is None)
                                    else None
                                )
                                if (lend.get(join) is None)
                                else None
                            )
                            if (lend.get(mid) is None)
                            else None
                        )
                        if (xa_air_blk_params(xa_air_v_blk_at(blks1, mid)) is None)
                        else None
                    )
                    if al_equal(preds1.get(mid), [bi])
                    else None
                )
                if al_equal(str(xa_air_term_op(tm)), "br")
                else None
            )
            if (not (tm is None))
            else None
        )
        if (not al_truthy(ok0)):
            return xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)
        else:
            args = xa_air_term_args(tm)
            bt = nth(1, args)
            bf = nth(2, args)
            ti = bidx1.get(xa_air_v_op_arg1(bt))
            fi = bidx1.get(xa_air_v_op_arg1(bf))
            case1 = (
                al_bool(al_num_eq(ti, join)) and
                (al_bool(al_num_eq(fi, mid)) and al_bool((xa_air_v_op_arg2(bf) is None)))
            )
            case2 = (
                al_bool(al_num_eq(fi, join)) and
                (al_bool(al_num_eq(ti, mid)) and al_bool((xa_air_v_op_arg2(bt) is None)))
            )
            if (al_truthy(case1) or al_truthy(case2)):
                ej = (bt if al_truthy(case1) else bf)
                inv_p = case1
                return xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 2)), nr, map_put(inlif, bi, [mid, join, ej, inv_p]), map_put(skip, mid, True))
            else:
                return xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1)), nr, inlif, skip)

# Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`.
# local
def xa_be_wasm_scfg_inlif_plan(blks1, bidx1, succs1, lend, nr):
    preds1 = xa_be_wasm_scfg_preds_from_succs(0, nr, succs1, {})
    ends = xa_be_wasm_scfg_end_set(map_keys(lend), lend, {})
    return xa_be_wasm_scfg_inlif_scan(blks1, bidx1, preds1, lend, ends, 0, nr, {}, {})

# Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`.
# local
def xa_be_wasm_scfg_preds_from_succs(i, nr, succs, preds):
    if (i >= nr):
        return preds
    else:
        return xa_be_wasm_scfg_preds_from_succs(al_wrap((i + 1)), nr, succs, xa_be_wasm_scfg_add_preds(i, succs.get(i), preds))

# Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`.
# local
def xa_be_wasm_scfg_emit_mid_term(tm, mid, join, fx, mc, acc):
    op = str(xa_air_term_op(tm))
    args = xa_air_term_args(tm)
    if al_equal(op, "jump"):
        return xa_be_wasm_edge_copy(head(args), join, fx, mc, acc)
    elif al_equal(op, "br"):
        c0 = nth(0, args)
        bt = nth(1, args)
        bf = nth(2, args)
        ti = xa_be_wasm_edge_idx(bt, fx)
        other = (bf if al_num_eq(ti, join) else bt)
        jedge = (bt if al_num_eq(ti, join) else bf)
        r0 = xa_be_wasm_push_br_cond(c0, al_bool(al_num_eq(ti, join)), fx, mc, acc)
        a1 = xa_be_wasm_brif(other, mid, 1, fx, head(r0))
        return xa_be_wasm_edge_copy(jedge, join, fx, tail(r0), a1)
    else:
        return xa_be_wasm_lower_term(tm, mid, fx, mc, acc)

# Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`.
# local
def xa_be_wasm_scfg_emit_inlif(blks, bi, il, fx, mc, acc):
    mid = nth(0, il)
    join = nth(1, il)
    ej = nth(2, il)
    inv_p = nth(3, il)
    b0 = xa_air_v_blk_at(blks, bi)
    i0 = xa_air_blk_insts(b0)
    r0 = xa_be_wasm_emit_insts(i0, 0, xa_air_v_ninsts(i0), bi, fx, mc, acc)
    r1 = xa_be_wasm_edge_copy(ej, join, fx, tail(r0), head(r0))
    c0 = nth(0, xa_air_term_args(xa_air_blk_term(b0)))
    r2 = xa_be_wasm_push_br_cond(c0, inv_p, fx, tail(r1), head(r1))
    bm = xa_air_v_blk_at(blks, mid)
    im = xa_air_blk_insts(bm)
    r3 = xa_be_wasm_emit_insts(
        im,
        0,
        xa_air_v_ninsts(im),
        mid,
        map_put(fx, "cur-bi", mid),
        tail(r2),
        xa_obj_wasm_if(64, head(r2))
    )
    r4 = xa_be_wasm_scfg_emit_mid_term(xa_air_blk_term(bm), mid, join, map_put(fx, "cur-bi", mid), tail(r3), head(r3))
    return cons(xa_obj_wasm_end(head(r4)), tail(r4))

# Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope.
# local
def xa_be_wasm_scfg_owner(t0, hs, lend, best):
    if (hs is None):
        return best
    else:
        h = head(hs)
        e = lend.get(h)
        return xa_be_wasm_scfg_owner(t0, tail(hs), lend, (h if ((h < t0) and (t0 <= e) and (h > best)) else best))

# Insert integer `x` into descending-sorted list `xs`.
# local
def xa_be_wasm_scfg_ins_desc(x, xs, acc):
    if (xs is None):
        return xa_be_wasm_scfg_push_rev(acc, [x])
    elif (x > head(xs)):
        return xa_be_wasm_scfg_push_rev(acc, cons(x, xs))
    else:
        return xa_be_wasm_scfg_ins_desc(x, tail(xs), cons(head(xs), acc))

# Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost).
# local
def xa_be_wasm_scfg_scope_tgts(ts, hs, lend, m):
    if (ts is None):
        return m
    else:
        t0 = head(ts)
        ow = xa_be_wasm_scfg_owner(t0, hs, lend, -1)
        cur = (lambda c: (None if (c is None) else c))(m.get(ow))
        return xa_be_wasm_scfg_scope_tgts(tail(ts), hs, lend, map_put(m, ow, xa_be_wasm_scfg_ins_desc(t0, cur, None)))

# Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`.
# local
def xa_be_wasm_scfg_in_loop_range(i, e, blks1, m):
    if (i > e):
        return m
    else:
        b = xa_air_v_blk_at(blks1, i)
        return xa_be_wasm_scfg_in_loop_range(al_wrap((i + 1)), e, blks1, (m if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold")) else map_put(m, i, True)))

# Build set of non-cold loop blocks across all loop headers `hs`.
# local
def xa_be_wasm_scfg_in_loops(hs, lend, blks1, m):
    if (hs is None):
        return m
    else:
        return xa_be_wasm_scfg_in_loops(tail(hs), lend, blks1, xa_be_wasm_scfg_in_loop_range(head(hs), lend.get(head(hs)), blks1, m))

# Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`.
def xa_be_wasm_scfg_plan(blks, nb, has_hnd):
    if (al_truthy(has_hnd) or (nb <= 0)):
        return None
    else:
        bidx0 = xa_be_wasm_bidx_loop(blks, 0, nb, {})
        succs0 = xa_be_wasm_scfg_succs(blks, 0, nb, bidx0, {})
        dr = xa_be_wasm_scfg_dfs([cons(sym("enter"), 0)], succs0, {}, {}, None, None)
        rpo = nth(0, dr)
        nr = xa_list_len(rpo)
        rpos = xa_be_wasm_scfg_rpo_pos(rpo, 0, {})
        rg = xa_be_wasm_scfg_rgraph(rpo, 0, rpos, succs0, {}, {})
        idom = xa_be_wasm_scfg_idom_fix(nr, tail(rg), map_put({}, 0, 0))
        if (not al_truthy(xa_be_wasm_scfg_red_p(nth(2, dr), rpos, idom))):
            return None
        else:
            sp = xa_be_wasm_scfg_split_edges(0, nr, head(rg), idom, {}, {}, None)
            loops = xa_be_wasm_scfg_build_loops(nth(2, sp), tail(rg), {})
            hs = map_keys(loops)
            parents = xa_be_wasm_scfg_parents(0, nr, hs, loops, {})
            cold = xa_be_wasm_scfg_cold_map(rpo, 0, blks, {})
            kr = xa_be_wasm_scfg_kahn([-1], map_put({}, -1, [0]), nth(1, sp), nth(0, sp), loops, parents, cold, 0, None, {}, {})
            ord = nth(0, kr)
            if (not (al_num_eq(xa_list_len(ord), nr) and pairp(ord) and al_num_eq(head(ord), 0))):
                return None
            else:
                blks1 = xa_be_wasm_scfg_reorder_blks(ord, xa_air_list_to_vec(rpo), blks, None)
                lend = xa_be_wasm_scfg_remap_loops(hs, nth(1, kr), nth(2, kr), {})
                bidx1 = xa_be_wasm_bidx_loop(blks1, 0, nr, {})
                succs1 = xa_be_wasm_scfg_succs(blks1, 0, nr, bidx1, {})
                lhs = map_keys(lend)
                if (al_truthy(xa_be_wasm_scfg_cert_edges(0, nr, succs1, lend)) and
                    al_truthy(xa_be_wasm_scfg_cert_loops(lhs, lhs, lend))):
                    ilp = xa_be_wasm_scfg_inlif_plan(blks1, bidx1, succs1, lend, nr)
                    nlbl = xa_be_wasm_scfg_need_lbls(blks1, succs1, head(ilp), 0, nr, {})
                    stgts = xa_be_wasm_scfg_scope_tgts(map_keys(nlbl), lhs, lend, {})
                    ilb = xa_be_wasm_scfg_in_loops(lhs, lend, blks1, {})
                    return [blks1, lend, nlbl, stgts, ilb, head(ilp), tail(ilp)]
                else:
                    return None

# Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`.
def xa_be_wasm_scfg_depth(kind, target, d, lstack):
    if (lstack is None):
        raise RuntimeError(("xa-be-wasm: missing structured label " + str(target)))
    elif (al_eq(head(head(lstack)), kind) and al_num_eq(tail(head(lstack)), target)):
        return d
    else:
        return xa_be_wasm_scfg_depth(kind, target, al_wrap((d + 1)), tail(lstack))

# Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`.
# local
def xa_be_wasm_scfg_open_blks(ts, lstack, acc):
    if (ts is None):
        return cons(lstack, acc)
    else:
        return xa_be_wasm_scfg_open_blks(tail(ts), cons(cons(sym("blk"), head(ts)), lstack), xa_obj_wasm_block(64, acc))

# Close any loops on top of `lstack` whose `lend` equals `bi`.
# local
def xa_be_wasm_scfg_close_loops(bi, lend, lstack, acc):
    if (pairp(lstack) and
        al_eq(head(head(lstack)), sym("loop")) and
        al_num_eq(lend.get(tail(head(lstack))), bi)):
        return xa_be_wasm_scfg_close_loops(bi, lend, tail(lstack), xa_obj_wasm_end(acc))
    else:
        return cons(lstack, acc)

# Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`.
# local
def xa_be_wasm_scfg_emit_blks(blks, bi, nb, lend, nlbl, stgts, inlif, iskip, lstack, fx, mc, acc):
    if (bi >= nb):
        if (lstack is None):
            return cons(acc, mc)
        else:
            raise RuntimeError("xa-be-wasm: unclosed structured CFG labels at end of function")
    elif (not (iskip.get(bi) is None)):
        return xa_be_wasm_scfg_emit_blks(blks, al_wrap((bi + 1)), nb, lend, nlbl, stgts, inlif, iskip, lstack, fx, mc, acc)
    else:
        close_b = (
            pairp(lstack) and
            (al_eq(head(head(lstack)), sym("blk")) and al_bool(al_num_eq(tail(head(lstack)), bi)))
        )
        _chk = (
            raise_err("xa-be-wasm: misaligned structured block label")
            if ((not (nlbl.get(bi) is None)) and (not al_truthy(close_b)))
            else True
        )
        ls1 = (tail(lstack) if al_truthy(close_b) else lstack)
        a1 = (xa_obj_wasm_end(acc) if al_truthy(close_b) else acc)
        is_lp = al_bool((not (lend.get(bi) is None)))
        ls2 = (cons(cons(sym("loop"), bi), ls1) if al_truthy(is_lp) else ls1)
        a2 = (xa_obj_wasm_loop(64, a1) if al_truthy(is_lp) else a1)
        opn = (xa_be_wasm_scfg_open_blks(stgts.get(bi), ls2, a2) if al_truthy(is_lp) else cons(ls2, a2))
        fx1 = map_put(map_put(fx, "lstack", head(opn)), "cur-bi", bi)
        il = inlif.get(bi)
        r = (
            xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, bi), bi, fx1, mc, tail(opn))
            if (il is None)
            else xa_be_wasm_scfg_emit_inlif(blks, bi, il, fx1, mc, tail(opn))
        )
        cl = xa_be_wasm_scfg_close_loops(bi, lend, head(opn), head(r))
        return xa_be_wasm_scfg_emit_blks(blks, al_wrap((bi + 1)), nb, lend, nlbl, stgts, inlif, iskip, head(cl), fx, tail(r), tail(cl))

# Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`).
def xa_be_wasm_scfg_emit_body(fn, fx, mc):
    scfg = fx.get("scfg")
    blks = nth(0, scfg)
    lend = nth(1, scfg)
    nlbl = nth(2, scfg)
    stgts = nth(3, scfg)
    inlif = nth(5, scfg)
    iskip = nth(6, scfg)
    a0 = xa_be_wasm_init_slot_params(
        fn,
        fx,
        xa_be_wasm_pro(fx, mc, xa_be_wasm_alloc_pro(xa_air_fn_name(fn), mc, None))
    )
    a0b = (
        xa_obj_wasm_local_set(fx.get("tlim8"), xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), a0))
        if al_truthy(fx.get("use-tlim8"))
        else a0
    )
    opn = xa_be_wasm_scfg_open_blks(stgts.get(-1), None, a0b)
    r = xa_be_wasm_scfg_emit_blks(blks, 0, fx.get("nb"), lend, nlbl, stgts, inlif, iskip, head(opn), fx, mc, tail(opn))
    return cons(xa_obj_wasm_unreachable(head(r)), tail(r))

# AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback.
# local
def xa_be_wasm_scfg_fixture():
    return [
        sym("air-module"),
        sym("wasmscfg"),
        [
            sym("func"),
            sym("nested2"),
            [[sym("n"), sym("i64")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("n"), sym("i64")], [sym("m"), sym("i64")]],
                [sym("jump"), [sym("outer"), [sym("i"), 0], [sym("i"), 0]]]
            ],
            [
                sym("block"),
                sym("outer"),
                [[sym("i"), sym("i64")], [sym("acc"), sym("i64")]],
                [sym("="), [sym("co"), sym("b1")], [sym("l.lt"), sym("i"), sym("n")]],
                [sym("br"), sym("co"), [sym("inner"), [sym("i"), 0], sym("acc")], [sym("done"), sym("acc")]]
            ],
            [
                sym("block"),
                sym("inner"),
                [[sym("j"), sym("i64")], [sym("s"), sym("i64")]],
                [sym("="), [sym("ci"), sym("b1")], [sym("l.lt"), sym("j"), sym("m")]],
                [sym("br"), sym("ci"), sym("step"), sym("next")]
            ],
            [
                sym("block"),
                sym("step"),
                None,
                [sym("="), [sym("p"), sym("i64")], [sym("l.mul"), sym("i"), sym("j")]],
                [sym("="), [sym("s1"), sym("i64")], [sym("l.add"), sym("s"), sym("p")]],
                [sym("="), [sym("j1"), sym("i64")], [sym("l.add"), sym("j"), [sym("i"), 1]]],
                [sym("jump"), [sym("inner"), sym("j1"), sym("s1")]]
            ],
            [
                sym("block"),
                sym("next"),
                None,
                [sym("="), [sym("i1"), sym("i64")], [sym("l.add"), sym("i"), [sym("i"), 1]]],
                [sym("jump"), [sym("outer"), sym("i1"), sym("s")]]
            ],
            [sym("block"), sym("done"), [[sym("r"), sym("i64")]], [sym("ret"), sym("r")]]
        ],
        [
            sym("func"),
            sym("irred"),
            [[sym("c"), sym("b1")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("c"), sym("b1")], [sym("n"), sym("i64")]],
                [sym("br"), sym("c"), [sym("ba"), sym("n"), [sym("i"), 1]], [sym("bb"), sym("n"), [sym("i"), 2]]]
            ],
            [
                sym("block"),
                sym("ba"),
                [[sym("ka"), sym("i64")], [sym("sa"), sym("i64")]],
                [sym("="), [sym("da"), sym("b1")], [sym("l.le"), sym("ka"), [sym("i"), 0]]],
                [sym("="), [sym("ka1"), sym("i64")], [sym("l.sub"), sym("ka"), [sym("i"), 1]]],
                [sym("="), [sym("sa1"), sym("i64")], [sym("l.add"), sym("sa"), [sym("i"), 10]]],
                [sym("br"), sym("da"), [sym("exit"), sym("sa")], [sym("bb"), sym("ka1"), sym("sa1")]]
            ],
            [
                sym("block"),
                sym("bb"),
                [[sym("kb"), sym("i64")], [sym("sb"), sym("i64")]],
                [sym("="), [sym("db"), sym("b1")], [sym("l.le"), sym("kb"), [sym("i"), 0]]],
                [sym("="), [sym("kb1"), sym("i64")], [sym("l.sub"), sym("kb"), [sym("i"), 1]]],
                [sym("="), [sym("sb1"), sym("i64")], [sym("l.add"), sym("sb"), [sym("i"), 3]]],
                [sym("br"), sym("db"), [sym("exit"), sym("sb")], [sym("ba"), sym("kb1"), sym("sb1")]]
            ],
            [sym("block"), sym("exit"), [[sym("r"), sym("i64")]], [sym("ret"), sym("r")]]
        ],
        [
            sym("func"),
            sym("phi_swap"),
            [[sym("n"), sym("i64")], [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("n"), sym("i64")], [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
                [sym("jump"), [sym("hdr"), sym("n"), sym("a"), sym("b")]]
            ],
            [
                sym("block"),
                sym("hdr"),
                [[sym("k"), sym("i64")], [sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                [sym("="), [sym("z"), sym("b1")], [sym("l.le"), sym("k"), [sym("i"), 0]]],
                [sym("br"), sym("z"), sym("done"), sym("step")]
            ],
            [
                sym("block"),
                sym("step"),
                None,
                [sym("="), [sym("k1"), sym("i64")], [sym("l.sub"), sym("k"), [sym("i"), 1]]],
                [sym("="), [sym("ny"), sym("i64")], [sym("l.add"), sym("x"), sym("y")]],
                [sym("jump"), [sym("hdr"), sym("k1"), sym("y"), sym("ny")]]
            ],
            [sym("block"), sym("done"), None, [sym("ret"), sym("x")]]
        ]
    ]

# Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode.
# local
def xa_be_wasm_scfg_fixture_fn(fn, type_i, expect_scfg):
    mc = map_put({}, "nogc", {})
    fx = xa_be_wasm_mk_fx(fn, None, None, None, mc)
    has_scfg = al_bool((not (fx.get("scfg") is None)))
    has_disp = al_bool((not (fx.get("dispatch-depths") is None)))
    _ = (
        True
        if (al_eq(has_scfg, expect_scfg) and al_eq(has_disp, al_bool((not al_truthy(expect_scfg)))))
        else raise_err(("scfg fixture mode mismatch for " + str(xa_air_fn_name(fn))))
    )
    r = xa_be_wasm_emit_body(fn, fx, mc)
    pv = xa_be_wasm_param_vts(xa_air_fn_params(fn), None)
    pp = xa_obj_wasm_pp_body(reverse(head(r)), xa_list_len(pv), reverse(fx.get("ltypes")), [126], 0)
    return [type_i, nth(2, pp), xa_obj_wasm_pp_fix(nth(0, pp), {}, nth(3, pp), None)]

# Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`.
# !caps: (!io !fs)
def xa_be_wasm_scfg_selftest_cli():
    av = xa_obj_cli_after_dd(sys_argv())
    parsed = xa_air_parse_mod(xa_be_wasm_scfg_fixture())
    m = (raise_err(tail(parsed)) if al_truthy(xa_air_err_p(parsed)) else tail(parsed))
    chk = xa_air_verify_mod_opts(m, True)
    fs = (
        xa_air_mod_funcs(m)
        if al_truthy(head(chk))
        else raise_err(xa_air_drv_join_errs(nth(1, chk), ""))
    )
    bytes = xa_obj_wasm_emit(
        [
            cons(sym("types"), [[[126, 126], [126]], [[127, 126], [126]], [[126, 126, 126], [126]]]),
            cons(
                sym("funcs"),
                [
                    xa_be_wasm_scfg_fixture_fn(nth(0, fs), 0, True),
                    xa_be_wasm_scfg_fixture_fn(nth(1, fs), 1, None),
                    xa_be_wasm_scfg_fixture_fn(nth(2, fs), 2, True)
                ]
            ),
            cons(sym("memory"), [1, 1]),
            cons(sym("globals"), xa_be_wasm_globals(61440, 0, 0, {})),
            cons(sym("exports"), [["nested2", 0, 0], ["irred", 0, 1], ["phi_swap", 0, 2], ["memory", 2, 0]])
        ]
    )
    xa_obj_write_file(head(av), bytes)
    return 0

# True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted).
def xa_be_wasm_may_grow_p(ins, ng):
    op = str(xa_air_inst_op(ins))
    if al_truthy(xa_be_wasm_safepoint_p(ins, ng)):
        return True
    elif (al_equal(op, "call.ext.raw") or
        al_equal(op, "l.sys") or
        al_equal(op, "call") or
        al_equal(op, "call.u") or
        al_equal(op, "call.clo")):
        return True
    elif al_equal(op, "call.rt"):
        nm = xa_air_v_callee_name(xa_air_inst_args(ins))
        return al_bool((not (al_equal(nm, "rt_w1d_vec_writable") or al_equal(nm, "rt_w1d_in_nursery"))))
    else:
        return None

# Extract `(list base-var const-off width is-load)` for a fixed-offset `l.load*`/`l.store*`, or `nil`.
# local
def xa_be_wasm_mchk_access(ins, valtbl):
    op = str(xa_air_inst_op(ins))
    if (al_equal(op, "l.load") or
        al_equal(op, "l.load.imm") or
        al_equal(op, "l.load.acq") or
        al_equal(op, "l.load.sc")):
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        bop = nth(0, rest)
        off = (nth(1, rest) if pairp(tail(rest)) else [sym("imm-i"), 0])
        d = head(xa_air_inst_dsts(ins))
        mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) and
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) and
            (xa_air_v_op_arg1(off) >= -2147483648) and
            (xa_air_v_op_arg1(off) <= 2147483647)):
            return [xa_air_v_op_arg1(bop), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), True]
        else:
            return None
    elif (al_equal(op, "l.store") or al_equal(op, "l.store.rel") or al_equal(op, "l.store.sc")):
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        bop = nth(0, rest)
        off = nth(1, rest)
        vop = nth(2, rest)
        mty = (xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)) if (ty is None) else ty)
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) and
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) and
            (xa_air_v_op_arg1(off) >= -2147483648) and
            (xa_air_v_op_arg1(off) <= 2147483647)):
            return [xa_air_v_op_arg1(bop), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), None]
        else:
            return None
    else:
        return None

# True when offset map `om` (`off -> width`) covers `[k, k + w)`.
# local
def xa_be_wasm_mchk_covered_p(ks, om, k, w):
    if (ks is None):
        return None
    else:
        k0 = head(ks)
        w0 = om.get(k0)
        if ((k0 <= k) and ((k + w) <= (k0 + w0))):
            return True
        else:
            return xa_be_wasm_mchk_covered_p(tail(ks), om, k, w)

# Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`.
# local
def xa_be_wasm_mchk_add(cm, bnm, k, w):
    om = (lambda v: ({} if (v is None) else v))(cm.get(bnm))
    old = om.get(k)
    return map_put(cm, bnm, map_put(om, k, (w if ((old is None) or (w > old)) else old)))

# Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`).
# local
def xa_be_wasm_mchk_inter_om(ks, om1, om2, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        w1 = om1.get(k)
        w2 = om2.get(k)
        return xa_be_wasm_mchk_inter_om(tail(ks), om1, om2, (acc if (w2 is None) else map_put(acc, k, (w1 if (w1 < w2) else w2))))

# Intersect two base-check maps `cm1` and `cm2`.
# local
def xa_be_wasm_mchk_inter(ks, cm1, cm2, acc):
    if (ks is None):
        return acc
    else:
        b = head(ks)
        om2 = cm2.get(b)
        if (om2 is None):
            return xa_be_wasm_mchk_inter(tail(ks), cm1, cm2, acc)
        else:
            om = xa_be_wasm_mchk_inter_om(map_keys(cm1.get(b)), cm1.get(b), om2, {})
            return xa_be_wasm_mchk_inter(tail(ks), cm1, cm2, (map_put(acc, b, om) if (al_len(om) > 0) else acc))

# Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`.
# local
def xa_be_wasm_mchk_meet(ps, bi, outs, found, cur):
    if (ps is None):
        if al_truthy(found):
            return cur
        else:
            return {}
    else:
        p = head(ps)
        if (p >= bi):
            return {}
        else:
            om = outs.get(p)
            if (om is None):
                return {}
            else:
                return xa_be_wasm_mchk_meet(tail(ps), bi, outs, True, (om if (not al_truthy(found)) else xa_be_wasm_mchk_inter(map_keys(cur), cur, om, {})))

# True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base.
# local
def xa_be_wasm_mchk_pure_p(ins):
    op = str(xa_air_inst_op(ins))
    return xa_be_wasm_str_case(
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
        ))(True),
        else_(None)
    )

# Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`.
# local
def xa_be_wasm_mchk_span_ahead(insts, j, n, bnm, lo, hi, cnt, valtbl):
    if (j >= n):
        if ((cnt >= 2) and ((hi - lo) <= 4096)):
            return cons(lo, (hi - lo))
        else:
            return None
    else:
        ins = xa_air_v_inst_at(insts, j)
        acc = xa_be_wasm_mchk_access(ins, valtbl)
        if ((not (acc is None)) and al_truthy(nth(3, acc)) and al_equal(nth(0, acc), bnm)):
            k = nth(1, acc)
            e = (k + nth(2, acc))
            nlo = (k if (k < lo) else lo)
            nhi = (e if (e > hi) else hi)
            if ((nhi - nlo) <= 4096):
                return xa_be_wasm_mchk_span_ahead(insts, al_wrap((j + 1)), n, bnm, nlo, nhi, al_wrap((cnt + 1)), valtbl)
            elif (cnt >= 2):
                return cons(lo, (hi - lo))
            else:
                return None
        elif al_truthy(xa_be_wasm_mchk_pure_p(ins)):
            return xa_be_wasm_mchk_span_ahead(insts, al_wrap((j + 1)), n, bnm, lo, hi, cnt, valtbl)
        else:
            if ((cnt >= 2) and ((hi - lo) <= 4096)):
                return cons(lo, (hi - lo))
            else:
                return None

# Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`).
# local
def xa_be_wasm_mchk_insts(insts, ii, n, bi, cur, skip, spans, ng, valtbl):
    if (ii >= n):
        return [cur, skip, spans]
    else:
        ins = xa_air_v_inst_at(insts, ii)
        if al_truthy(xa_be_wasm_safepoint_p(ins, ng)):
            return xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, {}, skip, spans, ng, valtbl)
        else:
            acc = xa_be_wasm_mchk_access(ins, valtbl)
            if (acc is None):
                return xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, cur, skip, spans, ng, valtbl)
            else:
                bnm = nth(0, acc)
                k = nth(1, acc)
                w = nth(2, acc)
                is_ld = nth(3, acc)
                om = cur.get(bnm)
                key = al_wrap((al_wrap((bi * 4294967296)) + ii))
                if ((not (om is None)) and al_truthy(xa_be_wasm_mchk_covered_p(map_keys(om), om, k, w))):
                    return xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, cur, map_put(skip, key, True), spans, ng, valtbl)
                else:
                    sp = (
                        xa_be_wasm_mchk_span_ahead(insts, al_wrap((ii + 1)), n, bnm, k, (k + w), 1, valtbl)
                        if al_truthy(is_ld)
                        else None
                    )
                    if ((not (sp is None)) and (tail(sp) > w)):
                        return xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, xa_be_wasm_mchk_add(cur, bnm, head(sp), tail(sp)), skip, map_put(spans, key, sp), ng, valtbl)
                    else:
                        return xa_be_wasm_mchk_insts(insts, al_wrap((ii + 1)), n, bi, xa_be_wasm_mchk_add(cur, bnm, k, w), skip, spans, ng, valtbl)

# Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`.
# local
def xa_be_wasm_mchk_blks(blks, bi, nb, preds, lend, outs, skip, spans, ng, valtbl):
    if (bi >= nb):
        return cons(skip, spans)
    else:
        in_m = (
            {}
            if (al_num_eq(bi, 0) or (not (lend.get(bi) is None)))
            else xa_be_wasm_mchk_meet(preds.get(bi), bi, outs, None, {})
        )
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        r = xa_be_wasm_mchk_insts(insts, 0, xa_air_v_ninsts(insts), bi, in_m, skip, spans, ng, valtbl)
        return xa_be_wasm_mchk_blks(blks, al_wrap((bi + 1)), nb, preds, lend, map_put(outs, bi, nth(0, r)), nth(1, r), nth(2, r), ng, valtbl)

# Build `(cons skip-chk span-chk)` bounds-check plan for a function.
def xa_be_wasm_mchk_plan(blks, infos, nb, scfg, ng, valtbl):
    preds = xa_be_wasm_ssync_preds(infos, 0, nb, {})
    lend = ({} if (scfg is None) else nth(1, scfg))
    return xa_be_wasm_mchk_blks(blks, 0, nb, preds, lend, {}, {}, {}, ng, valtbl)

# True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls.
def xa_be_wasm_inline_mem_p(bi, fx, mc):
    return (
        (
            (
                lambda ilb:
                    (al_bool((not (ilb is None))) and al_bool((not (ilb.get(bi) is None))))
            )(fx.get("in-loop-blks"))
            if (not al_truthy(fx.get("rt-p")))
            else None
        )
        if (not al_truthy(xa_be_wasm_o(mc, "compact")))
        else None
    )

# Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active.
def xa_be_wasm_chk_limit_fx(nb, fx, acc):
    if (al_num_eq(nb, 8) and al_truthy(fx.get("use-tlim8"))):
        return xa_obj_wasm_op(86, xa_obj_wasm_local_get(fx.get("tlim8"), acc))
    else:
        return xa_be_wasm_chk_limit(nb, xa_be_wasm_g_lim(nb), acc)

# Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`).
def xa_be_wasm_addr_inline(base, off, nb, fx, mc, acc):
    ta = fx.get("ta")
    if al_truthy(xa_be_wasm_bias_p(off)):
        r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (lambda __th_7: xa_obj_wasm_op(167, __th_7))(xa_obj_wasm_local_get(ta, __th_6))
                                                    )(xa_be_wasm_oob_br(__th_5))
                                            )(xa_be_wasm_chk_limit_fx(nb, fx, __th_4))
                                    )(xa_obj_wasm_local_tee(ta, __th_3))
                            )(xa_obj_wasm_op(124, __th_2))
                    )(xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), __th_1))
            )(head(r0)),
            tail(r0)
        )
    else:
        r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        r1 = (
            r0
            if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
            else (
                lambda ro:
                    cons(cons(124, head(ro)), tail(ro))
            )(xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0)))
        )
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (lambda __th_7: xa_obj_wasm_op(167, __th_7))(xa_obj_wasm_local_get(ta, __th_6))
                                                    )(xa_be_wasm_oob_br(__th_5))
                                            )(xa_be_wasm_chk_limit_fx(nb, fx, __th_4))
                                    )(xa_obj_wasm_op(125, __th_3))
                            )(xa_obj_wasm_i64_const(4096, __th_2))
                    )(xa_obj_wasm_local_tee(ta, __th_1))
            )(head(r1)),
            tail(r1)
        )

# Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset.
def xa_be_wasm_addrx_inline(base, idx, scale, off, nb, fx, mc, acc):
    ta = fx.get("ta")
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), head(r0))
    sk = (xa_air_v_op_arg1(scale) if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) else 0)
    r2 = (r1 if al_num_eq(sk, 1) else (cons(cons(134, xa_obj_wasm_i64_const(1, head(r1))), tail(r1)) if al_num_eq(sk, 2) else (cons(cons(134, xa_obj_wasm_i64_const(2, head(r1))), tail(r1)) if al_num_eq(sk, 4) else (cons(cons(134, xa_obj_wasm_i64_const(3, head(r1))), tail(r1)) if al_num_eq(sk, 8) else (
        lambda rs:
            cons(cons(126, head(rs)), tail(rs))
    )(xa_be_wasm_op(scale, 126, None, fx, tail(r1), head(r1)))))))
    a2 = cons(124, head(r2))
    if al_truthy(xa_be_wasm_bias_p(off)):
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (lambda __th_7: xa_obj_wasm_op(167, __th_7))(xa_obj_wasm_local_get(ta, __th_6))
                                                    )(xa_be_wasm_oob_br(__th_5))
                                            )(xa_be_wasm_chk_limit_fx(nb, fx, __th_4))
                                    )(xa_obj_wasm_local_tee(ta, __th_3))
                            )(xa_obj_wasm_op(124, __th_2))
                    )(xa_obj_wasm_i64_const((xa_air_v_op_arg1(off) - 4096), __th_1))
            )(a2),
            tail(r2)
        )
    else:
        r3 = (
            cons(a2, tail(r2))
            if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
            else (
                lambda ro:
                    cons(cons(124, head(ro)), tail(ro))
            )(xa_be_wasm_op(off, 126, None, fx, tail(r2), a2))
        )
        return cons(
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (lambda __th_7: xa_obj_wasm_op(167, __th_7))(xa_obj_wasm_local_get(ta, __th_6))
                                                    )(xa_be_wasm_oob_br(__th_5))
                                            )(xa_be_wasm_chk_limit_fx(nb, fx, __th_4))
                                    )(xa_obj_wasm_op(125, __th_3))
                            )(xa_obj_wasm_i64_const(4096, __th_2))
                    )(xa_obj_wasm_local_tee(ta, __th_1))
            )(head(r3)),
            tail(r3)
        )

# Push an already-proven-safe i32 address `(wrap(base) + k) mod 2^32` (zero bounds check, exact for all 64-bit bases).
# local
def xa_be_wasm_unchecked_addr(base, k, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    a1 = xa_obj_wasm_op(167, head(r0))
    return cons((a1 if al_num_eq(k, 0) else xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a1))), tail(r0))

# Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`.
# local
def xa_be_wasm_span_addr(base, k_min, span, fx, mc, acc):
    ta = fx.get("ta")
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    a1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (lambda __th_8: xa_obj_wasm_op(167, __th_8))(xa_obj_wasm_local_get(ta, __th_7))
                                                    )(xa_be_wasm_oob_br(__th_6))
                                            )(xa_be_wasm_chk_span(span, __th_5))
                                    )(xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), __th_4))
                            )(xa_obj_wasm_local_tee(ta, __th_3))
                    )(xa_obj_wasm_op(124, __th_2))
            )(xa_obj_wasm_i64_const((k_min - 4096), __th_1))
    )(head(r0))
    return cons(a1, tail(r0))

# Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops.
def xa_be_wasm_emit_load_opt(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    off = (nth(1, rest) if pairp(tail(rest)) else [sym("imm-i"), 0])
    key = al_wrap((al_wrap((bi * 4294967296)) + ii))
    skip = fx.get("mchk-skip")
    spans = fx.get("mchk-span")
    if ((not (skip is None)) and (not (skip.get(key) is None))):
        r = xa_be_wasm_unchecked_addr(nth(0, rest), xa_air_v_op_arg1(off), fx, mc, acc)
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
            tail(r)
        )
    elif ((not (spans is None)) and (not (spans.get(key) is None))):
        sp = spans.get(key)
        r = xa_be_wasm_span_addr(nth(0, rest), head(sp), tail(sp), fx, mc, acc)
        mo = (4096 + (xa_air_v_op_arg1(off) - head(sp)))
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, mo, head(r))
            ),
            tail(r)
        )
    elif al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)):
        r = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
            ),
            tail(r)
        )
    else:
        return xa_be_wasm_emit_load(ins, fx, mc, acc)

# Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops.
def xa_be_wasm_emit_store_opt(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    off = nth(1, rest)
    vop = nth(2, rest)
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    key = al_wrap((al_wrap((bi * 4294967296)) + ii))
    skip = fx.get("mchk-skip")
    if ((not (skip is None)) and (not (skip.get(key) is None))):
        r0 = xa_be_wasm_unchecked_addr(nth(0, rest), xa_air_v_op_arg1(off), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
    elif al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)):
        r0 = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    else:
        return xa_be_wasm_emit_store(ins, fx, mc, acc)

# Optimized `l.loadx` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
def xa_be_wasm_emit_loadx_opt(ins, bi, fx, mc, acc):
    if (not al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))):
        return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)
    else:
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        d = head(xa_air_inst_dsts(ins))
        mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
        off = (nth(3, rest) if (xa_list_len(rest) >= 4) else [sym("imm-i"), 0])
        r = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
            ),
            tail(r)
        )

# Optimized `l.storex` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
def xa_be_wasm_emit_storex_opt(ins, bi, fx, mc, acc):
    if (not al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc))):
        return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)
    else:
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        n = xa_list_len(rest)
        vop = nth(al_wrap((n - 1)), rest)
        off = (nth(3, rest) if (n >= 5) else [sym("imm-i"), 0])
        mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
        r0 = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))

# Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
# Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
def xa_be_wasm_emit_call_inline(ins, bi, fx, mc, acc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    nm = xa_air_v_callee_name(args)
    ds = xa_air_inst_dsts(ins)
    vw_p = al_equal(nm, "rt_w1d_vec_writable")
    in_p = al_equal(nm, "rt_w1d_in_nursery")
    if (al_equal(op, "call.rt") and
        (al_truthy(vw_p) or al_truthy(in_p)) and
        al_num_eq(xa_list_len(args), 2) and
        pairp(ds) and
        (tail(ds) is None) and
        (not al_truthy(xa_be_wasm_o(mc, "compact"))) and
        (not al_truthy(fx.get("rt-p")))):
        ta = fx.get("ta")
        tb = fx.get("tb")
        b0 = xa_be_wasm_tc_base()
        ns = (b0 + nth(0, xa_air_tc_slot_info("nursery-start")))
        ab = (b0 + nth(0, xa_air_tc_slot_info("arena-base")))
        ne = (b0 + nth(0, xa_air_tc_slot_info("nursery-end")))
        ad = (b0 + nth(0, xa_air_tc_slot_info("arena-depth")))
        os = (b0 + nth(0, xa_air_tc_slot_info("old-start")))
        ob = (b0 + nth(0, xa_air_tc_slot_info("old-bump")))
        r0 = xa_be_wasm_op(nth(1, args), 126, None, fx, mc, acc)
        a_nur = xa_be_wasm_asm(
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
        )
        a_res = (
            xa_obj_wasm_op(173, a_nur)
            if al_truthy(in_p)
            else xa_be_wasm_asm(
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
        )
        return cons(xa_be_wasm_set(xa_air_v_dst_name(head(ds)), 126, fx, a_res), tail(r0))
    else:
        return None

