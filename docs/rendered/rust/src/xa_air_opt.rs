// [Alien pure view (rust) | 241 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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

/// Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
/// plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
pub fn xa_air_opt_lca_walk(l1: Val, d1: i64, l2: Val, d2: i64, k1s: XaAirOptStrList, k2s: XaAirOptStrList, steps: i64) -> Vec<Val> {
    if al_eq(l1, l2) {
        vec![true, l1, d1, k1s, k2s]
    } else if (steps >= 512) {
        vec![None, None, 0, None, None]
    } else if (d1 > d2) {
        xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2, d2, cons(l1[0], k1s), k2s, al_wrap((steps + 1)))
    } else if (d2 > d1) {
        xa_air_opt_lca_walk(l1, d1, l2[2], al_wrap((d2 - 1)), k1s, cons(l2[0], k2s), al_wrap((steps + 1)))
    } else {
        xa_air_opt_lca_walk(l1[2], al_wrap((d1 - 1)), l2[2], al_wrap((d2 - 1)), cons(l1[0], k1s), cons(l2[0], k2s), al_wrap((steps + 1)))
    }
}

/// Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins.
// local
fn xa_air_opt_lca_mem_p(k: String, xs: Val) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == k) {
        true
    } else {
        xa_air_opt_lca_mem_p(k, tail(xs))
    }
}

/// Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold.
// local
// !unique: acc: !map, -> !map
fn xa_air_opt_lca_to_set(xs: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if xs.is_none() {
        acc
    } else {
        xa_air_opt_lca_to_set(tail(xs), map_put(acc, head(xs), true))
    }
}

/// Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup.
// local
fn xa_air_opt_lca_k2(k2s: Val) -> Val {
    let t1 = (if pairp(k2s) { tail(k2s) } else { None });
    let t2 = (if pairp(t1) { tail(t1) } else { None });
    let t3 = (if pairp(t2) { tail(t2) } else { None });
    let t4 = (if pairp(t3) { tail(t3) } else { None });
    if t4.is_none() {
        k2s
    } else {
        xa_air_opt_lca_to_set(k2s, HashMap::new())
    }
}

/// Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`.
// local
fn xa_air_opt_lca_has_p(k: String, k2: Val) -> bool {
    if mapp(k2) {
        k2.contains_key(k)
    } else {
        xa_air_opt_lca_mem_p(k, k2)
    }
}

/// Intersects only the delta keys modified since the LCA of two persistent fact-maps.
// !unique: seen: !map
pub fn xa_air_opt_fmap_inter_delta(k1s: XaAirOptStrList, k2: Val, seen: HashMap<Val, Val>, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if k1s.is_none() {
        acc
    } else {
        let vn = head(k1s);
        if ((!(al_truthy(&(xa_air_opt_lca_has_p(vn, k2))))) || seen.contains_key(vn)) {
            xa_air_opt_fmap_inter_delta(tail(k1s), k2, seen, m1, m2, acc)
        } else {
            let fl1 = m1.get(vn);
            let fl2 = m2.get(vn);
            if (fl1.is_none() || fl2.is_none()) {
                xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, true), m1, m2, acc)
            } else {
                let common = xa_air_opt_facts_inter_loop(fl1, fl2, None);
                let cur = xa_air_opt_fmap_get(acc, vn);
                if (common.is_none() || (common == cur)) {
                    xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, true), m1, m2, acc)
                } else {
                    xa_air_opt_fmap_inter_delta(tail(k1s), k2, map_put(seen, vn, true), m1, m2, xa_air_opt_fmap_put(acc, vn, common))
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
                let lca = xa_air_opt_lca_walk(fm1[1], d1, fm2[1], d2, None, None, 0);
                if al_truthy(&(nth(0, lca))) {
                    let blog = nth(1, lca);
                    let bd = nth(2, lca);
                    let k1s = nth(3, lca);
                    let k2s = nth(4, lca);
                    if (k1s.is_none() && al_eq(blog, fm1[1])) {
                        fm1
                    } else if (k2s.is_none() && al_eq(blog, fm2[1])) {
                        fm2
                    } else if (k1s.is_none() || k2s.is_none()) {
                        if blog.is_none() {
                            xa_air_opt_fmap_empty()
                        } else {
                            vec![blog[1], blog, bd]
                        }
                    } else if tail(k1s).is_none() {
                        let k = head(k1s);
                        let base = (if blog.is_none() { xa_air_opt_fmap_empty() } else { vec![blog[1], blog, bd] });
                        if al_truthy(&(xa_air_opt_lca_mem_p(k, k2s))) {
                            let fl1 = m1.get(k);
                            let fl2 = m2.get(k);
                            if (fl1.is_none() || fl2.is_none()) {
                                base
                            } else {
                                let common = xa_air_opt_facts_inter_loop(fl1, fl2, None);
                                if (common.is_none() || (common == xa_air_opt_fmap_get(base, k))) {
                                    base
                                } else {
                                    xa_air_opt_fmap_put(base, k, common)
                                }
                            }
                        } else {
                            base
                        }
                    } else {
                        xa_air_opt_fmap_inter_delta(k1s, xa_air_opt_lca_k2(k2s), HashMap::new(), m1, m2, (if blog.is_none() { xa_air_opt_fmap_empty() } else { vec![blog[1], blog, bd] }))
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
// !unique: seen: !map
pub fn xa_air_opt_pmap_inter_delta(k1s: XaAirOptStrList, k2: Val, seen: HashMap<Val, Val>, m1: HashMap<Val, Val>, m2: HashMap<Val, Val>, acc: Vec<Val>) -> Vec<Val> {
    if k1s.is_none() {
        acc
    } else {
        let k = head(k1s);
        if ((!(al_truthy(&(xa_air_opt_lca_has_p(k, k2))))) || seen.contains_key(k)) {
            xa_air_opt_pmap_inter_delta(tail(k1s), k2, seen, m1, m2, acc)
        } else {
            let h1 = xa_sb_get(k, m1);
            let h2 = xa_sb_get(k, m2);
            if ((!h1.is_none()) && (!h2.is_none()) && (tail(h1) == tail(h2))) {
                xa_air_opt_pmap_inter_delta(tail(k1s), k2, map_put(seen, k, true), m1, m2, xa_air_opt_pmap_put(acc, k, tail(h1)))
            } else {
                xa_air_opt_pmap_inter_delta(tail(k1s), k2, map_put(seen, k, true), m1, m2, acc)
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
                let lca = xa_air_opt_lca_walk(pm1[1], d1, pm2[1], d2, None, None, 0);
                if al_truthy(&(nth(0, lca))) {
                    let blog = nth(1, lca);
                    let bd = nth(2, lca);
                    let k1s = nth(3, lca);
                    let k2s = nth(4, lca);
                    if (k1s.is_none() && al_eq(blog, pm1[1])) {
                        pm1
                    } else if (k2s.is_none() && al_eq(blog, pm2[1])) {
                        pm2
                    } else if (k1s.is_none() || k2s.is_none()) {
                        if blog.is_none() {
                            xa_air_opt_pmap_empty()
                        } else {
                            vec![blog[1], blog, bd]
                        }
                    } else if tail(k1s).is_none() {
                        let k = head(k1s);
                        let base = (if blog.is_none() { xa_air_opt_pmap_empty() } else { vec![blog[1], blog, bd] });
                        if al_truthy(&(xa_air_opt_lca_mem_p(k, k2s))) {
                            let v1 = m1.get(k);
                            if (v1 == m2.get(k)) {
                                xa_air_opt_pmap_add(base, k, v1)
                            } else {
                                base
                            }
                        } else {
                            base
                        }
                    } else {
                        xa_air_opt_pmap_inter_delta(k1s, xa_air_opt_lca_k2(k2s), HashMap::new(), m1, m2, (if blog.is_none() { xa_air_opt_pmap_empty() } else { vec![blog[1], blog, bd] }))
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
        let args = xa_air_inst_args(ins);
        let facts = xa_air_inst_facts(ins);
        let nargs = xa_air_opt_subst_ops_if_changed(args, args, subst);
        let nfacts = if (pairp(facts) && al_truthy(&(xa_air_opt_subst_facts_need_p(facts, subst)))) {
            xa_air_opt_subst_facts(facts, subst, None)
        } else {
            facts
        };
        if (al_eq(nargs, args) && al_eq(nfacts, facts)) {
            ins
        } else {
            let op = xa_air_inst_op(ins);
            let kept_args = if ((!(al_eq(args, nargs))) &&
                    pairp(nargs) &&
                    ((op == "h.refine") || al_eq(op, sym("h.refine"))) &&
                    (!(al_eq(xa_air_v_op_tag(head(nargs)), sym("var"))))) {
                cons(head(args), tail(nargs))
            } else {
                nargs
            };
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                op,
                kept_args,
                nfacts,
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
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
pub fn xa_air_opt_subst_insts_if_changed(insts: Vec<Val>, i: i64, n: i64, subst: Val) -> Val {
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

/// True when some block parameter carries a `len-of` fact naming a substituted value.
pub fn xa_air_opt_subst_params_need_p(ps: Val, subst: Val) -> Val {
    if ps.is_none() {
        None
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        pairp(tail(tail(head(ps)))) &&
        al_truthy(&(xa_air_opt_subst_facts_need_p(nth(2, head(ps)), subst)))) {
        true
    } else {
        xa_air_opt_subst_params_need_p(tail(ps), subst)
    }
}

/// Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
/// eliminated or renamed referent never leaves a dangling parameter fact.
pub fn xa_air_opt_subst_params(ps: Val, subst: Val) -> Val {
    if (!(al_truthy(&(xa_air_opt_subst_params_need_p(ps, subst))))) {
        ps
    } else {
        xa_air_opt_subst_params_loop(ps, subst, None)
    }
}

/// Tail-recursive list loop backing xa-air-opt-subst-params.
pub fn xa_air_opt_subst_params_loop(ps: Val, subst: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_air_opt_subst_params_loop(tail(ps), subst, cons(
            if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
                vec![nth(0, p), nth(1, p), xa_air_opt_subst_facts(nth(2, p), subst, None)]
            } else {
                p
            },
            acc
        ))
    }
}

/// Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
/// fact in a block vector.
pub fn xa_air_opt_apply_subst_blks(blocks: Val, b: Val, nb: Val, subst: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let ninsts = xa_air_opt_subst_insts_if_changed(insts, 0, insts.len(), subst);
        let nterm = xa_air_opt_subst_term(term, subst);
        let params = xa_air_blk_params(blk);
        let nparams = xa_air_opt_subst_params(params, subst);
        let nblk = if (al_eq(ninsts, insts) && al_eq(nterm, term) && al_eq(nparams, params)) {
            blk
        } else {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nparams,
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            )
        };
        xa_air_opt_apply_subst_blks(blocks, al_wrap((b + 1)), nb, subst, cons(nblk, acc))
    }
}

/// Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`.
// !unique: dst: !map, -> !map
pub fn xa_air_copy_to_umap(ks: Val, src: Val, dst: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        dst
    } else {
        xa_air_copy_to_umap(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))
    }
}

/// Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
/// renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
// local
// !unique: valtbl: !map, blkidx: !map
fn xa_air_opt_rebuild_u(blocks: Vec<Val>, b: i64, nb: i64, full_p: Val, blk_acc: Val, bparams: Val, cur_b: i64, insts: Val, i: i64, ni: i64, dsts: Val, iop: Val, ifacts: Val, valtbl: HashMap<Val, Val>, valord_rev: Val, vid: i64, blkidx: HashMap<Val, Val>) -> Val {
    if pairp(dsts) {
        let d = head(dsts);
        xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, i, ni, tail(dsts), iop, ifacts, map_put(valtbl, head(d), vec![vid, head(tail(d)), ifacts, cur_b, al_wrap((i - 1)), iop]), cons(head(d), valord_rev), al_wrap((vid + 1)), blkidx)
    } else if pairp(bparams) {
        let p = head(bparams);
        xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, tail(bparams), cur_b, insts, i, ni, None, None, None, map_put(valtbl, head(p), vec![vid, head(tail(p)), nth(2, p), cur_b, -1, "param"]), cons(head(p), valord_rev), al_wrap((vid + 1)), blkidx)
    } else if (i < ni) {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        if ds.is_none() {
            xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, None, None, None, valtbl, valord_rev, vid, blkidx)
        } else {
            let op = xa_air_inst_op(ins);
            let facts = xa_air_inst_facts(ins);
            let d0 = head(ds);
            if tail(ds).is_none() {
                xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, None, None, None, map_put(valtbl, head(d0), vec![vid, head(tail(d0)), facts, cur_b, i, op]), cons(head(d0), valord_rev), al_wrap((vid + 1)), blkidx)
            } else {
                xa_air_opt_rebuild_u(blocks, b, nb, full_p, blk_acc, None, cur_b, insts, al_wrap((i + 1)), ni, ds, op, facts, valtbl, valord_rev, vid, blkidx)
            }
        }
    } else if (b >= nb) {
        if al_truthy(&(full_p)) {
            vec![xa_air_list_to_vec(reverse(blk_acc)), valtbl, reverse(valord_rev), blkidx]
        } else {
            vec![valtbl, reverse(valord_rev)]
        }
    } else {
        let blk0 = al_vec_ref(blocks, b);
        let bid = xa_air_blk_id(blk0);
        if ((!al_truthy(&(full_p))) && (!(bid == b))) {
            None
        } else {
            let bname = xa_air_blk_name(blk0);
            let bps = xa_air_blk_params(blk0);
            let is = xa_air_blk_insts(blk0);
            let nblk = if ((!al_truthy(&(full_p))) || (bid == b)) {
                blk0
            } else {
                xa_air_mk_blk(b, bname, bps, is, xa_air_blk_term(blk0), xa_air_blk_attrs(blk0))
            };
            xa_air_opt_rebuild_u(blocks, al_wrap((b + 1)), nb, full_p, (if al_truthy(&(full_p)) { cons(nblk, blk_acc) } else { None }), bps, b, is, 0, is.len(), None, None, None, valtbl, valord_rev, vid, (if al_truthy(&(full_p)) { map_put(blkidx, bname, b) } else { blkidx }))
        }
    }
}

/// Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
pub fn xa_air_opt_rebuild_blks_loop(blocks: Val, b: Val, nb: Val, blk_acc: Val, valtbl: Val, valord_rev: Val, vid: Val, blkidx: Val) -> Val {
    xa_air_opt_rebuild_u(blocks, b, nb, true, blk_acc, None, b, None, 0, 0, None, None, None, if (valtbl.len() == 0) {
        HashMap::new()
    } else {
        xa_air_copy_to_umap(map_keys(valtbl), valtbl, HashMap::new())
    }, valord_rev, vid, if (blkidx.len() == 0) {
        HashMap::new()
    } else {
        xa_air_copy_to_umap(map_keys(blkidx), blkidx, HashMap::new())
    })
}

/// Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
pub fn xa_air_opt_rebuild_fn(fn_: Val, blocks: Val) -> Val {
    let bi = xa_air_opt_rebuild_u(blocks, 0, blocks.len(), true, None, None, 0, None, 0, 0, None, None, None, HashMap::new(), None, 0, HashMap::new());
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
/// `(valtbl valord)`, or nil as soon as a block's id differs from its index.
pub fn xa_air_opt_rebuild_vt_loop(blocks: Val, b: i64, nb: i64, valtbl: Val, valord_rev: Val, vid: i64) -> Val {
    xa_air_opt_rebuild_u(blocks, b, nb, None, None, None, b, None, 0, 0, None, None, None, if (valtbl.len() == 0) {
        HashMap::new()
    } else {
        xa_air_copy_to_umap(map_keys(valtbl), valtbl, HashMap::new())
    }, valord_rev, vid, HashMap::new())
}

/// xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
/// valtbl and valord, falling back to the full rebuild when a block id does not match its position.
pub fn xa_air_opt_rebuild_fn_bi(fn_: Val, blocks: Val, blkidx: Val) -> Val {
    let vr = xa_air_opt_rebuild_u(blocks, 0, blocks.len(), None, None, None, 0, None, 0, 0, None, None, None, HashMap::new(), None, 0, HashMap::new());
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
pub fn xa_air_opt_rpo_has_hcase_p(rpo: Val, blocks: Vec<Val>) -> bool {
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

/// True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
/// lane value (the third argument) and stores it raw.
pub fn xa_air_opt_fset_rt_p(rtn: Val) -> Val {
    (
        (rtn == "rt_fbip_f64_vec_set") ||
        (
            (rtn == "rt_b_f64_vec_set") ||
            (
                (rtn == "rt_fbip_f32_vec_set") ||
                ((rtn == "rt_b_f32_vec_set") || ((rtn == "rt_ffi_write_f64") || (rtn == "rt_ffi_write_f32")))
            )
        )
    )
}

/// The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
/// terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
/// loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
/// `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
/// outside terminator edges) or a `handler` block gets `ok` unchanged.
pub fn xa_air_opt_edge_fed_params(blocks: Val, nb: Val, bps: Val, ok: Val) -> Val {
    if ((nb <= 1) ||
        al_truthy(&(xa_air_opt_efp_bail_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb)))) {
        ok
    } else {
        let rpo = xa_air_opt_rpo_dense(blocks, xa_air_opt_efp_bidx(blocks, 0, nb, HashMap::new()), None, None);
        let cs = xa_air_opt_efp_cands(rpo, blocks, ok, HashMap::new());
        if (cs.len() == 0) {
            ok
        } else {
            let inc = xa_air_opt_efp_incoming(rpo, blocks, bps, HashMap::new());
            xa_air_opt_efp_merge(map_keys(cs), xa_air_opt_efp_fix(map_keys(cs), cs, inc, ok, None), ok)
        }
    }
}

/// Block-name to index map over `blocks` from `b` to `nb`.
// local
fn xa_air_opt_efp_bidx(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_efp_bidx(blocks, al_wrap((b + 1)), nb, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, b)), b))
    }
}

