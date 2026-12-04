// [Alien pure view (rust) | 741 fns, 0 structs | 27 effectful]
// effects: pmap=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Hygienic Result short-circuiting binder: (cons t val) continues, (cons nil err) returns early.
// macro
pub fn xan_let_ok(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], sym("res#"), vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xan-let-ok"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Discovered pure macro (via alien-fmt --discover-macros)
/// Construct a (cons nil msg) error Result by concatenating two string fragments.
// macro
pub fn xan_err_cat(a: Val, b: Val) -> Val {
    vec![sym("cons"), None, vec![sym("cat"), a, b]]
}

/// Type aliases for common native verifier container, result, and predicate shapes.
pub type XanStrList = Vec<String>;

pub type XanSymList = Vec<Symbol>;

pub type XanIntList = Vec<i64>;

pub type XanStrMap = HashMap<String, String>;

pub type XanStrSet = HashMap<String, bool>;

pub type XanSymSet = HashMap<Symbol, bool>;

pub type XanIntSet = HashMap<i64, bool>;

pub type XanIntUSet = HashMap<i64, bool>;

pub type XanIntAnyUMap = HashMap<i64, Val>;

pub type XanIntCntUMap = HashMap<i64, i64>;

pub type XanAnyUMap = HashMap<Val, Val>;

pub type XanStrPair = (String, String);

pub type XanResPair = (bool, Val);

pub type XanRes<A> = (bool, A);

pub type XanPred<A> = Box<dyn Fn(A) -> bool>;

/// Write text to stdout without duplicating a trailing newline.
// !caps: !io
pub fn xan_write_stdout(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, -1) == 10) {
        print((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(s)
    }
}

/// Write text to stderr, falling back to stdout if /dev/stderr is absent.
// !caps: (!io !fs-ro)
pub fn xan_write_stderr(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (!sys_stat("/dev/stderr").is_none()) {
        if (al_at(s, -1) == 10) {
            print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            print_err(s)
        }
    } else {
        xan_write_stdout(s)
    }
}

/// Print a formatted alien-verify CLI error to stderr and return exit code 1.
// !caps: (!io !fs-ro)
pub fn xan_err(msg: String) -> i64 {
    xan_write_stderr(concat("alien-verify: error: ", msg, "\n"));
    1
}

/// Tail-recursively prepend reversed list elements onto a tail without stack growth.
pub fn xan_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xan_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Concatenate two lists in O(n) via tail-recursive reverse-append.
pub fn xan_append_fast<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xan_rev_append(reverse(xs), ys)
}

/// Tail-recursively verify that every element of a list satisfies a predicate function.
pub fn xan_list_all_p<A>(pred: XanPred<A>, xs: Vec<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(pred(head(xs))) {
        xan_list_all_p(pred, tail(xs))
    } else {
        None
    }
}

/// Tail-recursively transform each list element through a pure function into a reversed accumulator.
pub fn xan_list_map_rev<A, B>(f: impl Fn(A) -> B, xs: Vec<A>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xan_list_map_rev(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Map a pure function over a list in linear time preserving element order.
pub fn xan_list_map<A, B>(f: impl Fn(A) -> B, xs: Vec<A>) -> Vec<B> {
    xan_list_map_rev(f, xs, None)
}

/// Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
pub fn xan_proper_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xan_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Return the length of a proper list, or -1 if improper/dotted.
pub fn xan_proper_list_len(xs: Val) -> i64 {
    xan_proper_list_len_loop(xs, 0)
}

/// Return true if a value is a proper nil-terminated list.
pub fn xan_proper_list_p(xs: Val) -> bool {
    (xan_proper_list_len(xs) >= 0)
}

/// Verify that every element of a proper list is a symbol.
pub fn xan_all_symbols_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && symbolp(head(xs))) {
        xan_all_symbols_p(tail(xs))
    } else {
        None
    }
}

/// Validate the 5-element shape, non-boolean symbol name, and variable list of a law/verify-theorem form.
pub fn xan_law_form_valid_p(f: Val) -> Val {
    if (xan_proper_list_len(f) == 5) {
        if symbolp(head(tail(f))) {
            if (!head(tail(f)).is_none()) {
                (if (!(al_eq(head(tail(f)), true))) { xan_all_symbols_p(nth(2, f)) } else { None })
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

/// Compute exact BigInt absolute value for GCD and linear-combination weights.
pub fn xan_abs(n: Val) -> Val {
    if (n < 0) {
        (0 - n)
    } else {
        n
    }
}

/// Euclidean GCD loop over non-negative exact BigInts for Chvatal-Gomory cuts.
pub fn xan_gcd_loop(a: Val, b: Val) -> Val {
    if (b == 0) {
        a
    } else {
        xan_gcd_loop(b, al_mod(a, b))
    }
}

/// Compute the non-negative exact BigInt greatest common divisor of two integers.
pub fn xan_gcd(a: Val, b: Val) -> Val {
    let aa = xan_abs(a);
    let bb = xan_abs(b);
    if (aa == 0) {
        bb
    } else if (bb == 0) {
        aa
    } else {
        xan_gcd_loop(aa, bb)
    }
}

/// Exact ceiling division for d > 0 using Alien's exact floor division / and mod
pub fn xan_ceil_div(a: Val, d: Val) -> Val {
    let q = al_div(a, d);
    let r = al_mod(a, d);
    if (r == 0) {
        q
    } else {
        (q + 1)
    }
}

/// Return true if a filesystem path exists and is not a directory according to sys-stat.
// !caps: !fs-ro
pub fn xan_regular_file_p(path: String) -> bool {
    let st = sys_stat(path);
    ((!st.is_none()) && (!(al_truthy(nth(3, st)))))
}

/// Format a nanosecond duration as milliseconds with one decimal place.
pub fn xan_format_ms(dt_ns: Val) -> String {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Recognize a literal byte prefix without an interpreted per-byte loop.
pub fn xan_str_starts_with_p(s: String, pfx: String) -> bool {
    string_eq_at(s, 0, pfx)
}

/// Return true if a literal byte substring is present.
pub fn xan_str_contains_p(hay: String, needle: String) -> bool {
    (string_find(hay, needle, 0) >= 0)
}

/// Join fragments without allocating a second list for separators.
pub fn xan_join(items: XanStrList, sep: String) -> String {
    string_join(items, sep)
}

/// Escape quotes, backslashes, and control characters for --json diagnostic output.
pub fn xan_json_esc_loop(s: String, i: i64, n: i64, acc: XanStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(s, i);
        xan_json_esc_loop(s, al_wrap((i + 1)), n, cons(
            (if (c == 34) { "\\\"" } else { (if (c == 92) { "\\\\" } else { (if (c == 10) { "\\n" } else { (if (c == 13) { "\\r" } else { (if (c == 9) { "\\t" } else { (if (c < 32) { " " } else { string_ref(s, i) }) }) }) }) }) }),
            acc
        ))
    }
}

/// Format a string as a JSON-escaped double-quoted string literal.
pub fn xan_json_str(s: String) -> String {
    concat("\"", xan_json_esc_loop(s, 0, s.len(), None), "\"")
}

/// Convert vector elements from high to low index into a list.
pub fn xan_vec_to_list_loop<A>(v: Vec<A>, i: i64, acc: Vec<A>) -> Vec<A> {
    if (i < 0) {
        acc
    } else {
        xan_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))
    }
}

/// Convert a vector literal into a list for AST scanning.
pub fn xan_vec_to_list<A>(v: Vec<A>) -> Vec<A> {
    xan_vec_to_list_loop(v, al_wrap((v.len() - 1)), None)
}

/// Runtime exact domain bounds (matching compiled Alien runtime & xa_lean)
pub fn xan_fx_min() -> Val {
    (0 - 1152921504606846976)
}

/// Return Alien's maximum signed 61-bit tagged fixnum (2^60 - 1).
pub fn xan_fx_max() -> Val {
    1152921504606846975
}

/// Return the minimum signed 64-bit integer (-2^63) for raw struct fields and packed i64 lanes.
pub fn xan_i64_raw_min() -> Val {
    (0 - bigint("9223372036854775808"))
}

/// Return the maximum signed 64-bit integer (2^63 - 1) for raw struct fields and packed i64 lanes.
pub fn xan_i64_raw_max() -> Val {
    9223372036854775807
}

/// Return the maximum sound runtime container length bound (2^47).
pub fn xan_vlen_max() -> Val {
    140737488355328
}

/// Return the minimum signed 32-bit element value (-2^31) for i32-vec bounds.
pub fn xan_i32_min() -> Val {
    (0 - 2147483648)
}

/// Return the maximum signed 32-bit element value (2^31 - 1) for i32-vec bounds.
pub fn xan_i32_max() -> Val {
    2147483647
}

/// Return the runtime maximum element count cap for i64-vec and f64-vec allocations.
pub fn xan_i64vec_cap() -> Val {
    33554432
}

/// Return the runtime maximum element count cap for i32-vec allocations.
pub fn xan_i32vec_cap() -> Val {
    134217724
}

/// Return the runtime maximum element count cap for f32-vec allocations.
pub fn xan_f32vec_cap() -> Val {
    134217724
}

/// Return the runtime maximum element count cap for u8-vec allocations.
pub fn xan_u8vec_cap() -> Val {
    268435456
}

/// Source reader.  The verifier MUST read a program exactly as the compiler does, so it uses pure `try-parse-lisp` (the
/// compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, bare-`.` dotted tails, f64 literals,
/// ASCII case folding of symbols) instead of a private re-implementation.  The earlier private tokenizer did not know `|...|`
/// (so `|a b|`, `|;|` or `|"|` desynchronised it from the compiler, and a program could be verified against a different
/// AST than the one compiled) and read `1.5` as a symbol.  f64 values have no faithful model in the integer/Lean encoding, so a
/// float literal anywhere in the source (code or quoted data) is rejected rather than modelled (`|1.5|` is a symbol, not a
/// float literal, and is accepted).
pub fn xan_has_f64_p(stk: Vec<Val>) -> bool {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if f64p(x) {
            true
        } else if pairp(x) {
            xan_has_f64_p(cons(head(x), cons(tail(x), rest)))
        } else if vecp(x) {
            xan_has_f64_p(xan_rev_append(reverse(xan_vec_to_list(x)), rest))
        } else {
            xan_has_f64_p(rest)
        }
    }
}

/// Parses Alien source with pure `try-parse-lisp` without `!try`, reporting syntax and f64-literal errors as `(nil . msg)`.
pub fn xan_parse_lisp(src: String) -> XanResPair {
    let r = try_parse_lisp(src);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        cons(None, concat("parse error: ", (al_at(r, 1)).to_string()))
    } else if al_truthy(xan_has_f64_p(vec![al_at(r, 1)])) {
        cons(
            None,
            "float literal is not modelled by the native verifier (f64 values are unmodelled; verification fails closed)"
        )
    } else {
        cons(true, al_at(r, 1))
    }
}

/// Recognize mutable/linear container base types that permit a leading '!' uniqueness sigil.
pub fn xan_bang_base_p(s: Val) -> Val {
    (
        (s == "vec") ||
        (
            (s == "map") ||
            (
                (s == "i64-vec") ||
                ((s == "f64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
            )
        )
    )
}

/// Strip a valid leading '!' uniqueness prefix from a container type name and lowercase it.
pub fn xan_unbang_type_str(sym_2: Val) -> Val {
    let s = string_downcase((if symbolp(sym_2) { sym_2.to_string() } else { sym_2 }));
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        let base = (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if al_truthy(xan_bang_base_p(base)) {
            base
        } else {
            s
        }
    } else {
        s
    }
}

/// Recognize reserved built-in type and keyword names forbidden as type parameter or alias names.
pub fn xan_builtin_type_name_p(s: Val) -> Val {
    (
        (s == "any") ||
        (
            (s == "val") ||
            (
                (s == "t") ||
                (
                    (s == "nil") ||
                    (
                        (s == "_") ||
                        (
                            (s == "i64") ||
                            (
                                (s == "int") ||
                                (
                                    (s == "fixnum") ||
                                    (
                                        (s == "f64") ||
                                        (
                                            (s == "float") ||
                                            (
                                                (s == "bool") ||
                                                (
                                                    (s == "boolean") ||
                                                    (
                                                        (s == "str") ||
                                                        (
                                                            (s == "string") ||
                                                            (
                                                                (s == "sym") ||
                                                                (
                                                                    (s == "symbol") ||
                                                                    (
                                                                        (s == "slice") ||
                                                                        (
                                                                            (s == "f64-vec") ||
                                                                            (
                                                                                (s == "i64-vec") ||
                                                                                (
                                                                                    (s == "f32-vec") ||
                                                                                    (
                                                                                        (s == "i32-vec") ||
                                                                                        (
                                                                                            (s == "u8-vec") ||
                                                                                            (
                                                                                                (s == "vec") ||
                                                                                                (
                                                                                                    (s == "vector") ||
                                                                                                    (
                                                                                                        (s == "pvec") ||
                                                                                                        (
                                                                                                            (s == "map") ||
                                                                                                            (
                                                                                                                (s == "pid") ||
                                                                                                                (
                                                                                                                    (s == "pair") ||
                                                                                                                    (
                                                                                                                        (s == "list") ||
                                                                                                                        (
                                                                                                                            (s == "fn") ||
                                                                                                                            (
                                                                                                                                (s == "function") ||
                                                                                                                                (
                                                                                                                                    (s == "?") ||
                                                                                                                                    (
                                                                                                                                        (s == "tuple") ||
                                                                                                                                        (
                                                                                                                                            (s == "future") ||
                                                                                                                                            (
                                                                                                                                                (s == "values") ||
                                                                                                                                                (
                                                                                                                                                    (s == "struct") ||
                                                                                                                                                    (
                                                                                                                                                        (s == "defstruct") ||
                                                                                                                                                        (
                                                                                                                                                            (s == "data") ||
                                                                                                                                                            (
                                                                                                                                                                (s == "type") ||
                                                                                                                                                                ((s == "module") || ((s == "import") || ((s == "export") || (s == "__xan_nom"))))
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Check whether a symbol names a built-in Alien primitive or container type.
pub fn xan_known_prim_type_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = xan_unbang_type_str(sym_2);
        (
            (s == "i64") ||
            (
                (s == "int") ||
                (
                    (s == "fixnum") ||
                    (
                        (s == "f64") ||
                        (
                            (s == "float") ||
                            (
                                (s == "bool") ||
                                (
                                    (s == "boolean") ||
                                    (
                                        (s == "str") ||
                                        (
                                            (s == "string") ||
                                            (
                                                (s == "sym") ||
                                                (
                                                    (s == "symbol") ||
                                                    (
                                                        (s == "slice") ||
                                                        (
                                                            (s == "f64-vec") ||
                                                            (
                                                                (s == "i64-vec") ||
                                                                (
                                                                    (s == "f32-vec") ||
                                                                    (
                                                                        (s == "i32-vec") ||
                                                                        (
                                                                            (s == "u8-vec") ||
                                                                            (
                                                                                (s == "vec") ||
                                                                                (
                                                                                    (s == "vector") ||
                                                                                    (
                                                                                        (s == "pvec") ||
                                                                                        (
                                                                                            (s == "map") ||
                                                                                            (
                                                                                                (s == "pid") ||
                                                                                                (
                                                                                                    (s == "any") ||
                                                                                                    (
                                                                                                        (s == "val") ||
                                                                                                        ((s == "list") || ((s == "pair") || ((s == "fn") || ((s == "function") || (s == "future")))))
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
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

/// Return true if a token is the '->' return-type separator symbol.
pub fn xan_arrow_sym_p(x: Val) -> Val {
    (symbolp(x) && (x.to_string() == "->"))
}

/// Return true if a symbol begins with '!' (capability annotation or uniqueness sigil).
pub fn xan_sym_bang_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Validate a lowercased capability name against Alien's static capability set.
pub fn xan_cap_name_valid_p(low: Val) -> Val {
    (
        (low == "io") ||
        (
            (low == "fs-ro") ||
            (
                (low == "fs-rw") ||
                (
                    (low == "fs") ||
                    (
                        (low == "net") ||
                        (
                            (low == "exec") ||
                            ((low == "actors") || ((low == "jit") || ((low == "try") || (low == "dyn"))))
                        )
                    )
                )
            )
        )
    )
}

/// Recognize an effect variable (!e): '!' followed by a non-builtin-cap, non-pure, non-unique-base name.
pub fn xan_eff_var_p(x: Val) -> Val {
    if symbolp(x) {
        if (!x.is_none()) {
            if (!(al_eq(x, true))) {
                {
                    let raw = x.to_string();
                    if (raw.len() > 1) {
                        if (al_at(raw, 0) == 33) {
                            if (!al_truthy(xan_has_slash_p(raw))) {
                                {
                                    let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                                    (
                                        (!(low == "pure")) &&
                                        ((!al_truthy(xan_cap_name_valid_p(low))) && (!al_truthy(xan_bang_base_p(low))))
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

/// Detect whether a header token is a capability annotation (!cap or (!cap ...)).
pub fn xan_cap_form_p(c0: Val) -> Val {
    al_or(xan_sym_bang_p(c0), || (if pairp(c0) { xan_sym_bang_p(head(c0)) } else { None }))
}

/// Parse a single capability symbol or in-scope effect variable, rejecting removed !pure and undeclared effects.
pub fn xan_parse_one_cap(sym_2: Val, ep_set: Val) -> Val {
    if (!symbolp(sym_2)) {
        xan_err_cat("Unknown capability annotation: ", sym_2.to_string())
    } else {
        let raw = sym_2.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
            xan_err_cat("Unknown capability annotation: ", raw)
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                cons(None, "Capability error: functions are pure by default; !pure is removed")
            } else if al_truthy(xan_cap_name_valid_p(low)) {
                cons(true, low)
            } else if (al_truthy(xan_eff_var_p(sym_2)) && (!ep_set.is_none()) && ep_set.contains_key(sym_2)) {
                cons(true, string_downcase(raw))
            } else {
                xan_err_cat("Unknown capability annotation: ", raw)
            }
        }
    }
}

/// Validate and format a parenthesized list of capability annotations and in-scope effect variables.
pub fn xan_parse_cap_list_loop(xs: Val, hasother: Val, acc: Val, ep_set: Val) -> Val {
    if xs.is_none() {
        if hasother.is_none() {
            cons(None, "Unknown capability annotation: empty capability list")
        } else {
            cons(true, vec![sym("effect"), None, bytes_concat(reverse(cons(")", acc)))])
        }
    } else if (!pairp(xs)) {
        cons(None, "Unknown capability annotation: invalid capability list")
    } else {
        xan_let_ok((pr(xan_parse_one_cap(head(xs), ep_set)))(), {
            let sep = (if tail(acc).is_none() { "" } else { " " });
            let nacc = cons(head(xs).to_string(), cons(sep, acc));
            xan_parse_cap_list_loop(tail(xs), true, nacc, ep_set)
        })
    }
}

/// Parse a function header capability clause into (vec cap-mode cap-err cap-spec).
pub fn xan_parse_fn_cap_spec(c0: Val, ep_set: Val) -> Val {
    if symbolp(c0) {
        let pr = xan_parse_one_cap(c0, ep_set);
        if head(pr).is_none() {
            vec![sym("effect"), tail(pr), c0.to_string()]
        } else {
            vec![sym("effect"), None, c0.to_string()]
        }
    } else if (pairp(c0) && al_truthy(xan_proper_list_p(c0))) {
        let res = xan_parse_cap_list_loop(c0, None, vec!["("], ep_set);
        if head(res).is_none() {
            vec![sym("effect"), tail(res), ""]
        } else {
            tail(res)
        }
    } else {
        vec![sym("effect"), "Unknown capability annotation: invalid capability spec", ""]
    }
}

/// Validate every item in a non-empty (fn (...) R (!c1 !e ...)) effect list (rejecting !pure and undeclared !e).
pub fn xan_valid_fn_eff_list_p(xs: Val, ep_set: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else {
        let c = head(xs);
        if (!symbolp(c)) {
            None
        } else {
            let raw = c.to_string();
            if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
                None
            } else {
                let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if (al_truthy(xan_cap_name_valid_p(low)) ||
                    (al_truthy(xan_eff_var_p(c)) && (!ep_set.is_none()) && ep_set.contains_key(c))) {
                    xan_valid_fn_eff_list_p(tail(xs), ep_set)
                } else {
                    None
                }
            }
        }
    }
}

/// Validate the 3rd effect argument of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e ...).
pub fn xan_valid_fn_eff_p(eff: Val, ep_set: Val) -> Val {
    if eff.is_none() {
        true
    } else if symbolp(eff) {
        let raw = eff.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
            None
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                true
            } else {
                al_or(
                    xan_cap_name_valid_p(low),
                    || if al_truthy(xan_eff_var_p(eff)) {
                        ((!ep_set.is_none()) && ep_set.contains_key(eff))
                    } else {
                        None
                    }
                )
            }
        }
    } else if (pairp(eff) && al_truthy(xan_proper_list_p(eff))) {
        xan_valid_fn_eff_list_p(eff, ep_set)
    } else {
        None
    }
}

/// Compare two strings lexicographically by byte value for deterministic effect-set canonicalization.
pub fn xan_str_lt_loop(a: Val, b: Val, i: Val, na: Val, nb: Val) -> Val {
    if ((i >= na) && (i >= nb)) {
        None
    } else if (i >= na) {
        true
    } else if (i >= nb) {
        None
    } else if (al_at(a, i) < al_at(b, i)) {
        true
    } else if (al_at(a, i) > al_at(b, i)) {
        None
    } else {
        xan_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)
    }
}

/// Insert a lowercased effect name into a strictly sorted deduplicated list.
pub fn xan_insert_str_sorted(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        vec![s]
    } else if (s == head(xs)) {
        xs
    } else if al_truthy(xan_str_lt_loop(s, head(xs), 0, s.len(), head(xs).len())) {
        cons(s, xs)
    } else {
        cons(head(xs), xan_insert_str_sorted(s, tail(xs)))
    }
}

/// Fold a list of validated effect tokens into a sorted deduplicated list of lowercased effect names.
pub fn xan_norm_fn_eff_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xan_norm_fn_eff_list(tail(xs), xan_insert_str_sorted(string_downcase(head(xs).to_string()), acc))
    }
}

/// Normalize a validated (fn ...) effect annotation to nil (pure) or a canonical sorted effect-name list.
pub fn xan_norm_fn_eff(eff: Val) -> Val {
    if eff.is_none() {
        None
    } else if symbolp(eff) {
        let s = string_downcase(eff.to_string());
        if (s == "!pure") {
            None
        } else {
            vec![s]
        }
    } else if pairp(eff) {
        xan_norm_fn_eff_list(eff, None)
    } else {
        None
    }
}

/// Recognize the ':when' guard keyword inside match clauses.
pub fn xan_when_kw_p(x: Val) -> Val {
    (symbolp(x) && (string_downcase(x.to_string()) == ":when"))
}

/// Decompose a match clause into validity flag, pattern, optional :when guard, and body expressions.
pub fn xan_split_match_clause(cl: Val) -> Val {
    if ((!pairp(cl)) || (!al_truthy(xan_proper_list_p(cl)))) {
        vec![None, None, None, None, None]
    } else {
        let pat = head(cl);
        let rest = tail(cl);
        if (pairp(rest) && al_truthy(xan_when_kw_p(head(rest)))) {
            if (pairp(tail(rest)) && pairp(tail(tail(rest)))) {
                vec![true, pat, true, nth(1, rest), tail(tail(rest))]
            } else {
                vec![None, None, None, None, None]
            }
        } else if rest.is_none() {
            vec![None, None, None, None, None]
        } else {
            vec![true, pat, None, true, rest]
        }
    }
}

/// Recognize all Alien special forms and top-level keywords that cannot be redefined or used as bare values.
pub fn xan_special_head_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("quote") {
        true
    } else if __xar_case_k == sym("__xa_vec_lit") {
        true
    } else if __xar_case_k == sym("__xan_float") {
        true
    } else if __xar_case_k == sym("if") {
        true
    } else if __xar_case_k == sym("let") {
        true
    } else if __xar_case_k == sym("par-let") {
        true
    } else if __xar_case_k == sym("let*") {
        true
    } else if __xar_case_k == sym("mv-let") {
        true
    } else if __xar_case_k == sym("bind") {
        true
    } else if __xar_case_k == sym("values") {
        true
    } else if __xar_case_k == sym("progn") {
        true
    } else if __xar_case_k == sym("with-arena") {
        true
    } else if __xar_case_k == sym("and") {
        true
    } else if __xar_case_k == sym("or") {
        true
    } else if __xar_case_k == sym("cond") {
        true
    } else if __xar_case_k == sym("case") {
        true
    } else if __xar_case_k == sym("match") {
        true
    } else if __xar_case_k == sym("lambda") {
        true
    } else if __xar_case_k == sym("->>") {
        true
    } else if __xar_case_k == sym("def") {
        true
    } else if __xar_case_k == sym("defun") {
        true
    } else if __xar_case_k == sym("def-") {
        true
    } else if __xar_case_k == sym("defun-local") {
        true
    } else if __xar_case_k == sym("struct") {
        true
    } else if __xar_case_k == sym("defstruct") {
        true
    } else if __xar_case_k == sym("data") {
        true
    } else if __xar_case_k == sym("law") {
        true
    } else if __xar_case_k == sym("bidi-law") {
        true
    } else if __xar_case_k == sym("verify-theorem") {
        true
    } else if __xar_case_k == sym("module") {
        true
    } else if __xar_case_k == sym("import") {
        true
    } else if __xar_case_k == sym("export") {
        true
    } else if __xar_case_k == sym("requires") {
        true
    } else if __xar_case_k == sym("ensures") {
        true
    } else if __xar_case_k == sym("decreases") {
        true
    } else {
        None
    }
}

/// Recognize all top-level and module-level function definition heads.
pub fn xan_def_head_p(hd: Val) -> Val {
    (
        al_eq(hd, sym("def")) ||
        (al_eq(hd, sym("defun")) || (al_eq(hd, sym("def-")) || al_eq(hd, sym("defun-local"))))
    )
}

/// Recognize pure special forms permitted inside verified pure expressions.
pub fn xan_pure_special_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("quote") {
        true
    } else if __xar_case_k == sym("__xa_vec_lit") {
        true
    } else if __xar_case_k == sym("__xan_float") {
        true
    } else if __xar_case_k == sym("if") {
        true
    } else if __xar_case_k == sym("let") {
        true
    } else if __xar_case_k == sym("par-let") {
        true
    } else if __xar_case_k == sym("let*") {
        true
    } else if __xar_case_k == sym("mv-let") {
        true
    } else if __xar_case_k == sym("bind") {
        true
    } else if __xar_case_k == sym("values") {
        true
    } else if __xar_case_k == sym("progn") {
        true
    } else if __xar_case_k == sym("with-arena") {
        true
    } else if __xar_case_k == sym("and") {
        true
    } else if __xar_case_k == sym("or") {
        true
    } else if __xar_case_k == sym("cond") {
        true
    } else if __xar_case_k == sym("case") {
        true
    } else if __xar_case_k == sym("match") {
        true
    } else if __xar_case_k == sym("lambda") {
        true
    } else {
        None
    }
}

/// Identify effectful, mutating, concurrency, dynamic-dispatch, and unmodeled float-reduction ops forbidden in pure code.
pub fn xan_impure_op_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let raw = string_downcase(sym_2.to_string());
        let s = if ((raw.len() > 7) &&
                ((&raw[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
            (&raw[7..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        (
            (s == "defvar") ||
            (
                (s == "setq") ||
                (
                    (s == "while") ||
                    (
                        (s == "print") ||
                        (
                            (s == "print-err") ||
                            (
                                (s == "write-stdout") ||
                                (
                                    (s == "read-file") ||
                                    (
                                        (s == "write-file") ||
                                        (
                                            (s == "append-file") ||
                                            (
                                                (s == "bytes-write-file") ||
                                                (
                                                    (s == "bytes-patch-u32") ||
                                                    (
                                                        (s == "read-line") ||
                                                        (
                                                            (s == "mmap-file") ||
                                                            (
                                                                (s == "cli-args") ||
                                                                (
                                                                    (s == "spawn") ||
                                                                    (
                                                                        (s == "pmap") ||
                                                                        (
                                                                            (s == "pmap-vec") ||
                                                                            (
                                                                                (s == "pfold") ||
                                                                                (
                                                                                    (s == "par-run") ||
                                                                                    (
                                                                                        (s == "future") ||
                                                                                        (
                                                                                            (s == "force") ||
                                                                                            (
                                                                                                (s == "futurep") ||
                                                                                                (
                                                                                                    (s == "spawn-future") ||
                                                                                                    (
                                                                                                        (s == "await") ||
                                                                                                        (
                                                                                                            (s == "self") ||
                                                                                                            (
                                                                                                                (s == "send") ||
                                                                                                                (
                                                                                                                    (s == "recv") ||
                                                                                                                    (
                                                                                                                        (s == "recv-timeout") ||
                                                                                                                        (
                                                                                                                            (s == "monitor") ||
                                                                                                                            (
                                                                                                                                (s == "make-pid") ||
                                                                                                                                (
                                                                                                                                    (s == "xa-write-elf-raw") ||
                                                                                                                                    (
                                                                                                                                        (s == "xa-try") ||
                                                                                                                                        (
                                                                                                                                            (s == "error") ||
                                                                                                                                            (
                                                                                                                                                (s == "return-val") ||
                                                                                                                                                (
                                                                                                                                                    (s == "catch-return") ||
                                                                                                                                                    (
                                                                                                                                                        (s == "apply") ||
                                                                                                                                                        (
                                                                                                                                                            (s == "funcall") ||
                                                                                                                                                            (
                                                                                                                                                                (s == "sys-argv") ||
                                                                                                                                                                (
                                                                                                                                                                    (s == "sys-stat") ||
                                                                                                                                                                    (
                                                                                                                                                                        (s == "sys-lstat") ||
                                                                                                                                                                        (
                                                                                                                                                                            (s == "sys-readlink") ||
                                                                                                                                                                            (
                                                                                                                                                                                (s == "sys-getcwd") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (s == "sys-mkdir") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (s == "sys-rename") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (s == "sys-unlink") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (s == "sys-time-ns") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (s == "sys-readdir") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (s == "sys-exec") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (s == "proc-spawn") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (s == "proc-write") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (s == "proc-read-line") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (s == "proc-wait") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (s == "unix-listen") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (s == "unix-accept") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (s == "unix-connect") ||
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (s == "unix-read-line") ||
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (s == "unix-read-line-bounded") ||
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (s == "unix-write") ||
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (s == "unix-write-bounded") ||
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (s == "unix-close") ||
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (s == "node-listen") ||
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (s == "node-connect") ||
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (s == "xa-jit-call") ||
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        (s == "xa-jit-sandbox") ||
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            (s == "xa-jit-sandbox-stats") ||
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                (s == "xa-jit-sandbox-isolated") ||
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    (s == "f64-vec-make") ||
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        (s == "f64-vec-from-list") ||
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            (s == "f64-vec-len") ||
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (s == "f64-vec-ref") ||
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    (s == "f64-vec-set") ||
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        (s == "f64-vec-add") ||
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            (s == "f64-vec-mul") ||
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                (s == "f64-vec-scale") ||
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    (s == "f64-vec-axpy") ||
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        (s == "f64-vec-dot") ||
                                                                                                                                                                                                                                                                                                                        ((s == "f64-vec-sum") || ((s == "f32-vec-dot") || (s == "f32-vec-sum")))
                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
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

/// Allowlist of pure built-in functions permitted during the static purity audit.
pub fn xan_pure_builtin_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("+") {
        true
    } else if __xar_case_k == sym("-") {
        true
    } else if __xar_case_k == sym("*") {
        true
    } else if __xar_case_k == sym("/") {
        true
    } else if __xar_case_k == sym("mod") {
        true
    } else if __xar_case_k == sym("fx+") {
        true
    } else if __xar_case_k == sym("fx-") {
        true
    } else if __xar_case_k == sym("fx*") {
        true
    } else if __xar_case_k == sym("fx/") {
        true
    } else if __xar_case_k == sym("fxmod") {
        true
    } else if __xar_case_k == sym("fxand") {
        true
    } else if __xar_case_k == sym("fxor") {
        true
    } else if __xar_case_k == sym("fxxor") {
        true
    } else if __xar_case_k == sym("fxshl") {
        true
    } else if __xar_case_k == sym("fxshr") {
        true
    } else if __xar_case_k == sym("<") {
        true
    } else if __xar_case_k == sym(">") {
        true
    } else if __xar_case_k == sym("<=") {
        true
    } else if __xar_case_k == sym(">=") {
        true
    } else if __xar_case_k == sym("=") {
        true
    } else if __xar_case_k == sym("fx<") {
        true
    } else if __xar_case_k == sym("fx>") {
        true
    } else if __xar_case_k == sym("fx<=") {
        true
    } else if __xar_case_k == sym("fx>=") {
        true
    } else if __xar_case_k == sym("fx=") {
        true
    } else if __xar_case_k == sym("eq") {
        true
    } else if __xar_case_k == sym("equal") {
        true
    } else if __xar_case_k == sym("cons") {
        true
    } else if __xar_case_k == sym("car") {
        true
    } else if __xar_case_k == sym("cdr") {
        true
    } else if __xar_case_k == sym("cadr") {
        true
    } else if __xar_case_k == sym("cddr") {
        true
    } else if __xar_case_k == sym("caar") {
        true
    } else if __xar_case_k == sym("cdar") {
        true
    } else if __xar_case_k == sym("list") {
        true
    } else if __xar_case_k == sym("append") {
        true
    } else if __xar_case_k == sym("reverse") {
        true
    } else if __xar_case_k == sym("length") {
        true
    } else if __xar_case_k == sym("nth") {
        true
    } else if __xar_case_k == sym("assoc") {
        true
    } else if __xar_case_k == sym("member") {
        true
    } else if __xar_case_k == sym("null") {
        true
    } else if __xar_case_k == sym("not") {
        true
    } else if __xar_case_k == sym("pairp") {
        true
    } else if __xar_case_k == sym("numberp") {
        true
    } else if __xar_case_k == sym("symbolp") {
        true
    } else if __xar_case_k == sym("stringp") {
        true
    } else if __xar_case_k == sym("vecp") {
        true
    } else if __xar_case_k == sym("pvecp") {
        true
    } else if __xar_case_k == sym("mapp") {
        true
    } else if __xar_case_k == sym("i64-vecp") {
        true
    } else if __xar_case_k == sym("f64-vecp") {
        true
    } else if __xar_case_k == sym("f32-vecp") {
        true
    } else if __xar_case_k == sym("i32-vecp") {
        true
    } else if __xar_case_k == sym("u8-vecp") {
        true
    } else if __xar_case_k == sym("vec") {
        true
    } else if __xar_case_k == sym("vec-ref") {
        true
    } else if __xar_case_k == sym("vec-set") {
        true
    } else if __xar_case_k == sym("vec-len") {
        true
    } else if __xar_case_k == sym("vec-get-or") {
        true
    } else if __xar_case_k == sym("pvec-empty") {
        true
    } else if __xar_case_k == sym("pvec-len") {
        true
    } else if __xar_case_k == sym("pvec-ref") {
        true
    } else if __xar_case_k == sym("pvec-set") {
        true
    } else if __xar_case_k == sym("pvec-push") {
        true
    } else if __xar_case_k == sym("pvec-get-or") {
        true
    } else if __xar_case_k == sym("list-head-or") {
        true
    } else if __xar_case_k == sym("try-parse-lisp") {
        true
    } else if __xar_case_k == sym("i64-vec-make") {
        true
    } else if __xar_case_k == sym("i64-vec-from-list") {
        true
    } else if __xar_case_k == sym("i64-vec-len") {
        true
    } else if __xar_case_k == sym("i64-vec-ref") {
        true
    } else if __xar_case_k == sym("i64-vec-set") {
        true
    } else if __xar_case_k == sym("i64-vec-sum") {
        true
    } else if __xar_case_k == sym("f32-vec-make") {
        true
    } else if __xar_case_k == sym("f32-vec-from-list") {
        true
    } else if __xar_case_k == sym("f32-vec-len") {
        true
    } else if __xar_case_k == sym("f32-vec-ref") {
        true
    } else if __xar_case_k == sym("f32-vec-set") {
        true
    } else if __xar_case_k == sym("f32-vec-add") {
        true
    } else if __xar_case_k == sym("f32-vec-scale") {
        true
    } else if __xar_case_k == sym("i32-vec-make") {
        true
    } else if __xar_case_k == sym("i32-vec-from-list") {
        true
    } else if __xar_case_k == sym("i32-vec-len") {
        true
    } else if __xar_case_k == sym("i32-vec-ref") {
        true
    } else if __xar_case_k == sym("i32-vec-set") {
        true
    } else if __xar_case_k == sym("i32-vec-add") {
        true
    } else if __xar_case_k == sym("i32-vec-dot") {
        true
    } else if __xar_case_k == sym("i32-vec-sum") {
        true
    } else if __xar_case_k == sym("u8-vec-make") {
        true
    } else if __xar_case_k == sym("u8-vec-from-list") {
        true
    } else if __xar_case_k == sym("u8-vec-len") {
        true
    } else if __xar_case_k == sym("u8-vec-ref") {
        true
    } else if __xar_case_k == sym("u8-vec-set") {
        true
    } else if __xar_case_k == sym("u8-vec-find") {
        true
    } else if __xar_case_k == sym("u8-vec-sum") {
        true
    } else if __xar_case_k == sym("make-map") {
        true
    } else if __xar_case_k == sym("map") {
        true
    } else if __xar_case_k == sym("map-get") {
        true
    } else if __xar_case_k == sym("map-get-or") {
        true
    } else if __xar_case_k == sym("map-put") {
        true
    } else if __xar_case_k == sym("map-has") {
        true
    } else if __xar_case_k == sym("map-del") {
        true
    } else if __xar_case_k == sym("map-len") {
        true
    } else if __xar_case_k == sym("get") {
        true
    } else if __xar_case_k == sym("get-or") {
        true
    } else if __xar_case_k == sym("put") {
        true
    } else if __xar_case_k == sym("has") {
        true
    } else if __xar_case_k == sym("del") {
        true
    } else if __xar_case_k == sym("string-length") {
        true
    } else if __xar_case_k == sym("string-append") {
        true
    } else if __xar_case_k == sym("cat") {
        true
    } else if __xar_case_k == sym("substring") {
        true
    } else if __xar_case_k == sym("sub") {
        true
    } else if __xar_case_k == sym("char-code-at") {
        true
    } else if __xar_case_k == sym("byte") {
        true
    } else if __xar_case_k == sym("symbol-to-string") {
        true
    } else if __xar_case_k == sym("string-to-symbol") {
        true
    } else if __xar_case_k == sym("sym") {
        true
    } else if __xar_case_k == sym("number-to-string") {
        true
    } else if __xar_case_k == sym("str") {
        true
    } else if __xar_case_k == sym("string-to-number") {
        true
    } else if __xar_case_k == sym("int") {
        true
    } else if __xar_case_k == sym("f64") {
        true
    } else if __xar_case_k == sym("len") {
        true
    } else if __xar_case_k == sym("at") {
        true
    } else {
        None
    }
}

/// Return true if a symbol is any reserved special form, pure builtin, or impure builtin.
pub fn xan_reserved_op_p(sym_2: Val) -> Val {
    al_or(xan_special_head_p(sym_2), || al_or(xan_pure_builtin_p(sym_2), || xan_impure_op_p(sym_2)))
}

/// Module name validation & flattening
/// Validate the leading ASCII letter or underscore of a module-name path segment.
pub fn xan_mod_seg_start_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Validate subsequent characters (letter, digit, underscore, hyphen) in a module-name segment.
pub fn xan_mod_seg_char_p(c: Val) -> Val {
    al_or(xan_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Validate dot-separated module name segments (up to 8 segments, no empty segments).
pub fn xan_mod_valid_name_loop(s: Val, i: Val, n: Val, seg_len: Val, seg_cnt: Val) -> Val {
    if (i >= n) {
        ((seg_len > 0) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((seg_len == 0) || (seg_cnt >= 8)) {
                None
            } else {
                xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
            }
        } else if (seg_len == 0) {
            if al_truthy(xan_mod_seg_start_p(c)) {
                xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(xan_mod_seg_char_p(c)) {
            xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        } else {
            None
        }
    }
}

/// Validate module name syntax (1..64 chars, valid dot-separated segments, no path traversal).
pub fn xan_mod_valid_name_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            (if (s.len() <= 64) { xan_mod_valid_name_loop(s, 0, s.len(), 0, 1) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Find the index of the final '/' byte in a symbol/module string, or -1 if none.
pub fn xan_last_slash_loop(s: Val, i: Val, last: Val) -> Val {
    if (i >= s.len()) {
        last
    } else {
        xan_last_slash_loop(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Return true if a string contains a '/' qualified-reference separator.
pub fn xan_has_slash_p(s: Val) -> Val {
    (xan_last_slash_loop(s, 0, -1) >= 0)
}

/// Construct the flattened module-qualified symbol <module>__<name>.
pub fn xan_mod_qual_sym(mname: Val, name: Val) -> Val {
    string_to_symbol(concat(mname, "__", name))
}

/// Fast-path check for whether a program contains any top-level module or import forms.
pub fn xan_mod_has_forms_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (al_eq(head(f), sym("module")) || al_eq(head(f), sym("import")))) {
            true
        } else {
            xan_mod_has_forms_p(tail(forms))
        }
    }
}

/// Parse a plain or parameterized struct/data/type header into (name . type-params).
pub fn xan_parse_type_header(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true)))) {
        cons(hdr, None)
    } else if (pairp(hdr) &&
        al_truthy(xan_proper_list_p(hdr)) &&
        (xan_proper_list_len(hdr) >= 2) &&
        symbolp(head(hdr)) &&
        (!head(hdr).is_none()) &&
        (!(al_eq(head(hdr), true))) &&
        al_truthy(xan_all_symbols_p(tail(hdr)))) {
        hdr
    } else {
        None
    }
}

/// Parse a plain or polymorphic def/defun/def- header into (name . type-params).
pub fn xan_parse_def_header(hdr: Val) -> Val {
    xan_parse_type_header(hdr)
}

/// Tail-recursively validate generic/function type parameters against builtins, sigils, slashes, and duplicates.
pub fn xan_validate_tparams_loop(tps: Val, seen: Val, ctx: Val) -> Val {
    if tps.is_none() {
        cons(true, None)
    } else {
        let tp = head(tps);
        if ((!symbolp(tp)) || tp.is_none() || al_eq(tp, true)) {
            cons(None, concat("Invalid type parameter in ", ctx, ": ", tp.to_string()))
        } else {
            let raw = tp.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) ||
                (al_at(raw, 0) == 33) ||
                al_truthy(xan_has_slash_p(raw)) ||
                al_truthy(xan_builtin_type_name_p(low))) {
                cons(None, concat("Invalid type parameter '", raw, "' in ", ctx))
            } else if seen.contains_key(low) {
                cons(None, concat("Duplicate type parameter '", low, "' in ", ctx))
            } else {
                xan_validate_tparams_loop(tail(tps), map_put(seen, low, true), ctx)
            }
        }
    }
}

/// Validate a list of type parameter symbols for struct, data, or type alias declarations (rejecting !e).
pub fn xan_validate_tparams(tps: Val, ctx: Val) -> Val {
    xan_validate_tparams_loop(tps, HashMap::new(), ctx)
}

/// Tail-recursively split and validate polymorphic function header params into value type params and !e effect params.
pub fn xan_split_def_params_loop(ps: Val, seen_tp: Val, seen_ep: Val, tps: Val, eps: Val, ctx: Val) -> Val {
    if ps.is_none() {
        cons(true, cons(reverse(tps), reverse(eps)))
    } else {
        let p = head(ps);
        if ((!symbolp(p)) || p.is_none() || al_eq(p, true)) {
            cons(None, concat("Invalid parameter in ", ctx, ": ", p.to_string()))
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() > 0) && (al_at(raw, 0) == 33)) {
                if (!al_truthy(xan_eff_var_p(p))) {
                    cons(None, concat("Invalid effect parameter '", raw, "' in ", ctx))
                } else if seen_ep.contains_key(low) {
                    cons(None, concat("Duplicate effect parameter '", low, "' in ", ctx))
                } else {
                    xan_split_def_params_loop(tail(ps), seen_tp, map_put(seen_ep, low, true), tps, cons(p, eps), ctx)
                }
            } else if ((raw.len() == 0) || al_truthy(xan_has_slash_p(raw)) || al_truthy(xan_builtin_type_name_p(low))) {
                cons(None, concat("Invalid type parameter '", raw, "' in ", ctx))
            } else if seen_tp.contains_key(low) {
                cons(None, concat("Duplicate type parameter '", low, "' in ", ctx))
            } else {
                xan_split_def_params_loop(tail(ps), map_put(seen_tp, low, true), seen_ep, cons(p, tps), eps, ctx)
            }
        }
    }
}

/// Split and validate def/def-/defun/defun-local header parameters into (tparams . eparams).
pub fn xan_split_def_params(ps: Val, ctx: Val) -> Val {
    xan_split_def_params_loop(ps, HashMap::new(), HashMap::new(), None, None, ctx)
}

/// Parse mixed bare symbol and typed (sym T) binder items for bind/mv-let, rejecting duplicates and malformed entries.
pub fn xan_parse_bind_specs_loop(specs: Val, seen: Val, names: Val, has_t: Val, acc: Val, ctx: Val) -> Val {
    if specs.is_none() {
        cons(true, vec![reverse(names), reverse(acc), has_t])
    } else {
        let s = head(specs);
        if (symbolp(s) && (!s.is_none()) && (!(al_eq(s, true)))) {
            if seen.contains_key(s) {
                cons(None, concat("Duplicate binder '", s.to_string(), "' in ", ctx))
            } else {
                xan_parse_bind_specs_loop(tail(specs), map_put(seen, s, true), cons(s, names), has_t, cons(vec![s, None, None], acc), ctx)
            }
        } else if (pairp(s) &&
            al_truthy(xan_proper_list_p(s)) &&
            (xan_proper_list_len(s) == 2) &&
            symbolp(head(s)) &&
            (!head(s).is_none()) &&
            (!(al_eq(head(s), true)))) {
            let nm = head(s);
            let ty = head(tail(s));
            if seen.contains_key(nm) {
                cons(None, concat("Duplicate binder '", nm.to_string(), "' in ", ctx))
            } else {
                xan_parse_bind_specs_loop(tail(specs), map_put(seen, nm, true), cons(nm, names), true, cons(vec![nm, true, ty], acc), ctx)
            }
        } else {
            cons(None, concat("Malformed binder in ", ctx, ": ", s.to_string()))
        }
    }
}

/// Parse a non-empty bind/mv-let binder list into (vec names parsed-specs has-typed).
pub fn xan_parse_bind_specs(specs: Val, ctx: Val) -> Val {
    if ((!al_truthy(xan_proper_list_p(specs))) || specs.is_none()) {
        cons(None, concat("Malformed binder list in ", ctx))
    } else {
        xan_parse_bind_specs_loop(specs, HashMap::new(), None, None, None, ctx)
    }
}

/// Parse mixed bare symbol and typed (sym T) lambda parameters into (vec pnames pspecs has-typed).
pub fn xan_parse_lambda_params_loop(ps: Val, seen: Val, names: Val, has_t: Val, acc: Val, ctx: Val) -> Val {
    if ps.is_none() {
        cons(true, vec![reverse(names), reverse(acc), has_t])
    } else {
        let p = head(ps);
        if (symbolp(p) && (!p.is_none()) && (!(al_eq(p, true)))) {
            if seen.contains_key(p) {
                cons(None, concat("Duplicate lambda parameter '", p.to_string(), "' in ", ctx))
            } else {
                xan_parse_lambda_params_loop(tail(ps), map_put(seen, p, true), cons(p, names), has_t, cons(vec![p, None, None], acc), ctx)
            }
        } else if (pairp(p) &&
            al_truthy(xan_proper_list_p(p)) &&
            (xan_proper_list_len(p) == 2) &&
            symbolp(head(p)) &&
            (!head(p).is_none()) &&
            (!(al_eq(head(p), true)))) {
            let nm = head(p);
            let ty = head(tail(p));
            if seen.contains_key(nm) {
                cons(None, concat("Duplicate lambda parameter '", nm.to_string(), "' in ", ctx))
            } else {
                xan_parse_lambda_params_loop(tail(ps), map_put(seen, nm, true), cons(nm, names), true, cons(vec![nm, true, ty], acc), ctx)
            }
        } else {
            cons(None, concat("Malformed lambda parameter in ", ctx, ": ", p.to_string()))
        }
    }
}

/// Parse (lambda params [-> RetType] body...) into (vec pnames pspecs has-typed has-ret ret-ty body).
pub fn xan_split_lambda(expr: Val, ctx: Val) -> Val {
    if ((!pairp(expr)) ||
        (!al_truthy(xan_proper_list_p(expr))) ||
        (xan_proper_list_len(expr) < 3) ||
        (!al_truthy(xan_proper_list_p(head(tail(expr)))))) {
        cons(None, concat("Malformed lambda in ", ctx))
    } else {
        xan_let_ok((pv(xan_parse_lambda_params_loop(head(tail(expr)), HashMap::new(), None, None, None, ctx)))(), {
            let rest = tail(tail(expr));
            if (pairp(rest) && al_truthy(xan_arrow_sym_p(head(rest)))) {
                if ((!pairp(tail(rest))) || (!pairp(tail(tail(rest))))) {
                    cons(None, concat("Malformed lambda return annotation or empty body in ", ctx))
                } else {
                    cons(true, vec![al_at(pv, 0), al_at(pv, 1), al_at(pv, 2), true, head(tail(rest)), tail(tail(rest))])
                }
            } else if rest.is_none() {
                cons(None, concat("Empty lambda body in ", ctx))
            } else {
                cons(true, vec![al_at(pv, 0), al_at(pv, 1), al_at(pv, 2), None, None, rest])
            }
        })
    }
}

/// Non-failing extractor collecting bound symbol names from mixed bare and typed (sym T) binder lists.
pub fn xan_extract_binder_names(specs: Val, acc: Val) -> Val {
    if (!pairp(specs)) {
        reverse(acc)
    } else if symbolp(head(specs)) {
        xan_extract_binder_names(tail(specs), cons(head(specs), acc))
    } else if (pairp(head(specs)) && symbolp(head(head(specs)))) {
        xan_extract_binder_names(tail(specs), cons(head(head(specs)), acc))
    } else {
        xan_extract_binder_names(tail(specs), acc)
    }
}

/// Register module-local struct field accessors and updaters while forbidding builtin shadowing.
pub fn xan_mod_add_struct_names(nstr: Val, fields: Val, defmap: Val) -> Val {
    if fields.is_none() {
        cons(true, defmap)
    } else {
        let f0 = head(fields);
        let fsym = (if pairp(f0) { head(f0) } else { f0 });
        if ((!symbolp(fsym)) ||
            fsym.is_none() ||
            al_eq(fsym, true) ||
            al_truthy(xan_has_slash_p(fsym.to_string()))) {
            xan_err_cat("Module error: invalid struct field in ", nstr)
        } else {
            let fnm = string_downcase(fsym.to_string());
            let get_nm = concat(nstr, "-", fnm);
            let with_nm = concat(nstr, "-with-", fnm);
            if (al_truthy(xan_reserved_op_p(string_to_symbol(get_nm))) ||
                al_truthy(xan_reserved_op_p(string_to_symbol(with_nm)))) {
                xan_err_cat("Module error: struct accessor/updater shadows builtin in ", nstr)
            } else {
                let d1 = map_put(defmap, get_nm, true);
                let d2 = map_put(d1, with_nm, true);
                xan_mod_add_struct_names(nstr, tail(fields), d2)
            }
        }
    }
}

/// Register module-local ADT variant field accessors while forbidding builtin shadowing.
pub fn xan_mod_add_data_var_fields(vn: Val, fspecs: Val, defmap: Val) -> Val {
    if fspecs.is_none() {
        cons(true, defmap)
    } else {
        let f0 = head(fspecs);
        let fsym = (if pairp(f0) { head(f0) } else { f0 });
        if ((!symbolp(fsym)) ||
            fsym.is_none() ||
            al_eq(fsym, true) ||
            al_truthy(xan_has_slash_p(fsym.to_string()))) {
            xan_err_cat("Module error: invalid field in variant ", vn)
        } else {
            let acc_nm = concat(vn, "-", string_downcase(fsym.to_string()));
            if al_truthy(xan_reserved_op_p(string_to_symbol(acc_nm))) {
                cons(None, concat("Module error: variant accessor '", acc_nm, "' shadows builtin"))
            } else {
                xan_mod_add_data_var_fields(vn, tail(fspecs), map_put(defmap, acc_nm, true))
            }
        }
    }
}

/// Register module-local ADT variant constructors, predicates, and nullary/ctor tags.
pub fn xan_mod_add_data_vars(tname: Val, vars: Val, defmap: Val, adtset: Val) -> Val {
    if vars.is_none() {
        cons(true, cons(defmap, adtset))
    } else {
        let v = head(vars);
        let vsym = (if symbolp(v) { v } else { (if pairp(v) { head(v) } else { None }) });
        if ((!symbolp(vsym)) ||
            vsym.is_none() ||
            al_eq(vsym, true) ||
            al_truthy(xan_has_slash_p(vsym.to_string()))) {
            xan_err_cat("Module error: invalid variant in ", tname)
        } else {
            let vn = string_downcase(vsym.to_string());
            let fspecs = (if symbolp(v) { None } else { (if al_truthy(xan_proper_list_p(tail(v))) { tail(v) } else { None }) });
            if (al_truthy(xan_reserved_op_p(vsym)) ||
                al_truthy(xan_reserved_op_p(string_to_symbol(concat(vn, "-p"))))) {
                cons(None, concat("Module error: variant '", vn, "' shadows builtin/special op"))
            } else {
                let d1 = map_put(map_put(defmap, concat(vn, "-p"), true), vn, true);
                xan_let_ok((fr(xan_mod_add_data_var_fields(vn, fspecs, d1)))(), {
                    let a1 = map_put(adtset, vn, (if fspecs.is_none() { sym("nullary") } else { sym("ctor") }));
                    xan_mod_add_data_vars(tname, tail(vars), fr, a1)
                })
            }
        }
    }
}

/// Collect and validate symbol names from an (export ...) declaration, rejecting duplicates.
pub fn xan_mod_collect_exps(syms: Val, mname: Val, exps: Val, seen: Val) -> Val {
    if syms.is_none() {
        cons(true, cons(exps, seen))
    } else {
        let s = head(syms);
        if ((!symbolp(s)) || s.is_none() || al_eq(s, true) || al_truthy(xan_has_slash_p(s.to_string()))) {
            xan_err_cat("Module error: invalid export in module ", mname)
        } else {
            let nm = string_downcase(s.to_string());
            if seen.contains_key(nm) {
                cons(None, concat("Module error: duplicate export '", nm, "' in module ", mname))
            } else {
                xan_mod_collect_exps(tail(syms), mname, cons(nm, exps), map_put(seen, nm, true))
            }
        }
    }
}

/// Scan module body -> (cons t (vec exps defmap typmap adtset imps))
pub fn xan_mod_scan_body(body: Val, mname: Val, exps: Val, expseen: Val, defmap: Val, typmap: Val, adtset: Val, imps: Val) -> Val {
    if body.is_none() {
        cons(true, vec![reverse(exps), defmap, typmap, adtset, reverse(imps)])
    } else {
        let f = head(body);
        if ((!pairp(f)) || (!al_truthy(xan_proper_list_p(f))) || (!symbolp(head(f)))) {
            xan_err_cat("Module error: malformed form inside module ", mname)
        } else {
            let hd = head(f);
            if al_eq(hd, sym("module")) {
                cons(None, "Module error: nested modules are not allowed")
            } else if al_eq(hd, sym("import")) {
                if (tail(f).is_none() ||
                    (!symbolp(head(tail(f)))) ||
                    (!al_truthy(xan_mod_valid_name_p(string_downcase(head(tail(f)).to_string()))))) {
                    xan_err_cat("Module error: invalid import inside module ", mname)
                } else {
                    xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, typmap, adtset, cons(f, imps))
                }
            } else if al_eq(hd, sym("export")) {
                xan_let_ok((er(xan_mod_collect_exps(tail(f), mname, exps, expseen)))(), xan_mod_scan_body(tail(body), mname, head(er), tail(er), defmap, typmap, adtset, imps))
            } else if al_truthy(xan_def_head_p(hd)) {
                let hdr = (if pairp(tail(f)) { xan_parse_def_header(head(tail(f))) } else { None });
                if ((xan_proper_list_len(f) < 4) ||
                    hdr.is_none() ||
                    al_truthy(xan_has_slash_p(head(hdr).to_string())) ||
                    (!(al_truthy(xan_proper_list_p(nth(2, f)))))) {
                    xan_err_cat("Module error: invalid def in module ", mname)
                } else if al_truthy(xan_reserved_op_p(head(hdr))) {
                    cons(
                        None,
                        concat("Module error: cannot redefine builtin/special op '", head(hdr).to_string(), "' in module ", mname)
                    )
                } else {
                    xan_let_ok((_tchk(xan_split_def_params(tail(hdr), concat("def ", head(hdr).to_string(), " in module ", mname))))(), xan_mod_scan_body(tail(body), mname, exps, expseen, map_put(defmap, string_downcase(head(hdr).to_string()), true), typmap, adtset, imps))
                }
            } else if al_eq(hd, sym("type")) {
                let hdr = (if (xan_proper_list_len(f) == 3) { xan_parse_type_header(head(tail(f))) } else { None });
                if (hdr.is_none() ||
                    al_truthy(xan_has_slash_p(head(hdr).to_string())) ||
                    al_truthy(xan_sym_bang_p(head(hdr)))) {
                    xan_err_cat("Module error: invalid type alias in module ", mname)
                } else {
                    let tn = string_downcase(head(hdr).to_string());
                    if (al_truthy(xan_reserved_op_p(head(hdr))) || al_truthy(xan_builtin_type_name_p(tn))) {
                        cons(
                            None,
                            concat("Module error: type alias '", tn, "' shadows reserved/builtin name in module ", mname)
                        )
                    } else {
                        xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), concat("type ", tn, " in module ", mname))))(), xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, map_put(typmap, tn, true), adtset, imps))
                    }
                }
            } else if (al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct"))) {
                let hdr = (if pairp(tail(f)) { xan_parse_type_header(head(tail(f))) } else { None });
                if (hdr.is_none() || al_truthy(xan_has_slash_p(head(hdr).to_string()))) {
                    xan_err_cat("Module error: invalid struct in module ", mname)
                } else {
                    let tn = string_downcase(head(hdr).to_string());
                    if (al_truthy(xan_reserved_op_p(head(hdr))) ||
                        al_truthy(xan_reserved_op_p(string_to_symbol(concat("make-", tn)))) ||
                        al_truthy(xan_reserved_op_p(string_to_symbol(concat(tn, "-p"))))) {
                        cons(None, concat("Module error: struct '", tn, "' shadows builtin/special op in module ", mname))
                    } else {
                        xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), concat("struct ", tn, " in module ", mname))))(), {
                            let d0 = map_put(map_put(map_put(defmap, concat("make-", tn), true), concat(tn, "-p"), true), tn, true);
                            xan_let_ok((sr(xan_mod_add_struct_names(tn, tail(tail(f)), d0)))(), xan_mod_scan_body(tail(body), mname, exps, expseen, sr, map_put(typmap, tn, true), adtset, imps))
                        })
                    }
                }
            } else if al_eq(hd, sym("data")) {
                let hdr = (if pairp(tail(f)) { xan_parse_type_header(head(tail(f))) } else { None });
                if (hdr.is_none() || al_truthy(xan_has_slash_p(head(hdr).to_string()))) {
                    xan_err_cat("Module error: invalid data in module ", mname)
                } else {
                    let tn = string_downcase(head(hdr).to_string());
                    if (al_truthy(xan_reserved_op_p(head(hdr))) ||
                        al_truthy(xan_reserved_op_p(string_to_symbol(concat(tn, "-p"))))) {
                        cons(None, concat("Module error: data '", tn, "' shadows builtin/special op in module ", mname))
                    } else {
                        xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), concat("data ", tn, " in module ", mname))))(vr(xan_mod_add_data_vars(tn, tail(tail(f)), map_put(defmap, concat(tn, "-p"), true), adtset))), xan_mod_scan_body(tail(body), mname, exps, expseen, head(vr), map_put(typmap, tn, true), tail(vr), imps))
                    }
                }
            } else if (al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) {
                xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, typmap, adtset, imps)
            } else {
                cons(None, concat("Module error: unsupported form (", hd.to_string(), ") inside module ", mname))
            }
        }
    }
}

/// Verify that every symbol listed in a module's export set is actually defined in that module.
pub fn xan_mod_verify_exports(exps: Val, defmap: Val, typmap: Val, mname: Val) -> Val {
    if exps.is_none() {
        cons(true, None)
    } else {
        let nm = head(exps);
        if (defmap.contains_key(nm) || typmap.contains_key(nm)) {
            xan_mod_verify_exports(tail(exps), defmap, typmap, mname)
        } else {
            cons(None, concat("Module error: exported name '", nm, "' not defined in module ", mname))
        }
    }
}

/// Parse :as alias and :only symbol-list options on an (import ...) form.
pub fn xan_mod_parse_import_opts(opts: Val, alias: Val, onlys: Val, has_only: Val) -> Val {
    if opts.is_none() {
        cons(true, vec![alias, onlys, has_only])
    } else {
        let kw = head(opts);
        if (symbolp(kw) &&
            (string_downcase(kw.to_string()) == ":as") &&
            pairp(tail(opts)) &&
            symbolp(head(tail(opts))) &&
            (!al_truthy(xan_has_slash_p(head(tail(opts)).to_string())))) {
            xan_mod_parse_import_opts(tail(tail(opts)), string_downcase(head(tail(opts)).to_string()), onlys, has_only)
        } else if (symbolp(kw) &&
            (string_downcase(kw.to_string()) == ":only") &&
            pairp(tail(opts)) &&
            al_truthy(xan_proper_list_p(head(tail(opts)))) &&
            al_truthy(xan_all_symbols_p(head(tail(opts))))) {
            xan_mod_parse_import_opts(tail(tail(opts)), alias, head(tail(opts)), true)
        } else {
            cons(None, "Module error: invalid import option")
        }
    }
}

/// Convert a list of symbols or strings into a lowercased string membership map.
pub fn xan_mod_list_to_str_set<A>(syms: Vec<A>, m: XanStrSet) -> XanStrSet {
    if syms.is_none() {
        m
    } else {
        xan_mod_list_to_str_set(tail(syms), map_put(m, string_downcase(head(syms).to_string()), true))
    }
}

/// Verify that every symbol requested in an import's :only list is exported by the target module.
pub fn xan_mod_check_only_exported(onlys: XanSymList, exp_set: XanStrSet, target: String) -> XanResPair {
    if onlys.is_none() {
        cons(true, None)
    } else {
        let nm = string_downcase(head(onlys).to_string());
        if exp_set.contains_key(nm) {
            xan_mod_check_only_exported(tail(onlys), exp_set, target)
        } else {
            cons(None, concat("Module error: '", nm, "' is not exported by module ", target))
        }
    }
}

/// Check whether an imported symbol's (module . name) origin is a nullary ADT constructor.
pub fn xan_mod_is_nullary_orig_p(orig: Val, mods: Val) -> Val {
    (
        pairp(orig) &&
        (
            mods.contains_key(head(orig)) &&
            al_eq((al_at(mods.get(head(orig)), 3)).get(tail(orig)), sym("nullary"))
        )
    )
}

/// Merge a module's unqualified exports into an import environment, tracking ambiguities and nullary ADT origins.
pub fn xan_mod_add_unqual_exps(exps: Val, target: Val, only_set: Val, has_only: Val, mods: Val, umap: Val, amb: Val, uorig: Val) -> Val {
    if exps.is_none() {
        vec![umap, amb, uorig]
    } else {
        let nm = head(exps);
        if (al_truthy(has_only) && (!only_set.contains_key(nm))) {
            xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, umap, amb, uorig)
        } else {
            let q = xan_mod_qual_sym(target, nm);
            if (umap.contains_key(nm) && (!(al_eq(umap.get(nm), q)))) {
                let old_o = al_map_get_or(uorig, nm, None);
                let any_null = if al_eq(old_o, sym("amb-null")) {
                    true
                } else {
                    al_or(
                        xan_mod_is_nullary_orig_p(old_o, mods),
                        || xan_mod_is_nullary_orig_p(cons(target, nm), mods)
                    )
                };
                let uorig1 = (if al_truthy(any_null) { map_put(uorig, nm, sym("amb-null")) } else { map_del(uorig, nm) });
                xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, umap, map_put(amb, nm, true), uorig1)
            } else {
                xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, map_put(umap, nm, q), amb, map_put(uorig, nm, cons(target, nm)))
            }
        }
    }
}

/// Build import resolution tables: (vec unqual-map ambig-map alias-map imported-set unqual-origin)
pub fn xan_mod_build_impenv(imps: Val, cur_mod: Val, mods: Val, umap: Val, amb: Val, amap: Val, iset: Val, uorig: Val) -> Val {
    if imps.is_none() {
        cons(true, vec![umap, amb, amap, iset, uorig])
    } else {
        let f = head(imps);
        let target = string_downcase(head(tail(f)).to_string());
        if ((!cur_mod.is_none()) && (target == cur_mod)) {
            cons(None, concat("Module error: circular import ", cur_mod, " -> ", cur_mod))
        } else if (!mods.contains_key(target)) {
            cons(None, concat("Module error: unknown imported module '", target, "'"))
        } else {
            xan_let_ok((ov(xan_mod_parse_import_opts(tail(tail(f)), None, None, None)))(), {
                let alias = al_at(ov, 0);
                let onlys = al_at(ov, 1);
                let has_only = al_at(ov, 2);
                let minfo = mods.get(target);
                let exps = al_at(minfo, 0);
                let expset = al_at(minfo, 5);
                xan_let_ok((cr(
                    if al_truthy(has_only) {
                        xan_mod_check_only_exported(onlys, expset, target)
                    } else {
                        cons(true, None)
                    }
                ))(), {
                    let only_set = if al_truthy(has_only) {
                        xan_mod_list_to_str_set(onlys, HashMap::new())
                    } else {
                        HashMap::new()
                    };
                    let amap1 = (if (!alias.is_none()) { map_put(amap, alias, target) } else { amap });
                    let iset1 = map_put(iset, target, true);
                    if (!alias.is_none()) {
                        xan_mod_build_impenv(tail(imps), cur_mod, mods, umap, amb, amap1, iset1, uorig)
                    } else {
                        let ur = xan_mod_add_unqual_exps(exps, target, only_set, has_only, mods, umap, amb, uorig);
                        xan_mod_build_impenv(tail(imps), cur_mod, mods, al_at(ur, 0), al_at(ur, 1), amap1, iset1, al_at(ur, 2))
                    }
                })
            })
        }
    }
}

/// DFS cycle detection across modules
pub fn xan_mod_cycle_dfs(mname: Val, mods: Val, visiting: Val, visited: Val) -> Val {
    if visiting.contains_key(mname) {
        xan_err_cat("Module error: circular import involving ", mname)
    } else if visited.contains_key(mname) {
        cons(true, visited)
    } else {
        let minfo = mods.get(mname);
        let imps = al_at(minfo, 4);
        let vis1 = map_put(visiting, mname, true);
        xan_mod_cycle_imps(imps, mods, vis1, visited, mname)
    }
}

/// Traverse a module's import edges during DFS import-cycle detection.
pub fn xan_mod_cycle_imps(imps: Val, mods: Val, visiting: Val, visited: Val, cur: Val) -> Val {
    if imps.is_none() {
        cons(true, map_put(visited, cur, true))
    } else {
        let target = string_downcase(head(tail(head(imps))).to_string());
        if (!mods.contains_key(target)) {
            xan_err_cat("Module error: unknown module ", target)
        } else {
            xan_let_ok((r(xan_mod_cycle_dfs(target, mods, visiting, visited)))(), xan_mod_cycle_imps(tail(imps), mods, visiting, r, cur))
        }
    }
}

/// Rewrite identifier in module/top-level scope
pub fn xan_mod_rewrite_sym(sym_2: Val, cur_mod: Val, local_defs: Val, local_typs: Val, impenv: Val, mods: Val, bnd: Val) -> Val {
    if ((!symbolp(sym_2)) || sym_2.is_none() || al_eq(sym_2, true) || bnd.contains_key(sym_2)) {
        cons(true, sym_2)
    } else {
        let s = string_downcase(sym_2.to_string());
        let sl = xan_last_slash_loop(s, 0, -1);
        if (sl >= 0) {
            let pfx = (&s[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let nm = (&s[al_wrap((sl + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let amap = al_at(impenv, 2);
            let iset = al_at(impenv, 3);
            let target = (if amap.contains_key(pfx) { amap.get(pfx) } else { (if iset.contains_key(pfx) { pfx } else { None }) });
            if target.is_none() {
                cons(None, concat("Module error: unimported qualified reference '", s, "'"))
            } else {
                let minfo = mods.get(target);
                let expset = al_at(minfo, 5);
                if expset.contains_key(nm) {
                    cons(true, xan_mod_qual_sym(target, nm))
                } else {
                    cons(None, concat("Module error: '", nm, "' is not exported by module ", target))
                }
            }
        } else if ((!cur_mod.is_none()) && (local_defs.contains_key(s) || local_typs.contains_key(s))) {
            cons(true, xan_mod_qual_sym(cur_mod, s))
        } else if (cur_mod.is_none() && (local_defs.contains_key(s) || local_typs.contains_key(s))) {
            cons(true, sym_2)
        } else if (al_at(impenv, 1)).contains_key(s) {
            cons(None, concat("Module error: ambiguous unqualified import '", s, "'"))
        } else if (al_at(impenv, 0)).contains_key(s) {
            cons(true, (al_at(impenv, 0)).get(s))
        } else {
            cons(true, sym_2)
        }
    }
}

/// Qualify user-defined type references inside a type expression during module flattening.
pub fn xan_mod_rw_type(ty: Val, cur_mod: Val, local_typs: Val, impenv: Val, mods: Val, tparams: Val) -> Val {
    if symbolp(ty) {
        if (tparams.contains_key(ty) ||
            al_truthy(xan_known_prim_type_p(ty)) ||
            al_truthy({
                let s = string_downcase(ty.to_string());
                (
                    (s == "fn") ||
                    (
                        (s == "function") ||
                        ((s == "values") || ((s == "struct") || ((s == "?") || ((s == "tuple") || (s == "future")))))
                    )
                )
            })) {
            cons(true, ty)
        } else {
            xan_mod_rewrite_sym(ty, cur_mod, HashMap::new(), local_typs, impenv, mods, tparams)
        }
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty))) {
        if (symbolp(head(ty)) &&
            (string_downcase(head(ty).to_string()) == "fn") &&
            ((xan_proper_list_len(ty) == 3) || (xan_proper_list_len(ty) == 4)) &&
            al_truthy(xan_proper_list_p(head(tail(ty))))) {
            xan_let_ok((pr(xan_mod_rw_type_list(head(tail(ty)), cur_mod, local_typs, impenv, mods, tparams, None)))(rr(xan_mod_rw_type(nth(2, ty), cur_mod, local_typs, impenv, mods, tparams))), if (xan_proper_list_len(ty) == 4) {
                cons(true, vec![head(ty), pr, rr, nth(3, ty)])
            } else {
                cons(true, vec![head(ty), pr, rr])
            })
        } else {
            xan_mod_rw_type_list(ty, cur_mod, local_typs, impenv, mods, tparams, None)
        }
    } else {
        cons(true, ty)
    }
}

/// Qualify a list of type argument expressions during module flattening.
pub fn xan_mod_rw_type_list(xs: Val, cur_mod: Val, local_typs: Val, impenv: Val, mods: Val, tparams: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_mod_rw_type(head(xs), cur_mod, local_typs, impenv, mods, tparams)))(), xan_mod_rw_type_list(tail(xs), cur_mod, local_typs, impenv, mods, tparams, cons(r, acc)))
    }
}

/// Rewrite symbol references across a list of expressions in module scope.
pub fn xan_mod_rw_expr_list(xs: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_mod_rw_expr(head(xs), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(), xan_mod_rw_expr_list(tail(xs), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(r, acc)))
    }
}

/// Parse a let/let*/par-let binding LHS as either a bare symbol or a typed `(sym type)` pair.
pub fn xan_let_lhs_parts(lhs: Val) -> Val {
    if (symbolp(lhs) && (!lhs.is_none()) && (!(al_eq(lhs, true)))) {
        cons(lhs, None)
    } else if (pairp(lhs) &&
        (xan_proper_list_len(lhs) == 2) &&
        (!head(tail(lhs)).is_none()) &&
        symbolp(head(lhs)) &&
        (!head(lhs).is_none()) &&
        (!(al_eq(head(lhs), true)))) {
        cons(head(lhs), head(tail(lhs)))
    } else {
        None
    }
}

/// Rewrite let/let*/par-let binding RHSes and optional type annotations, extending the local binder mask.
pub fn xan_mod_rw_let_binds(binds: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, eval_bnd: Val, body_bnd: Val, seq_p: Val, acc: Val) -> Val {
    if binds.is_none() {
        cons(true, cons(reverse(acc), body_bnd))
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xan_proper_list_len(b) == 2)) { xan_let_lhs_parts(head(b)) } else { None });
        if lp.is_none() {
            cons(None, "Module error: malformed let binding")
        } else {
            xan_let_ok((nlhs(
                if tail(lp).is_none() {
                    cons(true, head(lp))
                } else {
                    xan_let_ok((nty(xan_mod_rw_type(tail(lp), cur_mod, ltyps, impenv, mods, tparams)))(), cons(true, vec![head(lp), nty]))
                }
            ))(vr(xan_mod_rw_expr(head(tail(b)), cur_mod, ldefs, ltyps, impenv, mods, tparams, eval_bnd))), {
                let nbnd = map_put(body_bnd, head(lp), true);
                let neval = (if al_truthy(seq_p) { nbnd } else { eval_bnd });
                xan_mod_rw_let_binds(tail(binds), cur_mod, ldefs, ltyps, impenv, mods, tparams, neval, nbnd, seq_p, cons(vec![nlhs, vr], acc))
            })
        }
    }
}

/// Rewrite mixed bare/typed binder lists (for bind/mv-let and lambda) in module scope.
pub fn xan_mod_rw_typed_specs(pspecs: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, acc: Val) -> Val {
    if pspecs.is_none() {
        cons(true, reverse(acc))
    } else {
        let sp = head(pspecs);
        if al_truthy(al_at(sp, 1)) {
            xan_let_ok((tr(xan_mod_rw_type(al_at(sp, 2), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_typed_specs(tail(pspecs), cur_mod, ltyps, impenv, mods, tparams, cons(vec![al_at(sp, 0), tr], acc)))
        } else {
            xan_mod_rw_typed_specs(tail(pspecs), cur_mod, ltyps, impenv, mods, tparams, cons(al_at(sp, 0), acc))
        }
    }
}

/// Rewrite match patterns in module scope, distinguishing nullary ADT constructors from pattern variables (patterns are
/// pre-normalized by `xan-mnorm-eval`, so an `else` left here is an ordinary binder).
pub fn xan_mod_rw_pat(pat: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, bnd: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        cons(true, cons(pat, bnd))
    } else if symbolp(pat) {
        if al_eq(pat, sym("_")) {
            cons(true, cons(pat, bnd))
        } else {
            let s = string_downcase(pat.to_string());
            let is_loc_null = if (!cur_mod.is_none()) {
                if ldefs.contains_key(s) {
                    {
                        let minfo = mods.get(cur_mod);
                        al_eq((al_at(minfo, 3)).get(s), sym("nullary"))
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let imp_orig = al_map_get_or(al_at(impenv, 4), s, None);
            if ((!al_truthy(is_loc_null)) &&
                (!((!cur_mod.is_none()) && ldefs.contains_key(s))) &&
                al_eq(imp_orig, sym("amb-null"))) {
                cons(
                    None,
                    concat("Module error: ambiguous imported nullary ADT constructor '", s, "' in match pattern")
                )
            } else if (al_truthy(is_loc_null) ||
                al_truthy(xan_mod_is_nullary_orig_p(imp_orig, mods)) ||
                al_truthy(xan_has_slash_p(s))) {
                xan_let_ok((rr(xan_mod_rewrite_sym(pat, cur_mod, ldefs, ltyps, impenv, mods, HashMap::new())))(), cons(true, cons(rr, bnd)))
            } else {
                cons(true, cons(pat, map_put(bnd, pat, true)))
            }
        }
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            cons(true, cons(pat, bnd))
        } else if (al_eq(hd, sym("cons")) || al_eq(hd, sym("or"))) {
            xan_let_ok((ar(xan_mod_rw_pat_list(tail(pat), cur_mod, ldefs, ltyps, impenv, mods, bnd, None)))(), cons(true, cons(cons(hd, head(ar)), tail(ar))))
        } else {
            xan_let_ok((hr(xan_mod_rewrite_sym(hd, cur_mod, ldefs, ltyps, impenv, mods, HashMap::new())))(ar(xan_mod_rw_pat_list(tail(pat), cur_mod, ldefs, ltyps, impenv, mods, bnd, None))), cons(true, cons(cons(hr, head(ar)), tail(ar))))
        }
    } else {
        cons(true, cons(pat, bnd))
    }
}

/// Locate the final '__' separator index in a flattened symbol name so names containing '__' split cleanly.
pub fn xan_find_last_dunder_loop(s: Val, i: Val, n: Val, last: Val) -> Val {
    if (al_wrap((i + 1)) >= n) {
        last
    } else if ((al_at(s, i) == 95) && (al_at(s, al_wrap((i + 1))) == 95)) {
        xan_find_last_dunder_loop(s, al_wrap((i + 2)), n, i)
    } else {
        xan_find_last_dunder_loop(s, al_wrap((i + 1)), n, last)
    }
}

/// Check whether a flattened mod__variant string names a nullary ADT constructor.
pub fn xan_mod_is_nullary_qual_p(qstr: Val, mods: Val) -> Val {
    let du = xan_find_last_dunder_loop(qstr, 0, qstr.len(), -1);
    if (du < 0) {
        None
    } else {
        let mn = (&qstr[0..du] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let vn = (&qstr[al_wrap((du + 2))..qstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if mods.contains_key(mn) {
            al_eq((al_at(mods.get(mn), 3)).get(vn), sym("nullary"))
        } else {
            None
        }
    }
}

/// Rewrite a list of nested match sub-patterns while threading newly bound pattern variables.
pub fn xan_mod_rw_pat_list(ps: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, bnd: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(true, cons(reverse(acc), bnd))
    } else {
        xan_let_ok((r(xan_mod_rw_pat(head(ps), cur_mod, ldefs, ltyps, impenv, mods, bnd)))(), xan_mod_rw_pat_list(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tail(r), cons(head(r), acc)))
    }
}

/// Rewrite match clause patterns, :when guards, and bodies in module scope.
pub fn xan_mod_rw_match_clauses(cls: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            cons(None, "Module error: malformed match clause")
        } else {
            xan_let_ok((pr(xan_mod_rw_pat(al_at(sr, 1), cur_mod, ldefs, ltyps, impenv, mods, bnd)))(
                g1(
                    if al_truthy(al_at(sr, 2)) {
                        xan_mod_rw_expr(al_at(sr, 3), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(pr))
                    } else {
                        cons(true, None)
                    }
                ),
                b1(xan_mod_rw_expr_list(al_at(sr, 4), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(pr), None))
            ), {
                let cl1 = if al_truthy(al_at(sr, 2)) {
                    cons(head(pr), cons(sym(":when"), cons(g1, b1)))
                } else {
                    cons(head(pr), b1)
                };
                xan_mod_rw_match_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cl1, acc))
            })
        }
    }
}

/// Rewrite all test and body expressions in cond clauses within module scope.
pub fn xan_mod_rw_cond_clauses(cls: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xan_proper_list_p(cl)))) {
            cons(None, "Module error: malformed cond clause")
        } else {
            xan_let_ok((e1(xan_mod_rw_expr_list(cl, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), xan_mod_rw_cond_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(e1, acc)))
        }
    }
}

/// Rewrite case branch bodies while keeping literal dispatch keys untouched.
pub fn xan_mod_rw_case_clauses(cls: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xan_proper_list_p(cl)) && pairp(tail(cl)))) {
            cons(None, "Module error: malformed case clause")
        } else {
            xan_let_ok((e1(xan_mod_rw_expr_list(tail(cl), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), xan_mod_rw_case_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(cl), e1), acc)))
        }
    }
}

/// Rewrite an expression in module or top-level scope, resolving qualified/imported names and rejecting builtin shadowing.
pub fn xan_mod_rw_expr(expr: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val) -> Val {
    if symbolp(expr) {
        xan_mod_rewrite_sym(expr, cur_mod, ldefs, (if cur_mod.is_none() { HashMap::new() } else { ltyps }), impenv, mods, bnd)
    } else if (!pairp(expr)) {
        cons(true, expr)
    } else if (!al_truthy(xan_proper_list_p(expr))) {
        cons(true, expr)
    } else {
        let hd = head(expr);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            cons(true, expr)
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            if ((xan_proper_list_len(expr) < 3) || (!al_truthy(xan_proper_list_p(head(tail(expr)))))) {
                xan_err_cat("Module error: malformed ", hd.to_string())
            } else {
                xan_let_ok((br(xan_mod_rw_let_binds(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, bnd, al_eq(hd, sym("let*")), None)))(bd(xan_mod_rw_expr_list(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(br), None))), cons(true, cons(hd, cons(head(br), bd))))
            }
        } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) && (!bnd.contains_key(hd))) {
            if (xan_proper_list_len(expr) < 4) {
                xan_err_cat("Module error: malformed ", hd.to_string())
            } else {
                xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), concat("module ", hd.to_string()))))(
                    bs1(xan_mod_rw_typed_specs(al_at(bv, 1), cur_mod, ltyps, impenv, mods, tparams, None)),
                    p1(xan_mod_rw_expr(nth(2, expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)),
                    bd(xan_mod_rw_expr_list(tail(tail(tail(expr))), cur_mod, ldefs, ltyps, impenv, mods, tparams, xan_mod_bind_syms(al_at(bv, 0), bnd), None))
                ), cons(true, cons(hd, cons(bs1, cons(p1, bd)))))
            }
        } else if (al_eq(hd, sym("lambda")) && (!bnd.contains_key(hd))) {
            xan_let_ok((lv(xan_split_lambda(expr, "module lambda")))(
                ps1(xan_mod_rw_typed_specs(al_at(lv, 1), cur_mod, ltyps, impenv, mods, tparams, None)),
                rr(
                    if al_truthy(al_at(lv, 3)) {
                        xan_mod_rw_type(al_at(lv, 4), cur_mod, ltyps, impenv, mods, tparams)
                    } else {
                        cons(true, None)
                    }
                ),
                bd(xan_mod_rw_expr_list(al_at(lv, 5), cur_mod, ldefs, ltyps, impenv, mods, tparams, xan_mod_bind_syms(al_at(lv, 0), bnd), None))
            ), {
                let tail_2 = (if al_truthy(al_at(lv, 3)) { cons(sym("->"), cons(rr, bd)) } else { bd });
                cons(true, cons(sym("lambda"), cons(ps1, tail_2)))
            })
        } else if al_eq(hd, sym("cond")) {
            xan_let_ok((c1(xan_mod_rw_cond_clauses(tail(expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), cons(true, cons(sym("cond"), c1)))
        } else if al_eq(hd, sym("case")) {
            if (xan_proper_list_len(expr) < 2) {
                cons(None, "Module error: malformed case")
            } else {
                xan_let_ok((s1(xan_mod_rw_expr(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xan_mod_rw_case_clauses(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(true, cons(sym("case"), cons(s1, c1))))
            }
        } else if al_eq(hd, sym("match")) {
            if (xan_proper_list_len(expr) < 2) {
                cons(None, "Module error: malformed match")
            } else {
                xan_let_ok((s1(xan_mod_rw_expr(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xan_mod_rw_match_clauses(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(true, cons(sym("match"), cons(s1, c1))))
            }
        } else {
            let hs = string_downcase(hd.to_string());
            let shadow_res = if al_truthy(xan_reserved_op_p(hd)) {
                (((!cur_mod.is_none()) && ldefs.contains_key(hs)) || (al_at(impenv, 0)).contains_key(hs))
            } else {
                None
            };
            if al_truthy(shadow_res) {
                cons(None, concat("Module error: cannot shadow builtin/special op '", hs, "'"))
            } else {
                xan_let_ok((h1(
                    if al_truthy(xan_reserved_op_p(hd)) {
                        cons(true, hd)
                    } else {
                        xan_mod_rewrite_sym(hd, cur_mod, ldefs, (if cur_mod.is_none() { HashMap::new() } else { ltyps }), impenv, mods, bnd)
                    }
                ))(a1(xan_mod_rw_expr_list(tail(expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(true, cons(h1, a1)))
            }
        }
    }
}

/// Insert a list of bound local variable symbols into a lexical binder set.
pub fn xan_mod_bind_syms(syms: Val, bnd: Val) -> Val {
    if syms.is_none() {
        bnd
    } else {
        xan_mod_bind_syms(tail(syms), map_put(bnd, head(syms), true))
    }
}

/// Rewrite function parameter types and inline refinement predicates in module scope.
pub fn xan_mod_rw_params(ps: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(true, cons(reverse(acc), bnd))
    } else if (!pairp(ps)) {
        cons(None, "Module error: malformed parameter list")
    } else {
        let p = head(ps);
        if symbolp(p) {
            xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, p, true), cons(p, acc))
        } else if (pairp(p) && (xan_proper_list_len(p) == 2) && symbolp(head(p))) {
            xan_let_ok((tr(xan_mod_rw_type(head(tail(p)), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, head(p), true), cons(vec![head(p), tr], acc)))
        } else if (pairp(p) && (xan_proper_list_len(p) == 3) && symbolp(head(p))) {
            xan_let_ok((tr(xan_mod_rw_type(head(tail(p)), cur_mod, ltyps, impenv, mods, tparams)))(), {
                let nbnd = map_put(bnd, head(p), true);
                xan_let_ok((pr(xan_mod_rw_expr(nth(2, p), cur_mod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(), xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, nbnd, cons(vec![head(p), tr, pr], acc)))
            })
        } else {
            cons(None, "Module error: malformed parameter")
        }
    }
}

/// Rewrite field type expressions in a struct declaration during module flattening.
pub fn xan_mod_rw_struct_fields(fs: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, acc: Val) -> Val {
    if fs.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(fs);
        if (pairp(f) && (xan_proper_list_len(f) == 2) && symbolp(head(f))) {
            xan_let_ok((tr(xan_mod_rw_type(head(tail(f)), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_struct_fields(tail(fs), cur_mod, ltyps, impenv, mods, tparams, cons(vec![head(f), tr], acc)))
        } else {
            xan_mod_rw_struct_fields(tail(fs), cur_mod, ltyps, impenv, mods, tparams, cons(f, acc))
        }
    }
}

/// Qualify ADT variant names and rewrite variant field types during module flattening.
pub fn xan_mod_rw_data_vars(vs: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, acc: Val) -> Val {
    if vs.is_none() {
        cons(true, reverse(acc))
    } else {
        let v = head(vs);
        if symbolp(v) {
            let nv = (if cur_mod.is_none() { v } else { xan_mod_qual_sym(cur_mod, string_downcase(v.to_string())) });
            xan_mod_rw_data_vars(tail(vs), cur_mod, ltyps, impenv, mods, tparams, cons(nv, acc))
        } else if (pairp(v) && al_truthy(xan_proper_list_p(v)) && symbolp(head(v))) {
            let nv = if cur_mod.is_none() {
                head(v)
            } else {
                xan_mod_qual_sym(cur_mod, string_downcase(head(v).to_string()))
            };
            xan_let_ok((fr(xan_mod_rw_struct_fields(tail(v), cur_mod, ltyps, impenv, mods, tparams, None)))(), xan_mod_rw_data_vars(tail(vs), cur_mod, ltyps, impenv, mods, tparams, cons(cons(nv, fr), acc)))
        } else {
            cons(None, "Module error: malformed data variant")
        }
    }
}

/// Check whether a symbol is a type name or type constructor to disambiguate return refinements from parameterized types.
pub fn xan_mod_is_type_head_p(sym_2: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = string_downcase(sym_2.to_string());
        al_or(
            xan_known_prim_type_p(sym_2),
            || if (s == "fn") {
                true
            } else {
                if (s == "function") {
                    true
                } else {
                    if (s == "values") {
                        true
                    } else {
                        if (s == "struct") {
                            true
                        } else {
                            if (s == "?") {
                                true
                            } else {
                                if (s == "tuple") {
                                    true
                                } else {
                                    if (s == "future") {
                                        true
                                    } else {
                                        if ltyps.contains_key(s) {
                                            true
                                        } else {
                                            al_or(
                                                if (al_at(impenv, 4)).contains_key(s) {
                                                    {
                                                        let orig = (al_at(impenv, 4)).get(s);
                                                        (pairp(orig) && (al_at(mods.get(head(orig)), 2)).contains_key(tail(orig)))
                                                    }
                                                } else {
                                                    None
                                                },
                                                || {
                                                    let sl = xan_last_slash_loop(s, 0, -1);
                                                    if (sl >= 0) {
                                                        let pfx = (&s[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                                        let nm = (&s[al_wrap((sl + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                                        let amap = al_at(impenv, 2);
                                                        let iset = al_at(impenv, 3);
                                                        let tgt = (if amap.contains_key(pfx) { amap.get(pfx) } else { (if iset.contains_key(pfx) { pfx } else { None }) });
                                                        ((!tgt.is_none()) && (al_at(mods.get(tgt), 2)).contains_key(nm))
                                                    } else {
                                                        None
                                                    }
                                                }
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        )
    }
}

/// Check whether a flattened mod__type string names a declared module type.
pub fn xan_mod_is_type_qual_p(qstr: Val, mods: Val) -> Val {
    let du = xan_find_last_dunder_loop(qstr, 0, qstr.len(), -1);
    if (du < 0) {
        None
    } else {
        let mn = (&qstr[0..du] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tn = (&qstr[al_wrap((du + 2))..qstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        (mods.contains_key(mn) && (al_at(mods.get(mn), 2)).contains_key(tn))
    }
}

/// Explicit-stack walk checking whether an expression contains an unquoted value reference to 'result',
/// skipping declared type heads like (Result i64 str) so ADT/type names named Result are not confused with 'result'.
pub fn xan_ret_mentions_result_loop(stk: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if (string_downcase(e.to_string()) == "result") {
                true
            } else {
                xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)
            }
        } else if pairp(e) {
            let hd = head(e);
            if (symbolp(hd) &&
                (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float")))) {
                xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)
            } else if (symbolp(hd) && al_truthy(xan_mod_is_type_head_p(hd, cur_mod, ltyps, impenv, mods))) {
                xan_ret_mentions_result_loop(cons(tail(e), rem), cur_mod, ltyps, impenv, mods)
            } else {
                xan_ret_mentions_result_loop(cons(hd, cons(tail(e), rem)), cur_mod, ltyps, impenv, mods)
            }
        } else {
            xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)
        }
    }
}

/// Detect whether a return-annotation subform mentions 'result' as a value, distinguishing refinements from type args.
pub fn xan_ret_mentions_result_p(expr: Val, cur_mod: Val, ltyps: Val, impenv: Val, mods: Val) -> Val {
    xan_ret_mentions_result_loop(vec![expr], cur_mod, ltyps, impenv, mods)
}

/// Rewrite a return type or inline refined return spec (with 'result bound) during module flattening.
pub fn xan_mod_rw_ret_spec(spec: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val) -> Val {
    if (pairp(spec) &&
        (xan_proper_list_len(spec) == 2) &&
        pairp(head(tail(spec))) &&
        (!(symbolp(head(spec)) &&
            al_truthy({
                let s0 = string_downcase(head(spec).to_string());
                ((s0 == "?") || ((s0 == "tuple") || ((s0 == "values") || ((s0 == "fn") || (s0 == "struct")))))
            }))) &&
        (al_truthy(xan_ret_mentions_result_p(head(tail(spec)), cur_mod, ltyps, impenv, mods)) ||
            (!(al_truthy(xan_mod_is_type_head_p(head(head(tail(spec))), cur_mod, ltyps, impenv, mods)))))) {
        xan_let_ok((tr(xan_mod_rw_type(head(spec), cur_mod, ltyps, impenv, mods, tparams)))(er(xan_mod_rw_expr(head(tail(spec)), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, sym("result"), true)))), cons(true, vec![tr, er]))
    } else {
        xan_mod_rw_type(spec, cur_mod, ltyps, impenv, mods, tparams)
    }
}

/// Rewrite leading requires/ensures/decreases contract clauses and body expressions in module scope.
pub fn xan_mod_rw_clauses_and_body(rest: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, tparams: Val, bnd: Val, acc: Val) -> Val {
    if rest.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(rest);
        if (pairp(f) &&
            al_truthy(xan_proper_list_p(f)) &&
            symbolp(head(f)) &&
            (al_eq(head(f), sym("requires")) ||
                al_eq(head(f), sym("ensures")) ||
                al_eq(head(f), sym("decreases")))) {
            let ebnd = (if al_eq(head(f), sym("ensures")) { map_put(bnd, sym("result"), true) } else { bnd });
            xan_let_ok((er(xan_mod_rw_expr_list(tail(f), cur_mod, ldefs, ltyps, impenv, mods, tparams, ebnd, None)))(), xan_mod_rw_clauses_and_body(tail(rest), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(f), er), acc)))
        } else {
            xan_let_ok((br(xan_mod_rw_expr_list(rest, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), cons(true, xan_rev_append(acc, br)))
        }
    }
}

/// Flatten one top-level or module-body declaration (def, struct, data, law) into qualified top-level form.
pub fn xan_mod_rw_form(f: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val) -> Val {
    if ((!pairp(f)) || (!al_truthy(xan_proper_list_p(f))) || (!symbolp(head(f)))) {
        cons(true, vec![f])
    } else {
        let hd = head(f);
        if (al_eq(hd, sym("import")) || al_eq(hd, sym("export"))) {
            cons(true, None)
        } else if al_truthy(xan_def_head_p(hd)) {
            let hdr = (if pairp(tail(f)) { xan_parse_def_header(head(tail(f))) } else { None });
            if ((xan_proper_list_len(f) < 4) || hdr.is_none() || (!(al_truthy(xan_proper_list_p(nth(2, f)))))) {
                cons(None, "Module error: malformed def/defun form")
            } else {
                let nm = head(hdr);
                let raw_ps = tail(hdr);
                let nnm = if cur_mod.is_none() {
                    nm
                } else {
                    xan_mod_qual_sym(cur_mod, string_downcase(nm.to_string()))
                };
                let nhdr = (if raw_ps.is_none() { nnm } else { cons(nnm, raw_ps) });
                let ps = nth(2, f);
                xan_let_ok((sp(xan_split_def_params(raw_ps, concat("def ", nm.to_string()))))(), {
                    let tp_set = xan_mod_bind_syms(head(sp), HashMap::new());
                    xan_let_ok((pr(xan_mod_rw_params(ps, cur_mod, ldefs, ltyps, impenv, mods, tp_set, HashMap::new(), None)))(), {
                        let ps1 = head(pr);
                        let bnd = tail(pr);
                        let rest0 = tail(tail(tail(f)));
                        let has_ret = if pairp(rest0) {
                            (if al_truthy(xan_arrow_sym_p(head(rest0))) { pairp(tail(rest0)) } else { None })
                        } else {
                            None
                        };
                        xan_let_ok((rr(
                            if al_truthy(has_ret) {
                                xan_mod_rw_ret_spec(head(tail(rest0)), cur_mod, ldefs, ltyps, impenv, mods, tp_set, bnd)
                            } else {
                                cons(true, None)
                            }
                        ))(), {
                            let rest1 = (if al_truthy(has_ret) { tail(tail(rest0)) } else { rest0 });
                            let has_cap = if pairp(rest1) {
                                (if al_truthy(xan_cap_form_p(head(rest1))) { pairp(tail(rest1)) } else { None })
                            } else {
                                None
                            };
                            let cap_tok = (if al_truthy(has_cap) { head(rest1) } else { None });
                            let rest2 = (if al_truthy(has_cap) { tail(rest1) } else { rest1 });
                            xan_let_ok((br(xan_mod_rw_clauses_and_body(rest2, cur_mod, ldefs, ltyps, impenv, mods, tp_set, bnd, None)))(), {
                                let tail1 = (if al_truthy(has_cap) { cons(cap_tok, br) } else { br });
                                let tail2 = (if al_truthy(has_ret) { cons(sym("->"), cons(rr, tail1)) } else { tail1 });
                                cons(true, vec![cons(hd, cons(nhdr, cons(ps1, tail2)))])
                            })
                        })
                    })
                })
            }
        } else if al_eq(hd, sym("type")) {
            let hdr = (if (xan_proper_list_len(f) == 3) { xan_parse_type_header(head(tail(f))) } else { None });
            if hdr.is_none() {
                cons(None, "Module error: malformed type alias")
            } else {
                let tn = head(hdr);
                let ntn = if cur_mod.is_none() {
                    tn
                } else {
                    xan_mod_qual_sym(cur_mod, string_downcase(tn.to_string()))
                };
                let tps = tail(hdr);
                let nhdr = (if tps.is_none() { ntn } else { cons(ntn, tps) });
                let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                xan_let_ok((_tchk(xan_validate_tparams(tps, concat("type ", tn.to_string()))))(tr(xan_mod_rw_type(nth(2, f), cur_mod, ltyps, impenv, mods, tp_set))), cons(true, vec![vec![sym("type"), nhdr, tr]]))
            }
        } else if (al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct"))) {
            let hdr = (if pairp(tail(f)) { xan_parse_type_header(head(tail(f))) } else { None });
            if hdr.is_none() {
                cons(None, "Module error: malformed struct")
            } else {
                let tn = head(hdr);
                let ntn = if cur_mod.is_none() {
                    tn
                } else {
                    xan_mod_qual_sym(cur_mod, string_downcase(tn.to_string()))
                };
                let tps = tail(hdr);
                let nhdr = (if tps.is_none() { ntn } else { cons(ntn, tps) });
                let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                xan_let_ok((_tchk(xan_validate_tparams(tps, concat("struct ", tn.to_string()))))(fr(xan_mod_rw_struct_fields(tail(tail(f)), cur_mod, ltyps, impenv, mods, tp_set, None))), cons(true, vec![cons(hd, cons(nhdr, fr))]))
            }
        } else if al_eq(hd, sym("data")) {
            let hdr = (if pairp(tail(f)) { xan_parse_type_header(head(tail(f))) } else { None });
            if hdr.is_none() {
                cons(None, "Module error: malformed data")
            } else {
                let tn = head(hdr);
                let ntn = if cur_mod.is_none() {
                    tn
                } else {
                    xan_mod_qual_sym(cur_mod, string_downcase(tn.to_string()))
                };
                let tps = tail(hdr);
                let nhdr = (if tps.is_none() { ntn } else { cons(ntn, tps) });
                let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                xan_let_ok((_tchk(xan_validate_tparams(tps, concat("data ", tn.to_string()))))(vr(xan_mod_rw_data_vars(tail(tail(f)), cur_mod, ltyps, impenv, mods, tp_set, None))), cons(true, vec![cons(sym("data"), cons(nhdr, vr))]))
            }
        } else if (al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) {
            if (!al_truthy(xan_law_form_valid_p(f))) {
                cons(None, "Module error: malformed law form")
            } else {
                let lnm = head(tail(f));
                let nlnm = if cur_mod.is_none() {
                    lnm
                } else {
                    xan_mod_qual_sym(cur_mod, string_downcase(lnm.to_string()))
                };
                let lvars = nth(2, f);
                xan_let_ok((_vchk(xan_check_unique_syms(lvars, HashMap::new(), concat("law ", nlnm.to_string()))))(), {
                    let lbnd = xan_mod_bind_syms(lvars, HashMap::new());
                    xan_let_ok((lr(xan_mod_rw_expr(nth(3, f), cur_mod, ldefs, ltyps, impenv, mods, HashMap::new(), lbnd)))(rr(xan_mod_rw_expr(nth(4, f), cur_mod, ldefs, ltyps, impenv, mods, HashMap::new(), lbnd))), cons(true, vec![vec![hd, nlnm, lvars, lr, rr]]))
                })
            }
        } else {
            xan_let_ok((er(xan_mod_rw_expr(f, cur_mod, ldefs, ltyps, impenv, mods, HashMap::new(), HashMap::new())))(), cons(true, vec![er]))
        }
    }
}

/// Flatten a list of module or top-level forms into a single flat form stream.
pub fn xan_mod_rw_form_list(fs: Val, cur_mod: Val, ldefs: Val, ltyps: Val, impenv: Val, mods: Val, acc: Val) -> Val {
    if fs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_mod_rw_form(head(fs), cur_mod, ldefs, ltyps, impenv, mods)))(), xan_mod_rw_form_list(tail(fs), cur_mod, ldefs, ltyps, impenv, mods, xan_rev_append(r, acc)))
    }
}

/// Collect and scan all module declarations, top-level imports, and top-level forms before flattening.
pub fn xan_mod_collect_all(forms: Val, mods: Val, mod_order: Val, top_imps: Val, top_forms: Val) -> Val {
    if forms.is_none() {
        cons(true, vec![mods, reverse(mod_order), reverse(top_imps), reverse(top_forms)])
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xan_proper_list_p(f)) && al_eq(head(f), sym("module"))) {
            if ((xan_proper_list_len(f) < 2) || (!symbolp(head(tail(f))))) {
                cons(None, "Module error: malformed module declaration")
            } else {
                let mname = string_downcase(head(tail(f)).to_string());
                if (!al_truthy(xan_mod_valid_name_p(mname))) {
                    cons(None, concat("Module error: invalid module name '", mname, "'"))
                } else if mods.contains_key(mname) {
                    cons(None, concat("Module error: duplicate module '", mname, "'"))
                } else {
                    xan_let_ok((mv(xan_mod_scan_body(tail(tail(f)), mname, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None)))(vr(xan_mod_verify_exports(al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), mname))), {
                        let expset = xan_mod_list_to_str_set(al_at(mv, 0), HashMap::new());
                        let rec = vec![al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), al_at(mv, 3), al_at(mv, 4), expset, tail(tail(f))];
                        xan_mod_collect_all(tail(forms), map_put(mods, mname, rec), cons(mname, mod_order), top_imps, top_forms)
                    })
                }
            }
        } else if (pairp(f) && al_truthy(xan_proper_list_p(f)) && al_eq(head(f), sym("import"))) {
            if (tail(f).is_none() ||
                (!symbolp(head(tail(f)))) ||
                (!al_truthy(xan_mod_valid_name_p(string_downcase(head(tail(f)).to_string()))))) {
                cons(None, "Module error: invalid top-level import")
            } else {
                xan_mod_collect_all(tail(forms), mods, mod_order, cons(f, top_imps), top_forms)
            }
        } else {
            xan_mod_collect_all(tail(forms), mods, mod_order, top_imps, cons(f, top_forms))
        }
    }
}

/// Run DFS cycle detection across all declared modules to reject circular imports.
pub fn xan_mod_check_cycles(morder: Val, mods: Val, visited: Val) -> Val {
    if morder.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_mod_cycle_dfs(head(morder), mods, HashMap::new(), visited)))(), xan_mod_check_cycles(tail(morder), mods, r))
    }
}

/// Flatten every module's body in declaration order using its resolved import environment.
pub fn xan_mod_flatten_mods(morder: Val, mods: Val, acc: Val) -> Val {
    if morder.is_none() {
        cons(true, reverse(acc))
    } else {
        let mn = head(morder);
        let minfo = mods.get(mn);
        xan_let_ok((ier(xan_mod_build_impenv(al_at(minfo, 4), mn, mods, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())))(fr(xan_mod_rw_form_list(al_at(minfo, 6), mn, al_at(minfo, 1), al_at(minfo, 2), ier, mods, None))), xan_mod_flatten_mods(tail(morder), mods, xan_rev_append(fr, acc)))
    }
}

/// Collect top-level struct, data, and type alias names so top-level return specs recognize local type heads.
pub fn xan_mod_collect_top_typs(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_truthy(xan_proper_list_p(f)) &&
            pairp(tail(f)) &&
            symbolp(head(f)) &&
            (al_eq(head(f), sym("struct")) ||
                al_eq(head(f), sym("defstruct")) ||
                al_eq(head(f), sym("data")) ||
                al_eq(head(f), sym("type")))) {
            let hdr = xan_parse_type_header(head(tail(f)));
            if hdr.is_none() {
                xan_mod_collect_top_typs(tail(forms), acc)
            } else {
                xan_mod_collect_top_typs(tail(forms), map_put(acc, string_downcase(head(hdr).to_string()), true))
            }
        } else {
            xan_mod_collect_top_typs(tail(forms), acc)
        }
    }
}

/// Collect top-level def/defun/def-/defun-local names so top-level value definitions are not hijacked by unqualified imports.
pub fn xan_mod_collect_top_defs(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_truthy(xan_proper_list_p(f)) &&
            pairp(tail(f)) &&
            symbolp(head(f)) &&
            al_truthy(xan_def_head_p(head(f)))) {
            let hdr = xan_parse_def_header(head(tail(f)));
            if hdr.is_none() {
                xan_mod_collect_top_defs(tail(forms), acc)
            } else {
                xan_mod_collect_top_defs(tail(forms), map_put(acc, string_downcase(head(hdr).to_string()), true))
            }
        } else {
            xan_mod_collect_top_defs(tail(forms), acc)
        }
    }
}

/// Validate exports, imports, and acyclic module dependencies and flatten all modules into top-level forms.
pub fn xan_flatten_modules(forms: Val) -> Val {
    if (!al_truthy(xan_mod_has_forms_p(forms))) {
        cons(true, forms)
    } else {
        xan_let_ok((cv(xan_mod_collect_all(forms, HashMap::new(), None, None, None)))(), {
            let mods = al_at(cv, 0);
            let morder = al_at(cv, 1);
            let top_imps = al_at(cv, 2);
            let top_forms = al_at(cv, 3);
            let top_defs = xan_mod_collect_top_defs(top_forms, HashMap::new());
            let top_typs = xan_mod_collect_top_typs(top_forms, HashMap::new());
            xan_let_ok((cycr(xan_mod_check_cycles(morder, mods, HashMap::new())))(), xan_let_ok((mr(xan_mod_flatten_mods(morder, mods, None)))(
                tier(xan_mod_build_impenv(top_imps, None, mods, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())),
                tfr(xan_mod_rw_form_list(top_forms, None, top_defs, top_typs, tier, mods, None))
            ), cons(true, xan_append_fast(mr, tfr))))
        })
    }
}

/// Built-in ->> (thread-last) macro expansion (hygienic, runs after module flattening)
/// Reject special forms, keywords, and booleans as step heads inside ->> pipelines.
pub fn xan_thread_bad_head_p(hn: Val) -> Val {
    (
        (hn == "quote") ||
        (
            (hn == "__xa_vec_lit") ||
            (
                (hn == "__xan_float") ||
                (
                    (hn == "if") ||
                    (
                        (hn == "cond") ||
                        (
                            (hn == "case") ||
                            (
                                (hn == "match") ||
                                (
                                    (hn == "recv-match") ||
                                    (
                                        (hn == "let") ||
                                        (
                                            (hn == "let*") ||
                                            (
                                                (hn == "par-let") ||
                                                (
                                                    (hn == "mv-let") ||
                                                    (
                                                        (hn == "bind") ||
                                                        (
                                                            (hn == "lambda") ||
                                                            (
                                                                (hn == "progn") ||
                                                                (
                                                                    (hn == "and") ||
                                                                    (
                                                                        (hn == "or") ||
                                                                        (
                                                                            (hn == "def") ||
                                                                            (
                                                                                (hn == "defun") ||
                                                                                (
                                                                                    (hn == "def-") ||
                                                                                    (
                                                                                        (hn == "defun-local") ||
                                                                                        (
                                                                                            (hn == "struct") ||
                                                                                            (
                                                                                                (hn == "defstruct") ||
                                                                                                (
                                                                                                    (hn == "data") ||
                                                                                                    (
                                                                                                        (hn == "module") ||
                                                                                                        (
                                                                                                            (hn == "import") ||
                                                                                                            (
                                                                                                                (hn == "export") ||
                                                                                                                (
                                                                                                                    (hn == "setq") ||
                                                                                                                    (
                                                                                                                        (hn == "defvar") ||
                                                                                                                        (
                                                                                                                            (hn == "while") ||
                                                                                                                            (
                                                                                                                                (hn == "with-arena") ||
                                                                                                                                (
                                                                                                                                    (hn == "catch-return") ||
                                                                                                                                    (
                                                                                                                                        (hn == "return-val") ||
                                                                                                                                        (
                                                                                                                                            (hn == "values") ||
                                                                                                                                            (
                                                                                                                                                (hn == "future") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "map") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "->>") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "quasiquote") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "unquote") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "unquote-splicing") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "defmacro") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "requires") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "ensures") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "decreases") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "law") ||
                                                                                                                                                                                        ((hn == "bidi-law") || ((hn == "verify-theorem") || ((hn == "nil") || (hn == "t"))))
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Fast-path scan checking whether any form in the AST mentions the ->> thread-last macro.
pub fn xan_has_thread_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if al_eq(e, sym("->>")) {
            true
        } else if pairp(e) {
            xan_has_thread_loop(cons(head(e), cons(tail(e), rem)))
        } else if vecp(e) {
            xan_has_thread_loop(cons(xan_vec_to_list(e), rem))
        } else {
            xan_has_thread_loop(rem)
        }
    }
}

/// Collect all existing lowercase symbol names in the program so ->> generates collision-free __th_N binders.
pub fn xan_thread_used_loop(stk: Val, used: Val) -> Val {
    if stk.is_none() {
        used
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xan_thread_used_loop(rem, map_put(used, string_downcase(e.to_string()), true))
        } else if pairp(e) {
            xan_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        } else if vecp(e) {
            xan_thread_used_loop(cons(xan_vec_to_list(e), rem), used)
        } else {
            xan_thread_used_loop(rem, used)
        }
    }
}

/// Allocate the next fresh hygienic __th_N temporary symbol not present in the source AST.
pub fn xan_thread_fresh(n: Val, used: Val) -> Val {
    let nm = concat("__th_", n.to_string());
    if used.contains_key(nm) {
        xan_thread_fresh(al_wrap((n + 1)), used)
    } else {
        (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, true))
    }
}

/// Thread a temporary variable into the final argument position of one ->> pipeline step.
pub fn xan_thread_apply_step(st: Val, tsym: Val) -> Val {
    if symbolp(st) {
        if (st.is_none() ||
            al_eq(st, true) ||
            al_truthy(xan_thread_bad_head_p(string_downcase(st.to_string())))) {
            xan_err_cat("Invalid ->> step: ", format_sexp(st))
        } else {
            cons(true, vec![st, tsym])
        }
    } else if (pairp(st) && al_truthy(xan_proper_list_p(st))) {
        let shd = head(st);
        if (symbolp(shd) &&
            (!shd.is_none()) &&
            (!(al_eq(shd, true))) &&
            (!al_truthy(xan_thread_bad_head_p(string_downcase(shd.to_string()))))) {
            cons(true, xan_append_fast(st, vec![tsym]))
        } else {
            xan_err_cat("Invalid ->> step: ", format_sexp(st))
        }
    } else {
        xan_err_cat("Invalid ->> step: ", format_sexp(st))
    }
}

/// Lower a multi-step ->> pipeline into a sequential let* binding chain.
pub fn xan_thread_build_letstar(steps: Val, prev_sym: Val, n: Val, used: Val, acc: Val) -> Val {
    let ar = xan_thread_apply_step(head(steps), prev_sym);
    if head(ar).is_none() {
        (None, tail(ar), n, used)
    } else if tail(steps).is_none() {
        (true, vec![sym("let*"), reverse(acc), tail(ar)], n, used)
    } else {
        let (nsym, n1, u1) = xan_thread_fresh(n, used);
        xan_thread_build_letstar(tail(steps), nsym, n1, u1, cons(vec![nsym, tail(ar)], acc))
    }
}

/// Extend the lexical binder map across a list of match sub-patterns during ->> expansion.
pub fn xan_thread_pat_bind_list(ps: Val, bnd: Val) -> Val {
    if ps.is_none() {
        bnd
    } else {
        xan_thread_pat_bind_list(tail(ps), xan_thread_pat_bind(head(ps), bnd))
    }
}

/// Record variables bound by a match pattern so shadowed ->> calls are rejected as hygiene errors.
pub fn xan_thread_pat_bind(pat: Val, bnd: Val) -> Val {
    if symbolp(pat) {
        if (pat.is_none() || al_eq(pat, true) || al_eq(pat, sym("_"))) {
            bnd
        } else {
            map_put(bnd, pat, true)
        }
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat))) {
        let hd = head(pat);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            bnd
        } else {
            xan_thread_pat_bind_list(tail(pat), bnd)
        }
    } else {
        bnd
    }
}

/// Hygienically expand ->> pipelines across a list of expressions.
pub fn xan_thread_expand_list(xs: Val, n: Val, used: Val, bnd: Val, acc: Val) -> Val {
    if xs.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let (ok, v, n1, u1) = xan_thread_expand_expr(head(xs), n, used, bnd);
        if ok.is_none() {
            (None, v, n1, u1)
        } else {
            xan_thread_expand_list(tail(xs), n1, u1, bnd, cons(v, acc))
        }
    }
}

/// Expand ->> in let/let*/par-let binding RHSes while tracking shadowed local binders.
pub fn xan_thread_expand_bnds(bnds: Val, n: Val, used: Val, eval_bnd: Val, body_bnd: Val, seq_p: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (true, reverse(acc), n, used, body_bnd)
    } else {
        let b = head(bnds);
        let lp = if (pairp(b) && al_truthy(xan_proper_list_p(b)) && (xan_proper_list_len(b) == 2)) {
            xan_let_lhs_parts(head(b))
        } else {
            None
        };
        if (!lp.is_none()) {
            let (ok, rv, n1, u1) = xan_thread_expand_expr(head(tail(b)), n, used, eval_bnd);
            if ok.is_none() {
                (None, rv, n1, u1, body_bnd)
            } else {
                let nbnd = map_put(body_bnd, head(lp), true);
                let neval = (if al_truthy(seq_p) { nbnd } else { eval_bnd });
                xan_thread_expand_bnds(tail(bnds), n1, u1, neval, nbnd, seq_p, cons(vec![head(b), rv], acc))
            }
        } else {
            xan_thread_expand_bnds(tail(bnds), n, used, eval_bnd, body_bnd, seq_p, cons(b, acc))
        }
    }
}

/// Expand ->> pipelines inside cond clause tests and bodies.
pub fn xan_thread_expand_cond(cls: Val, n: Val, used: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl))) {
            let (ok, cl2, n1, u1) = xan_thread_expand_list(cl, n, used, bnd, None);
            if ok.is_none() {
                (None, cl2, n1, u1)
            } else {
                xan_thread_expand_cond(tail(cls), n1, u1, bnd, cons(cl2, acc))
            }
        } else {
            xan_thread_expand_cond(tail(cls), n, used, bnd, cons(cl, acc))
        }
    }
}

/// Expand ->> pipelines inside case branch bodies while keeping literal keys intact.
pub fn xan_thread_expand_case(cls: Val, n: Val, used: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl))) {
            let (ok, b2, n1, u1) = xan_thread_expand_list(tail(cl), n, used, bnd, None);
            if ok.is_none() {
                (None, b2, n1, u1)
            } else {
                xan_thread_expand_case(tail(cls), n1, u1, bnd, cons(cons(head(cl), b2), acc))
            }
        } else {
            xan_thread_expand_case(tail(cls), n, used, bnd, cons(cl, acc))
        }
    }
}

/// Expand ->> pipelines inside match :when guards and bodies with pattern variables shadowed.
pub fn xan_thread_expand_match(cls: Val, n: Val, used: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl)) && pairp(tail(cl))) {
            let pat = head(cl);
            let rest = tail(cl);
            let abnd = xan_thread_pat_bind(pat, bnd);
            if (al_truthy(xan_when_kw_p(head(rest))) && pairp(tail(rest)) && pairp(tail(tail(rest)))) {
                let (ok, g2, n1, u1) = xan_thread_expand_expr(head(tail(rest)), n, used, abnd);
                if ok.is_none() {
                    (None, g2, n1, u1)
                } else {
                    let (ok2, b2, n2, u2) = xan_thread_expand_list(tail(tail(rest)), n1, u1, abnd, None);
                    if ok2.is_none() {
                        (None, b2, n2, u2)
                    } else {
                        xan_thread_expand_match(tail(cls), n2, u2, bnd, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc))
                    }
                }
            } else {
                let (ok, b2, n1, u1) = xan_thread_expand_list(rest, n, used, abnd, None);
                if ok.is_none() {
                    (None, b2, n1, u1)
                } else {
                    xan_thread_expand_match(tail(cls), n1, u1, bnd, cons(cons(pat, b2), acc))
                }
            }
        } else {
            xan_thread_expand_match(tail(cls), n, used, bnd, cons(cl, acc))
        }
    }
}

/// Hygienically expand ->> pipelines within an expression, enforcing syntax and shadowing rules.
pub fn xan_thread_expand_expr(expr: Val, n: Val, used: Val, bnd: Val) -> Val {
    if (!pairp(expr)) {
        (true, expr, n, used)
    } else if (!al_truthy(xan_proper_list_p(expr))) {
        if (symbolp(head(expr)) && al_eq(head(expr), sym("->>"))) {
            (None, "Malformed ->>: improper argument list", n, used)
        } else {
            (true, expr, n, used)
        }
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xan_thread_expand_list(expr, n, used, bnd, None)
        } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            (true, expr, n, used)
        } else if al_eq(hd, sym("->>")) {
            if bnd.contains_key(sym("->>")) {
                (None, "Hygiene violation: cannot call local variable '->>' in call-head position", n, used)
            } else if args.is_none() {
                (None, "Syntax error: ->> requires at least 1 argument", n, used)
            } else if tail(args).is_none() {
                xan_thread_expand_expr(head(args), n, used, bnd)
            } else {
                let (tsym, n1, u1) = xan_thread_fresh(n, used);
                let (ok, built, n2, u2) = xan_thread_build_letstar(tail(args), tsym, n1, u1, vec![vec![tsym, head(args)]]);
                if ok.is_none() {
                    (None, built, n2, u2)
                } else {
                    xan_thread_expand_expr(built, n2, u2, bnd)
                }
            }
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) &&
            pairp(args) &&
            al_truthy(xan_proper_list_p(head(args)))) {
            let (ok, b2, n1, u1, nbnd) = xan_thread_expand_bnds(head(args), n, used, bnd, bnd, al_eq(hd, sym("let*")), None);
            if ok.is_none() {
                (None, b2, n1, u1)
            } else {
                let (ok2, bd2, n2, u2) = xan_thread_expand_list(tail(args), n1, u1, nbnd, None);
                if ok2.is_none() {
                    (None, bd2, n2, u2)
                } else {
                    (true, cons(hd, cons(b2, bd2)), n2, u2)
                }
            }
        } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
            (!bnd.contains_key(hd)) &&
            pairp(args) &&
            pairp(tail(args))) {
            let (ok, p2, n1, u1) = xan_thread_expand_expr(head(tail(args)), n, used, bnd);
            if ok.is_none() {
                (None, p2, n1, u1)
            } else {
                let nbnd = if al_truthy(xan_proper_list_p(head(args))) {
                    xan_mod_bind_syms(xan_extract_binder_names(head(args), None), bnd)
                } else {
                    bnd
                };
                let (ok2, bd2, n2, u2) = xan_thread_expand_list(tail(tail(args)), n1, u1, nbnd, None);
                if ok2.is_none() {
                    (None, bd2, n2, u2)
                } else {
                    (true, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2)
                }
            }
        } else if (al_eq(hd, sym("lambda")) && (!bnd.contains_key(hd)) && pairp(args)) {
            let nbnd = if al_truthy(xan_proper_list_p(head(args))) {
                xan_mod_bind_syms(xan_extract_binder_names(head(args), None), bnd)
            } else {
                bnd
            };
            let lrest = tail(args);
            if (pairp(lrest) &&
                al_truthy(xan_arrow_sym_p(head(lrest))) &&
                pairp(tail(lrest)) &&
                pairp(tail(tail(lrest)))) {
                let (ok, bd2, n1, u1) = xan_thread_expand_list(tail(tail(lrest)), n, used, nbnd, None);
                if ok.is_none() {
                    (None, bd2, n1, u1)
                } else {
                    (true, cons(hd, cons(head(args), cons(head(lrest), cons(head(tail(lrest)), bd2)))), n1, u1)
                }
            } else {
                let (ok, bd2, n1, u1) = xan_thread_expand_list(lrest, n, used, nbnd, None);
                if ok.is_none() {
                    (None, bd2, n1, u1)
                } else {
                    (true, cons(hd, cons(head(args), bd2)), n1, u1)
                }
            }
        } else if al_eq(hd, sym("cond")) {
            let (ok, c2, n1, u1) = xan_thread_expand_cond(args, n, used, bnd, None);
            if ok.is_none() {
                (None, c2, n1, u1)
            } else {
                (true, cons(hd, c2), n1, u1)
            }
        } else if (al_eq(hd, sym("case")) && pairp(args)) {
            let (ok, k2, n1, u1) = xan_thread_expand_expr(head(args), n, used, bnd);
            if ok.is_none() {
                (None, k2, n1, u1)
            } else {
                let (ok2, c2, n2, u2) = xan_thread_expand_case(tail(args), n1, u1, bnd, None);
                if ok2.is_none() {
                    (None, c2, n2, u2)
                } else {
                    (true, cons(hd, cons(k2, c2)), n2, u2)
                }
            }
        } else if (al_eq(hd, sym("match")) && pairp(args)) {
            let (ok, s2, n1, u1) = xan_thread_expand_expr(head(args), n, used, bnd);
            if ok.is_none() {
                (None, s2, n1, u1)
            } else {
                let (ok2, c2, n2, u2) = xan_thread_expand_match(tail(args), n1, u1, bnd, None);
                if ok2.is_none() {
                    (None, c2, n2, u2)
                } else {
                    (true, cons(hd, cons(s2, c2)), n2, u2)
                }
            }
        } else {
            let (ok, a2, n1, u1) = xan_thread_expand_list(args, n, used, bnd, None);
            if ok.is_none() {
                (None, a2, n1, u1)
            } else {
                (true, cons(hd, a2), n1, u1)
            }
        }
    }
}

/// Expand ->> pipelines inside inline parameter refinement predicates while binding parameter names.
pub fn xan_thread_expand_params(ps: Val, n: Val, used: Val, bnd: Val, acc: Val) -> Val {
    if ps.is_none() {
        (true, reverse(acc), n, used, bnd)
    } else {
        let p = head(ps);
        if symbolp(p) {
            xan_thread_expand_params(tail(ps), n, used, map_put(bnd, p, true), cons(p, acc))
        } else if (pairp(p) &&
            al_truthy(xan_proper_list_p(p)) &&
            (xan_proper_list_len(p) == 2) &&
            symbolp(head(p))) {
            xan_thread_expand_params(tail(ps), n, used, map_put(bnd, head(p), true), cons(p, acc))
        } else if (pairp(p) &&
            al_truthy(xan_proper_list_p(p)) &&
            (xan_proper_list_len(p) == 3) &&
            symbolp(head(p))) {
            let nbnd = map_put(bnd, head(p), true);
            let (ok, pr2, n1, u1) = xan_thread_expand_expr(nth(2, p), n, used, nbnd);
            if ok.is_none() {
                (None, pr2, n1, u1, nbnd)
            } else {
                xan_thread_expand_params(tail(ps), n1, u1, nbnd, cons(vec![head(p), head(tail(p)), pr2], acc))
            }
        } else {
            xan_thread_expand_params(tail(ps), n, used, bnd, cons(p, acc))
        }
    }
}

/// Expand ->> pipelines in return refinements, contract clauses, and function body expressions.
pub fn xan_thread_expand_rest(rest: Val, n: Val, used: Val, bnd: Val) -> Val {
    if (pairp(rest) &&
        al_truthy(xan_arrow_sym_p(head(rest))) &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest)))) {
        let rt = head(tail(rest));
        let after = tail(tail(rest));
        let (ok, rt2, n1, u1) = if (pairp(rt) &&
        al_truthy(xan_proper_list_p(rt)) &&
        (xan_proper_list_len(rt) == 2) &&
        pairp(head(tail(rt))) &&
        (!(symbolp(head(rt)) &&
            al_truthy({
                let s0 = string_downcase(head(rt).to_string());
                ((s0 == "?") || ((s0 == "tuple") || ((s0 == "values") || ((s0 == "fn") || (s0 == "struct")))))
            })))) {
    {
        let (okp, pr2, np, up) = xan_thread_expand_expr(head(tail(rt)), n, used, map_put(bnd, sym("result"), true));
        if okp.is_none() {
            (None, pr2, np, up)
        } else {
            (true, vec![head(rt), pr2], np, up)
        }
    }
} else {
    (true, rt, n, used)
};
        if ok.is_none() {
            (None, rt2, n1, u1)
        } else if (pairp(after) && al_truthy(xan_cap_form_p(head(after))) && pairp(tail(after))) {
            let (ok2, b2, n2, u2) = xan_thread_expand_list(tail(after), n1, u1, bnd, None);
            if ok2.is_none() {
                (None, b2, n2, u2)
            } else {
                (true, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2)
            }
        } else {
            let (ok2, b2, n2, u2) = xan_thread_expand_list(after, n1, u1, bnd, None);
            if ok2.is_none() {
                (None, b2, n2, u2)
            } else {
                (true, cons(head(rest), cons(rt2, b2)), n2, u2)
            }
        }
    } else if (pairp(rest) && al_truthy(xan_cap_form_p(head(rest))) && pairp(tail(rest))) {
        let (ok, b2, n1, u1) = xan_thread_expand_list(tail(rest), n, used, bnd, None);
        if ok.is_none() {
            (None, b2, n1, u1)
        } else {
            (true, cons(head(rest), b2), n1, u1)
        }
    } else {
        xan_thread_expand_list(rest, n, used, bnd, None)
    }
}

/// Expand ->> pipelines across all top-level definitions, laws, and expressions.
pub fn xan_thread_expand_top_loop(forms: Val, n: Val, used: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xan_proper_list_p(f)) && symbolp(head(f))) {
            let hd = head(f);
            if (al_eq(hd, sym("struct")) ||
                al_eq(hd, sym("defstruct")) ||
                al_eq(hd, sym("data")) ||
                al_eq(hd, sym("type")) ||
                al_eq(hd, sym("export"))) {
                xan_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
            } else if (al_truthy(xan_def_head_p(hd)) &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                al_truthy(xan_proper_list_p(nth(2, f)))) {
                let (ok, ps2, n1, u1, bnd) = xan_thread_expand_params(nth(2, f), n, used, HashMap::new(), None);
                if ok.is_none() {
                    cons(None, ps2)
                } else {
                    let (ok2, r2, n2, u2) = xan_thread_expand_rest(tail(tail(tail(f))), n1, u1, bnd);
                    if ok2.is_none() {
                        cons(None, r2)
                    } else {
                        xan_thread_expand_top_loop(tail(forms), n2, u2, cons(cons(hd, cons(head(tail(f)), cons(ps2, r2))), acc))
                    }
                }
            } else if ((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) &&
                (xan_proper_list_len(f) >= 5) &&
                symbolp(head(tail(f))) &&
                al_truthy(xan_proper_list_p(nth(2, f)))) {
                let lbnd = if al_truthy(xan_all_symbols_p(nth(2, f))) {
                    xan_mod_bind_syms(nth(2, f), HashMap::new())
                } else {
                    HashMap::new()
                };
                let (ok1, l2, n1, u1) = xan_thread_expand_expr(nth(3, f), n, used, lbnd);
                if ok1.is_none() {
                    cons(None, l2)
                } else {
                    let (ok2, r2, n2, u2) = xan_thread_expand_expr(nth(4, f), n1, u1, lbnd);
                    if ok2.is_none() {
                        cons(None, r2)
                    } else {
                        xan_thread_expand_top_loop(tail(forms), n2, u2, cons(
                            cons(hd, cons(head(tail(f)), cons(nth(2, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))),
                            acc
                        ))
                    }
                }
            } else {
                let (ok, f2, n1, u1) = xan_thread_expand_expr(f, n, used, HashMap::new());
                if ok.is_none() {
                    cons(None, f2)
                } else {
                    xan_thread_expand_top_loop(tail(forms), n1, u1, cons(f2, acc))
                }
            }
        } else if (pairp(f) && symbolp(head(f)) && al_eq(head(f), sym("->>"))) {
            cons(None, "Malformed ->>: improper argument list")
        } else {
            xan_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
        }
    }
}

/// Hygienically desugar all ->> thread-last forms across a flattened program.
pub fn xan_expand_thread_forms(forms: Val) -> Val {
    if (!al_truthy(xan_has_thread_loop(vec![forms]))) {
        cons(true, forms)
    } else {
        let used = xan_thread_used_loop(vec![forms], HashMap::new());
        xan_thread_expand_top_loop(forms, 1, used, None)
    }
}

/// Reject invalid uniqueness prefixes like !i64 (only vec/map/typed-vecs allowed)
pub fn xan_valid_bang_type_p(sym_2: Val) -> Val {
    let s = string_downcase(sym_2.to_string());
    if ((s.len() > 0) && (al_at(s, 0) == 33)) {
        if (s.len() > 1) {
            xan_bang_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            None
        }
    } else {
        true
    }
}

/// Return true if a resolved type expression carries a top-level '!' uniqueness sigil.
pub fn xan_type_is_unique_p(ty: Val) -> Val {
    al_or(
        (if symbolp(ty) { xan_sym_bang_p(ty) } else { None }),
        || if pairp(ty) {
            (if symbolp(head(ty)) { xan_sym_bang_p(head(ty)) } else { None })
        } else {
            None
        }
    )
}

/// Construct (? inner) while collapsing nested (? (? T)) into (? T).
pub fn xan_collapse_opt_type(inner: Val) -> Val {
    if (pairp(inner) &&
        al_truthy(xan_proper_list_p(inner)) &&
        (xan_proper_list_len(inner) == 2) &&
        symbolp(head(inner)) &&
        (string_downcase(head(inner).to_string()) == "?")) {
        inner
    } else {
        vec![sym("?"), inner]
    }
}

/// Return true if any element in a list of type expressions mentions future or (future T) directly or via struct/data fields.
pub fn xan_type_list_mentions_future_p(xs: Val, smap: Val, dmap: Val, visited: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xan_type_mentions_future_p(head(xs), smap, dmap, visited)) {
        true
    } else {
        xan_type_list_mentions_future_p(tail(xs), smap, dmap, visited)
    }
}

/// Return true if any (field-name . field-type) spec mentions future or (future T) directly or transitively.
pub fn xan_fields_mention_future_p(fspecs: Val, smap: Val, dmap: Val, visited: Val) -> Val {
    if fspecs.is_none() {
        None
    } else if al_truthy(xan_type_mentions_future_p(tail(head(fspecs)), smap, dmap, visited)) {
        true
    } else {
        xan_fields_mention_future_p(tail(fspecs), smap, dmap, visited)
    }
}

/// Return true if any ADT variant field spec mentions future or (future T) directly or transitively.
pub fn xan_variants_mention_future_p(vs: Val, smap: Val, dmap: Val, visited: Val) -> Val {
    if vs.is_none() {
        None
    } else if al_truthy(xan_fields_mention_future_p(tail(head(vs)), smap, dmap, visited)) {
        true
    } else {
        xan_variants_mention_future_p(tail(vs), smap, dmap, visited)
    }
}

/// Return true if a resolved type expression mentions future or (future T) directly or through referenced struct/data fields.
pub fn xan_type_mentions_future_p(ty: Val, smap: Val, dmap: Val, visited: Val) -> Val {
    if symbolp(ty) {
        if (string_downcase(ty.to_string()) == "future") {
            true
        } else if ((!smap.is_none()) && smap.contains_key(ty) && (!visited.contains_key(ty))) {
            xan_fields_mention_future_p(al_at(smap.get(ty), 1), smap, dmap, map_put(visited, ty, true))
        } else if ((!dmap.is_none()) && dmap.contains_key(ty) && (!visited.contains_key(ty))) {
            xan_variants_mention_future_p(al_at(dmap.get(ty), 1), smap, dmap, map_put(visited, ty, true))
        } else {
            None
        }
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let s = string_downcase(hd.to_string());
        if (s == "future") {
            true
        } else if ((al_eq(hd, sym("__xan_nom")) || (s == "struct")) &&
            (xan_proper_list_len(ty) == 2) &&
            symbolp(head(tail(ty)))) {
            xan_type_mentions_future_p(head(tail(ty)), smap, dmap, visited)
        } else if ((s == "fn") &&
            ((xan_proper_list_len(ty) == 3) || (xan_proper_list_len(ty) == 4)) &&
            al_truthy(xan_proper_list_p(head(tail(ty))))) {
            al_or(
                xan_type_list_mentions_future_p(head(tail(ty)), smap, dmap, visited),
                || xan_type_mentions_future_p(nth(2, ty), smap, dmap, visited)
            )
        } else if ((!smap.is_none()) && smap.contains_key(hd)) {
            al_or(
                xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited),
                || if (!visited.contains_key(hd)) {
                    xan_fields_mention_future_p(al_at(smap.get(hd), 1), smap, dmap, map_put(visited, hd, true))
                } else {
                    None
                }
            )
        } else if ((!dmap.is_none()) && dmap.contains_key(hd)) {
            al_or(
                xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited),
                || if (!visited.contains_key(hd)) {
                    xan_variants_mention_future_p(al_at(dmap.get(hd), 1), smap, dmap, map_put(visited, hd, true))
                } else {
                    None
                }
            )
        } else {
            xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited)
        }
    } else {
        None
    }
}

/// Validate that every type argument in a parameterized type list is a well-formed type expression.
pub fn xan_type_expr_list_p(xs: Val, tmap: Val, tparams: Val, ep_set: Val, intarg: Val, allow_nom: Val, allow_val: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(xan_type_expr_p_in(head(xs), tmap, tparams, ep_set, intarg, allow_nom, allow_val)) {
            xan_type_expr_list_p(tail(xs), tmap, tparams, ep_set, intarg, allow_nom, allow_val)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check syntactic well-formedness and arity of a type expression, enforcing top-level-only '!', effect scope, and return-only (values ...).
pub fn xan_type_expr_p_in(expr: Val, tmap: Val, tparams: Val, ep_set: Val, intarg: Val, allow_nom: Val, allow_val: Val) -> Val {
    if symbolp(expr) {
        if (expr.is_none() || al_eq(expr, true)) {
            None
        } else if al_truthy(xan_sym_bang_p(expr)) {
            (if intarg.is_none() { xan_valid_bang_type_p(expr) } else { None })
        } else {
            if ((!tparams.is_none()) && tparams.contains_key(expr)) {
                true
            } else {
                al_or(
                    xan_known_prim_type_p(expr),
                    || ((!tmap.is_none()) && (tmap.contains_key(expr) && (tmap.get(expr) == 0)))
                )
            }
        }
    } else if (pairp(expr) &&
        al_truthy(xan_proper_list_p(expr)) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_eq(head(expr), true)))) {
        let hd = head(expr);
        let args = tail(expr);
        let s = string_downcase(hd.to_string());
        let n = xan_proper_list_len(args);
        if (al_truthy(allow_nom) && al_eq(hd, sym("__xan_nom"))) {
            (
                (n == 1) &&
                (
                    symbolp(head(args)) &&
                    (
                        (!head(args).is_none()) &&
                        (
                            (!(al_eq(head(args), true))) &&
                            ((!tmap.is_none()) && (tmap.contains_key(head(args)) && (tmap.get(head(args)) == 0)))
                        )
                    )
                )
            )
        } else if al_truthy(xan_sym_bang_p(hd)) {
            if (!intarg.is_none()) {
                None
            } else if (s == "!vec") {
                if (n == 1) {
                    xan_type_expr_p_in(head(args), tmap, tparams, ep_set, true, allow_nom, None)
                } else {
                    None
                }
            } else if (s == "!map") {
                if (n == 2) {
                    xan_type_expr_list_p(args, tmap, tparams, ep_set, true, allow_nom, None)
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((s == "list") || (s == "vec") || (s == "pvec") || (s == "?") || (s == "future")) {
            if (n == 1) {
                xan_type_expr_p_in(head(args), tmap, tparams, ep_set, true, allow_nom, None)
            } else {
                None
            }
        } else if ((s == "map") || (s == "pair")) {
            if (n == 2) {
                xan_type_expr_list_p(args, tmap, tparams, ep_set, true, allow_nom, None)
            } else {
                None
            }
        } else if (s == "tuple") {
            if (n >= 1) {
                xan_type_expr_list_p(args, tmap, tparams, ep_set, true, allow_nom, None)
            } else {
                None
            }
        } else if (s == "values") {
            if al_truthy(allow_val) {
                if (n >= 1) {
                    xan_type_expr_list_p(args, tmap, tparams, ep_set, true, allow_nom, None)
                } else {
                    None
                }
            } else {
                None
            }
        } else if (s == "struct") {
            (
                (n == 1) &&
                (
                    symbolp(head(args)) &&
                    (
                        (!head(args).is_none()) &&
                        (
                            (!(al_eq(head(args), true))) &&
                            (
                                (!al_truthy(xan_sym_bang_p(head(args)))) &&
                                ((!tmap.is_none()) && (tmap.contains_key(head(args)) && (tmap.get(head(args)) == 0)))
                            )
                        )
                    )
                )
            )
        } else if (s == "fn") {
            if ((n == 2) || (n == 3)) {
                if al_truthy(xan_proper_list_p(head(args))) {
                    if al_truthy(xan_type_expr_list_p(head(args), tmap, tparams, ep_set, true, allow_nom, None)) {
                        if al_truthy(xan_type_expr_p_in(head(tail(args)), tmap, tparams, ep_set, true, allow_nom, true)) {
                            (if (n == 2) { true } else { xan_valid_fn_eff_p(nth(2, args), ep_set) })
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
        } else if ((!tmap.is_none()) && tmap.contains_key(hd) && (tmap.get(hd) > 0)) {
            if (n == tmap.get(hd)) {
                xan_type_expr_list_p(args, tmap, tparams, ep_set, true, allow_nom, None)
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

/// Check whether a raw top-level syntactic type expression is well-formed (forbidding internal __xan_nom wrappers).
pub fn xan_type_expr_p(expr: Val, tmap: Val, tparams: Val, ep_set: Val, allow_val: Val) -> Val {
    xan_type_expr_p_in(expr, tmap, tparams, ep_set, None, None, allow_val)
}

/// Check whether an alias-expanded type expression is well-formed, permitting internal __xan_nom nominal wrappers.
pub fn xan_type_expr_expanded_p(expr: Val, tmap: Val, tparams: Val, ep_set: Val, allow_val: Val) -> Val {
    xan_type_expr_p_in(expr, tmap, tparams, ep_set, None, true, allow_val)
}

/// Canonicalize type expression into internal kind representation:
/// 'int | 'float | 'bool | 'null | 'str | 'sym | 'slice | 'pid | 'i64vec | 'i32vec | 'u8vec | 'f32vec | 'f64vec
/// | 'vec | (cons 'vec ek) | 'pvec | (cons 'pvec ek) | 'map | (cons 'map (cons kk vk))
/// | 'pair | (cons 'pair (cons ak bk)) | 'fn | (cons 'fn (cons aks rk))
/// | (cons 'fn-eff (cons eff-list (cons aks rk))) | (cons 'opt inner)
/// | (cons 'tuple elem-ks) | (cons 'values slot-ks)
/// | 'list | (cons 'list elem-k) | (cons 'struct (cons sname args))
/// | (cons 'data (cons dname args)) | (cons 'tparam sym) | 'any
/// Canonicalize a list of type argument expressions into internal semantic kinds with intarg context.
pub fn xan_type_kind_list_in(xs: Val, smap: Val, dmap: Val, tp_bind: Val, intarg: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let k = xan_type_kind_in(head(xs), smap, dmap, tp_bind, intarg);
        if k.is_none() {
            cons(None, None)
        } else {
            xan_type_kind_list_in(tail(xs), smap, dmap, tp_bind, intarg, cons(k, acc))
        }
    }
}

/// Canonicalize a validated type expression into internal kind representation while enforcing top-level-only '!'.
pub fn xan_type_kind_in(expr: Val, smap: Val, dmap: Val, tp_bind: Val, intarg: Val) -> Val {
    if expr.is_none() {
        None
    } else if symbolp(expr) {
        if ((!tp_bind.is_none()) && tp_bind.contains_key(expr)) {
            tp_bind.get(expr)
        } else if al_truthy(xan_sym_bang_p(expr)) {
            if (al_truthy(intarg) || (!al_truthy(xan_valid_bang_type_p(expr)))) {
                None
            } else {
                let s = xan_unbang_type_str(expr);
                if (s == "i64-vec") {
                    sym("i64vec")
                } else if (s == "i32-vec") {
                    sym("i32vec")
                } else if (s == "u8-vec") {
                    sym("u8vec")
                } else if (s == "f32-vec") {
                    sym("f32vec")
                } else if (s == "f64-vec") {
                    sym("f64vec")
                } else if (s == "vec") {
                    sym("vec")
                } else if (s == "map") {
                    sym("map")
                } else {
                    None
                }
            }
        } else {
            let s = string_downcase(expr.to_string());
            if ((s == "i64") || (s == "int") || (s == "fixnum")) {
                sym("int")
            } else if ((s == "f64") || (s == "float")) {
                sym("float")
            } else if ((s == "bool") || (s == "boolean")) {
                sym("bool")
            } else if ((s == "str") || (s == "string")) {
                sym("str")
            } else if ((s == "sym") || (s == "symbol")) {
                sym("sym")
            } else if (s == "slice") {
                sym("slice")
            } else if (s == "pid") {
                sym("pid")
            } else if (s == "i64-vec") {
                sym("i64vec")
            } else if (s == "i32-vec") {
                sym("i32vec")
            } else if (s == "u8-vec") {
                sym("u8vec")
            } else if (s == "f32-vec") {
                sym("f32vec")
            } else if (s == "f64-vec") {
                sym("f64vec")
            } else if ((s == "vec") || (s == "vector")) {
                sym("vec")
            } else if (s == "pvec") {
                sym("pvec")
            } else if (s == "map") {
                sym("map")
            } else if (s == "list") {
                sym("list")
            } else if (s == "pair") {
                sym("pair")
            } else if ((s == "fn") || (s == "function")) {
                sym("fn")
            } else if ((s == "any") || (s == "val")) {
                sym("any")
            } else if (s == "future") {
                None
            } else if ((!smap.is_none()) &&
                smap.contains_key(expr) &&
                (xan_proper_list_len(al_at(smap.get(expr), 0)) == 0)) {
                cons(sym("struct"), cons(expr, None))
            } else if ((!dmap.is_none()) &&
                dmap.contains_key(expr) &&
                (xan_proper_list_len(al_at(dmap.get(expr), 0)) == 0)) {
                cons(sym("data"), cons(expr, None))
            } else {
                None
            }
        }
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        let s = string_downcase(hd.to_string());
        let n = xan_proper_list_len(args);
        if (al_eq(hd, sym("__xan_nom")) && (n == 1) && symbolp(head(args))) {
            let nm = head(args);
            if ((!smap.is_none()) &&
                smap.contains_key(nm) &&
                (xan_proper_list_len(al_at(smap.get(nm), 0)) == 0)) {
                cons(sym("struct"), cons(nm, None))
            } else if ((!dmap.is_none()) &&
                dmap.contains_key(nm) &&
                (xan_proper_list_len(al_at(dmap.get(nm), 0)) == 0)) {
                cons(sym("data"), cons(nm, None))
            } else {
                None
            }
        } else if al_truthy(xan_sym_bang_p(hd)) {
            if (!intarg.is_none()) {
                None
            } else if ((s == "!vec") && (n == 1)) {
                let ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, true);
                if ek.is_none() {
                    None
                } else {
                    cons(sym("vec"), ek)
                }
            } else if ((s == "!map") && (n == 2)) {
                let kk = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, true);
                let vk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, true);
                if (kk.is_none() || vk.is_none()) {
                    None
                } else {
                    cons(sym("map"), cons(kk, vk))
                }
            } else {
                None
            }
        } else if ((s == "?") && (n == 1)) {
            let ik = xan_type_kind_in(head(args), smap, dmap, tp_bind, true);
            if ik.is_none() {
                None
            } else if (pairp(ik) && al_eq(head(ik), sym("opt"))) {
                ik
            } else {
                cons(sym("opt"), ik)
            }
        } else if ((s == "tuple") && (n >= 1)) {
            let kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, true, None);
            if head(kr).is_none() {
                None
            } else {
                cons(sym("tuple"), tail(kr))
            }
        } else if ((s == "values") && (n >= 1)) {
            let kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, true, None);
            if head(kr).is_none() {
                None
            } else {
                cons(sym("values"), tail(kr))
            }
        } else if (s == "future") {
            None
        } else if ((s == "list") && (n == 1)) {
            let ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, true);
            if ek.is_none() {
                None
            } else {
                cons(sym("list"), ek)
            }
        } else if ((s == "vec") && (n == 1)) {
            let ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, true);
            if ek.is_none() {
                None
            } else {
                cons(sym("vec"), ek)
            }
        } else if ((s == "pvec") && (n == 1)) {
            let ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, true);
            if ek.is_none() {
                None
            } else {
                cons(sym("pvec"), ek)
            }
        } else if ((s == "map") && (n == 2)) {
            let kk = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, true);
            let vk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, true);
            if (kk.is_none() || vk.is_none()) {
                None
            } else {
                cons(sym("map"), cons(kk, vk))
            }
        } else if ((s == "pair") && (n == 2)) {
            let ak = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, true);
            let bk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, true);
            if (ak.is_none() || bk.is_none()) {
                None
            } else {
                cons(sym("pair"), cons(ak, bk))
            }
        } else if ((s == "fn") && ((n == 2) || (n == 3)) && al_truthy(xan_proper_list_p(head(args)))) {
            let akr = xan_type_kind_list_in(head(args), smap, dmap, tp_bind, true, None);
            let rk = xan_type_kind_in(head(tail(args)), smap, dmap, tp_bind, true);
            if (head(akr).is_none() || rk.is_none()) {
                None
            } else {
                let enorm = (if (n == 3) { xan_norm_fn_eff(nth(2, args)) } else { None });
                if enorm.is_none() {
                    cons(sym("fn"), cons(tail(akr), rk))
                } else {
                    cons(sym("fn-eff"), cons(enorm, cons(tail(akr), rk)))
                }
            }
        } else if ((s == "struct") &&
            (n == 1) &&
            symbolp(head(args)) &&
            (!smap.is_none()) &&
            smap.contains_key(head(args)) &&
            (xan_proper_list_len(al_at(smap.get(head(args)), 0)) == 0)) {
            cons(sym("struct"), cons(head(args), None))
        } else if ((!smap.is_none()) &&
            smap.contains_key(hd) &&
            (n > 0) &&
            (n == xan_proper_list_len(al_at(smap.get(hd), 0)))) {
            let kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, true, None);
            if head(kr).is_none() {
                None
            } else {
                cons(sym("struct"), cons(hd, tail(kr)))
            }
        } else if ((!dmap.is_none()) &&
            dmap.contains_key(hd) &&
            (n > 0) &&
            (n == xan_proper_list_len(al_at(dmap.get(hd), 0)))) {
            let kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, true, None);
            if head(kr).is_none() {
                None
            } else {
                cons(sym("data"), cons(hd, tail(kr)))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Canonicalize a validated top-level syntactic type expression into the verifier's internal kind representation.
pub fn xan_type_kind(expr: Val, smap: Val, dmap: Val, tp_bind: Val) -> Val {
    xan_type_kind_in(expr, smap, dmap, tp_bind, None)
}

/// Return true if a semantic kind represents any tagged vector type ('vec or (vec . elem)), excluding pvec.
pub fn xan_vec_kind_p(k: Val) -> Val {
    (al_eq(k, sym("vec")) || (pairp(k) && al_eq(head(k), sym("vec"))))
}

/// Return true if a semantic kind represents any list type ('list, 'empty-list, or (list . elem)).
pub fn xan_list_kind_p(k: Val) -> Val {
    (
        al_eq(k, sym("list")) ||
        (al_eq(k, sym("empty-list")) || (pairp(k) && al_eq(head(k), sym("list"))))
    )
}

/// Return true if a semantic kind represents a nullable (? T) type.
pub fn xan_opt_kind_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("opt")))
}

/// Return true if a semantic kind represents a fixed-arity (tuple T1 ... TN) type.
pub fn xan_tuple_kind_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("tuple")))
}

/// Return true if a semantic kind represents a multi-value (values T1 ... TN) return type.
pub fn xan_values_kind_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("values")))
}

/// Return true if any semantic kind in a list is 'any or nests 'any inside a compound type.
pub fn xan_kind_has_any_list_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(xan_kind_has_any_p(head(ks))) {
        true
    } else {
        xan_kind_has_any_list_p(tail(ks))
    }
}

/// Return true if a semantic kind is 'any or nests 'any inside a container, pair, fn, opt, tuple, values, struct, or data kind.
pub fn xan_kind_has_any_p(k: Val) -> Val {
    if al_eq(k, sym("any")) {
        true
    } else if (!pairp(k)) {
        None
    } else {
        let tag = head(k);
        if (al_eq(tag, sym("list")) ||
            al_eq(tag, sym("vec")) ||
            al_eq(tag, sym("pvec")) ||
            al_eq(tag, sym("opt"))) {
            xan_kind_has_any_p(tail(k))
        } else if (al_eq(tag, sym("tuple")) || al_eq(tag, sym("values"))) {
            xan_kind_has_any_list_p(tail(k))
        } else if (al_eq(tag, sym("map")) || al_eq(tag, sym("pair"))) {
            al_or(xan_kind_has_any_p(head(tail(k))), || xan_kind_has_any_p(tail(tail(k))))
        } else if al_eq(tag, sym("fn")) {
            al_or(xan_kind_has_any_list_p(head(tail(k))), || xan_kind_has_any_p(tail(tail(k))))
        } else if al_eq(tag, sym("fn-eff")) {
            al_or(xan_kind_has_any_list_p(head(tail(tail(k)))), || xan_kind_has_any_p(tail(tail(tail(k)))))
        } else if (al_eq(tag, sym("struct")) || al_eq(tag, sym("data"))) {
            xan_kind_has_any_list_p(tail(tail(k)))
        } else {
            None
        }
    }
}

/// Pointwise strict semantic kind compatibility over two equal-length lists of kinds.
pub fn xan_kind_list_compat_p(as_: Val, es: Val) -> Val {
    if (as_.is_none() && es.is_none()) {
        true
    } else if (as_.is_none() || es.is_none()) {
        None
    } else if al_truthy(xan_kind_compat_p(head(as_), head(es))) {
        xan_kind_list_compat_p(tail(as_), tail(es))
    } else {
        None
    }
}

/// Check strict semantic kind compatibility (rejecting any/nested-any, supporting null, (? T), (tuple ...), (values ...), and pure->eff fn).
pub fn xan_kind_compat_p(actual: Val, expected: Val) -> Val {
    if (al_truthy(xan_kind_has_any_p(expected)) || al_truthy(xan_kind_has_any_p(actual))) {
        None
    } else if (actual == expected) {
        true
    } else if (al_eq(actual, sym("empty-list")) && al_truthy(xan_list_kind_p(expected))) {
        true
    } else if (al_eq(actual, sym("null")) &&
        (al_eq(expected, sym("bool")) ||
            al_truthy(xan_list_kind_p(expected)) ||
            al_truthy(xan_opt_kind_p(expected)))) {
        true
    } else if (al_truthy(xan_opt_kind_p(expected)) && al_truthy(xan_opt_kind_p(actual))) {
        xan_kind_compat_p(tail(actual), tail(expected))
    } else if (al_truthy(xan_opt_kind_p(expected)) && (!al_truthy(xan_opt_kind_p(actual)))) {
        xan_kind_compat_p(actual, tail(expected))
    } else if (al_truthy(xan_tuple_kind_p(actual)) && al_truthy(xan_tuple_kind_p(expected))) {
        xan_kind_list_compat_p(tail(actual), tail(expected))
    } else if (al_truthy(xan_values_kind_p(actual)) && al_truthy(xan_values_kind_p(expected))) {
        xan_kind_list_compat_p(tail(actual), tail(expected))
    } else if (al_truthy(xan_values_kind_p(actual)) && (xan_proper_list_len(tail(actual)) == 1)) {
        xan_kind_compat_p(head(tail(actual)), expected)
    } else if (al_truthy(xan_values_kind_p(expected)) && (xan_proper_list_len(tail(expected)) == 1)) {
        xan_kind_compat_p(actual, head(tail(expected)))
    } else if (pairp(actual) &&
        al_eq(head(actual), sym("fn")) &&
        pairp(expected) &&
        al_eq(head(expected), sym("fn-eff"))) {
        (tail(actual) == tail(tail(expected)))
    } else {
        None
    }
}

/// True for an unvalidated (utd . K) kind.
pub fn xan_utd_p(k: Val) -> Val {
    (pairp(k) && al_eq(head(k), sym("utd")))
}

/// Strip a top-level unvalidated wrapper, leaving validated kinds unchanged.
pub fn xan_strip_utd(k: Val) -> Val {
    if al_truthy(xan_utd_p(k)) {
        tail(k)
    } else {
        k
    }
}

/// Kind of a value read from an unchecked position; opaque type parameters and 'any are left unchanged.
pub fn xan_utd_kind(k: Val) -> Val {
    if (k.is_none() || al_eq(k, sym("any")) || al_truthy(xan_utd_p(k))) {
        k
    } else if (pairp(k) && al_eq(head(k), sym("tparam"))) {
        k
    } else {
        cons(sym("utd"), k)
    }
}

/// True for an unvalidated int, which may hold a BigInt, a float, nil or any other value at runtime.
pub fn xan_utd_int_p(k: Val) -> Val {
    (if al_truthy(xan_utd_p(k)) { al_eq(tail(k), sym("int")) } else { None })
}

/// True for a canonical bool, literal nil, or unvalidated bool, usable only in truthiness positions.
pub fn xan_boolish_kind_p(k: Val) -> Val {
    if al_eq(k, sym("bool")) {
        true
    } else {
        if al_eq(k, sym("null")) {
            true
        } else {
            (if al_truthy(xan_utd_p(k)) { al_eq(tail(k), sym("bool")) } else { None })
        }
    }
}

/// True for bool or nullable (? bool), neither of which is canonicalized at runtime entry/field boundaries (V-04).
pub fn xan_bool_or_opt_bool_p(k: Val) -> Val {
    if al_eq(k, sym("bool")) {
        true
    } else {
        (if al_truthy(xan_opt_kind_p(k)) { al_eq(tail(k), sym("bool")) } else { None })
    }
}

/// Unwrap a 1-arg (values T) kind to T while leaving multi-value (values T1 T2 ...) and non-values kinds intact.
pub fn xan_unwrap_single_val(k: Val) -> Val {
    if (al_truthy(xan_values_kind_p(k)) && (xan_proper_list_len(tail(k)) == 1)) {
        head(tail(k))
    } else {
        k
    }
}

/// True for a multi-value (values T1 T2 ...) kind with 2 or more slots.
pub fn xan_multi_values_kind_p(k: Val) -> Val {
    (if al_truthy(xan_values_kind_p(k)) { (xan_proper_list_len(tail(k)) >= 2) } else { None })
}

/// Pointwise runtime-guarded kind compatibility across equal-length lists of slot kinds.
pub fn xan_kind_guard_list_compat_p(as_: Val, es: Val, allow_bool: Val) -> Val {
    if (as_.is_none() && es.is_none()) {
        true
    } else if (as_.is_none() || es.is_none()) {
        None
    } else if al_truthy(xan_kind_guard_compat_p(head(as_), head(es), allow_bool)) {
        xan_kind_guard_list_compat_p(tail(as_), tail(es), allow_bool)
    } else {
        None
    }
}

/// Kind compatibility at a runtime-checked boundary (call arg, ctor/updater field, result): the guard re-validates
/// the top-level shape, so (utd . K) passes where K is expected; unvalidated bool/(? bool) pass only with allow-bool,
/// and unvalidated tuples or non-bool values into (? T) fail closed to prevent V-01/V-02/V-05 laundering.
pub fn xan_kind_guard_compat_p(actual: Val, expected: Val, allow_bool: Val) -> Val {
    if al_truthy(xan_kind_compat_p(actual, expected)) {
        true
    } else if (al_truthy(xan_values_kind_p(actual)) && al_truthy(xan_values_kind_p(expected))) {
        xan_kind_guard_list_compat_p(tail(actual), tail(expected), allow_bool)
    } else if (al_truthy(xan_values_kind_p(actual)) && (xan_proper_list_len(tail(actual)) == 1)) {
        xan_kind_guard_compat_p(head(tail(actual)), expected, allow_bool)
    } else if (al_truthy(xan_values_kind_p(expected)) && (xan_proper_list_len(tail(expected)) == 1)) {
        xan_kind_guard_compat_p(actual, head(tail(expected)), allow_bool)
    } else if (al_truthy(xan_utd_p(actual)) && (!al_truthy(xan_utd_p(expected)))) {
        let inner = tail(actual);
        if al_truthy(xan_tuple_kind_p(inner)) {
            None
        } else if al_truthy(xan_opt_kind_p(expected)) {
            if al_truthy(allow_bool) {
                if al_eq(tail(expected), sym("bool")) {
                    if al_eq(inner, sym("bool")) {
                        true
                    } else {
                        (if al_truthy(xan_opt_kind_p(inner)) { al_eq(tail(inner), sym("bool")) } else { None })
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            if al_truthy((if al_truthy(allow_bool) { allow_bool } else { (!(al_eq(inner, sym("bool")))) })) {
                xan_kind_compat_p(inner, expected)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// First pass: collect type arities (tmap: sym -> arity) and raw type aliases (amap: sym -> (vec tparams target)),
/// rejecting case-insensitive duplicate type names across struct, data, and type declarations.
pub fn xan_collect_type_arities(forms: Val, tmap: Val, amap: Val, anames: Val, seen_low: Val) -> Val {
    if forms.is_none() {
        cons(true, vec![tmap, amap, reverse(anames)])
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xan_proper_list_p(f)) && symbolp(head(f))) {
            let hd = head(f);
            if (al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct")) || al_eq(hd, sym("data"))) {
                if (xan_proper_list_len(f) < 2) {
                    cons(None, concat("Malformed ", hd.to_string(), " declaration"))
                } else {
                    let hdr = xan_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        xan_err_cat("Malformed header in ", hd.to_string())
                    } else {
                        let tn = head(hdr);
                        let tps = tail(hdr);
                        let tlow = string_downcase(tn.to_string());
                        let ar = xan_proper_list_len(tps);
                        if (al_truthy(xan_sym_bang_p(tn)) ||
                            al_truthy(xan_has_slash_p(tn.to_string())) ||
                            al_truthy(xan_reserved_op_p(tn)) ||
                            al_truthy(xan_builtin_type_name_p(tlow))) {
                            cons(None, concat("Cannot redefine reserved type/op '", tn.to_string(), "'"))
                        } else if (tmap.contains_key(tn) || seen_low.contains_key(tlow)) {
                            cons(None, concat("Duplicate type declaration '", tn.to_string(), "'"))
                        } else {
                            xan_let_ok((_tc(xan_validate_tparams(tps, concat(hd.to_string(), " ", tn.to_string()))))(), xan_collect_type_arities(tail(forms), map_put(tmap, tn, ar), amap, anames, map_put(seen_low, tlow, true)))
                        }
                    }
                }
            } else if al_eq(hd, sym("type")) {
                if (!(xan_proper_list_len(f) == 3)) {
                    cons(None, "Malformed type alias declaration")
                } else {
                    let hdr = xan_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        cons(None, "Malformed header in type alias")
                    } else {
                        let tn = head(hdr);
                        let tps = tail(hdr);
                        let tlow = string_downcase(tn.to_string());
                        let ar = xan_proper_list_len(tps);
                        if (al_truthy(xan_sym_bang_p(tn)) ||
                            al_truthy(xan_has_slash_p(tn.to_string())) ||
                            al_truthy(xan_reserved_op_p(tn)) ||
                            al_truthy(xan_builtin_type_name_p(tlow))) {
                            cons(None, concat("Cannot redefine reserved type/op '", tn.to_string(), "'"))
                        } else if (tmap.contains_key(tn) || seen_low.contains_key(tlow)) {
                            cons(None, concat("Duplicate type declaration '", tn.to_string(), "'"))
                        } else {
                            xan_let_ok((_tc(xan_validate_tparams(tps, concat("type ", tn.to_string()))))(), xan_collect_type_arities(tail(forms), map_put(tmap, tn, ar), map_put(amap, tn, vec![tps, nth(2, f)]), cons(tn, anames), map_put(seen_low, tlow, true)))
                        }
                    }
                }
            } else {
                xan_collect_type_arities(tail(forms), tmap, amap, anames, seen_low)
            }
        } else {
            xan_collect_type_arities(tail(forms), tmap, amap, anames, seen_low)
        }
    }
}

/// Tail-recursively count AST nodes in a type expression up to a cap to prevent exponential alias blowup.
pub fn xan_type_node_count_loop(stk: Val, cnt: Val, cap: Val) -> Val {
    if (cnt > cap) {
        cnt
    } else if stk.is_none() {
        cnt
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e) {
            xan_type_node_count_loop(cons(head(e), cons(tail(e), rem)), al_wrap((cnt + 1)), cap)
        } else {
            xan_type_node_count_loop(rem, al_wrap((cnt + 1)), cap)
        }
    }
}

/// Return true if a type expression stays within the 2048-node expansion size bound.
pub fn xan_type_size_ok_p(ty: Val) -> Val {
    (xan_type_node_count_loop(vec![ty], 0, 2048) <= 2048)
}

/// Substitute formal type parameters across a list of type expressions.
pub fn xan_subst_type_list(xs: Val, subst: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xan_subst_type_list(tail(xs), subst, cons(xan_subst_type(head(xs), subst), acc))
    }
}

/// Capture-avoiding substitution of type parameter bindings into a normalized alias target expression.
pub fn xan_subst_type(ty: Val, subst: Val) -> Val {
    if symbolp(ty) {
        al_map_get_or(subst, ty, ty)
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let hs = string_downcase(hd.to_string());
        let n = xan_proper_list_len(ty);
        if (al_eq(hd, sym("__xan_nom")) || (hs == "struct")) {
            ty
        } else if ((hs == "?") && (n == 2)) {
            xan_collapse_opt_type(xan_subst_type(head(tail(ty)), subst))
        } else if ((hs == "fn") && ((n == 3) || (n == 4)) && al_truthy(xan_proper_list_p(head(tail(ty))))) {
            let ps = xan_subst_type_list(head(tail(ty)), subst, None);
            let rt = xan_subst_type(nth(2, ty), subst);
            if (n == 4) {
                vec![sym("fn"), ps, rt, nth(3, ty)]
            } else {
                vec![sym("fn"), ps, rt]
            }
        } else {
            cons(hd, xan_subst_type_list(tail(ty), subst, None))
        }
    } else {
        ty
    }
}

/// Normalize a list of type argument expressions against the alias DAG during cycle detection.
pub fn xan_norm_type_expr_list(xs: Val, tmap: Val, amap: Val, tp_set: Val, visiting: Val, norm_map: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, cons(reverse(acc), norm_map))
    } else {
        xan_let_ok((r(xan_norm_type_expr(head(xs), tmap, amap, tp_set, visiting, norm_map)))(), xan_norm_type_expr_list(tail(xs), tmap, amap, tp_set, visiting, tail(r), cons(head(r), acc)))
    }
}

/// Expand all type alias references within a type expression while detecting alias cycles via DFS,
/// wrapping 0-arity nominal struct/data references in (__xan_nom S) so outer type parameters never capture them.
pub fn xan_norm_type_expr(ty: Val, tmap: Val, amap: Val, tp_set: Val, visiting: Val, norm_map: Val) -> Val {
    if symbolp(ty) {
        if ((!tp_set.is_none()) && tp_set.contains_key(ty)) {
            cons(true, cons(ty, norm_map))
        } else if amap.contains_key(ty) {
            xan_let_ok((nm1(xan_norm_one_alias(ty, tmap, amap, visiting, norm_map)))(), {
                let narec = nm1.get(ty);
                let atps = al_at(narec, 0);
                let anorm = al_at(narec, 1);
                if (!atps.is_none()) {
                    cons(
                        None,
                        concat("Type alias '", ty.to_string(), "' expects ", xan_proper_list_len(atps).to_string(), " type argument(s)")
                    )
                } else {
                    cons(true, cons(anorm, nm1))
                }
            })
        } else if ((!tmap.is_none()) && tmap.contains_key(ty) && (tmap.get(ty) == 0)) {
            cons(true, cons(vec![sym("__xan_nom"), ty], norm_map))
        } else {
            cons(true, cons(ty, norm_map))
        }
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let hs = string_downcase(hd.to_string());
        let args = tail(ty);
        let n = xan_proper_list_len(ty);
        if ((hs == "?") && (n == 2)) {
            xan_let_ok((ir(xan_norm_type_expr(head(args), tmap, amap, tp_set, visiting, norm_map)))(), cons(true, cons(xan_collapse_opt_type(head(ir)), tail(ir))))
        } else if ((hs == "fn") && ((n == 3) || (n == 4)) && al_truthy(xan_proper_list_p(head(args)))) {
            xan_let_ok((pr(xan_norm_type_expr_list(head(args), tmap, amap, tp_set, visiting, norm_map, None)))(rr(xan_norm_type_expr(head(tail(args)), tmap, amap, tp_set, visiting, tail(pr)))), cons(
                true,
                cons(
                    if (n == 4) {
                        vec![sym("fn"), head(pr), head(rr), nth(3, ty)]
                    } else {
                        vec![sym("fn"), head(pr), head(rr)]
                    },
                    tail(rr)
                )
            ))
        } else if ((hs == "struct") && (n == 2) && symbolp(head(args))) {
            xan_let_ok((sr(xan_norm_type_expr(head(args), tmap, amap, None, visiting, norm_map)))(), {
                let sraw = head(sr);
                let sarg = if (pairp(sraw) && (xan_proper_list_len(sraw) == 2) && al_eq(head(sraw), sym("__xan_nom"))) {
                    head(tail(sraw))
                } else {
                    sraw
                };
                cons(true, cons(vec![sym("struct"), sarg], tail(sr)))
            })
        } else if amap.contains_key(hd) {
            xan_let_ok((nm1(xan_norm_one_alias(hd, tmap, amap, visiting, norm_map)))(ar(xan_norm_type_expr_list(args, tmap, amap, tp_set, visiting, nm1, None))), {
                let exp_args = head(ar);
                let nm2 = tail(ar);
                let narec = nm2.get(hd);
                let atps = al_at(narec, 0);
                let anorm = al_at(narec, 1);
                if (!(xan_proper_list_len(exp_args) == xan_proper_list_len(atps))) {
                    cons(None, concat("Type alias '", hd.to_string(), "' arity mismatch"))
                } else {
                    let inst = xan_subst_type(anorm, xan_bind_tparams(atps, exp_args, HashMap::new()));
                    if (!al_truthy(xan_type_size_ok_p(inst))) {
                        cons(None, concat("Type alias expansion size limit exceeded for '", hd.to_string(), "'"))
                    } else {
                        cons(true, cons(inst, nm2))
                    }
                }
            })
        } else {
            xan_let_ok((ar(xan_norm_type_expr_list(args, tmap, amap, tp_set, visiting, norm_map, None)))(), cons(true, cons(cons(hd, head(ar)), tail(ar))))
        }
    } else {
        cons(true, cons(ty, norm_map))
    }
}

/// Normalize one type alias via memoized DFS, rejecting direct, mutual, parameterized, and nested cycles.
pub fn xan_norm_one_alias(an: Val, tmap: Val, amap: Val, visiting: Val, norm_map: Val) -> Val {
    if visiting.contains_key(an) {
        cons(None, concat("Cyclic type alias involving '", an.to_string(), "'"))
    } else if norm_map.contains_key(an) {
        cons(true, norm_map)
    } else {
        let arec = amap.get(an);
        let tps = al_at(arec, 0);
        let target = al_at(arec, 1);
        let tp_set = xan_mod_bind_syms(tps, HashMap::new());
        xan_let_ok((er(xan_norm_type_expr(target, tmap, amap, tp_set, map_put(visiting, an, true), norm_map)))(), {
            let ntgt = head(er);
            let nm1 = tail(er);
            if (!al_truthy(xan_type_size_ok_p(ntgt))) {
                cons(None, concat("Type alias expansion size limit exceeded for '", an.to_string(), "'"))
            } else if (!(al_truthy(xan_type_expr_expanded_p(ntgt, tmap, tp_set, None, true)))) {
                cons(
                    None,
                    concat("Invalid expanded target type in type alias '", an.to_string(), "': ", ntgt.to_string())
                )
            } else {
                cons(true, map_put(nm1, an, vec![tps, ntgt]))
            }
        })
    }
}

/// Verify syntactic well-formedness and arity of every declared type alias target before DAG normalization.
pub fn xan_check_alias_targets(anames: Val, tmap: Val, amap: Val) -> Val {
    if anames.is_none() {
        cons(true, None)
    } else {
        let an = head(anames);
        let arec = amap.get(an);
        let tps = al_at(arec, 0);
        let target = al_at(arec, 1);
        let tp_set = xan_mod_bind_syms(tps, HashMap::new());
        if (!(al_truthy(xan_type_expr_p(target, tmap, tp_set, None, true)))) {
            cons(None, concat("Invalid target type in type alias '", an.to_string(), "': ", target.to_string()))
        } else {
            xan_check_alias_targets(tail(anames), tmap, amap)
        }
    }
}

/// Normalize all declared type aliases into an alias-free DAG map, rejecting any cycle.
pub fn xan_norm_all_aliases(anames: Val, tmap: Val, amap: Val, norm_map: Val) -> Val {
    if anames.is_none() {
        cons(true, norm_map)
    } else {
        xan_let_ok((nm1(xan_norm_one_alias(head(anames), tmap, amap, HashMap::new(), norm_map)))(), xan_norm_all_aliases(tail(anames), tmap, amap, nm1))
    }
}

/// Validate all type alias targets, reject all cycles, and return the normalized alias-expansion map.
pub fn xan_validate_and_norm_aliases(anames: Val, tmap: Val, amap: Val) -> Val {
    if anames.is_none() {
        cons(true, HashMap::new())
    } else {
        xan_let_ok((_chk(xan_check_alias_targets(anames, tmap, amap)))(), xan_norm_all_aliases(anames, tmap, amap, HashMap::new()))
    }
}

/// Expand normalized type aliases across a list of type expressions.
pub fn xan_expand_type_list(xs: Val, norm_amap: Val, tp_set: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_expand_type(head(xs), norm_amap, tp_set)))(), xan_expand_type_list(tail(xs), norm_amap, tp_set, cons(r, acc)))
    }
}

/// Expand all normalized type aliases in a type expression with capture-avoiding substitution and size cap.
pub fn xan_expand_type(ty: Val, norm_amap: Val, tp_set: Val) -> Val {
    if symbolp(ty) {
        if ((!tp_set.is_none()) && tp_set.contains_key(ty)) {
            cons(true, ty)
        } else if norm_amap.contains_key(ty) {
            let narec = norm_amap.get(ty);
            let atps = al_at(narec, 0);
            let anorm = al_at(narec, 1);
            if (!atps.is_none()) {
                cons(
                    None,
                    concat("Type alias '", ty.to_string(), "' expects ", xan_proper_list_len(atps).to_string(), " type argument(s)")
                )
            } else {
                cons(true, anorm)
            }
        } else {
            cons(true, ty)
        }
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let hs = string_downcase(hd.to_string());
        let args = tail(ty);
        let n = xan_proper_list_len(ty);
        if al_eq(hd, sym("__xan_nom")) {
            cons(true, ty)
        } else if ((hs == "?") && (n == 2)) {
            xan_let_ok((ir(xan_expand_type(head(args), norm_amap, tp_set)))(), cons(true, xan_collapse_opt_type(ir)))
        } else if ((hs == "fn") && ((n == 3) || (n == 4)) && al_truthy(xan_proper_list_p(head(args)))) {
            xan_let_ok((pr(xan_expand_type_list(head(args), norm_amap, tp_set, None)))(rr(xan_expand_type(head(tail(args)), norm_amap, tp_set))), cons(true, (if (n == 4) { vec![sym("fn"), pr, rr, nth(3, ty)] } else { vec![sym("fn"), pr, rr] })))
        } else if ((hs == "struct") && (n == 2) && symbolp(head(args))) {
            xan_let_ok((sr(xan_expand_type(head(args), norm_amap, None)))(), {
                let sarg = if (pairp(sr) && (xan_proper_list_len(sr) == 2) && al_eq(head(sr), sym("__xan_nom"))) {
                    head(tail(sr))
                } else {
                    sr
                };
                cons(true, vec![sym("struct"), sarg])
            })
        } else if norm_amap.contains_key(hd) {
            xan_let_ok((exp_args(xan_expand_type_list(args, norm_amap, tp_set, None)))(), {
                let narec = norm_amap.get(hd);
                let atps = al_at(narec, 0);
                let anorm = al_at(narec, 1);
                if (!(xan_proper_list_len(exp_args) == xan_proper_list_len(atps))) {
                    cons(None, concat("Type alias '", hd.to_string(), "' arity mismatch"))
                } else {
                    let inst = xan_subst_type(anorm, xan_bind_tparams(atps, exp_args, HashMap::new()));
                    if (!al_truthy(xan_type_size_ok_p(inst))) {
                        cons(None, concat("Type alias expansion size limit exceeded for '", hd.to_string(), "'"))
                    } else {
                        cons(true, inst)
                    }
                }
            })
        } else {
            xan_let_ok((exp_args(xan_expand_type_list(args, norm_amap, tp_set, None)))(), cons(true, cons(hd, exp_args)))
        }
    } else {
        cons(true, ty)
    }
}

/// Validate a raw value-position type expression (forbidding top-level (values ...)), expand aliases, and re-validate.
pub fn xan_resolve_type_expr(ty: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val) -> Val {
    if (!(al_truthy(xan_type_expr_p(ty, tmap, tp_set, ep_set, None)))) {
        cons(None, concat("Invalid type in ", ctx, ": ", ty.to_string()))
    } else {
        xan_let_ok((exp(xan_expand_type(ty, norm_amap, tp_set)))(), if (!(al_truthy(xan_type_expr_expanded_p(exp, tmap, tp_set, ep_set, None)))) {
            cons(None, concat("Invalid expanded type in ", ctx, ": ", exp.to_string()))
        } else {
            cons(true, exp)
        })
    }
}

/// Validate a raw return-position type expression (permitting top-level (values ...)), expand aliases, and re-validate.
pub fn xan_resolve_ret_type_expr(ty: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val) -> Val {
    if (!(al_truthy(xan_type_expr_p(ty, tmap, tp_set, ep_set, true)))) {
        cons(None, concat("Invalid return type in ", ctx, ": ", ty.to_string()))
    } else {
        xan_let_ok((exp(xan_expand_type(ty, norm_amap, tp_set)))(), if (!(al_truthy(xan_type_expr_expanded_p(exp, tmap, tp_set, ep_set, true)))) {
            cons(None, concat("Invalid expanded return type in ", ctx, ": ", exp.to_string()))
        } else {
            cons(true, exp)
        })
    }
}

/// Verify that a list of binder/parameter/type-param symbols contains only valid, non-duplicate identifiers.
pub fn xan_check_unique_syms(syms: Val, seen: Val, ctx: Val) -> Val {
    if syms.is_none() {
        cons(true, None)
    } else {
        let s = head(syms);
        if ((!symbolp(s)) || s.is_none() || al_eq(s, true)) {
            cons(None, concat("Invalid binder in ", ctx, ": ", s.to_string()))
        } else if seen.contains_key(s) {
            cons(None, concat("Duplicate binder '", s.to_string(), "' in ", ctx))
        } else {
            xan_check_unique_syms(tail(syms), map_put(seen, s, true), ctx)
        }
    }
}

/// Parse and validate (name type) field specifications for a struct or ADT variant, expanding type aliases.
pub fn xan_parse_field_specs(fs: Val, tmap: Val, norm_amap: Val, tp_set: Val, ctx: Val, seen: Val, acc: Val) -> Val {
    if fs.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(fs);
        if (!(pairp(f) &&
            (xan_proper_list_len(f) == 2) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (!(al_eq(head(f), true))))) {
            xan_err_cat("Malformed field spec in ", ctx)
        } else {
            let fnm = head(f);
            let fty = head(tail(f));
            if seen.contains_key(fnm) {
                cons(None, concat("Duplicate field '", fnm.to_string(), "' in ", ctx))
            } else {
                xan_let_ok((ef(xan_resolve_type_expr(fty, tmap, norm_amap, tp_set, None, ctx)))(), xan_parse_field_specs(tail(fs), tmap, norm_amap, tp_set, ctx, map_put(seen, fnm, true), cons(cons(fnm, ef), acc)))
            }
        }
    }
}

/// Parse ADT variant declarations, checking uniqueness, builtin shadowing, and alias-expanded field types.
pub fn xan_parse_data_variants(dname: Val, vs: Val, tmap: Val, norm_amap: Val, tp_set: Val, vmap: Val, acc: Val) -> Val {
    if vs.is_none() {
        cons(true, cons(reverse(acc), vmap))
    } else {
        let v = head(vs);
        if (symbolp(v) && (!v.is_none()) && (!(al_eq(v, true)))) {
            if al_truthy(xan_reserved_op_p(v)) {
                cons(None, concat("Data variant cannot shadow builtin '", v.to_string(), "'"))
            } else if vmap.contains_key(v) {
                cons(None, concat("Duplicate data variant '", v.to_string(), "'"))
            } else {
                let vrec = vec![dname, v, None];
                xan_parse_data_variants(dname, tail(vs), tmap, norm_amap, tp_set, map_put(vmap, v, vrec), cons(cons(v, None), acc))
            }
        } else if (pairp(v) &&
            al_truthy(xan_proper_list_p(v)) &&
            symbolp(head(v)) &&
            (!head(v).is_none()) &&
            (!(al_eq(head(v), true)))) {
            let vn = head(v);
            if al_truthy(xan_reserved_op_p(vn)) {
                cons(None, concat("Data variant cannot shadow builtin '", vn.to_string(), "'"))
            } else if vmap.contains_key(vn) {
                cons(None, concat("Duplicate data variant '", vn.to_string(), "'"))
            } else {
                xan_let_ok((fr(xan_parse_field_specs(tail(v), tmap, norm_amap, tp_set, concat("variant ", vn.to_string()), HashMap::new(), None)))(), {
                    let vrec = vec![dname, vn, fr];
                    xan_parse_data_variants(dname, tail(vs), tmap, norm_amap, tp_set, map_put(vmap, vn, vrec), cons(cons(vn, fr), acc))
                })
            }
        } else {
            xan_err_cat("Malformed variant in data ", dname.to_string())
        }
    }
}

/// Detect cyclic struct definitions (struct A -> struct B -> struct A), respecting bound type parameters and __xan_nom refs.
pub fn xan_type_struct_refs(ty: Val, smap: Val, tp_set: Val, acc: Val) -> Val {
    if symbolp(ty) {
        if ((tp_set.is_none() || (!tp_set.contains_key(ty))) && smap.contains_key(ty)) {
            cons(ty, acc)
        } else {
            acc
        }
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty))) {
        let hd = head(ty);
        if (symbolp(hd) && (al_eq(hd, sym("__xan_nom")) || (string_downcase(hd.to_string()) == "struct"))) {
            xan_type_struct_refs_list(tail(ty), smap, None, acc)
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "fn") &&
            ((xan_proper_list_len(ty) == 3) || (xan_proper_list_len(ty) == 4)) &&
            al_truthy(xan_proper_list_p(head(tail(ty))))) {
            xan_type_struct_refs(nth(2, ty), smap, tp_set, xan_type_struct_refs_list(head(tail(ty)), smap, tp_set, acc))
        } else {
            let acc1 = (if (symbolp(hd) && smap.contains_key(hd)) { cons(hd, acc) } else { acc });
            xan_type_struct_refs_list(tail(ty), smap, tp_set, acc1)
        }
    } else {
        acc
    }
}

/// Collect struct names referenced across a list of type expressions for cycle detection.
pub fn xan_type_struct_refs_list(xs: Val, smap: Val, tp_set: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xan_type_struct_refs_list(tail(xs), smap, tp_set, xan_type_struct_refs(head(xs), smap, tp_set, acc))
    }
}

/// Collect all struct names referenced in a struct's field types.
pub fn xan_struct_fields_refs(fields: Val, smap: Val, tp_set: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else {
        xan_struct_fields_refs(tail(fields), smap, tp_set, xan_type_struct_refs(tail(head(fields)), smap, tp_set, acc))
    }
}

/// DFS cycle detector rejecting mutually recursive or self-referential struct definitions.
pub fn xan_check_struct_cycle_dfs(sn: Val, smap: Val, visiting: Val, visited: Val) -> Val {
    if visiting.contains_key(sn) {
        cons(None, concat("Cyclic struct definition involving '", sn.to_string(), "'"))
    } else if visited.contains_key(sn) {
        cons(true, visited)
    } else {
        let srec = smap.get(sn);
        let tp_set = xan_mod_bind_syms(al_at(srec, 0), HashMap::new());
        let refs = xan_struct_fields_refs(al_at(srec, 1), smap, tp_set, None);
        xan_check_struct_cycle_refs(refs, smap, map_put(visiting, sn, true), visited, sn)
    }
}

/// Traverse outgoing struct-type reference edges during struct cycle DFS.
pub fn xan_check_struct_cycle_refs(refs: Val, smap: Val, visiting: Val, visited: Val, cur: Val) -> Val {
    if refs.is_none() {
        cons(true, map_put(visited, cur, true))
    } else {
        xan_let_ok((r(xan_check_struct_cycle_dfs(head(refs), smap, visiting, visited)))(), xan_check_struct_cycle_refs(tail(refs), smap, visiting, r, cur))
    }
}

/// Verify that no struct definition in the program participates in a value-type cycle.
pub fn xan_check_all_struct_cycles(snames: Val, smap: Val, visited: Val) -> Val {
    if snames.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_check_struct_cycle_dfs(head(snames), smap, HashMap::new(), visited)))(), xan_check_all_struct_cycles(tail(snames), smap, r))
    }
}

/// Parse parameters (with optional inline type and inline refinement predicate), expanding type aliases.
/// Returns (cons t (vec pnames ptypes has-typed inline-reqs))
pub fn xan_parse_params(ps: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, seen: Val, names: Val, types: Val, has_t: Val, reqs: Val) -> Val {
    if ps.is_none() {
        cons(true, vec![reverse(names), reverse(types), has_t, reverse(reqs)])
    } else if (!pairp(ps)) {
        xan_err_cat("Malformed parameter list in ", ctx)
    } else {
        let p = head(ps);
        if symbolp(p) {
            if (p.is_none() || al_eq(p, true)) {
                xan_err_cat("Invalid parameter name in ", ctx)
            } else if seen.contains_key(p) {
                cons(None, concat("Duplicate parameter '", p.to_string(), "' in ", ctx))
            } else {
                xan_parse_params(tail(ps), tmap, norm_amap, tp_set, ep_set, ctx, map_put(seen, p, true), cons(p, names), cons(None, types), has_t, reqs)
            }
        } else if (pairp(p) &&
            ((xan_proper_list_len(p) == 2) || (xan_proper_list_len(p) == 3)) &&
            symbolp(head(p)) &&
            (!head(p).is_none()) &&
            (!(al_eq(head(p), true)))) {
            let pn = head(p);
            let pt = head(tail(p));
            if seen.contains_key(pn) {
                cons(None, concat("Duplicate parameter '", pn.to_string(), "' in ", ctx))
            } else {
                xan_let_ok((ept(xan_resolve_type_expr(pt, tmap, norm_amap, tp_set, ep_set, ctx)))(), {
                    let nreqs = (if (xan_proper_list_len(p) == 3) { cons(nth(2, p), reqs) } else { reqs });
                    xan_parse_params(tail(ps), tmap, norm_amap, tp_set, ep_set, ctx, map_put(seen, pn, true), cons(pn, names), cons(ept, types), true, nreqs)
                })
            }
        } else {
            xan_err_cat("Malformed parameter spec in ", ctx)
        }
    }
}

/// Resolve annotations now, retaining them on binders for the symbolic RHS check.
pub fn xan_norm_let_binds(binds: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, acc: Val) -> Val {
    if binds.is_none() {
        cons(true, reverse(acc))
    } else if (!pairp(binds)) {
        xan_err_cat("Malformed let bindings in ", ctx)
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xan_proper_list_len(b) == 2)) { xan_let_lhs_parts(head(b)) } else { None });
        if lp.is_none() {
            xan_err_cat("Malformed let binding in ", ctx)
        } else {
            xan_let_ok((nlhs(
                if symbolp(head(b)) {
                    cons(true, head(lp))
                } else {
                    xan_let_ok((ty(xan_resolve_type_expr(tail(lp), tmap, norm_amap, tp_set, ep_set, ctx)))(), cons(true, vec![head(lp), ty]))
                }
            ))(nrhs(xan_norm_let_expr(head(tail(b)), tmap, norm_amap, tp_set, ep_set, ctx))), xan_norm_let_binds(tail(binds), tmap, norm_amap, tp_set, ep_set, ctx, cons(vec![nlhs, nrhs], acc)))
        }
    }
}

/// Resolve annotations on typed let/let*/par-let bindings across a list of expressions.
pub fn xan_norm_let_list(xs: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_norm_let_expr(head(xs), tmap, norm_amap, tp_set, ep_set, ctx)))(), xan_norm_let_list(tail(xs), tmap, norm_amap, tp_set, ep_set, ctx, cons(r, acc)))
    }
}

/// Resolve annotations on typed let bindings inside cond clauses.
pub fn xan_norm_let_cond(cls: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl))) {
            xan_let_ok((r(xan_norm_let_list(cl, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), xan_norm_let_cond(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(r, acc)))
        } else {
            xan_norm_let_cond(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))
        }
    }
}

/// Resolve annotations on typed let bindings inside case clause bodies while preserving literal keys.
pub fn xan_norm_let_case(cls: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl)) && pairp(tail(cl))) {
            xan_let_ok((r(xan_norm_let_list(tail(cl), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), xan_norm_let_case(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cons(head(cl), r), acc)))
        } else {
            xan_norm_let_case(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))
        }
    }
}

/// Resolve annotations on typed let bindings inside match :when guards and clause bodies while preserving patterns.
pub fn xan_norm_let_match(cls: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        let sr = xan_split_match_clause(cl);
        if (al_at(sr, 0)).is_none() {
            xan_norm_let_match(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))
        } else {
            xan_let_ok((ng(
                if al_truthy(al_at(sr, 2)) {
                    xan_norm_let_expr(al_at(sr, 3), tmap, norm_amap, tp_set, ep_set, ctx)
                } else {
                    cons(true, None)
                }
            ))(nb(xan_norm_let_list(al_at(sr, 4), tmap, norm_amap, tp_set, ep_set, ctx, None))), {
                let ncl = if al_truthy(al_at(sr, 2)) {
                    cons(al_at(sr, 1), cons(sym(":when"), cons(ng, nb)))
                } else {
                    cons(al_at(sr, 1), nb)
                };
                xan_norm_let_match(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(ncl, acc))
            })
        }
    }
}

/// Recursively resolve typed let/let*/par-let binding annotations in an expression, skipping quotes/patterns.
pub fn xan_norm_let_expr(expr: Val, tmap: Val, norm_amap: Val, tp_set: Val, ep_set: Val, ctx: Val) -> Val {
    if (!(pairp(expr) && al_truthy(xan_proper_list_p(expr)))) {
        cons(true, expr)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xan_norm_let_list(expr, tmap, norm_amap, tp_set, ep_set, ctx, None)
        } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            cons(true, expr)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) && pairp(args)) {
            xan_let_ok((nb(xan_norm_let_binds(head(args), tmap, norm_amap, tp_set, ep_set, ctx, None)))(nbody(xan_norm_let_list(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(true, cons(hd, cons(nb, nbody))))
        } else if ((al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) && pairp(args) && pairp(tail(args))) {
            xan_let_ok((np(xan_norm_let_expr(head(tail(args)), tmap, norm_amap, tp_set, ep_set, ctx)))(nbody(xan_norm_let_list(tail(tail(args)), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(true, cons(hd, cons(head(args), cons(np, nbody)))))
        } else if (al_eq(hd, sym("cond")) && pairp(args)) {
            xan_let_ok((nc(xan_norm_let_cond(args, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(true, cons(hd, nc)))
        } else if (al_eq(hd, sym("case")) && pairp(args)) {
            xan_let_ok((ns(xan_norm_let_expr(head(args), tmap, norm_amap, tp_set, ep_set, ctx)))(nc(xan_norm_let_case(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(true, cons(hd, cons(ns, nc))))
        } else if (al_eq(hd, sym("match")) && pairp(args)) {
            xan_let_ok((ns(xan_norm_let_expr(head(args), tmap, norm_amap, tp_set, ep_set, ctx)))(nc(xan_norm_let_match(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(true, cons(hd, cons(ns, nc))))
        } else if (al_eq(hd, sym("lambda")) && pairp(args)) {
            if (pairp(tail(args)) && al_truthy(xan_arrow_sym_p(head(tail(args)))) && pairp(tail(tail(args)))) {
                xan_let_ok((nbody(xan_norm_let_list(tail(tail(tail(args))), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(true, cons(hd, cons(head(args), cons(head(tail(args)), cons(nth(2, args), nbody))))))
            } else {
                xan_let_ok((nbody(xan_norm_let_list(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(true, cons(hd, cons(head(args), nbody))))
            }
        } else {
            xan_let_ok((na(xan_norm_let_list(args, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(true, cons(hd, na)))
        }
    }
}

/// Parse contract clauses (requires / ensures / decreases) before function body
pub fn xan_parse_clauses(rest: Val, reqs: Val, ens: Val, decs: Val) -> Val {
    if rest.is_none() {
        vec![reverse(reqs), reverse(ens), reverse(decs), None]
    } else {
        let f = head(rest);
        if (pairp(f) && al_truthy(xan_proper_list_p(f)) && symbolp(head(f))) {
            if al_eq(head(f), sym("requires")) {
                xan_parse_clauses(tail(rest), xan_rev_append(tail(f), reqs), ens, decs)
            } else if al_eq(head(f), sym("ensures")) {
                xan_parse_clauses(tail(rest), reqs, xan_rev_append(tail(f), ens), decs)
            } else if al_eq(head(f), sym("decreases")) {
                xan_parse_clauses(tail(rest), reqs, ens, xan_rev_append(tail(f), decs))
            } else {
                vec![reverse(reqs), reverse(ens), reverse(decs), rest]
            }
        } else {
            vec![reverse(reqs), reverse(ens), reverse(decs), rest]
        }
    }
}

/// Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` symbol occur
/// anywhere in a form, call heads included (quote and __xa_vec_lit subforms skipped)?
pub fn xan_cc_ret_mentions_result_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if (string_downcase(e.to_string()) == "result") {
                true
            } else {
                xan_cc_ret_mentions_result_loop(rem)
            }
        } else if pairp(e) {
            let hd = head(e);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xan_cc_ret_mentions_result_loop(rem)
            } else {
                xan_cc_ret_mentions_result_loop(cons(head(e), cons(tail(e), rem)))
            }
        } else {
            xan_cc_ret_mentions_result_loop(rem)
        }
    }
}

/// Mirror of the compiler's xa-ret-pred-head-p (second return-spec item starts with a refinement predicate).
pub fn xan_cc_ret_pred_head_p(p0: Val) -> Val {
    if pairp(p0) {
        if symbolp(head(p0)) {
            {
                let s = string_downcase(head(p0).to_string());
                (
                    (s == "=") ||
                    (
                        (s == "<") ||
                        (
                            (s == ">") ||
                            (
                                (s == "<=") ||
                                (
                                    (s == ">=") ||
                                    (
                                        (s == "fx=") ||
                                        (
                                            (s == "fx<") ||
                                            (
                                                (s == "fx>") ||
                                                (
                                                    (s == "fx<=") ||
                                                    (
                                                        (s == "fx>=") ||
                                                        (
                                                            (s == "f64=") ||
                                                            (
                                                                (s == "f64<") ||
                                                                (
                                                                    (s == "f64>") ||
                                                                    (
                                                                        (s == "and") ||
                                                                        (
                                                                            (s == "or") ||
                                                                            (
                                                                                (s == "not") ||
                                                                                (
                                                                                    (s == "eq") ||
                                                                                    (
                                                                                        (s == "equal") ||
                                                                                        (
                                                                                            (s == "null") ||
                                                                                            (
                                                                                                (s == "pairp") ||
                                                                                                (
                                                                                                    (s == "vecp") ||
                                                                                                    (
                                                                                                        (s == "pvecp") ||
                                                                                                        ((s == "mapp") || ((s == "numberp") || ((s == "stringp") || (s == "symbolp"))))
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Decide exactly like the compiler's return splitter whether `(T0 P0)` is a refinement (type T0 plus runtime
/// ensures P0), so no contract the compiler emits is dropped (e.g. `(list (fail result))`, V-03).
pub fn xan_cc_ret_split_p(rawret: Val, tmap: Val, tp_set: Val) -> Val {
    if (!(pairp(rawret) && (xan_proper_list_len(rawret) == 2) && pairp(head(tail(rawret))))) {
        None
    } else {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        let ment = if (!tp_set.contains_key(sym("result"))) {
            xan_cc_ret_mentions_result_loop(vec![p0])
        } else {
            None
        };
        if (!symbolp(t0)) {
            true
        } else {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                None
            } else if ((!tmap.is_none()) && tmap.contains_key(t0)) {
                if (tmap.get(t0) > 0) {
                    ment
                } else {
                    true
                }
            } else if ((ts == "list") || (ts == "vec") || (ts == "pvec") || (ts == "!vec") || (ts == "future")) {
                (if al_truthy(ment) { ment } else { xan_cc_ret_pred_head_p(p0) })
            } else {
                true
            }
        }
    }
}

/// Parse a plain or polymorphic def/defun/def-/defun-local form ->
/// (cons t (vec nm pnames ptypes ret-ty cap-mode cap-spec reqs ens decs body fn-tparams fn-eparams))
pub fn xan_parse_defun(f: Val, tmap: Val, norm_amap: Val) -> Val {
    if (xan_proper_list_len(f) < 4) {
        cons(None, "Malformed def/defun form")
    } else {
        let hdr = xan_parse_def_header(head(tail(f)));
        let ps = nth(2, f);
        if hdr.is_none() {
            cons(None, "Invalid function header")
        } else if al_truthy(xan_reserved_op_p(head(hdr))) {
            cons(None, concat("Cannot redefine builtin/special op '", head(hdr).to_string(), "'"))
        } else if (!al_truthy(xan_proper_list_p(ps))) {
            xan_err_cat("Malformed parameter list in ", head(hdr).to_string())
        } else {
            let nm = head(hdr);
            let raw_ps = tail(hdr);
            xan_let_ok((sp(xan_split_def_params(raw_ps, concat("function ", nm.to_string()))))(), {
                let tps = head(sp);
                let eps = tail(sp);
                let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                let ep_set = xan_mod_bind_syms(eps, HashMap::new());
                xan_let_ok((pv(xan_parse_params(ps, tmap, norm_amap, tp_set, ep_set, nm.to_string(), HashMap::new(), None, None, None, None)))(), {
                    let pnames = al_at(pv, 0);
                    let ptypes = al_at(pv, 1);
                    let ireqs = al_at(pv, 3);
                    let rest0 = tail(tail(tail(f)));
                    let has_ret = if pairp(rest0) {
                        (if al_truthy(xan_arrow_sym_p(head(rest0))) { pairp(tail(rest0)) } else { None })
                    } else {
                        None
                    };
                    let ret_spec = (if al_truthy(has_ret) { head(tail(rest0)) } else { None });
                    let ret_is_ref = (if al_truthy(has_ret) { xan_cc_ret_split_p(ret_spec, tmap, tp_set) } else { None });
                    let raw_ret_ty = if al_truthy(has_ret) {
                        (if al_truthy(ret_is_ref) { head(ret_spec) } else { ret_spec })
                    } else {
                        None
                    };
                    let iens = (if al_truthy(ret_is_ref) { vec![head(tail(ret_spec))] } else { None });
                    xan_let_ok((_amb(
                        if (al_truthy(ret_is_ref) && al_truthy(xan_type_expr_p(ret_spec, tmap, tp_set, ep_set, true))) {
                            cons(
                                None,
                                concat("Ambiguous return spec in ", nm.to_string(), ": the compiler treats it as a refinement because it mentions `result`", " (rename the `result`/`Result` type or alias)")
                            )
                        } else {
                            cons(true, None)
                        }
                    ))(
                        ret_ty(
                            if al_truthy(has_ret) {
                                xan_resolve_ret_type_expr(raw_ret_ty, tmap, norm_amap, tp_set, ep_set, concat("return type of ", nm.to_string()))
                            } else {
                                cons(true, None)
                            }
                        )
                    ), {
                        let rest1 = (if al_truthy(has_ret) { tail(tail(rest0)) } else { rest0 });
                        let has_cap = if pairp(rest1) {
                            (if al_truthy(xan_cap_form_p(head(rest1))) { pairp(tail(rest1)) } else { None })
                        } else {
                            None
                        };
                        let cinfo = if al_truthy(has_cap) {
                            xan_parse_fn_cap_spec(head(rest1), ep_set)
                        } else {
                            vec![sym("pure"), None, ""]
                        };
                        if (!(al_at(cinfo, 1)).is_none()) {
                            cons(None, al_at(cinfo, 1))
                        } else {
                            let rest2 = (if al_truthy(has_cap) { tail(rest1) } else { rest1 });
                            let clv = xan_parse_clauses(rest2, reverse(ireqs), reverse(iens), None);
                            let reqs = al_at(clv, 0);
                            let ens = al_at(clv, 1);
                            let decs = al_at(clv, 2);
                            let body = al_at(clv, 3);
                            if body.is_none() {
                                cons(None, concat("Empty function body in ", nm.to_string()))
                            } else {
                                xan_let_ok((reqs1(xan_norm_let_list(reqs, tmap, norm_amap, tp_set, ep_set, nm.to_string(), None)))(
                                    ens1(xan_norm_let_list(ens, tmap, norm_amap, tp_set, ep_set, nm.to_string(), None)),
                                    decs1(xan_norm_let_list(decs, tmap, norm_amap, tp_set, ep_set, nm.to_string(), None)),
                                    body1(xan_norm_let_list(body, tmap, norm_amap, tp_set, ep_set, nm.to_string(), None))
                                ), cons(
                                    true,
                                    vec![
                                        nm,
                                        pnames,
                                        ptypes,
                                        ret_ty,
                                        al_at(cinfo, 0),
                                        al_at(cinfo, 2),
                                        reqs1,
                                        ens1,
                                        decs1,
                                        body1,
                                        tps,
                                        eps
                                    ]
                                ))
                            }
                        }
                    })
                })
            })
        }
    }
}

/// Collect all declarations: structs, datas, defuns, laws
/// Returns (cons t (vec smap snames dmap vmap defuns dmap-fns laws effects allowed))
/// Generate module-flattened constructor aliases (mod__make-S) when a struct name contains '__'.
pub fn xan_struct_make_syms_loop(nstr: Val, i: Val, n: Val, acc: Val) -> Val {
    if (al_wrap((i + 1)) >= n) {
        acc
    } else if ((al_at(nstr, i) == 95) && (al_at(nstr, al_wrap((i + 1))) == 95)) {
        let cand = string_to_symbol(concat((&nstr[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "__make-", (&nstr[al_wrap((i + 2))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)));
        xan_struct_make_syms_loop(nstr, al_wrap((i + 1)), n, cons(cand, acc))
    } else {
        xan_struct_make_syms_loop(nstr, al_wrap((i + 1)), n, acc)
    }
}

/// Return all valid make-S constructor symbol spellings for a struct (plain and module-flattened).
pub fn xan_struct_make_syms(sn: Val) -> Val {
    let nstr = string_downcase(sn.to_string());
    let mk1 = string_to_symbol(concat("make-", nstr));
    cons(mk1, xan_struct_make_syms_loop(nstr, 0, nstr.len(), None))
}

/// Collect generated accessor (S-f) and functional updater (S-with-f) symbols for a struct's fields.
pub fn xan_struct_field_op_syms(nstr: Val, fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let fn_ = string_downcase(head(head(fields)).to_string());
        xan_struct_field_op_syms(nstr, tail(fields), cons(
            string_to_symbol(concat(nstr, "-with-", fn_)),
            cons(string_to_symbol(concat(nstr, "-", fn_)), acc)
        ))
    }
}

/// Collect all auto-generated predicate, constructor, accessor, and updater symbols for a struct.
pub fn xan_struct_op_syms(sn: Val, fields: Val) -> Val {
    let nstr = string_downcase(sn.to_string());
    let mks = xan_struct_make_syms(sn);
    let pr = string_to_symbol(concat(nstr, "-p"));
    xan_append_fast(cons(pr, mks), xan_struct_field_op_syms(nstr, fields, None))
}

/// Collect generated field accessor (V-f) symbols for one ADT variant.
pub fn xan_data_var_field_op_syms(vstr: Val, fspecs: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        reverse(acc)
    } else {
        let fn_ = string_downcase(head(head(fspecs)).to_string());
        xan_data_var_field_op_syms(vstr, tail(fspecs), cons(string_to_symbol(concat(vstr, "-", fn_)), acc))
    }
}

/// Collect constructor, predicate, and field-accessor symbols for all variants of an ADT.
pub fn xan_data_var_op_syms(vars: Val, acc: Val) -> Val {
    if vars.is_none() {
        acc
    } else {
        let v = head(vars);
        let vn = head(v);
        let vstr = string_downcase(vn.to_string());
        let fops = xan_data_var_field_op_syms(vstr, tail(v), None);
        xan_data_var_op_syms(tail(vars), xan_append_fast(acc, cons(vn, cons(string_to_symbol(concat(vstr, "-p")), fops))))
    }
}

/// Collect all auto-generated predicate, constructor, and accessor symbols for a data declaration.
pub fn xan_data_op_syms(dname: Val, vars: Val) -> Val {
    cons(
        string_to_symbol(concat(string_downcase(dname.to_string()), "-p")),
        xan_data_var_op_syms(vars, None)
    )
}

/// Reserve generated struct/ADT operator symbols, failing closed on builtin or user-definition collisions.
pub fn xan_claim_op_syms(ops: Val, used: Val, allowed: Val, ctx: Val) -> Val {
    if ops.is_none() {
        cons(true, cons(used, allowed))
    } else {
        let op = head(ops);
        if al_truthy(xan_reserved_op_p(op)) {
            cons(
                None,
                concat("Name collision in ", ctx, ": generated op '", op.to_string(), "' collides with reserved/builtin op")
            )
        } else if used.contains_key(op) {
            cons(
                None,
                concat("Name collision in ", ctx, ": generated op '", op.to_string(), "' collides with existing definition")
            )
        } else {
            xan_claim_op_syms(tail(ops), map_put(used, op, true), map_put(allowed, op, true), ctx)
        }
    }
}

/// Collect and validate all top-level struct, data, type, defun, and law declarations and check struct acyclicity.
pub fn xan_collect_decls(forms: Val, tmap: Val, norm_amap: Val, smap: Val, snames: Val, dmap: Val, vmap: Val, defuns: Val, fnmap: Val, laws: Val, effects: Val, allowed: Val, used: Val) -> Val {
    if forms.is_none() {
        xan_let_ok((cr(xan_check_all_struct_cycles(reverse(snames), smap, HashMap::new())))(), cons(
            true,
            vec![smap, reverse(snames), dmap, vmap, reverse(defuns), fnmap, reverse(laws), effects, allowed]
        ))
    } else {
        let f = head(forms);
        if ((!pairp(f)) || (!al_truthy(xan_proper_list_p(f))) || (!symbolp(head(f)))) {
            cons(None, "Unsupported non-list top-level form in verified program")
        } else {
            let hd = head(f);
            if (al_eq(hd, sym("struct")) || al_eq(hd, sym("defstruct"))) {
                let hdr = xan_parse_type_header(head(tail(f)));
                let sn = head(hdr);
                let tps = tail(hdr);
                let tchk = xan_validate_tparams(tps, concat("struct ", sn.to_string()));
                if (smap.contains_key(sn) || dmap.contains_key(sn)) {
                    cons(None, concat("Duplicate type definition '", sn.to_string(), "'"))
                } else if head(tchk).is_none() {
                    tchk
                } else {
                    let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                    xan_let_ok((fr(xan_parse_field_specs(tail(tail(f)), tmap, norm_amap, tp_set, concat("struct ", sn.to_string()), HashMap::new(), None)))(cl(xan_claim_op_syms(xan_struct_op_syms(sn, fr), used, allowed, concat("struct ", sn.to_string())))), {
                        let srec = vec![tps, fr];
                        xan_collect_decls(tail(forms), tmap, norm_amap, map_put(smap, sn, srec), cons(sn, snames), dmap, vmap, defuns, fnmap, laws, effects, tail(cl), head(cl))
                    })
                }
            } else if al_eq(hd, sym("data")) {
                let hdr = xan_parse_type_header(head(tail(f)));
                let dn = head(hdr);
                let tps = tail(hdr);
                let tchk = xan_validate_tparams(tps, concat("data ", dn.to_string()));
                if (smap.contains_key(dn) || dmap.contains_key(dn)) {
                    cons(None, concat("Duplicate type definition '", dn.to_string(), "'"))
                } else if head(tchk).is_none() {
                    tchk
                } else {
                    let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                    xan_let_ok((vr(xan_parse_data_variants(dn, tail(tail(f)), tmap, norm_amap, tp_set, vmap, None)))(), {
                        let vlist = head(vr);
                        let vmap1 = tail(vr);
                        let drec = vec![tps, vlist];
                        if vlist.is_none() {
                            cons(None, concat("Data type '", dn.to_string(), "' must have at least one variant"))
                        } else {
                            xan_let_ok((cl(xan_claim_op_syms(xan_data_op_syms(dn, vlist), used, allowed, concat("data ", dn.to_string()))))(), xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, map_put(dmap, dn, drec), vmap1, defuns, fnmap, laws, effects, tail(cl), head(cl)))
                        }
                    })
                }
            } else if al_eq(hd, sym("type")) {
                xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used)
            } else if al_truthy(xan_def_head_p(hd)) {
                xan_let_ok((d(xan_parse_defun(f, tmap, norm_amap)))(), {
                    let nm = al_at(d, 0);
                    let cap_mode = al_at(d, 4);
                    if (fnmap.contains_key(nm) || used.contains_key(nm)) {
                        cons(
                            None,
                            concat("Name collision: function '", nm.to_string(), "' collides with existing function or struct/data op")
                        )
                    } else if (al_eq(cap_mode, sym("effect")) &&
                        ((!(al_at(d, 6)).is_none()) || (!(al_at(d, 7)).is_none()) || (!(al_at(d, 8)).is_none()))) {
                        cons(
                            None,
                            concat("Verification error in ", nm.to_string(), ": effectful function cannot have requires/ensures/decreases contracts")
                        )
                    } else {
                        let eff1 = (if al_eq(cap_mode, sym("effect")) { map_put(effects, nm, al_at(d, 5)) } else { effects });
                        let all1 = (if al_eq(cap_mode, sym("pure")) { map_put(allowed, nm, true) } else { allowed });
                        xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, cons(d, defuns), map_put(fnmap, nm, d), laws, eff1, all1, map_put(used, nm, true))
                    }
                })
            } else if (al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) {
                if (!al_truthy(xan_law_form_valid_p(f))) {
                    cons(None, "Malformed law/verify-theorem form")
                } else {
                    let lctx = concat("law ", head(tail(f)).to_string());
                    xan_let_ok((vchk(xan_check_unique_syms(nth(2, f), HashMap::new(), lctx)))(
                        nlhs(xan_norm_let_expr(nth(3, f), tmap, norm_amap, HashMap::new(), HashMap::new(), lctx)),
                        nrhs(xan_norm_let_expr(nth(4, f), tmap, norm_amap, HashMap::new(), HashMap::new(), lctx))
                    ), {
                        let nf = vec![head(f), head(tail(f)), nth(2, f), nlhs, nrhs];
                        xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, cons(nf, laws), effects, allowed, used)
                    })
                }
            } else if al_eq(hd, sym("export")) {
                xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used)
            } else {
                cons(None, concat("Unsupported top-level form (", hd.to_string(), ") in verified program"))
            }
        }
    }
}

/// Static Purity + Lexical Shadowing + Duplicate Binder + Match Exhaustiveness Auditor
/// Validate match pattern structure, arities, and (or ...) branch consistency while detecting duplicate binders.
pub fn xan_pat_collect_vars(pat: Val, vmap: Val, smap: Val, seen: Val, ctx: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        cons(true, seen)
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) || (vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            cons(true, seen)
        } else if seen.contains_key(pat) {
            cons(None, concat("Match error: duplicate pattern variable '", pat.to_string(), "' in ", ctx))
        } else {
            cons(true, map_put(seen, pat, true))
        }
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            cons(true, seen)
        } else if al_eq(hd, sym("or")) {
            if tail(pat).is_none() {
                xan_err_cat("Match error: empty (or) pattern in ", ctx)
            } else {
                xan_pat_check_or_alts(tail(pat), vmap, smap, seen, ctx, None)
            }
        } else if al_eq(hd, sym("cons")) {
            if (!(xan_proper_list_len(tail(pat)) == 2)) {
                xan_err_cat("Match error: cons pattern expects 2 args in ", ctx)
            } else {
                xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
            }
        } else if vmap.contains_key(hd) {
            let nf = xan_proper_list_len(al_at(vmap.get(hd), 2));
            if (!(xan_proper_list_len(tail(pat)) == nf)) {
                cons(
                    None,
                    concat("Match error: variant '", hd.to_string(), "' expects ", nf.to_string(), " fields in ", ctx)
                )
            } else {
                xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
            }
        } else if smap.contains_key(hd) {
            let nf = xan_proper_list_len(al_at(smap.get(hd), 1));
            if (!(xan_proper_list_len(tail(pat)) == nf)) {
                cons(
                    None,
                    concat("Match error: struct '", hd.to_string(), "' expects ", nf.to_string(), " fields in ", ctx)
                )
            } else {
                xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
            }
        } else {
            cons(None, concat("Match error: unknown pattern constructor '", hd.to_string(), "' in ", ctx))
        }
    } else {
        xan_err_cat("Match error: invalid pattern in ", ctx)
    }
}

/// Validate a sequence of nested match sub-patterns while accumulating bound variables.
pub fn xan_pat_collect_vars_list(ps: Val, vmap: Val, smap: Val, seen: Val, ctx: Val) -> Val {
    if ps.is_none() {
        cons(true, seen)
    } else {
        xan_let_ok((r(xan_pat_collect_vars(head(ps), vmap, smap, seen, ctx)))(), xan_pat_collect_vars_list(tail(ps), vmap, smap, r, ctx))
    }
}

/// Check that every key in a list is present in a comparison map.
pub fn xan_map_same_keys_loop<K, V>(ks: Vec<K>, m2: HashMap<K, V>) -> bool {
    xan_list_all_p((|x| {
        m2.contains_key(x)
    }), ks)
}

/// Extract the list of variables bound by a match pattern (excluding wildcards, literals, and nullary ADTs).
pub fn xan_pat_var_list(pat: Val, vmap: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) || (vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            acc
        } else {
            cons(pat, acc)
        }
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && symbolp(head(pat))) {
        if (al_eq(head(pat), sym("quote")) ||
            al_eq(head(pat), sym("__xa_vec_lit")) ||
            al_eq(head(pat), sym("__xan_float"))) {
            acc
        } else if al_eq(head(pat), sym("or")) {
            if pairp(tail(pat)) {
                xan_pat_var_list(head(tail(pat)), vmap, acc)
            } else {
                acc
            }
        } else {
            xan_pat_var_list_loop(tail(pat), vmap, acc)
        }
    } else {
        acc
    }
}

/// Collect pattern-bound variables across a list of sub-patterns.
pub fn xan_pat_var_list_loop(ps: Val, vmap: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        xan_pat_var_list_loop(tail(ps), vmap, xan_pat_var_list(head(ps), vmap, acc))
    }
}

/// Verify that every branch of an (or ...) pattern binds the exact same set of pattern variables.
pub fn xan_pat_check_or_alts(alts: Val, vmap: Val, smap: Val, outer_seen: Val, ctx: Val, ref_info: Val) -> Val {
    if alts.is_none() {
        cons(true, (if ref_info.is_none() { outer_seen } else { tail(ref_info) }))
    } else {
        xan_let_ok((r(xan_pat_collect_vars(head(alts), vmap, smap, outer_seen, ctx)))(), {
            let alt_vars = xan_pat_var_list(head(alts), vmap, None);
            let alt_map = r;
            if ref_info.is_none() {
                xan_pat_check_or_alts(tail(alts), vmap, smap, outer_seen, ctx, cons(alt_vars, alt_map))
            } else {
                let ref_vars = head(ref_info);
                let ref_map = tail(ref_info);
                if (al_truthy(xan_map_same_keys_loop(ref_vars, alt_map)) &&
                    al_truthy(xan_map_same_keys_loop(alt_vars, ref_map))) {
                    xan_pat_check_or_alts(tail(alts), vmap, smap, outer_seen, ctx, ref_info)
                } else {
                    cons(None, concat("Match error: (or ...) alternatives bind different variables in ", ctx))
                }
            }
        })
    }
}

/// Return true if a match pattern always succeeds (wildcard or a variable that is not a nullary ADT constructor).
pub fn xan_pat_irrefutable_p(pat: Val, vmap: Val) -> Val {
    if al_eq(pat, sym("_")) {
        true
    } else if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        (!(vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()))
    } else {
        None
    }
}

/// Return the owning ADT name if a pattern matches a declared ADT constructor, else nil.
pub fn xan_pat_adt_type(pat: Val, vmap: Val) -> Val {
    if (symbolp(pat) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()) {
        al_at(vmap.get(pat), 0)
    } else if (pairp(pat) &&
        al_truthy(xan_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        vmap.contains_key(head(pat))) {
        al_at(vmap.get(head(pat)), 0)
    } else {
        None
    }
}

/// Return the constructor name if a pattern unconditionally covers that variant (nullary or all-irrefutable subpats).
pub fn xan_pat_top_ctor_covered(pat: Val, vmap: Val) -> Val {
    if (symbolp(pat) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()) {
        pat
    } else if (pairp(pat) &&
        al_truthy(xan_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        vmap.contains_key(head(pat))) {
        if al_truthy(xan_all_irref_pats_p(tail(pat), vmap)) {
            head(pat)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check that every sub-pattern in a constructor pattern is irrefutable.
pub fn xan_all_irref_pats_p(ps: Val, vmap: Val) -> Val {
    if ps.is_none() {
        true
    } else {
        if al_truthy(xan_pat_irrefutable_p(head(ps), vmap)) {
            xan_all_irref_pats_p(tail(ps), vmap)
        } else {
            None
        }
    }
}

/// Distribute nested `(or ...)` patterns inside constructor arguments into a list of flat patterns (bounded by cap).
pub fn xan_dist_pat_or(pat: Val, cap: Val) -> Val {
    if (cap <= 0) {
        vec![pat]
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && al_eq(head(pat), sym("or"))) {
        xan_dist_pat_or_alts(tail(pat), cap, None)
    } else if (pairp(pat) &&
        al_truthy(xan_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        (!(al_eq(head(pat), sym("quote"))))) {
        let arg_lists = xan_dist_pat_args(tail(pat), cap);
        xan_wrap_ctor_arg_lists(head(pat), arg_lists, None)
    } else {
        vec![pat]
    }
}

/// Flatten alternatives of an `(or ...)` pattern for nested exhaustiveness distribution.
pub fn xan_dist_pat_or_alts(alts: Val, cap: Val, acc: Val) -> Val {
    if (alts.is_none() || (cap <= 0)) {
        reverse(acc)
    } else {
        let xs = xan_dist_pat_or(head(alts), cap);
        let n = xan_proper_list_len(xs);
        xan_dist_pat_or_alts(tail(alts), al_wrap((cap - n)), xan_rev_append(xs, acc))
    }
}

/// Cartesian-expand constructor argument lists that may contain nested `(or ...)` patterns, bounded by cap.
pub fn xan_dist_pat_args(args: Val, cap: Val) -> Val {
    if args.is_none() {
        vec![None]
    } else {
        let heads = xan_dist_pat_or(head(args), cap);
        let tails = xan_dist_pat_args(tail(args), cap);
        xan_cart_cons_pats(heads, tails, cap, None)
    }
}

/// Prepend each head pattern onto every tail pattern list up to cap total combinations.
pub fn xan_cart_cons_pats(heads: Val, tails: Val, cap: Val, acc: Val) -> Val {
    if (heads.is_none() || (cap <= 0)) {
        reverse(acc)
    } else {
        let row = xan_cons_each_tail(head(heads), tails, cap, None);
        let n = xan_proper_list_len(row);
        xan_cart_cons_pats(tail(heads), tails, al_wrap((cap - n)), xan_rev_append(row, acc))
    }
}

/// Prepend one head pattern onto each tail list up to cap entries.
pub fn xan_cons_each_tail(h: Val, tails: Val, cap: Val, acc: Val) -> Val {
    if (tails.is_none() || (cap <= 0)) {
        reverse(acc)
    } else {
        xan_cons_each_tail(h, tail(tails), al_wrap((cap - 1)), cons(cons(h, head(tails)), acc))
    }
}

/// Wrap each expanded constructor argument list back with its constructor head symbol.
pub fn xan_wrap_ctor_arg_lists(hd: Val, arg_lists: Val, acc: Val) -> Val {
    if arg_lists.is_none() {
        reverse(acc)
    } else {
        xan_wrap_ctor_arg_lists(hd, tail(arg_lists), cons(cons(hd, head(arg_lists)), acc))
    }
}

/// Push each distributed pattern as a coverage item into acc.
pub fn xan_push_or_items(pats: Val, hasg: Val, from_or: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xan_push_or_items(tail(pats), hasg, from_or, cons(vec![head(pats), hasg, from_or], acc))
    }
}

/// Flatten top-level and nested (or ...) match patterns into individual (pat has-guard from-or) coverage items.
pub fn xan_expand_or_items(pat: Val, hasg: Val, from_or: Val, acc: Val) -> Val {
    if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && al_eq(head(pat), sym("or"))) {
        xan_expand_or_alts(tail(pat), hasg, acc)
    } else {
        let dpats = xan_dist_pat_or(pat, 64);
        xan_push_or_items(dpats, hasg, (if al_truthy(from_or) { from_or } else { (!tail(dpats).is_none()) }), acc)
    }
}

/// Flatten each alternative of an (or ...) pattern into the coverage item list.
pub fn xan_expand_or_alts(alts: Val, hasg: Val, acc: Val) -> Val {
    if alts.is_none() {
        acc
    } else {
        xan_expand_or_alts(tail(alts), hasg, xan_expand_or_items(head(alts), hasg, true, acc))
    }
}

/// Expand all clauses of a match expression into a flat list of coverage items for exhaustiveness checking.
pub fn xan_expand_match_clauses(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            cons(None, "Match error: malformed match clause")
        } else {
            xan_expand_match_clauses(tail(cls), xan_expand_or_items(al_at(sr, 1), al_at(sr, 2), None, acc))
        }
    }
}

/// Return true if every variant of an ADT is present in the covered-variant map.
pub fn xan_all_variants_cov_p(vlist: Val, cov_map: Val) -> Val {
    if vlist.is_none() {
        true
    } else if cov_map.contains_key(head(head(vlist))) {
        xan_all_variants_cov_p(tail(vlist), cov_map)
    } else {
        None
    }
}

/// Return true if any pattern item in a match expression references an ADT constructor.
pub fn xan_items_has_adt_p(items: Val, vmap: Val) -> Val {
    if items.is_none() {
        None
    } else if (!(xan_pat_adt_type(al_at(head(items), 0), vmap)).is_none()) {
        true
    } else {
        xan_items_has_adt_p(tail(items), vmap)
    }
}

/// Classify a literal match pattern as 'bool_true (t/'t), 'bool_false (nil/'nil), or nil.
pub fn xan_pat_bool_lit(pat: Val) -> Val {
    if al_eq(pat, true) {
        sym("bool_true")
    } else if pat.is_none() {
        sym("bool_false")
    } else if (pairp(pat) && (xan_proper_list_len(pat) == 2) && al_eq(head(pat), sym("quote"))) {
        if al_eq(head(tail(pat)), true) {
            sym("bool_true")
        } else if head(tail(pat)).is_none() {
            sym("bool_false")
        } else {
            None
        }
    } else {
        None
    }
}

/// Recursive nested-ADT exhaustiveness checker over unguarded pattern matrix
/// Filter expanded match coverage items down to unguarded patterns for nested-ADT exhaustiveness analysis.
pub fn xan_unguarded_pats(items: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        if al_truthy(al_at(it, 1)) {
            xan_unguarded_pats(tail(items), acc)
        } else {
            xan_unguarded_pats(tail(items), cons(al_at(it, 0), acc))
        }
    }
}

/// Recursively verify whether a column of unguarded patterns exhausts an ADT (up to nesting depth 12).
pub fn xan_pat_list_exhaustive_p(pats: Val, dmap: Val, vmap: Val, depth: Val) -> Val {
    if ((depth > 12) || pats.is_none()) {
        None
    } else if al_truthy(xan_any_irref_in_pats_p(pats, vmap, (depth == 0))) {
        true
    } else {
        let dname = xan_first_adt_in_pats(pats, vmap);
        if (dname.is_none() || (!dmap.contains_key(dname))) {
            None
        } else {
            xan_all_variants_nested_cov_p(al_at(dmap.get(dname), 1), pats, dmap, vmap, depth)
        }
    }
}

/// Return true if any pattern in a column is irrefutable (or top-level t wildcard).
pub fn xan_any_irref_in_pats_p(pats: Val, vmap: Val, allow_t_wild: Val) -> Val {
    if pats.is_none() {
        None
    } else {
        let p = head(pats);
        if (al_truthy(xan_pat_irrefutable_p(p, vmap)) || (al_truthy(allow_t_wild) && al_eq(p, true))) {
            true
        } else {
            xan_any_irref_in_pats_p(tail(pats), vmap, allow_t_wild)
        }
    }
}

/// Find the first ADT type referenced in a pattern column to split nested exhaustiveness by constructor.
pub fn xan_first_adt_in_pats(pats: Val, vmap: Val) -> Val {
    if pats.is_none() {
        None
    } else {
        let a = xan_pat_adt_type(head(pats), vmap);
        if (!a.is_none()) {
            a
        } else {
            xan_first_adt_in_pats(tail(pats), vmap)
        }
    }
}

/// Specialize a pattern column to the sub-pattern rows matching one ADT variant constructor.
pub fn xan_collect_ctor_subpats(vn: Val, nf: Val, pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        reverse(acc)
    } else {
        let p = head(pats);
        if ((nf == 0) && al_eq(p, vn)) {
            xan_collect_ctor_subpats(vn, nf, tail(pats), cons(None, acc))
        } else if (pairp(p) && al_eq(head(p), vn) && (xan_proper_list_len(tail(p)) == nf)) {
            xan_collect_ctor_subpats(vn, nf, tail(pats), cons(tail(p), acc))
        } else {
            xan_collect_ctor_subpats(vn, nf, tail(pats), acc)
        }
    }
}

/// Specialize a multi-column pattern matrix on column-0 ADT constructor `vn` (arity `nf`).
pub fn xan_spec_rows_ctor(vn: Val, nf: Val, rows: Val, vmap: Val, acc: Val) -> Val {
    if rows.is_none() {
        reverse(acc)
    } else {
        let row = head(rows);
        let p0 = head(row);
        let rest = tail(row);
        if ((nf == 0) && al_eq(p0, vn)) {
            xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(rest, acc))
        } else if (pairp(p0) && al_eq(head(p0), vn) && (xan_proper_list_len(tail(p0)) == nf)) {
            xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(xan_append_fast(tail(p0), rest), acc))
        } else if al_truthy(xan_pat_irrefutable_p(p0, vmap)) {
            xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(xan_append_fast(xan_repeat_kind(nf, sym("_"), None), rest), acc))
        } else {
            xan_spec_rows_ctor(vn, nf, tail(rows), vmap, acc)
        }
    }
}

/// Keep only matrix rows whose column-0 pattern is irrefutable, dropping column 0.
pub fn xan_filter_irref_col0(rows: Val, vmap: Val, acc: Val) -> Val {
    if rows.is_none() {
        reverse(acc)
    } else {
        let row = head(rows);
        if al_truthy(xan_pat_irrefutable_p(head(row), vmap)) {
            xan_filter_irref_col0(tail(rows), vmap, cons(tail(row), acc))
        } else {
            xan_filter_irref_col0(tail(rows), vmap, acc)
        }
    }
}

/// Verify that every variant of an ADT has an exhaustive specialized sub-pattern matrix.
pub fn xan_all_variants_rows_cov_p(vlist: Val, rows: Val, dmap: Val, vmap: Val, depth: Val) -> Val {
    if vlist.is_none() {
        true
    } else {
        let v = head(vlist);
        let vn = head(v);
        let nf = xan_proper_list_len(tail(v));
        let srows = xan_spec_rows_ctor(vn, nf, rows, vmap, None);
        if al_truthy(xan_subpat_rows_exhaustive_p(srows, dmap, vmap, al_wrap((depth + 1)))) {
            xan_all_variants_rows_cov_p(tail(vlist), rows, dmap, vmap, depth)
        } else {
            None
        }
    }
}

/// Check whether specialized sub-pattern rows for one ADT constructor are exhaustive (supports multi-column nested ADTs).
pub fn xan_subpat_rows_exhaustive_p(rows: Val, dmap: Val, vmap: Val, depth: Val) -> Val {
    if ((depth > 12) || rows.is_none()) {
        None
    } else if head(rows).is_none() {
        true
    } else if tail(head(rows)).is_none() {
        xan_pat_list_exhaustive_p(xan_map_car(rows, None), dmap, vmap, al_wrap((depth + 1)))
    } else if al_truthy(xan_any_all_irref_row_p(rows, vmap)) {
        true
    } else {
        let col0 = xan_map_car(rows, None);
        let dname = xan_first_adt_in_pats(col0, vmap);
        if ((!dname.is_none()) && dmap.contains_key(dname)) {
            xan_all_variants_rows_cov_p(al_at(dmap.get(dname), 1), rows, dmap, vmap, depth)
        } else {
            xan_subpat_rows_exhaustive_p(xan_filter_irref_col0(rows, vmap, None), dmap, vmap, al_wrap((depth + 1)))
        }
    }
}

/// Extract the first element from each sub-pattern row for single-field nested ADT recursion.
pub fn xan_map_car(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xan_map_car(tail(xs), cons(head(head(xs)), acc))
    }
}

/// Check whether at least one multi-field constructor row has exclusively irrefutable field patterns.
pub fn xan_any_all_irref_row_p(rows: Val, vmap: Val) -> Val {
    if rows.is_none() {
        None
    } else if al_truthy(xan_all_irref_pats_p(head(rows), vmap)) {
        true
    } else {
        xan_any_all_irref_row_p(tail(rows), vmap)
    }
}

/// Verify that every variant of an ADT has exhaustive specialized sub-pattern rows.
pub fn xan_all_variants_nested_cov_p(vlist: Val, pats: Val, dmap: Val, vmap: Val, depth: Val) -> Val {
    if vlist.is_none() {
        true
    } else {
        let v = head(vlist);
        let vn = head(v);
        let nf = xan_proper_list_len(tail(v));
        let rows = xan_collect_ctor_subpats(vn, nf, pats, None);
        if al_truthy(xan_subpat_rows_exhaustive_p(rows, dmap, vmap, depth)) {
            xan_all_variants_nested_cov_p(tail(vlist), pats, dmap, vmap, depth)
        } else {
            None
        }
    }
}

/// Entrypoint for static match exhaustiveness auditing over ADT, Bool, and guarded match arms.
pub fn xan_check_match_exhaust(items: Val, has_adt: Val, cov_wild: Val, ung_bt: Val, ung_bf: Val, saw_guard: Val, prev_cov: Val, adt_ty: Val, mixed_adt: Val, ung_adts: Val, only_bool: Val, dmap: Val, vmap: Val, ctx: Val) -> Val {
    xan_check_match_exhaust_loop(items, items, has_adt, cov_wild, ung_bt, ung_bf, saw_guard, prev_cov, adt_ty, mixed_adt, ung_adts, only_bool, dmap, vmap, ctx)
}

/// Walk expanded match items enforcing guard fallbacks, forbidding t in (or ...), and checking ADT/Bool coverage.
pub fn xan_check_match_exhaust_loop(all_items: Val, items: Val, has_adt: Val, cov_wild: Val, ung_bt: Val, ung_bf: Val, saw_guard: Val, prev_cov: Val, adt_ty: Val, mixed_adt: Val, ung_adts: Val, only_bool: Val, dmap: Val, vmap: Val, ctx: Val) -> Val {
    if items.is_none() {
        let adt_cov = if (!adt_ty.is_none()) {
            if (!al_truthy(mixed_adt)) {
                if dmap.contains_key(adt_ty) {
                    al_or(
                        xan_all_variants_cov_p(al_at(dmap.get(adt_ty), 1), ung_adts),
                        || xan_pat_list_exhaustive_p(xan_unguarded_pats(all_items, None), dmap, vmap, 0)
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
        let bool_cov = (if al_truthy(only_bool) { (if al_truthy(ung_bt) { ung_bf } else { None }) } else { None });
        if (al_truthy(saw_guard) &&
            (!al_truthy(cov_wild)) &&
            (!al_truthy(adt_cov)) &&
            (!al_truthy(bool_cov))) {
            cons(
                None,
                concat("Match error in ", ctx, ": non-exhaustive match (guarded arm requires unguarded fallback)")
            )
        } else if (al_truthy(has_adt) && (!al_truthy(cov_wild)) && (!al_truthy(adt_cov))) {
            cons(None, concat("Match error in ", ctx, ": non-exhaustive ADT match"))
        } else if (al_truthy(only_bool) &&
            (al_truthy(ung_bt) || al_truthy(ung_bf)) &&
            (!al_truthy(cov_wild)) &&
            (!al_truthy(bool_cov))) {
            cons(None, concat("Match error in ", ctx, ": non-exhaustive Bool match"))
        } else {
            cons(true, None)
        }
    } else {
        let it = head(items);
        let pat = al_at(it, 0);
        let hasg = al_at(it, 1);
        let from_or = al_at(it, 2);
        let is_or_te = (if al_truthy(from_or) { al_eq(pat, true) } else { None });
        if (al_truthy(has_adt) && al_truthy(is_or_te)) {
            cons(None, concat("Match error in ", ctx, ": t inside (or ...) is not an ADT wildcard"))
        } else {
            let is_last = tail(items).is_none();
            let irref = (if al_truthy(is_or_te) { None } else { xan_pat_irrefutable_p(pat, vmap) });
            let atp = xan_pat_adt_type(pat, vmap);
            let nadt = (if adt_ty.is_none() { atp } else { adt_ty });
            let nmixed = if al_truthy(mixed_adt) {
                mixed_adt
            } else {
                ((!adt_ty.is_none()) && ((!atp.is_none()) && (!(al_eq(adt_ty, atp)))))
            };
            let adt_done = if (!nadt.is_none()) {
                if (!al_truthy(nmixed)) {
                    if dmap.contains_key(nadt) {
                        xan_all_variants_cov_p(al_at(dmap.get(nadt), 1), ung_adts)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let now_prev = if al_truthy(prev_cov) {
                prev_cov
            } else {
                if al_truthy(cov_wild) {
                    cov_wild
                } else {
                    if al_truthy(adt_done) {
                        adt_done
                    } else {
                        (if al_truthy(only_bool) { (if al_truthy(ung_bt) { ung_bf } else { None }) } else { None })
                    }
                }
            };
            if al_truthy(hasg) {
                if (al_truthy(is_last) && (!al_truthy(now_prev))) {
                    cons(
                        None,
                        concat("Match error in ", ctx, ": non-exhaustive match (guarded arm requires unguarded fallback)")
                    )
                } else {
                    let nb = if al_truthy(only_bool) {
                        (if al_truthy(irref) { irref } else { (!xan_pat_bool_lit(pat).is_none()) })
                    } else {
                        None
                    };
                    xan_check_match_exhaust_loop(all_items, tail(items), has_adt, cov_wild, ung_bt, ung_bf, true, now_prev, nadt, nmixed, ung_adts, nb, dmap, vmap, ctx)
                }
            } else {
                let is_wc = if al_truthy(irref) {
                    irref
                } else {
                    (if al_truthy(has_adt) { ((!al_truthy(from_or)) && al_eq(pat, true)) } else { None })
                };
                let bl = xan_pat_bool_lit(pat);
                let nbt = (if al_truthy(ung_bt) { ung_bt } else { al_eq(bl, sym("bool_true")) });
                let nbf = (if al_truthy(ung_bf) { ung_bf } else { al_eq(bl, sym("bool_false")) });
                let cv = xan_pat_top_ctor_covered(pat, vmap);
                let nuadts = (if cv.is_none() { ung_adts } else { map_put(ung_adts, cv, true) });
                let nb = if al_truthy(only_bool) {
                    (if al_truthy(is_wc) { is_wc } else { (!bl.is_none()) })
                } else {
                    None
                };
                xan_check_match_exhaust_loop(all_items, tail(items), has_adt, (if al_truthy(cov_wild) { cov_wild } else { is_wc }), nbt, nbf, saw_guard, now_prev, nadt, nmixed, nuadts, nb, dmap, vmap, ctx)
            }
        }
    }
}

/// Pure expression auditor: purity, value leaks, binder uniqueness, typed bind/lambda validation, builtin shadow, match exhaustiveness
/// Validate typed binder/lambda parameter specs against tmap/norm-amap/tp-set/ep-set, rejecting unique '!' types (even via aliases).
pub fn xan_audit_typed_specs(pspecs: Val, tctx: Val, role: Val, ctx: Val) -> Val {
    if pspecs.is_none() {
        cons(true, None)
    } else {
        let sp = head(pspecs);
        if (!(al_truthy(al_at(sp, 1)))) {
            xan_audit_typed_specs(tail(pspecs), tctx, role, ctx)
        } else {
            xan_let_ok((exp(xan_resolve_type_expr(al_at(sp, 2), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), concat(role, " '", (al_at(sp, 0)).to_string(), "' in ", ctx))))(), if al_truthy(xan_type_is_unique_p(exp)) {
                cons(
                    None,
                    concat("Unique '!' type is forbidden in ", role, " '", (al_at(sp, 0)).to_string(), "' in ", ctx, ": ", exp.to_string())
                )
            } else {
                xan_audit_typed_specs(tail(pspecs), tctx, role, ctx)
            })
        }
    }
}

/// Validate embedded typed bind/mv-let, let annotations, and lambda annotations inside let/let*/par-let bindings of effectful bodies.
pub fn xan_audit_eff_let_binds(binds: Val, bnd: Val, seq_p: Val, tctx: Val, ctx: Val) -> Val {
    if (!pairp(binds)) {
        cons(true, bnd)
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xan_proper_list_len(b) == 2)) { xan_let_lhs_parts(head(b)) } else { None });
        if (!lp.is_none()) {
            let nm = head(lp);
            xan_let_ok((_t(
                if tail(lp).is_none() {
                    cons(true, None)
                } else {
                    xan_resolve_type_expr(tail(lp), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), concat("let binder '", nm.to_string(), "' in ", ctx))
                }
            ))(_r(xan_audit_eff_expr(head(tail(b)), bnd, tctx, ctx))), {
                let nbnd = map_put(bnd, nm, true);
                if al_truthy(seq_p) {
                    xan_audit_eff_let_binds(tail(binds), nbnd, true, tctx, ctx)
                } else {
                    xan_let_ok((rr(xan_audit_eff_let_binds(tail(binds), bnd, None, tctx, ctx)))(), cons(true, map_put(rr, nm, true)))
                }
            })
        } else {
            xan_audit_eff_let_binds(tail(binds), bnd, seq_p, tctx, ctx)
        }
    }
}

/// Validate embedded typed bind/mv-let and lambda annotations across match clauses of effectful bodies.
pub fn xan_audit_eff_match(cls: Val, bnd: Val, tctx: Val, ctx: Val) -> Val {
    if (!pairp(cls)) {
        cons(true, None)
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            xan_audit_eff_match(tail(cls), bnd, tctx, ctx)
        } else {
            let abnd = xan_thread_pat_bind(al_at(sr, 1), bnd);
            xan_let_ok((_gr(
                if al_truthy(al_at(sr, 2)) {
                    xan_audit_eff_expr(al_at(sr, 3), abnd, tctx, ctx)
                } else {
                    cons(true, None)
                }
            ))(_br(xan_audit_eff_expr_list(al_at(sr, 4), abnd, tctx, ctx))), xan_audit_eff_match(tail(cls), bnd, tctx, ctx))
        }
    }
}

/// Validate embedded typed bind/mv-let and lambda annotations across case branch bodies of effectful functions.
pub fn xan_audit_eff_case(cls: Val, bnd: Val, tctx: Val, ctx: Val) -> Val {
    if (!pairp(cls)) {
        cons(true, None)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl)) && pairp(tail(cl))) {
            xan_let_ok((_r(xan_audit_eff_expr_list(tail(cl), bnd, tctx, ctx)))(), xan_audit_eff_case(tail(cls), bnd, tctx, ctx))
        } else {
            xan_audit_eff_case(tail(cls), bnd, tctx, ctx)
        }
    }
}

/// Validate embedded typed bind/mv-let and lambda annotations across cond clauses of effectful functions.
pub fn xan_audit_eff_cond(cls: Val, bnd: Val, tctx: Val, ctx: Val) -> Val {
    if (!pairp(cls)) {
        cons(true, None)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xan_proper_list_p(cl))) {
            xan_let_ok((_r(xan_audit_eff_expr_list(cl, bnd, tctx, ctx)))(), xan_audit_eff_cond(tail(cls), bnd, tctx, ctx))
        } else {
            xan_audit_eff_cond(tail(cls), bnd, tctx, ctx)
        }
    }
}

/// Validate type annotations inside bind/mv-let and lambda forms within effectful function bodies without restricting effects.
pub fn xan_audit_eff_expr_list(xs: Val, bnd: Val, tctx: Val, ctx: Val) -> Val {
    if xs.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((_r(xan_audit_eff_expr(head(xs), bnd, tctx, ctx)))(), xan_audit_eff_expr_list(tail(xs), bnd, tctx, ctx))
    }
}

/// Walk an effectful expression solely to validate embedded typed bind/mv-let and lambda annotations.
pub fn xan_audit_eff_expr(expr: Val, bnd: Val, tctx: Val, ctx: Val) -> Val {
    if ((!pairp(expr)) || (!al_truthy(xan_proper_list_p(expr)))) {
        cons(true, None)
    } else {
        let hd = head(expr);
        if (!symbolp(hd)) {
            xan_audit_eff_expr_list(expr, bnd, tctx, ctx)
        } else if (al_eq(hd, sym("quote")) ||
            al_eq(hd, sym("__xa_vec_lit")) ||
            al_eq(hd, sym("__xan_float")) ||
            bnd.contains_key(hd)) {
            if bnd.contains_key(hd) {
                xan_audit_eff_expr_list(tail(expr), bnd, tctx, ctx)
            } else {
                cons(true, None)
            }
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
            (xan_proper_list_len(expr) >= 3)) {
            xan_let_ok((nbnd(xan_audit_eff_let_binds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), tctx, ctx)))(), xan_audit_eff_expr_list(tail(tail(expr)), nbnd, tctx, ctx))
        } else if al_eq(hd, sym("cond")) {
            xan_audit_eff_cond(tail(expr), bnd, tctx, ctx)
        } else if (al_eq(hd, sym("case")) && (xan_proper_list_len(expr) >= 2)) {
            xan_let_ok((_sr(xan_audit_eff_expr(head(tail(expr)), bnd, tctx, ctx)))(), xan_audit_eff_case(tail(tail(expr)), bnd, tctx, ctx))
        } else if (al_eq(hd, sym("match")) && (xan_proper_list_len(expr) >= 2)) {
            xan_let_ok((_sr(xan_audit_eff_expr(head(tail(expr)), bnd, tctx, ctx)))(), xan_audit_eff_match(tail(tail(expr)), bnd, tctx, ctx))
        } else if (al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) {
            if (xan_proper_list_len(expr) < 4) {
                cons(None, concat("Malformed ", hd.to_string(), " in ", ctx))
            } else {
                xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), concat(hd.to_string(), " in ", ctx))))(
                    _bt(xan_audit_typed_specs(al_at(bv, 1), tctx, concat(hd.to_string(), " binder"), ctx)),
                    _pr(xan_audit_eff_expr(nth(2, expr), bnd, tctx, ctx))
                ), xan_audit_eff_expr_list(tail(tail(tail(expr))), xan_mod_bind_syms(al_at(bv, 0), bnd), tctx, ctx))
            }
        } else if al_eq(hd, sym("lambda")) {
            xan_let_ok((lv(xan_split_lambda(expr, ctx)))(
                _pt(xan_audit_typed_specs(al_at(lv, 1), tctx, "lambda parameter", ctx)),
                _rt(
                    if al_truthy(al_at(lv, 3)) {
                        xan_let_ok((rexp(xan_resolve_ret_type_expr(al_at(lv, 4), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), concat("lambda return type in ", ctx))))(), if al_truthy(xan_type_is_unique_p(rexp)) {
                            cons(
                                None,
                                concat("Unique '!' type is forbidden in lambda return type in ", ctx, ": ", rexp.to_string())
                            )
                        } else {
                            cons(true, rexp)
                        })
                    } else {
                        cons(true, None)
                    }
                )
            ), xan_audit_eff_expr_list(al_at(lv, 5), xan_mod_bind_syms(al_at(lv, 0), bnd), tctx, ctx))
        } else {
            xan_audit_eff_expr_list(tail(expr), bnd, tctx, ctx)
        }
    }
}

/// Audit let/par-let/let* bindings for purity, well-formedness, and duplicate parallel binders.
pub fn xan_audit_let_binds(binds: Val, bnd: Val, seq_p: Val, seen: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if binds.is_none() {
        cons(true, bnd)
    } else if (!pairp(binds)) {
        xan_err_cat("Malformed let bindings in ", ctx)
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xan_proper_list_len(b) == 2)) { xan_let_lhs_parts(head(b)) } else { None });
        if lp.is_none() {
            xan_err_cat("Malformed let binding in ", ctx)
        } else {
            let nm = head(lp);
            if ((!al_truthy(seq_p)) && seen.contains_key(nm)) {
                cons(None, concat("Duplicate binder '", nm.to_string(), "' in parallel let/par-let in ", ctx))
            } else {
                xan_let_ok((vr(xan_audit_expr(head(tail(b)), (if al_truthy(seq_p) { bnd } else { bnd }), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), {
                    let nbnd = map_put(bnd, nm, true);
                    if al_truthy(seq_p) {
                        xan_audit_let_binds(tail(binds), nbnd, true, seen, ctx, allowed, effects, dmap, smap, vmap, tctx)
                    } else {
                        xan_let_ok((rr(xan_audit_let_binds(tail(binds), bnd, None, map_put(seen, nm, true), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), cons(true, map_put(rr, nm, true)))
                    }
                })
            }
        }
    }
}

/// Run the static purity, hygiene, and exhaustiveness audit over every expression in a list.
pub fn xan_audit_expr_list(xs: Val, bnd: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if xs.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_audit_expr(head(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_expr_list(tail(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
    }
}

/// Audit cond clauses, rejecting unbound 'else (Alien cond uses t) and auditing tests/bodies.
pub fn xan_audit_cond_clauses(cls: Val, bnd: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xan_proper_list_p(cl)) && (xan_proper_list_len(cl) >= 2))) {
            xan_err_cat("Malformed cond clause in ", ctx)
        } else if (al_eq(head(cl), sym("else")) && (!bnd.contains_key(sym("else")))) {
            cons(None, concat("Invalid cond clause in ", ctx, ": cond uses t, not unbound else"))
        } else {
            xan_let_ok((r(xan_audit_expr_list(cl, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_cond_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
        }
    }
}

/// Audit case branch bodies for purity and hygiene.
pub fn xan_audit_case_clauses(cls: Val, bnd: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xan_proper_list_p(cl)) && (xan_proper_list_len(cl) >= 2))) {
            xan_err_cat("Malformed case clause in ", ctx)
        } else {
            xan_let_ok((r(xan_audit_expr_list(tail(cl), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_case_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
        }
    }
}

/// Audit match clause patterns, :when guards, and bodies with pattern variables in scope.
pub fn xan_audit_match_clauses(cls: Val, bnd: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            xan_err_cat("Match error: malformed match clause in ", ctx)
        } else {
            xan_let_ok((pr(xan_pat_collect_vars(al_at(sr, 1), vmap, smap, HashMap::new(), ctx)))(), {
                let pvars = xan_pat_var_list(al_at(sr, 1), vmap, None);
                let abnd = xan_mod_bind_syms(pvars, bnd);
                xan_let_ok((gr(
                    if al_truthy(al_at(sr, 2)) {
                        xan_audit_expr(al_at(sr, 3), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                    } else {
                        cons(true, None)
                    }
                ))(br(xan_audit_expr_list(al_at(sr, 4), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx))), xan_audit_match_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
            })
        }
    }
}

/// Static purity and hygiene auditor rejecting impure ops, effectful/special value leaks, local-var calls, and non-exhaustive matches.
pub fn xan_audit_expr(expr: Val, bnd: Val, ctx: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tctx: Val) -> Val {
    if vecp(expr) {
        cons(true, None)
    } else if (!pairp(expr)) {
        if (symbolp(expr) && (!expr.is_none()) && (!(al_eq(expr, true))) && (!bnd.contains_key(expr))) {
            if (al_truthy(xan_impure_op_p(expr)) || effects.contains_key(expr)) {
                cons(
                    None,
                    concat("Purity violation in ", ctx, ": effectful op/function cannot be used as value: ", expr.to_string())
                )
            } else if al_truthy(xan_special_head_p(expr)) {
                cons(
                    None,
                    concat("Purity violation in ", ctx, ": special form cannot be used as bare value: ", expr.to_string())
                )
            } else if (vmap.contains_key(expr) || allowed.contains_key(expr)) {
                cons(true, None)
            } else {
                cons(true, None)
            }
        } else {
            cons(true, None)
        }
    } else if (!al_truthy(xan_proper_list_p(expr))) {
        xan_err_cat("Improper call form in ", ctx)
    } else {
        let hd = head(expr);
        if (!symbolp(hd)) {
            cons(None, concat("Purity violation in ", ctx, ": non-symbol call head"))
        } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            cons(true, None)
        } else if al_truthy(xan_impure_op_p(hd)) {
            cons(
                None,
                concat("Purity violation in ", ctx, ": forbidden impure form (", hd.to_string(), " ...)")
            )
        } else if bnd.contains_key(hd) {
            cons(
                None,
                concat("Hygiene violation in ", ctx, ": cannot call local variable '", hd.to_string(), "' in call-head position")
            )
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            if (xan_proper_list_len(expr) < 3) {
                cons(None, concat("Malformed ", hd.to_string(), " in ", ctx))
            } else {
                xan_let_ok((br(xan_audit_let_binds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), HashMap::new(), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_expr_list(tail(tail(expr)), br, ctx, allowed, effects, dmap, smap, vmap, tctx))
            }
        } else if (al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) {
            if (xan_proper_list_len(expr) < 4) {
                cons(None, concat("Malformed ", hd.to_string(), " in ", ctx))
            } else {
                xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), concat(hd.to_string(), " in ", ctx))))(_bt(xan_audit_typed_specs(al_at(bv, 1), tctx, concat(hd.to_string(), " binder"), ctx))), {
                    let prod = nth(2, expr);
                    xan_let_ok((pr(
                        if (pairp(prod) && al_eq(head(prod), sym("values")) && al_truthy(xan_proper_list_p(prod))) {
                            if tail(prod).is_none() {
                                cons(None, concat("Malformed (values) in ", ctx, ": requires at least 1 argument"))
                            } else {
                                xan_audit_expr_list(tail(prod), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                            }
                        } else {
                            xan_audit_expr(prod, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                        }
                    ))(), {
                        let nbnd = xan_mod_bind_syms(al_at(bv, 0), bnd);
                        xan_audit_expr_list(tail(tail(tail(expr))), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                    })
                })
            }
        } else if al_eq(hd, sym("lambda")) {
            xan_let_ok((lv(xan_split_lambda(expr, ctx)))(
                _pt(xan_audit_typed_specs(al_at(lv, 1), tctx, "lambda parameter", ctx)),
                _rt(
                    if al_truthy(al_at(lv, 3)) {
                        xan_let_ok((rexp(xan_resolve_ret_type_expr(al_at(lv, 4), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), concat("lambda return type in ", ctx))))(), if al_truthy(xan_type_is_unique_p(rexp)) {
                            cons(
                                None,
                                concat("Unique '!' type is forbidden in lambda return type in ", ctx, ": ", rexp.to_string())
                            )
                        } else {
                            cons(true, rexp)
                        })
                    } else {
                        cons(true, None)
                    }
                )
            ), {
                let nbnd = xan_mod_bind_syms(al_at(lv, 0), bnd);
                xan_audit_expr_list(al_at(lv, 5), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
            })
        } else if al_eq(hd, sym("values")) {
            if (xan_proper_list_len(tail(expr)) < 1) {
                cons(None, concat("Malformed (values) in ", ctx, ": requires at least 1 argument"))
            } else {
                xan_audit_expr_list(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
            }
        } else if al_eq(hd, sym("cond")) {
            xan_audit_cond_clauses(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
        } else if al_eq(hd, sym("case")) {
            if (xan_proper_list_len(expr) < 2) {
                xan_err_cat("Malformed case in ", ctx)
            } else {
                xan_let_ok((sr(xan_audit_expr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_case_clauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
            }
        } else if al_eq(hd, sym("match")) {
            if (xan_proper_list_len(expr) < 2) {
                xan_err_cat("Malformed match in ", ctx)
            } else {
                xan_let_ok((sr(xan_audit_expr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(items(xan_expand_match_clauses(tail(tail(expr)), None))), {
                    let has_adt = xan_items_has_adt_p(items, vmap);
                    xan_let_ok((exr(xan_check_match_exhaust(items, has_adt, None, None, None, None, None, None, None, HashMap::new(), true, dmap, vmap, ctx)))(), xan_audit_match_clauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
                })
            }
        } else if effects.contains_key(hd) {
            cons(
                None,
                concat("Purity violation in ", ctx, ": pure code cannot call effectful function ", hd.to_string())
            )
        } else if (al_truthy(xan_pure_special_p(hd)) ||
            al_truthy(xan_pure_builtin_p(hd)) ||
            allowed.contains_key(hd)) {
            xan_audit_expr_list(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
        } else {
            cons(
                None,
                concat("Purity/verification error in ", ctx, ": disallowed or unknown op (", hd.to_string(), " ...)")
            )
        }
    }
}

/// Call Graph & Recursion / Mutual-Cycle Analysis
/// Collect user-defined function calls within an expression for call-graph and recursion analysis.
pub fn xan_collect_calls_expr(expr: Val, fnmap: Val, bnd: Val, acc: Val) -> Val {
    if (!pairp(expr)) {
        acc
    } else if (!al_truthy(xan_proper_list_p(expr))) {
        acc
    } else {
        let hd = head(expr);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")) || al_eq(hd, sym("__xan_float"))) {
            acc
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            let bs = head(tail(expr));
            let a1 = xan_collect_calls_binds(bs, fnmap, bnd, al_eq(hd, sym("let*")), acc);
            let nb = xan_bind_let_names(bs, bnd);
            xan_collect_calls_list(tail(tail(expr)), fnmap, nb, a1)
        } else if (al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) {
            let a1 = xan_collect_calls_expr(nth(2, expr), fnmap, bnd, acc);
            let nb = xan_mod_bind_syms(xan_extract_binder_names(head(tail(expr)), None), bnd);
            xan_collect_calls_list(tail(tail(tail(expr))), fnmap, nb, a1)
        } else if al_eq(hd, sym("lambda")) {
            let nb = xan_mod_bind_syms(xan_extract_binder_names(head(tail(expr)), None), bnd);
            let lrest = tail(tail(expr));
            let lbody = if (pairp(lrest) && al_truthy(xan_arrow_sym_p(head(lrest))) && pairp(tail(lrest))) {
                tail(tail(lrest))
            } else {
                lrest
            };
            xan_collect_calls_list(lbody, fnmap, nb, acc)
        } else if al_eq(hd, sym("cond")) {
            xan_collect_calls_cond(tail(expr), fnmap, bnd, acc)
        } else if al_eq(hd, sym("case")) {
            xan_collect_calls_case(tail(tail(expr)), fnmap, bnd, xan_collect_calls_expr(head(tail(expr)), fnmap, bnd, acc))
        } else if al_eq(hd, sym("match")) {
            xan_collect_calls_match(tail(tail(expr)), fnmap, bnd, xan_collect_calls_expr(head(tail(expr)), fnmap, bnd, acc))
        } else {
            let a1 = if (symbolp(hd) && (!bnd.contains_key(hd)) && fnmap.contains_key(hd)) {
                cons(hd, acc)
            } else {
                acc
            };
            xan_collect_calls_list(tail(expr), fnmap, bnd, a1)
        }
    }
}

/// Add all variable names from a let binding list into the lexical shadow map during call collection.
pub fn xan_bind_let_names(bs: Val, bnd: Val) -> Val {
    if bs.is_none() {
        bnd
    } else {
        xan_bind_let_names(tail(bs), map_put(bnd, head(xan_let_lhs_parts(head(head(bs)))), true))
    }
}

/// Collect user function calls inside let/let*/par-let binding RHS expressions.
pub fn xan_collect_calls_binds(bs: Val, fnmap: Val, bnd: Val, seq_p: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        let b = head(bs);
        let a1 = xan_collect_calls_expr(head(tail(b)), fnmap, bnd, acc);
        let nb = (if al_truthy(seq_p) { map_put(bnd, head(xan_let_lhs_parts(head(b))), true) } else { bnd });
        xan_collect_calls_binds(tail(bs), fnmap, nb, seq_p, a1)
    }
}

/// Collect user function calls across a list of expressions.
pub fn xan_collect_calls_list(xs: Val, fnmap: Val, bnd: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xan_collect_calls_list(tail(xs), fnmap, bnd, xan_collect_calls_expr(head(xs), fnmap, bnd, acc))
    }
}

/// Collect user function calls across all cond clause tests and bodies.
pub fn xan_collect_calls_cond(cls: Val, fnmap: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        xan_collect_calls_cond(tail(cls), fnmap, bnd, xan_collect_calls_list(head(cls), fnmap, bnd, acc))
    }
}

/// Collect user function calls across all case branch bodies.
pub fn xan_collect_calls_case(cls: Val, fnmap: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        xan_collect_calls_case(tail(cls), fnmap, bnd, xan_collect_calls_list(tail(head(cls)), fnmap, bnd, acc))
    }
}

/// Collect user function calls across match :when guards and bodies.
pub fn xan_collect_calls_match(cls: Val, fnmap: Val, bnd: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let sr = xan_split_match_clause(head(cls));
        let __th_1 = if al_truthy(al_at(sr, 2)) {
            xan_collect_calls_expr(al_at(sr, 3), fnmap, bnd, acc)
        } else {
            acc
        };
        let __th_2 = xan_collect_calls_list(al_at(sr, 4), fnmap, bnd, __th_1);
        xan_collect_calls_match(tail(cls), fnmap, bnd, __th_2)
    }
}

/// Deduplicate a list of callee symbols while preserving order.
pub fn xan_dedup_syms(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if seen.contains_key(head(xs)) {
        xan_dedup_syms(tail(xs), seen, acc)
    } else {
        xan_dedup_syms(tail(xs), map_put(seen, head(xs), true), cons(head(xs), acc))
    }
}

/// The purity audit already rejected calls from pure functions into effectful
/// functions. Verification also skips effectful bodies, so their edges cannot
/// affect pure recursion or contract checks.
pub fn xan_build_cg(defuns: Val, fnmap: Val, cg: Val) -> Val {
    if defuns.is_none() {
        cg
    } else {
        let d = head(defuns);
        if al_eq(al_at(d, 4), sym("effect")) {
            xan_build_cg(tail(defuns), fnmap, cg)
        } else {
            let nm = al_at(d, 0);
            let bnd = xan_mod_bind_syms(al_at(d, 1), HashMap::new());
            let reqs = al_at(d, 6);
            let ens = al_at(d, 7);
            let decs = al_at(d, 8);
            let c0 = xan_collect_calls_list(al_at(d, 9), fnmap, bnd, None);
            let c1 = (if reqs.is_none() { c0 } else { xan_collect_calls_list(reqs, fnmap, bnd, c0) });
            let c2 = if ens.is_none() {
                c1
            } else {
                xan_collect_calls_list(ens, fnmap, map_put(bnd, sym("result"), true), c1)
            };
            let c3 = (if decs.is_none() { c2 } else { xan_collect_calls_list(decs, fnmap, bnd, c2) });
            let cs = (if tail(c3).is_none() { c3 } else { xan_dedup_syms(c3, HashMap::new(), None) });
            xan_build_cg(tail(defuns), fnmap, (if cs.is_none() { cg } else { map_put(cg, nm, cs) }))
        }
    }
}

/// Gabow's path-based SCC pass uses an explicit DFS stack with pending
/// edge lists and function-name finish markers. The active path holds vertices
/// awaiting a component and candidates holds possible component roots.
pub fn xan_cg_trim_roots(candidates: Val, preorder: Val) -> Val {
    if (cdar(candidates) > preorder) {
        xan_cg_trim_roots(tail(candidates), preorder)
    } else {
        candidates
    }
}

/// Pop an entire multi-node SCC off Gabow's active stack and classify every member as 'mutual.
pub fn xan_cg_close(active: Val, root: Val, seen: Val) -> Val {
    let fn_ = caar(active);
    let rest = tail(active);
    let new_seen = map_put(seen, fn_, sym("mutual"));
    if al_eq(fn_, root) {
        cons(rest, new_seen)
    } else {
        xan_cg_close(rest, root, new_seen)
    }
}

/// Skip Gabow DFS when a function's outgoing edges all point to leaf functions with no outgoing edges.
pub fn xan_cg_nonterminal_edge_p(edges: Val, cg: Val) -> Val {
    if (!edges.is_none()) {
        (if cg.contains_key(head(edges)) { true } else { xan_cg_nonterminal_edge_p(tail(edges), cg) })
    } else {
        None
    }
}

/// A positive preorder is live only within this scan. Finished vertices
/// remain memoized as 'acyclic, 'self, or 'mutual for subsequent roots.
pub fn xan_cg_scan(stack: Val, cg: Val, seen: Val, active: Val, candidates: Val, preorder: Val) -> Val {
    if stack.is_none() {
        seen
    } else if head(stack).is_none() {
        xan_cg_scan(tail(stack), cg, seen, active, candidates, preorder)
    } else if symbolp(head(stack)) {
        let fn_ = head(stack);
        if (!(al_eq(fn_, caar(candidates)))) {
            xan_cg_scan(tail(stack), cg, seen, active, candidates, preorder)
        } else if al_eq(fn_, caar(active)) {
            xan_cg_scan(tail(stack), cg, map_put(seen, fn_, (if al_truthy(member(fn_, cg.get(fn_))) { sym("self") } else { sym("acyclic") })), tail(active), tail(candidates), preorder)
        } else {
            let closed = xan_cg_close(active, fn_, seen);
            xan_cg_scan(tail(stack), cg, tail(closed), head(closed), tail(candidates), preorder)
        }
    } else {
        let edges = head(stack);
        let fn_ = head(edges);
        let rest = cons(tail(edges), tail(stack));
        let index = seen.get(fn_);
        if numberp(index) {
            xan_cg_scan(rest, cg, seen, active, xan_cg_trim_roots(candidates, index), preorder)
        } else if index.is_none() {
            let outgoing = cg.get(fn_);
            if outgoing.is_none() {
                xan_cg_scan(rest, cg, seen, active, candidates, preorder)
            } else {
                let entry = cons(fn_, preorder);
                xan_cg_scan(cons(outgoing, cons(fn_, rest)), cg, map_put(seen, fn_, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1)))
            }
        } else {
            xan_cg_scan(rest, cg, seen, active, candidates, preorder)
        }
    }
}

/// Launch Gabow's path-based SCC scan from one unvisited call-graph root function.
pub fn xan_cg_scan_root(fn_: Val, outgoing: Val, cg: Val, seen: Val) -> Val {
    if (!(al_truthy(xan_cg_nonterminal_edge_p(outgoing, cg)))) {
        seen
    } else {
        let entry = cons(fn_, 1);
        xan_cg_scan(vec![outgoing, fn_], cg, map_put(seen, fn_, 1), vec![entry], vec![entry], 2)
    }
}

/// Valid typed signatures always have a return annotation. Untyped functions
/// are classified on demand when verification reaches them in source order.
pub fn xan_cg_scan_typed(defuns: Val, cg: Val, seen: Val) -> Val {
    if defuns.is_none() {
        seen
    } else {
        let d = head(defuns);
        let fn_ = al_at(d, 0);
        let next = if (al_eq(al_at(d, 4), sym("effect")) || (al_at(d, 3)).is_none() || seen.contains_key(fn_)) {
            seen
        } else {
            xan_cg_scan_root(fn_, cg.get(fn_), cg, seen)
        };
        xan_cg_scan_typed(tail(defuns), cg, next)
    }
}

/// Construct a constant linear inequality k <= 0 with empty variable terms.
pub fn xan_lin_const(k: Val) -> Val {
    cons(k, None)
}

/// Construct the unit linear expression 1 * x_v <= 0.
pub fn xan_lin_var(v: Val) -> Val {
    cons(0, vec![cons(v, 1)])
}

/// Construct the single-term linear expression c * x_v <= 0 (or 0 <= 0 when c = 0).
pub fn xan_lin_var_c(v: Val, c: Val) -> Val {
    if (c == 0) {
        cons(0, None)
    } else {
        cons(0, vec![cons(v, c)])
    }
}

/// Scale every sparse (var . coeff) term by an exact BigInt weight, dropping zeroed terms.
pub fn xan_lin_scale_coeffs(cs: Val, w: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else {
        let p = head(cs);
        let nc = (tail(p) * w);
        if (nc == 0) {
            xan_lin_scale_coeffs(tail(cs), w, acc)
        } else {
            xan_lin_scale_coeffs(tail(cs), w, cons(cons(head(p), nc), acc))
        }
    }
}

/// Multiply a canonical linear inequality by an exact BigInt scalar, sharing it for unit weight.
pub fn xan_lin_scale(lin: Val, w: Val) -> Val {
    if (w == 0) {
        cons(0, None)
    } else if al_eq(w, 1) {
        lin
    } else {
        cons((head(lin) * w), xan_lin_scale_coeffs(tail(lin), w, None))
    }
}

/// Merge two ascending sparse variable-coefficient lists by exact BigInt addition, cancelling zeroes.
pub fn xan_lin_merge_coeffs(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xan_rev_append(acc, b)
    } else if b.is_none() {
        xan_rev_append(acc, a)
    } else {
        let pa = head(a);
        let pb = head(b);
        let va = head(pa);
        let vb = head(pb);
        if (va < vb) {
            xan_lin_merge_coeffs(tail(a), b, cons(pa, acc))
        } else if (va > vb) {
            xan_lin_merge_coeffs(a, tail(b), cons(pb, acc))
        } else {
            let sc = (tail(pa) + tail(pb));
            if (sc == 0) {
                xan_lin_merge_coeffs(tail(a), tail(b), acc)
            } else {
                xan_lin_merge_coeffs(tail(a), tail(b), cons(cons(va, sc), acc))
            }
        }
    }
}

/// Add two canonical linear inequalities using exact BigInt arithmetic.
pub fn xan_lin_add(l1: Val, l2: Val) -> Val {
    cons((head(l1) + head(l2)), xan_lin_merge_coeffs(tail(l1), tail(l2), None))
}

/// Negate ordered exact nonzero coefficients, sharing the last result cell with the final list.
pub fn xan_lin_neg_coeffs(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else {
        let p = head(cs);
        let neg = cons(head(p), (0 - tail(p)));
        let rem = tail(cs);
        if rem.is_none() {
            xan_rev_append(acc, vec![neg])
        } else {
            xan_lin_neg_coeffs(rem, cons(neg, acc))
        }
    }
}

/// Negate a canonical linear form directly: exact negation cannot introduce zero coefficients.
pub fn xan_lin_neg(l: Val) -> Val {
    cons((0 - head(l)), xan_lin_neg_coeffs(tail(l), None))
}

/// Subtract two canonical linear forms (l1 - l2) in exact BigInt arithmetic.
pub fn xan_lin_sub(l1: Val, l2: Val) -> Val {
    xan_lin_add(l1, xan_lin_neg(l2))
}

/// Return true if a canonical linear inequality is a constant contradiction (c0 <= 0 with c0 > 0).
pub fn xan_lin_is_contra_p(l: Val) -> Val {
    (tail(l).is_none() && (head(l) > 0))
}

/// Return true if a canonical linear inequality is a trivial tautology (c0 <= 0 with c0 <= 0).
pub fn xan_lin_is_taut_p(l: Val) -> Val {
    (tail(l).is_none() && (head(l) <= 0))
}

/// Look up the exact BigInt coefficient of a variable in an ascending sparse coefficient list.
pub fn xan_lin_coeff(cs: Val, v: Val) -> Val {
    if cs.is_none() {
        0
    } else {
        let p = head(cs);
        if (head(p) == v) {
            tail(p)
        } else if (head(p) > v) {
            0
        } else {
            xan_lin_coeff(tail(cs), v)
        }
    }
}

/// Return the gcd across sparse coefficients, stopping at a unit coefficient.
pub fn xan_lin_coeffs_gcd(cs: Val, g: Val) -> Val {
    if cs.is_none() {
        g
    } else {
        let c = tail(head(cs));
        if (al_eq(c, 1) || al_eq(c, -1)) {
            1
        } else {
            let ng = xan_gcd(g, c);
            if (ng == 1) {
                1
            } else {
                xan_lin_coeffs_gcd(tail(cs), ng)
            }
        }
    }
}

/// Verify that a positive divisor d evenly divides every variable coefficient of a linear form.
pub fn xan_lin_all_div_p(cs: Val, d: Val) -> Val {
    if cs.is_none() {
        true
    } else if (al_mod(tail(head(cs)), d) == 0) {
        xan_lin_all_div_p(tail(cs), d)
    } else {
        None
    }
}

/// Divide every variable coefficient by an exact common divisor d.
pub fn xan_lin_div_coeffs(cs: Val, d: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else {
        let p = head(cs);
        xan_lin_div_coeffs(tail(cs), d, cons(cons(head(p), al_div(tail(p), d)), acc))
    }
}

/// Exact CG integer division cut: requires d > 0 and d | c_i for all i
pub fn xan_lin_cg_div(l: Val, d: Val) -> Val {
    if ((d <= 0) || (!(al_truthy(xan_lin_all_div_p(tail(l), d))))) {
        None
    } else {
        cons(xan_ceil_div(head(l), d), xan_lin_div_coeffs(tail(l), d, None))
    }
}

/// Check structural validity of linear form against terms table (all vars must be int terms)
/// Look up the semantic kind of a term ID in the terms table (mul/fdiv/fmod are always 'int).
pub fn xan_term_kind(v: Val, terms: Val) -> Val {
    if ((!numberp(v)) || (!terms.contains_key(v))) {
        None
    } else {
        let d = terms.get(v);
        let tag = al_at(d, 0);
        if (al_eq(tag, sym("mul")) ||
            al_eq(tag, sym("fdiv-c")) ||
            al_eq(tag, sym("fmod-c")) ||
            al_eq(tag, sym("fdiv")) ||
            al_eq(tag, sym("fmod"))) {
            sym("int")
        } else if al_eq(tag, sym("var")) {
            al_at(d, 2)
        } else if al_eq(tag, sym("app")) {
            al_at(d, 3)
        } else {
            None
        }
    }
}

/// Return true if a term ID denotes an integer-typed symbolic term.
pub fn xan_term_is_int_p(v: Val, terms: Val) -> Val {
    al_eq(xan_term_kind(v, terms), sym("int"))
}

/// Kernel check verifying sparse coefficients are strictly ascending, non-zero, and reference int terms.
pub fn xan_lin_valid_coeffs_p(cs: Val, prev: Val, terms: Val) -> Val {
    if cs.is_none() {
        true
    } else if (!pairp(cs)) {
        None
    } else {
        let p = head(cs);
        if (!(pairp(p) &&
            numberp(head(p)) &&
            numberp(tail(p)) &&
            (!(tail(p) == 0)) &&
            (prev.is_none() || (prev < head(p))) &&
            al_truthy(xan_term_is_int_p(head(p), terms)))) {
            None
        } else {
            xan_lin_valid_coeffs_p(tail(cs), head(p), terms)
        }
    }
}

/// Kernel check verifying a linear inequality is canonically well-formed over integer terms.
pub fn xan_lin_valid_p(l: Val, terms: Val) -> Val {
    if pairp(l) {
        (if numberp(head(l)) { xan_lin_valid_coeffs_p(tail(l), None, terms) } else { None })
    } else {
        None
    }
}

/// Pure lexicographic order on sparse monomials (guarantees multiplicative monotonicity over Z[x]).
pub fn xan_mono_cmp(m1: Val, m2: Val) -> Val {
    if (m1.is_none() && m2.is_none()) {
        0
    } else if m1.is_none() {
        -1
    } else if m2.is_none() {
        1
    } else {
        let p1 = head(m1);
        let p2 = head(m2);
        let v1 = head(p1);
        let v2 = head(p2);
        let e1 = tail(p1);
        let e2 = tail(p2);
        if (v1 < v2) {
            1
        } else if (v1 > v2) {
            -1
        } else if (e1 < e2) {
            -1
        } else if (e1 > e2) {
            1
        } else {
            xan_mono_cmp(tail(m1), tail(m2))
        }
    }
}

/// Multiply two canonical sparse monomials by adding exponents of shared variables.
pub fn xan_mono_mul(m1: Val, m2: Val, acc: Val) -> Val {
    if m1.is_none() {
        xan_rev_append(acc, m2)
    } else if m2.is_none() {
        xan_rev_append(acc, m1)
    } else {
        let p1 = head(m1);
        let p2 = head(m2);
        let v1 = head(p1);
        let v2 = head(p2);
        if (v1 < v2) {
            xan_mono_mul(tail(m1), m2, cons(p1, acc))
        } else if (v1 > v2) {
            xan_mono_mul(m1, tail(m2), cons(p2, acc))
        } else {
            xan_mono_mul(tail(m1), tail(m2), cons(cons(v1, (tail(p1) + tail(p2))), acc))
        }
    }
}

/// Construct a constant multivariate integer polynomial (nil for 0).
pub fn xan_poly_const(k: Val) -> Val {
    if (k == 0) {
        None
    } else {
        vec![cons(None, k)]
    }
}

/// Construct a single-variable linear polynomial x_v over Z.
pub fn xan_poly_var(v: Val) -> Val {
    vec![cons(vec![cons(v, 1)], 1)]
}

/// Add two canonical lex-sorted multivariate polynomials over Z, cancelling zero terms.
pub fn xan_poly_add(p1: Val, p2: Val, acc: Val) -> Val {
    if p1.is_none() {
        xan_rev_append(acc, p2)
    } else if p2.is_none() {
        xan_rev_append(acc, p1)
    } else {
        let t1 = head(p1);
        let t2 = head(p2);
        let c = xan_mono_cmp(head(t1), head(t2));
        if (c < 0) {
            xan_poly_add(tail(p1), p2, cons(t1, acc))
        } else if (c > 0) {
            xan_poly_add(p1, tail(p2), cons(t2, acc))
        } else {
            let sc = (tail(t1) + tail(t2));
            if (sc == 0) {
                xan_poly_add(tail(p1), tail(p2), acc)
            } else {
                xan_poly_add(tail(p1), tail(p2), cons(cons(head(t1), sc), acc))
            }
        }
    }
}

/// Multiply every term of a multivariate polynomial by an exact BigInt scalar.
pub fn xan_poly_scale(p: Val, k: Val, acc: Val) -> Val {
    if ((k == 0) || p.is_none()) {
        reverse(acc)
    } else {
        let t0 = head(p);
        xan_poly_scale(tail(p), k, cons(cons(head(t0), (tail(t0) * k)), acc))
    }
}

/// Negate a multivariate integer polynomial.
pub fn xan_poly_neg(p: Val) -> Val {
    xan_poly_scale(p, -1, None)
}

/// Subtract two multivariate integer polynomials (p1 - p2).
pub fn xan_poly_sub(p1: Val, p2: Val) -> Val {
    xan_poly_add(p1, xan_poly_neg(p2), None)
}

/// Multiply a polynomial by a single (monomial, coefficient) term while preserving lex order.
pub fn xan_poly_mul_term(m: Val, k: Val, p: Val, acc: Val) -> Val {
    if p.is_none() {
        reverse(acc)
    } else {
        let t0 = head(p);
        xan_poly_mul_term(m, k, tail(p), cons(cons(xan_mono_mul(m, head(t0), None), (k * tail(t0))), acc))
    }
}

/// Accumulate partial term products for multivariate polynomial multiplication.
pub fn xan_poly_mul_loop(p1: Val, p2: Val, acc: Val) -> Val {
    if p1.is_none() {
        acc
    } else {
        let t0 = head(p1);
        let prod = xan_poly_mul_term(head(t0), tail(t0), p2, None);
        xan_poly_mul_loop(tail(p1), p2, xan_poly_add(acc, prod, None))
    }
}

/// Multiply two canonical multivariate integer polynomials over Z.
pub fn xan_poly_mul(p1: Val, p2: Val) -> Val {
    if (p1.is_none() || p2.is_none()) {
        None
    } else {
        xan_poly_mul_loop(p1, p2, None)
    }
}

/// Standalone Kernel Check for Pure Ring Polynomial Laws (law / bidi-law / verify-theorem)
/// Kernel check ensuring a polynomial law variable or let binder is a non-reserved symbol.
pub fn xan_k_poly_valid_binder_p(s: Val) -> Val {
    (symbolp(s) && ((!s.is_none()) && ((!(al_eq(s, true))) && (!al_truthy(xan_reserved_op_p(s))))))
}

/// Kernel ring evaluator compiling a pure (+, -, *, let, let*, progn) AST into a canonical polynomial over Z.
pub fn xan_k_poly_of_ast(expr: Val, env: Val) -> Val {
    if numberp(expr) {
        cons(true, xan_poly_const(expr))
    } else if symbolp(expr) {
        if ((!expr.is_none()) && (!(al_eq(expr, true))) && env.contains_key(expr)) {
            cons(true, env.get(expr))
        } else {
            cons(None, "unbound variable in polynomial law")
        }
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        let n = xan_proper_list_len(args);
        if env.contains_key(hd) {
            xan_err_cat("local variable cannot be called in polynomial law: ", hd.to_string())
        } else if al_eq(hd, sym("+")) {
            if (n < 2) {
                cons(None, "bad + arity")
            } else {
                xan_k_poly_fold_add(args, env, None)
            }
        } else if al_eq(hd, sym("*")) {
            if (n < 2) {
                cons(None, "bad * arity")
            } else {
                xan_k_poly_fold_mul(args, env, xan_poly_const(1))
            }
        } else if al_eq(hd, sym("-")) {
            if (n == 1) {
                xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), cons(true, xan_poly_neg(r)))
            } else if (n >= 2) {
                xan_let_ok((r0(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_sub(tail(args), env, r0))
            } else {
                cons(None, "bad - arity")
            }
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) {
            if ((n < 2) || (!al_truthy(xan_proper_list_p(head(args))))) {
                cons(None, "malformed let in law")
            } else {
                xan_let_ok((br(xan_k_poly_eval_par_binds(head(args), env, env, HashMap::new())))(), xan_k_poly_progn(tail(args), br))
            }
        } else if al_eq(hd, sym("let*")) {
            if ((n < 2) || (!al_truthy(xan_proper_list_p(head(args))))) {
                cons(None, "malformed let* in law")
            } else {
                xan_let_ok((br(xan_k_poly_eval_seq_binds(head(args), env)))(), xan_k_poly_progn(tail(args), br))
            }
        } else if (al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) {
            if args.is_none() {
                cons(None, "empty progn")
            } else {
                xan_k_poly_progn(args, env)
            }
        } else {
            xan_err_cat("non-polynomial op in law: ", hd.to_string())
        }
    } else {
        cons(None, "non-polynomial expr in law")
    }
}

/// Fold n-ary addition into a canonical polynomial in the kernel ring checker.
pub fn xan_k_poly_fold_add(args: Val, env: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, acc)
    } else {
        xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_add(tail(args), env, xan_poly_add(acc, r, None)))
    }
}

/// Fold n-ary multiplication into a canonical polynomial in the kernel ring checker.
pub fn xan_k_poly_fold_mul(args: Val, env: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, acc)
    } else {
        xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_mul(tail(args), env, xan_poly_mul(acc, r)))
    }
}

/// Fold left-associative subtraction into a canonical polynomial in the kernel ring checker.
pub fn xan_k_poly_fold_sub(args: Val, env: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, acc)
    } else {
        xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_sub(tail(args), env, xan_poly_sub(acc, r)))
    }
}

/// Evaluate parallel let/par-let bindings in the kernel ring evaluator while rejecting duplicate binders.
pub fn xan_k_poly_eval_par_binds(bs: Val, eval_env: Val, out_env: Val, seen: Val) -> Val {
    if bs.is_none() {
        cons(true, out_env)
    } else {
        let b = head(bs);
        if (!(pairp(b) && (xan_proper_list_len(b) == 2) && al_truthy(xan_k_poly_valid_binder_p(head(b))))) {
            cons(None, "bad let binding")
        } else if seen.contains_key(head(b)) {
            cons(None, "duplicate let binder")
        } else {
            xan_let_ok((vr(xan_k_poly_of_ast(head(tail(b)), eval_env)))(), xan_k_poly_eval_par_binds(tail(bs), eval_env, map_put(out_env, head(b), vr), map_put(seen, head(b), true)))
        }
    }
}

/// Evaluate sequential let* bindings in the kernel ring evaluator.
pub fn xan_k_poly_eval_seq_binds(bs: Val, env: Val) -> Val {
    if bs.is_none() {
        cons(true, env)
    } else {
        let b = head(bs);
        if (!(pairp(b) && (xan_proper_list_len(b) == 2) && al_truthy(xan_k_poly_valid_binder_p(head(b))))) {
            cons(None, "bad let* binding")
        } else {
            xan_let_ok((vr(xan_k_poly_of_ast(head(tail(b)), env)))(), xan_k_poly_eval_seq_binds(tail(bs), map_put(env, head(b), vr)))
        }
    }
}

/// Evaluate a progn/with-arena sequence in the kernel ring evaluator, checking every expression.
pub fn xan_k_poly_progn(xs: Val, env: Val) -> Val {
    if tail(xs).is_none() {
        xan_k_poly_of_ast(head(xs), env)
    } else {
        xan_let_ok((r(xan_k_poly_of_ast(head(xs), env)))(), xan_k_poly_progn(tail(xs), env))
    }
}

/// Map distinct law variables to fresh polynomial indeterminate IDs for kernel ring checking.
pub fn xan_k_make_poly_env(vars: Val, idx: Val, env: Val) -> Val {
    if vars.is_none() {
        cons(true, env)
    } else if (!pairp(vars)) {
        cons(None, None)
    } else {
        let v = head(vars);
        if ((!al_truthy(xan_k_poly_valid_binder_p(v))) || env.contains_key(v)) {
            cons(None, None)
        } else {
            xan_k_make_poly_env(tail(vars), al_wrap((idx + 1)), map_put(env, v, xan_poly_var(idx)))
        }
    }
}

/// Zero-trust kernel check certifying a ring identity (law/bidi-law/verify-theorem) by canonical polynomial equality.
pub fn xan_k_check_poly_law(vars: Val, lhs: Val, rhs: Val) -> Val {
    let er = xan_k_make_poly_env(vars, 0, HashMap::new());
    if head(er).is_none() {
        None
    } else {
        let env = tail(er);
        let pl = xan_k_poly_of_ast(lhs, env);
        let pr = xan_k_poly_of_ast(rhs, env);
        if al_truthy(head(pl)) {
            (if al_truthy(head(pr)) { (tail(pl) == tail(pr)) } else { None })
        } else {
            None
        }
    }
}

/// Kernel check for polynomial identity over bank + terms definitions
pub fn xan_k_poly_of_lin_rhs(v: Val, c0: Val, cs: Val, pmap: Val) -> Val {
    xan_k_poly_lin_loop(v, cs, pmap, xan_poly_const((0 - c0)))
}

/// Substitute existing polynomial definitions into the remaining terms of a linear equality RHS.
pub fn xan_k_poly_lin_loop(v: Val, cs: Val, pmap: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        let p = head(cs);
        let u = head(p);
        let c = tail(p);
        if (u == v) {
            xan_k_poly_lin_loop(v, tail(cs), pmap, acc)
        } else {
            let pu = al_map_get_or(pmap, u, xan_poly_var(u));
            let term = xan_poly_scale(pu, (0 - c), None);
            xan_k_poly_lin_loop(v, tail(cs), pmap, xan_poly_add(acc, term, None))
        }
    }
}

/// Zero-trust kernel replayer verifying acyclic lin-def and mul-def polynomial substitutions against the CG bank.
pub fn xan_k_poly_replay_defs(steps: Val, bank: Val, bank_n: Val, terms: Val, pmap: Val) -> Val {
    if steps.is_none() {
        cons(true, pmap)
    } else {
        let st = head(steps);
        let tag = (if pairp(st) { head(st) } else { None });
        if (al_eq(tag, sym("lin-def")) && (xan_proper_list_len(st) == 4)) {
            let v = nth(1, st);
            let i1 = nth(2, st);
            let i2 = nth(3, st);
            if ((!numberp(v)) ||
                pmap.contains_key(v) ||
                (!(al_truthy(xan_term_is_int_p(v, terms)))) ||
                (!numberp(i1)) ||
                (!numberp(i2)) ||
                (i1 < 0) ||
                (i1 >= bank_n) ||
                (i2 < 0) ||
                (i2 >= bank_n)) {
                cons(None, None)
            } else {
                let l1 = bank.get(i1);
                let l2 = bank.get(i2);
                let s = xan_lin_add(l1, l2);
                if ((head(s) == 0) && tail(s).is_none() && (xan_lin_coeff(tail(l1), v) == 1)) {
                    let pv = xan_k_poly_of_lin_rhs(v, head(l1), tail(l1), pmap);
                    xan_k_poly_replay_defs(tail(steps), bank, bank_n, terms, map_put(pmap, v, pv))
                } else {
                    cons(None, None)
                }
            }
        } else if (al_eq(tag, sym("mul-def")) && (xan_proper_list_len(st) == 2)) {
            let v = nth(1, st);
            if ((!numberp(v)) || pmap.contains_key(v) || (!terms.contains_key(v))) {
                cons(None, None)
            } else {
                let td = terms.get(v);
                if (!(al_eq(al_at(td, 0), sym("mul")))) {
                    cons(None, None)
                } else {
                    let va = al_at(td, 1);
                    let vb = al_at(td, 2);
                    if ((va == v) ||
                        (vb == v) ||
                        (!(al_truthy(xan_term_is_int_p(va, terms)))) ||
                        (!(al_truthy(xan_term_is_int_p(vb, terms))))) {
                        cons(None, None)
                    } else {
                        let pa = al_map_get_or(pmap, va, xan_poly_var(va));
                        let pb = al_map_get_or(pmap, vb, xan_poly_var(vb));
                        let pv = xan_poly_mul(pa, pb);
                        xan_k_poly_replay_defs(tail(steps), bank, bank_n, terms, map_put(pmap, v, pv))
                    }
                }
            }
        } else {
            cons(None, None)
        }
    }
}

/// Zero-trust kernel check proving v1 = v2 via replayed linear and multiplicative polynomial definitions.
pub fn xan_k_check_poly_def_eq(bank: Val, bank_n: Val, terms: Val, v1: Val, v2: Val, def_steps: Val) -> Val {
    if ((!(al_truthy(xan_term_is_int_p(v1, terms)))) ||
        (!(al_truthy(xan_term_is_int_p(v2, terms)))) ||
        (!al_truthy(xan_proper_list_p(def_steps)))) {
        None
    } else {
        let r = xan_k_poly_replay_defs(def_steps, bank, bank_n, terms, HashMap::new());
        if head(r).is_none() {
            None
        } else {
            let pmap = tail(r);
            let p1 = al_map_get_or(pmap, v1, xan_poly_var(v1));
            let p2 = al_map_get_or(pmap, v2, xan_poly_var(v2));
            (p1 == p2)
        }
    }
}

/// Helper: check if pair (t1 . t2) or (t2 . t1) is in list of pairs (exact BigInt =)
pub fn xan_pair_mem_sym_p(xs: Val, a: Val, b: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let p = head(xs);
        if (((head(p) == a) && (tail(p) == b)) || ((head(p) == b) && (tail(p) == a))) {
            true
        } else {
            xan_pair_mem_sym_p(tail(xs), a, b)
        }
    }
}

/// Return true for exact integer vector kinds (i64vec, i32vec, u8vec), excluding quantizing f32vec.
pub fn xan_exact_int_vec_kind_p(vt: Val) -> Val {
    (al_eq(vt, sym("i64vec")) || (al_eq(vt, sym("i32vec")) || al_eq(vt, sym("u8vec"))))
}

/// Kernel check proving two terms are semantically disjoint (distinct ADT ctors, bool lits, or exact str/sym lits).
pub fn xan_terms_disjoint_p(t1: Val, t2: Val, terms: Val) -> Val {
    if ((!numberp(t1)) || (!numberp(t2)) || (!terms.contains_key(t1)) || (!terms.contains_key(t2))) {
        None
    } else {
        let d1 = terms.get(t1);
        let d2 = terms.get(t2);
        if (al_eq(al_at(d1, 0), sym("app")) && al_eq(al_at(d2, 0), sym("app"))) {
            let op1 = al_at(d1, 1);
            let op2 = al_at(d2, 1);
            if (pairp(op1) && al_eq(head(op1), sym("ctor")) && pairp(op2) && al_eq(head(op2), sym("ctor"))) {
                (!(al_eq(tail(op1), tail(op2))))
            } else if (pairp(op1) &&
                al_eq(head(op1), sym("bool-lit")) &&
                pairp(op2) &&
                al_eq(head(op2), sym("bool-lit"))) {
                (!(al_eq(tail(op1), tail(op2))))
            } else if (pairp(op1) && al_eq(head(op1), sym("lit")) && pairp(op2) && al_eq(head(op2), sym("lit"))) {
                let k1 = al_at(d1, 3);
                let k2 = al_at(d2, 3);
                (
                    (al_eq(k1, sym("str")) || al_eq(k1, sym("sym"))) &&
                    (al_eq(k1, k2) && (!(tail(op1) == tail(op2))))
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Kernel Term-Equality Checker (xan-k-check-teq) -- enforces matching term kinds + exact int checks
/// Kernel helper verifying pointwise term-equality proofs across argument lists for congruence.
pub fn xan_k_check_teq_list(hyps_le: Val, hyps_teq: Val, terms: Val, pfs: Val, a1: Val, a2: Val, depth: Val) -> Val {
    if (pfs.is_none() && a1.is_none() && a2.is_none()) {
        true
    } else if ((!pairp(pfs)) || (!pairp(a1)) || (!pairp(a2))) {
        None
    } else {
        if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, head(pfs), head(a1), head(a2), al_wrap((depth + 1)))) {
            xan_k_check_teq_list(hyps_le, hyps_teq, terms, tail(pfs), tail(a1), tail(a2), depth)
        } else {
            None
        }
    }
}

/// Zero-trust kernel checker for term-equality proofs (refl, hyp, sym, trans, congr, lia-eq, struct-proj, vec axioms, ctor-inj).
pub fn xan_k_check_teq(hyps_le: Val, hyps_teq: Val, terms: Val, pf: Val, t1: Val, t2: Val, depth: Val) -> Val {
    if ((depth > 64) ||
        (!pairp(pf)) ||
        (!al_truthy(xan_proper_list_p(pf))) ||
        (!numberp(t1)) ||
        (!numberp(t2)) ||
        (!terms.contains_key(t1)) ||
        (!terms.contains_key(t2)) ||
        (!(xan_term_kind(t1, terms) == xan_term_kind(t2, terms)))) {
        None
    } else {
        let tag = head(pf);
        if al_eq(tag, sym("refl")) {
            (t1 == t2)
        } else if al_eq(tag, sym("hyp")) {
            xan_pair_mem_sym_p(hyps_teq, t1, t2)
        } else if (al_eq(tag, sym("sym")) && (xan_proper_list_len(pf) == 2)) {
            xan_k_check_teq(hyps_le, hyps_teq, terms, head(tail(pf)), t2, t1, al_wrap((depth + 1)))
        } else if (al_eq(tag, sym("trans")) && (xan_proper_list_len(pf) == 4)) {
            let mid = nth(1, pf);
            if numberp(mid) {
                if terms.contains_key(mid) {
                    if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, nth(2, pf), t1, mid, al_wrap((depth + 1)))) {
                        xan_k_check_teq(hyps_le, hyps_teq, terms, nth(3, pf), mid, t2, al_wrap((depth + 1)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (al_eq(tag, sym("congr")) && (xan_proper_list_len(pf) == 2)) {
            let d1 = terms.get(t1);
            let d2 = terms.get(t2);
            if al_eq(al_at(d1, 0), sym("app")) {
                if al_eq(al_at(d2, 0), sym("app")) {
                    if (al_at(d1, 1) == al_at(d2, 1)) {
                        if al_truthy(xan_proper_list_p(head(tail(pf)))) {
                            xan_k_check_teq_list(hyps_le, hyps_teq, terms, head(tail(pf)), al_at(d1, 2), al_at(d2, 2), depth)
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
        } else if (al_eq(tag, sym("lia-eq")) && (xan_proper_list_len(pf) == 3)) {
            if (!(al_truthy(xan_term_is_int_p(t1, terms)) && al_truthy(xan_term_is_int_p(t2, terms)))) {
                None
            } else {
                let lt_ineq = xan_lin_add(xan_lin_sub(xan_lin_var(t1), xan_lin_var(t2)), xan_lin_const(1));
                let gt_ineq = xan_lin_add(xan_lin_sub(xan_lin_var(t2), xan_lin_var(t1)), xan_lin_const(1));
                if al_truthy(xan_k_check_refutation(cons(lt_ineq, hyps_le), hyps_teq, None, terms, nth(1, pf), al_wrap((depth + 1)))) {
                    xan_k_check_refutation(cons(gt_ineq, hyps_le), hyps_teq, None, terms, nth(2, pf), al_wrap((depth + 1)))
                } else {
                    None
                }
            }
        } else if (al_eq(tag, sym("struct-proj")) && (xan_proper_list_len(pf) == 2)) {
            let idx = head(tail(pf));
            let d1 = terms.get(t1);
            if (!(numberp(idx) &&
                (idx >= 0) &&
                al_eq(al_at(d1, 0), sym("app")) &&
                pairp(al_at(d1, 1)) &&
                al_eq(head(al_at(d1, 1)), sym("sget")) &&
                (xan_proper_list_len(al_at(d1, 2)) == 1))) {
                None
            } else {
                let op1 = tail(al_at(d1, 1));
                let sn1 = head(op1);
                let fi1 = tail(op1);
                let arg = head(al_at(d1, 2));
                if (!((fi1 == idx) && terms.contains_key(arg))) {
                    None
                } else {
                    let da = terms.get(arg);
                    (
                        al_eq(al_at(da, 0), sym("app")) &&
                        (
                            pairp(al_at(da, 1)) &&
                            (
                                al_eq(head(al_at(da, 1)), sym("smake")) &&
                                (
                                    al_eq(tail(al_at(da, 1)), sn1) &&
                                    ((idx < xan_proper_list_len(al_at(da, 2))) && (nth(idx, al_at(da, 2)) == t2))
                                )
                            )
                        )
                    )
                }
            }
        } else if (al_eq(tag, sym("vec-ref-set-same")) && (xan_proper_list_len(pf) == 5)) {
            let eq_ij = nth(1, pf);
            let vlen_id = nth(2, pf);
            let cert_ge0 = nth(3, pf);
            let cert_lt = nth(4, pf);
            let d1 = terms.get(t1);
            if (!(al_eq(al_at(d1, 0), sym("app")) &&
                pairp(al_at(d1, 1)) &&
                al_eq(head(al_at(d1, 1)), sym("vref")) &&
                al_truthy(xan_exact_int_vec_kind_p(tail(al_at(d1, 1)))) &&
                (xan_proper_list_len(al_at(d1, 2)) == 2))) {
                None
            } else {
                let vt = tail(al_at(d1, 1));
                let vs = nth(0, al_at(d1, 2));
                let j = nth(1, al_at(d1, 2));
                if (!(terms.contains_key(vs) &&
                    terms.contains_key(vlen_id) &&
                    al_truthy(xan_term_is_int_p(j, terms)) &&
                    al_truthy(xan_term_is_int_p(vlen_id, terms)))) {
                    None
                } else {
                    let ds = terms.get(vs);
                    let dl = terms.get(vlen_id);
                    if (!(al_eq(al_at(ds, 0), sym("app")) &&
                        pairp(al_at(ds, 1)) &&
                        al_eq(head(al_at(ds, 1)), sym("vset")) &&
                        al_eq(tail(al_at(ds, 1)), vt) &&
                        (xan_proper_list_len(al_at(ds, 2)) == 3) &&
                        al_eq(al_at(dl, 0), sym("app")) &&
                        al_eq(al_at(dl, 1), sym("vlen")) &&
                        (xan_proper_list_len(al_at(dl, 2)) == 1) &&
                        (head(al_at(dl, 2)) == nth(0, al_at(ds, 2))))) {
                        None
                    } else {
                        let i = nth(1, al_at(ds, 2));
                        let x = nth(2, al_at(ds, 2));
                        if (x == t2) {
                            if al_truthy(xan_term_is_int_p(i, terms)) {
                                if al_truthy(xan_term_is_int_p(x, terms)) {
                                    if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, eq_ij, i, j, al_wrap((depth + 1)))) {
                                        if al_truthy(xan_k_check_refutation(cons(xan_lin_add(xan_lin_var(i), xan_lin_const(1)), hyps_le), hyps_teq, None, terms, cert_ge0, al_wrap((depth + 1)))) {
                                            xan_k_check_refutation(cons(xan_lin_sub(xan_lin_var(vlen_id), xan_lin_var(i)), hyps_le), hyps_teq, None, terms, cert_lt, al_wrap((depth + 1)))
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
            }
        } else if (al_eq(tag, sym("vec-ref-make")) && (xan_proper_list_len(pf) == 3)) {
            let cert_ge0 = nth(1, pf);
            let cert_lt = nth(2, pf);
            let d1 = terms.get(t1);
            if (!(al_eq(al_at(d1, 0), sym("app")) &&
                pairp(al_at(d1, 1)) &&
                al_eq(head(al_at(d1, 1)), sym("vref")) &&
                al_truthy(xan_exact_int_vec_kind_p(tail(al_at(d1, 1)))) &&
                (xan_proper_list_len(al_at(d1, 2)) == 2))) {
                None
            } else {
                let vt = tail(al_at(d1, 1));
                let vm = nth(0, al_at(d1, 2));
                let j = nth(1, al_at(d1, 2));
                if (!(terms.contains_key(vm) && al_truthy(xan_term_is_int_p(j, terms)))) {
                    None
                } else {
                    let dm = terms.get(vm);
                    if (!(al_eq(al_at(dm, 0), sym("app")) &&
                        pairp(al_at(dm, 1)) &&
                        al_eq(head(al_at(dm, 1)), sym("vmake")) &&
                        al_eq(tail(al_at(dm, 1)), vt) &&
                        (xan_proper_list_len(al_at(dm, 2)) == 2))) {
                        None
                    } else {
                        let n = nth(0, al_at(dm, 2));
                        let x = nth(1, al_at(dm, 2));
                        if (x == t2) {
                            if al_truthy(xan_term_is_int_p(n, terms)) {
                                if al_truthy(xan_term_is_int_p(x, terms)) {
                                    if al_truthy(xan_k_check_refutation(cons(xan_lin_add(xan_lin_var(j), xan_lin_const(1)), hyps_le), hyps_teq, None, terms, cert_ge0, al_wrap((depth + 1)))) {
                                        xan_k_check_refutation(cons(xan_lin_sub(xan_lin_var(n), xan_lin_var(j)), hyps_le), hyps_teq, None, terms, cert_lt, al_wrap((depth + 1)))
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
            }
        } else if (al_eq(tag, sym("ctor-inj")) && (xan_proper_list_len(pf) == 5)) {
            let c1 = nth(1, pf);
            let c2 = nth(2, pf);
            let idx = nth(3, pf);
            let eq_c = nth(4, pf);
            if (!(numberp(c1) &&
                numberp(c2) &&
                terms.contains_key(c1) &&
                terms.contains_key(c2) &&
                numberp(idx) &&
                (idx >= 0))) {
                None
            } else {
                let d1 = terms.get(c1);
                let d2 = terms.get(c2);
                if al_eq(al_at(d1, 0), sym("app")) {
                    if al_eq(al_at(d2, 0), sym("app")) {
                        if pairp(al_at(d1, 1)) {
                            if al_eq(head(al_at(d1, 1)), sym("ctor")) {
                                if (al_at(d1, 1) == al_at(d2, 1)) {
                                    if (idx < xan_proper_list_len(al_at(d1, 2))) {
                                        if (idx < xan_proper_list_len(al_at(d2, 2))) {
                                            if (nth(idx, al_at(d1, 2)) == t1) {
                                                if (nth(idx, al_at(d2, 2)) == t2) {
                                                    xan_k_check_teq(hyps_le, hyps_teq, terms, eq_c, c1, c2, al_wrap((depth + 1)))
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
        } else {
            None
        }
    }
}

/// Kernel CG Bank Loader & Step Replayer
/// Load initial linear inequality hypotheses into the kernel's 0-indexed CG proof bank.
pub fn xan_k_load_bank(hyps: Val, idx: Val, bank: Val) -> Val {
    if hyps.is_none() {
        cons(idx, bank)
    } else {
        xan_k_load_bank(tail(hyps), al_wrap((idx + 1)), map_put(bank, idx, head(hyps)))
    }
}

/// Kernel check computing a strictly positive-weight Farkas linear combination of existing bank inequalities.
pub fn xan_k_eval_comb(wlist: Val, bank: Val, bank_n: Val, acc: Val) -> Val {
    if wlist.is_none() {
        cons(true, acc)
    } else if (!pairp(wlist)) {
        cons(None, None)
    } else {
        let p = head(wlist);
        if (!(pairp(p) &&
            numberp(head(p)) &&
            numberp(tail(p)) &&
            (head(p) >= 0) &&
            (head(p) < bank_n) &&
            (tail(p) > 0))) {
            cons(None, None)
        } else {
            let scaled = xan_lin_scale(bank.get(head(p)), tail(p));
            xan_k_eval_comb(tail(wlist), bank, bank_n, xan_lin_add(acc, scaled))
        }
    }
}

/// Check if inequality is strictly single-variable s*x_v + k <= 0 with s in {1, -1}
pub fn xan_k_extract_unit_bound(lin: Val, expected_v: Val) -> Val {
    let cs = tail(lin);
    if (pairp(cs) && tail(cs).is_none() && (head(head(cs)) == expected_v)) {
        let s = tail(head(cs));
        if ((s == 1) || (s == -1)) {
            cons(s, head(lin))
        } else {
            None
        }
    } else {
        None
    }
}

/// Zero-trust kernel step replayer verifying comb, div, mccormick, mul-const, mul-sq, fdiv/fmod, poly-eq, and teq-le deductions.
pub fn xan_k_replay_cg(steps: Val, bank: Val, bank_n: Val, hyps_le: Val, hyps_teq: Val, terms: Val, depth: Val) -> Val {
    if steps.is_none() {
        cons(true, cons(bank_n, bank))
    } else if (!pairp(steps)) {
        cons(None, None)
    } else {
        let st = head(steps);
        let tag = (if (pairp(st) && al_truthy(xan_proper_list_p(st))) { head(st) } else { None });
        if (al_eq(tag, sym("comb")) &&
            (xan_proper_list_len(st) == 2) &&
            pairp(head(tail(st))) &&
            al_truthy(xan_proper_list_p(head(tail(st))))) {
            let cr = xan_k_eval_comb(head(tail(st)), bank, bank_n, xan_lin_const(0));
            if head(cr).is_none() {
                cons(None, None)
            } else {
                xan_k_replay_cg(tail(steps), map_put(bank, bank_n, tail(cr)), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
            }
        } else if (al_eq(tag, sym("div")) && (xan_proper_list_len(st) == 3)) {
            let idx = nth(1, st);
            let d = nth(2, st);
            if (!(numberp(idx) && numberp(d) && (idx >= 0) && (idx < bank_n) && (d > 0))) {
                cons(None, None)
            } else {
                let res = xan_lin_cg_div(bank.get(idx), d);
                if res.is_none() {
                    cons(None, None)
                } else {
                    xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                }
            }
        } else if (al_eq(tag, sym("mccormick")) && (xan_proper_list_len(st) == 4)) {
            let mv = nth(1, st);
            let i1 = nth(2, st);
            let i2 = nth(3, st);
            if (!(numberp(mv) &&
                terms.contains_key(mv) &&
                numberp(i1) &&
                numberp(i2) &&
                (i1 >= 0) &&
                (i1 < bank_n) &&
                (i2 >= 0) &&
                (i2 < bank_n))) {
                cons(None, None)
            } else {
                let td = terms.get(mv);
                if (!(al_eq(al_at(td, 0), sym("mul")))) {
                    cons(None, None)
                } else {
                    let va = al_at(td, 1);
                    let vb = al_at(td, 2);
                    if (!(al_truthy(xan_term_is_int_p(va, terms)) && al_truthy(xan_term_is_int_p(vb, terms)))) {
                        cons(None, None)
                    } else {
                        let b1 = xan_k_extract_unit_bound(bank.get(i1), va);
                        let b2 = xan_k_extract_unit_bound(bank.get(i2), vb);
                        if (b1.is_none() || b2.is_none()) {
                            cons(None, None)
                        } else {
                            let s1 = head(b1);
                            let k1 = tail(b1);
                            let s2 = head(b2);
                            let k2 = tail(b2);
                            let l0 = xan_lin_const((0 - (k1 * k2)));
                            let l1 = xan_lin_add(l0, xan_lin_var_c(mv, (0 - (s1 * s2))));
                            let l2 = xan_lin_add(l1, xan_lin_var_c(va, (0 - (s1 * k2))));
                            let l3 = xan_lin_add(l2, xan_lin_var_c(vb, (0 - (s2 * k1))));
                            xan_k_replay_cg(tail(steps), map_put(bank, bank_n, l3), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                        }
                    }
                }
            }
        } else if (al_eq(tag, sym("mul-const")) && (xan_proper_list_len(st) == 6)) {
            let mv = nth(1, st);
            let wa = nth(2, st);
            let i1 = nth(3, st);
            let i2 = nth(4, st);
            let side = nth(5, st);
            if (!(numberp(mv) &&
                terms.contains_key(mv) &&
                numberp(wa) &&
                ((wa == 0) || (wa == 1)) &&
                numberp(side) &&
                ((side == 1) || (side == -1)) &&
                numberp(i1) &&
                numberp(i2) &&
                (i1 >= 0) &&
                (i1 < bank_n) &&
                (i2 >= 0) &&
                (i2 < bank_n))) {
                cons(None, None)
            } else {
                let td = terms.get(mv);
                if (!(al_eq(al_at(td, 0), sym("mul")))) {
                    cons(None, None)
                } else {
                    let va = al_at(td, 1);
                    let vb = al_at(td, 2);
                    if (!(al_truthy(xan_term_is_int_p(va, terms)) && al_truthy(xan_term_is_int_p(vb, terms)))) {
                        cons(None, None)
                    } else {
                        let vc = (if (wa == 0) { va } else { vb });
                        let vo = (if (wa == 0) { vb } else { va });
                        let b1 = xan_k_extract_unit_bound(bank.get(i1), vc);
                        let b2 = xan_k_extract_unit_bound(bank.get(i2), vc);
                        if ((!b1.is_none()) &&
                            (!b2.is_none()) &&
                            (head(b1) == 1) &&
                            (head(b2) == -1) &&
                            ((tail(b1) + tail(b2)) == 0)) {
                            let c = tail(b2);
                            let eq_lin = xan_lin_sub(xan_lin_var(mv), xan_lin_var_c(vo, c));
                            let res = (if (side == 1) { eq_lin } else { xan_lin_neg(eq_lin) });
                            xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                        } else {
                            cons(None, None)
                        }
                    }
                }
            }
        } else if (al_eq(tag, sym("mul-sq")) && (xan_proper_list_len(st) == 2)) {
            let mv = nth(1, st);
            if (!(numberp(mv) && terms.contains_key(mv))) {
                cons(None, None)
            } else {
                let td = terms.get(mv);
                if (al_eq(al_at(td, 0), sym("mul")) &&
                    (al_at(td, 1) == al_at(td, 2)) &&
                    al_truthy(xan_term_is_int_p(al_at(td, 1), terms))) {
                    xan_k_replay_cg(tail(steps), map_put(bank, bank_n, xan_lin_var_c(mv, -1)), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                } else {
                    cons(None, None)
                }
            }
        } else if (al_eq(tag, sym("fdiv-c")) && (xan_proper_list_len(st) == 3)) {
            let qv = nth(1, st);
            let w = nth(2, st);
            if (!(numberp(qv) && terms.contains_key(qv) && numberp(w) && ((w == 1) || (w == 2)))) {
                cons(None, None)
            } else {
                let td = terms.get(qv);
                if (!(al_eq(al_at(td, 0), sym("fdiv-c")))) {
                    cons(None, None)
                } else {
                    let va = al_at(td, 1);
                    let d = al_at(td, 2);
                    if ((!(al_truthy(xan_term_is_int_p(va, terms)))) || (!numberp(d)) || (d == 0)) {
                        cons(None, None)
                    } else {
                        let res = (if (d > 0) { if (w == 1) {
                            xan_lin_sub(xan_lin_var_c(qv, d), xan_lin_var(va))
                        } else {
                            xan_lin_add(xan_lin_sub(xan_lin_var(va), xan_lin_var_c(qv, d)), xan_lin_const((1 - d)))
                        } } else { (if (w == 1) { xan_lin_sub(xan_lin_var(va), xan_lin_var_c(qv, d)) } else { xan_lin_add(xan_lin_sub(xan_lin_var_c(qv, d), xan_lin_var(va)), xan_lin_const((d + 1))) }) });
                        xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                    }
                }
            }
        } else if (al_eq(tag, sym("fmod-c")) && (xan_proper_list_len(st) == 4)) {
            let rv = nth(1, st);
            let qv = nth(2, st);
            let w = nth(3, st);
            if (!(numberp(rv) &&
                numberp(qv) &&
                terms.contains_key(rv) &&
                terms.contains_key(qv) &&
                numberp(w) &&
                (w >= 1) &&
                (w <= 4))) {
                cons(None, None)
            } else {
                let tr = terms.get(rv);
                let tq = terms.get(qv);
                if (!(al_eq(al_at(tr, 0), sym("fmod-c")) &&
                    al_eq(al_at(tq, 0), sym("fdiv-c")) &&
                    (al_at(tr, 1) == al_at(tq, 1)) &&
                    al_truthy(xan_term_is_int_p(al_at(tr, 1), terms)) &&
                    numberp(al_at(tr, 2)) &&
                    numberp(al_at(tq, 2)) &&
                    (al_at(tr, 2) == al_at(tq, 2)) &&
                    (!(al_at(tr, 2) == 0)))) {
                    cons(None, None)
                } else {
                    let va = al_at(tr, 1);
                    let d = al_at(tr, 2);
                    let res = (if (w == 1) { xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(va)), xan_lin_var_c(qv, d)) } else { (if (w == 2) { xan_lin_sub(xan_lin_sub(xan_lin_var(va), xan_lin_var(rv)), xan_lin_var_c(qv, d)) } else { (if (w == 3) { (if (d > 0) { xan_lin_var_c(rv, -1) } else { xan_lin_var(rv) }) } else { if (d > 0) {
                        xan_lin_add(xan_lin_var(rv), xan_lin_const((1 - d)))
                    } else {
                        xan_lin_add(xan_lin_var_c(rv, -1), xan_lin_const((d + 1)))
                    } }) }) });
                    xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                }
            }
        } else if (al_eq(tag, sym("fdiv-var")) && (xan_proper_list_len(st) == 6)) {
            let qv = nth(1, st);
            let rv = nth(2, st);
            let pv = nth(3, st);
            let isign = nth(4, st);
            let w = nth(5, st);
            if (!(numberp(qv) &&
                numberp(rv) &&
                numberp(pv) &&
                terms.contains_key(qv) &&
                terms.contains_key(rv) &&
                terms.contains_key(pv) &&
                numberp(isign) &&
                (isign >= 0) &&
                (isign < bank_n) &&
                numberp(w) &&
                (w >= 1) &&
                (w <= 4))) {
                cons(None, None)
            } else {
                let tq = terms.get(qv);
                let tr = terms.get(rv);
                let tp = terms.get(pv);
                if (!(al_eq(al_at(tq, 0), sym("fdiv")) &&
                    al_eq(al_at(tr, 0), sym("fmod")) &&
                    al_eq(al_at(tp, 0), sym("mul")) &&
                    (al_at(tq, 1) == al_at(tr, 1)) &&
                    (al_at(tq, 2) == al_at(tr, 2)) &&
                    (al_at(tp, 1) == qv) &&
                    (al_at(tp, 2) == al_at(tq, 2)) &&
                    al_truthy(xan_term_is_int_p(al_at(tq, 1), terms)) &&
                    al_truthy(xan_term_is_int_p(al_at(tq, 2), terms)))) {
                    cons(None, None)
                } else {
                    let va = al_at(tq, 1);
                    let vd = al_at(tq, 2);
                    let sb = xan_k_extract_unit_bound(bank.get(isign), vd);
                    let is_pos = ((!sb.is_none()) && ((head(sb) == -1) && (tail(sb) >= 1)));
                    let is_neg = ((!sb.is_none()) && ((head(sb) == 1) && (tail(sb) >= 1)));
                    if (!(al_truthy(is_pos) || al_truthy(is_neg))) {
                        cons(None, None)
                    } else {
                        let res = (if (w == 1) { xan_lin_sub(xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)), xan_lin_var(va)) } else { (if (w == 2) { xan_lin_sub(xan_lin_var(va), xan_lin_add(xan_lin_var(pv), xan_lin_var(rv))) } else { (if (w == 3) { (if al_truthy(is_pos) { xan_lin_var_c(rv, -1) } else { xan_lin_var(rv) }) } else { if al_truthy(is_pos) {
                            xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(vd)), xan_lin_const(1))
                        } else {
                            xan_lin_add(xan_lin_sub(xan_lin_var(vd), xan_lin_var(rv)), xan_lin_const(1))
                        } }) }) });
                        xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                    }
                }
            }
        } else if (al_eq(tag, sym("poly-eq")) && (xan_proper_list_len(st) == 5)) {
            let v1 = nth(1, st);
            let v2 = nth(2, st);
            let dsteps = nth(3, st);
            let side = nth(4, st);
            if (numberp(side) &&
                ((side == 1) || (side == -1)) &&
                al_truthy(xan_proper_list_p(dsteps)) &&
                al_truthy(xan_k_check_poly_def_eq(bank, bank_n, terms, v1, v2, dsteps))) {
                let res = if (side == 1) {
                    xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                } else {
                    xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                };
                xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
            } else {
                cons(None, None)
            }
        } else if (al_eq(tag, sym("teq-le")) && (xan_proper_list_len(st) == 5)) {
            let v1 = nth(1, st);
            let v2 = nth(2, st);
            let epf = nth(3, st);
            let side = nth(4, st);
            if (numberp(side) &&
                ((side == 1) || (side == -1)) &&
                al_truthy(xan_term_is_int_p(v1, terms)) &&
                al_truthy(xan_term_is_int_p(v2, terms)) &&
                al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, epf, v1, v2, al_wrap((depth + 1))))) {
                let res = if (side == 1) {
                    xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                } else {
                    xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                };
                xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
            } else {
                cons(None, None)
            }
        } else {
            cons(None, None)
        }
    }
}

/// Main Zero-Trust Proof Kernel Entrypoint
pub fn xan_k_check_refutation(hyps_le: Val, hyps_teq: Val, hyps_tne: Val, terms: Val, cert: Val, depth: Val) -> Val {
    if ((depth > 64) || (!pairp(cert)) || (!al_truthy(xan_proper_list_p(cert)))) {
        None
    } else {
        let tag = head(cert);
        if (al_eq(tag, sym("cg")) && (xan_proper_list_len(cert) == 3)) {
            let steps = nth(1, cert);
            let cidx = nth(2, cert);
            if (!al_truthy(xan_proper_list_p(steps))) {
                None
            } else {
                let loaded = xan_k_load_bank(hyps_le, 0, HashMap::new());
                let rr = xan_k_replay_cg(steps, tail(loaded), head(loaded), hyps_le, hyps_teq, terms, depth);
                if head(rr).is_none() {
                    None
                } else {
                    let bn = head(tail(rr));
                    let bk = tail(tail(rr));
                    if numberp(cidx) {
                        if (cidx >= 0) {
                            (if (cidx < bn) { xan_lin_is_contra_p(bk.get(cidx)) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        } else if (al_eq(tag, sym("split")) && (xan_proper_list_len(cert) == 5)) {
            let lexpr = nth(1, cert);
            let k = nth(2, cert);
            let lcert = nth(3, cert);
            let rcert = nth(4, cert);
            if (!(al_truthy(xan_lin_valid_p(lexpr, terms)) && numberp(k))) {
                None
            } else {
                let left_le = xan_lin_add(lexpr, xan_lin_const((0 - k)));
                let right_le = xan_lin_add(xan_lin_neg(lexpr), xan_lin_const((k + 1)));
                if al_truthy(xan_k_check_refutation(cons(left_le, hyps_le), hyps_teq, hyps_tne, terms, lcert, al_wrap((depth + 1)))) {
                    xan_k_check_refutation(cons(right_le, hyps_le), hyps_teq, hyps_tne, terms, rcert, al_wrap((depth + 1)))
                } else {
                    None
                }
            }
        } else if (al_eq(tag, sym("teq-contra")) && (xan_proper_list_len(cert) == 4)) {
            let t1 = nth(1, cert);
            let t2 = nth(2, cert);
            let epf = nth(3, cert);
            if numberp(t1) {
                if numberp(t2) {
                    if al_truthy(xan_pair_mem_sym_p(hyps_tne, t1, t2)) {
                        xan_k_check_teq(hyps_le, hyps_teq, terms, epf, t1, t2, al_wrap((depth + 1)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (al_eq(tag, sym("ctor-disjoint")) && (xan_proper_list_len(cert) == 4)) {
            let t1 = nth(1, cert);
            let t2 = nth(2, cert);
            let epf = nth(3, cert);
            if numberp(t1) {
                if numberp(t2) {
                    if al_truthy(xan_terms_disjoint_p(t1, t2, terms)) {
                        xan_k_check_teq(hyps_le, hyps_teq, terms, epf, t1, t2, al_wrap((depth + 1)))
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

/// Append a directed equality-proof edge to one node's adjacency list in the CC proof graph.
pub fn xan_s_adj_add_one(adj: Val, a: Val, b: Val, pf: Val) -> Val {
    map_put(adj, a, cons(cons(b, pf), adj.get(a)))
}

/// Insert a bidirectional equality proof edge (forward and sym) into the CC proof graph.
pub fn xan_s_adj_add(adj: Val, a: Val, b: Val, pf: Val) -> Val {
    if (a == b) {
        adj
    } else {
        xan_s_adj_add_one(xan_s_adj_add_one(adj, a, b, pf), b, a, vec![sym("sym"), pf])
    }
}

/// Seed the congruence-closure proof graph with all path term-equality hypotheses.
pub fn xan_s_cc_init_hyps(hyps_teq: Val, adj: Val) -> Val {
    if hyps_teq.is_none() {
        adj
    } else {
        let p = head(hyps_teq);
        xan_s_cc_init_hyps(tail(hyps_teq), xan_s_adj_add(adj, head(p), tail(p), vec![sym("hyp")]))
    }
}

/// O(1) amortized two-stack BFS shortest path from src to dst in adj -> proof or nil
pub fn xan_s_cc_bfs_step(edges: Val, cur: i64, pf: Val, qfront: Val, qback: Val, dst: i64, adj: Val, visited: XanIntUSet) -> Val {
    if (!edges.is_none()) {
        let e = head(edges);
        let nxt = head(e);
        let epf = tail(e);
        if visited.contains_key(nxt) {
            xan_s_cc_bfs_step(tail(edges), cur, pf, qfront, qback, dst, adj, visited)
        } else {
            let npf = (if al_eq(head(pf), sym("refl")) { epf } else { vec![sym("trans"), cur, pf, epf] });
            if (nxt == dst) {
                npf
            } else {
                xan_s_cc_bfs_step(tail(edges), cur, pf, qfront, cons(cons(nxt, npf), qback), dst, adj, map_put(visited, nxt, true))
            }
        }
    } else if (!qfront.is_none()) {
        let item = head(qfront);
        let ncur = head(item);
        let npf = tail(item);
        if (ncur == dst) {
            npf
        } else {
            xan_s_cc_bfs_step(adj.get(ncur), ncur, npf, tail(qfront), qback, dst, adj, visited)
        }
    } else if (!qback.is_none()) {
        let nf = reverse(qback);
        let item = head(nf);
        let ncur = head(item);
        let npf = tail(item);
        if (ncur == dst) {
            npf
        } else {
            xan_s_cc_bfs_step(adj.get(ncur), ncur, npf, tail(nf), None, dst, adj, visited)
        }
    } else {
        None
    }
}

/// Query the CC proof graph for a shortest certified term-equality proof between two term IDs.
pub fn xan_s_cc_find_proof(adj: Val, src: Val, dst: Val) -> Val {
    if (src == dst) {
        vec![sym("refl"), src]
    } else if ((adj.len() == 0) || adj.get(src).is_none() || adj.get(dst).is_none()) {
        None
    } else {
        let v0: XanIntUSet = map_put(HashMap::new(), src, true);
        xan_s_cc_bfs_step(adj.get(src), src, vec![sym("refl"), src], None, None, dst, adj, v0)
    }
}

/// Add struct-proj edges directly from terms table
pub fn xan_s_cc_add_struct_projs(tids: Val, terms: Val, adj: Val) -> Val {
    if tids.is_none() {
        adj
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        if (al_eq(al_at(td, 0), sym("app")) &&
            pairp(al_at(td, 1)) &&
            al_eq(head(al_at(td, 1)), sym("sget")) &&
            (xan_proper_list_len(al_at(td, 2)) == 1)) {
            let op = tail(al_at(td, 1));
            let sn = head(op);
            let fi = tail(op);
            let arg = head(al_at(td, 2));
            if terms.contains_key(arg) {
                let da = terms.get(arg);
                if (al_eq(al_at(da, 0), sym("app")) &&
                    pairp(al_at(da, 1)) &&
                    al_eq(head(al_at(da, 1)), sym("smake")) &&
                    al_eq(tail(al_at(da, 1)), sn) &&
                    (fi < xan_proper_list_len(al_at(da, 2)))) {
                    xan_s_cc_add_struct_projs(tail(tids), terms, xan_s_adj_add(adj, tid, nth(fi, al_at(da, 2)), vec![sym("struct-proj"), fi]))
                } else {
                    xan_s_cc_add_struct_projs(tail(tids), terms, adj)
                }
            } else {
                xan_s_cc_add_struct_projs(tail(tids), terms, adj)
            }
        } else {
            xan_s_cc_add_struct_projs(tail(tids), terms, adj)
        }
    }
}

/// Group app terms by (op . kind), preserving deterministic first-seen tid order (never merging distinct kinds).
pub fn xan_s_cc_group_apps_loop(tids: Val, terms: Val, acc: Val, op_order: Val) -> Val {
    if tids.is_none() {
        cons(acc, op_order)
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        if al_eq(al_at(td, 0), sym("app")) {
            let key = cons(al_at(td, 1), al_at(td, 3));
            let old = acc.get(key);
            let ord1 = (if old.is_none() { cons(key, op_order) } else { op_order });
            xan_s_cc_group_apps_loop(tail(tids), terms, map_put(acc, key, cons(tid, old)), ord1)
        } else {
            xan_s_cc_group_apps_loop(tail(tids), terms, acc, op_order)
        }
    }
}

/// Keep only operator buckets with at least two application terms since singleton buckets can never form a congruence pair.
pub fn xan_s_cc_multi_buckets(ks: Val, opmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let b = opmap.get(head(ks));
        if (pairp(b) && pairp(tail(b))) {
            xan_s_cc_multi_buckets(tail(ks), opmap, cons(reverse(b), acc))
        } else {
            xan_s_cc_multi_buckets(tail(ks), opmap, acc)
        }
    }
}

/// Group application term IDs by operator symbol and discard singletons to accelerate congruence-closure pair scanning.
pub fn xan_s_cc_build_buckets(tids: Val, terms: Val) -> Val {
    let gr = xan_s_cc_group_apps_loop(tids, terms, HashMap::new(), None);
    xan_s_cc_multi_buckets(tail(gr), head(gr), None)
}

/// Congruence closure step over app terms
/// Collect CC equality proofs for every corresponding pair of arguments to derive a 'congr edge.
pub fn xan_s_cc_args_proofs(a1: Val, a2: Val, adj: Val, acc: Val) -> Val {
    if (a1.is_none() && a2.is_none()) {
        cons(true, reverse(acc))
    } else if (a1.is_none() || a2.is_none()) {
        cons(None, None)
    } else {
        let p = xan_s_cc_find_proof(adj, head(a1), head(a2));
        if p.is_none() {
            cons(None, None)
        } else {
            xan_s_cc_args_proofs(tail(a1), tail(a2), adj, cons(p, acc))
        }
    }
}

/// Propagate ADT constructor injectivity by adding 'ctor-inj proof edges between fields of equal constructor terms.
pub fn xan_s_cc_inj_fields(c1: Val, c2: Val, a1: Val, a2: Val, idx: Val, eq_c: Val, adj: Val, changed: Val) -> Val {
    if (a1.is_none() || a2.is_none()) {
        cons(adj, changed)
    } else {
        let u1 = head(a1);
        let u2 = head(a2);
        if (xan_s_cc_find_proof(adj, u1, u2)).is_none() {
            xan_s_cc_inj_fields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1)), eq_c, xan_s_adj_add(adj, u1, u2, vec![sym("ctor-inj"), c1, c2, idx, eq_c]), true)
        } else {
            xan_s_cc_inj_fields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1)), eq_c, adj, changed)
        }
    }
}

/// Check one pair of matching-operator app terms for constructor injectivity or congruence closure.
pub fn xan_s_cc_pair_step(id1: Val, d1: Val, rest: Val, terms: Val, adj: Val, changed: Val) -> Val {
    if rest.is_none() {
        cons(adj, changed)
    } else {
        let id2 = head(rest);
        let d2 = terms.get(id2);
        let existing = xan_s_cc_find_proof(adj, id1, id2);
        if (!existing.is_none()) {
            if (pairp(al_at(d1, 1)) && al_eq(head(al_at(d1, 1)), sym("ctor"))) {
                let ir = xan_s_cc_inj_fields(id1, id2, al_at(d1, 2), al_at(d2, 2), 0, existing, adj, changed);
                xan_s_cc_pair_step(id1, d1, tail(rest), terms, head(ir), tail(ir))
            } else {
                xan_s_cc_pair_step(id1, d1, tail(rest), terms, adj, changed)
            }
        } else {
            let ar = xan_s_cc_args_proofs(al_at(d1, 2), al_at(d2, 2), adj, None);
            if al_truthy(head(ar)) {
                xan_s_cc_pair_step(id1, d1, tail(rest), terms, xan_s_adj_add(adj, id1, id2, vec![sym("congr"), tail(ar)]), true)
            } else {
                xan_s_cc_pair_step(id1, d1, tail(rest), terms, adj, changed)
            }
        }
    }
}

/// Run one pairwise congruence-discovery pass over a single operator bucket, adding newly justified equality edges to `adj`.
pub fn xan_s_cc_round_bucket(tids: Val, terms: Val, adj: Val, changed: Val) -> Val {
    if (tids.is_none() || tail(tids).is_none()) {
        cons(adj, changed)
    } else {
        let id1 = head(tids);
        let d1 = terms.get(id1);
        let pr = xan_s_cc_pair_step(id1, d1, tail(tids), terms, adj, changed);
        xan_s_cc_round_bucket(tail(tids), terms, head(pr), tail(pr))
    }
}

/// Execute one congruence-closure round across all multi-term operator buckets and report whether any equality was added.
pub fn xan_s_cc_round_buckets(buckets: Val, terms: Val, adj: Val, changed: Val) -> Val {
    if buckets.is_none() {
        cons(adj, changed)
    } else {
        let br = xan_s_cc_round_bucket(head(buckets), terms, adj, changed);
        xan_s_cc_round_buckets(tail(buckets), terms, head(br), tail(br))
    }
}

/// Repeat bucketed congruence-closure rounds up to `rounds` iterations until a fixed point is reached.
pub fn xan_s_cc_saturate_buckets(buckets: Val, terms: Val, adj: Val, rounds: Val) -> Val {
    if (buckets.is_none() || (rounds <= 0)) {
        adj
    } else {
        let r = xan_s_cc_round_buckets(buckets, terms, adj, None);
        if tail(r).is_none() {
            head(r)
        } else {
            xan_s_cc_saturate_buckets(buckets, terms, head(r), al_wrap((rounds - 1)))
        }
    }
}

/// Iterate congruence and injectivity rounds up to a fixed cap until no new proof edges are added.
pub fn xan_s_cc_saturate(tids: Val, terms: Val, adj: Val, rounds: Val) -> Val {
    xan_s_cc_saturate_buckets(xan_s_cc_build_buckets(tids, terms), terms, adj, rounds)
}

/// Scan disequality hypotheses for any pair proved equal in CC, emitting a 'teq-contra certificate.
pub fn xan_s_cc_check_tne(hyps_tne: Val, adj: Val) -> Val {
    if hyps_tne.is_none() {
        None
    } else {
        let p = head(hyps_tne);
        let pf = xan_s_cc_find_proof(adj, head(p), tail(p));
        if (!pf.is_none()) {
            vec![sym("teq-contra"), head(p), tail(p), pf]
        } else {
            xan_s_cc_check_tne(tail(hyps_tne), adj)
        }
    }
}

/// Search for a CC equality proof between one term and any later semantically disjoint term.
pub fn xan_s_cc_check_disjoint_inner(id1: Val, rest: Val, terms: Val, adj: Val) -> Val {
    if rest.is_none() {
        None
    } else {
        let id2 = head(rest);
        if al_truthy(xan_terms_disjoint_p(id1, id2, terms)) {
            let pf = xan_s_cc_find_proof(adj, id1, id2);
            if (!pf.is_none()) {
                vec![sym("ctor-disjoint"), id1, id2, pf]
            } else {
                xan_s_cc_check_disjoint_inner(id1, tail(rest), terms, adj)
            }
        } else {
            xan_s_cc_check_disjoint_inner(id1, tail(rest), terms, adj)
        }
    }
}

/// Check all pairs in a term list for disjoint-constructor/constant conflicts connected in the congruence graph.
pub fn xan_s_cc_check_disjoint_list(tids: Val, terms: Val, adj: Val) -> Val {
    if (tids.is_none() || tail(tids).is_none()) {
        None
    } else {
        let r = xan_s_cc_check_disjoint_inner(head(tids), tail(tids), terms, adj);
        if (!r.is_none()) {
            r
        } else {
            xan_s_cc_check_disjoint_list(tail(tids), terms, adj)
        }
    }
}

/// Scan all term pairs for a CC equality between distinct constructors/literals, emitting 'ctor-disjoint.
pub fn xan_s_cc_check_disjoint(tids: Val, terms: Val, adj: Val) -> Val {
    if (adj.len() == 0) {
        None
    } else {
        xan_s_cc_check_disjoint_list(map_keys(adj), terms, adj)
    }
}

/// Collect connected int pairs from CC to bridge into LIA
pub fn xan_s_cc_collect_int_eqs_inner(id1: Val, rest: Val, terms: Val, adj: Val, acc: Val) -> Val {
    if rest.is_none() {
        acc
    } else {
        let id2 = head(rest);
        if al_truthy(xan_term_is_int_p(id2, terms)) {
            let pf = xan_s_cc_find_proof(adj, id1, id2);
            if (!pf.is_none()) {
                xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, cons(vec![id1, id2, pf], acc))
            } else {
                xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, acc)
            }
        } else {
            xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, acc)
        }
    }
}

/// Collect integer-typed term pairs made equal by congruence closure for Nelson-Oppen propagation into the LIA solver.
pub fn xan_s_cc_collect_int_eqs_list(tids: Val, terms: Val, adj: Val, acc: Val) -> Val {
    if (tids.is_none() || tail(tids).is_none()) {
        acc
    } else {
        let id1 = head(tids);
        if al_truthy(xan_term_is_int_p(id1, terms)) {
            xan_s_cc_collect_int_eqs_list(tail(tids), terms, adj, xan_s_cc_collect_int_eqs_inner(id1, tail(tids), terms, adj, acc))
        } else {
            xan_s_cc_collect_int_eqs_list(tail(tids), terms, adj, acc)
        }
    }
}

/// Harvest all CC-proved equalities between integer-typed terms to bridge into the LIA solver.
pub fn xan_s_cc_collect_int_eqs(tids: Val, terms: Val, adj: Val, acc: Val) -> Val {
    if (adj.len() == 0) {
        acc
    } else {
        xan_s_cc_collect_int_eqs_list(map_keys(adj), terms, adj, acc)
    }
}

/// Solver state: (vec bank bank-n steps-rev active step-limit)
/// Append a derived linear inequality and its kernel-checkable proof step to the solver's CG bank.
pub fn xan_s_emit_step(st: Val, step: Val, lin: Val) -> Val {
    let bank = al_at(st, 0);
    let bn = al_at(st, 1);
    let srev = al_at(st, 2);
    let act = al_at(st, 3);
    let lim = al_at(st, 4);
    let nbank = map_put(bank, bn, lin);
    vec![nbank, al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, lin), act), lim]
}

/// Load inequalities in bank order, or return the first constant contradiction without building its suffix.
// local
fn xan_s_load_hyps(hyps: Vec<Val>, idx: i64, bank: XanIntAnyUMap, act_rev: Vec<Val>) -> Val {
    if hyps.is_none() {
        cons(None, vec![bank, idx, None, reverse(act_rev), 6000])
    } else {
        let h = head(hyps);
        if al_truthy(xan_lin_is_contra_p(h)) {
            cons(idx, None)
        } else {
            xan_s_load_hyps(tail(hyps), al_wrap((idx + 1)), map_put(bank, idx, h), cons(cons(idx, h), act_rev))
        }
    }
}

/// Inject CC int equalities into CG bank
pub fn xan_s_inject_cc_eqs(eqs: Val, st: Val) -> Val {
    if eqs.is_none() {
        st
    } else {
        let e = head(eqs);
        let v1 = al_at(e, 0);
        let v2 = al_at(e, 1);
        let pf = al_at(e, 2);
        let st1 = xan_s_emit_step(st, vec![sym("teq-le"), v1, v2, pf, 1], xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2)));
        let st2 = xan_s_emit_step(st1, vec![sym("teq-le"), v1, v2, pf, -1], xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1)));
        xan_s_inject_cc_eqs(tail(eqs), st2)
    }
}

/// Inject fdiv-c, fmod-c, mul-sq axioms for terms in terms table
/// Find the matching constant-divisor 'fdiv-c term ID paired with an 'fmod-c remainder term.
pub fn xan_s_find_fdiv_c_pair(tids: Val, terms: Val, va: Val, d: Val) -> Val {
    if tids.is_none() {
        None
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        if (al_eq(al_at(td, 0), sym("fdiv-c")) && (al_at(td, 1) == va) && (al_at(td, 2) == d)) {
            tid
        } else {
            xan_s_find_fdiv_c_pair(tail(tids), terms, va, d)
        }
    }
}

/// Emit kernel-checkable mul-sq, fdiv-c, and fmod-c defining inequalities for static nonlinear terms.
pub fn xan_s_inject_static_nl(tids: Val, all_tids: Val, terms: Val, st: Val) -> Val {
    if tids.is_none() {
        st
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        let tag = al_at(td, 0);
        if (al_eq(tag, sym("mul")) && (al_at(td, 1) == al_at(td, 2))) {
            xan_s_inject_static_nl(tail(tids), all_tids, terms, xan_s_emit_step(st, vec![sym("mul-sq"), tid], xan_lin_var_c(tid, -1)))
        } else if al_eq(tag, sym("fdiv-c")) {
            let va = al_at(td, 1);
            let d = al_at(td, 2);
            if (d == 0) {
                xan_s_inject_static_nl(tail(tids), all_tids, terms, st)
            } else {
                let l1 = if (d > 0) {
                    xan_lin_sub(xan_lin_var_c(tid, d), xan_lin_var(va))
                } else {
                    xan_lin_sub(xan_lin_var(va), xan_lin_var_c(tid, d))
                };
                let l2 = if (d > 0) {
                    xan_lin_add(xan_lin_sub(xan_lin_var(va), xan_lin_var_c(tid, d)), xan_lin_const((1 - d)))
                } else {
                    xan_lin_add(xan_lin_sub(xan_lin_var_c(tid, d), xan_lin_var(va)), xan_lin_const((d + 1)))
                };
                let st1 = xan_s_emit_step(st, vec![sym("fdiv-c"), tid, 1], l1);
                let st2 = xan_s_emit_step(st1, vec![sym("fdiv-c"), tid, 2], l2);
                xan_s_inject_static_nl(tail(tids), all_tids, terms, st2)
            }
        } else if al_eq(tag, sym("fmod-c")) {
            let va = al_at(td, 1);
            let d = al_at(td, 2);
            let qv = (if (d == 0) { None } else { xan_s_find_fdiv_c_pair(all_tids, terms, va, d) });
            if qv.is_none() {
                xan_s_inject_static_nl(tail(tids), all_tids, terms, st)
            } else {
                let l1 = xan_lin_add(xan_lin_sub(xan_lin_var(tid), xan_lin_var(va)), xan_lin_var_c(qv, d));
                let l2 = xan_lin_sub(xan_lin_sub(xan_lin_var(va), xan_lin_var(tid)), xan_lin_var_c(qv, d));
                let l3 = (if (d > 0) { xan_lin_var_c(tid, -1) } else { xan_lin_var(tid) });
                let l4 = if (d > 0) {
                    xan_lin_add(xan_lin_var(tid), xan_lin_const((1 - d)))
                } else {
                    xan_lin_add(xan_lin_var_c(tid, -1), xan_lin_const((d + 1)))
                };
                let st1 = xan_s_emit_step(st, vec![sym("fmod-c"), tid, qv, 1], l1);
                let st2 = xan_s_emit_step(st1, vec![sym("fmod-c"), tid, qv, 2], l2);
                let st3 = xan_s_emit_step(st2, vec![sym("fmod-c"), tid, qv, 3], l3);
                let st4 = xan_s_emit_step(st3, vec![sym("fmod-c"), tid, qv, 4], l4);
                xan_s_inject_static_nl(tail(tids), all_tids, terms, st4)
            }
        } else {
            xan_s_inject_static_nl(tail(tids), all_tids, terms, st)
        }
    }
}

/// GCD normalize active list & deduplicate/subsume identical coeff vectors (keep max c0)
pub fn xan_s_gcd_norm_loop(act: Val, bank: Val, bn: Val, srev: Val, out_act: Val) -> Val {
    if act.is_none() {
        vec![None, bank, bn, srev, reverse(out_act)]
    } else {
        let item = head(act);
        let idx = head(item);
        let lin = tail(item);
        if al_truthy(xan_lin_is_contra_p(lin)) {
            vec![idx, bank, bn, srev, out_act]
        } else if al_truthy(xan_lin_is_taut_p(lin)) {
            xan_s_gcd_norm_loop(tail(act), bank, bn, srev, out_act)
        } else {
            let g = xan_lin_coeffs_gcd(tail(lin), 0);
            if (g > 1) {
                let nlin = xan_lin_cg_div(lin, g);
                if al_truthy(xan_lin_is_contra_p(nlin)) {
                    vec![bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(vec![sym("div"), idx, g], srev), out_act]
                } else if al_truthy(xan_lin_is_taut_p(nlin)) {
                    xan_s_gcd_norm_loop(tail(act), bank, bn, srev, out_act)
                } else {
                    xan_s_gcd_norm_loop(tail(act), map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(vec![sym("div"), idx, g], srev), cons(cons(bn, nlin), out_act))
                }
            } else {
                xan_s_gcd_norm_loop(tail(act), bank, bn, srev, cons(item, out_act))
            }
        }
    }
}

/// Encode a unit singleton direction in one fixnum; other directions retain their exact structural keys.
/// Term IDs are nonnegative, so v and -1-v distinguish the two signs without fixnum overflow.
// local
fn xan_s_cs_key(cs: Vec<Val>) -> Val {
    if (pairp(cs) && tail(cs).is_none()) {
        let p = head(cs);
        let v = head(p);
        let c = tail(p);
        if (c == 1) {
            v
        } else if (c == -1) {
            al_wrap((-1 - v))
        } else {
            cs
        }
    } else {
        cs
    }
}

/// Look up the opposite direction using the fixnum encoding or exact coefficient negation.
// local
fn xan_s_cs_opposite_key(key: Val) -> Val {
    if numberp(key) {
        al_wrap((-1 - key))
    } else {
        xan_lin_neg_coeffs(key, None)
    }
}

/// Deduplicate active inequalities sharing the same coefficient vector, keeping only the tightest constant term.
pub fn xan_s_dedup_active_loop(act: Vec<Val>, best_map: XanAnyUMap, key_order: Vec<Val>) -> Val {
    if act.is_none() {
        cons(None, xan_s_dedup_collect(key_order, best_map, None))
    } else {
        let item = head(act);
        let lin = tail(item);
        let key = xan_s_cs_key(tail(lin));
        let opp = best_map.get(xan_s_cs_opposite_key(key));
        if ((!opp.is_none()) && ((head(lin) + head(tail(opp))) > 0)) {
            cons(cons(item, opp), None)
        } else {
            let prev = best_map.get(key);
            if (!prev.is_none()) {
                if (head(lin) > head(tail(prev))) {
                    xan_s_dedup_active_loop(tail(act), map_put(best_map, key, item), key_order)
                } else {
                    xan_s_dedup_active_loop(tail(act), best_map, key_order)
                }
            } else {
                xan_s_dedup_active_loop(tail(act), map_put(best_map, key, item), cons(key, key_order))
            }
        }
    }
}

/// Materialize the deduplicated active inequality list from the best-per-direction map.
pub fn xan_s_dedup_collect(keys: Val, best_map: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        xan_s_dedup_collect(tail(keys), best_map, cons(best_map.get(head(keys)), acc))
    }
}

/// Returns (cons contra-idx-or-nil updated-st)
pub fn xan_s_norm_and_dedup(st: Val) -> Val {
    let nr = xan_s_gcd_norm_loop(al_at(st, 3), al_at(st, 0), al_at(st, 1), al_at(st, 2), None);
    if (!(al_at(nr, 0)).is_none()) {
        cons(al_at(nr, 0), vec![al_at(nr, 1), al_at(nr, 2), al_at(nr, 3), None, al_at(st, 4)])
    } else {
        let dr = xan_s_dedup_active_loop(al_at(nr, 4), HashMap::new(), None);
        if (!head(dr).is_none()) {
            let pair = head(dr);
            let it1 = head(pair);
            let it2 = tail(pair);
            let bn = al_at(nr, 2);
            let c_lin = xan_lin_const((head(tail(it1)) + head(tail(it2))));
            let step = vec![sym("comb"), vec![cons(head(it1), 1), cons(head(it2), 1)]];
            let nbank = map_put(al_at(nr, 1), bn, c_lin);
            cons(bn, vec![nbank, al_wrap((bn + 1)), cons(step, al_at(nr, 3)), None, al_at(st, 4)])
        } else {
            cons(None, vec![al_at(nr, 1), al_at(nr, 2), al_at(nr, 3), tail(dr), al_at(st, 4)])
        }
    }
}

/// Collect tightest unit single-var bounds from active:
/// lo-map: v -> (cons k idx) meaning -v + k <= 0 (v >= k)
/// hi-map: v -> (cons k idx) meaning  v + k <= 0 (v <= -k)
pub fn xan_s_collect_bounds(act: Vec<Val>, lom: XanIntAnyUMap, him: XanIntAnyUMap) -> Val {
    if act.is_none() {
        cons(lom, him)
    } else {
        let item = head(act);
        let idx = head(item);
        let lin = tail(item);
        let cs = tail(lin);
        if (pairp(cs) && tail(cs).is_none()) {
            let v = head(head(cs));
            let s = tail(head(cs));
            let k = head(lin);
            if (s == -1) {
                let old = lom.get(v);
                if (old.is_none() || (k > head(old))) {
                    xan_s_collect_bounds(tail(act), map_put(lom, v, cons(k, idx)), him)
                } else {
                    xan_s_collect_bounds(tail(act), lom, him)
                }
            } else if (s == 1) {
                let old = him.get(v);
                if (old.is_none() || (k > head(old))) {
                    xan_s_collect_bounds(tail(act), lom, map_put(him, v, cons(k, idx)))
                } else {
                    xan_s_collect_bounds(tail(act), lom, him)
                }
            } else {
                xan_s_collect_bounds(tail(act), lom, him)
            }
        } else {
            xan_s_collect_bounds(tail(act), lom, him)
        }
    }
}

/// Emit McCormick + mul-const + fdiv-var steps using discovered bounds
/// Emit one McCormick bilinear envelope inequality for a 'mul term from a pair of unit bounds on its factors.
pub fn xan_s_emit_one_mccormick(mv: Val, va: Val, vb: Val, b1: Val, s1: Val, b2: Val, s2: Val, st: Val, done: Val) -> Val {
    if (b1.is_none() || b2.is_none()) {
        cons(st, done)
    } else {
        let i1 = tail(b1);
        let k1 = head(b1);
        let i2 = tail(b2);
        let k2 = head(b2);
        let dk = concat("mc:", mv.to_string(), ":", i1.to_string(), ":", i2.to_string());
        if done.contains_key(dk) {
            cons(st, done)
        } else {
            let l0 = xan_lin_const((0 - (k1 * k2)));
            let l1 = xan_lin_add(l0, xan_lin_var_c(mv, (0 - (s1 * s2))));
            let l2 = xan_lin_add(l1, xan_lin_var_c(va, (0 - (s1 * k2))));
            let l3 = xan_lin_add(l2, xan_lin_var_c(vb, (0 - (s2 * k1))));
            let st1 = xan_s_emit_step(st, vec![sym("mccormick"), mv, i1, i2], l3);
            cons(st1, map_put(done, dk, true))
        }
    }
}

/// Locate the paired 'fmod remainder and 'mul quotient*divisor terms for a variable-divisor 'fdiv term.
pub fn xan_s_find_fmod_and_mul(tids: Val, terms: Val, va: Val, vd: Val, qv: Val) -> Val {
    xan_s_find_fmod_and_mul_loop(tids, terms, va, vd, qv, None, None)
}

/// Scan term descriptors to match 'fmod(a, d) and 'mul(q, d) for a variable floor-division term.
pub fn xan_s_find_fmod_and_mul_loop(tids: Val, terms: Val, va: Val, vd: Val, qv: Val, rv: Val, pv: Val) -> Val {
    if tids.is_none() {
        cons(rv, pv)
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        let tag = al_at(td, 0);
        let nrv = if (rv.is_none() && al_eq(tag, sym("fmod")) && (al_at(td, 1) == va) && (al_at(td, 2) == vd)) {
            tid
        } else {
            rv
        };
        let npv = if (pv.is_none() && al_eq(tag, sym("mul")) && (al_at(td, 1) == qv) && (al_at(td, 2) == vd)) {
            tid
        } else {
            pv
        };
        xan_s_find_fmod_and_mul_loop(tail(tids), terms, va, vd, qv, nrv, npv)
    }
}

/// Emit mul-const, McCormick bilinear envelopes, and variable-divisor fdiv-var axioms using discovered unit bounds.
pub fn xan_s_enrich_nl(tids: Val, all_tids: Val, terms: Val, lom: Val, him: Val, st: Val, done: Val) -> Val {
    if tids.is_none() {
        cons(st, done)
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        let tag = al_at(td, 0);
        if al_eq(tag, sym("mul")) {
            let va = al_at(td, 1);
            let vb = al_at(td, 2);
            let loa = lom.get(va);
            let hia = him.get(va);
            let lob = lom.get(vb);
            let hib = him.get(vb);
            let r0 = if ((!loa.is_none()) &&
                    (!hia.is_none()) &&
                    ((head(loa) + head(hia)) == 0) &&
                    (!(done.contains_key(concat("mc0:", tid.to_string()))))) {
                {
                    let c = head(loa);
                    let eq_lin = xan_lin_sub(xan_lin_var(tid), xan_lin_var_c(vb, c));
                    let s1 = xan_s_emit_step(st, vec![sym("mul-const"), tid, 0, tail(hia), tail(loa), 1], eq_lin);
                    let s2 = xan_s_emit_step(s1, vec![sym("mul-const"), tid, 0, tail(hia), tail(loa), -1], xan_lin_neg(eq_lin));
                    cons(s2, map_put(done, concat("mc0:", tid.to_string()), true))
                }
            } else {
                cons(st, done)
            };
            let r1 = if ((!lob.is_none()) &&
                    (!hib.is_none()) &&
                    ((head(lob) + head(hib)) == 0) &&
                    (!(tail(r0).contains_key(concat("mc1:", tid.to_string()))))) {
                {
                    let c = head(lob);
                    let eq_lin = xan_lin_sub(xan_lin_var(tid), xan_lin_var_c(va, c));
                    let s1 = xan_s_emit_step(head(r0), vec![sym("mul-const"), tid, 1, tail(hib), tail(lob), 1], eq_lin);
                    let s2 = xan_s_emit_step(s1, vec![sym("mul-const"), tid, 1, tail(hib), tail(lob), -1], xan_lin_neg(eq_lin));
                    cons(s2, map_put(tail(r0), concat("mc1:", tid.to_string()), true))
                }
            } else {
                r0
            };
            let r2 = xan_s_emit_one_mccormick(tid, va, vb, loa, -1, lob, -1, head(r1), tail(r1));
            let r3 = xan_s_emit_one_mccormick(tid, va, vb, hia, 1, hib, 1, head(r2), tail(r2));
            let r4 = xan_s_emit_one_mccormick(tid, va, vb, loa, -1, hib, 1, head(r3), tail(r3));
            let r5 = xan_s_emit_one_mccormick(tid, va, vb, hia, 1, lob, -1, head(r4), tail(r4));
            xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, head(r5), tail(r5))
        } else if al_eq(tag, sym("fdiv")) {
            let va = al_at(td, 1);
            let vd = al_at(td, 2);
            let lod = lom.get(vd);
            let hid = him.get(vd);
            let is_pos = ((!lod.is_none()) && (head(lod) >= 1));
            let is_neg = ((!hid.is_none()) && (head(hid) >= 1));
            let dk = concat("fdv:", tid.to_string());
            if ((al_truthy(is_pos) || al_truthy(is_neg)) && (!done.contains_key(dk))) {
                let rp = xan_s_find_fmod_and_mul(all_tids, terms, va, vd, tid);
                let rv = head(rp);
                let pv = tail(rp);
                if (rv.is_none() || pv.is_none()) {
                    xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)
                } else {
                    let isign = (if al_truthy(is_pos) { tail(lod) } else { tail(hid) });
                    let l1 = xan_lin_sub(xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)), xan_lin_var(va));
                    let l2 = xan_lin_sub(xan_lin_var(va), xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)));
                    let l3 = (if al_truthy(is_pos) { xan_lin_var_c(rv, -1) } else { xan_lin_var(rv) });
                    let l4 = if al_truthy(is_pos) {
                        xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(vd)), xan_lin_const(1))
                    } else {
                        xan_lin_add(xan_lin_sub(xan_lin_var(vd), xan_lin_var(rv)), xan_lin_const(1))
                    };
                    let s1 = xan_s_emit_step(st, vec![sym("fdiv-var"), tid, rv, pv, isign, 1], l1);
                    let s2 = xan_s_emit_step(s1, vec![sym("fdiv-var"), tid, rv, pv, isign, 2], l2);
                    let s3 = xan_s_emit_step(s2, vec![sym("fdiv-var"), tid, rv, pv, isign, 3], l3);
                    let s4 = xan_s_emit_step(s3, vec![sym("fdiv-var"), tid, rv, pv, isign, 4], l4);
                    xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, s4, map_put(done, dk, true))
                }
            } else {
                xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)
            }
        } else {
            xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)
        }
    }
}

/// Polynomial equality shortcut over linear defs + mul terms (structural HAMT keys, zero string allocs!)
/// Collect opposite inequality pairs (l <= 0 and -l <= 0) representing exact linear equalities in the active set.
pub fn xan_s_find_lin_defs(act: Val, seen_map: Val) -> Val {
    xan_s_find_eq_pairs(act, HashMap::new(), None)
}

/// Hash-match opposing active inequalities (l and -l) to identify exact equalities in O(n).
pub fn xan_s_find_eq_pairs(act: Vec<Val>, tbl: XanAnyUMap, eqs: Vec<Val>) -> Vec<Val> {
    if act.is_none() {
        eqs
    } else {
        let it = head(act);
        let lin = tail(it);
        let cs_key = xan_s_cs_key(tail(lin));
        let opp_key = cons((0 - head(lin)), xan_s_cs_opposite_key(cs_key));
        let hit = tbl.get(opp_key);
        if (!hit.is_none()) {
            xan_s_find_eq_pairs(tail(act), tbl, cons(cons(it, hit), eqs))
        } else {
            xan_s_find_eq_pairs(tail(act), map_put(tbl, cons(head(lin), cs_key), it), eqs)
        }
    }
}

/// Iteratively extract acyclic lin-def and mul-def polynomial definitions for the polynomial contradiction shortcut.
pub fn xan_s_build_poly_defs(eq_pairs: Val, mul_tids: Val, terms: Val, pmap: Val, dsteps_rev: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        cons(pmap, reverse(dsteps_rev))
    } else {
        let r1 = xan_s_poly_def_pass_eqs(eq_pairs, pmap, dsteps_rev, None);
        let r2 = xan_s_poly_def_pass_muls(mul_tids, terms, al_at(r1, 0), al_at(r1, 1), al_at(r1, 2));
        if (al_at(r2, 2)).is_none() {
            cons(al_at(r2, 0), reverse(al_at(r2, 1)))
        } else {
            xan_s_build_poly_defs(eq_pairs, mul_tids, terms, al_at(r2, 0), al_at(r2, 1), al_wrap((rounds - 1)))
        }
    }
}

/// Choose an undefined variable with coefficient +1 or -1 in a linear equality to turn into a lin-def.
pub fn xan_s_find_undef_unit_var(cs: Val, pmap: Val) -> Val {
    xan_s_find_undef_unit_loop(cs, pmap, None)
}

/// Pick the largest-ID undefined unit-coefficient variable in a linear equality.
pub fn xan_s_find_undef_unit_loop(cs: Val, pmap: Val, best: Val) -> Val {
    if cs.is_none() {
        best
    } else {
        let p = head(cs);
        let v = head(p);
        let c = tail(p);
        if (((c == 1) || (c == -1)) && (!pmap.contains_key(v))) {
            if (best.is_none() || (v > head(best))) {
                xan_s_find_undef_unit_loop(tail(cs), pmap, p)
            } else {
                xan_s_find_undef_unit_loop(tail(cs), pmap, best)
            }
        } else {
            xan_s_find_undef_unit_loop(tail(cs), pmap, best)
        }
    }
}

/// Run one pass recording 'lin-def polynomial definitions from discovered linear equalities.
pub fn xan_s_poly_def_pass_eqs(eqs: Val, pmap: Val, dsteps_rev: Val, changed: Val) -> Val {
    if eqs.is_none() {
        vec![pmap, dsteps_rev, changed]
    } else {
        let ep = head(eqs);
        let it1 = head(ep);
        let it2 = tail(ep);
        let l1 = tail(it1);
        let uv = xan_s_find_undef_unit_var(tail(l1), pmap);
        if uv.is_none() {
            xan_s_poly_def_pass_eqs(tail(eqs), pmap, dsteps_rev, changed)
        } else {
            let v = head(uv);
            let c = tail(uv);
            let pos_it = (if (c == 1) { it1 } else { it2 });
            let neg_it = (if (c == 1) { it2 } else { it1 });
            let pl = tail(pos_it);
            let pv = xan_k_poly_of_lin_rhs(v, head(pl), tail(pl), pmap);
            xan_s_poly_def_pass_eqs(tail(eqs), map_put(pmap, v, pv), cons(vec![sym("lin-def"), v, head(pos_it), head(neg_it)], dsteps_rev), true)
        }
    }
}

/// Run one pass recording 'mul-def polynomial definitions for 'mul terms.
pub fn xan_s_poly_def_pass_muls(tids: Val, terms: Val, pmap: Val, dsteps_rev: Val, changed: Val) -> Val {
    if tids.is_none() {
        vec![pmap, dsteps_rev, changed]
    } else {
        let v = head(tids);
        let td = terms.get(v);
        if (al_eq(al_at(td, 0), sym("mul")) && (!pmap.contains_key(v))) {
            let va = al_at(td, 1);
            let vb = al_at(td, 2);
            let pa = al_map_get_or(pmap, va, xan_poly_var(va));
            let pb = al_map_get_or(pmap, vb, xan_poly_var(vb));
            let pv = xan_poly_mul(pa, pb);
            xan_s_poly_def_pass_muls(tail(tids), terms, map_put(pmap, v, pv), cons(vec![sym("mul-def"), v], dsteps_rev), true)
        } else {
            xan_s_poly_def_pass_muls(tail(tids), terms, pmap, dsteps_rev, changed)
        }
    }
}

/// Attempt to refute the active set by finding a strict inequality v1 < v2 whose polynomial normal forms are equal.
pub fn xan_s_try_poly_contra(act: Val, all_tids: Val, terms: Val, st: Val) -> Val {
    let eqs = xan_s_find_eq_pairs(act, HashMap::new(), None);
    let pr = xan_s_build_poly_defs(eqs, all_tids, terms, HashMap::new(), None, 12);
    let pmap = head(pr);
    let dsteps = tail(pr);
    xan_s_scan_poly_strict(act, pmap, dsteps, st)
}

/// Scan active strict difference inequalities (v1 - v2 + k <= 0, k > 0) for matching polynomials and emit 'poly-eq.
pub fn xan_s_scan_poly_strict(act: Val, pmap: Val, dsteps: Val, st: Val) -> Val {
    if act.is_none() {
        None
    } else {
        let it = head(act);
        let idx = head(it);
        let lin = tail(it);
        let cs = tail(lin);
        if ((head(lin) > 0) && pairp(cs) && pairp(tail(cs)) && tail(tail(cs)).is_none()) {
            let p1 = head(cs);
            let p2 = head(tail(cs));
            let v1 = head(p1);
            let c1 = tail(p1);
            let v2 = head(p2);
            let c2 = tail(p2);
            if (((c1 + c2) == 0) && ((c1 == 1) || (c1 == -1))) {
                let pv1 = al_map_get_or(pmap, v1, xan_poly_var(v1));
                let pv2 = al_map_get_or(pmap, v2, xan_poly_var(v2));
                if (pv1 == pv2) {
                    let side = (if (c1 == 1) { -1 } else { 1 });
                    let peq_lin = if (c1 == 1) {
                        xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                    } else {
                        xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                    };
                    let st1 = xan_s_emit_step(st, vec![sym("poly-eq"), v1, v2, dsteps, side], peq_lin);
                    let peq_idx = al_wrap((al_at(st1, 1) - 1));
                    let c_lin = xan_lin_add(lin, peq_lin);
                    let st2 = xan_s_emit_step(st1, vec![sym("comb"), vec![cons(idx, 1), cons(peq_idx, 1)]], c_lin);
                    let c_idx = al_wrap((al_at(st2, 1) - 1));
                    vec![sym("cg"), reverse(al_at(st2, 2)), c_idx]
                } else {
                    xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)
                }
            } else {
                xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)
            }
        } else {
            xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)
        }
    }
}

/// Collect variables used as operands OR results of mul/fdiv/fmod so unit-eq elim preserves NL structure
pub fn xan_s_collect_nl_vars(tids: Val, terms: Val, m: Val) -> Val {
    if tids.is_none() {
        m
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        let tag = al_at(td, 0);
        if (al_eq(tag, sym("mul")) || al_eq(tag, sym("fdiv")) || al_eq(tag, sym("fmod"))) {
            xan_s_collect_nl_vars(tail(tids), terms, map_put(map_put(map_put(m, tid, true), al_at(td, 1), true), al_at(td, 2), true))
        } else {
            xan_s_collect_nl_vars(tail(tids), terms, m)
        }
    }
}

/// Unit-coefficient equality substitution pass (prefers largest non-NL unit var)
pub fn xan_s_find_unit_eq(eqs: Val, nl_vars: Val) -> Val {
    if eqs.is_none() {
        None
    } else {
        let ep = head(eqs);
        let it1 = head(ep);
        let it2 = tail(ep);
        let l1 = tail(it1);
        let uv = xan_s_pick_unit_var(tail(l1), nl_vars, None);
        if (!uv.is_none()) {
            vec![head(uv), tail(uv), it1, it2]
        } else {
            xan_s_find_unit_eq(tail(eqs), nl_vars)
        }
    }
}

/// Select the largest-ID non-NL variable with coefficient +/-1 for Gaussian unit-equality elimination.
pub fn xan_s_pick_unit_var(cs: Val, nl_vars: Val, best: Val) -> Val {
    if cs.is_none() {
        best
    } else {
        let p = head(cs);
        if (((tail(p) == 1) || (tail(p) == -1)) && (!nl_vars.contains_key(head(p)))) {
            if (best.is_none() || (head(p) > head(best))) {
                xan_s_pick_unit_var(tail(cs), nl_vars, p)
            } else {
                xan_s_pick_unit_var(tail(cs), nl_vars, best)
            }
        } else {
            xan_s_pick_unit_var(tail(cs), nl_vars, best)
        }
    }
}

/// Substitute a unit equality across all other active inequalities using certified positive-weight 'comb steps.
pub fn xan_s_subst_var_loop(act: Val, v: Val, pos_idx: Val, pos_lin: Val, neg_idx: Val, neg_lin: Val, bank: Val, bn: Val, srev: Val, out_act: Val) -> Val {
    if act.is_none() {
        vec![None, bank, bn, srev, reverse(out_act)]
    } else {
        let it = head(act);
        let idx = head(it);
        let lin = tail(it);
        if ((idx == pos_idx) || (idx == neg_idx)) {
            xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, out_act)
        } else {
            let c = xan_lin_coeff(tail(lin), v);
            if (c == 0) {
                xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, cons(it, out_act))
            } else {
                let use_idx = (if (c > 0) { neg_idx } else { pos_idx });
                let use_lin = (if (c > 0) { neg_lin } else { pos_lin });
                let w = xan_abs(c);
                let nlin = xan_lin_add(lin, xan_lin_scale(use_lin, w));
                let step = vec![sym("comb"), vec![cons(idx, 1), cons(use_idx, w)]];
                if al_truthy(xan_lin_is_contra_p(nlin)) {
                    vec![bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), out_act]
                } else if al_truthy(xan_lin_is_taut_p(nlin)) {
                    xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, out_act)
                } else {
                    xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, nlin), out_act))
                }
            }
        }
    }
}

/// Returns (vec contra-idx-or-nil st eq-trace)
pub fn xan_s_elim_unit_eqs(st: Val, nl_vars: Val, eq_trace: Val, max_iters: Val) -> Val {
    if (max_iters <= 0) {
        vec![None, st, eq_trace]
    } else {
        let eqs = xan_s_find_eq_pairs(al_at(st, 3), HashMap::new(), None);
        let u = xan_s_find_unit_eq(eqs, nl_vars);
        if u.is_none() {
            vec![None, st, eq_trace]
        } else {
            let v = al_at(u, 0);
            let c = al_at(u, 1);
            let it1 = al_at(u, 2);
            let it2 = al_at(u, 3);
            let pos_it = (if (c == 1) { it1 } else { it2 });
            let neg_it = (if (c == 1) { it2 } else { it1 });
            let sr = xan_s_subst_var_loop(al_at(st, 3), v, head(pos_it), tail(pos_it), head(neg_it), tail(neg_it), al_at(st, 0), al_at(st, 1), al_at(st, 2), None);
            if (!(al_at(sr, 0)).is_none()) {
                vec![al_at(sr, 0), vec![al_at(sr, 1), al_at(sr, 2), al_at(sr, 3), None, al_at(st, 4)], eq_trace]
            } else {
                let st1 = vec![al_at(sr, 1), al_at(sr, 2), al_at(sr, 3), al_at(sr, 4), al_at(st, 4)];
                let nr = xan_s_norm_and_dedup(st1);
                if (!head(nr).is_none()) {
                    vec![head(nr), tail(nr), eq_trace]
                } else {
                    xan_s_elim_unit_eqs(tail(nr), nl_vars, cons(vec![v, vec![pos_it], vec![neg_it]], eq_trace), al_wrap((max_iters - 1)))
                }
            }
        }
    }
}

/// Fourier-Motzkin variable selection (minimum fill-in |pos|*|neg|) with linear !map counters
pub fn xan_s_count_signs_fused(act: Vec<Val>, cs: Vec<Val>, pcnt: XanIntCntUMap, ncnt: XanIntCntUMap, vlist: XanIntList, seen: XanIntUSet) -> Val {
    if (!cs.is_none()) {
        let p = head(cs);
        let v = head(p);
        let c = tail(p);
        let is_new = (!seen.contains_key(v));
        let vlist1 = (if al_truthy(is_new) { cons(v, vlist) } else { vlist });
        let seen1: XanIntUSet = (if al_truthy(is_new) { map_put(seen, v, true) } else { seen });
        let old_p = (if (c > 0) { al_map_get_or(pcnt, v, 0) } else { 0 });
        let pcnt1: XanIntCntUMap = (if (c > 0) { map_put(pcnt, v, al_wrap((old_p + 1))) } else { pcnt });
        let old_n = (if (c < 0) { al_map_get_or(ncnt, v, 0) } else { 0 });
        let ncnt1: XanIntCntUMap = (if (c < 0) { map_put(ncnt, v, al_wrap((old_n + 1))) } else { ncnt });
        xan_s_count_signs_fused(act, tail(cs), pcnt1, ncnt1, vlist1, seen1)
    } else if (!act.is_none()) {
        xan_s_count_signs_fused(tail(act), tail(tail(head(act))), pcnt, ncnt, vlist, seen)
    } else {
        xan_s_pick_best_var(vlist, pcnt, ncnt, None, 0)
    }
}

/// Select the next Fourier-Motzkin elimination variable minimizing |pos| * |neg| fill-in.
pub fn xan_s_pick_best_var(vlist: XanIntList, pcnt: HashMap<i64, i64>, ncnt: HashMap<i64, i64>, best_v: Val, best_score: Val) -> Val {
    if vlist.is_none() {
        best_v
    } else {
        let v = head(vlist);
        let pc = al_map_get_or(pcnt, v, 0);
        let nc = al_map_get_or(ncnt, v, 0);
        let sc = (pc * nc);
        if (best_v.is_none() || (sc < best_score)) {
            xan_s_pick_best_var(tail(vlist), pcnt, ncnt, v, sc)
        } else {
            xan_s_pick_best_var(tail(vlist), pcnt, ncnt, best_v, best_score)
        }
    }
}

/// Partition active inequalities into positive-, negative-, and zero-coefficient buckets for a chosen variable.
pub fn xan_s_part_by_var(act: Val, v: Val, pos: Val, neg: Val, zero: Val) -> Val {
    if act.is_none() {
        vec![reverse(pos), reverse(neg), reverse(zero)]
    } else {
        let it = head(act);
        let c = xan_lin_coeff(tail(tail(it)), v);
        if (c > 0) {
            xan_s_part_by_var(tail(act), v, cons(it, pos), neg, zero)
        } else if (c < 0) {
            xan_s_part_by_var(tail(act), v, pos, cons(it, neg), zero)
        } else {
            xan_s_part_by_var(tail(act), v, pos, neg, cons(it, zero))
        }
    }
}

/// Eliminate one variable between a single positive inequality and all negative inequalities via GCD-scaled 'comb steps.
pub fn xan_s_fm_cross_inner(ip: Val, lp: Val, a: Val, negs: Val, v: Val, bank: Val, bn: Val, srev: Val, out_act: Val, lim: Val) -> Val {
    if negs.is_none() {
        vec![None, bank, bn, srev, out_act]
    } else if (bn >= lim) {
        vec![sym("budget"), bank, bn, srev, out_act]
    } else {
        let nit = head(negs);
        let in_ = head(nit);
        let ln = tail(nit);
        let b = (0 - xan_lin_coeff(tail(ln), v));
        let g = xan_gcd(a, b);
        let wp = al_div(b, g);
        let wq = al_div(a, g);
        let nlin = xan_lin_add(xan_lin_scale(lp, wp), xan_lin_scale(ln, wq));
        let step = vec![sym("comb"), vec![cons(ip, wp), cons(in_, wq)]];
        if al_truthy(xan_lin_is_contra_p(nlin)) {
            vec![bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), out_act]
        } else if al_truthy(xan_lin_is_taut_p(nlin)) {
            xan_s_fm_cross_inner(ip, lp, a, tail(negs), v, bank, bn, srev, out_act, lim)
        } else {
            xan_s_fm_cross_inner(ip, lp, a, tail(negs), v, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, nlin), out_act), lim)
        }
    }
}

/// Compute all pairwise Fourier-Motzkin cross-combinations for one variable elimination step within the budget.
pub fn xan_s_fm_cross(pos: Val, negs: Val, v: Val, bank: Val, bn: Val, srev: Val, out_act: Val, lim: Val) -> Val {
    if pos.is_none() {
        vec![None, bank, bn, srev, out_act]
    } else {
        let pit = head(pos);
        let ip = head(pit);
        let lp = tail(pit);
        let a = xan_lin_coeff(tail(lp), v);
        let ir = xan_s_fm_cross_inner(ip, lp, a, negs, v, bank, bn, srev, out_act, lim);
        if (!(al_at(ir, 0)).is_none()) {
            ir
        } else {
            xan_s_fm_cross(tail(pos), negs, v, al_at(ir, 1), al_at(ir, 2), al_at(ir, 3), al_at(ir, 4), lim)
        }
    }
}

/// FM loop -> (vec status contra-idx-or-nil st trace) where status in 'contra | 'sat | 'budget
pub fn xan_s_fm_loop(st: Val, trace: Val) -> Val {
    let act = al_at(st, 3);
    if act.is_none() {
        vec![sym("sat"), None, st, trace]
    } else if (al_at(st, 1) >= al_at(st, 4)) {
        vec![sym("budget"), None, st, trace]
    } else {
        let v = xan_s_count_signs_fused(act, None, HashMap::new(), HashMap::new(), None, HashMap::new());
        if v.is_none() {
            vec![sym("sat"), None, st, trace]
        } else {
            let pv = xan_s_part_by_var(act, v, None, None, None);
            let pos = al_at(pv, 0);
            let neg = al_at(pv, 1);
            let zero = al_at(pv, 2);
            let ntrace = cons(vec![v, pos, neg], trace);
            if (pos.is_none() || neg.is_none()) {
                xan_s_fm_loop(vec![al_at(st, 0), al_at(st, 1), al_at(st, 2), zero, al_at(st, 4)], ntrace)
            } else if (xan_proper_list_len(zero) > 350) {
                vec![sym("budget"), None, st, trace]
            } else {
                let cr = xan_s_fm_cross(pos, neg, v, al_at(st, 0), al_at(st, 1), al_at(st, 2), zero, al_at(st, 4));
                if al_eq(al_at(cr, 0), sym("budget")) {
                    vec![sym("budget"), None, st, trace]
                } else if (!(al_at(cr, 0)).is_none()) {
                    vec![
                        sym("contra"),
                        al_at(cr, 0),
                        vec![al_at(cr, 1), al_at(cr, 2), al_at(cr, 3), None, al_at(st, 4)],
                        ntrace
                    ]
                } else {
                    let st1 = vec![al_at(cr, 1), al_at(cr, 2), al_at(cr, 3), al_at(cr, 4), al_at(st, 4)];
                    let nr = xan_s_norm_and_dedup(st1);
                    if (!head(nr).is_none()) {
                        vec![sym("contra"), head(nr), tail(nr), ntrace]
                    } else {
                        xan_s_fm_loop(tail(nr), ntrace)
                    }
                }
            }
        }
    }
}

/// Exact Rational Witness Back-Substitution to Detect Integer Gaps for Branch-and-Bound
/// Rational: (cons num den) with den > 0
pub fn xan_rat_le_p(r1: Val, r2: Val) -> Val {
    ((head(r1) * tail(r2)) <= (head(r2) * tail(r1)))
}

/// Return the larger of two exact rational numbers (treating nil as -infinity).
pub fn xan_rat_max(r1: Val, r2: Val) -> Val {
    if r1.is_none() {
        r2
    } else if r2.is_none() {
        r1
    } else if al_truthy(xan_rat_le_p(r1, r2)) {
        r2
    } else {
        r1
    }
}

/// Return the smaller of two exact rational numbers (treating nil as +infinity).
pub fn xan_rat_min(r1: Val, r2: Val) -> Val {
    if r1.is_none() {
        r2
    } else if r2.is_none() {
        r1
    } else if al_truthy(xan_rat_le_p(r1, r2)) {
        r1
    } else {
        r2
    }
}

/// Evaluate all already-assigned variables in a linear form during exact rational back-substitution.
pub fn xan_eval_other_vars(cs: Val, skip_v: Val, asgn: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        let p = head(cs);
        let u = head(p);
        let c = tail(p);
        if (u == skip_v) {
            xan_eval_other_vars(tail(cs), skip_v, asgn, acc)
        } else {
            let val = al_map_get_or(asgn, u, 0);
            xan_eval_other_vars(tail(cs), skip_v, asgn, (acc + (c * val)))
        }
    }
}

/// For c*v + rest <= 0 with c > 0 => v <= (-rest)/c
pub fn xan_trace_upper(pos: Val, v: Val, asgn: Val, best: Val) -> Val {
    if pos.is_none() {
        best
    } else {
        let lin = tail(head(pos));
        let c = xan_lin_coeff(tail(lin), v);
        let rest = (head(lin) + xan_eval_other_vars(tail(lin), v, asgn, 0));
        let cand = cons((0 - rest), c);
        xan_trace_upper(tail(pos), v, asgn, xan_rat_min(best, cand))
    }
}

/// For (-b)*v + rest <= 0 with b > 0 => v >= rest/b
pub fn xan_trace_lower(neg: Val, v: Val, asgn: Val, best: Val) -> Val {
    if neg.is_none() {
        best
    } else {
        let lin = tail(head(neg));
        let b = (0 - xan_lin_coeff(tail(lin), v));
        let rest = (head(lin) + xan_eval_other_vars(tail(lin), v, asgn, 0));
        let cand = cons(rest, b);
        xan_trace_lower(tail(neg), v, asgn, xan_rat_max(best, cand))
    }
}

/// Returns (cons 'int-sat asgn) or (cons 'gap (cons v k)) where v has fractional gap at floor(hi)=k
pub fn xan_s_backsub_int(trace: Val, asgn: Val) -> Val {
    if trace.is_none() {
        cons(sym("int-sat"), asgn)
    } else {
        let fr = head(trace);
        let v = al_at(fr, 0);
        let lo = xan_trace_lower(al_at(fr, 2), v, asgn, None);
        let hi = xan_trace_upper(al_at(fr, 1), v, asgn, None);
        if (lo.is_none() && hi.is_none()) {
            xan_s_backsub_int(tail(trace), map_put(asgn, v, 0))
        } else if lo.is_none() {
            let k = al_div(head(hi), tail(hi));
            xan_s_backsub_int(tail(trace), map_put(asgn, v, k))
        } else if hi.is_none() {
            let k = xan_ceil_div(head(lo), tail(lo));
            xan_s_backsub_int(tail(trace), map_put(asgn, v, k))
        } else {
            let ilo = xan_ceil_div(head(lo), tail(lo));
            let ihi = al_div(head(hi), tail(hi));
            if (ilo <= ihi) {
                xan_s_backsub_int(tail(trace), map_put(asgn, v, ilo))
            } else {
                cons(sym("gap"), cons(v, ihi))
            }
        }
    }
}

/// Single-pass classification of nonlinear terms:
/// (vec static-nl-tids dyn-nl-tids has-mul nl-vars)
pub fn xan_s_classify_nl_loop(tids: XanIntList, terms: HashMap<i64, Val>, snl: XanIntList, dnl: XanIntList, has_mul: bool, nlv: XanIntUSet) -> Vec<Val> {
    if tids.is_none() {
        vec![reverse(snl), reverse(dnl), has_mul, nlv]
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        let tag = al_at(td, 0);
        if al_eq(tag, sym("mul")) {
            let a = al_at(td, 1);
            let b = al_at(td, 2);
            let snl1 = (if (a == b) { cons(tid, snl) } else { snl });
            let m1: XanIntUSet = map_put(nlv, tid, true);
            let m2: XanIntUSet = map_put(m1, a, true);
            let m3: XanIntUSet = map_put(m2, b, true);
            xan_s_classify_nl_loop(tail(tids), terms, snl1, cons(tid, dnl), true, m3)
        } else if al_eq(tag, sym("fdiv")) {
            let m1: XanIntUSet = map_put(nlv, tid, true);
            let m2: XanIntUSet = map_put(m1, al_at(td, 1), true);
            let m3: XanIntUSet = map_put(m2, al_at(td, 2), true);
            xan_s_classify_nl_loop(tail(tids), terms, snl, cons(tid, dnl), has_mul, m3)
        } else if al_eq(tag, sym("fmod")) {
            let m1: XanIntUSet = map_put(nlv, tid, true);
            let m2: XanIntUSet = map_put(m1, al_at(td, 1), true);
            let m3: XanIntUSet = map_put(m2, al_at(td, 2), true);
            xan_s_classify_nl_loop(tail(tids), terms, snl, dnl, has_mul, m3)
        } else if (al_eq(tag, sym("fdiv-c")) || al_eq(tag, sym("fmod-c"))) {
            xan_s_classify_nl_loop(tail(tids), terms, cons(tid, snl), dnl, has_mul, nlv)
        } else {
            xan_s_classify_nl_loop(tail(tids), terms, snl, dnl, has_mul, nlv)
        }
    }
}

/// Scan all term IDs to classify nonlinear subterms (squares, products, divisions) for nonlinear bound-tightening lemmas.
pub fn xan_s_classify_nl(all_tids: Val, terms: Val) -> Val {
    xan_s_classify_nl_loop(all_tids, terms, None, None, None, HashMap::new())
}

/// Certifying single-pass interval bound propagation for nonlinear terms:
/// Given active inequalities and current single-var bounds (lom/him), derive tighter
/// single-var bounds for variables (e.g. from y+z=w or q+r<=K) using exact CG comb/div steps.
pub fn xan_s_try_bound_comb(cs: Val, target_v: Val, c_target: Val, lom: Val, him: Val, acc_w: Val, acc_lin: Val) -> Val {
    if cs.is_none() {
        cons(acc_w, acc_lin)
    } else {
        let p = head(cs);
        let u = head(p);
        let cu = tail(p);
        if (u == target_v) {
            xan_s_try_bound_comb(tail(cs), target_v, c_target, lom, him, acc_w, acc_lin)
        } else {
            let b = (if (cu > 0) { lom.get(u) } else { him.get(u) });
            if b.is_none() {
                None
            } else {
                let w = xan_abs(cu);
                let b_idx = tail(b);
                let b_k = head(b);
                let b_lin = cons(b_k, vec![cons(u, (if (cu > 0) { -1 } else { 1 }))]);
                let nlin = xan_lin_add(acc_lin, xan_lin_scale(b_lin, w));
                xan_s_try_bound_comb(tail(cs), target_v, c_target, lom, him, cons(cons(b_idx, w), acc_w), nlin)
            }
        }
    }
}

/// Try tightening each variable's lower or upper bound from one linear inequality by combining it with current bounds on the other variables and emitting proof steps.
pub fn xan_s_prop_one_ineq_vars(cs_rem: Val, idx: Val, lin: Val, lom: Val, him: Val, st: Val, chg: Val) -> Val {
    if (cs_rem.is_none() || (al_at(st, 1) >= al_at(st, 4))) {
        vec![lom, him, st, chg]
    } else {
        let p = head(cs_rem);
        let v = head(p);
        let cv = tail(p);
        let res = xan_s_try_bound_comb(tail(lin), v, cv, lom, him, vec![cons(idx, 1)], lin);
        if res.is_none() {
            xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom, him, st, chg)
        } else {
            let wlist = head(res);
            let raw_lin = tail(res);
            let abs_cv = xan_abs(cv);
            let k_final = (if (abs_cv > 1) { xan_ceil_div(head(raw_lin), abs_cv) } else { head(raw_lin) });
            let is_lo = (cv < 0);
            let old_b = (if al_truthy(is_lo) { lom.get(v) } else { him.get(v) });
            if ((!old_b.is_none()) && (k_final <= head(old_b))) {
                xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom, him, st, chg)
            } else {
                let st1 = xan_s_emit_step(st, vec![sym("comb"), wlist], raw_lin);
                let idx1 = al_wrap((al_at(st1, 1) - 1));
                let st2 = if (abs_cv > 1) {
                    xan_s_emit_step(st1, vec![sym("div"), idx1, abs_cv], cons(k_final, vec![cons(v, (if al_truthy(is_lo) { -1 } else { 1 }))]))
                } else {
                    st1
                };
                let b_idx = al_wrap((al_at(st2, 1) - 1));
                let lom1 = (if al_truthy(is_lo) { map_put(lom, v, cons(k_final, b_idx)) } else { lom });
                let him1 = (if al_truthy(is_lo) { him } else { map_put(him, v, cons(k_final, b_idx)) });
                xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom1, him1, st2, true)
            }
        }
    }
}

/// Sweep one bound-propagation pass over active multi-variable inequalities (skipping unit and >32-variable rows) within the step budget.
pub fn xan_s_prop_bounds_pass(act: Val, lom: Val, him: Val, st: Val, chg: Val) -> Val {
    if (act.is_none() || (al_at(st, 1) >= al_at(st, 4))) {
        vec![lom, him, st, chg]
    } else {
        let it = head(act);
        let idx = head(it);
        let lin = tail(it);
        let cs = tail(lin);
        if (cs.is_none() || tail(cs).is_none() || (xan_proper_list_len(cs) > 32)) {
            xan_s_prop_bounds_pass(tail(act), lom, him, st, chg)
        } else {
            let r = xan_s_prop_one_ineq_vars(cs, idx, lin, lom, him, st, chg);
            xan_s_prop_bounds_pass(tail(act), al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
        }
    }
}

/// Iterate alternating-direction linear bound-propagation passes up to `rounds` times until no bound tightens.
pub fn xan_s_prop_bounds_rounds(act: Val, lom: Val, him: Val, st: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        vec![lom, him, st]
    } else {
        let r = xan_s_prop_bounds_pass(act, lom, him, st, None);
        if (al_at(r, 3)).is_none() {
            vec![al_at(r, 0), al_at(r, 1), al_at(r, 2)]
        } else {
            xan_s_prop_bounds_rounds(reverse(act), al_at(r, 0), al_at(r, 1), al_at(r, 2), al_wrap((rounds - 1)))
        }
    }
}

/// Top-level certifying refutation search (with B&B split depth limit & preclassified NL info)
pub fn xan_s_refute_lia_ex(hyps_le: Val, hyps_teq: Val, all_tids: Val, terms: Val, cc_eqs: Val, nl_info: Val, bb_depth: Val) -> Val {
    let initial = xan_s_load_hyps(hyps_le, 0, HashMap::new(), None);
    let c0 = head(initial);
    if (!c0.is_none()) {
        vec![sym("cg"), None, c0]
    } else {
        let st0 = tail(initial);
        let static_nl = al_at(nl_info, 0);
        let dyn_nl = al_at(nl_info, 1);
        let has_mul = al_at(nl_info, 2);
        let nl_vars = al_at(nl_info, 3);
        let st1 = (if cc_eqs.is_none() { st0 } else { xan_s_inject_cc_eqs(cc_eqs, st0) });
        let st2 = if static_nl.is_none() {
            st1
        } else {
            xan_s_inject_static_nl(static_nl, all_tids, terms, st1)
        };
        let nr0 = xan_s_norm_and_dedup(st2);
        if (!head(nr0).is_none()) {
            vec![sym("cg"), reverse(al_at(tail(nr0), 2)), head(nr0)]
        } else {
            let st3 = tail(nr0);
            let er0 = if dyn_nl.is_none() {
                cons(st3, HashMap::new())
            } else {
                {
                    let bs0 = xan_s_collect_bounds(al_at(st3, 3), HashMap::new(), HashMap::new());
                    let pb0 = xan_s_prop_bounds_rounds(al_at(st3, 3), head(bs0), tail(bs0), st3, 6);
                    xan_s_enrich_nl(dyn_nl, all_tids, terms, al_at(pb0, 0), al_at(pb0, 1), al_at(pb0, 2), HashMap::new())
                }
            };
            let nr1 = if (al_at(head(er0), 1) == al_at(st3, 1)) {
                cons(None, head(er0))
            } else {
                xan_s_norm_and_dedup(head(er0))
            };
            if (!head(nr1).is_none()) {
                vec![sym("cg"), reverse(al_at(tail(nr1), 2)), head(nr1)]
            } else {
                let poly_hit = if has_mul.is_none() {
                    None
                } else {
                    xan_s_try_poly_contra(al_at(tail(nr1), 3), dyn_nl, terms, tail(nr1))
                };
                if (!poly_hit.is_none()) {
                    poly_hit
                } else {
                    let ue = xan_s_elim_unit_eqs(tail(nr1), nl_vars, None, 40);
                    if (!(al_at(ue, 0)).is_none()) {
                        vec![sym("cg"), reverse(al_at(al_at(ue, 1), 2)), al_at(ue, 0)]
                    } else {
                        let st4 = al_at(ue, 1);
                        let eq_trace = al_at(ue, 2);
                        let nr2 = if dyn_nl.is_none() {
                            cons(None, st4)
                        } else {
                            {
                                let bs1 = xan_s_collect_bounds(al_at(st4, 3), HashMap::new(), HashMap::new());
                                let pb1 = xan_s_prop_bounds_rounds(al_at(st4, 3), head(bs1), tail(bs1), st4, 6);
                                let er1 = xan_s_enrich_nl(dyn_nl, all_tids, terms, al_at(pb1, 0), al_at(pb1, 1), al_at(pb1, 2), tail(er0));
                                if (al_at(head(er1), 1) == al_at(st4, 1)) {
                                    cons(None, head(er1))
                                } else {
                                    xan_s_norm_and_dedup(head(er1))
                                }
                            }
                        };
                        if (!head(nr2).is_none()) {
                            vec![sym("cg"), reverse(al_at(tail(nr2), 2)), head(nr2)]
                        } else {
                            let fmr = xan_s_fm_loop(tail(nr2), eq_trace);
                            if al_eq(al_at(fmr, 0), sym("contra")) {
                                vec![sym("cg"), reverse(al_at(al_at(fmr, 2), 2)), al_at(fmr, 1)]
                            } else if (al_eq(al_at(fmr, 0), sym("sat")) && (bb_depth < 8)) {
                                let bsr = xan_s_backsub_int(al_at(fmr, 3), HashMap::new());
                                if al_eq(head(bsr), sym("gap")) {
                                    let gv = head(tail(bsr));
                                    let gk = tail(tail(bsr));
                                    let lexpr = xan_lin_var(gv);
                                    let left_le = xan_lin_add(lexpr, xan_lin_const((0 - gk)));
                                    let right_le = xan_lin_add(xan_lin_neg(lexpr), xan_lin_const((gk + 1)));
                                    let lcert = xan_s_refute_lia_ex(cons(left_le, hyps_le), hyps_teq, all_tids, terms, cc_eqs, nl_info, al_wrap((bb_depth + 1)));
                                    if lcert.is_none() {
                                        None
                                    } else {
                                        let rcert = xan_s_refute_lia_ex(cons(right_le, hyps_le), hyps_teq, all_tids, terms, cc_eqs, nl_info, al_wrap((bb_depth + 1)));
                                        if rcert.is_none() {
                                            None
                                        } else {
                                            vec![sym("split"), lexpr, gk, lcert, rcert]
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
                }
            }
        }
    }
}

/// Run LIA refutation with on-demand nonlinear term classification before delegating to `xan-s-refute-lia-ex`.
pub fn xan_s_refute_lia(hyps_le: Val, hyps_teq: Val, all_tids: Val, terms: Val, cc_eqs: Val, bb_depth: Val) -> Val {
    xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs, xan_s_classify_nl(all_tids, terms), bb_depth)
}

/// Full VC Refuter: CC + Vector Read-Over-Write + LIA + Mandatory Kernel Gate
/// Build the ordered list of term IDs 0..n-1 for congruence closure and nonlinear enrichment passes.
pub fn xan_s_collect_tids_loop(i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xan_s_collect_tids_loop(al_wrap((i + 1)), n, cons(i, acc))
    }
}

/// Find an exact opposing coefficient vector in a short hypothesis prefix. A miss still goes to full search.
// local
fn xan_s_quick_opposite(hyps: Vec<Val>, idx: i64, cs: Vec<Val>, threshold: Val) -> Option<i64> {
    if (hyps.is_none() || (idx > 32)) {
        None
    } else if ((caar(hyps) > threshold) && (cdar(hyps) == cs)) {
        idx
    } else {
        xan_s_quick_opposite(tail(hyps), al_wrap((idx + 1)), cs, threshold)
    }
}

/// Build a plain CG certificate for a constant contradiction or two exact opposing inequalities.
/// Bank indices are in input order; the unmodified kernel replays all arithmetic and checks the conclusion.
// local
fn xan_s_quick_cg(hyps: Vec<Val>) -> Val {
    if hyps.is_none() {
        None
    } else {
        let h = head(hyps);
        if tail(h).is_none() {
            if (head(h) > 0) {
                vec![sym("cg"), None, 0]
            } else {
                None
            }
        } else if tail(hyps).is_none() {
            None
        } else {
            let idx = xan_s_quick_opposite(tail(hyps), 1, xan_lin_neg_coeffs(tail(h), None), (0 - head(h)));
            if idx.is_none() {
                None
            } else {
                vec![sym("cg"), vec![vec![sym("comb"), vec![cons(0, 1), cons(idx, 1)]]], xan_proper_list_len(hyps)]
            }
        }
    }
}

/// Attempt a pure LIA refutation using precomputed nonlinear metadata and return the certificate only if the kernel checker verifies it.
pub fn xan_s_prove_lia_only_ex(hyps_le: Val, hyps_teq: Val, all_tids: Val, terms: Val, nl_info: Val) -> Val {
    let cert = al_or(
        xan_s_quick_cg(hyps_le),
        || xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, None, nl_info, 0)
    );
    if ((!cert.is_none()) &&
        al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, None, terms, cert, 0))) {
        cert
    } else {
        None
    }
}

/// Run the LIA refuter and immediately gate its certificate through the zero-trust kernel (for vector/NO lemmas).
pub fn xan_s_prove_lia_only(hyps_le: Val, hyps_teq: Val, all_tids: Val, terms: Val) -> Val {
    xan_s_prove_lia_only_ex(hyps_le, hyps_teq, all_tids, terms, xan_s_classify_nl(all_tids, terms))
}

/// Locate an existing 'vlen(v) term ID in the terms table for vector read-over-write axiom instantiation.
pub fn xan_s_find_vlen_id(tids: Val, terms: Val, v: Val) -> Val {
    if tids.is_none() {
        None
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        if (al_eq(al_at(td, 0), sym("app")) &&
            al_eq(al_at(td, 1), sym("vlen")) &&
            (xan_proper_list_len(al_at(td, 2)) == 1) &&
            (head(al_at(td, 2)) == v)) {
            tid
        } else {
            xan_s_find_vlen_id(tail(tids), terms, v)
        }
    }
}

/// Add vector read-over-write / read-over-make edges verified by LIA bounds proofs (exact int vecs only, NEVER f32vec!)
pub fn xan_s_cc_add_vec_axioms(tids: Val, all_tids: Val, hyps_le: Val, hyps_teq: Val, terms: Val, adj: Val) -> Val {
    if tids.is_none() {
        adj
    } else {
        let tid = head(tids);
        let td = terms.get(tid);
        if (al_eq(al_at(td, 0), sym("app")) &&
            pairp(al_at(td, 1)) &&
            al_eq(head(al_at(td, 1)), sym("vref")) &&
            al_truthy(xan_exact_int_vec_kind_p(tail(al_at(td, 1)))) &&
            (xan_proper_list_len(al_at(td, 2)) == 2)) {
            let vt = tail(al_at(td, 1));
            let vs = nth(0, al_at(td, 2));
            let j = nth(1, al_at(td, 2));
            let ds = terms.get(vs);
            if (al_eq(al_at(ds, 0), sym("app")) &&
                pairp(al_at(ds, 1)) &&
                al_eq(head(al_at(ds, 1)), sym("vset")) &&
                al_eq(tail(al_at(ds, 1)), vt) &&
                (xan_proper_list_len(al_at(ds, 2)) == 3)) {
                let v0 = nth(0, al_at(ds, 2));
                let i = nth(1, al_at(ds, 2));
                let x = nth(2, al_at(ds, 2));
                let vlen_id = xan_s_find_vlen_id(all_tids, terms, v0);
                let eq_ij = if (i == j) {
                    vec![sym("refl"), i]
                } else {
                    {
                        let clt = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_sub(xan_lin_var(i), xan_lin_var(j)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms);
                        let cgt = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_sub(xan_lin_var(j), xan_lin_var(i)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms);
                        if ((!clt.is_none()) && (!cgt.is_none())) {
                            vec![sym("lia-eq"), clt, cgt]
                        } else {
                            None
                        }
                    }
                };
                if ((!vlen_id.is_none()) && (!eq_ij.is_none())) {
                    let c_ge0 = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_var(i), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms);
                    let c_lt = xan_s_prove_lia_only(cons(xan_lin_sub(xan_lin_var(vlen_id), xan_lin_var(i)), hyps_le), hyps_teq, all_tids, terms);
                    if ((!c_ge0.is_none()) && (!c_lt.is_none())) {
                        xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, xan_s_adj_add(adj, tid, x, vec![sym("vec-ref-set-same"), eq_ij, vlen_id, c_ge0, c_lt]))
                    } else {
                        xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
                    }
                } else {
                    xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
                }
            } else if (al_eq(al_at(ds, 0), sym("app")) &&
                pairp(al_at(ds, 1)) &&
                al_eq(head(al_at(ds, 1)), sym("vmake")) &&
                al_eq(tail(al_at(ds, 1)), vt) &&
                (xan_proper_list_len(al_at(ds, 2)) == 2)) {
                let n = nth(0, al_at(ds, 2));
                let x = nth(1, al_at(ds, 2));
                let c_ge0 = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_var(j), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms);
                let c_lt = xan_s_prove_lia_only(cons(xan_lin_sub(xan_lin_var(n), xan_lin_var(j)), hyps_le), hyps_teq, all_tids, terms);
                if ((!c_ge0.is_none()) && (!c_lt.is_none())) {
                    xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, xan_s_adj_add(adj, tid, x, vec![sym("vec-ref-make"), c_ge0, c_lt]))
                } else {
                    xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
                }
            } else {
                xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
            }
        } else {
            xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
        }
    }
}

/// Collect CC-relevant int terms (args of repeated-op app terms, hyps-tne int endpoints, or int nodes already in adj).
/// Any int term outside this set has degree 0 in adj, no tne, and no repeated-op app parent, so Nelson-Oppen LIA->CC
/// propagation on it can never trigger congr, ctor-inj, ctor-disjoint, or teq-contra.
pub fn xan_s_add_int_args(args: XanIntList, terms: HashMap<i64, Val>, m: XanIntUSet) -> XanIntUSet {
    if args.is_none() {
        m
    } else {
        let a = head(args);
        if al_truthy(xan_term_is_int_p(a, terms)) {
            xan_s_add_int_args(tail(args), terms, map_put(m, a, true))
        } else {
            xan_s_add_int_args(tail(args), terms, m)
        }
    }
}

/// Record all integer-typed argument term IDs from applications in one congruence bucket for targeted Nelson-Oppen equality probing.
pub fn xan_s_add_bucket_int_args(tids: XanIntList, terms: HashMap<i64, Val>, m: XanIntUSet) -> XanIntUSet {
    if tids.is_none() {
        m
    } else {
        let td = terms.get(head(tids));
        xan_s_add_bucket_int_args(tail(tids), terms, xan_s_add_int_args(al_at(td, 2), terms, m))
    }
}

/// Aggregate integer-typed application arguments across all multi-term congruence buckets into `m`.
pub fn xan_s_add_buckets_int_args(buckets: Vec<XanIntList>, terms: HashMap<i64, Val>, m: XanIntUSet) -> XanIntUSet {
    if buckets.is_none() {
        m
    } else {
        xan_s_add_buckets_int_args(tail(buckets), terms, xan_s_add_bucket_int_args(head(buckets), terms, m))
    }
}

/// Record integer-typed endpoints of term-disequality hypotheses in the set of Nelson-Oppen relevant integer terms.
pub fn xan_s_add_tne_ints(hyps_tne: Vec<(i64, i64)>, terms: HashMap<i64, Val>, m: XanIntUSet) -> XanIntUSet {
    if hyps_tne.is_none() {
        m
    } else {
        let p = head(hyps_tne);
        let a = head(p);
        let b = tail(p);
        let m1: XanIntUSet = (if al_truthy(xan_term_is_int_p(a, terms)) { map_put(m, a, true) } else { m });
        let m2: XanIntUSet = (if al_truthy(xan_term_is_int_p(b, terms)) { map_put(m1, b, true) } else { m1 });
        xan_s_add_tne_ints(tail(hyps_tne), terms, m2)
    }
}

/// Record integer-typed nodes present in the congruence adjacency graph as Nelson-Oppen relevant integer terms.
pub fn xan_s_add_adj_ints(ks: XanIntList, terms: HashMap<i64, Val>, m: XanIntUSet) -> XanIntUSet {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        if al_truthy(xan_term_is_int_p(k, terms)) {
            xan_s_add_adj_ints(tail(ks), terms, map_put(m, k, true))
        } else {
            xan_s_add_adj_ints(tail(ks), terms, m)
        }
    }
}

/// Collect the minimal set of integer term IDs shared across congruence buckets, disequalities, and EUF edges to avoid wasteful Nelson-Oppen probing.
pub fn xan_s_cc_relevant_ints(buckets: Vec<XanIntList>, hyps_tne: Vec<(i64, i64)>, adj: HashMap<i64, Val>, terms: HashMap<i64, Val>) -> XanIntList {
    let m0: XanIntUSet = xan_s_add_buckets_int_args(buckets, terms, HashMap::new());
    let m1: XanIntUSet = xan_s_add_tne_ints(hyps_tne, terms, m0);
    let m2: XanIntUSet = (if (adj.len() == 0) { m1 } else { xan_s_add_adj_ints(map_keys(adj), terms, m1) });
    map_keys(m2)
}

/// Propagate LIA-proved equalities between CC-relevant int terms into CC (for congruence on app args!)
/// Returns (cons changed-p adj)
pub fn xan_s_cc_add_lia_eqs_inner(id1: Val, rest: Val, hyps_le: Val, hyps_teq: Val, all_tids: Val, terms: Val, nl_info: Val, adj: Val, chg: Val) -> Val {
    if rest.is_none() {
        cons(chg, adj)
    } else {
        let id2 = head(rest);
        if (xan_s_cc_find_proof(adj, id1, id2)).is_none() {
            let clt = xan_s_prove_lia_only_ex(cons(xan_lin_add(xan_lin_sub(xan_lin_var(id1), xan_lin_var(id2)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms, nl_info);
            if clt.is_none() {
                xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
            } else {
                let cgt = xan_s_prove_lia_only_ex(cons(xan_lin_add(xan_lin_sub(xan_lin_var(id2), xan_lin_var(id1)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms, nl_info);
                if cgt.is_none() {
                    xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
                } else {
                    xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, xan_s_adj_add(adj, id1, id2, vec![sym("lia-eq"), clt, cgt]), true)
                }
            }
        } else {
            xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
        }
    }
}

/// Probe pairs of relevant integer terms via LIA for implied equalities and add justified `'lia-eq` edges to the EUF graph.
pub fn xan_s_cc_add_lia_eqs_loop(tids: Val, all_tids: Val, hyps_le: Val, hyps_teq: Val, terms: Val, nl_info: Val, adj: Val, chg: Val) -> Val {
    if (tids.is_none() || tail(tids).is_none()) {
        cons(chg, adj)
    } else {
        let r = xan_s_cc_add_lia_eqs_inner(head(tids), tail(tids), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg);
        xan_s_cc_add_lia_eqs_loop(tail(tids), all_tids, hyps_le, hyps_teq, terms, nl_info, tail(r), head(r))
    }
}

/// MANDATORY KERNEL-GATED REFUTATION ENTRYPOINT
/// Returns (cons 'ok cert) | (cons 'kernel-err msg) | (cons 'unproved nil)
pub fn xan_prove_refutation_core(hyps_le: Val, hyps_teq: Val, hyps_tne: Val, next_id: Val, terms: Val) -> Val {
    let all_tids = xan_s_collect_tids_loop(0, next_id, None);
    let nl_info = xan_s_classify_nl(all_tids, terms);
    let buckets = xan_s_cc_build_buckets(all_tids, terms);
    let adj0 = xan_s_cc_init_hyps(hyps_teq, HashMap::new());
    let adj1 = xan_s_cc_add_struct_projs(all_tids, terms, adj0);
    let adj2 = xan_s_cc_add_vec_axioms(all_tids, all_tids, hyps_le, hyps_teq, terms, adj1);
    let adj3 = xan_s_cc_saturate_buckets(buckets, terms, adj2, 5);
    let cc_hit = al_or(xan_s_cc_check_tne(hyps_tne, adj3), || xan_s_cc_check_disjoint(all_tids, terms, adj3));
    if (!cc_hit.is_none()) {
        if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cc_hit, 0)) {
            cons(sym("ok"), cc_hit)
        } else {
            cons(sym("kernel-err"), "Internal kernel rejection on CC certificate")
        }
    } else {
        let cc_eqs = xan_s_cc_collect_int_eqs(all_tids, terms, adj3, None);
        let lia_cert = xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs, nl_info, 0);
        if (!lia_cert.is_none()) {
            if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, lia_cert, 0)) {
                cons(sym("ok"), lia_cert)
            } else {
                cons(sym("kernel-err"), "Internal kernel rejection on LIA certificate")
            }
        } else {
            let cc_ints = (if (next_id > 48) { None } else { xan_s_cc_relevant_ints(buckets, hyps_tne, adj3, terms) });
            if (cc_ints.is_none() || tail(cc_ints).is_none()) {
                cons(sym("unproved"), None)
            } else {
                let no_r = xan_s_cc_add_lia_eqs_loop(cc_ints, all_tids, hyps_le, hyps_teq, terms, nl_info, adj3, None);
                if head(no_r).is_none() {
                    cons(sym("unproved"), None)
                } else {
                    let adj4 = tail(no_r);
                    let adj5 = xan_s_cc_saturate_buckets(buckets, terms, adj4, 4);
                    let cc_hit2 = al_or(xan_s_cc_check_tne(hyps_tne, adj5), || xan_s_cc_check_disjoint(all_tids, terms, adj5));
                    if (!cc_hit2.is_none()) {
                        if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cc_hit2, 0)) {
                            cons(sym("ok"), cc_hit2)
                        } else {
                            cons(sym("kernel-err"), "Internal kernel rejection on NO-CC certificate")
                        }
                    } else {
                        let cc_eqs2 = xan_s_cc_collect_int_eqs(all_tids, terms, adj5, None);
                        let lia_cert2 = if cc_eqs2.is_none() {
                            None
                        } else {
                            xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs2, nl_info, 0)
                        };
                        if lia_cert2.is_none() {
                            cons(sym("unproved"), None)
                        } else if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, lia_cert2, 0)) {
                            cons(sym("ok"), lia_cert2)
                        } else {
                            cons(sym("kernel-err"), "Internal kernel rejection on NO-LIA certificate")
                        }
                    }
                }
            }
        }
    }
}

/// Run the refutation prover in a scratch arena, avoiding graph construction for a direct CG contradiction.
pub fn xan_prove_refutation(hyps_le: Val, hyps_teq: Val, hyps_tne: Val, next_id: Val, terms: Val) -> Val {
    {
        // with-arena
        let cert = xan_s_quick_cg(hyps_le);
        if cert.is_none() {
            xan_prove_refutation_core(hyps_le, hyps_teq, hyps_tne, next_id, terms)
        } else if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cert, 0)) {
            cons(sym("ok"), cert)
        } else {
            cons(sym("kernel-err"), "Internal kernel rejection on direct CG certificate")
        }
    }
}

/// Create the initial symbolic state with canonical boolean literal terms t (id 0), nil (id 1), and t != nil.
pub fn xan_st_init() -> Val {
    let t0 = map_put(map_put(HashMap::new(), 0, vec![sym("app"), cons(sym("bool-lit"), true), None, sym("bool")]), 1, vec![sym("app"), cons(sym("bool-lit"), None), None, sym("bool")]);
    let c0 = map_put(map_put(HashMap::new(), "bool:t", 0), "bool:nil", 1);
    vec![2, t0, c0, None, None, vec![cons(0, 1)], 0, 0]
}

/// Return the reserved symbolic term ID (0) representing boolean true.
pub fn xan_st_true_id() -> Val {
    0
}

/// Return the reserved symbolic term ID (1) representing boolean false/nil.
pub fn xan_st_false_id() -> Val {
    1
}

/// Allocate a new uncached symbolic term ID with the given descriptor in the state.
pub fn xan_st_alloc_fresh(st: Val, desc: Val) -> Val {
    let id = al_at(st, 0);
    cons(
        id,
        vec![
            al_wrap((id + 1)),
            map_put(al_at(st, 1), id, desc),
            al_at(st, 2),
            al_at(st, 3),
            al_at(st, 4),
            al_at(st, 5),
            al_at(st, 6),
            al_at(st, 7)
        ]
    )
}

/// Hash-cons a deterministic symbolic term by string key so identical expressions share one term ID.
pub fn xan_st_alloc_cached(st: Val, key: Val, desc: Val) -> Val {
    let tc = al_at(st, 2);
    if tc.contains_key(key) {
        cons(tc.get(key), st)
    } else {
        let id = al_at(st, 0);
        cons(
            id,
            vec![
                al_wrap((id + 1)),
                map_put(al_at(st, 1), id, desc),
                map_put(tc, key, id),
                al_at(st, 3),
                al_at(st, 4),
                al_at(st, 5),
                al_at(st, 6),
                al_at(st, 7)
            ]
        )
    }
}

/// Conjoin a canonical linear inequality hypothesis (lin <= 0) onto a symbolic path state.
pub fn xan_st_add_le(st: Val, lin: Val) -> Val {
    vec![
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        cons(lin, al_at(st, 3)),
        al_at(st, 4),
        al_at(st, 5),
        al_at(st, 6),
        al_at(st, 7)
    ]
}

/// Conjoin an exact integer equality (lin = 0) as both lin <= 0 and -lin <= 0.
pub fn xan_st_add_eq_int(st: Val, lin: Val) -> Val {
    xan_st_add_le(xan_st_add_le(st, lin), xan_lin_neg(lin))
}

/// Record a term equality hypothesis (t1 = t2), also adding linear equalities when both terms are integers.
pub fn xan_st_add_teq(st: Val, t1: Val, t2: Val) -> Val {
    if (t1 == t2) {
        st
    } else {
        let s1 = vec![
            al_at(st, 0),
            al_at(st, 1),
            al_at(st, 2),
            al_at(st, 3),
            cons(cons(t1, t2), al_at(st, 4)),
            al_at(st, 5),
            al_at(st, 6),
            al_at(st, 7)
        ];
        let terms = al_at(s1, 1);
        if (al_truthy(xan_term_is_int_p(t1, terms)) && al_truthy(xan_term_is_int_p(t2, terms))) {
            xan_st_add_eq_int(s1, xan_lin_sub(xan_lin_var(t1), xan_lin_var(t2)))
        } else {
            s1
        }
    }
}

/// Record a term disequality hypothesis (t1 != t2) onto a symbolic path state.
pub fn xan_st_add_tne(st: Val, t1: Val, t2: Val) -> Val {
    vec![
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        cons(cons(t1, t2), al_at(st, 5)),
        al_at(st, 6),
        al_at(st, 7)
    ]
}

/// Increment the state's verified VC and kernel-checked certificate counters.
pub fn xan_st_bump_vc(st: Val, n_vc: Val, n_cert: Val) -> Val {
    vec![
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        al_at(st, 5),
        al_wrap((al_at(st, 6) + n_vc)),
        al_wrap((al_at(st, 7) + n_cert))
    ]
}

/// Intern a cached symbolic term constrained to equal a specific exact BigInt constant.
pub fn xan_st_int_const(st: Val, n: Val) -> Val {
    let key = concat("int:", n.to_string());
    let tc = al_at(st, 2);
    if tc.contains_key(key) {
        cons(tc.get(key), st)
    } else {
        let ar = xan_st_alloc_cached(st, key, vec![sym("var"), concat("__c_", n.to_string()), sym("int")]);
        let id = head(ar);
        let s1 = tail(ar);
        let s2 = xan_st_add_eq_int(s1, xan_lin_add(xan_lin_var(id), xan_lin_const((0 - n))));
        cons(id, s2)
    }
}

/// Intern a cached symbolic literal term (string, symbol, or empty list) with its semantic kind.
pub fn xan_st_lit(st: Val, val: Val, kind: Val) -> Val {
    let key = concat("lit:", kind.to_string(), ":", val.to_string());
    xan_st_alloc_cached(st, key, vec![sym("app"), cons(sym("lit"), val), None, kind])
}

/// Conjoin lower and upper integer range hypotheses (lo <= vid <= hi) onto a symbolic state.
pub fn xan_st_assume_range(st: Val, vid: Val, lo: Val, hi: Val) -> Val {
    let s1 = xan_st_add_le(st, xan_lin_add(xan_lin_var_c(vid, -1), xan_lin_const(lo)));
    let s2 = xan_st_add_le(s1, xan_lin_add(xan_lin_var(vid), xan_lin_const((0 - hi))));
    s2
}

/// Intern the cached non-negative container length term vlen(vid) bounded by [0, xan-vlen-max].
pub fn xan_st_vlen(st: Val, vid: Val) -> Val {
    let key = concat("vlen:", vid.to_string());
    let tc = al_at(st, 2);
    if tc.contains_key(key) {
        cons(tc.get(key), st)
    } else {
        let ar = xan_st_alloc_cached(st, key, vec![sym("app"), sym("vlen"), vec![vid], sym("int")]);
        let lid = head(ar);
        let s1 = xan_st_assume_range(tail(ar), lid, 0, xan_vlen_max());
        cons(lid, s1)
    }
}

/// Intern the cached positive ADT structural size term sizeof(tid) >= 1 for termination proofs.
pub fn xan_st_sizeof(st: Val, tid: Val) -> Val {
    let key = concat("sizeof:", tid.to_string());
    let tc = al_at(st, 2);
    if tc.contains_key(key) {
        cons(tc.get(key), st)
    } else {
        let ar = xan_st_alloc_cached(st, key, vec![sym("app"), sym("sizeof"), vec![tid], sym("int")]);
        let sid = head(ar);
        let s1 = xan_st_add_le(tail(ar), xan_lin_add(xan_lin_var_c(sid, -1), xan_lin_const(1)));
        cons(sid, s1)
    }
}

/// Format a list of argument term IDs into a comma-separated hash-cons key fragment.
pub fn xan_ids_key(ids: Val, acc: Val) -> Val {
    if ids.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xan_ids_key(tail(ids), cons(concat(",", head(ids).to_string()), acc))
    }
}

/// Intern a cached uninterpreted/interpreted application term (app op arg-ids kind) in the state, keyed by kind.
pub fn xan_st_app(st: Val, op_key: Val, op: Val, arg_ids: Val, kind: Val) -> Val {
    let key = concat(op_key, ":", format_sexp(kind), "(", xan_ids_key(arg_ids, None), ")");
    xan_st_alloc_cached(st, key, vec![sym("app"), op, arg_ids, kind])
}

/// Check if a state is dead (contradictory under current path hypotheses)
/// Returns (cons 'dead st-bumped) | (cons 'alive st) | (cons 'kernel-err msg)
pub fn xan_st_check_dead(st: Val) -> Val {
    let r = xan_prove_refutation(al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1));
    if al_eq(head(r), sym("ok")) {
        cons(sym("dead"), xan_st_bump_vc(st, 0, 1))
    } else if al_eq(head(r), sym("kernel-err")) {
        r
    } else {
        cons(sym("alive"), st)
    }
}

/// Prove a single linear inequality lin <= 0 on state st (by refuting -lin + 1 <= 0, i.e., lin >= 1)
pub fn xan_vc_prove_le(st: Val, lin: Val, desc: Val) -> Val {
    let neg_goal = xan_lin_add(xan_lin_neg(lin), xan_lin_const(1));
    let r = xan_prove_refutation(cons(neg_goal, al_at(st, 3)), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1));
    if al_eq(head(r), sym("ok")) {
        cons(true, xan_st_bump_vc(st, 1, 1))
    } else if al_eq(head(r), sym("kernel-err")) {
        cons(None, tail(r))
    } else {
        xan_err_cat("Verification failed: could not prove ", desc)
    }
}

/// Prove integer non-zero (v != 0) by refuting v = 0
pub fn xan_vc_prove_nz(st: Val, vid: Val, desc: Val) -> Val {
    let hyps1 = cons(xan_lin_var(vid), cons(xan_lin_var_c(vid, -1), al_at(st, 3)));
    let r = xan_prove_refutation(hyps1, al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1));
    if al_eq(head(r), sym("ok")) {
        cons(true, xan_st_bump_vc(st, 1, 1))
    } else if al_eq(head(r), sym("kernel-err")) {
        cons(None, tail(r))
    } else {
        xan_err_cat("Verification failed: could not prove ", desc)
    }
}

/// Prove integer equality v1 = v2
pub fn xan_vc_prove_int_eq(st: Val, v1: Val, v2: Val, desc: Val) -> Val {
    xan_let_ok((r1(xan_vc_prove_le(st, xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2)), desc)))(), xan_vc_prove_le(r1, xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1)), desc))
}

/// Prove range lo <= vid <= hi
pub fn xan_vc_prove_range(st: Val, vid: Val, lo: Val, hi: Val, desc: Val) -> Val {
    xan_let_ok((r1(xan_vc_prove_le(st, xan_lin_add(xan_lin_var_c(vid, -1), xan_lin_const(lo)), concat(desc, " >= ", lo.to_string()))))(), xan_vc_prove_le(r1, xan_lin_add(xan_lin_var(vid), xan_lin_const((0 - hi))), concat(desc, " <= ", hi.to_string())))
}

/// Prove all states in a list are dead (used for proving any boolean condition!)
pub fn xan_vc_refute_all_states(sts: Val, desc: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if sts.is_none() {
        cons(true, cons(vc_acc, cert_acc))
    } else {
        let st = head(sts);
        let r = xan_prove_refutation(al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1));
        if al_eq(head(r), sym("ok")) {
            xan_vc_refute_all_states(tail(sts), desc, al_wrap((vc_acc + 1)), al_wrap((cert_acc + 1)))
        } else if al_eq(head(r), sym("kernel-err")) {
            cons(None, tail(r))
        } else {
            xan_err_cat("Verification failed: could not prove ", desc)
        }
    }
}

/// Filter out provably dead states from a list (with branch limit!)
pub fn xan_vc_prune_states(sts: Val, acc: Val) -> Val {
    if sts.is_none() {
        cons(true, reverse(acc))
    } else {
        let dr = xan_st_check_dead(head(sts));
        if al_eq(head(dr), sym("kernel-err")) {
            cons(None, tail(dr))
        } else if al_eq(head(dr), sym("dead")) {
            xan_vc_prune_states(tail(sts), acc)
        } else {
            xan_vc_prune_states(tail(sts), cons(tail(dr), acc))
        }
    }
}

/// Filter out provably dead (value, kind, state) evaluation branches using the kernel-gated refuter.
pub fn xan_vc_prune_branches(brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let br = head(brs);
        let dr = xan_st_check_dead(al_at(br, 2));
        if al_eq(head(dr), sym("kernel-err")) {
            cons(None, tail(dr))
        } else if al_eq(head(dr), sym("dead")) {
            xan_vc_prune_branches(tail(brs), acc)
        } else {
            xan_vc_prune_branches(tail(brs), cons(vec![al_at(br, 0), al_at(br, 1), tail(dr)], acc))
        }
    }
}

/// Global VC Environment accessors
/// genv = (vec smap dmap vmap fnmap tsigs cg cur-fn cur-p-ids cur-decs cur-adt-ps inline-depth sopmap tctx)
/// Return the struct declarations map from the global VC environment.
pub fn xan_ge_smap(g: Val) -> Val {
    al_at(g, 0)
}

/// Return the ADT data declarations map from the global VC environment.
pub fn xan_ge_dmap(g: Val) -> Val {
    al_at(g, 1)
}

/// Return the ADT variant-to-declaration map from the global VC environment.
pub fn xan_ge_vmap(g: Val) -> Val {
    al_at(g, 2)
}

/// Return the parsed defun declarations map from the global VC environment.
pub fn xan_ge_fnmap(g: Val) -> Val {
    al_at(g, 3)
}

/// Return the verified typed function signatures map from the global VC environment.
pub fn xan_ge_tsigs(g: Val) -> Val {
    al_at(g, 4)
}

/// Return the pure function call graph from the global VC environment.
pub fn xan_ge_cg(g: Val) -> Val {
    al_at(g, 5)
}

/// Return the currently verified function name (or nil in contract/equiv contexts to disable self-IH).
pub fn xan_ge_cur_fn(g: Val) -> Val {
    al_at(g, 6)
}

/// Return the symbolic parameter term IDs of the currently verified function.
pub fn xan_ge_cur_pids(g: Val) -> Val {
    al_at(g, 7)
}

/// Return the evaluated entry decreases-measure term IDs for the currently verified recursive function.
pub fn xan_ge_cur_decs(g: Val) -> Val {
    al_at(g, 8)
}

/// Return the (param-index . term-id) list of ADT parameters used for structural termination.
pub fn xan_ge_cur_adts(g: Val) -> Val {
    al_at(g, 9)
}

/// Return the current non-recursive callee inlining depth (capped at 4).
pub fn xan_ge_idepth(g: Val) -> Val {
    al_at(g, 10)
}

/// Return the struct operator lookup table (make-S, S-f, S-with-f) from the global VC environment.
pub fn xan_ge_sopmap(g: Val) -> Val {
    al_at(g, 11)
}

/// Return the type resolution context (vec tmap norm-amap tp-bind tp-set ep-set) from the global VC environment.
pub fn xan_ge_tctx(g: Val) -> Val {
    al_at(g, 12)
}

/// Return type parameter kinds for annotations in the current function's expressions.
pub fn xan_ge_tparams(g: Val) -> Val {
    let tc = al_vec_get_or(g, 12, None);
    if tc.is_none() {
        None
    } else {
        al_at(tc, 2)
    }
}

/// Change lexical type scope when entering a callee while preserving the verification context.
pub fn xan_ge_with_scope(g: Val, depth: Val, tp_bind: Val) -> Val {
    let otctx = al_vec_get_or(g, 12, None);
    let ntctx = if otctx.is_none() {
        None
    } else {
        vec![al_at(otctx, 0), al_at(otctx, 1), tp_bind, al_at(otctx, 3), al_at(otctx, 4)]
    };
    vec![
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        al_at(g, 6),
        al_at(g, 7),
        al_at(g, 8),
        al_at(g, 9),
        depth,
        al_at(g, 11),
        ntctx
    ]
}

/// Clone the global VC environment for inlining a callee with updated depth and callee type context.
pub fn xan_ge_with_inline(g: Val, d: Val, new_tctx: Val) -> Val {
    vec![
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        al_at(g, 6),
        al_at(g, 7),
        al_at(g, 8),
        al_at(g, 9),
        d,
        al_at(g, 11),
        new_tctx
    ]
}

/// Clone the global VC environment for verifying a lambda body with self-recursion IH disabled.
pub fn xan_ge_for_lambda(g: Val) -> Val {
    vec![
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        None,
        al_at(g, 7),
        None,
        al_at(g, 9),
        al_at(g, 10),
        al_at(g, 11),
        al_at(g, 12)
    ]
}

/// Constrain vlen(vid) = N for a fixed-arity (tuple T1 ... TN) symbolic term.
pub fn xan_st_assume_tuple_len(st: Val, vid: Val, tk: Val) -> Val {
    let n = xan_proper_list_len(tail(tk));
    let lr = xan_st_vlen(st, vid);
    xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))))
}

/// Resolve a raw type expression inside a function body (bind/mv-let/lambda) into (expanded-type . kind).
pub fn xan_vc_resolve_local_kind(raw_ty: Val, genv: Val, allow_val: Val, ctx: Val) -> Val {
    let tctx = xan_ge_tctx(genv);
    let tmap = al_at(tctx, 0);
    let norm_amap = al_at(tctx, 1);
    let tp_bind = al_at(tctx, 2);
    let tp_set = al_at(tctx, 3);
    let ep_set = al_at(tctx, 4);
    xan_let_ok((exp(
        if al_truthy(allow_val) {
            xan_resolve_ret_type_expr(raw_ty, tmap, norm_amap, tp_set, ep_set, ctx)
        } else {
            xan_resolve_type_expr(raw_ty, tmap, norm_amap, tp_set, ep_set, ctx)
        }
    ))(), (if al_truthy(xan_type_mentions_future_p(exp, xan_ge_smap(genv), xan_ge_dmap(genv), HashMap::new())) { cons(
        None,
        concat("Verification error in ", ctx, ": future / (future T) is impure concurrency and fails closed")
    ) } else { {
        let k = xan_type_kind(exp, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind);
        if k.is_none() {
            cons(None, concat("Unmodeled type in ", ctx, ": ", exp.to_string()))
        } else {
            cons(true, cons(exp, k))
        }
    } }))
}

/// Build type-param binding map from formal tparams and actual type-arg kinds
pub fn xan_bind_tparams(tps: Val, ks: Val, m: Val) -> Val {
    if (tps.is_none() || ks.is_none()) {
        m
    } else {
        xan_bind_tparams(tail(tps), tail(ks), map_put(m, head(tps), head(ks)))
    }
}

/// Unify formal type expression against actual kind to infer polymorphic type parameters (an unvalidated actual
/// binds through its validated shape; trust is tracked on values, never inside type arguments).
pub fn xan_unify_one(fty: Val, ak0: Val, tp_set: Val, bind: Val) -> Val {
    let ak = xan_strip_utd(ak0);
    if (symbolp(fty) && tp_set.contains_key(fty)) {
        if bind.contains_key(fty) {
            let prev = bind.get(fty);
            if al_truthy(xan_kind_compat_p(ak, prev)) {
                cons(true, bind)
            } else if (al_eq(prev, sym("empty-list")) && al_truthy(xan_list_kind_p(ak))) {
                cons(true, map_put(bind, fty, ak))
            } else if (al_eq(prev, sym("null")) &&
                (al_truthy(xan_list_kind_p(ak)) || al_truthy(xan_opt_kind_p(ak)) || al_eq(ak, sym("bool")))) {
                cons(true, map_put(bind, fty, ak))
            } else {
                cons(None, None)
            }
        } else {
            cons(true, map_put(bind, fty, ak))
        }
    } else if (pairp(fty) && al_truthy(xan_proper_list_p(fty)) && symbolp(head(fty))) {
        let hs = string_downcase(head(fty).to_string());
        let n = xan_proper_list_len(fty);
        if ((hs == "?") && (n == 2)) {
            if al_truthy(xan_opt_kind_p(ak)) {
                xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
            } else if al_eq(ak, sym("null")) {
                cons(true, bind)
            } else {
                xan_unify_one(head(tail(fty)), ak, tp_set, bind)
            }
        } else if ((hs == "tuple") && (n >= 2) && al_truthy(xan_tuple_kind_p(ak))) {
            xan_unify_list(tail(fty), tail(ak), tp_set, bind)
        } else if ((hs == "values") && (n >= 2) && al_truthy(xan_values_kind_p(ak))) {
            xan_unify_list(tail(fty), tail(ak), tp_set, bind)
        } else if ((hs == "list") && (n == 2) && pairp(ak) && al_eq(head(ak), sym("list"))) {
            xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        } else if (((hs == "vec") || (hs == "!vec")) && (n == 2) && pairp(ak) && al_eq(head(ak), sym("vec"))) {
            xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        } else if ((hs == "pvec") && (n == 2) && pairp(ak) && al_eq(head(ak), sym("pvec"))) {
            xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        } else if (((hs == "map") || (hs == "!map")) &&
            (n == 3) &&
            pairp(ak) &&
            al_eq(head(ak), sym("map")) &&
            pairp(tail(ak))) {
            xan_let_ok((b1(xan_unify_one(nth(1, fty), head(tail(ak)), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(tail(ak)), tp_set, b1))
        } else if ((hs == "pair") && (n == 3) && pairp(ak) && al_eq(head(ak), sym("pair")) && pairp(tail(ak))) {
            xan_let_ok((b1(xan_unify_one(nth(1, fty), head(tail(ak)), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(tail(ak)), tp_set, b1))
        } else if ((hs == "fn") &&
            ((n == 3) || (n == 4)) &&
            al_truthy(xan_proper_list_p(nth(1, fty))) &&
            pairp(ak) &&
            (al_eq(head(ak), sym("fn")) || al_eq(head(ak), sym("fn-eff")))) {
            let ak_body = (if al_eq(head(ak), sym("fn-eff")) { tail(tail(ak)) } else { tail(ak) });
            if pairp(ak_body) {
                xan_let_ok((b1(xan_unify_list(nth(1, fty), head(ak_body), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(ak_body), tp_set, b1))
            } else {
                cons(true, bind)
            }
        } else if (pairp(ak) &&
            (al_eq(head(ak), sym("struct")) || al_eq(head(ak), sym("data"))) &&
            al_eq(head(fty), head(tail(ak)))) {
            xan_unify_list(tail(fty), tail(tail(ak)), tp_set, bind)
        } else {
            cons(true, bind)
        }
    } else {
        cons(true, bind)
    }
}

/// Pointwise-unify formal field types against actual argument kinds to infer generic type parameters.
pub fn xan_unify_list(ftys: Val, aks: Val, tp_set: Val, bind: Val) -> Val {
    if (ftys.is_none() && aks.is_none()) {
        cons(true, bind)
    } else if (ftys.is_none() || aks.is_none()) {
        cons(None, None)
    } else {
        xan_let_ok((r(xan_unify_one(head(ftys), head(aks), tp_set, bind)))(), xan_unify_list(tail(ftys), tail(aks), tp_set, r))
    }
}

/// Extract the list of raw field type expressions from (field-name . field-type) specs.
pub fn xan_extract_field_types(fspecs: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        reverse(acc)
    } else {
        xan_extract_field_types(tail(fspecs), cons(tail(head(fspecs)), acc))
    }
}

/// Resolve every formal type parameter against a unification map, failing if any remains unconstrained.
pub fn xan_resolve_tp_args(tps: Val, bind: Val, acc: Val) -> Val {
    if tps.is_none() {
        cons(true, reverse(acc))
    } else if bind.contains_key(head(tps)) {
        xan_resolve_tp_args(tail(tps), bind, cons(bind.get(head(tps)), acc))
    } else {
        cons(None, None)
    }
}

/// Lookup struct op kind: returns nil or (vec 'make sname) | (vec 'get sname fidx fty) | (vec 'with sname fidx fty)
pub fn xan_lookup_struct_op(sym_2: Val, smap: Val, snames: Val) -> Val {
    if snames.is_none() {
        None
    } else {
        let sn = head(snames);
        let sstr = string_downcase(sn.to_string());
        let srec = smap.get(sn);
        let fields = al_at(srec, 1);
        if al_eq(sym_2, sym_2(concat("make-", sstr))) {
            vec![sym("make"), sn, srec]
        } else {
            let fr = xan_lookup_struct_field_op(sym_2, sstr, sn, srec, fields, 0);
            if (!fr.is_none()) {
                fr
            } else {
                xan_lookup_struct_op(sym_2, smap, tail(snames))
            }
        }
    }
}

/// Match a symbol against a struct's generated field accessor (S-f) or updater (S-with-f) names.
pub fn xan_lookup_struct_field_op(sym_2: Val, sstr: Val, sn: Val, srec: Val, fields: Val, idx: Val) -> Val {
    if fields.is_none() {
        None
    } else {
        let f = head(fields);
        let fstr = string_downcase(head(f).to_string());
        if al_eq(sym_2, sym_2(concat(sstr, "-", fstr))) {
            vec![sym("get"), sn, srec, idx, tail(f)]
        } else if al_eq(sym_2, sym_2(concat(sstr, "-with-", fstr))) {
            vec![sym("with"), sn, srec, idx, tail(f)]
        } else {
            xan_lookup_struct_field_op(sym_2, sstr, sn, srec, tail(fields), al_wrap((idx + 1)))
        }
    }
}

/// Evaluate a list of argument expressions sequentially across branches
/// Returns (cons t (list (vec arg-ids arg-kinds st))) | (cons nil err)
/// Evaluate argument expressions with optional per-argument expected kinds (bidirectional inference)
pub fn xan_vc_eval_args_typed(args: Val, exp_ks: Val, env: Val, st: Val, genv: Val) -> Val {
    xan_vc_eval_args_typed_loop(args, exp_ks, env, vec![vec![None, None, st]], genv)
}

/// Sequentially symbolically evaluate argument expressions across live branches with a 128-branch explosion cap.
pub fn xan_vc_eval_args_typed_loop(args: Vec<Val>, exp_ks: Vec<Val>, env: Val, acc_brs: Val, genv: Val) -> Val {
    if args.is_none() {
        cons(true, xan_vc_rev_arg_brs(acc_brs, None))
    } else {
        let ek = al_list_head_or(exp_ks, None);
        let next_eks = (if pairp(exp_ks) { tail(exp_ks) } else { None });
        xan_let_ok((r(xan_vc_eval_args_step_k(head(args), ek, env, acc_brs, genv, None)))(), if (xan_proper_list_len(r) > 128) {
            cons(None, "Verification failed: branch explosion limit (128) exceeded")
        } else {
            xan_vc_eval_args_typed_loop(tail(args), next_eks, env, r, genv)
        })
    }
}

/// Evaluate one argument expression with its expected kind across all currently accumulated branches.
pub fn xan_vc_eval_args_step_k(arg: Val, ek: Val, env: Val, brs: Val, genv: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        xan_let_ok((er(xan_vc_eval(arg, env, al_at(b, 2), genv, ek)))(nacc(xan_vc_append_arg_results(er, al_at(b, 0), al_at(b, 1), acc))), xan_vc_eval_args_step_k(arg, ek, env, tail(brs), genv, nacc))
    }
}

/// Derive bidirectional expected field kinds for an ADT constructor call from an outer expected data kind.
pub fn xan_vc_expected_adt_arg_ks(cname: Val, genv: Val, exp_k: Val) -> Val {
    let vrec = xan_ge_vmap(genv).get(cname);
    let dname = al_at(vrec, 0);
    let fspecs = al_at(vrec, 2);
    if (pairp(exp_k) && al_eq(head(exp_k), sym("data")) && al_eq(head(tail(exp_k)), dname)) {
        let drec = xan_ge_dmap(genv).get(dname);
        let tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(exp_k)), HashMap::new());
        let fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
        if al_truthy(head(fkr)) {
            tail(fkr)
        } else {
            None
        }
    } else {
        None
    }
}

/// Derive bidirectional expected field kinds for a make-S call from an outer expected struct kind.
pub fn xan_vc_expected_struct_arg_ks(sinfo: Val, genv: Val, exp_k: Val) -> Val {
    if al_eq(al_at(sinfo, 0), sym("make")) {
        let sn = al_at(sinfo, 1);
        let srec = al_at(sinfo, 2);
        let fspecs = al_at(srec, 1);
        if (pairp(exp_k) && al_eq(head(exp_k), sym("struct")) && al_eq(head(tail(exp_k)), sn)) {
            let tp_bind = xan_bind_tparams(al_at(srec, 0), tail(tail(exp_k)), HashMap::new());
            let fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
            if al_truthy(head(fkr)) {
                tail(fkr)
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

/// Symbolically evaluate a call's argument list without bidirectional expected kinds.
pub fn xan_vc_eval_args(args: Val, env: Val, st: Val, genv: Val) -> Val {
    xan_vc_eval_args_typed(args, None, env, st, genv)
}

/// Untyped-expectation sequential argument evaluator enforcing the 128-branch cap.
pub fn xan_vc_eval_args_loop(args: Val, env: Val, acc_brs: Val, genv: Val) -> Val {
    if args.is_none() {
        cons(true, xan_vc_rev_arg_brs(acc_brs, None))
    } else {
        xan_let_ok((r(xan_vc_eval_args_step(head(args), env, acc_brs, genv, None)))(), if (xan_proper_list_len(r) > 128) {
            cons(None, "Verification failed: branch explosion limit (128) exceeded")
        } else {
            xan_vc_eval_args_loop(tail(args), env, r, genv)
        })
    }
}

/// Reverse accumulated per-branch argument ID and kind lists back into left-to-right argument order.
pub fn xan_vc_rev_arg_brs(brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        reverse(acc)
    } else {
        let b = head(brs);
        xan_vc_rev_arg_brs(tail(brs), cons(vec![reverse(al_at(b, 0)), reverse(al_at(b, 1)), al_at(b, 2)], acc))
    }
}

/// Evaluate one argument expression without an expected kind across all current branches.
pub fn xan_vc_eval_args_step(arg: Val, env: Val, brs: Val, genv: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        xan_let_ok((er(xan_vc_eval(arg, env, al_at(b, 2), genv, None)))(nacc(xan_vc_append_arg_results(er, al_at(b, 0), al_at(b, 1), acc))), xan_vc_eval_args_step(arg, env, tail(brs), genv, nacc))
    }
}

/// Extend accumulated argument ID/kind prefixes with each branch, rejecting multi-value (values ...) args.
pub fn xan_vc_append_arg_results(res_brs: Val, prev_ids: Val, prev_ks: Val, acc: Val) -> Val {
    if res_brs.is_none() {
        cons(true, acc)
    } else {
        let rb = head(res_brs);
        if al_truthy(xan_values_kind_p(al_at(rb, 1))) {
            cons(None, "Multi-value (values ...) cannot be used in a single-value argument position")
        } else {
            xan_vc_append_arg_results(tail(res_brs), prev_ids, prev_ks, cons(vec![cons(al_at(rb, 0), prev_ids), cons(al_at(rb, 1), prev_ks), al_at(rb, 2)], acc))
        }
    }
}

/// Prove predicate pred holds on state st -> (cons t st-bumped) | (cons nil err)
pub fn xan_vc_prove_pred(pred: Val, env: Val, st: Val, genv: Val, desc: Val) -> Val {
    xan_let_ok((cr(xan_vc_eval_cond(pred, env, st, genv)))(), {
        let fsts = tail(cr);
        xan_let_ok((counts(xan_vc_refute_all_states(fsts, desc, 0, 0)))(), cons(true, xan_st_bump_vc(st, (if (head(counts) == 0) { 1 } else { head(counts) }), tail(counts))))
    })
}

/// Assume predicate pred holds on a list of states -> (cons t true-states) | (cons nil err)
pub fn xan_vc_assume_pred_list(pred: Val, env: Val, sts: Val, genv: Val, acc: Val) -> Val {
    if sts.is_none() {
        xan_vc_prune_states(reverse(acc), None)
    } else {
        xan_let_ok((cr(xan_vc_eval_cond(pred, env, head(sts), genv)))(), xan_vc_assume_pred_list(pred, env, tail(sts), genv, xan_rev_append(head(cr), acc)))
    }
}

/// Progressively assume a sequence of contract precondition predicates, pruning dead states after each.
pub fn xan_vc_assume_preds(preds: Val, env: Val, sts: Val, genv: Val) -> Val {
    if preds.is_none() {
        cons(true, sts)
    } else {
        xan_let_ok((r(xan_vc_assume_pred_list(head(preds), env, sts, genv, None)))(), xan_vc_assume_preds(tail(preds), env, r, genv))
    }
}

/// Prove every predicate in a contract clause list (requires or ensures) holds on a symbolic state.
pub fn xan_vc_prove_preds_on_st(preds: Val, env: Val, st: Val, genv: Val, ctx: Val) -> Val {
    if preds.is_none() {
        cons(true, st)
    } else {
        xan_let_ok((r(xan_vc_prove_pred(head(preds), env, st, genv, ctx)))(), xan_vc_prove_preds_on_st(tail(preds), env, r, genv, ctx))
    }
}

/// Evaluate a condition expression into (cons t (cons true-states false-states)) | (cons nil err)
pub fn xan_vc_eval_cond(expr: Val, env: Val, st: Val, genv: Val) -> Val {
    if al_eq(expr, true) {
        cons(true, cons(vec![st], None))
    } else if expr.is_none() {
        cons(true, cons(None, vec![st]))
    } else if symbolp(expr) {
        if (!env.contains_key(expr)) {
            xan_err_cat("Unbound variable in condition: ", expr.to_string())
        } else {
            let bk = env.get(expr);
            let vid = head(bk);
            let k = tail(bk);
            if (!al_truthy(xan_boolish_kind_p(k))) {
                xan_err_cat("Non-bool variable used as condition: ", expr.to_string())
            } else {
                xan_let_ok((t_pr(xan_vc_prune_states(vec![xan_st_add_tne(st, vid, xan_st_false_id())], None)))(f_pr(xan_vc_prune_states(vec![xan_st_add_teq(st, vid, xan_st_false_id())], None))), cons(true, cons(t_pr, f_pr)))
            }
        }
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        let alen = xan_proper_list_len(args);
        if env.contains_key(hd) {
            cons(
                None,
                concat("Hygiene violation: cannot call local variable '", hd.to_string(), "' in condition")
            )
        } else if al_eq(hd, sym("not")) {
            if (!(alen == 1)) {
                xan_err_cat("Arity error: 'not' expects 1 argument, got ", alen.to_string())
            } else {
                xan_let_ok((r(xan_vc_eval_cond(head(args), env, st, genv)))(), cons(true, cons(tail(r), head(r))))
            }
        } else if al_eq(hd, sym("and")) {
            xan_vc_cond_and(args, env, vec![st], None, genv)
        } else if al_eq(hd, sym("or")) {
            xan_vc_cond_or(args, env, None, vec![st], genv)
        } else if (al_eq(hd, sym("<")) ||
            al_eq(hd, sym("<=")) ||
            al_eq(hd, sym(">")) ||
            al_eq(hd, sym(">=")) ||
            al_eq(hd, sym("=")) ||
            al_eq(hd, sym("fx<")) ||
            al_eq(hd, sym("fx<=")) ||
            al_eq(hd, sym("fx>")) ||
            al_eq(hd, sym("fx>=")) ||
            al_eq(hd, sym("fx="))) {
            if (!(alen == 2)) {
                cons(
                    None,
                    concat("Arity error: '", hd.to_string(), "' expects 2 arguments, got ", alen.to_string())
                )
            } else {
                let is_fx = (
                    al_eq(hd, sym("fx<")) ||
                    (
                        al_eq(hd, sym("fx<=")) ||
                        (al_eq(hd, sym("fx>")) || (al_eq(hd, sym("fx>=")) || al_eq(hd, sym("fx="))))
                    )
                );
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_cmp_brs(hd, is_fx, ar, None, None))
            }
        } else if al_eq(hd, sym("equal")) {
            if (!(alen == 2)) {
                xan_err_cat("Arity error: 'equal' expects 2 arguments, got ", alen.to_string())
            } else {
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_equal_brs(ar, genv, None, None))
            }
        } else if al_eq(hd, sym("eq")) {
            if (!(alen == 2)) {
                xan_err_cat("Arity error: 'eq' expects 2 arguments, got ", alen.to_string())
            } else {
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_eq_brs(ar, None, None))
            }
        } else if (al_eq(hd, sym("null")) || al_eq(hd, sym("pairp"))) {
            if (!(alen == 1)) {
                cons(None, concat("Arity error: '", hd.to_string(), "' expects 1 argument, got ", alen.to_string()))
            } else {
                xan_let_ok((ar(xan_vc_eval(head(args), env, st, genv, None)))(), xan_vc_cond_list_pred(hd, ar, None, None))
            }
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            if (alen < 2) {
                cons(None, concat("Malformed ", hd.to_string(), " in condition"))
            } else {
                xan_let_ok((br(xan_vc_eval_let_binds(head(args), env, vec![cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xan_vc_cond_over_env_sts(tail(args), br, genv, None, None))
            }
        } else {
            xan_let_ok((er(xan_vc_eval(expr, env, st, genv, sym("bool"))))(), xan_vc_cond_from_bool_brs(er, None, None))
        }
    } else {
        cons(None, "Unsupported expression in boolean condition")
    }
}

/// Extract bare states from a list of (env . state) pairs.
pub fn xan_vc_ests_states(ests: Val, acc: Val) -> Val {
    if ests.is_none() {
        reverse(acc)
    } else {
        xan_vc_ests_states(tail(ests), cons(tail(head(ests)), acc))
    }
}

/// Symbolically split states across short-circuiting (and ...), narrowing non-null vars across conjuncts.
pub fn xan_vc_cond_and_ests(args: Val, tests: Val, fsts: Val, genv: Val) -> Val {
    if (args.is_none() || tests.is_none()) {
        cons(true, cons(xan_vc_ests_states(tests, None), fsts))
    } else {
        xan_let_ok((r(xan_vc_cond_map_ests(head(args), tests, genv, None, None)))(), xan_vc_cond_and_ests(tail(args), head(r), xan_append_fast(fsts, xan_vc_ests_states(tail(r), None)), genv))
    }
}

/// Symbolically split states across short-circuiting (and ...), collecting surviving true and false path sets.
pub fn xan_vc_cond_and(args: Val, env: Val, tsts: Val, fsts: Val, genv: Val) -> Val {
    xan_vc_cond_and_ests(args, xan_vc_tag_env(env, tsts, None), fsts, genv)
}

/// Symbolically split states across short-circuiting (or ...), narrowing non-null vars across falsy disjuncts.
pub fn xan_vc_cond_or_ests(args: Val, tsts: Val, fests: Val, genv: Val) -> Val {
    if (args.is_none() || fests.is_none()) {
        cons(true, cons(tsts, xan_vc_ests_states(fests, None)))
    } else {
        xan_let_ok((r(xan_vc_cond_map_ests(head(args), fests, genv, None, None)))(), xan_vc_cond_or_ests(tail(args), xan_append_fast(tsts, xan_vc_ests_states(head(r), None)), tail(r), genv))
    }
}

/// Symbolically split states across short-circuiting (or ...), collecting surviving true and false path sets.
pub fn xan_vc_cond_or(args: Val, env: Val, tsts: Val, fsts: Val, genv: Val) -> Val {
    xan_vc_cond_or_ests(args, tsts, xan_vc_tag_env(env, fsts, None), genv)
}

/// Evaluate a boolean predicate across a list of states and partition into true- and false-state lists.
pub fn xan_vc_cond_map_list(pred: Val, env: Val, sts: Val, genv: Val, tacc: Val, facc: Val) -> Val {
    if sts.is_none() {
        cons(true, cons(reverse(tacc), reverse(facc)))
    } else {
        xan_let_ok((r(xan_vc_eval_cond(pred, env, head(sts), genv)))(), xan_vc_cond_map_list(pred, env, tail(sts), genv, xan_rev_append(head(r), tacc), xan_rev_append(tail(r), facc)))
    }
}

/// Evaluate a let/let* body as a boolean condition across each bound (env . state) branch.
pub fn xan_vc_cond_over_env_sts(body: Val, ests: Val, genv: Val, tacc: Val, facc: Val) -> Val {
    if ests.is_none() {
        cons(true, cons(reverse(tacc), reverse(facc)))
    } else {
        let es = head(ests);
        let env1 = head(es);
        let st1 = tail(es);
        if tail(body).is_none() {
            xan_let_ok((r(xan_vc_eval_cond(head(body), env1, st1, genv)))(), xan_vc_cond_over_env_sts(body, tail(ests), genv, xan_rev_append(head(r), tacc), xan_rev_append(tail(r), facc)))
        } else {
            xan_let_ok((er(xan_vc_eval_progn(body, env1, st1, genv, sym("bool"))))(fr(xan_vc_cond_from_bool_brs(er, None, None))), xan_vc_cond_over_env_sts(body, tail(ests), genv, xan_rev_append(head(fr), tacc), xan_rev_append(tail(fr), facc)))
        }
    }
}

/// Split bool-valued expression branches into truthy (val != nil) and falsy (val = nil) path states.
pub fn xan_vc_cond_from_bool_brs(brs: Val, tacc: Val, facc: Val) -> Val {
    if brs.is_none() {
        xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(tp, fp)))
    } else {
        let b = head(brs);
        let vid = al_at(b, 0);
        let k = al_at(b, 1);
        let st = al_at(b, 2);
        if (!al_truthy(xan_boolish_kind_p(k))) {
            xan_err_cat("Expected bool expression in condition, got ", k.to_string())
        } else {
            xan_vc_cond_from_bool_brs(tail(brs), cons(xan_st_add_tne(st, vid, xan_st_false_id()), tacc), cons(xan_st_add_teq(st, vid, xan_st_false_id()), facc))
        }
    }
}

/// Admissible int operand kinds for a comparison (or a validated-result arithmetic op): both validated, or exactly
/// one unvalidated and non-fx (the runtime traps on any non-integer operand there, so exact integer semantics hold).
pub fn xan_int_operands_ok_p(ka: Val, kb: Val, is_fx: Val) -> Val {
    if (al_eq(ka, sym("int")) && al_eq(kb, sym("int"))) {
        true
    } else {
        if (!al_truthy(is_fx)) {
            al_or(
                (if al_eq(ka, sym("int")) { xan_utd_int_p(kb) } else { None }),
                || (if al_truthy(xan_utd_int_p(ka)) { al_eq(kb, sym("int")) } else { None })
            )
        } else {
            None
        }
    }
}

/// Result kind of a non-fx int arithmetic op, or nil when inadmissible: two unvalidated operands give an unvalidated
/// result (float + float does not trap), any validated operand gives a validated int (mixed operands trap).
pub fn xan_arith_result_kind(ka: Val, kb: Val, is_fx: Val) -> Val {
    if al_truthy(xan_int_operands_ok_p(ka, kb, is_fx)) {
        sym("int")
    } else if ((!al_truthy(is_fx)) && al_truthy(xan_utd_int_p(ka)) && al_truthy(xan_utd_int_p(kb))) {
        cons(sym("utd"), sym("int"))
    } else {
        None
    }
}

/// Split numeric comparison branches (<, <=, >, >=, =, fx*) into true/false linear constraints, proving fixnum bounds on fx*.
pub fn xan_vc_cond_cmp_brs(op: Val, is_fx: Val, brs: Val, tacc: Val, facc: Val) -> Val {
    if brs.is_none() {
        xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(tp, fp)))
    } else {
        let b = head(brs);
        let a = nth(0, al_at(b, 0));
        let v2 = nth(1, al_at(b, 0));
        let ka = nth(0, al_at(b, 1));
        let kb = nth(1, al_at(b, 1));
        let st0 = al_at(b, 2);
        if (!(al_truthy(xan_int_operands_ok_p(ka, kb, is_fx)))) {
            cons(
                None,
                concat("Numeric comparison '", op.to_string(), "' requires int operands, got ", ka.to_string(), " and ", kb.to_string())
            )
        } else {
            xan_let_ok((sr(
                if al_truthy(is_fx) {
                    xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), concat(op.to_string(), " lhs fixnum"))))(), xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), concat(op.to_string(), " rhs fixnum")))
                } else {
                    cons(true, st0)
                }
            ))(), {
                let st = sr;
                let d_ab = xan_lin_sub(xan_lin_var(a), xan_lin_var(v2));
                let d_ba = xan_lin_sub(xan_lin_var(v2), xan_lin_var(a));
                if (al_eq(op, sym("<")) || al_eq(op, sym("fx<"))) {
                    xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), tacc), cons(xan_st_add_le(st, d_ba), facc))
                } else if (al_eq(op, sym("<=")) || al_eq(op, sym("fx<="))) {
                    xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, d_ab), tacc), cons(xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))), facc))
                } else if (al_eq(op, sym(">")) || al_eq(op, sym("fx>"))) {
                    xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))), tacc), cons(xan_st_add_le(st, d_ab), facc))
                } else if (al_eq(op, sym(">=")) || al_eq(op, sym("fx>="))) {
                    xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, d_ba), tacc), cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc))
                } else {
                    xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_teq(st, a, v2), tacc), cons(
                        xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                        cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
                    ))
                }
            })
        }
    }
}

/// Coinductive check: does kind k have exact mathematical equality (no IEEE-754 floats or untyped containers)?
pub fn xan_kind_list_decidable_eq_p(ks: Val, smap: Val, dmap: Val, seen: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_truthy(xan_kind_decidable_eq_p(head(ks), smap, dmap, seen)) {
        xan_kind_list_decidable_eq_p(tail(ks), smap, dmap, seen)
    } else {
        None
    }
}

/// Coinductively check that every field of every variant of an ADT supports exact mathematical equality.
pub fn xan_data_variants_decidable_eq_p(vs: Val, tp_bind: Val, smap: Val, dmap: Val, seen: Val) -> Val {
    if vs.is_none() {
        true
    } else {
        let fkr = xan_vc_field_kinds(tail(head(vs)), smap, dmap, tp_bind, None);
        if (al_truthy(head(fkr)) && al_truthy(xan_kind_list_decidable_eq_p(tail(fkr), smap, dmap, seen))) {
            xan_data_variants_decidable_eq_p(tail(vs), tp_bind, smap, dmap, seen)
        } else {
            None
        }
    }
}

/// Coinductively decide whether a semantic kind has exact equality (forbidding IEEE-754 floats and untyped containers).
pub fn xan_kind_decidable_eq_p(k: Val, smap: Val, dmap: Val, seen: Val) -> Val {
    if (al_eq(k, sym("int")) ||
        al_eq(k, sym("bool")) ||
        al_eq(k, sym("str")) ||
        al_eq(k, sym("sym")) ||
        al_eq(k, sym("empty-list")) ||
        al_eq(k, sym("i64vec")) ||
        al_eq(k, sym("i32vec")) ||
        al_eq(k, sym("u8vec"))) {
        true
    } else if (al_eq(k, sym("float")) ||
        al_eq(k, sym("f32vec")) ||
        al_eq(k, sym("f64vec")) ||
        al_eq(k, sym("vec")) ||
        al_eq(k, sym("map")) ||
        al_eq(k, sym("list"))) {
        None
    } else if (pairp(k) && al_eq(head(k), sym("list"))) {
        xan_kind_decidable_eq_p(tail(k), smap, dmap, seen)
    } else if (pairp(k) && al_eq(head(k), sym("opt"))) {
        xan_kind_decidable_eq_p(tail(k), smap, dmap, seen)
    } else if (pairp(k) && al_eq(head(k), sym("pair"))) {
        if al_truthy(xan_kind_decidable_eq_p(head(tail(k)), smap, dmap, seen)) {
            xan_kind_decidable_eq_p(tail(tail(k)), smap, dmap, seen)
        } else {
            None
        }
    } else if (pairp(k) && (al_eq(head(k), sym("tuple")) || al_eq(head(k), sym("values")))) {
        xan_kind_list_decidable_eq_p(tail(k), smap, dmap, seen)
    } else if (pairp(k) && al_eq(head(k), sym("struct"))) {
        let key = k.to_string();
        if seen.contains_key(key) {
            true
        } else if (!smap.contains_key(head(tail(k)))) {
            None
        } else {
            let srec = smap.get(head(tail(k)));
            let tp_bind = xan_bind_tparams(al_at(srec, 0), tail(tail(k)), HashMap::new());
            let fkr = xan_vc_field_kinds(al_at(srec, 1), smap, dmap, tp_bind, None);
            if al_truthy(head(fkr)) {
                xan_kind_list_decidable_eq_p(tail(fkr), smap, dmap, map_put(seen, key, true))
            } else {
                None
            }
        }
    } else if (pairp(k) && al_eq(head(k), sym("data"))) {
        let key = k.to_string();
        if seen.contains_key(key) {
            true
        } else if (!dmap.contains_key(head(tail(k)))) {
            None
        } else {
            let drec = dmap.get(head(tail(k)));
            let tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(k)), HashMap::new());
            xan_data_variants_decidable_eq_p(al_at(drec, 1), tp_bind, smap, dmap, map_put(seen, key, true))
        }
    } else {
        None
    }
}

/// May runtime `equal` on validated values of kind k be modelled as term equality? Only for scalars: elements,
/// fields and payloads are never checked (NaN, floats, forged slots), so structural equal can be non-reflexive.
pub fn xan_kind_runtime_equal_p(k: Val) -> Val {
    (
        al_eq(k, sym("int")) ||
        (
            al_eq(k, sym("bool")) ||
            (
                al_eq(k, sym("str")) ||
                (
                    al_eq(k, sym("sym")) ||
                    (
                        al_eq(k, sym("empty-list")) ||
                        (al_eq(k, sym("i64vec")) || (al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec"))))
                    )
                )
            )
        )
    )
}

/// Split (equal a b) branches into equality and disequality states, failing closed on floats or mismatched types.
pub fn xan_vc_cond_equal_brs(brs: Val, genv: Val, tacc: Val, facc: Val) -> Val {
    if brs.is_none() {
        xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(tp, fp)))
    } else {
        let b = head(brs);
        let a = nth(0, al_at(b, 0));
        let v2 = nth(1, al_at(b, 0));
        let ka = nth(0, al_at(b, 1));
        let kb = nth(1, al_at(b, 1));
        let st = al_at(b, 2);
        if (al_truthy(xan_utd_p(ka)) || al_truthy(xan_utd_p(kb))) {
            cons(
                None,
                concat("equal is unmodeled on an unvalidated value (container element, ADT payload, generic field or bool): ", ka.to_string(), " / ", kb.to_string())
            )
        } else if ((al_eq(ka, sym("bool")) || al_eq(ka, sym("null"))) &&
            (al_eq(kb, sym("bool")) || al_eq(kb, sym("null")))) {
            xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(xan_st_add_tne(st, a, v2), facc))
        } else if (!(al_truthy(xan_kind_compat_p(ka, kb)) || al_truthy(xan_kind_compat_p(kb, ka)))) {
            cons(None, concat("equal requires matching types, got ", ka.to_string(), " and ", kb.to_string()))
        } else if (!((al_eq(ka, sym("empty-list")) && al_truthy(xan_list_kind_p(kb))) ||
            (al_eq(kb, sym("empty-list")) && al_truthy(xan_list_kind_p(ka))) ||
            (al_truthy(xan_kind_runtime_equal_p(ka)) && al_truthy(xan_kind_runtime_equal_p(kb))))) {
            cons(
                None,
                concat("equal is unmodeled on float/container/struct/ADT type: ", ka.to_string(), " / ", kb.to_string())
            )
        } else if al_eq(ka, sym("int")) {
            let d_ab = xan_lin_sub(xan_lin_var(a), xan_lin_var(v2));
            let d_ba = xan_lin_sub(xan_lin_var(v2), xan_lin_var(a));
            xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(
                xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
            ))
        } else {
            xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(xan_st_add_tne(st, a, v2), facc))
        }
    }
}

/// Split (eq a b) branches safely on proven 61-bit fixnums, booleans, and symbols, rejecting heap/BigInt eq.
pub fn xan_vc_cond_eq_brs(brs: Val, tacc: Val, facc: Val) -> Val {
    if brs.is_none() {
        xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(tp, fp)))
    } else {
        let b = head(brs);
        let a = nth(0, al_at(b, 0));
        let v2 = nth(1, al_at(b, 0));
        let ka = nth(0, al_at(b, 1));
        let kb = nth(1, al_at(b, 1));
        let st0 = al_at(b, 2);
        if (al_eq(ka, sym("int")) && al_eq(kb, sym("int"))) {
            xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), "eq lhs fixnum")))(r2(xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), "eq rhs fixnum"))), {
                let st = r2;
                let d_ab = xan_lin_sub(xan_lin_var(a), xan_lin_var(v2));
                let d_ba = xan_lin_sub(xan_lin_var(v2), xan_lin_var(a));
                xan_vc_cond_eq_brs(tail(brs), cons(xan_st_add_teq(st, a, v2), tacc), cons(
                    xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                    cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
                ))
            })
        } else if (((al_eq(ka, sym("bool")) || al_eq(ka, sym("null"))) &&
                (al_eq(kb, sym("bool")) || al_eq(kb, sym("null")))) ||
            (al_eq(ka, sym("sym")) && al_eq(kb, sym("sym")))) {
            xan_vc_cond_eq_brs(tail(brs), cons(xan_st_add_teq(st0, a, v2), tacc), cons(xan_st_add_tne(st0, a, v2), facc))
        } else {
            cons(
                None,
                concat("eq is unmodeled/unsafe on heap or mismatched types: ", ka.to_string(), ", ", kb.to_string())
            )
        }
    }
}

/// Return true if a validated kind can never hold runtime nil (so (null x) is always false).
pub fn xan_nonnull_validated_kind_p(k: Val) -> Val {
    if (al_eq(k, sym("int")) ||
        al_eq(k, sym("float")) ||
        al_eq(k, sym("str")) ||
        al_eq(k, sym("sym")) ||
        al_eq(k, sym("slice")) ||
        al_eq(k, sym("pid")) ||
        al_eq(k, sym("i64vec")) ||
        al_eq(k, sym("i32vec")) ||
        al_eq(k, sym("u8vec")) ||
        al_eq(k, sym("f32vec")) ||
        al_eq(k, sym("f64vec")) ||
        al_eq(k, sym("vec")) ||
        al_eq(k, sym("pvec")) ||
        al_eq(k, sym("map")) ||
        al_eq(k, sym("pair")) ||
        al_eq(k, sym("fn"))) {
        true
    } else if pairp(k) {
        let tag = head(k);
        (
            al_eq(tag, sym("vec")) ||
            (
                al_eq(tag, sym("pvec")) ||
                (
                    al_eq(tag, sym("map")) ||
                    (
                        al_eq(tag, sym("pair")) ||
                        (
                            al_eq(tag, sym("fn")) ||
                            (
                                al_eq(tag, sym("fn-eff")) ||
                                (al_eq(tag, sym("tuple")) || (al_eq(tag, sym("struct")) || al_eq(tag, sym("data"))))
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

/// Split (null x) and (pairp x) branches using exact list-length, nullable (? T), or bool nil constraints.
pub fn xan_vc_cond_list_pred(op: Val, brs: Val, tacc: Val, facc: Val) -> Val {
    if brs.is_none() {
        xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(tp, fp)))
    } else {
        let b = head(brs);
        let vid = al_at(b, 0);
        let k = al_at(b, 1);
        let st = al_at(b, 2);
        if (al_eq(op, sym("null")) && al_eq(k, sym("null"))) {
            xan_vc_cond_list_pred(op, tail(brs), cons(st, tacc), facc)
        } else if (al_eq(op, sym("pairp")) && al_eq(k, sym("null"))) {
            xan_vc_cond_list_pred(op, tail(brs), tacc, cons(st, facc))
        } else if (al_eq(op, sym("null")) && al_truthy(xan_boolish_kind_p(k))) {
            xan_vc_cond_list_pred(op, tail(brs), cons(xan_st_add_teq(st, vid, xan_st_false_id()), tacc), cons(xan_st_add_tne(st, vid, xan_st_false_id()), facc))
        } else if (al_eq(op, sym("null")) &&
            (al_truthy(xan_opt_kind_p(k)) ||
                (al_truthy(xan_utd_p(k)) && al_truthy(xan_opt_kind_p(tail(k)))))) {
            let bk = xan_strip_utd(k);
            let nlr = xan_st_lit(st, None, bk);
            let nid = head(nlr);
            let s1 = tail(nlr);
            xan_vc_cond_list_pred(op, tail(brs), cons(xan_st_add_teq(s1, vid, nid), tacc), cons(xan_st_add_tne(s1, vid, nid), facc))
        } else if (al_eq(op, sym("null")) && al_truthy(xan_nonnull_validated_kind_p(k))) {
            xan_vc_cond_list_pred(op, tail(brs), tacc, cons(st, facc))
        } else if al_truthy(xan_list_kind_p(k)) {
            let lr = xan_st_vlen(st, vid);
            let lid = head(lr);
            let s1 = tail(lr);
            let eq0 = xan_st_add_eq_int(s1, xan_lin_var(lid));
            let ge1 = xan_st_add_le(s1, xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)));
            if al_eq(op, sym("null")) {
                xan_vc_cond_list_pred(op, tail(brs), cons(eq0, tacc), cons(ge1, facc))
            } else {
                xan_vc_cond_list_pred(op, tail(brs), cons(ge1, tacc), cons(eq0, facc))
            }
        } else {
            cons(
                None,
                concat(op.to_string(), " requires list or nullable operand in verified contract, got ", k.to_string())
            )
        }
    }
}

/// Evaluate let / par-let / let* bindings -> (cons t (list (cons new-env st))) | (cons nil err)
pub fn xan_vc_eval_let_binds(binds: Val, outer_env: Val, ests: Val, seq_p: Val, genv: Val) -> Val {
    if binds.is_none() {
        cons(true, ests)
    } else {
        let b = head(binds);
        let lp = xan_let_lhs_parts(head(b));
        let nm = head(lp);
        let ty = tail(lp);
        let want = if al_truthy(ty) {
            xan_type_kind(ty, xan_ge_smap(genv), xan_ge_dmap(genv), xan_ge_tparams(genv))
        } else {
            None
        };
        let rhs = head(tail(b));
        xan_let_ok((_ty(
            (if (al_truthy(ty) &&
                al_truthy(xan_type_mentions_future_p(ty, xan_ge_smap(genv), xan_ge_dmap(genv), HashMap::new()))) { cons(
                None,
                concat("Verification error in let binding ", nm.to_string(), ": future / (future T) is impure concurrency and fails closed")
            ) } else { (if (al_truthy(ty) && want.is_none()) { xan_err_cat("Unsupported typed let binding: ", nm.to_string()) } else { cons(true, None) }) })
        ))(r(xan_vc_eval_one_bind(nm, rhs, want, outer_env, ests, seq_p, genv, None))), if (xan_proper_list_len(r) > 128) {
            cons(None, "Verification failed: branch explosion limit (128) exceeded in let")
        } else {
            xan_vc_eval_let_binds(tail(binds), outer_env, r, seq_p, genv)
        })
    }
}

/// Symbolically evaluate one let/let*/par-let binding RHS across active (env . state) pairs and bind its result.
pub fn xan_vc_eval_one_bind(nm: Val, rhs: Val, want: Val, outer_env: Val, ests: Val, seq_p: Val, genv: Val, acc: Val) -> Val {
    if ests.is_none() {
        cons(true, reverse(acc))
    } else {
        let es = head(ests);
        let cur_env = head(es);
        let st = tail(es);
        let eval_env = (if al_truthy(seq_p) { cur_env } else { outer_env });
        xan_let_ok((er(xan_vc_eval(rhs, eval_env, st, genv, (if al_eq(want, sym("any")) { None } else { want }))))(
            _ty(xan_vc_check_let_kinds(nm, want, er)),
            nacc(xan_vc_bind_results(nm, cur_env, er, acc))
        ), xan_vc_eval_one_bind(nm, rhs, want, outer_env, tail(ests), seq_p, genv, nacc))
    }
}

/// Check all RHS exit kinds without granting runtime validation that a let annotation does not perform.
pub fn xan_vc_check_let_kinds(nm: Val, want: Val, brs: Val) -> Val {
    if (want.is_none() || al_eq(want, sym("any")) || brs.is_none()) {
        cons(true, None)
    } else {
        let got = xan_strip_utd(al_at(head(brs), 1));
        if (al_truthy(xan_kind_compat_p(got, want)) || (pairp(got) && al_eq(head(got), want))) {
            xan_vc_check_let_kinds(nm, want, tail(brs))
        } else {
            cons(
                None,
                concat("Type mismatch in let binding ", nm.to_string(), ": expected ", want.to_string(), ", got ", got.to_string())
            )
        }
    }
}

/// Extend a lexical symbolic environment with a newly bound variable across all result branches, rejecting multi-value (values ...).
pub fn xan_vc_bind_results(nm: Val, base_env: Val, brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, acc)
    } else {
        let b = head(brs);
        if al_truthy(xan_values_kind_p(al_at(b, 1))) {
            cons(
                None,
                concat("Multi-value (values ...) cannot be bound in let/let*/par-let for '", nm.to_string(), "' (use bind/mv-let)")
            )
        } else {
            xan_vc_bind_results(nm, base_env, tail(brs), cons(cons(map_put(base_env, nm, cons(al_at(b, 0), al_at(b, 1))), al_at(b, 2)), acc))
        }
    }
}

/// Evaluate progn over a list of expressions (checking safety on all non-final exprs!)
pub fn xan_vc_eval_progn(exprs: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    if exprs.is_none() {
        cons(None, "Empty progn")
    } else if tail(exprs).is_none() {
        xan_vc_eval(head(exprs), env, st, genv, exp_k)
    } else {
        xan_let_ok((er(xan_vc_eval(head(exprs), env, st, genv, None)))(), xan_vc_eval_progn_rest(tail(exprs), env, er, genv, exp_k, None))
    }
}

/// Continue evaluating remaining progn expressions across each branch produced by an earlier side expression.
pub fn xan_vc_eval_progn_rest(exprs: Val, env: Val, brs: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((er(xan_vc_eval_progn(exprs, env, al_at(head(brs), 2), genv, exp_k)))(), xan_vc_eval_progn_rest(exprs, env, tail(brs), genv, exp_k, xan_rev_append(er, acc)))
    }
}

/// Symbolically evaluate a body expression sequence across every bound (env . state) pair.
pub fn xan_vc_eval_over_ests(body: Val, ests: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if ests.is_none() {
        cons(true, reverse(acc))
    } else {
        let es = head(ests);
        xan_let_ok((er(xan_vc_eval_progn(body, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_over_ests(body, tail(ests), genv, exp_k, xan_rev_append(er, acc)))
    }
}

/// Check constant value of an integer var-id from its term/hyps (for constant divisor/mul detection)
pub fn xan_vc_known_const(vid: Val, hyps_le: Val) -> Val {
    xan_vc_known_const_loop(vid, hyps_le, None, None)
}

/// Scan unit bounds in linear hypotheses to detect when an integer variable is pinned to an exact constant.
pub fn xan_vc_known_const_loop(vid: Val, hyps: Val, lo: Val, hi: Val) -> Val {
    if hyps.is_none() {
        if ((!lo.is_none()) && (!hi.is_none()) && (lo == hi)) {
            lo
        } else {
            None
        }
    } else {
        let l = head(hyps);
        let cs = tail(l);
        if (pairp(cs) && tail(cs).is_none() && (head(head(cs)) == vid)) {
            let s = tail(head(cs));
            let k = head(l);
            if (s == -1) {
                xan_vc_known_const_loop(vid, tail(hyps), (if (lo.is_none() || (k > lo)) { k } else { lo }), hi)
            } else if (s == 1) {
                let u = (0 - k);
                xan_vc_known_const_loop(vid, tail(hyps), lo, (if (hi.is_none() || (u < hi)) { u } else { hi }))
            } else {
                xan_vc_known_const_loop(vid, tail(hyps), lo, hi)
            }
        } else {
            xan_vc_known_const_loop(vid, tail(hyps), lo, hi)
        }
    }
}

/// Evaluate binary arithmetic op on arg branches
/// Compute exact BigInt 2^k for constant fxshl shift multiplication.
pub fn xan_pow2_loop(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xan_pow2_loop(al_wrap((k - 1)), (acc * 2))
    }
}

/// Prove every integer-typed argument in a call or constructor fits within its required runtime domain [lo, hi].
pub fn xan_vc_prove_int_args_range(aids: Val, ks: Val, lo: Val, hi: Val, st: Val, desc: Val) -> Val {
    if aids.is_none() {
        cons(true, st)
    } else {
        let aid = head(aids);
        let k = head(ks);
        if al_eq(k, sym("int")) {
            xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_prove_int_args_range(tail(aids), tail(ks), lo, hi, r, desc))
        } else {
            xan_vc_prove_int_args_range(tail(aids), tail(ks), lo, hi, st, desc)
        }
    }
}

/// Discharge the i64 range of int and (? i64) boundary args: prove it for validated actuals; assume it for unvalidated
/// int args where the boundary has a runtime guard (gs flag); reject unvalidated values at (? i64) boundaries.
pub fn xan_vc_guard_int_args(aids: Val, aks: Val, ks: Val, gs: Val, lo: Val, hi: Val, st: Val, desc: Val) -> Val {
    if aids.is_none() {
        cons(true, st)
    } else {
        let aid = head(aids);
        let ak = head(aks);
        let k = head(ks);
        let g = head(gs);
        if (al_truthy(xan_opt_kind_p(k)) && al_eq(tail(k), sym("int"))) {
            if al_eq(ak, sym("int")) {
                xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc))
            } else if al_truthy(xan_utd_p(ak)) {
                cons(None, concat("Unvalidated value cannot cross (? i64) boundary in ", desc))
            } else {
                xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc)
            }
        } else if (!(al_eq(k, sym("int")))) {
            xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc)
        } else if al_truthy(xan_utd_int_p(ak)) {
            xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, (if al_truthy(g) { xan_st_assume_range(st, aid, lo, hi) } else { st }), desc)
        } else {
            xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc))
        }
    }
}

/// Symbolically evaluate exact and fixnum arithmetic (+, -, *, /, mod, fx*, fxshl), generating overflow and div!=0 VCs.
pub fn xan_vc_eval_arith_op(op: Val, is_fx: Val, brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let ids = al_at(b, 0);
        let ks = al_at(b, 1);
        let st0 = al_at(b, 2);
        let a = nth(0, ids);
        let v2 = nth(1, ids);
        let ka = nth(0, ks);
        let kb = nth(1, ks);
        let rk = xan_arith_result_kind(ka, kb, is_fx);
        if rk.is_none() {
            cons(
                None,
                concat("Arithmetic op '", op.to_string(), "' requires int operands, got ", ka.to_string(), " and ", kb.to_string())
            )
        } else {
            xan_let_ok((st(
                if al_truthy(is_fx) {
                    xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), concat(op.to_string(), " lhs fixnum"))))(), xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), concat(op.to_string(), " rhs fixnum")))
                } else {
                    cons(true, st0)
                }
            ))(), (if al_truthy(xan_utd_p(rk)) { xan_let_ok((s1(
                if (al_eq(op, sym("/")) || al_eq(op, sym("mod"))) {
                    xan_vc_prove_nz(st, v2, concat(op.to_string(), " divisor != 0"))
                } else {
                    cons(true, st)
                }
            ))(), {
                let ar = xan_st_alloc_fresh(s1, vec![sym("var"), "__utd_arith", sym("int")]);
                xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![head(ar), rk, tail(ar)], acc))
            }) } else { (if (al_eq(op, sym("+")) || al_eq(op, sym("fx+"))) { {
                let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__add", sym("int")]);
                let rid = head(ar);
                let s1 = xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_add(xan_lin_var(a), xan_lin_var(v2))));
                xan_let_ok((sr1(
                    if al_truthy(is_fx) {
                        xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx+ result fixnum")
                    } else {
                        cons(true, s1)
                    }
                ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![rid, rk, sr1], acc)))
            } } else { (if (al_eq(op, sym("-")) || al_eq(op, sym("fx-"))) { {
                let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__sub", sym("int")]);
                let rid = head(ar);
                let s1 = xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_sub(xan_lin_var(a), xan_lin_var(v2))));
                xan_let_ok((sr1(
                    if al_truthy(is_fx) {
                        xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx- result fixnum")
                    } else {
                        cons(true, s1)
                    }
                ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![rid, rk, sr1], acc)))
            } } else { (if (al_eq(op, sym("*")) || al_eq(op, sym("fx*"))) { {
                let ca = xan_vc_known_const(a, al_at(st, 3));
                let cb = xan_vc_known_const(v2, al_at(st, 3));
                let res_pair = (if (!ca.is_none()) { {
                    let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__mulc", sym("int")]);
                    let rid = head(ar);
                    let s1 = xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(v2, ca)));
                    cons(rid, s1)
                } } else { (if (!cb.is_none()) { {
                    let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__mulc", sym("int")]);
                    let rid = head(ar);
                    let s1 = xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(a, cb)));
                    cons(rid, s1)
                } } else { {
                    let k = concat("mul:", a.to_string(), ":", v2.to_string());
                    xan_st_alloc_cached(st, k, vec![sym("mul"), a, v2])
                } }) });
                let rid = head(res_pair);
                let s1 = tail(res_pair);
                xan_let_ok((sr1(
                    if al_truthy(is_fx) {
                        xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx* result fixnum")
                    } else {
                        cons(true, s1)
                    }
                ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![rid, rk, sr1], acc)))
            } } else { (if (al_eq(op, sym("/")) ||
                al_eq(op, sym("mod")) ||
                al_eq(op, sym("fx/")) ||
                al_eq(op, sym("fxmod"))) { xan_let_ok((s1(xan_vc_prove_nz(st, v2, concat(op.to_string(), " divisor != 0"))))(), {
                let cd = xan_vc_known_const(v2, al_at(s1, 3));
                let is_div = (al_eq(op, sym("/")) || al_eq(op, sym("fx/")));
                let pair = if ((!cd.is_none()) && (!(cd == 0))) {
                    {
                        let qr = xan_st_alloc_cached(s1, concat("fdivc:", a.to_string(), ":", cd.to_string()), vec![sym("fdiv-c"), a, cd]);
                        let qid = head(qr);
                        let s2 = tail(qr);
                        if al_truthy(is_div) {
                            cons(qid, s2)
                        } else {
                            xan_st_alloc_cached(s2, concat("fmodc:", a.to_string(), ":", cd.to_string()), vec![sym("fmod-c"), a, cd])
                        }
                    }
                } else {
                    {
                        let qr = xan_st_alloc_cached(s1, concat("fdiv:", a.to_string(), ":", v2.to_string()), vec![sym("fdiv"), a, v2]);
                        let qid = head(qr);
                        let rr = xan_st_alloc_cached(tail(qr), concat("fmod:", a.to_string(), ":", v2.to_string()), vec![sym("fmod"), a, v2]);
                        let rid = head(rr);
                        let pr = xan_st_alloc_cached(tail(rr), concat("mul:", qid.to_string(), ":", v2.to_string()), vec![sym("mul"), qid, v2]);
                        cons((if al_truthy(is_div) { qid } else { rid }), tail(pr))
                    }
                };
                let rid = head(pair);
                let s2 = tail(pair);
                xan_let_ok((sr1(
                    if al_truthy(is_fx) {
                        xan_vc_prove_range(s2, rid, xan_fx_min(), xan_fx_max(), concat(op.to_string(), " result fixnum"))
                    } else {
                        cons(true, s2)
                    }
                ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![rid, rk, sr1], acc)))
            }) } else { (if al_eq(op, sym("fxshl")) { {
                let ck = xan_vc_known_const(v2, al_at(st, 3));
                if (ck.is_none() || (ck < 0) || (ck > 60)) {
                    cons(None, "fxshl requires provably constant shift count in 0..60")
                } else {
                    let mult = xan_pow2_loop(ck, 1);
                    let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__fxshl", sym("int")]);
                    let rid = head(ar);
                    let s1 = xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(a, mult)));
                    xan_let_ok((sr1(xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fxshl result fixnum")))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons(vec![rid, rk, sr1], acc)))
                }
            } } else { cons(None, concat("Unsupported arithmetic op: ", op.to_string())) }) }) }) }) }) }))
        }
    }
}

/// Evaluate typed vector operations with FULL runtime bounds, cap & domain safety VCs
/// Return the runtime maximum allocation length cap for a typed vector kind.
pub fn xan_vc_vec_cap_for(vt: Val) -> Val {
    let __xar_case_k = vt;
    if __xar_case_k == sym("i64vec") {
        xan_i64vec_cap()
    } else if __xar_case_k == sym("i32vec") {
        xan_i32vec_cap()
    } else if __xar_case_k == sym("u8vec") {
        xan_u8vec_cap()
    } else if __xar_case_k == sym("f32vec") {
        xan_f32vec_cap()
    } else if __xar_case_k == sym("f64vec") {
        xan_i64vec_cap()
    } else {
        0
    }
}

/// Prove a vector element value fits within the domain of i64-vec, i32-vec, u8-vec, or f32-vec.
pub fn xan_vc_prove_vec_elem_range(st: Val, vt: Val, val_id: Val, val_k: Val) -> Val {
    if al_eq(vt, sym("i64vec")) {
        if (!(al_eq(val_k, sym("int")))) {
            cons(None, "i64-vec element must be int")
        } else {
            xan_vc_prove_range(st, val_id, xan_i64_raw_min(), xan_i64_raw_max(), "i64-vec element i64")
        }
    } else if al_eq(vt, sym("i32vec")) {
        if (!(al_eq(val_k, sym("int")))) {
            cons(None, "i32-vec element must be int")
        } else {
            xan_vc_prove_range(st, val_id, xan_i32_min(), xan_i32_max(), "i32-vec element i32")
        }
    } else if al_eq(vt, sym("u8vec")) {
        if (!(al_eq(val_k, sym("int")))) {
            cons(None, "u8-vec element must be int")
        } else {
            xan_vc_prove_range(st, val_id, 0, 255, "u8-vec element u8")
        }
    } else if al_eq(vt, sym("f32vec")) {
        if (al_eq(val_k, sym("float")) || al_eq(val_k, sym("int"))) {
            cons(true, st)
        } else {
            cons(None, "f32-vec element must be float or int")
        }
    } else {
        cons(None, "unknown vector type")
    }
}

/// Return the symbolic element kind ('float for f32-vec, 'int for integer vectors).
pub fn xan_vc_vec_elem_kind(vt: Val) -> Val {
    if al_eq(vt, sym("f32vec")) {
        sym("float")
    } else {
        sym("int")
    }
}

/// Return true if every kind in a non-empty list is equal to the first element's kind.
pub fn xan_all_kinds_equal_loop(k0: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (k0 == head(ks)) {
        xan_all_kinds_equal_loop(k0, tail(ks))
    } else {
        None
    }
}

/// Return true if a non-empty tuple element-kind list is homogeneous.
pub fn xan_all_kinds_equal_p(ks: Val) -> Val {
    (if pairp(ks) { xan_all_kinds_equal_loop(head(ks), tail(ks)) } else { None })
}

/// Symbolically evaluate typed vector ops, tuple vec-len/vec-ref, and len/length, discharging bounds, cap, and domain VCs.
pub fn xan_vc_eval_vec_op(op: Val, brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let ids = al_at(b, 0);
        let ks = al_at(b, 1);
        let st = al_at(b, 2);
        let nargs = xan_proper_list_len(ids);
        if (al_eq(op, sym("i64-vec-len")) ||
            al_eq(op, sym("i32-vec-len")) ||
            al_eq(op, sym("u8-vec-len")) ||
            al_eq(op, sym("f32-vec-len"))) {
            let want = {
                let __xar_case_k = op;
                if __xar_case_k == sym("i64-vec-len") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-len") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-len") {
                    sym("u8vec")
                } else {
                    sym("f32vec")
                }
            };
            if (!((nargs == 1) && al_eq(nth(0, ks), want))) {
                cons(None, concat(op.to_string(), " requires 1 arg of type ", want.to_string()))
            } else {
                let lr = xan_st_vlen(st, nth(0, ids));
                xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
            }
        } else if al_eq(op, sym("vec-len")) {
            if (!(nargs == 1)) {
                cons(None, "vec-len requires 1 arg")
            } else {
                let k0 = nth(0, ks);
                let v0 = nth(0, ids);
                if al_truthy(xan_tuple_kind_p(k0)) {
                    let s1 = xan_st_assume_tuple_len(st, v0, k0);
                    let lr = xan_st_vlen(s1, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else if al_truthy(xan_vec_kind_p(k0)) {
                    let lr = xan_st_vlen(st, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else {
                    xan_err_cat("vec-len unsupported on type ", k0.to_string())
                }
            }
        } else if al_eq(op, sym("vec-ref")) {
            if (!(nargs == 2)) {
                cons(None, "vec-ref requires 2 args")
            } else {
                let k0 = nth(0, ks);
                let k1 = nth(1, ks);
                let v_id = nth(0, ids);
                let i_id = nth(1, ids);
                if (!(al_eq(k1, sym("int")))) {
                    cons(None, concat("vec-ref requires int index, got ", k1.to_string()))
                } else if al_truthy(xan_tuple_kind_p(k0)) {
                    let elem_ks = tail(k0);
                    let tn = xan_proper_list_len(elem_ks);
                    let s1 = xan_st_assume_tuple_len(st, v_id, k0);
                    let lr = xan_st_vlen(s1, v_id);
                    let lid = head(lr);
                    let s1b = tail(lr);
                    let c = xan_vc_known_const(i_id, al_at(s1b, 3));
                    if (!c.is_none()) {
                        if ((c < 0) || (c >= tn)) {
                            cons(
                                None,
                                concat("vec-ref tuple index ", c.to_string(), " out of bounds for tuple of length ", tn.to_string())
                            )
                        } else {
                            xan_let_ok((r1(xan_vc_prove_le(s1b, xan_lin_var_c(i_id, -1), "vec-ref tuple index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref tuple index < len"))), {
                                let ek = nth(c, elem_ks);
                                let vd = (al_at(r2, 1)).get(v_id);
                                if (al_eq(al_at(vd, 0), sym("app")) &&
                                    al_eq(al_at(vd, 1), sym("tuple")) &&
                                    (c < xan_proper_list_len(al_at(vd, 2)))) {
                                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![nth(c, al_at(vd, 2)), ek, r2], acc))
                                } else {
                                    let ar = xan_st_app(r2, concat("tup-ref:", c.to_string()), cons(sym("tup-ref"), c), vec![v_id], ek);
                                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(ar), xan_utd_kind(ek), tail(ar)], acc))
                                }
                            })
                        }
                    } else if (!al_truthy(xan_all_kinds_equal_p(elem_ks))) {
                        cons(None, "vec-ref on heterogeneous tuple requires a provably constant index")
                    } else {
                        xan_let_ok((r1(xan_vc_prove_le(s1b, xan_lin_var_c(i_id, -1), "vec-ref tuple index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref tuple index < len"))), {
                            let ek = head(elem_ks);
                            let ar = xan_st_app(r2, "vref:tuple", cons(sym("vref"), sym("tuple")), vec![v_id, i_id], ek);
                            xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(ar), xan_utd_kind(ek), tail(ar)], acc))
                        })
                    }
                } else if (pairp(k0) && al_eq(head(k0), sym("vec"))) {
                    let ek = tail(k0);
                    let lr = xan_st_vlen(st, v_id);
                    let lid = head(lr);
                    let s1 = tail(lr);
                    xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), "vec-ref index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref index < len"))), {
                        let ar = xan_st_app(r2, "vref:vec", cons(sym("vref"), sym("vec")), vec![v_id, i_id], ek);
                        xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(ar), xan_utd_kind(ek), tail(ar)], acc))
                    })
                } else {
                    cons(None, concat("vec-ref requires tuple or parameterized (vec T), got ", k0.to_string()))
                }
            }
        } else if al_eq(op, sym("len")) {
            if (!(nargs == 1)) {
                cons(None, "len requires 1 arg")
            } else {
                let k0 = nth(0, ks);
                let v0 = nth(0, ids);
                if al_truthy(xan_tuple_kind_p(k0)) {
                    let s1 = xan_st_assume_tuple_len(st, v0, k0);
                    let lr = xan_st_vlen(s1, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else if (al_eq(k0, sym("i64vec")) ||
                    al_eq(k0, sym("i32vec")) ||
                    al_eq(k0, sym("u8vec")) ||
                    al_eq(k0, sym("f32vec")) ||
                    al_eq(k0, sym("f64vec")) ||
                    al_eq(k0, sym("str")) ||
                    al_truthy(xan_vec_kind_p(k0)) ||
                    al_truthy(xan_list_kind_p(k0))) {
                    let lr = xan_st_vlen(st, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else {
                    xan_err_cat("len unsupported on type ", k0.to_string())
                }
            }
        } else if al_eq(op, sym("length")) {
            if (!(nargs == 1)) {
                cons(None, "length requires 1 arg")
            } else {
                let k0 = nth(0, ks);
                let v0 = nth(0, ids);
                if al_truthy(xan_tuple_kind_p(k0)) {
                    let s1 = xan_st_assume_tuple_len(st, v0, k0);
                    let lr = xan_st_vlen(s1, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else if (al_eq(k0, sym("str")) || al_truthy(xan_vec_kind_p(k0)) || al_truthy(xan_list_kind_p(k0))) {
                    let lr = xan_st_vlen(st, v0);
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(lr), sym("int"), tail(lr)], acc))
                } else {
                    cons(None, concat("length unsupported on typed vector/type ", k0.to_string(), " (use len)"))
                }
            }
        } else if (al_eq(op, sym("i64-vec-make")) ||
            al_eq(op, sym("i32-vec-make")) ||
            al_eq(op, sym("u8-vec-make")) ||
            al_eq(op, sym("f32-vec-make"))) {
            if (!(nargs == 2)) {
                xan_err_cat(op.to_string(), " requires 2 args")
            } else {
                let vt = {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("i64-vec-make") {
                        sym("i64vec")
                    } else if __xar_case_k == sym("i32-vec-make") {
                        sym("i32vec")
                    } else if __xar_case_k == sym("u8-vec-make") {
                        sym("u8vec")
                    } else {
                        sym("f32vec")
                    }
                };
                let n_id = nth(0, ids);
                let v_id = nth(1, ids);
                if (!(al_eq(nth(0, ks), sym("int")))) {
                    xan_err_cat(op.to_string(), " size must be int")
                } else {
                    xan_let_ok((r1(xan_vc_prove_range(st, n_id, 0, xan_vc_vec_cap_for(vt), concat(op.to_string(), " length cap"))))(r2(xan_vc_prove_vec_elem_range(r1, vt, v_id, nth(1, ks)))), {
                        let ar = xan_st_app(r2, concat("vmake:", vt.to_string()), cons(sym("vmake"), vt), vec![n_id, v_id], vt);
                        let vid = head(ar);
                        let lr = xan_st_vlen(tail(ar), vid);
                        let s3 = xan_st_add_eq_int(tail(lr), xan_lin_sub(xan_lin_var(head(lr)), xan_lin_var(n_id)));
                        xan_vc_eval_vec_op(op, tail(brs), cons(vec![vid, vt, s3], acc))
                    })
                }
            }
        } else if (al_eq(op, sym("i64-vec-ref")) ||
            al_eq(op, sym("i32-vec-ref")) ||
            al_eq(op, sym("u8-vec-ref")) ||
            al_eq(op, sym("f32-vec-ref"))) {
            if (!(nargs == 2)) {
                xan_err_cat(op.to_string(), " requires 2 args")
            } else {
                let vt = {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("i64-vec-ref") {
                        sym("i64vec")
                    } else if __xar_case_k == sym("i32-vec-ref") {
                        sym("i32vec")
                    } else if __xar_case_k == sym("u8-vec-ref") {
                        sym("u8vec")
                    } else {
                        sym("f32vec")
                    }
                };
                let v_id = nth(0, ids);
                let i_id = nth(1, ids);
                if (!(al_eq(nth(0, ks), vt) && al_eq(nth(1, ks), sym("int")))) {
                    xan_err_cat(op.to_string(), " type mismatch")
                } else {
                    let lr = xan_st_vlen(st, v_id);
                    let lid = head(lr);
                    let s1 = tail(lr);
                    xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), concat(op.to_string(), " index >= 0"))))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), concat(op.to_string(), " index < len")))), {
                        let ek = xan_vc_vec_elem_kind(vt);
                        let ar = xan_st_app(r2, concat("vref:", vt.to_string()), cons(sym("vref"), vt), vec![v_id, i_id], ek);
                        let rid = head(ar);
                        let s2 = tail(ar);
                        let s3 = (if al_eq(vt, sym("u8vec")) { xan_st_add_le(xan_st_add_le(s2, xan_lin_var_c(rid, -1)), xan_lin_add(xan_lin_var(rid), xan_lin_const(-255))) } else { (if al_eq(vt, sym("i32vec")) { xan_st_add_le(xan_st_add_le(s2, xan_lin_add(xan_lin_var_c(rid, -1), xan_lin_const(xan_i32_min()))), xan_lin_add(xan_lin_var(rid), xan_lin_const((0 - xan_i32_max())))) } else { (if al_eq(vt, sym("i64vec")) { xan_st_assume_range(s2, rid, xan_i64_raw_min(), xan_i64_raw_max()) } else { s2 }) }) });
                        xan_vc_eval_vec_op(op, tail(brs), cons(vec![rid, ek, s3], acc))
                    })
                }
            }
        } else if (al_eq(op, sym("i64-vec-set")) ||
            al_eq(op, sym("i32-vec-set")) ||
            al_eq(op, sym("u8-vec-set")) ||
            al_eq(op, sym("f32-vec-set"))) {
            if (!(nargs == 3)) {
                xan_err_cat(op.to_string(), " requires 3 args")
            } else {
                let vt = {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("i64-vec-set") {
                        sym("i64vec")
                    } else if __xar_case_k == sym("i32-vec-set") {
                        sym("i32vec")
                    } else if __xar_case_k == sym("u8-vec-set") {
                        sym("u8vec")
                    } else {
                        sym("f32vec")
                    }
                };
                let v_id = nth(0, ids);
                let i_id = nth(1, ids);
                let x_id = nth(2, ids);
                if (!(al_eq(nth(0, ks), vt) && al_eq(nth(1, ks), sym("int")))) {
                    xan_err_cat(op.to_string(), " type mismatch")
                } else {
                    let lr = xan_st_vlen(st, v_id);
                    let lid = head(lr);
                    let s1 = tail(lr);
                    xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), concat(op.to_string(), " index >= 0"))))(
                        r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), concat(op.to_string(), " index < len"))),
                        r3(xan_vc_prove_vec_elem_range(r2, vt, x_id, nth(2, ks)))
                    ), {
                        let ar = xan_st_app(r3, concat("vset:", vt.to_string()), cons(sym("vset"), vt), vec![v_id, i_id, x_id], vt);
                        let nid = head(ar);
                        let nlr = xan_st_vlen(tail(ar), nid);
                        let s4 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(lid)));
                        xan_vc_eval_vec_op(op, tail(brs), cons(vec![nid, vt, s4], acc))
                    })
                }
            }
        } else if (al_eq(op, sym("i32-vec-add")) ||
            al_eq(op, sym("f32-vec-add")) ||
            al_eq(op, sym("i32-vec-dot"))) {
            if (!(nargs == 2)) {
                xan_err_cat(op.to_string(), " requires 2 args")
            } else {
                let vt = (if al_eq(op, sym("f32-vec-add")) { sym("f32vec") } else { sym("i32vec") });
                let a_id = nth(0, ids);
                let b_id = nth(1, ids);
                if (!(al_eq(nth(0, ks), vt) && al_eq(nth(1, ks), vt))) {
                    xan_err_cat(op.to_string(), " type mismatch")
                } else {
                    let la = xan_st_vlen(st, a_id);
                    let lb = xan_st_vlen(tail(la), b_id);
                    xan_let_ok((er(xan_vc_prove_int_eq(tail(lb), head(la), head(lb), concat(op.to_string(), " equal lengths"))))(), if al_eq(op, sym("i32-vec-dot")) {
                        {
                            let ar = xan_st_app(er, "i32dot", sym("i32dot"), vec![a_id, b_id], sym("int"));
                            xan_vc_eval_vec_op(op, tail(brs), cons(vec![head(ar), sym("int"), tail(ar)], acc))
                        }
                    } else {
                        {
                            let ar = xan_st_app(er, concat("vadd:", vt.to_string()), cons(sym("vadd"), vt), vec![a_id, b_id], vt);
                            let nid = head(ar);
                            let nlr = xan_st_vlen(tail(ar), nid);
                            let s3 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(head(la))));
                            xan_vc_eval_vec_op(op, tail(brs), cons(vec![nid, vt, s3], acc))
                        }
                    })
                }
            }
        } else if al_eq(op, sym("f32-vec-scale")) {
            if (!(nargs == 2)) {
                cons(None, "f32-vec-scale requires 2 args")
            } else {
                let a_id = nth(0, ids);
                let k_id = nth(1, ids);
                if (!(al_eq(nth(0, ks), sym("f32vec")) && al_eq(nth(1, ks), sym("float")))) {
                    cons(None, "f32-vec-scale type mismatch (expected f32-vec and f64)")
                } else {
                    let la = xan_st_vlen(st, a_id);
                    let ar = xan_st_app(tail(la), "f32scale", sym("f32scale"), vec![a_id, k_id], sym("f32vec"));
                    let nid = head(ar);
                    let nlr = xan_st_vlen(tail(ar), nid);
                    let s3 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(head(la))));
                    xan_vc_eval_vec_op(op, tail(brs), cons(vec![nid, sym("f32vec"), s3], acc))
                }
            }
        } else if al_eq(op, sym("u8-vec-find")) {
            if (!(nargs == 3)) {
                cons(None, "u8-vec-find requires 3 args")
            } else {
                let v_id = nth(0, ids);
                let b_id = nth(1, ids);
                let s_id = nth(2, ids);
                if (!(al_eq(nth(0, ks), sym("u8vec")) &&
                    al_eq(nth(1, ks), sym("int")) &&
                    al_eq(nth(2, ks), sym("int")))) {
                    cons(None, "u8-vec-find type mismatch")
                } else {
                    let lr = xan_st_vlen(st, v_id);
                    let lid = head(lr);
                    let s1 = tail(lr);
                    xan_let_ok((r1(xan_vc_prove_range(s1, b_id, 0, 255, "u8-vec-find byte")))(
                        r2(xan_vc_prove_le(r1, xan_lin_var_c(s_id, -1), "u8-vec-find start >= 0")),
                        r3(xan_vc_prove_le(r2, xan_lin_sub(xan_lin_var(s_id), xan_lin_var(lid)), "u8-vec-find start <= len"))
                    ), {
                        let ar = xan_st_app(r3, "u8find", sym("u8find"), vec![v_id, b_id, s_id], sym("int"));
                        let rid = head(ar);
                        let s4 = xan_st_add_le(tail(ar), xan_lin_add(xan_lin_var_c(rid, -1), xan_lin_const(-1)));
                        let s5 = xan_st_add_le(s4, xan_lin_add(xan_lin_sub(xan_lin_var(rid), xan_lin_var(lid)), xan_lin_const(1)));
                        xan_vc_eval_vec_op(op, tail(brs), cons(vec![rid, sym("int"), s5], acc))
                    })
                }
            }
        } else if (al_eq(op, sym("i64-vec-sum")) || al_eq(op, sym("i32-vec-sum")) || al_eq(op, sym("u8-vec-sum"))) {
            let want = {
                let __xar_case_k = op;
                if __xar_case_k == sym("i64-vec-sum") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-sum") {
                    sym("i32vec")
                } else {
                    sym("u8vec")
                }
            };
            if (!((nargs == 1) && al_eq(nth(0, ks), want))) {
                cons(None, concat(op.to_string(), " requires 1 arg of type ", want.to_string()))
            } else {
                let vid = nth(0, ids);
                let lr = xan_st_vlen(st, vid);
                let lid = head(lr);
                let ar = xan_st_app(tail(lr), concat("vsum:", want.to_string()), cons(sym("vsum"), want), vec![vid], sym("int"));
                let rid = head(ar);
                let s0 = tail(ar);
                let s1 = (if al_eq(op, sym("u8-vec-sum")) { xan_st_add_le(xan_st_add_le(s0, xan_lin_var_c(rid, -1)), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, 255))) } else { (if al_eq(op, sym("i32-vec-sum")) { xan_st_add_le(xan_st_add_le(s0, xan_lin_add(xan_lin_var_c(lid, xan_i32_min()), xan_lin_var_c(rid, -1))), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, xan_i32_max()))) } else { xan_st_add_le(xan_st_add_le(s0, xan_lin_add(xan_lin_var_c(lid, xan_i64_raw_min()), xan_lin_var_c(rid, -1))), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, xan_i64_raw_max()))) }) });
                xan_vc_eval_vec_op(op, tail(brs), cons(vec![rid, sym("int"), s1], acc))
            }
        } else {
            xan_err_cat("Unsupported vector op: ", op.to_string())
        }
    }
}

/// Symbolically evaluate safe stdlib helpers (map-get-or, get-or, vec-get-or, pvec-get-or, list-head-or, try-parse-lisp),
/// checking argument types and fix61 defaults; element results are opaque terms of unvalidated (utd) kind.
pub fn xan_vc_eval_safe_stdlib(op: Val, brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let ids = al_at(b, 0);
        let ks = al_at(b, 1);
        let st = al_at(b, 2);
        let nargs = xan_proper_list_len(ids);
        if (al_eq(op, sym("map-get-or")) || al_eq(op, sym("get-or"))) {
            if (!(nargs == 3)) {
                xan_err_cat(op.to_string(), " requires 3 args")
            } else {
                let mk = nth(0, ks);
                let kk = nth(1, ks);
                let dk = nth(2, ks);
                if (!(pairp(mk) && al_eq(head(mk), sym("map")) && pairp(tail(mk)))) {
                    xan_err_cat(op.to_string(), " requires parameterized (map K V) container")
                } else {
                    let exp_kk = head(tail(mk));
                    let exp_vk = tail(tail(mk));
                    if (!(al_truthy(xan_kind_compat_p(kk, exp_kk)) && al_truthy(xan_kind_compat_p(dk, exp_vk)))) {
                        xan_err_cat(op.to_string(), " key/default type mismatch")
                    } else {
                        xan_let_ok((s1(
                            if al_eq(exp_vk, sym("int")) {
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), concat(op.to_string(), " default fix61"))
                            } else {
                                cons(true, st)
                            }
                        ))(), {
                            let ar = xan_st_app(s1, "map-get-or", sym("map-get-or"), ids, exp_vk);
                            let rid = head(ar);
                            xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![rid, xan_utd_kind(exp_vk), tail(ar)], acc))
                        })
                    }
                }
            }
        } else if al_eq(op, sym("vec-get-or")) {
            if (!(nargs == 3)) {
                cons(None, "vec-get-or requires 3 args")
            } else {
                let vk = nth(0, ks);
                let ik = nth(1, ks);
                let dk = nth(2, ks);
                if (!(pairp(vk) && al_eq(head(vk), sym("vec")) && al_eq(ik, sym("int")))) {
                    cons(None, "vec-get-or requires parameterized (vec T) and i64 index")
                } else {
                    let ek = tail(vk);
                    if (!(al_truthy(xan_kind_compat_p(dk, ek)))) {
                        cons(None, "vec-get-or default type mismatch")
                    } else {
                        xan_let_ok((s1(
                            if al_eq(ek, sym("int")) {
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), "vec-get-or default fix61")
                            } else {
                                cons(true, st)
                            }
                        ))(), {
                            let ar = xan_st_app(s1, "vec-get-or", sym("vec-get-or"), ids, ek);
                            let rid = head(ar);
                            xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![rid, xan_utd_kind(ek), tail(ar)], acc))
                        })
                    }
                }
            }
        } else if al_eq(op, sym("pvec-get-or")) {
            if (!(nargs == 3)) {
                cons(None, "pvec-get-or requires 3 args")
            } else {
                let pvk = nth(0, ks);
                let ik = nth(1, ks);
                let dk = nth(2, ks);
                if (!(pairp(pvk) && al_eq(head(pvk), sym("pvec")) && al_eq(ik, sym("int")))) {
                    cons(None, "pvec-get-or requires parameterized (pvec T) and i64 index")
                } else {
                    let ek = tail(pvk);
                    if (!(al_truthy(xan_kind_compat_p(dk, ek)))) {
                        cons(None, "pvec-get-or default type mismatch")
                    } else {
                        xan_let_ok((s1(
                            if al_eq(ek, sym("int")) {
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), "pvec-get-or default fix61")
                            } else {
                                cons(true, st)
                            }
                        ))(), {
                            let ar = xan_st_app(s1, "pvec-get-or", sym("pvec-get-or"), ids, ek);
                            let rid = head(ar);
                            xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![rid, xan_utd_kind(ek), tail(ar)], acc))
                        })
                    }
                }
            }
        } else if al_eq(op, sym("list-head-or")) {
            if (!(nargs == 2)) {
                cons(None, "list-head-or requires 2 args")
            } else {
                let lk = nth(0, ks);
                let dk = nth(1, ks);
                if al_eq(lk, sym("empty-list")) {
                    xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![nth(1, ids), dk, st], acc))
                } else if (pairp(lk) && al_eq(head(lk), sym("list"))) {
                    let ek = tail(lk);
                    if (!(al_truthy(xan_kind_compat_p(dk, ek)))) {
                        cons(None, "list-head-or default type mismatch")
                    } else {
                        xan_let_ok((s1(
                            if al_eq(ek, sym("int")) {
                                xan_vc_prove_range(st, nth(1, ids), xan_fx_min(), xan_fx_max(), "list-head-or default fix61")
                            } else {
                                cons(true, st)
                            }
                        ))(), {
                            let ar = xan_st_app(s1, "list-head-or", sym("list-head-or"), ids, ek);
                            let rid = head(ar);
                            xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![rid, xan_utd_kind(ek), tail(ar)], acc))
                        })
                    }
                } else {
                    cons(None, "list-head-or requires parameterized (list T) container")
                }
            }
        } else if al_eq(op, sym("try-parse-lisp")) {
            if (!((nargs == 1) && al_eq(nth(0, ks), sym("str")))) {
                cons(None, "try-parse-lisp requires 1 str argument")
            } else {
                let ar = xan_st_app(st, "try-parse-lisp", sym("try-parse-lisp"), ids, sym("vec"));
                let rid = head(ar);
                xan_vc_eval_safe_stdlib(op, tail(brs), cons(vec![rid, sym("vec"), tail(ar)], acc))
            }
        } else {
            xan_err_cat("Unsupported safe stdlib op: ", op.to_string())
        }
    }
}

/// Extract (ctor-name . field-ids) if a term ID directly denotes an ADT constructor application.
pub fn xan_vc_ctor_info_of(tid: Val, terms: Val) -> Val {
    if (!terms.contains_key(tid)) {
        None
    } else {
        let d = terms.get(tid);
        if (al_eq(al_at(d, 0), sym("app")) && pairp(al_at(d, 1)) && al_eq(head(al_at(d, 1)), sym("ctor"))) {
            cons(tail(al_at(d, 1)), al_at(d, 2))
        } else {
            None
        }
    }
}

/// Search path term-equality hypotheses to find a known ADT constructor bound to a scrutinee term.
pub fn xan_vc_find_bound_ctor_loop(sv: Val, teqs: Val, terms: Val) -> Val {
    if teqs.is_none() {
        None
    } else {
        let p = head(teqs);
        let other = (if (head(p) == sv) { tail(p) } else { (if (tail(p) == sv) { head(p) } else { None }) });
        if other.is_none() {
            xan_vc_find_bound_ctor_loop(sv, tail(teqs), terms)
        } else {
            let ci = xan_vc_ctor_info_of(other, terms);
            if (!ci.is_none()) {
                ci
            } else {
                xan_vc_find_bound_ctor_loop(sv, tail(teqs), terms)
            }
        }
    }
}

/// Return the known ADT constructor and field IDs for a scrutinee term from its descriptor or path equalities.
pub fn xan_vc_find_bound_ctor(sv: Val, st: Val) -> Val {
    let c0 = xan_vc_ctor_info_of(sv, al_at(st, 1));
    if (!c0.is_none()) {
        c0
    } else {
        xan_vc_find_bound_ctor_loop(sv, al_at(st, 4), al_at(st, 1))
    }
}

/// Is a match pattern catch-all-like (_, else, t, a binding variable, or an (or ...) with such an alternative)?
pub fn xan_pat_wild_like_p(pat: Val, vmap: Val) -> Val {
    if (al_eq(pat, sym("_")) || al_eq(pat, sym("else")) || al_eq(pat, true)) {
        true
    } else if (symbolp(pat) && (!pat.is_none())) {
        (!(vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()))
    } else if (pairp(pat) && al_eq(head(pat), sym("or"))) {
        xan_pats_any_wild_like_p(tail(pat), vmap)
    } else {
        None
    }
}

/// Does any pattern in a list look like a catch-all (see xan-pat-wild-like-p)?
pub fn xan_pats_any_wild_like_p(ps: Val, vmap: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xan_pat_wild_like_p(head(ps), vmap)) {
        true
    } else {
        xan_pats_any_wild_like_p(tail(ps), vmap)
    }
}

/// Match an arm against scrutinee (sv, sk0) -> (cons t (vec matched-env-sts fallthrough-sts)) | (cons nil err); a utd
/// scrutinee matches on its stripped kind, binders stay utd, and catch-all or t/nil arms on it fail closed.
pub fn xan_vc_match_pat(pat: Val, sv: Val, sk0: Val, env: Val, st: Val, genv: Val, from_or: Val, is_top: Val) -> Val {
    let u = xan_utd_p(sk0);
    let sk = xan_strip_utd(sk0);
    if (al_truthy(u) &&
        al_truthy(is_top) &&
        pairp(sk) &&
        (al_eq(head(sk), sym("data")) || al_eq(head(sk), sym("struct"))) &&
        al_truthy(xan_pat_wild_like_p(pat, xan_ge_vmap(genv)))) {
        cons(
            None,
            concat("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: ", sk.to_string())
        )
    } else if (al_truthy(u) && (al_eq(pat, true) || pat.is_none())) {
        cons(None, concat("Pattern t/nil on an unvalidated value is unmodeled: ", sk.to_string()))
    } else if (al_truthy(u) && (numberp(pat) || stringp(pat))) {
        cons(
            None,
            concat("Literal pattern on an unvalidated value (payload, element or generic field) is unmodeled: ", sk.to_string())
        )
    } else if al_eq(pat, sym("_")) {
        cons(true, vec![vec![cons(env, st)], None])
    } else if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        let vmap = xan_ge_vmap(genv);
        if (vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()) {
            if (!(pairp(sk) && al_eq(head(sk), sym("data")) && al_eq(head(tail(sk)), al_at(vmap.get(pat), 0)))) {
                cons(
                    None,
                    concat("ADT pattern '", pat.to_string(), "' does not match scrutinee type ", sk.to_string())
                )
            } else {
                let bc = xan_vc_find_bound_ctor(sv, st);
                if (!bc.is_none()) {
                    if al_eq(head(bc), pat) {
                        cons(true, vec![vec![cons(env, st)], None])
                    } else {
                        cons(true, vec![None, vec![st]])
                    }
                } else {
                    let cr = xan_st_app(st, concat("ctor:", pat.to_string()), cons(sym("ctor"), pat), None, sk);
                    let cid = head(cr);
                    let s1 = tail(cr);
                    let m_st = xan_st_add_teq(s1, sv, cid);
                    let f_st = xan_st_add_tne(s1, sv, cid);
                    xan_let_ok((mp(xan_vc_prune_states(vec![m_st], None)))(fp(xan_vc_prune_states(vec![f_st], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
                }
            }
        } else {
            cons(true, vec![vec![cons(map_put(env, pat, cons(sv, sk0)), st)], None])
        }
    } else if al_eq(pat, true) {
        if al_eq(sk, sym("bool")) {
            xan_let_ok((mp(xan_vc_prune_states(vec![xan_st_add_teq(st, sv, xan_st_true_id())], None)))(fp(xan_vc_prune_states(vec![xan_st_add_tne(st, sv, xan_st_true_id())], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
        } else if (al_truthy(is_top) && (!al_truthy(from_or)) && pairp(sk) && al_eq(head(sk), sym("data"))) {
            cons(true, vec![vec![cons(env, st)], None])
        } else {
            xan_err_cat("Pattern 't' is not a valid wildcard for type ", sk.to_string())
        }
    } else if pat.is_none() {
        if al_eq(sk, sym("bool")) {
            xan_let_ok((mp(xan_vc_prune_states(vec![xan_st_add_teq(st, sv, xan_st_false_id())], None)))(fp(xan_vc_prune_states(vec![xan_st_add_tne(st, sv, xan_st_false_id())], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
        } else if al_truthy(xan_list_kind_p(sk)) {
            let lr = xan_st_vlen(st, sv);
            let lid = head(lr);
            let s1 = tail(lr);
            xan_let_ok((mp(xan_vc_prune_states(vec![xan_st_add_eq_int(s1, xan_lin_var(lid))], None)))(fp(xan_vc_prune_states(vec![xan_st_add_le(s1, xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)))], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
        } else {
            xan_err_cat("Pattern 'nil' does not match type ", sk.to_string())
        }
    } else if numberp(pat) {
        if (!(al_eq(sk, sym("int")))) {
            cons(None, concat("Integer pattern ", pat.to_string(), " does not match type ", sk.to_string()))
        } else {
            let m_st = xan_st_add_eq_int(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((0 - pat))));
            let f1 = xan_st_add_le(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((1 + (0 - pat)))));
            let f2 = xan_st_add_le(st, xan_lin_add(xan_lin_var_c(sv, -1), xan_lin_const((pat + 1))));
            xan_let_ok((mp(xan_vc_prune_states(vec![m_st], None)))(fp(xan_vc_prune_states(vec![f1, f2], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
        }
    } else if stringp(pat) {
        if (!(al_eq(sk, sym("str")))) {
            xan_err_cat("String pattern does not match type ", sk.to_string())
        } else {
            let lr = xan_st_lit(st, pat, sym("str"));
            let lid = head(lr);
            let s1 = tail(lr);
            xan_let_ok((mp(xan_vc_prune_states(vec![xan_st_add_teq(s1, sv, lid)], None)))(fp(xan_vc_prune_states(vec![xan_st_add_tne(s1, sv, lid)], None))), cons(true, vec![xan_vc_tag_env(env, mp, None), fp]))
        }
    } else if (pairp(pat) && al_truthy(xan_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        if al_eq(hd, sym("or")) {
            xan_vc_match_or_alts(tail(pat), sv, sk0, env, vec![st], genv, None)
        } else if xan_ge_vmap(genv).contains_key(hd) {
            let vrec = xan_ge_vmap(genv).get(hd);
            let dname = al_at(vrec, 0);
            let fspecs = al_at(vrec, 2);
            if (!(pairp(sk) && al_eq(head(sk), sym("data")) && al_eq(head(tail(sk)), dname))) {
                cons(
                    None,
                    concat("ADT pattern '", hd.to_string(), "' does not match scrutinee type ", sk.to_string())
                )
            } else {
                let drec = xan_ge_dmap(genv).get(dname);
                let tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(sk)), HashMap::new());
                let fks_r = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
                if head(fks_r).is_none() {
                    xan_err_cat("Could not resolve ADT field types for ", hd.to_string())
                } else {
                    let fks = tail(fks_r);
                    let bc = xan_vc_find_bound_ctor(sv, st);
                    if (!bc.is_none()) {
                        if al_eq(head(bc), hd) {
                            xan_vc_match_subpats(tail(pat), tail(bc), fks, vec![cons(env, st)], None, genv)
                        } else {
                            cons(true, vec![None, vec![st]])
                        }
                    } else {
                        let ar = xan_vc_alloc_adt_fields(tail(pat), fks, st, None);
                        let fids = head(ar);
                        let s1 = tail(ar);
                        let cr = xan_st_app(s1, concat("ctor:", hd.to_string()), cons(sym("ctor"), hd), fids, sk);
                        let cid = head(cr);
                        let s2 = tail(cr);
                        let sr_sv = xan_st_sizeof(s2, sv);
                        let s3 = xan_vc_add_adt_sizeof_eq(head(sr_sv), fids, fks, tail(sr_sv));
                        let m_st = xan_st_add_teq(s3, sv, cid);
                        let f_st = xan_st_add_tne(s2, sv, cid);
                        xan_let_ok((mp(xan_vc_prune_states(vec![m_st], None)))(fp(xan_vc_prune_states(vec![f_st], None))), xan_vc_match_subpats(tail(pat), fids, fks, xan_vc_tag_env(env, mp, None), fp, genv))
                    }
                }
            }
        } else {
            xan_err_cat("Unsupported match pattern: ", hd.to_string())
        }
    } else {
        cons(None, "Unsupported match pattern")
    }
}

/// Pair a symbolic environment with every state in a list.
pub fn xan_vc_tag_env(env: Val, sts: Val, acc: Val) -> Val {
    if sts.is_none() {
        reverse(acc)
    } else {
        xan_vc_tag_env(env, tail(sts), cons(cons(env, head(sts)), acc))
    }
}

/// Resolve formal struct/ADT field type specs into concrete semantic kinds under a type-parameter binding map.
pub fn xan_vc_field_kinds(fspecs: Val, smap: Val, dmap: Val, tp_bind: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        cons(true, reverse(acc))
    } else {
        let k = xan_type_kind(tail(head(fspecs)), smap, dmap, tp_bind);
        if k.is_none() {
            cons(None, None)
        } else {
            xan_vc_field_kinds(tail(fspecs), smap, dmap, tp_bind, cons(k, acc))
        }
    }
}

/// Allocate fresh symbolic variables for unpacked ADT constructor fields. No range is assumed: payloads are never
/// checked by `match` (a forged or generic payload may be a BigInt, float or any other value).
pub fn xan_vc_alloc_adt_fields(pats: Val, fks: Val, st: Val, acc: Val) -> Val {
    if fks.is_none() {
        cons(reverse(acc), st)
    } else {
        let fk = head(fks);
        let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__adt_f", fk]);
        xan_vc_alloc_adt_fields(tail(pats), tail(fks), tail(ar), cons(head(ar), acc))
    }
}

/// Constrain sizeof(ctor) = 1 + sum(sizeof(adt_field_i)) to enable structural termination proofs.
pub fn xan_vc_add_adt_sizeof_eq(sv_sz: Val, fids: Val, fks: Val, st: Val) -> Val {
    let r = xan_vc_sum_adt_sizes(fids, fks, st, xan_lin_const(1));
    xan_st_add_eq_int(tail(r), xan_lin_sub(xan_lin_var(sv_sz), head(r)))
}

/// Sum the structural sizeof terms of all ADT-typed fields of a constructor.
pub fn xan_vc_sum_adt_sizes(fids: Val, fks: Val, st: Val, lin_acc: Val) -> Val {
    if fids.is_none() {
        cons(lin_acc, st)
    } else {
        let k = head(fks);
        if (pairp(k) && al_eq(head(k), sym("data"))) {
            let sr = xan_st_sizeof(st, head(fids));
            xan_vc_sum_adt_sizes(tail(fids), tail(fks), tail(sr), xan_lin_add(lin_acc, xan_lin_var(head(sr))))
        } else {
            xan_vc_sum_adt_sizes(tail(fids), tail(fks), st, lin_acc)
        }
    }
}

/// Match constructor sub-patterns left-to-right against unpacked field IDs, collecting matched and fallthrough states.
pub fn xan_vc_match_subpats(pats: Val, fids: Val, fks: Val, ests: Val, fsts: Val, genv: Val) -> Val {
    if (pats.is_none() || ests.is_none()) {
        cons(true, vec![ests, fsts])
    } else {
        xan_let_ok((r(xan_vc_match_subpat_one(head(pats), head(fids), head(fks), ests, genv, None, fsts)))(), xan_vc_match_subpats(tail(pats), tail(fids), tail(fks), al_at(r, 0), al_at(r, 1), genv))
    }
}

/// Match one constructor field pattern, expanding nested ADT fields into disjoint variants when refutable.
/// The field value is bound as unvalidated (utd): `match` never checks payload types.
pub fn xan_vc_match_subpat_one(pat: Val, fid: Val, fk: Val, ests: Val, genv: Val, macc: Val, facc: Val) -> Val {
    if ests.is_none() {
        cons(true, vec![reverse(macc), facc])
    } else {
        let es = head(ests);
        let env1 = head(es);
        let st1 = tail(es);
        let need_exp = (
            pairp(fk) &&
            (al_eq(head(fk), sym("data")) && (!(al_truthy(xan_pat_irrefutable_p(pat, xan_ge_vmap(genv))))))
        );
        xan_let_ok((er(
            if al_truthy(need_exp) {
                xan_vc_expand_adt_sts(fid, fk, vec![st1], genv, None)
            } else {
                cons(true, vec![st1])
            }
        ))(sr(xan_vc_match_arm_sts(pat, fid, xan_utd_kind(fk), env1, er, genv, None, None, None))), xan_vc_match_subpat_one(pat, fid, fk, tail(ests), genv, xan_rev_append(al_at(sr, 0), macc), xan_rev_append(al_at(sr, 1), facc)))
    }
}

/// Evaluate (or ...) pattern alternatives sequentially, threading unmatched states to subsequent alternatives.
pub fn xan_vc_match_or_alts(alts: Val, sv: Val, sk: Val, env: Val, rem_sts: Val, genv: Val, macc: Val) -> Val {
    if (alts.is_none() || rem_sts.is_none()) {
        cons(true, vec![reverse(macc), rem_sts])
    } else {
        xan_let_ok((r(xan_vc_match_or_step(head(alts), sv, sk, env, rem_sts, genv, None, None)))(), xan_vc_match_or_alts(tail(alts), sv, sk, env, al_at(r, 1), genv, xan_rev_append(al_at(r, 0), macc)))
    }
}

/// Match one (or ...) alternative pattern across all remaining unmatched states.
pub fn xan_vc_match_or_step(pat: Val, sv: Val, sk: Val, env: Val, sts: Val, genv: Val, macc: Val, facc: Val) -> Val {
    if sts.is_none() {
        cons(true, vec![reverse(macc), reverse(facc)])
    } else {
        xan_let_ok((r(xan_vc_match_pat(pat, sv, sk, env, head(sts), genv, true, None)))(), xan_vc_match_or_step(pat, sv, sk, env, tail(sts), genv, xan_rev_append(al_at(r, 0), macc), xan_rev_append(al_at(r, 1), facc)))
    }
}

/// Expand a data-typed value sv into disjoint variant states so nested ADT matches close cleanly!
pub fn xan_vc_expand_adt_variants(vlist: Val, sv: Val, sk: Val, tp_bind: Val, st: Val, genv: Val, acc: Val) -> Val {
    if vlist.is_none() {
        xan_vc_prune_states(reverse(acc), None)
    } else {
        let v = head(vlist);
        let vn = head(v);
        let fspecs = tail(v);
        let fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
        if head(fkr).is_none() {
            xan_err_cat("Could not resolve ADT variant field types for ", vn.to_string())
        } else {
            let fks = tail(fkr);
            let ar = xan_vc_alloc_adt_fields(fspecs, fks, st, None);
            let fids = head(ar);
            let s1 = tail(ar);
            let cr = xan_st_app(s1, concat("ctor:", vn.to_string()), cons(sym("ctor"), vn), fids, sk);
            let cid = head(cr);
            let s2 = tail(cr);
            let sr_sv = xan_st_sizeof(s2, sv);
            let s3 = xan_vc_add_adt_sizeof_eq(head(sr_sv), fids, fks, tail(sr_sv));
            let s4 = xan_st_add_teq(s3, sv, cid);
            xan_vc_expand_adt_variants(tail(vlist), sv, sk, tp_bind, st, genv, cons(s4, acc))
        }
    }
}

/// Expand every unexpanded ADT scrutinee state into disjoint variant cases before matching.
pub fn xan_vc_expand_adt_sts(sv: Val, sk: Val, sts: Val, genv: Val, acc: Val) -> Val {
    if sts.is_none() {
        cons(true, reverse(acc))
    } else {
        let st = head(sts);
        if (pairp(sk) &&
            al_eq(head(sk), sym("data")) &&
            xan_ge_dmap(genv).contains_key(head(tail(sk))) &&
            (xan_vc_find_bound_ctor(sv, st)).is_none()) {
            let drec = xan_ge_dmap(genv).get(head(tail(sk)));
            let tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(sk)), HashMap::new());
            xan_let_ok((er(xan_vc_expand_adt_variants(al_at(drec, 1), sv, sk, tp_bind, st, genv, None)))(), xan_vc_expand_adt_sts(sv, sk, tail(sts), genv, xan_rev_append(er, acc)))
        } else {
            xan_vc_expand_adt_sts(sv, sk, tail(sts), genv, cons(st, acc))
        }
    }
}

/// Check if pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
pub fn xan_pat_is_ctor_refut_p(p: Val, vmap: Val, smap: Val) -> Val {
    if (symbolp(p) && (!p.is_none()) && vmap.contains_key(p) && (al_at(vmap.get(p), 2)).is_none()) {
        true
    } else if (pairp(p) && al_eq(head(p), sym("or"))) {
        xan_pats_any_ctor_refut_p(tail(p), vmap, smap)
    } else if (pairp(p) && symbolp(head(p)) && (vmap.contains_key(head(p)) || smap.contains_key(head(p)))) {
        true
    } else {
        None
    }
}

/// True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
pub fn xan_pats_any_ctor_refut_p(ps: Val, vmap: Val, smap: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xan_pat_is_ctor_refut_p(head(ps), vmap, smap)) {
        true
    } else {
        xan_pats_any_ctor_refut_p(tail(ps), vmap, smap)
    }
}

/// Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives.
pub fn xan_prescan_nested_pat(pat: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (pairp(pat) &&
        symbolp(head(pat)) &&
        (vmap.contains_key(head(pat)) || smap.contains_key(head(pat)))) {
        xan_prescan_ctor_args(head(pat).to_string(), tail(pat), 0, vmap, smap, marks)
    } else {
        cons(true, marks)
    }
}

/// Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially.
pub fn xan_prescan_ctor_arg(k: Val, a: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (pairp(a) && al_eq(head(a), sym("or"))) {
        xan_prescan_arg_or(k, tail(a), vmap, smap, marks)
    } else if (marks.contains_key(k) && al_truthy(xan_pat_wild_like_p(a, vmap))) {
        cons(
            None,
            "Nested catch-all sub-pattern on an unvalidated ADT/struct payload is unmodeled; match every constructor explicitly"
        )
    } else {
        xan_let_ok((m1(xan_prescan_nested_pat(a, vmap, smap, marks)))(), cons(
            true,
            (if al_truthy(xan_pat_is_ctor_refut_p(a, vmap, smap)) { map_put(m1, k, true) } else { m1 })
        ))
    }
}

/// Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative.
pub fn xan_prescan_arg_or(k: Val, alts: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (!pairp(alts)) {
        cons(true, marks)
    } else {
        xan_let_ok((m1(xan_prescan_ctor_arg(k, head(alts), vmap, smap, marks)))(), xan_prescan_arg_or(k, tail(alts), vmap, smap, m1))
    }
}

/// Walk constructor sub-patterns `args` from left to right, rejecting marked catch-alls and updating `marks`.
pub fn xan_prescan_ctor_args(cname: Val, args: Val, idx: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (!pairp(args)) {
        cons(true, marks)
    } else {
        let k = concat(cname, concat(":", idx.to_string()));
        xan_let_ok((m1(xan_prescan_ctor_arg(k, head(args), vmap, smap, marks)))(), xan_prescan_ctor_args(cname, tail(args), al_wrap((idx + 1)), vmap, smap, m1))
    }
}

/// Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives.
pub fn xan_prescan_top_pat(pat: Val, sk: Val, utd_adt_p: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (pairp(pat) && al_eq(head(pat), sym("or"))) {
        xan_prescan_top_or(tail(pat), sk, utd_adt_p, vmap, smap, marks)
    } else if (al_truthy(utd_adt_p) && al_truthy(xan_pat_wild_like_p(pat, vmap))) {
        cons(
            None,
            concat("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: ", sk.to_string())
        )
    } else if ((marks.len() > 0) && al_truthy(xan_pat_wild_like_p(pat, vmap))) {
        cons(
            None,
            "Catch-all match arm after a nested ADT/struct payload pattern is unmodeled (forged payload fallthrough); match every constructor explicitly"
        )
    } else {
        xan_prescan_nested_pat(pat, vmap, smap, marks)
    }
}

/// Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed.
pub fn xan_prescan_top_or(alts: Val, sk: Val, utd_adt_p: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if (!pairp(alts)) {
        cons(true, marks)
    } else {
        xan_let_ok((m1(xan_prescan_top_pat(head(alts), sk, utd_adt_p, vmap, smap, marks)))(), xan_prescan_top_or(tail(alts), sk, utd_adt_p, vmap, smap, m1))
    }
}

/// Pre-scan ALL clauses of a match before state-reduction short-circuiting so V-05 rejects:
/// (1) any catch-all arm on an unvalidated ADT/struct scrutinee (even trailing after exhaustive constructors), and
/// (2) any catch-all arm (outer, nested, or later inside an `(or ...)`) following a refutable nested ADT/struct pattern.
pub fn xan_vc_prescan_match_utd(cls: Val, sk: Val, utd_adt_p: Val, vmap: Val, smap: Val, marks: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            cons(None, "Malformed match clause")
        } else {
            xan_let_ok((marks2(xan_prescan_top_pat(al_at(sr, 1), sk, utd_adt_p, vmap, smap, marks)))(), xan_vc_prescan_match_utd(tail(cls), sk, utd_adt_p, vmap, smap, marks2))
        }
    }
}

/// Match arm dispatcher across all clauses (pre-scans all arms for V-05 soundness, then expands ADT scrutinee!)
pub fn xan_vc_eval_match_clauses(cls: Val, sv: Val, sk: Val, env: Val, sts: Val, cov_adts: Val, genv: Val, exp_k: Val, acc_brs: Val) -> Val {
    let bk = xan_strip_utd(sk);
    let utd_adt_p = if al_truthy(xan_utd_p(sk)) {
        (pairp(bk) && (al_eq(head(bk), sym("data")) || al_eq(head(bk), sym("struct"))))
    } else {
        None
    };
    xan_let_ok((_chk(xan_vc_prescan_match_utd(cls, bk, utd_adt_p, xan_ge_vmap(genv), xan_ge_smap(genv), HashMap::new())))(), xan_let_ok((er(
        if (pairp(bk) && al_eq(head(bk), sym("data"))) {
            xan_vc_expand_adt_sts(sv, bk, sts, genv, None)
        } else {
            cons(true, sts)
        }
    ))(), xan_vc_eval_match_clauses_loop(cls, sv, sk, env, er, cov_adts, genv, exp_k, acc_brs)))
}

/// Retype a matched-ADT branch returning a known constructor `vn` from `(data D s1..sn)` to `exp-k = (data D t1..tn)`
/// when `vn`'s instantiated field kinds are identical under both parameter lists (e.g. `(Err e)` / `(None)` short-circuit).
pub fn xan_vc_retype_ctor_brs(brs: Val, exp_k: Val, genv: Val, acc: Val) -> Val {
    if brs.is_none() {
        reverse(acc)
    } else {
        let b = head(brs);
        let rid = al_at(b, 0);
        let rk = al_at(b, 1);
        let st = al_at(b, 2);
        let bk = xan_strip_utd(rk);
        let ek = xan_strip_utd(exp_k);
        let b2 = if (pairp(bk) &&
                al_eq(head(bk), sym("data")) &&
                pairp(ek) &&
                al_eq(head(ek), sym("data")) &&
                al_eq(head(tail(bk)), head(tail(ek))) &&
                (!(bk == ek))) {
            {
                let ci = xan_vc_find_bound_ctor(rid, st);
                if ci.is_none() {
                    b
                } else {
                    let vn = head(ci);
                    let drec = xan_ge_dmap(genv).get(head(tail(bk)));
                    let vrec = (if drec.is_none() { None } else { assoc(vn, al_at(drec, 1)) });
                    if vrec.is_none() {
                        b
                    } else {
                        let fspecs = tail(vrec);
                        let tp_b = xan_bind_tparams(al_at(drec, 0), tail(tail(bk)), HashMap::new());
                        let tp_e = xan_bind_tparams(al_at(drec, 0), tail(tail(ek)), HashMap::new());
                        let fkb = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_b, None);
                        let fke = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_e, None);
                        if (al_truthy(head(fkb)) && al_truthy(head(fke)) && (tail(fkb) == tail(fke))) {
                            vec![rid, (if al_truthy(xan_utd_p(rk)) { xan_utd_kind(ek) } else { ek }), st]
                        } else {
                            b
                        }
                    }
                }
            }
        } else {
            b
        };
        xan_vc_retype_ctor_brs(tail(brs), exp_k, genv, cons(b2, acc))
    }
}

/// Walk match clauses, evaluating :when guards and bodies on matched states and failing on reachable fallthrough.
pub fn xan_vc_eval_match_clauses_loop(cls: Val, sv: Val, sk: Val, env: Val, sts: Val, cov_adts: Val, genv: Val, exp_k: Val, acc_brs: Val) -> Val {
    if sts.is_none() {
        cons(true, reverse(acc_brs))
    } else if cls.is_none() {
        cons(None, "Match error: reachable non-exhaustive fallthrough in verified function")
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            cons(None, "Malformed match clause")
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body = al_at(sr, 4);
            xan_let_ok((mr(xan_vc_match_arm_sts(pat, sv, sk, env, sts, genv, true, None, None)))(), {
                let m_ests = al_at(mr, 0);
                let f_sts = al_at(mr, 1);
                xan_let_ok((gr(
                    if al_truthy(hasg) {
                        xan_vc_eval_guard_ests(guard, m_ests, genv, None, None)
                    } else {
                        cons(true, cons(m_ests, None))
                    }
                ))(), {
                    let run_ests = head(gr);
                    let gfail_sts = tail(gr);
                    xan_let_ok((br0(xan_vc_eval_over_ests(body, run_ests, genv, exp_k, None)))(), {
                        let br = (if exp_k.is_none() { br0 } else { xan_vc_retype_ctor_brs(br0, exp_k, genv, None) });
                        let next_sts = xan_append_fast(f_sts, gfail_sts);
                        let cv = (if al_truthy(hasg) { None } else { xan_pat_top_ctor_covered(pat, xan_ge_vmap(genv)) });
                        let ncov = (if cv.is_none() { cov_adts } else { map_put(cov_adts, cv, true) });
                        xan_vc_eval_match_clauses_loop(tail(cls), sv, sk, env, next_sts, ncov, genv, exp_k, xan_rev_append(br, acc_brs))
                    })
                })
            })
        }
    }
}

/// Match a single clause's top-level pattern against every currently surviving fallthrough state.
pub fn xan_vc_match_arm_sts(pat: Val, sv: Val, sk: Val, env: Val, sts: Val, genv: Val, is_top: Val, macc: Val, facc: Val) -> Val {
    if sts.is_none() {
        cons(true, vec![reverse(macc), reverse(facc)])
    } else {
        xan_let_ok((r(xan_vc_match_pat(pat, sv, sk, env, head(sts), genv, None, is_top)))(), xan_vc_match_arm_sts(pat, sv, sk, env, tail(sts), genv, is_top, xan_rev_append(al_at(r, 0), macc), xan_rev_append(al_at(r, 1), facc)))
    }
}

/// Split pattern-matched (env . state) pairs across a :when guard into guard-true and guard-false paths.
pub fn xan_vc_eval_guard_ests(guard: Val, ests: Val, genv: Val, tacc: Val, facc: Val) -> Val {
    if ests.is_none() {
        cons(true, cons(reverse(tacc), reverse(facc)))
    } else {
        let es = head(ests);
        let env1 = head(es);
        let st1 = tail(es);
        xan_let_ok((r(xan_vc_eval_cond(guard, env1, st1, genv)))(), xan_vc_eval_guard_ests(guard, tail(ests), genv, xan_rev_append(xan_vc_tag_env(env1, head(r), None), tacc), xan_rev_append(tail(r), facc)))
    }
}

/// Termination & Decreases Measure Verification on Self-Recursive Calls
pub fn xan_vc_eval_measure_expr(mexpr: Val, env: Val, st: Val, genv: Val) -> Val {
    xan_let_ok((er(xan_vc_eval(mexpr, env, st, genv, None)))(), if (!(xan_proper_list_len(er) == 1)) {
        cons(None, "decreases measure must be deterministic (single branch)")
    } else {
        {
            let b = head(er);
            let id = al_at(b, 0);
            let k = al_at(b, 1);
            let s1 = al_at(b, 2);
            if al_eq(k, sym("int")) {
                cons(true, cons(id, s1))
            } else if (al_eq(k, sym("i64vec")) ||
                al_eq(k, sym("i32vec")) ||
                al_eq(k, sym("u8vec")) ||
                al_eq(k, sym("f32vec")) ||
                al_truthy(xan_list_kind_p(k))) {
                let lr = xan_st_vlen(s1, id);
                cons(true, cons(head(lr), tail(lr)))
            } else if (pairp(k) && al_eq(head(k), sym("data"))) {
                let sr = xan_st_sizeof(s1, id);
                cons(true, cons(head(sr), tail(sr)))
            } else {
                cons(None, concat("Unsupported decreases measure type: ", k.to_string()))
            }
        }
    })
}

/// Evaluate all expressions in a (decreases ...) tuple into non-negative integer measure term IDs.
pub fn xan_vc_eval_measures(decs: Val, env: Val, st: Val, genv: Val, acc: Val) -> Val {
    if decs.is_none() {
        cons(true, cons(reverse(acc), st))
    } else {
        xan_let_ok((r(xan_vc_eval_measure_expr(head(decs), env, st, genv)))(), xan_vc_eval_measures(tail(decs), env, tail(r), genv, cons(head(r), acc)))
    }
}

/// Build lexicographic strict decrease negated states:
/// Must prove: all cur_j >= 0, all arg_j >= 0, AND (arg_0 < cur_0 \/ (arg_0 = cur_0 /\ arg_1 < cur_1) \/ ...)
pub fn xan_vc_prove_all_nonneg(ids: Val, st: Val, desc: Val) -> Val {
    if ids.is_none() {
        cons(true, st)
    } else {
        xan_let_ok((r(xan_vc_prove_le(st, xan_lin_var_c(head(ids), -1), concat(desc, " >= 0"))))(), xan_vc_prove_all_nonneg(tail(ids), r, desc))
    }
}

/// V-06: the compiled `decreases` check traps unless every int measure is >= 0 on entry, so prove that under the
/// requires for recursive and non-recursive functions alike (list/vector lengths and ADT sizes are never negative).
pub fn xan_vc_prove_entry_measures(decs: Val, env: Val, st: Val, genv: Val, nm: Val) -> Val {
    if decs.is_none() {
        cons(true, st)
    } else {
        xan_let_ok((er(xan_vc_eval(head(decs), env, st, genv, None)))(), if (!(xan_proper_list_len(er) == 1)) {
            cons(None, "decreases measure must be deterministic (single branch)")
        } else {
            {
                let b = head(er);
                let id = al_at(b, 0);
                let k = al_at(b, 1);
                let s1 = al_at(b, 2);
                if al_eq(k, sym("int")) {
                    xan_let_ok((s2(xan_vc_prove_le(s1, xan_lin_var_c(id, -1), concat("decreases measure >= 0 on entry to ", nm.to_string()))))(), xan_vc_prove_entry_measures(tail(decs), env, s2, genv, nm))
                } else {
                    xan_vc_prove_entry_measures(tail(decs), env, s1, genv, nm)
                }
            }
        })
    }
}

/// Preserve updated VC and certificate counters from a sub-proof without leaking temporary path hypotheses.
pub fn xan_st_with_counts(st: Val, n_vc: Val, n_cert: Val) -> Val {
    vec![
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        al_at(st, 5),
        n_vc,
        n_cert
    ]
}

/// Lex decrease check: cur-ids and arg-ids (non-empty same length).
/// To prove (a0 < c0 \/ (a0 = c0 /\ rest)):
/// Refute (a0 > c0) AND refute (a0 = c0 /\ ~rest), NEVER leaking temporary a0 = c0 into returned state!
pub fn xan_vc_prove_lex_dec(cur_ids: Val, arg_ids: Val, st: Val) -> Val {
    if cur_ids.is_none() {
        cons(None, "Verification failed: decreases measure did not strictly decrease")
    } else {
        let c0 = head(cur_ids);
        let a0 = head(arg_ids);
        xan_let_ok((st1(xan_vc_prove_le(st, xan_lin_sub(xan_lin_var(a0), xan_lin_var(c0)), "decreases measure <= previous")))(), {
            let st_eq = xan_st_add_eq_int(st1, xan_lin_sub(xan_lin_var(a0), xan_lin_var(c0)));
            if tail(cur_ids).is_none() {
                let dr = xan_st_check_dead(st_eq);
                if al_eq(head(dr), sym("dead")) {
                    cons(true, xan_st_bump_vc(st1, 1, 1))
                } else if al_eq(head(dr), sym("kernel-err")) {
                    cons(None, tail(dr))
                } else {
                    cons(None, "Verification failed: decreases measure not strictly smaller")
                }
            } else {
                xan_let_ok((r2(xan_vc_prove_lex_dec(tail(cur_ids), tail(arg_ids), st_eq)))(), cons(true, xan_st_with_counts(st1, al_at(r2, 6), al_at(r2, 7))))
            }
        })
    }
}

/// Collect entry and recursive-call sizeof term IDs for all ADT parameters in fixed parameter order.
pub fn xan_vc_collect_adt_sizes(adt_ps: Val, arg_ids: Val, st: Val, c_acc: Val, a_acc: Val) -> Val {
    if adt_ps.is_none() {
        vec![reverse(c_acc), reverse(a_acc), st]
    } else {
        let p = head(adt_ps);
        let pidx = head(p);
        let pvid = tail(p);
        let avid = nth(pidx, arg_ids);
        let sr1 = xan_st_sizeof(st, pvid);
        let sr2 = xan_st_sizeof(tail(sr1), avid);
        xan_vc_collect_adt_sizes(tail(adt_ps), arg_ids, tail(sr2), cons(head(sr1), c_acc), cons(head(sr2), a_acc))
    }
}

/// Structural ADT termination: FIXED global lexicographic order over (sizeof(adt_0), ..., sizeof(adt_{k-1})).
/// Every sizeof(t) >= 1 >= 0, so lex order over Nat^k is strictly well-founded across all call sites!
pub fn xan_vc_prove_adt_dec(adt_ps: Val, arg_ids: Val, st: Val) -> Val {
    if adt_ps.is_none() {
        cons(None, "Verification failed: recursive call requires (decreases ...) or ADT structural param")
    } else {
        let sv = xan_vc_collect_adt_sizes(adt_ps, arg_ids, st, None, None);
        let cids = al_at(sv, 0);
        let aids = al_at(sv, 1);
        let st1 = al_at(sv, 2);
        xan_vc_prove_lex_dec(cids, aids, st1)
    }
}

/// Return true if any type expression in a list mentions a symbol from tps.
pub fn xan_type_list_has_tparam_p(xs: Val, tps: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xan_type_has_tparam_p(head(xs), tps)) {
        true
    } else {
        xan_type_list_has_tparam_p(tail(xs), tps)
    }
}

/// Return true if a type expression mentions any function type parameter from tps (recursively).
pub fn xan_type_has_tparam_p(ty: Val, tps: Val) -> Val {
    if tps.is_none() {
        None
    } else if symbolp(ty) {
        (!(member(ty, tps)).is_none())
    } else if (pairp(ty) && al_truthy(xan_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let s = string_downcase(head(ty).to_string());
        if (al_eq(hd, sym("__xan_nom")) || (s == "struct")) {
            None
        } else if ((s == "fn") &&
            ((xan_proper_list_len(ty) == 3) || (xan_proper_list_len(ty) == 4)) &&
            al_truthy(xan_proper_list_p(head(tail(ty))))) {
            al_or(
                xan_type_list_has_tparam_p(head(tail(ty)), tps),
                || xan_type_has_tparam_p(nth(2, ty), tps)
            )
        } else {
            xan_type_list_has_tparam_p(tail(ty), tps)
        }
    } else {
        None
    }
}

/// Apply per-slot utd wrapping to a polymorphic (values ...) return kind for slots mentioning tps.
pub fn xan_mark_poly_ret_list(raw_tys: Val, inst_ks: Val, tps: Val, acc: Val) -> Val {
    if (raw_tys.is_none() || inst_ks.is_none()) {
        reverse(acc)
    } else {
        xan_mark_poly_ret_list(tail(raw_tys), tail(inst_ks), tps, cons(xan_mark_poly_ret_kind(head(raw_tys), head(inst_ks), tps), acc))
    }
}

/// Return true if any semantic kind in a list contains an abstract (tparam . sym) kind.
pub fn xan_kind_list_has_tparam_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(xan_kind_has_tparam_p(head(ks))) {
        true
    } else {
        xan_kind_list_has_tparam_p(tail(ks))
    }
}

/// Return true if a semantic kind contains an abstract (tparam . sym) kind.
pub fn xan_kind_has_tparam_p(k: Val) -> Val {
    if (!pairp(k)) {
        None
    } else if al_eq(head(k), sym("tparam")) {
        true
    } else if (al_eq(head(k), sym("utd")) ||
        al_eq(head(k), sym("list")) ||
        al_eq(head(k), sym("vec")) ||
        al_eq(head(k), sym("pvec")) ||
        al_eq(head(k), sym("opt"))) {
        xan_kind_has_tparam_p(tail(k))
    } else if (al_eq(head(k), sym("tuple")) || al_eq(head(k), sym("values"))) {
        xan_kind_list_has_tparam_p(tail(k))
    } else if (al_eq(head(k), sym("map")) || al_eq(head(k), sym("pair"))) {
        al_or(xan_kind_has_tparam_p(head(tail(k))), || xan_kind_has_tparam_p(tail(tail(k))))
    } else if al_eq(head(k), sym("fn")) {
        al_or(xan_kind_list_has_tparam_p(head(tail(k))), || xan_kind_has_tparam_p(tail(tail(k))))
    } else if al_eq(head(k), sym("fn-eff")) {
        al_or(
            xan_kind_list_has_tparam_p(head(tail(tail(k)))),
            || xan_kind_has_tparam_p(tail(tail(tail(k))))
        )
    } else if (al_eq(head(k), sym("struct")) || al_eq(head(k), sym("data"))) {
        xan_kind_list_has_tparam_p(tail(tail(k)))
    } else {
        None
    }
}

/// Mark instantiated return kinds (and individual (values ...) slots) mentioning unguarded type parameters as utd (C6).
pub fn xan_mark_poly_ret_kind(raw_rt: Val, inst_k: Val, tps: Val) -> Val {
    if tps.is_none() {
        inst_k
    } else if (al_truthy(xan_values_kind_p(inst_k)) &&
        pairp(raw_rt) &&
        symbolp(head(raw_rt)) &&
        (string_downcase(head(raw_rt).to_string()) == "values")) {
        cons(sym("values"), xan_mark_poly_ret_list(tail(raw_rt), tail(inst_k), tps, None))
    } else if (al_truthy(xan_type_has_tparam_p(raw_rt, tps)) && (!al_truthy(xan_kind_has_tparam_p(inst_k)))) {
        xan_utd_kind(inst_k)
    } else {
        inst_k
    }
}

/// Bind callee params to argument ids/kinds: a guarded scalar/non-bool/non-opt/non-tuple param (gs flag) binds an
/// unvalidated argument with the formal kind; polymorphic, bool, (? T), and tuple params keep their actual kind.
pub fn xan_vc_bind_call_env(pnames: Val, aids: Val, aks: Val, pks: Val, gs: Val, env: Val) -> Val {
    if pnames.is_none() {
        env
    } else {
        let ak = head(aks);
        let pk = head(pks);
        let bk = if (al_truthy(xan_utd_p(ak)) &&
                al_truthy(head(gs)) &&
                (!pk.is_none()) &&
                (!al_truthy(xan_bool_or_opt_bool_p(pk))) &&
                (!al_truthy(xan_opt_kind_p(pk))) &&
                (!al_truthy(xan_tuple_kind_p(pk)))) {
            pk
        } else {
            ak
        };
        xan_vc_bind_call_env(tail(pnames), tail(aids), tail(aks), tail(pks), tail(gs), map_put(env, head(pnames), cons(head(aids), bk)))
    }
}

/// Per-parameter runtime-guard flags of a signature: any parameter mentioning a function type parameter is unguarded.
pub fn xan_sig_param_guards(sig: Val) -> Val {
    let tps = al_at(sig, 8);
    let ptys = al_at(sig, 9);
    if tps.is_none() {
        xan_repeat_kind(xan_proper_list_len(al_at(sig, 0)), true, None)
    } else {
        xan_list_map((|pt| {
            (!(al_truthy(xan_type_has_tparam_p(pt, tps))))
        }), ptys)
    }
}

/// Does a signature's return type mention any function type parameter (unguarded polymorphic return, C6)?
pub fn xan_sig_ret_bare_tparam_p(sig: Val) -> Val {
    xan_type_has_tparam_p(al_at(sig, 10), al_at(sig, 8))
}

/// Apply an inlined callee's runtime return guard to its result branches: an unvalidated result of a guarded concrete
/// non-values/non-bool/non-opt/non-tuple kind is validated by the return guard; unguarded, values, bool, (? T), and tuple results stay utd.
pub fn xan_vc_guard_ret_brs(brs: Val, ret_k: Val, guarded: Val, acc: Val) -> Val {
    if brs.is_none() {
        reverse(acc)
    } else {
        let b = head(brs);
        let k = al_at(b, 1);
        let eff_ret = xan_unwrap_single_val(ret_k);
        if (al_truthy(guarded) &&
            (!al_truthy(xan_values_kind_p(ret_k))) &&
            al_truthy(xan_utd_p(k)) &&
            (!al_truthy(xan_bool_or_opt_bool_p(eff_ret))) &&
            (!al_truthy(xan_opt_kind_p(eff_ret))) &&
            (!al_truthy(xan_tuple_kind_p(eff_ret))) &&
            al_truthy(xan_kind_compat_p(tail(k), eff_ret))) {
            xan_vc_guard_ret_brs(tail(brs), ret_k, guarded, cons(
                vec![
                    al_at(b, 0),
                    eff_ret,
                    if al_eq(eff_ret, sym("int")) {
                        xan_st_assume_range(al_at(b, 2), al_at(b, 0), xan_fx_min(), xan_fx_max())
                    } else {
                        al_at(b, 2)
                    }
                ],
                acc
            ))
        } else {
            xan_vc_guard_ret_brs(tail(brs), ret_k, guarded, cons(b, acc))
        }
    }
}

/// Verify call argument count and kind compatibility against a function or constructor signature; the callee's
/// or constructor's runtime guard re-validates an unvalidated (utd) argument's top-level shape.
pub fn xan_vc_check_arg_kinds(aks: Val, pkinds: Val, fn_nm: Val) -> Val {
    if (aks.is_none() && pkinds.is_none()) {
        cons(true, None)
    } else if (aks.is_none() || pkinds.is_none()) {
        xan_err_cat("Arity mismatch in call to ", fn_nm.to_string())
    } else if (!(al_truthy(xan_kind_guard_compat_p(head(aks), head(pkinds), true)))) {
        cons(
            None,
            concat("Type mismatch in call to ", fn_nm.to_string(), ": expected ", head(pkinds).to_string(), ", got ", head(aks).to_string())
        )
    } else {
        xan_vc_check_arg_kinds(tail(aks), tail(pkinds), fn_nm)
    }
}

/// Constant vector literals #(...) / (__xa_vec_lit ...) have kind 'vec and exact length n.
/// Elements can be heterogeneous quoted datums, so do NOT assert element types.
pub fn xan_vc_eval_vec_lit(st: Val, n: Val) -> Val {
    let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__vec_lit", sym("vec")]);
    let vid = head(ar);
    let lr = xan_st_vlen(tail(ar), vid);
    let s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))));
    cons(true, vec![vec![vid, sym("vec"), s2]])
}

/// Evaluate one quoted datum inside a vector literal against an expected tuple slot kind.
pub fn xan_vc_eval_vec_lit_datum(el: Val, ek: Val, st: Val) -> Val {
    if numberp(el) {
        let cr = xan_st_int_const(st, el);
        let id = head(cr);
        let s1 = tail(cr);
        if (!(al_truthy(xan_kind_compat_p(sym("int"), ek)))) {
            cons(None, concat("Tuple literal element type mismatch: expected ", ek.to_string(), ", got int"))
        } else {
            xan_let_ok((s2(
                if (al_eq(ek, sym("int")) || (al_truthy(xan_opt_kind_p(ek)) && al_eq(tail(ek), sym("int")))) {
                    xan_vc_prove_range(s1, id, xan_fx_min(), xan_fx_max(), "tuple literal i64 element fix61")
                } else {
                    cons(true, s1)
                }
            ))(), cons(true, cons(id, s2)))
        }
    } else if stringp(el) {
        if (!(al_truthy(xan_kind_compat_p(sym("str"), ek)))) {
            cons(None, concat("Tuple literal element type mismatch: expected ", ek.to_string(), ", got str"))
        } else {
            let ar = xan_st_lit(st, el, sym("str"));
            let lr = xan_st_vlen(tail(ar), head(ar));
            let s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - el.len()))));
            cons(true, cons(head(ar), s2))
        }
    } else if al_eq(el, true) {
        if (!(al_truthy(xan_kind_compat_p(sym("bool"), ek)))) {
            cons(None, concat("Tuple literal element type mismatch: expected ", ek.to_string(), ", got bool"))
        } else {
            cons(true, cons(xan_st_true_id(), st))
        }
    } else if el.is_none() {
        if al_truthy(xan_list_kind_p(ek)) {
            let ar = xan_st_lit(st, None, ek);
            let lr = xan_st_vlen(tail(ar), head(ar));
            let s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)));
            cons(true, cons(head(ar), s2))
        } else if al_truthy(xan_opt_kind_p(ek)) {
            let ar = xan_st_lit(st, None, ek);
            cons(true, cons(head(ar), tail(ar)))
        } else if al_eq(ek, sym("bool")) {
            cons(true, cons(xan_st_false_id(), st))
        } else {
            cons(None, concat("Tuple literal element type mismatch: expected ", ek.to_string(), ", got nil"))
        }
    } else if symbolp(el) {
        if (!(al_truthy(xan_kind_compat_p(sym("sym"), ek)))) {
            cons(None, concat("Tuple literal element type mismatch: expected ", ek.to_string(), ", got sym"))
        } else {
            let ar = xan_st_lit(st, el, sym("sym"));
            cons(true, cons(head(ar), tail(ar)))
        }
    } else if vecp(el) {
        xan_let_ok((brs(xan_vc_eval_vec_lit_typed(st, xan_vec_to_list(el), ek)))(), {
            let b = head(brs);
            if (!(al_truthy(xan_kind_compat_p(al_at(b, 1), ek)))) {
                cons(
                    None,
                    concat("Tuple literal nested vector mismatch: expected ", ek.to_string(), ", got ", (al_at(b, 1)).to_string())
                )
            } else {
                cons(true, cons(al_at(b, 0), al_at(b, 2)))
            }
        })
    } else {
        cons(None, "Unsupported datum in tuple vector literal")
    }
}

/// Check all quoted elements of a vector literal against expected tuple element kinds.
pub fn xan_vc_eval_tuple_lit_elems(els: Val, eks: Val, st: Val, acc: Val) -> Val {
    if (els.is_none() && eks.is_none()) {
        cons(true, cons(reverse(acc), st))
    } else if (els.is_none() || eks.is_none()) {
        cons(None, "Tuple literal arity mismatch")
    } else {
        xan_let_ok((r(xan_vc_eval_vec_lit_datum(head(els), head(eks), st)))(), xan_vc_eval_tuple_lit_elems(tail(els), tail(eks), tail(r), cons(head(r), acc)))
    }
}

/// Evaluate a vector literal against an optional expected tuple kind, verifying arity and per-slot types.
pub fn xan_vc_eval_vec_lit_typed(st: Val, els: Val, exp_k: Val) -> Val {
    let tup_k = (if al_truthy(xan_tuple_kind_p(exp_k)) { exp_k } else { (if (al_truthy(xan_opt_kind_p(exp_k)) && al_truthy(xan_tuple_kind_p(tail(exp_k)))) { tail(exp_k) } else { None }) });
    if tup_k.is_none() {
        xan_vc_eval_vec_lit(st, xan_proper_list_len(els))
    } else {
        let eks = tail(tup_k);
        let m = xan_proper_list_len(eks);
        let n = xan_proper_list_len(els);
        if (!(n == m)) {
            cons(
                None,
                concat("Tuple literal arity mismatch: expected ", m.to_string(), ", got ", n.to_string())
            )
        } else {
            xan_let_ok((er(xan_vc_eval_tuple_lit_elems(els, eks, st, None)))(), {
                let ids = head(er);
                let s1 = tail(er);
                let ar = xan_st_app(s1, "tuple", sym("tuple"), ids, tup_k);
                let tid = head(ar);
                let s2 = xan_st_assume_tuple_len(tail(ar), tid, tup_k);
                cons(true, vec![vec![tid, tup_k, s2]])
            })
        }
    }
}

/// Verify every element kind in a (vec ...) construction fits an expected homogeneous element kind and fix61 bounds.
pub fn xan_vc_check_vec_homog_elems(aids: Val, aks: Val, ek: Val, st: Val) -> Val {
    if aids.is_none() {
        cons(true, st)
    } else {
        let aid = head(aids);
        let ak = head(aks);
        if (!(al_truthy(xan_kind_guard_compat_p(ak, ek, true)))) {
            cons(None, concat("vec element type mismatch: expected ", ek.to_string(), ", got ", ak.to_string()))
        } else {
            xan_let_ok((s1(
                if (al_eq(ek, sym("int")) && al_eq(ak, sym("int"))) {
                    xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), "vec i64 element fix61")
                } else {
                    cons(true, st)
                }
            ))(), xan_vc_check_vec_homog_elems(tail(aids), tail(aks), ek, s1))
        }
    }
}

/// Check whether any kind in a list is unvalidated (utd) or invalid for an inferred tuple slot.
pub fn xan_vc_infer_tuple_kinds(aks: Val, has_utd: Val, acc: Val) -> Val {
    if aks.is_none() {
        cons(true, cons(reverse(acc), has_utd))
    } else {
        let ak = head(aks);
        if (al_truthy(xan_kind_has_any_p(ak)) || al_truthy(xan_values_kind_p(ak))) {
            cons(None, "vec element has unmodeled/multi-value kind")
        } else {
            xan_vc_infer_tuple_kinds(tail(aks), (if al_truthy(has_utd) { has_utd } else { xan_utd_p(ak) }), cons(xan_strip_utd(ak), acc))
        }
    }
}

/// Prove fix61 bounds on every validated int slot of a constructed tuple.
pub fn xan_vc_prove_tuple_slot_ranges(aids: Val, aks: Val, eks: Val, st: Val) -> Val {
    if aids.is_none() {
        cons(true, st)
    } else {
        let aid = head(aids);
        let ak = head(aks);
        let ek = head(eks);
        xan_let_ok((s1(
            if (al_eq(ak, sym("int")) &&
                    (al_eq(ek, sym("int")) || (al_truthy(xan_opt_kind_p(ek)) && al_eq(tail(ek), sym("int"))))) {
                xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), "tuple i64 element fix61")
            } else {
                cons(true, st)
            }
        ))(), xan_vc_prove_tuple_slot_ranges(tail(aids), tail(aks), tail(eks), s1))
    }
}

/// Return true if any semantic kind in a list is unvalidated (utd).
pub fn xan_any_utd_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(xan_utd_p(head(ks))) {
        true
    } else {
        xan_any_utd_p(tail(ks))
    }
}

/// Build symbolic tuple or vector terms across all branches of a (vec e1 ... eN) call.
pub fn xan_vc_eval_vec_ctor_brs(brs: Val, mode: Val, target_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let aids = al_at(b, 0);
        let aks = al_at(b, 1);
        let st = al_at(b, 2);
        let n = xan_proper_list_len(aids);
        if al_eq(mode, sym("tuple")) {
            let eks = tail(target_k);
            xan_let_ok((_tc(xan_vc_check_arg_kinds(aks, eks, sym("tuple"))))(s1(xan_vc_prove_tuple_slot_ranges(aids, aks, eks, st))), {
                let ar = xan_st_app(s1, "tuple", sym("tuple"), aids, target_k);
                let tid = head(ar);
                let s2 = xan_st_assume_tuple_len(tail(ar), tid, target_k);
                let rk = (if al_truthy(xan_any_utd_p(aks)) { xan_utd_kind(target_k) } else { target_k });
                xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons(vec![tid, rk, s2], acc))
            })
        } else if al_eq(mode, sym("pvec-typed")) {
            let ek = tail(target_k);
            xan_let_ok((s1(xan_vc_check_vec_homog_elems(aids, aks, ek, st)))(), {
                let ar = xan_st_app(s1, "vec", sym("vec"), aids, target_k);
                let vid = head(ar);
                let lr = xan_st_vlen(tail(ar), vid);
                let s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))));
                xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons(vec![vid, target_k, s2], acc))
            })
        } else if al_eq(mode, sym("raw-vec")) {
            let ar = xan_st_alloc_fresh(st, vec![sym("var"), "__vec", sym("vec")]);
            let vid = head(ar);
            let lr = xan_st_vlen(tail(ar), vid);
            let s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))));
            xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons(vec![vid, sym("vec"), s2], acc))
        } else {
            xan_let_ok((ir(xan_vc_infer_tuple_kinds(aks, None, None)))(), {
                let eks = head(ir);
                let has_utd = tail(ir);
                let tup_k = cons(sym("tuple"), eks);
                xan_let_ok((s1(xan_vc_prove_tuple_slot_ranges(aids, aks, eks, st)))(), {
                    let ar = xan_st_app(s1, "tuple", sym("tuple"), aids, tup_k);
                    let tid = head(ar);
                    let s2 = xan_st_assume_tuple_len(tail(ar), tid, tup_k);
                    let rk = (if al_truthy(has_utd) { xan_utd_kind(tup_k) } else { tup_k });
                    xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons(vec![tid, rk, s2], acc))
                })
            })
        }
    }
}

/// Symbolically evaluate (vec e1 ... eN), validating tuple arity/slots when expected or inferring a tuple/vec kind.
pub fn xan_vc_eval_vec_ctor(args: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    let alen = xan_proper_list_len(args);
    let inner_ek = (if al_truthy(xan_opt_kind_p(exp_k)) { tail(exp_k) } else { exp_k });
    if al_truthy(xan_tuple_kind_p(inner_ek)) {
        let m = xan_proper_list_len(tail(inner_ek));
        if (!(alen == m)) {
            cons(
                None,
                concat("Tuple arity mismatch: expected ", m.to_string(), " elements, got ", alen.to_string())
            )
        } else {
            xan_let_ok((ar(xan_vc_eval_args_typed(args, tail(inner_ek), env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("tuple"), inner_ek, None))
        }
    } else if (pairp(inner_ek) && al_eq(head(inner_ek), sym("vec"))) {
        xan_let_ok((ar(xan_vc_eval_args_typed(args, xan_repeat_kind(alen, tail(inner_ek), None), env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("pvec-typed"), inner_ek, None))
    } else if (al_eq(inner_ek, sym("vec")) || (alen == 0)) {
        xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("raw-vec"), sym("vec"), None))
    } else {
        xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("infer"), None, None))
    }
}

/// Narrow a nullable (? T) variable binding to its non-null unwrapped term in every (env . state) pair.
pub fn xan_vc_narrow_var_in_ests(sym_2: Val, ests: Val, acc: Val) -> Val {
    if ests.is_none() {
        reverse(acc)
    } else {
        let es = head(ests);
        let env1 = head(es);
        let st1 = tail(es);
        if (!env1.contains_key(sym_2)) {
            xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(es, acc))
        } else {
            let bk = env1.get(sym_2);
            let vid = head(bk);
            let k = tail(bk);
            if (!(al_truthy(xan_opt_kind_p(k)) ||
                (al_truthy(xan_utd_p(k)) && al_truthy(xan_opt_kind_p(tail(k)))))) {
                xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(es, acc))
            } else {
                let was_utd = xan_utd_p(k);
                let inner = tail(xan_strip_utd(k));
                let ar = xan_st_app(st1, "opt-unwrap", sym("opt-unwrap"), vec![vid], inner);
                let uid = head(ar);
                let s2 = tail(ar);
                let nk = (if (al_truthy(was_utd) || al_eq(inner, sym("bool"))) { xan_utd_kind(inner) } else { inner });
                let s3 = (if ((!al_truthy(was_utd)) && al_eq(inner, sym("int"))) { xan_st_assume_range(s2, uid, xan_fx_min(), xan_fx_max()) } else { (if ((!al_truthy(was_utd)) && al_truthy(xan_tuple_kind_p(inner))) { xan_st_assume_tuple_len(s2, uid, inner) } else { s2 }) });
                xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(cons(map_put(env1, sym_2, cons(uid, nk)), s3), acc))
            }
        }
    }
}

/// Fold non-null narrowing over conjuncts of (and c1 c2 ...).
pub fn xan_vc_narrow_nonnull_and(cs: Val, ests: Val) -> Val {
    if cs.is_none() {
        ests
    } else {
        xan_vc_narrow_nonnull_and(tail(cs), xan_vc_narrow_nonnull_ests(head(cs), true, ests))
    }
}

/// Fold non-null narrowing over falsy disjuncts of (or c1 c2 ...).
pub fn xan_vc_narrow_nonnull_or_false(cs: Val, ests: Val) -> Val {
    if cs.is_none() {
        ests
    } else {
        xan_vc_narrow_nonnull_or_false(tail(cs), xan_vc_narrow_nonnull_ests(head(cs), None, ests))
    }
}

/// Narrow nullable (? T) variables in (env . state) pairs when a condition proves (not (null sym)).
pub fn xan_vc_narrow_nonnull_ests(cond_e: Val, polarity: Val, ests: Val) -> Val {
    if (ests.is_none() ||
        (!pairp(cond_e)) ||
        (!al_truthy(xan_proper_list_p(cond_e))) ||
        (!symbolp(head(cond_e)))) {
        ests
    } else {
        let hd = head(cond_e);
        let args = tail(cond_e);
        let n = xan_proper_list_len(args);
        let env0 = head(head(ests));
        if (al_eq(hd, sym("not")) && (n == 1) && (!env0.contains_key(sym("not")))) {
            xan_vc_narrow_nonnull_ests(head(args), (!al_truthy(polarity)), ests)
        } else if (al_eq(hd, sym("and")) && al_truthy(polarity) && (!env0.contains_key(sym("and")))) {
            xan_vc_narrow_nonnull_and(args, ests)
        } else if (al_eq(hd, sym("or")) && (!al_truthy(polarity)) && (!env0.contains_key(sym("or")))) {
            xan_vc_narrow_nonnull_or_false(args, ests)
        } else if (al_eq(hd, sym("null")) &&
            (n == 1) &&
            (!al_truthy(polarity)) &&
            symbolp(head(args)) &&
            (!env0.contains_key(sym("null")))) {
            xan_vc_narrow_var_in_ests(head(args), ests, None)
        } else {
            ests
        }
    }
}

/// Return true if any kind in a list is a multi-value (values ...) kind (nested values are forbidden).
pub fn xan_vc_has_values_kind_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(xan_values_kind_p(head(ks))) {
        true
    } else {
        xan_vc_has_values_kind_p(tail(ks))
    }
}

/// Ensure every branch produced by a 1-arg (values e) wrapper is a single value (never forwarding multi-value (values ...)).
pub fn xan_vc_check_single_value_brs(brs: Val) -> Val {
    if brs.is_none() {
        cons(true, None)
    } else if al_truthy(xan_values_kind_p(al_at(head(brs), 1))) {
        cons(None, "Nested multi-value (values ...) cannot be wrapped inside 1-arg (values ...)")
    } else {
        xan_vc_check_single_value_brs(tail(brs))
    }
}

/// Pack evaluated multi-arg (values e1 ... eN) branches into symbolic (app 'values aids (values k1 ... kN)) terms.
pub fn xan_vc_eval_values_brs(brs: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let aids = al_at(b, 0);
        let aks = al_at(b, 1);
        let st = al_at(b, 2);
        if al_truthy(xan_vc_has_values_kind_p(aks)) {
            cons(None, "Nested (values ...) is not allowed inside (values ...)")
        } else {
            let vk = cons(sym("values"), aks);
            let ar = xan_st_app(st, "values", sym("values"), aids, vk);
            xan_vc_eval_values_brs(tail(brs), cons(vec![head(ar), vk, tail(ar)], acc))
        }
    }
}

/// Resolve typed bind/mv-let binder specs into expected kinds (nil for bare binders), rejecting unique '!' and future.
pub fn xan_vc_resolve_bind_specs(pspecs: Val, genv: Val, ctx: Val, acc: Val) -> Val {
    if pspecs.is_none() {
        cons(true, reverse(acc))
    } else {
        let sp = head(pspecs);
        if (!(al_truthy(al_at(sp, 1)))) {
            xan_vc_resolve_bind_specs(tail(pspecs), genv, ctx, cons(None, acc))
        } else {
            xan_let_ok((rk(xan_vc_resolve_local_kind(al_at(sp, 2), genv, None, concat(ctx, " binder '", (al_at(sp, 0)).to_string(), "'"))))(), if al_truthy(xan_type_is_unique_p(head(rk))) {
                cons(
                    None,
                    concat("Unique '!' type is forbidden in ", ctx, " binder '", (al_at(sp, 0)).to_string(), "'")
                )
            } else {
                xan_vc_resolve_bind_specs(tail(pspecs), genv, ctx, cons(tail(rk), acc))
            })
        }
    }
}

/// Return true if every entry in a binder-kind list carries an explicit resolved kind.
pub fn xan_vc_all_nonnull_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if head(xs).is_none() {
        None
    } else {
        xan_vc_all_nonnull_p(tail(xs))
    }
}

/// Project opaque multi-value return slots into deterministic (val-slot i) symbolic terms, preserving utd/bool/opt-bool.
pub fn xan_vc_project_val_slots(vid: Val, slot_ks: Val, idx: Val, st: Val, ids_acc: Val, ks_acc: Val) -> Val {
    if slot_ks.is_none() {
        vec![reverse(ids_acc), reverse(ks_acc), st]
    } else {
        let sk = head(slot_ks);
        let base_sk = xan_strip_utd(sk);
        let bk = (if al_truthy(xan_utd_p(sk)) { sk } else { (if al_truthy(xan_bool_or_opt_bool_p(sk)) { xan_utd_kind(sk) } else { sk }) });
        let ar = xan_st_app(st, concat("val-slot:", idx.to_string()), cons(sym("val-slot"), idx), vec![vid], base_sk);
        let sid = head(ar);
        let s1 = tail(ar);
        let s2 = (if al_eq(bk, sym("int")) { xan_st_assume_range(s1, sid, xan_fx_min(), xan_fx_max()) } else { (if al_truthy(xan_tuple_kind_p(bk)) { xan_st_assume_tuple_len(s1, sid, bk) } else { s1 }) });
        xan_vc_project_val_slots(vid, tail(slot_ks), al_wrap((idx + 1)), s2, cons(sid, ids_acc), cons(bk, ks_acc))
    }
}

/// Bind extracted multi-value slot terms into env while checking explicit binder type annotations and fix61 bounds.
pub fn xan_vc_bind_one_slot_list(names: Val, bks: Val, slot_ids: Val, slot_ks: Val, env: Val, st: Val, ctx: Val) -> Val {
    if (names.is_none() && slot_ids.is_none()) {
        cons(true, cons(env, st))
    } else if (names.is_none() || slot_ids.is_none()) {
        cons(None, concat("Arity mismatch in ", ctx))
    } else {
        let nm = head(names);
        let bk = head(bks);
        let sid = head(slot_ids);
        let sk = head(slot_ks);
        if bk.is_none() {
            xan_vc_bind_one_slot_list(tail(names), tail(bks), tail(slot_ids), tail(slot_ks), map_put(env, nm, cons(sid, sk)), st, ctx)
        } else if (!(al_truthy(xan_kind_guard_compat_p(sk, bk, true)))) {
            cons(
                None,
                concat("Type mismatch in ", ctx, " for binder '", nm.to_string(), "': expected ", bk.to_string(), ", got ", sk.to_string())
            )
        } else {
            xan_let_ok((s1(
                if (al_eq(sk, sym("int")) &&
                        (al_eq(bk, sym("int")) || (al_truthy(xan_opt_kind_p(bk)) && al_eq(tail(bk), sym("int"))))) {
                    xan_vc_prove_range(st, sid, xan_fx_min(), xan_fx_max(), concat(ctx, " i64 binder fix61"))
                } else {
                    cons(true, st)
                }
            ))(), {
                let bound_k = (if al_truthy(xan_utd_p(sk)) { sk } else { (if al_truthy(xan_opt_kind_p(bk)) { bk } else { (if al_eq(bk, sym("bool")) { (if al_eq(sk, sym("null")) { sym("bool") } else { sk }) } else { sk }) }) });
                xan_vc_bind_one_slot_list(tail(names), tail(bks), tail(slot_ids), tail(slot_ks), map_put(env, nm, cons(sid, bound_k)), s1, ctx)
            })
        }
    }
}

/// Convert direct (values ...) producer arg branches into bound (env . state) pairs for bind/mv-let.
pub fn xan_vc_bind_from_arg_brs(names: Val, bks: Val, abrs: Val, env: Val, ctx: Val, acc: Val) -> Val {
    if abrs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(abrs);
        xan_let_ok((es(xan_vc_bind_one_slot_list(names, bks, al_at(b, 0), al_at(b, 1), env, al_at(b, 2), ctx)))(), xan_vc_bind_from_arg_brs(names, bks, tail(abrs), env, ctx, cons(es, acc)))
    }
}

/// Convert general producer evaluation branches into bound (env . state) pairs for bind/mv-let.
pub fn xan_vc_bind_from_prod_brs(names: Val, bks: Val, pbrs: Val, env: Val, ctx: Val, acc: Val) -> Val {
    if pbrs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(pbrs);
        let pid = al_at(b, 0);
        let pk = al_at(b, 1);
        let st = al_at(b, 2);
        let pd = (al_at(st, 1)).get(pid);
        let pv = (if (al_eq(al_at(pd, 0), sym("app")) &&
            al_eq(al_at(pd, 1), sym("values")) &&
            al_truthy(xan_values_kind_p(pk))) { vec![al_at(pd, 2), tail(pk), st] } else { (if al_truthy(xan_values_kind_p(pk)) { xan_vc_project_val_slots(pid, tail(pk), 0, st, None, None) } else { vec![vec![pid], vec![pk], st] }) });
        xan_let_ok((es(xan_vc_bind_one_slot_list(names, bks, al_at(pv, 0), al_at(pv, 1), env, al_at(pv, 2), ctx)))(), xan_vc_bind_from_prod_brs(names, bks, tail(pbrs), env, ctx, cons(es, acc)))
    }
}

/// Symbolically evaluate (bind specs prod body...) and (mv-let specs prod body...) with full (values ...) propagation.
pub fn xan_vc_eval_bind(hd: Val, args: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    if (xan_proper_list_len(args) < 3) {
        xan_err_cat("Malformed ", hd.to_string())
    } else {
        let ctx = hd.to_string();
        let raw_specs = nth(0, args);
        let prod = nth(1, args);
        let body = tail(tail(args));
        xan_let_ok((bv(xan_parse_bind_specs(raw_specs, ctx)))(bks(xan_vc_resolve_bind_specs(al_at(bv, 1), genv, ctx, None))), {
            let names = al_at(bv, 0);
            let nb = xan_proper_list_len(names);
            if (pairp(prod) && al_truthy(xan_proper_list_p(prod)) && al_eq(head(prod), sym("values"))) {
                if (!(xan_proper_list_len(tail(prod)) == nb)) {
                    cons(
                        None,
                        concat("Arity mismatch in ", ctx, ": expected ", nb.to_string(), " value(s), got ", xan_proper_list_len(tail(prod)).to_string())
                    )
                } else {
                    xan_let_ok((abrs(xan_vc_eval_args_typed(tail(prod), bks, env, st, genv)))(ests(xan_vc_bind_from_arg_brs(names, bks, abrs, env, ctx, None))), xan_vc_eval_over_ests(body, ests, genv, exp_k, None))
                }
            } else {
                let prod_ek = if al_truthy(xan_vc_all_nonnull_p(bks)) {
                    (if (nb == 1) { head(bks) } else { cons(sym("values"), bks) })
                } else {
                    None
                };
                xan_let_ok((pbrs(xan_vc_eval(prod, env, st, genv, prod_ek)))(ests(xan_vc_bind_from_prod_brs(names, bks, pbrs, env, ctx, None))), xan_vc_eval_over_ests(body, ests, genv, exp_k, None))
            }
        })
    }
}

/// Resolve mixed bare/typed lambda parameter specs against optional expected fn parameter kinds, rejecting unique '!'.
/// Returns `(cons t (cons fn-pkinds env-pkinds))`: unannotated params emit zero AOT entry guard, so `env-pkinds` binds them as unvalidated (`utd`).
pub fn xan_vc_resolve_lambda_params(pspecs: Val, exp_pks: Val, genv: Val, fn_acc: Val, env_acc: Val) -> Val {
    if pspecs.is_none() {
        cons(true, cons(reverse(fn_acc), reverse(env_acc)))
    } else {
        let sp = head(pspecs);
        let epk = (if pairp(exp_pks) { head(exp_pks) } else { None });
        let next_epks = (if pairp(exp_pks) { tail(exp_pks) } else { None });
        if al_truthy(al_at(sp, 1)) {
            xan_let_ok((rk(xan_vc_resolve_local_kind(al_at(sp, 2), genv, None, concat("lambda parameter '", (al_at(sp, 0)).to_string(), "'"))))(), if al_truthy(xan_type_is_unique_p(head(rk))) {
                cons(
                    None,
                    concat("Unique '!' type is forbidden in lambda parameter '", (al_at(sp, 0)).to_string(), "'")
                )
            } else {
                xan_vc_resolve_lambda_params(tail(pspecs), next_epks, genv, cons(tail(rk), fn_acc), cons(tail(rk), env_acc))
            })
        } else {
            let fk = (if epk.is_none() { sym("any") } else { epk });
            let ek = (if epk.is_none() { sym("any") } else { xan_utd_kind(epk) });
            xan_vc_resolve_lambda_params(tail(pspecs), next_epks, genv, cons(fk, fn_acc), cons(ek, env_acc))
        }
    }
}

/// Return per-parameter runtime-guard booleans for lambda specs (t only for explicitly annotated ((x T)) params).
pub fn xan_vc_lambda_param_guards(pspecs: Val, acc: Val) -> Val {
    if pspecs.is_none() {
        reverse(acc)
    } else {
        xan_vc_lambda_param_guards(tail(pspecs), cons((!(al_at(head(pspecs), 1)).is_none()), acc))
    }
}

/// Validate one exit branch against an expected return kind (handling 1-arg/multi-arg values, (? i64), utd, and fix61).
/// `guarded-ret-p` is true only when AOT emits a runtime return guard (`def` non-`values` return or `lambda` with explicit
/// `-> RetType`); without it an unvalidated (utd) result is rejected instead of being promoted.
pub fn xan_vc_check_ret_value(rid: Val, rk: Val, ret_k: Val, guarded_ret_p: Val, st: Val, nm: Val) -> Val {
    let eff_ret = xan_unwrap_single_val(ret_k);
    let eff_rk = xan_unwrap_single_val(rk);
    if (guarded_ret_p.is_none() &&
        (al_truthy(xan_utd_p(eff_rk)) ||
            (al_truthy(xan_values_kind_p(eff_rk)) && al_truthy(xan_any_utd_p(tail(eff_rk)))))) {
        cons(
            None,
            concat("Unvalidated value cannot be returned across unguarded return in ", nm, ": ", rk.to_string())
        )
    } else if (!(al_truthy(xan_kind_guard_compat_p(eff_rk, eff_ret, None)))) {
        cons(
            None,
            concat("Return type mismatch in ", nm, ": expected ", ret_k.to_string(), ", got ", rk.to_string())
        )
    } else if (al_truthy(xan_values_kind_p(eff_ret)) && al_truthy(xan_values_kind_p(eff_rk))) {
        let rd = (al_at(st, 1)).get(rid);
        if (al_eq(al_at(rd, 0), sym("app")) && al_eq(al_at(rd, 1), sym("values"))) {
            xan_vc_check_values_ret_ranges(al_at(rd, 2), tail(eff_rk), tail(eff_ret), guarded_ret_p, st, nm)
        } else if (guarded_ret_p.is_none() && al_truthy(xan_any_utd_p(tail(eff_rk)))) {
            cons(None, concat("Unvalidated value cannot be returned in unguarded (values ...) in ", nm))
        } else {
            cons(true, st)
        }
    } else if (al_truthy(xan_opt_kind_p(eff_ret)) && al_eq(tail(eff_ret), sym("int"))) {
        if al_eq(eff_rk, sym("int")) {
            xan_vc_prove_range(st, rid, xan_fx_min(), xan_fx_max(), concat("return (? i64) fix61 in ", nm))
        } else if al_truthy(xan_utd_p(eff_rk)) {
            cons(None, concat("Unvalidated value cannot be returned as (? i64) in ", nm))
        } else {
            cons(true, st)
        }
    } else if (guarded_ret_p.is_none() &&
        al_truthy(xan_utd_p(eff_rk)) &&
        (!al_truthy(xan_bool_or_opt_bool_p(eff_ret)))) {
        cons(None, concat("Unvalidated value cannot be returned without runtime return guard in ", nm))
    } else if (!(al_eq(eff_ret, sym("int")))) {
        cons(true, st)
    } else if al_truthy(xan_utd_p(eff_rk)) {
        if al_truthy(guarded_ret_p) {
            cons(true, xan_st_assume_range(st, rid, xan_fx_min(), xan_fx_max()))
        } else {
            cons(None, concat("Unvalidated value cannot be returned across unguarded i64 return in ", nm))
        }
    } else {
        xan_vc_prove_range(st, rid, xan_fx_min(), xan_fx_max(), concat("return i64 fix61 in ", nm))
    }
}

/// Verify all exit branches of a lambda body against an explicit or inferred return kind, utd soundness, and fix61 bounds.
pub fn xan_vc_check_lambda_brs(brs: Val, ret_k: Val, has_ret: Val, inf_k: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if brs.is_none() {
        if inf_k.is_none() {
            cons(None, "Lambda body produced no reachable branches")
        } else {
            cons(true, vec![inf_k, vc_acc, cert_acc])
        }
    } else {
        let b = head(brs);
        let rid = al_at(b, 0);
        let rk = al_at(b, 1);
        let st = al_at(b, 2);
        if (!ret_k.is_none()) {
            xan_let_ok((st_r(xan_vc_check_ret_value(rid, rk, ret_k, has_ret, st, "lambda")))(), xan_vc_check_lambda_brs(tail(brs), ret_k, has_ret, ret_k, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7)))))
        } else {
            let eff_rk = xan_unwrap_single_val(rk);
            if (al_truthy(xan_utd_p(eff_rk)) ||
                (al_truthy(xan_values_kind_p(eff_rk)) && al_truthy(xan_any_utd_p(tail(eff_rk))))) {
                cons(None, concat("Unvalidated value cannot be returned from unannotated lambda: ", rk.to_string()))
            } else {
                let next_k = (if inf_k.is_none() { eff_rk } else { (if al_truthy(xan_kind_compat_p(eff_rk, inf_k)) { inf_k } else { (if al_truthy(xan_kind_compat_p(inf_k, eff_rk)) { eff_rk } else { None }) }) });
                if (next_k.is_none() || al_truthy(xan_kind_has_any_p(next_k))) {
                    cons(
                        None,
                        concat("Lambda branches have incompatible or unmodeled return types: ", inf_k.to_string(), " vs ", rk.to_string())
                    )
                } else {
                    xan_let_ok((st_r(xan_vc_check_ret_value(rid, eff_rk, next_k, None, st, "lambda")))(), xan_vc_check_lambda_brs(tail(brs), None, None, next_k, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7)))))
                }
            }
        }
    }
}

/// Symbolically verify (lambda params [-> RetType] body...) and return a pure fn-typed term without leaking inner hyps.
pub fn xan_vc_eval_lambda(expr: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    xan_let_ok((lv(xan_split_lambda(expr, "verified function")))(), {
        let pnames = al_at(lv, 0);
        let pspecs = al_at(lv, 1);
        let has_ret = al_at(lv, 3);
        let raw_ret = al_at(lv, 4);
        let body = al_at(lv, 5);
        let np = xan_proper_list_len(pnames);
        let pguards = xan_vc_lambda_param_guards(pspecs, None);
        let inner_ek = (if al_truthy(xan_opt_kind_p(exp_k)) { tail(exp_k) } else { exp_k });
        let ek_body = (if (pairp(inner_ek) && al_eq(head(inner_ek), sym("fn"))) { tail(inner_ek) } else { (if (pairp(inner_ek) && al_eq(head(inner_ek), sym("fn-eff"))) { tail(tail(inner_ek)) } else { None }) });
        let exp_pks = if (pairp(ek_body) && (xan_proper_list_len(head(ek_body)) == np)) {
            head(ek_body)
        } else {
            None
        };
        let exp_rk = (if pairp(ek_body) { tail(ek_body) } else { None });
        xan_let_ok((pk_pair(xan_vc_resolve_lambda_params(pspecs, exp_pks, genv, None, None)))(
            ret_k(
                if al_truthy(has_ret) {
                    xan_let_ok((rk(xan_vc_resolve_local_kind(raw_ret, genv, true, "lambda return type")))(), if al_truthy(xan_type_is_unique_p(head(rk))) {
                        cons(None, concat("Unique '!' type is forbidden in lambda return type: ", head(rk).to_string()))
                    } else {
                        cons(true, tail(rk))
                    })
                } else {
                    cons(true, exp_rk)
                }
            )
        ), {
            let pkinds = head(pk_pair);
            let env_pkinds = tail(pk_pair);
            let base_vc = al_at(st, 6);
            let base_cert = al_at(st, 7);
            let st_in = xan_st_with_counts(st, 0, 0);
            let pv = xan_vc_alloc_params_g(pnames, env_pkinds, pguards, 0, st_in, env, None, None, true);
            let st1 = al_at(pv, 0);
            let lam_env = al_at(pv, 1);
            let g_lam = xan_ge_for_lambda(genv);
            xan_let_ok((brs(xan_vc_eval_progn(body, lam_env, st1, g_lam, ret_k)))(chk(xan_vc_check_lambda_brs(brs, ret_k, has_ret, None, 0, 0))), {
                let final_rk = al_at(chk, 0);
                let fn_k = cons(sym("fn"), cons(pkinds, final_rk));
                let st_cnt = xan_st_with_counts(st, al_wrap((base_vc + al_at(chk, 1))), al_wrap((base_cert + al_at(chk, 2))));
                let lam_desc = vec![pnames, pkinds, pguards, has_ret, final_rk, body, env];
                let ar = xan_st_alloc_fresh(st_cnt, vec![sym("var"), "__lambda", fn_k, lam_desc]);
                cons(true, vec![vec![head(ar), fn_k, tail(ar)]])
            })
        })
    })
}

/// Partition symbolic `or` operand branches into truthy short-circuit results and falsy continuation states.
pub fn xan_vc_eval_or_split_brs(brs: Val, tbr_acc: Val, fst_acc: Val) -> Val {
    if brs.is_none() {
        cons(true, cons(reverse(tbr_acc), reverse(fst_acc)))
    } else {
        let b = head(brs);
        let vid = al_at(b, 0);
        let k = al_at(b, 1);
        let s1 = al_at(b, 2);
        if (!al_truthy(xan_boolish_kind_p(k))) {
            xan_err_cat("Expected bool operand in value-position 'or', got ", k.to_string())
        } else {
            xan_let_ok((t_pr(xan_vc_prune_states(vec![xan_st_add_tne(s1, vid, xan_st_false_id())], None)))(f_pr(xan_vc_prune_states(vec![xan_st_add_teq(s1, vid, xan_st_false_id())], None))), {
                let tbrs = xan_vc_sts_to_brs(t_pr, vid, k, None);
                xan_vc_eval_or_split_brs(tail(brs), xan_rev_append(tbrs, tbr_acc), xan_rev_append(f_pr, fst_acc))
            })
        }
    }
}

/// Evaluate remaining value-position `or` operands across every narrowed falsy (env . state) pair.
pub fn xan_vc_eval_or_on_ests(args: Val, ests: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if ests.is_none() {
        cons(true, reverse(acc))
    } else {
        let es = head(ests);
        xan_let_ok((r(xan_vc_eval_or(args, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_or_on_ests(args, tail(ests), genv, exp_k, xan_rev_append(r, acc)))
    }
}

/// Symbolically evaluate short-circuiting value-position `(or ...)` without duplicating operand effects or capturing temps.
pub fn xan_vc_eval_or(args: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    if args.is_none() {
        cons(true, vec![vec![xan_st_false_id(), sym("bool"), st]])
    } else if tail(args).is_none() {
        xan_vc_eval(head(args), env, st, genv, exp_k)
    } else {
        xan_let_ok((er(xan_vc_eval(head(args), env, st, genv, None)))(
            sp(xan_vc_eval_or_split_brs(er, None, None)),
            fbrs(xan_vc_eval_or_on_ests(tail(args), xan_vc_narrow_nonnull_ests(head(args), None, xan_vc_tag_env(env, tail(sp), None)), genv, exp_k, None))
        ), cons(true, xan_append_fast(head(sp), fbrs)))
    }
}

/// Evaluate remaining value-position `and` operands across every narrowed truthy (env . state) pair.
pub fn xan_vc_eval_and_on_ests(args: Val, ests: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if ests.is_none() {
        cons(true, reverse(acc))
    } else {
        let es = head(ests);
        xan_let_ok((r(xan_vc_eval_and(args, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_and_on_ests(args, tail(ests), genv, exp_k, xan_rev_append(r, acc)))
    }
}

/// Symbolically evaluate short-circuiting value-position `(and ...)` returning the final operand or false on short-circuit.
pub fn xan_vc_eval_and(args: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    if args.is_none() {
        cons(true, vec![vec![xan_st_true_id(), sym("bool"), st]])
    } else if tail(args).is_none() {
        xan_vc_eval(head(args), env, st, genv, exp_k)
    } else {
        xan_let_ok((cr(xan_vc_eval_cond(head(args), env, st, genv)))(
            tbrs(xan_vc_eval_and_on_ests(tail(args), xan_vc_narrow_nonnull_ests(head(args), true, xan_vc_tag_env(env, head(cr), None)), genv, exp_k, None)),
            fbrs(xan_vc_eval_on_sts(None, env, tail(cr), genv, exp_k, None))
        ), cons(true, xan_append_fast(tbrs, fbrs)))
    }
}

/// Main Symbolic Expression Evaluator -> (cons t (list (vec val-id kind st))) | (cons nil err)
pub fn xan_vc_eval(expr: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    if numberp(expr) {
        let cr = xan_st_int_const(st, expr);
        cons(true, vec![vec![head(cr), sym("int"), tail(cr)]])
    } else if al_eq(expr, true) {
        cons(true, vec![vec![xan_st_true_id(), sym("bool"), st]])
    } else if expr.is_none() {
        if ((!exp_k.is_none()) && al_truthy(xan_list_kind_p(exp_k))) {
            let ar = xan_st_lit(st, None, exp_k);
            let lr = xan_st_vlen(tail(ar), head(ar));
            let s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)));
            cons(true, vec![vec![head(ar), exp_k, s2]])
        } else if ((!exp_k.is_none()) && al_truthy(xan_opt_kind_p(exp_k))) {
            let ar = xan_st_lit(st, None, exp_k);
            cons(true, vec![vec![head(ar), exp_k, tail(ar)]])
        } else if al_eq(exp_k, sym("bool")) {
            cons(true, vec![vec![xan_st_false_id(), sym("bool"), st]])
        } else {
            cons(true, vec![vec![xan_st_false_id(), sym("null"), st]])
        }
    } else if stringp(expr) {
        let ar = xan_st_lit(st, expr, sym("str"));
        let lr = xan_st_vlen(tail(ar), head(ar));
        let s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - expr.len()))));
        cons(true, vec![vec![head(ar), sym("str"), s2]])
    } else if vecp(expr) {
        xan_vc_eval_vec_lit_typed(st, xan_vec_to_list(expr), exp_k)
    } else if symbolp(expr) {
        if env.contains_key(expr) {
            let bk = env.get(expr);
            cons(true, vec![vec![head(bk), tail(bk), st]])
        } else if (xan_ge_vmap(genv).contains_key(expr) && (al_at(xan_ge_vmap(genv).get(expr), 2)).is_none()) {
            cons(
                None,
                concat("Nullary ADT constructor '", expr.to_string(), "' must be called as (", expr.to_string(), ") in expression position")
            )
        } else {
            xan_err_cat("Unbound variable in verified function: ", expr.to_string())
        }
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        let alen = xan_proper_list_len(args);
        if env.contains_key(hd) {
            cons(None, concat("Hygiene violation: cannot call local variable '", hd.to_string(), "'"))
        } else if al_eq(hd, sym("__xan_float")) {
            cons(None, "Unsupported float literal syntax in Alien")
        } else if (al_eq(hd, sym("quote")) && (alen == 1)) {
            let qv = head(args);
            if symbolp(qv) {
                let ar = xan_st_lit(st, qv, sym("sym"));
                cons(true, vec![vec![head(ar), sym("sym"), tail(ar)]])
            } else if qv.is_none() {
                let lk = if ((!exp_k.is_none()) && al_truthy(xan_list_kind_p(exp_k))) {
                    exp_k
                } else {
                    sym("empty-list")
                };
                let ar = xan_st_lit(st, None, lk);
                let lr = xan_st_vlen(tail(ar), head(ar));
                let s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)));
                cons(true, vec![vec![head(ar), lk, s2]])
            } else {
                cons(None, "Unsupported quoted literal in verified contract")
            }
        } else if al_eq(hd, sym("__xa_vec_lit")) {
            xan_vc_eval_vec_lit_typed(st, args, exp_k)
        } else if al_eq(hd, sym("and")) {
            xan_vc_eval_and(args, env, st, genv, exp_k)
        } else if al_eq(hd, sym("or")) {
            xan_vc_eval_or(args, env, st, genv, exp_k)
        } else if (al_eq(hd, sym("<")) ||
            al_eq(hd, sym("<=")) ||
            al_eq(hd, sym(">")) ||
            al_eq(hd, sym(">=")) ||
            al_eq(hd, sym("=")) ||
            al_eq(hd, sym("fx<")) ||
            al_eq(hd, sym("fx<=")) ||
            al_eq(hd, sym("fx>")) ||
            al_eq(hd, sym("fx>=")) ||
            al_eq(hd, sym("fx=")) ||
            al_eq(hd, sym("equal")) ||
            al_eq(hd, sym("eq")) ||
            al_eq(hd, sym("not")) ||
            al_eq(hd, sym("null")) ||
            al_eq(hd, sym("pairp"))) {
            xan_let_ok((cr(xan_vc_eval_cond(expr, env, st, genv)))(), {
                let tbrs = xan_vc_sts_to_brs(head(cr), xan_st_true_id(), sym("bool"), None);
                let fbrs = xan_vc_sts_to_brs(tail(cr), xan_st_false_id(), sym("bool"), None);
                cons(true, xan_append_fast(tbrs, fbrs))
            })
        } else if (al_eq(hd, sym("+")) && (alen >= 2)) {
            if (alen == 2) {
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("+"), None, ar, None))
            } else {
                xan_vc_eval(cons(sym("+"), cons(vec![sym("+"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
            }
        } else if (al_eq(hd, sym("*")) && (alen >= 2)) {
            if (alen == 2) {
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("*"), None, ar, None))
            } else {
                xan_vc_eval(cons(sym("*"), cons(vec![sym("*"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
            }
        } else if (al_eq(hd, sym("-")) && (alen == 1)) {
            xan_vc_eval(vec![sym("-"), 0, head(args)], env, st, genv, exp_k)
        } else if (al_eq(hd, sym("-")) && (alen >= 2)) {
            if (alen == 2) {
                xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("-"), None, ar, None))
            } else {
                xan_vc_eval(cons(sym("-"), cons(vec![sym("-"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
            }
        } else if ((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) && (alen == 2)) {
            xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(hd, None, ar, None))
        } else if ((al_eq(hd, sym("fx+")) ||
                al_eq(hd, sym("fx-")) ||
                al_eq(hd, sym("fx*")) ||
                al_eq(hd, sym("fx/")) ||
                al_eq(hd, sym("fxmod")) ||
                al_eq(hd, sym("fxshl"))) &&
            (alen == 2)) {
            xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(hd, true, ar, None))
        } else if (al_eq(hd, sym("if")) && ((alen == 2) || (alen == 3))) {
            let cond_e = nth(0, args);
            let t_e = nth(1, args);
            let e_e = (if (alen == 3) { nth(2, args) } else { None });
            xan_let_ok((cr(xan_vc_eval_cond(cond_e, env, st, genv)))(), {
                let t_ests = xan_vc_narrow_nonnull_ests(cond_e, true, xan_vc_tag_env(env, head(cr), None));
                let f_ests = xan_vc_narrow_nonnull_ests(cond_e, None, xan_vc_tag_env(env, tail(cr), None));
                let tr0 = xan_vc_eval_over_ests(vec![t_e], t_ests, genv, exp_k, None);
                if al_truthy(head(tr0)) {
                    let tk = if (exp_k.is_none() &&
                            pairp(tail(tr0)) &&
                            (!(al_eq(al_at(head(tail(tr0)), 1), sym("empty-list"))))) {
                        xan_strip_utd(al_at(head(tail(tr0)), 1))
                    } else {
                        exp_k
                    };
                    let er0 = xan_vc_eval_over_ests(vec![e_e], f_ests, genv, tk, None);
                    let er1 = if (head(er0).is_none() && exp_k.is_none() && (!tk.is_none())) {
                        xan_vc_eval_over_ests(vec![e_e], f_ests, genv, None, None)
                    } else {
                        er0
                    };
                    if al_truthy(head(er1)) {
                        cons(true, xan_append_fast(tail(tr0), tail(er1)))
                    } else {
                        er1
                    }
                } else if (!exp_k.is_none()) {
                    tr0
                } else {
                    xan_let_ok((er0(xan_vc_eval_over_ests(vec![e_e], f_ests, genv, None, None)))(), {
                        let ek = if (pairp(er0) && (!(al_eq(al_at(head(er0), 1), sym("empty-list"))))) {
                            xan_strip_utd(al_at(head(er0), 1))
                        } else {
                            None
                        };
                        if ek.is_none() {
                            tr0
                        } else {
                            xan_let_ok((tr1(xan_vc_eval_over_ests(vec![t_e], t_ests, genv, ek, None)))(), cons(true, xan_append_fast(tr1, er0)))
                        }
                    })
                }
            })
        } else if al_eq(hd, sym("cond")) {
            xan_vc_eval_cond_clauses(args, vec![cons(env, st)], genv, exp_k, None)
        } else if (al_eq(hd, sym("case")) && (alen >= 2)) {
            xan_let_ok((ccr(xan_case_validate_clauses(tail(args), None)))(sr(xan_vc_eval(head(args), env, st, genv, None))), xan_vc_eval_case_brs(tail(args), sr, env, genv, exp_k, None))
        } else if (al_eq(hd, sym("match")) && (alen >= 2)) {
            xan_let_ok((sr(xan_vc_eval(head(args), env, st, genv, None)))(), xan_vc_eval_match_brs(tail(args), sr, env, genv, exp_k, None))
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            if (alen < 2) {
                xan_err_cat("Malformed ", hd.to_string())
            } else {
                xan_let_ok((br(xan_vc_eval_let_binds(head(args), env, vec![cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xan_vc_eval_over_ests(tail(args), br, genv, exp_k, None))
            }
        } else if (al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) {
            xan_vc_eval_bind(hd, args, env, st, genv, exp_k)
        } else if al_eq(hd, sym("values")) {
            if (alen == 0) {
                cons(None, "Malformed (values): requires at least 1 argument")
            } else if (alen == 1) {
                let ek1 = if (al_truthy(xan_values_kind_p(exp_k)) && (xan_proper_list_len(tail(exp_k)) == 1)) {
                    head(tail(exp_k))
                } else {
                    exp_k
                };
                xan_let_ok((er(xan_vc_eval(head(args), env, st, genv, ek1)))(_sv(xan_vc_check_single_value_brs(er))), cons(true, er))
            } else {
                let slot_eks = if (al_truthy(xan_values_kind_p(exp_k)) && (xan_proper_list_len(tail(exp_k)) == alen)) {
                    tail(exp_k)
                } else {
                    None
                };
                xan_let_ok((ar(xan_vc_eval_args_typed(args, slot_eks, env, st, genv)))(), xan_vc_eval_values_brs(ar, None))
            }
        } else if al_eq(hd, sym("lambda")) {
            xan_vc_eval_lambda(expr, env, st, genv, exp_k)
        } else if (al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) {
            xan_vc_eval_progn(args, env, st, genv, exp_k)
        } else if (al_eq(hd, sym("cons")) && (alen == 2)) {
            let is_pair = (pairp(exp_k) && al_eq(head(exp_k), sym("pair")));
            let head_ek = (if al_truthy(is_pair) { head(tail(exp_k)) } else { (if (pairp(exp_k) && al_eq(head(exp_k), sym("list"))) { tail(exp_k) } else { None }) });
            let tail_ek = (if al_truthy(is_pair) { tail(tail(exp_k)) } else { (if ((!exp_k.is_none()) && al_truthy(xan_list_kind_p(exp_k))) { exp_k } else { sym("empty-list") }) });
            xan_let_ok((ar(xan_vc_eval_args_typed(args, vec![head_ek, tail_ek], env, st, genv)))(), xan_vc_eval_cons_brs(ar, exp_k, None))
        } else if al_eq(hd, sym("list")) {
            if args.is_none() {
                xan_vc_eval(None, env, st, genv, if ((!exp_k.is_none()) && al_truthy(xan_list_kind_p(exp_k))) {
                    exp_k
                } else {
                    sym("empty-list")
                })
            } else {
                xan_vc_eval(vec![sym("cons"), head(args), cons(sym("list"), tail(args))], env, st, genv, exp_k)
            }
        } else if al_eq(hd, sym("vec")) {
            xan_vc_eval_vec_ctor(args, env, st, genv, exp_k)
        } else if (al_eq(hd, sym("i64-vec-len")) ||
            al_eq(hd, sym("i32-vec-len")) ||
            al_eq(hd, sym("u8-vec-len")) ||
            al_eq(hd, sym("f32-vec-len")) ||
            al_eq(hd, sym("i64-vec-make")) ||
            al_eq(hd, sym("i32-vec-make")) ||
            al_eq(hd, sym("u8-vec-make")) ||
            al_eq(hd, sym("f32-vec-make")) ||
            al_eq(hd, sym("i64-vec-ref")) ||
            al_eq(hd, sym("i32-vec-ref")) ||
            al_eq(hd, sym("u8-vec-ref")) ||
            al_eq(hd, sym("f32-vec-ref")) ||
            al_eq(hd, sym("i64-vec-set")) ||
            al_eq(hd, sym("i32-vec-set")) ||
            al_eq(hd, sym("u8-vec-set")) ||
            al_eq(hd, sym("f32-vec-set")) ||
            al_eq(hd, sym("i32-vec-add")) ||
            al_eq(hd, sym("f32-vec-add")) ||
            al_eq(hd, sym("i32-vec-dot")) ||
            al_eq(hd, sym("f32-vec-scale")) ||
            al_eq(hd, sym("u8-vec-find")) ||
            al_eq(hd, sym("i64-vec-sum")) ||
            al_eq(hd, sym("i32-vec-sum")) ||
            al_eq(hd, sym("u8-vec-sum")) ||
            al_eq(hd, sym("vec-len")) ||
            al_eq(hd, sym("vec-ref")) ||
            al_eq(hd, sym("len")) ||
            al_eq(hd, sym("length"))) {
            xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_op(hd, ar, None))
        } else if (al_eq(hd, sym("map-get-or")) ||
            al_eq(hd, sym("get-or")) ||
            al_eq(hd, sym("vec-get-or")) ||
            al_eq(hd, sym("pvec-get-or"))) {
            xan_let_ok((ar(xan_vc_eval_args_typed(args, vec![None, None, exp_k], env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        } else if al_eq(hd, sym("list-head-or")) {
            xan_let_ok((ar(xan_vc_eval_args_typed(args, vec![sym("empty-list"), exp_k], env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        } else if al_eq(hd, sym("try-parse-lisp")) {
            xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        } else if xan_ge_vmap(genv).contains_key(hd) {
            let eks = xan_vc_expected_adt_arg_ks(hd, genv, exp_k);
            xan_let_ok((ar(xan_vc_eval_args_typed(args, eks, env, st, genv)))(), xan_vc_eval_adt_ctor(hd, ar, genv, exp_k, None))
        } else if xan_ge_sopmap(genv).contains_key(hd) {
            let sinfo = xan_ge_sopmap(genv).get(hd);
            let eks = xan_vc_expected_struct_arg_ks(sinfo, genv, exp_k);
            xan_let_ok((ar(xan_vc_eval_args_typed(args, eks, env, st, genv)))(), xan_vc_eval_struct_op(sinfo, ar, genv, exp_k, None))
        } else if xan_ge_tsigs(genv).contains_key(hd) {
            let sig = xan_ge_tsigs(genv).get(hd);
            let pkinds = (if (al_at(sig, 8)).is_none() { al_at(sig, 1) } else { None });
            xan_let_ok((ar(xan_vc_eval_args_typed(args, pkinds, env, st, genv)))(), xan_vc_eval_fn_call(hd, ar, genv, exp_k, None))
        } else {
            cons(
                None,
                concat("Unsupported or unmodeled op in verified contract/body: (", hd.to_string(), " ...)")
            )
        }
    } else {
        cons(None, "Unsupported expression in verified function")
    }
}

/// Wrap each path state in a list with a shared symbolic result term ID and kind.
pub fn xan_vc_sts_to_brs(sts: Val, vid: Val, k: Val, acc: Val) -> Val {
    if sts.is_none() {
        reverse(acc)
    } else {
        xan_vc_sts_to_brs(tail(sts), vid, k, cons(vec![vid, k, head(sts)], acc))
    }
}

/// Symbolically evaluate an expression on every state in a list while enforcing the 128-branch cap.
pub fn xan_vc_eval_on_sts(expr: Val, env: Val, sts: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if sts.is_none() {
        cons(true, reverse(acc))
    } else {
        xan_let_ok((r(xan_vc_eval(expr, env, head(sts), genv, exp_k)))(), {
            let nacc = xan_rev_append(r, acc);
            if (xan_proper_list_len(nacc) > 128) {
                cons(None, "Verification failed: branch limit (128) exceeded")
            } else {
                xan_vc_eval_on_sts(expr, env, tail(sts), genv, exp_k, nacc)
            }
        })
    }
}

/// Evaluate a cond test predicate across (env . state) pairs, returning narrowed true and false (env . state) lists.
pub fn xan_vc_cond_map_ests(pred: Val, ests: Val, genv: Val, tacc: Val, facc: Val) -> Val {
    if ests.is_none() {
        cons(true, cons(reverse(tacc), reverse(facc)))
    } else {
        let es = head(ests);
        let env1 = head(es);
        let st1 = tail(es);
        xan_let_ok((r(xan_vc_eval_cond(pred, env1, st1, genv)))(), xan_vc_cond_map_ests(pred, tail(ests), genv, xan_rev_append(xan_vc_narrow_nonnull_ests(pred, true, xan_vc_tag_env(env1, head(r), None)), tacc), xan_rev_append(xan_vc_narrow_nonnull_ests(pred, None, xan_vc_tag_env(env1, tail(r), None)), facc)))
    }
}

/// Convert fallthrough (env . state) pairs of a cond expression into nil/false return branches.
pub fn xan_vc_ests_to_false_brs(ests: Val, acc: Val) -> Val {
    if ests.is_none() {
        reverse(acc)
    } else {
        xan_vc_ests_to_false_brs(tail(ests), cons(vec![xan_st_false_id(), sym("bool"), tail(head(ests))], acc))
    }
}

/// Symbolically evaluate cond clauses sequentially with nullable narrowing, returning false/nil on fallthrough.
pub fn xan_vc_eval_cond_clauses(cls: Val, ests: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if ests.is_none() {
        cons(true, reverse(acc))
    } else if cls.is_none() {
        if ((!exp_k.is_none()) && (al_truthy(xan_list_kind_p(exp_k)) || al_truthy(xan_opt_kind_p(exp_k)))) {
            xan_let_ok((fr(xan_vc_eval_over_ests(vec![None], ests, genv, exp_k, None)))(), cons(true, xan_rev_append(acc, fr)))
        } else {
            cons(true, xan_rev_append(acc, xan_vc_ests_to_false_brs(ests, None)))
        }
    } else {
        let cl = head(cls);
        let test = head(cl);
        let body = tail(cl);
        xan_let_ok((cr(xan_vc_cond_map_ests(test, ests, genv, None, None)))(), {
            let tests = head(cr);
            let fests = tail(cr);
            xan_let_ok((tr(xan_vc_eval_over_ests(body, tests, genv, exp_k, None)))(), xan_vc_eval_cond_clauses(tail(cls), fests, genv, exp_k, xan_rev_append(tr, acc)))
        })
    }
}

/// Validate case clause structure and reject duplicate default (t/else) branches or improper datum lists.
pub fn xan_case_validate_clauses(cls: Val, seen_def: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xan_proper_list_p(cl)) && (xan_proper_list_len(cl) >= 2))) {
            cons(None, "Malformed case clause")
        } else {
            let keys = head(cl);
            if (al_eq(keys, sym("else")) || al_eq(keys, true)) {
                if al_truthy(seen_def) {
                    cons(None, "Duplicate else clause in case")
                } else {
                    xan_case_validate_clauses(tail(cls), true)
                }
            } else if (pairp(keys) && (!al_truthy(xan_proper_list_p(keys)))) {
                cons(None, "Malformed case datum list")
            } else {
                xan_case_validate_clauses(tail(cls), seen_def)
            }
        }
    }
}

/// Split a state across a case clause's default marker, single datum, or datum list.
pub fn xan_vc_case_match_keys(keys: Val, sv: Val, sk: Val, st: Val) -> Val {
    if (al_eq(keys, sym("else")) || al_eq(keys, true)) {
        cons(true, cons(vec![st], None))
    } else if keys.is_none() {
        cons(true, cons(None, vec![st]))
    } else if (pairp(keys) && al_truthy(xan_proper_list_p(keys))) {
        xan_vc_case_match_key_list(keys, sv, sk, vec![st], None)
    } else {
        xan_vc_case_match_key_list(vec![keys], sv, sk, vec![st], None)
    }
}

/// Match a case clause's list of literal datums sequentially, accumulating matched and unmatched states.
pub fn xan_vc_case_match_key_list(ks: Val, sv: Val, sk: Val, rem_sts: Val, macc: Val) -> Val {
    if (ks.is_none() || rem_sts.is_none()) {
        cons(true, cons(reverse(macc), rem_sts))
    } else {
        let k = head(ks);
        xan_let_ok((r(xan_vc_case_one_key(k, sv, sk, rem_sts, None, None)))(), xan_vc_case_match_key_list(tail(ks), sv, sk, tail(r), xan_rev_append(head(r), macc)))
    }
}

/// Split states on equality/disequality against one integer, symbol, or string case datum.
pub fn xan_vc_case_one_key(k: Val, sv: Val, sk: Val, sts: Val, macc: Val, facc: Val) -> Val {
    if sts.is_none() {
        xan_let_ok((mp(xan_vc_prune_states(reverse(macc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(true, cons(mp, fp)))
    } else {
        let st = head(sts);
        if (numberp(k) && al_eq(sk, sym("int"))) {
            xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_eq_int(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((0 - k)))), macc), cons(
                xan_st_add_le(st, xan_lin_add(xan_lin_var_c(sv, -1), xan_lin_const((k + 1)))),
                cons(xan_st_add_le(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((1 + (0 - k))))), facc)
            ))
        } else if (symbolp(k) && al_eq(sk, sym("sym"))) {
            let lr = xan_st_lit(st, k, sym("sym"));
            xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_teq(tail(lr), sv, head(lr)), macc), cons(xan_st_add_tne(tail(lr), sv, head(lr)), facc))
        } else if (stringp(k) && al_eq(sk, sym("str"))) {
            let lr = xan_st_lit(st, k, sym("str"));
            xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_teq(tail(lr), sv, head(lr)), macc), cons(xan_st_add_tne(tail(lr), sv, head(lr)), facc))
        } else {
            cons(None, "Unsupported case key type in verified function")
        }
    }
}

/// Symbolically evaluate case clauses across surviving scrutinee states, returning nil on fallthrough.
pub fn xan_vc_eval_case_clauses(cls: Val, sv: Val, sk: Val, env: Val, sts: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if sts.is_none() {
        cons(true, reverse(acc))
    } else if cls.is_none() {
        if ((!exp_k.is_none()) && al_truthy(xan_list_kind_p(exp_k))) {
            xan_let_ok((fr(xan_vc_eval_on_sts(None, env, sts, genv, exp_k, None)))(), cons(true, xan_rev_append(acc, fr)))
        } else {
            cons(true, xan_rev_append(acc, xan_vc_sts_to_brs(sts, xan_st_false_id(), sym("bool"), None)))
        }
    } else {
        let cl = head(cls);
        let keys = head(cl);
        let body = tail(cl);
        xan_let_ok((mr(xan_vc_case_split_sts(keys, sv, sk, sts, None, None)))(br(xan_vc_eval_over_ests(body, xan_vc_tag_env(env, head(mr), None), genv, exp_k, None))), xan_vc_eval_case_clauses(tail(cls), sv, sk, env, tail(mr), genv, exp_k, xan_rev_append(br, acc)))
    }
}

/// Partition a list of scrutinee states into those matching a case clause's keys and those falling through.
pub fn xan_vc_case_split_sts(keys: Val, sv: Val, sk: Val, sts: Val, macc: Val, facc: Val) -> Val {
    if sts.is_none() {
        cons(true, cons(reverse(macc), reverse(facc)))
    } else {
        xan_let_ok((r(xan_vc_case_match_keys(keys, sv, sk, head(sts))))(), xan_vc_case_split_sts(keys, sv, sk, tail(sts), xan_rev_append(head(r), macc), xan_rev_append(tail(r), facc)))
    }
}

/// Dispatch symbolic case evaluation across every branch returned by evaluating the scrutinee.
pub fn xan_vc_eval_case_brs(cls: Val, sbrs: Val, env: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if sbrs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(sbrs);
        if al_truthy(xan_values_kind_p(al_at(b, 1))) {
            cons(None, "Multi-value (values ...) cannot be used as case scrutinee")
        } else {
            xan_let_ok((r(xan_vc_eval_case_clauses(cls, al_at(b, 0), al_at(b, 1), env, vec![al_at(b, 2)], genv, exp_k, None)))(), xan_vc_eval_case_brs(cls, tail(sbrs), env, genv, exp_k, xan_rev_append(r, acc)))
        }
    }
}

/// Dispatch symbolic match evaluation across every branch returned by evaluating the scrutinee.
pub fn xan_vc_eval_match_brs(cls: Val, sbrs: Val, env: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if sbrs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(sbrs);
        if al_truthy(xan_values_kind_p(al_at(b, 1))) {
            cons(None, "Multi-value (values ...) cannot be used as match scrutinee")
        } else {
            xan_let_ok((r(xan_vc_eval_match_clauses(cls, al_at(b, 0), al_at(b, 1), env, vec![al_at(b, 2)], HashMap::new(), genv, exp_k, None)))(), xan_vc_eval_match_brs(cls, tail(sbrs), env, genv, exp_k, xan_rev_append(r, acc)))
        }
    }
}

/// Symbolically evaluate (cons h t), supporting typed `(pair A B)` construction as well as proper lists with vlen(cons) = vlen(t) + 1.
pub fn xan_vc_eval_cons_brs(brs: Val, exp_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let hid = nth(0, al_at(b, 0));
        let tid = nth(1, al_at(b, 0));
        let hk = nth(0, al_at(b, 1));
        let tk = nth(1, al_at(b, 1));
        let st = al_at(b, 2);
        if (pairp(exp_k) && al_eq(head(exp_k), sym("pair"))) {
            let ak = head(tail(exp_k));
            let bk = tail(tail(exp_k));
            if (!(al_truthy(xan_kind_compat_p(xan_strip_utd(hk), ak)))) {
                cons(
                    None,
                    concat("cons pair car type mismatch: expected ", ak.to_string(), ", got ", hk.to_string())
                )
            } else if (!(al_truthy(xan_kind_compat_p(xan_strip_utd(tk), bk)))) {
                cons(
                    None,
                    concat("cons pair cdr type mismatch: expected ", bk.to_string(), ", got ", tk.to_string())
                )
            } else {
                xan_let_ok((s0(
                    if (al_eq(ak, sym("int")) && (!al_truthy(xan_utd_p(hk)))) {
                        xan_vc_prove_range(st, hid, xan_fx_min(), xan_fx_max(), "cons pair car i64 fix61")
                    } else {
                        cons(true, st)
                    }
                ))(
                    s1(
                        if (al_eq(bk, sym("int")) && (!al_truthy(xan_utd_p(tk)))) {
                            xan_vc_prove_range(s0, tid, xan_fx_min(), xan_fx_max(), "cons pair cdr i64 fix61")
                        } else {
                            cons(true, s0)
                        }
                    )
                ), {
                    let ar = xan_st_app(s1, "cons", sym("cons"), vec![hid, tid], exp_k);
                    xan_vc_eval_cons_brs(tail(brs), exp_k, cons(vec![head(ar), exp_k, tail(ar)], acc))
                })
            }
        } else if (!al_truthy(xan_list_kind_p(tk))) {
            xan_err_cat("cons tail must be a list in verified function, got ", tk.to_string())
        } else if (pairp(tk) &&
            al_eq(head(tk), sym("list")) &&
            (!(al_truthy(xan_kind_compat_p(xan_strip_utd(hk), tail(tk)))))) {
            cons(
                None,
                concat("cons element type mismatch: expected ", tail(tk).to_string(), ", got ", hk.to_string())
            )
        } else {
            let lk = (if al_eq(tk, sym("empty-list")) { cons(sym("list"), xan_strip_utd(hk)) } else { (if al_eq(tk, sym("list")) { sym("list") } else { tk }) });
            xan_let_ok((s0(
                if (pairp(lk) &&
                        al_eq(head(lk), sym("list")) &&
                        al_eq(tail(lk), sym("int")) &&
                        (!al_truthy(xan_utd_p(hk)))) {
                    xan_vc_prove_range(st, hid, xan_fx_min(), xan_fx_max(), "cons i64 element fix61")
                } else {
                    cons(true, st)
                }
            ))(), {
                let ar = xan_st_app(s0, "cons", sym("cons"), vec![hid, tid], lk);
                let cid = head(ar);
                let l1 = xan_st_vlen(tail(ar), tid);
                let l2 = xan_st_vlen(tail(l1), cid);
                let s3 = xan_st_add_eq_int(tail(l2), xan_lin_sub(xan_lin_var(head(l2)), xan_lin_add(xan_lin_var(head(l1)), xan_lin_const(1))));
                xan_vc_eval_cons_brs(tail(brs), exp_k, cons(vec![cid, lk, s3], acc))
            })
        }
    }
}

/// ADT constructor call (C a1 ... ak)
pub fn xan_vc_eval_adt_ctor(cname: Val, brs: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let aids = al_at(b, 0);
        let aks = al_at(b, 1);
        let st = al_at(b, 2);
        let vrec = xan_ge_vmap(genv).get(cname);
        let dname = al_at(vrec, 0);
        let fspecs = al_at(vrec, 2);
        let drec = xan_ge_dmap(genv).get(dname);
        let tps = al_at(drec, 0);
        if al_truthy(xan_type_mentions_future_p(dname, xan_ge_smap(genv), xan_ge_dmap(genv), HashMap::new())) {
            cons(
                None,
                concat("Verification error: ADT '", dname.to_string(), "' contains future/(future T) and fails closed in pure verification")
            )
        } else if (!(xan_proper_list_len(aids) == xan_proper_list_len(fspecs))) {
            xan_err_cat("Arity mismatch in ADT constructor ", cname.to_string())
        } else {
            let tp_set = xan_mod_bind_syms(tps, HashMap::new());
            let init_bind = if (pairp(exp_k) && al_eq(head(exp_k), sym("data")) && al_eq(head(tail(exp_k)), dname)) {
                xan_bind_tparams(tps, tail(tail(exp_k)), HashMap::new())
            } else {
                HashMap::new()
            };
            let ftys = xan_extract_field_types(fspecs, None);
            let ur = xan_unify_list(ftys, aks, tp_set, init_bind);
            if head(ur).is_none() {
                xan_err_cat("Type mismatch in ADT constructor ", cname.to_string())
            } else {
                let tr = xan_resolve_tp_args(tps, tail(ur), None);
                if head(tr).is_none() {
                    xan_err_cat("Cannot infer type parameters for ADT constructor ", cname.to_string())
                } else {
                    let targs = tail(tr);
                    let tp_bind = xan_bind_tparams(tps, targs, HashMap::new());
                    let fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
                    if (head(fkr).is_none() || (head(xan_vc_check_arg_kinds(aks, tail(fkr), cname))).is_none()) {
                        xan_err_cat("Field type mismatch in ADT constructor ", cname.to_string())
                    } else {
                        xan_let_ok((brng(xan_vc_guard_int_args(aids, aks, tail(fkr), xan_repeat_kind(xan_proper_list_len(aids), tps.is_none(), None), xan_fx_min(), xan_fx_max(), st, concat("ADT ", cname.to_string(), " i64 field fix61"))))(), {
                            let rk = cons(sym("data"), cons(dname, targs));
                            let ar = xan_st_app(brng, concat("ctor:", cname.to_string()), cons(sym("ctor"), cname), aids, rk);
                            let cid = head(ar);
                            let sr = xan_st_sizeof(tail(ar), cid);
                            let s2 = xan_vc_add_adt_sizeof_eq(head(sr), aids, xan_list_map((|k| {
                                xan_strip_utd(k)
                            }), aks), tail(sr));
                            xan_vc_eval_adt_ctor(cname, tail(brs), genv, exp_k, cons(vec![cid, rk, s2], acc))
                        })
                    }
                }
            }
        }
    }
}

/// Struct ops: make-S, S-f, S-with-f
/// Populate the struct-op lookup map with accessor ('get) and updater ('with) descriptors for a struct's fields.
pub fn xan_build_sopmap_fields(sn: Val, sstr: Val, srec: Val, fields: Val, idx: Val, m: Val) -> Val {
    if fields.is_none() {
        m
    } else {
        let f = head(fields);
        let fstr = string_downcase(head(f).to_string());
        let m1 = map_put(m, string_to_symbol(concat(sstr, "-", fstr)), vec![sym("get"), sn, srec, idx, tail(f)]);
        let m2 = map_put(m1, string_to_symbol(concat(sstr, "-with-", fstr)), vec![sym("with"), sn, srec, idx, tail(f)]);
        xan_build_sopmap_fields(sn, sstr, srec, tail(fields), al_wrap((idx + 1)), m2)
    }
}

/// Map every symbol alias in a list to a shared descriptor value.
pub fn xan_put_sym_list(syms: Val, val: Val, m: Val) -> Val {
    if syms.is_none() {
        m
    } else {
        xan_put_sym_list(tail(syms), val, map_put(m, head(syms), val))
    }
}

/// Build the complete struct-op lookup table mapping make-S, S-f, and S-with-f to their descriptors.
pub fn xan_build_sopmap(snames: Val, smap: Val, m: Val) -> Val {
    if snames.is_none() {
        m
    } else {
        let sn = head(snames);
        let sstr = string_downcase(sn.to_string());
        let srec = smap.get(sn);
        let __th_1 = m;
        let __th_2 = xan_put_sym_list(xan_struct_make_syms(sn), vec![sym("make"), sn, srec], __th_1);
        let __th_3 = xan_build_sopmap_fields(sn, sstr, srec, al_at(srec, 1), 0, __th_2);
        xan_build_sopmap(tail(snames), smap, __th_3)
    }
}

/// Return true if every field of a struct has integer kind 'int.
pub fn xan_struct_fields_all_int_p(fspecs: Val, smap: Val, dmap: Val) -> Val {
    if fspecs.is_none() {
        true
    } else if al_eq(xan_type_kind(tail(head(fspecs)), smap, dmap, None), sym("int")) {
        xan_struct_fields_all_int_p(tail(fspecs), smap, dmap)
    } else {
        None
    }
}

/// Detect monomorphic 1..6-field all-i64 structs that the compiler stores as raw 64-bit integers instead of fix61.
pub fn xan_struct_is_raw_i64_p(srec: Val, smap: Val, dmap: Val) -> Val {
    let tps = al_at(srec, 0);
    let fspecs = al_at(srec, 1);
    let nf = xan_proper_list_len(fspecs);
    if tps.is_none() {
        if (nf >= 1) {
            (if (nf <= 6) { xan_struct_fields_all_int_p(fspecs, smap, dmap) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Symbolically evaluate make-S, S-f, and S-with-f (lowering updaters to make-S), checking field types and int bounds.
pub fn xan_vc_eval_struct_op(sinfo: Val, brs: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let aids = al_at(b, 0);
        let aks = al_at(b, 1);
        let st = al_at(b, 2);
        let kind = al_at(sinfo, 0);
        let sn = al_at(sinfo, 1);
        let srec = al_at(sinfo, 2);
        let tps = al_at(srec, 0);
        let fspecs = al_at(srec, 1);
        let is_raw = xan_struct_is_raw_i64_p(srec, xan_ge_smap(genv), xan_ge_dmap(genv));
        let int_lo = (if al_truthy(is_raw) { xan_i64_raw_min() } else { xan_fx_min() });
        let int_hi = (if al_truthy(is_raw) { xan_i64_raw_max() } else { xan_fx_max() });
        if al_truthy(xan_type_mentions_future_p(sn, xan_ge_smap(genv), xan_ge_dmap(genv), HashMap::new())) {
            cons(
                None,
                concat("Verification error: struct '", sn.to_string(), "' contains future/(future T) and fails closed in pure verification")
            )
        } else if al_eq(kind, sym("make")) {
            if (!(xan_proper_list_len(aids) == xan_proper_list_len(fspecs))) {
                xan_err_cat("Arity mismatch in make-", sn.to_string())
            } else {
                let tp_set = xan_mod_bind_syms(tps, HashMap::new());
                let init_bind = if (pairp(exp_k) && al_eq(head(exp_k), sym("struct")) && al_eq(head(tail(exp_k)), sn)) {
                    xan_bind_tparams(tps, tail(tail(exp_k)), HashMap::new())
                } else {
                    HashMap::new()
                };
                let ftys = xan_extract_field_types(fspecs, None);
                let ur = xan_unify_list(ftys, aks, tp_set, init_bind);
                if head(ur).is_none() {
                    xan_err_cat("Type mismatch in make-", sn.to_string())
                } else {
                    let tr = xan_resolve_tp_args(tps, tail(ur), None);
                    if head(tr).is_none() {
                        xan_err_cat("Cannot infer type params for make-", sn.to_string())
                    } else {
                        let targs = tail(tr);
                        let tp_bind = xan_bind_tparams(tps, targs, HashMap::new());
                        let fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None);
                        if (head(fkr).is_none() || (head(xan_vc_check_arg_kinds(aks, tail(fkr), sn))).is_none()) {
                            xan_err_cat("Field type mismatch in make-", sn.to_string())
                        } else {
                            xan_let_ok((brng(xan_vc_guard_int_args(aids, aks, tail(fkr), xan_repeat_kind(xan_proper_list_len(aids), tps.is_none(), None), int_lo, int_hi, st, concat("make-", sn.to_string(), (if al_truthy(is_raw) { " i64 raw64" } else { " i64 fix61" })))))(), {
                                let rk = cons(sym("struct"), cons(sn, targs));
                                let ar = xan_st_app(brng, concat("smake:", sn.to_string()), cons(sym("smake"), sn), aids, rk);
                                xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons(vec![head(ar), rk, tail(ar)], acc))
                            })
                        }
                    }
                }
            }
        } else if al_eq(kind, sym("get")) {
            if (!(xan_proper_list_len(aids) == 1)) {
                xan_err_cat("Struct accessor expects 1 arg for ", sn.to_string())
            } else {
                let sk = xan_strip_utd(nth(0, aks));
                let sid = nth(0, aids);
                let fidx = al_at(sinfo, 3);
                let fty = al_at(sinfo, 4);
                if (!(pairp(sk) && al_eq(head(sk), sym("struct")) && al_eq(head(tail(sk)), sn))) {
                    xan_err_cat("Struct accessor type mismatch for ", sn.to_string())
                } else {
                    let tp_bind = xan_bind_tparams(tps, tail(tail(sk)), HashMap::new());
                    let fk = xan_type_kind(fty, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind);
                    if fk.is_none() {
                        cons(None, "Could not resolve struct field type")
                    } else {
                        let checked = (
                            tps.is_none() &&
                            (
                                (!al_truthy(xan_bool_or_opt_bool_p(fk))) &&
                                ((!al_truthy(xan_opt_kind_p(fk))) && (!al_truthy(xan_tuple_kind_p(fk))))
                            )
                        );
                        let rk = (if al_truthy(checked) { fk } else { xan_utd_kind(fk) });
                        let ar = xan_st_app(st, concat("sget:", sn.to_string(), ":", fidx.to_string()), cons(sym("sget"), cons(sn, fidx)), vec![sid], fk);
                        let gid = head(ar);
                        let s1 = tail(ar);
                        let s1b = if (al_truthy(checked) && al_eq(fk, sym("int"))) {
                            xan_st_assume_range(s1, gid, int_lo, int_hi)
                        } else {
                            s1
                        };
                        let sd = (al_at(s1b, 1)).get(sid);
                        let s2 = if (al_eq(al_at(sd, 0), sym("app")) &&
                                pairp(al_at(sd, 1)) &&
                                al_eq(head(al_at(sd, 1)), sym("smake")) &&
                                al_eq(tail(al_at(sd, 1)), sn)) {
                            xan_st_add_teq(s1b, gid, nth(fidx, al_at(sd, 2)))
                        } else {
                            s1b
                        };
                        xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons(vec![gid, rk, s2], acc))
                    }
                }
            }
        } else if al_eq(kind, sym("with")) {
            if (!(xan_proper_list_len(aids) == 2)) {
                xan_err_cat("Struct updater expects 2 args for ", sn.to_string())
            } else {
                let sk = xan_strip_utd(nth(0, aks));
                let sid = nth(0, aids);
                let vid = nth(1, aids);
                let vk = nth(1, aks);
                let fidx = al_at(sinfo, 3);
                let fty = al_at(sinfo, 4);
                if (!(pairp(sk) && al_eq(head(sk), sym("struct")) && al_eq(head(tail(sk)), sn))) {
                    xan_err_cat("Struct updater type mismatch for ", sn.to_string())
                } else {
                    let tp_bind = xan_bind_tparams(tps, tail(tail(sk)), HashMap::new());
                    let fk = xan_type_kind(fty, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind);
                    if (fk.is_none() || (!(al_truthy(xan_kind_guard_compat_p(vk, fk, true))))) {
                        xan_err_cat("Struct updater value type mismatch for ", sn.to_string())
                    } else {
                        xan_let_ok((brng(xan_vc_guard_int_args(vec![vid], vec![vk], vec![fk], vec![tps.is_none()], int_lo, int_hi, st, concat(sn.to_string(), "-with i64", (if al_truthy(is_raw) { " raw64" } else { " fix61" })))))(fr(xan_vc_build_updated_fields(sn, fspecs, tp_bind, sid, fidx, vid, 0, brng, genv, None))), {
                            let fids = head(fr);
                            let s1 = tail(fr);
                            let ar = xan_st_app(s1, concat("smake:", sn.to_string()), cons(sym("smake"), sn), fids, sk);
                            xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons(vec![head(ar), sk, tail(ar)], acc))
                        })
                    }
                }
            }
        } else {
            cons(None, "Unknown struct op")
        }
    }
}

/// Build the field-ID vector for S-with-f(s, v) by projecting unchanged fields via sget and substituting v at fidx.
pub fn xan_vc_build_updated_fields(sn: Val, fspecs: Val, tp_bind: Val, sid: Val, fidx: Val, vid: Val, cur: Val, st: Val, genv: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        cons(true, cons(reverse(acc), st))
    } else if (cur == fidx) {
        xan_vc_build_updated_fields(sn, tail(fspecs), tp_bind, sid, fidx, vid, al_wrap((cur + 1)), st, genv, cons(vid, acc))
    } else {
        let fk = xan_type_kind(tail(head(fspecs)), xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind);
        if fk.is_none() {
            cons(None, "Could not resolve struct field type")
        } else {
            let ar = xan_st_app(st, concat("sget:", sn.to_string(), ":", cur.to_string()), cons(sym("sget"), cons(sn, cur)), vec![sid], fk);
            xan_vc_build_updated_fields(sn, tail(fspecs), tp_bind, sid, fidx, vid, al_wrap((cur + 1)), tail(ar), genv, cons(head(ar), acc))
        }
    }
}

/// Instantiate a monomorphic or polymorphic function signature against call-site argument and expected return kinds.
pub fn xan_vc_inst_fn_sig(sig: Val, aks: Val, exp_k: Val, smap: Val, dmap: Val, fname: Val) -> Val {
    let fn_tps = al_at(sig, 8);
    if fn_tps.is_none() {
        cons(true, vec![al_at(sig, 1), al_at(sig, 2), None])
    } else {
        let ptypes = al_at(sig, 9);
        let ret_ty = al_at(sig, 10);
        let tp_set = xan_mod_bind_syms(fn_tps, HashMap::new());
        let ur0 = xan_unify_list(ptypes, aks, tp_set, HashMap::new());
        if head(ur0).is_none() {
            xan_err_cat("Type mismatch in polymorphic call to ", fname.to_string())
        } else {
            let ur1 = (if (!exp_k.is_none()) { xan_unify_one(ret_ty, exp_k, tp_set, tail(ur0)) } else { ur0 });
            if head(ur1).is_none() {
                xan_err_cat("Return type mismatch in polymorphic call to ", fname.to_string())
            } else {
                let tr = xan_resolve_tp_args(fn_tps, tail(ur1), None);
                if head(tr).is_none() {
                    xan_err_cat("Cannot infer type parameters in call to ", fname.to_string())
                } else {
                    let tp_bind = xan_bind_tparams(fn_tps, tail(tr), HashMap::new());
                    let pkr = xan_typed_param_kinds_in(ptypes, smap, dmap, tp_bind, None);
                    let rk = xan_type_kind(ret_ty, smap, dmap, tp_bind);
                    if (head(pkr).is_none() || rk.is_none()) {
                        xan_err_cat("Could not instantiate polymorphic signature of ", fname.to_string())
                    } else {
                        cons(true, vec![tail(pkr), rk, tp_bind])
                    }
                }
            }
        }
    }
}

/// User Function Call Evaluator (Preconditions, Termination, IH / Non-Rec Inlining)
pub fn xan_vc_eval_fn_call(fname: Val, brs: Val, genv: Val, exp_k: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let aids = al_at(b, 0);
        let aks = al_at(b, 1);
        let st0 = al_at(b, 2);
        let sig = xan_ge_tsigs(genv).get(fname);
        let pnames = al_at(sig, 0);
        let formal_ret_k = al_at(sig, 2);
        let reqs = al_at(sig, 3);
        let ens = al_at(sig, 4);
        let decs = al_at(sig, 5);
        let is_rec = al_at(sig, 6);
        xan_let_ok((inst(xan_vc_inst_fn_sig(sig, aks, exp_k, xan_ge_smap(genv), xan_ge_dmap(genv), fname)))(), {
            let pkinds = al_at(inst, 0);
            let raw_ret_k = al_at(inst, 1);
            let ret_k = xan_unwrap_single_val(raw_ret_k);
            let inst_tp_bind = al_at(inst, 2);
            let g_call = if xan_ge_fnmap(genv).contains_key(fname) {
                {
                    let dc = xan_ge_fnmap(genv).get(fname);
                    let otctx = xan_ge_tctx(genv);
                    let ntctx = vec![
                        al_at(otctx, 0),
                        al_at(otctx, 1),
                        inst_tp_bind,
                        xan_mod_bind_syms(al_at(dc, 10), HashMap::new()),
                        xan_mod_bind_syms(al_at(dc, 11), HashMap::new())
                    ];
                    xan_ge_with_inline(genv, xan_ge_idepth(genv), ntctx)
                }
            } else {
                xan_ge_with_scope(genv, xan_ge_idepth(genv), inst_tp_bind)
            };
            let gs = xan_sig_param_guards(sig);
            let ret_guarded = ((!al_truthy(xan_sig_ret_bare_tparam_p(sig))) && (!al_truthy(xan_values_kind_p(formal_ret_k))));
            let res_k = xan_unwrap_single_val(xan_mark_poly_ret_kind(al_at(sig, 10), raw_ret_k, al_at(sig, 8)));
            xan_let_ok((tchk(xan_vc_check_arg_kinds(aks, pkinds, fname)))(st_a(xan_vc_guard_int_args(aids, aks, pkinds, gs, xan_fx_min(), xan_fx_max(), st0, concat("call to ", fname.to_string(), " i64 arg fix61")))), {
                let cenv = xan_vc_bind_call_env(pnames, aids, aks, pkinds, gs, HashMap::new());
                xan_let_ok((st1(xan_vc_prove_preds_on_st(reqs, cenv, st_a, g_call, concat("requires of ", fname.to_string()))))(), (if al_eq(fname, xan_ge_cur_fn(genv)) { xan_let_ok((s3(
                    if (!xan_ge_cur_decs(genv).is_none()) {
                        xan_let_ok((mr(xan_vc_eval_measures(decs, cenv, st1, g_call, None)))(), {
                            let arg_decs = head(mr);
                            let s2 = tail(mr);
                            xan_let_ok((nn1(xan_vc_prove_all_nonneg(xan_ge_cur_decs(genv), s2, "decreases current")))(nn2(xan_vc_prove_all_nonneg(arg_decs, nn1, "decreases recursive"))), xan_vc_prove_lex_dec(xan_ge_cur_decs(genv), arg_decs, nn2))
                        })
                    } else {
                        xan_vc_prove_adt_dec(xan_ge_cur_adts(genv), aids, st1)
                    }
                ))(), {
                    let ar = xan_st_app(s3, concat("fn:", fname.to_string()), cons(sym("fn"), fname), aids, ret_k);
                    let rid = head(ar);
                    let s4a = tail(ar);
                    let s4 = (if al_eq(xan_unwrap_single_val(formal_ret_k), sym("int")) { xan_st_assume_range(s4a, rid, xan_fx_min(), xan_fx_max()) } else { (if (al_truthy(ret_guarded) && al_truthy(xan_tuple_kind_p(res_k))) { xan_st_assume_tuple_len(s4a, rid, res_k) } else { s4a }) });
                    let ih_env = map_put(cenv, sym("result"), cons(rid, res_k));
                    xan_let_ok((ihr(xan_vc_assume_preds(ens, ih_env, vec![s4], g_call)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_sts_to_brs(ihr, rid, res_k, None), acc)))
                }) } else { (if ((!al_truthy(is_rec)) && (xan_ge_idepth(genv) < 4) && xan_ge_fnmap(genv).contains_key(fname)) { {
                    let d = xan_ge_fnmap(genv).get(fname);
                    let genv_in = xan_ge_with_inline(g_call, al_wrap((xan_ge_idepth(genv) + 1)), xan_ge_tctx(g_call));
                    xan_let_ok((ir(xan_vc_eval_progn(al_at(d, 9), cenv, st1, genv_in, ret_k)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_guard_ret_brs(ir, ret_k, ret_guarded, None), acc)))
                } } else { {
                    let ar = xan_st_app(st1, concat("fn:", fname.to_string()), cons(sym("fn"), fname), aids, ret_k);
                    let rid = head(ar);
                    let s2a = tail(ar);
                    let s2 = (if al_eq(xan_unwrap_single_val(formal_ret_k), sym("int")) { xan_st_assume_range(s2a, rid, xan_fx_min(), xan_fx_max()) } else { (if (al_truthy(ret_guarded) && al_truthy(xan_tuple_kind_p(res_k))) { xan_st_assume_tuple_len(s2a, rid, res_k) } else { s2a }) });
                    let e_env = map_put(cenv, sym("result"), cons(rid, res_k));
                    xan_let_ok((er(xan_vc_assume_preds(ens, e_env, vec![s2], g_call)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_sts_to_brs(er, rid, res_k, None), acc)))
                } }) }))
            })
        })
    }
}

/// Allocate fresh symbolic variables for a function's or lambda's parameters with per-param runtime-guard flags;
/// unguarded (bare lambda) and bool/(? bool) parameters are bound as unvalidated (utd) without fix61/tuple assumptions.
pub fn xan_vc_alloc_params_g(pnames: Val, pkinds: Val, pguards: Val, idx: Val, st: Val, env: Val, pids: Val, adt_ps: Val, bound_i64_p: Val) -> Val {
    if pnames.is_none() {
        vec![st, env, reverse(pids), reverse(adt_ps)]
    } else {
        let pn = head(pnames);
        let pk = head(pkinds);
        let pg = (if pairp(pguards) { head(pguards) } else { true });
        let next_pgs = (if pairp(pguards) { tail(pguards) } else { None });
        let ar = xan_st_alloc_fresh(st, vec![sym("var"), pn.to_string(), xan_strip_utd(pk)]);
        let vid = head(ar);
        let s1 = (if (al_truthy(pg) && al_truthy(bound_i64_p) && al_eq(pk, sym("int"))) { xan_st_assume_range(tail(ar), vid, xan_fx_min(), xan_fx_max()) } else { (if (al_truthy(pg) && al_truthy(xan_tuple_kind_p(pk))) { xan_st_assume_tuple_len(tail(ar), vid, pk) } else { tail(ar) }) });
        let bk = (if (!al_truthy(pg)) { xan_utd_kind(pk) } else { (if al_truthy(xan_bool_or_opt_bool_p(pk)) { xan_utd_kind(pk) } else { pk }) });
        let nadt = if (al_truthy(pg) && pairp(pk) && al_eq(head(pk), sym("data"))) {
            cons(cons(idx, vid), adt_ps)
        } else {
            adt_ps
        };
        xan_vc_alloc_params_g(tail(pnames), tail(pkinds), next_pgs, al_wrap((idx + 1)), s1, map_put(env, pn, cons(vid, bk)), cons(vid, pids), nadt, bound_i64_p)
    }
}

/// Allocate fresh symbolic variables for a function's parameters, assuming fix61 bounds on i64 and exact vlen on tuples;
/// `bool` and `(? bool)` parameters are never canonicalized at entry, so they are bound as unvalidated (V-04/H2).
pub fn xan_vc_alloc_params(pnames: Val, pkinds: Val, idx: Val, st: Val, env: Val, pids: Val, adt_ps: Val, bound_i64_p: Val) -> Val {
    xan_vc_alloc_params_g(pnames, pkinds, None, idx, st, env, pids, adt_ps, bound_i64_p)
}

/// Discharge return compatibility and fix61 bounds across all slots of a multi-value (values T1 ... TN) return.
/// Only guarded lambda `-> (values ...)` may promote `(utd . int)` via its runtime slot guard; unguarded `def -> (values ...)` rejects unvalidated slots.
pub fn xan_vc_check_values_ret_ranges(aids: Val, aks: Val, rks: Val, guarded_ret_p: Val, st: Val, nm: Val) -> Val {
    if (aids.is_none() && rks.is_none()) {
        cons(true, st)
    } else if (aids.is_none() || rks.is_none()) {
        cons(None, concat("Return values arity mismatch in ", nm))
    } else {
        let aid = head(aids);
        let ak = head(aks);
        let rk = head(rks);
        if (!(al_truthy(xan_kind_guard_compat_p(ak, rk, None)))) {
            cons(
                None,
                concat("Return values slot type mismatch in ", nm, ": expected ", rk.to_string(), ", got ", ak.to_string())
            )
        } else if (al_truthy(xan_opt_kind_p(rk)) && al_eq(tail(rk), sym("int")) && al_truthy(xan_utd_p(ak))) {
            cons(None, concat("Unvalidated value cannot be returned as (? i64) in ", nm))
        } else if (guarded_ret_p.is_none() && al_truthy(xan_utd_p(ak))) {
            cons(None, concat("Unvalidated value cannot be returned in unguarded (values ...) slot in ", nm))
        } else {
            xan_let_ok((s1(
                (if (al_truthy(guarded_ret_p) && al_eq(rk, sym("int")) && al_truthy(xan_utd_p(ak))) { cons(true, xan_st_assume_range(st, aid, xan_fx_min(), xan_fx_max())) } else { (if (al_eq(ak, sym("int")) &&
                    (al_eq(rk, sym("int")) || (al_truthy(xan_opt_kind_p(rk)) && al_eq(tail(rk), sym("int"))))) { xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), concat("return values i64 fix61 in ", nm)) } else { cons(true, st) }) })
            ))(), xan_vc_check_values_ret_ranges(tail(aids), tail(aks), tail(rks), guarded_ret_p, s1, nm))
        }
    }
}

/// Check return type, fix61 return bounds and ensures on every exit branch; rejects ensures on multi-value returns.
pub fn xan_vc_check_ensures_on_brs(brs: Val, ret_k: Val, ens: Val, base_env: Val, genv: Val, nm: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if brs.is_none() {
        cons(true, cons(vc_acc, cert_acc))
    } else {
        let b = head(brs);
        let rid = al_at(b, 0);
        let rk = al_at(b, 1);
        let st = al_at(b, 2);
        let eff_ret = xan_unwrap_single_val(ret_k);
        let guarded_ret_p = (!al_truthy(xan_values_kind_p(ret_k)));
        xan_let_ok((st_r(xan_vc_check_ret_value(rid, rk, ret_k, guarded_ret_p, st, nm.to_string())))(), if ens.is_none() {
            xan_vc_check_ensures_on_brs(tail(brs), ret_k, ens, base_env, genv, nm, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7))))
        } else {
            if al_truthy(xan_multi_values_kind_p(eff_ret)) {
                cons(
                    None,
                    concat("Verification error in ", nm.to_string(), ": ensures is not supported on multi-value (values ...) return")
                )
            } else {
                {
                    let res_env_k = if (al_truthy(xan_opt_kind_p(eff_ret)) &&
                            (al_eq(rk, sym("null")) || al_truthy(xan_nonnull_validated_kind_p(rk)))) {
                        rk
                    } else {
                        eff_ret
                    };
                    let eenv = map_put(base_env, sym("result"), cons(rid, res_env_k));
                    xan_let_ok((sf(xan_vc_prove_preds_on_st(ens, eenv, st_r, genv, concat("ensures in ", nm.to_string()))))(), xan_vc_check_ensures_on_brs(tail(brs), ret_k, ens, base_env, genv, nm, al_wrap((vc_acc + al_at(sf, 6))), al_wrap((cert_acc + al_at(sf, 7)))))
                }
            }
        })
    }
}

/// Progressively assume requires predicates across (env . state) pairs while narrowing non-null (? T) vars.
pub fn xan_vc_assume_preds_ests(preds: Val, ests: Val, genv: Val) -> Val {
    if preds.is_none() {
        cons(true, ests)
    } else {
        xan_let_ok((r(xan_vc_cond_map_ests(head(preds), ests, genv, None, None)))(), xan_vc_assume_preds_ests(tail(preds), head(r), genv))
    }
}

/// Verify a single typed defun -> (cons t (vec has-spec vc-cnt cert-cnt)) | (cons nil err)
pub fn xan_vc_verify_typed_defun(d: Val, sig: Val, smap: Val, dmap: Val, vmap: Val, fnmap: Val, tsigs: Val, cg: Val, sopmap: Val, tmap: Val, norm_amap: Val) -> Val {
    let nm = al_at(d, 0);
    let pnames = al_at(sig, 0);
    let pkinds = al_at(sig, 1);
    let ret_k = al_at(sig, 2);
    let reqs = al_at(sig, 3);
    let ens = al_at(sig, 4);
    let decs = al_at(sig, 5);
    let is_rec = al_at(sig, 6);
    let in_mut = al_at(sig, 7);
    let fn_tps = al_at(d, 10);
    let fn_eps = al_at(d, 11);
    let bnd = xan_mod_bind_syms(pnames, HashMap::new());
    let ebnd = map_put(bnd, sym("result"), true);
    let c_calls = xan_collect_calls_list(reqs, fnmap, bnd, xan_collect_calls_list(ens, fnmap, ebnd, xan_collect_calls_list(decs, fnmap, bnd, None)));
    if (al_truthy(is_rec) && al_truthy(in_mut)) {
        cons(
            None,
            concat("Verification error in ", nm.to_string(), ": mutually recursive typed function is not supported")
        )
    } else if (al_truthy(is_rec) && decs.is_none() && (!al_truthy(xan_has_adt_kind_p(pkinds)))) {
        cons(
            None,
            concat("Verification error in ", nm.to_string(), ": recursive typed function requires (decreases ...) or ADT structural param")
        )
    } else if al_truthy(member(nm, c_calls)) {
        cons(
            None,
            concat("Verification error in ", nm.to_string(), ": function cannot call itself (or mutual cycle) inside requires/ensures/decreases")
        )
    } else {
        let st0 = xan_st_init();
        let pv = xan_vc_alloc_params(pnames, pkinds, 0, st0, HashMap::new(), None, None, true);
        let st1 = al_at(pv, 0);
        let env0 = al_at(pv, 1);
        let pids = al_at(pv, 2);
        let adt_ps = al_at(pv, 3);
        let tp_bind = (if fn_tps.is_none() { None } else { xan_bind_fn_tparams(fn_tps, HashMap::new()) });
        let tctx = vec![
            tmap,
            norm_amap,
            tp_bind,
            xan_mod_bind_syms(fn_tps, HashMap::new()),
            xan_mod_bind_syms(fn_eps, HashMap::new())
        ];
        let g_ct = vec![smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 0, sopmap, tctx];
        let g0 = vec![smap, dmap, vmap, fnmap, tsigs, cg, nm, pids, None, adt_ps, 0, sopmap, tctx];
        xan_let_ok((req_ests(xan_vc_assume_preds_ests(reqs, vec![cons(env0, st1)], g_ct)))(), if req_ests.is_none() {
            cons(
                None,
                concat("Verification error in ", nm.to_string(), ": requires precondition is unsatisfiable (vacuous contract rejected)")
            )
        } else {
            xan_vc_verify_defun_on_req_sts(d, sig, req_ests, g0, g_ct, decs, ens, ret_k, 0, 0)
        })
    }
}

/// Return true if any parameter kind in a list is an ADT ('data) eligible for structural recursion.
pub fn xan_has_adt_kind_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if (pairp(head(ks)) && al_eq(head(head(ks)), sym("data"))) {
        true
    } else {
        xan_has_adt_kind_p(tail(ks))
    }
}

/// Evaluate entry decreases measures, symbolically run a defun body, and prove ensures over each requires branch.
pub fn xan_vc_verify_defun_on_req_sts(d: Val, sig: Val, req_ests: Val, g0: Val, g_ct: Val, decs: Val, ens: Val, ret_k: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if req_ests.is_none() {
        cons(
            true,
            vec![((!(al_at(sig, 3)).is_none()) || ((!ens.is_none()) || (!decs.is_none()))), vc_acc, cert_acc]
        )
    } else {
        let nm = al_at(d, 0);
        let es = head(req_ests);
        let env0 = head(es);
        let st = tail(es);
        xan_let_ok((mr(
            if (!decs.is_none()) {
                xan_vc_eval_measures(decs, env0, st, g_ct, None)
            } else {
                cons(true, cons(None, st))
            }
        ))(
            st_m(
                if decs.is_none() {
                    cons(true, tail(mr))
                } else {
                    xan_vc_prove_entry_measures(decs, env0, tail(mr), g_ct, nm)
                }
            )
        ), {
            let cur_decs = head(mr);
            let g1 = vec![
                al_at(g0, 0),
                al_at(g0, 1),
                al_at(g0, 2),
                al_at(g0, 3),
                al_at(g0, 4),
                al_at(g0, 5),
                al_at(g0, 6),
                al_at(g0, 7),
                cur_decs,
                al_at(g0, 9),
                0,
                al_at(g0, 11),
                al_at(g0, 12)
            ];
            xan_let_ok((br(xan_vc_eval_progn(al_at(d, 9), env0, st_m, g1, ret_k)))(er(xan_vc_check_ensures_on_brs(br, ret_k, ens, env0, g_ct, nm, 0, 0))), xan_vc_verify_defun_on_req_sts(d, sig, tail(req_ests), g0, g_ct, decs, ens, ret_k, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))
        })
    }
}

/// Safety check for untyped pure functions (strict fail-closed whitelist: rejects trapping ops,
/// unproved arithmetic/vec/fx ops, bare nullary ADTs, non-values bind, non-exhaustive match,
/// recursion, and calls to typed/contracted functions)
/// Remove shadowed variable names from the untyped safety checker's constant-vector environment.
pub fn xan_del_syms(syms: Val, env: Val) -> Val {
    if syms.is_none() {
        env
    } else {
        xan_del_syms(tail(syms), map_del(env, head(syms)))
    }
}

/// Recognize a constant (f64 <number>) literal form in the untyped safety checker.
pub fn xan_untyped_f64_lit_p(e: Val) -> Val {
    if pairp(e) {
        if al_truthy(xan_proper_list_p(e)) {
            (al_eq(head(e), sym("f64")) && ((xan_proper_list_len(tail(e)) == 1) && numberp(head(tail(e)))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify a compile-time constant vector element satisfies its typed-vector domain in untyped code.
pub fn xan_untyped_elem_const_ok_p(vt: Val, e: Val) -> Val {
    if al_eq(vt, sym("u8vec")) {
        (numberp(e) && ((e >= 0) && (e <= 255)))
    } else if al_eq(vt, sym("i32vec")) {
        (numberp(e) && ((e >= xan_i32_min()) && (e <= xan_i32_max())))
    } else if al_eq(vt, sym("i64vec")) {
        (numberp(e) && ((e >= xan_i64_raw_min()) && (e <= xan_i64_raw_max())))
    } else if (al_eq(vt, sym("f32vec")) || al_eq(vt, sym("f64vec"))) {
        (if numberp(e) { true } else { xan_untyped_f64_lit_p(e) })
    } else {
        None
    }
}

/// Verify every constant element in a literal list fits its target typed-vector domain.
pub fn xan_untyped_elem_list_ok_p(vt: Val, xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(xan_untyped_elem_const_ok_p(vt, head(xs))) {
        xan_untyped_elem_list_ok_p(vt, tail(xs))
    } else {
        None
    }
}

/// Return true if a literal is an integer within signed 61-bit fixnum bounds.
pub fn xan_untyped_is_fx_lit(x: Val) -> Val {
    (numberp(x) && ((x >= xan_fx_min()) && (x <= xan_fx_max())))
}

/// Check that every argument in a list is a provably safe integer-constant expression.
pub fn xan_untyped_int_const_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(xan_untyped_int_const_expr_p(head(xs))) {
        xan_untyped_int_const_list_p(tail(xs))
    } else {
        None
    }
}

/// Check that an untyped arithmetic expression consists solely of integer constants with non-zero divisors.
pub fn xan_untyped_int_const_expr_p(e: Val) -> Val {
    if numberp(e) {
        true
    } else if (pairp(e) && al_truthy(xan_proper_list_p(e)) && symbolp(head(e))) {
        let hd = head(e);
        let args = tail(e);
        let alen = xan_proper_list_len(tail(e));
        if ((al_eq(hd, sym("+")) || al_eq(hd, sym("*"))) && (alen >= 2)) {
            xan_untyped_int_const_list_p(args)
        } else if (al_eq(hd, sym("-")) && ((alen == 1) || (alen == 2))) {
            xan_untyped_int_const_list_p(args)
        } else if ((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) &&
            (alen == 2) &&
            numberp(nth(1, args)) &&
            (!(nth(1, args) == 0))) {
            xan_untyped_int_const_expr_p(nth(0, args))
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify that a fixnum operation in untyped code operates on constant fixnums with no overflow or div-by-zero.
pub fn xan_untyped_fx_const_ok_p(op: Val, args: Val) -> Val {
    if (!(xan_proper_list_len(args) == 2)) {
        None
    } else {
        let a = nth(0, args);
        let b = nth(1, args);
        if (!(al_truthy(xan_untyped_is_fx_lit(a)) && al_truthy(xan_untyped_is_fx_lit(b)))) {
            None
        } else if al_eq(op, sym("fx+")) {
            xan_untyped_is_fx_lit((a + b))
        } else if al_eq(op, sym("fx-")) {
            xan_untyped_is_fx_lit((a - b))
        } else if al_eq(op, sym("fx*")) {
            xan_untyped_is_fx_lit((a * b))
        } else if al_eq(op, sym("fx/")) {
            (if (!(b == 0)) { xan_untyped_is_fx_lit(al_div(a, b)) } else { None })
        } else if al_eq(op, sym("fxmod")) {
            (if (!(b == 0)) { xan_untyped_is_fx_lit(al_mod(a, b)) } else { None })
        } else if (al_eq(op, sym("fx<")) ||
            al_eq(op, sym("fx<=")) ||
            al_eq(op, sym("fx>")) ||
            al_eq(op, sym("fx>=")) ||
            al_eq(op, sym("fx=")) ||
            al_eq(op, sym("fxand")) ||
            al_eq(op, sym("fxor")) ||
            al_eq(op, sym("fxxor"))) {
            true
        } else if al_eq(op, sym("fxshl")) {
            if (b >= 0) {
                (if (b <= 60) { xan_untyped_is_fx_lit((a * xan_pow2_loop(b, 1))) } else { None })
            } else {
                None
            }
        } else if al_eq(op, sym("fxshr")) {
            ((b >= 0) && (b <= 60))
        } else {
            None
        }
    }
}

/// Recognize any i64-vec-*, i32-vec-*, u8-vec-*, f32-vec-*, or f64-vec-* operator name.
pub fn xan_is_typed_vec_op_p(hd: Val) -> Val {
    let s = string_downcase(hd.to_string());
    al_or(
        xan_str_starts_with_p(s, "i64-vec-"),
        || al_or(
            xan_str_starts_with_p(s, "i32-vec-"),
            || al_or(
                xan_str_starts_with_p(s, "u8-vec-"),
                || al_or(xan_str_starts_with_p(s, "f32-vec-"), || xan_str_starts_with_p(s, "f64-vec-"))
            )
        )
    )
}

/// Returns (cons vec-kind len) or nil
pub fn xan_untyped_const_vec_info(expr: Val, env: HashMap<Symbol, Val>) -> Val {
    if symbolp(expr) {
        al_map_get_or(env, expr, None)
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        if ((al_eq(hd, sym("i64-vec-make")) ||
                al_eq(hd, sym("i32-vec-make")) ||
                al_eq(hd, sym("u8-vec-make")) ||
                al_eq(hd, sym("f32-vec-make")) ||
                al_eq(hd, sym("f64-vec-make"))) &&
            (xan_proper_list_len(args) == 2)) {
            let vt = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-make") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-make") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-make") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-make") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let n = nth(0, args);
            let v = nth(1, args);
            if (numberp(n) &&
                (n >= 0) &&
                (n <= xan_vc_vec_cap_for(vt)) &&
                al_truthy(xan_untyped_elem_const_ok_p(vt, v))) {
                cons(vt, n)
            } else {
                None
            }
        } else if ((al_eq(hd, sym("i64-vec-set")) ||
                al_eq(hd, sym("i32-vec-set")) ||
                al_eq(hd, sym("u8-vec-set")) ||
                al_eq(hd, sym("f32-vec-set")) ||
                al_eq(hd, sym("f64-vec-set"))) &&
            (xan_proper_list_len(args) == 3)) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-set") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-set") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-set") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-set") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let vi = xan_untyped_const_vec_info(head(args), env);
            if ((!vi.is_none()) && al_eq(head(vi), want)) {
                vi
            } else {
                None
            }
        } else if ((al_eq(hd, sym("i64-vec-from-list")) ||
                al_eq(hd, sym("i32-vec-from-list")) ||
                al_eq(hd, sym("u8-vec-from-list")) ||
                al_eq(hd, sym("f32-vec-from-list")) ||
                al_eq(hd, sym("f64-vec-from-list"))) &&
            (xan_proper_list_len(args) == 1)) {
            let vt = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-from-list") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-from-list") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-from-list") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-from-list") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let a = head(args);
            let els = (if (pairp(a) && al_eq(head(a), sym("quote")) && al_truthy(xan_proper_list_p(head(tail(a))))) { head(tail(a)) } else { (if (pairp(a) && al_eq(head(a), sym("list")) && al_truthy(xan_proper_list_p(tail(a)))) { tail(a) } else { sym("bad") }) });
            if ((!(al_eq(els, sym("bad")))) &&
                (xan_proper_list_len(els) <= xan_vc_vec_cap_for(vt)) &&
                al_truthy(xan_untyped_elem_list_ok_p(vt, els))) {
                cons(vt, xan_proper_list_len(els))
            } else {
                None
            }
        } else if ((al_eq(hd, sym("i32-vec-add")) ||
                al_eq(hd, sym("f32-vec-add")) ||
                al_eq(hd, sym("f64-vec-add"))) &&
            (xan_proper_list_len(args) == 2)) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i32-vec-add") {
                    sym("i32vec")
                } else if __xar_case_k == sym("f32-vec-add") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let v1 = xan_untyped_const_vec_info(nth(0, args), env);
            let v2 = xan_untyped_const_vec_info(nth(1, args), env);
            if ((!v1.is_none()) &&
                (!v2.is_none()) &&
                al_eq(head(v1), want) &&
                al_eq(head(v2), want) &&
                (tail(v1) == tail(v2))) {
                v1
            } else {
                None
            }
        } else if ((al_eq(hd, sym("f32-vec-scale")) || al_eq(hd, sym("f64-vec-scale"))) &&
            (xan_proper_list_len(args) == 2)) {
            let want = (if al_eq(hd, sym("f32-vec-scale")) { sym("f32vec") } else { sym("f64vec") });
            let vi = xan_untyped_const_vec_info(nth(0, args), env);
            let k = nth(1, args);
            if ((!vi.is_none()) && al_eq(head(vi), want) && al_truthy(xan_untyped_f64_lit_p(k))) {
                vi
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

/// Require untyped match expressions to include at least one unguarded irrefutable catch-all clause.
pub fn xan_untyped_match_has_catchall_p(cls: Val, vmap: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let sr = xan_split_match_clause(head(cls));
        if (al_truthy(al_at(sr, 0)) &&
            (!(al_truthy(al_at(sr, 2)))) &&
            al_truthy(xan_pat_irrefutable_p(al_at(sr, 1), vmap))) {
            true
        } else {
            xan_untyped_match_has_catchall_p(tail(cls), vmap)
        }
    }
}

/// Run the fail-closed untyped safety whitelist across a sequence of expressions.
pub fn xan_untyped_safety_list(xs: Val, bvars: Val, env: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if xs.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_untyped_safety_expr(head(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(tail(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
    }
}

/// Audit untyped let/let*/par-let bindings while tracking statically known constant-vector lengths.
pub fn xan_untyped_safety_binds(bs: Val, bvars: Val, out_bvars: Val, env: Val, out_env: Val, seq_p: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if bs.is_none() {
        cons(true, cons(out_bvars, out_env))
    } else {
        let b = head(bs);
        let lp = xan_let_lhs_parts(head(b));
        let nm = head(lp);
        let ty = tail(lp);
        let rhs = head(tail(b));
        let cur_bv = (if al_truthy(seq_p) { out_bvars } else { bvars });
        let cur_env = (if al_truthy(seq_p) { out_env } else { env });
        xan_let_ok((r(xan_untyped_safety_expr(rhs, cur_bv, cur_env, tsigs, vmap, sopmap, fnmap, ctx)))(), {
            let vi = xan_untyped_const_vec_info(rhs, cur_env);
            let want = (if al_truthy(ty) { xan_type_kind(ty, None, None, None) } else { None });
            let got = (if (!vi.is_none()) { head(vi) } else { (if stringp(rhs) { sym("str") } else { (if (rhs.is_none() || al_eq(rhs, true)) { sym("bool") } else { (if al_truthy(xan_untyped_int_const_expr_p(rhs)) { sym("int") } else { None }) }) }) });
            let nbv = map_put(out_bvars, nm, true);
            let nenv = (if (!vi.is_none()) { map_put(out_env, nm, vi) } else { map_del(out_env, nm) });
            if (al_truthy(ty) &&
                (!(al_eq(want, sym("any")) ||
                    (al_truthy(want) && al_truthy(got) && al_truthy(xan_kind_compat_p(got, want)))))) {
                cons(None, concat("Cannot verify typed let binding ", nm.to_string(), " in untyped ", ctx))
            } else {
                xan_untyped_safety_binds(tail(bs), bvars, nbv, env, nenv, seq_p, tsigs, vmap, sopmap, fnmap, ctx)
            }
        })
    }
}

/// Strict fail-closed safety checker for untyped pure functions, rejecting trapping ops, recursion, and typed-callee calls.
pub fn xan_untyped_safety_expr(expr: Val, bvars: Val, env: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if (numberp(expr) || stringp(expr) || expr.is_none() || al_eq(expr, true) || vecp(expr)) {
        cons(true, None)
    } else if symbolp(expr) {
        if bvars.contains_key(expr) {
            cons(true, None)
        } else if vmap.contains_key(expr) {
            cons(
                None,
                concat("Safety error in untyped ", ctx, ": nullary/ADT constructor '", expr.to_string(), "' cannot be used bare in expression position")
            )
        } else {
            cons(
                None,
                concat("Safety error in untyped ", ctx, ": unbound or unverified symbol '", expr.to_string(), "'")
            )
        }
    } else if (!pairp(expr)) {
        cons(None, concat("Safety error in untyped ", ctx, ": unsupported literal value"))
    } else if (!al_truthy(xan_proper_list_p(expr))) {
        cons(None, concat("Safety error in untyped ", ctx, ": improper list expression"))
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let alen = xan_proper_list_len(args);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
            cons(true, None)
        } else if al_eq(hd, sym("__xan_float")) {
            cons(None, concat("Safety error in untyped ", ctx, ": unsupported float literal syntax in Alien"))
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
            xan_let_ok((br(xan_untyped_safety_binds(head(args), bvars, bvars, env, env, al_eq(hd, sym("let*")), tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(tail(args), head(br), tail(br), tsigs, vmap, sopmap, fnmap, ctx))
        } else if (al_eq(hd, sym("bind")) || al_eq(hd, sym("mv-let"))) {
            let raw_vars = head(args);
            let prod = head(tail(args));
            let body = tail(tail(args));
            xan_let_ok((bv(xan_parse_bind_specs(raw_vars, concat(hd.to_string(), " in ", ctx))))(), (if al_truthy(al_at(bv, 2)) { cons(
                None,
                concat("Safety error in untyped ", ctx, ": typed ", hd.to_string(), " binders require type annotations on enclosing function")
            ) } else { (if (!(pairp(prod) &&
                al_eq(head(prod), sym("values")) &&
                al_truthy(xan_proper_list_p(prod)) &&
                (xan_proper_list_len(al_at(bv, 0)) == xan_proper_list_len(tail(prod))))) { cons(
                None,
                concat("Safety error in untyped ", ctx, ": ", hd.to_string(), " requires (values ...) producer with matching arity")
            ) } else { xan_let_ok((pr(xan_untyped_safety_list(tail(prod), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(body, xan_mod_bind_syms(al_at(bv, 0), bvars), xan_del_syms(al_at(bv, 0), env), tsigs, vmap, sopmap, fnmap, ctx)) }) }))
        } else if (al_eq(hd, sym("if")) && ((alen == 2) || (alen == 3))) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if ((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) && (alen >= 1)) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if (al_eq(hd, sym("and")) || al_eq(hd, sym("or"))) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if (al_eq(hd, sym("not")) && (alen == 1)) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if al_eq(hd, sym("cond")) {
            xan_untyped_safety_cond(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if (al_eq(hd, sym("case")) && (alen >= 2)) {
            xan_let_ok((ccr(xan_case_validate_clauses(tail(args), None)))(sr(xan_untyped_safety_expr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))), xan_untyped_safety_case(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
        } else if (al_eq(hd, sym("match")) && (alen >= 2)) {
            if (!(al_truthy(xan_untyped_match_has_catchall_p(tail(args), vmap)))) {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": match requires an unconditional wildcard/variable catch-all clause")
                )
            } else {
                xan_let_ok((sr(xan_untyped_safety_expr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_match(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
            }
        } else if tsigs.contains_key(hd) {
            let sig = tsigs.get(hd);
            if ((al_at(sig, 0)).is_none() &&
                (al_at(sig, 3)).is_none() &&
                (al_at(sig, 8)).is_none() &&
                (alen == 0)) {
                cons(true, None)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": cannot call typed/contracted function '", hd.to_string(), "' from untyped function (add type annotations to caller)")
                )
            }
        } else if ((al_eq(hd, sym("null")) ||
                al_eq(hd, sym("pairp")) ||
                al_eq(hd, sym("numberp")) ||
                al_eq(hd, sym("stringp")) ||
                al_eq(hd, sym("symbolp")) ||
                al_eq(hd, sym("vecp")) ||
                al_eq(hd, sym("pvecp")) ||
                al_eq(hd, sym("mapp")) ||
                al_eq(hd, sym("i64-vecp")) ||
                al_eq(hd, sym("f64-vecp")) ||
                al_eq(hd, sym("f32-vecp")) ||
                al_eq(hd, sym("i32-vecp")) ||
                al_eq(hd, sym("u8-vecp")) ||
                al_eq(hd, sym("str"))) &&
            (alen == 1)) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if ((al_eq(hd, sym("equal")) || al_eq(hd, sym("cons"))) && (alen == 2)) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if (al_eq(hd, sym("list")) || al_eq(hd, sym("vec"))) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if (al_eq(hd, sym("map")) && (al_mod(alen, 2) == 0)) {
            xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        } else if ((al_eq(hd, sym("make-map")) || al_eq(hd, sym("pvec-empty"))) && (alen == 0)) {
            cons(true, None)
        } else if (al_eq(hd, sym("f64")) && (alen == 1) && numberp(head(args))) {
            cons(true, None)
        } else if (al_eq(hd, sym("fx+")) ||
            al_eq(hd, sym("fx-")) ||
            al_eq(hd, sym("fx*")) ||
            al_eq(hd, sym("fx/")) ||
            al_eq(hd, sym("fxmod")) ||
            al_eq(hd, sym("fx<")) ||
            al_eq(hd, sym("fx<=")) ||
            al_eq(hd, sym("fx>")) ||
            al_eq(hd, sym("fx>=")) ||
            al_eq(hd, sym("fx=")) ||
            al_eq(hd, sym("fxand")) ||
            al_eq(hd, sym("fxor")) ||
            al_eq(hd, sym("fxxor")) ||
            al_eq(hd, sym("fxshl")) ||
            al_eq(hd, sym("fxshr"))) {
            if al_truthy(xan_untyped_fx_const_ok_p(hd, args)) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable fixnum bounds/overflow in (", hd.to_string(), " ...)")
                )
            }
        } else if (al_eq(hd, sym("+")) ||
            al_eq(hd, sym("-")) ||
            al_eq(hd, sym("*")) ||
            al_eq(hd, sym("/")) ||
            al_eq(hd, sym("mod"))) {
            if al_truthy(xan_untyped_int_const_expr_p(expr)) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable integer operands/divisor in (", hd.to_string(), " ...)")
                )
            }
        } else if (al_eq(hd, sym("<")) ||
            al_eq(hd, sym("<=")) ||
            al_eq(hd, sym(">")) ||
            al_eq(hd, sym(">=")) ||
            al_eq(hd, sym("="))) {
            if ((alen == 2) && al_truthy(xan_untyped_int_const_list_p(args))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable integer comparison in (", hd.to_string(), " ...)")
                )
            }
        } else if (al_eq(hd, sym("eq")) && (alen == 2)) {
            let a = nth(0, args);
            let b = nth(1, args);
            if ((pairp(a) && al_eq(head(a), sym("quote")) && symbolp(head(tail(a)))) ||
                (pairp(b) && al_eq(head(b), sym("quote")) && symbolp(head(tail(b)))) ||
                a.is_none() ||
                b.is_none() ||
                al_eq(a, true) ||
                al_eq(b, true) ||
                al_truthy(xan_untyped_is_fx_lit(a)) ||
                al_truthy(xan_untyped_is_fx_lit(b))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(None, concat("Safety error in untyped ", ctx, ": eq on potentially heap/bigint values"))
            }
        } else if (al_eq(hd, sym("i64-vec-make")) ||
            al_eq(hd, sym("i32-vec-make")) ||
            al_eq(hd, sym("u8-vec-make")) ||
            al_eq(hd, sym("f32-vec-make")) ||
            al_eq(hd, sym("f64-vec-make"))) {
            let vt = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-make") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-make") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-make") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-make") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            if ((alen == 2) &&
                numberp(nth(0, args)) &&
                (nth(0, args) >= 0) &&
                (nth(0, args) <= xan_vc_vec_cap_for(vt)) &&
                al_truthy(xan_untyped_elem_const_ok_p(vt, nth(1, args)))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable cap/element domain in ", hd.to_string())
                )
            }
        } else if (al_eq(hd, sym("i64-vec-from-list")) ||
            al_eq(hd, sym("i32-vec-from-list")) ||
            al_eq(hd, sym("u8-vec-from-list")) ||
            al_eq(hd, sym("f32-vec-from-list")) ||
            al_eq(hd, sym("f64-vec-from-list"))) {
            if (!(xan_untyped_const_vec_info(expr, env)).is_none()) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable literal list/domain in ", hd.to_string())
                )
            }
        } else if (al_eq(hd, sym("i64-vec-len")) ||
            al_eq(hd, sym("i32-vec-len")) ||
            al_eq(hd, sym("u8-vec-len")) ||
            al_eq(hd, sym("f32-vec-len")) ||
            al_eq(hd, sym("f64-vec-len")) ||
            al_eq(hd, sym("i64-vec-sum")) ||
            al_eq(hd, sym("i32-vec-sum")) ||
            al_eq(hd, sym("u8-vec-sum")) ||
            al_eq(hd, sym("f32-vec-sum")) ||
            al_eq(hd, sym("f64-vec-sum"))) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-len") || __xar_case_k == sym("i64-vec-sum") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-len") || __xar_case_k == sym("i32-vec-sum") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-len") || __xar_case_k == sym("u8-vec-sum") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-len") || __xar_case_k == sym("f32-vec-sum") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let vi = (if (alen == 1) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            if ((!vi.is_none()) && al_eq(head(vi), want)) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(None, concat("Safety error in untyped ", ctx, ": unprovable vector type in ", hd.to_string()))
            }
        } else if (al_eq(hd, sym("i64-vec-ref")) ||
            al_eq(hd, sym("i32-vec-ref")) ||
            al_eq(hd, sym("u8-vec-ref")) ||
            al_eq(hd, sym("f32-vec-ref")) ||
            al_eq(hd, sym("f64-vec-ref"))) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-ref") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-ref") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-ref") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-ref") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let vi = (if (alen == 2) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            let idx = (if (alen == 2) { nth(1, args) } else { None });
            if ((!vi.is_none()) && al_eq(head(vi), want) && numberp(idx) && (idx >= 0) && (idx < tail(vi))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(None, concat("Safety error in untyped ", ctx, ": unprovable kind/bounds in ", hd.to_string()))
            }
        } else if (al_eq(hd, sym("i64-vec-set")) ||
            al_eq(hd, sym("i32-vec-set")) ||
            al_eq(hd, sym("u8-vec-set")) ||
            al_eq(hd, sym("f32-vec-set")) ||
            al_eq(hd, sym("f64-vec-set"))) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i64-vec-set") {
                    sym("i64vec")
                } else if __xar_case_k == sym("i32-vec-set") {
                    sym("i32vec")
                } else if __xar_case_k == sym("u8-vec-set") {
                    sym("u8vec")
                } else if __xar_case_k == sym("f32-vec-set") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let vi = (if (alen == 3) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            let idx = (if (alen == 3) { nth(1, args) } else { None });
            let val = (if (alen == 3) { nth(2, args) } else { None });
            if ((!vi.is_none()) &&
                al_eq(head(vi), want) &&
                numberp(idx) &&
                (idx >= 0) &&
                (idx < tail(vi)) &&
                al_truthy(xan_untyped_elem_const_ok_p(want, val))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable kind/bounds/domain in ", hd.to_string())
                )
            }
        } else if (al_eq(hd, sym("i32-vec-add")) ||
            al_eq(hd, sym("f32-vec-add")) ||
            al_eq(hd, sym("f64-vec-add")) ||
            al_eq(hd, sym("i32-vec-dot")) ||
            al_eq(hd, sym("f32-vec-dot")) ||
            al_eq(hd, sym("f64-vec-dot"))) {
            let want = {
                let __xar_case_k = hd;
                if __xar_case_k == sym("i32-vec-add") || __xar_case_k == sym("i32-vec-dot") {
                    sym("i32vec")
                } else if __xar_case_k == sym("f32-vec-add") || __xar_case_k == sym("f32-vec-dot") {
                    sym("f32vec")
                } else {
                    sym("f64vec")
                }
            };
            let v1 = (if (alen == 2) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            let v2 = (if (alen == 2) { xan_untyped_const_vec_info(nth(1, args), env) } else { None });
            if ((!v1.is_none()) &&
                (!v2.is_none()) &&
                al_eq(head(v1), want) &&
                al_eq(head(v2), want) &&
                (tail(v1) == tail(v2))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable kind/equal lengths in ", hd.to_string())
                )
            }
        } else if (al_eq(hd, sym("f32-vec-scale")) || al_eq(hd, sym("f64-vec-scale"))) {
            let want = (if al_eq(hd, sym("f32-vec-scale")) { sym("f32vec") } else { sym("f64vec") });
            let vi = (if (alen == 2) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            let k = (if (alen == 2) { nth(1, args) } else { None });
            if ((!vi.is_none()) && al_eq(head(vi), want) && al_truthy(xan_untyped_f64_lit_p(k))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(
                    None,
                    concat("Safety error in untyped ", ctx, ": unprovable kind/float scalar in ", hd.to_string())
                )
            }
        } else if al_eq(hd, sym("u8-vec-find")) {
            let vi = (if (alen == 3) { xan_untyped_const_vec_info(nth(0, args), env) } else { None });
            let b = (if (alen == 3) { nth(1, args) } else { None });
            let s = (if (alen == 3) { nth(2, args) } else { None });
            if ((!vi.is_none()) &&
                al_eq(head(vi), sym("u8vec")) &&
                numberp(b) &&
                (b >= 0) &&
                (b <= 255) &&
                numberp(s) &&
                (s >= 0) &&
                (s <= tail(vi))) {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(None, concat("Safety error in untyped ", ctx, ": unprovable kind/bounds in u8-vec-find"))
            }
        } else if al_truthy(xan_is_typed_vec_op_p(hd)) {
            cons(None, concat("Safety error in untyped ", ctx, ": unverified typed vector op ", hd.to_string()))
        } else if (fnmap.contains_key(hd) &&
            (!tsigs.contains_key(hd)) &&
            (!sopmap.contains_key(hd)) &&
            (!vmap.contains_key(hd))) {
            let fd = fnmap.get(hd);
            let want_n = xan_proper_list_len(al_at(fd, 1));
            if (!(alen == want_n)) {
                cons(None, concat("Safety error in untyped ", ctx, ": arity mismatch calling ", hd.to_string()))
            } else {
                xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            }
        } else {
            cons(
                None,
                concat("Safety error in untyped ", ctx, ": unverified or potentially trapping op (", hd.to_string(), " ...) requires type annotations")
            )
        }
    }
}

/// Audit all cond clauses under the untyped safety whitelist.
pub fn xan_untyped_safety_cond(cls: Val, bvars: Val, env: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_untyped_safety_list(head(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_cond(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
    }
}

/// Audit all case branch bodies under the untyped safety whitelist.
pub fn xan_untyped_safety_case(cls: Val, bvars: Val, env: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        xan_let_ok((r(xan_untyped_safety_list(tail(head(cls)), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_case(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
    }
}

/// Audit match :when guards and bodies under the untyped safety whitelist while tracking shadowed pattern variables.
pub fn xan_untyped_safety_match(cls: Val, bvars: Val, env: Val, tsigs: Val, vmap: Val, sopmap: Val, fnmap: Val, ctx: Val) -> Val {
    if cls.is_none() {
        cons(true, None)
    } else {
        let sr = xan_split_match_clause(head(cls));
        let pvars = xan_pat_var_list(al_at(sr, 1), vmap, None);
        let bv1 = xan_mod_bind_syms(pvars, bvars);
        let env1 = xan_del_syms(pvars, env);
        xan_let_ok((gr(
            if al_truthy(al_at(sr, 2)) {
                xan_untyped_safety_expr(al_at(sr, 3), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx)
            } else {
                cons(true, None)
            }
        ))(br(xan_untyped_safety_list(al_at(sr, 4), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx))), xan_untyped_safety_match(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
    }
}

/// Verify a law / bidi-law / verify-theorem
pub fn xan_vc_verify_law(law_form: Val, smap: Val, dmap: Val, vmap: Val, fnmap: Val, tsigs: Val, cg: Val, sopmap: Val, tmap: Val, norm_amap: Val) -> Val {
    let lnm = nth(1, law_form);
    let lvars = nth(2, law_form);
    let lhs = nth(3, law_form);
    let rhs = nth(4, law_form);
    if al_truthy(xan_k_check_poly_law(lvars, lhs, rhs)) {
        cons(true, cons(1, 1))
    } else {
        let pkinds = xan_repeat_kind(xan_proper_list_len(lvars), sym("int"), None);
        let st0 = xan_st_init();
        let pv = xan_vc_alloc_params(lvars, pkinds, 0, st0, HashMap::new(), None, None, None);
        let st1 = al_at(pv, 0);
        let env0 = al_at(pv, 1);
        let tctx = vec![tmap, norm_amap, None, HashMap::new(), HashMap::new()];
        let g0 = vec![smap, dmap, vmap, fnmap, tsigs, cg, None, al_at(pv, 2), None, None, 0, sopmap, tctx];
        xan_let_ok((sf(xan_vc_prove_pred(vec![sym("equal"), lhs, rhs], env0, st1, g0, concat("law ", lnm.to_string()))))(), cons(true, cons(al_at(sf, 6), al_at(sf, 7))))
    }
}

/// Build a list repeating a single semantic kind n times (for universally quantified law variables).
pub fn xan_repeat_kind(n: Val, k: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xan_repeat_kind(al_wrap((n - 1)), k, cons(k, acc))
    }
}

/// Return true if any element in a parameter-type list carries an explicit type annotation.
pub fn xan_has_any_nonnull_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (!head(xs).is_none()) {
        true
    } else {
        xan_has_any_nonnull_p(tail(xs))
    }
}

/// Bind a function's explicit type parameters to distinct opaque (tparam . sym) kinds for parametric verification.
pub fn xan_bind_fn_tparams(tps: Val, m: Val) -> Val {
    if tps.is_none() {
        m
    } else {
        xan_bind_fn_tparams(tail(tps), map_put(m, head(tps), cons(sym("tparam"), head(tps))))
    }
}

/// Resolve every parameter type annotation in a typed signature under a type-parameter binding map.
pub fn xan_typed_param_kinds_in(ptypes: Val, smap: Val, dmap: Val, tp_bind: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        cons(true, reverse(acc))
    } else {
        let k = xan_type_kind(head(ptypes), smap, dmap, tp_bind);
        if k.is_none() {
            cons(None, None)
        } else {
            xan_typed_param_kinds_in(tail(ptypes), smap, dmap, tp_bind, cons(k, acc))
        }
    }
}

/// Build typed signatures table for all fully-typed pure defuns (reject partially-typed signatures and pure future types!)
/// Build a typed signature vector for a defun; when allow-eff-p is true, also builds signatures for typed !e functions.
pub fn xan_try_build_tsig_core(d: Val, smap: Val, dmap: Val, recursion: Val, allow_eff_p: Val) -> Val {
    let nm = al_at(d, 0);
    let pnames = al_at(d, 1);
    let ptypes = al_at(d, 2);
    let ret_ty = al_at(d, 3);
    let cap_mode = al_at(d, 4);
    let reqs = al_at(d, 6);
    let ens = al_at(d, 7);
    let decs = al_at(d, 8);
    let fn_tps = al_at(d, 10);
    let fn_eps = al_at(d, 11);
    let has_c = ((!reqs.is_none()) || ((!ens.is_none()) || (!decs.is_none())));
    let has_t = if (!ret_ty.is_none()) {
        true
    } else {
        al_or(xan_has_any_nonnull_p(ptypes), || ((!fn_tps.is_none()) || (!fn_eps.is_none())))
    };
    if (((!al_truthy(allow_eff_p)) && al_eq(cap_mode, sym("effect"))) ||
        (!(al_truthy(has_c) || al_truthy(has_t)))) {
        cons(true, None)
    } else if (((!ret_ty.is_none()) &&
            al_truthy(xan_type_mentions_future_p(ret_ty, smap, dmap, HashMap::new()))) ||
        al_truthy(xan_type_list_mentions_future_p(ptypes, smap, dmap, HashMap::new()))) {
        cons(
            None,
            concat("Verification error in ", nm.to_string(), ": future / (future T) is impure concurrency and fails closed in pure verification")
        )
    } else {
        let tp_bind = (if fn_tps.is_none() { None } else { xan_bind_fn_tparams(fn_tps, HashMap::new()) });
        let ret_k = (if ret_ty.is_none() { None } else { xan_type_kind(ret_ty, smap, dmap, tp_bind) });
        let pkr = xan_typed_param_kinds_in(ptypes, smap, dmap, tp_bind, None);
        if (ret_k.is_none() || head(pkr).is_none()) {
            cons(
                None,
                concat("Verification error in ", nm.to_string(), ": cannot verify contract or partially-typed/unmodeled signature")
            )
        } else {
            let kind = recursion.get(nm);
            cons(
                true,
                vec![
                    pnames,
                    tail(pkr),
                    ret_k,
                    reqs,
                    ens,
                    decs,
                    (al_eq(kind, sym("self")) || al_eq(kind, sym("mutual"))),
                    al_eq(kind, sym("mutual")),
                    fn_tps,
                    ptypes,
                    ret_ty
                ]
            )
        }
    }
}

/// Build a typed signature vector for a pure defun, skipping effectful and untyped functions.
pub fn xan_try_build_tsig(d: Val, smap: Val, dmap: Val, recursion: Val) -> Val {
    xan_try_build_tsig_core(d, smap, dmap, recursion, None)
}

/// Build the verified typed-signature table for all fully-typed pure defuns, rejecting partially-typed signatures.
pub fn xan_build_tsigs(defuns: Val, smap: Val, dmap: Val, recursion: Val, tsigs: Val) -> Val {
    if defuns.is_none() {
        cons(true, tsigs)
    } else {
        let d = head(defuns);
        xan_let_ok((r(xan_try_build_tsig(d, smap, dmap, recursion)))(), {
            let tsigs1 = (if r.is_none() { tsigs } else { map_put(tsigs, al_at(d, 0), r) });
            xan_build_tsigs(tail(defuns), smap, dmap, recursion, tsigs1)
        })
    }
}

/// Audit all pure defuns for purity, caps, hygiene, typed bind/lambda, and match exhaustiveness (and validate typed bind/lambda in effectful bodies).
pub fn xan_audit_all_defuns(defuns: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, tmap: Val, norm_amap: Val) -> Val {
    if defuns.is_none() {
        cons(true, None)
    } else {
        let d = head(defuns);
        let nm = al_at(d, 0);
        let cap_mode = al_at(d, 4);
        let name = nm.to_string();
        let tctx = vec![
            tmap,
            norm_amap,
            xan_mod_bind_syms(al_at(d, 10), HashMap::new()),
            xan_mod_bind_syms(al_at(d, 11), HashMap::new())
        ];
        if al_eq(cap_mode, sym("effect")) {
            xan_let_ok((_er(xan_audit_eff_expr_list(al_at(d, 9), xan_mod_bind_syms(al_at(d, 1), HashMap::new()), tctx, name)))(), xan_audit_all_defuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, norm_amap))
        } else {
            let bnd = xan_mod_bind_syms(al_at(d, 1), HashMap::new());
            let reqs = al_at(d, 6);
            let ens = al_at(d, 7);
            let decs = al_at(d, 8);
            let empty = cons(true, None);
            xan_let_ok((r1(
                if reqs.is_none() {
                    empty
                } else {
                    xan_audit_expr_list(reqs, bnd, concat("requires of ", name), allowed, effects, dmap, smap, vmap, tctx)
                }
            ))(
                r2(
                    if ens.is_none() {
                        empty
                    } else {
                        xan_audit_expr_list(ens, map_put(bnd, sym("result"), true), concat("ensures of ", name), allowed, effects, dmap, smap, vmap, tctx)
                    }
                ),
                r3(
                    if decs.is_none() {
                        empty
                    } else {
                        xan_audit_expr_list(decs, bnd, concat("decreases of ", name), allowed, effects, dmap, smap, vmap, tctx)
                    }
                ),
                r4(xan_audit_expr_list(al_at(d, 9), bnd, name, allowed, effects, dmap, smap, vmap, tctx))
            ), xan_audit_all_defuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, norm_amap))
        }
    }
}

/// Audit all top-level law/bidi-law/verify-theorem forms for duplicate names, purity, and hygiene.
pub fn xan_audit_all_laws(laws: Val, allowed: Val, effects: Val, dmap: Val, smap: Val, vmap: Val, seen: Val, tmap: Val, norm_amap: Val) -> Val {
    if laws.is_none() {
        cons(true, None)
    } else {
        let f = head(laws);
        let name = nth(1, f);
        let lnm = name.to_string();
        let bnd = xan_mod_bind_syms(nth(2, f), HashMap::new());
        let tctx = vec![tmap, norm_amap, HashMap::new(), HashMap::new()];
        if seen.contains_key(name) {
            cons(None, concat("Duplicate law name '", lnm, "'"))
        } else {
            xan_let_ok((r1(xan_audit_expr(nth(3, f), bnd, concat("law ", lnm), allowed, effects, dmap, smap, vmap, tctx)))(r2(xan_audit_expr(nth(4, f), bnd, concat("law ", lnm), allowed, effects, dmap, smap, vmap, tctx))), xan_audit_all_laws(tail(laws), allowed, effects, dmap, smap, vmap, map_put(seen, name, true), tmap, norm_amap))
        }
    }
}

/// Verify every pure defun (full certifying VC verification for typed defuns; fail-closed whitelist for untyped).
pub fn xan_verify_all_defuns(defuns: Val, smap: Val, dmap: Val, vmap: Val, fnmap: Val, tsigs: Val, cg: Val, sopmap: Val, recursion: Val, tmap: Val, norm_amap: Val, specs: Val, vcs: Val, certs: Val) -> Val {
    if defuns.is_none() {
        cons(true, vec![specs, vcs, certs])
    } else {
        let d = head(defuns);
        let nm = al_at(d, 0);
        let cap_mode = al_at(d, 4);
        if al_eq(cap_mode, sym("effect")) {
            xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, norm_amap, specs, vcs, certs)
        } else if tsigs.contains_key(nm) {
            xan_let_ok((res(xan_vc_verify_typed_defun(d, tsigs.get(nm), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap)))(), xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, norm_amap, (if al_truthy(al_at(res, 0)) { al_wrap((specs + 1)) } else { specs }), al_wrap((vcs + al_at(res, 1))), al_wrap((certs + al_at(res, 2)))))
        } else {
            let known = recursion.get(nm);
            let outgoing = (if known.is_none() { cg.get(nm) } else { None });
            let direct_self = member(nm, outgoing);
            let next = if (outgoing.is_none() || al_truthy(direct_self)) {
                recursion
            } else {
                xan_cg_scan_root(nm, outgoing, cg, recursion)
            };
            let kind = (if known.is_none() { next.get(nm) } else { known });
            if (al_truthy(direct_self) || al_eq(kind, sym("self")) || al_eq(kind, sym("mutual"))) {
                cons(
                    None,
                    concat("Verification error in ", nm.to_string(), ": recursive untyped pure function is not supported (add type annotations and decreases/ADT measure)")
                )
            } else {
                let bvars = xan_mod_bind_syms(al_at(d, 1), HashMap::new());
                xan_let_ok((sr(xan_untyped_safety_list(al_at(d, 9), bvars, HashMap::new(), tsigs, vmap, sopmap, fnmap, nm.to_string())))(), xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, next, tmap, norm_amap, specs, vcs, certs))
            }
        }
    }
}

/// Verify every law, bidi-law, and verify-theorem via kernel polynomial equality or certifying LIA/CC VCs.
pub fn xan_verify_all_laws(laws: Val, smap: Val, dmap: Val, vmap: Val, fnmap: Val, tsigs: Val, cg: Val, sopmap: Val, tmap: Val, norm_amap: Val, lcnt: Val, vcs: Val, certs: Val) -> Val {
    if laws.is_none() {
        cons(true, vec![lcnt, vcs, certs])
    } else {
        xan_let_ok((vr(xan_vc_verify_law(head(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap)))(), xan_verify_all_laws(tail(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, al_wrap((lcnt + 1)), al_wrap((vcs + head(vr))), al_wrap((certs + tail(vr)))))
    }
}

/// Normalize one struct/defstruct form's parenthesized field list `(struct S ((f T) ...))` (as emitted by the
/// `newtype` macro) into the flat `(struct S (f T) ...)` shape, mirroring the compiler's field-list reader.
pub fn xan_norm_struct_form(f: Val) -> Val {
    if (pairp(f) &&
        (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        tail(tail(tail(f))).is_none()) {
        let f0 = head(tail(tail(f)));
        if (pairp(f0) && al_truthy(xan_proper_list_p(f0)) && pairp(head(f0))) {
            cons(head(f), cons(head(tail(f)), f0))
        } else {
            f
        }
    } else {
        f
    }
}

/// Apply xan-norm-struct-form to every top-level form and to every form directly inside a module body.
pub fn xan_norm_struct_forms(forms: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        reverse(acc)
    } else {
        let f = head(forms);
        xan_norm_struct_forms(tail(forms), cons(
            if (pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f)) && al_truthy(xan_proper_list_p(f))) {
                cons(sym("module"), cons(head(tail(f)), xan_norm_struct_forms(tail(tail(f)), None)))
            } else {
                xan_norm_struct_form(f)
            },
            acc
        ))
    }
}

/// Compiler match semantics: a bare top-level `else` clause head is the non-binding catch-all, so it is rewritten to
/// `_` once up front and every later pattern pass treats any remaining `else` as an ordinary binder.
pub fn xan_mnorm_clauses(cls: Val, racc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(racc))
    } else if (!pairp(cls)) {
        cons(true, xan_rev_append(racc, cls))
    } else if (pairp(head(cls)) &&
        symbolp(head(head(cls))) &&
        (!head(head(cls)).is_none()) &&
        (string_downcase(head(head(cls)).to_string()) == "else")) {
        xan_mnorm_clauses(tail(cls), cons(cons(sym("_"), tail(head(cls))), racc))
    } else {
        xan_mnorm_clauses(tail(cls), cons(head(cls), racc))
    }
}

/// Normalizes the clause heads of one `match`/`recv-match` form.
pub fn xan_mnorm_match_form(e: Val) -> Val {
    if al_eq(head(e), sym("recv-match")) {
        xan_let_ok((ncls(xan_mnorm_clauses(tail(e), None)))(), cons(true, cons(head(e), ncls)))
    } else if pairp(tail(e)) {
        xan_let_ok((ncls(xan_mnorm_clauses(tail(tail(e)), None)))(), cons(true, cons(head(e), cons(head(tail(e)), ncls))))
    } else {
        cons(true, e)
    }
}

/// Explicit-stack rewriter applying `xan-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
/// quoted data is left untouched. Returns `(t . expr)`.
pub fn xan_mnorm_eval(e: Val, kstk: Val) -> Val {
    if ((!pairp(e)) ||
        (!al_truthy(xan_proper_list_p(e))) ||
        al_eq(head(e), sym("quote")) ||
        al_eq(head(e), sym("__xa_vec_lit")) ||
        al_eq(head(e), sym("__xan_float")) ||
        al_eq(head(e), sym("quasiquote"))) {
        xan_mnorm_cont(cons(true, e), kstk)
    } else {
        let r = if (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match"))) {
            xan_mnorm_match_form(e)
        } else {
            cons(true, e)
        };
        if head(r).is_none() {
            r
        } else {
            xan_mnorm_eval(head(tail(r)), cons(vec![None, tail(tail(r))], kstk))
        }
    }
}

/// Continuation step of `xan-mnorm-eval` rebuilding normalized lists bottom-up.
pub fn xan_mnorm_cont(res: Val, kstk: Val) -> Val {
    if head(res).is_none() {
        res
    } else if kstk.is_none() {
        res
    } else {
        let fr = head(kstk);
        let done = cons(tail(res), al_at(fr, 0));
        let todo = al_at(fr, 1);
        if todo.is_none() {
            xan_mnorm_cont(cons(true, reverse(done)), tail(kstk))
        } else {
            xan_mnorm_eval(head(todo), cons(vec![done, tail(todo)], tail(kstk)))
        }
    }
}

/// Prepare & audit parsed AST forms -> (cons t (vec smap dmap vmap defuns fnmap laws tsigs cg sopmap recursion tmap norm-amap allowed effects)) | (cons nil err)
pub fn xan_prepare_forms(raw_forms: Val) -> Val {
    xan_let_ok((nforms(xan_mnorm_eval(xan_norm_struct_forms(raw_forms, None), None)))(
        flat(xan_flatten_modules(nforms)),
        forms(xan_expand_thread_forms(flat)),
        tav(xan_collect_type_arities(forms, HashMap::new(), HashMap::new(), None, HashMap::new())),
        norm_amap(xan_validate_and_norm_aliases(al_at(tav, 2), al_at(tav, 0), al_at(tav, 1))),
        dv(xan_collect_decls(forms, al_at(tav, 0), norm_amap, HashMap::new(), None, HashMap::new(), HashMap::new(), None, HashMap::new(), None, HashMap::new(), HashMap::new(), HashMap::new()))
    ), {
        let tmap = al_at(tav, 0);
        let smap = al_at(dv, 0);
        let snames = al_at(dv, 1);
        let dmap = al_at(dv, 2);
        let vmap = al_at(dv, 3);
        let defuns = al_at(dv, 4);
        let fnmap = al_at(dv, 5);
        let laws = al_at(dv, 6);
        let effects = al_at(dv, 7);
        let allowed = al_at(dv, 8);
        xan_let_ok((_a1(xan_audit_all_defuns(defuns, allowed, effects, dmap, smap, vmap, tmap, norm_amap)))(_a2(xan_audit_all_laws(laws, allowed, effects, dmap, smap, vmap, HashMap::new(), tmap, norm_amap))), {
            let cg = xan_build_cg(defuns, fnmap, HashMap::new());
            let recursion = xan_cg_scan_typed(defuns, cg, HashMap::new());
            xan_let_ok((tsigs(xan_build_tsigs(defuns, smap, dmap, recursion, HashMap::new())))(), cons(
                true,
                vec![
                    smap,
                    dmap,
                    vmap,
                    defuns,
                    fnmap,
                    laws,
                    tsigs,
                    cg,
                    xan_build_sopmap(snames, smap, HashMap::new()),
                    recursion,
                    tmap,
                    norm_amap,
                    allowed,
                    effects
                ]
            ))
        })
    })
}

/// Master Verification Entrypoint for parsed AST forms
/// Returns (cons t (vec defun-cnt spec-cnt law-cnt vc-cnt cert-cnt)) | (cons nil err-msg)
pub fn xan_verify_forms(raw_forms: Val) -> Val {
    xan_let_ok(p(xan_prepare_forms(raw_forms))(), {
        let smap = al_at(p, 0);
        let dmap = al_at(p, 1);
        let vmap = al_at(p, 2);
        let defuns = al_at(p, 3);
        let fnmap = al_at(p, 4);
        let laws = al_at(p, 5);
        let tsigs = al_at(p, 6);
        let cg = al_at(p, 7);
        let sopmap = al_at(p, 8);
        let tmap = al_at(p, 10);
        let norm_amap = al_at(p, 11);
        xan_let_ok((vd(xan_verify_all_defuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9), tmap, norm_amap, 0, 0, 0)))(vl(xan_verify_all_laws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, 0, 0, 0))), cons(
            true,
            vec![
                xan_proper_list_len(defuns),
                al_at(vd, 0),
                al_at(vl, 0),
                al_wrap((al_at(vd, 1) + al_at(vl, 1))),
                al_wrap((al_at(vd, 2) + al_at(vl, 2)))
            ]
        ))
    })
}

/// Parse an Alien source string with pure try-parse-lisp (failing closed on floats) and run full verification.
pub fn xan_verify_source(src: String) -> XanResPair {
    xan_let_ok(forms(xan_parse_lisp(src))(), xan_verify_forms(forms))
}

/// Kernel-Certified Optimizer Equivalence Verification (--equiv-orig <orig.aln> --file <opt.aln>)
/// Recursively normalize a list of subexpressions from fx ops to exact integer ring ops for equiv polynomial checking.
pub fn xan_strip_fx_poly_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xan_strip_fx_poly_list(tail(xs), cons(xan_strip_fx_poly(head(xs)), acc))
    }
}

/// Strip verified-safe fx+/fx-/fx*/fxshl into exact ring ops (+, -, *) for kernel polynomial equivalence fallback.
pub fn xan_strip_fx_poly(expr: Val) -> Val {
    if (numberp(expr) || symbolp(expr)) {
        expr
    } else if (pairp(expr) && al_truthy(xan_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        if (al_eq(hd, sym("+")) || al_eq(hd, sym("fx+"))) {
            cons(sym("+"), xan_strip_fx_poly_list(args, None))
        } else if (al_eq(hd, sym("-")) || al_eq(hd, sym("fx-"))) {
            cons(sym("-"), xan_strip_fx_poly_list(args, None))
        } else if (al_eq(hd, sym("*")) || al_eq(hd, sym("fx*"))) {
            cons(sym("*"), xan_strip_fx_poly_list(args, None))
        } else if (al_eq(hd, sym("fxshl")) &&
            (xan_proper_list_len(args) == 2) &&
            numberp(nth(1, args)) &&
            (nth(1, args) >= 0) &&
            (nth(1, args) <= 60)) {
            vec![sym("*"), xan_strip_fx_poly(nth(0, args)), xan_pow2_loop(nth(1, args), 1)]
        } else {
            expr
        }
    } else {
        expr
    }
}

/// Bind pnames2 into env2 using the exact symbolic (vid . kind) entries allocated for pnames1 in env1.
pub fn xan_vc_bind_alpha_params(pnames1: Val, pnames2: Val, env1: Val, env2: Val) -> Val {
    if (pnames1.is_none() || pnames2.is_none()) {
        env2
    } else {
        xan_vc_bind_alpha_params(tail(pnames1), tail(pnames2), env1, map_put(env2, head(pnames2), env1.get(head(pnames1))))
    }
}

/// Prove pointwise value equality across matching element/slot lists of (values ...) or (tuple ...) terms.
pub fn xan_vc_prove_val_eq_list(st: Val, ids1: Val, ks1: Val, ids2: Val, ks2: Val, g_eq: Val, smap: Val, dmap: Val, nm: Val, lam_depth: Val) -> Val {
    if (ids1.is_none() && ids2.is_none()) {
        cons(true, st)
    } else if (ids1.is_none() || ids2.is_none() || ks1.is_none() || ks2.is_none()) {
        cons(None, concat("Equivalence failed in ", nm.to_string(), ": compound value arity mismatch"))
    } else {
        xan_let_ok((s1(xan_vc_prove_val_eq(st, head(ids1), head(ks1), head(ids2), head(ks2), g_eq, smap, dmap, nm, None, lam_depth)))(), xan_vc_prove_val_eq_list(s1, tail(ids1), tail(ks1), tail(ids2), tail(ks2), g_eq, smap, dmap, nm, lam_depth))
    }
}

/// Prove certified semantic equality between two symbolic values (ints via LIA/poly, values/tuples componentwise, pure lambdas extensionally, decidable kinds via CC).
pub fn xan_vc_prove_val_eq(st: Val, id1: Val, k1: Val, id2: Val, k2: Val, g_eq: Val, smap: Val, dmap: Val, nm: Val, poly_ok: Val, lam_depth: Val) -> Val {
    let sk1 = xan_unwrap_single_val(xan_strip_utd(k1));
    let sk2 = xan_unwrap_single_val(xan_strip_utd(k2));
    if (al_eq(sk1, sym("int")) && al_eq(sk2, sym("int"))) {
        let eqr = xan_vc_prove_int_eq(st, id1, id2, concat("opt equivalence in ", nm.to_string()));
        if al_truthy(head(eqr)) {
            eqr
        } else if al_truthy(poly_ok) {
            cons(true, xan_st_bump_vc(st, 1, 1))
        } else {
            eqr
        }
    } else if (id1 == id2) {
        cons(true, xan_st_bump_vc(st, 1, 1))
    } else if ((al_truthy(xan_values_kind_p(sk1)) && al_truthy(xan_values_kind_p(sk2))) ||
        (al_truthy(xan_tuple_kind_p(sk1)) && al_truthy(xan_tuple_kind_p(sk2)))) {
        let tag = (if al_truthy(xan_values_kind_p(sk1)) { sym("values") } else { sym("tuple") });
        let d1 = (al_at(st, 1)).get(id1);
        let d2 = (al_at(st, 1)).get(id2);
        if (al_eq(al_at(d1, 0), sym("app")) &&
            al_eq(al_at(d1, 1), tag) &&
            al_eq(al_at(d2, 0), sym("app")) &&
            al_eq(al_at(d2, 1), tag) &&
            (xan_proper_list_len(al_at(d1, 2)) == xan_proper_list_len(al_at(d2, 2)))) {
            xan_vc_prove_val_eq_list(st, al_at(d1, 2), tail(sk1), al_at(d2, 2), tail(sk2), g_eq, smap, dmap, nm, lam_depth)
        } else if al_truthy(xan_kind_decidable_eq_p(sk1, smap, dmap, HashMap::new())) {
            let dr = xan_st_check_dead(xan_st_add_tne(st, id1, id2));
            if al_eq(head(dr), sym("dead")) {
                cons(true, xan_st_bump_vc(st, 1, 1))
            } else if al_eq(head(dr), sym("kernel-err")) {
                cons(None, tail(dr))
            } else {
                cons(
                    None,
                    concat("Equivalence failed in ", nm.to_string(), ": could not prove optimized value equals original")
                )
            }
        } else {
            cons(None, concat("Equivalence failed in ", nm.to_string(), ": unmodeled float/opaque equivalence"))
        }
    } else if (pairp(sk1) &&
        al_eq(head(sk1), sym("fn")) &&
        pairp(sk2) &&
        al_eq(head(sk2), sym("fn")) &&
        (lam_depth < 4)) {
        let d1 = (al_at(st, 1)).get(id1);
        let d2 = (al_at(st, 1)).get(id2);
        if (!(al_eq(al_at(d1, 0), sym("var")) &&
            (d1.len() >= 4) &&
            al_eq(al_at(d2, 0), sym("var")) &&
            (d2.len() >= 4))) {
            cons(
                None,
                concat("Equivalence failed in ", nm.to_string(), ": unmodeled opaque function equivalence")
            )
        } else {
            let l1 = al_at(d1, 3);
            let l2 = al_at(d2, 3);
            let pnames1 = al_at(l1, 0);
            let pkinds1 = al_at(l1, 1);
            let pguards1 = al_at(l1, 2);
            let has_ret1 = al_at(l1, 3);
            let final_rk1 = al_at(l1, 4);
            let body1 = al_at(l1, 5);
            let env1 = al_at(l1, 6);
            let pnames2 = al_at(l2, 0);
            let pkinds2 = al_at(l2, 1);
            let pguards2 = al_at(l2, 2);
            let has_ret2 = al_at(l2, 3);
            let final_rk2 = al_at(l2, 4);
            let body2 = al_at(l2, 5);
            let env2 = al_at(l2, 6);
            if (!((xan_proper_list_len(pnames1) == xan_proper_list_len(pnames2)) &&
                (pkinds1 == pkinds2) &&
                (pguards1 == pguards2) &&
                al_eq(has_ret1, has_ret2) &&
                (final_rk1 == final_rk2))) {
                cons(None, concat("Equivalence failed in ", nm.to_string(), ": lambda signature or guard mismatch"))
            } else {
                let st_in = xan_st_with_counts(st, 0, 0);
                let pv = xan_vc_alloc_params_g(pnames1, pkinds1, pguards1, 0, st_in, env1, None, None, true);
                let st_l = al_at(pv, 0);
                let lam_env1 = al_at(pv, 1);
                let lam_env2 = xan_vc_bind_alpha_params(pnames1, pnames2, lam_env1, env2);
                let g_lam = xan_ge_for_lambda(g_eq);
                xan_let_ok((brs1(xan_vc_eval_progn(body1, lam_env1, st_l, g_lam, final_rk1)))(er(xan_vc_check_equiv_brs1(brs1, body2, lam_env2, g_lam, final_rk1, has_ret1, smap, dmap, concat("lambda in ", nm.to_string()), None, al_wrap((lam_depth + 1)), 0, 0))), cons(true, xan_st_bump_vc(st, al_wrap((head(er) + 1)), al_wrap((tail(er) + 1)))))
            }
        }
    } else if al_truthy(xan_kind_decidable_eq_p(sk1, smap, dmap, HashMap::new())) {
        let dr = xan_st_check_dead(xan_st_add_tne(st, id1, id2));
        if al_eq(head(dr), sym("dead")) {
            cons(true, xan_st_bump_vc(st, 1, 1))
        } else if al_eq(head(dr), sym("kernel-err")) {
            cons(None, tail(dr))
        } else {
            cons(
                None,
                concat("Equivalence failed in ", nm.to_string(), ": could not prove optimized value equals original")
            )
        }
    } else {
        cons(None, concat("Equivalence failed in ", nm.to_string(), ": unmodeled float/opaque equivalence"))
    }
}

/// Verify each optimized exit branch matches an original exit branch's type, fix61 range, and certified value equality.
pub fn xan_vc_check_equiv_brs2(id1: Val, k1: Val, brs2: Val, g_eq: Val, ret_k: Val, ret_guarded_p: Val, smap: Val, dmap: Val, nm: Val, poly_ok: Val, lam_depth: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if brs2.is_none() {
        cons(true, cons(vc_acc, cert_acc))
    } else {
        let b2 = head(brs2);
        let id2 = al_at(b2, 0);
        let k2 = al_at(b2, 1);
        let st2 = al_at(b2, 2);
        if (!(al_truthy(xan_kind_guard_compat_p(k2, ret_k, None)) &&
            (al_truthy(xan_kind_compat_p(xan_strip_utd(k1), xan_strip_utd(k2))) ||
                al_truthy(xan_kind_compat_p(xan_strip_utd(k2), xan_strip_utd(k1)))))) {
            cons(None, concat("Equivalence failed in ", nm.to_string(), ": optimized branch type mismatch"))
        } else {
            xan_let_ok((st2b(xan_vc_check_ret_value(id2, k2, ret_k, ret_guarded_p, st2, concat("opt ", nm.to_string()))))(sf(xan_vc_prove_val_eq(st2b, id1, k1, id2, k2, g_eq, smap, dmap, nm, poly_ok, lam_depth))), xan_vc_check_equiv_brs2(id1, k1, tail(brs2), g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, al_wrap((vc_acc + al_at(sf, 6))), al_wrap((cert_acc + al_at(sf, 7)))))
        }
    }
}

/// For each original exit branch, symbolically run the optimized body in the same path state and prove value equality.
pub fn xan_vc_check_equiv_brs1(brs1: Val, body2: Val, env0: Val, g_eq: Val, ret_k: Val, ret_guarded_p: Val, smap: Val, dmap: Val, nm: Val, poly_ok: Val, lam_depth: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if brs1.is_none() {
        cons(true, cons(vc_acc, cert_acc))
    } else {
        let b1 = head(brs1);
        let id1 = al_at(b1, 0);
        let k1 = al_at(b1, 1);
        let st1 = al_at(b1, 2);
        xan_let_ok((rrng(xan_vc_check_ret_value(id1, k1, ret_k, ret_guarded_p, st1, concat("orig ", nm.to_string()))))(
            br2(xan_vc_eval_progn(body2, env0, rrng, g_eq, ret_k)),
            er(xan_vc_check_equiv_brs2(id1, k1, br2, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, 0, 0))
        ), xan_vc_check_equiv_brs1(tail(brs1), body2, env0, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))
    }
}

/// Prove behavioral equivalence between original and optimized function bodies across every narrowed requires entry pair.
pub fn xan_vc_prove_equiv_on_sts(body1: Val, body2: Val, req_ests: Val, g_eq: Val, ret_k: Val, ret_guarded_p: Val, smap: Val, dmap: Val, nm: Val, poly_ok: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if req_ests.is_none() {
        cons(true, cons(vc_acc, cert_acc))
    } else {
        let es = head(req_ests);
        let env1 = head(es);
        let st1 = tail(es);
        xan_let_ok((br1(xan_vc_eval_progn(body1, env1, st1, g_eq, ret_k)))(er(xan_vc_check_equiv_brs1(br1, body2, env1, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, 0, 0, 0))), xan_vc_prove_equiv_on_sts(body1, body2, tail(req_ests), g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))
    }
}

/// Set up shared symbolic parameters and deterministic uninterpreted callees to prove one rewritten defun equivalent.
pub fn xan_vc_prove_defun_equiv(d1: Val, d2: Val, sig: Val, smap: Val, dmap: Val, vmap: Val, fnmap: Val, tsigs: Val, cg: Val, sopmap: Val, tmap: Val, norm_amap: Val) -> Val {
    let nm = al_at(d1, 0);
    let pnames = al_at(sig, 0);
    let pkinds = al_at(sig, 1);
    let ret_k = al_at(sig, 2);
    let ret_guarded_p = (!al_truthy(xan_values_kind_p(ret_k)));
    let reqs = al_at(sig, 3);
    let body1 = al_at(d1, 9);
    let body2 = al_at(d2, 9);
    let fn_tps = al_at(d1, 10);
    let fn_eps = al_at(d1, 11);
    let poly_ok = if al_eq(ret_k, sym("int")) {
        if pairp(body1) {
            if tail(body1).is_none() {
                if pairp(body2) {
                    if tail(body2).is_none() {
                        xan_k_check_poly_law(pnames, xan_strip_fx_poly(head(body1)), xan_strip_fx_poly(head(body2)))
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
    let st0 = xan_st_init();
    let pv = xan_vc_alloc_params(pnames, pkinds, 0, st0, HashMap::new(), None, None, true);
    let st1 = al_at(pv, 0);
    let env0 = al_at(pv, 1);
    let pids = al_at(pv, 2);
    let adt_ps = al_at(pv, 3);
    let tp_bind = (if fn_tps.is_none() { None } else { xan_bind_fn_tparams(fn_tps, HashMap::new()) });
    let tctx = vec![
        tmap,
        norm_amap,
        tp_bind,
        xan_mod_bind_syms(fn_tps, HashMap::new()),
        xan_mod_bind_syms(fn_eps, HashMap::new())
    ];
    let g_ct = vec![smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 0, sopmap, tctx];
    let g_eq = vec![smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 4, sopmap, tctx];
    xan_let_ok((req_ests(xan_vc_assume_preds_ests(reqs, vec![cons(env0, st1)], g_ct)))(), if req_ests.is_none() {
        cons(
            None,
            concat("Equivalence error in ", nm.to_string(), ": requires precondition is unsatisfiable")
        )
    } else {
        xan_vc_prove_equiv_on_sts(body1, body2, req_ests, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, 0, 0)
    })
}

/// Verify and prove equivalence for a modified effect-polymorphic (!e) function whose original and optimized bodies are both pure.
pub fn xan_vc_prove_pure_eff_poly_equiv(d1: Val, d2: Val, p1: Val, p2: Val) -> Val {
    let nm = al_at(d1, 0);
    let smap = al_at(p1, 0);
    let dmap = al_at(p1, 1);
    let vmap = al_at(p1, 2);
    let fnmap1 = al_at(p1, 4);
    let tsigs1 = al_at(p1, 6);
    let cg1 = al_at(p1, 7);
    let sopmap = al_at(p1, 8);
    let rec1 = al_at(p1, 9);
    let tmap = al_at(p1, 10);
    let norm_amap = al_at(p1, 11);
    let allowed1 = al_at(p1, 12);
    let effects1 = al_at(p1, 13);
    let fnmap2 = al_at(p2, 4);
    let tsigs2 = al_at(p2, 6);
    let cg2 = al_at(p2, 7);
    let tmap2 = al_at(p2, 10);
    let norm_amap2 = al_at(p2, 11);
    let allowed2 = al_at(p2, 12);
    let effects2 = al_at(p2, 13);
    let bnd = xan_mod_bind_syms(al_at(d1, 1), HashMap::new());
    let tp_set = xan_mod_bind_syms(al_at(d1, 10), HashMap::new());
    let ep_set = xan_mod_bind_syms(al_at(d1, 11), HashMap::new());
    let tctx = vec![tmap, norm_amap, tp_set, ep_set];
    let tctx2 = vec![tmap2, norm_amap2, tp_set, ep_set];
    let name = nm.to_string();
    if (al_at(d1, 11)).is_none() {
        cons(
            None,
            concat("Equivalence failed in ", name, ": cannot prove equivalence of modified effectful function")
        )
    } else {
        xan_let_ok((sig(xan_try_build_tsig_core(d1, smap, dmap, rec1, true)))(), if sig.is_none() {
            cons(
                None,
                concat("Equivalence failed in ", name, ": cannot prove equivalence of modified untyped effectful function")
            )
        } else {
            xan_let_ok((_a1r(
                if (al_at(d1, 6)).is_none() {
                    cons(true, None)
                } else {
                    xan_audit_expr_list(al_at(d1, 6), bnd, concat("requires of ", name), allowed1, effects1, dmap, smap, vmap, tctx)
                }
            ))(
                _a1e(
                    if (al_at(d1, 7)).is_none() {
                        cons(true, None)
                    } else {
                        xan_audit_expr_list(al_at(d1, 7), map_put(bnd, sym("result"), true), concat("ensures of ", name), allowed1, effects1, dmap, smap, vmap, tctx)
                    }
                ),
                _a1d(
                    if (al_at(d1, 8)).is_none() {
                        cons(true, None)
                    } else {
                        xan_audit_expr_list(al_at(d1, 8), bnd, concat("decreases of ", name), allowed1, effects1, dmap, smap, vmap, tctx)
                    }
                ),
                _a1b(xan_audit_expr_list(al_at(d1, 9), bnd, name, allowed1, effects1, dmap, smap, vmap, tctx)),
                _a2b(xan_audit_expr_list(al_at(d2, 9), bnd, concat("opt ", name), allowed2, effects2, dmap, smap, vmap, tctx2)),
                _v1(xan_vc_verify_typed_defun(d1, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, norm_amap)),
                _v2(xan_vc_verify_typed_defun(d2, sig, smap, dmap, vmap, fnmap2, tsigs2, cg2, sopmap, tmap2, norm_amap2))
            ), xan_vc_prove_defun_equiv(d1, d2, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, norm_amap))
        })
    }
}

/// Verify that a function's name, parameters, types, capabilities, and contracts are unchanged by optimization.
pub fn xan_defun_sig_equal_p(d1: Val, d2: Val) -> Val {
    (
        al_eq(al_at(d1, 0), al_at(d2, 0)) &&
        (
            (al_at(d1, 1) == al_at(d2, 1)) &&
            (
                (al_at(d1, 2) == al_at(d2, 2)) &&
                (
                    (al_at(d1, 3) == al_at(d2, 3)) &&
                    (
                        al_eq(al_at(d1, 4), al_at(d2, 4)) &&
                        (
                            (al_at(d1, 5) == al_at(d2, 5)) &&
                            (
                                (al_at(d1, 6) == al_at(d2, 6)) &&
                                (
                                    (al_at(d1, 7) == al_at(d2, 7)) &&
                                    (
                                        (al_at(d1, 8) == al_at(d2, 8)) &&
                                        ((al_at(d1, 10) == al_at(d2, 10)) && (al_at(d1, 11) == al_at(d2, 11)))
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

/// Check signature invariance on every defun and prove semantic equivalence for every defun whose body changed.
pub fn xan_verify_opt_equiv_defuns(ds1: Val, ds2: Val, p1: Val, p2: Val, rw_cnt: Val, vc_acc: Val, cert_acc: Val) -> Val {
    if ds1.is_none() {
        cons(true, vec![rw_cnt, vc_acc, cert_acc])
    } else {
        let d1 = head(ds1);
        let d2 = head(ds2);
        let nm = al_at(d1, 0);
        if (!(al_truthy(xan_defun_sig_equal_p(d1, d2)))) {
            xan_err_cat("Equivalence failed: signature or contract changed for ", nm.to_string())
        } else if (al_at(d1, 9) == al_at(d2, 9)) {
            xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, rw_cnt, vc_acc, cert_acc)
        } else {
            let tsigs1 = al_at(p1, 6);
            let tsigs2 = al_at(p2, 6);
            if al_eq(al_at(d1, 4), sym("effect")) {
                xan_let_ok((eqr(xan_vc_prove_pure_eff_poly_equiv(d1, d2, p1, p2)))(), xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rw_cnt + 1)), al_wrap((vc_acc + head(eqr))), al_wrap((cert_acc + tail(eqr)))))
            } else if (!(tsigs1.contains_key(nm) && tsigs2.contains_key(nm))) {
                cons(
                    None,
                    concat("Equivalence failed in ", nm.to_string(), ": cannot prove equivalence of modified untyped function")
                )
            } else {
                xan_let_ok((eqr(xan_vc_prove_defun_equiv(d1, d2, tsigs1.get(nm), al_at(p1, 0), al_at(p1, 1), al_at(p1, 2), al_at(p1, 4), tsigs1, al_at(p1, 7), al_at(p1, 8), al_at(p1, 10), al_at(p1, 11))))(), xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rw_cnt + 1)), al_wrap((vc_acc + head(eqr))), al_wrap((cert_acc + tail(eqr)))))
            }
        }
    }
}

/// Verify all defuns and laws in a prepared program AST so all callees are proven total and contract-sound.
pub fn xan_verify_prepared_prog(p: Val) -> Val {
    let smap = al_at(p, 0);
    let dmap = al_at(p, 1);
    let vmap = al_at(p, 2);
    let defuns = al_at(p, 3);
    let fnmap = al_at(p, 4);
    let laws = al_at(p, 5);
    let tsigs = al_at(p, 6);
    let cg = al_at(p, 7);
    let sopmap = al_at(p, 8);
    let tmap = al_at(p, 10);
    let norm_amap = al_at(p, 11);
    xan_let_ok((vdr(xan_verify_all_defuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9), tmap, norm_amap, 0, 0, 0)))(), xan_verify_all_laws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, 0, 0, 0))
}

/// Master --equiv-orig driver: verify both original and optimized programs and certify equivalence of every rewrite.
pub fn xan_verify_opt_equiv(orig_src: String, opt_src: String) -> XanResPair {
    xan_let_ok(pr1(xan_parse_lisp(orig_src))(
        pr2(xan_parse_lisp(opt_src)),
        p1r(xan_prepare_forms(pr1)),
        p2r(xan_prepare_forms(pr2))
    ), {
        let p1 = p1r;
        let p2 = p2r;
        let ds1 = al_at(p1, 3);
        let ds2 = al_at(p2, 3);
        if (!(al_at(p1, 0) == al_at(p2, 0))) {
            cons(None, "Equivalence failed: struct definitions differ between original and optimized")
        } else if (!(al_at(p1, 1) == al_at(p2, 1))) {
            cons(None, "Equivalence failed: data definitions differ between original and optimized")
        } else if (!(al_at(p1, 5) == al_at(p2, 5))) {
            cons(None, "Equivalence failed: law definitions differ between original and optimized")
        } else if (!((al_at(p1, 10) == al_at(p2, 10)) && (al_at(p1, 11) == al_at(p2, 11)))) {
            cons(None, "Equivalence failed: type alias definitions differ between original and optimized")
        } else if (!(xan_proper_list_len(ds1) == xan_proper_list_len(ds2))) {
            cons(None, "Equivalence failed: defun count differs between original and optimized")
        } else {
            xan_let_ok(vp1(xan_verify_prepared_prog(p1))(
                vp2(xan_verify_prepared_prog(p2)),
                v(xan_verify_opt_equiv_defuns(ds1, ds2, p1, p2, 0, 0, 0))
            ), cons(true, vec![xan_proper_list_len(ds1), al_at(v, 0), al_at(v, 1), al_at(v, 2)]))
        }
    })
}

/// Print a [PASS]/[FAIL] self-test result line and return its boolean outcome.
// !caps: !io
pub fn xan_st_report(name: Val, pass: Val, detail: Val) -> Val {
    print(concat((if al_truthy(pass) { "[PASS] " } else { "[FAIL] " }), name, " -- ", detail));
    pass
}

/// Assert that every adversarial source program in a list is rejected by xan-verify-source.
pub fn xan_st_all_rejected(srcs: XanStrList, idx: i64) -> XanResPair {
    if srcs.is_none() {
        cons(true, idx)
    } else {
        let r = xan_verify_source(head(srcs));
        if head(r).is_none() {
            xan_st_all_rejected(tail(srcs), al_wrap((idx + 1)))
        } else {
            cons(None, concat("case #", idx.to_string(), " unexpectedly PASSED: ", head(srcs)))
        }
    }
}

/// Assert that the direct CG candidate shares the kernel's exact arithmetic and indexing.
// local
fn xan_st_direct_cg() -> bool {
    let big = 1152921504606846976;
    let h1 = cons(big, vec![cons(0, 1), cons(1, -2)]);
    let h2 = cons((1 - big), vec![cons(0, -1), cons(1, 2)]);
    let zero_sum = cons((0 - big), tail(h2));
    let hyps = vec![h1, xan_lin_const(0), h2];
    let cert = xan_s_quick_cg(hyps);
    if (!cert.is_none()) {
        if al_truthy(xan_k_check_refutation(hyps, None, None, HashMap::new(), cert, 0)) {
            if (xan_s_quick_cg(vec![h1, zero_sum])).is_none() {
                if (!(al_truthy(xan_k_check_refutation(vec![h1, xan_lin_const(0), zero_sum], None, None, HashMap::new(), cert, 0)))) {
                    xan_k_check_refutation(vec![xan_lin_const(big)], None, None, HashMap::new(), xan_s_quick_cg(vec![xan_lin_const(big)]), 0)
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

/// Exercise the solver's compact keys, exact fallback, and first-contradiction bank indexing.
// local
fn xan_st_solver_keys() -> bool {
    let vmax = xan_fx_max();
    let unit = tail(xan_lin_var(vmax));
    let nonunit = vec![cons(0, 1152921504606846976)];
    let mixed = vec![cons(0, -1), cons(1, 1)];
    let hyps = vec![xan_lin_var(0), xan_lin_const(7), xan_lin_const(8)];
    let first = xan_s_load_hyps(hyps, 0, HashMap::new(), None);
    if al_eq(xan_s_cs_key(unit), vmax) {
        if al_eq(xan_s_cs_opposite_key(vmax), xan_fx_min()) {
            if al_eq(xan_s_cs_opposite_key(xan_fx_min()), vmax) {
                if al_eq(xan_s_cs_key(tail(xan_lin_var(0))), 0) {
                    if al_eq(xan_s_cs_key(tail(xan_lin_var_c(0, -1))), -1) {
                        if (xan_s_cs_opposite_key(xan_s_cs_key(nonunit)) == vec![cons(0, -1152921504606846976)]) {
                            if (xan_s_cs_opposite_key(xan_s_cs_key(mixed)) == vec![cons(0, 1), cons(1, -1)]) {
                                if al_eq(head(first), 1) {
                                    if al_truthy(xan_k_check_refutation(hyps, None, None, HashMap::new(), vec![sym("cg"), None, head(first)], 0)) {
                                        xan_st_direct_cg()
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

/// Test 1: Independent Kernel Forgery Rejection (direct attacks on xan-k-check-*)
// !caps: !io
pub fn xan_st_kernel_forgeries() -> Val {
    let terms0 = map_put(map_put(map_put(HashMap::new(), 0, vec![sym("var"), "x", sym("int")]), 1, vec![sym("var"), "y", sym("int")]), 2, vec![sym("mul"), 0, 1]);
    let terms1 = map_put(map_put(map_put(map_put(terms0, 3, vec![sym("var"), "v", sym("i64vec")]), 4, vec![sym("app"), sym("vlen"), vec![3], sym("int")]), 5, vec![sym("app"), cons(sym("vset"), sym("i64vec")), vec![3, 0, 1], sym("i64vec")]), 6, vec![sym("app"), cons(sym("vref"), sym("i64vec")), vec![5, 0], sym("int")]);
    let h0 = xan_lin_var_c(0, -1);
    let h1 = xan_lin_var_c(1, -1);
    let h2 = xan_lin_add(xan_lin_var(0), xan_lin_const(-10));
    let hyps = vec![h0, h1, h2];
    let a1 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("comb"), vec![cons(0, -1), cons(2, -1)]]], 3], 0);
    let a2 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("comb"), vec![cons(0, 0)]]], 3], 0);
    let a3 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("comb"), vec![cons(99, 1)]]], 3], 0);
    let a4 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("div"), 0, 2]], 3], 0);
    let a5 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("div"), 0, 0]], 3], 0);
    let a6 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("div"), 0, -1]], 3], 0);
    let a7 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), None, 0], 0);
    let a8 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("mccormick"), 0, 0, 1]], 3], 0);
    let a9 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), vec![vec![sym("mul-sq"), 2]], 3], 0);
    let a10 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("split"), xan_lin_var(3), 0, vec![sym("cg"), None, 0], vec![sym("cg"), None, 0]], 0);
    let a11 = xan_k_check_refutation(hyps, vec![cons(0, 1)], None, terms1, vec![sym("teq-contra"), 0, 1, vec![sym("hyp")]], 0);
    let a12 = xan_k_check_teq(hyps, None, terms1, vec![
        sym("vec-ref-set-same"),
        vec![sym("refl"), 0],
        4,
        vec![sym("cg"), None, 0],
        vec![sym("cg"), None, 0]
    ], 6, 1, 0);
    let a13 = xan_k_check_poly_law(vec![sym("x"), sym("y")], vec![sym("+"), vec![sym("*"), sym("x"), sym("y")], 1], vec![sym("+"), vec![sym("*"), sym("x"), sym("y")], 2]);
    let a14 = xan_k_check_poly_law(vec![true], true, true);
    let a15 = xan_k_check_poly_law(vec![sym("x"), sym("x")], sym("x"), sym("x"));
    let a16 = xan_k_check_poly_law(vec![sym("x")], vec![sym("let"), vec![vec![sym("+"), 99]], vec![sym("+"), 1, 2]], 3);
    let a17 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), None, bigint("100000000000000000000")], 0);
    let a18 = xan_k_check_refutation(hyps, None, None, terms1, vec![sym("cg"), cons(vec![sym("div"), 0, 2], 99), 0], 0);
    let terms2 = map_put(map_put(map_put(map_put(terms1, 7, vec![sym("var"), "f", sym("float")]), 8, vec![sym("var"), "fv", sym("f32vec")]), 9, vec![sym("app"), cons(sym("vset"), sym("f32vec")), vec![8, 0, 7], sym("f32vec")]), 10, vec![sym("app"), cons(sym("vref"), sym("f32vec")), vec![9, 0], sym("float")]);
    let a19 = xan_k_check_teq(hyps, None, terms2, vec![sym("eq-from-lin"), vec![sym("cg"), None, 0], vec![sym("cg"), None, 0]], 0, 7, 0);
    let a20 = xan_k_check_teq(hyps, None, terms2, vec![
        sym("vec-ref-set-same"),
        vec![sym("refl"), 0],
        4,
        vec![sym("cg"), vec![vec![sym("comb"), vec![cons(0, 1)]]], 3],
        vec![sym("cg"), vec![vec![sym("comb"), vec![cons(0, 1)]]], 3]
    ], 10, 7, 0);
    let a21 = xan_k_check_refutation(None, None, vec![cons(0, 1)], terms1, vec![sym("teq-contra"), bigint("100000000000000000000"), 1, vec![sym("refl"), 1]], 0);
    let a22 = (!(xan_lin_coeff(vec![cons(0, 1)], bigint("100000000000000000000")) == 0));
    let a23 = (xan_lin_merge_coeffs(vec![cons(0, 1)], vec![cons(bigint("100000000000000000000"), 1)], None)).is_none();
    let h_odd1 = xan_lin_add(xan_lin_var_c(0, 2), xan_lin_const(-1));
    let h_odd2 = xan_lin_add(xan_lin_var_c(0, -2), xan_lin_const(1));
    let valid_cg = xan_k_check_refutation(vec![h_odd1, h_odd2], None, None, terms1, vec![
        sym("cg"),
        vec![
            vec![sym("div"), 0, 2],
            vec![sym("div"), 1, 2],
            vec![sym("comb"), vec![cons(2, 1), cons(3, 1)]]
        ],
        4
    ], 0);
    let valid_d3 = xan_k_check_poly_law(vec![sym("x"), sym("y")], vec![sym("*"), sym("y"), vec![sym("+"), sym("x"), vec![sym("*"), sym("x"), sym("x")]]], vec![sym("*"), vec![sym("+"), sym("x"), vec![sym("*"), sym("x"), sym("x")]], sym("y")]);
    let all_rej = if a1.is_none() {
        if a2.is_none() {
            if a3.is_none() {
                if a4.is_none() {
                    if a5.is_none() {
                        if a6.is_none() {
                            if a7.is_none() {
                                if a8.is_none() {
                                    if a9.is_none() {
                                        if a10.is_none() {
                                            if a11.is_none() {
                                                if a12.is_none() {
                                                    if a13.is_none() {
                                                        if a14.is_none() {
                                                            if a15.is_none() {
                                                                if a16.is_none() {
                                                                    if a17.is_none() {
                                                                        if a18.is_none() {
                                                                            if a19.is_none() {
                                                                                if a20.is_none() {
                                                                                    if a21.is_none() {
                                                                                        if a22.is_none() {
                                                                                            if a23.is_none() {
                                                                                                if al_truthy(valid_cg) {
                                                                                                    (if al_truthy(valid_d3) { xan_st_solver_keys() } else { None })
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
    };
    xan_st_report("kernel-forgeries-rejected", all_rej, if al_truthy(all_rej) {
        "rejected=23/23 valid_cg=t valid_deg3=t"
    } else {
        "a forged certificate was accepted or valid proof failed"
    })
}

/// Test 2: Contracts (clamp, abs, max2, half-nonneg, plet, vectors, lists, fdiv-neg, fxshl)
// !caps: !io
pub fn xan_st_contracts() -> Val {
    let src = concat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def abs-val ((x i64)) -> i64\n", "  (requires (> x -1152921504606846976))\n", "  (ensures (>= result 0))\n", "  (if (< x 0) (- 0 x) x))\n", "(def max2 ((a i64) (b i64)) -> i64\n", "  (ensures (and (>= result a) (>= result b)))\n", "  (if (>= a b) a b))\n", "(def half-nonneg ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 0))\n", "  (/ n 2))\n", "(def div-neg-const () -> i64\n", "  (ensures (and (= result -4) (= (mod 7 -2) -1)))\n", "  (/ 7 -2))\n", "(def plet-contract ((x i64)) -> i64\n", "  (requires (< x 1152921504606846975))\n", "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n", "  (let ((x 1) (y x)) (+ x y)))\n", "(def sum-empty ((v i64-vec)) -> i64\n", "  (requires (= (i64-vec-len v) 0))\n", "  (ensures (= result 0))\n", "  (i64-vec-sum v))\n", "(def u8-sum-ok ((v u8-vec)) -> i64\n", "  (ensures (>= result 0))\n", "  (u8-vec-sum v))\n", "(def fxshl-ok ((x i64)) -> i64\n", "  (requires (and (>= x -1000) (<= x 1000)))\n", "  (ensures (= result (* x 4)))\n", "  (fxshl x 2))\n", "(def make-len ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 33554432)))\n", "  (ensures (= result n))\n", "  (i64-vec-len (i64-vec-make n 7)))\n", "(def wide-vec-len () -> i64\n", "  (ensures (= result 1))\n", "  (i64-vec-len (i64-vec-set (i64-vec-make 1 9223372036854775807) 0 -9223372036854775808)))\n", "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n", "  (requires (and (>= i 0) (< i (i64-vec-len v)) (>= x -1000) (<= x 1000)))\n", "  (ensures (= result (i64-vec-len v)))\n", "  (i64-vec-len (i64-vec-set v i x)))\n", "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n", "  (requires (and (> (i64-vec-len v) 0) (>= x -1000) (<= x 1000)))\n", "  (ensures (= result x))\n", "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n", "(def list-nonneg ((xs (list i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (length xs))\n", "(def list-empty-len ((xs (list i64))) -> i64\n", "  (requires (null xs))\n", "  (ensures (= result 0))\n", "  (len xs))\n", "(def safe-div-mod ((a i64) (d i64)) -> i64\n", "  (requires (> d 0))\n", "  (ensures (and (>= result 0) (< result d)))\n", "  (mod a d))\n", "(def thread-arith ((x i64)) -> i64\n", "  (requires (and (>= x 0) (<= x 1000)))\n", "  (ensures (= result (+ (* x 2) 2)))\n", "  (->> x (+ 1) (* 2)))\n", "(def thread-hygiene ((__th_1 i64)) -> i64\n", "  (requires (and (>= __th_1 0) (<= __th_1 1000)))\n", "  (ensures (= result (+ __th_1 3)))\n", "  (->> __th_1 (+ 1) (+ 2)))\n", "(def thread-inline-ref ((x i64 (and (->> x (<= 0)) (<= x 1000)))) -> (i64 (->> result (<= 2)))\n", "  (->> x (+ 2)))\n", "(def vec-lit-let () -> i64 (ensures (= result 1)) (let ((v #(1 2))) 1))\n", "(def vec-lit-len () -> i64 (ensures (= result 2)) (len #(1 2)))\n", "(def vec-lit-form-len () -> i64 (ensures (= result 2)) (len (__xa_vec_lit 1 \"a\")))\n", "(def vec-lit-empty-len () -> i64 (ensures (= result 0)) (length #()))\n");
    let r = xan_verify_source(src);
    xan_st_report("contracts-lia-vec-div", head(r), if al_truthy(head(r)) {
        {
            let v = tail(r);
            concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " kernel_certs=", (al_at(v, 4)).to_string())
        }
    } else {
        tail(r)
    })
}

/// Test 3: ADTs, Structural Induction, Recursive Decreases, Non-Linear McCormick & Lex Decreases
// !caps: !io
pub fn xan_st_rec_adt() -> Val {
    let src = concat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (ensures (and (>= result -1000000) (<= result 1000000)))\n", "  (match e\n", "    ((Lit n) (if (< n -1000000) -1000000 (if (> n 1000000) 1000000 n)))\n", "    ((Add a b) (let ((s (+ (eval-expr a) (eval-expr b))))\n", "                 (if (< s -1000000) -1000000 (if (> s 1000000) 1000000 s))))))\n", "(def size-expr ((e Expr)) -> i64\n", "  (ensures (and (>= result 1) (<= result 1000000)))\n", "  (match e\n", "    ((Lit _) 1)\n", "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b)))))\n", "                 (if (> s 1000000) 1000000 s)))))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e ((Lit _) 1) (t 0)))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e ((Add _ _) 1) (else 0)))\n", "(def sum-to ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 1000000)))\n", "  (decreases n)\n", "  (ensures (and (>= result 0) (<= result (* n 1000000))))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def double-down ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 1000000000)))\n", "  (decreases n)\n", "  (ensures (= result (* 2 n)))\n", "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n", "(def fact ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 20)))\n", "  (decreases n)\n", "  (ensures (and (>= result 1) (<= result 1000000000)))\n", "  (if (<= n 0) 1 (let ((p (* n (fact (- n 1))))) (if (> p 1000000000) 1000000000 p))))\n", "(def lex-down ((m i64) (n i64)) -> i64\n", "  (requires (and (>= m 0) (>= n 0)))\n", "  (decreases m n)\n", "  (ensures (>= result 0))\n", "  (if (= m 0)\n", "    (if (= n 0) 0 (lex-down 0 (- n 1)))\n", "    (if (= n 0) (lex-down (- m 1) 5) (lex-down m (- n 1)))))\n", "(def sq-nonneg ((x i64)) -> i64\n", "  (requires (and (>= x -100000000) (<= x 100000000)))\n", "  (ensures (>= result 0))\n", "  (* x x))\n", "(data Nat (Z) (S (n Nat)))\n", "(def nat-lex ((a Nat) (b Nat)) -> i64\n", "  (ensures (and (>= result 0) (<= result 1000000)))\n", "  (match a\n", "    (Z (match b (Z 0) ((S b1) (let ((r (+ 1 (nat-lex (Z) b1)))) (if (> r 1000000) 1000000 r)))))\n", "    ((S a1) (let ((r (+ 1 (nat-lex a1 (S b))))) (if (> r 1000000) 1000000 r)))))\n", "(def nl-rsum14 ((v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64)\n", "                (v8 i64) (v9 i64) (v10 i64) (v11 i64) (v12 i64) (v13 i64) (v14 i64)) -> i64\n", "  (requires (and (>= v1 0) (>= v2 0) (>= v3 0) (>= v4 0) (>= v5 0) (>= v6 0) (>= v7 0)\n", "                 (>= v8 0) (>= v9 0) (>= v10 0) (>= v11 0) (>= v12 0) (>= v13 0) (>= v14 0)\n", "                 (<= (+ v1 (+ v2 (+ v3 (+ v4 (+ v5 (+ v6 (+ v7 (+ v8 (+ v9 (+ v10 (+ v11 (+ v12 (+ v13 v14))))))))))))) 5)))\n", "  (ensures (<= (* v1 v2) 25))\n", "  (* v1 v2))\n");
    let r = xan_verify_source(src);
    let bad_recs = vec![
        "(def buggy-rec ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))",
        "(def no-dec ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (no-dec (- n 1))))",
        "(def bad-lex ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (>= result 0)) (if (= m 0) 0 (bad-lex m (+ n 1))))",
        "(def mut-a ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-b (- n 1)))) (def mut-b ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-a (- n 1))))",
        "(def mut-nc-a ((n i64)) -> i64 (mut-nc-b n)) (def mut-nc-b ((n i64)) -> i64 (mut-nc-a n))",
        "(data PN (PZ) (PS (n PN))) (def ping-pong ((a PN) (b PN)) -> i64 (ensures (= result 0)) (match a ((PS a1) (ping-pong a1 (PS b))) (PZ (match b ((PS b1) (ping-pong (PS a) b1)) (PZ 0)))))",
        "(def lex-leak ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (= result 999)) (if (= m 0) 999 (progn (lex-leak (- m 1) 5) 0)))",
        "(def self-req ((n i64)) -> i64 (requires (= (self-req n) 999)) (decreases n) (ensures (= result 999)) (if (= n 0) 0 (self-req (- n 1))))",
        "(def self-ens ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (and (>= result 0) (= (self-ens n) result))) (if (= n 0) 0 (self-ens (- n 1))))",
        "(def recf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (recf (- n 1)))) (law recf (n) (recf n) 0)"
    ];
    let br = xan_st_all_rejected(bad_recs, 0);
    let ok = (if al_truthy(head(r)) { head(br) } else { None });
    xan_st_report("adt-rec-decreases-nonlinear", ok, (if al_truthy(ok) { {
        let v = tail(r);
        concat("specs=", (al_at(v, 1)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " kernel_certs=", (al_at(v, 4)).to_string(), " bad_rec_rejected=", tail(br).to_string())
    } } else { (if head(r).is_none() { tail(r) } else { tail(br) }) }))
}

/// A diamond into a singleton recursive component must keep its callers
/// acyclic. A cycle closed through a contract must still be rejected.
// !caps: !io
pub fn xan_st_call_graph() -> Val {
    let diamond = xan_verify_source(concat("(def entry ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (if (= n 0) (left n) (right n)))\n", "(def right ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n", "(def left ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n", "(def leaf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (= result 0)) (if (= n 0) 0 (leaf (- n 1))))"));
    let mutual = xan_verify_source(concat("(def entry ((n i64)) -> i64 (requires (= (middle n) n)) n)\n", "(def leaf ((n i64)) -> i64 (entry n))\n", "(def middle ((n i64)) -> i64 (leaf n))"));
    let self_ = xan_verify_source("(def entry ((n i64)) -> i64 (decreases n) (ensures (= (entry n) result)) n)");
    let untyped = xan_verify_source("(def first (n) (second n)) (def second (n) (first n))");
    let direct = xan_verify_source("(def direct (n) (progn (next n) (direct n))) (def next (n) (leaf n)) (def leaf (n) n)");
    let ok = if al_truthy(head(diamond)) {
        if (tail(diamond) == vec![4, 4, 0, 45, 32]) {
            if (!al_truthy(head(mutual))) {
                if al_truthy(xan_str_contains_p(tail(mutual), "in entry: mutually recursive typed function")) {
                    if (!al_truthy(head(self_))) {
                        if al_truthy(xan_str_contains_p(tail(self_), "inside requires/ensures/decreases")) {
                            if (!al_truthy(head(untyped))) {
                                if al_truthy(xan_str_contains_p(tail(untyped), "in first: recursive untyped pure function")) {
                                    if (!al_truthy(head(direct))) {
                                        xan_str_contains_p(tail(direct), "in direct: recursive untyped pure function")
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
    xan_st_report("call-graph-recursion", ok, if al_truthy(ok) {
        "diamond certified and typed contract cycles and untyped cycles rejected"
    } else {
        concat("diamond=", diamond.to_string(), " mutual=", mutual.to_string(), " self=", self_.to_string(), " untyped=", untyped.to_string(), " direct=", direct.to_string())
    })
}

/// Test 4: Modules, Generics, Inline Refinements, Laws, Guards, Or-Pats, Hygiene
// !caps: !io
pub fn xan_st_modules_laws_parity() -> Val {
    let src = concat("(module math\n", "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n", "  (struct (Box a) (val a))\n", "  (def add-pos ((a i64 (and (> a 0) (< a 1000000000))) (b i64 (and (> b 0) (< b 1000000000)))) -> (i64 (> result 0))\n", "    (+ a b))\n", "  (def box-id ((b (Box i64))) -> (Box i64)\n", "    (make-Box (Box-val b)))\n", "  (law add-zero (x) (+ x 0) x)\n", "  (law factor-dist (a b c) (+ (* a b) (* a c)) (* a (+ b c)))\n", "  (law sq-expand (x) (* (+ x 1) (+ x 1)) (+ (* x x) (+ (* 2 x) 1)))\n", "  (law deg3-comm (x y) (* y (+ x (* x x))) (* (+ x (* x x)) y))\n", "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n", "(module other (verify-theorem add-zero (x) (+ x 0) x))\n", "(module a__b\n", "  (export SBox make-SBox SBox-x mk-sbox OptD NoneD SomeD optd-or Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v)\n", "  (struct SBox (x i64))\n", "  (struct Sdu__t (v i64))\n", "  (data OptD (NoneD) (SomeD (v i64)))\n", "  (data Ddu (x__y (v i64)) (zdu))\n", "  (def mk-sbox ((v i64 (> v 0))) -> (SBox (> (SBox-x result) 0)) (make-SBox v))\n", "  (def optd-or ((o OptD) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "    (match o (NoneD d) ((SomeD n) (if (> n 0) n 0)))))\n", "(import a__b :only (OptD NoneD SomeD Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v))\n", "(def use-optd ((o OptD)) -> (i64 (>= result 0))\n", "  (match o (NoneD 0) ((SomeD n) (if (> n -1152921504606846976) (if (>= n 0) n (- 0 n)) 0))))\n", "(def use-dunder-var ((d Ddu)) -> i64\n", "  (ensures (>= result 0))\n", "  (match d ((x__y v) (if (>= v 0) v 0)) (zdu 0)))\n", "(def use-dunder-st ((v i64 (> v 0))) -> (Sdu__t (> (Sdu__t-v result) 0)) (make-Sdu__t v))\n", "(module m_\n", "  (export Ts make-Ts Ts-x)\n", "  (struct Ts (x i64)))\n", "(import m_ :only (Ts make-Ts Ts-x))\n", "(def use-m-us ((v i64 (> v 0))) -> (Ts (> (Ts-x result) 0)) (make-Ts v))\n", "(def list-cons-ok () -> (list i64)\n", "  (ensures (= (len result) 2))\n", "  (cons 1 (cons 2 nil)))\n", "(module app\n", "  (import math :as m :only (add-pos))\n", "  (export bumped bumped-th)\n", "  (def inc1 ((x i64 (and (>= x 0) (< x 999999999)))) -> (i64 (>= result 1)) (+ x 1))\n", "  (def bumped ((x i64 (and (> x 0) (< x 999999999)))) -> (i64 (>= result 2))\n", "    (m/add-pos x 1))\n", "  (def bumped-th ((x i64 (and (> x 0) (< x 999999998)))) -> (i64 (>= result 3))\n", "    (->> x inc1 (m/add-pos 1))))\n", "(law thread-law (x) (->> x (+ 1) (* 2)) (+ (* 2 x) 2))\n", "(import math)\n", "(import app :only (bumped))\n", "(def io-logger ((msg str)) -> i64 (!io !fs-ro) (print msg) 0)\n", "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "  (match o (None d) ((Some n) :when (> n 0) n) ((Some _) 0)))\n", "(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))\n", "  (match opt\n", "    (None 0)\n", "    ((Some (Ok n)) :when (and (> n 10) (< n 1000000)) (* n 2))\n", "    ((Some (Ok n)) :when (> n 0) n)\n", "    ((Some (Ok _)) 0)\n", "    ((Some (Err _msg)) 0)))\n", "(def nested-res ((flag bool) (x i64)) -> (Option (Result i64 str))\n", "  (if flag (Some (Ok x)) (None)))\n", "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n", "  (match x (v :when (and (> v 10) (< v 1000000)) (* v 2)) (v :when (> v 0) v) (_ 0)))\n", "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n", "  (match x ((or 1 2) :when (> x 0) (+ x 10)) (_ 1)))\n", "(def caller-bumped ((n i64 (and (> n 0) (< n 999999999)))) -> (i64 (>= result 2)) (bumped n))\n", "(struct Point (x i64) (y i64))\n", "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0)) (make-Point x 0))\n", "(def raw-i64-ok () -> Point (make-Point (+ 1152921504606846975 10) 0))\n", "(def req-only ((x i64 (> x 0))) -> i64 x)\n", "(def list-ne ((xs list)) -> (list (not (null result))) (requires (not (null xs))) xs)\n", "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n", "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n", "  (ensures (= result (i32-vec-len a)))\n", "  (i32-vec-len (i32-vec-add a b)))\n", "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n", "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n", "  (ensures (and (>= result -1) (< result (u8-vec-len v))))\n", "  (u8-vec-find v 65 s))\n", "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n", "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n", "  (ensures (= result (f32-vec-len a)))\n", "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n", "(def req-pos ((x i64)) -> i64 (requires (and (> x 0) (< x 1000000000))) (ensures (>= result 2)) (+ x 1))\n", "(def use-req-let ((a i64) (b i64)) -> i64\n", "  (requires (and (> a 0) (< a 1000000000) (> b 0) (< b 1000000000))) (ensures (>= result 4))\n", "  (let ((p (req-pos a)) (q (req-pos b))) (+ p q)))\n", "(def use-req-contract ((a i64)) -> i64\n", "  (ensures (= result (if (and (> a 0) (< a 1000000000)) (req-pos a) 1)))\n", "  (if (and (> a 0) (< a 1000000000)) (req-pos a) 1))\n", "(def res-inc ((result i64)) -> i64 (requires (and (>= result 0) (< result 1000000000))) (ensures (>= result 1)) (+ result 1))\n", "(def cond-else ((else bool)) -> i64 (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n", "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n", "(def hy-local ((x-y i64)) -> i64 (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n", "(def hy-contract ((a-b i64)) -> i64 (ensures (let ((a_b 16)) (= result a-b))) a-b)\n", "(def match-or ((x i64)) -> i64 (ensures (or (= result 10) (= result 0))) (match x ((or 1 2) 10) (_ 0)))\n", "(def mb ((x i64)) -> i64 (ensures (>= result 0)) (match (< x 1) (nil 0) (t 1)))\n", "(def bool-truthy-ok ((b bool)) -> i64 (ensures (or (= result 0) (= result 1))) (if b 1 0))\n", "(def bool-ret-ok ((x i64)) -> bool (ensures (or (eq result t) (eq result nil))) (< x 1))\n");
    let r = xan_verify_source(src);
    xan_st_report("modules-generics-laws-parity", head(r), if al_truthy(head(r)) {
        {
            let v = tail(r);
            concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " laws=", (al_at(v, 2)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " kernel_certs=", (al_at(v, 4)).to_string())
        }
    } else {
        tail(r)
    })
}

/// Test 5: Pure Integer Gaps (CG cuts + Branch-and-Bound) & SAT Non-False-Pass
// !caps: !io
pub fn xan_st_int_gaps() -> Val {
    let ok_src = concat("(def odd-eq-even ((x i64)) -> i64\n", "  (ensures (= result 0))\n", "  (if (= (* 2 x) 1) (/ 1 0) 0))\n", "(def diamond-gap ((x i64) (y i64)) -> i64\n", "  (ensures (= result 0))\n", "  (if (and (= (+ x y) 1) (= (- x y) 0)) 999 0))\n", "(def squeeze-int ((x i64)) -> i64\n", "  (requires (and (>= (* 2 x) 3) (<= (* 2 x) 4)))\n", "  (ensures (= result 2))\n", "  x)\n");
    let bad_sat = vec![
        "(def sat-bad ((x i64) (y i64)) -> i64 (requires (and (= (+ (* 2 x) (* 3 y)) 5) (>= x 1) (>= y 1))) (ensures (= result 999)) 0)",
        "(def false-clamp ((x i64) (lo i64) (hi i64)) -> i64 (ensures (and (>= result lo) (<= result hi))) (if (< x lo) lo (if (> x hi) hi x)))",
        "(def false-law-test ((x i64)) -> i64 x) (law bad-add (x) (+ x 1) (+ x 2))",
        "(law bad-dist (a b c) (* a (+ b c)) (+ (* a b) c))",
        "(def vacuous-req ((x i64)) -> i64 (requires (and (> x 0) (< x 0))) (ensures (= result 999)) (/ 1 0))",
        "(def vacuous-gap ((x i64)) -> i64 (requires (= (* 2 x) 1)) (ensures (= result 999)) 0)"
    ];
    let r1 = xan_verify_source(ok_src);
    let r2 = xan_st_all_rejected(bad_sat, 0);
    let pass = (if al_truthy(head(r1)) { head(r2) } else { None });
    xan_st_report("integer-cg-bnb-and-sat", pass, (if al_truthy(pass) { concat("int_gap_specs=", (al_at(tail(r1), 1)).to_string(), " sat_rejected=", tail(r2).to_string()) } else { (if head(r1).is_none() { tail(r1) } else { tail(r2) }) }))
}

/// Test 6: Hardening Fail-Closed Suite (60+ adversarial rejection cases matching xa_lean)
// !caps: !io
pub fn xan_st_hardening() -> Val {
    let reject_srcs = vec![
        "(defun bad-ens (x) (ensures (= result x)) x)",
        "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
        "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
        "(def bad-req-untyped (x) (requires (> x 0)) x)",
        "(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
        "(def mod0 ((x i64)) -> i64 (mod x 0))",
        "(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
        "(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
        "(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
        "(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
        "(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
        "(def bad-order ((s str)) -> str (requires (<= s s)) s)",
        "(def bad-measure ((s str)) -> str (decreases s) s)",
        "(data bad-data (cons (a i64) (b i64)))",
        "(def bad-truth (t) t)",
        "(def bad-default () (cond (else 0)))",
        "(def + ((x i64) (y i64)) -> i64 x)",
        "(def local-call (+ x) (+ x 1))",
        "(def local-let (x) (let ((+ x)) (+ x 1)))",
        "(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
        "(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
        "(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
        "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
        "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
        "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
        "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
        "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
        "(def fx-overflow ((x i64)) -> i64 (requires (= x 1152921504606846975)) (ensures (> result 0)) (fx+ x 1))",
        "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
        "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
        "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
        "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
        "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
        "(def bad-iv-ret ((v i64-vec)) -> i64 (requires (> (i64-vec-len v) 0)) (i64-vec-ref v 0))",
        "(def bad-iv-sum ((v i64-vec)) -> i64 (requires (= (i64-vec-len v) 1)) (i64-vec-sum v))",
        "(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
        "(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
        "(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
        "(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
        "(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
        "(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
        "(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
        "(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
        "(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
        "(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
        "(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
        "(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
        "(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
        "(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
        "(def bad-bool-eq-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
        "(def bad-bool-eq-t ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
        "(def bad-bool-eq-t2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-eq-g ((x bool)) -> i64 (bad-bool-eq-t2 x))",
        "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
        "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
        "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
        "(def bad-bool-and-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
        "(def bad-bool-or-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
        "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
        "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
        "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
        "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
        "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
        "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
        "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
        "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
        "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-else ((x Opt4)) -> i64 (match x ((or None4 else) 1)))",
        "(data (NOpt a) (NNone) (NSome (v a))) (data (NRes o e) (NOk (v o)) (NErr (m e))) (def bad-nested-adt ((x (NOpt (NRes i64 str)))) -> i64 (match x (NNone 0) ((NSome (NOk n)) n)))",
        "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
        "(def bad-io-ens ((x i64)) -> i64 !io (ensures (> result 0)) 1)",
        "(def bad-pure ((x i64)) -> i64 !pure x)",
        "(def bad-cap ((x i64)) -> i64 !bogus x)",
        "(def bad-bang-ty ((x !i64)) -> i64 x)",
        "(def bad-unknown-ty ((x BogusTy)) -> i64 0)",
        "(def bad-dup-let ((x i64)) -> i64 (let ((a 1) (a 2)) a))",
        "(def bad-dup-parlet ((x i64)) -> i64 (par-let ((a 1) (a 2)) a))",
        "(def bad-bare-special () if)",
        "(def eff (x) !io (print x)) (def leak-fn () eff)",
        "(def leak-bi () sys-exec)",
        "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
        "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
        "(struct CycA (b CycB)) (struct CycB (a CycA))",
        "(module ../evil (defun f (x) x))",
        "(module a (export ghost) (defun x () 1))",
        "(module a (import a) (defun x () 1))",
        "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
        "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
        "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
        "(module a (export f) (defun f () 1)) (def g () (a/f))",
        "(def flt-eq ((x f64)) -> bool (ensures result) (equal x x))",
        "(def flt-disj () -> i64 (ensures (= result 0)) (if (equal 1.0 1.00) 999 0))",
        "(def flt-neg0 () -> i64 (ensures (= result 0)) (if (equal -0.0 0.0) 999 0))",
        "(struct FBox (x f64)) (def fbox-eq ((b FBox)) -> bool (ensures result) (equal b b))",
        "(def f32-round () -> i64 (ensures (= result 0)) (if (equal (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777216) 0) (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777217) 0)) 0 1))",
        "(def f32-bridge ((x i64)) -> i64 (requires (= x 16777217)) (ensures (= result 0)) (let ((v (f32-vec-set (f32-vec-make 1 0.0) 0 x))) (if (equal (f32-vec-ref v 0) 16777217.0) 0 1)))",
        "(def helper ((x i64)) -> i64 (ensures (= result 42)) 42) (def evil ((helper i64)) -> i64 (ensures (= result 42)) (helper 0))",
        "(def helper ((x i64)) -> i64 (+ x 1)) (law bad-shadow (helper) (helper 0) 1)",
        "(def sdiv ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (/ x y)) (def evil-div () (sdiv 10 0))",
        "(def need-b ((b bool)) -> i64 (ensures (or (= result 1) (= result 2))) (match b (nil 1) (t 2))) (def evil-b () (need-b 42))",
        "(data NatT (ZT) (ST (n NatT))) (def bad-nt ((x NatT)) -> i64 (match x ((ST t) 1) (ZT 0)))",
        "(def need-il ((xs (list i64))) -> i64 (len xs)) (def pass-raw ((xs list)) -> i64 (need-il xs))",
        "(def trick-shadow (x) (let ((v (i64-vec-make 5 0))) (match x (v (i64-vec-ref v 0)))))",
        "(def trick-kind () (let ((v (u8-vec-make 5 0))) (i64-vec-ref v 0)))",
        "(def trick-fx (x) (fx* x x))",
        "(def trick-f64v () (f64-vec-axpy nil nil nil))",
        "(def trick-bind (x) (let ((v (i64-vec-make 5 0))) (bind (v) (values x) (i64-vec-ref v 0))))",
        "(def bad-vlen-arity ((v i64-vec)) -> i64 (i64-vec-len v 1))",
        "(def evil-nan ((fv f32-vec) (xs (list i64))) -> i64 (requires (> (len fv) 0)) (ensures (= result 0)) (let ((l1 (cons (f32-vec-ref fv 0) xs)) (l2 (cons (f32-vec-ref fv 0) xs))) (if (equal l1 l2) 0 1)))",
        "(def pass-raw-cons ((xs list)) -> (list i64) (cons 1 xs))",
        "(def evil-length ((v i64-vec)) -> i64 (requires (= (len v) 5)) (ensures (= result 5)) (length v))",
        "(def evil-len-oob ((v i64-vec)) -> i64 (requires (= (len v) 5)) (i64-vec-ref v (- 9 (length v))))",
        "(module a__b (export Opt None Some) (data Opt (None) (Some (v i64)))) (import a__b) (def evil ((x Opt)) -> i64 (ensures (= result 999)) (match x (None 999) ((Some v) 0)))",
        "(struct PointC (x i64)) (def PointC-x ((p PointC)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 0)) (PointC-x (make-PointC 0)))",
        "(struct PointU (x i64)) (def PointU-with-x ((p PointU) (v i64)) -> PointU (make-PointU 999)) (def evil () -> i64 (ensures (= result 5)) (PointU-x (PointU-with-x (make-PointU 0) 5)))",
        "(struct PointM (x i64)) (def make-PointM ((x i64)) -> i64 999) (def evil () -> i64 (ensures (= result 0)) (PointM-x (make-PointM 0)))",
        "(data OptC (NoneC) (SomeC (v i64))) (def SomeC ((x i64)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 5)) (match (SomeC 5) (NoneC 0) ((SomeC v) v)))",
        "(def bad-at () (at (u8-vec-make 2 7) 99))",
        "(def bad-put () (put (u8-vec-make 2 7) 0 999))",
        "(def bad-vref () (vec-ref (vec 1) 99))",
        "(law bad-trailing (x) (+ x 0) x extra)",
        "(module m (verify-theorem bad-trailing (x) (+ x 0) x extra))",
        "(module m (bidi-law bad-tail () 1 1 . extra))",
        "(module m (law nil () 1 1))",
        "(verify-theorem t () 1 1)",
        "(module m (verify-theorem bad-nil-var (nil) 1 1))",
        "(bidi-law bad-t-var (t) 1 1)",
        "(law duplicate () 1 1) (verify-theorem duplicate () 2 2)",
        "(module m (verify-theorem duplicate () 1 1) (bidi-law duplicate () 2 2))",
        "(module m (def + ((a i64) (b i64)) -> i64 0) (def f ((x i64)) -> i64 (ensures (= result (+ x 1))) (+ x 1)))",
        "(module m (export +) (def + ((a i64) (b i64)) -> i64 0)) (import m) (def f () -> i64 (+ 1 2))",
        "(module m (def - ((a i64) (b i64)) -> i64 0) (def f () -> i64 (- 5 1)))",
        "(module m (def = ((a i64) (b i64)) -> bool t) (def f () -> bool (= 1 2)))",
        "(module m (struct + (x i64)) (def f () -> i64 0))",
        "(module m (data D (+ (x i64))) (def f () -> i64 0))",
        "(def ovf-ret () -> i64 (ensures (> result 0)) (+ 1152921504606846975 1))",
        "(def ovf-abs ((x i64)) -> i64 (ensures (>= result 0)) (if (< x 0) (- 0 x) x))",
        "(def id64 ((x i64)) -> i64 x) (def ovf-arg () -> i64 (id64 (+ 1152921504606846975 1)))",
        "(data OBox (OB (v i64))) (def ovf-adt () -> OBox (OB (+ 1152921504606846975 1)))",
        "(struct RawS (a i64) (b i64)) (def ovf-raw64 () -> RawS (make-RawS (+ 9223372036854775807 1) 0))",
        "(struct RawS2 (a i64) (b i64)) (def ovf-raw-read ((p RawS2)) -> i64 (RawS2-a p))",
        "(struct (GBox a) (v a)) (def ovf-gbox () -> (GBox i64) (make-GBox (+ 1152921504606846975 1)))",
        "(def ovf-vsum ((v i64-vec)) -> i64 (i64-vec-sum v))",
        "(def ovf-idot ((a i32-vec) (b i32-vec)) -> i64 (requires (= (i32-vec-len a) (i32-vec-len b))) (i32-vec-dot a b))",
        "(def bad-fxshl-k ((x i64)) -> i64 (requires (= x 0)) (fxshl x 61))",
        "(def bad-fxshl-ovf ((x i64)) -> i64 (fxshl x 1))",
        "(data NOpt (NNone) (NSome (v i64))) (def bare-none () -> NOpt NNone)",
        "(data NOptU (NNoneU) (NSomeU (v i64))) (def bare-none-u () NNoneU)",
        "(module m (export D x__y z) (data D (x__y (v i64)) (z))) (import m) (def bad-du ((d D)) -> i64 (ensures (= result 999)) (match d ((x__y v) 0) (z 999)))",
        "(struct UPt (x i64)) (def bad-u-pt () (UPt-x 42))",
        "(data UOpt (UNone) (USome (v i64))) (def bad-u-adt () (USome-v 42))",
        "(def bad-u-get (x) (get x 'a))",
        "(def bad-u-mput (x) (map-put x 'a 1))",
        "(def bad-u-car (x) (car x))",
        "(def bad-u-cdr (x) (cdr x))",
        "(def bad-u-bind (x) (bind (a b) x a))",
        "(def bad-u-bind-arity () (bind (a b) (values 1) a))",
        "(def bad-u-match (x) (match x (0 1)))",
        "(def bad-u-arith (x) (+ x 1))",
        "(def bad-u-rec (x) (bad-u-rec x))",
        "(def bad-u-mut1 (x) (bad-u-mut2 x)) (def bad-u-mut2 (x) (bad-u-mut1 x))",
        "(def bad-pt ((x i64) y) (+ x 1))",
        "(def bad-pt2 (x) -> i64 x)",
        "(def bad-var-cmp ((x i64)) -> bool (< 1 x 10))",
        "(def bad-var-eq ((x i64) (y i64)) -> bool (= 1 x y))",
        "(def bad-f32-scale-int ((v f32-vec)) -> f32-vec (f32-vec-scale v 2))",
        "(def bad-f32-scale-int-u () (f32-vec-scale (f32-vec-make 2 0) 2))",
        "(def bad-float-lit () -> f64 1.5)",
        "(def bad-float-lit-u () 1.5)",
        "(def bad-case-dup ((x i64)) -> i64 (case x (t 1) (else 2)))",
        "(def bad-case-dup-u (x) (case x (else 1) (t 2)))",
        "(def f64 ((s str)) -> i64 (len s)) (def caller () (f64 42))",
        "(def intp ((x i64)) -> i64 (requires (> x 0)) (/ 10 x)) (def caller () (intp 0))",
        "(def f64 ((s str)) -> i64 (len s)) (def caller () (f32-vec-scale (f32-vec-make 1 0) (f64 2)))",
        "(module a (export none) (def none ((x i64)) -> i64 x)) (module b (export opt some none) (data opt (some (v i64)) none)) (import a) (import b) (def f ((x opt)) -> i64 (match x (none 0)))",
        "(def bad-u-makemap () (make-map 'a 1))",
        "(def bad-th-empty () -> i64 (->>))",
        "(def bad-th-let () -> i64 (->> 1 (let ((x 2)) x)))",
        "(def bad-th-and () -> bool (->> t (and t)))",
        "(def bad-th-lit () -> i64 (->> 1 42))",
        "(def bad-th-nil-hd () -> i64 (->> 1 (nil 2)))",
        "(def bad-th-t-hd () -> i64 (->> 1 (t 2)))",
        "(def bad-th-nil () -> i64 (->> 1 nil))",
        "(def bad-th-t () -> i64 (->> 1 t))",
        "(def ->> ((x i64)) -> i64 x)",
        "(module m (def ->> ((x i64)) -> i64 x))",
        "(def bad-bare-th () ->>)",
        "(def bad-sh-th-let ((x i64)) -> i64 (let ((->> 1)) (->> x (+ 1))))",
        "(def bad-sh-th-param ((->> i64)) -> i64 (->> 1 (+ 2)))",
        "(def bad-sh-th-lets ((x i64)) -> i64 (let* ((->> 1) (y (->> x (+ 1)))) y))",
        "(def bad-sh-th-match ((x i64)) -> i64 (match x (->> (->> x (+ 1)))))",
        "(def bad-th-ovf () -> i64 (ensures (> result 0)) (->> 1152921504606846975 (+ 1)))",
        "(def bad-th-imp ((x i64)) -> i64 (->> x (+ 1) . 2))",
        "(module m (export f) (def f 123 456))",
        "(module m (export f) (def f () 1)) (def g 123 456)",
        "(module m (export f) (def f () 1)) (def g ((x i64) . 1) 0)",
        "(module m (export f) (def f () 1)) (struct)",
        "(module m (export f) (def f () 1)) (data)",
        "(def bad-vec-len () -> i64 (ensures (= result 3)) (len #(1 2)))",
        "(def bad-vec-eq () -> bool (equal #(1 2) #(1 2)))",
        "(def bad-vec-type () -> i64-vec #(1 2))",
        "(def proc-wait ((x i64)) -> i64 x)",
        "(def proc-spawn ((x i64)) -> i64 x)"
    ];
    let r = xan_st_all_rejected(reject_srcs, 0);
    let okp = xan_verify_source(concat("(def proc-item ((x i64)) -> i64 (requires (and (>= x 0) (< x 1000))) (ensures (>= result 1)) (+ x 1))\n", "(def use-proc-item ((x i64)) -> i64 (if (and (>= x 0) (< x 1000)) (proc-item x) 1))\n"));
    let pass = (if al_truthy(head(r)) { head(okp) } else { None });
    xan_st_report("hardening-fail-closed", pass, (if al_truthy(pass) { concat("rejected=", tail(r).to_string(), "/", xan_proper_list_len(reject_srcs).to_string(), " + pure proc-item accepted") } else { (if head(r).is_none() { tail(r) } else { concat("pure user proc-item rejected: ", tail(okp).to_string()) }) }))
}

/// Test 7: Kernel-Certified Optimizer Equivalence (--equiv-orig)
// !caps: !io
pub fn xan_st_opt_equiv() -> Val {
    let ok1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fxshl x 1))");
    let ok2 = xan_verify_opt_equiv("(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx+ (fx* x y) (fx* x z)))", "(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx* x (fx+ y z)))");
    let ok3 = xan_verify_opt_equiv("(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ (+ n 0) (sum-to (- n 1)))))", "(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ n (sum-to (- n 1)))))");
    let ok4 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h (+ x 0)))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h x))");
    let ok5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (->> x (+ 1) (* 2)))", "(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (+ (* 2 x) 2))");
    let bad1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fxshl x 2))");
    let bad2 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (ensures (= result x)) x)", "(def f ((x i64)) -> i64 x)");
    let bad3 = xan_verify_opt_equiv("(def e ((x i64)) -> i64 !io (print x) x)", "(def e ((x i64)) -> i64 !io x)");
    let bad4 = xan_verify_opt_equiv("(def u (x) (if t x 0))", "(def u (x) x)");
    let bad5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (fx* x 1))", "(def f ((x i64)) -> i64 (fxshl x 1))");
    let bad6 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 (h x))", "(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 1)");
    let bad7 = xan_verify_opt_equiv("(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 (let ((dead (loop x))) 42))", "(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 42)");
    let bad8 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))", "(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))");
    let ok = if al_truthy(head(ok1)) {
        if al_truthy(head(ok2)) {
            if al_truthy(head(ok3)) {
                if al_truthy(head(ok4)) {
                    if al_truthy(head(ok5)) {
                        (
                            head(bad1).is_none() &&
                            (
                                head(bad2).is_none() &&
                                (
                                    head(bad3).is_none() &&
                                    (
                                        head(bad4).is_none() &&
                                        (
                                            head(bad5).is_none() &&
                                            (head(bad6).is_none() && (head(bad7).is_none() && head(bad8).is_none()))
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
    };
    xan_st_report("opt-equiv-kernel", ok, (if al_truthy(ok) { "valid=5/5 invalid_rejected=8/8" } else { (if head(ok1).is_none() { concat("ok1 failed: ", tail(ok1)) } else { (if head(ok2).is_none() { concat("ok2 failed: ", tail(ok2)) } else { (if head(ok3).is_none() { concat("ok3 failed: ", tail(ok3)) } else { (if head(ok4).is_none() { concat("ok4 failed: ", tail(ok4)) } else { (if head(ok5).is_none() { concat("ok5 failed: ", tail(ok5)) } else { "an invalid equivalence was unexpectedly accepted" }) }) }) }) }) }))
}

/// Test 7: the verifier reads source exactly like the compiler (builtin parse-lisp): |...| symbols, bare-dot pairs, f64 literals.
// !caps: !try
pub fn xan_st_reader_agree(src: Val) -> Val {
    let mine = xan_parse_lisp(src);
    let ref_ = xa_try(
        (|| {
            parse_lisp(src)
        })
    );
    if al_eq(al_at(ref_, 0), sym("ok")) {
        (if al_truthy(head(mine)) { (tail(mine) == al_at(ref_, 1)) } else { None })
    } else {
        head(mine).is_none()
    }
}

/// Self-test verifying exact reader parity with builtin parse-lisp, |...| symbol support, and f64 fail-closed rejection.
// !caps: (!io !try)
pub fn xan_st_reader() -> Val {
    let snips = vec![
        "(def f (x) (+ x 1))",
        "(a |b c| d) |;| |\"| |)| |(| 1 -2 a.b 1. .5 +5",
        "(a . b) (a |.| b) (a . b c) (. a) '. '(x . y) #(. 1) #(|y| 2)",
        "'|x| ''q (quote |nil|) |nil| nil",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(def |a;b| (x) x) ; c",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|",
        "|a\\"
    ];
    let agree = xan_st_all_agree(snips, 0);
    let f64_rej = if (!(al_truthy(head(xan_parse_lisp("(def f () 1.5)"))))) {
        if (!(al_truthy(head(xan_parse_lisp("(def f () '(2e3))"))))) {
            head(xan_parse_lisp("(def f () '|1.5|)"))
        } else {
            None
        }
    } else {
        None
    };
    let bar_ok = xan_st_all_rejected_not(vec![
        "(def |my fn| ((x i64)) -> i64 (ensures (>= result x)) (+ x 0))",
        "(def g () -> i64 (ensures (= result 1)) (let ((|a;b| 1)) |a;b|))",
        "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result (+ x 1))) (let ((|x y| (+ x 1))) |x y|))",
        "(def v1 () #(1 2))",
        "(def v2 () #(print 1))"
    ], 0);
    let bar_bad = xan_st_all_rejected(vec![
        "(def |a b| ((x i64)) -> i64 (ensures (> result x)) x)",
        "(def g () -> i64 (ensures (= result 2)) (let ((|a;b| 1)) |a;b|))",
        "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result 0)) (let ((|x y| (+ x 1))) |x y|))",
        "(def bad-case (x) (case x ((1 . 2) 1) (else 0)))"
    ], 0);
    let ok = if al_truthy(head(agree)) {
        if al_truthy(f64_rej) {
            (if al_truthy(head(bar_ok)) { head(bar_bad) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    xan_st_report("reader-agrees-with-parse-lisp", ok, if al_truthy(ok) {
        "private reader removed: |...| tokens, bare-dot pairs, #(. 1), errors agree with parse-lisp; f64 literals fail closed"
    } else {
        concat("snippets=", (if al_truthy(head(agree)) { "ok" } else { tail(agree) }), " f64=", (if al_truthy(f64_rej) { "ok" } else { "BAD" }), " bar-ok=", (if al_truthy(head(bar_ok)) { "ok" } else { tail(bar_ok) }), " bar-bad=", (if al_truthy(head(bar_bad)) { "ok" } else { tail(bar_bad) }))
    })
}

/// Check reader agreement with builtin parse-lisp across every snippet in the edge-case corpus.
// !caps: !try
pub fn xan_st_all_agree(srcs: Val, idx: Val) -> Val {
    if srcs.is_none() {
        cons(true, idx)
    } else if al_truthy(xan_st_reader_agree(head(srcs))) {
        xan_st_all_agree(tail(srcs), al_wrap((idx + 1)))
    } else {
        cons(None, concat("snippet #", idx.to_string(), " disagrees with parse-lisp: ", head(srcs)))
    }
}

/// Assert that every positive source program in a list passes xan-verify-source.
pub fn xan_st_all_rejected_not(srcs: XanStrList, idx: i64) -> XanResPair {
    if srcs.is_none() {
        cons(true, idx)
    } else {
        let r = xan_verify_source(head(srcs));
        if al_truthy(head(r)) {
            xan_st_all_rejected_not(tail(srcs), al_wrap((idx + 1)))
        } else {
            cons(
                None,
                concat("case #", idx.to_string(), " unexpectedly FAILED (", tail(r).to_string(), "): ", head(srcs))
            )
        }
    }
}

/// Verify hygienic short-circuiting `or` lowering when user parameters collide with `__xan_or`.
// !caps: !io
pub fn xan_st_r5_or_hygiene() -> Val {
    let ok_src = concat("(def hygiene-or-false ((__xan_or bool)) -> i64\n", "  (requires (not __xan_or))\n", "  (ensures (= result 0))\n", "  (let ((r (or nil __xan_or))) (if r 1 0)))\n", "(def hygiene-or-true ((__xan_or bool)) -> i64\n", "  (requires __xan_or)\n", "  (ensures (= result 1))\n", "  (let ((r (or nil __xan_or))) (if r 1 0)))\n", "(def hygiene-or-3 ((__xan_or bool) (b bool)) -> i64\n", "  (requires __xan_or)\n", "  (ensures (= result 1))\n", "  (let ((r (or nil b __xan_or))) (if r 1 0)))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(def capture-or ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil __xan_or))) (if r 1 0)))",
        "(def oob-via-or ((__xan_or bool)) -> i64 (let ((v (i64-vec-make 1 42)) (r (or nil __xan_or))) (if r (i64-vec-ref v 99) 0)))",
        "(def capture-or-nested ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil (or nil __xan_or)))) (if r 1 0)))",
        "(def bad-thread-dm ((x i64)) -> i64 (->> x (defmacro a)))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("r5-or-hygiene-fail-closed", ok, (if al_truthy(ok) { "R5-4 hygienic value-position or: capture-or & oob-via-or fail closed, valid __xan_or specs pass" } else { (if head(ok_r).is_none() { concat("valid hygiene-or failed: ", tail(ok_r)) } else { tail(bad_r) }) }))
}

/// Test 11: Wave 2 type aliases, polymorphic defs, parameterized/unique containers, and 6 safe stdlib helpers.
// !caps: !io
pub fn xan_st_w2_aliases_poly_containers() -> Val {
    let ok_src = concat("(type PosInt i64)\n", "(type (BoxVec a) (vec a))\n", "(type ChainA ChainB)\n", "(type ChainB ChainC)\n", "(type ChainC i64)\n", "(type (PairOf a) (pair a a))\n", "(type (Unary a) (fn (a) a))\n", "(type Age PosInt)\n", "(struct Person (name str) (age Age))\n", "(data (Maybe a) (Nothing) (Just (v a)))\n", "(type MaybeInt (Maybe i64))\n", "(type a i64)\n", "(type (WrapA a) (vec a))\n", "(def inc ((x PosInt (and (> x 0) (< x 1000000)))) -> (PosInt (> result 1)) (+ x 1))\n", "(def use-chain ((x ChainA (and (> x 0) (< x 100)))) -> (ChainA (> result 1)) (+ x 1))\n", "(def bv-len ((v (BoxVec i64))) -> (i64 (>= result 0)) (len v))\n", "(def person-age-id ((p Person)) -> Age (Person-age p))\n", "(def maybe-or ((m MaybeInt)) -> i64 (match m (Nothing 0) ((Just n) n)))\n", "(def pair-id ((p (PairOf i64))) -> (PairOf i64) p)\n", "(def fn-id ((f (Unary i64))) -> (fn (i64) i64) f)\n", "(def fn0-id ((f (fn () i64))) -> (fn () i64) f)\n", "(def pv-id ((pv (pvec i64))) -> (pvec i64) pv)\n", "(def uv-len ((v (!vec i64))) -> (i64 (>= result 0)) (len v))\n", "(def um-id ((m (!map str i64))) -> (!map str i64) m)\n", "(def (id a) ((x a)) -> a x)\n", "(def (swap-first a b) ((x a) (y b)) -> a x)\n", "(def (inc-with a) ((x i64 (and (> x 0) (< x 1000))) (tag a)) -> (i64 (> result 1)) (+ x 1))\n", "(def (poly-wrap a) ((v (WrapA a))) -> (vec a) v)\n", "(def call-poly ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result (+ n 1))) (+ (id n) 1))\n", "(def call-swap ((n i64 (and (> n 0) (< n 100))) (s str)) -> (i64 (= result n)) (swap-first n s))\n", "(def s-mget ((m (map str i64)) (k str)) -> i64 (map-get-or m k 0))\n", "(def s-get ((m (!map str i64)) (k str)) -> i64 (get-or m k 0))\n", "(def s-vget ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n", "(def s-pvget ((pv (pvec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))\n", "(def s-lhead ((xs (list i64))) -> i64 (list-head-or xs 0))\n", "(def s-lhead-nil () -> (i64 (= result 42)) (list-head-or nil 42))\n", "(def s-lhead-qnil () -> (i64 (= result 7)) (list-head-or '() 7))\n", "(def s-parse ((s str)) -> vec (try-parse-lisp s))\n", "(def (poly-vget a) ((v (vec a)) (i i64) (d a)) -> a (vec-get-or v i d))\n", "(def (poly-lhead a) ((xs (list a)) (d a)) -> a (list-head-or xs d))\n", "(module tal\n", "  (export PosM BoxM inc-m pid-m)\n", "  (type PosM i64)\n", "  (type (BoxM a) (vec a))\n", "  (def inc-m ((x PosM (and (> x 0) (< x 1000)))) -> (PosM (> result 1)) (+ x 1))\n", "  (def (pid-m a) ((x a)) -> a x))\n", "(import tal :as tm)\n", "(def call-m ((x tm/PosM (and (> x 0) (< x 1000)))) -> (tm/PosM (> result 1)) (tm/inc-m x))\n", "(def box-m-len ((v (tm/BoxM i64))) -> (i64 (>= result 0)) (len v))\n", "(def call-pid-m ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result n)) (tm/pid-m n))\n", "(struct NomA (lbl str) (x i64))\n", "(type MyNomA NomA)\n", "(def (ok-nom NomA) ((s MyNomA) (tag NomA)) -> i64 (NomA-x s))\n", "(type FBar (|FN| (PosInt) PosInt))\n", "(def use-fbar ((g FBar)) -> (fn (i64) i64) g)\n", "(def (mk-empty a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-empty (- n 1))))\n", "(def get-f64-list () -> (list f64) (mk-empty 0))\n", "(def get-i64-list () -> (list i64) (mk-empty 0))\n", "(def use-poly-inst () -> i64 (ensures (>= result 0)) (let ((fa (get-f64-list)) (ib (get-i64-list))) (len ib)))\n", "(def get-none-f64 () -> (Maybe f64) (Nothing))\n", "(def get-none-i64 () -> (Maybe i64) (Nothing))\n", "(def use-none-inst () -> i64 (ensures (= result 1)) (let ((fa (get-none-f64)) (ib (get-none-i64))) (match ib ((Nothing) 1) ((Just _) 1))))\n", "(module m21 (export Pos21) (type Pos21 str))\n", "(import m21)\n", "(type Pos21 i64)\n", "(def use-m21 ((x Pos21 (and (> x 0) (< x 100)))) -> (Pos21 (> result 1)) (+ x 1))\n", "(module m22 (export Pos22) (type Pos22 i64) (def Pos22 ((x i64)) -> bool (> x 0)))\n", "(import m22)\n", "(def use-m22 ((x Pos22 (and (> x 0) (< x 100)))) -> (Pos22 (Pos22 result)) (+ x 1))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(type A A)",
        "(type A B) (type B A)",
        "(type (A x) (B x)) (type (B y) (A y))",
        "(type A (list A))",
        "(type A (fn (i64) A))",
        "(type (K x) i64) (type C (K C))",
        "(type (BoxVec a) (vec a)) (def f ((v BoxVec)) -> i64 0)",
        "(type (BoxVec a) (vec a)) (def f ((v (BoxVec i64 i64))) -> i64 0)",
        "(type PosInt i64) (def f ((x (PosInt i64))) -> i64 0)",
        "(type (Empty) i64)",
        "(type i64 str)",
        "(type type i64)",
        "(type !vec i64)",
        "(type (T i64) i64)",
        "(type (T a a) (pair a a))",
        "(type T i64) (struct T (x i64))",
        "(data D (Mk)) (type D i64)",
        "(type T i64) (type T str)",
        "(type NodeRef Node) (struct Node (next NodeRef))",
        "(type Age64 i64) (struct RawAge (age Age64)) (def bad-raw-alias ((r RawAge)) -> Age64 (RawAge-age r))",
        "(type UV (!vec i64)) (def f ((x (list UV))) -> i64 0)",
        "(def bad-bare-type () type)",
        "(def (f) ((x i64)) -> i64 x)",
        "(def (f a a) ((x a)) -> a x)",
        "(def (f i64) ((x i64)) -> i64 x)",
        "(def (f !io) ((x i64)) -> i64 x)",
        "(def (f m/a) ((x i64)) -> i64 x)",
        "(def (bad-swap a b) ((x a) (y b)) -> a y)",
        "(def (bad-add a) ((x a)) -> a (+ x 1))",
        "(def (bad-eq a) ((x a)) -> bool (ensures result) (equal x x))",
        "(def (bad-untyped a) (x) x)",
        "(def (same a) ((x a) (y a)) -> a x) (def bad ((n i64) (s str)) -> i64 (same n s))",
        "(def (id a) ((x a)) -> a x) (def bad ((s str)) -> i64 (id s))",
        "(def bad ((x (!pvec i64))) -> i64 0)",
        "(def bad ((x (!list i64))) -> i64 0)",
        "(def bad ((x (!pair i64 str))) -> i64 0)",
        "(def bad ((x (!i64-vec i64))) -> i64 0)",
        "(def bad ((x (!vec))) -> i64 0)",
        "(def bad ((x (!vec i64 i64))) -> i64 0)",
        "(def bad ((x (!map i64))) -> i64 0)",
        "(def bad ((x (!map str i64 bool))) -> i64 0)",
        "(def bad ((x (pvec))) -> i64 0)",
        "(def bad ((x (pvec i64 str))) -> i64 0)",
        "(def bad ((x (vec !vec))) -> i64 0)",
        "(def bad ((x (list (!vec i64)))) -> i64 0)",
        "(def bad ((x (fn ((!vec i64)) i64))) -> i64 0)",
        "(def bad ((x (fn (i64) (!vec i64)))) -> i64 0)",
        "(def bad-pv-len ((pv (pvec i64))) -> i64 (len pv))",
        "(def bad-pv-as-vec ((pv (pvec i64))) -> (vec i64) pv)",
        "(def bad ((m (map str i64)) (k str)) -> i64 (ensures (= result 0)) (map-get-or m k 0))",
        "(def bad ((v (vec i64)) (i i64)) -> i64 (ensures (>= result 0)) (vec-get-or v i 0))",
        "(def bad ((pv (pvec i64)) (i i64)) -> i64 (ensures (= result 0)) (pvec-get-or pv i 0))",
        "(def bad ((xs (list i64))) -> i64 (ensures (= result 0)) (list-head-or xs 0))",
        "(def bad ((s str)) -> vec (ensures (= (len result) 2)) (try-parse-lisp s))",
        "(def bad ((m (vec i64)) (k str)) -> i64 (map-get-or m k 0))",
        "(def bad ((v (pvec i64)) (i i64)) -> i64 (vec-get-or v i 0))",
        "(def bad ((pv (vec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))",
        "(def bad ((x i64)) -> i64 (list-head-or x 0))",
        "(def bad ((n i64)) -> vec (try-parse-lisp n))",
        "(def bad ((m (map str i64)) (k str)) -> i64 (map-get-or m k (+ 1152921504606846975 1)))",
        "(def bad () -> i64 (list-head-or (cons (+ 1152921504606846975 1) nil) 0))",
        "(def bad (m k d) (map-get-or m k d))",
        "(def bad (s) (try-parse-lisp s))",
        "(struct a (x i64)) (type MyA a) (type (VecA a) (vec MyA)) (def crash ((v (VecA i64))) -> i64 (fx+ (vec-get-or v 0 0) 0))",
        "(struct a (x i64)) (type MyA a) (struct (Box a) (val MyA) (item a)) (def crash ((b (Box i64))) -> i64 (fx+ (Box-val b) 0))",
        "(struct a (x i64)) (type MyA a) (def (forge a) ((s MyA)) -> a s)",
        "(struct a (x i64)) (def bad-nom ((s (__xan_nom a))) -> i64 0)",
        "(struct S (x i64)) (type (A B) (struct B)) (type B (A S)) (def f ((x B)) -> i64 (S-x x))",
        "(struct S (x i64)) (struct T (y str)) (type (Hack S) (struct S)) (def bad ((x (Hack T))) -> str (T-y x))",
        "(struct S (x i64)) (struct T (y str)) (type (Hack2 S) (|STRUCT| S)) (def bad ((x (Hack2 T))) -> str (T-y x))",
        "(struct a (x i64)) (type (Id a) (|FN| (a) a)) (def f ((g (Id i64))) -> (fn (a) i64) g)",
        "(type |Foo| i64) (type foo str) (def f ((x foo)) -> str x)",
        "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gf () -> (list f64) (mk-e 0)) (def gi () -> (list i64) (mk-e 0)) (def bad-m1 () -> i64 (let ((ib (gi)) (fa (gf))) (if (equal fa fa) 1 0)))",
        "(module m (export Pos) (type Pos i64)) (import m) (type Pos str) (def f ((x Pos)) -> i64 (+ x 1))",
        "(module m (export Pos) (type Pos i64) (def Pos ((x i64)) -> bool (> x 0))) (import m) (def bad ((x Pos)) -> (Pos (Pos result)) x)",
        "(def bad ((v (vec (list any)))) -> (vec (list any)) v)",
        "(def bad ((f (fn (any) i64))) -> (fn (any) i64) f)"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("w2-aliases-poly-containers-stdlib", ok, (if al_truthy(ok) { {
        let v = tail(ok_r);
        concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string())
    } } else { (if head(ok_r).is_none() { concat("positive suite failed: ", tail(ok_r)) } else { tail(bad_r) }) }))
}

/// Test 12: Opus types audit V-01..V-06/V-08/V-10 regressions -- each false pass must fail closed, while the
/// sound variants (validated-operand arithmetic, return/param guards, explicit-constructor matches) still verify.
// !caps: !io
pub fn xan_st_types_audit_soundness() -> Val {
    let ok_src = concat("(data (Opt a) (ONone) (OSome (val a)))\n", "(struct (Bx a) (val a))\n", "(data Lst (Empty) (Link (h i64) (tl Lst)))\n", "(data Tk (TNum (n i64)) (TStr (s str)))\n", "(def vg-clamp ((v (vec i64))) -> (i64 (>= result 0)) (let ((u (vec-get-or v 0 0))) (if (> u 0) u 0)))\n", "(def vg-ret ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n", "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n", "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n", "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n", "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (bx-val b))) (if (< x 1) 1 x)))\n", "(def nil-test ((xs (list i64))) -> (i64 (>= result 0)) (if (equal xs '()) 0 1))\n", "(def b-truth ((b bool) (x i64)) -> (i64 (>= result 0)) (requires (>= x 0) (< x 1000)) (if b x (+ x 1)))\n", "(def b-canon ((b bool)) -> bool (if b t nil))\n", "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (let ((r (+ 1 (lst-len tl)))) (if (> r 1000000) 1000000 r)))))\n", "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n", "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n", "(data P2or (Pr2 (a i64) (b i64)))\n", "(data Qor (QA (x i64) (y i64)) (QC))\n", "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n", "(def or-guard-multi () -> (i64 (= result 2)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n", "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n", "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n", "(def pv-of-v ((pv (pvec (vec i64)))) -> (pvec (vec i64)) pv)\n", "(type (Boxed a) (list a))\n", "(def boxed-id ((xs (Boxed (list i64)))) -> (Boxed (list i64)) xs)\n", "(struct Pt2 ((x i64) (y i64)))\n", "(def pt2-get-x ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0) (< (pt2-x p) 100)) (pt2-x p))\n", "(def (poly-pos a) ((x a) (n i64 (and (>= n 0) (< n 100)))) -> (i64 (>= result 0)) (+ n 1))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
        "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
        "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 1)) (if (equal (box-val b) (box-val b)) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((None) 1) ((Some n) (if (equal n n) 1 0))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (= (vec-get-or v 0 0) (vec-get-or v 0 0)) 1 0))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (- (+ a b) b) a) 1 0)))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (+ a b) (+ b a)) 1 0)))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (vec-get-or v 0 0) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def (id a) ((x a)) -> a x) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((Some n) (let ((m (id n))) (if (= m m) 1 0))) ((None) 1)))",
        "(data (Lst a) (Empty) (Link (h a) (tl (Lst a)))) (def (last-or a) ((xs (Lst a)) (d a)) -> a (match xs ((Empty) d) ((Link h tl) (match tl ((Empty) h) ((Link _ _) (last-or tl d)))))) (def g ((xs (Lst i64))) -> (i64 (= result 1)) (let ((r (last-or xs 0))) (if (= r r) 1 0)))",
        "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gi () -> (list i64) (mk-e 0)) (def f () -> i64 (ensures (= result 1)) (if (equal (gi) (gi)) 1 0))",
        "(data Wrap7 (WLeaf (v i64)) (W1 (x Wrap7)) (W2 (x Wrap7))) (def f ((a Wrap7) (b Wrap7)) -> i64 (requires (equal a b)) (ensures (equal (W2 (W1 a)) (W2 (W1 b)))) 0)",
        "(def f ((v (vec i64))) -> (i64 (= result 0)) (if (> (vec-get-or v 0 0) 1152921504606846975) 1 0))",
        "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (map-get-or m \"k\" 0) 1152921504606846975) 1 0))",
        "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (get-or m \"k\" 0) 1152921504606846975) 1 0))",
        "(def f ((pv (pvec i64))) -> (i64 (= result 0)) (if (> (pvec-get-or pv 0 0) 1152921504606846975) 1 0))",
        "(def f ((xs (list i64))) -> (i64 (= result 0)) (if (> (list-head-or xs 0) 1152921504606846975) 1 0))",
        "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 0)) (if (> (box-val b) 1152921504606846975) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 0)) (match o ((None) 0) ((Some n) (if (> n 1152921504606846975) 1 0))))",
        "(def f ((v (vec i64))) -> i64 (fx+ (vec-get-or v 0 0) 1))",
        "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
        "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
        "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (eq b t) 1 (if b 0 1)))",
        "(def f ((b bool)) -> bool b)",
        "(def f ((b bool)) -> bool (or b nil))",
        "(struct M (n i64) (flag bool)) (def f ((m M)) -> (i64 (= result 1)) (if (eq (m-flag m) t) 1 (if (m-flag m) 0 1)))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option bool))) -> (i64 (= result 1)) (match o ((Some t) 1) ((Some _) 1) ((None) 1)))",
        "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
        "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
        "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) (_ (match tl ((Link a b) 1) (_ 0)))))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
        "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
        "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
        "(def f ((v (vec i64))) -> (i64 (= result 0)) (let ((a (vec-get-or v 0 0))) (- a a)))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
        "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
        "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
        "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
        "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
        "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
        "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
        "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
        "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("types-audit-v01-v10-soundness", ok, (if al_truthy(ok) { {
        let v = tail(ok_r);
        concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string())
    } } else { (if head(ok_r).is_none() { concat("positive suite failed: ", tail(ok_r)) } else { tail(bad_r) }) }))
}

/// Neon-audit #5: a nested `else` match pattern binds like any variable (the old wildcard reading proved false
/// contracts), a bare top-level `else` head stays the catch-all, and asymmetric `or` alternatives fail closed.
// !caps: (!io !try)
pub fn xan_st_else_or_patterns() -> Val {
    let ok_src = concat("(data WrapE (WrapElse (item i64)))\n", "(def else-pat-id ((n i64)) -> i64 (ensures (= result n))\n", "  (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n", "(def else-top ((n i64)) -> i64 (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n", "(def or-else-sym ((n i64)) -> i64 (ensures (= result n)) (let ((else 1)) (match n ((or else else) else))))\n", "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n", "(def or-else-nested ((n i64)) -> i64 (ensures (= result n))\n", "  (let ((else 1)) (match (B10 n) ((or (A10 else) (B10 else)) else) (_ 0))))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(data WrapE (WrapElse (item i64))) (def bad-else-pat ((w WrapE)) -> i64 (ensures (= result 1)) (let ((else 1)) (match w ((WrapElse else) else))))",
        "(data WrapE (WrapElse (item i64))) (def bad-else-id ((n i64)) -> i64 (ensures (= result 1)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))",
        "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
        "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
        "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((else 1)) (match v ((Wr8c (or (A8 else) (B8 y))) else))))",
        "(data Pr9 (Pr9c (a i64) (b i64))) (def bad-guarded-or ((a i64) (b i64)) -> i64 (requires (and (>= a 0) (< a 100) (>= b 0) (< b 100))) (ensures (or (> result 0) (< b 1))) (match (Pr9c a b) ((or (Pr9c x _) (Pr9c _ x)) :when (>= x 1) x) (_ 0)))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("else-or-pattern-semantics", ok, (if al_truthy(ok) { concat("nested else binds (true specs proved, false specs refused), top-level else catch-all, asymmetric or rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string()) } else { (if head(ok_r).is_none() { concat("valid else/or patterns failed: ", tail(ok_r).to_string()) } else { tail(bad_r) }) }))
}

/// Test 14: T7 typing and effect parity ((? T), (tuple ...), future/(future T), 3-arg fn & !e, typed lambda, values + bind/mv-let).
// !caps: !io
pub fn xan_st_t7_types() -> Val {
    let ok_src = concat("(type MaybeI (? i64))\n", "(type (OptA a) (? a))\n", "(def opt-val ((flag bool) (x i64)) -> (? i64) (if flag x nil))\n", "(def opt-nil () -> (? i64) nil)\n", "(def opt-col-direct ((x (? (? i64)))) -> (? i64) x)\n", "(def opt-col-alias ((x (? MaybeI))) -> (? i64) x)\n", "(def opt-col-param ((x (OptA (OptA i64)))) -> (? i64) x)\n", "(def opt-narrow-if ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (null x) 0 (if (>= x 0) x 0)))\n", "(def opt-narrow-not ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (not (null x)) (if (and (>= x 0) (< x 1000)) (+ x 1) 0) 0))\n", "(def opt-narrow-cond ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (cond ((null x) 0) ((>= x 0) x) (t 0)))\n", "(def opt-narrow-req ((x (? i64))) -> i64\n", "  (requires (not (null x)))\n", "  (ensures (>= result 0))\n", "  (if (>= x 0) x 0))\n", "(def opt-and-narrow ((x (? i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (and (not (null x)) (> x 0)) x 0))\n", "(def opt-req-multi ((x (? i64))) -> i64\n", "  (requires (not (null x)) (>= x 0) (< x 100))\n", "  (ensures (= result (+ x 1)))\n", "  (+ x 1))\n", "(def io-case-shadow ((s sym)) -> i64 !io\n", "  (let ((lambda 1)) (case s (bind lambda) (else 0))))\n", "(def opt-bool-ok ((b (? bool))) -> (? bool)\n", "  (if (null b) nil (if b t nil)))\n", "(def opt-bool-truth ((b (? bool))) -> i64\n", "  (ensures (>= result 0))\n", "  (if (null b) 0 (if b 1 2)))\n", "(def one-val-ok ((x i64)) -> (values i64)\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (values (+ x 1)))\n", "(def one-val-lam-ok () -> (fn (i64) (values i64))\n", "  (lambda ((x i64)) -> (values i64) (values x)))\n", "(type PairRet (values i64 str))\n", "(def pair-ret-alias ((x i64)) -> PairRet (values x \"a\"))\n", "(def use-pair-ret-alias ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (bind ((n i64) (s str)) (pair-ret-alias x) (+ n 1)))\n", "(def (poly-rec-opt a) ((n i64) (x a)) -> (? a)\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (if (= n 0) x (poly-rec-opt (- n 1) x)))\n", "(struct SFutOk (f (future i64)))\n", "(data DFutOk (DFOkNone) (DFOkSome (f (future i64))))\n", "(def async-sfut ((s SFutOk)) -> SFutOk !actors s)\n", "(def async-dfut ((d DFutOk)) -> DFutOk !actors d)\n", "(module t7shadow\n", "  (export sh-eff)\n", "  (def sh-eff () -> i64 !io\n", "    (let ((lambda 1) (bind 2) (mv-let 3))\n", "      (+ lambda (+ bind mv-let)))))\n", "(def opt-call-narrow ((flag bool) (x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (>= result 0))\n", "  (let ((m (opt-val flag x))) (if (null m) 0 m)))\n", "(type IntStr (tuple i64 str))\n", "(def mk-tup ((x i64)) -> IntStr (vec x \"ok\"))\n", "(def mk-tup-lit () -> (tuple i64 str) #(10 \"hi\"))\n", "(def tup-len-vc ((tp (tuple i64 str))) -> i64\n", "  (ensures (= result 2))\n", "  (vec-len tp))\n", "(def tup-len-poly ((tp (tuple i64 str bool))) -> i64\n", "  (ensures (and (= result 3) (= (length tp) 3)))\n", "  (len tp))\n", "(def tup-ref-const ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (let ((tp (mk-tup x))) (+ (vec-ref tp 0) 1)))\n", "(def tup-ref-param ((tp (tuple i64 str))) -> i64\n", "  (requires (and (>= (vec-ref tp 0) 0) (< (vec-ref tp 0) 100)))\n", "  (ensures (>= result 1))\n", "  (+ (vec-ref tp 0) 1))\n", "(def tup-ref-str ((tp (tuple i64 str))) -> str (vec-ref tp 1))\n", "(def tup-homog-dyn ((tp (tuple i64 i64)) (i i64)) -> i64\n", "  (requires (and (>= i 0) (< i 2)))\n", "  (vec-ref tp i))\n", "(def tup-nested () -> (tuple i64 (tuple i64 str)) (vec 1 (vec 2 \"z\")))\n", "(def tup-opt-slot ((flag bool)) -> (tuple (? i64) str) (vec (if flag 5 nil) \"a\"))\n", "(type FutI (future i64))\n", "(def async-bare ((f future)) -> future !actors f)\n", "(def async-typed ((f (future i64))) -> FutI !actors f)\n", "(def fn-empty-eff ((g (fn (i64) i64 ()))) -> (fn (i64) i64) g)\n", "(def fn-pure-eff ((g (fn (i64) i64 !pure))) -> (fn (i64) i64 ()) g)\n", "(def fn-io-eff ((g (fn (i64) i64 !io))) -> (fn (i64) i64 !io) g)\n", "(def fn-pure-to-io ((g (fn (i64) i64))) -> (fn (i64) i64 !io) g)\n", "(def (id-eff a !e) ((g (fn (a) a !e))) -> (fn (a) a !e) g)\n", "(def- (eff-order !e) ((g (fn (i64) i64 (!e !io)))) -> (fn (i64) i64 (!io !e)) g)\n", "(defun (run-eff a !e) ((g (fn (a) a !e)) (x a)) -> a !e x)\n", "(defun-local (run-io-eff a !e) ((g (fn (a) a (!io !e))) (x a)) -> a (!io !e) (print x) x)\n", "(def mk-adder () -> (fn (i64) i64)\n", "  (lambda ((x i64)) -> i64 (if (and (>= x -1000) (< x 1000)) (+ x 1) 0)))\n", "(def mk-id-lam () -> (fn (i64) i64) (lambda ((x i64)) x))\n", "(def mk-mixed-lam () -> (fn (i64 str) i64) (lambda ((x i64) y) -> i64 x))\n", "(def use-mixed-let () -> i64 (ensures (= result 1)) (let ((g (lambda ((x i64) y) -> i64 x))) 1))\n", "(def mk-thread-lam () -> (fn (i64) i64)\n", "  (lambda ((x i64)) -> i64 (if (and (>= x 0) (< x 100)) (->> x (+ 1)) 0)))\n", "(def pair-val ((x i64)) -> (values i64 str) (values x \"ok\"))\n", "(def use-bind-vc ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 1)))\n", "  (bind ((n i64) (s str)) (pair-val x) (+ n 1)))\n", "(def use-mvlet-mixed ((x i64)) -> i64\n", "  (requires (and (>= x 0) (< x 100)))\n", "  (ensures (= result (+ x 2)))\n", "  (mv-let (n (s str)) (pair-val x) (->> n (+ 2))))\n", "(def divmod-v ((a i64) (b i64)) -> (values i64 i64)\n", "  (requires (and (> b 0) (>= a 0) (< a 1000)))\n", "  (values (/ a b) (mod a b)))\n", "(def use-divmod ((a i64) (b i64)) -> i64\n", "  (requires (and (> b 0) (< b 100) (>= a 0) (< a 1000)))\n", "  (ensures (= result a))\n", "  (bind ((q i64) (r i64)) (divmod-v a b) (+ (* q b) r)))\n", "(def bind-opt-slot () -> i64\n", "  (ensures (= result 10))\n", "  (bind ((a i64) (b (? i64))) (values 10 nil) (if (null b) a (+ a b))))\n", "(def cond-opt-fall ((x i64)) -> ((? i64) (or (null result) (> result 0)))\n", "  (cond ((> x 0) x)))\n", "(module t7m\n", "  (export NumM wrap-m)\n", "  (type NumM i64)\n", "  (def (eff-m !e) ((g (fn (NumM) NumM !e)) (x NumM)) -> NumM !e x)\n", "  (def wrap-m ((x NumM)) -> (tuple (? NumM) str)\n", "    (bind ((a NumM) (s str)) (values x \"m\")\n", "      (let ((f (lambda ((z NumM)) -> NumM z))) (vec a s)))))\n", "(import t7m :as m7)\n", "(def use-m7 ((x m7/NumM)) -> i64\n", "  (ensures (= result 2))\n", "  (vec-len (m7/wrap-m x)))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(def bad ((x ?)) -> i64 0)",
        "(def bad ((x (?))) -> i64 0)",
        "(def bad ((x (? i64 str))) -> i64 0)",
        "(def bad ((x (? !vec))) -> i64 0)",
        "(def bad ((x (? (!vec i64)))) -> i64 0)",
        "(type UV (!vec i64)) (def bad ((x (? UV))) -> i64 0)",
        "(type ? i64)",
        "(def bad ((x (? i64))) -> i64 (+ x 1))",
        "(def bad ((x (? i64))) -> bool (< x 10))",
        "(def bad ((x (? i64))) -> i64 x)",
        "(def bad ((b bool)) -> (? i64) b)",
        "(def bad ((x (? i64))) -> i64 (if (null x) (+ x 1) 0))",
        "(def bad ((x (? i64))) -> i64 (cond ((null x) (+ x 1)) (t 0)))",
        "(def bad ((v i64-vec) (i (? i64))) -> i64 (i64-vec-ref v i))",
        "(def bad ((v (? i64-vec))) -> i64 (i64-vec-len v))",
        "(def bad ((tp (? (tuple i64 str)))) -> i64 (vec-ref tp 0))",
        "(def bad () -> (? i64) (+ 1152921504606846975 1))",
        "(def bad ((tp tuple)) -> i64 0)",
        "(def bad ((tp (tuple))) -> i64 0)",
        "(def bad ((tp (tuple i64 !vec))) -> i64 0)",
        "(def bad ((tp (tuple (!vec i64)))) -> i64 0)",
        "(type UV (!vec i64)) (def bad ((tp (tuple i64 UV))) -> i64 0)",
        "(type tuple i64)",
        "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp 2))",
        "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp -1))",
        "(def bad ((tp (tuple i64 str)) (i i64)) -> i64 (requires (and (>= i 0) (< i 2))) (vec-ref tp i))",
        "(def bad ((tp (tuple i64 i64)) (i i64)) -> i64 (vec-ref tp i))",
        "(def bad () -> (tuple i64 str) (vec \"oops\" \"hi\"))",
        "(def bad () -> (tuple i64 str) #(\"oops\" \"hi\"))",
        "(def bad () -> (tuple i64 str) (vec 1))",
        "(def bad () -> (tuple i64 str) #(1 \"hi\" 3))",
        "(def bad ((tp (tuple i64 str))) -> i64 (ensures (= result 3)) (vec-len tp))",
        "(def bad () -> (tuple i64 str) (vec (+ 1152921504606846975 1) \"hi\"))",
        "(def bad-utd-tup ((v (vec i64))) -> (i64 (= result 0)) (bind ((tp (tuple i64 str))) (values (vec (vec-get-or v 0 0) \"hi\")) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
        "(def bad ((f future)) -> future f)",
        "(def bad ((f (future i64))) -> (future i64) f)",
        "(def bad ((f (? (future i64)))) -> i64 0)",
        "(def bad ((tp (tuple i64 (future str)))) -> i64 0)",
        "(def bad ((x i64)) -> i64 (force (future x)))",
        "(def bad ((x i64)) -> i64 (await (spawn-future x)))",
        "(def bad ((f (future))) -> i64 !actors 0)",
        "(def bad ((f (future i64 str))) -> i64 !actors 0)",
        "(def bad ((f (future !vec))) -> i64 !actors 0)",
        "(type UV (!vec i64)) (def bad ((f (future UV))) -> i64 !actors 0)",
        "(type future i64)",
        "(def bad ((g (fn (i64) i64 !e))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 (!io !e)))) -> i64 0)",
        "(def bad ((x i64)) -> i64 !e x)",
        "(def (bad !e) ((g (fn (i64) i64 !other))) -> i64 0)",
        "(def (bad !e) ((x i64)) -> i64 !other x)",
        "(def bad ((g (fn (i64) i64 (!pure !io)))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 (!pure)))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 !vec))) -> i64 0)",
        "(def (bad !io) ((x i64)) -> i64 x)",
        "(def (bad !pure) ((x i64)) -> i64 x)",
        "(def (bad !vec) ((x i64)) -> i64 x)",
        "(def (bad !i64-vec) ((x i64)) -> i64 x)",
        "(def (bad !e !e) ((x i64)) -> i64 x)",
        "(def (bad !) ((x i64)) -> i64 x)",
        "(struct (S !e) (x i64))",
        "(data (D !e) (Mk (x i64)))",
        "(type (T !e) (fn (i64) i64 !e))",
        "(def (bad !e) ((x !e)) -> !e x)",
        "(def bad ((g (fn (i64) i64 !io))) -> (fn (i64) i64) g)",
        "(def (bad !e) ((x i64)) -> i64 !e (ensures (= result x)) x)",
        "(def (ef !e) ((x i64)) -> i64 !e x) (def bad ((x i64)) -> i64 (ef x))",
        "(def bad () -> i64 (let ((g (lambda ((v !vec)) 0))) 0))",
        "(def bad () -> i64 (let ((g (lambda ((v (!vec i64))) -> i64 0))) 0))",
        "(type UV (!vec i64)) (def bad () -> i64 (let ((g (lambda ((v UV)) -> i64 0))) 0))",
        "(def bad () -> i64 !io (let ((g (lambda ((v !vec)) 0))) 0))",
        "(def bad () -> (fn (i64) str) (lambda ((x i64)) -> str x))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (+ x 1)))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (/ x 0)))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64) (x str)) -> i64 x))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64))",
        "(def bad () -> i64 (let ((g (lambda ((f (future i64))) -> i64 0))) 0))",
        "(def bad () -> i64 (let ((g (lambda ((h (fn (i64) i64 !e))) -> i64 0))) 0))",
        "(def bad () -> (values) 0)",
        "(def bad () -> i64 (values))",
        "(def bad () -> (values i64 !vec) (values 1 nil))",
        "(def bad () -> i64 (bind ((v !vec)) (values nil) 0))",
        "(def bad () -> i64 (mv-let ((v (!vec i64))) (values nil) 0))",
        "(type UV (!vec i64)) (def bad () -> i64 (bind ((v UV)) (values 1) 0))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a str) (b i64)) (pair-v 1) b))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64)) (pair-v 1) a))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (b str) (c i64)) (pair-v 1) a))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (a str)) (pair-v 1) 0))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (= result x)) (bind ((n i64) (s str)) (pair-v x) (+ n 1)))",
        "(def bad () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\"))",
        "(def bad ((x (values i64 i64))) -> i64 0)",
        "(struct SVal (x (values i64 i64)))",
        "(data DVal (MkV (x (values i64 i64))))",
        "(def bad ((x (? (values i64 i64)))) -> i64 0)",
        "(def bad ((x (tuple (values i64 i64)))) -> i64 0)",
        "(def bad ((x (vec (values i64 i64)))) -> i64 0)",
        "(def bad () -> i64 (bind ((a (values i64 i64))) (values 1) 0))",
        "(def bad () -> i64 (let ((g (lambda ((x (values i64 i64))) 0))) 0))",
        "(type PR (values i64 i64)) (def bad ((x PR)) -> i64 0)",
        "(type PR (values i64 i64)) (struct SPR (x PR))",
        "(def bad () -> i64 (let ((p (values 1 42))) 0))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (let ((p (pair-ii x))) 0))",
        "(def (id a) ((x a)) -> a x) (def bad () -> i64 (bind (a b) (id (values 1 42)) a))",
        "(def (id a) ((x a)) -> a x) (def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind (a b) (id (pair-ii x)) a))",
        "(def bad () -> i64 (match (values 1 42) (_ 0)))",
        "(def bad () -> i64 (case (values 1 42) (else 0)))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind ((a i64) (b i64)) (values (pair-ii x) 1) (+ a b)))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> (values i64 i64) (values (pair-ii x)))",
        "(def bad ((x i64)) -> (values i64 i64) (ensures (= 1 1)) (values x 42))",
        "(def c2-f1 ((tp (tuple i64 str))) -> (i64 (= result 0)) (if (> (vec-ref tp 0) 1152921504606846975) 1 0))",
        "(def c2-f2 ((tp (tuple i64 str))) -> (i64 (= result 1)) (if (equal (vec-ref tp 0) (vec-ref tp 0)) 1 0))",
        "(def c2-f3 ((tp (tuple i64 str))) -> i64 (fx+ (vec-ref tp 0) 0))",
        "(def c2-f4 ((tp (tuple (tuple i64 i64) str))) -> i64 (vec-len (vec-ref tp 0)))",
        "(def c2-f5 ((tp (tuple i64 i64)) (i i64)) -> (i64 (= result 0)) (requires (and (>= i 0) (< i 2))) (if (> (vec-ref tp i) 1152921504606846975) 1 0))",
        "(def take-t ((tp (tuple i64 str))) -> i64 (vec-len tp)) (def c2-ex-call ((v (vec i64))) -> i64 (take-t (vec (vec-get-or v 0 0) \"hi\")))",
        "(def c2-ex-ret ((v (vec i64))) -> (tuple i64 str) (vec (vec-get-or v 0 0) \"hi\"))",
        "(def c2-ex-ens ((tp (tuple i64 str))) -> (tuple i64 str) (ensures (equal (vec-ref result 0) (vec-ref result 0))) tp)",
        "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-mk ((v (vec i64))) -> STup (make-STup (vec (vec-get-or v 0 0) \"hi\")))",
        "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-get ((s STup)) -> i64 (vec-len (STup-tp s)))",
        "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-ovf () -> i64 (take-opt (+ 1152921504606846975 1)))",
        "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-utd-arg ((v (vec i64))) -> i64 (take-opt (vec-get-or v 0 0)))",
        "(def c3-utd-ret ((v (vec i64))) -> (? i64) (vec-get-or v 0 0))",
        "(def c3-utd-lam ((v (vec i64))) -> (fn () (? i64)) (lambda () -> (? i64) (vec-get-or v 0 0)))",
        "(struct SOpt (x (? i64))) (def c3-struct-ovf () -> SOpt (make-SOpt (+ 1152921504606846975 1)))",
        "(def c4-def () -> (values i64) (+ 1152921504606846975 1))",
        "(def c4-def-v () -> (values i64) (values (+ 1152921504606846975 1)))",
        "(def c4-lam () -> (fn () (values i64)) (lambda () -> (values i64) (+ 1152921504606846975 1)))",
        "(def c4-opt () -> (values (? i64)) (+ 1152921504606846975 1))",
        "(def c5-lam-exp () -> (fn () (values i64 str)) (lambda () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\")))",
        "(def c5-lam-inf () -> i64 (let ((g (lambda () (values (+ 1152921504606846975 1) 0)))) 0))",
        "(def c5-lam-opt () -> (fn () (values (? i64) str)) (lambda () -> (values (? i64) str) (values (+ 1152921504606846975 1) \"a\")))",
        "(def (id-mv a) ((x a)) -> (values a i64) (values x 0)) (def c6-mv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (id-mv (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
        "(def (rmv a) ((n i64) (x a)) -> (values a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values x 0) (rmv (- n 1) x))) (def c6-rmv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (rmv 1 (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
        "(def (id-opt a) ((x a)) -> (? a) x) (def c6-opt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (id-opt (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
        "(def (ropt a) ((n i64) (x a)) -> (? a) (requires (>= n 0)) (decreases n) (if (= n 0) x (ropt (- n 1) x))) (def c6-ropt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (ropt 1 (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
        "(def (id-tup a) ((x a)) -> (tuple a i64) (vec x 0)) (def c6-tup ((v (vec i64))) -> (i64 (= result 0)) (let ((tp (id-tup (vec-get-or v 0 0)))) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
        "(def (rtup a) ((n i64) (x a)) -> (tuple a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (vec x 0) (rtup (- n 1) x))) (def c6-rtup ((v (vec i64))) -> (i64 (= result 2)) (vec-len (rtup 1 (vec-get-or v 0 0))))",
        "(def h1-bool () -> i64 (let ((g (lambda ((b bool)) b))) 0))",
        "(def h1-int () -> i64 (let ((g (lambda ((v (vec i64))) (vec-get-or v 0 0)))) 0))",
        "(def h1-mv () -> i64 (let ((g (lambda ((v (vec i64))) (values (vec-get-or v 0 0) 0)))) 0))",
        "(def h2-ret ((b (? bool))) -> (? bool) b)",
        "(def h2-eq ((b (? bool))) -> (i64 (= result 1)) (if (null b) 1 (if (eq b t) 1 (if b 0 1))))",
        "(struct SB (flag (? bool))) (def h2-st-ret ((s SB)) -> (? bool) (SB-flag s))",
        "(struct SB (flag (? bool))) (def h2-st-eq ((s SB)) -> (i64 (= result 1)) (let ((f (SB-flag s))) (if (null f) 1 (if (eq f t) 1 (if f 0 1)))))",
        "(struct SFut (f (future i64))) (def h3-s ((s SFut)) -> SFut s)",
        "(struct SFut (f (future i64))) (struct OuterF (s SFut)) (def h3-nested ((o OuterF)) -> OuterF o)",
        "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-d ((d DFut)) -> DFut d)",
        "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-ctor () -> i64 (let ((d (DFNone))) 0))",
        "(module m2sh (def bad () -> i64 (let ((lambda 1)) (lambda 2))))",
        "(module m2sh2 (def bad () -> i64 (let ((bind 1)) (bind 2))))",
        "(def m3-pure-bare () -> i64 (let ((g (lambda ((x i64)) -> !vec x))) 0))",
        "(def m3-pure-param () -> i64 (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
        "(type UV (!vec i64)) (def m3-pure-alias () -> i64 (let ((g (lambda ((x i64)) -> UV x))) 0))",
        "(def m3-eff-bare () -> i64 !io (let ((g (lambda ((x i64)) -> !vec x))) 0))",
        "(def m3-eff-param () -> i64 !io (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
        "(type UV (!vec i64)) (def m3-eff-alias () -> i64 !io (let ((g (lambda ((x i64)) -> UV x))) 0))",
        "(def launder-v1 ((v (vec i64))) -> (values i64) (vec-get-or v 0 0)) (def bad-v1 ((v (vec i64))) -> (i64 (= result 0)) (if (> (launder-v1 v) 1152921504606846975) 1 0))",
        "(def launder-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (launder-mv (- n 1) v))) (def bad-mv ((v (vec i64))) -> (i64 (= result 0)) (bind ((x i64) (y i64)) (launder-mv 0 v) (if (> x 1152921504606846975) 1 0)))",
        "(def bad-lam-unann-param () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))",
        "(def bad-lam-unann-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let eq_m1 = xan_verify_opt_equiv("(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fx* x 2))", "(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fxshl x 1))");
    let ok = if al_truthy(head(ok_r)) {
        (if al_truthy(head(bad_r)) { head(eq_m1) } else { None })
    } else {
        None
    };
    xan_st_report("t7-types-values-nullable-tuple-lambda-eff", ok, (if al_truthy(ok) { {
        let v = tail(ok_r);
        concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " vcs=", (al_at(v, 3)).to_string(), " rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string(), " equiv_m1=ok")
    } } else { (if head(ok_r).is_none() { concat("positive suite failed: ", tail(ok_r)) } else { (if head(eq_m1).is_none() { concat("M1 equiv failed: ", tail(eq_m1)) } else { tail(bad_r) }) }) }))
}

/// Round-6 soundness & regression suite: intra-clause `(or ...)` V-05 bypass rejection, exact impure op names
/// (`Node` ADT variant), n-ary subtraction, `(pair A B)` cons, bidirectional `if` ADT inference, empty `case` keys,
/// `cond`/`case` list fallthrough, and multi-field nested `(or ...)` ADT exhaustiveness.
// !caps: (!io !try)
pub fn xan_st_r6_soundness_and_regressions() -> Val {
    let ok_src = concat("(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(def tree-leaf-p ((t0 (Tree i64))) -> i64 (ensures (or (= result 0) (= result 1))) (match t0 ((Leaf _) 1) ((Node _ _) 0)))\n", "(type IntOp (fn (i64) i64))\n", "(type BinOp (fn (i64 i64) i64))\n", "(def keep-pair-fn ((f IntOp) (g BinOp)) -> (pair IntOp BinOp) (cons f g))\n", "(def cond-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (cond ((> x 0) (list x))))\n", "(def case-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (case x (1 (list x)) (() (list 9))))\n", "(data (OptR6 a) (NoneR6) (SomeR6 (v a)))\n", "(def phantom-let ((x i64)) -> (OptR6 i64) (let ((o (if (> x 0) (NoneR6) (SomeR6 x)))) o))\n", "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n", "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n", "(def wrap-score ((w WrapR6)) -> i64 (ensures (and (>= result 0) (<= result 2)))\n", "  (match w ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2) ((WrR6 (or RedR6 GreenR6) _) 1) ((WrR6 BlueR6 _) 0)))\n", "(def sub3 ((a i64) (b i64) (c i64)) -> i64\n", "  (requires (and (>= a 0) (<= a 100) (>= b 0) (<= b 100) (>= c 0) (<= c 100)))\n", "  (ensures (= result (- (- a b) c))) (- a b c))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
        "(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
        "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
        "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
        "(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("r6-soundness-and-regressions", ok, (if al_truthy(ok) { {
        let v = tail(ok_r);
        concat("defuns=", (al_at(v, 0)).to_string(), " specs=", (al_at(v, 1)).to_string(), " rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string())
    } } else { (if head(ok_r).is_none() { concat("positive suite failed: ", tail(ok_r).to_string()) } else { tail(bad_r) }) }))
}

/// Verify typed let/let*/par-let bindings (plain, !unique, with-arena, aliased, and module-qualified) and reject invalid let types.
// !caps: (!io !try)
pub fn xan_st_typed_lets() -> Val {
    let ok_src = concat("(type Pos i64)\n", "(def (typed-id a) ((x a)) -> a (let (((y a) x)) y))\n", "(def typed-let-any () -> i64 (let (((unused any) (typed-id 1))) 0))\n", "(module tm\n", "  (export wrap-id Box)\n", "  (struct Box (v i64))\n", "  (def wrap-id ((n i64 (>= n 0))) -> (i64 (>= result 0))\n", "    (let (((a i64) n)) a)))\n", "(module tm2\n", "  (import tm)\n", "  (export gid gid-imp)\n", "  (struct a (x i64))\n", "  (def (gid a) ((v a)) -> a\n", "    (let (((y a) v)) y))\n", "  (def (gid-imp Box) ((v Box)) -> Box\n", "    (if t (let* (((y Box) v)) y) v)))\n", "(import tm)\n", "(import tm2)\n", "(def typed-let-mod-gen ((n i64)) -> (i64 (= result n))\n", "  (gid-imp (gid n)))\n", "(def typed-let-i64 ((n i64 (and (>= n 0) (<= n 1000)))) -> (i64 (>= result 1))\n", "  (let (((a Pos) (+ n 1)))\n", "    (let* (((b i64) (+ a 1)))\n", "      (par-let (((c i64) a) ((d i64) b))\n", "        (+ (wrap-id c) (- d b))))))\n", "(def arena-typed-let ((n i64 (and (>= n 1) (<= n 1024)))) -> (i64 (= result n))\n", "  (with-arena\n", "    (let* (((v0 !i64-vec) (i64-vec-make n 0))\n", "           ((v1 !i64-vec) (i64-vec-set v0 0 42)))\n", "      (i64-vec-len v1))))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(def f () (let (((x i64) \"bad\")) 0))",
        "(def f () -> i64 (let (((x i64) \"bad\")) 0))",
        "(def f () -> i64 (let* (((x i64) 1) ((x str) x)) 0))",
        "(def f () -> i64 (par-let (((x i64) 1) ((y str) 2)) x))",
        "(def f ((n i64)) -> i64 (let (((x NoSuchType) n)) x))",
        "(def f ((v (vec i64))) -> i64 (let (((x (!vec !vec)) v)) 0))",
        "(def f ((n i64)) -> i64 (let (((x i64 extra) n)) x))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let ok = (if al_truthy(head(ok_r)) { head(bad_r) } else { None });
    xan_st_report("typed-let-bindings", ok, (if al_truthy(ok) { concat("typed let/let*/par-let/!unique/with-arena proved, invalid let types and RHS mismatches rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string()) } else { (if head(ok_r).is_none() { concat("valid typed-let suite failed: ", tail(ok_r).to_string()) } else { tail(bad_r) }) }))
}

/// Verify Wave-8 verifier bug fixes: unguarded def (values ...), bare lambda params, unannotated lambda returns,
/// effectful typed-let auditing, T7 --equiv-orig (values/tuple/fn/!e), and (? T) cond/and/or narrowing.
// !caps: (!io !try)
pub fn xan_st_w8_bug_fixes() -> Val {
    let ok_src = concat("(def good-1v ((x i64)) -> (values i64) (requires (< x 100)) (values (+ x 1)))\n", "(def good-mv ((x i64)) -> (values i64 str) (values x \"ok\"))\n", "(def good-lam-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))\n", "(def mk-typed () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))\n", "(def mk-valid-unann () -> (fn (i64) i64) (lambda ((x i64)) (fx+ x 0)))\n", "(def eff-shadow () -> i64 !io (let (((lambda (fn (i64) i64)) (lambda ((z i64)) -> i64 z))) (lambda 2)))\n", "(def f-cond-opt ((x i64)) -> (? i64) (cond ((> x 0) x)))\n", "(def f-and-val ((x (? i64))) -> bool (and (not (null x)) (> x 0)))\n", "(def f-or-val ((x (? i64))) -> bool (or (null x) (> x 0)))\n", "(def f-or-cond ((x (? i64))) -> i64 (if (or (null x) (> x 0)) 1 0))\n", "(def f-or-else ((x (? i64)) (y (? i64))) -> i64 (if (or (null x) (null y)) 0 (if (and (< x 100) (< y 100) (> x -100) (> y -100)) (+ x y) 0)))\n");
    let ok_r = xan_verify_source(ok_src);
    let bad_srcs = vec![
        "(def prove-false-1v ((v (vec i64))) -> (values i64) (ensures (<= result 1152921504606846975)) (values (vec-get-or v 0 0)))",
        "(def rec-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (rec-mv (- n 1) v)))",
        "(def bad-def-mv ((v (vec i64))) -> (values i64 str) (values (vec-get-or v 0 0) \"ok\"))",
        "(def mk-bad () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))",
        "(def mk-bad-fx () -> (fn (i64) i64) (lambda (x) -> i64 (fx+ x 0)))",
        "(def mk-bad-tup () -> (fn ((tuple i64 str)) i64) (lambda (tp) -> i64 (if (= (vec-len tp) 2) 0 (/ 1 0))))",
        "(def mk-bad-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))",
        "(def mk-bad-ret-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () (values (vec-get-or v 0 0) 0)))",
        "(def eff-bad () -> i64 !io (let (((x i64) (lambda ((v !vec)) -> !vec v))) 0))",
        "(def eff-bad-star () -> i64 !io (let* (((x i64) 1) ((y i64) (lambda ((v !vec)) -> i64 0))) 0))",
        "(def bad-opt-bool ((b (? bool))) -> bool (and (not (null b)) (equal b t)))",
        "(def bad-shadow-null ((x (? i64))) -> bool (let ((null (lambda ((z (? i64))) -> bool nil))) (and (not (null x)) (> x 0))))",
        "(def bad-or-bool ((b (? bool))) -> bool (or (null b) (equal b t)))"
    ];
    let bad_r = xan_st_all_rejected(bad_srcs, 0);
    let eq1 = xan_verify_opt_equiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values n \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"ok\"))");
    let eq2 = xan_verify_opt_equiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 n))");
    let eq3 = xan_verify_opt_equiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e n)");
    let eq_bad1 = xan_verify_opt_equiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 1) \"ok\"))");
    let eq_bad2 = xan_verify_opt_equiv("(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"bad\"))");
    let eq_bad3 = xan_verify_opt_equiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 1)))");
    let eq_bad4 = xan_verify_opt_equiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 1))");
    let eq_bad5 = xan_verify_opt_equiv("(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g (fx+ n 0)))", "(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g n))");
    let eq_bad6 = xan_verify_opt_equiv("(type Foo i64)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 0))", "(type Foo any)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))");
    let eq_ok = if al_truthy(head(eq1)) {
        if al_truthy(head(eq2)) {
            if al_truthy(head(eq3)) {
                (
                    head(eq_bad1).is_none() &&
                    (
                        head(eq_bad2).is_none() &&
                        (
                            head(eq_bad3).is_none() &&
                            (head(eq_bad4).is_none() && (head(eq_bad5).is_none() && head(eq_bad6).is_none()))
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
    let ok = (if al_truthy(head(ok_r)) { (if al_truthy(head(bad_r)) { eq_ok } else { None }) } else { None });
    xan_st_report("w8-bug-fixes", ok, (if al_truthy(ok) { concat("positive=ok rejected=", tail(bad_r).to_string(), "/", xan_proper_list_len(bad_srcs).to_string(), " equiv_valid=3/3 equiv_bad_rejected=6/6") } else { (if head(ok_r).is_none() { concat("positive suite failed: ", tail(ok_r).to_string()) } else { (if head(bad_r).is_none() { tail(bad_r) } else { (if head(eq1).is_none() { concat("eq1 failed: ", tail(eq1).to_string()) } else { (if head(eq2).is_none() { concat("eq2 failed: ", tail(eq2).to_string()) } else { (if head(eq3).is_none() { concat("eq3 failed: ", tail(eq3).to_string()) } else { "an invalid T7 equivalence was unexpectedly accepted" }) }) }) }) }) }))
}

/// Execute all 17 built-in self-test suites (kernel forgeries, contracts, ADTs, modules, gaps, hardening, equiv, reader,
/// CG, or-hygiene, W2 aliases/poly containers, types-audit soundness, else/or patterns, T7 types/effects, R6 soundness, typed let bindings, W8 fixes).
// !caps: (!io !try)
pub fn xan_run_self_test() -> Val {
    let t0 = sys_time_ns();
    let p1 = xan_st_kernel_forgeries();
    let p2 = xan_st_contracts();
    let p3 = xan_st_rec_adt();
    let p4 = xan_st_modules_laws_parity();
    let p5 = xan_st_int_gaps();
    let p6 = xan_st_hardening();
    let p7 = xan_st_opt_equiv();
    let p8 = xan_st_reader();
    let p9 = xan_st_call_graph();
    let p10 = xan_st_r5_or_hygiene();
    let p11 = xan_st_w2_aliases_poly_containers();
    let p12 = xan_st_types_audit_soundness();
    let p13 = xan_st_else_or_patterns();
    let p14 = xan_st_t7_types();
    let p15 = xan_st_r6_soundness_and_regressions();
    let p16 = xan_st_typed_lets();
    let p17 = xan_st_w8_bug_fixes();
    let ok = if al_truthy(p1) {
        if al_truthy(p2) {
            if al_truthy(p3) {
                if al_truthy(p4) {
                    if al_truthy(p5) {
                        if al_truthy(p6) {
                            if al_truthy(p7) {
                                if al_truthy(p8) {
                                    if al_truthy(p9) {
                                        if al_truthy(p10) {
                                            if al_truthy(p11) {
                                                if al_truthy(p12) {
                                                    if al_truthy(p13) {
                                                        if al_truthy(p14) {
                                                            (if al_truthy(p15) { (if al_truthy(p16) { p17 } else { None }) } else { None })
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
    };
    let ms = xan_format_ms((sys_time_ns() - t0));
    print(concat((if al_truthy(ok) { "SELF-TEST ALL PASSED in " } else { "SELF-TEST FAILED in " }), ms, " ms"));
    if al_truthy(ok) {
        0
    } else {
        1
    }
}

/// CLI Argument Parsing & Exported Entrypoint
/// Print CLI usage and summary for alien-verify.
// !caps: !io
pub fn xan_print_help() -> Val {
    print("Usage: alien-verify --file <path> [--equiv-orig <orig.aln>] [--json] [--stats] | --self-test | --help");
    print("  Pure-Alien certifying formal verifier (0 Lean, 0 Python, 0 libc).");
    print("  Checks purity, caps, types, match exhaustiveness, contracts, termination, laws &");
    print("  optimizer equivalence via an untrusted LIA/CC/poly solver gated by an independent kernel.");
    0
}

/// Parse CLI flags (--file, --equiv-orig, --json, --stats, --self-test, --help) into an options map.
pub fn xan_parse_args(args: XanStrList, opts: HashMap<String, Val>) -> XanResPair {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xan_parse_args(rest, map_put(opts, "help", true))
        } else if (a == "--self-test") {
            xan_parse_args(rest, map_put(opts, "self-test", true))
        } else if (a == "--json") {
            xan_parse_args(rest, map_put(opts, "json", true))
        } else if (a == "--stats") {
            xan_parse_args(rest, map_put(opts, "stats", true))
        } else if (a == "--file") {
            if rest.is_none() {
                cons(None, "--file requires a path")
            } else {
                xan_parse_args(tail(rest), map_put(opts, "file", head(rest)))
            }
        } else if (a == "--equiv-orig") {
            if rest.is_none() {
                cons(None, "--equiv-orig requires a path")
            } else {
                xan_parse_args(tail(rest), map_put(opts, "equiv-orig", head(rest)))
            }
        } else {
            xan_err_cat("unknown argument: ", a)
        }
    }
}

/// Exported CLI entrypoint dispatching help, self-test, single-file verification, and --equiv-orig equivalence modes.
// !caps: (!io !fs-ro !try)
pub fn xa_cli_main() -> Val {
    let t0 = sys_time_ns();
    let argv = sys_argv();
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xan_print_help()
    } else {
        let pr = xan_parse_args(args, HashMap::new());
        if head(pr).is_none() {
            xan_err(tail(pr))
        } else {
            let opts = tail(pr);
            if al_truthy(al_map_get_or(opts, "help", None)) {
                xan_print_help()
            } else if al_truthy(al_map_get_or(opts, "self-test", None)) {
                xan_run_self_test()
            } else {
                let fp = al_map_get_or(opts, "file", None);
                let orig_fp = al_map_get_or(opts, "equiv-orig", None);
                if fp.is_none() {
                    xan_err("missing --file <path> (or --self-test)")
                } else if (!al_truthy(xan_regular_file_p(fp))) {
                    xan_err(concat("input file not found: ", fp))
                } else if ((!orig_fp.is_none()) && (!al_truthy(xan_regular_file_p(orig_fp)))) {
                    xan_err(concat("original file not found: ", orig_fp))
                } else if (!orig_fp.is_none()) {
                    let orig_src = read_file(orig_fp);
                    let opt_src = read_file(fp);
                    let er = xan_verify_opt_equiv(orig_src, opt_src);
                    let ms = xan_format_ms((sys_time_ns() - t0));
                    if head(er).is_none() {
                        if al_truthy(opts.get("json")) {
                            print(concat("{\"ok\":false,\"stage\":\"verify-native-equiv\",\"orig\":", xan_json_str(orig_fp), ",\"file\":", xan_json_str(fp), ",\"error\":", xan_json_str(tail(er)), ",\"ms\":", ms, "}"));
                            1
                        } else {
                            xan_err(tail(er))
                        }
                    } else {
                        let v = tail(er);
                        let dcnt = al_at(v, 0);
                        let rwcnt = al_at(v, 1);
                        let vcnt = al_at(v, 2);
                        let ccnt = al_at(v, 3);
                        if al_truthy(opts.get("json")) {
                            print(concat("{\"ok\":true,\"stage\":\"verify-native-equiv\",\"orig\":", xan_json_str(orig_fp), ",\"file\":", xan_json_str(fp), ",\"defuns\":", dcnt.to_string(), ",\"rewritten\":", rwcnt.to_string(), ",\"vcs\":", vcnt.to_string(), ",\"kernel_certs\":", ccnt.to_string(), ",\"ms\":", ms, "}"));
                        } else {
                            print(concat("VERIFY-NATIVE-EQUIV OK defuns=", dcnt.to_string(), " rewritten=", rwcnt.to_string(), " vcs=", vcnt.to_string(), " kernel_certs=", ccnt.to_string(), " ms=", ms));
                        }
                        0
                    }
                } else {
                    let src = read_file(fp);
                    let vr = xan_verify_source(src);
                    let ms = xan_format_ms((sys_time_ns() - t0));
                    if head(vr).is_none() {
                        if al_truthy(opts.get("json")) {
                            print(concat("{\"ok\":false,\"stage\":\"verify-native\",\"file\":", xan_json_str(fp), ",\"error\":", xan_json_str(tail(vr)), ",\"ms\":", ms, "}"));
                            1
                        } else {
                            xan_err(tail(vr))
                        }
                    } else {
                        let v = tail(vr);
                        let dcnt = al_at(v, 0);
                        let scnt = al_at(v, 1);
                        let lcnt = al_at(v, 2);
                        let vcnt = al_at(v, 3);
                        let ccnt = al_at(v, 4);
                        if al_truthy(opts.get("json")) {
                            print(concat("{\"ok\":true,\"stage\":\"verify-native\",\"file\":", xan_json_str(fp), ",\"backend\":\"native\",\"defuns\":", dcnt.to_string(), ",\"specs\":", scnt.to_string(), ",\"laws\":", lcnt.to_string(), ",\"vcs\":", vcnt.to_string(), ",\"kernel_certs\":", ccnt.to_string(), ",\"ms\":", ms, "}"));
                        } else {
                            print(concat("VERIFY-NATIVE OK defuns=", dcnt.to_string(), " specs=", scnt.to_string(), " laws=", lcnt.to_string(), " vcs=", vcnt.to_string(), " kernel_certs=", ccnt.to_string(), " ms=", ms));
                        }
                        0
                    }
                }
            }
        }
    }
}

