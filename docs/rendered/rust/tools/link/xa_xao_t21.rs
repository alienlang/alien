// [Alien pure view (rust) | 55 fns, 0 structs | 2 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot.
pub fn xal_t21_vec_head_p(hs: String) -> bool {
    ((hs == "vec") || ((hs == "!vec") || (hs == "&vec")))
}

/// Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings.
pub fn xal_t21_lenvec_head_p(hs: String) -> bool {
    (
        (hs == "f64-vec") ||
        (
            (hs == "i64-vec") ||
            (
                (hs == "f32-vec") ||
                (
                    (hs == "i32-vec") ||
                    (
                        (hs == "u8-vec") ||
                        (
                            (hs == "!f64-vec") ||
                            (
                                (hs == "!i64-vec") ||
                                (
                                    (hs == "!f32-vec") ||
                                    (
                                        (hs == "!i32-vec") ||
                                        (
                                            (hs == "!u8-vec") ||
                                            (
                                                (hs == "&f64-vec") ||
                                                ((hs == "&i64-vec") || ((hs == "&f32-vec") || ((hs == "&i32-vec") || (hs == "&u8-vec"))))
                                            )
                                        )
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

/// True for an exact integer literal (non-float number).
pub fn xal_t21_int_lit_p(x: Val) -> bool {
    (numberp(x) && (!f64p(x)))
}

/// Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input.
pub fn xal_t21_in_bound_p(x: Val, lim: i64) -> bool {
    (if al_truthy(&(xal_t21_int_lit_p(x))) { ((x >= (0 - lim)) && (x <= lim)) } else { None })
}

/// Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`).
pub fn xal_t21_prim_type_p(s: String) -> bool {
    xal_t15_member_p(
        s,
        vec![
            "any",
            "t",
            "nil",
            "_",
            "i64",
            "int",
            "fixnum",
            "f64",
            "float",
            "bool",
            "boolean",
            "str",
            "string",
            "sym",
            "symbol",
            "slice",
            "strbuf",
            "f64-vec",
            "i64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec",
            "vec",
            "vector",
            "pvec",
            "map",
            "pid",
            "pair",
            "list",
            "fn",
            "function",
            "values",
            "struct",
            "data",
            "type",
            "module",
            "import",
            "?",
            "tuple",
            "future",
            "or",
            "record",
            "dyn",
            "num",
            "number"
        ]
    )
}

/// Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`).
pub fn xal_t21_len_sym_name(x: Val) -> Option<String> {
    if (!symbolp(x)) {
        None
    } else {
        let s = string_downcase(x.to_string());
        if (s.len() == 0) {
            None
        } else if (al_at(s, 0) == 33) {
            None
        } else if al_truthy(&(xal_t21_prim_type_p(s))) {
            None
        } else {
            s
        }
    }
}

/// Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound.
pub fn xal_t21_insert(v: String, c: Val, ts: Val, acc: Val) -> Val {
    if (c == 0) {
        cons(true, append(reverse(acc), ts))
    } else if ts.is_none() {
        cons(true, reverse(cons(cons(v, c), acc)))
    } else {
        let e = head(ts);
        if al_truthy(&(xal_t18_str_lt_p(v, head(e)))) {
            cons(true, append(reverse(cons(cons(v, c), acc)), ts))
        } else if al_truthy(&(xal_t18_str_lt_p(head(e), v))) {
            xal_t21_insert(v, c, tail(ts), cons(e, acc))
        } else {
            let n = (c + tail(e));
            if (!(al_truthy(&(xal_t21_in_bound_p(n, 1073741824))))) {
                None
            } else if (n == 0) {
                cons(true, append(reverse(acc), tail(ts)))
            } else {
                cons(true, append(reverse(cons(cons(v, n), acc)), tail(ts)))
            }
        }
    }
}

/// Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow.
pub fn xal_t21_insert_all(xs: Val, ts: Val) -> Val {
    if xs.is_none() {
        cons(true, ts)
    } else {
        let e = head(xs);
        let r = if al_truthy(&(xal_t21_in_bound_p(tail(e), 1073741824))) {
            xal_t21_insert(head(e), tail(e), ts, None)
        } else {
            None
        };
        if r.is_none() {
            None
        } else {
            xal_t21_insert_all(tail(xs), tail(r))
        }
    }
}

/// Scales a canonical term list by exact integer `k` within the 2^30 work bound.
pub fn xal_t21_scale_terms(ts: Val, k: Val, acc: Val) -> Val {
    if ts.is_none() {
        cons(true, reverse(acc))
    } else {
        let n = (k * tail(head(ts)));
        if al_truthy(&(xal_t21_in_bound_p(n, 1073741824))) {
            xal_t21_scale_terms(tail(ts), k, (if (n == 0) { acc } else { cons(cons(head(head(ts)), n), acc) }))
        } else {
            None
        }
    }
}

/// Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap.
pub fn xal_t21_work_add(a: Val, b: Val) -> Val {
    if (al_truthy(&(a)) && al_truthy(&(b))) {
        let c = (head(a) + head(b));
        let r = xal_t21_insert_all(nth(1, b), nth(1, a));
        if (al_truthy(&(r)) &&
            al_truthy(&(xal_t21_in_bound_p(c, 1073741824))) &&
            (xal_list_len(tail(r)) <= 16)) {
            vec![c, tail(r)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Scales one work form by exact integer `k` within the 2^30 work bound.
pub fn xal_t21_work_scale(a: Val, k: Val) -> Val {
    if (al_truthy(&(a)) && al_truthy(&(xal_t21_in_bound_p(k, 1073741824)))) {
        let c = (head(a) * k);
        let r = xal_t21_scale_terms(nth(1, a), k, None);
        if (al_truthy(&(r)) && al_truthy(&(xal_t21_in_bound_p(c, 1073741824)))) {
            vec![c, tail(r)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Checks that every final canonical coefficient lies within `[-lim, lim]`.
pub fn xal_t21_coeffs_in_bound_p(ts: Val, lim: i64) -> bool {
    if ts.is_none() {
        true
    } else if al_truthy(&(xal_t21_in_bound_p(tail(head(ts)), lim))) {
        xal_t21_coeffs_in_bound_p(tail(ts), lim)
    } else {
        None
    }
}

/// Pushes child operands of a length application onto the parser budget worklist at `depth`.
pub fn xal_t21_push_nodes(xs: Val, depth: i64, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xal_t21_push_nodes(tail(xs), depth, cons(cons(head(xs), depth), acc))
    }
}

/// Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`).
pub fn xal_t21_scan(pending: Val, count: i64, names: XalStrset, signed: bool) -> bool {
    if pending.is_none() {
        (xal_list_len(map_keys(names)) <= 8)
    } else if ((count >= 32) || (tail(head(pending)) > 8)) {
        None
    } else {
        let node = head(head(pending));
        let depth = tail(head(pending));
        let rem = tail(pending);
        if pairp(node) {
            if al_truthy(&(xal_xif_proper_list_p(node))) {
                xal_t21_scan(xal_t21_push_nodes(tail(node), al_wrap((depth + 1)), rem), al_wrap((count + 1)), names, signed)
            } else {
                None
            }
        } else if (al_truthy(&(xal_t21_int_lit_p(node))) && (!al_truthy(&(signed))) && (node < 0)) {
            None
        } else {
            let nm = xal_t21_len_sym_name(node);
            xal_t21_scan(rem, al_wrap((count + 1)), (if al_truthy(&(nm)) { map_put(names, nm, true) } else { names }), signed)
        }
    }
}

/// Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget.
pub fn xal_t21_parse_work(x: Val, signed: bool) -> Val {
    let nm = xal_t21_len_sym_name(x);
    if al_truthy(&(xal_t21_in_bound_p(x, 1048576))) {
        vec![x, None]
    } else if al_truthy(&(xal_t21_int_lit_p(x))) {
        None
    } else if al_truthy(&(nm)) {
        vec![0, vec![cons(nm, 1)]]
    } else if (pairp(x) && al_truthy(&(xal_xif_proper_list_p(x))) && symbolp(head(x)) && (!head(x).is_none())) {
        xal_t21_parse_op(x, signed)
    } else {
        None
    }
}

/// Folds a validated `+` operand list left to right within work bounds.
pub fn xal_t21_parse_sum(xs: Val, w: Val, signed: bool) -> Val {
    if (xs.is_none() || w.is_none()) {
        w
    } else {
        xal_t21_parse_sum(tail(xs), xal_t21_work_add(w, xal_t21_parse_work(head(xs), signed)), signed)
    }
}

/// Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application.
pub fn xal_t21_parse_op(x: Val, signed: bool) -> Val {
    let op = head(x).to_string();
    let xs = tail(x);
    let n = xal_list_len(xs);
    if (op == "+") {
        if ((n >= 2) && (n <= 8)) {
            xal_t21_parse_sum(xs, vec![0, None], signed)
        } else {
            None
        }
    } else if (op == "-") {
        if (n == 2) {
            xal_t21_work_add(xal_t21_parse_work(head(xs), signed), xal_t21_work_scale(xal_t21_parse_work(nth(1, xs), signed), -1))
        } else {
            None
        }
    } else if (op == "*") {
        if (!(n == 2)) {
            None
        } else if al_truthy(&(xal_t21_in_bound_p(head(xs), 1048576))) {
            if (al_truthy(&(signed)) || (head(xs) >= 0)) {
                xal_t21_work_scale(xal_t21_parse_work(nth(1, xs), signed), head(xs))
            } else {
                None
            }
        } else if al_truthy(&(xal_t21_in_bound_p(nth(1, xs), 1048576))) {
            if (al_truthy(&(signed)) || (nth(1, xs) >= 0)) {
                xal_t21_work_scale(xal_t21_parse_work(head(xs), signed), nth(1, xs))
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

/// Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants.
pub fn xal_t21_vlin_ok_p(expr: Val, signed: bool) -> bool {
    if (!(al_truthy(&(xal_t21_scan(vec![cons(expr, 1)], 0, HashMap::new(), signed))))) {
        None
    } else {
        let w = xal_t21_parse_work(expr, signed);
        if (!w.is_none()) {
            if al_truthy(&(xal_t21_in_bound_p(head(w), 1048576))) {
                if al_truthy(&(xal_t21_coeffs_in_bound_p(nth(1, w), 1048576))) {
                    (if al_truthy(&(signed)) { signed } else { ((!(nth(1, w)).is_none()) || (head(w) >= 0)) })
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

/// True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc.
pub fn xal_t21_vec_form_p(x: Val) -> bool {
    if (pairp(x) && al_truthy(&(xal_xif_proper_list_p(x))) && symbolp(head(x)) && (!head(x).is_none())) {
        let hs = string_downcase(head(x).to_string());
        let n = xal_list_len(x);
        al_or(
            (if al_truthy(&(xal_t21_vec_head_p(hs))) { (n == 3) } else { None }),
            || (if al_truthy(&(xal_t21_lenvec_head_p(hs))) { (n == 2) } else { None })
        )
    } else {
        None
    }
}

/// Length slot of a validated `xal-t21-vec-form-p` vector type.
pub fn xal_t21_vec_len_of(x: Val) -> Val {
    if (xal_list_len(x) == 3) {
        nth(2, x)
    } else {
        nth(1, x)
    }
}

/// Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression).
pub fn xal_t21_vec_type_ok_p(x: Val) -> bool {
    let l = xal_t21_vec_len_of(x);
    if al_truthy(&(xal_t21_int_lit_p(l))) {
        ((l >= 0) && (l <= 1048576))
    } else if symbolp(l) {
        (!xal_t21_len_sym_name(l).is_none())
    } else if pairp(l) {
        xal_t21_vlin_ok_p(l, None)
    } else {
        None
    }
}

/// Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation.
pub fn xal_t21_vec_push_types(x: Val, rem: Val) -> Val {
    if (xal_list_len(x) == 3) {
        cons(nth(1, x), rem)
    } else {
        rem
    }
}

/// Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type.
pub fn xal_t21_rec_fields_ok_p(items: Val) -> bool {
    if (!pairp(items)) {
        true
    } else if (symbolp(head(items)) &&
        (!head(items).is_none()) &&
        (string_downcase(head(items).to_string()) == "&open")) {
        true
    } else {
        let it = head(items);
        let fty = (if (!(pairp(it) && pairp(tail(it)))) { None } else { (if pairp(tail(tail(it))) { nth(2, it) } else { nth(1, it) }) });
        if (al_truthy(&(xal_t21_vec_form_p(fty))) && pairp(xal_t21_vec_len_of(fty))) {
            None
        } else {
            xal_t21_rec_fields_ok_p(tail(items))
        }
    }
}

/// Canonical XIF1 feature marker string for Wave-T21.
pub fn xal_t21_marker_str() -> String {
    "(__xa_xif_feat \"t21\")"
}

/// Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix.
pub fn xal_t21_desc_str_p(s: String) -> bool {
    let idx = string_find(s, "#L:", 0);
    if (idx < 0) {
        None
    } else {
        let r = try_parse_lisp((&s[al_wrap((idx + 3))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if al_eq(al_at(r, 0), sym("ok")) {
            if pairp(al_at(r, 1)) {
                (if (tail(al_at(r, 1))).is_none() { xal_t21_vlin_ok_p(head(al_at(r, 1)), true) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears.
pub fn xal_t21_types_need_p(stk: Val, n: i64) -> bool {
    if stk.is_none() {
        None
    } else if (n > 100000) {
        panic!("{}", "XIF1: length feature scan exceeds the type budget");
    } else if stringp(head(stk)) {
        if (string_find(head(stk), "#L:", 0) >= 0) {
            true
        } else {
            xal_t21_types_need_p(tail(stk), al_wrap((n + 1)))
        }
    } else if (!(pairp(head(stk)) && al_truthy(&(xal_xif_proper_list_p(head(stk)))))) {
        xal_t21_types_need_p(tail(stk), al_wrap((n + 1)))
    } else if (!(symbolp(head(head(stk))) && (!head(head(stk)).is_none()))) {
        xal_t21_types_need_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        let hs = string_downcase(head(x).to_string());
        if (hs == "quote") {
            xal_t21_types_need_p(rem, al_wrap((n + 1)))
        } else if al_truthy(&(xal_t21_vec_form_p(x))) {
            if pairp(xal_t21_vec_len_of(x)) {
                true
            } else {
                xal_t21_types_need_p(xal_t21_vec_push_types(x, rem), al_wrap((n + 1)))
            }
        } else if ((hs == "record") || (hs == "!record") || (hs == "&record")) {
            xal_t21_types_need_p(xal_xif_rec_push_types(tail(x), rem), al_wrap((n + 1)))
        } else if ((hs == "fn") && pairp(tail(x)) && pairp(tail(tail(x)))) {
            let rem1 = cons(nth(2, x), rem);
            xal_t21_types_need_p((if al_truthy(&(xal_xif_proper_list_p(nth(1, x)))) { append(nth(1, x), rem1) } else { rem1 }), al_wrap((n + 1)))
        } else if ((hs == "dyn") && pairp(tail(x)) && pairp(nth(1, x))) {
            xal_t21_types_need_p(xal_t18_dyn_push_types(x, rem), al_wrap((n + 1)))
        } else {
            xal_t21_types_need_p(xal_xif_push_elems(tail(x), rem), al_wrap((n + 1)))
        }
    }
}

/// Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`.
pub fn xal_t21_where_types(xs: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        acc
    } else if (symbolp(head(xs)) &&
        (!head(xs).is_none()) &&
        (string_downcase(head(xs).to_string()) == ":where")) {
        append(tail(xs), acc)
    } else {
        xal_t21_where_types(tail(xs), acc)
    }
}

/// Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form.
pub fn xal_t21_def_types(f: Val, acc: Val) -> Val {
    if (!(pairp(f) && pairp(tail(f)) && pairp(tail(tail(f))))) {
        acc
    } else {
        let hdr = nth(1, f);
        let a1 = (if pairp(hdr) { xal_t21_where_types(tail(hdr), acc) } else { acc });
        let a2 = xal_xif_stub_param_types(nth(2, f), a1);
        let tail_2 = tail(tail(tail(f)));
        if (pairp(tail_2) &&
            symbolp(head(tail_2)) &&
            (head(tail_2).to_string() == "->") &&
            pairp(tail(tail_2))) {
            cons(nth(1, tail_2), a2)
        } else {
            a2
        }
    }
}

/// Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples.
pub fn xal_t21_tmethods_types(ms: Val, acc: Val) -> Val {
    if (!pairp(ms)) {
        acc
    } else {
        let m = head(ms);
        xal_t21_tmethods_types(tail(ms), if (pairp(m) && pairp(tail(m)) && pairp(tail(tail(m)))) {
            xal_xif_stub_param_types(nth(1, m), cons(nth(2, m), acc))
        } else {
            acc
        })
    }
}

/// Collects associated-type RHS types from `__xa_impl_meta2` bindings.
pub fn xal_t21_binds_types(bs: Val, acc: Val) -> Val {
    if (!pairp(bs)) {
        acc
    } else {
        xal_t21_binds_types(tail(bs), (if (pairp(head(bs)) && pairp(tail(head(bs)))) { cons(nth(1, head(bs)), acc) } else { acc }))
    }
}

/// Collects descriptor codes and raw field types from `__xa_data_meta` variants.
pub fn xal_t21_data_types(vmeta: Val, rawvars: Val, acc: Val) -> Val {
    if pairp(vmeta) {
        let v = head(vmeta);
        xal_t21_data_types(tail(vmeta), rawvars, if (pairp(v) && (xal_list_len(v) >= 4) && pairp(nth(3, v))) {
            append(nth(3, v), acc)
        } else {
            acc
        })
    } else if pairp(rawvars) {
        let v = head(rawvars);
        xal_t21_data_types(None, tail(rawvars), (if (pairp(v) && pairp(tail(v))) { append(tail(v), acc) } else { acc }))
    } else {
        acc
    }
}

/// Collects signature types from a template's `def` forms and `links` stubs.
pub fn xal_t21_defs_links_types(defs: Val, links: Val, acc: Val) -> Val {
    if pairp(defs) {
        xal_t21_defs_links_types(tail(defs), links, xal_t21_def_types(head(defs), acc))
    } else if pairp(links) {
        let e = head(links);
        xal_t21_defs_links_types(None, tail(links), if (pairp(e) && (xal_list_len(e) >= 6) && pairp(nth(5, e))) {
            xal_t21_def_types(nth(5, e), acc)
        } else {
            acc
        })
    } else {
        acc
    }
}

/// Extracts the type-position worklist of a parsed XIF1 metadata record `f`.
pub fn xal_t21_meta_form_types(f: Val) -> Val {
    let h = string_downcase(head(f).to_string());
    let ml = xal_list_len(f);
    if (h == "__xa_type_meta") {
        let a0 = (if (ml >= 5) { vec![nth(4, f)] } else { None });
        if ((ml == 6) &&
            pairp(nth(5, f)) &&
            symbolp(head(nth(5, f))) &&
            (string_downcase((head(nth(5, f))).to_string()) == "ctr") &&
            pairp(tail(nth(5, f)))) {
            cons(nth(1, nth(5, f)), a0)
        } else {
            a0
        }
    } else if (h == "__xa_struct_meta") {
        let a0 = (if ((ml >= 4) && pairp(nth(3, f))) { nth(3, f) } else { None });
        if ((ml >= 6) && pairp(nth(5, f))) {
            append(nth(5, f), a0)
        } else {
            a0
        }
    } else if (h == "__xa_data_meta") {
        xal_t21_data_types((if (ml >= 4) { nth(3, f) } else { None }), (if (ml >= 7) { nth(6, f) } else { None }), None)
    } else if ((h == "__xa_trait_meta") || (h == "__xa_trait_meta2")) {
        if (ml >= 5) {
            xal_t21_tmethods_types(nth(4, f), None)
        } else {
            None
        }
    } else if (h == "__xa_impl_meta2") {
        if (ml >= 6) {
            xal_t21_binds_types(nth(5, f), None)
        } else {
            None
        }
    } else if (h == "__xa_tgen_meta") {
        xal_t21_defs_links_types((if (ml >= 4) { vec![nth(3, f)] } else { None }), (if (ml >= 5) { nth(4, f) } else { None }), None)
    } else if (h == "__xa_pimpl_meta") {
        xal_t21_defs_links_types((if (ml >= 7) { nth(6, f) } else { None }), (if (ml >= 8) { nth(7, f) } else { None }), None)
    } else if (h == "__xa_tdef_meta") {
        xal_t21_defs_links_types((if (ml >= 5) { vec![nth(4, f)] } else { None }), (if (ml >= 6) { nth(5, f) } else { None }), None)
    } else {
        None
    }
}

/// True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor).
pub fn xal_t21_meta_needs_marker_p(m: String) -> bool {
    if ((string_find(m, "vec", 0) < 0) && (string_find(m, "#L:", 0) < 0)) {
        None
    } else {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
            None
        } else {
            xal_t21_types_need_p(xal_t21_meta_form_types(head(al_at(r, 1))), 0)
        }
    }
}

/// True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types).
pub fn xal_t21_stub_needs_marker_p(stub: String) -> bool {
    if (string_find(stub, "vec", 0) < 0) {
        None
    } else {
        let r = try_parse_lisp(stub);
        if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
            None
        } else {
            xal_t21_types_need_p(xal_t21_def_types(head(al_at(r, 1)), None), 0)
        }
    }
}

/// Scans an interface's metadata list for any record requiring the `t21` marker.
pub fn xal_t21_metas_need_marker_p(ms: XalStrlist) -> bool {
    if ms.is_none() {
        None
    } else if al_truthy(&(xal_t21_meta_needs_marker_p(head(ms)))) {
        true
    } else {
        xal_t21_metas_need_marker_p(tail(ms))
    }
}

/// Scans an interface's parsed signature vector list for any stub requiring the `t21` marker.
pub fn xal_t21_sigs_need_marker_p(sigs: XalVeclist) -> bool {
    if sigs.is_none() {
        None
    } else if al_truthy(&(xal_t21_stub_needs_marker_p(al_at(head(sigs), 2)))) {
        true
    } else {
        xal_t21_sigs_need_marker_p(tail(sigs))
    }
}

/// Validates every compound length and `#L:` descriptor string in a metadata type worklist.
pub fn xal_t21_types_valid_p(stk: Val, n: i64) -> bool {
    if stk.is_none() {
        true
    } else if (n > 100000) {
        None
    } else if stringp(head(stk)) {
        if (string_find(head(stk), "#L:", 0) >= 0) {
            if al_truthy(&(xal_t21_desc_str_p(head(stk)))) {
                xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
            } else {
                None
            }
        } else {
            xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
        }
    } else if (!(pairp(head(stk)) && al_truthy(&(xal_xif_proper_list_p(head(stk)))))) {
        xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
    } else if (!(symbolp(head(head(stk))) && (!head(head(stk)).is_none()))) {
        xal_t21_types_valid_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        let hs = string_downcase(head(x).to_string());
        if (hs == "quote") {
            xal_t21_types_valid_p(rem, al_wrap((n + 1)))
        } else if al_truthy(&(xal_t21_vec_form_p(x))) {
            if al_truthy(&(xal_t21_vec_type_ok_p(x))) {
                xal_t21_types_valid_p(xal_t21_vec_push_types(x, rem), al_wrap((n + 1)))
            } else {
                None
            }
        } else if ((hs == "record") || (hs == "!record") || (hs == "&record")) {
            if al_truthy(&(xal_t21_rec_fields_ok_p(tail(x)))) {
                xal_t21_types_valid_p(xal_xif_rec_push_types(tail(x), rem), al_wrap((n + 1)))
            } else {
                None
            }
        } else if ((hs == "fn") && pairp(tail(x)) && pairp(tail(tail(x)))) {
            let rem1 = cons(nth(2, x), rem);
            xal_t21_types_valid_p((if al_truthy(&(xal_xif_proper_list_p(nth(1, x)))) { append(nth(1, x), rem1) } else { rem1 }), al_wrap((n + 1)))
        } else if ((hs == "dyn") && pairp(tail(x)) && pairp(nth(1, x))) {
            xal_t21_types_valid_p(xal_t18_dyn_push_types(x, rem), al_wrap((n + 1)))
        } else {
            xal_t21_types_valid_p(xal_xif_push_elems(tail(x), rem), al_wrap((n + 1)))
        }
    }
}

/// Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`.
pub fn xal_t21_metas_vlin_ok_p(ms: XalStrlist) -> bool {
    if ms.is_none() {
        true
    } else if ((string_find(head(ms), "vec", 0) < 0) && (string_find(head(ms), "#L:", 0) < 0)) {
        xal_t21_metas_vlin_ok_p(tail(ms))
    } else {
        let r = try_parse_lisp(head(ms));
        if al_eq(al_at(r, 0), sym("ok")) {
            if pairp(al_at(r, 1)) {
                if pairp(head(al_at(r, 1))) {
                    if al_truthy(&(xal_t21_types_valid_p(xal_t21_meta_form_types(head(al_at(r, 1))), 0))) {
                        xal_t21_metas_vlin_ok_p(tail(ms))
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

/// Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed.
pub fn xal_t21_iface_ok_p(metas: XalStrlist, sigs: XalVeclist) -> bool {
    if al_truthy(&(xal_t21_metas_vlin_ok_p(metas))) {
        if al_truthy(&(xal_t15_member_p(xal_t21_marker_str(), metas))) {
            true
        } else {
            (!(al_truthy(&(xal_t21_metas_need_marker_p(metas))) ||
                al_truthy(&(xal_t21_sigs_need_marker_p(sigs)))))
        }
    } else {
        None
    }
}

/// Classifies one producer interface record: `2` (has `t21` marker), `1` (valid without `t21`), or `-1` (missing `t21`).
pub fn xal_t21_producer_status(rec: Vec<Val>) -> i64 {
    let metas = al_at(rec, 1);
    let sigs = al_at(rec, 2);
    if al_truthy(&(xal_t15_member_p(xal_t21_marker_str(), metas))) {
        2
    } else if (al_truthy(&(xal_t21_metas_need_marker_p(metas))) ||
        al_truthy(&(xal_t21_sigs_need_marker_p(sigs)))) {
        -1
    } else {
        1
    }
}

/// Builds the per-producer Wave-T21 status cache (`idx -> 1|2|-1`) stored in `ictx` slot 6.
pub fn xal_t21_status_map(imap: XalIdxvecmap, ks: XalIntlist, acc: XalIdxintmap) -> XalIdxintmap {
    if ks.is_none() {
        acc
    } else {
        let u = head(ks);
        let rec = imap.get(u);
        xal_t21_status_map(imap, tail(ks), map_put(acc, u, (if al_truthy(&(rec)) { xal_t21_producer_status(rec) } else { 1 })))
    }
}

/// Formats the exact Section 7.1 missing-marker diagnostic for producer unit `u`.
pub fn xal_t21_missing_err(u: i64) -> String {
    concat("cross-unit interface of ", u.to_string(), " uses Wave-T21 records without the t21 marker")
}

/// Validates producer `u` directly against `imap` before flattening metadata, raising on a missing `t21` marker.
pub fn xal_t21_chk_producer(u: i64, imap: XalIdxvecmap) -> bool {
    let rec = imap.get(u);
    if (al_truthy(&(rec)) && (xal_t21_producer_status(rec) == -1)) {
        panic!("{}", xal_t21_missing_err(u));
    } else {
        true
    }
}

/// Validates producer `u` using the cached status map in `ictx` slot 6 (or `imap`), raising on a missing `t21` marker.
pub fn xal_t21_chk_producer_ctx(u: i64, ictx: Vec<Val>) -> bool {
    let stmap = al_vec_get_or(ictx, 6, None);
    if stmap.is_none() {
        xal_t21_chk_producer(u, al_at(ictx, 0))
    } else if (al_map_get_or(stmap, u, 1) == -1) {
        panic!("{}", xal_t21_missing_err(u));
    } else {
        true
    }
}

/// True when producer `u`'s interface carries `(__xa_xif_feat "t21")`.
pub fn xal_t21_producer_has_marker_p(u: i64, ictx: Vec<Val>) -> bool {
    let stmap = al_vec_get_or(ictx, 6, None);
    if stmap.is_none() {
        let rec = (al_at(ictx, 0)).get(u);
        (if (!rec.is_none()) { xal_t15_member_p(xal_t21_marker_str(), al_at(rec, 1)) } else { None })
    } else {
        (al_map_get_or(stmap, u, 1) == 2)
    }
}

/// Partitions sorted signature names by their producing unit index, adding every signature producer to `pset`.
pub fn xal_t21_group_sigs(snames: XalStrlist, smap: XalVecmap, pset: XalIdxset, psigs: HashMap<i64, XalStrlist>) -> Val {
    if snames.is_none() {
        cons(pset, psigs)
    } else {
        let nm = head(snames);
        let rec = smap.get(nm);
        let u = al_at(rec, 0);
        xal_t21_group_sigs(tail(snames), smap, map_put(pset, u, true), map_put(psigs, u, cons(nm, al_map_get_or(psigs, u, None))))
    }
}

/// Emits `(xif-unit <idx> <t21-p>)` followed by that producer's metadata and sorted signatures for each producer in `pids`.
pub fn xal_t21_emit_groups(pids: XalIntlist, mset: XalIdxset, psigs: HashMap<i64, XalStrlist>, ictx: Vec<Val>, acc: XalStrlist) -> XalStrlist {
    if pids.is_none() {
        acc
    } else {
        let u = head(pids);
        let _chk = xal_t21_chk_producer_ctx(u, ictx);
        let imap = al_at(ictx, 0);
        let smap = al_at(ictx, 2);
        let um_rev = (if mset.contains_key(u) { xal_xif_meta_items_one(al_at(imap.get(u), 1), None) } else { None });
        let us_rev = xal_xif_sig_items(reverse(al_map_get_or(psigs, u, None)), smap, None);
        if (um_rev.is_none() && us_rev.is_none()) {
            xal_t21_emit_groups(tail(pids), mset, psigs, ictx, acc)
        } else {
            let hdr = concat("(xif-unit ", u.to_string(), (if al_truthy(&(xal_t21_producer_has_marker_p(u, ictx))) { " t)\n" } else { " nil)\n" }));
            xal_t21_emit_groups(tail(pids), mset, psigs, ictx, append(us_rev, append(um_rev, cons(hdr, acc))))
        }
    }
}

/// Shared producer-grouped serializer for `xal-xif-meta-text-for` (phase-2 metadata imports; pins stay outside groups).
pub fn xal_t21_meta_text_for(mods: XalIdxset, ictx: Vec<Val>) -> String {
    let pids = xal_xif_sort_fx(map_keys(mods));
    let items = if pids.is_none() {
        None
    } else {
        xal_t21_emit_groups(pids, mods, HashMap::new(), ictx, None)
    };
    if items.is_none() {
        ""
    } else {
        bytes_concat(cons("(", append(reverse(items), vec![")\n"])))
    }
}

/// Shared producer-grouped serializer for `xal-xif-text-of` (both metadata and signatures grouped per producer; `xif-ustd` outside).
pub fn xal_t21_text_of(mods: XalIdxset, snames: XalStrlist, u_items: XalStrlist, ictx: Vec<Val>) -> String {
    let sg = xal_t21_group_sigs(snames, al_at(ictx, 2), mods, HashMap::new());
    let pids = xal_xif_sort_fx(map_keys(head(sg)));
    let g_items = (if pids.is_none() { None } else { xal_t21_emit_groups(pids, mods, tail(sg), ictx, None) });
    if (g_items.is_none() && u_items.is_none()) {
        ""
    } else {
        bytes_concat(cons("(", append(reverse(g_items), append(reverse(u_items), vec![")\n"]))))
    }
}

/// Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation.
pub fn xal_t21_st_grammar() -> Option<String> {
    let ok_stubs = vec![
        "(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
        "(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
        "(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
        "(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)"
    ];
    let bad_stubs = vec![
        "(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
        "(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
        "(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
        "(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)"
    ];
    if (!(al_truthy(&(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")"))) &&
        (!(al_truthy(&(xal_xif_valid_meta_p("(__xa_xif_feat \"t99\")"))))) &&
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")).is_none())) {
        "Self-test failed: Wave-T21 feature marker validation or dup key"
    } else if (!(al_truthy(&(xal_t21_st_all_stubs_p(ok_stubs, true))))) {
        "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub"
    } else if (!(al_truthy(&(xal_t21_st_all_stubs_p(bad_stubs, None))))) {
        "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub"
    } else {
        None
    }
}

/// Checks that every stub in `xs` matches expected validity `want`.
pub fn xal_t21_st_all_stubs_p(xs: XalStrlist, want: bool) -> bool {
    if xs.is_none() {
        true
    } else if al_eq(xal_xif_valid_stub_p("f", head(xs)), want) {
        xal_t21_st_all_stubs_p(tail(xs), want)
    } else {
        None
    }
}

/// True when an `xa-try` result trapped with an error message containing `needle`.
pub fn xal_t21_st_err_has_p(res: Val, needle: String) -> bool {
    (
        (!(al_eq(al_at(res, 0), sym("ok")))) &&
        (stringp(al_at(res, 1)) && (string_find(al_at(res, 1), needle, 0) >= 0))
    )
}

/// Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups.
// !caps: !try
pub fn xal_t21_st_provenance() -> Option<String> {
    let st_t21 = "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)";
    let st_plain = "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)";
    let m_t21 = "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))";
    let m_t21_feat = xal_t21_marker_str();
    let xif_ok = bytes_concat(vec!["XIF1\nT\nM ", m_t21_feat, "\nS grow 1 ", st_t21, "\n"]);
    let xif_no_s = bytes_concat(vec!["XIF1\nT\nS grow 1 ", st_t21, "\n"]);
    let xif_no_m = bytes_concat(vec!["XIF1\nT vplus\nM ", m_t21, "\n"]);
    let xif_bad_m = bytes_concat(
        vec![
            "XIF1\nT vplus\nM ",
            m_t21_feat,
            "\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n"
        ]
    );
    let r_a = vec![None, vec![m_t21_feat], vec![vec!["grow", 1, st_t21]]];
    let r_b_bad = vec![
        None,
        None,
        vec![vec!["grow2", 1, "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"]]
    ];
    let r_b_ok = vec![None, None, vec![vec!["idv", 1, st_plain]]];
    let r_m_ok = vec![vec!["vplus"], vec![m_t21_feat, m_t21], None];
    let r_m_bad = vec![vec!["vplus"], vec![m_t21], None];
    let imap_ab = map_put(map_put(map_put(HashMap::new(), 0, r_a), 1, r_b_ok), 2, vec![None, None, None]);
    let imap_ba = map_put(map_put(map_put(HashMap::new(), 0, r_b_ok), 1, r_a), 2, vec![None, None, None]);
    let imap_bad_ab = map_put(map_put(map_put(HashMap::new(), 0, r_a), 1, r_b_bad), 2, vec![None, None, None]);
    let imap_bad_ba = map_put(map_put(map_put(HashMap::new(), 0, r_b_bad), 1, r_a), 2, vec![None, None, None]);
    let imap_m_ok = map_put(map_put(HashMap::new(), 0, r_m_ok), 1, vec![None, None, None]);
    let imap_m_bad = map_put(map_put(HashMap::new(), 0, r_m_bad), 1, vec![None, None, None]);
    let ictx_ab = xal_xif_context(imap_ab, 3, map_put(HashMap::new(), "vec-get-or", true));
    let ictx_ba = xal_xif_context(imap_ba, 3, map_put(HashMap::new(), "vec-get-or", true));
    let ictx_bad_ab = xal_xif_context(imap_bad_ab, 3, HashMap::new());
    let ictx_bad_ba = xal_xif_context(imap_bad_ba, 3, HashMap::new());
    let ictx_m_ok = xal_xif_context(imap_m_ok, 2, HashMap::new());
    let ictx_m_bad = xal_xif_context(imap_m_bad, 2, HashMap::new());
    let cbin = bytes_concat(vec![bytes_u32(4), "grow", bytes_u32(3), "idv", bytes_u32(10), "vec-get-or"]);
    let cbin_bad = bytes_concat(vec![bytes_u32(4), "grow", bytes_u32(5), "grow2"]);
    let cbin_m = bytes_concat(vec![bytes_u32(5), "vplus"]);
    let txt_ab = xal_xif_text_for(2, cbin, "", "", ictx_ab);
    let txt_ba = xal_xif_text_for(2, cbin, "", "", ictx_ba);
    let mtxt_ok = xal_xif_items_with_pins(
        xal_xif_meta_text_for(1, cbin_m, "", "", ictx_m_ok),
        "(xif-meta (__xa_data_base \"d\" 1000))"
    );
    let want = "uses Wave-T21 records without the t21 marker";
    let err_bad_ab = xa_try(
        (|| {
            xal_xif_text_for(2, cbin_bad, "", "", ictx_bad_ab)
        })
    );
    let err_bad_ba = xa_try(
        (|| {
            xal_xif_text_for(2, cbin_bad, "", "", ictx_bad_ba)
        })
    );
    let err_m_bad = xa_try(
        (|| {
            xal_xif_meta_text_for(1, cbin_m, "", "", ictx_m_bad)
        })
    );
    let err_mi_bad = xa_try(
        (|| {
            xal_xif_meta_items(vec![0], imap_m_bad, None)
        })
    );
    let err_sel_bad = xa_try(
        (|| {
            xal_xif_add_sig("grow2", 2, ictx_bad_ab, HashMap::new())
        })
    );
    if al_truthy(&(xal_err_of(xal_xif_parse(xif_ok)))) {
        "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker"
    } else if (!(al_truthy(&(xal_err_of(xal_xif_parse(xif_no_s)))) &&
        al_truthy(&(xal_err_of(xal_xif_parse(xif_no_m)))) &&
        al_truthy(&(xal_err_of(xal_xif_parse(xif_bad_m)))))) {
        "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata"
    } else if ((string_find(txt_ab, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", 0) < 0) ||
        (string_find(txt_ab, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) ||
        (string_find(txt_ab, "(xif-ustd \"vec-get-or\")", 0) < 0) ||
        (string_find(txt_ba, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) ||
        (string_find(txt_ba, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", 0) < 0)) {
        "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order"
    } else if ((string_find(mtxt_ok, "(xif-unit 0 t)\n", 0) < 0) ||
        (string_find(mtxt_ok, "(xif-meta (__xa_data_base \"d\" 1000)))", 0) < 0)) {
        "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin"
    } else if (!(al_truthy(&(xal_t21_st_err_has_p(err_bad_ab, want))) &&
        al_truthy(&(xal_t21_st_err_has_p(err_bad_ba, want))) &&
        al_truthy(&(xal_t21_st_err_has_p(err_m_bad, want))) &&
        al_truthy(&(xal_t21_st_err_has_p(err_mi_bad, want))) &&
        al_truthy(&(xal_t21_st_err_has_p(err_sel_bad, want))))) {
        "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening"
    } else {
        None
    }
}

/// Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil.
// !caps: !try
pub fn xal_run_self_test_t21() -> Option<String> {
    al_or(
        xal_t21_st_grammar(),
        || al_or(
            xal_t21_st_provenance(),
            || {
                let r = xa_try(
                    (|| {
                        xal_t21_types_need_p(vec![vec![sym("vec"), sym("i64"), vec![sym("+"), sym("n"), 1]]], 100001)
                    })
                );
                if (al_eq(al_at(r, 0), sym("err")) &&
                    (string_find((al_at(r, 1)).to_string(), "exceeds the type budget", 0) >= 0)) {
                    None
                } else {
                    "T21 XIF type walk must fail closed on budget exhaustion"
                }
            }
        )
    )
}