/// True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`.
// local
fn xa_air_opt_efp_bail_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let ins = xa_air_blk_insts(al_vec_ref(blocks, b));
        al_or(xa_air_opt_insts_has_hcase_p(ins, 0, ins.len()), || xa_air_opt_efp_catch_p(ins, 0))
    })) {
        true
    } else {
        xa_air_opt_efp_bail_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// True when an instruction of `ins` from `i` is an `h.catch.enter`.
// local
fn xa_air_opt_efp_catch_p(ins: Val, i: Val) -> Val {
    if (i >= ins.len()) {
        None
    } else if ((xa_air_inst_op(al_vec_ref(ins, i))).to_string() == "h.catch.enter") {
        true
    } else {
        xa_air_opt_efp_catch_p(ins, al_wrap((i + 1)))
    }
}

/// The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set.
// local
fn xa_air_opt_efp_cands(rpo: Val, blocks: Val, ok: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else if (head(rpo) == 0) {
        xa_air_opt_efp_cands(tail(rpo), blocks, ok, acc)
    } else {
        xa_air_opt_efp_cands(tail(rpo), blocks, ok, xa_air_opt_efp_cand_ps(xa_air_blk_params(al_vec_ref(blocks, head(rpo))), ok, acc))
    }
}

/// xa-air-opt-efp-cands over one parameter list.
// local
fn xa_air_opt_efp_cand_ps(ps: Val, ok: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (((nth(1, head(ps))).to_string() == "val") && (!(ok.contains_key(nth(0, head(ps)))))) {
        xa_air_opt_efp_cand_ps(tail(ps), ok, map_put(acc, nth(0, head(ps)), true))
    } else {
        xa_air_opt_efp_cand_ps(tail(ps), ok, acc)
    }
}

/// Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters).
// local
fn xa_air_opt_efp_incoming(rpo: Val, blocks: Val, bps: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, head(rpo)));
        xa_air_opt_efp_incoming(tail(rpo), blocks, bps, (if term.is_none() { acc } else { xa_air_opt_efp_ops(xa_air_term_args(term), bps, acc) }))
    }
}

/// Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`.
// local
fn xa_air_opt_efp_ops(ops: Val, bps: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let o = head(ops);
        if (pairp(o) && al_eq(head(o), sym("blk-ref"))) {
            xa_air_opt_efp_ops(tail(ops), bps, xa_air_opt_efp_edge(nth(2, o), bps.get(nth(1, o)), acc))
        } else if (pairp(o) && al_eq(head(o), sym("sw-arm"))) {
            xa_air_opt_efp_ops(cons(nth(2, o), tail(ops)), bps, acc)
        } else {
            xa_air_opt_efp_ops(tail(ops), bps, acc)
        }
    }
}

/// Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
/// argument gets a nil operand, which no name matches.
// local
fn xa_air_opt_efp_edge(args: Val, ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else {
        let p = nth(0, head(ps));
        xa_air_opt_efp_edge((if pairp(args) { tail(args) } else { None }), tail(ps), map_put(acc, p, cons((if pairp(args) { head(args) } else { None }), acc.get(p))))
    }
}

/// True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`.
// local
fn xa_air_opt_efp_all_p(ops: Val, cs: Val, ok: Val) -> Val {
    if ops.is_none() {
        true
    } else if (pairp(head(ops)) &&
        al_eq(head(head(ops)), sym("var")) &&
        (ok.contains_key(nth(1, head(ops))) || cs.contains_key(nth(1, head(ops))))) {
        xa_air_opt_efp_all_p(tail(ops), cs, ok)
    } else {
        None
    }
}

/// Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
/// `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
// local
fn xa_air_opt_efp_fix(ks: Val, cs: Val, inc: Val, ok: Val, chg: Val) -> Val {
    if ks.is_none() {
        if al_truthy(&(chg)) {
            xa_air_opt_efp_fix(map_keys(cs), cs, inc, ok, None)
        } else {
            cs
        }
    } else if al_truthy(&({
        let ops = inc.get(head(ks));
        (if pairp(ops) { xa_air_opt_efp_all_p(ops, cs, ok) } else { None })
    })) {
        xa_air_opt_efp_fix(tail(ks), cs, inc, ok, chg)
    } else {
        xa_air_opt_efp_fix(tail(ks), map_del(cs, head(ks)), inc, ok, true)
    }
}

/// `ok` plus the names of `ks` that the final candidate set `cs` holds.
// local
fn xa_air_opt_efp_merge(ks: Val, cs: Val, ok: Val) -> Val {
    if ks.is_none() {
        ok
    } else if cs.contains_key(head(ks)) {
        xa_air_opt_efp_merge(tail(ks), cs, map_put(ok, head(ks), true))
    } else {
        xa_air_opt_efp_merge(tail(ks), cs, ok)
    }
}

/// Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
pub fn xa_air_opt_has_handler_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) {
        true
    } else {
        xa_air_opt_has_handler_p(blocks, al_wrap((b + 1)), nb)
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
// !unique: m: !map, -> !map
pub fn xa_air_opt_build_rpo_num(rpo: Val, idx: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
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
pub fn xa_air_opt_rpo_dense(blocks: Val, blkidx: Val, scan_insts_p: Val, succs: Val) -> Val {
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

/// Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
// !unique: preds_m: !map
pub fn xa_air_opt_pri_loop(blocks: Val, b: i64, blkidx: Val, has_hnd: Val, succ_acc: Val, preds_m: HashMap<Val, Val>) -> Val {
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
        let alledges = if al_truthy(&(has_hnd)) {
            {
                let insts = xa_air_blk_insts(blk);
                let cres = xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, None);
                if cres.is_none() {
                    tedges
                } else {
                    xa_append_fast(tedges, head(cres))
                }
            }
        } else {
            tedges
        };
        let succs = xa_air_v_edges_to_succs(alledges, None);
        xa_air_opt_pri_loop(blocks, al_wrap((b - 1)), blkidx, has_hnd, cons(succs, succ_acc), xa_air_opt_add_preds_u(b, succs, preds_m))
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
        let has_hnd = xa_air_opt_has_handler_p(blocks, 0, nb);
        let sp = xa_air_opt_pri_loop(blocks, al_wrap((nb - 1)), blkidx, has_hnd, None, HashMap::new());
        let preds_m = tail(sp);
        let rpo = xa_air_opt_rpo_dense(blocks, blkidx, has_hnd, head(sp));
        let idom = xa_air_opt_idom_dense(rpo, preds_m, nb, xa_air_opt_rpo_rank(rpo, nb));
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
        let bname = xa_air_blk_name(blk0);
        let nblk = if (b == next_id) {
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
pub fn xa_air_opt_inst_eff_with_info(inst: Val, info: Vec<Val>) -> i64 {
    let attrs = xa_air_inst_attrs(inst);
    let op_eff = xa_air_v_op_eff(info);
    if attrs.is_none() {
        op_eff
    } else {
        (op_eff | tail(xa_air_v_attr_eff_mask(attrs, 0, None)))
    }
}

/// Computes base and explicit effects; unknown opcodes conservatively have every effect.
pub fn xa_air_opt_inst_eff_mask(inst: Val) -> i64 {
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
pub fn xa_air_opt_dce_droppable_p(inst: Val, uses_m: XaAirOptUseMap) -> bool {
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
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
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

/// Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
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

/// Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
/// `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
/// dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
pub fn xa_air_opt_h_note_cond_src(cond_m: Val, opstr: Val, d0: Val, args: Val) -> Val {
    if (!(stringp(d0) && pairp(args))) {
        cond_m
    } else {
        let n = opstr.len();
        if ((n == 4) &&
            (opstr == "h.eq") &&
            pairp(tail(args)) &&
            (al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) ||
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))) {
            map_put(cond_m, d0, vec![sym("eq"), nth(0, args), nth(1, args)])
        } else if ((n == 10) && (opstr == "l.val.bits") && tail(args).is_none()) {
            map_put(cond_m, d0, vec![sym("bits"), head(args)])
        } else if ((n == 5) && (opstr == "l.and")) {
            let vk = xa_air_opt_l_kgf_var_imm(args);
            let src = (if (pairp(vk) && (tail(vk) == 7)) { cond_m.get(head(vk)) } else { None });
            if (pairp(src) && al_eq(head(src), sym("bits"))) {
                map_put(cond_m, d0, vec![sym("lowtag"), nth(1, src)])
            } else {
                cond_m
            }
        } else {
            cond_m
        }
    }
}

/// `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil.
pub fn xa_air_opt_h_lowtag_test(cond_m: Val, args: Val) -> Val {
    let vk = xa_air_opt_l_kgf_var_imm(args);
    let src = (if pairp(vk) { cond_m.get(head(vk)) } else { None });
    if (pairp(src) && al_eq(head(src), sym("lowtag"))) {
        cons(nth(1, src), tail(vk))
    } else {
        None
    }
}

/// Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
/// paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
pub fn xa_air_opt_h_facts_inst_class(opstr: Val, dsts: Val, args: Val, cond_m: Val) -> Val {
    if (!(pairp(dsts) && pairp(args))) {
        None
    } else if ((opstr == "h.check") && pairp(tail(args))) {
        sym("check")
    } else if ((opstr == "h.is") && pairp(tail(args))) {
        sym("is")
    } else if (opstr == "h.null?") {
        sym("null")
    } else if (((opstr == "l.eq") || (opstr == "l.ne")) && pairp(xa_air_opt_h_lowtag_test(cond_m, args))) {
        sym("lowtag")
    } else {
        None
    }
}

/// `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
/// raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
pub fn xa_air_opt_h_facts_test_spec(class: Val, opstr: Val, args: Val, cond_m: Val) -> Val {
    if al_eq(class, sym("is")) {
        cons(nth(1, args), xa_air_v_op_arg1(nth(0, args)))
    } else if al_eq(class, sym("lowtag")) {
        let lt = xa_air_opt_h_lowtag_test(cond_m, args);
        cons(head(lt), cons(tail(lt), (opstr == "l.eq")))
    } else {
        cons(nth(0, args), None)
    }
}

/// Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
/// either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
pub fn xa_air_opt_h_facts_test_truth(class: Val, xf: Val, kind: Val) -> Val {
    if al_eq(class, sym("is")) {
        if al_truthy(&(xa_air_opt_h_facts_satisfy_p(xf, kind))) {
            true
        } else if al_truthy(&(xa_air_opt_h_facts_disjoint_p(xf, kind))) {
            None
        } else {
            sym("unknown")
        }
    } else if al_eq(class, sym("lowtag")) {
        let tg = xa_air_opt_h_facts_known_tag(xf);
        if (tg < 0) {
            sym("unknown")
        } else if al_truthy(&(tail(kind))) {
            (tg == head(kind))
        } else {
            (!(tg == head(kind)))
        }
    } else if al_truthy(&(xa_air_opt_h_facts_is_nil_p(xf))) {
        true
    } else if al_truthy(&(xa_air_opt_h_facts_non_nil_p(xf))) {
        None
    } else {
        sym("unknown")
    }
}

/// Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
/// unfolded raw low-tag test records nothing.
pub fn xa_air_opt_h_facts_test_source(class: Val, cond_m: Val, d0: Val, x_op: Val, kind: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(x_op), sym("var")))) {
        cond_m
    } else if al_eq(class, sym("is")) {
        map_put(cond_m, d0, vec![sym("is"), kind, xa_air_v_op_arg1(x_op)])
    } else if al_eq(class, sym("null")) {
        map_put(cond_m, d0, vec![sym("null"), xa_air_v_op_arg1(x_op)])
    } else {
        cond_m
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
        let dsts = (if al_truthy(&(first)) { xa_air_inst_dsts(ins) } else { dst_tail });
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
            xa_air_opt_dce_live_sweep(blocks, todo, xa_air_opt_dce_live_ops(xa_air_inst_args(ins), live), edits, b, insts, al_wrap((i - 1)), (if al_truthy(&(changed)) { cons(ins, acc) } else { None }), changed, sym("start"))
        }
    } else {
        let next_edits = if al_truthy(&(changed)) {
            {
                let blk = al_vec_ref(blocks, b);
                map_put(edits, b, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_list_to_vec(acc),
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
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
            let next_insts = xa_air_blk_insts(blk);
            let term = xa_air_blk_term(blk);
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
pub fn xa_air_opt_dce_after_prune(pr: Val, exceptional: Val) -> Val {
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

/// Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil.
pub fn xa_air_opt_l_fmm_pred(args: Val) -> Val {
    let p = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
        xa_air_v_op_arg1(head(args)).to_string()
    } else {
        ""
    };
    if ((p == "olt") || (p == "lt") || (p == "<")) {
        "olt"
    } else if ((p == "ogt") || (p == "gt") || (p == ">")) {
        "ogt"
    } else {
        None
    }
}

/// The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil.
pub fn xa_air_opt_l_fmm_def(insts: Val, i: i64, c: Val) -> Val {
    if (i < 0) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        if (pairp(ds) && (head(head(ds)).to_string() == c.to_string())) {
            if (xa_air_inst_op(ins).to_string() == "l.fcmp") {
                ins
            } else {
                None
            }
        } else {
            xa_air_opt_l_fmm_def(insts, al_wrap((i - 1)), c)
        }
    }
}

/// Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1.
pub fn xa_air_opt_l_fmm_diff(xs: Val, ys: Val, i: i64, k: i64) -> i64 {
    if (xs.is_none() && ys.is_none()) {
        k
    } else if (xs.is_none() || ys.is_none()) {
        -1
    } else if (head(xs) == head(ys)) {
        xa_air_opt_l_fmm_diff(tail(xs), tail(ys), al_wrap((i + 1)), k)
    } else if (k >= 0) {
        -1
    } else {
        xa_air_opt_l_fmm_diff(tail(xs), tail(ys), al_wrap((i + 1)), i)
    }
}

/// `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil.
pub fn xa_air_opt_l_fmm_sel(pred: Val, x: Val, y: Val, tv: Val, fv: Val) -> Val {
    if ((tv == x) && (fv == y)) {
        vec![(if (pred == "olt") { "l.fmin" } else { "l.fmax" }), x, y]
    } else if ((tv == y) && (fv == x)) {
        vec![(if (pred == "olt") { "l.fmax" } else { "l.fmin" }), y, x]
    } else {
        None
    }
}

/// Copy of operand list `xs` with position `k` replaced by `op`.
pub fn xa_air_opt_l_fmm_put(xs: Val, k: i64, op: Val, i: i64, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_fmm_put(tail(xs), k, op, al_wrap((i + 1)), cons((if (i == k) { op } else { head(xs) }), acc))
    }
}

/// `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
/// position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
pub fn xa_air_opt_l_fmm_path(xs: Val, ys: Val) -> Val {
    let k1 = xa_air_opt_l_fmm_diff(xs, ys, 0, -1);
    if (k1 < 0) {
        None
    } else {
        let a = nth(k1, xs);
        let b = nth(k1, ys);
        if (al_eq(xa_air_v_op_tag(a), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(b), sym("blk-ref")) &&
            (xa_air_v_op_arg1(a) == xa_air_v_op_arg1(b))) {
            let k2 = xa_air_opt_l_fmm_diff(xa_air_v_op_arg2(a), xa_air_v_op_arg2(b), 0, -1);
            if (k2 < 0) {
                None
            } else {
                vec![xs, k1, k2]
            }
        } else {
            vec![xs, k1, -1]
        }
    }
}

/// The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`.
pub fn xa_air_opt_l_fmm_at(xs: Val, p: Val) -> Val {
    if (nth(2, p) < 0) {
        nth(nth(1, p), xs)
    } else {
        nth(nth(2, p), xa_air_v_op_arg2(nth(nth(1, p), xs)))
    }
}

/// Operand list `xs` with the operand at path `p` replaced by `op`.
pub fn xa_air_opt_l_fmm_set(xs: Val, p: Val, op: Val) -> Val {
    let k1 = nth(1, p);
    let k2 = nth(2, p);
    if (k2 < 0) {
        xa_air_opt_l_fmm_put(xs, k1, op, 0, None)
    } else {
        let r = nth(k1, xs);
        xa_air_opt_l_fmm_put(xs, k1, vec![
            sym("blk-ref"),
            xa_air_v_op_arg1(r),
            xa_air_opt_l_fmm_put(xa_air_v_op_arg2(r), k2, op, 0, None)
        ], 0, None)
    }
}

/// The empty, parameterless and attribute-free block the argument-free target `r` names, or nil.
pub fn xa_air_opt_l_fmm_arm(r: Val, blocks: Val, blkidx: Val) -> Val {
    let bi = (if xa_air_v_op_arg2(r).is_none() { blkidx.get(xa_air_v_op_arg1(r)) } else { None });
    if bi.is_none() {
        None
    } else {
        let b = al_vec_ref(blocks, bi);
        if (xa_air_blk_params(b).is_none() &&
            (xa_air_blk_insts(b).len() == 0) &&
            xa_air_blk_attrs(b).is_none() &&
            (!xa_air_blk_term(b).is_none())) {
            b
        } else {
            None
        }
    }
}

/// `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
/// comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
pub fn xa_air_opt_l_fmm_shape(r1: Val, r2: Val, term: Val, blocks: Val, blkidx: Val) -> Val {
    if (xa_air_v_op_arg1(r1) == xa_air_v_op_arg1(r2)) {
        let p = xa_air_opt_l_fmm_path(vec![r1], vec![r2]);
        if p.is_none() {
            None
        } else {
            vec!["jump", None, xa_air_term_src(term), vec![r1], vec![r2], p]
        }
    } else {
        let b1 = xa_air_opt_l_fmm_arm(r1, blocks, blkidx);
        let b2 = (if b1.is_none() { None } else { xa_air_opt_l_fmm_arm(r2, blocks, blkidx) });
        let t1 = (if b2.is_none() { None } else { xa_air_blk_term(b1) });
        let t2 = (if b2.is_none() { None } else { xa_air_blk_term(b2) });
        let op = (if b2.is_none() { "" } else { xa_air_term_op(t1).to_string() });
        if ((!b2.is_none()) &&
            (op == xa_air_term_op(t2).to_string()) &&
            ((op == "ret") || (op == "jump") || (op == "tailcall") || (op == "tailcall.u")) &&
            (xa_air_term_attrs(t1) == xa_air_term_attrs(t2))) {
            let p = xa_air_opt_l_fmm_path(xa_air_term_args(t1), xa_air_term_args(t2));
            if p.is_none() {
                None
            } else {
                vec![op, xa_air_term_attrs(t1), xa_air_term_src(t1), xa_air_term_args(t1), xa_air_term_args(t2), p]
            }
        } else {
            None
        }
    }
}

/// Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
/// `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
pub fn xa_air_opt_l_fmm_dest(xs: Val, p: Val, blocks: Val, blkidx: Val) -> Val {
    if (nth(2, p) < 0) {
        None
    } else {
        let bi = blkidx.get(xa_air_v_op_arg1(nth(nth(1, p), xs)));
        if bi.is_none() {
            None
        } else {
            xa_air_v_param_name(nth(nth(2, p), xa_air_blk_params(al_vec_ref(blocks, bi))))
        }
    }
}

/// Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to.
pub fn xa_air_opt_l_fmm_flow_args(as_: Val, tparams: Val, n: Val, acc: Val) -> Val {
    if ((!pairp(as_)) || (!pairp(tparams))) {
        acc
    } else {
        xa_air_opt_l_fmm_flow_args(tail(as_), tail(tparams), n, if (al_eq(xa_air_v_op_tag(head(as_)), sym("var")) && (xa_air_v_op_arg1(head(as_)) == n)) {
            cons(xa_air_v_param_name(head(tparams)), acc)
        } else {
            acc
        })
    }
}

/// Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to.
pub fn xa_air_opt_l_fmm_flow_refs(ops: Val, n: Val, blocks: Val, blkidx: Val, acc: Val) -> Val {
    if (!pairp(ops)) {
        acc
    } else {
        let o = head(ops);
        let bi = (if al_eq(xa_air_v_op_tag(o), sym("blk-ref")) { blkidx.get(xa_air_v_op_arg1(o)) } else { None });
        xa_air_opt_l_fmm_flow_refs(tail(ops), n, blocks, blkidx, if bi.is_none() {
            acc
        } else {
            xa_air_opt_l_fmm_flow_args(xa_air_v_op_arg2(o), xa_air_blk_params(al_vec_ref(blocks, bi)), n, acc)
        })
    }
}

/// Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to.
pub fn xa_air_opt_l_fmm_flows(blocks: Val, b: i64, nb: i64, n: Val, blkidx: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, b));
        xa_air_opt_l_fmm_flows(blocks, al_wrap((b + 1)), nb, n, blkidx, if tm.is_none() {
            acc
        } else {
            xa_air_opt_l_fmm_flow_refs(xa_air_term_args(tm), n, blocks, blkidx, acc)
        })
    }
}

