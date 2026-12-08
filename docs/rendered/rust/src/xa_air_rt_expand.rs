// [Alien pure view (rust) | 210 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Returns true if form x is a proper list of exact length n.
pub fn xa_air_rt_s_form_p(x: Val, n: Val) -> Val {
    if pairp(x) {
        (if al_truthy(&(xa_air_proper_list_p(x))) { (xa_list_len(x) == n) } else { None })
    } else {
        None
    }
}

/// Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names.
pub fn xa_air_rt_s_name(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        let s = symbol_to_string(x);
        if (s.len() == 0) {
            panic!("{}", "Alien-S: empty identifier");
        } else if ((s.len() >= 5) &&
            ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-")) {
            panic!("{}", "Alien-S: names beginning with xa-s- are reserved");
        } else {
            s
        }
    } else {
        panic!("{}", "Alien-S: expected an identifier");
    }
}

/// Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names.
pub fn xa_air_rt_s_binding(x: Val, env: Val) -> Val {
    let nm = xa_air_rt_s_name(x);
    let entry = xa_sb_get(nm, env);
    if entry.is_none() {
        panic!("{}", concat("Alien-S: unbound name ", nm));
    } else {
        tail(entry)
    }
}

/// Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals.
pub fn xa_air_rt_s_slice(x: Val, env: Val) -> Val {
    let b = xa_air_rt_s_binding(x, env);
    if pairp(b) {
        b
    } else {
        panic!("{}", "Alien-S: expected a (slice u8) parameter");
    }
}

/// Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars.
pub fn xa_air_rt_s_mut_slice(x: Val, env: Val) -> Val {
    let b = xa_air_rt_s_binding(x, env);
    if (pairp(b) && al_truthy(&(nth(2, b)))) {
        b
    } else {
        panic!("{}", "Alien-S: put! requires a (slice u8 mut) parameter");
    }
}

/// Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds.
pub fn xa_air_rt_s_params(ps: Val, env: Val, abi_rev: Val, ptr_rev: Val) -> Val {
    if ps.is_none() {
        vec![env, reverse(abi_rev), reverse(ptr_rev)]
    } else {
        let p = head(ps);
        let valid = if al_truthy(&(xa_air_rt_s_form_p(p, 2))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name type) parameter")
        };
        let nm = xa_air_rt_s_name(head(p));
        let ty = nth(1, p);
        if (!(xa_sb_get(nm, env)).is_none()) {
            panic!("{}", concat("Alien-S: duplicate parameter ", nm));
        } else if al_eq(ty, sym("i64")) {
            xa_air_rt_s_params(tail(ps), xa_sb_put(nm, sym("i64"), env), cons(p, abi_rev), ptr_rev)
        } else if ((ty == vec![sym("slice"), sym("u8")]) || (ty == vec![sym("slice"), sym("u8"), sym("mut")])) {
            let base = string_to_symbol(concat("xa-s-base-", nm));
            let len_2 = string_to_symbol(concat("xa-s-len-", nm));
            let ptr = string_to_symbol(concat("xa-s-ptr-", nm));
            let mut_ = (ty == vec![sym("slice"), sym("u8"), sym("mut")]);
            xa_air_rt_s_params(tail(ps), xa_sb_put(nm, vec![ptr, len_2, mut_, base], env), cons(vec![len_2, sym("i64")], cons(vec![base, sym("i64")], abi_rev)), cons(vec![ptr, sym("ptr"), vec![sym("i64->ptr"), base]], ptr_rev))
        } else {
            panic!("{}", "Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter");
        }
    }
}

/// Atom naming the constant zero in bounds facts.
pub fn xa_air_rt_s_zero() -> Val {
    "xa-s-zero"
}

/// Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry.
pub fn xa_air_rt_s_small_p(k: Val) -> Val {
    (numberp(k) && ((!f64p(k)) && ((k >= -2147483648) && (k <= 2147483647))))
}

/// Records the tightest fact per pair. Bounds relative to zero may describe the entire signed range.
pub fn xa_air_rt_s_fact_add(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_small_p(c))) ||
        (((a == xa_air_rt_s_zero()) || (b == xa_air_rt_s_zero())) &&
            (c >= -9223372036854775808) &&
            (c <= 9223372036854775808i128)))) {
        fs
    } else if ((a == b) && (c >= 0)) {
        fs
    } else {
        xa_air_rt_s_fact_add_loop(fs, fs, a, b, c, None)
    }
}

/// Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends.
pub fn xa_air_rt_s_fact_add_loop(fs: Val, xs: Val, a: Val, b: Val, c: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(vec![a, b, c], fs)
    } else if ((nth(0, head(xs)) == a) && (nth(1, head(xs)) == b)) {
        if (nth(2, head(xs)) <= c) {
            fs
        } else {
            xa_rev_prepend(acc, cons(vec![a, b, c], tail(xs)))
        }
    } else {
        xa_air_rt_s_fact_add_loop(fs, tail(xs), a, b, c, cons(head(xs), acc))
    }
}

/// Records every fact of xs into fs.
pub fn xa_air_rt_s_fact_add_all(fs: Val, xs: Val) -> Val {
    if xs.is_none() {
        fs
    } else {
        xa_air_rt_s_fact_add_all(xa_air_rt_s_fact_add(fs, nth(0, head(xs)), nth(1, head(xs)), nth(2, head(xs))), tail(xs))
    }
}

/// One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist).
pub fn xa_air_rt_s_relax(cs: Val, dist: Val, changed: Val) -> Val {
    if cs.is_none() {
        cons(changed, dist)
    } else {
        let c = head(cs);
        let db = xa_sb_get_val(nth(1, c), dist);
        if db.is_none() {
            xa_air_rt_s_relax(tail(cs), dist, changed)
        } else {
            let nd = (db + nth(2, c));
            let da = xa_sb_get_val(nth(0, c), dist);
            if (da.is_none() || (nd < da)) {
                xa_air_rt_s_relax(tail(cs), xa_sb_put(nth(0, c), nd, dist), true)
            } else {
                xa_air_rt_s_relax(tail(cs), dist, changed)
            }
        }
    }
}

/// Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts).
pub fn xa_air_rt_s_dists_loop(fs: Val, dist: Val, rounds: Val) -> Val {
    let r = xa_air_rt_s_relax(fs, dist, None);
    if head(r).is_none() {
        tail(r)
    } else if (rounds <= 0) {
        None
    } else {
        xa_air_rt_s_dists_loop(fs, tail(r), al_wrap((rounds - 1)))
    }
}

/// Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict.
pub fn xa_air_rt_s_dists(fs: Val, src: Val) -> Val {
    xa_air_rt_s_dists_loop(fs, xa_sb_put(src, 0, HashMap::new()), xa_list_len(fs))
}

/// Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory.
pub fn xa_air_rt_s_bound(fs: Val, a: Val, b: Val) -> Val {
    if (a == b) {
        0
    } else {
        let d = xa_air_rt_s_dists(fs, b);
        if d.is_none() {
            None
        } else {
            xa_sb_get_val(a, d)
        }
    }
}

/// Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search).
pub fn xa_air_rt_s_direct_p(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if fs.is_none() {
        None
    } else if ((nth(0, head(fs)) == a) && (nth(1, head(fs)) == b) && (nth(2, head(fs)) <= c)) {
        true
    } else {
        xa_air_rt_s_direct_p(tail(fs), a, b, c)
    }
}

/// Returns true if a - b <= c follows from fs.
pub fn xa_air_rt_s_prove(fs: Val, a: Val, b: Val, c: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_direct_p(fs, a, b, c))) {
        true
    } else {
        let k = xa_air_rt_s_bound(fs, a, b);
        ((!k.is_none()) && (k <= c))
    }
}

/// Reverses every fact edge, so distances from x give bounds of x - y instead of y - x.
pub fn xa_air_rt_s_rev(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        xa_air_rt_s_rev(tail(fs), cons(vec![nth(1, head(fs)), nth(0, head(fs)), nth(2, head(fs))], acc))
    }
}

/// Collects the distinct atoms mentioned by fs onto acc.
pub fn xa_air_rt_s_atoms(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let a = nth(0, head(fs));
        let b = nth(1, head(fs));
        let acc1 = (if al_truthy(&(xa_air_rt_in_list_p(a, acc))) { acc } else { cons(a, acc) });
        xa_air_rt_s_atoms(tail(fs), (if al_truthy(&(xa_air_rt_in_list_p(b, acc1))) { acc1 } else { cons(b, acc1) }))
    }
}

/// Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph.
pub fn xa_air_rt_s_src_edges(atoms: Val, src: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        xa_air_rt_s_src_edges(tail(atoms), src, cons(vec![head(atoms), src, 0], acc))
    }
}

/// Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point).
pub fn xa_air_rt_s_feasible_p(fs: Val) -> Val {
    (!(xa_air_rt_s_dists(xa_air_rt_s_src_edges(xa_air_rt_s_atoms(fs, None), "xa-s-src", fs), "xa-s-src")).is_none())
}

/// Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
/// (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
/// contradiction without mentioning x.
pub fn xa_air_rt_s_split(fs: Val, x: Val, ins: Val, outs: Val, rest: Val) -> Val {
    if fs.is_none() {
        vec![ins, outs, rest]
    } else if ((nth(0, head(fs)) == x) && (nth(1, head(fs)) == x)) {
        xa_air_rt_s_split(tail(fs), x, ins, outs, cons(vec![xa_air_rt_s_zero(), xa_air_rt_s_zero(), nth(2, head(fs))], rest))
    } else if (nth(1, head(fs)) == x) {
        xa_air_rt_s_split(tail(fs), x, cons(head(fs), ins), outs, rest)
    } else if (nth(0, head(fs)) == x) {
        xa_air_rt_s_split(tail(fs), x, ins, cons(head(fs), outs), rest)
    } else {
        xa_air_rt_s_split(tail(fs), x, ins, outs, cons(head(fs), rest))
    }
}

/// Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2.
pub fn xa_air_rt_s_elim_pair(in_: Val, outs: Val, fs: Val) -> Val {
    if outs.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_pair(in_, tail(outs), xa_air_rt_s_fact_add(fs, nth(0, in_), nth(1, head(outs)), (nth(2, in_) + nth(2, head(outs)))))
    }
}

/// Combines every (u x c1) fact with every (x v c2) fact.
pub fn xa_air_rt_s_elim_ins(ins: Val, outs: Val, fs: Val) -> Val {
    if ins.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_ins(tail(ins), outs, xa_air_rt_s_elim_pair(head(ins), outs, fs))
    }
}

/// True when string s[i..end-1] consists of one or more ASCII digits.
pub fn xa_air_rt_s_digits_p(s: Val, i: Val, end: Val) -> Val {
    if (i >= end) {
        true
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_air_rt_s_digits_p(s, al_wrap((i + 1)), end)
        } else {
            None
        }
    }
}

/// True when atom a is a derived `xa-s-sar-<k>-<len-nm>` atom for slice length atom `len-nm`.
pub fn xa_air_rt_s_sar_of_len_p(a: Val, len_nm: Val) -> Val {
    let slen = (1 + len_nm.len());
    let alen = a.len();
    if (alen > (9 + slen)) {
        if ((&a[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-sar-") {
            if ((&a[(alen - slen)..alen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == concat("-", len_nm)) {
                xa_air_rt_s_digits_p(a, 9, (alen - slen))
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

/// Collects all derived `xa-s-sar-<k>-<len-nm>` atoms present in `atoms`.
pub fn xa_air_rt_s_sar_atoms_for(atoms: Val, len_nm: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        let a = head(atoms);
        xa_air_rt_s_sar_atoms_for(tail(atoms), len_nm, (if al_truthy(&(xa_air_rt_s_sar_of_len_p(a, len_nm))) { cons(a, acc) } else { acc }))
    }
}

/// Forgets a single atom x while keeping every implied fact between other atoms (Fourier-Motzkin elimination).
pub fn xa_air_rt_s_elim_one(fs: Val, x: Val) -> Val {
    let sp = xa_air_rt_s_split(fs, x, None, None, None);
    xa_air_rt_s_elim_ins(nth(0, sp), nth(1, sp), nth(2, sp))
}

/// Eliminates each atom in xs using single-atom Fourier-Motzkin elimination.
pub fn xa_air_rt_s_elim_ones(fs: Val, xs: Val) -> Val {
    if xs.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_ones(xa_air_rt_s_elim_one(fs, head(xs)), tail(xs))
    }
}

/// Forgets derived MMIO base-alignment atoms (`xa-s-al4-<len-nm>`, `xa-s-al8-<len-nm>`) for slice length `len-nm`.
pub fn xa_air_rt_s_elim_mmio_align(fs: Val, len_nm: Val) -> Val {
    xa_air_rt_s_elim_ones(fs, vec![concat("xa-s-al4-", len_nm), concat("xa-s-al8-", len_nm)])
}

/// Forgets atom x (and any derived `xa-s-sar-*-<x>` and MMIO-alignment atoms when x is a slice length), keeping implied facts.
pub fn xa_air_rt_s_elim(fs: Val, x: Val) -> Val {
    let fs1 = xa_air_rt_s_elim_one(fs, x);
    if ((x.len() >= 9) &&
        ((&x[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-len-")) {
        xa_air_rt_s_elim_mmio_align(xa_air_rt_s_elim_ones(fs1, xa_air_rt_s_sar_atoms_for(xa_air_rt_s_atoms(fs1, None), x, None)), x)
    } else {
        fs1
    }
}

/// Eliminates every atom named in xs.
pub fn xa_air_rt_s_elim_all(fs: Val, xs: Val) -> Val {
    if xs.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_all(xa_air_rt_s_elim(fs, head(xs)), tail(xs))
    }
}

/// Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
/// (x x c) is unchanged by the shift.
pub fn xa_air_rt_s_shift(fs: Val, x: Val, k: Val, acc: Val) -> Val {
    if fs.is_none() {
        acc
    } else {
        let f = head(fs);
        let a = nth(0, f);
        let b = nth(1, f);
        let c = nth(2, f);
        xa_air_rt_s_shift(tail(fs), x, k, (if ((a == x) && (b == x)) { xa_air_rt_s_fact_add(acc, a, b, c) } else { (if (a == x) { xa_air_rt_s_fact_add(acc, a, b, (c + k)) } else { (if (b == x) { xa_air_rt_s_fact_add(acc, a, b, (c - k)) } else { xa_air_rt_s_fact_add(acc, a, b, c) }) }) }))
    }
}

/// Returns the larger of two bounds.
pub fn xa_air_rt_s_max(a: Val, b: Val) -> Val {
    if (a > b) {
        a
    } else {
        b
    }
}

/// Adds the join of both paths' bounds of each a - src (a in atoms) to acc.
pub fn xa_air_rt_s_join_dst(atoms: Val, src: Val, d1: Val, d2: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        let a = head(atoms);
        let e1 = (if (d1.is_none() || (a == src)) { None } else { xa_sb_get_val(a, d1) });
        let e2 = (if (d2.is_none() || (a == src)) { None } else { xa_sb_get_val(a, d2) });
        xa_air_rt_s_join_dst(tail(atoms), src, d1, d2, if (e1.is_none() || e2.is_none()) {
            acc
        } else {
            xa_air_rt_s_fact_add(acc, a, src, xa_air_rt_s_max(e1, e2))
        })
    }
}

/// Adds joined bounds for every source atom in srcs.
pub fn xa_air_rt_s_join_src(srcs: Val, atoms: Val, f1: Val, f2: Val, acc: Val) -> Val {
    if srcs.is_none() {
        acc
    } else {
        let b = head(srcs);
        xa_air_rt_s_join_src(tail(srcs), atoms, f1, f2, xa_air_rt_s_join_dst(atoms, b, xa_air_rt_s_dists(f1, b), xa_air_rt_s_dists(f2, b), acc))
    }
}

/// Keeps the atoms of xs that also occur in ys.
pub fn xa_air_rt_s_common(xs: Val, ys: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), ys))) {
        xa_air_rt_s_common(tail(xs), ys, cons(head(xs), acc))
    } else {
        xa_air_rt_s_common(tail(xs), ys, acc)
    }
}

/// Facts holding after either of two paths: every bound derivable on both, at the weaker constant
/// (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
pub fn xa_air_rt_s_join(f1: Val, f2: Val) -> Val {
    if (f1 == f2) {
        f1
    } else if (!al_truthy(&(xa_air_rt_s_feasible_p(f1)))) {
        f2
    } else if (!al_truthy(&(xa_air_rt_s_feasible_p(f2)))) {
        f1
    } else {
        let atoms = xa_air_rt_s_common(xa_air_rt_s_atoms(f1, None), xa_air_rt_s_atoms(f2, None), None);
        xa_air_rt_s_join_src(atoms, atoms, f1, f2, None)
    }
}

/// Joins a list of break-point fact sets into fs.
pub fn xa_air_rt_s_join_all(fss: Val, fs: Val) -> Val {
    if fss.is_none() {
        fs
    } else {
        xa_air_rt_s_join_all(tail(fss), xa_air_rt_s_join(head(fss), fs))
    }
}

/// Returns true if the source expression x mentions any symbol in names.
pub fn xa_air_rt_s_mentions_p(stk: Val, names: Val) -> Val {
    if stk.is_none() {
        None
    } else if symbolp(head(stk)) {
        if al_truthy(&(xa_air_rt_in_list_p(head(stk), names))) {
            true
        } else {
            xa_air_rt_s_mentions_p(tail(stk), names)
        }
    } else if pairp(head(stk)) {
        xa_air_rt_s_mentions_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), names)
    } else {
        xa_air_rt_s_mentions_p(tail(stk), names)
    }
}

/// Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing).
pub fn xa_air_rt_s_assigned(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if (!pairp(head(stk))) {
        xa_air_rt_s_assigned(tail(stk), acc)
    } else if (al_eq(head(head(stk)), sym("set!")) && pairp(tail(head(stk))) && symbolp(nth(1, head(stk)))) {
        let nm = symbol_to_string(nth(1, head(stk)));
        xa_air_rt_s_assigned(tail(stk), (if al_truthy(&(xa_air_rt_in_list_p(nm, acc))) { acc } else { cons(nm, acc) }))
    } else {
        xa_air_rt_s_assigned(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    }
}

/// Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
/// Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
/// e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
pub fn xa_air_rt_s_room_p(fs: Val, p: Val, k: Val) -> Val {
    if ((p == xa_air_rt_s_zero()) || (k == 0)) {
        true
    } else if ((p.len() >= 9) &&
        ((&p[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-sar-") &&
        al_truthy(&(xa_air_rt_s_small_p(k)))) {
        true
    } else if (k > 0) {
        xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), p), p, (0 - k), (9223372036854775807 - k))
    } else {
        xa_air_rt_s_room_keys(xa_air_rt_s_atoms(fs, None), xa_air_rt_s_dists(fs, p), p, k, (9223372036854775808i128 + k))
    }
}

/// Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim.
pub fn xa_air_rt_s_room_keys(ks: Val, d: Val, p: Val, lim: Val, zcap: Val) -> Val {
    if (ks.is_none() || d.is_none()) {
        None
    } else {
        let e = (if (head(ks) == p) { None } else { xa_sb_get_val(head(ks), d) });
        if e.is_none() {
            xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        } else if (head(ks) == xa_air_rt_s_zero()) {
            if (e <= zcap) {
                true
            } else {
                xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
            }
        } else if (e <= lim) {
            true
        } else {
            xa_air_rt_s_room_keys(tail(ks), d, p, lim, zcap)
        }
    }
}

/// Collects the symbols occurring anywhere in the forms of worklist stk onto acc.
pub fn xa_air_rt_s_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if symbolp(head(stk)) {
        xa_air_rt_s_syms(tail(stk), if (head(stk).is_none() || al_truthy(&(xa_air_rt_in_list_p(head(stk), acc)))) {
            acc
        } else {
            cons(head(stk), acc)
        })
    } else if pairp(head(stk)) {
        xa_air_rt_s_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    } else {
        xa_air_rt_s_syms(tail(stk), acc)
    }
}

/// Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
/// slice/field loads yield loaded data, so neither their slice nor their index symbols count.
pub fn xa_air_rt_s_flow_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if symbolp(head(stk)) {
        xa_air_rt_s_flow_syms(tail(stk), if (head(stk).is_none() || al_truthy(&(xa_air_rt_in_list_p(head(stk), acc)))) {
            acc
        } else {
            cons(head(stk), acc)
        })
    } else if (pairp(head(stk)) &&
        al_truthy(&(xa_air_rt_in_list_p(
            head(head(stk)),
            vec![
                sym("at"),
                sym("at-unchecked"),
                sym("load-u16"),
                sym("load-u32"),
                sym("load-u64"),
                sym("field-get")
            ]
        )))) {
        xa_air_rt_s_flow_syms(tail(stk), acc)
    } else if pairp(head(stk)) {
        xa_air_rt_s_flow_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc)
    } else {
        xa_air_rt_s_flow_syms(tail(stk), acc)
    }
}

/// Collects locals and slice lengths that can affect an index through a linear alias or a bounded ALU op.
pub fn xa_air_rt_s_value_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if symbolp(x) {
            xa_air_rt_s_value_syms(tail(stk), (if (x.is_none() || al_truthy(&(xa_air_rt_in_list_p(x, acc)))) { acc } else { cons(x, acc) }))
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_eq(head(x), sym("len"))) {
            xa_air_rt_s_value_syms(cons(nth(1, x), tail(stk)), acc)
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
            al_truthy(&(xa_air_rt_in_list_p(
                head(x),
                vec![sym("+"), sym("-"), sym("*"), sym("bit-and"), sym("shr"), sym("shl"), sym("sar")]
            )))) {
            xa_air_rt_s_value_syms(cons(nth(1, x), cons(nth(2, x), tail(stk))), acc)
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 4))) && al_eq(head(x), sym("if"))) {
            xa_air_rt_s_value_syms(cons(nth(2, x), cons(nth(3, x), tail(stk))), acc)
        } else {
            xa_air_rt_s_value_syms(tail(stk), acc)
        }
    }
}

/// Adds the symbols of xs missing from rel; returns (changed . rel).
pub fn xa_air_rt_s_rel_add(xs: Val, rel: Val, changed: Val) -> Val {
    if xs.is_none() {
        cons(changed, rel)
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), rel))) {
        xa_air_rt_s_rel_add(tail(xs), rel, changed)
    } else {
        xa_air_rt_s_rel_add(tail(xs), cons(head(xs), rel), true)
    }
}

/// Returns true if any symbol of xs is in rel.
pub fn xa_air_rt_s_rel_any_p(xs: Val, rel: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_in_list_p(head(xs), rel))) {
        true
    } else {
        xa_air_rt_s_rel_any_p(tail(xs), rel)
    }
}

/// Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
/// e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
pub fn xa_air_rt_s_rel_flow(x: Val, e: Val, rel: Val, changed: Val) -> Val {
    let xs = xa_air_rt_s_value_syms(vec![e], None);
    if al_truthy(&(xa_air_rt_in_list_p(x, rel))) {
        xa_air_rt_s_rel_add(xs, rel, changed)
    } else if al_truthy(&(xa_air_rt_s_rel_any_p(xs, rel))) {
        xa_air_rt_s_rel_add(vec![x], rel, changed)
    } else {
        cons(changed, rel)
    }
}

/// Applies the relevance flow rule to every (name i64 init) binding of a let/let* list.
pub fn xa_air_rt_s_rel_binds(bs: Val, rel: Val, changed: Val) -> Val {
    if (!pairp(bs)) {
        cons(changed, rel)
    } else if (al_truthy(&(xa_air_rt_s_form_p(head(bs), 3))) && symbolp(head(head(bs)))) {
        let r = xa_air_rt_s_rel_flow(head(head(bs)), nth(2, head(bs)), rel, changed);
        xa_air_rt_s_rel_binds(tail(bs), tail(r), head(r))
    } else {
        xa_air_rt_s_rel_binds(tail(bs), rel, changed)
    }
}

/// One relevance pass over a worklist of source forms: index operands of slice/field loads and stores are relevant;
/// relevance flows both ways across assignments and bindings and to every symbol of a comparison that mentions a
/// relevant one. Returns (changed . rel).
pub fn xa_air_rt_s_rel_pass(stk: Val, rel: Val, changed: Val) -> Val {
    if stk.is_none() {
        cons(changed, rel)
    } else {
        let f = head(stk);
        if (!(pairp(f) && al_truthy(&(xa_air_proper_list_p(f))))) {
            xa_air_rt_s_rel_pass(tail(stk), rel, changed)
        } else {
            let op = head(f);
            let n = xa_list_len(f);
            let r = (if (al_truthy(&(xa_air_rt_in_list_p(
                    op,
                    vec![
                        sym("at"),
                        sym("load-u16"),
                        sym("load-u32"),
                        sym("load-u64"),
                        sym("put!"),
                        sym("put-u16!"),
                        sym("put-u32!"),
                        sym("put-u64!"),
                        sym("mmio-load-u8"),
                        sym("mmio-load-u16"),
                        sym("mmio-load-u32"),
                        sym("mmio-load-u64"),
                        sym("mmio-put-u8!"),
                        sym("mmio-put-u16!"),
                        sym("mmio-put-u32!"),
                        sym("mmio-put-u64!"),
                        sym("atomic-load-acq-u64"),
                        sym("atomic-store-rel-u64!"),
                        sym("atomic-cas-u64!"),
                        sym("atomic-xadd-u64!")
                    ]
                ))) &&
                (n >= 3)) { xa_air_rt_s_rel_add(xa_air_rt_s_syms(vec![nth(2, f)], None), rel, changed) } else { (if ((al_eq(op, sym("field-get")) || al_eq(op, sym("field-put!"))) && (n >= 5)) { xa_air_rt_s_rel_add(xa_air_rt_s_syms(vec![nth(4, f)], None), rel, changed) } else { (if (al_eq(op, sym("set!")) && (n == 3) && symbolp(nth(1, f))) { xa_air_rt_s_rel_flow(nth(1, f), nth(2, f), rel, changed) } else { (if ((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) && (n >= 2)) { xa_air_rt_s_rel_binds(nth(1, f), rel, changed) } else { (if ((n == 3) &&
                al_truthy(&(xa_air_rt_in_list_p(
                    op,
                    vec![
                        sym("<"),
                        sym("<="),
                        sym(">"),
                        sym(">="),
                        sym("="),
                        sym("!="),
                        sym("u<"),
                        sym("u<="),
                        sym("u>"),
                        sym("u>=")
                    ]
                )))) { {
                let xs = xa_air_rt_s_flow_syms(tail(f), None);
                if al_truthy(&(xa_air_rt_s_rel_any_p(xs, rel))) {
                    xa_air_rt_s_rel_add(xs, rel, changed)
                } else {
                    cons(changed, rel)
                }
            } } else { cons(changed, rel) }) }) }) }) });
            xa_air_rt_s_rel_pass(xa_append_fast((if pairp(op) { f } else { tail(f) }), tail(stk)), tail(r), head(r))
        }
    }
}

/// Repeats relevance passes over the body until no symbol is added.
pub fn xa_air_rt_s_rel_fix(body: Val, rel: Val) -> Val {
    let r = xa_air_rt_s_rel_pass(body, rel, None);
    if al_truthy(&(head(r))) {
        xa_air_rt_s_rel_fix(body, tail(r))
    } else {
        tail(r)
    }
}

/// Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
/// parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
/// the fact graph small and only ever loses precision.
pub fn xa_air_rt_s_relevant(body: Val, seeds: Val) -> Val {
    xa_air_rt_s_rel_map(xa_air_rt_s_rel_fix(body, seeds), HashMap::new())
}

/// Symbols of the slice parameters in a typed parameter list (the relevance seeds).
pub fn xa_air_rt_s_slice_syms(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else if (al_truthy(&(xa_air_rt_s_form_p(head(ps), 2))) &&
        pairp(nth(1, head(ps))) &&
        symbolp(head(head(ps)))) {
        xa_air_rt_s_slice_syms(tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_air_rt_s_slice_syms(tail(ps), acc)
    }
}

/// Converts a symbol list into a name-string set.
pub fn xa_air_rt_s_rel_map(syms: Val, m: Val) -> Val {
    if syms.is_none() {
        m
    } else {
        xa_air_rt_s_rel_map(tail(syms), xa_sb_put(symbol_to_string(head(syms)), true, m))
    }
}

/// Returns true if fact atom a may carry facts: zero, slice lengths, sar-scaled lengths, and relevant locals.
pub fn xa_air_rt_s_rel_p(a: Val, env: Val) -> Val {
    let rel = xa_sb_get_val("xa-s-rel", env);
    if rel.is_none() {
        true
    } else {
        if (a == xa_air_rt_s_zero()) {
            true
        } else {
            if ((a.len() >= 9) &&
                    ((&a[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-len-")) {
                true
            } else {
                if ((a.len() >= 9) &&
                        ((&a[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-sar-")) {
                    true
                } else {
                    xa_sb_has_p(a, rel)
                }
            }
        }
    }
}

/// Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil.
pub fn xa_air_rt_s_small_lit(x: Val) -> Val {
    if (numberp(x) && (!f64p(x)) && al_truthy(&(xa_air_rt_s_small_p(x)))) {
        x
    } else {
        None
    }
}

/// Resolves a compile-time `(sizeof S)` or `(offsetof S f)` constant against env's struct-layout table, or nil.
pub fn xa_air_rt_s_const_form(x: Val, env: Val) -> Val {
    let stbl = xa_sb_get_val("xa-s-structs", env);
    if (stbl.is_none() || (!pairp(x))) {
        None
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_eq(head(x), sym("sizeof")) && symbolp(nth(1, x))) {
        let se = xa_sb_get(symbol_to_string(nth(1, x)), stbl);
        if se.is_none() {
            None
        } else {
            nth(0, tail(se))
        }
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        al_eq(head(x), sym("offsetof")) &&
        symbolp(nth(1, x)) &&
        symbolp(nth(2, x))) {
        let se = xa_sb_get(symbol_to_string(nth(1, x)), stbl);
        if se.is_none() {
            None
        } else {
            let fe = xa_sb_get(symbol_to_string(nth(2, x)), nth(2, tail(se)));
            if fe.is_none() {
                None
            } else {
                nth(0, tail(fe))
            }
        }
    } else {
        None
    }
}

/// Returns k when x is an integer literal or struct sizeof/offsetof constant with |k| < 2^31, else nil.
pub fn xa_air_rt_s_small_lit_env(x: Val, env: Val) -> Val {
    let k = xa_air_rt_s_small_lit(x);
    if (!k.is_none()) {
        k
    } else {
        let ck = xa_air_rt_s_const_form(x, env);
        if ((!ck.is_none()) && al_truthy(&(xa_air_rt_s_small_p(ck)))) {
            ck
        } else {
            None
        }
    }
}

/// Canonical fact atom name for `(sar (len s) k)` given shift k and slice length atom `len-nm`.
pub fn xa_air_rt_s_sar_atom(k: Val, len_nm: Val) -> Val {
    concat("xa-s-sar-", concat(number_to_string(k), concat("-", len_nm)))
}

/// Resolves the innermost term of a constant chain: an i64 local, `(len s)`, `(sar (len s) k)`, or a literal/const.
pub fn xa_air_rt_s_lin_atom(x: Val, env: Val) -> Val {
    let k = xa_air_rt_s_small_lit_env(x, env);
    if (!k.is_none()) {
        cons(xa_air_rt_s_zero(), k)
    } else if symbolp(x) {
        let e = (if x.is_none() { None } else { xa_sb_get(symbol_to_string(x), env) });
        if ((!e.is_none()) && al_eq(tail(e), sym("i64"))) {
            cons(symbol_to_string(x), 0)
        } else {
            None
        }
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_eq(head(x), sym("len")) && symbolp(nth(1, x))) {
        let e = (if (nth(1, x)).is_none() { None } else { xa_sb_get(symbol_to_string(nth(1, x)), env) });
        if ((!e.is_none()) && pairp(tail(e))) {
            cons(symbol_to_string(nth(1, tail(e))), 0)
        } else {
            None
        }
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        al_eq(head(x), sym("sar")) &&
        al_truthy(&(xa_air_rt_s_form_p(nth(1, x), 2))) &&
        al_eq(head(nth(1, x)), sym("len")) &&
        symbolp(nth(1, nth(1, x)))) {
        let sh = xa_air_rt_s_small_lit_env(nth(2, x), env);
        let e = if (nth(1, nth(1, x))).is_none() {
            None
        } else {
            xa_sb_get(symbol_to_string(nth(1, nth(1, x))), env)
        };
        if ((!sh.is_none()) && (sh >= 1) && (sh <= 30) && (!e.is_none()) && pairp(tail(e))) {
            cons(xa_air_rt_s_sar_atom(sh, symbol_to_string(nth(1, tail(e)))), 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
/// Returns (innermost-term . constants innermost-first).
pub fn xa_air_rt_s_lin_peel(x: Val, env: Val, ks: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        (al_eq(head(x), sym("+")) || al_eq(head(x), sym("-")))) {
        let kr = xa_air_rt_s_small_lit_env(nth(2, x), env);
        let kl = (if al_eq(head(x), sym("+")) { xa_air_rt_s_small_lit_env(nth(1, x), env) } else { None });
        if (!kr.is_none()) {
            xa_air_rt_s_lin_peel(nth(1, x), env, cons((if al_eq(head(x), sym("+")) { kr } else { (0 - kr) }), ks))
        } else if (!kl.is_none()) {
            xa_air_rt_s_lin_peel(nth(2, x), env, cons(kl, ks))
        } else {
            cons(x, ks)
        }
    } else {
        cons(x, ks)
    }
}

/// Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range.
pub fn xa_air_rt_s_lin_sum(fs: Val, p: Val, k: Val, ks: Val) -> Val {
    if ks.is_none() {
        cons(p, k)
    } else {
        let k1 = (k + head(ks));
        if (al_truthy(&(xa_air_rt_s_small_p(k1))) && al_truthy(&(xa_air_rt_s_room_p(fs, p, k1)))) {
            xa_air_rt_s_lin_sum(fs, p, k1, tail(ks))
        } else {
            None
        }
    }
}

/// Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term.
pub fn xa_air_rt_s_lin(x: Val, env: Val, fs: Val) -> Val {
    let pk = xa_air_rt_s_lin_peel(x, env, None);
    let base = xa_air_rt_s_lin_atom(head(pk), env);
    if base.is_none() {
        None
    } else {
        xa_air_rt_s_lin_sum(fs, head(base), tail(base), tail(pk))
    }
}

/// Records lin(a) - lin(b) <= c when both sides are linear terms.
pub fn xa_air_rt_s_fact_lin(fs: Val, la: Val, lb: Val, c: Val) -> Val {
    if (la.is_none() || lb.is_none()) {
        fs
    } else {
        xa_air_rt_s_fact_add(fs, head(la), head(lb), ((c - tail(la)) + tail(lb)))
    }
}

/// Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil.
pub fn xa_air_rt_s_rel_lin(x: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(x, env, fs);
    if ((!l.is_none()) && al_truthy(&(xa_air_rt_s_rel_p(head(l), env)))) {
        l
    } else {
        None
    }
}

/// Returns true if linear term l is provably >= 0.
pub fn xa_air_rt_s_nonneg_p(fs: Val, l: Val) -> Val {
    if (!l.is_none()) {
        xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), head(l), tail(l))
    } else {
        None
    }
}

/// Adds the facts implied by comparison `(op a b)` evaluating to pol.
pub fn xa_air_rt_s_cmp_facts(op: Val, a: Val, b: Val, pol: Val, env: Val, fs: Val) -> Val {
    if al_eq(op, sym(">")) {
        xa_air_rt_s_cmp_facts_lin(sym("<"), b, a, pol, env, fs)
    } else if al_eq(op, sym(">=")) {
        xa_air_rt_s_cmp_facts_lin(sym("<="), b, a, pol, env, fs)
    } else if al_eq(op, sym("u>")) {
        xa_air_rt_s_cmp_facts_lin(sym("u<"), b, a, pol, env, fs)
    } else if al_eq(op, sym("u>=")) {
        xa_air_rt_s_cmp_facts_lin(sym("u<="), b, a, pol, env, fs)
    } else {
        xa_air_rt_s_cmp_facts_lin(op, a, b, pol, env, fs)
    }
}

/// Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol.
pub fn xa_air_rt_s_cmp_facts_lin(op: Val, a: Val, b: Val, pol: Val, env: Val, fs: Val) -> Val {
    let fa = xa_air_rt_s_after_read(a, env, fs, fs);
    let fs_2 = xa_air_rt_s_after_read(b, env, fs, fa);
    let la = xa_air_rt_s_rel_lin(a, env, fs_2);
    let lb = xa_air_rt_s_rel_lin(b, env, fs_2);
    let z = cons(xa_air_rt_s_zero(), 0);
    if al_eq(op, sym("<")) {
        if al_truthy(&(pol)) {
            xa_air_rt_s_fact_lin(fs_2, la, lb, -1)
        } else {
            xa_air_rt_s_fact_lin(fs_2, lb, la, 0)
        }
    } else if al_eq(op, sym("<=")) {
        if al_truthy(&(pol)) {
            xa_air_rt_s_fact_lin(fs_2, la, lb, 0)
        } else {
            xa_air_rt_s_fact_lin(fs_2, lb, la, -1)
        }
    } else if ((al_eq(op, sym("=")) && al_truthy(&(pol))) || (al_eq(op, sym("!=")) && (!al_truthy(&(pol))))) {
        xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs_2, la, lb, 0), lb, la, 0)
    } else if (al_eq(op, sym("u<")) || al_eq(op, sym("u<="))) {
        let strict = (if al_eq(op, sym("u<")) { -1 } else { 0 });
        if (al_truthy(&(pol)) && al_truthy(&(xa_air_rt_s_nonneg_p(fs_2, lb)))) {
            xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(fs_2, z, la, 0), la, lb, strict)
        } else if ((!al_truthy(&(pol))) &&
            al_truthy(&(xa_air_rt_s_nonneg_p(fs_2, la))) &&
            al_truthy(&(xa_air_rt_s_nonneg_p(fs_2, lb)))) {
            xa_air_rt_s_fact_lin(fs_2, lb, la, (-1 - strict))
        } else {
            fs_2
        }
    } else {
        fs_2
    }
}

/// Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order).
pub fn xa_air_rt_s_cond_facts(c: Val, pol: Val, env: Val, fs: Val) -> Val {
    if (!(pairp(c) && al_truthy(&(xa_air_proper_list_p(c))))) {
        fs
    } else {
        let op = head(c);
        let n = xa_list_len(c);
        if (al_eq(op, sym("not")) && (n == 2)) {
            xa_air_rt_s_cond_facts(nth(1, c), (!al_truthy(&(pol))), env, fs)
        } else if al_eq(op, sym("and")) {
            if al_truthy(&(pol)) {
                xa_air_rt_s_conj_facts(tail(c), true, env, fs)
            } else {
                fs
            }
        } else if al_eq(op, sym("or")) {
            if al_truthy(&(pol)) {
                fs
            } else {
                xa_air_rt_s_conj_facts(tail(c), None, env, fs)
            }
        } else if ((n == 3) &&
            al_truthy(&(xa_air_rt_in_list_p(
                op,
                vec![
                    sym("<"),
                    sym("<="),
                    sym(">"),
                    sym(">="),
                    sym("="),
                    sym("!="),
                    sym("u<"),
                    sym("u<="),
                    sym("u>"),
                    sym("u>=")
                ]
            )))) {
            xa_air_rt_s_cmp_facts(op, nth(1, c), nth(2, c), pol, env, fs)
        } else {
            fs
        }
    }
}

/// Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order.
pub fn xa_air_rt_s_conj_facts(cs: Val, pol: Val, env: Val, fs: Val) -> Val {
    if cs.is_none() {
        fs
    } else {
        xa_air_rt_s_conj_facts(tail(cs), pol, env, xa_air_rt_s_cond_facts(head(cs), pol, env, fs))
    }
}

/// Facts after local x takes the value of an if-expression: the join of both arms under their conditions.
pub fn xa_air_rt_s_assign_if(fs: Val, x: Val, e: Val, env: Val) -> Val {
    xa_air_rt_s_join(xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), true, env, fs), x, nth(2, e), env), xa_air_rt_s_assign(xa_air_rt_s_cond_facts(nth(1, e), None, env, fs), x, nth(3, e), env))
}

/// Returns the absolute upper bound of a linear expression, if known against zero.
pub fn xa_air_rt_s_upper(e: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(e, env, fs);
    let hi = (if l.is_none() { None } else { xa_air_rt_s_bound(fs, head(l), xa_air_rt_s_zero()) });
    if hi.is_none() {
        None
    } else {
        (hi + tail(l))
    }
}

/// A nonnegative AND operand bounds the result above and clears its sign bit.
pub fn xa_air_rt_s_mask_upper(e: Val, env: Val, fs: Val) -> Val {
    let c = xa_air_rt_s_const_form(e, env);
    let k = (if numberp(e) { e } else { c });
    let hi = (if k.is_none() { xa_air_rt_s_upper(e, env, fs) } else { k });
    if ((!hi.is_none()) &&
        (hi >= 0) &&
        ((!k.is_none()) || al_truthy(&(xa_air_rt_s_nonneg_p(fs, xa_air_rt_s_lin(e, env, fs)))))) {
        hi
    } else {
        None
    }
}

/// Bounds directly recognizable unsigned loads, logical shifts, and nonnegative linear expressions.
pub fn xa_air_rt_s_upper_atom(e: Val, env: Val, fs: Val) -> Val {
    let span = xa_air_rt_s_read_span(e, env);
    if (!span.is_none()) {
        let w = nth(3, span);
        if (w < 8) {
            (xa_air_opt_pow2_val((8 * w), 1) - 1)
        } else {
            None
        }
    } else if (al_truthy(&(xa_air_rt_s_form_p(e, 3))) && al_eq(head(e), sym("shr"))) {
        let k = nth(2, e);
        let n = (if numberp(k) { al_mod((al_mod(k, 64) + 64), 64) } else { 0 });
        if (n > 0) {
            (xa_air_opt_pow2_val((64 - n), 1) - 1)
        } else {
            None
        }
    } else {
        xa_air_rt_s_mask_upper(e, env, fs)
    }
}

/// Combines two bounds, rejecting additions and multiplications that can wrap into the signed range.
pub fn xa_air_rt_s_upper_merge(op: Val, a: Val, b: Val) -> Val {
    if al_eq(op, sym("bit-and")) {
        if a.is_none() {
            b
        } else if b.is_none() {
            a
        } else if (a < b) {
            a
        } else {
            b
        }
    } else if (a.is_none() || b.is_none()) {
        None
    } else {
        let hi = (if al_eq(op, sym("*")) { (a * b) } else { (a + b) });
        if (hi <= 9223372036854775807) {
            hi
        } else {
            None
        }
    }
}

/// Evaluates bounds in postorder using an explicit stack, keeping Stage-0 recursion tail-only.
pub fn xa_air_rt_s_upper_loop(work: Val, vals: Val, env: Val, fs: Val) -> Val {
    if work.is_none() {
        head(vals)
    } else {
        let op = head(head(work));
        let rest = tail(work);
        if al_eq(op, sym("expr")) {
            let e = nth(1, head(work));
            let bin = (if al_truthy(&(xa_air_rt_s_form_p(e, 3))) { head(e) } else { None });
            if al_truthy(&(xa_air_rt_in_list_p(bin, vec![sym("bit-and"), sym("+"), sym("*")]))) {
                xa_air_rt_s_upper_loop(cons(vec![sym("expr"), nth(1, e)], cons(vec![sym("expr"), nth(2, e)], cons(vec![bin], rest))), vals, env, fs)
            } else if (al_eq(bin, sym("shl")) &&
                al_truthy(&({
                    let k0 = nth(2, e);
                    let k = (if numberp(k0) { k0 } else { xa_air_rt_s_const_form(k0, env) });
                    (numberp(k) && ((!f64p(k)) && ((k >= 0) && (k <= 62))))
                }))) {
                let k0 = nth(2, e);
                let k = (if numberp(k0) { k0 } else { xa_air_rt_s_const_form(k0, env) });
                xa_air_rt_s_upper_loop(cons(vec![sym("expr"), nth(1, e)], cons(vec![sym("shl-k"), k], rest)), vals, env, fs)
            } else {
                xa_air_rt_s_upper_loop(rest, cons(xa_air_rt_s_upper_atom(e, env, fs), vals), env, fs)
            }
        } else if al_eq(op, sym("shl-k")) {
            let a = head(vals);
            let k = nth(1, head(work));
            let hi = (if a.is_none() { None } else { (a * xa_air_opt_pow2_val(k, 1)) });
            xa_air_rt_s_upper_loop(rest, cons((if ((!hi.is_none()) && (hi <= 9223372036854775807)) { hi } else { None }), tail(vals)), env, fs)
        } else {
            xa_air_rt_s_upper_loop(rest, cons(xa_air_rt_s_upper_merge(op, head(vals), nth(1, vals)), tail(tail(vals))), env, fs)
        }
    }
}

/// Returns an absolute upper bound for a nonnegative expression, or nil when it cannot be proved.
pub fn xa_air_rt_s_unsigned_upper(e: Val, env: Val, fs: Val) -> Val {
    xa_air_rt_s_upper_loop(vec![vec![sym("expr"), e]], None, env, fs)
}

/// Returns exponent k (1..30) when c == 2^k, or nil otherwise.
pub fn xa_air_rt_s_pow2_shift(c: Val) -> Val {
    if (numberp(c) && (!f64p(c)) && (c >= 2) && (c <= 1073741824)) {
        let k = xa_air_opt_u64_pow2_exp(c);
        if ((k >= 1) && (k <= 30)) {
            k
        } else {
            None
        }
    } else {
        None
    }
}

/// Recognizes a power-of-two scaled expression `(* base 2^k)`, `(* 2^k base)`, or `(shl base k)` for 1 <= k <= 30.
pub fn xa_air_rt_s_scale_expr(e: Val, env: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_form_p(e, 3))))) {
        None
    } else {
        let op = head(e);
        if al_eq(op, sym("shl")) {
            let k = xa_air_rt_s_small_lit_env(nth(2, e), env);
            if ((!k.is_none()) && (k >= 1) && (k <= 30)) {
                cons(nth(1, e), k)
            } else {
                None
            }
        } else if al_eq(op, sym("*")) {
            let kr = xa_air_rt_s_pow2_shift(xa_air_rt_s_small_lit_env(nth(2, e), env));
            let kl = xa_air_rt_s_pow2_shift(xa_air_rt_s_small_lit_env(nth(1, e), env));
            if (!kr.is_none()) {
                cons(nth(1, e), kr)
            } else if (!kl.is_none()) {
                cons(nth(2, e), kl)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Given linear term lb >= 0 and shift k (1..30), proves margin c*2^k when fs shows lb <= sar(len, k) - c (c >= 1).
/// Since floor(len / 2^k) >= lb + c >= 1 and len <= INT64_MAX, lb * 2^k cannot wrap and satisfies 0 <= lb*2^k <= len - margin.
pub fn xa_air_rt_s_sar_margin(fs: Val, lb: Val, sar_atom: Val, k: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_nonneg_p(fs, lb))))) {
        None
    } else {
        let ub = xa_air_rt_s_bound(fs, head(lb), sar_atom);
        if ub.is_none() {
            None
        } else {
            let d = (ub + tail(lb));
            if (d >= 0) {
                None
            } else {
                let c = (0 - d);
                let stride = xa_air_opt_pow2_val(k, 1);
                let m = (c * stride);
                if al_truthy(&(xa_air_rt_s_small_p(m))) {
                    m
                } else {
                    stride
                }
            }
        }
    }
}

