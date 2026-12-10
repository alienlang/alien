// [Alien pure view (rust) | 9 fns, 0 structs | 2 effectful]
// effects: sys-exec=1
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

/// Isolates a named AIR function so a worker cannot satisfy an assertion about its wrapper.
pub fn xat_t21c_air_func(air: String, name: String) -> String {
    let at0 = string_find(air, concat("\n  (func ", concat(name, " ")), 0);
    if (at0 < 0) {
        ""
    } else {
        let end = string_find(air, "\n  (func ", (at0 + 1));
        (&air[at0..(if (end < 0) { air.len() } else { end })] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Checks that typed guard rewrapping took place and the specific wrapper still has the relation.
pub fn xat_t21c_guard_shape(air: String, dual: bool) -> bool {
    let name = (if al_truthy(&(dual)) { "dual-tail" } else { "cw-tail" });
    let fn_ = xat_t21c_air_func(air, name);
    let anchor = string_find(fn_, "(sym rt_b_len)", 0);
    let sum_2 = (if (anchor < 0) { -1 } else { string_find(fn_, "(h.add ", anchor) });
    let test = (if (sum_2 < 0) { -1 } else { string_find(fn_, "(h.ge ", sum_2) });
    let worker = "__air_lam_dual-tail_f64";
    let target = if al_truthy(&(dual)) {
        concat("(tailcall (sym ", concat(worker, ")"))
    } else {
        "(sym rt_b_print)"
    };
    if (test >= 0) {
        if (string_find(fn_, target, test) >= 0) {
            if al_truthy(&(dual)) {
                (!(xat_t21c_air_func(air, worker) == ""))
            } else {
                (string_find(fn_, "__struct_t21guardbox", 0) < 0)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Inspects the live -O2 AIR of one guard fixture before relying on its runtime result.
// !caps: !exec
pub fn xat_t21c_guard_case(cfg: Val, dual: Val) -> Val {
    let stem = (if al_truthy(&(dual)) { "dual" } else { "cw_rewrap" });
    let src = concat(cfg.get("regress-dir"), concat("/t21c_ret_only_guard_", concat(stem, "_trap.aln")));
    let argv = vec![cfg.get("cli"), "--compiler", cfg.get("compiler"), "-O2", "--emit-air", "--file", src];
    let ex = sys_exec(argv, "");
    if (!(nth(0, ex) == 0)) {
        concat(src, concat(": failed to emit AIR: ", nth(2, ex)))
    } else if (!(al_truthy(&(xat_t21c_guard_shape(nth(1, ex), dual))))) {
        concat(src, ": missing rewrap or its return-only guard")
    } else {
        None
    }
}

/// Both paths must retain the return-only entry precondition after closed-world rewriting.
// !caps: !exec
pub fn xat_t21c_ret_guards(cfg: Val) -> Val {
    al_or(xat_t21c_guard_case(cfg, None), || xat_t21c_guard_case(cfg, true))
}

/// Identifies the vector length slots whose compound syntax Stage-0 may only skip in declarations.
pub fn xat_t21c_compound_type_p(ty: Val) -> Val {
    if ((!pairp(ty)) || (!symbolp(head(ty)))) {
        None
    } else {
        let raw = string_downcase(head(ty).to_string());
        let nm = if ((raw.len() > 1) && ((al_at(raw, 0) == 33) || (al_at(raw, 0) == 38))) {
            (&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        let n = xat_list_len(ty);
        (
            ((nm == "vec") && ((n == 3) && pairp(nth(2, ty)))) ||
            (
                (n == 2) &&
                (
                    pairp(nth(1, ty)) &&
                    (
                        (nm == "i64-vec") ||
                        ((nm == "f64-vec") || ((nm == "f32-vec") || ((nm == "i32-vec") || (nm == "u8-vec"))))
                    )
                )
            )
        )
    }
}

/// Scans type trees separately from value expressions, including nested type arguments.
pub fn xat_t21c_type_tree(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if al_truthy(&(xat_t21c_compound_type_p(head(stk)))) {
        format_sexp(head(stk))
    } else if pairp(head(stk)) {
        xat_t21c_type_tree(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    } else {
        xat_t21c_type_tree(tail(stk))
    }
}

/// Extracts a definition's type slots without scanning its body in type mode.
pub fn xat_t21c_def_types(params: Val, tail_2: Val) -> Val {
    let p = xat_t21c_type_tree(vec![params]);
    if al_truthy(&(p)) {
        p
    } else if (pairp(tail_2) && al_eq(head(tail_2), sym("->")) && pairp(tail(tail_2))) {
        xat_t21c_type_tree(vec![nth(1, tail_2)])
    } else {
        None
    }
}

/// Finds the first feature Stage-0 cannot run, ignoring quoted data and compiler-internal strings.
pub fn xat_t21c_source_guard(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rest = tail(stk);
        let hd = (if pairp(x) { head(x) } else { None });
        if (!pairp(x)) {
            xat_t21c_source_guard(rest)
        } else if al_eq(hd, sym("quote")) {
            xat_t21c_source_guard(rest)
        } else if (al_eq(hd, sym("vec-append")) ||
            al_eq(hd, sym("vec-push")) ||
            al_eq(hd, sym("vec-sub")) ||
            al_eq(hd, sym("vec-take")) ||
            al_eq(hd, sym("vec-drop")) ||
            al_eq(hd, sym("vec-tail"))) {
            hd.to_string()
        } else if ((al_eq(hd, sym("def")) ||
                al_eq(hd, sym("def-")) ||
                al_eq(hd, sym("defun")) ||
                al_eq(hd, sym("defun-local"))) &&
            pairp(tail(x)) &&
            pairp(tail(tail(x)))) {
            let tail_2 = tail(tail(tail(x)));
            let bad = xat_t21c_def_types(nth(2, x), tail_2);
            if al_truthy(&(bad)) {
                bad
            } else {
                xat_t21c_source_guard(cons(tail_2, rest))
            }
        } else {
            xat_t21c_source_guard(cons(hd, cons(tail(x), rest)))
        }
    }
}

/// Checks both rejection paths before using the Stage-0 source guard on the compiler corpus.
pub fn xat_phase0_t21_selfcheck(forms: Val) -> Val {
    if (!(xat_t21c_source_guard(vec![vec![sym("def"), sym("x"), None, vec![sym("vec-tail"), sym("v")]]]) == "vec-tail")) {
        "call guard did not reject"
    } else if (xat_t21c_source_guard(vec![
        vec![
            sym("def"),
            sym("x"),
            vec![vec![sym("v"), vec![sym("vec"), sym("i64"), vec![sym("+"), 1, sym("n")]]]],
            sym("v")
        ]
    ])).is_none() {
        "annotation guard did not reject"
    } else if al_truthy(&(xat_t21c_source_guard(vec![vec![sym("def"), sym("x"), None, vec![sym("quote"), vec![sym("vec-tail"), sym("v")]]]]))) {
        "guard rejected quoted data"
    } else {
        xat_t21c_source_guard(forms)
    }
}

