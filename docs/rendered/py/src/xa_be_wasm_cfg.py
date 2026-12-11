# [Alien pure view (python) | 155 fns, 0 structs | 4 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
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
        al_equal(op, "l.store.wb") or
        al_equal(op, "call") or
        al_equal(op, "call.u") or
        al_equal(op, "call.clo")):
        return True
    elif al_equal(op, "call.rt"):
        nm = xa_air_v_callee_name(xa_air_inst_args(ins))
        return al_bool((not (al_equal(nm, "rt_w1d_vec_writable") or al_equal(nm, "rt_w1d_in_nursery"))))
    else:
        return None

# Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated).
# local
def xa_be_wasm_mchk_xkey(bnm, inm, sc):
    return (str(bnm) + (bytes_byte(0) + (str(inm) + (bytes_byte(0) + str(sc)))))

# Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`.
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
            return [str(xa_air_v_op_arg1(bop)), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), True]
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
            return [str(xa_air_v_op_arg1(bop)), xa_air_v_op_arg1(off), xa_be_wasm_mem_width(mty), None]
        else:
            return None
    elif al_equal(op, "l.loadx"):
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        bop = nth(0, rest)
        iop = nth(1, rest)
        sop = nth(2, rest)
        off = (nth(3, rest) if (xa_list_len(rest) >= 4) else [sym("imm-i"), 0])
        d = head(xa_air_inst_dsts(ins))
        mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) and
            al_eq(xa_air_v_op_tag(iop), sym("var")) and
            al_eq(xa_air_v_op_tag(sop), sym("imm-i")) and
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) and
            (xa_air_v_op_arg1(off) >= -2147483648) and
            (xa_air_v_op_arg1(off) <= 2147483647)):
            return [
                xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(bop), xa_air_v_op_arg1(iop), xa_air_v_op_arg1(sop)),
                xa_air_v_op_arg1(off),
                xa_be_wasm_mem_width(mty),
                None
            ]
        else:
            return None
    elif al_equal(op, "l.storex"):
        args = xa_air_inst_args(ins)
        ty = xa_be_wasm_imm_type(args)
        rest = (args if (ty is None) else tail(args))
        n = xa_list_len(rest)
        bop = nth(0, rest)
        iop = nth(1, rest)
        sop = nth(2, rest)
        off = (nth(3, rest) if (n >= 5) else [sym("imm-i"), 0])
        vop = nth(al_wrap((n - 1)), rest)
        mty = (xa_be_wasm_tyname(xa_air_v_op_type(vop, valtbl)) if (ty is None) else ty)
        if (al_eq(xa_air_v_op_tag(bop), sym("var")) and
            al_eq(xa_air_v_op_tag(iop), sym("var")) and
            al_eq(xa_air_v_op_tag(sop), sym("imm-i")) and
            al_eq(xa_air_v_op_tag(off), sym("imm-i")) and
            (xa_air_v_op_arg1(off) >= -2147483648) and
            (xa_air_v_op_arg1(off) <= 2147483647)):
            return [
                xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(bop), xa_air_v_op_arg1(iop), xa_air_v_op_arg1(sop)),
                xa_air_v_op_arg1(off),
                xa_be_wasm_mem_width(mty),
                None
            ]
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

# Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops).
# local
def xa_be_wasm_unchecked_addr(base, k, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    a1 = xa_obj_wasm_op(167, head(r0))
    return cons(
        (a1 if ((k >= 0) and (k <= 4096)) else xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a1))),
        tail(r0)
    )

# Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`.
# local
def xa_be_wasm_unchecked_moff(k):
    if ((k >= 0) and (k <= 4096)):
        return k
    else:
        return 0

# Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096).
# local
def xa_be_wasm_unchecked_addrx(base, idx, scale, k, fx, mc, acc):
    r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
    a0 = xa_obj_wasm_op(167, head(r0))
    r1 = xa_be_wasm_op(idx, 126, None, fx, tail(r0), a0)
    a1 = xa_obj_wasm_op(167, head(r1))
    sk = (xa_air_v_op_arg1(scale) if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) else 0)
    a2 = (a1 if al_num_eq(sk, 1) else (xa_obj_wasm_op(116, xa_obj_wasm_i32_const(1, a1)) if al_num_eq(sk, 2) else (xa_obj_wasm_op(116, xa_obj_wasm_i32_const(2, a1)) if al_num_eq(sk, 4) else (xa_obj_wasm_op(116, xa_obj_wasm_i32_const(3, a1)) if al_num_eq(sk, 8) else xa_obj_wasm_op(108, xa_obj_wasm_i32_const(sk, a1))))))
    a3 = xa_obj_wasm_op(106, a2)
    return cons(
        (a3 if ((k >= 0) and (k <= 4096)) else xa_obj_wasm_op(106, xa_obj_wasm_i32_const(k, a3))),
        tail(r1)
    )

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
        k = xa_air_v_op_arg1(off)
        r = xa_be_wasm_unchecked_addr(nth(0, rest), k, fx, mc, acc)
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r))
            ),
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
        k = xa_air_v_op_arg1(off)
        r0 = xa_be_wasm_unchecked_addr(nth(0, rest), k, fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r1)), tail(r1))
    elif al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)):
        r0 = xa_be_wasm_addr_inline(nth(0, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    else:
        return xa_be_wasm_emit_store(ins, fx, mc, acc)

# Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
def xa_be_wasm_emit_loadx_opt(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    off = (nth(3, rest) if (xa_list_len(rest) >= 4) else [sym("imm-i"), 0])
    key = al_wrap((al_wrap((bi * 4294967296)) + ii))
    skip = fx.get("mchk-skip")
    if ((not (skip is None)) and (not (skip.get(key) is None))):
        k = xa_air_v_op_arg1(off)
        r = xa_be_wasm_unchecked_addrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx, mc, acc)
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                xa_be_wasm_mem_vt(mty),
                fx,
                xa_be_wasm_load_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r))
            ),
            tail(r)
        )
    elif al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)):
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
    else:
        return xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc)

# Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
def xa_be_wasm_emit_storex_opt(ins, bi, ii, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    n = xa_list_len(rest)
    vop = nth(al_wrap((n - 1)), rest)
    off = (nth(3, rest) if (n >= 5) else [sym("imm-i"), 0])
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    key = al_wrap((al_wrap((bi * 4294967296)) + ii))
    skip = fx.get("mchk-skip")
    if ((not (skip is None)) and (not (skip.get(key) is None))):
        k = xa_air_v_op_arg1(off)
        r0 = xa_be_wasm_unchecked_addrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_unchecked_moff(k), head(r1)), tail(r1))
    elif al_truthy(xa_be_wasm_inline_mem_p(bi, fx, mc)):
        r0 = xa_be_wasm_addrx_inline(nth(0, rest), nth(1, rest), nth(2, rest), off, xa_be_wasm_mem_width(mty), fx, mc, acc)
        r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
        return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
    else:
        return xa_be_wasm_emit_storex_diet(ins, fx, mc, acc)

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

# Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`.
# local
def xa_be_wasm_q_need_list(xs, d, stk):
    if (xs is None):
        return stk
    else:
        return xa_be_wasm_q_need_list(tail(xs), d, cons(cons(al_wrap((d + 1)), head(xs)), stk))

# Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward.
# local
def xa_be_wasm_q_need_vec(xs, k, stk):
    if (xs is None):
        return stk
    else:
        return xa_be_wasm_q_need_vec(tail(xs), al_wrap((k + 1)), cons(cons(k, head(xs)), stk))

# Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed).
def xa_be_wasm_q_vec_fill(rev_elems, d, i, rest):
    if (rev_elems is None):
        return rest
    else:
        return xa_be_wasm_q_vec_fill(tail(rev_elems), d, al_wrap((i - 1)), cons([sym("visit"), al_wrap((d + 1)), head(rev_elems)], cons([sym("vset"), d, i], rest)))

# Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity.
def xa_be_wasm_q_check_cap(nslots, mc):
    need = al_wrap((8 * al_wrap((nslots + 2))))
    avail = al_wrap((al_wrap((xa_be_wasm_shadow_hi(mc) - xa_be_wasm_shadow_soft())) - 16384))
    if (need > avail):
        raise RuntimeError(("unsupported on wasm32: quoted literal requires " + str(nslots) + " startup shadow slots (exceeds shadow stack capacity)"))
    else:
        return True

# Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`.
# local
def xa_be_wasm_q_need_loop(stk, mx):
    if (stk is None):
        return mx
    else:
        top = head(stk)
        d = head(top)
        qv = tail(top)
        rem = tail(stk)
        mx1 = (al_wrap((d + 1)) if (al_wrap((d + 1)) > mx) else mx)
        if (pairp(qv) and al_eq(head(qv), sym("__xa_vec_lit"))):
            n = xa_list_len(tail(qv))
            if (n >= 32):
                mx2 = (al_wrap((d + 2)) if (al_wrap((d + 2)) > mx1) else mx1)
                return xa_be_wasm_q_need_loop(xa_be_wasm_q_need_list(tail(qv), d, rem), mx2)
            else:
                need = al_wrap((al_wrap((d + n)) + 1))
                mx2 = (need if (need > mx1) else mx1)
                return xa_be_wasm_q_need_loop(xa_be_wasm_q_need_vec(tail(qv), al_wrap((d + 1)), rem), mx2)
        elif (pairp(qv) and al_eq(head(qv), sym("__xa_map_lit"))):
            return xa_be_wasm_q_need_loop(cons(cons(al_wrap((d + 1)), tail(qv)), rem), mx1)
        elif pairp(qv):
            sp = xa_qpair_split(qv, None)
            return xa_be_wasm_q_need_loop(cons(cons(d, tail(sp)), xa_be_wasm_q_need_list(head(sp), d, rem)), mx1)
        else:
            return xa_be_wasm_q_need_loop(rem, mx1)

# Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`.
def xa_be_wasm_q_need_slots(quos):
    return xa_be_wasm_q_need_all(quos, 16)

# Accumulate peak shadow-slot count across quote entries `quos` into `mx`.
# local
def xa_be_wasm_q_need_all(quos, mx):
    if (quos is None):
        return mx
    else:
        return xa_be_wasm_q_need_all(tail(quos), xa_be_wasm_q_need_loop([cons(0, tail(head(quos)))], mx))

# Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
# `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
# local
def xa_be_wasm_qs_src_word(lbl, tag, st):
    hit = (al_at(st, 1)).get(lbl)
    if (hit is None):
        idx = al_at(st, 3)
        if (idx >= 536870912):
            raise RuntimeError("xa-be-wasm-qs: source table exceeds 29-bit index limit")
        else:
            st1 = map_put(map_put(map_put(st, 1, map_put(al_at(st, 1), lbl, idx)), 2, cons(lbl, al_at(st, 2))), 3, al_wrap((idx + 1)))
            return cons((al_wrap((idx << 3)) | tag), st1)
    else:
        return cons((al_wrap((hit << 3)) | tag), st)

# Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes.
# local
def xa_be_wasm_qs_wide_word(x, st):
    hit = (al_at(st, 4)).get(x)
    if (not (hit is None)):
        return xa_be_wasm_qs_src_word(hit, 2, st)
    else:
        wi = al_at(st, 6)
        lbl = xa_obj_sym("xqw_", wi, al_at(st, 0))
        st1 = map_put(map_put(map_put(st, 4, map_put(al_at(st, 4), x, lbl)), 5, cons(cons(lbl, (x * 8)), al_at(st, 5))), 6, al_wrap((wi + 1)))
        return xa_be_wasm_qs_src_word(lbl, 2, st1)

# Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`.
# local
def xa_be_wasm_qs_f64_word(x, st):
    bits = xa_be_a64_f64_to_bits(x)
    hit = (al_at(st, 7)).get(bits)
    if (not (hit is None)):
        return xa_be_wasm_qs_src_word(hit, 5, st)
    else:
        fi = al_at(st, 9)
        lbl = xa_obj_sym("xbw_qsf64_", fi, al_at(st, 0))
        st1 = map_put(map_put(map_put(st, 7, map_put(al_at(st, 7), bits, lbl)), 8, cons(cons(lbl, bits), al_at(st, 8))), 9, al_wrap((fi + 1)))
        return xa_be_wasm_qs_src_word(lbl, 5, st1)

# Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`.
# local
def xa_be_wasm_qs_enc_atom(x, st):
    if (x is None):
        return cons(7, st)
    elif f64p(x):
        return xa_be_wasm_qs_f64_word(x, st)
    elif numberp(x):
        if ((x >= -268435456) and (x <= 268435455)):
            w0 = al_wrap((x * 8))
            return cons(((w0 + 4294967296) if (w0 < 0) else w0), st)
        elif al_truthy(xa_be_a64_fixnum_fits(x)):
            return xa_be_wasm_qs_wide_word(x, st)
        else:
            pr = xa_cmod_intern_big(number_to_string(x), al_at(st, 0))
            return xa_be_wasm_qs_src_word(xa_obj_sym("xbig_", head(pr), tail(pr)), 2, map_put(st, 0, tail(pr)))
    elif stringp(x):
        if al_num_eq(al_len(x), 0):
            return xa_be_wasm_qs_src_word("rt_val_empty_str", 2, st)
        else:
            pr = xa_cmod_intern_str(x, al_at(st, 0))
            return xa_be_wasm_qs_src_word(xa_obj_sym("xstr_", head(pr), tail(pr)), 4, map_put(st, 0, tail(pr)))
    else:
        low = string_downcase(str(x))
        if al_equal(low, "t"):
            return xa_be_wasm_qs_src_word("rt_val_t", 2, st)
        else:
            pr = xa_cmod_intern_sym(low, al_at(st, 0))
            return xa_be_wasm_qs_src_word(xa_obj_sym("xsym_", head(pr), tail(pr)), 2, map_put(st, 0, tail(pr)))

# Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
# local
def xa_be_wasm_qs_push_cell(car_w, cdr_w, acc):
    if (cdr_w < 268435456):
        return cons(bytes_u64((car_w | al_wrap((cdr_w << 32)))), acc)
    else:
        return cons(bytes_u32(cdr_w), cons(bytes_u32(car_w), acc))

# Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`.
# local
def xa_be_wasm_qs_intern_pair(car_w, cdr_w, st):
    fast_p = (al_bool((car_w < 1073741824)) and al_bool((cdr_w < 1073741824)))
    k = ((al_wrap((car_w << 30)) | cdr_w) if al_truthy(fast_p) else ((car_w * 4294967296) + cdr_w))
    slot = (10 if al_truthy(fast_p) else 11)
    tbl = al_at(st, slot)
    hit = tbl.get(k)
    if (not (hit is None)):
        return cons((al_wrap((hit << 3)) | 1), st)
    else:
        idx = al_at(st, 13)
        if (idx >= 536870912):
            raise RuntimeError("xa-be-wasm-qs: static DAG exceeds 29-bit cell limit")
        else:
            b1 = xa_be_wasm_qs_push_cell(car_w, cdr_w, al_at(st, 12))
            st1 = map_put(map_put(map_put(st, slot, map_put(tbl, k, idx)), 12, b1), 13, al_wrap((idx + 1)))
            return cons((al_wrap((idx << 3)) | 1), st1)

# Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`.
# local
def xa_be_wasm_qs_hc_loop(stk, w_stk, st):
    if (stk is None):
        return cons((head(w_stk) >> 3), st)
    else:
        top = head(stk)
        rem = tail(stk)
        if al_num_eq(head(top), 0):
            x = tail(top)
            if pairp(x):
                return xa_be_wasm_qs_hc_loop(cons(cons(0, head(x)), cons(cons(0, tail(x)), cons(cons(1, None), rem))), w_stk, st)
            else:
                r = xa_be_wasm_qs_enc_atom(x, st)
                return xa_be_wasm_qs_hc_loop(rem, cons(head(r), w_stk), tail(r))
        else:
            cdr_w = head(w_stk)
            car_w = head(tail(w_stk))
            r = xa_be_wasm_qs_intern_pair(car_w, cdr_w, st)
            return xa_be_wasm_qs_hc_loop(rem, cons(head(r), tail(tail(w_stk))), tail(r))

# Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`.
# local
def xa_be_wasm_qs_images_loop(sq, roots_rev, st):
    if (sq is None):
        return cons(reverse(roots_rev), st)
    else:
        ent = head(sq)
        r = xa_be_wasm_qs_hc_loop([cons(0, tail(ent))], None, st)
        return xa_be_wasm_qs_images_loop(tail(sq), cons(cons(head(ent), head(r)), roots_rev), tail(r))

# Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`.
# local
def xa_be_wasm_qs_wide_items(ws, acc):
    if (ws is None):
        return acc
    else:
        w = head(ws)
        return xa_be_wasm_qs_wide_items(tail(ws), cons([48, xa_qs_word_bytes(tail(w))], cons([0, head(w)], acc)))

# Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`.
# local
def xa_be_wasm_qs_f64_items(fs, acc):
    if (fs is None):
        return acc
    else:
        f = head(fs)
        return xa_be_wasm_qs_f64_items(tail(fs), cons([46, tail(f)], cons([46, 4312], cons([0, head(f)], cons([50], acc)))))

# Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`.
# local
def xa_be_wasm_qs_root_items(roots, mod, acc):
    if (roots is None):
        return acc
    else:
        r = head(roots)
        return xa_be_wasm_qs_root_items(tail(roots), mod, cons([47, xa_obj_sym("xq_", head(r), mod)], cons([46, al_wrap((al_wrap((tail(r) * 24)) + 1))], acc)))