/// Collects (len-name . margin) bounds implied by `e = base * 2^k` against every `xa-s-sar-k-<len>` atom in fs.
pub fn xa_air_rt_s_sar_bounds_loop(atoms: Val, pfx: Val, plen: Val, fs: Val, lb: Val, k: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        let a = head(atoms);
        if ((a.len() > plen) &&
            ((&a[0..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)) {
            let m = xa_air_rt_s_sar_margin(fs, lb, a, k);
            xa_air_rt_s_sar_bounds_loop(tail(atoms), pfx, plen, fs, lb, k, if m.is_none() {
                acc
            } else {
                cons(
                    cons((&a[plen..a.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), m),
                    acc
                )
            })
        } else {
            xa_air_rt_s_sar_bounds_loop(tail(atoms), pfx, plen, fs, lb, k, acc)
        }
    }
}

/// Adds proven `(0 <= x <= len - margin)` and `(len >= margin)` facts for every `(len . margin)` pair in bs.
pub fn xa_air_rt_s_sar_add_bounds(fs: Val, x: Val, bs: Val) -> Val {
    if bs.is_none() {
        fs
    } else {
        let len_nm = head(head(bs));
        let m = tail(head(bs));
        let fs1 = xa_air_rt_s_fact_add(fs, xa_air_rt_s_zero(), x, 0);
        let fs2 = xa_air_rt_s_fact_add(fs1, x, len_nm, (0 - m));
        let fs3 = xa_air_rt_s_fact_add(fs2, xa_air_rt_s_zero(), len_nm, (0 - m));
        xa_air_rt_s_sar_add_bounds(fs3, x, tail(bs))
    }
}

/// Derives slice-relative bounds when local x is assigned a power-of-two multiple of a `sar(len, k)`-bounded index.
pub fn xa_air_rt_s_sar_bounds(fs: Val, e: Val, env: Val) -> Val {
    let sc = xa_air_rt_s_scale_expr(e, env);
    if sc.is_none() {
        None
    } else {
        let lb = xa_air_rt_s_lin(head(sc), env, fs);
        let k = tail(sc);
        let pfx = concat("xa-s-sar-", concat(number_to_string(k), "-"));
        if al_truthy(&(xa_air_rt_s_nonneg_p(fs, lb))) {
            xa_air_rt_s_sar_bounds_loop(xa_air_rt_s_atoms(fs, None), pfx, pfx.len(), fs, lb, k, None)
        } else {
            None
        }
    }
}

/// Checks that every partial constant offset sum stays inside `[0, max-disp]`, preventing intermediate i64 wraparound.
pub fn xa_air_rt_s_disp_safe_p(ks: Val, cur: Val, max_disp: Val) -> Val {
    if ks.is_none() {
        true
    } else {
        let s = (cur + head(ks));
        if ((s >= 0) && (s <= max_disp)) {
            xa_air_rt_s_disp_safe_p(tail(ks), s, max_disp)
        } else {
            None
        }
    }
}

/// Proves direct scaled index `(* base 2^k) + disp` in bounds for slice length `n` and span `w` from `sar(len, k)` facts.
pub fn xa_air_rt_s_scaled_inbounds_p(idx: Val, n: Val, w: Val, env: Val, fs: Val) -> Val {
    let pk = xa_air_rt_s_lin_peel(idx, env, None);
    let sc = xa_air_rt_s_scale_expr(head(pk), env);
    if sc.is_none() {
        None
    } else {
        let lb = xa_air_rt_s_lin(head(sc), env, fs);
        let k = tail(sc);
        let sar_atom = xa_air_rt_s_sar_atom(k, n);
        let margin = (if lb.is_none() { None } else { xa_air_rt_s_sar_margin(fs, lb, sar_atom, k) });
        if (!margin.is_none()) {
            (if (margin >= w) { xa_air_rt_s_disp_safe_p(tail(pk), 0, (margin - w)) } else { None })
        } else {
            None
        }
    }
}

/// Facts after local x takes the value of e: use linear relations first, then sar-scaled and nonnegative intervals.
pub fn xa_air_rt_s_assign(fs: Val, x: Val, e: Val, env: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_rel_p(x, env))))) {
        xa_air_rt_s_elim(fs, x)
    } else if (al_truthy(&(xa_air_rt_s_form_p(e, 4))) && al_eq(head(e), sym("if"))) {
        xa_air_rt_s_assign_if(fs, x, e, env)
    } else {
        let l = xa_air_rt_s_rel_lin(e, env, fs);
        let sbs = (if l.is_none() { xa_air_rt_s_sar_bounds(fs, e, env) } else { None });
        let next = xa_air_rt_s_sar_add_bounds(xa_air_rt_s_assign_lin(fs, x, l), x, sbs);
        let hi = (if l.is_none() { xa_air_rt_s_unsigned_upper(e, env, fs) } else { None });
        if hi.is_none() {
            next
        } else {
            xa_air_rt_s_fact_add(xa_air_rt_s_fact_add(next, xa_air_rt_s_zero(), x, 0), x, xa_air_rt_s_zero(), hi)
        }
    }
}

/// Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil).
pub fn xa_air_rt_s_assign_lin(fs: Val, x: Val, l: Val) -> Val {
    if l.is_none() {
        xa_air_rt_s_elim(fs, x)
    } else if (head(l) == x) {
        xa_air_rt_s_shift(fs, x, tail(l), None)
    } else {
        let fs1 = xa_air_rt_s_elim(fs, x);
        xa_air_rt_s_fact_add(xa_air_rt_s_fact_add(fs1, x, head(l), tail(l)), head(l), x, (0 - tail(l)))
    }
}

/// Selects residual guards. A proven minimum length permits one unsigned index comparison for wide accesses.
pub fn xa_air_rt_s_check_mode(idx: Val, sl: Val, w: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(idx, env, fs);
    let n = symbol_to_string(nth(1, sl));
    let lo = xa_air_rt_s_nonneg_p(fs, l);
    let hi = (if (!l.is_none()) { xa_air_rt_s_prove(fs, head(l), n, (0 - (tail(l) + w))) } else { None });
    if ((al_truthy(&(lo)) && al_truthy(&(hi))) ||
        al_truthy(&(xa_air_rt_s_scaled_inbounds_p(idx, n, w, env, fs)))) {
        sym("none")
    } else if al_truthy(&(hi)) {
        sym("neg")
    } else if ((w > 1) && al_truthy(&(xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), n, (0 - w))))) {
        sym("range")
    } else if (al_truthy(&(lo)) && (w > 1) && al_truthy(&(xa_air_rt_s_small_top_p(fs, l, w)))) {
        sym("bounded")
    } else if al_truthy(&(lo)) {
        sym("end")
    } else {
        sym("both")
    }
}

/// True when linear term l has a derivable upper bound that keeps `l + w` far from i64 overflow, so the single
/// guard `len < idx + w` is exact for a nonnegative index ("bounded" check mode).
pub fn xa_air_rt_s_small_top_p(fs: Val, l: Val, w: Val) -> Val {
    let u = xa_air_rt_s_bound(fs, head(l), xa_air_rt_s_zero());
    ((!u.is_none()) && ((u + (tail(l) + w)) <= 4611686018427387904))
}

/// Keeps the facts of cands that still follow from fs.
pub fn xa_air_rt_s_provable(fs: Val, cands: Val, acc: Val) -> Val {
    if cands.is_none() {
        reverse(acc)
    } else {
        let c = head(cands);
        xa_air_rt_s_provable(fs, tail(cands), if al_truthy(&(xa_air_rt_s_prove(fs, nth(0, c), nth(1, c), nth(2, c)))) {
            cons(c, acc)
        } else {
            acc
        })
    }
}

/// Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged.
pub fn xa_air_rt_s_cands_ys(ys: Val, x: Val, dfw: Val, dbw: Val, assigned: Val, acc: Val) -> Val {
    if ys.is_none() {
        acc
    } else {
        let y = head(ys);
        let ef = if (dfw.is_none() || al_truthy(&(xa_air_rt_in_list_p(y, assigned)))) {
            None
        } else {
            xa_sb_get_val(y, dfw)
        };
        let eb = if (dbw.is_none() || al_truthy(&(xa_air_rt_in_list_p(y, assigned)))) {
            None
        } else {
            xa_sb_get_val(y, dbw)
        };
        let acc1 = (if ef.is_none() { acc } else { xa_air_rt_s_fact_add(acc, y, x, ef) });
        xa_air_rt_s_cands_ys(tail(ys), x, dfw, dbw, assigned, (if eb.is_none() { acc1 } else { xa_air_rt_s_fact_add(acc1, x, y, eb) }))
    }
}

/// Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged.
pub fn xa_air_rt_s_loop_cands(xs: Val, fs: Val, assigned: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        xa_air_rt_s_loop_cands(tail(xs), fs, assigned, xa_air_rt_s_cands_ys(xa_air_rt_s_atoms(fs, None), x, xa_air_rt_s_dists(fs, x), xa_air_rt_s_dists(xa_air_rt_s_rev(fs, None), x), assigned, acc))
    }
}

/// Drops facts about names from the break-point fact sets recorded since old (they leave a let scope).
pub fn xa_air_rt_s_brk_elim(brk: Val, old: Val, names: Val, acc: Val) -> Val {
    if (al_eq(brk, old) || (!pairp(brk))) {
        xa_rev_prepend(acc, brk)
    } else {
        xa_air_rt_s_brk_elim(tail(brk), old, names, cons(xa_air_rt_s_elim_all(head(brk), names), acc))
    }
}

/// Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want.
pub fn xa_air_rt_s_expr(x: Val, want: Val, env: Val, fs: Val) -> Val {
    let typed = xa_air_rt_s_expr_type(x, env, fs);
    let actual = head(typed);
    if al_eq(actual, want) {
        tail(typed)
    } else {
        panic!("{}", concat("Alien-S: expected ", symbol_to_string(want), ", got ", symbol_to_string(actual)));
    }
}

/// Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false).
pub fn xa_air_rt_s_bool_args(xs: Val, pol: Val, env: Val, fs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let e = xa_air_rt_s_expr(head(xs), sym("bool"), env, fs);
        xa_air_rt_s_bool_args(tail(xs), pol, env, xa_air_rt_s_cond_facts(head(xs), pol, env, fs), cons(e, acc))
    }
}

/// Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form.
pub fn xa_air_rt_s_expr_type(x: Val, env: Val, fs: Val) -> Val {
    if (numberp(x) && (!f64p(x))) {
        if ((x < -9223372036854775808) || (x > 9223372036854775807)) {
            panic!("{}", "Alien-S: i64 literal out of range");
        } else {
            cons(sym("i64"), x)
        }
    } else if symbolp(x) {
        if al_eq(xa_air_rt_s_binding(x, env), sym("i64")) {
            cons(sym("i64"), x)
        } else {
            panic!("{}", "Alien-S: a slice isn't a scalar; use len or at");
        }
    } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
        let op = head(x);
        if (al_eq(op, sym("len")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("i64"), nth(1, xa_air_rt_s_slice(nth(1, x), env)))
        } else if (al_eq(op, sym("at")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_load(1, 0, sl, nth(2, x), idx, env, fs)
                } else {
                    vec![sym("xa-s-byte-at"), mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if (al_eq(op, sym("at-unchecked")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(sym("i64"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), head(sl), idx]])
        } else if (al_eq(op, sym("load-u64")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 8, env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_load(8, 0, sl, nth(2, x), idx, env, fs)
                } else {
                    vec![sym("xa-s-load-u64"), mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if ((al_eq(op, sym("load-u16")) || al_eq(op, sym("load-u32"))) &&
            al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            let w = (if al_eq(op, sym("load-u16")) { 2 } else { 4 });
            let sl = xa_air_rt_s_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, w, env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_load(w, 0, sl, nth(2, x), idx, env, fs)
                } else {
                    vec![sym("xa-s-load-w"), w, 0, mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if (al_truthy(&(xa_air_rt_in_list_p(
                op,
                vec![sym("mmio-load-u8"), sym("mmio-load-u16"), sym("mmio-load-u32"), sym("mmio-load-u64")]
            ))) &&
            al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            cons(sym("i64"), xa_air_rt_s_mmio_form(x, env, fs, None))
        } else if al_truthy(&(xa_air_rt_s_isa_expr_p(op))) {
            cons(sym("i64"), xa_air_rt_s_expand_isa_expr(x, env, fs))
        } else if ((al_eq(op, sym("atomic-load-acq-u64")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) ||
            (al_eq(op, sym("atomic-xadd-u64!")) && al_truthy(&(xa_air_rt_s_form_p(x, 4)))) ||
            (al_eq(op, sym("atomic-cas-u64!")) && al_truthy(&(xa_air_rt_s_form_p(x, 5))))) {
            cons(sym("i64"), xa_air_rt_s_atomic_form(x, env, fs))
        } else if (al_eq(op, sym("sizeof")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("i64"), nth(0, xa_air_rt_s_lookup_struct(nth(1, x), env)))
        } else if (al_eq(op, sym("offsetof")) && al_truthy(&(xa_air_rt_s_form_p(x, 3)))) {
            cons(sym("i64"), nth(0, xa_air_rt_s_lookup_field(nth(1, x), nth(2, x), env)))
        } else if (al_eq(op, sym("field-get")) && al_truthy(&(xa_air_rt_s_form_p(x, 5)))) {
            let fld = xa_air_rt_s_lookup_field(nth(1, x), nth(2, x), env);
            let off = nth(0, fld);
            let w = nth(1, fld);
            let sl = xa_air_rt_s_slice(nth(3, x), env);
            let idx = xa_air_rt_s_expr(nth(4, x), sym("i64"), env, fs);
            let mode = xa_air_rt_s_check_mode(nth(4, x), sl, (off + w), env, fs);
            cons(
                sym("i64"),
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_load(w, off, sl, nth(4, x), idx, env, fs)
                } else {
                    vec![sym("xa-s-load-w"), w, off, mode, head(sl), nth(1, sl), idx]
                }
            )
        } else if (al_eq(op, sym("call-leaf")) && (xa_list_len(x) >= 2)) {
            cons(sym("i64"), xa_air_rt_s_expand_call_leaf(nth(1, x), tail(tail(x)), env, fs))
        } else if (al_truthy(&(xa_air_rt_s_unop_p(op))) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            let _isr = if (al_eq(op, sym("popcnt")) && al_truthy(&(xa_sb_get_val("xa-s-isr", env)))) {
                panic!("{}", "Alien-S: popcnt is not ISR-safe; use popcnt-swar in (attrs isr) leaves")
            } else {
                true
            };
            let e = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs);
            cons(sym("i64"), (if al_eq(op, sym("bit-not")) { vec![sym("xor"), e, -1] } else { vec![op, e] }))
        } else if (al_eq(op, sym("if")) &&
            al_truthy(&(xa_air_rt_s_form_p(x, 4))) &&
            (!(xa_air_rt_s_bl_if(nth(1, x), nth(2, x), nth(3, x), env, fs)).is_none())) {
            cons(sym("i64"), xa_air_rt_s_bl_if(nth(1, x), nth(2, x), nth(3, x), env, fs))
        } else if (al_eq(op, sym("if")) && al_truthy(&(xa_air_rt_s_form_p(x, 4)))) {
            let c = xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs);
            let a = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, fs));
            let b = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, xa_air_rt_s_cond_facts(nth(1, x), None, env, fs));
            cons(sym("i64"), xa_air_rt_s_if_value(c, a, b))
        } else if ((al_eq(op, sym("and")) || al_eq(op, sym("or"))) && (xa_list_len(x) >= 2)) {
            cons(sym("bool"), cons(op, xa_air_rt_s_bool_args(tail(x), al_eq(op, sym("and")), env, fs, None)))
        } else if (al_eq(op, sym("not")) && al_truthy(&(xa_air_rt_s_form_p(x, 2)))) {
            cons(sym("bool"), vec![sym("not"), xa_air_rt_s_expr(nth(1, x), sym("bool"), env, fs)])
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) && al_truthy(&(xa_air_rt_s_binop_p(op)))) {
            let math = xa_air_rt_in_list_p(
                op,
                vec![
                    sym("+"),
                    sym("-"),
                    sym("*"),
                    sym("umulh"),
                    sym("mulh"),
                    sym("bit-and"),
                    sym("bit-or"),
                    sym("bit-xor")
                ]
            );
            let a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs);
            let b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(
                (if al_truthy(&(math)) { sym("i64") } else { sym("bool") }),
                vec![xa_air_rt_s_binop_target(op), a, b]
            )
        } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) && al_truthy(&(xa_air_rt_s_shift_p(op)))) {
            let a = xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs);
            let b = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            cons(sym("i64"), xa_air_rt_s_shift_expr(op, a, b))
        } else {
            panic!("{}", "Alien-S: unsupported expression or wrong operand count");
        }
    } else {
        panic!("{}", "Alien-S: expected an i64 expression");
    }
}

/// Returns true if op is a whitelisted total 64-bit unary ALU operator.
pub fn xa_air_rt_s_unop_p(op: Val) -> Val {
    xa_air_rt_in_list_p(
        op,
        vec![
            sym("ctz"),
            sym("clz"),
            sym("popcnt"),
            sym("popcnt-swar"),
            sym("bswap64"),
            sym("neg"),
            sym("bit-not")
        ]
    )
}

/// Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator.
pub fn xa_air_rt_s_binop_p(op: Val) -> Val {
    xa_air_rt_in_list_p(
        op,
        vec![
            sym("+"),
            sym("-"),
            sym("*"),
            sym("umulh"),
            sym("mulh"),
            sym("bit-and"),
            sym("bit-or"),
            sym("bit-xor"),
            sym("="),
            sym("!="),
            sym("<"),
            sym("<="),
            sym(">"),
            sym(">="),
            sym("u<"),
            sym("u<="),
            sym("u>"),
            sym("u>=")
        ]
    )
}

/// Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator.
pub fn xa_air_rt_s_binop_target(op: Val) -> Val {
    if al_eq(op, sym("bit-and")) {
        sym("and")
    } else if al_eq(op, sym("bit-or")) {
        sym("or")
    } else if al_eq(op, sym("bit-xor")) {
        sym("xor")
    } else if al_eq(op, sym("=")) {
        sym("==")
    } else {
        op
    }
}

/// Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar).
pub fn xa_air_rt_s_shift_p(op: Val) -> Val {
    xa_air_rt_in_list_p(op, vec![sym("shl"), sym("shr"), sym("sar")])
}

/// Fold constant left shifts to the signed i64 bit pattern; other shifts keep AIR's modulo-64 semantics.
pub fn xa_air_rt_s_shift_expr(op: Val, a: Val, b: Val) -> Val {
    let n = (if numberp(b) { al_mod((al_mod(b, 64) + 64), 64) } else { b });
    if (al_eq(op, sym("shl")) && numberp(a) && numberp(n)) {
        let u = al_mod((al_mod((a * xa_air_opt_pow2_val(n, 1)), 18446744073709551616i128) + 18446744073709551616i128), 18446744073709551616i128);
        xa_air_opt_i64_wrap(u)
    } else {
        vec![op, a, n]
    }
}

/// Materialize a single-bit mask from a boolean without branching. All other conditional arms stay lazy.
pub fn xa_air_rt_s_if_value(c: Val, a: Val, b: Val) -> Val {
    if (numberp(a) && numberp(b)) {
        let flip = (a == 0);
        let bit = (if al_truthy(&(flip)) { b } else { a });
        let z = (if al_truthy(&(flip)) { a } else { b });
        let k = xa_air_opt_u64_pow2_exp(xa_air_opt_u64_wrap(bit));
        if ((z == 0) && (bit == 1)) {
            vec![sym("zext"), sym("i64"), (if al_truthy(&(flip)) { vec![sym("not"), c] } else { c })]
        } else if ((z == 0) && (k >= 0)) {
            vec![
                sym("shl"),
                vec![sym("zext"), sym("i64"), (if al_truthy(&(flip)) { vec![sym("not"), c] } else { c })],
                k
            ]
        } else {
            vec![sym("if"), c, a, b]
        }
    } else {
        vec![sym("if"), c, a, b]
    }
}

