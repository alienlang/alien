// [Alien pure view (rust) | 591 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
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

/// List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
pub type XaAirOptIntList = Vec<i64>;

/// List of SSA variable names used across DCE and fact-propagation passes.
pub type XaAirOptStrList = Vec<String>;

/// SSA variable live use-count map (`vname -> refcount`) for backward DCE.
pub type XaAirOptUseMap = HashMap<String, i64>;

/// String/SSA-name membership set used by persistent-LCA join intersections.
pub type XaAirOptStrSet = HashMap<String, bool>;

/// Basic-block ID membership set used by RPO and CFG reachability traversals.
pub type XaAirOptIntSet = HashMap<i64, bool>;

/// String-to-string lookup map alias for optimizer metadata passes.
pub type XaAirOptStrMap = HashMap<String, String>;

/// Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
/// Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
pub fn xa_air_opt_fx_wrap(n: Val) -> i64 {
    if al_truthy(&(xa_air_l_fixnum_fits(n))) {
        n
    } else {
        let m = 2305843009213693952;
        let r = al_mod(n, m);
        if (r >= 1152921504606846976) {
            (r - m)
        } else {
            r
        }
    }
}

/// Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
pub fn xa_air_opt_pow2_exp_loop(n: Val, p: Val, k: i64) -> i64 {
    if (k > 60) {
        -1
    } else if (n == p) {
        k
    } else if (n < p) {
        -1
    } else {
        xa_air_opt_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))
    }
}

/// Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
/// Used by AIR-L strength reduction to lower constant l.mul into l.shl.
pub fn xa_air_opt_pow2_exp(n: Val) -> i64 {
    if ((!numberp(n)) || (n < 2)) {
        -1
    } else {
        xa_air_opt_pow2_exp_loop(n, 2, 1)
    }
}

/// Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
pub fn xa_air_opt_pow2_val(k: i64, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_air_opt_pow2_val(al_wrap((k - 1)), (acc * 2))
    }
}

/// Unsigned 64-bit less-than comparison on signed two's-complement integers.
/// Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
pub fn xa_air_opt_u64_lt(a: Val, b: Val) -> bool {
    if ((a >= 0) && (b < 0)) {
        true
    } else if ((a < 0) && (b >= 0)) {
        None
    } else {
        (a < b)
    }
}

/// Structural (equal) membership check over a list for fact deduplication and CFG queries.
pub fn xa_air_opt_list_has_eq_p(xs: Vec<Val>, item: Val) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == item) {
        true
    } else {
        xa_air_opt_list_has_eq_p(tail(xs), item)
    }
}

/// Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
pub fn xa_air_opt_facts_add(facts: Vec<Val>, f: Val) -> Vec<Val> {
    if f.is_none() {
        facts
    } else if al_truthy(&(xa_air_opt_list_has_eq_p(facts, f))) {
        facts
    } else {
        cons(f, facts)
    }
}

/// Unions two fact lists into a single deduplicated fact list.
pub fn xa_air_opt_facts_merge(base: Vec<Val>, extra: Vec<Val>) -> Vec<Val> {
    if extra.is_none() {
        base
    } else {
        xa_air_opt_facts_merge(xa_air_opt_facts_add(base, head(extra)), tail(extra))
    }
}

/// Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
pub fn xa_air_opt_attrs_del_loop(attrs: Vec<Val>, key: String, acc: Vec<Val>) -> Vec<Val> {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let it = head(attrs);
        if al_truthy(&(if pairp(it) {
            if (head(it).to_string() == key) {
                true
            } else {
                if (key.len() > 0) {
                    if al_truthy(&({
                            let c = al_at(key, 0);
                            ((c == 40) || (c == 39))
                        })) {
                        (it.to_string() == key)
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        } else {
            (it.to_string() == key)
        })) {
            xa_air_opt_attrs_del_loop(tail(attrs), key, acc)
        } else {
            xa_air_opt_attrs_del_loop(tail(attrs), key, cons(it, acc))
        }
    }
}

/// Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
pub fn xa_air_opt_attrs_set(attrs: Vec<Val>, key: String, val: Val) -> Vec<Val> {
    cons(vec![key, val], xa_air_opt_attrs_del_loop(attrs, key, None))
}

/// Deletes all entries matching a key from an instruction or block attribute list.
pub fn xa_air_opt_attrs_del(attrs: Vec<Val>, key: String) -> Vec<Val> {
    xa_air_opt_attrs_del_loop(attrs, key, None)
}

/// Persistent-LCA fact-map: (vec hamt log depth)
/// log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
/// Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
pub fn xa_air_opt_fmap_empty() -> Vec<Val> {
    vec![HashMap::new(), None, 0]
}

/// Looks up the proven fact list recorded for an SSA value name in a fact-map.
pub fn xa_air_opt_fmap_get(fm: Vec<Val>, vn: String) -> Vec<Val> {
    fm[0].get(vn)
}

/// Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
pub fn xa_air_opt_fmap_put(fm: Vec<Val>, vn: String, flist: Vec<Val>) -> Vec<Val> {
    if flist.is_none() {
        fm
    } else {
        let m = fm[0];
        let nm = map_put(m, vn, flist);
        let nlog = vec![vn, nm, fm[1]];
        vec![nm, nlog, al_wrap((fm[2] + 1))]
    }
}

/// Records a non-empty fact list for an SSA value only if no entry already exists.
pub fn xa_air_opt_fmap_put_once(fm: Vec<Val>, vn: String, flist: Vec<Val>) -> Vec<Val> {
    if (flist.is_none() || fm[0].contains_key(vn)) {
        fm
    } else {
        xa_air_opt_fmap_put(fm, vn, flist)
    }
}

/// Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
pub fn xa_air_opt_fmap_add(fm: Vec<Val>, vn: Val, f: Val) -> Vec<Val> {
    if (vn.is_none() || f.is_none()) {
        fm
    } else {
        let cur = xa_air_opt_fmap_get(fm, vn);
        let nfl = xa_air_opt_facts_add(cur, f);
        if al_eq(nfl, cur) {
            fm
        } else {
            xa_air_opt_fmap_put(fm, vn, nfl)
        }
    }
}

/// Merges every fact from a list into an SSA value's entry in a fact-map.
pub fn xa_air_opt_fmap_add_list(fm: Vec<Val>, vn: Val, flist: Vec<Val>) -> Vec<Val> {
    if flist.is_none() {
        fm
    } else {
        xa_air_opt_fmap_add_list(xa_air_opt_fmap_add(fm, vn, head(flist)), vn, tail(flist))
    }
}

/// Computes the set intersection of two fact lists for conservative CFG join-point merging.
pub fn xa_air_opt_facts_inter_loop(fl1: Vec<Val>, fl2: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if fl1.is_none() {
        reverse(acc)
    } else {
        let f = head(fl1);
        if al_truthy(&(xa_air_opt_list_has_eq_p(fl2, f))) {
            xa_air_opt_facts_inter_loop(tail(fl1), fl2, cons(f, acc))
        } else {
            xa_air_opt_facts_inter_loop(tail(fl1), fl2, acc)
        }
    }
}

/// Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
pub fn xa_air_opt_fmap_inter_loop(keys: XaAirOptStrList, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if keys.is_none() {
        acc
    } else {
        let vn = head(keys);
        let fl1 = m1.get(vn);
        let fl2 = m2.get(vn);
        if (fl1.is_none() || fl2.is_none()) {
            xa_air_opt_fmap_inter_loop(tail(keys), m1, m2, acc)
        } else {
            let common = xa_air_opt_facts_inter_loop(fl1, fl2, None);
            xa_air_opt_fmap_inter_loop(tail(keys), m1, m2, (if common.is_none() { acc } else { xa_air_opt_fmap_put(acc, vn, common) }))
        }
    }
}

/// Walk two persistent update logs down to their lowest common ancestor (bounded step cap).
pub fn xa_air_opt_lca_walk(l1: Val, d1: i64, l2: Val, d2: i64, k1s: XaAirOptStrList, k2m: XaAirOptStrSet, steps: i64) -> Vec<Val> {
    if al_eq(l1, l2) {
        vec![true, l1, d1, k1s, k2m]
    } else if (steps >= 512) {
        vec![None, None, 0, None, None]
    } else if (d1 > d2) {
        xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2, d2, cons(l1[0], k1s), k2m, al_wrap((steps + 1)))
    } else if (d2 > d1) {
        xa_air_opt_lca_walk(l1, d1, l2[2], al_wrap((d2 - 1)), k1s, map_put(k2m, l2[0], true), al_wrap((steps + 1)))
    } else {
        xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2[2], al_wrap((d2 - 1)), cons(l1[0], k1s), map_put(k2m, l2[0], true), al_wrap((steps + 1)))
    }
}

/// Intersects only the delta keys modified since the LCA of two persistent fact-maps.
pub fn xa_air_opt_fmap_inter_delta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if k1s.is_none() {
        acc
    } else {
        let vn = head(k1s);
        if ((!k2m.contains_key(vn)) || seen.contains_key(vn)) {
            xa_air_opt_fmap_inter_delta(tail(k1s), k2m, seen, m1, m2, acc)
        } else {
            let nseen = map_put(seen, vn, true);
            let fl1 = m1.get(vn);
            let fl2 = m2.get(vn);
            if (fl1.is_none() || fl2.is_none()) {
                xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)
            } else {
                let common = xa_air_opt_facts_inter_loop(fl1, fl2, None);
                let cur = xa_air_opt_fmap_get(acc, vn);
                if (common.is_none() || (common == cur)) {
                    xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)
                } else {
                    xa_air_opt_fmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, xa_air_opt_fmap_put(acc, vn, common))
                }
            }
        }
    }
}

/// Fallback cap only when two maps share no common ancestor within 512 log steps.
pub fn xa_air_opt_join_limit() -> i64 {
    1536
}

/// Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
pub fn xa_air_opt_fmap_inter(fm1: Vec<Val>, fm2: Vec<Val>) -> Vec<Val> {
    if al_eq(fm1, fm2) {
        fm1
    } else {
        let d1 = fm1[2];
        let d2 = fm2[2];
        if ((d1 == 0) || (d2 == 0)) {
            xa_air_opt_fmap_empty()
        } else {
            let m1 = fm1[0];
            let m2 = fm2[0];
            if al_eq(m1, m2) {
                fm1
            } else {
                let lca = xa_air_opt_lca_walk(fm1[1], d1, fm2[1], d2, None, HashMap::new(), 0);
                if al_truthy(&(nth(0, lca))) {
                    let blog = nth(1, lca);
                    let bd = nth(2, lca);
                    let k1s = nth(3, lca);
                    let k2m = nth(4, lca);
                    let base = (if blog.is_none() { xa_air_opt_fmap_empty() } else { vec![blog[1], blog, bd] });
                    if (k1s.is_none() || (k2m.len() == 0)) {
                        base
                    } else {
                        xa_air_opt_fmap_inter_delta(k1s, k2m, HashMap::new(), m1, m2, base)
                    }
                } else {
                    let n1 = m1.len();
                    let n2 = m2.len();
                    if ((n1 > xa_air_opt_join_limit()) || (n2 > xa_air_opt_join_limit())) {
                        xa_air_opt_fmap_empty()
                    } else if (n1 <= n2) {
                        xa_air_opt_fmap_inter_loop(map_keys(m1), m1, m2, xa_air_opt_fmap_empty())
                    } else {
                        xa_air_opt_fmap_inter_loop(map_keys(m2), m2, m1, xa_air_opt_fmap_empty())
                    }
                }
            }
        }
    }
}

/// Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
pub fn xa_air_opt_pmap_empty() -> Vec<Val> {
    vec![HashMap::new(), None, 0]
}

/// Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
pub fn xa_air_opt_pmap_get(pm: Vec<Val>, k: String) -> Val {
    xa_sb_get(k, pm[0])
}

/// Tests whether a key is bound in a persistent-LCA scalar map.
pub fn xa_air_opt_pmap_has_p(pm: Vec<Val>, k: String) -> bool {
    pm[0].contains_key(k)
}

/// Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
pub fn xa_air_opt_pmap_put(pm: Vec<Val>, k: String, v: Val) -> Vec<Val> {
    if pm[0].contains_key(k) {
        pm
    } else {
        xa_air_opt_pmap_add(pm, k, v)
    }
}

/// Extends a persistent scalar map when the caller already proved the key absent.
pub fn xa_air_opt_pmap_add(pm: Vec<Val>, k: String, v: Val) -> Vec<Val> {
    let nm = map_put(pm[0], k, v);
    let nlog = vec![k, nm, pm[1]];
    vec![nm, nlog, al_wrap((pm[2] + 1))]
}

/// Intersects delta keys modified since the LCA of two persistent scalar maps.
pub fn xa_air_opt_pmap_inter_delta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if k1s.is_none() {
        acc
    } else {
        let k = head(k1s);
        if ((!k2m.contains_key(k)) || seen.contains_key(k)) {
            xa_air_opt_pmap_inter_delta(tail(k1s), k2m, seen, m1, m2, acc)
        } else {
            let nseen = map_put(seen, k, true);
            let h1 = xa_sb_get(k, m1);
            let h2 = xa_sb_get(k, m2);
            if ((!h1.is_none()) && (!h2.is_none()) && (tail(h1) == tail(h2))) {
                xa_air_opt_pmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
            } else {
                xa_air_opt_pmap_inter_delta(tail(k1s), k2m, nseen, m1, m2, acc)
            }
        }
    }
}

/// Intersects two scalar maps over an explicit key list when LCA fallback triggers.
pub fn xa_air_opt_pmap_inter_keys(keys: XaAirOptStrList, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let h1 = xa_sb_get(k, m1);
        let h2 = xa_sb_get(k, m2);
        if ((!h1.is_none()) && (!h2.is_none()) && (tail(h1) == tail(h2))) {
            xa_air_opt_pmap_inter_keys(tail(keys), m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
        } else {
            xa_air_opt_pmap_inter_keys(tail(keys), m1, m2, acc)
        }
    }
}

/// Intersects two persistent-LCA scalar maps at a CFG join point.
pub fn xa_air_opt_pmap_inter(pm1: Vec<Val>, pm2: Vec<Val>) -> Vec<Val> {
    if al_eq(pm1, pm2) {
        pm1
    } else {
        let d1 = pm1[2];
        let d2 = pm2[2];
        if ((d1 == 0) || (d2 == 0)) {
            xa_air_opt_pmap_empty()
        } else {
            let m1 = pm1[0];
            let m2 = pm2[0];
            if al_eq(m1, m2) {
                pm1
            } else {
                let lca = xa_air_opt_lca_walk(pm1[1], d1, pm2[1], d2, None, HashMap::new(), 0);
                if al_truthy(&(nth(0, lca))) {
                    let blog = nth(1, lca);
                    let bd = nth(2, lca);
                    let k1s = nth(3, lca);
                    let k2m = nth(4, lca);
                    let base = (if blog.is_none() { xa_air_opt_pmap_empty() } else { vec![blog[1], blog, bd] });
                    if (k1s.is_none() || (k2m.len() == 0)) {
                        base
                    } else {
                        xa_air_opt_pmap_inter_delta(k1s, k2m, HashMap::new(), m1, m2, base)
                    }
                } else {
                    let n1 = m1.len();
                    let n2 = m2.len();
                    if ((n1 > xa_air_opt_join_limit()) || (n2 > xa_air_opt_join_limit())) {
                        xa_air_opt_pmap_empty()
                    } else if (n1 <= n2) {
                        xa_air_opt_pmap_inter_keys(map_keys(m1), m1, m2, xa_air_opt_pmap_empty())
                    } else {
                        xa_air_opt_pmap_inter_keys(map_keys(m2), m2, m1, xa_air_opt_pmap_empty())
                    }
                }
            }
        }
    }
}

/// Generic operand substitution (subst maps vname -> operand)
/// Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
pub fn xa_air_opt_subst_resolve(opnd: Val, subst: Val, steps: Val) -> Val {
    if ((steps >= 64) || (!pairp(opnd)) || (!(al_eq(head(opnd), sym("var"))))) {
        opnd
    } else {
        let rep = subst.get(nth(1, opnd));
        if rep.is_none() {
            opnd
        } else {
            xa_air_opt_subst_resolve(rep, subst, al_wrap((steps + 1)))
        }
    }
}

/// Rewrites a target's edge arguments only when an actual copy substitution is present.
pub fn xa_air_opt_subst_blkref(opnd: Val, subst: Val) -> Val {
    if (pairp(opnd) && al_eq(head(opnd), sym("blk-ref"))) {
        let args = nth(2, opnd);
        let nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
        if al_eq(args, nargs) {
            opnd
        } else {
            vec![sym("blk-ref"), nth(1, opnd), nargs]
        }
    } else {
        opnd
    }
}

/// Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
pub fn xa_air_opt_subst_op(opnd: Val, subst: Val) -> Val {
    if (!pairp(opnd)) {
        opnd
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("var")) {
            xa_air_opt_subst_resolve(opnd, subst, 0)
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_opt_subst_blkref(opnd, subst)
        } else if al_eq(tag, sym("sw-arm")) {
            let r0 = xa_air_opt_subst_blkref(nth(2, opnd), subst);
            if al_eq(r0, nth(2, opnd)) {
                opnd
            } else {
                vec![sym("sw-arm"), nth(1, opnd), r0]
            }
        } else {
            opnd
        }
    }
}

/// Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
// local
fn xa_air_opt_subst_ops_prefix_rev(ops: Val, until: Val, acc: Val) -> Val {
    if al_eq(ops, until) {
        acc
    } else {
        xa_air_opt_subst_ops_prefix_rev(tail(ops), until, cons(head(ops), acc))
    }
}

/// Reuses unchanged operands, copying the prefix only at the first replacement.
// local
fn xa_air_opt_subst_ops_if_changed(ops: Val, orig: Val, subst: Val) -> Val {
    if ops.is_none() {
        orig
    } else {
        let op = head(ops);
        let next = xa_air_opt_subst_op(op, subst);
        if al_eq(op, next) {
            xa_air_opt_subst_ops_if_changed(tail(ops), orig, subst)
        } else {
            xa_air_opt_subst_ops(tail(ops), subst, cons(next, xa_air_opt_subst_ops_prefix_rev(orig, ops, None)))
        }
    }
}

/// Applies operand substitution across an instruction or terminator operand list in order.
pub fn xa_air_opt_subst_ops(ops: Val, subst: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_subst_ops(tail(ops), subst, cons(xa_air_opt_subst_op(head(ops), subst), acc))
    }
}

/// Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
pub fn xa_air_opt_subst_facts_need_p(facts: Val, subst: Val) -> Val {
    if facts.is_none() {
        None
    } else if (pairp(head(facts)) &&
        (head(head(facts)) == "len-of") &&
        pairp(tail(head(facts))) &&
        subst.contains_key(nth(1, head(facts)))) {
        true
    } else {
        xa_air_opt_subst_facts_need_p(tail(facts), subst)
    }
}

/// Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
pub fn xa_air_opt_subst_facts(facts: Val, subst: Val, acc: Val) -> Val {
    if facts.is_none() {
        reverse(acc)
    } else {
        let f = head(facts);
        if (pairp(f) && (head(f) == "len-of") && pairp(tail(f)) && subst.contains_key(nth(1, f))) {
            let rep = xa_air_opt_subst_resolve(vec![sym("var"), nth(1, f)], subst, 0);
            xa_air_opt_subst_facts(tail(facts), subst, if (pairp(rep) && al_eq(head(rep), sym("var"))) {
                cons(vec!["len-of", head(tail(rep))], acc)
            } else {
                acc
            })
        } else {
            xa_air_opt_subst_facts(tail(facts), subst, cons(f, acc))
        }
    }
}

/// Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
/// so verifier invariants hold when a refined value folds to a constant.
pub fn xa_air_opt_subst_inst(ins: Val, subst: Val) -> Val {
    if (subst.len() == 0) {
        ins
    } else {
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let ib = (if pairp(ia) { tail(ia) } else { None });
        let ic = (if pairp(ib) { tail(ib) } else { None });
        let args = (if pairp(ic) { head(ic) } else { None });
        let id = (if pairp(ic) { tail(ic) } else { None });
        let facts = (if pairp(id) { head(id) } else { None });
        let nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
        let nfacts = if (pairp(facts) && al_truthy(&(xa_air_opt_subst_facts_need_p(facts, subst)))) {
            xa_air_opt_subst_facts(facts, subst, None)
        } else {
            facts
        };
        if (al_eq(nargs, args) && al_eq(nfacts, facts)) {
            ins
        } else {
            let op = (if pairp(ib) { head(ib) } else { None });
            let ie = (if pairp(id) { tail(id) } else { None });
            let ig = (if pairp(ie) { tail(ie) } else { None });
            let kept_args = if ((!(al_eq(args, nargs))) &&
                    pairp(nargs) &&
                    ((op == "h.refine") || al_eq(op, sym("h.refine"))) &&
                    (!(al_eq(xa_air_v_op_tag(head(nargs)), sym("var"))))) {
                cons(head(args), tail(nargs))
            } else {
                nargs
            };
            xa_air_mk_inst(
                (if pairp(ia) { head(ia) } else { None }),
                op,
                kept_args,
                nfacts,
                (if pairp(ie) { head(ie) } else { None }),
                (if pairp(ig) { head(ig) } else { None })
            )
        }
    }
}

/// Applies operand substitution to every instruction in a block's instruction vector.
pub fn xa_air_opt_subst_insts_loop(insts: Val, i: Val, n: Val, subst: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_opt_subst_insts_loop(insts, al_wrap((i + 1)), n, subst, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), subst), acc))
    }
}

/// Applies operand substitution to all operands and block-reference args of a block terminator.
pub fn xa_air_opt_subst_term(term: Val, subst: Val) -> Val {
    if (term.is_none() || (subst.len() == 0)) {
        term
    } else {
        let args = xa_air_term_args(term);
        let nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
        if al_eq(nargs, args) {
            term
        } else {
            xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))
        }
    }
}

/// Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
// local
fn xa_air_opt_subst_insts_if_changed(insts: Vec<Val>, i: i64, n: i64, subst: Val) -> Val {
    if (i >= n) {
        insts
    } else {
        let ins = al_vec_ref(insts, i);
        let next = xa_air_opt_subst_inst(ins, subst);
        if al_eq(ins, next) {
            xa_air_opt_subst_insts_if_changed(insts, al_wrap((i + 1)), n, subst)
        } else {
            xa_air_opt_subst_insts_loop(insts, al_wrap((i + 1)), n, subst, cons(next, xa_air_opt_gvn_prefix(insts, 0, i, None)))
        }
    }
}

/// Finalizes deferred copy/elision substitutions across every instruction and terminator in a block vector.
pub fn xa_air_opt_apply_subst_blks(blocks: Val, b: Val, nb: Val, subst: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term = (if pairp(be) { head(be) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let ninsts = xa_air_opt_subst_insts_if_changed(insts, 0, insts.len(), subst);
        let nterm = xa_air_opt_subst_term(term, subst);
        let nblk = if (al_eq(ninsts, insts) && al_eq(nterm, term)) {
            blk
        } else {
            xa_air_mk_blk(
                (if pairp(ba) { head(ba) } else { None }),
                (if pairp(bb) { head(bb) } else { None }),
                (if pairp(bc) { head(bc) } else { None }),
                ninsts,
                nterm,
                (if pairp(bf) { head(bf) } else { None })
            )
        };
        xa_air_opt_apply_subst_blks(blocks, al_wrap((b + 1)), nb, subst, cons(nblk, acc))
    }
}

/// Rebuild valtbl, valord, blkidx cleanly from blocks vector
/// Registers a block's SSA parameters into the rebuilt value table and declaration-order list.
pub fn xa_air_opt_reg_params_vt(params: Val, blk_id: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if params.is_none() {
        vec![valtbl, valord_rev, vid]
    } else {
        let p = head(params);
        let pname = nth(0, p);
        let pty = nth(1, p);
        let pfacts = nth(2, p);
        xa_air_opt_reg_params_vt(tail(params), blk_id, map_put(valtbl, pname, vec![vid, pty, pfacts, blk_id, -1, "param"]), cons(pname, valord_rev), al_wrap((vid + 1)))
    }
}

/// Registers an instruction's destination SSA values into the rebuilt value table with def coordinates.
pub fn xa_air_opt_reg_dsts_vt(dsts: Val, op: Val, facts: Val, blk_id: Val, idx: Val, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if dsts.is_none() {
        vec![valtbl, valord_rev, vid]
    } else {
        let d = head(dsts);
        let dname = nth(0, d);
        let dty = nth(1, d);
        xa_air_opt_reg_dsts_vt(tail(dsts), op, facts, blk_id, idx, map_put(valtbl, dname, vec![vid, dty, facts, blk_id, idx, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
    }
}

/// Scans a block's instruction vector to populate the rebuilt value table and value-order list,
/// inlining the common 0-dst and 1-dst cases to avoid per-instruction helper tuple allocation and walking
/// the air-inst spine once for dsts, op and facts instead of once per accessor call.
// local
fn xa_air_opt_reg_insts_vt(insts: Vec<Val>, i: i64, n: i64, blk_id: i64, valtbl: Val, valord_rev: Val, vid: Val) -> Val {
    if (i >= n) {
        vec![valtbl, valord_rev, vid]
    } else {
        let ins = al_vec_ref(insts, i);
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts = (if pairp(ia) { head(ia) } else { None });
        if dsts.is_none() {
            xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, valtbl, valord_rev, vid)
        } else {
            let ib = (if pairp(ia) { tail(ia) } else { None });
            let op = (if pairp(ib) { head(ib) } else { None });
            let ic = (if pairp(ib) { tail(ib) } else { None });
            let id = (if pairp(ic) { tail(ic) } else { None });
            let facts = (if pairp(id) { head(id) } else { None });
            if tail(dsts).is_none() {
                let d = head(dsts);
                let dname = nth(0, d);
                let dty = nth(1, d);
                xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, map_put(valtbl, dname, vec![vid, dty, facts, blk_id, i, op]), cons(dname, valord_rev), al_wrap((vid + 1)))
            } else {
                let st = xa_air_opt_reg_dsts_vt(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid);
                xa_air_opt_reg_insts_vt(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))
            }
        }
    }
}

/// Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
pub fn xa_air_opt_rebuild_blks_loop(blocks: Val, b: Val, nb: Val, blk_acc: Val, valtbl: Val, valord_rev: Val, vid: Val, blkidx: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(blk_acc)), valtbl, reverse(valord_rev), blkidx]
    } else {
        let blk0 = al_vec_ref(blocks, b);
        let ba = (if pairp(blk0) { tail(blk0) } else { None });
        let bid = (if pairp(ba) { head(ba) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bname = (if pairp(bb) { head(bb) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bparams = (if pairp(bc) { head(bc) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let nblk = if (bid == b) {
            blk0
        } else {
            xa_air_mk_blk(
                b,
                bname,
                bparams,
                insts,
                (if pairp(be) { head(be) } else { None }),
                {
                    let bf = (if pairp(be) { tail(be) } else { None });
                    if pairp(bf) {
                        head(bf)
                    } else {
                        None
                    }
                }
            )
        };
        let nblkidx = map_put(blkidx, bname, b);
        let stp = xa_air_opt_reg_params_vt(bparams, b, valtbl, valord_rev, vid);
        let sti = xa_air_opt_reg_insts_vt(insts, 0, insts.len(), b, nth(0, stp), nth(1, stp), nth(2, stp));
        xa_air_opt_rebuild_blks_loop(blocks, al_wrap((b + 1)), nb, cons(nblk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)
    }
}

/// Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
pub fn xa_air_opt_rebuild_fn(fn_: Val, blocks: Val) -> Val {
    let bi = xa_air_opt_rebuild_blks_loop(blocks, 0, blocks.len(), None, HashMap::new(), None, 0, HashMap::new());
    xa_air_mk_fn(
        xa_air_fn_name(fn_),
        xa_air_fn_params(fn_),
        xa_air_fn_rets(fn_),
        xa_air_fn_effects(fn_),
        xa_air_fn_caps(fn_),
        nth(0, bi),
        nth(1, bi),
        nth(2, bi),
        nth(3, bi),
        xa_air_fn_attrs(fn_)
    )
}

/// The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
/// `(valtbl valord)`, or nil as soon as a block's id differs from its index. Walks the air-blk spine once for
/// id, params and insts.
pub fn xa_air_opt_rebuild_vt_loop(blocks: Val, b: i64, nb: i64, valtbl: Val, valord_rev: Val, vid: i64) -> Val {
    if (b >= nb) {
        vec![valtbl, reverse(valord_rev)]
    } else {
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        if (!((if pairp(ba) { head(ba) } else { None }) == b)) {
            None
        } else {
            let bb = (if pairp(ba) { tail(ba) } else { None });
            let bc = (if pairp(bb) { tail(bb) } else { None });
            let bparams = (if pairp(bc) { head(bc) } else { None });
            let bd = (if pairp(bc) { tail(bc) } else { None });
            let insts = (if pairp(bd) { head(bd) } else { None });
            let stp = xa_air_opt_reg_params_vt(bparams, b, valtbl, valord_rev, vid);
            let sti = xa_air_opt_reg_insts_vt(insts, 0, insts.len(), b, nth(0, stp), nth(1, stp), nth(2, stp));
            xa_air_opt_rebuild_vt_loop(blocks, al_wrap((b + 1)), nb, nth(0, sti), nth(1, sti), nth(2, sti))
        }
    }
}

/// xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
/// valtbl and valord, falling back to the full rebuild when a block id does not match its position.
pub fn xa_air_opt_rebuild_fn_bi(fn_: Val, blocks: Val, blkidx: Val) -> Val {
    let vr = xa_air_opt_rebuild_vt_loop(blocks, 0, blocks.len(), HashMap::new(), None, 0);
    if vr.is_none() {
        xa_air_opt_rebuild_fn(fn_, blocks)
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            blocks,
            nth(0, vr),
            nth(1, vr),
            blkidx,
            xa_air_fn_attrs(fn_)
        )
    }
}

/// Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
/// Fast fixnum membership check over a short list of block IDs.
pub fn xa_air_opt_int_in_list_p(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xa_air_opt_int_in_list_p(x, tail(xs))
    }
}

/// Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
pub fn xa_air_opt_ints_to_map(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xa_air_opt_ints_to_map(tail(xs), map_put(m, head(xs), true))
    }
}

/// Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
pub fn xa_air_opt_blk_succs_args(args: Val, blkidx: Val, acc: Val, seen: Val, cnt: Val) -> Val {
    if args.is_none() {
        vec![acc, seen, cnt]
    } else {
        let a = head(args);
        let tag = (if pairp(a) { head(a) } else { None });
        let bid = (if al_eq(tag, sym("blk-ref")) { blkidx.get(nth(1, a)) } else { (if al_eq(tag, sym("sw-arm")) { {
            let bref = nth(2, a);
            if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                blkidx.get(nth(1, bref))
            } else {
                None
            }
        } } else { None }) });
        if bid.is_none() {
            xa_air_opt_blk_succs_args(tail(args), blkidx, acc, seen, cnt)
        } else if seen.is_none() {
            if al_truthy(&(xa_air_opt_int_in_list_p(bid, acc))) {
                xa_air_opt_blk_succs_args(tail(args), blkidx, acc, None, cnt)
            } else {
                let nacc = cons(bid, acc);
                let ncnt = al_wrap((cnt + 1));
                let nseen = (if (ncnt >= 8) { xa_air_opt_ints_to_map(nacc, HashMap::new()) } else { None });
                xa_air_opt_blk_succs_args(tail(args), blkidx, nacc, nseen, ncnt)
            }
        } else if seen.contains_key(bid) {
            xa_air_opt_blk_succs_args(tail(args), blkidx, acc, seen, cnt)
        } else {
            xa_air_opt_blk_succs_args(tail(args), blkidx, cons(bid, acc), map_put(seen, bid, true), al_wrap((cnt + 1)))
        }
    }
}

/// Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
pub fn xa_air_opt_blk_succs_insts(insts: Val, i: Val, n: Val, blkidx: Val, acc: Val, seen: Val, cnt: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        if ((op == "h.catch.enter") ||
            al_eq(op, sym("h.catch.enter")) ||
            (op == "h.case") ||
            al_eq(op, sym("h.case"))) {
            let res = xa_air_opt_blk_succs_args(xa_air_inst_args(ins), blkidx, acc, seen, cnt);
            xa_air_opt_blk_succs_insts(insts, al_wrap((i + 1)), n, blkidx, nth(0, res), nth(1, res), nth(2, res))
        } else {
            xa_air_opt_blk_succs_insts(insts, al_wrap((i + 1)), n, blkidx, acc, seen, cnt)
        }
    }
}

/// Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
// local
fn xa_air_opt_insts_has_hcase_p(insts: Vec<Val>, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let op = xa_air_inst_op(al_vec_ref(insts, i));
        if ((op == "h.case") || al_eq(op, sym("h.case"))) {
            true
        } else {
            xa_air_opt_insts_has_hcase_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
// local
fn xa_air_opt_rpo_has_hcase_p(rpo: Val, blocks: Vec<Val>) -> bool {
    if rpo.is_none() {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, head(rpo)));
        if al_truthy(&(xa_air_opt_insts_has_hcase_p(insts, 0, insts.len()))) {
            true
        } else {
            xa_air_opt_rpo_has_hcase_p(tail(rpo), blocks)
        }
    }
}

/// Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
pub fn xa_air_opt_has_handler_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        if al_truthy(&(xa_air_opt_tags_has_p((if pairp(bf) { head(bf) } else { None }), "handler"))) {
            true
        } else {
            xa_air_opt_has_handler_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
/// exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
/// distinct target.
pub fn xa_air_opt_blk_succs_2(args: Val, blkidx: Val, s1: Val, s2: Val) -> Val {
    if args.is_none() {
        if s1.is_none() {
            None
        } else if s2.is_none() {
            vec![s1]
        } else {
            vec![s1, s2]
        }
    } else {
        let a = head(args);
        let tag = (if pairp(a) { head(a) } else { None });
        if al_eq(tag, sym("blk-ref")) {
            let bid = blkidx.get(nth(1, a));
            if bid.is_none() {
                xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            } else if s1.is_none() {
                xa_air_opt_blk_succs_2(tail(args), blkidx, bid, None)
            } else if (bid == s1) {
                xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            } else if s2.is_none() {
                xa_air_opt_blk_succs_2(tail(args), blkidx, s1, bid)
            } else if (bid == s2) {
                xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
            } else {
                sym("slow")
            }
        } else if al_eq(tag, sym("sw-arm")) {
            sym("slow")
        } else {
            xa_air_opt_blk_succs_2(tail(args), blkidx, s1, s2)
        }
    }
}

/// Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
pub fn xa_air_opt_blk_succs_opt(blk: Val, blkidx: Val, scan_insts_p: Val) -> Val {
    let term = (if al_truthy(&(scan_insts_p)) { None } else { xa_air_blk_term(blk) });
    let fast = if (al_truthy(&(scan_insts_p)) || blkidx.is_none() || term.is_none()) {
        sym("slow")
    } else {
        xa_air_opt_blk_succs_2(xa_air_term_args(term), blkidx, None, None)
    };
    if (!(al_eq(fast, sym("slow")))) {
        fast
    } else {
        xa_air_opt_blk_succs_gen(blk, blkidx, scan_insts_p)
    }
}

/// General case of xa-air-opt-blk-succs-opt.
pub fn xa_air_opt_blk_succs_gen(blk: Val, blkidx: Val, scan_insts_p: Val) -> Val {
    if blkidx.is_none() {
        None
    } else {
        let term = xa_air_blk_term(blk);
        let tres = if term.is_none() {
            None
        } else {
            xa_air_opt_blk_succs_args(xa_air_term_args(term), blkidx, None, None, 0)
        };
        let acc0 = (if tres.is_none() { None } else { nth(0, tres) });
        let seen0 = (if tres.is_none() { None } else { nth(1, tres) });
        let cnt0 = (if tres.is_none() { 0 } else { nth(2, tres) });
        let acc = if al_truthy(&(scan_insts_p)) {
            {
                let insts = xa_air_blk_insts(blk);
                xa_air_opt_blk_succs_insts(insts, 0, insts.len(), blkidx, acc0, seen0, cnt0)
            }
        } else {
            acc0
        };
        if (acc.is_none() || tail(acc).is_none()) {
            acc
        } else {
            reverse(acc)
        }
    }
}

/// Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
pub fn xa_air_opt_blk_succs(blk: Val, blkidx: Val) -> Val {
    xa_air_opt_blk_succs_opt(blk, blkidx, true)
}

/// Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
pub fn xa_air_opt_build_rpo_num(rpo: Val, idx: Val, m: Val) -> Val {
    if rpo.is_none() {
        m
    } else {
        xa_air_opt_build_rpo_num(tail(rpo), al_wrap((idx + 1)), map_put(m, head(rpo), idx))
    }
}

/// Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
/// number of reachable blocks.
// local
// !unique: v: !i64-vec, -> !i64-vec
fn xa_air_opt_rn_fill(rpo: Val, idx: i64, v: Vec<i64>) -> Vec<i64> {
    if rpo.is_none() {
        i64_vec_set(v, al_wrap((v.len() - 1)), idx)
    } else {
        xa_air_opt_rn_fill(tail(rpo), al_wrap((idx + 1)), i64_vec_set(v, head(rpo), idx))
    }
}

/// RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
/// dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
pub fn xa_air_opt_rpo_rank(rpo: Val, nb: i64) -> Val {
    if (nb <= xa_air_opt_dense_cap()) {
        xa_air_opt_rn_fill(rpo, 0, vec![-1; (al_wrap((nb + 1))) as usize])
    } else {
        xa_air_opt_build_rpo_num(rpo, 0, HashMap::new())
    }
}

/// RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
pub fn xa_air_opt_rn_get(rn: Val, b: Val) -> Val {
    if i64_vecp(rn) {
        if (numberp(b) && (b >= 0) && (b < al_wrap((rn.len() - 1)))) {
            let r = al_vec_ref(rn, b);
            if (r < 0) {
                None
            } else {
                r
            }
        } else {
            None
        }
    } else {
        rn.get(b)
    }
}

/// True when block `b` is reachable in a rank table.
pub fn xa_air_opt_rn_has(rn: Val, b: Val) -> Val {
    if i64_vecp(rn) {
        (!(xa_air_opt_rn_get(rn, b)).is_none())
    } else {
        rn.contains_key(b)
    }
}

/// Number of reachable blocks recorded in a rank table.
pub fn xa_air_opt_rn_count(rn: Val) -> Val {
    if i64_vecp(rn) {
        al_vec_ref(rn, al_wrap((rn.len() - 1)))
    } else {
        rn.len()
    }
}

/// The block -> rank map of a rank table, for consumers outside this module (dominator construction).
pub fn xa_air_opt_rn_map(rpo: Val, rn: Val) -> Val {
    if i64_vecp(rn) {
        xa_air_opt_build_rpo_num(rpo, 0, HashMap::new())
    } else {
        rn
    }
}

/// Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
/// vector of successor lists indexed by block id, or a block -> successors map).
pub fn xa_air_opt_succs_at(succs: Val, s: Val, blocks: Val, blkidx: Val, scan_insts_p: Val) -> Val {
    if succs.is_none() {
        xa_air_opt_blk_succs_opt(al_vec_ref(blocks, s), blkidx, scan_insts_p)
    } else if vecp(succs) {
        al_vec_ref(succs, s)
    } else {
        succs.get(s)
    }
}

/// Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
/// a saved frame whose last successor is being visited needs only its block ID.
// local
// !unique: seen: !i64-vec
fn xa_air_opt_rpo_dfs_dense(b: Val, edges: Val, parents: Val, seen: Vec<i64>, post: Val, blocks: Val, blkidx: Val, scan_insts_p: Val, succs: Val) -> Val {
    if edges.is_none() {
        let next = cons(b, post);
        if parents.is_none() {
            next
        } else {
            let frame = head(parents);
            if pairp(frame) {
                xa_air_opt_rpo_dfs_dense(head(frame), tail(frame), tail(parents), seen, next, blocks, blkidx, scan_insts_p, succs)
            } else {
                xa_air_opt_rpo_dfs_dense(frame, None, tail(parents), seen, next, blocks, blkidx, scan_insts_p, succs)
            }
        }
    } else {
        let s = head(edges);
        let more = tail(edges);
        if (al_vec_ref(seen, s) == 0) {
            let ss = xa_air_opt_succs_at(succs, s, blocks, blkidx, scan_insts_p);
            xa_air_opt_rpo_dfs_dense(s, ss, cons((if more.is_none() { b } else { cons(b, more) }), parents), i64_vec_set(seen, s, 1), post, blocks, blkidx, scan_insts_p, succs)
        } else {
            xa_air_opt_rpo_dfs_dense(b, more, parents, seen, post, blocks, blkidx, scan_insts_p, succs)
        }
    }
}

/// For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
// local
fn xa_air_opt_rpo_succs(blocks: Val, b: Val, nb: Val, blkidx: Val, scan_insts_p: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let ss = xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, scan_insts_p);
        xa_air_opt_rpo_succs(blocks, al_wrap((b + 1)), nb, blkidx, scan_insts_p, (if ss.is_none() { acc } else { map_put(acc, b, ss) }))
    }
}

/// Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
/// 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
pub fn xa_air_opt_dense_cap() -> i64 {
    4000
}

/// Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
// local
fn xa_air_opt_rpo_dense(blocks: Val, blkidx: Val, scan_insts_p: Val, succs: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        None
    } else {
        let s0 = xa_air_opt_succs_at(succs, 0, blocks, blkidx, scan_insts_p);
        if s0.is_none() {
            vec![0]
        } else if (nb <= xa_air_opt_dense_cap()) {
            xa_air_opt_rpo_dfs_dense(0, s0, None, i64_vec_set(vec![0; (nb) as usize], 0, 1), None, blocks, blkidx, scan_insts_p, succs)
        } else {
            let sm = if succs.is_none() {
                xa_air_opt_rpo_succs(blocks, 1, nb, blkidx, scan_insts_p, map_put(HashMap::new(), 0, s0))
            } else {
                succs
            };
            xa_air_v_dfs_rpo_loop(vec![cons(0, s0)], map_put(HashMap::new(), 0, true), None, sm)
        }
    }
}

/// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
pub fn xa_air_opt_blks_rpo_opt(blocks: Val, blkidx: Val, has_hnd: Val) -> Val {
    let rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, None);
    cons(rpo, xa_air_opt_rpo_rank(rpo, blocks.len()))
}

/// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
pub fn xa_air_opt_blks_rpo(blocks: Val, blkidx: Val) -> Val {
    let has_hnd = xa_air_opt_has_handler_p(blocks, 0, blocks.len());
    xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)
}

/// Returns the reachable RPO block list and RPO rank map for an AIR function.
pub fn xa_air_opt_fn_rpo(fn_: Val) -> Val {
    xa_air_opt_blks_rpo(xa_air_fn_blocks(fn_), xa_air_fn_blkidx(fn_))
}

/// Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
pub fn xa_air_opt_blks_cfg_rpo(blocks: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    let cfg = xa_air_v_build_cfg_loop(
        blocks,
        0,
        nb,
        blkidx,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new()
    );
    let succs_m = nth(1, cfg);
    let preds_m = nth(2, cfg);
    let s0 = succs_m.get(0);
    let rpo = xa_air_v_dfs_rpo_loop(vec![cons(0, s0)], map_put(HashMap::new(), 0, true), None, succs_m);
    let rpo_num = xa_air_opt_build_rpo_num(rpo, 0, HashMap::new());
    let idom = xa_air_v_compute_idom_loop(rpo, preds_m, map_put(HashMap::new(), 0, 0), rpo_num);
    vec![cfg, rpo, rpo_num, idom]
}

/// Successor-list vector and predecessor map of blocks `b` down to 0, built like xa-air-v-build-cfg-desc (terminator then
/// handler edges, unique successors in first-seen order, predecessors in ascending block order).
pub fn xa_air_opt_pri_loop(blocks: Val, b: i64, blkidx: Val, succ_acc: Val, preds_m: Val) -> Val {
    if (b < 0) {
        cons(xa_air_list_to_vec(succ_acc), preds_m)
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let insts = xa_air_blk_insts(blk);
        let cres = xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, None);
        let alledges = (if cres.is_none() { tedges } else { xa_append_fast(tedges, head(cres)) });
        let succs = xa_air_v_edges_to_succs(alledges, None);
        xa_air_opt_pri_loop(blocks, al_wrap((b - 1)), blkidx, cons(succs, succ_acc), xa_air_v_add_preds(b, succs, preds_m))
    }
}

/// `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
/// edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
pub fn xa_air_opt_blks_pri(blocks: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    if (nb > xa_air_opt_dense_cap()) {
        let cr = xa_air_opt_blks_cfg_rpo(blocks, blkidx);
        vec![nth(2, nth(0, cr)), nth(1, cr), nth(3, cr)]
    } else {
        let sp = xa_air_opt_pri_loop(blocks, al_wrap((nb - 1)), blkidx, None, HashMap::new());
        let preds_m = tail(sp);
        let rpo = xa_air_opt_rpo_dense(blocks, blkidx, true, head(sp));
        let idom = xa_air_v_compute_idom_loop(
            rpo,
            preds_m,
            map_put(HashMap::new(), 0, 0),
            xa_air_opt_build_rpo_num(rpo, 0, HashMap::new())
        );
        vec![preds_m, rpo, idom]
    }
}

/// Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
pub fn xa_air_opt_fn_cfg_rpo(fn_: Val) -> Val {
    xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(fn_), xa_air_fn_blkidx(fn_))
}

/// Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
/// xa-air-opt-idm-fill), dropping omitted blocks in O(B).
pub fn xa_air_opt_remap_rpo(rpo: Val, id_map: Val, acc: Val) -> Val {
    if rpo.is_none() {
        reverse(acc)
    } else if i64_vecp(id_map) {
        let nid = al_vec_ref(id_map, head(rpo));
        xa_air_opt_remap_rpo(tail(rpo), id_map, (if (nid < 0) { acc } else { cons(nid, acc) }))
    } else {
        let nid = id_map.get(head(rpo));
        xa_air_opt_remap_rpo(tail(rpo), id_map, (if nid.is_none() { acc } else { cons(nid, acc) }))
    }
}

/// Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
/// `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
// local
// !unique: v: !i64-vec, -> !i64-vec
fn xa_air_opt_idm_fill(b: i64, nb: i64, rpo_num: Val, absorbed: Val, next: i64, v: Vec<i64>) -> Vec<i64> {
    if (b >= nb) {
        v
    } else if (((b == 0) || al_truthy(&(xa_air_opt_rn_has(rpo_num, b)))) &&
        (absorbed.is_none() || (!absorbed.contains_key(b)))) {
        xa_air_opt_idm_fill(al_wrap((b + 1)), nb, rpo_num, absorbed, al_wrap((next + 1)), i64_vec_set(v, b, next))
    } else {
        xa_air_opt_idm_fill(al_wrap((b + 1)), nb, rpo_num, absorbed, next, v)
    }
}

/// Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
/// renumbering loop built.
pub fn xa_air_opt_idm_table(nb: i64, rpo_num: Val, absorbed: Val, id_map: Val) -> Val {
    if (nb <= xa_air_opt_dense_cap()) {
        xa_air_opt_idm_fill(0, nb, rpo_num, absorbed, 0, vec![-1; (nb) as usize])
    } else {
        id_map
    }
}

/// Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
pub fn xa_air_opt_idm_init(nb: i64) -> Val {
    if (nb <= xa_air_opt_dense_cap()) {
        None
    } else {
        HashMap::new()
    }
}

/// Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
/// (only into a non-nil `id-map`).
pub fn xa_air_opt_prune_renum_loop(blocks: Val, b: Val, nb: Val, rpo_num: Val, next_id: Val, blk_acc: Val, blkidx: Val, id_map: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(blk_acc)), blkidx, id_map]
    } else if ((b == 0) || al_truthy(&(xa_air_opt_rn_has(rpo_num, b)))) {
        let blk0 = al_vec_ref(blocks, b);
        let ba = (if pairp(blk0) { tail(blk0) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bname = (if pairp(bb) { head(bb) } else { None });
        let nblk = if (b == next_id) {
            blk0
        } else {
            {
                let bc = (if pairp(bb) { tail(bb) } else { None });
                let bd = (if pairp(bc) { tail(bc) } else { None });
                let be = (if pairp(bd) { tail(bd) } else { None });
                let bf = (if pairp(be) { tail(be) } else { None });
                xa_air_mk_blk(
                    next_id,
                    bname,
                    (if pairp(bc) { head(bc) } else { None }),
                    (if pairp(bd) { head(bd) } else { None }),
                    (if pairp(be) { head(be) } else { None }),
                    (if pairp(bf) { head(bf) } else { None })
                )
            }
        };
        xa_air_opt_prune_renum_loop(blocks, al_wrap((b + 1)), nb, rpo_num, al_wrap((next_id + 1)), cons(nblk, blk_acc), map_put(blkidx, bname, next_id), (if id_map.is_none() { None } else { map_put(id_map, b, next_id) }))
    } else {
        xa_air_opt_prune_renum_loop(blocks, al_wrap((b + 1)), nb, rpo_num, next_id, blk_acc, blkidx, id_map)
    }
}

/// Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
pub fn xa_air_opt_prune_unreachable_with_rpo(blocks: Val, blkidx: Val, rr_opt: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 1) {
        vec![blocks, blkidx, None, (if (nb == 1) { vec![0] } else { None })]
    } else {
        let rr0 = (if rr_opt.is_none() { xa_air_opt_blks_rpo(blocks, blkidx) } else { rr_opt });
        let rr = if ((xa_air_opt_rn_count(tail(rr0)) < nb) &&
                al_truthy(&(xa_air_opt_rpo_has_hcase_p(head(rr0), blocks)))) {
            xa_air_opt_blks_rpo_opt(blocks, blkidx, true)
        } else {
            rr0
        };
        let rpo = head(rr);
        let rpo_num = tail(rr);
        if (xa_air_opt_rn_count(rpo_num) == nb) {
            vec![blocks, blkidx, None, rpo]
        } else {
            let pr = xa_air_opt_prune_renum_loop(blocks, 0, nb, rpo_num, 0, None, HashMap::new(), xa_air_opt_idm_init(nb));
            let nrpo = xa_air_opt_remap_rpo(rpo, xa_air_opt_idm_table(nb, rpo_num, None, nth(2, pr)), None);
            vec![nth(0, pr), nth(1, pr), true, nrpo]
        }
    }
}

/// Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
pub fn xa_air_opt_prune_unreachable_core(blocks: Val, blkidx: Val) -> Val {
    let pr = xa_air_opt_prune_unreachable_with_rpo(blocks, blkidx, None);
    vec![nth(0, pr), nth(1, pr), nth(2, pr)]
}

/// Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
pub fn xa_air_opt_prune_unreachable(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let pr = xa_air_opt_prune_unreachable_core(blocks, xa_air_fn_blkidx(fn_));
    if (nth(2, pr)).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, nth(0, pr))
    }
}

/// Effect-safe DCE (shared between H and L)
/// Computes an instruction's effects using the descriptor already looked up by the caller.
pub fn xa_air_opt_inst_eff_with_info(inst: Vec<Val>, info: Vec<Val>) -> i64 {
    let attrs = xa_air_inst_attrs(inst);
    let op_eff = xa_air_v_op_eff(info);
    if attrs.is_none() {
        op_eff
    } else {
        (op_eff | tail(xa_air_v_attr_eff_mask(attrs, 0, None)))
    }
}

/// Computes base and explicit effects; unknown opcodes conservatively have every effect.
pub fn xa_air_opt_inst_eff_mask(inst: Vec<Val>) -> i64 {
    let info = xa_air_op_info(xa_air_inst_op(inst));
    if info.is_none() {
        511
    } else {
        xa_air_opt_inst_eff_with_info(inst, info)
    }
}

/// Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
pub fn xa_air_opt_protected_op_p(opstr: String) -> bool {
    (
        (opstr == "l.tag") ||
        (
            (opstr == "h.catch.enter") ||
            (
                (opstr == "h.catch.exit") ||
                ((opstr == "h.arena.enter") || ((opstr == "h.arena.exit") || (opstr == "h.fuel")))
            )
        )
    )
}

/// Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
pub fn xa_air_opt_dce_pure_fast_p(opstr: Val) -> Val {
    if (opstr.len() < 3) {
        None
    } else {
        let c0 = al_at(opstr, 0);
        let c2 = al_at(opstr, 2);
        if (c0 == 104) {
            (
                ((c2 == 99) && (opstr == "h.const")) ||
                (((c2 == 105) && (opstr == "h.is")) || ((c2 == 110) && (opstr == "h.null?")))
            )
        } else if (!(c0 == 108)) {
            None
        } else if (c2 == 97) {
            ((opstr == "l.add") || (opstr == "l.and"))
        } else if (c2 == 101) {
            (opstr == "l.eq")
        } else if (c2 == 102) {
            (opstr == "l.fix.word")
        } else if (c2 == 103) {
            ((opstr == "l.gt") || (opstr == "l.ge"))
        } else if (c2 == 108) {
            ((opstr == "l.lt") || (opstr == "l.le"))
        } else if (c2 == 109) {
            (opstr == "l.mul")
        } else if (c2 == 110) {
            ((opstr == "l.ne") || ((opstr == "l.neg") || (opstr == "l.not")))
        } else if (c2 == 111) {
            (opstr == "l.or")
        } else if (c2 == 115) {
            (
                (opstr == "l.sub") ||
                (
                    (opstr == "l.shl") ||
                    ((opstr == "l.shr") || ((opstr == "l.sar") || ((opstr == "l.select") || (opstr == "l.sext"))))
                )
            )
        } else if (c2 == 117) {
            ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
        } else if (c2 == 118) {
            (opstr == "l.val.bits")
        } else if (c2 == 120) {
            (opstr == "l.xor")
        } else if (c2 == 122) {
            (opstr == "l.zext")
        } else {
            None
        }
    }
}

/// Tests effects only after all destinations are known dead; retain every original DCE exclusion.
// local
fn xa_air_opt_dce_dead_effects_p(inst: Val, single: Val) -> Val {
    let op = xa_air_inst_op(inst);
    let opstr = (if stringp(op) { op } else { op.to_string() });
    al_or(
        if al_truthy(&(single)) {
            (if xa_air_inst_attrs(inst).is_none() { xa_air_opt_dce_pure_fast_p(opstr) } else { None })
        } else {
            None
        },
        || (
            (!al_truthy(&(xa_air_opt_protected_op_p(opstr)))) &&
            ((xa_air_opt_inst_eff_mask(inst) & 510) == 0)
        )
    )
}

/// Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
/// effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
pub fn xa_air_opt_dce_droppable_p(inst: Vec<Val>, uses_m: XaAirOptUseMap) -> bool {
    let dsts = xa_air_inst_dsts(inst);
    if dsts.is_none() {
        None
    } else if tail(dsts).is_none() {
        if (!uses_m.contains_key(head(head(dsts)))) {
            xa_air_opt_dce_dead_effects_p(inst, true)
        } else {
            None
        }
    } else {
        if al_truthy(&(xa_air_opt_all_dsts_unused_p(dsts, uses_m))) {
            xa_air_opt_dce_dead_effects_p(inst, None)
        } else {
            None
        }
    }
}

/// Verifies that none of an instruction's destination SSA names appear in the live use-count map.
pub fn xa_air_opt_all_dsts_unused_p(dsts: Vec<Val>, uses_m: XaAirOptUseMap) -> bool {
    if dsts.is_none() {
        true
    } else if uses_m.contains_key(xa_air_v_dst_name(head(dsts))) {
        None
    } else {
        xa_air_opt_all_dsts_unused_p(tail(dsts), uses_m)
    }
}

/// Counts uses directly from a worklist, without projecting a second list of SSA names.
pub fn xa_air_opt_count_uses_ops(wl: Vec<Val>, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if wl.is_none() {
        uses_m
    } else {
        let op = head(wl);
        let rem = tail(wl);
        if (!pairp(op)) {
            xa_air_opt_count_uses_ops(rem, uses_m)
        } else {
            let tag = head(op);
            if al_eq(tag, sym("var")) {
                let v = head(tail(op));
                let c0 = uses_m.get(v);
                xa_air_opt_count_uses_ops(rem, map_put(uses_m, v, (if c0.is_none() { 1 } else { al_wrap((c0 + 1)) })))
            } else if al_eq(tag, sym("blk-ref")) {
                let args = nth(2, op);
                xa_air_opt_count_uses_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), uses_m)
            } else if al_eq(tag, sym("sw-arm")) {
                let bref = nth(2, op);
                if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                    let args = nth(2, bref);
                    xa_air_opt_count_uses_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), uses_m)
                } else {
                    xa_air_opt_count_uses_ops(rem, uses_m)
                }
            } else {
                xa_air_opt_count_uses_ops(rem, uses_m)
            }
        }
    }
}

/// Increments use counts in the live use-count map for each SSA variable referenced by an op.
pub fn xa_air_opt_inc_vars_uses(vars: XaAirOptStrList, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if vars.is_none() {
        uses_m
    } else {
        let v = head(vars);
        let c0 = uses_m.get(v);
        let c = (if c0.is_none() { 1 } else { al_wrap((c0 + 1)) });
        xa_air_opt_inc_vars_uses(tail(vars), map_put(uses_m, v, c))
    }
}

/// Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
/// so newly dead upstream definitions are exposed within the same backward sweep.
pub fn xa_air_opt_dec_vars_uses(vars: XaAirOptStrList, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if vars.is_none() {
        uses_m
    } else {
        let v = head(vars);
        let c = uses_m.get(v);
        if c.is_none() {
            xa_air_opt_dec_vars_uses(tail(vars), uses_m)
        } else {
            xa_air_opt_dec_vars_uses(tail(vars), (if (c <= 1) { map_del(uses_m, v) } else { map_put(uses_m, v, al_wrap((c - 1))) }))
        }
    }
}

/// Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
pub fn xa_air_opt_count_uses_insts(insts: Vec<Val>, i: i64, n: i64, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if (i >= n) {
        uses_m
    } else {
        xa_air_opt_count_uses_insts(insts, al_wrap((i + 1)), n, xa_air_opt_count_uses_ops(xa_air_inst_args(al_vec_ref(insts, i)), uses_m))
    }
}

/// Computes whole-function SSA variable use counts across all instructions and terminators.
pub fn xa_air_opt_count_uses_blks(blocks: Vec<Val>, b: i64, nb: i64, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if (b >= nb) {
        uses_m
    } else {
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term = (if pairp(be) { head(be) } else { None });
        let u1 = xa_air_opt_count_uses_insts(insts, 0, insts.len(), uses_m);
        let u2 = (if term.is_none() { u1 } else { xa_air_opt_count_uses_ops(xa_air_term_args(term), u1) });
        xa_air_opt_count_uses_blks(blocks, al_wrap((b + 1)), nb, u2)
    }
}

/// Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
/// without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
pub fn xa_air_opt_dec_uses_ops(wl: Vec<Val>, uses_m: XaAirOptUseMap) -> XaAirOptUseMap {
    if wl.is_none() {
        uses_m
    } else {
        let op = head(wl);
        let rem = tail(wl);
        if (!pairp(op)) {
            xa_air_opt_dec_uses_ops(rem, uses_m)
        } else {
            let tag = head(op);
            if al_eq(tag, sym("var")) {
                let v = head(tail(op));
                let c = uses_m.get(v);
                if c.is_none() {
                    xa_air_opt_dec_uses_ops(rem, uses_m)
                } else {
                    xa_air_opt_dec_uses_ops(rem, (if (c <= 1) { map_del(uses_m, v) } else { map_put(uses_m, v, al_wrap((c - 1))) }))
                }
            } else if al_eq(tag, sym("blk-ref")) {
                let args = nth(2, op);
                xa_air_opt_dec_uses_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), uses_m)
            } else if al_eq(tag, sym("sw-arm")) {
                let bref = nth(2, op);
                if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                    let args = nth(2, bref);
                    xa_air_opt_dec_uses_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), uses_m)
                } else {
                    xa_air_opt_dec_uses_ops(rem, uses_m)
                }
            } else {
                xa_air_opt_dec_uses_ops(rem, uses_m)
            }
        }
    }
}

/// Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
/// Skips the untouched suffix until the first deletion, then builds only the shortened vector.
pub fn xa_air_opt_dce_filter_rev(insts: Vec<Val>, i: i64, uses_m: XaAirOptUseMap, acc: Vec<Val>, changed: bool) -> Vec<Val> {
    if (i < 0) {
        vec![(if al_truthy(&(changed)) { xa_air_list_to_vec(acc) } else { insts }), uses_m, changed]
    } else {
        let ins = al_vec_ref(insts, i);
        if al_truthy(&(xa_air_opt_dce_droppable_p(ins, uses_m))) {
            xa_air_opt_dce_filter_rev(insts, al_wrap((i - 1)), xa_air_opt_dec_uses_ops(xa_air_inst_args(ins), uses_m), if al_truthy(&(changed)) {
                acc
            } else {
                xa_air_opt_dce_copy_suffix(insts, al_wrap((i + 1)), al_wrap((insts.len() - 1)), None)
            }, true)
        } else {
            xa_air_opt_dce_filter_rev(insts, al_wrap((i - 1)), uses_m, (if al_truthy(&(changed)) { cons(ins, acc) } else { None }), changed)
        }
    }
}

/// Copies the already-checked suffix only when a DCE deletion requires a new vector.
pub fn xa_air_opt_dce_copy_suffix(insts: Vec<Val>, start: i64, i: i64, acc: Vec<Val>) -> Vec<Val> {
    if (i < start) {
        acc
    } else {
        xa_air_opt_dce_copy_suffix(insts, start, al_wrap((i - 1)), cons(al_vec_ref(insts, i), acc))
    }
}

/// Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
pub fn xa_air_opt_dce_rev_rpo_blks(rev_rpo: XaAirOptIntList, blocks: Vec<Val>, uses_m: XaAirOptUseMap, blks_m: HashMap<Val, Val>, changed: bool) -> Vec<Val> {
    if rev_rpo.is_none() {
        vec![blks_m, uses_m, changed]
    } else {
        let b = head(rev_rpo);
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let n = insts.len();
        if (n == 0) {
            xa_air_opt_dce_rev_rpo_blks(tail(rev_rpo), blocks, uses_m, blks_m, changed)
        } else {
            let fr = xa_air_opt_dce_filter_rev(insts, al_wrap((n - 1)), uses_m, None, None);
            let ninsts = nth(0, fr);
            let uses1 = nth(1, fr);
            let bchg = nth(2, fr);
            let nblks_m = if bchg.is_none() {
                blks_m
            } else {
                map_put(blks_m, b, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ))
            };
            xa_air_opt_dce_rev_rpo_blks(tail(rev_rpo), blocks, uses1, nblks_m, (if al_truthy(&(changed)) { changed } else { bchg }))
        }
    }
}

/// Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
pub fn xa_air_opt_dce_rev_idx_blks(blocks: Vec<Val>, b: i64, uses_m: XaAirOptUseMap, acc: Vec<Val>, changed: bool) -> (Val, Val) {
    if (b < 0) {
        cons(xa_air_list_to_vec(acc), changed)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let n = insts.len();
        if (n == 0) {
            xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((b - 1)), uses_m, cons(blk, acc), changed)
        } else {
            let fr = xa_air_opt_dce_filter_rev(insts, al_wrap((n - 1)), uses_m, None, None);
            let ninsts = nth(0, fr);
            let uses1 = nth(1, fr);
            let bchg = nth(2, fr);
            let nblk = if bchg.is_none() {
                blk
            } else {
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                )
            };
            xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((b - 1)), uses1, cons(nblk, acc), (if al_truthy(&(changed)) { changed } else { bchg }))
        }
    }
}

/// Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
pub fn xa_air_opt_dce_loop_st(blocks: Vec<Val>, rem_iters: i64, any_changed: bool) -> (Val, Val) {
    if (rem_iters <= 0) {
        cons(blocks, any_changed)
    } else {
        let nb = blocks.len();
        let uses_m = xa_air_opt_count_uses_blks(blocks, 0, nb, HashMap::new());
        let pr = xa_air_opt_dce_rev_idx_blks(blocks, al_wrap((nb - 1)), uses_m, None, None);
        if tail(pr).is_none() {
            cons(blocks, any_changed)
        } else {
            xa_air_opt_dce_loop_st(head(pr), al_wrap((rem_iters - 1)), true)
        }
    }
}

/// Runs bounded reverse-index DCE and returns only the resulting block vector.
pub fn xa_air_opt_dce_loop(blocks: Vec<Val>, rem_iters: i64) -> Vec<Val> {
    head(xa_air_opt_dce_loop_st(blocks, rem_iters, None))
}

/// Fact matching & disjointness helpers for H
/// Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
pub fn xa_air_opt_h_kind_to_fact(k: Val) -> Val {
    if (k == "fix") {
        "fix"
    } else if (!xa_air_kind_info(k).is_none()) {
        vec!["kind", k]
    } else {
        None
    }
}

/// Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
pub fn xa_air_opt_h_fact_tag(f: Val) -> Val {
    if (f == "fix") {
        0
    } else if (pairp(f) && (head(f) == "tag")) {
        nth(1, f)
    } else if (pairp(f) && (head(f) == "kind")) {
        let ki = xa_air_kind_info(nth(1, f));
        if ki.is_none() {
            -1
        } else {
            nth(1, ki)
        }
    } else {
        -1
    }
}

/// Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
pub fn xa_air_opt_h_facts_known_tag(flist: Val) -> Val {
    if flist.is_none() {
        -1
    } else {
        let tg = xa_air_opt_h_fact_tag(head(flist));
        if (tg >= 0) {
            tg
        } else {
            xa_air_opt_h_facts_known_tag(tail(flist))
        }
    }
}

/// Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
pub fn xa_air_opt_h_facts_known_kind(flist: Val) -> Val {
    if flist.is_none() {
        None
    } else {
        let f = head(flist);
        if (pairp(f) && (head(f) == "kind")) {
            nth(1, f)
        } else {
            xa_air_opt_h_facts_known_kind(tail(flist))
        }
    }
}

/// Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
pub fn xa_air_opt_h_kind_norm(k: Val) -> Val {
    if (k == "str") {
        "string"
    } else if (k == "sym") {
        "symbol"
    } else if (k == "clo") {
        "closure"
    } else if (k == "struct") {
        "vec"
    } else {
        k
    }
}

/// Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
pub fn xa_air_opt_h_vec_subkind_p(k: Val) -> Val {
    let kn = xa_air_opt_h_kind_norm(k);
    ((kn == "vec") || ((kn == "raw-f64-struct") || (kn == "raw-i64-struct")))
}

/// Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
pub fn xa_air_opt_h_kind_tag(k: Val) -> Val {
    let kn = xa_air_opt_h_kind_norm(k);
    if (kn == "fix") {
        0
    } else if (kn == "nil") {
        7
    } else {
        let ki = xa_air_kind_info(kn);
        if ki.is_none() {
            -1
        } else {
            nth(1, ki)
        }
    }
}

/// Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
pub fn xa_air_opt_h_known_kind_p(k: Val) -> Val {
    let kn = xa_air_opt_h_kind_norm(k);
    ((kn == "number") || ((kn == "list") || (xa_air_opt_h_kind_tag(kn) >= 0)))
}

/// Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
pub fn xa_air_opt_h_kind_satisfy_p(kk: Val, kind: Val) -> Val {
    let k1 = xa_air_opt_h_kind_norm(kk);
    let k2 = xa_air_opt_h_kind_norm(kind);
    if (k1 == k2) {
        true
    } else if (k2 == "vec") {
        xa_air_opt_h_vec_subkind_p(k1)
    } else if (k2 == "list") {
        ((k1 == "pair") || (k1 == "nil"))
    } else if (k2 == "number") {
        ((k1 == "fix") || ((k1 == "bigint") || (k1 == "f64")))
    } else {
        None
    }
}

/// Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
pub fn xa_air_opt_h_fact_satisfy_p(f: Val, kind: Val) -> Val {
    let k2 = xa_air_opt_h_kind_norm(kind);
    if (f == "fix") {
        ((k2 == "fix") || (k2 == "number"))
    } else if (pairp(f) && (head(f) == "tag")) {
        let tg = nth(1, f);
        if (tg == 0) {
            ((k2 == "fix") || (k2 == "number"))
        } else if (tg == 1) {
            ((k2 == "pair") || (k2 == "list"))
        } else if (tg == 2) {
            (k2 == "string")
        } else if (tg == 3) {
            (k2 == "symbol")
        } else if (tg == 4) {
            (k2 == "closure")
        } else if (tg == 6) {
            ((k2 == "bigint") || (k2 == "number"))
        } else if (tg == 7) {
            ((k2 == "list") || (k2 == "nil"))
        } else {
            None
        }
    } else if (pairp(f) && (head(f) == "kind")) {
        xa_air_opt_h_kind_satisfy_p(nth(1, f), k2)
    } else {
        None
    }
}

/// Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
pub fn xa_air_opt_h_facts_satisfy_p(flist: Val, kind: Val) -> Val {
    if flist.is_none() {
        None
    } else if al_truthy(&(xa_air_opt_h_fact_satisfy_p(head(flist), kind))) {
        true
    } else {
        xa_air_opt_h_facts_satisfy_p(tail(flist), kind)
    }
}

/// Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
/// so h.is can safely fold to false.
pub fn xa_air_opt_h_kind_disjoint_p(kk: Val, kind: Val) -> Val {
    let k1 = xa_air_opt_h_kind_norm(kk);
    let k2 = xa_air_opt_h_kind_norm(kind);
    if ((!al_truthy(&(xa_air_opt_h_known_kind_p(k1)))) ||
        (!al_truthy(&(xa_air_opt_h_known_kind_p(k2))))) {
        None
    } else if (k1 == k2) {
        None
    } else if (k2 == "vec") {
        (!al_truthy(&(xa_air_opt_h_vec_subkind_p(k1))))
    } else if (k1 == "vec") {
        (!al_truthy(&(xa_air_opt_h_vec_subkind_p(k2))))
    } else if (k2 == "number") {
        (!((k1 == "fix") || (k1 == "bigint") || (k1 == "f64")))
    } else if (k1 == "number") {
        (!((k2 == "fix") || (k2 == "bigint") || (k2 == "f64")))
    } else if (k2 == "list") {
        (!((k1 == "pair") || (k1 == "nil")))
    } else if (k1 == "list") {
        (!((k2 == "pair") || (k2 == "nil")))
    } else {
        let tg1 = xa_air_opt_h_kind_tag(k1);
        let tg2 = xa_air_opt_h_kind_tag(k2);
        if ((tg1 < 0) || (tg2 < 0)) {
            None
        } else if (!(tg1 == tg2)) {
            true
        } else if (tg1 == 5) {
            (!(k1 == k2))
        } else {
            None
        }
    }
}

/// Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
pub fn xa_air_opt_h_fact_disjoint_p(f: Val, kind: Val) -> Val {
    let k2 = xa_air_opt_h_kind_norm(kind);
    if (f == "fix") {
        xa_air_opt_h_kind_disjoint_p("fix", k2)
    } else if (pairp(f) && (head(f) == "kind")) {
        xa_air_opt_h_kind_disjoint_p(nth(1, f), k2)
    } else if (pairp(f) && (head(f) == "tag")) {
        let tg = nth(1, f);
        if (tg == 0) {
            xa_air_opt_h_kind_disjoint_p("fix", k2)
        } else if (tg == 1) {
            xa_air_opt_h_kind_disjoint_p("pair", k2)
        } else if (tg == 2) {
            xa_air_opt_h_kind_disjoint_p("string", k2)
        } else if (tg == 3) {
            xa_air_opt_h_kind_disjoint_p("symbol", k2)
        } else if (tg == 4) {
            xa_air_opt_h_kind_disjoint_p("closure", k2)
        } else if (tg == 6) {
            xa_air_opt_h_kind_disjoint_p("bigint", k2)
        } else if (tg == 7) {
            xa_air_opt_h_kind_disjoint_p("nil", k2)
        } else if (tg == 5) {
            if (k2 == "list") {
                true
            } else if (k2 == "number") {
                None
            } else {
                let ktg = xa_air_opt_h_kind_tag(k2);
                ((ktg >= 0) && (!(ktg == 5)))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
pub fn xa_air_opt_h_facts_disjoint_p(flist: Val, kind: Val) -> Val {
    if flist.is_none() {
        None
    } else if al_truthy(&(xa_air_opt_h_fact_disjoint_p(head(flist), kind))) {
        true
    } else {
        xa_air_opt_h_facts_disjoint_p(tail(flist), kind)
    }
}

/// Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
pub fn xa_air_opt_h_facts_is_nil_p(flist: Val) -> Val {
    (xa_air_opt_h_facts_known_tag(flist) == 7)
}

/// Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
pub fn xa_air_opt_h_facts_non_nil_p(flist: Val) -> Val {
    al_or(
        xa_air_opt_list_has_eq_p(flist, "non-nil"),
        || {
            let tg = xa_air_opt_h_facts_known_tag(flist);
            ((tg >= 0) && (!(tg == 7)))
        }
    )
}

/// Retrieves known facts for an AIR-H operand from the fact-map or directly from immediate tags.
pub fn xa_air_opt_h_op_facts(opnd: Val, fm: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("var")) {
            xa_air_opt_fmap_get(fm, nth(1, opnd))
        } else if al_eq(tag, sym("imm-nil")) {
            vec![vec!["tag", 7]]
        } else if (al_eq(tag, sym("imm-t")) || al_eq(tag, sym("imm-sym"))) {
            vec![vec!["kind", "symbol"]]
        } else {
            None
        }
    }
}

/// Seeds a block's entry fact-map with facts already annotated on its SSA block parameters.
pub fn xa_air_opt_h_seed_params(params: Val, fm: Val) -> Val {
    if params.is_none() {
        fm
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let pf = xa_air_v_param_facts(p);
        xa_air_opt_h_seed_params(tail(params), xa_air_opt_fmap_add_list(fm, nm, pf))
    }
}

/// Filter unreachable predecessors only when the rank map is supplied. The CFG already deduplicates edges.
// local
fn xa_air_opt_h_filter_rpreds(preds: Val, rpo_num: Val, acc: Val) -> Val {
    if preds.is_none() {
        reverse(acc)
    } else {
        let p = head(preds);
        xa_air_opt_h_filter_rpreds(tail(preds), rpo_num, (if al_truthy(&(xa_air_opt_rn_has(rpo_num, p))) { cons(p, acc) } else { acc }))
    }
}

/// The common fully reachable CFG can share its predecessor list directly.
// local
fn xa_air_opt_h_rpreds(preds: Val, rpo_num: Val) -> Val {
    if (rpo_num.is_none() || preds.is_none()) {
        preds
    } else if tail(preds).is_none() {
        if al_truthy(&(xa_air_opt_rn_has(rpo_num, head(preds)))) {
            preds
        } else {
            None
        }
    } else {
        xa_air_opt_h_filter_rpreds(preds, rpo_num, None)
    }
}

/// Checks whether every reachable predecessor has finished single-pass RPO fact propagation.
pub fn xa_air_opt_h_all_done_p(preds: Val, done_m: Val) -> Val {
    if preds.is_none() {
        true
    } else if (!done_m.contains_key(head(preds))) {
        None
    } else {
        xa_air_opt_h_all_done_p(tail(preds), done_m)
    }
}

/// Read a saved block exit or pre-catch field. An unprocessed predecessor has no snapshot.
// local
fn xa_air_opt_h_exit_field(exits: Val, block: Val, field: Val) -> Val {
    let snapshot = exits.get(block);
    if snapshot.is_none() {
        None
    } else {
        al_vec_ref(snapshot, field)
    }
}

/// Intersects exit fact-maps across all reachable predecessors of a CFG merge block.
pub fn xa_air_opt_h_inter_preds_fm(preds: Val, exit_m: Val, acc: Val) -> Val {
    if preds.is_none() {
        acc
    } else {
        let pf = xa_air_opt_h_exit_field(exit_m, head(preds), 0);
        xa_air_opt_h_inter_preds_fm(tail(preds), exit_m, xa_air_opt_fmap_inter(acc, pf))
    }
}

/// Intersects exit checked-value maps across all reachable predecessors so reused checks dominate the join.
pub fn xa_air_opt_h_inter_preds_chk(preds: Val, exits: Val, acc: Val) -> Val {
    if preds.is_none() {
        acc
    } else {
        let pc = xa_air_opt_h_exit_field(exits, head(preds), 1);
        xa_air_opt_h_inter_preds_chk(tail(preds), exits, xa_air_opt_fmap_inter(acc, pc))
    }
}

/// Projects incoming branch-argument facts from one predecessor onto the target block's parameter names.
pub fn xa_air_opt_h_edge_param_facts(arg_ops: Val, bparams: Val, pred_fm: Val, acc_m: Val) -> Val {
    if (arg_ops.is_none() || bparams.is_none()) {
        acc_m
    } else {
        let bp = head(bparams);
        let bnm = xa_air_v_param_name(bp);
        let af = xa_air_opt_h_op_facts(head(arg_ops), pred_fm);
        xa_air_opt_h_edge_param_facts(tail(arg_ops), tail(bparams), pred_fm, (if af.is_none() { acc_m } else { map_put(acc_m, bnm, af) }))
    }
}

/// Intersects incoming edge-argument fact maps across multiple predecessors for each block parameter.
pub fn xa_air_opt_h_inter_param_maps(bparams: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if bparams.is_none() {
        acc
    } else {
        let bnm = xa_air_v_param_name(head(bparams));
        let fl1 = m1.get(bnm);
        let fl2 = m2.get(bnm);
        if (fl1.is_none() || fl2.is_none()) {
            xa_air_opt_h_inter_param_maps(tail(bparams), m1, m2, acc)
        } else {
            let common = xa_air_opt_facts_inter_loop(fl1, fl2, None);
            xa_air_opt_h_inter_param_maps(tail(bparams), m1, m2, (if common.is_none() { acc } else { map_put(acc, bnm, common) }))
        }
    }
}

/// Collects and intersects incoming branch-argument facts across all non-handler incoming edges.
pub fn xa_air_opt_h_collect_in_param_facts(in_edges: Val, bparams: Val, exit_m: Val, cur: Val, has_any: Val) -> Val {
    if in_edges.is_none() {
        if al_truthy(&(has_any)) {
            cur
        } else {
            HashMap::new()
        }
    } else {
        let ed = head(in_edges);
        let pred = head(ed);
        let arg_ops = nth(1, ed);
        let handler_p = nth(2, ed);
        let pfm = xa_air_opt_h_exit_field(exit_m, pred, 0);
        if (al_truthy(&(handler_p)) || arg_ops.is_none()) {
            HashMap::new()
        } else if pfm.is_none() {
            xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, cur, has_any)
        } else {
            let pm = xa_air_opt_h_edge_param_facts(arg_ops, bparams, pfm, HashMap::new());
            if has_any.is_none() {
                xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, pm, true)
            } else {
                xa_air_opt_h_collect_in_param_facts(tail(in_edges), bparams, exit_m, xa_air_opt_h_inter_param_maps(bparams, cur, pm, HashMap::new()), true)
            }
        }
    }
}

/// Installs intersected incoming edge-argument facts for a block's parameters into its entry fact-map.
pub fn xa_air_opt_h_apply_edge_pfacts(bparams: Val, pm: Val, fm: Val) -> Val {
    if bparams.is_none() {
        fm
    } else {
        let bnm = xa_air_v_param_name(head(bparams));
        let fl = pm.get(bnm);
        xa_air_opt_h_apply_edge_pfacts(tail(bparams), pm, (if fl.is_none() { fm } else { xa_air_opt_fmap_add_list(fm, bnm, fl) }))
    }
}

/// Propagates (kind pair) up the h.car/h.cdr provenance chain once a child value is proven non-nil.
pub fn xa_air_opt_h_add_carcdr_parents(v: Val, carcdr_m: Val, fm: Val, steps: Val) -> Val {
    if ((steps >= 16) || (carcdr_m.len() == 0)) {
        fm
    } else {
        let p = carcdr_m.get(v);
        if p.is_none() {
            fm
        } else {
            xa_air_opt_h_add_carcdr_parents(p, carcdr_m, xa_air_opt_fmap_add(fm, p, vec!["kind", "pair"]), al_wrap((steps + 1)))
        }
    }
}

/// Refines a single-predecessor block's entry fact-map along the true edge of an h.is or h.null? branch,
/// records internal `non-nil` along the false edge of an h.null? branch, propagates (kind pair) up any h.car/h.cdr
/// provenance chain when a value is proven non-nil, and on the true edge of `h.eq a b` shares each operand's type
/// facts with the other.
pub fn xa_air_opt_h_branch_edge_fact(pred_blk: Val, cur_bname: Val, cond_m: Val, carcdr_m: Val, fm: Val) -> Val {
    let term = xa_air_blk_term(pred_blk);
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
        let targs = xa_air_term_args(term);
        let c_op = nth(0, targs);
        let t_ref = nth(1, targs);
        let f_ref = nth(2, targs);
        let t_name = xa_air_v_op_arg1(t_ref);
        let f_name = xa_air_v_op_arg1(f_ref);
        if (al_eq(xa_air_v_op_tag(c_op), sym("var")) && (!(t_name == f_name))) {
            let ci = cond_m.get(xa_air_v_op_arg1(c_op));
            if ci.is_none() {
                fm
            } else if (cur_bname == t_name) {
                if al_eq(head(ci), sym("is")) {
                    let kf = xa_air_opt_h_kind_to_fact(nth(1, ci));
                    let vn = nth(2, ci);
                    if kf.is_none() {
                        fm
                    } else {
                        let fm1 = xa_air_opt_fmap_add(fm, vn, kf);
                        if al_truthy(&(xa_air_opt_h_facts_non_nil_p(vec![kf]))) {
                            xa_air_opt_h_add_carcdr_parents(vn, carcdr_m, fm1, 0)
                        } else {
                            fm1
                        }
                    }
                } else if al_eq(head(ci), sym("null")) {
                    xa_air_opt_fmap_add(fm, nth(1, ci), vec!["tag", 7])
                } else if al_eq(head(ci), sym("eq")) {
                    xa_air_opt_h_eq_edge_facts(fm, carcdr_m, nth(1, ci), nth(2, ci))
                } else {
                    fm
                }
            } else if ((cur_bname == f_name) && al_eq(head(ci), sym("null"))) {
                let vn = nth(1, ci);
                let fm1 = xa_air_opt_fmap_add(fm, vn, "non-nil");
                xa_air_opt_h_add_carcdr_parents(vn, carcdr_m, fm1, 0)
            } else {
                fm
            }
        } else {
            fm
        }
    } else {
        fm
    }
}

/// Keeps only representation facts (fix, kind, tag, non-nil) that hold for every word identical to a value.
pub fn xa_air_opt_h_type_facts(flist: Val, acc: Val) -> Val {
    if flist.is_none() {
        acc
    } else {
        let f = head(flist);
        xa_air_opt_h_type_facts(tail(flist), if ((f == "fix") || (f == "non-nil") || (pairp(f) && ((head(f) == "kind") || (head(f) == "tag")))) {
            cons(f, acc)
        } else {
            acc
        })
    }
}

/// True edge of `h.eq a b`: both operands are the same word, so each var operand inherits the other's representation
/// facts, and a non-nil operand proves pair sources along both operands' h.car/h.cdr provenance chains.
pub fn xa_air_opt_h_eq_edge_facts(fm: Val, carcdr_m: Val, a_op: Val, b_op: Val) -> Val {
    let af = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(a_op, fm), None);
    let bf = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(b_op, fm), None);
    let an = (if al_eq(xa_air_v_op_tag(a_op), sym("var")) { xa_air_v_op_arg1(a_op) } else { None });
    let bn = (if al_eq(xa_air_v_op_tag(b_op), sym("var")) { xa_air_v_op_arg1(b_op) } else { None });
    let fm1 = (if an.is_none() { fm } else { xa_air_opt_fmap_add_list(fm, an, bf) });
    let fm2 = (if bn.is_none() { fm1 } else { xa_air_opt_fmap_add_list(fm1, bn, af) });
    if (al_truthy(&(xa_air_opt_h_facts_non_nil_p(af))) ||
        al_truthy(&(xa_air_opt_h_facts_non_nil_p(bf)))) {
        let fm3 = (if an.is_none() { fm2 } else { xa_air_opt_h_add_carcdr_parents(an, carcdr_m, fm2, 0) });
        if bn.is_none() {
            fm3
        } else {
            xa_air_opt_h_add_carcdr_parents(bn, carcdr_m, fm3, 0)
        }
    } else {
        fm2
    }
}

/// Records the branch-condition descriptor of an `h.eq` result (keyed by its own SSA name, like the h.is and h.null?
/// descriptors) so its true edge can share facts between the operands.
pub fn xa_air_opt_h_note_cond_src(cond_m: Val, opstr: Val, d0: Val, args: Val) -> Val {
    if (stringp(d0) &&
        (opstr.len() == 4) &&
        (opstr == "h.eq") &&
        pairp(args) &&
        pairp(tail(args)) &&
        (al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) ||
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))) {
        map_put(cond_m, d0, vec![sym("eq"), nth(0, args), nth(1, args)])
    } else {
        cond_m
    }
}

/// Maps known call.rt runtime primitive names to their statically guaranteed return kind/fixnum fact.
pub fn xa_air_opt_h_rt_proven_fact(rtn: Val) -> Val {
    if ((rtn == "rt_b_f64") ||
        (rtn == "rt_b_f64_add") ||
        (rtn == "rt_b_f64_sub") ||
        (rtn == "rt_b_f64_mul") ||
        (rtn == "rt_b_f64_div") ||
        (rtn == "rt_b_f64_sqrt") ||
        (rtn == "rt_f64_box") ||
        (rtn == "rt_b_f64_vec_ref") ||
        (rtn == "rt_b_f64_vec_sum") ||
        (rtn == "rt_b_f64_vec_dot")) {
        vec!["kind", "f64"]
    } else if ((rtn == "rt_b_f64_to_str") ||
        (rtn == "rt_b_number_to_string") ||
        (rtn == "rt_b_substring") ||
        (rtn == "rt_b_str") ||
        (rtn == "rt_b_string_downcase") ||
        (rtn == "rt_b_string_append") ||
        (rtn == "rt_str_append2") ||
        (rtn == "rt_b_symbol_to_string") ||
        (rtn == "rt_b_string_ref") ||
        (rtn == "rt_b_string_join") ||
        (rtn == "rt_b_slice_to_string") ||
        (rtn == "rt_b_format_sexp") ||
        (rtn == "rt_b_sha256") ||
        (rtn == "rt_str_range_to_str") ||
        (rtn == "rt_b_mmap_file") ||
        (rtn == "rt_b_read_file") ||
        (rtn == "rt_b_bytes_concat")) {
        vec!["kind", "string"]
    } else if ((rtn == "rt_b_string_length") ||
        (rtn == "rt_b_vec_len") ||
        (rtn == "rt_b_char_code") ||
        (rtn == "rt_b_char_code_at") ||
        (rtn == "rt_b_map_len") ||
        (rtn == "rt_b_f64_vec_len") ||
        (rtn == "rt_b_len") ||
        (rtn == "rt_b_length") ||
        (rtn == "rt_b_string_find") ||
        (rtn == "rt_b_bytes_skip_ws") ||
        (rtn == "rt_b_bytes_scan_atom") ||
        (rtn == "rt_b_bytes_find_byte") ||
        (rtn == "rt_b_bytes_u32_at")) {
        "fix"
    } else if ((rtn == "rt_b_make_map") ||
        (rtn == "rt_b_map_put") ||
        (rtn == "rt_fbip_map_put") ||
        (rtn == "rt_b_map_from_pairs") ||
        (rtn == "rt_b_map_merge") ||
        (rtn == "rt_b_map_del")) {
        vec!["kind", "map"]
    } else if ((rtn == "rt_b_sym") ||
        (rtn == "rt_b_string_to_symbol") ||
        (rtn == "rt_str_range_to_sym") ||
        (rtn == "rt_intern_buf_ptr") ||
        (rtn == "rt_intern_buf")) {
        vec!["kind", "symbol"]
    } else if ((rtn == "rt_b_f64_vec_from_list") ||
        (rtn == "rt_b_f64_vec_set") ||
        (rtn == "rt_fbip_f64_vec_set") ||
        (rtn == "rt_b_f64_vec_add") ||
        (rtn == "rt_b_f64_vec_mul") ||
        (rtn == "rt_b_f64_vec_scale") ||
        (rtn == "rt_b_f64_vec_axpy") ||
        (rtn == "rt_fbip_f64_vec_axpy")) {
        vec!["kind", "f64-vec"]
    } else {
        None
    }
}

/// Derives the proven output kind/fixnum/tag fact of an AIR-H defining instruction via prefix-char dispatch.
pub fn xa_air_opt_h_def_proven_fact(opstr: Val, args: Val) -> Val {
    if (opstr.len() < 3) {
        None
    } else {
        let c0 = al_at(opstr, 0);
        let c2 = al_at(opstr, 2);
        if (c0 == 99) {
            if ((opstr == "call.rt") && pairp(args) && al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym"))) {
                xa_air_opt_h_rt_proven_fact((xa_air_v_op_arg1(nth(0, args))).to_string())
            } else {
                None
            }
        } else if (!(c0 == 104)) {
            None
        } else if (c2 == 99) {
            if (opstr == "h.const") {
                let a0 = nth(0, args);
                if (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                    al_truthy(&(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0))))) {
                    "fix"
                } else if al_eq(xa_air_v_op_tag(a0), sym("imm-nil")) {
                    vec!["tag", 7]
                } else if (al_eq(xa_air_v_op_tag(a0), sym("imm-t")) || al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))) {
                    vec!["kind", "symbol"]
                } else {
                    None
                }
            } else if (opstr == "h.cons") {
                vec!["kind", "pair"]
            } else if (opstr == "h.clo.new") {
                vec!["kind", "closure"]
            } else if (opstr == "h.check") {
                xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(nth(0, args)))
            } else {
                None
            }
        } else if (c2 == 102) {
            if (opstr == "h.f64.box") {
                vec!["kind", "f64"]
            } else if ((opstr == "h.fx.add") ||
                (opstr == "h.fx.sub") ||
                (opstr == "h.fx.mul") ||
                (opstr == "h.fx.div") ||
                (opstr == "h.fx.mod") ||
                (opstr == "h.fx.and") ||
                (opstr == "h.fx.or") ||
                (opstr == "h.fx.xor") ||
                (opstr == "h.fx.shl") ||
                (opstr == "h.fx.shr")) {
                "fix"
            } else {
                None
            }
        } else if (c2 == 109) {
            if ((opstr == "h.map.put") || (opstr == "h.map.put.reuse")) {
                vec!["kind", "map"]
            } else {
                None
            }
        } else if (c2 == 114) {
            if (opstr == "h.refine") {
                xa_air_v_op_arg1(nth(1, args))
            } else {
                None
            }
        } else if (c2 == 115) {
            if (opstr == "h.str.cat") {
                vec!["kind", "string"]
            } else if ((opstr == "h.str.len") || (opstr == "h.str.byte")) {
                "fix"
            } else {
                None
            }
        } else if (c2 == 118) {
            if (opstr == "h.vec.len") {
                "fix"
            } else if ((opstr == "h.vec.new") || (opstr == "h.vec.set") || (opstr == "h.vec.set.reuse")) {
                vec!["kind", "vec"]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Builds the composite "var::kind" key used to remember dominating h.check outputs for copy reuse.
pub fn xa_air_opt_h_chk_key(vn: Val, kind: Val) -> Val {
    xa_cat3(vn, "::", kind)
}

/// Materializes a folded AIR-H b1 constant as (h.eq nil nil) for true or (h.eq nil t) for false.
pub fn xa_air_opt_h_b1_fold_inst(dsts: Val, src: Val, attrs: Val, truth_p: Val) -> Val {
    let rhs = if al_truthy(&(truth_p)) {
        vec![vec![sym("imm-nil")], vec![sym("imm-nil")]]
    } else {
        vec![vec![sym("imm-nil")], vec![sym("imm-t")]]
    };
    xa_air_mk_inst(dsts, "h.eq", rhs, None, src, attrs)
}

/// Extracts a known 61-bit fixnum constant from an 'imm-i operand or the propagated constant-int map.
pub fn xa_air_opt_h_op_int_const(opnd: Val, cint_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else if al_eq(head(opnd), sym("imm-i")) {
        let v = nth(1, opnd);
        if (numberp(v) && (!f64p(v)) && al_truthy(&(xa_air_l_fixnum_fits(v)))) {
            cons(true, v)
        } else {
            None
        }
    } else if al_eq(head(opnd), sym("var")) {
        xa_air_opt_pmap_get(cint_m, nth(1, opnd))
    } else {
        None
    }
}

/// Checks whether an operand is a constant integer in [-2^20, 2^20] for overflow-free shr1 addition proofs.
pub fn xa_air_opt_h_op_small_const_p(opnd: Val, cint_m: Val) -> Val {
    let c = xa_air_opt_h_op_int_const(opnd, cint_m);
    ((!c.is_none()) && ((tail(c) >= -1048576) && (tail(c) <= 1048576)))
}

/// Checks whether a 'var operand is known to come from a fixnum right-shift by 1..60 bits.
pub fn xa_air_opt_h_op_shr1_p(opnd: Val, shr1_m: Val) -> Val {
    if al_eq(xa_air_v_op_tag(opnd), sym("var")) {
        xa_air_opt_pmap_has_p(shr1_m, xa_air_v_op_arg1(opnd))
    } else {
        None
    }
}

/// Intersects two string-keyed maps, retaining only keys present in both with equal values.
pub fn xa_air_opt_h_inter_sb_loop(keys: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let h1 = xa_sb_get(k, m1);
        let h2 = xa_sb_get(k, m2);
        if ((!h1.is_none()) && (!h2.is_none()) && (tail(h1) == tail(h2))) {
            xa_air_opt_h_inter_sb_loop(tail(keys), m1, m2, map_put(acc, k, tail(h1)))
        } else {
            xa_air_opt_h_inter_sb_loop(tail(keys), m1, m2, acc)
        }
    }
}

/// Intersects two metadata maps (cint-m or shr1-m) at a CFG join, bailing out above xa-air-opt-join-limit.
pub fn xa_air_opt_h_inter_sb(m1: Val, m2: Val) -> Val {
    if ((m1.len() == 0) ||
        (m2.len() == 0) ||
        (m1.len() > xa_air_opt_join_limit()) ||
        (m2.len() > xa_air_opt_join_limit())) {
        HashMap::new()
    } else {
        xa_air_opt_h_inter_sb_loop(map_keys(m1), m1, m2, HashMap::new())
    }
}

/// Intersects (cint-m . shr1-m) fixnum-range metadata pairs across all reachable predecessors.
pub fn xa_air_opt_h_inter_preds_meta(rpreds: Val, exits: Val, cur: Val) -> Val {
    if rpreds.is_none() {
        cur
    } else {
        let pm = xa_air_opt_h_exit_field(exits, head(rpreds), 2);
        if pm.is_none() {
            cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
        } else {
            xa_air_opt_h_inter_preds_meta(tail(rpreds), exits, cons(xa_air_opt_pmap_inter(head(cur), head(pm)), xa_air_opt_pmap_inter(tail(cur), tail(pm))))
        }
    }
}

/// Intra-block AIR-H fact propagation: elides redundant h.check, folds h.is/h.null? (recording each folded test as
/// ('k truth) in cond-m, so the block loop can tell which branch edges are dead), proves shr1+small-const fixnum ops,
/// tracks h.car/h.cdr provenance, and snapshots pre-h.catch.enter facts.
// local
fn xa_air_opt_h_facts_insts(insts: Vec<Val>, i: i64, n: i64, fm: Val, chk_m: Val, cond_m: Val, carcdr_m: Val, cint_m: Val, shr1_m: Val, subst: Val, pre_fm: Val, pre_chk: Val, has_ce: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }),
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
    } else {
        let orig = al_vec_ref(insts, i);
        let ins0 = (if (subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, subst) });
        let sub_chg = (!(al_eq(ins0, orig)));
        let ia = (if pairp(ins0) { tail(ins0) } else { None });
        let dsts = (if pairp(ia) { head(ia) } else { None });
        let ib = (if pairp(ia) { tail(ia) } else { None });
        let op = (if pairp(ib) { head(ib) } else { None });
        let ic = (if pairp(ib) { tail(ib) } else { None });
        let args = (if pairp(ic) { head(ic) } else { None });
        let id = (if pairp(ic) { tail(ic) } else { None });
        let facts0 = (if pairp(id) { head(id) } else { None });
        let ie = (if pairp(id) { tail(id) } else { None });
        let isrc = (if pairp(ie) { head(ie) } else { None });
        let ig = (if pairp(ie) { tail(ie) } else { None });
        let attrs = (if pairp(ig) { head(ig) } else { None });
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        let is_ce = (has_ce.is_none() && (opstr == "h.catch.enter"));
        let npre_fm = (if al_truthy(&(is_ce)) { fm } else { pre_fm });
        let npre_chk = (if al_truthy(&(is_ce)) { chk_m } else { pre_chk });
        let nhas_ce = (if al_truthy(&(has_ce)) { has_ce } else { is_ce });
        if ((opstr == "h.check") && pairp(dsts) && pairp(args) && pairp(tail(args))) {
            let kind = xa_air_v_op_arg1(nth(0, args));
            let x_op = nth(1, args);
            let xf = xa_air_opt_h_op_facts(x_op, fm);
            let can_elide = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xf, kind))) {
                (!(al_truthy(&(xa_air_opt_tags_has_p(facts0, "unique")))))
            } else {
                None
            };
            if al_truthy(&(can_elide)) {
                if al_eq(xa_air_v_op_tag(x_op), sym("var")) {
                    let xnm = xa_air_v_op_arg1(x_op);
                    let chkh = xa_air_opt_fmap_get(chk_m, xa_air_opt_h_chk_key(xnm, kind));
                    let rep = (if chkh.is_none() { xnm } else { head(chkh) });
                    let nsubst = map_put(subst, d0, vec![sym("var"), rep]);
                    xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, cond_m, carcdr_m, cint_m, shr1_m, nsubst, npre_fm, npre_chk, nhas_ce, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
                } else {
                    let kf = xa_air_opt_h_kind_to_fact(kind);
                    let nfacts = (if kf.is_none() { facts0 } else { xa_air_opt_facts_add(facts0, kf) });
                    let nins = xa_air_mk_inst(dsts, "h.const", vec![x_op], nfacts, isrc, attrs);
                    let nfm = xa_air_opt_fmap_add_list(fm, d0, nfacts);
                    xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, nfm, chk_m, cond_m, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                }
            } else {
                let kf = xa_air_opt_h_kind_to_fact(kind);
                let nfacts = (if kf.is_none() { facts0 } else { xa_air_opt_facts_add(facts0, kf) });
                let fchg = (!(nfacts == facts0));
                let nins = (if al_truthy(&(fchg)) { xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) } else { ins0 });
                let fm1 = xa_air_opt_fmap_add_list(fm, d0, nfacts);
                let xvar = (if al_eq(xa_air_v_op_tag(x_op), sym("var")) { xa_air_v_op_arg1(x_op) } else { None });
                let fm2 = if (stringp(xvar) && (!kf.is_none())) {
                    {
                        let fm2a = xa_air_opt_fmap_add(fm1, xvar, kf);
                        if al_truthy(&(xa_air_opt_h_facts_non_nil_p(vec![kf]))) {
                            xa_air_opt_h_add_carcdr_parents(xvar, carcdr_m, fm2a, 0)
                        } else {
                            fm2a
                        }
                    }
                } else {
                    fm1
                };
                let nchk = if stringp(xvar) {
                    xa_air_opt_fmap_put_once(chk_m, xa_air_opt_h_chk_key(xvar, kind), vec![d0])
                } else {
                    chk_m
                };
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm2, nchk, cond_m, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg)) { sub_chg } else { fchg })), (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(sub_chg)) { sub_chg } else { fchg }) }))
            }
        } else if ((opstr == "h.is") && pairp(dsts) && pairp(args) && pairp(tail(args))) {
            let kind = xa_air_v_op_arg1(nth(0, args));
            let x_op = nth(1, args);
            let xf = xa_air_opt_h_op_facts(x_op, fm);
            if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xf, kind))) {
                let nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, true);
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, vec![sym("k"), true]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
            } else if al_truthy(&(xa_air_opt_h_facts_disjoint_p(xf, kind))) {
                let nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, None);
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, vec![sym("k"), None]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
            } else {
                let ncond = if al_eq(xa_air_v_op_tag(x_op), sym("var")) {
                    map_put(cond_m, d0, vec![sym("is"), kind, xa_air_v_op_arg1(x_op)])
                } else {
                    cond_m
                };
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, ncond, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, ins0, acc, chg, sub_chg), (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else if ((opstr == "h.null?") && pairp(dsts) && pairp(args)) {
            let x_op = nth(0, args);
            let xf = xa_air_opt_h_op_facts(x_op, fm);
            if al_truthy(&(xa_air_opt_h_facts_is_nil_p(xf))) {
                let nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, true);
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, vec![sym("k"), true]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
            } else if al_truthy(&(xa_air_opt_h_facts_non_nil_p(xf))) {
                let nins = xa_air_opt_h_b1_fold_inst(dsts, isrc, attrs, None);
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, map_put(cond_m, d0, vec![sym("k"), None]), carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
            } else {
                let ncond = if al_eq(xa_air_v_op_tag(x_op), sym("var")) {
                    map_put(cond_m, d0, vec![sym("null"), xa_air_v_op_arg1(x_op)])
                } else {
                    cond_m
                };
                xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, fm, chk_m, ncond, carcdr_m, cint_m, shr1_m, subst, npre_fm, npre_chk, nhas_ce, xa_air_opt_l_sr_acc(insts, i, ins0, acc, chg, sub_chg), (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else {
            let single_dst = (pairp(dsts) && tail(dsts).is_none());
            let pf0 = (if al_truthy(&(single_dst)) { xa_air_opt_h_def_proven_fact(opstr, args) } else { None });
            let pf = if (pf0.is_none() &&
                    al_truthy(&(single_dst)) &&
                    ((opstr == "h.add") || (opstr == "h.sub")) &&
                    pairp(args) &&
                    pairp(tail(args))) {
                {
                    let a0 = nth(0, args);
                    let a1 = nth(1, args);
                    if ((al_truthy(&(xa_air_opt_h_op_small_const_p(a0, cint_m))) &&
                            al_truthy(&(xa_air_opt_h_op_shr1_p(a1, shr1_m)))) ||
                        (al_truthy(&(xa_air_opt_h_op_small_const_p(a1, cint_m))) &&
                            al_truthy(&(xa_air_opt_h_op_shr1_p(a0, shr1_m))))) {
                        "fix"
                    } else {
                        None
                    }
                }
            } else {
                pf0
            };
            let nfacts = (if pf.is_none() { facts0 } else { xa_air_opt_facts_add(facts0, pf) });
            let er = xa_air_opt_h_enrich_consumer(opstr, args, attrs, fm);
            let nattrs = (if er.is_none() { attrs } else { head(er) });
            let post_fact = tail(er);
            let fchg = ((!(nfacts == facts0)) || (!(nattrs == attrs)));
            let nins = (if al_truthy(&(fchg)) { xa_air_mk_inst(dsts, op, args, nfacts, isrc, nattrs) } else { ins0 });
            let fm1 = (if stringp(d0) { xa_air_opt_fmap_add_list(fm, d0, nfacts) } else { fm });
            let fm1p = if post_fact.is_none() {
                fm1
            } else {
                {
                    let v = head(post_fact);
                    let k = tail(post_fact);
                    let f = xa_air_opt_fmap_add(fm1, v, vec!["kind", k]);
                    if (k == "pair") {
                        xa_air_opt_h_add_carcdr_parents(v, carcdr_m, f, 0)
                    } else {
                        f
                    }
                }
            };
            let nfm = if ((opstr == "h.refine") &&
                    stringp(d0) &&
                    pairp(args) &&
                    al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
                xa_air_opt_fmap_add_list(fm1p, d0, xa_air_opt_fmap_get(fm1p, xa_air_v_op_arg1(head(args))))
            } else {
                fm1p
            };
            let is_aexit = (opstr == "h.arena.exit");
            let nchk = (if al_truthy(&(is_aexit)) { xa_air_opt_fmap_empty() } else { chk_m });
            let npre_chk2 = if (al_truthy(&(is_aexit)) && al_truthy(&(nhas_ce))) {
                xa_air_opt_fmap_empty()
            } else {
                npre_chk
            };
            let ncarcdr = (if al_truthy(&(is_aexit)) { HashMap::new() } else { (if (al_truthy(&(single_dst)) &&
                stringp(d0) &&
                ((opstr == "h.car") || (opstr == "h.cdr")) &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) { map_put(carcdr_m, d0, xa_air_v_op_arg1(nth(0, args))) } else { (if (al_truthy(&(single_dst)) &&
                stringp(d0) &&
                (opstr == "h.refine") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("var"))) { {
                let p = carcdr_m.get(xa_air_v_op_arg1(head(args)));
                if p.is_none() {
                    carcdr_m
                } else {
                    map_put(carcdr_m, d0, p)
                }
            } } else { carcdr_m }) }) });
            let ncint = if (stringp(d0) && (opstr == "h.const") && pairp(args)) {
                {
                    let c0 = xa_air_opt_h_op_int_const(nth(0, args), cint_m);
                    if c0.is_none() {
                        cint_m
                    } else {
                        xa_air_opt_pmap_put(cint_m, d0, tail(c0))
                    }
                }
            } else {
                cint_m
            };
            let nshr1 = (if (stringp(d0) && (opstr == "h.fx.shr") && pairp(args) && pairp(tail(args))) { {
                let sh = xa_air_opt_h_op_int_const(nth(1, args), cint_m);
                if ((!sh.is_none()) && (tail(sh) >= 1) && (tail(sh) <= 60)) {
                    xa_air_opt_pmap_put(shr1_m, d0, true)
                } else {
                    shr1_m
                }
            } } else { (if ((opstr == "h.refine") &&
                stringp(d0) &&
                pairp(args) &&
                al_truthy(&(xa_air_opt_h_op_shr1_p(head(args), shr1_m)))) { xa_air_opt_pmap_put(shr1_m, d0, true) } else { shr1_m }) });
            xa_air_opt_h_facts_insts(insts, al_wrap((i + 1)), n, nfm, nchk, xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args), ncarcdr, ncint, nshr1, subst, npre_fm, npre_chk2, nhas_ce, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg)) { sub_chg } else { fchg })), (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(sub_chg)) { sub_chg } else { fchg }) }))
        }
    }
}

/// Checks whether an AIR-H opcode consumes two fixnum-fast-path operands (for k0/k1 fixnum attribute hints).
pub fn xa_air_opt_h_fix2_op_p(opstr: Val) -> Val {
    if ((opstr.len() < 3) || (!(al_at(opstr, 0) == 104))) {
        None
    } else {
        let c2 = al_at(opstr, 2);
        if (c2 == 102) {
            (
                (opstr == "h.fx.add") ||
                (
                    (opstr == "h.fx.sub") ||
                    (
                        (opstr == "h.fx.mul") ||
                        (
                            (opstr == "h.fx.div") ||
                            (
                                (opstr == "h.fx.mod") ||
                                (
                                    (opstr == "h.fx.and") ||
                                    (
                                        (opstr == "h.fx.or") ||
                                        (
                                            (opstr == "h.fx.xor") ||
                                            (
                                                (opstr == "h.fx.shl") ||
                                                (
                                                    (opstr == "h.fx.shr") ||
                                                    (
                                                        (opstr == "h.fx.eq") ||
                                                        (
                                                            (opstr == "h.fx.lt") ||
                                                            ((opstr == "h.fx.le") || ((opstr == "h.fx.gt") || (opstr == "h.fx.ge")))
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
        } else if (c2 == 97) {
            (opstr == "h.add")
        } else if (c2 == 100) {
            (opstr == "h.div")
        } else if (c2 == 103) {
            ((opstr == "h.gt") || (opstr == "h.ge"))
        } else if (c2 == 108) {
            ((opstr == "h.lt") || (opstr == "h.le"))
        } else if (c2 == 109) {
            ((opstr == "h.mul") || (opstr == "h.mod"))
        } else if (c2 == 110) {
            (opstr == "h.num.eq")
        } else if (c2 == 115) {
            (opstr == "h.sub")
        } else {
            None
        }
    }
}

/// Attaches flow-sensitive operand-kind attributes (`k0`/`k1`/`k2`/`non-nil`) from `fm` onto H-level
/// consumer instructions so H-to-L lowering elides redundant tag checks; returns `(attrs . (var . kind))`,
/// or nil to keep the existing attributes. The optional fact holds only after normal completion.
pub fn xa_air_opt_h_enrich_consumer(opstr: Val, args: Val, attrs: Val, fm: Val) -> Val {
    if (args.is_none() || (opstr.len() < 3)) {
        None
    } else {
        let c0 = al_at(opstr, 0);
        let c2 = al_at(opstr, 2);
        if (c0 == 99) {
            if ((opstr == "call.rt") &&
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-sym")) &&
                pairp(tail(args))) {
                let rtn = (xa_air_v_op_arg1(nth(0, args))).to_string();
                if ((rtn == "rt_b_len") || (rtn == "rt_b_at")) {
                    let f1 = xa_air_opt_h_op_facts(nth(1, args), fm);
                    let a1 = (if al_truthy(&(xa_air_opt_h_facts_satisfy_p(f1, "string"))) { xa_air_opt_attrs_set(attrs, "k1", "string") } else { (if al_truthy(&(xa_air_opt_h_facts_satisfy_p(f1, "vec"))) { xa_air_opt_attrs_set(attrs, "k1", "vec") } else { attrs }) });
                    let a2 = if ((rtn == "rt_b_at") &&
                            pairp(tail(tail(args))) &&
                            al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(2, args), fm), "fix")))) {
                        xa_air_opt_attrs_set(a1, "k2", "fix")
                    } else {
                        a1
                    };
                    cons(a2, None)
                } else if ((rtn == "rt_b_f64") || (rtn == "rt_b_f64_to_str")) {
                    if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                        cons(xa_air_opt_attrs_set(attrs, "k1", "fix"), None)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (!(c0 == 104)) {
            None
        } else if (c2 == 99) {
            if ((opstr == "h.car") || (opstr == "h.cdr")) {
                let a0 = head(args);
                let f0 = xa_air_opt_h_op_facts(a0, fm);
                let v = (if al_eq(xa_air_v_op_tag(a0), sym("var")) { xa_air_v_op_arg1(a0) } else { None });
                if al_truthy(&(xa_air_opt_h_facts_satisfy_p(f0, "pair"))) {
                    cons(xa_air_opt_attrs_set(attrs, "k0", "pair"), None)
                } else if al_truthy(&(xa_air_opt_h_facts_non_nil_p(f0))) {
                    cons(
                        xa_air_opt_attrs_set(attrs, "non-nil", true),
                        (if v.is_none() { None } else { cons(v, "pair") })
                    )
                } else if al_truthy(&(xa_air_opt_h_facts_satisfy_p(f0, "list"))) {
                    cons(xa_air_opt_attrs_set(attrs, "k0", "list"), None)
                } else {
                    if v.is_none() {
                        None
                    } else {
                        cons(attrs, cons(v, "list"))
                    }
                }
            } else {
                None
            }
        } else if (c2 == 118) {
            if (opstr == "h.vec.len") {
                if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "vec"))) {
                    cons(xa_air_opt_attrs_set(attrs, "k0", "vec"), None)
                } else {
                    None
                }
            } else if ((opstr == "h.vec.ref") && pairp(tail(args))) {
                let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "vec"))) {
                    xa_air_opt_attrs_set(attrs, "k0", "vec")
                } else {
                    attrs
                };
                let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                } else {
                    a1
                };
                cons(a2, None)
            } else {
                None
            }
        } else if (c2 == 115) {
            if (opstr == "h.str.len") {
                if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "string"))) {
                    cons(xa_air_opt_attrs_set(attrs, "k0", "string"), None)
                } else {
                    None
                }
            } else if ((opstr == "h.str.byte") && pairp(tail(args))) {
                let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "string"))) {
                    xa_air_opt_attrs_set(attrs, "k0", "string")
                } else {
                    attrs
                };
                let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                } else {
                    a1
                };
                cons(a2, None)
            } else if ((opstr == "h.sub") && pairp(tail(args))) {
                let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(attrs, "k0", "fix")
                } else {
                    attrs
                };
                let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                } else {
                    a1
                };
                cons(a2, None)
            } else {
                None
            }
        } else if (c2 == 109) {
            if ((opstr == "h.map.get") && pairp(tail(args))) {
                let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "map"))) {
                    xa_air_opt_attrs_set(attrs, "k0", "map")
                } else {
                    attrs
                };
                let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "symbol"))) {
                    xa_air_opt_attrs_set(a1, "k1", "symbol")
                } else {
                    a1
                };
                cons(a2, None)
            } else if (((opstr == "h.mul") || (opstr == "h.mod")) && pairp(tail(args))) {
                let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(attrs, "k0", "fix")
                } else {
                    attrs
                };
                let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                    xa_air_opt_attrs_set(a1, "k1", "fix")
                } else {
                    a1
                };
                cons(a2, None)
            } else {
                None
            }
        } else if ((c2 == 102) && (opstr == "h.f64.unbox")) {
            if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "f64"))) {
                cons(xa_air_opt_attrs_set(attrs, "k0", "f64"), None)
            } else {
                None
            }
        } else if (pairp(tail(args)) && al_truthy(&(xa_air_opt_h_fix2_op_p(opstr)))) {
            let a1 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(0, args), fm), "fix"))) {
                xa_air_opt_attrs_set(attrs, "k0", "fix")
            } else {
                attrs
            };
            let a2 = if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(nth(1, args), fm), "fix"))) {
                xa_air_opt_attrs_set(a1, "k1", "fix")
            } else {
                a1
            };
            cons(a2, None)
        } else {
            None
        }
    }
}

/// Filters an internal fact list down to verifier-legal AIR facts (`"fix"` and `(kind K)`), dropping internal markers.
pub fn xa_air_opt_h_filter_ir_facts(flist: Val, acc: Val) -> Val {
    if flist.is_none() {
        reverse(acc)
    } else {
        let f = head(flist);
        if ((f == "fix") ||
            (pairp(f) &&
                (head(f) == "kind") &&
                pairp(tail(f)) &&
                stringp(nth(1, f)) &&
                (!(xa_air_kind_info(nth(1, f))).is_none()))) {
            xa_air_opt_h_filter_ir_facts(tail(flist), cons(f, acc))
        } else {
            xa_air_opt_h_filter_ir_facts(tail(flist), acc)
        }
    }
}

/// Merges converged IR-valid facts from `pm` onto a block's formal parameter specs; returns `(new-params . changed)`.
pub fn xa_air_opt_h_attach_param_facts(bparams: Val, pm: Val, acc: Val, chg: Val) -> Val {
    if bparams.is_none() {
        cons(reverse(acc), chg)
    } else {
        let p = head(bparams);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p);
        let pf0 = xa_air_v_param_facts(p);
        let add0 = pm.get(nm);
        let add = (if add0.is_none() { None } else { xa_air_opt_h_filter_ir_facts(add0, None) });
        let pf1 = (if add.is_none() { pf0 } else { xa_air_opt_facts_merge(pf0, add) });
        let pchg = (!(pf1 == pf0));
        xa_air_opt_h_attach_param_facts(tail(bparams), pm, cons((if al_truthy(&(pchg)) { vec![nm, ty, pf1] } else { p }), acc), (if al_truthy(&(chg)) { chg } else { pchg }))
    }
}

/// Checks whether any reachable predecessor of block `b` has RPO rank >= `b`'s rank (indicating a back-edge).
pub fn xa_air_opt_h_has_backedge_p(preds: Val, brank: Val, rpo_num: Val) -> Val {
    if preds.is_none() {
        None
    } else {
        let pr = xa_air_opt_rn_get(rpo_num, head(preds));
        if ((!pr.is_none()) && (pr >= brank)) {
            true
        } else {
            xa_air_opt_h_has_backedge_p(tail(preds), brank, rpo_num)
        }
    }
}

/// Collects all non-entry, non-handler loop headers that carry block parameters eligible for fact fixpoint.
pub fn xa_air_opt_h_find_lh_bparams(rpo: Val, blocks: Val, preds_m: Val, in_edges_m: Val, rpo_num: Val, acc: Val) -> Val {
    if rpo.is_none() {
        reverse(acc)
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        if ((!(b == 0)) &&
            pairp(xa_air_blk_params(blk)) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))))) &&
            (!al_truthy(&(xa_air_opt_h_has_handler_in_edge_p(in_edges_m.get(b))))) &&
            al_truthy(&(xa_air_opt_h_has_backedge_p(preds_m.get(b), xa_air_opt_rn_get(rpo_num, b), rpo_num)))) {
            xa_air_opt_h_find_lh_bparams(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, cons(b, acc))
        } else {
            xa_air_opt_h_find_lh_bparams(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, acc)
        }
    }
}

/// Fast fact-only instruction scan (no IR mutation) used inside the loop-header parameter fact fixpoint.
pub fn xa_air_opt_h_lh_scan_insts(insts: Val, i: Val, n: Val, fm: Val, cond_m: Val, carcdr_m: Val, pre_fm: Val, has_ce: Val) -> Val {
    if (i >= n) {
        vec![fm, cond_m, pre_fm, has_ce, carcdr_m]
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let facts0 = xa_air_inst_facts(ins);
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        let is_ce = (has_ce.is_none() && (opstr == "h.catch.enter"));
        let npre = (if al_truthy(&(is_ce)) { fm } else { pre_fm });
        let nce = (if al_truthy(&(has_ce)) { has_ce } else { is_ce });
        if ((opstr == "h.check") && pairp(dsts) && pairp(args) && pairp(tail(args))) {
            let kf = xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(nth(0, args)));
            let nf = (if kf.is_none() { facts0 } else { xa_air_opt_facts_add(facts0, kf) });
            let fm1 = xa_air_opt_fmap_add_list(fm, d0, nf);
            let xop = nth(1, args);
            let fm2 = if (al_eq(xa_air_v_op_tag(xop), sym("var")) && (!kf.is_none())) {
                {
                    let xv = xa_air_v_op_arg1(xop);
                    let fm2a = xa_air_opt_fmap_add(fm1, xv, kf);
                    if al_truthy(&(xa_air_opt_h_facts_non_nil_p(vec![kf]))) {
                        xa_air_opt_h_add_carcdr_parents(xv, carcdr_m, fm2a, 0)
                    } else {
                        fm2a
                    }
                }
            } else {
                fm1
            };
            xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm2, cond_m, carcdr_m, npre, nce)
        } else if ((opstr == "h.is") && pairp(dsts) && pairp(args) && pairp(tail(args))) {
            let xop = nth(1, args);
            let nc = if al_eq(xa_air_v_op_tag(xop), sym("var")) {
                map_put(cond_m, d0, vec![sym("is"), xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(xop)])
            } else {
                cond_m
            };
            xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm, nc, carcdr_m, npre, nce)
        } else if ((opstr == "h.null?") && pairp(dsts) && pairp(args)) {
            let xop = nth(0, args);
            let nc = if al_eq(xa_air_v_op_tag(xop), sym("var")) {
                map_put(cond_m, d0, vec![sym("null"), xa_air_v_op_arg1(xop)])
            } else {
                cond_m
            };
            xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm, nc, carcdr_m, npre, nce)
        } else {
            let single_dst = (pairp(dsts) && tail(dsts).is_none());
            let pf = (if al_truthy(&(single_dst)) { xa_air_opt_h_def_proven_fact(opstr, args) } else { None });
            let nf = (if pf.is_none() { facts0 } else { xa_air_opt_facts_add(facts0, pf) });
            let fm1 = (if stringp(d0) { xa_air_opt_fmap_add_list(fm, d0, nf) } else { fm });
            let fm2 = if ((opstr == "h.refine") &&
                    stringp(d0) &&
                    pairp(args) &&
                    al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
                xa_air_opt_fmap_add_list(fm1, d0, xa_air_opt_fmap_get(fm1, xa_air_v_op_arg1(head(args))))
            } else {
                fm1
            };
            let fm3 = if (((opstr == "h.car") || (opstr == "h.cdr")) &&
                    pairp(args) &&
                    al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
                    al_truthy(&(xa_air_opt_h_facts_non_nil_p(xa_air_opt_h_op_facts(nth(0, args), fm2))))) {
                {
                    let xv = xa_air_v_op_arg1(nth(0, args));
                    xa_air_opt_h_add_carcdr_parents(xv, carcdr_m, xa_air_opt_fmap_add(fm2, xv, vec!["kind", "pair"]), 0)
                }
            } else {
                fm2
            };
            let ncarcdr = (if (al_truthy(&(single_dst)) &&
                stringp(d0) &&
                ((opstr == "h.car") || (opstr == "h.cdr")) &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))) { map_put(carcdr_m, d0, xa_air_v_op_arg1(nth(0, args))) } else { (if (al_truthy(&(single_dst)) &&
                stringp(d0) &&
                (opstr == "h.refine") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("var"))) { {
                let p = carcdr_m.get(xa_air_v_op_arg1(head(args)));
                if p.is_none() {
                    carcdr_m
                } else {
                    map_put(carcdr_m, d0, p)
                }
            } } else { carcdr_m }) });
            xa_air_opt_h_lh_scan_insts(insts, al_wrap((i + 1)), n, fm3, xa_air_opt_h_note_cond_src(cond_m, opstr, d0, args), ncarcdr, npre, nce)
        }
    }
}

/// Single RPO pass of the loop-header fact-only fixpoint computing block exit fact maps.
pub fn xa_air_opt_h_lh_scan_rpo(rpo: Val, blocks: Val, preds_m: Val, in_edges_m: Val, rpo_num: Val, idom: Val, lh_pfacts: Val, exit_m: Val, cond_m: Val, carcdr_m: Val) -> Val {
    if rpo.is_none() {
        exit_m
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let bparams = xa_air_blk_params(blk);
        let insts = xa_air_blk_insts(blk);
        let in_edges = in_edges_m.get(b);
        let is_handler = al_or(
            xa_air_opt_h_has_handler_in_edge_p(in_edges),
            || xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")
        );
        let rpreds = if ((b == 0) || al_truthy(&(is_handler))) {
            None
        } else {
            xa_air_opt_h_rpreds(preds_m.get(b), rpo_num)
        };
        let all_done = (if rpreds.is_none() { None } else { xa_air_opt_h_all_done_p(rpreds, exit_m) });
        let in_fm = (if (b == 0) { xa_air_opt_h_seed_params(bparams, xa_air_opt_fmap_empty()) } else { (if al_truthy(&(is_handler)) { {
            let epf = xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None);
            let pfm = xa_air_opt_h_apply_edge_pfacts(bparams, epf, xa_air_opt_fmap_empty());
            xa_air_opt_h_seed_params(bparams, pfm)
        } } else { (if (pairp(rpreds) && tail(rpreds).is_none() && al_truthy(&(all_done))) { {
            let p = head(rpreds);
            let pfm = xa_air_opt_h_exit_field(exit_m, p, 0);
            let pfm1 = xa_air_opt_h_branch_edge_fact(al_vec_ref(blocks, p), bname, cond_m, carcdr_m, pfm);
            let epf = if bparams.is_none() {
                HashMap::new()
            } else {
                xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None)
            };
            let pfm2 = (if bparams.is_none() { pfm1 } else { xa_air_opt_h_apply_edge_pfacts(bparams, epf, pfm1) });
            if bparams.is_none() {
                pfm2
            } else {
                xa_air_opt_h_seed_params(bparams, pfm2)
            }
        } } else { (if (pairp(rpreds) && al_truthy(&(all_done))) { {
            let p0 = head(rpreds);
            let fm0 = xa_air_opt_h_exit_field(exit_m, p0, 0);
            let fm1 = xa_air_opt_h_inter_preds_fm(tail(rpreds), exit_m, fm0);
            let epf = if bparams.is_none() {
                HashMap::new()
            } else {
                xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None)
            };
            let fm2 = (if bparams.is_none() { fm1 } else { xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm1) });
            if bparams.is_none() {
                fm2
            } else {
                xa_air_opt_h_seed_params(bparams, fm2)
            }
        } } else { {
            let dh = xa_sb_get(b, idom);
            let dom = (if dh.is_none() { 0 } else { tail(dh) });
            let pfm = xa_air_opt_h_exit_field(exit_m, dom, 3);
            let fm1 = (if (!pfm.is_none()) { pfm } else { xa_air_opt_h_exit_field(exit_m, dom, 0) });
            let fm0 = (if fm1.is_none() { xa_air_opt_fmap_empty() } else { fm1 });
            let lpm = lh_pfacts.get(b);
            let epf = (if (!lpm.is_none()) { lpm } else { (if bparams.is_none() { HashMap::new() } else { xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None) }) });
            let fm2 = (if bparams.is_none() { fm0 } else { xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm0) });
            if bparams.is_none() {
                fm2
            } else {
                xa_air_opt_h_seed_params(bparams, fm2)
            }
        } }) }) }) });
        let sr = xa_air_opt_h_lh_scan_insts(insts, 0, insts.len(), in_fm, cond_m, carcdr_m, None, None);
        let efm = nth(0, sr);
        let ncond = nth(1, sr);
        let ncarcdr = nth(4, sr);
        let pre = (if al_truthy(&(nth(3, sr))) { nth(2, sr) } else { None });
        xa_air_opt_h_lh_scan_rpo(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, idom, lh_pfacts, map_put(exit_m, b, vec![efm, None, None, pre]), ncond, ncarcdr)
    }
}

/// Filters a block-param fact map down to verifier-valid IR facts for each parameter.
pub fn xa_air_opt_h_filter_pm_loop(bparams: Val, pm: Val, acc: Val) -> Val {
    if bparams.is_none() {
        acc
    } else {
        let nm = xa_air_v_param_name(head(bparams));
        let fl = pm.get(nm);
        let vfl = (if fl.is_none() { None } else { xa_air_opt_h_filter_ir_facts(fl, None) });
        xa_air_opt_h_filter_pm_loop(tail(bparams), pm, (if vfl.is_none() { acc } else { map_put(acc, nm, vfl) }))
    }
}

/// Updates candidate loop-header parameter fact maps from all incoming edges (forward + back-edges).
pub fn xa_air_opt_h_lh_update_all(lhs: Val, blocks: Val, in_edges_m: Val, exit_m: Val, prev_m: Val, out_m: Val, chg: Val) -> Val {
    if lhs.is_none() {
        cons(out_m, chg)
    } else {
        let b = head(lhs);
        let bparams = xa_air_blk_params(al_vec_ref(blocks, b));
        let epf0 = xa_air_opt_h_collect_in_param_facts(in_edges_m.get(b), bparams, exit_m, HashMap::new(), None);
        let epf = xa_air_opt_h_filter_pm_loop(bparams, epf0, HashMap::new());
        let prev = prev_m.get(b);
        let same = ((!prev.is_none()) && (epf == prev));
        xa_air_opt_h_lh_update_all(tail(lhs), blocks, in_edges_m, exit_m, prev_m, map_put(out_m, b, epf), (if al_truthy(&(chg)) { chg } else { (!al_truthy(&(same))) }))
    }
}

/// Bounded monotonically-shrinking fixpoint proving inductive loop-header block-parameter facts.
pub fn xa_air_opt_h_lh_fixpoint(lhs: Val, rpo: Val, blocks: Val, preds_m: Val, in_edges_m: Val, rpo_num: Val, idom: Val, cur_m: Val, rem: Val) -> Val {
    if (rem <= 0) {
        HashMap::new()
    } else {
        let exit_m = xa_air_opt_h_lh_scan_rpo(rpo, blocks, preds_m, in_edges_m, rpo_num, idom, cur_m, HashMap::new(), HashMap::new(), HashMap::new());
        let ur = xa_air_opt_h_lh_update_all(lhs, blocks, in_edges_m, exit_m, cur_m, HashMap::new(), None);
        if tail(ur).is_none() {
            head(ur)
        } else {
            xa_air_opt_h_lh_fixpoint(lhs, rpo, blocks, preds_m, in_edges_m, rpo_num, idom, head(ur), al_wrap((rem - 1)))
        }
    }
}

/// Checks whether any incoming CFG edge to a block is an exception-handler edge.
pub fn xa_air_opt_h_has_handler_in_edge_p(in_edges: Val) -> Val {
    if in_edges.is_none() {
        None
    } else if al_truthy(&(nth(2, head(in_edges)))) {
        true
    } else {
        xa_air_opt_h_has_handler_in_edge_p(tail(in_edges))
    }
}

/// Tests whether the edge from processed predecessor `p` into block `bname` can be taken: `live-m` maps a block whose
/// `br` condition this fact pass folded to its only live successor's name, and a block entered only over dead edges to
/// 'none (all its out-edges are dead).
pub fn xa_air_opt_h_edge_live_p(p: Val, live_m: Val, bname: Val) -> Val {
    let lv = live_m.get(p);
    (lv.is_none() || (stringp(lv) && (lv == bname)))
}

/// Keeps the predecessors in `ps` whose edge into block `bname` can still be taken (xa-air-opt-h-edge-live-p).
pub fn xa_air_opt_h_live_preds(ps: Val, live_m: Val, bname: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_live_preds(tail(ps), live_m, bname, if al_truthy(&(xa_air_opt_h_edge_live_p(head(ps), live_m, bname))) {
            cons(head(ps), acc)
        } else {
            acc
        })
    }
}

/// Keeps the incoming edges `(pred args handler-p)` of block `bname` that can still be taken.
pub fn xa_air_opt_h_live_in_edges(eds: Val, live_m: Val, bname: Val, acc: Val) -> Val {
    if eds.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_live_in_edges(tail(eds), live_m, bname, if al_truthy(&(xa_air_opt_h_edge_live_p(head(head(eds)), live_m, bname))) {
            cons(head(eds), acc)
        } else {
            acc
        })
    }
}

/// Name of the only successor a two-way `br` can take once the fact pass folded its condition (('k truth) in
/// cond-m), or nil while both edges stay live.
pub fn xa_air_opt_h_decided_succ(term: Val, cond_m: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
        let targs = xa_air_term_args(term);
        let c_op = nth(0, targs);
        let t_ref = nth(1, targs);
        let f_ref = nth(2, targs);
        if (al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
            al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) &&
            (!(xa_air_v_op_arg1(t_ref) == xa_air_v_op_arg1(f_ref)))) {
            let ci = cond_m.get(xa_air_v_op_arg1(c_op));
            if (!(pairp(ci) && al_eq(head(ci), sym("k")))) {
                None
            } else if al_truthy(&(nth(1, ci))) {
                xa_air_v_op_arg1(t_ref)
            } else {
                xa_air_v_op_arg1(f_ref)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Drives AIR-H forward fact propagation in RPO order, joining predecessors, isolating catch handlers,
/// and falling back to pre-catch immediate-dominator facts at loop headers. Value, parameter and fixnum facts join
/// only predecessors whose edge is live (`live-m`), so a cascade of joins left with one live edge folds in one walk;
/// reusable check results still intersect every CFG predecessor, as they must dominate until cfold drops dead edges.
/// A single snapshot per block contains exit facts, checks, integer metadata and the optional pre-catch state.
// local
fn xa_air_opt_h_facts_rpo_loop(rpo: Val, blocks: Vec<Val>, preds_m: Val, in_edges_m: Val, rpo_num: Val, idom: Val, lh_pfacts: Val, exit_m: Val, cond_m: Val, carcdr_m: Val, subst: Val, blks_m: Val, live_m: Val) -> Val {
    if rpo.is_none() {
        vec![subst, blks_m]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bname = (if pairp(bb) { head(bb) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bparams0 = (if pairp(bc) { head(bc) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term0 = (if pairp(be) { head(be) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let battrs = (if pairp(bf) { head(bf) } else { None });
        let lpm = (if lh_pfacts.is_none() { None } else { lh_pfacts.get(b) });
        let ap = if (lpm.is_none() || bparams0.is_none()) {
            cons(bparams0, None)
        } else {
            xa_air_opt_h_attach_param_facts(bparams0, lpm, None, None)
        };
        let bparams = head(ap);
        let pchg = tail(ap);
        let in_edges0 = in_edges_m.get(b);
        let is_handler = al_or(
            xa_air_opt_h_has_handler_in_edge_p(in_edges0),
            || xa_air_opt_tags_has_p(battrs, "handler")
        );
        let rpreds = if ((b == 0) || al_truthy(&(is_handler))) {
            None
        } else {
            xa_air_opt_h_rpreds(preds_m.get(b), rpo_num)
        };
        let all_done = (if rpreds.is_none() { None } else { xa_air_opt_h_all_done_p(rpreds, exit_m) });
        let lpreds = if (al_truthy(&(all_done)) && (live_m.len() > 0)) {
            xa_air_opt_h_live_preds(rpreds, live_m, bname, None)
        } else {
            rpreds
        };
        let dead_p = (if al_truthy(&(all_done)) { lpreds.is_none() } else { None });
        let fpreds = (if (al_truthy(&(dead_p)) || al_eq(lpreds, rpreds)) { rpreds } else { (if (xa_list_len(lpreds) == xa_list_len(rpreds)) { rpreds } else { lpreds }) });
        let in_edges = if al_eq(fpreds, rpreds) {
            in_edges0
        } else {
            xa_air_opt_h_live_in_edges(in_edges0, live_m, bname, None)
        };
        let in_meta = (if ((b == 0) || al_truthy(&(is_handler))) { cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty()) } else { (if (pairp(fpreds) && tail(fpreds).is_none() && al_truthy(&(all_done))) { {
            let pm = xa_air_opt_h_exit_field(exit_m, head(fpreds), 2);
            if pm.is_none() {
                cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
            } else {
                pm
            }
        } } else { (if (pairp(fpreds) && al_truthy(&(all_done))) { {
            let pm0 = xa_air_opt_h_exit_field(exit_m, head(fpreds), 2);
            if pm0.is_none() {
                cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
            } else {
                xa_air_opt_h_inter_preds_meta(tail(fpreds), exit_m, pm0)
            }
        } } else { cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty()) }) }) });
        let in_res = (if (b == 0) { cons(xa_air_opt_h_seed_params(bparams, xa_air_opt_fmap_empty()), xa_air_opt_fmap_empty()) } else { (if al_truthy(&(is_handler)) { {
            let epf = xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None);
            let pfm = xa_air_opt_h_apply_edge_pfacts(bparams, epf, xa_air_opt_fmap_empty());
            cons(xa_air_opt_h_seed_params(bparams, pfm), xa_air_opt_fmap_empty())
        } } else { (if (pairp(fpreds) && tail(fpreds).is_none() && al_truthy(&(all_done))) { {
            let p = head(fpreds);
            let pfm = xa_air_opt_h_exit_field(exit_m, p, 0);
            let pchk = if tail(rpreds).is_none() {
                xa_air_opt_h_exit_field(exit_m, p, 1)
            } else {
                xa_air_opt_h_inter_preds_chk(tail(rpreds), exit_m, xa_air_opt_h_exit_field(exit_m, head(rpreds), 1))
            };
            let pfm1 = xa_air_opt_h_branch_edge_fact(al_vec_ref(blocks, p), bname, cond_m, carcdr_m, pfm);
            let epf = if bparams.is_none() {
                HashMap::new()
            } else {
                xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None)
            };
            let pfm2 = (if bparams.is_none() { pfm1 } else { xa_air_opt_h_apply_edge_pfacts(bparams, epf, pfm1) });
            cons((if bparams.is_none() { pfm2 } else { xa_air_opt_h_seed_params(bparams, pfm2) }), pchk)
        } } else { (if (pairp(fpreds) && al_truthy(&(all_done))) { {
            let p0 = head(fpreds);
            let fm0 = xa_air_opt_h_exit_field(exit_m, p0, 0);
            let fm1 = xa_air_opt_h_inter_preds_fm(tail(fpreds), exit_m, fm0);
            let ck1 = xa_air_opt_h_inter_preds_chk(tail(rpreds), exit_m, xa_air_opt_h_exit_field(exit_m, head(rpreds), 1));
            let epf = if bparams.is_none() {
                HashMap::new()
            } else {
                xa_air_opt_h_collect_in_param_facts(in_edges, bparams, exit_m, HashMap::new(), None)
            };
            let fm2 = (if bparams.is_none() { fm1 } else { xa_air_opt_h_apply_edge_pfacts(bparams, epf, fm1) });
            cons((if bparams.is_none() { fm2 } else { xa_air_opt_h_seed_params(bparams, fm2) }), ck1)
        } } else { {
            let dh = xa_sb_get(b, idom);
            let dom = (if dh.is_none() { 0 } else { tail(dh) });
            let snapshot = exit_m.get(dom);
            let fm1 = (if snapshot.is_none() { None } else { al_or(snapshot[3], || snapshot[0]) });
            let ck1 = (if snapshot.is_none() { None } else { al_or(snapshot[4], || snapshot[1]) });
            let fm0 = (if fm1.is_none() { xa_air_opt_fmap_empty() } else { fm1 });
            let ck0 = (if ck1.is_none() { xa_air_opt_fmap_empty() } else { ck1 });
            cons((if bparams.is_none() { fm0 } else { xa_air_opt_h_seed_params(bparams, fm0) }), ck0)
        } }) }) }) });
        let ir = xa_air_opt_h_facts_insts(insts, 0, insts.len(), head(in_res), tail(in_res), cond_m, carcdr_m, head(in_meta), tail(in_meta), subst, None, None, None, None, None);
        let ninsts = head(ir);
        let ir1 = tail(ir);
        let efm = head(ir1);
        let ir2 = tail(ir1);
        let echk = head(ir2);
        let ir3 = tail(ir2);
        let ncond = head(ir3);
        let ir4 = tail(ir3);
        let ecint = head(ir4);
        let ir5 = tail(ir4);
        let eshr1 = head(ir5);
        let ir6 = tail(ir5);
        let nsubst = head(ir6);
        let ir7 = tail(ir6);
        let ichg = head(ir7);
        let ir8 = tail(ir7);
        let ir9 = tail(ir8);
        let ir10 = tail(ir9);
        let has_ce = head(ir10);
        let ncarcdr = head(tail(ir10));
        let nterm = xa_air_opt_subst_term(term0, nsubst);
        let bchg = if al_truthy(&(pchg)) {
            pchg
        } else {
            (if al_truthy(&(ichg)) { ichg } else { (!(al_eq(nterm, term0))) })
        };
        let nblks_m = if al_truthy(&(bchg)) {
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, ninsts, nterm, battrs))
        } else {
            blks_m
        };
        let nlive = if al_truthy(&(dead_p)) {
            map_put(live_m, b, sym("none"))
        } else {
            {
                let ls = xa_air_opt_h_decided_succ(nterm, ncond);
                if ls.is_none() {
                    live_m
                } else {
                    map_put(live_m, b, ls)
                }
            }
        };
        xa_air_opt_h_facts_rpo_loop(tail(rpo), blocks, preds_m, in_edges_m, rpo_num, idom, lh_pfacts, map_put(exit_m, b, vec![
            efm,
            echk,
            cons(ecint, eshr1),
            (if al_truthy(&(has_ce)) { head(ir8) } else { None }),
            (if al_truthy(&(has_ce)) { head(ir9) } else { None })
        ]), ncond, ncarcdr, nsubst, nblks_m, nlive)
    }
}

/// Overlays a sparse map of modified blocks onto the original block vector to build the updated vector.
pub fn xa_air_opt_h_merge_blks(blocks: Val, b: Val, nb: Val, blks_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let nb1 = blks_m.get(b);
        xa_air_opt_h_merge_blks(blocks, al_wrap((b + 1)), nb, blks_m, cons((if nb1.is_none() { al_vec_ref(blocks, b) } else { nb1 }), acc))
    }
}

/// Builds succs, preds, and in-edges for AIR-H facts, skipping instruction scans when no handler block exists.
pub fn xa_air_opt_h_cfg_loop(blocks: Val, b: Val, nb: Val, blkidx: Val, has_hnd: Val, succs_m: Val, preds_m: Val, in_edges_m: Val) -> Val {
    if (b >= nb) {
        vec![succs_m, preds_m, in_edges_m]
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let tedges = if term.is_none() {
            None
        } else {
            xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None)
        };
        let alledges = if al_truthy(&(has_hnd)) {
            {
                let insts = xa_air_blk_insts(blk);
                let cres = xa_air_v_catch_edges_insts(insts, 0, insts.len(), blkidx, None, HashMap::new());
                xa_append_fast(tedges, head(cres))
            }
        } else {
            tedges
        };
        let succs = xa_air_v_edges_to_succs(alledges, None);
        xa_air_opt_h_cfg_loop(blocks, al_wrap((b + 1)), nb, blkidx, has_hnd, map_put(succs_m, b, succs), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, alledges, in_edges_m))
    }
}

/// Checks in O(B) whether any reachable block has a backedge (predecessor with RPO rank >= block's rank).
pub fn xa_air_opt_h_any_backedge_p(rpo: Val, preds_m: Val, rpo_num: Val) -> Val {
    if rpo.is_none() {
        None
    } else {
        let b = head(rpo);
        if al_truthy(&(xa_air_opt_h_has_backedge_p(preds_m.get(b), xa_air_opt_rn_get(rpo_num, b), rpo_num))) {
            true
        } else {
            xa_air_opt_h_any_backedge_p(tail(rpo), preds_m, rpo_num)
        }
    }
}

/// Single-block AIR-H needs intra-block facts and substitutions but no predecessor or exit-state tables.
// local
fn xa_air_opt_h_facts_one(blocks: Val) -> Val {
    let blk = blocks[0];
    let params = xa_air_blk_params(blk);
    let insts = xa_air_blk_insts(blk);
    let term = xa_air_blk_term(blk);
    let rr = cons(vec![0], map_put(HashMap::new(), 0, 0));
    let ir = xa_air_opt_h_facts_insts(insts, 0, insts.len(), xa_air_opt_h_seed_params(params, xa_air_opt_fmap_empty()), xa_air_opt_fmap_empty(), HashMap::new(), HashMap::new(), xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty(), HashMap::new(), None, None, None, None, None);
    let nt = xa_air_opt_subst_term(term, nth(6, ir));
    if (al_truthy(&(nth(7, ir))) || (!(al_eq(term, nt)))) {
        vec![
            vec![xa_air_mk_blk(0, xa_air_blk_name(blk), params, head(ir), nt, xa_air_blk_attrs(blk))],
            true,
            rr
        ]
    } else {
        vec![blocks, None, rr]
    }
}

/// Executes AIR-H fact propagation and guard elimination over a block vector and applies deferred substs.
/// Builds CFG without scanning instructions when no handler exists and skips idom computation on acyclic CFGs.
pub fn xa_air_opt_h_facts_with_rpo(blocks: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        vec![blocks, None, None]
    } else if (nb == 1) {
        xa_air_opt_h_facts_one(blocks)
    } else {
        xa_air_opt_h_facts_multi(blocks, blkidx, nb)
    }
}

/// Propagate facts where multiple blocks can contribute incoming facts or exceptional edges.
// local
fn xa_air_opt_h_facts_multi(blocks: Val, blkidx: Val, nb: i64) -> Val {
    let has_hnd = xa_air_opt_has_handler_p(blocks, 0, nb);
    let hcfg = xa_air_opt_h_cfg_loop(blocks, 0, nb, blkidx, has_hnd, HashMap::new(), HashMap::new(), HashMap::new());
    let rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, nth(0, hcfg));
    let rpo_num = xa_air_opt_rpo_rank(rpo, nb);
    let rpo_pair = cons(rpo, rpo_num);
    let preds_m = nth(1, hcfg);
    let in_edges_m = nth(2, hcfg);
    let has_loop = xa_air_opt_h_any_backedge_p(rpo, preds_m, rpo_num);
    let idom = if al_truthy(&(has_loop)) {
        xa_air_v_compute_idom_loop(
            rpo,
            preds_m,
            map_put(HashMap::new(), 0, 0),
            xa_air_opt_rn_map(rpo, rpo_num)
        )
    } else {
        HashMap::new()
    };
    let lhs = if al_truthy(&(has_loop)) {
        xa_air_opt_h_find_lh_bparams(rpo, blocks, preds_m, in_edges_m, rpo_num, None)
    } else {
        None
    };
    let lh_pfacts = if lhs.is_none() {
        None
    } else {
        xa_air_opt_h_lh_fixpoint(lhs, rpo, blocks, preds_m, in_edges_m, rpo_num, idom, HashMap::new(), 3)
    };
    let all_vis = (xa_air_opt_rn_count(rpo_num) == nb);
    let res = xa_air_opt_h_facts_rpo_loop(rpo, blocks, preds_m, in_edges_m, (if al_truthy(&(all_vis)) { None } else { rpo_num }), idom, lh_pfacts, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let subst = nth(0, res);
    let blks_m = nth(1, res);
    let changed = (blks_m.len() > 0);
    let has_subst = (subst.len() > 0);
    if (al_truthy(&(changed)) || al_truthy(&(has_subst))) {
        let next = if al_truthy(&(changed)) {
            xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
        } else {
            blocks
        };
        vec![
            if ((!al_truthy(&(has_subst))) || al_truthy(&(all_vis))) {
                next
            } else {
                xa_air_opt_apply_subst_blks(next, 0, nb, subst, None)
            },
            true,
            rpo_pair
        ]
    } else {
        vec![blocks, None, rpo_pair]
    }
}

/// Runs AIR-H fact propagation over raw block arrays and returns `(blocks . changed-p)`.
pub fn xa_air_opt_h_facts_core(blocks: Val, blkidx: Val) -> Val {
    let r = xa_air_opt_h_facts_with_rpo(blocks, blkidx);
    cons(nth(0, r), nth(1, r))
}

/// Standalone AIR-H fact-propagation and redundant-check elimination pass on a function.
pub fn xa_air_opt_h_facts(fn_: Val) -> Val {
    let r = xa_air_opt_h_facts_core(xa_air_fn_blocks(fn_), xa_air_fn_blkidx(fn_));
    if tail(r).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(r))
    }
}

/// H-level Constant Folding & Branch Simplification
/// Resolves an AIR-H operand to a tagged constant (nil, case-folded sym, or 61-bit fix) from immediates or cval-m.
pub fn xa_air_opt_h_resolve_cval(opnd: Val, cval_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-nil")) {
            cons(None, None)
        } else if al_eq(tag, sym("imm-t")) {
            cons(sym("sym"), "t")
        } else if al_eq(tag, sym("imm-sym")) {
            cons(sym("sym"), string_downcase((nth(1, opnd)).to_string()))
        } else if al_eq(tag, sym("imm-i")) {
            let n = nth(1, opnd);
            if al_truthy(&(xa_air_l_fixnum_fits(n))) {
                cons(sym("fix"), n)
            } else {
                None
            }
        } else if al_eq(tag, sym("var")) {
            cval_m.get(nth(1, opnd))
        } else if al_eq(tag, sym("imm-data")) {
            let literals = cval_m.get(sym("literal-vecs"));
            let v = (if literals.is_none() { None } else { literals.get((nth(1, opnd)).to_string()) });
            if v.is_none() {
                None
            } else {
                cons(sym("vec"), v)
            }
        } else {
            None
        }
    }
}

/// Evaluates h.eq statically for identical SSA vars or resolved constants (folding t with sym t, case-insensitive).
pub fn xa_air_opt_h_eval_eq(a_op: Val, b_op: Val, cval_m: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(a_op), sym("var")) &&
        al_eq(xa_air_v_op_tag(b_op), sym("var")) &&
        (xa_air_v_op_arg1(a_op) == xa_air_v_op_arg1(b_op))) {
        cons(true, true)
    } else {
        let ca = xa_air_opt_h_resolve_cval(a_op, cval_m);
        let cb = xa_air_opt_h_resolve_cval(b_op, cval_m);
        if (ca.is_none() || cb.is_none()) {
            None
        } else {
            let ta = head(ca);
            let tb = head(cb);
            if (!(al_eq(ta, tb))) {
                cons(true, None)
            } else if (al_eq(ta, None) || al_eq(ta, true)) {
                cons(true, true)
            } else if al_eq(ta, sym("sym")) {
                cons(true, (tail(ca) == tail(cb)))
            } else if al_eq(ta, sym("fix")) {
                cons(true, (tail(ca) == tail(cb)))
            } else {
                None
            }
        }
    }
}

/// Constant-folds wrapping fixnum binary ops (h.fx.*), leaving division or modulo by zero unfolded.
pub fn xa_air_opt_h_eval_fx_bin(opstr: Val, a: Val, b: Val) -> Val {
    if (opstr == "h.fx.add") {
        cons(true, al_wrap((a + b)))
    } else if (opstr == "h.fx.sub") {
        cons(true, al_wrap((a - b)))
    } else if (opstr == "h.fx.mul") {
        cons(true, al_wrap((a * b)))
    } else if (opstr == "h.fx.and") {
        cons(true, (a & b))
    } else if (opstr == "h.fx.or") {
        cons(true, (a | b))
    } else if (opstr == "h.fx.xor") {
        cons(true, (a ^ b))
    } else if (opstr == "h.fx.shl") {
        cons(true, al_wrap((a << (b & 63))))
    } else if (opstr == "h.fx.shr") {
        cons(true, (a >> (b & 63)))
    } else if ((opstr == "h.fx.div") && (!(b == 0))) {
        cons(true, al_wrap(al_div(a, b)))
    } else if ((opstr == "h.fx.mod") && (!(b == 0))) {
        cons(true, al_mod(a, b))
    } else {
        None
    }
}

/// Constant-folds fixnum and generic numeric comparisons on two known fixnums.
pub fn xa_air_opt_h_eval_fx_cmp(opstr: Val, a: Val, b: Val) -> Val {
    if ((opstr == "h.fx.eq") || (opstr == "h.num.eq")) {
        cons(true, (a == b))
    } else if ((opstr == "h.fx.lt") || (opstr == "h.lt")) {
        cons(true, (a < b))
    } else if ((opstr == "h.fx.le") || (opstr == "h.le")) {
        cons(true, (a <= b))
    } else if ((opstr == "h.fx.gt") || (opstr == "h.gt")) {
        cons(true, (a > b))
    } else if ((opstr == "h.fx.ge") || (opstr == "h.ge")) {
        cons(true, (a >= b))
    } else {
        None
    }
}

/// Constant-folds generic h.add/h.sub/h.mul on two fixnums only when the exact result fits in 61 bits
/// so BigInt-promoting arithmetic is never mis-folded.
pub fn xa_air_opt_h_eval_gen_arith(opstr: Val, a: Val, b: Val) -> Val {
    let r = (if (opstr == "h.add") { (a + b) } else { (if (opstr == "h.sub") { (a - b) } else { (if (opstr == "h.mul") { (a * b) } else { None }) }) });
    if (numberp(r) && al_truthy(&(xa_air_l_fixnum_fits(r)))) {
        cons(true, r)
    } else {
        None
    }
}

/// Evaluates safe scalar projections of a boxed static vector, preserving errors on other operands.
pub fn xa_air_opt_h_cfold_vec_read(op: Val, args: Val, cval_m: Val) -> Val {
    let a = xa_air_opt_h_resolve_cval(head(args), cval_m);
    if (!(al_eq(head(a), sym("vec")))) {
        None
    } else {
        let v = tail(a);
        let n = v.len();
        if (op == "h.vec.len") {
            cons(sym("fix"), n)
        } else {
            let idx = xa_air_opt_h_resolve_cval(nth(1, args), cval_m);
            let i = tail(idx);
            if (al_eq(head(idx), sym("fix")) && (i >= 0) && (i < n)) {
                let e = al_vec_ref(v, i);
                if (numberp(e) && (!f64p(e)) && al_truthy(&(xa_air_l_fixnum_fits(e)))) {
                    cons(sym("fix"), e)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Intra-block AIR-H constant folding for immutable vector reads, predicates, and scalar arithmetic.
pub fn xa_air_opt_h_cfold_insts(insts: Val, i: Val, n: Val, cval_m: Val, cb1_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), cval_m, cb1_m, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts = (if pairp(ia) { head(ia) } else { None });
        let ib = (if pairp(ia) { tail(ia) } else { None });
        let op = (if pairp(ib) { head(ib) } else { None });
        let ic = (if pairp(ib) { tail(ib) } else { None });
        let args = (if pairp(ic) { head(ic) } else { None });
        let id = (if pairp(ic) { tail(ic) } else { None });
        let facts = (if pairp(id) { head(id) } else { None });
        let ie = (if pairp(id) { tail(id) } else { None });
        let src = (if pairp(ie) { head(ie) } else { None });
        let ig = (if pairp(ie) { tail(ie) } else { None });
        let attrs = (if pairp(ig) { head(ig) } else { None });
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        if ((opstr == "h.const") && stringp(d0) && pairp(args)) {
            let cv = xa_air_opt_h_resolve_cval(nth(0, args), cval_m);
            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, (if cv.is_none() { cval_m } else { map_put(cval_m, d0, cv) }), cb1_m, cons(ins, acc), chg)
        } else if ((opstr == "h.refine") && stringp(d0) && pairp(args)) {
            let cv = xa_air_opt_h_resolve_cval(head(args), cval_m);
            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, (if al_eq(head(cv), sym("vec")) { map_put(cval_m, d0, cv) } else { cval_m }), cb1_m, cons(ins, acc), chg)
        } else if (stringp(d0) && pairp(args) && ((opstr == "h.vec.len") || (opstr == "h.vec.ref"))) {
            let cv = xa_air_opt_h_cfold_vec_read(opstr, args, cval_m);
            if cv.is_none() {
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            } else {
                let ni = xa_air_mk_inst(dsts, "h.const", vec![vec![sym("imm-i"), tail(cv)]], vec!["fix"], src, None);
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, map_put(cval_m, d0, cv), cb1_m, cons(ni, acc), true)
            }
        } else if ((opstr == "h.is") &&
            stringp(d0) &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind")) &&
            (xa_air_v_op_arg1(head(args)) == "vec") &&
            al_eq(head(xa_air_opt_h_resolve_cval(nth(1, args), cval_m)), sym("vec"))) {
            let ni = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, true);
            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, sym("true")), cons(ni, acc), true)
        } else if ((opstr == "h.null?") && stringp(d0) && pairp(args)) {
            let ca = xa_air_opt_h_resolve_cval(nth(0, args), cval_m);
            if ca.is_none() {
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            } else {
                let truth = al_eq(head(ca), None);
                let nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth);
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (if al_truthy(&(truth)) { sym("true") } else { sym("false") })), cons(nins, acc), true)
            }
        } else if (((opstr == "h.eq") || (opstr == "h.ne")) && stringp(d0) && pairp(args) && pairp(tail(args))) {
            let er = xa_air_opt_h_eval_eq(nth(0, args), nth(1, args), cval_m);
            if er.is_none() {
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            } else {
                let truth = (if (opstr == "h.eq") { tail(er) } else { (!al_truthy(&(tail(er)))) });
                let nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth);
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (if al_truthy(&(truth)) { sym("true") } else { sym("false") })), cons(nins, acc), true)
            }
        } else if (stringp(d0) && pairp(args) && pairp(tail(args))) {
            let ca = xa_air_opt_h_resolve_cval(nth(0, args), cval_m);
            if ((!ca.is_none()) && al_eq(head(ca), sym("fix"))) {
                let cb = xa_air_opt_h_resolve_cval(nth(1, args), cval_m);
                if ((!cb.is_none()) && al_eq(head(cb), sym("fix"))) {
                    let av = tail(ca);
                    let bv = tail(cb);
                    let fxr = xa_air_opt_h_eval_fx_bin(opstr, av, bv);
                    let gar = (if fxr.is_none() { xa_air_opt_h_eval_gen_arith(opstr, av, bv) } else { fxr });
                    if (!gar.is_none()) {
                        let rv = xa_air_opt_fx_wrap(tail(gar));
                        let nf = xa_air_opt_facts_add(xa_air_opt_facts_del_unique(facts), "fix");
                        let nins = xa_air_mk_inst(dsts, "h.const", vec![vec![sym("imm-i"), rv]], nf, src, attrs);
                        xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, map_put(cval_m, d0, cons(sym("fix"), rv)), cb1_m, cons(nins, acc), true)
                    } else {
                        let cmpr = xa_air_opt_h_eval_fx_cmp(opstr, av, bv);
                        if cmpr.is_none() {
                            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
                        } else {
                            let truth = tail(cmpr);
                            let nins = xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth);
                            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, map_put(cb1_m, d0, (if al_truthy(&(truth)) { sym("true") } else { sym("false") })), cons(nins, acc), true)
                        }
                    }
                } else {
                    xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
                }
            } else {
                xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
            }
        } else {
            xa_air_opt_h_cfold_insts(insts, al_wrap((i + 1)), n, cval_m, cb1_m, cons(ins, acc), chg)
        }
    }
}

/// Strips "unique" and "young" ownership facts when folding a defining instruction into a constant.
pub fn xa_air_opt_facts_del_unique(facts: Val) -> Val {
    xa_air_opt_attrs_del_loop(xa_air_opt_attrs_del_loop(facts, "unique", None), "young", None)
}

/// Rewrites a conditional br terminator into an unconditional jump when its b1 condition is statically known.
pub fn xa_air_opt_cfold_term(term: Val, cb1_m: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
        let args = xa_air_term_args(term);
        let c_op = nth(0, args);
        if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
            let cv = cb1_m.get(xa_air_v_op_arg1(c_op));
            if cv.is_none() {
                term
            } else {
                let tgt = (if al_eq(cv, sym("true")) { nth(1, args) } else { nth(2, args) });
                xa_air_mk_term("jump", vec![tgt], xa_air_term_src(term), xa_air_term_attrs(term))
            }
        } else {
            term
        }
    } else {
        term
    }
}

/// Runs AIR-H constant folding and branch simplification across blocks in RPO order.
pub fn xa_air_opt_h_cfold_rpo_loop(rpo: Val, blocks: Val, cval_m: Val, cb1_m: Val, blks_m: Val) -> Val {
    if rpo.is_none() {
        blks_m
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_opt_h_cfold_insts(insts, 0, insts.len(), cval_m, cb1_m, None, None);
        let ncval = nth(1, ir);
        let ncb1 = nth(2, ir);
        let ichg = nth(3, ir);
        let term0 = xa_air_blk_term(blk);
        let nterm = xa_air_opt_cfold_term(term0, ncb1);
        let bchg = (if al_truthy(&(ichg)) { ichg } else { (!(al_eq(nterm, term0))) });
        let nblks_m = if al_truthy(&(bchg)) {
            map_put(blks_m, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nterm,
                xa_air_blk_attrs(blk)
            ))
        } else {
            blks_m
        };
        xa_air_opt_h_cfold_rpo_loop(tail(rpo), blocks, ncval, ncb1, nblks_m)
    }
}

/// Executes AIR-H constant folding and branch simplification on a block vector and merges modified blocks.
pub fn xa_air_opt_h_cfold_with_rpo(blocks: Val, blkidx: Val, rpo_opt: Val, literals: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        cons(blocks, None)
    } else {
        let rpo = (if (nb == 1) { vec![0] } else { (if (!rpo_opt.is_none()) { rpo_opt } else { head(xa_air_opt_blks_rpo(blocks, blkidx)) }) });
        let cvals = if literals.is_none() {
            HashMap::new()
        } else {
            map_put(HashMap::new(), sym("literal-vecs"), literals)
        };
        let blks_m = xa_air_opt_h_cfold_rpo_loop(rpo, blocks, cvals, HashMap::new(), HashMap::new());
        if (blks_m.len() == 0) {
            cons(blocks, None)
        } else {
            cons(xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None), true)
        }
    }
}

/// Runs AIR-H constant folding and branch simplification without a cached RPO, returning `(blocks . changed-p)`.
pub fn xa_air_opt_h_cfold_core(blocks: Val, blkidx: Val) -> Val {
    xa_air_opt_h_cfold_with_rpo(blocks, blkidx, None, None)
}

/// Standalone AIR-H constant-folding and branch-simplification pass on a function.
pub fn xa_air_opt_h_cfold(fn_: Val) -> Val {
    let r = xa_air_opt_h_cfold_core(xa_air_fn_blocks(fn_), xa_air_fn_blkidx(fn_));
    if tail(r).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(r))
    }
}

/// Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
pub fn xa_air_opt_dce_rpo_loop_u(blocks: Val, rev_rpo: Val, uses_m: Val, rem_iters: Val, any_changed: Val) -> Val {
    if (rem_iters <= 0) {
        cons(blocks, any_changed)
    } else {
        let nb = blocks.len();
        let res = xa_air_opt_dce_rev_rpo_blks(rev_rpo, blocks, uses_m, HashMap::new(), None);
        let blks_m = nth(0, res);
        let uses1 = nth(1, res);
        let chg = nth(2, res);
        if chg.is_none() {
            cons(blocks, any_changed)
        } else {
            let nblocks = xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None);
            if ((nb <= 1) || (rem_iters <= 1)) {
                cons(nblocks, true)
            } else {
                xa_air_opt_dce_rpo_loop_u(nblocks, rev_rpo, uses1, al_wrap((rem_iters - 1)), true)
            }
        }
    }
}

/// Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
pub fn xa_air_opt_dce_rpo_loop(blocks: Val, rev_rpo: Val, rem_iters: Val, any_changed: Val) -> Val {
    if (rem_iters <= 0) {
        cons(blocks, any_changed)
    } else {
        let uses_m = xa_air_opt_count_uses_blks(blocks, 0, blocks.len(), HashMap::new());
        xa_air_opt_dce_rpo_loop_u(blocks, rev_rpo, uses_m, rem_iters, any_changed)
    }
}

/// Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
/// with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
pub fn xa_air_opt_dce_with_rpo(blocks: Val, blkidx: Val, rpo_opt: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        cons(blocks, None)
    } else {
        let rev_rpo = (if (nb == 1) { vec![0] } else { (if (!rpo_opt.is_none()) { reverse(rpo_opt) } else { reverse(head(xa_air_opt_blks_rpo(blocks, blkidx))) }) });
        let dr = xa_air_opt_dce_rpo_loop(blocks, rev_rpo, 1, None);
        if tail(dr).is_none() {
            cons(blocks, None)
        } else {
            cons(head(dr), true)
        }
    }
}

/// Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
// local
// !unique: live: !map, -> !map
fn xa_air_opt_dce_live_ops(wl: Val, live: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if wl.is_none() {
        live
    } else {
        let op = head(wl);
        let rem = tail(wl);
        if (!pairp(op)) {
            xa_air_opt_dce_live_ops(rem, live)
        } else {
            let tag = head(op);
            if al_eq(tag, sym("var")) {
                xa_air_opt_dce_live_ops(rem, map_put(live, head(tail(op)), 1))
            } else if al_eq(tag, sym("blk-ref")) {
                let args = nth(2, op);
                xa_air_opt_dce_live_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), live)
            } else if al_eq(tag, sym("sw-arm")) {
                let bref = nth(2, op);
                if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                    let args = nth(2, bref);
                    xa_air_opt_dce_live_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), live)
                } else {
                    xa_air_opt_dce_live_ops(rem, live)
                }
            } else {
                xa_air_opt_dce_live_ops(rem, live)
            }
        }
    }
}

/// Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
/// In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
// local
// !unique: live: !map
fn xa_air_opt_dce_live_sweep(blocks: Val, todo: Val, live: HashMap<Val, Val>, edits: Val, b: Val, insts: Val, i: Val, acc: Val, changed: Val, dst_tail: Val) -> Val {
    if (i >= 0) {
        let ins = al_vec_ref(insts, i);
        let first = al_eq(dst_tail, sym("start"));
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts = (if al_truthy(&(first)) { (if pairp(ia) { head(ia) } else { None }) } else { dst_tail });
        let unused = (pairp(dsts) && (!live.contains_key(head(head(dsts)))));
        if (al_truthy(&(unused)) && pairp(tail(dsts))) {
            xa_air_opt_dce_live_sweep(blocks, todo, live, edits, b, insts, i, acc, changed, tail(dsts))
        } else if (al_truthy(&(unused)) && al_truthy(&(xa_air_opt_dce_dead_effects_p(ins, first)))) {
            xa_air_opt_dce_live_sweep(blocks, todo, live, edits, b, insts, al_wrap((i - 1)), if al_truthy(&(changed)) {
                acc
            } else {
                xa_air_opt_dce_copy_suffix(insts, al_wrap((i + 1)), al_wrap((insts.len() - 1)), None)
            }, true, sym("start"))
        } else {
            let ib = (if pairp(ia) { tail(ia) } else { None });
            let ic = (if pairp(ib) { tail(ib) } else { None });
            xa_air_opt_dce_live_sweep(blocks, todo, xa_air_opt_dce_live_ops((if pairp(ic) { head(ic) } else { None }), live), edits, b, insts, al_wrap((i - 1)), (if al_truthy(&(changed)) { cons(ins, acc) } else { None }), changed, sym("start"))
        }
    } else {
        let next_edits = if al_truthy(&(changed)) {
            {
                let blk = al_vec_ref(blocks, b);
                let ba = (if pairp(blk) { tail(blk) } else { None });
                let bb = (if pairp(ba) { tail(ba) } else { None });
                let bc = (if pairp(bb) { tail(bb) } else { None });
                let bd = (if pairp(bc) { tail(bc) } else { None });
                let be = (if pairp(bd) { tail(bd) } else { None });
                let bf = (if pairp(be) { tail(be) } else { None });
                map_put(edits, b, xa_air_mk_blk(
                    (if pairp(ba) { head(ba) } else { None }),
                    (if pairp(bb) { head(bb) } else { None }),
                    (if pairp(bc) { head(bc) } else { None }),
                    xa_air_list_to_vec(acc),
                    (if pairp(be) { head(be) } else { None }),
                    (if pairp(bf) { head(bf) } else { None })
                ))
            }
        } else {
            edits
        };
        if todo.is_none() {
            if (next_edits.len() == 0) {
                cons(blocks, None)
            } else {
                cons(xa_air_opt_h_merge_blks(blocks, 0, blocks.len(), next_edits, None), true)
            }
        } else {
            let next_b = head(todo);
            let blk = al_vec_ref(blocks, next_b);
            let ba = (if pairp(blk) { tail(blk) } else { None });
            let bb = (if pairp(ba) { tail(ba) } else { None });
            let bc = (if pairp(bb) { tail(bb) } else { None });
            let bd = (if pairp(bc) { tail(bc) } else { None });
            let next_insts = (if pairp(bd) { head(bd) } else { None });
            let be = (if pairp(bd) { tail(bd) } else { None });
            let term = (if pairp(be) { head(be) } else { None });
            xa_air_opt_dce_live_sweep(blocks, tail(todo), (if term.is_none() { live } else { xa_air_opt_dce_live_ops(xa_air_term_args(term), live) }), next_edits, next_b, next_insts, al_wrap((next_insts.len() - 1)), None, None, sym("start"))
        }
    }
}

/// Start the reverse SSA sweep with no open block and a private mark set.
// local
fn xa_air_opt_dce_live_blks(rev_rpo: Val, blocks: Val) -> Val {
    xa_air_opt_dce_live_sweep(blocks, rev_rpo, HashMap::new(), HashMap::new(), -1, None, -1, None, None, sym("start"))
}

/// DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
// local
fn xa_air_opt_dce_after_prune(pr: Val, exceptional: Val) -> Val {
    let blocks = nth(0, pr);
    let nb = blocks.len();
    let rpo = nth(3, pr);
    if ((!al_truthy(&(exceptional))) && (nb == 1)) {
        xa_air_opt_dce_live_blks(vec![0], blocks)
    } else if ((!al_truthy(&(exceptional))) && pairp(rpo) && (xa_list_len(rpo) == nb)) {
        xa_air_opt_dce_live_blks(reverse(rpo), blocks)
    } else {
        xa_air_opt_dce_with_rpo(blocks, nth(1, pr), rpo)
    }
}

/// Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
pub fn xa_air_opt_dce_core(blocks: Val, blkidx: Val) -> Val {
    xa_air_opt_dce_with_rpo(blocks, blkidx, None)
}

/// Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
pub fn xa_air_opt_dce_fn(fn_: Val) -> Val {
    let dr = xa_air_opt_dce_core(xa_air_fn_blocks(fn_), xa_air_fn_blkidx(fn_));
    if tail(dr).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(dr))
    }
}

/// H-level DCE & unreachable block pruning
/// Prunes CFG-unreachable blocks and runs reverse-RPO effect-safe DCE on an AIR-H function.
pub fn xa_air_opt_h_dce(fn_: Val) -> Val {
    xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(fn_))
}

/// Bounded Leaf Inliner at AIR-H
/// Rejects AIR-H candidates with instrumentation, a special entry ABI, or dynamic return arity.
pub fn xa_air_opt_h_inline_fn_forbidden_attr_p(fn_: Val) -> Val {
    let attrs = xa_air_fn_attrs(fn_);
    al_or(
        xa_air_v_has_attr_p(attrs, "noinline"),
        || al_or(
            xa_air_v_has_attr_p(attrs, "entry"),
            || al_or(
                xa_air_v_has_attr_p(attrs, "noguard"),
                || al_or(
                    xa_air_v_has_attr_p(attrs, "prof-fid"),
                    || al_or(
                        xa_air_v_has_attr_p(attrs, "trace"),
                        || al_or(xa_air_v_has_attr_p(attrs, "noreturn"), || xa_air_v_has_attr_p(attrs, "var-results"))
                    )
                )
            )
        )
    )
}

/// Checks whether any destination SSA value carries the "unique" FBIP ownership fact (blocking inlining).
pub fn xa_air_opt_h_inline_dsts_unique_p(dsts: Val, valtbl: Val) -> Val {
    if dsts.is_none() {
        None
    } else if al_truthy(&(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_dst_name(head(dsts)), valtbl), "unique"))) {
        true
    } else {
        xa_air_opt_h_inline_dsts_unique_p(tail(dsts), valtbl)
    }
}

/// Verifies that none of a candidate callee's parameters carry "unique" ownership facts.
pub fn xa_air_opt_h_inline_params_ok_p(params: Val, valtbl: Val) -> Val {
    if params.is_none() {
        true
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        if (al_truthy(&(xa_air_v_has_fact_p(xa_air_v_param_facts(p), "unique"))) ||
            al_truthy(&(xa_air_v_has_fact_p(xa_air_v_val_facts(nm, valtbl), "unique")))) {
            None
        } else {
            xa_air_opt_h_inline_params_ok_p(tail(params), valtbl)
        }
    }
}

/// Ensures every imm-data operand in a candidate callee references immutable data, including boxed vector literals.
pub fn xa_air_opt_h_inline_data_ok_p(args: Val, data_kinds: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let a = head(args);
        if al_eq(xa_air_v_op_tag(a), sym("imm-data")) {
            let dk = data_kinds.get(xa_air_v_op_arg1(a).to_string());
            if ((dk == "string") || (dk == "symbol") || (dk == "bigint") || (dk == "vec")) {
                xa_air_opt_h_inline_data_ok_p(tail(args), data_kinds)
            } else {
                None
            }
        } else {
            xa_air_opt_h_inline_data_ok_p(tail(args), data_kinds)
        }
    }
}

/// Checks whether an instruction is safe to clone during AIR-H inlining: no calls, scoping/closure/case/low-level ops,
/// consuming ops, unique facts, disallowed op flags, or mutable data references. `h.refine` is allowed only in
/// multi-block DAG callees (`allow-refine-p`) and only when its input is a `val`-typed `'var` (so `bind-params`
/// always preserves `'var` invariants after parameter substitution).
pub fn xa_air_opt_h_inline_inst_ok_p(ins: Val, valtbl: Val, data_kinds: Val, allow_refine_p: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    if info.is_none() {
        None
    } else {
        let flags = xa_air_v_op_flags(info);
        if al_truthy(&(xa_air_v_any_call_op_p(opstr))) {
            None
        } else if (opstr == "h.refine") {
            let args = xa_air_inst_args(ins);
            let a0 = (if pairp(args) { head(args) } else { None });
            let ty0 = if ((!a0.is_none()) && al_eq(xa_air_v_op_tag(a0), sym("var"))) {
                xa_air_v_op_type(a0, valtbl)
            } else {
                None
            };
            if al_truthy(&(allow_refine_p)) {
                (
                    (!ty0.is_none()) &&
                    (
                        (ty0.to_string() == "val") &&
                        (
                            (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) &&
                            (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), valtbl)))))
                        )
                    )
                )
            } else {
                None
            }
        } else if ((opstr == "h.catch.enter") ||
            (opstr == "h.catch.exit") ||
            (opstr == "h.arena.enter") ||
            (opstr == "h.arena.exit") ||
            (opstr == "h.clo.new") ||
            (opstr == "h.case") ||
            (opstr == "l.alloca") ||
            (opstr == "l.clo.self") ||
            (opstr == "l.sys") ||
            (opstr == "l.tc.load") ||
            (opstr == "l.tc.store")) {
            None
        } else if (!((flags & 1510) == 0)) {
            None
        } else if al_truthy(&(xa_air_v_is_consuming_p(ins))) {
            None
        } else if al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))) {
            None
        } else if al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), valtbl))) {
            None
        } else if (!(al_truthy(&(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), data_kinds))))) {
            None
        } else {
            true
        }
    }
}

/// Verifies that every instruction in a candidate callee block passes AIR-H inline safety checks.
pub fn xa_air_opt_h_inline_insts_ok_p(insts: Val, i: Val, n: Val, valtbl: Val, data_kinds: Val, allow_refine_p: Val) -> Val {
    if (i >= n) {
        true
    } else if (!(al_truthy(&(xa_air_opt_h_inline_inst_ok_p(al_vec_ref(insts, i), valtbl, data_kinds, allow_refine_p))))) {
        None
    } else {
        xa_air_opt_h_inline_insts_ok_p(insts, al_wrap((i + 1)), n, valtbl, data_kinds, allow_refine_p)
    }
}

/// Validates a candidate callee terminator: arity-matching ret, or jump/br/switch when multi-block inlining is enabled.
pub fn xa_air_opt_h_inline_term_ok_p(term: Val, nrets: Val, data_kinds: Val, allow_ctrl_p: Val) -> Val {
    if term.is_none() {
        None
    } else {
        let opstr = xa_air_term_op(term).to_string();
        let targs = xa_air_term_args(term);
        if al_truthy(&(xa_air_opt_h_inline_data_ok_p(targs, data_kinds))) {
            (if (opstr == "ret") { (xa_list_len(targs) == nrets) } else { (if (al_truthy(&(allow_ctrl_p)) && ((opstr == "jump") || (opstr == "br") || (opstr == "switch"))) { true } else { None }) })
        } else {
            None
        }
    }
}

/// Verifies that every 'blk-ref and 'sw-arm target in a candidate terminator resolves in the callee's blkidx.
pub fn xa_air_opt_h_inline_term_refs_valid_p(ops: Val, blkidx: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let op = head(ops);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("blk-ref")) {
            if blkidx.get(xa_air_v_op_arg1(op)).is_none() {
                None
            } else {
                xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)
            }
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(op);
            if ((!(al_eq(xa_air_v_op_tag(bref), sym("blk-ref")))) ||
                blkidx.get(xa_air_v_op_arg1(bref)).is_none()) {
                None
            } else {
                xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)
            }
        } else {
            xa_air_opt_h_inline_term_refs_valid_p(tail(ops), blkidx)
        }
    }
}

/// Checks whether block 0 has any incoming CFG edge, which disqualifies entry-block splicing during multi-block inlining.
pub fn xa_air_opt_h_inline_entry_has_pred_p(blocks: Val, b: Val, nb: Val, blkidx: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let succs = xa_air_opt_blk_succs(al_vec_ref(blocks, b), blkidx);
        if al_truthy(&(xa_air_opt_list_has_eq_p(succs, 0))) {
            true
        } else {
            xa_air_opt_h_inline_entry_has_pred_p(blocks, al_wrap((b + 1)), nb, blkidx)
        }
    }
}

/// Iterative three-color DFS (gray=1, black=2) detecting back-edges from one starting block in a callee CFG.
pub fn xa_air_opt_h_inline_dfs_acyclic(stk: Val, color: Val, blocks: Val, blkidx: Val) -> Val {
    if stk.is_none() {
        cons(true, color)
    } else {
        let top = head(stk);
        let b = head(top);
        let rem = tail(top);
        if rem.is_none() {
            xa_air_opt_h_inline_dfs_acyclic(tail(stk), map_put(color, b, 2), blocks, blkidx)
        } else {
            let s = head(rem);
            let nstk = cons(cons(b, tail(rem)), tail(stk));
            let sc = color.get(s);
            if ((!sc.is_none()) && (sc == 1)) {
                cons(None, color)
            } else if ((!sc.is_none()) && (sc == 2)) {
                xa_air_opt_h_inline_dfs_acyclic(nstk, color, blocks, blkidx)
            } else {
                let ss = xa_air_opt_blk_succs(al_vec_ref(blocks, s), blkidx);
                xa_air_opt_h_inline_dfs_acyclic(cons(cons(s, ss), nstk), map_put(color, s, 1), blocks, blkidx)
            }
        }
    }
}

/// Runs three-color cycle detection across all blocks of a callee to prove its CFG is a DAG.
pub fn xa_air_opt_h_inline_acyclic_all_p(b: Val, nb: Val, color: Val, blocks: Val, blkidx: Val) -> Val {
    if (b >= nb) {
        true
    } else if (!color.get(b).is_none()) {
        xa_air_opt_h_inline_acyclic_all_p(al_wrap((b + 1)), nb, color, blocks, blkidx)
    } else {
        let ss = xa_air_opt_blk_succs(al_vec_ref(blocks, b), blkidx);
        let dr = xa_air_opt_h_inline_dfs_acyclic(vec![cons(b, ss)], map_put(color, b, 1), blocks, blkidx);
        if head(dr).is_none() {
            None
        } else {
            xa_air_opt_h_inline_acyclic_all_p(al_wrap((b + 1)), nb, tail(dr), blocks, blkidx)
        }
    }
}

/// Proves a multi-block callee is acyclic and has an entry block with no predecessors before splicing.
pub fn xa_air_opt_h_inline_acyclic_p(blocks: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    if (!(al_truthy(&(xa_air_opt_h_inline_entry_has_pred_p(blocks, 0, nb, blkidx))))) {
        xa_air_opt_h_inline_acyclic_all_p(0, nb, HashMap::new(), blocks, blkidx)
    } else {
        None
    }
}

/// Validates the instruction budget (`max-insts` whole-callee cap), presence of at least one return, and clone
/// safety of a DAG candidate. Multiple `ret` blocks are allowed: `xa-air-opt-h-inline-clone-term` converts each
/// into a `jump post-bname <retval>`, so all rets converge on the caller's split continuation block.
pub fn xa_air_opt_h_inline_multi_blks_ok_p(blocks: Val, b: Val, nb: Val, nrets: Val, valtbl: Val, blkidx: Val, data_kinds: Val, tot_insts: Val, ret_count: Val, max_insts: Val) -> Val {
    if (b >= nb) {
        (ret_count >= 1)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let ntot = al_wrap((tot_insts + ni));
        let term = xa_air_blk_term(blk);
        let nret = (if (xa_air_term_op(term).to_string() == "ret") { al_wrap((ret_count + 1)) } else { ret_count });
        if ((al_wrap((ntot + nb)) <= max_insts) &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))))) &&
            al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), valtbl))) &&
            al_truthy(&(xa_air_opt_h_inline_insts_ok_p(insts, 0, ni, valtbl, data_kinds, true))) &&
            al_truthy(&(xa_air_opt_h_inline_term_ok_p(term, nrets, data_kinds, true))) &&
            al_truthy(&(xa_air_opt_h_inline_term_refs_valid_p(xa_air_term_args(term), blkidx)))) {
            xa_air_opt_h_inline_multi_blks_ok_p(blocks, al_wrap((b + 1)), nb, nrets, valtbl, blkidx, data_kinds, ntot, nret, max_insts)
        } else {
            None
        }
    }
}

/// Classifies a small leaf or bounded acyclic decision tree for inlining under the caller's growth budget. The raised
/// `320`-inst multi-block instruction cap and the 7..48-block window apply only to pure (`caps == 0`) callees (paired
/// with a 360-inst pure caller budget in `xa-air-opt-h-inline-insts`); impure callees keep the original `<= 35`
/// per-callee cap and the `<= 6`-block window.
pub fn xa_air_opt_h_inline_callee_ok_p(fn_: Val, data_kinds: Val) -> Val {
    if al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_))) {
        None
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let valtbl = xa_air_fn_valtbl(fn_);
        let nrets = xa_list_len(xa_air_fn_rets(fn_));
        let pure_p = (xa_air_fn_caps(fn_) == 0);
        let max_insts = (if al_truthy(&(pure_p)) { 320 } else { 35 });
        if (nb == 1) {
            let blk0 = blocks[0];
            let insts = xa_air_blk_insts(blk0);
            let term = xa_air_blk_term(blk0);
            if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk0), "handler"))))) {
                if (insts.len() <= 20) {
                    if al_truthy(&(xa_air_opt_h_inline_term_ok_p(term, nrets, data_kinds, None))) {
                        if (xa_list_len(xa_air_blk_params(blk0)) == xa_list_len(xa_air_fn_params(fn_))) {
                            if al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(fn_), valtbl))) {
                                xa_air_opt_h_inline_insts_ok_p(insts, 0, insts.len(), valtbl, data_kinds, None)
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
        } else if ((nb >= 2) && (nrets <= 1) && ((al_truthy(&(pure_p)) && (nb <= 48)) || (nb <= 6))) {
            let blk0 = blocks[0];
            let blkidx = xa_air_fn_blkidx(fn_);
            if (xa_list_len(xa_air_blk_params(blk0)) == xa_list_len(xa_air_fn_params(fn_))) {
                if al_truthy(&(xa_air_opt_h_inline_multi_blks_ok_p(blocks, 0, nb, nrets, valtbl, blkidx, data_kinds, 0, 0, max_insts))) {
                    xa_air_opt_h_inline_acyclic_p(blocks, blkidx)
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

/// Indexes static data kinds for cloning and retains boxed literal payloads for read folding.
pub fn xa_air_opt_h_inline_build_data_kinds(data_list: Val, acc: Val) -> Val {
    if data_list.is_none() {
        acc
    } else {
        let d = head(data_list);
        let name = (nth(0, d)).to_string();
        let kind = (nth(1, d)).to_string();
        let payload = nth(2, d);
        let next = map_put(acc, name, kind);
        xa_air_opt_h_inline_build_data_kinds(tail(data_list), if ((kind == "vec") && vecp(payload)) {
            {
                let old = acc.get(sym("literal-vecs"));
                map_put(next, sym("literal-vecs"), map_put((if old.is_none() { HashMap::new() } else { old }), name, payload))
            }
        } else {
            next
        })
    }
}

/// Collects all module functions passing xa-air-opt-h-inline-callee-ok-p into a callee lookup map.
pub fn xa_air_opt_h_inline_build_cands(fns: Val, data_kinds: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let nacc = if al_truthy(&(xa_air_opt_h_inline_callee_ok_p(fn_, data_kinds))) {
            map_put(acc, xa_air_fn_name(fn_), fn_)
        } else {
            acc
        };
        xa_air_opt_h_inline_build_cands(tail(fns), data_kinds, nacc)
    }
}

/// Verifies that call-site argument count and SSA types exactly match the callee's entry parameters.
pub fn xa_air_opt_h_inline_args_match_p(cargs: Val, cparams: Val, valtbl: Val) -> Val {
    if (cargs.is_none() && cparams.is_none()) {
        true
    } else if (cargs.is_none() || cparams.is_none()) {
        None
    } else {
        let aty = xa_air_v_op_type(head(cargs), valtbl);
        let pty = xa_air_v_param_type(head(cparams));
        if ((!aty.is_none()) && al_truthy(&(xa_air_type_eq_p(aty, pty)))) {
            xa_air_opt_h_inline_args_match_p(tail(cargs), tail(cparams), valtbl)
        } else {
            None
        }
    }
}

/// Verifies that call-site destination count and SSA types exactly match the callee's return signature.
pub fn xa_air_opt_h_inline_dsts_match_p(dsts: Val, frets: Val) -> Val {
    if (dsts.is_none() && frets.is_none()) {
        true
    } else if (dsts.is_none() || frets.is_none()) {
        None
    } else {
        if al_truthy(&(xa_air_type_eq_p(xa_air_v_dst_type(head(dsts)), head(frets)))) {
            xa_air_opt_h_inline_dsts_match_p(tail(dsts), tail(frets))
        } else {
            None
        }
    }
}

/// Substitutes a cloned callee 'var operand through the inliner's fresh-name/argument map.
pub fn xa_air_opt_h_inline_subst_op(opnd: Val, subst: Val) -> Val {
    if (pairp(opnd) && al_eq(head(opnd), sym("var"))) {
        let rep = subst.get(nth(1, opnd));
        if rep.is_none() {
            opnd
        } else {
            rep
        }
    } else {
        opnd
    }
}

/// Applies the inliner's variable-renaming map across a list of cloned callee operands.
pub fn xa_air_opt_h_inline_subst_ops(ops: Val, subst: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_inline_subst_ops(tail(ops), subst, cons(xa_air_opt_h_inline_subst_op(head(ops), subst), acc))
    }
}

/// Rewrites variable names inside ("len-of" v) facts on cloned instructions, dropping the fact if replaced by a non-var.
pub fn xa_air_opt_h_inline_rename_fact(f: Val, subst: Val) -> Val {
    if (pairp(f) && (head(f) == "len-of") && pairp(tail(f))) {
        let rep = xa_air_opt_h_inline_subst_op(vec![sym("var"), nth(1, f)], subst);
        if al_eq(xa_air_v_op_tag(rep), sym("var")) {
            vec!["len-of", xa_air_v_op_arg1(rep)]
        } else {
            None
        }
    } else {
        f
    }
}

/// Renames all variable-bearing facts on a cloned callee instruction.
pub fn xa_air_opt_h_inline_rename_facts(facts: Val, subst: Val, acc: Val) -> Val {
    if facts.is_none() {
        reverse(acc)
    } else {
        let nf = xa_air_opt_h_inline_rename_fact(head(facts), subst);
        xa_air_opt_h_inline_rename_facts(tail(facts), subst, (if nf.is_none() { acc } else { cons(nf, acc) }))
    }
}

/// Binds callee parameters to call-site args, materializing h.const temps for non-var val args to keep 'var invariants.
pub fn xa_air_opt_h_inline_bind_params(cparams: Val, cargs: Val, src: Val, used_names: Val, cur_vt: Val, cnt: Val, inl_subst: Val, acc: Val, emitted: Val) -> Val {
    if cparams.is_none() {
        vec![used_names, cur_vt, cnt, inl_subst, acc, emitted]
    } else {
        let p = head(cparams);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let carg = head(cargs);
        if al_eq(xa_air_v_op_tag(carg), sym("var")) {
            xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, used_names, cur_vt, cnt, map_put(inl_subst, pname, carg), acc, emitted)
        } else if (pty.to_string() == "val") {
            let fr = xa_air_opt_fresh_var(concat(pname, "_i"), cnt, used_names);
            let tname = head(fr);
            let ncnt = tail(fr);
            let nused = map_put(used_names, tname, true);
            let pf = xa_air_opt_h_def_proven_fact("h.const", vec![carg]);
            let nfacts = (if pf.is_none() { None } else { vec![pf] });
            let cins = xa_air_mk_inst(vec![vec![tname, "val"]], "h.const", vec![carg], nfacts, src, None);
            let ncur_vt = map_put(cur_vt, tname, vec![-1, "val", nfacts, -1, -1, "h.const"]);
            let nsubst = map_put(inl_subst, pname, vec![sym("var"), tname]);
            xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, nused, ncur_vt, ncnt, nsubst, cons(cins, acc), al_wrap((emitted + 1)))
        } else {
            xa_air_opt_h_inline_bind_params(tail(cparams), tail(cargs), src, used_names, cur_vt, cnt, map_put(inl_subst, pname, carg), acc, emitted)
        }
    }
}

/// Allocates caller-unique SSA names for a cloned instruction's destinations and records them in inl-subst and valtbl.
pub fn xa_air_opt_h_inline_rename_dsts(cdsts: Val, inst_facts: Val, op: Val, used_names: Val, cur_vt: Val, cnt: Val, inl_subst: Val, acc: Val) -> Val {
    if cdsts.is_none() {
        vec![reverse(acc), used_names, cur_vt, cnt, inl_subst]
    } else {
        let d = head(cdsts);
        let dname = xa_air_v_dst_name(d);
        let dty = xa_air_v_dst_type(d);
        let fr = xa_air_opt_fresh_var(concat(dname, "_i"), cnt, used_names);
        let ndname = head(fr);
        let ncnt = tail(fr);
        let nused = map_put(used_names, ndname, true);
        let ncur_vt = map_put(cur_vt, ndname, vec![-1, dty, inst_facts, -1, -1, op]);
        let nsubst = map_put(inl_subst, dname, vec![sym("var"), ndname]);
        xa_air_opt_h_inline_rename_dsts(tail(cdsts), inst_facts, op, nused, ncur_vt, ncnt, nsubst, cons(vec![ndname, dty], acc))
    }
}

/// Clones a callee block's instructions into the caller with fresh destinations, substituted args, renamed facts, and source spans.
pub fn xa_air_opt_h_inline_clone_insts(cinsts: Val, i: Val, n: Val, call_src: Val, used_names: Val, cur_vt: Val, cnt: Val, inl_subst: Val, acc: Val) -> Val {
    if (i >= n) {
        vec![used_names, cur_vt, cnt, inl_subst, acc]
    } else {
        let cins = al_vec_ref(cinsts, i);
        let op = xa_air_inst_op(cins);
        let cfacts = xa_air_inst_facts(cins);
        let nargs = xa_air_opt_h_inline_subst_ops(xa_air_inst_args(cins), inl_subst, None);
        let dr = xa_air_opt_h_inline_rename_dsts(xa_air_inst_dsts(cins), cfacts, op, used_names, cur_vt, cnt, inl_subst, None);
        let ndsts = nth(0, dr);
        let u1 = nth(1, dr);
        let vt1 = nth(2, dr);
        let cnt1 = nth(3, dr);
        let sub1 = nth(4, dr);
        let nfacts = xa_air_opt_h_inline_rename_facts(cfacts, sub1, None);
        let csrc = {
            let s = xa_air_inst_src(cins);
            if s.is_none() {
                call_src
            } else {
                s
            }
        };
        let nins = xa_air_mk_inst(ndsts, op, nargs, nfacts, csrc, xa_air_inst_attrs(cins));
        xa_air_opt_h_inline_clone_insts(cinsts, al_wrap((i + 1)), n, call_src, u1, vt1, cnt1, sub1, cons(nins, acc))
    }
}

/// Wires single-block callee return values to call destinations via ret-subst (for vars) or materialized const ops (for immediates).
pub fn xa_air_opt_h_inline_bind_rets(dsts: Val, srets: Val, src: Val, ret_subst: Val, acc: Val, emitted: Val) -> Val {
    if dsts.is_none() {
        vec![ret_subst, acc, emitted]
    } else {
        let d = head(dsts);
        let dname = xa_air_v_dst_name(d);
        let dty = xa_air_v_dst_type(d);
        let r = head(srets);
        if al_eq(xa_air_v_op_tag(r), sym("var")) {
            xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, map_put(ret_subst, dname, r), acc, emitted)
        } else if (dty.to_string() == "val") {
            let pf = xa_air_opt_h_def_proven_fact("h.const", vec![r]);
            let nfacts = (if pf.is_none() { None } else { vec![pf] });
            let cins = xa_air_mk_inst(vec![d], "h.const", vec![r], nfacts, src, None);
            xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, ret_subst, cons(cins, acc), al_wrap((emitted + 1)))
        } else if ((dty.to_string() == "i64") && al_eq(xa_air_v_op_tag(r), sym("imm-i"))) {
            let cins = xa_air_mk_inst(vec![d], "l.add", vec![r, vec![sym("imm-i"), 0]], None, src, None);
            xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, ret_subst, cons(cins, acc), al_wrap((emitted + 1)))
        } else {
            xa_air_opt_h_inline_bind_rets(tail(dsts), tail(srets), src, map_put(ret_subst, dname, r), acc, emitted)
        }
    }
}

/// Sums instruction counts across a callee's blocks to enforce the per-caller 200-inst inlining budget.
pub fn xa_air_opt_h_inline_count_insts_blks(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_h_inline_count_insts_blks(blocks, al_wrap((b + 1)), nb, al_wrap((acc + (xa_air_blk_insts(al_vec_ref(blocks, b))).len())))
    }
}

/// Seeds the caller's used-block-name set so cloned callee blocks and split continuations never collide.
pub fn xa_air_opt_h_inline_seed_bnames(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_h_inline_seed_bnames(blocks, al_wrap((b + 1)), nb, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, b)), true))
    }
}

/// Allocates fresh caller-unique block names for every block of a multi-block callee.
pub fn xa_air_opt_h_inline_alloc_bnames(blocks: Val, b: Val, nb: Val, used_bnames: Val, b_cnt: Val, bname_map: Val) -> Val {
    if (b >= nb) {
        vec![used_bnames, b_cnt, bname_map]
    } else {
        let old_bn = xa_air_blk_name(al_vec_ref(blocks, b));
        let fr = xa_air_opt_fresh_var(concat(old_bn, "_ib"), b_cnt, used_bnames);
        let new_bn = head(fr);
        let ncnt = tail(fr);
        xa_air_opt_h_inline_alloc_bnames(blocks, al_wrap((b + 1)), nb, map_put(used_bnames, new_bn, true), ncnt, map_put(bname_map, old_bn, new_bn))
    }
}

/// Allocates fresh SSA names for a cloned non-entry callee block's parameters and updates inl-subst and valtbl.
pub fn xa_air_opt_h_inline_rename_bparams(bparams: Val, used_names: Val, cur_vt: Val, cnt: Val, inl_subst: Val, acc: Val) -> Val {
    if bparams.is_none() {
        vec![reverse(acc), used_names, cur_vt, cnt, inl_subst]
    } else {
        let p = head(bparams);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let pfacts = xa_air_v_param_facts(p);
        let fr = xa_air_opt_fresh_var(concat(pname, "_i"), cnt, used_names);
        let npname = head(fr);
        let ncnt = tail(fr);
        let nused = map_put(used_names, npname, true);
        let ncur_vt = map_put(cur_vt, npname, vec![-1, pty, pfacts, -1, -1, "param"]);
        let nsubst = map_put(inl_subst, pname, vec![sym("var"), npname]);
        xa_air_opt_h_inline_rename_bparams(tail(bparams), nused, ncur_vt, ncnt, nsubst, cons(vec![npname, pty, pfacts], acc))
    }
}

/// Remaps a cloned 'blk-ref target label through bname-map and substitutes its block-argument operands.
pub fn xa_air_opt_h_inline_rewrite_blk_ref(opnd: Val, inl_subst: Val, bname_map: Val) -> Val {
    let old_bn = nth(1, opnd);
    let new_bn = bname_map.get(old_bn);
    vec![
        sym("blk-ref"),
        (if new_bn.is_none() { old_bn } else { new_bn }),
        xa_air_opt_h_inline_subst_ops(nth(2, opnd), inl_subst, None)
    ]
}

/// Rewrites a single terminator operand ('var, 'blk-ref, or 'sw-arm) for a cloned callee block.
pub fn xa_air_opt_h_inline_rewrite_term_op(opnd: Val, inl_subst: Val, bname_map: Val) -> Val {
    if (!pairp(opnd)) {
        opnd
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("var")) {
            xa_air_opt_h_inline_subst_op(opnd, inl_subst)
        } else if al_eq(tag, sym("blk-ref")) {
            xa_air_opt_h_inline_rewrite_blk_ref(opnd, inl_subst, bname_map)
        } else if al_eq(tag, sym("sw-arm")) {
            let tgt = nth(2, opnd);
            vec![
                sym("sw-arm"),
                nth(1, opnd),
                if (pairp(tgt) && al_eq(head(tgt), sym("blk-ref"))) {
                    xa_air_opt_h_inline_rewrite_blk_ref(tgt, inl_subst, bname_map)
                } else {
                    tgt
                }
            ]
        } else {
            opnd
        }
    }
}

/// Rewrites all operands of a cloned callee block's non-return terminator.
pub fn xa_air_opt_h_inline_rewrite_term_ops(ops: Val, inl_subst: Val, bname_map: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_inline_rewrite_term_ops(tail(ops), inl_subst, bname_map, cons(xa_air_opt_h_inline_rewrite_term_op(head(ops), inl_subst, bname_map), acc))
    }
}

/// Clones a multi-block callee terminator, lowering ret into a jump to the caller's split continuation block.
pub fn xa_air_opt_h_inline_clone_term(term: Val, post_bname: Val, call_src: Val, inl_subst: Val, bname_map: Val) -> Val {
    let opstr = xa_air_term_op(term).to_string();
    let targs = xa_air_term_args(term);
    let tsrc = {
        let s = xa_air_term_src(term);
        if s.is_none() {
            call_src
        } else {
            s
        }
    };
    if (opstr == "ret") {
        let srets = xa_air_opt_h_inline_subst_ops(targs, inl_subst, None);
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), post_bname, srets]], tsrc, None)
    } else {
        xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_opt_h_inline_rewrite_term_ops(targs, inl_subst, bname_map, None),
            tsrc,
            xa_air_term_attrs(term)
        )
    }
}

/// Clones a multi-block callee's blocks in RPO order into extra-blks-m so value renamings dominate all cloned uses.
pub fn xa_air_opt_h_inline_clone_blks_rpo(crpo: Val, cblocks: Val, bname_map: Val, post_bname: Val, call_src: Val, used_names: Val, cur_vt: Val, cnt: Val, inl_subst: Val, next_bid: Val, extra_blks_m: Val) -> Val {
    if crpo.is_none() {
        vec![used_names, cur_vt, cnt, inl_subst, next_bid, extra_blks_m]
    } else {
        let cb = head(crpo);
        let cblk = al_vec_ref(cblocks, cb);
        let new_bn = bname_map.get(xa_air_blk_name(cblk));
        let pr = if (cb == 0) {
            vec![None, used_names, cur_vt, cnt, inl_subst]
        } else {
            xa_air_opt_h_inline_rename_bparams(xa_air_blk_params(cblk), used_names, cur_vt, cnt, inl_subst, None)
        };
        let nbparams = nth(0, pr);
        let cinsts = xa_air_blk_insts(cblk);
        let cl = xa_air_opt_h_inline_clone_insts(cinsts, 0, cinsts.len(), call_src, nth(1, pr), nth(2, pr), nth(3, pr), nth(4, pr), None);
        let ninsts = xa_air_list_to_vec(reverse(nth(4, cl)));
        let nterm = xa_air_opt_h_inline_clone_term(xa_air_blk_term(cblk), post_bname, call_src, nth(3, cl), bname_map);
        let __th_1 = cblk;
        let __th_2 = xa_air_blk_attrs(__th_1);
        let __th_3 = xa_air_mk_blk(next_bid, new_bn, nbparams, ninsts, nterm, __th_2);
        let __th_4 = map_put(extra_blks_m, next_bid, __th_3);
        xa_air_opt_h_inline_clone_blks_rpo(tail(crpo), cblocks, bname_map, post_bname, call_src, nth(0, cl), nth(1, cl), nth(2, cl), nth(3, cl), al_wrap((next_bid + 1)), __th_4)
    }
}

/// Scans a caller block to inline eligible direct calls (enforcing caps, noinline, unique facts, types, and the 200-inst cap),
/// splicing single-block leaves inline and splitting the block around cloned multi-block DAG callees.
pub fn xa_air_opt_h_inline_insts(insts: Val, i: Val, n: Val, caller_name: Val, caller_caps: Val, cand_map: Val, cur_bid: Val, cur_bname: Val, cur_bparams: Val, cur_battrs: Val, orig_nb: Val, used_names: Val, cur_vt: Val, cnt: Val, used_bnames: Val, b_cnt: Val, next_bid: Val, ret_subst: Val, added: Val, blks_m: Val, extra_blks_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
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
    } else {
        let orig = al_vec_ref(insts, i);
        let ins = (if (ret_subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, ret_subst) });
        let sub_chg = (!(al_eq(ins, orig)));
        let op = xa_air_inst_op(ins);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let attrs = xa_air_inst_attrs(ins);
        let callee = if ((opstr == "call") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "noinline"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cap"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "caps"))))) &&
                (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) &&
                (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(dsts, cur_vt)))))) {
            {
                let cn = xa_air_v_op_arg1(head(args)).to_string();
                if (cn == caller_name) {
                    None
                } else {
                    cand_map.get(cn)
                }
            }
        } else {
            None
        };
        if callee.is_none() {
            xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, cons(ins, acc), (if al_truthy(&(chg)) { chg } else { sub_chg }))
        } else {
            let callee_caps = {
                let c = xa_air_fn_caps(callee);
                if numberp(c) {
                    c
                } else {
                    0
                }
            };
            let cargs = tail(args);
            let cblocks = xa_air_fn_blocks(callee);
            let cnb = cblocks.len();
            let cblk0 = cblocks[0];
            let cparams = xa_air_blk_params(cblk0);
            let tot_cni = if (cnb == 1) {
                xa_air_blk_insts(cblk0).len()
            } else {
                xa_air_opt_h_inline_count_insts_blks(cblocks, 0, cnb, 0)
            };
            let est_max = al_wrap((tot_cni + al_wrap((xa_list_len(cargs) + al_wrap((xa_list_len(dsts) + cnb))))));
            let rets_ok = if (cnb == 1) {
                (xa_list_len(dsts) == xa_list_len(xa_air_term_args(xa_air_blk_term(cblk0))))
            } else {
                ((xa_list_len(dsts) <= 1) && (xa_list_len(dsts) == xa_list_len(xa_air_fn_rets(callee))))
            };
            let caller_budget = (if (callee_caps == 0) { 360 } else { 200 });
            let can_inline = if al_truthy(&(xa_air_cap_allowed_p(callee_caps, caller_caps))) {
                if (al_wrap((added + est_max)) <= caller_budget) {
                    if al_truthy(&(xa_air_opt_h_inline_args_match_p(cargs, cparams, cur_vt))) {
                        if al_truthy(&(rets_ok)) {
                            xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(callee))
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
            if can_inline.is_none() {
                xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, cons(ins, acc), (if al_truthy(&(chg)) { chg } else { sub_chg }))
            } else if (cnb == 1) {
                let cinsts = xa_air_blk_insts(cblk0);
                let cni = cinsts.len();
                let ret_args = xa_air_term_args(xa_air_blk_term(cblk0));
                let csrc = xa_air_inst_src(ins);
                let bp = xa_air_opt_h_inline_bind_params(cparams, cargs, csrc, used_names, cur_vt, cnt, HashMap::new(), acc, 0);
                let cl = xa_air_opt_h_inline_clone_insts(cinsts, 0, cni, csrc, nth(0, bp), nth(1, bp), nth(2, bp), nth(3, bp), nth(4, bp));
                let srets = xa_air_opt_h_inline_subst_ops(ret_args, nth(3, cl), None);
                let br = xa_air_opt_h_inline_bind_rets(dsts, srets, csrc, ret_subst, nth(4, cl), 0);
                let net_added = al_wrap((al_wrap((cni + al_wrap((nth(5, bp) + nth(2, br))))) - 1));
                xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, cur_bid, cur_bname, cur_bparams, cur_battrs, orig_nb, nth(0, cl), nth(1, cl), nth(2, cl), used_bnames, b_cnt, next_bid, nth(0, br), al_wrap((added + net_added)), blks_m, extra_blks_m, nth(1, br), true)
            } else {
                let csrc = xa_air_inst_src(ins);
                let bp = xa_air_opt_h_inline_bind_params(cparams, cargs, csrc, used_names, cur_vt, cnt, HashMap::new(), acc, 0);
                let u1 = nth(0, bp);
                let vt1 = nth(1, bp);
                let cnt1 = nth(2, bp);
                let inl_sub1 = nth(3, bp);
                let pre_acc = nth(4, bp);
                let bp_emit = nth(5, bp);
                let abn = xa_air_opt_h_inline_alloc_bnames(cblocks, 0, cnb, used_bnames, b_cnt, HashMap::new());
                let ub1 = nth(0, abn);
                let bc1 = nth(1, abn);
                let bname_map = nth(2, abn);
                let post_fr = xa_air_opt_fresh_var(concat(cur_bname, "_post"), bc1, ub1);
                let post_bn = head(post_fr);
                let bc2 = tail(post_fr);
                let ub2 = map_put(ub1, post_bn, true);
                let cb0_bn = bname_map.get(xa_air_blk_name(cblk0));
                let pre_term = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), cb0_bn, None]], csrc, None);
                let pre_blk = xa_air_mk_blk(
                    cur_bid,
                    cur_bname,
                    cur_bparams,
                    xa_air_list_to_vec(reverse(pre_acc)),
                    pre_term,
                    cur_battrs
                );
                let blks_m1 = (if (cur_bid < orig_nb) { map_put(blks_m, cur_bid, pre_blk) } else { blks_m });
                let ex1 = (if (cur_bid >= orig_nb) { map_put(extra_blks_m, cur_bid, pre_blk) } else { extra_blks_m });
                let crpo = head(xa_air_opt_blks_rpo(cblocks, xa_air_fn_blkidx(callee)));
                let clb = xa_air_opt_h_inline_clone_blks_rpo(crpo, cblocks, bname_map, post_bn, csrc, u1, vt1, cnt1, inl_sub1, next_bid, ex1);
                let u2 = nth(0, clb);
                let vt2 = nth(1, clb);
                let cnt2 = nth(2, clb);
                let next_bid1 = nth(4, clb);
                let ex2 = nth(5, clb);
                let post_bid = next_bid1;
                let next_bid2 = al_wrap((post_bid + 1));
                let post_params = if pairp(dsts) {
                    {
                        let d0 = head(dsts);
                        vec![vec![xa_air_v_dst_name(d0), xa_air_v_dst_type(d0), xa_air_inst_facts(ins)]]
                    }
                } else {
                    None
                };
                let net_added = al_wrap((tot_cni + al_wrap((bp_emit + cnb))));
                xa_air_opt_h_inline_insts(insts, al_wrap((i + 1)), n, caller_name, caller_caps, cand_map, post_bid, post_bn, post_params, None, orig_nb, u2, vt2, cnt2, ub2, bc2, next_bid2, ret_subst, al_wrap((added + net_added)), blks_m1, ex2, None, true)
            }
        }
    }
}

/// Walks caller blocks in RPO order to inline calls, rewrite terminators with ret-subst, and collect split blocks.
pub fn xa_air_opt_h_inline_rpo_loop(rpo: Val, blocks: Val, orig_nb: Val, caller_name: Val, caller_caps: Val, cand_map: Val, used_names: Val, cur_vt: Val, cnt: Val, used_bnames: Val, b_cnt: Val, next_bid: Val, ret_subst: Val, added: Val, blks_m: Val, extra_blks_m: Val) -> Val {
    if rpo.is_none() {
        vec![ret_subst, blks_m, extra_blks_m, next_bid]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_opt_h_inline_insts(insts, 0, insts.len(), caller_name, caller_caps, cand_map, b, xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), orig_nb, used_names, cur_vt, cnt, used_bnames, b_cnt, next_bid, ret_subst, added, blks_m, extra_blks_m, None, None);
        let ninsts = nth(0, ir);
        let fin_bid = nth(1, ir);
        let fin_bn = nth(2, ir);
        let fin_bp = nth(3, ir);
        let fin_ba = nth(4, ir);
        let u1 = nth(5, ir);
        let vt1 = nth(6, ir);
        let cnt1 = nth(7, ir);
        let ub1 = nth(8, ir);
        let bc1 = nth(9, ir);
        let nbid1 = nth(10, ir);
        let rsub1 = nth(11, ir);
        let add1 = nth(12, ir);
        let blks_m1 = nth(13, ir);
        let ex1 = nth(14, ir);
        let ichg = nth(15, ir);
        let term0 = xa_air_blk_term(blk);
        let nterm = xa_air_opt_subst_term(term0, rsub1);
        let bchg = (if al_truthy(&(ichg)) { ichg } else { (!(al_eq(nterm, term0))) });
        let fin_blk = if (al_truthy(&(bchg)) || (fin_bid >= orig_nb)) {
            xa_air_mk_blk(fin_bid, fin_bn, fin_bp, ninsts, nterm, fin_ba)
        } else {
            None
        };
        let nblks_m = if ((fin_bid < orig_nb) && (!fin_blk.is_none())) {
            map_put(blks_m1, fin_bid, fin_blk)
        } else {
            blks_m1
        };
        let nex = (if (fin_bid >= orig_nb) { map_put(ex1, fin_bid, fin_blk) } else { ex1 });
        xa_air_opt_h_inline_rpo_loop(tail(rpo), blocks, orig_nb, caller_name, caller_caps, cand_map, u1, vt1, cnt1, ub1, bc1, nbid1, rsub1, add1, nblks_m, nex)
    }
}

/// Converts a block vector into a reversed list for O(N) appending of newly cloned inline blocks.
pub fn xa_air_opt_vec_to_rev_list(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_vec_to_rev_list(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// Appends newly cloned callee and continuation blocks in ID order onto the caller's block vector.
pub fn xa_air_opt_h_inline_append_extra(b: Val, end_b: Val, extra_blks_m: Val, acc: Val) -> Val {
    if (b >= end_b) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_opt_h_inline_append_extra(al_wrap((b + 1)), end_b, extra_blks_m, cons(extra_blks_m.get(b), acc))
    }
}

/// Runs bounded leaf and small-DAG AIR-H inlining on one caller function and rebuilds metadata if modified.
pub fn xa_air_opt_h_inline_fn(fn_: Val, cand_map: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if (nb <= 0) {
        fn_
    } else {
        let valtbl = {
            let v = xa_air_fn_valtbl(fn_);
            if mapp(v) {
                v
            } else {
                HashMap::new()
            }
        };
        let used_names = valtbl;
        let used_bnames = xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, HashMap::new());
        let caller_caps = {
            let c = xa_air_fn_caps(fn_);
            if numberp(c) {
                c
            } else {
                0
            }
        };
        let rpo = (if (nb == 1) { vec![0] } else { head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(fn_))) });
        let rr = xa_air_opt_h_inline_rpo_loop(rpo, blocks, nb, xa_air_fn_name(fn_), caller_caps, cand_map, used_names, valtbl, 0, used_bnames, 0, nb, HashMap::new(), 0, HashMap::new(), HashMap::new());
        let ret_subst = nth(0, rr);
        let blks_m = nth(1, rr);
        let extra_blks_m = nth(2, rr);
        let end_bid = nth(3, rr);
        if ((blks_m.len() == 0) && (extra_blks_m.len() == 0) && (ret_subst.len() == 0)) {
            fn_
        } else {
            let blks0 = if (blks_m.len() == 0) {
                blocks
            } else {
                xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            };
            let blks1 = if (extra_blks_m.len() == 0) {
                blks0
            } else {
                xa_air_opt_h_inline_append_extra(nb, end_bid, extra_blks_m, xa_air_opt_vec_to_rev_list(blks0, 0, blks0.len(), None))
            };
            let blks2 = if (ret_subst.len() == 0) {
                blks1
            } else {
                xa_air_opt_apply_subst_blks(blks1, 0, blks1.len(), ret_subst, None)
            };
            xa_air_opt_rebuild_fn(fn_, blks2)
        }
    }
}

/// Applies AIR-H inlining to every function in a module's function list, preserving list identity when unchanged.
pub fn xa_air_opt_h_inline_fns_loop(fns: Val, orig: Val, cand_map: Val, acc: Val, chg: Val) -> Val {
    if fns.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            orig
        }
    } else {
        let fn_ = head(fns);
        let nfn = xa_air_opt_h_inline_fn(fn_, cand_map);
        xa_air_opt_h_inline_fns_loop(tail(fns), orig, cand_map, cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nfn, fn_))) }))
    }
}

/// True when `callee` is a pure, single-return, non-forbidden acyclic callee whose tailcall we may devirtualize into
/// a plain `call` + `ret` sequence (so the existing inliner can splice it into the caller's block). Multi-block pure
/// DAG callees are allowed since `cand-map` already validates acyclicity, zero calls/tailcalls, and `<= 320` insts
/// (within the 360-inst pure caller budget). Callsite additionally requires `(null attrs)` to preserve `ret-guard`.
pub fn xa_air_opt_h_tc_devirt_ok_p(callee: Val) -> Val {
    (
        (!callee.is_none()) &&
        (
            (!al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(callee)))) &&
            ((xa_air_fn_caps(callee) == 0) && (xa_list_len(xa_air_fn_rets(callee)) == 1))
        )
    )
}

/// Rewrite one caller block whose terminator is `(tailcall (sym <leaf>) args...)` to the same block with a
/// trailing `(= tcd_N val (call (sym <leaf>) args...))` instruction and a `(ret (var tcd_N))` terminator.
/// Returns `(blk used-names cnt)`; unchanged when no eligible tailcall.
pub fn xa_air_opt_h_tc_devirt_blk(blk: Val, caller_name: Val, caller_rets: Val, cand_map: Val, used_names: Val, cnt: Val) -> Val {
    let term = xa_air_blk_term(blk);
    if term.is_none() {
        vec![blk, used_names, cnt]
    } else {
        let opstr = xa_air_term_op(term).to_string();
        let is_tc = ((opstr == "tailcall") || (opstr == "tailcall.u"));
        let targs = (if al_truthy(&(is_tc)) { xa_air_term_args(term) } else { None });
        let first = (if pairp(targs) { head(targs) } else { None });
        let cnm = if (al_truthy(&(is_tc)) && (!first.is_none()) && al_eq(xa_air_v_op_tag(first), sym("imm-sym"))) {
            xa_air_v_op_arg1(first).to_string()
        } else {
            None
        };
        let callee = (if (cnm.is_none() || (cnm == caller_name)) { None } else { cand_map.get(cnm) });
        let ok = if (!callee.is_none()) {
            if xa_air_term_attrs(term).is_none() {
                if al_truthy(&(xa_air_opt_h_tc_devirt_ok_p(callee))) {
                    ((xa_list_len(caller_rets) == 1) && (head(caller_rets) == head(xa_air_fn_rets(callee))))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        if (!al_truthy(&(ok))) {
            vec![blk, used_names, cnt]
        } else {
            let dty = head(caller_rets);
            let tsrc = xa_air_term_src(term);
            let fr = xa_air_opt_fresh_var("tcd_", cnt, used_names);
            let dname = head(fr);
            let ncnt = tail(fr);
            let nused = map_put(used_names, dname, true);
            let dst = vec![dname, dty, None];
            let call_ins = xa_air_mk_inst(vec![dst], "call", targs, None, tsrc, None);
            let old_insts = xa_air_blk_insts(blk);
            let ni = old_insts.len();
            let new_insts = xa_air_list_to_vec(reverse(cons(call_ins, xa_air_opt_vec_to_rev_list(old_insts, 0, ni, None))));
            let new_term = xa_air_mk_term("ret", vec![vec![sym("var"), dname]], tsrc, None);
            let new_blk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                new_insts,
                new_term,
                xa_air_blk_attrs(blk)
            );
            vec![new_blk, nused, ncnt]
        }
    }
}

/// Walk every block of `fn` running `xa-air-opt-h-tc-devirt-blk`; if any changed, rebuild the function.
pub fn xa_air_opt_h_tc_devirt_fn_loop(blocks: Val, i: Val, n: Val, caller_name: Val, caller_rets: Val, cand_map: Val, used_names: Val, cnt: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![xa_air_list_to_vec(reverse(acc)), chg]
    } else {
        let blk = al_vec_ref(blocks, i);
        let dr = xa_air_opt_h_tc_devirt_blk(blk, caller_name, caller_rets, cand_map, used_names, cnt);
        let nb = nth(0, dr);
        let nused = nth(1, dr);
        let ncnt = nth(2, dr);
        xa_air_opt_h_tc_devirt_fn_loop(blocks, al_wrap((i + 1)), n, caller_name, caller_rets, cand_map, nused, ncnt, cons(nb, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nb, blk))) }))
    }
}

/// Apply the tailcall-to-call+ret devirtualization across one caller's blocks and rebuild metadata if changed.
pub fn xa_air_opt_h_tc_devirt_fn(fn_: Val, cand_map: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let used = {
        let v = xa_air_fn_valtbl(fn_);
        if mapp(v) {
            v
        } else {
            HashMap::new()
        }
    };
    let dr = xa_air_opt_h_tc_devirt_fn_loop(blocks, 0, nb, xa_air_fn_name(fn_), xa_air_fn_rets(fn_), cand_map, used, 0, None, None);
    if (nth(1, dr)).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, nth(0, dr))
    }
}

/// Devirt every function in the module list before the main inliner runs, preserving list identity when unchanged.
pub fn xa_air_opt_h_tc_devirt_fns_loop(fns: Val, orig: Val, cand_map: Val, acc: Val, chg: Val) -> Val {
    if fns.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            orig
        }
    } else {
        let fn_ = head(fns);
        let nfn = xa_air_opt_h_tc_devirt_fn(fn_, cand_map);
        xa_air_opt_h_tc_devirt_fns_loop(tail(fns), orig, cand_map, cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(nfn, fn_))) }))
    }
}

/// Inline bounded calls among functions sharing the same data namespace, including a fused worker slice. Runs the
/// tailcall-to-call+ret devirtualization pre-pass first so tailcalls into pure leaf / multi-block pure DAG callees
/// become direct calls the inliner can splice. Rebuilds `cand-map` and runs a bounded second pass only when pass 1
/// actually changed a function so 2-hop pure DAG chains (A -> B -> C) collapse cleanly without wasting compile time.
pub fn xa_air_opt_h_inline_local_fns(funcs: Val, data_kinds: Val) -> Val {
    let cand_map = xa_air_opt_h_inline_build_cands(funcs, data_kinds, HashMap::new());
    if (cand_map.len() == 0) {
        funcs
    } else {
        let devirt_fns = xa_air_opt_h_tc_devirt_fns_loop(funcs, funcs, cand_map, None, None);
        let cand_map2 = if al_eq(devirt_fns, funcs) {
            cand_map
        } else {
            xa_air_opt_h_inline_build_cands(devirt_fns, data_kinds, HashMap::new())
        };
        let pass1 = xa_air_opt_h_inline_fns_loop(devirt_fns, devirt_fns, cand_map2, None, None);
        if al_eq(pass1, devirt_fns) {
            pass1
        } else {
            let cand_p1 = xa_air_opt_h_inline_build_cands(pass1, data_kinds, HashMap::new());
            let devirt2 = if (cand_p1.len() == 0) {
                pass1
            } else {
                xa_air_opt_h_tc_devirt_fns_loop(pass1, pass1, cand_p1, None, None)
            };
            let cand_map3 = if al_eq(devirt2, pass1) {
                cand_p1
            } else {
                xa_air_opt_h_inline_build_cands(devirt2, data_kinds, HashMap::new())
            };
            if (cand_map3.len() == 0) {
                devirt2
            } else {
                xa_air_opt_h_inline_fns_loop(devirt2, devirt2, cand_map3, None, None)
            }
        }
    }
}

/// Resolve a statically made closure through the caller's SSA table, without following phi or mutable loads.
pub fn xa_air_opt_h_known_clo_origin(opnd: Val, caller: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let ve = xa_air_fn_valtbl(caller).get(xa_air_v_op_arg1(opnd));
        if (ve.is_none() || (!(nth(5, ve) == "h.clo.new"))) {
            None
        } else {
            al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(caller), nth(3, ve))), nth(4, ve))
        }
    }
}

/// Recognize the fixed-arity, capture-free, scalar closure ABI that is interchangeable with a direct call.
pub fn xa_air_opt_h_known_clo_call(args: Val, caller: Val, targets: Val) -> Val {
    let origin = xa_air_opt_h_known_clo_origin(head(args), caller);
    let ca = (if origin.is_none() { None } else { xa_air_inst_args(origin) });
    if (ca.is_none() || pairp(tail(ca))) {
        None
    } else {
        let callee = targets.get(xa_air_v_callee_name(ca));
        if ((!callee.is_none()) &&
            al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(callee), xa_air_fn_valtbl(caller))))) {
            cons(head(ca), tail(args))
        } else {
            None
        }
    }
}

/// Keep only semantic-free dynamic call attributes; never bypass an explicit noinline or effect override.
pub fn xa_air_opt_h_known_clo_attrs_p(attrs: Val) -> Val {
    (
        attrs.is_none() ||
        (
            tail(attrs).is_none() &&
            (pairp(head(attrs)) && ((head(head(attrs)) == "pure") || (head(attrs) == vec!["cap", "dyn"])))
        )
    )
}

/// Scan only instructions which might call a closure, avoiding operand/destination loads on other ops.
pub fn xa_air_opt_h_known_clo_inst(ins: Val, caller: Val, targets: Val) -> Val {
    let op = xa_air_inst_op(ins);
    if ((op == "call.clo") ||
        ((op == "call.rt") && (xa_air_v_callee_name(xa_air_inst_args(ins)) == "rt_b_funcall"))) {
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let cargs = (if (op == "call.clo") { args } else { tail(args) });
        if (pairp(cargs) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (xa_air_v_dst_type(head(dsts)) == "val") &&
            al_truthy(&(xa_air_opt_h_known_clo_attrs_p(xa_air_inst_attrs(ins))))) {
            let direct = xa_air_opt_h_known_clo_call(cargs, caller, targets);
            if direct.is_none() {
                ins
            } else {
                xa_air_mk_inst(dsts, "call", direct, xa_air_inst_facts(ins), xa_air_inst_src(ins), None)
            }
        } else {
            ins
        }
    } else {
        ins
    }
}

/// A scalar closure target already clears the MV marker. Keep actual type guards and their error order.
pub fn xa_air_opt_h_known_clo_term(term: Val, caller: Val, targets: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term) == "tailcall.clo")) {
        let attrs = xa_air_term_attrs(term);
        let guard = xa_air_v_get_attr(attrs, "ret-guard");
        let rest = (if (pairp(head(attrs)) && (head(head(attrs)) == "ret-guard")) { tail(attrs) } else { attrs });
        let direct = if al_truthy(&(xa_air_opt_h_known_clo_attrs_p(rest))) {
            xa_air_opt_h_known_clo_call(xa_air_term_args(term), caller, targets)
        } else {
            None
        };
        if direct.is_none() {
            term
        } else {
            xa_air_mk_term(
                "tailcall",
                direct,
                xa_air_term_src(term),
                if (guard.is_none() || (tail(guard) == "any")) {
                    None
                } else {
                    vec![vec!["ret-guard", tail(guard)]]
                }
            )
        }
    } else {
        term
    }
}

/// Rewrite known closure dispatches in one block; preserve the original vector on no change.
pub fn xa_air_opt_h_known_clo_insts(insts: Val, i: Val, n: Val, caller: Val, targets: Val, acc: Val, changed: Val) -> Val {
    if (i >= n) {
        if al_truthy(&(changed)) {
            xa_air_list_to_vec(reverse(acc))
        } else {
            insts
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let next = xa_air_opt_h_known_clo_inst(ins, caller, targets);
        xa_air_opt_h_known_clo_insts(insts, al_wrap((i + 1)), n, caller, targets, cons(next, acc), (if al_truthy(&(changed)) { changed } else { (!(al_eq(ins, next))) }))
    }
}

/// Find a local scalar tail target whose ABI already clears the multiple-value marker.
pub fn xa_air_opt_h_scalar_tail_target(term: Val, targets: Val) -> Val {
    let op = xa_air_term_op(term);
    if ((op == "tailcall") || (op == "tailcall.u")) {
        targets.get(xa_air_v_callee_name(xa_air_term_args(term)))
    } else {
        None
    }
}

/// Drop only the truncation-only guard on a fixed scalar target; preserve all real type guards.
pub fn xa_air_opt_h_scalar_tail_term(term: Val, targets: Val) -> Val {
    if ((!term.is_none()) &&
        (xa_air_term_attrs(term) == vec![vec!["ret-guard", "any"]]) &&
        al_truthy(&(xa_air_opt_h_scalar_tail_target(term, targets)))) {
        xa_air_mk_term(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_src(term), None)
    } else {
        term
    }
}

/// Collect only changed blocks so a function with no specialized calls needs no metadata rebuild.
pub fn xa_air_opt_h_known_clo_blks(blocks: Val, b: Val, nb: Val, caller: Val, targets: Val, changes: Val) -> Val {
    if (b >= nb) {
        changes
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let i1 = xa_air_opt_h_known_clo_insts(insts, 0, insts.len(), caller, targets, None, None);
        let t1 = xa_air_opt_h_scalar_tail_term(xa_air_opt_h_known_clo_term(term, caller, targets), targets);
        xa_air_opt_h_known_clo_blks(blocks, al_wrap((b + 1)), nb, caller, targets, if (al_eq(insts, i1) && al_eq(term, t1)) {
            changes
        } else {
            map_put(changes, b, xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), i1, t1, xa_air_blk_attrs(blk)))
        })
    }
}

/// Drop an unused known static closure. M4b materializes it as an address, not a heap allocation.
pub fn xa_air_opt_h_known_clo_dead_p(ins: Val, uses: Val, targets: Val) -> Val {
    if (xa_air_inst_op(ins) == "h.clo.new") {
        if tail(xa_air_inst_args(ins)).is_none() {
            if targets.contains_key(xa_air_v_callee_name(xa_air_inst_args(ins))) {
                xa_air_opt_all_dsts_unused_p(xa_air_inst_dsts(ins), uses)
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

/// Keep every live closure and all potentially allocating captured closures in the rebuilt block.
pub fn xa_air_opt_h_known_clo_live_insts(insts: Val, i: Val, n: Val, uses: Val, targets: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        xa_air_opt_h_known_clo_live_insts(insts, al_wrap((i + 1)), n, uses, targets, if al_truthy(&(xa_air_opt_h_known_clo_dead_p(ins, uses, targets))) {
            acc
        } else {
            cons(ins, acc)
        })
    }
}

/// Remove now-unused static closure materializations only after counting uses across the whole rewritten CFG.
pub fn xa_air_opt_h_known_clo_live_blks(blocks: Val, b: Val, nb: Val, uses: Val, targets: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let next = xa_air_opt_h_known_clo_live_insts(insts, 0, insts.len(), uses, targets, None);
        xa_air_opt_h_known_clo_live_blks(blocks, al_wrap((b + 1)), nb, uses, targets, cons(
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
    }
}

/// Keep the original function when dispatch cannot be made direct.
pub fn xa_air_opt_h_known_clo_fn(fn_: Val, targets: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let changes = xa_air_opt_h_known_clo_blks(blocks, 0, nb, fn_, targets, HashMap::new());
    if (changes.len() == 0) {
        fn_
    } else {
        let rewritten = xa_air_opt_h_merge_blks(blocks, 0, nb, changes, None);
        let uses = xa_air_opt_count_uses_blks(rewritten, 0, nb, HashMap::new());
        xa_air_opt_rebuild_fn(fn_, xa_air_opt_h_known_clo_live_blks(rewritten, 0, nb, uses, targets, None))
    }
}

/// Index closure targets as well as non-variadic scalar direct callees in the current namespace.
pub fn xa_air_opt_h_known_clo_targets(funcs: Val, targets: Val) -> Val {
    if funcs.is_none() {
        targets
    } else {
        let fn_ = head(funcs);
        let rets = xa_air_fn_rets(fn_);
        xa_air_opt_h_known_clo_targets(tail(funcs), if ((rets == vec!["val"]) &&
                (xa_air_fn_caps(fn_) == 0) &&
                (!al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_))))) {
            map_put(targets, xa_air_fn_name(fn_), fn_)
        } else {
            targets
        })
    }
}

/// Apply static dispatch before inlining so newly direct calls can also be spliced.
pub fn xa_air_opt_h_known_clo_fns(funcs: Val, targets: Val, acc: Val) -> Val {
    if funcs.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_known_clo_fns(tail(funcs), targets, cons(xa_air_opt_h_known_clo_fn(head(funcs), targets), acc))
    }
}

/// Specialize static closures among local AIR-H definitions.
pub fn xa_air_opt_h_known_clo_local(funcs: Val) -> Val {
    let targets = xa_air_opt_h_known_clo_targets(funcs, HashMap::new());
    if (targets.len() == 0) {
        funcs
    } else {
        xa_air_opt_h_known_clo_fns(funcs, targets, None)
    }
}

/// Specialize known scalar calls before the existing sequential AIR-H inliner.
pub fn xa_air_opt_h_inline_m4b_fns(funcs: Val, data_kinds: Val) -> Val {
    xa_air_opt_h_inline_local_fns(xa_air_opt_h_known_clo_local(funcs), data_kinds)
}

/// Module-level AIR-H inlining pass, sharing immutable data with every function.
pub fn xa_air_opt_h_inline_mod(hmod: Val) -> Val {
    if (!(pairp(hmod) && al_eq(head(hmod), sym("air-mod")))) {
        hmod
    } else {
        let funcs = xa_air_mod_funcs(hmod);
        let data_kinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(hmod), HashMap::new());
        let nfuns = xa_air_opt_h_inline_local_fns(funcs, data_kinds);
        if al_eq(nfuns, funcs) {
            hmod
        } else {
            xa_air_mk_mod(xa_air_mod_name(hmod), xa_air_mod_data(hmod), nfuns, xa_air_mod_attrs(hmod))
        }
    }
}

/// Public AIR-H Entry Points
/// Maps each non-entry empty passthrough block's name to its jump target, the index that drives
/// passthrough-only threading of empty join wrappers (such as `els_1 -> jump ifj_3`).
pub fn xa_air_opt_h_build_pt_map(blocks: Val, b: Val, nb: Val, pt_m: Val) -> Val {
    if (b >= nb) {
        pt_m
    } else {
        let blk = al_vec_ref(blocks, b);
        let pt = (if (b == 0) { None } else { xa_air_opt_l_passthru_target(blk) });
        xa_air_opt_h_build_pt_map(blocks, al_wrap((b + 1)), nb, (if pt.is_none() { pt_m } else { map_put(pt_m, xa_air_blk_name(blk), pt) }))
    }
}

/// Eliminates trivial empty passthrough blocks in AIR-H before fact narrowing and GVN, so empty join
/// wrappers do not destroy branch facts or GVN availability across short-circuit `(and ...)` / `(or ...)` paths.
pub fn xa_air_opt_h_passthru_core(blocks: Val) -> Val {
    let nb = blocks.len();
    let pt_m = xa_air_opt_h_build_pt_map(blocks, 0, nb, HashMap::new());
    if (pt_m.len() == 0) {
        cons(blocks, None)
    } else {
        xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, HashMap::new(), true, None, None)
    }
}

/// Registers newly appended PRE edge-split blocks into `blkidx` without scanning unchanged blocks.
pub fn xa_air_opt_h_pre_blkidx(blocks: Val, i: Val, nb: Val, blkidx: Val) -> Val {
    if (i >= nb) {
        blkidx
    } else {
        xa_air_opt_h_pre_blkidx(blocks, al_wrap((i + 1)), nb, map_put(blkidx, xa_air_blk_name(al_vec_ref(blocks, i)), i))
    }
}

/// Runs the full AIR-H optimization pipeline on a single function (passthrough cleanup, fact narrowing,
/// GVN + jump threading, read-only PRE on threaded joins, constant folding, pruning, DCE, and iterative
/// refolding over any CFG whose joins lost predecessors until no further branch folds).
pub fn xa_air_opt_h_fn_with_literals(fn_: Val, literals: Val) -> Val {
    let blocks0 = xa_air_fn_blocks(fn_);
    let blkidx0 = xa_air_fn_blkidx(fn_);
    let valtbl0 = xa_air_fn_valtbl(fn_);
    let pt = xa_air_opt_h_passthru_core(blocks0);
    let fr = xa_air_opt_h_facts_with_rpo(head(pt), blkidx0);
    let rr0 = nth(2, fr);
    let nbh = (nth(0, fr)).len();
    let has_hnd = (if (nbh <= 1) { None } else { xa_air_opt_has_handler_p(nth(0, fr), 0, nbh) });
    let gv = xa_air_opt_gvn_jt(nth(0, fr), blkidx0, rr0, true, valtbl0, has_hnd, true);
    let pre = if al_truthy(&(nth(2, gv))) {
        xa_air_opt_h_pre_after_jt(nth(0, gv), blkidx0, valtbl0, has_hnd)
    } else {
        cons(nth(0, gv), None)
    };
    let pre_chg = tail(pre);
    let pre_blks = head(pre);
    let blkidx1 = if (al_truthy(&(pre_chg)) && (pre_blks.len() > nbh)) {
        xa_air_opt_h_pre_blkidx(pre_blks, nbh, pre_blks.len(), blkidx0)
    } else {
        blkidx0
    };
    let gv_rr = (if al_truthy(&(pre_chg)) { None } else { nth(3, gv) });
    let cr = xa_air_opt_h_cfold_with_rpo(pre_blks, blkidx1, (if gv_rr.is_none() { None } else { head(gv_rr) }), literals);
    let pr = xa_air_opt_prune_unreachable_with_rpo(head(cr), blkidx1, (if (al_truthy(&(pre_chg)) || al_truthy(&(tail(cr)))) { None } else { gv_rr }));
    let has_hcase = if (!al_truthy(&(has_hnd))) {
        if ((nth(0, pr)).len() > 1) {
            if (!(al_eq(nth(3, pr), (if gv_rr.is_none() { None } else { head(gv_rr) })))) {
                xa_air_opt_rpo_has_hcase_p(nth(3, pr), nth(0, pr))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let dr = xa_air_opt_dce_after_prune(pr, (if al_truthy(&(has_hnd)) { has_hnd } else { has_hcase }));
    let rf = if (al_truthy(&(tail(pt))) ||
            al_truthy(&(nth(2, gv))) ||
            al_truthy(&(pre_chg)) ||
            al_truthy(&(tail(cr))) ||
            al_truthy(&(nth(2, pr)))) {
        xa_air_opt_h_refold_loop(head(dr), nth(1, pr), al_wrap((head(dr).len() + 2)), None, literals)
    } else {
        None
    };
    if (pairp(rf) && al_truthy(&(nth(1, rf)))) {
        xa_air_opt_rebuild_fn_bi(fn_, nth(0, rf), nth(2, rf))
    } else if (al_truthy(&(tail(pt))) ||
        al_truthy(&(nth(1, fr))) ||
        al_truthy(&(nth(1, gv))) ||
        al_truthy(&(pre_chg)) ||
        al_truthy(&(tail(cr))) ||
        al_truthy(&(nth(2, pr))) ||
        al_truthy(&(tail(dr)))) {
        xa_air_opt_rebuild_fn_bi(fn_, head(dr), nth(1, pr))
    } else {
        fn_
    }
}

/// Optimizes an isolated function without information about the enclosing module's data declarations.
pub fn xa_air_opt_h_fn(fn_: Val) -> Val {
    xa_air_opt_h_fn_with_literals(fn_, None)
}

/// Further AIR-H fact rounds over a CFG that the first round threaded, folded or pruned: a join that lost predecessors
/// gives its parameters the facts of the remaining edge arguments, so type tests that only now became decidable fold,
/// and cfold, pruning and DCE drop their dead tag-dispatch blocks (whose header or field loads on a now statically known
/// kind the AIR verifier rejects). Returns (blocks . changed).
pub fn xa_air_opt_h_refold(blocks: Val, blkidx: Val) -> Val {
    let r = xa_air_opt_h_refold_loop(blocks, blkidx, al_wrap((blocks.len() + 2)), None, None);
    cons(nth(0, r), nth(1, r))
}

/// One refold round (facts, cfold, pruning, DCE), repeated while its cfold turns a `br` into a `jump` (pruning only
/// follows such a fold): a join that fold strips of a predecessor gets its new facts from the next round's fact pass.
/// Each repeat removes a `br`, so the rounds stay below the block count `fuel` starts from and reach the fixed point.
/// Returns (blocks changed blkidx), `chg` saying an earlier round changed them and `blkidx` indexing the result.
pub fn xa_air_opt_h_refold_loop(blocks: Val, blkidx: Val, fuel: i64, chg: Val, literals: Val) -> Val {
    let fr = xa_air_opt_h_facts_with_rpo(blocks, blkidx);
    let rr = nth(2, fr);
    if (nth(1, fr)).is_none() {
        vec![blocks, chg, blkidx]
    } else {
        let fb = nth(0, fr);
        let cr = xa_air_opt_h_cfold_with_rpo(fb, blkidx, (if rr.is_none() { None } else { head(rr) }), literals);
        let pr = xa_air_opt_prune_unreachable_with_rpo(head(cr), blkidx, (if al_truthy(&(tail(cr))) { None } else { rr }));
        let dr = xa_air_opt_dce_with_rpo(nth(0, pr), nth(1, pr), nth(3, pr));
        if ((fuel > 0) &&
            (al_truthy(&(nth(2, pr))) ||
                (al_truthy(&(tail(cr))) && al_truthy(&(xa_air_opt_h_term_folded_p(fb, head(cr), 0, fb.len())))))) {
            xa_air_opt_h_refold_loop(head(dr), nth(1, pr), al_wrap((fuel - 1)), true, literals)
        } else {
            vec![head(dr), true, nth(1, pr)]
        }
    }
}

/// Tests whether AIR-H constant folding turned a terminator of blocks `b`..`nb`-1 into a jump: cfold keeps every
/// terminator it does not fold `eq` to the one it read, so an identity change marks a removed CFG edge.
pub fn xa_air_opt_h_term_folded_p(old: Val, new: Val, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else if (!(al_eq(xa_air_blk_term(al_vec_ref(old, b)), xa_air_blk_term(al_vec_ref(new, b))))) {
        true
    } else {
        xa_air_opt_h_term_folded_p(old, new, al_wrap((b + 1)), nb)
    }
}

/// Applies the per-function AIR-H optimization pipeline across a module's function list.
pub fn xa_air_opt_h_fns_loop(fns: Val, literals: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_h_fns_loop(tail(fns), literals, cons(xa_air_opt_h_fn_with_literals(head(fns), literals), acc))
    }
}

/// Runs the AIR-H module optimization pipeline: optional inlining, per-function passes, a second inline+cfold
/// round so freshly-folded constants (such as devirted tailcalls now returning a `h.const (data vec_N)` leaf
/// through a 1-block pure ADT constructor) can further propagate, and an effect fixpoint.
pub fn xa_air_opt_h_mod_opts(hmod: Val, no_inline_p: Val) -> Val {
    if (!(pairp(hmod) && al_eq(head(hmod), sym("air-mod")))) {
        xa_air_err("xa-air-opt-h-mod: expected air-mod record")
    } else {
        let kinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(hmod), HashMap::new());
        let literals = kinds.get(sym("literal-vecs"));
        let hmod1 = (if al_truthy(&(no_inline_p)) { hmod } else { xa_air_opt_h_inline_mod(hmod) });
        let fns1 = xa_air_opt_h_fns_loop(xa_air_mod_funcs(hmod1), literals, None);
        let hmod2 = if al_truthy(&(no_inline_p)) {
            hmod1
        } else {
            xa_air_opt_h_inline_mod(xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), fns1, xa_air_mod_attrs(hmod1)))
        };
        let fns2 = if al_truthy(&(no_inline_p)) {
            fns1
        } else {
            xa_air_opt_h_fns_loop(xa_air_mod_funcs(hmod2), literals, None)
        };
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod2), "privileged");
        let fns = xa_air_l_fix_effects_opts(fns2, priv_p);
        xa_air_ok(xa_air_mk_mod(xa_air_mod_name(hmod2), xa_air_mod_data(hmod2), fns, xa_air_mod_attrs(hmod2)))
    }
}

/// Public AIR-H module optimizer entry point with bounded inlining enabled.
pub fn xa_air_opt_h_mod(hmod: Val) -> Val {
    xa_air_opt_h_mod_opts(hmod, None)
}

/// Tag-0 & constant-i64 helpers
/// Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
pub fn xa_air_opt_l_op_tag0_p(opnd: Val, tag0_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            (al_mod(nth(1, opnd), 8) == 0)
        } else if al_eq(tag, sym("var")) {
            tag0_m.contains_key(nth(1, opnd))
        } else {
            None
        }
    }
}

/// Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
pub fn xa_air_opt_u64_pow2_exp_loop(n: Val, p: Val, k: Val) -> Val {
    if (k > 63) {
        -1
    } else if (n == p) {
        k
    } else if (n < p) {
        -1
    } else {
        xa_air_opt_u64_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))
    }
}

/// Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
pub fn xa_air_opt_u64_pow2_exp(n: Val) -> Val {
    if ((!numberp(n)) || f64p(n) || (n < 2)) {
        -1
    } else {
        xa_air_opt_u64_pow2_exp_loop(n, 2, 1)
    }
}

/// Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
pub fn xa_air_opt_ceil_log2_pair(d: Val, p: Val, k: Val) -> Val {
    if (d < p) {
        cons(k, p)
    } else {
        xa_air_opt_ceil_log2_pair(d, (p * 2), al_wrap((k + 1)))
    }
}

/// Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
pub fn xa_air_opt_u64_wrap(n: Val) -> Val {
    if (n < 0) {
        (n + 18446744073709551616i128)
    } else {
        n
    }
}

/// Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
pub fn xa_air_opt_i64_wrap(n: Val) -> Val {
    if (n >= 9223372036854775808i128) {
        (n - 18446744073709551616i128)
    } else {
        n
    }
}

/// Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
pub fn xa_air_opt_fresh_var(pfx: Val, id: Val, valtbl: Val) -> Val {
    let cand = concat(pfx, number_to_string(id));
    if ((!valtbl.is_none()) && valtbl.contains_key(cand)) {
        xa_air_opt_fresh_var(pfx, al_wrap((id + 1)), valtbl)
    } else {
        cons(cand, al_wrap((id + 1)))
    }
}

/// Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
pub fn xa_air_opt_val_kind(opnd: Val, def_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-nil")) {
            sym("k-nil")
        } else if (al_eq(tag, sym("imm-t")) ||
            al_eq(tag, sym("imm-sym")) ||
            al_eq(tag, sym("imm-i")) ||
            al_eq(tag, sym("imm-f")) ||
            al_eq(tag, sym("imm-str")) ||
            al_eq(tag, sym("imm-data"))) {
            sym("k-non-nil")
        } else if al_eq(tag, sym("var")) {
            let d = def_m.get(nth(1, opnd));
            if d.is_none() {
                None
            } else if al_eq(head(d), sym("const-nil")) {
                sym("k-nil")
            } else if (al_eq(head(d), sym("const-fix")) ||
                al_eq(head(d), sym("const-non-nil")) ||
                al_eq(head(d), sym("fix-word"))) {
                sym("k-non-nil")
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
pub fn xa_air_opt_match_eq7_var(opstr: Val, args: Val) -> Val {
    if (((opstr == "l.eq") || (opstr == "l.ne")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        tail(tail(args)).is_none()) {
        let a0 = nth(0, args);
        let a1 = nth(1, args);
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
            (xa_air_v_op_arg1(a1) == 7)) {
            xa_air_v_op_arg1(a0)
        } else if (al_eq(xa_air_v_op_tag(a1), sym("var")) &&
            al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
            (xa_air_v_op_arg1(a0) == 7)) {
            xa_air_v_op_arg1(a1)
        } else {
            None
        }
    } else {
        None
    }
}

/// Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
pub fn xa_air_opt_l_op_const_i64(opnd: Val, ci64_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            cons(true, nth(1, opnd))
        } else if al_eq(tag, sym("var")) {
            xa_sb_get(nth(1, opnd), ci64_m)
        } else {
            None
        }
    }
}

/// Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops when inputs and results fit in 61-bit fixnums.
pub fn xa_air_opt_l_eval_bin(opstr: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(&(xa_air_l_fixnum_fits(a))) && al_truthy(&(xa_air_l_fixnum_fits(b))))) {
        None
    } else if (opstr == "l.add") {
        let r = (a + b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.sub") {
        let r = (a - b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.mul") {
        let r = (a * b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.and") {
        cons(true, (a & b))
    } else if (opstr == "l.or") {
        cons(true, (a | b))
    } else if (opstr == "l.xor") {
        cons(true, (a ^ b))
    } else if (opstr == "l.sar") {
        cons(true, (a >> (b & 63)))
    } else if (opstr == "l.shr") {
        if (a >= 0) {
            cons(true, (a >> (b & 63)))
        } else {
            None
        }
    } else if (opstr == "l.shl") {
        let s = (b & 63);
        if (s == 0) {
            cons(true, a)
        } else if (a == 0) {
            cons(true, 0)
        } else if (s > 60) {
            None
        } else {
            let r = (a * xa_air_opt_pow2_val(s, 1));
            if al_truthy(&(xa_air_l_fixnum_fits(r))) {
                cons(true, r)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
pub fn xa_air_opt_l_eval_cmp(opstr: Val, a: Val, b: Val) -> Val {
    if (opstr == "l.eq") {
        cons(true, (a == b))
    } else if (opstr == "l.ne") {
        cons(true, (!(a == b)))
    } else if (opstr == "l.lt") {
        cons(true, (a < b))
    } else if (opstr == "l.le") {
        cons(true, (a <= b))
    } else if (opstr == "l.gt") {
        cons(true, (a > b))
    } else if (opstr == "l.ge") {
        cons(true, (a >= b))
    } else if (opstr == "l.ult") {
        cons(true, xa_air_opt_u64_lt(a, b))
    } else if (opstr == "l.ule") {
        cons(true, (if (a == b) { true } else { xa_air_opt_u64_lt(a, b) }))
    } else if (opstr == "l.ugt") {
        cons(true, xa_air_opt_u64_lt(b, a))
    } else if (opstr == "l.uge") {
        cons(true, (if (a == b) { true } else { xa_air_opt_u64_lt(b, a) }))
    } else {
        None
    }
}

/// Returns the static boolean truth value for reflexive integer comparisons (x op x).
pub fn xa_air_opt_l_same_cmp_truth(opstr: Val) -> Val {
    if ((opstr == "l.eq") ||
        (opstr == "l.le") ||
        (opstr == "l.ge") ||
        (opstr == "l.ule") ||
        (opstr == "l.uge")) {
        cons(true, true)
    } else if ((opstr == "l.ne") ||
        (opstr == "l.lt") ||
        (opstr == "l.gt") ||
        (opstr == "l.ult") ||
        (opstr == "l.ugt")) {
        cons(true, None)
    } else {
        None
    }
}

/// Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
pub fn xa_air_opt_l_b1_fold_inst(dsts: Val, src: Val, attrs: Val, truth_p: Val) -> Val {
    let rhs = if al_truthy(&(truth_p)) {
        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]]
    } else {
        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]]
    };
    xa_air_mk_inst(dsts, "l.eq", rhs, None, src, attrs)
}

/// Checks whether a val operand carries the "fix" fact, fast-pathing direct valtbl entries without map allocation.
pub fn xa_air_opt_l_val_has_fix_p(opnd: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let vn = xa_air_v_op_arg1(opnd);
        let ent = xa_air_v_val_entry(vn, valtbl);
        if ent.is_none() {
            None
        } else if al_truthy(&(xa_air_v_has_fact_p(nth(2, ent), "fix"))) {
            true
        } else {
            let op0 = nth(5, ent);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            if ((op == "h.refine") || (op == "h.check")) {
                xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, HashMap::new(), 0)
            } else {
                None
            }
        }
    }
}

/// Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
pub fn xa_air_opt_l_bin_op_p(opstr: Val) -> Val {
    if ((opstr.len() < 3) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        let c2 = al_at(opstr, 2);
        if (c2 == 97) {
            ((opstr == "l.add") || (opstr == "l.and"))
        } else if (c2 == 109) {
            (opstr == "l.mul")
        } else if (c2 == 111) {
            (opstr == "l.or")
        } else if (c2 == 115) {
            ((opstr == "l.sub") || ((opstr == "l.shl") || ((opstr == "l.sar") || (opstr == "l.shr"))))
        } else if (c2 == 120) {
            (opstr == "l.xor")
        } else {
            None
        }
    }
}

/// Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
pub fn xa_air_opt_l_cmp_op_p(opstr: Val) -> Val {
    if ((opstr.len() < 3) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        let c2 = al_at(opstr, 2);
        if (c2 == 101) {
            (opstr == "l.eq")
        } else if (c2 == 103) {
            ((opstr == "l.gt") || (opstr == "l.ge"))
        } else if (c2 == 108) {
            ((opstr == "l.lt") || (opstr == "l.le"))
        } else if (c2 == 110) {
            (opstr == "l.ne")
        } else if (c2 == 117) {
            ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
        } else {
            None
        }
    }
}

/// Identify comparison results that the native backends already materialize as full-width 0 or 1.
pub fn xa_air_opt_l_cmp_result_p(op: Val, valtbl: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        {
            let def_op = (nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl))).to_string();
            al_or(xa_air_opt_l_cmp_op_p(def_op), || (def_op == "l.fcmp"))
        }
    } else {
        None
    }
}

/// Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
/// including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
pub fn xa_air_opt_l_unmask_shift_count(op: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        op
    } else {
        let ent = xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl);
        if (!((nth(5, ent)).to_string() == "l.and")) {
            op
        } else {
            let blk = xa_air_v_blk_at(blocks, nth(3, ent));
            let ins = xa_air_v_inst_at(xa_air_blk_insts(blk), nth(4, ent));
            let args = xa_air_inst_args(ins);
            let a = nth(0, args);
            let b = nth(1, args);
            if (a == vec![sym("imm-i"), 63]) {
                b
            } else if (b == vec![sym("imm-i"), 63]) {
                a
            } else {
                op
            }
        }
    }
}

/// Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
pub fn xa_air_opt_remove_nearby_block(ord: Val, bid: Val, budget: Val, prefix: Val) -> Val {
    if (ord.is_none() || (budget == 0)) {
        None
    } else if (head(ord) == bid) {
        cons(true, xa_rev_prepend(prefix, tail(ord)))
    } else {
        xa_air_opt_remove_nearby_block(tail(ord), bid, al_wrap((budget - 1)), cons(head(ord), prefix))
    }
}

/// Recognize a hot single-block loop whose body can fall through to the condition.
/// Leave the exit immediately after the condition so the only loop branch is the backedge.
pub fn xa_air_opt_loop_layout_body(head_2: Val, ord: Val, blks: Val, bmap: Val) -> Val {
    let term = xa_air_blk_term(head_2);
    let args = xa_air_term_args(term);
    let take = nth(1, args);
    if ((xa_air_term_op(term).to_string() == "br") && xa_air_v_op_arg2(take).is_none()) {
        let body_id = bmap.get(xa_air_v_op_arg1(take));
        let exit_id = bmap.get(xa_air_v_op_arg1(nth(2, args)));
        let rest = if (body_id.is_none() || (body_id == 0)) {
            None
        } else {
            xa_air_opt_remove_nearby_block(ord, body_id, 8, None)
        };
        if (pairp(tail(rest)) && (head(tail(rest)) == exit_id)) {
            let body = xa_air_v_blk_at(blks, body_id);
            let attrs = xa_air_blk_attrs(body);
            let back = xa_air_blk_term(body);
            if (xa_air_blk_params(body).is_none() &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cold"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-header"))))) &&
                (xa_air_term_op(back).to_string() == "jump") &&
                (xa_air_v_op_arg1(head(xa_air_term_args(back))) == xa_air_blk_name(head_2))) {
                cons(body_id, tail(rest))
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

/// Rotate native block layout while leaving every CFG edge and its copies in place.
/// Record new loop-body alignment in the returned map for the x86-64 emitter.
pub fn xa_air_opt_loop_layout(ord: Val, blks: Val, bmap: Val, acc: Val, align_m: Val) -> Val {
    if ord.is_none() {
        cons(reverse(acc), align_m)
    } else {
        let bid = head(ord);
        let blk = xa_air_v_blk_at(blks, bid);
        let attrs = xa_air_blk_attrs(blk);
        let rot = if ((bid > 0) &&
                pairp(attrs) &&
                al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-header"))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cold"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler")))))) {
            xa_air_opt_loop_layout_body(blk, tail(ord), blks, bmap)
        } else {
            None
        };
        if rot.is_none() {
            xa_air_opt_loop_layout(tail(ord), blks, bmap, cons(bid, acc), align_m)
        } else {
            let m = (if align_m.is_none() { HashMap::new() } else { align_m });
            xa_air_opt_loop_layout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), map_put(map_put(m, bid, sym("head")), head(rot), sym("body")))
        }
    }
}

/// Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
pub fn xa_air_opt_l_fact_fit61_p(f: Val) -> Val {
    if (f == "fix") {
        true
    } else if (pairp(f) && (head(f) == "range") && pairp(tail(f)) && pairp(tail(tail(f)))) {
        if al_truthy(&(xa_air_l_fixnum_fits(nth(1, f)))) {
            xa_air_l_fixnum_fits(nth(2, f))
        } else {
            None
        }
    } else {
        None
    }
}

/// Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
pub fn xa_air_opt_l_facts_fit61_p(flist: Val) -> Val {
    if flist.is_none() {
        None
    } else if al_truthy(&(xa_air_opt_l_fact_fit61_p(head(flist)))) {
        true
    } else {
        xa_air_opt_l_facts_fit61_p(tail(flist))
    }
}

/// Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
pub fn xa_air_opt_l_op_fit61_p(opnd: Val, fit61_m: Val, valtbl: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            xa_air_l_fixnum_fits(nth(1, opnd))
        } else if al_eq(tag, sym("var")) {
            let vn = nth(1, opnd);
            if fit61_m.contains_key(vn) {
                true
            } else {
                xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(vn, valtbl))
            }
        } else {
            None
        }
    }
}

/// Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
pub fn xa_air_opt_l_sr_kills_mem_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    if info.is_none() {
        true
    } else {
        let eff = xa_air_opt_inst_eff_with_info(ins, info);
        al_or(
            xa_air_v_any_call_op_p(opstr),
            || (
                (opstr == "h.mv.call") ||
                (
                    (opstr == "l.alloc.fill") ||
                    (
                        (opstr == "l.store") ||
                        (
                            (opstr == "l.storex") ||
                            (
                                (opstr == "l.store.wb") ||
                                (
                                    (opstr == "l.store.rel") ||
                                    (
                                        (opstr == "l.store.sc") ||
                                        (
                                            (opstr == "l.memcpy") ||
                                            (
                                                (opstr == "l.memset") ||
                                                (
                                                    (opstr == "l.tc.store") ||
                                                    (
                                                        (opstr == "v.store") ||
                                                        (
                                                            (opstr == "l.cas") ||
                                                            (
                                                                (opstr == "l.xchg") ||
                                                                (
                                                                    (opstr == "l.xadd") ||
                                                                    (
                                                                        (opstr == "l.sys") ||
                                                                        (
                                                                            (opstr == "h.arena.enter") ||
                                                                            (
                                                                                (opstr == "h.arena.exit") ||
                                                                                (
                                                                                    (opstr == "h.catch.enter") ||
                                                                                    ((opstr == "h.catch.exit") || ((!(opstr == "l.alloc")) && (!((eff & 130) == 0))))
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
    }
}

/// Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
pub fn xa_air_opt_l_match_tag_valbits(x_op: Val, def_m: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(x_op), sym("var")))) {
        None
    } else {
        let dx = def_m.get(xa_air_v_op_arg1(x_op));
        if ((!dx.is_none()) &&
            al_eq(head(dx), sym("val-bits")) &&
            al_eq(xa_air_v_op_tag(nth(1, dx)), sym("var"))) {
            let dv = def_m.get(xa_air_v_op_arg1(nth(1, dx)));
            if ((!dv.is_none()) && al_eq(head(dv), sym("tag"))) {
                cons(true, nth(2, dv))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
pub fn xa_air_opt_l_match_add_imm(opstr: Val, a0: Val, a1: Val, ca: Val, cb: Val, def_m: Val) -> Val {
    if (((opstr == "l.add") || (opstr == "l.sub")) &&
        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        (!cb.is_none()) &&
        numberp(tail(cb)) &&
        (!f64p(tail(cb)))) {
        let da = def_m.get(xa_air_v_op_arg1(a0));
        if ((!da.is_none()) && al_eq(head(da), sym("add-imm"))) {
            let d1 = nth(2, da);
            let k2 = tail(cb);
            let comb = (if (opstr == "l.add") { (d1 + k2) } else { (d1 - k2) });
            if ((comb >= -2147483648) && (comb <= 2147483647)) {
                vec![nth(1, da), comb]
            } else {
                None
            }
        } else {
            None
        }
    } else if ((opstr == "l.add") &&
        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (!ca.is_none()) &&
        numberp(tail(ca)) &&
        (!f64p(tail(ca)))) {
        let db = def_m.get(xa_air_v_op_arg1(a1));
        if ((!db.is_none()) && al_eq(head(db), sym("add-imm"))) {
            let comb = (nth(2, db) + tail(ca));
            if ((comb >= -2147483648) && (comb <= 2147483647)) {
                vec![nth(1, db), comb]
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

/// Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
pub fn xa_air_opt_l_match_f64_load(args: Val, valtbl: Val, def_m: Val, fstore_m: Val) -> Val {
    let mops = xa_air_v_mem_operands(args);
    let mty = nth(0, mops);
    let base_op = nth(1, mops);
    let off_op = nth(2, mops);
    if ((mty.is_none() || (mty.to_string() == "f64")) &&
        al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
        al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))) {
        let bname = xa_air_v_op_arg1(base_op);
        let loff = xa_air_v_op_arg1(off_op);
        let dh = fstore_m.get(bname);
        if ((!dh.is_none()) && (loff == head(dh))) {
            tail(dh)
        } else {
            let dv = def_m.get(bname);
            if ((!dv.is_none()) &&
                al_eq(head(dv), sym("tag")) &&
                al_eq(xa_air_v_op_tag(nth(1, dv)), sym("var"))) {
                let th = fstore_m.get(xa_air_v_op_arg1(nth(1, dv)));
                if ((!th.is_none()) && ((loff + nth(2, dv)) == head(th))) {
                    tail(th)
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
pub fn xa_air_opt_l_update_fstore(args: Val, valtbl: Val, alloc_m: Val) -> Val {
    if alloc_m.is_none() {
        None
    } else {
        let mops = xa_air_v_mem_operands(args);
        let mty = nth(0, mops);
        let base_op = nth(1, mops);
        let off_op = nth(2, mops);
        let val_op = nth(3, mops);
        if ((mty.is_none() || (mty.to_string() == "f64")) &&
            (!val_op.is_none()) &&
            ((xa_air_v_op_type(val_op, valtbl)).to_string() == "f64") &&
            al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
            al_eq(xa_air_v_op_tag(off_op), sym("imm-i")) &&
            alloc_m.contains_key(xa_air_v_op_arg1(base_op))) {
            map_put(HashMap::new(), xa_air_v_op_arg1(base_op), cons(xa_air_v_op_arg1(off_op), val_op))
        } else {
            None
        }
    }
}

/// Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
pub fn xa_air_opt_l_copy_to_op(d0: Val, rep_op: Val, d0ty: Val, valtbl: Val, tag0_m: Val, ci64_m: Val, def_m: Val, fit61_m: Val, subst: Val) -> Val {
    let is_var = al_eq(xa_air_v_op_tag(rep_op), sym("var"));
    let same_ty = if al_truthy(&(is_var)) {
        ((xa_air_v_op_type(rep_op, valtbl)).to_string() == d0ty)
    } else {
        None
    };
    let is_i64_imm = ((d0ty == "i64") && al_eq(xa_air_v_op_tag(rep_op), sym("imm-i")));
    let is_f64_imm = ((d0ty == "f64") && al_eq(xa_air_v_op_tag(rep_op), sym("imm-f")));
    let can_subst = if al_truthy(&(same_ty)) {
        same_ty
    } else {
        (if al_truthy(&(is_i64_imm)) { is_i64_imm } else { is_f64_imm })
    };
    let nsubst = (if al_truthy(&(can_subst)) { map_put(subst, d0, rep_op) } else { subst });
    let ntag0 = if ((d0ty == "i64") && al_truthy(&(xa_air_opt_l_op_tag0_p(rep_op, tag0_m)))) {
        map_put(tag0_m, d0, true)
    } else {
        tag0_m
    };
    let rc = xa_air_opt_l_op_const_i64(rep_op, ci64_m);
    let nci64 = (if ((d0ty == "i64") && (!rc.is_none())) { map_put(ci64_m, d0, tail(rc)) } else { ci64_m });
    let ndef = if al_truthy(&(is_var)) {
        {
            let d = def_m.get(xa_air_v_op_arg1(rep_op));
            if d.is_none() {
                def_m
            } else {
                map_put(def_m, d0, d)
            }
        }
    } else {
        def_m
    };
    let nfit = if ((d0ty == "i64") && al_truthy(&(xa_air_opt_l_op_fit61_p(rep_op, fit61_m, valtbl)))) {
        map_put(fit61_m, d0, true)
    } else {
        fit61_m
    };
    vec![nsubst, ntag0, nci64, ndef, nfit]
}

/// Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
/// l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
pub fn xa_air_opt_l_emit_udivrem_sr(is_rem: Val, dsts: Val, a0: Val, d: Val, facts: Val, src: Val, attrs: Val, valtbl: Val, tmp_id: Val, acc: Val) -> Val {
    let p2k = xa_air_opt_u64_pow2_exp(d);
    if (p2k >= 1) {
        let nins = if al_truthy(&(is_rem)) {
            xa_air_mk_inst(dsts, "l.and", vec![a0, vec![sym("imm-i"), (d - 1)]], facts, src, attrs)
        } else {
            xa_air_mk_inst(dsts, "l.shr", vec![a0, vec![sym("imm-i"), p2k]], facts, src, attrs)
        };
        cons(cons(nins, acc), tmp_id)
    } else {
        let lp = xa_air_opt_ceil_log2_pair(d, 2, 1);
        let l = head(lp);
        let p_l = tail(lp);
        let s = al_wrap((l - 1));
        let p_s = al_div(p_l, 2);
        let w64 = 18446744073709551616i128;
        let p64s = (w64 * p_s);
        let r2 = (d - al_mod(p64s, d));
        let nworst = ((w64 - 1) - al_mod(w64, d));
        let use_2op = ((nworst * r2) < p64s);
        let qr = if al_truthy(&(is_rem)) {
            xa_air_opt_fresh_var("_sr_q_", tmp_id, valtbl)
        } else {
            cons(None, tmp_id)
        };
        let qv = head(qr);
        let id1 = tail(qr);
        let q_dsts = (if al_truthy(&(is_rem)) { vec![vec![qv, "i64"]] } else { dsts });
        let q_facts = (if al_truthy(&(is_rem)) { None } else { facts });
        let q_attrs = (if al_truthy(&(is_rem)) { None } else { attrs });
        let qres = if al_truthy(&(use_2op)) {
            {
                let m2 = (al_div(p64s, d) + 1);
                let tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
                let t1 = head(tr1);
                let id2 = tail(tr1);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.umulh", vec![a0, vec![sym("imm-i"), m2]], None, src, None);
                let i2 = xa_air_mk_inst(
                    q_dsts,
                    "l.shr",
                    vec![vec![sym("var"), t1], vec![sym("imm-i"), s]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i2, cons(i1, acc)), id2)
            }
        } else {
            {
                let m1 = (al_div((w64 * (p_l - d)), d) + 1);
                let tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_t_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let tr3 = xa_air_opt_fresh_var("_sr_t_", tail(tr2), valtbl);
                let t3 = head(tr3);
                let tr4 = xa_air_opt_fresh_var("_sr_t_", tail(tr3), valtbl);
                let t4 = head(tr4);
                let id2 = tail(tr4);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.umulh", vec![a0, vec![sym("imm-i"), m1]], None, src, None);
                let i2 = xa_air_mk_inst(vec![vec![t2, "i64"]], "l.sub", vec![a0, vec![sym("var"), t1]], None, src, None);
                let i3 = xa_air_mk_inst(
                    vec![vec![t3, "i64"]],
                    "l.shr",
                    vec![vec![sym("var"), t2], vec![sym("imm-i"), 1]],
                    None,
                    src,
                    None
                );
                let i4 = xa_air_mk_inst(
                    vec![vec![t4, "i64"]],
                    "l.add",
                    vec![vec![sym("var"), t1], vec![sym("var"), t3]],
                    None,
                    src,
                    None
                );
                let i5 = xa_air_mk_inst(
                    q_dsts,
                    "l.shr",
                    vec![vec![sym("var"), t4], vec![sym("imm-i"), s]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2)
            }
        };
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_qd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.mul",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), d]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    }
}

/// Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
pub fn xa_air_opt_sdiv_magic_loop(d: Val, anc: Val, p: Val, p2: Val) -> Val {
    let r = al_mod(p2, d);
    let e = (d - r);
    if ((p >= 127) || ((e * anc) < p2)) {
        cons(al_wrap((p - 64)), al_div((p2 + e), d))
    } else {
        xa_air_opt_sdiv_magic_loop(d, anc, al_wrap((p + 1)), (p2 * 2))
    }
}

/// Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
pub fn xa_air_opt_sdiv_magic(d: Val) -> Val {
    let h = 9223372036854775808i128;
    let anc = ((h - 1) - al_mod(h, d));
    xa_air_opt_sdiv_magic_loop(d, anc, 64, 18446744073709551616i128)
}

/// Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
pub fn xa_air_opt_trunc_sdiv(a: Val, d: Val) -> Val {
    if (a >= 0) {
        al_div(a, d)
    } else {
        (0 - al_div((0 - a), d))
    }
}

/// Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
pub fn xa_air_opt_trunc_srem(a: Val, d: Val) -> Val {
    if (a >= 0) {
        al_mod(a, d)
    } else {
        (0 - al_mod((0 - a), d))
    }
}

/// Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
/// sign-correction sequences (with a - q*d subtraction for remainder).
pub fn xa_air_opt_l_emit_sdivrem_sr(is_rem: Val, dsts: Val, a0: Val, d: Val, facts: Val, src: Val, attrs: Val, valtbl: Val, tmp_id: Val, acc: Val) -> Val {
    let p2k = xa_air_opt_u64_pow2_exp(d);
    let qr = if al_truthy(&(is_rem)) {
        xa_air_opt_fresh_var("_sr_sq_", tmp_id, valtbl)
    } else {
        cons(None, tmp_id)
    };
    let qv = head(qr);
    let id1 = tail(qr);
    let q_dsts = (if al_truthy(&(is_rem)) { vec![vec![qv, "i64"]] } else { dsts });
    let q_facts = (if al_truthy(&(is_rem)) { None } else { facts });
    let q_attrs = (if al_truthy(&(is_rem)) { None } else { attrs });
    if (p2k >= 1) {
        let qres = if (p2k == 1) {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let id2 = tail(tr2);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.shr", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
                let i2 = xa_air_mk_inst(vec![vec![t2, "i64"]], "l.add", vec![a0, vec![sym("var"), t1]], None, src, None);
                let i3 = xa_air_mk_inst(
                    q_dsts,
                    "l.sar",
                    vec![vec![sym("var"), t2], vec![sym("imm-i"), 1]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i3, cons(i2, cons(i1, acc))), id2)
            }
        } else {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let tr3 = xa_air_opt_fresh_var("_sr_st_", tail(tr2), valtbl);
                let t3 = head(tr3);
                let id2 = tail(tr3);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.sar", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
                let i2 = xa_air_mk_inst(
                    vec![vec![t2, "i64"]],
                    "l.shr",
                    vec![vec![sym("var"), t1], vec![sym("imm-i"), al_wrap((64 - p2k))]],
                    None,
                    src,
                    None
                );
                let i3 = xa_air_mk_inst(vec![vec![t3, "i64"]], "l.add", vec![a0, vec![sym("var"), t2]], None, src, None);
                let i4 = xa_air_mk_inst(
                    q_dsts,
                    "l.sar",
                    vec![vec![sym("var"), t3], vec![sym("imm-i"), p2k]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2)
            }
        };
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.shl",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), p2k]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    } else {
        let mg = xa_air_opt_sdiv_magic(d);
        let s = head(mg);
        let ms = xa_air_opt_i64_wrap(tail(mg));
        let tr0 = xa_air_opt_fresh_var("_sr_sm_", id1, valtbl);
        let t0 = head(tr0);
        let id2 = tail(tr0);
        let i0 = xa_air_mk_inst(vec![vec![t0, "i64"]], "l.mulh", vec![a0, vec![sym("imm-i"), ms]], None, src, None);
        let acc0 = cons(i0, acc);
        let fix_pair = if (ms < 0) {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_sm_", id2, valtbl);
                let t1 = head(tr1);
                let ia = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.add", vec![vec![sym("var"), t0], a0], None, src, None);
                vec![t1, cons(ia, acc0), tail(tr1)]
            }
        } else {
            vec![t0, acc0, id2]
        };
        let v1 = nth(0, fix_pair);
        let acc1 = nth(1, fix_pair);
        let id3 = nth(2, fix_pair);
        let sh_pair = if (s > 0) {
            {
                let tr2 = xa_air_opt_fresh_var("_sr_sm_", id3, valtbl);
                let t2 = head(tr2);
                let ish = xa_air_mk_inst(
                    vec![vec![t2, "i64"]],
                    "l.sar",
                    vec![vec![sym("var"), v1], vec![sym("imm-i"), s]],
                    None,
                    src,
                    None
                );
                vec![t2, cons(ish, acc1), tail(tr2)]
            }
        } else {
            vec![v1, acc1, id3]
        };
        let v2 = nth(0, sh_pair);
        let acc2 = nth(1, sh_pair);
        let id4 = nth(2, sh_pair);
        let trs = xa_air_opt_fresh_var("_sr_ss_", id4, valtbl);
        let ts = head(trs);
        let id5 = tail(trs);
        let isgn = xa_air_mk_inst(vec![vec![ts, "i64"]], "l.shr", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
        let iq = xa_air_mk_inst(
            q_dsts,
            "l.add",
            vec![vec![sym("var"), v2], vec![sym("var"), ts]],
            q_facts,
            src,
            q_attrs
        );
        let qres = cons(cons(iq, cons(isgn, acc2)), id5);
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.mul",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), d]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    }
}

/// Finds the b1 underlying an i64 zero-extension tested against a bit constant.
pub fn xa_air_opt_l_match_zext_b1(op: Val, a: Val, b: Val, ca: Val, cb: Val, def_m: Val) -> Val {
    if ((op == "l.eq") || (op == "l.ne")) {
        let rhs_const = ((!cb.is_none()) && al_eq(xa_air_v_op_tag(a), sym("var")));
        let lhs_const = ((!ca.is_none()) && al_eq(xa_air_v_op_tag(b), sym("var")));
        let d = (if al_truthy(&(rhs_const)) { def_m.get(xa_air_v_op_arg1(a)) } else { (if al_truthy(&(lhs_const)) { def_m.get(xa_air_v_op_arg1(b)) } else { None }) });
        let k = (if al_truthy(&(rhs_const)) { cb } else { ca });
        if (pairp(d) &&
            al_eq(head(d), sym("zext-b1")) &&
            (!k.is_none()) &&
            ((tail(k) == 0) || (tail(k) == 1))) {
            cons(nth(1, d), al_eq((op == "l.eq"), (tail(k) == 1)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
pub fn xa_air_opt_l_sr_acc(insts: Val, i: Val, ins: Val, acc: Val, chg: Val, new_chg: Val) -> Val {
    if al_truthy(&(chg)) {
        cons(ins, acc)
    } else if al_truthy(&(new_chg)) {
        cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None))
    } else {
        None
    }
}

/// Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
/// tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
// local
fn xa_air_opt_l_sr_insts(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext: Val, tmp_id: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }),
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            def_m,
            subst,
            nth(0, ext),
            tmp_id,
            chg,
            ((!(nth(1, ext)).is_none()) && (nth(1, ext)).contains_key("__hcase__"))
        ]
    } else {
        let orig = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, subst) });
        let sub_chg = (!(al_eq(ins, orig)));
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts = (if pairp(ia) { head(ia) } else { None });
        let ib = (if pairp(ia) { tail(ia) } else { None });
        let iop = (if pairp(ib) { head(ib) } else { None });
        let ic = (if pairp(ib) { tail(ib) } else { None });
        let iargs = (if pairp(ic) { head(ic) } else { None });
        let id = (if pairp(ic) { tail(ic) } else { None });
        let ifacts = (if pairp(id) { head(id) } else { None });
        let ie = (if pairp(id) { tail(id) } else { None });
        let isrc = (if pairp(ie) { head(ie) } else { None });
        let ig = (if pairp(ie) { tail(ie) } else { None });
        let iattrs = (if pairp(ig) { head(ig) } else { None });
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        let fit61_m = nth(0, ext);
        let alloc_m = nth(1, ext);
        let fstore_m = nth(2, ext);
        if (!stringp(d0)) {
            let op = iop;
            let opstr = (if stringp(op) { op } else { op.to_string() });
            let nalloc = if (opstr == "h.case") {
                map_put((if alloc_m.is_none() { HashMap::new() } else { alloc_m }), "__hcase__", true)
            } else {
                alloc_m
            };
            let nfstore = (if (opstr == "l.store") { xa_air_opt_l_update_fstore(iargs, valtbl, nalloc) } else { (if ((!fstore_m.is_none()) && al_truthy(&(xa_air_opt_l_sr_kills_mem_p(ins)))) { None } else { fstore_m }) });
            let next = if (al_eq(nfstore, fstore_m) && al_eq(nalloc, alloc_m)) {
                ext
            } else {
                vec![fit61_m, nalloc, nfstore]
            };
            let nchg = (if al_truthy(&(chg)) { chg } else { sub_chg });
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, sub_chg), nchg)
        } else {
            let op = iop;
            let opstr = (if stringp(op) { op } else { op.to_string() });
            let olen = opstr.len();
            let c0 = (if (olen >= 3) { al_at(opstr, 0) } else { 0 });
            let c2 = (if (olen >= 3) { al_at(opstr, 2) } else { 0 });
            let args0 = iargs;
            let count0 = if ((c0 == 108) && (c2 == 115) && ((opstr == "l.shl") || (opstr == "l.shr") || (opstr == "l.sar"))) {
                nth(1, args0)
            } else {
                None
            };
            let count1 = (if count0.is_none() { None } else { xa_air_opt_l_unmask_shift_count(count0, valtbl, blocks) });
            let args = if al_eq(count0, count1) {
                args0
            } else {
                vec![head(args0), xa_air_opt_subst_op(count1, subst)]
            };
            let facts = ifacts;
            let attrs = iattrs;
            let sub_chg_2 = (if al_truthy(&(sub_chg)) { sub_chg } else { (!(al_eq(args, args0))) });
            let ins_2 = (if al_eq(args, args0) { ins } else { xa_air_mk_inst(dsts, op, args, facts, isrc, attrs) });
            let fstore1 = if ((!fstore_m.is_none()) && al_truthy(&(xa_air_opt_l_sr_kills_mem_p(ins_2)))) {
                None
            } else {
                fstore_m
            };
            let ext1 = (if al_eq(fstore1, fstore_m) { ext } else { vec![fit61_m, alloc_m, fstore1] });
            let acc_keep = xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, sub_chg_2);
            let nchg_keep = (if al_truthy(&(chg)) { chg } else { sub_chg_2 });
            if (c0 == 104) {
                if ((c2 == 99) && (opstr == "h.const") && pairp(args)) {
                    let a0 = nth(0, args);
                    let atag = xa_air_v_op_tag(a0);
                    if (al_eq(atag, sym("imm-i")) && al_truthy(&(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0))))) {
                        let nval = xa_air_v_op_arg1(a0);
                        let nfacts = xa_air_opt_facts_add(facts, "fix");
                        let fchg = (!(nfacts == facts));
                        let nins = (if al_truthy(&(fchg)) { xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) } else { ins_2 });
                        let ndef = map_put(def_m, d0, vec![sym("const-fix"), nval]);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg_2)) { sub_chg_2 } else { fchg })), (if al_truthy(&(nchg_keep)) { nchg_keep } else { fchg }))
                    } else if al_eq(atag, sym("imm-nil")) {
                        let ndef = map_put(def_m, d0, vec![sym("const-nil")]);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    } else if (al_eq(atag, sym("imm-t")) ||
                        al_eq(atag, sym("imm-sym")) ||
                        al_eq(atag, sym("imm-i")) ||
                        al_eq(atag, sym("imm-f")) ||
                        al_eq(atag, sym("imm-str")) ||
                        al_eq(atag, sym("imm-data"))) {
                        let ndef = map_put(def_m, d0, vec![sym("const-non-nil")]);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    } else {
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    }
                } else if ((c2 == 99) && (opstr == "h.case")) {
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![
                        fit61_m,
                        map_put((if alloc_m.is_none() { HashMap::new() } else { alloc_m }), "__hcase__", true),
                        fstore1
                    ], tmp_id, acc_keep, nchg_keep)
                } else {
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                }
            } else if (!(c0 == 108)) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 118) && (opstr == "l.val.bits") && pairp(args)) {
                let a0 = nth(0, args);
                let a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"));
                let d = (if al_truthy(&(a0_is_var)) { def_m.get(xa_air_v_op_arg1(a0)) } else { None });
                if ((!d.is_none()) && al_eq(head(d), sym("fix-word"))) {
                    let w_op = nth(1, d);
                    if al_truthy(&(xa_air_opt_l_op_tag0_p(w_op, tag0_m))) {
                        let cr = xa_air_opt_l_copy_to_op(d0, w_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                        let next = vec![nth(4, cr), alloc_m, fstore1];
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                    } else {
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    }
                } else if ((!d.is_none()) && al_eq(head(d), sym("const-fix"))) {
                    let w = (nth(1, d) * 8);
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), w], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), w]);
                    let nci64 = map_put(ci64_m, d0, w);
                    let ntag0 = map_put(tag0_m, d0, true);
                    let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(w))) { map_put(fit61_m, d0, true) } else { fit61_m });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if (al_eq(xa_air_v_op_tag(a0), sym("imm-nil")) ||
                    ((!d.is_none()) && al_eq(head(d), sym("const-nil")))) {
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), 7], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), 7]);
                    let nci64 = map_put(ci64_m, d0, 7);
                    let nfit = map_put(fit61_m, d0, true);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if al_truthy(&(xa_air_opt_l_val_has_fix_p(a0, valtbl, blocks))) {
                    let ntag0 = map_put(tag0_m, d0, true);
                    let ndef = map_put(def_m, d0, vec![sym("val-bits"), a0]);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                } else {
                    let ndef = map_put(def_m, d0, vec![sym("val-bits"), a0]);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                }
            } else if ((c2 == 102) && (opstr == "l.fix.word") && pairp(args)) {
                let a0 = nth(0, args);
                let a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"));
                let d = (if al_truthy(&(a0_is_var)) { def_m.get(xa_air_v_op_arg1(a0)) } else { None });
                if ((!d.is_none()) &&
                    al_eq(head(d), sym("val-bits")) &&
                    al_truthy(&(xa_air_opt_l_val_has_fix_p(nth(1, d), valtbl, blocks)))) {
                    let x_op = nth(1, d);
                    let cr = xa_air_opt_l_copy_to_op(d0, x_op, "val", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                } else if al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
                    let has_t0 = xa_air_opt_tags_has_p(attrs, "tag0");
                    let nattrs = (if al_truthy(&(has_t0)) { attrs } else { xa_air_opt_attrs_set(attrs, "tag0", true) });
                    let nins = (if al_truthy(&(has_t0)) { ins_2 } else { xa_air_mk_inst(dsts, op, args, facts, isrc, nattrs) });
                    let ndef = map_put(def_m, d0, vec![sym("fix-word"), a0]);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg_2)) { sub_chg_2 } else { (!al_truthy(&(has_t0))) })), (if al_truthy(&(nchg_keep)) { nchg_keep } else { (!al_truthy(&(has_t0))) }))
                } else {
                    let ndef = map_put(def_m, d0, vec![sym("fix-word"), a0]);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
                }
            } else if ((c2 == 97) && (opstr == "l.alloc")) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![
                    fit61_m,
                    map_put((if alloc_m.is_none() { HashMap::new() } else { alloc_m }), d0, true),
                    fstore1
                ], tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 116) &&
                (opstr == "l.tag") &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
                let ndef = map_put(def_m, d0, vec![sym("tag"), nth(0, args), xa_air_v_op_arg1(nth(1, args))]);
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 108) &&
                (opstr == "l.load") &&
                (!fstore1.is_none()) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "f64") &&
                pairp(args)) {
                let fwd = xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore1);
                if fwd.is_none() {
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                } else {
                    let cr = xa_air_opt_l_copy_to_op(d0, fwd, "f64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                }
            } else if ((c2 == 117) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                ((opstr == "l.udiv") || (opstr == "l.urem")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64")) {
                let a0 = nth(0, args);
                let a1 = nth(1, args);
                let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
                let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
                let d = (if cb.is_none() { None } else { tail(cb) });
                let d_ok = ((!d.is_none()) && (numberp(d) && ((!f64p(d)) && ((d > 0) && (d < 18446744073709551616i128)))));
                let is_rem = (opstr == "l.urem");
                if (!al_truthy(&(d_ok))) {
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                } else if ((!ca.is_none()) &&
                    numberp(tail(ca)) &&
                    (!f64p(tail(ca))) &&
                    (xa_air_opt_u64_wrap(tail(ca)) >= 0) &&
                    (xa_air_opt_u64_wrap(tail(ca)) < 18446744073709551616i128)) {
                    let ua = xa_air_opt_u64_wrap(tail(ca));
                    let urv = (if al_truthy(&(is_rem)) { al_mod(ua, d) } else { al_div(ua, d) });
                    let rv = xa_air_opt_i64_wrap(urv);
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
                    let nci64 = map_put(ci64_m, d0, rv);
                    let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
                    let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if (d == 1) {
                    if al_truthy(&(is_rem)) {
                        let nins = xa_air_mk_inst(
                            dsts,
                            "l.add",
                            vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                            facts,
                            isrc,
                            attrs
                        );
                        let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
                        let nci64 = map_put(ci64_m, d0, 0);
                        let ntag0 = map_put(tag0_m, d0, true);
                        let nfit = map_put(fit61_m, d0, true);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                    } else {
                        let nins = xa_air_mk_inst(dsts, "l.add", vec![a0, vec![sym("imm-i"), 0]], facts, isrc, attrs);
                        let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                    }
                } else {
                    let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
                    let sr = xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), true)
                }
            } else if ((c2 == 115) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                ((opstr == "l.sdiv") || (opstr == "l.srem")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64")) {
                let a0 = nth(0, args);
                let a1 = nth(1, args);
                let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
                let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
                let d = (if cb.is_none() { None } else { xa_air_opt_i64_wrap(tail(cb)) });
                let d_ok = ((!d.is_none()) && (numberp(d) && ((!f64p(d)) && ((d > 0) && (d < 9223372036854775808i128)))));
                let is_rem = (opstr == "l.srem");
                if (!al_truthy(&(d_ok))) {
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                } else if ((!ca.is_none()) && numberp(tail(ca)) && (!f64p(tail(ca)))) {
                    let sa = xa_air_opt_i64_wrap(tail(ca));
                    let rv = (if al_truthy(&(is_rem)) { xa_air_opt_trunc_srem(sa, d) } else { xa_air_opt_trunc_sdiv(sa, d) });
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
                    let nci64 = map_put(ci64_m, d0, rv);
                    let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
                    let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if (d == 1) {
                    if al_truthy(&(is_rem)) {
                        let nins = xa_air_mk_inst(
                            dsts,
                            "l.add",
                            vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                            facts,
                            isrc,
                            attrs
                        );
                        let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
                        let nci64 = map_put(ci64_m, d0, 0);
                        let ntag0 = map_put(tag0_m, d0, true);
                        let nfit = map_put(fit61_m, d0, true);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                    } else {
                        let nins = xa_air_mk_inst(dsts, "l.add", vec![a0, vec![sym("imm-i"), 0]], facts, isrc, attrs);
                        let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                    }
                } else {
                    let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
                    let sr = xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), true)
                }
            } else if ((xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(&(xa_air_opt_l_bin_op_p(opstr)))) {
                let a0 = nth(0, args);
                let a1 = nth(1, args);
                let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
                let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
                let cfold = if ((!ca.is_none()) && (!cb.is_none())) {
                    xa_air_opt_l_eval_bin(opstr, tail(ca), tail(cb))
                } else {
                    None
                };
                let add_re = if (cfold.is_none() && ((opstr == "l.add") || (opstr == "l.sub"))) {
                    xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m)
                } else {
                    None
                };
                if (!cfold.is_none()) {
                    let rv = tail(cfold);
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
                    let nci64 = map_put(ci64_m, d0, rv);
                    let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
                    let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if (((opstr == "l.mul") &&
                        (((!ca.is_none()) && (tail(ca) == 0)) || ((!cb.is_none()) && (tail(cb) == 0)))) ||
                    ((opstr == "l.and") &&
                        (((!ca.is_none()) && (tail(ca) == 0)) || ((!cb.is_none()) && (tail(cb) == 0)))) ||
                    (((opstr == "l.sub") || (opstr == "l.xor")) &&
                        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                        (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1)))) {
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
                    let nci64 = map_put(ci64_m, d0, 0);
                    let ntag0 = map_put(tag0_m, d0, true);
                    let nfit = map_put(fit61_m, d0, true);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if ((((opstr == "l.add") || (opstr == "l.sub") || (opstr == "l.or") || (opstr == "l.xor")) &&
                        (!cb.is_none()) &&
                        (tail(cb) == 0)) ||
                    (((opstr == "l.shl") || (opstr == "l.sar") || (opstr == "l.shr")) &&
                        (!cb.is_none()) &&
                        al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) &&
                        ((tail(cb) & 63) == 0)) ||
                    ((opstr == "l.mul") && (!cb.is_none()) && (tail(cb) == 1)) ||
                    ((opstr == "l.and") && (!cb.is_none()) && (tail(cb) == -1)) ||
                    (((opstr == "l.and") || (opstr == "l.or")) &&
                        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                        (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1)))) {
                    let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                } else if ((((opstr == "l.add") || (opstr == "l.or") || (opstr == "l.xor")) &&
                        (!ca.is_none()) &&
                        (tail(ca) == 0)) ||
                    ((opstr == "l.mul") && (!ca.is_none()) && (tail(ca) == 1)) ||
                    ((opstr == "l.and") && (!ca.is_none()) && (tail(ca) == -1))) {
                    let cr = xa_air_opt_l_copy_to_op(d0, a1, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                } else if (!add_re.is_none()) {
                    let x_op = nth(0, add_re);
                    let comb = nth(1, add_re);
                    if (comb == 0) {
                        let cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                    } else {
                        let use_sub = ((comb < 0) && (comb >= -2147483647));
                        let nins = if al_truthy(&(use_sub)) {
                            xa_air_mk_inst(dsts, "l.sub", vec![x_op, vec![sym("imm-i"), (0 - comb)]], facts, isrc, attrs)
                        } else {
                            xa_air_mk_inst(dsts, "l.add", vec![x_op, vec![sym("imm-i"), comb]], facts, isrc, attrs)
                        };
                        let is_t0 = (if al_truthy(&(xa_air_opt_l_op_tag0_p(x_op, tag0_m))) { (al_mod(comb, 8) == 0) } else { None });
                        let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
                        let ndef = map_put(def_m, d0, vec![sym("add-imm"), x_op, comb]);
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                    }
                } else if ((opstr == "l.and") &&
                    (((!cb.is_none()) && (tail(cb) == 7) && (!(xa_air_opt_l_match_tag_valbits(a0, def_m)).is_none())) ||
                        ((!ca.is_none()) && (tail(ca) == 7) && (!(xa_air_opt_l_match_tag_valbits(a1, def_m)).is_none())))) {
                    let tv = if ((!cb.is_none()) && (tail(cb) == 7)) {
                        xa_air_opt_l_match_tag_valbits(a0, def_m)
                    } else {
                        xa_air_opt_l_match_tag_valbits(a1, def_m)
                    };
                    let rv = tail(tv);
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
                    let nci64 = map_put(ci64_m, d0, rv);
                    let nfit = map_put(fit61_m, d0, true);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if ((opstr == "l.and") &&
                    (((!cb.is_none()) &&
                            (tail(cb) >= 0) &&
                            (tail(cb) <= 7) &&
                            al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m)))) ||
                        ((!ca.is_none()) &&
                            (tail(ca) >= 0) &&
                            (tail(ca) <= 7) &&
                            al_truthy(&(xa_air_opt_l_op_tag0_p(a1, tag0_m)))))) {
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
                    let nci64 = map_put(ci64_m, d0, 0);
                    let ntag0 = map_put(tag0_m, d0, true);
                    let nfit = map_put(fit61_m, d0, true);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else if ((opstr == "l.sar") &&
                    (!cb.is_none()) &&
                    (tail(cb) == 3) &&
                    al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                    al_truthy(&({
                        let da0 = def_m.get(xa_air_v_op_arg1(a0));
                        if (!da0.is_none()) {
                            if al_eq(head(da0), sym("shl")) {
                                (if (nth(2, da0) == 3) { xa_air_opt_l_op_fit61_p(nth(1, da0), fit61_m, valtbl) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }))) {
                    let x_op = nth(1, def_m.get(xa_air_v_op_arg1(a0)));
                    let cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                } else if ((opstr == "l.mul") &&
                    (((!cb.is_none()) && (xa_air_opt_pow2_exp(tail(cb)) >= 1)) ||
                        ((!ca.is_none()) && (xa_air_opt_pow2_exp(tail(ca)) >= 1)))) {
                    let right_p = ((!cb.is_none()) && (xa_air_opt_pow2_exp(tail(cb)) >= 1));
                    let x_op = (if al_truthy(&(right_p)) { a0 } else { a1 });
                    let k = xa_air_opt_pow2_exp((if al_truthy(&(right_p)) { tail(cb) } else { tail(ca) }));
                    let nins = xa_air_mk_inst(dsts, "l.shl", vec![x_op, vec![sym("imm-i"), k]], facts, isrc, attrs);
                    let is_t0 = (if (k >= 3) { true } else { xa_air_opt_l_op_tag0_p(x_op, tag0_m) });
                    let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
                    let ndef = map_put(def_m, d0, vec![sym("shl"), x_op, k]);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else {
                    let is_t0 = (if (opstr == "l.shl") { al_or(
                        if (!cb.is_none()) {
                            (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 3) } else { None })
                        } else {
                            None
                        },
                        || xa_air_opt_l_op_tag0_p(a0, tag0_m)
                    ) } else { (if (opstr == "l.mul") { al_or(xa_air_opt_l_op_tag0_p(a0, tag0_m), || xa_air_opt_l_op_tag0_p(a1, tag0_m)) } else { (if (opstr == "l.and") { if ((!ca.is_none()) && (al_mod(tail(ca), 8) == 0)) {
                        true
                    } else {
                        if ((!cb.is_none()) && (al_mod(tail(cb), 8) == 0)) {
                            true
                        } else {
                            if al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
                                xa_air_opt_l_op_tag0_p(a1, tag0_m)
                            } else {
                                None
                            }
                        }
                    } } else { (if ((opstr == "l.add") || (opstr == "l.sub") || (opstr == "l.or") || (opstr == "l.xor")) { if al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
                        xa_air_opt_l_op_tag0_p(a1, tag0_m)
                    } else {
                        None
                    } } else { None }) }) }) });
                    let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
                    let ndef = (if ((opstr == "l.shl") && (!cb.is_none()) && al_truthy(&(xa_air_l_fixnum_fits(tail(cb))))) { map_put(def_m, d0, vec![sym("shl"), a0, (tail(cb) & 63)]) } else { (if ((opstr == "l.add") &&
                        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                        (!cb.is_none()) &&
                        numberp(tail(cb)) &&
                        (!f64p(tail(cb))) &&
                        ((xa_air_v_op_type(a0, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a0, tail(cb)]) } else { (if ((opstr == "l.add") &&
                        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                        (!ca.is_none()) &&
                        numberp(tail(ca)) &&
                        (!f64p(tail(ca))) &&
                        ((xa_air_v_op_type(a1, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a1, tail(ca)]) } else { (if ((opstr == "l.sub") &&
                        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                        (!cb.is_none()) &&
                        numberp(tail(cb)) &&
                        (!f64p(tail(cb))) &&
                        ((xa_air_v_op_type(a0, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a0, (0 - tail(cb))]) } else { def_m }) }) }) });
                    let is_f61 = (if (opstr == "l.sar") { if (!cb.is_none()) {
                        (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 3) } else { None })
                    } else {
                        None
                    } } else { (if (opstr == "l.shr") { if (!cb.is_none()) {
                        (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 4) } else { None })
                    } else {
                        None
                    } } else { (if (opstr == "l.and") { if ((!ca.is_none()) && (tail(ca) >= 0) && (tail(ca) <= 1152921504606846975)) {
                        true
                    } else {
                        if ((!cb.is_none()) && (tail(cb) >= 0) && (tail(cb) <= 1152921504606846975)) {
                            true
                        } else {
                            if al_truthy(&(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))) {
                                xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
                            } else {
                                None
                            }
                        }
                    } } else { (if ((opstr == "l.or") || (opstr == "l.xor")) { if al_truthy(&(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))) {
                        xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
                    } else {
                        None
                    } } else { None }) }) }) });
                    let nfit = (if al_truthy(&(is_f61)) { map_put(fit61_m, d0, true) } else { fit61_m });
                    let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
                }
            } else if (((opstr == "l.add.ovf") || (opstr == "l.sub.ovf") || (opstr == "l.mul.ovf")) &&
                pairp(args) &&
                pairp(tail(args))) {
                let t0_a = xa_air_opt_l_op_tag0_p(nth(0, args), tag0_m);
                let t0_b = xa_air_opt_l_op_tag0_p(nth(1, args), tag0_m);
                let is_t0 = if (opstr == "l.mul.ovf") {
                    (if al_truthy(&(t0_a)) { t0_a } else { t0_b })
                } else {
                    (if al_truthy(&(t0_a)) { t0_b } else { None })
                };
                let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else if (pairp(args) && pairp(tail(args)) && al_truthy(&(xa_air_opt_l_cmp_op_p(opstr)))) {
                let a0 = nth(0, args);
                let a1 = nth(1, args);
                let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
                let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
                let res = (if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                    al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                    (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1))) { xa_air_opt_l_same_cmp_truth(opstr) } else { (if ((!ca.is_none()) &&
                    (!cb.is_none()) &&
                    al_truthy(&(xa_air_l_fixnum_fits(tail(ca)))) &&
                    al_truthy(&(xa_air_l_fixnum_fits(tail(cb))))) { xa_air_opt_l_eval_cmp(opstr, tail(ca), tail(cb)) } else { None }) });
                if (!res.is_none()) {
                    let truth = tail(res);
                    let nins = xa_air_opt_l_b1_fold_inst(dsts, isrc, attrs, truth);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (if al_truthy(&(truth)) { sym("true") } else { sym("false") })), not_b1_m, def_m, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                } else {
                    let zb = xa_air_opt_l_match_zext_b1(opstr, a0, a1, ca, cb, def_m);
                    let eq7v = (if zb.is_none() { xa_air_opt_match_eq7_var(opstr, args) } else { None });
                    let vb = (if eq7v.is_none() { None } else { def_m.get(eq7v) });
                    let sel_op = if ((!vb.is_none()) &&
                            al_eq(head(vb), sym("val-bits")) &&
                            al_eq(xa_air_v_op_tag(nth(1, vb)), sym("var"))) {
                        def_m.get(xa_air_v_op_arg1(nth(1, vb)))
                    } else {
                        None
                    };
                    if (pairp(zb) && al_truthy(&(tail(zb)))) {
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, map_put(subst, d0, head(zb)), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                    } else if pairp(zb) {
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, head(zb)), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    } else if ((!sel_op.is_none()) &&
                        al_eq(head(sel_op), sym("select-bool")) &&
                        al_eq(xa_air_v_op_tag(nth(1, sel_op)), sym("var"))) {
                        let flag_op = nth(1, sel_op);
                        let t_is_nil = nth(2, sel_op);
                        let is_eq = (opstr == "l.eq");
                        if al_eq(is_eq, t_is_nil) {
                            let cr = xa_air_opt_l_copy_to_op(d0, flag_op, "b1", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                        } else {
                            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, flag_op), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                        }
                    } else {
                        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
                    }
                }
            } else if ((c2 == 115) &&
                (opstr == "l.select") &&
                pairp(args) &&
                pairp(tail(args)) &&
                pairp(tail(tail(args)))) {
                let c_op = nth(0, args);
                let cv = if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
                    cb1_m.get(xa_air_v_op_arg1(c_op))
                } else {
                    None
                };
                if (!cv.is_none()) {
                    let arm = (if al_eq(cv, sym("true")) { nth(1, args) } else { nth(2, args) });
                    let cr = xa_air_opt_l_copy_to_op(d0, arm, xa_air_v_dst_type(head(dsts)).to_string(), valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, true), true)
                } else {
                    let tk = xa_air_opt_val_kind(nth(1, args), def_m);
                    let fk = xa_air_opt_val_kind(nth(2, args), def_m);
                    let ndef = if ((!tk.is_none()) && (!fk.is_none()) && (!(al_eq(tk, fk)))) {
                        map_put(def_m, d0, vec![sym("select-bool"), c_op, al_eq(tk, sym("k-nil"))])
                    } else {
                        def_m
                    };
                    let nfit = if ((xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                            al_truthy(&(xa_air_opt_l_op_fit61_p(nth(1, args), fit61_m, valtbl))) &&
                            al_truthy(&(xa_air_opt_l_op_fit61_p(nth(2, args), fit61_m, valtbl)))) {
                        map_put(fit61_m, d0, true)
                    } else {
                        fit61_m
                    };
                    let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
                }
            } else if ((c2 == 122) &&
                (opstr == "l.zext") &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args)) {
                let s_op = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { nth(1, args) } else { head(args) });
                let cv = if ((!s_op.is_none()) && al_eq(xa_air_v_op_tag(s_op), sym("var"))) {
                    cb1_m.get(xa_air_v_op_arg1(s_op))
                } else {
                    None
                };
                if cv.is_none() {
                    let sty = (if s_op.is_none() { None } else { (xa_air_v_op_type(s_op, valtbl)).to_string() });
                    let is_small = ((sty == "b1") || ((sty == "i8") || ((sty == "i16") || (sty == "i32"))));
                    let nfit = (if al_truthy(&(is_small)) { map_put(fit61_m, d0, true) } else { fit61_m });
                    let ndef = if ((sty == "b1") && al_eq(xa_air_v_op_tag(s_op), sym("var"))) {
                        map_put(def_m, d0, vec![sym("zext-b1"), s_op])
                    } else {
                        def_m
                    };
                    let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
                } else {
                    let rv = (if al_eq(cv, sym("true")) { 1 } else { 0 });
                    let nins = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
                        facts,
                        isrc,
                        attrs
                    );
                    let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
                    let nci64 = map_put(ci64_m, d0, rv);
                    let nfit = map_put(fit61_m, d0, true);
                    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
                }
            } else if ((c2 == 115) &&
                (opstr == "l.sext") &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args)) {
                let s_op = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { nth(1, args) } else { head(args) });
                let sty = (if s_op.is_none() { None } else { (xa_air_v_op_type(s_op, valtbl)).to_string() });
                let is_small = ((sty == "i8") || ((sty == "i16") || (sty == "i32")));
                let nfit = (if al_truthy(&(is_small)) { map_put(fit61_m, d0, true) } else { fit61_m });
                let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, acc_keep, nchg_keep)
            } else {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            }
        }
    }
}

/// Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
pub fn xa_air_opt_l_sr_term(term: Val, not_b1_m: Val, cb1_m: Val) -> Val {
    let t1 = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br") && (not_b1_m.len() > 0)) {
        {
            let args = xa_air_term_args(term);
            let c_op = nth(0, args);
            if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
                let orig_c = not_b1_m.get(xa_air_v_op_arg1(c_op));
                if orig_c.is_none() {
                    term
                } else {
                    xa_air_mk_term(
                        "br",
                        vec![orig_c, nth(2, args), nth(1, args)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    )
                }
            } else {
                term
            }
        }
    } else {
        term
    };
    xa_air_opt_cfold_term(t1, cb1_m)
}

/// Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
pub fn xa_air_opt_l_sr_rpo_loop(rpo: Val, blocks: Val, valtbl: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, fit61_m: Val, subst: Val, tmp_id: Val, blks_m: Val, cfg_chg: Val, has_hcase: Val) -> Val {
    if rpo.is_none() {
        vec![subst, blks_m, cfg_chg, has_hcase]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bname = (if pairp(bb) { head(bb) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bparams = (if pairp(bc) { head(bc) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let orig_term = (if pairp(be) { head(be) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let battrs = (if pairp(bf) { head(bf) } else { None });
        let ir = xa_air_opt_l_sr_insts(insts, 0, insts.len(), valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![fit61_m, None, None], tmp_id, None, None);
        let ir1 = tail(ir);
        let nt0 = head(ir1);
        let ir2 = tail(ir1);
        let nci = head(ir2);
        let ir3 = tail(ir2);
        let ncb1 = head(ir3);
        let ir4 = tail(ir3);
        let nnotb1 = head(ir4);
        let ir5 = tail(ir4);
        let ndef = head(ir5);
        let ir6 = tail(ir5);
        let nsubst = head(ir6);
        let ir7 = tail(ir6);
        let nfit = head(ir7);
        let ir8 = tail(ir7);
        let ntmp = head(ir8);
        let ir9 = tail(ir8);
        let ichg = head(ir9);
        let nhcase = (if al_truthy(&(has_hcase)) { has_hcase } else { head(tail(ir9)) });
        let term0 = (if (nsubst.len() == 0) { orig_term } else { xa_air_opt_subst_term(orig_term, nsubst) });
        let nterm = xa_air_opt_l_sr_term(term0, nnotb1, ncb1);
        let tchg = (!(al_eq(nterm, term0)));
        let bchg = (if al_truthy(&(ichg)) { ichg } else { (!(al_eq(nterm, orig_term))) });
        let nblks_m = if al_truthy(&(bchg)) {
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
        } else {
            blks_m
        };
        xa_air_opt_l_sr_rpo_loop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblks_m, (if al_truthy(&(cfg_chg)) { cfg_chg } else { tchg }), nhcase)
    }
}

/// Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
/// Returns (blocks changed rpo-pair has-hcase).
pub fn xa_air_opt_l_sr_with_rpo_opt(blocks: Val, valtbl: Val, blkidx: Val, has_hnd: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        vec![blocks, None, None, None]
    } else {
        let rpo_pair = if (nb == 1) {
            cons(vec![0], map_put(HashMap::new(), 0, 0))
        } else {
            xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)
        };
        let rpo = head(rpo_pair);
        let rr = xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), 0, HashMap::new(), None, None);
        let subst = nth(0, rr);
        let blks_m = nth(1, rr);
        let cfg_chg = nth(2, rr);
        let has_hcase = nth(3, rr);
        if ((blks_m.len() == 0) && (subst.len() == 0)) {
            vec![blocks, None, rpo_pair, has_hcase]
        } else {
            let blks0 = if (blks_m.len() == 0) {
                blocks
            } else {
                xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            };
            let all_vis = (xa_air_opt_rn_count(tail(rpo_pair)) == nb);
            let blks1 = if ((subst.len() == 0) || al_truthy(&(all_vis))) {
                blks0
            } else {
                xa_air_opt_apply_subst_blks(blks0, 0, blks0.len(), subst, None)
            };
            vec![blks1, true, (if al_truthy(&(cfg_chg)) { None } else { rpo_pair }), has_hcase]
        }
    }
}

/// Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
pub fn xa_air_opt_l_sr_with_rpo(blocks: Val, valtbl: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, (if (nb <= 1) { None } else { xa_air_opt_has_handler_p(blocks, 0, nb) }))
}

/// Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
pub fn xa_air_opt_l_sr_core(blocks: Val, valtbl: Val, blkidx: Val) -> Val {
    let sr = xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx);
    cons(nth(0, sr), nth(1, sr))
}

/// Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
pub fn xa_air_opt_l_sr(fn_: Val) -> Val {
    let sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(fn_), xa_air_fn_valtbl(fn_), xa_air_fn_blkidx(fn_));
    if tail(sr).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(sr))
    }
}

/// Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
/// Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
pub fn xa_air_opt_l_const_alloc_size(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    if ((if stringp(op) { op } else { op.to_string() }) == "l.alloc") {
        let args = xa_air_inst_args(ins);
        if (pairp(args) &&
            pairp(tail(args)) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-i")) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
            let sz = xa_air_v_op_arg1(nth(0, args));
            if ((sz >= 8) && (sz <= xa_air_young_max()) && (al_mod(sz, 8) == 0)) {
                sz
            } else {
                -1
            }
        } else {
            -1
        }
    } else {
        -1
    }
}

/// Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
pub fn xa_air_opt_l_coalesce_barrier_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    if info.is_none() {
        true
    } else {
        let flags = xa_air_v_op_flags(info);
        let eff = xa_air_opt_inst_eff_with_info(ins, info);
        if (!((eff & 508) == 0)) {
            true
        } else {
            if (!((flags & 1001) == 0)) {
                true
            } else {
                al_or(
                    xa_air_v_any_call_op_p(opstr),
                    || (
                        (opstr == "h.mv.call") ||
                        (
                            (opstr == "l.alloc") ||
                            (
                                (opstr == "l.alloc.fill") ||
                                (
                                    (opstr == "l.store.wb") ||
                                    (
                                        (opstr == "l.memcpy") ||
                                        (
                                            (opstr == "l.memset") ||
                                            (
                                                (opstr == "l.tc.store") ||
                                                (
                                                    (opstr == "l.sys") ||
                                                    (
                                                        (opstr == "h.arena.enter") ||
                                                        (
                                                            (opstr == "h.arena.exit") ||
                                                            ((opstr == "h.catch.enter") || ((opstr == "h.catch.exit") || (opstr == "h.fuel")))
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
            }
        }
    }
}

/// Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
pub fn xa_air_opt_l_strip_batch_attrs(attrs: Val) -> Val {
    xa_air_opt_attrs_del(xa_air_opt_attrs_del(attrs, "alloc-batch-total"), "alloc-batch-member")
}

/// Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
pub fn xa_air_opt_l_clear_batch_inst(ins: Val) -> Val {
    if (xa_air_inst_op(ins).to_string() == "l.alloc") {
        xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(ins))
        )
    } else {
        ins
    }
}

/// Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
pub fn xa_air_opt_l_mark_batch_insts(insts: Val, i: Val, n: Val, batch_map: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = xa_air_opt_l_clear_batch_inst(al_vec_ref(insts, i));
        let bval = batch_map.get(i);
        let nins = if bval.is_none() {
            ins
        } else {
            {
                let nattrs = if al_eq(bval, sym("member")) {
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-member", true)
                } else {
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-total", bval)
                };
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_inst_args(ins),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    nattrs
                )
            }
        };
        xa_air_opt_l_mark_batch_insts(insts, al_wrap((i + 1)), n, batch_map, cons(nins, acc))
    }
}

/// Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
pub fn xa_air_opt_l_flush_batch(leader_idx: Val, members: Val, total: Val, batch_map: Val) -> Val {
    if ((leader_idx < 0) || members.is_none()) {
        batch_map
    } else {
        xa_air_opt_l_flush_members(members, map_put((if batch_map.is_none() { HashMap::new() } else { batch_map }), leader_idx, total))
    }
}

/// Marks every follower instruction index of a coalesced allocation batch as 'member.
pub fn xa_air_opt_l_flush_members(members: Val, batch_map: Val) -> Val {
    if members.is_none() {
        batch_map
    } else {
        xa_air_opt_l_flush_members(tail(members), map_put(batch_map, head(members), sym("member")))
    }
}

/// Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
pub fn xa_air_opt_l_scan_coalesce(insts: Val, i: Val, n: Val, leader_idx: Val, members: Val, total: Val, batch_map: Val) -> Val {
    if (i >= n) {
        xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
    } else {
        let ins = al_vec_ref(insts, i);
        let sz = xa_air_opt_l_const_alloc_size(ins);
        if (sz > 0) {
            if ((leader_idx >= 0) && ((total + sz) <= xa_air_young_max())) {
                xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, cons(i, members), (total + sz), batch_map)
            } else {
                let bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
                xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, i, None, sz, bm1)
            }
        } else if ((leader_idx >= 0) && al_truthy(&(xa_air_opt_l_coalesce_barrier_p(ins)))) {
            let bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
            xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, -1, None, 0, bm1)
        } else {
            xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, members, total, batch_map)
        }
    }
}

/// Annotates coalesced allocation batches within a single basic block.
pub fn xa_air_opt_l_coalesce_blk(blk: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let n = insts.len();
    if (n < 2) {
        cons(blk, None)
    } else {
        let bm = xa_air_opt_l_scan_coalesce(insts, 0, n, -1, None, 0, None);
        if bm.is_none() {
            cons(blk, None)
        } else {
            let ninsts = xa_air_opt_l_mark_batch_insts(insts, 0, n, bm, None);
            cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ),
                true
            )
        }
    }
}

/// Runs allocation-coalescing batch annotation across every block in a block vector.
pub fn xa_air_opt_l_coalesce_blks(blocks: Val, b: Val, nb: Val, acc: Val, changed: Val) -> Val {
    if (b >= nb) {
        if changed.is_none() {
            cons(blocks, None)
        } else {
            cons(xa_air_list_to_vec(reverse(acc)), true)
        }
    } else {
        let br = xa_air_opt_l_coalesce_blk(al_vec_ref(blocks, b));
        xa_air_opt_l_coalesce_blks(blocks, al_wrap((b + 1)), nb, cons(head(br), acc), (if al_truthy(&(changed)) { changed } else { tail(br) }))
    }
}

/// Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
pub fn xa_air_opt_l_coalesce(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let cr = xa_air_opt_l_coalesce_blks(blocks, 0, blocks.len(), None, None);
    if tail(cr).is_none() {
        fn_
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            head(cr),
            xa_air_fn_valtbl(fn_),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            xa_air_fn_attrs(fn_)
        )
    }
}

/// L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
/// Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
pub fn xa_air_opt_l_passthru_target(blk: Val) -> Val {
    let ba = (if pairp(blk) { tail(blk) } else { None });
    let bb = (if pairp(ba) { tail(ba) } else { None });
    let bc = (if pairp(bb) { tail(bb) } else { None });
    let bparams = (if pairp(bc) { head(bc) } else { None });
    let bd = (if pairp(bc) { tail(bc) } else { None });
    let binsts = (if pairp(bd) { head(bd) } else { None });
    if (((if pairp(ba) { head(ba) } else { None }) == 0) || pairp(bparams) || (!(binsts.len() == 0))) {
        None
    } else {
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term = (if pairp(be) { head(be) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let battrs = (if pairp(bf) { head(bf) } else { None });
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        if ((!term.is_none()) &&
            al_truthy(&({
                let top = xa_air_term_op(term);
                ((if stringp(top) { top } else { top.to_string() }) == "jump")
            })) &&
            pairp(targs) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "loop-header")))))) {
            let tgt = head(targs);
            if (al_eq(xa_air_v_op_tag(tgt), sym("blk-ref")) &&
                (!(xa_air_v_op_arg1(tgt) == (if pairp(bb) { head(bb) } else { None })))) {
                tgt
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Finds a branch-join shape and its required single-use names before scanning any uses.
pub fn xa_air_opt_l_cbr_candidate(blk: Val) -> Val {
    let bparams = xa_air_blk_params(blk);
    let insts = xa_air_blk_insts(blk);
    if ((xa_air_blk_id(blk) == 0) || (!pairp(bparams)) || pairp(tail(bparams)) || (insts.len() > 2)) {
        None
    } else {
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let term = xa_air_blk_term(blk);
        if ((!term.is_none()) &&
            al_truthy(&({
                let top = xa_air_term_op(term);
                ((if stringp(top) { top } else { top.to_string() }) == "br")
            })) &&
            pairp(xa_air_term_args(term)) &&
            pairp(tail(xa_air_term_args(term))) &&
            pairp(tail(tail(xa_air_term_args(term)))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "loop-header")))))) {
            let targs = xa_air_term_args(term);
            let c_op = nth(0, targs);
            let t_ref = nth(1, targs);
            let f_ref = nth(2, targs);
            if (al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
                al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) &&
                al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) &&
                (!(xa_air_v_op_arg1(t_ref) == bname)) &&
                (!(xa_air_v_op_arg1(f_ref) == bname))) {
                let p = xa_air_v_param_name(head(bparams));
                let pty = xa_air_v_param_type(head(bparams)).to_string();
                let cname = xa_air_v_op_arg1(c_op);
                let ni = insts.len();
                if ((ni == 0) && (pty == "b1") && (cname == p)) {
                    cons(vec![sym("b1-direct"), t_ref, f_ref], vec![p])
                } else if ((ni == 2) && (pty == "val")) {
                    let i0 = insts[0];
                    let i1 = insts[1];
                    let d0s = xa_air_inst_dsts(i0);
                    let d1s = xa_air_inst_dsts(i1);
                    if ((xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                        pairp(d0s) &&
                        tail(d0s).is_none() &&
                        (xa_air_v_dst_type(head(d0s)).to_string() == "i64") &&
                        (xa_air_inst_args(i0) == vec![vec![sym("var"), p]]) &&
                        pairp(d1s) &&
                        tail(d1s).is_none() &&
                        (xa_air_v_dst_name(head(d1s)) == cname)) {
                        let v1 = xa_air_v_dst_name(head(d0s));
                        let op1 = xa_air_inst_op(i1).to_string();
                        let eq7v = xa_air_opt_match_eq7_var(op1, xa_air_inst_args(i1));
                        if (eq7v == v1) {
                            cons(
                                vec![(if (op1 == "l.eq") { sym("val-is-nil") } else { sym("val-not-nil") }), t_ref, f_ref],
                                vec![p, v1, cname]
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
    }
}

/// Tests only the SSA names whose single-use status matters for a threading candidate.
pub fn xa_air_opt_l_cbr_single_uses_p(names: Val, uses_m: Val) -> Val {
    if names.is_none() {
        true
    } else {
        if (uses_m.get(head(names)) == 1) {
            xa_air_opt_l_cbr_single_uses_p(tail(names), uses_m)
        } else {
            None
        }
    }
}

/// Shares a whole-function use count lazily across the structurally eligible branch joins.
pub fn xa_air_opt_l_build_pt_cbr_maps(blocks: Val, b: Val, nb: Val, uses_m: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (b >= nb) {
        cons(pt_m, cbr_m)
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let pt = xa_air_opt_l_passthru_target(blk);
        let npt = (if pt.is_none() { pt_m } else { map_put(pt_m, bname, pt) });
        let cand = (if pt.is_none() { xa_air_opt_l_cbr_candidate(blk) } else { None });
        let nu = if ((!cand.is_none()) && uses_m.is_none()) {
            xa_air_opt_count_uses_blks(blocks, 0, nb, HashMap::new())
        } else {
            uses_m
        };
        let ncbr = if ((!cand.is_none()) && al_truthy(&(xa_air_opt_l_cbr_single_uses_p(tail(cand), nu)))) {
            map_put(cbr_m, bname, head(cand))
        } else {
            cbr_m
        };
        xa_air_opt_l_build_pt_cbr_maps(blocks, al_wrap((b + 1)), nb, nu, npt, ncbr)
    }
}

/// First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
/// `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
/// Returns `(pt-m cands-rev want nw)`.
pub fn xa_air_opt_l_pt_cbr_scan(blocks: Val, b: Val, nb: Val, pt_m: Val, cands: Val, want: Val, nw: i64) -> Val {
    if (b >= nb) {
        vec![pt_m, cands, want, nw]
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let pt = xa_air_opt_l_passthru_target(blk);
        let cand = (if pt.is_none() { xa_air_opt_l_cbr_candidate(blk) } else { None });
        if (!pt.is_none()) {
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, map_put(pt_m, bname, pt), cands, want, nw)
        } else if cand.is_none() {
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cands, want, nw)
        } else {
            let wr = xa_air_opt_l_cbr_want_names(tail(cand), want, nw);
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cons(cons(bname, cand), cands), head(wr), tail(wr))
        }
    }
}

/// Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
pub fn xa_air_opt_l_cbr_want_names(names: Val, want: Val, nw: i64) -> Val {
    if names.is_none() {
        cons(want, nw)
    } else if want.contains_key(head(names)) {
        xa_air_opt_l_cbr_want_names(tail(names), want, nw)
    } else {
        xa_air_opt_l_cbr_want_names(tail(names), map_put(want, head(names), nw), al_wrap((nw + 1)))
    }
}

/// Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
/// xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_ops(wl: Val, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if wl.is_none() {
        cnt
    } else {
        let op = head(wl);
        let rem = tail(wl);
        if (!pairp(op)) {
            xa_air_opt_l_cbr_count_ops(rem, want, cnt)
        } else {
            let tag = head(op);
            if al_eq(tag, sym("var")) {
                let k = want.get(head(tail(op)));
                if k.is_none() {
                    xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                } else {
                    xa_air_opt_l_cbr_count_ops(rem, want, i64_vec_set(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1))))
                }
            } else if al_eq(tag, sym("blk-ref")) {
                let args = nth(2, op);
                xa_air_opt_l_cbr_count_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), want, cnt)
            } else if al_eq(tag, sym("sw-arm")) {
                let bref = nth(2, op);
                if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                    let args = nth(2, bref);
                    xa_air_opt_l_cbr_count_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), want, cnt)
                } else {
                    xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                }
            } else {
                xa_air_opt_l_cbr_count_ops(rem, want, cnt)
            }
        }
    }
}

/// Counts wanted-name uses over one block's instruction arguments.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_insts(insts: Val, i: i64, n: i64, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        cnt
    } else {
        xa_air_opt_l_cbr_count_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, cnt))
    }
}

/// Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_blks(blocks: Val, b: i64, nb: i64, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if (b >= nb) {
        cnt
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        xa_air_opt_l_cbr_count_blks(blocks, al_wrap((b + 1)), nb, want, xa_air_opt_l_cbr_count_ops((if term.is_none() { None } else { xa_air_term_args(term) }), want, xa_air_opt_l_cbr_count_insts(insts, 0, insts.len(), want, cnt)))
    }
}

/// True when every name of a candidate has exactly one use in the counter slots.
pub fn xa_air_opt_l_cbr_single_slots_p(names: Val, want: Val, cnt: Val) -> Val {
    if names.is_none() {
        true
    } else {
        if (al_vec_ref(cnt, want.get(head(names))) == 1) {
            xa_air_opt_l_cbr_single_slots_p(tail(names), want, cnt)
        } else {
            None
        }
    }
}

/// Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
pub fn xa_air_opt_l_cbr_collect(cands_rev: Val, want: Val, cnt: Val, cbr_m: Val) -> Val {
    if cands_rev.is_none() {
        cbr_m
    } else {
        let c = head(cands_rev);
        xa_air_opt_l_cbr_collect(tail(cands_rev), want, cnt, if al_truthy(&(xa_air_opt_l_cbr_single_slots_p(tail(tail(c)), want, cnt))) {
            map_put(cbr_m, head(c), head(tail(c)))
        } else {
            cbr_m
        })
    }
}

/// Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
/// only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
pub fn xa_air_opt_l_pt_cbr_maps(blocks: Val, nb: i64) -> Val {
    let sc = xa_air_opt_l_pt_cbr_scan(blocks, 0, nb, HashMap::new(), None, HashMap::new(), 0);
    let cands = nth(1, sc);
    let nw = nth(3, sc);
    if cands.is_none() {
        cons(nth(0, sc), HashMap::new())
    } else if (nw > xa_air_opt_dense_cap()) {
        xa_air_opt_l_build_pt_cbr_maps(blocks, 0, nb, None, HashMap::new(), HashMap::new())
    } else {
        let cnt = xa_air_opt_l_cbr_count_blks(blocks, 0, nb, nth(2, sc), vec![0; ((if (nw == 0) { 1 } else { nw })) as usize]);
        cons(nth(0, sc), xa_air_opt_l_cbr_collect(cands, nth(2, sc), cnt, HashMap::new()))
    }
}

/// Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
pub fn xa_air_opt_l_scan_pred_selects(insts: Val, i: Val, n: Val, def_m: Val, sel_m: Val, arg_op: Val) -> Val {
    if (i >= n) {
        let kind = xa_air_opt_val_kind(arg_op, def_m);
        if al_eq(kind, sym("k-nil")) {
            sym("nil-val")
        } else if al_eq(kind, sym("k-non-nil")) {
            sym("non-nil-val")
        } else {
            sel_m.get(xa_air_v_op_arg1(arg_op))
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        if (!stringp(d0)) {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        } else if ((opstr == "h.const") && pairp(args)) {
            let atag = xa_air_v_op_tag(nth(0, args));
            if al_eq(atag, sym("imm-nil")) {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-nil")]), sel_m, arg_op)
            } else if (al_eq(atag, sym("imm-t")) ||
                al_eq(atag, sym("imm-sym")) ||
                al_eq(atag, sym("imm-i")) ||
                al_eq(atag, sym("imm-f")) ||
                al_eq(atag, sym("imm-str")) ||
                al_eq(atag, sym("imm-data"))) {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-non-nil")]), sel_m, arg_op)
            } else {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
            }
        } else if (opstr == "l.tag") {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-non-nil")]), sel_m, arg_op)
        } else if ((opstr == "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            let c_op = nth(0, args);
            let tk = xa_air_opt_val_kind(nth(1, args), def_m);
            let fk = xa_air_opt_val_kind(nth(2, args), def_m);
            let nsel = if (al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
                    (!tk.is_none()) &&
                    (!fk.is_none()) &&
                    (!(al_eq(tk, fk)))) {
                map_put(sel_m, d0, vec![c_op, al_eq(tk, sym("k-non-nil"))])
            } else {
                sel_m
            };
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, nsel, arg_op)
        } else {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        }
    }
}

/// Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
pub fn xa_air_opt_l_resolve_blkref(bref: Val, pt_m: Val, visited: Val, steps: Val) -> Val {
    if ((steps >= 32) || (!(pairp(bref) && al_eq(head(bref), sym("blk-ref"))))) {
        bref
    } else {
        let bname = nth(1, bref);
        let bargs = nth(2, bref);
        if ((!bargs.is_none()) || visited.contains_key(bname)) {
            bref
        } else {
            let tgt = pt_m.get(bname);
            if tgt.is_none() {
                bref
            } else {
                xa_air_opt_l_resolve_blkref(tgt, pt_m, map_put(visited, bname, true), al_wrap((steps + 1)))
            }
        }
    }
}

/// Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
pub fn xa_air_opt_l_thread_op(opnd: Val, pt_m: Val) -> Val {
    if (!pairp(opnd)) {
        cons(opnd, None)
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("blk-ref")) {
            let res = xa_air_opt_l_resolve_blkref(opnd, pt_m, HashMap::new(), 0);
            cons(res, (!(al_eq(res, opnd))))
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = nth(2, opnd);
            let res = xa_air_opt_l_resolve_blkref(bref, pt_m, HashMap::new(), 0);
            if al_eq(res, bref) {
                cons(opnd, None)
            } else {
                cons(vec![sym("sw-arm"), nth(1, opnd), res], true)
            }
        } else {
            cons(opnd, None)
        }
    }
}

/// Threads passthrough targets across an operand list for terminators or h.case instructions.
pub fn xa_air_opt_l_thread_ops(ops: Val, pt_m: Val, acc: Val, chg: Val) -> Val {
    if ops.is_none() {
        cons(reverse(acc), chg)
    } else {
        let r = xa_air_opt_l_thread_op(head(ops), pt_m);
        xa_air_opt_l_thread_ops(tail(ops), pt_m, cons(head(r), acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
pub fn xa_air_opt_l_thread_br_arm(bref: Val, cname: Val, truth_p: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(bref), sym("blk-ref")))) {
        cons(bref, None)
    } else {
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        if (pairp(bargs) &&
            tail(bargs).is_none() &&
            al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) &&
            (xa_air_v_op_arg1(head(bargs)) == cname)) {
            let cbr = cbr_m.get(bname);
            if ((!cbr.is_none()) && al_eq(nth(0, cbr), sym("b1-direct"))) {
                let raw = (if al_truthy(&(truth_p)) { nth(1, cbr) } else { nth(2, cbr) });
                let res = if (pt_m.len() == 0) {
                    raw
                } else {
                    xa_air_opt_l_resolve_blkref(raw, pt_m, HashMap::new(), 0)
                };
                cons(res, true)
            } else {
                cons(bref, None)
            }
        } else {
            cons(bref, None)
        }
    }
}

/// Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
pub fn xa_air_opt_l_thread_cbr_term(term: Val, insts: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (term.is_none() || (cbr_m.len() == 0)) {
        cons(term, None)
    } else {
        let top = xa_air_term_op(term).to_string();
        let targs = xa_air_term_args(term);
        if ((top == "br") &&
            pairp(targs) &&
            pairp(tail(targs)) &&
            pairp(tail(tail(targs))) &&
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var"))) {
            let cname = xa_air_v_op_arg1(nth(0, targs));
            let tr = xa_air_opt_l_thread_br_arm(nth(1, targs), cname, true, pt_m, cbr_m);
            let fr = xa_air_opt_l_thread_br_arm(nth(2, targs), cname, None, pt_m, cbr_m);
            if (al_truthy(&(tail(tr))) || al_truthy(&(tail(fr)))) {
                cons(
                    xa_air_mk_term(
                        "br",
                        vec![nth(0, targs), head(tr), head(fr)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    ),
                    true
                )
            } else {
                cons(term, None)
            }
        } else if (!((top == "jump") &&
            pairp(targs) &&
            tail(targs).is_none() &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))) {
            cons(term, None)
        } else {
            let bref = head(targs);
            let bname = xa_air_v_op_arg1(bref);
            let bargs = xa_air_v_op_arg2(bref);
            let cbr = (if (pairp(bargs) && tail(bargs).is_none()) { cbr_m.get(bname) } else { None });
            if cbr.is_none() {
                cons(term, None)
            } else {
                let arg_op = head(bargs);
                let ckind = nth(0, cbr);
                let t_ref0 = nth(1, cbr);
                let f_ref0 = nth(2, cbr);
                let t_ref = if (pt_m.len() == 0) {
                    t_ref0
                } else {
                    xa_air_opt_l_resolve_blkref(t_ref0, pt_m, HashMap::new(), 0)
                };
                let f_ref = if (pt_m.len() == 0) {
                    f_ref0
                } else {
                    xa_air_opt_l_resolve_blkref(f_ref0, pt_m, HashMap::new(), 0)
                };
                if (!(al_eq(xa_air_v_op_tag(arg_op), sym("var")))) {
                    cons(term, None)
                } else if al_eq(ckind, sym("b1-direct")) {
                    cons(
                        xa_air_mk_term("br", vec![arg_op, t_ref, f_ref], xa_air_term_src(term), xa_air_term_attrs(term)),
                        true
                    )
                } else {
                    let si = xa_air_opt_l_scan_pred_selects(insts, 0, insts.len(), HashMap::new(), HashMap::new(), arg_op);
                    let want_non_nil_for_t = al_eq(ckind, sym("val-not-nil"));
                    if si.is_none() {
                        cons(term, None)
                    } else if (al_eq(si, sym("nil-val")) || al_eq(si, sym("non-nil-val"))) {
                        let target = (if al_eq(al_eq(si, sym("non-nil-val")), want_non_nil_for_t) { t_ref } else { f_ref });
                        cons(xa_air_mk_term("jump", vec![target], xa_air_term_src(term), xa_air_term_attrs(term)), true)
                    } else {
                        let flag_op = nth(0, si);
                        let flag_to_t = al_eq(nth(1, si), want_non_nil_for_t);
                        cons(
                            xa_air_mk_term(
                                "br",
                                vec![
                                    flag_op,
                                    (if al_truthy(&(flag_to_t)) { t_ref } else { f_ref }),
                                    (if al_truthy(&(flag_to_t)) { f_ref } else { t_ref })
                                ],
                                xa_air_term_src(term),
                                xa_air_term_attrs(term)
                            ),
                            true
                        )
                    }
                }
            }
        }
    }
}

/// Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
pub fn xa_air_opt_l_thread_term(term: Val, insts: Val, pt_m: Val, cbr_m: Val) -> Val {
    if term.is_none() {
        cons(None, None)
    } else {
        let cr = xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m);
        let t1 = head(cr);
        let cchg = tail(cr);
        if (!cchg.is_none()) {
            cr
        } else {
            let opstr = xa_air_term_op(t1).to_string();
            if ((pt_m.len() > 0) && ((opstr == "jump") || (opstr == "br") || (opstr == "switch"))) {
                let r = xa_air_opt_l_thread_ops(xa_air_term_args(t1), pt_m, None, None);
                if tail(r).is_none() {
                    cons(t1, None)
                } else {
                    cons(xa_air_mk_term(xa_air_term_op(t1), head(r), xa_air_term_src(t1), xa_air_term_attrs(t1)), true)
                }
            } else {
                cons(t1, None)
            }
        }
    }
}

/// Threads passthrough block references embedded inside h.case instructions within a block.
pub fn xa_air_opt_l_thread_insts(insts: Val, i: Val, n: Val, pt_m: Val, acc: Val, chg: Val) -> Val {
    if ((i >= n) || (pt_m.len() == 0)) {
        if (chg.is_none() || (pt_m.len() == 0)) {
            cons(insts, None)
        } else {
            cons(xa_air_list_to_vec(reverse(acc)), chg)
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let ir = if ((op == "h.case") || al_eq(op, sym("h.case"))) {
            {
                let r = xa_air_opt_l_thread_ops(xa_air_inst_args(ins), pt_m, None, None);
                if tail(r).is_none() {
                    cons(ins, None)
                } else {
                    cons(
                        xa_air_mk_inst(
                            xa_air_inst_dsts(ins),
                            op,
                            head(r),
                            xa_air_inst_facts(ins),
                            xa_air_inst_src(ins),
                            xa_air_inst_attrs(ins)
                        ),
                        true
                    )
                }
            }
        } else {
            cons(ins, None)
        };
        xa_air_opt_l_thread_insts(insts, al_wrap((i + 1)), n, pt_m, cons(head(ir), acc), (if al_truthy(&(chg)) { chg } else { tail(ir) }))
    }
}

/// Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
pub fn xa_air_opt_l_thread_blks_opt(blocks: Val, b: Val, nb: Val, pt_m: Val, cbr_m: Val, scan_insts_p: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons(xa_air_list_to_vec(reverse(acc)), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let ir = if al_truthy(&(scan_insts_p)) {
            xa_air_opt_l_thread_insts(insts, 0, insts.len(), pt_m, None, None)
        } else {
            cons(insts, None)
        };
        let tr = xa_air_opt_l_thread_term((if pairp(be) { head(be) } else { None }), insts, pt_m, cbr_m);
        let bchg = al_or(tail(ir), || tail(tr));
        let nblk = if bchg.is_none() {
            blk
        } else {
            xa_air_mk_blk(
                (if pairp(ba) { head(ba) } else { None }),
                (if pairp(bb) { head(bb) } else { None }),
                (if pairp(bc) { head(bc) } else { None }),
                head(ir),
                head(tr),
                (if pairp(bf) { head(bf) } else { None })
            )
        };
        xa_air_opt_l_thread_blks_opt(blocks, al_wrap((b + 1)), nb, pt_m, cbr_m, scan_insts_p, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Applies instruction and terminator jump threading across every block in a function.
pub fn xa_air_opt_l_thread_blks(blocks: Val, b: Val, nb: Val, pt_m: Val, cbr_m: Val, acc: Val, chg: Val) -> Val {
    xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, true, acc, chg)
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
pub fn xa_air_opt_l_jump_thread_core_opt(blocks: Val, scan_insts_p: Val) -> Val {
    let nb = blocks.len();
    let maps = xa_air_opt_l_pt_cbr_maps(blocks, nb);
    let pt_m = head(maps);
    let cbr_m = tail(maps);
    if ((pt_m.len() == 0) && (cbr_m.len() == 0)) {
        cons(blocks, None)
    } else {
        xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, cbr_m, scan_insts_p, None, None)
    }
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
pub fn xa_air_opt_l_jump_thread_core(blocks: Val) -> Val {
    xa_air_opt_l_jump_thread_core_opt(blocks, true)
}

/// Standalone AIR-L jump-threading pass on a function.
pub fn xa_air_opt_l_jump_thread(fn_: Val) -> Val {
    let tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(fn_));
    if tail(tr).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(tr))
    }
}

/// Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
pub fn xa_air_opt_l_cfg_dce(fn_: Val) -> Val {
    let blocks0 = xa_air_fn_blocks(fn_);
    let blkidx0 = xa_air_fn_blkidx(fn_);
    let tr = xa_air_opt_l_jump_thread_core(blocks0);
    let pr = xa_air_opt_prune_unreachable_core(head(tr), blkidx0);
    let dr = xa_air_opt_dce_core(nth(0, pr), nth(1, pr));
    if (al_truthy(&(tail(tr))) || al_truthy(&(nth(2, pr))) || al_truthy(&(tail(dr)))) {
        xa_air_opt_rebuild_fn(fn_, head(dr))
    } else {
        fn_
    }
}

/// Fast-path predicate for common pure/read-only AIR-H and AIR-L ops that never act as GVN memory/GC barriers
/// when carrying no attribute overrides, dispatching by 1st and 3rd character to avoid xa-air-op-info scans.
pub fn xa_air_opt_gvn_nonbarrier_fast_p(op: Val) -> Val {
    if (op.len() < 3) {
        None
    } else {
        let c0 = al_at(op, 0);
        let c2 = al_at(op, 2);
        if (c0 == 104) {
            if (c2 == 99) {
                ((op == "h.const") || ((op == "h.car") || (op == "h.cdr")))
            } else if (c2 == 101) {
                (op == "h.eq")
            } else if (c2 == 102) {
                (
                    (op == "h.fx.add") ||
                    (
                        (op == "h.fx.sub") ||
                        (
                            (op == "h.fx.mul") ||
                            (
                                (op == "h.fx.and") ||
                                (
                                    (op == "h.fx.or") ||
                                    (
                                        (op == "h.fx.xor") ||
                                        (
                                            (op == "h.fx.shl") ||
                                            (
                                                (op == "h.fx.shr") ||
                                                (
                                                    (op == "h.fx.eq") ||
                                                    ((op == "h.fx.lt") || ((op == "h.fx.gt") || ((op == "h.fx.le") || (op == "h.fx.ge"))))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            } else if (c2 == 105) {
                (op == "h.is")
            } else if (c2 == 110) {
                (op == "h.null?")
            } else if (c2 == 114) {
                (op == "h.refine")
            } else if (c2 == 115) {
                ((op == "h.str.len") || (op == "h.str.byte"))
            } else if (c2 == 118) {
                ((op == "h.vec.len") || (op == "h.vec.ref"))
            } else {
                None
            }
        } else if (!(c0 == 108)) {
            None
        } else if (c2 == 97) {
            ((op == "l.add") || ((op == "l.and") || (op == "l.add.ovf")))
        } else if (c2 == 101) {
            (op == "l.eq")
        } else if (c2 == 102) {
            (
                (op == "l.fix.word") ||
                (
                    (op == "l.fadd") ||
                    (
                        (op == "l.fsub") ||
                        (
                            (op == "l.fmul") ||
                            ((op == "l.fdiv") || ((op == "l.fsqrt") || ((op == "l.fma") || (op == "l.fcmp"))))
                        )
                    )
                )
            )
        } else if (c2 == 103) {
            ((op == "l.gt") || (op == "l.ge"))
        } else if (c2 == 108) {
            (
                (op == "l.load") ||
                ((op == "l.loadx") || ((op == "l.load.imm") || ((op == "l.lt") || (op == "l.le"))))
            )
        } else if (c2 == 109) {
            ((op == "l.mul") || (op == "l.mul.ovf"))
        } else if (c2 == 110) {
            ((op == "l.ne") || ((op == "l.neg") || (op == "l.not")))
        } else if (c2 == 111) {
            (op == "l.or")
        } else if (c2 == 115) {
            (
                (op == "l.sub") ||
                (
                    (op == "l.sub.ovf") ||
                    (
                        (op == "l.shl") ||
                        ((op == "l.shr") || ((op == "l.sar") || ((op == "l.select") || (op == "l.sext"))))
                    )
                )
            )
        } else if (c2 == 116) {
            ((op == "l.tag") || (op == "l.tc.load"))
        } else if (c2 == 117) {
            ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))))
        } else if (c2 == 118) {
            (op == "l.val.bits")
        } else if (c2 == 120) {
            (op == "l.xor")
        } else if (c2 == 122) {
            (op == "l.zext")
        } else {
            None
        }
    }
}

/// Reuse is bounded by calls, allocation, mutation, synchronization and GC. In particular,
/// raw l.val.bits (and raw loads from heap memory) must not be kept live across a safepoint.
pub fn xa_air_opt_gvn_barrier_p(op: Val, attrs: Val) -> Val {
    if (attrs.is_none() && al_truthy(&(xa_air_opt_gvn_nonbarrier_fast_p(op)))) {
        None
    } else {
        let info = xa_air_op_info(op);
        if info.is_none() {
            true
        } else {
            if (!((nth(4, info) & 158) == 0)) {
                true
            } else {
                if (!((nth(5, info) & 193) == 0)) {
                    true
                } else {
                    if (op == "l.gc.check") {
                        true
                    } else {
                        (if (op == "h.case") { true } else { xa_air_opt_gvn_special_attrs_p(attrs) })
                    }
                }
            }
        }
    }
}

/// Explicit effects, reuse, or safepoints must not be discarded or crossed by GVN.
pub fn xa_air_opt_gvn_special_attrs_p(attrs: Val) -> Val {
    if (!pairp(attrs)) {
        None
    } else if al_truthy(&(xa_air_opt_gvn_special_key_p(head(attrs)))) {
        true
    } else {
        xa_air_opt_gvn_special_attrs_p(tail(attrs))
    }
}

/// Tests one attribute entry (an atom, or a list headed by its key) against eff/effects/safepoint/reuse.
pub fn xa_air_opt_gvn_special_key_p(it: Val) -> Val {
    let k = (if pairp(it) { head(it) } else { it }).to_string();
    ((k == "eff") || ((k == "effects") || ((k == "safepoint") || (k == "reuse"))))
}

/// Tests whether an attribute or fact list has an entry keyed `key` (an atom, or a list headed by it), matching
/// xa-air-v-has-tag-p without printing list entries.
pub fn xa_air_opt_tags_has_p(items: Val, key: Val) -> Val {
    if (!pairp(items)) {
        None
    } else if ((if pairp(head(items)) { head(head(items)) } else { head(items) }).to_string() == key) {
        true
    } else {
        xa_air_opt_tags_has_p(tail(items), key)
    }
}

/// True for AIR-H numeric comparison opcodes that are total, NaN-free, and trap-free when both operands carry fix facts.
pub fn xa_air_opt_h_fix2_cmp_p(op: Val) -> Val {
    if ((op.len() < 4) || (!(al_at(op, 0) == 104))) {
        None
    } else {
        let c2 = al_at(op, 2);
        if (c2 == 108) {
            ((op == "h.lt") || (op == "h.le"))
        } else if (c2 == 103) {
            ((op == "h.gt") || (op == "h.ge"))
        } else if (c2 == 110) {
            (op == "h.num.eq")
        } else if (c2 == 102) {
            (
                (op == "h.fx.lt") ||
                ((op == "h.fx.le") || ((op == "h.fx.gt") || ((op == "h.fx.ge") || (op == "h.fx.eq"))))
            )
        } else {
            None
        }
    }
}

/// Scans `attrs` once to confirm both `(k0 "fix")` and `(k1 "fix")` are present (`bits`: 1=k0, 2=k1).
pub fn xa_air_opt_h_both_fix_attrs_loop(attrs: Val, bits: Val) -> Val {
    if (bits == 3) {
        true
    } else if (!pairp(attrs)) {
        None
    } else {
        let it = head(attrs);
        if (pairp(it) && pairp(tail(it)) && (nth(1, it) == "fix")) {
            let k = (if stringp(head(it)) { head(it) } else { head(it).to_string() });
            if (k == "k0") {
                xa_air_opt_h_both_fix_attrs_loop(tail(attrs), (bits | 1))
            } else if (k == "k1") {
                xa_air_opt_h_both_fix_attrs_loop(tail(attrs), (bits | 2))
            } else {
                xa_air_opt_h_both_fix_attrs_loop(tail(attrs), bits)
            }
        } else {
            xa_air_opt_h_both_fix_attrs_loop(tail(attrs), bits)
        }
    }
}

/// True when `attrs` carries both `(k0 "fix")` and `(k1 "fix")` from AIR-H fact narrowing.
pub fn xa_air_opt_h_both_fix_attrs_p(attrs: Val) -> Val {
    (if pairp(attrs) { xa_air_opt_h_both_fix_attrs_loop(attrs, 0) } else { None })
}

/// Returns the logical complement predicate key for proven-fixnum AIR-H comparisons (`lt <-> ge`, `le <-> gt`), else nil.
pub fn xa_air_opt_gvn_neg_key(key: Val) -> Val {
    if ((!stringp(key)) || (key.len() < 11) || (!(al_at(key, 0) == 104)) || (!(al_at(key, 2) == 102))) {
        None
    } else {
        let p = (&key[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (p == "h.fxcmp.lt:") {
            concat("h.fxcmp.ge:", (&key[11..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else if (p == "h.fxcmp.ge:") {
            concat("h.fxcmp.lt:", (&key[11..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else if (p == "h.fxcmp.le:") {
            concat("h.fxcmp.gt:", (&key[11..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else if (p == "h.fxcmp.gt:") {
            concat("h.fxcmp.le:", (&key[11..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            None
        }
    }
}

/// Selects only single-result expressions whose reuse never creates an effect or hoists a trap,
/// dispatching by prefix character to avoid scanning all op names on every instruction.
pub fn xa_air_opt_gvn_op_p(op: Val, hi: Val) -> Val {
    if (op.len() < 3) {
        None
    } else {
        let c0 = al_at(op, 0);
        let c2 = al_at(op, 2);
        if al_truthy(&(hi)) {
            if (c0 == 104) {
                (if (c2 == 99) { ((op == "h.car") || (op == "h.cdr")) } else { (if (c2 == 102) { (
                    (op == "h.fx.lt") ||
                    ((op == "h.fx.le") || ((op == "h.fx.gt") || ((op == "h.fx.ge") || (op == "h.fx.eq"))))
                ) } else { (if (c2 == 103) { ((op == "h.gt") || (op == "h.ge")) } else { (if (c2 == 105) { (op == "h.is") } else { (if (c2 == 108) { ((op == "h.lt") || (op == "h.le")) } else { (if (c2 == 110) { ((op == "h.null?") || (op == "h.num.eq")) } else { (if (c2 == 115) { ((op == "h.str.len") || (op == "h.str.byte")) } else { (if (c2 == 118) { (op == "h.vec.len") } else { None }) }) }) }) }) }) }) })
            } else {
                None
            }
        } else {
            if (c0 == 108) {
                (if (c2 == 97) { (op == "l.and") } else { (if (c2 == 101) { (op == "l.eq") } else { (if (c2 == 102) { (op == "l.fix.word") } else { (if (c2 == 108) { ((op == "l.load.imm") || (op == "l.load")) } else { (if (c2 == 110) { (op == "l.ne") } else { (if (c2 == 117) { (op == "l.ult") } else { (if (c2 == 118) { (op == "l.val.bits") } else { None }) }) }) }) }) }) })
            } else {
                None
            }
        }
    }
}

/// Keys a proven-fixnum AIR-H comparison under canonical `h.fxcmp.<op>:` prefixes.
pub fn xa_air_opt_gvn_fxcmp_key(op: Val, a: Val, b: Val) -> Val {
    let atag = xa_air_v_op_tag(a);
    let btag = xa_air_v_op_tag(b);
    let ck = (if ((op == "h.lt") || (op == "h.fx.lt")) { "h.fxcmp.lt" } else { (if ((op == "h.ge") || (op == "h.fx.ge")) { "h.fxcmp.ge" } else { (if ((op == "h.le") || (op == "h.fx.le")) { "h.fxcmp.le" } else { (if ((op == "h.gt") || (op == "h.fx.gt")) { "h.fxcmp.gt" } else { (if ((op == "h.num.eq") || (op == "h.fx.eq")) { "h.fxcmp.eq" } else { None }) }) }) }) });
    if ck.is_none() {
        None
    } else if (al_eq(atag, sym("var")) && al_eq(btag, sym("var"))) {
        let an = xa_air_v_op_arg1(a);
        concat(ck, ":v", an.len().to_string(), ":", an, xa_air_v_op_arg1(b))
    } else if (al_eq(atag, sym("var")) && al_eq(btag, sym("imm-i"))) {
        concat(ck, ":vi:", xa_air_v_op_arg1(a), ":", xa_air_v_op_arg1(b).to_string())
    } else if (al_eq(atag, sym("imm-i")) && al_eq(btag, sym("var"))) {
        concat(ck, ":iv:", xa_air_v_op_arg1(a).to_string(), ":", xa_air_v_op_arg1(b))
    } else {
        None
    }
}

/// Keys equality-to-immediate and unsigned bounds tests, preserving the direction of l.ult.
pub fn xa_air_opt_gvn_test_key(op: Val, a: Val, b: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(a), sym("var")) && al_eq(xa_air_v_op_tag(b), sym("imm-i"))) {
        concat(op, ":i", xa_air_v_op_arg1(b).to_string(), ":", xa_air_v_op_arg1(a))
    } else if ((!(op == "l.ult")) &&
        al_eq(xa_air_v_op_tag(b), sym("var")) &&
        al_eq(xa_air_v_op_tag(a), sym("imm-i"))) {
        concat(op, ":i", xa_air_v_op_arg1(a).to_string(), ":", xa_air_v_op_arg1(b))
    } else if (al_eq(xa_air_v_op_tag(a), sym("var")) && al_eq(xa_air_v_op_tag(b), sym("var"))) {
        let an = xa_air_v_op_arg1(a);
        concat(op, ":v", an.len().to_string(), ":", an, xa_air_v_op_arg1(b))
    } else {
        None
    }
}

/// Keys an eligible expression; length-prefix the arbitrary part of a two-name key.
pub fn xa_air_opt_gvn_key(op: Val, args: Val, attrs: Val, hi: Val, valtbl: Val) -> Val {
    let a = head(args);
    let b = head(tail(args));
    let atag = xa_air_v_op_tag(a);
    let btag = xa_air_v_op_tag(b);
    if (pairp(args) && tail(args).is_none() && al_eq(atag, sym("var"))) {
        concat(op, ":", xa_air_v_op_arg1(a))
    } else if (al_truthy(&(hi)) && (op == "h.is") && al_eq(atag, sym("imm-kind")) && al_eq(btag, sym("var"))) {
        concat(op, ":", xa_air_v_op_arg1(a), ":", xa_air_v_op_arg1(b))
    } else if (al_truthy(&(hi)) &&
        (op == "h.str.byte") &&
        al_eq(atag, sym("var")) &&
        (al_eq(btag, sym("var")) || al_eq(btag, sym("imm-i")))) {
        let an = xa_air_v_op_arg1(a);
        if al_eq(btag, sym("var")) {
            concat("h.str.byte:v", an.len().to_string(), ":", an, xa_air_v_op_arg1(b))
        } else {
            concat("h.str.byte:i", xa_air_v_op_arg1(b).to_string(), ":", an)
        }
    } else if (al_truthy(&(hi)) &&
        al_truthy(&(xa_air_opt_h_fix2_cmp_p(op))) &&
        al_truthy(&(xa_air_opt_h_both_fix_attrs_p(attrs)))) {
        xa_air_opt_gvn_fxcmp_key(op, a, b)
    } else if ((!al_truthy(&(hi))) && (op == "l.and") && al_eq(atag, sym("var")) && al_eq(btag, sym("imm-i"))) {
        let k = xa_air_v_op_arg1(b);
        if (k == 7) {
            concat("l.and:7:", xa_air_v_op_arg1(a))
        } else if (k == 248) {
            concat("l.and:248:", xa_air_v_op_arg1(a))
        } else {
            None
        }
    } else if ((!al_truthy(&(hi))) && ((op == "l.eq") || (op == "l.ne") || (op == "l.ult"))) {
        xa_air_opt_gvn_test_key(op, a, b)
    } else if ((!al_truthy(&(hi))) &&
        ((op == "l.load.imm") || (op == "l.load")) &&
        al_eq(atag, sym("imm-type")) &&
        (al_eq(btag, sym("var")) || al_eq(btag, sym("imm-data"))) &&
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) &&
        ((op == "l.load.imm") ||
            al_eq(btag, sym("imm-data")) ||
            al_truthy(&(xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(b), valtbl), "val"))) ||
            al_truthy(&(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(b), valtbl), "immutable"))))) {
        let ty = xa_air_v_op_arg1(a);
        concat(op, (if al_eq(btag, sym("var")) { ":var:" } else { ":data:" }), (xa_air_v_op_arg1(nth(2, args))).to_string(), ":", (if stringp(ty) { ty } else { format_sexp(ty) }), ":", xa_air_v_op_arg1(b))
    } else {
        None
    }
}

/// Scans for at least two potentially reusable expressions before building predecessor maps.
pub fn xa_air_opt_gvn_cands_insts(insts: Val, i: Val, n: Val, seen: Val, hi: Val) -> Val {
    if ((i >= n) || (seen >= 2)) {
        seen
    } else {
        let op0 = xa_air_inst_op(al_vec_ref(insts, i));
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        xa_air_opt_gvn_cands_insts(insts, al_wrap((i + 1)), n, (if al_truthy(&(xa_air_opt_gvn_op_p(op, hi))) { al_wrap((seen + 1)) } else { seen }), hi)
    }
}

/// Avoids a dataflow pass on functions too small to have a redundant expression.
pub fn xa_air_opt_gvn_cands_blks_p(blocks: Val, b: Val, nb: Val, seen: Val, hi: Val) -> Val {
    if (seen >= 2) {
        true
    } else if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let nseen = xa_air_opt_gvn_cands_insts(insts, 0, insts.len(), seen, hi);
        xa_air_opt_gvn_cands_blks_p(blocks, al_wrap((b + 1)), nb, nseen, hi)
    }
}

/// Source blocks are visited once, with all of a source's edges processed together. A duplicate can only be
/// the head of the predecessor list. Do not scan the accumulated fan-in of shared traps and switch targets.
// local
fn xa_air_opt_gvn_pred_add(s: Val, b: i64, m: Val) -> Val {
    let prev = m.get(s);
    if al_eq(prev, sym("handler")) {
        m
    } else if (pairp(prev) && (head(prev) == b)) {
        m
    } else {
        map_put(m, s, cons(b, prev))
    }
}

/// Records a source block's blk-ref and sw-arm targets during the single RPO visit to that source.
// local
fn xa_air_opt_l_spred_args(args: Val, b: i64, blkidx: Val, spred_m: Val) -> Val {
    if args.is_none() {
        spred_m
    } else {
        let a = head(args);
        let tag = (if pairp(a) { head(a) } else { None });
        let s = (if al_eq(tag, sym("blk-ref")) { blkidx.get(nth(1, a)) } else { (if al_eq(tag, sym("sw-arm")) { {
            let bref = nth(2, a);
            if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                blkidx.get(nth(1, bref))
            } else {
                None
            }
        } } else { None }) });
        xa_air_opt_l_spred_args(tail(args), b, blkidx, (if s.is_none() { spred_m } else { xa_air_opt_gvn_pred_add(s, b, spred_m) }))
    }
}

/// Marks body-level transfers because they do not execute the source block's normal exit.
pub fn xa_air_opt_gvn_abnormal_args(args: Val, blkidx: Val, preds: Val) -> Val {
    if args.is_none() {
        preds
    } else {
        let a = head(args);
        let ref_ = (if al_eq(xa_air_v_op_tag(a), sym("sw-arm")) { nth(2, a) } else { a });
        let s = (if al_eq(xa_air_v_op_tag(ref_), sym("blk-ref")) { blkidx.get(nth(1, ref_)) } else { None });
        xa_air_opt_gvn_abnormal_args(tail(args), blkidx, (if s.is_none() { preds } else { map_put(preds, s, sym("handler")) }))
    }
}

/// Marks handler targets so they cannot inherit a source block's normal-exit state.
/// h.case is a body-level dispatch outside the optimizer's normal RPO model; skip GVN for that function.
pub fn xa_air_opt_gvn_body_preds(insts: Val, i: Val, n: Val, blkidx: Val, preds: Val) -> Val {
    if (i >= n) {
        preds
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        if ((op == "h.case") || al_eq(op, sym("h.case"))) {
            None
        } else if ((op == "h.catch.enter") || al_eq(op, sym("h.catch.enter"))) {
            xa_air_opt_gvn_body_preds(insts, al_wrap((i + 1)), n, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, preds))
        } else {
            xa_air_opt_gvn_body_preds(insts, al_wrap((i + 1)), n, blkidx, preds)
        }
    }
}

/// Builds predecessor lists from reachable blocks, rejecting unmodelled transfers in the same scan.
pub fn xa_air_opt_gvn_preds(rpo: Val, blocks: Val, blkidx: Val, preds: Val) -> Val {
    if (preds.is_none() || rpo.is_none()) {
        preds
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let p1 = if term.is_none() {
            preds
        } else {
            xa_air_opt_l_spred_args(xa_air_term_args(term), b, blkidx, preds)
        };
        let insts = xa_air_blk_insts(blk);
        xa_air_opt_gvn_preds(tail(rpo), blocks, blkidx, xa_air_opt_gvn_body_preds(insts, 0, insts.len(), blkidx, p1))
    }
}

/// Records a value and its guaranteed facts so reuse cannot discard a stronger SSA fact.
pub fn xa_air_opt_gvn_def(dst: Val, facts: Val) -> Val {
    vec![xa_air_v_dst_name(dst), xa_air_v_dst_type(dst), facts]
}

/// Copies an unchanged prefix into a reverse accumulator once GVN first edits a block.
pub fn xa_air_opt_gvn_prefix(insts: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        acc
    } else {
        xa_air_opt_gvn_prefix(insts, al_wrap((i + 1)), end, cons(al_vec_ref(insts, i), acc))
    }
}

/// Reuses an available definition or materializes a predicate whose outcome is known on this path.
// local
fn xa_air_opt_gvn_insts(insts: Vec<Val>, i: i64, n: i64, av: Val, subst: Val, tests: Val, acc: Val, chg: Val, hi: Val, valtbl: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }),
            av,
            subst,
            tests,
            chg
        ]
    } else {
        let orig = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, subst) });
        let ia = (if pairp(ins) { tail(ins) } else { None });
        let dsts0 = (if pairp(ia) { head(ia) } else { None });
        let ib = (if pairp(ia) { tail(ia) } else { None });
        let op0 = (if pairp(ib) { head(ib) } else { None });
        let ic = (if pairp(ib) { tail(ib) } else { None });
        let iargs = (if pairp(ic) { head(ic) } else { None });
        let id = (if pairp(ic) { tail(ic) } else { None });
        let ie = (if pairp(id) { tail(id) } else { None });
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let eligible = xa_air_opt_gvn_op_p(op, hi);
        let dsts = (if al_truthy(&(eligible)) { dsts0 } else { None });
        let one = (pairp(dsts) && tail(dsts).is_none());
        let facts = (if (al_truthy(&(one)) && pairp(id)) { head(id) } else { None });
        let av_m = av[0];
        let av_nonempty = (av_m.len() > 0);
        let attrs = if (al_truthy(&(one)) || al_truthy(&(av_nonempty))) {
            {
                let ig = (if pairp(ie) { tail(ie) } else { None });
                if pairp(ig) {
                    head(ig)
                } else {
                    None
                }
            }
        } else {
            None
        };
        let key = if (al_truthy(&(one)) &&
                (facts.is_none() ||
                    (!(al_truthy(&(xa_air_opt_tags_has_p(facts, "unique"))) ||
                        al_truthy(&(xa_air_opt_tags_has_p(facts, "young")))))) &&
                (!al_truthy(&(xa_air_opt_gvn_special_attrs_p(attrs))))) {
            xa_air_opt_gvn_key(op, iargs, attrs, hi, valtbl)
        } else {
            None
        };
        let sub_chg = (if al_truthy(&(chg)) { chg } else { (!(al_eq(orig, ins))) });
        if key.is_none() {
            let next = if (al_truthy(&(av_nonempty)) && al_truthy(&(xa_air_opt_gvn_barrier_p(op, attrs)))) {
                xa_air_opt_pmap_empty()
            } else {
                av
            };
            let nacc = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
            xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, next, subst, tests, nacc, sub_chg, hi, valtbl)
        } else {
            let dst = head(dsts);
            let name = xa_air_v_dst_name(dst);
            let hit = (if al_truthy(&(av_nonempty)) { av_m.get(key) } else { None });
            let pred = if al_truthy(&(hi)) {
                if (op == "h.is") {
                    true
                } else {
                    (if (op == "h.null?") { true } else { xa_air_opt_h_fix2_cmp_p(op) })
                }
            } else {
                ((op == "l.eq") || ((op == "l.ne") || (op == "l.ult")))
            };
            let known = if (al_truthy(&(pred)) && al_truthy(&(av_nonempty))) {
                nth(3, av_m.get(concat("?", key)))
            } else {
                None
            };
            if (!known.is_none()) {
                let src = (if pairp(ie) { head(ie) } else { None });
                let truth = al_eq(known, sym("true"));
                let prefix = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
                xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, av, subst, map_put(tests, name, known), cons(
                    if al_truthy(&(hi)) {
                        xa_air_opt_h_b1_fold_inst(dsts, src, attrs, truth)
                    } else {
                        xa_air_opt_l_b1_fold_inst(dsts, src, attrs, truth)
                    },
                    prefix
                ), true, hi, valtbl)
            } else if (pairp(hit) &&
                al_truthy(&(xa_air_type_eq_p(xa_air_v_dst_type(dst), nth(1, hit)))) &&
                (facts.is_none() || (facts == nth(2, hit)))) {
                xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, av, map_put(subst, name, vec![sym("var"), head(hit)]), tests, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true, hi, valtbl)
            } else {
                let nacc = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
                xa_air_opt_gvn_insts(insts, al_wrap((i + 1)), n, (if hit.is_none() { xa_air_opt_pmap_add(av, key, xa_air_opt_gvn_def(dst, facts)) } else { av }), subst, (if al_truthy(&(pred)) { map_put(tests, name, key) } else { tests }), nacc, sub_chg, hi, valtbl)
            }
        }
    }
}

/// Applies branch outcome (and logical complement for proven-fixnum AIR-H comparisons) on just the corresponding edge.
pub fn xa_air_opt_gvn_in_edge(state: Val, bname: Val) -> Val {
    let av = head(state);
    let br = tail(state);
    if br.is_none() {
        av
    } else {
        let key = nth(0, br);
        let truth = (if (bname == nth(1, br)) { sym("true") } else { (if (bname == nth(2, br)) { sym("false") } else { None }) });
        if truth.is_none() {
            av
        } else {
            let def = av[0].get(key);
            let av1 = xa_air_opt_pmap_put(av, concat("?", key), vec![head(def), nth(1, def), nth(2, def), truth]);
            let nkey = xa_air_opt_gvn_neg_key(key);
            if nkey.is_none() {
                av1
            } else {
                let ndef = av[0].get(nkey);
                let origin = (if ndef.is_none() { def } else { ndef });
                xa_air_opt_pmap_put(av1, concat("?", nkey), vec![
                    head(origin),
                    nth(1, origin),
                    nth(2, origin),
                    (if al_eq(truth, sym("true")) { sym("false") } else { sym("true") })
                ])
            }
        }
    }
}

/// Intersects available definitions at a CFG join. An unvisited predecessor (including a backedge)
/// supplies no facts. Equality of the defining SSA name ensures every retained value dominates.
pub fn xa_air_opt_gvn_in_rest(preds: Val, exit_m: Val, bname: Val, av: Val) -> Val {
    if (preds.is_none() || (av[0].len() == 0)) {
        av
    } else {
        let state = exit_m.get(head(preds));
        if state.is_none() {
            xa_air_opt_pmap_empty()
        } else {
            xa_air_opt_gvn_in_rest(tail(preds), exit_m, bname, xa_air_opt_pmap_inter(av, xa_air_opt_gvn_in_edge(state, bname)))
        }
    }
}

/// Starts handler or loop-entry paths without facts not proven on each incoming edge.
pub fn xa_air_opt_gvn_in(preds: Val, exit_m: Val, bname: Val) -> Val {
    if (!pairp(preds)) {
        xa_air_opt_pmap_empty()
    } else {
        let state = exit_m.get(head(preds));
        if state.is_none() {
            xa_air_opt_pmap_empty()
        } else {
            let av0 = xa_air_opt_gvn_in_edge(state, bname);
            if tail(preds).is_none() {
                av0
            } else {
                xa_air_opt_gvn_in_rest(tail(preds), exit_m, bname, av0)
            }
        }
    }
}

/// Describes a branch only if its defining test is still available after walking the block.
pub fn xa_air_opt_gvn_branch(term: Val, av: Val, tests: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br") && (av[0].len() > 0)) {
        let args = xa_air_term_args(term);
        let c = head(args);
        let name = (if al_eq(xa_air_v_op_tag(c), sym("var")) { xa_air_v_op_arg1(c) } else { None });
        let key = (if name.is_none() { None } else { tests.get(name) });
        let tn = xa_air_v_op_arg1(nth(1, args));
        let fn_ = xa_air_v_op_arg1(nth(2, args));
        if (stringp(key) && (!(tn == fn_)) && (head(av[0].get(key)) == name)) {
            vec![key, tn, fn_]
        } else {
            None
        }
    } else {
        None
    }
}

/// Folds a branch using its known predicate or collapses two identical edges.
pub fn xa_air_opt_gvn_term(term: Val, av: Val, tests: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
        let args = xa_air_term_args(term);
        let c = head(args);
        let name = (if al_eq(xa_air_v_op_tag(c), sym("var")) { xa_air_v_op_arg1(c) } else { None });
        let key = (if name.is_none() { None } else { tests.get(name) });
        let av_m = av[0];
        let edge = (if (stringp(key) && (av_m.len() > 0)) { av_m.get(concat("?", key)) } else { None });
        let truth = (if stringp(key) { (if (name == head(edge)) { nth(3, edge) } else { None }) } else { key });
        let a = nth(1, args);
        let b = nth(2, args);
        if (al_eq(truth, sym("true")) || (a == b)) {
            xa_air_mk_term("jump", vec![a], xa_air_term_src(term), xa_air_term_attrs(term))
        } else if al_eq(truth, sym("false")) {
            xa_air_mk_term("jump", vec![b], xa_air_term_src(term), xa_air_term_attrs(term))
        } else {
            term
        }
    } else {
        term
    }
}

/// True when a terminator names no successor block (`ret`, `trap`, tail calls): its block's exit state is never read.
pub fn xa_air_opt_gvn_no_succ_p(term: Val) -> Val {
    (if term.is_none() { true } else { xa_air_opt_gvn_no_blkref_p(xa_air_term_args(term)) })
}

/// True when no operand is a `blk-ref` or `sw-arm` CFG edge.
pub fn xa_air_opt_gvn_no_blkref_p(args: Val) -> Val {
    if args.is_none() {
        true
    } else if (pairp(head(args)) &&
        (al_eq(head(head(args)), sym("blk-ref")) || al_eq(head(head(args)), sym("sw-arm")))) {
        None
    } else {
        xa_air_opt_gvn_no_blkref_p(tail(args))
    }
}

/// Visits reachable blocks in RPO, keeping separate availability, copy, and predicate tables. An instruction-free
/// terminal (a shared trap or bare `ret`) cannot introduce a normal or exceptional successor. Rewrite any operands but
/// skip its potentially quadratic predecessor intersection, instruction walk, and unused exit-state insertion.
// local
fn xa_air_opt_gvn_rpo_opt(rpo: Val, blocks: Vec<Val>, pred_m: Val, exit_m: Val, subst: Val, tests: Val, edits: Val, cfg_chg: Val, hi: Val, valtbl: Val, has_hnd: Val) -> Val {
    if rpo.is_none() {
        vec![subst, edits, cfg_chg, exit_m, tests]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bname = (if pairp(bb) { head(bb) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bparams = (if pairp(bc) { head(bc) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let insts = (if pairp(bd) { head(bd) } else { None });
        let ni = insts.len();
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term0 = (if pairp(be) { head(be) } else { None });
        let bf = (if pairp(be) { tail(be) } else { None });
        let battrs = (if pairp(bf) { head(bf) } else { None });
        if ((ni == 0) && al_truthy(&(xa_air_opt_gvn_no_succ_p(term0)))) {
            let nt = (if (subst.len() == 0) { term0 } else { xa_air_opt_subst_term(term0, subst) });
            let ne = if al_eq(nt, term0) {
                edits
            } else {
                map_put(edits, b, xa_air_mk_blk(b, bname, bparams, insts, nt, battrs))
            };
            xa_air_opt_gvn_rpo_opt(tail(rpo), blocks, pred_m, exit_m, subst, tests, ne, cfg_chg, hi, valtbl, has_hnd)
        } else {
            let preds = if ((b == 0) || (al_truthy(&(has_hnd)) && al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) {
                None
            } else {
                pred_m.get(b)
            };
            let in_ = xa_air_opt_gvn_in(preds, exit_m, bname);
            let ir = xa_air_opt_gvn_insts(insts, 0, ni, in_, subst, tests, None, None, hi, valtbl);
            let av = nth(1, ir);
            let nsubst = nth(2, ir);
            let ntests = nth(3, ir);
            let term = (if (nsubst.len() == 0) { term0 } else { xa_air_opt_subst_term(term0, nsubst) });
            let nterm = xa_air_opt_gvn_term(term, av, ntests);
            let nedits = if (al_truthy(&(head(tail(tail(tail(tail(ir))))))) || (!(al_eq(nterm, term0)))) {
                map_put(edits, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
            } else {
                edits
            };
            let br = xa_air_opt_gvn_branch(nterm, av, ntests);
            xa_air_opt_gvn_rpo_opt(tail(rpo), blocks, pred_m, map_put(exit_m, b, cons(av, br)), nsubst, ntests, nedits, (if al_truthy(&(cfg_chg)) { cfg_chg } else { (!(al_eq(nterm, term))) }), hi, valtbl, has_hnd)
        }
    }
}

/// Compatibility wrapper running GVN RPO walk with handler checks enabled.
pub fn xa_air_opt_gvn_rpo(rpo: Val, blocks: Val, pred_m: Val, exit_m: Val, subst: Val, tests: Val, edits: Val, cfg_chg: Val, hi: Val, valtbl: Val) -> Val {
    xa_air_opt_gvn_rpo_opt(rpo, blocks, pred_m, exit_m, subst, tests, edits, cfg_chg, hi, valtbl, true)
}

/// Builds predecessor lists from reachable blocks, skipping instruction scans when no handler/h.case is possible.
pub fn xa_air_opt_gvn_preds_opt(rpo: Val, blocks: Val, blkidx: Val, preds: Val, scan_insts_p: Val) -> Val {
    if (preds.is_none() || rpo.is_none()) {
        preds
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let ba = (if pairp(blk) { tail(blk) } else { None });
        let bb = (if pairp(ba) { tail(ba) } else { None });
        let bc = (if pairp(bb) { tail(bb) } else { None });
        let bd = (if pairp(bc) { tail(bc) } else { None });
        let be = (if pairp(bd) { tail(bd) } else { None });
        let term = (if pairp(be) { head(be) } else { None });
        let p1 = if term.is_none() {
            preds
        } else {
            xa_air_opt_l_spred_args(xa_air_term_args(term), b, blkidx, preds)
        };
        let p2 = if al_truthy(&(scan_insts_p)) {
            {
                let insts = (if pairp(bd) { head(bd) } else { None });
                xa_air_opt_gvn_body_preds(insts, 0, insts.len(), blkidx, p1)
            }
        } else {
            p1
        };
        xa_air_opt_gvn_preds_opt(tail(rpo), blocks, blkidx, p2, scan_insts_p)
    }
}

/// Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p; returns (blocks changed
/// cfg-changed rpo-pair aux), preserving any RPO rebuilt here when edges did not change. aux is the
/// (exit-m tests pred-m rpo-pair cfg-changed) dataflow state for the jump threader whenever the RPO walk ran, else nil.
pub fn xa_air_opt_gvn_opt_aux(blocks: Val, blkidx: Val, rr_opt: Val, hi: Val, valtbl: Val, has_hnd: Val, scan_body_p: Val) -> Val {
    let nb = blocks.len();
    if (!(al_truthy(&(xa_air_opt_gvn_cands_blks_p(blocks, 0, nb, 0, hi))))) {
        vec![blocks, None, None, rr_opt, None]
    } else {
        let rr_in = (if rr_opt.is_none() { xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) } else { rr_opt });
        let rpo = head(rr_in);
        let pred_m = xa_air_opt_gvn_preds_opt(rpo, blocks, blkidx, HashMap::new(), if al_truthy(&(hi)) {
            hi
        } else {
            (if al_truthy(&(has_hnd)) { has_hnd } else { scan_body_p })
        });
        if pred_m.is_none() {
            vec![blocks, None, None, rr_in, None]
        } else {
            let rr = xa_air_opt_gvn_rpo_opt(rpo, blocks, pred_m, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, hi, valtbl, has_hnd);
            let subst = nth(0, rr);
            let edits = nth(1, rr);
            let aux = vec![nth(3, rr), nth(4, rr), pred_m, rr_in, nth(2, rr)];
            if (edits.len() == 0) {
                vec![blocks, None, None, rr_in, aux]
            } else {
                let merged = xa_air_opt_h_merge_blks(blocks, 0, nb, edits, None);
                let all_vis = (xa_list_len(rpo) == nb);
                let cfg_chg = nth(2, rr);
                vec![
                    if ((subst.len() == 0) || al_truthy(&(all_vis))) {
                        merged
                    } else {
                        xa_air_opt_apply_subst_blks(merged, 0, nb, subst, None)
                    },
                    true,
                    cfg_chg,
                    (if al_truthy(&(cfg_chg)) { None } else { rr_in }),
                    aux
                ]
            }
        }
    }
}

/// Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p;
/// returns (blocks changed cfg-changed rpo-pair) preserving any RPO rebuilt here when edges did not change.
pub fn xa_air_opt_gvn_opt(blocks: Val, blkidx: Val, rr_opt: Val, hi: Val, valtbl: Val, has_hnd: Val, scan_body_p: Val) -> Val {
    let r = xa_air_opt_gvn_opt_aux(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p);
    vec![nth(0, r), nth(1, r), nth(2, r), nth(3, r)]
}

/// Jump threading over GVN facts (AIR-H and AIR-L)
/// A join instruction can be bypassed only when it is pure: no effects, no op flags, not protected, no explicit effects.
pub fn xa_air_opt_jt_pure_insts_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let attrs = xa_air_inst_attrs(ins);
        let info = xa_air_op_info(op);
        if ((!info.is_none()) &&
            (((nth(4, info) == 0) && (nth(5, info) == 0)) ||
                (al_truthy(&(xa_air_opt_h_fix2_cmp_p(op))) &&
                    al_truthy(&(xa_air_opt_h_both_fix_attrs_p(attrs))))) &&
            (!al_truthy(&(xa_air_opt_protected_op_p(op)))) &&
            (!al_truthy(&(xa_air_opt_gvn_special_attrs_p(attrs))))) {
            xa_air_opt_jt_pure_insts_p(insts, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Returns (cond-name t-ref f-ref) when a block is a bypassable two-way join: not a handler or a loop header, at most
/// `lim` pure instructions, and a `br` on a var between two distinct blk-refs that are not the block itself.
pub fn xa_air_opt_jt_cand(blk: Val, lim: i64) -> Val {
    let term = xa_air_blk_term(blk);
    let insts = xa_air_blk_insts(blk);
    let battrs = xa_air_blk_attrs(blk);
    let bname = xa_air_blk_name(blk);
    if ((!term.is_none()) &&
        (xa_air_term_op(term).to_string() == "br") &&
        (insts.len() <= lim) &&
        (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) &&
        (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "loop-header")))))) {
        let targs = xa_air_term_args(term);
        let c = nth(0, targs);
        let tr = nth(1, targs);
        let fr = nth(2, targs);
        if (al_eq(xa_air_v_op_tag(c), sym("var")) &&
            al_eq(xa_air_v_op_tag(tr), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(fr), sym("blk-ref")) &&
            (!(xa_air_v_op_arg1(tr) == xa_air_v_op_arg1(fr))) &&
            (!(xa_air_v_op_arg1(tr) == bname)) &&
            (!(xa_air_v_op_arg1(fr) == bname)) &&
            al_truthy(&(xa_air_opt_jt_pure_insts_p(insts, 0, insts.len())))) {
            vec![xa_air_v_op_arg1(c), tr, fr]
        } else {
            None
        }
    } else {
        None
    }
}

/// Lists non-entry candidate joins: up to eight instructions at AIR-H, or no params or instructions at AIR-L.
/// Reject CFG backedges even without a loop-header attr: incoming args and GVN facts can refer to a prior
/// execution of the join, but the edge evaluator keys both executions by the same SSA names.
pub fn xa_air_opt_jt_find_cands(blocks: Val, b: Val, nb: Val, pred_m: Val, rpo_num: Val, hi: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let lim = (if al_truthy(&(hi)) { 8 } else { 0 });
        let ps = if ((b > 0) &&
                (xa_air_blk_insts(blk).len() <= lim) &&
                (al_truthy(&(hi)) || xa_air_blk_params(blk).is_none())) {
            pred_m.get(b)
        } else {
            None
        };
        let cand = if (pairp(ps) &&
                pairp(tail(ps)) &&
                (!(al_truthy(&(xa_air_opt_h_has_backedge_p(ps, xa_air_opt_rn_get(rpo_num, b), rpo_num)))))) {
            xa_air_opt_jt_cand(blk, lim)
        } else {
            None
        };
        xa_air_opt_jt_find_cands(blocks, al_wrap((b + 1)), nb, pred_m, rpo_num, hi, (if cand.is_none() { acc } else { cons(cons(b, cand), acc) }))
    }
}

/// Low three bits (the tag) of an integer word, BigInt-safe so an out-of-range constant can never reach `fxand`.
pub fn xa_air_opt_jt_low3(n: Val) -> Val {
    if al_truthy(&(xa_air_l_fixnum_fits(n))) {
        (n & 7)
    } else {
        let r = al_mod(n, 8);
        if (r < 0) {
            (r + 8)
        } else {
            r
        }
    }
}

/// Value info used by threading evaluation: ('b . n) exact word bits (always fixnum-sized), ('t . k) known low-3-bit
/// tag, or nil. Reads an immediate as a raw i64 (`raw`, AIR-L ops) or as a tagged fixnum (AIR-H ops and h.const);
/// a fixnum outside +-2^57 has a tagged word beyond the fixnum range, so it yields only its tag 0.
pub fn xa_air_opt_jt_imm_info(o: Val, raw: Val) -> Val {
    let tg = xa_air_v_op_tag(o);
    if al_eq(tg, sym("imm-i")) {
        let n = xa_air_v_op_arg1(o);
        if (!(numberp(n) && (!f64p(n)) && al_truthy(&(xa_air_l_fixnum_fits(n))))) {
            None
        } else if al_truthy(&(raw)) {
            cons(sym("b"), n)
        } else if ((n >= -144115188075855872) && (n <= 144115188075855871)) {
            cons(sym("b"), (n * 8))
        } else {
            cons(true, 0)
        }
    } else if al_eq(tg, sym("imm-nil")) {
        cons(sym("b"), 7)
    } else if (al_eq(tg, sym("imm-t")) || al_eq(tg, sym("imm-sym"))) {
        xa_air_opt_jt_facts_info(vec![vec!["kind", "symbol"]])
    } else {
        None
    }
}

/// Derives value info from a fact list (fix, tag or kind facts); a tag-7 value is exactly nil.
pub fn xa_air_opt_jt_facts_info(flist: Val) -> Val {
    let tg = xa_air_opt_h_facts_known_tag(flist);
    if (tg == 7) {
        cons(sym("b"), 7)
    } else if (tg >= 0) {
        cons(true, tg)
    } else {
        None
    }
}

/// Value info proven by a val-producing definition: constants, pointer tagging, fixnum words, or its facts.
pub fn xa_air_opt_jt_def_info(ins: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let args = xa_air_inst_args(ins);
    if ((op == "h.const") && pairp(args)) {
        let ci = xa_air_opt_jt_imm_info(head(args), None);
        if ci.is_none() {
            xa_air_opt_jt_facts_info(xa_air_inst_facts(ins))
        } else {
            ci
        }
    } else if ((op == "l.tag") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
        let tg = xa_air_v_op_arg1(nth(1, args));
        if (!(numberp(tg) && (tg >= 0) && (tg <= 6))) {
            None
        } else {
            cons(true, tg)
        }
    } else if (op == "l.fix.word") {
        cons(true, 0)
    } else {
        xa_air_opt_jt_facts_info(xa_air_inst_facts(ins))
    }
}

/// Records value info for val block parameters carrying fix/tag/kind facts.
pub fn xa_air_opt_jt_param_info(params: Val, cst: Val) -> Val {
    if params.is_none() {
        cst
    } else {
        let p = head(params);
        let inf = if (xa_air_v_param_type(p).to_string() == "val") {
            xa_air_opt_jt_facts_info(xa_air_v_param_facts(p))
        } else {
            None
        };
        xa_air_opt_jt_param_info(tail(params), (if inf.is_none() { cst } else { map_put(cst, xa_air_v_param_name(p), inf) }))
    }
}

/// Records value info for every single-destination val definition in a block's instructions.
pub fn xa_air_opt_jt_inst_info(insts: Val, i: Val, n: Val, cst: Val) -> Val {
    if (i >= n) {
        cst
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let inf = if (pairp(dsts) && tail(dsts).is_none() && (xa_air_v_dst_type(head(dsts)).to_string() == "val")) {
            xa_air_opt_jt_def_info(ins)
        } else {
            None
        };
        xa_air_opt_jt_inst_info(insts, al_wrap((i + 1)), n, (if inf.is_none() { cst } else { map_put(cst, xa_air_v_dst_name(head(dsts)), inf) }))
    }
}

/// Records value info for one block's parameters and instructions unless the block was already scanned.
pub fn xa_air_opt_jt_scan_blk(blocks: Val, b: Val, cst: Val) -> Val {
    if (!cst.get(b).is_none()) {
        cst
    } else {
        let blk = al_vec_ref(blocks, b);
        let c1 = xa_air_opt_jt_param_info(xa_air_blk_params(blk), map_put(cst, b, true));
        let insts = xa_air_blk_insts(blk);
        xa_air_opt_jt_inst_info(insts, 0, insts.len(), c1)
    }
}

/// Records value info for a list of block ids.
pub fn xa_air_opt_jt_scan_blks(blocks: Val, bs: Val, cst: Val) -> Val {
    if (!pairp(bs)) {
        cst
    } else {
        xa_air_opt_jt_scan_blks(blocks, tail(bs), xa_air_opt_jt_scan_blk(blocks, head(bs), cst))
    }
}

/// Builds the name -> value-info map from candidate joins and their predecessors only (where edge constants are
/// defined), keeping the threader linear in the size of the candidate neighbourhoods. AIR-H only: AIR-L joins have no
/// parameters, so constant operands could not differ between incoming edges.
pub fn xa_air_opt_jt_const_scan(cands: Val, blocks: Val, pred_m: Val, cst: Val) -> Val {
    if cands.is_none() {
        cst
    } else {
        let b = head(head(cands));
        xa_air_opt_jt_const_scan(tail(cands), blocks, pred_m, xa_air_opt_jt_scan_blks(blocks, pred_m.get(b), xa_air_opt_jt_scan_blk(blocks, b, cst)))
    }
}

/// Resolves an operand to value info: evaluated join results first, then scanned definitions, declared facts, and
/// immediates. `cst` is (info-map . valtbl).
pub fn xa_air_opt_jt_info(o: Val, raw: Val, kap: Val, cst: Val) -> Val {
    if al_eq(xa_air_v_op_tag(o), sym("var")) {
        let nm = xa_air_v_op_arg1(o);
        let k = xa_air_opt_jt_aget(kap, nm);
        if (!k.is_none()) {
            k
        } else {
            let c = head(cst).get(nm);
            if c.is_none() {
                xa_air_opt_jt_val_facts_info(nm, tail(cst))
            } else {
                c
            }
        }
    } else {
        xa_air_opt_jt_imm_info(o, raw)
    }
}

/// Value info from the declared facts of a val-typed SSA name, or nil for any other type.
pub fn xa_air_opt_jt_val_facts_info(nm: Val, valtbl: Val) -> Val {
    let e = xa_air_v_val_entry(nm, valtbl);
    if (pairp(e) && al_truthy(&(xa_air_v_type_is_p(nth(1, e), "val")))) {
        xa_air_opt_jt_facts_info(nth(2, e))
    } else {
        None
    }
}

/// Wraps a boolean as exact b1 value info.
pub fn xa_air_opt_jt_b1(v: Val) -> Val {
    cons(sym("b"), (if al_truthy(&(v)) { 1 } else { 0 }))
}

/// Equality (`eqp`) or inequality of two operands: same var, two exact words, or a word whose tag rules out the other.
pub fn xa_air_opt_jt_eq_info(eqp: Val, a0: Val, a1: Val, a: Val, b: Val) -> Val {
    let same = (if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1))) { sym("yes") } else { (if (a.is_none() || b.is_none()) { None } else { (if (al_eq(head(a), sym("b")) && al_eq(head(b), sym("b"))) { (if (tail(a) == tail(b)) { sym("yes") } else { sym("no") }) } else { (if (al_eq(head(a), sym("b")) && al_eq(head(b), true)) { (if (xa_air_opt_jt_low3(tail(a)) == tail(b)) { None } else { sym("no") }) } else { (if (al_eq(head(a), true) && al_eq(head(b), sym("b"))) { (if (xa_air_opt_jt_low3(tail(b)) == tail(a)) { None } else { sym("no") }) } else { (if (!(tail(a) == tail(b))) { sym("no") } else { None }) }) }) }) }) });
    if same.is_none() {
        None
    } else {
        xa_air_opt_jt_b1((if al_truthy(&(eqp)) { al_eq(same, sym("yes")) } else { al_eq(same, sym("no")) }))
    }
}

/// Bitwise and of two infos: fixnum-sized exact words fold, and masking a word with 7 yields its tag.
pub fn xa_air_opt_jt_and_info(a: Val, b: Val) -> Val {
    if (al_eq(head(a), sym("b")) && al_eq(head(b), sym("b"))) {
        if (al_truthy(&(xa_air_l_fixnum_fits(tail(a)))) && al_truthy(&(xa_air_l_fixnum_fits(tail(b))))) {
            cons(sym("b"), (tail(a) & tail(b)))
        } else if (tail(b) == 7) {
            cons(sym("b"), xa_air_opt_jt_low3(tail(a)))
        } else if (tail(a) == 7) {
            cons(sym("b"), xa_air_opt_jt_low3(tail(b)))
        } else {
            None
        }
    } else if (al_eq(head(a), true) && al_eq(head(b), sym("b")) && (tail(b) == 7)) {
        cons(sym("b"), tail(a))
    } else if (al_eq(head(a), sym("b")) && al_eq(head(b), true) && (tail(a) == 7)) {
        cons(sym("b"), tail(b))
    } else {
        None
    }
}

/// Folds `h.is kind x` from x's value info through the AIR-H fact satisfaction and disjointness rules.
pub fn xa_air_opt_jt_is_info(kind: Val, x: Val) -> Val {
    if x.is_none() {
        None
    } else {
        let tg = (if al_eq(head(x), sym("b")) { xa_air_opt_jt_low3(tail(x)) } else { tail(x) });
        let f = (if (tg == 0) { "fix" } else { vec!["tag", tg] });
        if al_truthy(&(xa_air_opt_h_fact_satisfy_p(f, kind))) {
            xa_air_opt_jt_b1(true)
        } else if al_truthy(&(xa_air_opt_h_fact_disjoint_p(f, kind))) {
            xa_air_opt_jt_b1(None)
        } else {
            None
        }
    }
}

/// Evaluates one pure join instruction (operands already parameter-substituted) to value info, or nil when unknown.
/// `dty` is the result type and `oty` the operand type of a raw AIR-L op: arithmetic, masking and ordered comparisons
/// are evaluated only at i64, since narrower integer types wrap, and exact-word equality only on i64, val or ptr words.
/// `l.fix.word` clears the low three bits (as both backends do).
pub fn xa_air_opt_jt_eval_op(op: Val, args: Val, kap: Val, cst: Val, dty: Val, oty: Val) -> Val {
    let raw = ((op.len() > 1) && (al_at(op, 0) == 108));
    let a0 = (if pairp(args) { head(args) } else { None });
    let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
    let a = (if a0.is_none() { None } else { xa_air_opt_jt_info(a0, raw, kap, cst) });
    let b = (if a1.is_none() { None } else { xa_air_opt_jt_info(a1, raw, kap, cst) });
    if (op == "h.const") {
        a
    } else if (op == "l.val.bits") {
        if al_eq(xa_air_v_op_tag(a0), sym("var")) {
            a
        } else {
            None
        }
    } else if (op == "l.fix.word") {
        if (pairp(a) && al_eq(head(a), sym("b"))) {
            cons(sym("b"), (tail(a) - xa_air_opt_jt_low3(tail(a))))
        } else {
            cons(true, 0)
        }
    } else if (op == "h.null?") {
        if a.is_none() {
            None
        } else if al_eq(head(a), sym("b")) {
            xa_air_opt_jt_b1((tail(a) == 7))
        } else {
            xa_air_opt_jt_b1((tail(a) == 7))
        }
    } else if (op == "h.is") {
        if al_eq(xa_air_v_op_tag(a0), sym("imm-kind")) {
            xa_air_opt_jt_is_info(xa_air_v_op_arg1(a0), b)
        } else {
            None
        }
    } else if ((op == "h.eq") || (op == "h.ne")) {
        xa_air_opt_jt_eq_info((op == "h.eq"), a0, a1, a, b)
    } else if ((op == "l.eq") || (op == "l.ne")) {
        let ok = al_or(
            xa_air_v_type_is_p(oty, "i64"),
            || al_or(xa_air_v_type_is_p(oty, "val"), || xa_air_v_type_is_p(oty, "ptr"))
        );
        xa_air_opt_jt_eq_info((op == "l.eq"), a0, a1, (if al_truthy(&(ok)) { a } else { None }), (if al_truthy(&(ok)) { b } else { None }))
    } else if (a.is_none() || b.is_none()) {
        None
    } else if (op == "l.and") {
        if al_truthy(&(xa_air_v_type_is_p(dty, "i64"))) {
            xa_air_opt_jt_and_info(a, b)
        } else {
            None
        }
    } else if (!(al_eq(head(a), sym("b")) && al_eq(head(b), sym("b")))) {
        None
    } else if al_truthy(&(xa_air_opt_l_cmp_op_p(op))) {
        if al_truthy(&(xa_air_v_type_is_p(oty, "i64"))) {
            xa_air_opt_jt_b1(tail(xa_air_opt_l_eval_cmp(op, tail(a), tail(b))))
        } else {
            None
        }
    } else if al_truthy(&(xa_air_opt_l_bin_op_p(op))) {
        if al_truthy(&(xa_air_v_type_is_p(dty, "i64"))) {
            let r = xa_air_opt_l_eval_bin(op, tail(a), tail(b));
            if r.is_none() {
                None
            } else {
                cons(sym("b"), tail(r))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Type of the first SSA var among an instruction's operands, or nil when it has none.
pub fn xa_air_opt_jt_opnd_ty(args: Val, valtbl: Val) -> Val {
    if args.is_none() {
        None
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("var")) {
        xa_air_v_val_type(xa_air_v_op_arg1(head(args)), valtbl)
    } else {
        xa_air_opt_jt_opnd_ty(tail(args), valtbl)
    }
}

/// Looks up a name in a small association list of (name . value) bindings, or nil.
pub fn xa_air_opt_jt_aget(al: Val, nm: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == nm) {
        tail(head(al))
    } else {
        xa_air_opt_jt_aget(tail(al), nm)
    }
}

/// Tests whether an operand list mentions a var bound in `sig`.
pub fn xa_air_opt_jt_args_bound_p(args: Val, sig: Val) -> Val {
    if args.is_none() {
        None
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
        (!(xa_air_opt_jt_aget(sig, xa_air_v_op_arg1(head(args)))).is_none())) {
        true
    } else {
        xa_air_opt_jt_args_bound_p(tail(args), sig)
    }
}

/// Substitutes join parameters (and earlier reused join results) in an operand list, keeping it when none applies.
pub fn xa_air_opt_jt_subst_args(args: Val, sig: Val) -> Val {
    if (sig.is_none() || (!(al_truthy(&(xa_air_opt_jt_args_bound_p(args, sig)))))) {
        args
    } else {
        xa_air_opt_jt_subst_args_loop(args, sig, None)
    }
}

/// Rebuilds an operand list with `sig` bindings applied.
pub fn xa_air_opt_jt_subst_args_loop(args: Val, sig: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let r = if al_eq(xa_air_v_op_tag(a), sym("var")) {
            xa_air_opt_jt_aget(sig, xa_air_v_op_arg1(a))
        } else {
            None
        };
        xa_air_opt_jt_subst_args_loop(tail(args), sig, cons((if r.is_none() { a } else { r }), acc))
    }
}

/// Truth of GVN predicate `key` (or its logical complement) on the edge from a predecessor with exit state `st` into `bname`.
pub fn xa_air_opt_jt_key_truth(st: Val, bname: Val, key: Val) -> Val {
    let e = head(st)[0].get(concat("?", key));
    let tr = (if pairp(e) { nth(3, e) } else { None });
    let br = tail(st);
    if (!tr.is_none()) {
        tr
    } else if (br.is_none() || (nth(1, br) == nth(2, br))) {
        None
    } else if (nth(0, br) == key) {
        if (bname == nth(1, br)) {
            sym("true")
        } else if (bname == nth(2, br)) {
            sym("false")
        } else {
            None
        }
    } else {
        let nk = xa_air_opt_gvn_neg_key(key);
        if ((!nk.is_none()) && (nth(0, br) == nk)) {
            if (bname == nth(1, br)) {
                sym("false")
            } else if (bname == nth(2, br)) {
                sym("true")
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Evaluates a join block's instructions along one edge: exact infos where computable, else GVN predicate truths and
/// available equivalent values from the predecessor's exit state `st`. `sig` and `kap` are association lists.
/// Returns (sig . kap).
pub fn xa_air_opt_jt_eval_insts(insts: Val, i: Val, n: Val, sig: Val, kap: Val, st: Val, bname: Val, hi: Val, valtbl: Val, cst: Val) -> Val {
    if (i >= n) {
        cons(sig, kap)
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
        let args0 = xa_air_inst_args(ins);
        let args = xa_air_opt_jt_subst_args(args0, sig);
        let raw_p = ((op.len() > 1) && (al_at(op, 0) == 108));
        let info = if d0.is_none() {
            None
        } else {
            xa_air_opt_jt_eval_op(op, args, kap, cst, (if al_truthy(&(raw_p)) { xa_air_v_dst_type(head(dsts)) } else { None }), (if al_truthy(&(raw_p)) { xa_air_opt_jt_opnd_ty(args0, valtbl) } else { None }))
        };
        let key = if (stringp(d0) && al_truthy(&(xa_air_opt_gvn_op_p(op, hi)))) {
            xa_air_opt_gvn_key(op, args, xa_air_inst_attrs(ins), hi, valtbl)
        } else {
            None
        };
        let tr = (if key.is_none() { None } else { xa_air_opt_jt_key_truth(st, bname, key) });
        let hit = (if key.is_none() { None } else { head(st)[0].get(key) });
        xa_air_opt_jt_eval_insts(insts, al_wrap((i + 1)), n, (if pairp(hit) { cons(cons(d0, vec![sym("var"), head(hit)]), sig) } else { sig }), (if ((!info.is_none()) && pairp(hit)) { cons(cons(d0, info), cons(cons(head(hit), info), kap)) } else { (if (!info.is_none()) { cons(cons(d0, info), kap) } else { (if al_eq(tr, sym("true")) { cons(cons(d0, xa_air_opt_jt_b1(true)), kap) } else { (if al_eq(tr, sym("false")) { cons(cons(d0, xa_air_opt_jt_b1(None)), kap) } else { kap }) }) }) }), st, bname, hi, valtbl, cst)
    }
}

/// Decides a join's branch condition on one edge: exact evaluated info, else the GVN predicate truth of the
/// (substituted) condition on the edge. Returns 'true, 'false or nil.
pub fn xa_air_opt_jt_cond_truth(c: Val, sig: Val, kap: Val, tests: Val, st: Val, bname: Val, cst: Val) -> Val {
    let r = xa_air_opt_jt_aget(sig, c);
    let cop = (if r.is_none() { vec![sym("var"), c] } else { r });
    let inf = xa_air_opt_jt_info(cop, true, kap, cst);
    if (pairp(inf) && al_eq(head(inf), sym("b")) && (tail(inf) == 0)) {
        sym("false")
    } else if (pairp(inf) && al_eq(head(inf), sym("b")) && (tail(inf) == 1)) {
        sym("true")
    } else if (!(al_eq(xa_air_v_op_tag(cop), sym("var")))) {
        None
    } else {
        let tk = tests.get(xa_air_v_op_arg1(cop));
        if stringp(tk) {
            xa_air_opt_jt_key_truth(st, bname, tk)
        } else if (al_eq(tk, sym("true")) || al_eq(tk, sym("false"))) {
            tk
        } else {
            None
        }
    }
}

/// Returns a predecessor terminator's single blk-ref to block `bname` (jump or br only), or nil.
pub fn xa_air_opt_jt_edge_ref(pblk: Val, bname: Val) -> Val {
    let term = xa_air_blk_term(pblk);
    if term.is_none() {
        None
    } else {
        let top = xa_air_term_op(term).to_string();
        if (!((top == "jump") || (top == "br"))) {
            None
        } else {
            xa_air_opt_jt_edge_ref_loop(xa_air_term_args(term), bname, None, 0)
        }
    }
}

/// Scans terminator operands for blk-refs to `bname`, returning the ref only when there is exactly one.
pub fn xa_air_opt_jt_edge_ref_loop(args: Val, bname: Val, found: Val, cnt: i64) -> Val {
    if args.is_none() {
        if (cnt == 1) {
            found
        } else {
            None
        }
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")) && (xa_air_v_op_arg1(head(args)) == bname)) {
        xa_air_opt_jt_edge_ref_loop(tail(args), bname, head(args), al_wrap((cnt + 1)))
    } else {
        xa_air_opt_jt_edge_ref_loop(tail(args), bname, found, cnt)
    }
}

/// Binds join parameter names to a predecessor's edge arguments as an association list.
pub fn xa_air_opt_jt_bind_params(params: Val, args: Val, sig: Val) -> Val {
    if (params.is_none() || args.is_none()) {
        sig
    } else {
        xa_air_opt_jt_bind_params(tail(params), tail(args), cons(cons(xa_air_v_param_name(head(params)), head(args)), sig))
    }
}

/// Decides one predecessor edge into candidate `cand` = (b c t-ref f-ref): returns (p b s-ref o-name sig0) when the
/// branch outcome is known on that edge, else nil.
pub fn xa_air_opt_jt_decide_edge(p: Val, pref: Val, cand: Val, blk: Val, st: Val, tests: Val, cst: Val, hi: Val, valtbl: Val) -> Val {
    let bparams = xa_air_blk_params(blk);
    let pargs = xa_air_v_op_arg2(pref);
    if (!(xa_list_len(bparams) == xa_list_len(pargs))) {
        None
    } else {
        let sig0 = xa_air_opt_jt_bind_params(bparams, pargs, None);
        let bname = xa_air_blk_name(blk);
        let insts = xa_air_blk_insts(blk);
        let ev = xa_air_opt_jt_eval_insts(insts, 0, insts.len(), sig0, None, st, bname, hi, valtbl, cst);
        let truth = xa_air_opt_jt_cond_truth(nth(1, cand), head(ev), tail(ev), tests, st, bname, cst);
        let tref = nth(2, cand);
        let fref = nth(3, cand);
        if al_eq(truth, sym("true")) {
            vec![p, head(cand), tref, xa_air_v_op_arg1(fref), sig0]
        } else if al_eq(truth, sym("false")) {
            vec![p, head(cand), fref, xa_air_v_op_arg1(tref), sig0]
        } else {
            None
        }
    }
}

/// Collects the decided predecessor edges of one candidate join.
pub fn xa_air_opt_jt_decide_preds(preds: Val, cand: Val, blk: Val, blocks: Val, exit_m: Val, tests: Val, cst: Val, hi: Val, valtbl: Val, acc: Val) -> Val {
    if preds.is_none() {
        acc
    } else {
        let p = head(preds);
        let st = exit_m.get(p);
        let pref = if (st.is_none() ||
                (xa_air_blk_params(blk).is_none() && tail(st).is_none() && (head(st)[0].len() == 0))) {
            None
        } else {
            xa_air_opt_jt_edge_ref(al_vec_ref(blocks, p), xa_air_blk_name(blk))
        };
        let dec = if pref.is_none() {
            None
        } else {
            xa_air_opt_jt_decide_edge(p, pref, cand, blk, st, tests, cst, hi, valtbl)
        };
        xa_air_opt_jt_decide_preds(tail(preds), cand, blk, blocks, exit_m, tests, cst, hi, valtbl, (if dec.is_none() { acc } else { cons(dec, acc) }))
    }
}

/// Collects decided edges across all candidate joins.
pub fn xa_air_opt_jt_decide_cands(cands: Val, blocks: Val, exit_m: Val, tests: Val, pred_m: Val, cst: Val, hi: Val, valtbl: Val, acc: Val) -> Val {
    if cands.is_none() {
        acc
    } else {
        let cand = head(cands);
        xa_air_opt_jt_decide_cands(tail(cands), blocks, exit_m, tests, pred_m, cst, hi, valtbl, xa_air_opt_jt_decide_preds(pred_m.get(head(cand)), cand, al_vec_ref(blocks, head(cand)), blocks, exit_m, tests, cst, hi, valtbl, acc))
    }
}

/// Maps a block's parameter and destination names to its id.
pub fn xa_air_opt_jt_blk_defs(insts: Val, i: Val, n: Val, b: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_opt_jt_blk_defs(insts, al_wrap((i + 1)), n, b, xa_air_opt_jt_dsts_put(xa_air_inst_dsts(al_vec_ref(insts, i)), b, m))
    }
}

/// Maps each destination name to block id `b`.
pub fn xa_air_opt_jt_dsts_put(dsts: Val, b: Val, m: Val) -> Val {
    if dsts.is_none() {
        m
    } else {
        xa_air_opt_jt_dsts_put(tail(dsts), b, map_put(m, xa_air_v_dst_name(head(dsts)), b))
    }
}

/// Maps each block parameter name to block id `b`.
pub fn xa_air_opt_jt_params_put(params: Val, b: Val, m: Val) -> Val {
    if params.is_none() {
        m
    } else {
        xa_air_opt_jt_params_put(tail(params), b, map_put(m, xa_air_v_param_name(head(params)), b))
    }
}

/// Maps every name defined by a decided join (parameters and instruction results) to the join's id.
pub fn xa_air_opt_jt_defs_map(decs: Val, blocks: Val, m: Val) -> Val {
    if decs.is_none() {
        m
    } else {
        let b = nth(1, head(decs));
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        xa_air_opt_jt_defs_map(tail(decs), blocks, xa_air_opt_jt_blk_defs(insts, 0, insts.len(), b, xa_air_opt_jt_params_put(xa_air_blk_params(blk), b, m)))
    }
}

/// Records block `b` as a use site of the decided join defining SSA name `nm` (other than the join itself).
pub fn xa_air_opt_jt_use_name(nm: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    let d = defs_m.get(nm);
    if (d.is_none() || (d == b)) {
        acc
    } else {
        let prev = acc.get(d);
        if (pairp(prev) && (head(prev) == b)) {
            acc
        } else {
            map_put(acc, d, cons(b, prev))
        }
    }
}

/// Records use sites for the SSA names among a blk-ref's edge arguments.
pub fn xa_air_opt_jt_use_args(args: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("var")) {
        xa_air_opt_jt_use_args(tail(args), b, defs_m, xa_air_opt_jt_use_name(xa_air_v_op_arg1(head(args)), b, defs_m, acc))
    } else {
        xa_air_opt_jt_use_args(tail(args), b, defs_m, acc)
    }
}

/// Records use sites for every SSA name in an operand list, including blk-ref and sw-arm edge arguments.
pub fn xa_air_opt_jt_use_ops(ops: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        let tag = (if pairp(op) { head(op) } else { None });
        xa_air_opt_jt_use_ops(tail(ops), b, defs_m, (if al_eq(tag, sym("var")) { xa_air_opt_jt_use_name(nth(1, op), b, defs_m, acc) } else { (if al_eq(tag, sym("blk-ref")) { xa_air_opt_jt_use_args(nth(2, op), b, defs_m, acc) } else { (if (al_eq(tag, sym("sw-arm")) && pairp(nth(2, op)) && al_eq(head(nth(2, op)), sym("blk-ref"))) { xa_air_opt_jt_use_args(nth(2, nth(2, op)), b, defs_m, acc) } else { acc }) }) }))
    }
}

/// Records the use sites in one block's instructions.
pub fn xa_air_opt_jt_use_insts(insts: Val, i: Val, n: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_jt_use_insts(insts, al_wrap((i + 1)), n, b, defs_m, xa_air_opt_jt_use_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, defs_m, acc))
    }
}

/// Records the use sites in one block's instructions and terminator.
pub fn xa_air_opt_jt_use_blk(blocks: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    let blk = al_vec_ref(blocks, b);
    let insts = xa_air_blk_insts(blk);
    let a1 = xa_air_opt_jt_use_insts(insts, 0, insts.len(), b, defs_m, acc);
    let term = xa_air_blk_term(blk);
    if term.is_none() {
        a1
    } else {
        xa_air_opt_jt_use_ops(xa_air_term_args(term), b, defs_m, a1)
    }
}

/// Maps each decided join id to the other blocks that use one of its names, scanning every block.
pub fn xa_air_opt_jt_use_blocks(blocks: Val, b: Val, nb: Val, defs_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_jt_use_blocks(blocks, al_wrap((b + 1)), nb, defs_m, xa_air_opt_jt_use_blk(blocks, b, defs_m, acc))
    }
}

/// Same map, scanning only the RPO suffix after the earliest decided join: every reachable use of a join's names
/// is dominated by that join and so follows it in RPO, and unreachable blocks stay unreachable after threading.
pub fn xa_air_opt_jt_use_rpo(rpo: Val, skip: i64, blocks: Val, defs_m: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else if (skip > 0) {
        xa_air_opt_jt_use_rpo(tail(rpo), al_wrap((skip - 1)), blocks, defs_m, acc)
    } else {
        xa_air_opt_jt_use_rpo(tail(rpo), 0, blocks, defs_m, xa_air_opt_jt_use_blk(blocks, head(rpo), defs_m, acc))
    }
}

/// Smallest RPO position among the decided joins.
pub fn xa_air_opt_jt_min_rpo(decs: Val, rpo_num: Val, m: i64) -> Val {
    if decs.is_none() {
        m
    } else {
        let r = xa_air_opt_rn_get(rpo_num, nth(1, head(decs)));
        xa_air_opt_jt_min_rpo(tail(decs), rpo_num, (if ((!r.is_none()) && (r < m)) { r } else { m }))
    }
}

/// Tests whether some decided edge bypasses a join whose names are used outside it (a dominance check is then needed).
pub fn xa_air_opt_jt_need_dom_p(decs: Val, uses_m: Val) -> Val {
    if decs.is_none() {
        None
    } else if pairp(uses_m.get(nth(1, head(decs)))) {
        true
    } else {
        xa_air_opt_jt_need_dom_p(tail(decs), uses_m)
    }
}

/// Substitutes the bypassed join's parameters in the chosen successor's edge arguments; 'bad if an argument names
/// one of the join's instruction results, which the predecessor cannot supply.
pub fn xa_air_opt_jt_subst_sargs(args: Val, sig0: Val, b: Val, defs_m: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let nm = (if al_eq(xa_air_v_op_tag(a), sym("var")) { xa_air_v_op_arg1(a) } else { None });
        let r = (if nm.is_none() { None } else { xa_air_opt_jt_aget(sig0, nm) });
        if (!r.is_none()) {
            xa_air_opt_jt_subst_sargs(tail(args), sig0, b, defs_m, cons(r, acc))
        } else if (stringp(nm) && (defs_m.get(nm) == b)) {
            sym("bad")
        } else {
            xa_air_opt_jt_subst_sargs(tail(args), sig0, b, defs_m, cons(a, acc))
        }
    }
}

/// Intersects two dominator-tree paths (Cooper-Harvey-Kennedy) by RPO number; -1 stands for the virtual root that
/// joins the entry and handler roots.
pub fn xa_air_opt_jt_isect(a: i64, b: i64, idom: Val, rpo_num: Val, fuel: i64) -> i64 {
    if ((a < 0) || (b < 0) || (fuel <= 0)) {
        -1
    } else if (a == b) {
        a
    } else if (xa_air_opt_rn_get(rpo_num, a) > xa_air_opt_rn_get(rpo_num, b)) {
        let pa = idom.get(a);
        if (pa.is_none() || (pa == a)) {
            -1
        } else {
            xa_air_opt_jt_isect(pa, b, idom, rpo_num, al_wrap((fuel - 1)))
        }
    } else {
        let pb = idom.get(b);
        if (pb.is_none() || (pb == b)) {
            -1
        } else {
            xa_air_opt_jt_isect(a, pb, idom, rpo_num, al_wrap((fuel - 1)))
        }
    }
}

/// Folds the processed predecessors of a block into its immediate-dominator candidate.
pub fn xa_air_opt_jt_idom_preds(ps: Val, cur: Val, idom: Val, rpo_num: Val, fuel: i64) -> Val {
    if (!pairp(ps)) {
        cur
    } else if idom.get(head(ps)).is_none() {
        xa_air_opt_jt_idom_preds(tail(ps), cur, idom, rpo_num, fuel)
    } else if cur.is_none() {
        xa_air_opt_jt_idom_preds(tail(ps), head(ps), idom, rpo_num, fuel)
    } else {
        xa_air_opt_jt_idom_preds(tail(ps), xa_air_opt_jt_isect(head(ps), cur, idom, rpo_num, fuel), idom, rpo_num, fuel)
    }
}

/// One RPO pass of the iterative dominator computation; returns (idom . changed). Roots (entry, handler targets)
/// are their own immediate dominators.
pub fn xa_air_opt_jt_idom_pass(rpo: Val, pred_m: Val, idom: Val, rpo_num: Val, fuel: i64, chg: Val) -> Val {
    if rpo.is_none() {
        cons(idom, chg)
    } else {
        let b = head(rpo);
        let ps = pred_m.get(b);
        if ((b == 0) || (!pairp(ps))) {
            xa_air_opt_jt_idom_pass(tail(rpo), pred_m, (if idom.get(b).is_none() { map_put(idom, b, b) } else { idom }), rpo_num, fuel, chg)
        } else {
            let nd = xa_air_opt_jt_idom_preds(ps, None, idom, rpo_num, fuel);
            if (nd.is_none() || (nd == idom.get(b))) {
                xa_air_opt_jt_idom_pass(tail(rpo), pred_m, idom, rpo_num, fuel, chg)
            } else {
                xa_air_opt_jt_idom_pass(tail(rpo), pred_m, map_put(idom, b, nd), rpo_num, fuel, true)
            }
        }
    }
}

/// Computes immediate dominators over GVN's RPO and predecessor map, or nil if not stable within a few passes.
pub fn xa_air_opt_jt_idom(rpo: Val, pred_m: Val, rpo_num: Val, idom: Val, rem: i64) -> Val {
    let r = xa_air_opt_jt_idom_pass(rpo, pred_m, idom, rpo_num, al_wrap((xa_air_opt_rn_count(rpo_num) + 2)), None);
    if tail(r).is_none() {
        head(r)
    } else if (rem <= 1) {
        None
    } else {
        xa_air_opt_jt_idom(rpo, pred_m, rpo_num, head(r), al_wrap((rem - 1)))
    }
}

/// Tests whether `o` dominates block `x` by walking x's immediate-dominator chain.
pub fn xa_air_opt_jt_dom_p(o: i64, x: i64, idom: Val, fuel: i64) -> Val {
    if (o == x) {
        true
    } else if (fuel <= 0) {
        None
    } else {
        let p = idom.get(x);
        if (p.is_none() || (p < 0) || (p == x)) {
            None
        } else {
            xa_air_opt_jt_dom_p(o, p, idom, al_wrap((fuel - 1)))
        }
    }
}

/// Tests whether every block in `us` is dominated by `o`.
pub fn xa_air_opt_jt_all_dom_p(us: Val, o: Val, idom: Val, fuel: i64) -> Val {
    if us.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_jt_dom_p(o, head(us), idom, fuel))) {
        xa_air_opt_jt_all_dom_p(tail(us), o, idom, fuel)
    } else {
        None
    }
}

/// A bypass of join `b` toward `s` keeps every outside use of b's names fresh when those uses lie in the dominator
/// subtree of the other successor `o`, `o` is entered only from `b`, and `s` is outside that subtree: any path from
/// `s` to such a use must then pass through `b`. `dm` is (idom . pred-m) over the unthreaded CFG.
pub fn xa_air_opt_jt_dom_ok_p(b: Val, o: Val, s: Val, us: Val, dm: Val) -> Val {
    let idom = head(dm);
    let ops = (if o.is_none() { None } else { tail(dm).get(o) });
    let fuel = al_wrap((idom.len() + 2));
    if (!o.is_none()) {
        if (!(o == 0)) {
            if (!s.is_none()) {
                if pairp(ops) {
                    if tail(ops).is_none() {
                        if (head(ops) == b) {
                            if (!(al_truthy(&(xa_air_opt_jt_dom_p(o, s, idom, fuel))))) {
                                xa_air_opt_jt_all_dom_p(us, o, idom, fuel)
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

/// Maps only instruction-defined names (excluding block parameters) of decided joins to their join id.
pub fn xa_air_opt_jt_inst_defs_map(decs: Val, blocks: Val, m: Val) -> Val {
    if decs.is_none() {
        m
    } else {
        let b = nth(1, head(decs));
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_opt_jt_inst_defs_map(tail(decs), blocks, xa_air_opt_jt_blk_defs(insts, 0, insts.len(), b, m))
    }
}

/// Renames a join's block parameters with a fresh `__jt<bid>` suffix; returns `(renamed-params subst-map var-args)`
/// or nil if any renamed name collides with `valtbl`.
pub fn xa_air_opt_jt_rename_params(params: Val, sfx: Val, valtbl: Val, pacc: Val, sm: Val, vacc: Val) -> Val {
    if params.is_none() {
        vec![reverse(pacc), sm, reverse(vacc)]
    } else {
        let p = head(params);
        let nm = xa_air_v_param_name(p);
        let nnm = concat(nm, sfx);
        if (!(xa_air_v_val_entry(nnm, valtbl)).is_none()) {
            None
        } else {
            let np = if xa_air_v_param_facts(p).is_none() {
                vec![nnm, xa_air_v_param_type(p)]
            } else {
                vec![nnm, xa_air_v_param_type(p), xa_air_v_param_facts(p)]
            };
            xa_air_opt_jt_rename_params(tail(params), sfx, valtbl, cons(np, pacc), map_put(sm, nm, vec![sym("var"), nnm]), cons(vec![sym("var"), nnm], vacc))
        }
    }
}

/// Reconstructs the predecessor's edge argument list in the exact order of `bparams` from `sig0`.
pub fn xa_air_opt_jt_sig_args(bparams: Val, sig0: Val, acc: Val) -> Val {
    if bparams.is_none() {
        reverse(acc)
    } else {
        let v = xa_air_opt_jt_aget(sig0, xa_air_v_param_name(head(bparams)));
        if v.is_none() {
            None
        } else {
            xa_air_opt_jt_sig_args(tail(bparams), sig0, cons(v, acc))
        }
    }
}

/// Tests whether decided edge `p -> b -> s` qualifies for AIR-H single-pred parameter lifting:
/// `b` has parameters, zero instruction defs of `b` escape `b`, `s` is a non-handler/non-loop parameter-less
/// block whose sole predecessor is `b`, `s` dominates all outside uses of `b` and does not dominate `p`.
pub fn xa_air_opt_jt_lift_ok_p(p: Val, b: Val, s: Val, sref: Val, blocks: Val, us: Val, inst_uses_m: Val, cr: Val, lifts_m: Val, lift_tgts_m: Val, valtbl: Val) -> Val {
    let blk = al_vec_ref(blocks, b);
    let bparams = xa_air_blk_params(blk);
    let idom = head(cr);
    let fuel = al_wrap((idom.len() + 2));
    let prev = lifts_m.get(b);
    if (s.is_none() || (s == 0) || (s == b) || (p == b) || (p == s)) {
        None
    } else if (bparams.is_none() || pairp(xa_air_v_op_arg2(sref))) {
        None
    } else if (!inst_uses_m.get(b).is_none()) {
        None
    } else if (!prev.is_none()) {
        ((nth(0, prev) == s) && (!(al_truthy(&(xa_air_opt_jt_dom_p(s, p, idom, fuel))))))
    } else if (lift_tgts_m.contains_key(b) || lift_tgts_m.contains_key(s) || lifts_m.contains_key(s)) {
        None
    } else {
        let sblk = al_vec_ref(blocks, s);
        let sattrs = xa_air_blk_attrs(sblk);
        let sps = tail(cr).get(s);
        if xa_air_blk_params(sblk).is_none() {
            if (!(al_truthy(&(xa_air_opt_tags_has_p(sattrs, "handler"))))) {
                if (!(al_truthy(&(xa_air_opt_tags_has_p(sattrs, "loop-header"))))) {
                    if pairp(sps) {
                        if tail(sps).is_none() {
                            if (head(sps) == b) {
                                if (!(al_truthy(&(xa_air_opt_jt_dom_p(s, p, idom, fuel))))) {
                                    if al_truthy(&(xa_air_opt_jt_all_dom_p(us, s, idom, fuel))) {
                                        (!(xa_air_opt_jt_rename_params(bparams, concat("__jt", b.to_string()), valtbl, None, HashMap::new(), None)).is_none())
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

/// Validates decided edges, returning `(oks . lifts-m)` where `oks` are `(p join-name new-ref)` rewrites and
/// `lifts-m` maps lifted join ids `b -> (list s renamed-params subst-m var-args sname orig-params)`.
pub fn xa_air_opt_jt_valid_loop(decs: Val, blocks: Val, blkidx: Val, defs_m: Val, uses_m: Val, inst_uses_m: Val, cr: Val, hi: Val, valtbl: Val, oks: Val, lifts_m: Val, lift_tgts_m: Val) -> Val {
    if decs.is_none() {
        cons(oks, lifts_m)
    } else {
        let dec = head(decs);
        let p = nth(0, dec);
        let b = nth(1, dec);
        let s_ref = nth(2, dec);
        let s_name = xa_air_v_op_arg1(s_ref);
        let nargs = xa_air_opt_jt_subst_sargs(xa_air_v_op_arg2(s_ref), nth(4, dec), b, defs_m, None);
        let us = uses_m.get(b);
        let ok = (if al_eq(nargs, sym("bad")) { None } else { (if us.is_none() { true } else { (if cr.is_none() { None } else { xa_air_opt_jt_dom_ok_p(b, blkidx.get(nth(3, dec)), blkidx.get(s_name), us, cr) }) }) });
        if al_truthy(&(ok)) {
            xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, cons(vec![p, xa_air_blk_name(al_vec_ref(blocks, b)), vec![sym("blk-ref"), s_name, nargs]], oks), lifts_m, lift_tgts_m)
        } else {
            let s = if (al_truthy(&(hi)) && (!cr.is_none()) && nargs.is_none()) {
                blkidx.get(s_name)
            } else {
                None
            };
            if ((!s.is_none()) &&
                al_truthy(&(xa_air_opt_jt_lift_ok_p(p, b, s, s_ref, blocks, us, inst_uses_m, cr, lifts_m, lift_tgts_m, valtbl)))) {
                let blk = al_vec_ref(blocks, b);
                let bparams = xa_air_blk_params(blk);
                let pargs = xa_air_opt_jt_sig_args(bparams, nth(4, dec), None);
                if pargs.is_none() {
                    xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, oks, lifts_m, lift_tgts_m)
                } else {
                    let prev = lifts_m.get(b);
                    let nlifts = if (!prev.is_none()) {
                        lifts_m
                    } else {
                        {
                            let rn = xa_air_opt_jt_rename_params(bparams, concat("__jt", b.to_string()), valtbl, None, HashMap::new(), None);
                            map_put(lifts_m, b, vec![s, nth(0, rn), nth(1, rn), nth(2, rn), s_name, bparams])
                        }
                    };
                    let ntgts = (if (!prev.is_none()) { lift_tgts_m } else { map_put(lift_tgts_m, s, b) });
                    xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, cons(vec![p, xa_air_blk_name(blk), vec![sym("blk-ref"), s_name, pargs]], oks), nlifts, ntgts)
                }
            } else {
                xa_air_opt_jt_valid_loop(tail(decs), blocks, blkidx, defs_m, uses_m, inst_uses_m, cr, hi, valtbl, oks, lifts_m, lift_tgts_m)
            }
        }
    }
}

/// Substitutes renamed parameters across all instructions of a lifted join block.
pub fn xa_air_opt_jt_subst_insts_vec(insts: Val, i: Val, n: Val, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_opt_jt_subst_insts_vec(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))
    }
}

/// Builds `target-id -> orig-params` from `lifts-m` so `xa-air-opt-jt-apply` installs lifted parameters in O(1).
pub fn xa_air_opt_jt_lift_tgts_map(ks: Val, lifts_m: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let ent = lifts_m.get(head(ks));
        xa_air_opt_jt_lift_tgts_map(tail(ks), lifts_m, map_put(m, nth(0, ent), nth(5, ent)))
    }
}

/// Replaces terminator blk-refs to bypassed joins (assoc list name -> new ref) in one operand list.
pub fn xa_air_opt_jt_rewrite_args(args: Val, reps: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let hit = if al_eq(xa_air_v_op_tag(a), sym("blk-ref")) {
            xa_air_opt_jt_rep_get(reps, xa_air_v_op_arg1(a))
        } else {
            None
        };
        xa_air_opt_jt_rewrite_args(tail(args), reps, cons((if hit.is_none() { a } else { hit }), acc))
    }
}

/// Looks up the replacement blk-ref recorded for a bypassed join name in a (name . ref) list.
pub fn xa_air_opt_jt_rep_get(reps: Val, nm: Val) -> Val {
    if reps.is_none() {
        None
    } else if (head(head(reps)) == nm) {
        tail(head(reps))
    } else {
        xa_air_opt_jt_rep_get(tail(reps), nm)
    }
}

/// Groups threading rewrites by predecessor id: p -> assoc list (join-name . new-ref).
pub fn xa_air_opt_jt_group(oks: Val, m: Val) -> Val {
    if oks.is_none() {
        m
    } else {
        let ok = head(oks);
        let p = nth(0, ok);
        xa_air_opt_jt_group(tail(oks), map_put(m, p, cons(cons(nth(1, ok), nth(2, ok)), m.get(p))))
    }
}

/// Applies grouped terminator rewrites and any single-pred lifted parameters to the block vector,
/// rewriting terminator blk-refs before applying `sm` so threaded edges out of a lifted join rename cleanly.
pub fn xa_air_opt_jt_apply(blocks: Val, b: Val, nb: Val, grp: Val, lifts_m: Val, ltgt_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let reps = grp.get(b);
        let lift = (if lifts_m.is_none() { None } else { lifts_m.get(b) });
        let lpar = (if ltgt_m.is_none() { None } else { ltgt_m.get(b) });
        let nblk = (if (reps.is_none() && lift.is_none() && lpar.is_none()) { blk } else { (if (!lift.is_none()) { {
            let nparams = nth(1, lift);
            let sm = nth(2, lift);
            let vargs = nth(3, lift);
            let sname = nth(4, lift);
            let insts = xa_air_blk_insts(blk);
            let ninsts = xa_air_opt_jt_subst_insts_vec(insts, 0, insts.len(), sm, None);
            let term0 = xa_air_blk_term(blk);
            let reps1 = cons(cons(sname, vec![sym("blk-ref"), sname, vargs]), reps);
            let term1 = xa_air_mk_term(
                xa_air_term_op(term0),
                xa_air_opt_jt_rewrite_args(xa_air_term_args(term0), reps1, None),
                xa_air_term_src(term0),
                xa_air_term_attrs(term0)
            );
            let nterm = xa_air_opt_subst_term(term1, sm);
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nparams,
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            )
        } } else { {
            let term = xa_air_blk_term(blk);
            let nterm = if reps.is_none() {
                term
            } else {
                xa_air_mk_term(
                    xa_air_term_op(term),
                    xa_air_opt_jt_rewrite_args(xa_air_term_args(term), reps, None),
                    xa_air_term_src(term),
                    xa_air_term_attrs(term)
                )
            };
            let nparams = (if lpar.is_none() { xa_air_blk_params(blk) } else { lpar });
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nparams,
                xa_air_blk_insts(blk),
                nterm,
                xa_air_blk_attrs(blk)
            )
        } }) });
        xa_air_opt_jt_apply(blocks, al_wrap((b + 1)), nb, grp, lifts_m, ltgt_m, cons(nblk, acc))
    }
}

/// Threads every predecessor edge whose target join's branch the GVN dataflow state decides, sending it straight to
/// the known successor; returns the rewritten blocks, or nil when nothing was threaded. AIR-H also bypasses joins
/// whose names are used later (dominance-checked on GVN's unchanged CFG, lifting parameters onto a single-pred target
/// when all outside uses lie under that target).
pub fn xa_air_opt_jt(blocks: Val, blkidx: Val, aux: Val, hi: Val, valtbl: Val) -> Val {
    let exit_m = nth(0, aux);
    let tests = nth(1, aux);
    let pred_m = nth(2, aux);
    let rr = nth(3, aux);
    let nb = blocks.len();
    let cands = if ((!al_truthy(&(hi))) && (tests.len() == 0)) {
        None
    } else {
        xa_air_opt_jt_find_cands(blocks, 0, nb, pred_m, tail(rr), hi, None)
    };
    if cands.is_none() {
        None
    } else {
        let cst = cons(
            if al_truthy(&(hi)) {
                xa_air_opt_jt_const_scan(cands, blocks, pred_m, HashMap::new())
            } else {
                HashMap::new()
            },
            valtbl
        );
        let decs = xa_air_opt_jt_decide_cands(cands, blocks, exit_m, tests, pred_m, cst, hi, valtbl, None);
        if decs.is_none() {
            None
        } else {
            let defs_m = xa_air_opt_jt_defs_map(decs, blocks, HashMap::new());
            let rpo_ok = ((!(al_truthy(&(nth(4, aux))))) && pairp(rr));
            let min_rpo = if (al_truthy(&(rpo_ok)) && (defs_m.len() > 0)) {
                al_wrap((xa_air_opt_jt_min_rpo(decs, tail(rr), nb) + 1))
            } else {
                0
            };
            let uses_m = (if (defs_m.len() == 0) { defs_m } else { (if al_truthy(&(rpo_ok)) { xa_air_opt_jt_use_rpo(head(rr), min_rpo, blocks, defs_m, HashMap::new()) } else { xa_air_opt_jt_use_blocks(blocks, 0, nb, defs_m, HashMap::new()) }) });
            let need_dom = if al_truthy(&(hi)) {
                (if al_truthy(&(rpo_ok)) { xa_air_opt_jt_need_dom_p(decs, uses_m) } else { None })
            } else {
                None
            };
            let idom = if al_truthy(&(need_dom)) {
                xa_air_opt_jt_idom(head(rr), pred_m, tail(rr), HashMap::new(), 6)
            } else {
                None
            };
            let cr = (if idom.is_none() { None } else { cons(idom, pred_m) });
            let idefs_m = if cr.is_none() {
                HashMap::new()
            } else {
                xa_air_opt_jt_inst_defs_map(decs, blocks, HashMap::new())
            };
            let iuses_m = (if (idefs_m.len() == 0) { idefs_m } else { (if al_truthy(&(rpo_ok)) { xa_air_opt_jt_use_rpo(head(rr), min_rpo, blocks, idefs_m, HashMap::new()) } else { xa_air_opt_jt_use_blocks(blocks, 0, nb, idefs_m, HashMap::new()) }) });
            let vr = xa_air_opt_jt_valid_loop(decs, blocks, blkidx, defs_m, uses_m, iuses_m, cr, hi, valtbl, None, HashMap::new(), HashMap::new());
            let oks = head(vr);
            let lifts_m = tail(vr);
            if oks.is_none() {
                None
            } else {
                let has_lifts = (lifts_m.len() > 0);
                let ltgt_m = if al_truthy(&(has_lifts)) {
                    xa_air_opt_jt_lift_tgts_map(map_keys(lifts_m), lifts_m, HashMap::new())
                } else {
                    None
                };
                xa_air_opt_jt_apply(blocks, 0, nb, xa_air_opt_jt_group(oks, HashMap::new()), (if al_truthy(&(has_lifts)) { lifts_m } else { None }), ltgt_m, None)
            }
        }
    }
}

/// Pure read-only AIR-H opcodes eligible for first-instruction Partial Redundancy Elimination across a join.
pub fn xa_air_opt_h_pre_op_p(op: Val) -> Val {
    (
        (op == "h.str.byte") ||
        ((op == "h.str.len") || ((op == "h.vec.len") || ((op == "h.car") || (op == "h.cdr"))))
    )
}

/// Classifies every predecessor of candidate join `s` into HIT `(p . (pref . vhit))` or MISS `(p . (pref . iargs))`.
/// Returns `(hits . misses)` or nil if any predecessor cannot be safely rewritten.
pub fn xa_air_opt_h_pre_classify(preds: Val, sname: Val, sparams: Val, npar: Val, op: Val, iargs0: Val, dty: Val, f0: Val, attrs: Val, blocks: Val, exit_m: Val, valtbl: Val, hits: Val, misses: Val) -> Val {
    if preds.is_none() {
        cons(hits, misses)
    } else {
        let p = head(preds);
        let st = exit_m.get(p);
        let pref = (if st.is_none() { None } else { xa_air_opt_jt_edge_ref(al_vec_ref(blocks, p), sname) });
        if pref.is_none() {
            None
        } else {
            let pargs = xa_air_v_op_arg2(pref);
            if (!(xa_list_len(pargs) == npar)) {
                None
            } else {
                let sig = xa_air_opt_jt_bind_params(sparams, pargs, None);
                let iargs = xa_air_opt_jt_subst_args(iargs0, sig);
                let key = xa_air_opt_gvn_key(op, iargs, attrs, true, valtbl);
                let hit = (if key.is_none() { None } else { head(st)[0].get(key) });
                if (pairp(hit) &&
                    al_truthy(&(xa_air_type_eq_p(dty, nth(1, hit)))) &&
                    (f0.is_none() || (f0 == nth(2, hit)))) {
                    xa_air_opt_h_pre_classify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, cons(vec![p, pref, head(hit)], hits), misses)
                } else {
                    xa_air_opt_h_pre_classify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, hits, cons(vec![p, pref, iargs], misses))
                }
            }
        }
    }
}

/// Checks that no predecessor in `preds` is the PRE split block `s` itself or was already touched by an
/// earlier insertion, which is what makes inserting into every missing predecessor safe.
pub fn xa_air_opt_h_pre_preds_ok_p(preds: Val, s: Val, touched: Val) -> Val {
    if preds.is_none() {
        true
    } else if ((head(preds) == s) || touched.contains_key(head(preds))) {
        None
    } else {
        xa_air_opt_h_pre_preds_ok_p(tail(preds), s, touched)
    }
}

/// Marks every predecessor id in `preds` in `touched`.
pub fn xa_air_opt_h_pre_mark(preds: Val, touched: Val) -> Val {
    if preds.is_none() {
        touched
    } else {
        xa_air_opt_h_pre_mark(tail(preds), map_put(touched, head(preds), true))
    }
}

/// Slices instructions `i..n` of `insts` into a fresh vector (dropping instruction 0 after PRE).
pub fn xa_air_opt_h_pre_drop0(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_opt_h_pre_drop0(insts, al_wrap((i + 1)), n, cons(al_vec_ref(insts, i), acc))
    }
}

/// Records terminator rewrites for every HIT predecessor of a PRE join (appending `(var vhit)` to the edge args).
pub fn xa_air_opt_h_pre_hit_reps(hits: Val, sname: Val, grp: Val) -> Val {
    if hits.is_none() {
        grp
    } else {
        let h = head(hits);
        let ph = nth(0, h);
        let nargs = xa_append_fast(xa_air_v_op_arg2(nth(1, h)), vec![vec![sym("var"), nth(2, h)]]);
        let nref = vec![sym("blk-ref"), sname, nargs];
        xa_air_opt_h_pre_hit_reps(tail(hits), sname, map_put(grp, ph, cons(cons(sname, nref), grp.get(ph))))
    }
}

/// Scans joins `b..nb` for first-instruction read-only PRE candidates with >= 1 HIT pred and exactly 1 MISS pred.
pub fn xa_air_opt_h_pre_scan(blocks: Val, b: Val, nb: Val, blkidx: Val, valtbl: Val, pred_m: Val, exit_m: Val, touched: Val, grp: Val, mod_s: Val, new_blks: Val, next_id: Val) -> Val {
    if (b >= nb) {
        vec![grp, mod_s, reverse(new_blks)]
    } else {
        let blk = al_vec_ref(blocks, b);
        let sparams = xa_air_blk_params(blk);
        let insts = xa_air_blk_insts(blk);
        let sattrs = xa_air_blk_attrs(blk);
        let preds = if ((b > 0) &&
                pairp(sparams) &&
                (insts.len() > 0) &&
                (!touched.contains_key(b)) &&
                (!(al_truthy(&(xa_air_opt_tags_has_p(sattrs, "handler"))))) &&
                (!(al_truthy(&(xa_air_opt_tags_has_p(sattrs, "loop-header")))))) {
            pred_m.get(b)
        } else {
            None
        };
        if (!(pairp(preds) &&
            pairp(tail(preds)) &&
            al_truthy(&(xa_air_opt_h_pre_preds_ok_p(preds, b, touched))))) {
            xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
        } else {
            let ins0 = insts[0];
            let op0 = xa_air_inst_op(ins0);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            let dsts = xa_air_inst_dsts(ins0);
            let f0 = xa_air_inst_facts(ins0);
            let attrs = xa_air_inst_attrs(ins0);
            let iargs0 = xa_air_inst_args(ins0);
            let sig_chk = xa_air_opt_jt_bind_params(sparams, sparams, None);
            if (!(pairp(dsts) &&
                tail(dsts).is_none() &&
                al_truthy(&(xa_air_opt_h_pre_op_p(op))) &&
                al_truthy(&(xa_air_opt_jt_args_bound_p(iargs0, sig_chk))) &&
                (f0.is_none() ||
                    (!(al_truthy(&(xa_air_opt_tags_has_p(f0, "unique"))) ||
                        al_truthy(&(xa_air_opt_tags_has_p(f0, "young")))))) &&
                (!al_truthy(&(xa_air_opt_gvn_special_attrs_p(attrs)))))) {
                xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
            } else {
                let dst0 = head(dsts);
                let d0 = xa_air_v_dst_name(dst0);
                let dty = xa_air_v_dst_type(dst0);
                let sname = xa_air_blk_name(blk);
                let cls = xa_air_opt_h_pre_classify(preds, sname, sparams, xa_list_len(sparams), op, iargs0, dty, f0, attrs, blocks, exit_m, valtbl, None, None);
                if (cls.is_none() || head(cls).is_none() || tail(cls).is_none() || (!tail(tail(cls)).is_none())) {
                    xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
                } else {
                    let hits = head(cls);
                    let miss = head(tail(cls));
                    let pm = nth(0, miss);
                    let pm_ref = nth(1, miss);
                    let pm_iargs = nth(2, miss);
                    let pre_name = concat("__pre_", b.to_string(), "_", pm.to_string());
                    let nd0 = concat(d0, "__pre_", pm.to_string());
                    if (blkidx.contains_key(pre_name) || (!(xa_air_v_val_entry(nd0, valtbl)).is_none())) {
                        xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched, grp, mod_s, new_blks, next_id)
                    } else {
                        let pre_ins = xa_air_mk_inst(vec![vec![nd0, dty]], op, pm_iargs, f0, xa_air_inst_src(ins0), attrs);
                        let pre_args = xa_append_fast(xa_air_v_op_arg2(pm_ref), vec![vec![sym("var"), nd0]]);
                        let pre_term = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), sname, pre_args]], xa_air_inst_src(ins0), None);
                        let pre_blk = xa_air_mk_blk(next_id, pre_name, None, vec![pre_ins], pre_term, None);
                        let new_par = (if f0.is_none() { vec![d0, dty] } else { vec![d0, dty, f0] });
                        let s_nblk = xa_air_mk_blk(
                            xa_air_blk_id(blk),
                            sname,
                            xa_append_fast(sparams, vec![new_par]),
                            xa_air_opt_h_pre_drop0(insts, 1, insts.len(), None),
                            xa_air_blk_term(blk),
                            sattrs
                        );
                        let grp1 = xa_air_opt_h_pre_hit_reps(hits, sname, grp);
                        let grp2 = map_put(grp1, pm, cons(cons(sname, vec![sym("blk-ref"), pre_name, None]), grp1.get(pm)));
                        let touched1 = xa_air_opt_h_pre_mark(preds, map_put(touched, b, true));
                        xa_air_opt_h_pre_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_m, exit_m, touched1, grp2, map_put(mod_s, b, s_nblk), cons(pre_blk, new_blks), al_wrap((next_id + 1)))
                    }
                }
            }
        }
    }
}

/// Rebuilds the block vector with PRE terminator rewrites, updated joins, and appended edge-split blocks.
pub fn xa_air_opt_h_pre_apply(blocks: Val, b: Val, nb: Val, grp: Val, mod_s: Val, new_blks: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(xa_append_fast(reverse(acc), new_blks))
    } else {
        let mblk = mod_s.get(b);
        let blk = (if mblk.is_none() { al_vec_ref(blocks, b) } else { mblk });
        let reps = grp.get(b);
        let nblk = if reps.is_none() {
            blk
        } else {
            {
                let term = xa_air_blk_term(blk);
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
            }
        };
        xa_air_opt_h_pre_apply(blocks, al_wrap((b + 1)), nb, grp, mod_s, new_blks, cons(nblk, acc))
    }
}

/// Runs a fresh GVN pass after AIR-H jump threading and hoists partially redundant first-instruction
/// immutable reads (`h.str.byte`/`h.str.len`/`h.vec.len`/`h.car`/`h.cdr`) off hot paths via single-edge splits.
pub fn xa_air_opt_h_pre_after_jt(blocks: Val, blkidx: Val, valtbl: Val, has_hnd: Val) -> Val {
    let g = xa_air_opt_gvn_opt_aux(blocks, blkidx, None, true, valtbl, has_hnd, true);
    let gb = nth(0, g);
    let aux = nth(4, g);
    if aux.is_none() {
        cons(gb, nth(1, g))
    } else {
        let nb = gb.len();
        let pr = xa_air_opt_h_pre_scan(gb, 0, nb, blkidx, valtbl, nth(2, aux), nth(0, aux), HashMap::new(), HashMap::new(), HashMap::new(), None, nb);
        if (nth(2, pr)).is_none() {
            cons(gb, nth(1, g))
        } else {
            cons(xa_air_opt_h_pre_apply(gb, 0, nb, nth(0, pr), nth(1, pr), nth(2, pr), None), true)
        }
    }
}

/// GVN followed by one jump-threading pass over its dataflow facts; returns (blocks changed cfg-changed rpo-pair) like
/// xa-air-opt-gvn-opt, with no RPO once edges were threaded. AIR-H reports the CFG change; AIR-L reports only GVN's
/// own, so its callers skip re-running jump-thread cleanup (which finds nothing new there) yet still re-walk for pruning.
pub fn xa_air_opt_gvn_jt(blocks: Val, blkidx: Val, rr_opt: Val, hi: Val, valtbl: Val, has_hnd: Val, scan_body_p: Val) -> Val {
    let g = xa_air_opt_gvn_opt_aux(blocks, blkidx, rr_opt, hi, valtbl, has_hnd, scan_body_p);
    let gb = nth(0, g);
    let aux = nth(4, g);
    let jb = (if aux.is_none() { None } else { xa_air_opt_jt(gb, blkidx, aux, hi, valtbl) });
    if jb.is_none() {
        vec![gb, nth(1, g), nth(2, g), nth(3, g)]
    } else if al_truthy(&(hi)) {
        vec![jb, true, true, None]
    } else {
        vec![jb, true, nth(2, g), None]
    }
}

/// Runs availability-driven GVN and branch folding; returns (blocks changed cfg-changed rpo-pair).
pub fn xa_air_opt_gvn(blocks: Val, blkidx: Val, rr_opt: Val, hi: Val, valtbl: Val) -> Val {
    let nb = blocks.len();
    xa_air_opt_gvn_opt(blocks, blkidx, rr_opt, hi, valtbl, (if (nb <= 1) { None } else { xa_air_opt_has_handler_p(blocks, 0, nb) }), true)
}

/// Records every incoming blk-ref edge count, and edge arguments only for blocks that declare block parameters.
pub fn xa_air_opt_l_sc_add_edges_ops(args: Val, blocks: Val, blkidx: Val, in_edges_m: Val, in_cnt_m: Val) -> Val {
    if args.is_none() {
        cons(in_edges_m, in_cnt_m)
    } else {
        let a = head(args);
        let tag = (if pairp(a) { head(a) } else { None });
        let bref = (if al_eq(tag, sym("blk-ref")) { a } else { (if (al_eq(tag, sym("sw-arm")) && pairp(nth(2, a)) && al_eq(head(nth(2, a)), sym("blk-ref"))) { nth(2, a) } else { None }) });
        let tid = (if bref.is_none() { None } else { blkidx.get(nth(1, bref)) });
        if tid.is_none() {
            xa_air_opt_l_sc_add_edges_ops(tail(args), blocks, blkidx, in_edges_m, in_cnt_m)
        } else {
            let prev_c = in_cnt_m.get(tid);
            let nc = (if prev_c.is_none() { 1 } else { al_wrap((prev_c + 1)) });
            let ne = if pairp(xa_air_blk_params(al_vec_ref(blocks, tid))) {
                map_put(in_edges_m, tid, cons(nth(2, bref), in_edges_m.get(tid)))
            } else {
                in_edges_m
            };
            xa_air_opt_l_sc_add_edges_ops(tail(args), blocks, blkidx, ne, map_put(in_cnt_m, tid, nc))
        }
    }
}

/// Marks abnormal targets from h.catch.enter or h.case instructions and flags blocks containing h.catch.enter.
pub fn xa_air_opt_l_sc_scan_body_insts(insts: Val, i: Val, n: Val, b: Val, blkidx: Val, abnormal_m: Val, has_ce_m: Val) -> Val {
    if (i >= n) {
        cons(abnormal_m, has_ce_m)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        if ((op == "h.catch.enter") || al_eq(op, sym("h.catch.enter"))) {
            xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, abnormal_m), map_put(has_ce_m, b, true))
        } else if ((op == "h.case") || al_eq(op, sym("h.case"))) {
            xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, xa_air_opt_gvn_abnormal_args(xa_air_inst_args(ins), blkidx, abnormal_m), has_ce_m)
        } else {
            xa_air_opt_l_sc_scan_body_insts(insts, al_wrap((i + 1)), n, b, blkidx, abnormal_m, has_ce_m)
        }
    }
}

/// Scans reachable blocks in RPO to collect exact incoming edge lists/counts and abnormal/catch metadata.
pub fn xa_air_opt_l_sc_scan_rpo(rpo: Val, blocks: Val, blkidx: Val, scan_body_p: Val, in_edges_m: Val, in_cnt_m: Val, abnormal_m: Val, has_ce_m: Val) -> Val {
    if rpo.is_none() {
        vec![in_edges_m, in_cnt_m, abnormal_m, has_ce_m]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let er = if term.is_none() {
            cons(in_edges_m, in_cnt_m)
        } else {
            xa_air_opt_l_sc_add_edges_ops(xa_air_term_args(term), blocks, blkidx, in_edges_m, in_cnt_m)
        };
        let br = if al_truthy(&(scan_body_p)) {
            {
                let insts = xa_air_blk_insts(blk);
                xa_air_opt_l_sc_scan_body_insts(insts, 0, insts.len(), b, blkidx, abnormal_m, has_ce_m)
            }
        } else {
            cons(abnormal_m, has_ce_m)
        };
        xa_air_opt_l_sc_scan_rpo(tail(rpo), blocks, blkidx, scan_body_p, head(er), tail(er), head(br), tail(br))
    }
}

/// Checks whether a single fact on a block parameter is safely preserved when substituted with `rep-facts` at AIR-L:
/// `"fix"` is always safe to drop; `("kind" K)` and `("tag" T)` require the exact fact on `rep-facts` (needed by atomic
/// and offset-checked ops); all other facts (ownership, immutability, range, len-of, noescape, unknown) stay protected.
pub fn xa_air_opt_l_sc_fact_compat_p(f: Val, rep_facts: Val) -> Val {
    if (f == "fix") {
        true
    } else if (pairp(f) && ((head(f) == "kind") || (head(f) == "tag"))) {
        xa_air_opt_list_has_eq_p(rep_facts, f)
    } else {
        None
    }
}

/// Checks whether every fact in `facts` is preserved by `rep-facts` during AIR-L block-parameter elimination.
pub fn xa_air_opt_l_sc_facts_compat_p(facts: Val, rep_facts: Val) -> Val {
    if facts.is_none() {
        true
    } else if (!(al_truthy(&(xa_air_opt_l_sc_fact_compat_p(head(facts), rep_facts))))) {
        None
    } else {
        xa_air_opt_l_sc_facts_compat_p(tail(facts), rep_facts)
    }
}

/// Checks whether a single fact is an AIR-L candidate (safe to inspect against `rep-facts`).
pub fn xa_air_opt_l_sc_droppable_fact_p(f: Val) -> Val {
    ((f == "fix") || (pairp(f) && ((head(f) == "kind") || (head(f) == "tag"))))
}

/// Checks whether a fact list carries any ownership, immutability, range, len-of, noescape, or unknown fact
/// that is not guaranteed to be preserved when replacing a block parameter at AIR-L.
pub fn xa_air_opt_l_sc_protected_fact_p(facts: Val) -> Val {
    if facts.is_none() {
        None
    } else if (!al_truthy(&(xa_air_opt_l_sc_droppable_fact_p(head(facts))))) {
        true
    } else {
        xa_air_opt_l_sc_protected_fact_p(tail(facts))
    }
}

/// Builds a membership set of a block's formal parameter names to prevent simultaneous-param substitution cycles.
pub fn xa_air_opt_l_sc_bparam_set(bparams: Val, acc: Val) -> Val {
    if bparams.is_none() {
        acc
    } else {
        xa_air_opt_l_sc_bparam_set(tail(bparams), map_put(acc, xa_air_v_param_name(head(bparams)), true))
    }
}

/// Checks whether every incoming edge slot j passes either self (pname) or a single agreeing 'var name; returns rep or nil.
pub fn xa_air_opt_l_sc_check_param(edges: Val, j: Val, pname: Val, rep: Val) -> Val {
    if edges.is_none() {
        rep
    } else {
        let arg = nth(j, head(edges));
        if (!(al_eq(xa_air_v_op_tag(arg), sym("var")))) {
            None
        } else {
            let aname = xa_air_v_op_arg1(arg);
            if (aname == pname) {
                xa_air_opt_l_sc_check_param(tail(edges), j, pname, rep)
            } else if rep.is_none() {
                xa_air_opt_l_sc_check_param(tail(edges), j, pname, aname)
            } else if (rep == aname) {
                xa_air_opt_l_sc_check_param(tail(edges), j, pname, rep)
            } else {
                None
            }
        }
    }
}

/// Inspects one block's parameters for trivial single-pred or loop-invariant SSA definitions; returns (kept mask subst any-drop).
/// Path-compresses rep through subst so long trivial chains always resolve in 1 hop, and rejects immutable/const/unique/young reps.
pub fn xa_air_opt_l_sc_params_loop(bparams: Val, j: Val, edges: Val, bp_set: Val, b_rpo: Val, rpo_num: Val, valtbl: Val, orig_blocks: Val, kept_acc: Val, mask_acc: Val, subst: Val, any_drop: Val) -> Val {
    if bparams.is_none() {
        vec![reverse(kept_acc), reverse(mask_acc), subst, any_drop]
    } else {
        let p = head(bparams);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let pfacts = xa_air_v_param_facts(p);
        let vfacts = xa_air_v_val_facts(pname, valtbl);
        let rep = if (al_truthy(&(xa_air_opt_l_sc_protected_fact_p(pfacts))) ||
                al_truthy(&(xa_air_opt_l_sc_protected_fact_p(vfacts)))) {
            None
        } else {
            xa_air_opt_l_sc_check_param(edges, j, pname, None)
        };
        let root_op = if ((!rep.is_none()) && (!bp_set.contains_key(rep))) {
            xa_air_opt_subst_resolve(vec![sym("var"), rep], subst, 0)
        } else {
            None
        };
        let root_nm = (if (pairp(root_op) && al_eq(head(root_op), sym("var"))) { head(tail(root_op)) } else { None });
        let ve = if ((!root_nm.is_none()) && (!bp_set.contains_key(root_nm))) {
            valtbl.get(root_nm)
        } else {
            None
        };
        let def_rpo = (if ve.is_none() { None } else { xa_air_opt_rn_get(rpo_num, nth(3, ve)) });
        let ok = if (!ve.is_none()) {
            if (!def_rpo.is_none()) {
                if (def_rpo < b_rpo) {
                    if al_truthy(&(xa_air_type_eq_p(pty, nth(1, ve)))) {
                        if al_truthy(&(xa_air_opt_l_sc_facts_compat_p(pfacts, nth(2, ve)))) {
                            if al_truthy(&(xa_air_opt_l_sc_facts_compat_p(vfacts, nth(2, ve)))) {
                                (
                                    (!(al_truthy(&(xa_air_opt_tags_has_p(nth(2, ve), "unique"))))) &&
                                    (
                                        (!(al_truthy(&(xa_air_opt_tags_has_p(nth(2, ve), "young"))))) &&
                                        (!(al_truthy(&(xa_air_v_val_immutable_p(root_nm, valtbl, orig_blocks)))))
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
        };
        if al_truthy(&(ok)) {
            xa_air_opt_l_sc_params_loop(tail(bparams), al_wrap((j + 1)), edges, bp_set, b_rpo, rpo_num, valtbl, orig_blocks, kept_acc, cons(None, mask_acc), map_put(subst, pname, root_op), true)
        } else {
            xa_air_opt_l_sc_params_loop(tail(bparams), al_wrap((j + 1)), edges, bp_set, b_rpo, rpo_num, valtbl, orig_blocks, cons(p, kept_acc), cons(true, mask_acc), subst, any_drop)
        }
    }
}

/// Collects all trivial and loop-invariant block parameters across reachable non-entry, non-handler blocks.
pub fn xa_air_opt_l_sc_find_elim(rpo: Val, blocks: Val, orig_blocks: Val, in_edges_m: Val, abnormal_m: Val, rpo_num: Val, valtbl: Val, drop_m: Val, new_bp_m: Val, subst: Val) -> Val {
    if rpo.is_none() {
        vec![drop_m, new_bp_m, subst]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let bparams = xa_air_blk_params(blk);
        if ((b == 0) ||
            bparams.is_none() ||
            abnormal_m.contains_key(b) ||
            al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))) {
            xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
        } else {
            let edges = in_edges_m.get(b);
            if edges.is_none() {
                xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
            } else {
                let bp_set = xa_air_opt_l_sc_bparam_set(bparams, HashMap::new());
                let pr = xa_air_opt_l_sc_params_loop(bparams, 0, edges, bp_set, xa_air_opt_rn_get(rpo_num, b), rpo_num, valtbl, orig_blocks, None, None, subst, None);
                if (nth(3, pr)).is_none() {
                    xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, drop_m, new_bp_m, subst)
                } else {
                    xa_air_opt_l_sc_find_elim(tail(rpo), blocks, orig_blocks, in_edges_m, abnormal_m, rpo_num, valtbl, map_put(drop_m, xa_air_blk_name(blk), nth(1, pr)), map_put(new_bp_m, b, nth(0, pr)), nth(2, pr))
                }
            }
        }
    }
}

/// Filters a block-reference argument list according to a boolean keep-mask.
pub fn xa_air_opt_l_sc_filter_mask(args: Val, mask: Val, acc: Val) -> Val {
    if (args.is_none() || mask.is_none()) {
        reverse(acc)
    } else {
        xa_air_opt_l_sc_filter_mask(tail(args), tail(mask), (if al_truthy(&(head(mask))) { cons(head(args), acc) } else { acc }))
    }
}

/// Strips eliminated parameter slots from a single 'blk-ref operand without self-recursion.
pub fn xa_air_opt_l_sc_strip_blkref(opnd: Val, drop_m: Val) -> Val {
    if (pairp(opnd) && al_eq(head(opnd), sym("blk-ref"))) {
        let mask = drop_m.get(nth(1, opnd));
        if mask.is_none() {
            opnd
        } else {
            vec![sym("blk-ref"), nth(1, opnd), xa_air_opt_l_sc_filter_mask(nth(2, opnd), mask, None)]
        }
    } else {
        opnd
    }
}

/// Strips eliminated parameter slots from a single 'blk-ref or 'sw-arm operand.
pub fn xa_air_opt_l_sc_strip_op(opnd: Val, drop_m: Val) -> Val {
    if (!pairp(opnd)) {
        opnd
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("blk-ref")) {
            xa_air_opt_l_sc_strip_blkref(opnd, drop_m)
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = nth(2, opnd);
            let nbref = xa_air_opt_l_sc_strip_blkref(bref, drop_m);
            if al_eq(nbref, bref) {
                opnd
            } else {
                vec![sym("sw-arm"), nth(1, opnd), nbref]
            }
        } else {
            opnd
        }
    }
}

/// Strips eliminated parameter slots across a terminator's operand list, preserving identity when unchanged.
pub fn xa_air_opt_l_sc_strip_ops(ops: Val, drop_m: Val, acc: Val, chg: Val) -> Val {
    if ops.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let o0 = head(ops);
        let o1 = xa_air_opt_l_sc_strip_op(o0, drop_m);
        xa_air_opt_l_sc_strip_ops(tail(ops), drop_m, cons(o1, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(o0, o1))) }))
    }
}

/// Rewrites a terminator's blk-ref argument lists to match stripped target block parameters.
pub fn xa_air_opt_l_sc_strip_term(term: Val, drop_m: Val) -> Val {
    if (term.is_none() || (drop_m.len() == 0)) {
        term
    } else {
        let args = xa_air_term_args(term);
        let nargs = xa_air_opt_l_sc_strip_ops(args, drop_m, None, None);
        if nargs.is_none() {
            term
        } else {
            xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))
        }
    }
}

/// Applies eliminated block params, stripped edge args, and transitive substitutions across reachable blocks.
pub fn xa_air_opt_l_sc_apply_rpo(rpo: Val, blocks: Val, drop_m: Val, new_bp_m: Val, subst: Val, blks_m: Val) -> Val {
    if rpo.is_none() {
        blks_m
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let has_nbp = new_bp_m.contains_key(b);
        let bp1 = (if al_truthy(&(has_nbp)) { new_bp_m.get(b) } else { xa_air_blk_params(blk) });
        let insts0 = xa_air_blk_insts(blk);
        let insts1 = xa_air_opt_subst_insts_if_changed(insts0, 0, insts0.len(), subst);
        let term0 = xa_air_blk_term(blk);
        let term1 = xa_air_opt_l_sc_strip_term(term0, drop_m);
        let term2 = xa_air_opt_subst_term(term1, subst);
        let nblks_m = if (al_truthy(&(has_nbp)) || (!(al_eq(insts1, insts0))) || (!(al_eq(term2, term0)))) {
            map_put(blks_m, b, xa_air_mk_blk(b, xa_air_blk_name(blk), bp1, insts1, term2, xa_air_blk_attrs(blk)))
        } else {
            blks_m
        };
        xa_air_opt_l_sc_apply_rpo(tail(rpo), blocks, drop_m, new_bp_m, subst, nblks_m)
    }
}

/// Looks up a block's latest version from an edit overlay map or falls back to the original block vector.
pub fn xa_air_opt_l_sc_blk_at(b: Val, blocks: Val, blks_m: Val) -> Val {
    let eb = blks_m.get(b);
    if eb.is_none() {
        al_vec_ref(blocks, b)
    } else {
        eb
    }
}

/// Checks whether target block tblk has compatible attributes for merging into a predecessor with cold flag cur-cold.
pub fn xa_air_opt_l_sc_merge_attrs_ok_p(tattrs: Val, cur_cold: Val) -> Val {
    if tattrs.is_none() {
        true
    } else {
        if al_truthy(&(cur_cold)) {
            if pairp(tattrs) {
                (if tail(tattrs).is_none() { xa_air_opt_tags_has_p(tattrs, "cold") } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Checks whether a block's first instruction is a pinned op (such as h.refine) that must stay in the leading prefix.
pub fn xa_air_opt_l_sc_starts_pinned_p(insts: Val) -> Val {
    if (insts.len() <= 0) {
        None
    } else {
        let op = xa_air_inst_op(insts[0]);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let info = xa_air_op_info(opstr);
        ((!info.is_none()) && (!((nth(5, info) & 4) == 0)))
    }
}

/// Checks if a terminator is a parameterless unconditional jump and returns its target block ID, or nil.
pub fn xa_air_opt_l_sc_jump_target_id(term: Val, blkidx: Val) -> Val {
    if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "jump")) {
        let targs = xa_air_term_args(term);
        if (pairp(targs) &&
            tail(targs).is_none() &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) &&
            xa_air_v_op_arg2(head(targs)).is_none()) {
            blkidx.get(xa_air_v_op_arg1(head(targs)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Follows a chain of single-predecessor parameterless unconditional jumps from head block b, absorbing each target.
pub fn xa_air_opt_l_sc_merge_chain(b: Val, cur_term: Val, cur_cold: Val, cur_has_ce: Val, rev_acc: Val, blocks: Val, blks_m: Val, blkidx: Val, in_cnt_m: Val, abnormal_m: Val, has_ce_m: Val, absorbed: Val, merged_any: Val) -> Val {
    let tid = (if al_truthy(&(cur_has_ce)) { None } else { xa_air_opt_l_sc_jump_target_id(cur_term, blkidx) });
    if (tid.is_none() ||
        (tid == 0) ||
        (tid == b) ||
        absorbed.contains_key(tid) ||
        abnormal_m.contains_key(tid) ||
        (!(in_cnt_m.get(tid) == 1))) {
        vec![rev_acc, cur_term, absorbed, merged_any]
    } else {
        let tblk = xa_air_opt_l_sc_blk_at(tid, blocks, blks_m);
        let tparams = xa_air_blk_params(tblk);
        let tattrs = xa_air_blk_attrs(tblk);
        let ti = xa_air_blk_insts(tblk);
        let pred_nonempty = if al_truthy(&(merged_any)) {
            pairp(rev_acc)
        } else {
            ((xa_air_blk_insts(xa_air_opt_l_sc_blk_at(b, blocks, blks_m))).len() > 0)
        };
        if ((!tparams.is_none()) ||
            (!(al_truthy(&(xa_air_opt_l_sc_merge_attrs_ok_p(tattrs, cur_cold))))) ||
            (al_truthy(&(pred_nonempty)) && al_truthy(&(xa_air_opt_l_sc_starts_pinned_p(ti))))) {
            vec![rev_acc, cur_term, absorbed, merged_any]
        } else {
            let base_rev = if al_truthy(&(merged_any)) {
                rev_acc
            } else {
                {
                    let bi = xa_air_blk_insts(xa_air_opt_l_sc_blk_at(b, blocks, blks_m));
                    xa_air_opt_vec_to_rev_list(bi, 0, bi.len(), None)
                }
            };
            let nrev = xa_air_opt_vec_to_rev_list(ti, 0, ti.len(), base_rev);
            xa_air_opt_l_sc_merge_chain(b, xa_air_blk_term(tblk), cur_cold, has_ce_m.contains_key(tid), nrev, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, map_put(absorbed, tid, true), true)
        }
    }
}

/// Merges single-predecessor unconditional-jump blocks in forward RPO order (always starting at chain heads).
pub fn xa_air_opt_l_sc_merge_rpo(rpo: Val, blocks: Val, blks_m: Val, blkidx: Val, in_cnt_m: Val, abnormal_m: Val, has_ce_m: Val, merged_m: Val, absorbed: Val) -> Val {
    if rpo.is_none() {
        cons(merged_m, absorbed)
    } else {
        let b = head(rpo);
        if absorbed.contains_key(b) {
            xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, merged_m, absorbed)
        } else {
            let blk = xa_air_opt_l_sc_blk_at(b, blocks, blks_m);
            let cold_p = xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "cold");
            let mc = xa_air_opt_l_sc_merge_chain(b, xa_air_blk_term(blk), cold_p, has_ce_m.contains_key(b), None, blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, absorbed, None);
            if (nth(3, mc)).is_none() {
                xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, merged_m, absorbed)
            } else {
                let nblk = xa_air_mk_blk(
                    b,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_list_to_vec(reverse(nth(0, mc))),
                    nth(1, mc),
                    xa_air_blk_attrs(blk)
                );
                xa_air_opt_l_sc_merge_rpo(tail(rpo), blocks, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, map_put(merged_m, b, nblk), nth(2, mc))
            }
        }
    }
}

/// Compacts surviving reachable, non-absorbed blocks contiguously from 0 while recording old-to-new IDs and blkidx.
pub fn xa_air_opt_l_sc_compact_loop(blocks: Val, b: Val, nb: Val, rpo_num: Val, blks_m: Val, merged_m: Val, absorbed: Val, next_id: Val, acc: Val, blkidx: Val, id_map: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), blkidx, id_map]
    } else if (((b == 0) || al_truthy(&(xa_air_opt_rn_has(rpo_num, b)))) && (!absorbed.contains_key(b))) {
        let mb = merged_m.get(b);
        let blk0 = (if (!mb.is_none()) { mb } else { xa_air_opt_l_sc_blk_at(b, blocks, blks_m) });
        let bname = xa_air_blk_name(blk0);
        let nblk = if (xa_air_blk_id(blk0) == next_id) {
            blk0
        } else {
            xa_air_mk_blk(
                next_id,
                bname,
                xa_air_blk_params(blk0),
                xa_air_blk_insts(blk0),
                xa_air_blk_term(blk0),
                xa_air_blk_attrs(blk0)
            )
        };
        xa_air_opt_l_sc_compact_loop(blocks, al_wrap((b + 1)), nb, rpo_num, blks_m, merged_m, absorbed, al_wrap((next_id + 1)), cons(nblk, acc), map_put(blkidx, bname, next_id), (if id_map.is_none() { None } else { map_put(id_map, b, next_id) }))
    } else {
        xa_air_opt_l_sc_compact_loop(blocks, al_wrap((b + 1)), nb, rpo_num, blks_m, merged_m, absorbed, next_id, acc, blkidx, id_map)
    }
}

/// Recognizes a plain scalar instruction whose only destination is the requested SSA name.
// local
fn xa_air_opt_l_guard_def_p(ins: Val, name: Val, op: Val, ty: Val) -> Val {
    let ds = xa_air_inst_dsts(ins);
    (
        pairp(ds) &&
        (
            tail(ds).is_none() &&
            (
                (xa_air_v_dst_name(head(ds)) == name) &&
                (
                    (xa_air_v_dst_type(head(ds)) == ty) &&
                    (
                        (xa_air_inst_op(ins) == op) &&
                        (xa_air_inst_facts(ins).is_none() && xa_air_inst_attrs(ins).is_none())
                    )
                )
            )
        )
    )
}

/// Visits a nil-first list loop as pair-first instead. Only the two pure tag-test instructions move;
/// an exact nil test still distinguishes the normal loop exit from the original improper-list error.
// local
fn xa_air_opt_l_pair_first(blocks: Val, blkidx: Val, in_cnt: Val, valtbl: Val) -> Val {
    let p = al_at(blocks, 0);
    let pi = xa_air_blk_insts(p);
    let pn = pi.len();
    let pt = xa_air_blk_term(p);
    if ((pn >= 2) &&
        (xa_air_term_op(pt) == "br") &&
        xa_air_term_attrs(pt).is_none() &&
        al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(p), "loop-header")))) {
        let pa = xa_air_term_args(pt);
        let nil_test = al_at(pi, al_wrap((pn - 1)));
        let n = if (al_eq(xa_air_v_op_tag(head(pa)), sym("var")) &&
                al_truthy(&(xa_air_opt_l_guard_def_p(nil_test, xa_air_v_op_arg1(head(pa)), "l.eq", "b1")))) {
            xa_air_opt_l_kgf_var_imm(xa_air_inst_args(nil_test))
        } else {
            None
        };
        let second = nth(2, pa);
        let sid = if (pairp(n) && (tail(n) == 7) && xa_air_v_op_arg2(second).is_none()) {
            blkidx.get(xa_air_v_op_arg1(second))
        } else {
            None
        };
        if ((!sid.is_none()) && (sid > 0) && (in_cnt.get(sid) == 1)) {
            let s = al_at(blocks, sid);
            let si = xa_air_blk_insts(s);
            let st = xa_air_blk_term(s);
            if (((si.len() == 2) || (si.len() == 3)) &&
                xa_air_blk_params(s).is_none() &&
                xa_air_blk_attrs(s).is_none() &&
                (xa_air_term_op(st) == "br") &&
                xa_air_term_attrs(st).is_none()) {
                xa_air_opt_l_pair_first_rewrite(p, pi, pn, pa, n, s, si, st, blocks, blkidx, valtbl, nil_test)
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

/// Hoist `word & 7 == 1` past `word == 7`, moving the original nil comparison
/// only when its old terminator is the sole user.
// local
fn xa_air_opt_l_pair_first_rewrite(p: Val, pi: Val, pn: Val, pa: Val, n: Val, s: Val, si: Val, st: Val, blocks: Val, blkidx: Val, valtbl: Val, nil_test: Val) -> Val {
    let sn = si.len();
    let ma = al_at(si, al_wrap((sn - 2)));
    let te = al_at(si, al_wrap((sn - 1)));
    let sa = xa_air_term_args(st);
    let m = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(ma));
    let c = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(te));
    let err = nth(2, sa);
    let err_id = blkidx.get(xa_air_v_op_arg1(err));
    if (pairp(m) &&
        (tail(m) == 7) &&
        pairp(c) &&
        (tail(c) == 1) &&
        al_truthy(&(if (sn == 2) {
            (head(m) == head(n))
        } else {
            {
                let v = al_at(si, 0);
                let pv = al_at(pi, al_wrap((pn - 2)));
                if al_truthy(&(xa_air_opt_l_guard_def_p(v, head(m), "l.val.bits", "i64"))) {
                    if al_truthy(&(xa_air_opt_l_guard_def_p(pv, head(n), "l.val.bits", "i64"))) {
                        (xa_air_inst_args(v) == xa_air_inst_args(pv))
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        })) &&
        (xa_air_v_val_type(head(n), valtbl) == "i64") &&
        al_truthy(&(xa_air_opt_l_guard_def_p(ma, head(c), "l.and", "i64"))) &&
        al_eq(xa_air_v_op_tag(head(sa)), sym("var")) &&
        al_truthy(&(xa_air_opt_l_guard_def_p(te, xa_air_v_op_arg1(head(sa)), "l.eq", "b1"))) &&
        (!err_id.is_none()) &&
        (err_id > 0) &&
        al_truthy(&({
            let b = al_at(blocks, err_id);
            (
                (xa_air_blk_insts(b).len() == 0) &&
                (
                    (xa_air_term_op(xa_air_blk_term(b)) == "trap") &&
                    (xa_air_term_args(xa_air_blk_term(b)) == vec![vec![sym("imm-sym"), "pair"]])
                )
            )
        })) &&
        al_truthy(&({
            let name = xa_air_v_op_arg1(head(pa));
            ((xa_air_opt_l_fd_count_want(blocks, 0, blocks.len(), map_put(HashMap::new(), name, true), HashMap::new())).get(name) == 1)
        }))) {
        let src = xa_air_term_src(st);
        let si1 = vec![nil_test];
        let pi1 = xa_air_list_to_vec(reverse(xa_air_opt_vec_to_rev_list(si, 0, sn, xa_air_opt_vec_to_rev_list(pi, 0, al_wrap((pn - 1)), None))));
        let pt1 = xa_air_mk_term("br", vec![head(sa), nth(1, sa), nth(2, pa)], src, None);
        let st1 = xa_air_mk_term("br", vec![head(pa), nth(1, pa), err], src, None);
        let p1 = xa_air_mk_blk(0, xa_air_blk_name(p), xa_air_blk_params(p), pi1, pt1, xa_air_blk_attrs(p));
        let s1 = xa_air_mk_blk(xa_air_blk_id(s), xa_air_blk_name(s), None, si1, st1, vec!["cold"]);
        map_put(map_put(HashMap::new(), 0, p1), xa_air_blk_id(s), s1)
    } else {
        None
    }
}

/// Runs AIR-L trivial/loop-invariant block-parameter elimination, single-predecessor jump block merging,
/// and unreachable-block compaction; returns (blocks blkidx changed rpo-pair).
pub fn xa_air_opt_l_simp_cfg_core(blocks: Val, orig_blocks: Val, blkidx: Val, valtbl: Val, rr_opt: Val, has_hnd: Val, has_hcase: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 1) {
        vec![
            blocks,
            blkidx,
            None,
            (if (nb == 1) { cons(vec![0], map_put(HashMap::new(), 0, 0)) } else { None })
        ]
    } else {
        let rr = (if rr_opt.is_none() { xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) } else { rr_opt });
        let rpo = head(rr);
        let rpo_num = tail(rr);
        let sc = xa_air_opt_l_sc_scan_rpo(rpo, blocks, blkidx, (if al_truthy(&(has_hnd)) { has_hnd } else { has_hcase }), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
        let in_edges_m = nth(0, sc);
        let in_cnt_m = nth(1, sc);
        let abnormal_m = nth(2, sc);
        let has_ce_m = nth(3, sc);
        let rw = if (al_truthy(&(has_hnd)) || al_truthy(&(has_hcase))) {
            None
        } else {
            xa_air_opt_l_pair_first(blocks, blkidx, in_cnt_m, valtbl)
        };
        let bs = (if rw.is_none() { blocks } else { xa_air_opt_h_merge_blks(blocks, 0, nb, rw, None) });
        let rr1 = (if rw.is_none() { rr } else { xa_air_opt_blks_rpo_opt(bs, blkidx, None) });
        let rpo1 = head(rr1);
        let rn1 = tail(rr1);
        let el = xa_air_opt_l_sc_find_elim(rpo1, bs, orig_blocks, in_edges_m, abnormal_m, rn1, valtbl, HashMap::new(), HashMap::new(), HashMap::new());
        let drop_m = nth(0, el);
        let new_bp_m = nth(1, el);
        let subst = nth(2, el);
        let blks_m = if (drop_m.len() == 0) {
            HashMap::new()
        } else {
            xa_air_opt_l_sc_apply_rpo(rpo1, bs, drop_m, new_bp_m, subst, HashMap::new())
        };
        let mr = xa_air_opt_l_sc_merge_rpo(rpo1, bs, blks_m, blkidx, in_cnt_m, abnormal_m, has_ce_m, HashMap::new(), HashMap::new());
        let merged_m = head(mr);
        let absorbed = tail(mr);
        let has_unreach = (xa_air_opt_rn_count(rn1) < nb);
        if ((drop_m.len() == 0) && (merged_m.len() == 0) && (!al_truthy(&(has_unreach)))) {
            vec![bs, blkidx, (!rw.is_none()), rr1]
        } else {
            let cp = xa_air_opt_l_sc_compact_loop(bs, 0, nb, rn1, blks_m, merged_m, absorbed, 0, None, HashMap::new(), xa_air_opt_idm_init(nb));
            let nblks = nth(0, cp);
            let nblkidx = nth(1, cp);
            let id_map = xa_air_opt_idm_table(nb, rn1, absorbed, nth(2, cp));
            let nrpo = xa_air_opt_remap_rpo(rpo1, id_map, None);
            let nrpo_num = xa_air_opt_rpo_rank(nrpo, nblks.len());
            vec![nblks, nblkidx, true, cons(nrpo, nrpo_num)]
        }
    }
}

/// Extracts `(cond-var h-id c-id)` from a 0-arg `br` terminator between two distinct non-self blocks, else nil.
pub fn xa_air_opt_l_fd_br(blk: Val, b: Val, blkidx: Val) -> Val {
    let term = xa_air_blk_term(blk);
    if (term.is_none() ||
        (!({
            let o = xa_air_term_op(term);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        } == "br"))) {
        None
    } else {
        let targs = xa_air_term_args(term);
        let c = nth(0, targs);
        let tr = nth(1, targs);
        let fr = nth(2, targs);
        if (al_eq(xa_air_v_op_tag(c), sym("var")) &&
            al_eq(xa_air_v_op_tag(tr), sym("blk-ref")) &&
            xa_air_v_op_arg2(tr).is_none() &&
            al_eq(xa_air_v_op_tag(fr), sym("blk-ref")) &&
            xa_air_v_op_arg2(fr).is_none()) {
            let hi = blkidx.get(xa_air_v_op_arg1(tr));
            let ci = blkidx.get(xa_air_v_op_arg1(fr));
            if ((!hi.is_none()) &&
                (!ci.is_none()) &&
                (!(hi == ci)) &&
                (!(hi == b)) &&
                (!(ci == b)) &&
                (hi > 0) &&
                (ci > 0)) {
                vec![xa_air_v_op_arg1(c), hi, ci]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Extracts `(tgt-id . edge-args)` from an unconditional `jump` terminator, else nil.
pub fn xa_air_opt_l_fd_jump(blk: Val, blkidx: Val) -> Val {
    let term = xa_air_blk_term(blk);
    if (term.is_none() ||
        (!({
            let o = xa_air_term_op(term);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        } == "jump"))) {
        None
    } else {
        let r = head(xa_air_term_args(term));
        if al_eq(xa_air_v_op_tag(r), sym("blk-ref")) {
            let tid = blkidx.get(xa_air_v_op_arg1(r));
            if ((!tid.is_none()) && (tid > 0)) {
                cons(tid, xa_air_v_op_arg2(r))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Fast zero-map probe checking whether any block in `blocks` starts two consecutive diamond shapes
/// `P->(h1,c1)->j1->(h2,c2)->j2` whose join `j1` has at most 3 instructions.
pub fn xa_air_opt_l_fd_has_cand_p(blocks: Val, b: Val, nb: Val, blkidx: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let br1 = xa_air_opt_l_fd_br(al_vec_ref(blocks, b), b, blkidx);
        if br1.is_none() {
            xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
        } else {
            let j1a = xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(1, br1)), blkidx);
            let j1b = if j1a.is_none() {
                None
            } else {
                xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(2, br1)), blkidx)
            };
            if ((!j1b.is_none()) && (head(j1a) == head(j1b))) {
                let bj1 = al_vec_ref(blocks, head(j1a));
                let br2 = if (xa_air_blk_insts(bj1).len() <= 3) {
                    xa_air_opt_l_fd_br(bj1, head(j1a), blkidx)
                } else {
                    None
                };
                if br2.is_none() {
                    xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
                } else {
                    let j2a = xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(1, br2)), blkidx);
                    let j2b = if j2a.is_none() {
                        None
                    } else {
                        xa_air_opt_l_fd_jump(al_vec_ref(blocks, nth(2, br2)), blkidx)
                    };
                    if ((!j2b.is_none()) && (head(j2a) == head(j2b))) {
                        true
                    } else {
                        xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
                    }
                }
            } else {
                xa_air_opt_l_fd_has_cand_p(blocks, al_wrap((b + 1)), nb, blkidx)
            }
        }
    }
}

/// Tail-recursive counting worklist: `ops` is the operand list being scanned and `rest` the stack of operand lists
/// suspended at a nested blk-ref or sw-arm, keeping the nested walk free of non-tail direct self-recursion.
pub fn xa_air_opt_l_fd_use_ops_wl(ops: Val, rest: Val, want: Val, um: Val) -> Val {
    if ops.is_none() {
        if rest.is_none() {
            um
        } else {
            xa_air_opt_l_fd_use_ops_wl(head(rest), tail(rest), want, um)
        }
    } else {
        let o = head(ops);
        let tg = (if pairp(o) { head(o) } else { None });
        if al_eq(tg, sym("var")) {
            let nm = nth(1, o);
            if ((!want.is_none()) && (!want.contains_key(nm))) {
                xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, um)
            } else {
                let c = um.get(nm);
                xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, map_put(um, nm, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
            }
        } else if al_eq(tg, sym("blk-ref")) {
            xa_air_opt_l_fd_use_ops_wl(nth(2, o), cons(tail(ops), rest), want, um)
        } else if (al_eq(tg, sym("sw-arm")) && pairp(nth(2, o)) && al_eq(head(nth(2, o)), sym("blk-ref"))) {
            xa_air_opt_l_fd_use_ops_wl(nth(2, nth(2, o)), cons(tail(ops), rest), want, um)
        } else {
            xa_air_opt_l_fd_use_ops_wl(tail(ops), rest, want, um)
        }
    }
}

/// Increments SSA var use counts in `um` for an operand list (only for vars in `want` when `want` is non-nil).
pub fn xa_air_opt_l_fd_use_ops(ops: Val, want: Val, um: Val) -> Val {
    xa_air_opt_l_fd_use_ops_wl(ops, None, want, um)
}

/// Records canonical unattributed `l.eq`/`l.ne` definitions in `eq-m` across one block's instructions.
pub fn xa_air_opt_l_fd_scan_eq(insts: Val, i: Val, n: Val, eq_m: Val) -> Val {
    if (i >= n) {
        eq_m
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let eq1 = if (pairp(dsts) &&
                tail(dsts).is_none() &&
                xa_air_inst_attrs(ins).is_none() &&
                ((op == "l.eq") || (op == "l.ne")) &&
                pairp(args) &&
                pairp(tail(args))) {
            {
                let k = xa_air_opt_gvn_test_key(op, nth(0, args), nth(1, args));
                if k.is_none() {
                    eq_m
                } else {
                    map_put(eq_m, xa_air_v_dst_name(head(dsts)), k)
                }
            }
        } else {
            eq_m
        };
        xa_air_opt_l_fd_scan_eq(insts, al_wrap((i + 1)), n, eq1)
    }
}

/// Adds single-dst names of `insts` to `want` so global use counting ignores unrelated SSA variables.
pub fn xa_air_opt_l_fd_add_want(insts: Val, i: Val, n: Val, want: Val) -> Val {
    if (i >= n) {
        want
    } else {
        let dsts = xa_air_inst_dsts(al_vec_ref(insts, i));
        xa_air_opt_l_fd_add_want(insts, al_wrap((i + 1)), n, if (pairp(dsts) && tail(dsts).is_none()) {
            map_put(want, xa_air_v_dst_name(head(dsts)), true)
        } else {
            want
        })
    }
}

/// Counts incoming terminator edges into each block id.
pub fn xa_air_opt_l_fd_incnt_ops(ops: Val, blkidx: Val, ic: Val) -> Val {
    if ops.is_none() {
        ic
    } else {
        let o = head(ops);
        let tg = (if pairp(o) { head(o) } else { None });
        let bref = (if al_eq(tg, sym("blk-ref")) { o } else { (if (al_eq(tg, sym("sw-arm")) && pairp(nth(2, o)) && al_eq(head(nth(2, o)), sym("blk-ref"))) { nth(2, o) } else { None }) });
        let tid = (if bref.is_none() { None } else { blkidx.get(nth(1, bref)) });
        xa_air_opt_l_fd_incnt_ops(tail(ops), blkidx, if tid.is_none() {
            ic
        } else {
            {
                let c = ic.get(tid);
                map_put(ic, tid, (if c.is_none() { 1 } else { al_wrap((c + 1)) }))
            }
        })
    }
}

/// Pass 1: builds `in-cnt-m` and `eq-def-m` across all blocks without counting unrelated SSA variable uses.
pub fn xa_air_opt_l_fd_analyze1(blocks: Val, b: Val, nb: Val, blkidx: Val, ic: Val, eq_m: Val) -> Val {
    if (b >= nb) {
        cons(ic, eq_m)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        xa_air_opt_l_fd_analyze1(blocks, al_wrap((b + 1)), nb, blkidx, xa_air_opt_l_fd_incnt_ops(targs, blkidx, ic), xa_air_opt_l_fd_scan_eq(insts, 0, insts.len(), eq_m))
    }
}

/// Collects dst names of candidate diamond joins `j1` whose branch condition matches their predecessor diamond's,
/// returning `(want . any-candidate)` so a 0-instruction `j1` still reports a candidate and fusion stays local.
pub fn xa_air_opt_l_fd_collect_want(blocks: Val, b: Val, nb: Val, blkidx: Val, ic: Val, eq_m: Val, want: Val, cand: Val) -> Val {
    if (b >= nb) {
        cons(want, cand)
    } else {
        let br1 = xa_air_opt_l_fd_br(al_vec_ref(blocks, b), b, blkidx);
        if br1.is_none() {
            xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)
        } else {
            let h1 = nth(1, br1);
            let c1b = nth(2, br1);
            let j1a = if ((ic.get(h1) == 1) && (ic.get(c1b) == 1)) {
                xa_air_opt_l_fd_jump(al_vec_ref(blocks, h1), blkidx)
            } else {
                None
            };
            let j1b = (if j1a.is_none() { None } else { xa_air_opt_l_fd_jump(al_vec_ref(blocks, c1b), blkidx) });
            if ((!j1b.is_none()) && (head(j1a) == head(j1b)) && (ic.get(head(j1a)) == 2)) {
                let j1 = head(j1a);
                let bj1 = al_vec_ref(blocks, j1);
                let j1i = xa_air_blk_insts(bj1);
                let br2 = (if (j1i.len() <= 3) { xa_air_opt_l_fd_br(bj1, j1, blkidx) } else { None });
                if ((!br2.is_none()) && al_truthy(&(xa_air_opt_l_fd_same_cond_p(nth(0, br1), nth(0, br2), eq_m)))) {
                    xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, xa_air_opt_l_fd_add_want(j1i, 0, j1i.len(), want), true)
                } else {
                    xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)
                }
            } else {
                xa_air_opt_l_fd_collect_want(blocks, al_wrap((b + 1)), nb, blkidx, ic, eq_m, want, cand)
            }
        }
    }
}

/// Counts uses inside one block's instruction range `i..n`, restricted to the tiny `want` set of
/// candidate join-block SSA values so unrelated variables never enter the count map.
pub fn xa_air_opt_l_fd_count_want_insts(insts: Val, i: Val, n: Val, want: Val, um: Val) -> Val {
    if (i >= n) {
        um
    } else {
        xa_air_opt_l_fd_count_want_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_fd_use_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, um))
    }
}

/// Counts uses across all blocks restricted to `want`.
pub fn xa_air_opt_l_fd_count_want(blocks: Val, b: Val, nb: Val, want: Val, um: Val) -> Val {
    if (b >= nb) {
        um
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let u1 = xa_air_opt_l_fd_count_want_insts(insts, 0, insts.len(), want, um);
        let term = xa_air_blk_term(blk);
        xa_air_opt_l_fd_count_want(blocks, al_wrap((b + 1)), nb, want, (if term.is_none() { u1 } else { xa_air_opt_l_fd_use_ops(xa_air_term_args(term), want, u1) }))
    }
}

/// Counts only candidate join definitions used by an arm; unrelated SSA values need no counts.
pub fn xa_air_opt_l_fd_blk_uses(blk: Val, want: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let u1 = xa_air_opt_l_fd_count_want_insts(insts, 0, insts.len(), want, HashMap::new());
    let term = xa_air_blk_term(blk);
    if term.is_none() {
        u1
    } else {
        xa_air_opt_l_fd_use_ops(xa_air_term_args(term), want, u1)
    }
}

/// Partitions `j1`'s instructions into `(h-insts . c-insts)` (dropping the redundant `br` condition `c2`),
/// returning nil if any instruction has effects or escapes beyond a single successor arm (`h2` or `c2b`).
pub fn xa_air_opt_l_fd_split_j1(insts: Val, i: Val, n: Val, c2: Val, um: Val, uh2: Val, uc2: Val, h_acc: Val, c_acc: Val) -> Val {
    if (i >= n) {
        cons(reverse(h_acc), reverse(c_acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
        if d0.is_none() {
            None
        } else if ((d0 == c2) && (um.get(d0) == 1)) {
            xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, h_acc, c_acc)
        } else if (!(xa_air_inst_attrs(ins).is_none() && al_truthy(&(xa_air_opt_dce_pure_fast_p(op))))) {
            None
        } else {
            let tot = um.get(d0);
            let nh = uh2.get(d0);
            let nc = uc2.get(d0);
            if ((!nc.is_none()) && nh.is_none() && (tot == nc)) {
                xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, h_acc, cons(ins, c_acc))
            } else if ((!nh.is_none()) && nc.is_none() && (tot == nh)) {
                xa_air_opt_l_fd_split_j1(insts, al_wrap((i + 1)), n, c2, um, uh2, uc2, cons(ins, h_acc), c_acc)
            } else {
                None
            }
        }
    }
}

/// Builds substitution map `param-name -> arg-op` from block parameters and edge arguments.
pub fn xa_air_opt_l_fd_subst_map(params: Val, args: Val, sm: Val) -> Val {
    if (params.is_none() || args.is_none()) {
        sm
    } else {
        xa_air_opt_l_fd_subst_map(tail(params), tail(args), map_put(sm, xa_air_v_param_name(head(params)), head(args)))
    }
}

/// Appends vector `v` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
pub fn xa_air_opt_l_fd_append_vec(v: Val, i: Val, n: Val, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(v, i);
        xa_air_opt_l_fd_append_vec(v, al_wrap((i + 1)), n, sm, cons((if sm.is_none() { ins } else { xa_air_opt_subst_inst(ins, sm) }), acc))
    }
}

/// Appends list `ls` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
pub fn xa_air_opt_l_fd_append_list(ls: Val, sm: Val, acc: Val) -> Val {
    if ls.is_none() {
        acc
    } else {
        let ins = head(ls);
        xa_air_opt_l_fd_append_list(tail(ls), sm, cons((if sm.is_none() { ins } else { xa_air_opt_subst_inst(ins, sm) }), acc))
    }
}

/// Substitutes an operand list with `sm` (or returns `args` unchanged when `sm` is nil).
pub fn xa_air_opt_l_fd_subst_ops(args: Val, sm: Val, acc: Val) -> Val {
    if sm.is_none() {
        args
    } else if args.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_fd_subst_ops(tail(args), sm, cons(xa_air_opt_subst_op(head(args), sm), acc))
    }
}

/// True when two branch condition vars `c1` and `c2` are provably identical (`eq` or same pure `l.eq`/`l.ne` key).
pub fn xa_air_opt_l_fd_same_cond_p(c1: Val, c2: Val, eq_m: Val) -> Val {
    if (c1 == c2) {
        true
    } else {
        {
            let k1 = eq_m.get(c1);
            ((!k1.is_none()) && (k1 == eq_m.get(c2)))
        }
    }
}

/// True when a block has no handler or loop-header attribute.
pub fn xa_air_opt_l_fd_plain_blk_p(blk: Val) -> Val {
    let a = xa_air_blk_attrs(blk);
    (
        (!(al_truthy(&(xa_air_opt_tags_has_p(a, "handler"))))) &&
        (!(al_truthy(&(xa_air_opt_tags_has_p(a, "loop-header")))))
    )
}

/// Looks up current version of block `id` in `blks-m` fallback `blocks`.
pub fn xa_air_opt_l_fd_get_blk(id: Val, blocks: Val, blks_m: Val) -> Val {
    let b = blks_m.get(id);
    if b.is_none() {
        al_vec_ref(blocks, id)
    } else {
        b
    }
}

/// True when every edge argument in `args` is a `'var` operand (preserving var-only ops and `h.refine` dominance).
pub fn xa_air_opt_l_fd_all_vars_p(args: Val) -> Val {
    if args.is_none() {
        true
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("var")) {
        xa_air_opt_l_fd_all_vars_p(tail(args))
    } else {
        None
    }
}

/// Rejects a join parameter whose value cannot be carried across the second diamond's arms once fused:
/// a `ptr` param would be re-read after an intervening safepoint (Rule P1) and any non-droppable fact
/// (`unique`, `young`, arena/immutable ownership) stops holding once the incoming value outlives the join.
pub fn xa_air_opt_l_fd_param_fusable_p(p: Val) -> Val {
    (
        (!(al_truthy(&(xa_air_v_type_is_p(xa_air_v_param_type(p), "ptr"))))) &&
        (!al_truthy(&(xa_air_opt_l_sc_protected_fact_p(xa_air_v_param_facts(p)))))
    )
}

/// Gates a join's whole parameter list for fusion, symmetric with `xa-air-opt-l-sc-params-loop`'s rejections.
pub fn xa_air_opt_l_fd_params_fusable_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_l_fd_param_fusable_p(head(ps)))) {
        xa_air_opt_l_fd_params_fusable_p(tail(ps))
    } else {
        None
    }
}

/// True when an instruction ends the lifetime of a value a fused arm would carry past it: `h.arena.exit`
/// kills every val of the closing arena region and a consuming reuse op invalidates its unique operand.
pub fn xa_air_opt_l_fd_kills_carried_p(ins: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
    if (opstr == "h.arena.exit") {
        true
    } else {
        if (!((xa_air_v_op_flags(xa_air_op_info(opstr)) & 64) == 0)) {
            true
        } else {
            xa_air_v_is_consuming_p(ins)
        }
    }
}

/// Scans `insts[i..n)` for any instruction that would kill a join-parameter value carried into the fused terminator.
pub fn xa_air_opt_l_fd_kills_carried_insts_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_l_fd_kills_carried_p(al_vec_ref(insts, i)))) {
        true
    } else {
        xa_air_opt_l_fd_kills_carried_insts_p(insts, al_wrap((i + 1)), n)
    }
}

/// True when either second-diamond arm kills a value that the join parameters would carry to the new terminator.
pub fn xa_air_opt_l_fd_arms_kill_p(h2i: Val, c2i: Val) -> Val {
    al_or(
        xa_air_opt_l_fd_kills_carried_insts_p(h2i, 0, h2i.len()),
        || xa_air_opt_l_fd_kills_carried_insts_p(c2i, 0, c2i.len())
    )
}

/// Attempts to fuse consecutive same-condition diamonds starting at header `p` (`c1`, `h1`, `c1b` -> `j1` -> ...).
/// Returns `(list blks-m dead-m fused-p)`.
pub fn xa_air_opt_l_fd_fuse_from(p: Val, c1: Val, h1: Val, c1b: Val, blocks: Val, blkidx: Val, ic: Val, um: Val, eq_m: Val, blks_m: Val, dead_m: Val, fused: Val) -> Val {
    let bh1 = xa_air_opt_l_fd_get_blk(h1, blocks, blks_m);
    let bc1 = xa_air_opt_l_fd_get_blk(c1b, blocks, blks_m);
    let j1a = xa_air_opt_l_fd_jump(bh1, blkidx);
    let j1b = (if j1a.is_none() { None } else { xa_air_opt_l_fd_jump(bc1, blkidx) });
    if (j1b.is_none() || (!(head(j1a) == head(j1b)))) {
        vec![blks_m, dead_m, fused]
    } else {
        let j1 = head(j1a);
        let bj1 = xa_air_opt_l_fd_get_blk(j1, blocks, blks_m);
        let j1i = xa_air_blk_insts(bj1);
        let br2 = if ((j1 == p) ||
                (j1 == h1) ||
                (j1 == c1b) ||
                dead_m.contains_key(j1) ||
                (j1i.len() > 3) ||
                (!(ic.get(j1) == 2)) ||
                (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bj1))))) {
            None
        } else {
            xa_air_opt_l_fd_br(bj1, j1, blkidx)
        };
        if (br2.is_none() || (!(al_truthy(&(xa_air_opt_l_fd_same_cond_p(c1, nth(0, br2), eq_m)))))) {
            vec![blks_m, dead_m, fused]
        } else {
            let c2 = nth(0, br2);
            let h2 = nth(1, br2);
            let c2b = nth(2, br2);
            let bh2 = xa_air_opt_l_fd_get_blk(h2, blocks, blks_m);
            let bc2 = xa_air_opt_l_fd_get_blk(c2b, blocks, blks_m);
            let j2a = if (dead_m.contains_key(h2) ||
                    dead_m.contains_key(c2b) ||
                    blks_m.contains_key(h2) ||
                    blks_m.contains_key(c2b) ||
                    (h2 == p) ||
                    (h2 == h1) ||
                    (h2 == c1b) ||
                    (c2b == p) ||
                    (c2b == h1) ||
                    (c2b == c1b) ||
                    (!(ic.get(h2) == 1)) ||
                    (!(ic.get(c2b) == 1)) ||
                    pairp(xa_air_blk_params(bh2)) ||
                    pairp(xa_air_blk_params(bc2)) ||
                    (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bh2)))) ||
                    (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bc2))))) {
                None
            } else {
                xa_air_opt_l_fd_jump(bh2, blkidx)
            };
            let j2b = (if j2a.is_none() { None } else { xa_air_opt_l_fd_jump(bc2, blkidx) });
            if (j2b.is_none() || (!(head(j2a) == head(j2b)))) {
                vec![blks_m, dead_m, fused]
            } else {
                let j2 = head(j2a);
                let bj2 = xa_air_opt_l_fd_get_blk(j2, blocks, blks_m);
                let j1p = xa_air_blk_params(bj1);
                let j2p = xa_air_blk_params(bj2);
                if (dead_m.contains_key(j2) ||
                    blks_m.contains_key(j2) ||
                    (j2 == p) ||
                    (j2 == h1) ||
                    (j2 == c1b) ||
                    (j2 == j1) ||
                    (j2 == h2) ||
                    (j2 == c2b) ||
                    (!(ic.get(j2) == 2)) ||
                    (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bj2)))) ||
                    (!(xa_list_len(j1p) == xa_list_len(tail(j1a)))) ||
                    (!(xa_list_len(j1p) == xa_list_len(tail(j1b)))) ||
                    (!(xa_list_len(j2p) == xa_list_len(tail(j2a)))) ||
                    (!(xa_list_len(j2p) == xa_list_len(tail(j2b)))) ||
                    al_truthy(&(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(bh2)))) ||
                    al_truthy(&(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(bc2)))) ||
                    (pairp(j1p) &&
                        ((!al_truthy(&(xa_air_opt_l_fd_params_fusable_p(j1p)))) ||
                            al_truthy(&(xa_air_opt_l_fd_arms_kill_p(xa_air_blk_insts(bh2), xa_air_blk_insts(bc2)))) ||
                            (!(al_truthy(&(xa_air_opt_l_fd_all_vars_p(tail(j1a)))) &&
                                al_truthy(&(xa_air_opt_l_fd_all_vars_p(tail(j1b))))))))) {
                    vec![blks_m, dead_m, fused]
                } else {
                    let ni = j1i.len();
                    let sp = if (ni == 0) {
                        cons(None, None)
                    } else {
                        xa_air_opt_l_fd_split_j1(j1i, 0, ni, c2, um, xa_air_opt_l_fd_blk_uses(bh2, um), xa_air_opt_l_fd_blk_uses(bc2, um), None, None)
                    };
                    if sp.is_none() {
                        vec![blks_m, dead_m, fused]
                    } else {
                        let sm_h = (if j1p.is_none() { None } else { xa_air_opt_l_fd_subst_map(j1p, tail(j1a), HashMap::new()) });
                        let sm_c = (if j1p.is_none() { None } else { xa_air_opt_l_fd_subst_map(j1p, tail(j1b), HashMap::new()) });
                        let h1i = xa_air_blk_insts(bh1);
                        let h2i = xa_air_blk_insts(bh2);
                        let c1i = xa_air_blk_insts(bc1);
                        let c2i = xa_air_blk_insts(bc2);
                        let nh1i = xa_air_list_to_vec(reverse(xa_air_opt_l_fd_append_vec(h2i, 0, h2i.len(), sm_h, xa_air_opt_l_fd_append_list(head(sp), sm_h, xa_air_opt_l_fd_append_vec(h1i, 0, h1i.len(), None, None)))));
                        let nc1i = xa_air_list_to_vec(reverse(xa_air_opt_l_fd_append_vec(c2i, 0, c2i.len(), sm_c, xa_air_opt_l_fd_append_list(tail(sp), sm_c, xa_air_opt_l_fd_append_vec(c1i, 0, c1i.len(), None, None)))));
                        let j2name = xa_air_blk_name(bj2);
                        let nh1args = xa_append_fast(tail(j1a), xa_air_opt_l_fd_subst_ops(tail(j2a), sm_h, None));
                        let nc1args = xa_append_fast(tail(j1b), xa_air_opt_l_fd_subst_ops(tail(j2b), sm_c, None));
                        let nh1 = xa_air_mk_blk(
                            xa_air_blk_id(bh1),
                            xa_air_blk_name(bh1),
                            None,
                            nh1i,
                            xa_air_mk_term(
                                "jump",
                                vec![vec![sym("blk-ref"), j2name, nh1args]],
                                xa_air_term_src(xa_air_blk_term(bh1)),
                                None
                            ),
                            xa_air_blk_attrs(bh1)
                        );
                        let nc1 = xa_air_mk_blk(
                            xa_air_blk_id(bc1),
                            xa_air_blk_name(bc1),
                            None,
                            nc1i,
                            xa_air_mk_term(
                                "jump",
                                vec![vec![sym("blk-ref"), j2name, nc1args]],
                                xa_air_term_src(xa_air_blk_term(bc1)),
                                None
                            ),
                            xa_air_blk_attrs(bc1)
                        );
                        let nj2 = xa_air_mk_blk(
                            xa_air_blk_id(bj2),
                            j2name,
                            xa_append_fast(j1p, j2p),
                            xa_air_blk_insts(bj2),
                            xa_air_blk_term(bj2),
                            xa_air_blk_attrs(bj2)
                        );
                        let bm1 = map_put(map_put(map_put(blks_m, h1, nh1), c1b, nc1), j2, nj2);
                        let dm1 = map_put(map_put(map_put(dead_m, j1, true), h2, true), c2b, true);
                        xa_air_opt_l_fd_fuse_from(p, c1, h1, c1b, blocks, blkidx, ic, um, eq_m, bm1, dm1, true)
                    }
                }
            }
        }
    }
}

/// Drives consecutive same-condition diamond fusion across all blocks `b..nb`.
pub fn xa_air_opt_l_fd_loop(blocks: Val, b: Val, nb: Val, blkidx: Val, ic: Val, um: Val, eq_m: Val, blks_m: Val, dead_m: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons(blks_m, chg)
    } else if dead_m.contains_key(b) {
        xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
    } else {
        let blk = xa_air_opt_l_fd_get_blk(b, blocks, blks_m);
        let br = xa_air_opt_l_fd_br(blk, b, blkidx);
        if br.is_none() {
            xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
        } else {
            let h1 = nth(1, br);
            let c1b = nth(2, br);
            let bh1 = xa_air_opt_l_fd_get_blk(h1, blocks, blks_m);
            let bc1 = xa_air_opt_l_fd_get_blk(c1b, blocks, blks_m);
            if (dead_m.contains_key(h1) ||
                dead_m.contains_key(c1b) ||
                (!(ic.get(h1) == 1)) ||
                (!(ic.get(c1b) == 1)) ||
                pairp(xa_air_blk_params(bh1)) ||
                pairp(xa_air_blk_params(bc1)) ||
                (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bh1)))) ||
                (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(bc1))))) {
                xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, blks_m, dead_m, chg)
            } else {
                let fr = xa_air_opt_l_fd_fuse_from(b, nth(0, br), h1, c1b, blocks, blkidx, ic, um, eq_m, blks_m, dead_m, None);
                xa_air_opt_l_fd_loop(blocks, al_wrap((b + 1)), nb, blkidx, ic, um, eq_m, nth(0, fr), nth(1, fr), (if al_truthy(&(chg)) { chg } else { nth(2, fr) }))
            }
        }
    }
}

/// Rebuilds the block vector applying fused diamond updates from `blks-m`.
pub fn xa_air_opt_l_fd_rebuild(blocks: Val, b: Val, nb: Val, blks_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let u = blks_m.get(b);
        xa_air_opt_l_fd_rebuild(blocks, al_wrap((b + 1)), nb, blks_m, cons((if u.is_none() { al_vec_ref(blocks, b) } else { u }), acc))
    }
}

/// Fuses consecutive same-condition AIR-L diamonds (such as repeated `vec-ref` mutable-vs-immutable kind checks)
/// into a single branch with straight-line hot loads and a unified cold fallback; zero-map fast exit when absent.
pub fn xa_air_opt_l_fuse_diamonds_core(blocks: Val, blkidx: Val, has_hnd: Val, has_hcase: Val) -> Val {
    let nb = blocks.len();
    if (al_truthy(&(has_hnd)) ||
        al_truthy(&(has_hcase)) ||
        (nb < 7) ||
        (!(al_truthy(&(xa_air_opt_l_fd_has_cand_p(blocks, 0, nb, blkidx)))))) {
        cons(blocks, None)
    } else {
        let an = xa_air_opt_l_fd_analyze1(blocks, 0, nb, blkidx, HashMap::new(), HashMap::new());
        let ic = head(an);
        let eq_m = tail(an);
        let wr = xa_air_opt_l_fd_collect_want(blocks, 0, nb, blkidx, ic, eq_m, HashMap::new(), None);
        let want = head(wr);
        if tail(wr).is_none() {
            cons(blocks, None)
        } else {
            let um = if (want.len() == 0) {
                HashMap::new()
            } else {
                xa_air_opt_l_fd_count_want(blocks, 0, nb, want, HashMap::new())
            };
            let lr = xa_air_opt_l_fd_loop(blocks, 0, nb, blkidx, ic, um, eq_m, HashMap::new(), HashMap::new(), None);
            if tail(lr).is_none() {
                cons(blocks, None)
            } else {
                cons(xa_air_opt_l_fd_rebuild(blocks, 0, nb, head(lr), None), true)
            }
        }
    }
}

/// Kind-Contradicted Guard Folding
/// Defining instruction of SSA value `vname` from its valtbl block/index, or nil for params and unknown names.
pub fn xa_air_opt_l_kgf_def(vname: Val, valtbl: Val, blocks: Val) -> Val {
    let ve = xa_air_v_val_entry(vname, valtbl);
    if ve.is_none() {
        None
    } else {
        let db = nth(3, ve);
        let di = nth(4, ve);
        if (numberp(db) && numberp(di) && (db >= 0) && (di >= 0) && (db < blocks.len())) {
            let insts = xa_air_blk_insts(al_vec_ref(blocks, db));
            if (di < xa_air_v_ninsts(insts)) {
                xa_air_v_inst_at(insts, di)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Mnemonic string of an instruction whose op may be a string or a symbol ("" for nil).
pub fn xa_air_opt_l_kgf_op(ins: Val) -> Val {
    if ins.is_none() {
        ""
    } else {
        let op = xa_air_inst_op(ins);
        if stringp(op) {
            op
        } else {
            op.to_string()
        }
    }
}

/// `(var-name . imm)` for a two-operand list holding one SSA var and one `imm-i` in either order, else nil.
pub fn xa_air_opt_l_kgf_var_imm(args: Val) -> Val {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let a = head(args);
        let b = nth(1, args);
        if (al_eq(xa_air_v_op_tag(a), sym("var")) && al_eq(xa_air_v_op_tag(b), sym("imm-i"))) {
            cons(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))
        } else if (al_eq(xa_air_v_op_tag(b), sym("var")) && al_eq(xa_air_v_op_tag(a), sym("imm-i"))) {
            cons(xa_air_v_op_arg1(b), xa_air_v_op_arg1(a))
        } else {
            None
        }
    } else {
        None
    }
}

/// Base SSA name of a raw tag-5 header read `(l.load (type i64) x (i -5))`, or nil for any other load.
pub fn xa_air_opt_l_kgf_hdr_base(args: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))) &&
        tail(tail(tail(args))).is_none() &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) &&
        (xa_air_v_op_arg1(head(args)).to_string() == "i64") &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) &&
        (xa_air_v_op_arg1(nth(2, args)) == -5)) {
        xa_air_v_op_arg1(nth(1, args))
    } else {
        None
    }
}

/// True when integer `x` is one of the subtag codes in `xs`.
pub fn xa_air_opt_l_kgf_memq(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_opt_l_kgf_memq(x, tail(xs))
    }
}

/// True when every value admitted by kind spec `spec` (xa-air-h2l-kind-spec, the representation test `h.is`/`h.check`
/// lower to) fails a guard comparing the masked low tag (`mask` 7) or header subtag (`mask` 248) with `want`. A family
/// kind admits each of its members: "vec" and "struct" cover subtags 104, 120 and 152 (raw structs pass `vec` checks
/// and keep their raw subtag through `vec-set`), so a raw-struct predicate on a `vec` value never folds.
pub fn xa_air_opt_l_kgf_contra_p(spec: Val, mask: Val, want: Val) -> Val {
    if (!pairp(spec)) {
        None
    } else if (mask == 7) {
        if al_eq(head(spec), sym("tag")) {
            (!(tail(spec) == want))
        } else if al_eq(head(spec), sym("subtags")) {
            (!(want == 5))
        } else if al_eq(head(spec), sym("word")) {
            (!((tail(spec) & 7) == want))
        } else {
            None
        }
    } else {
        (
            al_eq(head(spec), sym("subtags")) &&
            (!(al_truthy(&(xa_air_opt_l_kgf_memq(want, tail(spec))))))
        )
    }
}

/// Static value of branch condition `cname` when it is an H-to-L fast-path guard that the tested value's `kind`
/// fact (the verifier's h.refine chain lookup) contradicts: `(l.eq (l.and (l.val.bits x) 7) tag)` or
/// `(l.eq (l.and (l.load i64 x -5) 248) subtag)` gives 'false (`l.ne` gives 'true); nil otherwise.
pub fn xa_air_opt_l_kgf_cond(cname: Val, valtbl: Val, blocks: Val) -> Val {
    let ci = xa_air_opt_l_kgf_def(cname, valtbl, blocks);
    let cop = xa_air_opt_l_kgf_op(ci);
    let is_eq = (cop == "l.eq");
    if (!(al_truthy(&(is_eq)) || (cop == "l.ne"))) {
        None
    } else {
        let vk = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(ci));
        if vk.is_none() {
            None
        } else {
            let mi = xa_air_opt_l_kgf_def(head(vk), valtbl, blocks);
            let mk = if (xa_air_opt_l_kgf_op(mi) == "l.and") {
                xa_air_opt_l_kgf_var_imm(xa_air_inst_args(mi))
            } else {
                None
            };
            let mask = (if mk.is_none() { None } else { tail(mk) });
            let si = if ((mask == 7) || (mask == 248)) {
                xa_air_opt_l_kgf_def(head(mk), valtbl, blocks)
            } else {
                None
            };
            let sop = xa_air_opt_l_kgf_op(si);
            let sargs = (if si.is_none() { None } else { xa_air_inst_args(si) });
            let x = (if ((mask == 7) &&
                (sop == "l.val.bits") &&
                pairp(sargs) &&
                tail(sargs).is_none() &&
                al_eq(xa_air_v_op_tag(head(sargs)), sym("var"))) { xa_air_v_op_arg1(head(sargs)) } else { (if ((mask == 248) && (sop == "l.load")) { xa_air_opt_l_kgf_hdr_base(sargs) } else { None }) });
            let kf = if x.is_none() {
                None
            } else {
                xa_air_v_chain_get_fact_loop(x, "kind", valtbl, blocks, HashMap::new(), 0)
            };
            let spec = (if (kf.is_none() || (!stringp(tail(kf)))) { None } else { xa_air_h2l_kind_spec(tail(kf)) });
            let contra = xa_air_opt_l_kgf_contra_p(spec, mask, tail(vk));
            if (!al_truthy(&(contra))) {
                None
            } else if al_truthy(&(is_eq)) {
                sym("false")
            } else {
                sym("true")
            }
        }
    }
}

/// Collects `(block-index . folded-term)` for every `br` on a kind-contradicted guard (nil when none folds).
pub fn xa_air_opt_l_kgf_scan(blocks: Val, b: Val, nb: Val, valtbl: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, b));
        let args = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
            xa_air_term_args(term)
        } else {
            None
        };
        let c_op = (if pairp(args) { head(args) } else { None });
        let cv = if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
            xa_air_opt_l_kgf_cond(xa_air_v_op_arg1(c_op), valtbl, blocks)
        } else {
            None
        };
        xa_air_opt_l_kgf_scan(blocks, al_wrap((b + 1)), nb, valtbl, if cv.is_none() {
            acc
        } else {
            cons(cons(b, xa_air_opt_cfold_term(term, map_put(HashMap::new(), xa_air_v_op_arg1(c_op), cv))), acc)
        })
    }
}

/// Copies the block vector, replacing the terminator of each block listed in `fm` (a block-index -> term map).
pub fn xa_air_opt_l_kgf_rebuild(blocks: Val, b: Val, nb: Val, fm: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let nt = fm.get(b);
        xa_air_opt_l_kgf_rebuild(blocks, al_wrap((b + 1)), nb, fm, cons(
            if nt.is_none() {
                blk
            } else {
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    nt,
                    xa_air_blk_attrs(blk)
                )
            },
            acc
        ))
    }
}

/// Converts a `(block-index . term)` list into a block-index -> term map.
pub fn xa_air_opt_l_kgf_pairs_map(fl: Val, m: Val) -> Val {
    if fl.is_none() {
        m
    } else {
        xa_air_opt_l_kgf_pairs_map(tail(fl), map_put(m, head(head(fl)), tail(head(fl))))
    }
}

/// Folds fast-path guards whose tested tag or header subtag contradicts the operand's kind fact into jumps to the
/// generic path, so statically dead inline fast paths (fixed-offset loads past the known kind's bounds, e.g. `at`
/// on a map or a symbol-key `get` with an f64 key) are pruned before the AIR verifier sees them. Only contradicted
/// guards fold, never a passing one, so every surviving path keeps its dynamic checks. A folding function is cleaned
/// (xa-air-opt-l-cfg-dce) at once, so a guard block left with only its dead test empties into a pass-through the main
/// pipeline threads away; a surviving empty block would reach the backend as an orphan label after its branch
/// threading, which the ACR post-RA CFG check must treat as a possible landing-pad root.
pub fn xa_air_opt_l_kind_guard_fold(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if (nb <= 1) {
        fn_
    } else {
        let fl = xa_air_opt_l_kgf_scan(blocks, 0, nb, xa_air_fn_valtbl(fn_), None);
        if fl.is_none() {
            fn_
        } else {
            xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn_, xa_air_opt_l_kgf_rebuild(blocks, 0, nb, xa_air_opt_l_kgf_pairs_map(fl, HashMap::new()), None)))
        }
    }
}

/// Public AIR-L Entry Points
/// Main AIR-L pipeline: kind-contradicted guard folding, strength reduction, jump threading, CFG/param simplification,
/// availability GVN, consecutive same-condition diamond fusion, post-GVN CFG merge when edges changed, pruning, DCE,
/// and alloc coalescing.
pub fn xa_air_opt_l_fn(fn0: Val) -> Val {
    let fn_ = xa_air_opt_l_kind_guard_fold(fn0);
    let blocks0 = xa_air_fn_blocks(fn_);
    let valtbl0 = xa_air_fn_valtbl(fn_);
    let blkidx0 = xa_air_fn_blkidx(fn_);
    let nb = blocks0.len();
    let has_hnd = (if (nb <= 1) { None } else { xa_air_opt_has_handler_p(blocks0, 0, nb) });
    let sr = xa_air_opt_l_sr_with_rpo_opt(blocks0, valtbl0, blkidx0, has_hnd);
    let sr_blks = nth(0, sr);
    let sr_chg = nth(1, sr);
    let sr_rr = nth(2, sr);
    let has_hcase = nth(3, sr);
    let tr = if (nb <= 1) {
        cons(sr_blks, None)
    } else {
        xa_air_opt_l_jump_thread_core_opt(sr_blks, has_hcase)
    };
    let rr0 = (if (al_truthy(&(tail(tr))) || al_truthy(&(has_hcase))) { None } else { sr_rr });
    let sc = if (nb <= 1) {
        vec![
            head(tr),
            blkidx0,
            None,
            (if (nb == 1) { cons(vec![0], map_put(HashMap::new(), 0, 0)) } else { None })
        ]
    } else {
        xa_air_opt_l_simp_cfg_core(head(tr), blocks0, blkidx0, valtbl0, rr0, (if al_truthy(&(has_hnd)) { has_hnd } else { has_hcase }), has_hcase)
    };
    let sc_blks = nth(0, sc);
    let sc_blkidx = nth(1, sc);
    let sc_chg = nth(2, sc);
    let sc_rr = nth(3, sc);
    let gv = xa_air_opt_gvn_jt(sc_blks, sc_blkidx, sc_rr, None, valtbl0, has_hnd, has_hcase);
    let tr1 = if al_truthy(&(nth(2, gv))) {
        xa_air_opt_l_jump_thread_core_opt(head(gv), has_hcase)
    } else {
        cons(head(gv), None)
    };
    let fd = xa_air_opt_l_fuse_diamonds_core(head(tr1), sc_blkidx, has_hnd, has_hcase);
    let pr = xa_air_opt_prune_unreachable_with_rpo(head(fd), sc_blkidx, (if (al_truthy(&(tail(tr1))) || al_truthy(&(tail(fd)))) { None } else { nth(3, gv) }));
    let dr = xa_air_opt_dce_after_prune(pr, (if al_truthy(&(has_hnd)) { has_hnd } else { has_hcase }));
    let cr = xa_air_opt_l_coalesce_blks(head(dr), 0, head(dr).len(), None, None);
    if (al_truthy(&(sr_chg)) ||
        al_truthy(&(tail(tr))) ||
        al_truthy(&(sc_chg)) ||
        al_truthy(&(nth(1, gv))) ||
        al_truthy(&(tail(tr1))) ||
        al_truthy(&(tail(fd))) ||
        al_truthy(&(nth(2, pr))) ||
        al_truthy(&(tail(dr)))) {
        xa_air_opt_rebuild_fn_bi(fn_, head(cr), nth(1, pr))
    } else if al_truthy(&(tail(cr))) {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            head(cr),
            valtbl0,
            xa_air_fn_valord(fn_),
            blkidx0,
            xa_air_fn_attrs(fn_)
        )
    } else {
        fn_
    }
}

/// Applies the per-function AIR-L optimization pipeline across a module's function list.
pub fn xa_air_opt_l_fns_loop(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_fns_loop(tail(fns), cons(xa_air_opt_l_fn(head(fns)), acc))
    }
}

/// Public AIR-L module optimizer entry point: optimizes all functions and recomputes effect fixpoints.
pub fn xa_air_opt_l_mod(lmod: Val) -> Val {
    if (!(pairp(lmod) && al_eq(head(lmod), sym("air-mod")))) {
        xa_air_err("xa-air-opt-l-mod: expected air-mod record")
    } else {
        let fns1 = xa_air_opt_l_fns_loop(xa_air_mod_funcs(lmod), None);
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(lmod), "privileged");
        let fns = xa_air_l_fix_effects_opts(fns1, priv_p);
        xa_air_ok(xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), fns, xa_air_mod_attrs(lmod)))
    }
}

/// Self-test helper looking up an optimized function record by name in an AIR module.
pub fn xa_air_opt_st_find_fn(mod_: Val, fname: Val) -> Val {
    xa_air_opt_st_find_fn_loop(xa_air_mod_funcs(mod_), fname)
}

/// Tail-recursive function-list search backing xa-air-opt-st-find-fn.
pub fn xa_air_opt_st_find_fn_loop(fns: Val, fname: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_fn_name(head(fns)) == fname) {
        head(fns)
    } else {
        xa_air_opt_st_find_fn_loop(tail(fns), fname)
    }
}

/// Self-test helper counting instructions with a given opcode within a single block.
pub fn xa_air_opt_st_count_op_insts(insts: Val, i: Val, n: Val, opname: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ok = ((xa_air_inst_op(al_vec_ref(insts, i))).to_string() == opname);
        xa_air_opt_st_count_op_insts(insts, al_wrap((i + 1)), n, opname, (if al_truthy(&(ok)) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Self-test helper counting total occurrences of an opcode across an AIR function.
pub fn xa_air_opt_st_count_op(fn_: Val, opname: Val) -> Val {
    xa_air_opt_st_count_op_blks(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), opname, 0)
}

/// Tail-recursive block loop backing xa-air-opt-st-count-op.
pub fn xa_air_opt_st_count_op_blks(blocks: Val, b: Val, nb: Val, opname: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_opt_st_count_op_blks(blocks, al_wrap((b + 1)), nb, opname, xa_air_opt_st_count_op_insts(insts, 0, insts.len(), opname, acc))
    }
}

/// Self-test helper returning the first instruction matching an opcode name in a block.
pub fn xa_air_opt_st_find_inst_op_loop(insts: Val, i: Val, n: Val, opname: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        if (xa_air_inst_op(ins).to_string() == opname) {
            ins
        } else {
            xa_air_opt_st_find_inst_op_loop(insts, al_wrap((i + 1)), n, opname)
        }
    }
}

/// Self-test helper returning the first instruction matching an opcode across a function.
pub fn xa_air_opt_st_find_inst(fn_: Val, opname: Val) -> Val {
    xa_air_opt_st_find_inst_blks(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), opname)
}

/// Tail-recursive block loop backing xa-air-opt-st-find-inst.
pub fn xa_air_opt_st_find_inst_blks(blocks: Val, b: Val, nb: Val, opname: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let r = xa_air_opt_st_find_inst_op_loop(insts, 0, insts.len(), opname);
        if (!r.is_none()) {
            r
        } else {
            xa_air_opt_st_find_inst_blks(blocks, al_wrap((b + 1)), nb, opname)
        }
    }
}

/// Self-test helper counting instructions in a block matching an opcode and (key . val) attribute.
pub fn xa_air_opt_st_count_attr_insts(insts: Val, i: Val, n: Val, opname: Val, key: Val, val: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let ah = xa_air_v_get_attr(xa_air_inst_attrs(ins), key);
        let ok = ((xa_air_inst_op(ins).to_string() == opname) && ((!ah.is_none()) && (tail(ah) == val)));
        xa_air_opt_st_count_attr_insts(insts, al_wrap((i + 1)), n, opname, key, val, (if al_truthy(&(ok)) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*).
pub fn xa_air_opt_st_count_attr(fn_: Val, opname: Val, key: Val, val: Val) -> Val {
    xa_air_opt_st_count_attr_blks(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), opname, key, val, 0)
}

/// Tail-recursive block loop backing xa-air-opt-st-count-attr.
pub fn xa_air_opt_st_count_attr_blks(blocks: Val, b: Val, nb: Val, opname: Val, key: Val, val: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_air_opt_st_count_attr_blks(blocks, al_wrap((b + 1)), nb, opname, key, val, xa_air_opt_st_count_attr_insts(insts, 0, insts.len(), opname, key, val, acc))
    }
}

/// Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer.
pub fn xa_air_opt_st_has_const_i_p(fn_: Val, val: Val) -> Val {
    xa_air_opt_st_has_const_blks(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), val)
}

/// Tail-recursive block loop backing xa-air-opt-st-has-const-i-p.
pub fn xa_air_opt_st_has_const_blks(blocks: Val, b: Val, nb: Val, val: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        if al_truthy(&(xa_air_opt_st_has_const_insts(insts, 0, insts.len(), val))) {
            true
        } else {
            xa_air_opt_st_has_const_blks(blocks, al_wrap((b + 1)), nb, val)
        }
    }
}

/// Tail-recursive instruction scan checking for (h.const (i val)) inside a single block.
pub fn xa_air_opt_st_has_const_insts(insts: Val, i: Val, n: Val, val: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        if ((xa_air_inst_op(ins).to_string() == "h.const") &&
            pairp(xa_air_inst_args(ins)) &&
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("imm-i")) &&
            (xa_air_v_op_arg1(head(xa_air_inst_args(ins))) == val)) {
            true
        } else {
            xa_air_opt_st_has_const_insts(insts, al_wrap((i + 1)), n, val)
        }
    }
}

/// Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil).
pub fn xa_air_opt_st_all_heq_true_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        if (xa_air_inst_op(ins).to_string() == "h.eq") {
            if (xa_air_inst_args(ins) == vec![vec![sym("imm-nil")], vec![sym("imm-nil")]]) {
                xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)
            } else {
                None
            }
        } else {
            xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Self-test helper returning the target block name of a named block's `jump` terminator, or nil.
pub fn xa_air_opt_st_jump_target(fn_: Val, bname: Val) -> Val {
    let b = xa_air_fn_blkidx(fn_).get(bname);
    if b.is_none() {
        None
    } else {
        let term = xa_air_blk_term(al_vec_ref(xa_air_fn_blocks(fn_), b));
        if ((!term.is_none()) &&
            (xa_air_term_op(term).to_string() == "jump") &&
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(term))), sym("blk-ref"))) {
            xa_air_v_op_arg1(head(xa_air_term_args(term)))
        } else {
            None
        }
    }
}

/// Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
/// tag extraction and masking stay BigInt-safe.
pub fn xa_air_opt_st_jt_bigint_p() -> Val {
    (
        (xa_air_opt_jt_imm_info(vec![sym("imm-i"), 144115188075855872], None) == cons(true, 0)) &&
        (
            (xa_air_opt_jt_imm_info(vec![sym("imm-i"), -144115188075855872], None) == cons(sym("b"), -1152921504606846976)) &&
            (
                (xa_air_opt_jt_imm_info(vec![sym("imm-i"), 1152921504606846976], true)).is_none() &&
                (
                    (xa_air_opt_jt_low3(-9223372036854775807) == 1) &&
                    (
                        (xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 7)) == cons(sym("b"), 7)) &&
                        (xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 12))).is_none()
                    )
                )
            )
        )
    )
}

/// Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise.
pub fn xa_air_opt_st_jt_fix_word_p() -> Val {
    let cst = cons(HashMap::new(), HashMap::new());
    (
        (xa_air_opt_jt_eval_op("l.fix.word", vec![vec![sym("imm-i"), 7]], None, cst, "val", None) == cons(sym("b"), 0)) &&
        (
            (xa_air_opt_jt_eval_op("l.fix.word", vec![vec![sym("imm-i"), 13]], None, cst, "val", None) == cons(sym("b"), 8)) &&
            (xa_air_opt_jt_eval_op("l.fix.word", vec![vec![sym("var"), "w"]], vec![cons("w", cons(true, 5))], cst, "val", "i64") == cons(true, 0))
        )
    )
}

/// Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width.
pub fn xa_air_opt_st_jt_narrow_p() -> Val {
    let cst = cons(HashMap::new(), HashMap::new());
    let big = vec![vec![sym("imm-i"), 2147483647], vec![sym("imm-i"), 1]];
    let cmp = vec![vec![sym("imm-i"), 2147483648], vec![sym("imm-i"), 0]];
    (
        (xa_air_opt_jt_eval_op("l.add", big, None, cst, "i32", "i32")).is_none() &&
        (
            (xa_air_opt_jt_eval_op("l.add", big, None, cst, "i64", "i64") == cons(sym("b"), 2147483648)) &&
            (
                (xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i32")).is_none() &&
                (
                    (xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i64") == cons(sym("b"), 0)) &&
                    (xa_air_opt_jt_eval_op("l.eq", cmp, None, cst, "b1", "i8")).is_none()
                )
            )
        )
    )
}

/// Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
/// join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
pub fn xa_air_opt_st_wide_blks(i: i64, n: i64, acc: Val) -> Val {
    if (i > n) {
        acc
    } else {
        let si = i.to_string();
        let line = if (i == n) {
            concat("    (block t", si, " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n")
        } else {
            concat("    (block t", si, " ()\n      (= (k", si, " val) (h.const (i ", si, ")))\n      (= (c", si, " b1) (h.eq x k", si, "))\n      (br c", si, " (j y) t", (al_wrap((i + 1))).to_string(), "))\n")
        };
        xa_air_opt_st_wide_blks(al_wrap((i + 1)), n, concat(acc, line))
    }
}

/// Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
/// `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
pub fn xa_air_opt_st_jt_dom(fn_: Val, bn: Val, on: Val, sn: Val, un: Val, fuel: i64) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let blkidx = xa_air_fn_blkidx(fn_);
    let rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, None);
    let pm = xa_air_opt_gvn_preds_opt(head(rr), blocks, blkidx, HashMap::new(), true);
    let idom = xa_air_opt_jt_idom(head(rr), pm, tail(rr), HashMap::new(), 6);
    cons(
        if (!idom.is_none()) {
            xa_air_opt_jt_dom_ok_p(blkidx.get(bn), blkidx.get(on), blkidx.get(sn), vec![blkidx.get(un)], cons(idom, pm))
        } else {
            None
        },
        fuel
    )
}

/// Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
/// function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
/// (no fuel spent) instead of the whole dominator chain.
pub fn xa_air_opt_st_jt_wide_join_p() -> Val {
    let n = 600;
    let src = concat("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n", xa_air_opt_st_wide_blks(0, n, ""), "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n", "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n", "    (block some () (ret v))))\n");
    let pr = xa_air_parse_str(src);
    let fn0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { xa_air_opt_st_find_fn(tail(pr), "w") });
    let dr = (if fn0.is_none() { None } else { xa_air_opt_st_jt_dom(fn0, "j", "some", "none", "some", 100) });
    let or1 = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_h_mod(tail(pr)) });
    let fn_ = (if al_truthy(&(xa_air_err_p(or1))) { None } else { xa_air_opt_st_find_fn(tail(or1), "w") });
    (
        pairp(dr) &&
        (
            al_eq(head(dr), true) &&
            (
                (tail(dr) == 100) &&
                ((!fn_.is_none()) && (xa_air_opt_st_jump_target(fn_, concat("t", n.to_string())) == "none"))
            )
        )
    )
}

/// Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
/// merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
pub fn xa_air_opt_st_jt_merge_use_p() -> Val {
    let src = concat("(air-module jt_merge\n", "  (func m ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((x val) (y val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n", "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n", "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n", "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n", "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n", "    (block tail ((k val)) (ret v)))\n", "  (func d ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((x val) (y val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n", "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n", "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n", "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n", "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n", "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n", "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n", "    (block fj ((k val)) (ret v))))\n");
    let pr = xa_air_parse_str(src);
    let m0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { xa_air_opt_st_find_fn(tail(pr), "m") });
    let d0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { xa_air_opt_st_find_fn(tail(pr), "d") });
    let mr = if m0.is_none() {
        None
    } else {
        xa_air_opt_st_jt_dom(m0, "join", "full", "empty", "tail", 100)
    };
    let dr = (if d0.is_none() { None } else { xa_air_opt_st_jt_dom(d0, "join", "full", "empty", "fj", 100) });
    let or1 = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_h_mod(tail(pr)) });
    let vr = (if al_truthy(&(xa_air_err_p(or1))) { vec![None, None] } else { xa_air_verify_mod(tail(or1)) });
    let m1 = (if al_truthy(&(xa_air_err_p(or1))) { None } else { xa_air_opt_st_find_fn(tail(or1), "m") });
    let d1 = (if al_truthy(&(xa_air_err_p(or1))) { None } else { xa_air_opt_st_find_fn(tail(or1), "d") });
    (
        pairp(mr) &&
        (
            head(mr).is_none() &&
            (
                pairp(dr) &&
                (
                    al_eq(head(dr), true) &&
                    (
                        (!head(vr).is_none()) &&
                        (
                            (!m1.is_none()) &&
                            (
                                (!d1.is_none()) &&
                                (
                                    (xa_air_opt_st_jump_target(m1, "notp") == "join") &&
                                    (xa_air_opt_st_jump_target(d1, "notp") == "empty")
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
/// its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
pub fn xa_air_opt_st_refold_e2e_p() -> Val {
    let h0 = xa_air_lower_str(
        "opt_refold",
        concat("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))", " (rf 1)")
    );
    let h1 = (if al_truthy(&(xa_air_err_p(h0))) { h0 } else { xa_air_opt_h_mod(tail(h0)) });
    let hv = (if al_truthy(&(xa_air_err_p(h1))) { vec![None, None] } else { xa_air_verify_mod(tail(h1)) });
    let l0 = (if al_truthy(&(xa_air_err_p(h1))) { h1 } else { xa_air_h2l_mod(tail(h1)) });
    let l1 = (if al_truthy(&(xa_air_err_p(l0))) { l0 } else { xa_air_opt_l_mod(tail(l0)) });
    let lv = (if al_truthy(&(xa_air_err_p(l1))) { vec![None, None] } else { xa_air_verify_mod(tail(l1)) });
    let fn_ = (if al_truthy(&(xa_air_err_p(h1))) { None } else { xa_air_opt_st_find_fn(tail(h1), "rf") });
    (
        (!head(hv).is_none()) &&
        ((!head(lv).is_none()) && ((!fn_.is_none()) && (xa_air_opt_st_count_op(fn_, "h.is") == 0)))
    )
}

/// Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
/// verify and function `fname` keeps no h.is type test.
pub fn xa_air_opt_st_src_folds_p(mod_name: Val, src: Val, fname: Val) -> Val {
    let h0 = xa_air_lower_str(mod_name, src);
    let h1 = (if al_truthy(&(xa_air_err_p(h0))) { h0 } else { xa_air_opt_h_mod(tail(h0)) });
    let hv = (if al_truthy(&(xa_air_err_p(h1))) { vec![None, None] } else { xa_air_verify_mod(tail(h1)) });
    let l0 = (if al_truthy(&(xa_air_err_p(h1))) { h1 } else { xa_air_h2l_mod(tail(h1)) });
    let l1 = (if al_truthy(&(xa_air_err_p(l0))) { l0 } else { xa_air_opt_l_mod(tail(l0)) });
    let lv = (if al_truthy(&(xa_air_err_p(l1))) { vec![None, None] } else { xa_air_verify_mod(tail(l1)) });
    let fn_ = (if al_truthy(&(xa_air_err_p(h1))) { None } else { xa_air_opt_st_find_fn(tail(h1), fname) });
    (
        (!head(hv).is_none()) &&
        ((!head(lv).is_none()) && ((!fn_.is_none()) && (xa_air_opt_st_count_op(fn_, "h.is") == 0)))
    )
}

/// Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
/// keeps a single live predecessor only once the previous stage's test folds.
pub fn xa_air_opt_st_cascade_lets(i: i64, n: i64, acc: Val) -> Val {
    if (i > n) {
        acc
    } else {
        let pv = concat("v", (al_wrap((i - 1))).to_string());
        xa_air_opt_st_cascade_lets(al_wrap((i + 1)), n, concat(acc, " (let ((v", i.to_string(), " (if (i64-vecp ", pv, ") y (cons ", pv, " z))))"))
    }
}

/// Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade).
pub fn xa_air_opt_st_repeat_str(s: Val, k: i64, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_air_opt_st_repeat_str(s, al_wrap((k - 1)), concat(acc, s))
    }
}

/// Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it).
pub fn xa_air_opt_st_cascade_src(n: i64) -> Val {
    let vn = concat("v", n.to_string());
    concat("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0", xa_air_opt_st_cascade_lets(1, n, ""), " (if (i64-vecp ", vn, ") 1 (if (pairp ", vn, ") (car ", vn, ") 3))", xa_air_opt_st_repeat_str(")", n, ""), "))) (casc nil 1 2)")
}

/// Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
/// type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
/// AIR-L verifies instead of rejecting a header load on a statically known pair.
pub fn xa_air_opt_st_refold_cascade_p() -> Val {
    if al_truthy(&(xa_air_opt_st_src_folds_p("opt_refold2", concat("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0", " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))", " (worker nil 1 2)"), "worker"))) {
        xa_air_opt_st_src_folds_p("opt_refold24", xa_air_opt_st_cascade_src(24), "casc")
    } else {
        None
    }
}

/// Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
/// false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
/// included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
/// `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
pub fn xa_air_opt_st_facts_dead_edge_p() -> Val {
    let src = concat("(air-module dedge\n", "  (func f ((x val) (y val) (z val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val) (z val))\n", "      (= (p val) (h.cons x y))\n", "      (= (c1 b1) (h.is (kind i64-vec) p))\n", "      (br c1 a b))\n", "    (block a () (jump a2))\n", "    (block a2 () (jump (j y)))\n", "    (block b ()\n", "      (= (k val) (h.check (kind pair) z))\n", "      (= (q val) (h.cons p k))\n", "      (jump (j q)))\n", "    (block j ((v val))\n", "      (= (k2 val) (h.check (kind pair) z))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret k2))\n", "    (block f2 () (ret v)))\n", "  (func g ((x val) (y val) (z val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val) (z val))\n", "      (= (c1 b1) (h.is (kind i64-vec) x))\n", "      (br c1 a b))\n", "    (block a () (jump (j y)))\n", "    (block b ()\n", "      (= (q val) (h.cons x z))\n", "      (jump (j q)))\n", "    (block j ((v val))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret y))\n", "    (block f2 () (ret v))))\n");
    let pr = xa_air_parse_str(src);
    let m0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { tail(pr) });
    let f0 = (if m0.is_none() { None } else { xa_air_opt_st_find_fn(m0, "f") });
    let g0 = (if m0.is_none() { None } else { xa_air_opt_st_find_fn(m0, "g") });
    let f1 = (if f0.is_none() { None } else { xa_air_opt_h_facts(f0) });
    let g1 = (if g0.is_none() { None } else { xa_air_opt_h_facts(g0) });
    let vr = if (f1.is_none() || g1.is_none()) {
        vec![None, None]
    } else {
        xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), vec![f1, g1], xa_air_mod_attrs(m0)))
    };
    (
        (!head(vr).is_none()) &&
        (
            (xa_air_opt_st_count_op(f1, "h.is") == 0) &&
            ((xa_air_opt_st_count_op(f1, "h.check") == 1) && (xa_air_opt_st_count_op(g1, "h.is") == 2))
        )
    )
}

/// Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
/// constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
/// one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
pub fn xa_air_opt_st_refold_repeat_p() -> Val {
    let src = concat("(air-module rrep\n", "  (func g ((x val) (y val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val))\n", "      (= (p val) (h.cons x y))\n", "      (= (cp b1) (h.is (kind pair) p))\n", "      (= (k1 val) (h.const (i 1)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c b1) (h.eq k1 k2))\n", "      (br c a b))\n", "    (block a () (jump (j y)))\n", "    (block b () (jump (j p)))\n", "    (block j ((v val))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret y))\n", "    (block f2 () (ret v))))\n");
    let pr = xa_air_parse_str(src);
    let m0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { tail(pr) });
    let f0 = (if m0.is_none() { None } else { xa_air_opt_st_find_fn(m0, "g") });
    let rf = if f0.is_none() {
        None
    } else {
        xa_air_opt_h_refold(xa_air_fn_blocks(f0), xa_air_fn_blkidx(f0))
    };
    let f1 = (if pairp(rf) { xa_air_opt_rebuild_fn(f0, head(rf)) } else { None });
    let vr = if f1.is_none() {
        vec![None, None]
    } else {
        xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), vec![f1], xa_air_mod_attrs(m0)))
    };
    (
        pairp(rf) &&
        (
            al_eq(tail(rf), true) &&
            (
                (!head(vr).is_none()) &&
                ((xa_air_opt_st_count_op(f1, "h.is") == 0) && xa_air_fn_blkidx(f1).get("a").is_none())
            )
        )
    )
}

/// Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
/// here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
/// successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
pub fn xa_air_opt_st_jt_entry_other_p() -> Val {
    let src = concat("(air-module ce1\n", "  (func bad_entry ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap div))\n", "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n", "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n", "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n", "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n", "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n", "    (block u () (ret k))))\n");
    let pr = xa_air_parse_str(src);
    let v0 = (if al_truthy(&(xa_air_err_p(pr))) { vec![None, None] } else { xa_air_verify_mod(tail(pr)) });
    let f0 = if al_truthy(&(xa_air_err_p(pr))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(pr), "bad_entry")
    };
    let dr = (if f0.is_none() { None } else { xa_air_opt_st_jt_dom(f0, "join", "entry", "s", "u", 100) });
    let or1 = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_h_mod(tail(pr)) });
    let v1 = (if al_truthy(&(xa_air_err_p(or1))) { vec![None, None] } else { xa_air_verify_mod(tail(or1)) });
    let f1 = if al_truthy(&(xa_air_err_p(or1))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(or1), "bad_entry")
    };
    (
        (!head(v0).is_none()) &&
        (
            pairp(dr) &&
            (
                head(dr).is_none() &&
                (
                    (!head(v1).is_none()) &&
                    ((!f1.is_none()) && (xa_air_opt_st_jump_target(f1, "notp") == "join"))
                )
            )
        )
    )
}

/// Converts a self-test boolean assertion into nil on pass or the check's name string on failure.
pub fn xa_air_opt_st_check(ok: Val, name: Val) -> Val {
    if al_truthy(&(ok)) {
        None
    } else {
        name
    }
}

/// Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops.
pub fn xa_air_opt_st_chain_blks(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        acc
    } else {
        let si = i.to_string();
        let sn = (al_wrap((i + 1))).to_string();
        let line = if (i == n) {
            concat("    (block b", si, " ((p", si, " i64)) (ret p", si, ")))\n")
        } else {
            concat("    (block b", si, " ((p", si, " i64)) (jump (b", sn, " p", si, ")))\n")
        };
        xa_air_opt_st_chain_blks(al_wrap((i + 1)), n, concat(acc, line))
    }
}

/// Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification.
pub fn xa_air_opt_st_long_chain_p() -> Val {
    let src = concat("(air-module chain68\n  (func f ((x i64)) -> (i64)\n", "    (block entry ((x i64)) (jump (b1 x)))\n", xa_air_opt_st_chain_blks(1, 68, ""), ")\n");
    let pr = xa_air_parse_str(src);
    let or1 = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_l_mod(tail(pr)) });
    let vr = (if al_truthy(&(xa_air_err_p(or1))) { vec![None, None] } else { xa_air_verify_mod(tail(or1)) });
    let fn_ = (if al_truthy(&(xa_air_err_p(or1))) { None } else { xa_air_opt_st_find_fn(tail(or1), "f") });
    ((!head(vr).is_none()) && ((!fn_.is_none()) && (xa_air_fn_blocks(fn_).len() == 1)))
}

/// Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks.
pub fn xa_air_opt_st_call_specialization_p() -> Val {
    let r = xa_air_lower_str(
        "call-test",
        concat("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n", "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n", "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n", "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n", "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n", "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n", "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
    );
    let fs = (if al_truthy(&(xa_air_err_p(r))) { None } else { xa_air_mod_funcs(tail(r)) });
    let f1 = xa_air_opt_h_known_clo_local(fs);
    let m = xa_air_mk_mod("call-test", None, f1, None);
    let s = xa_air_opt_st_find_fn(m, "s");
    let tt = xa_air_opt_st_find_fn(m, "tt");
    let gg = xa_air_opt_st_find_fn(m, "gg");
    let cap = xa_air_opt_st_find_fn(m, "cap");
    let bad = xa_air_opt_st_find_fn(m, "bad");
    let mv = xa_air_opt_st_find_fn(m, "mv");
    let keep = xa_air_opt_st_find_fn(m, "keep");
    if al_truthy(&(s)) {
        if al_truthy(&(tt)) {
            if al_truthy(&(gg)) {
                if al_truthy(&(cap)) {
                    if al_truthy(&(bad)) {
                        if al_truthy(&(mv)) {
                            if al_truthy(&(keep)) {
                                (
                                    (xa_air_opt_st_count_op(s, "call") == 1) &&
                                    (
                                        (xa_air_opt_st_count_op(s, "h.clo.new") == 0) &&
                                        (
                                            (xa_air_term_op(xa_air_blk_term(xa_air_fn_blocks(tt)[0])) == "tailcall") &&
                                            (
                                                xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(tt)[0])).is_none() &&
                                                (
                                                    (xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(gg)[0])) == vec![vec!["ret-guard", "fix"]]) &&
                                                    (
                                                        (xa_air_opt_st_count_op(cap, "h.clo.new") == 1) &&
                                                        (
                                                            (xa_air_opt_st_count_op(bad, "h.clo.new") == 1) &&
                                                            (
                                                                (xa_air_opt_st_count_op(mv, "h.clo.new") == 1) &&
                                                                (xa_air_opt_st_count_op(keep, "h.clo.new") == 1)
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
    } else {
        None
    }
}

/// Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion.
pub fn xa_air_opt_st_dce_vector_p() -> Val {
    let keep1 = xa_air_mk_inst(
        vec![vec!["v1", "i64"]],
        "l.add",
        vec![vec![sym("imm-i"), 1], vec![sym("imm-i"), 2]],
        None,
        None,
        None
    );
    let dead = xa_air_mk_inst(
        vec![vec!["v2", "i64"]],
        "l.add",
        vec![vec![sym("imm-i"), 3], vec![sym("imm-i"), 4]],
        None,
        None,
        None
    );
    let keep2 = xa_air_mk_inst(
        vec![vec!["v3", "i64"]],
        "l.add",
        vec![vec![sym("imm-i"), 5], vec![sym("imm-i"), 6]],
        None,
        None,
        None
    );
    let keep3 = xa_air_mk_inst(
        vec![vec!["v4", "i64"]],
        "l.add",
        vec![vec![sym("imm-i"), 7], vec![sym("imm-i"), 8]],
        None,
        None,
        None
    );
    let insts = vec![keep1, dead, keep2, keep3];
    let uses = HashMap::from([("v1", 1), ("v3", 1), ("v4", 1)]);
    let filtered = xa_air_opt_dce_filter_rev(insts, 3, uses, None, None);
    let kept = xa_air_opt_dce_filter_rev(insts, 3, map_put(uses, "v2", 1), None, None);
    (
        (head(filtered) == vec![keep1, keep2, keep3]) &&
        (al_eq(head(kept), insts) && (nth(2, kept)).is_none())
    )
}

/// Check every current shortcut member against the authoritative effects/flags, not the optimized path itself.
pub fn xa_air_opt_st_shortcuts_p(ops: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let op = head(ops);
        let info = xa_air_op_info(op);
        let pure = xa_air_opt_dce_pure_fast_p(op);
        if (!info.is_none()) {
            if al_truthy(&(xa_air_opt_gvn_nonbarrier_fast_p(op))) {
                if (!(al_truthy(&(xa_air_opt_gvn_barrier_p(op, vec![sym("test-metadata")]))))) {
                    if ((!al_truthy(&(pure))) ||
                            ((nth(4, info) == 0) && (nth(5, info) == 0) && (!al_truthy(&(xa_air_opt_protected_op_p(op)))))) {
                        xa_air_opt_st_shortcuts_p(tail(ops))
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

/// Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset.
pub fn xa_air_opt_st_op_shortcuts_p() -> Val {
    xa_air_opt_st_shortcuts_p(vec![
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
}

/// Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge.
pub fn xa_air_opt_st_gvn_precomputed_complement_p() -> Val {
    let lt = "h.fxcmp.lt:vi:x:0";
    let ge = "h.fxcmp.ge:vi:x:0";
    let av = xa_air_opt_pmap_add(xa_air_opt_pmap_add(xa_air_opt_pmap_empty(), lt, vec!["lt", "b1", None]), ge, vec!["ge", "b1", None]);
    let state = cons(av, vec![lt, "taken", "untaken"]);
    let tests = HashMap::from([("lt", lt), ("ge", ge)]);
    let term = xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), "ge"],
            vec![sym("blk-ref"), "yes", vec![vec![sym("var"), "x"]]],
            vec![sym("blk-ref"), "no", vec![vec![sym("var"), "y"]]]
        ],
        None,
        None
    );
    let yes = xa_air_opt_gvn_in_edge(state, "untaken");
    let no = xa_air_opt_gvn_in_edge(state, "taken");
    let jyes = xa_air_opt_gvn_term(term, yes, tests);
    let jno = xa_air_opt_gvn_term(term, no, tests);
    (
        (xa_air_term_op(jyes) == "jump") &&
        (
            (xa_air_term_args(jyes) == vec![vec![sym("blk-ref"), "yes", vec![vec![sym("var"), "x"]]]]) &&
            (
                (xa_air_term_op(jno) == "jump") &&
                (
                    (xa_air_term_args(jno) == vec![vec![sym("blk-ref"), "no", vec![vec![sym("var"), "y"]]]]) &&
                    al_eq(term, xa_air_opt_gvn_term(term, xa_air_opt_pmap_inter(yes, no), tests))
                )
            )
        )
    )
}

/// Verify that two successive fusions keep all three joins' edge values in SSA order.
pub fn xa_air_opt_st_fd_chain_p() -> Val {
    let src = concat("(air-module fd_chain\n", "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n", "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n", "    (block h1 () (jump j1 x))\n", "    (block c1 () (jump j1 y))\n", "    (block j1 ((a i64)) (br test h2 c2))\n", "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n", "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n", "    (block j2 ((b i64)) (br test h3 c3))\n", "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n", "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n", "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))");
    let pr = xa_air_parse_str(src);
    let m = (if al_truthy(&(xa_air_err_p(pr))) { None } else { tail(pr) });
    let fn_ = (if m.is_none() { None } else { xa_air_opt_st_find_fn(m, "f") });
    if al_truthy(&(fn_)) {
        if al_truthy(&(head(xa_air_verify_mod(m)))) {
            {
                let idx = xa_air_fn_blkidx(fn_);
                let fd = xa_air_opt_l_fuse_diamonds_core(xa_air_fn_blocks(fn_), idx, None, None);
                let p = xa_air_opt_prune_unreachable_core(head(fd), idx);
                let f = xa_air_opt_rebuild_fn(fn_, nth(0, p));
                let j = xa_air_fn_blkidx(f).get("j3");
                if al_truthy(&(tail(fd))) {
                    if (xa_air_fn_blocks(f).len() == 4) {
                        if (!j.is_none()) {
                            if (xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f), j)) == vec![vec!["a", "i64", None], vec!["b", "i64", None], vec!["r", "i64", None]]) {
                                head(xa_air_verify_mod(xa_air_mk_mod("fd_chain", None, vec![f], None)))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// End-to-end optimizer self-test suite verifying AIR-H (facts, check elision, catch isolation, subkinds, cfold,
/// inlining/caps), AIR-L (strength reduction, div/rem, tag0, f64 box forwarding, jump threading, coalescing), and H->L.
pub fn xa_air_opt_selftest() -> Val {
    let h_src = concat("(air-module opt_h_test\n", "  (func h_facts ((a val) (b val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((a val) (b val))\n", "      (= (s val) (h.fx.add a b))\n", "      (= (s2 val) (h.check (kind fix) s))\n", "      (= (c0 b1) (h.is (kind fix) s2))\n", "      (br c0 ok dead))\n", "    (block ok ()\n", "      (= (p val) (h.cons s2 b))\n", "      (= (p2 val) (h.check (kind pair) p))\n", "      (= (np b1) (h.null? p2))\n", "      (br np dead ok2))\n", "    (block ok2 ()\n", "      (= (v val) (h.vec.new s2 b))\n", "      (= (v2 val) (h.check (kind vec) v))\n", "      (ret v2))\n", "    (block dead ()\n", "      (= (z val) (h.const (i 99)))\n", "      (ret z)))\n", "  (func h_refine_no_hoist ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 then_b else_b))\n", "    (block then_b ()\n", "      (= (xr val) (h.refine x (fact (kind pair))))\n", "      (= (xc val) (h.check (kind pair) xr))\n", "      (ret xc))\n", "    (block else_b ()\n", "      (= (xe val) (h.check (kind pair) x))\n", "      (ret xe)))\n", "  (func h_caret_names ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (^r b1) (h.null? x))\n", "      (= (r val) (h.cdr x))\n", "      (br ^r none some))\n", "    (block none ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block some () (ret r)))\n", "  (func h_jt_join ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n", "      (= (hd val) (h.car x))\n", "      (jump (join hd)))\n", "    (block notp ()\n", "      (= (nv val) (h.const nil))\n", "      (jump (join nv)))\n", "    (block join ((v val))\n", "      (= (z b1) (h.null? v))\n", "      (br z empty full))\n", "    (block empty ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block full () (ret v)))\n", "  (func h_jt_loop ((x val)) -> (val)\n", "    (attrs (effects alloc move hp trap div))\n", "    (block entry ((x val))\n", "      (= (z val) (h.const (i 0)))\n", "      (= (one val) (h.const (i 1)))\n", "      (= (empty val) (h.const nil))\n", "      (= (start b1) (h.eq z z))\n", "      (= (gate b1) (h.null? x))\n", "      (br gate skip (head start empty z)))\n", "    (block skip () (ret z))\n", "    (block head ((prev b1) (v val) (n val))\n", "      (= (next b1) (h.null? v))\n", "      (br prev body (done n)))\n", "    (block body ()\n", "      (= (m val) (h.add n one))\n", "      (jump (head next z m)))\n", "    (block done ((total val)) (ret total)))\n", "  (func h_cc_chain ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (r val) (h.cdr x))\n", "      (= (z b1) (h.null? r))\n", "      (br z none some))\n", "    (block none ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block some ()\n", "      (= (a val) (h.car x))\n", "      (ret a)))\n", "  (func h_eq_facts ((x val) (y val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val) (y val))\n", "      (= (p val) (h.cons y y))\n", "      (= (e b1) (h.eq x p))\n", "      (br e same diff))\n", "    (block same ()\n", "      (= (a val) (h.car x))\n", "      (ret a))\n", "    (block diff () (ret y)))\n", "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n", "    (block entry ((x val) (f b1))\n", "      (= (a val) (h.car x))\n", "      (br f yes no))\n", "    (block yes () (jump join))\n", "    (block no () (jump join))\n", "    (block join ()\n", "      (= (b val) (h.car x))\n", "      (ret a b)))\n", "  (func h_gvn_false ((x val)) -> (b1)\n", "    (block entry ((x val))\n", "      (= (a b1) (h.is (kind pair) x))\n", "      (br a yes no))\n", "    (block yes () (ret a))\n", "    (block no ()\n", "      (= (b b1) (h.is (kind pair) x))\n", "      (ret b)))\n", "  (func h_cfold_wrap ((x val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val))\n", "      (= (hi val) (h.const (i 1152921504606846975)))\n", "      (= (one val) (h.const (i 1)))\n", "      (= (w val) (h.fx.add hi one))\n", "      (= (big val) (h.add hi one))\n", "      (= (c0 b1) (h.fx.lt w one))\n", "      (br c0 yes_b no_b))\n", "    (block yes_b ()\n", "      (= (s val) (h.fx.add w big))\n", "      (ret s))\n", "    (block no_b ()\n", "      (ret big)))\n", "  (func h_catch_keep () -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ()\n", "      (h.catch.enter (blk hnd))\n", "      (= (c b1) (h.eq nil nil))\n", "      (br c ok dead))\n", "    (block ok ()\n", "      (h.catch.exit)\n", "      (= (r val) (h.const (i 7)))\n", "      (ret r))\n", "    (block dead ()\n", "      (h.catch.exit)\n", "      (= (d val) (h.const (i 8)))\n", "      (ret d))\n", "    (block hnd ((hv val)) (attrs handler)\n", "      (ret hv)))\n", "  (func catch_leak ((x val)) -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ((x val))\n", "      (h.catch.enter (blk hnd))\n", "      (= (r val) (call may_throw))\n", "      (= (xf val) (h.check (kind fix) x))\n", "      (h.catch.exit)\n", "      (ret xf))\n", "    (block hnd ((hv val)) (attrs handler)\n", "      (= (x2 val) (h.check (kind fix) x))\n", "      (ret x2)))\n", "  (func vec_subkind ((s val)) -> (b1)\n", "    (attrs (effects trap))\n", "    (block entry ((s val))\n", "      (= (v val) (h.check (kind vec) s))\n", "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n", "      (ret is_rf)))\n", "  (func h_eq_t_sym () -> (b1 b1)\n", "    (block entry ()\n", "      (= (ct val) (h.const t))\n", "      (= (cst val) (h.const (sym t)))\n", "      (= (e1 b1) (h.eq ct cst))\n", "      (= (cfoo_u val) (h.const (sym FOO)))\n", "      (= (cfoo_l val) (h.const (sym foo)))\n", "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n", "      (ret e1 e2)))\n", "  (func h_inl_leaf ((x val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val))\n", "      (= (c1 val) (h.const (i 1)))\n", "      (= (r val) (h.fx.add x c1))\n", "      (ret r)))\n", "  (func h_inl_ret_nil ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (ret nil)))\n", "  (func h_inl_noinline ((x val)) -> (val)\n", "    (attrs noinline)\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func h_inl_cap_io ((x val)) -> (val)\n", "    (attrs (caps io))\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func h_inl_2blk ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (jump (done x)))\n", "    (block done ((y val))\n", "      (ret y)))\n", "  (func h_inl_diamond ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (= (c b1) (h.null? x))\n", "      (br c tb fb))\n", "    (block tb ()\n", "      (= (t0 val) (h.const (i 10)))\n", "      (jump (join t0)))\n", "    (block fb ()\n", "      (= (f0 val) (h.const (i 20)))\n", "      (jump (join f0)))\n", "    (block join ((res val))\n", "      (ret res)))\n", "  (func h_inl_loop ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (jump (hdr x)))\n", "    (block hdr ((v val))\n", "      (= (c b1) (h.null? v))\n", "      (br c done hdr_loop))\n", "    (block hdr_loop ()\n", "      (jump (hdr v)))\n", "    (block done ()\n", "      (ret x)))\n", "  (func h_inl_mv ((x val)) -> (val val)\n", "    (block entry ((x val))\n", "      (jump (done x)))\n", "    (block done ((y val))\n", "      (ret y x)))\n", "  (func h_inl_caller ((a val) (b val)) -> (val val)\n", "    (attrs (effects read write alloc move hp trap) (caps))\n", "    (block entry ((a val) (b val))\n", "      (= (r1 val) (call (sym h_inl_leaf) a))\n", "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n", "      (= (r3 val) (call (sym h_inl_noinline) r1))\n", "      (= (r4 val) (call (sym h_inl_2blk) r2))\n", "      (= (r5 val) (call (sym h_inl_diamond) r4))\n", "      (= (r6 val) (h.cons r3 r5))\n", "      (ret r6 r1)))\n", "  (func h_inl_rej_multi ((x val)) -> (val val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val))\n", "      (= (a val) (call (sym h_inl_loop) x))\n", "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n", "      (ret b c)))\n", "  (func h_fxshr_add_fix ((x val)) -> (val val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (xf val) (h.check (kind fix) x))\n", "      (= (k1 val) (h.const (i 1)))\n", "      (= (sh val) (h.fx.shr xf k1))\n", "      (= (c1 val) (h.const (i 10)))\n", "      (= (c5 val) (h.const (i 5)))\n", "      (= (s1 val) (h.add sh c1))\n", "      (= (s2 val) (h.sub c5 sh))\n", "      (= (c2 val) (h.check (kind fix) s1))\n", "      (= (c3 val) (h.check (kind fix) s2))\n", "      (ret c2 c3)))\n", "  (func h_inl_self ((n val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((n val))\n", "      (= (r val) (call (sym h_inl_self) n))\n", "      (ret r)))\n", "  (func h_inl_cap_ok ((a val)) -> (val)\n", "    (attrs (effects trap) (caps io))\n", "    (block entry ((a val))\n", "      (= (r val) (call (sym h_inl_cap_io) a))\n", "      (ret r)))\n", "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n", "    (attrs (effects read write alloc move hp trap div sync))\n", "    (block entry ((a val) (b val))\n", "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n", "      (= (fc val) (h.check (kind f64) f))\n", "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n", "      (= (sc val) (h.check (kind string) s))\n", "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n", "      (= (nc val) (h.check (kind fix) n))\n", "      (= (m val) (call.rt (sym rt_b_make_map)))\n", "      (= (mc val) (h.check (kind map) m))\n", "      (= (y val) (call.rt (sym rt_b_sym) sc))\n", "      (= (yc val) (h.check (kind symbol) y))\n", "      (ret fc sc nc mc yc))))\n");
    let hp = xa_air_parse_str(h_src);
    let hr = (if al_truthy(&(xa_air_err_p(hp))) { hp } else { xa_air_opt_h_mod(tail(hp)) });
    let hmod = (if al_truthy(&(xa_air_err_p(hr))) { None } else { tail(hr) });
    let hver = (if hmod.is_none() { vec![None, vec!["parse/opt error"]] } else { xa_air_verify_mod(hmod) });
    let fn_hf = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_facts") });
    let fn_hn = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_refine_no_hoist") });
    let fn_hc = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_cfold_wrap") });
    let fn_hk = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_catch_keep") });
    let fn_cl = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "catch_leak") });
    let fn_vs = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "vec_subkind") });
    let fn_eq = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_eq_t_sym") });
    let fn_inlc = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_inl_caller") });
    let fn_inls = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_inl_self") });
    let fn_inlio = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_inl_cap_ok") });
    let fn_inlrj = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_inl_rej_multi") });
    let fn_fxshr = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_fxshr_add_fix") });
    let fn_rtf = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_rt_facts") });
    let cl_hnd_insts = if ((!fn_cl.is_none()) && (xa_air_fn_blocks(fn_cl).len() >= 2)) {
        xa_air_blk_insts(xa_air_fn_blocks(fn_cl)[1])
    } else {
        None
    };
    let cl_hnd_chk_kept = (
        (!cl_hnd_insts.is_none()) &&
        (xa_air_opt_st_count_op_insts(cl_hnd_insts, 0, cl_hnd_insts.len(), "h.check", 0) == 1)
    );
    let eq_insts = if ((!fn_eq.is_none()) && (xa_air_fn_blocks(fn_eq).len() >= 1)) {
        xa_air_blk_insts(xa_air_fn_blocks(fn_eq)[0])
    } else {
        None
    };
    let refined_flist = vec![vec!["kind", "vec"], vec!["kind", "raw-f64-struct"]];
    let fx_inst = (if fn_hf.is_none() { None } else { xa_air_opt_st_find_inst(fn_hf, "h.fx.add") });
    let cons_inst = (if fn_hf.is_none() { None } else { xa_air_opt_st_find_inst(fn_hf, "h.cons") });
    let vec_inst = (if fn_hf.is_none() { None } else { xa_air_opt_st_find_inst(fn_hf, "h.vec.new") });
    let l_src = concat("(air-module opt_l_test\n", "  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (fv val fix))\n", "      (= (w0 i64) (l.val.bits fv))\n", "      (= (w1 i64) (l.mul x (i 8)))\n", "      (= (w2 i64) (l.add w0 w1))\n", "      (= (w3 i64) (l.add w2 (i 0)))\n", "      (= (fx0 val) (l.fix.word w3))\n", "      (= (rt1 i64) (l.val.bits fx0))\n", "      (= (rt2 val) (l.fix.word w0))\n", "      (= (dead i64) (l.add (i 10) (i 20)))\n", "      (= (cmp b1) (l.lt (i 3) (i 5)))\n", "      (br cmp pt deadb))\n", "    (block pt ()\n", "      (jump (done fx0 rt2 rt1)))\n", "    (block deadb ()\n", "      (= (z i64) (l.sdiv x (i 0)))\n", "      (ret fv fv x))\n", "    (block done ((r0 val) (r1 val) (r2 i64))\n", "      (ret r0 r1 r2)))\n", "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n", "    (attrs (effects alloc move hp))\n", "    (block entry ((a val) (b val) (c val))\n", "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p1 (i 8) a)\n", "      (l.store (type val) p1 (i 16) b)\n", "      (= (v1 val) (l.tag p1 (i 1)))\n", "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p2 (i 8) v1)\n", "      (l.store (type val) p2 (i 16) c)\n", "      (= (v2 val) (l.tag p2 (i 1)))\n", "      (ret v2)))\n", "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ((a val) (b val) (d i64) (d2 i64))\n", "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p1 (i 8) a)\n", "      (l.store (type val) p1 (i 16) b)\n", "      (= (v1 val) (l.tag p1 (i 1)))\n", "      (= (q i64) (l.sdiv d d2))\n", "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p2 (i 8) v1)\n", "      (l.store (type val) p2 (i 16) b)\n", "      (= (v2 val) (l.tag p2 (i 1)))\n", "      (ret v2)))\n", "  (func l_valbits_const ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (c8 val) (h.const (i 8)))\n", "      (= (w8 i64) (l.val.bits c8))\n", "      (= (m i64) (l.mul x w8))\n", "      (= (c0 val) (h.const (i 0)))\n", "      (= (w0 i64) (l.val.bits c0))\n", "      (= (r i64) (l.add m w0))\n", "      (= (cn val) (h.const nil))\n", "      (= (wn i64) (l.val.bits cn))\n", "      (= (rn b1) (l.eq wn (i 7)))\n", "      (br rn then_b else_b))\n", "    (block then_b ()\n", "      (ret r))\n", "    (block else_b ()\n", "      (ret x)))\n", "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (y i32))\n", "      (= (q8 i64) (l.udiv x (i 8)))\n", "      (= (r8 i64) (l.urem x (i 8)))\n", "      (= (q3 i64) (l.udiv x (i 3)))\n", "      (= (r7 i64) (l.urem x (i 7)))\n", "      (= (q0 i64) (l.udiv x (i 0)))\n", "      (= (q32 i32) (l.udiv y (i 3)))\n", "      (ret q8 r8 q3 r7 q0 q32)))\n", "  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n", "    (block entry ((a f64) (b f64) (flag b1))\n", "      (br flag fast slow))\n", "    (block fast ()\n", "      (= (c b1) (l.fcmp (sym ogt) a b))\n", "      (= (vt val) (h.const t))\n", "      (= (vn val) (h.const nil))\n", "      (= (s val) (l.select c vt vn))\n", "      (jump (join s)))\n", "    (block slow ()\n", "      (= (k b1) (l.fcmp (sym olt) a b))\n", "      (= (vt2 val) (h.const t))\n", "      (= (vn2 val) (h.const nil))\n", "      (= (sv val) (l.select k vt2 vn2))\n", "      (jump (join sv)))\n", "    (block join ((r0 val))\n", "      (= (bits i64) (l.val.bits r0))\n", "      (= (is_nil b1) (l.eq bits (i 7)))\n", "      (br is_nil f_blk t_blk))\n", "    (block t_blk ()\n", "      (ret (i 1)))\n", "    (block f_blk ()\n", "      (ret (i 0))))\n", "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n", "    (block entry ((a f64) (b f64))\n", "      (= (c b1) (l.fcmp (sym ogt) a b))\n", "      (= (vt val) (h.const t))\n", "      (= (vn val) (h.const nil))\n", "      (= (s val) (l.select c vt vn))\n", "      (jump (join s)))\n", "    (block join ((r0 val))\n", "      (= (bits i64) (l.val.bits r0))\n", "      (= (is_nil b1) (l.eq bits (i 7)))\n", "      (br is_nil f_blk t_blk))\n", "    (block t_blk ()\n", "      (ret r0))\n", "    (block f_blk ()\n", "      (ret r0)))\n", "  (func l_tag_valbits_and7 () -> (i64)\n", "    (attrs (effects alloc move hp))\n", "    (block entry ()\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (b i64) (l.val.bits v))\n", "      (= (tg i64) (l.and b (i 7)))\n", "      (= (c b1) (l.eq tg (i 5)))\n", "      (br c ok bad))\n", "    (block ok ()\n", "      (ret tg))\n", "    (block bad ()\n", "      (ret (i 0))))\n", "  (func l_f64_box_fwd ((x f64)) -> (f64)\n", "    (attrs (effects read write alloc move hp))\n", "    (block entry ((x f64))\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type f64) p (i 8) x)\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (y f64) (l.load (type f64) v (i 3)))\n", "      (= (z f64) (l.fadd y x))\n", "      (ret z)))\n", "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n", "    (attrs (effects read write alloc move hp))\n", "    (block entry ((x f64) (k i64))\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type f64) p (i 8) x)\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type i64) p2 (i 8) k)\n", "      (= (v2 val) (l.tag p2 (i 5)))\n", "      (= (y f64) (l.load (type f64) v (i 3)))\n", "      (ret y v2)))\n", "  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n", "    (block entry ((b8 i8) (u i64))\n", "      (= (z i64) (l.zext (type i64) b8))\n", "      (= (s1 i64) (l.shl z (i 3)))\n", "      (= (r1 i64) (l.sar s1 (i 3)))\n", "      (= (s2 i64) (l.shl u (i 3)))\n", "      (= (r2 i64) (l.sar s2 (i 3)))\n", "      (ret r1 r2)))\n", "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n", "    (block entry ((x i64) (n i64) (w i32))\n", "      (= (m i64) (l.and (i 63) n))\n", "      (jump (shift)))\n", "    (block shift ()\n", "      (= (a i64) (l.shr x m))\n", "      (= (b i32) (l.sar w m))\n", "      (ret a b m)))\n", "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (fv val fix))\n", "      (= (q2 i64) (l.sdiv x (i 2)))\n", "      (= (r4 i64) (l.srem x (i 4)))\n", "      (= (q3 i64) (l.sdiv x (i 3)))\n", "      (= (r7 i64) (l.srem x (i 7)))\n", "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n", "      (= (wb i64) (l.val.bits fv))\n", "      (= (tg0 i64) (l.and wb (i 7)))\n", "      (ret q2 r4 q3 r7 q1b tg0)))\n", "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n", "    (block entry ((x i64))\n", "      (= (a1 i64) (l.add x (i 8)))\n", "      (= (a2 i64) (l.add a1 (i 16)))\n", "      (= (b1 i64) (l.add x (i 10)))\n", "      (= (b2 i64) (l.sub b1 (i 10)))\n", "      (= (c1 i64) (l.add x (i 5)))\n", "      (= (c2 i64) (l.sub c1 (i 12)))\n", "      (= (d1 i64) (l.add x (i 2000000000)))\n", "      (= (d2 i64) (l.add d1 (i 2000000000)))\n", "      (ret a2 b2 c2 d2)))\n", "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n", "    (block entry ((x i64) (n i64))\n", "      (= (a b1) (l.ult x n))\n", "      (br a yes no))\n", "    (block yes ()\n", "      (= (yt b1) (l.ult x n))\n", "      (br yt (out (i 1)) wrong))\n", "    (block no ()\n", "      (= (nt b1) (l.ult x n))\n", "      (br nt wrong (out (i 2))))\n", "    (block wrong () (ret (i 3)))\n", "    (block out ((v i64)) (ret v)))\n", "  (func l_gvn_valload ((v val)) -> (i64 i64)\n", "    (block entry ((v val))\n", "      (= (a i64) (l.load (type i64) v (i -5)))\n", "      (= (b i64) (l.load (type i64) v (i -5)))\n", "      (ret a b)))\n", "  (func l_jt_noparam ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (c b1) (l.eq x (i 7)))\n", "      (br c pa j))\n", "    (block pa ()\n", "      (= (y i64) (l.add x (i 1)))\n", "      (= (e b1) (l.eq y (i 9)))\n", "      (br e out j))\n", "    (block out () (ret y))\n", "    (block j ()\n", "      (= (d b1) (l.eq x (i 7)))\n", "      (br d yes no))\n", "    (block yes () (ret (i 1)))\n", "    (block no () (ret (i 2))))\n", "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n", "    (block entry ((p ptr))\n", "      (= (a i64) (l.load (type i64) p (i 0)))\n", "      (l.store (type i64) p (i 0) (i 42))\n", "      (= (b i64) (l.load (type i64) p (i 0)))\n", "      (ret a b)))\n", "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n", "    (block entry ((v val) (flag b1))\n", "      (= (a i64) (l.val.bits v))\n", "      (br flag call_arm join))\n", "    (block call_arm ()\n", "      (= (w val) (call.rt (sym rt_b_cons) v v))\n", "      (jump join))\n", "    (block join ()\n", "      (= (b i64) (l.val.bits v))\n", "      (ret a b)))\n", "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n", "    (block entry ((v val (immutable)))\n", "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n", "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n", "      (ret a b)))\n", "  (func l_zext_cmp ((f b1)) -> (b1)\n", "    (block entry ((f b1))\n", "      (= (w i64) (l.zext (type i64) f))\n", "      (= (p b1) (l.eq (i 1) w))\n", "      (ret p)))\n", "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n", "    (block entry ((v val) (flag b1))\n", "      (= (b0 i64) (l.val.bits v))\n", "      (= (t0 i64) (l.and b0 (i 7)))\n", "      (br flag single_p other_p))\n", "    (block single_p ()\n", "      (= (b1 i64) (l.val.bits v))\n", "      (= (t1 i64) (l.and b1 (i 7)))\n", "      (jump (join t1)))\n", "    (block other_p ()\n", "      (jump (join t0)))\n", "    (block join ((jv i64))\n", "      (= (b2 i64) (l.val.bits v))\n", "      (ret jv b2)))\n", "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n", "    (block entry ((x val) (n i64))\n", "      (jump (hdr x n)))\n", "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n", "      (= (c b1) (l.gt pn (i 0)))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (n1 i64) (l.sub pn (i 1)))\n", "      (jump (hdr px n1)))\n", "    (block done ()\n", "      (ret px pn)))\n", "  (func l_merge_chain ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (a i64) (l.add x (i 1)))\n", "      (jump (b1 a)))\n", "    (block b1 ((p1 i64))\n", "      (= (b i64) (l.add p1 (i 2)))\n", "      (jump (b2 b)))\n", "    (block b2 ((p2 i64))\n", "      (ret p2)))\n", "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n", "    (block entry ((x i64) (f b1))\n", "      (br f hot_b cold_pre))\n", "    (block hot_b ()\n", "      (jump cold_dst))\n", "    (block cold_pre ()\n", "      (ret x))\n", "    (block cold_dst () (attrs cold)\n", "      (ret (i 0))))\n", "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n", "    (attrs (effects write) (caps))\n", "    (block entry ((x val (immutable)) (v val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val))\n", "      (l.store.wb p (i 8) v)\n", "      (ret p)))\n", "  (func l_sc_const_keep ((v val)) -> (val)\n", "    (attrs (effects write) (caps))\n", "    (block entry ((v val))\n", "      (= (c val) (h.const (i 0)))\n", "      (jump (b1 c)))\n", "    (block b1 ((p val))\n", "      (l.store.wb p (i 8) v)\n", "      (ret p)))\n", "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n", "    (attrs (effects) (caps))\n", "    (block entry ((x val))\n", "      (= (k i64) (l.val.bits x))\n", "      (jump b1))\n", "    (block b1 ()\n", "      (= (rx val) (h.refine x (fact fix)))\n", "      (ret rx k)))\n", "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n", "    (attrs (effects trap) (caps))\n", "    (block entry ((x val) (a i64) (b i64))\n", "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n", "      (jump (t1 a)))\n", "    (block t1 ((p i64))\n", "      (ret p)))\n", "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n", "    (attrs (effects read) (caps))\n", "    (block entry ((x val) (base ptr))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val))\n", "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n", "      (ret n)))\n", "  (func l_sc_atomic_tag ((x val)) -> (i64)\n", "    (attrs (effects read sync) (caps))\n", "    (block entry ((x val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val (tag 1)))\n", "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n", "      (ret v)))\n", "  (func l_sc_atomic_kind ((x val)) -> (i64)\n", "    (attrs (effects read sync) (caps))\n", "    (block entry ((x val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val (kind pair)))\n", "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n", "      (ret v))))\n");
    let lp = xa_air_parse_str(l_src);
    let lr = (if al_truthy(&(xa_air_err_p(lp))) { lp } else { xa_air_opt_l_mod(tail(lp)) });
    let lmod = (if al_truthy(&(xa_air_err_p(lr))) { None } else { tail(lr) });
    let lver = (if lmod.is_none() { vec![None, vec!["parse/opt error"]] } else { xa_air_verify_mod(lmod) });
    let fn_ls = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_sr_tag0") });
    let fn_lc = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_coalesce_ok") });
    let fn_lb = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_coalesce_barrier") });
    let fn_lvc = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_valbits_const") });
    let fn_lud = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_udivrem_sr") });
    let fn_cbr = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_cbr_select") });
    let fn_cbk = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_cbr_keep_multi") });
    let fn_ltg = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_tag_valbits_and7") });
    let fn_lff = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_f64_box_fwd") });
    let fn_lfb = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_f64_box_barrier") });
    let fn_lss = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_sar_shl_61") });
    let fn_lsd = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_sdivrem_sr") });
    let fn_lms = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_masked_shifts") });
    let fn_las = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_add_sub_reassoc") });
    let fn_ltc = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_tag_cse_spred") });
    let fn_gvh = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_gvn_diamond") });
    let fn_gvf = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_gvn_false") });
    let fn_gvg = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_gvn_guard") });
    let fn_gvs = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_gvn_store") });
    let fn_gva = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_gvn_safepoint") });
    let fn_gvi = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_gvn_immutable") });
    let fn_jtj = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_jt_join") });
    let fn_jtloop = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_jt_loop") });
    let fn_crt = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_caret_names") });
    let fn_ccc = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_cc_chain") });
    let fn_eqf = (if hmod.is_none() { None } else { xa_air_opt_st_find_fn(hmod, "h_eq_facts") });
    let fn_gvv = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_gvn_valload") });
    let fn_jtl = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_jt_noparam") });
    let fn_zb = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_zext_cmp") });
    let fn_invp = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_inv_bparam") });
    let fn_mch = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_merge_chain") });
    let fn_mcs = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_merge_cold_split") });
    let fn_lenof = (if lmod.is_none() { None } else { xa_air_opt_st_find_fn(lmod, "l_sc_lenof_rename") });
    let lenof_ld = (if fn_lenof.is_none() { None } else { xa_air_opt_st_find_inst(fn_lenof, "l.load") });
    let shl_lvc = (if fn_lvc.is_none() { None } else { xa_air_opt_st_find_inst(fn_lvc, "l.shl") });
    let e2e_src = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)";
    let e2e_h0 = xa_air_lower_str("opt_e2e", e2e_src);
    let e2e_h1 = (if al_truthy(&(xa_air_err_p(e2e_h0))) { e2e_h0 } else { xa_air_opt_h_mod(tail(e2e_h0)) });
    let e2e_hv = if al_truthy(&(xa_air_err_p(e2e_h1))) {
        vec![None, None]
    } else {
        xa_air_verify_mod(tail(e2e_h1))
    };
    let e2e_l0 = (if al_truthy(&(xa_air_err_p(e2e_h1))) { e2e_h1 } else { xa_air_h2l_mod(tail(e2e_h1)) });
    let e2e_l1 = (if al_truthy(&(xa_air_err_p(e2e_l0))) { e2e_l0 } else { xa_air_opt_l_mod(tail(e2e_l0)) });
    let e2e_lv = if al_truthy(&(xa_air_err_p(e2e_l1))) {
        vec![None, None]
    } else {
        xa_air_verify_mod(tail(e2e_l1))
    };
    let fn_sum2 = if al_truthy(&(xa_air_err_p(e2e_l1))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(e2e_l1), "sum2")
    };
    let cap_src = concat("(air-module cap_rej_test\n", "  (func cap_callee ((x val)) -> (val)\n", "    (attrs (caps io))\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func cap_caller ((a val)) -> (val)\n", "    (attrs (effects trap) (caps))\n", "    (block entry ((a val))\n", "      (= (r val) (call (sym cap_callee) a))\n", "      (ret r))))\n");
    let cap_p = xa_air_parse_str(cap_src);
    let cap_o = (if al_truthy(&(xa_air_err_p(cap_p))) { cap_p } else { xa_air_opt_h_mod(tail(cap_p)) });
    let fn_cap_rej = if al_truthy(&(xa_air_err_p(cap_o))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(cap_o), "cap_caller")
    };
    let eff_src = concat("(air-module unpriv_eff_test\n", "  (func f ((a val) (b val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div) (caps))\n", "    (block entry ((a val) (b val))\n", "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n", "      (ret p))))\n");
    let eff_p = xa_air_parse_str(eff_src);
    let eff_o = (if al_truthy(&(xa_air_err_p(eff_p))) { eff_p } else { xa_air_opt_l_mod(tail(eff_p)) });
    let eff_v = if al_truthy(&(xa_air_err_p(eff_o))) {
        vec![None, None]
    } else {
        xa_air_verify_mod(tail(eff_o))
    };
    let fn_eff_unpriv = (if al_truthy(&(xa_air_err_p(eff_o))) { None } else { xa_air_opt_st_find_fn(tail(eff_o), "f") });
    let checks = vec![
        xa_air_opt_st_check(xa_air_opt_st_dce_vector_p(), "dce-vector-reuse"),
        xa_air_opt_st_check(xa_air_opt_st_op_shortcuts_p(), "op-shortcuts-match-metadata"),
        xa_air_opt_st_check(xa_air_opt_st_gvn_precomputed_complement_p(), "h-gvn-precomputed-complement"),
        xa_air_opt_st_check(xa_air_opt_st_fd_chain_p(), "l-fuse-diamond-chain"),
        xa_air_opt_st_check((!head(hver).is_none()), "h-verify"),
        xa_air_opt_st_check(((!fn_hf.is_none()) && (xa_air_opt_st_count_op(fn_hf, "h.check") == 0)), "h-check-elided"),
        xa_air_opt_st_check(((!fn_hf.is_none()) && (xa_air_fn_blocks(fn_hf).len() == 3)), "h-dead-blk-pruned"),
        xa_air_opt_st_check(if (!fx_inst.is_none()) {
            xa_air_v_has_fact_p(xa_air_inst_facts(fx_inst), "fix")
        } else {
            None
        }, "h-fact-fix"),
        xa_air_opt_st_check(if (!cons_inst.is_none()) {
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(cons_inst), vec!["kind", "pair"])
        } else {
            None
        }, "h-fact-pair"),
        xa_air_opt_st_check(if (!vec_inst.is_none()) {
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(vec_inst), vec!["kind", "vec"])
        } else {
            None
        }, "h-fact-vec"),
        xa_air_opt_st_check(((!fn_hn.is_none()) && (xa_air_opt_st_count_op(fn_hn, "h.check") == 1)), "h-no-hoist-refine"),
        xa_air_opt_st_check(if (!fn_hc.is_none()) {
            xa_air_opt_st_has_const_i_p(fn_hc, -1152921504606846976)
        } else {
            None
        }, "h-fx-wrap-fold"),
        xa_air_opt_st_check(((!fn_hc.is_none()) && (xa_air_opt_st_count_op(fn_hc, "h.add") == 1)), "h-bigint-kept"),
        xa_air_opt_st_check(((!fn_hc.is_none()) && (xa_air_fn_blocks(fn_hc).len() == 2)), "h-br-folded"),
        xa_air_opt_st_check(((!fn_hk.is_none()) && (xa_air_fn_blocks(fn_hk).len() == 3)), "h-catch-kept"),
        xa_air_opt_st_check(if (!fn_cl.is_none()) {
            if al_truthy(&(cl_hnd_chk_kept)) {
                (xa_air_opt_st_count_op(fn_cl, "h.check") == 2)
            } else {
                None
            }
        } else {
            None
        }, "h-catch-no-leak"),
        xa_air_opt_st_check(if (!fn_vs.is_none()) {
            if (xa_air_opt_st_count_op(fn_vs, "h.is") == 1) {
                if (xa_air_opt_h_facts_disjoint_p(vec![vec!["kind", "vec"]], "raw-f64-struct")).is_none() {
                    if al_truthy(&(xa_air_opt_h_facts_satisfy_p(vec![vec!["kind", "raw-f64-struct"]], "vec"))) {
                        if al_truthy(&(xa_air_opt_h_facts_satisfy_p(refined_flist, "raw-f64-struct"))) {
                            xa_air_opt_h_facts_disjoint_p(refined_flist, "raw-i64-struct")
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
        }, "h-vec-subkind-sym"),
        xa_air_opt_st_check(if (!fn_eq.is_none()) {
            if (!eq_insts.is_none()) {
                if (xa_air_opt_st_count_op(fn_eq, "h.eq") == 2) {
                    xa_air_opt_st_all_heq_true_p(eq_insts, 0, eq_insts.len())
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }, "h-eq-t-sym-fold"),
        xa_air_opt_st_check((!head(lver).is_none()), "l-verify"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_opt_st_count_op(fn_ls, "l.mul") == 0)), "l-sr-mul-to-shl"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_opt_st_count_op(fn_ls, "l.shl") == 1)), "l-sr-shl-emitted"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_opt_st_count_attr(fn_ls, "l.fix.word", "tag0", true) == 1)), "l-tag0-fixword"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_opt_st_count_op(fn_ls, "l.val.bits") == 1)), "l-roundtrip-valbits"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_opt_st_count_op(fn_ls, "l.fix.word") == 1)), "l-roundtrip-fixword"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && (xa_air_fn_blocks(fn_ls).len() == 1)), "l-jump-thread-prune"),
        xa_air_opt_st_check(((!fn_ls.is_none()) && ((xa_air_fn_effects(fn_ls) & 32) == 0)), "l-fix-effects"),
        xa_air_opt_st_check((
            (!fn_lc.is_none()) &&
            (xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-total", 48) == 1)
        ), "l-coalesce-leader"),
        xa_air_opt_st_check((
            (!fn_lc.is_none()) &&
            (xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-member", true) == 1)
        ), "l-coalesce-member"),
        xa_air_opt_st_check((
            (!fn_lb.is_none()) &&
            (xa_air_opt_st_count_attr(fn_lb, "l.alloc", "alloc-batch-member", true) == 0)
        ), "l-coalesce-barrier"),
        xa_air_opt_st_check((
            (!fn_lvc.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_lvc, "l.val.bits") == 0) &&
                (
                    (xa_air_opt_st_count_op(fn_lvc, "l.mul") == 0) &&
                    (xa_air_opt_st_count_op(fn_lvc, "l.add") == 0)
                )
            )
        ), "l-valbits-const-fold"),
        xa_air_opt_st_check(((!shl_lvc.is_none()) && (nth(1, xa_air_inst_args(shl_lvc)) == vec![sym("imm-i"), 6])), "l-valbits-const-shl6"),
        xa_air_opt_st_check((
            (!fn_lms.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_lms, "l.and") == 1) &&
                (
                    (nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.shr"))) == vec![sym("var"), "n"]) &&
                    (nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.sar"))) == vec![sym("var"), "n"])
                )
            )
        ), "l-bypass-mod64-shift-count-only"),
        xa_air_opt_st_check(((!fn_lvc.is_none()) && (xa_air_fn_blocks(fn_lvc).len() == 1)), "l-valbits-nil-prune"),
        xa_air_opt_st_check(((!fn_sum2.is_none()) && (xa_air_opt_st_count_op(fn_sum2, "l.val.bits") == 2)), "e2e-sum2-const-valbits"),
        xa_air_opt_st_check((
            (!fn_lud.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_lud, "l.udiv") == 2) &&
                (
                    (xa_air_opt_st_count_op(fn_lud, "l.urem") == 0) &&
                    (
                        (xa_air_opt_st_count_op(fn_lud, "l.umulh") == 2) &&
                        (xa_air_opt_st_count_op(fn_lud, "l.and") == 1)
                    )
                )
            )
        ), "l-udivrem-sr"),
        xa_air_opt_st_check((
            (!fn_cbr.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_cbr, "l.select") == 0) &&
                (xa_air_opt_st_count_op(fn_cbr, "l.val.bits") == 0)
            )
        ), "l-cbr-select-elim"),
        xa_air_opt_st_check(((!fn_cbk.is_none()) && (xa_air_opt_st_count_op(fn_cbk, "l.select") == 1)), "l-cbr-keep-multi-use"),
        xa_air_opt_st_check(xa_air_opt_st_call_specialization_p(), "h-known-call-specialization"),
        xa_air_opt_st_check((
            (!fn_inlc.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_inlc, "call") == 1) &&
                ((xa_air_fn_blocks(fn_inlc).len() >= 5) && (xa_air_opt_st_count_op(fn_inlc, "h.fx.add") == 1))
            )
        ), "h-inline-leaf-multiblk"),
        xa_air_opt_st_check(((!fn_inlrj.is_none()) && (xa_air_opt_st_count_op(fn_inlrj, "call") == 2)), "h-inline-reject-loop-mv"),
        xa_air_opt_st_check(((!fn_fxshr.is_none()) && (xa_air_opt_st_count_op(fn_fxshr, "h.check") == 1)), "h-fxshr-add-fix"),
        xa_air_opt_st_check(((!fn_inls.is_none()) && (xa_air_opt_st_count_op(fn_inls, "call") == 1)), "h-inline-no-self"),
        xa_air_opt_st_check(((!fn_inlio.is_none()) && (xa_air_opt_st_count_op(fn_inlio, "call") == 0)), "h-inline-caps-ok"),
        xa_air_opt_st_check(((!fn_cap_rej.is_none()) && (xa_air_opt_st_count_op(fn_cap_rej, "call") == 1)), "h-inline-caps-reject"),
        xa_air_opt_st_check(((!fn_rtf.is_none()) && (xa_air_opt_st_count_op(fn_rtf, "h.check") == 0)), "h-rt-proven-facts"),
        xa_air_opt_st_check((
            (!fn_ltg.is_none()) &&
            ((xa_air_opt_st_count_op(fn_ltg, "l.and") == 0) && (xa_air_fn_blocks(fn_ltg).len() == 1))
        ), "l-tag-valbits-and7"),
        xa_air_opt_st_check(((!fn_lff.is_none()) && (xa_air_opt_st_count_op(fn_lff, "l.load") == 0)), "l-f64-box-fwd"),
        xa_air_opt_st_check(((!fn_lfb.is_none()) && (xa_air_opt_st_count_op(fn_lfb, "l.load") == 1)), "l-f64-box-barrier"),
        xa_air_opt_st_check((
            (!fn_lss.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_lss, "l.sar") == 1) &&
                (xa_air_opt_st_count_op(fn_lss, "l.shl") == 1)
            )
        ), "l-sar-shl-61"),
        xa_air_opt_st_check((
            (!fn_lsd.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_lsd, "l.sdiv") == 0) &&
                (
                    (xa_air_opt_st_count_op(fn_lsd, "l.srem") == 0) &&
                    (
                        (xa_air_opt_st_count_op(fn_lsd, "l.mulh") == 3) &&
                        (xa_air_opt_st_count_op(fn_lsd, "l.and") == 0)
                    )
                )
            )
        ), "l-sdivrem-sr-tag0"),
        xa_air_opt_st_check((
            (!fn_las.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_las, "l.add") == 3) &&
                (xa_air_opt_st_count_op(fn_las, "l.sub") == 1)
            )
        ), "l-add-sub-reassoc"),
        xa_air_opt_st_check((
            (!fn_ltc.is_none()) &&
            (
                (xa_air_opt_st_count_op(fn_ltc, "l.val.bits") == 1) &&
                (xa_air_opt_st_count_op(fn_ltc, "l.and") == 1)
            )
        ), "l-tag-cse-at-join"),
        xa_air_opt_st_check((if al_truthy(&(fn_gvh)) { (xa_air_opt_st_count_op(fn_gvh, "h.car") == 1) } else { None }), "h-gvn-diamond"),
        xa_air_opt_st_check(if al_truthy(&(fn_gvf)) {
            ((xa_air_opt_st_count_op(fn_gvf, "h.is") == 1) && (xa_air_opt_st_count_op(fn_gvf, "h.eq") == 1))
        } else {
            None
        }, "h-gvn-false-edge"),
        xa_air_opt_st_check(if al_truthy(&(fn_gvg)) {
            (
                (xa_air_opt_st_count_op(fn_gvg, "l.ult") == 1) &&
                xa_air_fn_blkidx(fn_gvg).get("wrong").is_none()
            )
        } else {
            None
        }, "l-gvn-both-bounds-edges"),
        xa_air_opt_st_check((if al_truthy(&(fn_gvs)) { (xa_air_opt_st_count_op(fn_gvs, "l.load") == 2) } else { None }), "l-gvn-mutable-load"),
        xa_air_opt_st_check((if al_truthy(&(fn_gva)) { (xa_air_opt_st_count_op(fn_gva, "l.val.bits") == 2) } else { None }), "l-gvn-safepoint-arm"),
        xa_air_opt_st_check((if al_truthy(&(fn_gvi)) { (xa_air_opt_st_count_op(fn_gvi, "l.load.imm") == 1) } else { None }), "l-gvn-immutable-load"),
        xa_air_opt_st_check(if al_truthy(&(fn_jtj)) {
            (
                (xa_air_opt_st_jump_target(fn_jtj, "notp") == "empty") &&
                (xa_air_opt_st_count_op(fn_jtj, "h.null?") == 1)
            )
        } else {
            None
        }, "h-jt-decided-nil-edge"),
        xa_air_opt_st_check(if al_truthy(&(fn_jtloop)) {
            (xa_air_opt_st_jump_target(fn_jtloop, "body") == "head")
        } else {
            None
        }, "h-jt-unannotated-loop"),
        xa_air_opt_st_check(if al_truthy(&(fn_ccc)) {
            (xa_air_opt_st_count_attr(fn_ccc, "h.car", "k0", "pair") == 1)
        } else {
            None
        }, "h-cdr-non-nil-pair-src"),
        xa_air_opt_st_check(if al_truthy(&(fn_eqf)) {
            (xa_air_opt_st_count_attr(fn_eqf, "h.car", "k0", "pair") == 1)
        } else {
            None
        }, "h-eq-edge-shares-facts"),
        xa_air_opt_st_check((if al_truthy(&(fn_gvv)) { (xa_air_opt_st_count_op(fn_gvv, "l.load") == 1) } else { None }), "l-gvn-val-base-load"),
        xa_air_opt_st_check(if al_truthy(&(fn_jtl)) {
            (xa_air_fn_blkidx(fn_jtl).get("j").is_none() && (xa_air_opt_st_count_op(fn_jtl, "l.eq") == 2))
        } else {
            None
        }, "l-jt-paramless-join"),
        xa_air_opt_st_check((if al_truthy(&(fn_crt)) { (xa_air_opt_st_count_op(fn_crt, "h.cdr") == 1) } else { None }), "h-caret-ssa-names"),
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
        xa_air_opt_st_check(if al_truthy(&(fn_zb)) {
            ((xa_air_opt_st_count_op(fn_zb, "l.zext") == 0) && (xa_air_opt_st_count_op(fn_zb, "l.eq") == 0))
        } else {
            None
        }, "l-zext-b1-cmp"),
        xa_air_opt_st_check(if al_truthy(&(fn_invp)) {
            (xa_list_len(xa_air_blk_params(xa_air_fn_blocks(fn_invp)[1])) == 1)
        } else {
            None
        }, "l-inv-bparam-elim"),
        xa_air_opt_st_check((if al_truthy(&(fn_mch)) { (xa_air_fn_blocks(fn_mch).len() == 1) } else { None }), "l-merge-chain-1blk"),
        xa_air_opt_st_check(if al_truthy(&(fn_mcs)) {
            (!xa_air_fn_blkidx(fn_mcs).get("cold_dst").is_none())
        } else {
            None
        }, "l-merge-cold-kept"),
        xa_air_opt_st_check(if al_truthy(&(lenof_ld)) {
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(lenof_ld), vec!["len-of", "x"])
        } else {
            None
        }, "l-sc-lenof-renamed"),
        xa_air_opt_st_check(xa_air_opt_st_long_chain_p(), "l-sc-chain68"),
        xa_air_opt_st_check(xa_air_opt_st_w8_opt_p(), "w8-h-jt-pre-nan-l-fuse-dia"),
        xa_air_opt_st_check(xa_air_opt_st_w8_fd_gates_p(), "w8-l-fuse-dia-safety-gates"),
        xa_air_opt_st_check((!head(e2e_hv).is_none()), "e2e-h-verify"),
        xa_air_opt_st_check((!head(e2e_lv).is_none()), "e2e-l-verify"),
        xa_air_opt_st_check((
            (!head(eff_v).is_none()) &&
            ((!fn_eff_unpriv.is_none()) && (xa_air_fn_effects(fn_eff_unpriv) == 127))
        ), "l-unpriv-callrt-no-eff-forge"),
        xa_air_opt_st_check({
            let er = xa_air_opt_blks_rpo_opt(vec![], None, None);
            (head(er).is_none() && (xa_air_opt_rn_count(tail(er)) == 0))
        }, "rpo-empty-blocks"),
        xa_air_opt_st_check(xa_air_opt_st_hcase_kept_p(), "h-l-hcase-targets-kept")
    ];
    let fails = xa_air_opt_st_collect_fails(checks, None);
    if fails.is_none() {
        vec![true, "xa-air-opt-selftest", xa_list_len(checks)]
    } else {
        vec![None, "xa-air-opt-selftest", fails]
    }
}

/// Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean.
// local
fn xa_air_opt_st_hcase_kept_p() -> Val {
    let src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))";
    let pr = xa_air_parse_str(src);
    let ho = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_h_mod(tail(pr)) });
    let hv = (if al_truthy(&(xa_air_err_p(ho))) { vec![None, None] } else { xa_air_verify_mod(tail(ho)) });
    let hfn = (if al_truthy(&(xa_air_err_p(ho))) { None } else { xa_air_opt_st_find_fn(tail(ho), "f") });
    let lo = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_l_mod(tail(pr)) });
    let lv = (if al_truthy(&(xa_air_err_p(lo))) { vec![None, None] } else { xa_air_verify_mod(tail(lo)) });
    let lfn = (if al_truthy(&(xa_air_err_p(lo))) { None } else { xa_air_opt_st_find_fn(tail(lo), "f") });
    (
        (!head(hv).is_none()) &&
        (
            (!hfn.is_none()) &&
            (
                (xa_air_fn_blocks(hfn).len() == 3) &&
                ((!head(lv).is_none()) && ((!lfn.is_none()) && (xa_air_fn_blocks(lfn).len() == 3)))
            )
        )
    )
}

/// Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
/// comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
pub fn xa_air_opt_st_w8_opt_p() -> Val {
    let hsrc = concat("(air-module w8_h\n", "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n", "      (= (c1 b1) (h.lt i0 n))\n", "      (br c1 and_2 els_1))\n", "    (block and_2 ()\n", "      (= (v2 val) (h.str.byte s i0))\n", "      (= (v3 val) (h.const (i 59)))\n", "      (= (c4 b1) (h.num.eq v2 v3))\n", "      (br c4 thn_0 els_1))\n", "    (block thn_0 ()\n", "      (= (v5 val) (h.const (i 1)))\n", "      (= (r5 val) (h.fx.add i0 v5))\n", "      (jump ifj_3 r5))\n", "    (block els_1 ()\n", "      (jump ifj_3 i0))\n", "    (block ifj_3 ((mr val))\n", "      (= (c7 b1) (h.ge mr n))\n", "      (br c7 thn_4 els_5))\n", "    (block thn_4 ()\n", "      (= (z val) (h.const (i 0)))\n", "      (ret z))\n", "    (block els_5 ()\n", "      (= (v9 val) (h.str.byte s mr))\n", "      (ret v9)))\n", "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n", "      (br flag e1 p3))\n", "    (block p3 () (jump b2 y))\n", "    (block e1 ()\n", "      (= (c0 b1) (h.lt x n))\n", "      (br c0 p1 p2))\n", "    (block p1 () (jump b x))\n", "    (block p2 () (jump b y))\n", "    (block b ((mr val))\n", "      (= (cb b1) (h.ge mr n))\n", "      (br cb (b2 mr) s))\n", "    (block s () (ret mr))\n", "    (block b2 ((k val))\n", "      (= (c2 b1) (h.lt k n))\n", "      (br c2 t2 (o2 k)))\n", "    (block t2 () (ret x))\n", "    (block o2 ((r val)) (ret r)))\n", "  (func nan_safe ((a val) (b val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((a val) (b val))\n", "      (= (c1 b1) (h.lt a b))\n", "      (br c1 t1 f1))\n", "    (block t1 ()\n", "      (= (r1 val) (h.const (i 1)))\n", "      (ret r1))\n", "    (block f1 ()\n", "      (= (c2 b1) (h.ge a b))\n", "      (br c2 t2 f2))\n", "    (block t2 ()\n", "      (= (r2 val) (h.const (i 2)))\n", "      (ret r2))\n", "    (block f2 ()\n", "      (= (r3 val) (h.const (i 3)))\n", "      (ret r3))))");
    let hp = xa_air_parse_str(hsrc);
    let ho = (if al_truthy(&(xa_air_err_p(hp))) { hp } else { xa_air_opt_h_mod_opts(tail(hp), true) });
    let hv = (if al_truthy(&(xa_air_err_p(ho))) { vec![None, None] } else { xa_air_verify_mod(tail(ho)) });
    let f_pre = (if al_truthy(&(xa_air_err_p(ho))) { None } else { xa_air_opt_st_find_fn(tail(ho), "jt_pre") });
    let f_nan = if al_truthy(&(xa_air_err_p(ho))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(ho), "nan_safe")
    };
    let lsrc = concat("(air-module w8_l\n", "  (func fuse_dia ((x val) (k i64)) -> (val)\n", "    (attrs (effects read))\n", "    (block entry ((x val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (l.load (type val) x (i 19)))\n", "      (jump j1 a1))\n", "    (block c1b () (attrs cold)\n", "      (= (b1 val) (l.load (type val) x (i 11)))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (a2 val) (l.load (type val) x (i 27)))\n", "      (jump j2 a2))\n", "    (block c2b () (attrs cold)\n", "      (= (b2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 b2))\n", "    (block j2 ((p2 val))\n", "      (ret p1))))");
    let lp = xa_air_parse_str(lsrc);
    let lo = (if al_truthy(&(xa_air_err_p(lp))) { lp } else { xa_air_opt_l_mod(tail(lp)) });
    let lv = (if al_truthy(&(xa_air_err_p(lo))) { vec![None, None] } else { xa_air_verify_mod(tail(lo)) });
    let f_fd = if al_truthy(&(xa_air_err_p(lo))) {
        None
    } else {
        xa_air_opt_st_find_fn(tail(lo), "fuse_dia")
    };
    (
        (!hv.is_none()) &&
        (
            (!head(hv).is_none()) &&
            (
                (!f_pre.is_none()) &&
                (
                    xa_air_fn_blkidx(f_pre).get("els_1").is_none() &&
                    (
                        (xa_list_len(xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f_pre), xa_air_fn_blkidx(f_pre).get("els_5")))) == 2) &&
                        (
                            (!f_nan.is_none()) &&
                            (
                                (xa_air_opt_st_count_op(f_nan, "h.lt") == 1) &&
                                (
                                    (xa_air_opt_st_count_op(f_nan, "h.ge") == 1) &&
                                    (
                                        (!lv.is_none()) &&
                                        (
                                            (!head(lv).is_none()) &&
                                            (
                                                (!f_fd.is_none()) &&
                                                (xa_air_fn_blkidx(f_fd).get("j1").is_none() && (xa_air_opt_st_count_op(f_fd, "l.eq") == 1))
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
}

/// Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
/// non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
/// reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
/// alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
pub fn xa_air_opt_st_w8_fd_gates_p() -> Val {
    let src = concat("(air-module w8_fd_gates\n", "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (h.arena.enter)\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (v1 val) (l.load (type val) p1 (i 7)))\n", "      (= (r1 val) (h.arena.exit v1))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (v2 val) (l.load (type val) p1 (i 15)))\n", "      (= (r2 val) (h.arena.exit k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 ptr) (l.addr x))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 ptr) (l.addr y))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 ptr))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (v1 val) (l.load (type val) p1 (i 8)))\n", "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (v2 val) (l.load (type val) p1 (i 8)))\n", "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (idx val (fix)) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n", "      (l.store (type i64) p0 (i 8) (i 2))\n", "      (l.store (type val) p0 (i 16) x)\n", "      (l.store (type val) p0 (i 24) x)\n", "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n", "      (l.store (type i64) p0b (i 8) (i 2))\n", "      (l.store (type val) p0b (i 16) x)\n", "      (l.store (type val) p0b (i 24) idx)\n", "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val (unique)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p0 (i 8) x)\n", "      (l.store (type val) p0 (i 16) y)\n", "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p0b (i 8) y)\n", "      (l.store (type val) p0b (i 16) x)\n", "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val (young)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p1)))\n", "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (l.load (type val) x (i 19)))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 val) (l.load (type val) y (i 11)))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (h.refine p1 (tag 0)))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2))))");
    let pr = xa_air_parse_str(src);
    let pv = (if al_truthy(&(xa_air_err_p(pr))) { vec![None, None] } else { xa_air_verify_mod(tail(pr)) });
    let lo = (if al_truthy(&(xa_air_err_p(pr))) { pr } else { xa_air_opt_l_mod(tail(pr)) });
    let lv = (if al_truthy(&(xa_air_err_p(lo))) { vec![None, None] } else { xa_air_verify_mod(tail(lo)) });
    let names = vec!["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"];
    if (!head(pv).is_none()) {
        if (!al_truthy(&(xa_air_err_p(lo)))) {
            (if (!head(lv).is_none()) { xa_air_opt_st_w8_fd_joins_kept_p(tail(lo), names) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran.
pub fn xa_air_opt_st_w8_fd_joins_kept_p(m: Val, names: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = xa_air_opt_st_find_fn(m, head(names));
        if (fn_.is_none() || xa_air_fn_blkidx(fn_).get("j1").is_none()) {
            None
        } else {
            xa_air_opt_st_w8_fd_joins_kept_p(m, tail(names))
        }
    }
}

/// Filters a list of self-test check outcomes to collect only non-nil failure names.
pub fn xa_air_opt_st_collect_fails(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_st_collect_fails(tail(xs), (if head(xs).is_none() { acc } else { cons(head(xs), acc) }))
    }
}