/// True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
/// a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
pub fn xa_air_opt_l_fmm_carried_p(wl: Val, seen: Val, blocks: Val, blkidx: Val, xn: Val, yn: Val, fuel: i64) -> Val {
    if wl.is_none() {
        None
    } else if seen.contains_key(head(wl)) {
        xa_air_opt_l_fmm_carried_p(tail(wl), seen, blocks, blkidx, xn, yn, fuel)
    } else if ((head(wl) == xn) || (head(wl) == yn) || (fuel <= 0)) {
        true
    } else {
        xa_air_opt_l_fmm_carried_p(xa_air_opt_l_fmm_flows(blocks, 0, blocks.len(), head(wl), blkidx, tail(wl)), map_put(seen, head(wl), true), blocks, blkidx, xn, yn, al_wrap((fuel - 1)))
    }
}

/// Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
/// value travels once its `br` becomes a select.
pub fn xa_air_opt_l_fmm_reach(wl: Val, seen: Val, blocks: Val, blkidx: Val, fuel: i64) -> Val {
    if (wl.is_none() || (fuel <= 0)) {
        seen
    } else if seen.contains_key(head(wl)) {
        xa_air_opt_l_fmm_reach(tail(wl), seen, blocks, blkidx, fuel)
    } else {
        xa_air_opt_l_fmm_reach(xa_air_opt_l_fmm_flows(blocks, 0, blocks.len(), head(wl), blkidx, tail(wl)), map_put(seen, head(wl), true), blocks, blkidx, al_wrap((fuel - 1)))
    }
}

/// The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
/// parameter, an unknown name or a stale entry.
pub fn xa_air_opt_l_fmm_def_inst(n: Val, blocks: Val, valtbl: Val) -> Val {
    let ve = valtbl.get(n);
    let bi = (if pairp(ve) { nth(3, ve) } else { None });
    let ii = (if pairp(ve) { nth(4, ve) } else { None });
    let insts = if (numberp(bi) && numberp(ii) && (bi >= 0) && (bi < blocks.len()) && (ii >= 0)) {
        xa_air_blk_insts(al_vec_ref(blocks, bi))
    } else {
        None
    };
    let ins = (if ((!insts.is_none()) && (ii < insts.len())) { al_vec_ref(insts, ii) } else { None });
    let ds = (if ins.is_none() { None } else { xa_air_inst_dsts(ins) });
    if (pairp(ds) && (head(head(ds)).to_string() == n.to_string())) {
        ins
    } else {
        None
    }
}

/// Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name.
pub fn xa_air_opt_l_fmm_base(n: Val, blocks: Val, valtbl: Val, k: i64) -> Val {
    let ins = (if (k > 0) { xa_air_opt_l_fmm_def_inst(n, blocks, valtbl) } else { None });
    let op = (if ins.is_none() { "" } else { xa_air_inst_op(ins).to_string() });
    let a = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
    if (((op == "h.refine") || (op == "l.copy")) &&
        pairp(a) &&
        al_eq(xa_air_v_op_tag(head(a)), sym("var"))) {
        xa_air_opt_l_fmm_base(xa_air_v_op_arg1(head(a)), blocks, valtbl, al_wrap((k - 1)))
    } else {
        n
    }
}

/// Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
/// constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
pub fn xa_air_opt_l_fmm_imm(op: Val) -> Val {
    let v = if (pairp(op) && al_eq(xa_air_v_op_tag(op), sym("imm-i"))) {
        xa_air_v_op_arg1(op)
    } else {
        None
    };
    if (numberp(v) && (v < 268435456) && (v > -268435456)) {
        v
    } else {
        None
    }
}

/// Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
/// root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
/// constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
/// constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
/// (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
pub fn xa_air_opt_l_fmm_lin(op: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64) -> Val {
    head(xa_air_opt_l_fmm_lin_m(op, blocks, blkidx, valtbl, fuel, HashMap::new()))
}

/// xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
/// unknown).
pub fn xa_air_opt_l_fmm_lin_m(op: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, memo: Val) -> Val {
    let c = xa_air_opt_l_fmm_imm(op);
    if (!c.is_none()) {
        cons(vec![None, 0, c], memo)
    } else if ((fuel <= 0) || (!pairp(op)) || (!(al_eq(xa_air_v_op_tag(op), sym("var"))))) {
        cons(None, memo)
    } else {
        xa_air_opt_l_fmm_lin_memo(xa_air_v_op_arg1(op), blocks, blkidx, valtbl, fuel, memo)
    }
}

/// `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
/// is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
pub fn xa_air_opt_l_fmm_lin_memo(n: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, memo: Val) -> Val {
    let hit = memo.get(n);
    if (!hit.is_none()) {
        cons((if al_eq(hit, sym("none")) { None } else { hit }), memo)
    } else {
        let r = xa_air_opt_l_fmm_lin_name(n, blocks, blkidx, valtbl, al_wrap((fuel - 1)), map_put(memo, n, sym("none")));
        cons(head(r), map_put(tail(r), n, (if head(r).is_none() { sym("none") } else { head(r) })))
    }
}

/// `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param).
pub fn xa_air_opt_l_fmm_lin_name(n: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, memo: Val) -> Val {
    let ins = xa_air_opt_l_fmm_def_inst(n, blocks, valtbl);
    let o = (if ins.is_none() { "" } else { xa_air_inst_op(ins).to_string() });
    let a = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
    if ins.is_none() {
        xa_air_opt_l_fmm_lin_param(n, blocks, blkidx, valtbl, fuel, memo)
    } else if ((o == "l.val.bits") || (o == "l.fix.word") || (o == "h.refine") || (o == "l.copy")) {
        xa_air_opt_l_fmm_lin_m(head(a), blocks, blkidx, valtbl, fuel, memo)
    } else if (o == "h.const") {
        let k = xa_air_opt_l_fmm_imm(head(a));
        cons(
            (if k.is_none() { None } else { xa_air_opt_l_fmm_lin_ok(vec![None, 0, al_wrap((8 * k))]) }),
            memo
        )
    } else if ((o == "l.add") || (o == "l.sub") || (o == "l.mul") || (o == "l.shl") || (o == "l.sar")) {
        xa_air_opt_l_fmm_lin_bin(o, a, blocks, blkidx, valtbl, fuel, memo)
    } else {
        cons(None, memo)
    }
}

/// `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms).
pub fn xa_air_opt_l_fmm_lin_bin(o: Val, a: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, memo: Val) -> Val {
    let p = xa_air_opt_l_fmm_lin_m(head(a), blocks, blkidx, valtbl, fuel, memo);
    let q = xa_air_opt_l_fmm_lin_m(nth(1, a), blocks, blkidx, valtbl, fuel, tail(p));
    cons(xa_air_opt_l_fmm_lin_ok(xa_air_opt_l_fmm_lin_arith(o, head(p), head(q))), tail(q))
}

/// Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
/// else nil.
pub fn xa_air_opt_l_fmm_lin_ok(l: Val) -> Val {
    if (pairp(l) &&
        (nth(1, l) < 268435456) &&
        (nth(1, l) > -268435456) &&
        (nth(2, l) < 268435456) &&
        (nth(2, l) > -268435456)) {
        l
    } else {
        None
    }
}

/// Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
/// products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
/// both terms exactly.
pub fn xa_air_opt_l_fmm_lin_arith(o: Val, p: Val, q: Val) -> Val {
    if (p.is_none() || q.is_none()) {
        None
    } else if (o == "l.add") {
        xa_air_opt_l_fmm_lin_sum(p, q, 1)
    } else if (o == "l.sub") {
        xa_air_opt_l_fmm_lin_sum(p, q, -1)
    } else if ((o == "l.mul") && head(q).is_none()) {
        vec![head(p), al_wrap((nth(1, p) * nth(2, q))), al_wrap((nth(2, p) * nth(2, q)))]
    } else if ((o == "l.mul") && head(p).is_none()) {
        vec![head(q), al_wrap((nth(1, q) * nth(2, p))), al_wrap((nth(2, q) * nth(2, p)))]
    } else if ((!head(q).is_none()) || (nth(2, q) < 0) || (nth(2, q) > 28)) {
        None
    } else if (o == "l.shl") {
        vec![
            head(p),
            al_wrap((nth(1, p) * al_wrap((1 << (nth(2, q) & 63))))),
            al_wrap((nth(2, p) * al_wrap((1 << (nth(2, q) & 63)))))
        ]
    } else if ((o == "l.sar") &&
        (al_mod(nth(1, p), al_wrap((1 << (nth(2, q) & 63)))) == 0) &&
        (al_mod(nth(2, p), al_wrap((1 << (nth(2, q) & 63)))) == 0)) {
        vec![
            head(p),
            al_wrap(al_div(nth(1, p), al_wrap((1 << (nth(2, q) & 63))))),
            al_wrap(al_div(nth(2, p), al_wrap((1 << (nth(2, q) & 63)))))
        ]
    } else {
        None
    }
}

/// Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil.
pub fn xa_air_opt_l_fmm_lin_sum(p: Val, q: Val, s: i64) -> Val {
    if head(q).is_none() {
        vec![head(p), nth(1, p), al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    } else if head(p).is_none() {
        vec![head(q), al_wrap((s * nth(1, q))), al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    } else if (head(p) == head(q)) {
        let k = al_wrap((nth(1, p) + al_wrap((s * nth(1, q)))));
        vec![(if (k == 0) { None } else { head(p) }), k, al_wrap((nth(2, p) + al_wrap((s * nth(2, q)))))]
    } else {
        None
    }
}

/// `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
/// block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
pub fn xa_air_opt_l_fmm_lin_param(n: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, memo: Val) -> Val {
    let ve = valtbl.get(n);
    let bi = (if pairp(ve) { nth(3, ve) } else { None });
    let root = vec![n, (if (pairp(ve) && al_truthy(&(xa_air_v_type_is_p(nth(1, ve), "val")))) { 8 } else { 1 }), 0];
    let tb = (if (numberp(bi) && (bi >= 0) && (bi < blocks.len())) { al_vec_ref(blocks, bi) } else { None });
    if (tb.is_none() || al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "loop-header")))) {
        cons(root, memo)
    } else {
        let u = xa_air_opt_l_fmm_lin_in(blocks, 0, blocks.len(), tb, n, blkidx, valtbl, fuel, cons(sym("none"), memo));
        cons(
            (if (al_eq(head(u), sym("none")) || al_eq(head(u), sym("mixed"))) { root } else { head(u) }),
            tail(u)
        )
    }
}

/// Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
/// block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
/// once one differs.
pub fn xa_air_opt_l_fmm_lin_in(blocks: Val, b: i64, nb: i64, tb: Val, n: Val, blkidx: Val, valtbl: Val, fuel: i64, st: Val) -> Val {
    if ((b >= nb) || al_eq(head(st), sym("mixed"))) {
        st
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        let ops = if (tm.is_none() || al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")))) {
            None
        } else {
            xa_air_opt_l_fmm_edge_args(xa_air_term_args(tm), xa_air_blk_name(tb), xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), n, 0), None)
        };
        xa_air_opt_l_fmm_lin_in(blocks, al_wrap((b + 1)), nb, tb, n, blkidx, valtbl, fuel, xa_air_opt_l_fmm_lin_join(ops, blocks, blkidx, valtbl, fuel, st))
    }
}

/// Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in).
pub fn xa_air_opt_l_fmm_lin_join(ops: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, st: Val) -> Val {
    if ((!pairp(ops)) || al_eq(head(st), sym("mixed"))) {
        st
    } else {
        let r = xa_air_opt_l_fmm_lin_m(head(ops), blocks, blkidx, valtbl, fuel, tail(st));
        let l = head(r);
        let acc = head(st);
        xa_air_opt_l_fmm_lin_join(tail(ops), blocks, blkidx, valtbl, fuel, cons(
            (if l.is_none() { sym("mixed") } else { (if al_eq(acc, sym("none")) { l } else { (if (acc == l) { acc } else { sym("mixed") }) }) }),
            tail(r)
        ))
    }
}

/// Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1.
pub fn xa_air_opt_l_fmm_param_pos(ps: Val, n: Val, i: i64) -> i64 {
    if (!pairp(ps)) {
        -1
    } else if (xa_air_v_param_name(head(ps)) == n) {
        i
    } else {
        xa_air_opt_l_fmm_param_pos(tail(ps), n, al_wrap((i + 1)))
    }
}

/// Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`.
pub fn xa_air_opt_l_fmm_edge_args(ops: Val, name: Val, k: i64, acc: Val) -> Val {
    if ((!pairp(ops)) || (k < 0)) {
        acc
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) &&
        (xa_air_v_op_arg1(head(ops)) == name) &&
        (k < xa_list_len(xa_air_v_op_arg2(head(ops))))) {
        xa_air_opt_l_fmm_edge_args(tail(ops), name, k, cons(nth(k, xa_air_v_op_arg2(head(ops))), acc))
    } else {
        xa_air_opt_l_fmm_edge_args(tail(ops), name, k, acc)
    }
}

/// Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
/// `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
pub fn xa_air_opt_l_fmm_iv_step(r: Val, k0: i64, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let ve = valtbl.get(r);
    let bi = (if pairp(ve) { nth(3, ve) } else { None });
    let tb = (if (numberp(bi) && (bi >= 0) && (bi < blocks.len())) { al_vec_ref(blocks, bi) } else { None });
    let pos = (if tb.is_none() { -1 } else { xa_air_opt_l_fmm_param_pos(xa_air_blk_params(tb), r, 0) });
    let ins = if (pos < 0) {
        None
    } else {
        xa_air_opt_l_fmm_all_in(blocks, 0, blocks.len(), xa_air_blk_name(tb), pos, None)
    };
    let st = xa_air_opt_l_fmm_steps(ins, r, k0, blocks, blkidx, valtbl, sym("none"));
    if (al_eq(st, sym("none")) || al_eq(st, sym("mixed")) || (st == 0)) {
        None
    } else {
        st
    }
}

/// Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`.
pub fn xa_air_opt_l_fmm_all_in(blocks: Val, b: i64, nb: i64, name: Val, k: i64, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, b));
        xa_air_opt_l_fmm_all_in(blocks, al_wrap((b + 1)), nb, name, k, if tm.is_none() {
            acc
        } else {
            xa_air_opt_l_fmm_edge_args(xa_air_term_args(tm), name, k, acc)
        })
    }
}

/// Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`.
pub fn xa_air_opt_l_fmm_steps(ops: Val, r: Val, k0: i64, blocks: Val, blkidx: Val, valtbl: Val, acc: Val) -> Val {
    if ((!pairp(ops)) || al_eq(acc, sym("mixed"))) {
        acc
    } else {
        let l = xa_air_opt_l_fmm_lin(head(ops), blocks, blkidx, valtbl, 24);
        xa_air_opt_l_fmm_steps(tail(ops), r, k0, blocks, blkidx, valtbl, (if (l.is_none() || (!(head(l) == r))) { acc } else { (if ((!(nth(1, l) == k0)) || (!(al_mod(nth(2, l), k0) == 0))) { sym("mixed") } else { (if (al_eq(acc, sym("none")) || (acc == al_wrap(al_div(nth(2, l), k0)))) { al_wrap(al_div(nth(2, l), k0)) } else { sym("mixed") }) }) }))
    }
}

/// Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
/// l.loadx / l.storex), or nil.
pub fn xa_air_opt_l_fmm_addr(ins: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let o = xa_air_inst_op(ins).to_string();
    let a = xa_air_inst_args(ins);
    if (((o == "l.load") || (o == "l.store")) && (!(xa_air_opt_l_fmm_imm(nth(2, a))).is_none())) {
        vec![None, 0, xa_air_opt_l_fmm_imm(nth(2, a))]
    } else if ((o == "l.loadx") || (o == "l.storex")) {
        let l = xa_air_opt_l_fmm_lin(nth(2, a), blocks, blkidx, valtbl, 24);
        let s = xa_air_opt_l_fmm_imm(nth(3, a));
        let d = xa_air_opt_l_fmm_imm(nth(4, a));
        if (l.is_none() || s.is_none() || d.is_none()) {
            None
        } else {
            xa_air_opt_l_fmm_lin_ok(vec![head(l), al_wrap((nth(1, l) * s)), al_wrap((al_wrap((nth(2, l) * s)) + d))])
        }
    } else {
        None
    }
}

/// Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
/// from index `i` whose stored value (its last operand) is a name of set `vals`.
pub fn xa_air_opt_l_fmm_blk_stores(insts: Vec<Val>, i: i64, blocks: Val, blkidx: Val, vals: Val, valtbl: Val, acc: Val) -> Val {
    if (i >= insts.len()) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let a = xa_air_inst_args(ins);
        let v = if (((op == "l.store") || (op == "l.storex")) && pairp(a) && pairp(tail(a))) {
            head(reverse(a))
        } else {
            None
        };
        xa_air_opt_l_fmm_blk_stores(insts, al_wrap((i + 1)), blocks, blkidx, vals, valtbl, if ((!v.is_none()) &&
                al_eq(xa_air_v_op_tag(v), sym("var")) &&
                vals.contains_key(xa_air_v_op_arg1(v)) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("var"))) {
            cons(
                vec![
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(nth(1, a)), blocks, valtbl, 8),
                    xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
                ],
                acc
            )
        } else {
            acc
        })
    }
}

/// xa-air-opt-l-fmm-blk-stores over blocks b..nb-1.
pub fn xa_air_opt_l_fmm_mem_scan(blocks: Val, b: i64, nb: i64, blkidx: Val, vals: Val, valtbl: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_l_fmm_mem_scan(blocks, al_wrap((b + 1)), nb, blkidx, vals, valtbl, xa_air_opt_l_fmm_blk_stores(xa_air_blk_insts(al_vec_ref(blocks, b)), 0, blocks, blkidx, vals, valtbl, acc))
    }
}

/// `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
/// instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
pub fn xa_air_opt_l_fmm_loads(wl: Val, seen: Val, blocks: Val, blkidx: Val, valtbl: Val, fuel: i64, acc: Val) -> Val {
    if (wl.is_none() || (fuel <= 0)) {
        acc
    } else if (head(wl).is_none() || seen.contains_key(head(wl))) {
        xa_air_opt_l_fmm_loads(tail(wl), seen, blocks, blkidx, valtbl, fuel, acc)
    } else {
        let ins = xa_air_opt_l_fmm_def_inst(head(wl), blocks, valtbl);
        let op = (if ins.is_none() { "" } else { xa_air_inst_op(ins).to_string() });
        let a = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
        let ld = (
            ((op == "l.load") || (op == "l.loadx")) &&
            (pairp(tail(a)) && al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")))
        );
        xa_air_opt_l_fmm_loads(xa_air_opt_l_fmm_var_names(a, tail(wl)), map_put(seen, head(wl), true), blocks, blkidx, valtbl, al_wrap((fuel - 1)), if al_truthy(&(ld)) {
            cons(
                vec![
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(nth(1, a)), blocks, valtbl, 8),
                    xa_air_opt_l_fmm_addr(ins, blocks, blkidx, valtbl)
                ],
                acc
            )
        } else {
            acc
        })
    }
}

/// Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`.
pub fn xa_air_opt_l_fmm_var_names(ops: Val, acc: Val) -> Val {
    if (!pairp(ops)) {
        acc
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("var")) {
        xa_air_opt_l_fmm_var_names(tail(ops), cons(xa_air_v_op_arg1(head(ops)), acc))
    } else {
        xa_air_opt_l_fmm_var_names(tail(ops), acc)
    }
}

/// True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
/// `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
pub fn xa_air_opt_l_fmm_lag_p(st: Val, ld: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let sa = nth(1, st);
    let la = nth(1, ld);
    let r = (if pairp(sa) { head(sa) } else { None });
    let k = (if pairp(sa) { nth(1, sa) } else { 0 });
    let ve = (if r.is_none() { None } else { valtbl.get(r) });
    let dlt = if ((!r.is_none()) &&
            (head(st) == head(ld)) &&
            pairp(la) &&
            (head(la) == r) &&
            (nth(1, la) == k) &&
            (!(k == 0))) {
        xa_air_opt_l_fmm_iv_step(r, (if (pairp(ve) && al_truthy(&(xa_air_v_type_is_p(nth(1, ve), "val")))) { 8 } else { 1 }), blocks, blkidx, valtbl)
    } else {
        None
    };
    let u = (if dlt.is_none() { 0 } else { al_wrap((k * dlt)) });
    let d = (if dlt.is_none() { 0 } else { al_wrap((nth(2, sa) - nth(2, la))) });
    ((!(u == 0)) && ((al_mod(d, u) == 0) && (al_wrap(al_div(d, u)) >= 1)))
}

/// True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p.
pub fn xa_air_opt_l_fmm_any_lag_p(sts: Val, lds: Val, all_lds: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    if (!pairp(sts)) {
        None
    } else if (!pairp(lds)) {
        xa_air_opt_l_fmm_any_lag_p(tail(sts), all_lds, all_lds, blocks, blkidx, valtbl)
    } else if al_truthy(&(xa_air_opt_l_fmm_lag_p(head(sts), head(lds), blocks, blkidx, valtbl))) {
        true
    } else {
        xa_air_opt_l_fmm_any_lag_p(sts, tail(lds), all_lds, blocks, blkidx, valtbl)
    }
}

/// True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
/// an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
/// (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
/// before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
/// is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
pub fn xa_air_opt_l_fmm_mem_carried_p(blocks: Val, blkidx: Val, valtbl: Val, dst: Val, x: Val, y: Val) -> Val {
    let vals = xa_air_opt_l_fmm_reach(vec![dst], HashMap::new(), blocks, blkidx, 64);
    let sts = xa_air_opt_l_fmm_mem_scan(blocks, 0, blocks.len(), blkidx, vals, valtbl, None);
    let lds = if pairp(sts) {
        xa_air_opt_l_fmm_loads(xa_air_opt_l_fmm_var_names(vec![x, y], None), HashMap::new(), blocks, blkidx, valtbl, 96, None)
    } else {
        None
    };
    xa_air_opt_l_fmm_any_lag_p(sts, lds, lds, blocks, blkidx, valtbl)
}