/// Finds the tightest strictly smaller exact-equality local `root` in `fs` with `atom == root + d` (`d > 0`)
/// such that `0 <= base-k + d <= max-off`; returns `(root . (+ base-k d))` or `(atom . base-k)`.
pub fn xa_air_rt_s_eq_root(fs: Val, cur: Val, atom: Val, base_k: Val, max_off: Val, env: Val, best_r: Val, best_d: Val) -> Val {
    if cur.is_none() {
        if best_r.is_none() {
            cons(atom, base_k)
        } else {
            cons(best_r, (base_k + best_d))
        }
    } else {
        let f = head(cur);
        let a = nth(0, f);
        let b = nth(1, f);
        let d = nth(2, f);
        if ((a == atom) &&
            (!(b == atom)) &&
            (d > best_d) &&
            al_eq(xa_sb_get_val(b, env), sym("i64")) &&
            ((base_k + d) >= 0) &&
            ((base_k + d) <= max_off) &&
            al_truthy(&(xa_air_rt_s_direct_p(fs, b, atom, (0 - d))))) {
            xa_air_rt_s_eq_root(fs, tail(cur), atom, base_k, max_off, env, b, d)
        } else {
            xa_air_rt_s_eq_root(fs, tail(cur), atom, base_k, max_off, env, best_r, best_d)
        }
    }
}

/// Splits a proven-in-bounds index expression into `('const . k)` or `(base-sym . off)` (with `0 <= off <= 65544 - w`),
/// canonicalizing linear offsets and exact equality aliases so nearby accesses share one `l.ptr.add` base pointer.
pub fn xa_air_rt_s_split_base_off(idx_src: Val, extra_off: Val, w: Val, env: Val, fs: Val) -> Val {
    let l = xa_air_rt_s_lin(idx_src, env, fs);
    if l.is_none() {
        None
    } else {
        let atom = head(l);
        let k = (tail(l) + extra_off);
        let max_off = (65544 - w);
        if (atom == xa_air_rt_s_zero()) {
            if ((k >= 0) && ((k + w) <= 2147483647)) {
                cons(sym("const"), k)
            } else {
                None
            }
        } else if al_eq(xa_sb_get_val(atom, env), sym("i64")) {
            let rr = xa_air_rt_s_eq_root(fs, fs, atom, k, max_off, env, None, 0);
            if ((tail(rr) >= 0) && (tail(rr) <= max_off)) {
                cons(string_to_symbol(head(rr)), tail(rr))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Maps byte width 1/2/4/8 to its Alien-S v2 memory type symbol (`i8`/`i16`/`i32`/`i64`).
pub fn xa_air_rt_s_mem_sym(w: Val) -> Val {
    if (w == 1) {
        sym("i8")
    } else if (w == 2) {
        sym("i16")
    } else if (w == 4) {
        sym("i32")
    } else {
        sym("i64")
    }
}

/// Maximum unsigned value for sub-64-bit store widths 1/2/4, or -1 for u64.
pub fn xa_air_rt_s_vmax(w: Val) -> Val {
    if (w == 1) {
        255
    } else if (w == 2) {
        65535
    } else if (w == 4) {
        4294967295
    } else {
        -1
    }
}

/// Single-node non-recursive check that expression `e` lies in `[0, vmax]` (literals, narrow reads, linear bounds).
pub fn xa_air_rt_s_val_atom_in_range_p(e: Val, vmax: Val, env: Val, fs: Val) -> Val {
    if (numberp(e) && (!f64p(e))) {
        ((e >= 0) && (e <= vmax))
    } else if (!(xa_air_rt_s_read_span(e, env)).is_none()) {
        let rw = nth(3, xa_air_rt_s_read_span(e, env));
        ((rw < 8) && ((xa_air_opt_pow2_val((8 * rw), 1) - 1) <= vmax))
    } else {
        let l = xa_air_rt_s_lin(e, env, fs);
        let hi = (if al_truthy(&(xa_air_rt_s_nonneg_p(fs, l))) { xa_air_rt_s_upper(e, env, fs) } else { None });
        ((!hi.is_none()) && (hi <= vmax))
    }
}

/// Tail-recursive worklist proving every `(expr vmax fs)` obligation in `stk` lies in `[0, vmax]` (`vmax = 2^k - 1`).
pub fn xa_air_rt_s_val_range_loop(stk: Val, env: Val, fuel: Val) -> Val {
    if stk.is_none() {
        true
    } else if (fuel <= 0) {
        None
    } else {
        let it = head(stk);
        let rest = tail(stk);
        let e = nth(0, it);
        let vmax = nth(1, it);
        let fs = nth(2, it);
        if (vmax < 0) {
            None
        } else if al_truthy(&(xa_air_rt_s_val_atom_in_range_p(e, vmax, env, fs))) {
            xa_air_rt_s_val_range_loop(rest, env, al_wrap((fuel - 1)))
        } else if (al_truthy(&(xa_air_rt_s_form_p(e, 3))) && al_eq(head(e), sym("bit-and"))) {
            if (al_truthy(&(xa_air_rt_s_val_atom_in_range_p(nth(1, e), vmax, env, fs))) ||
                al_truthy(&(xa_air_rt_s_val_atom_in_range_p(nth(2, e), vmax, env, fs)))) {
                xa_air_rt_s_val_range_loop(rest, env, al_wrap((fuel - 1)))
            } else {
                xa_air_rt_s_val_range_loop(cons(vec![nth(2, e), vmax, fs], rest), env, al_wrap((fuel - 1)))
            }
        } else if (al_truthy(&(xa_air_rt_s_form_p(e, 3))) &&
            (al_eq(head(e), sym("bit-or")) || al_eq(head(e), sym("bit-xor")))) {
            xa_air_rt_s_val_range_loop(cons(vec![nth(1, e), vmax, fs], cons(vec![nth(2, e), vmax, fs], rest)), env, al_wrap((fuel - 1)))
        } else if (al_truthy(&(xa_air_rt_s_form_p(e, 3))) &&
            al_eq(head(e), sym("shr")) &&
            numberp(nth(2, e)) &&
            (!(f64p(nth(2, e))))) {
            let n = al_mod((al_mod(nth(2, e), 64) + 64), 64);
            if ((n > 0) && ((xa_air_opt_pow2_val((64 - n), 1) - 1) <= vmax)) {
                xa_air_rt_s_val_range_loop(rest, env, al_wrap((fuel - 1)))
            } else if ((n > 0) && (n <= 30)) {
                let hi = (((vmax + 1) * xa_air_opt_pow2_val(n, 1)) - 1);
                xa_air_rt_s_val_range_loop(cons(vec![nth(1, e), (if (hi > 9223372036854775807) { 9223372036854775807 } else { hi }), fs], rest), env, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if (al_truthy(&(xa_air_rt_s_form_p(e, 4))) && al_eq(head(e), sym("if"))) {
            xa_air_rt_s_val_range_loop(cons(
                vec![nth(2, e), vmax, xa_air_rt_s_cond_facts(nth(1, e), true, env, fs)],
                cons(vec![nth(3, e), vmax, xa_air_rt_s_cond_facts(nth(1, e), None, env, fs)], rest)
            ), env, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// True when expression `e` is statically proven to lie in `[0, vmax]` (with `vmax = 2^k - 1`), eliding `l.ugt`.
pub fn xa_air_rt_s_val_in_range_p(e: Val, vmax: Val, env: Val, fs: Val, fuel: Val) -> Val {
    xa_air_rt_s_val_range_loop(vec![vec![e, vmax, fs]], env, al_wrap((fuel * 4)))
}

/// Emits a proven-in-bounds slice load, sharing `ptr+` base pointers across offsets and direct displacements for constants.
pub fn xa_air_rt_s_emit_elided_load(w: Val, extra_off: Val, sl: Val, idx_src: Val, idx: Val, env: Val, fs: Val) -> Val {
    let ptr = head(sl);
    let slen = nth(1, sl);
    let ms = xa_air_rt_s_mem_sym(w);
    let sp = xa_air_rt_s_split_base_off(idx_src, extra_off, w, env, fs);
    if ((!sp.is_none()) && al_eq(head(sp), sym("const"))) {
        let ld = vec![sym("load"), ms, ptr, tail(sp)];
        if (w == 8) {
            ld
        } else {
            vec![sym("zext"), sym("i64"), ld]
        }
    } else if ((w == 8) && (extra_off == 0)) {
        vec![sym("load"), sym("i64"), ptr, idx]
    } else if ((!sp.is_none()) && (tail(sp) > 0)) {
        vec![sym("xa-s-load-w"), w, tail(sp), sym("none"), ptr, slen, head(sp)]
    } else if ((!sp.is_none()) && ((w == 2) || (w == 4))) {
        vec![sym("zext"), sym("i64"), vec![sym("load"), ms, vec![sym("ptr+"), ptr, head(sp)], 0]]
    } else if (extra_off == 0) {
        if (w == 8) {
            vec![sym("load"), sym("i64"), ptr, idx]
        } else if (w == 1) {
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), ptr, idx]]
        } else {
            vec![sym("xa-s-load-w"), w, 0, sym("none"), ptr, slen, idx]
        }
    } else {
        vec![sym("xa-s-load-w"), w, extra_off, sym("none"), ptr, slen, idx]
    }
}

/// Emits a proven-in-bounds slice store, sharing `ptr+` base pointers and dropping `l.ugt` when value range is proven.
pub fn xa_air_rt_s_emit_elided_store(w: Val, extra_off: Val, sl: Val, idx_src: Val, idx: Val, val_src: Val, val: Val, env: Val, fs: Val) -> Val {
    let ptr = head(sl);
    let slen = nth(1, sl);
    let ms = xa_air_rt_s_mem_sym(w);
    let vmax = xa_air_rt_s_vmax(w);
    let lit_ok = ((vmax >= 0) && (numberp(val) && ((!f64p(val)) && ((val >= 0) && (val <= vmax)))));
    let val_ok = if (w == 8) {
        true
    } else {
        if al_truthy(&(lit_ok)) {
            lit_ok
        } else {
            xa_air_rt_s_val_in_range_p(val_src, vmax, env, fs, 8)
        }
    };
    let sp = xa_air_rt_s_split_base_off(idx_src, extra_off, w, env, fs);
    let vform = (if (w == 8) { val } else { vec![sym("trunc"), ms, val] });
    if (al_truthy(&(val_ok)) && (!sp.is_none()) && al_eq(head(sp), sym("const"))) {
        vec![sym("store"), ms, ptr, tail(sp), vform]
    } else if ((!sp.is_none()) && al_eq(head(sp), sym("const"))) {
        if (w == 1) {
            vec![sym("xa-s-byte-put"), sym("none"), ptr, slen, tail(sp), val]
        } else {
            vec![sym("xa-s-put-w"), w, 0, sym("none"), ptr, slen, tail(sp), val]
        }
    } else if (((w == 8) || al_truthy(&(lit_ok))) && (!sp.is_none()) && (tail(sp) > 0)) {
        vec![sym("xa-s-put-w"), w, tail(sp), sym("none"), ptr, slen, head(sp), val]
    } else if (al_truthy(&(val_ok)) && (!sp.is_none()) && ((tail(sp) > 0) || (w == 2) || (w == 4))) {
        vec![sym("store"), ms, vec![sym("ptr+"), ptr, head(sp)], tail(sp), vform]
    } else if (al_truthy(&(val_ok)) && (extra_off == 0) && ((w == 1) || (w == 8))) {
        vec![sym("store"), ms, ptr, idx, vform]
    } else if ((!sp.is_none()) && (tail(sp) > 0)) {
        vec![sym("xa-s-put-w"), w, tail(sp), sym("none"), ptr, slen, head(sp), val]
    } else if ((w == 1) && (extra_off == 0)) {
        vec![sym("xa-s-byte-put"), sym("none"), ptr, slen, idx, val]
    } else {
        vec![sym("xa-s-put-w"), w, extra_off, sym("none"), ptr, slen, idx, val]
    }
}

/// Records proven natural base alignment (`2`, `4`, or `8` bytes) for slice `sl` only when `idx` is an integer literal
/// divisible by `w` (`idx mod w == 0`, so `(base | idx) & (w-1) == 0` / `(base + idx) & (w-1) == 0` strictly implies `base mod w == 0`).
pub fn xa_air_rt_s_add_mmio_align(sl: Val, idx: Val, w: Val, fs: Val) -> Val {
    if ((w >= 2) && numberp(idx) && (!f64p(idx)) && (al_mod(idx, w) == 0)) {
        let n = symbol_to_string(nth(1, sl));
        let z = xa_air_rt_s_zero();
        let fs1 = xa_air_rt_s_fact_add(fs, concat("xa-s-al2-", n), z, 0);
        let fs2 = (if (w >= 4) { xa_air_rt_s_fact_add(fs1, concat("xa-s-al4-", n), z, 0) } else { fs1 });
        if (w == 8) {
            xa_air_rt_s_fact_add(fs2, concat("xa-s-al8-", n), z, 0)
        } else {
            fs2
        }
    } else {
        fs
    }
}

/// True when `fs` already proves slice `sl` is naturally `w`-byte aligned and `idx` is an aligned constant offset.
pub fn xa_air_rt_s_mmio_aligned_p(sl: Val, idx: Val, w: Val, fs: Val) -> Val {
    if (w == 1) {
        true
    } else {
        if numberp(idx) {
            if (!f64p(idx)) {
                if (al_mod(idx, w) == 0) {
                    xa_air_rt_s_direct_p(fs, concat((if (w == 8) { "xa-s-al8-" } else { (if (w == 4) { "xa-s-al4-" } else { "xa-s-al2-" }) }), symbol_to_string(nth(1, sl))), xa_air_rt_s_zero(), 0)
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

/// Describes a checked read as (slice index span width), or nil for a different expression.
pub fn xa_air_rt_s_read_span(e: Val, env: Val) -> Val {
    if (!pairp(e)) {
        None
    } else if al_truthy(&(xa_air_rt_s_form_p(e, 3))) {
        let op = head(e);
        if al_eq(op, sym("at")) {
            vec![nth(1, e), nth(2, e), 1, 1]
        } else if al_eq(op, sym("load-u16")) {
            vec![nth(1, e), nth(2, e), 2, 2]
        } else if al_eq(op, sym("load-u32")) {
            vec![nth(1, e), nth(2, e), 4, 4]
        } else if al_eq(op, sym("load-u64")) {
            vec![nth(1, e), nth(2, e), 8, 8]
        } else if al_eq(op, sym("mmio-load-u8")) {
            vec![nth(1, e), nth(2, e), 1, 1]
        } else if al_eq(op, sym("mmio-load-u16")) {
            vec![nth(1, e), nth(2, e), 2, 2]
        } else if al_eq(op, sym("mmio-load-u32")) {
            vec![nth(1, e), nth(2, e), 4, 4]
        } else if al_eq(op, sym("mmio-load-u64")) {
            vec![nth(1, e), nth(2, e), 8, 8]
        } else if al_eq(op, sym("atomic-load-acq-u64")) {
            vec![nth(1, e), nth(2, e), 8, 8]
        } else {
            None
        }
    } else if (al_eq(head(e), sym("atomic-xadd-u64!")) && al_truthy(&(xa_air_rt_s_form_p(e, 4)))) {
        vec![nth(1, e), nth(2, e), 8, 8]
    } else if (al_eq(head(e), sym("atomic-cas-u64!")) && al_truthy(&(xa_air_rt_s_form_p(e, 5)))) {
        vec![nth(1, e), nth(2, e), 8, 8]
    } else if (al_eq(head(e), sym("field-get")) && al_truthy(&(xa_air_rt_s_form_p(e, 5)))) {
        let fld = xa_air_rt_s_lookup_field(nth(1, e), nth(2, e), env);
        vec![nth(3, e), nth(4, e), (nth(0, fld) + nth(1, fld)), nth(1, fld)]
    } else {
        None
    }
}

/// Learns the minimum length and index bounds on the continuation of a checked access.
/// Linearization uses entry facts; the caller ensures neither operand is shadowed in fs.
pub fn xa_air_rt_s_after_access(sl: Val, index: Val, span: Val, env: Val, entry: Val, fs: Val) -> Val {
    let n = symbol_to_string(nth(1, sl));
    let z = xa_air_rt_s_zero();
    let idx = xa_air_rt_s_rel_lin(index, env, entry);
    let next = xa_air_rt_s_fact_add(fs, z, n, (0 - span));
    if idx.is_none() {
        next
    } else {
        xa_air_rt_s_fact_add(xa_air_rt_s_fact_add(next, z, head(idx), tail(idx)), head(idx), n, (0 - (tail(idx) + span)))
    }
}

/// Worklist walk learning bounds and MMIO alignment from strictly evaluated checked reads (never into if/and/or).
pub fn xa_air_rt_s_after_read_loop(stk: Val, env: Val, entry: Val, fs: Val) -> Val {
    if stk.is_none() {
        fs
    } else {
        let e = head(stk);
        let rest = tail(stk);
        let span = xa_air_rt_s_read_span(e, env);
        if (!span.is_none()) {
            let sl = xa_air_rt_s_slice(head(span), env);
            let op = head(e);
            let fs1 = xa_air_rt_s_after_access(sl, nth(1, span), nth(2, span), env, entry, fs);
            let fs2 = (if al_eq(op, sym("mmio-load-u16")) { xa_air_rt_s_add_mmio_align(sl, nth(1, span), 2, fs1) } else { (if al_eq(op, sym("mmio-load-u32")) { xa_air_rt_s_add_mmio_align(sl, nth(1, span), 4, fs1) } else { (if (al_eq(op, sym("mmio-load-u64")) ||
                al_eq(op, sym("atomic-load-acq-u64")) ||
                al_eq(op, sym("atomic-xadd-u64!")) ||
                al_eq(op, sym("atomic-cas-u64!"))) { xa_air_rt_s_add_mmio_align(sl, nth(1, span), 8, fs1) } else { fs1 }) }) });
            xa_air_rt_s_after_read_loop(cons(nth(1, span), rest), env, entry, fs2)
        } else if (pairp(e) && al_truthy(&(xa_air_proper_list_p(e)))) {
            let op = head(e);
            let n = xa_list_len(e);
            if ((n == 2) && al_truthy(&(xa_air_rt_s_unop_p(op)))) {
                xa_air_rt_s_after_read_loop(cons(nth(1, e), rest), env, entry, fs)
            } else if ((n == 3) && (al_truthy(&(xa_air_rt_s_binop_p(op))) || al_truthy(&(xa_air_rt_s_shift_p(op))))) {
                xa_air_rt_s_after_read_loop(cons(nth(1, e), cons(nth(2, e), rest)), env, entry, fs)
            } else {
                xa_air_rt_s_after_read_loop(rest, env, entry, fs)
            }
        } else {
            xa_air_rt_s_after_read_loop(rest, env, entry, fs)
        }
    }
}

/// Learn from strictly evaluated checked reads (and MMIO alignment), never from unchecked or conditional subexpressions.
pub fn xa_air_rt_s_after_read(e: Val, env: Val, entry: Val, fs: Val) -> Val {
    xa_air_rt_s_after_read_loop(vec![e], env, entry, fs)
}

/// Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names).
pub fn xa_air_rt_s_bindings(bs: Val, env: Val, fs: Val, acc: Val, names: Val) -> Val {
    if bs.is_none() {
        vec![reverse(acc), env, fs, names]
    } else {
        let b = head(bs);
        let valid = if (al_truthy(&(xa_air_rt_s_form_p(b, 3))) && al_eq(nth(1, b), sym("i64"))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name i64 initializer)")
        };
        let nm = xa_air_rt_s_name(head(b));
        let e = nth(2, b);
        let init = xa_air_rt_s_expr(e, sym("i64"), env, fs);
        xa_air_rt_s_bindings(tail(bs), xa_sb_put(nm, sym("i64"), env), xa_air_rt_s_assign(xa_air_rt_s_after_read(e, env, fs, fs), nm, e, env), cons(vec![head(b), sym("i64"), init], acc), cons(nm, names))
    }
}

/// Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
/// Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
/// Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
pub fn xa_air_rt_s_let_bindings(bs: Val, outer_env: Val, body_env: Val, fs0: Val, fs: Val, seen: Val, acc: Val, syms: Val) -> Val {
    if bs.is_none() {
        vec![reverse(acc), body_env, fs, xa_air_rt_s_sym_names(syms, None)]
    } else {
        let b = head(bs);
        let valid = if (al_truthy(&(xa_air_rt_s_form_p(b, 3))) && al_eq(nth(1, b), sym("i64"))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name i64 initializer)")
        };
        let nm = xa_air_rt_s_name(head(b));
        let dup = if (xa_sb_get(nm, seen)).is_none() {
            true
        } else {
            panic!("{}", concat("Alien-S: duplicate let binding ", nm))
        };
        let e = nth(2, b);
        let init = xa_air_rt_s_expr(e, sym("i64"), outer_env, fs0);
        let fs1 = if al_truthy(&(xa_air_rt_s_mentions_p(vec![e], syms))) {
            xa_air_rt_s_elim(fs, nm)
        } else {
            xa_air_rt_s_assign(xa_air_rt_s_after_read(e, outer_env, fs0, fs), nm, e, outer_env)
        };
        xa_air_rt_s_let_bindings(tail(bs), outer_env, xa_sb_put(nm, sym("i64"), body_env), fs0, fs1, xa_sb_put(nm, true, seen), cons(vec![head(b), sym("i64"), init], acc), cons(head(b), syms))
    }
}

/// Converts bound symbols to their name strings.
pub fn xa_air_rt_s_sym_names(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_air_rt_s_sym_names(tail(syms), cons(symbol_to_string(head(syms)), acc))
    }
}

/// Expands statements in order, threading facts; returns (stmts facts exits brk).
/// After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
pub fn xa_air_rt_s_stmts(xs: Val, env: Val, fs: Val, brk: Val, acc: Val, exits: Val) -> Val {
    if xs.is_none() {
        vec![reverse(acc), fs, exits, brk]
    } else {
        let ys = xa_air_rt_s_bl_ret_pair(xs, env);
        let r = xa_air_rt_s_stmt(head(ys), env, fs, brk);
        xa_air_rt_s_stmts(tail(ys), env, (if al_truthy(&(nth(2, r))) { fs } else { nth(1, r) }), nth(3, r), cons(nth(0, r), acc), (if al_truthy(&(exits)) { exits } else { nth(2, r) }))
    }
}

/// Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside).
pub fn xa_air_rt_s_scope(head_2: Val, b: Val, body: Val, brk: Val) -> Val {
    let r = xa_air_rt_s_stmts(body, nth(1, b), nth(2, b), brk, None, None);
    let names = nth(3, b);
    vec![
        cons(head_2, cons(nth(0, b), nth(0, r))),
        xa_air_rt_s_elim_all(nth(1, r), names),
        nth(2, r),
        xa_air_rt_s_brk_elim(nth(3, r), brk, names, None)
    ]
}

/// Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt.
pub fn xa_air_rt_s_arm(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    let r = xa_air_rt_s_stmts(vec![x], env, fs, brk, None, None);
    vec![head(nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
}

/// Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded.
pub fn xa_air_rt_s_while_fix(x: Val, env: Val, base: Val, cands: Val, brk: Val) -> Val {
    let head_2 = xa_air_rt_s_fact_add_all(base, cands);
    let c = xa_air_rt_s_expr(xa_air_rt_s_fold_and(nth(1, x), env, head_2), sym("bool"), env, head_2);
    let r = xa_air_rt_s_stmts(tail(tail(x)), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, head_2), None, None, None);
    let kept = (if al_truthy(&(nth(2, r))) { cands } else { xa_air_rt_s_provable(nth(1, r), cands, None) });
    if (xa_list_len(kept) < xa_list_len(cands)) {
        xa_air_rt_s_while_fix(x, env, base, kept, brk)
    } else {
        vec![
            cons(sym("while"), cons(c, nth(0, r))),
            xa_air_rt_s_join_all(nth(3, r), xa_air_rt_s_cond_facts(nth(1, x), None, env, head_2)),
            None,
            brk
        ]
    }
}

/// Expands a checked aligned 64-bit atomic slice op (`atomic-load-acq-u64`, `atomic-store-rel-u64!`,
/// `atomic-cas-u64!`, `atomic-xadd-u64!`), reusing BCE bounds mode and proven 8-byte alignment facts from `fs`.
pub fn xa_air_rt_s_atomic_form(x: Val, env: Val, fs: Val) -> Val {
    let op = head(x);
    let is_ld = al_eq(op, sym("atomic-load-acq-u64"));
    let sl = if al_truthy(&(is_ld)) {
        xa_air_rt_s_slice(nth(1, x), env)
    } else {
        xa_air_rt_s_mut_slice(nth(1, x), env)
    };
    let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 8, env, fs);
    let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
    let al_p = xa_air_rt_s_mmio_aligned_p(sl, idx, 8, fs);
    let tag = cons(al_p, mode);
    let base_args = vec![tag, head(sl), nth(1, sl), nth(3, sl), idx];
    if al_truthy(&(is_ld)) {
        if (al_truthy(&(al_p)) && al_eq(mode, sym("none"))) {
            vec![sym("load-acq"), sym("i64"), head(sl), idx]
        } else {
            cons(sym("xa-s-atomic-load"), base_args)
        }
    } else if al_eq(op, sym("atomic-store-rel-u64!")) {
        let val = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs);
        if (al_truthy(&(al_p)) && al_eq(mode, sym("none"))) {
            vec![sym("store-rel"), sym("i64"), head(sl), idx, val]
        } else {
            cons(sym("xa-s-atomic-store"), append(base_args, vec![val]))
        }
    } else if al_eq(op, sym("atomic-xadd-u64!")) {
        let delta = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs);
        if (al_truthy(&(al_p)) && al_eq(mode, sym("none"))) {
            vec![sym("xadd"), sym("i64"), head(sl), idx, delta]
        } else {
            cons(sym("xa-s-atomic-xadd"), append(base_args, vec![delta]))
        }
    } else {
        let exp = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs);
        let des = xa_air_rt_s_expr(nth(4, x), sym("i64"), env, fs);
        cons(sym("xa-s-atomic-cas"), append(base_args, vec![exp, des]))
    }
}

/// Keeps the slice's raw ABI base for alignment and selects residual bounds mode from `fs`.
/// Emits a direct volatile load when bounds and natural base+offset alignment are already proven in `fs`.
pub fn xa_air_rt_s_mmio_form(x: Val, env: Val, fs: Val, write_p: Val) -> Val {
    let op = head(x);
    let w = (if (al_eq(op, sym("mmio-load-u8")) || al_eq(op, sym("mmio-put-u8!"))) { 1 } else { (if (al_eq(op, sym("mmio-load-u16")) || al_eq(op, sym("mmio-put-u16!"))) { 2 } else { (if (al_eq(op, sym("mmio-load-u32")) || al_eq(op, sym("mmio-put-u32!"))) { 4 } else { 8 }) }) });
    let sl = if al_truthy(&(write_p)) {
        xa_air_rt_s_mut_slice(nth(1, x), env)
    } else {
        xa_air_rt_s_slice(nth(1, x), env)
    };
    let mode = xa_air_rt_s_check_mode(nth(2, x), sl, w, env, fs);
    let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
    let args = vec![cons(w, mode), head(sl), nth(1, sl), nth(3, sl), idx];
    if al_truthy(&(write_p)) {
        cons(sym("xa-s-mmio-put"), append(args, vec![xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs)]))
    } else if (al_eq(mode, sym("none")) && al_truthy(&(xa_air_rt_s_mmio_aligned_p(sl, idx, w, fs)))) {
        if (w == 8) {
            vec![sym("load-vol"), sym("i64"), head(sl), idx]
        } else {
            vec![sym("zext"), sym("i64"), vec![sym("load-vol"), xa_air_rt_s_mem_sym(w), head(sl), idx]]
        }
    } else {
        cons(sym("xa-s-mmio-load"), args)
    }
}

/// Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
/// of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
pub fn xa_air_rt_s_stmt(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    if (!(pairp(x) && al_truthy(&(xa_air_proper_list_p(x))))) {
        panic!("{}", "Alien-S: expected a statement");
    } else {
        let op = head(x);
        let n = xa_list_len(x);
        if (al_eq(op, sym("return")) && (n == 2)) {
            vec![vec![sym("ret"), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)], fs, true, brk]
        } else if (al_eq(op, sym("set!")) && (n == 3)) {
            let v = nth(1, x);
            if al_eq(xa_air_rt_s_binding(v, env), sym("i64")) {
                vec![
                    vec![sym("set!"), v, xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)],
                    xa_air_rt_s_assign(xa_air_rt_s_after_read(nth(2, x), env, fs, fs), symbol_to_string(v), nth(2, x), env),
                    None,
                    brk
                ]
            } else {
                panic!("{}", "Alien-S: slice parameters cannot be assigned");
            }
        } else if (al_eq(op, sym("put!")) && (n == 4)) {
            let sl = xa_air_rt_s_mut_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let fs1 = xa_air_rt_s_after_read(nth(2, x), env, fs, fs);
            let val = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs1);
            let fs2 = xa_air_rt_s_after_read(nth(3, x), env, fs1, fs1);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, 1, env, fs1);
            vec![
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_store(1, 0, sl, nth(2, x), idx, nth(3, x), val, env, fs1)
                } else {
                    vec![sym("xa-s-byte-put"), mode, head(sl), nth(1, sl), idx, val]
                },
                xa_air_rt_s_after_access(sl, nth(2, x), 1, env, fs2, fs2),
                None,
                brk
            ]
        } else if ((al_eq(op, sym("put-u16!")) || al_eq(op, sym("put-u32!")) || al_eq(op, sym("put-u64!"))) &&
            (n == 4)) {
            let w = (if al_eq(op, sym("put-u16!")) { 2 } else { (if al_eq(op, sym("put-u32!")) { 4 } else { 8 }) });
            let sl = xa_air_rt_s_mut_slice(nth(1, x), env);
            let idx = xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs);
            let fs1 = xa_air_rt_s_after_read(nth(2, x), env, fs, fs);
            let val = xa_air_rt_s_expr(nth(3, x), sym("i64"), env, fs1);
            let fs2 = xa_air_rt_s_after_read(nth(3, x), env, fs1, fs1);
            let mode = xa_air_rt_s_check_mode(nth(2, x), sl, w, env, fs1);
            vec![
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_store(w, 0, sl, nth(2, x), idx, nth(3, x), val, env, fs1)
                } else {
                    vec![sym("xa-s-put-w"), w, 0, mode, head(sl), nth(1, sl), idx, val]
                },
                xa_air_rt_s_after_access(sl, nth(2, x), w, env, fs2, fs2),
                None,
                brk
            ]
        } else if (al_truthy(&(xa_air_rt_in_list_p(
                op,
                vec![sym("mmio-put-u8!"), sym("mmio-put-u16!"), sym("mmio-put-u32!"), sym("mmio-put-u64!")]
            ))) &&
            (n == 4)) {
            let w = (if al_eq(op, sym("mmio-put-u8!")) { 1 } else { (if al_eq(op, sym("mmio-put-u16!")) { 2 } else { (if al_eq(op, sym("mmio-put-u32!")) { 4 } else { 8 }) }) });
            let sl = xa_air_rt_s_mut_slice(nth(1, x), env);
            vec![
                xa_air_rt_s_mmio_form(x, env, fs, true),
                xa_air_rt_s_add_mmio_align(sl, nth(2, x), w, xa_air_rt_s_after_access(sl, nth(2, x), w, env, fs, fs)),
                None,
                brk
            ]
        } else if al_truthy(&(xa_air_rt_s_isa_stmt_p(op))) {
            vec![xa_air_rt_s_expand_isa_stmt(x, env, fs), fs, None, brk]
        } else if (al_eq(op, sym("let-mv")) && (n >= 4) && al_truthy(&(xa_air_proper_list_p(nth(1, x))))) {
            xa_air_rt_s_expand_let_mv(x, env, fs, brk)
        } else if (((al_eq(op, sym("atomic-store-rel-u64!")) || al_eq(op, sym("atomic-xadd-u64!"))) && (n == 4)) ||
            (al_eq(op, sym("atomic-cas-u64!")) && (n == 5))) {
            let sl = xa_air_rt_s_mut_slice(nth(1, x), env);
            vec![
                xa_air_rt_s_atomic_form(x, env, fs),
                xa_air_rt_s_add_mmio_align(sl, nth(2, x), 8, xa_air_rt_s_after_access(sl, nth(2, x), 8, env, fs, fs)),
                None,
                brk
            ]
        } else if ((n == 1) &&
            al_truthy(&(xa_air_rt_in_list_p(op, vec![sym("fence-acq"), sym("fence-rel"), sym("fence-seq")])))) {
            vec![
                vec![
                    sym("fence"),
                    (if al_eq(op, sym("fence-acq")) { sym("io-acq") } else { (if al_eq(op, sym("fence-rel")) { sym("io-rel") } else { sym("io-seq") }) })
                ],
                fs,
                None,
                brk
            ]
        } else if (al_eq(op, sym("field-put!")) && (n == 6)) {
            let fld = xa_air_rt_s_lookup_field(nth(1, x), nth(2, x), env);
            let off = nth(0, fld);
            let w = nth(1, fld);
            let sl = xa_air_rt_s_mut_slice(nth(3, x), env);
            let idx = xa_air_rt_s_expr(nth(4, x), sym("i64"), env, fs);
            let fs1 = xa_air_rt_s_after_read(nth(4, x), env, fs, fs);
            let val = xa_air_rt_s_expr(nth(5, x), sym("i64"), env, fs1);
            let fs2 = xa_air_rt_s_after_read(nth(5, x), env, fs1, fs1);
            let mode = xa_air_rt_s_check_mode(nth(4, x), sl, (off + w), env, fs1);
            vec![
                if al_eq(mode, sym("none")) {
                    xa_air_rt_s_emit_elided_store(w, off, sl, nth(4, x), idx, nth(5, x), val, env, fs1)
                } else {
                    vec![sym("xa-s-put-w"), w, off, mode, head(sl), nth(1, sl), idx, val]
                },
                xa_air_rt_s_after_access(sl, nth(4, x), (off + w), env, fs2, fs2),
                None,
                brk
            ]
        } else if (al_eq(op, sym("break")) && (n == 1)) {
            if al_eq(brk, sym("none")) {
                panic!("{}", "Alien-S: break outside while");
            } else {
                vec![vec![sym("break")], fs, true, cons(fs, brk)]
            }
        } else if (al_eq(op, sym("let")) && (n >= 3) && al_truthy(&(xa_air_proper_list_p(nth(1, x))))) {
            xa_air_rt_s_scope(sym("let"), xa_air_rt_s_let_bindings(nth(1, x), env, env, fs, fs, HashMap::new(), None, None), tail(tail(x)), brk)
        } else if (al_eq(op, sym("let*")) && (n >= 3) && al_truthy(&(xa_air_proper_list_p(nth(1, x))))) {
            xa_air_rt_s_scope(sym("let*"), xa_air_rt_s_bindings(nth(1, x), env, fs, None, None), tail(tail(x)), brk)
        } else if (al_eq(op, sym("if")) && ((n == 3) || (n == 4))) {
            let c = xa_air_rt_s_expr(xa_air_rt_s_fold_cond(nth(1, x), env, fs), sym("bool"), env, fs);
            let rt = xa_air_rt_s_arm(nth(2, x), env, xa_air_rt_s_cond_facts(nth(1, x), true, env, fs), brk);
            let fe = xa_air_rt_s_cond_facts(nth(1, x), None, env, fs);
            let re = if (n == 4) {
                xa_air_rt_s_arm(nth(3, x), env, fe, nth(3, rt))
            } else {
                vec![None, fe, None, nth(3, rt)]
            };
            let ext = nth(2, rt);
            let exe = nth(2, re);
            vec![
                xa_air_rt_s_emit_if_fused(c, nth(0, rt), nth(0, re), (n == 4)),
                (if (al_truthy(&(ext)) && al_truthy(&(exe))) { fs } else { (if al_truthy(&(ext)) { nth(1, re) } else { (if al_truthy(&(exe)) { nth(1, rt) } else { xa_air_rt_s_join(nth(1, rt), nth(1, re)) }) }) }),
                (if al_truthy(&(ext)) { exe } else { None }),
                nth(3, re)
            ]
        } else if (al_eq(op, sym("while")) && (n >= 3)) {
            xa_air_rt_s_while(x, env, fs, brk)
        } else if al_eq(op, sym("progn")) {
            let r = xa_air_rt_s_stmts(tail(x), env, fs, brk, None, None);
            vec![cons(sym("progn"), nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
        } else {
            panic!("{}", "Alien-S: unsupported statement or wrong operand count");
        }
    }
}

/// True when x is an integer literal in the i64 range (the only literals xa-air-rt-s-expr-type accepts).
pub fn xa_air_rt_s_i64_lit_p(x: Val) -> Val {
    (numberp(x) && ((!f64p(x)) && ((x >= -9223372036854775808) && (x <= 9223372036854775807))))
}

/// True when x is an integer literal or an i64 local: an operand that costs nothing to evaluate and cannot trap.
pub fn xa_air_rt_s_bl_atom_p(x: Val, env: Val) -> Val {
    if numberp(x) {
        xa_air_rt_s_i64_lit_p(x)
    } else if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        let e = xa_sb_get(symbol_to_string(x), env);
        ((!e.is_none()) && al_eq(tail(e), sym("i64")))
    } else {
        None
    }
}

