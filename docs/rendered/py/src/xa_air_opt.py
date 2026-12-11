# [Alien pure view (python) | 241 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
type XaAirOptIntList = list[int]

# List of SSA variable names used across DCE and fact-propagation passes.
type XaAirOptStrList = list[str]

# SSA variable live use-count map (`vname -> refcount`) for backward DCE.
type XaAirOptUseMap = dict[str, int]

# String/SSA-name membership set used by persistent-LCA join intersections.
type XaAirOptStrSet = dict[str, bool]

# Basic-block ID membership set used by RPO and CFG reachability traversals.
type XaAirOptIntSet = dict[int, bool]

# String-to-string lookup map alias for optimizer metadata passes.
type XaAirOptStrMap = dict[str, str]

# Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
# Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
def xa_air_opt_fx_wrap(n) -> int:
    if al_truthy(xa_air_l_fixnum_fits(n)):
        return n
    else:
        m = 2305843009213693952
        r = (n % m)
        if (r >= 1152921504606846976):
            return (r - m)
        else:
            return r

# Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
def xa_air_opt_pow2_exp_loop(n, p, k: int) -> int:
    if (k > 60):
        return -1
    elif al_num_eq(n, p):
        return k
    elif (n < p):
        return -1
    else:
        return xa_air_opt_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))

# Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
# Used by AIR-L strength reduction to lower constant l.mul into l.shl.
def xa_air_opt_pow2_exp(n) -> int:
    if ((not numberp(n)) or (n < 2)):
        return -1
    else:
        return xa_air_opt_pow2_exp_loop(n, 2, 1)

# Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
def xa_air_opt_pow2_val(k: int, acc):
    if (k <= 0):
        return acc
    else:
        return xa_air_opt_pow2_val(al_wrap((k - 1)), (acc * 2))

# Unsigned 64-bit less-than comparison on signed two's-complement integers.
# Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
def xa_air_opt_u64_lt(a, b) -> bool:
    if ((a >= 0) and (b < 0)):
        return True
    elif ((a < 0) and (b >= 0)):
        return None
    else:
        return al_bool((a < b))

# Structural (equal) membership check over a list for fact deduplication and CFG queries.
def xa_air_opt_list_has_eq_p(xs: list[Any], item) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), item):
        return True
    else:
        return xa_air_opt_list_has_eq_p(tail(xs), item)

# Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
def xa_air_opt_facts_add(facts: list[Any], f) -> list[Any]:
    if (f is None):
        return facts
    elif al_truthy(xa_air_opt_list_has_eq_p(facts, f)):
        return facts
    else:
        return cons(f, facts)

# Unions two fact lists into a single deduplicated fact list.
def xa_air_opt_facts_merge(base: list[Any], extra: list[Any]) -> list[Any]:
    if (extra is None):
        return base
    else:
        return xa_air_opt_facts_merge(xa_air_opt_facts_add(base, head(extra)), tail(extra))

# Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
def xa_air_opt_attrs_del_loop(attrs: list[Any], key: str, acc: list[Any]) -> list[Any]:
    if (attrs is None):
        return reverse(acc)
    else:
        it = head(attrs)
        if al_truthy((
            (
                True
                if al_equal(str(head(it)), key)
                else (
                    (
                        al_equal(str(it), key)
                        if al_truthy((lambda c: (al_bool(al_num_eq(c, 40)) or al_bool(al_num_eq(c, 39))))(al_at(key, 0)))
                        else None
                    )
                    if (al_len(key) > 0)
                    else None
                )
            )
            if pairp(it)
            else al_equal(str(it), key)
        )):
            return xa_air_opt_attrs_del_loop(tail(attrs), key, acc)
        else:
            return xa_air_opt_attrs_del_loop(tail(attrs), key, cons(it, acc))

# Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
def xa_air_opt_attrs_set(attrs: list[Any], key: str, val) -> list[Any]:
    return cons([key, val], xa_air_opt_attrs_del_loop(attrs, key, None))

# Deletes all entries matching a key from an instruction or block attribute list.
def xa_air_opt_attrs_del(attrs: list[Any], key: str) -> list[Any]:
    return xa_air_opt_attrs_del_loop(attrs, key, None)

# Persistent-LCA fact-map: (vec hamt log depth)
# log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
# Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
def xa_air_opt_fmap_empty() -> list[Any]:
    return [{}, None, 0]

# Looks up the proven fact list recorded for an SSA value name in a fact-map.
def xa_air_opt_fmap_get(fm: list[Any], vn: str) -> list[Any]:
    return fm[0].get(vn)

# Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
def xa_air_opt_fmap_put(fm: list[Any], vn: str, flist: list[Any]) -> list[Any]:
    if (flist is None):
        return fm
    else:
        m = fm[0]
        nm = map_put(m, vn, flist)
        nlog = [vn, nm, fm[1]]
        return [nm, nlog, al_wrap((fm[2] + 1))]

# Records a non-empty fact list for an SSA value only if no entry already exists.
def xa_air_opt_fmap_put_once(fm: list[Any], vn: str, flist: list[Any]) -> list[Any]:
    if ((flist is None) or (vn in fm[0])):
        return fm
    else:
        return xa_air_opt_fmap_put(fm, vn, flist)

# Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
def xa_air_opt_fmap_add(fm: list[Any], vn, f) -> list[Any]:
    if ((vn is None) or (f is None)):
        return fm
    else:
        cur = xa_air_opt_fmap_get(fm, vn)
        nfl = xa_air_opt_facts_add(cur, f)
        if al_eq(nfl, cur):
            return fm
        else:
            return xa_air_opt_fmap_put(fm, vn, nfl)

# Merges every fact from a list into an SSA value's entry in a fact-map.
def xa_air_opt_fmap_add_list(fm: list[Any], vn, flist: list[Any]) -> list[Any]:
    if (flist is None):
        return fm
    else:
        return xa_air_opt_fmap_add_list(xa_air_opt_fmap_add(fm, vn, head(flist)), vn, tail(flist))

# Computes the set intersection of two fact lists for conservative CFG join-point merging.
def xa_air_opt_facts_inter_loop(fl1: list[Any], fl2: list[Any], acc: list[Any]) -> list[Any]:
    if (fl1 is None):
        return reverse(acc)
    else:
        f = head(fl1)
        if al_truthy(xa_air_opt_list_has_eq_p(fl2, f)):
            return xa_air_opt_facts_inter_loop(tail(fl1), fl2, cons(f, acc))
        else:
            return xa_air_opt_facts_inter_loop(tail(fl1), fl2, acc)

# Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
def xa_air_opt_fmap_inter_loop(keys: XaAirOptStrList, m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (keys is None):
        return acc
    else:
        vn = head(keys)
        fl1 = m1.get(vn)
        fl2 = m2.get(vn)
        if ((fl1 is None) or (fl2 is None)):
            return xa_air_opt_fmap_inter_loop(tail(keys), m1, m2, acc)
        else:
            common = xa_air_opt_facts_inter_loop(fl1, fl2, None)
            return xa_air_opt_fmap_inter_loop(tail(keys), m1, m2, (acc if (common is None) else xa_air_opt_fmap_put(acc, vn, common)))

# Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
# plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
def xa_air_opt_lca_walk(l1, d1: int, l2, d2: int, k1s: XaAirOptStrList, k2s: XaAirOptStrList, steps: int) -> list[Any]:
    if al_eq(l1, l2):
        return [True, l1, d1, k1s, k2s]
    elif (steps >= 512):
        return [None, None, 0, None, None]
    elif (d1 > d2):
        return xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2, d2, cons(l1[0], k1s), k2s, al_wrap((steps + 1)))
    elif (d2 > d1):
        return xa_air_opt_lca_walk(l1, d1, l2[2], al_wrap((d2 - 1)), k1s, cons(l2[0], k2s), al_wrap((steps + 1)))
    else:
        return xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2[2], al_wrap((d2 - 1)), cons(l1[0], k1s), cons(l2[0], k2s), al_wrap((steps + 1)))

# Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins.
# local
def xa_air_opt_lca_mem_p(k: str, xs) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), k):
        return True
    else:
        return xa_air_opt_lca_mem_p(k, tail(xs))

# Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold.
# local
# !unique: acc: !map, -> !map
def xa_air_opt_lca_to_set(xs, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (xs is None):
        return acc
    else:
        return xa_air_opt_lca_to_set(tail(xs), map_put(acc, head(xs), True))

# Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup.
# local
def xa_air_opt_lca_k2(k2s):
    t1 = (tail(k2s) if pairp(k2s) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    t4 = (tail(t3) if pairp(t3) else None)
    if (t4 is None):
        return k2s
    else:
        return xa_air_opt_lca_to_set(k2s, {})

# Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`.
# local
def xa_air_opt_lca_has_p(k: str, k2) -> bool:
    if mapp(k2):
        return al_bool((k in k2))
    else:
        return xa_air_opt_lca_mem_p(k, k2)

# Intersects only the delta keys modified since the LCA of two persistent fact-maps.
# !unique: seen: !map
def xa_air_opt_fmap_inter_delta(k1s: XaAirOptStrList, k2, seen: dict[Any, Any], m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (k1s is None):
        return acc
    else:
        vn = head(k1s)
        if ((not al_truthy(xa_air_opt_lca_has_p(vn, k2))) or (vn in seen)):
            return xa_air_opt_fmap_inter_delta(tail(k1s), k2, seen, m1, m2, acc)
        else:
            fl1 = m1.get(vn)
            fl2 = m2.get(vn)
            if ((fl1 is None) or (fl2 is None)):
                return xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, True), m1, m2, acc)
            else:
                common = xa_air_opt_facts_inter_loop(fl1, fl2, None)
                cur = xa_air_opt_fmap_get(acc, vn)
                if ((common is None) or al_equal(common, cur)):
                    return xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, True), m1, m2, acc)
                else:
                    return xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, True), m1, m2, xa_air_opt_fmap_put(acc, vn, common))

# Fallback cap only when two maps share no common ancestor within 512 log steps.
def xa_air_opt_join_limit() -> int:
    return 1536

# Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
def xa_air_opt_fmap_inter(fm1: list[Any], fm2: list[Any]) -> list[Any]:
    if al_eq(fm1, fm2):
        return fm1
    else:
        d1 = fm1[2]
        d2 = fm2[2]
        if (al_num_eq(d1, 0) or al_num_eq(d2, 0)):
            return xa_air_opt_fmap_empty()
        else:
            m1 = fm1[0]
            m2 = fm2[0]
            if al_eq(m1, m2):
                return fm1
            else:
                lca = xa_air_opt_lca_walk(fm1[1], d1, fm2[1], d2, None, None, 0)
                if al_truthy(nth(0, lca)):
                    blog = nth(1, lca)
                    bd = nth(2, lca)
                    k1s = nth(3, lca)
                    k2s = nth(4, lca)
                    if ((k1s is None) and al_eq(blog, fm1[1])):
                        return fm1
                    elif ((k2s is None) and al_eq(blog, fm2[1])):
                        return fm2
                    elif ((k1s is None) or (k2s is None)):
                        if (blog is None):
                            return xa_air_opt_fmap_empty()
                        else:
                            return [blog[1], blog, bd]
                    elif (tail(k1s) is None):
                        k = head(k1s)
                        base = (xa_air_opt_fmap_empty() if (blog is None) else [blog[1], blog, bd])
                        if al_truthy(xa_air_opt_lca_mem_p(k, k2s)):
                            fl1 = m1.get(k)
                            fl2 = m2.get(k)
                            if ((fl1 is None) or (fl2 is None)):
                                return base
                            else:
                                common = xa_air_opt_facts_inter_loop(fl1, fl2, None)
                                if ((common is None) or al_equal(common, xa_air_opt_fmap_get(base, k))):
                                    return base
                                else:
                                    return xa_air_opt_fmap_put(base, k, common)
                        else:
                            return base
                    else:
                        return xa_air_opt_fmap_inter_delta(k1s, xa_air_opt_lca_k2(k2s), {}, m1, m2, (xa_air_opt_fmap_empty() if (blog is None) else [blog[1], blog, bd]))
                else:
                    n1 = al_len(m1)
                    n2 = al_len(m2)
                    if ((n1 > xa_air_opt_join_limit()) or (n2 > xa_air_opt_join_limit())):
                        return xa_air_opt_fmap_empty()
                    elif (n1 <= n2):
                        return xa_air_opt_fmap_inter_loop(map_keys(m1), m1, m2, xa_air_opt_fmap_empty())
                    else:
                        return xa_air_opt_fmap_inter_loop(map_keys(m2), m2, m1, xa_air_opt_fmap_empty())

# Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
def xa_air_opt_pmap_empty() -> list[Any]:
    return [{}, None, 0]

# Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
def xa_air_opt_pmap_get(pm: list[Any], k: str):
    return xa_sb_get(k, pm[0])

# Tests whether a key is bound in a persistent-LCA scalar map.
def xa_air_opt_pmap_has_p(pm: list[Any], k: str) -> bool:
    return al_bool((k in pm[0]))

# Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
def xa_air_opt_pmap_put(pm: list[Any], k: str, v) -> list[Any]:
    if (k in pm[0]):
        return pm
    else:
        return xa_air_opt_pmap_add(pm, k, v)

# Extends a persistent scalar map when the caller already proved the key absent.
def xa_air_opt_pmap_add(pm: list[Any], k: str, v) -> list[Any]:
    nm = map_put(pm[0], k, v)
    nlog = [k, nm, pm[1]]
    return [nm, nlog, al_wrap((pm[2] + 1))]

# Intersects delta keys modified since the LCA of two persistent scalar maps.
# !unique: seen: !map
def xa_air_opt_pmap_inter_delta(k1s: XaAirOptStrList, k2, seen: dict[Any, Any], m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (k1s is None):
        return acc
    else:
        k = head(k1s)
        if ((not al_truthy(xa_air_opt_lca_has_p(k, k2))) or (k in seen)):
            return xa_air_opt_pmap_inter_delta(tail(k1s), k2, seen, m1, m2, acc)
        else:
            h1 = xa_sb_get(k, m1)
            h2 = xa_sb_get(k, m2)
            if ((not (h1 is None)) and (not (h2 is None)) and al_equal(tail(h1), tail(h2))):
                return xa_air_opt_pmap_inter_delta(tail(k1s), k2, map_put(seen, k, True), m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
            else:
                return xa_air_opt_pmap_inter_delta(tail(k1s), k2, map_put(seen, k, True), m1, m2, acc)

# Intersects two scalar maps over an explicit key list when LCA fallback triggers.
def xa_air_opt_pmap_inter_keys(keys: XaAirOptStrList, m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (keys is None):
        return acc
    else:
        k = head(keys)
        h1 = xa_sb_get(k, m1)
        h2 = xa_sb_get(k, m2)
        if ((not (h1 is None)) and (not (h2 is None)) and al_equal(tail(h1), tail(h2))):
            return xa_air_opt_pmap_inter_keys(tail(keys), m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
        else:
            return xa_air_opt_pmap_inter_keys(tail(keys), m1, m2, acc)

# Intersects two persistent-LCA scalar maps at a CFG join point.
def xa_air_opt_pmap_inter(pm1: list[Any], pm2: list[Any]) -> list[Any]:
    if al_eq(pm1, pm2):
        return pm1
    else:
        d1 = pm1[2]
        d2 = pm2[2]
        if (al_num_eq(d1, 0) or al_num_eq(d2, 0)):
            return xa_air_opt_pmap_empty()
        else:
            m1 = pm1[0]
            m2 = pm2[0]
            if al_eq(m1, m2):
                return pm1
            else:
                lca = xa_air_opt_lca_walk(pm1[1], d1, pm2[1], d2, None, None, 0)
                if al_truthy(nth(0, lca)):
                    blog = nth(1, lca)
                    bd = nth(2, lca)
                    k1s = nth(3, lca)
                    k2s = nth(4, lca)
                    if ((k1s is None) and al_eq(blog, pm1[1])):
                        return pm1
                    elif ((k2s is None) and al_eq(blog, pm2[1])):
                        return pm2
                    elif ((k1s is None) or (k2s is None)):
                        if (blog is None):
                            return xa_air_opt_pmap_empty()
                        else:
                            return [blog[1], blog, bd]
                    elif (tail(k1s) is None):
                        k = head(k1s)
                        base = (xa_air_opt_pmap_empty() if (blog is None) else [blog[1], blog, bd])
                        if al_truthy(xa_air_opt_lca_mem_p(k, k2s)):
                            v1 = m1.get(k)
                            if al_equal(v1, m2.get(k)):
                                return xa_air_opt_pmap_add(base, k, v1)
                            else:
                                return base
                        else:
                            return base
                    else:
                        return xa_air_opt_pmap_inter_delta(k1s, xa_air_opt_lca_k2(k2s), {}, m1, m2, (xa_air_opt_pmap_empty() if (blog is None) else [blog[1], blog, bd]))
                else:
                    n1 = al_len(m1)
                    n2 = al_len(m2)
                    if ((n1 > xa_air_opt_join_limit()) or (n2 > xa_air_opt_join_limit())):
                        return xa_air_opt_pmap_empty()
                    elif (n1 <= n2):
                        return xa_air_opt_pmap_inter_keys(map_keys(m1), m1, m2, xa_air_opt_pmap_empty())
                    else:
                        return xa_air_opt_pmap_inter_keys(map_keys(m2), m2, m1, xa_air_opt_pmap_empty())

# Generic operand substitution (subst maps vname -> operand)
# Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
def xa_air_opt_subst_resolve(opnd, subst, steps):
    if ((steps >= 64) or (not pairp(opnd)) or (not al_eq(head(opnd), sym("var")))):
        return opnd
    else:
        rep = subst.get(nth(1, opnd))
        if (rep is None):
            return opnd
        else:
            return xa_air_opt_subst_resolve(rep, subst, al_wrap((steps + 1)))

# Rewrites a target's edge arguments only when an actual copy substitution is present.
def xa_air_opt_subst_blkref(opnd, subst):
    if (pairp(opnd) and al_eq(head(opnd), sym("blk-ref"))):
        args = nth(2, opnd)
        nargs = xa_air_opt_subst_ops_if_changed(args, args, subst)
        if al_eq(args, nargs):
            return opnd
        else:
            return [sym("blk-ref"), nth(1, opnd), nargs]
    else:
        return opnd

# Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
def xa_air_opt_subst_op(opnd, subst):
    if (not pairp(opnd)):
        return opnd
    else:
        tag = head(opnd)
        if al_eq(tag, sym("var")):
            return xa_air_opt_subst_resolve(opnd, subst, 0)
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_opt_subst_blkref(opnd, subst)
        elif al_eq(tag, sym("sw-arm")):
            r0 = xa_air_opt_subst_blkref(nth(2, opnd), subst)
            if al_eq(r0, nth(2, opnd)):
                return opnd
            else:
                return [sym("sw-arm"), nth(1, opnd), r0]
        else:
            return opnd

# Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
# local
def xa_air_opt_subst_ops_prefix_rev(ops, until, acc):
    if al_eq(ops, until):
        return acc
    else:
        return xa_air_opt_subst_ops_prefix_rev(tail(ops), until, cons(head(ops), acc))

# Reuses unchanged operands, copying the prefix only at the first replacement.
# local
def xa_air_opt_subst_ops_if_changed(ops, orig, subst):
    if (ops is None):
        return orig
    else:
        op = head(ops)
        next = xa_air_opt_subst_op(op, subst)
        if al_eq(op, next):
            return xa_air_opt_subst_ops_if_changed(tail(ops), orig, subst)
        else:
            return xa_air_opt_subst_ops(tail(ops), subst, cons(next, xa_air_opt_subst_ops_prefix_rev(orig, ops, None)))

# Applies operand substitution across an instruction or terminator operand list in order.
def xa_air_opt_subst_ops(ops, subst, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_opt_subst_ops(tail(ops), subst, cons(xa_air_opt_subst_op(head(ops), subst), acc))

# Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
def xa_air_opt_subst_facts_need_p(facts, subst):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and
        al_equal(head(head(facts)), "len-of") and
        pairp(tail(head(facts))) and
        (nth(1, head(facts)) in subst)):
        return True
    else:
        return xa_air_opt_subst_facts_need_p(tail(facts), subst)

# Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
def xa_air_opt_subst_facts(facts, subst, acc):
    if (facts is None):
        return reverse(acc)
    else:
        f = head(facts)
        if (pairp(f) and al_equal(head(f), "len-of") and pairp(tail(f)) and (nth(1, f) in subst)):
            rep = xa_air_opt_subst_resolve([sym("var"), nth(1, f)], subst, 0)
            return xa_air_opt_subst_facts(tail(facts), subst, (
                cons(["len-of", head(tail(rep))], acc)
                if (pairp(rep) and al_eq(head(rep), sym("var")))
                else acc
            ))
        else:
            return xa_air_opt_subst_facts(tail(facts), subst, cons(f, acc))

# Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
# so verifier invariants hold when a refined value folds to a constant.
def xa_air_opt_subst_inst(ins, subst):
    if al_num_eq(al_len(subst), 0):
        return ins
    else:
        args = xa_air_inst_args(ins)
        facts = xa_air_inst_facts(ins)
        nargs = xa_air_opt_subst_ops_if_changed(args, args, subst)
        nfacts = (
            xa_air_opt_subst_facts(facts, subst, None)
            if (pairp(facts) and al_truthy(xa_air_opt_subst_facts_need_p(facts, subst)))
            else facts
        )
        if (al_eq(nargs, args) and al_eq(nfacts, facts)):
            return ins
        else:
            op = xa_air_inst_op(ins)
            kept_args = (
                cons(head(args), tail(nargs))
                if ((not al_eq(args, nargs)) and
                    pairp(nargs) and
                    (al_equal(op, "h.refine") or al_eq(op, sym("h.refine"))) and
                    (not al_eq(xa_air_v_op_tag(head(nargs)), sym("var"))))
                else nargs
            )
            return xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                op,
                kept_args,
                nfacts,
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )

# Applies operand substitution to every instruction in a block's instruction vector.
def xa_air_opt_subst_insts_loop(insts, i, n, subst, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_subst_insts_loop(insts, al_wrap((i + 1)), n, subst, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), subst), acc))

# Applies operand substitution to all operands and block-reference args of a block terminator.
def xa_air_opt_subst_term(term, subst):
    if ((term is None) or al_num_eq(al_len(subst), 0)):
        return term
    else:
        args = xa_air_term_args(term)
        nargs = xa_air_opt_subst_ops_if_changed(args, args, subst)
        if al_eq(nargs, args):
            return term
        else:
            return xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))

# Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
def xa_air_opt_subst_insts_if_changed(insts: list[Any], i: int, n: int, subst):
    if (i >= n):
        return insts
    else:
        ins = al_vec_ref(insts, i)
        next = xa_air_opt_subst_inst(ins, subst)
        if al_eq(ins, next):
            return xa_air_opt_subst_insts_if_changed(insts, al_wrap((i + 1)), n, subst)
        else:
            return xa_air_opt_subst_insts_loop(insts, al_wrap((i + 1)), n, subst, cons(next, xa_air_opt_gvn_prefix(insts, 0, i, None)))

# True when some block parameter carries a `len-of` fact naming a substituted value.
def xa_air_opt_subst_params_need_p(ps, subst):
    if (ps is None):
        return None
    elif (pairp(head(ps)) and
        pairp(tail(head(ps))) and
        pairp(tail(tail(head(ps)))) and
        al_truthy(xa_air_opt_subst_facts_need_p(nth(2, head(ps)), subst))):
        return True
    else:
        return xa_air_opt_subst_params_need_p(tail(ps), subst)

# Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
# eliminated or renamed referent never leaves a dangling parameter fact.
def xa_air_opt_subst_params(ps, subst):
    if (not al_truthy(xa_air_opt_subst_params_need_p(ps, subst))):
        return ps
    else:
        return xa_air_opt_subst_params_loop(ps, subst, None)

# Tail-recursive list loop backing xa-air-opt-subst-params.
def xa_air_opt_subst_params_loop(ps, subst, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_air_opt_subst_params_loop(tail(ps), subst, cons(
            (
                [nth(0, p), nth(1, p), xa_air_opt_subst_facts(nth(2, p), subst, None)]
                if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))))
                else p
            ),
            acc
        ))

# Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
# fact in a block vector.
def xa_air_opt_apply_subst_blks(blocks, b, nb, subst, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        ninsts = xa_air_opt_subst_insts_if_changed(insts, 0, al_len(insts), subst)
        nterm = xa_air_opt_subst_term(term, subst)
        params = xa_air_blk_params(blk)
        nparams = xa_air_opt_subst_params(params, subst)
        nblk = (
            blk
            if (al_eq(ninsts, insts) and al_eq(nterm, term) and al_eq(nparams, params))
            else xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nparams,
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            )
        )
        return xa_air_opt_apply_subst_blks(blocks, al_wrap((b + 1)), nb, subst, cons(nblk, acc))

# Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`.
# !unique: dst: !map, -> !map
def xa_air_copy_to_umap(ks, src, dst: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return dst
    else:
        return xa_air_copy_to_umap(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))

# Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
# renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
# local
# !unique: valtbl: !map, blkidx: !map
def xa_air_opt_rebuild_u(blocks: list[Any], b: int, nb: int, full_p, blk_acc, bparams, cur_b: int, insts, i: int, ni: int, dsts, iop, ifacts, valtbl: dict[Any, Any], valord_rev, vid: int, blkidx: dict[Any, Any]):
    if pairp(dsts):
        d = head(dsts)
        return xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, i, ni, tail(dsts), iop, ifacts, map_put(valtbl, head(d), [vid, head(tail(d)), ifacts, cur_b, al_wrap((i - 1)), iop]), cons(head(d), valord_rev), al_wrap((vid + 1)), blkidx)
    elif pairp(bparams):
        p = head(bparams)
        return xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, tail(bparams), cur_b, insts, i, ni, None, None, None, map_put(valtbl, head(p), [vid, head(tail(p)), nth(2, p), cur_b, -1, "param"]), cons(head(p), valord_rev), al_wrap((vid + 1)), blkidx)
    elif (i < ni):
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        if (ds is None):
            return xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, None, None, None, valtbl, valord_rev, vid, blkidx)
        else:
            op = xa_air_inst_op(ins)
            facts = xa_air_inst_facts(ins)
            d0 = head(ds)
            if (tail(ds) is None):
                return xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, None, None, None, map_put(valtbl, head(d0), [vid, head(tail(d0)), facts, cur_b, i, op]), cons(head(d0), valord_rev), al_wrap((vid + 1)), blkidx)
            else:
                return xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, ds, op, facts, valtbl, valord_rev, vid, blkidx)
    elif (b >= nb):
        if al_truthy(full_p):
            return [xa_air_list_to_vec(reverse(blk_acc)), valtbl, reverse(valord_rev), blkidx]
        else:
            return [valtbl, reverse(valord_rev)]
    else:
        blk0 = al_vec_ref(blocks, b)
        bid = xa_air_blk_id(blk0)
        if ((not al_truthy(full_p)) and (not al_equal(bid, b))):
            return None
        else:
            bname = xa_air_blk_name(blk0)
            bps = xa_air_blk_params(blk0)
            is_ = xa_air_blk_insts(blk0)
            nblk = (
                blk0
                if ((not al_truthy(full_p)) or al_num_eq(bid, b))
                else xa_air_mk_blk(b, bname, bps, is_, xa_air_blk_term(blk0), xa_air_blk_attrs(blk0))
            )
            return xa_air_opt_rebuild_u(blocks, al_wrap((b + 1)), nb, full_p, (cons(nblk, blk_acc) if al_truthy(full_p) else None), bps, b, is_, 0, al_len(is_), None, None, None, valtbl, valord_rev, vid, (map_put(blkidx, bname, b) if al_truthy(full_p) else blkidx))

# Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
def xa_air_opt_rebuild_blks_loop(blocks, b, nb, blk_acc, valtbl, valord_rev, vid, blkidx):
    return xa_air_opt_rebuild_u(blocks, b, nb, True, blk_acc, None, b, None, 0, 0, None, None, None, ({} if al_num_eq(al_len(valtbl), 0) else xa_air_copy_to_umap(map_keys(valtbl), valtbl, {})), valord_rev, vid, ({} if al_num_eq(al_len(blkidx), 0) else xa_air_copy_to_umap(map_keys(blkidx), blkidx, {})))

# Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
def xa_air_opt_rebuild_fn(fn, blocks):
    bi = xa_air_opt_rebuild_u(blocks, 0, al_len(blocks), True, None, None, 0, None, 0, 0, None, None, None, {}, None, 0, {})
    return xa_air_mk_fn(
        xa_air_fn_name(fn),
        xa_air_fn_params(fn),
        xa_air_fn_rets(fn),
        xa_air_fn_effects(fn),
        xa_air_fn_caps(fn),
        nth(0, bi),
        nth(1, bi),
        nth(2, bi),
        nth(3, bi),
        xa_air_fn_attrs(fn)
    )

# The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
# `(valtbl valord)`, or nil as soon as a block's id differs from its index.
def xa_air_opt_rebuild_vt_loop(blocks, b: int, nb: int, valtbl, valord_rev, vid: int):
    return xa_air_opt_rebuild_u(blocks, b, nb, None, None, None, b, None, 0, 0, None, None, None, ({} if al_num_eq(al_len(valtbl), 0) else xa_air_copy_to_umap(map_keys(valtbl), valtbl, {})), valord_rev, vid, {})

# xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
# valtbl and valord, falling back to the full rebuild when a block id does not match its position.
def xa_air_opt_rebuild_fn_bi(fn, blocks, blkidx):
    vr = xa_air_opt_rebuild_u(blocks, 0, al_len(blocks), None, None, None, 0, None, 0, 0, None, None, None, {}, None, 0, {})
    if (vr is None):
        return xa_air_opt_rebuild_fn(fn, blocks)
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            blocks,
            nth(0, vr),
            nth(1, vr),
            blkidx,
            xa_air_fn_attrs(fn)
        )

# Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
# Fast fixnum membership check over a short list of block IDs.
def xa_air_opt_int_in_list_p(x, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), x):
        return True
    else:
        return xa_air_opt_int_in_list_p(x, tail(xs))

# Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
def xa_air_opt_ints_to_map(xs, m):
    if (xs is None):
        return m
    else:
        return xa_air_opt_ints_to_map(tail(xs), map_put(m, head(xs), True))

# Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
def xa_air_opt_blk_succs_args(args, blkidx, acc, seen, cnt):
    if (args is None):
        return [acc, seen, cnt]
    else:
        a = head(args)
        tag = (head(a) if pairp(a) else None)
        bid = (blkidx.get(nth(1, a)) if al_eq(tag, sym("blk-ref")) else ((
            lambda bref:
                (blkidx.get(nth(1, bref)) if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))) else None)
        )(nth(2, a)) if al_eq(tag, sym("sw-arm")) else None))
        if (bid is None):
            return xa_air_opt_blk_succs_args(tail(args), blkidx, acc, seen, cnt)
        elif (seen is None):
            if al_truthy(xa_air_opt_int_in_list_p(bid, acc)):
                return xa_air_opt_blk_succs_args(tail(args), blkidx, acc, None, cnt)
            else:
                nacc = cons(bid, acc)
                ncnt = al_wrap((cnt + 1))
                nseen = (xa_air_opt_ints_to_map(nacc, {}) if (ncnt >= 8) else None)
                return xa_air_opt_blk_succs_args(tail(args), blkidx, nacc, nseen, ncnt)
        elif (bid in seen):
            return xa_air_opt_blk_succs_args(tail(args), blkidx, acc, seen, cnt)
        else:
            return xa_air_opt_blk_succs_args(tail(args), blkidx, cons(bid, acc), map_put(seen, bid, True), al_wrap((cnt + 1)))

# Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
def xa_air_opt_blk_succs_insts(insts, i, n, blkidx, acc, seen, cnt):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        if (al_equal(op, "h.catch.enter") or
            al_eq(op, sym("h.catch.enter")) or
            al_equal(op, "h.case") or
            al_eq(op, sym("h.case"))):
            res = xa_air_opt_blk_succs_args(xa_air_inst_args(ins), blkidx, acc, seen, cnt)
            return xa_air_opt_blk_succs_insts(insts, al_wrap((i + 1)), n, blkidx, nth(0, res), nth(1, res), nth(2, res))
        else:
            return xa_air_opt_blk_succs_insts(insts, al_wrap((i + 1)), n, blkidx, acc, seen, cnt)

# Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
# local
def xa_air_opt_insts_has_hcase_p(insts: list[Any], i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        op = xa_air_inst_op(al_vec_ref(insts, i))
        if (al_equal(op, "h.case") or al_eq(op, sym("h.case"))):
            return True
        else:
            return xa_air_opt_insts_has_hcase_p(insts, al_wrap((i + 1)), n)

# Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
def xa_air_opt_rpo_has_hcase_p(rpo, blocks: list[Any]) -> bool:
    if (rpo is None):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, head(rpo)))
        if al_truthy(xa_air_opt_insts_has_hcase_p(insts, 0, al_len(insts))):
            return True
        else:
            return xa_air_opt_rpo_has_hcase_p(tail(rpo), blocks)

# True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
# lane value (the third argument) and stores it raw.
def xa_air_opt_fset_rt_p(rtn):
    return (
        al_equal(rtn, "rt_fbip_f64_vec_set") or
        (
            al_equal(rtn, "rt_b_f64_vec_set") or
            (
                al_equal(rtn, "rt_fbip_f32_vec_set") or
                (
                    al_equal(rtn, "rt_b_f32_vec_set") or
                    (al_equal(rtn, "rt_ffi_write_f64") or al_equal(rtn, "rt_ffi_write_f32"))
                )
            )
        )
    )

# The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
# terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
# loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
# `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
# outside terminator edges) or a `handler` block gets `ok` unchanged.
def xa_air_opt_edge_fed_params(blocks, nb, bps, ok):
    if ((nb <= 1) or
        al_truthy(xa_air_opt_efp_bail_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return ok
    else:
        rpo = xa_air_opt_rpo_dense(blocks, xa_air_opt_efp_bidx(blocks, 0, nb, {}), None, None)
        cs = xa_air_opt_efp_cands(rpo, blocks, ok, {})
        if al_num_eq(al_len(cs), 0):
            return ok
        else:
            inc = xa_air_opt_efp_incoming(rpo, blocks, bps, {})
            return xa_air_opt_efp_merge(map_keys(cs), xa_air_opt_efp_fix(map_keys(cs), cs, inc, ok, None), ok)

# Block-name to index map over `blocks` from `b` to `nb`.
# local
def xa_air_opt_efp_bidx(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_efp_bidx(blocks, al_wrap((b + 1)), nb, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, b)), b))

# True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`.
# local
def xa_air_opt_efp_bail_p(blocks, b, nb):
    if (b >= nb):
        return None
    elif al_truthy((
        lambda ins:
            al_or(xa_air_opt_insts_has_hcase_p(ins, 0, al_len(ins)), lambda: xa_air_opt_efp_catch_p(ins, 0))
    )(xa_air_blk_insts(al_vec_ref(blocks, b)))):
        return True
    else:
        return xa_air_opt_efp_bail_p(blocks, al_wrap((b + 1)), nb)

# True when an instruction of `ins` from `i` is an `h.catch.enter`.
# local
def xa_air_opt_efp_catch_p(ins, i):
    if (i >= al_len(ins)):
        return None
    elif al_equal(str(xa_air_inst_op(al_vec_ref(ins, i))), "h.catch.enter"):
        return True
    else:
        return xa_air_opt_efp_catch_p(ins, al_wrap((i + 1)))

# The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set.
# local
def xa_air_opt_efp_cands(rpo, blocks, ok, acc):
    if (rpo is None):
        return acc
    elif al_num_eq(head(rpo), 0):
        return xa_air_opt_efp_cands(tail(rpo), blocks, ok, acc)
    else:
        return xa_air_opt_efp_cands(tail(rpo), blocks, ok, xa_air_opt_efp_cand_ps(xa_air_blk_params(al_vec_ref(blocks, head(rpo))), ok, acc))

# xa-air-opt-efp-cands over one parameter list.
# local
def xa_air_opt_efp_cand_ps(ps, ok, acc):
    if (ps is None):
        return acc
    elif (al_equal(str(nth(1, head(ps))), "val") and (not (nth(0, head(ps)) in ok))):
        return xa_air_opt_efp_cand_ps(tail(ps), ok, map_put(acc, nth(0, head(ps)), True))
    else:
        return xa_air_opt_efp_cand_ps(tail(ps), ok, acc)

# Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters).
# local
def xa_air_opt_efp_incoming(rpo, blocks, bps, acc):
    if (rpo is None):
        return acc
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, head(rpo)))
        return xa_air_opt_efp_incoming(tail(rpo), blocks, bps, (acc if (term is None) else xa_air_opt_efp_ops(xa_air_term_args(term), bps, acc)))

# Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`.
# local
def xa_air_opt_efp_ops(ops, bps, acc):
    if (ops is None):
        return acc
    else:
        o = head(ops)
        if (pairp(o) and al_eq(head(o), sym("blk-ref"))):
            return xa_air_opt_efp_ops(tail(ops), bps, xa_air_opt_efp_edge(nth(2, o), bps.get(nth(1, o)), acc))
        elif (pairp(o) and al_eq(head(o), sym("sw-arm"))):
            return xa_air_opt_efp_ops(cons(nth(2, o), tail(ops)), bps, acc)
        else:
            return xa_air_opt_efp_ops(tail(ops), bps, acc)

# Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
# argument gets a nil operand, which no name matches.
# local
def xa_air_opt_efp_edge(args, ps, acc):
    if (not pairp(ps)):
        return acc
    else:
        p = nth(0, head(ps))
        return xa_air_opt_efp_edge((tail(args) if pairp(args) else None), tail(ps), map_put(acc, p, cons((head(args) if pairp(args) else None), acc.get(p))))

# True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`.
# local
def xa_air_opt_efp_all_p(ops, cs, ok):
    if (ops is None):
        return True
    elif (pairp(head(ops)) and
        al_eq(head(head(ops)), sym("var")) and
        ((nth(1, head(ops)) in ok) or (nth(1, head(ops)) in cs))):
        return xa_air_opt_efp_all_p(tail(ops), cs, ok)
    else:
        return None

# Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
# `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
# local
def xa_air_opt_efp_fix(ks, cs, inc, ok, chg):
    if (ks is None):
        if al_truthy(chg):
            return xa_air_opt_efp_fix(map_keys(cs), cs, inc, ok, None)
        else:
            return cs
    elif al_truthy((lambda ops: (xa_air_opt_efp_all_p(ops, cs, ok) if pairp(ops) else None))(inc.get(head(ks)))):
        return xa_air_opt_efp_fix(tail(ks), cs, inc, ok, chg)
    else:
        return xa_air_opt_efp_fix(tail(ks), map_del(cs, head(ks)), inc, ok, True)

# `ok` plus the names of `ks` that the final candidate set `cs` holds.
# local
def xa_air_opt_efp_merge(ks, cs, ok):
    if (ks is None):
        return ok
    elif (head(ks) in cs):
        return xa_air_opt_efp_merge(tail(ks), cs, map_put(ok, head(ks), True))
    else:
        return xa_air_opt_efp_merge(tail(ks), cs, ok)

# Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
def xa_air_opt_has_handler_p(blocks, b, nb):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler")):
        return True
    else:
        return xa_air_opt_has_handler_p(blocks, al_wrap((b + 1)), nb)

# Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
# exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
# distinct target.
def xa_air_opt_blk_succs_2(args, blkidx, s1, s2):
    if (args is None):
        if (s1 is None):
            return None
        elif (s2 is None):
            return [s1]
        else:
            return [s1, s2]
    else:
        a = head(args)
        tag = (head(a) if pairp(a) else None)
        if al_eq(tag, sym("blk-ref")):
            bid = blkidx.get(nth(1, a))
            if (bid is None):
                return xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            elif (s1 is None):
                return xa_air_opt_blk_succs_2(tail(args), blkidx, bid, None)
            elif al_num_eq(bid, s1):
                return xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            elif (s2 is None):
                return xa_air_opt_blk_succs_2(tail(args), blkidx, s1, bid)
            elif al_num_eq(bid, s2):
                return xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            else:
                return sym("slow")
        elif al_eq(tag, sym("sw-arm")):
            return sym("slow")
        else:
            return xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)

# Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
def xa_air_opt_blk_succs_opt(blk, blkidx, scan_insts_p):
    term = (None if al_truthy(scan_insts_p) else xa_air_blk_term(blk))
    fast = (
        sym("slow")
        if (al_truthy(scan_insts_p) or (blkidx is None) or (term is None))
        else xa_air_opt_blk_succs_2(xa_air_term_args(term), blkidx, None, None)
    )
    if (not al_eq(fast, sym("slow"))):
        return fast
    else:
        return xa_air_opt_blk_succs_gen(blk, blkidx, scan_insts_p)

# General case of xa-air-opt-blk-succs-opt.
def xa_air_opt_blk_succs_gen(blk, blkidx, scan_insts_p):
    if (blkidx is None):
        return None
    else:
        term = xa_air_blk_term(blk)
        tres = (
            None
            if (term is None)
            else xa_air_opt_blk_succs_args(xa_air_term_args(term), blkidx, None, None, 0)
        )
        acc0 = (None if (tres is None) else nth(0, tres))
        seen0 = (None if (tres is None) else nth(1, tres))
        cnt0 = (0 if (tres is None) else nth(2, tres))
        acc = (
            (
                lambda insts:
                    xa_air_opt_blk_succs_insts(insts, 0, al_len(insts), blkidx, acc0, seen0, cnt0)
            )(xa_air_blk_insts(blk))
            if al_truthy(scan_insts_p)
            else acc0
        )
        if ((acc is None) or (tail(acc) is None)):
            return acc
        else:
            return reverse(acc)

# Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
def xa_air_opt_blk_succs(blk, blkidx):
    return xa_air_opt_blk_succs_opt(blk, blkidx, True)

# Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
# !unique: m: !map, -> !map
def xa_air_opt_build_rpo_num(rpo, idx, m: dict[Any, Any]) -> dict[Any, Any]:
    if (rpo is None):
        return m
    else:
        return xa_air_opt_build_rpo_num(tail(rpo), al_wrap((idx + 1)), map_put(m, head(rpo), idx))

# Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
# number of reachable blocks.
# local
# !unique: v: !i64-vec, -> !i64-vec
def xa_air_opt_rn_fill(rpo, idx: int, v: list[int]) -> list[int]:
    if (rpo is None):
        return i64_vec_set(v, al_wrap((al_len(v) - 1)), idx)
    else:
        return xa_air_opt_rn_fill(tail(rpo), al_wrap((idx + 1)), i64_vec_set(v, head(rpo), idx))

# RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
# dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
def xa_air_opt_rpo_rank(rpo, nb: int):
    if (nb <= xa_air_opt_dense_cap()):
        return xa_air_opt_rn_fill(rpo, 0, ([-1] * (al_wrap((nb + 1)))))
    else:
        return xa_air_opt_build_rpo_num(rpo, 0, {})

# RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
def xa_air_opt_rn_get(rn, b):
    if isinstance(rn, list):
        if (numberp(b) and (b >= 0) and (b < al_wrap((al_len(rn) - 1)))):
            r = al_vec_ref(rn, b)
            if (r < 0):
                return None
            else:
                return r
        else:
            return None
    else:
        return rn.get(b)

# True when block `b` is reachable in a rank table.
def xa_air_opt_rn_has(rn, b):
    if isinstance(rn, list):
        return al_bool((not (xa_air_opt_rn_get(rn, b) is None)))
    else:
        return al_bool((b in rn))

# Number of reachable blocks recorded in a rank table.
def xa_air_opt_rn_count(rn):
    if isinstance(rn, list):
        return al_vec_ref(rn, al_wrap((al_len(rn) - 1)))
    else:
        return al_len(rn)

# The block -> rank map of a rank table, for consumers outside this module (dominator construction).
def xa_air_opt_rn_map(rpo, rn):
    if isinstance(rn, list):
        return xa_air_opt_build_rpo_num(rpo, 0, {})
    else:
        return rn

# Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
# vector of successor lists indexed by block id, or a block -> successors map).
def xa_air_opt_succs_at(succs, s, blocks, blkidx, scan_insts_p):
    if (succs is None):
        return xa_air_opt_blk_succs_opt(al_vec_ref(blocks, s), blkidx, scan_insts_p)
    elif vecp(succs):
        return al_vec_ref(succs, s)
    else:
        return succs.get(s)

# Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
# a saved frame whose last successor is being visited needs only its block ID.
# local
# !unique: seen: !i64-vec
def xa_air_opt_rpo_dfs_dense(b, edges, parents, seen: list[int], post, blocks, blkidx, scan_insts_p, succs):
    if (edges is None):
        next = cons(b, post)
        if (parents is None):
            return next
        else:
            frame = head(parents)
            if pairp(frame):
                return xa_air_opt_rpo_dfs_dense(head(frame), tail(frame), tail(parents), seen, next, blocks, blkidx, scan_insts_p, succs)
            else:
                return xa_air_opt_rpo_dfs_dense(frame, None, tail(parents), seen, next, blocks, blkidx, scan_insts_p, succs)
    else:
        s = head(edges)
        more = tail(edges)
        if al_num_eq(al_vec_ref(seen, s), 0):
            ss = xa_air_opt_succs_at(succs, s, blocks, blkidx, scan_insts_p)
            return xa_air_opt_rpo_dfs_dense(s, ss, cons((b if (more is None) else cons(b, more)), parents), i64_vec_set(seen, s, 1), post, blocks, blkidx, scan_insts_p, succs)
        else:
            return xa_air_opt_rpo_dfs_dense(b, more, parents, seen, post, blocks, blkidx, scan_insts_p, succs)

# For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
# local
def xa_air_opt_rpo_succs(blocks, b, nb, blkidx, scan_insts_p, acc):
    if (b >= nb):
        return acc
    else:
        ss = xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, scan_insts_p)
        return xa_air_opt_rpo_succs(blocks, al_wrap((b + 1)), nb, blkidx, scan_insts_p, (acc if (ss is None) else map_put(acc, b, ss)))

# Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
# 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
def xa_air_opt_dense_cap() -> int:
    return 4000

# Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
def xa_air_opt_rpo_dense(blocks, blkidx, scan_insts_p, succs):
    nb = al_len(blocks)
    if (nb <= 0):
        return None
    else:
        s0 = xa_air_opt_succs_at(succs, 0, blocks, blkidx, scan_insts_p)
        if (s0 is None):
            return [0]
        elif (nb <= xa_air_opt_dense_cap()):
            return xa_air_opt_rpo_dfs_dense(0, s0, None, i64_vec_set(([0] * nb), 0, 1), None, blocks, blkidx, scan_insts_p, succs)
        else:
            sm = (
                xa_air_opt_rpo_succs(blocks, 1, nb, blkidx, scan_insts_p, map_put({}, 0, s0))
                if (succs is None)
                else succs
            )
            return xa_air_v_dfs_rpo_loop([cons(0, s0)], map_put({}, 0, True), None, sm)

# Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
def xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd):
    rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, None)
    return cons(rpo, xa_air_opt_rpo_rank(rpo, al_len(blocks)))

# Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
def xa_air_opt_blks_rpo(blocks, blkidx):
    has_hnd = xa_air_opt_has_handler_p(blocks, 0, al_len(blocks))
    return xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)

# Returns the reachable RPO block list and RPO rank map for an AIR function.
def xa_air_opt_fn_rpo(fn):
    return xa_air_opt_blks_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn))

# Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
def xa_air_opt_blks_cfg_rpo(blocks, blkidx):
    nb = al_len(blocks)
    cfg = xa_air_v_build_cfg_loop(blocks, 0, nb, blkidx, {}, {}, {}, {}, {})
    succs_m = nth(1, cfg)
    preds_m = nth(2, cfg)
    s0 = succs_m.get(0)
    rpo = xa_air_v_dfs_rpo_loop([cons(0, s0)], map_put({}, 0, True), None, succs_m)
    rpo_num = xa_air_opt_build_rpo_num(rpo, 0, {})
    idom = xa_air_v_compute_idom_loop(rpo, preds_m, map_put({}, 0, 0), rpo_num)
    return [cfg, rpo, rpo_num, idom]

# Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
# !unique: preds_m: !map
def xa_air_opt_pri_loop(blocks, b: int, blkidx, has_hnd, succ_acc, preds_m: dict[Any, Any]):
    if (b < 0):
        return cons(xa_air_list_to_vec(succ_acc), preds_m)
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        alledges = (
            (
                lambda insts:
                    (
                        lambda cres:
                            (tedges if (cres is None) else xa_append_fast(tedges, head(cres)))
                    )(xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, None))
            )(xa_air_blk_insts(blk))
            if al_truthy(has_hnd)
            else tedges
        )
        succs = xa_air_v_edges_to_succs(alledges, None)
        return xa_air_opt_pri_loop(blocks, al_wrap((b - 1)), blkidx, has_hnd, cons(succs, succ_acc), xa_air_opt_add_preds_u(b, succs, preds_m))

# `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
# edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
def xa_air_opt_blks_pri(blocks, blkidx):
    nb = al_len(blocks)
    if (nb > xa_air_opt_dense_cap()):
        cr = xa_air_opt_blks_cfg_rpo(blocks, blkidx)
        return [nth(2, nth(0, cr)), nth(1, cr), nth(3, cr)]
    else:
        has_hnd = xa_air_opt_has_handler_p(blocks, 0, nb)
        sp = xa_air_opt_pri_loop(blocks, al_wrap((nb - 1)), blkidx, has_hnd, None, {})
        preds_m = tail(sp)
        rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, head(sp))
        idom = xa_air_opt_idom_dense(rpo, preds_m, nb, xa_air_opt_rpo_rank(rpo, nb))
        return [preds_m, rpo, idom]

# Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
def xa_air_opt_fn_cfg_rpo(fn):
    return xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn))

# Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
# xa-air-opt-idm-fill), dropping omitted blocks in O(B).
def xa_air_opt_remap_rpo(rpo, id_map, acc):
    if (rpo is None):
        return reverse(acc)
    elif isinstance(id_map, list):
        nid = al_vec_ref(id_map, head(rpo))
        return xa_air_opt_remap_rpo(tail(rpo), id_map, (acc if (nid < 0) else cons(nid, acc)))
    else:
        nid = id_map.get(head(rpo))
        return xa_air_opt_remap_rpo(tail(rpo), id_map, (acc if (nid is None) else cons(nid, acc)))

# Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
# `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
# local
# !unique: v: !i64-vec, -> !i64-vec
def xa_air_opt_idm_fill(b: int, nb: int, rpo_num, absorbed, next: int, v: list[int]) -> list[int]:
    if (b >= nb):
        return v
    elif ((al_num_eq(b, 0) or al_truthy(xa_air_opt_rn_has(rpo_num, b))) and
        ((absorbed is None) or (not (b in absorbed)))):
        return xa_air_opt_idm_fill(al_wrap((b + 1)), nb, rpo_num, absorbed, al_wrap((next + 1)), i64_vec_set(v, b, next))
    else:
        return xa_air_opt_idm_fill(al_wrap((b + 1)), nb, rpo_num, absorbed, next, v)

# Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
# renumbering loop built.
def xa_air_opt_idm_table(nb: int, rpo_num, absorbed, id_map):
    if (nb <= xa_air_opt_dense_cap()):
        return xa_air_opt_idm_fill(0, nb, rpo_num, absorbed, 0, ([-1] * nb))
    else:
        return id_map

# Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
def xa_air_opt_idm_init(nb: int):
    if (nb <= xa_air_opt_dense_cap()):
        return None
    else:
        return {}

# Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
# (only into a non-nil `id-map`).
def xa_air_opt_prune_renum_loop(blocks, b, nb, rpo_num, next_id, blk_acc, blkidx, id_map):
    if (b >= nb):
        return [xa_air_list_to_vec(reverse(blk_acc)), blkidx, id_map]
    elif (al_num_eq(b, 0) or al_truthy(xa_air_opt_rn_has(rpo_num, b))):
        blk0 = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk0)
        nblk = (
            blk0
            if al_num_eq(b, next_id)
            else xa_air_mk_blk(
                next_id,
                bname,
                xa_air_blk_params(blk0),
                xa_air_blk_insts(blk0),
                xa_air_blk_term(blk0),
                xa_air_blk_attrs(blk0)
            )
        )
        return xa_air_opt_prune_renum_loop(blocks, al_wrap((b + 1)), nb, rpo_num, al_wrap((next_id + 1)), cons(nblk, blk_acc), map_put(blkidx, bname, next_id), (None if (id_map is None) else map_put(id_map, b, next_id)))
    else:
        return xa_air_opt_prune_renum_loop(blocks, al_wrap((b + 1)), nb, rpo_num, next_id, blk_acc, blkidx, id_map)

# Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
def xa_air_opt_prune_unreachable_with_rpo(blocks, blkidx, rr_opt):
    nb = al_len(blocks)
    if (nb <= 1):
        return [blocks, blkidx, None, ([0] if al_num_eq(nb, 1) else None)]
    else:
        rr0 = (xa_air_opt_blks_rpo(blocks, blkidx) if (rr_opt is None) else rr_opt)
        rr = (
            xa_air_opt_blks_rpo_opt(blocks, blkidx, True)
            if ((xa_air_opt_rn_count(tail(rr0)) < nb) and
                al_truthy(xa_air_opt_rpo_has_hcase_p(head(rr0), blocks)))
            else rr0
        )
        rpo = head(rr)
        rpo_num = tail(rr)
        if al_num_eq(xa_air_opt_rn_count(rpo_num), nb):
            return [blocks, blkidx, None, rpo]
        else:
            pr = xa_air_opt_prune_renum_loop(blocks, 0, nb, rpo_num, 0, None, {}, xa_air_opt_idm_init(nb))
            nrpo = xa_air_opt_remap_rpo(rpo, xa_air_opt_idm_table(nb, rpo_num, None, nth(2, pr)), None)
            return [nth(0, pr), nth(1, pr), True, nrpo]

# Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
def xa_air_opt_prune_unreachable_core(blocks, blkidx):
    pr = xa_air_opt_prune_unreachable_with_rpo(blocks, blkidx, None)
    return [nth(0, pr), nth(1, pr), nth(2, pr)]

# Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
def xa_air_opt_prune_unreachable(fn):
    blocks = xa_air_fn_blocks(fn)
    pr = xa_air_opt_prune_unreachable_core(blocks, xa_air_fn_blkidx(fn))
    if (nth(2, pr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, nth(0, pr))

# Effect-safe DCE (shared between H and L)
# Computes an instruction's effects using the descriptor already looked up by the caller.
def xa_air_opt_inst_eff_with_info(inst, info: list[Any]) -> int:
    attrs = xa_air_inst_attrs(inst)
    op_eff = xa_air_v_op_eff(info)
    if (attrs is None):
        return op_eff
    else:
        return (op_eff | tail(xa_air_v_attr_eff_mask(attrs, 0, None)))

# Computes base and explicit effects; unknown opcodes conservatively have every effect.
def xa_air_opt_inst_eff_mask(inst) -> int:
    info = xa_air_op_info(xa_air_inst_op(inst))
    if (info is None):
        return 511
    else:
        return xa_air_opt_inst_eff_with_info(inst, info)

# Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
def xa_air_opt_protected_op_p(opstr: str) -> bool:
    return (
        al_equal(opstr, "l.tag") or
        (
            al_equal(opstr, "h.catch.enter") or
            (
                al_equal(opstr, "h.catch.exit") or
                (
                    al_equal(opstr, "h.arena.enter") or
                    (al_equal(opstr, "h.arena.exit") or al_equal(opstr, "h.fuel"))
                )
            )
        )
    )

# Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
def xa_air_opt_dce_pure_fast_p(opstr):
    if (al_len(opstr) < 3):
        return None
    else:
        c0 = al_at(opstr, 0)
        c2 = al_at(opstr, 2)
        if al_num_eq(c0, 104):
            return (
                (al_bool(al_num_eq(c2, 99)) and al_equal(opstr, "h.const")) or
                (
                    (al_bool(al_num_eq(c2, 105)) and al_equal(opstr, "h.is")) or
                    (al_bool(al_num_eq(c2, 110)) and al_equal(opstr, "h.null?"))
                )
            )
        elif (not al_num_eq(c0, 108)):
            return None
        elif al_num_eq(c2, 97):
            return (al_equal(opstr, "l.add") or al_equal(opstr, "l.and"))
        elif al_num_eq(c2, 101):
            return al_equal(opstr, "l.eq")
        elif al_num_eq(c2, 102):
            return al_equal(opstr, "l.fix.word")
        elif al_num_eq(c2, 103):
            return (al_equal(opstr, "l.gt") or al_equal(opstr, "l.ge"))
        elif al_num_eq(c2, 108):
            return (al_equal(opstr, "l.lt") or al_equal(opstr, "l.le"))
        elif al_num_eq(c2, 109):
            return al_equal(opstr, "l.mul")
        elif al_num_eq(c2, 110):
            return (al_equal(opstr, "l.ne") or (al_equal(opstr, "l.neg") or al_equal(opstr, "l.not")))
        elif al_num_eq(c2, 111):
            return al_equal(opstr, "l.or")
        elif al_num_eq(c2, 115):
            return (
                al_equal(opstr, "l.sub") or
                (
                    al_equal(opstr, "l.shl") or
                    (
                        al_equal(opstr, "l.shr") or
                        (al_equal(opstr, "l.sar") or (al_equal(opstr, "l.select") or al_equal(opstr, "l.sext")))
                    )
                )
            )
        elif al_num_eq(c2, 117):
            return (
                al_equal(opstr, "l.ult") or
                (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or al_equal(opstr, "l.uge")))
            )
        elif al_num_eq(c2, 118):
            return al_equal(opstr, "l.val.bits")
        elif al_num_eq(c2, 120):
            return al_equal(opstr, "l.xor")
        elif al_num_eq(c2, 122):
            return al_equal(opstr, "l.zext")
        else:
            return None

# Tests effects only after all destinations are known dead; retain every original DCE exclusion.
# local
def xa_air_opt_dce_dead_effects_p(inst, single):
    op = xa_air_inst_op(inst)
    opstr = (op if stringp(op) else str(op))
    return al_or(
        (
            (xa_air_opt_dce_pure_fast_p(opstr) if (xa_air_inst_attrs(inst) is None) else None)
            if al_truthy(single)
            else None
        ),
        lambda: (
            al_bool((not al_truthy(xa_air_opt_protected_op_p(opstr)))) and
            al_bool(al_num_eq((xa_air_opt_inst_eff_mask(inst) & 510), 0))
        )
    )

# Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
# effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
def xa_air_opt_dce_droppable_p(inst, uses_m: XaAirOptUseMap) -> bool:
    dsts = xa_air_inst_dsts(inst)
    if (dsts is None):
        return None
    elif (tail(dsts) is None):
        return (xa_air_opt_dce_dead_effects_p(inst, True) if (not (head(head(dsts)) in uses_m)) else None)
    else:
        return (
            xa_air_opt_dce_dead_effects_p(inst, None)
            if al_truthy(xa_air_opt_all_dsts_unused_p(dsts, uses_m))
            else None
        )

# Verifies that none of an instruction's destination SSA names appear in the live use-count map.
def xa_air_opt_all_dsts_unused_p(dsts: list[Any], uses_m: XaAirOptUseMap) -> bool:
    if (dsts is None):
        return True
    elif (xa_air_v_dst_name(head(dsts)) in uses_m):
        return None
    else:
        return xa_air_opt_all_dsts_unused_p(tail(dsts), uses_m)

# Counts uses directly from a worklist, without projecting a second list of SSA names.
def xa_air_opt_count_uses_ops(wl: list[Any], uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (wl is None):
        return uses_m
    else:
        op = head(wl)
        rem = tail(wl)
        if (not pairp(op)):
            return xa_air_opt_count_uses_ops(rem, uses_m)
        else:
            tag = head(op)
            if al_eq(tag, sym("var")):
                v = head(tail(op))
                c0 = uses_m.get(v)
                return xa_air_opt_count_uses_ops(rem, map_put(uses_m, v, (1 if (c0 is None) else al_wrap((c0 + 1)))))
            elif al_eq(tag, sym("blk-ref")):
                args = nth(2, op)
                return xa_air_opt_count_uses_ops((args if (rem is None) else xa_rev_prepend(args, rem)), uses_m)
            elif al_eq(tag, sym("sw-arm")):
                bref = nth(2, op)
                if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))):
                    args = nth(2, bref)
                    return xa_air_opt_count_uses_ops((args if (rem is None) else xa_rev_prepend(args, rem)), uses_m)
                else:
                    return xa_air_opt_count_uses_ops(rem, uses_m)
            else:
                return xa_air_opt_count_uses_ops(rem, uses_m)

# Increments use counts in the live use-count map for each SSA variable referenced by an op.
def xa_air_opt_inc_vars_uses(vars: XaAirOptStrList, uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (vars is None):
        return uses_m
    else:
        v = head(vars)
        c0 = uses_m.get(v)
        c = (1 if (c0 is None) else al_wrap((c0 + 1)))
        return xa_air_opt_inc_vars_uses(tail(vars), map_put(uses_m, v, c))

# Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
# so newly dead upstream definitions are exposed within the same backward sweep.
def xa_air_opt_dec_vars_uses(vars: XaAirOptStrList, uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (vars is None):
        return uses_m
    else:
        v = head(vars)
        c = uses_m.get(v)
        if (c is None):
            return xa_air_opt_dec_vars_uses(tail(vars), uses_m)
        else:
            return xa_air_opt_dec_vars_uses(tail(vars), (map_del(uses_m, v) if (c <= 1) else map_put(uses_m, v, al_wrap((c - 1)))))

# Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
def xa_air_opt_count_uses_insts(insts: list[Any], i: int, n: int, uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (i >= n):
        return uses_m
    else:
        return xa_air_opt_count_uses_insts(insts, al_wrap((i + 1)), n, xa_air_opt_count_uses_ops(xa_air_inst_args(al_vec_ref(insts, i)), uses_m))

# Computes whole-function SSA variable use counts across all instructions and terminators.
def xa_air_opt_count_uses_blks(blocks: list[Any], b: int, nb: int, uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (b >= nb):
        return uses_m
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        u1 = xa_air_opt_count_uses_insts(insts, 0, al_len(insts), uses_m)
        u2 = (u1 if (term is None) else xa_air_opt_count_uses_ops(xa_air_term_args(term), u1))
        return xa_air_opt_count_uses_blks(blocks, al_wrap((b + 1)), nb, u2)

# Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
# without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
def xa_air_opt_dec_uses_ops(wl: list[Any], uses_m: XaAirOptUseMap) -> XaAirOptUseMap:
    if (wl is None):
        return uses_m
    else:
        op = head(wl)
        rem = tail(wl)
        if (not pairp(op)):
            return xa_air_opt_dec_uses_ops(rem, uses_m)
        else:
            tag = head(op)
            if al_eq(tag, sym("var")):
                v = head(tail(op))
                c = uses_m.get(v)
                if (c is None):
                    return xa_air_opt_dec_uses_ops(rem, uses_m)
                else:
                    return xa_air_opt_dec_uses_ops(rem, (map_del(uses_m, v) if (c <= 1) else map_put(uses_m, v, al_wrap((c - 1)))))
            elif al_eq(tag, sym("blk-ref")):
                args = nth(2, op)
                return xa_air_opt_dec_uses_ops((args if (rem is None) else xa_rev_prepend(args, rem)), uses_m)
            elif al_eq(tag, sym("sw-arm")):
                bref = nth(2, op)
                if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))):
                    args = nth(2, bref)
                    return xa_air_opt_dec_uses_ops((args if (rem is None) else xa_rev_prepend(args, rem)), uses_m)
                else:
                    return xa_air_opt_dec_uses_ops(rem, uses_m)
            else:
                return xa_air_opt_dec_uses_ops(rem, uses_m)

# Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
# Skips the untouched suffix until the first deletion, then builds only the shortened vector.
def xa_air_opt_dce_filter_rev(insts: list[Any], i: int, uses_m: XaAirOptUseMap, acc: list[Any], changed: bool) -> list[Any]:
    if (i < 0):
        return [(xa_air_list_to_vec(acc) if al_truthy(changed) else insts), uses_m, changed]
    else:
        ins = al_vec_ref(insts, i)
        if al_truthy(xa_air_opt_dce_droppable_p(ins, uses_m)):
            return xa_air_opt_dce_filter_rev(insts, al_wrap((i - 1)), xa_air_opt_dec_uses_ops(xa_air_inst_args(ins), uses_m), (
                acc
                if al_truthy(changed)
                else xa_air_opt_dce_copy_suffix(insts, al_wrap((i + 1)), al_wrap((al_len(insts) - 1)), None)
            ), True)
        else:
            return xa_air_opt_dce_filter_rev(insts, al_wrap((i - 1)), uses_m, (cons(ins, acc) if al_truthy(changed) else None), changed)

# Copies the already-checked suffix only when a DCE deletion requires a new vector.
def xa_air_opt_dce_copy_suffix(insts: list[Any], start: int, i: int, acc: list[Any]) -> list[Any]:
    if (i < start):
        return acc
    else:
        return xa_air_opt_dce_copy_suffix(insts, start, al_wrap((i - 1)), cons(al_vec_ref(insts, i), acc))

# Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
def xa_air_opt_dce_rev_rpo_blks(rev_rpo: XaAirOptIntList, blocks: list[Any], uses_m: XaAirOptUseMap, blks_m: dict[Any, Any], changed: bool) -> list[Any]:
    if (rev_rpo is None):
        return [blks_m, uses_m, changed]
    else:
        b = head(rev_rpo)
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        n = al_len(insts)
        if al_num_eq(n, 0):
            return xa_air_opt_dce_rev_rpo_blks(tail(rev_rpo), blocks, uses_m, blks_m, changed)
        else:
            fr = xa_air_opt_dce_filter_rev(insts, al_wrap((n - 1)), uses_m, None, None)
            ninsts = nth(0, fr)
            uses1 = nth(1, fr)
            bchg = nth(2, fr)
            nblks_m = (
                blks_m
                if (bchg is None)
                else map_put(blks_m, b, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ))
            )
            return xa_air_opt_dce_rev_rpo_blks(tail(rev_rpo), blocks, uses1, nblks_m, (changed if al_truthy(changed) else bchg))

# Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
def xa_air_opt_dce_rev_idx_blks(blocks: list[Any], b: int, uses_m: XaAirOptUseMap, acc: list[Any], changed: bool) -> tuple[Any, Any]:
    if (b < 0):
        return cons(xa_air_list_to_vec(acc), changed)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        n = al_len(insts)
        if al_num_eq(n, 0):
            return xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((b - 1)), uses_m, cons(blk, acc), changed)
        else:
            fr = xa_air_opt_dce_filter_rev(insts, al_wrap((n - 1)), uses_m, None, None)
            ninsts = nth(0, fr)
            uses1 = nth(1, fr)
            bchg = nth(2, fr)
            nblk = (
                blk
                if (bchg is None)
                else xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                )
            )
            return xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((b - 1)), uses1, cons(nblk, acc), (changed if al_truthy(changed) else bchg))

# Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
def xa_air_opt_dce_loop_st(blocks: list[Any], rem_iters: int, any_changed: bool) -> tuple[Any, Any]:
    if (rem_iters <= 0):
        return cons(blocks, any_changed)
    else:
        nb = al_len(blocks)
        uses_m = xa_air_opt_count_uses_blks(blocks, 0, nb, {})
        pr = xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((nb - 1)), uses_m, None, None)
        if (tail(pr) is None):
            return cons(blocks, any_changed)
        else:
            return xa_air_opt_dce_loop_st(head(pr), al_wrap((rem_iters - 1)), True)

# Runs bounded reverse-index DCE and returns only the resulting block vector.
def xa_air_opt_dce_loop(blocks: list[Any], rem_iters: int) -> list[Any]:
    return head(xa_air_opt_dce_loop_st(blocks, rem_iters, None))

# Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
# Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
def xa_air_opt_h_kind_to_fact(k):
    if al_equal(k, "fix"):
        return "fix"
    elif (not (xa_air_kind_info(k) is None)):
        return ["kind", k]
    else:
        return None

# Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
def xa_air_opt_h_fact_tag(f):
    if al_equal(f, "fix"):
        return 0
    elif (pairp(f) and al_equal(head(f), "tag")):
        return nth(1, f)
    elif (pairp(f) and al_equal(head(f), "kind")):
        ki = xa_air_kind_info(nth(1, f))
        if (ki is None):
            return -1
        else:
            return nth(1, ki)
    else:
        return -1

# Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
def xa_air_opt_h_facts_known_tag(flist):
    if (flist is None):
        return -1
    else:
        tg = xa_air_opt_h_fact_tag(head(flist))
        if (tg >= 0):
            return tg
        else:
            return xa_air_opt_h_facts_known_tag(tail(flist))

# Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
def xa_air_opt_h_facts_known_kind(flist):
    if (flist is None):
        return None
    else:
        f = head(flist)
        if (pairp(f) and al_equal(head(f), "kind")):
            return nth(1, f)
        else:
            return xa_air_opt_h_facts_known_kind(tail(flist))

# Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
def xa_air_opt_h_kind_norm(k):
    if al_equal(k, "str"):
        return "string"
    elif al_equal(k, "sym"):
        return "symbol"
    elif al_equal(k, "clo"):
        return "closure"
    elif al_equal(k, "struct"):
        return "vec"
    else:
        return k

# Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
def xa_air_opt_h_vec_subkind_p(k):
    kn = xa_air_opt_h_kind_norm(k)
    return (al_equal(kn, "vec") or (al_equal(kn, "raw-f64-struct") or al_equal(kn, "raw-i64-struct")))

# Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
def xa_air_opt_h_kind_tag(k):
    kn = xa_air_opt_h_kind_norm(k)
    if al_equal(kn, "fix"):
        return 0
    elif al_equal(kn, "nil"):
        return 7
    else:
        ki = xa_air_kind_info(kn)
        if (ki is None):
            return -1
        else:
            return nth(1, ki)

# Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
def xa_air_opt_h_known_kind_p(k):
    kn = xa_air_opt_h_kind_norm(k)
    return (al_equal(kn, "number") or (al_equal(kn, "list") or al_bool((xa_air_opt_h_kind_tag(kn) >= 0))))

# Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
def xa_air_opt_h_kind_satisfy_p(kk, kind):
    k1 = xa_air_opt_h_kind_norm(kk)
    k2 = xa_air_opt_h_kind_norm(kind)
    if al_equal(k1, k2):
        return True
    elif al_equal(k2, "vec"):
        return xa_air_opt_h_vec_subkind_p(k1)
    elif al_equal(k2, "list"):
        return (al_equal(k1, "pair") or al_equal(k1, "nil"))
    elif al_equal(k2, "number"):
        return (al_equal(k1, "fix") or (al_equal(k1, "bigint") or al_equal(k1, "f64")))
    else:
        return None

# Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
def xa_air_opt_h_fact_satisfy_p(f, kind):
    k2 = xa_air_opt_h_kind_norm(kind)
    if al_equal(f, "fix"):
        return (al_equal(k2, "fix") or al_equal(k2, "number"))
    elif (pairp(f) and al_equal(head(f), "tag")):
        tg = nth(1, f)
        if al_num_eq(tg, 0):
            return (al_equal(k2, "fix") or al_equal(k2, "number"))
        elif al_num_eq(tg, 1):
            return (al_equal(k2, "pair") or al_equal(k2, "list"))
        elif al_num_eq(tg, 2):
            return al_equal(k2, "string")
        elif al_num_eq(tg, 3):
            return al_equal(k2, "symbol")
        elif al_num_eq(tg, 4):
            return al_equal(k2, "closure")
        elif al_num_eq(tg, 6):
            return (al_equal(k2, "bigint") or al_equal(k2, "number"))
        elif al_num_eq(tg, 7):
            return (al_equal(k2, "list") or al_equal(k2, "nil"))
        else:
            return None
    elif (pairp(f) and al_equal(head(f), "kind")):
        return xa_air_opt_h_kind_satisfy_p(nth(1, f), k2)
    else:
        return None

# Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
def xa_air_opt_h_facts_satisfy_p(flist, kind):
    if (flist is None):
        return None
    elif al_truthy(xa_air_opt_h_fact_satisfy_p(head(flist), kind)):
        return True
    else:
        return xa_air_opt_h_facts_satisfy_p(tail(flist), kind)

# Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
# so h.is can safely fold to false.
def xa_air_opt_h_kind_disjoint_p(kk, kind):
    k1 = xa_air_opt_h_kind_norm(kk)
    k2 = xa_air_opt_h_kind_norm(kind)
    if ((not al_truthy(xa_air_opt_h_known_kind_p(k1))) or
        (not al_truthy(xa_air_opt_h_known_kind_p(k2)))):
        return None
    elif al_equal(k1, k2):
        return None
    elif al_equal(k2, "vec"):
        return al_bool((not al_truthy(xa_air_opt_h_vec_subkind_p(k1))))
    elif al_equal(k1, "vec"):
        return al_bool((not al_truthy(xa_air_opt_h_vec_subkind_p(k2))))
    elif al_equal(k2, "number"):
        return al_bool((not (al_equal(k1, "fix") or al_equal(k1, "bigint") or al_equal(k1, "f64"))))
    elif al_equal(k1, "number"):
        return al_bool((not (al_equal(k2, "fix") or al_equal(k2, "bigint") or al_equal(k2, "f64"))))
    elif al_equal(k2, "list"):
        return al_bool((not (al_equal(k1, "pair") or al_equal(k1, "nil"))))
    elif al_equal(k1, "list"):
        return al_bool((not (al_equal(k2, "pair") or al_equal(k2, "nil"))))
    else:
        tg1 = xa_air_opt_h_kind_tag(k1)
        tg2 = xa_air_opt_h_kind_tag(k2)
        if ((tg1 < 0) or (tg2 < 0)):
            return None
        elif (not al_num_eq(tg1, tg2)):
            return True
        elif al_num_eq(tg1, 5):
            return al_bool((not al_equal(k1, k2)))
        else:
            return None

# Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
def xa_air_opt_h_fact_disjoint_p(f, kind):
    k2 = xa_air_opt_h_kind_norm(kind)
    if al_equal(f, "fix"):
        return xa_air_opt_h_kind_disjoint_p("fix", k2)
    elif (pairp(f) and al_equal(head(f), "kind")):
        return xa_air_opt_h_kind_disjoint_p(nth(1, f), k2)
    elif (pairp(f) and al_equal(head(f), "tag")):
        tg = nth(1, f)
        if al_num_eq(tg, 0):
            return xa_air_opt_h_kind_disjoint_p("fix", k2)
        elif al_num_eq(tg, 1):
            return xa_air_opt_h_kind_disjoint_p("pair", k2)
        elif al_num_eq(tg, 2):
            return xa_air_opt_h_kind_disjoint_p("string", k2)
        elif al_num_eq(tg, 3):
            return xa_air_opt_h_kind_disjoint_p("symbol", k2)
        elif al_num_eq(tg, 4):
            return xa_air_opt_h_kind_disjoint_p("closure", k2)
        elif al_num_eq(tg, 6):
            return xa_air_opt_h_kind_disjoint_p("bigint", k2)
        elif al_num_eq(tg, 7):
            return xa_air_opt_h_kind_disjoint_p("nil", k2)
        elif al_num_eq(tg, 5):
            if al_equal(k2, "list"):
                return True
            elif al_equal(k2, "number"):
                return None
            else:
                ktg = xa_air_opt_h_kind_tag(k2)
                return (al_bool((ktg >= 0)) and al_bool((not al_num_eq(ktg, 5))))
        else:
            return None
    else:
        return None

# Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
def xa_air_opt_h_facts_disjoint_p(flist, kind):
    if (flist is None):
        return None
    elif al_truthy(xa_air_opt_h_fact_disjoint_p(head(flist), kind)):
        return True
    else:
        return xa_air_opt_h_facts_disjoint_p(tail(flist), kind)

# Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
def xa_air_opt_h_facts_is_nil_p(flist):
    return al_bool(al_num_eq(xa_air_opt_h_facts_known_tag(flist), 7))

# Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
def xa_air_opt_h_facts_non_nil_p(flist):
    return al_or(
        xa_air_opt_list_has_eq_p(flist, "non-nil"),
        lambda: (
            lambda tg:
                (al_bool((tg >= 0)) and al_bool((not al_num_eq(tg, 7))))
        )(xa_air_opt_h_facts_known_tag(flist))
    )

# Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
# `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
# dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
def xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args):
    if (not (stringp(d0) and pairp(args))):
        return cond_m
    else:
        n = al_len(opstr)
        if (al_num_eq(n, 4) and
            al_equal(opstr, "h.eq") and
            pairp(tail(args)) and
            (al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) or
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))):
            return map_put(cond_m, d0, [sym("eq"), nth(0, args), nth(1, args)])
        elif (al_num_eq(n, 10) and al_equal(opstr, "l.val.bits") and (tail(args) is None)):
            return map_put(cond_m, d0, [sym("bits"), head(args)])
        elif (al_num_eq(n, 5) and al_equal(opstr, "l.and")):
            vk = xa_air_opt_l_kgf_var_imm(args)
            src = (cond_m.get(head(vk)) if (pairp(vk) and al_equal(tail(vk), 7)) else None)
            if (pairp(src) and al_eq(head(src), sym("bits"))):
                return map_put(cond_m, d0, [sym("lowtag"), nth(1, src)])
            else:
                return cond_m
        else:
            return cond_m

# `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil.
def xa_air_opt_h_lowtag_test(cond_m, args):
    vk = xa_air_opt_l_kgf_var_imm(args)
    src = (cond_m.get(head(vk)) if pairp(vk) else None)
    if (pairp(src) and al_eq(head(src), sym("lowtag"))):
        return cons(nth(1, src), tail(vk))
    else:
        return None

# Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
# paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
def xa_air_opt_h_facts_inst_class(opstr, dsts, args, cond_m):
    if (not (pairp(dsts) and pairp(args))):
        return None
    elif (al_equal(opstr, "h.check") and pairp(tail(args))):
        return sym("check")
    elif (al_equal(opstr, "h.is") and pairp(tail(args))):
        return sym("is")
    elif al_equal(opstr, "h.null?"):
        return sym("null")
    elif ((al_equal(opstr, "l.eq") or al_equal(opstr, "l.ne")) and
        pairp(xa_air_opt_h_lowtag_test(cond_m, args))):
        return sym("lowtag")
    else:
        return None

# `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
# raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
def xa_air_opt_h_facts_test_spec(class_, opstr, args, cond_m):
    if al_eq(class_, sym("is")):
        return cons(nth(1, args), xa_air_v_op_arg1(nth(0, args)))
    elif al_eq(class_, sym("lowtag")):
        lt = xa_air_opt_h_lowtag_test(cond_m, args)
        return cons(head(lt), cons(tail(lt), al_equal(opstr, "l.eq")))
    else:
        return cons(nth(0, args), None)

# Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
# either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
def xa_air_opt_h_facts_test_truth(class_, xf, kind):
    if al_eq(class_, sym("is")):
        if al_truthy(xa_air_opt_h_facts_satisfy_p(xf, kind)):
            return True
        elif al_truthy(xa_air_opt_h_facts_disjoint_p(xf, kind)):
            return None
        else:
            return sym("unknown")
    elif al_eq(class_, sym("lowtag")):
        tg = xa_air_opt_h_facts_known_tag(xf)
        if (tg < 0):
            return sym("unknown")
        elif al_truthy(tail(kind)):
            return al_equal(tg, head(kind))
        else:
            return al_bool((not al_equal(tg, head(kind))))
    elif al_truthy(xa_air_opt_h_facts_is_nil_p(xf)):
        return True
    elif al_truthy(xa_air_opt_h_facts_non_nil_p(xf)):
        return None
    else:
        return sym("unknown")

# Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
# unfolded raw low-tag test records nothing.
def xa_air_opt_h_facts_test_source(class_, cond_m, d0, x_op, kind):
    if (not al_eq(xa_air_v_op_tag(x_op), sym("var"))):
        return cond_m
    elif al_eq(class_, sym("is")):
        return map_put(cond_m, d0, [sym("is"), kind, xa_air_v_op_arg1(x_op)])
    elif al_eq(class_, sym("null")):
        return map_put(cond_m, d0, [sym("null"), xa_air_v_op_arg1(x_op)])
    else:
        return cond_m

# Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
def xa_air_opt_dce_rpo_loop_u(blocks, rev_rpo, uses_m, rem_iters, any_changed):
    if (rem_iters <= 0):
        return cons(blocks, any_changed)
    else:
        nb = al_len(blocks)
        res = xa_air_opt_dce_rev_rpo_blks(rev_rpo, blocks, uses_m, {}, None)
        blks_m = nth(0, res)
        uses1 = nth(1, res)
        chg = nth(2, res)
        if (chg is None):
            return cons(blocks, any_changed)
        else:
            nblocks = xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            if ((nb <= 1) or (rem_iters <= 1)):
                return cons(nblocks, True)
            else:
                return xa_air_opt_dce_rpo_loop_u(nblocks, rev_rpo, uses1, al_wrap((rem_iters - 1)), True)

# Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
def xa_air_opt_dce_rpo_loop(blocks, rev_rpo, rem_iters, any_changed):
    if (rem_iters <= 0):
        return cons(blocks, any_changed)
    else:
        uses_m = xa_air_opt_count_uses_blks(blocks, 0, al_len(blocks), {})
        return xa_air_opt_dce_rpo_loop_u(blocks, rev_rpo, uses_m, rem_iters, any_changed)

# Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
# with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
def xa_air_opt_dce_with_rpo(blocks, blkidx, rpo_opt):
    nb = al_len(blocks)
    if (nb <= 0):
        return cons(blocks, None)
    else:
        rev_rpo = ([0] if al_num_eq(nb, 1) else (reverse(rpo_opt) if (not (rpo_opt is None)) else reverse(head(xa_air_opt_blks_rpo(blocks, blkidx)))))
        dr = xa_air_opt_dce_rpo_loop(blocks, rev_rpo, 1, None)
        if (tail(dr) is None):
            return cons(blocks, None)
        else:
            return cons(head(dr), True)

# Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
# local
# !unique: live: !map, -> !map
def xa_air_opt_dce_live_ops(wl, live: dict[Any, Any]) -> dict[Any, Any]:
    if (wl is None):
        return live
    else:
        op = head(wl)
        rem = tail(wl)
        if (not pairp(op)):
            return xa_air_opt_dce_live_ops(rem, live)
        else:
            tag = head(op)
            if al_eq(tag, sym("var")):
                return xa_air_opt_dce_live_ops(rem, map_put(live, head(tail(op)), 1))
            elif al_eq(tag, sym("blk-ref")):
                args = nth(2, op)
                return xa_air_opt_dce_live_ops((args if (rem is None) else xa_rev_prepend(args, rem)), live)
            elif al_eq(tag, sym("sw-arm")):
                bref = nth(2, op)
                if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))):
                    args = nth(2, bref)
                    return xa_air_opt_dce_live_ops((args if (rem is None) else xa_rev_prepend(args, rem)), live)
                else:
                    return xa_air_opt_dce_live_ops(rem, live)
            else:
                return xa_air_opt_dce_live_ops(rem, live)

# Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
# In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
# local
# !unique: live: !map
def xa_air_opt_dce_live_sweep(blocks, todo, live: dict[Any, Any], edits, b, insts, i, acc, changed, dst_tail):
    if (i >= 0):
        ins = al_vec_ref(insts, i)
        first = al_eq(dst_tail, sym("start"))
        dsts = (xa_air_inst_dsts(ins) if al_truthy(first) else dst_tail)
        unused = (pairp(dsts) and al_bool((not (head(head(dsts)) in live))))
        if (al_truthy(unused) and pairp(tail(dsts))):
            return xa_air_opt_dce_live_sweep(blocks, todo, live, edits, b, insts, i, acc, changed, tail(dsts))
        elif (al_truthy(unused) and al_truthy(xa_air_opt_dce_dead_effects_p(ins, first))):
            return xa_air_opt_dce_live_sweep(blocks, todo, live, edits, b, insts, al_wrap((i - 1)), (
                acc
                if al_truthy(changed)
                else xa_air_opt_dce_copy_suffix(insts, al_wrap((i + 1)), al_wrap((al_len(insts) - 1)), None)
            ), True, sym("start"))
        else:
            return xa_air_opt_dce_live_sweep(blocks, todo, xa_air_opt_dce_live_ops(xa_air_inst_args(ins), live), edits, b, insts, al_wrap((i - 1)), (cons(ins, acc) if al_truthy(changed) else None), changed, sym("start"))
    else:
        next_edits = (
            (
                lambda blk:
                    map_put(edits, b, xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        xa_air_list_to_vec(acc),
                        xa_air_blk_term(blk),
                        xa_air_blk_attrs(blk)
                    ))
            )(al_vec_ref(blocks, b))
            if al_truthy(changed)
            else edits
        )
        if (todo is None):
            if al_num_eq(al_len(next_edits), 0):
                return cons(blocks, None)
            else:
                return cons(xa_air_opt_h_merge_blks(blocks, 0, al_len(blocks), next_edits, None), True)
        else:
            next_b = head(todo)
            blk = al_vec_ref(blocks, next_b)
            next_insts = xa_air_blk_insts(blk)
            term = xa_air_blk_term(blk)
            return xa_air_opt_dce_live_sweep(blocks, tail(todo), (live if (term is None) else xa_air_opt_dce_live_ops(xa_air_term_args(term), live)), next_edits, next_b, next_insts, al_wrap((al_len(next_insts) - 1)), None, None, sym("start"))

# Start the reverse SSA sweep with no open block and a private mark set.
# local
def xa_air_opt_dce_live_blks(rev_rpo, blocks):
    return xa_air_opt_dce_live_sweep(blocks, rev_rpo, {}, {}, -1, None, -1, None, None, sym("start"))

# DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
def xa_air_opt_dce_after_prune(pr, exceptional):
    blocks = nth(0, pr)
    nb = al_len(blocks)
    rpo = nth(3, pr)
    if ((not al_truthy(exceptional)) and al_num_eq(nb, 1)):
        return xa_air_opt_dce_live_blks([0], blocks)
    elif ((not al_truthy(exceptional)) and pairp(rpo) and al_num_eq(xa_list_len(rpo), nb)):
        return xa_air_opt_dce_live_blks(reverse(rpo), blocks)
    else:
        return xa_air_opt_dce_with_rpo(blocks, nth(1, pr), rpo)

# Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
def xa_air_opt_dce_core(blocks, blkidx):
    return xa_air_opt_dce_with_rpo(blocks, blkidx, None)

# Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
def xa_air_opt_dce_fn(fn):
    dr = xa_air_opt_dce_core(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn))
    if (tail(dr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(dr))

# Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil.
def xa_air_opt_l_fmm_pred(args):
    p = (
        str(xa_air_v_op_arg1(head(args)))
        if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
        else ""
    )
    if (al_equal(p, "olt") or al_equal(p, "lt") or al_equal(p, "<")):
        return "olt"
    elif (al_equal(p, "ogt") or al_equal(p, "gt") or al_equal(p, ">")):
        return "ogt"
    else:
        return None

# The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil.
def xa_air_opt_l_fmm_def(insts, i: int, c):
    if (i < 0):
        return None
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        if (pairp(ds) and al_equal(str(head(head(ds))), str(c))):
            if al_equal(str(xa_air_inst_op(ins)), "l.fcmp"):
                return ins
            else:
                return None
        else:
            return xa_air_opt_l_fmm_def(insts, al_wrap((i - 1)), c)

# Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1.
def xa_air_opt_l_fmm_diff(xs, ys, i: int, k: int) -> int:
    if ((xs is None) and (ys is None)):
        return k
    elif ((xs is None) or (ys is None)):
        return -1
    elif al_equal(head(xs), head(ys)):
        return xa_air_opt_l_fmm_diff(tail(xs), tail(ys), al_wrap((i + 1)), k)
    elif (k >= 0):
        return -1
    else:
        return xa_air_opt_l_fmm_diff(tail(xs), tail(ys), al_wrap((i + 1)), i)

# `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil.
def xa_air_opt_l_fmm_sel(pred, x, y, tv, fv):
    if (al_equal(tv, x) and al_equal(fv, y)):
        return [("l.fmin" if al_equal(pred, "olt") else "l.fmax"), x, y]
    elif (al_equal(tv, y) and al_equal(fv, x)):
        return [("l.fmax" if al_equal(pred, "olt") else "l.fmin"), y, x]
    else:
        return None

# Copy of operand list `xs` with position `k` replaced by `op`.
def xa_air_opt_l_fmm_put(xs, k: int, op, i: int, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_fmm_put(tail(xs), k, op, al_wrap((i + 1)), cons((op if al_num_eq(i, k) else head(xs)), acc))

# `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
# position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
def xa_air_opt_l_fmm_path(xs, ys):
    k1 = xa_air_opt_l_fmm_diff(xs, ys, 0, -1)
    if (k1 < 0):
        return None
    else:
        a = nth(k1, xs)
        b = nth(k1, ys)
        if (al_eq(xa_air_v_op_tag(a), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(b), sym("blk-ref")) and
            al_equal(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))):
            k2 = xa_air_opt_l_fmm_diff(xa_air_v_op_arg2(a), xa_air_v_op_arg2(b), 0, -1)
            if (k2 < 0):
                return None
            else:
                return [xs, k1, k2]
        else:
            return [xs, k1, -1]

# The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`.
def xa_air_opt_l_fmm_at(xs, p):
    if (nth(2, p) < 0):
        return nth(nth(1, p), xs)
    else:
        return nth(nth(2, p), xa_air_v_op_arg2(nth(nth(1, p), xs)))

# Operand list `xs` with the operand at path `p` replaced by `op`.
def xa_air_opt_l_fmm_set(xs, p, op):
    k1 = nth(1, p)
    k2 = nth(2, p)
    if (k2 < 0):
        return xa_air_opt_l_fmm_put(xs, k1, op, 0, None)
    else:
        r = nth(k1, xs)
        return xa_air_opt_l_fmm_put(xs, k1, [sym("blk-ref"), xa_air_v_op_arg1(r), xa_air_opt_l_fmm_put(xa_air_v_op_arg2(r), k2, op, 0, None)], 0, None)

# The empty, parameterless and attribute-free block the argument-free target `r` names, or nil.
def xa_air_opt_l_fmm_arm(r, blocks, blkidx):
    bi = (blkidx.get(xa_air_v_op_arg1(r)) if (xa_air_v_op_arg2(r) is None) else None)
    if (bi is None):
        return None
    else:
        b = al_vec_ref(blocks, bi)
        if ((xa_air_blk_params(b) is None) and
            al_num_eq(al_len(xa_air_blk_insts(b)), 0) and
            (xa_air_blk_attrs(b) is None) and
            (not (xa_air_blk_term(b) is None))):
            return b
        else:
            return None

# `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
# comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
def xa_air_opt_l_fmm_shape(r1, r2, term, blocks, blkidx):
    if al_equal(xa_air_v_op_arg1(r1), xa_air_v_op_arg1(r2)):
        p = xa_air_opt_l_fmm_path([r1], [r2])
        if (p is None):
            return None
        else:
            return ["jump", None, xa_air_term_src(term), [r1], [r2], p]
    else:
        b1 = xa_air_opt_l_fmm_arm(r1, blocks, blkidx)
        b2 = (None if (b1 is None) else xa_air_opt_l_fmm_arm(r2, blocks, blkidx))
        t1 = (None if (b2 is None) else xa_air_blk_term(b1))
        t2 = (None if (b2 is None) else xa_air_blk_term(b2))
        op = ("" if (b2 is None) else str(xa_air_term_op(t1)))
        if ((not (b2 is None)) and
            al_equal(op, str(xa_air_term_op(t2))) and
            (al_equal(op, "ret") or
                al_equal(op, "jump") or
                al_equal(op, "tailcall") or
                al_equal(op, "tailcall.u")) and
            al_equal(xa_air_term_attrs(t1), xa_air_term_attrs(t2))):
            p = xa_air_opt_l_fmm_path(xa_air_term_args(t1), xa_air_term_args(t2))
            if (p is None):
                return None
            else:
                return [op, xa_air_term_attrs(t1), xa_air_term_src(t1), xa_air_term_args(t1), xa_air_term_args(t2), p]
        else:
            return None

# Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
# `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
def xa_air_opt_l_fmm_dest(xs, p, blocks, blkidx):
    if (nth(2, p) < 0):
        return None
    else:
        bi = blkidx.get(xa_air_v_op_arg1(nth(nth(1, p), xs)))
        if (bi is None):
            return None
        else:
            return xa_air_v_param_name(nth(nth(2, p), xa_air_blk_params(al_vec_ref(blocks, bi))))

# Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to.
def xa_air_opt_l_fmm_flow_args(as_, tparams, n, acc):
    if ((not pairp(as_)) or (not pairp(tparams))):
        return acc
    else:
        return xa_air_opt_l_fmm_flow_args(tail(as_), tail(tparams), n, (
            cons(xa_air_v_param_name(head(tparams)), acc)
            if (al_eq(xa_air_v_op_tag(head(as_)), sym("var")) and al_equal(xa_air_v_op_arg1(head(as_)), n))
            else acc
        ))

# Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to.
def xa_air_opt_l_fmm_flow_refs(ops, n, blocks, blkidx, acc):
    if (not pairp(ops)):
        return acc
    else:
        o = head(ops)
        bi = (blkidx.get(xa_air_v_op_arg1(o)) if al_eq(xa_air_v_op_tag(o), sym("blk-ref")) else None)
        return xa_air_opt_l_fmm_flow_refs(tail(ops), n, blocks, blkidx, (
            acc
            if (bi is None)
            else xa_air_opt_l_fmm_flow_args(xa_air_v_op_arg2(o), xa_air_blk_params(al_vec_ref(blocks, bi)), n, acc)
        ))

# Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to.
def xa_air_opt_l_fmm_flows(blocks, b: int, nb: int, n, blkidx, acc):
    if (b >= nb):
        return acc
    else:
        tm = xa_air_blk_term(al_vec_ref(blocks, b))
        return xa_air_opt_l_fmm_flows(blocks, al_wrap((b + 1)), nb, n, blkidx, (
            acc
            if (tm is None)
            else xa_air_opt_l_fmm_flow_refs(xa_air_term_args(tm), n, blocks, blkidx, acc)
        ))

# True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
# a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
def xa_air_opt_l_fmm_carried_p(wl, seen, blocks, blkidx, xn, yn, fuel: int):
    if (wl is None):
        return None
    elif (head(wl) in seen):
        return xa_air_opt_l_fmm_carried_p(tail(wl), seen, blocks, blkidx, xn, yn, fuel)
    elif (al_equal(head(wl), xn) or al_equal(head(wl), yn) or (fuel <= 0)):
        return True
    else:
        return xa_air_opt_l_fmm_carried_p(xa_air_opt_l_fmm_flows(blocks, 0, al_len(blocks), head(wl), blkidx, tail(wl)), map_put(seen, head(wl), True), blocks, blkidx, xn, yn, al_wrap((fuel - 1)))

# Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
# value travels once its `br` becomes a select.
def xa_air_opt_l_fmm_reach(wl, seen, blocks, blkidx, fuel: int):
    if ((wl is None) or (fuel <= 0)):
        return seen
    elif (head(wl) in seen):
        return xa_air_opt_l_fmm_reach(tail(wl), seen, blocks, blkidx, fuel)
    else:
        return xa_air_opt_l_fmm_reach(xa_air_opt_l_fmm_flows(blocks, 0, al_len(blocks), head(wl), blkidx, tail(wl)), map_put(seen, head(wl), True), blocks, blkidx, al_wrap((fuel - 1)))

# The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
# parameter, an unknown name or a stale entry.
def xa_air_opt_l_fmm_def_inst(n, blocks, valtbl):
    ve = valtbl.get(n)
    bi = (nth(3, ve) if pairp(ve) else None)
    ii = (nth(4, ve) if pairp(ve) else None)
    insts = (
        xa_air_blk_insts(al_vec_ref(blocks, bi))
        if (numberp(bi) and numberp(ii) and (bi >= 0) and (bi < al_len(blocks)) and (ii >= 0))
        else None
    )
    ins = (al_vec_ref(insts, ii) if ((not (insts is None)) and (ii < al_len(insts))) else None)
    ds = (None if (ins is None) else xa_air_inst_dsts(ins))
    if (pairp(ds) and al_equal(str(head(head(ds))), str(n))):
        return ins
    else:
        return None

# Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name.
def xa_air_opt_l_fmm_base(n, blocks, valtbl, k: int):
    ins = (xa_air_opt_l_fmm_def_inst(n, blocks, valtbl) if (k > 0) else None)
    op = ("" if (ins is None) else str(xa_air_inst_op(ins)))
    a = (None if (ins is None) else xa_air_inst_args(ins))
    if ((al_equal(op, "h.refine") or al_equal(op, "l.copy")) and
        pairp(a) and
        al_eq(xa_air_v_op_tag(head(a)), sym("var"))):
        return xa_air_opt_l_fmm_base(xa_air_v_op_arg1(head(a)), blocks, valtbl, al_wrap((k - 1)))
    else:
        return n

# Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
# constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
def xa_air_opt_l_fmm_imm(op):
    v = (xa_air_v_op_arg1(op) if (pairp(op) and al_eq(xa_air_v_op_tag(op), sym("imm-i"))) else None)
    if (numberp(v) and (v < 268435456) and (v > -268435456)):
        return v
    else:
        return None

# Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
# root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
# constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
# constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
# (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
def xa_air_opt_l_fmm_lin(op, blocks, blkidx, valtbl, fuel: int):
    return head(xa_air_opt_l_fmm_lin_m(op, blocks, blkidx, valtbl, fuel, {}))

# xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
# unknown).
def xa_air_opt_l_fmm_lin_m(op, blocks, blkidx, valtbl, fuel: int, memo):
    c = xa_air_opt_l_fmm_imm(op)
    if (not (c is None)):
        return cons([None, 0, c], memo)
    elif ((fuel <= 0) or (not pairp(op)) or (not al_eq(xa_air_v_op_tag(op), sym("var")))):
        return cons(None, memo)
    else:
        return xa_air_opt_l_fmm_lin_memo(xa_air_v_op_arg1(op), blocks, blkidx, valtbl, fuel, memo)

# `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
# is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
def xa_air_opt_l_fmm_lin_memo(n, blocks, blkidx, valtbl, fuel: int, memo):
    hit = memo.get(n)
    if (not (hit is None)):
        return cons((None if al_eq(hit, sym("none")) else hit), memo)
    else:
        r = xa_air_opt_l_fmm_lin_name(n, blocks, blkidx, valtbl, al_wrap((fuel - 1)), map_put(memo, n, sym("none")))
        return cons(head(r), map_put(tail(r), n, (sym("none") if (head(r) is None) else head(r))))

# `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param).
def xa_air_opt_l_fmm_lin_name(n, blocks, blkidx, valtbl, fuel: int, memo):
    ins = xa_air_opt_l_fmm_def_inst(n, blocks, valtbl)
    o = ("" if (ins is None) else str(xa_air_inst_op(ins)))
    a = (None if (ins is None) else xa_air_inst_args(ins))
    if (ins is None):
        return xa_air_opt_l_fmm_lin_param(n, blocks, blkidx, valtbl, fuel, memo)
    elif (al_equal(o, "l.val.bits") or
        al_equal(o, "l.fix.word") or
        al_equal(o, "h.refine") or
        al_equal(o, "l.copy")):
        return xa_air_opt_l_fmm_lin_m(head(a), blocks, blkidx, valtbl, fuel, memo)
    elif al_equal(o, "h.const"):
        k = xa_air_opt_l_fmm_imm(head(a))
        return cons((None if (k is None) else xa_air_opt_l_fmm_lin_ok([None, 0, al_wrap((8 * k))])), memo)
    elif (al_equal(o, "l.add") or
        al_equal(o, "l.sub") or
        al_equal(o, "l.mul") or
        al_equal(o, "l.shl") or
        al_equal(o, "l.sar")):
        return xa_air_opt_l_fmm_lin_bin(o, a, blocks, blkidx, valtbl, fuel, memo)
    else:
        return cons(None, memo)

# `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms).
def xa_air_opt_l_fmm_lin_bin(o, a, blocks, blkidx, valtbl, fuel: int, memo):
    p = xa_air_opt_l_fmm_lin_m(head(a), blocks, blkidx, valtbl, fuel, memo)
    q = xa_air_opt_l_fmm_lin_m(nth(1, a), blocks, blkidx, valtbl, fuel, tail(p))
    return cons(xa_air_opt_l_fmm_lin_ok(xa_air_opt_l_fmm_lin_arith(o, head(p), head(q))), tail(q))

# Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
# else nil.
def xa_air_opt_l_fmm_lin_ok(l):
    if (pairp(l) and
        (nth(1, l) < 268435456) and
        (nth(1, l) > -268435456) and
        (nth(2, l) < 268435456) and
        (nth(2, l) > -268435456)):
        return l
    else:
        return None

# Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
# products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
# both terms exactly.
def xa_air_opt_l_fmm_lin_arith(o, p, q):
    if ((p is None) or (q is None)):
        return None
    elif al_equal(o, "l.add"):
        return xa_air_opt_l_fmm_lin_sum(p, q, 1)
    elif al_equal(o, "l.sub"):
        return xa_air_opt_l_fmm_lin_sum(p, q, -1)
    elif (al_equal(o, "l.mul") and (head(q) is None)):
        return [head(p), al_wrap((nth(1, p) * nth(2, q))), al_wrap((nth(2, p) * nth(2, q)))]
    elif (al_equal(o, "l.mul") and (head(p) is None)):
        return [head(q), al_wrap((nth(1, q) * nth(2, p))), al_wrap((nth(2, q) * nth(2, p)))]
    elif ((not (head(q) is None)) or (nth(2, q) < 0) or (nth(2, q) > 28)):
        return None
    elif al_equal(o, "l.shl"):
        return [
            head(p),
            al_wrap((nth(1, p) * al_wrap((1 << (nth(2, q) & 63))))),
            al_wrap((nth(2, p) * al_wrap((1 << (nth(2, q) & 63)))))
        ]
    elif (al_equal(o, "l.sar") and
        al_num_eq((nth(1, p) % al_wrap((1 << (nth(2, q) & 63)))), 0) and
        al_num_eq((nth(2, p) % al_wrap((1 << (nth(2, q) & 63)))), 0)):
        return [
            head(p),
            al_wrap((nth(1, p) // al_wrap((1 << (nth(2, q) & 63))))),
            al_wrap((nth(2, p) // al_wrap((1 << (nth(2, q) & 63)))))
        ]
    else:
        return None

# Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil.
def xa_air_opt_l_fmm_lin_sum(p, q, s: int):
    if (head(q) is None):
        return [head(p), nth(1, p), al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    elif (head(p) is None):
        return [head(q), al_wrap((s * nth(1, q))), al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    elif al_equal(head(p), head(q)):
        k = al_wrap((nth(1, p) + al_wrap((s * nth(1, q)))))
        return [(None if al_num_eq(k, 0) else head(p)), k, al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    else:
        return None

# `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
# block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
def xa_air_opt_l_fmm_lin_param(n, blocks, blkidx, valtbl, fuel: int, memo):
    ve = valtbl.get(n)
    bi = (nth(3, ve) if pairp(ve) else None)
    root = [n, (8 if (pairp(ve) and al_truthy(xa_air_v_type_is_p(nth(1, ve), "val"))) else 1), 0]
    tb = (al_vec_ref(blocks, bi) if (numberp(bi) and (bi >= 0) and (bi < al_len(blocks))) else None)
    if ((tb is None) or al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "loop-header"))):
        return cons(root, memo)
    else:
        u = xa_air_opt_l_fmm_lin_in(blocks, 0, al_len(blocks), tb, n, blkidx, valtbl, fuel, cons(sym("none"), memo))
        return cons((root if (al_eq(head(u), sym("none")) or al_eq(head(u), sym("mixed"))) else head(u)), tail(u))

# Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
# block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
# once one differs.
def xa_air_opt_l_fmm_lin_in(blocks, b: int, nb: int, tb, n, blkidx, valtbl, fuel: int, st):
    if ((b >= nb) or al_eq(head(st), sym("mixed"))):
        return st
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        ops = (
            None
            if ((tm is None) or al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")))
            else xa_air_opt_l_fmm_edge_args(xa_air_term_args(tm), xa_air_blk_name(tb), xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), n, 0), None)
        )
        return xa_air_opt_l_fmm_lin_in(blocks, al_wrap((b + 1)), nb, tb, n, blkidx, valtbl, fuel, xa_air_opt_l_fmm_lin_join(ops, blocks, blkidx, valtbl, fuel, st))

# Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in).
def xa_air_opt_l_fmm_lin_join(ops, blocks, blkidx, valtbl, fuel: int, st):
    if ((not pairp(ops)) or al_eq(head(st), sym("mixed"))):
        return st
    else:
        r = xa_air_opt_l_fmm_lin_m(head(ops), blocks, blkidx, valtbl, fuel, tail(st))
        l = head(r)
        acc = head(st)
        return xa_air_opt_l_fmm_lin_join(tail(ops), blocks, blkidx, valtbl, fuel, cons(
            (sym("mixed") if (l is None) else (l if al_eq(acc, sym("none")) else (acc if al_equal(acc, l) else sym("mixed")))),
            tail(r)
        ))

# Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1.
def xa_air_opt_l_fmm_param_pos(ps, n, i: int) -> int:
    if (not pairp(ps)):
        return -1
    elif al_equal(xa_air_v_param_name(head(ps)), n):
        return i
    else:
        return xa_air_opt_l_fmm_param_pos(tail(ps), n, al_wrap((i + 1)))

# Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`.
def xa_air_opt_l_fmm_edge_args(ops, name, k: int, acc):
    if ((not pairp(ops)) or (k < 0)):
        return acc
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) and
        al_equal(xa_air_v_op_arg1(head(ops)), name) and
        (k < xa_list_len(xa_air_v_op_arg2(head(ops))))):
        return xa_air_opt_l_fmm_edge_args(tail(ops), name, k, cons(nth(k, xa_air_v_op_arg2(head(ops))), acc))
    else:
        return xa_air_opt_l_fmm_edge_args(tail(ops), name, k, acc)

# Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
# `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
def xa_air_opt_l_fmm_iv_step(r, k0: int, blocks, blkidx, valtbl):
    ve = valtbl.get(r)
    bi = (nth(3, ve) if pairp(ve) else None)
    tb = (al_vec_ref(blocks, bi) if (numberp(bi) and (bi >= 0) and (bi < al_len(blocks))) else None)
    pos = (-1 if (tb is None) else xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), r, 0))
    ins = (
        None
        if (pos < 0)
        else xa_air_opt_l_fmm_all_in(blocks, 0, al_len(blocks), xa_air_blk_name(tb), pos, None)
    )
    st = xa_air_opt_l_fmm_steps(ins, r, k0, blocks, blkidx, valtbl, sym("none"))
    if (al_eq(st, sym("none")) or al_eq(st, sym("mixed")) or al_num_eq(st, 0)):
        return None
    else:
        return st

# Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`.
def xa_air_opt_l_fmm_all_in(blocks, b: int, nb: int, name, k: int, acc):
    if (b >= nb):
        return acc
    else:
        tm = xa_air_blk_term(al_vec_ref(blocks, b))
        return xa_air_opt_l_fmm_all_in(blocks, al_wrap((b + 1)), nb, name, k, (acc if (tm is None) else xa_air_opt_l_fmm_edge_args(xa_air_term_args(tm), name, k, acc)))

# Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`.
def xa_air_opt_l_fmm_steps(ops, r, k0: int, blocks, blkidx, valtbl, acc):
    if ((not pairp(ops)) or al_eq(acc, sym("mixed"))):
        return acc
    else:
        l = xa_air_opt_l_fmm_lin(head(ops), blocks, blkidx, valtbl, 24)
        return xa_air_opt_l_fmm_steps(tail(ops), r, k0, blocks, blkidx, valtbl, (acc if ((l is None) or (not al_equal(head(l), r))) else (sym("mixed") if ((not al_num_eq(nth(1, l), k0)) or (not al_num_eq((nth(2, l) % k0), 0))) else (al_wrap((nth(2, l) // k0)) if (al_eq(acc, sym("none")) or al_num_eq(acc, al_wrap((nth(2, l) // k0)))) else sym("mixed")))))

# Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
# l.loadx / l.storex), or nil.
def xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl):
    o = str(xa_air_inst_op(ins))
    a = xa_air_inst_args(ins)
    if ((al_equal(o, "l.load") or al_equal(o, "l.store")) and
        (not (xa_air_opt_l_fmm_imm(nth(2, a)) is None))):
        return [None, 0, xa_air_opt_l_fmm_imm(nth(2, a))]
    elif (al_equal(o, "l.loadx") or al_equal(o, "l.storex")):
        l = xa_air_opt_l_fmm_lin(nth(2, a), blocks, blkidx, valtbl, 24)
        s = xa_air_opt_l_fmm_imm(nth(3, a))
        d = xa_air_opt_l_fmm_imm(nth(4, a))
        if ((l is None) or (s is None) or (d is None)):
            return None
        else:
            return xa_air_opt_l_fmm_lin_ok([head(l), al_wrap((nth(1, l) * s)), al_wrap((al_wrap((nth(2, l) * s)) + d))])
    else:
        return None

# Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
# from index `i` whose stored value (its last operand) is a name of set `vals`.
def xa_air_opt_l_fmm_blk_stores(insts: list[Any], i: int, blocks, blkidx, vals, valtbl, acc):
    if (i >= al_len(insts)):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        a = xa_air_inst_args(ins)
        v = (
            head(reverse(a))
            if ((al_equal(op, "l.store") or al_equal(op, "l.storex")) and pairp(a) and pairp(tail(a)))
            else None
        )
        return xa_air_opt_l_fmm_blk_stores(insts, al_wrap((i + 1)), blocks, blkidx, vals, valtbl, (
            cons(
                [
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(nth(1, a)), blocks, valtbl, 8),
                    xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
                ],
                acc
            )
            if ((not (v is None)) and
                al_eq(xa_air_v_op_tag(v), sym("var")) and
                (xa_air_v_op_arg1(v) in vals) and
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")))
            else acc
        ))

# xa-air-opt-l-fmm-blk-stores over blocks b..nb-1.
def xa_air_opt_l_fmm_mem_scan(blocks, b: int, nb: int, blkidx, vals, valtbl, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_l_fmm_mem_scan(blocks, al_wrap((b + 1)), nb, blkidx, vals, valtbl, xa_air_opt_l_fmm_blk_stores(xa_air_blk_insts(al_vec_ref(blocks, b)), 0, blocks, blkidx, vals, valtbl, acc))

# `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
# instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
def xa_air_opt_l_fmm_loads(wl, seen, blocks, blkidx, valtbl, fuel: int, acc):
    if ((wl is None) or (fuel <= 0)):
        return acc
    elif ((head(wl) is None) or (head(wl) in seen)):
        return xa_air_opt_l_fmm_loads(tail(wl), seen, blocks, blkidx, valtbl, fuel, acc)
    else:
        ins = xa_air_opt_l_fmm_def_inst(head(wl), blocks, valtbl)
        op = ("" if (ins is None) else str(xa_air_inst_op(ins)))
        a = (None if (ins is None) else xa_air_inst_args(ins))
        ld = (
            (al_equal(op, "l.load") or al_equal(op, "l.loadx")) and
            (pairp(tail(a)) and al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")))
        )
        return xa_air_opt_l_fmm_loads(xa_air_opt_l_fmm_var_names(a, tail(wl)), map_put(seen, head(wl), True), blocks, blkidx, valtbl, al_wrap((fuel - 1)), (
            cons(
                [
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(nth(1, a)), blocks, valtbl, 8),
                    xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
                ],
                acc
            )
            if al_truthy(ld)
            else acc
        ))

# Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`.
def xa_air_opt_l_fmm_var_names(ops, acc):
    if (not pairp(ops)):
        return acc
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("var")):
        return xa_air_opt_l_fmm_var_names(tail(ops), cons(xa_air_v_op_arg1(head(ops)), acc))
    else:
        return xa_air_opt_l_fmm_var_names(tail(ops), acc)

# True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
# `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
def xa_air_opt_l_fmm_lag_p(st, ld, blocks, blkidx, valtbl):
    sa = nth(1, st)
    la = nth(1, ld)
    r = (head(sa) if pairp(sa) else None)
    k = (nth(1, sa) if pairp(sa) else 0)
    ve = (None if (r is None) else valtbl.get(r))
    dlt = (
        xa_air_opt_l_fmm_iv_step(r, (8 if (pairp(ve) and al_truthy(xa_air_v_type_is_p(nth(1, ve), "val"))) else 1), blocks, blkidx, valtbl)
        if ((not (r is None)) and
            al_equal(head(st), head(ld)) and
            pairp(la) and
            al_equal(head(la), r) and
            al_num_eq(nth(1, la), k) and
            (not al_num_eq(k, 0)))
        else None
    )
    u = (0 if (dlt is None) else al_wrap((k * dlt)))
    d = (0 if (dlt is None) else al_wrap((nth(2, sa) - nth(2, la))))
    return (
        al_bool((not al_num_eq(u, 0))) and
        (al_bool(al_num_eq((d % u), 0)) and al_bool((al_wrap((d // u)) >= 1)))
    )

# True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p.
def xa_air_opt_l_fmm_any_lag_p(sts, lds, all_lds, blocks, blkidx, valtbl):
    if (not pairp(sts)):
        return None
    elif (not pairp(lds)):
        return xa_air_opt_l_fmm_any_lag_p(tail(sts), all_lds, all_lds, blocks, blkidx, valtbl)
    elif al_truthy(xa_air_opt_l_fmm_lag_p(head(sts), head(lds), blocks, blkidx, valtbl)):
        return True
    else:
        return xa_air_opt_l_fmm_any_lag_p(sts, tail(lds), all_lds, blocks, blkidx, valtbl)

# True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
# an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
# (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
# before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
# is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
def xa_air_opt_l_fmm_mem_carried_p(blocks, blkidx, valtbl, dst, x, y):
    vals = xa_air_opt_l_fmm_reach([dst], {}, blocks, blkidx, 64)
    sts = xa_air_opt_l_fmm_mem_scan(blocks, 0, al_len(blocks), blkidx, vals, valtbl, None)
    lds = (
        xa_air_opt_l_fmm_loads(xa_air_opt_l_fmm_var_names([x, y], None), {}, blocks, blkidx, valtbl, 96, None)
        if pairp(sts)
        else None
    )
    return xa_air_opt_l_fmm_any_lag_p(sts, lds, lds, blocks, blkidx, valtbl)

# `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil.
def xa_air_opt_l_fmm_match(blk, blocks, blkidx, valtbl):
    term = xa_air_blk_term(blk)
    targs = (
        xa_air_term_args(term)
        if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br"))
        else None
    )
    shp = (
        xa_air_opt_l_fmm_shape(nth(1, targs), nth(2, targs), term, blocks, blkidx)
        if (pairp(targs) and
            al_num_eq(xa_list_len(targs), 3) and
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")))
        else None
    )
    insts = xa_air_blk_insts(blk)
    ci = (
        None
        if (shp is None)
        else xa_air_opt_l_fmm_def(insts, al_wrap((al_len(insts) - 1)), xa_air_v_op_arg1(nth(0, targs)))
    )
    cargs = (None if (ci is None) else xa_air_inst_args(ci))
    pred = (
        None
        if ((ci is None) or (not al_num_eq(xa_list_len(cargs), 3)))
        else xa_air_opt_l_fmm_pred(cargs)
    )
    tv = (None if (pred is None) else xa_air_opt_l_fmm_at(nth(3, shp), nth(5, shp)))
    fv = (None if (pred is None) else xa_air_opt_l_fmm_at(nth(4, shp), nth(5, shp)))
    if ((not (pred is None)) and
        al_eq(xa_air_v_op_tag(tv), sym("var")) and
        al_eq(xa_air_v_op_tag(fv), sym("var")) and
        al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(tv, valtbl), "f64")) and
        al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(fv, valtbl), "f64"))):
        sel = xa_air_opt_l_fmm_sel(pred, nth(1, cargs), nth(2, cargs), tv, fv)
        dst = (None if (sel is None) else xa_air_opt_l_fmm_dest(nth(3, shp), nth(5, shp), blocks, blkidx))
        if (sel is None):
            return None
        elif ((not (dst is None)) and
            al_truthy(xa_air_opt_l_fmm_carried_p([dst], {}, blocks, blkidx, xa_air_v_op_arg1(nth(1, cargs)), xa_air_v_op_arg1(nth(2, cargs)), 64))):
            return None
        elif ((not (dst is None)) and
            al_truthy(xa_air_opt_l_fmm_mem_carried_p(blocks, blkidx, valtbl, dst, nth(1, cargs), nth(2, cargs)))):
            return None
        else:
            return [sel, shp, ci]
    else:
        return None

# Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
# the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
def xa_air_opt_l_fmm_rewrite(blk, m, nm):
    sel = nth(0, m)
    shp = nth(1, m)
    insts = xa_air_blk_insts(blk)
    si = xa_air_mk_inst(
        [[nm, "f64"]],
        nth(0, sel),
        [nth(1, sel), nth(2, sel)],
        None,
        xa_air_inst_src(nth(2, m)),
        None
    )
    return xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        xa_air_opt_licm_vec_append(insts, 0, al_len(insts), [si], None),
        xa_air_mk_term(
            nth(0, shp),
            xa_air_opt_l_fmm_set(nth(3, shp), nth(5, shp), [sym("var"), nm]),
            nth(2, shp),
            nth(1, shp)
        ),
        xa_air_blk_attrs(blk)
    )

# First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index.
def xa_air_opt_l_fmm_fresh(n: int, valtbl, blkidx):
    nm = ("fmm_" + str(n))
    if ((not (valtbl.get(nm) is None)) or (not (blkidx.get(nm) is None))):
        return xa_air_opt_l_fmm_fresh(al_wrap((n + 1)), valtbl, blkidx)
    else:
        return cons(nm, n)

# Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`.
def xa_air_opt_l_fmm_scan(blocks, b: int, nb: int, valtbl, blkidx, n: int, acc, changed):
    if (b >= nb):
        return cons(reverse(acc), changed)
    else:
        blk = al_vec_ref(blocks, b)
        m = xa_air_opt_l_fmm_match(blk, blocks, blkidx, valtbl)
        if (m is None):
            return xa_air_opt_l_fmm_scan(blocks, al_wrap((b + 1)), nb, valtbl, blkidx, n, cons(blk, acc), changed)
        else:
            nr = xa_air_opt_l_fmm_fresh(n, valtbl, blkidx)
            return xa_air_opt_l_fmm_scan(blocks, al_wrap((b + 1)), nb, valtbl, blkidx, al_wrap((tail(nr) + 1)), cons(xa_air_opt_l_fmm_rewrite(blk, m, head(nr)), acc), True)

# Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
# xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
# two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
# each `l.fcmp` the `br` was its only use of.
def xa_air_opt_l_fminmax_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    if (al_len(blocks) <= 1):
        return fn
    else:
        r = xa_air_opt_l_fmm_scan(blocks, 0, al_len(blocks), xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn), 0, None, None)
        if (tail(r) is None):
            return fn
        else:
            return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(fn, xa_air_list_to_vec(head(r)), xa_air_fn_blkidx(fn))))

# Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps.
# !unique: pm: !map, -> !map
def xa_air_opt_l_dp_count_ops(args, blkidx, pm: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(args)):
        return pm
    else:
        o = head(args)
        tag = xa_air_v_op_tag(o)
        bref = (xa_air_v_op_arg2(o) if al_eq(tag, sym("sw-arm")) else o)
        tname = (
            xa_air_v_op_arg1(bref)
            if (pairp(bref) and al_eq(xa_air_v_op_tag(bref), sym("blk-ref")))
            else None
        )
        tid = (None if (tname is None) else blkidx.get(tname))
        return xa_air_opt_l_dp_count_ops(tail(args), blkidx, (
            pm
            if (tid is None)
            else (lambda c: map_put(pm, tid, al_wrap(((0 if (c is None) else c) + 1))))(pm.get(tid))
        ))

# Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`.
# !unique: pm: !map, -> !map
def xa_air_opt_l_dp_count_insts(insts: list[Any], i: int, n: int, blkidx, pm: dict[Any, Any]) -> dict[Any, Any]:
    if (i >= n):
        return pm
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        return xa_air_opt_l_dp_count_insts(insts, al_wrap((i + 1)), n, blkidx, (
            xa_air_opt_l_dp_count_ops(xa_air_inst_args(ins), blkidx, pm)
            if ((al_len(op) > 1) and
                al_num_eq(al_at(op, 0), 104) and
                (al_equal(op, "h.case") or al_equal(op, "h.catch.enter")))
            else pm
        ))

# Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2.
# !unique: pm: !map, -> !map
def xa_air_opt_l_dp_pred_counts(blocks: list[Any], b: int, nb: int, blkidx, pm: dict[Any, Any]) -> dict[Any, Any]:
    if (b >= nb):
        return pm
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        pm1: dict[Any, Any] = xa_air_opt_l_dp_count_insts(insts, 0, al_len(insts), blkidx, (
            map_put(pm, b, 2)
            if (al_num_eq(b, 0) or al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))
            else pm
        ))  # !unique
        return xa_air_opt_l_dp_pred_counts(blocks, al_wrap((b + 1)), nb, blkidx, (pm1 if (tm is None) else xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm1)))

# True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`).
def xa_air_opt_l_dp_after_p(vx, vy, valtbl, rpo_pos):
    ex = xa_air_v_val_entry(vx, valtbl)
    ey = xa_air_v_val_entry(vy, valtbl)
    if ((ex is None) or (ey is None)):
        return None
    else:
        rx = xa_air_opt_rn_get(rpo_pos, nth(3, ex))
        ry = xa_air_opt_rn_get(rpo_pos, nth(3, ey))
        return (
            al_bool((not (rx is None))) and
            (
                al_bool((not (ry is None))) and
                (al_bool((rx > ry)) or (al_bool(al_num_eq(rx, ry)) and al_bool((nth(4, ex) > nth(4, ey)))))
            )
        )

# True when SSA var `v` has plain `i64` type and no special refinement facts.
def xa_air_opt_l_dp_plain_i64_p(v, valtbl):
    e = xa_air_v_val_entry(v, valtbl)
    return (
        (al_bool((nth(2, e) is None)) if al_truthy(xa_air_v_type_is_p(nth(1, e), "i64")) else None)
        if (not (e is None))
        else None
    )

# Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil.
def xa_air_opt_l_dp_eq_pair(a, b, valtbl, rpo_pos):
    ta = xa_air_v_op_tag(a)
    tb = xa_air_v_op_tag(b)
    if (al_eq(ta, sym("var")) and
        al_eq(tb, sym("imm-i")) and
        al_truthy((
            lambda k:
                ((xa_air_l_fixnum_fits(k) if (not f64p(k)) else None) if numberp(k) else None)
        )(xa_air_v_op_arg1(b))) and
        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl))):
        return cons(xa_air_v_op_arg1(a), b)
    elif (al_eq(tb, sym("var")) and
        al_eq(ta, sym("imm-i")) and
        al_truthy((
            lambda k:
                ((xa_air_l_fixnum_fits(k) if (not f64p(k)) else None) if numberp(k) else None)
        )(xa_air_v_op_arg1(a))) and
        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl))):
        return cons(xa_air_v_op_arg1(b), a)
    elif (al_eq(ta, sym("var")) and
        al_eq(tb, sym("var")) and
        al_truthy((
            lambda va, vb:
                (
                    (
                        xa_air_opt_l_dp_plain_i64_p(vb, valtbl)
                        if al_truthy(xa_air_opt_l_dp_plain_i64_p(va, valtbl))
                        else None
                    )
                    if (not al_equal(va, vb))
                    else None
                )
        )(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b)))):
        va = xa_air_v_op_arg1(a)
        vb = xa_air_v_op_arg1(b)
        if al_truthy(xa_air_opt_l_dp_after_p(va, vb, valtbl, rpo_pos)):
            return cons(va, b)
        elif al_truthy(xa_air_opt_l_dp_after_p(vb, va, valtbl, rpo_pos)):
            return cons(vb, a)
        else:
            return None
    else:
        return None