# Build Wasm32 static-quote DAG plan for live quotes `lquos`.
# Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
def xa_be_wasm_qs_build(lquos, mc):
    sq = xa_qs_static_quos(lquos, None)
    if (sq is None):
        return [lquos, None, None, 0, 0, mc]
    else:
        sqm = xa_be_wasm_qs_qid_map(sq, {})
        equos = xa_qs_eager_quos(lquos, sqm, None)
        st0 = [mc.get("cmod"), {}, None, 0, {}, None, 0, {}, None, 0, {}, {}, None, 0]
        res = xa_be_wasm_qs_images_loop(sq, None, st0)
        roots = head(res)
        st = tail(res)
        mod = al_at(st, 0)
        ncells = al_at(st, 13)
        nroots = xa_list_len(roots)
        bss_bytes = (al_wrap((al_wrap((ncells * 24)) + 15)) & -16)
        packed = bytes_concat(reverse(al_at(st, 12)))
        qbss = [[49, bss_bytes], [0, "xa_qs_cells"], [51]]
        qdata = (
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
                                                                (
                                                                    lambda __th_8:
                                                                        (lambda __th_9: cons([48, packed], __th_9))(cons([0, "xqp_all"], __th_8))
                                                                )(xa_be_wasm_qs_root_items(roots, mod, __th_7))
                                                        )(cons([0, "xa_qs_roots"], __th_6))
                                                )(xa_qs_src_items(reverse(al_at(st, 2)), __th_5))
                                        )(cons([0, "xa_qs_src"], __th_4))
                                )(cons([50], __th_3))
                        )(xa_be_wasm_qs_f64_items(reverse(al_at(st, 8)), __th_2))
                )(xa_be_wasm_qs_wide_items(reverse(al_at(st, 5)), __th_1))
        )([[50]])
        return [equos, qbss, qdata, ncells, nroots, map_put(mc, "cmod", mod)]

# Build QID lookup map for static quote entries `sq`.
# local
def xa_be_wasm_qs_qid_map(sq, m):
    if (sq is None):
        return m
    else:
        return xa_be_wasm_qs_qid_map(tail(sq), map_put(m, head(head(sq)), True))

# Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
# Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
# local
def xa_be_wasm_qs_unpack_field(src_off, dst_off, acc):
    __th_1 = acc
    __th_2 = xa_obj_wasm_local_get(6, __th_1)
    __th_3 = xa_obj_wasm_local_get(1, __th_2)
    __th_4 = xa_obj_wasm_mem(40, 2, src_off, __th_3)
    __th_5 = xa_obj_wasm_local_tee(7, __th_4)
    __th_6 = xa_obj_wasm_i32_const(7, __th_5)
    __th_7 = xa_obj_wasm_op(113, __th_6)
    __th_8 = xa_obj_wasm_local_tee(8, __th_7)
    __th_9 = xa_obj_wasm_i32_const(1, __th_8)
    __th_10 = xa_obj_wasm_op(70, __th_9)
    __th_11 = xa_obj_wasm_if(126, __th_10)
    __th_12 = xa_obj_wasm_local_get(0, __th_11)
    __th_13 = xa_obj_wasm_local_get(7, __th_12)
    __th_14 = xa_obj_wasm_i32_const(3, __th_13)
    __th_15 = xa_obj_wasm_op(118, __th_14)
    __th_16 = xa_obj_wasm_i32_const(24, __th_15)
    __th_17 = xa_obj_wasm_op(108, __th_16)
    __th_18 = xa_obj_wasm_op(106, __th_17)
    __th_19 = xa_obj_wasm_op(173, __th_18)
    __th_20 = xa_obj_wasm_i64_const(1, __th_19)
    __th_21 = xa_obj_wasm_op(132, __th_20)
    __th_22 = xa_obj_wasm_else(__th_21)
    __th_23 = xa_obj_wasm_local_get(8, __th_22)
    __th_24 = xa_obj_wasm_i32_const(2, __th_23)
    __th_25 = xa_obj_wasm_op(70, __th_24)
    __th_26 = xa_obj_wasm_if(126, __th_25)
    __th_27 = xa_obj_wasm_local_get(3, __th_26)
    __th_28 = xa_obj_wasm_local_get(7, __th_27)
    __th_29 = xa_obj_wasm_i32_const(-8, __th_28)
    __th_30 = xa_obj_wasm_op(113, __th_29)
    __th_31 = xa_obj_wasm_op(106, __th_30)
    __th_32 = xa_obj_wasm_mem(40, 2, 0, __th_31)
    __th_33 = xa_obj_wasm_mem(41, 3, 0, __th_32)
    __th_34 = xa_obj_wasm_else(__th_33)
    __th_35 = xa_obj_wasm_local_get(8, __th_34)
    __th_36 = xa_obj_wasm_i32_const(4, __th_35)
    __th_37 = xa_obj_wasm_op(70, __th_36)
    __th_38 = xa_obj_wasm_if(126, __th_37)
    __th_39 = xa_obj_wasm_local_get(3, __th_38)
    __th_40 = xa_obj_wasm_local_get(7, __th_39)
    __th_41 = xa_obj_wasm_i32_const(-8, __th_40)
    __th_42 = xa_obj_wasm_op(113, __th_41)
    __th_43 = xa_obj_wasm_op(106, __th_42)
    __th_44 = xa_obj_wasm_mem(40, 2, 0, __th_43)
    __th_45 = xa_obj_wasm_op(173, __th_44)
    __th_46 = xa_obj_wasm_i64_const(2, __th_45)
    __th_47 = xa_obj_wasm_op(132, __th_46)
    __th_48 = xa_obj_wasm_else(__th_47)
    __th_49 = xa_obj_wasm_local_get(8, __th_48)
    __th_50 = xa_obj_wasm_i32_const(5, __th_49)
    __th_51 = xa_obj_wasm_op(70, __th_50)
    __th_52 = xa_obj_wasm_if(126, __th_51)
    __th_53 = xa_obj_wasm_local_get(3, __th_52)
    __th_54 = xa_obj_wasm_local_get(7, __th_53)
    __th_55 = xa_obj_wasm_i32_const(-8, __th_54)
    __th_56 = xa_obj_wasm_op(113, __th_55)
    __th_57 = xa_obj_wasm_op(106, __th_56)
    __th_58 = xa_obj_wasm_mem(40, 2, 0, __th_57)
    __th_59 = xa_obj_wasm_op(173, __th_58)
    __th_60 = xa_obj_wasm_i64_const(5, __th_59)
    __th_61 = xa_obj_wasm_op(132, __th_60)
    __th_62 = xa_obj_wasm_else(__th_61)
    __th_63 = xa_obj_wasm_local_get(7, __th_62)
    __th_64 = xa_obj_wasm_op(172, __th_63)
    __th_65 = xa_obj_wasm_end(__th_64)
    __th_66 = xa_obj_wasm_end(__th_65)
    __th_67 = xa_obj_wasm_end(__th_66)
    __th_68 = xa_obj_wasm_end(__th_67)
    return xa_obj_wasm_mem(55, 3, dst_off, __th_68)

# Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs).
def xa_be_wasm_qs_unpack_body():
    a0 = (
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
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (lambda __th_12: xa_obj_wasm_mem(55, 3, 0, __th_12))(xa_obj_wasm_i64_const(6152, __th_11))
                                                                                    )(xa_obj_wasm_local_get(6, __th_10))
                                                                            )(xa_obj_wasm_br_if(1, __th_9))
                                                                    )(xa_obj_wasm_op(69, __th_8))
                                                            )(xa_obj_wasm_local_get(9, __th_7))
                                                    )(xa_obj_wasm_loop(64, __th_6))
                                            )(xa_obj_wasm_block(64, __th_5))
                                    )(xa_obj_wasm_local_set(9, __th_4))
                            )(xa_obj_wasm_local_get(2, __th_3))
                    )(xa_obj_wasm_local_set(6, __th_2))
            )(xa_obj_wasm_local_get(0, __th_1))
    )(None)
    a1 = xa_be_wasm_qs_unpack_field(4, 16, xa_be_wasm_qs_unpack_field(0, 8, a0))
    a2 = (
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
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda __th_30:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda __th_31:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda __th_32:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda __th_33:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda __th_34:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda __th_35:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda __th_36:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda __th_37:
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                lambda __th_38:
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        lambda __th_39:
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                lambda __th_40:
                                                                                                                                                                                                                                                                                                                                    (lambda __th_41: xa_obj_wasm_end(__th_41))(xa_obj_wasm_end(__th_40))
                                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_br(0, __th_39))
                                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_local_set(9, __th_38))
                                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_op(107, __th_37))
                                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_i32_const(1, __th_36))
                                                                                                                                                                                                                                                                                            )(xa_obj_wasm_local_get(9, __th_35))
                                                                                                                                                                                                                                                                                    )(xa_obj_wasm_local_set(4, __th_34))
                                                                                                                                                                                                                                                                            )(xa_obj_wasm_op(106, __th_33))
                                                                                                                                                                                                                                                                    )(xa_obj_wasm_i32_const(16, __th_32))
                                                                                                                                                                                                                                                            )(xa_obj_wasm_local_get(4, __th_31))
                                                                                                                                                                                                                                                    )(xa_obj_wasm_mem(55, 3, 0, __th_30))
                                                                                                                                                                                                                                            )(xa_obj_wasm_op(173, __th_29))
                                                                                                                                                                                                                                    )(xa_obj_wasm_op(106, __th_28))
                                                                                                                                                                                                                            )(xa_obj_wasm_mem(40, 2, 0, __th_27))
                                                                                                                                                                                                                    )(xa_obj_wasm_local_get(4, __th_26))
                                                                                                                                                                                                            )(xa_obj_wasm_local_get(0, __th_25))
                                                                                                                                                                                                    )(xa_obj_wasm_mem(40, 2, 8, __th_24))
                                                                                                                                                                                            )(xa_obj_wasm_local_get(4, __th_23))
                                                                                                                                                                                    )(xa_obj_wasm_br_if(1, __th_22))
                                                                                                                                                                            )(xa_obj_wasm_op(69, __th_21))
                                                                                                                                                                    )(xa_obj_wasm_local_get(9, __th_20))
                                                                                                                                                            )(xa_obj_wasm_loop(64, __th_19))
                                                                                                                                                    )(xa_obj_wasm_block(64, __th_18))
                                                                                                                                            )(xa_obj_wasm_local_set(9, __th_17))
                                                                                                                                    )(xa_obj_wasm_local_get(5, __th_16))
                                                                                                                            )(xa_obj_wasm_end(__th_15))
                                                                                                                    )(xa_obj_wasm_end(__th_14))
                                                                                                            )(xa_obj_wasm_br(0, __th_13))
                                                                                                    )(xa_obj_wasm_local_set(9, __th_12))
                                                                                            )(xa_obj_wasm_op(107, __th_11))
                                                                                    )(xa_obj_wasm_i32_const(1, __th_10))
                                                                            )(xa_obj_wasm_local_get(9, __th_9))
                                                                    )(xa_obj_wasm_local_set(6, __th_8))
                                                            )(xa_obj_wasm_op(106, __th_7))
                                                    )(xa_obj_wasm_i32_const(24, __th_6))
                                            )(xa_obj_wasm_local_get(6, __th_5))
                                    )(xa_obj_wasm_local_set(1, __th_4))
                            )(xa_obj_wasm_op(106, __th_3))
                    )(xa_obj_wasm_i32_const(8, __th_2))
            )(xa_obj_wasm_local_get(1, __th_1))
    )(a1)
    return [[127, 127, 127, 127], a2]

# Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`.
# local
def xa_be_wasm_dw_str(s, st):
    hit = (nth(0, st)).get(s)
    if (not (hit is None)):
        return cons(hit, st)
    else:
        pos = nth(2, st)
        cs = xa_dw_cstr(s)
        st1 = [map_put(nth(0, st), s, pos), cons(cs, nth(1, st)), al_wrap((pos + al_len(cs)))]
        return cons(pos, st1)

# Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set.
# local
def xa_be_wasm_dw_user_set(i, end, remap, m):
    if (i >= end):
        return m
    else:
        ni = remap.get(i)
        return xa_be_wasm_dw_user_set(al_wrap((i + 1)), end, remap, (m if (ni is None) else map_put(m, ni, True)))

# Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved.
# local
def xa_be_wasm_dw_fl(nm, lmap):
    k = xa_dw_line_key(nm)
    h = lmap.get(nm)
    if (h is None):
        return lmap.get(k)
    else:
        return h

# Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions.
# local
def xa_be_wasm_dw_subs(spans, names, drows, user_set, lmap, idx, acc):
    if (spans is None):
        return reverse(acc)
    else:
        sp = head(spans)
        low = head(sp)
        sz = tail(sp)
        nm = (head(names) if pairp(names) else None)
        stmts = (head(drows) if pairp(drows) else None)
        fl = (
            xa_be_wasm_dw_fl(nm, lmap)
            if ((not (user_set.get(idx) is None)) and stringp(nm) and (sz > 0))
            else None
        )
        return xa_be_wasm_dw_subs(tail(spans), (tail(names) if pairp(names) else None), (tail(drows) if pairp(drows) else None), user_set, lmap, al_wrap((idx + 1)), (acc if (fl is None) else cons([nm, head(fl), tail(fl), low, sz, stmts], acc)))

# Compute `(cons min-low max-end)` across subprogram records `subs`.
# local
def xa_be_wasm_dw_bounds(subs, lo, hi):
    if (subs is None):
        return cons(lo, hi)
    else:
        s = head(subs)
        a = nth(3, s)
        b = al_wrap((a + nth(4, s)))
        return xa_be_wasm_dw_bounds(tail(subs), (a if (a < lo) else lo), (b if (b > hi) else hi))

# Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs).
# local
def xa_be_wasm_dw_abbrev():
    return xa_dw_join(
        [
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

# Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`.
# local
def xa_be_wasm_dw_sub_dies(subs, st, acc):
    if (subs is None):
        return cons(reverse(acc), st)
    else:
        s = head(subs)
        sr = xa_be_wasm_dw_str(nth(0, s), st)
        die = xa_dw_join(
            [
                xa_dw_u8(2),
                xa_dw_u32(head(sr)),
                xa_dw_u32(nth(1, s)),
                xa_dw_u32(nth(2, s)),
                xa_dw_u32(nth(3, s)),
                xa_dw_u32(nth(4, s))
            ]
        )
        return xa_be_wasm_dw_sub_dies(tail(subs), tail(sr), cons(die, acc))

# Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list.
# local
def xa_be_wasm_dw_line_stmts(stmts, sz, cur_rel, cur_file, cur_line, acc):
    if (stmts is None):
        return cons(cur_rel, acc)
    else:
        r = head(stmts)
        ro = head(r)
        src = tail(r)
        f = xa_dws_src_file(src)
        l = xa_dws_src_line(src)
        if ((ro <= cur_rel) or
            (ro >= sz) or
            (f <= 0) or
            (l <= 0) or
            (al_num_eq(f, cur_file) and al_num_eq(l, cur_line))):
            return xa_be_wasm_dw_line_stmts(tail(stmts), sz, cur_rel, cur_file, cur_line, acc)
        else:
            a1 = (acc if al_num_eq(f, cur_file) else cons(xa_dw_uleb(f), cons(xa_dw_u8(4), acc)))
            a2 = (
                a1
                if al_num_eq(l, cur_line)
                else cons(xa_dw_sleb(al_wrap((l - cur_line))), cons(xa_dw_u8(3), a1))
            )
            a3 = cons(xa_dw_u8(1), cons(xa_dw_uleb(al_wrap((ro - cur_rel))), cons(xa_dw_u8(2), a2)))
            return xa_be_wasm_dw_line_stmts(tail(stmts), sz, ro, f, l, a3)

# Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs).
# local
def xa_be_wasm_dw_line_seqs(subs, acc):
    if (subs is None):
        return xa_dw_join(reverse(acc))
    else:
        s = head(subs)
        f = nth(1, s)
        l = nth(2, s)
        low = nth(3, s)
        sz = nth(4, s)
        stmts = nth(5, s)
        a0 = cons(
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
        )
        sr = xa_be_wasm_dw_line_stmts(stmts, sz, 0, f, l, a0)
        a1 = cons(
            xa_dw_u8(1),
            cons(
                xa_dw_u8(1),
                cons(xa_dw_u8(0), cons(xa_dw_uleb(al_wrap((sz - head(sr)))), cons(xa_dw_u8(2), tail(sr))))
            )
        )
        return xa_be_wasm_dw_line_seqs(tail(subs), a1)

# Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`.
# local
def xa_be_wasm_dw_line(subs, usrcs):
    files = (["<alien>"] if (usrcs is None) else usrcs)
    pro = xa_dw_join(
        [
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
    )
    prog = xa_be_wasm_dw_line_seqs(subs, None)
    ulen = al_wrap((al_wrap((6 + al_len(pro))) + al_len(prog)))
    return xa_dw_join([xa_dw_u32(ulen), xa_dw_u16(4), xa_dw_u32(al_len(pro)), pro, prog])

# Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
# when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
# !caps: (!fs-ro !try)
def xa_be_wasm_dwarf_customs(funcs, all_names, dbg_rows, nimp, u_start, u_end, remap, dbg):
    if (dbg is None):
        return None
    else:
        disp = xa_dw_display(dbg)
        cdir = al_at(disp, 0)
        usrcs = al_at(disp, 1)
        scan = xa_dw_scan_sources(nth(1, dbg))
        lmap = al_at(scan, 0)
        spans = xa_obj_wasm_code_spans(funcs)
        kept = xa_be_wasm_keep_names(all_names, 0, remap, None)
        fnames = xa_be_wasm_drop_n(kept, nimp)
        uset = xa_be_wasm_dw_user_set(u_start, u_end, remap, {})
        subs = xa_be_wasm_dw_subs(spans, fnames, dbg_rows, uset, lmap, nimp, None)
        bnds = (cons(0, 0) if (subs is None) else xa_be_wasm_dw_bounds(subs, nth(3, head(subs)), 0))
        cu_lo = head(bnds)
        cu_sz = al_wrap((tail(bnds) - cu_lo))
        st0 = [map_put({}, "", 0), [xa_dw_u8(0)], 1]
        p0 = xa_be_wasm_dw_str(xa_dw_producer(), st0)
        p1 = xa_be_wasm_dw_str((head(usrcs) if pairp(usrcs) else "<alien>"), tail(p0))
        p2 = xa_be_wasm_dw_str(cdir, tail(p1))
        sd = xa_be_wasm_dw_sub_dies(subs, tail(p2), None)
        cu_die = xa_dw_join(
            [
                xa_dw_u8(1),
                xa_dw_u32(head(p0)),
                xa_dw_u16(xa_dw_lang()),
                xa_dw_u32(head(p1)),
                xa_dw_u32(head(p2)),
                xa_dw_u32(0),
                xa_dw_u32(cu_lo),
                xa_dw_u32(cu_sz)
            ]
        )
        body = xa_dw_join(cons(cu_die, xa_append_fast(head(sd), [xa_dw_u8(0)])))
        info = xa_dw_join([xa_dw_u32(al_wrap((7 + al_len(body)))), xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(4), body])
        abbrev = xa_be_wasm_dw_abbrev()
        line = xa_be_wasm_dw_line(subs, usrcs)
        dstr = xa_dw_join(reverse(nth(1, tail(sd))))
        return [[".debug_abbrev", abbrev], [".debug_info", info], [".debug_line", line], [".debug_str", dstr]]

# AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses.
# local
def xa_be_wasm_p4_mchk_fixture():
    return [
        sym("air-module"),
        sym("wasmp4mchk"),
        [
            sym("func"),
            sym("rmw_same"),
            [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
                [
                    sym("="),
                    [sym("x"), sym("i64")],
                    [sym("l.loadx"), [sym("type"), sym("i64")], sym("p"), sym("i"), [sym("i"), 8], [sym("i"), 16]]
                ],
                [sym("="), [sym("y"), sym("i64")], [sym("l.add"), sym("x"), [sym("i"), 1]]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i64")],
                    sym("p"),
                    sym("i"),
                    [sym("i"), 8],
                    [sym("i"), 16],
                    sym("y")
                ],
                [sym("ret"), sym("y")]
            ]
        ],
        [
            sym("func"),
            sym("rmw_diff"),
            [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("j"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("j"), sym("i64")]],
                [
                    sym("="),
                    [sym("x"), sym("i64")],
                    [sym("l.loadx"), [sym("type"), sym("i64")], sym("p"), sym("i"), [sym("i"), 8], [sym("i"), 16]]
                ],
                [sym("="), [sym("y"), sym("i64")], [sym("l.add"), sym("x"), [sym("i"), 1]]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i64")],
                    sym("p"),
                    sym("j"),
                    [sym("i"), 8],
                    [sym("i"), 16],
                    sym("y")
                ],
                [sym("ret"), sym("y")]
            ]
        ],
        [
            sym("func"),
            sym("mix_idx"),
            [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
                [
                    sym("="),
                    [sym("b"), sym("i8")],
                    [sym("l.loadx"), [sym("type"), sym("i8")], sym("p"), sym("i"), [sym("i"), 1], [sym("i"), 16]]
                ],
                [sym("="), [sym("x"), sym("i64")], [sym("l.zext"), [sym("type"), sym("i64")], sym("b")]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i64")],
                    sym("p"),
                    sym("i"),
                    [sym("i"), 1],
                    [sym("i"), 16],
                    sym("x")
                ],
                [sym("ret"), sym("x")]
            ]
        ],
        [
            sym("func"),
            sym("mix_fix"),
            [[sym("p"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("p"), sym("ptr")]],
                [
                    sym("="),
                    [sym("b"), sym("i8")],
                    [sym("l.load"), [sym("type"), sym("i8")], sym("p"), [sym("i"), 16]]
                ],
                [sym("="), [sym("x"), sym("i64")], [sym("l.zext"), [sym("type"), sym("i64")], sym("b")]],
                [sym("l.store"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 16], sym("x")],
                [sym("ret"), sym("x")]
            ]
        ]
    ]

# Count `mchk-skip` entries for AIR function `fn`.
# local
def xa_be_wasm_p4_skip_cnt(fn):
    mc = map_put({}, "nogc", {})
    fx = xa_be_wasm_mk_fx(fn, None, None, None, mc)
    sk = fx.get("mchk-skip")
    if (sk is None):
        return 0
    else:
        return al_len(sk)

# CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
# and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
# !caps: (!io !try)
def xa_be_wasm_p4_selftest_cli():
    parsed = xa_air_parse_mod(xa_be_wasm_p4_mchk_fixture())
    m = (raise_err(tail(parsed)) if al_truthy(xa_air_err_p(parsed)) else tail(parsed))
    chk = xa_air_verify_mod_opts(m, True)
    fs = (
        xa_air_mod_funcs(m)
        if al_truthy(head(chk))
        else raise_err(xa_air_drv_join_errs(nth(1, chk), ""))
    )
    c_same = xa_be_wasm_p4_skip_cnt(nth(0, fs))
    c_diff = xa_be_wasm_p4_skip_cnt(nth(1, fs))
    c_mixi = xa_be_wasm_p4_skip_cnt(nth(2, fs))
    c_mixf = xa_be_wasm_p4_skip_cnt(nth(3, fs))
    mc_cmp = map_put({}, "wo", map_put({}, "compact", True))
    mc_def = map_put({}, "wo", {})
    _1 = (
        True
        if (al_num_eq(c_same, 1) and
            al_num_eq(c_diff, 0) and
            al_num_eq(c_mixi, 0) and
            al_num_eq(c_mixf, 0))
        else raise_err(("p4 mchk-skip mismatch: " + format_sexp([c_same, c_diff, c_mixi, c_mixf])))
    )
    _2 = xa_be_wasm_q_check_cap(16, mc_cmp)
    _3 = xa_be_wasm_q_check_cap(20000, mc_def)
    r_cmp = xa_try((lambda : xa_be_wasm_q_check_cap(20000, mc_cmp)))
    r_def = xa_try((lambda : xa_be_wasm_q_check_cap(150000, mc_def)))
    if (al_eq(al_at(r_cmp, 0), sym("err")) and al_eq(al_at(r_def, 0), sym("err"))):
        print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test")
        return 0
    else:
        raise RuntimeError(("p4 shadow-cap guard did not fail closed: " + format_sexp([r_cmp, r_def])))

# Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
# local
def xa_be_wasm_gd_adt_cmp_br_p(blk, op, lhs, imm, ok, err, uc):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        c = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        return (
            (
                al_equal(uc.get(c), 1) and
                (
                    al_equal(str(xa_air_inst_op(i0)), op) and
                    (
                        al_bool(al_num_eq(xa_list_len(a0), 2)) and
                        (
                            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) and
                            (
                                al_equal(xa_air_v_op_arg1(nth(0, a0)), lhs) and
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) and
                                    (
                                        al_equal(xa_air_v_op_arg1(nth(1, a0)), imm) and
                                        (
                                            al_bool(al_num_eq(xa_list_len(ta), 3)) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                                                (
                                                    al_equal(xa_air_v_op_arg1(nth(0, ta)), c) and
                                                    (
                                                        al_equal(nth(1, nth(1, ta)), ok) and
                                                        (
                                                            al_bool((nth(2, nth(1, ta)) is None)) and
                                                            (al_equal(nth(1, nth(2, ta)), err) and al_bool((nth(2, nth(2, ta)) is None)))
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
            if al_truthy(c)
            else None
        )

# Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
# local
def xa_be_wasm_gd_adt_rt_br_p(blk, rnm, a0, a1, ok, err, uc):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 3))):
        return None
    else:
        is_ = xa_air_blk_insts(blk)
        i0 = xa_air_v_inst_at(is_, 0)
        i1 = xa_air_v_inst_at(is_, 1)
        i2 = xa_air_v_inst_at(is_, 2)
        r = xa_be_wasm_gd_dst(i0)
        w = xa_be_wasm_gd_dst(i1)
        c = xa_be_wasm_gd_dst(i2)
        g0 = xa_air_inst_args(i0)
        g1 = xa_air_inst_args(i1)
        g2 = xa_air_inst_args(i2)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        return (
            (
                (
                    (
                        al_equal(uc.get(r), 1) and
                        (
                            al_equal(uc.get(w), 1) and
                            (
                                al_equal(uc.get(c), 1) and
                                (
                                    al_equal(str(xa_air_inst_op(i0)), "call.rt") and
                                    (
                                        al_bool(al_num_eq(xa_list_len(g0), 3)) and
                                        (
                                            al_eq(xa_air_v_op_tag(nth(0, g0)), sym("imm-sym")) and
                                            (
                                                al_equal(str(xa_air_v_op_arg1(nth(0, g0))), rnm) and
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(1, g0)), sym("var")) and
                                                    (
                                                        al_equal(xa_air_v_op_arg1(nth(1, g0)), a0) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(2, g0)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(2, g0)), a1) and
                                                                (
                                                                    al_equal(str(xa_air_inst_op(i1)), "l.val.bits") and
                                                                    (
                                                                        al_bool(al_num_eq(xa_list_len(g1), 1)) and
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(head(g1)), sym("var")) and
                                                                            (
                                                                                al_equal(xa_air_v_op_arg1(head(g1)), r) and
                                                                                (
                                                                                    al_equal(str(xa_air_inst_op(i2)), "l.ne") and
                                                                                    (
                                                                                        al_bool(al_num_eq(xa_list_len(g2), 2)) and
                                                                                        (
                                                                                            al_eq(xa_air_v_op_tag(nth(0, g2)), sym("var")) and
                                                                                            (
                                                                                                al_equal(xa_air_v_op_arg1(nth(0, g2)), w) and
                                                                                                (
                                                                                                    al_eq(xa_air_v_op_tag(nth(1, g2)), sym("imm-i")) and
                                                                                                    (
                                                                                                        al_equal(xa_air_v_op_arg1(nth(1, g2)), 7) and
                                                                                                        (
                                                                                                            al_bool(al_num_eq(xa_list_len(ta), 3)) and
                                                                                                            (
                                                                                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                                                                                                                (
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, ta)), c) and
                                                                                                                    (
                                                                                                                        al_equal(nth(1, nth(1, ta)), ok) and
                                                                                                                        (
                                                                                                                            al_bool((nth(2, nth(1, ta)) is None)) and
                                                                                                                            (al_equal(nth(1, nth(2, ta)), err) and al_bool((nth(2, nth(2, ta)) is None)))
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
                    if al_truthy(c)
                    else None
                )
                if al_truthy(w)
                else None
            )
            if al_truthy(r)
            else None
        )

# Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
# local
def xa_be_wasm_gd_adt_hi_ok_p(b14, tv, hi_w, ok, err, bmap, uc):
    if ((b14 is None) or
        pairp(xa_air_blk_params(b14)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b14), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b14)), 4))):
        return None
    else:
        is_ = xa_air_blk_insts(b14)
        n0 = xa_air_v_inst_at(is_, 0)
        n1 = xa_air_v_inst_at(is_, 1)
        n2 = xa_air_v_inst_at(is_, 2)
        n3 = xa_air_v_inst_at(is_, 3)
        v21 = xa_be_wasm_gd_dst(n0)
        w14 = xa_be_wasm_gd_dst(n1)
        t14 = xa_be_wasm_gd_dst(n2)
        c14 = xa_be_wasm_gd_dst(n3)
        a0 = xa_air_inst_args(n0)
        a1 = xa_air_inst_args(n1)
        a2 = xa_air_inst_args(n2)
        a3 = xa_air_inst_args(n3)
        tm = xa_air_blk_term(b14)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                xa_be_wasm_gd_adt_rt_br_p(bmap.get(nth(1, nth(2, ta))), "rt_b_lt", tv, v21, ok, err, uc)
                                                                                                                                                if al_truthy(xa_be_wasm_gd_adt_cmp_br_p(bmap.get(nth(1, nth(1, ta))), "l.lt", w14, hi_w, ok, err, uc))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (nth(2, nth(2, ta)) is None)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (nth(2, nth(1, ta)) is None)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_equal(xa_air_v_op_arg1(nth(0, ta)), c14)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var"))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_num_eq(xa_list_len(ta), 3)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(xa_air_v_op_arg1(nth(1, a3)), 0)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_eq(xa_air_v_op_tag(nth(1, a3)), sym("imm-i"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(xa_air_v_op_arg1(nth(0, a3)), t14)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_num_eq(xa_list_len(a3), 2)
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_equal(str(xa_air_inst_op(n3)), "l.eq")
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(xa_air_v_op_arg1(nth(1, a2)), 7)
                                                                                                else None
                                                                                            )
                                                                                            if al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i"))
                                                                                            else None
                                                                                        )
                                                                                        if al_equal(xa_air_v_op_arg1(nth(0, a2)), w14)
                                                                                        else None
                                                                                    )
                                                                                    if al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var"))
                                                                                    else None
                                                                                )
                                                                                if al_num_eq(xa_list_len(a2), 2)
                                                                                else None
                                                                            )
                                                                            if al_equal(str(xa_air_inst_op(n2)), "l.and")
                                                                            else None
                                                                        )
                                                                        if al_equal(xa_air_v_op_arg1(head(a1)), tv)
                                                                        else None
                                                                    )
                                                                    if al_eq(xa_air_v_op_tag(head(a1)), sym("var"))
                                                                    else None
                                                                )
                                                                if al_num_eq(xa_list_len(a1), 1)
                                                                else None
                                                            )
                                                            if al_equal(str(xa_air_inst_op(n1)), "l.val.bits")
                                                            else None
                                                        )
                                                        if al_equal(xa_air_v_op_arg1(head(a0)), (hi_w >> 3))
                                                        else None
                                                    )
                                                    if al_eq(xa_air_v_op_tag(head(a0)), sym("imm-i"))
                                                    else None
                                                )
                                                if al_num_eq(xa_list_len(a0), 1)
                                                else None
                                            )
                                            if al_equal(str(xa_air_inst_op(n0)), "h.const")
                                            else None
                                        )
                                        if al_equal(uc.get(c14), 1)
                                        else None
                                    )
                                    if al_equal(uc.get(t14), 1)
                                    else None
                                )
                                if al_equal(uc.get(w14), 2)
                                else None
                            )
                            if al_equal(uc.get(v21), 1)
                            else None
                        )
                        if al_truthy(c14)
                        else None
                    )
                    if al_truthy(t14)
                    else None
                )
                if al_truthy(w14)
                else None
            )
            if al_truthy(v21)
            else None
        )

# Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
# (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
def xa_be_wasm_gd_adt_slow_ok_p(b_big, b_j, bj_nm, tv, tb, ta, ct0, lo_w, hi_w, ok, err, bmap, uc):
    if ((b_big is None) or
        (b_j is None) or
        pairp(xa_air_blk_params(b_big)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_big), "handler")) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_j), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_big)), 1)) or
        (not al_num_eq(xa_list_len(xa_air_blk_params(b_j)), 1)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_j)), 0))):
        return None
    else:
        j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), 0)
        j0d = xa_be_wasm_gd_dst(j0)
        ja0 = xa_air_inst_args(j0)
        jp = head(head(xa_air_blk_params(b_j)))
        tm1 = xa_air_blk_term(b_big)
        tm2 = xa_air_blk_term(b_j)
        t2a = (
            xa_air_term_args(tm2)
            if ((not (tm2 is None)) and al_equal(str(xa_air_term_op(tm2)), "br"))
            else None
        )
        tm2_ok = (
            al_equal(uc.get(jp), 1) and
            (
                al_bool(al_num_eq(xa_list_len(t2a), 3)) and
                (
                    al_eq(xa_air_v_op_tag(nth(0, t2a)), sym("var")) and
                    (
                        al_equal(xa_air_v_op_arg1(nth(0, t2a)), jp) and
                        (
                            al_bool((nth(2, nth(1, t2a)) is None)) and
                            (al_equal(nth(1, nth(2, t2a)), err) and al_bool((nth(2, nth(2, t2a)) is None)))
                        )
                    )
                )
            )
        )
        a13_nm = (nth(1, nth(1, t2a)) if al_truthy(tm2_ok) else None)
        tm1_op = ("" if (tm1 is None) else str(xa_air_term_op(tm1)))
        t1a = (None if (tm1 is None) else xa_air_term_args(tm1))
        tm1_ok = (
            (
                al_equal(uc.get(j0d), 1) and
                (
                    (
                        al_equal(tm1_op, "jump") and
                        (
                            al_bool(al_num_eq(xa_list_len(t1a), 1)) and
                            (
                                al_eq(head(head(t1a)), sym("blk-ref")) and
                                (
                                    al_equal(nth(1, head(t1a)), bj_nm) and
                                    (
                                        al_bool(al_num_eq(xa_list_len(nth(2, head(t1a))), 1)) and
                                        (
                                            al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) and
                                            al_equal(xa_air_v_op_arg1(head(nth(2, head(t1a)))), j0d)
                                        )
                                    )
                                )
                            )
                        )
                    ) or
                    (
                        al_equal(tm1_op, "br") and
                        (
                            al_bool(al_num_eq(xa_list_len(t1a), 3)) and
                            (
                                al_eq(xa_air_v_op_tag(nth(0, t1a)), sym("var")) and
                                (
                                    al_equal(xa_air_v_op_arg1(nth(0, t1a)), j0d) and
                                    (
                                        al_equal(nth(1, nth(1, t1a)), a13_nm) and
                                        (
                                            al_bool((nth(2, nth(1, t1a)) is None)) and
                                            (al_equal(nth(1, nth(2, t1a)), err) and al_bool((nth(2, nth(2, t1a)) is None)))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(j0d)
            else None
        )
        b_a13 = (
            bmap.get(a13_nm)
            if (al_truthy(tm1_ok) and
                al_truthy(tm2_ok) and
                al_equal(str(xa_air_inst_op(j0)), "l.eq") and
                al_num_eq(xa_list_len(ja0), 2) and
                al_eq(xa_air_v_op_tag(nth(0, ja0)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(0, ja0)), ta) and
                al_eq(xa_air_v_op_tag(nth(1, ja0)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, ja0)), 6))
            else None
        )
        if ((not (b_a13 is None)) and
            (xa_air_blk_params(b_a13) is None) and
            (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b_a13), "handler"))) and
            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_a13)), 1)):
            k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), 0)
            v19 = xa_be_wasm_gd_dst(k0)
            ka0 = xa_air_inst_args(k0)
            tm3 = xa_air_blk_term(b_a13)
            t3a = (
                xa_air_term_args(tm3)
                if ((not (tm3 is None)) and al_equal(str(xa_air_term_op(tm3)), "br"))
                else None
            )
            if (al_truthy(v19) and
                al_equal(uc.get(v19), 1) and
                al_equal(str(xa_air_inst_op(k0)), "h.const") and
                al_num_eq(xa_list_len(ka0), 1) and
                al_eq(xa_air_v_op_tag(head(ka0)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(head(ka0)), (lo_w >> 3)) and
                al_num_eq(xa_list_len(t3a), 3) and
                al_eq(xa_air_v_op_tag(nth(0, t3a)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(0, t3a)), ct0) and
                (nth(2, nth(1, t3a)) is None) and
                (nth(2, nth(2, t3a)) is None)):
                b12 = bmap.get(nth(1, nth(1, t3a)))
                bge = bmap.get(nth(1, nth(2, t3a)))
                t12 = (
                    xa_air_term_args(xa_air_blk_term(b12))
                    if ((not (b12 is None)) and
                        (not (xa_air_blk_term(b12) is None)) and
                        al_equal(str(xa_air_term_op(xa_air_blk_term(b12))), "br"))
                    else None
                )
                b14_nm = (nth(1, nth(1, t12)) if al_num_eq(xa_list_len(t12), 3) else None)
                return (
                    (
                        (
                            xa_be_wasm_gd_adt_hi_ok_p(bmap.get(b14_nm), tv, hi_w, ok, err, bmap, uc)
                            if al_truthy(xa_be_wasm_gd_adt_rt_br_p(bge, "rt_b_ge", tv, v19, b14_nm, err, uc))
                            else None
                        )
                        if al_truthy(xa_be_wasm_gd_adt_cmp_br_p(b12, "l.ge", tb, lo_w, b14_nm, err, uc))
                        else None
                    )
                    if (not (b14_nm is None))
                    else None
                )
            else:
                return None
        else:
            return None

# Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
# local
def xa_be_wasm_gd_pred_ops(ops, m):
    if (ops is None):
        return m
    else:
        x = head(ops)
        if (pairp(x) and al_eq(head(x), sym("blk-ref"))):
            tn = nth(1, x)
            c = m.get(tn)
            return xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (1 if (c is None) else al_wrap((c + 1)))))
        elif (pairp(x) and
            al_eq(head(x), sym("sw-arm")) and
            pairp(nth(2, x)) and
            al_eq(head(nth(2, x)), sym("blk-ref"))):
            tn = nth(1, nth(2, x))
            c = m.get(tn)
            return xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (1 if (c is None) else al_wrap((c + 1)))))
        else:
            return xa_be_wasm_gd_pred_ops(tail(ops), m)

# Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
def xa_be_wasm_gd_pred_counts(blks, bi, nb, m):
    if (bi >= nb):
        return m
    else:
        tm = xa_air_blk_term(xa_air_v_blk_at(blks, bi))
        return xa_be_wasm_gd_pred_counts(blks, al_wrap((bi + 1)), nb, (m if (tm is None) else xa_be_wasm_gd_pred_ops(xa_air_term_args(tm), m)))

# Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
def xa_be_wasm_dm_load_jump(blk, uc):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        dn = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
            else None
        )
        if (al_truthy(dn) and
            al_equal(uc.get(dn), 1) and
            al_equal(str(xa_air_inst_op(i0)), "l.load") and
            al_num_eq(xa_list_len(a0), 3) and
            al_equal(xa_air_v_op_arg1(nth(0, a0)), "val") and
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
            al_num_eq(xa_list_len(ta), 1) and
            al_eq(head(head(ta)), sym("blk-ref")) and
            al_num_eq(xa_list_len(nth(2, head(ta))), 1) and
            al_eq(xa_air_v_op_tag(head(nth(2, head(ta)))), sym("var")) and
            al_equal(xa_air_v_op_arg1(head(nth(2, head(ta)))), dn)):
            return [xa_air_v_op_arg1(nth(1, a0)), xa_air_v_op_arg1(nth(2, a0)), nth(1, head(ta))]
        else:
            return None

# Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
def xa_be_wasm_dm_rt_jump(blk, uc):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        dn = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
            else None
        )
        ja = (
            nth(2, head(ta))
            if (al_num_eq(xa_list_len(ta), 1) and al_eq(head(head(ta)), sym("blk-ref")))
            else None
        )
        ex = (tail(ja) if pairp(ja) else None)
        if (al_truthy(dn) and
            al_equal(uc.get(dn), 1) and
            al_equal(str(xa_air_inst_op(i0)), "call.rt") and
            pairp(a0) and
            al_eq(xa_air_v_op_tag(head(a0)), sym("imm-sym")) and
            pairp(ja) and
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")) and
            al_equal(xa_air_v_op_arg1(head(ja)), dn) and
            ((ex is None) or
                ((tail(ex) is None) and
                    al_eq(xa_air_v_op_tag(head(ex)), sym("imm-i")) and
                    al_equal(xa_air_v_op_arg1(head(ex)), 0)))):
            return [str(xa_air_v_op_arg1(head(a0))), tail(a0), nth(1, head(ta)), ex]
        else:
            return None

# Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
# local
def xa_be_wasm_dm_eq_br(blk, lhs, imm, uc):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        c = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        if (al_truthy(c) and
            al_equal(uc.get(c), 1) and
            al_equal(str(xa_air_inst_op(i0)), "l.eq") and
            al_num_eq(xa_list_len(a0), 2) and
            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, a0)), lhs) and
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) and
            ((imm is None) or al_equal(xa_air_v_op_arg1(nth(1, a0)), imm)) and
            al_num_eq(xa_list_len(ta), 3) and
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, ta)), c) and
            (nth(2, nth(1, ta)) is None) and
            (nth(2, nth(2, ta)) is None)):
            return [xa_air_v_op_arg1(nth(1, a0)), nth(1, nth(1, ta)), nth(1, nth(2, ta))]
        else:
            return None

# Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
# Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
# local
def xa_be_wasm_gd_match2_check(is_, ni, ta, entry, bmap, uc, in_cnt):
    if ((ni < 2) or
        (not al_num_eq(xa_list_len(ta), 3)) or
        (not al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var"))) or
        (not (nth(2, nth(1, ta)) is None)) or
        (not (nth(2, nth(2, ta)) is None))):
        return None
    else:
        i0 = xa_air_v_inst_at(is_, al_wrap((ni - 2)))
        i1 = xa_air_v_inst_at(is_, al_wrap((ni - 1)))
        lb = xa_be_wasm_gd_dst(i0)
        c0 = xa_be_wasm_gd_dst(i1)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        rt0_nm = nth(1, nth(1, ta))
        err_nm = nth(1, nth(2, ta))
        rt0 = xa_be_wasm_dm_rt_jump(bmap.get(rt0_nm), uc)
        mf = xa_be_wasm_gd_err_str(bmap.get(err_nm))
        bt_nm = (None if (rt0 is None) else nth(2, rt0))
        bt = (
            bmap.get(bt_nm)
            if (al_truthy(lb) and
                al_truthy(c0) and
                al_truthy(rt0) and
                al_truthy(mf) and
                al_equal(uc.get(lb), 3) and
                al_equal(uc.get(c0), 1) and
                al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
                al_num_eq(xa_list_len(a0), 1) and
                al_eq(xa_air_v_op_tag(head(a0)), sym("var")) and
                al_equal(str(xa_air_inst_op(i1)), "l.ge") and
                al_num_eq(xa_list_len(a1), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(0, a1)), lb) and
                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, a1)), 8) and
                al_equal(xa_air_v_op_arg1(nth(0, ta)), c0) and
                al_equal(nth(0, rt0), "rt_wasm_vref0") and
                al_num_eq(xa_list_len(nth(1, rt0)), 1) and
                al_eq(xa_air_v_op_tag(head(nth(1, rt0))), sym("var")) and
                (nth(3, rt0) is None) and
                (not al_equal(bt_nm, entry)) and
                al_equal(in_cnt.get(bt_nm), 1))
            else None
        )
        if ((not (bt is None)) and
            (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler"))) and
            al_num_eq(xa_list_len(xa_air_blk_params(bt)), 1) and
            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt)), 2) and
            (not (xa_air_blk_term(bt) is None)) and
            al_equal(str(xa_air_term_op(xa_air_blk_term(bt))), "br")):
            tp = head(head(xa_air_blk_params(bt)))
            tis = xa_air_blk_insts(bt)
            tta = xa_air_term_args(xa_air_blk_term(bt))
            t0 = xa_air_v_inst_at(tis, 0)
            t1 = xa_air_v_inst_at(tis, 1)
            eb = xa_be_wasm_gd_dst(t0)
            ce0 = xa_be_wasm_gd_dst(t1)
            ta0 = xa_air_inst_args(t0)
            ta1 = xa_air_inst_args(t1)
            bt_ok = (
                (
                    (
                        al_equal(uc.get(tp), 1) and
                        (
                            al_equal(uc.get(eb), 2) and
                            (
                                al_equal(uc.get(ce0), 1) and
                                (
                                    al_equal(str(xa_air_inst_op(t0)), "l.val.bits") and
                                    (
                                        al_bool(al_num_eq(xa_list_len(ta0), 1)) and
                                        (
                                            al_eq(xa_air_v_op_tag(head(ta0)), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(head(ta0)), tp) and
                                                (
                                                    al_equal(str(xa_air_inst_op(t1)), "l.eq") and
                                                    (
                                                        al_bool(al_num_eq(xa_list_len(ta1), 2)) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, ta1)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, ta1)), eb) and
                                                                (
                                                                    al_eq(xa_air_v_op_tag(nth(1, ta1)), sym("imm-i")) and
                                                                    (
                                                                        al_bool(al_num_eq(xa_list_len(tta), 3)) and
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(nth(0, tta)), sym("var")) and
                                                                            (
                                                                                al_equal(xa_air_v_op_arg1(nth(0, tta)), ce0) and
                                                                                (al_bool((nth(2, nth(1, tta)) is None)) and al_bool((nth(2, nth(2, tta)) is None)))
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
                    if al_truthy(ce0)
                    else None
                )
                if al_truthy(eb)
                else None
            )
            ch0_nm = (nth(1, nth(1, tta)) if al_truthy(bt_ok) else None)
            cx1_nm = (nth(1, nth(2, tta)) if al_truthy(bt_ok) else None)
            m_ch0 = (xa_be_wasm_dm_eq_br(bmap.get(ch0_nm), lb, 16, uc) if al_truthy(bt_ok) else None)
            m_cx1 = (xa_be_wasm_dm_eq_br(bmap.get(cx1_nm), eb, None, uc) if (not (m_ch0 is None)) else None)
            ch1_nm = (nth(1, m_cx1) if ((not (m_cx1 is None)) and al_equal(nth(2, m_cx1), err_nm)) else None)
            m_ch1 = (None if (ch1_nm is None) else xa_be_wasm_dm_eq_br(bmap.get(ch1_nm), lb, 16, uc))
            ma0 = (None if (m_ch0 is None) else xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch0))))
            ma1 = (None if (m_ch1 is None) else xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch1))))
            if (al_truthy(ma0) and al_equal(ma1, ma0)):
                arm0 = nth(1, m_ch0)
                arm1 = nth(1, m_ch1)
                if (al_equal(arm0, rt0_nm) or
                    al_equal(arm0, bt_nm) or
                    al_equal(arm0, ch0_nm) or
                    al_equal(arm0, cx1_nm) or
                    al_equal(arm0, ch1_nm) or
                    al_equal(arm1, rt0_nm) or
                    al_equal(arm1, bt_nm) or
                    al_equal(arm1, ch0_nm) or
                    al_equal(arm1, cx1_nm) or
                    al_equal(arm1, ch1_nm)):
                    return None
                else:
                    return [head(nth(1, rt0)), head(a0), xa_air_v_op_arg1(nth(1, ta1)), nth(0, m_cx1), ma0, mf, arm0, arm1]
            else:
                return None
        else:
            return None

# Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
# into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
def xa_be_wasm_gd_match2_blks(blks, bi, nb, entry, bmap, uc, in_cnt, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        is_ = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(is_)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        m2 = (None if (ta is None) else xa_be_wasm_gd_match2_check(is_, ni, ta, entry, bmap, uc, in_cnt))
        if (m2 is None):
            return xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt, nid, cons(b, acc))
        else:
            tsrc = xa_air_term_src(tm)
            vma = ("__wm2a_" + str(nid))
            vmf = ("__wm2f_" + str(nid))
            vr = ("__wm2r_" + str(nid))
            vc = ("__wm2c_" + str(nid))
            p0 = xa_be_wasm_gd_prefix_rev(is_, 0, al_wrap((ni - 2)), None)
            p1 = cons(
                xa_air_mk_inst([[vc, "b1"]], "l.ne", [[sym("var"), vr], [sym("imm-i"), 0]], None, tsrc, None),
                cons(
                    xa_air_mk_inst(
                        [[vr, "i64"]],
                        "call.rt",
                        [
                            [sym("imm-sym"), "rt_wasm_match_adt2"],
                            nth(0, m2),
                            nth(1, m2),
                            [sym("imm-i"), nth(2, m2)],
                            [sym("imm-i"), nth(3, m2)],
                            [sym("var"), vma],
                            [sym("var"), vmf]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    cons(
                        xa_air_mk_inst([[vmf, "val"]], "h.const", [[sym("imm-data"), nth(5, m2)]], None, tsrc, None),
                        cons(
                            xa_air_mk_inst([[vma, "val"]], "h.const", [[sym("imm-data"), nth(4, m2)]], None, tsrc, None),
                            p0
                        )
                    )
                )
            )
            vt1 = map_put(map_put(map_put(map_put(vt, vma, [vma, "val", None]), vmf, [vmf, "val", None]), vr, [vr, "i64", None]), vc, [vc, "b1", None])
            return xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt1, al_wrap((nid + 1)), cons(
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_list_to_vec(reverse(p1)),
                    xa_air_mk_term(
                        "br",
                        [[sym("var"), vc], [sym("blk-ref"), nth(6, m2), None], [sym("blk-ref"), nth(7, m2), None]],
                        tsrc,
                        None
                    ),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))

# Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
# `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
# local
def xa_be_wasm_dm_scan_insts(insts, i, n, icm, hdrm, subm, s104m, vbitsm, usarm, fixm):
    if (i >= n):
        return [icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        dn = xa_be_wasm_gd_dst(ins)
        a = xa_air_inst_args(ins)
        icm1 = (
            map_put(icm, dn, xa_air_v_op_arg1(head(a)))
            if (al_truthy(dn) and
                al_equal(op, "h.const") and
                al_num_eq(xa_list_len(a), 1) and
                al_eq(xa_air_v_op_tag(head(a)), sym("imm-i")) and
                numberp(xa_air_v_op_arg1(head(a))))
            else icm
        )
        hdrm1 = (
            map_put(hdrm, dn, xa_air_v_op_arg1(nth(1, a)))
            if (al_truthy(dn) and
                al_equal(op, "l.load") and
                al_num_eq(xa_list_len(a), 3) and
                al_equal(xa_air_v_op_arg1(nth(0, a)), "i64") and
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(2, a)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(2, a)), -5))
            else hdrm
        )
        subm1 = (
            (
                lambda v:
                    (subm if (v is None) else map_put(subm, dn, v))
            )(hdrm1.get(xa_air_v_op_arg1(nth(0, a))))
            if (al_truthy(dn) and
                al_equal(op, "l.and") and
                al_num_eq(xa_list_len(a), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, a)), 248))
            else subm
        )
        s104m1 = (
            (
                lambda v:
                    (s104m if (v is None) else map_put(s104m, dn, v))
            )(subm1.get(xa_air_v_op_arg1(nth(0, a))))
            if (al_truthy(dn) and
                al_equal(op, "l.eq") and
                al_num_eq(xa_list_len(a), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, a)), 104))
            else s104m
        )
        vbitsm1 = (
            map_put(vbitsm, dn, xa_air_v_op_arg1(head(a)))
            if (al_truthy(dn) and
                al_equal(op, "l.val.bits") and
                al_num_eq(xa_list_len(a), 1) and
                al_eq(xa_air_v_op_tag(head(a)), sym("var")))
            else vbitsm
        )
        usarm1 = (
            (
                lambda v:
                    (usarm if (v is None) else map_put(usarm, dn, v))
            )(vbitsm1.get(xa_air_v_op_arg1(nth(0, a))))
            if (al_truthy(dn) and
                al_equal(op, "l.sar") and
                al_num_eq(xa_list_len(a), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, a)), 3))
            else usarm
        )
        fixm1 = (
            map_put(fixm, dn, xa_air_v_op_arg1(head(a)))
            if (al_truthy(dn) and
                al_equal(op, "l.fix.word") and
                al_num_eq(xa_list_len(a), 1) and
                al_eq(xa_air_v_op_tag(head(a)), sym("var")))
            else fixm
        )
        return xa_be_wasm_dm_scan_insts(insts, al_wrap((i + 1)), n, icm1, hdrm1, subm1, s104m1, vbitsm1, usarm1, fixm1)

# Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
# local
def xa_be_wasm_dm_scan_blks(blks, bi, nb, icm, hdrm, subm, s104m, vbitsm, usarm, fixm):
    if (bi >= nb):
        return [icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        r = xa_be_wasm_dm_scan_insts(is_, 0, xa_air_v_ninsts(is_), icm, hdrm, subm, s104m, vbitsm, usarm, fixm)
        return xa_be_wasm_dm_scan_blks(blks, al_wrap((bi + 1)), nb, nth(0, r), nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(5, r), nth(6, r))

# Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
# local
def xa_be_wasm_dm_veclen_arms_p(b104, braw, v, hv, j, uc):
    if ((b104 is None) or
        (braw is None) or
        pairp(xa_air_blk_params(b104)) or
        pairp(xa_air_blk_params(braw)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b104), "handler")) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(braw), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b104)), 3)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(braw)), 3))):
        return None
    else:
        is1 = xa_air_blk_insts(b104)
        tm1 = xa_air_blk_term(b104)
        is2 = xa_air_blk_insts(braw)
        tm2 = xa_air_blk_term(braw)
        p0 = xa_air_v_inst_at(is1, 0)
        p1 = xa_air_v_inst_at(is1, 1)
        p2 = xa_air_v_inst_at(is1, 2)
        q0 = xa_air_v_inst_at(is2, 0)
        q1 = xa_air_v_inst_at(is2, 1)
        q2 = xa_air_v_inst_at(is2, 2)
        d0 = xa_be_wasm_gd_dst(p0)
        d1 = xa_be_wasm_gd_dst(p1)
        d2 = xa_be_wasm_gd_dst(p2)
        e0 = xa_be_wasm_gd_dst(q0)
        e1 = xa_be_wasm_gd_dst(q1)
        e2 = xa_be_wasm_gd_dst(q2)
        t1a = (
            xa_air_term_args(tm1)
            if ((not (tm1 is None)) and al_equal(str(xa_air_term_op(tm1)), "jump"))
            else None
        )
        t2a = (
            xa_air_term_args(tm2)
            if ((not (tm2 is None)) and al_equal(str(xa_air_term_op(tm2)), "jump"))
            else None
        )
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    al_equal(uc.get(d0), 1) and
                                    (
                                        al_equal(uc.get(d1), 1) and
                                        (
                                            al_equal(uc.get(d2), 1) and
                                            (
                                                al_equal(uc.get(e0), 1) and
                                                (
                                                    al_equal(uc.get(e1), 1) and
                                                    (
                                                        al_equal(uc.get(e2), 1) and
                                                        (
                                                            al_equal(str(xa_air_inst_op(p0)), "l.load") and
                                                            (
                                                                al_bool(al_num_eq(xa_list_len(xa_air_inst_args(p0)), 3)) and
                                                                (
                                                                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(p0))), "i64") and
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p0))), sym("var")) and
                                                                        (
                                                                            al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(p0))), v) and
                                                                            (
                                                                                al_eq(xa_air_v_op_tag(nth(2, xa_air_inst_args(p0))), sym("imm-i")) and
                                                                                (
                                                                                    al_equal(xa_air_v_op_arg1(nth(2, xa_air_inst_args(p0))), 3) and
                                                                                    (
                                                                                        al_equal(str(xa_air_inst_op(p1)), "l.shl") and
                                                                                        (
                                                                                            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(p1)), 2)) and
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(p1))), sym("var")) and
                                                                                                (
                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(p1))), d0) and
                                                                                                    (
                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p1))), sym("imm-i")) and
                                                                                                        (
                                                                                                            al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(p1))), 3) and
                                                                                                            (
                                                                                                                al_equal(str(xa_air_inst_op(p2)), "l.fix.word") and
                                                                                                                (
                                                                                                                    al_bool(al_num_eq(xa_list_len(xa_air_inst_args(p2)), 1)) and
                                                                                                                    (
                                                                                                                        al_eq(xa_air_v_op_tag(head(xa_air_inst_args(p2))), sym("var")) and
                                                                                                                        (
                                                                                                                            al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(p2))), d1) and
                                                                                                                            (
                                                                                                                                al_bool(al_num_eq(xa_list_len(t1a), 1)) and
                                                                                                                                (
                                                                                                                                    al_eq(head(head(t1a)), sym("blk-ref")) and
                                                                                                                                    (
                                                                                                                                        al_equal(nth(1, head(t1a)), j) and
                                                                                                                                        (
                                                                                                                                            al_bool(al_num_eq(xa_list_len(nth(2, head(t1a))), 1)) and
                                                                                                                                            (
                                                                                                                                                al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) and
                                                                                                                                                (
                                                                                                                                                    al_equal(xa_air_v_op_arg1(head(nth(2, head(t1a)))), d2) and
                                                                                                                                                    (
                                                                                                                                                        al_equal(str(xa_air_inst_op(q0)), "l.shr") and
                                                                                                                                                        (
                                                                                                                                                            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(q0)), 2)) and
                                                                                                                                                            (
                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q0))), sym("var")) and
                                                                                                                                                                (
                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(q0))), hv) and
                                                                                                                                                                    (
                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q0))), sym("imm-i")) and
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(q0))), 8) and
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(str(xa_air_inst_op(q1)), "l.sub") and
                                                                                                                                                                                (
                                                                                                                                                                                    al_bool(al_num_eq(xa_list_len(xa_air_inst_args(q1)), 2)) and
                                                                                                                                                                                    (
                                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q1))), sym("var")) and
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(q1))), e0) and
                                                                                                                                                                                            (
                                                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q1))), sym("imm-i")) and
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(q1))), 8) and
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(str(xa_air_inst_op(q2)), "l.fix.word") and
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(q2)), 1)) and
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_eq(xa_air_v_op_tag(head(xa_air_inst_args(q2))), sym("var")) and
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(q2))), e1) and
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_bool(al_num_eq(xa_list_len(t2a), 1)) and
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_eq(head(head(t2a)), sym("blk-ref")) and
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(nth(1, head(t2a)), j) and
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_bool(al_num_eq(xa_list_len(nth(2, head(t2a))), 1)) and
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_eq(xa_air_v_op_tag(head(nth(2, head(t2a)))), sym("var")) and
                                                                                                                                                                                                                                        al_equal(xa_air_v_op_arg1(head(nth(2, head(t2a)))), e2)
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
                                if al_truthy(e2)
                                else None
                            )
                            if al_truthy(e1)
                            else None
                        )
                        if al_truthy(e0)
                        else None
                    )
                    if al_truthy(d2)
                    else None
                )
                if al_truthy(d1)
                else None
            )
            if al_truthy(d0)
            else None
        )

# Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
# local
def xa_be_wasm_dm_sbpush_width(rnm):
    if al_equal(rnm, "rt_fbip_strbuf_push_byte"):
        return 1
    elif al_equal(rnm, "rt_fbip_strbuf_push_u16"):
        return 2
    elif al_equal(rnm, "rt_fbip_strbuf_push_u32"):
        return 4
    elif al_equal(rnm, "rt_fbip_strbuf_push_u64"):
        return 8
    else:
        return 0

# Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
# local
def xa_be_wasm_dm_sbpush_raw_p(sis, r_end, raw_op, xv, xc, uc, vbitsm, usarm, fixm):
    if al_num_eq(r_end, 0):
        return (
            (
                al_eq(xa_air_v_op_tag(raw_op), sym("imm-i")) and
                (al_bool((not (xc is None))) and al_equal(xa_air_v_op_arg1(raw_op), xc))
            ) or
            (
                al_eq(xa_air_v_op_tag(raw_op), sym("var")) and
                al_equal(usarm.get(xa_air_v_op_arg1(raw_op)), xv)
            )
        )
    elif al_num_eq(r_end, 1):
        i0 = xa_air_v_inst_at(sis, 0)
        rv = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(nth(1, a0)), 3))
                                        if al_truthy((
                                            lambda xw:
                                                (al_equal(vbitsm.get(xw), xv) or al_equal(fixm.get(xv), xw))
                                        )(xa_air_v_op_arg1(nth(0, a0))))
                                        else None
                                    )
                                    if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var"))
                                    else None
                                )
                                if al_num_eq(xa_list_len(a0), 2)
                                else None
                            )
                            if al_equal(str(xa_air_inst_op(i0)), "l.sar")
                            else None
                        )
                        if al_equal(xa_air_v_op_arg1(raw_op), rv)
                        else None
                    )
                    if al_eq(xa_air_v_op_tag(raw_op), sym("var"))
                    else None
                )
                if al_equal(uc.get(rv), 1)
                else None
            )
            if al_truthy(rv)
            else None
        )
    elif al_num_eq(r_end, 2):
        i0 = xa_air_v_inst_at(sis, 0)
        i1 = xa_air_v_inst_at(sis, 1)
        xw = xa_be_wasm_gd_dst(i0)
        rv = xa_be_wasm_gd_dst(i1)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        return (
            (
                (
                    al_equal(uc.get(xw), 1) and
                    (
                        al_equal(uc.get(rv), 1) and
                        (
                            al_eq(xa_air_v_op_tag(raw_op), sym("var")) and
                            (
                                al_equal(xa_air_v_op_arg1(raw_op), rv) and
                                (
                                    al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
                                    (
                                        al_bool(al_num_eq(xa_list_len(a0), 1)) and
                                        (
                                            al_eq(xa_air_v_op_tag(head(a0)), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(head(a0)), xv) and
                                                (
                                                    al_equal(str(xa_air_inst_op(i1)), "l.sar") and
                                                    (
                                                        al_bool(al_num_eq(xa_list_len(a1), 2)) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, a1)), xw) and
                                                                (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(nth(1, a1)), 3))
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
                if al_truthy(rv)
                else None
            )
            if al_truthy(xw)
            else None
        )
    else:
        return None

# Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
# local
def xa_be_wasm_dm_sbpush_store_p(bst, sb, xv, nr, endr, k, j, ex, uc, icm, vbitsm, usarm, fixm):
    if ((bst is None) or
        pairp(xa_air_blk_params(bst)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bst), "handler"))):
        return None
    else:
        sis = xa_air_blk_insts(bst)
        sni = xa_air_v_ninsts(sis)
        stm = xa_air_blk_term(bst)
        sta = (
            xa_air_term_args(stm)
            if ((not (stm is None)) and al_equal(str(xa_air_term_op(stm)), "jump"))
            else None
        )
        ja = (
            nth(2, head(sta))
            if (al_num_eq(xa_list_len(sta), 1) and
                al_eq(head(head(sta)), sym("blk-ref")) and
                al_equal(nth(1, head(sta)), j))
            else None
        )
        ja_ok = (
            (
                (
                    (
                        al_bool((tail(ja) is None))
                        if (ex is None)
                        else (
                            al_bool(al_num_eq(xa_list_len(ja), 2)) and
                            (al_eq(xa_air_v_op_tag(nth(1, ja)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(nth(1, ja)), 1))
                        )
                    )
                    if al_equal(xa_air_v_op_arg1(head(ja)), sb)
                    else None
                )
                if al_eq(xa_air_v_op_tag(head(ja)), sym("var"))
                else None
            )
            if pairp(ja)
            else None
        )
        st_len = (xa_air_v_inst_at(sis, al_wrap((sni - 1))) if (al_truthy(ja_ok) and (sni >= 2)) else None)
        la = (None if (st_len is None) else xa_air_inst_args(st_len))
        n1 = (
            xa_air_v_op_arg1(nth(3, la))
            if ((not (st_len is None)) and
                (xa_air_inst_dsts(st_len) is None) and
                al_equal(str(xa_air_inst_op(st_len)), "l.store") and
                al_num_eq(xa_list_len(la), 4) and
                al_equal(xa_air_v_op_arg1(nth(0, la)), "i64") and
                al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, la)), sb) and
                al_eq(xa_air_v_op_tag(nth(2, la)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(2, la)), 3) and
                al_eq(xa_air_v_op_tag(nth(3, la)), sym("var")))
            else None
        )
        si = (-1 if (n1 is None) else (al_wrap((sni - 2)) if ((not (endr is None)) and
            al_equal(n1, endr) and
            al_equal(uc.get(nr), 2) and
            al_equal(uc.get(endr), 2)) else ((
            lambda ai:
                (
                    lambda aa:
                        (
                            al_wrap((sni - 3))
                            if (al_equal(xa_be_wasm_gd_dst(ai), n1) and
                                al_equal(uc.get(n1), 1) and
                                al_equal(str(xa_air_inst_op(ai)), "l.add") and
                                al_num_eq(xa_list_len(aa), 2) and
                                al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) and
                                al_equal(xa_air_v_op_arg1(nth(0, aa)), nr) and
                                al_eq(xa_air_v_op_tag(nth(1, aa)), sym("imm-i")) and
                                al_equal(xa_air_v_op_arg1(nth(1, aa)), k))
                            else -1
                        )
                )(xa_air_inst_args(ai))
        )(xa_air_v_inst_at(sis, al_wrap((sni - 2)))) if ((sni >= 3) and al_equal(uc.get(nr), 3) and ((endr is None) or al_equal(uc.get(endr), 1))) else -1)))
        sty = ("i8" if al_num_eq(k, 1) else ("i16" if al_num_eq(k, 2) else ("i32" if al_num_eq(k, 4) else "i64")))
        st_v = (xa_air_v_inst_at(sis, si) if (si >= 0) else None)
        va = (None if (st_v is None) else xa_air_inst_args(st_v))
        if ((not (st_v is None)) and
            (xa_air_inst_dsts(st_v) is None) and
            al_equal(str(xa_air_inst_op(st_v)), "l.storex") and
            al_num_eq(xa_list_len(va), 6) and
            al_equal(xa_air_v_op_arg1(nth(0, va)), sty) and
            al_eq(xa_air_v_op_tag(nth(1, va)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, va)), sb) and
            al_eq(xa_air_v_op_tag(nth(2, va)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(2, va)), nr) and
            al_eq(xa_air_v_op_tag(nth(3, va)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(3, va)), 1) and
            al_eq(xa_air_v_op_tag(nth(4, va)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(4, va)), 19)):
            vop = nth(5, va)
            xc = icm.get(xv)
            if al_num_eq(k, 8):
                return xa_be_wasm_dm_sbpush_raw_p(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm)
            elif (al_num_eq(si, 0) and al_eq(xa_air_v_op_tag(vop), sym("imm-i")) and (not (xc is None))):
                mask = (255 if al_num_eq(k, 1) else (65535 if al_num_eq(k, 2) else 4294967295))
                return al_equal((xa_air_v_op_arg1(vop) & mask), (xc & mask))
            elif (si >= 1):
                ti = xa_air_v_inst_at(sis, al_wrap((si - 1)))
                tr = xa_be_wasm_gd_dst(ti)
                ta = xa_air_inst_args(ti)
                return (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_be_wasm_dm_sbpush_raw_p(sis, al_wrap((si - 1)), nth(1, ta), xv, xc, uc, vbitsm, usarm, fixm)
                                            if al_equal(xa_air_v_op_arg1(nth(0, ta)), sty)
                                            else None
                                        )
                                        if al_num_eq(xa_list_len(ta), 2)
                                        else None
                                    )
                                    if al_equal(str(xa_air_inst_op(ti)), "l.trunc")
                                    else None
                                )
                                if al_equal(xa_air_v_op_arg1(vop), tr)
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(vop), sym("var"))
                            else None
                        )
                        if al_equal(uc.get(tr), 1)
                        else None
                    )
                    if al_truthy(tr)
                    else None
                )
            else:
                return None
        else:
            return None

# Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
# local
def xa_be_wasm_dm_sbpush_own(bw, bc_nm, sb, uc, vbitsm):
    wni = (
        -1
        if ((bw is None) or
            pairp(xa_air_blk_params(bw)) or
            al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bw), "handler")))
        else xa_air_v_ninsts(xa_air_blk_insts(bw))
    )
    if ((not al_num_eq(wni, 3)) and (not al_num_eq(wni, 4))):
        return None
    else:
        wis = xa_air_blk_insts(bw)
        o = al_wrap((wni - 3))
        w0 = xa_air_v_inst_at(wis, 0)
        wsub = xa_air_v_inst_at(wis, o)
        wcall = xa_air_v_inst_at(wis, al_wrap((o + 1)))
        wne = xa_air_v_inst_at(wis, al_wrap((o + 2)))
        dsub = xa_be_wasm_gd_dst(wsub)
        dcall = xa_be_wasm_gd_dst(wcall)
        dne = xa_be_wasm_gd_dst(wne)
        asub = xa_air_inst_args(wsub)
        acall = xa_air_inst_args(wcall)
        ane = xa_air_inst_args(wne)
        wtm = xa_air_blk_term(bw)
        wta = (
            xa_air_term_args(wtm)
            if ((not (wtm is None)) and al_equal(str(xa_air_term_op(wtm)), "br"))
            else None
        )
        vw_ok = (
            (
                lambda d0, a0:
                    (
                        (
                            al_equal(uc.get(d0), 1) and
                            (
                                al_equal(str(xa_air_inst_op(w0)), "l.val.bits") and
                                (
                                    al_bool(al_num_eq(xa_list_len(a0), 1)) and
                                    (
                                        al_eq(xa_air_v_op_tag(head(a0)), sym("var")) and
                                        (
                                            al_equal(xa_air_v_op_arg1(head(a0)), sb) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) and
                                                al_equal(xa_air_v_op_arg1(nth(0, asub)), d0)
                                            )
                                        )
                                    )
                                )
                            )
                        )
                        if al_truthy(d0)
                        else None
                    )
            )(xa_be_wasm_gd_dst(w0), xa_air_inst_args(w0))
            if al_num_eq(wni, 4)
            else (
                al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) and
                al_equal(vbitsm.get(xa_air_v_op_arg1(nth(0, asub))), sb)
            )
        )
        if (al_truthy(vw_ok) and
            al_truthy(dsub) and
            al_truthy(dcall) and
            al_truthy(dne) and
            al_equal(uc.get(dsub), 1) and
            al_equal(uc.get(dcall), 1) and
            al_equal(uc.get(dne), 1) and
            al_equal(str(xa_air_inst_op(wsub)), "l.sub") and
            al_num_eq(xa_list_len(asub), 2) and
            al_eq(xa_air_v_op_tag(nth(1, asub)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, asub)), 5) and
            al_equal(str(xa_air_inst_op(wcall)), "call.rt") and
            al_num_eq(xa_list_len(acall), 2) and
            al_eq(xa_air_v_op_tag(nth(0, acall)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, acall))), "rt_w1d_vec_writable") and
            al_eq(xa_air_v_op_tag(nth(1, acall)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, acall)), dsub) and
            al_equal(str(xa_air_inst_op(wne)), "l.ne") and
            al_num_eq(xa_list_len(ane), 2) and
            al_eq(xa_air_v_op_tag(nth(0, ane)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, ane)), dcall) and
            al_eq(xa_air_v_op_tag(nth(1, ane)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, ane)), 0) and
            al_num_eq(xa_list_len(wta), 3) and
            al_eq(xa_air_v_op_tag(nth(0, wta)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, wta)), dne) and
            (nth(2, nth(1, wta)) is None) and
            al_equal(nth(1, nth(2, wta)), bc_nm) and
            (nth(2, nth(2, wta)) is None)):
            return nth(1, nth(1, wta))
        else:
            return None

# Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
# local
def xa_be_wasm_dm_sbpush_body(bw_nm, bc_nm, k, sb, xv, j, ex, bmap, uc, icm, vbitsm, usarm, fixm):
    jb = bmap.get(j)
    jps = (None if (jb is None) else xa_air_blk_params(jb))
    jp_ok = (
        (
            al_bool(al_num_eq(xa_list_len(jps), 1))
            if (ex is None)
            else (
                (string_eq_at(head(nth(1, jps)), 0, "pwf_") if al_equal(nth(1, nth(1, jps)), "i64") else None)
                if al_num_eq(xa_list_len(jps), 2)
                else None
            )
        )
        if (not (jb is None))
        else None
    )
    bcap_nm = (xa_be_wasm_dm_sbpush_own(bmap.get(bw_nm), bc_nm, sb, uc, vbitsm) if al_truthy(jp_ok) else None)
    bc = (None if (bcap_nm is None) else bmap.get(bcap_nm))
    cni = (
        -1
        if ((bc is None) or
            pairp(xa_air_blk_params(bc)) or
            al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bc), "handler")))
        else xa_air_v_ninsts(xa_air_blk_insts(bc))
    )
    want_cni = (3 if al_num_eq(k, 1) else 4)
    if (not al_num_eq(cni, want_cni)):
        return None
    else:
        cis = xa_air_blk_insts(bc)
        c0 = xa_air_v_inst_at(cis, 0)
        c1 = xa_air_v_inst_at(cis, 1)
        nr = xa_be_wasm_gd_dst(c0)
        cap = xa_be_wasm_gd_dst(c1)
        a0 = xa_air_inst_args(c0)
        a1 = xa_air_inst_args(c1)
        ctm = xa_air_blk_term(bc)
        cta = (
            xa_air_term_args(ctm)
            if ((not (ctm is None)) and al_equal(str(xa_air_term_op(ctm)), "br"))
            else None
        )
        hdr_ok = (
            (
                (
                    al_equal(uc.get(cap), 1) and
                    (
                        al_equal(str(xa_air_inst_op(c0)), "l.load") and
                        (
                            al_bool(al_num_eq(xa_list_len(a0), 3)) and
                            (
                                al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                    (
                                        al_equal(xa_air_v_op_arg1(nth(1, a0)), sb) and
                                        (
                                            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(nth(2, a0)), 3) and
                                                (
                                                    al_equal(str(xa_air_inst_op(c1)), "l.load") and
                                                    (
                                                        al_bool(al_num_eq(xa_list_len(a1), 3)) and
                                                        (
                                                            al_equal(xa_air_v_op_arg1(nth(0, a1)), "i64") and
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) and
                                                                (
                                                                    al_equal(xa_air_v_op_arg1(nth(1, a1)), sb) and
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(2, a1)), sym("imm-i")) and
                                                                        (
                                                                            al_equal(xa_air_v_op_arg1(nth(2, a1)), 11) and
                                                                            (
                                                                                al_bool(al_num_eq(xa_list_len(cta), 3)) and
                                                                                (
                                                                                    al_eq(xa_air_v_op_tag(nth(0, cta)), sym("var")) and
                                                                                    (
                                                                                        al_bool((nth(2, nth(1, cta)) is None)) and
                                                                                        (al_equal(nth(1, nth(2, cta)), bc_nm) and al_bool((nth(2, nth(2, cta)) is None)))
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
                if al_truthy(cap)
                else None
            )
            if al_truthy(nr)
            else None
        )
        cap_res = (None if (not al_truthy(hdr_ok)) else ((
            lambda c2:
                (
                    lambda cc:
                        (
                            lambda a2:
                                (
                                    cons(True, None)
                                    if (al_truthy(cc) and
                                        al_equal(uc.get(cc), 1) and
                                        al_equal(xa_air_v_op_arg1(nth(0, cta)), cc) and
                                        al_equal(str(xa_air_inst_op(c2)), "l.ult") and
                                        al_num_eq(xa_list_len(a2), 2) and
                                        al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) and
                                        al_equal(xa_air_v_op_arg1(nth(0, a2)), nr) and
                                        al_eq(xa_air_v_op_tag(nth(1, a2)), sym("var")) and
                                        al_equal(xa_air_v_op_arg1(nth(1, a2)), cap))
                                    else None
                                )
                        )(xa_air_inst_args(c2))
                )(xa_be_wasm_gd_dst(c2))
        )(xa_air_v_inst_at(cis, 2)) if al_num_eq(k, 1) else (
            lambda c2:
                (
                    lambda c3:
                        (
                            lambda endr:
                                (
                                    lambda cc:
                                        (
                                            lambda a2:
                                                (
                                                    lambda a3:
                                                        (
                                                            cons(True, endr)
                                                            if (al_truthy(endr) and
                                                                al_truthy(cc) and
                                                                al_equal(uc.get(cc), 1) and
                                                                al_equal(xa_air_v_op_arg1(nth(0, cta)), cc) and
                                                                al_equal(str(xa_air_inst_op(c2)), "l.add") and
                                                                al_num_eq(xa_list_len(a2), 2) and
                                                                al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) and
                                                                al_equal(xa_air_v_op_arg1(nth(0, a2)), nr) and
                                                                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) and
                                                                al_equal(xa_air_v_op_arg1(nth(1, a2)), k) and
                                                                al_equal(str(xa_air_inst_op(c3)), "l.ule") and
                                                                al_num_eq(xa_list_len(a3), 2) and
                                                                al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var")) and
                                                                al_equal(xa_air_v_op_arg1(nth(0, a3)), endr) and
                                                                al_eq(xa_air_v_op_tag(nth(1, a3)), sym("var")) and
                                                                al_equal(xa_air_v_op_arg1(nth(1, a3)), cap))
                                                            else None
                                                        )
                                                )(xa_air_inst_args(c3))
                                        )(xa_air_inst_args(c2))
                                )(xa_be_wasm_gd_dst(c3))
                        )(xa_be_wasm_gd_dst(c2))
                )(xa_air_v_inst_at(cis, 3))
        )(xa_air_v_inst_at(cis, 2))))
        if ((not (cap_res is None)) and
            al_truthy(xa_be_wasm_dm_sbpush_store_p(bmap.get(nth(1, nth(1, cta))), sb, xv, nr, tail(cap_res), k, j, ex, uc, icm, vbitsm, usarm, fixm))):
            return bcap_nm
        else:
            return None

# True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
# local
def xa_be_wasm_dm_sandbox_pair_p(i0, i1, cn, uc):
    sv = xa_be_wasm_gd_dst(i0)
    cv = xa_be_wasm_gd_dst(i1)
    a0 = xa_air_inst_args(i0)
    a1 = xa_air_inst_args(i1)
    return (
        (
            (
                al_equal(cv, cn) and
                (
                    al_equal(uc.get(sv), 1) and
                    (
                        al_equal(uc.get(cv), 1) and
                        (
                            al_equal(str(xa_air_inst_op(i0)), "l.tc.load") and
                            (
                                al_bool(al_num_eq(xa_list_len(a0), 2)) and
                                (
                                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-sym")) and
                                        (
                                            al_equal(str(xa_air_v_op_arg1(nth(1, a0))), "sandbox") and
                                            (
                                                al_equal(str(xa_air_inst_op(i1)), "l.ne") and
                                                (
                                                    al_bool(al_num_eq(xa_list_len(a1), 2)) and
                                                    (
                                                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                                                        (
                                                            al_equal(xa_air_v_op_arg1(nth(0, a1)), sv) and
                                                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(nth(1, a1)), 2))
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
            if al_truthy(cv)
            else None
        )
        if al_truthy(sv)
        else None
    )

# Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
# local
def xa_be_wasm_dm_match_sbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm):
    rtj = xa_be_wasm_dm_rt_jump(bmap.get(f1), uc)
    k1 = (0 if (rtj is None) else xa_be_wasm_dm_sbpush_width(nth(0, rtj)))
    if ((ni >= 2) and
        (k1 > 0) and
        al_num_eq(xa_list_len(nth(1, rtj)), 2) and
        al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj))), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) and
        al_truthy(xa_be_wasm_dm_sandbox_pair_p(xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), cn, uc)) and
        (not (xa_be_wasm_dm_sbpush_body(t1, f1, k1, xa_air_v_op_arg1(nth(0, nth(1, rtj))), xa_air_v_op_arg1(nth(1, nth(1, rtj))), nth(2, rtj), nth(3, rtj), bmap, uc, icm, vbitsm, usarm, fixm) is None))):
        return cons(2, rtj)
    elif ((ni >= 1) and
        al_truthy((
            lambda i0:
                (
                    lambda pv:
                        (
                            lambda a0:
                                (
                                    lambda pwfb:
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) and
                                                                        (
                                                                            al_equal(xa_air_v_op_arg1(nth(1, a0)), 0) and
                                                                            (
                                                                                al_bool((not (pwfb is None))) and
                                                                                (
                                                                                    al_bool((xa_air_blk_params(pwfb) is None)) and
                                                                                    (
                                                                                        al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(pwfb), "handler")))) and
                                                                                        (
                                                                                            al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(pwfb)), 2)) and
                                                                                            (
                                                                                                al_bool((not (xa_air_blk_term(pwfb) is None))) and
                                                                                                al_equal(str(xa_air_term_op(xa_air_blk_term(pwfb))), "br")
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                    if al_truthy(string_eq_at(xa_air_v_op_arg1(nth(0, a0)), 0, "pwf_"))
                                                                    else None
                                                                )
                                                                if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var"))
                                                                else None
                                                            )
                                                            if al_num_eq(xa_list_len(a0), 2)
                                                            else None
                                                        )
                                                        if al_equal(str(xa_air_inst_op(i0)), "l.eq")
                                                        else None
                                                    )
                                                    if al_equal(uc.get(pv), 1)
                                                    else None
                                                )
                                                if al_equal(pv, cn)
                                                else None
                                            )
                                            if al_truthy(pv)
                                            else None
                                        )
                                )(bmap.get(t1))
                        )(xa_air_inst_args(i0))
                )(xa_be_wasm_gd_dst(i0))
        )(xa_air_v_inst_at(insts, al_wrap((ni - 1)))))):
        pwfb = bmap.get(t1)
        pta = xa_air_term_args(xa_air_blk_term(pwfb))
        p0 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 0)
        p1 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 1)
        pcn = (
            xa_air_v_op_arg1(nth(0, pta))
            if (al_num_eq(xa_list_len(pta), 3) and
                al_eq(xa_air_v_op_tag(nth(0, pta)), sym("var")) and
                (nth(2, nth(1, pta)) is None) and
                (nth(2, nth(2, pta)) is None))
            else None
        )
        rtj2 = (None if (pcn is None) else xa_be_wasm_dm_rt_jump(bmap.get(nth(1, nth(2, pta))), uc))
        k2 = (0 if (rtj2 is None) else xa_be_wasm_dm_sbpush_width(nth(0, rtj2)))
        if ((k2 > 0) and
            al_num_eq(xa_list_len(nth(1, rtj2)), 2) and
            al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj2))), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj2))), sym("var")) and
            al_truthy(xa_be_wasm_dm_sandbox_pair_p(p0, p1, pcn, uc)) and
            al_equal(xa_be_wasm_dm_sbpush_body(nth(1, nth(1, pta)), nth(1, nth(2, pta)), k2, xa_air_v_op_arg1(nth(0, nth(1, rtj2))), xa_air_v_op_arg1(nth(1, nth(1, rtj2))), nth(2, rtj2), nth(3, rtj2), bmap, uc, icm, vbitsm, usarm, fixm), f1)):
            return cons(1, rtj2)
        else:
            return None
    else:
        return None

# Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
# local
def xa_be_wasm_dm_bounds_blk_p(bt, v, k, j, bmap, uc):
    if ((bt is None) or
        pairp(xa_air_blk_params(bt)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt)), 2))):
        return None
    else:
        bis = xa_air_blk_insts(bt)
        b0 = xa_air_v_inst_at(bis, 0)
        b1 = xa_air_v_inst_at(bis, 1)
        lr = xa_be_wasm_gd_dst(b0)
        bc = xa_be_wasm_gd_dst(b1)
        a0 = xa_air_inst_args(b0)
        a1 = xa_air_inst_args(b1)
        op1 = str(xa_air_inst_op(b1))
        cmp_ok = (
            al_bool(al_num_eq(xa_list_len(a1), 2)) and
            (
                (
                    (al_equal(op1, "l.ult") or al_equal(op1, "l.lt")) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-i")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, a1)), k) and
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) and al_equal(xa_air_v_op_arg1(nth(1, a1)), lr))
                        )
                    )
                ) or
                (
                    (al_equal(op1, "l.ugt") or al_equal(op1, "l.gt")) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, a1)), lr) and
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(nth(1, a1)), k))
                        )
                    )
                )
            )
        )
        btm = xa_air_blk_term(bt)
        bta = (
            xa_air_term_args(btm)
            if ((not (btm is None)) and al_equal(str(xa_air_term_op(btm)), "br"))
            else None
        )
        lj1 = (
            xa_be_wasm_dm_load_jump(bmap.get(nth(1, nth(1, bta))), uc)
            if (al_num_eq(xa_list_len(bta), 3) and
                (nth(2, nth(1, bta)) is None) and
                (nth(2, nth(2, bta)) is None))
            else None
        )
        eb = (None if (lj1 is None) else bmap.get(nth(1, nth(2, bta))))
        return (
            (
                (
                    (
                        al_equal(uc.get(lr), 1) and
                        (
                            al_equal(uc.get(bc), 1) and
                            (
                                al_equal(str(xa_air_inst_op(b0)), "l.load") and
                                (
                                    al_bool(al_num_eq(xa_list_len(a0), 3)) and
                                    (
                                        al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
                                                    (
                                                        al_equal(xa_air_v_op_arg1(nth(2, a0)), 3) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, bta)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, bta)), bc) and
                                                                (
                                                                    al_bool((not (lj1 is None))) and
                                                                    (
                                                                        al_equal(nth(0, lj1), v) and
                                                                        (
                                                                            al_equal(nth(1, lj1), al_wrap((11 + al_wrap((8 * k))))) and
                                                                            (
                                                                                al_equal(nth(2, lj1), j) and
                                                                                (
                                                                                    al_bool((not (eb is None))) and
                                                                                    (
                                                                                        al_bool((xa_air_blk_params(eb) is None)) and
                                                                                        (
                                                                                            al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler")))) and
                                                                                            (
                                                                                                al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(eb)), 0)) and
                                                                                                (
                                                                                                    al_bool((not (xa_air_blk_term(eb) is None))) and
                                                                                                    (
                                                                                                        al_equal(str(xa_air_term_op(xa_air_blk_term(eb))), "trap") and
                                                                                                        (
                                                                                                            al_bool(al_num_eq(xa_list_len(xa_air_term_args(xa_air_blk_term(eb))), 1)) and
                                                                                                            al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(xa_air_blk_term(eb))))), "bounds")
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
                    if al_truthy(cmp_ok)
                    else None
                )
                if al_truthy(bc)
                else None
            )
            if al_truthy(lr)
            else None
        )

# Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
# local
def xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc):
    m120 = xa_be_wasm_dm_eq_br(bmap.get(f1), sv, 120, uc)
    if (m120 is None):
        return None
    else:
        braw_nm = nth(1, m120)
        m152 = xa_be_wasm_dm_eq_br(bmap.get(nth(2, m120)), sv, 152, uc)
        if ((not (m152 is None)) and al_equal(nth(1, m152), braw_nm) and al_equal(nth(2, m152), bc_nm)):
            return braw_nm
        else:
            return None

# Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
# local
def xa_be_wasm_dm_match_tag5_vec(v, bsub_nm, bc_nm, bmap, uc, icm):
    rtj = xa_be_wasm_dm_rt_jump(bmap.get(bc_nm), uc)
    rnm = ("" if (rtj is None) else nth(0, rtj))
    ra = (None if (rtj is None) else nth(1, rtj))
    j = (None if (rtj is None) else nth(2, rtj))
    bsub = bmap.get(bsub_nm)
    if ((rtj is None) or
        (not (nth(3, rtj) is None)) or
        (bsub is None) or
        pairp(xa_air_blk_params(bsub)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bsub), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bsub)), 3)) or
        (xa_air_blk_term(bsub) is None) or
        (not al_equal(str(xa_air_term_op(xa_air_blk_term(bsub))), "br")) or
        (not pairp(ra)) or
        (not al_eq(xa_air_v_op_tag(head(ra)), sym("var"))) or
        (not al_equal(xa_air_v_op_arg1(head(ra)), v))):
        return None
    else:
        is_ = xa_air_blk_insts(bsub)
        ta = xa_air_term_args(xa_air_blk_term(bsub))
        i0 = xa_air_v_inst_at(is_, 0)
        i1 = xa_air_v_inst_at(is_, 1)
        i2 = xa_air_v_inst_at(is_, 2)
        hv = xa_be_wasm_gd_dst(i0)
        sv = xa_be_wasm_gd_dst(i1)
        c1 = xa_be_wasm_gd_dst(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        ok_hdr = (
            (
                (
                    (
                        al_equal(uc.get(c1), 1) and
                        (
                            al_equal(str(xa_air_inst_op(i0)), "l.load") and
                            (
                                al_bool(al_num_eq(xa_list_len(a0), 3)) and
                                (
                                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                        (
                                            al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
                                                (
                                                    al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
                                                    (
                                                        al_equal(str(xa_air_inst_op(i1)), "l.and") and
                                                        (
                                                            al_bool(al_num_eq(xa_list_len(a1), 2)) and
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                                                                (
                                                                    al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and
                                                                        (
                                                                            al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
                                                                            (
                                                                                al_equal(str(xa_air_inst_op(i2)), "l.eq") and
                                                                                (
                                                                                    al_bool(al_num_eq(xa_list_len(a2), 2)) and
                                                                                    (
                                                                                        al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) and
                                                                                        (
                                                                                            al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) and
                                                                                                (
                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, a2)), 104) and
                                                                                                    (
                                                                                                        al_bool(al_num_eq(xa_list_len(ta), 3)) and
                                                                                                        (
                                                                                                            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                                                                                                            (
                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, ta)), c1) and
                                                                                                                (al_bool((nth(2, nth(1, ta)) is None)) and al_bool((nth(2, nth(2, ta)) is None)))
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
                    if al_truthy(c1)
                    else None
                )
                if al_truthy(sv)
                else None
            )
            if al_truthy(hv)
            else None
        )
        t1 = (nth(1, nth(1, ta)) if al_truthy(ok_hdr) else None)
        f1 = (nth(1, nth(2, ta)) if al_truthy(ok_hdr) else None)
        if (not al_truthy(ok_hdr)):
            return None
        elif (al_equal(rnm, "rt_b_vec_len") and
            al_num_eq(xa_list_len(ra), 1) and
            al_equal(uc.get(hv), 2) and
            al_equal(uc.get(sv), 3)):
            braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc)
            if ((not (braw_nm is None)) and
                al_truthy(xa_be_wasm_dm_veclen_arms_p(bmap.get(t1), bmap.get(braw_nm), v, hv, j, uc))):
                return rtj
            else:
                return None
        elif (al_equal(rnm, "rt_b_vec_ref") and
            al_num_eq(xa_list_len(ra), 2) and
            al_eq(xa_air_v_op_tag(nth(1, ra)), sym("var"))):
            k0 = icm.get(xa_air_v_op_arg1(nth(1, ra)))
            k = (k0 if ((not (k0 is None)) and (k0 >= 0)) else None)
            bt = bmap.get(t1)
            lj0 = (None if (k is None) else xa_be_wasm_dm_load_jump(bt, uc))
            t_ok = (
                (
                    True
                    if ((not (lj0 is None)) and
                        al_equal(nth(0, lj0), v) and
                        al_equal(nth(1, lj0), al_wrap((11 + al_wrap((8 * k))))) and
                        al_equal(nth(2, lj0), j))
                    else xa_be_wasm_dm_bounds_blk_p(bt, v, k, j, bmap, uc)
                )
                if (not (k is None))
                else None
            )
            if (not al_truthy(t_ok)):
                return None
            elif (al_equal(f1, bc_nm) and al_equal(uc.get(hv), 1) and al_equal(uc.get(sv), 1)):
                if al_num_eq(k, 1):
                    return ["rt_wasm_vref1", [head(ra)], j, None]
                else:
                    return rtj
            elif (al_num_eq(k, 0) and al_equal(uc.get(hv), 1) and al_equal(uc.get(sv), 3)):
                braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc)
                ljr = (None if (braw_nm is None) else xa_be_wasm_dm_load_jump(bmap.get(braw_nm), uc))
                if ((not (ljr is None)) and
                    al_equal(nth(0, ljr), v) and
                    al_equal(nth(1, ljr), 3) and
                    al_equal(nth(2, ljr), j)):
                    return rtj
                else:
                    return None
            else:
                return None
        else:
            return None

# Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
# local
def xa_be_wasm_dm_mk_blk(b, p0, rv, rnm, args, j, ex, tsrc):
    p1 = cons(
        xa_air_mk_inst([[rv, "val"]], "call.rt", cons([sym("imm-sym"), rnm], args), None, tsrc, None),
        p0
    )
    return xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_list_to_vec(reverse(p1)),
        xa_air_mk_term("jump", [[sym("blk-ref"), j, cons([sym("var"), rv], ex)]], tsrc, None),
        xa_air_blk_attrs(b)
    )

# Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
# local
def xa_be_wasm_dm_pass1(blks, bi, nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        br_ok = (
            al_bool(al_num_eq(xa_list_len(ta), 3)) and
            (
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                (al_bool((nth(2, nth(1, ta)) is None)) and al_bool((nth(2, nth(2, ta)) is None)))
            )
        )
        cn = (xa_air_v_op_arg1(nth(0, ta)) if al_truthy(br_ok) else None)
        t1 = (nth(1, nth(1, ta)) if al_truthy(br_ok) else None)
        f1 = (nth(1, nth(2, ta)) if al_truthy(br_ok) else None)
        tsrc = (None if (tm is None) else xa_air_term_src(tm))
        sbm = (
            xa_be_wasm_dm_match_sbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm)
            if al_truthy(br_ok)
            else None
        )
        tt = (xa_be_wasm_gd_tag_tail(insts, ni) if (al_truthy(br_ok) and (sbm is None)) else None)
        t5m = (
            xa_be_wasm_dm_match_tag5_vec(nth(0, tt), t1, f1, bmap, uc, icm)
            if ((not (tt is None)) and al_equal(nth(3, tt), cn) and al_num_eq(nth(4, tt), 5))
            else None
        )
        lj1 = (
            xa_be_wasm_dm_load_jump(bmap.get(t1), uc)
            if (al_truthy(br_ok) and (sbm is None) and (t5m is None))
            else None
        )
        rtj = (xa_be_wasm_dm_rt_jump(bmap.get(f1), uc) if (not (lj1 is None)) else None)
        lj2 = (xa_be_wasm_dm_load_jump(bmap.get(f1), uc) if ((not (lj1 is None)) and (rtj is None)) else None)
        rv = ("__wdm_" + str(nid))
        if (not (sbm is None)):
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - nth(0, sbm))), None), rv, nth(1, sbm), nth(2, sbm), nth(3, sbm), nth(4, sbm), tsrc),
                acc
            ))
        elif (not (t5m is None)):
            p0 = xa_be_wasm_gd_keep_tail(
                insts,
                ni,
                nth(1, tt),
                nth(2, tt),
                nth(3, tt),
                uc,
                xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None)
            )
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(xa_be_wasm_dm_mk_blk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), None, tsrc), acc))
        elif ((not (lj1 is None)) and
            (not (rtj is None)) and
            (nth(3, rtj) is None) and
            al_equal(s104m.get(cn), nth(0, lj1)) and
            al_equal(nth(0, rtj), "rt_b_vec_ref") and
            al_num_eq(xa_list_len(nth(1, rtj)), 2) and
            al_eq(xa_air_v_op_tag(head(nth(1, rtj))), sym("var")) and
            al_equal(xa_air_v_op_arg1(head(nth(1, rtj))), nth(0, lj1)) and
            al_equal(nth(2, rtj), nth(2, lj1)) and
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) and
            al_truthy((
                lambda k:
                    (
                        al_bool((not (k is None))) and
                        (al_bool((k >= 1)) and al_equal(nth(1, lj1), al_wrap((11 + al_wrap((8 * k))))))
                    )
            )(icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))))))):
            k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))))
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, ("rt_wasm_vref1" if al_num_eq(k, 1) else "rt_b_vec_ref"), ([head(nth(1, rtj))] if al_num_eq(k, 1) else nth(1, rtj)), nth(2, lj1), None, tsrc),
                acc
            ))
        elif ((not (lj1 is None)) and
            (not (lj2 is None)) and
            al_equal(nth(0, lj1), s104m.get(cn)) and
            al_equal(nth(0, lj2), nth(0, lj1)) and
            al_equal(nth(2, lj1), nth(2, lj2)) and
            al_equal(nth(1, lj1), 11) and
            al_equal(nth(1, lj2), 3)):
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, "rt_wasm_vref0", [[sym("var"), nth(0, lj1)]], nth(2, lj1), None, tsrc),
                acc
            ))
        else:
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, vt, nid, cons(b, acc))

# Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
# local
def xa_be_wasm_dm_pass2(blks, bi, nb, bmap, uc, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        hit = (
            (
                lambda i0:
                    (
                        lambda i1:
                            (
                                lambda i2:
                                    (
                                        lambda hv:
                                            (
                                                lambda sv:
                                                    (
                                                        lambda c1:
                                                            (
                                                                lambda a0:
                                                                    (
                                                                        lambda a1:
                                                                            (
                                                                                lambda a2:
                                                                                    (
                                                                                        lambda b104:
                                                                                            (
                                                                                                lambda braw:
                                                                                                    (
                                                                                                        lambda j:
                                                                                                            (
                                                                                                                cons(xa_air_v_op_arg1(nth(1, a0)), j)
                                                                                                                if (al_truthy(hv) and
                                                                                                                    al_truthy(sv) and
                                                                                                                    al_truthy(c1) and
                                                                                                                    al_truthy(j) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, ta)), c1) and
                                                                                                                    al_equal(uc.get(hv), 2) and
                                                                                                                    al_equal(uc.get(sv), 1) and
                                                                                                                    al_equal(uc.get(c1), 1) and
                                                                                                                    al_equal(str(xa_air_inst_op(i0)), "l.load") and
                                                                                                                    al_num_eq(xa_list_len(a0), 3) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
                                                                                                                    al_equal(str(xa_air_inst_op(i1)), "l.and") and
                                                                                                                    al_num_eq(xa_list_len(a1), 2) and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
                                                                                                                    al_equal(str(xa_air_inst_op(i2)), "l.eq") and
                                                                                                                    al_num_eq(xa_list_len(a2), 2) and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, a2)), 104) and
                                                                                                                    al_truthy(xa_be_wasm_dm_veclen_arms_p(b104, braw, xa_air_v_op_arg1(nth(1, a0)), hv, j, uc)))
                                                                                                                else None
                                                                                                            )
                                                                                                    )((
                                                                                                            nth(1, head(xa_air_term_args(xa_air_blk_term(b104))))
                                                                                                            if ((not (b104 is None)) and
                                                                                                                (not (xa_air_blk_term(b104) is None)) and
                                                                                                                al_equal(str(xa_air_term_op(xa_air_blk_term(b104))), "jump"))
                                                                                                            else None
                                                                                                        ))
                                                                                            )(bmap.get(nth(1, nth(2, ta))))
                                                                                    )(bmap.get(nth(1, nth(1, ta))))
                                                                            )(xa_air_inst_args(i2))
                                                                    )(xa_air_inst_args(i1))
                                                            )(xa_air_inst_args(i0))
                                                    )(xa_be_wasm_gd_dst(i2))
                                            )(xa_be_wasm_gd_dst(i1))
                                    )(xa_be_wasm_gd_dst(i0))
                            )(xa_air_v_inst_at(insts, al_wrap((ni - 1))))
                    )(xa_air_v_inst_at(insts, al_wrap((ni - 2))))
            )(xa_air_v_inst_at(insts, al_wrap((ni - 3))))
            if ((ni >= 3) and
                al_num_eq(xa_list_len(ta), 3) and
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                (nth(2, nth(1, ta)) is None) and
                (nth(2, nth(2, ta)) is None))
            else None
        )
        if (not (hit is None)):
            rv = ("__wdm_" + str(nid))
            return xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None), rv, "rt_b_vec_len", [[sym("var"), head(hit)]], tail(hit), None, xa_air_term_src(tm)),
                acc
            ))
        else:
            return xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, vt, nid, cons(b, acc))

# Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
def xa_be_wasm_diet_diamonds_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blks0 = xa_air_fn_blocks(fn)
        nb = xa_air_v_nblks(blks0)
        return xa_be_wasm_diet_diamonds_fns(tail(fns), cons(
            (
                fn
                if (nb <= 1)
                else (
                    lambda sc0:
                        (
                            lambda dm0:
                                (
                                    lambda vt0:
                                        (
                                            lambda r1:
                                                (
                                                    lambda sc1:
                                                        (
                                                            lambda r2:
                                                                xa_air_mk_fn(
                                                                    xa_air_fn_name(fn),
                                                                    xa_air_fn_params(fn),
                                                                    xa_air_fn_rets(fn),
                                                                    xa_air_fn_effects(fn),
                                                                    xa_air_fn_caps(fn),
                                                                    nth(0, r2),
                                                                    nth(1, r2),
                                                                    xa_air_fn_valord(fn),
                                                                    xa_air_fn_blkidx(fn),
                                                                    xa_air_fn_attrs(fn)
                                                                )
                                                        )(xa_be_wasm_dm_pass2(nth(0, r1), 0, nb, head(sc1), tail(sc1), nth(1, r1), nth(2, r1), None))
                                                )(xa_be_wasm_gd_scan_blks(nth(0, r1), 0, nb, {}, {}))
                                        )(xa_be_wasm_dm_pass1(blks0, 0, nb, head(sc0), tail(sc0), nth(0, dm0), nth(3, dm0), nth(4, dm0), nth(5, dm0), nth(6, dm0), vt0, 0, None))
                                )((lambda v: ({} if (v is None) else v))(xa_air_fn_valtbl(fn)))
                        )(xa_be_wasm_dm_scan_blks(blks0, 0, nb, {}, {}, {}, {}, {}, {}, {}))
                )(xa_be_wasm_gd_scan_blks(blks0, 0, nb, {}, {}))
            ),
            acc
        ))

# AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
# local
def xa_be_wasm_diet_neg_fixture_a():
    return [
        sym("air-module"),
        sym("wasmdietnega"),
        [
            sym("func"),
            sym("neg_stricter_bounds"),
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")]],
                [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1]]],
                [sym("="), [sym("w"), sym("i64")], [sym("l.val.bits"), sym("v")]],
                [sym("="), [sym("tg"), sym("i64")], [sym("l.and"), sym("w"), [sym("i"), 7]]],
                [sym("="), [sym("is5"), sym("b1")], [sym("l.eq"), sym("tg"), [sym("i"), 5]]],
                [sym("br"), sym("is5"), sym("bsub"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bsub"),
                None,
                [
                    sym("="),
                    [sym("h"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5]]
                ],
                [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248]]],
                [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104]]],
                [sym("br"), sym("i104"), sym("bt"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bt"),
                None,
                [
                    sym("="),
                    [sym("ln"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3]]
                ],
                [sym("="), [sym("ok"), sym("b1")], [sym("l.ult"), [sym("i"), 2], sym("ln")]],
                [sym("br"), sym("ok"), sym("bld"), sym("btr")]
            ],
            [
                sym("block"),
                sym("bld"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19]]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [sym("block"), sym("btr"), None, [sym("trap"), [sym("sym"), sym("bounds")]]],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r2"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                [sym("jump"), sym("bj"), sym("r2")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_k1_unrel"),
            [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
                [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1]]],
                [sym("br"), sym("p"), sym("bld"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bld"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19]]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r2"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                [sym("jump"), sym("bj"), sym("r2")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_veclen_2arg"),
            [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), [sym("effects"), sym("read")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
                [
                    sym("="),
                    [sym("h"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5]]
                ],
                [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248]]],
                [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104]]],
                [sym("br"), sym("i104"), sym("b104"), sym("braw")]
            ],
            [
                sym("block"),
                sym("b104"),
                None,
                [
                    sym("="),
                    [sym("d0"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3]]
                ],
                [sym("="), [sym("d1"), sym("i64")], [sym("l.shl"), sym("d0"), [sym("i"), 3]]],
                [sym("="), [sym("d2"), sym("val")], [sym("l.fix.word"), sym("d1")]],
                [sym("jump"), sym("bj"), sym("d2"), sym("ex")]
            ],
            [
                sym("block"),
                sym("braw"),
                None,
                [sym("="), [sym("e0"), sym("i64")], [sym("l.shr"), sym("h"), [sym("i"), 8]]],
                [sym("="), [sym("e1"), sym("i64")], [sym("l.sub"), sym("e0"), [sym("i"), 8]]],
                [sym("="), [sym("e2"), sym("val")], [sym("l.fix.word"), sym("e1")]],
                [sym("jump"), sym("bj"), sym("e2"), sym("ex")]
            ],
            [
                sym("block"),
                sym("bj"),
                [[sym("res"), sym("val")], [sym("y"), sym("i64")]],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("func"),
            sym("neg_sb_extra"),
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                [
                    sym("="),
                    [sym("s0"), sym("i64")],
                    [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
                ],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2]]],
                [sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bw"),
                None,
                [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
                [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5]]],
                [
                    sym("="),
                    [sym("ow"), sym("i64")],
                    [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0]]],
                [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bcap"),
                None,
                [
                    sym("="),
                    [sym("nr"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3]]
                ],
                [
                    sym("="),
                    [sym("cp"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11]]
                ],
                [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
                [sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bst"),
                None,
                [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], [sym("i"), 99]]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    [sym("i"), 1],
                    [sym("i"), 19],
                    sym("b8")
                ],
                [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1]]],
                [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3], sym("n1")],
                [sym("jump"), sym("bj"), sym("sb")]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_sb_nonpwf"),
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                [
                    sym("="),
                    [sym("s0"), sym("i64")],
                    [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
                ],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2]]],
                [sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bw"),
                None,
                [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
                [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5]]],
                [
                    sym("="),
                    [sym("ow"), sym("i64")],
                    [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0]]],
                [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bcap"),
                None,
                [
                    sym("="),
                    [sym("nr"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3]]
                ],
                [
                    sym("="),
                    [sym("cp"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11]]
                ],
                [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
                [sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bst"),
                None,
                [sym("="), [sym("xw"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                [sym("="), [sym("rv"), sym("i64")], [sym("l.sar"), sym("xw"), [sym("i"), 3]]],
                [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], sym("rv")]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    [sym("i"), 1],
                    [sym("i"), 19],
                    sym("b8")
                ],
                [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1]]],
                [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3], sym("n1")],
                [sym("jump"), sym("bj"), sym("sb"), [sym("i"), 42]]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                [sym("jump"), sym("bj"), sym("r"), [sym("i"), 0]]
            ],
            [
                sym("block"),
                sym("bj"),
                [[sym("res"), sym("val")], [sym("liveflag"), sym("i64")]],
                [sym("ret"), sym("res")]
            ]
        ]
    ]

# AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
# local
def xa_be_wasm_diet_neg_fixture_b():
    return [
        sym("air-module"),
        sym("wasmdietnegb"),
        [sym("data"), sym("str_rt"), sym("string"), "Runtime type error"],
        [sym("data"), sym("str_ma"), sym("string"), "corrupted ADT arity"],
        [sym("data"), sym("str_mf"), sym("string"), "Match failure"],
        [
            sym("func"),
            sym("neg_match2_esc"),
            [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
                [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8]]],
                [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("brt"),
                None,
                [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
                [sym("jump"), sym("bt"), sym("r")]
            ],
            [
                sym("block"),
                sym("bt"),
                [[sym("tp"), sym("val")]],
                [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
                [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80]]],
                [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            [
                sym("block"),
                sym("ch0"),
                None,
                [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            [
                sym("block"),
                sym("cx1"),
                None,
                [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88]]],
                [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("ch1"),
                None,
                [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            [sym("block"), sym("a0"), None, [sym("ret"), sym("tp")]],
            [sym("block"), sym("a1"), None, [sym("ret"), sym("v")]],
            [
                sym("block"),
                sym("bma"),
                None,
                [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("em")]
            ],
            [
                sym("block"),
                sym("bmf"),
                None,
                [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
            ]
        ],
        [
            sym("func"),
            sym("neg_adt_inv"),
            [[sym("a"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("a"), sym("val")]],
                [sym("="), [sym("l0"), sym("i64")], [sym("l.val.bits"), sym("a")]],
                [sym("="), [sym("l1"), sym("i64")], [sym("l.and"), sym("l0"), [sym("i"), 7]]],
                [sym("="), [sym("l2"), sym("b1")], [sym("l.eq"), sym("l1"), [sym("i"), 5]]],
                [sym("br"), sym("l2"), sym("lb0"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb0"),
                None,
                [
                    sym("="),
                    [sym("l3"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), -5]]
                ],
                [sym("="), [sym("l4"), sym("i64")], [sym("l.and"), sym("l3"), [sym("i"), 248]]],
                [sym("="), [sym("l5"), sym("b1")], [sym("l.eq"), sym("l4"), [sym("i"), 104]]],
                [sym("br"), sym("l5"), sym("and2"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and2"),
                None,
                [
                    sym("="),
                    [sym("l8"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), 3]]
                ],
                [sym("="), [sym("c8"), sym("b1")], [sym("l.ge"), sym("l8"), [sym("i"), 1]]],
                [sym("br"), sym("c8"), sym("and4"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and4"),
                None,
                [
                    sym("="),
                    [sym("v10"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("a"), [sym("i"), 11]]
                ],
                [sym("="), [sym("l11"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
                [sym("="), [sym("l12"), sym("i64")], [sym("l.and"), sym("l11"), [sym("i"), 7]]],
                [sym("="), [sym("c11"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 0]]],
                [sym("br"), sym("c11"), sym("and6"), sym("lb3")]
            ],
            [
                sym("block"),
                sym("and6"),
                None,
                [sym("="), [sym("c14"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80]]],
                [sym("br"), sym("c14"), sym("and7"), [sym("lb4"), sym("c11")]]
            ],
            [
                sym("block"),
                sym("and7"),
                None,
                [sym("="), [sym("c16"), sym("b1")], [sym("l.lt"), sym("l11"), [sym("i"), 96]]],
                [sym("br"), sym("c16"), sym("ok"), [sym("lb4"), sym("c11")]]
            ],
            [
                sym("block"),
                sym("lb3"),
                None,
                [sym("="), [sym("l18"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 6]]],
                [sym("br"), sym("l18"), sym("and8"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb4"),
                [[sym("l19"), sym("b1")]],
                [sym("br"), sym("l19"), sym("and8"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and8"),
                None,
                [sym("="), [sym("v19"), sym("val")], [sym("h.const"), [sym("i"), 10]]],
                [sym("br"), sym("c11"), sym("lb5"), sym("lb6")]
            ],
            [
                sym("block"),
                sym("lb5"),
                None,
                [sym("="), [sym("l26"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80]]],
                [sym("br"), sym("l26"), sym("and9"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb6"),
                None,
                [
                    sym("="),
                    [sym("l27"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_ge")], sym("v10"), sym("v19")]
                ],
                [sym("="), [sym("l28"), sym("i64")], [sym("l.val.bits"), sym("l27")]],
                [sym("="), [sym("l29"), sym("b1")], [sym("l.ne"), sym("l28"), [sym("i"), 7]]],
                [sym("br"), sym("l29"), sym("and9"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and9"),
                None,
                [sym("="), [sym("v21"), sym("val")], [sym("h.const"), [sym("i"), 12]]],
                [sym("="), [sym("l30"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
                [sym("="), [sym("l31"), sym("i64")], [sym("l.and"), sym("l30"), [sym("i"), 7]]],
                [sym("="), [sym("l32"), sym("b1")], [sym("l.eq"), sym("l31"), [sym("i"), 0]]],
                [sym("br"), sym("l32"), sym("lb8"), sym("lb9")]
            ],
            [
                sym("block"),
                sym("lb8"),
                None,
                [sym("="), [sym("l33"), sym("b1")], [sym("l.lt"), sym("l30"), [sym("i"), 96]]],
                [sym("br"), sym("l33"), sym("ok"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb9"),
                None,
                [
                    sym("="),
                    [sym("l34"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_lt")], sym("v10"), sym("v21")]
                ],
                [sym("="), [sym("l35"), sym("i64")], [sym("l.val.bits"), sym("l34")]],
                [sym("="), [sym("l36"), sym("b1")], [sym("l.eq"), sym("l35"), [sym("i"), 7]]],
                [sym("br"), sym("l36"), sym("ok"), sym("els1")]
            ],
            [sym("block"), sym("ok"), None, [sym("ret"), sym("a")]],
            [
                sym("block"),
                sym("els1"),
                None,
                [sym("="), [sym("er"), sym("val")], [sym("h.const"), [sym("data"), sym("str_rt")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("er")]
            ]
        ],
        [
            sym("func"),
            sym("neg_constret_coll"),
            [[sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
            [
                sym("block"),
                sym("b0"),
                None,
                [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a,s:b")]]],
                [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("sym"), sym("c")]]],
                [
                    sym("="),
                    [sym("r0"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("x0"), sym("x1")]
                ],
                [sym("ret"), sym("r0")]
            ],
            [
                sym("block"),
                sym("b1"),
                None,
                [sym("="), [sym("y0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a")]]],
                [sym("="), [sym("y1"), sym("val")], [sym("h.const"), [sym("sym"), sym("b,s:c")]]],
                [
                    sym("="),
                    [sym("r1"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("y0"), sym("y1")]
                ],
                [sym("ret"), sym("r1")]
            ]
        ],
        [
            sym("func"),
            sym("pos_constret_same"),
            [[sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), [sym("effects")], [sym("caps")]],
            [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
            [
                sym("block"),
                sym("b0"),
                None,
                [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("i"), 7]]],
                [sym("ret"), sym("x0")]
            ],
            [
                sym("block"),
                sym("b1"),
                None,
                [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("i"), 7]]],
                [sym("ret"), sym("x1")]
            ]
        ],
        [
            sym("func"),
            sym("pos_match2_ok"),
            [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
                [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8]]],
                [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("brt"),
                None,
                [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
                [sym("jump"), sym("bt"), sym("r")]
            ],
            [
                sym("block"),
                sym("bt"),
                [[sym("tp"), sym("val")]],
                [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
                [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80]]],
                [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            [
                sym("block"),
                sym("ch0"),
                None,
                [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            [
                sym("block"),
                sym("cx1"),
                None,
                [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88]]],
                [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("ch1"),
                None,
                [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            [sym("block"), sym("a0"), None, [sym("ret"), sym("v")]],
            [sym("block"), sym("a1"), None, [sym("ret"), sym("vl")]],
            [
                sym("block"),
                sym("bma"),
                None,
                [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("em")]
            ],
            [
                sym("block"),
                sym("bmf"),
                None,
                [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
            ]
        ]
    ]

# Return true iff AIR function `fn` contains a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_fn_calls_p(fn, callee):
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    return xa_be_wasm_diet_blks_call_p(blks, 0, nb, callee)

# Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_blks_call_p(blks, bi, nb, callee):
    if (bi >= nb):
        return None
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        ni = xa_air_v_ninsts(is_)
        if al_truthy(xa_be_wasm_diet_insts_call_p(is_, 0, ni, callee)):
            return True
        else:
            return xa_be_wasm_diet_blks_call_p(blks, al_wrap((bi + 1)), nb, callee)

# Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_insts_call_p(insts, i, ni, callee):
    if (i >= ni):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        a = xa_air_inst_args(ins)
        if (al_equal(str(xa_air_inst_op(ins)), "call.rt") and
            pairp(a) and
            al_eq(xa_air_v_op_tag(head(a)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(head(a))), callee)):
            return True
        else:
            return xa_be_wasm_diet_insts_call_p(insts, al_wrap((i + 1)), ni, callee)

# Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
# local
def xa_be_wasm_diet_norm_ustr_blks(blks, bi, nb, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "trap"))
            else None
        )
        ntm = (
            xa_air_mk_term(
                "trap",
                [[sym("imm-sym"), "user"], nth(1, ta)],
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
            if (al_num_eq(xa_list_len(ta), 2) and al_equal(str(xa_air_v_op_arg1(head(ta))), "user_str"))
            else tm
        )
        return xa_be_wasm_diet_norm_ustr_blks(blks, al_wrap((bi + 1)), nb, cons(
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

# Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
# local
def xa_be_wasm_diet_norm_ustr_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        bs = xa_air_fn_blocks(fn)
        return xa_be_wasm_diet_norm_ustr_fns(tail(fns), cons(
            xa_air_mk_fn(
                xa_air_fn_name(fn),
                xa_air_fn_params(fn),
                xa_air_fn_rets(fn),
                xa_air_fn_effects(fn),
                xa_air_fn_caps(fn),
                xa_be_wasm_diet_norm_ustr_blks(bs, 0, xa_air_v_nblks(bs), None),
                xa_air_fn_valtbl(fn),
                xa_air_fn_valord(fn),
                xa_air_fn_blkidx(fn),
                xa_air_fn_attrs(fn)
            ),
            acc
        ))

# Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
# local
def xa_be_wasm_diet_verify_post(m):
    m1 = xa_air_mk_mod(
        xa_air_mod_name(m),
        xa_air_mod_data(m),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(m), None),
        xa_air_mod_attrs(m)
    )
    chk = xa_air_verify_mod_opts(m1, True)
    if al_truthy(head(chk)):
        return True
    else:
        raise RuntimeError(("post-diet AIR verify failed: " + xa_air_drv_join_errs(nth(1, chk), "")))

# CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
# counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
# !caps: (!io !try)
def xa_be_wasm_diet_neg_selftest_cli():
    pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a())
    ma = (raise_err(tail(pa)) if al_truthy(xa_air_err_p(pa)) else tail(pa))
    ca = xa_air_verify_mod_opts(ma, True)
    _a0 = (True if al_truthy(head(ca)) else raise_err(xa_air_drv_join_errs(nth(1, ca), "")))
    pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b())
    mb0 = (raise_err(tail(pb)) if al_truthy(xa_air_err_p(pb)) else tail(pb))
    cb = xa_air_verify_mod_opts(mb0, True)
    _b0 = (True if al_truthy(head(cb)) else raise_err(xa_air_drv_join_errs(nth(1, cb), "")))
    dmb = xa_air_build_data_map_loop(xa_air_mod_data(mb0), {})
    mb = xa_be_wasm_spec_print_mod(mb0, dmb)
    td_cmp = [None, None, None, None, None, None, None, None, map_put({}, "compact", True)]
    td_dbg = [None, None, None, None, None, None, None, None, map_put(map_put({}, "compact", True), "dbg", True)]
    oa = xa_be_wasm_spec_f64_mod(ma, None, td_cmp)
    ob = xa_be_wasm_spec_f64_mod(mb, None, td_cmp)
    obd = xa_be_wasm_spec_f64_mod(mb, None, td_dbg)
    _v1 = xa_be_wasm_diet_verify_post(oa)
    _v2 = xa_be_wasm_diet_verify_post(ob)
    _v3 = xa_be_wasm_diet_verify_post(obd)
    fa = xa_air_mod_funcs(oa)
    fb = xa_air_mod_funcs(ob)
    fbd = xa_air_mod_funcs(obd)
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_be_wasm_diet_fn_calls_p(nth(4, fb), "rt_wasm_match_adt2")
                                            if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fbd))), 3)
                                            else None
                                        )
                                        if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fb))), 2)
                                        else None
                                    )
                                    if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(2, fb))), 3)
                                    else None
                                )
                                if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(1, fb), "rt_wasm_chk_adt")))
                                else None
                            )
                            if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(0, fb), "rt_wasm_match_adt2")))
                            else None
                        )
                        if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(4, fa))), 6)
                        else None
                    )
                    if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fa))), 6)
                    else None
                )
                if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(2, fa), "rt_b_vec_len")))
                else None
            )
            if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(1, fa), "rt_wasm_vref1")))
            else None
        )
        if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(0, fa), "rt_wasm_vref1")))
        else None
    )
    if al_truthy(ok):
        print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test")
        return 0
    else:
        raise RuntimeError("wasm compact diet negative/positive assertion failed")