/// True when x is an atom or one total ALU operation over atoms (no slice access or call, so evaluating it never traps).
pub fn xa_air_rt_s_bl_term_p(x: Val, env: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_bl_atom_p(x, env))) {
        true
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 2))) && al_truthy(&(xa_air_rt_s_unop_p(head(x))))) {
        xa_air_rt_s_bl_atom_p(nth(1, x), env)
    } else if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        (al_truthy(&(xa_air_rt_in_list_p(
                head(x),
                vec![sym("+"), sym("-"), sym("*"), sym("bit-and"), sym("bit-or"), sym("bit-xor")]
            ))) ||
            al_truthy(&(xa_air_rt_s_shift_p(head(x)))))) {
        if al_truthy(&(xa_air_rt_s_bl_atom_p(nth(1, x), env))) {
            xa_air_rt_s_bl_atom_p(nth(2, x), env)
        } else {
            None
        }
    } else {
        None
    }
}

/// Worklist check for xa-air-rt-s-bl-cond-p: k counts the comparisons seen so far (at most 4 are eager).
pub fn xa_air_rt_s_bl_cond_loop(stk: Val, env: Val, k: Val) -> Val {
    if (k > 4) {
        None
    } else if stk.is_none() {
        true
    } else {
        let c = head(stk);
        if (!(pairp(c) && al_truthy(&(xa_air_proper_list_p(c))))) {
            None
        } else if (al_eq(head(c), sym("not")) && al_truthy(&(xa_air_rt_s_form_p(c, 2)))) {
            xa_air_rt_s_bl_cond_loop(cons(nth(1, c), tail(stk)), env, k)
        } else if ((al_eq(head(c), sym("and")) || al_eq(head(c), sym("or"))) && (xa_list_len(c) >= 2)) {
            xa_air_rt_s_bl_cond_loop(xa_append_fast(tail(c), tail(stk)), env, k)
        } else if (al_truthy(&(xa_air_rt_s_form_p(c, 3))) &&
            al_truthy(&(xa_air_rt_in_list_p(
                head(c),
                vec![
                    sym("<"),
                    sym("<="),
                    sym(">"),
                    sym(">="),
                    sym("="),
                    sym("!="),
                    sym("u<"),
                    sym("u<="),
                    sym("u>"),
                    sym("u>=")
                ]
            )))) {
            if al_truthy(&(xa_air_rt_s_bl_term_p(nth(1, c), env))) {
                if al_truthy(&(xa_air_rt_s_bl_term_p(nth(2, c), env))) {
                    xa_air_rt_s_bl_cond_loop(tail(stk), env, al_wrap((k + 1)))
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

/// True when condition c is at most 4 comparisons of trap-free terms joined by and/or/not, so evaluating all of it
/// eagerly (no short circuit) has the same result and no effect.
pub fn xa_air_rt_s_bl_cond_p(c: Val, env: Val) -> Val {
    xa_air_rt_s_bl_cond_loop(vec![c], env, 0)
}

/// The comparison that holds exactly when `(op a b)` does not.
pub fn xa_air_rt_s_neg_cmp(op: Val) -> Val {
    if al_eq(op, sym("<")) {
        sym(">=")
    } else if al_eq(op, sym(">=")) {
        sym("<")
    } else if al_eq(op, sym(">")) {
        sym("<=")
    } else if al_eq(op, sym("<=")) {
        sym(">")
    } else if al_eq(op, sym("=")) {
        sym("!=")
    } else if al_eq(op, sym("!=")) {
        sym("=")
    } else if al_eq(op, sym("u<")) {
        sym("u>=")
    } else if al_eq(op, sym("u>=")) {
        sym("u<")
    } else if al_eq(op, sym("u>")) {
        sym("u<=")
    } else {
        sym("u>")
    }
}

/// Expands an eager condition (xa-air-rt-s-bl-cond-p) to an i64 that is 1 when c evaluates to pol and 0 otherwise:
/// each comparison (negated for pol false) becomes a zext bit and and/or become bitwise and/or (De Morgan).
pub fn xa_air_rt_s_bl_bits(c: Val, pol: Val, env: Val, fs: Val) -> Val {
    let op = head(c);
    if al_eq(op, sym("not")) {
        xa_air_rt_s_bl_bits(nth(1, c), (!al_truthy(&(pol))), env, fs)
    } else if (al_eq(op, sym("and")) || al_eq(op, sym("or"))) {
        let bits = xa_air_rt_s_bl_bits_args(tail(c), pol, env, fs, None);
        xa_air_rt_s_bl_fold((if al_eq(al_eq(op, sym("and")), pol) { sym("and") } else { sym("or") }), head(bits), tail(bits))
    } else {
        vec![
            sym("zext"),
            sym("i64"),
            xa_air_rt_s_expr((if al_truthy(&(pol)) { c } else { vec![xa_air_rt_s_neg_cmp(op), nth(1, c), nth(2, c)] }), sym("bool"), env, fs)
        ]
    }
}

/// Folds expanded 0/1 operands into nested binary bitwise `(op (op a b) c)` forms (a single operand is itself).
pub fn xa_air_rt_s_bl_fold(op: Val, acc: Val, xs: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_rt_s_bl_fold(op, vec![op, acc, head(xs)], tail(xs))
    }
}

/// Expands each operand of an eager and/or with xa-air-rt-s-bl-bits.
pub fn xa_air_rt_s_bl_bits_args(xs: Val, pol: Val, env: Val, fs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_bl_bits_args(tail(xs), pol, env, fs, cons(xa_air_rt_s_bl_bits(head(xs), pol, env, fs), acc))
    }
}

/// Branch-free `(if c a b)` for integer literals a/b with one of them 0 and the other 1 or a power of two, when c is
/// eager (xa-air-rt-s-bl-cond-p); nil otherwise.
pub fn xa_air_rt_s_bl_if(c: Val, a: Val, b: Val, env: Val, fs: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_i64_lit_p(a))) &&
        al_truthy(&(xa_air_rt_s_i64_lit_p(b))) &&
        ((a == 0) || (b == 0)) &&
        (!(a == b)) &&
        al_truthy(&(xa_air_rt_s_bl_cond_p(c, env))))) {
        None
    } else {
        let pol = (!(a == 0));
        let bit = (if al_truthy(&(pol)) { a } else { b });
        let k = xa_air_opt_u64_pow2_exp(xa_air_opt_u64_wrap(bit));
        if (bit == 1) {
            xa_air_rt_s_bl_bits(c, pol, env, fs)
        } else if (k >= 0) {
            vec![sym("shl"), xa_air_rt_s_bl_bits(c, pol, env, fs), k]
        } else {
            None
        }
    }
}

/// Rewrites `(if c (return a))` followed by `(return b)`, for integer literals a/b, into `(return (if c a b))`, which
/// xa-air-rt-s-bl-if can then expand branch-free; other statement lists are returned unchanged.
pub fn xa_air_rt_s_bl_ret_pair(xs: Val, env: Val) -> Val {
    let s1 = head(xs);
    let s2 = (if pairp(tail(xs)) { head(tail(xs)) } else { None });
    if (al_truthy(&(xa_air_rt_s_form_p(s1, 3))) &&
        al_eq(head(s1), sym("if")) &&
        al_truthy(&(xa_air_rt_s_form_p(nth(2, s1), 2))) &&
        al_eq(head(nth(2, s1)), sym("return")) &&
        al_truthy(&(xa_air_rt_s_form_p(s2, 2))) &&
        al_eq(head(s2), sym("return")) &&
        al_truthy(&(xa_air_rt_s_i64_lit_p(nth(1, nth(2, s1))))) &&
        al_truthy(&(xa_air_rt_s_i64_lit_p(nth(1, s2)))) &&
        al_truthy(&(xa_air_rt_s_bl_cond_p(nth(1, s1), env)))) {
        cons(
            vec![sym("return"), vec![sym("if"), nth(1, s1), nth(1, nth(2, s1)), nth(1, s2)]],
            tail(tail(xs))
        )
    } else {
        xs
    }
}

/// True when facts fs prove that eager condition c holds: assuming its negation leaves the facts contradictory.
pub fn xa_air_rt_s_proven_p(c: Val, env: Val, fs: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_bl_cond_p(c, env))) {
        (!(al_truthy(&(xa_air_rt_s_feasible_p(xa_air_rt_s_cond_facts(c, None, env, fs))))))
    } else {
        None
    }
}

/// Drops the operands of a top-level `and` that the facts (plus the earlier operands) already prove, keeping at
/// least the last operand; c is unchanged when it is not an `and`. The result evaluates the same under fs.
pub fn xa_air_rt_s_fold_and(c: Val, env: Val, fs: Val) -> Val {
    if (pairp(c) &&
        al_eq(head(c), sym("and")) &&
        al_truthy(&(xa_air_proper_list_p(c))) &&
        (xa_list_len(c) >= 3)) {
        let kept = xa_air_rt_s_fold_and_loop(tail(c), env, fs, None);
        if kept.is_none() {
            head(reverse(tail(c)))
        } else if tail(kept).is_none() {
            head(kept)
        } else {
            cons(sym("and"), kept)
        }
    } else {
        c
    }
}