# True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.).
def xa_air_opt_l_dp_noncall_nogc_p(op, attrs):
    return (
        (
            (
                (
                    (
                        lambda info:
                            (
                                al_bool((not (info is None))) and
                                (
                                    al_equal(nth(0, info), "l") and
                                    (
                                        al_bool(al_num_eq((nth(4, info) & 156), 0)) and
                                        (
                                            al_bool(al_num_eq((nth(5, info) & 193), 0)) and
                                            (
                                                al_bool((not al_equal(op, "l.gc.check"))) and
                                                (al_bool((not al_equal(op, "l.store.wb"))) and al_bool((not al_equal(op, "l.sys"))))
                                            )
                                        )
                                    )
                                )
                            )
                    )(xa_air_op_info(op))
                    if al_num_eq(al_at(op, 1), 46)
                    else None
                )
                if (al_num_eq(al_at(op, 0), 108) or al_num_eq(al_at(op, 0), 118))
                else None
            )
            if (al_len(op) >= 3)
            else None
        )
        if (not al_truthy(xa_air_opt_gvn_special_attrs_p(attrs)))
        else None
    )

# True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute.
def xa_air_opt_l_dp_nogc_call_p(op, attrs):
    return (
        (
            (
                (
                    al_bool(al_num_eq((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28), 0)) and
                    al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))))
                )
                if al_truthy((
                    lambda ng:
                        (al_bool((not (ng is None))) and al_bool((not (tail(ng) is None))))
                )(xa_air_v_get_attr(attrs, "nogc")))
                else None
            )
            if pairp(attrs)
            else None
        )
        if al_equal(op, "call.rt")
        else None
    )

# Key for pure `l.ptr.add` (base var + offset var/imm) or nil.
def xa_air_opt_l_dp_ptr_key(args):
    if (not (pairp(args) and pairp(tail(args)))):
        return None
    else:
        a = head(args)
        b = nth(1, args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return None
        else:
            bn = xa_air_v_op_arg1(a)
            tb = xa_air_v_op_tag(b)
            if al_eq(tb, sym("var")):
                return ("v" + str(al_len(bn)) + ":" + bn + xa_air_v_op_arg1(b))
            elif al_eq(tb, sym("imm-i")):
                return ("i" + str(xa_air_v_op_arg1(b)) + ":" + bn)
            else:
                return None

# Key for pure `l.add` of an `i64` var and a small integer immediate, else nil.
def xa_air_opt_l_dp_add_key(args):
    if (not (pairp(args) and pairp(tail(args)))):
        return None
    else:
        a = head(args)
        b = nth(1, args)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
            numberp(xa_air_v_op_arg1(b)) and
            (not f64p(xa_air_v_op_arg1(b)))):
            return (str(xa_air_v_op_arg1(b)) + ":" + xa_air_v_op_arg1(a))
        elif (al_eq(xa_air_v_op_tag(b), sym("var")) and
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
            numberp(xa_air_v_op_arg1(a)) and
            (not f64p(xa_air_v_op_arg1(a)))):
            return (str(xa_air_v_op_arg1(a)) + ":" + xa_air_v_op_arg1(b))
        else:
            return None

# Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`.
def xa_air_opt_l_dp_subst_inst(ins, gsubst, lsubst):
    i1 = (ins if al_num_eq(al_len(gsubst), 0) else xa_air_opt_subst_inst(ins, gsubst))
    if al_num_eq(al_len(lsubst), 0):
        return i1
    else:
        return xa_air_opt_subst_inst(i1, lsubst)

# Applies both `gsubst` and `lsubst` to terminator `term`.
def xa_air_opt_l_dp_subst_term(term, gsubst, lsubst):
    t1 = (term if al_num_eq(al_len(gsubst), 0) else xa_air_opt_subst_term(term, gsubst))
    if al_num_eq(al_len(lsubst), 0):
        return t1
    else:
        return xa_air_opt_subst_term(t1, lsubst)

# Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`.
def xa_air_opt_l_dp_add_meta(d0, args, ubnd, zext32, add1):
    a = head(args)
    b = nth(1, args)
    av = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
    bv = (xa_air_v_op_arg1(b) if al_eq(xa_air_v_op_tag(b), sym("var")) else None)
    ai = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("imm-i")) else None)
    bi = (xa_air_v_op_arg1(b) if al_eq(xa_air_v_op_tag(b), sym("imm-i")) else None)
    base_v = (av if ((not (av is None)) and numberp(bi) and (not f64p(bi))) else (bv if ((not (bv is None)) and numberp(ai) and (not f64p(ai))) else None))
    c_imm = (bi if ((not (av is None)) and numberp(bi) and (not f64p(bi))) else (ai if ((not (bv is None)) and numberp(ai) and (not f64p(ai))) else None))
    ub0 = (None if (base_v is None) else ubnd.get(base_v))
    ubnd1 = (
        map_put(ubnd, d0, (ub0 + c_imm))
        if ((not (ub0 is None)) and (c_imm >= 0) and ((ub0 + c_imm) <= 4294967295))
        else ubnd
    )
    add1_1 = (
        map_put(add1, d0, base_v)
        if ((not (base_v is None)) and al_num_eq(c_imm, 1) and (base_v in zext32))
        else add1
    )
    return cons(ubnd1, add1_1)