/// `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil.
pub fn xa_air_opt_l_fmm_match(blk: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let targs = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br")) {
        xa_air_term_args(term)
    } else {
        None
    };
    let shp = if (pairp(targs) &&
            (xa_list_len(targs) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))) {
        xa_air_opt_l_fmm_shape(nth(1, targs), nth(2, targs), term, blocks, blkidx)
    } else {
        None
    };
    let insts = xa_air_blk_insts(blk);
    let ci = if shp.is_none() {
        None
    } else {
        xa_air_opt_l_fmm_def(insts, al_wrap((insts.len() - 1)), xa_air_v_op_arg1(nth(0, targs)))
    };
    let cargs = (if ci.is_none() { None } else { xa_air_inst_args(ci) });
    let pred = if (ci.is_none() || (!(xa_list_len(cargs) == 3))) {
        None
    } else {
        xa_air_opt_l_fmm_pred(cargs)
    };
    let tv = (if pred.is_none() { None } else { xa_air_opt_l_fmm_at(nth(3, shp), nth(5, shp)) });
    let fv = (if pred.is_none() { None } else { xa_air_opt_l_fmm_at(nth(4, shp), nth(5, shp)) });
    if ((!pred.is_none()) &&
        al_eq(xa_air_v_op_tag(tv), sym("var")) &&
        al_eq(xa_air_v_op_tag(fv), sym("var")) &&
        al_truthy(&(xa_air_v_type_is_p(xa_air_v_op_type(tv, valtbl), "f64"))) &&
        al_truthy(&(xa_air_v_type_is_p(xa_air_v_op_type(fv, valtbl), "f64")))) {
        let sel = xa_air_opt_l_fmm_sel(pred, nth(1, cargs), nth(2, cargs), tv, fv);
        let dst = if sel.is_none() {
            None
        } else {
            xa_air_opt_l_fmm_dest(nth(3, shp), nth(5, shp), blocks, blkidx)
        };
        if sel.is_none() {
            None
        } else if ((!dst.is_none()) &&
            al_truthy(&(xa_air_opt_l_fmm_carried_p(vec![dst], HashMap::new(), blocks, blkidx, xa_air_v_op_arg1(nth(1, cargs)), xa_air_v_op_arg1(nth(2, cargs)), 64)))) {
            None
        } else if ((!dst.is_none()) &&
            al_truthy(&(xa_air_opt_l_fmm_mem_carried_p(blocks, blkidx, valtbl, dst, nth(1, cargs), nth(2, cargs))))) {
            None
        } else {
            vec![sel, shp, ci]
        }
    } else {
        None
    }
}

/// Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
/// the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
pub fn xa_air_opt_l_fmm_rewrite(blk: Val, m: Val, nm: Val) -> Val {
    let sel = nth(0, m);
    let shp = nth(1, m);
    let insts = xa_air_blk_insts(blk);
    let si = xa_air_mk_inst(
        vec![vec![nm, "f64"]],
        nth(0, sel),
        vec![nth(1, sel), nth(2, sel)],
        None,
        xa_air_inst_src(nth(2, m)),
        None
    );
    xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        xa_air_opt_licm_vec_append(insts, 0, insts.len(), vec![si], None),
        xa_air_mk_term(
            nth(0, shp),
            xa_air_opt_l_fmm_set(nth(3, shp), nth(5, shp), vec![sym("var"), nm]),
            nth(2, shp),
            nth(1, shp)
        ),
        xa_air_blk_attrs(blk)
    )
}

/// First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index.
pub fn xa_air_opt_l_fmm_fresh(n: i64, valtbl: Val, blkidx: Val) -> Val {
    let nm = concat("fmm_", n.to_string());
    if ((!valtbl.get(nm).is_none()) || (!blkidx.get(nm).is_none())) {
        xa_air_opt_l_fmm_fresh(al_wrap((n + 1)), valtbl, blkidx)
    } else {
        cons(nm, n)
    }
}

/// Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`.
pub fn xa_air_opt_l_fmm_scan(blocks: Val, b: i64, nb: i64, valtbl: Val, blkidx: Val, n: i64, acc: Val, changed: Val) -> Val {
    if (b >= nb) {
        cons(reverse(acc), changed)
    } else {
        let blk = al_vec_ref(blocks, b);
        let m = xa_air_opt_l_fmm_match(blk, blocks, blkidx, valtbl);
        if m.is_none() {
            xa_air_opt_l_fmm_scan(blocks, al_wrap((b + 1)), nb, valtbl, blkidx, n, cons(blk, acc), changed)
        } else {
            let nr = xa_air_opt_l_fmm_fresh(n, valtbl, blkidx);
            xa_air_opt_l_fmm_scan(blocks, al_wrap((b + 1)), nb, valtbl, blkidx, al_wrap((tail(nr) + 1)), cons(xa_air_opt_l_fmm_rewrite(blk, m, head(nr)), acc), true)
        }
    }
}

/// Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
/// xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
/// two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
/// each `l.fcmp` the `br` was its only use of.
pub fn xa_air_opt_l_fminmax_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    if (blocks.len() <= 1) {
        fn_
    } else {
        let r = xa_air_opt_l_fmm_scan(blocks, 0, blocks.len(), xa_air_fn_valtbl(fn_), xa_air_fn_blkidx(fn_), 0, None, None);
        if tail(r).is_none() {
            fn_
        } else {
            xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(fn_, xa_air_list_to_vec(head(r)), xa_air_fn_blkidx(fn_))))
        }
    }
}

/// Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps.
// !unique: pm: !map, -> !map
pub fn xa_air_opt_l_dp_count_ops(args: Val, blkidx: Val, pm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(args)) {
        pm
    } else {
        let o = head(args);
        let tag = xa_air_v_op_tag(o);
        let bref = (if al_eq(tag, sym("sw-arm")) { xa_air_v_op_arg2(o) } else { o });
        let tname = if (pairp(bref) && al_eq(xa_air_v_op_tag(bref), sym("blk-ref"))) {
            xa_air_v_op_arg1(bref)
        } else {
            None
        };
        let tid = (if tname.is_none() { None } else { blkidx.get(tname) });
        xa_air_opt_l_dp_count_ops(tail(args), blkidx, if tid.is_none() {
            pm
        } else {
            {
                let c = pm.get(tid);
                map_put(pm, tid, al_wrap(((if c.is_none() { 0 } else { c }) + 1)))
            }
        })
    }
}

/// Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`.
// !unique: pm: !map, -> !map
pub fn xa_air_opt_l_dp_count_insts(insts: Vec<Val>, i: i64, n: i64, blkidx: Val, pm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        pm
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        xa_air_opt_l_dp_count_insts(insts, al_wrap((i + 1)), n, blkidx, if ((op.len() > 1) && (al_at(op, 0) == 104) && ((op == "h.case") || (op == "h.catch.enter"))) {
            xa_air_opt_l_dp_count_ops(xa_air_inst_args(ins), blkidx, pm)
        } else {
            pm
        })
    }
}

/// Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2.
// !unique: pm: !map, -> !map
pub fn xa_air_opt_l_dp_pred_counts(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, pm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (b >= nb) {
        pm
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let pm1: HashMap<Val, Val> = xa_air_opt_l_dp_count_insts(insts, 0, insts.len(), blkidx, if ((b == 0) || al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))) {
            map_put(pm, b, 2)
        } else {
            pm
        }); // !unique
        xa_air_opt_l_dp_pred_counts(blocks, al_wrap((b + 1)), nb, blkidx, (if tm.is_none() { pm1 } else { xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm1) }))
    }
}

/// True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`).
pub fn xa_air_opt_l_dp_after_p(vx: Val, vy: Val, valtbl: Val, rpo_pos: Val) -> Val {
    let ex = xa_air_v_val_entry(vx, valtbl);
    let ey = xa_air_v_val_entry(vy, valtbl);
    if (ex.is_none() || ey.is_none()) {
        None
    } else {
        let rx = xa_air_opt_rn_get(rpo_pos, nth(3, ex));
        let ry = xa_air_opt_rn_get(rpo_pos, nth(3, ey));
        (
            (!rx.is_none()) &&
            ((!ry.is_none()) && ((rx > ry) || ((rx == ry) && (nth(4, ex) > nth(4, ey)))))
        )
    }
}

/// True when SSA var `v` has plain `i64` type and no special refinement facts.
pub fn xa_air_opt_l_dp_plain_i64_p(v: Val, valtbl: Val) -> Val {
    let e = xa_air_v_val_entry(v, valtbl);
    if (!e.is_none()) {
        (if al_truthy(&(xa_air_v_type_is_p(nth(1, e), "i64"))) { (nth(2, e)).is_none() } else { None })
    } else {
        None
    }
}

/// Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil.
pub fn xa_air_opt_l_dp_eq_pair(a: Val, b: Val, valtbl: Val, rpo_pos: Val) -> Val {
    let ta = xa_air_v_op_tag(a);
    let tb = xa_air_v_op_tag(b);
    if (al_eq(ta, sym("var")) &&
        al_eq(tb, sym("imm-i")) &&
        al_truthy(&({
            let k = xa_air_v_op_arg1(b);
            (if numberp(k) { (if (!f64p(k)) { xa_air_l_fixnum_fits(k) } else { None }) } else { None })
        })) &&
        al_truthy(&(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl)))) {
        cons(xa_air_v_op_arg1(a), b)
    } else if (al_eq(tb, sym("var")) &&
        al_eq(ta, sym("imm-i")) &&
        al_truthy(&({
            let k = xa_air_v_op_arg1(a);
            (if numberp(k) { (if (!f64p(k)) { xa_air_l_fixnum_fits(k) } else { None }) } else { None })
        })) &&
        al_truthy(&(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl)))) {
        cons(xa_air_v_op_arg1(b), a)
    } else if (al_eq(ta, sym("var")) &&
        al_eq(tb, sym("var")) &&
        al_truthy(&({
            let va = xa_air_v_op_arg1(a);
            let vb = xa_air_v_op_arg1(b);
            if (!(va == vb)) {
                if al_truthy(&(xa_air_opt_l_dp_plain_i64_p(va, valtbl))) {
                    xa_air_opt_l_dp_plain_i64_p(vb, valtbl)
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        let va = xa_air_v_op_arg1(a);
        let vb = xa_air_v_op_arg1(b);
        if al_truthy(&(xa_air_opt_l_dp_after_p(va, vb, valtbl, rpo_pos))) {
            cons(va, b)
        } else if al_truthy(&(xa_air_opt_l_dp_after_p(vb, va, valtbl, rpo_pos))) {
            cons(vb, a)
        } else {
            None
        }
    } else {
        None
    }
}

/// True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.).
pub fn xa_air_opt_l_dp_noncall_nogc_p(op: Val, attrs: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_gvn_special_attrs_p(attrs)))) {
        if (op.len() >= 3) {
            if ((al_at(op, 0) == 108) || (al_at(op, 0) == 118)) {
                if (al_at(op, 1) == 46) {
                    {
                        let info = xa_air_op_info(op);
                        (
                            (!info.is_none()) &&
                            (
                                (nth(0, info) == "l") &&
                                (
                                    ((nth(4, info) & 156) == 0) &&
                                    (
                                        ((nth(5, info) & 193) == 0) &&
                                        ((!(op == "l.gc.check")) && ((!(op == "l.store.wb")) && (!(op == "l.sys"))))
                                    )
                                )
                            )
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
        }
    } else {
        None
    }
}

/// True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute.
pub fn xa_air_opt_l_dp_nogc_call_p(op: Val, attrs: Val) -> Val {
    if (op == "call.rt") {
        if pairp(attrs) {
            if al_truthy(&({
                    let ng = xa_air_v_get_attr(attrs, "nogc");
                    ((!ng.is_none()) && (!tail(ng).is_none()))
                })) {
                (
                    ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0) &&
                    (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint")))))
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

/// Key for pure `l.ptr.add` (base var + offset var/imm) or nil.
pub fn xa_air_opt_l_dp_ptr_key(args: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)))) {
        None
    } else {
        let a = head(args);
        let b = nth(1, args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            None
        } else {
            let bn = xa_air_v_op_arg1(a);
            let tb = xa_air_v_op_tag(b);
            if al_eq(tb, sym("var")) {
                concat("v", bn.len().to_string(), ":", bn, xa_air_v_op_arg1(b))
            } else if al_eq(tb, sym("imm-i")) {
                concat("i", xa_air_v_op_arg1(b).to_string(), ":", bn)
            } else {
                None
            }
        }
    }
}

/// Key for pure `l.add` of an `i64` var and a small integer immediate, else nil.
pub fn xa_air_opt_l_dp_add_key(args: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)))) {
        None
    } else {
        let a = head(args);
        let b = nth(1, args);
        if (al_eq(xa_air_v_op_tag(a), sym("var")) &&
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
            numberp(xa_air_v_op_arg1(b)) &&
            (!f64p(xa_air_v_op_arg1(b)))) {
            concat(xa_air_v_op_arg1(b).to_string(), ":", xa_air_v_op_arg1(a))
        } else if (al_eq(xa_air_v_op_tag(b), sym("var")) &&
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
            numberp(xa_air_v_op_arg1(a)) &&
            (!f64p(xa_air_v_op_arg1(a)))) {
            concat(xa_air_v_op_arg1(a).to_string(), ":", xa_air_v_op_arg1(b))
        } else {
            None
        }
    }
}

/// Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`.
pub fn xa_air_opt_l_dp_subst_inst(ins: Val, gsubst: Val, lsubst: Val) -> Val {
    let i1 = (if (gsubst.len() == 0) { ins } else { xa_air_opt_subst_inst(ins, gsubst) });
    if (lsubst.len() == 0) {
        i1
    } else {
        xa_air_opt_subst_inst(i1, lsubst)
    }
}

/// Applies both `gsubst` and `lsubst` to terminator `term`.
pub fn xa_air_opt_l_dp_subst_term(term: Val, gsubst: Val, lsubst: Val) -> Val {
    let t1 = (if (gsubst.len() == 0) { term } else { xa_air_opt_subst_term(term, gsubst) });
    if (lsubst.len() == 0) {
        t1
    } else {
        xa_air_opt_subst_term(t1, lsubst)
    }
}

/// Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`.
pub fn xa_air_opt_l_dp_add_meta(d0: Val, args: Val, ubnd: Val, zext32: Val, add1: Val) -> Val {
    let a = head(args);
    let b = nth(1, args);
    let av = (if al_eq(xa_air_v_op_tag(a), sym("var")) { xa_air_v_op_arg1(a) } else { None });
    let bv = (if al_eq(xa_air_v_op_tag(b), sym("var")) { xa_air_v_op_arg1(b) } else { None });
    let ai = (if al_eq(xa_air_v_op_tag(a), sym("imm-i")) { xa_air_v_op_arg1(a) } else { None });
    let bi = (if al_eq(xa_air_v_op_tag(b), sym("imm-i")) { xa_air_v_op_arg1(b) } else { None });
    let base_v = (if ((!av.is_none()) && numberp(bi) && (!f64p(bi))) { av } else { (if ((!bv.is_none()) && numberp(ai) && (!f64p(ai))) { bv } else { None }) });
    let c_imm = (if ((!av.is_none()) && numberp(bi) && (!f64p(bi))) { bi } else { (if ((!bv.is_none()) && numberp(ai) && (!f64p(ai))) { ai } else { None }) });
    let ub0 = (if base_v.is_none() { None } else { ubnd.get(base_v) });
    let ubnd1 = if ((!ub0.is_none()) && (c_imm >= 0) && ((ub0 + c_imm) <= 4294967295)) {
        map_put(ubnd, d0, (ub0 + c_imm))
    } else {
        ubnd
    };
    let add1_1 = if ((!base_v.is_none()) && (c_imm == 1) && zext32.contains_key(base_v)) {
        map_put(add1, d0, base_v)
    } else {
        add1
    };
    cons(ubnd1, add1_1)
}

/// True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded).
pub fn xa_air_opt_l_dp_u32_op_p(op: Val, args: Val, valtbl: Val) -> Val {
    al_or(
        if (op == "l.zext") {
            if pairp(args) {
                if pairp(tail(args)) {
                    {
                        let sty = (xa_air_v_op_type(nth(1, args), valtbl)).to_string();
                        ((sty == "i32") || ((sty == "i16") || ((sty == "i8") || (sty == "b1"))))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        },
        || if (op == "l.and") {
            if pairp(args) {
                if pairp(tail(args)) {
                    {
                        let b = nth(1, args);
                        (
                            al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
                            (
                                numberp(xa_air_v_op_arg1(b)) &&
                                (
                                    (!f64p(xa_air_v_op_arg1(b))) &&
                                    ((xa_air_v_op_arg1(b) >= 0) && (xa_air_v_op_arg1(b) <= 4294967295))
                                )
                            )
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
        }
    )
}

/// Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`.
// local
fn xa_air_opt_l_dp_empty_st() -> Val {
    vec![
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new()
    ]
}

/// True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`).
// local
fn xa_air_opt_l_dp_blk_nogc_p(insts: Vec<Val>, i: i64, n: i64) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let attrs = xa_air_inst_attrs(ins);
        if (al_truthy(&(xa_air_opt_l_dp_noncall_nogc_p(op, attrs))) ||
            al_truthy(&(xa_air_opt_l_dp_nogc_call_p(op, attrs)))) {
            xa_air_opt_l_dp_blk_nogc_p(insts, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls).
// local
fn xa_air_opt_l_dp_fn_nogc_p(blocks: Vec<Val>, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        true
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        if al_truthy(&(xa_air_opt_l_dp_blk_nogc_p(insts, 0, insts.len()))) {
            xa_air_opt_l_dp_fn_nogc_p(blocks, al_wrap((b + 1)), nb)
        } else {
            None
        }
    }
}

/// Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions.
// local
fn xa_air_opt_l_dp_pure_st(st: Val, nogc_notc_p: Val) -> Val {
    vec![
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        (if al_truthy(&(nogc_notc_p)) { al_at(st, 4) } else { HashMap::new() }),
        (if al_truthy(&(nogc_notc_p)) { al_at(st, 5) } else { HashMap::new() }),
        al_at(st, 6),
        al_at(st, 7)
    ]
}

/// True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate.
pub fn xa_air_opt_l_dp_i64_op_p(opnd: Val, valtbl: Val) -> Val {
    let tg = xa_air_v_op_tag(opnd);
    if al_eq(tg, sym("imm-i")) {
        xa_air_opt_kb_word_p(xa_air_v_op_arg1(opnd))
    } else if al_eq(tg, sym("var")) {
        xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(opnd), valtbl), "i64")
    } else {
        None
    }
}

/// Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil.
pub fn xa_air_opt_l_dp_op_srng(opnd: Val, srng: Val) -> Val {
    let tg = xa_air_v_op_tag(opnd);
    if al_eq(tg, sym("imm-i")) {
        let k = xa_air_v_op_arg1(opnd);
        if al_truthy(&(xa_air_opt_kb_word_p(k))) {
            cons(k, k)
        } else {
            None
        }
    } else if al_eq(tg, sym("var")) {
        srng.get(xa_air_v_op_arg1(opnd))
    } else {
        None
    }
}

/// Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`).
pub fn xa_air_opt_l_dp_srng_tighten(srng: Val, vn: Val, nlo: Val, nhi: Val) -> Val {
    if (nlo.is_none() && nhi.is_none()) {
        srng
    } else {
        let old = srng.get(vn);
        let olo = (if old.is_none() { None } else { head(old) });
        let ohi = (if old.is_none() { None } else { tail(old) });
        let lo = (if olo.is_none() { nlo } else { (if nlo.is_none() { olo } else { (if (nlo > olo) { nlo } else { olo }) }) });
        let hi = (if ohi.is_none() { nhi } else { (if nhi.is_none() { ohi } else { (if (nhi < ohi) { nhi } else { ohi }) }) });
        if ((!lo.is_none()) && (!hi.is_none()) && (lo > hi)) {
            srng
        } else {
            map_put(srng, vn, cons(lo, hi))
        }
    }
}

/// Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
/// Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
// local
fn xa_air_opt_l_dp_srng_shift(old: Val, delta: Val) -> Val {
    if (old.is_none() || (!al_truthy(&(xa_air_opt_kb_word_p(delta))))) {
        None
    } else {
        let olo = head(old);
        let ohi = tail(old);
        if (((!olo.is_none()) && (!al_truthy(&(xa_air_opt_kb_word_p(olo))))) ||
            ((!ohi.is_none()) && (!al_truthy(&(xa_air_opt_kb_word_p(ohi))))) ||
            ((!olo.is_none()) && (!ohi.is_none()) && (olo > ohi))) {
            None
        } else if (delta == 0) {
            old
        } else if (delta < 0) {
            if ((!olo.is_none()) && (olo >= (-9223372036854775808 - delta))) {
                let lo = (olo + delta);
                let hi = (if ohi.is_none() { (9223372036854775807 + delta) } else { (ohi + delta) });
                if (lo <= hi) {
                    cons(lo, hi)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            if ((!ohi.is_none()) && (ohi <= (9223372036854775807 - delta))) {
                let lo = (if olo.is_none() { (-9223372036854775808 + delta) } else { (olo + delta) });
                let hi = (ohi + delta);
                if (lo <= hi) {
                    cons(lo, hi)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`).
pub fn xa_air_opt_l_dp_srng_inst(d0: Val, op: Val, args: Val, valtbl: Val, srng: Val) -> Val {
    let c2 = if ((op.len() >= 5) && (al_at(op, 0) == 108) && (al_at(op, 1) == 46)) {
        al_at(op, 2)
    } else {
        0
    };
    if (!((c2 == 97) ||
        (c2 == 115) ||
        (c2 == 122) ||
        (c2 == 99) ||
        (c2 == 112) ||
        (c2 == 110) ||
        (c2 == 118))) {
        srng
    } else if (op == "l.val.bits") {
        if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
            let vn = xa_air_v_op_arg1(head(args));
            let fs = xa_air_v_val_facts(vn, valtbl);
            let rg = (if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) { xa_air_opt_kb_param_rng(fs) } else { None });
            if ((!rg.is_none()) &&
                ((head(rg) * 8) >= -9223372036854775808) &&
                ((tail(rg) * 8) <= 9223372036854775807)) {
                map_put(srng, d0, cons((head(rg) * 8), (tail(rg) * 8)))
            } else {
                srng
            }
        } else {
            srng
        }
    } else if ((op == "l.ctz") || (op == "l.clz") || (op == "l.popcnt")) {
        map_put(srng, d0, cons(0, 64))
    } else if ((op == "l.neg") && pairp(args)) {
        let old = xa_air_opt_l_dp_op_srng(head(args), srng);
        if ((!old.is_none()) &&
            (!head(old).is_none()) &&
            (!tail(old).is_none()) &&
            (head(old) > -9223372036854775808)) {
            map_put(srng, d0, cons((0 - tail(old)), (0 - head(old))))
        } else {
            srng
        }
    } else if (!(pairp(args) && pairp(tail(args)))) {
        srng
    } else if ((op == "l.add") || (op == "l.sub")) {
        let a = head(args);
        let b = nth(1, args);
        let sub_p = (op == "l.sub");
        let ta = xa_air_v_op_tag(a);
        let tb = xa_air_v_op_tag(b);
        if (al_eq(ta, sym("imm-i")) &&
            al_eq(tb, sym("imm-i")) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a)))) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b))))) {
            let v = xa_air_opt_kb_wrap(
                if al_truthy(&(sub_p)) {
                    (xa_air_v_op_arg1(a) - xa_air_v_op_arg1(b))
                } else {
                    (xa_air_v_op_arg1(a) + xa_air_v_op_arg1(b))
                }
            );
            map_put(srng, d0, cons(v, v))
        } else if (al_eq(ta, sym("var")) &&
            al_eq(tb, sym("imm-i")) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b))))) {
            let k = xa_air_v_op_arg1(b);
            let r = if (al_truthy(&(sub_p)) && (k == -9223372036854775808)) {
                None
            } else {
                xa_air_opt_l_dp_srng_shift(srng.get(xa_air_v_op_arg1(a)), (if al_truthy(&(sub_p)) { (0 - k) } else { k }))
            };
            if r.is_none() {
                srng
            } else {
                map_put(srng, d0, r)
            }
        } else if ((!al_truthy(&(sub_p))) &&
            al_eq(tb, sym("var")) &&
            al_eq(ta, sym("imm-i")) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a))))) {
            let r = xa_air_opt_l_dp_srng_shift(srng.get(xa_air_v_op_arg1(b)), xa_air_v_op_arg1(a));
            if r.is_none() {
                srng
            } else {
                map_put(srng, d0, r)
            }
        } else if (al_eq(ta, sym("var")) && al_eq(tb, sym("var"))) {
            let r = xa_air_opt_l_dp_srng_binop(sub_p, srng.get(xa_air_v_op_arg1(a)), srng.get(xa_air_v_op_arg1(b)));
            if r.is_none() {
                srng
            } else {
                map_put(srng, d0, r)
            }
        } else {
            srng
        }
    } else if (op == "l.and") {
        let a = head(args);
        let b = nth(1, args);
        let k = (if (al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(b)))) &&
            (xa_air_v_op_arg1(b) >= 0)) { xa_air_v_op_arg1(b) } else { (if (al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
            al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(a)))) &&
            (xa_air_v_op_arg1(a) >= 0)) { xa_air_v_op_arg1(a) } else { None }) });
        if k.is_none() {
            srng
        } else {
            map_put(srng, d0, cons(0, k))
        }
    } else if (op == "l.zext") {
        let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, args), valtbl));
        if (w > 0) {
            map_put(srng, d0, cons(0, (xa_air_opt_kb_pow2(w) - 1)))
        } else {
            srng
        }
    } else if (op == "l.sext") {
        let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, args), valtbl));
        if (w > 0) {
            let h = xa_air_opt_kb_pow2(al_wrap((w - 1)));
            map_put(srng, d0, cons((0 - h), (h - 1)))
        } else {
            srng
        }
    } else if ((op == "l.shl") &&
        al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) &&
        al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args)))))) {
        let k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)));
        let old = srng.get(xa_air_v_op_arg1(head(args)));
        if ((!old.is_none()) && (!head(old).is_none()) && (!tail(old).is_none()) && (k <= 62)) {
            let p2 = xa_air_opt_kb_pow2(k);
            let lo = (head(old) * p2);
            let hi = (tail(old) * p2);
            if ((lo >= -9223372036854775808) && (hi <= 9223372036854775807)) {
                map_put(srng, d0, cons(lo, hi))
            } else {
                srng
            }
        } else {
            srng
        }
    } else if ((op == "l.sar") &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) &&
        al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args)))))) {
        let k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)));
        let old = xa_air_opt_l_dp_op_srng(head(args), srng);
        let lo0 = (if ((!old.is_none()) && (!head(old).is_none())) { head(old) } else { -9223372036854775808 });
        let hi0 = (if ((!old.is_none()) && (!tail(old).is_none())) { tail(old) } else { 9223372036854775807 });
        map_put(srng, d0, cons(xa_air_dp_sar_exact(lo0, k), xa_air_dp_sar_exact(hi0, k)))
    } else if ((op == "l.shr") &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) &&
        al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args)))))) {
        let k = xa_air_opt_kb_shcount(xa_air_v_op_arg1(nth(1, args)));
        if (k >= 1) {
            let old = xa_air_opt_l_dp_op_srng(head(args), srng);
            let nn = ((!old.is_none()) && ((!head(old).is_none()) && (head(old) >= 0)));
            let nlo = (if al_truthy(&(nn)) { xa_air_opt_kb_shr(head(old), k) } else { 0 });
            let nhi = if (al_truthy(&(nn)) && (!tail(old).is_none())) {
                xa_air_opt_kb_shr(tail(old), k)
            } else {
                (xa_air_opt_kb_pow2(al_wrap((64 - k))) - 1)
            };
            map_put(srng, d0, cons(nlo, nhi))
        } else {
            srng
        }
    } else {
        srng
    }
}

/// Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil.
pub fn xa_air_opt_l_dp_eval_srng_cmp(op: Val, a: Val, b: Val, srng: Val) -> Val {
    let ra = xa_air_opt_l_dp_op_srng(a, srng);
    let rb = xa_air_opt_l_dp_op_srng(b, srng);
    if (ra.is_none() && rb.is_none()) {
        None
    } else {
        let alo = (if ra.is_none() { None } else { head(ra) });
        let ahi = (if ra.is_none() { None } else { tail(ra) });
        let blo = (if rb.is_none() { None } else { head(rb) });
        let bhi = (if rb.is_none() { None } else { tail(rb) });
        let nn = ((!alo.is_none()) && ((alo >= 0) && ((!blo.is_none()) && (blo >= 0))));
        let sop = (if (al_truthy(&(nn)) && (op == "l.ult")) { "l.lt" } else { (if (al_truthy(&(nn)) && (op == "l.ule")) { "l.le" } else { (if (al_truthy(&(nn)) && (op == "l.ugt")) { "l.gt" } else { (if (al_truthy(&(nn)) && (op == "l.uge")) { "l.ge" } else { op }) }) }) });
        if (sop == "l.lt") {
            if ((!ahi.is_none()) && (!blo.is_none()) && (ahi < blo)) {
                sym("true")
            } else if ((!alo.is_none()) && (!bhi.is_none()) && (alo >= bhi)) {
                sym("false")
            } else {
                None
            }
        } else if (sop == "l.le") {
            if ((!ahi.is_none()) && (!blo.is_none()) && (ahi <= blo)) {
                sym("true")
            } else if ((!alo.is_none()) && (!bhi.is_none()) && (alo > bhi)) {
                sym("false")
            } else {
                None
            }
        } else if (sop == "l.gt") {
            if ((!alo.is_none()) && (!bhi.is_none()) && (alo > bhi)) {
                sym("true")
            } else if ((!ahi.is_none()) && (!blo.is_none()) && (ahi <= blo)) {
                sym("false")
            } else {
                None
            }
        } else if (sop == "l.ge") {
            if ((!alo.is_none()) && (!bhi.is_none()) && (alo >= bhi)) {
                sym("true")
            } else if ((!ahi.is_none()) && (!blo.is_none()) && (ahi < blo)) {
                sym("false")
            } else {
                None
            }
        } else if ((sop == "l.eq") || (sop == "l.ne")) {
            let eqp = (sop == "l.eq");
            if ((!alo.is_none()) &&
                (!ahi.is_none()) &&
                (!blo.is_none()) &&
                (!bhi.is_none()) &&
                (alo == ahi) &&
                (blo == bhi) &&
                (alo == blo)) {
                if al_truthy(&(eqp)) {
                    sym("true")
                } else {
                    sym("false")
                }
            } else if (((!ahi.is_none()) && (!blo.is_none()) && (ahi < blo)) ||
                ((!bhi.is_none()) && (!alo.is_none()) && (bhi < alo))) {
                if al_truthy(&(eqp)) {
                    sym("false")
                } else {
                    sym("true")
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Logical negation of a comparison opcode string for false-edge refinement.
// local
fn xa_air_opt_l_dp_neg_cmp(op: Val) -> Val {
    if (op == "l.lt") {
        "l.ge"
    } else if (op == "l.ge") {
        "l.lt"
    } else if (op == "l.le") {
        "l.gt"
    } else if (op == "l.gt") {
        "l.le"
    } else if (op == "l.ult") {
        "l.uge"
    } else if (op == "l.uge") {
        "l.ult"
    } else if (op == "l.ule") {
        "l.ugt"
    } else if (op == "l.ugt") {
        "l.ule"
    } else if (op == "l.eq") {
        "l.ne"
    } else if (op == "l.ne") {
        "l.eq"
    } else {
        ""
    }
}

/// Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`.
pub fn xa_air_opt_l_dp_srng_edge(cinfo: Val, pol: Val, valtbl: Val, srng: Val) -> Val {
    let op0 = head(cinfo);
    let op = (if al_truthy(&(pol)) { op0 } else { xa_air_opt_l_dp_neg_cmp(op0) });
    let a = nth(1, cinfo);
    let b = nth(2, cinfo);
    if (!(al_truthy(&(xa_air_opt_l_dp_i64_op_p(a, valtbl))) &&
        al_truthy(&(xa_air_opt_l_dp_i64_op_p(b, valtbl))))) {
        srng
    } else {
        let ra = xa_air_opt_l_dp_op_srng(a, srng);
        let rb = xa_air_opt_l_dp_op_srng(b, srng);
        let av = if (al_eq(xa_air_v_op_tag(a), sym("var")) &&
                al_truthy(&(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(a), valtbl)))) {
            xa_air_v_op_arg1(a)
        } else {
            None
        };
        let bv = if (al_eq(xa_air_v_op_tag(b), sym("var")) &&
                al_truthy(&(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(b), valtbl)))) {
            xa_air_v_op_arg1(b)
        } else {
            None
        };
        let alo = (if ra.is_none() { None } else { head(ra) });
        let ahi = (if ra.is_none() { None } else { tail(ra) });
        let blo = (if rb.is_none() { None } else { head(rb) });
        let bhi = (if rb.is_none() { None } else { tail(rb) });
        if (op == "l.lt") {
            let s1 = if (al_truthy(&(av)) && (!bhi.is_none()) && (bhi > -9223372036854775808)) {
                xa_air_opt_l_dp_srng_tighten(srng, av, None, (bhi - 1))
            } else {
                srng
            };
            if (al_truthy(&(bv)) && (!alo.is_none()) && (alo < 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + 1), None)
            } else {
                s1
            }
        } else if (op == "l.le") {
            let s1 = if (al_truthy(&(av)) && (!bhi.is_none())) {
                xa_air_opt_l_dp_srng_tighten(srng, av, None, bhi)
            } else {
                srng
            };
            if (al_truthy(&(bv)) && (!alo.is_none())) {
                xa_air_opt_l_dp_srng_tighten(s1, bv, alo, None)
            } else {
                s1
            }
        } else if (op == "l.gt") {
            xa_air_opt_l_dp_srng_edge(vec!["l.lt", b, a], true, valtbl, srng)
        } else if (op == "l.ge") {
            xa_air_opt_l_dp_srng_edge(vec!["l.le", b, a], true, valtbl, srng)
        } else if (op == "l.ult") {
            let s1 = if (al_truthy(&(av)) &&
                    (!blo.is_none()) &&
                    (blo >= 0) &&
                    (!bhi.is_none()) &&
                    (bhi >= 1) &&
                    (bhi <= 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(srng, av, 0, (bhi - 1))
            } else {
                srng
            };
            if (al_truthy(&(bv)) &&
                (!alo.is_none()) &&
                (alo >= 0) &&
                (!blo.is_none()) &&
                (blo >= 0) &&
                (alo < 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(s1, bv, (alo + 1), None)
            } else {
                s1
            }
        } else if (op == "l.ule") {
            let s1 = if (al_truthy(&(av)) &&
                    (!blo.is_none()) &&
                    (blo >= 0) &&
                    (!bhi.is_none()) &&
                    (bhi >= 0) &&
                    (bhi <= 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(srng, av, 0, bhi)
            } else {
                srng
            };
            if (al_truthy(&(bv)) && (!alo.is_none()) && (alo >= 0) && (!blo.is_none()) && (blo >= 0)) {
                xa_air_opt_l_dp_srng_tighten(s1, bv, alo, None)
            } else {
                s1
            }
        } else if (op == "l.ugt") {
            let s1 = if (al_truthy(&(bv)) &&
                    (!alo.is_none()) &&
                    (alo >= 0) &&
                    (!ahi.is_none()) &&
                    (ahi >= 1) &&
                    (ahi <= 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(srng, bv, 0, (ahi - 1))
            } else {
                srng
            };
            if (al_truthy(&(av)) &&
                (!alo.is_none()) &&
                (alo >= 0) &&
                (!blo.is_none()) &&
                (blo >= 0) &&
                (blo < 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(s1, av, (blo + 1), None)
            } else {
                s1
            }
        } else if (op == "l.uge") {
            let s1 = if (al_truthy(&(bv)) &&
                    (!alo.is_none()) &&
                    (alo >= 0) &&
                    (!ahi.is_none()) &&
                    (ahi >= 0) &&
                    (ahi <= 9223372036854775807)) {
                xa_air_opt_l_dp_srng_tighten(srng, bv, 0, ahi)
            } else {
                srng
            };
            if (al_truthy(&(av)) && (!alo.is_none()) && (alo >= 0) && (!blo.is_none()) && (blo >= 0)) {
                xa_air_opt_l_dp_srng_tighten(s1, av, blo, None)
            } else {
                s1
            }
        } else if (op == "l.eq") {
            let s1 = if (al_truthy(&(av)) && (!rb.is_none())) {
                xa_air_opt_l_dp_srng_tighten(srng, av, blo, bhi)
            } else {
                srng
            };
            if (al_truthy(&(bv)) && (!ra.is_none())) {
                xa_air_opt_l_dp_srng_tighten(s1, bv, alo, ahi)
            } else {
                s1
            }
        } else {
            srng
        }
    }
}

/// Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`.
// local
fn xa_air_opt_l_dp_sub_key(args: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
        let k = xa_air_v_op_arg1(nth(1, args));
        if (al_truthy(&(xa_air_opt_kb_word_p(k))) && (k > -9223372036854775808)) {
            concat((0 - k).to_string(), ":", xa_air_v_op_arg1(head(args)))
        } else {
            None
        }
    } else {
        None
    }
}

/// True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge).
// local
fn xa_air_opt_l_dp_all_entry_or_be_p(ps: Val, from_b: Val, tid: Val, idom: Val) -> Val {
    if ps.is_none() {
        true
    } else if ((head(ps) == from_b) || al_truthy(&(xa_air_v_dom_p(tid, head(ps), idom)))) {
        xa_air_opt_l_dp_all_entry_or_be_p(tail(ps), from_b, tid, idom)
    } else {
        None
    }
}

/// True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`.
pub fn xa_air_opt_l_dp_loop_entry_p(from_b: Val, tid: Val, preds_m: Val, idom: Val) -> Val {
    let ps = preds_m.get(tid);
    if pairp(ps) {
        if (!(al_truthy(&(xa_air_v_dom_p(tid, from_b, idom))))) {
            xa_air_opt_l_dp_all_entry_or_be_p(ps, from_b, tid, idom)
        } else {
            None
        }
    } else {
        None
    }
}

/// Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
/// and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
pub fn xa_air_opt_l_dp_insts(insts: Vec<Val>, i: i64, n: i64, st: Val, gsubst: Val, valtbl: Val, no_tc_p: Val, blocks: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), st, gsubst, chg]
    } else {
        let lsubst = al_at(st, 0);
        let ubnd = al_at(st, 1);
        let zext32 = al_at(st, 2);
        let add1 = al_at(st, 3);
        let ptr_m = al_at(st, 4);
        let add_m = al_at(st, 5);
        let cmp_m = al_at(st, 6);
        let srng = al_at(st, 7);
        let orig = al_vec_ref(insts, i);
        let ins = xa_air_opt_l_dp_subst_inst(orig, gsubst, lsubst);
        let sub_chg = (if al_truthy(&(chg)) { chg } else { (!(al_eq(orig, ins))) });
        let dsts = xa_air_inst_dsts(ins);
        let one = (pairp(dsts) && tail(dsts).is_none());
        let d0 = (if al_truthy(&(one)) { xa_air_v_dst_name(head(dsts)) } else { None });
        let dty0 = (if al_truthy(&(one)) { xa_air_v_dst_type(head(dsts)) } else { "" });
        let dty = (if stringp(dty0) { dty0 } else { dty0.to_string() });
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        let attrs = xa_air_inst_attrs(ins);
        let facts = xa_air_inst_facts(ins);
        let has_ptr = (ptr_m.len() > 0);
        let has_add = (add_m.len() > 0);
        let keep_ptr = if (al_truthy(&(has_ptr)) || al_truthy(&(has_add))) {
            xa_air_opt_l_dp_noncall_nogc_p(op, attrs)
        } else {
            true
        };
        let keep_add = if al_truthy(&(keep_ptr)) {
            keep_ptr
        } else {
            (if al_truthy(&(no_tc_p)) { xa_air_opt_l_dp_nogc_call_p(op, attrs) } else { None })
        };
        let ptr_m0 = (if ((!al_truthy(&(has_ptr))) || al_truthy(&(keep_ptr))) { ptr_m } else { HashMap::new() });
        let add_m0 = (if ((!al_truthy(&(has_add))) || al_truthy(&(keep_add))) { add_m } else { HashMap::new() });
        let srng1 = if (al_truthy(&(one)) && (dty == "i64")) {
            xa_air_opt_l_dp_srng_inst(d0, op, args, valtbl, srng)
        } else {
            srng
        };
        let dp_ex = if (al_truthy(&(one)) && (dty == "i64")) {
            xa_air_opt_dp_track_i64(d0, op, args, valtbl, ptr_m0, srng1)
        } else {
            None
        };
        let ptr_m1 = (if dp_ex.is_none() { ptr_m0 } else { head(dp_ex) });
        let srng2 = (if dp_ex.is_none() { srng1 } else { tail(dp_ex) });
        let keep_acc = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
        if (al_truthy(&(one)) &&
            (op == "l.i64.to.ptr") &&
            (dty == "ptr") &&
            facts.is_none() &&
            attrs.is_none() &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
            let pk = concat("pfi:", xa_air_v_op_arg1(head(args)));
            let hit = ptr_m1.get(pk);
            if (!hit.is_none()) {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng], map_put(gsubst, d0, vec![sym("var"), hit]), valtbl, no_tc_p, blocks, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, map_put(ptr_m1, pk, d0), add_m0, cmp_m, srng], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            }
        } else if (al_truthy(&(one)) &&
            (op == "l.ptr.add") &&
            (dty == "ptr") &&
            facts.is_none() &&
            attrs.is_none()) {
            let pk = xa_air_opt_l_dp_ptr_key(args);
            let hit = (if pk.is_none() { None } else { ptr_m1.get(pk) });
            if (!hit.is_none()) {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng], map_put(gsubst, d0, vec![sym("var"), hit]), valtbl, no_tc_p, blocks, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![
                    lsubst,
                    ubnd,
                    zext32,
                    add1,
                    (if pk.is_none() { ptr_m1 } else { map_put(ptr_m1, pk, d0) }),
                    add_m0,
                    cmp_m,
                    srng
                ], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            }
        } else if (al_truthy(&(one)) &&
            ((op == "l.add") || (op == "l.sub")) &&
            (dty == "i64") &&
            facts.is_none() &&
            attrs.is_none()) {
            let ak = (if (op == "l.add") { xa_air_opt_l_dp_add_key(args) } else { xa_air_opt_l_dp_sub_key(args) });
            let hit = (if ak.is_none() { None } else { add_m0.get(ak) });
            if (!hit.is_none()) {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2], map_put(gsubst, d0, vec![sym("var"), hit]), valtbl, no_tc_p, blocks, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else {
                let am = if (op == "l.add") {
                    xa_air_opt_l_dp_add_meta(d0, args, ubnd, zext32, add1)
                } else {
                    cons(ubnd, add1)
                };
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![
                    lsubst,
                    head(am),
                    zext32,
                    tail(am),
                    ptr_m1,
                    (if ak.is_none() { add_m0 } else { map_put(add_m0, ak, d0) }),
                    cmp_m,
                    srng2
                ], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            }
        } else if (al_truthy(&(one)) &&
            (dty == "i64") &&
            al_truthy(&(xa_air_opt_l_dp_u32_op_p(op, args, valtbl)))) {
            xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, map_put(zext32, d0, true), add1, ptr_m1, add_m0, cmp_m, srng2], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        } else if (al_truthy(&(one)) && (dty == "b1") && pairp(args) && pairp(tail(args))) {
            let a0 = head(args);
            let a1 = nth(1, args);
            let ub_hit = if (ubnd.len() > 0) {
                if ((op == "l.ugt") || (op == "l.ule")) {
                    if al_eq(xa_air_v_op_tag(a0), sym("var")) {
                        if al_eq(xa_air_v_op_tag(a1), sym("imm-i")) {
                            {
                                let u = ubnd.get(xa_air_v_op_arg1(a0));
                                let m = xa_air_v_op_arg1(a1);
                                ((!u.is_none()) && (numberp(m) && ((!f64p(m)) && (m >= u))))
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
            let i64_cmp = if (!al_truthy(&(ub_hit))) {
                if attrs.is_none() {
                    if al_truthy(&(xa_air_opt_l_cmp_op_p(op))) {
                        if al_truthy(&(xa_air_opt_l_dp_i64_op_p(a0, valtbl))) {
                            xa_air_opt_l_dp_i64_op_p(a1, valtbl)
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
            let sev0 = if (al_truthy(&(i64_cmp)) &&
                    ((srng.len() > 0) ||
                        (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) && al_eq(xa_air_v_op_tag(a1), sym("imm-i"))))) {
                xa_air_opt_l_dp_eval_srng_cmp(op, a0, a1, srng)
            } else {
                None
            };
            let sev = if (sev0.is_none() &&
                    al_truthy(&(i64_cmp)) &&
                    (op == "l.ult") &&
                    (srng.len() > 0) &&
                    al_truthy(&(xa_air_dp_ult_nonneg_add_p(a0, a1, srng, blocks, valtbl)))) {
                sym("false")
            } else {
                sev0
            };
            let shl3_rw = if (al_truthy(&(ub_hit)) || (!sev.is_none())) {
                None
            } else {
                xa_air_opt_dp_cmp_shl3(op, a0, a1, attrs, ptr_m1, blocks)
            };
            if al_truthy(&(ub_hit)) {
                let truth = (op == "l.ule");
                let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth);
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![
                    lsubst,
                    ubnd,
                    zext32,
                    add1,
                    ptr_m1,
                    add_m0,
                    map_put(cmp_m, d0, cons(sym("const"), truth)),
                    srng
                ], gsubst, valtbl, no_tc_p, blocks, cons(nins, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else if (!sev.is_none()) {
                let truth = al_eq(sev, sym("true"));
                let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, truth);
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![
                    lsubst,
                    ubnd,
                    zext32,
                    add1,
                    ptr_m1,
                    add_m0,
                    map_put(cmp_m, d0, cons(sym("const"), truth)),
                    srng
                ], gsubst, valtbl, no_tc_p, blocks, cons(nins, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else if (!shl3_rw.is_none()) {
                let nins = xa_air_mk_inst(
                    dsts,
                    nth(0, shl3_rw),
                    vec![nth(1, shl3_rw), nth(2, shl3_rw)],
                    facts,
                    xa_air_inst_src(ins),
                    None
                );
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, shl3_rw), srng], gsubst, valtbl, no_tc_p, blocks, cons(nins, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else if ((add1.len() > 0) &&
                ((op == "l.ge") || (op == "l.lt")) &&
                attrs.is_none() &&
                al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                add1.contains_key(xa_air_v_op_arg1(a1))) {
                let yv = add1.get(xa_air_v_op_arg1(a1));
                let nop = (if (op == "l.ge") { "l.gt" } else { "l.le" });
                let nins = xa_air_mk_inst(dsts, nop, vec![a0, vec![sym("var"), yv]], facts, xa_air_inst_src(ins), attrs);
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![
                    lsubst,
                    ubnd,
                    zext32,
                    add1,
                    ptr_m1,
                    add_m0,
                    map_put(cmp_m, d0, vec![nop, a0, vec![sym("var"), yv]]),
                    srng
                ], gsubst, valtbl, no_tc_p, blocks, cons(nins, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else if al_truthy(&(i64_cmp)) {
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, map_put(cmp_m, d0, vec![op, a0, a1]), srng], gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            } else {
                let st1 = if (al_eq(ptr_m1, ptr_m) && al_eq(add_m0, add_m) && al_eq(srng2, srng)) {
                    st
                } else {
                    vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2]
                };
                xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, st1, gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
            }
        } else {
            let st1 = if (al_eq(ptr_m1, ptr_m) && al_eq(add_m0, add_m) && al_eq(srng2, srng)) {
                st
            } else {
                vec![lsubst, ubnd, zext32, add1, ptr_m1, add_m0, cmp_m, srng2]
            };
            xa_air_opt_l_dp_insts(insts, al_wrap((i + 1)), n, st1, gsubst, valtbl, no_tc_p, blocks, keep_acc, sub_chg)
        }
    }
}

/// Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments.
pub fn xa_air_opt_l_dp_subst_bref(bref: Val, from: Val, rep: Val) -> Val {
    if (from.is_none() ||
        (!(al_eq(xa_air_v_op_tag(bref), sym("blk-ref")))) ||
        xa_air_v_op_arg2(bref).is_none()) {
        bref
    } else {
        let sm = map_put(HashMap::new(), from, rep);
        let oargs = xa_air_v_op_arg2(bref);
        let nargs = xa_air_opt_subst_ops(oargs, sm, None);
        if (nargs == oargs) {
            bref
        } else {
            vec![sym("blk-ref"), xa_air_v_op_arg1(bref), nargs]
        }
    }
}

/// Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
/// or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
pub fn xa_air_opt_l_dp_push_edge(from_b: Val, bref: Val, cfg: Val, st: Val, in_m: Val) -> Val {
    let blocks = al_at(cfg, 0);
    let blkidx = al_at(cfg, 1);
    let pred_cnt = al_at(cfg, 2);
    let preds_m = al_at(cfg, 3);
    let idom = al_at(cfg, 4);
    let has_hnd = al_at(cfg, 7);
    let tname = xa_air_v_op_arg1(bref);
    let tid = blkidx.get(tname);
    let pc = (if tid.is_none() { None } else { pred_cnt.get(tid) });
    if ((!pc.is_none()) && (pc == 1)) {
        let ps = xa_air_blk_params(al_vec_ref(blocks, tid));
        let ea = xa_air_v_op_arg2(bref);
        let st1 = if (pairp(ps) && pairp(ea)) {
            vec_set(st, 7, xa_air_opt_l_dp_bind_params(ps, ea, al_at(st, 7), al_at(st, 7)))
        } else {
            st
        };
        map_put(in_m, tid, st1)
    } else if ((!al_truthy(&(has_hnd))) &&
        (!tid.is_none()) &&
        (tid > 0) &&
        (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_vec_ref(blocks, tid)), "handler"))))) &&
        al_truthy(&(xa_air_opt_l_dp_loop_entry_p(from_b, tid, preds_m, idom)))) {
        let pst = xa_air_opt_l_dp_pure_st(st, al_at(cfg, 9));
        let lsrng = xa_air_opt_l_dp_loop_srng(from_b, tid, cfg, al_at(pst, 7), al_at(pst, 6));
        map_put(in_m, tid, vec_set(pst, 7, lsrng))
    } else {
        in_m
    }
}

/// Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
/// and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
pub fn xa_air_opt_l_dp_term(from_b: Val, term0: Val, st: Val, gsubst: Val, cfg: Val, in_m: Val) -> Val {
    if term0.is_none() {
        vec![term0, in_m, None]
    } else {
        let lsubst = al_at(st, 0);
        let srng = al_at(st, 7);
        let valtbl = al_at(cfg, 5);
        let rpo_pos = al_at(cfg, 6);
        let term = xa_air_opt_l_dp_subst_term(term0, gsubst, lsubst);
        let op = xa_air_term_op(term).to_string();
        let args = xa_air_term_args(term);
        let tchg0 = (!(al_eq(term, term0)));
        if ((op == "jump") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref"))) {
            vec![term, xa_air_opt_l_dp_push_edge(from_b, head(args), cfg, st, in_m), tchg0]
        } else if ((op == "br") &&
            pairp(args) &&
            pairp(tail(args)) &&
            pairp(tail(tail(args))) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("blk-ref"))) {
            let cn = xa_air_v_op_arg1(head(args));
            let cinfo = (al_at(st, 6)).get(cn);
            let tref = nth(1, args);
            let fref = nth(2, args);
            let tn = xa_air_v_op_arg1(tref);
            let fn_ = xa_air_v_op_arg1(fref);
            if (pairp(cinfo) && al_eq(head(cinfo), sym("const"))) {
                let picked = (if al_truthy(&(tail(cinfo))) { tref } else { fref });
                let nt = xa_air_mk_term("jump", vec![picked], xa_air_term_src(term), xa_air_term_attrs(term));
                vec![nt, xa_air_opt_l_dp_push_edge(from_b, picked, cfg, st, in_m), true]
            } else if (tn == fn_) {
                if (xa_air_v_op_arg2(tref) == xa_air_v_op_arg2(fref)) {
                    let nt = xa_air_mk_term("jump", vec![tref], xa_air_term_src(term), xa_air_term_attrs(term));
                    vec![nt, xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m), true]
                } else {
                    vec![term, xa_air_opt_l_dp_push_edge(from_b, vec![sym("blk-ref"), tn, None], cfg, st, in_m), tchg0]
                }
            } else if (pairp(cinfo) && ((head(cinfo) == "l.eq") || (head(cinfo) == "l.ne"))) {
                let eq_on_true = (head(cinfo) == "l.eq");
                let ep = xa_air_opt_l_dp_eq_pair(nth(1, cinfo), nth(2, cinfo), valtbl, rpo_pos);
                let sr_t = xa_air_opt_l_dp_srng_edge(cinfo, true, valtbl, srng);
                let sr_f = xa_air_opt_l_dp_srng_edge(cinfo, None, valtbl, srng);
                let pm104 = xa_air_opt_dp_sub104_edge(cinfo, al_at(st, 4));
                let st_t0 = {
                    let s0 = vec_set(st, 7, sr_t);
                    if (al_truthy(&(eq_on_true)) && (!(al_eq(pm104, al_at(st, 4))))) {
                        vec_set(s0, 4, pm104)
                    } else {
                        s0
                    }
                };
                let st_f0 = {
                    let s0 = vec_set(st, 7, sr_f);
                    if ((!al_truthy(&(eq_on_true))) && (!(al_eq(pm104, al_at(st, 4))))) {
                        vec_set(s0, 4, pm104)
                    } else {
                        s0
                    }
                };
                let st_t = if (al_truthy(&(eq_on_true)) && (!ep.is_none())) {
                    vec_set(st_t0, 0, map_put(lsubst, head(ep), tail(ep)))
                } else {
                    st_t0
                };
                let st_f = if ((!al_truthy(&(eq_on_true))) && (!ep.is_none())) {
                    vec_set(st_f0, 0, map_put(lsubst, head(ep), tail(ep)))
                } else {
                    st_f0
                };
                let ntref = if (al_truthy(&(eq_on_true)) && (!ep.is_none())) {
                    xa_air_opt_l_dp_subst_bref(tref, head(ep), tail(ep))
                } else {
                    tref
                };
                let nfref = if ((!al_truthy(&(eq_on_true))) && (!ep.is_none())) {
                    xa_air_opt_l_dp_subst_bref(fref, head(ep), tail(ep))
                } else {
                    fref
                };
                let nt = if (al_eq(ntref, tref) && al_eq(nfref, fref)) {
                    term
                } else {
                    xa_air_mk_term("br", vec![head(args), ntref, nfref], xa_air_term_src(term), xa_air_term_attrs(term))
                };
                let in1 = xa_air_opt_l_dp_push_edge(from_b, ntref, cfg, st_t, in_m);
                let in2 = xa_air_opt_l_dp_push_edge(from_b, nfref, cfg, st_f, in1);
                vec![nt, in2, (if al_truthy(&(tchg0)) { tchg0 } else { (!(al_eq(nt, term))) })]
            } else if pairp(cinfo) {
                let sr_t = xa_air_opt_l_dp_srng_edge(cinfo, true, valtbl, srng);
                let sr_f = xa_air_opt_l_dp_srng_edge(cinfo, None, valtbl, srng);
                let ub_t = if (((head(cinfo) == "l.ult") || (head(cinfo) == "l.ule")) &&
                        al_eq(xa_air_v_op_tag(nth(1, cinfo)), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(2, cinfo)), sym("imm-i")) &&
                        al_truthy(&(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(nth(1, cinfo)), valtbl)))) {
                    {
                        let vn = xa_air_v_op_arg1(nth(1, cinfo));
                        let k = xa_air_v_op_arg1(nth(2, cinfo));
                        let u = (if ((head(cinfo) == "l.ult") && numberp(k) && (!f64p(k)) && (k >= 1) && (k <= 4294967295)) { (k - 1) } else { (if ((head(cinfo) == "l.ule") && numberp(k) && (!f64p(k)) && (k >= 0) && (k <= 4294967294)) { k } else { -1 }) });
                        if (u >= 0) {
                            map_put(al_at(st, 1), vn, u)
                        } else {
                            al_at(st, 1)
                        }
                    }
                } else {
                    al_at(st, 1)
                };
                let st_t = vec![al_at(st, 0), ub_t, al_at(st, 2), al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 6), sr_t];
                let st_f = vec_set(st, 7, sr_f);
                let in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st_t, in_m);
                let in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st_f, in1);
                vec![term, in2, tchg0]
            } else {
                let in1 = xa_air_opt_l_dp_push_edge(from_b, tref, cfg, st, in_m);
                let in2 = xa_air_opt_l_dp_push_edge(from_b, fref, cfg, st, in1);
                vec![term, in2, tchg0]
            }
        } else {
            vec![term, in_m, tchg0]
        }
    }
}

/// RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance.
pub fn xa_air_opt_l_dp_rpo(rpo: Val, cfg: Val, in_m: Val, exit_m: Val, gsubst: Val, edits: Val, cfg_chg: Val) -> Val {
    if rpo.is_none() {
        vec![edits, cfg_chg]
    } else {
        let b = head(rpo);
        let blocks = al_at(cfg, 0);
        let idom = al_at(cfg, 4);
        let valtbl = al_at(cfg, 5);
        let no_tc_p = al_at(cfg, 8);
        let blk = al_vec_ref(blocks, b);
        let st00 = in_m.get(b);
        let st0 = (if (!st00.is_none()) { st00 } else { (if ((b > 0) &&
            (!(al_truthy(&(al_at(cfg, 7))))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))))) { {
            let id = idom.get(b);
            let pst = (if id.is_none() { None } else { exit_m.get(id) });
            if pst.is_none() {
                xa_air_opt_l_dp_empty_st()
            } else {
                xa_air_opt_l_dp_pure_st(pst, al_at(cfg, 9))
            }
        } } else { xa_air_opt_l_dp_empty_st() }) });
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_opt_l_dp_insts(insts, 0, insts.len(), st0, gsubst, valtbl, no_tc_p, blocks, None, None);
        let st1 = nth(1, ir);
        let gsubst1 = nth(2, ir);
        let tr = xa_air_opt_l_dp_term(b, xa_air_blk_term(blk), st1, gsubst1, cfg, in_m);
        let bchg = al_or(nth(3, ir), || nth(2, tr));
        let nt = nth(0, tr);
        let fc = (
            (!xa_air_blk_term(blk).is_none()) &&
            (!(xa_air_term_op(xa_air_blk_term(blk)).to_string() == xa_air_term_op(nt).to_string()))
        );
        let nedits = if al_truthy(&(bchg)) {
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nt,
                xa_air_blk_attrs(blk)
            ))
        } else {
            edits
        };
        xa_air_opt_l_dp_rpo(tail(rpo), cfg, nth(1, tr), map_put(exit_m, b, st1), gsubst1, nedits, (if al_truthy(&(cfg_chg)) { cfg_chg } else { fc }))
    }
}

/// AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`).
pub fn xa_air_opt_l_dom_prop_fn(fn_: Val) -> Val {
    let attrs = xa_air_fn_attrs(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((nb == 0) ||
        ((nb == 1) && (xa_air_blk_insts(blocks[0]).len() < 2)) ||
        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-opt"))) ||
            al_truthy(&(xa_air_v_has_attr_p(attrs, "no-tc"))) ||
            al_truthy(&(xa_air_v_has_attr_p(attrs, "noguard")))))) {
        fn_
    } else {
        let blkidx = xa_air_fn_blkidx(fn_);
        let valtbl = xa_air_fn_valtbl(fn_);
        let has_hnd = (if (nb <= 1) { None } else { xa_air_opt_has_handler_p(blocks, 0, nb) });
        let pri = if (nb <= 1) {
            vec![HashMap::new(), vec![0], map_put(HashMap::new(), 0, 0)]
        } else {
            xa_air_opt_blks_pri(blocks, blkidx)
        };
        let preds_m = nth(0, pri);
        let rpo = nth(1, pri);
        let idom = nth(2, pri);
        let rpo_pos = xa_air_opt_build_rpo_num(rpo, 0, HashMap::new());
        let pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, blkidx, HashMap::new());
        let no_tc_p = xa_air_v_has_attr_p(attrs, "no-tc");
        let nogc_notc_p = (if al_truthy(&(no_tc_p)) { xa_air_opt_l_dp_fn_nogc_p(blocks, 0, nb) } else { None });
        let cfg = vec![blocks, blkidx, pred_cnt, preds_m, idom, valtbl, rpo_pos, has_hnd, no_tc_p, nogc_notc_p];
        let res = xa_air_opt_l_dp_rpo(rpo, cfg, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None);
        let edits = nth(0, res);
        if (edits.len() == 0) {
            fn_
        } else {
            let nfn = xa_air_opt_rebuild_fn_bi(fn_, xa_air_opt_h_merge_blks(blocks, 0, nb, edits, None), blkidx);
            if al_truthy(&(nth(1, res))) {
                xa_air_opt_l_cfg_dce(nfn)
            } else {
                nfn
            }
        }
    }
}