/// Keeps each operand of xs not proven by fs, threading every operand's facts left to right.
pub fn xa_air_rt_s_fold_and_loop(xs: Val, env: Val, fs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_fold_and_loop(tail(xs), env, xa_air_rt_s_cond_facts(head(xs), true, env, fs), (if al_truthy(&(xa_air_rt_s_proven_p(head(xs), env, fs))) { acc } else { cons(head(xs), acc) }))
    }
}

/// Counts the residual bounds guards (accesses with a mode other than none) in an expanded statement worklist.
pub fn xa_air_rt_s_guard_count(stk: Val, k: Val) -> Val {
    if stk.is_none() {
        k
    } else if (!pairp(head(stk))) {
        xa_air_rt_s_guard_count(tail(stk), k)
    } else {
        let f = head(stk);
        let hd = head(f);
        let mode = (if (al_truthy(&(xa_air_rt_in_list_p(hd, vec![sym("xa-s-byte-at"), sym("xa-s-load-u64"), sym("xa-s-byte-put")]))) &&
            pairp(tail(f))) { nth(1, f) } else { (if (al_truthy(&(xa_air_rt_in_list_p(hd, vec![sym("xa-s-load-w"), sym("xa-s-put-w")]))) &&
            (xa_list_len(f) >= 4)) { nth(3, f) } else { (if (al_truthy(&(xa_air_rt_in_list_p(
                hd,
                vec![
                    sym("xa-s-mmio-load"),
                    sym("xa-s-mmio-put"),
                    sym("xa-s-atomic-load"),
                    sym("xa-s-atomic-store"),
                    sym("xa-s-atomic-cas"),
                    sym("xa-s-atomic-xadd")
                ]
            ))) &&
            pairp(tail(f)) &&
            pairp(nth(1, f))) { tail(nth(1, f)) } else { sym("none") }) }) });
        xa_air_rt_s_guard_count(cons(head(f), cons(tail(f), tail(stk))), (if al_eq(mode, sym("none")) { k } else { al_wrap((k + 1)) }))
    }
}

/// Length atoms (xa-s-len-NAME symbols) of the slices loop x mentions whose length fs does not prove nonnegative.
pub fn xa_air_rt_s_loop_lens(syms: Val, env: Val, fs: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let e = xa_sb_get(symbol_to_string(head(syms)), env);
        let ln = (if ((!e.is_none()) && pairp(tail(e))) { nth(1, tail(e)) } else { None });
        xa_air_rt_s_loop_lens(tail(syms), env, fs, if (ln.is_none() ||
                al_truthy(&(xa_air_rt_in_list_p(ln, acc))) ||
                al_truthy(&(xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), symbol_to_string(ln), 0)))) {
            acc
        } else {
            cons(ln, acc)
        })
    }
}

/// Adds `len >= 0` for every length atom in lens to fs.
pub fn xa_air_rt_s_nonneg_lens(lens: Val, fs: Val) -> Val {
    if lens.is_none() {
        fs
    } else {
        xa_air_rt_s_nonneg_lens(tail(lens), xa_air_rt_s_fact_add(fs, xa_air_rt_s_zero(), symbol_to_string(head(lens)), 0))
    }
}

/// Routine-DSL test that some length in lens is negative (the slow copy's branch, so the fast copy falls through).
pub fn xa_air_rt_s_lens_test(lens: Val) -> Val {
    if tail(lens).is_none() {
        vec![sym("<"), head(lens), 0]
    } else {
        cons(sym("or"), xa_air_rt_s_lens_test_loop(lens, None))
    }
}

/// Collects `(< len 0)` for each length in lens.
pub fn xa_air_rt_s_lens_test_loop(lens: Val, acc: Val) -> Val {
    if lens.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_lens_test_loop(tail(lens), cons(vec![sym("<"), head(lens), 0], acc))
    }
}

/// True when x is an integer literal or a symbol the loop never assigns (names in assigned).
pub fn xa_air_rt_s_inv_atom_p(x: Val, assigned: Val) -> Val {
    if numberp(x) {
        (!f64p(x))
    } else if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        (!(al_truthy(&(xa_air_rt_in_list_p(symbol_to_string(x), assigned)))))
    } else {
        None
    }
}

/// True when routine-DSL x is a total i64 ALU operation of two loop-invariant atoms, at least one a symbol. `and`/`or`
/// are never hoisted: in a loop test they may be the boolean short-circuit forms rather than bitwise ops.
pub fn xa_air_rt_s_inv_p(x: Val, assigned: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_form_p(x, 3))) {
        if al_truthy(&(xa_air_rt_in_list_p(
                head(x),
                vec![sym("+"), sym("-"), sym("*"), sym("shl"), sym("shr"), sym("sar"), sym("xor")]
            ))) {
            if al_truthy(&(xa_air_rt_s_inv_atom_p(nth(1, x), assigned))) {
                if al_truthy(&(xa_air_rt_s_inv_atom_p(nth(2, x), assigned))) {
                    (!(numberp(nth(1, x)) && numberp(nth(2, x))))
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

/// Replaces each loop-invariant term (xa-air-rt-s-inv-p) of routine-DSL form x by a fresh local named pfx + K;
/// st is (next-K . reversed let bindings). Returns (x' . st').
pub fn xa_air_rt_s_inv_term(x: Val, assigned: Val, pfx: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_inv_p(x, assigned))) {
        let nm = string_to_symbol(concat(pfx, head(st).to_string()));
        cons(nm, cons(al_wrap((head(st) + 1)), cons(vec![nm, sym("i64"), x], tail(st))))
    } else if (pairp(x) && al_truthy(&(xa_air_proper_list_p(x)))) {
        let r = xa_air_rt_s_inv_args(tail(x), assigned, pfx, st, None);
        cons(cons(head(x), head(r)), tail(r))
    } else {
        cons(x, st)
    }
}

/// Applies xa-air-rt-s-inv-term to each operand of a routine-DSL form.
pub fn xa_air_rt_s_inv_args(xs: Val, assigned: Val, pfx: Val, st: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), st)
    } else {
        let r = xa_air_rt_s_inv_term(head(xs), assigned, pfx, st);
        xa_air_rt_s_inv_args(tail(xs), assigned, pfx, tail(r), cons(head(r), acc))
    }
}

/// Inverts an expanded `(while c body...)` to bottom-tested form when `fs` proves eager condition `src-c` holds on
/// entry and `body` contains no `continue`, eliminating the initial jump and redundant entry test.
// local
fn xa_air_rt_s_invert_proven(stmt: Val, src_c: Val, env: Val, fs: Val) -> Val {
    if (pairp(stmt) &&
        al_eq(head(stmt), sym("while")) &&
        (!(nth(1, stmt) == vec![sym("=="), 1, 1])) &&
        al_truthy(&(xa_air_rt_s_feasible_p(fs))) &&
        al_truthy(&(xa_air_rt_s_proven_p(src_c, env, fs))) &&
        (!al_truthy(&(xa_air_rt_s_has_continue_p(tail(tail(stmt))))))) {
        cons(
            sym("while"),
            cons(
                vec![sym("=="), 1, 1],
                append(tail(tail(stmt)), vec![vec![sym("if"), vec![sym("not"), nth(1, stmt)], vec![sym("break")]]])
            )
        )
    } else {
        stmt
    }
}

/// Hoists the loop-invariant total ALU terms of an expanded `(while c body...)` test into a `let` around the loop, so
/// they are computed once (operands never change in the loop and the operations cannot trap). The locals are named
/// xa-s-inv-<loop depth>-<k>, so a nested loop's hoisted names never shadow an enclosing loop's.
pub fn xa_air_rt_s_hoist_while(stmt: Val, assigned: Val, depth: Val) -> Val {
    let r = xa_air_rt_s_inv_term(nth(1, stmt), assigned, concat("xa-s-inv-", depth.to_string(), "-"), cons(0, None));
    if tail(tail(r)).is_none() {
        stmt
    } else {
        vec![sym("let"), reverse(tail(tail(r))), cons(sym("while"), cons(head(r), tail(tail(stmt))))]
    }
}

/// Hoists invariant loop test terms and inverts the loop to bottom-tested form when entry facts prove `src-c`.
// local
fn xa_air_rt_s_hoist_and_invert(stmt: Val, src_c: Val, env: Val, fs: Val, assigned: Val, depth: Val) -> Val {
    let r = xa_air_rt_s_inv_term(nth(1, stmt), assigned, concat("xa-s-inv-", depth.to_string(), "-"), cons(0, None));
    let w1 = xa_air_rt_s_invert_proven(cons(sym("while"), cons(head(r), tail(tail(stmt)))), src_c, env, fs);
    if tail(tail(r)).is_none() {
        w1
    } else {
        vec![sym("let"), reverse(tail(tail(r))), w1]
    }
}

/// Splits non-empty list `xs` into `(prefix . last)` (tail-recursive for Stage-0).
// local
fn xa_air_rt_s_split_last(xs: Val, acc: Val) -> Val {
    if tail(xs).is_none() {
        cons(reverse(acc), head(xs))
    } else {
        xa_air_rt_s_split_last(tail(xs), cons(head(xs), acc))
    }
}

/// True when any binding in `bs` declares symbol `v` or names `v` as its type.
// local
fn xa_air_rt_s_binds_sym_p(bs: Val, v: Val) -> Val {
    if (!pairp(bs)) {
        None
    } else if (pairp(head(bs)) &&
        (al_eq(head(head(bs)), v) || (pairp(tail(head(bs))) && al_eq(nth(1, head(bs)), v)))) {
        true
    } else {
        xa_air_rt_s_binds_sym_p(tail(bs), v)
    }
}

/// Checks that worklist `wl` has <= `lim` nodes and no disallowed ops (mutating/shadowing `v`, loops, exits, calls,
/// MMIO, quoted data, or `v` appearing in a non-expression struct/field/slice name slot).
// local
fn xa_air_rt_s_unroll_body_ok_p(wl: Val, v: Val, lim: i64) -> Val {
    if (lim < 0) {
        None
    } else if wl.is_none() {
        true
    } else {
        let f = head(wl);
        if f.is_none() {
            xa_air_rt_s_unroll_body_ok_p(tail(wl), v, lim)
        } else if (!pairp(f)) {
            xa_air_rt_s_unroll_body_ok_p(tail(wl), v, al_wrap((lim - 1)))
        } else {
            let hd = head(f);
            if al_eq(hd, v) {
                None
            } else if al_truthy(&(xa_air_rt_in_list_p(
                hd,
                vec![
                    sym("while"),
                    sym("break"),
                    sym("continue"),
                    sym("return"),
                    sym("call-leaf"),
                    sym("quote"),
                    sym("quasiquote"),
                    sym("let-mv"),
                    sym("mmio-load-u8"),
                    sym("mmio-load-u16"),
                    sym("mmio-load-u32"),
                    sym("mmio-load-u64"),
                    sym("mmio-put-u8!"),
                    sym("mmio-put-u16!"),
                    sym("mmio-put-u32!"),
                    sym("mmio-put-u64!"),
                    sym("fence-acq"),
                    sym("fence-rel"),
                    sym("fence-seq"),
                    sym("x64-in8"),
                    sym("x64-in16"),
                    sym("x64-in32"),
                    sym("x64-out8!"),
                    sym("x64-out16!"),
                    sym("x64-out32!"),
                    sym("x64-rdmsr"),
                    sym("x64-wrmsr!"),
                    sym("x64-cpuid"),
                    sym("x64-rdtsc"),
                    sym("x64-rdrand"),
                    sym("x64-rdseed"),
                    sym("x64-hlt"),
                    sym("a64-mrs"),
                    sym("a64-msr!"),
                    sym("a64-rndr"),
                    sym("a64-rndrrs"),
                    sym("a64-hvc0"),
                    sym("a64-smc0"),
                    sym("a64-wfi"),
                    sym("a64-dc-cvac"),
                    sym("a64-dc-civac"),
                    sym("a64-dc-ivac"),
                    sym("a64-ic-ivau"),
                    sym("a64-dsb-sy"),
                    sym("a64-dsb-ish"),
                    sym("a64-dsb-ishst"),
                    sym("a64-isb")
                ]
            ))) {
                None
            } else if (al_eq(hd, sym("set!")) && pairp(tail(f)) && al_eq(nth(1, f), v)) {
                None
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*"))) &&
                pairp(tail(f)) &&
                al_truthy(&(xa_air_rt_s_binds_sym_p(nth(1, f), v)))) {
                None
            } else if ((al_eq(hd, sym("field-get")) || al_eq(hd, sym("field-put!"))) &&
                (xa_list_len(f) >= 4) &&
                (al_eq(nth(1, f), v) || al_eq(nth(2, f), v) || al_eq(nth(3, f), v))) {
                None
            } else if (al_truthy(&(xa_air_rt_in_list_p(
                    hd,
                    vec![
                        sym("sizeof"),
                        sym("offsetof"),
                        sym("len"),
                        sym("at"),
                        sym("at-unchecked"),
                        sym("load-u16"),
                        sym("load-u32"),
                        sym("load-u64"),
                        sym("put-u8!"),
                        sym("put-u16!"),
                        sym("put-u32!"),
                        sym("put-u64!")
                    ]
                ))) &&
                pairp(tail(f)) &&
                al_eq(nth(1, f), v)) {
                None
            } else if pairp(hd) {
                xa_air_rt_s_unroll_body_ok_p(cons(hd, xa_append_fast(tail(f), tail(wl))), v, al_wrap((lim - 1)))
            } else {
                xa_air_rt_s_unroll_body_ok_p(xa_append_fast(tail(f), tail(wl)), v, al_wrap((lim - 1)))
            }
        }
    }
}

/// Number of leading non-expression list items (operator + non-expr name/binder slots) preserved verbatim by `subst`.
// local
fn xa_air_rt_s_subst_keep_n(hd: Val) -> Val {
    if (al_eq(hd, sym("field-get")) || al_eq(hd, sym("field-put!"))) {
        4
    } else if al_eq(hd, sym("set!")) {
        2
    } else if al_truthy(&(xa_air_rt_in_list_p(
        hd,
        vec![
            sym("len"),
            sym("at"),
            sym("at-unchecked"),
            sym("load-u16"),
            sym("load-u32"),
            sym("load-u64"),
            sym("put-u8!"),
            sym("put-u16!"),
            sym("put-u32!"),
            sym("put-u64!")
        ]
    ))) {
        2
    } else {
        1
    }
}

/// Pushes `('lit . elem)` for the first `keep` items of `xs` and `('down . elem)` for the remaining expression items.
// local
fn xa_air_rt_s_push_form(xs: Val, keep: i64, rest: Val) -> Val {
    xa_air_rt_s_push_tagged_rev(reverse(xa_air_rt_s_tag_form(xs, keep, None)), rest)
}

/// Tags the first `keep` elements of `xs` as `'lit` (non-expression positions) and the rest as `'down` (expressions).
// local
fn xa_air_rt_s_tag_form(xs: Val, keep: i64, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_tag_form(tail(xs), al_wrap((keep - 1)), cons(cons((if (keep > 0) { sym("lit") } else { sym("down") }), head(xs)), acc))
    }
}

/// Pushes pre-tagged reversed worklist items onto `rest` (above their `'up` frame).
// local
fn xa_air_rt_s_push_tagged_rev(rxs: Val, rest: Val) -> Val {
    if rxs.is_none() {
        rest
    } else {
        xa_air_rt_s_push_tagged_rev(tail(rxs), cons(head(rxs), rest))
    }
}

/// Pushes `let`/`let*` binding pairs `(name init)` so each `name` stays `'lit` and each `init` substitutes as `'down`.
// local
fn xa_air_rt_s_push_binds(binds: Val, rest: Val) -> Val {
    xa_air_rt_s_push_binds_rev(reverse(binds), cons(cons(sym("up"), xa_list_len(binds)), rest))
}

/// Reversed helper for `xa-air-rt-s-push-binds`.
// local
fn xa_air_rt_s_push_binds_rev(rbs: Val, rest: Val) -> Val {
    if rbs.is_none() {
        rest
    } else {
        let b = head(rbs);
        xa_air_rt_s_push_binds_rev(tail(rbs), if (pairp(b) && pairp(tail(b))) {
            xa_air_rt_s_push_form(b, 1, cons(cons(sym("up"), xa_list_len(b)), rest))
        } else {
            cons(cons(sym("lit"), b), rest)
        })
    }
}

/// Expression-position-only substitution of `v -> k` inside a statement list (skips quotes, binders, and name slots).
// local
fn xa_air_rt_s_subst_sym_stk(stmts: Val, v: Val, k: Val) -> Val {
    let w0 = xa_air_rt_s_push_tagged_rev(reverse(xa_air_rt_s_tag_form(stmts, 0, None)), vec![cons(sym("up"), xa_list_len(stmts))]);
    xa_air_rt_s_subst_stk_loop(w0, None, v, k)
}

/// Stack machine for `xa-air-rt-s-subst-sym-stk`: `work` entries are `('down . node)`, `('lit . node)`, or `('up . n)`.
// local
fn xa_air_rt_s_subst_stk_loop(work: Val, vals: Val, v: Val, k: Val) -> Val {
    if work.is_none() {
        head(vals)
    } else {
        let item = head(work);
        let rest = tail(work);
        if al_eq(head(item), sym("up")) {
            let r = xa_air_rt_s_pop_n(vals, tail(item), None);
            xa_air_rt_s_subst_stk_loop(rest, cons(head(r), tail(r)), v, k)
        } else if al_eq(head(item), sym("lit")) {
            xa_air_rt_s_subst_stk_loop(rest, cons(tail(item), vals), v, k)
        } else {
            let nd = tail(item);
            if al_eq(nd, v) {
                xa_air_rt_s_subst_stk_loop(rest, cons(k, vals), v, k)
            } else if (!pairp(nd)) {
                xa_air_rt_s_subst_stk_loop(rest, cons(nd, vals), v, k)
            } else if al_truthy(&(xa_air_rt_in_list_p(head(nd), vec![sym("quote"), sym("quasiquote"), sym("sizeof"), sym("offsetof")]))) {
                xa_air_rt_s_subst_stk_loop(rest, cons(nd, vals), v, k)
            } else if ((al_eq(head(nd), sym("let")) || al_eq(head(nd), sym("let*"))) &&
                pairp(tail(nd)) &&
                pairp(nth(1, nd))) {
                let w_body = xa_air_rt_s_push_form(tail(tail(nd)), 0, cons(cons(sym("up"), xa_list_len(nd)), rest));
                let w_bnd = xa_air_rt_s_push_binds(nth(1, nd), w_body);
                xa_air_rt_s_subst_stk_loop(cons(cons(sym("lit"), head(nd)), w_bnd), vals, v, k)
            } else {
                let w1 = xa_air_rt_s_push_form(nd, xa_air_rt_s_subst_keep_n(head(nd)), cons(cons(sym("up"), xa_list_len(nd)), rest));
                xa_air_rt_s_subst_stk_loop(w1, vals, v, k)
            }
        }
    }
}

/// Pops `n` values from `vals` into a list in order, returning `(list . remaining-vals)`.
// local
fn xa_air_rt_s_pop_n(vals: Val, n: i64, acc: Val) -> Val {
    if (n <= 0) {
        cons(acc, vals)
    } else {
        xa_air_rt_s_pop_n(tail(vals), al_wrap((n - 1)), cons(head(vals), acc))
    }
}

/// Builds the `N`-iteration unrolled statement list for `v = lo, lo+step, ..., lo+(n-1)*step` followed by `(set! v end)`.
// local
fn xa_air_rt_s_unroll_build(prefix: Val, v: Val, cur: i64, step: i64, rem: i64, acc: Val) -> Val {
    if (rem <= 0) {
        xa_append_fast(reverse(acc), vec![vec![sym("set!"), v, cur]])
    } else {
        xa_air_rt_s_unroll_build(prefix, v, (cur + step), step, al_wrap((rem - 1)), xa_rev_prepend(xa_air_rt_s_subst_sym_stk(prefix, v, cur), acc))
    }
}

/// Fully unrolls a tiny constant-trip-count (2..8 iters) `(while (<|<= v HI) prefix... (set! v (+ v STEP)))`
/// when `fs` proves `v == LO` on entry and `prefix` is small, `v`/`HI` are unmutated, and `prefix` is exit/call/MMIO-free.
// local
fn xa_air_rt_s_try_unroll_const(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    let c = nth(1, x);
    let body = tail(tail(x));
    if (!(al_truthy(&(xa_air_rt_s_form_p(c, 3))) &&
        (al_eq(head(c), sym("<")) || al_eq(head(c), sym("<="))) &&
        symbolp(nth(1, c)) &&
        al_eq(xa_air_rt_s_binding(nth(1, c), env), sym("i64")) &&
        pairp(body) &&
        pairp(tail(body)) &&
        al_truthy(&(xa_air_rt_s_feasible_p(fs))))) {
        None
    } else {
        let v = nth(1, c);
        let vn = symbol_to_string(v);
        let z = xa_air_rt_s_zero();
        let hi = if (numberp(nth(2, c)) && (!(f64p(nth(2, c))))) {
            nth(2, c)
        } else {
            xa_air_rt_s_const_form(nth(2, c), env)
        };
        let hi_v = xa_air_rt_s_bound(fs, vn, z);
        let lo_neg = xa_air_rt_s_bound(fs, z, vn);
        let lo = (if ((!hi_v.is_none()) && (!lo_neg.is_none()) && (hi_v == (0 - lo_neg))) { hi_v } else { None });
        let sp = xa_air_rt_s_split_last(body, None);
        let prefix = head(sp);
        let last = tail(sp);
        let step = if (al_truthy(&(xa_air_rt_s_form_p(last, 3))) &&
                al_eq(head(last), sym("set!")) &&
                al_eq(nth(1, last), v) &&
                al_truthy(&(xa_air_rt_s_form_p(nth(2, last), 3))) &&
                al_eq(head(nth(2, last)), sym("+")) &&
                al_eq(nth(1, nth(2, last)), v) &&
                numberp(nth(2, nth(2, last))) &&
                (!(f64p(nth(2, nth(2, last)))))) {
            nth(2, nth(2, last))
        } else {
            None
        };
        if (!((!lo.is_none()) && (!hi.is_none()) && (!step.is_none()) && (step >= 1) && (step <= 4096))) {
            None
        } else {
            let inc_p = al_eq(head(c), sym("<="));
            let lim = (if al_truthy(&(inc_p)) { hi } else { (hi - 1) });
            let ntrips = (if (lo > lim) { 0 } else { (al_div((lim - lo), step) + 1) });
            let endv = (lo + (ntrips * step));
            let p_asgn = xa_air_rt_s_assigned(prefix, None);
            if ((ntrips >= 2) &&
                (ntrips <= 8) &&
                (endv <= 2147483647) &&
                (endv >= -2147483648) &&
                (!(al_truthy(&(xa_air_rt_in_list_p(vn, p_asgn))))) &&
                (!(al_truthy(&(xa_air_rt_s_mentions_p(vec![nth(2, c)], xa_air_rt_s_assigned(body, None)))))) &&
                al_truthy(&(xa_air_rt_s_unroll_body_ok_p(prefix, v, 80)))) {
                let unrolled = xa_air_rt_s_unroll_build(prefix, v, lo, step, ntrips, None);
                let r = xa_air_rt_s_stmts(unrolled, env, fs, brk, None, None);
                vec![cons(sym("progn"), nth(0, r)), nth(1, r), nth(2, r), nth(3, r)]
            } else {
                None
            }
        }
    }
}