# True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded).
def xa_air_opt_l_dp_u32_op_p(op, args, valtbl):
    return al_or(
        (
            (
                (
                    (
                        lambda sty:
                            (al_equal(sty, "i32") or (al_equal(sty, "i16") or (al_equal(sty, "i8") or al_equal(sty, "b1"))))
                    )(str(xa_air_v_op_type(nth(1, args), valtbl)))
                    if pairp(tail(args))
                    else None
                )
                if pairp(args)
                else None
            )
            if al_equal(op, "l.zext")
            else None
        ),
        lambda: (
            (
                (
                    (
                        lambda b:
                            (
                                al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
                                (
                                    numberp(xa_air_v_op_arg1(b)) and
                                    (
                                        al_bool((not f64p(xa_air_v_op_arg1(b)))) and
                                        (al_bool((xa_air_v_op_arg1(b) >= 0)) and al_bool((xa_air_v_op_arg1(b) <= 4294967295)))
                                    )
                                )
                            )
                    )(nth(1, args))
                    if pairp(tail(args))
                    else None
                )
                if pairp(args)
                else None
            )
            if al_equal(op, "l.and")
            else None
        )
    )

# Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`.
# local
def xa_air_opt_l_dp_empty_st():
    return [{}, {}, {}, {}, {}, {}, {}, {}]

# True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`).
# local
def xa_air_opt_l_dp_blk_nogc_p(insts: list[Any], i: int, n: int):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        attrs = xa_air_inst_attrs(ins)
        if (al_truthy(xa_air_opt_l_dp_noncall_nogc_p(op, attrs)) or
            al_truthy(xa_air_opt_l_dp_nogc_call_p(op, attrs))):
            return xa_air_opt_l_dp_blk_nogc_p(insts, al_wrap((i + 1)), n)
        else:
            return None

# True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls).
# local
def xa_air_opt_l_dp_fn_nogc_p(blocks: list[Any], b: int, nb: int):
    if (b >= nb):
        return True
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_l_dp_blk_nogc_p(insts, 0, al_len(insts))):
            return xa_air_opt_l_dp_fn_nogc_p(blocks, al_wrap((b + 1)), nb)
        else:
            return None

# Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions.
# local
def xa_air_opt_l_dp_pure_st(st, nogc_notc_p):
    return [
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        (al_at(st, 4) if al_truthy(nogc_notc_p) else {}),
        (al_at(st, 5) if al_truthy(nogc_notc_p) else {}),
        al_at(st, 6),
        al_at(st, 7)
    ]

# True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate.
def xa_air_opt_l_dp_i64_op_p(opnd, valtbl):
    tg = xa_air_v_op_tag(opnd)
    if al_eq(tg, sym("imm-i")):
        return xa_air_opt_kb_word_p(xa_air_v_op_arg1(opnd))
    elif al_eq(tg, sym("var")):
        return xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(opnd), valtbl), "i64")
    else:
        return None

# Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil.
def xa_air_opt_l_dp_op_srng(opnd, srng):
    tg = xa_air_v_op_tag(opnd)
    if al_eq(tg, sym("imm-i")):
        k = xa_air_v_op_arg1(opnd)
        if al_truthy(xa_air_opt_kb_word_p(k)):
            return cons(k, k)
        else:
            return None
    elif al_eq(tg, sym("var")):
        return srng.get(xa_air_v_op_arg1(opnd))
    else:
        return None

# Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`).
def xa_air_opt_l_dp_srng_tighten(srng, vn, nlo, nhi):
    if ((nlo is None) and (nhi is None)):
        return srng
    else:
        old = srng.get(vn)
        olo = (None if (old is None) else head(old))
        ohi = (None if (old is None) else tail(old))
        lo = (nlo if (olo is None) else (olo if (nlo is None) else (nlo if (nlo > olo) else olo)))
        hi = (nhi if (ohi is None) else (ohi if (nhi is None) else (nhi if (nhi < ohi) else ohi)))
        if ((not (lo is None)) and (not (hi is None)) and (lo > hi)):
            return srng
        else:
            return map_put(srng, vn, cons(lo, hi))

# Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
# Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
# local
def xa_air_opt_l_dp_srng_shift(old, delta):
    if ((old is None) or (not al_truthy(xa_air_opt_kb_word_p(delta)))):
        return None
    else:
        olo = head(old)
        ohi = tail(old)
        if (((not (olo is None)) and (not al_truthy(xa_air_opt_kb_word_p(olo)))) or
            ((not (ohi is None)) and (not al_truthy(xa_air_opt_kb_word_p(ohi)))) or
            ((not (olo is None)) and (not (ohi is None)) and (olo > ohi))):
            return None
        elif al_num_eq(delta, 0):
            return old
        elif (delta < 0):
            if ((not (olo is None)) and (olo >= (-9223372036854775808 - delta))):
                lo = (olo + delta)
                hi = ((9223372036854775807 + delta) if (ohi is None) else (ohi + delta))
                if (lo <= hi):
                    return cons(lo, hi)
                else:
                    return None
            else:
                return None
        else:
            if ((not (ohi is None)) and (ohi <= (9223372036854775807 - delta))):
                lo = ((-9223372036854775808 + delta) if (olo is None) else (olo + delta))
                hi = (ohi + delta)
                if (lo <= hi):
                    return cons(lo, hi)
                else:
                    return None
            else:
                return None

# Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`).
def xa_air_opt_l_dp_srng_inst(d0, op, args, valtbl, srng):
    c2 = (
        al_at(op, 2)
        if ((al_len(op) >= 5) and al_num_eq(al_at(op, 0), 108) and al_num_eq(al_at(op, 1), 46))
        else 0
    )
    if (not (al_num_eq(c2, 97) or
        al_num_eq(c2, 115) or
        al_num_eq(c2, 122) or
        al_num_eq(c2, 99) or
        al_num_eq(c2, 112) or
        al_num_eq(c2, 110) or
        al_num_eq(c2, 118))):
        return srng
    elif al_equal(op, "l.val.bits"):
        if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("var"))):
            vn = xa_air_v_op_arg1(head(args))
            fs = xa_air_v_val_facts(vn, valtbl)
            rg = (xa_air_opt_kb_param_rng(fs) if al_truthy(xa_air_v_has_fact_p(fs, "fix")) else None)
            if ((not (rg is None)) and
                ((head(rg) * 8) >= -9223372036854775808) and
                ((tail(rg) * 8) <= 9223372036854775807)):
                return map_put(srng, d0, cons((head(rg) * 8), (tail(rg) * 8)))
            else:
                return srng
        else:
            return srng
    elif (al_equal(op, "l.ctz") or al_equal(op, "l.clz") or al_equal(op, "l.popcnt")):
        return map_put(srng, d0, cons(0, 64))
    elif (al_equal(op, "l.neg") and pairp(args)):
        old = xa_air_opt_l_dp_op_srng(head(args), srng)
        if ((not (old is None)) and
            (not (head(old) is None)) and
            (not (tail(old) is None)) and
            (head(old) > -9223372036854775808)):
            return map_put(srng, d0, cons((0 - tail(old)), (0 - head(old))))
        else:
            return srng
    elif (not (pairp(args) and pairp(tail(args)))):
        return srng
    elif (al_equal(op, "l.add") or al_equal(op, "l.sub")):
        a = head(args)
        b = nth(1, args)
        sub_p = al_equal(op, "l.sub")
        ta = xa_air_v_op_tag(a)
        tb = xa_air_v_op_tag(b)
        if (al_eq(ta, sym("imm-i")) and
            al_eq(tb, sym("imm-i")) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a))) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b)))):
            v = xa_air_opt_kb_wrap(
                (
                    (xa_air_v_op_arg1(a) - xa_air_v_op_arg1(b))
                    if al_truthy(sub_p)
                    else (xa_air_v_op_arg1(a) + xa_air_v_op_arg1(b))
                )
            )
            return map_put(srng, d0, cons(v, v))
        elif (al_eq(ta, sym("var")) and
            al_eq(tb, sym("imm-i")) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b)))):
            k = xa_air_v_op_arg1(b)
            r = (
                None
                if (al_truthy(sub_p) and al_num_eq(k, -9223372036854775808))
                else xa_air_opt_l_dp_srng_shift(srng.get(xa_air_v_op_arg1(a)), ((0 - k) if al_truthy(sub_p) else k))
            )
            if (r is None):
                return srng
            else:
                return map_put(srng, d0, r)
        elif ((not al_truthy(sub_p)) and
            al_eq(tb, sym("var")) and
            al_eq(ta, sym("imm-i")) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a)))):
            r = xa_air_opt_l_dp_srng_shift(srng.get(xa_air_v_op_arg1(b)), xa_air_v_op_arg1(a))
            if (r is None):
                return srng
            else:
                return map_put(srng, d0, r)
        elif (al_eq(ta, sym("var")) and al_eq(tb, sym("var"))):
            r = xa_air_opt_l_dp_srng_binop(sub_p, srng.get(xa_air_v_op_arg1(a)), srng.get(xa_air_v_op_arg1(b)))
            if (r is None):
                return srng
            else:
                return map_put(srng, d0, r)
        else:
            return srng
    elif al_equal(op, "l.and"):
        a = head(args)
        b = nth(1, args)
        k = (xa_air_v_op_arg1(b) if (al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b))) and
            (xa_air_v_op_arg1(b) >= 0)) else (xa_air_v_op_arg1(a) if (al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a))) and
            (xa_air_v_op_arg1(a) >= 0)) else None))
        if (k is None):
            return srng
        else:
            return map_put(srng, d0, cons(0, k))
    elif al_equal(op, "l.zext"):
        w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, args), valtbl))
        if (w > 0):
            return map_put(srng, d0, cons(0, (xa_air_opt_kb_pow2(w) - 1)))
        else:
            return srng
    elif al_equal(op, "l.sext"):
        w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, args), valtbl))
        if (w > 0):
            h = xa_air_opt_kb_pow2(al_wrap((w - 1)))
            return map_put(srng, d0, cons((0 - h), (h - 1)))
        else:
            return srng
    elif (al_equal(op, "l.shl") and
        al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args))))):
        k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)))
        old = srng.get(xa_air_v_op_arg1(head(args)))
        if ((not (old is None)) and (not (head(old) is None)) and (not (tail(old) is None)) and (k <= 62)):
            p2 = xa_air_opt_kb_pow2(k)
            lo = (head(old) * p2)
            hi = (tail(old) * p2)
            if ((lo >= -9223372036854775808) and (hi <= 9223372036854775807)):
                return map_put(srng, d0, cons(lo, hi))
            else:
                return srng
        else:
            return srng
    elif (al_equal(op, "l.sar") and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args))))):
        k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)))
        old = xa_air_opt_l_dp_op_srng(head(args), srng)
        lo0 = (head(old) if ((not (old is None)) and (not (head(old) is None))) else -9223372036854775808)
        hi0 = (tail(old) if ((not (old is None)) and (not (tail(old) is None))) else 9223372036854775807)
        return map_put(srng, d0, cons(xa_air_dp_sar_exact(lo0, k), xa_air_dp_sar_exact(hi0, k)))
    elif (al_equal(op, "l.shr") and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args))))):
        k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)))
        if (k >= 1):
            old = xa_air_opt_l_dp_op_srng(head(args), srng)
            nn = (
                al_bool((not (old is None))) and
                (al_bool((not (head(old) is None))) and al_bool((head(old) >= 0)))
            )
            nlo = (xa_air_opt_kb_shr(head(old), k) if al_truthy(nn) else 0)
            nhi = (
                xa_air_opt_kb_shr(tail(old), k)
                if (al_truthy(nn) and (not (tail(old) is None)))
                else (xa_air_opt_kb_pow2(al_wrap((64 - k))) - 1)
            )
            return map_put(srng, d0, cons(nlo, nhi))
        else:
            return srng
    else:
        return srng

# Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil.
def xa_air_opt_l_dp_eval_srng_cmp(op, a, b, srng):
    ra = xa_air_opt_l_dp_op_srng(a, srng)
    rb = xa_air_opt_l_dp_op_srng(b, srng)
    if ((ra is None) and (rb is None)):
        return None
    else:
        alo = (None if (ra is None) else head(ra))
        ahi = (None if (ra is None) else tail(ra))
        blo = (None if (rb is None) else head(rb))
        bhi = (None if (rb is None) else tail(rb))
        nn = (
            al_bool((not (alo is None))) and
            (al_bool((alo >= 0)) and (al_bool((not (blo is None))) and al_bool((blo >= 0))))
        )
        sop = ("l.lt" if (al_truthy(nn) and al_equal(op, "l.ult")) else ("l.le" if (al_truthy(nn) and al_equal(op, "l.ule")) else ("l.gt" if (al_truthy(nn) and al_equal(op, "l.ugt")) else ("l.ge" if (al_truthy(nn) and al_equal(op, "l.uge")) else op))))
        if al_equal(sop, "l.lt"):
            if ((not (ahi is None)) and (not (blo is None)) and (ahi < blo)):
                return sym("true")
            elif ((not (alo is None)) and (not (bhi is None)) and (alo >= bhi)):
                return sym("false")
            else:
                return None
        elif al_equal(sop, "l.le"):
            if ((not (ahi is None)) and (not (blo is None)) and (ahi <= blo)):
                return sym("true")
            elif ((not (alo is None)) and (not (bhi is None)) and (alo > bhi)):
                return sym("false")
            else:
                return None
        elif al_equal(sop, "l.gt"):
            if ((not (alo is None)) and (not (bhi is None)) and (alo > bhi)):
                return sym("true")
            elif ((not (ahi is None)) and (not (blo is None)) and (ahi <= blo)):
                return sym("false")
            else:
                return None
        elif al_equal(sop, "l.ge"):
            if ((not (alo is None)) and (not (bhi is None)) and (alo >= bhi)):
                return sym("true")
            elif ((not (ahi is None)) and (not (blo is None)) and (ahi < blo)):
                return sym("false")
            else:
                return None
        elif (al_equal(sop, "l.eq") or al_equal(sop, "l.ne")):
            eqp = al_equal(sop, "l.eq")
            if ((not (alo is None)) and
                (not (ahi is None)) and
                (not (blo is None)) and
                (not (bhi is None)) and
                al_num_eq(alo, ahi) and
                al_num_eq(blo, bhi) and
                al_num_eq(alo, blo)):
                if al_truthy(eqp):
                    return sym("true")
                else:
                    return sym("false")
            elif (((not (ahi is None)) and (not (blo is None)) and (ahi < blo)) or
                ((not (bhi is None)) and (not (alo is None)) and (bhi < alo))):
                if al_truthy(eqp):
                    return sym("false")
                else:
                    return sym("true")
            else:
                return None
        else:
            return None

# Logical negation of a comparison opcode string for false-edge refinement.
# local
def xa_air_opt_l_dp_neg_cmp(op):
    if al_equal(op, "l.lt"):
        return "l.ge"
    elif al_equal(op, "l.ge"):
        return "l.lt"
    elif al_equal(op, "l.le"):
        return "l.gt"
    elif al_equal(op, "l.gt"):
        return "l.le"
    elif al_equal(op, "l.ult"):
        return "l.uge"
    elif al_equal(op, "l.uge"):
        return "l.ult"
    elif al_equal(op, "l.ule"):
        return "l.ugt"
    elif al_equal(op, "l.ugt"):
        return "l.ule"
    elif al_equal(op, "l.eq"):
        return "l.ne"
    elif al_equal(op, "l.ne"):
        return "l.eq"
    else:
        return ""

# Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`.
def xa_air_opt_l_dp_srng_edge(cinfo, pol, valtbl, srng):
    op0 = head(cinfo)
    op = (op0 if al_truthy(pol) else xa_air_opt_l_dp_neg_cmp(op0))
    a = nth(1, cinfo)
    b = nth(2, cinfo)
    if (not (al_truthy(xa_air_opt_l_dp_i64_op_p(a, valtbl)) and
        al_truthy(xa_air_opt_l_dp_i64_op_p(b, valtbl)))):
        return srng
    else:
        ra = xa_air_opt_l_dp_op_srng(a, srng)
        rb = xa_air_opt_l_dp_op_srng(b, srng)
        av = (
            xa_air_v_op_arg1(a)
            if (al_eq(xa_air_v_op_tag(a), sym("var")) and
                al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl)))
            else None
        )
        bv = (
            xa_air_v_op_arg1(b)
            if (al_eq(xa_air_v_op_tag(b), sym("var")) and
                al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl)))
            else None
        )
        alo = (None if (ra is None) else head(ra))
        ahi = (None if (ra is None) else tail(ra))
        blo = (None if (rb is None) else head(rb))
        bhi = (None if (rb is None) else tail(rb))
        if al_equal(op, "l.lt"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, av, None, (bhi - 1))
                if (al_truthy(av) and (not (bhi is None)) and (bhi > -9223372036854775808))
                else srng
            )
            if (al_truthy(bv) and (not (alo is None)) and (alo < 9223372036854775807)):
                return xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + 1), None)
            else:
                return s1
        elif al_equal(op, "l.le"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, av, None, bhi)
                if (al_truthy(av) and (not (bhi is None)))
                else srng
            )
            if (al_truthy(bv) and (not (alo is None))):
                return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, None)
            else:
                return s1
        elif al_equal(op, "l.gt"):
            return xa_air_opt_l_dp_srng_edge(["l.lt", b, a], True, valtbl, srng)
        elif al_equal(op, "l.ge"):
            return xa_air_opt_l_dp_srng_edge(["l.le", b, a], True, valtbl, srng)
        elif al_equal(op, "l.ult"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, av, 0, (bhi - 1))
                if (al_truthy(av) and
                    (not (blo is None)) and
                    (blo >= 0) and
                    (not (bhi is None)) and
                    (bhi >= 1) and
                    (bhi <= 9223372036854775807))
                else srng
            )
            if (al_truthy(bv) and
                (not (alo is None)) and
                (alo >= 0) and
                (not (blo is None)) and
                (blo >= 0) and
                (alo < 9223372036854775807)):
                return xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + 1), None)
            else:
                return s1
        elif al_equal(op, "l.ule"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, av, 0, bhi)
                if (al_truthy(av) and
                    (not (blo is None)) and
                    (blo >= 0) and
                    (not (bhi is None)) and
                    (bhi >= 0) and
                    (bhi <= 9223372036854775807))
                else srng
            )
            if (al_truthy(bv) and (not (alo is None)) and (alo >= 0) and (not (blo is None)) and (blo >= 0)):
                return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, None)
            else:
                return s1
        elif al_equal(op, "l.ugt"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, bv, 0, (ahi - 1))
                if (al_truthy(bv) and
                    (not (alo is None)) and
                    (alo >= 0) and
                    (not (ahi is None)) and
                    (ahi >= 1) and
                    (ahi <= 9223372036854775807))
                else srng
            )
            if (al_truthy(av) and
                (not (alo is None)) and
                (alo >= 0) and
                (not (blo is None)) and
                (blo >= 0) and
                (blo < 9223372036854775807)):
                return xa_air_opt_l_dp_srng_tighten(s1, av, (blo + 1), None)
            else:
                return s1
        elif al_equal(op, "l.uge"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, bv, 0, ahi)
                if (al_truthy(bv) and
                    (not (alo is None)) and
                    (alo >= 0) and
                    (not (ahi is None)) and
                    (ahi >= 0) and
                    (ahi <= 9223372036854775807))
                else srng
            )
            if (al_truthy(av) and (not (alo is None)) and (alo >= 0) and (not (blo is None)) and (blo >= 0)):
                return xa_air_opt_l_dp_srng_tighten(s1, av, blo, None)
            else:
                return s1
        elif al_equal(op, "l.eq"):
            s1 = (
                xa_air_opt_l_dp_srng_tighten(srng, av, blo, bhi)
                if (al_truthy(av) and (not (rb is None)))
                else srng
            )
            if (al_truthy(bv) and (not (ra is None))):
                return xa_air_opt_l_dp_srng_tighten(s1, bv, alo, ahi)
            else:
                return s1
        else:
            return srng

# Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`.
# local
def xa_air_opt_l_dp_sub_key(args):
    if (pairp(args) and
        pairp(tail(args)) and
        al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
        k = xa_air_v_op_arg1(nth(1, args))
        if (al_truthy(xa_air_opt_kb_word_p(k)) and (k > -9223372036854775808)):
            return (str((0 - k)) + ":" + xa_air_v_op_arg1(head(args)))
        else:
            return None
    else:
        return None

# True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge).
# local
def xa_air_opt_l_dp_all_entry_or_be_p(ps, from_b, tid, idom):
    if (ps is None):
        return True
    elif (al_num_eq(head(ps), from_b) or al_truthy(xa_air_v_dom_p(tid, head(ps), idom))):
        return xa_air_opt_l_dp_all_entry_or_be_p(tail(ps), from_b, tid, idom)
    else:
        return None

# True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`.
def xa_air_opt_l_dp_loop_entry_p(from_b, tid, preds_m, idom):
    ps = preds_m.get(tid)
    return (
        (
            xa_air_opt_l_dp_all_entry_or_be_p(ps, from_b, tid, idom)
            if (not al_truthy(xa_air_v_dom_p(tid, from_b, idom)))
            else None
        )
        if pairp(ps)
        else None
    )

# Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
# and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
def xa_air_opt_l_dp_insts(insts: list[Any], i: int, n: int, st, gsubst, valtbl, no_tc_p, blocks, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), st, gsubst, chg]
    else:
        lsubst = al_at(st, 0)
        ubnd = al_at(st, 1)
        zext32 = al_at(st, 2)
        add1 = al_at(st, 3)
        ptr_m = al_at(st, 4)
        add_m = al_at(st, 5)
        cmp_m = al_at(st, 6)
        srng = al_at(st, 7)
        orig = al_vec_ref(insts, i)
        ins = xa_air_opt_l_dp_subst_inst(orig, gsubst, lsubst)
        sub_chg = (chg if al_truthy(chg) else al_bool((not al_eq(orig, ins))))
        dsts = xa_air_inst_dsts(ins)
        one = (pairp(dsts) and al_bool((tail(dsts) is None)))
        d0 = (xa_air_v_dst_name(head(dsts)) if al_truthy(one) else None)
        dty0 = (xa_air_v_dst_type(head(dsts)) if al_truthy(one) else "")
        dty = (dty0 if stringp(dty0) else str(dty0))
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        attrs = xa_air_inst_attrs(ins)
        facts = xa_air_inst_facts(ins)
        has_ptr = al_bool((al_len(ptr_m) > 0))
        has_add = al_bool((al_len(add_m) > 0))
        keep_ptr = (
            xa_air_opt_l_dp_noncall_nogc_p(op, attrs)
            if (al_truthy(has_ptr) or al_truthy(has_add))
            else True
        )
        keep_add = (
            keep_ptr
            if al_truthy(keep_ptr)
            else (xa_air_opt_l_dp_nogc_call_p(op, attrs) if al_truthy(no_tc_p) else None)
        )
        ptr_m0 = (ptr_m if ((not al_truthy(has_ptr)) or al_truthy(keep_ptr)) else {})
        add_m0 = (add_m if ((not al_truthy(has_add)) or al_truthy(keep_add)) else {})
        srng1 = (
            xa_air_opt_l_dp_srng_inst(d0, op, args, valtbl, srng)
            if (al_truthy(one) and al_equal(dty, "i64"))
            else srng
        )
        dp_ex = (
            xa_air_opt_dp_track_i64(d0, op, args, valtbl, ptr_m0, srng1)
            if (al_truthy(one) and al_equal(dty, "i64"))
            else None
        )
        ptr_m1 = (ptr_m0 if (dp_ex is None) else head(dp_ex))
        srng2 = (srng1 if (dp_ex is None) else tail(dp_ex))
        keep_acc = (cons(ins, acc) if al_truthy(chg) else (cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) if al_truthy(sub_chg) else None))
        if (al_truthy(one) and
            al_equal(op, "l.i64.to.ptr") and
            al_equal(dty, "ptr") and
            (facts is None) and
            (attrs is None) and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("var"))):
            pk = ("pfi:" + xa_air_v_op_arg1(head(args)))
            hit = ptr_m1.get(pk)
            if (not (hit is None)):
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng], map_put(gsubst, d0, [sym("var"), hit]), valtbl, no_tc_p, blocks, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            else:
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, map_put(ptr_m1, pk, d0), add_m0, cmp_m, srng], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        elif (al_truthy(one) and
            al_equal(op, "l.ptr.add") and
            al_equal(dty, "ptr") and
            (facts is None) and
            (attrs is None)):
            pk = xa_air_opt_l_dp_ptr_key(args)
            hit = (None if (pk is None) else ptr_m1.get(pk))
            if (not (hit is None)):
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng], map_put(gsubst, d0, [sym("var"), hit]), valtbl, no_tc_p, blocks, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            else:
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [
                    lsubst,
                    ubnd,
                    zext32,
                    add1,
                    (ptr_m1 if (pk is None) else map_put(ptr_m1, pk, d0)),
                    add_m0,
                    cmp_m,
                    srng
                ], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        elif (al_truthy(one) and
            (al_equal(op, "l.add") or al_equal(op, "l.sub")) and
            al_equal(dty, "i64") and
            (facts is None) and
            (attrs is None)):
            ak = (xa_air_opt_l_dp_add_key(args) if al_equal(op, "l.add") else xa_air_opt_l_dp_sub_key(args))
            hit = (None if (ak is None) else add_m0.get(ak))
            if (not (hit is None)):
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2], map_put(gsubst, d0, [sym("var"), hit]), valtbl, no_tc_p, blocks, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            else:
                am = (
                    xa_air_opt_l_dp_add_meta(d0, args, ubnd, zext32, add1)
                    if al_equal(op, "l.add")
                    else cons(ubnd, add1)
                )
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [
                    lsubst,
                    head(am),
                    zext32,
                    tail(am),
                    ptr_m1,
                    (add_m0 if (ak is None) else map_put(add_m0, ak, d0)),
                    cmp_m,
                    srng2
                ], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        elif (al_truthy(one) and
            al_equal(dty, "i64") and
            al_truthy(xa_air_opt_l_dp_u32_op_p(op, args, valtbl))):
            return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, map_put(zext32, d0, True), add1, ptr_m1, add_m0, cmp_m, srng2], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        elif (al_truthy(one) and al_equal(dty, "b1") and pairp(args) and pairp(tail(args))):
            a0 = head(args)
            a1 = nth(1, args)
            ub_hit = (
                (
                    (
                        (
                            (
                                lambda u, m:
                                    (al_bool((not (u is None))) and (numberp(m) and (al_bool((not f64p(m))) and al_bool((m >= u)))))
                            )(ubnd.get(xa_air_v_op_arg1(a0)), xa_air_v_op_arg1(a1))
                            if al_eq(xa_air_v_op_tag(a1), sym("imm-i"))
                            else None
                        )
                        if al_eq(xa_air_v_op_tag(a0), sym("var"))
                        else None
                    )
                    if (al_equal(op, "l.ugt") or al_equal(op, "l.ule"))
                    else None
                )
                if (al_len(ubnd) > 0)
                else None
            )
            i64_cmp = (
                (
                    (
                        (
                            xa_air_opt_l_dp_i64_op_p(a1, valtbl)
                            if al_truthy(xa_air_opt_l_dp_i64_op_p(a0, valtbl))
                            else None
                        )
                        if al_truthy(xa_air_opt_l_cmp_op_p(op))
                        else None
                    )
                    if (attrs is None)
                    else None
                )
                if (not al_truthy(ub_hit))
                else None
            )
            sev0 = (
                xa_air_opt_l_dp_eval_srng_cmp(op, a0, a1, srng)
                if (al_truthy(i64_cmp) and
                    ((al_len(srng) > 0) or
                        (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and al_eq(xa_air_v_op_tag(a1), sym("imm-i")))))
                else None
            )
            sev = (
                sym("false")
                if ((sev0 is None) and
                    al_truthy(i64_cmp) and
                    al_equal(op, "l.ult") and
                    (al_len(srng) > 0) and
                    al_truthy(xa_air_dp_ult_nonneg_add_p(a0, a1, srng, blocks, valtbl)))
                else sev0
            )
            shl3_rw = (
                None
                if (al_truthy(ub_hit) or (not (sev is None)))
                else xa_air_opt_dp_cmp_shl3(op, a0, a1, attrs, ptr_m1, blocks)
            )
            if al_truthy(ub_hit):
                truth = al_equal(op, "l.ule")
                nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth)
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, cons(sym("const"), truth)), srng], gsubst, valtbl, no_tc_p, blocks, cons(nins, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))), True)
            elif (not (sev is None)):
                truth = al_eq(sev, sym("true"))
                nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth)
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, cons(sym("const"), truth)), srng], gsubst, valtbl, no_tc_p, blocks, cons(nins, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))), True)
            elif (not (shl3_rw is None)):
                nins = xa_air_mk_inst(
                    dsts,
                    nth(0, shl3_rw),
                    [nth(1, shl3_rw), nth(2, shl3_rw)],
                    facts,
                    xa_air_inst_src(ins),
                    None
                )
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, shl3_rw), srng], gsubst, valtbl, no_tc_p, blocks, cons(nins, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))), True)
            elif ((al_len(add1) > 0) and
                (al_equal(op, "l.ge") or al_equal(op, "l.lt")) and
                (attrs is None) and
                al_eq(xa_air_v_op_tag(a1), sym("var")) and
                (xa_air_v_op_arg1(a1) in add1)):
                yv = add1.get(xa_air_v_op_arg1(a1))
                nop = ("l.gt" if al_equal(op, "l.ge") else "l.le")
                nins = xa_air_mk_inst(dsts, nop, [a0, [sym("var"), yv]], facts, xa_air_inst_src(ins), attrs)
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, [nop, a0, [sym("var"), yv]]), srng], gsubst, valtbl, no_tc_p, blocks, cons(nins, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))), True)
            elif al_truthy(i64_cmp):
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, [op, a0, a1]), srng], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            else:
                st1 = (
                    st
                    if (al_eq(ptr_m1, ptr_m) and al_eq(add_m0, add_m) and al_eq(srng2, srng))
                    else [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2]
                )
                return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, st1, gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        else:
            st1 = (
                st
                if (al_eq(ptr_m1, ptr_m) and al_eq(add_m0, add_m) and al_eq(srng2, srng))
                else [lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2]
            )
            return xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, st1, gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)

# Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments.
def xa_air_opt_l_dp_subst_bref(bref, from_, rep):
    if ((from_ is None) or
        (not al_eq(xa_air_v_op_tag(bref), sym("blk-ref"))) or
        (xa_air_v_op_arg2(bref) is None)):
        return bref
    else:
        sm = map_put({}, from_, rep)
        oargs = xa_air_v_op_arg2(bref)
        nargs = xa_air_opt_subst_ops(oargs, sm, None)
        if al_equal(nargs, oargs):
            return bref
        else:
            return [sym("blk-ref"), xa_air_v_op_arg1(bref), nargs]

# Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
# or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
def xa_air_opt_l_dp_push_edge(from_b, bref, cfg, st, in_m):
    blocks = al_at(cfg, 0)
    blkidx = al_at(cfg, 1)
    pred_cnt = al_at(cfg, 2)
    preds_m = al_at(cfg, 3)
    idom = al_at(cfg, 4)
    has_hnd = al_at(cfg, 7)
    tname = xa_air_v_op_arg1(bref)
    tid = blkidx.get(tname)
    pc = (None if (tid is None) else pred_cnt.get(tid))
    if ((not (pc is None)) and al_num_eq(pc, 1)):
        ps = xa_air_blk_params(al_vec_ref(blocks, tid))
        ea = xa_air_v_op_arg2(bref)
        st1 = (
            vec_set(st, 7, xa_air_opt_l_dp_bind_params(ps, ea, al_at(st, 7), al_at(st, 7)))
            if (pairp(ps) and pairp(ea))
            else st
        )
        return map_put(in_m, tid, st1)
    elif ((not al_truthy(has_hnd)) and
        (not (tid is None)) and
        (tid > 0) and
        (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, tid)), "handler"))) and
        al_truthy(xa_air_opt_l_dp_loop_entry_p(from_b, tid, preds_m, idom))):
        pst = xa_air_opt_l_dp_pure_st(st, al_at(cfg, 9))
        lsrng = xa_air_opt_l_dp_loop_srng(from_b, tid, cfg, al_at(pst, 7), al_at(pst, 6))
        return map_put(in_m, tid, vec_set(pst, 7, lsrng))
    else:
        return in_m

# Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
# and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
def xa_air_opt_l_dp_term(from_b, term0, st, gsubst, cfg, in_m):
    if (term0 is None):
        return [term0, in_m, None]
    else:
        lsubst = al_at(st, 0)
        srng = al_at(st, 7)
        valtbl = al_at(cfg, 5)
        rpo_pos = al_at(cfg, 6)
        term = xa_air_opt_l_dp_subst_term(term0, gsubst, lsubst)
        op = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        tchg0 = al_bool((not al_eq(term, term0)))
        if (al_equal(op, "jump") and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref"))):
            return [term, xa_air_opt_l_dp_push_edge(from_b, head(args), cfg, st, in_m), tchg0]
        elif (al_equal(op, "br") and
            pairp(args) and
            pairp(tail(args)) and
            pairp(tail(tail(args))) and
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("blk-ref"))):
            cn = xa_air_v_op_arg1(head(args))
            cinfo = (al_at(st, 6)).get(cn)
            tref = nth(1, args)
            fref = nth(2, args)
            tn = xa_air_v_op_arg1(tref)
            fn = xa_air_v_op_arg1(fref)
            if (pairp(cinfo) and al_eq(head(cinfo), sym("const"))):
                picked = (tref if al_truthy(tail(cinfo)) else fref)
                nt = xa_air_mk_term("jump", [picked], xa_air_term_src(term), xa_air_term_attrs(term))
                return [nt, xa_air_opt_l_dp_push_edge(from_b, picked, cfg, st, in_m), True]
            elif al_equal(tn, fn):
                if al_equal(xa_air_v_op_arg2(tref), xa_air_v_op_arg2(fref)):
                    nt = xa_air_mk_term("jump", [tref], xa_air_term_src(term), xa_air_term_attrs(term))
                    return [nt, xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m), True]
                else:
                    return [term, xa_air_opt_l_dp_push_edge(from_b, [sym("blk-ref"), tn, None], cfg, st, in_m), tchg0]
            elif (pairp(cinfo) and (al_equal(head(cinfo), "l.eq") or al_equal(head(cinfo), "l.ne"))):
                eq_on_true = al_equal(head(cinfo), "l.eq")
                ep = xa_air_opt_l_dp_eq_pair(nth(1, cinfo), nth(2, cinfo), valtbl, rpo_pos)
                sr_t = xa_air_opt_l_dp_srng_edge(cinfo, True, valtbl, srng)
                sr_f = xa_air_opt_l_dp_srng_edge(cinfo, None, valtbl, srng)
                pm104 = xa_air_opt_dp_sub104_edge(cinfo, al_at(st, 4))
                st_t0 = (
                    lambda s0:
                        (vec_set(s0, 4, pm104) if (al_truthy(eq_on_true) and (not al_eq(pm104, al_at(st, 4)))) else s0)
                )(vec_set(st, 7, sr_t))
                st_f0 = (
                    lambda s0:
                        (
                            vec_set(s0, 4, pm104)
                            if ((not al_truthy(eq_on_true)) and (not al_eq(pm104, al_at(st, 4))))
                            else s0
                        )
                )(vec_set(st, 7, sr_f))
                st_t = (
                    vec_set(st_t0, 0, map_put(lsubst, head(ep), tail(ep)))
                    if (al_truthy(eq_on_true) and (not (ep is None)))
                    else st_t0
                )
                st_f = (
                    vec_set(st_f0, 0, map_put(lsubst, head(ep), tail(ep)))
                    if ((not al_truthy(eq_on_true)) and (not (ep is None)))
                    else st_f0
                )
                ntref = (
                    xa_air_opt_l_dp_subst_bref(tref, head(ep), tail(ep))
                    if (al_truthy(eq_on_true) and (not (ep is None)))
                    else tref
                )
                nfref = (
                    xa_air_opt_l_dp_subst_bref(fref, head(ep), tail(ep))
                    if ((not al_truthy(eq_on_true)) and (not (ep is None)))
                    else fref
                )
                nt = (
                    term
                    if (al_eq(ntref, tref) and al_eq(nfref, fref))
                    else xa_air_mk_term("br", [head(args), ntref, nfref], xa_air_term_src(term), xa_air_term_attrs(term))
                )
                in1 = xa_air_opt_l_dp_push_edge(from_b, ntref, cfg, st_t, in_m)
                in2 = xa_air_opt_l_dp_push_edge(from_b, nfref, cfg, st_f, in1)
                return [nt, in2, (tchg0 if al_truthy(tchg0) else al_bool((not al_eq(nt, term))))]
            elif pairp(cinfo):
                sr_t = xa_air_opt_l_dp_srng_edge(cinfo, True, valtbl, srng)
                sr_f = xa_air_opt_l_dp_srng_edge(cinfo, None, valtbl, srng)
                ub_t = (
                    (
                        lambda vn:
                            (
                                lambda k:
                                    (
                                        lambda u:
                                            (map_put(al_at(st, 1), vn, u) if (u >= 0) else al_at(st, 1))
                                    )(((k - 1) if (al_equal(head(cinfo), "l.ult") and
                                            numberp(k) and
                                            (not f64p(k)) and
                                            (k >= 1) and
                                            (k <= 4294967295)) else (k if (al_equal(head(cinfo), "l.ule") and
                                            numberp(k) and
                                            (not f64p(k)) and
                                            (k >= 0) and
                                            (k <= 4294967294)) else -1)))
                            )(xa_air_v_op_arg1(nth(2, cinfo)))
                    )(xa_air_v_op_arg1(nth(1, cinfo)))
                    if ((al_equal(head(cinfo), "l.ult") or al_equal(head(cinfo), "l.ule")) and
                        al_eq(xa_air_v_op_tag(nth(1, cinfo)), sym("var")) and
                        al_eq(xa_air_v_op_tag(nth(2, cinfo)), sym("imm-i")) and
                        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(nth(1, cinfo)), valtbl)))
                    else al_at(st, 1)
                )
                st_t = [al_at(st, 0), ub_t, al_at(st, 2), al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 6), sr_t]
                st_f = vec_set(st, 7, sr_f)
                in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st_t, in_m)
                in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st_f, in1)
                return [term, in2, tchg0]
            else:
                in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m)
                in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st, in1)
                return [term, in2, tchg0]
        else:
            return [term, in_m, tchg0]

# RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance.
def xa_air_opt_l_dp_rpo(rpo, cfg, in_m, exit_m, gsubst, edits, cfg_chg):
    if (rpo is None):
        return [edits, cfg_chg]
    else:
        b = head(rpo)
        blocks = al_at(cfg, 0)
        idom = al_at(cfg, 4)
        valtbl = al_at(cfg, 5)
        no_tc_p = al_at(cfg, 8)
        blk = al_vec_ref(blocks, b)
        st00 = in_m.get(b)
        st0 = (st00 if (not (st00 is None)) else ((
            lambda id:
                (
                    lambda pst:
                        (xa_air_opt_l_dp_empty_st() if (pst is None) else xa_air_opt_l_dp_pure_st(pst, al_at(cfg, 9)))
                )((None if (id is None) else exit_m.get(id)))
        )(idom.get(b)) if ((b > 0) and
            (not al_truthy(al_at(cfg, 7))) and
            (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))) else xa_air_opt_l_dp_empty_st()))
        insts = xa_air_blk_insts(blk)
        ir = xa_air_opt_l_dp_insts(insts, 0, al_len(insts), st0, gsubst, valtbl, no_tc_p, blocks, None, None)
        st1 = nth(1, ir)
        gsubst1 = nth(2, ir)
        tr = xa_air_opt_l_dp_term(b, xa_air_blk_term(blk), st1, gsubst1, cfg, in_m)
        bchg = al_or(nth(3, ir), lambda: nth(2, tr))
        nt = nth(0, tr)
        fc = (
            al_bool((not (xa_air_blk_term(blk) is None))) and
            al_bool((not al_equal(str(xa_air_term_op(xa_air_blk_term(blk))), str(xa_air_term_op(nt)))))
        )
        nedits = (
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nt,
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(bchg)
            else edits
        )
        return xa_air_opt_l_dp_rpo(tail(rpo), cfg, nth(1, tr), map_put(exit_m, b, st1), gsubst1, nedits, (cfg_chg if al_truthy(cfg_chg) else fc))

# AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`).
def xa_air_opt_l_dom_prop_fn(fn):
    attrs = xa_air_fn_attrs(fn)
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if (al_num_eq(nb, 0) or
        (al_num_eq(nb, 1) and (al_len(xa_air_blk_insts(blocks[0])) < 2)) or
        (not (al_truthy(xa_air_v_has_attr_p(attrs, "loop-opt")) or
            al_truthy(xa_air_v_has_attr_p(attrs, "no-tc")) or
            al_truthy(xa_air_v_has_attr_p(attrs, "noguard"))))):
        return fn
    else:
        blkidx = xa_air_fn_blkidx(fn)
        valtbl = xa_air_fn_valtbl(fn)
        has_hnd = (None if (nb <= 1) else xa_air_opt_has_handler_p(blocks, 0, nb))
        pri = ([{}, [0], map_put({}, 0, 0)] if (nb <= 1) else xa_air_opt_blks_pri(blocks, blkidx))
        preds_m = nth(0, pri)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        rpo_pos = xa_air_opt_build_rpo_num(rpo, 0, {})
        pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, blkidx, {})
        no_tc_p = xa_air_v_has_attr_p(attrs, "no-tc")
        nogc_notc_p = (xa_air_opt_l_dp_fn_nogc_p(blocks, 0, nb) if al_truthy(no_tc_p) else None)
        cfg = [blocks, blkidx, pred_cnt, preds_m, idom, valtbl, rpo_pos, has_hnd, no_tc_p, nogc_notc_p]
        res = xa_air_opt_l_dp_rpo(rpo, cfg, {}, {}, {}, {}, None)
        edits = nth(0, res)
        if al_num_eq(al_len(edits), 0):
            return fn
        else:
            nfn = xa_air_opt_rebuild_fn_bi(fn, xa_air_opt_h_merge_blks(blocks, 0, nb, edits, None), blkidx)
            if al_truthy(nth(1, res)):
                return xa_air_opt_l_cfg_dce(nfn)
            else:
                return nfn

