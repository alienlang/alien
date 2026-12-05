# [Alien pure view (python) | 591 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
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

# Walk two persistent update logs down to their lowest common ancestor (bounded step cap).
def xa_air_opt_lca_walk(l1, d1: int, l2, d2: int, k1s: XaAirOptStrList, k2m: XaAirOptStrSet, steps: int) -> list[Any]:
    if al_eq(l1, l2):
        return [True, l1, d1, k1s, k2m]
    elif (steps >= 512):
        return [None, None, 0, None, None]
    elif (d1 > d2):
        return xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2, d2, cons(l1[0], k1s), k2m, al_wrap((steps + 1)))
    elif (d2 > d1):
        return xa_air_opt_lca_walk(l1, d1, l2[2], al_wrap((d2 - 1)), k1s, map_put(k2m, l2[0], True), al_wrap((steps + 1)))
    else:
        return xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2[2], al_wrap((d2 - 1)), cons(l1[0], k1s), map_put(k2m, l2[0], True), al_wrap((steps + 1)))

# Intersects only the delta keys modified since the LCA of two persistent fact-maps.
def xa_air_opt_fmap_inter_delta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (k1s is None):
        return acc
    else:
        vn = head(k1s)
        if ((not (vn in k2m)) or (vn in seen)):
            return xa_air_opt_fmap_inter_delta(tail(k1s), k2m, seen, m1, m2, acc)
        else:
            nseen = map_put(seen, vn, True)
            fl1 = m1.get(vn)
            fl2 = m2.get(vn)
            if ((fl1 is None) or (fl2 is None)):
                return xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)
            else:
                common = xa_air_opt_facts_inter_loop(fl1, fl2, None)
                cur = xa_air_opt_fmap_get(acc, vn)
                if ((common is None) or al_equal(common, cur)):
                    return xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)
                else:
                    return xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, xa_air_opt_fmap_put(acc, vn, common))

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
                lca = xa_air_opt_lca_walk(fm1[1], d1, fm2[1], d2, None, {}, 0)
                if al_truthy(nth(0, lca)):
                    blog = nth(1, lca)
                    bd = nth(2, lca)
                    k1s = nth(3, lca)
                    k2m = nth(4, lca)
                    base = (xa_air_opt_fmap_empty() if (blog is None) else [blog[1], blog, bd])
                    if ((k1s is None) or al_num_eq(al_len(k2m), 0)):
                        return base
                    else:
                        return xa_air_opt_fmap_inter_delta(k1s, k2m, {}, m1, m2, base)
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
def xa_air_opt_pmap_inter_delta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: dict[Any, Any], m2: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (k1s is None):
        return acc
    else:
        k = head(k1s)
        if ((not (k in k2m)) or (k in seen)):
            return xa_air_opt_pmap_inter_delta(tail(k1s), k2m, seen, m1, m2, acc)
        else:
            nseen = map_put(seen, k, True)
            h1 = xa_sb_get(k, m1)
            h2 = xa_sb_get(k, m2)
            if ((not (h1 is None)) and (not (h2 is None)) and al_equal(tail(h1), tail(h2))):
                return xa_air_opt_pmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
            else:
                return xa_air_opt_pmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)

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
                lca = xa_air_opt_lca_walk(pm1[1], d1, pm2[1], d2, None, {}, 0)
                if al_truthy(nth(0, lca)):
                    blog = nth(1, lca)
                    bd = nth(2, lca)
                    k1s = nth(3, lca)
                    k2m = nth(4, lca)
                    base = (xa_air_opt_pmap_empty() if (blog is None) else [blog[1], blog, bd])
                    if ((k1s is None) or al_num_eq(al_len(k2m), 0)):
                        return base
                    else:
                        return xa_air_opt_pmap_inter_delta(k1s, k2m, {}, m1, m2, base)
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
        ia = (tail(ins) if pairp(ins) else None)
        ib = (tail(ia) if pairp(ia) else None)
        ic = (tail(ib) if pairp(ib) else None)
        args = (head(ic) if pairp(ic) else None)
        id = (tail(ic) if pairp(ic) else None)
        facts = (head(id) if pairp(id) else None)
        nargs = xa_air_opt_subst_ops_if_changed(args, args, subst)
        nfacts = (
            xa_air_opt_subst_facts(facts, subst, None)
            if (pairp(facts) and al_truthy(xa_air_opt_subst_facts_need_p(facts, subst)))
            else facts
        )
        if (al_eq(nargs, args) and al_eq(nfacts, facts)):
            return ins
        else:
            op = (head(ib) if pairp(ib) else None)
            ie = (tail(id) if pairp(id) else None)
            ig = (tail(ie) if pairp(ie) else None)
            kept_args = (
                cons(head(args), tail(nargs))
                if ((not al_eq(args, nargs)) and
                    pairp(nargs) and
                    (al_equal(op, "h.refine") or al_eq(op, sym("h.refine"))) and
                    (not al_eq(xa_air_v_op_tag(head(nargs)), sym("var"))))
                else nargs
            )
            return xa_air_mk_inst(
                (head(ia) if pairp(ia) else None),
                op,
                kept_args,
                nfacts,
                (head(ie) if pairp(ie) else None),
                (head(ig) if pairp(ig) else None)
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
# local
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

# Finalizes deferred copy/elision substitutions across every instruction and terminator in a block vector.
def xa_air_opt_apply_subst_blks(blocks, b, nb, subst, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        term = (head(be) if pairp(be) else None)
        bf = (tail(be) if pairp(be) else None)
        ninsts = xa_air_opt_subst_insts_if_changed(insts, 0, al_len(insts), subst)
        nterm = xa_air_opt_subst_term(term, subst)
        nblk = (
            blk
            if (al_eq(ninsts, insts) and al_eq(nterm, term))
            else xa_air_mk_blk(
                (head(ba) if pairp(ba) else None),
                (head(bb) if pairp(bb) else None),
                (head(bc) if pairp(bc) else None),
                ninsts,
                nterm,
                (head(bf) if pairp(bf) else None)
            )
        )
        return xa_air_opt_apply_subst_blks(blocks, al_wrap((b + 1)), nb, subst, cons(nblk, acc))

# Rebuild valtbl, valord, blkidx cleanly from blocks vector
# Registers a block's SSA parameters into the rebuilt value table and declaration-order list.
def xa_air_opt_reg_params_vt(params, blk_id, valtbl, valord_rev, vid):
    if (params is None):
        return [valtbl, valord_rev, vid]
    else:
        p = head(params)
        pname = nth(0, p)
        pty = nth(1, p)
        pfacts = nth(2, p)
        return xa_air_opt_reg_params_vt(tail(params), blk_id, map_put(valtbl, pname, [vid, pty, pfacts, blk_id, -1, "param"]), cons(pname, valord_rev), al_wrap((vid + 1)))

# Registers an instruction's destination SSA values into the rebuilt value table with def coordinates.
def xa_air_opt_reg_dsts_vt(dsts, op, facts, blk_id, idx, valtbl, valord_rev, vid):
    if (dsts is None):
        return [valtbl, valord_rev, vid]
    else:
        d = head(dsts)
        dname = nth(0, d)
        dty = nth(1, d)
        return xa_air_opt_reg_dsts_vt(tail(dsts), op, facts, blk_id, idx, map_put(valtbl, dname, [vid, dty, facts, blk_id, idx, op]), cons(dname, valord_rev), al_wrap((vid + 1)))

# Scans a block's instruction vector to populate the rebuilt value table and value-order list,
# inlining the common 0-dst and 1-dst cases to avoid per-instruction helper tuple allocation and walking
# the air-inst spine once for dsts, op and facts instead of once per accessor call.
# local
def xa_air_opt_reg_insts_vt(insts: list[Any], i: int, n: int, blk_id: int, valtbl, valord_rev, vid):
    if (i >= n):
        return [valtbl, valord_rev, vid]
    else:
        ins = al_vec_ref(insts, i)
        ia = (tail(ins) if pairp(ins) else None)
        dsts = (head(ia) if pairp(ia) else None)
        if (dsts is None):
            return xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, valtbl, valord_rev, vid)
        else:
            ib = (tail(ia) if pairp(ia) else None)
            op = (head(ib) if pairp(ib) else None)
            ic = (tail(ib) if pairp(ib) else None)
            id = (tail(ic) if pairp(ic) else None)
            facts = (head(id) if pairp(id) else None)
            if (tail(dsts) is None):
                d = head(dsts)
                dname = nth(0, d)
                dty = nth(1, d)
                return xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, map_put(valtbl, dname, [vid, dty, facts, blk_id, i, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
            else:
                st = xa_air_opt_reg_dsts_vt(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid)
                return xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))

# Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
def xa_air_opt_rebuild_blks_loop(blocks, b, nb, blk_acc, valtbl, valord_rev, vid, blkidx):
    if (b >= nb):
        return [xa_air_list_to_vec(reverse(blk_acc)), valtbl, reverse(valord_rev), blkidx]
    else:
        blk0 = al_vec_ref(blocks, b)
        ba = (tail(blk0) if pairp(blk0) else None)
        bid = (head(ba) if pairp(ba) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bname = (head(bb) if pairp(bb) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bparams = (head(bc) if pairp(bc) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        nblk = (
            blk0
            if al_num_eq(bid, b)
            else xa_air_mk_blk(
                b,
                bname,
                bparams,
                insts,
                (head(be) if pairp(be) else None),
                (lambda bf: (head(bf) if pairp(bf) else None))((tail(be) if pairp(be) else None))
            )
        )
        nblkidx = map_put(blkidx, bname, b)
        stp = xa_air_opt_reg_params_vt(bparams, b, valtbl, valord_rev, vid)
        sti = xa_air_opt_reg_insts_vt(insts, 0, al_len(insts), b, nth(0, stp), nth(1, stp), nth(2, stp))
        return xa_air_opt_rebuild_blks_loop(blocks, al_wrap((b + 1)), nb, cons(nblk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)

# Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
def xa_air_opt_rebuild_fn(fn, blocks):
    bi = xa_air_opt_rebuild_blks_loop(blocks, 0, al_len(blocks), None, {}, None, 0, {})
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
# `(valtbl valord)`, or nil as soon as a block's id differs from its index. Walks the air-blk spine once for
# id, params and insts.
def xa_air_opt_rebuild_vt_loop(blocks, b: int, nb: int, valtbl, valord_rev, vid: int):
    if (b >= nb):
        return [valtbl, reverse(valord_rev)]
    else:
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        if (not al_equal((head(ba) if pairp(ba) else None), b)):
            return None
        else:
            bb = (tail(ba) if pairp(ba) else None)
            bc = (tail(bb) if pairp(bb) else None)
            bparams = (head(bc) if pairp(bc) else None)
            bd = (tail(bc) if pairp(bc) else None)
            insts = (head(bd) if pairp(bd) else None)
            stp = xa_air_opt_reg_params_vt(bparams, b, valtbl, valord_rev, vid)
            sti = xa_air_opt_reg_insts_vt(insts, 0, al_len(insts), b, nth(0, stp), nth(1, stp), nth(2, stp))
            return xa_air_opt_rebuild_vt_loop(blocks, al_wrap((b + 1)), nb, nth(0, sti), nth(1, sti), nth(2, sti))

# xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
# valtbl and valord, falling back to the full rebuild when a block id does not match its position.
def xa_air_opt_rebuild_fn_bi(fn, blocks, blkidx):
    vr = xa_air_opt_rebuild_vt_loop(blocks, 0, al_len(blocks), {}, None, 0)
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
# local
def xa_air_opt_rpo_has_hcase_p(rpo, blocks: list[Any]) -> bool:
    if (rpo is None):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, head(rpo)))
        if al_truthy(xa_air_opt_insts_has_hcase_p(insts, 0, al_len(insts))):
            return True
        else:
            return xa_air_opt_rpo_has_hcase_p(tail(rpo), blocks)

# Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
def xa_air_opt_has_handler_p(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bd = (tail(bc) if pairp(bc) else None)
        be = (tail(bd) if pairp(bd) else None)
        bf = (tail(be) if pairp(be) else None)
        if al_truthy(xa_air_opt_tags_has_p((head(bf) if pairp(bf) else None), "handler")):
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
def xa_air_opt_build_rpo_num(rpo, idx, m):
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
# local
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

# Successor-list vector and predecessor map of blocks `b` down to 0, built like xa-air-v-build-cfg-desc (terminator then
# handler edges, unique successors in first-seen order, predecessors in ascending block order).
def xa_air_opt_pri_loop(blocks, b: int, blkidx, succ_acc, preds_m):
    if (b < 0):
        return cons(xa_air_list_to_vec(succ_acc), preds_m)
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        insts = xa_air_blk_insts(blk)
        cres = xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, None)
        alledges = (tedges if (cres is None) else xa_append_fast(tedges, head(cres)))
        succs = xa_air_v_edges_to_succs(alledges, None)
        return xa_air_opt_pri_loop(blocks, al_wrap((b - 1)), blkidx, cons(succs, succ_acc), xa_air_v_add_preds(b, succs, preds_m))

# `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
# edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
def xa_air_opt_blks_pri(blocks, blkidx):
    nb = al_len(blocks)
    if (nb > xa_air_opt_dense_cap()):
        cr = xa_air_opt_blks_cfg_rpo(blocks, blkidx)
        return [nth(2, nth(0, cr)), nth(1, cr), nth(3, cr)]
    else:
        sp = xa_air_opt_pri_loop(blocks, al_wrap((nb - 1)), blkidx, None, {})
        preds_m = tail(sp)
        rpo = xa_air_opt_rpo_dense(blocks, blkidx, True, head(sp))
        idom = xa_air_v_compute_idom_loop(rpo, preds_m, map_put({}, 0, 0), xa_air_opt_build_rpo_num(rpo, 0, {}))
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
        ba = (tail(blk0) if pairp(blk0) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bname = (head(bb) if pairp(bb) else None)
        nblk = (
            blk0
            if al_num_eq(b, next_id)
            else (
                lambda bc:
                    (
                        lambda bd:
                            (
                                lambda be:
                                    (
                                        lambda bf:
                                            xa_air_mk_blk(
                                                next_id,
                                                bname,
                                                (head(bc) if pairp(bc) else None),
                                                (head(bd) if pairp(bd) else None),
                                                (head(be) if pairp(be) else None),
                                                (head(bf) if pairp(bf) else None)
                                            )
                                    )((tail(be) if pairp(be) else None))
                            )((tail(bd) if pairp(bd) else None))
                    )((tail(bc) if pairp(bc) else None))
            )((tail(bb) if pairp(bb) else None))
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
def xa_air_opt_inst_eff_with_info(inst: list[Any], info: list[Any]) -> int:
    attrs = xa_air_inst_attrs(inst)
    op_eff = xa_air_v_op_eff(info)
    if (attrs is None):
        return op_eff
    else:
        return (op_eff | tail(xa_air_v_attr_eff_mask(attrs, 0, None)))

# Computes base and explicit effects; unknown opcodes conservatively have every effect.
def xa_air_opt_inst_eff_mask(inst: list[Any]) -> int:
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
def xa_air_opt_dce_droppable_p(inst: list[Any], uses_m: XaAirOptUseMap) -> bool:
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
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        term = (head(be) if pairp(be) else None)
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

# Fact matching & disjointness helpers for H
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

# Retrieves known facts for an AIR-H operand from the fact-map or directly from immediate tags.
def xa_air_opt_h_op_facts(opnd, fm):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("var")):
            return xa_air_opt_fmap_get(fm, nth(1, opnd))
        elif al_eq(tag, sym("imm-nil")):
            return [["tag", 7]]
        elif (al_eq(tag, sym("imm-t")) or al_eq(tag, sym("imm-sym"))):
            return [["kind", "symbol"]]
        else:
            return None

# Seeds a block's entry fact-map with facts already annotated on its SSA block parameters.
def xa_air_opt_h_seed_params(params, fm):
    if (params is None):
        return fm
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        pf = xa_air_v_param_facts(p)
        return xa_air_opt_h_seed_params(tail(params), xa_air_opt_fmap_add_list(fm, nm, pf))

# Filter unreachable predecessors only when the rank map is supplied. The CFG already deduplicates edges.
# local
def xa_air_opt_h_filter_rpreds(preds, rpo_num, acc):
    if (preds is None):
        return reverse(acc)
    else:
        p = head(preds)
        return xa_air_opt_h_filter_rpreds(tail(preds), rpo_num, (cons(p, acc) if al_truthy(xa_air_opt_rn_has(rpo_num, p)) else acc))

# The common fully reachable CFG can share its predecessor list directly.
# local
def xa_air_opt_h_rpreds(preds, rpo_num):
    if ((rpo_num is None) or (preds is None)):
        return preds
    elif (tail(preds) is None):
        if al_truthy(xa_air_opt_rn_has(rpo_num, head(preds))):
            return preds
        else:
            return None
    else:
        return xa_air_opt_h_filter_rpreds(preds, rpo_num, None)

# Checks whether every reachable predecessor has finished single-pass RPO fact propagation.
def xa_air_opt_h_all_done_p(preds, done_m):
    if (preds is None):
        return True
    elif (not (head(preds) in done_m)):
        return None
    else:
        return xa_air_opt_h_all_done_p(tail(preds), done_m)

# Read a saved block exit or pre-catch field. An unprocessed predecessor has no snapshot.
# local
def xa_air_opt_h_exit_field(exits, block, field):
    snapshot = exits.get(block)
    if (snapshot is None):
        return None
    else:
        return al_vec_ref(snapshot, field)

# Intersects exit fact-maps across all reachable predecessors of a CFG merge block.
def xa_air_opt_h_inter_preds_fm(preds, exit_m, acc):
    if (preds is None):
        return acc
    else:
        pf = xa_air_opt_h_exit_field(exit_m, head(preds), 0)
        return xa_air_opt_h_inter_preds_fm(tail(preds), exit_m, xa_air_opt_fmap_inter(acc, pf))

# Intersects exit checked-value maps across all reachable predecessors so reused checks dominate the join.
def xa_air_opt_h_inter_preds_chk(preds, exits, acc):
    if (preds is None):
        return acc
    else:
        pc = xa_air_opt_h_exit_field(exits, head(preds), 1)
        return xa_air_opt_h_inter_preds_chk(tail(preds), exits, xa_air_opt_fmap_inter(acc, pc))

# Projects incoming branch-argument facts from one predecessor onto the target block's parameter names.
def xa_air_opt_h_edge_param_facts(arg_ops, bparams, pred_fm, acc_m):
    if ((arg_ops is None) or (bparams is None)):
        return acc_m
    else:
        bp = head(bparams)
        bnm = xa_air_v_param_name(bp)
        af = xa_air_opt_h_op_facts(head(arg_ops), pred_fm)
        return xa_air_opt_h_edge_param_facts(tail(arg_ops), tail(bparams), pred_fm, (acc_m if (af is None) else map_put(acc_m, bnm, af)))

# Intersects incoming edge-argument fact maps across multiple predecessors for each block parameter.
def xa_air_opt_h_inter_param_maps(bparams, m1, m2, acc):
    if (bparams is None):
        return acc
    else:
        bnm = xa_air_v_param_name(head(bparams))
        fl1 = m1.get(bnm)
        fl2 = m2.get(bnm)
        if ((fl1 is None) or (fl2 is None)):
            return xa_air_opt_h_inter_param_maps(tail(bparams), m1, m2, acc)
        else:
            common = xa_air_opt_facts_inter_loop(fl1, fl2, None)
            return xa_air_opt_h_inter_param_maps(tail(bparams), m1, m2, (acc if (common is None) else map_put(acc, bnm, common)))

# Collects and intersects incoming branch-argument facts across all non-handler incoming edges.
def xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, cur, has_any):
    if (in_edges is None):
        if al_truthy(has_any):
            return cur
        else:
            return {}
    else:
        ed = head(in_edges)
        pred = head(ed)
        arg_ops = nth(1, ed)
        handler_p = nth(2, ed)
        pfm = xa_air_opt_h_exit_field(exit_m, pred, 0)
        if (al_truthy(handler_p) or (arg_ops is None)):
            return {}
        elif (pfm is None):
            return xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, cur, has_any)
        else:
            pm = xa_air_opt_h_edge_param_facts(arg_ops, bparams, pfm, {})
            if (has_any is None):
                return xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, pm, True)
            else:
                return xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, xa_air_opt_h_inter_param_maps(bparams, cur, pm, {}), True)

# Installs intersected incoming edge-argument facts for a block's parameters into its entry fact-map.
def xa_air_opt_h_apply_edge_pfacts(bparams, pm, fm):
    if (bparams is None):
        return fm
    else:
        bnm = xa_air_v_param_name(head(bparams))
        fl = pm.get(bnm)
        return xa_air_opt_h_apply_edge_pfacts(tail(bparams), pm, (fm if (fl is None) else xa_air_opt_fmap_add_list(fm, bnm, fl)))

# Propagates (kind pair) up the h.car/h.cdr provenance chain once a child value is proven non-nil.
def xa_air_opt_h_add_carcdr_parents(v, carcdr_m, fm, steps):
    if ((steps >= 16) or al_num_eq(al_len(carcdr_m), 0)):
        return fm
    else:
        p = carcdr_m.get(v)
        if (p is None):
            return fm
        else:
            return xa_air_opt_h_add_carcdr_parents(p, carcdr_m, xa_air_opt_fmap_add(fm, p, ["kind", "pair"]), al_wrap((steps + 1)))

# Refines a single-predecessor block's entry fact-map along the true edge of an h.is or h.null? branch,
# records internal `non-nil` along the false edge of an h.null? branch, propagates (kind pair) up any h.car/h.cdr
# provenance chain when a value is proven non-nil, and on the true edge of `h.eq a b` shares each operand's type
# facts with the other.
def xa_air_opt_h_branch_edge_fact(pred_blk, cur_bname, cond_m, carcdr_m, fm):
    term = xa_air_blk_term(pred_blk)
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br")):
        targs = xa_air_term_args(term)
        c_op = nth(0, targs)
        t_ref = nth(1, targs)
        f_ref = nth(2, targs)
        t_name = xa_air_v_op_arg1(t_ref)
        f_name = xa_air_v_op_arg1(f_ref)
        if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and (not al_equal(t_name, f_name))):
            ci = cond_m.get(xa_air_v_op_arg1(c_op))
            if (ci is None):
                return fm
            elif al_equal(cur_bname, t_name):
                if al_eq(head(ci), sym("is")):
                    kf = xa_air_opt_h_kind_to_fact(nth(1, ci))
                    vn = nth(2, ci)
                    if (kf is None):
                        return fm
                    else:
                        fm1 = xa_air_opt_fmap_add(fm, vn, kf)
                        if al_truthy(xa_air_opt_h_facts_non_nil_p([kf])):
                            return xa_air_opt_h_add_carcdr_parents(vn, carcdr_m, fm1, 0)
                        else:
                            return fm1
                elif al_eq(head(ci), sym("null")):
                    return xa_air_opt_fmap_add(fm, nth(1, ci), ["tag", 7])
                elif al_eq(head(ci), sym("eq")):
                    return xa_air_opt_h_eq_edge_facts(fm, carcdr_m, nth(1, ci), nth(2, ci))
                else:
                    return fm
            elif (al_equal(cur_bname, f_name) and al_eq(head(ci), sym("null"))):
                vn = nth(1, ci)
                fm1 = xa_air_opt_fmap_add(fm, vn, "non-nil")
                return xa_air_opt_h_add_carcdr_parents(vn, carcdr_m, fm1, 0)
            else:
                return fm
        else:
            return fm
    else:
        return fm

# Keeps only representation facts (fix, kind, tag, non-nil) that hold for every word identical to a value.
def xa_air_opt_h_type_facts(flist, acc):
    if (flist is None):
        return acc
    else:
        f = head(flist)
        return xa_air_opt_h_type_facts(tail(flist), (
            cons(f, acc)
            if (al_equal(f, "fix") or
                al_equal(f, "non-nil") or
                (pairp(f) and (al_equal(head(f), "kind") or al_equal(head(f), "tag"))))
            else acc
        ))

# True edge of `h.eq a b`: both operands are the same word, so each var operand inherits the other's representation
# facts, and a non-nil operand proves pair sources along both operands' h.car/h.cdr provenance chains.
def xa_air_opt_h_eq_edge_facts(fm, carcdr_m, a_op, b_op):
    af = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(a_op, fm), None)
    bf = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(b_op, fm), None)
    an = (xa_air_v_op_arg1(a_op) if al_eq(xa_air_v_op_tag(a_op), sym("var")) else None)
    bn = (xa_air_v_op_arg1(b_op) if al_eq(xa_air_v_op_tag(b_op), sym("var")) else None)
    fm1 = (fm if (an is None) else xa_air_opt_fmap_add_list(fm, an, bf))
    fm2 = (fm1 if (bn is None) else xa_air_opt_fmap_add_list(fm1, bn, af))
    if (al_truthy(xa_air_opt_h_facts_non_nil_p(af)) or al_truthy(xa_air_opt_h_facts_non_nil_p(bf))):
        fm3 = (fm2 if (an is None) else xa_air_opt_h_add_carcdr_parents(an, carcdr_m, fm2, 0))
        if (bn is None):
            return fm3
        else:
            return xa_air_opt_h_add_carcdr_parents(bn, carcdr_m, fm3, 0)
    else:
        return fm2

# Records the branch-condition descriptor of an `h.eq` result (keyed by its own SSA name, like the h.is and h.null?
# descriptors) so its true edge can share facts between the operands.
def xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args):
    if (stringp(d0) and
        al_num_eq(al_len(opstr), 4) and
        al_equal(opstr, "h.eq") and
        pairp(args) and
        pairp(tail(args)) and
        (al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) or
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))):
        return map_put(cond_m, d0, [sym("eq"), nth(0, args), nth(1, args)])
    else:
        return cond_m

# Maps known call.rt runtime primitive names to their statically guaranteed return kind/fixnum fact.
def xa_air_opt_h_rt_proven_fact(rtn):
    if (al_equal(rtn, "rt_b_f64") or
        al_equal(rtn, "rt_b_f64_add") or
        al_equal(rtn, "rt_b_f64_sub") or
        al_equal(rtn, "rt_b_f64_mul") or
        al_equal(rtn, "rt_b_f64_div") or
        al_equal(rtn, "rt_b_f64_sqrt") or
        al_equal(rtn, "rt_f64_box") or
        al_equal(rtn, "rt_b_f64_vec_ref") or
        al_equal(rtn, "rt_b_f64_vec_sum") or
        al_equal(rtn, "rt_b_f64_vec_dot")):
        return ["kind", "f64"]
    elif (al_equal(rtn, "rt_b_f64_to_str") or
        al_equal(rtn, "rt_b_number_to_string") or
        al_equal(rtn, "rt_b_substring") or
        al_equal(rtn, "rt_b_str") or
        al_equal(rtn, "rt_b_string_downcase") or
        al_equal(rtn, "rt_b_string_append") or
        al_equal(rtn, "rt_str_append2") or
        al_equal(rtn, "rt_b_symbol_to_string") or
        al_equal(rtn, "rt_b_string_ref") or
        al_equal(rtn, "rt_b_string_join") or
        al_equal(rtn, "rt_b_slice_to_string") or
        al_equal(rtn, "rt_b_format_sexp") or
        al_equal(rtn, "rt_b_sha256") or
        al_equal(rtn, "rt_str_range_to_str") or
        al_equal(rtn, "rt_b_mmap_file") or
        al_equal(rtn, "rt_b_read_file") or
        al_equal(rtn, "rt_b_bytes_concat")):
        return ["kind", "string"]
    elif (al_equal(rtn, "rt_b_string_length") or
        al_equal(rtn, "rt_b_vec_len") or
        al_equal(rtn, "rt_b_char_code") or
        al_equal(rtn, "rt_b_char_code_at") or
        al_equal(rtn, "rt_b_map_len") or
        al_equal(rtn, "rt_b_f64_vec_len") or
        al_equal(rtn, "rt_b_len") or
        al_equal(rtn, "rt_b_length") or
        al_equal(rtn, "rt_b_string_find") or
        al_equal(rtn, "rt_b_bytes_skip_ws") or
        al_equal(rtn, "rt_b_bytes_scan_atom") or
        al_equal(rtn, "rt_b_bytes_find_byte") or
        al_equal(rtn, "rt_b_bytes_u32_at")):
        return "fix"
    elif (al_equal(rtn, "rt_b_make_map") or
        al_equal(rtn, "rt_b_map_put") or
        al_equal(rtn, "rt_fbip_map_put") or
        al_equal(rtn, "rt_b_map_from_pairs") or
        al_equal(rtn, "rt_b_map_merge") or
        al_equal(rtn, "rt_b_map_del")):
        return ["kind", "map"]
    elif (al_equal(rtn, "rt_b_sym") or
        al_equal(rtn, "rt_b_string_to_symbol") or
        al_equal(rtn, "rt_str_range_to_sym") or
        al_equal(rtn, "rt_intern_buf_ptr") or
        al_equal(rtn, "rt_intern_buf")):
        return ["kind", "symbol"]
    elif (al_equal(rtn, "rt_b_f64_vec_from_list") or
        al_equal(rtn, "rt_b_f64_vec_set") or
        al_equal(rtn, "rt_fbip_f64_vec_set") or
        al_equal(rtn, "rt_b_f64_vec_add") or
        al_equal(rtn, "rt_b_f64_vec_mul") or
        al_equal(rtn, "rt_b_f64_vec_scale") or
        al_equal(rtn, "rt_b_f64_vec_axpy") or
        al_equal(rtn, "rt_fbip_f64_vec_axpy")):
        return ["kind", "f64-vec"]
    else:
        return None

# Derives the proven output kind/fixnum/tag fact of an AIR-H defining instruction via prefix-char dispatch.
def xa_air_opt_h_def_proven_fact(opstr, args):
    if (al_len(opstr) < 3):
        return None
    else:
        c0 = al_at(opstr, 0)
        c2 = al_at(opstr, 2)
        if al_num_eq(c0, 99):
            if (al_equal(opstr, "call.rt") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))):
                return xa_air_opt_h_rt_proven_fact(str(xa_air_v_op_arg1(nth(0, args))))
            else:
                return None
        elif (not al_num_eq(c0, 104)):
            return None
        elif al_num_eq(c2, 99):
            if al_equal(opstr, "h.const"):
                a0 = nth(0, args)
                if (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
                    al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0)))):
                    return "fix"
                elif al_eq(xa_air_v_op_tag(a0), sym("imm-nil")):
                    return ["tag", 7]
                elif (al_eq(xa_air_v_op_tag(a0), sym("imm-t")) or al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))):
                    return ["kind", "symbol"]
                else:
                    return None
            elif al_equal(opstr, "h.cons"):
                return ["kind", "pair"]
            elif al_equal(opstr, "h.clo.new"):
                return ["kind", "closure"]
            elif al_equal(opstr, "h.check"):
                return xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(nth(0, args)))
            else:
                return None
        elif al_num_eq(c2, 102):
            if al_equal(opstr, "h.f64.box"):
                return ["kind", "f64"]
            elif (al_equal(opstr, "h.fx.add") or
                al_equal(opstr, "h.fx.sub") or
                al_equal(opstr, "h.fx.mul") or
                al_equal(opstr, "h.fx.div") or
                al_equal(opstr, "h.fx.mod") or
                al_equal(opstr, "h.fx.and") or
                al_equal(opstr, "h.fx.or") or
                al_equal(opstr, "h.fx.xor") or
                al_equal(opstr, "h.fx.shl") or
                al_equal(opstr, "h.fx.shr")):
                return "fix"
            else:
                return None
        elif al_num_eq(c2, 109):
            if (al_equal(opstr, "h.map.put") or al_equal(opstr, "h.map.put.reuse")):
                return ["kind", "map"]
            else:
                return None
        elif al_num_eq(c2, 114):
            if al_equal(opstr, "h.refine"):
                return xa_air_v_op_arg1(nth(1, args))
            else:
                return None
        elif al_num_eq(c2, 115):
            if al_equal(opstr, "h.str.cat"):
                return ["kind", "string"]
            elif (al_equal(opstr, "h.str.len") or al_equal(opstr, "h.str.byte")):
                return "fix"
            else:
                return None
        elif al_num_eq(c2, 118):
            if al_equal(opstr, "h.vec.len"):
                return "fix"
            elif (al_equal(opstr, "h.vec.new") or
                al_equal(opstr, "h.vec.set") or
                al_equal(opstr, "h.vec.set.reuse")):
                return ["kind", "vec"]
            else:
                return None
        else:
            return None

# Builds the composite "var::kind" key used to remember dominating h.check outputs for copy reuse.
def xa_air_opt_h_chk_key(vn, kind):
    return xa_cat3(vn, "::", kind)

# Materializes a folded AIR-H b1 constant as (h.eq nil nil) for true or (h.eq nil t) for false.
def xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth_p):
    rhs = (
        [[sym("imm-nil")], [sym("imm-nil")]]
        if al_truthy(truth_p)
        else [[sym("imm-nil")], [sym("imm-t")]]
    )
    return xa_air_mk_inst(dsts, "h.eq", rhs, None, src, attrs)

# Extracts a known 61-bit fixnum constant from an 'imm-i operand or the propagated constant-int map.
def xa_air_opt_h_op_int_const(opnd, cint_m):
    if (not pairp(opnd)):
        return None
    elif al_eq(head(opnd), sym("imm-i")):
        v = nth(1, opnd)
        if (numberp(v) and (not f64p(v)) and al_truthy(xa_air_l_fixnum_fits(v))):
            return cons(True, v)
        else:
            return None
    elif al_eq(head(opnd), sym("var")):
        return xa_air_opt_pmap_get(cint_m, nth(1, opnd))
    else:
        return None

# Checks whether an operand is a constant integer in [-2^20, 2^20] for overflow-free shr1 addition proofs.
def xa_air_opt_h_op_small_const_p(opnd, cint_m):
    c = xa_air_opt_h_op_int_const(opnd, cint_m)
    return (
        al_bool((not (c is None))) and
        (al_bool((tail(c) >= -1048576)) and al_bool((tail(c) <= 1048576)))
    )

# Checks whether a 'var operand is known to come from a fixnum right-shift by 1..60 bits.
def xa_air_opt_h_op_shr1_p(opnd, shr1_m):
    return (
        xa_air_opt_pmap_has_p(shr1_m, xa_air_v_op_arg1(opnd))
        if al_eq(xa_air_v_op_tag(opnd), sym("var"))
        else None
    )

# Intersects two string-keyed maps, retaining only keys present in both with equal values.
def xa_air_opt_h_inter_sb_loop(keys, m1, m2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        h1 = xa_sb_get(k, m1)
        h2 = xa_sb_get(k, m2)
        if ((not (h1 is None)) and (not (h2 is None)) and al_equal(tail(h1), tail(h2))):
            return xa_air_opt_h_inter_sb_loop(tail(keys), m1, m2, map_put(acc, k, tail(h1)))
        else:
            return xa_air_opt_h_inter_sb_loop(tail(keys), m1, m2, acc)

# Intersects two metadata maps (cint-m or shr1-m) at a CFG join, bailing out above xa-air-opt-join-limit.
def xa_air_opt_h_inter_sb(m1, m2):
    if (al_num_eq(al_len(m1), 0) or
        al_num_eq(al_len(m2), 0) or
        (al_len(m1) > xa_air_opt_join_limit()) or
        (al_len(m2) > xa_air_opt_join_limit())):
        return {}
    else:
        return xa_air_opt_h_inter_sb_loop(map_keys(m1), m1, m2, {})

# Intersects (cint-m . shr1-m) fixnum-range metadata pairs across all reachable predecessors.
def xa_air_opt_h_inter_preds_meta(rpreds, exits, cur):
    if (rpreds is None):
        return cur
    else:
        pm = xa_air_opt_h_exit_field(exits, head(rpreds), 2)
        if (pm is None):
            return cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
        else:
            return xa_air_opt_h_inter_preds_meta(tail(rpreds), exits, cons(xa_air_opt_pmap_inter(head(cur), head(pm)), xa_air_opt_pmap_inter(tail(cur), tail(pm))))

# Intra-block AIR-H fact propagation: elides redundant h.check, folds h.is/h.null? (recording each folded test as
# ('k truth) in cond-m, so the block loop can tell which branch edges are dead), proves shr1+small-const fixnum ops,
# tracks h.car/h.cdr provenance, and snapshots pre-h.catch.enter facts.
# local
def xa_air_opt_h_facts_insts(insts: list[Any], i: int, n: int, fm, chk_m, cond_m, carcdr_m, cint_m, shr1_m, subst, pre_fm, pre_chk, has_ce, acc, chg):
    if (i >= n):
        return [
            (xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts),
            fm,
            chk_m,
            cond_m,
            cint_m,
            shr1_m,
            subst,
            chg,
            pre_fm,
            pre_chk,
            has_ce,
            carcdr_m
        ]
    else:
        orig = al_vec_ref(insts, i)
        ins0 = (orig if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_inst(orig, subst))
        sub_chg = al_bool((not al_eq(ins0, orig)))
        ia = (tail(ins0) if pairp(ins0) else None)
        dsts = (head(ia) if pairp(ia) else None)
        ib = (tail(ia) if pairp(ia) else None)
        op = (head(ib) if pairp(ib) else None)
        ic = (tail(ib) if pairp(ib) else None)
        args = (head(ic) if pairp(ic) else None)
        id = (tail(ic) if pairp(ic) else None)
        facts0 = (head(id) if pairp(id) else None)
        ie = (tail(id) if pairp(id) else None)
        isrc = (head(ie) if pairp(ie) else None)
        ig = (tail(ie) if pairp(ie) else None)
        attrs = (head(ig) if pairp(ig) else None)
        opstr = (op if stringp(op) else str(op))
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        is_ce = (al_bool((has_ce is None)) and al_equal(opstr, "h.catch.enter"))
        npre_fm = (fm if al_truthy(is_ce) else pre_fm)
        npre_chk = (chk_m if al_truthy(is_ce) else pre_chk)
        nhas_ce = (has_ce if al_truthy(has_ce) else is_ce)
        if (al_equal(opstr, "h.check") and pairp(dsts) and pairp(args) and pairp(tail(args))):
            kind = xa_air_v_op_arg1(nth(0, args))
            x_op = nth(1, args)
            xf = xa_air_opt_h_op_facts(x_op, fm)
            can_elide = (
                al_bool((not al_truthy(xa_air_opt_tags_has_p(facts0, "unique"))))
                if al_truthy(xa_air_opt_h_facts_satisfy_p(xf, kind))
                else None
            )
            if al_truthy(can_elide):
                if al_eq(xa_air_v_op_tag(x_op), sym("var")):
                    xnm = xa_air_v_op_arg1(x_op)
                    chkh = xa_air_opt_fmap_get(chk_m, xa_air_opt_h_chk_key(xnm, kind))
                    rep = (xnm if (chkh is None) else head(chkh))
                    nsubst = map_put(subst, d0, [sym("var"), rep])
                    return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, cond_m, carcdr_m, cint_m, shr1_m, nsubst, npre_fm, npre_chk, nhas_ce, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
                else:
                    kf = xa_air_opt_h_kind_to_fact(kind)
                    nfacts = (facts0 if (kf is None) else xa_air_opt_facts_add(facts0, kf))
                    nins = xa_air_mk_inst(dsts, "h.const", [x_op], nfacts, isrc, attrs)
                    nfm = xa_air_opt_fmap_add_list(fm, d0, nfacts)
                    return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, nfm, chk_m, cond_m, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            else:
                kf = xa_air_opt_h_kind_to_fact(kind)
                nfacts = (facts0 if (kf is None) else xa_air_opt_facts_add(facts0, kf))
                fchg = al_bool((not al_equal(nfacts, facts0)))
                nins = (xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) if al_truthy(fchg) else ins0)
                fm1 = xa_air_opt_fmap_add_list(fm, d0, nfacts)
                xvar = (xa_air_v_op_arg1(x_op) if al_eq(xa_air_v_op_tag(x_op), sym("var")) else None)
                fm2 = (
                    (
                        lambda fm2a:
                            (
                                xa_air_opt_h_add_carcdr_parents(xvar, carcdr_m, fm2a, 0)
                                if al_truthy(xa_air_opt_h_facts_non_nil_p([kf]))
                                else fm2a
                            )
                    )(xa_air_opt_fmap_add(fm1, xvar, kf))
                    if (stringp(xvar) and (not (kf is None)))
                    else fm1
                )
                nchk = (
                    xa_air_opt_fmap_put_once(chk_m, xa_air_opt_h_chk_key(xvar, kind), [d0])
                    if stringp(xvar)
                    else chk_m
                )
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm2, nchk, cond_m, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg if al_truthy(sub_chg) else fchg)), (chg if al_truthy(chg) else (sub_chg if al_truthy(sub_chg) else fchg)))
        elif (al_equal(opstr, "h.is") and pairp(dsts) and pairp(args) and pairp(tail(args))):
            kind = xa_air_v_op_arg1(nth(0, args))
            x_op = nth(1, args)
            xf = xa_air_opt_h_op_facts(x_op, fm)
            if al_truthy(xa_air_opt_h_facts_satisfy_p(xf, kind)):
                nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, True)
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, [sym("k"), True]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            elif al_truthy(xa_air_opt_h_facts_disjoint_p(xf, kind)):
                nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, None)
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, [sym("k"), None]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            else:
                ncond = (
                    map_put(cond_m, d0, [sym("is"), kind, xa_air_v_op_arg1(x_op)])
                    if al_eq(xa_air_v_op_tag(x_op), sym("var"))
                    else cond_m
                )
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, ncond, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, ins0, acc, chg, sub_chg), (chg if al_truthy(chg) else sub_chg))
        elif (al_equal(opstr, "h.null?") and pairp(dsts) and pairp(args)):
            x_op = nth(0, args)
            xf = xa_air_opt_h_op_facts(x_op, fm)
            if al_truthy(xa_air_opt_h_facts_is_nil_p(xf)):
                nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, True)
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, [sym("k"), True]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            elif al_truthy(xa_air_opt_h_facts_non_nil_p(xf)):
                nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, None)
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, [sym("k"), None]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            else:
                ncond = (
                    map_put(cond_m, d0, [sym("null"), xa_air_v_op_arg1(x_op)])
                    if al_eq(xa_air_v_op_tag(x_op), sym("var"))
                    else cond_m
                )
                return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, ncond, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, ins0, acc, chg, sub_chg), (chg if al_truthy(chg) else sub_chg))
        else:
            single_dst = (pairp(dsts) and al_bool((tail(dsts) is None)))
            pf0 = (xa_air_opt_h_def_proven_fact(opstr, args) if al_truthy(single_dst) else None)
            pf = (
                (
                    lambda a0, a1:
                        (
                            "fix"
                            if ((al_truthy(xa_air_opt_h_op_small_const_p(a0, cint_m)) and
                                    al_truthy(xa_air_opt_h_op_shr1_p(a1, shr1_m))) or
                                (al_truthy(xa_air_opt_h_op_small_const_p(a1, cint_m)) and
                                    al_truthy(xa_air_opt_h_op_shr1_p(a0, shr1_m))))
                            else None
                        )
                )(nth(0, args), nth(1, args))
                if ((pf0 is None) and
                    al_truthy(single_dst) and
                    (al_equal(opstr, "h.add") or al_equal(opstr, "h.sub")) and
                    pairp(args) and
                    pairp(tail(args)))
                else pf0
            )
            nfacts = (facts0 if (pf is None) else xa_air_opt_facts_add(facts0, pf))
            er = xa_air_opt_h_enrich_consumer(opstr, args, attrs, fm)
            nattrs = (attrs if (er is None) else head(er))
            post_fact = tail(er)
            fchg = (al_bool((not al_equal(nfacts, facts0))) or al_bool((not al_equal(nattrs, attrs))))
            nins = (xa_air_mk_inst(dsts, op, args, nfacts, isrc, nattrs) if al_truthy(fchg) else ins0)
            fm1 = (xa_air_opt_fmap_add_list(fm, d0, nfacts) if stringp(d0) else fm)
            fm1p = (
                fm1
                if (post_fact is None)
                else (
                    lambda v:
                        (
                            lambda k:
                                (
                                    lambda f:
                                        (xa_air_opt_h_add_carcdr_parents(v, carcdr_m, f, 0) if al_equal(k, "pair") else f)
                                )(xa_air_opt_fmap_add(fm1, v, ["kind", k]))
                        )(tail(post_fact))
                )(head(post_fact))
            )
            nfm = (
                xa_air_opt_fmap_add_list(fm1p, d0, xa_air_opt_fmap_get(fm1p, xa_air_v_op_arg1(head(args))))
                if (al_equal(opstr, "h.refine") and
                    stringp(d0) and
                    pairp(args) and
                    al_eq(xa_air_v_op_tag(head(args)), sym("var")))
                else fm1p
            )
            is_aexit = al_equal(opstr, "h.arena.exit")
            nchk = (xa_air_opt_fmap_empty() if al_truthy(is_aexit) else chk_m)
            npre_chk2 = (xa_air_opt_fmap_empty() if (al_truthy(is_aexit) and al_truthy(nhas_ce)) else npre_chk)
            ncarcdr = ({} if al_truthy(is_aexit) else (map_put(carcdr_m, d0, xa_air_v_op_arg1(nth(0, args))) if (al_truthy(single_dst) and
                stringp(d0) and
                (al_equal(opstr, "h.car") or al_equal(opstr, "h.cdr")) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) else ((
                lambda p:
                    (carcdr_m if (p is None) else map_put(carcdr_m, d0, p))
            )(carcdr_m.get(xa_air_v_op_arg1(head(args)))) if (al_truthy(single_dst) and
                stringp(d0) and
                al_equal(opstr, "h.refine") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var"))) else carcdr_m)))
            ncint = (
                (
                    lambda c0:
                        (cint_m if (c0 is None) else xa_air_opt_pmap_put(cint_m, d0, tail(c0)))
                )(xa_air_opt_h_op_int_const(nth(0, args), cint_m))
                if (stringp(d0) and al_equal(opstr, "h.const") and pairp(args))
                else cint_m
            )
            nshr1 = ((
                lambda sh:
                    (
                        xa_air_opt_pmap_put(shr1_m, d0, True)
                        if ((not (sh is None)) and (tail(sh) >= 1) and (tail(sh) <= 60))
                        else shr1_m
                    )
            )(xa_air_opt_h_op_int_const(nth(1, args), cint_m)) if (stringp(d0) and al_equal(opstr, "h.fx.shr") and pairp(args) and pairp(tail(args))) else (xa_air_opt_pmap_put(shr1_m, d0, True) if (al_equal(opstr, "h.refine") and
                stringp(d0) and
                pairp(args) and
                al_truthy(xa_air_opt_h_op_shr1_p(head(args), shr1_m))) else shr1_m))
            return xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, nfm, nchk, xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args), ncarcdr, ncint, nshr1, subst, npre_fm, npre_chk2, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg if al_truthy(sub_chg) else fchg)), (chg if al_truthy(chg) else (sub_chg if al_truthy(sub_chg) else fchg)))

# Checks whether an AIR-H opcode consumes two fixnum-fast-path operands (for k0/k1 fixnum attribute hints).
def xa_air_opt_h_fix2_op_p(opstr):
    if ((al_len(opstr) < 3) or (not al_num_eq(al_at(opstr, 0), 104))):
        return None
    else:
        c2 = al_at(opstr, 2)
        if al_num_eq(c2, 102):
            return (
                al_equal(opstr, "h.fx.add") or
                (
                    al_equal(opstr, "h.fx.sub") or
                    (
                        al_equal(opstr, "h.fx.mul") or
                        (
                            al_equal(opstr, "h.fx.div") or
                            (
                                al_equal(opstr, "h.fx.mod") or
                                (
                                    al_equal(opstr, "h.fx.and") or
                                    (
                                        al_equal(opstr, "h.fx.or") or
                                        (
                                            al_equal(opstr, "h.fx.xor") or
                                            (
                                                al_equal(opstr, "h.fx.shl") or
                                                (
                                                    al_equal(opstr, "h.fx.shr") or
                                                    (
                                                        al_equal(opstr, "h.fx.eq") or
                                                        (
                                                            al_equal(opstr, "h.fx.lt") or
                                                            (al_equal(opstr, "h.fx.le") or (al_equal(opstr, "h.fx.gt") or al_equal(opstr, "h.fx.ge")))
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
        elif al_num_eq(c2, 97):
            return al_equal(opstr, "h.add")
        elif al_num_eq(c2, 100):
            return al_equal(opstr, "h.div")
        elif al_num_eq(c2, 103):
            return (al_equal(opstr, "h.gt") or al_equal(opstr, "h.ge"))
        elif al_num_eq(c2, 108):
            return (al_equal(opstr, "h.lt") or al_equal(opstr, "h.le"))
        elif al_num_eq(c2, 109):
            return (al_equal(opstr, "h.mul") or al_equal(opstr, "h.mod"))
        elif al_num_eq(c2, 110):
            return al_equal(opstr, "h.num.eq")
        elif al_num_eq(c2, 115):
            return al_equal(opstr, "h.sub")
        else:
            return None

# Attaches flow-sensitive operand-kind attributes (`k0`/`k1`/`k2`/`non-nil`) from `fm` onto H-level
# consumer instructions so H-to-L lowering elides redundant tag checks; returns `(attrs . (var . kind))`,
# or nil to keep the existing attributes. The optional fact holds only after normal completion.
def xa_air_opt_h_enrich_consumer(opstr, args, attrs, fm):
    if ((args is None) or (al_len(opstr) < 3)):
        return None
    else:
        c0 = al_at(opstr, 0)
        c2 = al_at(opstr, 2)
        if al_num_eq(c0, 99):
            if (al_equal(opstr, "call.rt") and
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym")) and
                pairp(tail(args))):
                rtn = str(xa_air_v_op_arg1(nth(0, args)))
                if (al_equal(rtn, "rt_b_len") or al_equal(rtn, "rt_b_at")):
                    f1 = xa_air_opt_h_op_facts(nth(1, args), fm)
                    a1 = (xa_air_opt_attrs_set(attrs, "k1", "string") if al_truthy(xa_air_opt_h_facts_satisfy_p(f1, "string")) else (xa_air_opt_attrs_set(attrs, "k1", "vec") if al_truthy(xa_air_opt_h_facts_satisfy_p(f1, "vec")) else attrs))
                    a2 = (
                        xa_air_opt_attrs_set(a1, "k2", "fix")
                        if (al_equal(rtn, "rt_b_at") and
                            pairp(tail(tail(args))) and
                            al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(2, args), fm), "fix")))
                        else a1
                    )
                    return cons(a2, None)
                elif (al_equal(rtn, "rt_b_f64") or al_equal(rtn, "rt_b_f64_to_str")):
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix")):
                        return cons(xa_air_opt_attrs_set(attrs, "k1", "fix"), None)
                    else:
                        return None
                else:
                    return None
            else:
                return None
        elif (not al_num_eq(c0, 104)):
            return None
        elif al_num_eq(c2, 99):
            if (al_equal(opstr, "h.car") or al_equal(opstr, "h.cdr")):
                a0 = head(args)
                f0 = xa_air_opt_h_op_facts(a0, fm)
                v = (xa_air_v_op_arg1(a0) if al_eq(xa_air_v_op_tag(a0), sym("var")) else None)
                if al_truthy(xa_air_opt_h_facts_satisfy_p(f0, "pair")):
                    return cons(xa_air_opt_attrs_set(attrs, "k0", "pair"), None)
                elif al_truthy(xa_air_opt_h_facts_non_nil_p(f0)):
                    return cons(xa_air_opt_attrs_set(attrs, "non-nil", True), (None if (v is None) else cons(v, "pair")))
                elif al_truthy(xa_air_opt_h_facts_satisfy_p(f0, "list")):
                    return cons(xa_air_opt_attrs_set(attrs, "k0", "list"), None)
                else:
                    if (v is None):
                        return None
                    else:
                        return cons(attrs, cons(v, "list"))
            else:
                return None
        elif al_num_eq(c2, 118):
            if al_equal(opstr, "h.vec.len"):
                if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "vec")):
                    return cons(xa_air_opt_attrs_set(attrs, "k0", "vec"), None)
                else:
                    return None
            elif (al_equal(opstr, "h.vec.ref") and pairp(tail(args))):
                a1 = (
                    xa_air_opt_attrs_set(attrs, "k0", "vec")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "vec"))
                    else attrs
                )
                a2 = (
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))
                    else a1
                )
                return cons(a2, None)
            else:
                return None
        elif al_num_eq(c2, 115):
            if al_equal(opstr, "h.str.len"):
                if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "string")):
                    return cons(xa_air_opt_attrs_set(attrs, "k0", "string"), None)
                else:
                    return None
            elif (al_equal(opstr, "h.str.byte") and pairp(tail(args))):
                a1 = (
                    xa_air_opt_attrs_set(attrs, "k0", "string")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "string"))
                    else attrs
                )
                a2 = (
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))
                    else a1
                )
                return cons(a2, None)
            elif (al_equal(opstr, "h.sub") and pairp(tail(args))):
                a1 = (
                    xa_air_opt_attrs_set(attrs, "k0", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))
                    else attrs
                )
                a2 = (
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))
                    else a1
                )
                return cons(a2, None)
            else:
                return None
        elif al_num_eq(c2, 109):
            if (al_equal(opstr, "h.map.get") and pairp(tail(args))):
                a1 = (
                    xa_air_opt_attrs_set(attrs, "k0", "map")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "map"))
                    else attrs
                )
                a2 = (
                    xa_air_opt_attrs_set(a1, "k1", "symbol")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "symbol"))
                    else a1
                )
                return cons(a2, None)
            elif ((al_equal(opstr, "h.mul") or al_equal(opstr, "h.mod")) and pairp(tail(args))):
                a1 = (
                    xa_air_opt_attrs_set(attrs, "k0", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))
                    else attrs
                )
                a2 = (
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                    if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))
                    else a1
                )
                return cons(a2, None)
            else:
                return None
        elif (al_num_eq(c2, 102) and al_equal(opstr, "h.f64.unbox")):
            if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "f64")):
                return cons(xa_air_opt_attrs_set(attrs, "k0", "f64"), None)
            else:
                return None
        elif (pairp(tail(args)) and al_truthy(xa_air_opt_h_fix2_op_p(opstr))):
            a1 = (
                xa_air_opt_attrs_set(attrs, "k0", "fix")
                if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))
                else attrs
            )
            a2 = (
                xa_air_opt_attrs_set(a1, "k1", "fix")
                if al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))
                else a1
            )
            return cons(a2, None)
        else:
            return None

# Filters an internal fact list down to verifier-legal AIR facts (`"fix"` and `(kind K)`), dropping internal markers.
def xa_air_opt_h_filter_ir_facts(flist, acc):
    if (flist is None):
        return reverse(acc)
    else:
        f = head(flist)
        if (al_equal(f, "fix") or
            (pairp(f) and
                al_equal(head(f), "kind") and
                pairp(tail(f)) and
                stringp(nth(1, f)) and
                (not (xa_air_kind_info(nth(1, f)) is None)))):
            return xa_air_opt_h_filter_ir_facts(tail(flist), cons(f, acc))
        else:
            return xa_air_opt_h_filter_ir_facts(tail(flist), acc)

# Merges converged IR-valid facts from `pm` onto a block's formal parameter specs; returns `(new-params . changed)`.
def xa_air_opt_h_attach_param_facts(bparams, pm, acc, chg):
    if (bparams is None):
        return cons(reverse(acc), chg)
    else:
        p = head(bparams)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        pf0 = xa_air_v_param_facts(p)
        add0 = pm.get(nm)
        add = (None if (add0 is None) else xa_air_opt_h_filter_ir_facts(add0, None))
        pf1 = (pf0 if (add is None) else xa_air_opt_facts_merge(pf0, add))
        pchg = al_bool((not al_equal(pf1, pf0)))
        return xa_air_opt_h_attach_param_facts(tail(bparams), pm, cons(([nm, ty, pf1] if al_truthy(pchg) else p), acc), (chg if al_truthy(chg) else pchg))

# Checks whether any reachable predecessor of block `b` has RPO rank >= `b`'s rank (indicating a back-edge).
def xa_air_opt_h_has_backedge_p(preds, brank, rpo_num):
    if (preds is None):
        return None
    else:
        pr = xa_air_opt_rn_get(rpo_num, head(preds))
        if ((not (pr is None)) and (pr >= brank)):
            return True
        else:
            return xa_air_opt_h_has_backedge_p(tail(preds), brank, rpo_num)

# Collects all non-entry, non-handler loop headers that carry block parameters eligible for fact fixpoint.
def xa_air_opt_h_find_lh_bparams(rpo, blocks, preds_m, in_edges_m, rpo_num, acc):
    if (rpo is None):
        return reverse(acc)
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        if ((not al_num_eq(b, 0)) and
            pairp(xa_air_blk_params(blk)) and
            (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))) and
            (not al_truthy(xa_air_opt_h_has_handler_in_edge_p(in_edges_m.get(b)))) and
            al_truthy(xa_air_opt_h_has_backedge_p(preds_m.get(b), xa_air_opt_rn_get(rpo_num, b), rpo_num))):
            return xa_air_opt_h_find_lh_bparams(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, cons(b, acc))
        else:
            return xa_air_opt_h_find_lh_bparams(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, acc)

# Fast fact-only instruction scan (no IR mutation) used inside the loop-header parameter fact fixpoint.
def xa_air_opt_h_lh_scan_insts(insts, i, n, fm, cond_m, carcdr_m, pre_fm, has_ce):
    if (i >= n):
        return [fm, cond_m, pre_fm, has_ce, carcdr_m]
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        opstr = (op if stringp(op) else str(op))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        facts0 = xa_air_inst_facts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        is_ce = (al_bool((has_ce is None)) and al_equal(opstr, "h.catch.enter"))
        npre = (fm if al_truthy(is_ce) else pre_fm)
        nce = (has_ce if al_truthy(has_ce) else is_ce)
        if (al_equal(opstr, "h.check") and pairp(dsts) and pairp(args) and pairp(tail(args))):
            kf = xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(nth(0, args)))
            nf = (facts0 if (kf is None) else xa_air_opt_facts_add(facts0, kf))
            fm1 = xa_air_opt_fmap_add_list(fm, d0, nf)
            xop = nth(1, args)
            fm2 = (
                (
                    lambda xv:
                        (
                            lambda fm2a:
                                (
                                    xa_air_opt_h_add_carcdr_parents(xv, carcdr_m, fm2a, 0)
                                    if al_truthy(xa_air_opt_h_facts_non_nil_p([kf]))
                                    else fm2a
                                )
                        )(xa_air_opt_fmap_add(fm1, xv, kf))
                )(xa_air_v_op_arg1(xop))
                if (al_eq(xa_air_v_op_tag(xop), sym("var")) and (not (kf is None)))
                else fm1
            )
            return xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm2, cond_m, carcdr_m, npre, nce)
        elif (al_equal(opstr, "h.is") and pairp(dsts) and pairp(args) and pairp(tail(args))):
            xop = nth(1, args)
            nc = (
                map_put(cond_m, d0, [sym("is"), xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(xop)])
                if al_eq(xa_air_v_op_tag(xop), sym("var"))
                else cond_m
            )
            return xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm, nc, carcdr_m, npre, nce)
        elif (al_equal(opstr, "h.null?") and pairp(dsts) and pairp(args)):
            xop = nth(0, args)
            nc = (
                map_put(cond_m, d0, [sym("null"), xa_air_v_op_arg1(xop)])
                if al_eq(xa_air_v_op_tag(xop), sym("var"))
                else cond_m
            )
            return xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm, nc, carcdr_m, npre, nce)
        else:
            single_dst = (pairp(dsts) and al_bool((tail(dsts) is None)))
            pf = (xa_air_opt_h_def_proven_fact(opstr, args) if al_truthy(single_dst) else None)
            nf = (facts0 if (pf is None) else xa_air_opt_facts_add(facts0, pf))
            fm1 = (xa_air_opt_fmap_add_list(fm, d0, nf) if stringp(d0) else fm)
            fm2 = (
                xa_air_opt_fmap_add_list(fm1, d0, xa_air_opt_fmap_get(fm1, xa_air_v_op_arg1(head(args))))
                if (al_equal(opstr, "h.refine") and
                    stringp(d0) and
                    pairp(args) and
                    al_eq(xa_air_v_op_tag(head(args)), sym("var")))
                else fm1
            )
            fm3 = (
                (
                    lambda xv:
                        xa_air_opt_h_add_carcdr_parents(xv, carcdr_m, xa_air_opt_fmap_add(fm2, xv, ["kind", "pair"]), 0)
                )(xa_air_v_op_arg1(nth(0, args)))
                if ((al_equal(opstr, "h.car") or al_equal(opstr, "h.cdr")) and
                    pairp(args) and
                    al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) and
                    al_truthy(xa_air_opt_h_facts_non_nil_p(xa_air_opt_h_op_facts(nth(0, args), fm2))))
                else fm2
            )
            ncarcdr = (map_put(carcdr_m, d0, xa_air_v_op_arg1(nth(0, args))) if (al_truthy(single_dst) and
                stringp(d0) and
                (al_equal(opstr, "h.car") or al_equal(opstr, "h.cdr")) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) else ((
                lambda p:
                    (carcdr_m if (p is None) else map_put(carcdr_m, d0, p))
            )(carcdr_m.get(xa_air_v_op_arg1(head(args)))) if (al_truthy(single_dst) and
                stringp(d0) and
                al_equal(opstr, "h.refine") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var"))) else carcdr_m))
            return xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm3, xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args), ncarcdr, npre, nce)

# Single RPO pass of the loop-header fact-only fixpoint computing block exit fact maps.
def xa_air_opt_h_lh_scan_rpo(rpo, blocks, preds_m, in_edges_m, rpo_num, idom, lh_pfacts, exit_m, cond_m, carcdr_m):
    if (rpo is None):
        return exit_m
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        bparams = xa_air_blk_params(blk)
        insts = xa_air_blk_insts(blk)
        in_edges = in_edges_m.get(b)
        is_handler = al_or(
            xa_air_opt_h_has_handler_in_edge_p(in_edges),
            lambda: xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")
        )
        rpreds = (
            None
            if (al_num_eq(b, 0) or al_truthy(is_handler))
            else xa_air_opt_h_rpreds(preds_m.get(b), rpo_num)
        )
        all_done = (None if (rpreds is None) else xa_air_opt_h_all_done_p(rpreds, exit_m))
        in_fm = (xa_air_opt_h_seed_params(bparams, xa_air_opt_fmap_empty()) if al_num_eq(b, 0) else ((
            lambda epf:
                (
                    lambda pfm:
                        xa_air_opt_h_seed_params(bparams, pfm)
                )(xa_air_opt_h_apply_edge_pfacts(bparams, epf, xa_air_opt_fmap_empty()))
        )(xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)) if al_truthy(is_handler) else ((
            lambda p:
                (
                    lambda pfm:
                        (
                            lambda pfm1:
                                (
                                    lambda epf:
                                        (
                                            lambda pfm2:
                                                (pfm2 if (bparams is None) else xa_air_opt_h_seed_params(bparams, pfm2))
                                        )((pfm1 if (bparams is None) else xa_air_opt_h_apply_edge_pfacts(bparams, epf, pfm1)))
                                )((
                                        {}
                                        if (bparams is None)
                                        else xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)
                                    ))
                        )(xa_air_opt_h_branch_edge_fact(al_vec_ref(blocks, p), bname, cond_m, carcdr_m, pfm))
                )(xa_air_opt_h_exit_field(exit_m, p, 0))
        )(head(rpreds)) if (pairp(rpreds) and (tail(rpreds) is None) and al_truthy(all_done)) else ((
            lambda p0:
                (
                    lambda fm0:
                        (
                            lambda fm1:
                                (
                                    lambda epf:
                                        (
                                            lambda fm2:
                                                (fm2 if (bparams is None) else xa_air_opt_h_seed_params(bparams, fm2))
                                        )((fm1 if (bparams is None) else xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm1)))
                                )((
                                        {}
                                        if (bparams is None)
                                        else xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)
                                    ))
                        )(xa_air_opt_h_inter_preds_fm(tail(rpreds), exit_m, fm0))
                )(xa_air_opt_h_exit_field(exit_m, p0, 0))
        )(head(rpreds)) if (pairp(rpreds) and al_truthy(all_done)) else (
            lambda dh:
                (
                    lambda dom:
                        (
                            lambda pfm:
                                (
                                    lambda fm1:
                                        (
                                            lambda fm0:
                                                (
                                                    lambda lpm:
                                                        (
                                                            lambda epf:
                                                                (
                                                                    lambda fm2:
                                                                        (fm2 if (bparams is None) else xa_air_opt_h_seed_params(bparams, fm2))
                                                                )((fm0 if (bparams is None) else xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm0)))
                                                        )((lpm if (not (lpm is None)) else ({} if (bparams is None) else xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None))))
                                                )(lh_pfacts.get(b))
                                        )((xa_air_opt_fmap_empty() if (fm1 is None) else fm1))
                                )((pfm if (not (pfm is None)) else xa_air_opt_h_exit_field(exit_m, dom, 0)))
                        )(xa_air_opt_h_exit_field(exit_m, dom, 3))
                )((0 if (dh is None) else tail(dh)))
        )(xa_sb_get(b, idom))))))
        sr = xa_air_opt_h_lh_scan_insts(insts, 0, al_len(insts), in_fm, cond_m, carcdr_m, None, None)
        efm = nth(0, sr)
        ncond = nth(1, sr)
        ncarcdr = nth(4, sr)
        pre = (nth(2, sr) if al_truthy(nth(3, sr)) else None)
        return xa_air_opt_h_lh_scan_rpo(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, idom, lh_pfacts, map_put(exit_m, b, [efm, None, None, pre]), ncond, ncarcdr)

# Filters a block-param fact map down to verifier-valid IR facts for each parameter.
def xa_air_opt_h_filter_pm_loop(bparams, pm, acc):
    if (bparams is None):
        return acc
    else:
        nm = xa_air_v_param_name(head(bparams))
        fl = pm.get(nm)
        vfl = (None if (fl is None) else xa_air_opt_h_filter_ir_facts(fl, None))
        return xa_air_opt_h_filter_pm_loop(tail(bparams), pm, (acc if (vfl is None) else map_put(acc, nm, vfl)))

# Updates candidate loop-header parameter fact maps from all incoming edges (forward + back-edges).
def xa_air_opt_h_lh_update_all(lhs, blocks, in_edges_m, exit_m, prev_m, out_m, chg):
    if (lhs is None):
        return cons(out_m, chg)
    else:
        b = head(lhs)
        bparams = xa_air_blk_params(al_vec_ref(blocks, b))
        epf0 = xa_air_opt_h_collect_in_param_facts(in_edges_m.get(b), bparams, exit_m, {}, None)
        epf = xa_air_opt_h_filter_pm_loop(bparams, epf0, {})
        prev = prev_m.get(b)
        same = (al_bool((not (prev is None))) and al_equal(epf, prev))
        return xa_air_opt_h_lh_update_all(tail(lhs), blocks, in_edges_m, exit_m, prev_m, map_put(out_m, b, epf), (chg if al_truthy(chg) else al_bool((not al_truthy(same)))))

# Bounded monotonically-shrinking fixpoint proving inductive loop-header block-parameter facts.
def xa_air_opt_h_lh_fixpoint(lhs, rpo, blocks, preds_m, in_edges_m, rpo_num, idom, cur_m, rem):
    if (rem <= 0):
        return {}
    else:
        exit_m = xa_air_opt_h_lh_scan_rpo(rpo, blocks, preds_m, in_edges_m, rpo_num, idom, cur_m, {}, {}, {})
        ur = xa_air_opt_h_lh_update_all(lhs, blocks, in_edges_m, exit_m, cur_m, {}, None)
        if (tail(ur) is None):
            return head(ur)
        else:
            return xa_air_opt_h_lh_fixpoint(lhs, rpo, blocks, preds_m, in_edges_m, rpo_num, idom, head(ur), al_wrap((rem - 1)))

# Checks whether any incoming CFG edge to a block is an exception-handler edge.
def xa_air_opt_h_has_handler_in_edge_p(in_edges):
    if (in_edges is None):
        return None
    elif al_truthy(nth(2, head(in_edges))):
        return True
    else:
        return xa_air_opt_h_has_handler_in_edge_p(tail(in_edges))

# Tests whether the edge from processed predecessor `p` into block `bname` can be taken: `live-m` maps a block whose
# `br` condition this fact pass folded to its only live successor's name, and a block entered only over dead edges to
# 'none (all its out-edges are dead).
def xa_air_opt_h_edge_live_p(p, live_m, bname):
    lv = live_m.get(p)
    return (al_bool((lv is None)) or (stringp(lv) and al_equal(lv, bname)))

# Keeps the predecessors in `ps` whose edge into block `bname` can still be taken (xa-air-opt-h-edge-live-p).
def xa_air_opt_h_live_preds(ps, live_m, bname, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_live_preds(tail(ps), live_m, bname, (cons(head(ps), acc) if al_truthy(xa_air_opt_h_edge_live_p(head(ps), live_m, bname)) else acc))

# Keeps the incoming edges `(pred args handler-p)` of block `bname` that can still be taken.
def xa_air_opt_h_live_in_edges(eds, live_m, bname, acc):
    if (eds is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_live_in_edges(tail(eds), live_m, bname, (
            cons(head(eds), acc)
            if al_truthy(xa_air_opt_h_edge_live_p(head(head(eds)), live_m, bname))
            else acc
        ))

# Name of the only successor a two-way `br` can take once the fact pass folded its condition (('k truth) in
# cond-m), or nil while both edges stay live.
def xa_air_opt_h_decided_succ(term, cond_m):
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br")):
        targs = xa_air_term_args(term)
        c_op = nth(0, targs)
        t_ref = nth(1, targs)
        f_ref = nth(2, targs)
        if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
            al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) and
            (not al_equal(xa_air_v_op_arg1(t_ref), xa_air_v_op_arg1(f_ref)))):
            ci = cond_m.get(xa_air_v_op_arg1(c_op))
            if (not (pairp(ci) and al_eq(head(ci), sym("k")))):
                return None
            elif al_truthy(nth(1, ci)):
                return xa_air_v_op_arg1(t_ref)
            else:
                return xa_air_v_op_arg1(f_ref)
        else:
            return None
    else:
        return None

# Drives AIR-H forward fact propagation in RPO order, joining predecessors, isolating catch handlers,
# and falling back to pre-catch immediate-dominator facts at loop headers. Value, parameter and fixnum facts join
# only predecessors whose edge is live (`live-m`), so a cascade of joins left with one live edge folds in one walk;
# reusable check results still intersect every CFG predecessor, as they must dominate until cfold drops dead edges.
# A single snapshot per block contains exit facts, checks, integer metadata and the optional pre-catch state.
# local
def xa_air_opt_h_facts_rpo_loop(rpo, blocks: list[Any], preds_m, in_edges_m, rpo_num, idom, lh_pfacts, exit_m, cond_m, carcdr_m, subst, blks_m, live_m):
    if (rpo is None):
        return [subst, blks_m]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bname = (head(bb) if pairp(bb) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bparams0 = (head(bc) if pairp(bc) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        term0 = (head(be) if pairp(be) else None)
        bf = (tail(be) if pairp(be) else None)
        battrs = (head(bf) if pairp(bf) else None)
        lpm = (None if (lh_pfacts is None) else lh_pfacts.get(b))
        ap = (
            cons(bparams0, None)
            if ((lpm is None) or (bparams0 is None))
            else xa_air_opt_h_attach_param_facts(bparams0, lpm, None, None)
        )
        bparams = head(ap)
        pchg = tail(ap)
        in_edges0 = in_edges_m.get(b)
        is_handler = al_or(
            xa_air_opt_h_has_handler_in_edge_p(in_edges0),
            lambda: xa_air_opt_tags_has_p(battrs, "handler")
        )
        rpreds = (
            None
            if (al_num_eq(b, 0) or al_truthy(is_handler))
            else xa_air_opt_h_rpreds(preds_m.get(b), rpo_num)
        )
        all_done = (None if (rpreds is None) else xa_air_opt_h_all_done_p(rpreds, exit_m))
        lpreds = (
            xa_air_opt_h_live_preds(rpreds, live_m, bname, None)
            if (al_truthy(all_done) and (al_len(live_m) > 0))
            else rpreds
        )
        dead_p = (al_bool((lpreds is None)) if al_truthy(all_done) else None)
        fpreds = (rpreds if (al_truthy(dead_p) or al_eq(lpreds, rpreds)) else (rpreds if al_num_eq(xa_list_len(lpreds), xa_list_len(rpreds)) else lpreds))
        in_edges = (
            in_edges0
            if al_eq(fpreds, rpreds)
            else xa_air_opt_h_live_in_edges(in_edges0, live_m, bname, None)
        )
        in_meta = (cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty()) if (al_num_eq(b, 0) or al_truthy(is_handler)) else ((
            lambda pm:
                (cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty()) if (pm is None) else pm)
        )(xa_air_opt_h_exit_field(exit_m, head(fpreds), 2)) if (pairp(fpreds) and (tail(fpreds) is None) and al_truthy(all_done)) else ((
            lambda pm0:
                (
                    cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
                    if (pm0 is None)
                    else xa_air_opt_h_inter_preds_meta(tail(fpreds), exit_m, pm0)
                )
        )(xa_air_opt_h_exit_field(exit_m, head(fpreds), 2)) if (pairp(fpreds) and al_truthy(all_done)) else cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty()))))
        in_res = (cons(xa_air_opt_h_seed_params(bparams, xa_air_opt_fmap_empty()), xa_air_opt_fmap_empty()) if al_num_eq(b, 0) else ((
            lambda epf:
                (
                    lambda pfm:
                        cons(xa_air_opt_h_seed_params(bparams, pfm), xa_air_opt_fmap_empty())
                )(xa_air_opt_h_apply_edge_pfacts(bparams, epf, xa_air_opt_fmap_empty()))
        )(xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)) if al_truthy(is_handler) else ((
            lambda p:
                (
                    lambda pfm:
                        (
                            lambda pchk:
                                (
                                    lambda pfm1:
                                        (
                                            lambda epf:
                                                (
                                                    lambda pfm2:
                                                        cons((pfm2 if (bparams is None) else xa_air_opt_h_seed_params(bparams, pfm2)), pchk)
                                                )((pfm1 if (bparams is None) else xa_air_opt_h_apply_edge_pfacts(bparams, epf, pfm1)))
                                        )((
                                                {}
                                                if (bparams is None)
                                                else xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)
                                            ))
                                )(xa_air_opt_h_branch_edge_fact(al_vec_ref(blocks, p), bname, cond_m, carcdr_m, pfm))
                        )((
                                xa_air_opt_h_exit_field(exit_m, p, 1)
                                if (tail(rpreds) is None)
                                else xa_air_opt_h_inter_preds_chk(tail(rpreds), exit_m, xa_air_opt_h_exit_field(exit_m, head(rpreds), 1))
                            ))
                )(xa_air_opt_h_exit_field(exit_m, p, 0))
        )(head(fpreds)) if (pairp(fpreds) and (tail(fpreds) is None) and al_truthy(all_done)) else ((
            lambda p0:
                (
                    lambda fm0:
                        (
                            lambda fm1:
                                (
                                    lambda ck1:
                                        (
                                            lambda epf:
                                                (
                                                    lambda fm2:
                                                        cons((fm2 if (bparams is None) else xa_air_opt_h_seed_params(bparams, fm2)), ck1)
                                                )((fm1 if (bparams is None) else xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm1)))
                                        )((
                                                {}
                                                if (bparams is None)
                                                else xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, {}, None)
                                            ))
                                )(xa_air_opt_h_inter_preds_chk(tail(rpreds), exit_m, xa_air_opt_h_exit_field(exit_m, head(rpreds), 1)))
                        )(xa_air_opt_h_inter_preds_fm(tail(fpreds), exit_m, fm0))
                )(xa_air_opt_h_exit_field(exit_m, p0, 0))
        )(head(fpreds)) if (pairp(fpreds) and al_truthy(all_done)) else (
            lambda dh:
                (
                    lambda dom:
                        (
                            lambda snapshot:
                                (
                                    lambda fm1:
                                        (
                                            lambda ck1:
                                                (
                                                    lambda fm0:
                                                        (
                                                            lambda ck0:
                                                                cons((fm0 if (bparams is None) else xa_air_opt_h_seed_params(bparams, fm0)), ck0)
                                                        )((xa_air_opt_fmap_empty() if (ck1 is None) else ck1))
                                                )((xa_air_opt_fmap_empty() if (fm1 is None) else fm1))
                                        )((None if (snapshot is None) else al_or(snapshot[4], lambda: snapshot[1])))
                                )((None if (snapshot is None) else al_or(snapshot[3], lambda: snapshot[0])))
                        )(exit_m.get(dom))
                )((0 if (dh is None) else tail(dh)))
        )(xa_sb_get(b, idom))))))
        ir = xa_air_opt_h_facts_insts(insts, 0, al_len(insts), head(in_res), tail(in_res), cond_m, carcdr_m, head(in_meta), tail(in_meta), subst, None, None, None, None, None)
        ninsts = head(ir)
        ir1 = tail(ir)
        efm = head(ir1)
        ir2 = tail(ir1)
        echk = head(ir2)
        ir3 = tail(ir2)
        ncond = head(ir3)
        ir4 = tail(ir3)
        ecint = head(ir4)
        ir5 = tail(ir4)
        eshr1 = head(ir5)
        ir6 = tail(ir5)
        nsubst = head(ir6)
        ir7 = tail(ir6)
        ichg = head(ir7)
        ir8 = tail(ir7)
        ir9 = tail(ir8)
        ir10 = tail(ir9)
        has_ce = head(ir10)
        ncarcdr = head(tail(ir10))
        nterm = xa_air_opt_subst_term(term0, nsubst)
        bchg = (pchg if al_truthy(pchg) else (ichg if al_truthy(ichg) else al_bool((not al_eq(nterm, term0)))))
        nblks_m = (
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, ninsts, nterm, battrs))
            if al_truthy(bchg)
            else blks_m
        )
        nlive = (
            map_put(live_m, b, sym("none"))
            if al_truthy(dead_p)
            else (
                lambda ls:
                    (live_m if (ls is None) else map_put(live_m, b, ls))
            )(xa_air_opt_h_decided_succ(nterm, ncond))
        )
        return xa_air_opt_h_facts_rpo_loop(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, idom, lh_pfacts, map_put(exit_m, b, [
            efm,
            echk,
            cons(ecint, eshr1),
            (head(ir8) if al_truthy(has_ce) else None),
            (head(ir9) if al_truthy(has_ce) else None)
        ]), ncond, ncarcdr, nsubst, nblks_m, nlive)

# Overlays a sparse map of modified blocks onto the original block vector to build the updated vector.
def xa_air_opt_h_merge_blks(blocks, b, nb, blks_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        nb1 = blks_m.get(b)
        return xa_air_opt_h_merge_blks(blocks, al_wrap((b + 1)), nb, blks_m, cons((al_vec_ref(blocks, b) if (nb1 is None) else nb1), acc))

# Builds succs, preds, and in-edges for AIR-H facts, skipping instruction scans when no handler block exists.
def xa_air_opt_h_cfg_loop(blocks, b, nb, blkidx, has_hnd, succs_m, preds_m, in_edges_m):
    if (b >= nb):
        return [succs_m, preds_m, in_edges_m]
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        alledges = (
            (
                lambda insts:
                    (
                        lambda cres:
                            xa_append_fast(tedges, head(cres))
                    )(xa_air_v_catch_edges_insts(insts, 0, al_len(insts), blkidx, None, {}))
            )(xa_air_blk_insts(blk))
            if al_truthy(has_hnd)
            else tedges
        )
        succs = xa_air_v_edges_to_succs(alledges, None)
        return xa_air_opt_h_cfg_loop(blocks, al_wrap((b + 1)), nb, blkidx, has_hnd, map_put(succs_m, b, succs), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, alledges, in_edges_m))

# Checks in O(B) whether any reachable block has a backedge (predecessor with RPO rank >= block's rank).
def xa_air_opt_h_any_backedge_p(rpo, preds_m, rpo_num):
    if (rpo is None):
        return None
    else:
        b = head(rpo)
        if al_truthy(xa_air_opt_h_has_backedge_p(preds_m.get(b), xa_air_opt_rn_get(rpo_num, b), rpo_num)):
            return True
        else:
            return xa_air_opt_h_any_backedge_p(tail(rpo), preds_m, rpo_num)

# Single-block AIR-H needs intra-block facts and substitutions but no predecessor or exit-state tables.
# local
def xa_air_opt_h_facts_one(blocks):
    blk = blocks[0]
    params = xa_air_blk_params(blk)
    insts = xa_air_blk_insts(blk)
    term = xa_air_blk_term(blk)
    rr = cons([0], map_put({}, 0, 0))
    ir = xa_air_opt_h_facts_insts(insts, 0, al_len(insts), xa_air_opt_h_seed_params(params, xa_air_opt_fmap_empty()), xa_air_opt_fmap_empty(), {}, {}, xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty(), {}, None, None, None, None, None)
    nt = xa_air_opt_subst_term(term, nth(6, ir))
    if (al_truthy(nth(7, ir)) or (not al_eq(term, nt))):
        return [[xa_air_mk_blk(0, xa_air_blk_name(blk), params, head(ir), nt, xa_air_blk_attrs(blk))], True, rr]
    else:
        return [blocks, None, rr]

# Executes AIR-H fact propagation and guard elimination over a block vector and applies deferred substs.
# Builds CFG without scanning instructions when no handler exists and skips idom computation on acyclic CFGs.
def xa_air_opt_h_facts_with_rpo(blocks, blkidx):
    nb = al_len(blocks)
    if (nb <= 0):
        return [blocks, None, None]
    elif al_num_eq(nb, 1):
        return xa_air_opt_h_facts_one(blocks)
    else:
        return xa_air_opt_h_facts_multi(blocks, blkidx, nb)

# Propagate facts where multiple blocks can contribute incoming facts or exceptional edges.
# local
def xa_air_opt_h_facts_multi(blocks, blkidx, nb: int):
    has_hnd = xa_air_opt_has_handler_p(blocks, 0, nb)
    hcfg = xa_air_opt_h_cfg_loop(blocks, 0, nb, blkidx, has_hnd, {}, {}, {})
    rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, nth(0, hcfg))
    rpo_num = xa_air_opt_rpo_rank(rpo, nb)
    rpo_pair = cons(rpo, rpo_num)
    preds_m = nth(1, hcfg)
    in_edges_m = nth(2, hcfg)
    has_loop = xa_air_opt_h_any_backedge_p(rpo, preds_m, rpo_num)
    idom = (
        xa_air_v_compute_idom_loop(rpo, preds_m, map_put({}, 0, 0), xa_air_opt_rn_map(rpo, rpo_num))
        if al_truthy(has_loop)
        else {}
    )
    lhs = (
        xa_air_opt_h_find_lh_bparams(rpo, blocks, preds_m, in_edges_m, rpo_num, None)
        if al_truthy(has_loop)
        else None
    )
    lh_pfacts = (
        None
        if (lhs is None)
        else xa_air_opt_h_lh_fixpoint(lhs, rpo, blocks, preds_m, in_edges_m, rpo_num, idom, {}, 3)
    )
    all_vis = al_bool(al_num_eq(xa_air_opt_rn_count(rpo_num), nb))
    res = xa_air_opt_h_facts_rpo_loop(rpo, blocks, preds_m, in_edges_m, (None if al_truthy(all_vis) else rpo_num), idom, lh_pfacts, {}, {}, {}, {}, {}, {})
    subst = nth(0, res)
    blks_m = nth(1, res)
    changed = al_bool((al_len(blks_m) > 0))
    has_subst = al_bool((al_len(subst) > 0))
    if (al_truthy(changed) or al_truthy(has_subst)):
        next = (xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None) if al_truthy(changed) else blocks)
        return [
            (
                next
                if ((not al_truthy(has_subst)) or al_truthy(all_vis))
                else xa_air_opt_apply_subst_blks(next, 0, nb, subst, None)
            ),
            True,
            rpo_pair
        ]
    else:
        return [blocks, None, rpo_pair]

# Runs AIR-H fact propagation over raw block arrays and returns `(blocks . changed-p)`.
def xa_air_opt_h_facts_core(blocks, blkidx):
    r = xa_air_opt_h_facts_with_rpo(blocks, blkidx)
    return cons(nth(0, r), nth(1, r))

# Standalone AIR-H fact-propagation and redundant-check elimination pass on a function.
def xa_air_opt_h_facts(fn):
    r = xa_air_opt_h_facts_core(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn))
    if (tail(r) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(r))

# H-level Constant Folding & Branch Simplification
# Resolves an AIR-H operand to a tagged constant (nil, case-folded sym, or 61-bit fix) from immediates or cval-m.
def xa_air_opt_h_resolve_cval(opnd, cval_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-nil")):
            return cons(None, None)
        elif al_eq(tag, sym("imm-t")):
            return cons(sym("sym"), "t")
        elif al_eq(tag, sym("imm-sym")):
            return cons(sym("sym"), string_downcase(str(nth(1, opnd))))
        elif al_eq(tag, sym("imm-i")):
            n = nth(1, opnd)
            if al_truthy(xa_air_l_fixnum_fits(n)):
                return cons(sym("fix"), n)
            else:
                return None
        elif al_eq(tag, sym("var")):
            return cval_m.get(nth(1, opnd))
        elif al_eq(tag, sym("imm-data")):
            literals = cval_m.get(sym("literal-vecs"))
            v = (None if (literals is None) else literals.get(str(nth(1, opnd))))
            if (v is None):
                return None
            else:
                return cons(sym("vec"), v)
        else:
            return None

# Evaluates h.eq statically for identical SSA vars or resolved constants (folding t with sym t, case-insensitive).
def xa_air_opt_h_eval_eq(a_op, b_op, cval_m):
    if (al_eq(xa_air_v_op_tag(a_op), sym("var")) and
        al_eq(xa_air_v_op_tag(b_op), sym("var")) and
        al_equal(xa_air_v_op_arg1(a_op), xa_air_v_op_arg1(b_op))):
        return cons(True, True)
    else:
        ca = xa_air_opt_h_resolve_cval(a_op, cval_m)
        cb = xa_air_opt_h_resolve_cval(b_op, cval_m)
        if ((ca is None) or (cb is None)):
            return None
        else:
            ta = head(ca)
            tb = head(cb)
            if (not al_eq(ta, tb)):
                return cons(True, None)
            elif (al_eq(ta, None) or al_eq(ta, True)):
                return cons(True, True)
            elif al_eq(ta, sym("sym")):
                return cons(True, al_equal(tail(ca), tail(cb)))
            elif al_eq(ta, sym("fix")):
                return cons(True, al_bool(al_num_eq(tail(ca), tail(cb))))
            else:
                return None

# Constant-folds wrapping fixnum binary ops (h.fx.*), leaving division or modulo by zero unfolded.
def xa_air_opt_h_eval_fx_bin(opstr, a, b):
    if al_equal(opstr, "h.fx.add"):
        return cons(True, al_wrap((a + b)))
    elif al_equal(opstr, "h.fx.sub"):
        return cons(True, al_wrap((a - b)))
    elif al_equal(opstr, "h.fx.mul"):
        return cons(True, al_wrap((a * b)))
    elif al_equal(opstr, "h.fx.and"):
        return cons(True, (a & b))
    elif al_equal(opstr, "h.fx.or"):
        return cons(True, (a | b))
    elif al_equal(opstr, "h.fx.xor"):
        return cons(True, (a ^ b))
    elif al_equal(opstr, "h.fx.shl"):
        return cons(True, al_wrap((a << (b & 63))))
    elif al_equal(opstr, "h.fx.shr"):
        return cons(True, (a >> (b & 63)))
    elif (al_equal(opstr, "h.fx.div") and (not al_num_eq(b, 0))):
        return cons(True, al_wrap((a // b)))
    elif (al_equal(opstr, "h.fx.mod") and (not al_num_eq(b, 0))):
        return cons(True, (a % b))
    else:
        return None

# Constant-folds fixnum and generic numeric comparisons on two known fixnums.
def xa_air_opt_h_eval_fx_cmp(opstr, a, b):
    if (al_equal(opstr, "h.fx.eq") or al_equal(opstr, "h.num.eq")):
        return cons(True, al_bool(al_num_eq(a, b)))
    elif (al_equal(opstr, "h.fx.lt") or al_equal(opstr, "h.lt")):
        return cons(True, al_bool((a < b)))
    elif (al_equal(opstr, "h.fx.le") or al_equal(opstr, "h.le")):
        return cons(True, al_bool((a <= b)))
    elif (al_equal(opstr, "h.fx.gt") or al_equal(opstr, "h.gt")):
        return cons(True, al_bool((a > b)))
    elif (al_equal(opstr, "h.fx.ge") or al_equal(opstr, "h.ge")):
        return cons(True, al_bool((a >= b)))
    else:
        return None

# Constant-folds generic h.add/h.sub/h.mul on two fixnums only when the exact result fits in 61 bits
# so BigInt-promoting arithmetic is never mis-folded.
def xa_air_opt_h_eval_gen_arith(opstr, a, b):
    r = ((a + b) if al_equal(opstr, "h.add") else ((a - b) if al_equal(opstr, "h.sub") else ((a * b) if al_equal(opstr, "h.mul") else None)))
    if (numberp(r) and al_truthy(xa_air_l_fixnum_fits(r))):
        return cons(True, r)
    else:
        return None

# Evaluates safe scalar projections of a boxed static vector, preserving errors on other operands.
def xa_air_opt_h_cfold_vec_read(op, args, cval_m):
    a = xa_air_opt_h_resolve_cval(head(args), cval_m)
    if (not al_eq(head(a), sym("vec"))):
        return None
    else:
        v = tail(a)
        n = al_len(v)
        if al_equal(op, "h.vec.len"):
            return cons(sym("fix"), n)
        else:
            idx = xa_air_opt_h_resolve_cval(nth(1, args), cval_m)
            i = tail(idx)
            if (al_eq(head(idx), sym("fix")) and (i >= 0) and (i < n)):
                e = al_vec_ref(v, i)
                if (numberp(e) and (not f64p(e)) and al_truthy(xa_air_l_fixnum_fits(e))):
                    return cons(sym("fix"), e)
                else:
                    return None
            else:
                return None

# Intra-block AIR-H constant folding for immutable vector reads, predicates, and scalar arithmetic.
def xa_air_opt_h_cfold_insts(insts, i, n, cval_m, cb1_m, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), cval_m, cb1_m, chg]
    else:
        ins = al_vec_ref(insts, i)
        ia = (tail(ins) if pairp(ins) else None)
        dsts = (head(ia) if pairp(ia) else None)
        ib = (tail(ia) if pairp(ia) else None)
        op = (head(ib) if pairp(ib) else None)
        ic = (tail(ib) if pairp(ib) else None)
        args = (head(ic) if pairp(ic) else None)
        id = (tail(ic) if pairp(ic) else None)
        facts = (head(id) if pairp(id) else None)
        ie = (tail(id) if pairp(id) else None)
        src = (head(ie) if pairp(ie) else None)
        ig = (tail(ie) if pairp(ie) else None)
        attrs = (head(ig) if pairp(ig) else None)
        opstr = (op if stringp(op) else str(op))
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        if (al_equal(opstr, "h.const") and stringp(d0) and pairp(args)):
            cv = xa_air_opt_h_resolve_cval(nth(0, args), cval_m)
            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, (cval_m if (cv is None) else map_put(cval_m, d0, cv)), cb1_m, cons(ins, acc), chg)
        elif (al_equal(opstr, "h.refine") and stringp(d0) and pairp(args)):
            cv = xa_air_opt_h_resolve_cval(head(args), cval_m)
            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, (map_put(cval_m, d0, cv) if al_eq(head(cv), sym("vec")) else cval_m), cb1_m, cons(ins, acc), chg)
        elif (stringp(d0) and pairp(args) and (al_equal(opstr, "h.vec.len") or al_equal(opstr, "h.vec.ref"))):
            cv = xa_air_opt_h_cfold_vec_read(opstr, args, cval_m)
            if (cv is None):
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            else:
                ni = xa_air_mk_inst(dsts, "h.const", [[sym("imm-i"), tail(cv)]], ["fix"], src, None)
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, map_put(cval_m, d0, cv), cb1_m, cons(ni, acc), True)
        elif (al_equal(opstr, "h.is") and
            stringp(d0) and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind")) and
            al_equal(xa_air_v_op_arg1(head(args)), "vec") and
            al_eq(head(xa_air_opt_h_resolve_cval(nth(1, args), cval_m)), sym("vec"))):
            ni = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, True)
            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, sym("true")), cons(ni, acc), True)
        elif (al_equal(opstr, "h.null?") and stringp(d0) and pairp(args)):
            ca = xa_air_opt_h_resolve_cval(nth(0, args), cval_m)
            if (ca is None):
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            else:
                truth = al_eq(head(ca), None)
                nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth)
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (sym("true") if al_truthy(truth) else sym("false"))), cons(nins, acc), True)
        elif ((al_equal(opstr, "h.eq") or al_equal(opstr, "h.ne")) and
            stringp(d0) and
            pairp(args) and
            pairp(tail(args))):
            er = xa_air_opt_h_eval_eq(nth(0, args), nth(1, args), cval_m)
            if (er is None):
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            else:
                truth = (tail(er) if al_equal(opstr, "h.eq") else al_bool((not al_truthy(tail(er)))))
                nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth)
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (sym("true") if al_truthy(truth) else sym("false"))), cons(nins, acc), True)
        elif (stringp(d0) and pairp(args) and pairp(tail(args))):
            ca = xa_air_opt_h_resolve_cval(nth(0, args), cval_m)
            if ((not (ca is None)) and al_eq(head(ca), sym("fix"))):
                cb = xa_air_opt_h_resolve_cval(nth(1, args), cval_m)
                if ((not (cb is None)) and al_eq(head(cb), sym("fix"))):
                    av = tail(ca)
                    bv = tail(cb)
                    fxr = xa_air_opt_h_eval_fx_bin(opstr, av, bv)
                    gar = (xa_air_opt_h_eval_gen_arith(opstr, av, bv) if (fxr is None) else fxr)
                    if (not (gar is None)):
                        rv = xa_air_opt_fx_wrap(tail(gar))
                        nf = xa_air_opt_facts_add(xa_air_opt_facts_del_unique(facts), "fix")
                        nins = xa_air_mk_inst(dsts, "h.const", [[sym("imm-i"), rv]], nf, src, attrs)
                        return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, map_put(cval_m, d0, cons(sym("fix"), rv)), cb1_m, cons(nins, acc), True)
                    else:
                        cmpr = xa_air_opt_h_eval_fx_cmp(opstr, av, bv)
                        if (cmpr is None):
                            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
                        else:
                            truth = tail(cmpr)
                            nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth)
                            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (sym("true") if al_truthy(truth) else sym("false"))), cons(nins, acc), True)
                else:
                    return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            else:
                return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
        else:
            return xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)

# Strips "unique" and "young" ownership facts when folding a defining instruction into a constant.
def xa_air_opt_facts_del_unique(facts):
    return xa_air_opt_attrs_del_loop(xa_air_opt_attrs_del_loop(facts, "unique", None), "young", None)

# Rewrites a conditional br terminator into an unconditional jump when its b1 condition is statically known.
def xa_air_opt_cfold_term(term, cb1_m):
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br")):
        args = xa_air_term_args(term)
        c_op = nth(0, args)
        if al_eq(xa_air_v_op_tag(c_op), sym("var")):
            cv = cb1_m.get(xa_air_v_op_arg1(c_op))
            if (cv is None):
                return term
            else:
                tgt = (nth(1, args) if al_eq(cv, sym("true")) else nth(2, args))
                return xa_air_mk_term("jump", [tgt], xa_air_term_src(term), xa_air_term_attrs(term))
        else:
            return term
    else:
        return term

# Runs AIR-H constant folding and branch simplification across blocks in RPO order.
def xa_air_opt_h_cfold_rpo_loop(rpo, blocks, cval_m, cb1_m, blks_m):
    if (rpo is None):
        return blks_m
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ir = xa_air_opt_h_cfold_insts(insts, 0, al_len(insts), cval_m, cb1_m, None, None)
        ncval = nth(1, ir)
        ncb1 = nth(2, ir)
        ichg = nth(3, ir)
        term0 = xa_air_blk_term(blk)
        nterm = xa_air_opt_cfold_term(term0, ncb1)
        bchg = (ichg if al_truthy(ichg) else al_bool((not al_eq(nterm, term0))))
        nblks_m = (
            map_put(blks_m, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nterm,
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(bchg)
            else blks_m
        )
        return xa_air_opt_h_cfold_rpo_loop(tail(rpo), blocks, ncval, ncb1, nblks_m)

# Executes AIR-H constant folding and branch simplification on a block vector and merges modified blocks.
def xa_air_opt_h_cfold_with_rpo(blocks, blkidx, rpo_opt, literals):
    nb = al_len(blocks)
    if (nb <= 0):
        return cons(blocks, None)
    else:
        rpo = ([0] if al_num_eq(nb, 1) else (rpo_opt if (not (rpo_opt is None)) else head(xa_air_opt_blks_rpo(blocks, blkidx))))
        cvals = ({} if (literals is None) else map_put({}, sym("literal-vecs"), literals))
        blks_m = xa_air_opt_h_cfold_rpo_loop(rpo, blocks, cvals, {}, {})
        if al_num_eq(al_len(blks_m), 0):
            return cons(blocks, None)
        else:
            return cons(xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None), True)

# Runs AIR-H constant folding and branch simplification without a cached RPO, returning `(blocks . changed-p)`.
def xa_air_opt_h_cfold_core(blocks, blkidx):
    return xa_air_opt_h_cfold_with_rpo(blocks, blkidx, None, None)

# Standalone AIR-H constant-folding and branch-simplification pass on a function.
def xa_air_opt_h_cfold(fn):
    r = xa_air_opt_h_cfold_core(xa_air_fn_blocks(fn), xa_air_fn_blkidx(fn))
    if (tail(r) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(r))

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
        ia = (tail(ins) if pairp(ins) else None)
        dsts = ((head(ia) if pairp(ia) else None) if al_truthy(first) else dst_tail)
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
            ib = (tail(ia) if pairp(ia) else None)
            ic = (tail(ib) if pairp(ib) else None)
            return xa_air_opt_dce_live_sweep(blocks, todo, xa_air_opt_dce_live_ops((head(ic) if pairp(ic) else None), live), edits, b, insts, al_wrap((i - 1)), (cons(ins, acc) if al_truthy(changed) else None), changed, sym("start"))
    else:
        next_edits = (
            (
                lambda blk:
                    (
                        lambda ba:
                            (
                                lambda bb:
                                    (
                                        lambda bc:
                                            (
                                                lambda bd:
                                                    (
                                                        lambda be:
                                                            (
                                                                lambda bf:
                                                                    map_put(edits, b, xa_air_mk_blk(
                                                                        (head(ba) if pairp(ba) else None),
                                                                        (head(bb) if pairp(bb) else None),
                                                                        (head(bc) if pairp(bc) else None),
                                                                        xa_air_list_to_vec(acc),
                                                                        (head(be) if pairp(be) else None),
                                                                        (head(bf) if pairp(bf) else None)
                                                                    ))
                                                            )((tail(be) if pairp(be) else None))
                                                    )((tail(bd) if pairp(bd) else None))
                                            )((tail(bc) if pairp(bc) else None))
                                    )((tail(bb) if pairp(bb) else None))
                            )((tail(ba) if pairp(ba) else None))
                    )((tail(blk) if pairp(blk) else None))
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
            ba = (tail(blk) if pairp(blk) else None)
            bb = (tail(ba) if pairp(ba) else None)
            bc = (tail(bb) if pairp(bb) else None)
            bd = (tail(bc) if pairp(bc) else None)
            next_insts = (head(bd) if pairp(bd) else None)
            be = (tail(bd) if pairp(bd) else None)
            term = (head(be) if pairp(be) else None)
            return xa_air_opt_dce_live_sweep(blocks, tail(todo), (live if (term is None) else xa_air_opt_dce_live_ops(xa_air_term_args(term), live)), next_edits, next_b, next_insts, al_wrap((al_len(next_insts) - 1)), None, None, sym("start"))

# Start the reverse SSA sweep with no open block and a private mark set.
# local
def xa_air_opt_dce_live_blks(rev_rpo, blocks):
    return xa_air_opt_dce_live_sweep(blocks, rev_rpo, {}, {}, -1, None, -1, None, None, sym("start"))

# DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
# local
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

# H-level DCE & unreachable block pruning
# Prunes CFG-unreachable blocks and runs reverse-RPO effect-safe DCE on an AIR-H function.
def xa_air_opt_h_dce(fn):
    return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(fn))

# Bounded Leaf Inliner at AIR-H
# Rejects AIR-H candidates with instrumentation, a special entry ABI, or dynamic return arity.
def xa_air_opt_h_inline_fn_forbidden_attr_p(fn):
    attrs = xa_air_fn_attrs(fn)
    return al_or(
        xa_air_v_has_attr_p(attrs, "noinline"),
        lambda: al_or(
            xa_air_v_has_attr_p(attrs, "entry"),
            lambda: al_or(
                xa_air_v_has_attr_p(attrs, "noguard"),
                lambda: al_or(
                    xa_air_v_has_attr_p(attrs, "prof-fid"),
                    lambda: al_or(
                        xa_air_v_has_attr_p(attrs, "trace"),
                        lambda: al_or(xa_air_v_has_attr_p(attrs, "noreturn"), lambda: xa_air_v_has_attr_p(attrs, "var-results"))
                    )
                )
            )
        )
    )

# Checks whether any destination SSA value carries the "unique" FBIP ownership fact (blocking inlining).
def xa_air_opt_h_inline_dsts_unique_p(dsts, valtbl):
    if (dsts is None):
        return None
    elif al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_dst_name(head(dsts)), valtbl), "unique")):
        return True
    else:
        return xa_air_opt_h_inline_dsts_unique_p(tail(dsts), valtbl)

# Verifies that none of a candidate callee's parameters carry "unique" ownership facts.
def xa_air_opt_h_inline_params_ok_p(params, valtbl):
    if (params is None):
        return True
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        if (al_truthy(xa_air_v_has_fact_p(xa_air_v_param_facts(p), "unique")) or
            al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(nm, valtbl), "unique"))):
            return None
        else:
            return xa_air_opt_h_inline_params_ok_p(tail(params), valtbl)

# Ensures every imm-data operand in a candidate callee references immutable data, including boxed vector literals.
def xa_air_opt_h_inline_data_ok_p(args, data_kinds):
    if (args is None):
        return True
    else:
        a = head(args)
        if al_eq(xa_air_v_op_tag(a), sym("imm-data")):
            dk = data_kinds.get(str(xa_air_v_op_arg1(a)))
            if (al_equal(dk, "string") or
                al_equal(dk, "symbol") or
                al_equal(dk, "bigint") or
                al_equal(dk, "vec")):
                return xa_air_opt_h_inline_data_ok_p(tail(args), data_kinds)
            else:
                return None
        else:
            return xa_air_opt_h_inline_data_ok_p(tail(args), data_kinds)

# Checks whether an instruction is safe to clone during AIR-H inlining: no calls, scoping/closure/case/low-level ops,
# consuming ops, unique facts, disallowed op flags, or mutable data references. `h.refine` is allowed only in
# multi-block DAG callees (`allow-refine-p`) and only when its input is a `val`-typed `'var` (so `bind-params`
# always preserves `'var` invariants after parameter substitution).
def xa_air_opt_h_inline_inst_ok_p(ins, valtbl, data_kinds, allow_refine_p):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    info = xa_air_op_info(op)
    if (info is None):
        return None
    else:
        flags = xa_air_v_op_flags(info)
        if al_truthy(xa_air_v_any_call_op_p(opstr)):
            return None
        elif al_equal(opstr, "h.refine"):
            args = xa_air_inst_args(ins)
            a0 = (head(args) if pairp(args) else None)
            ty0 = (
                xa_air_v_op_type(a0, valtbl)
                if ((not (a0 is None)) and al_eq(xa_air_v_op_tag(a0), sym("var")))
                else None
            )
            return (
                (
                    al_bool((not (ty0 is None))) and
                    (
                        al_equal(str(ty0), "val") and
                        (
                            al_bool((not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))) and
                            al_bool((not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), valtbl))))
                        )
                    )
                )
                if al_truthy(allow_refine_p)
                else None
            )
        elif (al_equal(opstr, "h.catch.enter") or
            al_equal(opstr, "h.catch.exit") or
            al_equal(opstr, "h.arena.enter") or
            al_equal(opstr, "h.arena.exit") or
            al_equal(opstr, "h.clo.new") or
            al_equal(opstr, "h.case") or
            al_equal(opstr, "l.alloca") or
            al_equal(opstr, "l.clo.self") or
            al_equal(opstr, "l.sys") or
            al_equal(opstr, "l.tc.load") or
            al_equal(opstr, "l.tc.store")):
            return None
        elif (not al_num_eq((flags & 1510), 0)):
            return None
        elif al_truthy(xa_air_v_is_consuming_p(ins)):
            return None
        elif al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")):
            return None
        elif al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), valtbl)):
            return None
        elif (not al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), data_kinds))):
            return None
        else:
            return True

# Verifies that every instruction in a candidate callee block passes AIR-H inline safety checks.
def xa_air_opt_h_inline_insts_ok_p(insts, i, n, valtbl, data_kinds, allow_refine_p):
    if (i >= n):
        return True
    elif (not al_truthy(xa_air_opt_h_inline_inst_ok_p(al_vec_ref(insts, i), valtbl, data_kinds, allow_refine_p))):
        return None
    else:
        return xa_air_opt_h_inline_insts_ok_p(insts, al_wrap((i + 1)), n, valtbl, data_kinds, allow_refine_p)

# Validates a candidate callee terminator: arity-matching ret, or jump/br/switch when multi-block inlining is enabled.
def xa_air_opt_h_inline_term_ok_p(term, nrets, data_kinds, allow_ctrl_p):
    if (term is None):
        return None
    else:
        opstr = str(xa_air_term_op(term))
        targs = xa_air_term_args(term)
        return (
            (al_bool(al_num_eq(xa_list_len(targs), nrets)) if al_equal(opstr, "ret") else (True if (al_truthy(allow_ctrl_p) and
                (al_equal(opstr, "jump") or al_equal(opstr, "br") or al_equal(opstr, "switch"))) else None))
            if al_truthy(xa_air_opt_h_inline_data_ok_p(targs, data_kinds))
            else None
        )

# Verifies that every 'blk-ref and 'sw-arm target in a candidate terminator resolves in the callee's blkidx.
def xa_air_opt_h_inline_term_refs_valid_p(ops, blkidx):
    if (ops is None):
        return True
    else:
        op = head(ops)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("blk-ref")):
            if (blkidx.get(xa_air_v_op_arg1(op)) is None):
                return None
            else:
                return xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            if ((not al_eq(xa_air_v_op_tag(bref), sym("blk-ref"))) or
                (blkidx.get(xa_air_v_op_arg1(bref)) is None)):
                return None
            else:
                return xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)
        else:
            return xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)

# Checks whether block 0 has any incoming CFG edge, which disqualifies entry-block splicing during multi-block inlining.
def xa_air_opt_h_inline_entry_has_pred_p(blocks, b, nb, blkidx):
    if (b >= nb):
        return None
    else:
        succs = xa_air_opt_blk_succs(al_vec_ref(blocks, b), blkidx)
        if al_truthy(xa_air_opt_list_has_eq_p(succs, 0)):
            return True
        else:
            return xa_air_opt_h_inline_entry_has_pred_p(blocks, al_wrap((b + 1)), nb, blkidx)

# Iterative three-color DFS (gray=1, black=2) detecting back-edges from one starting block in a callee CFG.
def xa_air_opt_h_inline_dfs_acyclic(stk, color, blocks, blkidx):
    if (stk is None):
        return cons(True, color)
    else:
        top = head(stk)
        b = head(top)
        rem = tail(top)
        if (rem is None):
            return xa_air_opt_h_inline_dfs_acyclic(tail(stk), map_put(color, b, 2), blocks, blkidx)
        else:
            s = head(rem)
            nstk = cons(cons(b, tail(rem)), tail(stk))
            sc = color.get(s)
            if ((not (sc is None)) and al_num_eq(sc, 1)):
                return cons(None, color)
            elif ((not (sc is None)) and al_num_eq(sc, 2)):
                return xa_air_opt_h_inline_dfs_acyclic(nstk, color, blocks, blkidx)
            else:
                ss = xa_air_opt_blk_succs(al_vec_ref(blocks, s), blkidx)
                return xa_air_opt_h_inline_dfs_acyclic(cons(cons(s, ss), nstk), map_put(color, s, 1), blocks, blkidx)

# Runs three-color cycle detection across all blocks of a callee to prove its CFG is a DAG.
def xa_air_opt_h_inline_acyclic_all_p(b, nb, color, blocks, blkidx):
    if (b >= nb):
        return True
    elif (not (color.get(b) is None)):
        return xa_air_opt_h_inline_acyclic_all_p(al_wrap((b + 1)), nb, color, blocks, blkidx)
    else:
        ss = xa_air_opt_blk_succs(al_vec_ref(blocks, b), blkidx)
        dr = xa_air_opt_h_inline_dfs_acyclic([cons(b, ss)], map_put(color, b, 1), blocks, blkidx)
        if (head(dr) is None):
            return None
        else:
            return xa_air_opt_h_inline_acyclic_all_p(al_wrap((b + 1)), nb, tail(dr), blocks, blkidx)

# Proves a multi-block callee is acyclic and has an entry block with no predecessors before splicing.
def xa_air_opt_h_inline_acyclic_p(blocks, blkidx):
    nb = al_len(blocks)
    return (
        xa_air_opt_h_inline_acyclic_all_p(0, nb, {}, blocks, blkidx)
        if (not al_truthy(xa_air_opt_h_inline_entry_has_pred_p(blocks, 0, nb, blkidx)))
        else None
    )

# Validates the instruction budget (`max-insts` whole-callee cap), presence of at least one return, and clone
# safety of a DAG candidate. Multiple `ret` blocks are allowed: `xa-air-opt-h-inline-clone-term` converts each
# into a `jump post-bname <retval>`, so all rets converge on the caller's split continuation block.
def xa_air_opt_h_inline_multi_blks_ok_p(blocks, b, nb, nrets, valtbl, blkidx, data_kinds, tot_insts, ret_count, max_insts):
    if (b >= nb):
        return al_bool((ret_count >= 1))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        ntot = al_wrap((tot_insts + ni))
        term = xa_air_blk_term(blk)
        nret = (al_wrap((ret_count + 1)) if al_equal(str(xa_air_term_op(term)), "ret") else ret_count)
        if ((al_wrap((ntot + nb)) <= max_insts) and
            (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) and
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), valtbl)) and
            al_truthy(xa_air_opt_h_inline_insts_ok_p(insts, 0, ni, valtbl, data_kinds, True)) and
            al_truthy(xa_air_opt_h_inline_term_ok_p(term, nrets, data_kinds, True)) and
            al_truthy(xa_air_opt_h_inline_term_refs_valid_p(xa_air_term_args(term), blkidx))):
            return xa_air_opt_h_inline_multi_blks_ok_p(blocks, al_wrap((b + 1)), nb, nrets, valtbl, blkidx, data_kinds, ntot, nret, max_insts)
        else:
            return None

# Classifies a small leaf or bounded acyclic decision tree for inlining under the caller's growth budget. The raised
# `320`-inst multi-block instruction cap and the 7..48-block window apply only to pure (`caps == 0`) callees (paired
# with a 360-inst pure caller budget in `xa-air-opt-h-inline-insts`); impure callees keep the original `<= 35`
# per-callee cap and the `<= 6`-block window.
def xa_air_opt_h_inline_callee_ok_p(fn, data_kinds):
    if al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn)):
        return None
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        valtbl = xa_air_fn_valtbl(fn)
        nrets = xa_list_len(xa_air_fn_rets(fn))
        pure_p = al_equal(xa_air_fn_caps(fn), 0)
        max_insts = (320 if al_truthy(pure_p) else 35)
        if al_num_eq(nb, 1):
            blk0 = blocks[0]
            insts = xa_air_blk_insts(blk0)
            term = xa_air_blk_term(blk0)
            return (
                (
                    (
                        (
                            (
                                xa_air_opt_h_inline_insts_ok_p(insts, 0, al_len(insts), valtbl, data_kinds, None)
                                if al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(fn), valtbl))
                                else None
                            )
                            if al_num_eq(xa_list_len(xa_air_blk_params(blk0)), xa_list_len(xa_air_fn_params(fn)))
                            else None
                        )
                        if al_truthy(xa_air_opt_h_inline_term_ok_p(term, nrets, data_kinds, None))
                        else None
                    )
                    if (al_len(insts) <= 20)
                    else None
                )
                if (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk0), "handler")))
                else None
            )
        elif ((nb >= 2) and (nrets <= 1) and ((al_truthy(pure_p) and (nb <= 48)) or (nb <= 6))):
            blk0 = blocks[0]
            blkidx = xa_air_fn_blkidx(fn)
            return (
                (
                    xa_air_opt_h_inline_acyclic_p(blocks, blkidx)
                    if al_truthy(xa_air_opt_h_inline_multi_blks_ok_p(blocks, 0, nb, nrets, valtbl, blkidx, data_kinds, 0, 0, max_insts))
                    else None
                )
                if al_num_eq(xa_list_len(xa_air_blk_params(blk0)), xa_list_len(xa_air_fn_params(fn)))
                else None
            )
        else:
            return None

# Indexes static data kinds for cloning and retains boxed literal payloads for read folding.
def xa_air_opt_h_inline_build_data_kinds(data_list, acc):
    if (data_list is None):
        return acc
    else:
        d = head(data_list)
        name = str(nth(0, d))
        kind = str(nth(1, d))
        payload = nth(2, d)
        next = map_put(acc, name, kind)
        return xa_air_opt_h_inline_build_data_kinds(tail(data_list), (
            (
                lambda old:
                    map_put(next, sym("literal-vecs"), map_put(({} if (old is None) else old), name, payload))
            )(acc.get(sym("literal-vecs")))
            if (al_equal(kind, "vec") and vecp(payload))
            else next
        ))

# Collects all module functions passing xa-air-opt-h-inline-callee-ok-p into a callee lookup map.
def xa_air_opt_h_inline_build_cands(fns, data_kinds, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        nacc = (
            map_put(acc, xa_air_fn_name(fn), fn)
            if al_truthy(xa_air_opt_h_inline_callee_ok_p(fn, data_kinds))
            else acc
        )
        return xa_air_opt_h_inline_build_cands(tail(fns), data_kinds, nacc)

# Verifies that call-site argument count and SSA types exactly match the callee's entry parameters.
def xa_air_opt_h_inline_args_match_p(cargs, cparams, valtbl):
    if ((cargs is None) and (cparams is None)):
        return True
    elif ((cargs is None) or (cparams is None)):
        return None
    else:
        aty = xa_air_v_op_type(head(cargs), valtbl)
        pty = xa_air_v_param_type(head(cparams))
        if ((not (aty is None)) and al_truthy(xa_air_type_eq_p(aty, pty))):
            return xa_air_opt_h_inline_args_match_p(tail(cargs), tail(cparams), valtbl)
        else:
            return None

# Verifies that call-site destination count and SSA types exactly match the callee's return signature.
def xa_air_opt_h_inline_dsts_match_p(dsts, frets):
    if ((dsts is None) and (frets is None)):
        return True
    elif ((dsts is None) or (frets is None)):
        return None
    else:
        if al_truthy(xa_air_type_eq_p(xa_air_v_dst_type(head(dsts)), head(frets))):
            return xa_air_opt_h_inline_dsts_match_p(tail(dsts), tail(frets))
        else:
            return None

# Substitutes a cloned callee 'var operand through the inliner's fresh-name/argument map.
def xa_air_opt_h_inline_subst_op(opnd, subst):
    if (pairp(opnd) and al_eq(head(opnd), sym("var"))):
        rep = subst.get(nth(1, opnd))
        if (rep is None):
            return opnd
        else:
            return rep
    else:
        return opnd

# Applies the inliner's variable-renaming map across a list of cloned callee operands.
def xa_air_opt_h_inline_subst_ops(ops, subst, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_inline_subst_ops(tail(ops), subst, cons(xa_air_opt_h_inline_subst_op(head(ops), subst), acc))

# Rewrites variable names inside ("len-of" v) facts on cloned instructions, dropping the fact if replaced by a non-var.
def xa_air_opt_h_inline_rename_fact(f, subst):
    if (pairp(f) and al_equal(head(f), "len-of") and pairp(tail(f))):
        rep = xa_air_opt_h_inline_subst_op([sym("var"), nth(1, f)], subst)
        if al_eq(xa_air_v_op_tag(rep), sym("var")):
            return ["len-of", xa_air_v_op_arg1(rep)]
        else:
            return None
    else:
        return f

# Renames all variable-bearing facts on a cloned callee instruction.
def xa_air_opt_h_inline_rename_facts(facts, subst, acc):
    if (facts is None):
        return reverse(acc)
    else:
        nf = xa_air_opt_h_inline_rename_fact(head(facts), subst)
        return xa_air_opt_h_inline_rename_facts(tail(facts), subst, (acc if (nf is None) else cons(nf, acc)))

# Binds callee parameters to call-site args, materializing h.const temps for non-var val args to keep 'var invariants.
def xa_air_opt_h_inline_bind_params(cparams, cargs, src, used_names, cur_vt, cnt, inl_subst, acc, emitted):
    if (cparams is None):
        return [used_names, cur_vt, cnt, inl_subst, acc, emitted]
    else:
        p = head(cparams)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        carg = head(cargs)
        if al_eq(xa_air_v_op_tag(carg), sym("var")):
            return xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, used_names, cur_vt, cnt, map_put(inl_subst, pname, carg), acc, emitted)
        elif al_equal(str(pty), "val"):
            fr = xa_air_opt_fresh_var((pname + "_i"), cnt, used_names)
            tname = head(fr)
            ncnt = tail(fr)
            nused = map_put(used_names, tname, True)
            pf = xa_air_opt_h_def_proven_fact("h.const", [carg])
            nfacts = (None if (pf is None) else [pf])
            cins = xa_air_mk_inst([[tname, "val"]], "h.const", [carg], nfacts, src, None)
            ncur_vt = map_put(cur_vt, tname, [-1, "val", nfacts, -1, -1, "h.const"])
            nsubst = map_put(inl_subst, pname, [sym("var"), tname])
            return xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, nused, ncur_vt, ncnt, nsubst, cons(cins, acc), al_wrap((emitted + 1)))
        else:
            return xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, used_names, cur_vt, cnt, map_put(inl_subst, pname, carg), acc, emitted)

# Allocates caller-unique SSA names for a cloned instruction's destinations and records them in inl-subst and valtbl.
def xa_air_opt_h_inline_rename_dsts(cdsts, inst_facts, op, used_names, cur_vt, cnt, inl_subst, acc):
    if (cdsts is None):
        return [reverse(acc), used_names, cur_vt, cnt, inl_subst]
    else:
        d = head(cdsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        fr = xa_air_opt_fresh_var((dname + "_i"), cnt, used_names)
        ndname = head(fr)
        ncnt = tail(fr)
        nused = map_put(used_names, ndname, True)
        ncur_vt = map_put(cur_vt, ndname, [-1, dty, inst_facts, -1, -1, op])
        nsubst = map_put(inl_subst, dname, [sym("var"), ndname])
        return xa_air_opt_h_inline_rename_dsts(tail(cdsts), inst_facts, op, nused, ncur_vt, ncnt, nsubst, cons([ndname, dty], acc))

# Clones a callee block's instructions into the caller with fresh destinations, substituted args, renamed facts, and source spans.
def xa_air_opt_h_inline_clone_insts(cinsts, i, n, call_src, used_names, cur_vt, cnt, inl_subst, acc):
    if (i >= n):
        return [used_names, cur_vt, cnt, inl_subst, acc]
    else:
        cins = al_vec_ref(cinsts, i)
        op = xa_air_inst_op(cins)
        cfacts = xa_air_inst_facts(cins)
        nargs = xa_air_opt_h_inline_subst_ops(xa_air_inst_args(cins), inl_subst, None)
        dr = xa_air_opt_h_inline_rename_dsts(xa_air_inst_dsts(cins), cfacts, op, used_names, cur_vt, cnt, inl_subst, None)
        ndsts = nth(0, dr)
        u1 = nth(1, dr)
        vt1 = nth(2, dr)
        cnt1 = nth(3, dr)
        sub1 = nth(4, dr)
        nfacts = xa_air_opt_h_inline_rename_facts(cfacts, sub1, None)
        csrc = (lambda s: (call_src if (s is None) else s))(xa_air_inst_src(cins))
        nins = xa_air_mk_inst(ndsts, op, nargs, nfacts, csrc, xa_air_inst_attrs(cins))
        return xa_air_opt_h_inline_clone_insts(cinsts, al_wrap((i + 1)), n, call_src, u1, vt1, cnt1, sub1, cons(nins, acc))

# Wires single-block callee return values to call destinations via ret-subst (for vars) or materialized const ops (for immediates).
def xa_air_opt_h_inline_bind_rets(dsts, srets, src, ret_subst, acc, emitted):
    if (dsts is None):
        return [ret_subst, acc, emitted]
    else:
        d = head(dsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        r = head(srets)
        if al_eq(xa_air_v_op_tag(r), sym("var")):
            return xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, map_put(ret_subst, dname, r), acc, emitted)
        elif al_equal(str(dty), "val"):
            pf = xa_air_opt_h_def_proven_fact("h.const", [r])
            nfacts = (None if (pf is None) else [pf])
            cins = xa_air_mk_inst([d], "h.const", [r], nfacts, src, None)
            return xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, ret_subst, cons(cins, acc), al_wrap((emitted + 1)))
        elif (al_equal(str(dty), "i64") and al_eq(xa_air_v_op_tag(r), sym("imm-i"))):
            cins = xa_air_mk_inst([d], "l.add", [r, [sym("imm-i"), 0]], None, src, None)
            return xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, ret_subst, cons(cins, acc), al_wrap((emitted + 1)))
        else:
            return xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, map_put(ret_subst, dname, r), acc, emitted)

# Sums instruction counts across a callee's blocks to enforce the per-caller 200-inst inlining budget.
def xa_air_opt_h_inline_count_insts_blks(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_h_inline_count_insts_blks(blocks, al_wrap((b + 1)), nb, al_wrap((acc + al_len(xa_air_blk_insts(al_vec_ref(blocks, b))))))

# Seeds the caller's used-block-name set so cloned callee blocks and split continuations never collide.
def xa_air_opt_h_inline_seed_bnames(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_h_inline_seed_bnames(blocks, al_wrap((b + 1)), nb, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, b)), True))

# Allocates fresh caller-unique block names for every block of a multi-block callee.
def xa_air_opt_h_inline_alloc_bnames(blocks, b, nb, used_bnames, b_cnt, bname_map):
    if (b >= nb):
        return [used_bnames, b_cnt, bname_map]
    else:
        old_bn = xa_air_blk_name(al_vec_ref(blocks, b))
        fr = xa_air_opt_fresh_var((old_bn + "_ib"), b_cnt, used_bnames)
        new_bn = head(fr)
        ncnt = tail(fr)
        return xa_air_opt_h_inline_alloc_bnames(blocks, al_wrap((b + 1)), nb, map_put(used_bnames, new_bn, True), ncnt, map_put(bname_map, old_bn, new_bn))

# Allocates fresh SSA names for a cloned non-entry callee block's parameters and updates inl-subst and valtbl.
def xa_air_opt_h_inline_rename_bparams(bparams, used_names, cur_vt, cnt, inl_subst, acc):
    if (bparams is None):
        return [reverse(acc), used_names, cur_vt, cnt, inl_subst]
    else:
        p = head(bparams)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        pfacts = xa_air_v_param_facts(p)
        fr = xa_air_opt_fresh_var((pname + "_i"), cnt, used_names)
        npname = head(fr)
        ncnt = tail(fr)
        nused = map_put(used_names, npname, True)
        ncur_vt = map_put(cur_vt, npname, [-1, pty, pfacts, -1, -1, "param"])
        nsubst = map_put(inl_subst, pname, [sym("var"), npname])
        return xa_air_opt_h_inline_rename_bparams(tail(bparams), nused, ncur_vt, ncnt, nsubst, cons([npname, pty, pfacts], acc))

# Remaps a cloned 'blk-ref target label through bname-map and substitutes its block-argument operands.
def xa_air_opt_h_inline_rewrite_blk_ref(opnd, inl_subst, bname_map):
    old_bn = nth(1, opnd)
    new_bn = bname_map.get(old_bn)
    return [
        sym("blk-ref"),
        (old_bn if (new_bn is None) else new_bn),
        xa_air_opt_h_inline_subst_ops(nth(2, opnd), inl_subst, None)
    ]

# Rewrites a single terminator operand ('var, 'blk-ref, or 'sw-arm) for a cloned callee block.
def xa_air_opt_h_inline_rewrite_term_op(opnd, inl_subst, bname_map):
    if (not pairp(opnd)):
        return opnd
    else:
        tag = head(opnd)
        if al_eq(tag, sym("var")):
            return xa_air_opt_h_inline_subst_op(opnd, inl_subst)
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_opt_h_inline_rewrite_blk_ref(opnd, inl_subst, bname_map)
        elif al_eq(tag, sym("sw-arm")):
            tgt = nth(2, opnd)
            return [
                sym("sw-arm"),
                nth(1, opnd),
                (
                    xa_air_opt_h_inline_rewrite_blk_ref(tgt, inl_subst, bname_map)
                    if (pairp(tgt) and al_eq(head(tgt), sym("blk-ref")))
                    else tgt
                )
            ]
        else:
            return opnd

# Rewrites all operands of a cloned callee block's non-return terminator.
def xa_air_opt_h_inline_rewrite_term_ops(ops, inl_subst, bname_map, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_inline_rewrite_term_ops(tail(ops), inl_subst, bname_map, cons(xa_air_opt_h_inline_rewrite_term_op(head(ops), inl_subst, bname_map), acc))

# Clones a multi-block callee terminator, lowering ret into a jump to the caller's split continuation block.
def xa_air_opt_h_inline_clone_term(term, post_bname, call_src, inl_subst, bname_map):
    opstr = str(xa_air_term_op(term))
    targs = xa_air_term_args(term)
    tsrc = (lambda s: (call_src if (s is None) else s))(xa_air_term_src(term))
    if al_equal(opstr, "ret"):
        srets = xa_air_opt_h_inline_subst_ops(targs, inl_subst, None)
        return xa_air_mk_term("jump", [[sym("blk-ref"), post_bname, srets]], tsrc, None)
    else:
        return xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_opt_h_inline_rewrite_term_ops(targs, inl_subst, bname_map, None),
            tsrc,
            xa_air_term_attrs(term)
        )

# Clones a multi-block callee's blocks in RPO order into extra-blks-m so value renamings dominate all cloned uses.
def xa_air_opt_h_inline_clone_blks_rpo(crpo, cblocks, bname_map, post_bname, call_src, used_names, cur_vt, cnt, inl_subst, next_bid, extra_blks_m):
    if (crpo is None):
        return [used_names, cur_vt, cnt, inl_subst, next_bid, extra_blks_m]
    else:
        cb = head(crpo)
        cblk = al_vec_ref(cblocks, cb)
        new_bn = bname_map.get(xa_air_blk_name(cblk))
        pr = (
            [None, used_names, cur_vt, cnt, inl_subst]
            if al_num_eq(cb, 0)
            else xa_air_opt_h_inline_rename_bparams(xa_air_blk_params(cblk), used_names, cur_vt, cnt, inl_subst, None)
        )
        nbparams = nth(0, pr)
        cinsts = xa_air_blk_insts(cblk)
        cl = xa_air_opt_h_inline_clone_insts(cinsts, 0, al_len(cinsts), call_src, nth(1, pr), nth(2, pr), nth(3, pr), nth(4, pr), None)
        ninsts = xa_air_list_to_vec(reverse(nth(4, cl)))
        nterm = xa_air_opt_h_inline_clone_term(xa_air_blk_term(cblk), post_bname, call_src, nth(3, cl), bname_map)
        __th_1 = cblk
        __th_2 = xa_air_blk_attrs(__th_1)
        __th_3 = xa_air_mk_blk(next_bid, new_bn, nbparams, ninsts, nterm, __th_2)
        __th_4 = map_put(extra_blks_m, next_bid, __th_3)
        return xa_air_opt_h_inline_clone_blks_rpo(tail(crpo), cblocks, bname_map, post_bname, call_src, nth(0, cl), nth(1, cl), nth(2, cl), nth(3, cl), al_wrap((next_bid + 1)), __th_4)

# Scans a caller block to inline eligible direct calls (enforcing caps, noinline, unique facts, types, and the 200-inst cap),
# splicing single-block leaves inline and splitting the block around cloned multi-block DAG callees.
def xa_air_opt_h_inline_insts(insts, i, n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, acc, chg):
    if (i >= n):
        return [
            xa_air_list_to_vec(reverse(acc)),
            cur_bid,
            cur_bname,
            cur_bparams,
            cur_battrs,
            used_names,
            cur_vt,
            cnt,
            used_bnames,
            b_cnt,
            next_bid,
            ret_subst,
            added,
            blks_m,
            extra_blks_m,
            chg
        ]
    else:
        orig = al_vec_ref(insts, i)
        ins = (orig if al_num_eq(al_len(ret_subst), 0) else xa_air_opt_subst_inst(orig, ret_subst))
        sub_chg = al_bool((not al_eq(ins, orig)))
        op = xa_air_inst_op(ins)
        opstr = (op if stringp(op) else str(op))
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        attrs = xa_air_inst_attrs(ins)
        callee = (
            (
                lambda cn:
                    (None if al_equal(cn, caller_name) else cand_map.get(cn))
            )(str(xa_air_v_op_arg1(head(args))))
            if (al_equal(opstr, "call") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "noinline"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "cap"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "caps"))) and
                (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))) and
                (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, cur_vt))))
            else None
        )
        if (callee is None):
            return xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, cons(ins, acc), (chg if al_truthy(chg) else sub_chg))
        else:
            callee_caps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(callee))
            cargs = tail(args)
            cblocks = xa_air_fn_blocks(callee)
            cnb = al_len(cblocks)
            cblk0 = cblocks[0]
            cparams = xa_air_blk_params(cblk0)
            tot_cni = (
                al_len(xa_air_blk_insts(cblk0))
                if al_num_eq(cnb, 1)
                else xa_air_opt_h_inline_count_insts_blks(cblocks, 0, cnb, 0)
            )
            est_max = al_wrap((tot_cni + al_wrap((xa_list_len(cargs) + al_wrap((xa_list_len(dsts) + cnb))))))
            rets_ok = (
                al_bool(al_num_eq(xa_list_len(dsts), xa_list_len(xa_air_term_args(xa_air_blk_term(cblk0)))))
                if al_num_eq(cnb, 1)
                else (
                    al_bool((xa_list_len(dsts) <= 1)) and
                    al_bool(al_num_eq(xa_list_len(dsts), xa_list_len(xa_air_fn_rets(callee))))
                )
            )
            caller_budget = (360 if al_num_eq(callee_caps, 0) else 200)
            can_inline = (
                (
                    (
                        (xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(callee)) if al_truthy(rets_ok) else None)
                        if al_truthy(xa_air_opt_h_inline_args_match_p(cargs, cparams, cur_vt))
                        else None
                    )
                    if (al_wrap((added + est_max)) <= caller_budget)
                    else None
                )
                if al_truthy(xa_air_cap_allowed_p(callee_caps, caller_caps))
                else None
            )
            if (can_inline is None):
                return xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, cons(ins, acc), (chg if al_truthy(chg) else sub_chg))
            elif al_num_eq(cnb, 1):
                cinsts = xa_air_blk_insts(cblk0)
                cni = al_len(cinsts)
                ret_args = xa_air_term_args(xa_air_blk_term(cblk0))
                csrc = xa_air_inst_src(ins)
                bp = xa_air_opt_h_inline_bind_params(cparams, cargs, csrc, used_names, cur_vt, cnt, {}, acc, 0)
                cl = xa_air_opt_h_inline_clone_insts(cinsts, 0, cni, csrc, nth(0, bp), nth(1, bp), nth(2, bp), nth(3, bp), nth(4, bp))
                srets = xa_air_opt_h_inline_subst_ops(ret_args, nth(3, cl), None)
                br = xa_air_opt_h_inline_bind_rets(dsts, srets, csrc, ret_subst, nth(4, cl), 0)
                net_added = al_wrap((al_wrap((cni + al_wrap((nth(5, bp) + nth(2, br))))) - 1))
                return xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, nth(0, cl), nth(1, cl), nth(2, cl), used_bnames, b_cnt, next_bid, nth(0, br), al_wrap((added + net_added)), blks_m, extra_blks_m, nth(1, br), True)
            else:
                csrc = xa_air_inst_src(ins)
                bp = xa_air_opt_h_inline_bind_params(cparams, cargs, csrc, used_names, cur_vt, cnt, {}, acc, 0)
                u1 = nth(0, bp)
                vt1 = nth(1, bp)
                cnt1 = nth(2, bp)
                inl_sub1 = nth(3, bp)
                pre_acc = nth(4, bp)
                bp_emit = nth(5, bp)
                abn = xa_air_opt_h_inline_alloc_bnames(cblocks, 0, cnb, used_bnames, b_cnt, {})
                ub1 = nth(0, abn)
                bc1 = nth(1, abn)
                bname_map = nth(2, abn)
                post_fr = xa_air_opt_fresh_var((cur_bname + "_post"), bc1, ub1)
                post_bn = head(post_fr)
                bc2 = tail(post_fr)
                ub2 = map_put(ub1, post_bn, True)
                cb0_bn = bname_map.get(xa_air_blk_name(cblk0))
                pre_term = xa_air_mk_term("jump", [[sym("blk-ref"), cb0_bn, None]], csrc, None)
                pre_blk = xa_air_mk_blk(
                    cur_bid,
                    cur_bname,
                    cur_bparams,
                    xa_air_list_to_vec(reverse(pre_acc)),
                    pre_term,
                    cur_battrs
                )
                blks_m1 = (map_put(blks_m, cur_bid, pre_blk) if (cur_bid < orig_nb) else blks_m)
                ex1 = (map_put(extra_blks_m, cur_bid, pre_blk) if (cur_bid >= orig_nb) else extra_blks_m)
                crpo = head(xa_air_opt_blks_rpo(cblocks, xa_air_fn_blkidx(callee)))
                clb = xa_air_opt_h_inline_clone_blks_rpo(crpo, cblocks, bname_map, post_bn, csrc, u1, vt1, cnt1, inl_sub1, next_bid, ex1)
                u2 = nth(0, clb)
                vt2 = nth(1, clb)
                cnt2 = nth(2, clb)
                next_bid1 = nth(4, clb)
                ex2 = nth(5, clb)
                post_bid = next_bid1
                next_bid2 = al_wrap((post_bid + 1))
                post_params = (
                    (
                        lambda d0:
                            [[xa_air_v_dst_name(d0), xa_air_v_dst_type(d0), xa_air_inst_facts(ins)]]
                    )(head(dsts))
                    if pairp(dsts)
                    else None
                )
                net_added = al_wrap((tot_cni + al_wrap((bp_emit + cnb))))
                return xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, post_bid, post_bn, post_params, None, orig_nb, u2, vt2, cnt2, ub2, bc2, next_bid2, ret_subst, al_wrap((added + net_added)), blks_m1, ex2, None, True)

# Walks caller blocks in RPO order to inline calls, rewrite terminators with ret-subst, and collect split blocks.
def xa_air_opt_h_inline_rpo_loop(rpo, blocks, orig_nb, caller_name, caller_caps, cand_map, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m):
    if (rpo is None):
        return [ret_subst, blks_m, extra_blks_m, next_bid]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ir = xa_air_opt_h_inline_insts(insts, 0, al_len(insts), caller_name, caller_caps, cand_map, b, xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, None, None)
        ninsts = nth(0, ir)
        fin_bid = nth(1, ir)
        fin_bn = nth(2, ir)
        fin_bp = nth(3, ir)
        fin_ba = nth(4, ir)
        u1 = nth(5, ir)
        vt1 = nth(6, ir)
        cnt1 = nth(7, ir)
        ub1 = nth(8, ir)
        bc1 = nth(9, ir)
        nbid1 = nth(10, ir)
        rsub1 = nth(11, ir)
        add1 = nth(12, ir)
        blks_m1 = nth(13, ir)
        ex1 = nth(14, ir)
        ichg = nth(15, ir)
        term0 = xa_air_blk_term(blk)
        nterm = xa_air_opt_subst_term(term0, rsub1)
        bchg = (ichg if al_truthy(ichg) else al_bool((not al_eq(nterm, term0))))
        fin_blk = (
            xa_air_mk_blk(fin_bid, fin_bn, fin_bp, ninsts, nterm, fin_ba)
            if (al_truthy(bchg) or (fin_bid >= orig_nb))
            else None
        )
        nblks_m = (
            map_put(blks_m1, fin_bid, fin_blk)
            if ((fin_bid < orig_nb) and (not (fin_blk is None)))
            else blks_m1
        )
        nex = (map_put(ex1, fin_bid, fin_blk) if (fin_bid >= orig_nb) else ex1)
        return xa_air_opt_h_inline_rpo_loop(tail(rpo), blocks, orig_nb, caller_name, caller_caps, cand_map, u1, vt1, cnt1, ub1, bc1, nbid1, rsub1, add1, nblks_m, nex)

# Converts a block vector into a reversed list for O(N) appending of newly cloned inline blocks.
def xa_air_opt_vec_to_rev_list(v, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_vec_to_rev_list(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Appends newly cloned callee and continuation blocks in ID order onto the caller's block vector.
def xa_air_opt_h_inline_append_extra(b, end_b, extra_blks_m, acc):
    if (b >= end_b):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_h_inline_append_extra(al_wrap((b + 1)), end_b, extra_blks_m, cons(extra_blks_m.get(b), acc))

# Runs bounded leaf and small-DAG AIR-H inlining on one caller function and rebuilds metadata if modified.
def xa_air_opt_h_inline_fn(fn, cand_map):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if (nb <= 0):
        return fn
    else:
        valtbl = (lambda v: (v if mapp(v) else {}))(xa_air_fn_valtbl(fn))
        used_names = valtbl
        used_bnames = xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, {})
        caller_caps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(fn))
        rpo = ([0] if al_num_eq(nb, 1) else head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(fn))))
        rr = xa_air_opt_h_inline_rpo_loop(rpo, blocks, nb, xa_air_fn_name(fn), caller_caps, cand_map, used_names, valtbl, 0, used_bnames, 0, nb, {}, 0, {}, {})
        ret_subst = nth(0, rr)
        blks_m = nth(1, rr)
        extra_blks_m = nth(2, rr)
        end_bid = nth(3, rr)
        if (al_num_eq(al_len(blks_m), 0) and
            al_num_eq(al_len(extra_blks_m), 0) and
            al_num_eq(al_len(ret_subst), 0)):
            return fn
        else:
            blks0 = (
                blocks
                if al_num_eq(al_len(blks_m), 0)
                else xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            )
            blks1 = (
                blks0
                if al_num_eq(al_len(extra_blks_m), 0)
                else xa_air_opt_h_inline_append_extra(nb, end_bid, extra_blks_m, xa_air_opt_vec_to_rev_list(blks0, 0, al_len(blks0), None))
            )
            blks2 = (
                blks1
                if al_num_eq(al_len(ret_subst), 0)
                else xa_air_opt_apply_subst_blks(blks1, 0, al_len(blks1), ret_subst, None)
            )
            return xa_air_opt_rebuild_fn(fn, blks2)

# Applies AIR-H inlining to every function in a module's function list, preserving list identity when unchanged.
def xa_air_opt_h_inline_fns_loop(fns, orig, cand_map, acc, chg):
    if (fns is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return orig
    else:
        fn = head(fns)
        nfn = xa_air_opt_h_inline_fn(fn, cand_map)
        return xa_air_opt_h_inline_fns_loop(tail(fns), orig, cand_map, cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# True when `callee` is a pure, single-return, non-forbidden acyclic callee whose tailcall we may devirtualize into
# a plain `call` + `ret` sequence (so the existing inliner can splice it into the caller's block). Multi-block pure
# DAG callees are allowed since `cand-map` already validates acyclicity, zero calls/tailcalls, and `<= 320` insts
# (within the 360-inst pure caller budget). Callsite additionally requires `(null attrs)` to preserve `ret-guard`.
def xa_air_opt_h_tc_devirt_ok_p(callee):
    return (
        al_bool((not (callee is None))) and
        (
            al_bool((not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(callee)))) and
            (
                al_equal(xa_air_fn_caps(callee), 0) and
                al_bool(al_num_eq(xa_list_len(xa_air_fn_rets(callee)), 1))
            )
        )
    )

# Rewrite one caller block whose terminator is `(tailcall (sym <leaf>) args...)` to the same block with a
# trailing `(= tcd_N val (call (sym <leaf>) args...))` instruction and a `(ret (var tcd_N))` terminator.
# Returns `(blk used-names cnt)`; unchanged when no eligible tailcall.
def xa_air_opt_h_tc_devirt_blk(blk, caller_name, caller_rets, cand_map, used_names, cnt):
    term = xa_air_blk_term(blk)
    if (term is None):
        return [blk, used_names, cnt]
    else:
        opstr = str(xa_air_term_op(term))
        is_tc = (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u"))
        targs = (xa_air_term_args(term) if al_truthy(is_tc) else None)
        first = (head(targs) if pairp(targs) else None)
        cnm = (
            str(xa_air_v_op_arg1(first))
            if (al_truthy(is_tc) and (not (first is None)) and al_eq(xa_air_v_op_tag(first), sym("imm-sym")))
            else None
        )
        callee = (None if ((cnm is None) or al_equal(cnm, caller_name)) else cand_map.get(cnm))
        ok = (
            (
                (
                    (
                        al_equal(xa_list_len(caller_rets), 1) and
                        al_equal(head(caller_rets), head(xa_air_fn_rets(callee)))
                    )
                    if al_truthy(xa_air_opt_h_tc_devirt_ok_p(callee))
                    else None
                )
                if (xa_air_term_attrs(term) is None)
                else None
            )
            if (not (callee is None))
            else None
        )
        if (not al_truthy(ok)):
            return [blk, used_names, cnt]
        else:
            dty = head(caller_rets)
            tsrc = xa_air_term_src(term)
            fr = xa_air_opt_fresh_var("tcd_", cnt, used_names)
            dname = head(fr)
            ncnt = tail(fr)
            nused = map_put(used_names, dname, True)
            dst = [dname, dty, None]
            call_ins = xa_air_mk_inst([dst], "call", targs, None, tsrc, None)
            old_insts = xa_air_blk_insts(blk)
            ni = al_len(old_insts)
            new_insts = xa_air_list_to_vec(reverse(cons(call_ins, xa_air_opt_vec_to_rev_list(old_insts, 0, ni, None))))
            new_term = xa_air_mk_term("ret", [[sym("var"), dname]], tsrc, None)
            new_blk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                new_insts,
                new_term,
                xa_air_blk_attrs(blk)
            )
            return [new_blk, nused, ncnt]

# Walk every block of `fn` running `xa-air-opt-h-tc-devirt-blk`; if any changed, rebuild the function.
def xa_air_opt_h_tc_devirt_fn_loop(blocks, i, n, caller_name, caller_rets, cand_map, used_names, cnt, acc, chg):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(acc)), chg]
    else:
        blk = al_vec_ref(blocks, i)
        dr = xa_air_opt_h_tc_devirt_blk(blk, caller_name, caller_rets, cand_map, used_names, cnt)
        nb = nth(0, dr)
        nused = nth(1, dr)
        ncnt = nth(2, dr)
        return xa_air_opt_h_tc_devirt_fn_loop(blocks, al_wrap((i + 1)), n, caller_name, caller_rets, cand_map, nused, ncnt, cons(nb, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nb, blk)))))

# Apply the tailcall-to-call+ret devirtualization across one caller's blocks and rebuild metadata if changed.
def xa_air_opt_h_tc_devirt_fn(fn, cand_map):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    used = (lambda v: (v if mapp(v) else {}))(xa_air_fn_valtbl(fn))
    dr = xa_air_opt_h_tc_devirt_fn_loop(blocks, 0, nb, xa_air_fn_name(fn), xa_air_fn_rets(fn), cand_map, used, 0, None, None)
    if (nth(1, dr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, nth(0, dr))

# Devirt every function in the module list before the main inliner runs, preserving list identity when unchanged.
def xa_air_opt_h_tc_devirt_fns_loop(fns, orig, cand_map, acc, chg):
    if (fns is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return orig
    else:
        fn = head(fns)
        nfn = xa_air_opt_h_tc_devirt_fn(fn, cand_map)
        return xa_air_opt_h_tc_devirt_fns_loop(tail(fns), orig, cand_map, cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# Inline bounded calls among functions sharing the same data namespace, including a fused worker slice. Runs the
# tailcall-to-call+ret devirtualization pre-pass first so tailcalls into pure leaf / multi-block pure DAG callees
# become direct calls the inliner can splice. Rebuilds `cand-map` and runs a bounded second pass only when pass 1
# actually changed a function so 2-hop pure DAG chains (A -> B -> C) collapse cleanly without wasting compile time.
def xa_air_opt_h_inline_local_fns(funcs, data_kinds):
    cand_map = xa_air_opt_h_inline_build_cands(funcs, data_kinds, {})
    if al_num_eq(al_len(cand_map), 0):
        return funcs
    else:
        devirt_fns = xa_air_opt_h_tc_devirt_fns_loop(funcs, funcs, cand_map, None, None)
        cand_map2 = (
            cand_map
            if al_eq(devirt_fns, funcs)
            else xa_air_opt_h_inline_build_cands(devirt_fns, data_kinds, {})
        )
        pass1 = xa_air_opt_h_inline_fns_loop(devirt_fns, devirt_fns, cand_map2, None, None)
        if al_eq(pass1, devirt_fns):
            return pass1
        else:
            cand_p1 = xa_air_opt_h_inline_build_cands(pass1, data_kinds, {})
            devirt2 = (
                pass1
                if al_num_eq(al_len(cand_p1), 0)
                else xa_air_opt_h_tc_devirt_fns_loop(pass1, pass1, cand_p1, None, None)
            )
            cand_map3 = (cand_p1 if al_eq(devirt2, pass1) else xa_air_opt_h_inline_build_cands(devirt2, data_kinds, {}))
            if al_num_eq(al_len(cand_map3), 0):
                return devirt2
            else:
                return xa_air_opt_h_inline_fns_loop(devirt2, devirt2, cand_map3, None, None)

# Resolve a statically made closure through the caller's SSA table, without following phi or mutable loads.
def xa_air_opt_h_known_clo_origin(opnd, caller):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        ve = xa_air_fn_valtbl(caller).get(xa_air_v_op_arg1(opnd))
        if ((ve is None) or (not al_equal(nth(5, ve), "h.clo.new"))):
            return None
        else:
            return al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(caller), nth(3, ve))), nth(4, ve))

# Recognize the fixed-arity, capture-free, scalar closure ABI that is interchangeable with a direct call.
def xa_air_opt_h_known_clo_call(args, caller, targets):
    origin = xa_air_opt_h_known_clo_origin(head(args), caller)
    ca = (None if (origin is None) else xa_air_inst_args(origin))
    if ((ca is None) or pairp(tail(ca))):
        return None
    else:
        callee = targets.get(xa_air_v_callee_name(ca))
        if ((not (callee is None)) and
            al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(callee), xa_air_fn_valtbl(caller)))):
            return cons(head(ca), tail(args))
        else:
            return None

# Keep only semantic-free dynamic call attributes; never bypass an explicit noinline or effect override.
def xa_air_opt_h_known_clo_attrs_p(attrs):
    return (
        al_bool((attrs is None)) or
        (
            al_bool((tail(attrs) is None)) and
            (
                pairp(head(attrs)) and
                (al_equal(head(head(attrs)), "pure") or al_equal(head(attrs), ["cap", "dyn"]))
            )
        )
    )

# Scan only instructions which might call a closure, avoiding operand/destination loads on other ops.
def xa_air_opt_h_known_clo_inst(ins, caller, targets):
    op = xa_air_inst_op(ins)
    if (al_equal(op, "call.clo") or
        (al_equal(op, "call.rt") and
            al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), "rt_b_funcall"))):
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        cargs = (args if al_equal(op, "call.clo") else tail(args))
        if (pairp(cargs) and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(xa_air_v_dst_type(head(dsts)), "val") and
            al_truthy(xa_air_opt_h_known_clo_attrs_p(xa_air_inst_attrs(ins)))):
            direct = xa_air_opt_h_known_clo_call(cargs, caller, targets)
            if (direct is None):
                return ins
            else:
                return xa_air_mk_inst(dsts, "call", direct, xa_air_inst_facts(ins), xa_air_inst_src(ins), None)
        else:
            return ins
    else:
        return ins

# A scalar closure target already clears the MV marker. Keep actual type guards and their error order.
def xa_air_opt_h_known_clo_term(term, caller, targets):
    if ((not (term is None)) and al_equal(xa_air_term_op(term), "tailcall.clo")):
        attrs = xa_air_term_attrs(term)
        guard = xa_air_v_get_attr(attrs, "ret-guard")
        rest = (tail(attrs) if (pairp(head(attrs)) and al_equal(head(head(attrs)), "ret-guard")) else attrs)
        direct = (
            xa_air_opt_h_known_clo_call(xa_air_term_args(term), caller, targets)
            if al_truthy(xa_air_opt_h_known_clo_attrs_p(rest))
            else None
        )
        if (direct is None):
            return term
        else:
            return xa_air_mk_term(
                "tailcall",
                direct,
                xa_air_term_src(term),
                (None if ((guard is None) or al_equal(tail(guard), "any")) else [["ret-guard", tail(guard)]])
            )
    else:
        return term

# Rewrite known closure dispatches in one block; preserve the original vector on no change.
def xa_air_opt_h_known_clo_insts(insts, i, n, caller, targets, acc, changed):
    if (i >= n):
        if al_truthy(changed):
            return xa_air_list_to_vec(reverse(acc))
        else:
            return insts
    else:
        ins = al_vec_ref(insts, i)
        next = xa_air_opt_h_known_clo_inst(ins, caller, targets)
        return xa_air_opt_h_known_clo_insts(insts, al_wrap((i + 1)), n, caller, targets, cons(next, acc), (changed if al_truthy(changed) else al_bool((not al_eq(ins, next)))))

# Find a local scalar tail target whose ABI already clears the multiple-value marker.
def xa_air_opt_h_scalar_tail_target(term, targets):
    op = xa_air_term_op(term)
    if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
        return targets.get(xa_air_v_callee_name(xa_air_term_args(term)))
    else:
        return None

# Drop only the truncation-only guard on a fixed scalar target; preserve all real type guards.
def xa_air_opt_h_scalar_tail_term(term, targets):
    if ((not (term is None)) and
        al_equal(xa_air_term_attrs(term), [["ret-guard", "any"]]) and
        al_truthy(xa_air_opt_h_scalar_tail_target(term, targets))):
        return xa_air_mk_term(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_src(term), None)
    else:
        return term

# Collect only changed blocks so a function with no specialized calls needs no metadata rebuild.
def xa_air_opt_h_known_clo_blks(blocks, b, nb, caller, targets, changes):
    if (b >= nb):
        return changes
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        i1 = xa_air_opt_h_known_clo_insts(insts, 0, al_len(insts), caller, targets, None, None)
        t1 = xa_air_opt_h_scalar_tail_term(xa_air_opt_h_known_clo_term(term, caller, targets), targets)
        return xa_air_opt_h_known_clo_blks(blocks, al_wrap((b + 1)), nb, caller, targets, (
            changes
            if (al_eq(insts, i1) and al_eq(term, t1))
            else map_put(changes, b, xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), i1, t1, xa_air_blk_attrs(blk)))
        ))

# Drop an unused known static closure. M4b materializes it as an address, not a heap allocation.
def xa_air_opt_h_known_clo_dead_p(ins, uses, targets):
    return (
        (
            (
                xa_air_opt_all_dsts_unused_p(xa_air_inst_dsts(ins), uses)
                if (xa_air_v_callee_name(xa_air_inst_args(ins)) in targets)
                else None
            )
            if (tail(xa_air_inst_args(ins)) is None)
            else None
        )
        if al_equal(xa_air_inst_op(ins), "h.clo.new")
        else None
    )

# Keep every live closure and all potentially allocating captured closures in the rebuilt block.
def xa_air_opt_h_known_clo_live_insts(insts, i, n, uses, targets, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        return xa_air_opt_h_known_clo_live_insts(insts, al_wrap((i + 1)), n, uses, targets, (acc if al_truthy(xa_air_opt_h_known_clo_dead_p(ins, uses, targets)) else cons(ins, acc)))

# Remove now-unused static closure materializations only after counting uses across the whole rewritten CFG.
def xa_air_opt_h_known_clo_live_blks(blocks, b, nb, uses, targets, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        next = xa_air_opt_h_known_clo_live_insts(insts, 0, al_len(insts), uses, targets, None)
        return xa_air_opt_h_known_clo_live_blks(blocks, al_wrap((b + 1)), nb, uses, targets, cons(
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                next,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Keep the original function when dispatch cannot be made direct.
def xa_air_opt_h_known_clo_fn(fn, targets):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    changes = xa_air_opt_h_known_clo_blks(blocks, 0, nb, fn, targets, {})
    if al_num_eq(al_len(changes), 0):
        return fn
    else:
        rewritten = xa_air_opt_h_merge_blks(blocks, 0, nb, changes, None)
        uses = xa_air_opt_count_uses_blks(rewritten, 0, nb, {})
        return xa_air_opt_rebuild_fn(fn, xa_air_opt_h_known_clo_live_blks(rewritten, 0, nb, uses, targets, None))

# Index closure targets as well as non-variadic scalar direct callees in the current namespace.
def xa_air_opt_h_known_clo_targets(funcs, targets):
    if (funcs is None):
        return targets
    else:
        fn = head(funcs)
        rets = xa_air_fn_rets(fn)
        return xa_air_opt_h_known_clo_targets(tail(funcs), (
            map_put(targets, xa_air_fn_name(fn), fn)
            if (al_equal(rets, ["val"]) and
                al_equal(xa_air_fn_caps(fn), 0) and
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))))
            else targets
        ))

# Apply static dispatch before inlining so newly direct calls can also be spliced.
def xa_air_opt_h_known_clo_fns(funcs, targets, acc):
    if (funcs is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_known_clo_fns(tail(funcs), targets, cons(xa_air_opt_h_known_clo_fn(head(funcs), targets), acc))

# Specialize static closures among local AIR-H definitions.
def xa_air_opt_h_known_clo_local(funcs):
    targets = xa_air_opt_h_known_clo_targets(funcs, {})
    if al_num_eq(al_len(targets), 0):
        return funcs
    else:
        return xa_air_opt_h_known_clo_fns(funcs, targets, None)

# Specialize known scalar calls before the existing sequential AIR-H inliner.
def xa_air_opt_h_inline_m4b_fns(funcs, data_kinds):
    return xa_air_opt_h_inline_local_fns(xa_air_opt_h_known_clo_local(funcs), data_kinds)

# Module-level AIR-H inlining pass, sharing immutable data with every function.
def xa_air_opt_h_inline_mod(hmod):
    if (not (pairp(hmod) and al_eq(head(hmod), sym("air-mod")))):
        return hmod
    else:
        funcs = xa_air_mod_funcs(hmod)
        data_kinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(hmod), {})
        nfuns = xa_air_opt_h_inline_local_fns(funcs, data_kinds)
        if al_eq(nfuns, funcs):
            return hmod
        else:
            return xa_air_mk_mod(xa_air_mod_name(hmod), xa_air_mod_data(hmod), nfuns, xa_air_mod_attrs(hmod))

# Public AIR-H Entry Points
# Maps each non-entry empty passthrough block's name to its jump target, the index that drives
# passthrough-only threading of empty join wrappers (such as `els_1 -> jump ifj_3`).
def xa_air_opt_h_build_pt_map(blocks, b, nb, pt_m):
    if (b >= nb):
        return pt_m
    else:
        blk = al_vec_ref(blocks, b)
        pt = (None if al_num_eq(b, 0) else xa_air_opt_l_passthru_target(blk))
        return xa_air_opt_h_build_pt_map(blocks, al_wrap((b + 1)), nb, (pt_m if (pt is None) else map_put(pt_m, xa_air_blk_name(blk), pt)))

# Eliminates trivial empty passthrough blocks in AIR-H before fact narrowing and GVN, so empty join
# wrappers do not destroy branch facts or GVN availability across short-circuit `(and ...)` / `(or ...)` paths.
def xa_air_opt_h_passthru_core(blocks):
    nb = al_len(blocks)
    pt_m = xa_air_opt_h_build_pt_map(blocks, 0, nb, {})
    if al_num_eq(al_len(pt_m), 0):
        return cons(blocks, None)
    else:
        return xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, {}, True, None, None)

# Registers newly appended PRE edge-split blocks into `blkidx` without scanning unchanged blocks.
def xa_air_opt_h_pre_blkidx(blocks, i, nb, blkidx):
    if (i >= nb):
        return blkidx
    else:
        return xa_air_opt_h_pre_blkidx(blocks, al_wrap((i + 1)), nb, map_put(blkidx, xa_air_blk_name(al_vec_ref(blocks, i)), i))

# Runs the full AIR-H optimization pipeline on a single function (passthrough cleanup, fact narrowing,
# GVN + jump threading, read-only PRE on threaded joins, constant folding, pruning, DCE, and iterative
# refolding over any CFG whose joins lost predecessors until no further branch folds).
def xa_air_opt_h_fn_with_literals(fn, literals):
    blocks0 = xa_air_fn_blocks(fn)
    blkidx0 = xa_air_fn_blkidx(fn)
    valtbl0 = xa_air_fn_valtbl(fn)
    pt = xa_air_opt_h_passthru_core(blocks0)
    fr = xa_air_opt_h_facts_with_rpo(head(pt), blkidx0)
    rr0 = nth(2, fr)
    nbh = al_len(nth(0, fr))
    has_hnd = (None if (nbh <= 1) else xa_air_opt_has_handler_p(nth(0, fr), 0, nbh))
    gv = xa_air_opt_gvn_jt(nth(0, fr), blkidx0, rr0, True, valtbl0, has_hnd, True)
    pre = (
        xa_air_opt_h_pre_after_jt(nth(0, gv), blkidx0, valtbl0, has_hnd)
        if al_truthy(nth(2, gv))
        else cons(nth(0, gv), None)
    )
    pre_chg = tail(pre)
    pre_blks = head(pre)
    blkidx1 = (
        xa_air_opt_h_pre_blkidx(pre_blks, nbh, al_len(pre_blks), blkidx0)
        if (al_truthy(pre_chg) and (al_len(pre_blks) > nbh))
        else blkidx0
    )
    gv_rr = (None if al_truthy(pre_chg) else nth(3, gv))
    cr = xa_air_opt_h_cfold_with_rpo(pre_blks, blkidx1, (None if (gv_rr is None) else head(gv_rr)), literals)
    pr = xa_air_opt_prune_unreachable_with_rpo(head(cr), blkidx1, (None if (al_truthy(pre_chg) or al_truthy(tail(cr))) else gv_rr))
    has_hcase = (
        (
            (
                xa_air_opt_rpo_has_hcase_p(nth(3, pr), nth(0, pr))
                if (not al_eq(nth(3, pr), (None if (gv_rr is None) else head(gv_rr))))
                else None
            )
            if (al_len(nth(0, pr)) > 1)
            else None
        )
        if (not al_truthy(has_hnd))
        else None
    )
    dr = xa_air_opt_dce_after_prune(pr, (has_hnd if al_truthy(has_hnd) else has_hcase))
    rf = (
        xa_air_opt_h_refold_loop(head(dr), nth(1, pr), al_wrap((al_len(head(dr)) + 2)), None, literals)
        if (al_truthy(tail(pt)) or
            al_truthy(nth(2, gv)) or
            al_truthy(pre_chg) or
            al_truthy(tail(cr)) or
            al_truthy(nth(2, pr)))
        else None
    )
    if (pairp(rf) and al_truthy(nth(1, rf))):
        return xa_air_opt_rebuild_fn_bi(fn, nth(0, rf), nth(2, rf))
    elif (al_truthy(tail(pt)) or
        al_truthy(nth(1, fr)) or
        al_truthy(nth(1, gv)) or
        al_truthy(pre_chg) or
        al_truthy(tail(cr)) or
        al_truthy(nth(2, pr)) or
        al_truthy(tail(dr))):
        return xa_air_opt_rebuild_fn_bi(fn, head(dr), nth(1, pr))
    else:
        return fn

# Optimizes an isolated function without information about the enclosing module's data declarations.
def xa_air_opt_h_fn(fn):
    return xa_air_opt_h_fn_with_literals(fn, None)

# Further AIR-H fact rounds over a CFG that the first round threaded, folded or pruned: a join that lost predecessors
# gives its parameters the facts of the remaining edge arguments, so type tests that only now became decidable fold,
# and cfold, pruning and DCE drop their dead tag-dispatch blocks (whose header or field loads on a now statically known
# kind the AIR verifier rejects). Returns (blocks . changed).
def xa_air_opt_h_refold(blocks, blkidx):
    r = xa_air_opt_h_refold_loop(blocks, blkidx, al_wrap((al_len(blocks) + 2)), None, None)
    return cons(nth(0, r), nth(1, r))

# One refold round (facts, cfold, pruning, DCE), repeated while its cfold turns a `br` into a `jump` (pruning only
# follows such a fold): a join that fold strips of a predecessor gets its new facts from the next round's fact pass.
# Each repeat removes a `br`, so the rounds stay below the block count `fuel` starts from and reach the fixed point.
# Returns (blocks changed blkidx), `chg` saying an earlier round changed them and `blkidx` indexing the result.
def xa_air_opt_h_refold_loop(blocks, blkidx, fuel: int, chg, literals):
    fr = xa_air_opt_h_facts_with_rpo(blocks, blkidx)
    rr = nth(2, fr)
    if (nth(1, fr) is None):
        return [blocks, chg, blkidx]
    else:
        fb = nth(0, fr)
        cr = xa_air_opt_h_cfold_with_rpo(fb, blkidx, (None if (rr is None) else head(rr)), literals)
        pr = xa_air_opt_prune_unreachable_with_rpo(head(cr), blkidx, (None if al_truthy(tail(cr)) else rr))
        dr = xa_air_opt_dce_with_rpo(nth(0, pr), nth(1, pr), nth(3, pr))
        if ((fuel > 0) and
            (al_truthy(nth(2, pr)) or
                (al_truthy(tail(cr)) and al_truthy(xa_air_opt_h_term_folded_p(fb, head(cr), 0, al_len(fb)))))):
            return xa_air_opt_h_refold_loop(head(dr), nth(1, pr), al_wrap((fuel - 1)), True, literals)
        else:
            return [head(dr), True, nth(1, pr)]

# Tests whether AIR-H constant folding turned a terminator of blocks `b`..`nb`-1 into a jump: cfold keeps every
# terminator it does not fold `eq` to the one it read, so an identity change marks a removed CFG edge.
def xa_air_opt_h_term_folded_p(old, new, b: int, nb: int):
    if (b >= nb):
        return None
    elif (not al_eq(xa_air_blk_term(al_vec_ref(old, b)), xa_air_blk_term(al_vec_ref(new, b)))):
        return True
    else:
        return xa_air_opt_h_term_folded_p(old, new, al_wrap((b + 1)), nb)

# Applies the per-function AIR-H optimization pipeline across a module's function list.
def xa_air_opt_h_fns_loop(fns, literals, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_h_fns_loop(tail(fns), literals, cons(xa_air_opt_h_fn_with_literals(head(fns), literals), acc))

# Runs the AIR-H module optimization pipeline: optional inlining, per-function passes, a second inline+cfold
# round so freshly-folded constants (such as devirted tailcalls now returning a `h.const (data vec_N)` leaf
# through a 1-block pure ADT constructor) can further propagate, and an effect fixpoint.
def xa_air_opt_h_mod_opts(hmod, no_inline_p):
    if (not (pairp(hmod) and al_eq(head(hmod), sym("air-mod")))):
        return xa_air_err("xa-air-opt-h-mod: expected air-mod record")
    else:
        kinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(hmod), {})
        literals = kinds.get(sym("literal-vecs"))
        hmod1 = (hmod if al_truthy(no_inline_p) else xa_air_opt_h_inline_mod(hmod))
        fns1 = xa_air_opt_h_fns_loop(xa_air_mod_funcs(hmod1), literals, None)
        hmod2 = (
            hmod1
            if al_truthy(no_inline_p)
            else xa_air_opt_h_inline_mod(xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), fns1, xa_air_mod_attrs(hmod1)))
        )
        fns2 = (
            fns1
            if al_truthy(no_inline_p)
            else xa_air_opt_h_fns_loop(xa_air_mod_funcs(hmod2), literals, None)
        )
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod2), "privileged")
        fns = xa_air_l_fix_effects_opts(fns2, priv_p)
        return xa_air_ok(xa_air_mk_mod(xa_air_mod_name(hmod2), xa_air_mod_data(hmod2), fns, xa_air_mod_attrs(hmod2)))

# Public AIR-H module optimizer entry point with bounded inlining enabled.
def xa_air_opt_h_mod(hmod):
    return xa_air_opt_h_mod_opts(hmod, None)

# Tag-0 & constant-i64 helpers
# Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
def xa_air_opt_l_op_tag0_p(opnd, tag0_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return al_bool(al_num_eq((nth(1, opnd) % 8), 0))
        elif al_eq(tag, sym("var")):
            return al_bool((nth(1, opnd) in tag0_m))
        else:
            return None

# Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
def xa_air_opt_u64_pow2_exp_loop(n, p, k):
    if (k > 63):
        return -1
    elif al_num_eq(n, p):
        return k
    elif (n < p):
        return -1
    else:
        return xa_air_opt_u64_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))

# Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
def xa_air_opt_u64_pow2_exp(n):
    if ((not numberp(n)) or f64p(n) or (n < 2)):
        return -1
    else:
        return xa_air_opt_u64_pow2_exp_loop(n, 2, 1)

# Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
def xa_air_opt_ceil_log2_pair(d, p, k):
    if (d < p):
        return cons(k, p)
    else:
        return xa_air_opt_ceil_log2_pair(d, (p * 2), al_wrap((k + 1)))

# Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
def xa_air_opt_u64_wrap(n):
    if (n < 0):
        return (n + 18446744073709551616)
    else:
        return n

# Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
def xa_air_opt_i64_wrap(n):
    if (n >= 9223372036854775808):
        return (n - 18446744073709551616)
    else:
        return n

# Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
def xa_air_opt_fresh_var(pfx, id, valtbl):
    cand = (pfx + number_to_string(id))
    if ((not (valtbl is None)) and (cand in valtbl)):
        return xa_air_opt_fresh_var(pfx, al_wrap((id + 1)), valtbl)
    else:
        return cons(cand, al_wrap((id + 1)))

# Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
def xa_air_opt_val_kind(opnd, def_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-nil")):
            return sym("k-nil")
        elif (al_eq(tag, sym("imm-t")) or
            al_eq(tag, sym("imm-sym")) or
            al_eq(tag, sym("imm-i")) or
            al_eq(tag, sym("imm-f")) or
            al_eq(tag, sym("imm-str")) or
            al_eq(tag, sym("imm-data"))):
            return sym("k-non-nil")
        elif al_eq(tag, sym("var")):
            d = def_m.get(nth(1, opnd))
            if (d is None):
                return None
            elif al_eq(head(d), sym("const-nil")):
                return sym("k-nil")
            elif (al_eq(head(d), sym("const-fix")) or
                al_eq(head(d), sym("const-non-nil")) or
                al_eq(head(d), sym("fix-word"))):
                return sym("k-non-nil")
            else:
                return None
        else:
            return None

# Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
def xa_air_opt_match_eq7_var(opstr, args):
    if ((al_equal(opstr, "l.eq") or al_equal(opstr, "l.ne")) and
        pairp(args) and
        pairp(tail(args)) and
        (tail(tail(args)) is None)):
        a0 = nth(0, args)
        a1 = nth(1, args)
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(a1), 7)):
            return xa_air_v_op_arg1(a0)
        elif (al_eq(xa_air_v_op_tag(a1), sym("var")) and
            al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(a0), 7)):
            return xa_air_v_op_arg1(a1)
        else:
            return None
    else:
        return None

# Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
def xa_air_opt_l_op_const_i64(opnd, ci64_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return cons(True, nth(1, opnd))
        elif al_eq(tag, sym("var")):
            return xa_sb_get(nth(1, opnd), ci64_m)
        else:
            return None

# Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops when inputs and results fit in 61-bit fixnums.
def xa_air_opt_l_eval_bin(opstr, a, b):
    if (not (al_truthy(xa_air_l_fixnum_fits(a)) and al_truthy(xa_air_l_fixnum_fits(b)))):
        return None
    elif al_equal(opstr, "l.add"):
        r = (a + b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.sub"):
        r = (a - b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.mul"):
        r = (a * b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.and"):
        return cons(True, (a & b))
    elif al_equal(opstr, "l.or"):
        return cons(True, (a | b))
    elif al_equal(opstr, "l.xor"):
        return cons(True, (a ^ b))
    elif al_equal(opstr, "l.sar"):
        return cons(True, (a >> (b & 63)))
    elif al_equal(opstr, "l.shr"):
        if (a >= 0):
            return cons(True, (a >> (b & 63)))
        else:
            return None
    elif al_equal(opstr, "l.shl"):
        s = (b & 63)
        if al_num_eq(s, 0):
            return cons(True, a)
        elif al_num_eq(a, 0):
            return cons(True, 0)
        elif (s > 60):
            return None
        else:
            r = (a * xa_air_opt_pow2_val(s, 1))
            if al_truthy(xa_air_l_fixnum_fits(r)):
                return cons(True, r)
            else:
                return None
    else:
        return None

# Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
def xa_air_opt_l_eval_cmp(opstr, a, b):
    if al_equal(opstr, "l.eq"):
        return cons(True, al_bool(al_num_eq(a, b)))
    elif al_equal(opstr, "l.ne"):
        return cons(True, al_bool((not al_num_eq(a, b))))
    elif al_equal(opstr, "l.lt"):
        return cons(True, al_bool((a < b)))
    elif al_equal(opstr, "l.le"):
        return cons(True, al_bool((a <= b)))
    elif al_equal(opstr, "l.gt"):
        return cons(True, al_bool((a > b)))
    elif al_equal(opstr, "l.ge"):
        return cons(True, al_bool((a >= b)))
    elif al_equal(opstr, "l.ult"):
        return cons(True, xa_air_opt_u64_lt(a, b))
    elif al_equal(opstr, "l.ule"):
        return cons(True, (True if al_num_eq(a, b) else xa_air_opt_u64_lt(a, b)))
    elif al_equal(opstr, "l.ugt"):
        return cons(True, xa_air_opt_u64_lt(b, a))
    elif al_equal(opstr, "l.uge"):
        return cons(True, (True if al_num_eq(a, b) else xa_air_opt_u64_lt(b, a)))
    else:
        return None

# Returns the static boolean truth value for reflexive integer comparisons (x op x).
def xa_air_opt_l_same_cmp_truth(opstr):
    if (al_equal(opstr, "l.eq") or
        al_equal(opstr, "l.le") or
        al_equal(opstr, "l.ge") or
        al_equal(opstr, "l.ule") or
        al_equal(opstr, "l.uge")):
        return cons(True, True)
    elif (al_equal(opstr, "l.ne") or
        al_equal(opstr, "l.lt") or
        al_equal(opstr, "l.gt") or
        al_equal(opstr, "l.ult") or
        al_equal(opstr, "l.ugt")):
        return cons(True, None)
    else:
        return None

# Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
def xa_air_opt_l_b1_fold_inst(dsts, src, attrs, truth_p):
    rhs = (
        [[sym("imm-i"), 0], [sym("imm-i"), 0]]
        if al_truthy(truth_p)
        else [[sym("imm-i"), 0], [sym("imm-i"), 1]]
    )
    return xa_air_mk_inst(dsts, "l.eq", rhs, None, src, attrs)

# Checks whether a val operand carries the "fix" fact, fast-pathing direct valtbl entries without map allocation.
def xa_air_opt_l_val_has_fix_p(opnd, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        vn = xa_air_v_op_arg1(opnd)
        ent = xa_air_v_val_entry(vn, valtbl)
        if (ent is None):
            return None
        elif al_truthy(xa_air_v_has_fact_p(nth(2, ent), "fix")):
            return True
        else:
            op0 = nth(5, ent)
            op = (op0 if stringp(op0) else str(op0))
            if (al_equal(op, "h.refine") or al_equal(op, "h.check")):
                return xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, {}, 0)
            else:
                return None

# Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
def xa_air_opt_l_bin_op_p(opstr):
    if ((al_len(opstr) < 3) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        c2 = al_at(opstr, 2)
        if al_num_eq(c2, 97):
            return (al_equal(opstr, "l.add") or al_equal(opstr, "l.and"))
        elif al_num_eq(c2, 109):
            return al_equal(opstr, "l.mul")
        elif al_num_eq(c2, 111):
            return al_equal(opstr, "l.or")
        elif al_num_eq(c2, 115):
            return (
                al_equal(opstr, "l.sub") or
                (al_equal(opstr, "l.shl") or (al_equal(opstr, "l.sar") or al_equal(opstr, "l.shr")))
            )
        elif al_num_eq(c2, 120):
            return al_equal(opstr, "l.xor")
        else:
            return None

# Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
def xa_air_opt_l_cmp_op_p(opstr):
    if ((al_len(opstr) < 3) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        c2 = al_at(opstr, 2)
        if al_num_eq(c2, 101):
            return al_equal(opstr, "l.eq")
        elif al_num_eq(c2, 103):
            return (al_equal(opstr, "l.gt") or al_equal(opstr, "l.ge"))
        elif al_num_eq(c2, 108):
            return (al_equal(opstr, "l.lt") or al_equal(opstr, "l.le"))
        elif al_num_eq(c2, 110):
            return al_equal(opstr, "l.ne")
        elif al_num_eq(c2, 117):
            return (
                al_equal(opstr, "l.ult") or
                (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or al_equal(opstr, "l.uge")))
            )
        else:
            return None

# Identify comparison results that the native backends already materialize as full-width 0 or 1.
def xa_air_opt_l_cmp_result_p(op, valtbl):
    return (
        (
            lambda def_op:
                al_or(xa_air_opt_l_cmp_op_p(def_op), lambda: al_equal(def_op, "l.fcmp"))
        )(str(nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl))))
        if al_eq(xa_air_v_op_tag(op), sym("var"))
        else None
    )

# Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
# including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
def xa_air_opt_l_unmask_shift_count(op, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return op
    else:
        ent = xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl)
        if (not al_equal(str(nth(5, ent)), "l.and")):
            return op
        else:
            blk = xa_air_v_blk_at(blocks, nth(3, ent))
            ins = xa_air_v_inst_at(xa_air_blk_insts(blk), nth(4, ent))
            args = xa_air_inst_args(ins)
            a = nth(0, args)
            b = nth(1, args)
            if al_equal(a, [sym("imm-i"), 63]):
                return b
            elif al_equal(b, [sym("imm-i"), 63]):
                return a
            else:
                return op

# Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
def xa_air_opt_remove_nearby_block(ord, bid, budget, prefix):
    if ((ord is None) or al_num_eq(budget, 0)):
        return None
    elif al_num_eq(head(ord), bid):
        return cons(True, xa_rev_prepend(prefix, tail(ord)))
    else:
        return xa_air_opt_remove_nearby_block(tail(ord), bid, al_wrap((budget - 1)), cons(head(ord), prefix))

# Recognize a hot single-block loop whose body can fall through to the condition.
# Leave the exit immediately after the condition so the only loop branch is the backedge.
def xa_air_opt_loop_layout_body(head_2, ord, blks, bmap):
    term = xa_air_blk_term(head_2)
    args = xa_air_term_args(term)
    take = nth(1, args)
    if (al_equal(str(xa_air_term_op(term)), "br") and (xa_air_v_op_arg2(take) is None)):
        body_id = bmap.get(xa_air_v_op_arg1(take))
        exit_id = bmap.get(xa_air_v_op_arg1(nth(2, args)))
        rest = (
            None
            if ((body_id is None) or al_num_eq(body_id, 0))
            else xa_air_opt_remove_nearby_block(ord, body_id, 8, None)
        )
        if (pairp(tail(rest)) and al_equal(head(tail(rest)), exit_id)):
            body = xa_air_v_blk_at(blks, body_id)
            attrs = xa_air_blk_attrs(body)
            back = xa_air_blk_term(body)
            if ((xa_air_blk_params(body) is None) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "cold"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "handler"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "loop-header"))) and
                al_equal(str(xa_air_term_op(back)), "jump") and
                al_equal(xa_air_v_op_arg1(head(xa_air_term_args(back))), xa_air_blk_name(head_2))):
                return cons(body_id, tail(rest))
            else:
                return None
        else:
            return None
    else:
        return None

# Rotate native block layout while leaving every CFG edge and its copies in place.
# Record new loop-body alignment in the returned map for the x86-64 emitter.
def xa_air_opt_loop_layout(ord, blks, bmap, acc, align_m):
    if (ord is None):
        return cons(reverse(acc), align_m)
    else:
        bid = head(ord)
        blk = xa_air_v_blk_at(blks, bid)
        attrs = xa_air_blk_attrs(blk)
        rot = (
            xa_air_opt_loop_layout_body(blk, tail(ord), blks, bmap)
            if ((bid > 0) and
                pairp(attrs) and
                al_truthy(xa_air_v_has_attr_p(attrs, "loop-header")) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "cold"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "handler"))))
            else None
        )
        if (rot is None):
            return xa_air_opt_loop_layout(tail(ord), blks, bmap, cons(bid, acc), align_m)
        else:
            m = ({} if (align_m is None) else align_m)
            return xa_air_opt_loop_layout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), map_put(map_put(m, bid, sym("head")), head(rot), sym("body")))

# Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
def xa_air_opt_l_fact_fit61_p(f):
    if al_equal(f, "fix"):
        return True
    elif (pairp(f) and al_equal(head(f), "range") and pairp(tail(f)) and pairp(tail(tail(f)))):
        return (xa_air_l_fixnum_fits(nth(2, f)) if al_truthy(xa_air_l_fixnum_fits(nth(1, f))) else None)
    else:
        return None

# Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
def xa_air_opt_l_facts_fit61_p(flist):
    if (flist is None):
        return None
    elif al_truthy(xa_air_opt_l_fact_fit61_p(head(flist))):
        return True
    else:
        return xa_air_opt_l_facts_fit61_p(tail(flist))

# Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
def xa_air_opt_l_op_fit61_p(opnd, fit61_m, valtbl):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return xa_air_l_fixnum_fits(nth(1, opnd))
        elif al_eq(tag, sym("var")):
            vn = nth(1, opnd)
            return (True if (vn in fit61_m) else xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(vn, valtbl)))
        else:
            return None

# Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
def xa_air_opt_l_sr_kills_mem_p(ins):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    info = xa_air_op_info(op)
    if (info is None):
        return True
    else:
        eff = xa_air_opt_inst_eff_with_info(ins, info)
        return al_or(
            xa_air_v_any_call_op_p(opstr),
            lambda: (
                al_equal(opstr, "h.mv.call") or
                (
                    al_equal(opstr, "l.alloc.fill") or
                    (
                        al_equal(opstr, "l.store") or
                        (
                            al_equal(opstr, "l.storex") or
                            (
                                al_equal(opstr, "l.store.wb") or
                                (
                                    al_equal(opstr, "l.store.rel") or
                                    (
                                        al_equal(opstr, "l.store.sc") or
                                        (
                                            al_equal(opstr, "l.memcpy") or
                                            (
                                                al_equal(opstr, "l.memset") or
                                                (
                                                    al_equal(opstr, "l.tc.store") or
                                                    (
                                                        al_equal(opstr, "v.store") or
                                                        (
                                                            al_equal(opstr, "l.cas") or
                                                            (
                                                                al_equal(opstr, "l.xchg") or
                                                                (
                                                                    al_equal(opstr, "l.xadd") or
                                                                    (
                                                                        al_equal(opstr, "l.sys") or
                                                                        (
                                                                            al_equal(opstr, "h.arena.enter") or
                                                                            (
                                                                                al_equal(opstr, "h.arena.exit") or
                                                                                (
                                                                                    al_equal(opstr, "h.catch.enter") or
                                                                                    (
                                                                                        al_equal(opstr, "h.catch.exit") or
                                                                                        (al_bool((not al_equal(opstr, "l.alloc"))) and al_bool((not al_num_eq((eff & 130), 0))))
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

# Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
def xa_air_opt_l_match_tag_valbits(x_op, def_m):
    if (not al_eq(xa_air_v_op_tag(x_op), sym("var"))):
        return None
    else:
        dx = def_m.get(xa_air_v_op_arg1(x_op))
        if ((not (dx is None)) and
            al_eq(head(dx), sym("val-bits")) and
            al_eq(xa_air_v_op_tag(nth(1, dx)), sym("var"))):
            dv = def_m.get(xa_air_v_op_arg1(nth(1, dx)))
            if ((not (dv is None)) and al_eq(head(dv), sym("tag"))):
                return cons(True, nth(2, dv))
            else:
                return None
        else:
            return None

# Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
def xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m):
    if ((al_equal(opstr, "l.add") or al_equal(opstr, "l.sub")) and
        al_eq(xa_air_v_op_tag(a0), sym("var")) and
        (not (cb is None)) and
        numberp(tail(cb)) and
        (not f64p(tail(cb)))):
        da = def_m.get(xa_air_v_op_arg1(a0))
        if ((not (da is None)) and al_eq(head(da), sym("add-imm"))):
            d1 = nth(2, da)
            k2 = tail(cb)
            comb = ((d1 + k2) if al_equal(opstr, "l.add") else (d1 - k2))
            if ((comb >= -2147483648) and (comb <= 2147483647)):
                return [nth(1, da), comb]
            else:
                return None
        else:
            return None
    elif (al_equal(opstr, "l.add") and
        al_eq(xa_air_v_op_tag(a1), sym("var")) and
        (not (ca is None)) and
        numberp(tail(ca)) and
        (not f64p(tail(ca)))):
        db = def_m.get(xa_air_v_op_arg1(a1))
        if ((not (db is None)) and al_eq(head(db), sym("add-imm"))):
            comb = (nth(2, db) + tail(ca))
            if ((comb >= -2147483648) and (comb <= 2147483647)):
                return [nth(1, db), comb]
            else:
                return None
        else:
            return None
    else:
        return None

# Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
def xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore_m):
    mops = xa_air_v_mem_operands(args)
    mty = nth(0, mops)
    base_op = nth(1, mops)
    off_op = nth(2, mops)
    if (((mty is None) or al_equal(str(mty), "f64")) and
        al_eq(xa_air_v_op_tag(base_op), sym("var")) and
        al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
        bname = xa_air_v_op_arg1(base_op)
        loff = xa_air_v_op_arg1(off_op)
        dh = fstore_m.get(bname)
        if ((not (dh is None)) and al_num_eq(loff, head(dh))):
            return tail(dh)
        else:
            dv = def_m.get(bname)
            if ((not (dv is None)) and
                al_eq(head(dv), sym("tag")) and
                al_eq(xa_air_v_op_tag(nth(1, dv)), sym("var"))):
                th = fstore_m.get(xa_air_v_op_arg1(nth(1, dv)))
                if ((not (th is None)) and al_num_eq((loff + nth(2, dv)), head(th))):
                    return tail(th)
                else:
                    return None
            else:
                return None
    else:
        return None

# Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
def xa_air_opt_l_update_fstore(args, valtbl, alloc_m):
    if (alloc_m is None):
        return None
    else:
        mops = xa_air_v_mem_operands(args)
        mty = nth(0, mops)
        base_op = nth(1, mops)
        off_op = nth(2, mops)
        val_op = nth(3, mops)
        if (((mty is None) or al_equal(str(mty), "f64")) and
            (not (val_op is None)) and
            al_equal(str(xa_air_v_op_type(val_op, valtbl)), "f64") and
            al_eq(xa_air_v_op_tag(base_op), sym("var")) and
            al_eq(xa_air_v_op_tag(off_op), sym("imm-i")) and
            (xa_air_v_op_arg1(base_op) in alloc_m)):
            return map_put({}, xa_air_v_op_arg1(base_op), cons(xa_air_v_op_arg1(off_op), val_op))
        else:
            return None

# Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
def xa_air_opt_l_copy_to_op(d0, rep_op, d0ty, valtbl, tag0_m, ci64_m, def_m, fit61_m, subst):
    is_var = al_eq(xa_air_v_op_tag(rep_op), sym("var"))
    same_ty = (al_equal(str(xa_air_v_op_type(rep_op, valtbl)), d0ty) if al_truthy(is_var) else None)
    is_i64_imm = (al_equal(d0ty, "i64") and al_eq(xa_air_v_op_tag(rep_op), sym("imm-i")))
    is_f64_imm = (al_equal(d0ty, "f64") and al_eq(xa_air_v_op_tag(rep_op), sym("imm-f")))
    can_subst = (same_ty if al_truthy(same_ty) else (is_i64_imm if al_truthy(is_i64_imm) else is_f64_imm))
    nsubst = (map_put(subst, d0, rep_op) if al_truthy(can_subst) else subst)
    ntag0 = (
        map_put(tag0_m, d0, True)
        if (al_equal(d0ty, "i64") and al_truthy(xa_air_opt_l_op_tag0_p(rep_op, tag0_m)))
        else tag0_m
    )
    rc = xa_air_opt_l_op_const_i64(rep_op, ci64_m)
    nci64 = (map_put(ci64_m, d0, tail(rc)) if (al_equal(d0ty, "i64") and (not (rc is None))) else ci64_m)
    ndef = (
        (
            lambda d:
                (def_m if (d is None) else map_put(def_m, d0, d))
        )(def_m.get(xa_air_v_op_arg1(rep_op)))
        if al_truthy(is_var)
        else def_m
    )
    nfit = (
        map_put(fit61_m, d0, True)
        if (al_equal(d0ty, "i64") and al_truthy(xa_air_opt_l_op_fit61_p(rep_op, fit61_m, valtbl)))
        else fit61_m
    )
    return [nsubst, ntag0, nci64, ndef, nfit]

# Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
# l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
def xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, src, attrs, valtbl, tmp_id, acc):
    p2k = xa_air_opt_u64_pow2_exp(d)
    if (p2k >= 1):
        nins = (
            xa_air_mk_inst(dsts, "l.and", [a0, [sym("imm-i"), (d - 1)]], facts, src, attrs)
            if al_truthy(is_rem)
            else xa_air_mk_inst(dsts, "l.shr", [a0, [sym("imm-i"), p2k]], facts, src, attrs)
        )
        return cons(cons(nins, acc), tmp_id)
    else:
        lp = xa_air_opt_ceil_log2_pair(d, 2, 1)
        l = head(lp)
        p_l = tail(lp)
        s = al_wrap((l - 1))
        p_s = al_div(p_l, 2)
        w64 = 18446744073709551616
        p64s = (w64 * p_s)
        r2 = (d - (p64s % d))
        nworst = ((w64 - 1) - (w64 % d))
        use_2op = al_bool(((nworst * r2) < p64s))
        qr = (xa_air_opt_fresh_var("_sr_q_", tmp_id, valtbl) if al_truthy(is_rem) else cons(None, tmp_id))
        qv = head(qr)
        id1 = tail(qr)
        q_dsts = ([[qv, "i64"]] if al_truthy(is_rem) else dsts)
        q_facts = (None if al_truthy(is_rem) else facts)
        q_attrs = (None if al_truthy(is_rem) else attrs)
        qres = (
            (
                lambda m2:
                    (
                        lambda tr1:
                            (
                                lambda t1:
                                    (
                                        lambda id2:
                                            (
                                                lambda i1:
                                                    (
                                                        lambda i2:
                                                            cons(cons(i2, cons(i1, acc)), id2)
                                                    )(xa_air_mk_inst(q_dsts, "l.shr", [[sym("var"), t1], [sym("imm-i"), s]], q_facts, src, q_attrs))
                                            )(xa_air_mk_inst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m2]], None, src, None))
                                    )(tail(tr1))
                            )(head(tr1))
                    )(xa_air_opt_fresh_var("_sr_t_", id1, valtbl))
            )((al_div(p64s, d) + 1))
            if al_truthy(use_2op)
            else (
                lambda m1:
                    (
                        lambda tr1:
                            (
                                lambda t1:
                                    (
                                        lambda tr2:
                                            (
                                                lambda t2:
                                                    (
                                                        lambda tr3:
                                                            (
                                                                lambda t3:
                                                                    (
                                                                        lambda tr4:
                                                                            (
                                                                                lambda t4:
                                                                                    (
                                                                                        lambda id2:
                                                                                            (
                                                                                                lambda i1:
                                                                                                    (
                                                                                                        lambda i2:
                                                                                                            (
                                                                                                                lambda i3:
                                                                                                                    (
                                                                                                                        lambda i4:
                                                                                                                            (
                                                                                                                                lambda i5:
                                                                                                                                    cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2)
                                                                                                                            )(xa_air_mk_inst(q_dsts, "l.shr", [[sym("var"), t4], [sym("imm-i"), s]], q_facts, src, q_attrs))
                                                                                                                    )(xa_air_mk_inst([[t4, "i64"]], "l.add", [[sym("var"), t1], [sym("var"), t3]], None, src, None))
                                                                                                            )(xa_air_mk_inst([[t3, "i64"]], "l.shr", [[sym("var"), t2], [sym("imm-i"), 1]], None, src, None))
                                                                                                    )(xa_air_mk_inst([[t2, "i64"]], "l.sub", [a0, [sym("var"), t1]], None, src, None))
                                                                                            )(xa_air_mk_inst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m1]], None, src, None))
                                                                                    )(tail(tr4))
                                                                            )(head(tr4))
                                                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr3), valtbl))
                                                            )(head(tr3))
                                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr2), valtbl))
                                            )(head(tr2))
                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr1), valtbl))
                            )(head(tr1))
                    )(xa_air_opt_fresh_var("_sr_t_", id1, valtbl))
            )((al_div((w64 * (p_l - d)), d) + 1))
        )
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_qd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))

# Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
def xa_air_opt_sdiv_magic_loop(d, anc, p, p2):
    r = (p2 % d)
    e = (d - r)
    if ((p >= 127) or ((e * anc) < p2)):
        return cons(al_wrap((p - 64)), al_div((p2 + e), d))
    else:
        return xa_air_opt_sdiv_magic_loop(d, anc, al_wrap((p + 1)), (p2 * 2))

# Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
def xa_air_opt_sdiv_magic(d):
    h = 9223372036854775808
    anc = ((h - 1) - (h % d))
    return xa_air_opt_sdiv_magic_loop(d, anc, 64, 18446744073709551616)

# Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
def xa_air_opt_trunc_sdiv(a, d):
    if (a >= 0):
        return al_div(a, d)
    else:
        return (0 - al_div((0 - a), d))

# Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
def xa_air_opt_trunc_srem(a, d):
    if (a >= 0):
        return (a % d)
    else:
        return (0 - ((0 - a) % d))

# Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
# sign-correction sequences (with a - q*d subtraction for remainder).
def xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, src, attrs, valtbl, tmp_id, acc):
    p2k = xa_air_opt_u64_pow2_exp(d)
    qr = (xa_air_opt_fresh_var("_sr_sq_", tmp_id, valtbl) if al_truthy(is_rem) else cons(None, tmp_id))
    qv = head(qr)
    id1 = tail(qr)
    q_dsts = ([[qv, "i64"]] if al_truthy(is_rem) else dsts)
    q_facts = (None if al_truthy(is_rem) else facts)
    q_attrs = (None if al_truthy(is_rem) else attrs)
    if (p2k >= 1):
        qres = (
            (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda tr2:
                                    (
                                        lambda t2:
                                            (
                                                lambda id2:
                                                    (
                                                        lambda i1:
                                                            (
                                                                lambda i2:
                                                                    (
                                                                        lambda i3:
                                                                            cons(cons(i3, cons(i2, cons(i1, acc))), id2)
                                                                    )(xa_air_mk_inst(q_dsts, "l.sar", [[sym("var"), t2], [sym("imm-i"), 1]], q_facts, src, q_attrs))
                                                            )(xa_air_mk_inst([[t2, "i64"]], "l.add", [a0, [sym("var"), t1]], None, src, None))
                                                    )(xa_air_mk_inst([[t1, "i64"]], "l.shr", [a0, [sym("imm-i"), 63]], None, src, None))
                                            )(tail(tr2))
                                    )(head(tr2))
                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_st_", id1, valtbl))
            if al_num_eq(p2k, 1)
            else (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda tr2:
                                    (
                                        lambda t2:
                                            (
                                                lambda tr3:
                                                    (
                                                        lambda t3:
                                                            (
                                                                lambda id2:
                                                                    (
                                                                        lambda i1:
                                                                            (
                                                                                lambda i2:
                                                                                    (
                                                                                        lambda i3:
                                                                                            (
                                                                                                lambda i4:
                                                                                                    cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2)
                                                                                            )(xa_air_mk_inst(q_dsts, "l.sar", [[sym("var"), t3], [sym("imm-i"), p2k]], q_facts, src, q_attrs))
                                                                                    )(xa_air_mk_inst([[t3, "i64"]], "l.add", [a0, [sym("var"), t2]], None, src, None))
                                                                            )(xa_air_mk_inst(
                                                                                    [[t2, "i64"]],
                                                                                    "l.shr",
                                                                                    [[sym("var"), t1], [sym("imm-i"), al_wrap((64 - p2k))]],
                                                                                    None,
                                                                                    src,
                                                                                    None
                                                                                ))
                                                                    )(xa_air_mk_inst([[t1, "i64"]], "l.sar", [a0, [sym("imm-i"), 63]], None, src, None))
                                                            )(tail(tr3))
                                                    )(head(tr3))
                                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr2), valtbl))
                                    )(head(tr2))
                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_st_", id1, valtbl))
        )
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.shl", [[sym("var"), qv], [sym("imm-i"), p2k]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
    else:
        mg = xa_air_opt_sdiv_magic(d)
        s = head(mg)
        ms = xa_air_opt_i64_wrap(tail(mg))
        tr0 = xa_air_opt_fresh_var("_sr_sm_", id1, valtbl)
        t0 = head(tr0)
        id2 = tail(tr0)
        i0 = xa_air_mk_inst([[t0, "i64"]], "l.mulh", [a0, [sym("imm-i"), ms]], None, src, None)
        acc0 = cons(i0, acc)
        fix_pair = (
            (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda ia:
                                    [t1, cons(ia, acc0), tail(tr1)]
                            )(xa_air_mk_inst([[t1, "i64"]], "l.add", [[sym("var"), t0], a0], None, src, None))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_sm_", id2, valtbl))
            if (ms < 0)
            else [t0, acc0, id2]
        )
        v1 = nth(0, fix_pair)
        acc1 = nth(1, fix_pair)
        id3 = nth(2, fix_pair)
        sh_pair = (
            (
                lambda tr2:
                    (
                        lambda t2:
                            (
                                lambda ish:
                                    [t2, cons(ish, acc1), tail(tr2)]
                            )(xa_air_mk_inst([[t2, "i64"]], "l.sar", [[sym("var"), v1], [sym("imm-i"), s]], None, src, None))
                    )(head(tr2))
            )(xa_air_opt_fresh_var("_sr_sm_", id3, valtbl))
            if (s > 0)
            else [v1, acc1, id3]
        )
        v2 = nth(0, sh_pair)
        acc2 = nth(1, sh_pair)
        id4 = nth(2, sh_pair)
        trs = xa_air_opt_fresh_var("_sr_ss_", id4, valtbl)
        ts = head(trs)
        id5 = tail(trs)
        isgn = xa_air_mk_inst([[ts, "i64"]], "l.shr", [a0, [sym("imm-i"), 63]], None, src, None)
        iq = xa_air_mk_inst(q_dsts, "l.add", [[sym("var"), v2], [sym("var"), ts]], q_facts, src, q_attrs)
        qres = cons(cons(iq, cons(isgn, acc2)), id5)
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))

# Finds the b1 underlying an i64 zero-extension tested against a bit constant.
def xa_air_opt_l_match_zext_b1(op, a, b, ca, cb, def_m):
    if (al_equal(op, "l.eq") or al_equal(op, "l.ne")):
        rhs_const = (al_bool((not (cb is None))) and al_eq(xa_air_v_op_tag(a), sym("var")))
        lhs_const = (al_bool((not (ca is None))) and al_eq(xa_air_v_op_tag(b), sym("var")))
        d = (def_m.get(xa_air_v_op_arg1(a)) if al_truthy(rhs_const) else (def_m.get(xa_air_v_op_arg1(b)) if al_truthy(lhs_const) else None))
        k = (cb if al_truthy(rhs_const) else ca)
        if (pairp(d) and
            al_eq(head(d), sym("zext-b1")) and
            (not (k is None)) and
            (al_num_eq(tail(k), 0) or al_num_eq(tail(k), 1))):
            return cons(nth(1, d), al_eq(al_equal(op, "l.eq"), al_bool(al_num_eq(tail(k), 1))))
        else:
            return None
    else:
        return None

# Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
def xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, new_chg):
    if al_truthy(chg):
        return cons(ins, acc)
    elif al_truthy(new_chg):
        return cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None))
    else:
        return None

# Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
# tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
# local
def xa_air_opt_l_sr_insts(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext, tmp_id, acc, chg):
    if (i >= n):
        return [
            (xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts),
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            def_m,
            subst,
            nth(0, ext),
            tmp_id,
            chg,
            (al_bool((not (nth(1, ext) is None))) and al_bool(("__hcase__" in nth(1, ext))))
        ]
    else:
        orig = al_vec_ref(insts, i)
        ins = (orig if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_inst(orig, subst))
        sub_chg = al_bool((not al_eq(ins, orig)))
        ia = (tail(ins) if pairp(ins) else None)
        dsts = (head(ia) if pairp(ia) else None)
        ib = (tail(ia) if pairp(ia) else None)
        iop = (head(ib) if pairp(ib) else None)
        ic = (tail(ib) if pairp(ib) else None)
        iargs = (head(ic) if pairp(ic) else None)
        id = (tail(ic) if pairp(ic) else None)
        ifacts = (head(id) if pairp(id) else None)
        ie = (tail(id) if pairp(id) else None)
        isrc = (head(ie) if pairp(ie) else None)
        ig = (tail(ie) if pairp(ie) else None)
        iattrs = (head(ig) if pairp(ig) else None)
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        fit61_m = nth(0, ext)
        alloc_m = nth(1, ext)
        fstore_m = nth(2, ext)
        if (not stringp(d0)):
            op = iop
            opstr = (op if stringp(op) else str(op))
            nalloc = (
                map_put(({} if (alloc_m is None) else alloc_m), "__hcase__", True)
                if al_equal(opstr, "h.case")
                else alloc_m
            )
            nfstore = (xa_air_opt_l_update_fstore(iargs, valtbl, nalloc) if al_equal(opstr, "l.store") else (None if ((not (fstore_m is None)) and al_truthy(xa_air_opt_l_sr_kills_mem_p(ins))) else fstore_m))
            next = (ext if (al_eq(nfstore, fstore_m) and al_eq(nalloc, alloc_m)) else [fit61_m, nalloc, nfstore])
            nchg = (chg if al_truthy(chg) else sub_chg)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, sub_chg), nchg)
        else:
            op = iop
            opstr = (op if stringp(op) else str(op))
            olen = al_len(opstr)
            c0 = (al_at(opstr, 0) if (olen >= 3) else 0)
            c2 = (al_at(opstr, 2) if (olen >= 3) else 0)
            args0 = iargs
            count0 = (
                nth(1, args0)
                if (al_num_eq(c0, 108) and
                    al_num_eq(c2, 115) and
                    (al_equal(opstr, "l.shl") or al_equal(opstr, "l.shr") or al_equal(opstr, "l.sar")))
                else None
            )
            count1 = (None if (count0 is None) else xa_air_opt_l_unmask_shift_count(count0, valtbl, blocks))
            args = (args0 if al_eq(count0, count1) else [head(args0), xa_air_opt_subst_op(count1, subst)])
            facts = ifacts
            attrs = iattrs
            sub_chg_2 = (sub_chg if al_truthy(sub_chg) else al_bool((not al_eq(args, args0))))
            ins_2 = (ins if al_eq(args, args0) else xa_air_mk_inst(dsts, op, args, facts, isrc, attrs))
            fstore1 = (
                None
                if ((not (fstore_m is None)) and al_truthy(xa_air_opt_l_sr_kills_mem_p(ins_2)))
                else fstore_m
            )
            ext1 = (ext if al_eq(fstore1, fstore_m) else [fit61_m, alloc_m, fstore1])
            acc_keep = xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, sub_chg_2)
            nchg_keep = (chg if al_truthy(chg) else sub_chg_2)
            if al_num_eq(c0, 104):
                if (al_num_eq(c2, 99) and al_equal(opstr, "h.const") and pairp(args)):
                    a0 = nth(0, args)
                    atag = xa_air_v_op_tag(a0)
                    if (al_eq(atag, sym("imm-i")) and al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0)))):
                        nval = xa_air_v_op_arg1(a0)
                        nfacts = xa_air_opt_facts_add(facts, "fix")
                        fchg = al_bool((not al_equal(nfacts, facts)))
                        nins = (xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) if al_truthy(fchg) else ins_2)
                        ndef = map_put(def_m, d0, [sym("const-fix"), nval])
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg_2 if al_truthy(sub_chg_2) else fchg)), (nchg_keep if al_truthy(nchg_keep) else fchg))
                    elif al_eq(atag, sym("imm-nil")):
                        ndef = map_put(def_m, d0, [sym("const-nil")])
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    elif (al_eq(atag, sym("imm-t")) or
                        al_eq(atag, sym("imm-sym")) or
                        al_eq(atag, sym("imm-i")) or
                        al_eq(atag, sym("imm-f")) or
                        al_eq(atag, sym("imm-str")) or
                        al_eq(atag, sym("imm-data"))):
                        ndef = map_put(def_m, d0, [sym("const-non-nil")])
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    else:
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                elif (al_num_eq(c2, 99) and al_equal(opstr, "h.case")):
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, map_put(({} if (alloc_m is None) else alloc_m), "__hcase__", True), fstore1], tmp_id, acc_keep, nchg_keep)
                else:
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (not al_num_eq(c0, 108)):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 118) and al_equal(opstr, "l.val.bits") and pairp(args)):
                a0 = nth(0, args)
                a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"))
                d = (def_m.get(xa_air_v_op_arg1(a0)) if al_truthy(a0_is_var) else None)
                if ((not (d is None)) and al_eq(head(d), sym("fix-word"))):
                    w_op = nth(1, d)
                    if al_truthy(xa_air_opt_l_op_tag0_p(w_op, tag0_m)):
                        cr = xa_air_opt_l_copy_to_op(d0, w_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                        next = [nth(4, cr), alloc_m, fstore1]
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                    else:
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                elif ((not (d is None)) and al_eq(head(d), sym("const-fix"))):
                    w = (nth(1, d) * 8)
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), w], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), w])
                    nci64 = map_put(ci64_m, d0, w)
                    ntag0 = map_put(tag0_m, d0, True)
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(w)) else fit61_m)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif (al_eq(xa_air_v_op_tag(a0), sym("imm-nil")) or
                    ((not (d is None)) and al_eq(head(d), sym("const-nil")))):
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 7], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), 7])
                    nci64 = map_put(ci64_m, d0, 7)
                    nfit = map_put(fit61_m, d0, True)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif al_truthy(xa_air_opt_l_val_has_fix_p(a0, valtbl, blocks)):
                    ntag0 = map_put(tag0_m, d0, True)
                    ndef = map_put(def_m, d0, [sym("val-bits"), a0])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                else:
                    ndef = map_put(def_m, d0, [sym("val-bits"), a0])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 102) and al_equal(opstr, "l.fix.word") and pairp(args)):
                a0 = nth(0, args)
                a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"))
                d = (def_m.get(xa_air_v_op_arg1(a0)) if al_truthy(a0_is_var) else None)
                if ((not (d is None)) and
                    al_eq(head(d), sym("val-bits")) and
                    al_truthy(xa_air_opt_l_val_has_fix_p(nth(1, d), valtbl, blocks))):
                    x_op = nth(1, d)
                    cr = xa_air_opt_l_copy_to_op(d0, x_op, "val", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                elif al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m)):
                    has_t0 = xa_air_opt_tags_has_p(attrs, "tag0")
                    nattrs = (attrs if al_truthy(has_t0) else xa_air_opt_attrs_set(attrs, "tag0", True))
                    nins = (ins_2 if al_truthy(has_t0) else xa_air_mk_inst(dsts, op, args, facts, isrc, nattrs))
                    ndef = map_put(def_m, d0, [sym("fix-word"), a0])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg_2 if al_truthy(sub_chg_2) else al_bool((not al_truthy(has_t0))))), (nchg_keep if al_truthy(nchg_keep) else al_bool((not al_truthy(has_t0)))))
                else:
                    ndef = map_put(def_m, d0, [sym("fix-word"), a0])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 97) and al_equal(opstr, "l.alloc")):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, map_put(({} if (alloc_m is None) else alloc_m), d0, True), fstore1], tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 116) and
                al_equal(opstr, "l.tag") and
                pairp(args) and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
                ndef = map_put(def_m, d0, [sym("tag"), nth(0, args), xa_air_v_op_arg1(nth(1, args))])
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 108) and
                al_equal(opstr, "l.load") and
                (not (fstore1 is None)) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "f64") and
                pairp(args)):
                fwd = xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore1)
                if (fwd is None):
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                else:
                    cr = xa_air_opt_l_copy_to_op(d0, fwd, "f64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
            elif (al_num_eq(c2, 117) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                (al_equal(opstr, "l.udiv") or al_equal(opstr, "l.urem")) and
                pairp(args) and
                pairp(tail(args)) and
                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64")):
                a0 = nth(0, args)
                a1 = nth(1, args)
                ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
                cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
                d = (None if (cb is None) else tail(cb))
                d_ok = (
                    al_bool((not (d is None))) and
                    (
                        numberp(d) and
                        (al_bool((not f64p(d))) and (al_bool((d > 0)) and al_bool((d < 18446744073709551616))))
                    )
                )
                is_rem = al_equal(opstr, "l.urem")
                if (not al_truthy(d_ok)):
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                elif ((not (ca is None)) and
                    numberp(tail(ca)) and
                    (not f64p(tail(ca))) and
                    (xa_air_opt_u64_wrap(tail(ca)) >= 0) and
                    (xa_air_opt_u64_wrap(tail(ca)) < 18446744073709551616)):
                    ua = xa_air_opt_u64_wrap(tail(ca))
                    urv = ((ua % d) if al_truthy(is_rem) else al_div(ua, d))
                    rv = xa_air_opt_i64_wrap(urv)
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), rv])
                    nci64 = map_put(ci64_m, d0, rv)
                    ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif al_num_eq(d, 1):
                    if al_truthy(is_rem):
                        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
                        nsubst = map_put(subst, d0, [sym("imm-i"), 0])
                        nci64 = map_put(ci64_m, d0, 0)
                        ntag0 = map_put(tag0_m, d0, True)
                        nfit = map_put(fit61_m, d0, True)
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                    else:
                        nins = xa_air_mk_inst(dsts, "l.add", [a0, [sym("imm-i"), 0]], facts, isrc, attrs)
                        cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                else:
                    acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
                    sr = xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), True)
            elif (al_num_eq(c2, 115) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem")) and
                pairp(args) and
                pairp(tail(args)) and
                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64")):
                a0 = nth(0, args)
                a1 = nth(1, args)
                ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
                cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
                d = (None if (cb is None) else xa_air_opt_i64_wrap(tail(cb)))
                d_ok = (
                    al_bool((not (d is None))) and
                    (
                        numberp(d) and
                        (al_bool((not f64p(d))) and (al_bool((d > 0)) and al_bool((d < 9223372036854775808))))
                    )
                )
                is_rem = al_equal(opstr, "l.srem")
                if (not al_truthy(d_ok)):
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                elif ((not (ca is None)) and numberp(tail(ca)) and (not f64p(tail(ca)))):
                    sa = xa_air_opt_i64_wrap(tail(ca))
                    rv = (xa_air_opt_trunc_srem(sa, d) if al_truthy(is_rem) else xa_air_opt_trunc_sdiv(sa, d))
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), rv])
                    nci64 = map_put(ci64_m, d0, rv)
                    ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif al_num_eq(d, 1):
                    if al_truthy(is_rem):
                        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
                        nsubst = map_put(subst, d0, [sym("imm-i"), 0])
                        nci64 = map_put(ci64_m, d0, 0)
                        ntag0 = map_put(tag0_m, d0, True)
                        nfit = map_put(fit61_m, d0, True)
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                    else:
                        nins = xa_air_mk_inst(dsts, "l.add", [a0, [sym("imm-i"), 0]], facts, isrc, attrs)
                        cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                else:
                    acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
                    sr = xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), True)
            elif (al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args) and
                pairp(tail(args)) and
                al_truthy(xa_air_opt_l_bin_op_p(opstr))):
                a0 = nth(0, args)
                a1 = nth(1, args)
                ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
                cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
                cfold = (
                    xa_air_opt_l_eval_bin(opstr, tail(ca), tail(cb))
                    if ((not (ca is None)) and (not (cb is None)))
                    else None
                )
                add_re = (
                    xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m)
                    if ((cfold is None) and (al_equal(opstr, "l.add") or al_equal(opstr, "l.sub")))
                    else None
                )
                if (not (cfold is None)):
                    rv = tail(cfold)
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), rv])
                    nci64 = map_put(ci64_m, d0, rv)
                    ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif ((al_equal(opstr, "l.mul") and
                        (((not (ca is None)) and al_num_eq(tail(ca), 0)) or
                            ((not (cb is None)) and al_num_eq(tail(cb), 0)))) or
                    (al_equal(opstr, "l.and") and
                        (((not (ca is None)) and al_num_eq(tail(ca), 0)) or
                            ((not (cb is None)) and al_num_eq(tail(cb), 0)))) or
                    ((al_equal(opstr, "l.sub") or al_equal(opstr, "l.xor")) and
                        al_eq(xa_air_v_op_tag(a0), sym("var")) and
                        al_eq(xa_air_v_op_tag(a1), sym("var")) and
                        al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))):
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), 0])
                    nci64 = map_put(ci64_m, d0, 0)
                    ntag0 = map_put(tag0_m, d0, True)
                    nfit = map_put(fit61_m, d0, True)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif (((al_equal(opstr, "l.add") or
                            al_equal(opstr, "l.sub") or
                            al_equal(opstr, "l.or") or
                            al_equal(opstr, "l.xor")) and
                        (not (cb is None)) and
                        al_num_eq(tail(cb), 0)) or
                    ((al_equal(opstr, "l.shl") or al_equal(opstr, "l.sar") or al_equal(opstr, "l.shr")) and
                        (not (cb is None)) and
                        al_truthy(xa_air_l_fixnum_fits(tail(cb))) and
                        al_num_eq((tail(cb) & 63), 0)) or
                    (al_equal(opstr, "l.mul") and (not (cb is None)) and al_num_eq(tail(cb), 1)) or
                    (al_equal(opstr, "l.and") and (not (cb is None)) and al_num_eq(tail(cb), -1)) or
                    ((al_equal(opstr, "l.and") or al_equal(opstr, "l.or")) and
                        al_eq(xa_air_v_op_tag(a0), sym("var")) and
                        al_eq(xa_air_v_op_tag(a1), sym("var")) and
                        al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))):
                    cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                elif (((al_equal(opstr, "l.add") or al_equal(opstr, "l.or") or al_equal(opstr, "l.xor")) and
                        (not (ca is None)) and
                        al_num_eq(tail(ca), 0)) or
                    (al_equal(opstr, "l.mul") and (not (ca is None)) and al_num_eq(tail(ca), 1)) or
                    (al_equal(opstr, "l.and") and (not (ca is None)) and al_num_eq(tail(ca), -1))):
                    cr = xa_air_opt_l_copy_to_op(d0, a1, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                elif (not (add_re is None)):
                    x_op = nth(0, add_re)
                    comb = nth(1, add_re)
                    if al_num_eq(comb, 0):
                        cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                    else:
                        use_sub = (al_bool((comb < 0)) and al_bool((comb >= -2147483647)))
                        nins = (
                            xa_air_mk_inst(dsts, "l.sub", [x_op, [sym("imm-i"), (0 - comb)]], facts, isrc, attrs)
                            if al_truthy(use_sub)
                            else xa_air_mk_inst(dsts, "l.add", [x_op, [sym("imm-i"), comb]], facts, isrc, attrs)
                        )
                        is_t0 = (al_bool(al_num_eq((comb % 8), 0)) if al_truthy(xa_air_opt_l_op_tag0_p(x_op, tag0_m)) else None)
                        ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
                        ndef = map_put(def_m, d0, [sym("add-imm"), x_op, comb])
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif (al_equal(opstr, "l.and") and
                    (((not (cb is None)) and
                            al_num_eq(tail(cb), 7) and
                            (not (xa_air_opt_l_match_tag_valbits(a0, def_m) is None))) or
                        ((not (ca is None)) and
                            al_num_eq(tail(ca), 7) and
                            (not (xa_air_opt_l_match_tag_valbits(a1, def_m) is None))))):
                    tv = (
                        xa_air_opt_l_match_tag_valbits(a0, def_m)
                        if ((not (cb is None)) and al_num_eq(tail(cb), 7))
                        else xa_air_opt_l_match_tag_valbits(a1, def_m)
                    )
                    rv = tail(tv)
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), rv])
                    nci64 = map_put(ci64_m, d0, rv)
                    nfit = map_put(fit61_m, d0, True)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif (al_equal(opstr, "l.and") and
                    (((not (cb is None)) and
                            (tail(cb) >= 0) and
                            (tail(cb) <= 7) and
                            al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m))) or
                        ((not (ca is None)) and
                            (tail(ca) >= 0) and
                            (tail(ca) <= 7) and
                            al_truthy(xa_air_opt_l_op_tag0_p(a1, tag0_m))))):
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), 0])
                    nci64 = map_put(ci64_m, d0, 0)
                    ntag0 = map_put(tag0_m, d0, True)
                    nfit = map_put(fit61_m, d0, True)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                elif (al_equal(opstr, "l.sar") and
                    (not (cb is None)) and
                    al_num_eq(tail(cb), 3) and
                    al_eq(xa_air_v_op_tag(a0), sym("var")) and
                    al_truthy((
                        lambda da0:
                            (
                                (
                                    (xa_air_opt_l_op_fit61_p(nth(1, da0), fit61_m, valtbl) if al_num_eq(nth(2, da0), 3) else None)
                                    if al_eq(head(da0), sym("shl"))
                                    else None
                                )
                                if (not (da0 is None))
                                else None
                            )
                    )(def_m.get(xa_air_v_op_arg1(a0))))):
                    x_op = nth(1, def_m.get(xa_air_v_op_arg1(a0)))
                    cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                elif (al_equal(opstr, "l.mul") and
                    (((not (cb is None)) and (xa_air_opt_pow2_exp(tail(cb)) >= 1)) or
                        ((not (ca is None)) and (xa_air_opt_pow2_exp(tail(ca)) >= 1)))):
                    right_p = (al_bool((not (cb is None))) and al_bool((xa_air_opt_pow2_exp(tail(cb)) >= 1)))
                    x_op = (a0 if al_truthy(right_p) else a1)
                    k = xa_air_opt_pow2_exp((tail(cb) if al_truthy(right_p) else tail(ca)))
                    nins = xa_air_mk_inst(dsts, "l.shl", [x_op, [sym("imm-i"), k]], facts, isrc, attrs)
                    is_t0 = (True if (k >= 3) else xa_air_opt_l_op_tag0_p(x_op, tag0_m))
                    ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
                    ndef = map_put(def_m, d0, [sym("shl"), x_op, k])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                else:
                    is_t0 = (al_or(
                        (
                            (al_bool(((tail(cb) & 63) >= 3)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
                            if (not (cb is None))
                            else None
                        ),
                        lambda: xa_air_opt_l_op_tag0_p(a0, tag0_m)
                    ) if al_equal(opstr, "l.shl") else (al_or(xa_air_opt_l_op_tag0_p(a0, tag0_m), lambda: xa_air_opt_l_op_tag0_p(a1, tag0_m)) if al_equal(opstr, "l.mul") else ((
                        True
                        if ((not (ca is None)) and al_num_eq((tail(ca) % 8), 0))
                        else (
                            True
                            if ((not (cb is None)) and al_num_eq((tail(cb) % 8), 0))
                            else (xa_air_opt_l_op_tag0_p(a1, tag0_m) if al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m)) else None)
                        )
                    ) if al_equal(opstr, "l.and") else ((xa_air_opt_l_op_tag0_p(a1, tag0_m) if al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m)) else None) if (al_equal(opstr, "l.add") or
                        al_equal(opstr, "l.sub") or
                        al_equal(opstr, "l.or") or
                        al_equal(opstr, "l.xor")) else None))))
                    ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
                    ndef = (map_put(def_m, d0, [sym("shl"), a0, (tail(cb) & 63)]) if (al_equal(opstr, "l.shl") and (not (cb is None)) and al_truthy(xa_air_l_fixnum_fits(tail(cb)))) else (map_put(def_m, d0, [sym("add-imm"), a0, tail(cb)]) if (al_equal(opstr, "l.add") and
                        al_eq(xa_air_v_op_tag(a0), sym("var")) and
                        (not (cb is None)) and
                        numberp(tail(cb)) and
                        (not f64p(tail(cb))) and
                        al_equal(str(xa_air_v_op_type(a0, valtbl)), "i64")) else (map_put(def_m, d0, [sym("add-imm"), a1, tail(ca)]) if (al_equal(opstr, "l.add") and
                        al_eq(xa_air_v_op_tag(a1), sym("var")) and
                        (not (ca is None)) and
                        numberp(tail(ca)) and
                        (not f64p(tail(ca))) and
                        al_equal(str(xa_air_v_op_type(a1, valtbl)), "i64")) else (map_put(def_m, d0, [sym("add-imm"), a0, (0 - tail(cb))]) if (al_equal(opstr, "l.sub") and
                        al_eq(xa_air_v_op_tag(a0), sym("var")) and
                        (not (cb is None)) and
                        numberp(tail(cb)) and
                        (not f64p(tail(cb))) and
                        al_equal(str(xa_air_v_op_type(a0, valtbl)), "i64")) else def_m))))
                    is_f61 = ((
                        (al_bool(((tail(cb) & 63) >= 3)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
                        if (not (cb is None))
                        else None
                    ) if al_equal(opstr, "l.sar") else ((
                        (al_bool(((tail(cb) & 63) >= 4)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
                        if (not (cb is None))
                        else None
                    ) if al_equal(opstr, "l.shr") else ((
                        True
                        if ((not (ca is None)) and (tail(ca) >= 0) and (tail(ca) <= 1152921504606846975))
                        else (
                            True
                            if ((not (cb is None)) and (tail(cb) >= 0) and (tail(cb) <= 1152921504606846975))
                            else (
                                xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
                                if al_truthy(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))
                                else None
                            )
                        )
                    ) if al_equal(opstr, "l.and") else ((
                        xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
                        if al_truthy(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))
                        else None
                    ) if (al_equal(opstr, "l.or") or al_equal(opstr, "l.xor")) else None))))
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(is_f61) else fit61_m)
                    next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
            elif ((al_equal(opstr, "l.add.ovf") or al_equal(opstr, "l.sub.ovf") or al_equal(opstr, "l.mul.ovf")) and
                pairp(args) and
                pairp(tail(args))):
                t0_a = xa_air_opt_l_op_tag0_p(nth(0, args), tag0_m)
                t0_b = xa_air_opt_l_op_tag0_p(nth(1, args), tag0_m)
                is_t0 = (
                    (t0_a if al_truthy(t0_a) else t0_b)
                    if al_equal(opstr, "l.mul.ovf")
                    else (t0_b if al_truthy(t0_a) else None)
                )
                ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (pairp(args) and pairp(tail(args)) and al_truthy(xa_air_opt_l_cmp_op_p(opstr))):
                a0 = nth(0, args)
                a1 = nth(1, args)
                ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
                cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
                res = (xa_air_opt_l_same_cmp_truth(opstr) if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
                    al_eq(xa_air_v_op_tag(a1), sym("var")) and
                    al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))) else (xa_air_opt_l_eval_cmp(opstr, tail(ca), tail(cb)) if ((not (ca is None)) and
                    (not (cb is None)) and
                    al_truthy(xa_air_l_fixnum_fits(tail(ca))) and
                    al_truthy(xa_air_l_fixnum_fits(tail(cb)))) else None))
                if (not (res is None)):
                    truth = tail(res)
                    nins = xa_air_opt_l_b1_fold_inst(dsts, isrc, attrs, truth)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (sym("true") if al_truthy(truth) else sym("false"))), not_b1_m, def_m, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
                else:
                    zb = xa_air_opt_l_match_zext_b1(opstr, a0, a1, ca, cb, def_m)
                    eq7v = (xa_air_opt_match_eq7_var(opstr, args) if (zb is None) else None)
                    vb = (None if (eq7v is None) else def_m.get(eq7v))
                    sel_op = (
                        def_m.get(xa_air_v_op_arg1(nth(1, vb)))
                        if ((not (vb is None)) and
                            al_eq(head(vb), sym("val-bits")) and
                            al_eq(xa_air_v_op_tag(nth(1, vb)), sym("var")))
                        else None
                    )
                    if (pairp(zb) and al_truthy(tail(zb))):
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, map_put(subst, d0, head(zb)), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                    elif pairp(zb):
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, head(zb)), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    elif ((not (sel_op is None)) and
                        al_eq(head(sel_op), sym("select-bool")) and
                        al_eq(xa_air_v_op_tag(nth(1, sel_op)), sym("var"))):
                        flag_op = nth(1, sel_op)
                        t_is_nil = nth(2, sel_op)
                        is_eq = al_equal(opstr, "l.eq")
                        if al_eq(is_eq, t_is_nil):
                            cr = xa_air_opt_l_copy_to_op(d0, flag_op, "b1", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                        else:
                            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, flag_op), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    else:
                        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 115) and
                al_equal(opstr, "l.select") and
                pairp(args) and
                pairp(tail(args)) and
                pairp(tail(tail(args)))):
                c_op = nth(0, args)
                cv = (cb1_m.get(xa_air_v_op_arg1(c_op)) if al_eq(xa_air_v_op_tag(c_op), sym("var")) else None)
                if (not (cv is None)):
                    arm = (nth(1, args) if al_eq(cv, sym("true")) else nth(2, args))
                    cr = xa_air_opt_l_copy_to_op(d0, arm, str(xa_air_v_dst_type(head(dsts))), valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, True), True)
                else:
                    tk = xa_air_opt_val_kind(nth(1, args), def_m)
                    fk = xa_air_opt_val_kind(nth(2, args), def_m)
                    ndef = (
                        map_put(def_m, d0, [sym("select-bool"), c_op, al_eq(tk, sym("k-nil"))])
                        if ((not (tk is None)) and (not (fk is None)) and (not al_eq(tk, fk)))
                        else def_m
                    )
                    nfit = (
                        map_put(fit61_m, d0, True)
                        if (al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                            al_truthy(xa_air_opt_l_op_fit61_p(nth(1, args), fit61_m, valtbl)) and
                            al_truthy(xa_air_opt_l_op_fit61_p(nth(2, args), fit61_m, valtbl)))
                        else fit61_m
                    )
                    next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 122) and
                al_equal(opstr, "l.zext") and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args)):
                s_op = (nth(1, args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else head(args))
                cv = (
                    cb1_m.get(xa_air_v_op_arg1(s_op))
                    if ((not (s_op is None)) and al_eq(xa_air_v_op_tag(s_op), sym("var")))
                    else None
                )
                if (cv is None):
                    sty = (None if (s_op is None) else str(xa_air_v_op_type(s_op, valtbl)))
                    is_small = (al_equal(sty, "b1") or (al_equal(sty, "i8") or (al_equal(sty, "i16") or al_equal(sty, "i32"))))
                    nfit = (map_put(fit61_m, d0, True) if al_truthy(is_small) else fit61_m)
                    ndef = (
                        map_put(def_m, d0, [sym("zext-b1"), s_op])
                        if (al_equal(sty, "b1") and al_eq(xa_air_v_op_tag(s_op), sym("var")))
                        else def_m
                    )
                    next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
                else:
                    rv = (1 if al_eq(cv, sym("true")) else 0)
                    nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
                    nsubst = map_put(subst, d0, [sym("imm-i"), rv])
                    nci64 = map_put(ci64_m, d0, rv)
                    nfit = map_put(fit61_m, d0, True)
                    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
            elif (al_num_eq(c2, 115) and
                al_equal(opstr, "l.sext") and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args)):
                s_op = (nth(1, args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else head(args))
                sty = (None if (s_op is None) else str(xa_air_v_op_type(s_op, valtbl)))
                is_small = (al_equal(sty, "i8") or (al_equal(sty, "i16") or al_equal(sty, "i32")))
                nfit = (map_put(fit61_m, d0, True) if al_truthy(is_small) else fit61_m)
                next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, acc_keep, nchg_keep)
            else:
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
def xa_air_opt_l_sr_term(term, not_b1_m, cb1_m):
    t1 = (
        (
            lambda args:
                (
                    lambda c_op:
                        (
                            (
                                lambda orig_c:
                                    (
                                        term
                                        if (orig_c is None)
                                        else xa_air_mk_term(
                                            "br",
                                            [orig_c, nth(2, args), nth(1, args)],
                                            xa_air_term_src(term),
                                            xa_air_term_attrs(term)
                                        )
                                    )
                            )(not_b1_m.get(xa_air_v_op_arg1(c_op)))
                            if al_eq(xa_air_v_op_tag(c_op), sym("var"))
                            else term
                        )
                )(nth(0, args))
        )(xa_air_term_args(term))
        if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br") and (al_len(not_b1_m) > 0))
        else term
    )
    return xa_air_opt_cfold_term(t1, cb1_m)

# Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
def xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, fit61_m, subst, tmp_id, blks_m, cfg_chg, has_hcase):
    if (rpo is None):
        return [subst, blks_m, cfg_chg, has_hcase]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bname = (head(bb) if pairp(bb) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bparams = (head(bc) if pairp(bc) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        orig_term = (head(be) if pairp(be) else None)
        bf = (tail(be) if pairp(be) else None)
        battrs = (head(bf) if pairp(bf) else None)
        ir = xa_air_opt_l_sr_insts(insts, 0, al_len(insts), valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, None, None], tmp_id, None, None)
        ir1 = tail(ir)
        nt0 = head(ir1)
        ir2 = tail(ir1)
        nci = head(ir2)
        ir3 = tail(ir2)
        ncb1 = head(ir3)
        ir4 = tail(ir3)
        nnotb1 = head(ir4)
        ir5 = tail(ir4)
        ndef = head(ir5)
        ir6 = tail(ir5)
        nsubst = head(ir6)
        ir7 = tail(ir6)
        nfit = head(ir7)
        ir8 = tail(ir7)
        ntmp = head(ir8)
        ir9 = tail(ir8)
        ichg = head(ir9)
        nhcase = (has_hcase if al_truthy(has_hcase) else head(tail(ir9)))
        term0 = (orig_term if al_num_eq(al_len(nsubst), 0) else xa_air_opt_subst_term(orig_term, nsubst))
        nterm = xa_air_opt_l_sr_term(term0, nnotb1, ncb1)
        tchg = al_bool((not al_eq(nterm, term0)))
        bchg = (ichg if al_truthy(ichg) else al_bool((not al_eq(nterm, orig_term))))
        nblks_m = (
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
            if al_truthy(bchg)
            else blks_m
        )
        return xa_air_opt_l_sr_rpo_loop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblks_m, (cfg_chg if al_truthy(cfg_chg) else tchg), nhcase)

# Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
# Returns (blocks changed rpo-pair has-hcase).
def xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, has_hnd):
    nb = al_len(blocks)
    if (nb <= 0):
        return [blocks, None, None, None]
    else:
        rpo_pair = (
            cons([0], map_put({}, 0, 0))
            if al_num_eq(nb, 1)
            else xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)
        )
        rpo = head(rpo_pair)
        rr = xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, {}, {}, {}, {}, {}, {}, {}, 0, {}, None, None)
        subst = nth(0, rr)
        blks_m = nth(1, rr)
        cfg_chg = nth(2, rr)
        has_hcase = nth(3, rr)
        if (al_num_eq(al_len(blks_m), 0) and al_num_eq(al_len(subst), 0)):
            return [blocks, None, rpo_pair, has_hcase]
        else:
            blks0 = (
                blocks
                if al_num_eq(al_len(blks_m), 0)
                else xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            )
            all_vis = al_bool(al_num_eq(xa_air_opt_rn_count(tail(rpo_pair)), nb))
            blks1 = (
                blks0
                if (al_num_eq(al_len(subst), 0) or al_truthy(all_vis))
                else xa_air_opt_apply_subst_blks(blks0, 0, al_len(blks0), subst, None)
            )
            return [blks1, True, (None if al_truthy(cfg_chg) else rpo_pair), has_hcase]

# Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
def xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx):
    nb = al_len(blocks)
    return xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, (None if (nb <= 1) else xa_air_opt_has_handler_p(blocks, 0, nb)))

# Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
def xa_air_opt_l_sr_core(blocks, valtbl, blkidx):
    sr = xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx)
    return cons(nth(0, sr), nth(1, sr))

# Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
def xa_air_opt_l_sr(fn):
    sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(fn), xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn))
    if (tail(sr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(sr))

# Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
# Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
def xa_air_opt_l_const_alloc_size(ins):
    op = xa_air_inst_op(ins)
    if al_equal((op if stringp(op) else str(op)), "l.alloc"):
        args = xa_air_inst_args(ins)
        if (pairp(args) and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-i")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
            sz = xa_air_v_op_arg1(nth(0, args))
            if ((sz >= 8) and (sz <= xa_air_young_max()) and al_num_eq((sz % 8), 0)):
                return sz
            else:
                return -1
        else:
            return -1
    else:
        return -1

# Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
def xa_air_opt_l_coalesce_barrier_p(ins):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    info = xa_air_op_info(op)
    if (info is None):
        return True
    else:
        flags = xa_air_v_op_flags(info)
        eff = xa_air_opt_inst_eff_with_info(ins, info)
        return (
            True
            if (not al_num_eq((eff & 508), 0))
            else (
                True
                if (not al_num_eq((flags & 1001), 0))
                else al_or(
                    xa_air_v_any_call_op_p(opstr),
                    lambda: (
                        al_equal(opstr, "h.mv.call") or
                        (
                            al_equal(opstr, "l.alloc") or
                            (
                                al_equal(opstr, "l.alloc.fill") or
                                (
                                    al_equal(opstr, "l.store.wb") or
                                    (
                                        al_equal(opstr, "l.memcpy") or
                                        (
                                            al_equal(opstr, "l.memset") or
                                            (
                                                al_equal(opstr, "l.tc.store") or
                                                (
                                                    al_equal(opstr, "l.sys") or
                                                    (
                                                        al_equal(opstr, "h.arena.enter") or
                                                        (
                                                            al_equal(opstr, "h.arena.exit") or
                                                            (
                                                                al_equal(opstr, "h.catch.enter") or
                                                                (al_equal(opstr, "h.catch.exit") or al_equal(opstr, "h.fuel"))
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

# Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
def xa_air_opt_l_strip_batch_attrs(attrs):
    return xa_air_opt_attrs_del(xa_air_opt_attrs_del(attrs, "alloc-batch-total"), "alloc-batch-member")

# Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
def xa_air_opt_l_clear_batch_inst(ins):
    if al_equal(str(xa_air_inst_op(ins)), "l.alloc"):
        return xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(ins))
        )
    else:
        return ins

# Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
def xa_air_opt_l_mark_batch_insts(insts, i, n, batch_map, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = xa_air_opt_l_clear_batch_inst(al_vec_ref(insts, i))
        bval = batch_map.get(i)
        nins = (
            ins
            if (bval is None)
            else (
                lambda nattrs:
                    xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        xa_air_inst_op(ins),
                        xa_air_inst_args(ins),
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        nattrs
                    )
            )((
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-member", True)
                    if al_eq(bval, sym("member"))
                    else xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-total", bval)
                ))
        )
        return xa_air_opt_l_mark_batch_insts(insts, al_wrap((i + 1)), n, batch_map, cons(nins, acc))

# Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
def xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map):
    if ((leader_idx < 0) or (members is None)):
        return batch_map
    else:
        return xa_air_opt_l_flush_members(members, map_put(({} if (batch_map is None) else batch_map), leader_idx, total))

# Marks every follower instruction index of a coalesced allocation batch as 'member.
def xa_air_opt_l_flush_members(members, batch_map):
    if (members is None):
        return batch_map
    else:
        return xa_air_opt_l_flush_members(tail(members), map_put(batch_map, head(members), sym("member")))

# Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
def xa_air_opt_l_scan_coalesce(insts, i, n, leader_idx, members, total, batch_map):
    if (i >= n):
        return xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
    else:
        ins = al_vec_ref(insts, i)
        sz = xa_air_opt_l_const_alloc_size(ins)
        if (sz > 0):
            if ((leader_idx >= 0) and ((total + sz) <= xa_air_young_max())):
                return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, cons(i, members), (total + sz), batch_map)
            else:
                bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
                return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, i, None, sz, bm1)
        elif ((leader_idx >= 0) and al_truthy(xa_air_opt_l_coalesce_barrier_p(ins))):
            bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
            return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, -1, None, 0, bm1)
        else:
            return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, members, total, batch_map)

# Annotates coalesced allocation batches within a single basic block.
def xa_air_opt_l_coalesce_blk(blk):
    insts = xa_air_blk_insts(blk)
    n = al_len(insts)
    if (n < 2):
        return cons(blk, None)
    else:
        bm = xa_air_opt_l_scan_coalesce(insts, 0, n, -1, None, 0, None)
        if (bm is None):
            return cons(blk, None)
        else:
            ninsts = xa_air_opt_l_mark_batch_insts(insts, 0, n, bm, None)
            return cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ),
                True
            )

# Runs allocation-coalescing batch annotation across every block in a block vector.
def xa_air_opt_l_coalesce_blks(blocks, b, nb, acc, changed):
    if (b >= nb):
        if (changed is None):
            return cons(blocks, None)
        else:
            return cons(xa_air_list_to_vec(reverse(acc)), True)
    else:
        br = xa_air_opt_l_coalesce_blk(al_vec_ref(blocks, b))
        return xa_air_opt_l_coalesce_blks(blocks, al_wrap((b + 1)), nb, cons(head(br), acc), (changed if al_truthy(changed) else tail(br)))

# Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
def xa_air_opt_l_coalesce(fn):
    blocks = xa_air_fn_blocks(fn)
    cr = xa_air_opt_l_coalesce_blks(blocks, 0, al_len(blocks), None, None)
    if (tail(cr) is None):
        return fn
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            head(cr),
            xa_air_fn_valtbl(fn),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
        )

# L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
# Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
def xa_air_opt_l_passthru_target(blk):
    ba = (tail(blk) if pairp(blk) else None)
    bb = (tail(ba) if pairp(ba) else None)
    bc = (tail(bb) if pairp(bb) else None)
    bparams = (head(bc) if pairp(bc) else None)
    bd = (tail(bc) if pairp(bc) else None)
    binsts = (head(bd) if pairp(bd) else None)
    if (al_num_eq((head(ba) if pairp(ba) else None), 0) or
        pairp(bparams) or
        (not al_num_eq(al_len(binsts), 0))):
        return None
    else:
        be = (tail(bd) if pairp(bd) else None)
        term = (head(be) if pairp(be) else None)
        bf = (tail(be) if pairp(be) else None)
        battrs = (head(bf) if pairp(bf) else None)
        targs = (None if (term is None) else xa_air_term_args(term))
        if ((not (term is None)) and
            al_truthy((lambda top: al_equal((top if stringp(top) else str(top)), "jump"))(xa_air_term_op(term))) and
            pairp(targs) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header")))):
            tgt = head(targs)
            if (al_eq(xa_air_v_op_tag(tgt), sym("blk-ref")) and
                (not al_equal(xa_air_v_op_arg1(tgt), (head(bb) if pairp(bb) else None)))):
                return tgt
            else:
                return None
        else:
            return None

# Finds a branch-join shape and its required single-use names before scanning any uses.
def xa_air_opt_l_cbr_candidate(blk):
    bparams = xa_air_blk_params(blk)
    insts = xa_air_blk_insts(blk)
    if (al_num_eq(xa_air_blk_id(blk), 0) or
        (not pairp(bparams)) or
        pairp(tail(bparams)) or
        (al_len(insts) > 2)):
        return None
    else:
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        term = xa_air_blk_term(blk)
        if ((not (term is None)) and
            al_truthy((lambda top: al_equal((top if stringp(top) else str(top)), "br"))(xa_air_term_op(term))) and
            pairp(xa_air_term_args(term)) and
            pairp(tail(xa_air_term_args(term))) and
            pairp(tail(tail(xa_air_term_args(term)))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header")))):
            targs = xa_air_term_args(term)
            c_op = nth(0, targs)
            t_ref = nth(1, targs)
            f_ref = nth(2, targs)
            if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
                al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) and
                al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) and
                (not al_equal(xa_air_v_op_arg1(t_ref), bname)) and
                (not al_equal(xa_air_v_op_arg1(f_ref), bname))):
                p = xa_air_v_param_name(head(bparams))
                pty = str(xa_air_v_param_type(head(bparams)))
                cname = xa_air_v_op_arg1(c_op)
                ni = al_len(insts)
                if (al_num_eq(ni, 0) and al_equal(pty, "b1") and al_equal(cname, p)):
                    return cons([sym("b1-direct"), t_ref, f_ref], [p])
                elif (al_num_eq(ni, 2) and al_equal(pty, "val")):
                    i0 = insts[0]
                    i1 = insts[1]
                    d0s = xa_air_inst_dsts(i0)
                    d1s = xa_air_inst_dsts(i1)
                    if (al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
                        pairp(d0s) and
                        (tail(d0s) is None) and
                        al_equal(str(xa_air_v_dst_type(head(d0s))), "i64") and
                        al_equal(xa_air_inst_args(i0), [[sym("var"), p]]) and
                        pairp(d1s) and
                        (tail(d1s) is None) and
                        al_equal(xa_air_v_dst_name(head(d1s)), cname)):
                        v1 = xa_air_v_dst_name(head(d0s))
                        op1 = str(xa_air_inst_op(i1))
                        eq7v = xa_air_opt_match_eq7_var(op1, xa_air_inst_args(i1))
                        if al_equal(eq7v, v1):
                            return cons(
                                [(sym("val-is-nil") if al_equal(op1, "l.eq") else sym("val-not-nil")), t_ref, f_ref],
                                [p, v1, cname]
                            )
                        else:
                            return None
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None

# Tests only the SSA names whose single-use status matters for a threading candidate.
def xa_air_opt_l_cbr_single_uses_p(names, uses_m):
    return (
        True
        if (names is None)
        else (
            xa_air_opt_l_cbr_single_uses_p(tail(names), uses_m)
            if al_equal(uses_m.get(head(names)), 1)
            else None
        )
    )

# Shares a whole-function use count lazily across the structurally eligible branch joins.
def xa_air_opt_l_build_pt_cbr_maps(blocks, b, nb, uses_m, pt_m, cbr_m):
    if (b >= nb):
        return cons(pt_m, cbr_m)
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        pt = xa_air_opt_l_passthru_target(blk)
        npt = (pt_m if (pt is None) else map_put(pt_m, bname, pt))
        cand = (xa_air_opt_l_cbr_candidate(blk) if (pt is None) else None)
        nu = (
            xa_air_opt_count_uses_blks(blocks, 0, nb, {})
            if ((not (cand is None)) and (uses_m is None))
            else uses_m
        )
        ncbr = (
            map_put(cbr_m, bname, head(cand))
            if ((not (cand is None)) and al_truthy(xa_air_opt_l_cbr_single_uses_p(tail(cand), nu)))
            else cbr_m
        )
        return xa_air_opt_l_build_pt_cbr_maps(blocks, al_wrap((b + 1)), nb, nu, npt, ncbr)

# First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
# `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
# Returns `(pt-m cands-rev want nw)`.
def xa_air_opt_l_pt_cbr_scan(blocks, b, nb, pt_m, cands, want, nw: int):
    if (b >= nb):
        return [pt_m, cands, want, nw]
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        pt = xa_air_opt_l_passthru_target(blk)
        cand = (xa_air_opt_l_cbr_candidate(blk) if (pt is None) else None)
        if (not (pt is None)):
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, map_put(pt_m, bname, pt), cands, want, nw)
        elif (cand is None):
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cands, want, nw)
        else:
            wr = xa_air_opt_l_cbr_want_names(tail(cand), want, nw)
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cons(cons(bname, cand), cands), head(wr), tail(wr))

# Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
def xa_air_opt_l_cbr_want_names(names, want, nw: int):
    if (names is None):
        return cons(want, nw)
    elif (head(names) in want):
        return xa_air_opt_l_cbr_want_names(tail(names), want, nw)
    else:
        return xa_air_opt_l_cbr_want_names(tail(names), map_put(want, head(names), nw), al_wrap((nw + 1)))

# Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
# xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_ops(wl, want, cnt: list[int]) -> list[int]:
    if (wl is None):
        return cnt
    else:
        op = head(wl)
        rem = tail(wl)
        if (not pairp(op)):
            return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
        else:
            tag = head(op)
            if al_eq(tag, sym("var")):
                k = want.get(head(tail(op)))
                if (k is None):
                    return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                else:
                    return xa_air_opt_l_cbr_count_ops(rem, want, i64_vec_set(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1))))
            elif al_eq(tag, sym("blk-ref")):
                args = nth(2, op)
                return xa_air_opt_l_cbr_count_ops((args if (rem is None) else xa_rev_prepend(args, rem)), want, cnt)
            elif al_eq(tag, sym("sw-arm")):
                bref = nth(2, op)
                if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))):
                    args = nth(2, bref)
                    return xa_air_opt_l_cbr_count_ops((args if (rem is None) else xa_rev_prepend(args, rem)), want, cnt)
                else:
                    return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
            else:
                return xa_air_opt_l_cbr_count_ops(rem, want, cnt)

# Counts wanted-name uses over one block's instruction arguments.
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_insts(insts, i: int, n: int, want, cnt: list[int]) -> list[int]:
    if (i >= n):
        return cnt
    else:
        return xa_air_opt_l_cbr_count_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, cnt))

# Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_blks(blocks, b: int, nb: int, want, cnt: list[int]) -> list[int]:
    if (b >= nb):
        return cnt
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        return xa_air_opt_l_cbr_count_blks(blocks, al_wrap((b + 1)), nb, want, xa_air_opt_l_cbr_count_ops((None if (term is None) else xa_air_term_args(term)), want, xa_air_opt_l_cbr_count_insts(insts, 0, al_len(insts), want, cnt)))

# True when every name of a candidate has exactly one use in the counter slots.
def xa_air_opt_l_cbr_single_slots_p(names, want, cnt):
    return (
        True
        if (names is None)
        else (
            xa_air_opt_l_cbr_single_slots_p(tail(names), want, cnt)
            if al_num_eq(al_vec_ref(cnt, want.get(head(names))), 1)
            else None
        )
    )

# Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
def xa_air_opt_l_cbr_collect(cands_rev, want, cnt, cbr_m):
    if (cands_rev is None):
        return cbr_m
    else:
        c = head(cands_rev)
        return xa_air_opt_l_cbr_collect(tail(cands_rev), want, cnt, (
            map_put(cbr_m, head(c), head(tail(c)))
            if al_truthy(xa_air_opt_l_cbr_single_slots_p(tail(tail(c)), want, cnt))
            else cbr_m
        ))

# Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
# only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
def xa_air_opt_l_pt_cbr_maps(blocks, nb: int):
    sc = xa_air_opt_l_pt_cbr_scan(blocks, 0, nb, {}, None, {}, 0)
    cands = nth(1, sc)
    nw = nth(3, sc)
    if (cands is None):
        return cons(nth(0, sc), {})
    elif (nw > xa_air_opt_dense_cap()):
        return xa_air_opt_l_build_pt_cbr_maps(blocks, 0, nb, None, {}, {})
    else:
        cnt = xa_air_opt_l_cbr_count_blks(blocks, 0, nb, nth(2, sc), ([0] * (1 if al_num_eq(nw, 0) else nw)))
        return cons(nth(0, sc), xa_air_opt_l_cbr_collect(cands, nth(2, sc), cnt, {}))

# Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
def xa_air_opt_l_scan_pred_selects(insts, i, n, def_m, sel_m, arg_op):
    if (i >= n):
        kind = xa_air_opt_val_kind(arg_op, def_m)
        if al_eq(kind, sym("k-nil")):
            return sym("nil-val")
        elif al_eq(kind, sym("k-non-nil")):
            return sym("non-nil-val")
        else:
            return sel_m.get(xa_air_v_op_arg1(arg_op))
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        opstr = (op if stringp(op) else str(op))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        if (not stringp(d0)):
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        elif (al_equal(opstr, "h.const") and pairp(args)):
            atag = xa_air_v_op_tag(nth(0, args))
            if al_eq(atag, sym("imm-nil")):
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-nil")]), sel_m, arg_op)
            elif (al_eq(atag, sym("imm-t")) or
                al_eq(atag, sym("imm-sym")) or
                al_eq(atag, sym("imm-i")) or
                al_eq(atag, sym("imm-f")) or
                al_eq(atag, sym("imm-str")) or
                al_eq(atag, sym("imm-data"))):
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-non-nil")]), sel_m, arg_op)
            else:
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        elif al_equal(opstr, "l.tag"):
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-non-nil")]), sel_m, arg_op)
        elif (al_equal(opstr, "l.select") and pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
            c_op = nth(0, args)
            tk = xa_air_opt_val_kind(nth(1, args), def_m)
            fk = xa_air_opt_val_kind(nth(2, args), def_m)
            nsel = (
                map_put(sel_m, d0, [c_op, al_eq(tk, sym("k-non-nil"))])
                if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
                    (not (tk is None)) and
                    (not (fk is None)) and
                    (not al_eq(tk, fk)))
                else sel_m
            )
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, nsel, arg_op)
        else:
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)

# Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
def xa_air_opt_l_resolve_blkref(bref, pt_m, visited, steps):
    if ((steps >= 32) or (not (pairp(bref) and al_eq(head(bref), sym("blk-ref"))))):
        return bref
    else:
        bname = nth(1, bref)
        bargs = nth(2, bref)
        if ((not (bargs is None)) or (bname in visited)):
            return bref
        else:
            tgt = pt_m.get(bname)
            if (tgt is None):
                return bref
            else:
                return xa_air_opt_l_resolve_blkref(tgt, pt_m, map_put(visited, bname, True), al_wrap((steps + 1)))

# Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
def xa_air_opt_l_thread_op(opnd, pt_m):
    if (not pairp(opnd)):
        return cons(opnd, None)
    else:
        tag = head(opnd)
        if al_eq(tag, sym("blk-ref")):
            res = xa_air_opt_l_resolve_blkref(opnd, pt_m, {}, 0)
            return cons(res, al_bool((not al_eq(res, opnd))))
        elif al_eq(tag, sym("sw-arm")):
            bref = nth(2, opnd)
            res = xa_air_opt_l_resolve_blkref(bref, pt_m, {}, 0)
            if al_eq(res, bref):
                return cons(opnd, None)
            else:
                return cons([sym("sw-arm"), nth(1, opnd), res], True)
        else:
            return cons(opnd, None)

# Threads passthrough targets across an operand list for terminators or h.case instructions.
def xa_air_opt_l_thread_ops(ops, pt_m, acc, chg):
    if (ops is None):
        return cons(reverse(acc), chg)
    else:
        r = xa_air_opt_l_thread_op(head(ops), pt_m)
        return xa_air_opt_l_thread_ops(tail(ops), pt_m, cons(head(r), acc), (chg if al_truthy(chg) else tail(r)))

# Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
def xa_air_opt_l_thread_br_arm(bref, cname, truth_p, pt_m, cbr_m):
    if (not al_eq(xa_air_v_op_tag(bref), sym("blk-ref"))):
        return cons(bref, None)
    else:
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        if (pairp(bargs) and
            (tail(bargs) is None) and
            al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) and
            al_equal(xa_air_v_op_arg1(head(bargs)), cname)):
            cbr = cbr_m.get(bname)
            if ((not (cbr is None)) and al_eq(nth(0, cbr), sym("b1-direct"))):
                raw = (nth(1, cbr) if al_truthy(truth_p) else nth(2, cbr))
                res = (raw if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(raw, pt_m, {}, 0))
                return cons(res, True)
            else:
                return cons(bref, None)
        else:
            return cons(bref, None)

# Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
def xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m):
    if ((term is None) or al_num_eq(al_len(cbr_m), 0)):
        return cons(term, None)
    else:
        top = str(xa_air_term_op(term))
        targs = xa_air_term_args(term)
        if (al_equal(top, "br") and
            pairp(targs) and
            pairp(tail(targs)) and
            pairp(tail(tail(targs))) and
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var"))):
            cname = xa_air_v_op_arg1(nth(0, targs))
            tr = xa_air_opt_l_thread_br_arm(nth(1, targs), cname, True, pt_m, cbr_m)
            fr = xa_air_opt_l_thread_br_arm(nth(2, targs), cname, None, pt_m, cbr_m)
            if (al_truthy(tail(tr)) or al_truthy(tail(fr))):
                return cons(
                    xa_air_mk_term(
                        "br",
                        [nth(0, targs), head(tr), head(fr)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    ),
                    True
                )
            else:
                return cons(term, None)
        elif (not (al_equal(top, "jump") and
            pairp(targs) and
            (tail(targs) is None) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))):
            return cons(term, None)
        else:
            bref = head(targs)
            bname = xa_air_v_op_arg1(bref)
            bargs = xa_air_v_op_arg2(bref)
            cbr = (cbr_m.get(bname) if (pairp(bargs) and (tail(bargs) is None)) else None)
            if (cbr is None):
                return cons(term, None)
            else:
                arg_op = head(bargs)
                ckind = nth(0, cbr)
                t_ref0 = nth(1, cbr)
                f_ref0 = nth(2, cbr)
                t_ref = (t_ref0 if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(t_ref0, pt_m, {}, 0))
                f_ref = (f_ref0 if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(f_ref0, pt_m, {}, 0))
                if (not al_eq(xa_air_v_op_tag(arg_op), sym("var"))):
                    return cons(term, None)
                elif al_eq(ckind, sym("b1-direct")):
                    return cons(
                        xa_air_mk_term("br", [arg_op, t_ref, f_ref], xa_air_term_src(term), xa_air_term_attrs(term)),
                        True
                    )
                else:
                    si = xa_air_opt_l_scan_pred_selects(insts, 0, al_len(insts), {}, {}, arg_op)
                    want_non_nil_for_t = al_eq(ckind, sym("val-not-nil"))
                    if (si is None):
                        return cons(term, None)
                    elif (al_eq(si, sym("nil-val")) or al_eq(si, sym("non-nil-val"))):
                        target = (t_ref if al_eq(al_eq(si, sym("non-nil-val")), want_non_nil_for_t) else f_ref)
                        return cons(xa_air_mk_term("jump", [target], xa_air_term_src(term), xa_air_term_attrs(term)), True)
                    else:
                        flag_op = nth(0, si)
                        flag_to_t = al_eq(nth(1, si), want_non_nil_for_t)
                        return cons(
                            xa_air_mk_term(
                                "br",
                                [flag_op, (t_ref if al_truthy(flag_to_t) else f_ref), (f_ref if al_truthy(flag_to_t) else t_ref)],
                                xa_air_term_src(term),
                                xa_air_term_attrs(term)
                            ),
                            True
                        )

# Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
def xa_air_opt_l_thread_term(term, insts, pt_m, cbr_m):
    if (term is None):
        return cons(None, None)
    else:
        cr = xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m)
        t1 = head(cr)
        cchg = tail(cr)
        if (not (cchg is None)):
            return cr
        else:
            opstr = str(xa_air_term_op(t1))
            if ((al_len(pt_m) > 0) and
                (al_equal(opstr, "jump") or al_equal(opstr, "br") or al_equal(opstr, "switch"))):
                r = xa_air_opt_l_thread_ops(xa_air_term_args(t1), pt_m, None, None)
                if (tail(r) is None):
                    return cons(t1, None)
                else:
                    return cons(xa_air_mk_term(xa_air_term_op(t1), head(r), xa_air_term_src(t1), xa_air_term_attrs(t1)), True)
            else:
                return cons(t1, None)

# Threads passthrough block references embedded inside h.case instructions within a block.
def xa_air_opt_l_thread_insts(insts, i, n, pt_m, acc, chg):
    if ((i >= n) or al_num_eq(al_len(pt_m), 0)):
        if ((chg is None) or al_num_eq(al_len(pt_m), 0)):
            return cons(insts, None)
        else:
            return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        ir = (
            (
                lambda r:
                    (
                        cons(ins, None)
                        if (tail(r) is None)
                        else cons(
                            xa_air_mk_inst(
                                xa_air_inst_dsts(ins),
                                op,
                                head(r),
                                xa_air_inst_facts(ins),
                                xa_air_inst_src(ins),
                                xa_air_inst_attrs(ins)
                            ),
                            True
                        )
                    )
            )(xa_air_opt_l_thread_ops(xa_air_inst_args(ins), pt_m, None, None))
            if (al_equal(op, "h.case") or al_eq(op, sym("h.case")))
            else cons(ins, None)
        )
        return xa_air_opt_l_thread_insts(insts, al_wrap((i + 1)), n, pt_m, cons(head(ir), acc), (chg if al_truthy(chg) else tail(ir)))

# Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
def xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, scan_insts_p, acc, chg):
    if (b >= nb):
        return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        be = (tail(bd) if pairp(bd) else None)
        bf = (tail(be) if pairp(be) else None)
        ir = (
            xa_air_opt_l_thread_insts(insts, 0, al_len(insts), pt_m, None, None)
            if al_truthy(scan_insts_p)
            else cons(insts, None)
        )
        tr = xa_air_opt_l_thread_term((head(be) if pairp(be) else None), insts, pt_m, cbr_m)
        bchg = al_or(tail(ir), lambda: tail(tr))
        nblk = (
            blk
            if (bchg is None)
            else xa_air_mk_blk(
                (head(ba) if pairp(ba) else None),
                (head(bb) if pairp(bb) else None),
                (head(bc) if pairp(bc) else None),
                head(ir),
                head(tr),
                (head(bf) if pairp(bf) else None)
            )
        )
        return xa_air_opt_l_thread_blks_opt(blocks, al_wrap((b + 1)), nb, pt_m, cbr_m, scan_insts_p, cons(nblk, acc), (chg if al_truthy(chg) else bchg))

# Applies instruction and terminator jump threading across every block in a function.
def xa_air_opt_l_thread_blks(blocks, b, nb, pt_m, cbr_m, acc, chg):
    return xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, True, acc, chg)

# Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
def xa_air_opt_l_jump_thread_core_opt(blocks, scan_insts_p):
    nb = al_len(blocks)
    maps = xa_air_opt_l_pt_cbr_maps(blocks, nb)
    pt_m = head(maps)
    cbr_m = tail(maps)
    if (al_num_eq(al_len(pt_m), 0) and al_num_eq(al_len(cbr_m), 0)):
        return cons(blocks, None)
    else:
        return xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, cbr_m, scan_insts_p, None, None)

# Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
def xa_air_opt_l_jump_thread_core(blocks):
    return xa_air_opt_l_jump_thread_core_opt(blocks, True)

# Standalone AIR-L jump-threading pass on a function.
def xa_air_opt_l_jump_thread(fn):
    tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(fn))
    if (tail(tr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(tr))

# Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
def xa_air_opt_l_cfg_dce(fn):
    blocks0 = xa_air_fn_blocks(fn)
    blkidx0 = xa_air_fn_blkidx(fn)
    tr = xa_air_opt_l_jump_thread_core(blocks0)
    pr = xa_air_opt_prune_unreachable_core(head(tr), blkidx0)
    dr = xa_air_opt_dce_core(nth(0, pr), nth(1, pr))
    if (al_truthy(tail(tr)) or al_truthy(nth(2, pr)) or al_truthy(tail(dr))):
        return xa_air_opt_rebuild_fn(fn, head(dr))
    else:
        return fn

# Fast-path predicate for common pure/read-only AIR-H and AIR-L ops that never act as GVN memory/GC barriers
# when carrying no attribute overrides, dispatching by 1st and 3rd character to avoid xa-air-op-info scans.
def xa_air_opt_gvn_nonbarrier_fast_p(op):
    if (al_len(op) < 3):
        return None
    else:
        c0 = al_at(op, 0)
        c2 = al_at(op, 2)
        if al_num_eq(c0, 104):
            if al_num_eq(c2, 99):
                return (al_equal(op, "h.const") or (al_equal(op, "h.car") or al_equal(op, "h.cdr")))
            elif al_num_eq(c2, 101):
                return al_equal(op, "h.eq")
            elif al_num_eq(c2, 102):
                return (
                    al_equal(op, "h.fx.add") or
                    (
                        al_equal(op, "h.fx.sub") or
                        (
                            al_equal(op, "h.fx.mul") or
                            (
                                al_equal(op, "h.fx.and") or
                                (
                                    al_equal(op, "h.fx.or") or
                                    (
                                        al_equal(op, "h.fx.xor") or
                                        (
                                            al_equal(op, "h.fx.shl") or
                                            (
                                                al_equal(op, "h.fx.shr") or
                                                (
                                                    al_equal(op, "h.fx.eq") or
                                                    (
                                                        al_equal(op, "h.fx.lt") or
                                                        (al_equal(op, "h.fx.gt") or (al_equal(op, "h.fx.le") or al_equal(op, "h.fx.ge")))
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
            elif al_num_eq(c2, 105):
                return al_equal(op, "h.is")
            elif al_num_eq(c2, 110):
                return al_equal(op, "h.null?")
            elif al_num_eq(c2, 114):
                return al_equal(op, "h.refine")
            elif al_num_eq(c2, 115):
                return (al_equal(op, "h.str.len") or al_equal(op, "h.str.byte"))
            elif al_num_eq(c2, 118):
                return (al_equal(op, "h.vec.len") or al_equal(op, "h.vec.ref"))
            else:
                return None
        elif (not al_num_eq(c0, 108)):
            return None
        elif al_num_eq(c2, 97):
            return (al_equal(op, "l.add") or (al_equal(op, "l.and") or al_equal(op, "l.add.ovf")))
        elif al_num_eq(c2, 101):
            return al_equal(op, "l.eq")
        elif al_num_eq(c2, 102):
            return (
                al_equal(op, "l.fix.word") or
                (
                    al_equal(op, "l.fadd") or
                    (
                        al_equal(op, "l.fsub") or
                        (
                            al_equal(op, "l.fmul") or
                            (
                                al_equal(op, "l.fdiv") or
                                (al_equal(op, "l.fsqrt") or (al_equal(op, "l.fma") or al_equal(op, "l.fcmp")))
                            )
                        )
                    )
                )
            )
        elif al_num_eq(c2, 103):
            return (al_equal(op, "l.gt") or al_equal(op, "l.ge"))
        elif al_num_eq(c2, 108):
            return (
                al_equal(op, "l.load") or
                (
                    al_equal(op, "l.loadx") or
                    (al_equal(op, "l.load.imm") or (al_equal(op, "l.lt") or al_equal(op, "l.le")))
                )
            )
        elif al_num_eq(c2, 109):
            return (al_equal(op, "l.mul") or al_equal(op, "l.mul.ovf"))
        elif al_num_eq(c2, 110):
            return (al_equal(op, "l.ne") or (al_equal(op, "l.neg") or al_equal(op, "l.not")))
        elif al_num_eq(c2, 111):
            return al_equal(op, "l.or")
        elif al_num_eq(c2, 115):
            return (
                al_equal(op, "l.sub") or
                (
                    al_equal(op, "l.sub.ovf") or
                    (
                        al_equal(op, "l.shl") or
                        (
                            al_equal(op, "l.shr") or
                            (al_equal(op, "l.sar") or (al_equal(op, "l.select") or al_equal(op, "l.sext")))
                        )
                    )
                )
            )
        elif al_num_eq(c2, 116):
            return (al_equal(op, "l.tag") or al_equal(op, "l.tc.load"))
        elif al_num_eq(c2, 117):
            return (
                al_equal(op, "l.ult") or
                (al_equal(op, "l.ule") or (al_equal(op, "l.ugt") or al_equal(op, "l.uge")))
            )
        elif al_num_eq(c2, 118):
            return al_equal(op, "l.val.bits")
        elif al_num_eq(c2, 120):
            return al_equal(op, "l.xor")
        elif al_num_eq(c2, 122):
            return al_equal(op, "l.zext")
        else:
            return None

# Reuse is bounded by calls, allocation, mutation, synchronization and GC. In particular,
# raw l.val.bits (and raw loads from heap memory) must not be kept live across a safepoint.
def xa_air_opt_gvn_barrier_p(op, attrs):
    if ((attrs is None) and al_truthy(xa_air_opt_gvn_nonbarrier_fast_p(op))):
        return None
    else:
        info = xa_air_op_info(op)
        return (
            True
            if (info is None)
            else (
                True
                if (not al_num_eq((nth(4, info) & 158), 0))
                else (
                    True
                    if (not al_num_eq((nth(5, info) & 193), 0))
                    else (
                        True
                        if al_equal(op, "l.gc.check")
                        else (True if al_equal(op, "h.case") else xa_air_opt_gvn_special_attrs_p(attrs))
                    )
                )
            )
        )

# Explicit effects, reuse, or safepoints must not be discarded or crossed by GVN.
def xa_air_opt_gvn_special_attrs_p(attrs):
    if (not pairp(attrs)):
        return None
    elif al_truthy(xa_air_opt_gvn_special_key_p(head(attrs))):
        return True
    else:
        return xa_air_opt_gvn_special_attrs_p(tail(attrs))

# Tests one attribute entry (an atom, or a list headed by its key) against eff/effects/safepoint/reuse.
def xa_air_opt_gvn_special_key_p(it):
    k = str((head(it) if pairp(it) else it))
    return (
        al_equal(k, "eff") or
        (al_equal(k, "effects") or (al_equal(k, "safepoint") or al_equal(k, "reuse")))
    )

# Tests whether an attribute or fact list has an entry keyed `key` (an atom, or a list headed by it), matching
# xa-air-v-has-tag-p without printing list entries.
def xa_air_opt_tags_has_p(items, key):
    if (not pairp(items)):
        return None
    elif al_equal(str((head(head(items)) if pairp(head(items)) else head(items))), key):
        return True
    else:
        return xa_air_opt_tags_has_p(tail(items), key)

# True for AIR-H numeric comparison opcodes that are total, NaN-free, and trap-free when both operands carry fix facts.
def xa_air_opt_h_fix2_cmp_p(op):
    if ((al_len(op) < 4) or (not al_num_eq(al_at(op, 0), 104))):
        return None
    else:
        c2 = al_at(op, 2)
        if al_num_eq(c2, 108):
            return (al_equal(op, "h.lt") or al_equal(op, "h.le"))
        elif al_num_eq(c2, 103):
            return (al_equal(op, "h.gt") or al_equal(op, "h.ge"))
        elif al_num_eq(c2, 110):
            return al_equal(op, "h.num.eq")
        elif al_num_eq(c2, 102):
            return (
                al_equal(op, "h.fx.lt") or
                (
                    al_equal(op, "h.fx.le") or
                    (al_equal(op, "h.fx.gt") or (al_equal(op, "h.fx.ge") or al_equal(op, "h.fx.eq")))
                )
            )
        else:
            return None

# Scans `attrs` once to confirm both `(k0 "fix")` and `(k1 "fix")` are present (`bits`: 1=k0, 2=k1).
def xa_air_opt_h_both_fix_attrs_loop(attrs, bits):
    if al_num_eq(bits, 3):
        return True
    elif (not pairp(attrs)):
        return None
    else:
        it = head(attrs)
        if (pairp(it) and pairp(tail(it)) and al_equal(nth(1, it), "fix")):
            k = (head(it) if stringp(head(it)) else str(head(it)))
            if al_equal(k, "k0"):
                return xa_air_opt_h_both_fix_attrs_loop(tail(attrs), (bits | 1))
            elif al_equal(k, "k1"):
                return xa_air_opt_h_both_fix_attrs_loop(tail(attrs), (bits | 2))
            else:
                return xa_air_opt_h_both_fix_attrs_loop(tail(attrs), bits)
        else:
            return xa_air_opt_h_both_fix_attrs_loop(tail(attrs), bits)

# True when `attrs` carries both `(k0 "fix")` and `(k1 "fix")` from AIR-H fact narrowing.
def xa_air_opt_h_both_fix_attrs_p(attrs):
    return (xa_air_opt_h_both_fix_attrs_loop(attrs, 0) if pairp(attrs) else None)

# Returns the logical complement predicate key for proven-fixnum AIR-H comparisons (`lt <-> ge`, `le <-> gt`), else nil.
def xa_air_opt_gvn_neg_key(key):
    if ((not stringp(key)) or
        (al_len(key) < 11) or
        (not al_num_eq(al_at(key, 0), 104)) or
        (not al_num_eq(al_at(key, 2), 102))):
        return None
    else:
        p = al_sub(key, 0, 11)
        if al_equal(p, "h.fxcmp.lt:"):
            return ("h.fxcmp.ge:" + al_sub(key, 11, al_len(key)))
        elif al_equal(p, "h.fxcmp.ge:"):
            return ("h.fxcmp.lt:" + al_sub(key, 11, al_len(key)))
        elif al_equal(p, "h.fxcmp.le:"):
            return ("h.fxcmp.gt:" + al_sub(key, 11, al_len(key)))
        elif al_equal(p, "h.fxcmp.gt:"):
            return ("h.fxcmp.le:" + al_sub(key, 11, al_len(key)))
        else:
            return None

# Selects only single-result expressions whose reuse never creates an effect or hoists a trap,
# dispatching by prefix character to avoid scanning all op names on every instruction.
def xa_air_opt_gvn_op_p(op, hi):
    if (al_len(op) < 3):
        return None
    else:
        c0 = al_at(op, 0)
        c2 = al_at(op, 2)
        if al_truthy(hi):
            return (
                ((al_equal(op, "h.car") or al_equal(op, "h.cdr")) if al_num_eq(c2, 99) else ((
                    al_equal(op, "h.fx.lt") or
                    (
                        al_equal(op, "h.fx.le") or
                        (al_equal(op, "h.fx.gt") or (al_equal(op, "h.fx.ge") or al_equal(op, "h.fx.eq")))
                    )
                ) if al_num_eq(c2, 102) else ((al_equal(op, "h.gt") or al_equal(op, "h.ge")) if al_num_eq(c2, 103) else (al_equal(op, "h.is") if al_num_eq(c2, 105) else ((al_equal(op, "h.lt") or al_equal(op, "h.le")) if al_num_eq(c2, 108) else ((al_equal(op, "h.null?") or al_equal(op, "h.num.eq")) if al_num_eq(c2, 110) else ((al_equal(op, "h.str.len") or al_equal(op, "h.str.byte")) if al_num_eq(c2, 115) else (al_equal(op, "h.vec.len") if al_num_eq(c2, 118) else None))))))))
                if al_num_eq(c0, 104)
                else None
            )
        else:
            return (
                (al_equal(op, "l.and") if al_num_eq(c2, 97) else (al_equal(op, "l.eq") if al_num_eq(c2, 101) else (al_equal(op, "l.fix.word") if al_num_eq(c2, 102) else ((al_equal(op, "l.load.imm") or al_equal(op, "l.load")) if al_num_eq(c2, 108) else (al_equal(op, "l.ne") if al_num_eq(c2, 110) else (al_equal(op, "l.ult") if al_num_eq(c2, 117) else (al_equal(op, "l.val.bits") if al_num_eq(c2, 118) else None)))))))
                if al_num_eq(c0, 108)
                else None
            )

# Keys a proven-fixnum AIR-H comparison under canonical `h.fxcmp.<op>:` prefixes.
def xa_air_opt_gvn_fxcmp_key(op, a, b):
    atag = xa_air_v_op_tag(a)
    btag = xa_air_v_op_tag(b)
    ck = ("h.fxcmp.lt" if (al_equal(op, "h.lt") or al_equal(op, "h.fx.lt")) else ("h.fxcmp.ge" if (al_equal(op, "h.ge") or al_equal(op, "h.fx.ge")) else ("h.fxcmp.le" if (al_equal(op, "h.le") or al_equal(op, "h.fx.le")) else ("h.fxcmp.gt" if (al_equal(op, "h.gt") or al_equal(op, "h.fx.gt")) else ("h.fxcmp.eq" if (al_equal(op, "h.num.eq") or al_equal(op, "h.fx.eq")) else None)))))
    if (ck is None):
        return None
    elif (al_eq(atag, sym("var")) and al_eq(btag, sym("var"))):
        an = xa_air_v_op_arg1(a)
        return (ck + ":v" + str(al_len(an)) + ":" + an + xa_air_v_op_arg1(b))
    elif (al_eq(atag, sym("var")) and al_eq(btag, sym("imm-i"))):
        return (ck + ":vi:" + xa_air_v_op_arg1(a) + ":" + str(xa_air_v_op_arg1(b)))
    elif (al_eq(atag, sym("imm-i")) and al_eq(btag, sym("var"))):
        return (ck + ":iv:" + str(xa_air_v_op_arg1(a)) + ":" + xa_air_v_op_arg1(b))
    else:
        return None

# Keys equality-to-immediate and unsigned bounds tests, preserving the direction of l.ult.
def xa_air_opt_gvn_test_key(op, a, b):
    if (al_eq(xa_air_v_op_tag(a), sym("var")) and al_eq(xa_air_v_op_tag(b), sym("imm-i"))):
        return (op + ":i" + str(xa_air_v_op_arg1(b)) + ":" + xa_air_v_op_arg1(a))
    elif ((not al_equal(op, "l.ult")) and
        al_eq(xa_air_v_op_tag(b), sym("var")) and
        al_eq(xa_air_v_op_tag(a), sym("imm-i"))):
        return (op + ":i" + str(xa_air_v_op_arg1(a)) + ":" + xa_air_v_op_arg1(b))
    elif (al_eq(xa_air_v_op_tag(a), sym("var")) and al_eq(xa_air_v_op_tag(b), sym("var"))):
        an = xa_air_v_op_arg1(a)
        return (op + ":v" + str(al_len(an)) + ":" + an + xa_air_v_op_arg1(b))
    else:
        return None

# Keys an eligible expression; length-prefix the arbitrary part of a two-name key.
def xa_air_opt_gvn_key(op, args, attrs, hi, valtbl):
    a = head(args)
    b = head(tail(args))
    atag = xa_air_v_op_tag(a)
    btag = xa_air_v_op_tag(b)
    if (pairp(args) and (tail(args) is None) and al_eq(atag, sym("var"))):
        return (op + ":" + xa_air_v_op_arg1(a))
    elif (al_truthy(hi) and
        al_equal(op, "h.is") and
        al_eq(atag, sym("imm-kind")) and
        al_eq(btag, sym("var"))):
        return (op + ":" + xa_air_v_op_arg1(a) + ":" + xa_air_v_op_arg1(b))
    elif (al_truthy(hi) and
        al_equal(op, "h.str.byte") and
        al_eq(atag, sym("var")) and
        (al_eq(btag, sym("var")) or al_eq(btag, sym("imm-i")))):
        an = xa_air_v_op_arg1(a)
        if al_eq(btag, sym("var")):
            return ("h.str.byte:v" + str(al_len(an)) + ":" + an + xa_air_v_op_arg1(b))
        else:
            return ("h.str.byte:i" + str(xa_air_v_op_arg1(b)) + ":" + an)
    elif (al_truthy(hi) and
        al_truthy(xa_air_opt_h_fix2_cmp_p(op)) and
        al_truthy(xa_air_opt_h_both_fix_attrs_p(attrs))):
        return xa_air_opt_gvn_fxcmp_key(op, a, b)
    elif ((not al_truthy(hi)) and
        al_equal(op, "l.and") and
        al_eq(atag, sym("var")) and
        al_eq(btag, sym("imm-i"))):
        k = xa_air_v_op_arg1(b)
        if al_equal(k, 7):
            return ("l.and:7:" + xa_air_v_op_arg1(a))
        elif al_equal(k, 248):
            return ("l.and:248:" + xa_air_v_op_arg1(a))
        else:
            return None
    elif ((not al_truthy(hi)) and
        (al_equal(op, "l.eq") or al_equal(op, "l.ne") or al_equal(op, "l.ult"))):
        return xa_air_opt_gvn_test_key(op, a, b)
    elif ((not al_truthy(hi)) and
        (al_equal(op, "l.load.imm") or al_equal(op, "l.load")) and
        al_eq(atag, sym("imm-type")) and
        (al_eq(btag, sym("var")) or al_eq(btag, sym("imm-data"))) and
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) and
        (al_equal(op, "l.load.imm") or
            al_eq(btag, sym("imm-data")) or
            al_truthy(xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(b), valtbl), "val")) or
            al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(b), valtbl), "immutable")))):
        ty = xa_air_v_op_arg1(a)
        return (op + (":var:" if al_eq(btag, sym("var")) else ":data:") + str(xa_air_v_op_arg1(nth(2, args))) + ":" + (ty if stringp(ty) else format_sexp(ty)) + ":" + xa_air_v_op_arg1(b))
    else:
        return None

# Scans for at least two potentially reusable expressions before building predecessor maps.
def xa_air_opt_gvn_cands_insts(insts, i, n, seen, hi):
    if ((i >= n) or (seen >= 2)):
        return seen
    else:
        op0 = xa_air_inst_op(al_vec_ref(insts, i))
        op = (op0 if stringp(op0) else str(op0))
        return xa_air_opt_gvn_cands_insts(insts, al_wrap((i + 1)), n, (al_wrap((seen + 1)) if al_truthy(xa_air_opt_gvn_op_p(op, hi)) else seen), hi)

# Avoids a dataflow pass on functions too small to have a redundant expression.
def xa_air_opt_gvn_cands_blks_p(blocks, b, nb, seen, hi):
    if (seen >= 2):
        return True
    elif (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        nseen = xa_air_opt_gvn_cands_insts(insts, 0, al_len(insts), seen, hi)
        return xa_air_opt_gvn_cands_blks_p(blocks, al_wrap((b + 1)), nb, nseen, hi)

# Source blocks are visited once, with all of a source's edges processed together. A duplicate can only be
# the head of the predecessor list. Do not scan the accumulated fan-in of shared traps and switch targets.
# local
def xa_air_opt_gvn_pred_add(s, b: int, m):
    prev = m.get(s)
    if al_eq(prev, sym("handler")):
        return m
    elif (pairp(prev) and al_num_eq(head(prev), b)):
        return m
    else:
        return map_put(m, s, cons(b, prev))

# Records a source block's blk-ref and sw-arm targets during the single RPO visit to that source.
# local
def xa_air_opt_l_spred_args(args, b: int, blkidx, spred_m):
    if (args is None):
        return spred_m
    else:
        a = head(args)
        tag = (head(a) if pairp(a) else None)
        s = (blkidx.get(nth(1, a)) if al_eq(tag, sym("blk-ref")) else ((
            lambda bref:
                (blkidx.get(nth(1, bref)) if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))) else None)
        )(nth(2, a)) if al_eq(tag, sym("sw-arm")) else None))
        return xa_air_opt_l_spred_args(tail(args), b, blkidx, (spred_m if (s is None) else xa_air_opt_gvn_pred_add(s, b, spred_m)))

# Marks body-level transfers because they do not execute the source block's normal exit.
def xa_air_opt_gvn_abnormal_args(args, blkidx, preds):
    if (args is None):
        return preds
    else:
        a = head(args)
        ref = (nth(2, a) if al_eq(xa_air_v_op_tag(a), sym("sw-arm")) else a)
        s = (blkidx.get(nth(1, ref)) if al_eq(xa_air_v_op_tag(ref), sym("blk-ref")) else None)
        return xa_air_opt_gvn_abnormal_args(tail(args), blkidx, (preds if (s is None) else map_put(preds, s, sym("handler"))))

# Marks handler targets so they cannot inherit a source block's normal-exit state.
# h.case is a body-level dispatch outside the optimizer's normal RPO model; skip GVN for that function.
def xa_air_opt_gvn_body_preds(insts, i, n, blkidx, preds):
    if (i >= n):
        return preds
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        if (al_equal(op, "h.case") or al_eq(op, sym("h.case"))):
            return None
        elif (al_equal(op, "h.catch.enter") or al_eq(op, sym("h.catch.enter"))):
            return xa_air_opt_gvn_body_preds(insts, al_wrap((i + 1)), n, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, preds))
        else:
            return xa_air_opt_gvn_body_preds(insts, al_wrap((i + 1)), n, blkidx, preds)

# Builds predecessor lists from reachable blocks, rejecting unmodelled transfers in the same scan.
def xa_air_opt_gvn_preds(rpo, blocks, blkidx, preds):
    if ((preds is None) or (rpo is None)):
        return preds
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        p1 = (preds if (term is None) else xa_air_opt_l_spred_args(xa_air_term_args(term), b, blkidx, preds))
        insts = xa_air_blk_insts(blk)
        return xa_air_opt_gvn_preds(tail(rpo), blocks, blkidx, xa_air_opt_gvn_body_preds(insts, 0, al_len(insts), blkidx, p1))

# Records a value and its guaranteed facts so reuse cannot discard a stronger SSA fact.
def xa_air_opt_gvn_def(dst, facts):
    return [xa_air_v_dst_name(dst), xa_air_v_dst_type(dst), facts]

# Copies an unchanged prefix into a reverse accumulator once GVN first edits a block.
def xa_air_opt_gvn_prefix(insts, i, end, acc):
    if (i >= end):
        return acc
    else:
        return xa_air_opt_gvn_prefix(insts, al_wrap((i + 1)), end, cons(al_vec_ref(insts, i), acc))

# Reuses an available definition or materializes a predicate whose outcome is known on this path.
# local
def xa_air_opt_gvn_insts(insts: list[Any], i: int, n: int, av, subst, tests, acc, chg, hi, valtbl):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), av, subst, tests, chg]
    else:
        orig = al_vec_ref(insts, i)
        ins = (orig if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_inst(orig, subst))
        ia = (tail(ins) if pairp(ins) else None)
        dsts0 = (head(ia) if pairp(ia) else None)
        ib = (tail(ia) if pairp(ia) else None)
        op0 = (head(ib) if pairp(ib) else None)
        ic = (tail(ib) if pairp(ib) else None)
        iargs = (head(ic) if pairp(ic) else None)
        id = (tail(ic) if pairp(ic) else None)
        ie = (tail(id) if pairp(id) else None)
        op = (op0 if stringp(op0) else str(op0))
        eligible = xa_air_opt_gvn_op_p(op, hi)
        dsts = (dsts0 if al_truthy(eligible) else None)
        one = (pairp(dsts) and al_bool((tail(dsts) is None)))
        facts = (head(id) if (al_truthy(one) and pairp(id)) else None)
        av_m = av[0]
        av_nonempty = al_bool((al_len(av_m) > 0))
        attrs = (
            (lambda ig: (head(ig) if pairp(ig) else None))((tail(ie) if pairp(ie) else None))
            if (al_truthy(one) or al_truthy(av_nonempty))
            else None
        )
        key = (
            xa_air_opt_gvn_key(op, iargs, attrs, hi, valtbl)
            if (al_truthy(one) and
                ((facts is None) or
                    (not (al_truthy(xa_air_opt_tags_has_p(facts, "unique")) or
                        al_truthy(xa_air_opt_tags_has_p(facts, "young"))))) and
                (not al_truthy(xa_air_opt_gvn_special_attrs_p(attrs))))
            else None
        )
        sub_chg = (chg if al_truthy(chg) else al_bool((not al_eq(orig, ins))))
        if (key is None):
            next = (
                xa_air_opt_pmap_empty()
                if (al_truthy(av_nonempty) and al_truthy(xa_air_opt_gvn_barrier_p(op, attrs)))
                else av
            )
            nacc = (cons(ins, acc) if al_truthy(chg) else (cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) if al_truthy(sub_chg) else None))
            return xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, next, subst, tests, nacc, sub_chg, hi, valtbl)
        else:
            dst = head(dsts)
            name = xa_air_v_dst_name(dst)
            hit = (av_m.get(key) if al_truthy(av_nonempty) else None)
            pred = (
                (
                    True
                    if al_equal(op, "h.is")
                    else (True if al_equal(op, "h.null?") else xa_air_opt_h_fix2_cmp_p(op))
                )
                if al_truthy(hi)
                else (al_equal(op, "l.eq") or (al_equal(op, "l.ne") or al_equal(op, "l.ult")))
            )
            known = (nth(3, av_m.get(("?" + key))) if (al_truthy(pred) and al_truthy(av_nonempty)) else None)
            if (not (known is None)):
                src = (head(ie) if pairp(ie) else None)
                truth = al_eq(known, sym("true"))
                prefix = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
                return xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, av, subst, map_put(tests, name, known), cons(
                    (
                        xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth)
                        if al_truthy(hi)
                        else xa_air_opt_l_b1_fold_inst(dsts, src, attrs, truth)
                    ),
                    prefix
                ), True, hi, valtbl)
            elif (pairp(hit) and
                al_truthy(xa_air_type_eq_p(xa_air_v_dst_type(dst), nth(1, hit))) and
                ((facts is None) or al_equal(facts, nth(2, hit)))):
                return xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, av, map_put(subst, name, [sym("var"), head(hit)]), tests, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True, hi, valtbl)
            else:
                nacc = (cons(ins, acc) if al_truthy(chg) else (cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) if al_truthy(sub_chg) else None))
                return xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, (xa_air_opt_pmap_add(av, key, xa_air_opt_gvn_def(dst, facts)) if (hit is None) else av), subst, (map_put(tests, name, key) if al_truthy(pred) else tests), nacc, sub_chg, hi, valtbl)

# Applies branch outcome (and logical complement for proven-fixnum AIR-H comparisons) on just the corresponding edge.
def xa_air_opt_gvn_in_edge(state, bname):
    av = head(state)
    br = tail(state)
    if (br is None):
        return av
    else:
        key = nth(0, br)
        truth = (sym("true") if al_equal(bname, nth(1, br)) else (sym("false") if al_equal(bname, nth(2, br)) else None))
        if (truth is None):
            return av
        else:
            def_ = av[0].get(key)
            av1 = xa_air_opt_pmap_put(av, ("?" + key), [head(def_), nth(1, def_), nth(2, def_), truth])
            nkey = xa_air_opt_gvn_neg_key(key)
            if (nkey is None):
                return av1
            else:
                ndef = av[0].get(nkey)
                origin = (def_ if (ndef is None) else ndef)
                return xa_air_opt_pmap_put(av1, ("?" + nkey), [
                    head(origin),
                    nth(1, origin),
                    nth(2, origin),
                    (sym("false") if al_eq(truth, sym("true")) else sym("true"))
                ])

# Intersects available definitions at a CFG join. An unvisited predecessor (including a backedge)
# supplies no facts. Equality of the defining SSA name ensures every retained value dominates.
def xa_air_opt_gvn_in_rest(preds, exit_m, bname, av):
    if ((preds is None) or al_num_eq(al_len(av[0]), 0)):
        return av
    else:
        state = exit_m.get(head(preds))
        if (state is None):
            return xa_air_opt_pmap_empty()
        else:
            return xa_air_opt_gvn_in_rest(tail(preds), exit_m, bname, xa_air_opt_pmap_inter(av, xa_air_opt_gvn_in_edge(state, bname)))

# Starts handler or loop-entry paths without facts not proven on each incoming edge.
def xa_air_opt_gvn_in(preds, exit_m, bname):
    if (not pairp(preds)):
        return xa_air_opt_pmap_empty()
    else:
        state = exit_m.get(head(preds))
        if (state is None):
            return xa_air_opt_pmap_empty()
        else:
            av0 = xa_air_opt_gvn_in_edge(state, bname)
            if (tail(preds) is None):
                return av0
            else:
                return xa_air_opt_gvn_in_rest(tail(preds), exit_m, bname, av0)

# Describes a branch only if its defining test is still available after walking the block.
def xa_air_opt_gvn_branch(term, av, tests):
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br") and (al_len(av[0]) > 0)):
        args = xa_air_term_args(term)
        c = head(args)
        name = (xa_air_v_op_arg1(c) if al_eq(xa_air_v_op_tag(c), sym("var")) else None)
        key = (None if (name is None) else tests.get(name))
        tn = xa_air_v_op_arg1(nth(1, args))
        fn = xa_air_v_op_arg1(nth(2, args))
        if (stringp(key) and (not al_equal(tn, fn)) and al_equal(head(av[0].get(key)), name)):
            return [key, tn, fn]
        else:
            return None
    else:
        return None

# Folds a branch using its known predicate or collapses two identical edges.
def xa_air_opt_gvn_term(term, av, tests):
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br")):
        args = xa_air_term_args(term)
        c = head(args)
        name = (xa_air_v_op_arg1(c) if al_eq(xa_air_v_op_tag(c), sym("var")) else None)
        key = (None if (name is None) else tests.get(name))
        av_m = av[0]
        edge = (av_m.get(("?" + key)) if (stringp(key) and (al_len(av_m) > 0)) else None)
        truth = ((nth(3, edge) if al_equal(name, head(edge)) else None) if stringp(key) else key)
        a = nth(1, args)
        b = nth(2, args)
        if (al_eq(truth, sym("true")) or al_equal(a, b)):
            return xa_air_mk_term("jump", [a], xa_air_term_src(term), xa_air_term_attrs(term))
        elif al_eq(truth, sym("false")):
            return xa_air_mk_term("jump", [b], xa_air_term_src(term), xa_air_term_attrs(term))
        else:
            return term
    else:
        return term

# True when a terminator names no successor block (`ret`, `trap`, tail calls): its block's exit state is never read.
def xa_air_opt_gvn_no_succ_p(term):
    return (True if (term is None) else xa_air_opt_gvn_no_blkref_p(xa_air_term_args(term)))

# True when no operand is a `blk-ref` or `sw-arm` CFG edge.
def xa_air_opt_gvn_no_blkref_p(args):
    if (args is None):
        return True
    elif (pairp(head(args)) and
        (al_eq(head(head(args)), sym("blk-ref")) or al_eq(head(head(args)), sym("sw-arm")))):
        return None
    else:
        return xa_air_opt_gvn_no_blkref_p(tail(args))

# Visits reachable blocks in RPO, keeping separate availability, copy, and predicate tables. An instruction-free
# terminal (a shared trap or bare `ret`) cannot introduce a normal or exceptional successor. Rewrite any operands but
# skip its potentially quadratic predecessor intersection, instruction walk, and unused exit-state insertion.
# local
def xa_air_opt_gvn_rpo_opt(rpo, blocks: list[Any], pred_m, exit_m, subst, tests, edits, cfg_chg, hi, valtbl, has_hnd):
    if (rpo is None):
        return [subst, edits, cfg_chg, exit_m, tests]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bname = (head(bb) if pairp(bb) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bparams = (head(bc) if pairp(bc) else None)
        bd = (tail(bc) if pairp(bc) else None)
        insts = (head(bd) if pairp(bd) else None)
        ni = al_len(insts)
        be = (tail(bd) if pairp(bd) else None)
        term0 = (head(be) if pairp(be) else None)
        bf = (tail(be) if pairp(be) else None)
        battrs = (head(bf) if pairp(bf) else None)
        if (al_num_eq(ni, 0) and al_truthy(xa_air_opt_gvn_no_succ_p(term0))):
            nt = (term0 if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_term(term0, subst))
            ne = (
                edits
                if al_eq(nt, term0)
                else map_put(edits, b, xa_air_mk_blk(b, bname, bparams, insts, nt, battrs))
            )
            return xa_air_opt_gvn_rpo_opt(tail(rpo), blocks, pred_m, exit_m, subst, tests, ne, cfg_chg, hi, valtbl, has_hnd)
        else:
            preds = (
                None
                if (al_num_eq(b, 0) or
                    (al_truthy(has_hnd) and al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))))
                else pred_m.get(b)
            )
            in_ = xa_air_opt_gvn_in(preds, exit_m, bname)
            ir = xa_air_opt_gvn_insts(insts, 0, ni, in_, subst, tests, None, None, hi, valtbl)
            av = nth(1, ir)
            nsubst = nth(2, ir)
            ntests = nth(3, ir)
            term = (term0 if al_num_eq(al_len(nsubst), 0) else xa_air_opt_subst_term(term0, nsubst))
            nterm = xa_air_opt_gvn_term(term, av, ntests)
            nedits = (
                map_put(edits, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
                if (al_truthy(head(tail(tail(tail(tail(ir)))))) or (not al_eq(nterm, term0)))
                else edits
            )
            br = xa_air_opt_gvn_branch(nterm, av, ntests)
            return xa_air_opt_gvn_rpo_opt(tail(rpo), blocks, pred_m, map_put(exit_m, b, cons(av, br)), nsubst, ntests, nedits, (cfg_chg if al_truthy(cfg_chg) else al_bool((not al_eq(nterm, term)))), hi, valtbl, has_hnd)

# Compatibility wrapper running GVN RPO walk with handler checks enabled.
def xa_air_opt_gvn_rpo(rpo, blocks, pred_m, exit_m, subst, tests, edits, cfg_chg, hi, valtbl):
    return xa_air_opt_gvn_rpo_opt(rpo, blocks, pred_m, exit_m, subst, tests, edits, cfg_chg, hi, valtbl, True)

# Builds predecessor lists from reachable blocks, skipping instruction scans when no handler/h.case is possible.
def xa_air_opt_gvn_preds_opt(rpo, blocks, blkidx, preds, scan_insts_p):
    if ((preds is None) or (rpo is None)):
        return preds
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        ba = (tail(blk) if pairp(blk) else None)
        bb = (tail(ba) if pairp(ba) else None)
        bc = (tail(bb) if pairp(bb) else None)
        bd = (tail(bc) if pairp(bc) else None)
        be = (tail(bd) if pairp(bd) else None)
        term = (head(be) if pairp(be) else None)
        p1 = (preds if (term is None) else xa_air_opt_l_spred_args(xa_air_term_args(term), b, blkidx, preds))
        p2 = (
            (
                lambda insts:
                    xa_air_opt_gvn_body_preds(insts, 0, al_len(insts), blkidx, p1)
            )((head(bd) if pairp(bd) else None))
            if al_truthy(scan_insts_p)
            else p1
        )
        return xa_air_opt_gvn_preds_opt(tail(rpo), blocks, blkidx, p2, scan_insts_p)

# Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p; returns (blocks changed
# cfg-changed rpo-pair aux), preserving any RPO rebuilt here when edges did not change. aux is the
# (exit-m tests pred-m rpo-pair cfg-changed) dataflow state for the jump threader whenever the RPO walk ran, else nil.
def xa_air_opt_gvn_opt_aux(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p):
    nb = al_len(blocks)
    if (not al_truthy(xa_air_opt_gvn_cands_blks_p(blocks, 0, nb, 0, hi))):
        return [blocks, None, None, rr_opt, None]
    else:
        rr_in = (xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) if (rr_opt is None) else rr_opt)
        rpo = head(rr_in)
        pred_m = xa_air_opt_gvn_preds_opt(rpo, blocks, blkidx, {}, (hi if al_truthy(hi) else (has_hnd if al_truthy(has_hnd) else scan_body_p)))
        if (pred_m is None):
            return [blocks, None, None, rr_in, None]
        else:
            rr = xa_air_opt_gvn_rpo_opt(rpo, blocks, pred_m, {}, {}, {}, {}, None, hi, valtbl, has_hnd)
            subst = nth(0, rr)
            edits = nth(1, rr)
            aux = [nth(3, rr), nth(4, rr), pred_m, rr_in, nth(2, rr)]
            if al_num_eq(al_len(edits), 0):
                return [blocks, None, None, rr_in, aux]
            else:
                merged = xa_air_opt_h_merge_blks(blocks, 0, nb, edits, None)
                all_vis = al_bool(al_num_eq(xa_list_len(rpo), nb))
                cfg_chg = nth(2, rr)
                return [
                    (
                        merged
                        if (al_num_eq(al_len(subst), 0) or al_truthy(all_vis))
                        else xa_air_opt_apply_subst_blks(merged, 0, nb, subst, None)
                    ),
                    True,
                    cfg_chg,
                    (None if al_truthy(cfg_chg) else rr_in),
                    aux
                ]

# Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p;
# returns (blocks changed cfg-changed rpo-pair) preserving any RPO rebuilt here when edges did not change.
def xa_air_opt_gvn_opt(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p):
    r = xa_air_opt_gvn_opt_aux(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p)
    return [nth(0, r), nth(1, r), nth(2, r), nth(3, r)]

# Jump threading over GVN facts (AIR-H and AIR-L)
# A join instruction can be bypassed only when it is pure: no effects, no op flags, not protected, no explicit effects.
def xa_air_opt_jt_pure_insts_p(insts, i, n):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        attrs = xa_air_inst_attrs(ins)
        info = xa_air_op_info(op)
        if ((not (info is None)) and
            ((al_num_eq(nth(4, info), 0) and al_num_eq(nth(5, info), 0)) or
                (al_truthy(xa_air_opt_h_fix2_cmp_p(op)) and al_truthy(xa_air_opt_h_both_fix_attrs_p(attrs)))) and
            (not al_truthy(xa_air_opt_protected_op_p(op))) and
            (not al_truthy(xa_air_opt_gvn_special_attrs_p(attrs)))):
            return xa_air_opt_jt_pure_insts_p(insts, al_wrap((i + 1)), n)
        else:
            return None

# Returns (cond-name t-ref f-ref) when a block is a bypassable two-way join: not a handler or a loop header, at most
# `lim` pure instructions, and a `br` on a var between two distinct blk-refs that are not the block itself.
def xa_air_opt_jt_cand(blk, lim: int):
    term = xa_air_blk_term(blk)
    insts = xa_air_blk_insts(blk)
    battrs = xa_air_blk_attrs(blk)
    bname = xa_air_blk_name(blk)
    if ((not (term is None)) and
        al_equal(str(xa_air_term_op(term)), "br") and
        (al_len(insts) <= lim) and
        (not al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))) and
        (not al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header")))):
        targs = xa_air_term_args(term)
        c = nth(0, targs)
        tr = nth(1, targs)
        fr = nth(2, targs)
        if (al_eq(xa_air_v_op_tag(c), sym("var")) and
            al_eq(xa_air_v_op_tag(tr), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(fr), sym("blk-ref")) and
            (not al_equal(xa_air_v_op_arg1(tr), xa_air_v_op_arg1(fr))) and
            (not al_equal(xa_air_v_op_arg1(tr), bname)) and
            (not al_equal(xa_air_v_op_arg1(fr), bname)) and
            al_truthy(xa_air_opt_jt_pure_insts_p(insts, 0, al_len(insts)))):
            return [xa_air_v_op_arg1(c), tr, fr]
        else:
            return None
    else:
        return None

# Lists non-entry candidate joins: up to eight instructions at AIR-H, or no params or instructions at AIR-L.
# Reject CFG backedges even without a loop-header attr: incoming args and GVN facts can refer to a prior
# execution of the join, but the edge evaluator keys both executions by the same SSA names.
def xa_air_opt_jt_find_cands(blocks, b, nb, pred_m, rpo_num, hi, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        lim = (8 if al_truthy(hi) else 0)
        ps = (
            pred_m.get(b)
            if ((b > 0) and
                (al_len(xa_air_blk_insts(blk)) <= lim) and
                (al_truthy(hi) or (xa_air_blk_params(blk) is None)))
            else None
        )
        cand = (
            xa_air_opt_jt_cand(blk, lim)
            if (pairp(ps) and
                pairp(tail(ps)) and
                (not al_truthy(xa_air_opt_h_has_backedge_p(ps, xa_air_opt_rn_get(rpo_num, b), rpo_num))))
            else None
        )
        return xa_air_opt_jt_find_cands(blocks, al_wrap((b + 1)), nb, pred_m, rpo_num, hi, (acc if (cand is None) else cons(cons(b, cand), acc)))

# Low three bits (the tag) of an integer word, BigInt-safe so an out-of-range constant can never reach `fxand`.
def xa_air_opt_jt_low3(n):
    if al_truthy(xa_air_l_fixnum_fits(n)):
        return (n & 7)
    else:
        r = (n % 8)
        if (r < 0):
            return (r + 8)
        else:
            return r

# Value info used by threading evaluation: ('b . n) exact word bits (always fixnum-sized), ('t . k) known low-3-bit
# tag, or nil. Reads an immediate as a raw i64 (`raw`, AIR-L ops) or as a tagged fixnum (AIR-H ops and h.const);
# a fixnum outside +-2^57 has a tagged word beyond the fixnum range, so it yields only its tag 0.
def xa_air_opt_jt_imm_info(o, raw):
    tg = xa_air_v_op_tag(o)
    if al_eq(tg, sym("imm-i")):
        n = xa_air_v_op_arg1(o)
        if (not (numberp(n) and (not f64p(n)) and al_truthy(xa_air_l_fixnum_fits(n)))):
            return None
        elif al_truthy(raw):
            return cons(sym("b"), n)
        elif ((n >= -144115188075855872) and (n <= 144115188075855871)):
            return cons(sym("b"), (n * 8))
        else:
            return cons(True, 0)
    elif al_eq(tg, sym("imm-nil")):
        return cons(sym("b"), 7)
    elif (al_eq(tg, sym("imm-t")) or al_eq(tg, sym("imm-sym"))):
        return xa_air_opt_jt_facts_info([["kind", "symbol"]])
    else:
        return None

# Derives value info from a fact list (fix, tag or kind facts); a tag-7 value is exactly nil.
def xa_air_opt_jt_facts_info(flist):
    tg = xa_air_opt_h_facts_known_tag(flist)
    if al_num_eq(tg, 7):
        return cons(sym("b"), 7)
    elif (tg >= 0):
        return cons(True, tg)
    else:
        return None

# Value info proven by a val-producing definition: constants, pointer tagging, fixnum words, or its facts.
def xa_air_opt_jt_def_info(ins):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "h.const") and pairp(args)):
        ci = xa_air_opt_jt_imm_info(head(args), None)
        if (ci is None):
            return xa_air_opt_jt_facts_info(xa_air_inst_facts(ins))
        else:
            return ci
    elif (al_equal(op, "l.tag") and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
        tg = xa_air_v_op_arg1(nth(1, args))
        if (not (numberp(tg) and (tg >= 0) and (tg <= 6))):
            return None
        else:
            return cons(True, tg)
    elif al_equal(op, "l.fix.word"):
        return cons(True, 0)
    else:
        return xa_air_opt_jt_facts_info(xa_air_inst_facts(ins))

# Records value info for val block parameters carrying fix/tag/kind facts.
def xa_air_opt_jt_param_info(params, cst):
    if (params is None):
        return cst
    else:
        p = head(params)
        inf = (
            xa_air_opt_jt_facts_info(xa_air_v_param_facts(p))
            if al_equal(str(xa_air_v_param_type(p)), "val")
            else None
        )
        return xa_air_opt_jt_param_info(tail(params), (cst if (inf is None) else map_put(cst, xa_air_v_param_name(p), inf)))

# Records value info for every single-destination val definition in a block's instructions.
def xa_air_opt_jt_inst_info(insts, i, n, cst):
    if (i >= n):
        return cst
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        inf = (
            xa_air_opt_jt_def_info(ins)
            if (pairp(dsts) and (tail(dsts) is None) and al_equal(str(xa_air_v_dst_type(head(dsts))), "val"))
            else None
        )
        return xa_air_opt_jt_inst_info(insts, al_wrap((i + 1)), n, (cst if (inf is None) else map_put(cst, xa_air_v_dst_name(head(dsts)), inf)))

# Records value info for one block's parameters and instructions unless the block was already scanned.
def xa_air_opt_jt_scan_blk(blocks, b, cst):
    if (not (cst.get(b) is None)):
        return cst
    else:
        blk = al_vec_ref(blocks, b)
        c1 = xa_air_opt_jt_param_info(xa_air_blk_params(blk), map_put(cst, b, True))
        insts = xa_air_blk_insts(blk)
        return xa_air_opt_jt_inst_info(insts, 0, al_len(insts), c1)

# Records value info for a list of block ids.
def xa_air_opt_jt_scan_blks(blocks, bs, cst):
    if (not pairp(bs)):
        return cst
    else:
        return xa_air_opt_jt_scan_blks(blocks, tail(bs), xa_air_opt_jt_scan_blk(blocks, head(bs), cst))

# Builds the name -> value-info map from candidate joins and their predecessors only (where edge constants are
# defined), keeping the threader linear in the size of the candidate neighbourhoods. AIR-H only: AIR-L joins have no
# parameters, so constant operands could not differ between incoming edges.
def xa_air_opt_jt_const_scan(cands, blocks, pred_m, cst):
    if (cands is None):
        return cst
    else:
        b = head(head(cands))
        return xa_air_opt_jt_const_scan(tail(cands), blocks, pred_m, xa_air_opt_jt_scan_blks(blocks, pred_m.get(b), xa_air_opt_jt_scan_blk(blocks, b, cst)))

# Resolves an operand to value info: evaluated join results first, then scanned definitions, declared facts, and
# immediates. `cst` is (info-map . valtbl).
def xa_air_opt_jt_info(o, raw, kap, cst):
    if al_eq(xa_air_v_op_tag(o), sym("var")):
        nm = xa_air_v_op_arg1(o)
        k = xa_air_opt_jt_aget(kap, nm)
        if (not (k is None)):
            return k
        else:
            c = head(cst).get(nm)
            if (c is None):
                return xa_air_opt_jt_val_facts_info(nm, tail(cst))
            else:
                return c
    else:
        return xa_air_opt_jt_imm_info(o, raw)

# Value info from the declared facts of a val-typed SSA name, or nil for any other type.
def xa_air_opt_jt_val_facts_info(nm, valtbl):
    e = xa_air_v_val_entry(nm, valtbl)
    if (pairp(e) and al_truthy(xa_air_v_type_is_p(nth(1, e), "val"))):
        return xa_air_opt_jt_facts_info(nth(2, e))
    else:
        return None

# Wraps a boolean as exact b1 value info.
def xa_air_opt_jt_b1(v):
    return cons(sym("b"), (1 if al_truthy(v) else 0))

# Equality (`eqp`) or inequality of two operands: same var, two exact words, or a word whose tag rules out the other.
def xa_air_opt_jt_eq_info(eqp, a0, a1, a, b):
    same = (sym("yes") if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
        al_eq(xa_air_v_op_tag(a1), sym("var")) and
        al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))) else (None if ((a is None) or (b is None)) else ((sym("yes") if al_num_eq(tail(a), tail(b)) else sym("no")) if (al_eq(head(a), sym("b")) and al_eq(head(b), sym("b"))) else ((None if al_num_eq(xa_air_opt_jt_low3(tail(a)), tail(b)) else sym("no")) if (al_eq(head(a), sym("b")) and al_eq(head(b), True)) else ((None if al_num_eq(xa_air_opt_jt_low3(tail(b)), tail(a)) else sym("no")) if (al_eq(head(a), True) and al_eq(head(b), sym("b"))) else (sym("no") if (not al_num_eq(tail(a), tail(b))) else None))))))
    if (same is None):
        return None
    else:
        return xa_air_opt_jt_b1((al_eq(same, sym("yes")) if al_truthy(eqp) else al_eq(same, sym("no"))))

# Bitwise and of two infos: fixnum-sized exact words fold, and masking a word with 7 yields its tag.
def xa_air_opt_jt_and_info(a, b):
    if (al_eq(head(a), sym("b")) and al_eq(head(b), sym("b"))):
        if (al_truthy(xa_air_l_fixnum_fits(tail(a))) and al_truthy(xa_air_l_fixnum_fits(tail(b)))):
            return cons(sym("b"), (tail(a) & tail(b)))
        elif al_num_eq(tail(b), 7):
            return cons(sym("b"), xa_air_opt_jt_low3(tail(a)))
        elif al_num_eq(tail(a), 7):
            return cons(sym("b"), xa_air_opt_jt_low3(tail(b)))
        else:
            return None
    elif (al_eq(head(a), True) and al_eq(head(b), sym("b")) and al_num_eq(tail(b), 7)):
        return cons(sym("b"), tail(a))
    elif (al_eq(head(a), sym("b")) and al_eq(head(b), True) and al_num_eq(tail(a), 7)):
        return cons(sym("b"), tail(b))
    else:
        return None

# Folds `h.is kind x` from x's value info through the AIR-H fact satisfaction and disjointness rules.
def xa_air_opt_jt_is_info(kind, x):
    if (x is None):
        return None
    else:
        tg = (xa_air_opt_jt_low3(tail(x)) if al_eq(head(x), sym("b")) else tail(x))
        f = ("fix" if al_num_eq(tg, 0) else ["tag", tg])
        if al_truthy(xa_air_opt_h_fact_satisfy_p(f, kind)):
            return xa_air_opt_jt_b1(True)
        elif al_truthy(xa_air_opt_h_fact_disjoint_p(f, kind)):
            return xa_air_opt_jt_b1(None)
        else:
            return None

# Evaluates one pure join instruction (operands already parameter-substituted) to value info, or nil when unknown.
# `dty` is the result type and `oty` the operand type of a raw AIR-L op: arithmetic, masking and ordered comparisons
# are evaluated only at i64, since narrower integer types wrap, and exact-word equality only on i64, val or ptr words.
# `l.fix.word` clears the low three bits (as both backends do).
def xa_air_opt_jt_eval_op(op, args, kap, cst, dty, oty):
    raw = (al_bool((al_len(op) > 1)) and al_bool(al_num_eq(al_at(op, 0), 108)))
    a0 = (head(args) if pairp(args) else None)
    a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
    a = (None if (a0 is None) else xa_air_opt_jt_info(a0, raw, kap, cst))
    b = (None if (a1 is None) else xa_air_opt_jt_info(a1, raw, kap, cst))
    if al_equal(op, "h.const"):
        return a
    elif al_equal(op, "l.val.bits"):
        if al_eq(xa_air_v_op_tag(a0), sym("var")):
            return a
        else:
            return None
    elif al_equal(op, "l.fix.word"):
        if (pairp(a) and al_eq(head(a), sym("b"))):
            return cons(sym("b"), (tail(a) - xa_air_opt_jt_low3(tail(a))))
        else:
            return cons(True, 0)
    elif al_equal(op, "h.null?"):
        if (a is None):
            return None
        elif al_eq(head(a), sym("b")):
            return xa_air_opt_jt_b1(al_bool(al_num_eq(tail(a), 7)))
        else:
            return xa_air_opt_jt_b1(al_bool(al_num_eq(tail(a), 7)))
    elif al_equal(op, "h.is"):
        if al_eq(xa_air_v_op_tag(a0), sym("imm-kind")):
            return xa_air_opt_jt_is_info(xa_air_v_op_arg1(a0), b)
        else:
            return None
    elif (al_equal(op, "h.eq") or al_equal(op, "h.ne")):
        return xa_air_opt_jt_eq_info(al_equal(op, "h.eq"), a0, a1, a, b)
    elif (al_equal(op, "l.eq") or al_equal(op, "l.ne")):
        ok = al_or(
            xa_air_v_type_is_p(oty, "i64"),
            lambda: al_or(xa_air_v_type_is_p(oty, "val"), lambda: xa_air_v_type_is_p(oty, "ptr"))
        )
        return xa_air_opt_jt_eq_info(al_equal(op, "l.eq"), a0, a1, (a if al_truthy(ok) else None), (b if al_truthy(ok) else None))
    elif ((a is None) or (b is None)):
        return None
    elif al_equal(op, "l.and"):
        if al_truthy(xa_air_v_type_is_p(dty, "i64")):
            return xa_air_opt_jt_and_info(a, b)
        else:
            return None
    elif (not (al_eq(head(a), sym("b")) and al_eq(head(b), sym("b")))):
        return None
    elif al_truthy(xa_air_opt_l_cmp_op_p(op)):
        if al_truthy(xa_air_v_type_is_p(oty, "i64")):
            return xa_air_opt_jt_b1(tail(xa_air_opt_l_eval_cmp(op, tail(a), tail(b))))
        else:
            return None
    elif al_truthy(xa_air_opt_l_bin_op_p(op)):
        if al_truthy(xa_air_v_type_is_p(dty, "i64")):
            r = xa_air_opt_l_eval_bin(op, tail(a), tail(b))
            if (r is None):
                return None
            else:
                return cons(sym("b"), tail(r))
        else:
            return None
    else:
        return None

# Type of the first SSA var among an instruction's operands, or nil when it has none.
def xa_air_opt_jt_opnd_ty(args, valtbl):
    if (args is None):
        return None
    elif al_eq(xa_air_v_op_tag(head(args)), sym("var")):
        return xa_air_v_val_type(xa_air_v_op_arg1(head(args)), valtbl)
    else:
        return xa_air_opt_jt_opnd_ty(tail(args), valtbl)

# Looks up a name in a small association list of (name . value) bindings, or nil.
def xa_air_opt_jt_aget(al, nm):
    if (al is None):
        return None
    elif al_equal(head(head(al)), nm):
        return tail(head(al))
    else:
        return xa_air_opt_jt_aget(tail(al), nm)

# Tests whether an operand list mentions a var bound in `sig`.
def xa_air_opt_jt_args_bound_p(args, sig):
    if (args is None):
        return None
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
        (not (xa_air_opt_jt_aget(sig, xa_air_v_op_arg1(head(args))) is None))):
        return True
    else:
        return xa_air_opt_jt_args_bound_p(tail(args), sig)

# Substitutes join parameters (and earlier reused join results) in an operand list, keeping it when none applies.
def xa_air_opt_jt_subst_args(args, sig):
    if ((sig is None) or (not al_truthy(xa_air_opt_jt_args_bound_p(args, sig)))):
        return args
    else:
        return xa_air_opt_jt_subst_args_loop(args, sig, None)

# Rebuilds an operand list with `sig` bindings applied.
def xa_air_opt_jt_subst_args_loop(args, sig, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        r = (
            xa_air_opt_jt_aget(sig, xa_air_v_op_arg1(a))
            if al_eq(xa_air_v_op_tag(a), sym("var"))
            else None
        )
        return xa_air_opt_jt_subst_args_loop(tail(args), sig, cons((a if (r is None) else r), acc))

# Truth of GVN predicate `key` (or its logical complement) on the edge from a predecessor with exit state `st` into `bname`.
def xa_air_opt_jt_key_truth(st, bname, key):
    e = head(st)[0].get(("?" + key))
    tr = (nth(3, e) if pairp(e) else None)
    br = tail(st)
    if (not (tr is None)):
        return tr
    elif ((br is None) or al_equal(nth(1, br), nth(2, br))):
        return None
    elif al_equal(nth(0, br), key):
        if al_equal(bname, nth(1, br)):
            return sym("true")
        elif al_equal(bname, nth(2, br)):
            return sym("false")
        else:
            return None
    else:
        nk = xa_air_opt_gvn_neg_key(key)
        if ((not (nk is None)) and al_equal(nth(0, br), nk)):
            if al_equal(bname, nth(1, br)):
                return sym("false")
            elif al_equal(bname, nth(2, br)):
                return sym("true")
            else:
                return None
        else:
            return None

# Evaluates a join block's instructions along one edge: exact infos where computable, else GVN predicate truths and
# available equivalent values from the predecessor's exit state `st`. `sig` and `kap` are association lists.
# Returns (sig . kap).
def xa_air_opt_jt_eval_insts(insts, i, n, sig, kap, st, bname, hi, valtbl, cst):
    if (i >= n):
        return cons(sig, kap)
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        args0 = xa_air_inst_args(ins)
        args = xa_air_opt_jt_subst_args(args0, sig)
        raw_p = (al_bool((al_len(op) > 1)) and al_bool(al_num_eq(al_at(op, 0), 108)))
        info = (
            None
            if (d0 is None)
            else xa_air_opt_jt_eval_op(op, args, kap, cst, (xa_air_v_dst_type(head(dsts)) if al_truthy(raw_p) else None), (xa_air_opt_jt_opnd_ty(args0, valtbl) if al_truthy(raw_p) else None))
        )
        key = (
            xa_air_opt_gvn_key(op, args, xa_air_inst_attrs(ins), hi, valtbl)
            if (stringp(d0) and al_truthy(xa_air_opt_gvn_op_p(op, hi)))
            else None
        )
        tr = (None if (key is None) else xa_air_opt_jt_key_truth(st, bname, key))
        hit = (None if (key is None) else head(st)[0].get(key))
        return xa_air_opt_jt_eval_insts(insts, al_wrap((i + 1)), n, (cons(cons(d0, [sym("var"), head(hit)]), sig) if pairp(hit) else sig), (cons(cons(d0, info), cons(cons(head(hit), info), kap)) if ((not (info is None)) and pairp(hit)) else (cons(cons(d0, info), kap) if (not (info is None)) else (cons(cons(d0, xa_air_opt_jt_b1(True)), kap) if al_eq(tr, sym("true")) else (cons(cons(d0, xa_air_opt_jt_b1(None)), kap) if al_eq(tr, sym("false")) else kap)))), st, bname, hi, valtbl, cst)

# Decides a join's branch condition on one edge: exact evaluated info, else the GVN predicate truth of the
# (substituted) condition on the edge. Returns 'true, 'false or nil.
def xa_air_opt_jt_cond_truth(c, sig, kap, tests, st, bname, cst):
    r = xa_air_opt_jt_aget(sig, c)
    cop = ([sym("var"), c] if (r is None) else r)
    inf = xa_air_opt_jt_info(cop, True, kap, cst)
    if (pairp(inf) and al_eq(head(inf), sym("b")) and al_num_eq(tail(inf), 0)):
        return sym("false")
    elif (pairp(inf) and al_eq(head(inf), sym("b")) and al_num_eq(tail(inf), 1)):
        return sym("true")
    elif (not al_eq(xa_air_v_op_tag(cop), sym("var"))):
        return None
    else:
        tk = tests.get(xa_air_v_op_arg1(cop))
        if stringp(tk):
            return xa_air_opt_jt_key_truth(st, bname, tk)
        elif (al_eq(tk, sym("true")) or al_eq(tk, sym("false"))):
            return tk
        else:
            return None

# Returns a predecessor terminator's single blk-ref to block `bname` (jump or br only), or nil.
def xa_air_opt_jt_edge_ref(pblk, bname):
    term = xa_air_blk_term(pblk)
    if (term is None):
        return None
    else:
        top = str(xa_air_term_op(term))
        if (not (al_equal(top, "jump") or al_equal(top, "br"))):
            return None
        else:
            return xa_air_opt_jt_edge_ref_loop(xa_air_term_args(term), bname, None, 0)

# Scans terminator operands for blk-refs to `bname`, returning the ref only when there is exactly one.
def xa_air_opt_jt_edge_ref_loop(args, bname, found, cnt: int):
    if (args is None):
        if al_num_eq(cnt, 1):
            return found
        else:
            return None
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")) and
        al_equal(xa_air_v_op_arg1(head(args)), bname)):
        return xa_air_opt_jt_edge_ref_loop(tail(args), bname, head(args), al_wrap((cnt + 1)))
    else:
        return xa_air_opt_jt_edge_ref_loop(tail(args), bname, found, cnt)

# Binds join parameter names to a predecessor's edge arguments as an association list.
def xa_air_opt_jt_bind_params(params, args, sig):
    if ((params is None) or (args is None)):
        return sig
    else:
        return xa_air_opt_jt_bind_params(tail(params), tail(args), cons(cons(xa_air_v_param_name(head(params)), head(args)), sig))

# Decides one predecessor edge into candidate `cand` = (b c t-ref f-ref): returns (p b s-ref o-name sig0) when the
# branch outcome is known on that edge, else nil.
def xa_air_opt_jt_decide_edge(p, pref, cand, blk, st, tests, cst, hi, valtbl):
    bparams = xa_air_blk_params(blk)
    pargs = xa_air_v_op_arg2(pref)
    if (not al_num_eq(xa_list_len(bparams), xa_list_len(pargs))):
        return None
    else:
        sig0 = xa_air_opt_jt_bind_params(bparams, pargs, None)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        ev = xa_air_opt_jt_eval_insts(insts, 0, al_len(insts), sig0, None, st, bname, hi, valtbl, cst)
        truth = xa_air_opt_jt_cond_truth(nth(1, cand), head(ev), tail(ev), tests, st, bname, cst)
        tref = nth(2, cand)
        fref = nth(3, cand)
        if al_eq(truth, sym("true")):
            return [p, head(cand), tref, xa_air_v_op_arg1(fref), sig0]
        elif al_eq(truth, sym("false")):
            return [p, head(cand), fref, xa_air_v_op_arg1(tref), sig0]
        else:
            return None

# Collects the decided predecessor edges of one candidate join.
def xa_air_opt_jt_decide_preds(preds, cand, blk, blocks, exit_m, tests, cst, hi, valtbl, acc):
    if (preds is None):
        return acc
    else:
        p = head(preds)
        st = exit_m.get(p)
        pref = (
            None
            if ((st is None) or
                ((xa_air_blk_params(blk) is None) and (tail(st) is None) and al_num_eq(al_len(head(st)[0]), 0)))
            else xa_air_opt_jt_edge_ref(al_vec_ref(blocks, p), xa_air_blk_name(blk))
        )
        dec = (
            None
            if (pref is None)
            else xa_air_opt_jt_decide_edge(p, pref, cand, blk, st, tests, cst, hi, valtbl)
        )
        return xa_air_opt_jt_decide_preds(tail(preds), cand, blk, blocks, exit_m, tests, cst, hi, valtbl, (acc if (dec is None) else cons(dec, acc)))

# Collects decided edges across all candidate joins.
def xa_air_opt_jt_decide_cands(cands, blocks, exit_m, tests, pred_m, cst, hi, valtbl, acc):
    if (cands is None):
        return acc
    else:
        cand = head(cands)
        return xa_air_opt_jt_decide_cands(tail(cands), blocks, exit_m, tests, pred_m, cst, hi, valtbl, xa_air_opt_jt_decide_preds(pred_m.get(head(cand)), cand, al_vec_ref(blocks, head(cand)), blocks, exit_m, tests, cst, hi, valtbl, acc))

# Maps a block's parameter and destination names to its id.
def xa_air_opt_jt_blk_defs(insts, i, n, b, m):
    if (i >= n):
        return m
    else:
        return xa_air_opt_jt_blk_defs(insts, al_wrap((i + 1)), n, b, xa_air_opt_jt_dsts_put(xa_air_inst_dsts(al_vec_ref(insts, i)), b, m))

# Maps each destination name to block id `b`.
def xa_air_opt_jt_dsts_put(dsts, b, m):
    if (dsts is None):
        return m
    else:
        return xa_air_opt_jt_dsts_put(tail(dsts), b, map_put(m, xa_air_v_dst_name(head(dsts)), b))

# Maps each block parameter name to block id `b`.
def xa_air_opt_jt_params_put(params, b, m):
    if (params is None):
        return m
    else:
        return xa_air_opt_jt_params_put(tail(params), b, map_put(m, xa_air_v_param_name(head(params)), b))

# Maps every name defined by a decided join (parameters and instruction results) to the join's id.
def xa_air_opt_jt_defs_map(decs, blocks, m):
    if (decs is None):
        return m
    else:
        b = nth(1, head(decs))
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        return xa_air_opt_jt_defs_map(tail(decs), blocks, xa_air_opt_jt_blk_defs(insts, 0, al_len(insts), b, xa_air_opt_jt_params_put(xa_air_blk_params(blk), b, m)))

# Records block `b` as a use site of the decided join defining SSA name `nm` (other than the join itself).
def xa_air_opt_jt_use_name(nm, b, defs_m, acc):
    d = defs_m.get(nm)
    if ((d is None) or al_num_eq(d, b)):
        return acc
    else:
        prev = acc.get(d)
        if (pairp(prev) and al_num_eq(head(prev), b)):
            return acc
        else:
            return map_put(acc, d, cons(b, prev))

# Records use sites for the SSA names among a blk-ref's edge arguments.
def xa_air_opt_jt_use_args(args, b, defs_m, acc):
    if (args is None):
        return acc
    elif al_eq(xa_air_v_op_tag(head(args)), sym("var")):
        return xa_air_opt_jt_use_args(tail(args), b, defs_m, xa_air_opt_jt_use_name(xa_air_v_op_arg1(head(args)), b, defs_m, acc))
    else:
        return xa_air_opt_jt_use_args(tail(args), b, defs_m, acc)

# Records use sites for every SSA name in an operand list, including blk-ref and sw-arm edge arguments.
def xa_air_opt_jt_use_ops(ops, b, defs_m, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        return xa_air_opt_jt_use_ops(tail(ops), b, defs_m, (xa_air_opt_jt_use_name(nth(1, op), b, defs_m, acc) if al_eq(tag, sym("var")) else (xa_air_opt_jt_use_args(nth(2, op), b, defs_m, acc) if al_eq(tag, sym("blk-ref")) else (xa_air_opt_jt_use_args(nth(2, nth(2, op)), b, defs_m, acc) if (al_eq(tag, sym("sw-arm")) and pairp(nth(2, op)) and al_eq(head(nth(2, op)), sym("blk-ref"))) else acc))))

# Records the use sites in one block's instructions.
def xa_air_opt_jt_use_insts(insts, i, n, b, defs_m, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_jt_use_insts(insts, al_wrap((i + 1)), n, b, defs_m, xa_air_opt_jt_use_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, defs_m, acc))

# Records the use sites in one block's instructions and terminator.
def xa_air_opt_jt_use_blk(blocks, b, defs_m, acc):
    blk = al_vec_ref(blocks, b)
    insts = xa_air_blk_insts(blk)
    a1 = xa_air_opt_jt_use_insts(insts, 0, al_len(insts), b, defs_m, acc)
    term = xa_air_blk_term(blk)
    if (term is None):
        return a1
    else:
        return xa_air_opt_jt_use_ops(xa_air_term_args(term), b, defs_m, a1)

# Maps each decided join id to the other blocks that use one of its names, scanning every block.
def xa_air_opt_jt_use_blocks(blocks, b, nb, defs_m, acc):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_jt_use_blocks(blocks, al_wrap((b + 1)), nb, defs_m, xa_air_opt_jt_use_blk(blocks, b, defs_m, acc))

# Same map, scanning only the RPO suffix after the earliest decided join: every reachable use of a join's names
# is dominated by that join and so follows it in RPO, and unreachable blocks stay unreachable after threading.
def xa_air_opt_jt_use_rpo(rpo, skip: int, blocks, defs_m, acc):
    if (rpo is None):
        return acc
    elif (skip > 0):
        return xa_air_opt_jt_use_rpo(tail(rpo), al_wrap((skip - 1)), blocks, defs_m, acc)
    else:
        return xa_air_opt_jt_use_rpo(tail(rpo), 0, blocks, defs_m, xa_air_opt_jt_use_blk(blocks, head(rpo), defs_m, acc))

# Smallest RPO position among the decided joins.
def xa_air_opt_jt_min_rpo(decs, rpo_num, m: int):
    if (decs is None):
        return m
    else:
        r = xa_air_opt_rn_get(rpo_num, nth(1, head(decs)))
        return xa_air_opt_jt_min_rpo(tail(decs), rpo_num, (r if ((not (r is None)) and (r < m)) else m))

# Tests whether some decided edge bypasses a join whose names are used outside it (a dominance check is then needed).
def xa_air_opt_jt_need_dom_p(decs, uses_m):
    if (decs is None):
        return None
    elif pairp(uses_m.get(nth(1, head(decs)))):
        return True
    else:
        return xa_air_opt_jt_need_dom_p(tail(decs), uses_m)

# Substitutes the bypassed join's parameters in the chosen successor's edge arguments; 'bad if an argument names
# one of the join's instruction results, which the predecessor cannot supply.
def xa_air_opt_jt_subst_sargs(args, sig0, b, defs_m, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        nm = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
        r = (None if (nm is None) else xa_air_opt_jt_aget(sig0, nm))
        if (not (r is None)):
            return xa_air_opt_jt_subst_sargs(tail(args), sig0, b, defs_m, cons(r, acc))
        elif (stringp(nm) and al_equal(defs_m.get(nm), b)):
            return sym("bad")
        else:
            return xa_air_opt_jt_subst_sargs(tail(args), sig0, b, defs_m, cons(a, acc))

# Intersects two dominator-tree paths (Cooper-Harvey-Kennedy) by RPO number; -1 stands for the virtual root that
# joins the entry and handler roots.
def xa_air_opt_jt_isect(a: int, b: int, idom, rpo_num, fuel: int) -> int:
    if ((a < 0) or (b < 0) or (fuel <= 0)):
        return -1
    elif al_num_eq(a, b):
        return a
    elif (xa_air_opt_rn_get(rpo_num, a) > xa_air_opt_rn_get(rpo_num, b)):
        pa = idom.get(a)
        if ((pa is None) or al_num_eq(pa, a)):
            return -1
        else:
            return xa_air_opt_jt_isect(pa, b, idom, rpo_num, al_wrap((fuel - 1)))
    else:
        pb = idom.get(b)
        if ((pb is None) or al_num_eq(pb, b)):
            return -1
        else:
            return xa_air_opt_jt_isect(a, pb, idom, rpo_num, al_wrap((fuel - 1)))

# Folds the processed predecessors of a block into its immediate-dominator candidate.
def xa_air_opt_jt_idom_preds(ps, cur, idom, rpo_num, fuel: int):
    if (not pairp(ps)):
        return cur
    elif (idom.get(head(ps)) is None):
        return xa_air_opt_jt_idom_preds(tail(ps), cur, idom, rpo_num, fuel)
    elif (cur is None):
        return xa_air_opt_jt_idom_preds(tail(ps), head(ps), idom, rpo_num, fuel)
    else:
        return xa_air_opt_jt_idom_preds(tail(ps), xa_air_opt_jt_isect(head(ps), cur, idom, rpo_num, fuel), idom, rpo_num, fuel)

# One RPO pass of the iterative dominator computation; returns (idom . changed). Roots (entry, handler targets)
# are their own immediate dominators.
def xa_air_opt_jt_idom_pass(rpo, pred_m, idom, rpo_num, fuel: int, chg):
    if (rpo is None):
        return cons(idom, chg)
    else:
        b = head(rpo)
        ps = pred_m.get(b)
        if (al_num_eq(b, 0) or (not pairp(ps))):
            return xa_air_opt_jt_idom_pass(tail(rpo), pred_m, (map_put(idom, b, b) if (idom.get(b) is None) else idom), rpo_num, fuel, chg)
        else:
            nd = xa_air_opt_jt_idom_preds(ps, None, idom, rpo_num, fuel)
            if ((nd is None) or al_equal(nd, idom.get(b))):
                return xa_air_opt_jt_idom_pass(tail(rpo), pred_m, idom, rpo_num, fuel, chg)
            else:
                return xa_air_opt_jt_idom_pass(tail(rpo), pred_m, map_put(idom, b, nd), rpo_num, fuel, True)

# Computes immediate dominators over GVN's RPO and predecessor map, or nil if not stable within a few passes.
def xa_air_opt_jt_idom(rpo, pred_m, rpo_num, idom, rem: int):
    r = xa_air_opt_jt_idom_pass(rpo, pred_m, idom, rpo_num, al_wrap((xa_air_opt_rn_count(rpo_num) + 2)), None)
    if (tail(r) is None):
        return head(r)
    elif (rem <= 1):
        return None
    else:
        return xa_air_opt_jt_idom(rpo, pred_m, rpo_num, head(r), al_wrap((rem - 1)))

# Tests whether `o` dominates block `x` by walking x's immediate-dominator chain.
def xa_air_opt_jt_dom_p(o: int, x: int, idom, fuel: int):
    if al_num_eq(o, x):
        return True
    elif (fuel <= 0):
        return None
    else:
        p = idom.get(x)
        if ((p is None) or (p < 0) or al_num_eq(p, x)):
            return None
        else:
            return xa_air_opt_jt_dom_p(o, p, idom, al_wrap((fuel - 1)))

# Tests whether every block in `us` is dominated by `o`.
def xa_air_opt_jt_all_dom_p(us, o, idom, fuel: int):
    if (us is None):
        return True
    elif al_truthy(xa_air_opt_jt_dom_p(o, head(us), idom, fuel)):
        return xa_air_opt_jt_all_dom_p(tail(us), o, idom, fuel)
    else:
        return None

# A bypass of join `b` toward `s` keeps every outside use of b's names fresh when those uses lie in the dominator
# subtree of the other successor `o`, `o` is entered only from `b`, and `s` is outside that subtree: any path from
# `s` to such a use must then pass through `b`. `dm` is (idom . pred-m) over the unthreaded CFG.
def xa_air_opt_jt_dom_ok_p(b, o, s, us, dm):
    idom = head(dm)
    ops = (None if (o is None) else tail(dm).get(o))
    fuel = al_wrap((al_len(idom) + 2))
    return (
        (
            (
                (
                    (
                        (
                            (
                                xa_air_opt_jt_all_dom_p(us, o, idom, fuel)
                                if (not al_truthy(xa_air_opt_jt_dom_p(o, s, idom, fuel)))
                                else None
                            )
                            if al_num_eq(head(ops), b)
                            else None
                        )
                        if (tail(ops) is None)
                        else None
                    )
                    if pairp(ops)
                    else None
                )
                if (not (s is None))
                else None
            )
            if (not al_num_eq(o, 0))
            else None
        )
        if (not (o is None))
        else None
    )

# Maps only instruction-defined names (excluding block parameters) of decided joins to their join id.
def xa_air_opt_jt_inst_defs_map(decs, blocks, m):
    if (decs is None):
        return m
    else:
        b = nth(1, head(decs))
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_opt_jt_inst_defs_map(tail(decs), blocks, xa_air_opt_jt_blk_defs(insts, 0, al_len(insts), b, m))

# Renames a join's block parameters with a fresh `__jt<bid>` suffix; returns `(renamed-params subst-map var-args)`
# or nil if any renamed name collides with `valtbl`.
def xa_air_opt_jt_rename_params(params, sfx, valtbl, pacc, sm, vacc):
    if (params is None):
        return [reverse(pacc), sm, reverse(vacc)]
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        nnm = (nm + sfx)
        if (not (xa_air_v_val_entry(nnm, valtbl) is None)):
            return None
        else:
            np = (
                [nnm, xa_air_v_param_type(p)]
                if (xa_air_v_param_facts(p) is None)
                else [nnm, xa_air_v_param_type(p), xa_air_v_param_facts(p)]
            )
            return xa_air_opt_jt_rename_params(tail(params), sfx, valtbl, cons(np, pacc), map_put(sm, nm, [sym("var"), nnm]), cons([sym("var"), nnm], vacc))

# Reconstructs the predecessor's edge argument list in the exact order of `bparams` from `sig0`.
def xa_air_opt_jt_sig_args(bparams, sig0, acc):
    if (bparams is None):
        return reverse(acc)
    else:
        v = xa_air_opt_jt_aget(sig0, xa_air_v_param_name(head(bparams)))
        if (v is None):
            return None
        else:
            return xa_air_opt_jt_sig_args(tail(bparams), sig0, cons(v, acc))

# Tests whether decided edge `p -> b -> s` qualifies for AIR-H single-pred parameter lifting:
# `b` has parameters, zero instruction defs of `b` escape `b`, `s` is a non-handler/non-loop parameter-less
# block whose sole predecessor is `b`, `s` dominates all outside uses of `b` and does not dominate `p`.
def xa_air_opt_jt_lift_ok_p(p, b, s, sref, blocks, us, inst_uses_m, cr, lifts_m, lift_tgts_m, valtbl):
    blk = al_vec_ref(blocks, b)
    bparams = xa_air_blk_params(blk)
    idom = head(cr)
    fuel = al_wrap((al_len(idom) + 2))
    prev = lifts_m.get(b)
    if ((s is None) or al_num_eq(s, 0) or al_num_eq(s, b) or al_num_eq(p, b) or al_num_eq(p, s)):
        return None
    elif ((bparams is None) or pairp(xa_air_v_op_arg2(sref))):
        return None
    elif (not (inst_uses_m.get(b) is None)):
        return None
    elif (not (prev is None)):
        return (
            al_bool(al_num_eq(nth(0, prev), s)) and
            al_bool((not al_truthy(xa_air_opt_jt_dom_p(s, p, idom, fuel))))
        )
    elif ((b in lift_tgts_m) or (s in lift_tgts_m) or (s in lifts_m)):
        return None
    else:
        sblk = al_vec_ref(blocks, s)
        sattrs = xa_air_blk_attrs(sblk)
        sps = tail(cr).get(s)
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_bool((not (xa_air_opt_jt_rename_params(bparams, ("__jt" + str(b)), valtbl, None, {}, None) is None)))
                                        if al_truthy(xa_air_opt_jt_all_dom_p(us, s, idom, fuel))
                                        else None
                                    )
                                    if (not al_truthy(xa_air_opt_jt_dom_p(s, p, idom, fuel)))
                                    else None
                                )
                                if al_num_eq(head(sps), b)
                                else None
                            )
                            if (tail(sps) is None)
                            else None
                        )
                        if pairp(sps)
                        else None
                    )
                    if (not al_truthy(xa_air_opt_tags_has_p(sattrs, "loop-header")))
                    else None
                )
                if (not al_truthy(xa_air_opt_tags_has_p(sattrs, "handler")))
                else None
            )
            if (xa_air_blk_params(sblk) is None)
            else None
        )

# Validates decided edges, returning `(oks . lifts-m)` where `oks` are `(p join-name new-ref)` rewrites and
# `lifts-m` maps lifted join ids `b -> (list s renamed-params subst-m var-args sname orig-params)`.
def xa_air_opt_jt_valid_loop(decs, blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, oks, lifts_m, lift_tgts_m):
    if (decs is None):
        return cons(oks, lifts_m)
    else:
        dec = head(decs)
        p = nth(0, dec)
        b = nth(1, dec)
        s_ref = nth(2, dec)
        s_name = xa_air_v_op_arg1(s_ref)
        nargs = xa_air_opt_jt_subst_sargs(xa_air_v_op_arg2(s_ref), nth(4, dec), b, defs_m, None)
        us = uses_m.get(b)
        ok = (None if al_eq(nargs, sym("bad")) else (True if (us is None) else (None if (cr is None) else xa_air_opt_jt_dom_ok_p(b, blkidx.get(nth(3, dec)), blkidx.get(s_name), us, cr))))
        if al_truthy(ok):
            return xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, cons([p, xa_air_blk_name(al_vec_ref(blocks, b)), [sym("blk-ref"), s_name, nargs]], oks), lifts_m, lift_tgts_m)
        else:
            s = (blkidx.get(s_name) if (al_truthy(hi) and (not (cr is None)) and (nargs is None)) else None)
            if ((not (s is None)) and
                al_truthy(xa_air_opt_jt_lift_ok_p(p, b, s, s_ref, blocks, us, inst_uses_m, cr, lifts_m, lift_tgts_m, valtbl))):
                blk = al_vec_ref(blocks, b)
                bparams = xa_air_blk_params(blk)
                pargs = xa_air_opt_jt_sig_args(bparams, nth(4, dec), None)
                if (pargs is None):
                    return xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, oks, lifts_m, lift_tgts_m)
                else:
                    prev = lifts_m.get(b)
                    nlifts = (
                        lifts_m
                        if (not (prev is None))
                        else (
                            lambda rn:
                                map_put(lifts_m, b, [s, nth(0, rn), nth(1, rn), nth(2, rn), s_name, bparams])
                        )(xa_air_opt_jt_rename_params(bparams, ("__jt" + str(b)), valtbl, None, {}, None))
                    )
                    ntgts = (lift_tgts_m if (not (prev is None)) else map_put(lift_tgts_m, s, b))
                    return xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, cons([p, xa_air_blk_name(blk), [sym("blk-ref"), s_name, pargs]], oks), nlifts, ntgts)
            else:
                return xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, oks, lifts_m, lift_tgts_m)

# Substitutes renamed parameters across all instructions of a lifted join block.
def xa_air_opt_jt_subst_insts_vec(insts, i, n, sm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_jt_subst_insts_vec(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))

# Builds `target-id -> orig-params` from `lifts-m` so `xa-air-opt-jt-apply` installs lifted parameters in O(1).
def xa_air_opt_jt_lift_tgts_map(ks, lifts_m, m):
    if (ks is None):
        return m
    else:
        ent = lifts_m.get(head(ks))
        return xa_air_opt_jt_lift_tgts_map(tail(ks), lifts_m, map_put(m, nth(0, ent), nth(5, ent)))

# Replaces terminator blk-refs to bypassed joins (assoc list name -> new ref) in one operand list.
def xa_air_opt_jt_rewrite_args(args, reps, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        hit = (
            xa_air_opt_jt_rep_get(reps, xa_air_v_op_arg1(a))
            if al_eq(xa_air_v_op_tag(a), sym("blk-ref"))
            else None
        )
        return xa_air_opt_jt_rewrite_args(tail(args), reps, cons((a if (hit is None) else hit), acc))

# Looks up the replacement blk-ref recorded for a bypassed join name in a (name . ref) list.
def xa_air_opt_jt_rep_get(reps, nm):
    if (reps is None):
        return None
    elif al_equal(head(head(reps)), nm):
        return tail(head(reps))
    else:
        return xa_air_opt_jt_rep_get(tail(reps), nm)

# Groups threading rewrites by predecessor id: p -> assoc list (join-name . new-ref).
def xa_air_opt_jt_group(oks, m):
    if (oks is None):
        return m
    else:
        ok = head(oks)
        p = nth(0, ok)
        return xa_air_opt_jt_group(tail(oks), map_put(m, p, cons(cons(nth(1, ok), nth(2, ok)), m.get(p))))

# Applies grouped terminator rewrites and any single-pred lifted parameters to the block vector,
# rewriting terminator blk-refs before applying `sm` so threaded edges out of a lifted join rename cleanly.
def xa_air_opt_jt_apply(blocks, b, nb, grp, lifts_m, ltgt_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        reps = grp.get(b)
        lift = (None if (lifts_m is None) else lifts_m.get(b))
        lpar = (None if (ltgt_m is None) else ltgt_m.get(b))
        nblk = (blk if ((reps is None) and (lift is None) and (lpar is None)) else ((
            lambda nparams:
                (
                    lambda sm:
                        (
                            lambda vargs:
                                (
                                    lambda sname:
                                        (
                                            lambda insts:
                                                (
                                                    lambda ninsts:
                                                        (
                                                            lambda term0:
                                                                (
                                                                    lambda reps1:
                                                                        (
                                                                            lambda term1:
                                                                                (
                                                                                    lambda nterm:
                                                                                        xa_air_mk_blk(
                                                                                            xa_air_blk_id(blk),
                                                                                            xa_air_blk_name(blk),
                                                                                            nparams,
                                                                                            ninsts,
                                                                                            nterm,
                                                                                            xa_air_blk_attrs(blk)
                                                                                        )
                                                                                )(xa_air_opt_subst_term(term1, sm))
                                                                        )(xa_air_mk_term(
                                                                                xa_air_term_op(term0),
                                                                                xa_air_opt_jt_rewrite_args(xa_air_term_args(term0), reps1, None),
                                                                                xa_air_term_src(term0),
                                                                                xa_air_term_attrs(term0)
                                                                            ))
                                                                )(cons(cons(sname, [sym("blk-ref"), sname, vargs]), reps))
                                                        )(xa_air_blk_term(blk))
                                                )(xa_air_opt_jt_subst_insts_vec(insts, 0, al_len(insts), sm, None))
                                        )(xa_air_blk_insts(blk))
                                )(nth(4, lift))
                        )(nth(3, lift))
                )(nth(2, lift))
        )(nth(1, lift)) if (not (lift is None)) else (
            lambda term:
                (
                    lambda nterm:
                        (
                            lambda nparams:
                                xa_air_mk_blk(
                                    xa_air_blk_id(blk),
                                    xa_air_blk_name(blk),
                                    nparams,
                                    xa_air_blk_insts(blk),
                                    nterm,
                                    xa_air_blk_attrs(blk)
                                )
                        )((xa_air_blk_params(blk) if (lpar is None) else lpar))
                )((
                        term
                        if (reps is None)
                        else xa_air_mk_term(
                            xa_air_term_op(term),
                            xa_air_opt_jt_rewrite_args(xa_air_term_args(term), reps, None),
                            xa_air_term_src(term),
                            xa_air_term_attrs(term)
                        )
                    ))
        )(xa_air_blk_term(blk))))
        return xa_air_opt_jt_apply(blocks, al_wrap((b + 1)), nb, grp, lifts_m, ltgt_m, cons(nblk, acc))

# Threads every predecessor edge whose target join's branch the GVN dataflow state decides, sending it straight to
# the known successor; returns the rewritten blocks, or nil when nothing was threaded. AIR-H also bypasses joins
# whose names are used later (dominance-checked on GVN's unchanged CFG, lifting parameters onto a single-pred target
# when all outside uses lie under that target).
def xa_air_opt_jt(blocks, blkidx, aux, hi, valtbl):
    exit_m = nth(0, aux)
    tests = nth(1, aux)
    pred_m = nth(2, aux)
    rr = nth(3, aux)
    nb = al_len(blocks)
    cands = (
        None
        if ((not al_truthy(hi)) and al_num_eq(al_len(tests), 0))
        else xa_air_opt_jt_find_cands(blocks, 0, nb, pred_m, tail(rr), hi, None)
    )
    if (cands is None):
        return None
    else:
        cst = cons((xa_air_opt_jt_const_scan(cands, blocks, pred_m, {}) if al_truthy(hi) else {}), valtbl)
        decs = xa_air_opt_jt_decide_cands(cands, blocks, exit_m, tests, pred_m, cst, hi, valtbl, None)
        if (decs is None):
            return None
        else:
            defs_m = xa_air_opt_jt_defs_map(decs, blocks, {})
            rpo_ok = (al_bool((not al_truthy(nth(4, aux)))) and pairp(rr))
            min_rpo = (
                al_wrap((xa_air_opt_jt_min_rpo(decs, tail(rr), nb) + 1))
                if (al_truthy(rpo_ok) and (al_len(defs_m) > 0))
                else 0
            )
            uses_m = (defs_m if al_num_eq(al_len(defs_m), 0) else (xa_air_opt_jt_use_rpo(head(rr), min_rpo, blocks, defs_m, {}) if al_truthy(rpo_ok) else xa_air_opt_jt_use_blocks(blocks, 0, nb, defs_m, {})))
            need_dom = (
                (xa_air_opt_jt_need_dom_p(decs, uses_m) if al_truthy(rpo_ok) else None)
                if al_truthy(hi)
                else None
            )
            idom = (xa_air_opt_jt_idom(head(rr), pred_m, tail(rr), {}, 6) if al_truthy(need_dom) else None)
            cr = (None if (idom is None) else cons(idom, pred_m))
            idefs_m = ({} if (cr is None) else xa_air_opt_jt_inst_defs_map(decs, blocks, {}))
            iuses_m = (idefs_m if al_num_eq(al_len(idefs_m), 0) else (xa_air_opt_jt_use_rpo(head(rr), min_rpo, blocks, idefs_m, {}) if al_truthy(rpo_ok) else xa_air_opt_jt_use_blocks(blocks, 0, nb, idefs_m, {})))
            vr = xa_air_opt_jt_valid_loop(decs, blocks, blkidx, defs_m, uses_m, iuses_m, cr, hi, valtbl, None, {}, {})
            oks = head(vr)
            lifts_m = tail(vr)
            if (oks is None):
                return None
            else:
                has_lifts = al_bool((al_len(lifts_m) > 0))
                ltgt_m = (xa_air_opt_jt_lift_tgts_map(map_keys(lifts_m), lifts_m, {}) if al_truthy(has_lifts) else None)
                return xa_air_opt_jt_apply(blocks, 0, nb, xa_air_opt_jt_group(oks, {}), (lifts_m if al_truthy(has_lifts) else None), ltgt_m, None)

# Pure read-only AIR-H opcodes eligible for first-instruction Partial Redundancy Elimination across a join.
def xa_air_opt_h_pre_op_p(op):
    return (
        al_equal(op, "h.str.byte") or
        (
            al_equal(op, "h.str.len") or
            (al_equal(op, "h.vec.len") or (al_equal(op, "h.car") or al_equal(op, "h.cdr")))
        )
    )

# Classifies every predecessor of candidate join `s` into HIT `(p . (pref . vhit))` or MISS `(p . (pref . iargs))`.
# Returns `(hits . misses)` or nil if any predecessor cannot be safely rewritten.
def xa_air_opt_h_pre_classify(preds, sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, hits, misses):
    if (preds is None):
        return cons(hits, misses)
    else:
        p = head(preds)
        st = exit_m.get(p)
        pref = (None if (st is None) else xa_air_opt_jt_edge_ref(al_vec_ref(blocks, p), sname))
        if (pref is None):
            return None
        else:
            pargs = xa_air_v_op_arg2(pref)
            if (not al_num_eq(xa_list_len(pargs), npar)):
                return None
            else:
                sig = xa_air_opt_jt_bind_params(sparams, pargs, None)
                iargs = xa_air_opt_jt_subst_args(iargs0, sig)
                key = xa_air_opt_gvn_key(op, iargs, attrs, True, valtbl)
                hit = (None if (key is None) else head(st)[0].get(key))
                if (pairp(hit) and
                    al_truthy(xa_air_type_eq_p(dty, nth(1, hit))) and
                    ((f0 is None) or al_equal(f0, nth(2, hit)))):
                    return xa_air_opt_h_pre_classify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, cons([p, pref, head(hit)], hits), misses)
                else:
                    return xa_air_opt_h_pre_classify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, hits, cons([p, pref, iargs], misses))

# Checks that no predecessor in `preds` is the PRE split block `s` itself or was already touched by an
# earlier insertion, which is what makes inserting into every missing predecessor safe.
def xa_air_opt_h_pre_preds_ok_p(preds, s, touched):
    if (preds is None):
        return True
    elif (al_num_eq(head(preds), s) or (head(preds) in touched)):
        return None
    else:
        return xa_air_opt_h_pre_preds_ok_p(tail(preds), s, touched)

# Marks every predecessor id in `preds` in `touched`.
def xa_air_opt_h_pre_mark(preds, touched):
    if (preds is None):
        return touched
    else:
        return xa_air_opt_h_pre_mark(tail(preds), map_put(touched, head(preds), True))

# Slices instructions `i..n` of `insts` into a fresh vector (dropping instruction 0 after PRE).
def xa_air_opt_h_pre_drop0(insts, i, n, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_h_pre_drop0(insts, al_wrap((i + 1)), n, cons(al_vec_ref(insts, i), acc))

# Records terminator rewrites for every HIT predecessor of a PRE join (appending `(var vhit)` to the edge args).
def xa_air_opt_h_pre_hit_reps(hits, sname, grp):
    if (hits is None):
        return grp
    else:
        h = head(hits)
        ph = nth(0, h)
        nargs = xa_append_fast(xa_air_v_op_arg2(nth(1, h)), [[sym("var"), nth(2, h)]])
        nref = [sym("blk-ref"), sname, nargs]
        return xa_air_opt_h_pre_hit_reps(tail(hits), sname, map_put(grp, ph, cons(cons(sname, nref), grp.get(ph))))

# Scans joins `b..nb` for first-instruction read-only PRE candidates with >= 1 HIT pred and exactly 1 MISS pred.
def xa_air_opt_h_pre_scan(blocks, b, nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id):
    if (b >= nb):
        return [grp, mod_s, reverse(new_blks)]
    else:
        blk = al_vec_ref(blocks, b)
        sparams = xa_air_blk_params(blk)
        insts = xa_air_blk_insts(blk)
        sattrs = xa_air_blk_attrs(blk)
        preds = (
            pred_m.get(b)
            if ((b > 0) and
                pairp(sparams) and
                (al_len(insts) > 0) and
                (not (b in touched)) and
                (not al_truthy(xa_air_opt_tags_has_p(sattrs, "handler"))) and
                (not al_truthy(xa_air_opt_tags_has_p(sattrs, "loop-header"))))
            else None
        )
        if (not (pairp(preds) and
            pairp(tail(preds)) and
            al_truthy(xa_air_opt_h_pre_preds_ok_p(preds, b, touched)))):
            return xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
        else:
            ins0 = insts[0]
            op0 = xa_air_inst_op(ins0)
            op = (op0 if stringp(op0) else str(op0))
            dsts = xa_air_inst_dsts(ins0)
            f0 = xa_air_inst_facts(ins0)
            attrs = xa_air_inst_attrs(ins0)
            iargs0 = xa_air_inst_args(ins0)
            sig_chk = xa_air_opt_jt_bind_params(sparams, sparams, None)
            if (not (pairp(dsts) and
                (tail(dsts) is None) and
                al_truthy(xa_air_opt_h_pre_op_p(op)) and
                al_truthy(xa_air_opt_jt_args_bound_p(iargs0, sig_chk)) and
                ((f0 is None) or
                    (not (al_truthy(xa_air_opt_tags_has_p(f0, "unique")) or
                        al_truthy(xa_air_opt_tags_has_p(f0, "young"))))) and
                (not al_truthy(xa_air_opt_gvn_special_attrs_p(attrs))))):
                return xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
            else:
                dst0 = head(dsts)
                d0 = xa_air_v_dst_name(dst0)
                dty = xa_air_v_dst_type(dst0)
                sname = xa_air_blk_name(blk)
                cls = xa_air_opt_h_pre_classify(preds, sname, sparams, xa_list_len(sparams), op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, None, None)
                if ((cls is None) or (head(cls) is None) or (tail(cls) is None) or (not (tail(tail(cls)) is None))):
                    return xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
                else:
                    hits = head(cls)
                    miss = head(tail(cls))
                    pm = nth(0, miss)
                    pm_ref = nth(1, miss)
                    pm_iargs = nth(2, miss)
                    pre_name = ("__pre_" + str(b) + "_" + str(pm))
                    nd0 = (d0 + "__pre_" + str(pm))
                    if ((pre_name in blkidx) or (not (xa_air_v_val_entry(nd0, valtbl) is None))):
                        return xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
                    else:
                        pre_ins = xa_air_mk_inst([[nd0, dty]], op, pm_iargs, f0, xa_air_inst_src(ins0), attrs)
                        pre_args = xa_append_fast(xa_air_v_op_arg2(pm_ref), [[sym("var"), nd0]])
                        pre_term = xa_air_mk_term("jump", [[sym("blk-ref"), sname, pre_args]], xa_air_inst_src(ins0), None)
                        pre_blk = xa_air_mk_blk(next_id, pre_name, None, [pre_ins], pre_term, None)
                        new_par = ([d0, dty] if (f0 is None) else [d0, dty, f0])
                        s_nblk = xa_air_mk_blk(
                            xa_air_blk_id(blk),
                            sname,
                            xa_append_fast(sparams, [new_par]),
                            xa_air_opt_h_pre_drop0(insts, 1, al_len(insts), None),
                            xa_air_blk_term(blk),
                            sattrs
                        )
                        grp1 = xa_air_opt_h_pre_hit_reps(hits, sname, grp)
                        grp2 = map_put(grp1, pm, cons(cons(sname, [sym("blk-ref"), pre_name, None]), grp1.get(pm)))
                        touched1 = xa_air_opt_h_pre_mark(preds, map_put(touched, b, True))
                        return xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched1, grp2, map_put(mod_s, b, s_nblk), cons(pre_blk, new_blks), al_wrap((next_id + 1)))

# Rebuilds the block vector with PRE terminator rewrites, updated joins, and appended edge-split blocks.
def xa_air_opt_h_pre_apply(blocks, b, nb, grp, mod_s, new_blks, acc):
    if (b >= nb):
        return xa_air_list_to_vec(xa_append_fast(reverse(acc), new_blks))
    else:
        mblk = mod_s.get(b)
        blk = (al_vec_ref(blocks, b) if (mblk is None) else mblk)
        reps = grp.get(b)
        nblk = (
            blk
            if (reps is None)
            else (
                lambda term:
                    xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        xa_air_blk_insts(blk),
                        xa_air_mk_term(
                            xa_air_term_op(term),
                            xa_air_opt_jt_rewrite_args(xa_air_term_args(term), reps, None),
                            xa_air_term_src(term),
                            xa_air_term_attrs(term)
                        ),
                        xa_air_blk_attrs(blk)
                    )
            )(xa_air_blk_term(blk))
        )
        return xa_air_opt_h_pre_apply(blocks, al_wrap((b + 1)), nb, grp, mod_s, new_blks, cons(nblk, acc))

# Runs a fresh GVN pass after AIR-H jump threading and hoists partially redundant first-instruction
# immutable reads (`h.str.byte`/`h.str.len`/`h.vec.len`/`h.car`/`h.cdr`) off hot paths via single-edge splits.
def xa_air_opt_h_pre_after_jt(blocks, blkidx, valtbl, has_hnd):
    g = xa_air_opt_gvn_opt_aux(blocks, blkidx, None, True, valtbl, has_hnd, True)
    gb = nth(0, g)
    aux = nth(4, g)
    if (aux is None):
        return cons(gb, nth(1, g))
    else:
        nb = al_len(gb)
        pr = xa_air_opt_h_pre_scan(gb, 0, nb, blkidx, valtbl, nth(2, aux), nth(0, aux), {}, {}, {}, None, nb)
        if (nth(2, pr) is None):
            return cons(gb, nth(1, g))
        else:
            return cons(xa_air_opt_h_pre_apply(gb, 0, nb, nth(0, pr), nth(1, pr), nth(2, pr), None), True)

# GVN followed by one jump-threading pass over its dataflow facts; returns (blocks changed cfg-changed rpo-pair) like
# xa-air-opt-gvn-opt, with no RPO once edges were threaded. AIR-H reports the CFG change; AIR-L reports only GVN's
# own, so its callers skip re-running jump-thread cleanup (which finds nothing new there) yet still re-walk for pruning.
def xa_air_opt_gvn_jt(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p):
    g = xa_air_opt_gvn_opt_aux(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p)
    gb = nth(0, g)
    aux = nth(4, g)
    jb = (None if (aux is None) else xa_air_opt_jt(gb, blkidx, aux, hi, valtbl))
    if (jb is None):
        return [gb, nth(1, g), nth(2, g), nth(3, g)]
    elif al_truthy(hi):
        return [jb, True, True, None]
    else:
        return [jb, True, nth(2, g), None]

# Runs availability-driven GVN and branch folding; returns (blocks changed cfg-changed rpo-pair).
def xa_air_opt_gvn(blocks, blkidx, rr_opt, hi, valtbl):
    nb = al_len(blocks)
    return xa_air_opt_gvn_opt(blocks, blkidx, rr_opt, hi, valtbl, (None if (nb <= 1) else xa_air_opt_has_handler_p(blocks, 0, nb)), True)

# Records every incoming blk-ref edge count, and edge arguments only for blocks that declare block parameters.
def xa_air_opt_l_sc_add_edges_ops(args, blocks, blkidx, in_edges_m, in_cnt_m):
    if (args is None):
        return cons(in_edges_m, in_cnt_m)
    else:
        a = head(args)
        tag = (head(a) if pairp(a) else None)
        bref = (a if al_eq(tag, sym("blk-ref")) else (nth(2, a) if (al_eq(tag, sym("sw-arm")) and pairp(nth(2, a)) and al_eq(head(nth(2, a)), sym("blk-ref"))) else None))
        tid = (None if (bref is None) else blkidx.get(nth(1, bref)))
        if (tid is None):
            return xa_air_opt_l_sc_add_edges_ops(tail(args), blocks, blkidx, in_edges_m, in_cnt_m)
        else:
            prev_c = in_cnt_m.get(tid)
            nc = (1 if (prev_c is None) else al_wrap((prev_c + 1)))
            ne = (
                map_put(in_edges_m, tid, cons(nth(2, bref), in_edges_m.get(tid)))
                if pairp(xa_air_blk_params(al_vec_ref(blocks, tid)))
                else in_edges_m
            )
            return xa_air_opt_l_sc_add_edges_ops(tail(args), blocks, blkidx, ne, map_put(in_cnt_m, tid, nc))

# Marks abnormal targets from h.catch.enter or h.case instructions and flags blocks containing h.catch.enter.
def xa_air_opt_l_sc_scan_body_insts(insts, i, n, b, blkidx, abnormal_m, has_ce_m):
    if (i >= n):
        return cons(abnormal_m, has_ce_m)
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        if (al_equal(op, "h.catch.enter") or al_eq(op, sym("h.catch.enter"))):
            return xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, abnormal_m), map_put(has_ce_m, b, True))
        elif (al_equal(op, "h.case") or al_eq(op, sym("h.case"))):
            return xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, abnormal_m), has_ce_m)
        else:
            return xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, abnormal_m, has_ce_m)

# Scans reachable blocks in RPO to collect exact incoming edge lists/counts and abnormal/catch metadata.
def xa_air_opt_l_sc_scan_rpo(rpo, blocks, blkidx, scan_body_p, in_edges_m, in_cnt_m, abnormal_m, has_ce_m):
    if (rpo is None):
        return [in_edges_m, in_cnt_m, abnormal_m, has_ce_m]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        er = (
            cons(in_edges_m, in_cnt_m)
            if (term is None)
            else xa_air_opt_l_sc_add_edges_ops(xa_air_term_args(term), blocks, blkidx, in_edges_m, in_cnt_m)
        )
        br = (
            (
                lambda insts:
                    xa_air_opt_l_sc_scan_body_insts(insts, 0, al_len(insts), b, blkidx, abnormal_m, has_ce_m)
            )(xa_air_blk_insts(blk))
            if al_truthy(scan_body_p)
            else cons(abnormal_m, has_ce_m)
        )
        return xa_air_opt_l_sc_scan_rpo(tail(rpo), blocks, blkidx, scan_body_p, head(er), tail(er), head(br), tail(br))

# Checks whether a single fact on a block parameter is safely preserved when substituted with `rep-facts` at AIR-L:
# `"fix"` is always safe to drop; `("kind" K)` and `("tag" T)` require the exact fact on `rep-facts` (needed by atomic
# and offset-checked ops); all other facts (ownership, immutability, range, len-of, noescape, unknown) stay protected.
def xa_air_opt_l_sc_fact_compat_p(f, rep_facts):
    if al_equal(f, "fix"):
        return True
    elif (pairp(f) and (al_equal(head(f), "kind") or al_equal(head(f), "tag"))):
        return xa_air_opt_list_has_eq_p(rep_facts, f)
    else:
        return None

# Checks whether every fact in `facts` is preserved by `rep-facts` during AIR-L block-parameter elimination.
def xa_air_opt_l_sc_facts_compat_p(facts, rep_facts):
    if (facts is None):
        return True
    elif (not al_truthy(xa_air_opt_l_sc_fact_compat_p(head(facts), rep_facts))):
        return None
    else:
        return xa_air_opt_l_sc_facts_compat_p(tail(facts), rep_facts)

# Checks whether a single fact is an AIR-L candidate (safe to inspect against `rep-facts`).
def xa_air_opt_l_sc_droppable_fact_p(f):
    return (al_equal(f, "fix") or (pairp(f) and (al_equal(head(f), "kind") or al_equal(head(f), "tag"))))

# Checks whether a fact list carries any ownership, immutability, range, len-of, noescape, or unknown fact
# that is not guaranteed to be preserved when replacing a block parameter at AIR-L.
def xa_air_opt_l_sc_protected_fact_p(facts):
    if (facts is None):
        return None
    elif (not al_truthy(xa_air_opt_l_sc_droppable_fact_p(head(facts)))):
        return True
    else:
        return xa_air_opt_l_sc_protected_fact_p(tail(facts))

# Builds a membership set of a block's formal parameter names to prevent simultaneous-param substitution cycles.
def xa_air_opt_l_sc_bparam_set(bparams, acc):
    if (bparams is None):
        return acc
    else:
        return xa_air_opt_l_sc_bparam_set(tail(bparams), map_put(acc, xa_air_v_param_name(head(bparams)), True))

# Checks whether every incoming edge slot j passes either self (pname) or a single agreeing 'var name; returns rep or nil.
def xa_air_opt_l_sc_check_param(edges, j, pname, rep):
    if (edges is None):
        return rep
    else:
        arg = nth(j, head(edges))
        if (not al_eq(xa_air_v_op_tag(arg), sym("var"))):
            return None
        else:
            aname = xa_air_v_op_arg1(arg)
            if al_equal(aname, pname):
                return xa_air_opt_l_sc_check_param(tail(edges), j, pname, rep)
            elif (rep is None):
                return xa_air_opt_l_sc_check_param(tail(edges), j, pname, aname)
            elif al_equal(rep, aname):
                return xa_air_opt_l_sc_check_param(tail(edges), j, pname, rep)
            else:
                return None

# Inspects one block's parameters for trivial single-pred or loop-invariant SSA definitions; returns (kept mask subst any-drop).
# Path-compresses rep through subst so long trivial chains always resolve in 1 hop, and rejects immutable/const/unique/young reps.
def xa_air_opt_l_sc_params_loop(bparams, j, edges, bp_set, b_rpo, rpo_num, valtbl, orig_blocks, kept_acc, mask_acc, subst, any_drop):
    if (bparams is None):
        return [reverse(kept_acc), reverse(mask_acc), subst, any_drop]
    else:
        p = head(bparams)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        pfacts = xa_air_v_param_facts(p)
        vfacts = xa_air_v_val_facts(pname, valtbl)
        rep = (
            None
            if (al_truthy(xa_air_opt_l_sc_protected_fact_p(pfacts)) or
                al_truthy(xa_air_opt_l_sc_protected_fact_p(vfacts)))
            else xa_air_opt_l_sc_check_param(edges, j, pname, None)
        )
        root_op = (
            xa_air_opt_subst_resolve([sym("var"), rep], subst, 0)
            if ((not (rep is None)) and (not (rep in bp_set)))
            else None
        )
        root_nm = (head(tail(root_op)) if (pairp(root_op) and al_eq(head(root_op), sym("var"))) else None)
        ve = (valtbl.get(root_nm) if ((not (root_nm is None)) and (not (root_nm in bp_set))) else None)
        def_rpo = (None if (ve is None) else xa_air_opt_rn_get(rpo_num, nth(3, ve)))
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((not al_truthy(xa_air_opt_tags_has_p(nth(2, ve), "unique")))) and
                                    (
                                        al_bool((not al_truthy(xa_air_opt_tags_has_p(nth(2, ve), "young")))) and
                                        al_bool((not al_truthy(xa_air_v_val_immutable_p(root_nm, valtbl, orig_blocks))))
                                    )
                                )
                                if al_truthy(xa_air_opt_l_sc_facts_compat_p(vfacts, nth(2, ve)))
                                else None
                            )
                            if al_truthy(xa_air_opt_l_sc_facts_compat_p(pfacts, nth(2, ve)))
                            else None
                        )
                        if al_truthy(xa_air_type_eq_p(pty, nth(1, ve)))
                        else None
                    )
                    if (def_rpo < b_rpo)
                    else None
                )
                if (not (def_rpo is None))
                else None
            )
            if (not (ve is None))
            else None
        )
        if al_truthy(ok):
            return xa_air_opt_l_sc_params_loop(tail(bparams), al_wrap((j + 1)), edges, bp_set, b_rpo, rpo_num, valtbl, orig_blocks, kept_acc, cons(None, mask_acc), map_put(subst, pname, root_op), True)
        else:
            return xa_air_opt_l_sc_params_loop(tail(bparams), al_wrap((j + 1)), edges, bp_set, b_rpo, rpo_num, valtbl, orig_blocks, cons(p, kept_acc), cons(True, mask_acc), subst, any_drop)

# Collects all trivial and loop-invariant block parameters across reachable non-entry, non-handler blocks.
def xa_air_opt_l_sc_find_elim(rpo, blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst):
    if (rpo is None):
        return [drop_m, new_bp_m, subst]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        bparams = xa_air_blk_params(blk)
        if (al_num_eq(b, 0) or
            (bparams is None) or
            (b in abnormal_m) or
            al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))):
            return xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
        else:
            edges = in_edges_m.get(b)
            if (edges is None):
                return xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
            else:
                bp_set = xa_air_opt_l_sc_bparam_set(bparams, {})
                pr = xa_air_opt_l_sc_params_loop(bparams, 0, edges, bp_set, xa_air_opt_rn_get(rpo_num, b), rpo_num, valtbl, orig_blocks, None, None, subst, None)
                if (nth(3, pr) is None):
                    return xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
                else:
                    return xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, map_put(drop_m, xa_air_blk_name(blk), nth(1, pr)), map_put(new_bp_m, b, nth(0, pr)), nth(2, pr))

# Filters a block-reference argument list according to a boolean keep-mask.
def xa_air_opt_l_sc_filter_mask(args, mask, acc):
    if ((args is None) or (mask is None)):
        return reverse(acc)
    else:
        return xa_air_opt_l_sc_filter_mask(tail(args), tail(mask), (cons(head(args), acc) if al_truthy(head(mask)) else acc))

# Strips eliminated parameter slots from a single 'blk-ref operand without self-recursion.
def xa_air_opt_l_sc_strip_blkref(opnd, drop_m):
    if (pairp(opnd) and al_eq(head(opnd), sym("blk-ref"))):
        mask = drop_m.get(nth(1, opnd))
        if (mask is None):
            return opnd
        else:
            return [sym("blk-ref"), nth(1, opnd), xa_air_opt_l_sc_filter_mask(nth(2, opnd), mask, None)]
    else:
        return opnd

# Strips eliminated parameter slots from a single 'blk-ref or 'sw-arm operand.
def xa_air_opt_l_sc_strip_op(opnd, drop_m):
    if (not pairp(opnd)):
        return opnd
    else:
        tag = head(opnd)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_opt_l_sc_strip_blkref(opnd, drop_m)
        elif al_eq(tag, sym("sw-arm")):
            bref = nth(2, opnd)
            nbref = xa_air_opt_l_sc_strip_blkref(bref, drop_m)
            if al_eq(nbref, bref):
                return opnd
            else:
                return [sym("sw-arm"), nth(1, opnd), nbref]
        else:
            return opnd

# Strips eliminated parameter slots across a terminator's operand list, preserving identity when unchanged.
def xa_air_opt_l_sc_strip_ops(ops, drop_m, acc, chg):
    if (ops is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        o0 = head(ops)
        o1 = xa_air_opt_l_sc_strip_op(o0, drop_m)
        return xa_air_opt_l_sc_strip_ops(tail(ops), drop_m, cons(o1, acc), (chg if al_truthy(chg) else al_bool((not al_eq(o0, o1)))))

# Rewrites a terminator's blk-ref argument lists to match stripped target block parameters.
def xa_air_opt_l_sc_strip_term(term, drop_m):
    if ((term is None) or al_num_eq(al_len(drop_m), 0)):
        return term
    else:
        args = xa_air_term_args(term)
        nargs = xa_air_opt_l_sc_strip_ops(args, drop_m, None, None)
        if (nargs is None):
            return term
        else:
            return xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))

# Applies eliminated block params, stripped edge args, and transitive substitutions across reachable blocks.
def xa_air_opt_l_sc_apply_rpo(rpo, blocks, drop_m, new_bp_m, subst, blks_m):
    if (rpo is None):
        return blks_m
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        has_nbp = al_bool((b in new_bp_m))
        bp1 = (new_bp_m.get(b) if al_truthy(has_nbp) else xa_air_blk_params(blk))
        insts0 = xa_air_blk_insts(blk)
        insts1 = xa_air_opt_subst_insts_if_changed(insts0, 0, al_len(insts0), subst)
        term0 = xa_air_blk_term(blk)
        term1 = xa_air_opt_l_sc_strip_term(term0, drop_m)
        term2 = xa_air_opt_subst_term(term1, subst)
        nblks_m = (
            map_put(blks_m, b, xa_air_mk_blk(b, xa_air_blk_name(blk), bp1, insts1, term2, xa_air_blk_attrs(blk)))
            if (al_truthy(has_nbp) or (not al_eq(insts1, insts0)) or (not al_eq(term2, term0)))
            else blks_m
        )
        return xa_air_opt_l_sc_apply_rpo(tail(rpo), blocks, drop_m, new_bp_m, subst, nblks_m)

# Looks up a block's latest version from an edit overlay map or falls back to the original block vector.
def xa_air_opt_l_sc_blk_at(b, blocks, blks_m):
    eb = blks_m.get(b)
    if (eb is None):
        return al_vec_ref(blocks, b)
    else:
        return eb

# Checks whether target block tblk has compatible attributes for merging into a predecessor with cold flag cur-cold.
def xa_air_opt_l_sc_merge_attrs_ok_p(tattrs, cur_cold):
    return (
        True
        if (tattrs is None)
        else (
            (
                (xa_air_opt_tags_has_p(tattrs, "cold") if (tail(tattrs) is None) else None)
                if pairp(tattrs)
                else None
            )
            if al_truthy(cur_cold)
            else None
        )
    )

# Checks whether a block's first instruction is a pinned op (such as h.refine) that must stay in the leading prefix.
def xa_air_opt_l_sc_starts_pinned_p(insts):
    if (al_len(insts) <= 0):
        return None
    else:
        op = xa_air_inst_op(insts[0])
        opstr = (op if stringp(op) else str(op))
        info = xa_air_op_info(opstr)
        return (al_bool((not (info is None))) and al_bool((not al_num_eq((nth(5, info) & 4), 0))))

# Checks if a terminator is a parameterless unconditional jump and returns its target block ID, or nil.
def xa_air_opt_l_sc_jump_target_id(term, blkidx):
    if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "jump")):
        targs = xa_air_term_args(term)
        if (pairp(targs) and
            (tail(targs) is None) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
            (xa_air_v_op_arg2(head(targs)) is None)):
            return blkidx.get(xa_air_v_op_arg1(head(targs)))
        else:
            return None
    else:
        return None

# Follows a chain of single-predecessor parameterless unconditional jumps from head block b, absorbing each target.
def xa_air_opt_l_sc_merge_chain(b, cur_term, cur_cold, cur_has_ce, rev_acc, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, absorbed, merged_any):
    tid = (None if al_truthy(cur_has_ce) else xa_air_opt_l_sc_jump_target_id(cur_term, blkidx))
    if ((tid is None) or
        al_num_eq(tid, 0) or
        al_num_eq(tid, b) or
        (tid in absorbed) or
        (tid in abnormal_m) or
        (not al_equal(in_cnt_m.get(tid), 1))):
        return [rev_acc, cur_term, absorbed, merged_any]
    else:
        tblk = xa_air_opt_l_sc_blk_at(tid, blocks, blks_m)
        tparams = xa_air_blk_params(tblk)
        tattrs = xa_air_blk_attrs(tblk)
        ti = xa_air_blk_insts(tblk)
        pred_nonempty = (
            pairp(rev_acc)
            if al_truthy(merged_any)
            else al_bool((al_len(xa_air_blk_insts(xa_air_opt_l_sc_blk_at(b, blocks, blks_m))) > 0))
        )
        if ((not (tparams is None)) or
            (not al_truthy(xa_air_opt_l_sc_merge_attrs_ok_p(tattrs, cur_cold))) or
            (al_truthy(pred_nonempty) and al_truthy(xa_air_opt_l_sc_starts_pinned_p(ti)))):
            return [rev_acc, cur_term, absorbed, merged_any]
        else:
            base_rev = (
                rev_acc
                if al_truthy(merged_any)
                else (
                    lambda bi:
                        xa_air_opt_vec_to_rev_list(bi, 0, al_len(bi), None)
                )(xa_air_blk_insts(xa_air_opt_l_sc_blk_at(b, blocks, blks_m)))
            )
            nrev = xa_air_opt_vec_to_rev_list(ti, 0, al_len(ti), base_rev)
            return xa_air_opt_l_sc_merge_chain(b, xa_air_blk_term(tblk), cur_cold, al_bool((tid in has_ce_m)), nrev, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, map_put(absorbed, tid, True), True)

# Merges single-predecessor unconditional-jump blocks in forward RPO order (always starting at chain heads).
def xa_air_opt_l_sc_merge_rpo(rpo, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, merged_m, absorbed):
    if (rpo is None):
        return cons(merged_m, absorbed)
    else:
        b = head(rpo)
        if (b in absorbed):
            return xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, merged_m, absorbed)
        else:
            blk = xa_air_opt_l_sc_blk_at(b, blocks, blks_m)
            cold_p = xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "cold")
            mc = xa_air_opt_l_sc_merge_chain(b, xa_air_blk_term(blk), cold_p, al_bool((b in has_ce_m)), None, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, absorbed, None)
            if (nth(3, mc) is None):
                return xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, merged_m, absorbed)
            else:
                nblk = xa_air_mk_blk(
                    b,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_list_to_vec(reverse(nth(0, mc))),
                    nth(1, mc),
                    xa_air_blk_attrs(blk)
                )
                return xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, map_put(merged_m, b, nblk), nth(2, mc))

# Compacts surviving reachable, non-absorbed blocks contiguously from 0 while recording old-to-new IDs and blkidx.
def xa_air_opt_l_sc_compact_loop(blocks, b, nb, rpo_num, blks_m, merged_m, absorbed, next_id, acc, blkidx, id_map):
    if (b >= nb):
        return [xa_air_list_to_vec(reverse(acc)), blkidx, id_map]
    elif ((al_num_eq(b, 0) or al_truthy(xa_air_opt_rn_has(rpo_num, b))) and (not (b in absorbed))):
        mb = merged_m.get(b)
        blk0 = (mb if (not (mb is None)) else xa_air_opt_l_sc_blk_at(b, blocks, blks_m))
        bname = xa_air_blk_name(blk0)
        nblk = (
            blk0
            if al_num_eq(xa_air_blk_id(blk0), next_id)
            else xa_air_mk_blk(
                next_id,
                bname,
                xa_air_blk_params(blk0),
                xa_air_blk_insts(blk0),
                xa_air_blk_term(blk0),
                xa_air_blk_attrs(blk0)
            )
        )
        return xa_air_opt_l_sc_compact_loop(blocks, al_wrap((b + 1)), nb, rpo_num, blks_m, merged_m, absorbed, al_wrap((next_id + 1)), cons(nblk, acc), map_put(blkidx, bname, next_id), (None if (id_map is None) else map_put(id_map, b, next_id)))
    else:
        return xa_air_opt_l_sc_compact_loop(blocks, al_wrap((b + 1)), nb, rpo_num, blks_m, merged_m, absorbed, next_id, acc, blkidx, id_map)

# Recognizes a plain scalar instruction whose only destination is the requested SSA name.
# local
def xa_air_opt_l_guard_def_p(ins, name, op, ty):
    ds = xa_air_inst_dsts(ins)
    return (
        pairp(ds) and
        (
            al_bool((tail(ds) is None)) and
            (
                al_equal(xa_air_v_dst_name(head(ds)), name) and
                (
                    al_equal(xa_air_v_dst_type(head(ds)), ty) and
                    (
                        al_equal(xa_air_inst_op(ins), op) and
                        (al_bool((xa_air_inst_facts(ins) is None)) and al_bool((xa_air_inst_attrs(ins) is None)))
                    )
                )
            )
        )
    )

# Visits a nil-first list loop as pair-first instead. Only the two pure tag-test instructions move;
# an exact nil test still distinguishes the normal loop exit from the original improper-list error.
# local
def xa_air_opt_l_pair_first(blocks, blkidx, in_cnt, valtbl):
    p = al_at(blocks, 0)
    pi = xa_air_blk_insts(p)
    pn = al_len(pi)
    pt = xa_air_blk_term(p)
    if ((pn >= 2) and
        al_equal(xa_air_term_op(pt), "br") and
        (xa_air_term_attrs(pt) is None) and
        al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(p), "loop-header"))):
        pa = xa_air_term_args(pt)
        nil_test = al_at(pi, al_wrap((pn - 1)))
        n = (
            xa_air_opt_l_kgf_var_imm(xa_air_inst_args(nil_test))
            if (al_eq(xa_air_v_op_tag(head(pa)), sym("var")) and
                al_truthy(xa_air_opt_l_guard_def_p(nil_test, xa_air_v_op_arg1(head(pa)), "l.eq", "b1")))
            else None
        )
        second = nth(2, pa)
        sid = (
            blkidx.get(xa_air_v_op_arg1(second))
            if (pairp(n) and al_equal(tail(n), 7) and (xa_air_v_op_arg2(second) is None))
            else None
        )
        if ((not (sid is None)) and (sid > 0) and al_equal(in_cnt.get(sid), 1)):
            s = al_at(blocks, sid)
            si = xa_air_blk_insts(s)
            st = xa_air_blk_term(s)
            if ((al_num_eq(al_len(si), 2) or al_num_eq(al_len(si), 3)) and
                (xa_air_blk_params(s) is None) and
                (xa_air_blk_attrs(s) is None) and
                al_equal(xa_air_term_op(st), "br") and
                (xa_air_term_attrs(st) is None)):
                return xa_air_opt_l_pair_first_rewrite(p, pi, pn, pa, n, s, si, st, blocks, blkidx, valtbl, nil_test)
            else:
                return None
        else:
            return None
    else:
        return None

# Hoist `word & 7 == 1` past `word == 7`, moving the original nil comparison
# only when its old terminator is the sole user.
# local
def xa_air_opt_l_pair_first_rewrite(p, pi, pn, pa, n, s, si, st, blocks, blkidx, valtbl, nil_test):
    sn = al_len(si)
    ma = al_at(si, al_wrap((sn - 2)))
    te = al_at(si, al_wrap((sn - 1)))
    sa = xa_air_term_args(st)
    m = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(ma))
    c = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(te))
    err = nth(2, sa)
    err_id = blkidx.get(xa_air_v_op_arg1(err))
    if (pairp(m) and
        al_equal(tail(m), 7) and
        pairp(c) and
        al_equal(tail(c), 1) and
        al_truthy((
            al_equal(head(m), head(n))
            if al_num_eq(sn, 2)
            else (
                lambda v, pv:
                    (
                        (
                            al_equal(xa_air_inst_args(v), xa_air_inst_args(pv))
                            if al_truthy(xa_air_opt_l_guard_def_p(pv, head(n), "l.val.bits", "i64"))
                            else None
                        )
                        if al_truthy(xa_air_opt_l_guard_def_p(v, head(m), "l.val.bits", "i64"))
                        else None
                    )
            )(al_at(si, 0), al_at(pi, al_wrap((pn - 2))))
        )) and
        al_equal(xa_air_v_val_type(head(n), valtbl), "i64") and
        al_truthy(xa_air_opt_l_guard_def_p(ma, head(c), "l.and", "i64")) and
        al_eq(xa_air_v_op_tag(head(sa)), sym("var")) and
        al_truthy(xa_air_opt_l_guard_def_p(te, xa_air_v_op_arg1(head(sa)), "l.eq", "b1")) and
        (not (err_id is None)) and
        (err_id > 0) and
        al_truthy((
            lambda b:
                (
                    al_bool(al_num_eq(al_len(xa_air_blk_insts(b)), 0)) and
                    (
                        al_equal(xa_air_term_op(xa_air_blk_term(b)), "trap") and
                        al_equal(xa_air_term_args(xa_air_blk_term(b)), [[sym("imm-sym"), "pair"]])
                    )
                )
        )(al_at(blocks, err_id))) and
        al_truthy((
            lambda name:
                al_equal((xa_air_opt_l_fd_count_want(blocks, 0, al_len(blocks), map_put({}, name, True), {})).get(name), 1)
        )(xa_air_v_op_arg1(head(pa))))):
        src = xa_air_term_src(st)
        si1 = [nil_test]
        pi1 = xa_air_list_to_vec(reverse(xa_air_opt_vec_to_rev_list(si, 0, sn, xa_air_opt_vec_to_rev_list(pi, 0, al_wrap((pn - 1)), None))))
        pt1 = xa_air_mk_term("br", [head(sa), nth(1, sa), nth(2, pa)], src, None)
        st1 = xa_air_mk_term("br", [head(pa), nth(1, pa), err], src, None)
        p1 = xa_air_mk_blk(0, xa_air_blk_name(p), xa_air_blk_params(p), pi1, pt1, xa_air_blk_attrs(p))
        s1 = xa_air_mk_blk(xa_air_blk_id(s), xa_air_blk_name(s), None, si1, st1, ["cold"])
        return map_put(map_put({}, 0, p1), xa_air_blk_id(s), s1)
    else:
        return None

# Runs AIR-L trivial/loop-invariant block-parameter elimination, single-predecessor jump block merging,
# and unreachable-block compaction; returns (blocks blkidx changed rpo-pair).
def xa_air_opt_l_simp_cfg_core(blocks, orig_blocks, blkidx, valtbl, rr_opt, has_hnd, has_hcase):
    nb = al_len(blocks)
    if (nb <= 1):
        return [blocks, blkidx, None, (cons([0], map_put({}, 0, 0)) if al_num_eq(nb, 1) else None)]
    else:
        rr = (xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) if (rr_opt is None) else rr_opt)
        rpo = head(rr)
        rpo_num = tail(rr)
        sc = xa_air_opt_l_sc_scan_rpo(rpo, blocks, blkidx, (has_hnd if al_truthy(has_hnd) else has_hcase), {}, {}, {}, {})
        in_edges_m = nth(0, sc)
        in_cnt_m = nth(1, sc)
        abnormal_m = nth(2, sc)
        has_ce_m = nth(3, sc)
        rw = (
            None
            if (al_truthy(has_hnd) or al_truthy(has_hcase))
            else xa_air_opt_l_pair_first(blocks, blkidx, in_cnt_m, valtbl)
        )
        bs = (blocks if (rw is None) else xa_air_opt_h_merge_blks(blocks, 0, nb, rw, None))
        rr1 = (rr if (rw is None) else xa_air_opt_blks_rpo_opt(bs, blkidx, None))
        rpo1 = head(rr1)
        rn1 = tail(rr1)
        el = xa_air_opt_l_sc_find_elim(rpo1, bs, orig_blocks, in_edges_m, abnormal_m, rn1, valtbl, {}, {}, {})
        drop_m = nth(0, el)
        new_bp_m = nth(1, el)
        subst = nth(2, el)
        blks_m = (
            {}
            if al_num_eq(al_len(drop_m), 0)
            else xa_air_opt_l_sc_apply_rpo(rpo1, bs, drop_m, new_bp_m, subst, {})
        )
        mr = xa_air_opt_l_sc_merge_rpo(rpo1, bs, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, {}, {})
        merged_m = head(mr)
        absorbed = tail(mr)
        has_unreach = al_bool((xa_air_opt_rn_count(rn1) < nb))
        if (al_num_eq(al_len(drop_m), 0) and
            al_num_eq(al_len(merged_m), 0) and
            (not al_truthy(has_unreach))):
            return [bs, blkidx, al_bool((not (rw is None))), rr1]
        else:
            cp = xa_air_opt_l_sc_compact_loop(bs, 0, nb, rn1, blks_m, merged_m, absorbed, 0, None, {}, xa_air_opt_idm_init(nb))
            nblks = nth(0, cp)
            nblkidx = nth(1, cp)
            id_map = xa_air_opt_idm_table(nb, rn1, absorbed, nth(2, cp))
            nrpo = xa_air_opt_remap_rpo(rpo1, id_map, None)
            nrpo_num = xa_air_opt_rpo_rank(nrpo, al_len(nblks))
            return [nblks, nblkidx, True, cons(nrpo, nrpo_num)]

# Extracts `(cond-var h-id c-id)` from a 0-arg `br` terminator between two distinct non-self blocks, else nil.
def xa_air_opt_l_fd_br(blk, b, blkidx):
    term = xa_air_blk_term(blk)
    if ((term is None) or
        (not al_equal((lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(term)), "br"))):
        return None
    else:
        targs = xa_air_term_args(term)
        c = nth(0, targs)
        tr = nth(1, targs)
        fr = nth(2, targs)
        if (al_eq(xa_air_v_op_tag(c), sym("var")) and
            al_eq(xa_air_v_op_tag(tr), sym("blk-ref")) and
            (xa_air_v_op_arg2(tr) is None) and
            al_eq(xa_air_v_op_tag(fr), sym("blk-ref")) and
            (xa_air_v_op_arg2(fr) is None)):
            hi = blkidx.get(xa_air_v_op_arg1(tr))
            ci = blkidx.get(xa_air_v_op_arg1(fr))
            if ((not (hi is None)) and
                (not (ci is None)) and
                (not al_num_eq(hi, ci)) and
                (not al_num_eq(hi, b)) and
                (not al_num_eq(ci, b)) and
                (hi > 0) and
                (ci > 0)):
                return [xa_air_v_op_arg1(c), hi, ci]
            else:
                return None
        else:
            return None

# Extracts `(tgt-id . edge-args)` from an unconditional `jump` terminator, else nil.
def xa_air_opt_l_fd_jump(blk, blkidx):
    term = xa_air_blk_term(blk)
    if ((term is None) or
        (not al_equal((lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(term)), "jump"))):
        return None
    else:
        r = head(xa_air_term_args(term))
        if al_eq(xa_air_v_op_tag(r), sym("blk-ref")):
            tid = blkidx.get(xa_air_v_op_arg1(r))
            if ((not (tid is None)) and (tid > 0)):
                return cons(tid, xa_air_v_op_arg2(r))
            else:
                return None
        else:
            return None

# Fast zero-map probe checking whether any block in `blocks` starts two consecutive diamond shapes
# `P->(h1,c1)->j1->(h2,c2)->j2` whose join `j1` has at most 3 instructions.
def xa_air_opt_l_fd_has_cand_p(blocks, b, nb, blkidx):
    if (b >= nb):
        return None
    else:
        br1 = xa_air_opt_l_fd_br(al_vec_ref(blocks, b), b, blkidx)
        if (br1 is None):
            return xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
        else:
            j1a = xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(1, br1)), blkidx)
            j1b = (None if (j1a is None) else xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(2, br1)), blkidx))
            if ((not (j1b is None)) and al_num_eq(head(j1a), head(j1b))):
                bj1 = al_vec_ref(blocks, head(j1a))
                br2 = (xa_air_opt_l_fd_br(bj1, head(j1a), blkidx) if (al_len(xa_air_blk_insts(bj1)) <= 3) else None)
                if (br2 is None):
                    return xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
                else:
                    j2a = xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(1, br2)), blkidx)
                    j2b = (None if (j2a is None) else xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(2, br2)), blkidx))
                    if ((not (j2b is None)) and al_num_eq(head(j2a), head(j2b))):
                        return True
                    else:
                        return xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
            else:
                return xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)

# Tail-recursive counting worklist: `ops` is the operand list being scanned and `rest` the stack of operand lists
# suspended at a nested blk-ref or sw-arm, keeping the nested walk free of non-tail direct self-recursion.
def xa_air_opt_l_fd_use_ops_wl(ops, rest, want, um):
    if (ops is None):
        if (rest is None):
            return um
        else:
            return xa_air_opt_l_fd_use_ops_wl(head(rest), tail(rest), want, um)
    else:
        o = head(ops)
        tg = (head(o) if pairp(o) else None)
        if al_eq(tg, sym("var")):
            nm = nth(1, o)
            if ((not (want is None)) and (not (nm in want))):
                return xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, um)
            else:
                c = um.get(nm)
                return xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, map_put(um, nm, (1 if (c is None) else al_wrap((c + 1)))))
        elif al_eq(tg, sym("blk-ref")):
            return xa_air_opt_l_fd_use_ops_wl(nth(2, o), cons(tail(ops), rest), want, um)
        elif (al_eq(tg, sym("sw-arm")) and pairp(nth(2, o)) and al_eq(head(nth(2, o)), sym("blk-ref"))):
            return xa_air_opt_l_fd_use_ops_wl(nth(2, nth(2, o)), cons(tail(ops), rest), want, um)
        else:
            return xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, um)

# Increments SSA var use counts in `um` for an operand list (only for vars in `want` when `want` is non-nil).
def xa_air_opt_l_fd_use_ops(ops, want, um):
    return xa_air_opt_l_fd_use_ops_wl(ops, None, want, um)

# Records canonical unattributed `l.eq`/`l.ne` definitions in `eq-m` across one block's instructions.
def xa_air_opt_l_fd_scan_eq(insts, i, n, eq_m):
    if (i >= n):
        return eq_m
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        eq1 = (
            (
                lambda k:
                    (eq_m if (k is None) else map_put(eq_m, xa_air_v_dst_name(head(dsts)), k))
            )(xa_air_opt_gvn_test_key(op, nth(0, args), nth(1, args)))
            if (pairp(dsts) and
                (tail(dsts) is None) and
                (xa_air_inst_attrs(ins) is None) and
                (al_equal(op, "l.eq") or al_equal(op, "l.ne")) and
                pairp(args) and
                pairp(tail(args)))
            else eq_m
        )
        return xa_air_opt_l_fd_scan_eq(insts, al_wrap((i + 1)), n, eq1)

# Adds single-dst names of `insts` to `want` so global use counting ignores unrelated SSA variables.
def xa_air_opt_l_fd_add_want(insts, i, n, want):
    if (i >= n):
        return want
    else:
        dsts = xa_air_inst_dsts(al_vec_ref(insts, i))
        return xa_air_opt_l_fd_add_want(insts, al_wrap((i + 1)), n, (
            map_put(want, xa_air_v_dst_name(head(dsts)), True)
            if (pairp(dsts) and (tail(dsts) is None))
            else want
        ))

# Counts incoming terminator edges into each block id.
def xa_air_opt_l_fd_incnt_ops(ops, blkidx, ic):
    if (ops is None):
        return ic
    else:
        o = head(ops)
        tg = (head(o) if pairp(o) else None)
        bref = (o if al_eq(tg, sym("blk-ref")) else (nth(2, o) if (al_eq(tg, sym("sw-arm")) and pairp(nth(2, o)) and al_eq(head(nth(2, o)), sym("blk-ref"))) else None))
        tid = (None if (bref is None) else blkidx.get(nth(1, bref)))
        return xa_air_opt_l_fd_incnt_ops(tail(ops), blkidx, (
            ic
            if (tid is None)
            else (lambda c: map_put(ic, tid, (1 if (c is None) else al_wrap((c + 1)))))(ic.get(tid))
        ))

# Pass 1: builds `in-cnt-m` and `eq-def-m` across all blocks without counting unrelated SSA variable uses.
def xa_air_opt_l_fd_analyze1(blocks, b, nb, blkidx, ic, eq_m):
    if (b >= nb):
        return cons(ic, eq_m)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        targs = (None if (term is None) else xa_air_term_args(term))
        return xa_air_opt_l_fd_analyze1(blocks, al_wrap((b + 1)), nb, blkidx, xa_air_opt_l_fd_incnt_ops(targs, blkidx, ic), xa_air_opt_l_fd_scan_eq(insts, 0, al_len(insts), eq_m))

# Collects dst names of candidate diamond joins `j1` whose branch condition matches their predecessor diamond's,
# returning `(want . any-candidate)` so a 0-instruction `j1` still reports a candidate and fusion stays local.
def xa_air_opt_l_fd_collect_want(blocks, b, nb, blkidx, ic, eq_m, want, cand):
    if (b >= nb):
        return cons(want, cand)
    else:
        br1 = xa_air_opt_l_fd_br(al_vec_ref(blocks, b), b, blkidx)
        if (br1 is None):
            return xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)
        else:
            h1 = nth(1, br1)
            c1b = nth(2, br1)
            j1a = (
                xa_air_opt_l_fd_jump(al_vec_ref(blocks, h1), blkidx)
                if (al_equal(ic.get(h1), 1) and al_equal(ic.get(c1b), 1))
                else None
            )
            j1b = (None if (j1a is None) else xa_air_opt_l_fd_jump(al_vec_ref(blocks, c1b), blkidx))
            if ((not (j1b is None)) and al_num_eq(head(j1a), head(j1b)) and al_equal(ic.get(head(j1a)), 2)):
                j1 = head(j1a)
                bj1 = al_vec_ref(blocks, j1)
                j1i = xa_air_blk_insts(bj1)
                br2 = (xa_air_opt_l_fd_br(bj1, j1, blkidx) if (al_len(j1i) <= 3) else None)
                if ((not (br2 is None)) and al_truthy(xa_air_opt_l_fd_same_cond_p(nth(0, br1), nth(0, br2), eq_m))):
                    return xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, xa_air_opt_l_fd_add_want(j1i, 0, al_len(j1i), want), True)
                else:
                    return xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)
            else:
                return xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)

# Counts uses inside one block's instruction range `i..n`, restricted to the tiny `want` set of
# candidate join-block SSA values so unrelated variables never enter the count map.
def xa_air_opt_l_fd_count_want_insts(insts, i, n, want, um):
    if (i >= n):
        return um
    else:
        return xa_air_opt_l_fd_count_want_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_fd_use_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, um))

# Counts uses across all blocks restricted to `want`.
def xa_air_opt_l_fd_count_want(blocks, b, nb, want, um):
    if (b >= nb):
        return um
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        u1 = xa_air_opt_l_fd_count_want_insts(insts, 0, al_len(insts), want, um)
        term = xa_air_blk_term(blk)
        return xa_air_opt_l_fd_count_want(blocks, al_wrap((b + 1)), nb, want, (u1 if (term is None) else xa_air_opt_l_fd_use_ops(xa_air_term_args(term), want, u1)))

# Counts only candidate join definitions used by an arm; unrelated SSA values need no counts.
def xa_air_opt_l_fd_blk_uses(blk, want):
    insts = xa_air_blk_insts(blk)
    u1 = xa_air_opt_l_fd_count_want_insts(insts, 0, al_len(insts), want, {})
    term = xa_air_blk_term(blk)
    if (term is None):
        return u1
    else:
        return xa_air_opt_l_fd_use_ops(xa_air_term_args(term), want, u1)

# Partitions `j1`'s instructions into `(h-insts . c-insts)` (dropping the redundant `br` condition `c2`),
# returning nil if any instruction has effects or escapes beyond a single successor arm (`h2` or `c2b`).
def xa_air_opt_l_fd_split_j1(insts, i, n, c2, um, uh2, uc2, h_acc, c_acc):
    if (i >= n):
        return cons(reverse(h_acc), reverse(c_acc))
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        if (d0 is None):
            return None
        elif (al_equal(d0, c2) and al_equal(um.get(d0), 1)):
            return xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, h_acc, c_acc)
        elif (not ((xa_air_inst_attrs(ins) is None) and al_truthy(xa_air_opt_dce_pure_fast_p(op)))):
            return None
        else:
            tot = um.get(d0)
            nh = uh2.get(d0)
            nc = uc2.get(d0)
            if ((not (nc is None)) and (nh is None) and al_equal(tot, nc)):
                return xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, h_acc, cons(ins, c_acc))
            elif ((not (nh is None)) and (nc is None) and al_equal(tot, nh)):
                return xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, cons(ins, h_acc), c_acc)
            else:
                return None

# Builds substitution map `param-name -> arg-op` from block parameters and edge arguments.
def xa_air_opt_l_fd_subst_map(params, args, sm):
    if ((params is None) or (args is None)):
        return sm
    else:
        return xa_air_opt_l_fd_subst_map(tail(params), tail(args), map_put(sm, xa_air_v_param_name(head(params)), head(args)))

# Appends vector `v` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
def xa_air_opt_l_fd_append_vec(v, i, n, sm, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(v, i)
        return xa_air_opt_l_fd_append_vec(v, al_wrap((i + 1)), n, sm, cons((ins if (sm is None) else xa_air_opt_subst_inst(ins, sm)), acc))

# Appends list `ls` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
def xa_air_opt_l_fd_append_list(ls, sm, acc):
    if (ls is None):
        return acc
    else:
        ins = head(ls)
        return xa_air_opt_l_fd_append_list(tail(ls), sm, cons((ins if (sm is None) else xa_air_opt_subst_inst(ins, sm)), acc))

# Substitutes an operand list with `sm` (or returns `args` unchanged when `sm` is nil).
def xa_air_opt_l_fd_subst_ops(args, sm, acc):
    if (sm is None):
        return args
    elif (args is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_fd_subst_ops(tail(args), sm, cons(xa_air_opt_subst_op(head(args), sm), acc))

# True when two branch condition vars `c1` and `c2` are provably identical (`eq` or same pure `l.eq`/`l.ne` key).
def xa_air_opt_l_fd_same_cond_p(c1, c2, eq_m):
    return (
        True
        if al_equal(c1, c2)
        else (lambda k1: (al_bool((not (k1 is None))) and al_equal(k1, eq_m.get(c2))))(eq_m.get(c1))
    )

# True when a block has no handler or loop-header attribute.
def xa_air_opt_l_fd_plain_blk_p(blk):
    a = xa_air_blk_attrs(blk)
    return (
        al_bool((not al_truthy(xa_air_opt_tags_has_p(a, "handler")))) and
        al_bool((not al_truthy(xa_air_opt_tags_has_p(a, "loop-header"))))
    )

# Looks up current version of block `id` in `blks-m` fallback `blocks`.
def xa_air_opt_l_fd_get_blk(id, blocks, blks_m):
    b = blks_m.get(id)
    if (b is None):
        return al_vec_ref(blocks, id)
    else:
        return b

# True when every edge argument in `args` is a `'var` operand (preserving var-only ops and `h.refine` dominance).
def xa_air_opt_l_fd_all_vars_p(args):
    if (args is None):
        return True
    elif al_eq(xa_air_v_op_tag(head(args)), sym("var")):
        return xa_air_opt_l_fd_all_vars_p(tail(args))
    else:
        return None

# Rejects a join parameter whose value cannot be carried across the second diamond's arms once fused:
# a `ptr` param would be re-read after an intervening safepoint (Rule P1) and any non-droppable fact
# (`unique`, `young`, arena/immutable ownership) stops holding once the incoming value outlives the join.
def xa_air_opt_l_fd_param_fusable_p(p):
    return (
        al_bool((not al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(p), "ptr")))) and
        al_bool((not al_truthy(xa_air_opt_l_sc_protected_fact_p(xa_air_v_param_facts(p)))))
    )

# Gates a join's whole parameter list for fusion, symmetric with `xa-air-opt-l-sc-params-loop`'s rejections.
def xa_air_opt_l_fd_params_fusable_p(ps):
    if (ps is None):
        return True
    elif al_truthy(xa_air_opt_l_fd_param_fusable_p(head(ps))):
        return xa_air_opt_l_fd_params_fusable_p(tail(ps))
    else:
        return None

# True when an instruction ends the lifetime of a value a fused arm would carry past it: `h.arena.exit`
# kills every val of the closing arena region and a consuming reuse op invalidates its unique operand.
def xa_air_opt_l_fd_kills_carried_p(ins):
    op0 = xa_air_inst_op(ins)
    opstr = (op0 if stringp(op0) else str(op0))
    return (
        True
        if al_equal(opstr, "h.arena.exit")
        else (
            True
            if (not al_num_eq((xa_air_v_op_flags(xa_air_op_info(opstr)) & 64), 0))
            else xa_air_v_is_consuming_p(ins)
        )
    )

# Scans `insts[i..n)` for any instruction that would kill a join-parameter value carried into the fused terminator.
def xa_air_opt_l_fd_kills_carried_insts_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_l_fd_kills_carried_p(al_vec_ref(insts, i))):
        return True
    else:
        return xa_air_opt_l_fd_kills_carried_insts_p(insts, al_wrap((i + 1)), n)

# True when either second-diamond arm kills a value that the join parameters would carry to the new terminator.
def xa_air_opt_l_fd_arms_kill_p(h2i, c2i):
    return al_or(
        xa_air_opt_l_fd_kills_carried_insts_p(h2i, 0, al_len(h2i)),
        lambda: xa_air_opt_l_fd_kills_carried_insts_p(c2i, 0, al_len(c2i))
    )

# Attempts to fuse consecutive same-condition diamonds starting at header `p` (`c1`, `h1`, `c1b` -> `j1` -> ...).
# Returns `(list blks-m dead-m fused-p)`.
def xa_air_opt_l_fd_fuse_from(p, c1, h1, c1b, blocks, blkidx, ic, um, eq_m, blks_m, dead_m, fused):
    bh1 = xa_air_opt_l_fd_get_blk(h1, blocks, blks_m)
    bc1 = xa_air_opt_l_fd_get_blk(c1b, blocks, blks_m)
    j1a = xa_air_opt_l_fd_jump(bh1, blkidx)
    j1b = (None if (j1a is None) else xa_air_opt_l_fd_jump(bc1, blkidx))
    if ((j1b is None) or (not al_num_eq(head(j1a), head(j1b)))):
        return [blks_m, dead_m, fused]
    else:
        j1 = head(j1a)
        bj1 = xa_air_opt_l_fd_get_blk(j1, blocks, blks_m)
        j1i = xa_air_blk_insts(bj1)
        br2 = (
            None
            if (al_num_eq(j1, p) or
                al_num_eq(j1, h1) or
                al_num_eq(j1, c1b) or
                (j1 in dead_m) or
                (al_len(j1i) > 3) or
                (not al_equal(ic.get(j1), 2)) or
                (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bj1))))
            else xa_air_opt_l_fd_br(bj1, j1, blkidx)
        )
        if ((br2 is None) or (not al_truthy(xa_air_opt_l_fd_same_cond_p(c1, nth(0, br2), eq_m)))):
            return [blks_m, dead_m, fused]
        else:
            c2 = nth(0, br2)
            h2 = nth(1, br2)
            c2b = nth(2, br2)
            bh2 = xa_air_opt_l_fd_get_blk(h2, blocks, blks_m)
            bc2 = xa_air_opt_l_fd_get_blk(c2b, blocks, blks_m)
            j2a = (
                None
                if ((h2 in dead_m) or
                    (c2b in dead_m) or
                    (h2 in blks_m) or
                    (c2b in blks_m) or
                    al_num_eq(h2, p) or
                    al_num_eq(h2, h1) or
                    al_num_eq(h2, c1b) or
                    al_num_eq(c2b, p) or
                    al_num_eq(c2b, h1) or
                    al_num_eq(c2b, c1b) or
                    (not al_equal(ic.get(h2), 1)) or
                    (not al_equal(ic.get(c2b), 1)) or
                    pairp(xa_air_blk_params(bh2)) or
                    pairp(xa_air_blk_params(bc2)) or
                    (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bh2))) or
                    (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bc2))))
                else xa_air_opt_l_fd_jump(bh2, blkidx)
            )
            j2b = (None if (j2a is None) else xa_air_opt_l_fd_jump(bc2, blkidx))
            if ((j2b is None) or (not al_num_eq(head(j2a), head(j2b)))):
                return [blks_m, dead_m, fused]
            else:
                j2 = head(j2a)
                bj2 = xa_air_opt_l_fd_get_blk(j2, blocks, blks_m)
                j1p = xa_air_blk_params(bj1)
                j2p = xa_air_blk_params(bj2)
                if ((j2 in dead_m) or
                    (j2 in blks_m) or
                    al_num_eq(j2, p) or
                    al_num_eq(j2, h1) or
                    al_num_eq(j2, c1b) or
                    al_num_eq(j2, j1) or
                    al_num_eq(j2, h2) or
                    al_num_eq(j2, c2b) or
                    (not al_equal(ic.get(j2), 2)) or
                    (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bj2))) or
                    (not al_num_eq(xa_list_len(j1p), xa_list_len(tail(j1a)))) or
                    (not al_num_eq(xa_list_len(j1p), xa_list_len(tail(j1b)))) or
                    (not al_num_eq(xa_list_len(j2p), xa_list_len(tail(j2a)))) or
                    (not al_num_eq(xa_list_len(j2p), xa_list_len(tail(j2b)))) or
                    al_truthy(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(bh2))) or
                    al_truthy(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(bc2))) or
                    (pairp(j1p) and
                        ((not al_truthy(xa_air_opt_l_fd_params_fusable_p(j1p))) or
                            al_truthy(xa_air_opt_l_fd_arms_kill_p(xa_air_blk_insts(bh2), xa_air_blk_insts(bc2))) or
                            (not (al_truthy(xa_air_opt_l_fd_all_vars_p(tail(j1a))) and
                                al_truthy(xa_air_opt_l_fd_all_vars_p(tail(j1b)))))))):
                    return [blks_m, dead_m, fused]
                else:
                    ni = al_len(j1i)
                    sp = (
                        cons(None, None)
                        if al_num_eq(ni, 0)
                        else xa_air_opt_l_fd_split_j1(j1i, 0, ni, c2, um, xa_air_opt_l_fd_blk_uses(bh2, um), xa_air_opt_l_fd_blk_uses(bc2, um), None, None)
                    )
                    if (sp is None):
                        return [blks_m, dead_m, fused]
                    else:
                        sm_h = (None if (j1p is None) else xa_air_opt_l_fd_subst_map(j1p, tail(j1a), {}))
                        sm_c = (None if (j1p is None) else xa_air_opt_l_fd_subst_map(j1p, tail(j1b), {}))
                        h1i = xa_air_blk_insts(bh1)
                        h2i = xa_air_blk_insts(bh2)
                        c1i = xa_air_blk_insts(bc1)
                        c2i = xa_air_blk_insts(bc2)
                        nh1i = xa_air_list_to_vec(reverse(xa_air_opt_l_fd_append_vec(h2i, 0, al_len(h2i), sm_h, xa_air_opt_l_fd_append_list(head(sp), sm_h, xa_air_opt_l_fd_append_vec(h1i, 0, al_len(h1i), None, None)))))
                        nc1i = xa_air_list_to_vec(reverse(xa_air_opt_l_fd_append_vec(c2i, 0, al_len(c2i), sm_c, xa_air_opt_l_fd_append_list(tail(sp), sm_c, xa_air_opt_l_fd_append_vec(c1i, 0, al_len(c1i), None, None)))))
                        j2name = xa_air_blk_name(bj2)
                        nh1args = xa_append_fast(tail(j1a), xa_air_opt_l_fd_subst_ops(tail(j2a), sm_h, None))
                        nc1args = xa_append_fast(tail(j1b), xa_air_opt_l_fd_subst_ops(tail(j2b), sm_c, None))
                        nh1 = xa_air_mk_blk(
                            xa_air_blk_id(bh1),
                            xa_air_blk_name(bh1),
                            None,
                            nh1i,
                            xa_air_mk_term(
                                "jump",
                                [[sym("blk-ref"), j2name, nh1args]],
                                xa_air_term_src(xa_air_blk_term(bh1)),
                                None
                            ),
                            xa_air_blk_attrs(bh1)
                        )
                        nc1 = xa_air_mk_blk(
                            xa_air_blk_id(bc1),
                            xa_air_blk_name(bc1),
                            None,
                            nc1i,
                            xa_air_mk_term(
                                "jump",
                                [[sym("blk-ref"), j2name, nc1args]],
                                xa_air_term_src(xa_air_blk_term(bc1)),
                                None
                            ),
                            xa_air_blk_attrs(bc1)
                        )
                        nj2 = xa_air_mk_blk(
                            xa_air_blk_id(bj2),
                            j2name,
                            xa_append_fast(j1p, j2p),
                            xa_air_blk_insts(bj2),
                            xa_air_blk_term(bj2),
                            xa_air_blk_attrs(bj2)
                        )
                        bm1 = map_put(map_put(map_put(blks_m, h1, nh1), c1b, nc1), j2, nj2)
                        dm1 = map_put(map_put(map_put(dead_m, j1, True), h2, True), c2b, True)
                        return xa_air_opt_l_fd_fuse_from(p, c1, h1, c1b, blocks, blkidx, ic, um, eq_m, bm1, dm1, True)

# Drives consecutive same-condition diamond fusion across all blocks `b..nb`.
def xa_air_opt_l_fd_loop(blocks, b, nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg):
    if (b >= nb):
        return cons(blks_m, chg)
    elif (b in dead_m):
        return xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
    else:
        blk = xa_air_opt_l_fd_get_blk(b, blocks, blks_m)
        br = xa_air_opt_l_fd_br(blk, b, blkidx)
        if (br is None):
            return xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
        else:
            h1 = nth(1, br)
            c1b = nth(2, br)
            bh1 = xa_air_opt_l_fd_get_blk(h1, blocks, blks_m)
            bc1 = xa_air_opt_l_fd_get_blk(c1b, blocks, blks_m)
            if ((h1 in dead_m) or
                (c1b in dead_m) or
                (not al_equal(ic.get(h1), 1)) or
                (not al_equal(ic.get(c1b), 1)) or
                pairp(xa_air_blk_params(bh1)) or
                pairp(xa_air_blk_params(bc1)) or
                (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bh1))) or
                (not al_truthy(xa_air_opt_l_fd_plain_blk_p(bc1)))):
                return xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
            else:
                fr = xa_air_opt_l_fd_fuse_from(b, nth(0, br), h1, c1b, blocks, blkidx, ic, um, eq_m, blks_m, dead_m, None)
                return xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, nth(0, fr), nth(1, fr), (chg if al_truthy(chg) else nth(2, fr)))

# Rebuilds the block vector applying fused diamond updates from `blks-m`.
def xa_air_opt_l_fd_rebuild(blocks, b, nb, blks_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        u = blks_m.get(b)
        return xa_air_opt_l_fd_rebuild(blocks, al_wrap((b + 1)), nb, blks_m, cons((al_vec_ref(blocks, b) if (u is None) else u), acc))

# Fuses consecutive same-condition AIR-L diamonds (such as repeated `vec-ref` mutable-vs-immutable kind checks)
# into a single branch with straight-line hot loads and a unified cold fallback; zero-map fast exit when absent.
def xa_air_opt_l_fuse_diamonds_core(blocks, blkidx, has_hnd, has_hcase):
    nb = al_len(blocks)
    if (al_truthy(has_hnd) or
        al_truthy(has_hcase) or
        (nb < 7) or
        (not al_truthy(xa_air_opt_l_fd_has_cand_p(blocks, 0, nb, blkidx)))):
        return cons(blocks, None)
    else:
        an = xa_air_opt_l_fd_analyze1(blocks, 0, nb, blkidx, {}, {})
        ic = head(an)
        eq_m = tail(an)
        wr = xa_air_opt_l_fd_collect_want(blocks, 0, nb, blkidx, ic, eq_m, {}, None)
        want = head(wr)
        if (tail(wr) is None):
            return cons(blocks, None)
        else:
            um = ({} if al_num_eq(al_len(want), 0) else xa_air_opt_l_fd_count_want(blocks, 0, nb, want, {}))
            lr = xa_air_opt_l_fd_loop(blocks, 0, nb, blkidx, ic, um, eq_m, {}, {}, None)
            if (tail(lr) is None):
                return cons(blocks, None)
            else:
                return cons(xa_air_opt_l_fd_rebuild(blocks, 0, nb, head(lr), None), True)

# Kind-Contradicted Guard Folding
# Defining instruction of SSA value `vname` from its valtbl block/index, or nil for params and unknown names.
def xa_air_opt_l_kgf_def(vname, valtbl, blocks):
    ve = xa_air_v_val_entry(vname, valtbl)
    if (ve is None):
        return None
    else:
        db = nth(3, ve)
        di = nth(4, ve)
        if (numberp(db) and numberp(di) and (db >= 0) and (di >= 0) and (db < al_len(blocks))):
            insts = xa_air_blk_insts(al_vec_ref(blocks, db))
            if (di < xa_air_v_ninsts(insts)):
                return xa_air_v_inst_at(insts, di)
            else:
                return None
        else:
            return None

# Mnemonic string of an instruction whose op may be a string or a symbol ("" for nil).
def xa_air_opt_l_kgf_op(ins):
    if (ins is None):
        return ""
    else:
        op = xa_air_inst_op(ins)
        if stringp(op):
            return op
        else:
            return str(op)

# `(var-name . imm)` for a two-operand list holding one SSA var and one `imm-i` in either order, else nil.
def xa_air_opt_l_kgf_var_imm(args):
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = nth(1, args)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and al_eq(xa_air_v_op_tag(b), sym("imm-i"))):
            return cons(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))
        elif (al_eq(xa_air_v_op_tag(b), sym("var")) and al_eq(xa_air_v_op_tag(a), sym("imm-i"))):
            return cons(xa_air_v_op_arg1(b), xa_air_v_op_arg1(a))
        else:
            return None
    else:
        return None

# Base SSA name of a raw tag-5 header read `(l.load (type i64) x (i -5))`, or nil for any other load.
def xa_air_opt_l_kgf_hdr_base(args):
    if (pairp(args) and
        pairp(tail(args)) and
        pairp(tail(tail(args))) and
        (tail(tail(tail(args))) is None) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) and
        al_equal(str(xa_air_v_op_arg1(head(args))), "i64") and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) and
        al_equal(xa_air_v_op_arg1(nth(2, args)), -5)):
        return xa_air_v_op_arg1(nth(1, args))
    else:
        return None

# True when integer `x` is one of the subtag codes in `xs`.
def xa_air_opt_l_kgf_memq(x, xs):
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_air_opt_l_kgf_memq(x, tail(xs))

# True when every value admitted by kind spec `spec` (xa-air-h2l-kind-spec, the representation test `h.is`/`h.check`
# lower to) fails a guard comparing the masked low tag (`mask` 7) or header subtag (`mask` 248) with `want`. A family
# kind admits each of its members: "vec" and "struct" cover subtags 104, 120 and 152 (raw structs pass `vec` checks
# and keep their raw subtag through `vec-set`), so a raw-struct predicate on a `vec` value never folds.
def xa_air_opt_l_kgf_contra_p(spec, mask, want):
    if (not pairp(spec)):
        return None
    elif al_equal(mask, 7):
        if al_eq(head(spec), sym("tag")):
            return al_bool((not al_equal(tail(spec), want)))
        elif al_eq(head(spec), sym("subtags")):
            return al_bool((not al_equal(want, 5)))
        elif al_eq(head(spec), sym("word")):
            return al_bool((not al_equal((tail(spec) & 7), want)))
        else:
            return None
    else:
        return (
            al_eq(head(spec), sym("subtags")) and
            al_bool((not al_truthy(xa_air_opt_l_kgf_memq(want, tail(spec)))))
        )

# Static value of branch condition `cname` when it is an H-to-L fast-path guard that the tested value's `kind`
# fact (the verifier's h.refine chain lookup) contradicts: `(l.eq (l.and (l.val.bits x) 7) tag)` or
# `(l.eq (l.and (l.load i64 x -5) 248) subtag)` gives 'false (`l.ne` gives 'true); nil otherwise.
def xa_air_opt_l_kgf_cond(cname, valtbl, blocks):
    ci = xa_air_opt_l_kgf_def(cname, valtbl, blocks)
    cop = xa_air_opt_l_kgf_op(ci)
    is_eq = al_equal(cop, "l.eq")
    if (not (al_truthy(is_eq) or al_equal(cop, "l.ne"))):
        return None
    else:
        vk = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(ci))
        if (vk is None):
            return None
        else:
            mi = xa_air_opt_l_kgf_def(head(vk), valtbl, blocks)
            mk = (
                xa_air_opt_l_kgf_var_imm(xa_air_inst_args(mi))
                if al_equal(xa_air_opt_l_kgf_op(mi), "l.and")
                else None
            )
            mask = (None if (mk is None) else tail(mk))
            si = (
                xa_air_opt_l_kgf_def(head(mk), valtbl, blocks)
                if (al_equal(mask, 7) or al_equal(mask, 248))
                else None
            )
            sop = xa_air_opt_l_kgf_op(si)
            sargs = (None if (si is None) else xa_air_inst_args(si))
            x = (xa_air_v_op_arg1(head(sargs)) if (al_equal(mask, 7) and
                al_equal(sop, "l.val.bits") and
                pairp(sargs) and
                (tail(sargs) is None) and
                al_eq(xa_air_v_op_tag(head(sargs)), sym("var"))) else (xa_air_opt_l_kgf_hdr_base(sargs) if (al_equal(mask, 248) and al_equal(sop, "l.load")) else None))
            kf = (None if (x is None) else xa_air_v_chain_get_fact_loop(x, "kind", valtbl, blocks, {}, 0))
            spec = (None if ((kf is None) or (not stringp(tail(kf)))) else xa_air_h2l_kind_spec(tail(kf)))
            contra = xa_air_opt_l_kgf_contra_p(spec, mask, tail(vk))
            if (not al_truthy(contra)):
                return None
            elif al_truthy(is_eq):
                return sym("false")
            else:
                return sym("true")

# Collects `(block-index . folded-term)` for every `br` on a kind-contradicted guard (nil when none folds).
def xa_air_opt_l_kgf_scan(blocks, b, nb, valtbl, acc):
    if (b >= nb):
        return acc
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, b))
        args = (
            xa_air_term_args(term)
            if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br"))
            else None
        )
        c_op = (head(args) if pairp(args) else None)
        cv = (
            xa_air_opt_l_kgf_cond(xa_air_v_op_arg1(c_op), valtbl, blocks)
            if al_eq(xa_air_v_op_tag(c_op), sym("var"))
            else None
        )
        return xa_air_opt_l_kgf_scan(blocks, al_wrap((b + 1)), nb, valtbl, (
            acc
            if (cv is None)
            else cons(cons(b, xa_air_opt_cfold_term(term, map_put({}, xa_air_v_op_arg1(c_op), cv))), acc)
        ))

# Copies the block vector, replacing the terminator of each block listed in `fm` (a block-index -> term map).
def xa_air_opt_l_kgf_rebuild(blocks, b, nb, fm, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        nt = fm.get(b)
        return xa_air_opt_l_kgf_rebuild(blocks, al_wrap((b + 1)), nb, fm, cons(
            (
                blk
                if (nt is None)
                else xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    nt,
                    xa_air_blk_attrs(blk)
                )
            ),
            acc
        ))

# Converts a `(block-index . term)` list into a block-index -> term map.
def xa_air_opt_l_kgf_pairs_map(fl, m):
    if (fl is None):
        return m
    else:
        return xa_air_opt_l_kgf_pairs_map(tail(fl), map_put(m, head(head(fl)), tail(head(fl))))

# Folds fast-path guards whose tested tag or header subtag contradicts the operand's kind fact into jumps to the
# generic path, so statically dead inline fast paths (fixed-offset loads past the known kind's bounds, e.g. `at`
# on a map or a symbol-key `get` with an f64 key) are pruned before the AIR verifier sees them. Only contradicted
# guards fold, never a passing one, so every surviving path keeps its dynamic checks. A folding function is cleaned
# (xa-air-opt-l-cfg-dce) at once, so a guard block left with only its dead test empties into a pass-through the main
# pipeline threads away; a surviving empty block would reach the backend as an orphan label after its branch
# threading, which the ACR post-RA CFG check must treat as a possible landing-pad root.
def xa_air_opt_l_kind_guard_fold(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if (nb <= 1):
        return fn
    else:
        fl = xa_air_opt_l_kgf_scan(blocks, 0, nb, xa_air_fn_valtbl(fn), None)
        if (fl is None):
            return fn
        else:
            return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, xa_air_opt_l_kgf_rebuild(blocks, 0, nb, xa_air_opt_l_kgf_pairs_map(fl, {}), None)))

# Public AIR-L Entry Points
# Main AIR-L pipeline: kind-contradicted guard folding, strength reduction, jump threading, CFG/param simplification,
# availability GVN, consecutive same-condition diamond fusion, post-GVN CFG merge when edges changed, pruning, DCE,
# and alloc coalescing.
def xa_air_opt_l_fn(fn0):
    fn = xa_air_opt_l_kind_guard_fold(fn0)
    blocks0 = xa_air_fn_blocks(fn)
    valtbl0 = xa_air_fn_valtbl(fn)
    blkidx0 = xa_air_fn_blkidx(fn)
    nb = al_len(blocks0)
    has_hnd = (None if (nb <= 1) else xa_air_opt_has_handler_p(blocks0, 0, nb))
    sr = xa_air_opt_l_sr_with_rpo_opt(blocks0, valtbl0, blkidx0, has_hnd)
    sr_blks = nth(0, sr)
    sr_chg = nth(1, sr)
    sr_rr = nth(2, sr)
    has_hcase = nth(3, sr)
    tr = (cons(sr_blks, None) if (nb <= 1) else xa_air_opt_l_jump_thread_core_opt(sr_blks, has_hcase))
    rr0 = (None if (al_truthy(tail(tr)) or al_truthy(has_hcase)) else sr_rr)
    sc = (
        [head(tr), blkidx0, None, (cons([0], map_put({}, 0, 0)) if al_num_eq(nb, 1) else None)]
        if (nb <= 1)
        else xa_air_opt_l_simp_cfg_core(head(tr), blocks0, blkidx0, valtbl0, rr0, (has_hnd if al_truthy(has_hnd) else has_hcase), has_hcase)
    )
    sc_blks = nth(0, sc)
    sc_blkidx = nth(1, sc)
    sc_chg = nth(2, sc)
    sc_rr = nth(3, sc)
    gv = xa_air_opt_gvn_jt(sc_blks, sc_blkidx, sc_rr, None, valtbl0, has_hnd, has_hcase)
    tr1 = (
        xa_air_opt_l_jump_thread_core_opt(head(gv), has_hcase)
        if al_truthy(nth(2, gv))
        else cons(head(gv), None)
    )
    fd = xa_air_opt_l_fuse_diamonds_core(head(tr1), sc_blkidx, has_hnd, has_hcase)
    pr = xa_air_opt_prune_unreachable_with_rpo(head(fd), sc_blkidx, (None if (al_truthy(tail(tr1)) or al_truthy(tail(fd))) else nth(3, gv)))
    dr = xa_air_opt_dce_after_prune(pr, (has_hnd if al_truthy(has_hnd) else has_hcase))
    cr = xa_air_opt_l_coalesce_blks(head(dr), 0, al_len(head(dr)), None, None)
    if (al_truthy(sr_chg) or
        al_truthy(tail(tr)) or
        al_truthy(sc_chg) or
        al_truthy(nth(1, gv)) or
        al_truthy(tail(tr1)) or
        al_truthy(tail(fd)) or
        al_truthy(nth(2, pr)) or
        al_truthy(tail(dr))):
        return xa_air_opt_rebuild_fn_bi(fn, head(cr), nth(1, pr))
    elif al_truthy(tail(cr)):
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            head(cr),
            valtbl0,
            xa_air_fn_valord(fn),
            blkidx0,
            xa_air_fn_attrs(fn)
        )
    else:
        return fn

# Applies the per-function AIR-L optimization pipeline across a module's function list.
def xa_air_opt_l_fns_loop(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_fns_loop(tail(fns), cons(xa_air_opt_l_fn(head(fns)), acc))

# Public AIR-L module optimizer entry point: optimizes all functions and recomputes effect fixpoints.
def xa_air_opt_l_mod(lmod):
    if (not (pairp(lmod) and al_eq(head(lmod), sym("air-mod")))):
        return xa_air_err("xa-air-opt-l-mod: expected air-mod record")
    else:
        fns1 = xa_air_opt_l_fns_loop(xa_air_mod_funcs(lmod), None)
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(lmod), "privileged")
        fns = xa_air_l_fix_effects_opts(fns1, priv_p)
        return xa_air_ok(xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), fns, xa_air_mod_attrs(lmod)))

# Self-test helper looking up an optimized function record by name in an AIR module.
def xa_air_opt_st_find_fn(mod, fname):
    return xa_air_opt_st_find_fn_loop(xa_air_mod_funcs(mod), fname)

# Tail-recursive function-list search backing xa-air-opt-st-find-fn.
def xa_air_opt_st_find_fn_loop(fns, fname):
    if (fns is None):
        return None
    elif al_equal(xa_air_fn_name(head(fns)), fname):
        return head(fns)
    else:
        return xa_air_opt_st_find_fn_loop(tail(fns), fname)

# Self-test helper counting instructions with a given opcode within a single block.
def xa_air_opt_st_count_op_insts(insts, i, n, opname, acc):
    if (i >= n):
        return acc
    else:
        ok = al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), opname)
        return xa_air_opt_st_count_op_insts(insts, al_wrap((i + 1)), n, opname, (al_wrap((acc + 1)) if al_truthy(ok) else acc))

# Self-test helper counting total occurrences of an opcode across an AIR function.
def xa_air_opt_st_count_op(fn, opname):
    return xa_air_opt_st_count_op_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname, 0)

# Tail-recursive block loop backing xa-air-opt-st-count-op.
def xa_air_opt_st_count_op_blks(blocks, b, nb, opname, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_opt_st_count_op_blks(blocks, al_wrap((b + 1)), nb, opname, xa_air_opt_st_count_op_insts(insts, 0, al_len(insts), opname, acc))

# Self-test helper returning the first instruction matching an opcode name in a block.
def xa_air_opt_st_find_inst_op_loop(insts, i, n, opname):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        if al_equal(str(xa_air_inst_op(ins)), opname):
            return ins
        else:
            return xa_air_opt_st_find_inst_op_loop(insts, al_wrap((i + 1)), n, opname)

# Self-test helper returning the first instruction matching an opcode across a function.
def xa_air_opt_st_find_inst(fn, opname):
    return xa_air_opt_st_find_inst_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname)

# Tail-recursive block loop backing xa-air-opt-st-find-inst.
def xa_air_opt_st_find_inst_blks(blocks, b, nb, opname):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        r = xa_air_opt_st_find_inst_op_loop(insts, 0, al_len(insts), opname)
        if (not (r is None)):
            return r
        else:
            return xa_air_opt_st_find_inst_blks(blocks, al_wrap((b + 1)), nb, opname)

# Self-test helper counting instructions in a block matching an opcode and (key . val) attribute.
def xa_air_opt_st_count_attr_insts(insts, i, n, opname, key, val, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        ah = xa_air_v_get_attr(xa_air_inst_attrs(ins), key)
        ok = (
            al_equal(str(xa_air_inst_op(ins)), opname) and
            (al_bool((not (ah is None))) and al_equal(tail(ah), val))
        )
        return xa_air_opt_st_count_attr_insts(insts, al_wrap((i + 1)), n, opname, key, val, (al_wrap((acc + 1)) if al_truthy(ok) else acc))

# Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*).
def xa_air_opt_st_count_attr(fn, opname, key, val):
    return xa_air_opt_st_count_attr_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname, key, val, 0)

# Tail-recursive block loop backing xa-air-opt-st-count-attr.
def xa_air_opt_st_count_attr_blks(blocks, b, nb, opname, key, val, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_opt_st_count_attr_blks(blocks, al_wrap((b + 1)), nb, opname, key, val, xa_air_opt_st_count_attr_insts(insts, 0, al_len(insts), opname, key, val, acc))

# Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer.
def xa_air_opt_st_has_const_i_p(fn, val):
    return xa_air_opt_st_has_const_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), val)

# Tail-recursive block loop backing xa-air-opt-st-has-const-i-p.
def xa_air_opt_st_has_const_blks(blocks, b, nb, val):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_st_has_const_insts(insts, 0, al_len(insts), val)):
            return True
        else:
            return xa_air_opt_st_has_const_blks(blocks, al_wrap((b + 1)), nb, val)

# Tail-recursive instruction scan checking for (h.const (i val)) inside a single block.
def xa_air_opt_st_has_const_insts(insts, i, n, val):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        if (al_equal(str(xa_air_inst_op(ins)), "h.const") and
            pairp(xa_air_inst_args(ins)) and
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(head(xa_air_inst_args(ins))), val)):
            return True
        else:
            return xa_air_opt_st_has_const_insts(insts, al_wrap((i + 1)), n, val)

# Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil).
def xa_air_opt_st_all_heq_true_p(insts, i, n):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        if al_equal(str(xa_air_inst_op(ins)), "h.eq"):
            if al_equal(xa_air_inst_args(ins), [[sym("imm-nil")], [sym("imm-nil")]]):
                return xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)
            else:
                return None
        else:
            return xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)

# Self-test helper returning the target block name of a named block's `jump` terminator, or nil.
def xa_air_opt_st_jump_target(fn, bname):
    b = xa_air_fn_blkidx(fn).get(bname)
    if (b is None):
        return None
    else:
        term = xa_air_blk_term(al_vec_ref(xa_air_fn_blocks(fn), b))
        if ((not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "jump") and
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(term))), sym("blk-ref"))):
            return xa_air_v_op_arg1(head(xa_air_term_args(term)))
        else:
            return None

# Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
# tag extraction and masking stay BigInt-safe.
def xa_air_opt_st_jt_bigint_p():
    return (
        al_equal(xa_air_opt_jt_imm_info([sym("imm-i"), 144115188075855872], None), cons(True, 0)) and
        (
            al_equal(xa_air_opt_jt_imm_info([sym("imm-i"), -144115188075855872], None), cons(sym("b"), -1152921504606846976)) and
            (
                al_bool((xa_air_opt_jt_imm_info([sym("imm-i"), 1152921504606846976], True) is None)) and
                (
                    al_bool(al_num_eq(xa_air_opt_jt_low3(-9223372036854775807), 1)) and
                    (
                        al_equal(xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 7)), cons(sym("b"), 7)) and
                        al_bool((xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 12)) is None))
                    )
                )
            )
        )
    )

# Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise.
def xa_air_opt_st_jt_fix_word_p():
    cst = cons({}, {})
    return (
        al_equal(xa_air_opt_jt_eval_op("l.fix.word", [[sym("imm-i"), 7]], None, cst, "val", None), cons(sym("b"), 0)) and
        (
            al_equal(xa_air_opt_jt_eval_op("l.fix.word", [[sym("imm-i"), 13]], None, cst, "val", None), cons(sym("b"), 8)) and
            al_equal(xa_air_opt_jt_eval_op("l.fix.word", [[sym("var"), "w"]], [cons("w", cons(True, 5))], cst, "val", "i64"), cons(True, 0))
        )
    )

# Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width.
def xa_air_opt_st_jt_narrow_p():
    cst = cons({}, {})
    big = [[sym("imm-i"), 2147483647], [sym("imm-i"), 1]]
    cmp = [[sym("imm-i"), 2147483648], [sym("imm-i"), 0]]
    return (
        al_bool((xa_air_opt_jt_eval_op("l.add", big, None, cst, "i32", "i32") is None)) and
        (
            al_equal(xa_air_opt_jt_eval_op("l.add", big, None, cst, "i64", "i64"), cons(sym("b"), 2147483648)) and
            (
                al_bool((xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i32") is None)) and
                (
                    al_equal(xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i64"), cons(sym("b"), 0)) and
                    al_bool((xa_air_opt_jt_eval_op("l.eq", cmp, None, cst, "b1", "i8") is None))
                )
            )
        )
    )

# Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
# join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
def xa_air_opt_st_wide_blks(i: int, n: int, acc):
    if (i > n):
        return acc
    else:
        si = str(i)
        line = (
            ("    (block t" + si + " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n")
            if al_num_eq(i, n)
            else ("    (block t" + si + " ()\n      (= (k" + si + " val) (h.const (i " + si + ")))\n      (= (c" + si + " b1) (h.eq x k" + si + "))\n      (br c" + si + " (j y) t" + str(al_wrap((i + 1))) + "))\n")
        )
        return xa_air_opt_st_wide_blks(al_wrap((i + 1)), n, (acc + line))

# Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
# `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
def xa_air_opt_st_jt_dom(fn, bn, on, sn, un, fuel: int):
    blocks = xa_air_fn_blocks(fn)
    blkidx = xa_air_fn_blkidx(fn)
    rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, None)
    pm = xa_air_opt_gvn_preds_opt(head(rr), blocks, blkidx, {}, True)
    idom = xa_air_opt_jt_idom(head(rr), pm, tail(rr), {}, 6)
    return cons(
        (
            xa_air_opt_jt_dom_ok_p(blkidx.get(bn), blkidx.get(on), blkidx.get(sn), [blkidx.get(un)], cons(idom, pm))
            if (not (idom is None))
            else None
        ),
        fuel
    )

# Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
# function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
# (no fuel spent) instead of the whole dominator chain.
def xa_air_opt_st_jt_wide_join_p():
    n = 600
    src = ("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n" + xa_air_opt_st_wide_blks(0, n, "") + "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n" + "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block some () (ret v))))\n")
    pr = xa_air_parse_str(src)
    fn0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "w"))
    dr = (None if (fn0 is None) else xa_air_opt_st_jt_dom(fn0, "j", "some", "none", "some", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    fn = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "w"))
    return (
        pairp(dr) and
        (
            al_eq(head(dr), True) and
            (
                al_bool(al_num_eq(tail(dr), 100)) and
                (
                    al_bool((not (fn is None))) and
                    al_equal(xa_air_opt_st_jump_target(fn, ("t" + str(n))), "none")
                )
            )
        )
    )

# Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
# merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
def xa_air_opt_st_jt_merge_use_p():
    src = ("(air-module jt_merge\n" + "  (func m ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n" + "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n" + "    (block tail ((k val)) (ret v)))\n" + "  (func d ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n" + "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n" + "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n" + "    (block fj ((k val)) (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "m"))
    d0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "d"))
    mr = (None if (m0 is None) else xa_air_opt_st_jt_dom(m0, "join", "full", "empty", "tail", 100))
    dr = (None if (d0 is None) else xa_air_opt_st_jt_dom(d0, "join", "full", "empty", "fj", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    vr = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    m1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "m"))
    d1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "d"))
    return (
        pairp(mr) and
        (
            al_bool((head(mr) is None)) and
            (
                pairp(dr) and
                (
                    al_eq(head(dr), True) and
                    (
                        al_bool((not (head(vr) is None))) and
                        (
                            al_bool((not (m1 is None))) and
                            (
                                al_bool((not (d1 is None))) and
                                (
                                    al_equal(xa_air_opt_st_jump_target(m1, "notp"), "join") and
                                    al_equal(xa_air_opt_st_jump_target(d1, "notp"), "empty")
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
# its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
def xa_air_opt_st_refold_e2e_p():
    h0 = xa_air_lower_str(
        "opt_refold",
        ("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))" + " (rf 1)")
    )
    h1 = (h0 if al_truthy(xa_air_err_p(h0)) else xa_air_opt_h_mod(tail(h0)))
    hv = ([None, None] if al_truthy(xa_air_err_p(h1)) else xa_air_verify_mod(tail(h1)))
    l0 = (h1 if al_truthy(xa_air_err_p(h1)) else xa_air_h2l_mod(tail(h1)))
    l1 = (l0 if al_truthy(xa_air_err_p(l0)) else xa_air_opt_l_mod(tail(l0)))
    lv = ([None, None] if al_truthy(xa_air_err_p(l1)) else xa_air_verify_mod(tail(l1)))
    fn = (None if al_truthy(xa_air_err_p(h1)) else xa_air_opt_st_find_fn(tail(h1), "rf"))
    return (
        al_bool((not (head(hv) is None))) and
        (
            al_bool((not (head(lv) is None))) and
            (al_bool((not (fn is None))) and al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "h.is"), 0)))
        )
    )

# Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
# verify and function `fname` keeps no h.is type test.
def xa_air_opt_st_src_folds_p(mod_name, src, fname):
    h0 = xa_air_lower_str(mod_name, src)
    h1 = (h0 if al_truthy(xa_air_err_p(h0)) else xa_air_opt_h_mod(tail(h0)))
    hv = ([None, None] if al_truthy(xa_air_err_p(h1)) else xa_air_verify_mod(tail(h1)))
    l0 = (h1 if al_truthy(xa_air_err_p(h1)) else xa_air_h2l_mod(tail(h1)))
    l1 = (l0 if al_truthy(xa_air_err_p(l0)) else xa_air_opt_l_mod(tail(l0)))
    lv = ([None, None] if al_truthy(xa_air_err_p(l1)) else xa_air_verify_mod(tail(l1)))
    fn = (None if al_truthy(xa_air_err_p(h1)) else xa_air_opt_st_find_fn(tail(h1), fname))
    return (
        al_bool((not (head(hv) is None))) and
        (
            al_bool((not (head(lv) is None))) and
            (al_bool((not (fn is None))) and al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "h.is"), 0)))
        )
    )

# Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
# keeps a single live predecessor only once the previous stage's test folds.
def xa_air_opt_st_cascade_lets(i: int, n: int, acc):
    if (i > n):
        return acc
    else:
        pv = ("v" + str(al_wrap((i - 1))))
        return xa_air_opt_st_cascade_lets(al_wrap((i + 1)), n, (acc + " (let ((v" + str(i) + " (if (i64-vecp " + pv + ") y (cons " + pv + " z))))"))

# Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade).
def xa_air_opt_st_repeat_str(s, k: int, acc):
    if (k <= 0):
        return acc
    else:
        return xa_air_opt_st_repeat_str(s, al_wrap((k - 1)), (acc + s))

# Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it).
def xa_air_opt_st_cascade_src(n: int):
    vn = ("v" + str(n))
    return ("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0" + xa_air_opt_st_cascade_lets(1, n, "") + " (if (i64-vecp " + vn + ") 1 (if (pairp " + vn + ") (car " + vn + ") 3))" + xa_air_opt_st_repeat_str(")", n, "") + "))) (casc nil 1 2)")

# Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
# type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
# AIR-L verifies instead of rejecting a header load on a statically known pair.
def xa_air_opt_st_refold_cascade_p():
    return (
        xa_air_opt_st_src_folds_p("opt_refold24", xa_air_opt_st_cascade_src(24), "casc")
        if al_truthy(xa_air_opt_st_src_folds_p("opt_refold2", ("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0" + " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))" + " (worker nil 1 2)"), "worker"))
        else None
    )

# Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
# false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
# included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
# `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
def xa_air_opt_st_facts_dead_edge_p():
    src = ("(air-module dedge\n" + "  (func f ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (c1 b1) (h.is (kind i64-vec) p))\n" + "      (br c1 a b))\n" + "    (block a () (jump a2))\n" + "    (block a2 () (jump (j y)))\n" + "    (block b ()\n" + "      (= (k val) (h.check (kind pair) z))\n" + "      (= (q val) (h.cons p k))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (k2 val) (h.check (kind pair) z))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret k2))\n" + "    (block f2 () (ret v)))\n" + "  (func g ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (c1 b1) (h.is (kind i64-vec) x))\n" + "      (br c1 a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b ()\n" + "      (= (q val) (h.cons x z))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    f0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "f"))
    g0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "g"))
    f1 = (None if (f0 is None) else xa_air_opt_h_facts(f0))
    g1 = (None if (g0 is None) else xa_air_opt_h_facts(g0))
    vr = (
        [None, None]
        if ((f1 is None) or (g1 is None))
        else xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), [f1, g1], xa_air_mod_attrs(m0)))
    )
    return (
        al_bool((not (head(vr) is None))) and
        (
            al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.is"), 0)) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.check"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(g1, "h.is"), 2))
            )
        )
    )

# Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
# constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
# one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
def xa_air_opt_st_refold_repeat_p():
    src = ("(air-module rrep\n" + "  (func g ((x val) (y val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (cp b1) (h.is (kind pair) p))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c b1) (h.eq k1 k2))\n" + "      (br c a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b () (jump (j p)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    f0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "g"))
    rf = (None if (f0 is None) else xa_air_opt_h_refold(xa_air_fn_blocks(f0), xa_air_fn_blkidx(f0)))
    f1 = (xa_air_opt_rebuild_fn(f0, head(rf)) if pairp(rf) else None)
    vr = (
        [None, None]
        if (f1 is None)
        else xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), [f1], xa_air_mod_attrs(m0)))
    )
    return (
        pairp(rf) and
        (
            al_eq(tail(rf), True) and
            (
                al_bool((not (head(vr) is None))) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.is"), 0)) and
                    al_bool((xa_air_fn_blkidx(f1).get("a") is None))
                )
            )
        )
    )

# Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
# here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
# successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
def xa_air_opt_st_jt_entry_other_p():
    src = ("(air-module ce1\n" + "  (func bad_entry ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap div))\n" + "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n" + "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n" + "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n" + "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n" + "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n" + "    (block u () (ret k))))\n")
    pr = xa_air_parse_str(src)
    v0 = ([None, None] if al_truthy(xa_air_err_p(pr)) else xa_air_verify_mod(tail(pr)))
    f0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "bad_entry"))
    dr = (None if (f0 is None) else xa_air_opt_st_jt_dom(f0, "join", "entry", "s", "u", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    v1 = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    f1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "bad_entry"))
    return (
        al_bool((not (head(v0) is None))) and
        (
            pairp(dr) and
            (
                al_bool((head(dr) is None)) and
                (
                    al_bool((not (head(v1) is None))) and
                    (al_bool((not (f1 is None))) and al_equal(xa_air_opt_st_jump_target(f1, "notp"), "join"))
                )
            )
        )
    )

# Converts a self-test boolean assertion into nil on pass or the check's name string on failure.
def xa_air_opt_st_check(ok, name):
    if al_truthy(ok):
        return None
    else:
        return name

# Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops.
def xa_air_opt_st_chain_blks(i, n, acc):
    if (i > n):
        return acc
    else:
        si = str(i)
        sn = str(al_wrap((i + 1)))
        line = (
            ("    (block b" + si + " ((p" + si + " i64)) (ret p" + si + ")))\n")
            if al_num_eq(i, n)
            else ("    (block b" + si + " ((p" + si + " i64)) (jump (b" + sn + " p" + si + ")))\n")
        )
        return xa_air_opt_st_chain_blks(al_wrap((i + 1)), n, (acc + line))

# Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification.
def xa_air_opt_st_long_chain_p():
    src = ("(air-module chain68\n  (func f ((x i64)) -> (i64)\n" + "    (block entry ((x i64)) (jump (b1 x)))\n" + xa_air_opt_st_chain_blks(1, 68, "") + ")\n")
    pr = xa_air_parse_str(src)
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    vr = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    fn = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "f"))
    return (
        al_bool((not (head(vr) is None))) and
        (al_bool((not (fn is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn)), 1)))
    )

# Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks.
def xa_air_opt_st_call_specialization_p():
    r = xa_air_lower_str(
        "call-test",
        ("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n" + "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n" + "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n" + "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n" + "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n" + "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n" + "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
    )
    fs = (None if al_truthy(xa_air_err_p(r)) else xa_air_mod_funcs(tail(r)))
    f1 = xa_air_opt_h_known_clo_local(fs)
    m = xa_air_mk_mod("call-test", None, f1, None)
    s = xa_air_opt_st_find_fn(m, "s")
    tt = xa_air_opt_st_find_fn(m, "tt")
    gg = xa_air_opt_st_find_fn(m, "gg")
    cap = xa_air_opt_st_find_fn(m, "cap")
    bad = xa_air_opt_st_find_fn(m, "bad")
    mv = xa_air_opt_st_find_fn(m, "mv")
    keep = xa_air_opt_st_find_fn(m, "keep")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool(al_num_eq(xa_air_opt_st_count_op(s, "call"), 1)) and
                                    (
                                        al_bool(al_num_eq(xa_air_opt_st_count_op(s, "h.clo.new"), 0)) and
                                        (
                                            al_equal(xa_air_term_op(xa_air_blk_term(xa_air_fn_blocks(tt)[0])), "tailcall") and
                                            (
                                                al_bool((xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(tt)[0])) is None)) and
                                                (
                                                    al_equal(xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(gg)[0])), [["ret-guard", "fix"]]) and
                                                    (
                                                        al_bool(al_num_eq(xa_air_opt_st_count_op(cap, "h.clo.new"), 1)) and
                                                        (
                                                            al_bool(al_num_eq(xa_air_opt_st_count_op(bad, "h.clo.new"), 1)) and
                                                            (
                                                                al_bool(al_num_eq(xa_air_opt_st_count_op(mv, "h.clo.new"), 1)) and
                                                                al_bool(al_num_eq(xa_air_opt_st_count_op(keep, "h.clo.new"), 1))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(keep)
                                else None
                            )
                            if al_truthy(mv)
                            else None
                        )
                        if al_truthy(bad)
                        else None
                    )
                    if al_truthy(cap)
                    else None
                )
                if al_truthy(gg)
                else None
            )
            if al_truthy(tt)
            else None
        )
        if al_truthy(s)
        else None
    )

# Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion.
def xa_air_opt_st_dce_vector_p():
    keep1 = xa_air_mk_inst([["v1", "i64"]], "l.add", [[sym("imm-i"), 1], [sym("imm-i"), 2]], None, None, None)
    dead = xa_air_mk_inst([["v2", "i64"]], "l.add", [[sym("imm-i"), 3], [sym("imm-i"), 4]], None, None, None)
    keep2 = xa_air_mk_inst([["v3", "i64"]], "l.add", [[sym("imm-i"), 5], [sym("imm-i"), 6]], None, None, None)
    keep3 = xa_air_mk_inst([["v4", "i64"]], "l.add", [[sym("imm-i"), 7], [sym("imm-i"), 8]], None, None, None)
    insts = [keep1, dead, keep2, keep3]
    uses = {"v1": 1, "v3": 1, "v4": 1}
    filtered = xa_air_opt_dce_filter_rev(insts, 3, uses, None, None)
    kept = xa_air_opt_dce_filter_rev(insts, 3, map_put(uses, "v2", 1), None, None)
    return (
        al_equal(head(filtered), [keep1, keep2, keep3]) and
        (al_eq(head(kept), insts) and al_bool((nth(2, kept) is None)))
    )

# Check every current shortcut member against the authoritative effects/flags, not the optimized path itself.
def xa_air_opt_st_shortcuts_p(ops):
    if (ops is None):
        return True
    else:
        op = head(ops)
        info = xa_air_op_info(op)
        pure = xa_air_opt_dce_pure_fast_p(op)
        return (
            (
                (
                    (
                        xa_air_opt_st_shortcuts_p(tail(ops))
                        if ((not al_truthy(pure)) or
                            (al_num_eq(nth(4, info), 0) and
                                al_num_eq(nth(5, info), 0) and
                                (not al_truthy(xa_air_opt_protected_op_p(op)))))
                        else None
                    )
                    if (not al_truthy(xa_air_opt_gvn_barrier_p(op, [sym("test-metadata")])))
                    else None
                )
                if al_truthy(xa_air_opt_gvn_nonbarrier_fast_p(op))
                else None
            )
            if (not (info is None))
            else None
        )

# Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset.
def xa_air_opt_st_op_shortcuts_p():
    return xa_air_opt_st_shortcuts_p([
        "h.const",
        "h.car",
        "h.cdr",
        "h.eq",
        "h.fx.add",
        "h.fx.sub",
        "h.fx.mul",
        "h.fx.and",
        "h.fx.or",
        "h.fx.xor",
        "h.fx.shl",
        "h.fx.shr",
        "h.fx.eq",
        "h.fx.lt",
        "h.fx.gt",
        "h.fx.le",
        "h.fx.ge",
        "h.is",
        "h.null?",
        "h.refine",
        "h.str.len",
        "h.str.byte",
        "h.vec.len",
        "h.vec.ref",
        "l.add",
        "l.and",
        "l.add.ovf",
        "l.eq",
        "l.fix.word",
        "l.fadd",
        "l.fsub",
        "l.fmul",
        "l.fdiv",
        "l.fsqrt",
        "l.fma",
        "l.fcmp",
        "l.gt",
        "l.ge",
        "l.load",
        "l.loadx",
        "l.load.imm",
        "l.lt",
        "l.le",
        "l.mul",
        "l.mul.ovf",
        "l.ne",
        "l.neg",
        "l.not",
        "l.or",
        "l.sub",
        "l.sub.ovf",
        "l.shl",
        "l.shr",
        "l.sar",
        "l.select",
        "l.sext",
        "l.tag",
        "l.tc.load",
        "l.ult",
        "l.ule",
        "l.ugt",
        "l.uge",
        "l.val.bits",
        "l.xor",
        "l.zext"
    ])

# Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge.
def xa_air_opt_st_gvn_precomputed_complement_p():
    lt = "h.fxcmp.lt:vi:x:0"
    ge = "h.fxcmp.ge:vi:x:0"
    av = xa_air_opt_pmap_add(xa_air_opt_pmap_add(xa_air_opt_pmap_empty(), lt, ["lt", "b1", None]), ge, ["ge", "b1", None])
    state = cons(av, [lt, "taken", "untaken"])
    tests = {"lt": lt, "ge": ge}
    term = xa_air_mk_term(
        "br",
        [
            [sym("var"), "ge"],
            [sym("blk-ref"), "yes", [[sym("var"), "x"]]],
            [sym("blk-ref"), "no", [[sym("var"), "y"]]]
        ],
        None,
        None
    )
    yes = xa_air_opt_gvn_in_edge(state, "untaken")
    no = xa_air_opt_gvn_in_edge(state, "taken")
    jyes = xa_air_opt_gvn_term(term, yes, tests)
    jno = xa_air_opt_gvn_term(term, no, tests)
    return (
        al_equal(xa_air_term_op(jyes), "jump") and
        (
            al_equal(xa_air_term_args(jyes), [[sym("blk-ref"), "yes", [[sym("var"), "x"]]]]) and
            (
                al_equal(xa_air_term_op(jno), "jump") and
                (
                    al_equal(xa_air_term_args(jno), [[sym("blk-ref"), "no", [[sym("var"), "y"]]]]) and
                    al_eq(term, xa_air_opt_gvn_term(term, xa_air_opt_pmap_inter(yes, no), tests))
                )
            )
        )
    )

# Verify that two successive fusions keep all three joins' edge values in SSA order.
def xa_air_opt_st_fd_chain_p():
    src = ("(air-module fd_chain\n" + "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n" + "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n" + "    (block h1 () (jump j1 x))\n" + "    (block c1 () (jump j1 y))\n" + "    (block j1 ((a i64)) (br test h2 c2))\n" + "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n" + "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n" + "    (block j2 ((b i64)) (br test h3 c3))\n" + "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n" + "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n" + "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))")
    pr = xa_air_parse_str(src)
    m = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    fn = (None if (m is None) else xa_air_opt_st_find_fn(m, "f"))
    return (
        (
            (
                lambda idx:
                    (
                        lambda fd:
                            (
                                lambda p:
                                    (
                                        lambda f:
                                            (
                                                lambda j:
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    head(xa_air_verify_mod(xa_air_mk_mod("fd_chain", None, [f], None)))
                                                                    if al_equal(xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f), j)), [["a", "i64", None], ["b", "i64", None], ["r", "i64", None]])
                                                                    else None
                                                                )
                                                                if (not (j is None))
                                                                else None
                                                            )
                                                            if al_num_eq(al_len(xa_air_fn_blocks(f)), 4)
                                                            else None
                                                        )
                                                        if al_truthy(tail(fd))
                                                        else None
                                                    )
                                            )(xa_air_fn_blkidx(f).get("j3"))
                                    )(xa_air_opt_rebuild_fn(fn, nth(0, p)))
                            )(xa_air_opt_prune_unreachable_core(head(fd), idx))
                    )(xa_air_opt_l_fuse_diamonds_core(xa_air_fn_blocks(fn), idx, None, None))
            )(xa_air_fn_blkidx(fn))
            if al_truthy(head(xa_air_verify_mod(m)))
            else None
        )
        if al_truthy(fn)
        else None
    )

# End-to-end optimizer self-test suite verifying AIR-H (facts, check elision, catch isolation, subkinds, cfold,
# inlining/caps), AIR-L (strength reduction, div/rem, tag0, f64 box forwarding, jump threading, coalescing), and H->L.
def xa_air_opt_selftest():
    h_src = ("(air-module opt_h_test\n" + "  (func h_facts ((a val) (b val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (s val) (h.fx.add a b))\n" + "      (= (s2 val) (h.check (kind fix) s))\n" + "      (= (c0 b1) (h.is (kind fix) s2))\n" + "      (br c0 ok dead))\n" + "    (block ok ()\n" + "      (= (p val) (h.cons s2 b))\n" + "      (= (p2 val) (h.check (kind pair) p))\n" + "      (= (np b1) (h.null? p2))\n" + "      (br np dead ok2))\n" + "    (block ok2 ()\n" + "      (= (v val) (h.vec.new s2 b))\n" + "      (= (v2 val) (h.check (kind vec) v))\n" + "      (ret v2))\n" + "    (block dead ()\n" + "      (= (z val) (h.const (i 99)))\n" + "      (ret z)))\n" + "  (func h_refine_no_hoist ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 then_b else_b))\n" + "    (block then_b ()\n" + "      (= (xr val) (h.refine x (fact (kind pair))))\n" + "      (= (xc val) (h.check (kind pair) xr))\n" + "      (ret xc))\n" + "    (block else_b ()\n" + "      (= (xe val) (h.check (kind pair) x))\n" + "      (ret xe)))\n" + "  (func h_caret_names ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (^r b1) (h.null? x))\n" + "      (= (r val) (h.cdr x))\n" + "      (br ^r none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some () (ret r)))\n" + "  (func h_jt_join ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n" + "      (= (hd val) (h.car x))\n" + "      (jump (join hd)))\n" + "    (block notp ()\n" + "      (= (nv val) (h.const nil))\n" + "      (jump (join nv)))\n" + "    (block join ((v val))\n" + "      (= (z b1) (h.null? v))\n" + "      (br z empty full))\n" + "    (block empty ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block full () (ret v)))\n" + "  (func h_jt_loop ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (z val) (h.const (i 0)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (empty val) (h.const nil))\n" + "      (= (start b1) (h.eq z z))\n" + "      (= (gate b1) (h.null? x))\n" + "      (br gate skip (head start empty z)))\n" + "    (block skip () (ret z))\n" + "    (block head ((prev b1) (v val) (n val))\n" + "      (= (next b1) (h.null? v))\n" + "      (br prev body (done n)))\n" + "    (block body ()\n" + "      (= (m val) (h.add n one))\n" + "      (jump (head next z m)))\n" + "    (block done ((total val)) (ret total)))\n" + "  (func h_cc_chain ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (r val) (h.cdr x))\n" + "      (= (z b1) (h.null? r))\n" + "      (br z none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a)))\n" + "  (func h_eq_facts ((x val) (y val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons y y))\n" + "      (= (e b1) (h.eq x p))\n" + "      (br e same diff))\n" + "    (block same ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a))\n" + "    (block diff () (ret y)))\n" + "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n" + "    (block entry ((x val) (f b1))\n" + "      (= (a val) (h.car x))\n" + "      (br f yes no))\n" + "    (block yes () (jump join))\n" + "    (block no () (jump join))\n" + "    (block join ()\n" + "      (= (b val) (h.car x))\n" + "      (ret a b)))\n" + "  (func h_gvn_false ((x val)) -> (b1)\n" + "    (block entry ((x val))\n" + "      (= (a b1) (h.is (kind pair) x))\n" + "      (br a yes no))\n" + "    (block yes () (ret a))\n" + "    (block no ()\n" + "      (= (b b1) (h.is (kind pair) x))\n" + "      (ret b)))\n" + "  (func h_cfold_wrap ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (hi val) (h.const (i 1152921504606846975)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (w val) (h.fx.add hi one))\n" + "      (= (big val) (h.add hi one))\n" + "      (= (c0 b1) (h.fx.lt w one))\n" + "      (br c0 yes_b no_b))\n" + "    (block yes_b ()\n" + "      (= (s val) (h.fx.add w big))\n" + "      (ret s))\n" + "    (block no_b ()\n" + "      (ret big)))\n" + "  (func h_catch_keep () -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ()\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (c b1) (h.eq nil nil))\n" + "      (br c ok dead))\n" + "    (block ok ()\n" + "      (h.catch.exit)\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block dead ()\n" + "      (h.catch.exit)\n" + "      (= (d val) (h.const (i 8)))\n" + "      (ret d))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (ret hv)))\n" + "  (func catch_leak ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((x val))\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (r val) (call may_throw))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (h.catch.exit)\n" + "      (ret xf))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (= (x2 val) (h.check (kind fix) x))\n" + "      (ret x2)))\n" + "  (func vec_subkind ((s val)) -> (b1)\n" + "    (attrs (effects trap))\n" + "    (block entry ((s val))\n" + "      (= (v val) (h.check (kind vec) s))\n" + "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n" + "      (ret is_rf)))\n" + "  (func h_eq_t_sym () -> (b1 b1)\n" + "    (block entry ()\n" + "      (= (ct val) (h.const t))\n" + "      (= (cst val) (h.const (sym t)))\n" + "      (= (e1 b1) (h.eq ct cst))\n" + "      (= (cfoo_u val) (h.const (sym FOO)))\n" + "      (= (cfoo_l val) (h.const (sym foo)))\n" + "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n" + "      (ret e1 e2)))\n" + "  (func h_inl_leaf ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (c1 val) (h.const (i 1)))\n" + "      (= (r val) (h.fx.add x c1))\n" + "      (ret r)))\n" + "  (func h_inl_ret_nil ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (ret nil)))\n" + "  (func h_inl_noinline ((x val)) -> (val)\n" + "    (attrs noinline)\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_cap_io ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_2blk ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y)))\n" + "  (func h_inl_diamond ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (= (c b1) (h.null? x))\n" + "      (br c tb fb))\n" + "    (block tb ()\n" + "      (= (t0 val) (h.const (i 10)))\n" + "      (jump (join t0)))\n" + "    (block fb ()\n" + "      (= (f0 val) (h.const (i 20)))\n" + "      (jump (join f0)))\n" + "    (block join ((res val))\n" + "      (ret res)))\n" + "  (func h_inl_loop ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (hdr x)))\n" + "    (block hdr ((v val))\n" + "      (= (c b1) (h.null? v))\n" + "      (br c done hdr_loop))\n" + "    (block hdr_loop ()\n" + "      (jump (hdr v)))\n" + "    (block done ()\n" + "      (ret x)))\n" + "  (func h_inl_mv ((x val)) -> (val val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y x)))\n" + "  (func h_inl_caller ((a val) (b val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (r1 val) (call (sym h_inl_leaf) a))\n" + "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n" + "      (= (r3 val) (call (sym h_inl_noinline) r1))\n" + "      (= (r4 val) (call (sym h_inl_2blk) r2))\n" + "      (= (r5 val) (call (sym h_inl_diamond) r4))\n" + "      (= (r6 val) (h.cons r3 r5))\n" + "      (ret r6 r1)))\n" + "  (func h_inl_rej_multi ((x val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (a val) (call (sym h_inl_loop) x))\n" + "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n" + "      (ret b c)))\n" + "  (func h_fxshr_add_fix ((x val)) -> (val val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (sh val) (h.fx.shr xf k1))\n" + "      (= (c1 val) (h.const (i 10)))\n" + "      (= (c5 val) (h.const (i 5)))\n" + "      (= (s1 val) (h.add sh c1))\n" + "      (= (s2 val) (h.sub c5 sh))\n" + "      (= (c2 val) (h.check (kind fix) s1))\n" + "      (= (c3 val) (h.check (kind fix) s2))\n" + "      (ret c2 c3)))\n" + "  (func h_inl_self ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_inl_self) n))\n" + "      (ret r)))\n" + "  (func h_inl_cap_ok ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps io))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym h_inl_cap_io) a))\n" + "      (ret r)))\n" + "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n" + "    (attrs (effects read write alloc move hp trap div sync))\n" + "    (block entry ((a val) (b val))\n" + "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n" + "      (= (fc val) (h.check (kind f64) f))\n" + "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n" + "      (= (sc val) (h.check (kind string) s))\n" + "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n" + "      (= (nc val) (h.check (kind fix) n))\n" + "      (= (m val) (call.rt (sym rt_b_make_map)))\n" + "      (= (mc val) (h.check (kind map) m))\n" + "      (= (y val) (call.rt (sym rt_b_sym) sc))\n" + "      (= (yc val) (h.check (kind symbol) y))\n" + "      (ret fc sc nc mc yc))))\n")
    hp = xa_air_parse_str(h_src)
    hr = (hp if al_truthy(xa_air_err_p(hp)) else xa_air_opt_h_mod(tail(hp)))
    hmod = (None if al_truthy(xa_air_err_p(hr)) else tail(hr))
    hver = ([None, ["parse/opt error"]] if (hmod is None) else xa_air_verify_mod(hmod))
    fn_hf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_facts"))
    fn_hn = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_refine_no_hoist"))
    fn_hc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_cfold_wrap"))
    fn_hk = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_catch_keep"))
    fn_cl = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "catch_leak"))
    fn_vs = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "vec_subkind"))
    fn_eq = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_eq_t_sym"))
    fn_inlc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_caller"))
    fn_inls = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_self"))
    fn_inlio = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_cap_ok"))
    fn_inlrj = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_rej_multi"))
    fn_fxshr = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_fxshr_add_fix"))
    fn_rtf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_rt_facts"))
    cl_hnd_insts = (
        xa_air_blk_insts(xa_air_fn_blocks(fn_cl)[1])
        if ((not (fn_cl is None)) and (al_len(xa_air_fn_blocks(fn_cl)) >= 2))
        else None
    )
    cl_hnd_chk_kept = (
        al_bool((not (cl_hnd_insts is None))) and
        al_bool(al_num_eq(xa_air_opt_st_count_op_insts(cl_hnd_insts, 0, al_len(cl_hnd_insts), "h.check", 0), 1))
    )
    eq_insts = (
        xa_air_blk_insts(xa_air_fn_blocks(fn_eq)[0])
        if ((not (fn_eq is None)) and (al_len(xa_air_fn_blocks(fn_eq)) >= 1))
        else None
    )
    refined_flist = [["kind", "vec"], ["kind", "raw-f64-struct"]]
    fx_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.fx.add"))
    cons_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.cons"))
    vec_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.vec.new"))
    l_src = ("(air-module opt_l_test\n" + "  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (w0 i64) (l.val.bits fv))\n" + "      (= (w1 i64) (l.mul x (i 8)))\n" + "      (= (w2 i64) (l.add w0 w1))\n" + "      (= (w3 i64) (l.add w2 (i 0)))\n" + "      (= (fx0 val) (l.fix.word w3))\n" + "      (= (rt1 i64) (l.val.bits fx0))\n" + "      (= (rt2 val) (l.fix.word w0))\n" + "      (= (dead i64) (l.add (i 10) (i 20)))\n" + "      (= (cmp b1) (l.lt (i 3) (i 5)))\n" + "      (br cmp pt deadb))\n" + "    (block pt ()\n" + "      (jump (done fx0 rt2 rt1)))\n" + "    (block deadb ()\n" + "      (= (z i64) (l.sdiv x (i 0)))\n" + "      (ret fv fv x))\n" + "    (block done ((r0 val) (r1 val) (r2 i64))\n" + "      (ret r0 r1 r2)))\n" + "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ((a val) (b val) (c val))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) c)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((a val) (b val) (d i64) (d2 i64))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (q i64) (l.sdiv d d2))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) b)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_valbits_const ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c8 val) (h.const (i 8)))\n" + "      (= (w8 i64) (l.val.bits c8))\n" + "      (= (m i64) (l.mul x w8))\n" + "      (= (c0 val) (h.const (i 0)))\n" + "      (= (w0 i64) (l.val.bits c0))\n" + "      (= (r i64) (l.add m w0))\n" + "      (= (cn val) (h.const nil))\n" + "      (= (wn i64) (l.val.bits cn))\n" + "      (= (rn b1) (l.eq wn (i 7)))\n" + "      (br rn then_b else_b))\n" + "    (block then_b ()\n" + "      (ret r))\n" + "    (block else_b ()\n" + "      (ret x)))\n" + "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (y i32))\n" + "      (= (q8 i64) (l.udiv x (i 8)))\n" + "      (= (r8 i64) (l.urem x (i 8)))\n" + "      (= (q3 i64) (l.udiv x (i 3)))\n" + "      (= (r7 i64) (l.urem x (i 7)))\n" + "      (= (q0 i64) (l.udiv x (i 0)))\n" + "      (= (q32 i32) (l.udiv y (i 3)))\n" + "      (ret q8 r8 q3 r7 q0 q32)))\n" + "  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n" + "    (block entry ((a f64) (b f64) (flag b1))\n" + "      (br flag fast slow))\n" + "    (block fast ()\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block slow ()\n" + "      (= (k b1) (l.fcmp (sym olt) a b))\n" + "      (= (vt2 val) (h.const t))\n" + "      (= (vn2 val) (h.const nil))\n" + "      (= (sv val) (l.select k vt2 vn2))\n" + "      (jump (join sv)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret (i 1)))\n" + "    (block f_blk ()\n" + "      (ret (i 0))))\n" + "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n" + "    (block entry ((a f64) (b f64))\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret r0))\n" + "    (block f_blk ()\n" + "      (ret r0)))\n" + "  (func l_tag_valbits_and7 () -> (i64)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ()\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (b i64) (l.val.bits v))\n" + "      (= (tg i64) (l.and b (i 7)))\n" + "      (= (c b1) (l.eq tg (i 5)))\n" + "      (br c ok bad))\n" + "    (block ok ()\n" + "      (ret tg))\n" + "    (block bad ()\n" + "      (ret (i 0))))\n" + "  (func l_f64_box_fwd ((x f64)) -> (f64)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (= (z f64) (l.fadd y x))\n" + "      (ret z)))\n" + "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64) (k i64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type i64) p2 (i 8) k)\n" + "      (= (v2 val) (l.tag p2 (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (ret y v2)))\n" + "  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n" + "    (block entry ((b8 i8) (u i64))\n" + "      (= (z i64) (l.zext (type i64) b8))\n" + "      (= (s1 i64) (l.shl z (i 3)))\n" + "      (= (r1 i64) (l.sar s1 (i 3)))\n" + "      (= (s2 i64) (l.shl u (i 3)))\n" + "      (= (r2 i64) (l.sar s2 (i 3)))\n" + "      (ret r1 r2)))\n" + "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n" + "    (block entry ((x i64) (n i64) (w i32))\n" + "      (= (m i64) (l.and (i 63) n))\n" + "      (jump (shift)))\n" + "    (block shift ()\n" + "      (= (a i64) (l.shr x m))\n" + "      (= (b i32) (l.sar w m))\n" + "      (ret a b m)))\n" + "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (q2 i64) (l.sdiv x (i 2)))\n" + "      (= (r4 i64) (l.srem x (i 4)))\n" + "      (= (q3 i64) (l.sdiv x (i 3)))\n" + "      (= (r7 i64) (l.srem x (i 7)))\n" + "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n" + "      (= (wb i64) (l.val.bits fv))\n" + "      (= (tg0 i64) (l.and wb (i 7)))\n" + "      (ret q2 r4 q3 r7 q1b tg0)))\n" + "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n" + "    (block entry ((x i64))\n" + "      (= (a1 i64) (l.add x (i 8)))\n" + "      (= (a2 i64) (l.add a1 (i 16)))\n" + "      (= (b1 i64) (l.add x (i 10)))\n" + "      (= (b2 i64) (l.sub b1 (i 10)))\n" + "      (= (c1 i64) (l.add x (i 5)))\n" + "      (= (c2 i64) (l.sub c1 (i 12)))\n" + "      (= (d1 i64) (l.add x (i 2000000000)))\n" + "      (= (d2 i64) (l.add d1 (i 2000000000)))\n" + "      (ret a2 b2 c2 d2)))\n" + "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n" + "    (block entry ((x i64) (n i64))\n" + "      (= (a b1) (l.ult x n))\n" + "      (br a yes no))\n" + "    (block yes ()\n" + "      (= (yt b1) (l.ult x n))\n" + "      (br yt (out (i 1)) wrong))\n" + "    (block no ()\n" + "      (= (nt b1) (l.ult x n))\n" + "      (br nt wrong (out (i 2))))\n" + "    (block wrong () (ret (i 3)))\n" + "    (block out ((v i64)) (ret v)))\n" + "  (func l_gvn_valload ((v val)) -> (i64 i64)\n" + "    (block entry ((v val))\n" + "      (= (a i64) (l.load (type i64) v (i -5)))\n" + "      (= (b i64) (l.load (type i64) v (i -5)))\n" + "      (ret a b)))\n" + "  (func l_jt_noparam ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c b1) (l.eq x (i 7)))\n" + "      (br c pa j))\n" + "    (block pa ()\n" + "      (= (y i64) (l.add x (i 1)))\n" + "      (= (e b1) (l.eq y (i 9)))\n" + "      (br e out j))\n" + "    (block out () (ret y))\n" + "    (block j ()\n" + "      (= (d b1) (l.eq x (i 7)))\n" + "      (br d yes no))\n" + "    (block yes () (ret (i 1)))\n" + "    (block no () (ret (i 2))))\n" + "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n" + "    (block entry ((p ptr))\n" + "      (= (a i64) (l.load (type i64) p (i 0)))\n" + "      (l.store (type i64) p (i 0) (i 42))\n" + "      (= (b i64) (l.load (type i64) p (i 0)))\n" + "      (ret a b)))\n" + "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (a i64) (l.val.bits v))\n" + "      (br flag call_arm join))\n" + "    (block call_arm ()\n" + "      (= (w val) (call.rt (sym rt_b_cons) v v))\n" + "      (jump join))\n" + "    (block join ()\n" + "      (= (b i64) (l.val.bits v))\n" + "      (ret a b)))\n" + "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n" + "    (block entry ((v val (immutable)))\n" + "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n" + "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n" + "      (ret a b)))\n" + "  (func l_zext_cmp ((f b1)) -> (b1)\n" + "    (block entry ((f b1))\n" + "      (= (w i64) (l.zext (type i64) f))\n" + "      (= (p b1) (l.eq (i 1) w))\n" + "      (ret p)))\n" + "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (b0 i64) (l.val.bits v))\n" + "      (= (t0 i64) (l.and b0 (i 7)))\n" + "      (br flag single_p other_p))\n" + "    (block single_p ()\n" + "      (= (b1 i64) (l.val.bits v))\n" + "      (= (t1 i64) (l.and b1 (i 7)))\n" + "      (jump (join t1)))\n" + "    (block other_p ()\n" + "      (jump (join t0)))\n" + "    (block join ((jv i64))\n" + "      (= (b2 i64) (l.val.bits v))\n" + "      (ret jv b2)))\n" + "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n" + "    (block entry ((x val) (n i64))\n" + "      (jump (hdr x n)))\n" + "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n" + "      (= (c b1) (l.gt pn (i 0)))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (n1 i64) (l.sub pn (i 1)))\n" + "      (jump (hdr px n1)))\n" + "    (block done ()\n" + "      (ret px pn)))\n" + "  (func l_merge_chain ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (a i64) (l.add x (i 1)))\n" + "      (jump (b1 a)))\n" + "    (block b1 ((p1 i64))\n" + "      (= (b i64) (l.add p1 (i 2)))\n" + "      (jump (b2 b)))\n" + "    (block b2 ((p2 i64))\n" + "      (ret p2)))\n" + "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n" + "    (block entry ((x i64) (f b1))\n" + "      (br f hot_b cold_pre))\n" + "    (block hot_b ()\n" + "      (jump cold_dst))\n" + "    (block cold_pre ()\n" + "      (ret x))\n" + "    (block cold_dst () (attrs cold)\n" + "      (ret (i 0))))\n" + "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((x val (immutable)) (v val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_const_keep ((v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((v val))\n" + "      (= (c val) (h.const (i 0)))\n" + "      (jump (b1 c)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n" + "    (attrs (effects) (caps))\n" + "    (block entry ((x val))\n" + "      (= (k i64) (l.val.bits x))\n" + "      (jump b1))\n" + "    (block b1 ()\n" + "      (= (rx val) (h.refine x (fact fix)))\n" + "      (ret rx k)))\n" + "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((x val) (a i64) (b i64))\n" + "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n" + "      (jump (t1 a)))\n" + "    (block t1 ((p i64))\n" + "      (ret p)))\n" + "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n" + "    (attrs (effects read) (caps))\n" + "    (block entry ((x val) (base ptr))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n" + "      (ret n)))\n" + "  (func l_sc_atomic_tag ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (tag 1)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))\n" + "  (func l_sc_atomic_kind ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (kind pair)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v))))\n")
    lp = xa_air_parse_str(l_src)
    lr = (lp if al_truthy(xa_air_err_p(lp)) else xa_air_opt_l_mod(tail(lp)))
    lmod = (None if al_truthy(xa_air_err_p(lr)) else tail(lr))
    lver = ([None, ["parse/opt error"]] if (lmod is None) else xa_air_verify_mod(lmod))
    fn_ls = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sr_tag0"))
    fn_lc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_coalesce_ok"))
    fn_lb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_coalesce_barrier"))
    fn_lvc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_valbits_const"))
    fn_lud = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_udivrem_sr"))
    fn_cbr = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_cbr_select"))
    fn_cbk = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_cbr_keep_multi"))
    fn_ltg = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_tag_valbits_and7"))
    fn_lff = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_f64_box_fwd"))
    fn_lfb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_f64_box_barrier"))
    fn_lss = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sar_shl_61"))
    fn_lsd = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sdivrem_sr"))
    fn_lms = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_masked_shifts"))
    fn_las = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_add_sub_reassoc"))
    fn_ltc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_tag_cse_spred"))
    fn_gvh = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_gvn_diamond"))
    fn_gvf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_gvn_false"))
    fn_gvg = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_guard"))
    fn_gvs = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_store"))
    fn_gva = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_safepoint"))
    fn_gvi = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_immutable"))
    fn_jtj = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_jt_join"))
    fn_jtloop = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_jt_loop"))
    fn_crt = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_caret_names"))
    fn_ccc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_cc_chain"))
    fn_eqf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_eq_facts"))
    fn_gvv = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_valload"))
    fn_jtl = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_jt_noparam"))
    fn_zb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_zext_cmp"))
    fn_invp = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_inv_bparam"))
    fn_mch = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_merge_chain"))
    fn_mcs = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_merge_cold_split"))
    fn_lenof = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sc_lenof_rename"))
    lenof_ld = (None if (fn_lenof is None) else xa_air_opt_st_find_inst(fn_lenof, "l.load"))
    shl_lvc = (None if (fn_lvc is None) else xa_air_opt_st_find_inst(fn_lvc, "l.shl"))
    e2e_src = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)"
    e2e_h0 = xa_air_lower_str("opt_e2e", e2e_src)
    e2e_h1 = (e2e_h0 if al_truthy(xa_air_err_p(e2e_h0)) else xa_air_opt_h_mod(tail(e2e_h0)))
    e2e_hv = ([None, None] if al_truthy(xa_air_err_p(e2e_h1)) else xa_air_verify_mod(tail(e2e_h1)))
    e2e_l0 = (e2e_h1 if al_truthy(xa_air_err_p(e2e_h1)) else xa_air_h2l_mod(tail(e2e_h1)))
    e2e_l1 = (e2e_l0 if al_truthy(xa_air_err_p(e2e_l0)) else xa_air_opt_l_mod(tail(e2e_l0)))
    e2e_lv = ([None, None] if al_truthy(xa_air_err_p(e2e_l1)) else xa_air_verify_mod(tail(e2e_l1)))
    fn_sum2 = (None if al_truthy(xa_air_err_p(e2e_l1)) else xa_air_opt_st_find_fn(tail(e2e_l1), "sum2"))
    cap_src = ("(air-module cap_rej_test\n" + "  (func cap_callee ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func cap_caller ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym cap_callee) a))\n" + "      (ret r))))\n")
    cap_p = xa_air_parse_str(cap_src)
    cap_o = (cap_p if al_truthy(xa_air_err_p(cap_p)) else xa_air_opt_h_mod(tail(cap_p)))
    fn_cap_rej = (None if al_truthy(xa_air_err_p(cap_o)) else xa_air_opt_st_find_fn(tail(cap_o), "cap_caller"))
    eff_src = ("(air-module unpriv_eff_test\n" + "  (func f ((a val) (b val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n" + "      (ret p))))\n")
    eff_p = xa_air_parse_str(eff_src)
    eff_o = (eff_p if al_truthy(xa_air_err_p(eff_p)) else xa_air_opt_l_mod(tail(eff_p)))
    eff_v = ([None, None] if al_truthy(xa_air_err_p(eff_o)) else xa_air_verify_mod(tail(eff_o)))
    fn_eff_unpriv = (None if al_truthy(xa_air_err_p(eff_o)) else xa_air_opt_st_find_fn(tail(eff_o), "f"))
    checks = [
        xa_air_opt_st_check(xa_air_opt_st_dce_vector_p(), "dce-vector-reuse"),
        xa_air_opt_st_check(xa_air_opt_st_op_shortcuts_p(), "op-shortcuts-match-metadata"),
        xa_air_opt_st_check(xa_air_opt_st_gvn_precomputed_complement_p(), "h-gvn-precomputed-complement"),
        xa_air_opt_st_check(xa_air_opt_st_fd_chain_p(), "l-fuse-diamond-chain"),
        xa_air_opt_st_check(al_bool((not (head(hver) is None))), "h-verify"),
        xa_air_opt_st_check((
            al_bool((not (fn_hf is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hf, "h.check"), 0))
        ), "h-check-elided"),
        xa_air_opt_st_check((al_bool((not (fn_hf is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hf)), 3))), "h-dead-blk-pruned"),
        xa_air_opt_st_check((xa_air_v_has_fact_p(xa_air_inst_facts(fx_inst), "fix") if (not (fx_inst is None)) else None), "h-fact-fix"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(cons_inst), ["kind", "pair"])
            if (not (cons_inst is None))
            else None
        ), "h-fact-pair"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(vec_inst), ["kind", "vec"])
            if (not (vec_inst is None))
            else None
        ), "h-fact-vec"),
        xa_air_opt_st_check((
            al_bool((not (fn_hn is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hn, "h.check"), 1))
        ), "h-no-hoist-refine"),
        xa_air_opt_st_check((xa_air_opt_st_has_const_i_p(fn_hc, -1152921504606846976) if (not (fn_hc is None)) else None), "h-fx-wrap-fold"),
        xa_air_opt_st_check((
            al_bool((not (fn_hc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hc, "h.add"), 1))
        ), "h-bigint-kept"),
        xa_air_opt_st_check((al_bool((not (fn_hc is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hc)), 2))), "h-br-folded"),
        xa_air_opt_st_check((al_bool((not (fn_hk is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hk)), 3))), "h-catch-kept"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cl, "h.check"), 2))
                if al_truthy(cl_hnd_chk_kept)
                else None
            )
            if (not (fn_cl is None))
            else None
        ), "h-catch-no-leak"),
        xa_air_opt_st_check((
            (
                (
                    (
                        (
                            xa_air_opt_h_facts_disjoint_p(refined_flist, "raw-i64-struct")
                            if al_truthy(xa_air_opt_h_facts_satisfy_p(refined_flist, "raw-f64-struct"))
                            else None
                        )
                        if al_truthy(xa_air_opt_h_facts_satisfy_p([["kind", "raw-f64-struct"]], "vec"))
                        else None
                    )
                    if (xa_air_opt_h_facts_disjoint_p([["kind", "vec"]], "raw-f64-struct") is None)
                    else None
                )
                if al_num_eq(xa_air_opt_st_count_op(fn_vs, "h.is"), 1)
                else None
            )
            if (not (fn_vs is None))
            else None
        ), "h-vec-subkind-sym"),
        xa_air_opt_st_check((
            (
                (
                    xa_air_opt_st_all_heq_true_p(eq_insts, 0, al_len(eq_insts))
                    if al_num_eq(xa_air_opt_st_count_op(fn_eq, "h.eq"), 2)
                    else None
                )
                if (not (eq_insts is None))
                else None
            )
            if (not (fn_eq is None))
            else None
        ), "h-eq-t-sym-fold"),
        xa_air_opt_st_check(al_bool((not (head(lver) is None))), "l-verify"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.mul"), 0))
        ), "l-sr-mul-to-shl"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.shl"), 1))
        ), "l-sr-shl-emitted"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_ls, "l.fix.word", "tag0", True), 1))
        ), "l-tag0-fixword"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.val.bits"), 1))
        ), "l-roundtrip-valbits"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.fix.word"), 1))
        ), "l-roundtrip-fixword"),
        xa_air_opt_st_check((al_bool((not (fn_ls is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_ls)), 1))), "l-jump-thread-prune"),
        xa_air_opt_st_check((al_bool((not (fn_ls is None))) and al_bool(al_num_eq((xa_air_fn_effects(fn_ls) & 32), 0))), "l-fix-effects"),
        xa_air_opt_st_check((
            al_bool((not (fn_lc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-total", 48), 1))
        ), "l-coalesce-leader"),
        xa_air_opt_st_check((
            al_bool((not (fn_lc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-member", True), 1))
        ), "l-coalesce-member"),
        xa_air_opt_st_check((
            al_bool((not (fn_lb is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lb, "l.alloc", "alloc-batch-member", True), 0))
        ), "l-coalesce-barrier"),
        xa_air_opt_st_check((
            al_bool((not (fn_lvc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.val.bits"), 0)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.mul"), 0)) and
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.add"), 0))
                )
            )
        ), "l-valbits-const-fold"),
        xa_air_opt_st_check((
            al_bool((not (shl_lvc is None))) and
            al_equal(nth(1, xa_air_inst_args(shl_lvc)), [sym("imm-i"), 6])
        ), "l-valbits-const-shl6"),
        xa_air_opt_st_check((
            al_bool((not (fn_lms is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lms, "l.and"), 1)) and
                (
                    al_equal(nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.shr"))), [sym("var"), "n"]) and
                    al_equal(nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.sar"))), [sym("var"), "n"])
                )
            )
        ), "l-bypass-mod64-shift-count-only"),
        xa_air_opt_st_check((al_bool((not (fn_lvc is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_lvc)), 1))), "l-valbits-nil-prune"),
        xa_air_opt_st_check((
            al_bool((not (fn_sum2 is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_sum2, "l.val.bits"), 2))
        ), "e2e-sum2-const-valbits"),
        xa_air_opt_st_check((
            al_bool((not (fn_lud is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.udiv"), 2)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.urem"), 0)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.umulh"), 2)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.and"), 1))
                    )
                )
            )
        ), "l-udivrem-sr"),
        xa_air_opt_st_check((
            al_bool((not (fn_cbr is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbr, "l.select"), 0)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbr, "l.val.bits"), 0))
            )
        ), "l-cbr-select-elim"),
        xa_air_opt_st_check((
            al_bool((not (fn_cbk is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbk, "l.select"), 1))
        ), "l-cbr-keep-multi-use"),
        xa_air_opt_st_check(xa_air_opt_st_call_specialization_p(), "h-known-call-specialization"),
        xa_air_opt_st_check((
            al_bool((not (fn_inlc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlc, "call"), 1)) and
                (
                    al_bool((al_len(xa_air_fn_blocks(fn_inlc)) >= 5)) and
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlc, "h.fx.add"), 1))
                )
            )
        ), "h-inline-leaf-multiblk"),
        xa_air_opt_st_check((
            al_bool((not (fn_inlrj is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlrj, "call"), 2))
        ), "h-inline-reject-loop-mv"),
        xa_air_opt_st_check((
            al_bool((not (fn_fxshr is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_fxshr, "h.check"), 1))
        ), "h-fxshr-add-fix"),
        xa_air_opt_st_check((
            al_bool((not (fn_inls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inls, "call"), 1))
        ), "h-inline-no-self"),
        xa_air_opt_st_check((
            al_bool((not (fn_inlio is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlio, "call"), 0))
        ), "h-inline-caps-ok"),
        xa_air_opt_st_check((
            al_bool((not (fn_cap_rej is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cap_rej, "call"), 1))
        ), "h-inline-caps-reject"),
        xa_air_opt_st_check((
            al_bool((not (fn_rtf is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_rtf, "h.check"), 0))
        ), "h-rt-proven-facts"),
        xa_air_opt_st_check((
            al_bool((not (fn_ltg is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltg, "l.and"), 0)) and
                al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_ltg)), 1))
            )
        ), "l-tag-valbits-and7"),
        xa_air_opt_st_check((
            al_bool((not (fn_lff is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lff, "l.load"), 0))
        ), "l-f64-box-fwd"),
        xa_air_opt_st_check((
            al_bool((not (fn_lfb is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lfb, "l.load"), 1))
        ), "l-f64-box-barrier"),
        xa_air_opt_st_check((
            al_bool((not (fn_lss is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lss, "l.sar"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lss, "l.shl"), 1))
            )
        ), "l-sar-shl-61"),
        xa_air_opt_st_check((
            al_bool((not (fn_lsd is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.sdiv"), 0)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.srem"), 0)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.mulh"), 3)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.and"), 0))
                    )
                )
            )
        ), "l-sdivrem-sr-tag0"),
        xa_air_opt_st_check((
            al_bool((not (fn_las is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_las, "l.add"), 3)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_las, "l.sub"), 1))
            )
        ), "l-add-sub-reassoc"),
        xa_air_opt_st_check((
            al_bool((not (fn_ltc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltc, "l.val.bits"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltc, "l.and"), 1))
            )
        ), "l-tag-cse-at-join"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvh, "h.car"), 1)) if al_truthy(fn_gvh) else None), "h-gvn-diamond"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvf, "h.is"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvf, "h.eq"), 1))
            )
            if al_truthy(fn_gvf)
            else None
        ), "h-gvn-false-edge"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvg, "l.ult"), 1)) and
                al_bool((xa_air_fn_blkidx(fn_gvg).get("wrong") is None))
            )
            if al_truthy(fn_gvg)
            else None
        ), "l-gvn-both-bounds-edges"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvs, "l.load"), 2)) if al_truthy(fn_gvs) else None), "l-gvn-mutable-load"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gva, "l.val.bits"), 2))
            if al_truthy(fn_gva)
            else None
        ), "l-gvn-safepoint-arm"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvi, "l.load.imm"), 1))
            if al_truthy(fn_gvi)
            else None
        ), "l-gvn-immutable-load"),
        xa_air_opt_st_check((
            (
                al_equal(xa_air_opt_st_jump_target(fn_jtj, "notp"), "empty") and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_jtj, "h.null?"), 1))
            )
            if al_truthy(fn_jtj)
            else None
        ), "h-jt-decided-nil-edge"),
        xa_air_opt_st_check((
            al_equal(xa_air_opt_st_jump_target(fn_jtloop, "body"), "head")
            if al_truthy(fn_jtloop)
            else None
        ), "h-jt-unannotated-loop"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_ccc, "h.car", "k0", "pair"), 1))
            if al_truthy(fn_ccc)
            else None
        ), "h-cdr-non-nil-pair-src"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_eqf, "h.car", "k0", "pair"), 1))
            if al_truthy(fn_eqf)
            else None
        ), "h-eq-edge-shares-facts"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvv, "l.load"), 1)) if al_truthy(fn_gvv) else None), "l-gvn-val-base-load"),
        xa_air_opt_st_check((
            (
                al_bool((xa_air_fn_blkidx(fn_jtl).get("j") is None)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_jtl, "l.eq"), 2))
            )
            if al_truthy(fn_jtl)
            else None
        ), "l-jt-paramless-join"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_crt, "h.cdr"), 1)) if al_truthy(fn_crt) else None), "h-caret-ssa-names"),
        xa_air_opt_st_check(xa_air_opt_st_jt_bigint_p(), "jt-bigint-words"),
        xa_air_opt_st_check(xa_air_opt_st_jt_fix_word_p(), "jt-fix-word-masks"),
        xa_air_opt_st_check(xa_air_opt_st_jt_narrow_p(), "jt-narrow-int-no-fold"),
        xa_air_opt_st_check(xa_air_opt_st_jt_wide_join_p(), "jt-wide-join-region-walk"),
        xa_air_opt_st_check(xa_air_opt_st_jt_merge_use_p(), "jt-merge-use-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_e2e_p(), "h-refold-single-pred-kind"),
        xa_air_opt_st_check(xa_air_opt_st_jt_entry_other_p(), "jt-entry-other-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_cascade_p(), "h-refold-cascade-fixpoint"),
        xa_air_opt_st_check(xa_air_opt_st_refold_repeat_p(), "h-refold-repeat-after-cfold"),
        xa_air_opt_st_check(xa_air_opt_st_facts_dead_edge_p(), "h-facts-dead-edge-joins"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_zb, "l.zext"), 0)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_zb, "l.eq"), 0))
            )
            if al_truthy(fn_zb)
            else None
        ), "l-zext-b1-cmp"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_list_len(xa_air_blk_params(xa_air_fn_blocks(fn_invp)[1])), 1))
            if al_truthy(fn_invp)
            else None
        ), "l-inv-bparam-elim"),
        xa_air_opt_st_check((al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_mch)), 1)) if al_truthy(fn_mch) else None), "l-merge-chain-1blk"),
        xa_air_opt_st_check((
            al_bool((not (xa_air_fn_blkidx(fn_mcs).get("cold_dst") is None)))
            if al_truthy(fn_mcs)
            else None
        ), "l-merge-cold-kept"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(lenof_ld), ["len-of", "x"])
            if al_truthy(lenof_ld)
            else None
        ), "l-sc-lenof-renamed"),
        xa_air_opt_st_check(xa_air_opt_st_long_chain_p(), "l-sc-chain68"),
        xa_air_opt_st_check(xa_air_opt_st_w8_opt_p(), "w8-h-jt-pre-nan-l-fuse-dia"),
        xa_air_opt_st_check(xa_air_opt_st_w8_fd_gates_p(), "w8-l-fuse-dia-safety-gates"),
        xa_air_opt_st_check(al_bool((not (head(e2e_hv) is None))), "e2e-h-verify"),
        xa_air_opt_st_check(al_bool((not (head(e2e_lv) is None))), "e2e-l-verify"),
        xa_air_opt_st_check((
            al_bool((not (head(eff_v) is None))) and
            (
                al_bool((not (fn_eff_unpriv is None))) and
                al_bool(al_num_eq(xa_air_fn_effects(fn_eff_unpriv), 127))
            )
        ), "l-unpriv-callrt-no-eff-forge"),
        xa_air_opt_st_check((
            lambda er:
                (al_bool((head(er) is None)) and al_bool(al_num_eq(xa_air_opt_rn_count(tail(er)), 0)))
        )(xa_air_opt_blks_rpo_opt([], None, None)), "rpo-empty-blocks"),
        xa_air_opt_st_check(xa_air_opt_st_hcase_kept_p(), "h-l-hcase-targets-kept")
    ]
    fails = xa_air_opt_st_collect_fails(checks, None)
    if (fails is None):
        return [True, "xa-air-opt-selftest", xa_list_len(checks)]
    else:
        return [None, "xa-air-opt-selftest", fails]

# Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean.
# local
def xa_air_opt_st_hcase_kept_p():
    src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))"
    pr = xa_air_parse_str(src)
    ho = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    hv = ([None, None] if al_truthy(xa_air_err_p(ho)) else xa_air_verify_mod(tail(ho)))
    hfn = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "f"))
    lo = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    lfn = (None if al_truthy(xa_air_err_p(lo)) else xa_air_opt_st_find_fn(tail(lo), "f"))
    return (
        al_bool((not (head(hv) is None))) and
        (
            al_bool((not (hfn is None))) and
            (
                al_bool(al_num_eq(al_len(xa_air_fn_blocks(hfn)), 3)) and
                (
                    al_bool((not (head(lv) is None))) and
                    (al_bool((not (lfn is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(lfn)), 3)))
                )
            )
        )
    )

# Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
# comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
def xa_air_opt_st_w8_opt_p():
    hsrc = ("(air-module w8_h\n" + "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n" + "      (= (c1 b1) (h.lt i0 n))\n" + "      (br c1 and_2 els_1))\n" + "    (block and_2 ()\n" + "      (= (v2 val) (h.str.byte s i0))\n" + "      (= (v3 val) (h.const (i 59)))\n" + "      (= (c4 b1) (h.num.eq v2 v3))\n" + "      (br c4 thn_0 els_1))\n" + "    (block thn_0 ()\n" + "      (= (v5 val) (h.const (i 1)))\n" + "      (= (r5 val) (h.fx.add i0 v5))\n" + "      (jump ifj_3 r5))\n" + "    (block els_1 ()\n" + "      (jump ifj_3 i0))\n" + "    (block ifj_3 ((mr val))\n" + "      (= (c7 b1) (h.ge mr n))\n" + "      (br c7 thn_4 els_5))\n" + "    (block thn_4 ()\n" + "      (= (z val) (h.const (i 0)))\n" + "      (ret z))\n" + "    (block els_5 ()\n" + "      (= (v9 val) (h.str.byte s mr))\n" + "      (ret v9)))\n" + "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n" + "      (br flag e1 p3))\n" + "    (block p3 () (jump b2 y))\n" + "    (block e1 ()\n" + "      (= (c0 b1) (h.lt x n))\n" + "      (br c0 p1 p2))\n" + "    (block p1 () (jump b x))\n" + "    (block p2 () (jump b y))\n" + "    (block b ((mr val))\n" + "      (= (cb b1) (h.ge mr n))\n" + "      (br cb (b2 mr) s))\n" + "    (block s () (ret mr))\n" + "    (block b2 ((k val))\n" + "      (= (c2 b1) (h.lt k n))\n" + "      (br c2 t2 (o2 k)))\n" + "    (block t2 () (ret x))\n" + "    (block o2 ((r val)) (ret r)))\n" + "  (func nan_safe ((a val) (b val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (c1 b1) (h.lt a b))\n" + "      (br c1 t1 f1))\n" + "    (block t1 ()\n" + "      (= (r1 val) (h.const (i 1)))\n" + "      (ret r1))\n" + "    (block f1 ()\n" + "      (= (c2 b1) (h.ge a b))\n" + "      (br c2 t2 f2))\n" + "    (block t2 ()\n" + "      (= (r2 val) (h.const (i 2)))\n" + "      (ret r2))\n" + "    (block f2 ()\n" + "      (= (r3 val) (h.const (i 3)))\n" + "      (ret r3))))")
    hp = xa_air_parse_str(hsrc)
    ho = (hp if al_truthy(xa_air_err_p(hp)) else xa_air_opt_h_mod_opts(tail(hp), True))
    hv = ([None, None] if al_truthy(xa_air_err_p(ho)) else xa_air_verify_mod(tail(ho)))
    f_pre = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "jt_pre"))
    f_nan = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "nan_safe"))
    lsrc = ("(air-module w8_l\n" + "  (func fuse_dia ((x val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b () (attrs cold)\n" + "      (= (b1 val) (l.load (type val) x (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (a2 val) (l.load (type val) x (i 27)))\n" + "      (jump j2 a2))\n" + "    (block c2b () (attrs cold)\n" + "      (= (b2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 b2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1))))")
    lp = xa_air_parse_str(lsrc)
    lo = (lp if al_truthy(xa_air_err_p(lp)) else xa_air_opt_l_mod(tail(lp)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    f_fd = (None if al_truthy(xa_air_err_p(lo)) else xa_air_opt_st_find_fn(tail(lo), "fuse_dia"))
    return (
        al_bool((not (hv is None))) and
        (
            al_bool((not (head(hv) is None))) and
            (
                al_bool((not (f_pre is None))) and
                (
                    al_bool((xa_air_fn_blkidx(f_pre).get("els_1") is None)) and
                    (
                        al_bool(al_num_eq(xa_list_len(xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f_pre), xa_air_fn_blkidx(f_pre).get("els_5")))), 2)) and
                        (
                            al_bool((not (f_nan is None))) and
                            (
                                al_bool(al_num_eq(xa_air_opt_st_count_op(f_nan, "h.lt"), 1)) and
                                (
                                    al_bool(al_num_eq(xa_air_opt_st_count_op(f_nan, "h.ge"), 1)) and
                                    (
                                        al_bool((not (lv is None))) and
                                        (
                                            al_bool((not (head(lv) is None))) and
                                            (
                                                al_bool((not (f_fd is None))) and
                                                (
                                                    al_bool((xa_air_fn_blkidx(f_fd).get("j1") is None)) and
                                                    al_bool(al_num_eq(xa_air_opt_st_count_op(f_fd, "l.eq"), 1))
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

# Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
# non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
# reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
# alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
def xa_air_opt_st_w8_fd_gates_p():
    src = ("(air-module w8_fd_gates\n" + "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (h.arena.enter)\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 7)))\n" + "      (= (r1 val) (h.arena.exit v1))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 15)))\n" + "      (= (r2 val) (h.arena.exit k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 ptr) (l.addr x))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 ptr) (l.addr y))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 ptr))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (idx val (fix)) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0 (i 8) (i 2))\n" + "      (l.store (type val) p0 (i 16) x)\n" + "      (l.store (type val) p0 (i 24) x)\n" + "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0b (i 8) (i 2))\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (l.store (type val) p0b (i 24) idx)\n" + "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (unique)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0 (i 8) x)\n" + "      (l.store (type val) p0 (i 16) y)\n" + "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0b (i 8) y)\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (young)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1)))\n" + "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (l.load (type val) y (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (h.refine p1 (tag 0)))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2))))")
    pr = xa_air_parse_str(src)
    pv = ([None, None] if al_truthy(xa_air_err_p(pr)) else xa_air_verify_mod(tail(pr)))
    lo = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    names = ["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"]
    return (
        (
            (xa_air_opt_st_w8_fd_joins_kept_p(tail(lo), names) if (not (head(lv) is None)) else None)
            if (not al_truthy(xa_air_err_p(lo)))
            else None
        )
        if (not (head(pv) is None))
        else None
    )

# Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran.
def xa_air_opt_st_w8_fd_joins_kept_p(m, names):
    if (names is None):
        return True
    else:
        fn = xa_air_opt_st_find_fn(m, head(names))
        if ((fn is None) or (xa_air_fn_blkidx(fn).get("j1") is None)):
            return None
        else:
            return xa_air_opt_st_w8_fd_joins_kept_p(m, tail(names))

# Filters a list of self-test check outcomes to collect only non-nil failure names.
def xa_air_opt_st_collect_fails(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_opt_st_collect_fails(tail(xs), (acc if (head(xs) is None) else cons(head(xs), acc)))