/// Expands a while loop, unrolling tiny constant-trip loops or hoisting invariant test terms and versioning lengths.
pub fn xa_air_rt_s_while(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    let ur = xa_air_rt_s_try_unroll_const(x, env, fs, brk);
    if (!ur.is_none()) {
        ur
    } else {
        let assigned = xa_air_rt_s_assigned(tail(tail(x)), None);
        let d0 = xa_sb_get_val("xa-s-depth", env);
        let depth = (if d0.is_none() { 0 } else { d0 });
        let env2 = xa_sb_put("xa-s-depth", al_wrap((depth + 1)), xa_sb_put("xa-s-nover", true, env));
        let r1 = xa_air_rt_s_while_fix(x, env2, xa_air_rt_s_elim_all(fs, assigned), xa_air_rt_s_loop_cands(assigned, fs, assigned, None), brk);
        let g1 = xa_air_rt_s_guard_count(vec![head(r1)], 0);
        let lens = if ((g1 == 0) || (!(xa_sb_get("xa-s-nover", env)).is_none())) {
            None
        } else {
            xa_air_rt_s_loop_lens(xa_air_rt_s_syms(vec![x], None), env, fs, None)
        };
        if lens.is_none() {
            vec![
                xa_air_rt_s_hoist_and_invert(head(r1), nth(1, x), env, fs, assigned, depth),
                nth(1, r1),
                nth(2, r1),
                nth(3, r1)
            ]
        } else {
            let fs2 = xa_air_rt_s_nonneg_lens(lens, fs);
            let r2 = xa_air_rt_s_while_fix(x, env2, xa_air_rt_s_elim_all(fs2, assigned), xa_air_rt_s_loop_cands(assigned, fs2, assigned, None), brk);
            if (xa_air_rt_s_guard_count(vec![head(r2)], 0) < g1) {
                vec![
                    xa_air_rt_s_emit_versioned(lens, head(r1), head(r2), fs, depth, assigned),
                    xa_air_rt_s_join(nth(1, r2), nth(1, r1)),
                    None,
                    brk
                ]
            } else {
                vec![
                    xa_air_rt_s_hoist_and_invert(head(r1), nth(1, x), env, fs, assigned, depth),
                    nth(1, r1),
                    nth(2, r1),
                    nth(3, r1)
                ]
            }
        }
    }
}

/// Looks up a declared struct-layout descriptor `(size align field-map)` in env or fails with an error.
pub fn xa_air_rt_s_lookup_struct(sname: Val, env: Val) -> Val {
    let nm = xa_air_rt_s_name(sname);
    let stbl = xa_sb_get_val("xa-s-structs", env);
    let e = (if stbl.is_none() { None } else { xa_sb_get(nm, stbl) });
    if e.is_none() {
        panic!("{}", concat("Alien-S: unknown struct-layout ", nm));
    } else {
        tail(e)
    }
}

/// Looks up a field descriptor `(offset width)` inside a declared struct-layout or fails with an error.
pub fn xa_air_rt_s_lookup_field(sname: Val, fname: Val, env: Val) -> Val {
    let sd = xa_air_rt_s_lookup_struct(sname, env);
    let fnm = xa_air_rt_s_name(fname);
    let fe = xa_sb_get(fnm, nth(2, sd));
    if fe.is_none() {
        panic!("{}", concat("Alien-S: unknown field ", fnm, " in struct-layout ", xa_air_rt_s_name(sname)));
    } else {
        tail(fe)
    }
}

/// Returns the byte width of a supported struct-layout field type (`u8`/`u16`/`u32`/`u64`/`i64`) or errors.
pub fn xa_air_rt_s_field_width(ty: Val) -> Val {
    if al_eq(ty, sym("u8")) {
        1
    } else if al_eq(ty, sym("u16")) {
        2
    } else if al_eq(ty, sym("u32")) {
        4
    } else if (al_eq(ty, sym("u64")) || al_eq(ty, sym("i64"))) {
        8
    } else {
        panic!("{}", "Alien-S: struct-layout field type must be u8, u16, u32, u64, or i64");
    }
}

/// Rounds non-negative byte offset up to the next multiple of power-of-two alignment `align`.
pub fn xa_air_rt_s_align_up(off: Val, align: Val) -> Val {
    let rem = al_mod(off, align);
    if (rem == 0) {
        off
    } else {
        (off + (align - rem))
    }
}

/// Parses struct-layout fields into `(total-size max-align field-map)`, enforcing natural or packed alignment.
pub fn xa_air_rt_s_parse_fields(fs: Val, packed_p: Val, off: Val, maxa: Val, fmap: Val) -> Val {
    if fs.is_none() {
        let tot = (if al_truthy(&(packed_p)) { off } else { xa_air_rt_s_align_up(off, maxa) });
        if (tot > 65536) {
            panic!("{}", "Alien-S: struct-layout exceeds 65536-byte limit");
        } else {
            vec![tot, maxa, fmap]
        }
    } else {
        let f = head(fs);
        let ok = if al_truthy(&(xa_air_rt_s_form_p(f, 2))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (field type) in struct-layout")
        };
        let fnm = xa_air_rt_s_name(head(f));
        let dup = if (xa_sb_get(fnm, fmap)).is_none() {
            true
        } else {
            panic!("{}", concat("Alien-S: duplicate struct field ", fnm))
        };
        let w = xa_air_rt_s_field_width(nth(1, f));
        let fa = (if al_truthy(&(packed_p)) { 1 } else { w });
        let aoff = xa_air_rt_s_align_up(off, fa);
        let nmaxa = (if (fa > maxa) { fa } else { maxa });
        xa_air_rt_s_parse_fields(tail(fs), packed_p, (aoff + w), nmaxa, xa_sb_put(fnm, vec![aoff, w], fmap))
    }
}

/// Parses one `(struct-layout [:packed] Name (field ty) ...)` form and inserts it into `stbl`.
pub fn xa_air_rt_s_parse_struct(form: Val, stbl: Val) -> Val {
    let rest = tail(form);
    let packed_p = (pairp(rest) && (symbolp(head(rest)) && (symbol_to_string(head(rest)) == ":packed")));
    let after = (if al_truthy(&(packed_p)) { tail(rest) } else { rest });
    if (!(pairp(after) && pairp(tail(after)))) {
        panic!("{}", "Alien-S: expected (struct-layout [:packed] Name (field ty) ...)");
    } else {
        let snm = xa_air_rt_s_name(head(after));
        let dup = if (xa_sb_get(snm, stbl)).is_none() {
            true
        } else {
            panic!("{}", concat("Alien-S: duplicate struct-layout ", snm))
        };
        let desc = xa_air_rt_s_parse_fields(tail(after), packed_p, 0, 1, HashMap::new());
        xa_sb_put(snm, desc, stbl)
    }
}

/// Returns true if `s` starts with prefix `pfx`.
pub fn xa_air_rt_s_pfx_p(s: Val, pfx: Val) -> Val {
    let n = pfx.len();
    (
        (s.len() >= n) &&
        ((&s[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
    )
}

/// Validates a module-level typed Alien-S leaf name, rejecting reserved runtime and assembler namespaces.
pub fn xa_air_rt_s_mod_fn_name(x: Val) -> Val {
    let nm = xa_air_rt_s_name(x);
    if (al_truthy(&(xa_air_rt_s_pfx_p(nm, "rt_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "xa_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "m4b_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "acr_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "xfn_"))) ||
        al_truthy(&(xa_air_rt_s_pfx_p(nm, "alien_"))) ||
        (nm == "main")) {
        panic!("{}", concat("Alien-S: reserved leaf name ", nm));
    } else {
        nm
    }
}

/// Extracts parameter kinds (`i64`, `slice-ro`, `slice-mut`) and flattened ABI word count for a leaf signature.
pub fn xa_air_rt_s_param_kinds(ps: Val, kinds_rev: Val, nwords: Val) -> Val {
    if ps.is_none() {
        if (nwords > 6) {
            panic!("{}", "Alien-S: leaf exceeds 6 flattened ABI parameter words");
        } else {
            reverse(kinds_rev)
        }
    } else {
        let p = head(ps);
        let ok = if al_truthy(&(xa_air_rt_s_form_p(p, 2))) {
            true
        } else {
            panic!("{}", "Alien-S: expected (name type) parameter")
        };
        let ty = nth(1, p);
        if al_eq(ty, sym("i64")) {
            xa_air_rt_s_param_kinds(tail(ps), cons(sym("i64"), kinds_rev), al_wrap((nwords + 1)))
        } else if (ty == vec![sym("slice"), sym("u8")]) {
            xa_air_rt_s_param_kinds(tail(ps), cons(sym("slice-ro"), kinds_rev), al_wrap((nwords + 2)))
        } else if (ty == vec![sym("slice"), sym("u8"), sym("mut")]) {
            xa_air_rt_s_param_kinds(tail(ps), cons(sym("slice-mut"), kinds_rev), al_wrap((nwords + 2)))
        } else {
            panic!("{}", "Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter");
        }
    }
}

/// Typechecks and lowers arguments for `(call-leaf callee arg...)`, checking slice mutability and double-mut lint.
pub fn xa_air_rt_s_call_args(args: Val, kinds: Val, env: Val, fs: Val, seen_sl: Val, acc: Val) -> Val {
    if (args.is_none() && kinds.is_none()) {
        reverse(acc)
    } else if (args.is_none() || kinds.is_none()) {
        panic!("{}", "Alien-S: call-leaf argument count mismatch");
    } else {
        let a = head(args);
        let k = head(kinds);
        if al_eq(k, sym("i64")) {
            xa_air_rt_s_call_args(tail(args), tail(kinds), env, fs, seen_sl, cons(xa_air_rt_s_expr(a, sym("i64"), env, fs), acc))
        } else if (al_eq(k, sym("slice-ro")) || al_eq(k, sym("slice-mut"))) {
            let sl = if al_eq(k, sym("slice-mut")) {
                xa_air_rt_s_mut_slice(a, env)
            } else {
                xa_air_rt_s_slice(a, env)
            };
            let snm = xa_air_rt_s_name(a);
            let prev = xa_sb_get(snm, seen_sl);
            let is_mut = al_eq(k, sym("slice-mut"));
            let alias_ok = if ((!prev.is_none()) && (al_truthy(&(is_mut)) || al_truthy(&(tail(prev))))) {
                panic!("{}", concat("Alien-S: call-leaf passes same slice twice with mutable access: ", snm))
            } else {
                true
            };
            let seen1 = xa_sb_put(
                snm,
                if al_truthy(&(is_mut)) {
                    is_mut
                } else {
                    (if (!prev.is_none()) { tail(prev) } else { None })
                },
                seen_sl
            );
            xa_air_rt_s_call_args(tail(args), tail(kinds), env, fs, seen1, cons(nth(1, sl), cons(nth(3, sl), acc)))
        } else {
            panic!("{}", "Alien-S: internal invalid call-leaf parameter kind");
        }
    }
}

/// Parses optional `(attrs isr)` immediately after `-> i64` on a Typed Alien-S `def`, returning `(isr-p . body-stmts)`.
pub fn xa_air_rt_s_parse_def_attrs(tail_2: Val) -> Val {
    if (pairp(tail_2) &&
        pairp(head(tail_2)) &&
        al_truthy(&(xa_air_proper_list_p(head(tail_2)))) &&
        al_eq(head(head(tail_2)), sym("attrs"))) {
        let as_ = tail(head(tail_2));
        let body = tail(tail_2);
        let _body = if pairp(body) {
            true
        } else {
            panic!("{}", "Alien-S: missing body statements after (attrs ...)")
        };
        cons(xa_air_rt_s_check_def_attrs(as_, None), body)
    } else {
        cons(None, tail_2)
    }
}

/// Validates Typed Alien-S leaf attributes (currently only `isr`) and returns true when `isr` is present.
pub fn xa_air_rt_s_check_def_attrs(as_: Val, isr_p: Val) -> Val {
    if as_.is_none() {
        isr_p
    } else {
        let a = head(as_);
        if al_eq(a, sym("isr")) {
            xa_air_rt_s_check_def_attrs(tail(as_), true)
        } else {
            panic!("{}", concat("Alien-S: unsupported leaf attribute ", format_sexp(a)));
        }
    }
}

/// Selects a sync-bearing call only when the checked module graph marks the callee as doing I/O.
/// Enforces that `(attrs isr)` leaves may only call other `(attrs isr)` leaves.
pub fn xa_air_rt_s_expand_call_leaf(callee: Val, args: Val, env: Val, fs: Val) -> Val {
    let cnm = xa_air_rt_s_name(callee);
    let ftbl = xa_sb_get_val("xa-s-fns", env);
    let e = (if ftbl.is_none() { None } else { xa_sb_get(cnm, ftbl) });
    if e.is_none() {
        panic!("{}", concat("Alien-S: unknown call-leaf callee ", cnm));
    } else {
        let info = tail(e);
        let callee_isr = head(info);
        let kinds = tail(info);
        let _isr = if (al_truthy(&(xa_sb_get_val("xa-s-isr", env))) && (!al_truthy(&(callee_isr)))) {
            panic!("{}", concat("Alien-S: ISR leaf cannot call non-ISR leaf ", cnm))
        } else {
            true
        };
        let syncs = xa_sb_get_val("xa-s-syncs", env);
        let op = if al_eq(xa_sb_get_val(cnm, syncs), sym("sync")) {
            sym("xa-s-call-leaf-sync")
        } else {
            sym("xa-s-call-leaf")
        };
        cons(op, cons(cnm, xa_air_rt_s_call_args(args, kinds, env, fs, HashMap::new(), None)))
    }
}

/// Identifies the Typed Alien-S operations that introduce hardware I/O, ISA, or atomic synchronization.
pub fn xa_air_rt_s_io_op_p(op: Val) -> Val {
    if al_eq(op, sym("fence-acq")) {
        true
    } else {
        if al_eq(op, sym("fence-rel")) {
            true
        } else {
            if al_eq(op, sym("fence-seq")) {
                true
            } else {
                if al_eq(op, sym("mmio-load-u8")) {
                    true
                } else {
                    if al_eq(op, sym("mmio-load-u16")) {
                        true
                    } else {
                        if al_eq(op, sym("mmio-load-u32")) {
                            true
                        } else {
                            if al_eq(op, sym("mmio-load-u64")) {
                                true
                            } else {
                                if al_eq(op, sym("mmio-put-u8!")) {
                                    true
                                } else {
                                    if al_eq(op, sym("mmio-put-u16!")) {
                                        true
                                    } else {
                                        if al_eq(op, sym("mmio-put-u32!")) {
                                            true
                                        } else {
                                            if al_eq(op, sym("mmio-put-u64!")) {
                                                true
                                            } else {
                                                if al_eq(op, sym("atomic-load-acq-u64")) {
                                                    true
                                                } else {
                                                    if al_eq(op, sym("atomic-store-rel-u64!")) {
                                                        true
                                                    } else {
                                                        if al_eq(op, sym("atomic-cas-u64!")) {
                                                            true
                                                        } else {
                                                            if al_eq(op, sym("atomic-xadd-u64!")) {
                                                                true
                                                            } else {
                                                                al_or(
                                                                    xa_air_rt_s_isa_expr_p(op),
                                                                    || al_or(xa_air_rt_s_isa_stmt_p(op), || xa_air_rt_s_isa_mv_p(op))
                                                                )
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Pushes let initializers, not bindings themselves: a variable name is not an operator.
pub fn xa_air_rt_s_push_inits(bindings: Val, stk: Val) -> Val {
    if (!pairp(bindings)) {
        stk
    } else {
        let b = head(bindings);
        xa_air_rt_s_push_inits(tail(bindings), if (pairp(b) && al_truthy(&(xa_air_proper_list_p(b))) && (xa_list_len(b) == 3)) {
            cons(nth(2, b), stk)
        } else {
            stk
        })
    }
}

/// Collects dependencies as (distinct-callees . direct-sync) from expression and statement nodes.
pub fn xa_air_rt_s_collect_deps(stk: Val, callees: Val, sync: Val) -> Val {
    if stk.is_none() {
        cons(callees, sync)
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if (!(pairp(x) && al_truthy(&(xa_air_proper_list_p(x))))) {
            xa_air_rt_s_collect_deps(rest, callees, sync)
        } else {
            let op = head(x);
            let args = tail(x);
            if ((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) && pairp(args)) {
                xa_air_rt_s_collect_deps(xa_air_rt_s_push_inits(head(args), xa_append_fast(tail(args), rest)), callees, sync)
            } else if (al_eq(op, sym("let-mv")) && pairp(args) && pairp(tail(args))) {
                xa_air_rt_s_collect_deps(xa_append_fast(tail(args), rest), callees, sync)
            } else if (al_eq(op, sym("call-leaf")) && pairp(args) && symbolp(head(args))) {
                let nm = symbol_to_string(head(args));
                let cs = (if al_truthy(&(xa_air_rt_in_list_p(nm, callees))) { callees } else { cons(nm, callees) });
                xa_air_rt_s_collect_deps(xa_append_fast(tail(args), rest), cs, sync)
            } else {
                let tail_2 = xa_append_fast(args, rest);
                let todo = (if pairp(op) { cons(op, tail_2) } else { tail_2 });
                xa_air_rt_s_collect_deps(todo, callees, (if al_truthy(&(sync)) { sync } else { xa_air_rt_s_io_op_p(op) }))
            }
        }
    }
}

/// Queries already-completed callees in dependency order to propagate synchronization transitively.
pub fn xa_air_rt_s_sync_callee_p(callees: Val, state: Val) -> Val {
    if callees.is_none() {
        None
    } else if al_eq(xa_sb_get_val(head(callees), state), sym("sync")) {
        true
    } else {
        xa_air_rt_s_sync_callee_p(tail(callees), state)
    }
}

/// Checks the leaf graph for cycles and finalizes each callee's synchronization effect before its callers.
pub fn xa_air_rt_s_dag_dfs(stk: Val, edges: Val, state: Val) -> Val {
    if stk.is_none() {
        state
    } else {
        let top = head(stk);
        let kind = head(top);
        let nm = tail(top);
        let mark = xa_sb_get_val(nm, state);
        if al_eq(kind, sym("done")) {
            let dep = xa_sb_get_val(nm, edges);
            let sync = if pairp(dep) {
                al_or(tail(dep), || xa_air_rt_s_sync_callee_p(head(dep), state))
            } else {
                None
            };
            xa_air_rt_s_dag_dfs(tail(stk), edges, xa_sb_put(nm, (if al_truthy(&(sync)) { sym("sync") } else { sym("nosync") }), state))
        } else if al_eq(mark, sym("gray")) {
            panic!("{}", concat("Alien-S: recursive call-leaf cycle involving ", nm));
        } else if (!mark.is_none()) {
            xa_air_rt_s_dag_dfs(tail(stk), edges, state)
        } else {
            let dep = xa_sb_get_val(nm, edges);
            xa_air_rt_s_dag_dfs(xa_air_rt_s_push_visits((if pairp(dep) { head(dep) } else { None }), cons(cons(sym("done"), nm), tail(stk))), edges, xa_sb_put(nm, sym("gray"), state))
        }
    }
}

/// Pushes `(visit . callee)` entries onto the DFS worklist.
pub fn xa_air_rt_s_push_visits(cs: Val, stk: Val) -> Val {
    if cs.is_none() {
        stk
    } else {
        xa_air_rt_s_push_visits(tail(cs), cons(cons(sym("visit"), head(cs)), stk))
    }
}

/// Checks every leaf and returns the finalized name-to-sync-mark map.
pub fn xa_air_rt_s_check_dag(names: Val, edges: Val, state: Val) -> Val {
    if names.is_none() {
        state
    } else {
        xa_air_rt_s_check_dag(tail(names), edges, xa_air_rt_s_dag_dfs(vec![cons(sym("visit"), head(names))], edges, state))
    }
}

/// Scans a typed Alien-S module's forms into `(structs fns edges def-forms def-names)`.
pub fn xa_air_rt_s_scan_mod(forms: Val, stbl: Val, ftbl: Val, edges: Val, defs: Val, names: Val) -> Val {
    if forms.is_none() {
        vec![stbl, ftbl, edges, reverse(defs), reverse(names)]
    } else {
        let f = head(forms);
        if (!(pairp(f) && al_truthy(&(xa_air_proper_list_p(f))))) {
            panic!("{}", "Alien-S: expected (struct-layout ...) or (def ...) in module");
        } else if al_eq(head(f), sym("struct-layout")) {
            xa_air_rt_s_scan_mod(tail(forms), xa_air_rt_s_parse_struct(f, stbl), ftbl, edges, defs, names)
        } else if (al_eq(head(f), sym("def")) &&
            (xa_list_len(f) >= 6) &&
            al_truthy(&(xa_air_proper_list_p(nth(2, f)))) &&
            al_eq(nth(3, f), sym("->")) &&
            al_eq(nth(4, f), sym("i64"))) {
            let nm = xa_air_rt_s_mod_fn_name(nth(1, f));
            let dup = if (xa_sb_get(nm, ftbl)).is_none() {
                true
            } else {
                panic!("{}", concat("Alien-S: duplicate leaf def ", nm))
            };
            let kinds = xa_air_rt_s_param_kinds(nth(2, f), None, 0);
            let ap = xa_air_rt_s_parse_def_attrs(tail(tail(tail(tail(tail(f))))));
            let isr_p = head(ap);
            let src = tail(ap);
            let dep = xa_air_rt_s_collect_deps(src, None, None);
            xa_air_rt_s_scan_mod(tail(forms), stbl, xa_sb_put(nm, cons(isr_p, kinds), ftbl), xa_sb_put(nm, dep, edges), cons(f, defs), cons(nm, names))
        } else {
            panic!("{}", "Alien-S: expected (struct-layout ...) or (def name (params...) -> i64 ...) in module");
        }
    }
}

/// Expands a typed Alien-S leaf with explicit struct-layout and sibling-leaf tables into a noguard routine form.
pub fn xa_air_rt_s_expand_in(form: Val, stbl: Val, ftbl: Val, syncs: Val) -> Val {
    if (!(pairp(form) &&
        al_truthy(&(xa_air_proper_list_p(form))) &&
        (xa_list_len(form) >= 6) &&
        al_eq(head(form), sym("def")) &&
        al_truthy(&(xa_air_proper_list_p(nth(2, form)))) &&
        al_eq(nth(3, form), sym("->")) &&
        al_eq(nth(4, form), sym("i64")))) {
        panic!("{}", "Alien-S: expected (def name (params...) -> i64 statements...)");
    } else {
        let name = xa_air_rt_s_name(nth(1, form));
        let p = xa_air_rt_s_params(nth(2, form), HashMap::new(), None, None);
        let ap = xa_air_rt_s_parse_def_attrs(tail(tail(tail(tail(tail(form))))));
        let isr_p = head(ap);
        let src = tail(ap);
        let env0 = xa_sb_put(
            "xa-s-rel",
            xa_air_rt_s_relevant(src, xa_air_rt_s_slice_syms(nth(2, form), None)),
            nth(0, p)
        );
        let env1 = (if stbl.is_none() { env0 } else { xa_sb_put("xa-s-structs", stbl, env0) });
        let env2 = if ftbl.is_none() {
            env1
        } else {
            xa_sb_put("xa-s-syncs", syncs, xa_sb_put("xa-s-fns", ftbl, env1))
        };
        let env = (if al_truthy(&(isr_p)) { xa_sb_put("xa-s-isr", true, env2) } else { env2 });
        let body = nth(0, xa_air_rt_s_stmts(src, env, None, sym("none"), None, None));
        let ptrs = nth(2, p);
        let stmts = (if ptrs.is_none() { body } else { vec![cons(sym("let"), cons(ptrs, body))] });
        let rattrs = (if al_truthy(&(isr_p)) { vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("isr")] } else { (if ftbl.is_none() { vec![sym("attrs"), sym("noguard")] } else { vec![sym("attrs"), sym("noguard"), sym("no-tc")] }) });
        append(vec![sym("routine"), name, nth(1, p), sym("->"), vec![sym("i64")], rattrs], stmts)
    }
}

/// Expands a single standalone typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form.
pub fn xa_air_rt_s_expand(form: Val) -> Val {
    xa_air_rt_s_expand_in(form, None, None, None)
}

/// Expands all def forms in a scanned module into routine ASTs in declaration order.
pub fn xa_air_rt_s_expand_defs(defs: Val, stbl: Val, ftbl: Val, syncs: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_expand_defs(tail(defs), stbl, ftbl, syncs, cons(xa_air_rt_s_expand_in(head(defs), stbl, ftbl, syncs), acc))
    }
}

/// Expands a typed Alien-S module containing `(struct-layout ...)` and `(def ...)` leaves into noguard routines.
pub fn xa_air_rt_s_expand_mod(forms: Val) -> Val {
    let sc = xa_air_rt_s_scan_mod(forms, HashMap::new(), HashMap::new(), HashMap::new(), None, None);
    let stbl = nth(0, sc);
    let ftbl = nth(1, sc);
    let edges = nth(2, sc);
    let defs = nth(3, sc);
    let names = nth(4, sc);
    let syncs = xa_air_rt_s_check_dag(names, edges, HashMap::new());
    xa_air_rt_s_expand_defs(defs, stbl, ftbl, syncs, None)
}

/// Drops operands of a top-level `and` proven true (or `or` proven false) by `fs`, and simplifies `(>= a (+ b 1))`
/// to `(> a b)` (and `(< a (+ b 1))` to `(<= a b)`) whenever `fs` proves `b` cannot overflow `b + 1`.
pub fn xa_air_rt_s_fold_cond(c: Val, env: Val, fs: Val) -> Val {
    if (pairp(c) && al_eq(head(c), sym("and")) && pairp(tail(c))) {
        xa_air_rt_s_fold_and(c, env, fs)
    } else if (pairp(c) && al_eq(head(c), sym("or")) && pairp(tail(c))) {
        xa_air_rt_s_fold_or_loop(tail(c), env, fs, None)
    } else if (al_truthy(&(xa_air_rt_s_form_p(c, 3))) &&
        (al_eq(head(c), sym(">=")) || al_eq(head(c), sym("<"))) &&
        al_truthy(&(xa_air_rt_s_form_p(nth(2, c), 3))) &&
        al_eq(head(nth(2, c)), sym("+")) &&
        symbolp(nth(1, nth(2, c))) &&
        (nth(2, nth(2, c)) == 1) &&
        al_truthy(&(xa_air_rt_s_prove(fs, symbol_to_string(nth(1, nth(2, c))), xa_air_rt_s_zero(), 4294967295)))) {
        vec![(if al_eq(head(c), sym(">=")) { sym(">") } else { sym("<=") }), nth(1, c), nth(1, nth(2, c))]
    } else {
        c
    }
}

/// Walks `or` operands, skipping any proven false under `fs` and assuming each kept operand false for the rest.
pub fn xa_air_rt_s_fold_or_loop(cs: Val, env: Val, fs: Val, acc: Val) -> Val {
    if cs.is_none() {
        if tail(acc).is_none() {
            head(acc)
        } else {
            cons(sym("or"), reverse(acc))
        }
    } else if (tail(cs).is_none() && acc.is_none()) {
        head(cs)
    } else if al_truthy(&(xa_air_rt_s_proven_p(vec![sym("not"), head(cs)], env, fs))) {
        xa_air_rt_s_fold_or_loop(tail(cs), env, fs, acc)
    } else {
        xa_air_rt_s_fold_or_loop(tail(cs), env, xa_air_rt_s_cond_facts(head(cs), None, env, fs), cons(head(cs), acc))
    }
}

/// Combines `(or (< a 0) (< b K) rest...)` (`a`, `b` symbols, `1 <= K <= 4096`) into a single sign test
/// `(< (or (or a b) (- b K)) 0)`, sharing `xa-s-lim-0 = (- b K)` when `rest` checks `(> off (- b K))`.
/// Exact for all 64-bit signed `(a, b)` including `INT64_MIN`.
pub fn xa_air_rt_s_emit_if_fused(c: Val, then_s: Val, else_s: Val, has_else: Val) -> Val {
    if (pairp(c) && al_eq(head(c), sym("or")) && pairp(tail(c)) && pairp(tail(tail(c)))) {
        let c1 = nth(1, c);
        let c2 = nth(2, c);
        let rest = tail(tail(tail(c)));
        if (al_truthy(&(xa_air_rt_s_form_p(c1, 3))) &&
            al_eq(head(c1), sym("<")) &&
            symbolp(nth(1, c1)) &&
            (nth(2, c1) == 0) &&
            al_truthy(&(xa_air_rt_s_form_p(c2, 3))) &&
            al_eq(head(c2), sym("<")) &&
            symbolp(nth(1, c2)) &&
            al_truthy(&({
                let k = nth(2, c2);
                (numberp(k) && ((!f64p(k)) && ((k >= 1) && (k <= 4096))))
            }))) {
            let a = nth(1, c1);
            let b = nth(1, c2);
            let k = nth(2, c2);
            if (pairp(rest) &&
                tail(rest).is_none() &&
                al_truthy(&(xa_air_rt_s_form_p(head(rest), 3))) &&
                al_eq(head(head(rest)), sym(">")) &&
                (nth(2, head(rest)) == vec![sym("-"), b, k])) {
                let lim = sym("xa-s-lim-0");
                let nc = vec![
                    sym("or"),
                    vec![sym("<"), vec![sym("or"), vec![sym("or"), a, b], lim], 0],
                    vec![sym(">"), nth(1, head(rest)), lim]
                ];
                vec![
                    sym("let"),
                    vec![vec![lim, sym("i64"), vec![sym("-"), b, k]]],
                    if al_truthy(&(has_else)) {
                        vec![sym("if"), nc, then_s, else_s]
                    } else {
                        vec![sym("if"), nc, then_s]
                    }
                ]
            } else {
                let s_test = vec![sym("<"), vec![sym("or"), vec![sym("or"), a, b], vec![sym("-"), b, k]], 0];
                let nc = (if rest.is_none() { s_test } else { cons(sym("or"), cons(s_test, rest)) });
                if al_truthy(&(has_else)) {
                    vec![sym("if"), nc, then_s, else_s]
                } else {
                    vec![sym("if"), nc, then_s]
                }
            }
        } else if al_truthy(&(has_else)) {
            vec![sym("if"), c, then_s, else_s]
        } else {
            vec![sym("if"), c, then_s]
        }
    } else if al_truthy(&(has_else)) {
        vec![sym("if"), c, then_s, else_s]
    } else {
        vec![sym("if"), c, then_s]
    }
}

/// True when worklist `wl` contains a `(continue)` outside any nested `while` loop (tail-recursive for Stage-0).
pub fn xa_air_rt_s_has_continue_p(wl: Val) -> Val {
    if (!pairp(wl)) {
        None
    } else {
        let f = head(wl);
        if (pairp(f) && al_eq(head(f), sym("continue"))) {
            true
        } else if (pairp(f) && al_eq(head(f), sym("while"))) {
            xa_air_rt_s_has_continue_p(tail(wl))
        } else if pairp(f) {
            xa_air_rt_s_has_continue_p(cons(head(f), cons(tail(f), tail(wl))))
        } else {
            xa_air_rt_s_has_continue_p(tail(wl))
        }
    }
}

/// True when symbol `a` is proven equal to symbol `b` in bounds facts `fs` (or syntactically identical).
pub fn xa_air_rt_s_sym_eq_p(a: Val, b: Val, fs: Val) -> Val {
    if al_eq(a, b) {
        true
    } else {
        if symbolp(a) {
            if symbolp(b) {
                {
                    let an = symbol_to_string(a);
                    let bn = symbol_to_string(b);
                    if al_truthy(&(xa_air_rt_s_prove(fs, an, bn, 0))) {
                        xa_air_rt_s_prove(fs, bn, an, 0)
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
}

/// Inverts a versioned single-length fast loop `(while (<= v (- len K)) body...)` into a single entry guard
/// `(if (< len K) (if (< len 0) slow) (let ((inv (- len K))) (while 1 body... (if (> v inv) (break)))))`
/// whenever `v` is proven 0 on entry, `1 <= K <= 4096`, and `body` has no `continue`. Otherwise returns nil.
pub fn xa_air_rt_s_try_invert_versioned(lens: Val, slow_hoisted: Val, fast_stmt: Val, fs: Val, depth: Val, assigned: Val) -> Val {
    if (lens.is_none() ||
        (!tail(lens).is_none()) ||
        (!pairp(fast_stmt)) ||
        (!(al_eq(head(fast_stmt), sym("while"))))) {
        None
    } else {
        let len_sym = head(lens);
        let cond_e = nth(1, fast_stmt);
        let body = tail(tail(fast_stmt));
        if (al_truthy(&(xa_air_rt_s_form_p(cond_e, 3))) &&
            al_eq(head(cond_e), sym("<=")) &&
            symbolp(nth(1, cond_e)) &&
            al_truthy(&(xa_air_rt_s_form_p(nth(2, cond_e), 3))) &&
            al_eq(head(nth(2, cond_e)), sym("-")) &&
            symbolp(nth(1, nth(2, cond_e))) &&
            al_truthy(&(xa_air_rt_s_sym_eq_p(nth(1, nth(2, cond_e)), len_sym, fs))) &&
            (!(al_truthy(&(xa_air_rt_in_list_p(symbol_to_string(nth(1, nth(2, cond_e))), assigned))))) &&
            (!(al_truthy(&(xa_air_rt_in_list_p(symbol_to_string(len_sym), assigned))))) &&
            al_truthy(&({
                let k = nth(2, nth(2, cond_e));
                (numberp(k) && ((!f64p(k)) && ((k >= 1) && (k <= 4096))))
            })) &&
            al_truthy(&({
                let vn = symbol_to_string(nth(1, cond_e));
                if al_truthy(&(xa_air_rt_s_prove(fs, xa_air_rt_s_zero(), vn, 0))) {
                    xa_air_rt_s_prove(fs, vn, xa_air_rt_s_zero(), 0)
                } else {
                    None
                }
            })) &&
            (!al_truthy(&(xa_air_rt_s_has_continue_p(body))))) {
            let v_sym = nth(1, cond_e);
            let k = nth(2, nth(2, cond_e));
            let inv_sym = string_to_symbol(concat("xa-s-inv-", depth.to_string(), "-0"));
            let bot_loop = cons(
                sym("while"),
                cons(
                    vec![sym("=="), 1, 1],
                    append(body, vec![vec![sym("if"), vec![sym(">"), v_sym, inv_sym], vec![sym("break")]]])
                )
            );
            vec![
                sym("if"),
                vec![sym("<"), len_sym, k],
                vec![sym("if"), xa_air_rt_s_lens_test(lens), slow_hoisted],
                vec![sym("let"), vec![vec![inv_sym, sym("i64"), vec![sym("-"), len_sym, k]]], bot_loop]
            ]
        } else {
            None
        }
    }
}

/// Emit a versioned while loop, preferring bottom-tested single-guard inversion when eligible.
pub fn xa_air_rt_s_emit_versioned(lens: Val, slow: Val, fast: Val, fs: Val, depth: Val, assigned: Val) -> Val {
    let slow_h = xa_air_rt_s_hoist_while(slow, assigned, depth);
    let inv = xa_air_rt_s_try_invert_versioned(lens, slow_h, fast, fs, depth, assigned);
    if (!inv.is_none()) {
        inv
    } else {
        vec![sym("if"), xa_air_rt_s_lens_test(lens), slow_h, xa_air_rt_s_hoist_while(fast, assigned, depth)]
    }
}

/// True when `op` is a single-value Typed Alien-S ISA expression intrinsic.
pub fn xa_air_rt_s_isa_expr_p(op: Val) -> Val {
    xa_air_rt_in_list_p(
        op,
        vec![
            sym("x64-in8"),
            sym("x64-in16"),
            sym("x64-in32"),
            sym("x64-rdmsr"),
            sym("x64-rdtsc"),
            sym("a64-mrs")
        ]
    )
}

/// True when `op` is a void Typed Alien-S ISA statement intrinsic.
pub fn xa_air_rt_s_isa_stmt_p(op: Val) -> Val {
    xa_air_rt_in_list_p(
        op,
        vec![
            sym("x64-out8!"),
            sym("x64-out16!"),
            sym("x64-out32!"),
            sym("x64-wrmsr!"),
            sym("x64-hlt"),
            sym("a64-msr!"),
            sym("a64-wfi"),
            sym("a64-dc-cvac"),
            sym("a64-dc-civac"),
            sym("a64-dc-ivac"),
            sym("a64-ic-ivau"),
            sym("a64-dsb-sy"),
            sym("a64-dsb-ish"),
            sym("a64-dsb-ishst"),
            sym("a64-isb")
        ]
    )
}

/// True when `op` is a multi-value Typed Alien-S ISA intrinsic bound via `let-mv`.
pub fn xa_air_rt_s_isa_mv_p(op: Val) -> Val {
    xa_air_rt_in_list_p(
        op,
        vec![
            sym("x64-cpuid"),
            sym("x64-rdrand"),
            sym("x64-rdseed"),
            sym("a64-rndr"),
            sym("a64-rndrrs"),
            sym("a64-hvc0"),
            sym("a64-smc0")
        ]
    )
}

/// Validates an allowlisted AArch64 system register symbol for read (`"r"`) or write (`"w"`) access.
// local
fn xa_air_rt_s_chk_sysreg(sym_2: Val, dir: Val) -> Val {
    let ok_sym = if (symbolp(sym_2) && (!sym_2.is_none())) {
        true
    } else {
        panic!("{}", "Alien-S: a64-mrs/a64-msr! expects a system register symbol")
    };
    let nm = symbol_to_string(sym_2);
    let info = xa_air_a64_sysreg_info(nm);
    if info.is_none() {
        panic!("{}", concat("Alien-S: disallowed or unknown AArch64 sysreg ", nm));
    } else if ((dir == "r") && (nth(1, info) == "wo")) {
        panic!("{}", concat("Alien-S: cannot read write-only AArch64 sysreg ", nm));
    } else if ((dir == "w") && (nth(1, info) == "ro")) {
        panic!("{}", concat("Alien-S: cannot write read-only AArch64 sysreg ", nm));
    } else {
        nm
    }
}

/// Expands a list of `i64` ISA arguments left-to-right.
// local
fn xa_air_rt_s_isa_args(xs: Val, env: Val, fs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_s_isa_args(tail(xs), env, fs, cons(xa_air_rt_s_expr(head(xs), sym("i64"), env, fs), acc))
    }
}

/// Expands a single-value Typed Alien-S ISA expression into an Alien-S v2 `(isa ...)` form.
pub fn xa_air_rt_s_expand_isa_expr(x: Val, env: Val, fs: Val) -> Val {
    let op = head(x);
    let n = xa_list_len(x);
    if (al_eq(op, sym("a64-mrs")) && (n == 2)) {
        vec![sym("isa"), "a64-mrs", xa_air_rt_s_chk_sysreg(nth(1, x), "r")]
    } else if (al_eq(op, sym("x64-rdtsc")) && (n == 1)) {
        vec![sym("isa"), "x64-rdtsc"]
    } else if (al_truthy(&(xa_air_rt_in_list_p(op, vec![sym("x64-in8"), sym("x64-in16"), sym("x64-in32"), sym("x64-rdmsr")]))) &&
        (n == 2)) {
        vec![sym("isa"), symbol_to_string(op), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)]
    } else {
        panic!("{}", concat("Alien-S: wrong operand count for ISA intrinsic ", symbol_to_string(op)));
    }
}

/// Expands a void Typed Alien-S ISA statement into an Alien-S v2 `(isa-void ...)` form.
pub fn xa_air_rt_s_expand_isa_stmt(x: Val, env: Val, fs: Val) -> Val {
    let op = head(x);
    let n = xa_list_len(x);
    if (al_eq(op, sym("a64-msr!")) && (n == 3)) {
        vec![
            sym("isa-void"),
            "a64-msr",
            xa_air_rt_s_chk_sysreg(nth(1, x), "w"),
            xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
        ]
    } else if (al_truthy(&(xa_air_rt_in_list_p(
            op,
            vec![
                sym("x64-hlt"),
                sym("a64-wfi"),
                sym("a64-dsb-sy"),
                sym("a64-dsb-ish"),
                sym("a64-dsb-ishst"),
                sym("a64-isb")
            ]
        ))) &&
        (n == 1)) {
        vec![sym("isa-void"), symbol_to_string(op)]
    } else if (al_truthy(&(xa_air_rt_in_list_p(
            op,
            vec![sym("a64-dc-cvac"), sym("a64-dc-civac"), sym("a64-dc-ivac"), sym("a64-ic-ivau")]
        ))) &&
        (n == 2)) {
        vec![sym("isa-void"), symbol_to_string(op), xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs)]
    } else if (al_truthy(&(xa_air_rt_in_list_p(
            op,
            vec![sym("x64-out8!"), sym("x64-out16!"), sym("x64-out32!"), sym("x64-wrmsr!")]
        ))) &&
        (n == 3)) {
        let kind = (if al_eq(op, sym("x64-out8!")) { "x64-out8" } else { (if al_eq(op, sym("x64-out16!")) { "x64-out16" } else { (if al_eq(op, sym("x64-out32!")) { "x64-out32" } else { "x64-wrmsr" }) }) });
        vec![
            sym("isa-void"),
            kind,
            xa_air_rt_s_expr(nth(1, x), sym("i64"), env, fs),
            xa_air_rt_s_expr(nth(2, x), sym("i64"), env, fs)
        ]
    } else {
        panic!("{}", concat("Alien-S: wrong operand count for ISA statement ", symbol_to_string(op)));
    }
}

/// Validates `(let-mv ((name i64) ...) ...)` binding slots, returning `(bindings body-env facts names)`.
// local
fn xa_air_rt_s_mv_binds(bs: Val, env: Val, fs: Val, seen: Val, acc: Val, names: Val) -> Val {
    if bs.is_none() {
        vec![reverse(acc), env, fs, names]
    } else {
        let b = head(bs);
        let _ok = if (al_truthy(&(xa_air_rt_s_form_p(b, 2))) && al_eq(nth(1, b), sym("i64"))) {
            true
        } else {
            panic!("{}", "Alien-S: let-mv binding must be (name i64)")
        };
        let nm = xa_air_rt_s_name(head(b));
        let _dup = if (xa_sb_get(nm, seen)).is_none() {
            true
        } else {
            panic!("{}", concat("Alien-S: duplicate let-mv binding ", nm))
        };
        xa_air_rt_s_mv_binds(tail(bs), xa_sb_put(nm, sym("i64"), env), xa_air_rt_s_elim(fs, nm), xa_sb_put(nm, true, seen), cons(vec![head(b), sym("i64")], acc), cons(nm, names))
    }
}

/// Expands `(let-mv ((name i64) ...) <mv-isa-form> body...)` into Alien-S v2 `let-mv` over `(isa ...)`.
pub fn xa_air_rt_s_expand_let_mv(x: Val, env: Val, fs: Val, brk: Val) -> Val {
    let bs_raw = nth(1, x);
    let mve = nth(2, x);
    let body = tail(tail(tail(x)));
    let _ok = if (pairp(mve) &&
            al_truthy(&(xa_air_proper_list_p(mve))) &&
            al_truthy(&(xa_air_rt_s_isa_mv_p(head(mve))))) {
        true
    } else {
        panic!("{}", "Alien-S: let-mv expects a multi-value ISA intrinsic")
    };
    let kind = symbol_to_string(head(mve));
    let info = xa_air_isa_info(kind);
    let nargs = nth(1, info);
    let ndsts = nth(2, info);
    let _aok = if (xa_list_len(tail(mve)) == nargs) {
        true
    } else {
        panic!("{}", concat("Alien-S: wrong operand count for ", kind))
    };
    let _dok = if (xa_list_len(bs_raw) == ndsts) {
        true
    } else {
        panic!("{}", concat("Alien-S: wrong let-mv binding count for ", kind))
    };
    let eargs = xa_air_rt_s_isa_args(tail(mve), env, fs, None);
    let b = xa_air_rt_s_mv_binds(bs_raw, env, fs, HashMap::new(), None, None);
    let r = xa_air_rt_s_stmts(body, nth(1, b), nth(2, b), brk, None, None);
    let names = nth(3, b);
    vec![
        cons(sym("let-mv"), cons(nth(0, b), cons(cons(sym("isa"), cons(kind, eargs)), nth(0, r)))),
        xa_air_rt_s_elim_all(nth(1, r), names),
        nth(2, r),
        xa_air_rt_s_brk_elim(nth(3, r), brk, names, None)
    ]
}

