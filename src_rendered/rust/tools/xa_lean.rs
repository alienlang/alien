// [Alien pure view (rust) | 827 fns, 0 structs | 58 effectful]
// effects: sys-exec=6, spawn=1
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Hygienic Result short-circuiting binders for (cons t val) / (cons nil err)
// macro
pub fn xal_let_ok(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], sym("res#"), vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xal-let-ok"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Short-circuiting Result binder that maps the first error through err-fn before aborting.
// macro
pub fn xal_let_ok_or(err_fn: Val, bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], vec![err_fn, vec![sym("cdr"), sym("res#")]], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xal-let-ok-or"), err_fn, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Short-circuiting Result binder that collapses any error pair into nil for optional parsers.
// macro
pub fn xal_let_ok_nil(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], None, vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xal-let-ok-nil"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Discovered pure macros (via alien-fmt --discover-macros)
/// Checks whether an AST/IR node pair starts with the given tag symbol.
// macro
pub fn xaln_tag_p(node: Val, tag: Val) -> Val {
    vec![sym("eq"), vec![sym("car"), node], tag]
}

/// Emits a typed Lean binary-operator application when both operands match expected scalar types.
// macro
pub fn xaln_emit_binop(e0: Val, e1: Val, t0: Val, t1: Val, ret_ty: Val, pfx: Val) -> Val {
    vec![sym("let*"), vec![vec![sym("v0#"), e0], vec![sym("v1#"), e1]], vec![sym("if"), vec![sym("and"), vec![sym("not"), vec![sym("null"), sym("v0#")]], vec![sym("not"), vec![sym("null"), sym("v1#")]], vec![sym("xaln-tag-p"), sym("v0#"), t0], vec![sym("xaln-tag-p"), sym("v1#"), t1]], vec![sym("cons"), ret_ty, vec![sym("cat"), pfx, vec![sym("cdr"), sym("v0#")], " ", vec![sym("cdr"), sym("v1#")], ")"]], None]]
}

/// Type aliases for common Alien-to-Lean extractor container, result, and predicate shapes.
pub type XalStrList = Vec<String>;

pub type XalSymList = Vec<Symbol>;

pub type XalStrMap = HashMap<String, String>;

pub type XalStrSet = HashMap<String, bool>;

pub type XalSymSet = HashMap<Symbol, bool>;

pub type XalSymUSet = HashMap<Symbol, bool>;

pub type XalSymIntUMap = HashMap<Symbol, i64>;

pub type XalSymAnyUMap = HashMap<Symbol, Val>;

pub type XalSymListUMap = HashMap<Symbol, Vec<Symbol>>;

pub type XalStrPair = (String, String);

pub type XalResPair = (bool, Val);

pub type XalRes<A> = (bool, A);

pub type XalPred<A> = Box<dyn Fn(A) -> bool>;

/// Discards an error message and returns the empty failure sentinel (nil . nil).
pub fn xal_fail_cons(_msg: Val) -> (bool, Val) {
    cons(None, None)
}

/// Packs an extraction failure message into a 3-slot result vector for callers expecting a triple.
pub fn xal_fail_vec3(msg: String) -> Vec<Val> {
    vec![None, msg, None]
}

/// Writes a string to stdout, stripping a trailing newline because Alien's print appends one.
// !caps: !io
pub fn xal_write_stdout(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, -1) == 10) {
        print((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(s)
    }
}

/// Writes diagnostics to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs)
pub fn xal_write_stderr(s: String) -> Val {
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
        xal_write_stdout(s)
    }
}

/// Prints a prefixed alien-lean error diagnostic to stderr and returns the specified exit status.
// !caps: (!io !fs)
pub fn xal_err_code(msg: String, code: i64) -> i64 {
    xal_write_stderr(concat("alien-lean: error: ", msg, "\n"));
    code
}

/// Prints a prefixed alien-lean error diagnostic to stderr and returns exit code 1.
// !caps: (!io !fs)
pub fn xal_err(msg: String) -> i64 {
    xal_err_code(msg, 1)
}

/// Returns the smaller of two fixnums.
pub fn xal_min2(a: i64, b: i64) -> i64 {
    if (a < b) {
        a
    } else {
        b
    }
}

/// Tail-recursively prepends a reversed list onto a tail list without stack growth.
pub fn xal_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xal_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Concatenates two lists in linear time using tail-recursive reversal.
pub fn xal_append_fast<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xal_rev_append(reverse(xs), ys)
}

/// Tail-recursively checks that every element of a list satisfies a predicate function.
pub fn xal_list_all_p<A>(pred: XalPred<A>, xs: Vec<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(pred(head(xs))) {
        xal_list_all_p(pred, tail(xs))
    } else {
        None
    }
}

/// Tail-recursively maps a function over a list into a reversed accumulator.
pub fn xal_list_map_rev<A, B>(f: impl Fn(A) -> B, xs: Vec<A>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_list_map_rev(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Maps a pure function over a list in linear time preserving element order.
pub fn xal_list_map<A, B>(f: impl Fn(A) -> B, xs: Vec<A>) -> Vec<B> {
    xal_list_map_rev(f, xs, None)
}

/// Tail-recursively counts elements of a proper list, returning -1 if an improper tail is encountered.
pub fn xal_proper_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xal_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Returns the length of a proper list, or -1 for dotted/non-list values.
pub fn xal_proper_list_len(xs: Val) -> i64 {
    xal_proper_list_len_loop(xs, 0)
}

/// Tests whether a value is a nil-terminated proper list.
pub fn xal_proper_list_p(xs: Val) -> bool {
    (xal_proper_list_len(xs) >= 0)
}

/// Validates that a value is a proper list whose elements are all symbols (e.g. law binder lists).
pub fn xal_all_symbols_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && symbolp(head(xs))) {
        xal_all_symbols_p(tail(xs))
    } else {
        None
    }
}

/// Checks the 5-element syntactic shape of law/bidi-law/verify-theorem forms before purity checking.
pub fn xal_law_form_valid_p(f: Val) -> Val {
    if (xal_proper_list_len(f) == 5) {
        if symbolp(head(tail(f))) {
            if (!head(tail(f)).is_none()) {
                (if (!(al_eq(head(tail(f)), true))) { xal_all_symbols_p(nth(2, f)) } else { None })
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

/// Builds a uniform error result for syntactically invalid law or verify-theorem declarations.
pub fn xal_malformed_law(f: Val) -> Val {
    cons(None, concat("Malformed ", head(f).to_string(), ": expected (name (vars...) lhs rhs)"))
}

/// Computes non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
// !caps: !io
pub fn xal_ms_since(t0: Val) -> Val {
    let dt = (sys_time_ns() - t0);
    if (dt < 0) {
        0
    } else {
        al_div(dt, 1000000)
    }
}

/// Formats a nanosecond duration as rounded milliseconds with one decimal digit for CLI timing logs.
pub fn xal_format_ms(dt_ns: Val) -> Val {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Checks via sys-stat that a path exists and is not a directory.
// !caps: !fs-ro
pub fn xal_regular_file_p(path: String) -> bool {
    let st = sys_stat(path);
    ((!st.is_none()) && (!(al_truthy(nth(3, st)))))
}

/// Checks that a path is a regular file with any POSIX execute permission bit (0o111) set.
// !caps: !fs-ro
pub fn xal_executable_p(path: String) -> bool {
    let st = sys_stat(path);
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
}

/// Scans backwards to strip trailing ASCII space, tab, CR, and LF bytes from a string.
pub fn xal_trim_ws_right(s: String, i: i64) -> String {
    if (i <= 0) {
        ""
    } else {
        let c = al_at(s, al_wrap((i - 1)));
        if ((c == 32) || (c == 10) || (c == 13) || (c == 9)) {
            xal_trim_ws_right(s, al_wrap((i - 1)))
        } else {
            (&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Trims trailing ASCII whitespace from a string.
pub fn xal_trim_right(s: String) -> String {
    xal_trim_ws_right(s, s.len())
}

/// Tail-recursively counts newline bytes in a string using fast byte-search scans.
pub fn xal_count_lines_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
    let hit = bytes_find_byte(s, i, 10);
    if (hit < 0) {
        acc
    } else {
        xal_count_lines_loop(s, al_wrap((hit + 1)), n, al_wrap((acc + 1)))
    }
}

/// Counts display lines in emitted Lean source, counting a non-newline-terminated final line.
pub fn xal_count_lines(s: String) -> i64 {
    let n = s.len();
    if (n == 0) {
        0
    } else {
        let nls = xal_count_lines_loop(s, 0, n, 0);
        if (al_at(s, al_wrap((n - 1))) == 10) {
            nls
        } else {
            al_wrap((nls + 1))
        }
    }
}

/// Reports whether a string contains a literal byte substring.
pub fn xal_str_contains_p(hay: String, needle: String) -> bool {
    (string_find(hay, needle, 0) >= 0)
}

/// Reports whether a string starts with a given literal byte prefix.
pub fn xal_str_starts_with_p(s: String, pfx: String) -> bool {
    string_eq_at(s, 0, pfx)
}

/// Joins Lean source fragments in one allocation without building an interleaved list.
pub fn xal_join(items: XalStrList, sep: String) -> String {
    string_join(items, sep)
}

/// Walks a vector backwards to construct its element list in original order.
pub fn xal_vec_to_list_loop<A>(v: Vec<A>, i: i64, acc: Vec<A>) -> Vec<A> {
    if (i < 0) {
        acc
    } else {
        xal_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))
    }
}

/// Converts a vector into a proper list for uniform AST traversal.
pub fn xal_vec_to_list<A>(v: Vec<A>) -> Vec<A> {
    xal_vec_to_list_loop(v, al_wrap((v.len() - 1)), None)
}

/// Source reader.  The extractor MUST read a program exactly as the compiler does, so it uses the builtin `parse-lisp`
/// (the compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, dotted tails,
/// ASCII case folding of symbols) instead of a private re-implementation; a re-implementation drifted (it did not know
/// `|"|`, so `(quote |"|)` read as two atoms and a one-argument `eq` was extracted).  Guarded parsing uses pure `try-parse-lisp`.
/// f64 values have no faithful Lean model (a Lean Float is not the runtime's IEEE double under every operation and the
/// printed form is only opaque), so a float literal anywhere in a program -- code or quoted data -- is rejected here
/// rather than modelled as exact.  (`|1.5|` is a symbol, not a float literal, and is accepted.)
/// Checks that every byte in a string slice is an ASCII decimal digit.
pub fn xal_all_digits(s: String, idx: i64, n: i64) -> bool {
    if (idx >= n) {
        true
    } else {
        let cc = al_at(s, idx);
        if ((cc < 48) || (cc > 57)) {
            None
        } else {
            xal_all_digits(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Recognizes signed or unsigned base-10 integer spellings to distinguish exact ints from floats.
pub fn xal_is_int_str(s: String) -> bool {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        let c0 = al_at(s, 0);
        if ((c0 == 45) && (n > 1)) {
            xal_all_digits(s, 1, n)
        } else {
            xal_all_digits(s, 0, n)
        }
    }
}

/// Iteratively walks parsed S-expressions and vectors to detect any unmodelled f64 literal.
pub fn xal_has_f64_p(stk: Vec<Val>) -> bool {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if f64p(x) {
            true
        } else if pairp(x) {
            xal_has_f64_p(cons(head(x), cons(tail(x), rest)))
        } else if vecp(x) {
            xal_has_f64_p(xal_rev_append(reverse(xal_vec_to_list(x)), rest))
        } else {
            xal_has_f64_p(rest)
        }
    }
}

/// Parses Alien source via the compiler's own parse-lisp reader and fails closed on any f64 literal.
pub fn xal_parse_lisp(src: String) -> XalResPair {
    let forms = parse_lisp(src);
    if al_truthy(xal_has_f64_p(vec![forms])) {
        cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    } else {
        cons(true, forms)
    }
}

/// Parses Alien source with pure `try-parse-lisp`, returning `(t . forms)` or `(nil . msg)` without `!try`.
pub fn xal_parse_lisp_guarded(src: String) -> XalResPair {
    let r = try_parse_lisp(src);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        cons(None, concat("parse error: ", (al_at(r, 1)).to_string()))
    } else if al_truthy(xal_has_f64_p(vec![al_at(r, 1)])) {
        cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    } else {
        cons(true, al_at(r, 1))
    }
}

/// Pushes right-hand-side expressions of let-style bindings onto a traversal worklist.
pub fn xal_push_bind_vals(binds: Val, stk: Val) -> Val {
    if binds.is_none() {
        stk
    } else {
        let b = head(binds);
        if (pairp(b) && pairp(tail(b))) {
            xal_push_bind_vals(tail(binds), cons(head(tail(b)), stk))
        } else {
            xal_push_bind_vals(tail(binds), stk)
        }
    }
}

/// Pushes all test and body expressions from cond clauses onto a traversal worklist.
pub fn xal_push_cond_clauses(clauses: Val, stk: Val) -> Val {
    if clauses.is_none() {
        stk
    } else {
        let cl = head(clauses);
        if pairp(cl) {
            xal_push_cond_clauses(tail(clauses), xal_rev_append(cl, stk))
        } else {
            xal_push_cond_clauses(tail(clauses), stk)
        }
    }
}

/// Recognizes the case-insensitive :when guard keyword inside match clauses.
pub fn xal_when_kw_p(x: Val) -> Val {
    (symbolp(x) && (string_downcase(x.to_string()) == ":when"))
}

/// Returns (vec ok pat has-guard guard body-list)
pub fn xal_split_match_clause(cl: Val) -> Val {
    if ((!pairp(cl)) || (!al_truthy(xal_proper_list_p(cl)))) {
        vec![None, None, None, None, None]
    } else {
        let pat = head(cl);
        let rest = tail(cl);
        if (pairp(rest) && al_truthy(xal_when_kw_p(head(rest)))) {
            if (pairp(tail(rest)) && pairp(tail(tail(rest)))) {
                vec![true, pat, true, nth(1, rest), tail(tail(rest))]
            } else {
                vec![None, None, None, None, None]
            }
        } else {
            vec![true, pat, None, true, rest]
        }
    }
}

/// Pushes body expressions of case clauses (skipping datum key lists) onto a traversal worklist.
pub fn xal_push_case_clauses(clauses: Val, stk: Val) -> Val {
    if clauses.is_none() {
        stk
    } else {
        let cl = head(clauses);
        if (pairp(cl) && pairp(tail(cl))) {
            xal_push_case_clauses(tail(clauses), xal_rev_append(tail(cl), stk))
        } else {
            xal_push_case_clauses(tail(clauses), stk)
        }
    }
}

/// Validates match clause structure and pushes each arm's optional :when guard and body onto the stack.
pub fn xal_push_match_clauses(clauses: Val, stk: Val) -> Val {
    if clauses.is_none() {
        cons(true, stk)
    } else {
        let sr = xal_split_match_clause(head(clauses));
        if (al_at(sr, 0)).is_none() {
            cons(None, None)
        } else {
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body = al_at(sr, 4);
            let __th_1 = (if al_truthy(hasg) { cons(guard, stk) } else { stk });
            let __th_2 = xal_rev_append(body, __th_1);
            xal_push_match_clauses(tail(clauses), __th_2)
        }
    }
}

/// Identifies stateful, I/O, actor, FFI, JIT, or unmodelled float-vector primitives forbidden in pure code.
pub fn xal_impure_op_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = string_downcase(sym_2.to_string());
        if (s == "defvar") {
            true
        } else {
            if (s == "setq") {
                true
            } else {
                if (s == "while") {
                    true
                } else {
                    if (s == "print") {
                        true
                    } else {
                        if (s == "print-err") {
                            true
                        } else {
                            if (s == "write-stdout") {
                                true
                            } else {
                                if (s == "read-file") {
                                    true
                                } else {
                                    if (s == "write-file") {
                                        true
                                    } else {
                                        if (s == "append-file") {
                                            true
                                        } else {
                                            if (s == "bytes-write-file") {
                                                true
                                            } else {
                                                if (s == "bytes-patch-u32") {
                                                    true
                                                } else {
                                                    if (s == "read-line") {
                                                        true
                                                    } else {
                                                        if (s == "mmap-file") {
                                                            true
                                                        } else {
                                                            if (s == "cli-args") {
                                                                true
                                                            } else {
                                                                if (s == "spawn") {
                                                                    true
                                                                } else {
                                                                    if (s == "pmap") {
                                                                        true
                                                                    } else {
                                                                        if (s == "pmap-vec") {
                                                                            true
                                                                        } else {
                                                                            if (s == "pfold") {
                                                                                true
                                                                            } else {
                                                                                if (s == "future") {
                                                                                    true
                                                                                } else {
                                                                                    if (s == "force") {
                                                                                        true
                                                                                    } else {
                                                                                        if (s == "futurep") {
                                                                                            true
                                                                                        } else {
                                                                                            if (s == "self") {
                                                                                                true
                                                                                            } else {
                                                                                                if (s == "send") {
                                                                                                    true
                                                                                                } else {
                                                                                                    if (s == "recv") {
                                                                                                        true
                                                                                                    } else {
                                                                                                        if (s == "recv-timeout") {
                                                                                                            true
                                                                                                        } else {
                                                                                                            if (s == "monitor") {
                                                                                                                true
                                                                                                            } else {
                                                                                                                if (s == "make-pid") {
                                                                                                                    true
                                                                                                                } else {
                                                                                                                    if (s == "xa-write-elf-raw") {
                                                                                                                        true
                                                                                                                    } else {
                                                                                                                        if (s == "xa-try") {
                                                                                                                            true
                                                                                                                        } else {
                                                                                                                            if (s == "error") {
                                                                                                                                true
                                                                                                                            } else {
                                                                                                                                if (s == "return-val") {
                                                                                                                                    true
                                                                                                                                } else {
                                                                                                                                    if (s == "catch-return") {
                                                                                                                                        true
                                                                                                                                    } else {
                                                                                                                                        if (s == "apply") {
                                                                                                                                            true
                                                                                                                                        } else {
                                                                                                                                            if (s == "funcall") {
                                                                                                                                                true
                                                                                                                                            } else {
                                                                                                                                                al_or(
                                                                                                                                                    xal_str_starts_with_p(s, "sys-"),
                                                                                                                                                    || if (s == "proc-spawn") {
                                                                                                                                                        true
                                                                                                                                                    } else {
                                                                                                                                                        if (s == "proc-write") {
                                                                                                                                                            true
                                                                                                                                                        } else {
                                                                                                                                                            if (s == "proc-read-line") {
                                                                                                                                                                true
                                                                                                                                                            } else {
                                                                                                                                                                if (s == "proc-wait") {
                                                                                                                                                                    true
                                                                                                                                                                } else {
                                                                                                                                                                    al_or(
                                                                                                                                                                        xal_str_starts_with_p(s, "unix-"),
                                                                                                                                                                        || al_or(
                                                                                                                                                                            xal_str_starts_with_p(s, "node-"),
                                                                                                                                                                            || al_or(
                                                                                                                                                                                xal_str_starts_with_p(s, "xa-jit-"),
                                                                                                                                                                                || al_or(xal_str_starts_with_p(s, "f64-vec-"), || ((s == "f32-vec-dot") || (s == "f32-vec-sum")))
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                }
                                                                                                                                                            }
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

/// Recognizes pure core special forms accepted by the Lean extractor.
pub fn xal_pure_special_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("quote") {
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
    } else {
        None
    }
}

/// Builtin argument-count ranges, mirrored from the compiler (xa-builtin-info / xa-builtin-arity-range in
/// src/xa_comp_analysis.aln): (min . max), max -1 = unbounded; nil = not checked here (+ * list append vec cat
/// string-append and map accept any count).
pub fn xal_builtin_arity_range(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("/") || __xar_case_k == sym("mod") || __xar_case_k == sym("fx+") || __xar_case_k == sym("fx*") || __xar_case_k == sym("fx/") || __xar_case_k == sym("fxmod") || __xar_case_k == sym("fxand") || __xar_case_k == sym("fxor") || __xar_case_k == sym("fxxor") || __xar_case_k == sym("fxshl") || __xar_case_k == sym("fxshr") || __xar_case_k == sym("<") || __xar_case_k == sym(">") || __xar_case_k == sym("<=") || __xar_case_k == sym(">=") || __xar_case_k == sym("=") || __xar_case_k == sym("fx<") || __xar_case_k == sym("fx>") || __xar_case_k == sym("fx<=") || __xar_case_k == sym("fx>=") || __xar_case_k == sym("fx=") || __xar_case_k == sym("eq") || __xar_case_k == sym("equal") || __xar_case_k == sym("cons") || __xar_case_k == sym("nth") || __xar_case_k == sym("assoc") || __xar_case_k == sym("member") || __xar_case_k == sym("vec-ref") || __xar_case_k == sym("i64-vec-make") || __xar_case_k == sym("i64-vec-ref") || __xar_case_k == sym("f32-vec-make") || __xar_case_k == sym("f32-vec-ref") || __xar_case_k == sym("f32-vec-add") || __xar_case_k == sym("f32-vec-scale") || __xar_case_k == sym("i32-vec-make") || __xar_case_k == sym("i32-vec-ref") || __xar_case_k == sym("i32-vec-add") || __xar_case_k == sym("i32-vec-dot") || __xar_case_k == sym("u8-vec-make") || __xar_case_k == sym("u8-vec-ref") || __xar_case_k == sym("map-get") || __xar_case_k == sym("map-has") || __xar_case_k == sym("map-del") || __xar_case_k == sym("get") || __xar_case_k == sym("has") || __xar_case_k == sym("del") || __xar_case_k == sym("char-code-at") || __xar_case_k == sym("byte") || __xar_case_k == sym("at") || __xar_case_k == sym("list-head-or") {
        cons(2, 2)
    } else if __xar_case_k == sym("car") || __xar_case_k == sym("cdr") || __xar_case_k == sym("cadr") || __xar_case_k == sym("cddr") || __xar_case_k == sym("caar") || __xar_case_k == sym("cdar") || __xar_case_k == sym("reverse") || __xar_case_k == sym("length") || __xar_case_k == sym("null") || __xar_case_k == sym("not") || __xar_case_k == sym("pairp") || __xar_case_k == sym("numberp") || __xar_case_k == sym("symbolp") || __xar_case_k == sym("stringp") || __xar_case_k == sym("vecp") || __xar_case_k == sym("mapp") || __xar_case_k == sym("i64-vecp") || __xar_case_k == sym("f64-vecp") || __xar_case_k == sym("f32-vecp") || __xar_case_k == sym("i32-vecp") || __xar_case_k == sym("u8-vecp") || __xar_case_k == sym("vec-len") || __xar_case_k == sym("i64-vec-from-list") || __xar_case_k == sym("i64-vec-len") || __xar_case_k == sym("i64-vec-sum") || __xar_case_k == sym("f32-vec-from-list") || __xar_case_k == sym("f32-vec-len") || __xar_case_k == sym("i32-vec-from-list") || __xar_case_k == sym("i32-vec-len") || __xar_case_k == sym("i32-vec-sum") || __xar_case_k == sym("u8-vec-from-list") || __xar_case_k == sym("u8-vec-len") || __xar_case_k == sym("u8-vec-sum") || __xar_case_k == sym("map-len") || __xar_case_k == sym("string-length") || __xar_case_k == sym("symbol-to-string") || __xar_case_k == sym("string-to-symbol") || __xar_case_k == sym("sym") || __xar_case_k == sym("number-to-string") || __xar_case_k == sym("str") || __xar_case_k == sym("string-to-number") || __xar_case_k == sym("int") || __xar_case_k == sym("len") {
        cons(1, 1)
    } else if __xar_case_k == sym("vec-set") || __xar_case_k == sym("i64-vec-set") || __xar_case_k == sym("f32-vec-set") || __xar_case_k == sym("i32-vec-set") || __xar_case_k == sym("u8-vec-set") || __xar_case_k == sym("u8-vec-find") || __xar_case_k == sym("map-put") || __xar_case_k == sym("put") || __xar_case_k == sym("substring") || __xar_case_k == sym("sub") || __xar_case_k == sym("map-get-or") || __xar_case_k == sym("get-or") || __xar_case_k == sym("vec-get-or") {
        cons(3, 3)
    } else if __xar_case_k == sym("make-map") {
        cons(0, 0)
    } else if __xar_case_k == sym("-") {
        cons(1, -1)
    } else if __xar_case_k == sym("fx-") {
        cons(1, 2)
    } else {
        None
    }
}

/// Formats a compiler-compatible arity mismatch diagnostic from a builtin's (min . max) range.
pub fn xal_arity_error_text(name: String, rng: (i64, i64), argc: i64) -> String {
    concat("Arity mismatch: ", name, " expects ", (if (head(rng) == tail(rng)) { concat(head(rng).to_string(), (if (head(rng) == 1) { " argument" } else { " arguments" })) } else { (if (tail(rng) < 0) { concat("at least ", head(rng).to_string(), (if (head(rng) == 1) { " argument" } else { " arguments" })) } else { concat(head(rng).to_string(), " to ", tail(rng).to_string(), " arguments") }) }), ", got ", argc.to_string())
}

/// nil when the call is fine (or not a checked builtin), else the compiler's error text
pub fn xal_builtin_arity_problem(hd: Val, args: Val) -> Val {
    let rng = xal_builtin_arity_range(hd);
    if rng.is_none() {
        None
    } else {
        let n = xal_proper_list_len(args);
        if ((n >= head(rng)) && ((tail(rng) < 0) || (n <= tail(rng)))) {
            None
        } else {
            xal_arity_error_text(hd.to_string(), rng, n)
        }
    }
}

/// Whitelists every pure Alien builtin that has a faithful definition in the Lean AVal prelude.
pub fn xal_pure_builtin_p(op: Val) -> Val {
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
    } else if __xar_case_k == sym("list-head-or") {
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
    } else if __xar_case_k == sym("len") {
        true
    } else if __xar_case_k == sym("at") {
        true
    } else {
        None
    }
}

/// Parses a let binding target (either bare sym or typed (sym type)) while rejecting nil/t rebinding.
pub fn xal_let_lhs_parts(lhs: Val) -> Val {
    if (symbolp(lhs) && (!lhs.is_none()) && (!(al_eq(lhs, true)))) {
        cons(lhs, None)
    } else if (pairp(lhs) &&
        (xal_proper_list_len(lhs) == 2) &&
        symbolp(head(lhs)) &&
        (!head(lhs).is_none()) &&
        (!(al_truthy(xaln_tag_p(lhs, true))))) {
        cons(head(lhs), head(tail(lhs)))
    } else {
        None
    }
}

/// Extracts the bound variable symbol from a possibly type-annotated let binding target.
pub fn xal_let_lhs_sym(lhs: Val) -> Val {
    let lp = xal_let_lhs_parts(lhs);
    if lp.is_none() {
        None
    } else {
        head(lp)
    }
}

/// Rejects duplicate binding names (case-insensitively) within parallel let/par-let headers.
pub fn xal_let_binds_no_dup_p(binds: Val, seen: Val) -> Val {
    if binds.is_none() {
        true
    } else {
        let b = head(binds);
        let vs = (if (pairp(b) && (xal_proper_list_len(b) == 2)) { xal_let_lhs_sym(head(b)) } else { None });
        if vs.is_none() {
            None
        } else {
            let key = string_downcase(vs.to_string());
            if seen.contains_key(key) {
                None
            } else {
                xal_let_binds_no_dup_p(tail(binds), map_put(seen, key, true))
            }
        }
    }
}

/// Validates the shape and optional type annotations of all bindings in a let/let*/par-let form.
pub fn xal_valid_let_binds_p(binds: Val, tmap: Val) -> Val {
    if binds.is_none() {
        true
    } else if (!pairp(binds)) {
        None
    } else {
        let b = head(binds);
        if (pairp(b) && (xal_proper_list_len(b) == 2)) {
            let lp = xal_let_lhs_parts(head(b));
            if ((!lp.is_none()) && (tail(lp).is_none() || al_truthy(xal_type_expr_p(tail(lp), tmap)))) {
                xal_valid_let_binds_p(tail(binds), tmap)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Ensures every clause in a cond form is a non-empty proper list.
pub fn xal_valid_clauses_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else if (!pairp(clauses)) {
        None
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl))) {
            xal_valid_clauses_p(tail(clauses))
        } else {
            None
        }
    }
}

/// Records a bindable symbol in the lexical-scope map while ignoring nil and t constants.
pub fn xal_pure_add_sym(s: Val, bnd: XalSymSet) -> XalSymSet {
    if (symbolp(s) && (!s.is_none()) && (!(al_eq(s, true)))) {
        map_put(bnd, s, true)
    } else {
        bnd
    }
}

/// Inserts a list of parameter or binder symbols into the purity checker's lexical environment.
pub fn xal_pure_add_syms(syms: Vec<Val>, bnd: XalSymSet) -> XalSymSet {
    if syms.is_none() {
        bnd
    } else {
        xal_pure_add_syms(tail(syms), xal_pure_add_sym(head(syms), bnd))
    }
}

/// Extends the lexical environment with pattern variables from a list of match sub-patterns.
pub fn xal_pure_add_pat_vars_list(pats: Val, bnd: Val, vmap: Val) -> Val {
    if pats.is_none() {
        bnd
    } else {
        xal_pure_add_pat_vars_list(tail(pats), xal_pure_add_pat_vars(head(pats), bnd, vmap), vmap)
    }
}

/// Adds variables bound by a match pattern (excluding wildcards, quotes, and nullary data ctors) to scope; patterns
/// are pre-normalized by `xal-mnorm-pat`, so any `else` left in a pattern is an ordinary binder.
pub fn xal_pure_add_pat_vars(pat: Val, bnd: Val, vmap: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        bnd
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) ||
            ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            bnd
        } else {
            map_put(bnd, pat, true)
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        if (al_truthy(xaln_tag_p(pat, sym("quote"))) || al_eq(head(pat), sym("__xa_vec_lit"))) {
            bnd
        } else {
            xal_pure_add_pat_vars_list(tail(pat), bnd, vmap)
        }
    } else {
        bnd
    }
}

/// Pushes a list of expressions paired with a shared lexical environment onto the purity worklist.
pub fn xal_pure_push(exprs: Val, bnd: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else {
        xal_pure_push(tail(exprs), bnd, cons(cons(head(exprs), bnd), stk))
    }
}

/// The native comparator first checks object identity and raises on deep trees.
/// A bounded query with only exact scalar leaves is independent of either case.
/// Store a size bound in lexical bindings. Ordinary bindings carry the symbol t.
/// Sums bounded structural sizes across compound key constructor arguments, aborting if budget runs out.
pub fn xal_key_parts_size(args: Val, bnd: Val, budget: Val) -> Val {
    if args.is_none() {
        0
    } else if ((budget <= 0) || (!pairp(args))) {
        None
    } else {
        let n = xal_key_size(head(args), bnd, budget);
        if n.is_none() {
            None
        } else {
            let rest = xal_key_parts_size(tail(args), bnd, al_wrap((budget - n)));
            if rest.is_none() {
                None
            } else {
                al_wrap((n + rest))
            }
        }
    }
}

/// Bounds the structural size of a map/member/assoc key expression to guarantee identity-independent equality.
pub fn xal_key_size(expr: Val, bnd: Val, budget: Val) -> Val {
    if (budget <= 0) {
        None
    } else if (expr.is_none() || al_eq(expr, true) || stringp(expr)) {
        1
    } else if numberp(expr) {
        if al_truthy(xal_is_int_str(expr.to_string())) {
            1
        } else {
            None
        }
    } else if symbolp(expr) {
        let n = bnd.get(expr);
        if (numberp(n) && (n <= budget)) {
            n
        } else {
            None
        }
    } else if (!pairp(expr)) {
        None
    } else if (al_truthy(xaln_tag_p(expr, sym("quote"))) &&
        (xal_proper_list_len(expr) == 2) &&
        (symbolp(head(tail(expr))) || stringp(head(tail(expr))) || head(tail(expr)).is_none())) {
        1
    } else if ((!bnd.contains_key(head(expr))) &&
        al_truthy(member(head(expr), vec![sym("map"), sym("vec"), sym("list"), sym("cons")]))) {
        let n = xal_key_parts_size(tail(expr), bnd, al_wrap((budget - 1)));
        if n.is_none() {
            None
        } else {
            al_wrap((n + 1))
        }
    } else {
        None
    }
}

/// Verifies that every key position in a (map k v ...) literal satisfies the bounded scalar-leaf key check.
pub fn xal_map_literal_keys_ok(args: Val, bnd: Val) -> Val {
    if args.is_none() {
        true
    } else {
        if pairp(args) {
            if pairp(tail(args)) {
                if al_truthy(xal_key_size(head(args), bnd, 64)) {
                    xal_map_literal_keys_ok(tail(tail(args)), bnd)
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

/// Enforces bounded, identity-independent keys on map, member, and assoc calls so Lean and runtime agree.
pub fn xal_verified_keys_p(expr: Val, bnd: Val) -> Val {
    let hd = head(expr);
    if al_eq(hd, sym("map")) {
        xal_map_literal_keys_ok(tail(expr), bnd)
    } else if al_truthy(member(
        hd,
        vec![
            sym("get"),
            sym("map-get"),
            sym("get-or"),
            sym("map-get-or"),
            sym("put"),
            sym("map-put"),
            sym("has"),
            sym("map-has"),
            sym("del"),
            sym("map-del")
        ]
    )) {
        (if pairp(tail(tail(expr))) { xal_key_size(nth(2, expr), bnd, 64) } else { None })
    } else if al_truthy(member(hd, vec![sym("member"), sym("assoc")])) {
        (if pairp(tail(expr)) { xal_key_size(head(tail(expr)), bnd, 64) } else { None })
    } else {
        true
    }
}

/// Refines a lexical variable's key size to 1 in the then-branch of (symbolp x) or (stringp x) guards.
pub fn xal_key_refine_then(test: Val, bnd: Val) -> Val {
    if (pairp(test) &&
        (xal_proper_list_len(test) == 2) &&
        al_truthy(member(head(test), vec![sym("symbolp"), sym("stringp")])) &&
        (!bnd.contains_key(head(test))) &&
        symbolp(head(tail(test))) &&
        bnd.contains_key(head(tail(test)))) {
        map_put(bnd, head(tail(test)), 1)
    } else {
        bnd
    }
}

/// Queues let/let* initializer expressions and propagates bounded key sizes into the body scope.
pub fn xal_pure_push_let_loop(binds: Val, eval_bnd: Val, body_bnd: Val, seq_p: Val, rvals: Val) -> Val {
    if binds.is_none() {
        cons(rvals, body_bnd)
    } else {
        let b = head(binds);
        let vsym = xal_let_lhs_sym(head(b));
        let rvals1 = cons(cons(head(tail(b)), eval_bnd), rvals);
        let size = xal_key_size(head(tail(b)), eval_bnd, 64);
        let body_bnd1 = if (symbolp(vsym) && (!vsym.is_none()) && (!(al_eq(vsym, true)))) {
            map_put(body_bnd, vsym, (if al_truthy(size) { size } else { true }))
        } else {
            body_bnd
        };
        xal_pure_push_let_loop(tail(binds), (if al_truthy(seq_p) { body_bnd1 } else { eval_bnd }), body_bnd1, seq_p, rvals1)
    }
}

/// Schedules let/let*/par-let initializers and body forms in evaluation order for the purity verifier.
pub fn xal_pure_push_let(binds: Val, body: Val, bnd: Val, seq_p: Val, rem: Val) -> Val {
    let lr = xal_pure_push_let_loop(binds, bnd, bnd, seq_p, None);
    let rvals = head(lr);
    let body_bnd = tail(lr);
    let stk1 = xal_pure_push(reverse(body), body_bnd, rem);
    xal_rev_append(rvals, stk1)
}

/// Pushes reversed cond clauses onto the purity stack so clauses are checked left-to-right.
pub fn xal_pure_push_cond_clauses_rev(rclauses: Val, bnd: Val, stk: Val) -> Val {
    if rclauses.is_none() {
        stk
    } else {
        let cl = head(rclauses);
        xal_pure_push_cond_clauses_rev(tail(rclauses), bnd, (if pairp(cl) { xal_pure_push(reverse(cl), bnd, stk) } else { stk }))
    }
}

/// Pushes reversed case clause bodies onto the purity stack without treating key datums as expressions.
pub fn xal_pure_push_case_clauses_rev(rclauses: Val, bnd: Val, stk: Val) -> Val {
    if rclauses.is_none() {
        stk
    } else {
        let cl = head(rclauses);
        xal_pure_push_case_clauses_rev(tail(rclauses), bnd, (if (pairp(cl) && pairp(tail(cl))) { xal_pure_push(reverse(tail(cl)), bnd, stk) } else { stk }))
    }
}

/// Validates reversed match arms and queues each arm's :when guard and body under its pattern bindings.
pub fn xal_pure_push_match_clauses_rev(rclauses: Val, bnd: Val, vmap: Val, stk: Val) -> Val {
    if rclauses.is_none() {
        cons(true, stk)
    } else {
        let sr = xal_split_match_clause(head(rclauses));
        if (al_at(sr, 0)).is_none() {
            cons(None, None)
        } else {
            let arm_bnd = xal_pure_add_pat_vars(al_at(sr, 1), bnd, vmap);
            let stk1 = xal_pure_push(reverse(al_at(sr, 4)), arm_bnd, stk);
            let stk2 = (if al_truthy(al_at(sr, 2)) { cons(cons(al_at(sr, 3), arm_bnd), stk1) } else { stk1 });
            xal_pure_push_match_clauses_rev(tail(rclauses), bnd, vmap, stk2)
        }
    }
}

/// Tail-recursive static purity, arity, key-safety, and model-coverage verifier over an expression worklist.
pub fn xal_check_expr_pure_loop(stk: Val, ctx: Val, allowed: Val, effects: Val, vmap: Val, tmap: Val) -> Val {
    if stk.is_none() {
        cons(true, None)
    } else {
        let item = head(stk);
        let expr = head(item);
        let bnd = tail(item);
        let rem = tail(stk);
        if vecp(expr) {
            xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
        } else if (!pairp(expr)) {
            if ((!symbolp(expr)) || expr.is_none() || al_eq(expr, true) || bnd.contains_key(expr)) {
                xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
            } else if ((!vmap.is_none()) && vmap.contains_key(expr) && (al_at(vmap.get(expr), 2)).is_none()) {
                cons(
                    None,
                    concat("Lean verify error: bare nullary constructor ", expr.to_string(), " is a function value at runtime (write (", expr.to_string(), ") to construct it)")
                )
            } else if (al_truthy(xal_impure_op_p(expr)) || ((!effects.is_none()) && effects.contains_key(expr))) {
                cons(
                    None,
                    concat("Lean verify error: effectful op/function cannot be used as value: ", expr.to_string())
                )
            } else if al_truthy(xal_pure_special_p(expr)) {
                cons(None, concat("Lean verify error: special form cannot be used as value: ", expr.to_string()))
            } else if ((((!allowed.is_none()) && allowed.contains_key(expr)) || al_truthy(xal_pure_builtin_p(expr))) &&
                (!((!vmap.is_none()) && vmap.contains_key(expr) && (al_at(vmap.get(expr), 2)).is_none()))) {
                cons(
                    None,
                    concat("Lean verify error: first-class function value is unsupported: ", expr.to_string())
                )
            } else if al_truthy(xal_known_type_sym_p(expr)) {
                cons(
                    None,
                    concat("Lean verify error: unbound variable ", expr.to_string(), " in ", ctx, " (a type name used as a value, e.g. a return type written after the parameter list; the compiler rejects it with Unbound variable)")
                )
            } else {
                xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
            }
        } else {
            let hd = head(expr);
            if (!symbolp(hd)) {
                cons(None, concat("purity violation in ", ctx, ": non-symbol call head"))
            } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
                xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
            } else if al_truthy(xal_impure_op_p(hd)) {
                cons(
                    None,
                    concat("purity violation in ", ctx, ": forbidden impure form (", hd.to_string(), " ...)")
                )
            } else if (al_eq(hd, sym("if")) && (xal_proper_list_len(expr) == 4)) {
                let test = head(tail(expr));
                xal_check_expr_pure_loop(cons(
                    cons(test, bnd),
                    cons(cons(nth(2, expr), xal_key_refine_then(test, bnd)), cons(cons(nth(3, expr), bnd), rem))
                ), ctx, allowed, effects, vmap, tmap)
            } else if (al_eq(hd, sym("map")) &&
                (bnd.contains_key(sym("make-map")) ||
                    bnd.contains_key(sym("map-put")) ||
                    ((!effects.is_none()) && effects.contains_key(sym("make-map"))) ||
                    ((!effects.is_none()) && effects.contains_key(sym("map-put"))))) {
                cons(None, concat("Lean verify error: shadowed map constructor in ", ctx))
            } else if (!(al_truthy(xal_verified_keys_p(expr, bnd)))) {
                cons(
                    None,
                    concat("Lean verify error: unbounded or identity-sensitive key in ", ctx, " (", hd.to_string(), ")")
                )
            } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) {
                if (al_truthy(xal_proper_list_p(expr)) &&
                    (xal_proper_list_len(expr) >= 3) &&
                    al_truthy(xal_valid_let_binds_p(head(tail(expr)), tmap)) &&
                    (al_eq(hd, sym("let*")) || al_truthy(xal_let_binds_no_dup_p(head(tail(expr)), HashMap::new())))) {
                    xal_check_expr_pure_loop(xal_pure_push_let(head(tail(expr)), tail(tail(expr)), bnd, al_eq(hd, sym("let*")), rem), ctx, allowed, effects, vmap, tmap)
                } else {
                    cons(
                        None,
                        concat("purity violation in ", ctx, ": malformed or duplicate ", hd.to_string(), " bindings")
                    )
                }
            } else if (al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) {
                if (al_truthy(xal_proper_list_p(expr)) &&
                    (xal_proper_list_len(expr) >= 4) &&
                    al_truthy(xal_proper_list_p(head(tail(expr)))) &&
                    al_truthy(xal_all_symbols_p(head(tail(expr)))) &&
                    (!(al_truthy(member(None, head(tail(expr)))))) &&
                    (!(al_truthy(member(true, head(tail(expr))))))) {
                    let prod = nth(2, expr);
                    let body_bnd = xal_pure_add_syms(head(tail(expr)), bnd);
                    let stk1 = xal_pure_push(reverse(tail(tail(tail(expr)))), body_bnd, rem);
                    let stk2 = if (pairp(prod) &&
                            al_truthy(xaln_tag_p(prod, sym("values"))) &&
                            al_truthy(xal_proper_list_p(prod))) {
                        xal_pure_push(reverse(tail(prod)), bnd, stk1)
                    } else {
                        cons(cons(prod, bnd), stk1)
                    };
                    xal_check_expr_pure_loop(stk2, ctx, allowed, effects, vmap, tmap)
                } else {
                    cons(None, concat("purity violation in ", ctx, ": malformed ", hd.to_string(), " form"))
                }
            } else if (al_eq(hd, sym("values")) && (!(xal_proper_list_len(tail(expr)) == 1))) {
                cons(
                    None,
                    concat("unsupported in verified model in ", ctx, ": (values ...) with ", xal_proper_list_len(tail(expr)).to_string(), " value(s) is only modelled as the direct producer of bind/mv-let (the runtime returns only the first value in every other context)")
                )
            } else if al_eq(hd, sym("cond")) {
                if (al_truthy(xal_proper_list_p(expr)) && al_truthy(xal_valid_clauses_p(tail(expr)))) {
                    xal_check_expr_pure_loop(xal_pure_push_cond_clauses_rev(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap)
                } else {
                    cons(None, concat("purity violation in ", ctx, ": malformed cond clauses"))
                }
            } else if al_eq(hd, sym("case")) {
                if (al_truthy(xal_proper_list_p(expr)) &&
                    (xal_proper_list_len(expr) >= 2) &&
                    al_truthy(xal_valid_case_clauses_p(tail(tail(expr)), None))) {
                    let scrut = head(tail(expr));
                    let stk1 = xal_pure_push_case_clauses_rev(reverse(tail(tail(expr))), bnd, rem);
                    xal_check_expr_pure_loop(cons(cons(scrut, bnd), stk1), ctx, allowed, effects, vmap, tmap)
                } else {
                    cons(None, concat("purity violation in ", ctx, ": malformed case form"))
                }
            } else if al_eq(hd, sym("match")) {
                if (al_truthy(xal_proper_list_p(expr)) &&
                    (xal_proper_list_len(expr) >= 2) &&
                    al_truthy(xal_proper_list_p(tail(tail(expr))))) {
                    let scrut = head(tail(expr));
                    let mr = xal_pure_push_match_clauses_rev(reverse(tail(tail(expr))), bnd, vmap, rem);
                    if head(mr).is_none() {
                        cons(
                            None,
                            concat("purity violation in ", ctx, ": malformed match clause (check :when guard and body)")
                        )
                    } else {
                        xal_check_expr_pure_loop(cons(cons(scrut, bnd), tail(mr)), ctx, allowed, effects, vmap, tmap)
                    }
                } else {
                    cons(None, concat("purity violation in ", ctx, ": malformed match form"))
                }
            } else if ((!effects.is_none()) && effects.contains_key(hd)) {
                cons(
                    None,
                    concat("purity violation in ", ctx, ": pure code cannot call effectful function ", hd.to_string(), " (", effects.get(hd), ")")
                )
            } else if (al_truthy(xal_proper_list_p(tail(expr))) &&
                al_truthy(xal_pure_builtin_p(hd)) &&
                (!bnd.contains_key(hd)) &&
                (!((!allowed.is_none()) && allowed.contains_key(hd))) &&
                al_truthy(xal_builtin_arity_problem(hd, tail(expr)))) {
                cons(None, xal_builtin_arity_problem(hd, tail(expr)))
            } else if (al_truthy(xal_pure_special_p(hd)) ||
                al_truthy(xal_pure_builtin_p(hd)) ||
                ((!allowed.is_none()) && allowed.contains_key(hd))) {
                if al_truthy(xal_proper_list_p(tail(expr))) {
                    xal_check_expr_pure_loop(xal_pure_push(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap)
                } else {
                    cons(None, concat("purity violation in ", ctx, ": improper call form (", hd.to_string(), " ...)"))
                }
            } else {
                cons(
                    None,
                    concat("purity violation in ", ctx, ": disallowed or unmodeled op (", hd.to_string(), " ...)")
                )
            }
        }
    }
}

/// Lists collection type names that permit Alien's linear-ownership '!' prefix (e.g. !map, !vec).
pub fn xal_bang_base_p(s: Val) -> Val {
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

/// Lowercases a type name and strips a valid leading linear-ownership '!' sigil.
pub fn xal_unbang_type_str(sym_2: Val) -> Val {
    let s = string_downcase((if symbolp(sym_2) { sym_2.to_string() } else { sym_2 }));
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        let base = (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if al_truthy(xal_bang_base_p(base)) {
            base
        } else {
            s
        }
    } else {
        s
    }
}

/// Recognizes built-in Alien type keywords (scalars, vectors, maps, lists, pairs, pids).
pub fn xal_known_type_sym_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = xal_unbang_type_str(sym_2);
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
                                                                                                    ((s == "val") || ((s == "list") || ((s == "pair") || ((s == "fn") || (s == "function")))))
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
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

/// Typed-i64 guards of the AVal model (see the SOUNDNESS POLICY): the runtime checks every typed i64 parameter and
/// every `-> i64` return against the 61-bit fixnum range (type error for a non-integer, "i64 overflow" outside it).
/// Tests whether a type annotation denotes a 61-bit fixnum-checked integer (i64, int, or fixnum).
pub fn xal_i64_type_p(ty: Val) -> Val {
    if (ty.is_none() || (!symbolp(ty))) {
        None
    } else {
        let s = xal_unbang_type_str(ty);
        ((s == "i64") || ((s == "int") || (s == "fixnum")))
    }
}

/// Collects Lean `aIn61` guard conjuncts for every typed i64 parameter of a function.
pub fn xal_i64_param_conds(params: Val, ptypes: Val, acc: Val) -> Val {
    if (params.is_none() || (!pairp(ptypes))) {
        reverse(acc)
    } else {
        xal_i64_param_conds(tail(params), tail(ptypes), if al_truthy(xal_i64_type_p(head(ptypes))) {
            cons(concat("aIn61 ", xal_lean_var(head(params))), acc)
        } else {
            acc
        })
    }
}

/// Wraps an emitted AVal function body with `aIn61` parameter checks and `aRet61` return check when typed i64.
pub fn xal_fn_i64_guard(d: Val, bstr: Val) -> Val {
    let conds = xal_i64_param_conds(al_at(d, 1), al_at(d, 3), None);
    let body = (if al_truthy(xal_i64_type_p(al_at(d, 4))) { concat("(aRet61 ", bstr, ")") } else { bstr });
    if conds.is_none() {
        body
    } else {
        concat("(aGuard (", xal_join(conds, " && "), ") ", body, ")")
    }
}

/// Field guards of a constructor: raw (all-i64) structs accept the full 64-bit range, every other typed i64 field the 61-bit range.
/// Detects all-i64 ('raw') structs whose fields allow full signed 64-bit integers instead of 61-bit fixnums.
pub fn xal_all_i64_types_p(ftypes: Vec<Val>) -> bool {
    xal_list_all_p((|ty| {
        xal_i64_type_p(ty)
    }), ftypes)
}

/// Builds `aIn61` or `aIn64` guard predicates for all i64-typed fields of a struct or data constructor.
pub fn xal_field_conds(ftypes: Vec<Val>, names: XalStrList, guard_fn: String, acc: XalStrList) -> XalStrList {
    if (names.is_none() || (!pairp(ftypes))) {
        reverse(acc)
    } else {
        xal_field_conds(tail(ftypes), tail(names), guard_fn, if al_truthy(xal_i64_type_p(head(ftypes))) {
            cons(concat(guard_fn, " ", head(names)), acc)
        } else {
            acc
        })
    }
}

/// data-constructor application: bind the already-emitted arguments so the guard and the value share one evaluation.
pub fn xal_data_ctor_wrap(tag: String, ftypes: Vec<Val>, es: XalStrList) -> String {
    let names = xal_data_ctor_names(xal_proper_list_len(es), 1, None);
    let conds = xal_field_conds(ftypes, names, "aIn61", None);
    let elems = cons(concat("AVal.err ", xal_lean_str(tag)), names);
    let vecs = concat("AVal.vec [", xal_join(elems, ", "), "]");
    let inner = if conds.is_none() {
        vecs
    } else {
        concat("aGuard (", xal_join(conds, " && "), ") (", vecs, ")")
    };
    concat("(", xal_data_ctor_lets(names, es), inner, ")")
}

/// Generates temporary Lean let-binder names (__xg1, __xg2, ...) to evaluate constructor args once.
pub fn xal_data_ctor_names(n: i64, i: i64, acc: XalStrList) -> XalStrList {
    if (i > n) {
        reverse(acc)
    } else {
        xal_data_ctor_names(n, al_wrap((i + 1)), cons(concat("__xg", i.to_string()), acc))
    }
}

/// Formats chained Lean `let __xgN := expr;` bindings preceding a guarded data constructor vector.
pub fn xal_data_ctor_lets(names: XalStrList, es: XalStrList) -> String {
    if names.is_none() {
        ""
    } else {
        concat("let ", head(names), " := ", head(es), "; ", xal_data_ctor_lets(tail(names), tail(es)))
    }
}

/// Tail-recursively parses bare, typed (x ty), and refined (x ty pred) parameter declarations.
pub fn xal_parse_param_list_loop(ps: Val, names: Val, types: Val, has_t: Val, preqs: Val) -> Val {
    if ps.is_none() {
        cons(true, vec![reverse(names), reverse(types), has_t, reverse(preqs)])
    } else if (!pairp(ps)) {
        cons(None, None)
    } else {
        let p = head(ps);
        if symbolp(p) {
            xal_parse_param_list_loop(tail(ps), cons(p, names), cons(None, types), has_t, preqs)
        } else if (pairp(p) && (xal_proper_list_len(p) == 2) && symbolp(head(p)) && (!head(p).is_none())) {
            xal_parse_param_list_loop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), true, preqs)
        } else if (pairp(p) && (xal_proper_list_len(p) == 3) && symbolp(head(p)) && (!head(p).is_none())) {
            xal_parse_param_list_loop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), true, cons(nth(2, p), preqs))
        } else {
            cons(None, None)
        }
    }
}

/// Parses a function/struct/variant parameter list into names, type annotations, typed-flag, and preconditions.
pub fn xal_parse_param_list(ps: Val) -> Val {
    xal_parse_param_list_loop(ps, None, None, None, None)
}

/// Recognizes the `->` return-type delimiter symbol in function headers.
pub fn xal_arrow_sym_p(x: Val) -> Val {
    (symbolp(x) && (x.to_string() == "->"))
}

/// Checks whether a form is a symbol starting with `!`, identifying capability annotations.
pub fn xal_sym_bang_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Validates a normalized capability name against Alien's supported effect capabilities.
pub fn xal_cap_name_valid_p(low: Val) -> Val {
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

/// Tests whether a header token is a single `!cap` symbol or a `(!cap1 !cap2 ...)` capability list.
pub fn xal_cap_form_p(c0: Val) -> Val {
    al_or(xal_sym_bang_p(c0), || (if pairp(c0) { xal_sym_bang_p(head(c0)) } else { None }))
}

/// Parses and validates one `!cap` annotation, rejecting the deprecated `!pure` annotation.
pub fn xal_parse_one_cap(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        cons(None, concat("Unknown capability annotation: ", sym_2.to_string()))
    } else {
        let raw = sym_2.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
            cons(None, concat("Unknown capability annotation: ", raw))
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                cons(None, "Capability error: functions are pure by default; !pure is removed")
            } else if al_truthy(xal_cap_name_valid_p(low)) {
                cons(true, low)
            } else {
                cons(None, concat("Unknown capability annotation: ", raw))
            }
        }
    }
}

/// Validates every capability in a parenthesized capability list and formats the normalized spec string.
pub fn xal_parse_cap_list_loop(xs: Val, hasother: Val, acc: Val) -> Val {
    if xs.is_none() {
        if hasother.is_none() {
            cons(None, "Unknown capability annotation: empty capability list")
        } else {
            cons(true, vec![sym("effect"), None, bytes_concat(reverse(cons(")", acc)))])
        }
    } else if (!pairp(xs)) {
        cons(None, "Unknown capability annotation: invalid capability list")
    } else {
        xal_let_ok(pr(xal_parse_one_cap(head(xs)))(), {
            let sep = (if tail(acc).is_none() { "" } else { " " });
            let nacc = cons(head(xs).to_string(), cons(sep, acc));
            xal_parse_cap_list_loop(tail(xs), true, nacc)
        })
    }
}

/// Returns (vec cap-mode cap-err cap-spec)
pub fn xal_parse_fn_cap_spec(c0: Val) -> Val {
    if symbolp(c0) {
        let pr = xal_parse_one_cap(c0);
        if head(pr).is_none() {
            vec![sym("effect"), tail(pr), c0.to_string()]
        } else {
            vec![sym("effect"), None, c0.to_string()]
        }
    } else if (pairp(c0) && al_truthy(xal_proper_list_p(c0))) {
        let res = xal_parse_cap_list_loop(c0, None, vec!["("]);
        if head(res).is_none() {
            vec![sym("effect"), tail(res), ""]
        } else {
            tail(res)
        }
    } else {
        vec![sym("effect"), "Unknown capability annotation: invalid capability spec", ""]
    }
}

/// Validates that every element of a type-argument list is a well-formed Alien type expression.
pub fn xal_type_expr_list_p(xs: Val, tmap: Val, allow_bang: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xal_type_expr_p_with(head(xs), tmap, allow_bang, true))) {
        xal_type_expr_list_p(tail(xs), tmap, allow_bang)
    } else {
        None
    }
}

/// Recognizes valid built-in, parameterized, function, and user-declared Alien type expressions with `!` and type-arg rules.
pub fn xal_type_expr_p_with(expr: Val, tmap: Val, allow_bang: Val, in_arg: Val) -> Val {
    if expr.is_none() {
        in_arg.is_none()
    } else if symbolp(expr) {
        if (al_eq(expr, true) || al_eq(expr, sym("_"))) {
            in_arg.is_none()
        } else if al_truthy(xal_sym_bang_p(expr)) {
            (if al_truthy(allow_bang) { xal_known_type_sym_p(expr) } else { None })
        } else {
            al_or(
                xal_known_type_sym_p(expr),
                || ((!tmap.is_none()) && (tmap.contains_key(expr) && (tmap.get(expr) == 0)))
            )
        }
    } else if (pairp(expr) &&
        al_truthy(xal_proper_list_p(expr)) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_truthy(xaln_tag_p(expr, true))))) {
        let hd = head(expr);
        let args = tail(expr);
        let has_bang = xal_sym_bang_p(hd);
        let s = xal_unbang_type_str(hd);
        let n = xal_proper_list_len(args);
        if al_truthy(has_bang) {
            if al_truthy(allow_bang) {
                (if (s == "vec") { (if (n == 1) { xal_type_expr_p_with(head(args), tmap, None, true) } else { None }) } else { (if (s == "map") { (if (n == 2) { xal_type_expr_list_p(args, tmap, None) } else { None }) } else { None }) })
            } else {
                None
            }
        } else if ((s == "list") || (s == "vec") || (s == "pvec")) {
            (if (n == 1) { xal_type_expr_p_with(head(args), tmap, None, true) } else { None })
        } else if ((s == "map") || (s == "pair")) {
            (if (n == 2) { xal_type_expr_list_p(args, tmap, None) } else { None })
        } else if (s == "values") {
            (if (n >= 1) { xal_type_expr_list_p(args, tmap, None) } else { None })
        } else if (s == "struct") {
            if (n == 1) {
                if symbolp(head(args)) {
                    if (!head(args).is_none()) {
                        if (!(al_eq(head(args), true))) {
                            xal_type_expr_p_with(head(args), tmap, None, true)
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
        } else if ((s == "fn") || (s == "function")) {
            if (n == 2) {
                if al_truthy(xal_proper_list_p(head(args))) {
                    if al_truthy(xal_type_expr_list_p(head(args), tmap, None)) {
                        xal_type_expr_p_with(head(tail(args)), tmap, None, true)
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
            let nt = (if tmap.is_none() { 0 } else { al_map_get_or(tmap, hd, 0) });
            if (nt > 0) {
                (if (n == nt) { xal_type_expr_list_p(args, tmap, None) } else { None })
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Recognizes valid top-level Alien type expressions (allowing top-level `!` uniqueness annotations).
pub fn xal_type_expr_p(expr: Val, tmap: Val) -> Val {
    xal_type_expr_p_with(expr, tmap, true, None)
}

/// Alias delegating type-expression recognition during signature parsing.
pub fn xal_type_expr_head_p(expr: Val, tmap: Val) -> Val {
    xal_type_expr_p(expr, tmap)
}

/// Tail-recursive worklist mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` occur
/// anywhere in a return-refinement candidate, call heads included (V-03: the compiler splits on any mention)?
pub fn xal_ret_mentions_result_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            if (string_downcase(expr.to_string()) == "result") {
                true
            } else {
                xal_ret_mentions_result_loop(rem)
            }
        } else if pairp(expr) {
            let hd = head(expr);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xal_ret_mentions_result_loop(rem)
            } else {
                xal_ret_mentions_result_loop(cons(hd, cons(tail(expr), rem)))
            }
        } else {
            xal_ret_mentions_result_loop(rem)
        }
    }
}

/// Detects whether a candidate return refinement mentions `result` (skipping quoted datums).
pub fn xal_ret_mentions_result_p(expr: Val) -> Val {
    xal_ret_mentions_result_loop(vec![expr])
}

/// Checks whether a 2-element return spec's second item starts with a known refinement predicate head.
pub fn xal_ret_pred_head_p(p0: Val) -> Val {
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
                                                                        (s == "f64<=") ||
                                                                        (
                                                                            (s == "f64>=") ||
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

/// Checks whether a list of type-parameter symbols contains a given lowercased name (e.g. `"result"`).
pub fn xal_tparams_has_name_p(tps: Val, name: Val) -> Val {
    if tps.is_none() {
        None
    } else if (string_downcase(head(tps).to_string()) == name) {
        true
    } else {
        xal_tparams_has_name_p(tail(tps), name)
    }
}

/// Splits a return type `(ty pred)` into base type and postcondition exactly like the compiler's return splitter
/// (xa-split-ret-refinement-tp), so a refinement the compiler checks at runtime is never read as a type (V-03).
pub fn xal_split_ret_refinement_in(rawret: Val, tmap: Val, res_is_tp: Val) -> Val {
    if (pairp(rawret) && (xal_proper_list_len(rawret) == 2)) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let mres = (if (!al_truthy(res_is_tp)) { xal_ret_mentions_result_p(p0) } else { None });
        if (!pairp(p0)) {
            cons(rawret, None)
        } else if (!symbolp(t0)) {
            cons(t0, p0)
        } else {
            let ts = string_downcase(t0.to_string());
            let nt = (if (tmap.is_none() || (!tmap.contains_key(t0))) { 0 } else { tmap.get(t0) });
            if ((ts == "values") || (ts == "fn") || (ts == "struct")) {
                cons(rawret, None)
            } else if (nt > 0) {
                if ((nt == 1) && (!al_truthy(mres)) && al_truthy(xal_type_expr_p_with(p0, tmap, None, true))) {
                    cons(rawret, None)
                } else if al_truthy(mres) {
                    cons(t0, p0)
                } else {
                    cons(rawret, None)
                }
            } else if ((ts == "list") || (ts == "vec") || (ts == "pvec") || (ts == "!vec")) {
                if (al_truthy(mres) || al_truthy(xal_ret_pred_head_p(p0))) {
                    cons(t0, p0)
                } else {
                    cons(rawret, None)
                }
            } else {
                cons(t0, p0)
            }
        }
    } else {
        cons(rawret, None)
    }
}

/// Splits a return type `(ty pred)` when `result` is not shadowed by a generic type parameter.
pub fn xal_split_ret_refinement_with(rawret: Val, tmap: Val) -> Val {
    xal_split_ret_refinement_in(rawret, tmap, None)
}

/// Strips leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` clauses from a function body.
pub fn xal_split_contracts_loop(forms: Val, reqs_rev: Val, ens_rev: Val, decs_rev: Val) -> Val {
    if (pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hd = string_downcase(head(head(forms)).to_string());
        if (hd == "requires") {
            xal_split_contracts_loop(tail(forms), xal_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        } else if (hd == "ensures") {
            xal_split_contracts_loop(tail(forms), reqs_rev, xal_rev_append(tail(head(forms)), ens_rev), decs_rev)
        } else if (hd == "decreases") {
            xal_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xal_rev_append(tail(head(forms)), decs_rev))
        } else {
            vec![reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
        }
    } else {
        vec![reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
    }
}

/// Recognizes reserved type/declaration names forbidden as generic type parameters or type alias names.
pub fn xal_reserved_type_name_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = xal_unbang_type_str(sym_2);
        al_or(
            xal_known_type_sym_p(sym_2),
            || (
                (s == "values") ||
                ((s == "struct") || ((s == "data") || ((s == "type") || ((s == "module") || (s == "import")))))
            )
        )
    }
}

/// Validates a generic type parameter symbol, rejecting constants, wildcards, capabilities, slashes, and builtin types.
pub fn xal_tparam_sym_valid_p(tp: Val) -> Val {
    if symbolp(tp) {
        if (!tp.is_none()) {
            if (!(al_eq(tp, true))) {
                if (!(al_eq(tp, sym("_")))) {
                    {
                        let s = string_downcase(tp.to_string());
                        (
                            (s.len() > 0) &&
                            (
                                (!(al_at(s, 0) == 33)) &&
                                ((xal_last_slash_loop(s, 0, -1) < 0) && (!al_truthy(xal_reserved_type_name_p(tp))))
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

/// Validates a list of generic type parameters, returning `(t . tps)` or `(nil . "Type error: ...")`.
pub fn xal_parse_tparams_checked(tps: Val, nstr: Val, seen: Val, acc: Val) -> Val {
    if tps.is_none() {
        cons(true, reverse(acc))
    } else if (!pairp(tps)) {
        cons(None, concat("Type error: malformed type parameter list in ", nstr))
    } else {
        let tp = head(tps);
        if (!al_truthy(xal_tparam_sym_valid_p(tp))) {
            cons(None, concat("Type error: invalid type parameter ", tp.to_string(), " in ", nstr))
        } else {
            let low = string_downcase(tp.to_string());
            if seen.contains_key(low) {
                cons(None, concat("Type error: duplicate type parameter ", low, " in ", nstr))
            } else {
                xal_parse_tparams_checked(tail(tps), nstr, map_put(seen, low, true), cons(tp, acc))
            }
        }
    }
}

/// Parses a plain `name` or generic `(name tp1 tp2 ...)` function header into `(t . (name . tparams))` or `(nil . "Type error: ...")`.
pub fn xal_parse_defun_header_checked(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true)))) {
        cons(true, cons(hdr, None))
    } else if pairp(hdr) {
        if (!al_truthy(xal_proper_list_p(hdr))) {
            cons(None, concat("Type error: malformed function header ", format_sexp(hdr)))
        } else {
            let fn_ = head(hdr);
            if ((!symbolp(fn_)) || fn_.is_none() || al_eq(fn_, true)) {
                cons(None, concat("Type error: invalid function name in header ", format_sexp(hdr)))
            } else if tail(hdr).is_none() {
                cons(
                    None,
                    concat("Type error: generic function ", fn_.to_string(), " expects at least 1 type parameter")
                )
            } else {
                xal_let_ok((tps(xal_parse_tparams_checked(tail(hdr), fn_.to_string(), HashMap::new(), None)))(), cons(true, cons(fn_, tps)))
            }
        }
    } else {
        cons(None, concat("Type error: invalid function name ", format_sexp(hdr)))
    }
}

/// Parses a plain `Alias` or generic `(Alias tp1 tp2 ...)` type alias header, rejecting reserved/builtin names and bad tparams.
pub fn xal_parse_type_alias_header_checked(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true))) && (!(al_eq(hdr, sym("_"))))) {
        let s = string_downcase(hdr.to_string());
        if ((s.len() == 0) || (al_at(s, 0) == 33) || al_truthy(xal_reserved_type_name_p(hdr))) {
            cons(None, concat("Type error: invalid type alias name ", hdr.to_string()))
        } else {
            cons(true, cons(hdr, None))
        }
    } else if pairp(hdr) {
        if (!al_truthy(xal_proper_list_p(hdr))) {
            cons(None, concat("Type error: malformed type alias header ", format_sexp(hdr)))
        } else {
            let nm = head(hdr);
            if ((!symbolp(nm)) ||
                nm.is_none() ||
                al_eq(nm, true) ||
                al_eq(nm, sym("_")) ||
                al_truthy({
                    let s = string_downcase(nm.to_string());
                    if (s.len() == 0) {
                        true
                    } else {
                        (if (al_at(s, 0) == 33) { true } else { xal_reserved_type_name_p(nm) })
                    }
                })) {
                cons(None, concat("Type error: invalid type alias name ", format_sexp(nm)))
            } else if tail(hdr).is_none() {
                cons(
                    None,
                    concat("Type error: generic type alias ", nm.to_string(), " expects at least 1 type parameter")
                )
            } else {
                xal_let_ok((tps(xal_parse_tparams_checked(tail(hdr), nm.to_string(), HashMap::new(), None)))(), cons(true, cons(nm, tps)))
            }
        }
    } else {
        cons(None, concat("Type error: invalid type alias header ", format_sexp(hdr)))
    }
}

/// Returns nil or (vec nm params body ptypes ret-ty has-t reqs ens decs cap-mode cap-err cap-spec tparams)
pub fn xal_parse_defun_form_with(f: Val, tmap: Val) -> Val {
    if (pairp(f) &&
        (al_truthy(xaln_tag_p(f, sym("defun"))) ||
            al_truthy(xaln_tag_p(f, sym("defun-local"))) ||
            al_truthy(xaln_tag_p(f, sym("def"))) ||
            al_truthy(xaln_tag_p(f, sym("def-")))) &&
        (xal_proper_list_len(f) >= 4)) {
        xal_let_ok_nil(hdr(xal_parse_defun_header_checked(head(tail(f))))(info(xal_parse_param_list(nth(2, f)))), {
            let fnm = head(hdr);
            let tparams = tail(hdr);
            let tmap2 = if tparams.is_none() {
                tmap
            } else {
                xal_tmap_with_tparams((if tmap.is_none() { HashMap::new() } else { tmap }), tparams)
            };
            let params = al_at(info, 0);
            let ptypes = al_at(info, 1);
            let has_pt = al_at(info, 2);
            let preqs = al_at(info, 3);
            let after = tail(tail(tail(f)));
            if (pairp(after) && al_truthy(xal_arrow_sym_p(head(after)))) {
                if (xal_proper_list_len(after) >= 3) {
                    let rr = xal_split_ret_refinement_in(head(tail(after)), tmap2, xal_tparams_has_name_p(tparams, "result"));
                    let ret_ty = head(rr);
                    let ret_pred = tail(rr);
                    let rest1 = tail(tail(after));
                    let hascap = (if pairp(rest1) { xal_cap_form_p(head(rest1)) } else { None });
                    if (al_truthy(hascap) && tail(rest1).is_none()) {
                        None
                    } else {
                        let cvec = if al_truthy(hascap) {
                            xal_parse_fn_cap_spec(head(rest1))
                        } else {
                            vec![sym("pure"), None, ""]
                        };
                        let bforms = (if al_truthy(hascap) { tail(rest1) } else { rest1 });
                        let cinfo = xal_split_contracts_loop(bforms, None, None, None);
                        let reqs = xal_append_fast(preqs, al_at(cinfo, 0));
                        let ens = (if ret_pred.is_none() { al_at(cinfo, 1) } else { cons(ret_pred, al_at(cinfo, 1)) });
                        vec![
                            fnm,
                            params,
                            al_at(cinfo, 3),
                            ptypes,
                            ret_ty,
                            true,
                            reqs,
                            ens,
                            al_at(cinfo, 2),
                            al_at(cvec, 0),
                            al_at(cvec, 1),
                            al_at(cvec, 2),
                            tparams
                        ]
                    }
                } else {
                    None
                }
            } else {
                let hascap = (if pairp(after) { xal_cap_form_p(head(after)) } else { None });
                if (al_truthy(hascap) && tail(after).is_none()) {
                    None
                } else {
                    let cvec = if al_truthy(hascap) {
                        xal_parse_fn_cap_spec(head(after))
                    } else {
                        vec![sym("pure"), None, ""]
                    };
                    let bforms = (if al_truthy(hascap) { tail(after) } else { after });
                    let cinfo = xal_split_contracts_loop(bforms, None, None, None);
                    let reqs = xal_append_fast(preqs, al_at(cinfo, 0));
                    vec![
                        fnm,
                        params,
                        al_at(cinfo, 3),
                        ptypes,
                        None,
                        has_pt,
                        reqs,
                        al_at(cinfo, 1),
                        al_at(cinfo, 2),
                        al_at(cvec, 0),
                        al_at(cvec, 1),
                        al_at(cvec, 2),
                        tparams
                    ]
                }
            }
        })
    } else {
        None
    }
}

/// Parses a def/defun form without a user-defined type map (builtin types only).
pub fn xal_parse_defun_form(f: Val) -> Val {
    xal_parse_defun_form_with(f, None)
}

/// Ensures all generic type parameters on a struct/data declaration are valid and pairwise distinct.
pub fn xal_check_tparams_loop(tps: Val, seen: Val) -> Val {
    if tps.is_none() {
        true
    } else {
        let tp = head(tps);
        if al_truthy(xal_tparam_sym_valid_p(tp)) {
            let low = string_downcase(tp.to_string());
            if (!seen.contains_key(low)) {
                xal_check_tparams_loop(tail(tps), map_put(seen, low, true))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Parses a struct or data header (`Name` or `(Name T1 T2 ...)`) into (type-name . type-params).
pub fn xal_parse_type_header(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true)))) {
        cons(hdr, None)
    } else if (pairp(hdr) &&
        al_truthy(xal_proper_list_p(hdr)) &&
        (xal_proper_list_len(hdr) >= 2) &&
        symbolp(head(hdr)) &&
        (!head(hdr).is_none()) &&
        (!(al_truthy(xaln_tag_p(hdr, true)))) &&
        al_truthy(xal_check_tparams_loop(tail(hdr), HashMap::new()))) {
        cons(head(hdr), tail(hdr))
    } else {
        None
    }
}

/// Pre-scans top-level struct/data forms to map each user type name to its generic arity.
pub fn xal_collect_type_names_loop(forms: Vec<Val>, tmap: XalSymIntUMap) -> XalSymIntUMap {
    if forms.is_none() {
        tmap
    } else {
        let f = head(forms);
        if (pairp(f) &&
            (al_truthy(xaln_tag_p(f, sym("defstruct"))) ||
                al_truthy(xaln_tag_p(f, sym("struct"))) ||
                al_truthy(xaln_tag_p(f, sym("data")))) &&
            (xal_proper_list_len(f) >= 2)) {
            let hdr = xal_parse_type_header(head(tail(f)));
            if (!hdr.is_none()) {
                xal_collect_type_names_loop(tail(forms), map_put(tmap, head(hdr), xal_proper_list_len(tail(hdr))))
            } else {
                xal_collect_type_names_loop(tail(forms), tmap)
            }
        } else {
            xal_collect_type_names_loop(tail(forms), tmap)
        }
    }
}

/// Normalizes both parenthesized `((x i64) (y i64))` and flat `(x i64) (y i64)` defstruct field lists.
pub fn xal_defstruct_raw_fields_with(r2: Val, tmap: Val, tparams: Val) -> Val {
    if r2.is_none() {
        None
    } else if (tail(r2).is_none() && (head(r2).is_none() || pairp(head(r2)))) {
        let f0 = head(r2);
        if f0.is_none() {
            None
        } else if (symbolp(head(f0)) &&
            pairp(tail(f0)) &&
            tail(tail(f0)).is_none() &&
            (al_truthy(xal_known_type_sym_p(head(tail(f0)))) ||
                pairp(head(tail(f0))) ||
                (symbolp(head(tail(f0))) && (xal_last_slash_loop(head(tail(f0)).to_string(), 0, -1) >= 0)) ||
                ((!tparams.is_none()) && (!(member(head(tail(f0)), tparams)).is_none())) ||
                ((!tmap.is_none()) && tmap.contains_key(head(tail(f0)))))) {
            vec![f0]
        } else {
            f0
        }
    } else {
        r2
    }
}

/// Returns nil or (vec sname fields ftypes has-t tparams)
pub fn xal_parse_defstruct_form_with(f: Val, tmap: Val) -> Val {
    if (pairp(f) &&
        (al_truthy(xaln_tag_p(f, sym("defstruct"))) || al_truthy(xaln_tag_p(f, sym("struct")))) &&
        (xal_proper_list_len(f) >= 2)) {
        let hdr = xal_parse_type_header(head(tail(f)));
        if hdr.is_none() {
            None
        } else {
            let sn = head(hdr);
            let tparams = tail(hdr);
            let r2 = tail(tail(f));
            let raw = xal_defstruct_raw_fields_with(r2, tmap, tparams);
            let pres = xal_parse_param_list(raw);
            if (head(pres).is_none() || (!(al_at(tail(pres), 3)).is_none())) {
                None
            } else {
                let info = tail(pres);
                let has_t = al_or(al_at(info, 2), || (!tparams.is_none()));
                vec![sn, al_at(info, 0), al_at(info, 1), has_t, tparams]
            }
        }
    } else {
        None
    }
}

/// Parses a defstruct/struct declaration without an external user-type map.
pub fn xal_parse_defstruct_form(f: Val) -> Val {
    xal_parse_defstruct_form_with(f, None)
}

/// Returns nil or (vec vname fields ftypes)
pub fn xal_parse_data_variant(v: Val) -> Val {
    if (symbolp(v) && (!(al_eq(v, true)))) {
        vec![v, None, None]
    } else if (pairp(v) && al_truthy(xal_proper_list_p(v)) && symbolp(head(v))) {
        let pres = xal_parse_param_list(tail(v));
        if (head(pres).is_none() || (!(al_at(tail(pres), 3)).is_none())) {
            None
        } else {
            let info = tail(pres);
            vec![head(v), al_at(info, 0), al_at(info, 1)]
        }
    } else {
        None
    }
}

/// Parses all variant clauses of a `data` ADT declaration into variant descriptor vectors.
pub fn xal_parse_data_variants_loop(vs: Val, acc: Val) -> Val {
    if vs.is_none() {
        cons(true, reverse(acc))
    } else {
        let vr = xal_parse_data_variant(head(vs));
        if vr.is_none() {
            cons(None, None)
        } else {
            xal_parse_data_variants_loop(tail(vs), cons(vr, acc))
        }
    }
}

/// Returns nil or (vec tname variants tparams) where each variant is (vec vname fields ftypes)
pub fn xal_parse_data_form(f: Val) -> Val {
    if (pairp(f) && al_truthy(xaln_tag_p(f, sym("data"))) && (xal_proper_list_len(f) >= 2)) {
        let hdr = xal_parse_type_header(head(tail(f)));
        if hdr.is_none() {
            None
        } else {
            xal_let_ok_nil((vres(xal_parse_data_variants_loop(tail(tail(f)), None)))(), vec![head(hdr), vres, tail(hdr)])
        }
    } else {
        None
    }
}

/// Finds the index of the final `/` byte in a module-qualified identifier string.
pub fn xal_last_slash_loop(s: String, i: i64, last: i64) -> i64 {
    if (i >= s.len()) {
        last
    } else {
        xal_last_slash_loop(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Splits 'mod/name -> (cons "mod/" "name"), 'name -> (cons "" "name")
pub fn xal_mod_split_prefix(sym_2: Val) -> XalStrPair {
    let s = sym_2.to_string();
    let sl = xal_last_slash_loop(s, 0, -1);
    if (sl < 0) {
        cons("", s)
    } else {
        cons(
            (&s[0..al_wrap((sl + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            (&s[al_wrap((sl + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        )
    }
}

/// Interns a freshly sliced copy of a string as a permanent symbol safe across arena lifetimes.
pub fn xal_sym_perm(s: String) -> Symbol {
    string_to_symbol((&s[0..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Synthesizes the module-preserving constructor symbol `mod/make-Name` for a struct.
pub fn xal_struct_op_sym_make(sn: Val) -> Val {
    let sp = xal_mod_split_prefix(sn);
    xal_sym_perm(concat(head(sp), "make-", tail(sp)))
}

/// Synthesizes the module-preserving predicate symbol `mod/Name-p` for a struct.
pub fn xal_struct_op_sym_pred(sn: Val) -> Val {
    let sp = xal_mod_split_prefix(sn);
    xal_sym_perm(concat(head(sp), tail(sp), "-p"))
}

/// Synthesizes the module-preserving field accessor symbol `mod/Name-field` for a struct.
pub fn xal_struct_op_sym_get(sn: Val, fn_: Val) -> Val {
    let sp = xal_mod_split_prefix(sn);
    xal_sym_perm(concat(head(sp), tail(sp), "-", fn_.to_string()))
}

/// Synthesizes the module-preserving functional updater symbol `mod/Name-with-field` for a struct.
pub fn xal_struct_op_sym_set(sn: Val, fn_: Val) -> Val {
    let sp = xal_mod_split_prefix(sn);
    xal_sym_perm(concat(head(sp), tail(sp), "-with-", fn_.to_string()))
}

/// Registers all generated field getter and `-with-` setter symbols of a struct as allowed pure ops.
pub fn xal_allow_struct_fields(sn: Val, fields: Val, allowed: Val) -> Val {
    if fields.is_none() {
        allowed
    } else {
        let fn_ = head(fields);
        let m1 = map_put(allowed, xal_struct_op_sym_get(sn, fn_), true);
        let m2 = map_put(m1, xal_struct_op_sym_set(sn, fn_), true);
        xal_allow_struct_fields(sn, tail(fields), m2)
    }
}

/// Registers all constructor symbols of a `data` declaration as allowed pure ops.
pub fn xal_allow_data_variants(vs: Val, allowed: Val) -> Val {
    if vs.is_none() {
        allowed
    } else {
        xal_allow_data_variants(tail(vs), map_put(allowed, al_at(head(vs), 0), true))
    }
}

/// Partitions top-level declarations into pure callable symbols (functions/structs/variants) and effectful fns.
pub fn xal_collect_allowed_ops_loop(forms: Val, tmap: Val, allowed: Val, effects: Val, parsed: Val) -> Val {
    if forms.is_none() {
        vec![allowed, effects, reverse(parsed)]
    } else {
        let f = head(forms);
        let drec = xal_parse_defun_form_with(f, tmap);
        let srec = (if drec.is_none() { xal_parse_defstruct_form_with(f, tmap) } else { None });
        let darec = (if (drec.is_none() && srec.is_none()) { xal_parse_data_form(f) } else { None });
        if (!drec.is_none()) {
            let pitem = vec![sym("defun"), f, drec];
            if al_eq(al_at(drec, 9), sym("effect")) {
                xal_collect_allowed_ops_loop(tail(forms), tmap, allowed, map_put(effects, al_at(drec, 0), al_at(drec, 11)), cons(pitem, parsed))
            } else {
                xal_collect_allowed_ops_loop(tail(forms), tmap, map_put(allowed, al_at(drec, 0), true), effects, cons(pitem, parsed))
            }
        } else if (!srec.is_none()) {
            let sn = al_at(srec, 0);
            let m1 = map_put(allowed, xal_struct_op_sym_make(sn), true);
            let m2 = map_put(m1, xal_struct_op_sym_pred(sn), true);
            let m3 = xal_allow_struct_fields(sn, al_at(srec, 1), m2);
            xal_collect_allowed_ops_loop(tail(forms), tmap, m3, effects, cons(vec![sym("struct"), f, srec], parsed))
        } else if (!darec.is_none()) {
            xal_collect_allowed_ops_loop(tail(forms), tmap, xal_allow_data_variants(al_at(darec, 1), allowed), effects, cons(vec![sym("data"), f, darec], parsed))
        } else {
            xal_collect_allowed_ops_loop(tail(forms), tmap, allowed, effects, cons(vec![sym("other"), f, None], parsed))
        }
    }
}

/// Populate the ADT variant-constructor map from already-parsed `'data` entries so purity checks recognize constructors without re-parsing.
pub fn xal_collect_vmap_from_parsed(parsed: Vec<Val>, acc: XalSymAnyUMap) -> XalSymAnyUMap {
    if parsed.is_none() {
        acc
    } else {
        let it = head(parsed);
        if al_eq(al_at(it, 0), sym("data")) {
            let darec = al_at(it, 2);
            xal_collect_vmap_from_parsed(tail(parsed), xal_reg_variants_loop(al_at(darec, 0), al_at(darec, 1), al_at(darec, 2), acc))
        } else {
            xal_collect_vmap_from_parsed(tail(parsed), acc)
        }
    }
}

/// Extends a type-arity map with generic type parameter symbols bound at arity 0.
pub fn xal_tmap_with_tparams(tmap: Val, tps: Val) -> Val {
    if tps.is_none() {
        tmap
    } else {
        xal_tmap_with_tparams(map_put(tmap, head(tps), 0), tail(tps))
    }
}

/// Validates a list of optional type expressions with explicit control over top-level `!` uniqueness annotations.
pub fn xal_check_opt_types_valid_with_p(tys: Val, tmap: Val, allow_bang: Val) -> Val {
    if tys.is_none() {
        true
    } else if (head(tys).is_none() || al_truthy(xal_type_expr_p_with(head(tys), tmap, allow_bang, None))) {
        xal_check_opt_types_valid_with_p(tail(tys), tmap, allow_bang)
    } else {
        None
    }
}

/// Validates a list of optional type expressions (nil entries are untyped and accepted; top-level `!` allowed).
pub fn xal_check_opt_types_valid_p(tys: Val, tmap: Val) -> Val {
    xal_check_opt_types_valid_with_p(tys, tmap, true)
}

/// Validates all field type annotations across every variant of a parsed data declaration (rejecting `!` fields).
pub fn xal_check_variants_types_valid_p(vs: Val, tmap: Val) -> Val {
    if vs.is_none() {
        true
    } else if al_truthy(xal_check_opt_types_valid_with_p(al_at(head(vs), 2), tmap, None)) {
        xal_check_variants_types_valid_p(tail(vs), tmap)
    } else {
        None
    }
}

/// Collects all type parameters declared by generic structs and data types into tmap for defun signature validation.
pub fn xal_collect_all_tparams_tmap(parsed: Val, tmap: Val) -> Val {
    if parsed.is_none() {
        tmap
    } else {
        let it = head(parsed);
        let tag = al_at(it, 0);
        if al_eq(tag, sym("struct")) {
            xal_collect_all_tparams_tmap(tail(parsed), xal_tmap_with_tparams(tmap, al_at(al_at(it, 2), 4)))
        } else if al_eq(tag, sym("data")) {
            xal_collect_all_tparams_tmap(tail(parsed), xal_tmap_with_tparams(tmap, al_at(al_at(it, 2), 2)))
        } else {
            xal_collect_all_tparams_tmap(tail(parsed), tmap)
        }
    }
}

/// Builds an identity substitution map `{tp -> tp}` so active generic type parameters shadow global aliases.
pub fn xal_ta_id_subst(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        xal_ta_id_subst(tail(tps), map_put(acc, head(tps), head(tps)))
    }
}

/// Zips alias type parameters with expanded argument types into a substitution map for alias body instantiation.
pub fn xal_ta_bind_subst(tps: Val, args: Val, acc: Val) -> Val {
    if (tps.is_none() || args.is_none()) {
        acc
    } else {
        xal_ta_bind_subst(tail(tps), tail(args), map_put(acc, head(tps), head(args)))
    }
}

/// Charges the node count of a substituted type tree against the expansion budget, returning -1 on exhaustion.
pub fn xal_ta_charge_size(stk: Val, budget: Val) -> Val {
    if (budget < 0) {
        -1
    } else if stk.is_none() {
        budget
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x) {
            xal_ta_charge_size(cons(head(x), cons(tail(x), rem)), al_wrap((budget - 1)))
        } else {
            xal_ta_charge_size(rem, al_wrap((budget - 1)))
        }
    }
}

/// Expands type aliases across a list of type expressions while threading the remaining expansion budget.
pub fn xal_ta_expand_type_list_budget(xs: Val, amap: Val, subst: Val, active: Val, depth: Val, budget: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, cons(reverse(acc), budget))
    } else {
        xal_let_ok((er(xal_ta_expand_type_budget(head(xs), amap, subst, active, depth, budget)))(), xal_ta_expand_type_list_budget(tail(xs), amap, subst, active, depth, tail(er), cons(head(er), acc)))
    }
}

/// Expands type aliases in one type expression with a shared step/node budget, rejecting cycles, arity errors, and DoS blowups.
pub fn xal_ta_expand_type_budget(ty: Val, amap: Val, subst: Val, active: Val, depth: Val, budget: Val) -> Val {
    if (budget <= 0) {
        cons(None, "Type error: type alias expansion limit exceeded")
    } else if (depth <= 0) {
        cons(None, "Type error: type alias expansion depth exceeded")
    } else if ty.is_none() {
        cons(true, cons(None, al_wrap((budget - 1))))
    } else if symbolp(ty) {
        let b1 = al_wrap((budget - 1));
        if ((!subst.is_none()) && subst.contains_key(ty)) {
            let val = subst.get(ty);
            let b2 = xal_ta_charge_size(vec![val], b1);
            if (b2 < 0) {
                cons(None, "Type error: type alias expansion limit exceeded")
            } else {
                cons(true, cons(val, b2))
            }
        } else if ((!amap.is_none()) && amap.contains_key(ty)) {
            let arec = amap.get(ty);
            let atps = al_at(arec, 1);
            let atarget = al_at(arec, 2);
            if (!atps.is_none()) {
                cons(
                    None,
                    concat("Type error: type alias ", ty.to_string(), " expects ", xal_proper_list_len(atps).to_string(), " type arguments, got 0")
                )
            } else if active.contains_key(ty) {
                cons(None, concat("Type error: cyclic type alias involving ", ty.to_string()))
            } else {
                xal_ta_expand_type_budget(atarget, amap, HashMap::new(), map_put(active, ty, true), al_wrap((depth - 1)), b1)
            }
        } else {
            cons(true, cons(ty, b1))
        }
    } else if (pairp(ty) &&
        al_truthy(xal_proper_list_p(ty)) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        (!(al_truthy(xaln_tag_p(ty, true))))) {
        let hd = head(ty);
        let args = tail(ty);
        let n = xal_proper_list_len(args);
        let s = xal_unbang_type_str(hd);
        let b1 = al_wrap((budget - 1));
        if ((s == "fn") || (s == "function")) {
            if ((n == 2) && al_truthy(xal_proper_list_p(head(args)))) {
                xal_let_ok((ep(xal_ta_expand_type_list_budget(head(args), amap, subst, active, depth, b1, None)))(er(xal_ta_expand_type_budget(head(tail(args)), amap, subst, active, depth, tail(ep)))), cons(true, cons(vec![hd, head(ep), head(er)], tail(er))))
            } else {
                cons(None, concat("Type error: malformed function type ", format_sexp(ty)))
            }
        } else if ((!subst.is_none()) && subst.contains_key(hd)) {
            cons(None, concat("Type error: type parameter ", hd.to_string(), " cannot take type arguments"))
        } else if ((!amap.is_none()) && amap.contains_key(hd)) {
            let arec = amap.get(hd);
            let atps = al_at(arec, 1);
            let atarget = al_at(arec, 2);
            let expected = xal_proper_list_len(atps);
            if (expected == 0) {
                cons(None, concat("Type error: type alias ", hd.to_string(), " takes no type arguments"))
            } else if (!(n == expected)) {
                cons(
                    None,
                    concat("Type error: type alias ", hd.to_string(), " expects ", expected.to_string(), " type arguments, got ", n.to_string())
                )
            } else if active.contains_key(hd) {
                cons(None, concat("Type error: cyclic type alias involving ", hd.to_string()))
            } else {
                xal_let_ok((eargs(xal_ta_expand_type_list_budget(args, amap, subst, active, al_wrap((depth - 1)), b1, None)))(), {
                    let subst2 = xal_ta_bind_subst(atps, head(eargs), HashMap::new());
                    xal_ta_expand_type_budget(atarget, amap, subst2, map_put(active, hd, true), al_wrap((depth - 1)), tail(eargs))
                })
            }
        } else {
            xal_let_ok((eargs(xal_ta_expand_type_list_budget(args, amap, subst, active, depth, b1, None)))(), cons(true, cons(cons(hd, head(eargs)), tail(eargs))))
        }
    } else {
        cons(true, cons(ty, al_wrap((budget - 1))))
    }
}

/// Expands type aliases in one type expression under a fresh 4096-node expansion budget.
pub fn xal_ta_expand_type(ty: Val, amap: Val, subst: Val, active: Val, depth: Val) -> Val {
    xal_let_ok((r(xal_ta_expand_type_budget(ty, amap, subst, active, depth, 4096)))(), cons(true, head(r)))
}

/// Expands type aliases across parameter annotations and refinement predicates of a function or lambda header.
pub fn xal_ta_expand_params(ps: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(true, reverse(acc))
    } else if (!pairp(ps)) {
        cons(true, xal_append_fast(reverse(acc), ps))
    } else {
        let p = head(ps);
        if (pairp(p) &&
            al_truthy(xal_proper_list_p(p)) &&
            (xal_proper_list_len(p) == 2) &&
            symbolp(head(p))) {
            xal_let_ok((et(xal_ta_expand_type(head(tail(p)), amap, subst, HashMap::new(), depth)))(), xal_ta_expand_params(tail(ps), amap, subst, depth, cons(vec![head(p), et], acc)))
        } else if (pairp(p) &&
            al_truthy(xal_proper_list_p(p)) &&
            (xal_proper_list_len(p) == 3) &&
            symbolp(head(p))) {
            xal_let_ok((et(xal_ta_expand_type(head(tail(p)), amap, subst, HashMap::new(), depth)))(ep(xal_ta_expand_expr(nth(2, p), amap, subst, depth))), xal_ta_expand_params(tail(ps), amap, subst, depth, cons(vec![head(p), et, ep], acc)))
        } else {
            xal_ta_expand_params(tail(ps), amap, subst, depth, cons(p, acc))
        }
    }
}

/// Expands type aliases inside typed `let`/`let*`/`par-let` bindings and their initializer expressions.
pub fn xal_ta_expand_let_binds(bnds: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if bnds.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(bnds);
        if (pairp(b) && al_truthy(xal_proper_list_p(b)) && (xal_proper_list_len(b) == 2)) {
            let lhs = head(b);
            let rhs = head(tail(b));
            xal_let_ok((elhs(
                if (pairp(lhs) &&
                        al_truthy(xal_proper_list_p(lhs)) &&
                        (xal_proper_list_len(lhs) == 2) &&
                        symbolp(head(lhs))) {
                    xal_let_ok((et(xal_ta_expand_type(head(tail(lhs)), amap, subst, HashMap::new(), depth)))(), cons(true, vec![head(lhs), et]))
                } else {
                    cons(true, lhs)
                }
            ))(erhs(xal_ta_expand_expr(rhs, amap, subst, depth))), xal_ta_expand_let_binds(tail(bnds), amap, subst, depth, cons(vec![elhs, erhs], acc)))
        } else {
            xal_ta_expand_let_binds(tail(bnds), amap, subst, depth, cons(b, acc))
        }
    }
}

/// Expands type annotations nested inside `cond` clause tests and bodies.
pub fn xal_ta_expand_cond_cls(cls: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl))) {
            xal_let_ok((ecl(xal_ta_expand_expr_list(cl, amap, subst, depth, None)))(), xal_ta_expand_cond_cls(tail(cls), amap, subst, depth, cons(ecl, acc)))
        } else {
            xal_ta_expand_cond_cls(tail(cls), amap, subst, depth, cons(cl, acc))
        }
    }
}

/// Expands type annotations nested inside `case` clause bodies while leaving datum keys intact.
pub fn xal_ta_expand_case_cls(cls: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl)) && pairp(tail(cl))) {
            xal_let_ok((eb(xal_ta_expand_expr_list(tail(cl), amap, subst, depth, None)))(), xal_ta_expand_case_cls(tail(cls), amap, subst, depth, cons(cons(head(cl), eb), acc)))
        } else {
            xal_ta_expand_case_cls(tail(cls), amap, subst, depth, cons(cl, acc))
        }
    }
}

/// Expands type annotations nested inside `match` `:when` guards and arm bodies while preserving patterns.
pub fn xal_ta_expand_match_cls(cls: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(acc))
    } else {
        let cl = head(cls);
        let sr = xal_split_match_clause(cl);
        if (al_at(sr, 0)).is_none() {
            xal_ta_expand_match_cls(tail(cls), amap, subst, depth, cons(cl, acc))
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body = al_at(sr, 4);
            xal_let_ok((eg((if al_truthy(hasg) { xal_ta_expand_expr(guard, amap, subst, depth) } else { cons(true, None) })))(eb(xal_ta_expand_expr_list(body, amap, subst, depth, None))), {
                let ncl = (if al_truthy(hasg) { cons(pat, cons(sym(":when"), cons(eg, eb))) } else { cons(pat, eb) });
                xal_ta_expand_match_cls(tail(cls), amap, subst, depth, cons(ncl, acc))
            })
        }
    }
}

/// Expands type aliases across a list of expressions.
pub fn xal_ta_expand_expr_list(xs: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xal_let_ok((ex(xal_ta_expand_expr(head(xs), amap, subst, depth)))(), xal_ta_expand_expr_list(tail(xs), amap, subst, depth, cons(ex, acc)))
    }
}

/// Recursively expands type aliases inside typed `let`/`lambda` annotations within an expression without altering quoted datums.
pub fn xal_ta_expand_expr(expr: Val, amap: Val, subst: Val, depth: Val) -> Val {
    if ((!pairp(expr)) || (!al_truthy(xal_proper_list_p(expr)))) {
        cons(true, expr)
    } else if (!symbolp(head(expr))) {
        xal_ta_expand_expr_list(expr, amap, subst, depth, None)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
            cons(true, expr)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) &&
            pairp(args) &&
            al_truthy(xal_proper_list_p(head(args)))) {
            xal_let_ok((eb(xal_ta_expand_let_binds(head(args), amap, subst, depth, None)))(ebd(xal_ta_expand_expr_list(tail(args), amap, subst, depth, None))), cons(true, cons(hd, cons(eb, ebd))))
        } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(args) && pairp(tail(args))) {
            xal_let_ok((ep(xal_ta_expand_expr(head(tail(args)), amap, subst, depth)))(ebd(xal_ta_expand_expr_list(tail(tail(args)), amap, subst, depth, None))), cons(true, cons(hd, cons(head(args), cons(ep, ebd)))))
        } else if (al_eq(hd, sym("lambda")) && pairp(args) && al_truthy(xal_proper_list_p(head(args)))) {
            xal_let_ok((ep(xal_ta_expand_params(head(args), amap, subst, depth, None)))(ebd(xal_ta_expand_expr_list(tail(args), amap, subst, depth, None))), cons(true, cons(hd, cons(ep, ebd))))
        } else if al_eq(hd, sym("cond")) {
            xal_let_ok((ec(xal_ta_expand_cond_cls(args, amap, subst, depth, None)))(), cons(true, cons(hd, ec)))
        } else if (al_eq(hd, sym("case")) && pairp(args)) {
            xal_let_ok((es(xal_ta_expand_expr(head(args), amap, subst, depth)))(ec(xal_ta_expand_case_cls(tail(args), amap, subst, depth, None))), cons(true, cons(hd, cons(es, ec))))
        } else if (al_eq(hd, sym("match")) && pairp(args)) {
            xal_let_ok((es(xal_ta_expand_expr(head(args), amap, subst, depth)))(ec(xal_ta_expand_match_cls(tail(args), amap, subst, depth, None))), cons(true, cons(hd, cons(es, ec))))
        } else {
            xal_let_ok((ea(xal_ta_expand_expr_list(args, amap, subst, depth, None)))(), cons(true, cons(hd, ea)))
        }
    }
}

/// Expands type aliases across field type annotations of a `struct` or `data` variant.
pub fn xal_ta_expand_struct_fields(fields: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if fields.is_none() {
        cons(true, reverse(acc))
    } else {
        let fld = head(fields);
        if (pairp(fld) &&
            al_truthy(xal_proper_list_p(fld)) &&
            (xal_proper_list_len(fld) == 2) &&
            symbolp(head(fld))) {
            xal_let_ok((et(xal_ta_expand_type(head(tail(fld)), amap, subst, HashMap::new(), depth)))(), xal_ta_expand_struct_fields(tail(fields), amap, subst, depth, cons(vec![head(fld), et], acc)))
        } else {
            xal_ta_expand_struct_fields(tail(fields), amap, subst, depth, cons(fld, acc))
        }
    }
}

/// Expands type aliases across all variant field types of a `data` declaration.
pub fn xal_ta_expand_data_vars(vs: Val, amap: Val, subst: Val, depth: Val, acc: Val) -> Val {
    if vs.is_none() {
        cons(true, reverse(acc))
    } else {
        let v = head(vs);
        if (pairp(v) && al_truthy(xal_proper_list_p(v)) && symbolp(head(v))) {
            xal_let_ok((ef(xal_ta_expand_struct_fields(tail(v), amap, subst, depth, None)))(), xal_ta_expand_data_vars(tail(vs), amap, subst, depth, cons(cons(head(v), ef), acc)))
        } else {
            xal_ta_expand_data_vars(tail(vs), amap, subst, depth, cons(v, acc))
        }
    }
}

/// Pre-scans top-level forms to validate `def`/`type` headers and index type aliases, `struct`/`data` arities, and Wave 1 tparams.
pub fn xal_ta_collect_loop(forms: Val, amap: Val, aorder: Val, base_tmap: Val, all_tmap: Val, sd_tparams: Val) -> Val {
    if forms.is_none() {
        cons(
            true,
            vec![amap, reverse(aorder), base_tmap, all_tmap, xal_tmap_with_tparams(all_tmap, sd_tparams)]
        )
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "type") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) == 3))) {
                    cons(
                        None,
                        "Type error: malformed type alias (expected (type Name Target) or (type (Name tp1 ...) Target))"
                    )
                } else {
                    xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(), {
                        let aname = head(hr);
                        let atps = tail(hr);
                        let ar = xal_proper_list_len(atps);
                        if amap.contains_key(aname) {
                            cons(None, concat("Type error: duplicate type alias ", aname.to_string()))
                        } else if base_tmap.contains_key(aname) {
                            cons(None, concat("Type error: type alias ", aname.to_string(), " conflicts with type declaration"))
                        } else {
                            xal_ta_collect_loop(tail(forms), map_put(amap, aname, vec![aname, atps, nth(2, f)]), cons(aname, aorder), base_tmap, map_put(all_tmap, aname, ar), sd_tparams)
                        }
                    })
                }
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
                if (al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2)) {
                    let hdr = xal_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
                    } else {
                        let tn = head(hdr);
                        let tps = tail(hdr);
                        let ar = xal_proper_list_len(tail(hdr));
                        if amap.contains_key(tn) {
                            cons(None, concat("Type error: type alias ", tn.to_string(), " conflicts with type declaration"))
                        } else {
                            xal_ta_collect_loop(tail(forms), amap, aorder, map_put(base_tmap, tn, ar), map_put(all_tmap, tn, ar), xal_rev_append(tps, sd_tparams))
                        }
                    }
                } else {
                    xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if (al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2)) {
                    xal_let_ok(_hr(xal_parse_defun_header_checked(head(tail(f))))(), xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams))
                } else {
                    xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
                }
            } else {
                xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
            }
        } else {
            xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
        }
    }
}

/// Validates every declared type alias for direct/mutual cycles, arity errors, and well-formed expanded targets.
pub fn xal_ta_validate_all(aorder: Val, amap: Val, base_tmap: Val) -> Val {
    if aorder.is_none() {
        cons(true, None)
    } else {
        let aname = head(aorder);
        let arec = amap.get(aname);
        let atps = al_at(arec, 1);
        let atarget = al_at(arec, 2);
        let id_subst = xal_ta_id_subst(atps, HashMap::new());
        xal_let_ok((et(xal_ta_expand_type(atarget, amap, id_subst, map_put(HashMap::new(), aname, true), 64)))(), if ((!et.is_none()) &&
                (!(al_eq(et, true))) &&
                (!(al_eq(et, sym("_")))) &&
                al_truthy(xal_type_expr_p(et, xal_tmap_with_tparams(base_tmap, atps)))) {
            xal_ta_validate_all(tail(aorder), amap, base_tmap)
        } else {
            cons(None, concat("Type error: invalid target type in type alias ", aname.to_string()))
        })
    }
}

/// Rewrites all top-level declarations and expressions with type aliases expanded, dropping `(type ...)` forms.
pub fn xal_ta_rw_forms_loop(forms: Val, amap: Val, all_tmap: Val, wave1_tmap: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xal_proper_list_p(f)) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "type") {
                xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, acc)
            } else if (hn == "export") {
                xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
                if hdr.is_none() {
                    xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                } else {
                    let tparams = tail(hdr);
                    let subst = xal_ta_id_subst(tparams, HashMap::new());
                    let fields = xal_defstruct_raw_fields_with(tail(tail(f)), all_tmap, tparams);
                    xal_let_ok((ef(xal_ta_expand_struct_fields(fields, amap, subst, 64, None)))(), {
                        let nf = if (pairp(ef) && tail(ef).is_none() && pairp(head(ef))) {
                            vec![head(f), head(tail(f)), ef]
                        } else {
                            cons(head(f), cons(head(tail(f)), ef))
                        };
                        xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(nf, acc))
                    })
                }
            } else if (hn == "data") {
                let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
                if hdr.is_none() {
                    xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                } else {
                    let subst = xal_ta_id_subst(tail(hdr), HashMap::new());
                    xal_let_ok((ev(xal_ta_expand_data_vars(tail(tail(f)), amap, subst, 64, None)))(), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(cons(sym("data"), cons(head(tail(f)), ev)), acc)))
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if ((xal_proper_list_len(f) < 4) || (!(al_truthy(xal_proper_list_p(nth(2, f)))))) {
                    xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                } else {
                    xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(), {
                        let tparams = tail(hr);
                        let subst = xal_ta_id_subst(tparams, HashMap::new());
                        let tmap_fn = (if tparams.is_none() { wave1_tmap } else { xal_tmap_with_tparams(all_tmap, tparams) });
                        let res_is_tp = xal_tparams_has_name_p(tparams, "result");
                        xal_let_ok((ep(xal_ta_expand_params(nth(2, f), amap, subst, 64, None)))(), {
                            let sig = xal_mod_split_defun_sig(tail(tail(tail(f))));
                            let hasret = al_at(sig, 0);
                            let hascap = al_at(sig, 2);
                            let rawcap = al_at(sig, 3);
                            xal_let_ok((er(
                                if al_truthy(hasret) {
                                    {
                                        let rr = xal_split_ret_refinement_in(al_at(sig, 1), tmap_fn, res_is_tp);
                                        let rt0 = head(rr);
                                        let rp0 = tail(rr);
                                        xal_let_ok((ert(xal_ta_expand_type(rt0, amap, subst, HashMap::new(), 64)))(), if rp0.is_none() {
                                            cons(true, ert)
                                        } else {
                                            xal_let_ok((erp(xal_ta_expand_expr(rp0, amap, subst, 64)))(), cons(true, vec![ert, erp]))
                                        })
                                    }
                                } else {
                                    cons(true, None)
                                }
                            ))(eb(xal_ta_expand_expr_list(al_at(sig, 4), amap, subst, 64, None))), {
                                let withcap = (if al_truthy(hascap) { cons(rawcap, eb) } else { eb });
                                let nrest = (if al_truthy(hasret) { cons(sym("->"), cons(er, withcap)) } else { withcap });
                                let nf = cons(head(f), cons(head(tail(f)), cons(ep, nrest)));
                                xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(nf, acc))
                            })
                        })
                    })
                }
            } else if ((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) {
                if al_truthy(xal_law_form_valid_p(f)) {
                    xal_let_ok((el(xal_ta_expand_expr(nth(3, f), amap, HashMap::new(), 64)))(er(xal_ta_expand_expr(nth(4, f), amap, HashMap::new(), 64))), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(vec![head(f), head(tail(f)), nth(2, f), el, er], acc)))
                } else {
                    xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                }
            } else {
                xal_let_ok((ex(xal_ta_expand_expr(f, amap, HashMap::new(), 64)))(), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(ex, acc)))
            }
        } else {
            xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
        }
    }
}

/// Validates function type-parameter headers and expands all `(type ...)` aliases across a program before purity/type checks.
pub fn xal_expand_type_aliases(forms: Val) -> Val {
    xal_let_ok((col(xal_ta_collect_loop(forms, HashMap::new(), None, HashMap::new(), HashMap::new(), None)))(), {
        let amap = al_at(col, 0);
        let aorder = al_at(col, 1);
        let base_tmap = al_at(col, 2);
        let all_tmap = al_at(col, 3);
        let wave1_tmap = al_at(col, 4);
        if aorder.is_none() {
            cons(true, forms)
        } else {
            xal_let_ok((_ok(xal_ta_validate_all(aorder, amap, base_tmap)))(), xal_ta_rw_forms_loop(forms, amap, all_tmap, wave1_tmap, None))
        }
    })
}

/// Enforce Lean-extraction purity and type-annotation validity across pre-parsed `defun`, `struct`, `data`, laws, and top-level forms.
pub fn xal_verify_purity_with_parsed(parsed: Val, tmap: Val, fn_tmap: Val, allowed: Val, effects: Val, vmap: Val) -> Val {
    if parsed.is_none() {
        cons(true, None)
    } else {
        let it = head(parsed);
        let tag = al_at(it, 0);
        let f = al_at(it, 1);
        if al_eq(tag, sym("defun")) {
            let drec = al_at(it, 2);
            let ftps = al_at(drec, 12);
            let local_fn_tmap = (if ftps.is_none() { fn_tmap } else { xal_tmap_with_tparams(tmap, ftps) });
            if (!(al_at(drec, 10)).is_none()) {
                cons(None, al_at(drec, 10))
            } else if (!(al_truthy(xal_check_opt_types_valid_p(al_at(drec, 3), local_fn_tmap)) &&
                ((al_at(drec, 4)).is_none() || al_truthy(xal_type_expr_p(al_at(drec, 4), local_fn_tmap))))) {
                cons(None, concat("invalid type annotation in defun ", (al_at(drec, 0)).to_string()))
            } else if al_eq(al_at(drec, 9), sym("effect")) {
                xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            } else {
                let fname = (al_at(drec, 0)).to_string();
                let bnd0 = xal_pure_add_syms(al_at(drec, 1), HashMap::new());
                let ens_bnd = map_put(bnd0, sym("result"), true);
                let stk0 = xal_pure_push(reverse(al_at(drec, 2)), bnd0, None);
                let stk1 = xal_pure_push(reverse(al_at(drec, 8)), bnd0, stk0);
                let stk2 = xal_pure_push(reverse(al_at(drec, 7)), ens_bnd, stk1);
                let stk3 = xal_pure_push(reverse(al_at(drec, 6)), bnd0, stk2);
                xal_let_ok((res(xal_check_expr_pure_loop(stk3, concat("defun ", fname), allowed, effects, vmap, local_fn_tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
            }
        } else if al_eq(tag, sym("struct")) {
            let srec = al_at(it, 2);
            let tm2 = xal_tmap_with_tparams(tmap, al_at(srec, 4));
            if al_truthy(xal_check_opt_types_valid_with_p(al_at(srec, 2), tm2, None)) {
                xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            } else {
                cons(None, concat("invalid type annotation in struct ", (al_at(srec, 0)).to_string()))
            }
        } else if al_eq(tag, sym("data")) {
            let darec = al_at(it, 2);
            let tm2 = xal_tmap_with_tparams(tmap, al_at(darec, 2));
            if al_truthy(xal_check_variants_types_valid_p(al_at(darec, 1), tm2)) {
                xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            } else {
                cons(None, concat("invalid type annotation in data ", (al_at(darec, 0)).to_string()))
            }
        } else if (!pairp(f)) {
            if (vecp(f) || symbolp(f)) {
                xal_let_ok((res(xal_check_expr_pure_loop(vec![cons(f, HashMap::new())], "top-level", allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
            } else {
                xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            }
        } else {
            let hd = head(f);
            if al_truthy(xal_impure_op_p(hd)) {
                cons(
                    None,
                    concat("purity violation at top level: forbidden impure form (", hd.to_string(), " ...)")
                )
            } else if al_eq(hd, sym("export")) {
                xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            } else if (al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem"))) {
                if al_truthy(xal_law_form_valid_p(f)) {
                    let lname = head(tail(f)).to_string();
                    let lbnd = xal_pure_add_syms(nth(2, f), HashMap::new());
                    let stk0 = xal_pure_push(vec![nth(4, f), nth(3, f)], lbnd, None);
                    xal_let_ok((res(xal_check_expr_pure_loop(stk0, concat("law ", lname), allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
                } else {
                    xal_malformed_law(f)
                }
            } else {
                xal_let_ok((res(xal_check_expr_pure_loop(vec![cons(f, HashMap::new())], "top-level", allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
            }
        }
    }
}

/// Detects top-level declarations that shadow a modeled builtin or special form, which would break soundness.
pub fn xal_modeled_name_conflict(names: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let name = head(names);
        if (al_truthy(xal_pure_builtin_p(name)) || al_truthy(xal_pure_special_p(name))) {
            name
        } else {
            xal_modeled_name_conflict(tail(names))
        }
    }
}

/// Single-pass purity gate and top-level parser that expands type aliases, rejects shadowed modeled operators, verifies purity in a scratch arena, and returns parsed records.
pub fn xal_verify_purity_and_parse(forms0: Val) -> Val {
    xal_let_ok(forms(xal_expand_type_aliases(forms0))(), {
        let tmap = xal_collect_type_names_loop(forms, HashMap::new());
        let ae = xal_collect_allowed_ops_loop(forms, tmap, HashMap::new(), HashMap::new(), None);
        let allowed = al_at(ae, 0);
        let effects = al_at(ae, 1);
        let parsed = al_at(ae, 2);
        let vmap = xal_collect_vmap_from_parsed(parsed, HashMap::new());
        let fn_tmap = xal_collect_all_tparams_tmap(parsed, tmap);
        let conflict = al_or(
            xal_modeled_name_conflict(map_keys(allowed)),
            || xal_modeled_name_conflict(map_keys(effects))
        );
        if conflict.is_none() {
            let ok_r = xal_verify_purity_with_parsed(parsed, tmap, fn_tmap, allowed, effects, vmap);
            if head(ok_r).is_none() {
                ok_r
            } else {
                cons(true, cons(tmap, parsed))
            }
        } else {
            cons(None, concat("Lean verify error: declaration shadows modeled operator ", conflict.to_string()))
        }
    })
}

/// Top-level purity-verification pass: collects type/op tables, rejects builtin shadowing, and checks all forms.
pub fn xal_verify_purity_loop(forms: Val) -> Val {
    let r = xal_verify_purity_and_parse(forms);
    if head(r).is_none() {
        r
    } else {
        cons(true, None)
    }
}

/// Inserts each variant of a `data` declaration into the extractor's variant metadata map.
pub fn xal_reg_variants_loop(tname: Symbol, vs: Vec<Val>, tparams: XalSymList, vmap: XalSymAnyUMap) -> XalSymAnyUMap {
    if vs.is_none() {
        vmap
    } else {
        let v = head(vs);
        let vname = al_at(v, 0);
        let fields = al_at(v, 1);
        let ftypes = al_at(v, 2);
        xal_reg_variants_loop(tname, tail(vs), tparams, map_put(vmap, vname, vec![tname, vname, fields, ftypes, tparams]))
    }
}

/// Registers typed struct field getters and functional updaters in the struct-op dispatch table.
pub fn xal_reg_struct_ops_fields(sn: Symbol, fields: XalSymList, ftypes: Vec<Val>, tparams: XalSymList, sop_map: XalSymAnyUMap) -> XalSymAnyUMap {
    if fields.is_none() {
        sop_map
    } else {
        let fn_ = head(fields);
        let ft = al_list_head_or(ftypes, None);
        let gsym = xal_struct_op_sym_get(sn, fn_);
        let ssym = xal_struct_op_sym_set(sn, fn_);
        let m1: XalSymAnyUMap = map_put(sop_map, gsym, vec![sym("get"), sn, fn_, ft, tparams]);
        let m2: XalSymAnyUMap = map_put(m1, ssym, vec![sym("set"), sn, fn_, ft, tparams]);
        xal_reg_struct_ops_fields(sn, tail(fields), (if pairp(ftypes) { tail(ftypes) } else { None }), tparams, m2)
    }
}

/// Registers constructor and field ops for typed structs so the typed Lean emitter can lower them directly.
pub fn xal_reg_struct_ops(srec: Vec<Val>, sop_map: XalSymAnyUMap) -> XalSymAnyUMap {
    if (al_at(srec, 3)).is_none() {
        sop_map
    } else {
        let sn = al_at(srec, 0);
        let fields = al_at(srec, 1);
        let ftypes = al_at(srec, 2);
        let tparams = al_at(srec, 4);
        let mksym = xal_struct_op_sym_make(sn);
        let m1: XalSymAnyUMap = map_put(sop_map, mksym, vec![sym("make"), sn, fields, ftypes, tparams]);
        xal_reg_struct_ops_fields(sn, fields, ftypes, tparams, m1)
    }
}

/// Partition pre-parsed top-level records into pure defuns, type declarations, laws, and other expressions while indexing def/struct/data/variant/struct-op maps.
pub fn xal_collect_parsed_loop(parsed: Vec<Val>, defuns: Vec<Val>, tdecls: Vec<Val>, laws: Vec<Val>, top_other: Vec<Val>, def_map: XalSymAnyUMap, struct_map: XalSymAnyUMap, data_map: XalSymAnyUMap, variant_map: XalSymAnyUMap, sop_map: XalSymAnyUMap) -> Val {
    if parsed.is_none() {
        (reverse(defuns), reverse(tdecls), reverse(laws), def_map, vec![struct_map, data_map, variant_map, sop_map], reverse(top_other))
    } else {
        let it = head(parsed);
        let tag = al_at(it, 0);
        let f = al_at(it, 1);
        if al_eq(tag, sym("defun")) {
            let drec = al_at(it, 2);
            if al_eq(al_at(drec, 9), sym("effect")) {
                xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, top_other, def_map, struct_map, data_map, variant_map, sop_map)
            } else {
                let nm = al_at(drec, 0);
                xal_collect_parsed_loop(tail(parsed), cons(drec, defuns), tdecls, laws, top_other, map_put(def_map, nm, drec), struct_map, data_map, variant_map, sop_map)
            }
        } else if al_eq(tag, sym("struct")) {
            let srec = al_at(it, 2);
            let sn = al_at(srec, 0);
            xal_collect_parsed_loop(tail(parsed), defuns, cons(cons(sym("struct"), srec), tdecls), laws, top_other, def_map, map_put(struct_map, sn, srec), data_map, variant_map, xal_reg_struct_ops(srec, sop_map))
        } else if al_eq(tag, sym("data")) {
            let darec = al_at(it, 2);
            let tn = al_at(darec, 0);
            let vs = al_at(darec, 1);
            let tps = al_at(darec, 2);
            xal_collect_parsed_loop(tail(parsed), defuns, cons(cons(sym("data"), darec), tdecls), laws, top_other, def_map, struct_map, map_put(data_map, tn, darec), xal_reg_variants_loop(tn, vs, tps, variant_map), sop_map)
        } else if (pairp(f) &&
            (al_truthy(xaln_tag_p(f, sym("law"))) ||
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) ||
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) &&
            (xal_proper_list_len(f) >= 5) &&
            symbolp(head(tail(f)))) {
            xal_collect_parsed_loop(tail(parsed), defuns, tdecls, cons(f, laws), top_other, def_map, struct_map, data_map, variant_map, sop_map)
        } else if (pairp(f) && al_truthy(xaln_tag_p(f, sym("export")))) {
            xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, top_other, def_map, struct_map, data_map, variant_map, sop_map)
        } else {
            xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, cons(f, top_other), def_map, struct_map, data_map, variant_map, sop_map)
        }
    }
}

/// Prepends an element to a small list only if it is not already present.
pub fn xal_add_uniq<A>(x: A, xs: Vec<A>) -> Vec<A> {
    if al_truthy(member(x, xs)) {
        xs
    } else {
        cons(x, xs)
    }
}

/// Walks an expression worklist to collect all distinct user-defined functions called in a body.
pub fn xal_collect_calls_loop(stk: Val, def_map: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if (!pairp(expr)) {
            xal_collect_calls_loop(rem, def_map, acc)
        } else {
            let hd = head(expr);
            if (!symbolp(hd)) {
                xal_collect_calls_loop(xal_rev_append(expr, rem), def_map, acc)
            } else if al_eq(hd, sym("quote")) {
                xal_collect_calls_loop(rem, def_map, acc)
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
                pairp(tail(expr))) {
                let binds = head(tail(expr));
                let body = tail(tail(expr));
                let stk1 = xal_rev_append(body, rem);
                let stk2 = (if al_truthy(xal_proper_list_p(binds)) { xal_push_bind_vals(binds, stk1) } else { stk1 });
                xal_collect_calls_loop(stk2, def_map, acc)
            } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
                pairp(tail(expr)) &&
                pairp(tail(tail(expr)))) {
                xal_collect_calls_loop(xal_rev_append(tail(tail(expr)), rem), def_map, acc)
            } else if al_eq(hd, sym("cond")) {
                xal_collect_calls_loop(xal_push_cond_clauses(tail(expr), rem), def_map, acc)
            } else if (al_eq(hd, sym("case")) && pairp(tail(expr))) {
                let scrut = head(tail(expr));
                let stk1 = xal_push_case_clauses(tail(tail(expr)), rem);
                xal_collect_calls_loop(cons(scrut, stk1), def_map, acc)
            } else if (al_eq(hd, sym("match")) && pairp(tail(expr))) {
                let scrut = head(tail(expr));
                let mr = xal_push_match_clauses(tail(tail(expr)), rem);
                let stk1 = (if al_truthy(head(mr)) { tail(mr) } else { xal_push_case_clauses(tail(tail(expr)), rem) });
                xal_collect_calls_loop(cons(scrut, stk1), def_map, acc)
            } else {
                let acc1 = (if def_map.contains_key(hd) { xal_add_uniq(hd, acc) } else { acc });
                if al_truthy(xal_proper_list_p(tail(expr))) {
                    xal_collect_calls_loop(xal_rev_append(tail(expr), rem), def_map, acc1)
                } else {
                    xal_collect_calls_loop(rem, def_map, acc1)
                }
            }
        }
    }
}

/// Omit functions without callees so the SCC pass can skip terminal edges.
pub fn xal_build_callgraph_loop(defuns: Vec<Val>, def_map: Val, cg: XalSymListUMap) -> XalSymListUMap {
    if defuns.is_none() {
        cg
    } else {
        let d = head(defuns);
        let nm = al_at(d, 0);
        let body = al_at(d, 2);
        let callees = xal_collect_calls_loop(body, def_map, None);
        xal_build_callgraph_loop(tail(defuns), def_map, (if callees.is_none() { cg } else { map_put(cg, nm, callees) }))
    }
}

/// Strips direct self-edges from the call graph to isolate cross-function dependencies.
pub fn xal_build_noself_cg_loop(defuns: Val, cg: Val, acc: Val) -> Val {
    if defuns.is_none() {
        acc
    } else {
        let nm = al_at(head(defuns), 0);
        let callees = xal_remove_sym(nm, cg.get(nm), None);
        xal_build_noself_cg_loop(tail(defuns), cg, map_put(acc, nm, callees))
    }
}

/// Gabow's SCC walk keeps pending edge lists and symbol finish markers on
/// the DFS stack. Active vertices retain their preorder until their component
/// closes. Candidates contains the possible roots in descending preorder.
/// Pops Gabow SCC root candidates with higher preorder numbers when a back-edge merges components.
pub fn xal_scc_trim(candidates: Val, preorder: Val) -> Val {
    if (cdar(candidates) > preorder) {
        xal_scc_trim(tail(candidates), preorder)
    } else {
        candidates
    }
}

/// Pops vertices of a multi-node strongly connected component and marks every member as mutually recursive.
pub fn xal_scc_close(active: Val, root: Val, seen: Val, cyclic: Val) -> Val {
    let fn_ = caar(active);
    let rest = tail(active);
    let seen1 = map_put(seen, fn_, sym("done"));
    let cyclic1 = map_put(cyclic, fn_, sym("mutual"));
    if al_eq(fn_, root) {
        vec![rest, seen1, cyclic1]
    } else {
        xal_scc_close(rest, root, seen1, cyclic1)
    }
}

/// Tail-recursive Gabow DFS pass over the call graph identifying self-recursive and mutually recursive fns.
pub fn xal_scc_scan(stack: Val, cg: Val, seen: Val, active: Val, candidates: Val, preorder: Val, cyclic: Val) -> Val {
    let item = head(stack);
    let rest = tail(stack);
    if stack.is_none() {
        cons(seen, cyclic)
    } else if item.is_none() {
        xal_scc_scan(rest, cg, seen, active, candidates, preorder, cyclic)
    } else if symbolp(item) {
        if (!(al_eq(item, caar(candidates)))) {
            xal_scc_scan(rest, cg, seen, active, candidates, preorder, cyclic)
        } else if al_eq(item, caar(active)) {
            xal_scc_scan(rest, cg, map_put(seen, item, sym("done")), tail(active), tail(candidates), preorder, if al_truthy(member(item, cg.get(item))) {
                map_put(cyclic, item, sym("self"))
            } else {
                cyclic
            })
        } else {
            let closed = xal_scc_close(active, item, seen, cyclic);
            xal_scc_scan(rest, cg, al_at(closed, 1), al_at(closed, 0), tail(candidates), preorder, al_at(closed, 2))
        }
    } else {
        let fn_ = head(item);
        let pending = (if tail(item).is_none() { rest } else { cons(tail(item), rest) });
        let index = seen.get(fn_);
        if numberp(index) {
            xal_scc_scan(pending, cg, seen, active, xal_scc_trim(candidates, index), preorder, cyclic)
        } else if index.is_none() {
            let outgoing = cg.get(fn_);
            if outgoing.is_none() {
                xal_scc_scan(pending, cg, seen, active, candidates, preorder, cyclic)
            } else {
                let entry = cons(fn_, preorder);
                xal_scc_scan(cons(outgoing, cons(fn_, pending)), cg, map_put(seen, fn_, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1)), cyclic)
            }
        } else {
            xal_scc_scan(pending, cg, seen, active, candidates, preorder, cyclic)
        }
    }
}

/// A root whose callees are all leaves cannot be in a component with a cycle.
pub fn xal_scc_nonterminal_edge_p(edges: Val, cg: Val) -> Val {
    if (!edges.is_none()) {
        (if cg.contains_key(head(edges)) { true } else { xal_scc_nonterminal_edge_p(tail(edges), cg) })
    } else {
        None
    }
}

/// Launches Gabow SCC scans from each unvisited function that has at least one non-leaf callee.
pub fn xal_find_cycles_loop(defuns: Val, cg: Val, seen: Val, cyclic: Val) -> Val {
    if defuns.is_none() {
        cyclic
    } else {
        let fn_ = al_at(head(defuns), 0);
        let outgoing = cg.get(fn_);
        if ((!seen.contains_key(fn_)) && al_truthy(xal_scc_nonterminal_edge_p(outgoing, cg))) {
            let entry = cons(fn_, 1);
            let scan = xal_scc_scan(vec![outgoing, fn_], cg, map_put(seen, fn_, 1), vec![entry], vec![entry], 2, cyclic);
            xal_find_cycles_loop(tail(defuns), cg, head(scan), tail(scan))
        } else {
            xal_find_cycles_loop(tail(defuns), cg, seen, cyclic)
        }
    }
}

/// Computes the map of all self-recursive and mutually recursive functions requiring termination fuel or wf.
pub fn xal_find_cycles(defuns: Val, cg: Val) -> Val {
    xal_find_cycles_loop(defuns, cg, HashMap::new(), HashMap::new())
}

/// Reports whether any key in a list is present in a map.
pub fn xal_any_in_map_p<K, V>(xs: Vec<K>, m: HashMap<K, V>) -> bool {
    if xs.is_none() {
        None
    } else if m.contains_key(head(xs)) {
        true
    } else {
        xal_any_in_map_p(tail(xs), m)
    }
}

/// Propagate needs-fuel backwards: f needs fuel if f is in cyc-map or calls any needs-fuel fn
pub fn xal_prop_fuel_pass(defuns: Val, cg: Val, nf: Val, chg: Val) -> Val {
    if defuns.is_none() {
        cons(chg, nf)
    } else {
        let nm = al_at(head(defuns), 0);
        if nf.contains_key(nm) {
            xal_prop_fuel_pass(tail(defuns), cg, nf, chg)
        } else if al_truthy(xal_any_in_map_p(cg.get(nm), nf)) {
            xal_prop_fuel_pass(tail(defuns), cg, map_put(nf, nm, true), true)
        } else {
            xal_prop_fuel_pass(tail(defuns), cg, nf, chg)
        }
    }
}

/// Iterates backwards fuel propagation to a fixed point (bounded by function count).
pub fn xal_prop_fuel_loop(defuns: Val, cg: Val, nf: Val, lim: Val) -> Val {
    if (lim <= 0) {
        nf
    } else {
        let res = xal_prop_fuel_pass(defuns, cg, nf, None);
        if head(res).is_none() {
            tail(res)
        } else {
            xal_prop_fuel_loop(defuns, cg, tail(res), al_wrap((lim - 1)))
        }
    }
}

/// Partition defuns:
///  1) pure-nonfuel: not in nf (emitted in topological order, NO fuel arg)
///  2) mutual-fuel: in cyc-map OR (in nf and called by some mutual-fuel fn)
///  3) wrapper-fuel: in nf and not in mutual-fuel (emitted after mutual block)
/// Propagates mutual-block membership to fuel-using callees invoked by functions already in the mutual block.
pub fn xal_mark_mutual_pass(defuns: Val, cg: Val, mut_: Val, nf: Val, chg: Val) -> Val {
    if defuns.is_none() {
        cons(chg, mut_)
    } else {
        let nm = al_at(head(defuns), 0);
        if mut_.contains_key(nm) {
            let callees = cg.get(nm);
            xal_mark_mutual_callees(callees, mut_, nf, tail(defuns), cg, chg)
        } else {
            xal_mark_mutual_pass(tail(defuns), cg, mut_, nf, chg)
        }
    }
}

/// Helper for xal-mark-mutual-pass scanning a single function's callee list for fuel-needing targets.
pub fn xal_mark_mutual_callees(callees: Val, mut_: Val, nf: Val, rest_defuns: Val, cg: Val, chg: Val) -> Val {
    if callees.is_none() {
        xal_mark_mutual_pass(rest_defuns, cg, mut_, nf, chg)
    } else {
        let c = head(callees);
        if (nf.contains_key(c) && (!mut_.contains_key(c))) {
            xal_mark_mutual_callees(tail(callees), map_put(mut_, c, true), nf, rest_defuns, cg, true)
        } else {
            xal_mark_mutual_callees(tail(callees), mut_, nf, rest_defuns, cg, chg)
        }
    }
}

/// Computes the closure of functions that must be emitted inside Lean's `mutual ... end` block.
pub fn xal_mark_mutual_loop(defuns: Val, cg: Val, mut_: Val, nf: Val, lim: Val) -> Val {
    if (lim <= 0) {
        mut_
    } else {
        let res = xal_mark_mutual_pass(defuns, cg, mut_, nf, None);
        if head(res).is_none() {
            tail(res)
        } else {
            xal_mark_mutual_loop(defuns, cg, tail(res), nf, al_wrap((lim - 1)))
        }
    }
}

/// Topological sort for acyclic subsets of defuns
/// Checks whether all tracked dependencies of a function or type have already been emitted.
pub fn xal_deps_ready_p<K, V>(deps: Vec<K>, allowed: HashMap<K, V>, emitted: HashMap<K, V>) -> bool {
    if deps.is_none() {
        true
    } else {
        let d = head(deps);
        if (allowed.contains_key(d) && (!emitted.contains_key(d))) {
            None
        } else {
            xal_deps_ready_p(tail(deps), allowed, emitted)
        }
    }
}

/// Selects the first remaining function whose in-subset callees are already emitted, preserving source order.
pub fn xal_topo_pick(rem: Val, allowed: Val, emitted: Val, cg: Val, skipped: Val) -> Val {
    if rem.is_none() {
        cons(None, reverse(skipped))
    } else {
        let d = head(rem);
        let nm = al_at(d, 0);
        if al_truthy(xal_deps_ready_p(cg.get(nm), allowed, emitted)) {
            cons(d, xal_append_fast(reverse(skipped), tail(rem)))
        } else {
            xal_topo_pick(tail(rem), allowed, emitted, cg, cons(d, skipped))
        }
    }
}

/// Repeatedly picks ready definitions to topologically sort an acyclic subset of functions.
pub fn xal_topo_sort_loop(rem: Val, allowed: Val, emitted: Val, cg: Val, acc: Val) -> Val {
    if rem.is_none() {
        reverse(acc)
    } else {
        let d0 = head(rem);
        let nm0 = al_at(d0, 0);
        if al_truthy(xal_deps_ready_p(cg.get(nm0), allowed, emitted)) {
            xal_topo_sort_loop(tail(rem), allowed, map_put(emitted, nm0, true), cg, cons(d0, acc))
        } else {
            let pick = xal_topo_pick(tail(rem), allowed, emitted, cg, vec![d0]);
            if head(pick).is_none() {
                xal_append_fast(reverse(acc), rem)
            } else {
                let d = head(pick);
                let nm = al_at(d, 0);
                xal_topo_sort_loop(tail(pick), allowed, map_put(emitted, nm, true), cg, cons(d, acc))
            }
        }
    }
}

/// Indexes the names of a defun subset into a fast membership map for topological sorting.
pub fn xal_build_allowed_map(defuns: Vec<Val>, m: XalSymUSet) -> XalSymUSet {
    if defuns.is_none() {
        m
    } else {
        xal_build_allowed_map(tail(defuns), map_put(m, al_at(head(defuns), 0), true))
    }
}

/// Emits an acyclic list of functions in callee-before-caller order required by Lean 4.
pub fn xal_topo_sort(defuns: Val, cg: Val) -> Val {
    xal_topo_sort_loop(defuns, xal_build_allowed_map(defuns, HashMap::new()), HashMap::new(), cg, None)
}

/// Type Declaration Validation (duplicate variant / type names) & Dependency Topo-Sort
/// Rejects duplicate constructor names across `data` declarations to prevent ambiguous tag/pattern lowering.
pub fn xal_check_dup_variants_in_vs(tname: Val, vs: Val, seen: Val) -> Val {
    if vs.is_none() {
        cons(true, seen)
    } else {
        let vn = al_at(head(vs), 0);
        if seen.contains_key(vn) {
            cons(
                None,
                concat("duplicate data variant '", vn.to_string(), "' in data ", tname.to_string(), " (already declared in ", seen.get(vn).to_string(), ")")
            )
        } else {
            xal_check_dup_variants_in_vs(tname, tail(vs), map_put(seen, vn, tname))
        }
    }
}

/// Validates that all struct/data type names and ADT constructor names are globally unique.
pub fn xal_check_dup_tdecls_loop(tdecls: Val, seen_types: Val, seen_variants: Val) -> Val {
    if tdecls.is_none() {
        cons(true, None)
    } else {
        let td = head(tdecls);
        let kind = head(td);
        let rec = tail(td);
        let tname = al_at(rec, 0);
        if seen_types.contains_key(tname) {
            cons(None, concat("duplicate type declaration: ", tname.to_string()))
        } else {
            let st2 = map_put(seen_types, tname, true);
            if al_eq(kind, sym("data")) {
                xal_let_ok((vr(xal_check_dup_variants_in_vs(tname, al_at(rec, 1), seen_variants)))(), xal_check_dup_tdecls_loop(tail(tdecls), st2, vr))
            } else {
                xal_check_dup_tdecls_loop(tail(tdecls), st2, seen_variants)
            }
        }
    }
}

/// Extracts the declared type name from a tagged `(struct . rec)` or `(data . rec)` declaration.
pub fn xal_tdecl_name(td: Val) -> Val {
    al_at(tail(td), 0)
}

/// Maps every declared struct/data type name to t for type-dependency resolution.
pub fn xal_build_tdecl_name_map(tdecls: Vec<Val>, m: XalSymUSet) -> XalSymUSet {
    if tdecls.is_none() {
        m
    } else {
        xal_build_tdecl_name_map(tail(tdecls), map_put(m, xal_tdecl_name(head(tdecls)), true))
    }
}

/// Collects non-self references to user-declared types inside a single type expression.
pub fn xal_collect_ty_deps(ty: Val, self_name: Val, tmap: Val, acc: Val) -> Val {
    if symbolp(ty) {
        if ((!(al_eq(ty, self_name))) && tmap.contains_key(ty)) {
            xal_add_uniq(ty, acc)
        } else {
            acc
        }
    } else if (pairp(ty) && al_truthy(xal_proper_list_p(ty))) {
        xal_collect_tylist_deps(ty, self_name, tmap, acc)
    } else {
        acc
    }
}

/// Collects user-type dependencies across a list of field or argument type expressions.
pub fn xal_collect_tylist_deps(tys: Val, self_name: Val, tmap: Val, acc: Val) -> Val {
    if tys.is_none() {
        acc
    } else {
        xal_collect_tylist_deps(tail(tys), self_name, tmap, xal_collect_ty_deps(head(tys), self_name, tmap, acc))
    }
}

/// Collects user-type dependencies referenced across all variants of a `data` declaration.
pub fn xal_collect_variants_deps(vs: Val, self_name: Val, tmap: Val, acc: Val) -> Val {
    if vs.is_none() {
        acc
    } else {
        xal_collect_variants_deps(tail(vs), self_name, tmap, xal_collect_tylist_deps(al_at(head(vs), 2), self_name, tmap, acc))
    }
}

/// Constructs the dependency graph among user-declared struct and data types for emission ordering.
pub fn xal_build_tdecl_deps(tdecls: Vec<Val>, tmap: XalSymSet, depmap: XalSymListUMap) -> XalSymListUMap {
    if tdecls.is_none() {
        depmap
    } else {
        let td = head(tdecls);
        let kind = head(td);
        let rec = tail(td);
        let tn = al_at(rec, 0);
        let deps = if al_eq(kind, sym("data")) {
            xal_collect_variants_deps(al_at(rec, 1), tn, tmap, None)
        } else {
            xal_collect_tylist_deps(al_at(rec, 2), tn, tmap, None)
        };
        xal_build_tdecl_deps(tail(tdecls), tmap, map_put(depmap, tn, deps))
    }
}

/// Picks the next struct/data declaration whose referenced user types have already been emitted.
pub fn xal_tdecl_topo_pick(rem: Val, allowed: Val, emitted: Val, depmap: Val, skipped: Val) -> Val {
    if rem.is_none() {
        cons(None, reverse(skipped))
    } else {
        let td = head(rem);
        let tn = xal_tdecl_name(td);
        if al_truthy(xal_deps_ready_p(depmap.get(tn), allowed, emitted)) {
            cons(td, xal_append_fast(reverse(skipped), tail(rem)))
        } else {
            xal_tdecl_topo_pick(tail(rem), allowed, emitted, depmap, cons(td, skipped))
        }
    }
}

/// Topologically sorts type declarations and fails closed on cyclic mutual type dependencies.
pub fn xal_tdecl_topo_sort_loop(rem: Val, allowed: Val, emitted: Val, depmap: Val, acc: Val) -> Val {
    if rem.is_none() {
        cons(true, reverse(acc))
    } else {
        let pick = xal_tdecl_topo_pick(rem, allowed, emitted, depmap, None);
        if head(pick).is_none() {
            cons(None, concat("cyclic type dependency involving: ", xal_tdecl_name(head(rem)).to_string()))
        } else {
            let td = head(pick);
            let tn = xal_tdecl_name(td);
            xal_tdecl_topo_sort_loop(tail(pick), allowed, map_put(emitted, tn, true), depmap, cons(td, acc))
        }
    }
}

/// Orders struct and data declarations so Lean sees every referenced type before its dependents.
pub fn xal_topo_sort_tdecls(tdecls: Val) -> Val {
    let tmap = xal_build_tdecl_name_map(tdecls, HashMap::new());
    let depmap = xal_build_tdecl_deps(tdecls, tmap, HashMap::new());
    xal_tdecl_topo_sort_loop(tdecls, tmap, HashMap::new(), depmap, None)
}

/// Pure-Int Expression Detector (for optional unboxed Int -> Int sibling emission)
/// Returns the 61-bit fixnum wrap modulus 2^61 computed via bigints to avoid fixnum overflow.
pub fn xal_fx_mod_const() -> Val {
    ((1048576 * 1048576) * 2097152)
}

/// Returns the signed 61-bit fixnum half-range 2^60.
pub fn xal_fx_half_const() -> Val {
    ((1048576 * 1048576) * 1048576)
}

/// Recognizes division and modulo operators that require nonzero divisors for total Int companions.
pub fn xal_div_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("/") {
        true
    } else if __xar_case_k == sym("mod") {
        true
    } else if __xar_case_k == sym("fx/") {
        true
    } else if __xar_case_k == sym("fxmod") {
        true
    } else {
        None
    }
}

/// Distinguishes fixnum division/modulo (whose divisor wraps mod 2^61) from unbounded division.
pub fn xal_fx_div_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fx/") {
        true
    } else if __xar_case_k == sym("fxmod") {
        true
    } else {
        None
    }
}

/// Tests whether a literal divisor evaluates to zero (including multiples of 2^61 for fixnum ops).
pub fn xal_zero_lit_p(expr: Val, is_fx: Val) -> Val {
    if numberp(expr) {
        (if al_truthy(is_fx) { (al_mod(expr, xal_fx_mod_const()) == 0) } else { (expr == 0) })
    } else {
        None
    }
}

/// Confirms a divisor is a compile-time nonzero integer literal so unboxed Int lowering cannot divide by zero.
pub fn xal_nonzero_lit_p(expr: Val, is_fx: Val) -> Val {
    (numberp(expr) && (!(al_truthy(xal_zero_lit_p(expr, is_fx)))))
}

/// Recognizes integer arithmetic/bitwise operators that strictly accept two arguments.
pub fn xal_int_bin_only_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("/") {
        true
    } else if __xar_case_k == sym("mod") {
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
    } else {
        None
    }
}

/// Recognizes integer arithmetic and bitwise operators eligible for unboxed Lean `Int` companion emission.
pub fn xal_int_arith_op_p(op: Val) -> Val {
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
    } else {
        None
    }
}

/// Recognizes numeric comparison operators eligible as conditions inside unboxed `Int` expressions.
pub fn xal_int_cmp_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("<") {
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
    } else {
        None
    }
}

/// Checks whether an `if` test is a binary integer comparison over pure-Int subexpressions.
pub fn xal_pure_int_cond_p(expr: Val, vars: Val) -> Val {
    if pairp(expr) {
        if symbolp(head(expr)) {
            if al_truthy(xal_int_cmp_op_p(head(expr))) {
                if (xal_proper_list_len(expr) == 3) {
                    if al_truthy(xal_pure_int_expr_p(nth(1, expr), vars)) {
                        xal_pure_int_expr_p(nth(2, expr), vars)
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

/// Verifies that every argument expression in an integer operator call is pure-Int.
pub fn xal_pure_int_args_p(args: Val, vars: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xal_pure_int_expr_p(head(args), vars)) {
        xal_pure_int_args_p(tail(args), vars)
    } else {
        None
    }
}

/// Checks that all let/let* bindings in a pure-Int function have integer-compatible types and values.
pub fn xal_pure_int_binds_p(binds: Val, vars: Val, seq_p: Val) -> Val {
    if binds.is_none() {
        cons(true, vars)
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xal_proper_list_len(b) == 2)) { xal_let_lhs_parts(head(b)) } else { None });
        if ((!lp.is_none()) &&
            (tail(lp).is_none() || al_eq(xal_scalar_kind(tail(lp)), sym("int"))) &&
            al_truthy(xal_pure_int_expr_p(head(tail(b)), vars))) {
            xal_pure_int_binds_p(tail(binds), (if al_truthy(seq_p) { cons(head(lp), vars) } else { vars }), seq_p)
        } else {
            cons(None, None)
        }
    }
}

/// Extracts bound variable names from a let binding list to extend the pure-Int variable environment.
pub fn xal_bind_names(binds: Val, acc: Val) -> Val {
    if binds.is_none() {
        acc
    } else {
        let b = head(binds);
        let vsym = (if pairp(b) { xal_let_lhs_sym(head(b)) } else { None });
        xal_bind_names(tail(binds), (if vsym.is_none() { acc } else { cons(vsym, acc) }))
    }
}

/// Decides whether an expression stays strictly within total unboxed `Int` arithmetic for companion emission.
pub fn xal_pure_int_expr_p(expr: Val, vars: Val) -> Val {
    if numberp(expr) {
        true
    } else if symbolp(expr) {
        (!(member(expr, vars)).is_none())
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        None
    } else {
        let hd = head(expr);
        let len_2 = xal_proper_list_len(expr);
        if al_truthy(xal_div_op_p(hd)) {
            if (len_2 == 3) {
                if al_truthy(xal_nonzero_lit_p(nth(2, expr), xal_fx_div_op_p(hd))) {
                    xal_pure_int_expr_p(nth(1, expr), vars)
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_truthy(xal_int_bin_only_op_p(hd)) {
            (if (len_2 == 3) { xal_pure_int_args_p(tail(expr), vars) } else { None })
        } else if al_truthy(xal_int_arith_op_p(hd)) {
            (if (len_2 >= 2) { xal_pure_int_args_p(tail(expr), vars) } else { None })
        } else if (al_eq(hd, sym("if")) && (len_2 == 4)) {
            if al_truthy(xal_pure_int_cond_p(nth(1, expr), vars)) {
                if al_truthy(xal_pure_int_expr_p(nth(2, expr), vars)) {
                    xal_pure_int_expr_p(nth(3, expr), vars)
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) &&
            (len_2 == 3) &&
            al_truthy(xal_proper_list_p(head(tail(expr))))) {
            if al_truthy(xal_let_binds_no_dup_p(head(tail(expr)), HashMap::new())) {
                {
                    let rb = xal_pure_int_binds_p(head(tail(expr)), vars, None);
                    if al_truthy(head(rb)) {
                        xal_pure_int_expr_p(nth(2, expr), xal_bind_names(head(tail(expr)), vars))
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else if (al_eq(hd, sym("let*")) && (len_2 == 3) && al_truthy(xal_proper_list_p(head(tail(expr))))) {
            let rb = xal_pure_int_binds_p(head(tail(expr)), vars, true);
            (if al_truthy(head(rb)) { xal_pure_int_expr_p(nth(2, expr), tail(rb)) } else { None })
        } else {
            None
        }
    }
}

/// Tests whether a function has a single-expression pure-Int body eligible for an unboxed `_int` sibling.
pub fn xal_defun_pure_int_p(d: Val) -> Val {
    let params = al_at(d, 1);
    let body = al_at(d, 2);
    (if (xal_proper_list_len(body) == 1) { xal_pure_int_expr_p(head(body), params) } else { None })
}

/// Identifies Lean 4 reserved words, tactics, and kernel axioms that must be suffixed when sanitizing names.
pub fn xal_lean_keyword_p(s: Val) -> Val {
    let n = s.len();
    if ((n < 2) || (n > 13)) {
        None
    } else {
        match al_at(s, 0) {
            97 => {
                ((s == "abbrev") || ((s == "axiom") || ((s == "at") || ((s == "as") || (s == "admit")))))
            }
            98 => {
                (s == "by")
            }
            99 => {
                ((s == "class") || ((s == "calc") || (s == "casesOn")))
            }
            100 => {
                ((s == "def") || ((s == "do") || (s == "deriving")))
            }
            101 => {
                (
                    (s == "end") ||
                    (
                        (s == "else") ||
                        ((s == "example") || ((s == "extends") || ((s == "exists") || (s == "export"))))
                    )
                )
            }
            102 => {
                (
                    (s == "fun") ||
                    ((s == "for") || ((s == "from") || ((s == "fuel") || ((s == "false") || (s == "forall")))))
                )
            }
            104 => {
                ((s == "have") || (s == "hiding"))
            }
            105 => {
                (
                    (s == "if") ||
                    ((s == "in") || ((s == "import") || ((s == "inductive") || ((s == "instance") || (s == "is")))))
                )
            }
            108 => {
                ((s == "let") || (s == "lemma"))
            }
            109 => {
                ((s == "match") || ((s == "mutual") || (s == "macro")))
            }
            110 => {
                ((s == "namespace") || ((s == "noncomputable") || (s == "noConfusion")))
            }
            111 => {
                ((s == "open") || ((s == "opaque") || (s == "of")))
            }
            112 => {
                ((s == "partial") || ((s == "private") || ((s == "protected") || (s == "prop"))))
            }
            114 => {
                ((s == "return") || ((s == "rec") || (s == "renaming")))
            }
            115 => {
                (
                    (s == "structure") ||
                    (
                        (s == "section") ||
                        (
                            (s == "show") ||
                            ((s == "syntax") || ((s == "set_option") || ((s == "sorry") || (s == "sorryAx"))))
                        )
                    )
                )
            }
            116 => {
                (
                    (s == "then") ||
                    ((s == "theorem") || ((s == "try") || ((s == "true") || ((s == "type") || (s == "to")))))
                )
            }
            117 => {
                ((s == "universe") || (s == "using"))
            }
            118 => {
                (s == "variable")
            }
            119 => {
                ((s == "with") || (s == "where"))
            }
            _ => {
                None
            }
        }
    }
}

/// Checks whether a byte is an ASCII alphanumeric or underscore allowed directly in Lean identifiers.
pub fn xal_is_ident_char(c: Val) -> Val {
    (
        ((c >= 97) && (c <= 122)) ||
        (((c >= 65) && (c <= 90)) || (((c >= 48) && (c <= 57)) || (c == 95)))
    )
}

/// Translates Alien punctuation characters (`-`, `?`, `!`, `+`, etc.) into readable Lean identifier fragments.
pub fn xal_san_char(c: Val) -> Val {
    if (c == 45) {
        "_"
    } else if (c == 46) {
        "_"
    } else if (c == 47) {
        "_"
    } else if (c == 63) {
        "_p"
    } else if (c == 33) {
        "_bang"
    } else if (c == 43) {
        "_plus"
    } else if (c == 42) {
        "_star"
    } else if (c == 61) {
        "_eq"
    } else if (c == 60) {
        "_lt"
    } else if (c == 62) {
        "_gt"
    } else {
        concat("_c", c.to_string(), "_")
    }
}

/// Sanitizes each byte of a symbol name into a Lean-safe identifier string.
pub fn xal_san_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (start == 0)) {
            s
        } else {
            let acc1 = if (start < n) {
                cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            bytes_concat(reverse(acc1))
        }
    } else {
        let c = al_at(s, i);
        if al_truthy(xal_is_ident_char(c)) {
            xal_san_loop(s, al_wrap((i + 1)), n, start, acc)
        } else {
            let acc1 = if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xal_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xal_san_char(c), acc1))
        }
    }
}

/// Maps an Alien top-level or type symbol to a Lean 4 identifier while avoiding keywords and reserved prefixes.
pub fn xal_lean_ident(sym_2: Val) -> Val {
    let raw = (if symbolp(sym_2) { sym_2.to_string() } else { sym_2 });
    let san = xal_san_loop(raw, 0, raw.len(), 0, None);
    let san1 = (if (san.len() == 0) { "v_empty" } else { san });
    let c0 = al_at(san1, 0);
    let san2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("v_", san1) } else { san1 });
    let san3 = if (al_at(san2, 0) == 95) {
        if (al_truthy(xal_str_starts_with_p(san2, "__xal_")) ||
                al_truthy(xal_str_starts_with_p(san2, "_xa_result")) ||
                al_truthy(xal_str_starts_with_p(san2, "_h_req")) ||
                (san2 == "_h") ||
                (san2 == "_")) {
            concat("u", san2)
        } else {
            san2
        }
    } else {
        san2
    };
    if al_truthy(xal_lean_keyword_p(san3)) {
        concat(san3, "_v")
    } else {
        san3
    }
}

/// Encode lexical identifiers injectively in a namespace reserved by
/// xal-lean-ident. A local cannot capture a different local or an emitted helper.
pub fn xal_var_encode_loop(raw: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (start == 0)) {
            raw
        } else {
            let acc1 = if (start < n) {
                cons((&raw[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            bytes_concat(reverse(acc1))
        }
    } else {
        let byte = al_at(raw, i);
        if (al_truthy(xal_is_ident_char(byte)) && (!(byte == 95))) {
            xal_var_encode_loop(raw, al_wrap((i + 1)), n, start, acc)
        } else {
            let acc1 = if (i > start) {
                cons((&raw[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xal_var_encode_loop(raw, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(concat("_", byte.to_string(), "_"), acc1))
        }
    }
}

/// Encodes a local variable name injectively into the `__xal_var_` namespace so locals cannot clash or shadow helpers.
pub fn xal_lean_var(sym_2: Val) -> Val {
    let raw = sym_2.to_string();
    concat("__xal_var_", xal_var_encode_loop(raw, 0, raw.len(), 0, None))
}

/// Escapes quotes, backslashes, and control characters for Lean 4 string literals.
pub fn xal_esc_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (start == 0)) {
            s
        } else {
            let acc1 = if (start < n) {
                cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            bytes_concat(reverse(acc1))
        }
    } else {
        let c = al_at(s, i);
        let esc = {
            match c {
                34 => {
                    "\\\""
                }
                92 => {
                    "\\\\"
                }
                10 => {
                    "\\n"
                }
                13 => {
                    "\\r"
                }
                9 => {
                    "\\t"
                }
                _ => {
                    None
                }
            }
        };
        if esc.is_none() {
            xal_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        } else {
            let acc1 = if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xal_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(esc, acc1))
        }
    }
}

/// Wraps an Alien string in escaped double quotes for Lean 4 source emission.
pub fn xal_lean_str(s: Val) -> Val {
    concat("\"", xal_esc_loop(s, 0, s.len(), 0, None), "\"")
}

/// Injective model tag of a data variant: the length-prefixed type name fixes the type/variant boundary, so
/// (data a_b (c)) and (data a (b_c)) get distinct tags (__data_3:a_b:c vs __data_1:a:b_c).  Only this prefix ever
/// starts a tag; every other AVal.err message is a short fixed word (type, div0, not-fixnum, ...).
pub fn xal_data_tag(ty: Val, variant: Val) -> Val {
    concat("__data_", ty.to_string().len().to_string(), ":", ty.to_string(), ":", variant.to_string())
}

/// Formats a Lean 4 integer literal, parenthesizing negative numbers to prevent application precedence bugs.
pub fn xal_lean_int(n: Val) -> Val {
    if (n < 0) {
        concat("(", n.to_string(), ")")
    } else {
        n.to_string()
    }
}

/// Lists wildcard patterns for every `AVal` constructor to auto-generate off-diagonal `decAVal` branches.
pub fn xal_aval_ctor_pats() -> Val {
    vec![
        ".nil",
        ".int _",
        ".float _",
        ".str _",
        ".sym _",
        ".pair _ _",
        ".vec _",
        ".i64vec _",
        ".f64vec _",
        ".f32vec _",
        ".i32vec _",
        ".u8vec _",
        ".map _",
        ".err _"
    ]
}

/// Prebuild the two fixed fragments of each disequality clause, sharing them across the matrix.
pub fn xal_decaval_fragments(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xal_decaval_fragments(tail(ps), cons(cons(concat("  | ", p, ", "), concat(p, " => isFalse (by intro h; cases h)\n")), acc))
    }
}

/// Emit the off-diagonal clauses in constructor order, omitting the shared diagonal entry.
pub fn xal_decaval_offdiag_inner(p1: Val, all: Val, acc: Val) -> Val {
    if all.is_none() {
        acc
    } else {
        let p2 = head(all);
        xal_decaval_offdiag_inner(p1, tail(all), (if al_eq(p1, p2) { acc } else { cons(tail(p2), cons(head(p1), acc)) }))
    }
}

/// Assemble the complete matrix in one final join to keep Lean branch order stable.
pub fn xal_decaval_offdiag_loop(ps: Val, all: Val, acc: Val) -> Val {
    if ps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_decaval_offdiag_loop(tail(ps), all, xal_decaval_offdiag_inner(head(ps), all, acc))
    }
}

/// Generate every distinct constructor case so `DecidableEq AVal` needs no overlapping catch-all.
pub fn xal_emit_decaval_offdiag() -> Val {
    let ps = xal_decaval_fragments(xal_aval_ctor_pats(), None);
    xal_decaval_offdiag_loop(ps, ps, None)
}

/// Emits the shared Lean 4 core prelude body (AVal, decidable equality, runtime helpers, and map lemmas) with zero sorry.
pub fn xal_emit_prelude_body() -> Val {
    bytes_concat(
        vec![
            "set_option linter.unusedVariables false\n\n",
            "inductive AVal where\n",
            "  | nil : AVal\n",
            "  | int : Int -> AVal\n",
            "  | float : UInt64 -> AVal\n",
            "  | str : String -> AVal\n",
            "  | sym : String -> AVal\n",
            "  | pair : AVal -> AVal -> AVal\n",
            "  | vec : List AVal -> AVal\n",
            "  | i64vec : List Int -> AVal\n",
            "  | f64vec : List UInt64 -> AVal\n",
            "  | f32vec : List UInt32 -> AVal\n",
            "  | i32vec : List Int -> AVal\n",
            "  | u8vec : List Int -> AVal\n",
            "  | map : List (AVal × AVal) -> AVal\n",
            "  | err : String -> AVal\n",
            "  deriving Repr, BEq\n\n",
            "mutual\n",
            "def decAVal : (a b : AVal) -> Decidable (a = b)\n",
            "  | .nil, .nil => isTrue rfl\n",
            "  | .int a, .int b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .float a, .float b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .str a, .str b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .sym a, .sym b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .pair a1 a2, .pair b1 b2 =>\n",
            "    match decAVal a1 b1, decAVal a2 b2 with\n",
            "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
            "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
            "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
            "  | .vec xs, .vec ys =>\n",
            "    match decAValList xs ys with\n",
            "    | isTrue h => isTrue (by subst h; rfl)\n",
            "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .i64vec xs, .i64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .f64vec xs, .f64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .f32vec xs, .f32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .i32vec xs, .i32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .u8vec xs, .u8vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .map xs, .map ys =>\n",
            "    match decAValPairs xs ys with\n",
            "    | isTrue h => isTrue (by subst h; rfl)\n",
            "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .err a, .err b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            xal_emit_decaval_offdiag(),
            "def decAValList : (xs ys : List AVal) -> Decidable (xs = ys)\n",
            "  | [], [] => isTrue rfl\n",
            "  | x :: xs, y :: ys =>\n",
            "    match decAVal x y, decAValList xs ys with\n",
            "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
            "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
            "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
            "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
            "def decAValPairs : (xs ys : List (AVal × AVal)) -> Decidable (xs = ys)\n",
            "  | [], [] => isTrue rfl\n",
            "  | (k1, v1) :: xs, (k2, v2) :: ys =>\n",
            "    match decAVal k1 k2, decAVal v1 v2, decAValPairs xs ys with\n",
            "    | isTrue hk, isTrue hv, isTrue hr => isTrue (by subst hk; subst hv; subst hr; rfl)\n",
            "    | isFalse hk, _, _ => isFalse (by intro he; cases he; exact hk rfl)\n",
            "    | _, isFalse hv, _ => isFalse (by intro he; cases he; exact hv rfl)\n",
            "    | _, _, isFalse hr => isFalse (by intro he; cases he; exact hr rfl)\n",
            "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
            "end\n\n",
            "instance : DecidableEq AVal := decAVal\n\n",
            "instance : Inhabited AVal := ⟨AVal.nil⟩\n",
            "-- Kernel-opaque marker for results the model cannot represent faithfully (e.g. the runtime returns a\n",
            "-- byte string that is not valid UTF-8, or prints a float). The kernel cannot unfold it, so no theorem\n",
            "-- can depend on its value. NOTE: compiled #eval yields the Inhabited default (nil) for it -- never treat\n",
            "-- an #eval of an expression that reaches aUnmodelled as the program's value.\n",
            "opaque aUnmodelled (tag : String) (v : AVal) : AVal\n\n",
            "-- Typed-model result of + - * / mod over two UNVALIDATED ints (ADT payloads, container elements, generic\n",
            "-- fields): float op float does not trap at runtime (1.5 - 1.5 = 0.0, which no literal 0 matches), so no integer\n",
            "-- identity may hold. Built on the kernel-opaque aUnmodelled, the kernel cannot evaluate it.\n",
            "def aUtdInt (op : String) (a b : Int) : Int :=\n",
            "  match aUnmodelled op (AVal.pair (AVal.int a) (AVal.int b)) with\n",
            "  | AVal.int n => n\n",
            "  | _ => 0\n\n",
            "abbrev aTrue : AVal := AVal.sym \"t\"\n",
            "@[simp] def aBool (b : Bool) : AVal := if b then aTrue else AVal.nil\n",
            "@[simp] def aTruth : AVal -> Bool | AVal.nil => false | _ => true\n",
            "@[simp] def aIsErr : AVal -> Bool | AVal.err _ => true | _ => false\n",
            "@[simp] theorem aTruth_aBool (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl\n\n",
            "@[simp] def aAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a + b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a + Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a - b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a - Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a * b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a * Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fdiv a b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a / Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fmod a b) | _, _ => AVal.err \"type\"\n",
            "abbrev aFxModVal : Int := 2305843009213693952\n",
            "abbrev aFxHalf   : Int := 1152921504606846976\n",
            "@[simp] def aIsFix (n : Int) : Bool := decide (n >= -aFxHalf ∧ n < aFxHalf)\n",
            "@[simp] def aFxWrap (n : Int) : Int :=\n",
            "  let m := Int.emod n aFxModVal\n",
            "  if m >= aFxHalf then m - aFxModVal else m\n",
            "@[simp] def aFxAddInt (a b : Int) : Int := aFxWrap (aFxWrap a + aFxWrap b)\n",
            "@[simp] def aFxSubInt (a b : Int) : Int := aFxWrap (aFxWrap a - aFxWrap b)\n",
            "@[simp] def aFxMulInt (a b : Int) : Int := aFxWrap (aFxWrap a * aFxWrap b)\n",
            "@[simp] def aFxDivInt (a b : Int) : Int :=\n",
            "  let b' := aFxWrap b\n",
            "  if b' == 0 then 0 else aFxWrap (Int.fdiv (aFxWrap a) b')\n",
            "@[simp] def aFxModInt (a b : Int) : Int :=\n",
            "  let b' := aFxWrap b\n",
            "  if b' == 0 then 0 else aFxWrap (Int.fmod (aFxWrap a) b')\n",
            "@[simp] def aFxAndInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat &&& (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxOrInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ||| (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxXorInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxShlInt (a b : Int) : Int :=\n",
            "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat <<< s))\n",
            "@[simp] def aFxShrInt (a b : Int) : Int :=\n",
            "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
            "  aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ s))\n",
            "@[simp] def aFxAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAddInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxSubInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxMulInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fdiv a b)) | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fmod a b)) | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxAnd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAndInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxOr  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxOrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxXor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxXorInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShlInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShlLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShlInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShrLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShrInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a < b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a < Float.ofBits b) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a > b)) | AVal.float a, AVal.float b => aBool (Float.ofBits b < Float.ofBits a) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a <= b)) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a >= b)) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aNumEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a = b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a == Float.ofBits b) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aFxLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a < b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a > b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a <= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a >= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aEq : AVal -> AVal -> AVal\n",
            "  | AVal.nil, AVal.nil => aTrue\n",
            "  | AVal.sym a, AVal.sym b => aBool (decide (a = b))\n",
            "  | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else if aIsFix a || aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | AVal.nil, _ | _, AVal.nil | AVal.sym _, _ | _, AVal.sym _ => AVal.nil\n",
            "  | AVal.int a, _ => if aIsFix a then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | _, AVal.int b => if aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | _, _ => AVal.err \"eq-heap\"\n",
            "@[simp] def aPairListAny (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | hd :: tl => p hd || aPairListAny p tl\n",
            "@[simp] def aPairListAll (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
            "  | [] => true\n",
            "  | hd :: tl => p hd && aPairListAll p tl\n",
            "@[simp] def aF64ListEq : List UInt64 -> List UInt64 -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => (Float.ofBits x == Float.ofBits y) && aF64ListEq xs ys\n",
            "  | _, _ => false\n",
            "@[simp] def aF32ListEq : List UInt32 -> List UInt32 -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => ((Float32.ofBits x).toFloat == (Float32.ofBits y).toFloat) && aF32ListEq xs ys\n",
            "  | _, _ => false\n",
            "mutual\n",
            "@[simp] def aValEq : AVal -> AVal -> Bool\n",
            "  | .nil, .nil => true\n",
            "  | .int a, .int b => decide (a = b)\n",
            "  | .float a, .float b => Float.ofBits a == Float.ofBits b\n",
            "  | .str a, .str b => decide (a = b)\n",
            "  | .sym a, .sym b => decide (a = b)\n",
            "  | .pair a1 a2, .pair b1 b2 => aValEq a1 b1 && aValEq a2 b2\n",
            "  | .vec xs, .vec ys => aValListEq xs ys\n",
            "  | .i64vec xs, .i64vec ys => decide (xs = ys)\n",
            "  | .f64vec xs, .f64vec ys => aF64ListEq xs ys\n",
            "  | .f32vec xs, .f32vec ys => aF32ListEq xs ys\n",
            "  | .i32vec xs, .i32vec ys => decide (xs = ys)\n",
            "  | .u8vec xs, .u8vec ys => decide (xs = ys)\n",
            "  | .map xs, .map ys => aMapFwdEq xs ys && aPairListAll (fun q => aMapMemEq xs q.1 q.2) ys\n",
            "  | .err a, .err b => decide (a = b)\n",
            "  | _, _ => false\n",
            "@[simp] def aValListEq : List AVal -> List AVal -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => aValEq x y && aValListEq xs ys\n",
            "  | _, _ => false\n",
            "@[simp] def aMapFwdEq : List (AVal × AVal) -> List (AVal × AVal) -> Bool\n",
            "  | [], _ => true\n",
            "  | (k, v) :: rest, ys => aPairListAny (fun q => aValEq k q.1 && aValEq v q.2) ys && aMapFwdEq rest ys\n",
            "@[simp] def aMapMemEq : List (AVal × AVal) -> AVal -> AVal -> Bool\n",
            "  | [], _, _ => false\n",
            "  | (k, v) :: rest, k', v' => (aValEq k k' && aValEq v v') || aMapMemEq rest k' v'\n",
            "end\n",
            "@[simp] def aF64IsNaN (b : UInt64) : Bool :=\n",
            "  ((b &&& (0x7FF0000000000000 : UInt64)) == (0x7FF0000000000000 : UInt64)) &&\n",
            "  ((b &&& (0x000FFFFFFFFFFFFF : UInt64)) != (0 : UInt64))\n",
            "@[simp] def aF32IsNaN (b : UInt32) : Bool :=\n",
            "  ((b &&& (0x7F800000 : UInt32)) == (0x7F800000 : UInt32)) &&\n",
            "  ((b &&& (0x007FFFFF : UInt32)) != (0 : UInt32))\n",
            "@[simp] def aF64ListHasNaN : List UInt64 -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aF64IsNaN x || aF64ListHasNaN xs\n",
            "@[simp] def aF32ListHasNaN : List UInt32 -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aF32IsNaN x || aF32ListHasNaN xs\n",
            "mutual\n",
            "@[simp] def aHasNaN : AVal -> Bool\n",
            "  | .float b => aF64IsNaN b\n",
            "  | .f64vec xs => aF64ListHasNaN xs\n",
            "  | .f32vec xs => aF32ListHasNaN xs\n",
            "  | .pair a b => aHasNaN a || aHasNaN b\n",
            "  | .vec xs => aHasNaNList xs\n",
            "  | .map xs => aHasNaNPairs xs\n",
            "  | _ => false\n",
            "@[simp] def aHasNaNList : List AVal -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aHasNaN x || aHasNaNList xs\n",
            "@[simp] def aHasNaNPairs : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | (k, v) :: xs => aHasNaN k || aHasNaN v || aHasNaNPairs xs\n",
            "end\n",
            "@[simp] def aEqual (a b : AVal) : AVal :=\n",
            "  if aHasNaN a || aHasNaN b then aUnmodelled \"equal-nan\" (AVal.pair a b) else aBool (aValEq a b)\n",
            "@[simp] def aCaseHit (sc : AVal) (ks : List AVal) : AVal := aBool (ks.any (fun k => aValEq sc k))\n\n",
            "@[simp] def aCons (h t : AVal) : AVal := AVal.pair h t\n",
            "@[simp] def aCar : AVal -> AVal | AVal.pair h _ => h | _ => AVal.nil\n",
            "@[simp] def aListHeadOr : AVal -> AVal -> AVal | AVal.pair h _, _ => h | AVal.nil, d => d | _, _ => AVal.err \"list-head-or\"\n",
            "@[simp] def aCdr : AVal -> AVal | AVal.pair _ t => t | _ => AVal.nil\n",
            "@[simp] def aCadr (x : AVal) : AVal := aCar (aCdr x)\n",
            "@[simp] def aCddr (x : AVal) : AVal := aCdr (aCdr x)\n",
            "@[simp] def aCaar (x : AVal) : AVal := aCar (aCar x)\n",
            "@[simp] def aCdar (x : AVal) : AVal := aCdr (aCar x)\n",
            "@[simp] def aList : List AVal -> AVal | [] => AVal.nil | h :: t => AVal.pair h (aList t)\n",
            "@[simp] def aNull : AVal -> AVal | AVal.nil => aTrue | _ => AVal.nil\n",
            "@[simp] def aNot (x : AVal) : AVal := aBool (!aTruth x)\n",
            "@[simp] def aPairp : AVal -> AVal | AVal.pair _ _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aNumP : AVal -> AVal | AVal.int _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aSymP : AVal -> AVal | AVal.sym _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aStrP : AVal -> AVal | AVal.str _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aVecP : AVal -> AVal | AVal.vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aI64VecP : AVal -> AVal | AVal.i64vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aF64VecP : AVal -> AVal | AVal.f64vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aF32VecP : AVal -> AVal | AVal.f32vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aI32VecP : AVal -> AVal | AVal.i32vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aU8VecP : AVal -> AVal | AVal.u8vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aMapP : AVal -> AVal | AVal.map _ => aTrue | _ => AVal.nil\n\n",
            "-- Keep common scalar keys reducible in kernel computations. Compound keys use native structural equality.\n",
            "@[simp] def aKeyEq : AVal -> AVal -> Bool\n",
            "  | .sym x, .sym y | .str x, .str y => decide (x = y)\n",
            "  | .int x, .int y => decide (x = y)\n",
            "  | .nil, .nil => true\n",
            "  | x, y => aValEq x y\n",
            "@[simp] def aMapEmpty : AVal := AVal.map []\n",
            "@[simp] def aMapGetList (k : AVal) : List (AVal × AVal) -> AVal\n",
            "  | [] => AVal.nil\n",
            "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetList k rest\n",
            "@[simp] def aMapGet : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-get-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetList k kvs\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aMapGetOrList (k d : AVal) : List (AVal × AVal) -> AVal\n",
            "  | [] => d\n",
            "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetOrList k d rest\n",
            "@[simp] def aMapGetOr : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, d => if aHasNaN k then aUnmodelled \"map-get-or-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetOrList k d kvs\n",
            "  | _, _, _ => AVal.err \"map-get-or\"\n",
            "@[simp] def aMapRemoveList (k : AVal) : List (AVal × AVal) -> List (AVal × AVal)\n",
            "  | [] => []\n",
            "  | (k', v') :: rest => if aKeyEq k k' then aMapRemoveList k rest else (k', v') :: aMapRemoveList k rest\n",
            "@[simp] def aMapPut : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair (AVal.map kvs) (AVal.pair k v)) else AVal.map ((k, v) :: aMapRemoveList k kvs)\n",
            "  | m, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair m (AVal.pair k v)) else AVal.map [(k, v)]\n",
            "@[simp] def aMapHasList (k : AVal) : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | (k', _) :: rest => if aKeyEq k k' then true else aMapHasList k rest\n",
            "@[simp] def aMapHas : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-has-nan\" (AVal.pair (AVal.map kvs) k) else aBool (aMapHasList k kvs)\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aMapDel : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-del-nan\" (AVal.pair (AVal.map kvs) k) else AVal.map (aMapRemoveList k kvs)\n",
            "  | _, _ => AVal.map []\n",
            "@[simp] def aMapLen : AVal -> AVal | AVal.map kvs => AVal.int kvs.length | _ => AVal.nil\n",
            "-- Distinct key classes share no matching stored key.\n",
            "def aKeysDisjoint (k1 k2 : AVal) : Prop :=\n",
            "  aKeyEq k2 k1 = false ∧ ∀ key, aKeyEq k1 key = true → aKeyEq k2 key = false\n",
            "@[simp] theorem aMapGetList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapGetList k2 (aMapRemoveList k1 kvs) = aMapGetList k2 kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "@[simp] theorem aMapGetOrList_remove_ne (k1 k2 d : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapGetOrList k2 d (aMapRemoveList k1 kvs) = aMapGetOrList k2 d kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "@[simp] theorem aMapHasList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapHasList k2 (aMapRemoveList k1 kvs) = aMapHasList k2 kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "-- aVecRaw: raw element read (used only by data-constructor tag tests). A data-constructor tag is a runtime-assigned\n",
            "-- numeric id (compilation dependent, printed as a number), modelled by the err marker `AVal.err tag`; aVecRef therefore\n",
            "-- returns the kernel-opaque aUnmodelled for any err element (a data tag, or the product of a trap).\n",
            "@[simp] def aVecRaw : AVal -> AVal -> AVal\n",
            "  | AVal.err e, _ => AVal.err e\n",
            "  | AVal.vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil else (xs[ridx.toNat]?.getD AVal.nil)\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aVecRef (v i : AVal) : AVal :=\n",
            "  match aVecRaw v i with\n",
            "  | AVal.err _ => aUnmodelled \"vec-ref-err\" (AVal.pair v i)\n",
            "  | x => x\n",
            "@[simp] def aVecGetOr (v i d : AVal) : AVal :=\n",
            "  match v, i with\n",
            "  | AVal.err _, _ => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
            "  | AVal.vec xs, AVal.int idx =>\n",
            "    let ridx := if idx < 0 then idx + Int.ofNat xs.length else idx\n",
            "    if ridx < 0 then d\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | none => d\n",
            "      | some (AVal.err _) => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
            "      | some x => x\n",
            "  | AVal.vec _, _ => AVal.err \"vec-get-or-index\"\n",
            "  | _, _ => AVal.err \"vec-get-or-vec\"\n",
            "@[simp] def aVecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.vec xs else AVal.vec (xs.set ridx.toNat v)\n",
            "  | x, _, _ => x\n",
            "@[simp] def aVecLen : AVal -> AVal | AVal.vec xs => AVal.int xs.length | _ => AVal.nil\n",
            "-- Typed i64 range guards (runtime: a typed i64 parameter / return / struct or data field outside the 61-bit fixnum range\n",
            "-- raises \"i64 overflow\"; all-i64 (raw) struct fields accept the full signed 64-bit range; a non-integer raises a type\n",
            "-- error).  A violated guard yields the unspecified-behaviour marker AVal.err.\n",
            "@[simp] def aIn61 : AVal -> Bool\n",
            "  | AVal.int n => decide (-1152921504606846976 <= n ∧ n <= 1152921504606846975)\n",
            "  | _ => false\n",
            "@[simp] def aIn64 : AVal -> Bool\n",
            "  | AVal.int n => decide (-9223372036854775808 <= n ∧ n <= 9223372036854775807)\n",
            "  | _ => false\n",
            "@[simp] def aGuard (ok : Bool) (v : AVal) : AVal := if ok then v else AVal.err \"i64-range\"\n",
            "@[simp] def aRet61 (v : AVal) : AVal := if aIn61 v then v else AVal.err \"i64-range\"\n",
            "@[simp] def aI64VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i64vec (List.replicate n.toNat v)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToInts : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => h :: aPairListToInts t\n",
            "  | AVal.pair _ t => 0 :: aPairListToInts t\n",
            "  | _ => []\n",
            "@[simp] def aI64VecFromList (xs : AVal) : AVal := AVal.i64vec (aPairListToInts xs)\n",
            "@[simp] def aI64VecLen : AVal -> AVal | AVal.i64vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.i64vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int v\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.i64vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.i64vec xs else AVal.i64vec (xs.set ridx.toNat v)\n",
            "  | x, _, _ => x\n",
            "@[simp] def aSumInts : List Int -> Int\n",
            "  | [] => 0\n",
            "  | n :: rest => n + aSumInts rest\n",
            "@[simp] def aI64VecSum : AVal -> AVal | AVal.i64vec xs => AVal.int (aSumInts xs) | _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aI64VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat v\n",
            "@[simp] def aI64VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aI64VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat v\n",
            "@[simp] theorem aI64VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by\n",
            "  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aValToFloat : AVal -> Float\n",
            "  | AVal.float bits => Float.ofBits bits\n",
            "  | AVal.int n => Int.toFloat n\n",
            "  | _ => 0.0\n",
            "@[simp] def aValToF64Bits (v : AVal) : UInt64 := (aValToFloat v).toBits\n",
            "@[simp] def aF64VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.f64vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some b => AVal.float b\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF64VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.f64vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.f64vec xs else AVal.f64vec (xs.set ridx.toNat (aValToF64Bits v))\n",
            "  | x, _, _ => x\n",
            "-- Round an integer's magnitude directly to f32, using the significand's low bit for ties.\n",
            "@[simp] def aIntToF32Bits (n : Int) : UInt32 :=\n",
            "  let mag := n.natAbs\n",
            "  let e := mag.log2\n",
            "  let sign : Nat := if n < 0 then 2147483648 else 0\n",
            "  if mag = 0 then 0\n",
            "  else if e > 127 then UInt32.ofNat (sign + 2139095040)\n",
            "  else\n",
            "    let step := 2 ^ (e - 23)\n",
            "    let q := mag / step\n",
            "    let r := mag % step\n",
            "    let mant := if e < 23 then q * 2 ^ (23 - e)\n",
            "                else if 2 * r > step ∨ (2 * r = step ∧ q % 2 = 1) then q + 1 else q\n",
            "    UInt32.ofNat (sign + (e + 126) * 8388608 + mant)\n",
            "@[simp] def aIntToF32Float (n : Int) : Float := (Float32.ofBits (aIntToF32Bits n)).toFloat\n",
            "@[simp] def aValToF32Bits : AVal -> UInt32\n",
            "  | AVal.int n => aIntToF32Bits n\n",
            "  | v => (aValToFloat v).toFloat32.toBits\n",
            "@[simp] def aI32Wrap (n : Int) : Int :=\n",
            "  let m := Int.emod n 4294967296\n",
            "  if m >= 2147483648 then m - 4294967296 else m\n",
            "@[simp] def aU8Wrap (n : Int) : Int := Int.emod n 256\n",
            "@[simp] def aF32VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, v => if n < 0 then AVal.nil else AVal.f32vec (List.replicate n.toNat (aValToF32Bits v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToF32Bits : AVal -> List UInt32\n",
            "  | AVal.pair h t => aValToF32Bits h :: aPairListToF32Bits t\n",
            "  | _ => []\n",
            "@[simp] def aF32VecFromList (xs : AVal) : AVal := AVal.f32vec (aPairListToF32Bits xs)\n",
            "@[simp] def aF32VecLen : AVal -> AVal | AVal.f32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some b => AVal.float (Float32.ofBits b).toFloat.toBits\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.f32vec xs else AVal.f32vec (xs.set ridx.toNat (aValToF32Bits v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aF32VecAdd : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.f32vec (List.zipWith (fun a b => (Float32.ofBits a + Float32.ofBits b).toBits) xs ys)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecScale : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, s =>\n",
            "    let sb := aValToF32Bits s\n",
            "    AVal.f32vec (xs.map (fun a => (Float32.ofBits a * Float32.ofBits sb).toBits))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecDot : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.float (List.foldl (fun acc p => acc + (Float32.ofBits p.1).toFloat * (Float32.ofBits p.2).toFloat) 0.0 (xs.zip ys)).toBits\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecSum : AVal -> AVal\n",
            "  | AVal.f32vec xs => AVal.float (xs.foldl (fun acc b => acc + (Float32.ofBits b).toFloat) 0.0).toBits\n",
            "  | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i32vec (List.replicate n.toNat (aI32Wrap v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToI32s : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => aI32Wrap h :: aPairListToI32s t\n",
            "  | AVal.pair _ t => 0 :: aPairListToI32s t\n",
            "  | _ => []\n",
            "@[simp] def aI32VecFromList (xs : AVal) : AVal := AVal.i32vec (aPairListToI32s xs)\n",
            "@[simp] def aI32VecLen : AVal -> AVal | AVal.i32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int (aI32Wrap v)\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.i32vec xs else AVal.i32vec (xs.set ridx.toNat (aI32Wrap v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aI32VecAdd : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.i32vec (List.zipWith (fun a b => aI32Wrap (a + b)) xs ys)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecDot : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.int (List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecSum : AVal -> AVal | AVal.i32vec xs => AVal.int (aSumInts (xs.map aI32Wrap)) | _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.u8vec (List.replicate n.toNat (aU8Wrap v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToU8s : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => aU8Wrap h :: aPairListToU8s t\n",
            "  | AVal.pair _ t => 0 :: aPairListToU8s t\n",
            "  | _ => []\n",
            "@[simp] def aU8VecFromList (xs : AVal) : AVal := AVal.u8vec (aPairListToU8s xs)\n",
            "@[simp] def aU8VecLen : AVal -> AVal | AVal.u8vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int (aU8Wrap v)\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.u8vec xs else AVal.u8vec (xs.set ridx.toNat (aU8Wrap v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aU8FindList (target : Int) (idx : Int) : List Int -> Int\n",
            "  | [] => -1\n",
            "  | x :: xs => if x == target then idx else aU8FindList target (idx + 1) xs\n",
            "@[simp] def aU8VecFind : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int ch, AVal.int start =>\n",
            "    if start < 0 || start > Int.ofNat xs.length then AVal.err \"oob\"\n",
            "    else AVal.int (aU8FindList (aU8Wrap ch) start (xs.drop start.toNat))\n",
            "  | _, _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecSum : AVal -> AVal | AVal.u8vec xs => AVal.int (aSumInts (xs.map aU8Wrap)) | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aI32VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aI32Wrap v)\n",
            "@[simp] def aI32VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else aI32Wrap (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aI32VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aI32Wrap v)\n",
            "@[simp] def aI32VecAddTyped (xs ys : List Int) : List Int := List.zipWith (fun a b => aI32Wrap (a + b)) xs ys\n",
            "@[simp] def aI32VecDotTyped (xs ys : List Int) : Int :=\n",
            "  List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys)\n",
            "@[simp] def aI32VecSumTyped (xs : List Int) : Int := aSumInts (xs.map aI32Wrap)\n",
            "@[simp] theorem aI32VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aI32VecLenTyped (aI32VecSetTyped xs i v) = aI32VecLenTyped xs := by\n",
            "  unfold aI32VecLenTyped aI32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aU8VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aU8VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aU8Wrap v)\n",
            "@[simp] def aU8VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else aU8Wrap (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aU8VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aU8Wrap v)\n",
            "@[simp] theorem aU8VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by\n",
            "  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aU8VecFindTyped (xs : List Int) (ch start : Int) : Int :=\n",
            "  if start < 0 || start > Int.ofNat xs.length then -1\n",
            "  else aU8FindList (aU8Wrap ch) start (xs.drop start.toNat)\n",
            "@[simp] def aF32Cast (x : Float) : Float := x.toFloat32.toFloat\n",
            "@[simp] def aF32VecLenTyped (xs : List Float) : Int := Int.ofNat xs.length\n",
            "@[simp] def aF32VecMakeTyped (n : Int) (v : Float) : List Float := if n < 0 then [] else List.replicate n.toNat (aF32Cast v)\n",
            "@[simp] def aF32VecRefTyped (xs : List Float) (i : Int) : Float :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0.0 else aF32Cast (xs[ridx.toNat]?.getD 0.0)\n",
            "@[simp] def aF32VecSetTyped (xs : List Float) (i : Int) (v : Float) : List Float :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aF32Cast v)\n",
            "@[simp] theorem aF32VecLenTyped_set (xs : List Float) (i : Int) (v : Float) :\n",
            "    aF32VecLenTyped (aF32VecSetTyped xs i v) = aF32VecLenTyped xs := by\n",
            "  unfold aF32VecLenTyped aF32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aF32VecAddTyped (xs ys : List Float) : List Float :=\n",
            "  List.zipWith (fun a b => (a.toFloat32 + b.toFloat32).toFloat) xs ys\n",
            "@[simp] def aF32VecScaleTyped (xs : List Float) (s : Float) : List Float :=\n",
            "  let s32 := s.toFloat32\n",
            "  xs.map (fun a => (a.toFloat32 * s32).toFloat)\n",
            "@[simp] theorem aF32VecLenTyped_scale (xs : List Float) (s : Float) :\n",
            "    aF32VecLenTyped (aF32VecScaleTyped xs s) = aF32VecLenTyped xs := by\n",
            "  simp [aF32VecLenTyped, aF32VecScaleTyped]\n",
            "@[simp] def aF32VecDotTyped (xs ys : List Float) : Float :=\n",
            "  List.foldl (fun acc p => acc + (p.1.toFloat32.toFloat * p.2.toFloat32.toFloat)) 0.0 (xs.zip ys)\n",
            "@[simp] def aF32VecSumTyped (xs : List Float) : Float :=\n",
            "  xs.foldl (fun acc x => acc + x.toFloat32.toFloat) 0.0\n",
            "@[simp] def aAppend : AVal -> AVal -> AVal | AVal.pair h t, b => AVal.pair h (aAppend t b) | _, b => b\n",
            "@[simp] def aRevAcc : AVal -> AVal -> AVal | AVal.pair h t, acc => aRevAcc t (AVal.pair h acc) | _, acc => acc\n",
            "@[simp] def aReverse (xs : AVal) : AVal := aRevAcc xs AVal.nil\n",
            "@[simp] def aLenAcc : AVal -> Int -> Int | AVal.pair _ t, n => aLenAcc t (n + 1) | _, n => n\n",
            "-- runtime `length`: pair chain length; vector element count; string byte count; 0 for every other value (incl. typed vectors, maps, atoms)\n",
            "@[simp] def aLength : AVal -> AVal | AVal.vec xs => AVal.int xs.length | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | xs => AVal.int (aLenAcc xs 0)\n",
            "@[simp] def aNthNat : Nat -> AVal -> AVal\n",
            "  | 0, AVal.pair h _ => h\n",
            "  | n + 1, AVal.pair _ t => aNthNat n t\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aNth : AVal -> AVal -> AVal\n",
            "  | AVal.int i, xs => if i < 0 then AVal.nil else aNthNat i.toNat xs\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aAssocList (k : AVal) : AVal -> AVal\n",
            "  | AVal.pair (AVal.pair k' v') rest => if aKeyEq k k' then AVal.pair k' v' else aAssocList k rest\n",
            "  | AVal.pair _ rest => aAssocList k rest\n",
            "  | _ => AVal.nil\n",
            "@[simp] def aAssoc (k xs : AVal) : AVal :=\n",
            "  if aHasNaN k then aUnmodelled \"assoc-nan\" (AVal.pair k xs) else aAssocList k xs\n",
            "@[simp] def aMemberList (x : AVal) : AVal -> AVal\n",
            "  | AVal.pair h t => if aKeyEq x h then AVal.pair h t else aMemberList x t\n",
            "  | _ => AVal.nil\n",
            "@[simp] def aMember (x xs : AVal) : AVal :=\n",
            "  if aHasNaN x then aUnmodelled \"member-nan\" (AVal.pair x xs) else aMemberList x xs\n",
            "@[simp] def aStrLen : AVal -> AVal | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | _ => AVal.err \"not-str\"\n",
            "@[simp] def aStrAppend : AVal -> AVal -> AVal | AVal.str a, AVal.str b => AVal.str (a ++ b) | _, _ => AVal.err \"not-str\"\n",
            "-- Runtime interns symbols from strings with ASCII-only case folding (A-Z -> a-z; bytes >= 0x80 untouched).\n",
            "@[simp] def aFoldSym (s : String) : String := String.ofList (s.toList.map Char.toLower)\n",
            "@[simp] def aSymToStr : AVal -> AVal | AVal.sym s => AVal.str s | AVal.nil => AVal.str \"nil\" | _ => AVal.err \"not-sym\"\n",
            "@[simp] def aStrToSym : AVal -> AVal | AVal.str s => AVal.sym (aFoldSym s) | _ => AVal.err \"not-str\"\n",
            "@[simp] def aNumToStr : AVal -> AVal\n",
            "  | AVal.int n => AVal.str (toString n)\n",
            "  | AVal.float b => aUnmodelled \"number-to-string-float\" (AVal.float b)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i, AVal.int j =>\n",
            "    let bs := s.toUTF8\n",
            "    let n := Int.ofNat bs.size\n",
            "    let s0 := if i < 0 then i + n else i\n",
            "    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
            "    let e0 := if j < 0 then j + n else j\n",
            "    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
            "    if e1 <= s1 then AVal.str \"\"\n",
            "    else match String.fromUTF8? (bs.extract s1.toNat e1.toNat) with\n",
            "      | some r => AVal.str r\n",
            "      | none => aUnmodelled \"non-utf8-sub\" (AVal.pair (AVal.str s) (AVal.pair (AVal.int i) (AVal.int j)))\n",
            "  | _, _, _ => AVal.nil\n",
            "@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i =>\n",
            "    let bs := s.toUTF8\n",
            "    let ridx := if i < 0 then i + Int.ofNat bs.size else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else if h : ridx.toNat < bs.size then AVal.int (Int.ofNat (bs.get ridx.toNat h).toNat)\n",
            "    else AVal.nil\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aLen : AVal -> AVal\n",
            "  | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize)\n",
            "  | AVal.vec xs => AVal.int xs.length\n",
            "  | AVal.i64vec xs => AVal.int xs.length\n",
            "  | AVal.f64vec xs => AVal.int xs.length\n",
            "  | AVal.f32vec xs => AVal.int xs.length\n",
            "  | AVal.i32vec xs => AVal.int xs.length\n",
            "  | AVal.u8vec xs => AVal.int xs.length\n",
            "  | AVal.map kvs => AVal.int kvs.length\n",
            "  | AVal.pair h t => AVal.int (aLenAcc (AVal.pair h t) 0)\n",
            "  | AVal.nil => AVal.int 0\n",
            "  | _ => AVal.err \"type\"\n",
            "@[simp] def aAt : AVal -> AVal -> AVal\n",
            "  | AVal.vec xs, AVal.int i => aVecRef (AVal.vec xs) (AVal.int i)\n",
            "  | AVal.i64vec xs, AVal.int i => aI64VecRef (AVal.i64vec xs) (AVal.int i)\n",
            "  | AVal.f64vec xs, AVal.int i => aF64VecRef (AVal.f64vec xs) (AVal.int i)\n",
            "  | AVal.f32vec xs, AVal.int i => aF32VecRef (AVal.f32vec xs) (AVal.int i)\n",
            "  | AVal.i32vec xs, AVal.int i => aI32VecRef (AVal.i32vec xs) (AVal.int i)\n",
            "  | AVal.u8vec xs, AVal.int i => aU8VecRef (AVal.u8vec xs) (AVal.int i)\n",
            "  | AVal.str s, AVal.int i => aCharCodeAt (AVal.str s) (AVal.int i)\n",
            "  | AVal.pair h t, AVal.int i => aNth (AVal.int i) (AVal.pair h t)\n",
            "  | AVal.nil, AVal.int _ => AVal.nil\n",
            "-- Map indexing differs across runtimes. Preserve both operands in the opaque result.\n",
            "  | AVal.map kvs, k => aUnmodelled \"at-map\" (AVal.pair (AVal.map kvs) k)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPut : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, v => aMapPut (AVal.map kvs) k v\n",
            "  | AVal.vec xs, AVal.int i, v => aVecSet (AVal.vec xs) (AVal.int i) v\n",
            "  | AVal.i64vec xs, AVal.int i, v => aI64VecSet (AVal.i64vec xs) (AVal.int i) v\n",
            "  | AVal.f64vec xs, AVal.int i, v => aF64VecSet (AVal.f64vec xs) (AVal.int i) v\n",
            "  | AVal.f32vec xs, AVal.int i, v => aF32VecSet (AVal.f32vec xs) (AVal.int i) v\n",
            "  | AVal.i32vec xs, AVal.int i, v => aI32VecSet (AVal.i32vec xs) (AVal.int i) v\n",
            "  | AVal.u8vec xs, AVal.int i, v => aU8VecSet (AVal.u8vec xs) (AVal.int i) v\n",
            "  | _, k, v => AVal.map [(k, v)]\n",
            "-- Runtime printer (str of compound values). Escapes only \\t \\n \\r \" \\ inside strings; (quote x) prints as 'x;\n",
            "-- vectors nested deeper than 256 print as \"...\"; typed vectors / maps print as #<kind:N>.\n",
            "@[simp] def aEscList : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => (if c = '\\n' then ['\\\\', 'n'] else if c = '\\t' then ['\\\\', 't'] else if c = '\\r' then ['\\\\', 'r'] else if c = '\"' then ['\\\\', '\"'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aEscList t\n",
            "@[simp] def aIsQuoteSym : AVal -> Bool | AVal.sym s => decide (s = \"quote\") | _ => false\n",
            "-- Symbols print as their name unless the plain name would not read back (empty, nil, integer-like, \".\", leading #, or any of whitespace ( ) ; ' \" ` , | \\): then |name| with | and \\ escaped.\n",
            "@[simp] def aSymBadChar (c : Char) : Bool := c = ' ' || c = '\\t' || c = '\\n' || c = '\\r' || c = '(' || c = ')' || c = ';' || c = '\\'' || c = '\"' || c = '`' || c = ',' || c = '|' || c = '\\\\'\n",
            "@[simp] def aAllDigits : List Char -> Bool\n",
            "  | [] => true\n",
            "  | c :: t => decide ('0' ≤ c) && decide (c ≤ '9') && aAllDigits t\n",
            "@[simp] def aIntLike : List Char -> Bool\n",
            "  | [] => false\n",
            "  | c :: t => if c = '-' then (!t.isEmpty && aAllDigits t) else aAllDigits (c :: t)\n",
            "-- f64-literal-like names ([+-]? D+ (. D+)? ([eE] [+-]? D+)? with a fraction or exponent) also print as |name|: the readers turn them into floats.\n",
            "@[simp] def aSpanDig : List Char -> Nat × List Char\n",
            "  | [] => (0, [])\n",
            "  | c :: t => if decide ('0' ≤ c) && decide (c ≤ '9') then ((aSpanDig t).1 + 1, (aSpanDig t).2) else (0, c :: t)\n",
            "@[simp] def aSkipSign : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => if c = '-' || c = '+' then t else c :: t\n",
            "@[simp] def aFloatTail (hasFrac : Bool) : List Char -> Bool\n",
            "  | [] => hasFrac\n",
            "  | c :: t => if c = 'e' || c = 'E' then (decide (0 < (aSpanDig (aSkipSign t)).1) && (aSpanDig (aSkipSign t)).2.isEmpty) else false\n",
            "@[simp] def aFloatFrac : List Char -> Bool\n",
            "  | '.' :: t => decide (0 < (aSpanDig t).1) && aFloatTail true (aSpanDig t).2\n",
            "  | l => aFloatTail false l\n",
            "@[simp] def aFloatLike (l : List Char) : Bool := decide (0 < (aSpanDig (aSkipSign l)).1) && aFloatFrac (aSpanDig (aSkipSign l)).2\n",
            "@[simp] def aSymNeedsBar (s : String) : Bool := s.isEmpty || decide (s = \"nil\") || decide (s = \".\") || decide (s.toList.head? = some '#') || aIntLike s.toList || aFloatLike s.toList || s.toList.any aSymBadChar\n",
            "@[simp] def aBarEsc : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => (if c = '|' then ['\\\\', '|'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aBarEsc t\n",
            "@[simp] def aSymRepr (s : String) : String := if aSymNeedsBar s then \"|\" ++ String.ofList (aBarEsc s.toList) ++ \"|\" else s\n",
            "mutual\n",
            "@[simp] def aHasUnprintable : AVal -> Bool\n",
            "  | .float _ => true\n",
            "  | .err _ => true\n",
            "  | .pair a b => aHasUnprintable a || aHasUnprintable b\n",
            "  | .vec xs => aHasUnprintableList xs\n",
            "  | _ => false\n",
            "@[simp] def aHasUnprintableList : List AVal -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aHasUnprintable x || aHasUnprintableList xs\n",
            "end\n",
            "mutual\n",
            "@[simp] def aPrint : AVal -> Nat -> String\n",
            "  | .nil, _ => \"nil\"\n",
            "  | .int n, _ => toString n\n",
            "  | .float _, _ => \"#<float>\"\n",
            "  | .str s, _ => \"\\\"\" ++ String.ofList (aEscList s.toList) ++ \"\\\"\"\n",
            "  | .sym s, _ => aSymRepr s\n",
            "  | .pair (.sym \"quote\") (.pair x .nil), d => \"'\" ++ aPrint x d\n",
            "  | .pair h t, d => \"(\" ++ aPrint h d ++ aPrintTail t d ++ \")\"\n",
            "  | .vec xs, d => if d >= 256 then \"...\" else \"#(\" ++ aPrintItems xs (d + 1) ++ \")\"\n",
            "  | .i64vec xs, _ => \"#<i64-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .f64vec xs, _ => \"#<f64-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .f32vec xs, _ => \"#<f32-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .i32vec xs, _ => \"#<i32-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .u8vec xs, _ => \"#<u8-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .map kvs, _ => \"#<map:\" ++ toString kvs.length ++ \">\"\n",
            "  | .err _, _ => \"#<err>\"\n",
            "@[simp] def aPrintTail : AVal -> Nat -> String\n",
            "  | .nil, _ => \"\"\n",
            "  | .pair h t, d => \" \" ++ aPrint h d ++ aPrintTail t d\n",
            "  | x, d => \" . \" ++ aPrint x d\n",
            "@[simp] def aPrintItems : List AVal -> Nat -> String\n",
            "  | [], _ => \"\"\n",
            "  | x :: xs, d => aPrint x d ++ aPrintItemsTail xs d\n",
            "@[simp] def aPrintItemsTail : List AVal -> Nat -> String\n",
            "  | [], _ => \"\"\n",
            "  | x :: xs, d => \" \" ++ aPrint x d ++ aPrintItemsTail xs d\n",
            "end\n",
            "@[simp] def aStr : AVal -> AVal\n",
            "  | AVal.str s => AVal.str s\n",
            "  | AVal.sym s => AVal.str s\n",
            "  | AVal.int n => AVal.str (toString n)\n",
            "  | AVal.nil => AVal.str \"nil\"\n",
            "  | v => if aHasUnprintable v then aUnmodelled \"str\" v else AVal.str (aPrint v 0)\n",
            "@[simp] def aSym : AVal -> AVal\n",
            "  | AVal.sym s => AVal.sym s\n",
            "  | AVal.str s => AVal.sym (aFoldSym s)\n",
            "  | _ => AVal.err \"type\"\n",
            "-- Runtime integer parse (int / string-to-number on strings): skip leading ASCII blanks (9 10 13 32 only),\n",
            "-- optional single '+'/'-', then the maximal run of ASCII digits (value 0 if none); trailing text ignored; arbitrary precision.\n",
            "@[simp] def aSkipWs : List Char -> List Char\n",
            "  | c :: t => if c = ' ' || c = '\\n' || c = '\\r' || c = '\\t' then aSkipWs t else c :: t\n",
            "  | [] => []\n",
            "@[simp] def aDigitsAcc : List Char -> Int -> Int\n",
            "  | c :: t, acc => if 48 <= c.toNat && c.toNat <= 57 then aDigitsAcc t (acc * 10 + Int.ofNat (c.toNat - 48)) else acc\n",
            "  | [], acc => acc\n",
            "@[simp] def aParseIntChars : List Char -> Int\n",
            "  | '-' :: t => - aDigitsAcc t 0\n",
            "  | '+' :: t => aDigitsAcc t 0\n",
            "  | t => aDigitsAcc t 0\n",
            "@[simp] def aInt : AVal -> AVal\n",
            "  | AVal.int n => AVal.int n\n",
            "  | AVal.str s => AVal.int (aParseIntChars (aSkipWs s.toList))\n",
            "  | AVal.float b => aUnmodelled \"int-float\" (AVal.float b)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "\n"
        ]
    )
}

/// Alien's Minimal Formal Core Prelude (pure Lean 4 Init only, ZERO Mathlib, ZERO sorry, exact DecidableEq)
pub fn xal_emit_prelude(mod_name: Val) -> Val {
    bytes_concat(
        vec![
            "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
            "namespace ",
            mod_name,
            "\n\n",
            xal_emit_prelude_body()
        ]
    )
}

/// Returns the space-separated export list of all 239 AlienPrelude declarations re-exported into each self-test namespace.
pub fn xal_emit_prelude_exports() -> Val {
    bytes_concat(
        vec![
            "AVal decAVal decAValList decAValPairs aUnmodelled aUtdInt aTrue aBool aTruth aIsErr aTruth_aBool ",
            "aAdd aSub aMul aDiv aMod aFxModVal aFxHalf aIsFix aFxWrap aFxAddInt ",
            "aFxSubInt aFxMulInt aFxDivInt aFxModInt aFxAndInt aFxOrInt aFxXorInt aFxShlInt aFxShrInt aFxAdd ",
            "aFxSub aFxMul aFxDiv aFxMod aFxAnd aFxOr aFxXor aFxShl aFxShr aFxShlLit ",
            "aFxShrLit aLt aGt aLe aGe aNumEq aFxLt aFxGt aFxLe aFxGe ",
            "aFxEq aEq aPairListAny aPairListAll aF64ListEq aF32ListEq aValEq aValListEq aMapFwdEq aMapMemEq ",
            "aF64IsNaN aF32IsNaN aF64ListHasNaN aF32ListHasNaN aHasNaN aHasNaNList aHasNaNPairs aEqual aCaseHit aCons ",
            "aCar aListHeadOr aCdr aCadr aCddr aCaar aCdar aList aNull aNot ",
            "aPairp aNumP aSymP aStrP aVecP aI64VecP aF64VecP aF32VecP aI32VecP aU8VecP ",
            "aMapP aKeyEq aMapEmpty aMapGetList aMapGet aMapGetOrList aMapGetOr aMapRemoveList aMapPut aMapHasList ",
            "aMapHas aMapDel aMapLen aKeysDisjoint aMapGetList_remove_ne aMapGetOrList_remove_ne aMapHasList_remove_ne aVecRaw aVecRef aVecGetOr ",
            "aVecSet aVecLen aIn61 aIn64 aGuard aRet61 aI64VecMake aPairListToInts aI64VecFromList aI64VecLen ",
            "aI64VecRef aI64VecSet aSumInts aI64VecSum aI64VecLenTyped aI64VecMakeTyped aI64VecRefTyped aI64VecSetTyped aI64VecLenTyped_set aValToFloat ",
            "aValToF64Bits aF64VecRef aF64VecSet aIntToF32Bits aIntToF32Float aValToF32Bits aI32Wrap aU8Wrap aF32VecMake aPairListToF32Bits ",
            "aF32VecFromList aF32VecLen aF32VecRef aF32VecSet aF32VecAdd aF32VecScale aF32VecDot aF32VecSum aI32VecMake aPairListToI32s ",
            "aI32VecFromList aI32VecLen aI32VecRef aI32VecSet aI32VecAdd aI32VecDot aI32VecSum aU8VecMake aPairListToU8s aU8VecFromList ",
            "aU8VecLen aU8VecRef aU8VecSet aU8FindList aU8VecFind aU8VecSum aI32VecLenTyped aI32VecMakeTyped aI32VecRefTyped aI32VecSetTyped ",
            "aI32VecAddTyped aI32VecDotTyped aI32VecSumTyped aI32VecLenTyped_set aU8VecLenTyped aU8VecMakeTyped aU8VecRefTyped aU8VecSetTyped aU8VecLenTyped_set aU8VecFindTyped ",
            "aF32Cast aF32VecLenTyped aF32VecMakeTyped aF32VecRefTyped aF32VecSetTyped aF32VecLenTyped_set aF32VecAddTyped aF32VecScaleTyped aF32VecLenTyped_scale aF32VecDotTyped ",
            "aF32VecSumTyped aAppend aRevAcc aReverse aLenAcc aLength aNthNat aNth aAssocList aAssoc ",
            "aMemberList aMember aStrLen aStrAppend aFoldSym aSymToStr aStrToSym aNumToStr aSubstring aCharCodeAt ",
            "aLen aAt aPut aEscList aIsQuoteSym aSymBadChar aAllDigits aIntLike aSpanDig aSkipSign ",
            "aFloatTail aFloatFrac aFloatLike aSymNeedsBar aBarEsc aSymRepr aHasUnprintable aHasUnprintableList aPrint aPrintTail ",
            "aPrintItems aPrintItemsTail aStr aSym aSkipWs aDigitsAcc aParseIntChars aInt"
        ]
    )
}

/// Emits a self-test header importing the precompiled AlienPrelude .olean and re-exporting all prelude names into mod-name.
pub fn xal_emit_prelude_import(mod_name: Val) -> Val {
    bytes_concat(
        vec![
            "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
            "import AlienPrelude\n\n",
            "namespace ",
            mod_name,
            "\n\n",
            "set_option linter.unusedVariables false\n\n",
            "open AlienPrelude\n",
            "export AlienPrelude (",
            xal_emit_prelude_exports(),
            ")\n",
            "namespace AVal\n",
            "export AlienPrelude.AVal (nil int float str sym pair vec i64vec f64vec f32vec i32vec u8vec map err)\n",
            "end AVal\n\n"
        ]
    )
}

/// Extracts the struct-declaration map from the translator's 4-slot type environment vector.
pub fn xal_tenv_smap(tenv: Val) -> Val {
    if tenv.is_none() {
        None
    } else {
        al_at(tenv, 0)
    }
}

/// Extracts the `data` ADT declaration map from the translator's type environment vector.
pub fn xal_tenv_dmap(tenv: Val) -> Val {
    if tenv.is_none() {
        None
    } else {
        al_at(tenv, 1)
    }
}

/// Extracts the constructor-variant lookup map from the translator's type environment vector.
pub fn xal_tenv_vmap(tenv: Val) -> Val {
    if tenv.is_none() {
        None
    } else {
        al_at(tenv, 2)
    }
}

/// Extracts the typed struct-operation dispatch map from the translator's type environment vector.
pub fn xal_tenv_sop(tenv: Val) -> Val {
    if tenv.is_none() {
        None
    } else {
        al_at(tenv, 3)
    }
}

/// Emits a list of quoted S-expression elements as Lean `AVal` datum expressions.
pub fn xal_emit_datum_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_emit_datum_list(tail(xs), cons(xal_emit_datum(head(xs)), acc))
    }
}

/// Translates a quoted Alien datum (scalar, symbol, vector literal, or pair tree) into a Lean `AVal` literal.
pub fn xal_emit_datum(d: Val) -> Val {
    if d.is_none() {
        "AVal.nil"
    } else if al_eq(d, true) {
        "aTrue"
    } else if numberp(d) {
        concat("(AVal.int ", xal_lean_int(d), ")")
    } else if stringp(d) {
        concat("(AVal.str ", xal_lean_str(d), ")")
    } else if symbolp(d) {
        concat("(AVal.sym ", xal_lean_str(d.to_string()), ")")
    } else if vecp(d) {
        concat("(AVal.vec [", xal_join(xal_emit_datum_list(xal_vec_to_list(d), None), ", "), "])")
    } else if (pairp(d) && al_eq(head(d), sym("__xa_vec_lit")) && al_truthy(xal_proper_list_p(tail(d)))) {
        concat("(AVal.vec [", xal_join(xal_emit_datum_list(tail(d), None), ", "), "])")
    } else if pairp(d) {
        concat("(AVal.pair ", xal_emit_datum(head(d)), " ", xal_emit_datum(tail(d)), ")")
    } else {
        "AVal.nil"
    }
}

/// Translates a list of argument expressions into Lean `AVal` expressions in source order.
pub fn xal_emit_expr_list(xs: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_emit_expr_list(tail(xs), nf, int_vars, tenv, bvars, cons(xal_emit_expr(head(xs), nf, int_vars, tenv, bvars), acc))
    }
}

/// Left-folds a binary Lean function name over emitted argument strings for variadic operators.
pub fn xal_fold_left(op: Val, items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xal_fold_left(op, tail(items), concat("(", op, " ", acc, " ", head(items), ")"))
    }
}

/// Right-folds a binary Lean function name (such as `aAppend`) over a reversed argument list.
pub fn xal_fold_right_rev(op: Val, ritems: Val, acc: Val) -> Val {
    if ritems.is_none() {
        acc
    } else {
        xal_fold_right_rev(op, tail(ritems), concat("(", op, " ", head(ritems), " ", acc, ")"))
    }
}

/// Emits sequential `progn`/`with-arena` expressions via chained Lean `let _ := ...;` bindings.
pub fn xal_emit_progn(exprs: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if exprs.is_none() {
        "AVal.nil"
    } else if tail(exprs).is_none() {
        xal_emit_expr(head(exprs), nf, int_vars, tenv, bvars)
    } else {
        concat("(let _ := ", xal_emit_expr(head(exprs), nf, int_vars, tenv, bvars), "; ", xal_emit_progn(tail(exprs), nf, int_vars, tenv, bvars), ")")
    }
}

/// Emits short-circuiting `and` using `aTruth`, returning the final value or `AVal.nil`.
pub fn xal_emit_and(args: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if args.is_none() {
        "aTrue"
    } else if tail(args).is_none() {
        xal_emit_expr(head(args), nf, int_vars, tenv, bvars)
    } else {
        concat("(if aTruth ", xal_emit_expr(head(args), nf, int_vars, tenv, bvars), " then ", xal_emit_and(tail(args), nf, int_vars, tenv, bvars), " else AVal.nil)")
    }
}

/// Emits short-circuiting `or`, binding each test to `__xal_or` so truthy operands evaluate once.
pub fn xal_emit_or(args: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if args.is_none() {
        "AVal.nil"
    } else if tail(args).is_none() {
        xal_emit_expr(head(args), nf, int_vars, tenv, bvars)
    } else {
        concat("(let __xal_or := ", xal_emit_expr(head(args), nf, int_vars, tenv, bvars), "; if aTruth __xal_or then __xal_or else ", xal_emit_or(tail(args), nf, int_vars, tenv, bvars), ")")
    }
}

/// Recognizes an unshadowed `t` cond clause as an unconditional fallback branch.
pub fn xal_emit_cond_default_p(test: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    (
        al_eq(test, true) &&
        ((!(al_truthy(member(test, bvars)))) && (!(al_truthy(member(test, int_vars)))))
    )
}

/// Translates `cond` clauses into nested Lean `if aTruth ... then ... else ...` expressions.
pub fn xal_emit_cond(clauses: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if clauses.is_none() {
        "AVal.nil"
    } else {
        let cl = head(clauses);
        let test = head(cl);
        let body = tail(cl);
        let is_def = xal_emit_cond_default_p(test, int_vars, tenv, bvars);
        let bstr = (if body.is_none() { (if al_truthy(is_def) { "aTrue" } else { xal_emit_expr(test, nf, int_vars, tenv, bvars) }) } else { xal_emit_progn(body, nf, int_vars, tenv, bvars) });
        if al_truthy(is_def) {
            bstr
        } else {
            concat("(if aTruth ", xal_emit_expr(test, nf, int_vars, tenv, bvars), " then ", bstr, " else ", xal_emit_cond(tail(clauses), nf, int_vars, tenv, bvars), ")")
        }
    }
}

/// Validates `case` clauses, rejecting improper key lists and multiple `else`/`t` defaults.
pub fn xal_valid_case_clauses_p(cls: Val, seen_def: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xal_proper_list_p(cl)) && (xal_proper_list_len(cl) >= 2))) {
            None
        } else {
            let k = head(cl);
            if (al_eq(k, sym("else")) || al_eq(k, true)) {
                if al_truthy(seen_def) {
                    None
                } else {
                    xal_valid_case_clauses_p(tail(cls), true)
                }
            } else if (pairp(k) && (!al_truthy(xal_proper_list_p(k)))) {
                None
            } else {
                xal_valid_case_clauses_p(tail(cls), seen_def)
            }
        }
    }
}

/// Runtime `case` key semantics (observed): an atom key is one alternative, a list key is a set of
/// alternatives (each compared with `equal`), nil / () is the empty set (never matches).
/// Collects the alternative datums from a parenthesized `case` key list.
pub fn xal_case_key_list(xs: Val, acc: Val) -> Val {
    if pairp(xs) {
        xal_case_key_list(tail(xs), cons(head(xs), acc))
    } else {
        reverse(acc)
    }
}

/// Normalizes a `case` clause key into its list of `equal`-matched alternatives (empty for `nil`).
pub fn xal_case_key_alts(key: Val, acc: Val) -> Val {
    if key.is_none() {
        None
    } else if pairp(key) {
        xal_case_key_list(key, acc)
    } else {
        vec![key]
    }
}

/// Emits nested `aCaseHit __xal_sc [...]` checks for `case` arms, short-circuiting on `else`/`t`.
pub fn xal_emit_case_clauses(clauses: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if clauses.is_none() {
        "AVal.nil"
    } else {
        let cl = head(clauses);
        let key = head(cl);
        let body = xal_emit_progn(tail(cl), nf, int_vars, tenv, bvars);
        if (al_eq(key, sym("else")) || al_eq(key, true)) {
            body
        } else {
            concat("(if aTruth (aCaseHit __xal_sc [", xal_join(xal_emit_datum_list(xal_case_key_alts(key, None), None), ", "), "])", " then ", body, " else ", xal_emit_case_clauses(tail(clauses), nf, int_vars, tenv, bvars), ")")
        }
    }
}

/// Rebuilds a reversed `(list p1 p2 ...)` pattern into nested `(cons p1 (cons p2 nil))` patterns.
pub fn xal_desugar_list_pat_rev(rpats: Val, acc: Val) -> Val {
    if rpats.is_none() {
        acc
    } else {
        xal_desugar_list_pat_rev(tail(rpats), vec![sym("cons"), head(rpats), acc])
    }
}

/// Desugars a `match` `(list ...)` pattern into nested `cons` patterns ending in `nil`.
pub fn xal_desugar_list_pat(pats: Val) -> Val {
    xal_desugar_list_pat_rev(reverse(pats), None)
}

/// Accumulates element-wise `aVecRef` pattern-match conditions across vector/struct/variant fields.
pub fn xal_aval_pat_vec_conds(pats: Val, sv: Val, idx: Val, vmap: Val, smap: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        let acc1 = xal_aval_pat_conds(head(pats), concat("(aVecRef ", sv, " (AVal.int ", idx.to_string(), "))"), vmap, smap, acc);
        xal_aval_pat_vec_conds(tail(pats), sv, al_wrap((idx + 1)), vmap, smap, acc1)
    }
}

/// Disjunctively combines per-alternative Lean boolean predicates for an `(or ...)` match pattern.
pub fn xal_aval_or_conds(alts: Val, sv: Val, vmap: Val, smap: Val, acc: Val) -> Val {
    if alts.is_none() {
        reverse(acc)
    } else {
        let cs = reverse(xal_aval_pat_conds(head(alts), sv, vmap, smap, None));
        let cstr = (if cs.is_none() { "true" } else { concat("(", xal_join(cs, " && "), ")") });
        xal_aval_or_conds(tail(alts), sv, vmap, smap, cons(cstr, acc))
    }
}

/// Compiles an Alien `match` pattern into Lean `Bool` predicates over the scrutinee (using `aVecRaw` for ADT tags).
pub fn xal_aval_pat_conds(pat: Val, sv: Val, vmap: Val, smap: Val, acc: Val) -> Val {
    if pat.is_none() {
        cons(concat("decide (", sv, " = AVal.nil)"), acc)
    } else if al_eq(pat, true) {
        cons(concat("decide (", sv, " = aTrue)"), acc)
    } else if (numberp(pat) || stringp(pat)) {
        cons(concat("decide (", sv, " = ", xal_emit_datum(pat), ")"), acc)
    } else if symbolp(pat) {
        if al_eq(pat, sym("_")) {
            acc
        } else if ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()) {
            let vi = vmap.get(pat);
            let tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1));
            let c0 = concat("aTruth (aVecP ", sv, ")");
            let c1 = concat("decide (aVecLen ", sv, " = AVal.int 1)");
            let c2 = concat("decide (aVecRaw ", sv, " (AVal.int 0) = AVal.err ", xal_lean_str(tag), ")");
            cons(c2, cons(c1, cons(c0, acc)))
        } else {
            acc
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        let args = tail(pat);
        if (al_eq(hd, sym("quote")) && (xal_proper_list_len(args) == 1)) {
            cons(concat("decide (", sv, " = ", xal_emit_datum(head(args)), ")"), acc)
        } else if al_eq(hd, sym("or")) {
            if args.is_none() {
                cons("false", acc)
            } else {
                let aconds = xal_aval_or_conds(args, sv, vmap, smap, None);
                cons(concat("(", xal_join(aconds, " || "), ")"), acc)
            }
        } else if al_eq(hd, sym("list")) {
            xal_aval_pat_conds(xal_desugar_list_pat(args), sv, vmap, smap, acc)
        } else if (al_eq(hd, sym("cons")) && (xal_proper_list_len(args) == 2)) {
            let __th_1 = acc;
            let __th_2 = cons(concat("aTruth (aPairp ", sv, ")"), __th_1);
            let __th_3 = xal_aval_pat_conds(nth(0, args), concat("(aCar ", sv, ")"), vmap, smap, __th_2);
            xal_aval_pat_conds(nth(1, args), concat("(aCdr ", sv, ")"), vmap, smap, __th_3)
        } else if al_eq(hd, sym("vec")) {
            let k = xal_proper_list_len(args);
            let acc1 = cons(
                concat("decide (aVecLen ", sv, " = AVal.int ", k.to_string(), ")"),
                cons(concat("aTruth (aVecP ", sv, ")"), acc)
            );
            xal_aval_pat_vec_conds(args, sv, 0, vmap, smap, acc1)
        } else if ((!vmap.is_none()) && vmap.contains_key(hd)) {
            let vi = vmap.get(hd);
            let k = xal_proper_list_len(al_at(vi, 2));
            if (!(xal_proper_list_len(args) == k)) {
                cons("false", acc)
            } else {
                let tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1));
                let c0 = concat("aTruth (aVecP ", sv, ")");
                let c1 = concat("decide (aVecLen ", sv, " = AVal.int ", (al_wrap((k + 1))).to_string(), ")");
                let c2 = concat("decide (aVecRaw ", sv, " (AVal.int 0) = AVal.err ", xal_lean_str(tag), ")");
                xal_aval_pat_vec_conds(args, sv, 1, vmap, smap, cons(c2, cons(c1, cons(c0, acc))))
            }
        } else if ((!smap.is_none()) && smap.contains_key(hd)) {
            let sr = smap.get(hd);
            let k = xal_proper_list_len(al_at(sr, 1));
            if (!(xal_proper_list_len(args) == k)) {
                cons("false", acc)
            } else {
                let tag = concat("__struct_", hd.to_string());
                let c0 = concat("aTruth (aVecP ", sv, ")");
                let c1 = concat("decide (aVecLen ", sv, " = AVal.int ", (al_wrap((k + 1))).to_string(), ")");
                let c2 = concat("decide (aVecRef ", sv, " (AVal.int 0) = AVal.sym ", xal_lean_str(tag), ")");
                xal_aval_pat_vec_conds(args, sv, 1, vmap, smap, cons(c2, cons(c1, cons(c0, acc))))
            }
        } else {
            cons("false", acc)
        }
    } else {
        cons("false", acc)
    }
}

/// Accumulates `aVecRef` field bindings for sub-patterns of a vector, struct, or data-variant pattern.
pub fn xal_aval_pat_vec_binds(pats: Val, sv: Val, idx: Val, vmap: Val, smap: Val, bnds: Val, bvs: Val) -> Val {
    if pats.is_none() {
        cons(bnds, bvs)
    } else {
        let res = xal_aval_pat_binds(head(pats), concat("(aVecRef ", sv, " (AVal.int ", idx.to_string(), "))"), vmap, smap, bnds, bvs);
        xal_aval_pat_vec_binds(tail(pats), sv, al_wrap((idx + 1)), vmap, smap, head(res), tail(res))
    }
}

/// Extracts Lean `(var . scrutinee-projection)` bindings introduced by a `match` pattern (an `else` left after
/// `xal-mnorm-pat` binds like any variable).
pub fn xal_aval_pat_binds(pat: Val, sv: Val, vmap: Val, smap: Val, bnds: Val, bvs: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        cons(bnds, bvs)
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) ||
            ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            cons(bnds, bvs)
        } else {
            cons(cons(cons(xal_lean_var(pat), sv), bnds), cons(pat, bvs))
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        let args = tail(pat);
        if al_eq(hd, sym("quote")) {
            cons(bnds, bvs)
        } else if al_eq(hd, sym("list")) {
            xal_aval_pat_binds(xal_desugar_list_pat(args), sv, vmap, smap, bnds, bvs)
        } else if (al_eq(hd, sym("cons")) && (xal_proper_list_len(args) == 2)) {
            let r1 = xal_aval_pat_binds(nth(0, args), concat("(aCar ", sv, ")"), vmap, smap, bnds, bvs);
            xal_aval_pat_binds(nth(1, args), concat("(aCdr ", sv, ")"), vmap, smap, head(r1), tail(r1))
        } else if al_eq(hd, sym("vec")) {
            xal_aval_pat_vec_binds(args, sv, 0, vmap, smap, bnds, bvs)
        } else if (((!vmap.is_none()) && vmap.contains_key(hd)) || ((!smap.is_none()) && smap.contains_key(hd))) {
            xal_aval_pat_vec_binds(args, sv, 1, vmap, smap, bnds, bvs)
        } else {
            cons(bnds, bvs)
        }
    } else {
        cons(bnds, bvs)
    }
}

/// Wraps an emitted match arm body in nested Lean `let` bindings for all pattern variables.
pub fn xal_aval_wrap_binds_rev(rbnds: Val, bstr: Val) -> Val {
    if rbnds.is_none() {
        bstr
    } else {
        let b = head(rbnds);
        xal_aval_wrap_binds_rev(tail(rbnds), concat("(let ", head(b), " := ", tail(b), "; ", bstr, ")"))
    }
}

/// Reports whether any sub-pattern in an `(or ...)` list matches a declared `data` ADT constructor.
pub fn xal_pat_list_has_adt_p(pats: Val, vmap: Val) -> Val {
    if pats.is_none() {
        None
    } else if al_truthy(xal_pat_has_adt_p(head(pats), vmap)) {
        true
    } else {
        xal_pat_list_has_adt_p(tail(pats), vmap)
    }
}

/// Checks whether a single pattern references a `data` variant constructor (including inside `or`).
pub fn xal_pat_has_adt_p(pat: Val, vmap: Val) -> Val {
    if (symbolp(pat) &&
        (!(al_eq(pat, true))) &&
        (!(al_eq(pat, sym("else")))) &&
        (!(al_eq(pat, sym("_")))) &&
        vmap.contains_key(pat)) {
        true
    } else if (pairp(pat) &&
        symbolp(head(pat)) &&
        al_truthy(xaln_tag_p(pat, sym("or"))) &&
        al_truthy(xal_proper_list_p(pat))) {
        xal_pat_list_has_adt_p(tail(pat), vmap)
    } else if (pairp(pat) && symbolp(head(pat)) && vmap.contains_key(head(pat))) {
        true
    } else {
        None
    }
}

/// Detects ADT matches so a bare `t` arm acts as a wildcard fallback matching compiler semantics.
pub fn xal_match_has_adt_p(clauses: Val, vmap: Val) -> Val {
    if (clauses.is_none() || vmap.is_none()) {
        None
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xal_match_has_adt_p(tail(clauses), vmap)
        } else if al_truthy(xal_pat_has_adt_p(head(cl), vmap)) {
            true
        } else {
            xal_match_has_adt_p(tail(clauses), vmap)
        }
    }
}

/// Recognizes a bare `t` alternative of an `(or ...)` pattern: a literal `t`, never an ADT wildcard (an `else`
/// alternative is an ordinary binder).
pub fn xal_pat_or_lit_t_p(pat: Val) -> Val {
    al_eq(pat, true)
}

/// Tags each match clause with whether it originated from an expanded `(or ...)` pattern.
pub fn xal_tag_match_clauses(clauses: Val, from_or: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        xal_tag_match_clauses(tail(clauses), from_or, cons(vec![head(clauses), from_or], acc))
    }
}

/// Expands an `(or p1 p2 ...)` arm into individual tagged clauses so `t`/`else` inside `or` stays literal.
pub fn xal_match_expand_or_tagged_rev(ralts: Val, rest_cl: Val, rest: Val) -> Val {
    if ralts.is_none() {
        rest
    } else {
        xal_match_expand_or_tagged_rev(tail(ralts), rest_cl, cons(vec![cons(head(ralts), rest_cl), true], rest))
    }
}

/// Expands reversed `(or ...)` pattern alternatives into separate clauses sharing the same guard and body.
pub fn xal_match_expand_or_clauses_rev(ralts: Val, rest_cl: Val, rest: Val) -> Val {
    if ralts.is_none() {
        rest
    } else {
        xal_match_expand_or_clauses_rev(tail(ralts), rest_cl, cons(cons(head(ralts), rest_cl), rest))
    }
}

/// Expands the reversed alternatives of a GUARDED `(or ...)` clause into tagged items carrying the group marker `grp`
/// (`(cons 'grp R)`, R = the clauses after the whole `or` clause), so a failed guard skips every sibling alternative.
pub fn xal_match_expand_or_group_rev(ralts: Val, rest_cl: Val, grp: Val, rest: Val) -> Val {
    if ralts.is_none() {
        rest
    } else {
        xal_match_expand_or_group_rev(tail(ralts), rest_cl, grp, cons(vec![cons(head(ralts), rest_cl), true, grp], rest))
    }
}

/// Group marker of a tagged match item (see xal-match-expand-or-group-rev), or nil for an ordinary clause.
pub fn xal_match_item_grp(item: Val) -> Val {
    if (vecp(item) && (item.len() > 2)) {
        al_at(item, 2)
    } else {
        None
    }
}

/// Flattens nested top-level `(or ...)` alternatives in order, as the runtime does: `(or (or a b) c)` = `(or a b c)`.
pub fn xal_or_pat_flat_alts(pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        reverse(acc)
    } else if (pairp(head(pats)) &&
        al_truthy(xal_proper_list_p(head(pats))) &&
        al_truthy(xaln_tag_p(head(pats), sym("or")))) {
        xal_or_pat_flat_alts(tail(pats), xal_rev_append(xal_or_pat_flat_alts(cdar(pats), None), acc))
    } else {
        xal_or_pat_flat_alts(tail(pats), cons(head(pats), acc))
    }
}

/// Lowers the alternatives of a guarded `(or ...)` clause (F2): a failed pattern tries the next alternative, but the
/// guard runs once, for the first matching alternative, and on failure calls `__xal_ofall` (the clauses after the
/// whole `or` clause) exactly like the runtime, instead of retrying the guard on later alternatives.
pub fn xal_emit_or_guard_alts(alts: Val, guard: Val, body: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if alts.is_none() {
        "__xal_ofall ()"
    } else {
        let pat = head(alts);
        let vmap = xal_tenv_vmap(tenv);
        let smap = xal_tenv_smap(tenv);
        let is_wild = al_eq(pat, sym("_"));
        let conds = if al_truthy(is_wild) {
            None
        } else {
            reverse(xal_aval_pat_conds(pat, "__xal_m", vmap, smap, None))
        };
        let bres = if al_truthy(is_wild) {
            cons(None, None)
        } else {
            xal_aval_pat_binds(pat, "__xal_m", vmap, smap, None, None)
        };
        let new_bvs = xal_append_fast(tail(bres), bvars);
        let arm = xal_aval_wrap_binds_rev(head(bres), concat("(if aTruth ", xal_emit_expr(guard, nf, int_vars, tenv, new_bvs), " then ", xal_emit_progn(body, nf, int_vars, tenv, new_bvs), " else __xal_ofall ())"));
        if conds.is_none() {
            arm
        } else {
            concat("(if (", xal_join(conds, " && "), ") then ", arm, " else ", xal_emit_or_guard_alts(tail(alts), guard, body, nf, int_vars, tenv, bvars), ")")
        }
    }
}

/// Compiles `match` clauses (including `:when` guards and `or` patterns) into Lean conditionals with fallthrough thunks.
pub fn xal_emit_match_clauses(clauses: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val, is_adt: Val) -> Val {
    if clauses.is_none() {
        "AVal.nil"
    } else {
        let item = head(clauses);
        let cl = (if vecp(item) { al_at(item, 0) } else { item });
        let from_or = (if vecp(item) { al_at(item, 1) } else { None });
        let sr = xal_split_match_clause(cl);
        if (al_at(sr, 0)).is_none() {
            xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt)
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body0 = al_at(sr, 4);
            let body = (if body0.is_none() { vec![None] } else { body0 });
            if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && al_truthy(xaln_tag_p(pat, sym("or")))) {
                if tail(pat).is_none() {
                    xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt)
                } else if al_truthy(hasg) {
                    concat("(let __xal_ofall := fun (_ : Unit) => ", xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt), "; ", xal_emit_or_guard_alts(xal_or_pat_flat_alts(tail(pat), None), guard, body, nf, int_vars, tenv, bvars), ")")
                } else {
                    xal_emit_match_clauses(xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(clauses)), nf, int_vars, tenv, bvars, is_adt)
                }
            } else {
                let vmap = xal_tenv_vmap(tenv);
                let smap = xal_tenv_smap(tenv);
                let is_wild = if al_eq(pat, sym("_")) {
                    true
                } else {
                    (if (!al_truthy(from_or)) { (if al_eq(pat, true) { is_adt } else { None }) } else { None })
                };
                let conds = if al_truthy(is_wild) {
                    None
                } else {
                    reverse(xal_aval_pat_conds(pat, "__xal_m", vmap, smap, None))
                };
                let bres = if al_truthy(is_wild) {
                    cons(None, None)
                } else {
                    xal_aval_pat_binds(pat, "__xal_m", vmap, smap, None, None)
                };
                let rbnds = head(bres);
                let new_bvs = xal_append_fast(tail(bres), bvars);
                let raw_bstr = xal_emit_progn(body, nf, int_vars, tenv, new_bvs);
                if al_truthy(hasg) {
                    let gstr = xal_emit_expr(guard, nf, int_vars, tenv, new_bvs);
                    let next_str = xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt);
                    if conds.is_none() {
                        xal_aval_wrap_binds_rev(rbnds, concat("(if aTruth ", gstr, " then ", raw_bstr, " else ", next_str, ")"))
                    } else {
                        concat("(let __xal_fall := fun (_ : Unit) => ", next_str, "; ", "if (", xal_join(conds, " && "), ") then ", xal_aval_wrap_binds_rev(rbnds, concat("(if aTruth ", gstr, " then ", raw_bstr, " else __xal_fall ())")), " else __xal_fall ())")
                    }
                } else {
                    let bstr = xal_aval_wrap_binds_rev(rbnds, raw_bstr);
                    if conds.is_none() {
                        bstr
                    } else {
                        concat("(if (", xal_join(conds, " && "), ") then ", bstr, " else ", xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt), ")")
                    }
                }
            }
        }
    }
}

/// Translates a `match` form into Lean, propagating `AVal.err` scrutinees before testing pattern arms.
pub fn xal_emit_match(scrut: Val, clauses: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    let is_adt = xal_match_has_adt_p(clauses, xal_tenv_vmap(tenv));
    concat("(let __xal_m := ", xal_emit_expr(scrut, nf, int_vars, tenv, bvars), "; if aIsErr __xal_m then __xal_m else ", xal_emit_match_clauses(xal_tag_match_clauses(clauses, None, None), nf, int_vars, tenv, bvars, is_adt), ")")
}

/// Removes every occurrence of a shadowed symbol from a variable list (such as `int-vars`).
pub fn xal_remove_sym(sym_2: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_remove_sym(sym_2, tail(xs), (if al_truthy(xaln_tag_p(xs, sym_2)) { acc } else { cons(head(xs), acc) }))
    }
}

/// Removes a list of newly bound symbols from an outer variable list to preserve lexical shadowing.
pub fn xal_remove_syms(syms: Val, xs: Val) -> Val {
    if (syms.is_none() || xs.is_none()) {
        xs
    } else {
        xal_remove_syms(tail(syms), xal_remove_sym(head(syms), xs, None))
    }
}

/// Emits sequential `let*` bindings as nested Lean `let` expressions while tracking shadowed vars.
pub fn xal_emit_let_star(binds: Val, body: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if binds.is_none() {
        xal_emit_progn(body, nf, int_vars, tenv, bvars)
    } else {
        let b = head(binds);
        let vsym = xal_let_lhs_sym(head(b));
        let vname = xal_lean_var(vsym);
        let vexpr = xal_emit_expr(head(tail(b)), nf, int_vars, tenv, bvars);
        let iv2 = xal_remove_sym(vsym, int_vars, None);
        concat("(let ", vname, " := ", vexpr, "; ", xal_emit_let_star(tail(binds), body, nf, iv2, tenv, cons(vsym, bvars)), ")")
    }
}

/// Collects encoded Lean local parameter names for a parallel `let` binding header.
pub fn xal_let_param_names(binds: Val, acc: Val) -> Val {
    if binds.is_none() {
        reverse(acc)
    } else {
        xal_let_param_names(tail(binds), cons(xal_lean_var(xal_let_lhs_sym(head(head(binds)))), acc))
    }
}

/// Emits all parallel `let` initializer expressions under the outer lexical environment.
pub fn xal_let_val_exprs(binds: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val, acc: Val) -> Val {
    if binds.is_none() {
        reverse(acc)
    } else {
        xal_let_val_exprs(tail(binds), nf, int_vars, tenv, bvars, cons(xal_emit_expr(head(tail(head(binds))), nf, int_vars, tenv, bvars), acc))
    }
}

/// Translates parallel `let`/`par-let` as an immediately applied Lean lambda so bindings do not see each other.
pub fn xal_emit_let(binds: Val, body: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if binds.is_none() {
        xal_emit_progn(body, nf, int_vars, tenv, bvars)
    } else if tail(binds).is_none() {
        xal_emit_let_star(binds, body, nf, int_vars, tenv, bvars)
    } else {
        let pnames = xal_let_param_names(binds, None);
        let vexprs = xal_let_val_exprs(binds, nf, int_vars, tenv, bvars, None);
        let bns = xal_bind_names(binds, None);
        let bvars2 = xal_append_fast(bns, bvars);
        let iv2 = xal_remove_syms(bns, int_vars);
        let bstr = xal_emit_progn(body, nf, iv2, tenv, bvars2);
        concat("((fun ", xal_join(pnames, " "), " => ", bstr, ") ", xal_join(vexprs, " "), ")")
    }
}

/// Emits `__xal_mvN` temporary `let` bindings for each produced value of a `mv-let`/`bind` form.
pub fn xal_emit_mv_tmp_binds(es: Val, idx: Val, acc: Val) -> Val {
    if es.is_none() {
        reverse(acc)
    } else {
        xal_emit_mv_tmp_binds(tail(es), al_wrap((idx + 1)), cons(concat("let __xal_mv", idx.to_string(), " := ", head(es), "; "), acc))
    }
}

/// Runtime semantics (observed): the first variable gets the producer's first value, the remaining
/// variables get the remaining values of a literal (values ...) producer or nil; a producer that is not a
/// (values ...) form yields exactly one value.  Extra values are ignored, missing ones are nil.
pub fn xal_emit_mv_vars(vars: Val, idx: Val, nvals: Val, bstr: Val) -> Val {
    if vars.is_none() {
        bstr
    } else {
        let v = xal_lean_var(head(vars));
        concat("(let ", v, " := ", (if (idx < nvals) { concat("__xal_mv", idx.to_string()) } else { "AVal.nil" }), "; ", xal_emit_mv_vars(tail(vars), al_wrap((idx + 1)), nvals, bstr), ")")
    }
}

/// Translates `mv-let`/`bind`, binding multiple values from a direct `(values ...)` producer or padding with `AVal.nil`.
pub fn xal_emit_mv_let(vars: Val, prod: Val, body: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    let lit_vals = if pairp(prod) {
        (if al_truthy(xaln_tag_p(prod, sym("values"))) { xal_proper_list_p(prod) } else { None })
    } else {
        None
    };
    let pes = if al_truthy(lit_vals) {
        xal_emit_expr_list(tail(prod), nf, int_vars, tenv, bvars, None)
    } else {
        vec![xal_emit_expr(prod, nf, int_vars, tenv, bvars)]
    };
    let bvars2 = xal_append_fast(vars, bvars);
    let iv2 = xal_remove_syms(vars, int_vars);
    let bstr = xal_emit_progn(body, nf, iv2, tenv, bvars2);
    let nvals = xal_proper_list_len(pes);
    concat("(", xal_join(xal_emit_mv_tmp_binds(pes, 0, None), ""), xal_emit_mv_vars(vars, 0, nvals, bstr), ")")
}

/// Folds key-value pairs from a `(map k1 v1 ...)` literal into nested `aMapPut` calls over `aMapEmpty`.
pub fn xal_emit_map_lit(es: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else if tail(es).is_none() {
        acc
    } else {
        xal_emit_map_lit(tail(tail(es)), concat("(aMapPut ", acc, " ", head(es), " ", head(tail(es)), ")"))
    }
}

/// Maps 1-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
pub fn xal_builtin_unary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("car") {
        "aCar"
    } else if __xar_case_k == sym("cdr") {
        "aCdr"
    } else if __xar_case_k == sym("cadr") {
        "aCadr"
    } else if __xar_case_k == sym("cddr") {
        "aCddr"
    } else if __xar_case_k == sym("caar") {
        "aCaar"
    } else if __xar_case_k == sym("cdar") {
        "aCdar"
    } else if __xar_case_k == sym("null") {
        "aNull"
    } else if __xar_case_k == sym("not") {
        "aNot"
    } else if __xar_case_k == sym("pairp") {
        "aPairp"
    } else if __xar_case_k == sym("numberp") {
        "aNumP"
    } else if __xar_case_k == sym("symbolp") {
        "aSymP"
    } else if __xar_case_k == sym("stringp") {
        "aStrP"
    } else if __xar_case_k == sym("vecp") {
        "aVecP"
    } else if __xar_case_k == sym("mapp") {
        "aMapP"
    } else if __xar_case_k == sym("reverse") {
        "aReverse"
    } else if __xar_case_k == sym("length") {
        "aLength"
    } else if __xar_case_k == sym("vec-len") {
        "aVecLen"
    } else if __xar_case_k == sym("map-len") {
        "aMapLen"
    } else if __xar_case_k == sym("len") {
        "aLen"
    } else if __xar_case_k == sym("string-length") {
        "aStrLen"
    } else if __xar_case_k == sym("symbol-to-string") {
        "aSymToStr"
    } else if __xar_case_k == sym("string-to-symbol") {
        "aStrToSym"
    } else if __xar_case_k == sym("sym") {
        "aSym"
    } else if __xar_case_k == sym("number-to-string") {
        "aNumToStr"
    } else if __xar_case_k == sym("str") {
        "aStr"
    } else if __xar_case_k == sym("string-to-number") {
        "aInt"
    } else if __xar_case_k == sym("int") {
        "aInt"
    } else if __xar_case_k == sym("i64-vec-from-list") {
        "aI64VecFromList"
    } else if __xar_case_k == sym("i64-vec-len") {
        "aI64VecLen"
    } else if __xar_case_k == sym("i64-vec-sum") {
        "aI64VecSum"
    } else if __xar_case_k == sym("i64-vecp") {
        "aI64VecP"
    } else if __xar_case_k == sym("f64-vecp") {
        "aF64VecP"
    } else if __xar_case_k == sym("f32-vec-from-list") {
        "aF32VecFromList"
    } else if __xar_case_k == sym("f32-vec-len") {
        "aF32VecLen"
    } else if __xar_case_k == sym("f32-vec-sum") {
        "aF32VecSum"
    } else if __xar_case_k == sym("f32-vecp") {
        "aF32VecP"
    } else if __xar_case_k == sym("i32-vec-from-list") {
        "aI32VecFromList"
    } else if __xar_case_k == sym("i32-vec-len") {
        "aI32VecLen"
    } else if __xar_case_k == sym("i32-vec-sum") {
        "aI32VecSum"
    } else if __xar_case_k == sym("i32-vecp") {
        "aI32VecP"
    } else if __xar_case_k == sym("u8-vec-from-list") {
        "aU8VecFromList"
    } else if __xar_case_k == sym("u8-vec-len") {
        "aU8VecLen"
    } else if __xar_case_k == sym("u8-vec-sum") {
        "aU8VecSum"
    } else if __xar_case_k == sym("u8-vecp") {
        "aU8VecP"
    } else {
        None
    }
}

/// Maps 2-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
pub fn xal_builtin_binary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("cons") {
        "aCons"
    } else if __xar_case_k == sym("/") {
        "aDiv"
    } else if __xar_case_k == sym("mod") {
        "aMod"
    } else if __xar_case_k == sym("fx/") {
        "aFxDiv"
    } else if __xar_case_k == sym("fxmod") {
        "aFxMod"
    } else if __xar_case_k == sym("fxand") {
        "aFxAnd"
    } else if __xar_case_k == sym("fxor") {
        "aFxOr"
    } else if __xar_case_k == sym("fxxor") {
        "aFxXor"
    } else if __xar_case_k == sym("fxshl") {
        "aFxShl"
    } else if __xar_case_k == sym("fxshr") {
        "aFxShr"
    } else if __xar_case_k == sym("<") {
        "aLt"
    } else if __xar_case_k == sym(">") {
        "aGt"
    } else if __xar_case_k == sym("<=") {
        "aLe"
    } else if __xar_case_k == sym(">=") {
        "aGe"
    } else if __xar_case_k == sym("=") {
        "aNumEq"
    } else if __xar_case_k == sym("fx<") {
        "aFxLt"
    } else if __xar_case_k == sym("fx>") {
        "aFxGt"
    } else if __xar_case_k == sym("fx<=") {
        "aFxLe"
    } else if __xar_case_k == sym("fx>=") {
        "aFxGe"
    } else if __xar_case_k == sym("fx=") {
        "aFxEq"
    } else if __xar_case_k == sym("eq") {
        "aEq"
    } else if __xar_case_k == sym("equal") {
        "aEqual"
    } else if __xar_case_k == sym("map-get") {
        "aMapGet"
    } else if __xar_case_k == sym("get") {
        "aMapGet"
    } else if __xar_case_k == sym("map-has") {
        "aMapHas"
    } else if __xar_case_k == sym("has") {
        "aMapHas"
    } else if __xar_case_k == sym("map-del") {
        "aMapDel"
    } else if __xar_case_k == sym("del") {
        "aMapDel"
    } else if __xar_case_k == sym("char-code-at") {
        "aCharCodeAt"
    } else if __xar_case_k == sym("byte") {
        "aCharCodeAt"
    } else if __xar_case_k == sym("vec-ref") {
        "aVecRef"
    } else if __xar_case_k == sym("at") {
        "aAt"
    } else if __xar_case_k == sym("nth") {
        "aNth"
    } else if __xar_case_k == sym("assoc") {
        "aAssoc"
    } else if __xar_case_k == sym("member") {
        "aMember"
    } else if __xar_case_k == sym("list-head-or") {
        "aListHeadOr"
    } else if __xar_case_k == sym("i64-vec-make") {
        "aI64VecMake"
    } else if __xar_case_k == sym("i64-vec-ref") {
        "aI64VecRef"
    } else if __xar_case_k == sym("f32-vec-make") {
        "aF32VecMake"
    } else if __xar_case_k == sym("f32-vec-ref") {
        "aF32VecRef"
    } else if __xar_case_k == sym("f32-vec-dot") {
        "aF32VecDot"
    } else if __xar_case_k == sym("f32-vec-add") {
        "aF32VecAdd"
    } else if __xar_case_k == sym("f32-vec-scale") {
        "aF32VecScale"
    } else if __xar_case_k == sym("i32-vec-make") {
        "aI32VecMake"
    } else if __xar_case_k == sym("i32-vec-ref") {
        "aI32VecRef"
    } else if __xar_case_k == sym("i32-vec-add") {
        "aI32VecAdd"
    } else if __xar_case_k == sym("i32-vec-dot") {
        "aI32VecDot"
    } else if __xar_case_k == sym("u8-vec-make") {
        "aU8VecMake"
    } else if __xar_case_k == sym("u8-vec-ref") {
        "aU8VecRef"
    } else {
        None
    }
}

/// Maps 3-argument typed-vector Alien builtins to their Lean `AVal` prelude function names.
pub fn xal_builtin_ternary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("map-get-or") {
        "aMapGetOr"
    } else if __xar_case_k == sym("get-or") {
        "aMapGetOr"
    } else if __xar_case_k == sym("vec-get-or") {
        "aVecGetOr"
    } else if __xar_case_k == sym("f32-vec-set") {
        "aF32VecSet"
    } else if __xar_case_k == sym("i32-vec-set") {
        "aI32VecSet"
    } else if __xar_case_k == sym("u8-vec-set") {
        "aU8VecSet"
    } else if __xar_case_k == sym("u8-vec-find") {
        "aU8VecFind"
    } else {
        None
    }
}

/// Core AST-to-Lean `AVal` expression translator handling special forms, builtins, ADT ctors, and fuel-passing calls.
pub fn xal_emit_expr(expr: Val, nf: Val, int_vars: Val, tenv: Val, bvars: Val) -> Val {
    if expr.is_none() {
        "AVal.nil"
    } else if al_eq(expr, true) {
        "aTrue"
    } else if numberp(expr) {
        concat("(AVal.int ", xal_lean_int(expr), ")")
    } else if stringp(expr) {
        concat("(AVal.str ", xal_lean_str(expr), ")")
    } else if symbolp(expr) {
        if ((!int_vars.is_none()) && al_truthy(member(expr, int_vars))) {
            concat("(AVal.int ", xal_lean_var(expr), ")")
        } else if al_truthy(member(expr, bvars)) {
            xal_lean_var(expr)
        } else {
            let vmap = xal_tenv_vmap(tenv);
            if ((!vmap.is_none()) && vmap.contains_key(expr) && (al_at(vmap.get(expr), 2)).is_none()) {
                concat("(aUnmodelled \"nullary-ctor-fn\" AVal.nil)")
            } else {
                xal_lean_ident(expr)
            }
        }
    } else if vecp(expr) {
        xal_emit_datum(expr)
    } else if (!pairp(expr)) {
        "AVal.nil"
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if al_eq(hd, sym("quote")) {
            xal_emit_datum(head(args))
        } else if (al_eq(hd, sym("__xa_vec_lit")) && al_truthy(xal_proper_list_p(args))) {
            concat("(AVal.vec [", xal_join(xal_emit_datum_list(args, None), ", "), "])")
        } else if al_eq(hd, sym("if")) {
            let c = xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars);
            let tbr = xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars);
            let fbr = if (xal_proper_list_len(args) >= 3) {
                xal_emit_expr(nth(2, args), nf, int_vars, tenv, bvars)
            } else {
                "AVal.nil"
            };
            concat("(if aTruth ", c, " then ", tbr, " else ", fbr, ")")
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) {
            xal_emit_let(head(args), tail(args), nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("let*")) {
            xal_emit_let_star(head(args), tail(args), nf, int_vars, tenv, bvars)
        } else if (al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) {
            xal_emit_mv_let(head(args), head(tail(args)), tail(tail(args)), nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("values")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "AVal.nil"
            } else if tail(es).is_none() {
                head(es)
            } else {
                concat("(aList [", xal_join(es, ", "), "])")
            }
        } else if (al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) {
            xal_emit_progn(args, nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("and")) {
            xal_emit_and(args, nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("or")) {
            xal_emit_or(args, nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("cond")) {
            xal_emit_cond(args, nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("case")) {
            concat("(let __xal_sc := ", xal_emit_expr(head(args), nf, int_vars, tenv, bvars), "; ", xal_emit_case_clauses(tail(args), nf, int_vars, tenv, bvars), ")")
        } else if al_eq(hd, sym("match")) {
            xal_emit_match(head(args), tail(args), nf, int_vars, tenv, bvars)
        } else if al_eq(hd, sym("+")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 0)"
            } else if tail(es).is_none() {
                head(es)
            } else {
                xal_fold_left("aAdd", tail(es), head(es))
            }
        } else if al_eq(hd, sym("fx+")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 0)"
            } else if tail(es).is_none() {
                concat("(aFxAdd (AVal.int 0) ", head(es), ")")
            } else {
                xal_fold_left("aFxAdd", tail(es), head(es))
            }
        } else if al_eq(hd, sym("*")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 1)"
            } else if tail(es).is_none() {
                head(es)
            } else {
                xal_fold_left("aMul", tail(es), head(es))
            }
        } else if al_eq(hd, sym("fx*")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 1)"
            } else if tail(es).is_none() {
                concat("(aFxMul (AVal.int 1) ", head(es), ")")
            } else {
                xal_fold_left("aFxMul", tail(es), head(es))
            }
        } else if al_eq(hd, sym("-")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 0)"
            } else if tail(es).is_none() {
                concat("(aSub (AVal.int 0) ", head(es), ")")
            } else {
                xal_fold_left("aSub", tail(es), head(es))
            }
        } else if al_eq(hd, sym("fx-")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.int 0)"
            } else if tail(es).is_none() {
                concat("(aFxSub (AVal.int 0) ", head(es), ")")
            } else {
                xal_fold_left("aFxSub", tail(es), head(es))
            }
        } else if al_eq(hd, sym("list")) {
            concat("(aList [", xal_join(xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None), ", "), "])")
        } else if al_eq(hd, sym("vec")) {
            concat("(AVal.vec [", xal_join(xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None), ", "), "])")
        } else if al_eq(hd, sym("append")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "AVal.nil"
            } else if tail(es).is_none() {
                head(es)
            } else {
                let rev = reverse(es);
                xal_fold_right_rev("aAppend", tail(rev), head(rev))
            }
        } else if (al_eq(hd, sym("string-append")) || al_eq(hd, sym("cat"))) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            if es.is_none() {
                "(AVal.str \"\")"
            } else if tail(es).is_none() {
                head(es)
            } else {
                xal_fold_left("aStrAppend", tail(es), head(es))
            }
        } else if (al_eq(hd, sym("substring")) || al_eq(hd, sym("sub"))) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            concat("(aSubstring ", xal_join(es, " "), ")")
        } else if al_eq(hd, sym("make-map")) {
            "aMapEmpty"
        } else if al_eq(hd, sym("map")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            xal_emit_map_lit(es, "aMapEmpty")
        } else if al_eq(hd, sym("map-put")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            concat("(aMapPut ", xal_join(es, " "), ")")
        } else if al_eq(hd, sym("put")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            concat("(aPut ", xal_join(es, " "), ")")
        } else if al_eq(hd, sym("vec-set")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            concat("(aVecSet ", xal_join(es, " "), ")")
        } else if al_eq(hd, sym("i64-vec-set")) {
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            concat("(aI64VecSet ", xal_join(es, " "), ")")
        } else if ((!xal_builtin_unary(hd).is_none()) && (xal_proper_list_len(args) == 1)) {
            concat("(", xal_builtin_unary(hd), " ", xal_emit_expr(head(args), nf, int_vars, tenv, bvars), ")")
        } else if ((al_eq(hd, sym("fxshl")) || al_eq(hd, sym("fxshr"))) &&
            (xal_proper_list_len(args) == 2) &&
            numberp(nth(1, args)) &&
            (!(al_truthy(xal_safe_const_for_cmp(nth(1, args), true))))) {
            concat("(", (if al_eq(hd, sym("fxshl")) { "aFxShlLit" } else { "aFxShrLit" }), " ", xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars), " ", xal_lean_int(nth(1, args)), ")")
        } else if ((!xal_builtin_binary(hd).is_none()) && (xal_proper_list_len(args) == 2)) {
            concat("(", xal_builtin_binary(hd), " ", xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars), " ", xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars), ")")
        } else if ((!xal_builtin_ternary(hd).is_none()) && (xal_proper_list_len(args) == 3)) {
            concat("(", xal_builtin_ternary(hd), " ", xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars), " ", xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars), " ", xal_emit_expr(nth(2, args), nf, int_vars, tenv, bvars), ")")
        } else if al_truthy({
            let vmap = xal_tenv_vmap(tenv);
            (
                (!vmap.is_none()) &&
                (
                    vmap.contains_key(hd) &&
                    (xal_proper_list_len(args) == xal_proper_list_len(al_at(vmap.get(hd), 2)))
                )
            )
        }) {
            let vi = xal_tenv_vmap(tenv).get(hd);
            let tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1));
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            xal_data_ctor_wrap(tag, al_at(vi, 3), es)
        } else {
            let lname = xal_lean_ident(hd);
            let es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None);
            let need_f = nf.contains_key(hd);
            let all_args = (if al_truthy(need_f) { cons("fuel", es) } else { es });
            if all_args.is_none() {
                lname
            } else {
                concat("(", lname, " ", xal_join(all_args, " "), ")")
            }
        }
    }
}

/// Direct unboxed Int expression emitter (for auto-detected pure integer functions)
/// Maps fixnum binary operators to their unboxed Lean `Int -> Int -> Int` wrapping helpers.
pub fn xal_fx_bin_int_fn(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fx+") {
        "aFxAddInt"
    } else if __xar_case_k == sym("fx-") {
        "aFxSubInt"
    } else if __xar_case_k == sym("fx*") {
        "aFxMulInt"
    } else if __xar_case_k == sym("fx/") {
        "aFxDivInt"
    } else if __xar_case_k == sym("fxmod") {
        "aFxModInt"
    } else if __xar_case_k == sym("fxand") {
        "aFxAndInt"
    } else if __xar_case_k == sym("fxor") {
        "aFxOrInt"
    } else if __xar_case_k == sym("fxxor") {
        "aFxXorInt"
    } else if __xar_case_k == sym("fxshl") {
        "aFxShlInt"
    } else if __xar_case_k == sym("fxshr") {
        "aFxShrInt"
    } else {
        None
    }
}

/// Identifies fixnum comparison operators whose unboxed `Int` operands must be wrapped with `aFxWrap`.
pub fn xal_fx_cmp_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fx<") {
        true
    } else if __xar_case_k == sym("fx>") {
        true
    } else if __xar_case_k == sym("fx<=") {
        true
    } else if __xar_case_k == sym("fx>=") {
        true
    } else if __xar_case_k == sym("fx=") {
        true
    } else {
        None
    }
}

/// Maps unbounded arithmetic and comparison operators to Lean infix operator tokens.
pub fn xal_int_op_str(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("+") {
        "+"
    } else if __xar_case_k == sym("-") {
        "-"
    } else if __xar_case_k == sym("*") {
        "*"
    } else if __xar_case_k == sym("<") {
        "<"
    } else if __xar_case_k == sym("fx<") {
        "<"
    } else if __xar_case_k == sym(">") {
        ">"
    } else if __xar_case_k == sym("fx>") {
        ">"
    } else if __xar_case_k == sym("<=") {
        "<="
    } else if __xar_case_k == sym("fx<=") {
        "<="
    } else if __xar_case_k == sym(">=") {
        ">="
    } else if __xar_case_k == sym("fx>=") {
        ">="
    } else if __xar_case_k == sym("=") {
        "="
    } else if __xar_case_k == sym("fx=") {
        "="
    } else {
        "+"
    }
}

/// Translates a list of pure-Int argument expressions into unboxed Lean `Int` terms.
pub fn xal_emit_int_args(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_emit_int_args(tail(xs), cons(xal_emit_int_expr(head(xs)), acc))
    }
}

/// Left-folds an infix Lean operator string across emitted `Int` operand strings.
pub fn xal_fold_infix(op: Val, items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xal_fold_infix(op, tail(items), concat("(", acc, " ", op, " ", head(items), ")"))
    }
}

/// Emits sequential `let*` bindings inside unboxed `Int` companion functions.
pub fn xal_emit_int_let_star(binds: Val, body: Val) -> Val {
    if binds.is_none() {
        xal_emit_int_expr(body)
    } else {
        let b = head(binds);
        concat("(let ", xal_lean_var(xal_let_lhs_sym(head(b))), " := ", xal_emit_int_expr(head(tail(b))), "; ", xal_emit_int_let_star(tail(binds), body), ")")
    }
}

/// Emits all initializer expressions of a parallel `let` inside an unboxed `Int` companion.
pub fn xal_int_let_val_exprs(binds: Val, acc: Val) -> Val {
    if binds.is_none() {
        reverse(acc)
    } else {
        xal_int_let_val_exprs(tail(binds), cons(xal_emit_int_expr(head(tail(head(binds)))), acc))
    }
}

/// Emits parallel `let`/`par-let` as an immediately applied lambda in unboxed `Int` companions.
pub fn xal_emit_int_let(binds: Val, body: Val) -> Val {
    if binds.is_none() {
        xal_emit_int_expr(body)
    } else if tail(binds).is_none() {
        xal_emit_int_let_star(binds, body)
    } else {
        let pnames = xal_let_param_names(binds, None);
        let vexprs = xal_int_let_val_exprs(binds, None);
        let bstr = xal_emit_int_expr(body);
        concat("((fun ", xal_join(pnames, " "), " => ", bstr, ") ", xal_join(vexprs, " "), ")")
    }
}

/// Translates a verified pure-Int expression directly into unboxed Lean `Int` arithmetic.
pub fn xal_emit_int_expr(expr: Val) -> Val {
    if numberp(expr) {
        xal_lean_int(expr)
    } else if symbolp(expr) {
        xal_lean_var(expr)
    } else if pairp(expr) {
        let hd = head(expr);
        let args = tail(expr);
        if al_eq(hd, sym("if")) {
            let c = nth(0, args);
            let cop = xal_int_op_str(head(c));
            let cl0 = xal_emit_int_expr(nth(1, c));
            let cr0 = xal_emit_int_expr(nth(2, c));
            let is_fx = xal_fx_cmp_op_p(head(c));
            let cl = (if al_truthy(is_fx) { concat("(aFxWrap ", cl0, ")") } else { cl0 });
            let cr = (if al_truthy(is_fx) { concat("(aFxWrap ", cr0, ")") } else { cr0 });
            concat("(if ", cl, " ", cop, " ", cr, " then ", xal_emit_int_expr(nth(1, args)), " else ", xal_emit_int_expr(nth(2, args)), ")")
        } else if (al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) {
            xal_emit_int_let(head(args), head(tail(args)))
        } else if al_eq(hd, sym("let*")) {
            xal_emit_int_let_star(head(args), head(tail(args)))
        } else if (al_eq(hd, sym("-")) && (xal_proper_list_len(args) == 1)) {
            concat("(0 - ", xal_emit_int_expr(head(args)), ")")
        } else if (al_eq(hd, sym("fx-")) && (xal_proper_list_len(args) == 1)) {
            concat("(aFxSubInt 0 ", xal_emit_int_expr(head(args)), ")")
        } else if al_eq(hd, sym("/")) {
            let es = xal_emit_int_args(args, None);
            concat("(Int.fdiv ", nth(0, es), " ", nth(1, es), ")")
        } else if al_eq(hd, sym("mod")) {
            let es = xal_emit_int_args(args, None);
            concat("(Int.fmod ", nth(0, es), " ", nth(1, es), ")")
        } else if (!xal_fx_bin_int_fn(hd).is_none()) {
            let es = xal_emit_int_args(args, None);
            let fxop = xal_fx_bin_int_fn(hd);
            if tail(es).is_none() {
                concat("(aFxWrap ", head(es), ")")
            } else {
                xal_fold_left(fxop, tail(es), head(es))
            }
        } else {
            let es = xal_emit_int_args(args, None);
            if tail(es).is_none() {
                head(es)
            } else {
                xal_fold_infix(xal_int_op_str(hd), tail(es), head(es))
            }
        }
    } else {
        "0"
    }
}

/// Formats a parameter list as Lean typed binders `(__xal_var_x : Ty)` separated by spaces.
pub fn xal_fmt_params_loop(params: Val, ty: Val, acc: Val) -> Val {
    if params.is_none() {
        xal_join(reverse(acc), " ")
    } else {
        xal_fmt_params_loop(tail(params), ty, cons(concat("(", xal_lean_var(head(params)), " : ", ty, ")"), acc))
    }
}

/// Converts hyphen/underscore/slash-separated symbol bytes into a PascalCase Lean type identifier.
pub fn xal_lean_pascal_loop(s: Val, i: Val, n: Val, cap: Val, acc: Val) -> Val {
    if (i >= n) {
        let res = bytes_concat(reverse(acc));
        if (res.len() == 0) {
            "StructVal"
        } else {
            res
        }
    } else {
        let c = al_at(s, i);
        if ((c == 45) || (c == 95) || (c == 46) || (c == 47)) {
            xal_lean_pascal_loop(s, al_wrap((i + 1)), n, true, acc)
        } else if (al_truthy(cap) && (c >= 97) && (c <= 122)) {
            xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(al_wrap((c - 32))), acc))
        } else if al_truthy(xal_is_ident_char(c)) {
            xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(string_ref(s, i), acc))
        } else {
            xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(xal_san_char(c), acc))
        }
    }
}

/// Builds a PascalCase Lean identifier for structs/ADTs, prefixing `S` if it would start with a digit.
pub fn xal_lean_pascal_ident(sym_2: Val) -> Val {
    let raw = (if symbolp(sym_2) { sym_2.to_string() } else { sym_2 });
    let p = xal_lean_pascal_loop(raw, 0, raw.len(), true, None);
    let c0 = al_at(p, 0);
    if ((c0 >= 48) && (c0 <= 57)) {
        concat("S", p)
    } else {
        p
    }
}

/// Maps an Alien struct or data type name to a PascalCase Lean type name, avoiding Lean builtin type collisions.
pub fn xal_lean_type_ident(sym_2: Val) -> Val {
    let p = xal_lean_pascal_ident(sym_2);
    if ((p == "Type") ||
        (p == "Prop") ||
        (p == "Sort") ||
        (p == "Int") ||
        (p == "Bool") ||
        (p == "String") ||
        (p == "Float") ||
        (p == "Nat") ||
        (p == "List") ||
        (p == "Option") ||
        (p == "AVal") ||
        (p == "Unit") ||
        (p == "Char")) {
        concat(p, "Val")
    } else {
        p
    }
}

/// Sanitizes an ADT variant constructor name into a valid Lean inductive constructor identifier.
pub fn xal_lean_variant_ident(sym_2: Val) -> Val {
    xal_lean_ident(sym_2)
}

/// Maps scalar Alien type symbols (`i64`/`int`/`fixnum`, `f64`/`float`, `bool`, `str`/`string`) to internal kind tags.
pub fn xal_scalar_kind(ty: Val) -> Val {
    if (!symbolp(ty)) {
        None
    } else {
        let s = string_downcase(ty.to_string());
        if ((s == "i64") || (s == "int") || (s == "fixnum")) {
            sym("int")
        } else if ((s == "f64") || (s == "float")) {
            sym("float")
        } else if (s == "bool") {
            sym("bool")
        } else if ((s == "str") || (s == "string")) {
            sym("str")
        } else {
            None
        }
    }
}

/// Tests whether an internal type-kind descriptor represents a homogeneous typed `(list T)`.
pub fn xal_list_kind_p(k: Val) -> Val {
    (if pairp(k) { xaln_tag_p(k, sym("list")) } else { None })
}

/// Extracts instantiated type-argument kinds from a parameterized `(data ...)` or `(struct ...)` kind.
pub fn xal_kind_targs(k: Val) -> Val {
    if (pairp(k) &&
        (al_truthy(xaln_tag_p(k, sym("data"))) || al_truthy(xaln_tag_p(k, sym("struct")))) &&
        pairp(tail(k)) &&
        pairp(tail(tail(k)))) {
        nth(2, k)
    } else {
        None
    }
}

/// Resolves a list of Alien type arguments into internal type-kind descriptors, failing on any unsupported arg.
pub fn xal_type_kind_list(tys: Val, tp_env: Val, smap: Val, dmap: Val, allow_aval: Val, acc: Val) -> Val {
    if tys.is_none() {
        cons(true, reverse(acc))
    } else {
        let k = xal_type_kind_in(head(tys), tp_env, smap, dmap, allow_aval);
        if k.is_none() {
            cons(None, None)
        } else {
            xal_type_kind_list(tail(tys), tp_env, smap, dmap, allow_aval, cons(k, acc))
        }
    }
}

/// Resolves an Alien type expression under generic type-parameter bindings into an internal kind descriptor.
pub fn xal_type_kind_in(ty: Val, tp_env: Val, smap: Val, dmap: Val, allow_aval: Val) -> Val {
    if ty.is_none() {
        if al_truthy(allow_aval) {
            sym("aval")
        } else {
            None
        }
    } else if symbolp(ty) {
        if ((!tp_env.is_none()) && tp_env.contains_key(ty)) {
            tp_env.get(ty)
        } else {
            let sk = xal_scalar_kind(ty);
            if (!sk.is_none()) {
                sk
            } else {
                let s = xal_unbang_type_str(ty);
                if (s == "i64-vec") {
                    sym("i64vec")
                } else if (s == "f64-vec") {
                    sym("f64vec")
                } else if (s == "f32-vec") {
                    sym("f32vec")
                } else if (s == "i32-vec") {
                    sym("i32vec")
                } else if (s == "u8-vec") {
                    sym("u8vec")
                } else if (s == "list") {
                    vec![sym("list"), sym("aval")]
                } else if ((!dmap.is_none()) && dmap.contains_key(ty) && (al_at(dmap.get(ty), 2)).is_none()) {
                    vec![sym("data"), ty, None]
                } else if ((!smap.is_none()) &&
                    smap.contains_key(ty) &&
                    al_truthy(al_at(smap.get(ty), 3)) &&
                    (al_at(smap.get(ty), 4)).is_none()) {
                    vec![sym("struct"), ty, None]
                } else {
                    if al_truthy(allow_aval) {
                        sym("aval")
                    } else {
                        None
                    }
                }
            }
        }
    } else if (pairp(ty) && al_truthy(xal_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let targs = tail(ty);
        let tlen = xal_proper_list_len(tail(ty));
        let hs = xal_unbang_type_str(head(ty));
        if ((string_downcase(hd.to_string()) == "list") && (tlen == 1)) {
            let ik = xal_type_kind_in(head(targs), tp_env, smap, dmap, true);
            vec![sym("list"), (if ik.is_none() { sym("aval") } else { ik })]
        } else if ((((hs == "vec") || (hs == "pvec")) && (tlen == 1)) ||
            (((hs == "map") || (hs == "pair")) && (tlen == 2))) {
            if al_truthy(allow_aval) {
                sym("aval")
            } else {
                None
            }
        } else if ((!dmap.is_none()) && dmap.contains_key(hd)) {
            let tps = al_at(dmap.get(hd), 2);
            if ((!tps.is_none()) && (tlen == xal_proper_list_len(tps))) {
                xal_let_ok_nil((ksr(xal_type_kind_list(targs, tp_env, smap, dmap, allow_aval, None)))(), vec![sym("data"), hd, ksr])
            } else {
                None
            }
        } else if ((!smap.is_none()) && smap.contains_key(hd) && al_truthy(al_at(smap.get(hd), 3))) {
            let tps = al_at(smap.get(hd), 4);
            if ((!tps.is_none()) && (tlen == xal_proper_list_len(tps))) {
                xal_let_ok_nil((ksr(xal_type_kind_list(targs, tp_env, smap, dmap, allow_aval, None)))(), vec![sym("struct"), hd, ksr])
            } else {
                None
            }
        } else {
            if al_truthy(allow_aval) {
                sym("aval")
            } else {
                None
            }
        }
    } else {
        if al_truthy(allow_aval) {
            sym("aval")
        } else {
            None
        }
    }
}

/// Resolves a monomorphic Alien type expression into an internal kind descriptor (failing on unmodeled types).
pub fn xal_type_kind(ty: Val, smap: Val, dmap: Val) -> Val {
    xal_type_kind_in(ty, None, smap, dmap, None)
}

/// Resolves a struct or ADT field type into an internal kind, defaulting untyped or opaque fields to `'aval`.
pub fn xal_field_type_kind_in(ty: Val, tp_env: Val, smap: Val, dmap: Val) -> Val {
    if ty.is_none() {
        sym("aval")
    } else {
        let k = xal_type_kind_in(ty, tp_env, smap, dmap, true);
        if k.is_none() {
            sym("aval")
        } else {
            k
        }
    }
}

/// Resolves a monomorphic struct/variant field type into an internal kind with `'aval` fallback.
pub fn xal_field_type_kind(ty: Val, smap: Val, dmap: Val) -> Val {
    xal_field_type_kind_in(ty, None, smap, dmap)
}

/// Renders a list of type-argument kinds as parenthesized Lean type argument strings.
pub fn xal_kind_lean_args(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xal_kind_lean_args(tail(ks), cons(xal_kind_lean_type_inner(head(ks), None), acc))
    }
}

/// Renders an internal type-kind descriptor to Lean 4 type syntax, parenthesizing compound types in arg position.
pub fn xal_kind_lean_type_inner(k: Val, top_p: Val) -> Val {
    if (pairp(k) && al_truthy(xaln_tag_p(k, sym("utd")))) {
        xal_kind_lean_type_inner(tail(k), top_p)
    } else if al_eq(k, sym("int")) {
        "Int"
    } else if al_eq(k, sym("float")) {
        "Float"
    } else if (al_eq(k, sym("bool")) || al_eq(k, sym("tbool"))) {
        "Bool"
    } else if al_eq(k, sym("str")) {
        "String"
    } else if al_eq(k, sym("aval")) {
        "AVal"
    } else if (al_eq(k, sym("i64vec")) || al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec"))) {
        if al_truthy(top_p) {
            "List Int"
        } else {
            "(List Int)"
        }
    } else if (al_eq(k, sym("f32vec")) || al_eq(k, sym("f64vec"))) {
        if al_truthy(top_p) {
            "List Float"
        } else {
            "(List Float)"
        }
    } else if al_truthy(xal_list_kind_p(k)) {
        let inner = concat("List ", xal_kind_lean_type_inner(head(tail(k)), None));
        if al_truthy(top_p) {
            inner
        } else {
            concat("(", inner, ")")
        }
    } else if (pairp(k) && (al_truthy(xaln_tag_p(k, sym("data"))) || al_truthy(xaln_tag_p(k, sym("struct"))))) {
        let base = xal_lean_type_ident(head(tail(k)));
        let targs = xal_kind_targs(k);
        if targs.is_none() {
            base
        } else {
            let inner = concat(base, " ", xal_join(xal_kind_lean_args(targs, None), " "));
            if al_truthy(top_p) {
                inner
            } else {
                concat("(", inner, ")")
            }
        }
    } else {
        "AVal"
    }
}

/// Renders a top-level internal type-kind descriptor as a Lean 4 type string.
pub fn xal_kind_lean_type(k: Val) -> Val {
    xal_kind_lean_type_inner(k, true)
}

/// Translates a list of Alien type expressions into non-top-level Lean type argument strings.
pub fn xal_type_to_lean_args(tys: Val, tpset: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xal_type_to_lean_args(tail(tys), tpset, smap, dmap, cons(xal_type_to_lean_inner(head(tys), tpset, smap, dmap, None), acc))
    }
}

/// Translates an Alien type expression (with generic type variables in scope) into Lean 4 type syntax.
pub fn xal_type_to_lean_inner(ty: Val, tpset: Val, smap: Val, dmap: Val, top_p: Val) -> Val {
    if ty.is_none() {
        "AVal"
    } else if symbolp(ty) {
        if ((!tpset.is_none()) && (!(member(ty, tpset)).is_none())) {
            xal_lean_ident(ty)
        } else {
            let s = xal_unbang_type_str(ty);
            if ((s == "i64") || (s == "int") || (s == "fixnum")) {
                "Int"
            } else if (s == "bool") {
                "Bool"
            } else if ((s == "str") || (s == "string")) {
                "String"
            } else if ((s == "f64") || (s == "float")) {
                "Float"
            } else if ((s == "i64-vec") || (s == "i32-vec") || (s == "u8-vec")) {
                if al_truthy(top_p) {
                    "List Int"
                } else {
                    "(List Int)"
                }
            } else if ((s == "f32-vec") || (s == "f64-vec")) {
                if al_truthy(top_p) {
                    "List Float"
                } else {
                    "(List Float)"
                }
            } else if (s == "list") {
                if al_truthy(top_p) {
                    "List AVal"
                } else {
                    "(List AVal)"
                }
            } else if ((!smap.is_none()) && smap.contains_key(ty) && (al_at(smap.get(ty), 4)).is_none()) {
                xal_lean_type_ident(ty)
            } else if ((!dmap.is_none()) && dmap.contains_key(ty) && (al_at(dmap.get(ty), 2)).is_none()) {
                xal_lean_type_ident(ty)
            } else {
                "AVal"
            }
        }
    } else if (pairp(ty) && al_truthy(xal_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let targs = tail(ty);
        let tlen = xal_proper_list_len(tail(ty));
        let hs = xal_unbang_type_str(head(ty));
        if ((string_downcase(hd.to_string()) == "list") && (tlen == 1)) {
            let inner = concat("List ", xal_type_to_lean_inner(head(targs), tpset, smap, dmap, None));
            if al_truthy(top_p) {
                inner
            } else {
                concat("(", inner, ")")
            }
        } else if ((((hs == "vec") || (hs == "pvec")) && (tlen == 1)) ||
            (((hs == "map") || (hs == "pair")) && (tlen == 2))) {
            "AVal"
        } else if (((!dmap.is_none()) &&
                dmap.contains_key(hd) &&
                (tlen == xal_proper_list_len(al_at(dmap.get(hd), 2)))) ||
            ((!smap.is_none()) &&
                smap.contains_key(hd) &&
                al_truthy(al_at(smap.get(hd), 3)) &&
                (tlen == xal_proper_list_len(al_at(smap.get(hd), 4))))) {
            let base = xal_lean_type_ident(hd);
            let astrs = xal_type_to_lean_args(targs, tpset, smap, dmap, None);
            let inner = concat(base, " ", xal_join(astrs, " "));
            if al_truthy(top_p) {
                inner
            } else {
                concat("(", inner, ")")
            }
        } else {
            "AVal"
        }
    } else {
        "AVal"
    }
}

/// Translates a monomorphic Alien type expression into a parenthesized Lean 4 argument-position type.
pub fn xal_type_to_lean(ty: Val, smap: Val, dmap: Val) -> Val {
    xal_type_to_lean_inner(ty, None, smap, dmap, None)
}

/// Translates a monomorphic Alien type expression into an unparenthesized top-level Lean 4 type.
pub fn xal_type_to_lean_top(ty: Val, smap: Val, dmap: Val) -> Val {
    xal_type_to_lean_inner(ty, None, smap, dmap, true)
}

/// Check Lean `DecidableEq` eligibility, threading the memo through recursive declarations.
pub fn xal_type_decidable_eq_memo(ty: Val, tpset: Val, smap: Val, dmap: Val, depth: Val, memo: Val) -> Val {
    if (depth <= 0) {
        (true, memo)
    } else if ty.is_none() {
        (true, memo)
    } else if symbolp(ty) {
        if ((!tpset.is_none()) && (!(member(ty, tpset)).is_none())) {
            (true, memo)
        } else {
            let s = xal_unbang_type_str(ty);
            if ((s == "f64") || (s == "float") || (s == "f32-vec") || (s == "f64-vec")) {
                (None, memo)
            } else if ((!smap.is_none()) &&
                smap.contains_key(ty) &&
                al_truthy(al_at(smap.get(ty), 3)) &&
                (al_at(smap.get(ty), 4)).is_none()) {
                xal_decl_decidable_eq_memo(sym("struct"), smap.get(ty), smap, dmap, al_wrap((depth - 1)), memo)
            } else if ((!dmap.is_none()) && dmap.contains_key(ty) && (al_at(dmap.get(ty), 2)).is_none()) {
                xal_decl_decidable_eq_memo(sym("data"), dmap.get(ty), smap, dmap, al_wrap((depth - 1)), memo)
            } else {
                (true, memo)
            }
        }
    } else if (pairp(ty) && al_truthy(xal_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let targs = tail(ty);
        let tlen = xal_proper_list_len(tail(ty));
        let hs = xal_unbang_type_str(head(ty));
        if ((string_downcase(hd.to_string()) == "list") && (tlen == 1)) {
            xal_type_decidable_eq_memo(head(targs), tpset, smap, dmap, al_wrap((depth - 1)), memo)
        } else if ((((hs == "vec") || (hs == "pvec")) && (tlen == 1)) ||
            (((hs == "map") || (hs == "pair")) && (tlen == 2))) {
            (true, memo)
        } else if ((!smap.is_none()) &&
            smap.contains_key(hd) &&
            al_truthy(al_at(smap.get(hd), 3)) &&
            (tlen == xal_proper_list_len(al_at(smap.get(hd), 4)))) {
            let (ok, next) = xal_decl_decidable_eq_memo(sym("struct"), smap.get(hd), smap, dmap, al_wrap((depth - 1)), memo);
            if al_truthy(ok) {
                xal_all_decidable_eq_memo(targs, tpset, smap, dmap, al_wrap((depth - 1)), next)
            } else {
                (None, next)
            }
        } else if ((!dmap.is_none()) &&
            dmap.contains_key(hd) &&
            (tlen == xal_proper_list_len(al_at(dmap.get(hd), 2)))) {
            let (ok, next) = xal_decl_decidable_eq_memo(sym("data"), dmap.get(hd), smap, dmap, al_wrap((depth - 1)), memo);
            if al_truthy(ok) {
                xal_all_decidable_eq_memo(targs, tpset, smap, dmap, al_wrap((depth - 1)), next)
            } else {
                (None, next)
            }
        } else {
            (true, memo)
        }
    } else {
        (true, memo)
    }
}

/// Cache completed declaration checks only. Remaining depth preserves the original cycle cutoff.
/// Fields use the declaration's own type parameters; caller type arguments are checked separately.
pub fn xal_decl_decidable_eq_memo(tag: Val, rec: Val, smap: Val, dmap: Val, depth: Val, memo: Val) -> Val {
    let key = vec![tag, al_at(rec, 0), depth];
    let hit = memo.get(key);
    if hit.is_none() {
        let (ok, next) = if al_eq(tag, sym("struct")) {
    xal_all_decidable_eq_memo(al_at(rec, 2), al_at(rec, 4), smap, dmap, depth, memo)
} else {
    xal_data_decidable_eq_memo(al_at(rec, 1), al_at(rec, 2), smap, dmap, depth, memo)
};
        (ok, map_put(next, key, (if al_truthy(ok) { sym("yes") } else { sym("no") })))
    } else {
        (al_eq(hit, sym("yes")), memo)
    }
}

/// Check every field in order, keeping memo entries from earlier siblings.
pub fn xal_all_decidable_eq_memo(ftypes: Val, tpset: Val, smap: Val, dmap: Val, depth: Val, memo: Val) -> Val {
    if ftypes.is_none() {
        (true, memo)
    } else {
        let (ok, next) = xal_type_decidable_eq_memo(head(ftypes), tpset, smap, dmap, depth, memo);
        if al_truthy(ok) {
            xal_all_decidable_eq_memo(tail(ftypes), tpset, smap, dmap, depth, next)
        } else {
            (None, next)
        }
    }
}

/// Check equality eligibility for the fields of a struct using a fresh memo.
pub fn xal_all_decidable_eq_p_with(ftypes: Val, tpset: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    let (ok, _memo) = xal_all_decidable_eq_memo(ftypes, tpset, smap, dmap, depth, HashMap::new());
    ok
}

/// Checks whether all instantiated type-argument kinds support faithful structural `DecidableEq` (excluding bool/float).
pub fn xal_kind_list_decidable_eq_p(ks: Val, smap: Val, dmap: Val) -> Val {
    if ks.is_none() {
        true
    } else if (al_eq(head(ks), sym("bool")) || al_eq(head(ks), sym("tbool"))) {
        None
    } else if al_truthy(xal_kind_decidable_eq_p(head(ks), smap, dmap)) {
        xal_kind_list_decidable_eq_p(tail(ks), smap, dmap)
    } else {
        None
    }
}

/// Does a (struct/data) type expression mention `bool` anywhere (transitively)?  Stored bools may hold
/// any truthy value at runtime, so structural equality over them is not modelled by Lean Bool equality.
pub fn xal_tyexpr_has_bool_p(ty: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if (depth <= 0) {
        true
    } else if ty.is_none() {
        None
    } else if symbolp(ty) {
        let s = xal_unbang_type_str(ty);
        if (s == "bool") {
            true
        } else if ((!smap.is_none()) && smap.contains_key(ty) && al_truthy(al_at(smap.get(ty), 3))) {
            xal_tyexpr_list_has_bool_p(al_at(smap.get(ty), 2), smap, dmap, al_wrap((depth - 1)))
        } else if ((!dmap.is_none()) && dmap.contains_key(ty)) {
            xal_variants_have_bool_p(al_at(dmap.get(ty), 1), smap, dmap, al_wrap((depth - 1)))
        } else {
            None
        }
    } else if pairp(ty) {
        al_or(
            xal_tyexpr_has_bool_p(head(ty), smap, dmap, depth),
            || xal_tyexpr_has_bool_p(tail(ty), smap, dmap, depth)
        )
    } else {
        None
    }
}

/// Checks whether any type expression in a list transitively contains a `bool` field.
pub fn xal_tyexpr_list_has_bool_p(tys: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if tys.is_none() {
        None
    } else if al_truthy(xal_tyexpr_has_bool_p(head(tys), smap, dmap, depth)) {
        true
    } else {
        xal_tyexpr_list_has_bool_p(tail(tys), smap, dmap, depth)
    }
}

/// Checks whether any variant of a `data` declaration transitively stores a `bool` field.
pub fn xal_variants_have_bool_p(vs: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if vs.is_none() {
        None
    } else if al_truthy(xal_tyexpr_list_has_bool_p(al_at(head(vs), 2), smap, dmap, depth)) {
        true
    } else {
        xal_variants_have_bool_p(tail(vs), smap, dmap, depth)
    }
}

/// Determines whether an internal type kind has sound Lean structural equality matching runtime `equal`.
pub fn xal_kind_decidable_eq_p(k: Val, smap: Val, dmap: Val) -> Val {
    if (al_eq(k, sym("float")) ||
        al_eq(k, sym("f32vec")) ||
        al_eq(k, sym("f64vec")) ||
        al_eq(k, sym("tbool"))) {
        None
    } else if al_truthy(xal_list_kind_p(k)) {
        if (!(al_eq(head(tail(k)), sym("bool")))) {
            if (!(al_eq(head(tail(k)), sym("tbool")))) {
                xal_kind_decidable_eq_p(head(tail(k)), smap, dmap)
            } else {
                None
            }
        } else {
            None
        }
    } else if (pairp(k) && al_truthy(xaln_tag_p(k, sym("struct")))) {
        let sn = head(tail(k));
        let targs = xal_kind_targs(k);
        if ((!smap.is_none()) && smap.contains_key(sn)) {
            if (!(al_truthy(xal_tyexpr_list_has_bool_p(al_at(smap.get(sn), 2), smap, dmap, 16)))) {
                if al_truthy(xal_all_decidable_eq_p_with(al_at(smap.get(sn), 2), al_at(smap.get(sn), 4), smap, dmap, 16)) {
                    xal_kind_list_decidable_eq_p(targs, smap, dmap)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if (pairp(k) && al_truthy(xaln_tag_p(k, sym("data")))) {
        let tn = head(tail(k));
        let targs = xal_kind_targs(k);
        if ((!dmap.is_none()) && dmap.contains_key(tn)) {
            if (!(al_truthy(xal_variants_have_bool_p(al_at(dmap.get(tn), 1), smap, dmap, 16)))) {
                if al_truthy(xal_data_decidable_eq_p_with(al_at(dmap.get(tn), 1), al_at(dmap.get(tn), 2), smap, dmap, 16)) {
                    xal_kind_list_decidable_eq_p(targs, smap, dmap)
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
        true
    }
}

/// Formats parameter types into arrow-separated segments for Lean `/-- Alien type: ... -/` doc comments.
pub fn xal_fmt_doc_params_loop(params: XalSymList, ptypes: Vec<Val>, tpset: Val, smap: Val, dmap: Val, acc: XalStrList) -> XalStrList {
    if params.is_none() {
        reverse(acc)
    } else {
        let pn = xal_lean_ident(head(params));
        let pt = al_list_head_or(ptypes, None);
        let pt_str = xal_type_to_lean_inner(pt, tpset, smap, dmap, true);
        let seg = concat("(", pn, " : ", pt_str, ") -> ");
        xal_fmt_doc_params_loop(tail(params), (if pairp(ptypes) { tail(ptypes) } else { None }), tpset, smap, dmap, cons(seg, acc))
    }
}

/// Emits a Lean doc comment recording the original Alien type signature above typed `AVal` definitions.
pub fn xal_emit_defun_doc(d: Val, smap: Val, dmap: Val) -> Val {
    if (al_at(d, 5)).is_none() {
        ""
    } else {
        let params = al_at(d, 1);
        let ptypes = al_at(d, 3);
        let ret_ty = al_at(d, 4);
        let tpset = al_at(d, 12);
        let psegs = xal_fmt_doc_params_loop(params, ptypes, tpset, smap, dmap, None);
        let rstr = xal_type_to_lean_inner(ret_ty, tpset, smap, dmap, true);
        concat("/-- Alien type: ", bytes_concat(psegs), rstr, " -/\n")
    }
}

/// Typed / Untyped Defstruct & Inductive Data ADT Emission
/// Formats generic type parameters as Lean `(T : Type)` declaration binders.
pub fn xal_fmt_tparam_binders_loop(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_fmt_tparam_binders_loop(tail(tps), cons(concat(" (", xal_lean_ident(head(tps)), " : Type)"), acc))
    }
}

/// Formats generic type parameters as space-prefixed type arguments for inductive return signatures.
pub fn xal_fmt_tparam_app_loop(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_fmt_tparam_app_loop(tail(tps), cons(concat(" ", xal_lean_ident(head(tps))), acc))
    }
}

/// Emits Lean `structure` field declarations (`field : LeanType`) for a typed `defstruct`.
pub fn xal_struct_field_lines(fields: XalSymList, ftypes: Vec<Val>, tpset: Val, smap: Val, dmap: Val, acc: XalStrList) -> String {
    if fields.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let fn_ = xal_lean_ident(head(fields));
        let ft = al_list_head_or(ftypes, None);
        let lt = xal_type_to_lean_inner(ft, tpset, smap, dmap, true);
        let ln = concat("  ", fn_, " : ", lt, "\n");
        xal_struct_field_lines(tail(fields), (if pairp(ftypes) { tail(ftypes) } else { None }), tpset, smap, dmap, cons(ln, acc))
    }
}

/// Encodes struct field names as Lean parameter variables for the `AVal` vector constructor.
pub fn xal_struct_mk_elems(fields: XalSymList, acc: XalStrList) -> XalStrList {
    xal_rev_append(acc, xal_list_map((|f| {
        xal_lean_var(f)
    }), fields))
}

/// Emits `AVal` struct getter (`aVecRef`) and i64-range-guarded functional updater (`aVecSet`) definitions.
pub fn xal_struct_acc_fns(sn: Val, tag: Val, fields: Val, ftypes: Val, gfn: Val, idx: Val, acc: Val) -> Val {
    if fields.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let aname = xal_lean_ident(xal_struct_op_sym_get(sn, head(fields)));
        let uname = xal_lean_ident(xal_struct_op_sym_set(sn, head(fields)));
        let istr = idx.to_string();
        let i64f = (if pairp(ftypes) { xal_i64_type_p(head(ftypes)) } else { None });
        let adef = concat("@[simp] def ", aname, " (v : AVal) : AVal := aVecRef v (AVal.int ", istr, ")\n");
        let setv = concat("aVecSet v (AVal.int ", istr, ") nv");
        let udef = concat("@[simp] def ", uname, " (v : AVal) (nv : AVal) : AVal := ", (if al_truthy(i64f) { concat("aGuard (", gfn, " nv) (", setv, ")") } else { setv }), "\n");
        xal_struct_acc_fns(sn, tag, tail(fields), (if pairp(ftypes) { tail(ftypes) } else { None }), gfn, al_wrap((idx + 1)), cons(udef, cons(adef, acc)))
    }
}

/// Builds a list of `_` wildcard patterns matching the field arity of a struct type predicate.
pub fn xal_struct_wilds(n: i64, acc: XalStrList) -> XalStrList {
    if (n <= 0) {
        acc
    } else {
        xal_struct_wilds(al_wrap((n - 1)), cons("_", acc))
    }
}

/// Emits a Lean `structure` (when typed) plus `AVal` constructor, predicate, getters, and `-with-` updaters.
pub fn xal_emit_struct(srec: Val, smap: Val, dmap: Val) -> Val {
    let sn = al_at(srec, 0);
    let pname = xal_lean_type_ident(sn);
    let fields = al_at(srec, 1);
    let ftypes = al_at(srec, 2);
    let has_t = al_at(srec, 3);
    let tparams = al_at(srec, 4);
    let tp_bind = xal_fmt_tparam_binders_loop(tparams, None);
    let tag = concat("__struct_", sn.to_string());
    let nf = xal_proper_list_len(fields);
    let sdef = if al_truthy(has_t) {
        {
            let der = if al_truthy(xal_all_decidable_eq_p_with(ftypes, tparams, smap, dmap, 16)) {
                "deriving Repr, DecidableEq\n\n"
            } else {
                "deriving Repr\n\n"
            };
            concat("structure ", pname, tp_bind, " where\n", xal_struct_field_lines(fields, ftypes, tparams, smap, dmap, None), "  ", der)
        }
    } else {
        ""
    };
    let mk_lname = xal_lean_ident(xal_struct_op_sym_make(sn));
    let p_lname = xal_lean_ident(xal_struct_op_sym_pred(sn));
    let mk_pstr = xal_fmt_params_loop(fields, "AVal", None);
    let mk_elems = cons(concat("AVal.sym ", xal_lean_str(tag)), xal_struct_mk_elems(fields, None));
    let gfn = if (al_truthy(has_t) && pairp(ftypes) && al_truthy(xal_all_i64_types_p(ftypes))) {
        "aIn64"
    } else {
        "aIn61"
    };
    let fconds = xal_field_conds(ftypes, tail(mk_elems), gfn, None);
    let mk_val = concat("AVal.vec [", xal_join(mk_elems, ", "), "]");
    let mk_body = if fconds.is_none() {
        mk_val
    } else {
        concat("aGuard (", xal_join(fconds, " && "), ") (", mk_val, ")")
    };
    let mk_def = if (mk_pstr.len() == 0) {
        concat("@[simp] def ", mk_lname, " : AVal := ", mk_body, "\n")
    } else {
        concat("@[simp] def ", mk_lname, " ", mk_pstr, " : AVal := ", mk_body, "\n")
    };
    let pat_elems = cons(concat("AVal.sym ", xal_lean_str(tag)), xal_struct_wilds(nf, None));
    let p_def = concat("@[simp] def ", p_lname, " : AVal -> AVal\n", "  | AVal.vec [", xal_join(pat_elems, ", "), "] => aTrue\n", "  | _ => AVal.nil\n");
    let fdefs = xal_struct_acc_fns(sn, tag, fields, ftypes, gfn, 1, None);
    concat(sdef, mk_def, p_def, fdefs, "\n")
}

/// Formats an ADT variant's fields as Lean `(field : Type)` ctor params, renaming a binder that spells a type
/// parameter (it would capture it in the result type, e.g. `(Err (err err))`; fields are positional).
pub fn xal_data_ctor_params(fields: XalSymList, ftypes: Vec<Val>, tpset: Val, smap: Val, dmap: Val, acc: XalStrList) -> XalStrList {
    if fields.is_none() {
        reverse(acc)
    } else {
        let fn0 = xal_lean_ident(head(fields));
        let fn_ = (if al_truthy(xal_tparam_ident_clash_p(fn0, tpset)) { concat("__xal_f_", fn0) } else { fn0 });
        let ft = al_list_head_or(ftypes, None);
        let lt = xal_type_to_lean_inner(ft, tpset, smap, dmap, true);
        let seg = concat("(", fn_, " : ", lt, ")");
        xal_data_ctor_params(tail(fields), (if pairp(ftypes) { tail(ftypes) } else { None }), tpset, smap, dmap, cons(seg, acc))
    }
}

/// Does a Lean identifier coincide with the Lean name of one of a declaration's type parameters?
pub fn xal_tparam_ident_clash_p(ident: Val, tps: Val) -> Val {
    if (!pairp(tps)) {
        None
    } else if (ident == xal_lean_ident(head(tps))) {
        true
    } else {
        xal_tparam_ident_clash_p(ident, tail(tps))
    }
}

/// Emits all `| Ctor ... : TypeName` constructor lines of a Lean `inductive` ADT declaration.
pub fn xal_data_variant_lines(tret_str: Val, vs: Val, tpset: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    if vs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(vs);
        let vn = xal_lean_variant_ident(al_at(v, 0));
        let fields = al_at(v, 1);
        let ftypes = al_at(v, 2);
        let pstrs = xal_data_ctor_params(fields, ftypes, tpset, smap, dmap, None);
        let line = if pstrs.is_none() {
            concat("  | ", vn, " : ", tret_str, "\n")
        } else {
            concat("  | ", vn, " ", xal_join(pstrs, " "), " : ", tret_str, "\n")
        };
        xal_data_variant_lines(tret_str, tail(vs), tpset, smap, dmap, cons(line, acc))
    }
}

/// Check all variants, sharing completed type checks across their fields.
pub fn xal_data_decidable_eq_memo(vs: Val, tpset: Val, smap: Val, dmap: Val, depth: Val, memo: Val) -> Val {
    if vs.is_none() {
        (true, memo)
    } else {
        let (ok, next) = xal_all_decidable_eq_memo(al_at(head(vs), 2), tpset, smap, dmap, depth, memo);
        if al_truthy(ok) {
            xal_data_decidable_eq_memo(tail(vs), tpset, smap, dmap, depth, next)
        } else {
            (None, next)
        }
    }
}

/// Check equality eligibility for an inductive type using a fresh memo.
pub fn xal_data_decidable_eq_p_with(vs: Val, tpset: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    let (ok, _memo) = xal_data_decidable_eq_memo(vs, tpset, smap, dmap, depth, HashMap::new());
    ok
}

/// Emits a Lean `inductive` declaration (with `Repr` and optional `DecidableEq`) for an Alien `data` type.
pub fn xal_emit_data(darec: Val, smap: Val, dmap: Val) -> Val {
    let tn = al_at(darec, 0);
    let tname_str = xal_lean_type_ident(tn);
    let vs = al_at(darec, 1);
    let tparams = al_at(darec, 2);
    let tp_bind = xal_fmt_tparam_binders_loop(tparams, None);
    let tret_str = concat(tname_str, xal_fmt_tparam_app_loop(tparams, None));
    let der = if al_truthy(xal_data_decidable_eq_p_with(vs, tparams, smap, dmap, 16)) {
        "  deriving Repr, DecidableEq\n\n"
    } else {
        "  deriving Repr\n\n"
    };
    concat("inductive ", tname_str, tp_bind, " where\n", xal_data_variant_lines(tret_str, vs, tparams, smap, dmap, None), der)
}

/// Emits all topologically sorted struct and data declarations in dependency order.
pub fn xal_emit_type_decls_loop(tdecls: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    if tdecls.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let td = head(tdecls);
        let s = if al_truthy(xaln_tag_p(td, sym("data"))) {
            xal_emit_data(tail(td), smap, dmap)
        } else {
            xal_emit_struct(tail(td), smap, dmap)
        };
        xal_emit_type_decls_loop(tail(tdecls), smap, dmap, cons(s, acc))
    }
}

/// Non-zero divisor tracking inside vt (integer keys 0=nz-int, 1=nz-fx, disjoint from symbol keys)
/// Retrieves the map of symbols proven nonzero (either unbounded int or mod-2^61 fixnum) from the value-typing env.
pub fn xal_vt_get_nz_map(vt: HashMap<Val, Val>, is_fx: bool) -> HashMap<Val, Val> {
    al_map_get_or(vt, (if al_truthy(is_fx) { 1 } else { 0 }), HashMap::new())
}

/// Tests whether a variable symbol is statically known to be nonzero in the current branch.
pub fn xal_vt_is_nz_p(vt: HashMap<Val, Val>, sym_2: Val, is_fx: bool) -> bool {
    (symbolp(sym_2) && (xal_vt_get_nz_map(vt, is_fx)).contains_key(sym_2))
}

/// Records that a variable symbol is proven nonzero under the current branch condition.
pub fn xal_vt_mark_nz(vt: HashMap<Val, Val>, sym_2: Val, is_fx: bool) -> HashMap<Val, Val> {
    let k = (if al_truthy(is_fx) { 1 } else { 0 });
    map_put(vt, k, map_put(xal_vt_get_nz_map(vt, is_fx), sym_2, true))
}

/// Retrieves the map of variables proven to lie inside the 61-bit signed fixnum range from `vt`.
pub fn xal_vt_get_fix_map(vt: HashMap<Val, Val>) -> HashMap<Val, Val> {
    al_map_get_or(vt, 2, HashMap::new())
}

/// Tests whether a variable is statically known to be a valid 61-bit fixnum.
pub fn xal_vt_is_fix_p(vt: HashMap<Val, Val>, sym_2: Val) -> bool {
    (symbolp(sym_2) && xal_vt_get_fix_map(vt).contains_key(sym_2))
}

/// Records that a variable is proven to be within the 61-bit signed fixnum range.
pub fn xal_vt_mark_fix(vt: HashMap<Val, Val>, sym_2: Val) -> HashMap<Val, Val> {
    map_put(vt, 2, map_put(xal_vt_get_fix_map(vt), sym_2, true))
}

/// Vector bounds & integer interval tracking inside vt (integer keys:
/// 3=nonneg, 4=cap-ok(i64vec), 5=lt-vlen/lt-sym alist, 6=vlen-min map,
/// 7=vlen-alias alist, 9=int-bounds map, 10=le-vlen/le-sym alist,
/// 11=vlen-exact map, 12=eq-vlen-pairs alist, 13=vlen-sym map)
/// Maximum safe element count (2^25) accepted for `i64-vec-make` without risking runtime allocation traps.
pub fn xal_i64vec_max_len() -> Val {
    33554432
}

/// Maximum safe element count accepted for `i32-vec-make` in typed vector bounds tracking.
pub fn xal_i32vec_max_len() -> Val {
    134217724
}

/// Maximum safe element count accepted for `f32-vec-make` in typed vector bounds tracking.
pub fn xal_f32vec_max_len() -> Val {
    134217724
}

/// Maximum safe element count (2^28) accepted for `u8-vec-make` in typed vector bounds tracking.
pub fn xal_u8vec_max_len() -> Val {
    268435456
}

/// Lowest packed i64 lane, used to bound writes and reads in the extractor.
pub fn xal_i64_min_val() -> Val {
    -9223372036854775808
}

/// Highest packed i64 lane, used to bound writes and reads in the extractor.
pub fn xal_i64_max_val() -> Val {
    9223372036854775807
}

/// Minimum signed 32-bit integer value (-2^31) used by i32 interval and wrapping checks.
pub fn xal_i32_min_val() -> Val {
    (0 - 2147483648)
}

/// Maximum signed 32-bit integer value (2^31 - 1) used by i32 interval and wrapping checks.
pub fn xal_i32_max_val() -> Val {
    2147483647
}

/// Fetches a keyed sub-map from the `vt` refinement environment, defaulting to an empty map.
pub fn xal_vt_get_map_k(vt: HashMap<Val, Val>, k: i64) -> HashMap<Val, Val> {
    al_map_get_or(vt, k, HashMap::new())
}

/// Fetches a keyed association list (e.g. `<`/`<=` length relations) from the `vt` refinement environment.
pub fn xal_vt_get_list_k(vt: Val, k: Val) -> Val {
    vt.get(k)
}

/// Tests whether a variable is statically known to be non-negative in `vt`.
pub fn xal_vt_is_nonneg_p(vt: Val, sym_2: Val) -> Val {
    (symbolp(sym_2) && (xal_vt_get_map_k(vt, 3)).contains_key(sym_2))
}

/// Records a non-negativity fact for a variable in `vt`.
pub fn xal_vt_mark_nonneg(vt: Val, sym_2: Val) -> Val {
    map_put(vt, 3, map_put(xal_vt_get_map_k(vt, 3), sym_2, true))
}

/// Tests whether a variable is known to be within the safe `i64-vec` capacity cap.
pub fn xal_vt_is_cap_ok_p(vt: Val, sym_2: Val) -> Val {
    (symbolp(sym_2) && (xal_vt_get_map_k(vt, 4)).contains_key(sym_2))
}

/// Marks a variable as bounded below the `i64-vec` allocation limit.
pub fn xal_vt_mark_cap_ok(vt: Val, sym_2: Val) -> Val {
    map_put(vt, 4, map_put(xal_vt_get_map_k(vt, 4), sym_2, true))
}

/// Checks whether an `(a . b)` symbol pair appears in a relational fact list.
pub fn xal_alist_has_pair_p(xs: Val, a: Val, b: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let p = head(xs);
        if (al_truthy(xaln_tag_p(p, a)) && al_eq(tail(p), b)) {
            true
        } else {
            xal_alist_has_pair_p(tail(xs), a, b)
        }
    }
}

/// Drops every relational pair mentioning a shadowed symbol from a `vt` association list.
pub fn xal_alist_drop_sym(xs: Val, sym_2: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let p = head(xs);
        if (al_truthy(xaln_tag_p(p, sym_2)) || al_eq(tail(p), sym_2)) {
            xal_alist_drop_sym(tail(xs), sym_2, acc)
        } else {
            xal_alist_drop_sym(tail(xs), sym_2, cons(p, acc))
        }
    }
}

/// Looks up the target symbol associated with a key in a `vt` association list (e.g. vector length aliases).
pub fn xal_alist_get_sym(xs: Val, sym_2: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xaln_tag_p(head(xs), sym_2)) {
        tail(head(xs))
    } else {
        xal_alist_get_sym(tail(xs), sym_2)
    }
}

/// Records the strict inequality `isym < len(vsym)` (or `isym < sym`) in `vt` for vector bounds proofs.
pub fn xal_vt_mark_lt_vlen(vt: Val, isym: Val, vsym: Val) -> Val {
    let xs = xal_vt_get_list_k(vt, 5);
    if al_truthy(xal_alist_has_pair_p(xs, isym, vsym)) {
        vt
    } else {
        map_put(vt, 5, cons(cons(isym, vsym), xs))
    }
}

/// Queries whether `isym` is statically known to be strictly less than `vsym`'s length.
pub fn xal_vt_is_lt_vlen_p(vt: Val, isym: Val, vsym: Val) -> Val {
    if symbolp(isym) {
        (if symbolp(vsym) { xal_alist_has_pair_p(xal_vt_get_list_k(vt, 5), isym, vsym) } else { None })
    } else {
        None
    }
}

/// Records the non-strict inequality `isym <= len(vsym)` (or `isym <= sym`) in `vt`.
pub fn xal_vt_mark_le_vlen(vt: Val, isym: Val, vsym: Val) -> Val {
    let xs = xal_vt_get_list_k(vt, 10);
    if al_truthy(xal_alist_has_pair_p(xs, isym, vsym)) {
        vt
    } else {
        map_put(vt, 10, cons(cons(isym, vsym), xs))
    }
}

/// Queries whether `isym` is known to be `<=` (or `<`) `vsym`'s length.
pub fn xal_vt_is_le_vlen_p(vt: Val, isym: Val, vsym: Val) -> Val {
    if symbolp(isym) {
        if symbolp(vsym) {
            al_or(
                xal_alist_has_pair_p(xal_vt_get_list_k(vt, 10), isym, vsym),
                || xal_alist_has_pair_p(xal_vt_get_list_k(vt, 5), isym, vsym)
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Returns the statically known minimum length of a vector symbol, defaulting to 0.
pub fn xal_vt_get_vlen_min(vt: Val, vsym: Val) -> Val {
    if (!symbolp(vsym)) {
        0
    } else {
        let v = (xal_vt_get_map_k(vt, 6)).get(vsym);
        if v.is_none() {
            0
        } else {
            v
        }
    }
}

/// Tightens the known minimum length of a vector symbol monotonically in `vt`.
pub fn xal_vt_mark_vlen_min(vt: Val, vsym: Val, k: Val) -> Val {
    let m = xal_vt_get_map_k(vt, 6);
    let cur = m.get(vsym);
    let best = (if ((!cur.is_none()) && (cur >= k)) { cur } else { k });
    map_put(vt, 6, map_put(m, vsym, best))
}

/// Returns the statically known exact length of a vector symbol, or nil if unknown.
pub fn xal_vt_get_vlen_exact(vt: Val, vsym: Val) -> Val {
    if (!symbolp(vsym)) {
        None
    } else {
        (xal_vt_get_map_k(vt, 11)).get(vsym)
    }
}

/// Records an exact known length for a vector symbol and updates its minimum-length bound.
pub fn xal_vt_mark_vlen_exact(vt: Val, vsym: Val, k: Val) -> Val {
    let vt1 = xal_vt_mark_vlen_min(vt, vsym, k);
    map_put(vt1, 11, map_put(xal_vt_get_map_k(vt1, 11), vsym, k))
}

/// Records that a bound vector symbol shares the same length as an existing base vector symbol.
pub fn xal_vt_mark_vlen_alias(vt: Val, asym: Val, tsym: Val) -> Val {
    let xs = xal_vt_get_list_k(vt, 7);
    map_put(vt, 7, cons(cons(asym, tsym), xs))
}

/// Records that two vector symbols have equal length and propagates any known exact length between them.
pub fn xal_vt_mark_eq_vlen(vt: Val, a: Val, b: Val) -> Val {
    if ((!symbolp(a)) || (!symbolp(b)) || al_eq(a, b)) {
        vt
    } else {
        let xs = xal_vt_get_list_k(vt, 12);
        let vt1 = if (al_truthy(xal_alist_has_pair_p(xs, a, b)) || al_truthy(xal_alist_has_pair_p(xs, b, a))) {
            vt
        } else {
            map_put(vt, 12, cons(cons(a, b), xs))
        };
        let ea = xal_vt_get_vlen_exact(vt1, a);
        let eb = xal_vt_get_vlen_exact(vt1, b);
        if (!ea.is_none()) {
            xal_vt_mark_vlen_exact(vt1, b, ea)
        } else if (!eb.is_none()) {
            xal_vt_mark_vlen_exact(vt1, a, eb)
        } else {
            vt1
        }
    }
}

/// Returns the integer variable symbol known to equal a vector's length, if any.
pub fn xal_vt_get_vlen_sym(vt: Val, vsym: Val) -> Val {
    if (!symbolp(vsym)) {
        None
    } else {
        (xal_vt_get_map_k(vt, 13)).get(vsym)
    }
}

/// Links a vector with every other vector bound to the same symbolic length variable via `eq-vlen`.
pub fn xal_vt_link_vlen_sym_loop(keys: Val, m: Val, vsym: Val, lsym: Val, vt: Val) -> Val {
    if keys.is_none() {
        vt
    } else {
        let k = head(keys);
        let vt1 = if ((!(al_eq(k, vsym))) && al_eq(m.get(k), lsym)) {
            xal_vt_mark_eq_vlen(vt, vsym, k)
        } else {
            vt
        };
        xal_vt_link_vlen_sym_loop(tail(keys), m, vsym, lsym, vt1)
    }
}

/// Associates a vector with its symbolic length variable and equates it with peer vectors sharing that variable.
pub fn xal_vt_mark_vlen_sym(vt: Val, vsym: Val, lsym: Val) -> Val {
    if ((!symbolp(vsym)) || (!symbolp(lsym))) {
        vt
    } else {
        let m = xal_vt_get_map_k(vt, 13);
        let m1 = map_put(m, vsym, lsym);
        let vt1 = map_put(vt, 13, m1);
        xal_vt_link_vlen_sym_loop(map_keys(m1), m1, vsym, lsym, vt1)
    }
}

/// Returns the `(lo . hi)` integer interval for a symbol, incorporating nonneg and capacity flags.
pub fn xal_vt_get_ibound(vt: Val, sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        cons(None, None)
    } else {
        let b = (xal_vt_get_map_k(vt, 9)).get(sym_2);
        let lo0 = (if b.is_none() { None } else { head(b) });
        let hi0 = (if b.is_none() { None } else { tail(b) });
        let lo1 = (if (lo0.is_none() && al_truthy(xal_vt_is_nonneg_p(vt, sym_2))) { 0 } else { lo0 });
        let hi1 = if (hi0.is_none() && al_truthy(xal_vt_is_cap_ok_p(vt, sym_2))) {
            xal_i64vec_max_len()
        } else {
            hi0
        };
        cons(lo1, hi1)
    }
}

/// Intersects a symbol's integer interval with `[nlo, nhi]` and updates derived nonneg and capacity flags.
pub fn xal_vt_refine_ibound(vt: Val, sym_2: Val, nlo: Val, nhi: Val) -> Val {
    if (!symbolp(sym_2)) {
        vt
    } else {
        let cur = xal_vt_get_ibound(vt, sym_2);
        let clo = head(cur);
        let chi = tail(cur);
        let lo = (if nlo.is_none() { clo } else { (if clo.is_none() { nlo } else { (if (clo >= nlo) { clo } else { nlo }) }) });
        let hi = (if nhi.is_none() { chi } else { (if chi.is_none() { nhi } else { (if (chi <= nhi) { chi } else { nhi }) }) });
        let vt1 = map_put(vt, 9, map_put(xal_vt_get_map_k(vt, 9), sym_2, cons(lo, hi)));
        let vt2 = (if ((!lo.is_none()) && (lo >= 0)) { xal_vt_mark_nonneg(vt1, sym_2) } else { vt1 });
        if ((!hi.is_none()) && (hi <= xal_i64vec_max_len())) {
            xal_vt_mark_cap_ok(vt2, sym_2)
        } else {
            vt2
        }
    }
}

/// Removes any `vlen-sym` entry whose vector key or length-variable value is shadowed by a new binding.
pub fn xal_map_drop_vlen_sym_val(keys: Val, m: Val, sym_2: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let v = m.get(k);
        if (al_eq(k, sym_2) || al_eq(v, sym_2)) {
            xal_map_drop_vlen_sym_val(tail(keys), m, sym_2, acc)
        } else {
            xal_map_drop_vlen_sym_val(tail(keys), m, sym_2, map_put(acc, k, v))
        }
    }
}

/// Invalidates all refinement facts (nonzero, fixnum, bounds, length aliases) mentioning a newly shadowed variable.
pub fn xal_vt_clear_nz(vt: Val, sym_2: Val) -> Val {
    let m0 = xal_vt_get_nz_map(vt, None);
    let m1 = xal_vt_get_nz_map(vt, true);
    let m2 = xal_vt_get_fix_map(vt);
    let m3 = xal_vt_get_map_k(vt, 3);
    let m4 = xal_vt_get_map_k(vt, 4);
    let l5 = xal_vt_get_list_k(vt, 5);
    let m6 = xal_vt_get_map_k(vt, 6);
    let l7 = xal_vt_get_list_k(vt, 7);
    let m9 = xal_vt_get_map_k(vt, 9);
    let l10 = xal_vt_get_list_k(vt, 10);
    let m11 = xal_vt_get_map_k(vt, 11);
    let l12 = xal_vt_get_list_k(vt, 12);
    let m13 = xal_vt_get_map_k(vt, 13);
    let vt1 = (if m0.contains_key(sym_2) { map_put(vt, 0, map_del(m0, sym_2)) } else { vt });
    let vt2 = (if m1.contains_key(sym_2) { map_put(vt1, 1, map_del(m1, sym_2)) } else { vt1 });
    let vt3 = (if m2.contains_key(sym_2) { map_put(vt2, 2, map_del(m2, sym_2)) } else { vt2 });
    let vt4 = (if m3.contains_key(sym_2) { map_put(vt3, 3, map_del(m3, sym_2)) } else { vt3 });
    let vt5 = (if m4.contains_key(sym_2) { map_put(vt4, 4, map_del(m4, sym_2)) } else { vt4 });
    let vt6 = (if l5.is_none() { vt5 } else { map_put(vt5, 5, xal_alist_drop_sym(l5, sym_2, None)) });
    let vt7 = (if m6.contains_key(sym_2) { map_put(vt6, 6, map_del(m6, sym_2)) } else { vt6 });
    let vt8 = (if l7.is_none() { vt7 } else { map_put(vt7, 7, xal_alist_drop_sym(l7, sym_2, None)) });
    let vt9 = (if m9.contains_key(sym_2) { map_put(vt8, 9, map_del(m9, sym_2)) } else { vt8 });
    let vt10 = (if l10.is_none() { vt9 } else { map_put(vt9, 10, xal_alist_drop_sym(l10, sym_2, None)) });
    let vt11 = (if m11.contains_key(sym_2) { map_put(vt10, 11, map_del(m11, sym_2)) } else { vt10 });
    let vt12 = (if l12.is_none() { vt11 } else { map_put(vt11, 12, xal_alist_drop_sym(l12, sym_2, None)) });
    let vt13 = if map_keys(m13).is_none() {
        vt12
    } else {
        map_put(vt12, 13, xal_map_drop_vlen_sym_val(map_keys(m13), m13, sym_2, HashMap::new()))
    };
    if vt13.contains_key(sym_2) {
        map_del(vt13, sym_2)
    } else {
        vt13
    }
}

/// Clears refinement facts for a list of newly bound symbols to keep lexical shadowing sound.
pub fn xal_vt_clear_syms(vt: Val, syms: Val) -> Val {
    if syms.is_none() {
        vt
    } else {
        xal_vt_clear_syms(xal_vt_clear_nz(vt, head(syms)), tail(syms))
    }
}

/// Binds a variable to a type kind in `vt` after clearing stale refinement facts for that symbol.
pub fn xal_vt_put_var(vt: Val, sym_2: Val, kind: Val) -> Val {
    map_put(xal_vt_clear_nz(vt, sym_2), sym_2, kind)
}

/// Returns the maximum runtime element capacity associated with a typed vector length primitive.
pub fn xal_vec_len_op_max(hd: Val) -> Val {
    if al_eq(hd, sym("i64-vec-len")) {
        xal_i64vec_max_len()
    } else if (al_eq(hd, sym("i32-vec-len")) || al_eq(hd, sym("f32-vec-len"))) {
        xal_i32vec_max_len()
    } else if al_eq(hd, sym("u8-vec-len")) {
        xal_u8vec_max_len()
    } else {
        None
    }
}

/// Traces length-preserving vector updates (`*-vec-set`, `*-vec-add`, `f32-vec-scale`) back to their base vector symbol.
pub fn xal_vec_base_sym(vexpr: Val, vt: Val) -> Val {
    if symbolp(vexpr) {
        let al = xal_alist_get_sym(xal_vt_get_list_k(vt, 7), vexpr);
        if al.is_none() {
            vexpr
        } else {
            al
        }
    } else if (pairp(vexpr) && al_truthy(xal_proper_list_p(vexpr))) {
        let hd = head(vexpr);
        let alen = xal_proper_list_len(vexpr);
        if (((al_eq(hd, sym("i64-vec-set")) ||
                    al_eq(hd, sym("i32-vec-set")) ||
                    al_eq(hd, sym("u8-vec-set")) ||
                    al_eq(hd, sym("f32-vec-set"))) &&
                (alen == 4)) ||
            ((al_eq(hd, sym("i32-vec-add")) ||
                    al_eq(hd, sym("f32-vec-add")) ||
                    al_eq(hd, sym("f32-vec-scale"))) &&
                (alen == 3))) {
            xal_vec_base_sym(nth(1, vexpr), vt)
        } else {
            None
        }
    } else {
        None
    }
}

/// Alias delegating base-vector symbol resolution to `xal-vec-base-sym`.
pub fn xal_i64vec_base_sym(vexpr: Val, vt: Val) -> Val {
    xal_vec_base_sym(vexpr, vt)
}

/// Extracts the underlying vector symbol from a `(len v)` or `(*-vec-len v)` expression.
pub fn xal_vec_len_expr_sym(expr: Val, vt: Val) -> Val {
    if (pairp(expr) &&
        al_truthy(xal_proper_list_p(expr)) &&
        (xal_proper_list_len(expr) == 2) &&
        (al_truthy(xaln_tag_p(expr, sym("i64-vec-len"))) ||
            al_truthy(xaln_tag_p(expr, sym("i32-vec-len"))) ||
            al_truthy(xaln_tag_p(expr, sym("u8-vec-len"))) ||
            al_truthy(xaln_tag_p(expr, sym("f32-vec-len"))) ||
            al_truthy(xaln_tag_p(expr, sym("len"))))) {
        xal_vec_base_sym(nth(1, expr), vt)
    } else {
        None
    }
}

/// Alias delegating length-expression vector symbol extraction to `xal-vec-len-expr-sym`.
pub fn xal_i64vec_len_expr_sym(expr: Val, vt: Val) -> Val {
    xal_vec_len_expr_sym(expr, vt)
}

/// Extracts an integer constant value from a numeric literal or unary `(- n)` literal.
pub fn xal_const_int_val(e: Val) -> Val {
    if numberp(e) {
        e
    } else if (pairp(e) &&
        al_truthy(xaln_tag_p(e, sym("-"))) &&
        pairp(tail(e)) &&
        tail(tail(e)).is_none() &&
        numberp(head(tail(e)))) {
        (0 - head(tail(e)))
    } else {
        None
    }
}

/// Ensures a constant used in fixnum comparison refinement lies within the 61-bit signed fixnum range.
pub fn xal_safe_const_for_cmp(c: Val, is_fx: Val) -> Val {
    if numberp(c) {
        if al_truthy(is_fx) {
            {
                let half = xal_fx_half_const();
                ((c >= (0 - half)) && (c < half))
            }
        } else {
            true
        }
    } else {
        None
    }
}

/// Checks whether a non-nil interval endpoint can soundly refine a fixnum or unbounded integer comparison.
pub fn xal_safe_bound_for_cmp(c: Val, is_fx: Val) -> Val {
    if c.is_none() {
        None
    } else if al_truthy(is_fx) {
        xal_safe_const_for_cmp(c, true)
    } else {
        true
    }
}

/// Performs lightweight interval analysis over integer arithmetic, typed vector reads, lengths, and `if` branches.
pub fn xal_expr_ibound(expr: Val, vt: Val) -> Val {
    if numberp(expr) {
        cons(expr, expr)
    } else if symbolp(expr) {
        xal_vt_get_ibound(vt, expr)
    } else if (pairp(expr) && al_truthy(xal_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let alen = xal_proper_list_len(expr);
        if (al_eq(hd, sym("-")) && (alen == 2)) {
            let b = xal_expr_ibound(nth(1, expr), vt);
            cons(
                (if tail(b).is_none() { None } else { (0 - tail(b)) }),
                (if head(b).is_none() { None } else { (0 - head(b)) })
            )
        } else if (al_eq(hd, sym("+")) && (alen == 3)) {
            let ba = xal_expr_ibound(nth(1, expr), vt);
            let bb = xal_expr_ibound(nth(2, expr), vt);
            cons(
                (if (head(ba).is_none() || head(bb).is_none()) { None } else { (head(ba) + head(bb)) }),
                (if (tail(ba).is_none() || tail(bb).is_none()) { None } else { (tail(ba) + tail(bb)) })
            )
        } else if (al_eq(hd, sym("-")) && (alen == 3)) {
            let ba = xal_expr_ibound(nth(1, expr), vt);
            let bb = xal_expr_ibound(nth(2, expr), vt);
            cons(
                (if (head(ba).is_none() || tail(bb).is_none()) { None } else { (head(ba) - tail(bb)) }),
                (if (tail(ba).is_none() || head(bb).is_none()) { None } else { (tail(ba) - head(bb)) })
            )
        } else if (al_eq(hd, sym("u8-vec-ref")) && (alen == 3)) {
            cons(0, 255)
        } else if (al_eq(hd, sym("i64-vec-ref")) && (alen == 3)) {
            cons(xal_i64_min_val(), xal_i64_max_val())
        } else if (al_eq(hd, sym("i32-vec-ref")) && (alen == 3)) {
            cons(xal_i32_min_val(), xal_i32_max_val())
        } else {
            let lmax = (if (alen == 2) { xal_vec_len_op_max(hd) } else { None });
            if (!lmax.is_none()) {
                let r = xal_vec_known_len_range(nth(1, expr), vt);
                if (!tail(r).is_none()) {
                    cons(tail(r), tail(r))
                } else {
                    cons(head(r), lmax)
                }
            } else if ((al_eq(hd, sym("len")) || al_eq(hd, sym("length")) || al_eq(hd, sym("string-length"))) &&
                (alen == 2)) {
                cons(0, None)
            } else if (al_eq(hd, sym("if")) && (alen == 4)) {
                let bt = xal_expr_ibound(nth(2, expr), xal_vt_add_nz_from_pred(nth(1, expr), vt));
                let bf = xal_expr_ibound(nth(3, expr), xal_vt_add_nz_from_pred(vec![sym("not"), nth(1, expr)], vt));
                let lo = (if (head(bt).is_none() || head(bf).is_none()) { None } else { (if (head(bt) <= head(bf)) { head(bt) } else { head(bf) }) });
                let hi = (if (tail(bt).is_none() || tail(bf).is_none()) { None } else { (if (tail(bt) >= tail(bf)) { tail(bt) } else { tail(bf) }) });
                cons(lo, hi)
            } else {
                cons(None, None)
            }
        }
    } else {
        cons(None, None)
    }
}

/// Returns the maximum safe allocation length for a typed `*-vec-make` constructor.
pub fn xal_vec_make_max(hd: Val) -> Val {
    if al_eq(hd, sym("i64-vec-make")) {
        xal_i64vec_max_len()
    } else if (al_eq(hd, sym("i32-vec-make")) || al_eq(hd, sym("f32-vec-make"))) {
        xal_i32vec_max_len()
    } else if al_eq(hd, sym("u8-vec-make")) {
        xal_u8vec_max_len()
    } else {
        None
    }
}

/// Extracts compile-time element expressions from a quoted list or `(list ...)` literal for `*-vec-from-list` checks.
pub fn xal_literal_list_elems(expr: Val) -> Val {
    if expr.is_none() {
        cons(true, None)
    } else if (pairp(expr) && al_truthy(xal_proper_list_p(expr))) {
        let hd = head(expr);
        if (al_eq(hd, sym("quote")) && pairp(tail(expr)) && tail(tail(expr)).is_none()) {
            let q = head(tail(expr));
            if (q.is_none() || (pairp(q) && al_truthy(xal_proper_list_p(q)))) {
                cons(true, q)
            } else {
                cons(None, None)
            }
        } else if al_eq(hd, sym("list")) {
            cons(true, tail(expr))
        } else {
            cons(None, None)
        }
    } else {
        cons(None, None)
    }
}

/// Returns the maximum safe length accepted for a typed `*-vec-from-list` constructor.
pub fn xal_vec_from_list_max(hd: Val) -> Val {
    if al_eq(hd, sym("i64-vec-from-list")) {
        xal_i64vec_max_len()
    } else if (al_eq(hd, sym("i32-vec-from-list")) || al_eq(hd, sym("f32-vec-from-list"))) {
        xal_i32vec_max_len()
    } else if al_eq(hd, sym("u8-vec-from-list")) {
        xal_u8vec_max_len()
    } else {
        None
    }
}

/// Computes `(min-len . exact-len)` for a typed vector expression across constructors, aliases, and length-preserving ops.
pub fn xal_vec_known_len_range(vexpr: Val, vt: Val) -> Val {
    if symbolp(vexpr) {
        let al0 = xal_alist_get_sym(xal_vt_get_list_k(vt, 7), vexpr);
        let al = (if al0.is_none() { vexpr } else { al0 });
        let d = xal_vt_get_vlen_min(vt, vexpr);
        let a = xal_vt_get_vlen_min(vt, al);
        let ml = (if (d >= a) { d } else { a });
        let ed = xal_vt_get_vlen_exact(vt, vexpr);
        let ea = xal_vt_get_vlen_exact(vt, al);
        let ex = (if (!ed.is_none()) { ed } else { ea });
        let ml2 = (if ((!ex.is_none()) && (ex > ml)) { ex } else { ml });
        cons(ml2, ex)
    } else if (pairp(vexpr) && al_truthy(xal_proper_list_p(vexpr))) {
        let hd = head(vexpr);
        let alen = xal_proper_list_len(vexpr);
        let mmax = (if (alen == 3) { xal_vec_make_max(hd) } else { None });
        if (!mmax.is_none()) {
            let nb = xal_expr_ibound(nth(1, vexpr), vt);
            let lo = head(nb);
            let hi = tail(nb);
            if ((!lo.is_none()) && (lo >= 0) && (!hi.is_none()) && (hi <= mmax)) {
                cons(lo, (if (lo == hi) { lo } else { None }))
            } else {
                cons(0, None)
            }
        } else {
            let flmax = (if (alen == 2) { xal_vec_from_list_max(hd) } else { None });
            if (!flmax.is_none()) {
                let lr = xal_literal_list_elems(nth(1, vexpr));
                if al_truthy(head(lr)) {
                    let k = xal_proper_list_len(tail(lr));
                    if ((k >= 0) && (k <= flmax)) {
                        cons(k, k)
                    } else {
                        cons(0, None)
                    }
                } else {
                    cons(0, None)
                }
            } else if (((al_eq(hd, sym("i64-vec-set")) ||
                        al_eq(hd, sym("i32-vec-set")) ||
                        al_eq(hd, sym("u8-vec-set")) ||
                        al_eq(hd, sym("f32-vec-set"))) &&
                    (alen == 4)) ||
                (al_eq(hd, sym("f32-vec-scale")) && (alen == 3))) {
                xal_vec_known_len_range(nth(1, vexpr), vt)
            } else if ((al_eq(hd, sym("i32-vec-add")) || al_eq(hd, sym("f32-vec-add"))) && (alen == 3)) {
                let ra = xal_vec_known_len_range(nth(1, vexpr), vt);
                let rb = xal_vec_known_len_range(nth(2, vexpr), vt);
                let ml = (if (head(ra) >= head(rb)) { head(ra) } else { head(rb) });
                let ex = (if (!tail(ra).is_none()) { tail(ra) } else { tail(rb) });
                cons(ml, ex)
            } else {
                cons(0, None)
            }
        }
    } else {
        cons(0, None)
    }
}

/// Returns the statically guaranteed minimum length of a vector expression.
pub fn xal_i64vec_known_min_len(vexpr: Val, vt: Val) -> Val {
    head(xal_vec_known_len_range(vexpr, vt))
}

/// Recovers a symbolic integer variable known to equal a vector expression's length.
pub fn xal_vec_expr_len_sym(vexpr: Val, vt: Val) -> Val {
    let bs = xal_vec_base_sym(vexpr, vt);
    let s1 = (if symbolp(vexpr) { xal_vt_get_vlen_sym(vt, vexpr) } else { None });
    if (!s1.is_none()) {
        s1
    } else {
        let s2 = (if (!bs.is_none()) { xal_vt_get_vlen_sym(vt, bs) } else { None });
        if (!s2.is_none()) {
            s2
        } else if (pairp(vexpr) && al_truthy(xal_proper_list_p(vexpr))) {
            let hd = head(vexpr);
            let alen = xal_proper_list_len(vexpr);
            if ((alen == 3) && (!xal_vec_make_max(hd).is_none()) && symbolp(nth(1, vexpr))) {
                nth(1, vexpr)
            } else if (((al_eq(hd, sym("i64-vec-set")) ||
                        al_eq(hd, sym("i32-vec-set")) ||
                        al_eq(hd, sym("u8-vec-set")) ||
                        al_eq(hd, sym("f32-vec-set"))) &&
                    (alen == 4)) ||
                ((al_eq(hd, sym("i32-vec-add")) ||
                        al_eq(hd, sym("f32-vec-add")) ||
                        al_eq(hd, sym("f32-vec-scale"))) &&
                    (alen == 3))) {
                xal_vec_expr_len_sym(nth(1, vexpr), vt)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Runs BFS over equal-length vector pairs in `vt` to decide whether two vectors share equal length transitively.
pub fn xal_eq_vlen_reach_loop(work: Val, visited: Val, target: Val, pairs: Val) -> Val {
    if work.is_none() {
        None
    } else {
        let cur = head(work);
        let rem = tail(work);
        if al_eq(cur, target) {
            true
        } else if visited.contains_key(cur) {
            xal_eq_vlen_reach_loop(rem, visited, target, pairs)
        } else {
            let next = xal_eq_vlen_neighbors(pairs, cur, rem);
            xal_eq_vlen_reach_loop(next, map_put(visited, cur, true), target, pairs)
        }
    }
}

/// Collects direct undirected neighbors of a vector symbol in the `eq-vlen` pair graph.
pub fn xal_eq_vlen_neighbors(pairs: Val, cur: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        let a = head(p);
        let b = tail(p);
        let acc1 = (if al_eq(a, cur) { cons(b, acc) } else { (if al_eq(b, cur) { cons(a, acc) } else { acc }) });
        xal_eq_vlen_neighbors(tail(pairs), cur, acc1)
    }
}

/// Proves that two typed vectors have identical length (by exact size, base alias, `eq-vlen` graph, or shared len var).
pub fn xal_vec_same_len_p(va: Val, vb: Val, vt: Val) -> Val {
    let ra = xal_vec_known_len_range(va, vt);
    let rb = xal_vec_known_len_range(vb, vt);
    if ((!tail(ra).is_none()) && (!tail(rb).is_none()) && (tail(ra) == tail(rb))) {
        true
    } else {
        let ba = xal_vec_base_sym(va, vt);
        let bb = xal_vec_base_sym(vb, vt);
        if ((!ba.is_none()) &&
            (!bb.is_none()) &&
            (al_eq(ba, bb) ||
                al_truthy(xal_eq_vlen_reach_loop(vec![ba], HashMap::new(), bb, xal_vt_get_list_k(vt, 12))))) {
            true
        } else {
            let sa = xal_vec_expr_len_sym(va, vt);
            let sb = xal_vec_expr_len_sym(vb, vt);
            ((!sa.is_none()) && ((!sb.is_none()) && al_eq(sa, sb)))
        }
    }
}

/// Transfers vector length ranges, aliases, length symbols, and integer intervals onto a newly bound `let`/`let*` variable.
pub fn xal_vt_bind_i64vec_info_in(vt: Val, sym_2: Val, val_expr: Val, ev_vt: Val, bound_set: Val) -> Val {
    let rg = xal_vec_known_len_range(val_expr, ev_vt);
    let ml = head(rg);
    let ex = tail(rg);
    let bs = xal_vec_base_sym(val_expr, ev_vt);
    let lsym = xal_vec_expr_len_sym(val_expr, ev_vt);
    let vt1 = (if (ml > 0) { xal_vt_mark_vlen_min(vt, sym_2, ml) } else { vt });
    let vt2 = (if (!ex.is_none()) { xal_vt_mark_vlen_exact(vt1, sym_2, ex) } else { vt1 });
    let vt3 = if ((!bs.is_none()) &&
            (!(al_eq(bs, sym_2))) &&
            (bound_set.is_none() || (!bound_set.contains_key(bs)))) {
        xal_vt_mark_vlen_alias(vt2, sym_2, bs)
    } else {
        vt2
    };
    let vt4 = if ((!lsym.is_none()) &&
            (!(al_eq(lsym, sym_2))) &&
            (bound_set.is_none() || (!bound_set.contains_key(lsym)))) {
        xal_vt_mark_vlen_sym(vt3, sym_2, lsym)
    } else {
        vt3
    };
    let vt5 = if (pairp(val_expr) &&
            al_truthy(xal_proper_list_p(val_expr)) &&
            (xal_proper_list_len(val_expr) == 2) &&
            (!xal_vec_len_op_max(head(val_expr)).is_none())) {
        {
            let arg1 = nth(1, val_expr);
            let varg = xal_vec_base_sym(arg1, ev_vt);
            if ((!varg.is_none()) &&
                (!(al_eq(varg, sym_2))) &&
                (bound_set.is_none() ||
                    ((!bound_set.contains_key(varg)) && (!(symbolp(arg1) && bound_set.contains_key(arg1)))))) {
                xal_vt_mark_vlen_sym(vt4, varg, sym_2)
            } else {
                vt4
            }
        }
    } else {
        vt4
    };
    let ib = xal_expr_ibound(val_expr, ev_vt);
    if (bs.is_none() && ((!head(ib).is_none()) || (!tail(ib).is_none()))) {
        xal_vt_refine_ibound(vt5, sym_2, head(ib), tail(ib))
    } else {
        vt5
    }
}

/// Convenience wrapper propagating vector/interval facts for a single sequential binding.
pub fn xal_vt_bind_i64vec_info(vt: Val, sym_2: Val, val_expr: Val, ev_vt: Val) -> Val {
    xal_vt_bind_i64vec_info_in(vt, sym_2, val_expr, ev_vt, None)
}

/// Refines integer intervals, vector minimum/exact lengths, and `<`/`<=`/`=` vector relations from a comparison branch.
pub fn xal_vt_add_cmp_bounds(hd: Val, a: Val, b: Val, is_fx: Val, vt: Val) -> Val {
    let al = xal_vec_len_expr_sym(a, vt);
    let bl = xal_vec_len_expr_sym(b, vt);
    let ba = xal_expr_ibound(a, vt);
    let bb = xal_expr_ibound(b, vt);
    let blo = (if al_truthy(xal_safe_bound_for_cmp(head(bb), is_fx)) { head(bb) } else { None });
    let bhi = (if al_truthy(xal_safe_bound_for_cmp(tail(bb), is_fx)) { tail(bb) } else { None });
    let alo = (if al_truthy(xal_safe_bound_for_cmp(head(ba), is_fx)) { head(ba) } else { None });
    let ahi = (if al_truthy(xal_safe_bound_for_cmp(tail(ba), is_fx)) { tail(ba) } else { None });
    if (al_eq(hd, sym(">=")) || al_eq(hd, sym("fx>="))) {
        let vt1 = (if (symbolp(a) && (!blo.is_none())) { xal_vt_refine_ibound(vt, a, blo, None) } else { vt });
        let vt2 = (if (symbolp(b) && (!ahi.is_none())) { xal_vt_refine_ibound(vt1, b, None, ahi) } else { vt1 });
        let vt3 = if ((!al.is_none()) && (!blo.is_none()) && (blo >= 1)) {
            xal_vt_mark_vlen_min(vt2, al, blo)
        } else {
            vt2
        };
        let vt4 = (if ((!al.is_none()) && symbolp(b)) { xal_vt_mark_le_vlen(vt3, b, al) } else { vt3 });
        if (symbolp(a) && symbolp(b)) {
            xal_vt_mark_le_vlen(vt4, b, a)
        } else {
            vt4
        }
    } else if (al_eq(hd, sym(">")) || al_eq(hd, sym("fx>"))) {
        let vt1 = if (symbolp(a) && (!blo.is_none())) {
            xal_vt_refine_ibound(vt, a, (blo + 1), None)
        } else {
            vt
        };
        let vt2 = if (symbolp(b) && (!ahi.is_none())) {
            xal_vt_refine_ibound(vt1, b, None, (ahi - 1))
        } else {
            vt1
        };
        let vt3 = if ((!al.is_none()) && symbolp(b)) {
            xal_vt_mark_le_vlen(xal_vt_mark_lt_vlen(vt2, b, al), b, al)
        } else {
            vt2
        };
        let vt4 = if (symbolp(a) && symbolp(b)) {
            xal_vt_mark_le_vlen(xal_vt_mark_lt_vlen(vt3, b, a), b, a)
        } else {
            vt3
        };
        if ((!al.is_none()) && (!blo.is_none()) && (blo >= 0)) {
            xal_vt_mark_vlen_min(vt4, al, (blo + 1))
        } else {
            vt4
        }
    } else if (al_eq(hd, sym("<=")) || al_eq(hd, sym("fx<="))) {
        xal_vt_add_cmp_bounds((if al_truthy(is_fx) { sym("fx>=") } else { sym(">=") }), b, a, is_fx, vt)
    } else if (al_eq(hd, sym("<")) || al_eq(hd, sym("fx<"))) {
        xal_vt_add_cmp_bounds((if al_truthy(is_fx) { sym("fx>") } else { sym(">") }), b, a, is_fx, vt)
    } else if (al_eq(hd, sym("=")) || al_eq(hd, sym("fx="))) {
        let vt1 = xal_vt_add_cmp_bounds((if al_truthy(is_fx) { sym("fx>=") } else { sym(">=") }), a, b, is_fx, vt);
        let vt2 = xal_vt_add_cmp_bounds((if al_truthy(is_fx) { sym("fx>=") } else { sym(">=") }), b, a, is_fx, vt1);
        let vt3 = (if ((!al.is_none()) && (!bl.is_none())) { xal_vt_mark_eq_vlen(vt2, al, bl) } else { vt2 });
        let vt4 = (if ((!al.is_none()) && symbolp(b)) { xal_vt_mark_vlen_sym(vt3, al, b) } else { vt3 });
        let vt5 = (if ((!bl.is_none()) && symbolp(a)) { xal_vt_mark_vlen_sym(vt4, bl, a) } else { vt4 });
        let vt6 = if ((!al.is_none()) && (!blo.is_none()) && (!bhi.is_none()) && (blo == bhi) && (blo >= 0)) {
            xal_vt_mark_vlen_exact(vt5, al, blo)
        } else {
            vt5
        };
        if ((!bl.is_none()) && (!alo.is_none()) && (!ahi.is_none()) && (alo == ahi) && (alo >= 0)) {
            xal_vt_mark_vlen_exact(vt6, bl, alo)
        } else {
            vt6
        }
    } else {
        vt
    }
}

/// Checks that every operand in an argument list is statically proven to stay within the 61-bit fixnum range.
pub fn xal_fix61_expr_list_p(args: Val, vt: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xal_fix61_expr_p(head(args), vt)) {
        xal_fix61_expr_list_p(tail(args), vt)
    } else {
        None
    }
}

/// Checks whether an expression is guaranteed to produce a 61-bit signed fixnum (preventing runtime trap mismatch).
pub fn xal_fix61_expr_p(expr: Val, vt: Val) -> Val {
    if numberp(expr) {
        xal_safe_const_for_cmp(expr, true)
    } else if symbolp(expr) {
        xal_vt_is_fix_p(vt, expr)
    } else if (pairp(expr) && al_truthy(xal_proper_list_p(expr)) && symbolp(head(expr))) {
        let hd = head(expr);
        let args = tail(expr);
        if (!xal_fx_bin_int_fn(hd).is_none()) {
            xal_fix61_expr_list_p(args, vt)
        } else if (al_eq(hd, sym("if")) && (xal_proper_list_len(args) == 3)) {
            if al_truthy(xal_fix61_expr_p(nth(1, args), vt)) {
                xal_fix61_expr_p(nth(2, args), vt)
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

/// Applies De Morgan's law on `(not (or a b ...))` to record negated refinement facts for every disjunct.
pub fn xal_vt_add_nz_from_not_or(args: Val, vt: Val) -> Val {
    if args.is_none() {
        vt
    } else {
        xal_vt_add_nz_from_not_or(tail(args), xal_vt_add_nz_from_pred(vec![sym("not"), head(args)], vt))
    }
}

/// Folds a conjunction of predicate expressions into `vt` to refine nonzero, interval, and vector-length facts.
pub fn xal_vt_add_nz_from_preds(preds: Val, vt: Val) -> Val {
    if preds.is_none() {
        vt
    } else {
        xal_vt_add_nz_from_preds(tail(preds), xal_vt_add_nz_from_pred(head(preds), vt))
    }
}

/// Extracts nonzero-divisor and comparison-bound refinements from a branch condition or `requires` predicate.
pub fn xal_vt_add_nz_from_pred(pred: Val, vt: Val) -> Val {
    if (!(pairp(pred) && al_truthy(xal_proper_list_p(pred)) && symbolp(head(pred)))) {
        vt
    } else {
        let hd = head(pred);
        let args = tail(pred);
        let len_2 = xal_proper_list_len(args);
        if al_eq(hd, sym("and")) {
            xal_vt_add_nz_from_preds(args, vt)
        } else if (al_eq(hd, sym("not")) && (len_2 == 1)) {
            let inner = head(args);
            if (!(pairp(inner) && al_truthy(xal_proper_list_p(inner)) && symbolp(head(inner)))) {
                vt
            } else {
                let ihd = head(inner);
                let iargs = tail(inner);
                let ilen = xal_proper_list_len(tail(inner));
                if (al_eq(ihd, sym("not")) && (ilen == 1)) {
                    xal_vt_add_nz_from_pred(head(iargs), vt)
                } else if al_eq(ihd, sym("or")) {
                    xal_vt_add_nz_from_not_or(iargs, vt)
                } else if ((al_eq(ihd, sym("=")) || al_eq(ihd, sym("fx="))) && (ilen == 2)) {
                    let a = nth(0, iargs);
                    let b = nth(1, iargs);
                    let is_fx = al_eq(ihd, sym("fx="));
                    if (symbolp(a) && al_truthy(xal_zero_lit_p(b, is_fx))) {
                        xal_vt_mark_nz(vt, a, is_fx)
                    } else if (symbolp(b) && al_truthy(xal_zero_lit_p(a, is_fx))) {
                        xal_vt_mark_nz(vt, b, is_fx)
                    } else {
                        vt
                    }
                } else if (al_eq(ihd, sym("<=")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym(">"), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym("fx<=")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("fx>"), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym(">=")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("<"), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym("fx>=")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("fx<"), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym("<")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym(">="), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym("fx<")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("fx>="), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym(">")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("<="), nth(0, iargs), nth(1, iargs)], vt)
                } else if (al_eq(ihd, sym("fx>")) && (ilen == 2)) {
                    xal_vt_add_nz_from_pred(vec![sym("fx<="), nth(0, iargs), nth(1, iargs)], vt)
                } else {
                    vt
                }
            }
        } else if (len_2 == 2) {
            let a = nth(0, args);
            let b = nth(1, args);
            let is_fx = xal_fx_cmp_op_p(hd);
            let vt1 = (if (al_eq(hd, sym(">")) || al_eq(hd, sym("fx>"))) { (if (symbolp(a) && al_truthy(xal_safe_const_for_cmp(b, is_fx)) && (b >= 0)) { xal_vt_mark_nz(vt, a, is_fx) } else { (if (symbolp(b) && al_truthy(xal_safe_const_for_cmp(a, is_fx)) && (a <= 0)) { xal_vt_mark_nz(vt, b, is_fx) } else { vt }) }) } else { (if (al_eq(hd, sym("<")) || al_eq(hd, sym("fx<"))) { (if (symbolp(a) && al_truthy(xal_safe_const_for_cmp(b, is_fx)) && (b <= 0)) { xal_vt_mark_nz(vt, a, is_fx) } else { (if (symbolp(b) && al_truthy(xal_safe_const_for_cmp(a, is_fx)) && (a >= 0)) { xal_vt_mark_nz(vt, b, is_fx) } else { vt }) }) } else { (if (al_eq(hd, sym(">=")) || al_eq(hd, sym("fx>="))) { (if (symbolp(a) && al_truthy(xal_safe_const_for_cmp(b, is_fx)) && (b >= 1)) { xal_vt_mark_nz(vt, a, is_fx) } else { (if (symbolp(b) && al_truthy(xal_safe_const_for_cmp(a, is_fx)) && (a <= -1)) { xal_vt_mark_nz(vt, b, is_fx) } else { vt }) }) } else { (if (al_eq(hd, sym("<=")) || al_eq(hd, sym("fx<="))) { (if (symbolp(a) && al_truthy(xal_safe_const_for_cmp(b, is_fx)) && (b <= -1)) { xal_vt_mark_nz(vt, a, is_fx) } else { (if (symbolp(b) && al_truthy(xal_safe_const_for_cmp(a, is_fx)) && (a >= 1)) { xal_vt_mark_nz(vt, b, is_fx) } else { vt }) }) } else { (if (al_eq(hd, sym("=")) || al_eq(hd, sym("fx="))) { (if (symbolp(a) && al_truthy(xal_nonzero_lit_p(b, is_fx))) { xal_vt_mark_nz(vt, a, is_fx) } else { (if (symbolp(b) && al_truthy(xal_nonzero_lit_p(a, is_fx))) { xal_vt_mark_nz(vt, b, is_fx) } else { vt }) }) } else { vt }) }) }) }) });
            xal_vt_add_cmp_bounds(hd, a, b, is_fx, vt1)
        } else {
            vt
        }
    }
}

/// Verifies that a division/modulo divisor is statically known nonzero (unbounded or mod-2^61 for fixnum ops).
pub fn xal_div_divisor_safe_p(dexpr: Val, vt: Val, is_fx: Val) -> Val {
    if numberp(dexpr) {
        xal_nonzero_lit_p(dexpr, is_fx)
    } else if symbolp(dexpr) {
        xal_vt_is_nz_p(vt, dexpr, is_fx)
    } else {
        None
    }
}

/// Checks that a `*-vec-make` length argument is statically proven to lie in `[0, maxcap]`.
pub fn xal_vec_len_arg_safe_p(nexpr: Val, maxcap: Val, vt: Val) -> Val {
    let b = xal_expr_ibound(nexpr, vt);
    ((!head(b).is_none()) && ((head(b) >= 0) && ((!tail(b).is_none()) && (tail(b) <= maxcap))))
}

/// Proves a packed lane is either a fixnum or an integer within the full signed 64-bit range.
pub fn xal_i64_val_safe_p(vexpr: Val, vt: Val) -> Val {
    al_or(
        xal_fix61_expr_p(vexpr, vt),
        || {
            let b = xal_expr_ibound(vexpr, vt);
            (
                (!head(b).is_none()) &&
                ((head(b) >= xal_i64_min_val()) && ((!tail(b).is_none()) && (tail(b) <= xal_i64_max_val())))
            )
        }
    )
}

/// Verifies that an integer expression's interval fits inside signed 32-bit `[-2^31, 2^31-1]` without wrapping mismatch.
pub fn xal_i32_val_safe_p(vexpr: Val, vt: Val) -> Val {
    let b = xal_expr_ibound(vexpr, vt);
    (
        (!head(b).is_none()) &&
        ((head(b) >= xal_i32_min_val()) && ((!tail(b).is_none()) && (tail(b) <= xal_i32_max_val())))
    )
}

/// Verifies that an integer expression's interval fits inside unsigned byte range `[0, 255]`.
pub fn xal_u8_val_safe_p(vexpr: Val, vt: Val) -> Val {
    let b = xal_expr_ibound(vexpr, vt);
    ((!head(b).is_none()) && ((head(b) >= 0) && ((!tail(b).is_none()) && (tail(b) <= 255))))
}

/// Verifies that every operand of an arithmetic expression can safely convert to a runtime float value.
pub fn xal_f32_args_safe_p(args: Val, vt: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xal_f32_val_safe_p(head(args), vt)) {
        xal_f32_args_safe_p(tail(args), vt)
    } else {
        None
    }
}

/// Checks that an expression is statically known numeric and trap-free so f32 conversion matches the Lean model.
pub fn xal_f32_val_safe_p(vexpr: Val, vt: Val) -> Val {
    if numberp(vexpr) {
        true
    } else if symbolp(vexpr) {
        let k = vt.get(vexpr);
        if al_eq(k, sym("float")) {
            true
        } else {
            if al_eq(k, sym("int")) {
                true
            } else {
                al_or(
                    xal_vt_is_fix_p(vt, vexpr),
                    || (
                        (!(head(xal_vt_get_ibound(vt, vexpr))).is_none()) ||
                        (!(tail(xal_vt_get_ibound(vt, vexpr))).is_none())
                    )
                )
            }
        }
    } else if (pairp(vexpr) && al_truthy(xal_proper_list_p(vexpr)) && symbolp(head(vexpr))) {
        let hd = head(vexpr);
        let args = tail(vexpr);
        let alen = xal_proper_list_len(args);
        if (al_eq(hd, sym("+")) || al_eq(hd, sym("*"))) {
            xal_f32_args_safe_p(args, vt)
        } else if al_eq(hd, sym("-")) {
            (if (alen >= 1) { xal_f32_args_safe_p(args, vt) } else { None })
        } else if (al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) {
            if (alen == 2) {
                if al_truthy(xal_f32_val_safe_p(nth(0, args), vt)) {
                    if al_truthy(xal_f32_val_safe_p(nth(1, args), vt)) {
                        xal_div_divisor_safe_p(nth(1, args), vt, None)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (al_eq(hd, sym("f32-vec-ref")) ||
            al_eq(hd, sym("i32-vec-ref")) ||
            al_eq(hd, sym("u8-vec-ref")) ||
            al_eq(hd, sym("i64-vec-ref")) ||
            al_eq(hd, sym("i32-vec-dot"))) {
            xal_vec_safe_p(hd, args, vt)
        } else if ((al_eq(hd, sym("i32-vec-sum")) || al_eq(hd, sym("i32-vec-len"))) && (alen == 1)) {
            (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("i32vec")))
        } else if ((al_eq(hd, sym("u8-vec-sum")) || al_eq(hd, sym("u8-vec-len"))) && (alen == 1)) {
            (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("u8vec")))
        } else if ((al_eq(hd, sym("i64-vec-sum")) || al_eq(hd, sym("i64-vec-len"))) && (alen == 1)) {
            (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("i64vec")))
        } else if (al_eq(hd, sym("f32-vec-len")) && (alen == 1)) {
            (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("f32vec")))
        } else if ((al_eq(hd, sym("len")) || al_eq(hd, sym("length"))) && (alen == 1)) {
            true
        } else {
            None
        }
    } else {
        None
    }
}

/// Validates that every element in a literal list fits the target typed vector's element domain.
/// A quoted list is data, never code: its elements must be numeric literals (`(+ 1 2)` there traps at runtime).
pub fn xal_vec_elems_safe_p(kind: Val, xs: Val, vt: Val, quoted: Val) -> Val {
    if xs.is_none() {
        true
    } else {
        let x = head(xs);
        let lit_ok = (quoted.is_none() || (numberp(x) || (al_eq(kind, sym("f32")) && f64p(x))));
        let ok = if al_truthy(lit_ok) {
            (if al_eq(kind, sym("i64")) { xal_i64_val_safe_p(x, vt) } else { (if al_eq(kind, sym("i32")) { xal_i32_val_safe_p(x, vt) } else { (if al_eq(kind, sym("u8")) { xal_u8_val_safe_p(x, vt) } else { xal_f32_val_safe_p(x, vt) }) }) })
        } else {
            None
        };
        if al_truthy(ok) {
            xal_vec_elems_safe_p(kind, tail(xs), vt, quoted)
        } else {
            None
        }
    }
}

/// Proves a `*-vec-from-list` call uses a compile-time list within capacity whose elements cannot trap.
pub fn xal_vec_from_list_safe_p(kind: Val, lexpr: Val, maxcap: Val, vt: Val) -> Val {
    xal_let_ok_nil(elems(xal_literal_list_elems(lexpr))(), {
        let k = xal_proper_list_len(elems);
        if (k >= 0) {
            if (k <= maxcap) {
                xal_vec_elems_safe_p(kind, elems, vt, xaln_tag_p(lexpr, sym("quote")))
            } else {
                None
            }
        } else {
            None
        }
    })
}

/// Proves a vector index satisfies `0 <= idx < len(v)` via interval bounds or symbolic `< vlen` facts.
pub fn xal_vec_idx_safe_p(vexpr: Val, iexpr: Val, vt: Val) -> Val {
    let ib = xal_expr_ibound(iexpr, vt);
    let rg = xal_vec_known_len_range(vexpr, vt);
    let ml = head(rg);
    if ((!head(ib).is_none()) && (head(ib) >= 0) && (!tail(ib).is_none()) && (tail(ib) < ml)) {
        true
    } else if symbolp(iexpr) {
        let vsym = xal_vec_base_sym(vexpr, vt);
        let lsym = xal_vec_expr_len_sym(vexpr, vt);
        if (!head(ib).is_none()) {
            if (head(ib) >= 0) {
                al_or(
                    (if (!vsym.is_none()) { xal_vt_is_lt_vlen_p(vt, iexpr, vsym) } else { None }),
                    || (if (!lsym.is_none()) { xal_vt_is_lt_vlen_p(vt, iexpr, lsym) } else { None })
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

/// Alias delegating typed vector index bounds checking to `xal-vec-idx-safe-p`.
pub fn xal_i64vec_idx_safe_p(vexpr: Val, iexpr: Val, vt: Val) -> Val {
    xal_vec_idx_safe_p(vexpr, iexpr, vt)
}

/// Proves a `u8-vec-find` start offset satisfies `0 <= start <= len(v)` so it cannot trigger an OOB trap.
pub fn xal_vec_start_safe_p(vexpr: Val, sexpr: Val, vt: Val) -> Val {
    let sb = xal_expr_ibound(sexpr, vt);
    let rg = xal_vec_known_len_range(vexpr, vt);
    let ml = head(rg);
    if ((!head(sb).is_none()) && (head(sb) >= 0) && (!tail(sb).is_none()) && (tail(sb) <= ml)) {
        true
    } else if symbolp(sexpr) {
        let vsym = xal_vec_base_sym(vexpr, vt);
        let lsym = xal_vec_expr_len_sym(vexpr, vt);
        if (!head(sb).is_none()) {
            if (head(sb) >= 0) {
                al_or(
                    (if (!vsym.is_none()) { xal_vt_is_le_vlen_p(vt, sexpr, vsym) } else { None }),
                    || (if (!lsym.is_none()) { xal_vt_is_le_vlen_p(vt, sexpr, lsym) } else { None })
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

/// Lists typed-vector primitives that require static bounds, domain, or equal-length proofs before typed lowering.
pub fn xal_vec_safe_op_p(hd: Val) -> Val {
    (
        al_eq(hd, sym("i64-vec-make")) ||
        (
            al_eq(hd, sym("i64-vec-from-list")) ||
            (
                al_eq(hd, sym("i64-vec-ref")) ||
                (
                    al_eq(hd, sym("i64-vec-set")) ||
                    (
                        al_eq(hd, sym("i32-vec-make")) ||
                        (
                            al_eq(hd, sym("i32-vec-from-list")) ||
                            (
                                al_eq(hd, sym("i32-vec-ref")) ||
                                (
                                    al_eq(hd, sym("i32-vec-set")) ||
                                    (
                                        al_eq(hd, sym("i32-vec-add")) ||
                                        (
                                            al_eq(hd, sym("i32-vec-dot")) ||
                                            (
                                                al_eq(hd, sym("u8-vec-make")) ||
                                                (
                                                    al_eq(hd, sym("u8-vec-from-list")) ||
                                                    (
                                                        al_eq(hd, sym("u8-vec-ref")) ||
                                                        (
                                                            al_eq(hd, sym("u8-vec-set")) ||
                                                            (
                                                                al_eq(hd, sym("u8-vec-find")) ||
                                                                (
                                                                    al_eq(hd, sym("f32-vec-make")) ||
                                                                    (
                                                                        al_eq(hd, sym("f32-vec-from-list")) ||
                                                                        (
                                                                            al_eq(hd, sym("f32-vec-ref")) ||
                                                                            (
                                                                                al_eq(hd, sym("f32-vec-set")) ||
                                                                                (
                                                                                    al_eq(hd, sym("f32-vec-add")) ||
                                                                                    (al_eq(hd, sym("f32-vec-dot")) || al_eq(hd, sym("f32-vec-scale")))
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Dispatches static trap-freedom proofs (capacity, bounds, element domain, equal length) for typed-vector ops.
pub fn xal_vec_safe_p(op: Val, args: Val, vt: Val) -> Val {
    let alen = xal_proper_list_len(args);
    if (al_eq(op, sym("i64-vec-make")) && (alen == 2)) {
        if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_i64vec_max_len(), vt)) {
            xal_i64_val_safe_p(nth(1, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("i64-vec-from-list")) && (alen == 1)) {
        xal_vec_from_list_safe_p(sym("i64"), nth(0, args), xal_i64vec_max_len(), vt)
    } else if (al_eq(op, sym("i64-vec-ref")) && (alen == 2)) {
        xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("i64-vec-set")) && (alen == 3)) {
        if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)) {
            xal_i64_val_safe_p(nth(2, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("i32-vec-make")) && (alen == 2)) {
        if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_i32vec_max_len(), vt)) {
            xal_i32_val_safe_p(nth(1, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("i32-vec-from-list")) && (alen == 1)) {
        xal_vec_from_list_safe_p(sym("i32"), nth(0, args), xal_i32vec_max_len(), vt)
    } else if (al_eq(op, sym("i32-vec-ref")) && (alen == 2)) {
        xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("i32-vec-set")) && (alen == 3)) {
        if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)) {
            xal_i32_val_safe_p(nth(2, args), vt)
        } else {
            None
        }
    } else if ((al_eq(op, sym("i32-vec-add")) || al_eq(op, sym("i32-vec-dot"))) && (alen == 2)) {
        xal_vec_same_len_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("u8-vec-make")) && (alen == 2)) {
        if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_u8vec_max_len(), vt)) {
            xal_u8_val_safe_p(nth(1, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("u8-vec-from-list")) && (alen == 1)) {
        xal_vec_from_list_safe_p(sym("u8"), nth(0, args), xal_u8vec_max_len(), vt)
    } else if (al_eq(op, sym("u8-vec-ref")) && (alen == 2)) {
        xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("u8-vec-set")) && (alen == 3)) {
        if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)) {
            xal_u8_val_safe_p(nth(2, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("u8-vec-find")) && (alen == 3)) {
        if al_truthy(xal_u8_val_safe_p(nth(1, args), vt)) {
            xal_vec_start_safe_p(nth(0, args), nth(2, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("f32-vec-make")) && (alen == 2)) {
        if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_f32vec_max_len(), vt)) {
            xal_f32_val_safe_p(nth(1, args), vt)
        } else {
            None
        }
    } else if (al_eq(op, sym("f32-vec-from-list")) && (alen == 1)) {
        xal_vec_from_list_safe_p(sym("f32"), nth(0, args), xal_f32vec_max_len(), vt)
    } else if (al_eq(op, sym("f32-vec-ref")) && (alen == 2)) {
        xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("f32-vec-set")) && (alen == 3)) {
        if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)) {
            xal_f32_val_safe_p(nth(2, args), vt)
        } else {
            None
        }
    } else if ((al_eq(op, sym("f32-vec-add")) || al_eq(op, sym("f32-vec-dot"))) && (alen == 2)) {
        xal_vec_same_len_p(nth(0, args), nth(1, args), vt)
    } else if (al_eq(op, sym("f32-vec-scale")) && (alen == 2)) {
        xal_f32_val_safe_p(nth(1, args), vt)
    } else {
        None
    }
}

/// Alias delegating typed-vector safety checks to `xal-vec-safe-p`.
pub fn xal_i64vec_safe_p(op: Val, args: Val, vt: Val) -> Val {
    xal_vec_safe_p(op, args, vt)
}

/// Typed Native Emitter (<name>_typed for pure scalar, struct & ADT functions)
/// Converts all declared parameter types of a function into internal kinds, failing if any parameter is untyped/opaque.
pub fn xal_typed_param_kinds(ptypes: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        cons(true, reverse(acc))
    } else {
        let k = xal_type_kind(head(ptypes), smap, dmap);
        if k.is_none() {
            cons(None, None)
        } else {
            xal_typed_param_kinds(tail(ptypes), smap, dmap, cons(k, acc))
        }
    }
}

/// Zips generic type parameter names with instantiated kind arguments into a substitution map.
pub fn xal_make_tp_env(tps: Val, ks: Val, acc: Val) -> Val {
    if (tps.is_none() || ks.is_none()) {
        acc
    } else {
        xal_make_tp_env(tail(tps), tail(ks), map_put(acc, head(tps), head(ks)))
    }
}

/// Resolves a list of field types under a generic type-parameter map into concrete internal kinds.
pub fn xal_field_kinds_list_in(ftypes: Val, tp_env: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    if ftypes.is_none() {
        reverse(acc)
    } else {
        xal_field_kinds_list_in(tail(ftypes), tp_env, smap, dmap, cons(xal_field_type_kind_in(head(ftypes), tp_env, smap, dmap), acc))
    }
}

/// Monomorphic wrapper resolving a struct or variant's field types into internal kinds.
pub fn xal_field_kinds_list(ftypes: Val, smap: Val, dmap: Val, acc: Val) -> Val {
    xal_field_kinds_list_in(ftypes, None, smap, dmap, acc)
}

/// Unifies parallel lists of generic field type templates and actual argument kinds to infer type parameters.
pub fn xal_unify_typelist(fts: Val, aks: Val, tps: Val, tp_env: Val, smap: Val, dmap: Val) -> Val {
    if (fts.is_none() && aks.is_none()) {
        cons(true, tp_env)
    } else if (fts.is_none() || aks.is_none()) {
        cons(None, None)
    } else {
        xal_let_ok((r(xal_unify_type_term(head(fts), head(aks), tps, tp_env, smap, dmap)))(), xal_unify_typelist(tail(fts), tail(aks), tps, r, smap, dmap))
    }
}

/// Unifies one generic type expression against an inferred argument kind, extending or checking `tp-env`.
pub fn xal_unify_type_term(ft: Val, arg_k: Val, tps: Val, tp_env: Val, smap: Val, dmap: Val) -> Val {
    if (symbolp(ft) && (!(member(ft, tps)).is_none())) {
        if tp_env.contains_key(ft) {
            if (tp_env.get(ft) == arg_k) {
                cons(true, tp_env)
            } else {
                cons(None, None)
            }
        } else {
            cons(true, map_put(tp_env, ft, arg_k))
        }
    } else if (pairp(ft) && al_truthy(xal_proper_list_p(ft)) && symbolp(head(ft))) {
        let hs = string_downcase(head(ft).to_string());
        let fargs = tail(ft);
        if ((hs == "list") && (xal_proper_list_len(fargs) == 1) && al_truthy(xal_list_kind_p(arg_k))) {
            xal_unify_type_term(head(fargs), head(tail(arg_k)), tps, tp_env, smap, dmap)
        } else if (pairp(arg_k) &&
            (al_truthy(xaln_tag_p(arg_k, sym("data"))) || al_truthy(xaln_tag_p(arg_k, sym("struct")))) &&
            al_truthy(xaln_tag_p(ft, head(tail(arg_k)))) &&
            (xal_proper_list_len(fargs) == xal_proper_list_len(xal_kind_targs(arg_k)))) {
            xal_unify_typelist(fargs, xal_kind_targs(arg_k), tps, tp_env, smap, dmap)
        } else {
            cons(None, None)
        }
    } else {
        let fk = xal_field_type_kind_in(ft, None, smap, dmap);
        if (fk == arg_k) {
            cons(true, tp_env)
        } else {
            cons(None, None)
        }
    }
}

/// Materializes the ordered list of inferred type arguments once unification has bound every type parameter.
pub fn xal_resolve_targs_from_map(tps: Val, tp_env: Val, acc: Val) -> Val {
    if tps.is_none() {
        cons(true, reverse(acc))
    } else if (!tp_env.contains_key(head(tps))) {
        cons(None, None)
    } else {
        xal_resolve_targs_from_map(tail(tps), tp_env, cons(tp_env.get(head(tps)), acc))
    }
}

/// Type-checks constructor arguments while unifying polymorphic type parameters left-to-right for typed emission
/// (an unvalidated argument unifies by its shape; generic payloads are read back as unvalidated).
pub fn xal_typed_infer_ctor_args(args: Val, ftypes: Val, tps: Val, tp_env: Val, vt: Val, tsigs: Val, tenv: Val, astrs: Val) -> Val {
    if (args.is_none() && ftypes.is_none()) {
        cons(true, cons(tp_env, reverse(astrs)))
    } else if (args.is_none() || ftypes.is_none()) {
        cons(None, None)
    } else {
        let ft = head(ftypes);
        let ek = if (symbolp(ft) && al_truthy(member(ft, tps)) && tp_env.contains_key(ft)) {
            tp_env.get(ft)
        } else {
            None
        };
        let ar = xal_typed_expr(head(args), vt, tsigs, tenv, None, ek);
        if ar.is_none() {
            cons(None, None)
        } else {
            xal_let_ok_or(xal_fail_cons, (ur(xal_unify_type_term(ft, xal_strip_utd(head(ar)), tps, tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))))(), xal_typed_infer_ctor_args(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)))
        }
    }
}

/// Type-checks constructor arguments inside contract terms while unifying generic type parameters (by shape).
pub fn xal_contract_infer_ctor_args(args: Val, ftypes: Val, tps: Val, tp_env: Val, vt: Val, tsigs: Val, tenv: Val, astrs: Val) -> Val {
    if (args.is_none() && ftypes.is_none()) {
        cons(true, cons(tp_env, reverse(astrs)))
    } else if (args.is_none() || ftypes.is_none()) {
        cons(None, None)
    } else {
        let ft = head(ftypes);
        let ek = if (symbolp(ft) && al_truthy(member(ft, tps)) && tp_env.contains_key(ft)) {
            tp_env.get(ft)
        } else {
            None
        };
        let ar = xal_contract_term(head(args), vt, tsigs, tenv, ek);
        if ar.is_none() {
            cons(None, None)
        } else {
            xal_let_ok_or(xal_fail_cons, (ur(xal_unify_type_term(ft, xal_strip_utd(head(ar)), tps, tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))))(), xal_contract_infer_ctor_args(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)))
        }
    }
}

/// PROOF-1: the runtime never checks `bool` guards, so a bool-typed input (param, struct field,
/// data payload, list element) can hold ANY value; only its truthiness is meaningful.  Such values
/// get kind 'tbool (modelled as the Lean Bool "is truthy").  'tbool is accepted ONLY where a truth
/// test happens (if/cond/guard tests, and/or/not operands, contract props).  Every other use
/// (eq/equal, return, t/nil match patterns, stored results) fails the kind checks, i.e. fails closed.
/// Taints untrusted stored/input `bool` kinds into `'tbool` because the runtime does not enforce boolean tags.
pub fn xal_taint_kind(k: Val) -> Val {
    if al_eq(k, sym("bool")) {
        sym("tbool")
    } else {
        k
    }
}

/// True for an unvalidated (utd . K) kind.
pub fn xal_utd_p(k: Val) -> Val {
    (if pairp(k) { xaln_tag_p(k, sym("utd")) } else { None })
}

/// Strip a top-level unvalidated wrapper.
pub fn xal_strip_utd(k: Val) -> Val {
    if al_truthy(xal_utd_p(k)) {
        tail(k)
    } else {
        k
    }
}

/// Kind of a value read from an unchecked position (`bool` keeps the truthiness-only 'tbool taint).
pub fn xal_utd_kind(k: Val) -> Val {
    if (al_eq(k, sym("bool")) || al_eq(k, sym("tbool"))) {
        sym("tbool")
    } else if (k.is_none() || al_eq(k, sym("aval")) || al_truthy(xal_utd_p(k))) {
        k
    } else {
        cons(sym("utd"), k)
    }
}

/// True for an unvalidated int.
pub fn xal_utd_int_p(k: Val) -> Val {
    (if al_truthy(xal_utd_p(k)) { al_eq(tail(k), sym("int")) } else { None })
}

/// May a value of kind `actual` flow where `expected` is required at a re-validating boundary? Exact kinds, an
/// unvalidated value of the expected (non-bool) kind, or a truthiness-only bool where the receiver re-taints it.
pub fn xal_kind_boundary_ok_p(actual: Val, expected: Val, allow_tbool: Val) -> Val {
    if (actual == expected) {
        true
    } else {
        al_or(
            if al_truthy(xal_utd_p(actual)) {
                ((tail(actual) == expected) && (!(al_eq(expected, sym("bool")))))
            } else {
                None
            },
            || if al_truthy(allow_tbool) {
                (al_eq(actual, sym("tbool")) && al_eq(expected, sym("bool")))
            } else {
                None
            }
        )
    }
}

/// Join of two branch kinds at a control-flow merge: equal kinds, or K with (utd . K) -> (utd . K); nil otherwise.
pub fn xal_kind_join(a: Val, b: Val) -> Val {
    if (a == b) {
        a
    } else if (al_truthy(xal_utd_p(a)) && (tail(a) == b)) {
        a
    } else if (al_truthy(xal_utd_p(b)) && (tail(b) == a)) {
        b
    } else {
        None
    }
}

/// Are two operand kinds admissible for an int arithmetic op or comparison? Both validated ints, or exactly one
/// unvalidated (non-fx only): the runtime raises "Expected integer" on a mixed int/float or non-number operand.
pub fn xal_int_operand_pair_ok_p(ka: Val, kb: Val, is_fx: Val) -> Val {
    if (al_eq(ka, sym("int")) && al_eq(kb, sym("int"))) {
        true
    } else {
        if (!al_truthy(is_fx)) {
            al_or(
                (if al_eq(ka, sym("int")) { xal_utd_int_p(kb) } else { None }),
                || (if al_truthy(xal_utd_int_p(ka)) { al_eq(kb, sym("int")) } else { None })
            )
        } else {
            None
        }
    }
}

/// Result kind of a non-fx int arithmetic op over operand kinds: a validated int when any operand is validated
/// (mixed int/float operands trap), else an unvalidated int (float + float does not trap).
pub fn xal_int_arith_kind(ks: Val) -> Val {
    if (member(sym("int"), ks)).is_none() {
        cons(sym("utd"), sym("int"))
    } else {
        sym("int")
    }
}

/// Left fold of the opaque aUtdInt over translated operands (runtime evaluation order).
pub fn xal_utd_arith_fold(aop: Val, items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        xal_utd_arith_fold(aop, tail(items), concat("(aUtdInt ", xal_lean_str(aop), " ", acc, " ", head(items), ")"))
    }
}

/// Lean term of an int arithmetic op over translated operands `rs` of kinds `ks`: exact Int arithmetic when any
/// operand is a validated int (a non-int operand traps there), else (F1) the opaque aUtdInt fold, since float op float
/// does not trap and an exact identity such as v - v = 0 would let a literal pattern or a proof see a wrong value.
pub fn xal_int_arith_term(aop: Val, ks: Val, rs: Val) -> Val {
    if al_truthy(xal_utd_p(xal_int_arith_kind(ks))) {
        xal_utd_arith_fold(aop, tail(rs), head(rs))
    } else if ((aop == "Int.fdiv") || (aop == "Int.fmod")) {
        concat("(", aop, " ", nth(0, rs), " ", nth(1, rs), ")")
    } else {
        xal_fold_infix(aop, tail(rs), head(rs))
    }
}

/// Check that every operand kind is 'int or an unvalidated int.
pub fn xal_int_kinds_loop(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (al_eq(head(ks), sym("int")) || al_truthy(xal_utd_int_p(head(ks)))) {
        xal_int_kinds_loop(tail(ks))
    } else {
        None
    }
}

/// Checks whether a typed expression result carries either a trusted `'bool` or truthiness-only `'tbool` kind.
pub fn xal_boolish_p(r: Val) -> Val {
    if (!r.is_none()) {
        al_or(xaln_tag_p(r, sym("bool")), || xaln_tag_p(r, sym("tbool")))
    } else {
        None
    }
}

/// Lists operators and typed user functions guaranteed to return canonical runtime booleans (`t`/`nil`).
pub fn xal_real_bool_head_p(hd: Val, tsigs: Val) -> Val {
    (
        ((!tsigs.is_none()) && tsigs.contains_key(hd)) ||
        (!(member(
            hd,
            vec![
                sym("eq"),
                sym("equal"),
                sym("not"),
                sym("null"),
                sym("pairp"),
                sym("and"),
                sym("or"),
                sym("if"),
                sym("cond"),
                sym("case"),
                sym("match"),
                sym("progn"),
                sym("with-arena"),
                sym("let"),
                sym("par-let"),
                sym("let*"),
                sym("->>"),
                sym("<"),
                sym("<="),
                sym(">"),
                sym(">="),
                sym("="),
                sym("fx<"),
                sym("fx<="),
                sym("fx>"),
                sym("fx>="),
                sym("fx=")
            ]
        )).is_none())
    )
}

/// A bool-kind result of a call is only trusted (t/nil) for comparison/predicate/control forms and
/// calls to typed user functions; any other producer (accessor, list/vec getter, ...) is arbitrary.
pub fn xal_taint_result(expr: Val, tsigs: Val, r: Val) -> Val {
    if ((!r.is_none()) &&
        al_eq(head(r), sym("bool")) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        (!(al_truthy(xal_real_bool_head_p(head(expr), tsigs))))) {
        cons(sym("tbool"), tail(r))
    } else {
        r
    }
}

/// Tests whether every operand kind in a list is a trusted canonical `'bool` rather than `'tbool`.
pub fn xal_kinds_all_real_p(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_eq(head(ks), sym("bool")) {
        xal_kinds_all_real_p(tail(ks))
    } else {
        None
    }
}

/// Returns the last element of a non-empty list of operand kinds (used for `and` result typing).
pub fn xal_last_kind(ks: Val) -> Val {
    if tail(ks).is_none() {
        head(ks)
    } else {
        xal_last_kind(tail(ks))
    }
}

/// and/or VALUE kind: (and ..) yields nil or its LAST operand; (or ..) yields its first truthy operand.
pub fn xal_andor_kind(hd: Val, ks: Val) -> Val {
    if ks.is_none() {
        sym("bool")
    } else if al_eq(hd, sym("and")) {
        xal_last_kind(ks)
    } else if al_truthy(xal_kinds_all_real_p(ks)) {
        sym("bool")
    } else {
        sym("tbool")
    }
}

/// Translates operands of `and`/`or` in typed mode, requiring every operand to be `'bool` or `'tbool`.
pub fn xal_typed_bool_operands(args: Val, vt: Val, tsigs: Val, tenv: Val, ks: Val, ss: Val) -> Val {
    if args.is_none() {
        cons(true, vec![reverse(ks), reverse(ss)])
    } else {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
        if al_truthy(xal_boolish_p(r)) {
            xal_typed_bool_operands(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))
        } else {
            cons(None, None)
        }
    }
}

/// Validates that every operand of a contract-level `and`/`or` is `'bool` or `'tbool`.
pub fn xal_contract_bool_operands(args: Val, vt: Val, tsigs: Val, tenv: Val, ks: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(ks))
    } else {
        let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("bool"));
        if al_truthy(xal_boolish_p(r)) {
            xal_contract_bool_operands(tail(args), vt, tsigs, tenv, cons(head(r), ks))
        } else {
            cons(None, None)
        }
    }
}

/// Populates the initial `vt` map with parameter kinds (tainting `bool` -> `tbool` and marking `int` params fix61).
pub fn xal_typed_bind_vars(params: Val, kinds: Val, vt: Val, allow_big: Val) -> Val {
    if (params.is_none() || kinds.is_none()) {
        vt
    } else {
        let p = head(params);
        let k = xal_taint_kind(head(kinds));
        let vt1 = map_put(vt, p, k);
        let vt2 = (if (al_eq(k, sym("int")) && allow_big.is_none()) { xal_vt_mark_fix(vt1, p) } else { vt1 });
        xal_typed_bind_vars(tail(params), tail(kinds), vt2, allow_big)
    }
}

/// Formats typed companion parameters as Lean `(__xal_var_x : LeanType)` binders.
pub fn xal_fmt_typed_params_loop(params: Val, kinds: Val, acc: Val) -> Val {
    if params.is_none() {
        xal_join(reverse(acc), " ")
    } else {
        let tstr = xal_kind_lean_type(head(kinds));
        xal_fmt_typed_params_loop(tail(params), tail(kinds), cons(concat("(", xal_lean_var(head(params)), " : ", tstr, ")"), acc))
    }
}

/// Maps integer arithmetic operators to Lean infix symbols or `Int.fdiv`/`Int.fmod` helpers.
pub fn xal_typed_arith_op(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("+") {
        "+"
    } else if __xar_case_k == sym("-") {
        "-"
    } else if __xar_case_k == sym("*") {
        "*"
    } else if __xar_case_k == sym("/") {
        "Int.fdiv"
    } else if __xar_case_k == sym("mod") {
        "Int.fmod"
    } else {
        None
    }
}

/// Maps numeric and fixnum comparison operators to Lean comparison operators.
pub fn xal_typed_cmp_op(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("<") {
        "<"
    } else if __xar_case_k == sym("fx<") {
        "<"
    } else if __xar_case_k == sym("<=") {
        "<="
    } else if __xar_case_k == sym("fx<=") {
        "<="
    } else if __xar_case_k == sym(">") {
        ">"
    } else if __xar_case_k == sym("fx>") {
        ">"
    } else if __xar_case_k == sym(">=") {
        ">="
    } else if __xar_case_k == sym("fx>=") {
        ">="
    } else if __xar_case_k == sym("=") {
        "="
    } else if __xar_case_k == sym("fx=") {
        "="
    } else {
        None
    }
}

/// Translates a list of expressions in typed mode, optionally enforcing a uniform expected kind.
pub fn xal_typed_expr_list(args: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(acc))
    } else {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, expected_k);
        if (r.is_none() || ((!expected_k.is_none()) && (!(head(r) == expected_k)))) {
            cons(None, None)
        } else {
            xal_typed_expr_list(tail(args), vt, tsigs, tenv, expected_k, cons(tail(r), acc))
        }
    }
}

/// Translates int-operator operands in typed mode: each must be an int or an unvalidated int (the result kind is
/// xal-int-arith-kind of the returned kinds) -> (cons t (cons kinds lean-strs)) | (cons nil nil).
pub fn xal_int_args_typed(args: Val, vt: Val, tsigs: Val, tenv: Val, ks: Val, ss: Val) -> Val {
    if args.is_none() {
        cons(true, cons(reverse(ks), reverse(ss)))
    } else {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"));
        if (r.is_none() || (!(al_eq(head(r), sym("int")) || al_truthy(xal_utd_int_p(head(r)))))) {
            cons(None, None)
        } else {
            xal_int_args_typed(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))
        }
    }
}

/// Translates call arguments against a typed callee's parameter kinds: exact kinds, or an unvalidated value the
/// callee's entry guard (or a constructor's field check) re-validates (xal-kind-boundary-ok-p).
pub fn xal_typed_call_args(args: Val, param_kinds: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if (args.is_none() && param_kinds.is_none()) {
        cons(true, reverse(acc))
    } else if (args.is_none() || param_kinds.is_none()) {
        cons(None, None)
    } else {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, head(param_kinds));
        if (r.is_none() || (!(al_truthy(xal_kind_boundary_ok_p(head(r), head(param_kinds), true))))) {
            cons(None, None)
        } else {
            xal_typed_call_args(tail(args), tail(param_kinds), vt, tsigs, tenv, cons(tail(r), acc))
        }
    }
}

/// Collects the set of symbols bound by a parallel `let` header so aliases do not capture shadowed names.
pub fn xal_collect_let_bound_set(binds: Val, acc: Val) -> Val {
    if binds.is_none() {
        acc
    } else {
        let b = head(binds);
        if (pairp(b) && (xal_proper_list_len(b) == 2)) {
            let vs = (if symbolp(head(b)) { head(b) } else { (if (pairp(head(b)) && symbolp(head(head(b)))) { head(head(b)) } else { None }) });
            xal_collect_let_bound_set(tail(binds), (if vs.is_none() { acc } else { map_put(acc, vs, true) }))
        } else {
            xal_collect_let_bound_set(tail(binds), acc)
        }
    }
}

/// Type-checks and translates `let`/`let*` bindings while propagating fix61, vector-length, and interval facts.
pub fn xal_typed_let_binds_in(binds: Val, vt: Val, tsigs: Val, tenv: Val, seq_p: Val, bound_set: Val, pnames: Val, vstrs: Val, vt_cur: Val) -> Val {
    if binds.is_none() {
        cons(true, vec![reverse(pnames), reverse(vstrs), vt_cur])
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xal_proper_list_len(b) == 2)) { xal_let_lhs_parts(head(b)) } else { None });
        if (!lp.is_none()) {
            let vsym = head(lp);
            let vty = tail(lp);
            let ek = if vty.is_none() {
                None
            } else {
                xal_type_kind(vty, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
            };
            if ((!vty.is_none()) && ek.is_none()) {
                cons(None, None)
            } else {
                let ev_vt = (if al_truthy(seq_p) { vt_cur } else { vt });
                let r = xal_typed_expr(head(tail(b)), ev_vt, tsigs, tenv, None, ek);
                if (r.is_none() || ((!ek.is_none()) && (!(head(r) == ek)))) {
                    cons(None, None)
                } else {
                    let vt1 = xal_vt_put_var(vt_cur, vsym, head(r));
                    let vt2a = if (al_truthy(xaln_tag_p(r, sym("int"))) && al_truthy(xal_fix61_expr_p(head(tail(b)), ev_vt))) {
                        xal_vt_mark_fix(vt1, vsym)
                    } else {
                        vt1
                    };
                    let vt2 = xal_vt_bind_i64vec_info_in(vt2a, vsym, head(tail(b)), ev_vt, bound_set);
                    xal_typed_let_binds_in(tail(binds), vt, tsigs, tenv, seq_p, bound_set, cons(xal_lean_var(vsym), pnames), cons(tail(r), vstrs), vt2)
                }
            }
        } else {
            cons(None, None)
        }
    }
}

/// Wrapper around `xal-typed-let-binds-in` computing the parallel bound-name set when not sequential.
pub fn xal_typed_let_binds(binds: Val, vt: Val, tsigs: Val, tenv: Val, seq_p: Val, pnames: Val, vstrs: Val, vt_cur: Val) -> Val {
    let bound_set = (if al_truthy(seq_p) { None } else { xal_collect_let_bound_set(binds, HashMap::new()) });
    xal_typed_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur)
}

/// Emits sequential typed `let*` bindings as nested Lean `let` expressions.
pub fn xal_typed_let_star_emit(pnames: Val, vstrs: Val, bstr: Val) -> Val {
    if pnames.is_none() {
        bstr
    } else {
        concat("(let ", head(pnames), " := ", head(vstrs), "; ", xal_typed_let_star_emit(tail(pnames), tail(vstrs), bstr), ")")
    }
}

/// Emits sequential typed `progn` expressions, discarding intermediate values with `let _ := ...;`.
pub fn xal_typed_progn(exprs: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val) -> Val {
    if exprs.is_none() {
        None
    } else if tail(exprs).is_none() {
        xal_typed_expr(head(exprs), vt, tsigs, tenv, None, expected_k)
    } else {
        let r1 = xal_typed_expr(head(exprs), vt, tsigs, tenv, None, None);
        let r2 = xal_typed_progn(tail(exprs), vt, tsigs, tenv, expected_k);
        if (r1.is_none() || r2.is_none()) {
            None
        } else {
            cons(head(r2), concat("(let _ := ", tail(r1), "; ", tail(r2), ")"))
        }
    }
}

/// Recognizes an unshadowed `t` branch in typed `cond` as the unconditional fallback.
pub fn xal_typed_cond_default_p(test: Val, vt: Val, tenv: Val) -> Val {
    (al_eq(test, true) && (!vt.contains_key(test)))
}

/// Translates typed `cond` into Lean dependent `if _h : ...` chains while propagating branch refinements.
pub fn xal_typed_cond(clauses: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let cl = head(clauses);
        if (!(pairp(cl) && al_truthy(xal_proper_list_p(cl)))) {
            None
        } else {
            let test = head(cl);
            let body = tail(cl);
            let is_default = xal_typed_cond_default_p(test, vt, tenv);
            let vt_then = (if al_truthy(is_default) { vt } else { xal_vt_add_nz_from_pred(test, vt) });
            let rb0 = (if (body.is_none() && al_truthy(is_default)) { if (expected_k.is_none() || al_eq(expected_k, sym("bool"))) {
                cons(sym("bool"), "true")
            } else {
                None
            } } else { (if body.is_none() { xal_typed_expr(test, vt, tsigs, tenv, None, expected_k) } else { xal_typed_progn(body, vt_then, tsigs, tenv, expected_k) }) });
            if al_truthy(is_default) {
                rb0
            } else {
                let rc = xal_typed_expr(test, vt, tsigs, tenv, true, sym("bool"));
                let vt_else = xal_vt_add_nz_from_pred(vec![sym("not"), test], vt);
                let exp_rest = (if (!expected_k.is_none()) { expected_k } else { (if rb0.is_none() { None } else { head(rb0) }) });
                let rr = xal_typed_cond(tail(clauses), vt_else, tsigs, tenv, exp_rest);
                let rb = if (rb0.is_none() && (!rr.is_none()) && expected_k.is_none()) {
                    if body.is_none() {
                        xal_typed_expr(test, vt, tsigs, tenv, None, head(rr))
                    } else {
                        xal_typed_progn(body, vt_then, tsigs, tenv, head(rr))
                    }
                } else {
                    rb0
                };
                if ((!rc.is_none()) &&
                    al_truthy(xal_boolish_p(rc)) &&
                    (!rb.is_none()) &&
                    (!rr.is_none()) &&
                    (!(xal_kind_join(head(rb), head(rr))).is_none())) {
                    cons(
                        xal_kind_join(head(rb), head(rr)),
                        concat("(if _h : ", tail(rc), " then ", tail(rb), " else ", tail(rr), ")")
                    )
                } else {
                    None
                }
            }
        }
    }
}

/// Checks whether every sub-pattern in a struct/constructor argument list is irrefutable.
pub fn xal_pat_list_irrefutable_p(pats: Val, tenv: Val) -> Val {
    if pats.is_none() {
        true
    } else if al_truthy(xal_pat_irrefutable_p(head(pats), tenv)) {
        xal_pat_list_irrefutable_p(tail(pats), tenv)
    } else {
        None
    }
}

/// Is a top-level match pattern a catch-all (`_`, `else`, `t`, or a variable binder rather than a nullary
/// constructor)? Used to fail closed on unvalidated ADT/struct scrutinees.
pub fn xal_pat_catch_all_like_p(pat: Val, tenv: Val) -> Val {
    if (al_eq(pat, sym("_")) || al_eq(pat, sym("else")) || al_eq(pat, true)) {
        true
    } else if (symbolp(pat) && (!pat.is_none())) {
        let vmap = xal_tenv_vmap(tenv);
        (!((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()))
    } else {
        None
    }
}

/// Determines whether a pattern always matches (wildcard, variable binder, or irrefutable single-ctor struct).
pub fn xal_pat_irrefutable_p(pat: Val, tenv: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true)) {
        None
    } else if al_eq(pat, sym("_")) {
        true
    } else if symbolp(pat) {
        let vmap = xal_tenv_vmap(tenv);
        if ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()) {
            None
        } else {
            true
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        let smap = xal_tenv_smap(tenv);
        if ((!smap.is_none()) && smap.contains_key(head(pat)) && al_truthy(al_at(smap.get(head(pat)), 3))) {
            xal_pat_list_irrefutable_p(tail(pat), tenv)
        } else {
            None
        }
    } else {
        None
    }
}

/// Returns the ADT variant name exhaustively covered by a pattern whose sub-patterns are all irrefutable.
pub fn xal_pat_top_ctor_covered(pat: Val, tenv: Val) -> Val {
    let vmap = xal_tenv_vmap(tenv);
    if (symbolp(pat) &&
        (!vmap.is_none()) &&
        vmap.contains_key(pat) &&
        (al_at(vmap.get(pat), 2)).is_none()) {
        al_at(vmap.get(pat), 1)
    } else if (pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        (!vmap.is_none()) &&
        vmap.contains_key(head(pat)) &&
        al_truthy(xal_pat_list_irrefutable_p(tail(pat), tenv))) {
        al_at(vmap.get(head(pat)), 1)
    } else {
        None
    }
}

/// Checks whether a set of covered variant names includes every constructor of an ADT.
pub fn xal_all_variants_covered_p(vs: Val, seen_ctors: Val) -> Val {
    if vs.is_none() {
        true
    } else if seen_ctors.contains_key(al_at(head(vs), 0)) {
        xal_all_variants_covered_p(tail(vs), seen_ctors)
    } else {
        None
    }
}

/// Tests whether remaining match clauses contain an unguarded catch-all arm for exhaustiveness checking.
pub fn xal_clauses_have_fallback_p(clauses: Val, tenv: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let item = head(clauses);
        let cl = (if vecp(item) { al_at(item, 0) } else { item });
        let from_or = (if vecp(item) { al_at(item, 1) } else { None });
        let sr = xal_split_match_clause(cl);
        if ((!(al_at(sr, 0)).is_none()) && (al_at(sr, 2)).is_none()) {
            let p = al_at(sr, 1);
            if ((!(al_truthy(from_or) && al_truthy(xal_pat_or_lit_t_p(p)))) &&
                (al_truthy(xal_pat_irrefutable_p(p, tenv)) || (al_eq(p, true) && pairp(clauses)))) {
                true
            } else {
                xal_clauses_have_fallback_p(tail(clauses), tenv)
            }
        } else {
            xal_clauses_have_fallback_p(tail(clauses), tenv)
        }
    }
}

/// Collects all ADT constructor names exhaustively matched by unguarded arms in a clause list.
pub fn xal_clauses_collect_top_ctors(clauses: Val, tenv: Val, m: Val) -> Val {
    if clauses.is_none() {
        m
    } else {
        let item = head(clauses);
        let cl = (if vecp(item) { al_at(item, 0) } else { item });
        let sr = xal_split_match_clause(cl);
        if ((!(al_at(sr, 0)).is_none()) && (al_at(sr, 2)).is_none()) {
            let vn = xal_pat_top_ctor_covered(al_at(sr, 1), tenv);
            xal_clauses_collect_top_ctors(tail(clauses), tenv, (if vn.is_none() { m } else { map_put(m, vn, true) }))
        } else {
            xal_clauses_collect_top_ctors(tail(clauses), tenv, m)
        }
    }
}

/// Filters previously seen guarded-arm constructors to those not covered by any later unguarded arm.
pub fn xal_filter_missing_unguarded(seen: Val, rem_ctors: Val, acc: Val) -> Val {
    if seen.is_none() {
        reverse(acc)
    } else {
        let item = head(seen);
        let vn = head(item);
        let cl = tail(item);
        xal_filter_missing_unguarded(tail(seen), rem_ctors, (if rem_ctors.contains_key(vn) { acc } else { cons(cl, acc) }))
    }
}

/// Translates constructor/struct pattern arguments into Lean patterns, parenthesizing nested applications. Field
/// binders are unvalidated (utd): `match` never checks payload or struct-pattern field types.
pub fn xal_typed_match_subpats(pats: Val, ftypes: Val, tp_env: Val, vt: Val, tenv: Val, acc: Val) -> Val {
    if (pats.is_none() && ftypes.is_none()) {
        cons(true, vec![reverse(acc), vt])
    } else if (pats.is_none() || ftypes.is_none()) {
        cons(None, None)
    } else {
        let smap = xal_tenv_smap(tenv);
        let dmap = xal_tenv_dmap(tenv);
        let fk = xal_utd_kind(xal_field_type_kind_in(head(ftypes), tp_env, smap, dmap));
        xal_let_ok_or(xal_fail_cons, (pinfo(xal_typed_match_pat(head(pats), fk, vt, tenv, None, None)))(), {
            let pstr = al_at(pinfo, 0);
            let vt1 = al_at(pinfo, 1);
            let seg = (if al_truthy(xal_str_contains_p(pstr, " ")) { concat("(", pstr, ")") } else { pstr });
            xal_typed_match_subpats(tail(pats), tail(ftypes), tp_env, vt1, tenv, cons(seg, acc))
        })
    }
}

/// Compiles a typed Alien `match` pattern into native Lean pattern syntax and extends `vt` with bound vars. An
/// unvalidated (utd) scrutinee is matched on its stripped kind while variable binders keep the utd kind.
pub fn xal_typed_match_pat(pat: Val, expected_k: Val, vt: Val, tenv: Val, top_p: Val, is_last: Val) -> Val {
    xal_typed_match_pat_core(pat, xal_strip_utd(expected_k), expected_k, vt, tenv, top_p, is_last)
}

/// Is `pat` a literal match pattern (number, string, t/nil or a quoted datum)?
pub fn xal_literal_pat_p(pat: Val) -> Val {
    if pat.is_none() {
        true
    } else {
        if al_eq(pat, true) {
            true
        } else {
            if numberp(pat) {
                true
            } else {
                if stringp(pat) {
                    true
                } else {
                    (if pairp(pat) { xaln_tag_p(pat, sym("quote")) } else { None })
                }
            }
        }
    }
}

/// Pattern compiler behind xal-typed-match-pat: `expected-k` drives the structural checks, `bind-k` is the kind a
/// variable pattern binds (the possibly-unvalidated scrutinee kind).
pub fn xal_typed_match_pat_core(pat: Val, expected_k: Val, bind_k: Val, vt: Val, tenv: Val, top_p: Val, is_last: Val) -> Val {
    if (al_truthy(top_p) &&
        (al_eq(pat, sym("_")) ||
            (al_eq(pat, true) && pairp(expected_k) && al_truthy(xaln_tag_p(expected_k, sym("data")))))) {
        cons(true, vec!["_", vt])
    } else if (al_truthy(xal_utd_p(bind_k)) && al_truthy(xal_literal_pat_p(pat))) {
        cons(None, None)
    } else if pat.is_none() {
        if (expected_k == sym("bool")) {
            cons(true, vec!["false", vt])
        } else {
            cons(None, None)
        }
    } else if al_eq(pat, true) {
        if (expected_k == sym("bool")) {
            cons(true, vec!["true", vt])
        } else {
            cons(None, None)
        }
    } else if numberp(pat) {
        if (expected_k == sym("int")) {
            cons(true, vec![xal_lean_int(pat), vt])
        } else {
            cons(None, None)
        }
    } else if stringp(pat) {
        if (expected_k == sym("str")) {
            cons(true, vec![xal_lean_str(pat), vt])
        } else {
            cons(None, None)
        }
    } else if symbolp(pat) {
        let vmap = xal_tenv_vmap(tenv);
        if al_eq(pat, sym("_")) {
            cons(true, vec!["_", vt])
        } else if ((!vmap.is_none()) &&
            vmap.contains_key(pat) &&
            (al_at(vmap.get(pat), 2)).is_none() &&
            pairp(expected_k) &&
            al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
            al_eq(head(tail(expected_k)), al_at(vmap.get(pat), 0))) {
            let vi = vmap.get(pat);
            cons(true, vec![concat(".", xal_lean_variant_ident(al_at(vi, 1))), vt])
        } else {
            cons(true, vec![xal_lean_var(pat), xal_vt_put_var(vt, pat, bind_k)])
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        let args = tail(pat);
        let vmap = xal_tenv_vmap(tenv);
        let smap = xal_tenv_smap(tenv);
        if (al_eq(hd, sym("quote")) && (xal_proper_list_len(args) == 1)) {
            let q = head(args);
            if (q.is_none() && (expected_k == sym("bool"))) {
                cons(true, vec!["false", vt])
            } else if (al_eq(q, true) && (expected_k == sym("bool"))) {
                cons(true, vec!["true", vt])
            } else if (numberp(q) && (expected_k == sym("int"))) {
                cons(true, vec![xal_lean_int(q), vt])
            } else if (stringp(q) && (expected_k == sym("str"))) {
                cons(true, vec![xal_lean_str(q), vt])
            } else {
                cons(None, None)
            }
        } else if ((!vmap.is_none()) && vmap.contains_key(hd)) {
            let vi = vmap.get(hd);
            let tname = al_at(vi, 0);
            let vname = al_at(vi, 1);
            let fields = al_at(vi, 2);
            let ftypes = al_at(vi, 3);
            let tps = al_at(vi, 4);
            if (!(pairp(expected_k) &&
                al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
                al_eq(head(tail(expected_k)), tname) &&
                (xal_proper_list_len(args) == xal_proper_list_len(fields)))) {
                cons(None, None)
            } else {
                let tp_env = xal_make_tp_env(tps, xal_kind_targs(expected_k), HashMap::new());
                xal_let_ok_or(xal_fail_cons, (sinfo(xal_typed_match_subpats(args, ftypes, tp_env, vt, tenv, None)))(), {
                    let pstrs = al_at(sinfo, 0);
                    let vt1 = al_at(sinfo, 1);
                    let vn = xal_lean_variant_ident(vname);
                    let pstr = (if pstrs.is_none() { concat(".", vn) } else { concat(".", vn, " ", xal_join(pstrs, " ")) });
                    cons(true, vec![pstr, vt1])
                })
            }
        } else if (al_truthy(xal_utd_p(bind_k)) && (!smap.is_none()) && smap.contains_key(hd)) {
            cons(None, None)
        } else if ((!smap.is_none()) && smap.contains_key(hd) && al_truthy(al_at(smap.get(hd), 3))) {
            let srec = smap.get(hd);
            let fields = al_at(srec, 1);
            let ftypes = al_at(srec, 2);
            let tps = al_at(srec, 4);
            if (!(pairp(expected_k) &&
                al_truthy(xaln_tag_p(expected_k, sym("struct"))) &&
                al_eq(head(tail(expected_k)), hd) &&
                (xal_proper_list_len(args) == xal_proper_list_len(fields)))) {
                cons(None, None)
            } else {
                let tp_env = xal_make_tp_env(tps, xal_kind_targs(expected_k), HashMap::new());
                xal_let_ok_or(xal_fail_cons, (sinfo(xal_typed_match_subpats(args, ftypes, tp_env, vt, tenv, None)))(), {
                    let pstrs = al_at(sinfo, 0);
                    let vt1 = al_at(sinfo, 1);
                    cons(true, vec![concat("⟨", xal_join(pstrs, ", "), "⟩"), vt1])
                })
            }
        } else {
            cons(None, None)
        }
    } else {
        cons(None, None)
    }
}

/// Classifies a literal boolean pattern (`t`, `nil`, `'t`, `'nil`) for match exhaustiveness tracking.
pub fn xal_pat_bool_lit(pat: Val) -> Val {
    if pat.is_none() {
        sym("bool_false")
    } else if al_eq(pat, true) {
        sym("bool_true")
    } else if (pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        al_truthy(xaln_tag_p(pat, sym("quote"))) &&
        (xal_proper_list_len(pat) == 2)) {
        let q = head(tail(pat));
        if q.is_none() {
            sym("bool_false")
        } else if al_eq(q, true) {
            sym("bool_true")
        } else {
            None
        }
    } else {
        None
    }
}

/// Verifies that a typed `match` exhaustively covers its scrutinee (via wildcard, both bools, or all ADT variants).
pub fn xal_match_cov_complete_p(sk: Val, seen_ctors: Val, cov_wild: Val, tenv: Val) -> Val {
    if al_truthy(cov_wild) {
        true
    } else if al_eq(sk, sym("bool")) {
        (seen_ctors.contains_key(sym("bool_true")) && seen_ctors.contains_key(sym("bool_false")))
    } else if (pairp(sk) && al_truthy(xaln_tag_p(sk, sym("data")))) {
        let drec = xal_tenv_dmap(tenv).get(head(tail(sk)));
        (if (!drec.is_none()) { xal_all_variants_covered_p(al_at(drec, 1), seen_ctors) } else { None })
    } else {
        None
    }
}

/// True iff pattern `p` is catch-all-like (including inside `(or ...)` alternatives) for V-05 nested-payload checks.
pub fn xal_pat_wild_or_p(p: Val, tenv: Val) -> Val {
    if al_truthy(xal_pat_catch_all_like_p(p, tenv)) {
        true
    } else if (pairp(p) && al_truthy(xal_proper_list_p(p)) && al_truthy(xaln_tag_p(p, sym("or")))) {
        xal_pats_any_wild_or_p(tail(p), tenv)
    } else {
        None
    }
}

/// True iff any pattern in `ps` satisfies `xal-pat-wild-or-p`.
pub fn xal_pats_any_wild_or_p(ps: Val, tenv: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xal_pat_wild_or_p(head(ps), tenv)) {
        true
    } else {
        xal_pats_any_wild_or_p(tail(ps), tenv)
    }
}

/// True iff pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
pub fn xal_pat_ctor_refut_p(p: Val, tenv: Val) -> Val {
    let vmap = xal_tenv_vmap(tenv);
    let smap = xal_tenv_smap(tenv);
    if (symbolp(p) &&
        (!p.is_none()) &&
        (!vmap.is_none()) &&
        vmap.contains_key(p) &&
        (al_at(vmap.get(p), 2)).is_none()) {
        true
    } else if (pairp(p) && al_truthy(xal_proper_list_p(p)) && al_truthy(xaln_tag_p(p, sym("or")))) {
        xal_pats_any_ctor_refut_p(tail(p), tenv)
    } else if (pairp(p) &&
        al_truthy(xal_proper_list_p(p)) &&
        symbolp(head(p)) &&
        (((!vmap.is_none()) && vmap.contains_key(head(p))) ||
            ((!smap.is_none()) && smap.contains_key(head(p))))) {
        true
    } else {
        None
    }
}

/// True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
pub fn xal_pats_any_ctor_refut_p(ps: Val, tenv: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xal_pat_ctor_refut_p(head(ps), tenv)) {
        true
    } else {
        xal_pats_any_ctor_refut_p(tail(ps), tenv)
    }
}

/// Record `"C:idx"` keys in `marks` for every constructor field position holding a nested ADT/struct constructor pattern.
pub fn xal_pat_mark_nested_ctors(pat: Val, tenv: Val, marks: Val) -> Val {
    let vmap = xal_tenv_vmap(tenv);
    let smap = xal_tenv_smap(tenv);
    if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && al_truthy(xaln_tag_p(pat, sym("or")))) {
        xal_pat_mark_nested_or(tail(pat), tenv, marks)
    } else if (pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        (((!vmap.is_none()) && vmap.contains_key(head(pat))) ||
            ((!smap.is_none()) && smap.contains_key(head(pat))))) {
        xal_pat_mark_nested_args(head(pat).to_string(), tail(pat), 0, tenv, marks)
    } else {
        marks
    }
}

/// Fold `xal-pat-mark-nested-ctors` over `(or ...)` pattern alternatives.
pub fn xal_pat_mark_nested_or(ps: Val, tenv: Val, marks: Val) -> Val {
    if (!pairp(ps)) {
        marks
    } else {
        xal_pat_mark_nested_or(tail(ps), tenv, xal_pat_mark_nested_ctors(head(ps), tenv, marks))
    }
}

/// Walk constructor sub-patterns `args` at position `idx`, marking `"cname:idx"` when a sub-pattern refutes an ADT/struct.
pub fn xal_pat_mark_nested_args(cname: Val, args: Val, idx: Val, tenv: Val, marks: Val) -> Val {
    if (!pairp(args)) {
        marks
    } else {
        let a = head(args);
        let __th_1 = if al_truthy(xal_pat_ctor_refut_p(a, tenv)) {
            map_put(marks, concat(cname, concat(":", idx.to_string())), true)
        } else {
            marks
        };
        let __th_2 = xal_pat_mark_nested_ctors(a, tenv, __th_1);
        xal_pat_mark_nested_args(cname, tail(args), al_wrap((idx + 1)), tenv, __th_2)
    }
}

/// Return t iff `pat` places a catch-all-like sub-pattern at any marked `"C:idx"` nested ADT/struct field position.
pub fn xal_pat_hits_marked_wild_p(pat: Val, tenv: Val, marks: Val) -> Val {
    let vmap = xal_tenv_vmap(tenv);
    let smap = xal_tenv_smap(tenv);
    if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && al_truthy(xaln_tag_p(pat, sym("or")))) {
        xal_pats_any_marked_wild_p(tail(pat), tenv, marks)
    } else if (pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        (((!vmap.is_none()) && vmap.contains_key(head(pat))) ||
            ((!smap.is_none()) && smap.contains_key(head(pat))))) {
        xal_pat_args_marked_wild_p(head(pat).to_string(), tail(pat), 0, tenv, marks)
    } else {
        None
    }
}

/// True iff any alternative in `(or ...)` places a catch-all at a marked nested ADT/struct field position.
pub fn xal_pats_any_marked_wild_p(ps: Val, tenv: Val, marks: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xal_pat_hits_marked_wild_p(head(ps), tenv, marks)) {
        true
    } else {
        xal_pats_any_marked_wild_p(tail(ps), tenv, marks)
    }
}

/// Walk constructor sub-patterns `args`, returning t if position `idx` is marked and wild-like (or recursively inside).
pub fn xal_pat_args_marked_wild_p(cname: Val, args: Val, idx: Val, tenv: Val, marks: Val) -> Val {
    if (!pairp(args)) {
        None
    } else {
        let a = head(args);
        let k = concat(cname, concat(":", idx.to_string()));
        if (marks.contains_key(k) && al_truthy(xal_pat_wild_or_p(a, tenv))) {
            true
        } else if al_truthy(xal_pat_hits_marked_wild_p(a, tenv, marks)) {
            true
        } else {
            xal_pat_args_marked_wild_p(cname, tail(args), al_wrap((idx + 1)), tenv, marks)
        }
    }
}

/// Return t iff a match clause list has a catch-all arm (outer or nested) after a refutable nested ADT/struct pattern
/// over an unvalidated payload, which forged payloads can reach at runtime contrary to Lean's inductive model.
pub fn xal_match_has_unsafe_nested_catchall_p(clauses: Val, tenv: Val, marks: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let item = head(clauses);
        let cl = (if vecp(item) { al_at(item, 0) } else { item });
        let sr = xal_split_match_clause(cl);
        if ((al_at(sr, 0)).is_none() || (al_at(sr, 4)).is_none()) {
            None
        } else {
            let pat = al_at(sr, 1);
            let wild_p = xal_pat_wild_or_p(pat, tenv);
            if ((marks.len() > 0) && al_truthy(wild_p)) {
                true
            } else if ((marks.len() > 0) && al_truthy(xal_pat_hits_marked_wild_p(pat, tenv, marks))) {
                true
            } else {
                xal_match_has_unsafe_nested_catchall_p(tail(clauses), tenv, xal_pat_mark_nested_ctors(pat, tenv, marks))
            }
        }
    }
}

/// Resolve each constructor field type list under `tp-env` for eta-retyping compatibility checks.
pub fn xal_eta_field_kinds(ftypes: Val, tp_env: Val, tenv: Val, acc: Val) -> Val {
    if ftypes.is_none() {
        cons(true, reverse(acc))
    } else {
        let fk = xal_field_type_kind_in(head(ftypes), tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv));
        if fk.is_none() {
            cons(None, None)
        } else {
            xal_eta_field_kinds(tail(ftypes), tp_env, tenv, cons(fk, acc))
        }
    }
}

/// Check that every constructor sub-pattern is `_` or a variable symbol (no nested constructors/literals), returning
/// Lean binder identifiers (generating `__xal_rc<idx>` for `_`).
pub fn xal_eta_flat_binders(args: Val, idx: Val, vmap: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(acc))
    } else {
        let a = head(args);
        if al_eq(a, sym("_")) {
            xal_eta_flat_binders(tail(args), al_wrap((idx + 1)), vmap, cons(concat("__xal_rc", idx.to_string()), acc))
        } else if (symbolp(a) &&
            (!a.is_none()) &&
            (!(al_eq(a, true))) &&
            (!((!vmap.is_none()) && vmap.contains_key(a) && (al_at(vmap.get(a), 2)).is_none()))) {
            xal_eta_flat_binders(tail(args), al_wrap((idx + 1)), vmap, cons(xal_lean_var(a), acc))
        } else {
            cons(None, None)
        }
    }
}

/// When a type-changing ADT match arm `((C p1..pk) scrut)` returns the scrutinee directly (e.g. hygienic `let-result`
/// / `let-some`) and `C`'s field types are identical under both `bk` and `ret-k`, emit the eta-equivalent Lean
/// constructor arm `(cons pstr bstr)` (`| .C b0.. => (D.C b0.. : D T1..Tn)`) so Lean 4 typechecks the retyping.
pub fn xal_typed_match_ctor_eta(pat: Val, body: Val, scrut_str: Val, bk: Val, ret_k: Val, tenv: Val) -> Val {
    if (!(pairp(bk) &&
        al_truthy(xaln_tag_p(bk, sym("data"))) &&
        pairp(ret_k) &&
        al_truthy(xaln_tag_p(ret_k, sym("data"))) &&
        al_eq(head(tail(bk)), head(tail(ret_k))) &&
        (!(bk == ret_k)) &&
        pairp(body) &&
        tail(body).is_none() &&
        symbolp(head(body)) &&
        (xal_lean_var(head(body)) == scrut_str))) {
        None
    } else {
        let vmap = xal_tenv_vmap(tenv);
        let hd = (if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) { head(pat) } else { (if (symbolp(pat) && (!pat.is_none())) { pat } else { None }) });
        let args = (if pairp(pat) { tail(pat) } else { None });
        if (hd.is_none() || vmap.is_none() || (!vmap.contains_key(hd))) {
            None
        } else {
            let vi = vmap.get(hd);
            let tname = al_at(vi, 0);
            let vname = al_at(vi, 1);
            let fields = al_at(vi, 2);
            let ftypes = al_at(vi, 3);
            let tps = al_at(vi, 4);
            if (!(al_eq(tname, head(tail(bk))) && (xal_proper_list_len(args) == xal_proper_list_len(fields)))) {
                None
            } else {
                let tp_b = xal_make_tp_env(tps, xal_kind_targs(bk), HashMap::new());
                let tp_r = xal_make_tp_env(tps, xal_kind_targs(ret_k), HashMap::new());
                let fkb = xal_eta_field_kinds(ftypes, tp_b, tenv, None);
                let fkr = xal_eta_field_kinds(ftypes, tp_r, tenv, None);
                let bnds = xal_eta_flat_binders(args, 0, vmap, None);
                if (!(al_truthy(head(fkb)) &&
                    al_truthy(head(fkr)) &&
                    (tail(fkb) == tail(fkr)) &&
                    al_truthy(head(bnds)))) {
                    None
                } else {
                    let vn = xal_lean_variant_ident(vname);
                    let tn = xal_lean_type_ident(tname);
                    let cname = concat(tn, ".", vn);
                    let bs = tail(bnds);
                    let pstr = (if bs.is_none() { concat(".", vn) } else { concat(".", vn, " ", xal_join(bs, " ")) });
                    let app = (if bs.is_none() { cname } else { concat(cname, " ", xal_join(bs, " ")) });
                    let bstr = concat("(", app, " : ", xal_kind_lean_type(ret_k), ")");
                    cons(pstr, bstr)
                }
            }
        }
    }
}

/// Lowers the clauses a failed guarded arm continues with into the arms of a nested exhaustive Lean `match`; for an
/// ADT scrutinee without a fallback, earlier unguarded constructor arms they miss are re-added (unreachable at
/// runtime, they keep the nested match exhaustive). -> (cons kind arms) | (cons nil nil)
pub fn xal_typed_match_rem_arms(rem0: Val, bk: Val, seen_ung: Val, scrut_str: Val, sk: Val, vt: Val, tsigs: Val, tenv: Val, rk: Val) -> Val {
    let rem_cls = if (pairp(bk) &&
            al_eq(head(bk), sym("data")) &&
            (!(al_truthy(xal_clauses_have_fallback_p(rem0, tenv))))) {
        {
            let rct = xal_clauses_collect_top_ctors(rem0, tenv, HashMap::new());
            xal_append_fast(xal_filter_missing_unguarded(reverse(seen_ung), rct, None), rem0)
        }
    } else {
        rem0
    };
    xal_typed_match_clauses_with(rem_cls, scrut_str, sk, vt, tsigs, tenv, rk, None, HashMap::new(), None, None, HashMap::new(), None)
}

/// Lowers typed `match` arms (including `:when` guards and `or` patterns) into exhaustive Lean `match` clauses.
pub fn xal_typed_match_clauses_with(clauses: Val, scrut_str: Val, sk: Val, vt: Val, tsigs: Val, tenv: Val, ret_k: Val, acc: Val, seen_ctors: Val, seen_ung: Val, cov_wild: Val, syn_ctors: Val, syn_wild: Val) -> Val {
    let bk = xal_strip_utd(sk);
    if clauses.is_none() {
        if (ret_k.is_none() || (!(al_truthy(xal_match_cov_complete_p(bk, seen_ctors, cov_wild, tenv))))) {
            cons(None, None)
        } else {
            cons(ret_k, reverse(acc))
        }
    } else {
        let item = head(clauses);
        let cl = (if vecp(item) { al_at(item, 0) } else { item });
        let from_or = (if vecp(item) { al_at(item, 1) } else { None });
        let is_last = tail(clauses).is_none();
        let sr = xal_split_match_clause(cl);
        if ((al_at(sr, 0)).is_none() || (al_at(sr, 4)).is_none()) {
            cons(None, None)
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body = al_at(sr, 4);
            if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && al_truthy(xaln_tag_p(pat, sym("or")))) {
                if tail(pat).is_none() {
                    cons(None, None)
                } else {
                    xal_typed_match_clauses_with(if al_truthy(hasg) {
                        xal_match_expand_or_group_rev(reverse(tail(pat)), tail(cl), {
                            let g0 = xal_match_item_grp(item);
                            if g0.is_none() {
                                cons(sym("grp"), tail(clauses))
                            } else {
                                g0
                            }
                        }, tail(clauses))
                    } else {
                        xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(clauses))
                    }, scrut_str, sk, vt, tsigs, tenv, ret_k, acc, seen_ctors, seen_ung, cov_wild, syn_ctors, syn_wild)
                }
            } else {
                let is_or_t_else = (if al_truthy(from_or) { xal_pat_or_lit_t_p(pat) } else { None });
                if ((al_truthy(is_or_t_else) && pairp(bk) && al_truthy(xaln_tag_p(bk, sym("data")))) ||
                    (al_truthy(xal_utd_p(sk)) &&
                        pairp(bk) &&
                        (al_truthy(xaln_tag_p(bk, sym("data"))) || al_truthy(xaln_tag_p(bk, sym("struct")))) &&
                        al_truthy(xal_pat_catch_all_like_p(pat, tenv)))) {
                    cons(None, None)
                } else {
                    xal_let_ok_or(xal_fail_cons, (pinfo(xal_typed_match_pat(pat, sk, vt, tenv, (!al_truthy(from_or)), is_last)))(), {
                        let pstr = al_at(pinfo, 0);
                        let vt1 = al_at(pinfo, 1);
                        let irref = (if al_truthy(is_or_t_else) { None } else { xal_pat_irrefutable_p(pat, tenv) });
                        if hasg.is_none() {
                            let eta = xal_typed_match_ctor_eta(pat, body, scrut_str, bk, ret_k, tenv);
                            let pstr_use = (if eta.is_none() { pstr } else { head(eta) });
                            let br = if eta.is_none() {
                                xal_typed_progn(body, vt1, tsigs, tenv, ret_k)
                            } else {
                                cons(ret_k, tail(eta))
                            };
                            let jk = (if br.is_none() { None } else { (if ret_k.is_none() { head(br) } else { xal_kind_join(ret_k, head(br)) }) });
                            if jk.is_none() {
                                cons(None, None)
                            } else {
                                let rk = jk;
                                let arm = concat("| ", pstr_use, " => ", tail(br));
                                let is_wild_cov = if al_truthy(irref) {
                                    irref
                                } else {
                                    ((!al_truthy(from_or)) && (al_eq(pat, true) && (pairp(bk) && al_eq(head(bk), sym("data")))))
                                };
                                let cv = (if al_eq(bk, sym("bool")) { xal_pat_bool_lit(pat) } else { (if (al_eq(pat, true) && pairp(bk) && al_eq(head(bk), sym("data"))) { None } else { xal_pat_top_ctor_covered(pat, tenv) }) });
                                let sc2 = (if cv.is_none() { seen_ctors } else { map_put(seen_ctors, cv, true) });
                                let syc2 = (if cv.is_none() { syn_ctors } else { map_put(syn_ctors, cv, true) });
                                let su2 = (if cv.is_none() { seen_ung } else { cons(cons(cv, item), seen_ung) });
                                xal_typed_match_clauses_with(tail(clauses), scrut_str, sk, vt, tsigs, tenv, rk, cons(arm, acc), sc2, su2, (if al_truthy(cov_wild) { cov_wild } else { is_wild_cov }), syc2, (if al_truthy(syn_wild) { syn_wild } else { is_wild_cov }))
                            }
                        } else {
                            let gr = xal_typed_expr(guard, vt1, tsigs, tenv, true, sym("bool"));
                            let vt_body = xal_vt_add_nz_from_pred(guard, vt1);
                            let br = xal_typed_progn(body, vt_body, tsigs, tenv, ret_k);
                            let jk = (if br.is_none() { None } else { (if ret_k.is_none() { head(br) } else { xal_kind_join(ret_k, head(br)) }) });
                            if ((!al_truthy(xal_boolish_p(gr))) || jk.is_none()) {
                                cons(None, None)
                            } else {
                                let rk = jk;
                                let grp = xal_match_item_grp(item);
                                let rem0 = (if grp.is_none() { tail(clauses) } else { tail(grp) });
                                if rem0.is_none() {
                                    cons(None, None)
                                } else {
                                    let vt_rem = (if al_truthy(irref) { xal_vt_add_nz_from_pred(vec![sym("not"), guard], vt) } else { vt });
                                    let rcr0 = xal_typed_match_rem_arms(rem0, bk, seen_ung, scrut_str, sk, vt_rem, tsigs, tenv, rk);
                                    if head(rcr0).is_none() {
                                        cons(None, None)
                                    } else {
                                        let rcr = tail(rcr0);
                                        let rem_str = concat("(match ", scrut_str, " with ", xal_join(rcr, " "), ")");
                                        let garm = concat("| ", pstr, " => (if _h_wg : ", tail(gr), " then ", tail(br), " else ", rem_str, ")");
                                        let cv = (if al_eq(bk, sym("bool")) { xal_pat_bool_lit(pat) } else { (if (al_eq(pat, true) && pairp(bk) && al_eq(head(bk), sym("data"))) { None } else { xal_pat_top_ctor_covered(pat, tenv) }) });
                                        let syc2 = (if cv.is_none() { syn_ctors } else { map_put(syn_ctors, cv, true) });
                                        let is_wild_syn = if al_truthy(irref) {
                                            irref
                                        } else {
                                            ((!al_truthy(from_or)) && (al_eq(pat, true) && (pairp(bk) && al_eq(head(bk), sym("data")))))
                                        };
                                        let all_syn = xal_match_cov_complete_p(bk, syc2, (if al_truthy(syn_wild) { syn_wild } else { is_wild_syn }), tenv);
                                        let pcr0 = if (al_truthy(all_syn) || grp.is_none()) {
                                            rcr0
                                        } else {
                                            xal_typed_match_rem_arms(tail(clauses), bk, seen_ung, scrut_str, sk, vt, tsigs, tenv, head(rcr0))
                                        };
                                        let kres = (if head(pcr0).is_none() { None } else { xal_kind_join(head(rcr0), head(pcr0)) });
                                        if kres.is_none() {
                                            cons(None, None)
                                        } else if al_truthy(all_syn) {
                                            cons(kres, reverse(cons(garm, acc)))
                                        } else {
                                            let pat_str = if grp.is_none() {
                                                rem_str
                                            } else {
                                                concat("(match ", scrut_str, " with ", xal_join(tail(pcr0), " "), ")")
                                            };
                                            cons(kres, reverse(cons(concat("| _ => ", pat_str), cons(garm, acc))))
                                        }
                                    }
                                }
                            }
                        }
                    })
                }
            }
        }
    }
}

/// Translates a typed `match` expression into Lean `match`, binding non-symbol scrutinees once in `__xal_tm`.
pub fn xal_typed_match(scrut: Val, clauses: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let rs = xal_typed_expr(scrut, vt, tsigs, tenv, None, None);
        if rs.is_none() {
            None
        } else {
            let sstr = tail(rs);
            let use_let = (!symbolp(scrut));
            let sc_id = (if al_truthy(use_let) { "__xal_tm" } else { sstr });
            let tcls = xal_tag_match_clauses(clauses, None, None);
            let cr = if al_truthy(xal_match_has_unsafe_nested_catchall_p(tcls, tenv, HashMap::new())) {
                cons(None, None)
            } else {
                xal_typed_match_clauses_with(tcls, sc_id, head(rs), vt, tsigs, tenv, expected_k, None, HashMap::new(), None, None, HashMap::new(), None)
            };
            if head(cr).is_none() {
                None
            } else if al_truthy(use_let) {
                cons(
                    head(cr),
                    concat("(let __xal_tm := ", sstr, "; (match __xal_tm with ", xal_join(tail(cr), " "), "))")
                )
            } else {
                cons(head(cr), concat("(match ", sstr, " with ", xal_join(tail(cr), " "), ")"))
            }
        }
    }
}

/// Identifies typed packed-vector kinds whose `(len v)` lowers to `Int.ofNat v.length`.
pub fn xal_typed_vec_len_kind_p(k: Val) -> Val {
    (
        al_eq(k, sym("i64vec")) ||
        (
            al_eq(k, sym("f64vec")) ||
            (al_eq(k, sym("f32vec")) || (al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec"))))
        )
    )
}

/// Translates an f32 operation's input, rounding integers to f32 before widening for the typed model.
pub fn xal_typed_as_float(expr: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    let r = xal_typed_expr(expr, vt, tsigs, tenv, None, sym("float"));
    if r.is_none() {
        None
    } else if al_truthy(xaln_tag_p(r, sym("float"))) {
        tail(r)
    } else if al_truthy(xaln_tag_p(r, sym("int"))) {
        concat("(aIntToF32Float ", tail(r), ")")
    } else {
        None
    }
}

/// Translates literal `f32-vec-from-list` elements into Lean `Float` expressions rounded via `aF32Cast`.
pub fn xal_typed_float_list(xs: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let s = xal_typed_as_float(head(xs), vt, tsigs, tenv);
        if s.is_none() {
            cons(None, None)
        } else {
            xal_typed_float_list(tail(xs), vt, tsigs, tenv, cons(concat("(aF32Cast ", s, ")"), acc))
        }
    }
}

/// Translates literal `i32`/`u8`-vec-from-list elements into Lean `Int` terms optionally wrapped with a range helper.
pub fn xal_typed_int_list(xs: Val, vt: Val, tsigs: Val, tenv: Val, wrap_fn: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let r = xal_typed_expr(head(xs), vt, tsigs, tenv, None, sym("int"));
        if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
            cons(None, None)
        } else {
            xal_typed_int_list(tail(xs), vt, tsigs, tenv, wrap_fn, cons((if wrap_fn.is_none() { tail(r) } else { concat("(", wrap_fn, " ", tail(r), ")") }), acc))
        }
    }
}

/// Detects calls to typed user functions inside `and`/`or` tails so short-circuiting uses dependent `if _h :`.
pub fn xal_expr_has_tsigs_call_p(work: Val, tsigs: Val) -> Val {
    if work.is_none() {
        None
    } else {
        let e = head(work);
        let rem = tail(work);
        if vecp(e) {
            xal_expr_has_tsigs_call_p(rem, tsigs)
        } else if (!pairp(e)) {
            xal_expr_has_tsigs_call_p(rem, tsigs)
        } else {
            let hd = head(e);
            if (symbolp(hd) && al_eq(hd, sym("quote"))) {
                xal_expr_has_tsigs_call_p(rem, tsigs)
            } else if (symbolp(hd) && tsigs.contains_key(hd)) {
                true
            } else {
                let next = (if al_truthy(xal_proper_list_p(e)) { xal_rev_append(e, rem) } else { rem });
                xal_expr_has_tsigs_call_p(next, tsigs)
            }
        }
    }
}

/// Emits short-circuiting `and` via nested dependent `if _h :` expressions so later clauses receive earlier refinements.
pub fn xal_typed_and_dep(args: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if args.is_none() {
        cons(sym("bool"), "true")
    } else if tail(args).is_none() {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
        if al_truthy(xal_boolish_p(r)) {
            r
        } else {
            None
        }
    } else {
        let r1 = xal_typed_expr(head(args), vt, tsigs, tenv, true, sym("bool"));
        if (!al_truthy(xal_boolish_p(r1))) {
            None
        } else {
            let vt1 = xal_vt_add_nz_from_pred(head(args), vt);
            let r2 = xal_typed_and_dep(tail(args), vt1, tsigs, tenv);
            if r2.is_none() {
                None
            } else {
                cons(head(r2), concat("(if _h : ", tail(r1), " then ", tail(r2), " else false)"))
            }
        }
    }
}

/// Emits short-circuiting `or` via nested dependent `if _h :` expressions, refining later clauses with negated tests.
pub fn xal_typed_or_dep(args: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if args.is_none() {
        cons(sym("bool"), "false")
    } else if tail(args).is_none() {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
        if al_truthy(xal_boolish_p(r)) {
            r
        } else {
            None
        }
    } else {
        let r1 = xal_typed_expr(head(args), vt, tsigs, tenv, true, sym("bool"));
        if (!al_truthy(xal_boolish_p(r1))) {
            None
        } else {
            let vt1 = xal_vt_add_nz_from_pred(vec![sym("not"), head(args)], vt);
            let r2 = xal_typed_or_dep(tail(args), vt1, tsigs, tenv);
            if r2.is_none() {
                None
            } else {
                cons(
                    xal_andor_kind(sym("or"), vec![head(r1), head(r2)]),
                    concat("(if _h : ", tail(r1), " then true else ", tail(r2), ")")
                )
            }
        }
    }
}

/// Rebinds parallel `let` variables from temporary `__xal_pb_N` names after all initializers have been evaluated.
pub fn xal_emit_par_let_rebinds(pnames: Val, tnames: Val, bstr: Val) -> Val {
    if pnames.is_none() {
        bstr
    } else {
        concat("(let ", head(pnames), " := ", head(tnames), "; ", xal_emit_par_let_rebinds(tail(pnames), tail(tnames), bstr), ")")
    }
}

/// Evaluates parallel `let` initializers into sequential `__xal_pb_N` temps to preserve non-recursive scoping in Lean.
pub fn xal_emit_par_let_temps(pnames: Val, vstrs: Val, bstr: Val, idx: Val, tnames: Val) -> Val {
    if vstrs.is_none() {
        xal_emit_par_let_rebinds(pnames, reverse(tnames), bstr)
    } else {
        let tn = concat("__xal_pb_", idx.to_string());
        concat("(let ", tn, " := ", head(vstrs), "; ", xal_emit_par_let_temps(pnames, tail(vstrs), bstr, al_wrap((idx + 1)), cons(tn, tnames)), ")")
    }
}

/// Translates an expression into native Lean typed syntax and taints untrusted `bool` results into `'tbool`.
pub fn xal_typed_expr(expr: Val, vt: Val, tsigs: Val, tenv: Val, prop_ctx: Val, expected_k: Val) -> Val {
    xal_taint_result(expr, tsigs, xal_typed_expr_core(expr, vt, tsigs, tenv, prop_ctx, xal_strip_utd(expected_k)))
}

/// Core native typed translator lowering scalars, structs, ADTs, typed vectors, and control flow to Lean terms.
pub fn xal_typed_expr_core(expr: Val, vt: Val, tsigs: Val, tenv: Val, prop_ctx: Val, expected_k: Val) -> Val {
    if numberp(expr) {
        cons(sym("int"), xal_lean_int(expr))
    } else if al_eq(expr, true) {
        cons(sym("bool"), "true")
    } else if expr.is_none() {
        cons(sym("bool"), "false")
    } else if stringp(expr) {
        cons(sym("str"), xal_lean_str(expr))
    } else if symbolp(expr) {
        let k = vt.get(expr);
        if (!k.is_none()) {
            cons(k, xal_lean_var(expr))
        } else {
            let vmap = xal_tenv_vmap(tenv);
            if ((!vmap.is_none()) && vmap.contains_key(expr) && (al_at(vmap.get(expr), 2)).is_none()) {
                let vi = vmap.get(expr);
                let tname = al_at(vi, 0);
                let vname = al_at(vi, 1);
                let tps = al_at(vi, 4);
                let cname = concat(xal_lean_type_ident(tname), ".", xal_lean_variant_ident(vname));
                if tps.is_none() {
                    cons(vec![sym("data"), tname, None], cname)
                } else if (pairp(expected_k) &&
                    al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
                    al_eq(head(tail(expected_k)), tname)) {
                    cons(expected_k, concat("(", cname, " : ", xal_kind_lean_type(expected_k), ")"))
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        None
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let len_2 = xal_proper_list_len(args);
        let aop = xal_typed_arith_op(hd);
        let fxop = xal_fx_bin_int_fn(hd);
        let cop = xal_typed_cmp_op(hd);
        let vmap = xal_tenv_vmap(tenv);
        let sop = xal_tenv_sop(tenv);
        let smap = xal_tenv_smap(tenv);
        let dmap = xal_tenv_dmap(tenv);
        if (!aop.is_none()) {
            if ((aop == "Int.fdiv") || (aop == "Int.fmod")) {
                if ((!(len_2 == 2)) || (!(al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, None))))) {
                    None
                } else {
                    xal_let_ok_nil((ir(xal_int_args_typed(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
                }
            } else if (len_2 == 0) {
                if (aop == "+") {
                    cons(sym("int"), "0")
                } else if (aop == "*") {
                    cons(sym("int"), "1")
                } else {
                    None
                }
            } else if (len_2 == 1) {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int"))) || al_truthy(xal_utd_int_p(head(r)))))) {
                    None
                } else if (aop == "-") {
                    cons(sym("int"), concat("(0 - ", tail(r), ")"))
                } else {
                    r
                }
            } else {
                xal_let_ok_nil((ir(xal_int_args_typed(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
            }
        } else if (!fxop.is_none()) {
            if (!(al_truthy(xal_fix61_expr_list_p(args, vt)))) {
                None
            } else if (al_eq(hd, sym("fx-")) && (len_2 == 1)) {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
                    None
                } else {
                    cons(sym("int"), concat("(aFxSubInt 0 ", tail(r), ")"))
                }
            } else if ((al_eq(hd, sym("fx+")) || al_eq(hd, sym("fx*"))) && (len_2 == 1)) {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
                    None
                } else {
                    cons(sym("int"), concat("(aFxWrap ", tail(r), ")"))
                }
            } else if al_truthy(xal_fx_div_op_p(hd)) {
                if ((!(len_2 == 2)) || (!(al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, true))))) {
                    None
                } else {
                    xal_let_ok_nil((rs(xal_typed_expr_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
                }
            } else if al_truthy((if al_truthy(xal_int_bin_only_op_p(hd)) { (len_2 == 2) } else { (len_2 >= 2) })) {
                xal_let_ok_nil((rs(xal_typed_expr_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            } else {
                None
            }
        } else if (!cop.is_none()) {
            if ((!(len_2 == 2)) ||
                (al_truthy(xal_fx_cmp_op_p(hd)) && (!(al_truthy(xal_fix61_expr_list_p(args, vt)))))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None);
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, None);
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(xal_int_operand_pair_ok_p(head(r0), head(r1), xal_fx_cmp_op_p(hd)))) {
                    let is_fx = xal_fx_cmp_op_p(hd);
                    let s0 = (if al_truthy(is_fx) { concat("(aFxWrap ", tail(r0), ")") } else { tail(r0) });
                    let s1 = (if al_truthy(is_fx) { concat("(aFxWrap ", tail(r1), ")") } else { tail(r1) });
                    let cmp = concat(s0, " ", cop, " ", s1);
                    cons(sym("bool"), (if al_truthy(prop_ctx) { cmp } else { concat("(decide (", cmp, "))") }))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("eq")) || al_eq(hd, sym("equal"))) {
            if (!(len_2 == 2)) {
                None
            } else {
                let r0a = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None);
                let r1 = if (!r0a.is_none()) {
                    xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, head(r0a))
                } else {
                    xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, None)
                };
                let r0 = if (r0a.is_none() && (!r1.is_none())) {
                    xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, head(r1))
                } else {
                    r0a
                };
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (head(r0) == head(r1)) &&
                    al_truthy(xal_comparison_kind_p(hd, head(r0), tenv))) {
                    let cmp = concat(tail(r0), " = ", tail(r1));
                    cons(sym("bool"), (if al_truthy(prop_ctx) { cmp } else { concat("(decide (", cmp, "))") }))
                } else {
                    None
                }
            }
        } else if al_eq(hd, sym("not")) {
            if (!(len_2 == 1)) {
                None
            } else {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
                if al_truthy(xal_boolish_p(r)) {
                    cons(sym("bool"), concat("(!", tail(r), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-len")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i64vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i64vec")))) {
                cons(sym("int"), concat("(aI64VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i64-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-make"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("int"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("i64vec"), concat("(aI64VecMakeTyped ", tail(r0), " ", tail(r1), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-ref"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i64vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("int"), concat("(aI64VecRefTyped ", tail(r0), " ", tail(r1), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i64vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                let r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("i64vec"), concat("(aI64VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-sum")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i64vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i64vec")))) {
                cons(sym("int"), concat("(aSumInts ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("f32-vec-len")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("f32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("f32vec")))) {
                cons(sym("int"), concat("(aF32VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("f32-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-make"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int"));
                let s1 = xal_typed_as_float(nth(1, args), vt, tsigs, tenv);
                if ((!r0.is_none()) && al_truthy(xaln_tag_p(r0, sym("int"))) && (!s1.is_none())) {
                    cons(sym("f32vec"), concat("(aF32VecMakeTyped ", tail(r0), " ", s1, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(fr(xal_typed_float_list(lr, vt, tsigs, tenv, None))), cons(sym("f32vec"), concat("[", xal_join(fr, ", "), "]")))
            }
        } else if (al_eq(hd, sym("f32-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                let s2 = xal_typed_as_float(nth(2, args), vt, tsigs, tenv);
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!s2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("f32vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("f32vec"), concat("(aF32VecSetTyped ", tail(r0), " ", tail(r1), " ", s2, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-add")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-add"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-scale")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-scale"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec"));
                let s1 = xal_typed_as_float(nth(1, args), vt, tsigs, tenv);
                if ((!r0.is_none()) && al_truthy(xaln_tag_p(r0, sym("f32vec"))) && (!s1.is_none())) {
                    cons(sym("f32vec"), concat("(aF32VecScaleTyped ", tail(r0), " ", s1, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-dot")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-dot"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-sum")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("f32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("f32vec")))) {
                cons(sym("float"), concat("(aF32VecSumTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i32-vec-len")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i32vec")))) {
                cons(sym("int"), concat("(aI32VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i32-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-make"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_typed_int_list(lr, vt, tsigs, tenv, "aI32Wrap", None))), cons(sym("i32vec"), concat("[", xal_join(ir, ", "), "]")))
            }
        } else if (al_eq(hd, sym("i32-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                let r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i32vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("i32vec"), concat("(aI32VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i32-vec-add")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-add"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-dot")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-dot"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-sum")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i32vec")))) {
                cons(sym("int"), concat("(aSumInts ((", tail(r), ").map aI32Wrap))"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("u8-vec-len")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("u8vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("u8vec")))) {
                cons(sym("int"), concat("(aU8VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("u8-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-make"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ")
            }
        } else if (al_eq(hd, sym("u8-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_typed_int_list(lr, vt, tsigs, tenv, "aU8Wrap", None))), cons(sym("u8vec"), concat("[", xal_join(ir, ", "), "]")))
            }
        } else if (al_eq(hd, sym("u8-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ")
            }
        } else if (al_eq(hd, sym("u8-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                let r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("u8vec"), concat("(aU8VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("u8-vec-find")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-find"), args, vt)))) {
                None
            } else {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec"));
                let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"));
                let r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("int"), concat("(aU8VecFindTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("u8-vec-sum")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("u8vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("u8vec")))) {
                cons(sym("int"), concat("(aSumInts ((", tail(r), ").map aU8Wrap))"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("null")) && (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None);
            if ((!r.is_none()) && al_truthy(xal_list_kind_p(head(r)))) {
                let em = concat("(", tail(r), ").isEmpty");
                cons(sym("bool"), (if al_truthy(prop_ctx) { concat(em, " = true") } else { em }))
            } else {
                None
            }
        } else if ((al_eq(hd, sym("length")) || al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))) &&
            (len_2 == 1)) {
            let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None);
            if r.is_none() {
                None
            } else if (al_truthy(xaln_tag_p(r, sym("str"))) &&
                (al_eq(hd, sym("len")) || al_eq(hd, sym("string-length")))) {
                cons(sym("int"), concat("(Int.ofNat (", tail(r), ").utf8ByteSize)"))
            } else if (((al_eq(hd, sym("length")) || al_eq(hd, sym("len"))) && al_truthy(xal_list_kind_p(head(r)))) ||
                (al_eq(hd, sym("len")) && al_truthy(xal_typed_vec_len_kind_p(head(r))))) {
                cons(sym("int"), concat("(Int.ofNat (", tail(r), ").length)"))
            } else {
                None
            }
        } else if al_eq(hd, sym("and")) {
            if (len_2 == 0) {
                cons(sym("bool"), "true")
            } else if (len_2 == 1) {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
                if al_truthy(xal_boolish_p(r)) {
                    r
                } else {
                    None
                }
            } else if al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)) {
                xal_typed_and_dep(args, vt, tsigs, tenv)
            } else {
                let ro = xal_typed_bool_operands(args, vt, tsigs, tenv, None, None);
                if head(ro).is_none() {
                    None
                } else {
                    cons(
                        xal_andor_kind(sym("and"), al_at(tail(ro), 0)),
                        xal_fold_infix("&&", tail(al_at(tail(ro), 1)), head(al_at(tail(ro), 1)))
                    )
                }
            }
        } else if al_eq(hd, sym("or")) {
            if (len_2 == 0) {
                cons(sym("bool"), "false")
            } else if (len_2 == 1) {
                let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"));
                if al_truthy(xal_boolish_p(r)) {
                    r
                } else {
                    None
                }
            } else if al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)) {
                xal_typed_or_dep(args, vt, tsigs, tenv)
            } else {
                let ro = xal_typed_bool_operands(args, vt, tsigs, tenv, None, None);
                if head(ro).is_none() {
                    None
                } else {
                    cons(
                        xal_andor_kind(sym("or"), al_at(tail(ro), 0)),
                        xal_fold_infix("||", tail(al_at(tail(ro), 1)), head(al_at(tail(ro), 1)))
                    )
                }
            }
        } else if (al_eq(hd, sym("if")) && (len_2 == 3)) {
            let cond_e = nth(0, args);
            let rc = xal_typed_expr(cond_e, vt, tsigs, tenv, true, sym("bool"));
            let vt_t = xal_vt_add_nz_from_pred(cond_e, vt);
            let vt_f = xal_vt_add_nz_from_pred(vec![sym("not"), cond_e], vt);
            let rt0 = xal_typed_expr(nth(1, args), vt_t, tsigs, tenv, None, expected_k);
            let exp_b = (if (!expected_k.is_none()) { expected_k } else { (if rt0.is_none() { None } else { head(rt0) }) });
            let rf = xal_typed_expr(nth(2, args), vt_f, tsigs, tenv, None, exp_b);
            let rt = if (rt0.is_none() && (!rf.is_none()) && expected_k.is_none()) {
                xal_typed_expr(nth(1, args), vt_t, tsigs, tenv, None, head(rf))
            } else {
                rt0
            };
            if ((!rc.is_none()) &&
                (!rt.is_none()) &&
                (!rf.is_none()) &&
                al_truthy(xal_boolish_p(rc)) &&
                (!(xal_kind_join(head(rt), head(rf))).is_none())) {
                cons(
                    xal_kind_join(head(rt), head(rf)),
                    concat("(if _h : ", tail(rc), " then ", tail(rt), " else ", tail(rf), ")")
                )
            } else {
                None
            }
        } else if (al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena"))) {
            xal_typed_progn(args, vt, tsigs, tenv, expected_k)
        } else if al_eq(hd, sym("cond")) {
            xal_typed_cond(args, vt, tsigs, tenv, expected_k)
        } else if (al_eq(hd, sym("match")) && (len_2 >= 2)) {
            xal_typed_match(head(args), tail(args), vt, tsigs, tenv, expected_k)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
            (len_2 >= 2) &&
            al_truthy(xal_proper_list_p(head(args)))) {
            let seq_p = al_eq(hd, sym("let*"));
            xal_let_ok_nil((info(xal_typed_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), {
                let pnames = al_at(info, 0);
                let vstrs = al_at(info, 1);
                let vt2 = al_at(info, 2);
                let rbody = xal_typed_progn(tail(args), vt2, tsigs, tenv, expected_k);
                if rbody.is_none() {
                    None
                } else if (al_truthy(seq_p) || pnames.is_none() || tail(pnames).is_none()) {
                    cons(head(rbody), xal_typed_let_star_emit(pnames, vstrs, tail(rbody)))
                } else {
                    cons(head(rbody), xal_emit_par_let_temps(pnames, vstrs, tail(rbody), 0, None))
                }
            })
        } else if ((!vmap.is_none()) && vmap.contains_key(hd)) {
            let vi = vmap.get(hd);
            let tname = al_at(vi, 0);
            let vname = al_at(vi, 1);
            let ftypes = al_at(vi, 3);
            let tps = al_at(vi, 4);
            let cname = concat(xal_lean_type_ident(tname), ".", xal_lean_variant_ident(vname));
            if (!(len_2 == xal_proper_list_len(ftypes))) {
                None
            } else if tps.is_none() {
                let fkinds = xal_field_kinds_list(ftypes, smap, dmap, None);
                xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                    vec![sym("data"), tname, None],
                    (if astrs.is_none() { cname } else { concat("(", cname, " ", xal_join(astrs, " "), ")") })
                ))
            } else {
                let exp_targs = if (pairp(expected_k) &&
                        al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
                        al_eq(head(tail(expected_k)), tname)) {
                    xal_kind_targs(expected_k)
                } else {
                    None
                };
                if (!exp_targs.is_none()) {
                    let tp_env = xal_make_tp_env(tps, exp_targs, HashMap::new());
                    let fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None);
                    xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), {
                        let app = (if astrs.is_none() { cname } else { concat(cname, " ", xal_join(astrs, " ")) });
                        cons(expected_k, concat("(", app, " : ", xal_kind_lean_type(expected_k), ")"))
                    })
                } else {
                    let ir = xal_typed_infer_ctor_args(args, ftypes, tps, HashMap::new(), vt, tsigs, tenv, None);
                    if head(ir).is_none() {
                        None
                    } else {
                        let tp_env = head(tail(ir));
                        let astrs = tail(tail(ir));
                        xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), {
                            let rk = vec![sym("data"), tname, tr];
                            let app = (if astrs.is_none() { cname } else { concat(cname, " ", xal_join(astrs, " ")) });
                            cons(rk, concat("(", app, " : ", xal_kind_lean_type(rk), ")"))
                        })
                    }
                }
            }
        } else if ((!sop.is_none()) && sop.contains_key(hd)) {
            let opinfo = sop.get(hd);
            let okind = al_at(opinfo, 0);
            let sn = al_at(opinfo, 1);
            let tps = al_at(opinfo, 4);
            if al_eq(okind, sym("make")) {
                let ftypes = al_at(opinfo, 3);
                let mkname = concat(xal_lean_type_ident(sn), ".mk");
                if (!(len_2 == xal_proper_list_len(ftypes))) {
                    None
                } else if tps.is_none() {
                    let fkinds = xal_field_kinds_list(ftypes, smap, dmap, None);
                    xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                        vec![sym("struct"), sn, None],
                        (if astrs.is_none() { mkname } else { concat("(", mkname, " ", xal_join(astrs, " "), ")") })
                    ))
                } else {
                    let exp_targs = if (pairp(expected_k) &&
                            al_truthy(xaln_tag_p(expected_k, sym("struct"))) &&
                            al_eq(head(tail(expected_k)), sn)) {
                        xal_kind_targs(expected_k)
                    } else {
                        None
                    };
                    if (!exp_targs.is_none()) {
                        let tp_env = xal_make_tp_env(tps, exp_targs, HashMap::new());
                        let fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None);
                        xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), {
                            let app = (if astrs.is_none() { mkname } else { concat(mkname, " ", xal_join(astrs, " ")) });
                            cons(expected_k, concat("(", app, " : ", xal_kind_lean_type(expected_k), ")"))
                        })
                    } else {
                        let ir = xal_typed_infer_ctor_args(args, ftypes, tps, HashMap::new(), vt, tsigs, tenv, None);
                        if head(ir).is_none() {
                            None
                        } else {
                            let tp_env = head(tail(ir));
                            let astrs = tail(tail(ir));
                            xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), {
                                let rk = vec![sym("struct"), sn, tr];
                                let app = (if astrs.is_none() { mkname } else { concat(mkname, " ", xal_join(astrs, " ")) });
                                cons(rk, concat("(", app, " : ", xal_kind_lean_type(rk), ")"))
                            })
                        }
                    }
                }
            } else if (al_eq(okind, sym("get")) && (len_2 == 1)) {
                let r0 = xal_typed_expr(head(args), vt, tsigs, tenv, None, None);
                if (r0.is_none() ||
                    (!pairp(xal_strip_utd(head(r0)))) ||
                    (!(al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct"))))) ||
                    (!(al_eq(head(tail(xal_strip_utd(head(r0)))), sn)))) {
                    None
                } else {
                    let tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), HashMap::new());
                    let fk0 = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap);
                    let fk = (if tps.is_none() { fk0 } else { xal_utd_kind(fk0) });
                    cons(fk, concat(tail(r0), ".", xal_lean_ident(al_at(opinfo, 2))))
                }
            } else if (al_eq(okind, sym("set")) && (len_2 == 2)) {
                let r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None);
                if (r0.is_none() ||
                    (!pairp(xal_strip_utd(head(r0)))) ||
                    (!(al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct"))))) ||
                    (!(al_eq(head(tail(xal_strip_utd(head(r0)))), sn)))) {
                    None
                } else {
                    let tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), HashMap::new());
                    let fk = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap);
                    let r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, fk);
                    if ((!r1.is_none()) && al_truthy(xal_kind_boundary_ok_p(head(r1), fk, true))) {
                        cons(
                            xal_strip_utd(head(r0)),
                            concat("{ ", tail(r0), " with ", xal_lean_ident(al_at(opinfo, 2)), " := ", tail(r1), " }")
                        )
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else if tsigs.contains_key(hd) {
            let sig = tsigs.get(hd);
            let rk = head(sig);
            let pks = tail(sig);
            xal_let_ok_nil((ra(xal_typed_call_args(args, pks, vt, tsigs, tenv, None)))(), {
                let cname = concat(xal_lean_ident(hd), "_typed");
                let astrs = ra;
                cons(rk, (if astrs.is_none() { cname } else { concat("(", cname, " ", xal_join(astrs, " "), ")") }))
            })
        } else {
            None
        }
    }
}

/// Contract Prop / Term Translator for <name>_spec theorem emission
/// Maps integer arithmetic operators in contract clauses to Lean infix operators or `Int.fdiv`/`Int.fmod`.
pub fn xal_contract_arith_op(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("+") {
        "+"
    } else if __xar_case_k == sym("-") {
        "-"
    } else if __xar_case_k == sym("*") {
        "*"
    } else if __xar_case_k == sym("/") {
        "Int.fdiv"
    } else if __xar_case_k == sym("mod") {
        "Int.fmod"
    } else {
        None
    }
}

/// Runtime `equal` compares maps order-insensitively and floats numerically, but Lean's derived structural `=` does not.
/// A typed `equal` may therefore be emitted as `=` only when the compared kind contains no AVal / float / generic
/// payload (those compare through aEqual/aValEq in the untyped path instead).
/// Checks whether a type expression contains no `AVal`, float, or generic payload so Lean `=` matches runtime `equal`.
pub fn xal_type_avalfree_p_with(ty: Val, tpset: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if (depth <= 0) {
        None
    } else if ty.is_none() {
        None
    } else if symbolp(ty) {
        if ((!tpset.is_none()) && (!(member(ty, tpset)).is_none())) {
            None
        } else {
            let s = xal_unbang_type_str(ty);
            if ((s == "i64") ||
                (s == "int") ||
                (s == "fixnum") ||
                (s == "bool") ||
                (s == "str") ||
                (s == "string") ||
                (s == "i64-vec") ||
                (s == "i32-vec") ||
                (s == "u8-vec")) {
                true
            } else if ((!smap.is_none()) &&
                smap.contains_key(ty) &&
                al_truthy(al_at(smap.get(ty), 3)) &&
                (al_at(smap.get(ty), 4)).is_none()) {
                xal_all_avalfree_p_with(al_at(smap.get(ty), 2), None, smap, dmap, al_wrap((depth - 1)))
            } else if ((!dmap.is_none()) && dmap.contains_key(ty) && (al_at(dmap.get(ty), 2)).is_none()) {
                xal_data_avalfree_p_with(al_at(dmap.get(ty), 1), None, smap, dmap, al_wrap((depth - 1)))
            } else {
                None
            }
        }
    } else if (pairp(ty) && al_truthy(xal_proper_list_p(ty)) && symbolp(head(ty))) {
        let hd = head(ty);
        let targs = tail(ty);
        let tlen = xal_proper_list_len(tail(ty));
        let hs = xal_unbang_type_str(head(ty));
        if ((string_downcase(hd.to_string()) == "list") && (tlen == 1)) {
            xal_type_avalfree_p_with(head(targs), tpset, smap, dmap, al_wrap((depth - 1)))
        } else if ((((hs == "vec") || (hs == "pvec")) && (tlen == 1)) ||
            (((hs == "map") || (hs == "pair")) && (tlen == 2))) {
            None
        } else if ((!smap.is_none()) &&
            smap.contains_key(hd) &&
            al_truthy(al_at(smap.get(hd), 3)) &&
            (tlen == xal_proper_list_len(al_at(smap.get(hd), 4)))) {
            if al_truthy(xal_all_avalfree_p_with(al_at(smap.get(hd), 2), al_at(smap.get(hd), 4), smap, dmap, al_wrap((depth - 1)))) {
                xal_all_avalfree_p_with(targs, tpset, smap, dmap, al_wrap((depth - 1)))
            } else {
                None
            }
        } else if ((!dmap.is_none()) &&
            dmap.contains_key(hd) &&
            (tlen == xal_proper_list_len(al_at(dmap.get(hd), 2)))) {
            if al_truthy(xal_data_avalfree_p_with(al_at(dmap.get(hd), 1), al_at(dmap.get(hd), 2), smap, dmap, al_wrap((depth - 1)))) {
                xal_all_avalfree_p_with(targs, tpset, smap, dmap, al_wrap((depth - 1)))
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

/// Verifies `AVal`/float-freedom across all field types of a struct or variant.
pub fn xal_all_avalfree_p_with(ftypes: Val, tpset: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if ftypes.is_none() {
        true
    } else if al_truthy(xal_type_avalfree_p_with(head(ftypes), tpset, smap, dmap, depth)) {
        xal_all_avalfree_p_with(tail(ftypes), tpset, smap, dmap, depth)
    } else {
        None
    }
}

/// Verifies `AVal`/float-freedom across all variants of a `data` declaration.
pub fn xal_data_avalfree_p_with(vs: Val, tpset: Val, smap: Val, dmap: Val, depth: Val) -> Val {
    if vs.is_none() {
        true
    } else if al_truthy(xal_all_avalfree_p_with(al_at(head(vs), 2), tpset, smap, dmap, depth)) {
        xal_data_avalfree_p_with(tail(vs), tpset, smap, dmap, depth)
    } else {
        None
    }
}

/// Checks that every instantiated type-argument kind in a list is free of `AVal` and floats.
pub fn xal_kind_list_avalfree_p(ks: Val, smap: Val, dmap: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_truthy(xal_kind_avalfree_p(head(ks), smap, dmap)) {
        xal_kind_list_avalfree_p(tail(ks), smap, dmap)
    } else {
        None
    }
}

/// Determines whether an internal type kind is free of `AVal`/float payloads for sound Lean `=` lowering.
pub fn xal_kind_avalfree_p(k: Val, smap: Val, dmap: Val) -> Val {
    if (al_eq(k, sym("int")) ||
        al_eq(k, sym("bool")) ||
        al_eq(k, sym("str")) ||
        al_eq(k, sym("i64vec")) ||
        al_eq(k, sym("i32vec")) ||
        al_eq(k, sym("u8vec"))) {
        true
    } else if al_truthy(xal_list_kind_p(k)) {
        xal_kind_avalfree_p(head(tail(k)), smap, dmap)
    } else if (pairp(k) && al_eq(head(k), sym("struct"))) {
        let sn = head(tail(k));
        let targs = xal_kind_targs(k);
        if ((!smap.is_none()) && smap.contains_key(sn)) {
            if al_truthy(xal_all_avalfree_p_with(al_at(smap.get(sn), 2), al_at(smap.get(sn), 4), smap, dmap, 16)) {
                xal_kind_list_avalfree_p(targs, smap, dmap)
            } else {
                None
            }
        } else {
            None
        }
    } else if (pairp(k) && al_eq(head(k), sym("data"))) {
        let tn = head(tail(k));
        let targs = xal_kind_targs(k);
        if ((!dmap.is_none()) && dmap.contains_key(tn)) {
            if al_truthy(xal_data_avalfree_p_with(al_at(dmap.get(tn), 1), al_at(dmap.get(tn), 2), smap, dmap, 16)) {
                xal_kind_list_avalfree_p(targs, smap, dmap)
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

/// Checks whether `eq`, `equal` or a numeric comparison is faithfully modelled by Lean's relation on a kind; `equal`
/// on lists/structs/ADTs is excluded (unchecked elements and payloads can make it non-reflexive, V-01/V-05).
pub fn xal_comparison_kind_p(op: Val, kind: Val, tenv: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("eq") {
        al_eq(kind, sym("bool"))
    } else if __xar_case_k == sym("equal") {
        if (al_eq(kind, sym("int")) ||
                al_eq(kind, sym("str")) ||
                al_eq(kind, sym("bool")) ||
                al_eq(kind, sym("i64vec")) ||
                al_eq(kind, sym("i32vec")) ||
                al_eq(kind, sym("u8vec"))) {
            if al_truthy(xal_kind_decidable_eq_p(kind, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))) {
                xal_kind_avalfree_p(kind, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        al_eq(kind, sym("int"))
    }
}

/// Maps Alien comparison and equality operators to Lean `Prop` relation symbols (`≤`, `<`, `≥`, `>`, `=`).
pub fn xal_contract_cmp_prop_op(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("<=") {
        "≤"
    } else if __xar_case_k == sym("fx<=") {
        "≤"
    } else if __xar_case_k == sym("<") {
        "<"
    } else if __xar_case_k == sym("fx<") {
        "<"
    } else if __xar_case_k == sym(">=") {
        "≥"
    } else if __xar_case_k == sym("fx>=") {
        "≥"
    } else if __xar_case_k == sym(">") {
        ">"
    } else if __xar_case_k == sym("fx>") {
        ">"
    } else if __xar_case_k == sym("=") {
        "="
    } else if __xar_case_k == sym("fx=") {
        "="
    } else if __xar_case_k == sym("eq") {
        "="
    } else if __xar_case_k == sym("equal") {
        "="
    } else {
        None
    }
}

/// Translates a list of contract subterms, optionally checking each against an expected kind.
pub fn xal_contract_term_list(args: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(acc))
    } else {
        let r = xal_contract_term(head(args), vt, tsigs, tenv, expected_k);
        if (r.is_none() || ((!expected_k.is_none()) && (!(head(r) == expected_k)))) {
            cons(None, None)
        } else {
            xal_contract_term_list(tail(args), vt, tsigs, tenv, expected_k, cons(tail(r), acc))
        }
    }
}

/// Translates int-operator operands inside a contract (same admissibility as xal-int-args-typed).
pub fn xal_int_args_contract(args: Val, vt: Val, tsigs: Val, tenv: Val, ks: Val, ss: Val) -> Val {
    if args.is_none() {
        cons(true, cons(reverse(ks), reverse(ss)))
    } else {
        let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"));
        if (r.is_none() || (!(al_eq(head(r), sym("int")) || al_truthy(xal_utd_int_p(head(r)))))) {
            cons(None, None)
        } else {
            xal_int_args_contract(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))
        }
    }
}

/// Translates function call arguments inside a contract against a typed callee's parameter kinds.
pub fn xal_contract_call_args(args: Val, param_kinds: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if (args.is_none() && param_kinds.is_none()) {
        cons(true, reverse(acc))
    } else if (args.is_none() || param_kinds.is_none()) {
        cons(None, None)
    } else {
        let r = xal_contract_term(head(args), vt, tsigs, tenv, head(param_kinds));
        if (r.is_none() || (!(al_truthy(xal_kind_boundary_ok_p(head(r), head(param_kinds), true))))) {
            cons(None, None)
        } else {
            xal_contract_call_args(tail(args), tail(param_kinds), vt, tsigs, tenv, cons(tail(r), acc))
        }
    }
}

/// Translates `let`/`let*` bindings inside contracts, handling shadowing of the special `result` postcondition symbol.
pub fn xal_contract_let_binds_in(binds: Val, vt: Val, tsigs: Val, tenv: Val, seq_p: Val, bound_set: Val, pnames: Val, vstrs: Val, vt_cur: Val) -> Val {
    if binds.is_none() {
        cons(true, vec![reverse(pnames), reverse(vstrs), vt_cur])
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xal_proper_list_len(b) == 2)) { xal_let_lhs_parts(head(b)) } else { None });
        if (!lp.is_none()) {
            let vsym = head(lp);
            let vty = tail(lp);
            let ek = if vty.is_none() {
                None
            } else {
                xal_type_kind(vty, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
            };
            if ((!vty.is_none()) && ek.is_none()) {
                cons(None, None)
            } else {
                let ev_vt = (if al_truthy(seq_p) { vt_cur } else { vt });
                let r = xal_contract_term(head(tail(b)), ev_vt, tsigs, tenv, ek);
                if (r.is_none() || ((!ek.is_none()) && (!(head(r) == ek)))) {
                    cons(None, None)
                } else {
                    let vt1 = xal_vt_put_var(vt_cur, vsym, head(r));
                    let vt1f = if (al_truthy(xaln_tag_p(r, sym("int"))) && al_truthy(xal_fix61_expr_p(head(tail(b)), ev_vt))) {
                        xal_vt_mark_fix(vt1, vsym)
                    } else {
                        vt1
                    };
                    let vt1v = xal_vt_bind_i64vec_info_in(vt1f, vsym, head(tail(b)), ev_vt, bound_set);
                    let vt2 = (if al_eq(vsym, sym("result")) { map_put(vt1v, 8, xal_lean_var(vsym)) } else { vt1v });
                    xal_contract_let_binds_in(tail(binds), vt, tsigs, tenv, seq_p, bound_set, cons(xal_lean_var(vsym), pnames), cons(tail(r), vstrs), vt2)
                }
            }
        } else {
            cons(None, None)
        }
    }
}

/// Wrapper around `xal-contract-let-binds-in` collecting the bound-variable set for parallel `let` blocks.
pub fn xal_contract_let_binds(binds: Val, vt: Val, tsigs: Val, tenv: Val, seq_p: Val, pnames: Val, vstrs: Val, vt_cur: Val) -> Val {
    let bound_set = (if al_truthy(seq_p) { None } else { xal_collect_let_bound_set(binds, HashMap::new()) });
    xal_contract_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur)
}

/// Resolves a variable name in contract context, mapping `result` to the theorem's `_xa_result` binding unless shadowed.
pub fn xal_contract_var(sym_2: Val, vt: Val) -> Val {
    let result_name = vt.get(8);
    if (al_eq(sym_2, sym("result")) && (!result_name.is_none())) {
        result_name
    } else {
        xal_lean_var(sym_2)
    }
}

/// Translates a contract's f32 input using the same direct integer rounding as the runtime model.
pub fn xal_contract_as_float(expr: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    let r = xal_contract_term(expr, vt, tsigs, tenv, sym("float"));
    if r.is_none() {
        None
    } else if al_truthy(xaln_tag_p(r, sym("float"))) {
        tail(r)
    } else if al_truthy(xaln_tag_p(r, sym("int"))) {
        concat("(aIntToF32Float ", tail(r), ")")
    } else {
        None
    }
}

/// Translates literal float-vector element terms inside contracts, rounding each with `aF32Cast`.
pub fn xal_contract_float_list(xs: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let s = xal_contract_as_float(head(xs), vt, tsigs, tenv);
        if s.is_none() {
            cons(None, None)
        } else {
            xal_contract_float_list(tail(xs), vt, tsigs, tenv, cons(concat("(aF32Cast ", s, ")"), acc))
        }
    }
}

/// Translates literal `i32`/`u8` vector element terms inside contracts with optional width wrapping.
pub fn xal_contract_int_list(xs: Val, vt: Val, tsigs: Val, tenv: Val, wrap_fn: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let r = xal_contract_term(head(xs), vt, tsigs, tenv, sym("int"));
        if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
            cons(None, None)
        } else {
            xal_contract_int_list(tail(xs), vt, tsigs, tenv, wrap_fn, cons((if wrap_fn.is_none() { tail(r) } else { concat("(", wrap_fn, " ", tail(r), ")") }), acc))
        }
    }
}

/// Translates an Alien expression inside a contract (`requires`/`ensures`/`decreases`) and taints untrusted bools.
pub fn xal_contract_term(expr: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val) -> Val {
    xal_taint_result(expr, tsigs, xal_contract_term_core(expr, vt, tsigs, tenv, xal_strip_utd(expected_k)))
}

/// Core contract term translator lowering arithmetic, vectors, structs, ADTs, and typed calls into Lean terms.
pub fn xal_contract_term_core(expr: Val, vt: Val, tsigs: Val, tenv: Val, expected_k: Val) -> Val {
    if numberp(expr) {
        cons(sym("int"), xal_lean_int(expr))
    } else if al_eq(expr, true) {
        cons(sym("bool"), "true")
    } else if expr.is_none() {
        cons(sym("bool"), "false")
    } else if stringp(expr) {
        cons(sym("str"), xal_lean_str(expr))
    } else if symbolp(expr) {
        let k = vt.get(expr);
        if (!k.is_none()) {
            cons(k, xal_contract_var(expr, vt))
        } else {
            let vmap = xal_tenv_vmap(tenv);
            if ((!vmap.is_none()) && vmap.contains_key(expr) && (al_at(vmap.get(expr), 2)).is_none()) {
                let vi = vmap.get(expr);
                let tname = al_at(vi, 0);
                let vname = al_at(vi, 1);
                let tps = al_at(vi, 4);
                let cname = concat(xal_lean_type_ident(tname), ".", xal_lean_variant_ident(vname));
                if tps.is_none() {
                    cons(vec![sym("data"), tname, None], cname)
                } else if (pairp(expected_k) &&
                    al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
                    al_eq(head(tail(expected_k)), tname)) {
                    cons(expected_k, concat("(", cname, " : ", xal_kind_lean_type(expected_k), ")"))
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        None
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let len_2 = xal_proper_list_len(args);
        let aop = xal_contract_arith_op(hd);
        let fxop = xal_fx_bin_int_fn(hd);
        let cop = xal_contract_cmp_prop_op(hd);
        let vmap = xal_tenv_vmap(tenv);
        let sop = xal_tenv_sop(tenv);
        let smap = xal_tenv_smap(tenv);
        let dmap = xal_tenv_dmap(tenv);
        if (!aop.is_none()) {
            if ((aop == "Int.fdiv") || (aop == "Int.fmod")) {
                if ((!(len_2 == 2)) || (!(al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, None))))) {
                    None
                } else {
                    xal_let_ok_nil((ir(xal_int_args_contract(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
                }
            } else if (len_2 == 0) {
                if (aop == "+") {
                    cons(sym("int"), "0")
                } else if (aop == "*") {
                    cons(sym("int"), "1")
                } else {
                    None
                }
            } else if (len_2 == 1) {
                let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int"))) || al_truthy(xal_utd_int_p(head(r)))))) {
                    None
                } else if (aop == "-") {
                    cons(sym("int"), concat("(0 - ", tail(r), ")"))
                } else {
                    r
                }
            } else {
                xal_let_ok_nil((ir(xal_int_args_contract(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
            }
        } else if (!fxop.is_none()) {
            if (!(al_truthy(xal_fix61_expr_list_p(args, vt)))) {
                None
            } else if (al_eq(hd, sym("fx-")) && (len_2 == 1)) {
                let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
                    None
                } else {
                    cons(sym("int"), concat("(aFxSubInt 0 ", tail(r), ")"))
                }
            } else if ((al_eq(hd, sym("fx+")) || al_eq(hd, sym("fx*"))) && (len_2 == 1)) {
                let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"));
                if (r.is_none() || (!(al_truthy(xaln_tag_p(r, sym("int")))))) {
                    None
                } else {
                    cons(sym("int"), concat("(aFxWrap ", tail(r), ")"))
                }
            } else if al_truthy(xal_fx_div_op_p(hd)) {
                if ((!(len_2 == 2)) || (!(al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, true))))) {
                    None
                } else {
                    xal_let_ok_nil((rs(xal_contract_term_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
                }
            } else if al_truthy((if al_truthy(xal_int_bin_only_op_p(hd)) { (len_2 == 2) } else { (len_2 >= 2) })) {
                xal_let_ok_nil((rs(xal_contract_term_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            } else {
                None
            }
        } else if (!cop.is_none()) {
            let p = xal_contract_prop(expr, vt, tsigs, tenv);
            if p.is_none() {
                None
            } else {
                cons(sym("bool"), concat("(decide (", p, "))"))
            }
        } else if (al_eq(hd, sym("and")) || al_eq(hd, sym("or")) || al_eq(hd, sym("not"))) {
            let p = xal_contract_prop(expr, vt, tsigs, tenv);
            let ko = if al_eq(hd, sym("not")) {
                cons(true, vec![sym("bool")])
            } else {
                xal_contract_bool_operands(args, vt, tsigs, tenv, None)
            };
            if (p.is_none() || head(ko).is_none()) {
                None
            } else {
                cons(
                    (if al_eq(hd, sym("not")) { sym("bool") } else { xal_andor_kind(hd, tail(ko)) }),
                    concat("(decide (", p, "))")
                )
            }
        } else if (al_eq(hd, sym("i64-vec-len")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i64vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i64vec")))) {
                cons(sym("int"), concat("(aI64VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i64-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-make"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("int"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("i64vec"), concat("(aI64VecMakeTyped ", tail(r0), " ", tail(r1), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-ref"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i64vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("int"), concat("(aI64VecRefTyped ", tail(r0), " ", tail(r1), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_i64vec_safe_p(sym("i64-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i64vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                let r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("i64vec"), concat("(aI64VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i64-vec-sum")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i64vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i64vec")))) {
                cons(sym("int"), concat("(aSumInts ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("f32-vec-len")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("f32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("f32vec")))) {
                cons(sym("int"), concat("(aF32VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("f32-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-make"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int"));
                let s1 = xal_contract_as_float(nth(1, args), vt, tsigs, tenv);
                if ((!r0.is_none()) && al_truthy(xaln_tag_p(r0, sym("int"))) && (!s1.is_none())) {
                    cons(sym("f32vec"), concat("(aF32VecMakeTyped ", tail(r0), " ", s1, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(fr(xal_contract_float_list(lr, vt, tsigs, tenv, None))), cons(sym("f32vec"), concat("[", xal_join(fr, ", "), "]")))
            }
        } else if (al_eq(hd, sym("f32-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                let s2 = xal_contract_as_float(nth(2, args), vt, tsigs, tenv);
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!s2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("f32vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int")))) {
                    cons(sym("f32vec"), concat("(aF32VecSetTyped ", tail(r0), " ", tail(r1), " ", s2, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-add")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-add"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-scale")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-scale"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec"));
                let s1 = xal_contract_as_float(nth(1, args), vt, tsigs, tenv);
                if ((!r0.is_none()) && al_truthy(xaln_tag_p(r0, sym("f32vec"))) && (!s1.is_none())) {
                    cons(sym("f32vec"), concat("(aF32VecScaleTyped ", tail(r0), " ", s1, ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("f32-vec-dot")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("f32-vec-dot"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ")
            }
        } else if (al_eq(hd, sym("f32-vec-sum")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("f32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("f32vec")))) {
                cons(sym("float"), concat("(aF32VecSumTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i32-vec-len")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i32vec")))) {
                cons(sym("int"), concat("(aI32VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("i32-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-make"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_contract_int_list(lr, vt, tsigs, tenv, "aI32Wrap", None))), cons(sym("i32vec"), concat("[", xal_join(ir, ", "), "]")))
            }
        } else if (al_eq(hd, sym("i32-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                let r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("i32vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("i32vec"), concat("(aI32VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("i32-vec-add")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-add"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-dot")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("i32-vec-dot"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ")
            }
        } else if (al_eq(hd, sym("i32-vec-sum")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i32vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("i32vec")))) {
                cons(sym("int"), concat("(aSumInts ((", tail(r), ").map aI32Wrap))"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("u8-vec-len")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("u8vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("u8vec")))) {
                cons(sym("int"), concat("(aU8VecLenTyped ", tail(r), ")"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("u8-vec-make")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-make"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ")
            }
        } else if (al_eq(hd, sym("u8-vec-from-list")) && (len_2 == 1)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-from-list"), args, vt)))) {
                None
            } else {
                xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_contract_int_list(lr, vt, tsigs, tenv, "aU8Wrap", None))), cons(sym("u8vec"), concat("[", xal_join(ir, ", "), "]")))
            }
        } else if (al_eq(hd, sym("u8-vec-ref")) && (len_2 == 2)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-ref"), args, vt)))) {
                None
            } else {
                xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ")
            }
        } else if (al_eq(hd, sym("u8-vec-set")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-set"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                let r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("u8vec"), concat("(aU8VecSetTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("u8-vec-find")) && (len_2 == 3)) {
            if (!(al_truthy(xal_vec_safe_p(sym("u8-vec-find"), args, vt)))) {
                None
            } else {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec"));
                let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"));
                let r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"));
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    (!r2.is_none()) &&
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) &&
                    al_truthy(xaln_tag_p(r1, sym("int"))) &&
                    al_truthy(xaln_tag_p(r2, sym("int")))) {
                    cons(sym("int"), concat("(aU8VecFindTyped ", tail(r0), " ", tail(r1), " ", tail(r2), ")"))
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("u8-vec-sum")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, sym("u8vec"));
            if ((!r.is_none()) && al_truthy(xaln_tag_p(r, sym("u8vec")))) {
                cons(sym("int"), concat("(aSumInts ((", tail(r), ").map aU8Wrap))"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("null")) && (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, None);
            if ((!r.is_none()) && al_truthy(xal_list_kind_p(head(r)))) {
                cons(sym("bool"), concat("(", tail(r), ").isEmpty"))
            } else {
                None
            }
        } else if ((al_eq(hd, sym("length")) || al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))) &&
            (len_2 == 1)) {
            let r = xal_contract_term(head(args), vt, tsigs, tenv, None);
            if r.is_none() {
                None
            } else if (al_truthy(xaln_tag_p(r, sym("str"))) &&
                (al_eq(hd, sym("len")) || al_eq(hd, sym("string-length")))) {
                cons(sym("int"), concat("(Int.ofNat (", tail(r), ").utf8ByteSize)"))
            } else if (((al_eq(hd, sym("length")) || al_eq(hd, sym("len"))) && al_truthy(xal_list_kind_p(head(r)))) ||
                (al_eq(hd, sym("len")) && al_truthy(xal_typed_vec_len_kind_p(head(r))))) {
                cons(sym("int"), concat("(Int.ofNat (", tail(r), ").length)"))
            } else {
                None
            }
        } else if (al_eq(hd, sym("if")) && (len_2 == 3)) {
            let cond_e = nth(0, args);
            let pc = xal_contract_prop(cond_e, vt, tsigs, tenv);
            let vt_t = xal_vt_add_nz_from_pred(cond_e, vt);
            let vt_f = xal_vt_add_nz_from_pred(vec![sym("not"), cond_e], vt);
            let rt0 = xal_contract_term(nth(1, args), vt_t, tsigs, tenv, expected_k);
            let exp_b = (if (!expected_k.is_none()) { expected_k } else { (if rt0.is_none() { None } else { head(rt0) }) });
            let rf = xal_contract_term(nth(2, args), vt_f, tsigs, tenv, exp_b);
            let rt = if (rt0.is_none() && (!rf.is_none()) && expected_k.is_none()) {
                xal_contract_term(nth(1, args), vt_t, tsigs, tenv, head(rf))
            } else {
                rt0
            };
            if ((!pc.is_none()) &&
                (!rt.is_none()) &&
                (!rf.is_none()) &&
                (!(xal_kind_join(head(rt), head(rf))).is_none())) {
                cons(
                    xal_kind_join(head(rt), head(rf)),
                    concat("(if _h : ", pc, " then ", tail(rt), " else ", tail(rf), ")")
                )
            } else {
                None
            }
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
            (len_2 == 2) &&
            al_truthy(xal_proper_list_p(head(args)))) {
            let seq_p = al_eq(hd, sym("let*"));
            xal_let_ok_nil((info(xal_contract_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), {
                let pnames = al_at(info, 0);
                let vstrs = al_at(info, 1);
                let vt2 = al_at(info, 2);
                let rbody = xal_contract_term(head(tail(args)), vt2, tsigs, tenv, expected_k);
                if rbody.is_none() {
                    None
                } else if (al_truthy(seq_p) || pnames.is_none() || tail(pnames).is_none()) {
                    cons(head(rbody), xal_typed_let_star_emit(pnames, vstrs, tail(rbody)))
                } else {
                    cons(head(rbody), xal_emit_par_let_temps(pnames, vstrs, tail(rbody), 0, None))
                }
            })
        } else if ((!vmap.is_none()) && vmap.contains_key(hd)) {
            let vi = vmap.get(hd);
            let tname = al_at(vi, 0);
            let vname = al_at(vi, 1);
            let ftypes = al_at(vi, 3);
            let tps = al_at(vi, 4);
            let cname = concat(xal_lean_type_ident(tname), ".", xal_lean_variant_ident(vname));
            if (!(len_2 == xal_proper_list_len(ftypes))) {
                None
            } else if tps.is_none() {
                let fkinds = xal_field_kinds_list(ftypes, smap, dmap, None);
                xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                    vec![sym("data"), tname, None],
                    (if astrs.is_none() { cname } else { concat("(", cname, " ", xal_join(astrs, " "), ")") })
                ))
            } else {
                let exp_targs = if (pairp(expected_k) &&
                        al_truthy(xaln_tag_p(expected_k, sym("data"))) &&
                        al_eq(head(tail(expected_k)), tname)) {
                    xal_kind_targs(expected_k)
                } else {
                    None
                };
                if (!exp_targs.is_none()) {
                    let tp_env = xal_make_tp_env(tps, exp_targs, HashMap::new());
                    let fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None);
                    xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), {
                        let app = (if astrs.is_none() { cname } else { concat(cname, " ", xal_join(astrs, " ")) });
                        cons(expected_k, concat("(", app, " : ", xal_kind_lean_type(expected_k), ")"))
                    })
                } else {
                    let ir = xal_contract_infer_ctor_args(args, ftypes, tps, HashMap::new(), vt, tsigs, tenv, None);
                    if head(ir).is_none() {
                        None
                    } else {
                        let tp_env = head(tail(ir));
                        let astrs = tail(tail(ir));
                        xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), {
                            let rk = vec![sym("data"), tname, tr];
                            let app = (if astrs.is_none() { cname } else { concat(cname, " ", xal_join(astrs, " ")) });
                            cons(rk, concat("(", app, " : ", xal_kind_lean_type(rk), ")"))
                        })
                    }
                }
            }
        } else if ((!sop.is_none()) && sop.contains_key(hd)) {
            let opinfo = sop.get(hd);
            let okind = al_at(opinfo, 0);
            let sn = al_at(opinfo, 1);
            let tps = al_at(opinfo, 4);
            if al_eq(okind, sym("make")) {
                let ftypes = al_at(opinfo, 3);
                let mkname = concat(xal_lean_type_ident(sn), ".mk");
                if (!(len_2 == xal_proper_list_len(ftypes))) {
                    None
                } else if tps.is_none() {
                    let fkinds = xal_field_kinds_list(ftypes, smap, dmap, None);
                    xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                        vec![sym("struct"), sn, None],
                        (if astrs.is_none() { mkname } else { concat("(", mkname, " ", xal_join(astrs, " "), ")") })
                    ))
                } else {
                    let exp_targs = if (pairp(expected_k) &&
                            al_truthy(xaln_tag_p(expected_k, sym("struct"))) &&
                            al_eq(head(tail(expected_k)), sn)) {
                        xal_kind_targs(expected_k)
                    } else {
                        None
                    };
                    if (!exp_targs.is_none()) {
                        let tp_env = xal_make_tp_env(tps, exp_targs, HashMap::new());
                        let fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None);
                        xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), {
                            let app = (if astrs.is_none() { mkname } else { concat(mkname, " ", xal_join(astrs, " ")) });
                            cons(expected_k, concat("(", app, " : ", xal_kind_lean_type(expected_k), ")"))
                        })
                    } else {
                        let ir = xal_contract_infer_ctor_args(args, ftypes, tps, HashMap::new(), vt, tsigs, tenv, None);
                        if head(ir).is_none() {
                            None
                        } else {
                            let tp_env = head(tail(ir));
                            let astrs = tail(tail(ir));
                            xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), {
                                let rk = vec![sym("struct"), sn, tr];
                                let app = (if astrs.is_none() { mkname } else { concat(mkname, " ", xal_join(astrs, " ")) });
                                cons(rk, concat("(", app, " : ", xal_kind_lean_type(rk), ")"))
                            })
                        }
                    }
                }
            } else if (al_eq(okind, sym("get")) && (len_2 == 1)) {
                let r0 = xal_contract_term(head(args), vt, tsigs, tenv, None);
                if (r0.is_none() ||
                    (!pairp(xal_strip_utd(head(r0)))) ||
                    (!(al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct"))))) ||
                    (!(al_eq(head(tail(xal_strip_utd(head(r0)))), sn)))) {
                    None
                } else {
                    let tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), HashMap::new());
                    let fk0 = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap);
                    let fk = (if tps.is_none() { fk0 } else { xal_utd_kind(fk0) });
                    cons(fk, concat(tail(r0), ".", xal_lean_ident(al_at(opinfo, 2))))
                }
            } else if (al_eq(okind, sym("set")) && (len_2 == 2)) {
                let r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, None);
                if (r0.is_none() ||
                    (!pairp(xal_strip_utd(head(r0)))) ||
                    (!(al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct"))))) ||
                    (!(al_eq(head(tail(xal_strip_utd(head(r0)))), sn)))) {
                    None
                } else {
                    let tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), HashMap::new());
                    let fk = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap);
                    let r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, fk);
                    if ((!r1.is_none()) && al_truthy(xal_kind_boundary_ok_p(head(r1), fk, true))) {
                        cons(
                            xal_strip_utd(head(r0)),
                            concat("{ ", tail(r0), " with ", xal_lean_ident(al_at(opinfo, 2)), " := ", tail(r1), " }")
                        )
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else if tsigs.contains_key(hd) {
            let sig = tsigs.get(hd);
            let rk = head(sig);
            let pks = tail(sig);
            xal_let_ok_nil((ra(xal_contract_call_args(args, pks, vt, tsigs, tenv, None)))(), {
                let cname = concat(xal_lean_ident(hd), "_typed");
                let astrs = ra;
                cons(rk, (if astrs.is_none() { cname } else { concat("(", cname, " ", xal_join(astrs, " "), ")") }))
            })
        } else {
            None
        }
    }
}

/// Translates a list of contract predicates into Lean `Prop` strings without threading refinements between siblings.
pub fn xal_contract_prop_list(args: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(acc))
    } else {
        let p = xal_contract_prop(head(args), vt, tsigs, tenv);
        if p.is_none() {
            cons(None, None)
        } else {
            xal_contract_prop_list(tail(args), vt, tsigs, tenv, cons(p, acc))
        }
    }
}

/// Translates a conjunction of contract predicates left-to-right, threading earlier facts into `vt` for later conjuncts.
pub fn xal_contract_prop_and_list(args: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(true, reverse(acc))
    } else {
        let p = xal_contract_prop(head(args), vt, tsigs, tenv);
        if p.is_none() {
            cons(None, None)
        } else {
            xal_contract_prop_and_list(tail(args), xal_vt_add_nz_from_pred(head(args), vt), tsigs, tenv, cons(p, acc))
        }
    }
}

/// Emits contract `and` via nested dependent `if _h : ... then ... else False` when later clauses call typed functions.
pub fn xal_contract_prop_and_dep(args: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if args.is_none() {
        "True"
    } else if tail(args).is_none() {
        xal_contract_prop(head(args), vt, tsigs, tenv)
    } else {
        let p1 = xal_contract_prop(head(args), vt, tsigs, tenv);
        if p1.is_none() {
            None
        } else {
            let vt1 = xal_vt_add_nz_from_pred(head(args), vt);
            let p2 = xal_contract_prop_and_dep(tail(args), vt1, tsigs, tenv);
            if p2.is_none() {
                None
            } else {
                concat("(if _h : ", p1, " then ", p2, " else False)")
            }
        }
    }
}

/// Emits contract `or` via nested dependent `if _h : ... then True else ...` so negated earlier clauses refine later calls.
pub fn xal_contract_prop_or_dep(args: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if args.is_none() {
        "False"
    } else if tail(args).is_none() {
        xal_contract_prop(head(args), vt, tsigs, tenv)
    } else {
        let p1 = xal_contract_prop(head(args), vt, tsigs, tenv);
        if p1.is_none() {
            None
        } else {
            let vt1 = xal_vt_add_nz_from_pred(vec![sym("not"), head(args)], vt);
            let p2 = xal_contract_prop_or_dep(tail(args), vt1, tsigs, tenv);
            if p2.is_none() {
                None
            } else {
                concat("(if _h : ", p1, " then True else ", p2, ")")
            }
        }
    }
}

/// Translates a boolean contract formula (`requires`/`ensures`) into a Lean 4 `Prop` expression.
pub fn xal_contract_prop(expr: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if al_eq(expr, true) {
        "True"
    } else if expr.is_none() {
        "False"
    } else if symbolp(expr) {
        let k = vt.get(expr);
        if (al_eq(k, sym("bool")) || al_eq(k, sym("tbool"))) {
            concat(xal_contract_var(expr, vt), " = true")
        } else {
            None
        }
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        None
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let len_2 = xal_proper_list_len(args);
        let cop = xal_contract_cmp_prop_op(hd);
        if (!cop.is_none()) {
            if ((!(len_2 == 2)) ||
                (al_truthy(xal_fx_cmp_op_p(hd)) && (!(al_truthy(xal_fix61_expr_list_p(args, vt)))))) {
                None
            } else {
                let r0a = xal_contract_term(nth(0, args), vt, tsigs, tenv, None);
                let r1 = if (!r0a.is_none()) {
                    xal_contract_term(nth(1, args), vt, tsigs, tenv, head(r0a))
                } else {
                    xal_contract_term(nth(1, args), vt, tsigs, tenv, None)
                };
                let r0 = if (r0a.is_none() && (!r1.is_none())) {
                    xal_contract_term(nth(0, args), vt, tsigs, tenv, head(r1))
                } else {
                    r0a
                };
                if ((!r0.is_none()) &&
                    (!r1.is_none()) &&
                    al_truthy(if (al_eq(hd, sym("eq")) || al_eq(hd, sym("equal"))) {
                        (if (head(r0) == head(r1)) { xal_comparison_kind_p(hd, head(r0), tenv) } else { None })
                    } else {
                        xal_int_operand_pair_ok_p(head(r0), head(r1), xal_fx_cmp_op_p(hd))
                    })) {
                    let is_fx = xal_fx_cmp_op_p(hd);
                    let s0 = (if al_truthy(is_fx) { concat("(aFxWrap ", tail(r0), ")") } else { tail(r0) });
                    let s1 = (if al_truthy(is_fx) { concat("(aFxWrap ", tail(r1), ")") } else { tail(r1) });
                    concat(s0, " ", cop, " ", s1)
                } else {
                    None
                }
            }
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
            (len_2 == 2) &&
            al_truthy(xal_proper_list_p(head(args)))) {
            let seq_p = al_eq(hd, sym("let*"));
            xal_let_ok_nil((info(xal_contract_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), {
                let pnames = al_at(info, 0);
                let vstrs = al_at(info, 1);
                let vt2 = al_at(info, 2);
                let pbody = xal_contract_prop(head(tail(args)), vt2, tsigs, tenv);
                if pbody.is_none() {
                    None
                } else if (al_truthy(seq_p) || pnames.is_none() || tail(pnames).is_none()) {
                    xal_typed_let_star_emit(pnames, vstrs, pbody)
                } else {
                    xal_emit_par_let_temps(pnames, vstrs, pbody, 0, None)
                }
            })
        } else if al_eq(hd, sym("and")) {
            if (len_2 == 0) {
                "True"
            } else if (len_2 == 1) {
                xal_contract_prop(head(args), vt, tsigs, tenv)
            } else if al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)) {
                xal_contract_prop_and_dep(args, vt, tsigs, tenv)
            } else {
                xal_let_ok_nil((ps(xal_contract_prop_and_list(args, vt, tsigs, tenv, None)))(), xal_fold_infix("∧", tail(ps), head(ps)))
            }
        } else if al_eq(hd, sym("or")) {
            if (len_2 == 0) {
                "False"
            } else if (len_2 == 1) {
                xal_contract_prop(head(args), vt, tsigs, tenv)
            } else if al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)) {
                xal_contract_prop_or_dep(args, vt, tsigs, tenv)
            } else {
                xal_let_ok_nil((ps(xal_contract_prop_list(args, vt, tsigs, tenv, None)))(), xal_fold_infix("∨", tail(ps), head(ps)))
            }
        } else if al_eq(hd, sym("not")) {
            if (!(len_2 == 1)) {
                None
            } else {
                let p = xal_contract_prop(head(args), vt, tsigs, tenv);
                if p.is_none() {
                    None
                } else {
                    concat("(¬ (", p, "))")
                }
            }
        } else if (al_eq(hd, sym("if")) && (len_2 == 3)) {
            let cond_e = nth(0, args);
            let pc = xal_contract_prop(cond_e, vt, tsigs, tenv);
            let vt_t = xal_vt_add_nz_from_pred(cond_e, vt);
            let vt_f = xal_vt_add_nz_from_pred(vec![sym("not"), cond_e], vt);
            let pt = xal_contract_prop(nth(1, args), vt_t, tsigs, tenv);
            let pf = xal_contract_prop(nth(2, args), vt_f, tsigs, tenv);
            if ((!pc.is_none()) && (!pt.is_none()) && (!pf.is_none())) {
                concat("(if _h : ", pc, " then ", pt, " else ", pf, ")")
            } else {
                None
            }
        } else {
            let rt = xal_contract_term(expr, vt, tsigs, tenv, sym("bool"));
            if al_truthy(xal_boolish_p(rt)) {
                concat(tail(rt), " = true")
            } else {
                None
            }
        }
    }
}

/// Emits `(_h_reqN : Prop)` hypothesis binders for a `<name>_spec` theorem while threading preconditions into `vt`.
pub fn xal_contract_req_params(reqs: Val, idx: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if reqs.is_none() {
        cons(true, reverse(acc))
    } else {
        let p = xal_contract_prop(head(reqs), vt, tsigs, tenv);
        if p.is_none() {
            cons(None, None)
        } else {
            xal_contract_req_params(tail(reqs), al_wrap((idx + 1)), xal_vt_add_nz_from_pred(head(reqs), vt), tsigs, tenv, cons(concat("(_h_req", idx.to_string(), " : ", p, ")"), acc))
        }
    }
}

/// Emits auto-discharged `(_h_reqN : Prop := by ...)` precondition binders on recursive/contracted `_typed` functions.
pub fn xal_rec_req_binders(reqs: Val, idx: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if reqs.is_none() {
        cons(true, reverse(acc))
    } else {
        let p = xal_contract_prop(head(reqs), vt, tsigs, tenv);
        if p.is_none() {
            cons(None, None)
        } else {
            xal_rec_req_binders(tail(reqs), al_wrap((idx + 1)), xal_vt_add_nz_from_pred(head(reqs), vt), tsigs, tenv, cons(
                concat("(_h_req", idx.to_string(), " : ", p, " := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega))"),
                acc
            ))
        }
    }
}

/// Generates the ordered list of `_h_req0`, `_h_req1`, ... hypothesis names passed to a `_typed` call in its spec theorem.
pub fn xal_rec_req_names(reqs: Val, idx: Val, acc: Val) -> Val {
    if reqs.is_none() {
        reverse(acc)
    } else {
        xal_rec_req_names(tail(reqs), al_wrap((idx + 1)), cons(concat("_h_req", idx.to_string()), acc))
    }
}

/// Formats encoded Lean parameter variable names separated by spaces for function application.
pub fn xal_fmt_param_names(params: Val, acc: Val) -> Val {
    if params.is_none() {
        xal_join(reverse(acc), " ")
    } else {
        xal_fmt_param_names(tail(params), cons(xal_lean_var(head(params)), acc))
    }
}

/// Iteratively checks whether any expression in a worklist mentions a target symbol (e.g. `result` in `ensures`).
pub fn xal_expr_mentions_sym_work(work: Val, target: Val) -> Val {
    if work.is_none() {
        None
    } else {
        let cur = head(work);
        let rem = tail(work);
        if symbolp(cur) {
            if al_eq(cur, target) {
                true
            } else {
                xal_expr_mentions_sym_work(rem, target)
            }
        } else if pairp(cur) {
            xal_expr_mentions_sym_work(cons(head(cur), cons(tail(cur), rem)), target)
        } else {
            xal_expr_mentions_sym_work(rem, target)
        }
    }
}

/// Collects transitive non-recursive `_typed` callees so non-recursive spec theorems can unfold them via `dsimp only`.
pub fn xal_collect_typed_callees_loop(work: Val, cg: Val, nf: Val, tsigs: Val, visited: Val, acc: Val) -> Val {
    if work.is_none() {
        reverse(acc)
    } else {
        let cur = head(work);
        let rem = tail(work);
        if visited.contains_key(cur) {
            xal_collect_typed_callees_loop(rem, cg, nf, tsigs, visited, acc)
        } else {
            let visited1 = map_put(visited, cur, true);
            let callees = cg.get(cur);
            let work1 = xal_append_fast(callees, rem);
            let acc1 = if (tsigs.contains_key(cur) && (!nf.contains_key(cur))) {
                cons(concat(xal_lean_ident(cur), "_typed"), acc)
            } else {
                acc
            };
            xal_collect_typed_callees_loop(work1, cg, nf, tsigs, visited1, acc1)
        }
    }
}

/// Emits a Lean `<name>_spec` theorem (plus `#print axioms`) proving a function's `ensures` contract under its `requires`.
pub fn xal_try_emit_spec_theorem(lname: Val, nm: Val, params: Val, pkinds: Val, reqs: Val, ens: Val, ret_k: Val, vt0: Val, tsigs: Val, tenv: Val, cg: Val, nf: Val, is_rec: Val, has_reqs: Val) -> Val {
    if ens.is_none() {
        ""
    } else {
        let rparams = xal_contract_req_params(reqs, 0, vt0, tsigs, tenv, None);
        if head(rparams).is_none() {
            ""
        } else {
            let res_binder = "__xal_result";
            let let_binder = (if al_truthy(xal_expr_mentions_sym_work(ens, sym("result"))) { res_binder } else { "_" });
            let vt_req = xal_vt_add_nz_from_preds(reqs, vt0);
            let vt_ens = map_put(xal_vt_put_var(vt_req, sym("result"), ret_k), 8, res_binder);
            let ep_res = xal_contract_prop_list(ens, vt_ens, tsigs, tenv, None);
            if head(ep_res).is_none() {
                ""
            } else {
                let eprops = tail(ep_res);
                let ens_prop = if tail(eprops).is_none() {
                    head(eprops)
                } else {
                    xal_fold_infix("∧", tail(eprops), head(eprops))
                };
                let tpstr = xal_fmt_typed_params_loop(params, pkinds, None);
                let rstrs = tail(rparams);
                let all_binders = (if rstrs.is_none() { tpstr } else { (if (tpstr.len() == 0) { xal_join(rstrs, " ") } else { concat(tpstr, " ", xal_join(rstrs, " ")) }) });
                let pnames = xal_fmt_param_names(params, None);
                let rnames = (if al_truthy(has_reqs) { xal_join(xal_rec_req_names(reqs, 0, None), " ") } else { "" });
                let call_args = (if ((pnames.len() == 0) && (rnames.len() == 0)) { "" } else { (if (pnames.len() == 0) { rnames } else { (if (rnames.len() == 0) { pnames } else { concat(pnames, " ", rnames) }) }) });
                let call_rhs = if (call_args.len() == 0) {
                    concat(lname, "_typed")
                } else {
                    concat(lname, "_typed ", call_args)
                };
                let sig_binders = (if (all_binders.len() == 0) { "" } else { concat(" ", all_binders) });
                let unfold_callees = if (al_truthy(is_rec) || cg.is_none()) {
                    vec![concat(lname, "_typed")]
                } else {
                    {
                        let c_extra = xal_collect_calls_loop(xal_append_fast(reqs, ens), tsigs, None);
                        xal_collect_typed_callees_loop(xal_append_fast(cg.get(nm), c_extra), cg, nf, tsigs, map_put(HashMap::new(), nm, true), vec![concat(lname, "_typed")])
                    }
                };
                let proof_tac = if al_truthy(is_rec) {
                    concat("  fun_induction ", call_rhs, " <;> (try simp_all) <;>\n", "    repeat (first | rfl | split | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
                } else {
                    concat("  dsimp only [", xal_join(unfold_callees, ", "), "]; repeat (first | rfl | split | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
                };
                concat("set_option linter.unusedSimpArgs false in\n", "theorem ", lname, "_spec", sig_binders, " :\n", "    let ", let_binder, " := ", call_rhs, "\n", "    ", ens_prop, " := by\n", proof_tac, "#print axioms ", lname, "_spec\n\n")
            }
        }
    }
}

/// Translates a single `decreases` expression into a Lean well-founded termination measure (`.toNat` or `sizeOf`).
pub fn xal_dec_atom(expr: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    let r = xal_typed_expr(expr, vt, tsigs, tenv, None, None);
    if r.is_none() {
        None
    } else {
        let k = head(r);
        let s = tail(r);
        if al_eq(k, sym("int")) {
            if numberp(expr) {
                concat("Int.toNat ", s)
            } else {
                concat(s, ".toNat")
            }
        } else if (al_eq(k, sym("i64vec")) ||
            al_eq(k, sym("i32vec")) ||
            al_eq(k, sym("u8vec")) ||
            al_eq(k, sym("f32vec")) ||
            al_eq(k, sym("f64vec")) ||
            al_truthy(xal_list_kind_p(k)) ||
            (pairp(k) && al_truthy(xaln_tag_p(k, sym("data"))))) {
            concat("sizeOf ", s)
        } else {
            None
        }
    }
}

/// `(>= m 0)` obligations for every int-kinded `decreases` measure (list/vector/ADT sizes are never negative).
pub fn xal_dec_nonneg_obligations(decs: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if decs.is_none() {
        reverse(acc)
    } else {
        let r = xal_typed_expr(head(decs), vt, tsigs, tenv, None, None);
        xal_dec_nonneg_obligations(tail(decs), vt, tsigs, tenv, if ((!r.is_none()) && al_eq(head(r), sym("int"))) {
            cons(vec![sym(">="), head(decs), 0], acc)
        } else {
            acc
        })
    }
}

/// Translates all expressions in a `(decreases ...)` clause into Lean termination measure components.
pub fn xal_dec_list(decs: Val, vt: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if decs.is_none() {
        cons(true, reverse(acc))
    } else {
        let a = xal_dec_atom(head(decs), vt, tsigs, tenv);
        if a.is_none() {
            cons(None, None)
        } else {
            xal_dec_list(tail(decs), vt, tsigs, tenv, cons(a, acc))
        }
    }
}

/// Emits Lean `termination_by` and `decreasing_by` clauses from a function's `decreases` measure expressions.
pub fn xal_emit_termination_by(decs: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    xal_let_ok_nil((ms(xal_dec_list(decs, vt, tsigs, tenv, None)))(), if ms.is_none() {
        None
    } else {
        {
            let meas = (if tail(ms).is_none() { head(ms) } else { concat("(", xal_join(ms, ", "), ")") });
            concat("\ntermination_by ", meas, "\ndecreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)")
        }
    })
}

/// Checks whether any parameter has an inductive `data` type, enabling structural recursion without `decreases`.
pub fn xal_has_data_param_p(pkinds: Val) -> Val {
    if pkinds.is_none() {
        None
    } else {
        let k = head(pkinds);
        if (pairp(k) && al_truthy(xaln_tag_p(k, sym("data")))) {
            true
        } else {
            xal_has_data_param_p(tail(pkinds))
        }
    }
}

/// Removes a list of shadowed type-parameter symbols from a struct/data declaration map.
pub fn xal_map_del_syms(m: Val, syms: Val) -> Val {
    if (syms.is_none() || m.is_none()) {
        m
    } else {
        xal_map_del_syms((if m.contains_key(head(syms)) { map_del(m, head(syms)) } else { m }), tail(syms))
    }
}

/// Emits a native `<name>_typed` companion (and optional `<name>_spec` theorem); fails closed if a contracted fn cannot lower.
pub fn xal_try_emit_typed_defun(d: Val, tsigs: Val, tenv: Val, cg: Val, nf: Val, is_rec: Val, in_mutual: Val) -> Val {
    let nm = al_at(d, 0);
    let lname = xal_lean_ident(nm);
    let params = al_at(d, 1);
    let body = al_at(d, 2);
    let ptypes = al_at(d, 3);
    let ret_ty = al_at(d, 4);
    let reqs = al_at(d, 6);
    let ens = al_at(d, 7);
    let decs = al_at(d, 8);
    let fn_tparams = al_at(d, 12);
    let has_ens = (!ens.is_none());
    let has_contract = if (!reqs.is_none()) {
        true
    } else {
        (if al_truthy(has_ens) { has_ens } else { (!decs.is_none()) })
    };
    let fail_msg = concat("Lean verify error: cannot extract contract for ", nm.to_string());
    let smap = xal_map_del_syms(xal_tenv_smap(tenv), fn_tparams);
    let dmap = xal_map_del_syms(xal_tenv_dmap(tenv), fn_tparams);
    let tenv1 = if fn_tparams.is_none() {
        tenv
    } else {
        vec![smap, dmap, xal_tenv_vmap(tenv), xal_tenv_sop(tenv)]
    };
    let ret_k = if ((!fn_tparams.is_none()) && (!al_truthy(has_contract))) {
        None
    } else {
        xal_type_kind(ret_ty, smap, dmap)
    };
    if (ret_k.is_none() || body.is_none() || (al_truthy(is_rec) && al_truthy(in_mutual))) {
        if al_truthy(has_contract) {
            vec![None, fail_msg, tsigs]
        } else {
            vec![true, "", tsigs]
        }
    } else {
        let pks_res = xal_typed_param_kinds(ptypes, smap, dmap, None);
        if head(pks_res).is_none() {
            if al_truthy(has_contract) {
                vec![None, fail_msg, tsigs]
            } else {
                vec![true, "", tsigs]
            }
        } else {
            let pkinds = tail(pks_res);
            let rec_ok = if (!al_truthy(is_rec)) {
                true
            } else {
                (if (!decs.is_none()) { true } else { xal_has_data_param_p(pkinds) })
            };
            if (!al_truthy(rec_ok)) {
                if al_truthy(has_contract) {
                    vec![None, fail_msg, tsigs]
                } else {
                    vec![true, "", tsigs]
                }
            } else {
                let allow_big = (if pairp(ret_k) { xaln_tag_p(ret_k, sym("struct")) } else { None });
                let vt0 = xal_typed_bind_vars(params, pkinds, HashMap::new(), allow_big);
                let has_reqs = (!reqs.is_none());
                let rr_res = if al_truthy(has_reqs) {
                    xal_rec_req_binders(reqs, 0, vt0, tsigs, tenv1, None)
                } else {
                    cons(true, None)
                };
                if head(rr_res).is_none() {
                    if al_truthy(has_contract) {
                        vec![None, fail_msg, tsigs]
                    } else {
                        vec![true, "", tsigs]
                    }
                } else {
                    let vt = xal_vt_add_nz_from_preds(reqs, vt0);
                    let tsigs_body = map_put(tsigs, nm, cons(ret_k, pkinds));
                    let bres = xal_typed_progn(body, vt, tsigs_body, tenv1, ret_k);
                    if (bres.is_none() || (!(al_truthy(xal_kind_boundary_ok_p(head(bres), ret_k, None))))) {
                        if al_truthy(has_contract) {
                            vec![None, fail_msg, tsigs]
                        } else {
                            vec![true, "", tsigs]
                        }
                    } else {
                        let measure = (if decs.is_none() { "" } else { xal_emit_termination_by(decs, vt, tsigs_body, tenv1) });
                        let term_str = (if al_truthy(is_rec) { measure } else { "" });
                        if measure.is_none() {
                            if al_truthy(has_contract) {
                                vec![None, fail_msg, tsigs]
                            } else {
                                vec![true, "", tsigs]
                            }
                        } else {
                            let tpstr = xal_fmt_typed_params_loop(params, pkinds, None);
                            let rrstrs = tail(rr_res);
                            let all_pstr = (if rrstrs.is_none() { tpstr } else { (if (tpstr.len() == 0) { xal_join(rrstrs, " ") } else { concat(tpstr, " ", xal_join(rrstrs, " ")) }) });
                            let rstr = xal_kind_lean_type(ret_k);
                            let emit_body = tail(bres);
                            let tdef = if (all_pstr.len() == 0) {
                                concat("def ", lname, "_typed : ", rstr, " :=\n  ", emit_body, term_str, "\n\n")
                            } else {
                                concat("def ", lname, "_typed ", all_pstr, " : ", rstr, " :=\n  ", emit_body, term_str, "\n\n")
                            };
                            let mens = xal_dec_nonneg_obligations(decs, vt0, tsigs_body, tenv1, None);
                            let spec_ens = xal_append_fast(ens, mens);
                            let spec_thm = xal_try_emit_spec_theorem(lname, nm, params, pkinds, reqs, spec_ens, ret_k, vt0, tsigs_body, tenv1, cg, nf, is_rec, has_reqs);
                            if ((!spec_ens.is_none()) && (spec_thm.len() == 0)) {
                                vec![None, fail_msg, tsigs]
                            } else {
                                vec![true, concat(tdef, spec_thm), tsigs_body]
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Emits a non-recursive `AVal` function (with i64 guards) plus optional `_int`, `_typed`, and `_spec` companions.
pub fn xal_emit_nonfuel_defun(d: Val, nf: Val, tsigs: Val, tenv: Val, cg: Val) -> Val {
    let tres = xal_try_emit_typed_defun(d, tsigs, tenv, cg, nf, None, None);
    if (al_at(tres, 0)).is_none() {
        tres
    } else {
        let nm = al_at(d, 0);
        let lname = xal_lean_ident(nm);
        let params = al_at(d, 1);
        let body = al_at(d, 2);
        let smap = xal_tenv_smap(tenv);
        let dmap = xal_tenv_dmap(tenv);
        let doc = xal_emit_defun_doc(d, smap, dmap);
        let pstr = xal_fmt_params_loop(params, "AVal", None);
        let bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params));
        let head_2 = concat(doc, if (pstr.len() == 0) {
            concat("def ", lname, " : AVal :=\n  ", bstr, "\n\n")
        } else {
            concat("def ", lname, " ", pstr, " : AVal :=\n  ", bstr, "\n\n")
        });
        let ihead = if al_truthy(xal_defun_pure_int_p(d)) {
            {
                let ipstr = xal_fmt_params_loop(params, "Int", None);
                let ibstr = xal_emit_int_expr(head(body));
                if (ipstr.len() == 0) {
                    concat("def ", lname, "_int : Int :=\n  ", ibstr, "\n\n")
                } else {
                    concat("def ", lname, "_int ", ipstr, " : Int :=\n  ", ibstr, "\n\n")
                }
            }
        } else {
            ""
        };
        vec![true, concat(head_2, ihead, al_at(tres, 1)), al_at(tres, 2)]
    }
}

/// Emits a fuel-indexed recursive `AVal` function matching `fuel` (`0 => AVal.nil | fuel + 1 => ...`) for a `mutual` block.
pub fn xal_emit_mutual_defun(d: Val, nf: Val, tenv: Val) -> Val {
    let nm = al_at(d, 0);
    let lname = xal_lean_ident(nm);
    let params = al_at(d, 1);
    let body = al_at(d, 2);
    let smap = xal_tenv_smap(tenv);
    let dmap = xal_tenv_dmap(tenv);
    let doc = xal_emit_defun_doc(d, smap, dmap);
    let pstr = xal_fmt_params_loop(params, "AVal", None);
    let bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params));
    let sig = (if (pstr.len() == 0) { "(fuel : Nat)" } else { concat("(fuel : Nat) ", pstr) });
    concat(doc, "def ", lname, " ", sig, " : AVal :=\n", "  match fuel with\n", "  | 0 => AVal.nil\n", "  | fuel + 1 =>\n", "    ", bstr, "\n\n")
}

/// Emits a non-cyclic `AVal` wrapper function that forwards `(fuel : Nat)` to recursive callees without decrementing it.
pub fn xal_emit_wrapper_defun(d: Val, nf: Val, tenv: Val) -> Val {
    let nm = al_at(d, 0);
    let lname = xal_lean_ident(nm);
    let params = al_at(d, 1);
    let body = al_at(d, 2);
    let smap = xal_tenv_smap(tenv);
    let dmap = xal_tenv_dmap(tenv);
    let doc = xal_emit_defun_doc(d, smap, dmap);
    let pstr = xal_fmt_params_loop(params, "AVal", None);
    let bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params));
    let sig = (if (pstr.len() == 0) { "(fuel : Nat)" } else { concat("(fuel : Nat) ", pstr) });
    concat(doc, "def ", lname, " ", sig, " : AVal :=\n  ", bstr, "\n\n")
}

/// Emit one non-fuel Lean definition inside a scratch arena and return its Lean text plus any newly registered typed signature entry.
pub fn xal_emit_nonfuel_defun_arena(d: Val, nf: Val, tsigs: Val, tenv: Val, cg: Val) -> Val {
    {
        // with-arena
        let res = xal_emit_nonfuel_defun(d, nf, tsigs, tenv, cg);
        if (al_at(res, 0)).is_none() {
            vec![None, al_at(res, 1), None]
        } else {
            let nm = al_at(d, 0);
            let ts2 = al_at(res, 2);
            let sig = (if ((!(al_eq(ts2, tsigs))) && ts2.contains_key(nm)) { cons(nm, ts2.get(nm)) } else { None });
            vec![true, al_at(res, 1), sig]
        }
    }
}

/// Emits all acyclic non-fuel definitions in topological order while accumulating typed signatures in `tsigs`.
pub fn xal_emit_nonfuel_defuns_loop(defuns: Val, nf: Val, tsigs: Val, tenv: Val, cg: Val, acc: Val) -> Val {
    if defuns.is_none() {
        vec![true, bytes_concat(reverse(acc)), tsigs]
    } else {
        let res = xal_emit_nonfuel_defun_arena(head(defuns), nf, tsigs, tenv, cg);
        if (al_at(res, 0)).is_none() {
            vec![None, al_at(res, 1), tsigs]
        } else {
            let sig = al_at(res, 2);
            let tsigs2 = (if sig.is_none() { tsigs } else { map_put(tsigs, head(sig), tail(sig)) });
            xal_emit_nonfuel_defuns_loop(tail(defuns), nf, tsigs2, tenv, cg, cons(al_at(res, 1), acc))
        }
    }
}

/// Emits either a mutual-block (`kind=2`) or wrapper-block list of fuel-indexed `AVal` functions.
pub fn xal_emit_defuns_loop(defuns: Val, kind: Val, nf: Val, tenv: Val, acc: Val) -> Val {
    if defuns.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = {
            match kind {
                2 => {
                    xal_emit_mutual_defun(head(defuns), nf, tenv)
                }
                _ => {
                    xal_emit_wrapper_defun(head(defuns), nf, tenv)
                }
            }
        };
        xal_emit_defuns_loop(tail(defuns), kind, nf, tenv, cons(s, acc))
    }
}

/// Attempt typed Lean emission for a recursive or mutual function inside a scratch arena, returning its Lean text and newly registered signature if accepted.
pub fn xal_emit_rec_typed_arena(d: Val, cyc: Val, cg: Val, nf: Val, tsigs: Val, tenv: Val) -> Val {
    {
        // with-arena
        let nm = al_at(d, 0);
        let is_rec = cyc.contains_key(nm);
        let in_mut = al_eq(cyc.get(nm), sym("mutual"));
        let res = xal_try_emit_typed_defun(d, tsigs, tenv, cg, nf, is_rec, in_mut);
        if (al_at(res, 0)).is_none() {
            vec![None, al_at(res, 1), None]
        } else {
            let ts2 = al_at(res, 2);
            let sig = (if ((!(al_eq(ts2, tsigs))) && ts2.contains_key(nm)) { cons(nm, ts2.get(nm)) } else { None });
            vec![true, al_at(res, 1), sig]
        }
    }
}

/// Attempts to emit native `_typed` companions and `_spec` theorems for fuel-indexed functions (via `decreases` or structural ADT).
pub fn xal_emit_rec_typed_loop(defuns: Val, cyc: Val, cg: Val, nf: Val, tsigs: Val, tenv: Val, acc: Val) -> Val {
    if defuns.is_none() {
        vec![true, bytes_concat(reverse(acc)), tsigs]
    } else {
        let res = xal_emit_rec_typed_arena(head(defuns), cyc, cg, nf, tsigs, tenv);
        if (al_at(res, 0)).is_none() {
            vec![None, al_at(res, 1), tsigs]
        } else {
            let sig = al_at(res, 2);
            let tsigs2 = (if sig.is_none() { tsigs } else { map_put(tsigs, head(sig), tail(sig)) });
            xal_emit_rec_typed_loop(tail(defuns), cyc, cg, nf, tsigs2, tenv, cons(al_at(res, 1), acc))
        }
    }
}

/// Law / verify-theorem emission
/// Checks whether both sides of a `law`/`verify-theorem` stay within pure-Int arithmetic to select `Int` vs `AVal` binders.
pub fn xal_law_is_int_p(vars: Val, lhs: Val, rhs: Val) -> Val {
    (if al_truthy(xal_pure_int_expr_p(lhs, vars)) { xal_pure_int_expr_p(rhs, vars) } else { None })
}

/// Collects transitive non-fuel user-defined function names called by a law so Lean's `simp` can unfold them safely.
pub fn xal_law_callees_bfs(work: Val, cg: Val, nf: Val, seen: Val, acc: Val) -> Val {
    if work.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(work);
        let rem = tail(work);
        if (seen.contains_key(fn_) || nf.contains_key(fn_)) {
            xal_law_callees_bfs(rem, cg, nf, seen, acc)
        } else {
            let next = cg.get(fn_);
            xal_law_callees_bfs(xal_rev_append(next, rem), cg, nf, map_put(seen, fn_, true), cons(xal_lean_ident(fn_), acc))
        }
    }
}

/// Emits a `theorem law_<name>` equality proof (with `#print axioms`) over either unboxed `Int` or `AVal` parameters.
pub fn xal_emit_law(form: Val, nf: Val, def_map: Val, cg: Val, tenv: Val) -> Val {
    let lname = xal_lean_ident(nth(1, form));
    let vars = nth(2, form);
    let lhs = nth(3, form);
    let rhs = nth(4, form);
    let is_int = if al_truthy(xal_proper_list_p(vars)) {
        (if al_truthy(xal_all_symbols_p(vars)) { xal_law_is_int_p(vars, lhs, rhs) } else { None })
    } else {
        None
    };
    if al_truthy(is_int) {
        let pstr = xal_fmt_params_loop(vars, "Int", None);
        let lstr = xal_emit_expr(lhs, nf, vars, tenv, vars);
        let rstr = xal_emit_expr(rhs, nf, vars, tenv, vars);
        concat("set_option linter.unusedSimpArgs false in\n", "theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  first\n", "  | simp [Int.mul_add, Int.add_mul, Int.add_assoc, Int.add_comm, Int.mul_comm, Int.mul_assoc]\n", "  | (simp; omega)\n", "#print axioms law_", lname, "\n\n")
    } else {
        let pstr = xal_fmt_params_loop(vars, "AVal", None);
        let lstr = xal_emit_expr(lhs, nf, None, tenv, vars);
        let rstr = xal_emit_expr(rhs, nf, None, tenv, vars);
        let direct = xal_collect_calls_loop(vec![lhs, rhs], def_map, None);
        let unfolds = if direct.is_none() {
            None
        } else {
            xal_law_callees_bfs(direct, cg, nf, HashMap::new(), None)
        };
        if unfolds.is_none() {
            concat("theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  simp\n", "#print axioms law_", lname, "\n\n")
        } else {
            concat("set_option linter.unusedSimpArgs false in\n", "theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  simp [", xal_join(unfolds, ", "), "]\n", "#print axioms law_", lname, "\n\n")
        }
    }
}

/// Emits Lean theorem blocks for all collected `law`, `bidi-law`, and `verify-theorem` declarations.
pub fn xal_emit_laws_loop(laws: Val, nf: Val, def_map: Val, cg: Val, tenv: Val, acc: Val) -> Val {
    if laws.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_emit_laws_loop(tail(laws), nf, def_map, cg, tenv, cons(xal_emit_law(head(laws), nf, def_map, cg, tenv), acc))
    }
}

/// Partitions functions into non-fuel, mutual-fuel, and wrapper-fuel buckets for Lean emission ordering.
pub fn xal_split_defuns_loop(defuns: Val, nf: Val, mut_: Val, nonf: Val, mutf: Val, wrapf: Val) -> Val {
    if defuns.is_none() {
        (reverse(nonf), reverse(mutf), reverse(wrapf))
    } else {
        let d = head(defuns);
        let nm = al_at(d, 0);
        if (!nf.contains_key(nm)) {
            xal_split_defuns_loop(tail(defuns), nf, mut_, cons(d, nonf), mutf, wrapf)
        } else if mut_.contains_key(nm) {
            xal_split_defuns_loop(tail(defuns), nf, mut_, nonf, cons(d, mutf), wrapf)
        } else {
            xal_split_defuns_loop(tail(defuns), nf, mut_, nonf, mutf, cons(d, wrapf))
        }
    }
}

/// F6 Audit Validation: Duplicate Match Pattern Vars & Post-Sanitization Identifier Collisions
/// Validates each arm of an `(or ...)` pattern independently against outer pattern variables for duplicates.
pub fn xal_check_dup_pvars_or(arms: Val, seen: Val, vmap: Val, smap: Val) -> Val {
    if arms.is_none() {
        cons(true, seen)
    } else {
        xal_let_ok((r(xal_check_dup_pvars_pat(head(arms), seen, vmap, smap)))(), xal_check_dup_pvars_or(tail(arms), seen, vmap, smap))
    }
}

/// Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative), mirroring
/// the compiler's binder-consistency rule.
pub fn xal_or_alt_vars(pat: Val, vmap: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) ||
            ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            acc
        } else {
            map_put(acc, pat, true)
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
            acc
        } else if al_eq(head(pat), sym("or")) {
            if pairp(tail(pat)) {
                xal_or_alt_vars(head(tail(pat)), vmap, acc)
            } else {
                acc
            }
        } else {
            xal_or_alt_vars_list(tail(pat), vmap, acc)
        }
    } else {
        acc
    }
}

/// Folds `xal-or-alt-vars` over the sub-patterns of a compound pattern.
pub fn xal_or_alt_vars_list(pats: Val, vmap: Val, acc: Val) -> Val {
    if pairp(pats) {
        xal_or_alt_vars_list(tail(pats), vmap, xal_or_alt_vars(head(pats), vmap, acc))
    } else {
        acc
    }
}

/// Tests whether every key of a variable list is present in a variable map.
pub fn xal_keys_in_p(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        true
    } else if m.contains_key(head(ks)) {
        xal_keys_in_p(tail(ks), m)
    } else {
        None
    }
}

/// Rejects an empty `(or)` and `or` alternatives that bind different variables (the compiler's compile errors), so
/// an alternative's body can never silently read an outer binding.
pub fn xal_check_or_alts_sym(arms: Val, vmap: Val) -> Val {
    if arms.is_none() {
        cons(None, "Match error: invalid or-pattern")
    } else {
        let ref_ = xal_or_alt_vars(head(arms), vmap, HashMap::new());
        xal_check_or_alts_sym_loop(tail(arms), vmap, ref_)
    }
}

/// Compares each remaining `or` alternative's bound-variable set with the first alternative's.
pub fn xal_check_or_alts_sym_loop(arms: Val, vmap: Val, ref_: Val) -> Val {
    if arms.is_none() {
        cons(true, None)
    } else {
        let vs = xal_or_alt_vars(head(arms), vmap, HashMap::new());
        if ((vs.len() == ref_.len()) && al_truthy(xal_keys_in_p(map_keys(vs), ref_))) {
            xal_check_or_alts_sym_loop(tail(arms), vmap, ref_)
        } else {
            cons(None, "Match error: or-pattern alternatives must bind identical variables")
        }
    }
}

/// Checks a sequence of sub-patterns for duplicate variable bindings after Lean identifier sanitization.
pub fn xal_check_dup_pvars_list(pats: Val, seen: Val, vmap: Val, smap: Val) -> Val {
    if pats.is_none() {
        cons(true, seen)
    } else {
        xal_let_ok((r(xal_check_dup_pvars_pat(head(pats), seen, vmap, smap)))(), xal_check_dup_pvars_list(tail(pats), r, vmap, smap))
    }
}

/// Rejects duplicate pattern variables (including post-sanitization Lean ident collisions) within a single `match` pattern.
pub fn xal_check_dup_pvars_pat(pat: Val, seen: Val, vmap: Val, smap: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        cons(true, seen)
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) ||
            ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            cons(true, seen)
        } else {
            let lid = xal_lean_ident(pat);
            if seen.contains_key(lid) {
                cons(
                    None,
                    concat("Match error: duplicate pattern variable '", pat.to_string(), "' (Lean ident '", lid, "')")
                )
            } else {
                cons(true, map_put(seen, lid, pat.to_string()))
            }
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        let hd = head(pat);
        let args = tail(pat);
        if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
            cons(true, seen)
        } else if al_eq(hd, sym("or")) {
            xal_let_ok((_sym(xal_check_or_alts_sym(args, vmap)))(), xal_check_dup_pvars_or(args, seen, vmap, smap))
        } else {
            xal_check_dup_pvars_list(args, seen, vmap, smap)
        }
    } else {
        cons(true, seen)
    }
}

/// Flattens `(or ...)` patterns in `match` clauses into `(vec pat has-guard from-or)` entries for exhaustiveness checking.
pub fn xal_expand_match_clauses_chk_work(work: Val, acc: Val) -> Val {
    if work.is_none() {
        cons(true, reverse(acc))
    } else {
        let item = head(work);
        let cl = al_at(item, 0);
        let from_or = al_at(item, 1);
        let sr = xal_split_match_clause(cl);
        if (al_at(sr, 0)).is_none() {
            cons(None, None)
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && al_truthy(xaln_tag_p(pat, sym("or")))) {
                if tail(pat).is_none() {
                    cons(None, None)
                } else {
                    xal_expand_match_clauses_chk_work(xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(work)), acc)
                }
            } else {
                xal_expand_match_clauses_chk_work(tail(work), cons(vec![pat, hasg, from_or], acc))
            }
        }
    }
}

/// Tags and expands raw `match` clauses before running the static exhaustiveness check.
pub fn xal_expand_match_clauses_chk(clauses: Val, acc: Val) -> Val {
    xal_expand_match_clauses_chk_work(xal_tag_match_clauses(clauses, None, None), acc)
}

/// Tests whether a pattern matches a literal boolean (`t`, `nil`, `'t`, or `'nil`).
pub fn xal_pat_bool_lit_p(pat: Val) -> Val {
    if pat.is_none() {
        true
    } else {
        if al_eq(pat, true) {
            true
        } else {
            if pairp(pat) {
                if al_truthy(xal_proper_list_p(pat)) {
                    if al_truthy(xaln_tag_p(pat, sym("quote"))) {
                        ((xal_proper_list_len(pat) == 2) && (head(tail(pat)).is_none() || al_eq(head(tail(pat)), true)))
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

/// Identifies the parent `data` type name if a pattern matches a declared ADT constructor.
pub fn xal_pat_adt_type(pat: Val, vmap: Val) -> Val {
    if (symbolp(pat) &&
        (!vmap.is_none()) &&
        vmap.contains_key(pat) &&
        (al_at(vmap.get(pat), 2)).is_none()) {
        al_at(vmap.get(pat), 0)
    } else if (pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        symbolp(head(pat)) &&
        (!vmap.is_none()) &&
        vmap.contains_key(head(pat))) {
        al_at(vmap.get(head(pat)), 0)
    } else {
        None
    }
}

/// Walks expanded `match` arms to enforce exhaustiveness for ADTs, booleans, and `:when`-guarded matches.
pub fn xal_match_exhaust_step(cls: Val, has_adt: Val, cov_wild: Val, ung_bt: Val, ung_bf: Val, saw_guard: Val, prev_cov: Val, adt_type: Val, mixed_adt: Val, ung_adts: Val, only_bool: Val, tenv: Val) -> Val {
    if cls.is_none() {
        let vmap = xal_tenv_vmap(tenv);
        let dmap = xal_tenv_dmap(tenv);
        let adt_cov = if (!adt_type.is_none()) {
            if (!al_truthy(mixed_adt)) {
                if (!dmap.is_none()) {
                    if dmap.contains_key(adt_type) {
                        xal_all_variants_covered_p(al_at(dmap.get(adt_type), 1), ung_adts)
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
        let bool_cov = (if al_truthy(only_bool) { (if al_truthy(ung_bt) { ung_bf } else { None }) } else { None });
        if al_truthy(saw_guard) {
            if (al_truthy(cov_wild) || al_truthy(adt_cov) || al_truthy(bool_cov)) {
                cons(true, None)
            } else {
                cons(None, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
            }
        } else if (al_truthy(has_adt) && (!al_truthy(cov_wild)) && (!al_truthy(adt_cov))) {
            cons(None, "Lean verify error: non-exhaustive ADT match")
        } else if (al_truthy(only_bool) &&
            (al_truthy(ung_bt) || al_truthy(ung_bf)) &&
            (!al_truthy(cov_wild)) &&
            (!al_truthy(bool_cov))) {
            cons(None, "Lean verify error: non-exhaustive Bool match")
        } else {
            cons(true, None)
        }
    } else {
        let item = head(cls);
        let pat = al_at(item, 0);
        let hasg = al_at(item, 1);
        let from_or = al_at(item, 2);
        let is_or_t_else = (if al_truthy(from_or) { xal_pat_or_lit_t_p(pat) } else { None });
        if (al_truthy(has_adt) && al_truthy(is_or_t_else)) {
            cons(None, "Lean verify error: t inside (or ...) is not an ADT wildcard")
        } else {
            let is_last = tail(cls).is_none();
            let vmap = xal_tenv_vmap(tenv);
            let dmap = xal_tenv_dmap(tenv);
            let irref = (if al_truthy(is_or_t_else) { None } else { xal_pat_irrefutable_p(pat, tenv) });
            let atp = xal_pat_adt_type(pat, vmap);
            let nadt = (if adt_type.is_none() { atp } else { adt_type });
            let nmixed = if al_truthy(mixed_adt) {
                mixed_adt
            } else {
                ((!adt_type.is_none()) && ((!atp.is_none()) && (!(al_eq(adt_type, atp)))))
            };
            let adt_done = if (!nadt.is_none()) {
                if (!al_truthy(nmixed)) {
                    if (!dmap.is_none()) {
                        if dmap.contains_key(nadt) {
                            xal_all_variants_covered_p(al_at(dmap.get(nadt), 1), ung_adts)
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
                    cons(None, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
                } else {
                    let nb = if al_truthy(only_bool) {
                        (if al_truthy(irref) { irref } else { xal_pat_bool_lit_p(pat) })
                    } else {
                        None
                    };
                    xal_match_exhaust_step(tail(cls), has_adt, cov_wild, ung_bt, ung_bf, true, now_prev, nadt, nmixed, ung_adts, nb, tenv)
                }
            } else {
                let is_wc = if al_truthy(irref) {
                    irref
                } else {
                    (if al_truthy(has_adt) { ((!al_truthy(from_or)) && al_eq(pat, true)) } else { None })
                };
                let bl = xal_pat_bool_lit(pat);
                let nbt = (if al_truthy(ung_bt) { ung_bt } else { al_eq(bl, sym("bool_true")) });
                let nbf = (if al_truthy(ung_bf) { ung_bf } else { al_eq(bl, sym("bool_false")) });
                let cv = xal_pat_top_ctor_covered(pat, tenv);
                let nuadts = (if cv.is_none() { ung_adts } else { map_put(ung_adts, cv, true) });
                let nb = if al_truthy(only_bool) {
                    (if al_truthy(is_wc) { is_wc } else { (!bl.is_none()) })
                } else {
                    None
                };
                xal_match_exhaust_step(tail(cls), has_adt, (if al_truthy(cov_wild) { cov_wild } else { is_wc }), nbt, nbf, saw_guard, now_prev, nadt, nmixed, nuadts, nb, tenv)
            }
        }
    }
}

/// Proves two patterns can never match the same value (different constructors, literals or vector arities at some
/// common position); nil means they may overlap.
pub fn xal_pats_disjoint_p(p1: Val, p2: Val, vmap: Val) -> Val {
    let c1 = xal_pat_ctor_name(p1, vmap);
    let c2 = xal_pat_ctor_name(p2, vmap);
    if ((!c1.is_none()) && (!c2.is_none())) {
        if al_eq(c1, c2) {
            if pairp(p1) {
                (if pairp(p2) { xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap) } else { None })
            } else {
                None
            }
        } else {
            true
        }
    } else if (numberp(p1) && numberp(p2)) {
        (!(p1 == p2))
    } else if (stringp(p1) && stringp(p2)) {
        (!(p1 == p2))
    } else if ((p1.is_none() && al_eq(p2, true)) || (al_eq(p1, true) && p2.is_none())) {
        true
    } else if (pairp(p1) &&
        pairp(p2) &&
        al_eq(head(p1), sym("cons")) &&
        al_eq(head(p2), sym("cons")) &&
        (xal_proper_list_len(p1) == 3) &&
        (xal_proper_list_len(p2) == 3)) {
        xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
    } else if (pairp(p1) &&
        pairp(p2) &&
        al_eq(head(p1), sym("vec")) &&
        al_eq(head(p2), sym("vec")) &&
        al_truthy(xal_proper_list_p(p1)) &&
        al_truthy(xal_proper_list_p(p2))) {
        if (xal_proper_list_len(p1) == xal_proper_list_len(p2)) {
            xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
        } else {
            true
        }
    } else if (pairp(p1) &&
        pairp(p2) &&
        al_eq(head(p1), sym("list")) &&
        al_eq(head(p2), sym("list")) &&
        al_truthy(xal_proper_list_p(p1)) &&
        al_truthy(xal_proper_list_p(p2))) {
        if (xal_proper_list_len(p1) == xal_proper_list_len(p2)) {
            xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
        } else {
            true
        }
    } else if ((al_truthy(xal_pat_seq_kind_p(p1, sym("list"))) &&
            al_truthy(xal_pat_seq_kind_p(p2, sym("vec")))) ||
        (al_truthy(xal_pat_seq_kind_p(p1, sym("vec"))) &&
            al_truthy(xal_pat_seq_kind_p(p2, sym("list"))))) {
        true
    } else {
        None
    }
}

/// Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
pub fn xal_pat_seq_kind_p(p: Val, kind: Val) -> Val {
    if pairp(p) {
        if symbolp(head(p)) {
            if al_eq(kind, sym("vec")) {
                al_eq(head(p), sym("vec"))
            } else {
                (al_eq(head(p), sym("cons")) || al_eq(head(p), sym("list")))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Tests whether some pair of corresponding sub-patterns is disjoint.
pub fn xal_pats_disjoint_list_p(ps1: Val, ps2: Val, vmap: Val) -> Val {
    if ((!pairp(ps1)) || (!pairp(ps2))) {
        None
    } else if al_truthy(xal_pats_disjoint_p(head(ps1), head(ps2), vmap)) {
        true
    } else {
        xal_pats_disjoint_list_p(tail(ps1), tail(ps2), vmap)
    }
}

/// Returns the ADT constructor a pattern requires (nullary symbol or constructor head), or nil.
pub fn xal_pat_ctor_name(pat: Val, vmap: Val) -> Val {
    if vmap.is_none() {
        None
    } else if (symbolp(pat) &&
        (!pat.is_none()) &&
        vmap.contains_key(pat) &&
        (al_at(vmap.get(pat), 2)).is_none()) {
        pat
    } else if (pairp(pat) && symbolp(head(pat)) && vmap.contains_key(head(pat))) {
        head(pat)
    } else {
        None
    }
}

/// Tests whether an alternative is disjoint from every alternative in a list.
pub fn xal_pat_disjoint_all_p(p: Val, ps: Val, vmap: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(xal_pats_disjoint_p(p, head(ps), vmap)) {
        xal_pat_disjoint_all_p(p, tail(ps), vmap)
    } else {
        None
    }
}

/// Tests whether the alternatives of an `or` pattern are pairwise disjoint.
pub fn xal_or_alts_disjoint_p(alts: Val, vmap: Val) -> Val {
    if alts.is_none() {
        true
    } else if al_truthy(xal_pat_disjoint_all_p(head(alts), tail(alts), vmap)) {
        xal_or_alts_disjoint_p(tail(alts), vmap)
    } else {
        None
    }
}

/// A guarded `or` arm tests its guard only with the first matching alternative (the per-alternative expansion would
/// retry later ones), so a variable-binding guarded `or` must have pairwise disjoint alternatives or fail closed.
pub fn xal_check_guarded_or(pat: Val, hasg: Val, vmap: Val) -> Val {
    if (al_truthy(hasg) &&
        pairp(pat) &&
        al_truthy(xal_proper_list_p(pat)) &&
        al_truthy(xaln_tag_p(pat, sym("or"))) &&
        ((xal_or_alt_vars(pat, vmap, HashMap::new())).len() > 0) &&
        (!(al_truthy(xal_or_alts_disjoint_p(tail(pat), vmap))))) {
        cons(
            None,
            "Lean verify error: guarded or-pattern alternatives that bind variables must be disjoint"
        )
    } else {
        cons(true, None)
    }
}

/// Checks every arm of a `match` for duplicate pattern variables and queues guards and bodies for nested match checks.
pub fn xal_check_match_dups_clauses(clauses: Val, vmap: Val, smap: Val, stk: Val, tenv: Val) -> Val {
    if clauses.is_none() {
        cons(true, stk)
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xal_check_match_dups_clauses(tail(clauses), vmap, smap, stk, tenv)
        } else {
            let sr = xal_split_match_clause(cl);
            let pat = (if al_truthy(al_at(sr, 0)) { al_at(sr, 1) } else { head(cl) });
            let hasg = (if al_truthy(al_at(sr, 0)) { al_at(sr, 2) } else { None });
            let guard = al_at(sr, 3);
            let body = (if al_truthy(al_at(sr, 0)) { al_at(sr, 4) } else { tail(cl) });
            xal_let_ok((pr(xal_check_dup_pvars_pat(pat, HashMap::new(), vmap, smap)))(), {
                let stk0 = (if al_truthy(hasg) { cons(guard, stk) } else { stk });
                let stk1 = (if al_truthy(xal_proper_list_p(body)) { xal_rev_append(body, stk0) } else { stk0 });
                xal_check_match_dups_clauses(tail(clauses), vmap, smap, stk1, tenv)
            })
        }
    }
}

/// Iteratively audits all `match` expressions in a worklist for exhaustiveness and duplicate pattern variables.
pub fn xal_check_match_dups_loop(stk: Val, tenv: Val) -> Val {
    if stk.is_none() {
        cons(true, None)
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if (!pairp(expr)) {
            xal_check_match_dups_loop(rem, tenv)
        } else {
            let hd = head(expr);
            let vmap = xal_tenv_vmap(tenv);
            let smap = xal_tenv_smap(tenv);
            if (!symbolp(hd)) {
                let stk1 = (if al_truthy(xal_proper_list_p(expr)) { xal_rev_append(expr, rem) } else { rem });
                xal_check_match_dups_loop(stk1, tenv)
            } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
                xal_check_match_dups_loop(rem, tenv)
            } else if (al_eq(hd, sym("match")) && al_truthy(xal_proper_list_p(expr)) && pairp(tail(expr))) {
                let cls = tail(tail(expr));
                let er = xal_expand_match_clauses_chk(cls, None);
                if head(er).is_none() {
                    cons(None, "Lean verify error: malformed match clause")
                } else {
                    xal_let_ok((exr(xal_match_exhaust_step(tail(er), xal_match_has_adt_p(cls, vmap), None, None, None, None, None, None, None, HashMap::new(), true, tenv)))(), {
                        let stk1 = cons(head(tail(expr)), rem);
                        xal_let_ok((cr(xal_check_match_dups_clauses(cls, vmap, smap, stk1, tenv)))(), xal_check_match_dups_loop(cr, tenv))
                    })
                }
            } else {
                let stk1 = (if al_truthy(xal_proper_list_p(tail(expr))) { xal_rev_append(tail(expr), rem) } else { rem });
                xal_check_match_dups_loop(stk1, tenv)
            }
        }
    }
}

/// Collects all pure function bodies, contracts, law sides, and top-level expressions into a uniform audit worklist.
pub fn xal_collect_match_stk_loop(forms: Val, tmap: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let drec = xal_parse_defun_form_with(f, tmap);
        if (!drec.is_none()) {
            if al_eq(al_at(drec, 9), sym("effect")) {
                xal_collect_match_stk_loop(tail(forms), tmap, acc)
            } else {
                let acc1 = xal_rev_append(al_at(drec, 6), xal_rev_append(al_at(drec, 7), xal_rev_append(al_at(drec, 8), xal_rev_append(al_at(drec, 2), acc))));
                xal_collect_match_stk_loop(tail(forms), tmap, acc1)
            }
        } else if ((!(xal_parse_defstruct_form_with(f, tmap)).is_none()) ||
            (!xal_parse_data_form(f).is_none()) ||
            (pairp(f) && (al_truthy(xaln_tag_p(f, sym("export"))) || al_truthy(xaln_tag_p(f, sym("type")))))) {
            xal_collect_match_stk_loop(tail(forms), tmap, acc)
        } else if (pairp(f) &&
            (al_truthy(xaln_tag_p(f, sym("law"))) ||
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) ||
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) &&
            (xal_proper_list_len(f) >= 5) &&
            symbolp(head(tail(f)))) {
            xal_collect_match_stk_loop(tail(forms), tmap, cons(nth(3, f), cons(nth(4, f), acc)))
        } else {
            xal_collect_match_stk_loop(tail(forms), tmap, cons(f, acc))
        }
    }
}

/// Top-level entry running pattern-variable uniqueness and match-exhaustiveness audits across a whole program.
pub fn xal_check_match_dups_forms(forms: Val, tmap: Val, tenv: Val) -> Val {
    xal_check_match_dups_loop(xal_collect_match_stk_loop(forms, tmap, None), tenv)
}

/// Ensures a list of parameter, field, or law variable symbols remains pairwise distinct after Lean identifier sanitization.
pub fn xal_check_unique_sanitized_syms(syms: Val, seen: Val, ctx: Val) -> Val {
    if syms.is_none() {
        cons(true, None)
    } else {
        let s = head(syms);
        let lid = xal_lean_ident(s);
        if seen.contains_key(lid) {
            cons(
                None,
                concat("Lean identifier collision in ", ctx, ": '", s.to_string(), "' -> '", lid, "' (conflicts with '", seen.get(lid).to_string(), "')")
            )
        } else {
            xal_check_unique_sanitized_syms(tail(syms), map_put(seen, lid, s), ctx)
        }
    }
}

/// Registers a sanitized top-level Lean name and rejects collisions with earlier top-level or generated sibling names.
pub fn xal_reg_top_name(lid: Val, desc: Val, seen_top: Val, seen_sibs: Val) -> Val {
    if seen_top.contains_key(lid) {
        cons(
            None,
            concat("Lean identifier collision: '", lid, "' (", desc, " conflicts with ", seen_top.get(lid), ")")
        )
    } else if ((!seen_sibs.is_none()) && seen_sibs.contains_key(lid)) {
        cons(
            None,
            concat("Lean identifier collision: '", lid, "' (", desc, " conflicts with generated ", seen_sibs.get(lid), ")")
        )
    } else {
        cons(true, map_put(seen_top, lid, desc))
    }
}

/// Verifies that every generated struct getter and `-with-` updater sanitizes to a unique top-level Lean name.
pub fn xal_check_struct_op_names(sn: Val, fields: Val, seen_top: Val) -> Val {
    if fields.is_none() {
        cons(true, seen_top)
    } else {
        let fn_ = head(fields);
        let an = xal_lean_ident(xal_struct_op_sym_get(sn, fn_));
        let un = xal_lean_ident(xal_struct_op_sym_set(sn, fn_));
        let sl = xal_lean_ident(sn);
        let fl = xal_lean_ident(fn_);
        xal_let_ok((r1(xal_reg_top_name(an, concat("struct accessor ", sl, ".", fl), seen_top, None)))(r2(xal_reg_top_name(un, concat("struct updater ", sl, ".", fl), r1, None))), xal_check_struct_op_names(sn, tail(fields), r2))
    }
}

/// Checks that all ADT constructor names and their field names stay collision-free after Lean sanitization.
pub fn xal_check_variants_sanitized(tname: Val, vs: Val, seen_vars: Val) -> Val {
    if vs.is_none() {
        cons(true, seen_vars)
    } else {
        let v = head(vs);
        let vn = al_at(v, 0);
        let lv = xal_lean_variant_ident(vn);
        if seen_vars.contains_key(lv) {
            let prev = seen_vars.get(lv);
            cons(
                None,
                concat("Lean identifier collision for data variant '", vn.to_string(), "' -> '", lv, "' (conflicts with '", tail(prev).to_string(), "' in ", head(prev).to_string(), ")")
            )
        } else {
            xal_let_ok((fr(xal_check_unique_sanitized_syms(al_at(v, 1), HashMap::new(), concat("variant ", vn.to_string(), " field"))))(), xal_check_variants_sanitized(tname, tail(vs), map_put(seen_vars, lv, cons(tname, vn))))
        }
    }
}

/// Audits all struct and data declarations for post-sanitization collisions among types, variants, fields, and struct ops.
pub fn xal_check_tdecls_collisions(tdecls: Val, seen_types: Val, seen_vars: Val, seen_top: Val) -> Val {
    if tdecls.is_none() {
        vec![true, seen_top]
    } else {
        let td = head(tdecls);
        let kind = head(td);
        let rec = tail(td);
        let tn = al_at(rec, 0);
        let lt = xal_lean_type_ident(tn);
        if (seen_types.contains_key(lt) || seen_top.contains_key(lt)) {
            vec![None, concat("Lean identifier collision for type '", tn.to_string(), "' -> '", lt, "'"), None]
        } else {
            let st1 = map_put(seen_types, lt, tn);
            let top1 = map_put(seen_top, lt, concat("type ", tn.to_string()));
            if al_eq(kind, sym("data")) {
                xal_let_ok_or(xal_fail_vec3, (vr(xal_check_variants_sanitized(tn, al_at(rec, 1), seen_vars)))(), xal_check_tdecls_collisions(tail(tdecls), st1, vr, top1))
            } else {
                let fields = al_at(rec, 1);
                xal_let_ok_or(xal_fail_vec3, (fr(xal_check_unique_sanitized_syms(fields, HashMap::new(), concat("struct ", tn.to_string(), " field"))))(), {
                    let mk_ln = xal_lean_ident(xal_struct_op_sym_make(tn));
                    let p_ln = xal_lean_ident(xal_struct_op_sym_pred(tn));
                    xal_let_ok_or(xal_fail_vec3, (r1(xal_reg_top_name(mk_ln, concat("struct ", mk_ln), top1, None)))(
                        r2(xal_reg_top_name(p_ln, concat("struct ", p_ln), r1, None)),
                        r3(xal_check_struct_op_names(tn, fields, r2))
                    ), xal_check_tdecls_collisions(tail(tdecls), st1, seen_vars, r3))
                })
            }
        }
    }
}

/// Reserves a generated `_int`, `_typed`, or `_spec` sibling identifier and rejects clashes with any declaration.
pub fn xal_reg_sibling_name(sib: Val, desc: Val, seen_top: Val, seen_sibs: Val) -> Val {
    if seen_top.contains_key(sib) {
        cons(
            None,
            concat("Lean identifier collision: generated ", desc, " '", sib, "' conflicts with ", seen_top.get(sib))
        )
    } else if seen_sibs.contains_key(sib) {
        cons(
            None,
            concat("Lean identifier collision: generated ", desc, " '", sib, "' conflicts with ", seen_sibs.get(sib))
        )
    } else {
        cons(true, map_put(seen_sibs, sib, desc))
    }
}

/// Checks all functions for parameter shadowing of `t`, duplicate sanitized params, and top-level/sibling name clashes.
pub fn xal_check_defuns_collisions(defuns: Val, seen_top: Val, seen_sibs: Val) -> Val {
    if defuns.is_none() {
        vec![true, seen_top, seen_sibs]
    } else {
        let d = head(defuns);
        let nm = al_at(d, 0);
        let lname = xal_lean_ident(nm);
        let params = al_at(d, 1);
        xal_let_ok_or(xal_fail_vec3, (pr(
            if al_truthy(member(true, params)) {
                cons(None, concat("Lean verify error: parameter shadows t in ", nm.to_string()))
            } else {
                xal_check_unique_sanitized_syms(params, HashMap::new(), concat("defun ", nm.to_string(), " parameter"))
            }
        ))(
            top1(xal_reg_top_name(lname, concat("defun ", nm.to_string()), seen_top, seen_sibs)),
            sib1(
                if al_truthy(xal_defun_pure_int_p(d)) {
                    xal_reg_sibling_name(concat(lname, "_int"), concat("unboxed ", nm.to_string(), "_int"), top1, seen_sibs)
                } else {
                    cons(true, seen_sibs)
                }
            ),
            sib2(
                if (((al_at(d, 12)).is_none() ||
                            (!(al_at(d, 6)).is_none()) ||
                            (!(al_at(d, 7)).is_none()) ||
                            (!(al_at(d, 8)).is_none())) &&
                        ((!(al_at(d, 4)).is_none()) ||
                            (!(al_at(d, 6)).is_none()) ||
                            (!(al_at(d, 7)).is_none()) ||
                            (!(al_at(d, 8)).is_none()))) {
                    xal_reg_sibling_name(concat(lname, "_typed"), concat("typed ", nm.to_string(), "_typed"), top1, sib1)
                } else {
                    cons(true, sib1)
                }
            ),
            r3(
                if (!(al_at(d, 7)).is_none()) {
                    xal_reg_sibling_name(concat(lname, "_spec"), concat("spec theorem ", nm.to_string(), "_spec"), top1, sib2)
                } else {
                    cons(true, sib2)
                }
            )
        ), xal_check_defuns_collisions(tail(defuns), top1, r3))
    }
}

/// Checks all `law`/`verify-theorem` names (`law_<id>`) and binder lists for post-sanitization Lean collisions.
pub fn xal_check_laws_collisions(laws: Val, seen_top: Val, seen_sibs: Val) -> Val {
    if laws.is_none() {
        cons(true, None)
    } else {
        let f = head(laws);
        let lnm = nth(1, f);
        let vars = nth(2, f);
        let lname = concat("law_", xal_lean_ident(lnm));
        let r0 = xal_reg_top_name(lname, concat("law ", lnm.to_string()), seen_top, seen_sibs);
        if head(r0).is_none() {
            r0
        } else if (al_truthy(xal_proper_list_p(vars)) && al_truthy(xal_all_symbols_p(vars))) {
            xal_let_ok((vr(xal_check_unique_sanitized_syms(vars, HashMap::new(), concat("law ", lnm.to_string(), " variable"))))(), xal_check_laws_collisions(tail(laws), tail(r0), seen_sibs))
        } else {
            xal_check_laws_collisions(tail(laws), tail(r0), seen_sibs)
        }
    }
}

/// The extractor has a first-order model. Resolve lexical call heads before
/// recognizing operators so an indirect call cannot be modeled as a builtin.
/// Pushes a list of expressions paired with the active lexical variable list onto the first-order scope worklist.
pub fn xal_scope_push(exprs: Val, vars: Val, work: Val) -> Val {
    if exprs.is_none() {
        work
    } else {
        xal_scope_push(tail(exprs), vars, cons(cons(head(exprs), vars), work))
    }
}

/// Queues `let`/`let*` initializer expressions for call-head scope checking, extending lexical vars sequentially for `let*`.
pub fn xal_scope_let(binds: Val, vars: Val, sequential: Val, work: Val) -> Val {
    if binds.is_none() {
        work
    } else {
        let binding = head(binds);
        let vsym = (if pairp(binding) { xal_let_lhs_sym(head(binding)) } else { None });
        let next_vars = (if (al_truthy(sequential) && (!vsym.is_none())) { cons(vsym, vars) } else { vars });
        xal_scope_let(tail(binds), next_vars, sequential, cons(cons(head(tail(binding)), vars), work))
    }
}

/// Adds non-wildcard, non-nullary-ctor variables bound by a `match` pattern to the lexical variable list.
pub fn xal_scope_pattern_vars(pat: Val, vars: Val, vmap: Val) -> Val {
    if (symbolp(pat) &&
        (!pat.is_none()) &&
        (!(al_eq(pat, true))) &&
        (!(al_eq(pat, sym("_")))) &&
        (!(vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none()))) {
        cons(pat, vars)
    } else if (pairp(pat) &&
        (!(al_truthy(xaln_tag_p(pat, sym("quote"))))) &&
        al_truthy(xal_proper_list_p(pat))) {
        xal_scope_pattern_list(tail(pat), vars, vmap)
    } else {
        vars
    }
}

/// Extends a lexical variable list across a list of `match` sub-patterns.
pub fn xal_scope_pattern_list(pats: Val, vars: Val, vmap: Val) -> Val {
    if pats.is_none() {
        vars
    } else {
        xal_scope_pattern_list(tail(pats), xal_scope_pattern_vars(head(pats), vars, vmap), vmap)
    }
}

/// Queues `case` or `match` arm guards and bodies with their lexical pattern bindings for call-head checking.
pub fn xal_scope_clauses(clauses: Val, kind: Val, vars: Val, vmap: Val, work: Val) -> Val {
    if clauses.is_none() {
        work
    } else {
        let clause = head(clauses);
        if al_eq(kind, sym("match")) {
            let sr = xal_split_match_clause(clause);
            let pat = (if al_truthy(al_at(sr, 0)) { al_at(sr, 1) } else { head(clause) });
            let hasg = (if al_truthy(al_at(sr, 0)) { al_at(sr, 2) } else { None });
            let guard = al_at(sr, 3);
            let body = (if al_truthy(al_at(sr, 0)) { al_at(sr, 4) } else { tail(clause) });
            let arm_vars = xal_scope_pattern_vars(pat, vars, vmap);
            let w1 = (if al_truthy(hasg) { cons(cons(guard, arm_vars), work) } else { work });
            xal_scope_clauses(tail(clauses), kind, vars, vmap, xal_scope_push(body, arm_vars, w1))
        } else {
            xal_scope_clauses(tail(clauses), kind, vars, vmap, xal_scope_push(tail(clause), vars, work))
        }
    }
}

/// Queues `cond` clauses for scope checking and rejects unbound `else` (Alien `cond` uses `t` as default).
pub fn xal_scope_cond_clauses(clauses: Val, vars: Val, work: Val) -> Val {
    if clauses.is_none() {
        cons(true, work)
    } else {
        let clause = head(clauses);
        let test = head(clause);
        if al_eq(test, true) {
            cons(true, xal_scope_push(tail(clause), vars, work))
        } else if (al_eq(test, sym("else")) && (!(al_truthy(member(sym("else"), vars))))) {
            cons(None, "Lean verify error: cond requires a binding for else. Use t for the default clause")
        } else {
            xal_scope_cond_clauses(tail(clauses), vars, xal_scope_push(clause, vars, work))
        }
    }
}

/// Rejects indirect calls where a lexically bound variable appears in call-head position (unsupported in first-order model).
pub fn xal_check_call_scope_loop(work: Val, vmap: Val) -> Val {
    if work.is_none() {
        cons(true, None)
    } else {
        let expr = head(head(work));
        let vars = tail(head(work));
        let rest = tail(work);
        if vecp(expr) {
            xal_check_call_scope_loop(rest, vmap)
        } else if (!pairp(expr)) {
            xal_check_call_scope_loop(rest, vmap)
        } else {
            let op = head(expr);
            let args = tail(expr);
            if al_eq(op, sym("quote")) {
                xal_check_call_scope_loop(rest, vmap)
            } else if (al_eq(op, sym("let")) || al_eq(op, sym("par-let")) || al_eq(op, sym("let*"))) {
                let binds = head(args);
                let rhs = xal_scope_let(binds, vars, al_eq(op, sym("let*")), rest);
                let next = xal_scope_push(tail(args), xal_bind_names(binds, vars), rhs);
                xal_check_call_scope_loop(next, vmap)
            } else if (al_eq(op, sym("bind")) || al_eq(op, sym("mv-let"))) {
                xal_check_call_scope_loop(xal_scope_push(tail(tail(args)), xal_append_fast(head(args), vars), cons(cons(head(tail(args)), vars), rest)), vmap)
            } else if al_eq(op, sym("cond")) {
                let res = xal_scope_cond_clauses(args, vars, rest);
                if al_truthy(head(res)) {
                    xal_check_call_scope_loop(tail(res), vmap)
                } else {
                    res
                }
            } else if (al_eq(op, sym("case")) || al_eq(op, sym("match"))) {
                xal_check_call_scope_loop(xal_scope_clauses(tail(args), op, vars, vmap, cons(cons(head(args), vars), rest)), vmap)
            } else if (al_truthy(member(op, vars)) && (!al_truthy(xal_pure_special_p(op)))) {
                cons(None, concat("Lean verify error: indirect call to local binding ", op.to_string()))
            } else {
                xal_check_call_scope_loop(xal_scope_push(args, vars, rest), vmap)
            }
        }
    }
}

/// Runs first-order call-head scope auditing across every pure function's body and contracts.
pub fn xal_check_defun_scopes(defuns: Val, vmap: Val) -> Val {
    if defuns.is_none() {
        cons(true, None)
    } else {
        let d = head(defuns);
        let params = al_at(d, 1);
        let work = xal_scope_push(al_at(d, 2), params, xal_scope_push(al_at(d, 6), params, xal_scope_push(al_at(d, 7), cons(sym("result"), params), xal_scope_push(al_at(d, 8), params, None))));
        xal_let_ok((res(xal_check_call_scope_loop(work, vmap)))(), xal_check_defun_scopes(tail(defuns), vmap))
    }
}

/// Validates law variable lists and runs first-order call-head scope auditing across both sides of every law.
pub fn xal_check_law_scopes(laws: Val, vmap: Val) -> Val {
    if laws.is_none() {
        cons(true, None)
    } else {
        let f = head(laws);
        let vars = nth(2, f);
        xal_let_ok((res(
            if (al_truthy(xal_proper_list_p(vars)) && (!(al_truthy(member(true, vars))))) {
                xal_check_call_scope_loop(xal_scope_push(vec![nth(3, f), nth(4, f)], vars, None), vmap)
            } else {
                cons(None, "Lean verify error: invalid law variables")
            }
        ))(), xal_check_law_scopes(tail(laws), vmap))
    }
}

/// Master hygiene audit checking prelude/type/defun/sibling/law name collisions and lexical call-head shadowing.
pub fn xal_check_lean_collisions(tdecls: Val, defuns: Val, laws: Val, tenv: Val) -> Val {
    let init_top = map_put(map_put(HashMap::new(), "AVal", "prelude type AVal"), "aTrue", "prelude abbrev aTrue");
    let tr = xal_check_tdecls_collisions(tdecls, HashMap::new(), HashMap::new(), init_top);
    if (al_at(tr, 0)).is_none() {
        cons(None, al_at(tr, 1))
    } else {
        let dr = xal_check_defuns_collisions(defuns, al_at(tr, 1), HashMap::new());
        if (al_at(dr, 0)).is_none() {
            cons(None, al_at(dr, 1))
        } else {
            let lr = xal_check_laws_collisions(laws, al_at(dr, 1), al_at(dr, 2));
            let vmap = xal_tenv_vmap(tenv);
            xal_let_ok((dr_scope((if head(lr).is_none() { lr } else { xal_check_defun_scopes(defuns, vmap) })))(), xal_check_law_scopes(laws, vmap))
        }
    }
}

/// Checks whether an `eq` operand is a runtime immediate literal (nil, t, symbol, or 61-bit fixnum) with portable pointer identity.
pub fn xal_safe_eq_imm_p(e: Val) -> Val {
    if e.is_none() {
        true
    } else {
        if al_eq(e, true) {
            true
        } else {
            al_or(
                xal_safe_const_for_cmp(e, true),
                || if pairp(e) {
                    if al_truthy(xaln_tag_p(e, sym("quote"))) {
                        if pairp(tail(e)) {
                            if tail(tail(e)).is_none() {
                                {
                                    let q = head(tail(e));
                                    if q.is_none() {
                                        true
                                    } else {
                                        (if symbolp(q) { true } else { xal_safe_const_for_cmp(q, true) })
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
                } else {
                    None
                }
            )
        }
    }
}

/// Static literal division/mod by zero & non-immediate eq check across all expressions and contracts
pub fn xal_check_div0_loop(stk: Val) -> Val {
    if stk.is_none() {
        cons(true, None)
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if vecp(expr) {
            xal_check_div0_loop(rem)
        } else if (!pairp(expr)) {
            xal_check_div0_loop(rem)
        } else {
            let hd = head(expr);
            if (!symbolp(hd)) {
                let stk1 = (if al_truthy(xal_proper_list_p(expr)) { xal_rev_append(expr, rem) } else { rem });
                xal_check_div0_loop(stk1)
            } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
                xal_check_div0_loop(rem)
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
                pairp(tail(expr))) {
                let binds = head(tail(expr));
                let body = tail(tail(expr));
                let stk1 = (if al_truthy(xal_proper_list_p(body)) { xal_rev_append(body, rem) } else { rem });
                let stk2 = (if al_truthy(xal_proper_list_p(binds)) { xal_push_bind_vals(binds, stk1) } else { stk1 });
                xal_check_div0_loop(stk2)
            } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
                pairp(tail(expr)) &&
                pairp(tail(tail(expr)))) {
                let stk1 = if al_truthy(xal_proper_list_p(tail(tail(expr)))) {
                    xal_rev_append(tail(tail(expr)), rem)
                } else {
                    rem
                };
                xal_check_div0_loop(stk1)
            } else if al_eq(hd, sym("cond")) {
                xal_check_div0_loop(xal_push_cond_clauses(tail(expr), rem))
            } else if (al_eq(hd, sym("case")) && pairp(tail(expr))) {
                let scrut = head(tail(expr));
                let stk1 = xal_push_case_clauses(tail(tail(expr)), rem);
                xal_check_div0_loop(cons(scrut, stk1))
            } else if (al_eq(hd, sym("match")) && pairp(tail(expr))) {
                let scrut = head(tail(expr));
                let mr = xal_push_match_clauses(tail(tail(expr)), rem);
                let stk1 = (if al_truthy(head(mr)) { tail(mr) } else { xal_push_case_clauses(tail(tail(expr)), rem) });
                xal_check_div0_loop(cons(scrut, stk1))
            } else if (al_truthy(xal_div_op_p(hd)) &&
                (xal_proper_list_len(expr) == 3) &&
                al_truthy(xal_zero_lit_p(nth(2, expr), xal_fx_div_op_p(hd)))) {
                cons(None, "Lean verify error: division/mod by zero")
            } else if (al_eq(hd, sym("eq")) &&
                (xal_proper_list_len(expr) == 3) &&
                (!(al_truthy(xal_safe_eq_imm_p(nth(1, expr))) || al_truthy(xal_safe_eq_imm_p(nth(2, expr)))))) {
                cons(
                    None,
                    "Lean verify error: eq requires at least one immediate literal (sym/nil/t/fixnum); use = or equal"
                )
            } else {
                let stk1 = (if al_truthy(xal_proper_list_p(tail(expr))) { xal_rev_append(tail(expr), rem) } else { rem });
                xal_check_div0_loop(stk1)
            }
        }
    }
}

/// Top-level entry running literal div-by-zero and immediate-`eq` checks across all pure forms and contracts.
pub fn xal_check_div0_forms(forms: Val, tmap: Val) -> Val {
    xal_check_div0_loop(xal_collect_match_stk_loop(forms, tmap, None))
}

/// Soundness audit for i64-vec-make / i64-vec-ref / i64-vec-set across BOTH typed & untyped defs
/// Seeds `vt` with known parameter types and 61-bit fixnum facts for the standalone typed-vector safety audit.
pub fn xal_bind_i64_params_only(params: XalSymList, ptypes: Vec<Val>, vt: HashMap<Val, Val>, smap: Val, dmap: Val, allow_big: bool) -> HashMap<Val, Val> {
    if params.is_none() {
        vt
    } else {
        let p = head(params);
        let pt = al_list_head_or(ptypes, None);
        let k = (if pt.is_none() { None } else { xal_type_kind(pt, smap, dmap) });
        let vt0 = (if k.is_none() { vt } else { map_put(vt, p, k) });
        let vt1 = (if (al_eq(k, sym("int")) && allow_big.is_none()) { xal_vt_mark_fix(vt0, p) } else { vt0 });
        xal_bind_i64_params_only(tail(params), (if pairp(ptypes) { tail(ptypes) } else { None }), vt1, smap, dmap, allow_big)
    }
}

/// Collects all bound variable symbols from a list of `match` sub-patterns so stale `vt` facts can be cleared.
pub fn xal_collect_pat_vars_list(pats: Val, vmap: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xal_collect_pat_vars_list(tail(pats), vmap, xal_collect_pat_vars(head(pats), vmap, acc))
    }
}

/// Collects variable symbols introduced by a `match` pattern (skipping wildcards, quotes, and nullary constructors).
pub fn xal_collect_pat_vars(pat: Val, vmap: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) ||
            ((!vmap.is_none()) && vmap.contains_key(pat) && (al_at(vmap.get(pat), 2)).is_none())) {
            acc
        } else {
            cons(pat, acc)
        }
    } else if (pairp(pat) && al_truthy(xal_proper_list_p(pat)) && symbolp(head(pat))) {
        if (al_truthy(xaln_tag_p(pat, sym("quote"))) || al_eq(head(pat), sym("__xa_vec_lit"))) {
            acc
        } else {
            xal_collect_pat_vars_list(tail(pat), vmap, acc)
        }
    } else {
        acc
    }
}

/// Extracts bare or type-annotated binder symbols from `mv-let`/`bind`/`lambda` parameter lists.
pub fn xal_extract_bind_syms(raw: Val, acc: Val) -> Val {
    if raw.is_none() {
        acc
    } else {
        let p = head(raw);
        if symbolp(p) {
            xal_extract_bind_syms(tail(raw), cons(p, acc))
        } else if (pairp(p) && symbolp(head(p))) {
            xal_extract_bind_syms(tail(raw), cons(head(p), acc))
        } else {
            xal_extract_bind_syms(tail(raw), acc)
        }
    }
}

/// Runs the typed-vector bounds and domain safety audit over a list of expressions.
pub fn xal_check_i64vec_list(exprs: Val, vt: Val, fn_name: Val, vmap: Val) -> Val {
    if exprs.is_none() {
        cons(true, None)
    } else {
        xal_let_ok((r(xal_check_i64vec_expr(head(exprs), vt, fn_name, vmap)))(), xal_check_i64vec_list(tail(exprs), vt, fn_name, vmap))
    }
}

/// Infers lightweight `'int`/`'float` result kinds for untyped `let` bindings during the typed-vector safety audit.
pub fn xal_audit_infer_val_kind(rhs: Val, vt: Val) -> Val {
    if symbolp(rhs) {
        vt.get(rhs)
    } else if (pairp(rhs) && al_truthy(xal_proper_list_p(rhs)) && symbolp(head(rhs))) {
        let hd = head(rhs);
        if (al_eq(hd, sym("f32-vec-ref")) ||
            al_eq(hd, sym("f32-vec-dot")) ||
            al_eq(hd, sym("f32-vec-sum"))) {
            sym("float")
        } else if (al_eq(hd, sym("i32-vec-ref")) ||
            al_eq(hd, sym("i32-vec-dot")) ||
            al_eq(hd, sym("i32-vec-sum")) ||
            al_eq(hd, sym("u8-vec-ref")) ||
            al_eq(hd, sym("u8-vec-find")) ||
            al_eq(hd, sym("u8-vec-sum")) ||
            al_eq(hd, sym("i64-vec-ref")) ||
            al_eq(hd, sym("i64-vec-sum")) ||
            al_eq(hd, sym("i32-vec-len")) ||
            al_eq(hd, sym("u8-vec-len")) ||
            al_eq(hd, sym("f32-vec-len")) ||
            al_eq(hd, sym("i64-vec-len")) ||
            al_eq(hd, sym("+")) ||
            al_eq(hd, sym("-")) ||
            al_eq(hd, sym("*")) ||
            al_eq(hd, sym("/")) ||
            al_eq(hd, sym("mod"))) {
            sym("int")
        } else {
            None
        }
    } else {
        None
    }
}

/// Audits `let`/`let*` initializers for safe typed-vector ops while propagating fix61, length, and interval facts.
pub fn xal_check_i64vec_let_binds_in(binds: Val, vt: Val, vt_cur: Val, seq_p: Val, bound_set: Val, fn_name: Val, vmap: Val) -> Val {
    if binds.is_none() {
        cons(true, vt_cur)
    } else {
        let b = head(binds);
        if (pairp(b) && (xal_proper_list_len(b) == 2)) {
            let ev_vt = (if al_truthy(seq_p) { vt_cur } else { vt });
            let vs = (if symbolp(head(b)) { head(b) } else { (if (pairp(head(b)) && symbolp(head(head(b)))) { head(head(b)) } else { None }) });
            let rhs = head(tail(b));
            xal_let_ok((r(xal_check_i64vec_expr(rhs, ev_vt, fn_name, vmap)))(), {
                let vt1 = (if vs.is_none() { vt_cur } else { xal_vt_clear_nz(vt_cur, vs) });
                let rk = (if vs.is_none() { None } else { xal_audit_infer_val_kind(rhs, ev_vt) });
                let vt1b = (if rk.is_none() { vt1 } else { map_put(vt1, vs, rk) });
                let vt2 = if ((!vs.is_none()) && al_truthy(xal_fix61_expr_p(rhs, ev_vt))) {
                    xal_vt_mark_fix(vt1b, vs)
                } else {
                    vt1b
                };
                let vt3 = (if vs.is_none() { vt2 } else { xal_vt_bind_i64vec_info_in(vt2, vs, rhs, ev_vt, bound_set) });
                xal_check_i64vec_let_binds_in(tail(binds), vt, vt3, seq_p, bound_set, fn_name, vmap)
            })
        } else {
            xal_check_i64vec_let_binds_in(tail(binds), vt, vt_cur, seq_p, bound_set, fn_name, vmap)
        }
    }
}

/// Wrapper around `xal-check-i64vec-let-binds-in` computing the parallel bound-variable set for non-sequential `let`.
pub fn xal_check_i64vec_let_binds(binds: Val, vt: Val, vt_cur: Val, seq_p: Val, fn_name: Val, vmap: Val) -> Val {
    let bound_set = (if al_truthy(seq_p) { None } else { xal_collect_let_bound_set(binds, HashMap::new()) });
    xal_check_i64vec_let_binds_in(binds, vt, vt_cur, seq_p, bound_set, fn_name, vmap)
}

/// Audits `cond` clauses for typed-vector safety, refining `vt` with each branch predicate and its negation.
pub fn xal_check_i64vec_cond(clauses: Val, vt: Val, fn_name: Val, vmap: Val) -> Val {
    if clauses.is_none() {
        cons(true, None)
    } else {
        let cl = head(clauses);
        if (!(pairp(cl) && al_truthy(xal_proper_list_p(cl)))) {
            xal_check_i64vec_cond(tail(clauses), vt, fn_name, vmap)
        } else {
            let test = head(cl);
            let body = tail(cl);
            let is_else = al_eq(test, true);
            xal_let_ok((rt(
                if al_truthy(is_else) {
                    cons(true, None)
                } else {
                    xal_check_i64vec_expr(test, vt, fn_name, vmap)
                }
            ))(), {
                let vt_then = (if al_truthy(is_else) { vt } else { xal_vt_add_nz_from_pred(test, vt) });
                let rb = xal_check_i64vec_list(body, vt_then, fn_name, vmap);
                if head(rb).is_none() {
                    rb
                } else if al_truthy(is_else) {
                    cons(true, None)
                } else {
                    xal_check_i64vec_cond(tail(clauses), xal_vt_add_nz_from_pred(vec![sym("not"), test], vt), fn_name, vmap)
                }
            })
        }
    }
}

/// Audits `case` and `match` arm guards and bodies for typed-vector safety while clearing shadowed pattern vars.
pub fn xal_check_i64vec_match_clauses(clauses: Val, vt: Val, is_match: Val, fn_name: Val, vmap: Val) -> Val {
    if clauses.is_none() {
        cons(true, None)
    } else {
        let cl = head(clauses);
        if (!(pairp(cl) && al_truthy(xal_proper_list_p(cl)))) {
            xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap)
        } else if al_truthy(is_match) {
            let sr = xal_split_match_clause(cl);
            if (al_at(sr, 0)).is_none() {
                xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap)
            } else {
                let pat = al_at(sr, 1);
                let hasg = al_at(sr, 2);
                let guard = al_at(sr, 3);
                let body = al_at(sr, 4);
                let vt_arm = xal_vt_clear_syms(vt, xal_collect_pat_vars(pat, vmap, None));
                xal_let_ok((rg(
                    if al_truthy(hasg) {
                        xal_check_i64vec_expr(guard, vt_arm, fn_name, vmap)
                    } else {
                        cons(true, None)
                    }
                ))(), {
                    let vt_body = (if al_truthy(hasg) { xal_vt_add_nz_from_pred(guard, vt_arm) } else { vt_arm });
                    xal_let_ok((rb(xal_check_i64vec_list(body, vt_body, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap))
                })
            }
        } else {
            xal_let_ok((rb(xal_check_i64vec_list(tail(cl), vt, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap))
        }
    }
}

/// Recursively verifies that every typed-vector op (`i64`/`i32`/`u8`/`f32`) has provable bounds, ranges, or matching lengths.
pub fn xal_check_i64vec_expr(expr: Val, vt: Val, fn_name: Val, vmap: Val) -> Val {
    if vecp(expr) {
        cons(true, None)
    } else if (!pairp(expr)) {
        cons(true, None)
    } else {
        let hd = head(expr);
        if (!symbolp(hd)) {
            if al_truthy(xal_proper_list_p(expr)) {
                xal_check_i64vec_list(expr, vt, fn_name, vmap)
            } else {
                cons(true, None)
            }
        } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
            cons(true, None)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
            pairp(tail(expr)) &&
            al_truthy(xal_proper_list_p(head(tail(expr))))) {
            xal_let_ok((rb(xal_check_i64vec_let_binds(head(tail(expr)), vt, vt, al_eq(hd, sym("let*")), fn_name, vmap)))(), xal_check_i64vec_list(tail(tail(expr)), rb, fn_name, vmap))
        } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
            pairp(tail(expr)) &&
            pairp(tail(tail(expr)))) {
            xal_let_ok((rv(xal_check_i64vec_expr(nth(2, expr), vt, fn_name, vmap)))(), {
                let vt1 = if al_truthy(xal_proper_list_p(head(tail(expr)))) {
                    xal_vt_clear_syms(vt, xal_extract_bind_syms(head(tail(expr)), None))
                } else {
                    vt
                };
                xal_check_i64vec_list(tail(tail(tail(expr))), vt1, fn_name, vmap)
            })
        } else if (al_eq(hd, sym("lambda")) && pairp(tail(expr))) {
            let vt1 = if al_truthy(xal_proper_list_p(head(tail(expr)))) {
                xal_vt_clear_syms(vt, xal_extract_bind_syms(head(tail(expr)), None))
            } else {
                vt
            };
            xal_check_i64vec_list(tail(tail(expr)), vt1, fn_name, vmap)
        } else if (al_eq(hd, sym("if")) &&
            al_truthy(xal_proper_list_p(expr)) &&
            ((xal_proper_list_len(expr) == 3) || (xal_proper_list_len(expr) == 4))) {
            let cond_e = nth(1, expr);
            xal_let_ok((rc(xal_check_i64vec_expr(cond_e, vt, fn_name, vmap)))(), {
                let rt = xal_check_i64vec_expr(nth(2, expr), xal_vt_add_nz_from_pred(cond_e, vt), fn_name, vmap);
                if head(rt).is_none() {
                    rt
                } else if (xal_proper_list_len(expr) == 4) {
                    xal_check_i64vec_expr(nth(3, expr), xal_vt_add_nz_from_pred(vec![sym("not"), cond_e], vt), fn_name, vmap)
                } else {
                    cons(true, None)
                }
            })
        } else if al_eq(hd, sym("cond")) {
            xal_check_i64vec_cond(tail(expr), vt, fn_name, vmap)
        } else if ((al_eq(hd, sym("match")) || al_eq(hd, sym("case"))) && pairp(tail(expr))) {
            xal_let_ok((rs(xal_check_i64vec_expr(head(tail(expr)), vt, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(tail(expr)), vt, al_eq(hd, sym("match")), fn_name, vmap))
        } else if al_truthy(xal_vec_safe_op_p(hd)) {
            let args = tail(expr);
            let ra = if al_truthy(xal_proper_list_p(args)) {
                xal_check_i64vec_list(args, vt, fn_name, vmap)
            } else {
                cons(true, None)
            };
            if head(ra).is_none() {
                ra
            } else if (al_truthy(xal_proper_list_p(args)) && al_truthy(xal_vec_safe_p(hd, args, vt))) {
                cons(true, None)
            } else {
                cons(
                    None,
                    concat("Lean verify error: unsafe ", hd.to_string(), " in ", fn_name, " (missing provable bounds, range, or matching length guard)")
                )
            }
        } else {
            if al_truthy(xal_proper_list_p(tail(expr))) {
                xal_check_i64vec_list(tail(expr), vt, fn_name, vmap)
            } else {
                cons(true, None)
            }
        }
    }
}

/// Audits `requires` clauses for typed-vector safety while accumulating their predicate facts into `vt`.
pub fn xal_check_i64vec_reqs(reqs: Val, vt: Val, fn_name: Val, vmap: Val) -> Val {
    if reqs.is_none() {
        cons(true, vt)
    } else {
        xal_let_ok((r(xal_check_i64vec_expr(head(reqs), vt, fn_name, vmap)))(), xal_check_i64vec_reqs(tail(reqs), xal_vt_add_nz_from_pred(head(reqs), vt), fn_name, vmap))
    }
}

/// Worklist scan checking whether any expression references a typed-vector safe op so top-level i64-vec checking can skip irrelevant forms.
pub fn xal_has_vec_safe_op_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr) {
            let hd = head(expr);
            let tl = tail(expr);
            if symbolp(hd) {
                if al_truthy(xal_vec_safe_op_p(hd)) {
                    true
                } else {
                    xal_has_vec_safe_op_loop((if tl.is_none() { rem } else { cons(tl, rem) }))
                }
            } else if pairp(hd) {
                xal_has_vec_safe_op_loop((if tl.is_none() { cons(hd, rem) } else { cons(hd, cons(tl, rem)) }))
            } else {
                xal_has_vec_safe_op_loop((if tl.is_none() { rem } else { cons(tl, rem) }))
            }
        } else if vecp(expr) {
            xal_has_vec_safe_op_loop(rem)
        } else {
            xal_has_vec_safe_op_loop(rem)
        }
    }
}

/// Runs the typed-vector soundness audit across every pure function's preconditions, body, postconditions, and measures.
pub fn xal_check_i64vec_defuns(defuns: Val, smap: Val, dmap: Val, vmap: Val) -> Val {
    if defuns.is_none() {
        cons(true, None)
    } else {
        let d = head(defuns);
        let body = al_at(d, 2);
        let reqs = al_at(d, 6);
        let ens = al_at(d, 7);
        let decs = al_at(d, 8);
        let stk = xal_rev_append(reqs, xal_rev_append(ens, xal_rev_append(decs, body)));
        if (!al_truthy(xal_has_vec_safe_op_loop(stk))) {
            xal_check_i64vec_defuns(tail(defuns), smap, dmap, vmap)
        } else {
            let nm = (al_at(d, 0)).to_string();
            let params = al_at(d, 1);
            let ptypes = al_at(d, 3);
            let ret_ty = al_at(d, 4);
            let fn_tparams = al_at(d, 12);
            let smap1 = xal_map_del_syms(smap, fn_tparams);
            let dmap1 = xal_map_del_syms(dmap, fn_tparams);
            let ret_k = xal_type_kind(ret_ty, smap1, dmap1);
            let allow_big = (if pairp(ret_k) { xaln_tag_p(ret_k, sym("struct")) } else { None });
            let vt0 = xal_bind_i64_params_only(params, ptypes, HashMap::new(), smap1, dmap1, allow_big);
            xal_let_ok((vt(xal_check_i64vec_reqs(reqs, vt0, nm, vmap)))(
                rb(xal_check_i64vec_list(body, vt, nm, vmap)),
                re(xal_check_i64vec_list(ens, vt, nm, vmap)),
                rd(xal_check_i64vec_list(decs, vt, nm, vmap))
            ), xal_check_i64vec_defuns(tail(defuns), smap, dmap, vmap))
        }
    }
}

/// Verify typed-vector safety across both sides of every parsed `law`, `bidi-law`, or `verify-theorem`.
pub fn xal_check_i64vec_laws(laws: Val, vmap: Val) -> Val {
    if laws.is_none() {
        cons(true, None)
    } else {
        let f = head(laws);
        xal_let_ok((r(xal_check_i64vec_list(vec![nth(3, f), nth(4, f)], HashMap::new(), concat("law ", head(tail(f)).to_string()), vmap)))(), xal_check_i64vec_laws(tail(laws), vmap))
    }
}

/// Verify typed-vector safety for non-declaration top-level expressions when a vector-safe op is present.
pub fn xal_check_i64vec_top_other(top_other: Val, vmap: Val) -> Val {
    if top_other.is_none() {
        cons(true, None)
    } else {
        xal_let_ok((r(xal_check_i64vec_expr(head(top_other), HashMap::new(), "top-level", vmap)))(), xal_check_i64vec_top_other(tail(top_other), vmap))
    }
}

/// Run typed-vector safety verification across pre-parsed defuns, laws, and (when vector-safe ops appear) other top-level expressions.
pub fn xal_check_i64vec_parsed(defuns: Val, laws: Val, top_other: Val, tenv: Val) -> Val {
    let smap = xal_tenv_smap(tenv);
    let dmap = xal_tenv_dmap(tenv);
    let vmap = xal_tenv_vmap(tenv);
    xal_let_ok((rd(xal_check_i64vec_defuns(defuns, smap, dmap, vmap)))(rl((if laws.is_none() { cons(true, None) } else { xal_check_i64vec_laws(laws, vmap) }))), if (top_other.is_none() || (!al_truthy(xal_has_vec_safe_op_loop(top_other)))) {
        cons(true, None)
    } else {
        xal_check_i64vec_top_other(top_other, vmap)
    })
}

/// Runs the typed-vector soundness audit across law sides and top-level pure expressions.
pub fn xal_check_i64vec_top_nondefuns(forms: Val, tmap: Val, vmap: Val) -> Val {
    if forms.is_none() {
        cons(true, None)
    } else {
        let f = head(forms);
        if ((!(xal_parse_defun_form_with(f, tmap)).is_none()) ||
            (!(xal_parse_defstruct_form_with(f, tmap)).is_none()) ||
            (!xal_parse_data_form(f).is_none()) ||
            (pairp(f) && (al_truthy(xaln_tag_p(f, sym("export"))) || al_truthy(xaln_tag_p(f, sym("type")))))) {
            xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap)
        } else if (pairp(f) &&
            (al_truthy(xaln_tag_p(f, sym("law"))) ||
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) ||
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) &&
            (xal_proper_list_len(f) >= 5) &&
            symbolp(head(tail(f)))) {
            xal_let_ok((r(xal_check_i64vec_list(vec![nth(3, f), nth(4, f)], HashMap::new(), concat("law ", head(tail(f)).to_string()), vmap)))(), xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap))
        } else {
            xal_let_ok((r(xal_check_i64vec_expr(f, HashMap::new(), "top-level", vmap)))(), xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap))
        }
    }
}

/// Top-level soundness gate ensuring no typed-vector operation can trap due to unprovable bounds or length mismatch.
pub fn xal_check_i64vec_forms(defuns: Val, forms: Val, tmap: Val, tenv: Val) -> Val {
    let smap = xal_tenv_smap(tenv);
    let dmap = xal_tenv_dmap(tenv);
    let vmap = xal_tenv_vmap(tenv);
    xal_let_ok((rd(xal_check_i64vec_defuns(defuns, smap, dmap, vmap)))(), xal_check_i64vec_top_nondefuns(forms, tmap, vmap))
}

/// Checks whether a byte is an ASCII letter or underscore allowed to start a module path segment.
pub fn xal_mod_seg_start_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Checks whether a byte is allowed inside a module path segment (alphanumeric, `_`, or `-`).
pub fn xal_mod_seg_char_p(c: Val) -> Val {
    al_or(xal_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Verifies that every trailing character of a module segment satisfies `xal-mod-seg-char-p`.
pub fn xal_mod_valid_seg_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(xal_mod_seg_char_p(al_at(s, i))) {
        xal_mod_valid_seg_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Validates a single module alias or segment name (1–64 chars, valid start and body characters).
pub fn xal_mod_valid_seg_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            if (s.len() <= 64) {
                if al_truthy(xal_mod_seg_start_p(al_at(s, 0))) {
                    xal_mod_valid_seg_loop(s, 1, s.len())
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

/// Validates a dot-separated module path, enforcing non-empty segments and at most 8 segments.
pub fn xal_mod_valid_name_loop(s: Val, i: Val, n: Val, seg_len: Val, seg_cnt: Val) -> Val {
    if (i >= n) {
        ((seg_len > 0) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((seg_len == 0) || (seg_cnt >= 8)) {
                None
            } else {
                xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
            }
        } else if (seg_len == 0) {
            if al_truthy(xal_mod_seg_start_p(c)) {
                xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(xal_mod_seg_char_p(c)) {
            xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        } else {
            None
        }
    }
}

/// Validates a full dotted module name (1–64 chars, <= 8 segments) matching the compiler's module grammar.
pub fn xal_mod_valid_name_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            (if (s.len() <= 64) { xal_mod_valid_name_loop(s, 0, s.len(), 0, 1) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Fast pre-check detecting whether a file contains any top-level `(module ...)` or `(import ...)` forms.
pub fn xal_mod_has_forms_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none()) && (!(al_truthy(xaln_tag_p(f, true))))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") || (hn == "import")) {
                true
            } else {
                xal_mod_has_forms_p(tail(forms))
            }
        } else {
            xal_mod_has_forms_p(tail(forms))
        }
    }
}

/// Ensures a module-local declaration/export symbol contains no `/` and returns its lowercased name.
pub fn xal_mod_check_no_slash_sym(sym_2: Val, what: Val) -> Val {
    if ((!symbolp(sym_2)) || sym_2.is_none() || al_eq(sym_2, true)) {
        cons(None, concat("Module error: expected identifier for ", what))
    } else {
        let s = sym_2.to_string();
        if (xal_last_slash_loop(s, 0, -1) >= 0) {
            cons(None, concat("Module error: identifier cannot contain '/': ", s))
        } else {
            cons(true, string_downcase(s))
        }
    }
}

/// Converts a list of symbols/strings into a lowercased membership map (e.g. generic type params).
pub fn xal_mod_str_list_to_map(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xal_mod_str_list_to_map(tail(xs), map_put(m, string_downcase(head(xs).to_string()), true))
    }
}

/// Adds bare or `(name type)` parameter symbols into a lowercased lexical-scope map.
pub fn xal_mod_sym_list_to_str_map(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let nm = (if pairp(head(xs)) { head(head(xs)) } else { head(xs) });
        xal_mod_sym_list_to_str_map(tail(xs), (if symbolp(nm) { map_put(m, string_downcase(nm.to_string()), true) } else { m }))
    }
}

/// Copies key-value entries from a source map into a destination map.
pub fn xal_mod_merge_maps(dst: Val, src_keys: Val, src: Val) -> Val {
    if src_keys.is_none() {
        dst
    } else {
        xal_mod_merge_maps(map_put(dst, head(src_keys), src.get(head(src_keys))), tail(src_keys), src)
    }
}

/// Pre-scans a module body for `struct`/`defstruct`/`data`/`type` declarations to map local type names to generic arity.
pub fn xal_mod_collect_body_tnames(body: Val, tmap: Val) -> Val {
    if body.is_none() {
        tmap
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none()) && (xal_proper_list_len(f) >= 2)) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                let hdr = xal_parse_type_header(head(tail(f)));
                if (!hdr.is_none()) {
                    xal_mod_collect_body_tnames(tail(body), map_put(tmap, head(hdr), xal_proper_list_len(tail(hdr))))
                } else {
                    xal_mod_collect_body_tnames(tail(body), tmap)
                }
            } else {
                xal_mod_collect_body_tnames(tail(body), tmap)
            }
        } else {
            xal_mod_collect_body_tnames(tail(body), tmap)
        }
    }
}

/// Extracts the field name symbol from either a bare field or typed `(field type)` specifier.
pub fn xal_mod_field_name_sym(spec: Val) -> Val {
    if pairp(spec) {
        head(spec)
    } else {
        spec
    }
}

/// Registers a module struct's generated getter (`S-f`) and updater (`S-with-f`) names in the module defmap.
pub fn xal_mod_add_struct_defs(nstr: Val, fields: Val, defmap: Val) -> Val {
    if fields.is_none() {
        cons(true, defmap)
    } else {
        xal_let_ok((fnm(xal_mod_check_no_slash_sym(xal_mod_field_name_sym(head(fields)), concat("field of struct ", nstr))))(), {
            let d1 = map_put(defmap, concat(nstr, "-", fnm), true);
            let d2 = map_put(d1, concat(nstr, "-with-", fnm), true);
            xal_mod_add_struct_defs(nstr, tail(fields), d2)
        })
    }
}

/// Registers a module ADT variant's generated field accessor names (`V-f`) in the module defmap.
pub fn xal_mod_add_data_var_defs(vn: Val, fspecs: Val, defmap: Val) -> Val {
    if fspecs.is_none() {
        cons(true, defmap)
    } else {
        xal_let_ok((fr(xal_mod_check_no_slash_sym(xal_mod_field_name_sym(head(fspecs)), concat("field of variant ", vn))))(), xal_mod_add_data_var_defs(vn, tail(fspecs), map_put(defmap, concat(vn, "-", fr), true)))
    }
}

/// Registers all variant constructors, predicates, field getters, and nullary/ctor tags for a module `data` form.
pub fn xal_mod_add_data_vars(tname: Val, vars: Val, defmap: Val, adtset: Val, mname: Val) -> Val {
    if vars.is_none() {
        cons(true, cons(defmap, adtset))
    } else {
        let v = head(vars);
        let vsym = (if symbolp(v) { v } else { (if pairp(v) { head(v) } else { None }) });
        xal_let_ok((vn(xal_mod_check_no_slash_sym(vsym, concat("variant of ", tname))))(), {
            let fspecs = (if symbolp(v) { None } else { (if al_truthy(xal_proper_list_p(tail(v))) { tail(v) } else { None }) });
            let d1 = map_put(map_put(defmap, concat(vn, "-p"), true), vn, true);
            xal_let_ok((dr(xal_mod_add_data_var_defs(vn, fspecs, d1)))(), {
                let a1 = map_put(adtset, vn, (if fspecs.is_none() { sym("nullary") } else { sym("ctor") }));
                xal_mod_add_data_vars(tname, tail(vars), dr, a1, mname)
            })
        })
    }
}

/// Validates and collects exported symbol names from an `(export ...)` form inside a module.
pub fn xal_mod_add_exports_loop(syms: Val, mname: Val, exps: Val) -> Val {
    if syms.is_none() {
        cons(true, exps)
    } else {
        xal_let_ok((sr(xal_mod_check_no_slash_sym(head(syms), concat("export in module ", mname))))(), xal_mod_add_exports_loop(tail(syms), mname, cons(sr, exps)))
    }
}

/// Returns (cons t (vec (reverse exps) defmap typmap adtset (reverse imps))) or (cons nil err)
pub fn xal_mod_scan_body(body: Val, mname: Val, body_tmap: Val, exps: Val, defmap: Val, typmap: Val, adtset: Val, imps: Val) -> Val {
    if body.is_none() {
        cons(true, vec![reverse(exps), defmap, typmap, adtset, reverse(imps)])
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                cons(None, "Module error: nested modules are not allowed")
            } else if (hn == "import") {
                let imps1 = if (al_truthy(xal_proper_list_p(f)) &&
                        pairp(tail(f)) &&
                        symbolp(head(tail(f))) &&
                        (!head(tail(f)).is_none()) &&
                        (!(al_eq(head(tail(f)), true)))) {
                    cons(string_downcase(head(tail(f)).to_string()), imps)
                } else {
                    imps
                };
                xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps1)
            } else if (hn == "export") {
                if (!al_truthy(xal_proper_list_p(f))) {
                    cons(None, concat("Module error: invalid export form in module ", mname))
                } else {
                    xal_let_ok((er(xal_mod_add_exports_loop(tail(f), mname, exps)))(), xal_mod_scan_body(tail(body), mname, body_tmap, er, defmap, typmap, adtset, imps))
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2))) {
                    cons(None, concat("Module error: malformed ", hn, " in module ", mname))
                } else {
                    xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(nr(xal_mod_check_no_slash_sym(head(hr), concat(hn, " in module ", mname)))), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, nr, true), typmap, adtset, imps))
                }
            } else if (hn == "defvar") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2))) {
                    cons(None, concat("Module error: malformed ", hn, " in module ", mname))
                } else {
                    xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), concat(hn, " in module ", mname))))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, nr, true), typmap, adtset, imps))
                }
            } else if (hn == "type") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) == 3))) {
                    cons(None, concat("Type error: malformed type alias in module ", mname))
                } else {
                    xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(aname(xal_mod_check_no_slash_sym(head(hr), concat("type alias in module ", mname)))), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, aname, true), map_put(typmap, aname, xal_proper_list_len(tail(hr))), adtset, imps))
                }
            } else if ((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) {
                if (al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 5)) {
                    xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), concat(hn, " in module ", mname))))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps))
                } else {
                    xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)
                }
            } else if ((hn == "struct") || (hn == "defstruct")) {
                if (!(al_truthy(xal_proper_list_p(f)) && pairp(tail(f)))) {
                    cons(None, concat("Module error: invalid struct in module ", mname))
                } else {
                    let hdr = xal_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        cons(None, concat("Module error: invalid struct header in module ", mname))
                    } else {
                        xal_let_ok((sname(xal_mod_check_no_slash_sym(head(hdr), concat("struct in module ", mname))))(), {
                            let tparams = tail(hdr);
                            let fields = xal_defstruct_raw_fields_with(tail(tail(f)), body_tmap, tparams);
                            let pres = xal_parse_param_list(fields);
                            if (head(pres).is_none() || (!(al_at(tail(pres), 3)).is_none())) {
                                cons(None, concat("Module error: invalid struct fields in ", sname))
                            } else {
                                let d0 = map_put(map_put(map_put(defmap, concat(sname, "-p"), true), concat("make-", sname), true), sname, true);
                                xal_let_ok((dr(xal_mod_add_struct_defs(sname, fields, d0)))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, dr, map_put(typmap, sname, xal_proper_list_len(tparams)), adtset, imps))
                            }
                        })
                    }
                }
            } else if (hn == "data") {
                if (!(al_truthy(xal_proper_list_p(f)) && pairp(tail(f)))) {
                    cons(None, concat("Module error: invalid data type in module ", mname))
                } else {
                    let hdr = xal_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        cons(None, concat("Module error: invalid data header in module ", mname))
                    } else {
                        xal_let_ok((tname(xal_mod_check_no_slash_sym(head(hdr), concat("data type in module ", mname))))(), {
                            let tparams = tail(hdr);
                            let d0 = map_put(map_put(defmap, concat(tname, "-p"), true), tname, true);
                            xal_let_ok((vr(xal_mod_add_data_vars(tname, tail(tail(f)), d0, adtset, mname)))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, head(vr), map_put(typmap, tname, xal_proper_list_len(tparams)), tail(vr), imps))
                        })
                    }
                }
            } else {
                xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)
            }
        } else {
            xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)
        }
    }
}

/// Verifies that every symbol listed in a module's `(export ...)` clauses is actually defined in that module.
pub fn xal_mod_verify_exports(exps: Val, defmap: Val, mname: Val, acc: Val) -> Val {
    if exps.is_none() {
        cons(true, acc)
    } else {
        let e = head(exps);
        if (!defmap.contains_key(e)) {
            cons(None, concat("Module error: exported symbol ", e, " is not defined in module ", mname))
        } else {
            xal_mod_verify_exports(tail(exps), defmap, mname, map_put(acc, e, true))
        }
    }
}

/// Module record in modmap: (vec expmap defmap typmap adtset imps)
pub fn xal_mod_collect_loop(forms: Val, top_sym_tmap: Val, modmap: Val, mod_order: Val, topdefs: Val, toptypes: Val, topadt: Val) -> Val {
    if forms.is_none() {
        cons(true, vec![modmap, reverse(mod_order), topdefs, toptypes, topadt])
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                if ((!al_truthy(xal_proper_list_p(f))) ||
                    (!pairp(tail(f))) ||
                    (!symbolp(head(tail(f)))) ||
                    head(tail(f)).is_none() ||
                    al_eq(head(tail(f)), true)) {
                    cons(None, "Module error: expected (module name ...)")
                } else {
                    let mname = string_downcase(head(tail(f)).to_string());
                    if (!al_truthy(xal_mod_valid_name_p(mname))) {
                        cons(None, concat("Module error: invalid module name ", head(tail(f)).to_string()))
                    } else if modmap.contains_key(mname) {
                        cons(None, concat("Module error: duplicate module ", mname))
                    } else {
                        let body = tail(tail(f));
                        let body_tmap = xal_mod_collect_body_tnames(body, top_sym_tmap);
                        xal_let_ok((sc(xal_mod_scan_body(body, mname, body_tmap, None, HashMap::new(), HashMap::new(), HashMap::new(), None)))(), {
                            let exps = al_at(sc, 0);
                            let defmap = al_at(sc, 1);
                            let typmap = al_at(sc, 2);
                            let adtset = al_at(sc, 3);
                            let imps = al_at(sc, 4);
                            xal_let_ok((vr(xal_mod_verify_exports(exps, defmap, mname, HashMap::new())))(), {
                                let mrec = vec![vr, defmap, typmap, adtset, imps];
                                xal_mod_collect_loop(tail(forms), top_sym_tmap, map_put(modmap, mname, mrec), cons(mname, mod_order), topdefs, toptypes, topadt)
                            })
                        })
                    }
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2))) {
                    xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                } else {
                    xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(nr(xal_mod_check_no_slash_sym(head(hr), hn))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, map_put(topdefs, nr, true), toptypes, topadt))
                }
            } else if (hn == "defvar") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) >= 2))) {
                    xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                } else {
                    xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), hn)))(), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, map_put(topdefs, nr, true), toptypes, topadt))
                }
            } else if (hn == "type") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) == 3))) {
                    cons(None, "Type error: malformed type alias")
                } else {
                    xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(aname(xal_mod_check_no_slash_sym(head(hr), "type alias"))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, map_put(toptypes, aname, xal_proper_list_len(tail(hr))), topadt))
                }
            } else if ((hn == "struct") || (hn == "defstruct")) {
                if (!(al_truthy(xal_proper_list_p(f)) && pairp(tail(f)))) {
                    xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                } else {
                    let hdr = xal_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                    } else {
                        xal_let_ok((sr(xal_mod_check_no_slash_sym(head(hdr), "struct")))(), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, map_put(toptypes, sr, xal_proper_list_len(tail(hdr))), topadt))
                    }
                }
            } else if (hn == "data") {
                if (!(al_truthy(xal_proper_list_p(f)) && pairp(tail(f)))) {
                    xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                } else {
                    let hdr = xal_parse_type_header(head(tail(f)));
                    if hdr.is_none() {
                        xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                    } else {
                        xal_let_ok((tr(xal_mod_check_no_slash_sym(head(hdr), "data")))(vr(xal_mod_add_data_vars(tr, tail(tail(f)), topdefs, topadt, ""))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, head(vr), map_put(toptypes, tr, xal_proper_list_len(tail(hdr))), tail(vr)))
                    }
                }
            } else {
                xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
            }
        } else {
            xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
        }
    }
}

/// Formats a circular module import path (`a -> b -> a`) from the DFS active stack for error reporting.
pub fn xal_mod_fmt_cycle_loop(active: Val, target: Val, acc: Val) -> Val {
    if active.is_none() {
        xal_join(cons(target, acc), " -> ")
    } else {
        let m = head(active);
        if (m == target) {
            xal_join(cons(m, acc), " -> ")
        } else {
            xal_mod_fmt_cycle_loop(tail(active), target, cons(m, acc))
        }
    }
}

/// Pushes known imported module names onto the cycle-detection DFS stack.
pub fn xal_mod_push_cycle_deps(imps: Val, modmap: Val, stk: Val) -> Val {
    if imps.is_none() {
        stk
    } else {
        let imp = head(imps);
        if modmap.contains_key(imp) {
            xal_mod_push_cycle_deps(tail(imps), modmap, cons(cons(sym("visit"), imp), stk))
        } else {
            xal_mod_push_cycle_deps(tail(imps), modmap, stk)
        }
    }
}

/// Tail-recursive 3-color DFS over module imports that fails closed on circular module dependencies.
pub fn xal_mod_cycle_dfs_loop(stk: Val, visiting: Val, active: Val, visited: Val, modmap: Val) -> Val {
    if stk.is_none() {
        cons(true, None)
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        let tag = head(fr);
        let mname = tail(fr);
        if al_eq(tag, sym("finish")) {
            xal_mod_cycle_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, true), modmap)
        } else if visited.contains_key(mname) {
            xal_mod_cycle_dfs_loop(rem, visiting, active, visited, modmap)
        } else if visiting.contains_key(mname) {
            cons(
                None,
                concat("Module error: circular import detected: ", xal_mod_fmt_cycle_loop(active, mname, vec![mname]))
            )
        } else {
            let imps = al_at(modmap.get(mname), 4);
            let st1 = cons(cons(sym("finish"), mname), rem);
            let st2 = xal_mod_push_cycle_deps(reverse(imps), modmap, st1);
            xal_mod_cycle_dfs_loop(st2, map_put(visiting, mname, true), cons(mname, active), visited, modmap)
        }
    }
}

/// Builds the initial DFS worklist of `(visit . mod-name)` frames in module declaration order.
pub fn xal_mod_init_cycle_stk(mod_order: Val, acc: Val) -> Val {
    if mod_order.is_none() {
        reverse(acc)
    } else {
        xal_mod_init_cycle_stk(tail(mod_order), cons(cons(sym("visit"), head(mod_order)), acc))
    }
}

/// Checks the entire module dependency graph for circular imports before flattening.
pub fn xal_mod_check_cycles(mod_order: Val, modmap: Val) -> Val {
    xal_mod_cycle_dfs_loop(xal_mod_init_cycle_stk(mod_order, None), HashMap::new(), None, HashMap::new(), modmap)
}

/// Validates every symbol in an `(import mod :only (...))` list against the target module's export map.
pub fn xal_mod_parse_only_list(syms: Val, tname: Val, expmap: Val, onlyset: Val) -> Val {
    if syms.is_none() {
        cons(true, onlyset)
    } else {
        xal_let_ok((s(xal_mod_check_no_slash_sym(head(syms), concat(":only import of ", tname))))(), if (!expmap.contains_key(s)) {
            cons(None, concat("Module error: symbol ", s, " is not exported by module ", tname))
        } else {
            xal_mod_parse_only_list(tail(syms), tname, expmap, map_put(onlyset, s, true))
        })
    }
}

/// Parses `:as` alias and `:only` filter options on an `(import ...)` declaration, rejecting duplicates/unknowns.
pub fn xal_mod_parse_imp_opts(opts: Val, tname: Val, expmap: Val, alias: Val, onlyset: Val, hasonly: Val) -> Val {
    if opts.is_none() {
        cons(true, vec![alias, onlyset, hasonly])
    } else {
        let kw = head(opts);
        if (!symbolp(kw)) {
            cons(None, concat("Module error: invalid import option in import of ", tname))
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if (!alias.is_none()) {
                    cons(None, concat("Module error: duplicate :as option in import of ", tname))
                } else if ((!pairp(tail(opts))) ||
                    (!symbolp(head(tail(opts)))) ||
                    head(tail(opts)).is_none() ||
                    al_eq(head(tail(opts)), true)) {
                    cons(None, concat("Module error: invalid :as option in import of ", tname))
                } else {
                    let al = string_downcase(head(tail(opts)).to_string());
                    if (!al_truthy(xal_mod_valid_seg_p(al))) {
                        cons(None, concat("Module error: invalid import alias ", head(tail(opts)).to_string()))
                    } else {
                        xal_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
                    }
                }
            } else if (ks == ":only") {
                if (al_truthy(hasonly) ||
                    (!pairp(tail(opts))) ||
                    (!al_truthy(xal_proper_list_p(head(tail(opts)))))) {
                    cons(None, concat("Module error: invalid :only option in import of ", tname))
                } else {
                    xal_let_ok((xal_mod_parse_only_list(head(tail(opts)), tname, expmap, HashMap::new()))(), xal_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, or, true))
                }
            } else {
                cons(None, concat("Module error: unknown import option ", ks))
            }
        }
    }
}

/// Binds unqualified imported names in scope while rejecting conflicts with local defs or other imports.
pub fn xal_mod_bind_unqual_keys(keys: Val, tname: Val, curmod: Val, localdefs: Val, unqual: Val) -> Val {
    if keys.is_none() {
        cons(true, unqual)
    } else {
        let k = head(keys);
        if ((!curmod.is_none()) && localdefs.contains_key(k)) {
            cons(
                None,
                concat("Module error: ambiguous import of ", k, " conflicts with local definition in ", curmod)
            )
        } else {
            let prev = unqual.get(k);
            let nq = concat(tname, "/", k);
            if ((!prev.is_none()) && (!(tail(prev) == nq))) {
                cons(
                    None,
                    concat("Module error: ambiguous unqualified import of ", k, " from ", head(prev), " and ", tname)
                )
            } else {
                xal_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, map_put(unqual, k, cons(tname, nq)))
            }
        }
    }
}

/// Validates an `(import ...)` form (self-import, unknown module, alias clash) and updates unqualified/alias maps.
pub fn xal_mod_process_import(impform: Val, curmod: Val, localdefs: Val, unqual: Val, aliases: Val, modmap: Val) -> Val {
    if ((!al_truthy(xal_proper_list_p(impform))) ||
        (!pairp(tail(impform))) ||
        (!symbolp(head(tail(impform)))) ||
        head(tail(impform)).is_none() ||
        al_eq(head(tail(impform)), true)) {
        cons(None, "Module error: invalid import declaration")
    } else {
        let tname = string_downcase(head(tail(impform)).to_string());
        if (!al_truthy(xal_mod_valid_name_p(tname))) {
            cons(None, concat("Module error: invalid module name ", head(tail(impform)).to_string()))
        } else if ((!curmod.is_none()) && (tname == curmod)) {
            cons(None, concat("Module error: module cannot import itself: ", curmod))
        } else if (!modmap.contains_key(tname)) {
            cons(None, concat("Module error: unknown module ", tname))
        } else {
            let mrec = modmap.get(tname);
            let expmap = al_at(mrec, 0);
            xal_let_ok((op(xal_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, HashMap::new(), None)))(), {
                let alias = al_at(op, 0);
                let onlyset = al_at(op, 1);
                let hasonly = al_at(op, 2);
                let allowed = (if al_truthy(hasonly) { onlyset } else { expmap });
                let qallowed = (if alias.is_none() { expmap } else { allowed });
                let apfx = (if alias.is_none() { tname } else { alias });
                let aprev = aliases.get(apfx);
                if ((!aprev.is_none()) && (!(al_at(aprev, 0) == tname))) {
                    cons(None, concat("Module error: duplicate import alias ", apfx))
                } else {
                    let naliases = map_put(aliases, apfx, vec![tname, qallowed, expmap]);
                    if alias.is_none() {
                        xal_let_ok((ur(xal_mod_bind_unqual_keys(map_keys(allowed), tname, curmod, localdefs, unqual)))(), cons(true, cons(ur, naliases)))
                    } else {
                        cons(true, cons(unqual, naliases))
                    }
                }
            })
        }
    }
}

/// env = (vec curmod defmap typmap adtset unqual aliases modmap tpset toptypes)
/// Returns the generic arity of an exported type in a target module, or nil if absent or unexported.
pub fn xal_mod_type_arity_in_mod(tmod: Val, nm: Val, modmap: Val) -> Val {
    if (!modmap.contains_key(tmod)) {
        None
    } else {
        let mrec = modmap.get(tmod);
        let expmap = al_at(mrec, 0);
        let typmap = al_at(mrec, 2);
        if (expmap.contains_key(nm) && typmap.contains_key(nm)) {
            typmap.get(nm)
        } else {
            None
        }
    }
}

/// Tests whether a name is an exported `struct` or `data` type of a given module.
pub fn xal_mod_is_exported_type_p(tmod: Val, nm: Val, modmap: Val) -> Val {
    (!(xal_mod_type_arity_in_mod(tmod, nm, modmap)).is_none())
}

/// Tests whether a symbol name is recorded as a nullary ADT constructor in an `adtset` map.
pub fn xal_mod_is_nullary_adt_p(nm: Val, adtset: Val) -> Val {
    ((!adtset.is_none()) && (adtset.contains_key(nm) && al_eq(adtset.get(nm), sym("nullary"))))
}

/// Checks whether an unqualified match-pattern symbol resolves to a local or imported nullary ADT constructor.
pub fn xal_mod_is_adt_ctor_p(nm: Val, unqual: Val, env: Val) -> Val {
    let curmod = al_at(env, 0);
    let adtset = al_at(env, 3);
    let modmap = al_at(env, 6);
    if ((!curmod.is_none()) && al_truthy(xal_mod_is_nullary_adt_p(nm, adtset))) {
        true
    } else if (unqual.is_none() || (!unqual.contains_key(nm))) {
        None
    } else {
        let tmod = head(unqual.get(nm));
        if (!modmap.contains_key(tmod)) {
            None
        } else {
            let mrec = modmap.get(tmod);
            if (al_at(mrec, 0)).contains_key(nm) {
                xal_mod_is_nullary_adt_p(nm, al_at(mrec, 3))
            } else {
                None
            }
        }
    }
}

/// Rewrites a value or type symbol to its canonical `mod/name` form, enforcing export/import visibility rules.
pub fn xal_mod_rw_sym(s: Val, lex: Val, istype: Val, env: Val) -> Val {
    if ((!symbolp(s)) || s.is_none() || al_eq(s, true)) {
        cons(true, s)
    } else {
        let nm = string_downcase(s.to_string());
        if ((nm == "/") || (nm == "fx/") || (nm == "f64/")) {
            cons(true, s)
        } else if ((!lex.is_none()) && lex.contains_key(nm)) {
            cons(true, s)
        } else {
            let curmod = al_at(env, 0);
            let defmap = al_at(env, 1);
            let typmap = al_at(env, 2);
            let unqual = al_at(env, 4);
            let aliases = al_at(env, 5);
            let modmap = al_at(env, 6);
            let sl = xal_last_slash_loop(nm, 0, -1);
            if (sl >= 0) {
                let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let mem = (&nm[al_wrap((sl + 1))..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if ((pfx.len() == 0) || (mem.len() == 0)) {
                    cons(None, concat("Module error: invalid qualified symbol ", nm))
                } else if (!aliases.contains_key(pfx)) {
                    if (!modmap.contains_key(pfx)) {
                        cons(None, concat("Module error: undefined alias ", pfx, " in ", nm))
                    } else {
                        let expmap = al_at(modmap.get(pfx), 0);
                        if (!expmap.contains_key(mem)) {
                            cons(None, concat("Module error: symbol ", mem, " is not exported by module ", pfx))
                        } else {
                            cons(None, concat("Module error: module ", pfx, " is not imported for ", nm))
                        }
                    }
                } else {
                    let arec = aliases.get(pfx);
                    let tm = al_at(arec, 0);
                    let imp_allowed = al_at(arec, 1);
                    let exp_allowed = al_at(arec, 2);
                    if (!exp_allowed.contains_key(mem)) {
                        cons(None, concat("Module error: symbol ", mem, " is not exported by module ", tm))
                    } else if (!imp_allowed.contains_key(mem)) {
                        cons(None, concat("Module error: symbol ", mem, " is not imported from module ", tm))
                    } else {
                        cons(true, string_to_symbol(concat(tm, "/", mem)))
                    }
                }
            } else if al_truthy(istype) {
                if ((!curmod.is_none()) && (!typmap.is_none()) && typmap.contains_key(nm)) {
                    cons(true, string_to_symbol(concat(curmod, "/", nm)))
                } else if ((!unqual.is_none()) && unqual.contains_key(nm)) {
                    let uhit = unqual.get(nm);
                    if al_truthy(xal_mod_is_exported_type_p(head(uhit), nm, modmap)) {
                        cons(true, string_to_symbol(tail(uhit)))
                    } else {
                        cons(true, s)
                    }
                } else {
                    cons(true, s)
                }
            } else if ((!curmod.is_none()) && (!defmap.is_none()) && defmap.contains_key(nm)) {
                cons(true, string_to_symbol(concat(curmod, "/", nm)))
            } else if ((!unqual.is_none()) && unqual.contains_key(nm)) {
                cons(true, string_to_symbol(tail(unqual.get(nm))))
            } else {
                cons(true, s)
            }
        }
    }
}

/// Adds unqualified imported exported types and their generic arities to the active type-arity map.
pub fn xal_mod_collect_typs_unqual(ks: Val, unqual: Val, modmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let tmod = head(unqual.get(k));
        let ar = xal_mod_type_arity_in_mod(tmod, k, modmap);
        xal_mod_collect_typs_unqual(tail(ks), unqual, modmap, (if ar.is_none() { acc } else { map_put(acc, k, ar) }))
    }
}

/// Combines top-level types, current-module types, and unqualified imported types into a unified type-arity map.
pub fn xal_mod_all_types_env(env: Val) -> Val {
    let typmap = al_at(env, 2);
    let unqual = al_at(env, 4);
    let modmap = al_at(env, 6);
    let toptypes = al_at(env, 8);
    let base0 = (if toptypes.is_none() { HashMap::new() } else { toptypes });
    let base1 = (if typmap.is_none() { base0 } else { xal_mod_merge_maps(base0, map_keys(typmap), typmap) });
    xal_mod_collect_typs_unqual((if unqual.is_none() { None } else { map_keys(unqual) }), unqual, modmap, base1)
}

/// Converts a string-keyed type-arity map into a symbol-keyed map for `xal-defstruct-raw-fields-with`.
pub fn xal_mod_to_sym_tmap(keys: Val, m: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        xal_mod_to_sym_tmap(tail(keys), m, map_put(acc, string_to_symbol(k), m.get(k)))
    }
}

/// Resolves the generic arity of a local, unqualified-imported, top-level, or alias-qualified type symbol.
pub fn xal_mod_type_arity_sym(t0: Val, env: Val) -> Val {
    if ((!symbolp(t0)) || t0.is_none() || al_eq(t0, true)) {
        None
    } else {
        let nm = string_downcase(t0.to_string());
        let sl = xal_last_slash_loop(nm, 0, -1);
        let modmap = al_at(env, 6);
        if (sl >= 0) {
            let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&nm[al_wrap((sl + 1))..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let aliases = al_at(env, 5);
            if ((pfx.len() > 0) && (mem.len() > 0) && (!aliases.is_none()) && aliases.contains_key(pfx)) {
                let arec = aliases.get(pfx);
                let tm = al_at(arec, 0);
                if (al_at(arec, 1)).contains_key(mem) {
                    xal_mod_type_arity_in_mod(tm, mem, modmap)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let tpset = al_at(env, 7);
            let typmap = al_at(env, 2);
            let unqual = al_at(env, 4);
            let toptypes = al_at(env, 8);
            if ((!tpset.is_none()) && tpset.contains_key(nm)) {
                0
            } else if ((!typmap.is_none()) && typmap.contains_key(nm)) {
                typmap.get(nm)
            } else if ((!unqual.is_none()) && unqual.contains_key(nm)) {
                xal_mod_type_arity_in_mod(head(unqual.get(nm)), nm, modmap)
            } else if ((!toptypes.is_none()) && toptypes.contains_key(nm)) {
                toptypes.get(nm)
            } else {
                None
            }
        }
    }
}

/// Validates a list of type arguments against the module flattener's visibility environment.
pub fn xal_mod_type_expr_list_p(xs: Val, env: Val, allow_bang: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xal_mod_type_expr_p_with(head(xs), env, allow_bang, true))) {
        xal_mod_type_expr_list_p(tail(xs), env, allow_bang)
    } else {
        None
    }
}

/// Recognizes built-in and module-visible user type expressions while enforcing `!` and type-arg placement rules.
pub fn xal_mod_type_expr_p_with(expr: Val, env: Val, allow_bang: Val, in_arg: Val) -> Val {
    if expr.is_none() {
        in_arg.is_none()
    } else if symbolp(expr) {
        if (al_eq(expr, true) || al_eq(expr, sym("_"))) {
            in_arg.is_none()
        } else if al_truthy(xal_sym_bang_p(expr)) {
            (if al_truthy(allow_bang) { xal_known_type_sym_p(expr) } else { None })
        } else {
            let ar = xal_mod_type_arity_sym(expr, env);
            al_or(xal_known_type_sym_p(expr), || ((!ar.is_none()) && (ar == 0)))
        }
    } else if (pairp(expr) &&
        al_truthy(xal_proper_list_p(expr)) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_truthy(xaln_tag_p(expr, true))))) {
        let hd = head(expr);
        let args = tail(expr);
        let has_bang = xal_sym_bang_p(hd);
        let s = xal_unbang_type_str(hd);
        let n = xal_proper_list_len(args);
        if al_truthy(has_bang) {
            if al_truthy(allow_bang) {
                (if (s == "vec") { (if (n == 1) { xal_mod_type_expr_p_with(head(args), env, None, true) } else { None }) } else { (if (s == "map") { (if (n == 2) { xal_mod_type_expr_list_p(args, env, None) } else { None }) } else { None }) })
            } else {
                None
            }
        } else if ((s == "list") || (s == "vec") || (s == "pvec")) {
            (if (n == 1) { xal_mod_type_expr_p_with(head(args), env, None, true) } else { None })
        } else if ((s == "map") || (s == "pair")) {
            (if (n == 2) { xal_mod_type_expr_list_p(args, env, None) } else { None })
        } else if (s == "values") {
            (if (n >= 1) { xal_mod_type_expr_list_p(args, env, None) } else { None })
        } else if (s == "struct") {
            if (n == 1) {
                if symbolp(head(args)) {
                    if (!head(args).is_none()) {
                        if (!(al_eq(head(args), true))) {
                            xal_mod_type_expr_p_with(head(args), env, None, true)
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
        } else if ((s == "fn") || (s == "function")) {
            if (n == 2) {
                if al_truthy(xal_proper_list_p(head(args))) {
                    if al_truthy(xal_mod_type_expr_list_p(head(args), env, None)) {
                        xal_mod_type_expr_p_with(head(tail(args)), env, None, true)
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
            let ar = xal_mod_type_arity_sym(hd, env);
            if (!ar.is_none()) {
                if (ar > 0) {
                    (if (n == ar) { xal_mod_type_expr_list_p(args, env, None) } else { None })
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

/// Recognizes top-level built-in and module-visible user type expressions so return refinements split accurately.
pub fn xal_mod_type_expr_p(expr: Val, env: Val) -> Val {
    xal_mod_type_expr_p_with(expr, env, true, None)
}

/// Alias delegating module-aware type-expression recognition to `xal-mod-type-expr-p`.
pub fn xal_mod_looks_like_type_p(expr: Val, env: Val) -> Val {
    xal_mod_type_expr_p(expr, env)
}

/// Tail-recursive type rewriter: returns (cons t new-type) or (cons nil err)
/// CPS helper initiating tail-recursive rewriting over a list of type-expression components.
pub fn xal_mod_rw_type_list(xs: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xal_mod_rw_type_cont(cons(true, None), tpset, env, kstk)
    } else {
        xal_mod_rw_type_eval(head(xs), tpset, env, cons(vec![None, tail(xs)], kstk))
    }
}

/// CPS evaluator rewriting type symbols in a type expression while leaving `!`-prefixed linear types intact.
pub fn xal_mod_rw_type_eval(texpr: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if symbolp(texpr) {
        if (texpr.is_none() || al_eq(texpr, true)) {
            xal_mod_rw_type_cont(cons(true, texpr), tpset, env, kstk)
        } else {
            let s = texpr.to_string();
            if ((s.len() > 0) && (al_at(s, 0) == 33)) {
                xal_mod_rw_type_cont(cons(true, texpr), tpset, env, kstk)
            } else {
                xal_mod_rw_type_cont(xal_mod_rw_sym(texpr, tpset, true, env), tpset, env, kstk)
            }
        }
    } else if (pairp(texpr) && al_truthy(xal_proper_list_p(texpr))) {
        xal_mod_rw_type_list(texpr, tpset, env, kstk)
    } else {
        xal_mod_rw_type_cont(cons(true, texpr), tpset, env, kstk)
    }
}

/// CPS continuation reconstructing rewritten compound type lists without recursion depth limits.
pub fn xal_mod_rw_type_cont(res: Val, tpset: Val, env: Val, kstk: Val) -> Val {
    if head(res).is_none() {
        res
    } else if kstk.is_none() {
        res
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let ndone = cons(tail(res), al_at(fr, 0));
        let todo = al_at(fr, 1);
        if todo.is_none() {
            xal_mod_rw_type_cont(cons(true, reverse(ndone)), tpset, env, rem)
        } else {
            xal_mod_rw_type_eval(head(todo), tpset, env, cons(vec![ndone, tail(todo)], rem))
        }
    }
}

/// Rewrites all module-local and imported type names inside a type expression into qualified `mod/type` symbols.
pub fn xal_mod_rw_type(texpr: Val, tpset: Val, env: Val) -> Val {
    let eff_tp = (if tpset.is_none() { al_at(env, 7) } else { tpset });
    xal_mod_rw_type_eval(texpr, eff_tp, env, None)
}

/// Tail-recursive match-pattern rewriter: returns (cons t (cons new-pat pvars)) or (cons nil err)
pub fn xal_mod_pat_eval(pat: Val, headp: Val, env: Val, pvars: Val, kstk: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        xal_mod_pat_cont(cons(true, pat), pvars, env, kstk)
    } else if symbolp(pat) {
        let sn = string_downcase(pat.to_string());
        if (sn == "_") {
            xal_mod_pat_cont(cons(true, pat), pvars, env, kstk)
        } else if al_truthy(headp) {
            xal_mod_pat_cont(xal_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        } else if ((xal_last_slash_loop(sn, 0, -1) >= 0) ||
            al_truthy(xal_mod_is_adt_ctor_p(sn, al_at(env, 4), env))) {
            xal_mod_pat_cont(xal_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        } else {
            xal_mod_pat_cont(cons(true, pat), map_put(pvars, sn, true), env, kstk)
        }
    } else if ((!pairp(pat)) || (!al_truthy(xal_proper_list_p(pat)))) {
        xal_mod_pat_cont(cons(true, pat), pvars, env, kstk)
    } else {
        let hd = head(pat);
        if ((!symbolp(hd)) || hd.is_none() || al_eq(hd, true)) {
            xal_mod_pat_cont(cons(true, pat), pvars, env, kstk)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xal_mod_pat_cont(cons(true, pat), pvars, env, kstk)
            } else {
                xal_let_ok((hdr(
                    if ((hn == "cons") || (hn == "vec") || (hn == "list") || (hn == "or")) {
                        cons(true, hd)
                    } else {
                        xal_mod_rw_sym(hd, None, None, env)
                    }
                ))(), xal_mod_pat_list(tail(pat), env, pvars, cons(vec![0, hdr, None], kstk)))
            }
        }
    }
}

/// CPS helper rewriting sub-patterns of a compound `match` pattern while collecting bound pattern vars.
pub fn xal_mod_pat_list(xs: Val, env: Val, pvars: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xal_mod_pat_cont(cons(true, None), pvars, env, kstk)
    } else {
        xal_mod_pat_eval(head(xs), None, env, pvars, cons(vec![1, None, tail(xs)], kstk))
    }
}

/// CPS continuation reassembling rewritten `match` patterns and threading collected pattern variables.
pub fn xal_mod_pat_cont(res: Val, pvars: Val, env: Val, kstk: Val) -> Val {
    if head(res).is_none() {
        res
    } else if kstk.is_none() {
        cons(true, cons(tail(res), pvars))
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let tag = al_at(fr, 0);
        if (tag == 0) {
            xal_mod_pat_cont(cons(true, cons(al_at(fr, 1), tail(res))), pvars, env, rem)
        } else {
            let ndone = cons(tail(res), al_at(fr, 1));
            let todo = al_at(fr, 2);
            if todo.is_none() {
                xal_mod_pat_cont(cons(true, reverse(ndone)), pvars, env, rem)
            } else {
                xal_mod_pat_eval(head(todo), None, env, pvars, cons(vec![1, ndone, tail(todo)], rem))
            }
        }
    }
}

/// Rewrites any type annotation on a `let`/`let*` binding LHS `(x ty)` without qualifying the bound variable name.
pub fn xal_mod_rw_bnd_pair(b: Val, tpset: Val, env: Val) -> Val {
    if (!pairp(b)) {
        cons(true, b)
    } else {
        let lhs = head(b);
        if (pairp(lhs) &&
            al_truthy(xal_proper_list_p(lhs)) &&
            pairp(tail(lhs)) &&
            tail(tail(lhs)).is_none()) {
            xal_let_ok((tr(xal_mod_rw_type(head(tail(lhs)), tpset, env)))(), cons(true, vec![head(lhs), tr]))
        } else {
            cons(true, lhs)
        }
    }
}

/// Extracts the lowercased bound variable name from a bare or typed `let` binding LHS.
pub fn xal_mod_bnd_var_name(lhs: Val) -> Val {
    let s = (if pairp(lhs) { head(lhs) } else { lhs });
    if (symbolp(s) && (!s.is_none()) && (!(al_eq(s, true)))) {
        string_downcase(s.to_string())
    } else {
        None
    }
}

/// Adds all variable names from a parallel `let` binding list into the lexical-shadowing map.
pub fn xal_mod_add_bnds_lex(bnds: Val, lex: Val) -> Val {
    if bnds.is_none() {
        lex
    } else {
        let b = head(bnds);
        let vn = (if pairp(b) { xal_mod_bnd_var_name(head(b)) } else { None });
        xal_mod_add_bnds_lex(tail(bnds), (if vn.is_none() { lex } else { map_put(lex, vn, true) }))
    }
}

/// Rewrites parameter type annotations and refinement predicates in a function or lambda parameter list.
pub fn xal_mod_rw_params_loop(ps: Val, lex: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        cons(true, cons(reverse(acc), lex))
    } else if (!pairp(ps)) {
        cons(None, "Module error: malformed parameter list")
    } else {
        let p = head(ps);
        if symbolp(p) {
            xal_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))
        } else if (pairp(p) && al_truthy(xal_proper_list_p(p)) && (xal_proper_list_len(p) == 2)) {
            xal_let_ok((tr(xal_mod_rw_type(head(tail(p)), None, env)))(), xal_mod_rw_params_loop(tail(ps), lex, env, cons(vec![head(p), tr], acc)))
        } else if (pairp(p) && al_truthy(xal_proper_list_p(p)) && (xal_proper_list_len(p) == 3)) {
            xal_let_ok((tr(xal_mod_rw_type(head(tail(p)), None, env)))(pr(xal_mod_rw_expr_eval(nth(2, p), lex, env, None))), xal_mod_rw_params_loop(tail(ps), lex, env, cons(vec![head(p), tr, pr], acc)))
        } else {
            xal_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))
        }
    }
}

/// Extends lexical scope with parameter names before rewriting their type annotations and refinement clauses.
pub fn xal_mod_rw_params(ps: Val, lex: Val, env: Val) -> Val {
    let nlex = (if al_truthy(xal_proper_list_p(ps)) { xal_mod_sym_list_to_str_map(ps, (if lex.is_none() { HashMap::new() } else { lex })) } else { (if lex.is_none() { HashMap::new() } else { lex }) });
    xal_mod_rw_params_loop(ps, nlex, env, None)
}

/// Tail-recursive expression rewriter: returns (cons t new-expr) or (cons nil err)
/// CPS helper rewriting a list of expressions under a shared lexical environment.
pub fn xal_mod_rw_expr_list(xs: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xal_mod_rw_expr_cont(cons(true, None), lex, env, kstk)
    } else {
        xal_mod_rw_expr_eval(head(xs), lex, env, cons(vec![0, None, tail(xs), lex], kstk))
    }
}

/// CPS helper rewriting each `cond` clause's test and body expressions in sequence.
pub fn xal_mod_rw_cond_step(cls: Val, ndone: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xal_mod_rw_expr_cont(cons(true, reverse(ndone)), lex, env, kstk)
    } else {
        let cl0 = head(cls);
        if (pairp(cl0) && al_truthy(xal_proper_list_p(cl0))) {
            xal_mod_rw_expr_list(cl0, lex, env, cons(vec![5, ndone, tail(cls), lex], kstk))
        } else {
            cons(None, "Module error: malformed cond clause")
        }
    }
}

/// CPS helper rewriting `case` clause bodies while leaving quoted datum key lists untouched.
pub fn xal_mod_rw_case_step(cls: Val, ndone: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xal_mod_rw_expr_cont(cons(true, reverse(ndone)), lex, env, kstk)
    } else {
        let cl0 = head(cls);
        if (pairp(cl0) && al_truthy(xal_proper_list_p(cl0))) {
            xal_mod_rw_expr_list(tail(cl0), lex, env, cons(vec![7, ndone, tail(cls), head(cl0), lex], kstk))
        } else {
            cons(None, "Module error: malformed case clause")
        }
    }
}

/// CPS helper rewriting `match` arm patterns, optional `:when` guards, and bodies under pattern-extended lexical scope.
pub fn xal_mod_rw_match_step(cls: Val, ndone: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xal_mod_rw_expr_cont(cons(true, reverse(ndone)), lex, env, kstk)
    } else {
        let cl0 = head(cls);
        let sr = xal_split_match_clause(cl0);
        if (al_at(sr, 0)).is_none() {
            cons(None, "Module error: malformed match clause")
        } else {
            let pat = al_at(sr, 1);
            let hasg = al_at(sr, 2);
            let guard = al_at(sr, 3);
            let body = al_at(sr, 4);
            xal_let_ok((pr(xal_mod_pat_eval(pat, None, env, (if lex.is_none() { HashMap::new() } else { lex }), None)))(), {
                let npat = head(pr);
                let clex = tail(pr);
                if al_truthy(hasg) {
                    xal_mod_rw_expr_eval(guard, clex, env, cons(vec![9, ndone, tail(cls), npat, body, clex, lex], kstk))
                } else {
                    xal_mod_rw_expr_list(body, clex, env, cons(vec![8, ndone, tail(cls), npat, None, None, lex], kstk))
                }
            })
        }
    }
}

/// CPS expression rewriter qualifying module/imported references while respecting lexical shadowing and special forms.
pub fn xal_mod_rw_expr_eval(expr: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if vecp(expr) {
        xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
    } else if (!pairp(expr)) {
        if symbolp(expr) {
            xal_mod_rw_expr_cont(xal_mod_rw_sym(expr, lex, None, env), lex, env, kstk)
        } else {
            xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
        }
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if ((!symbolp(hd)) || hd.is_none() || al_eq(hd, true)) {
            xal_mod_rw_expr_list(expr, lex, env, kstk)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
            } else if (hn == "module") {
                cons(None, "Module error: module must be at top level")
            } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
                if ((!pairp(args)) || (!al_truthy(xal_proper_list_p(head(args))))) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    let bnds = head(args);
                    let body = tail(args);
                    if bnds.is_none() {
                        xal_mod_rw_expr_list(body, lex, env, cons(vec![1, vec![hd, None]], kstk))
                    } else {
                        let b0 = head(bnds);
                        if (!(pairp(b0) && al_truthy(xal_proper_list_p(b0)) && (xal_proper_list_len(b0) == 2))) {
                            xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                        } else {
                            xal_let_ok((lr(xal_mod_rw_bnd_pair(b0, None, env)))(), xal_mod_rw_expr_eval(head(tail(b0)), lex, env, cons(vec![2, hd, None, tail(bnds), body, lr, lex, (hn == "let*"), lex], kstk)))
                        }
                    }
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if ((!pairp(args)) || (!pairp(tail(args))) || (!al_truthy(xal_proper_list_p(head(args))))) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    let nlex = xal_mod_sym_list_to_str_map(head(args), (if lex.is_none() { HashMap::new() } else { lex }));
                    xal_mod_rw_expr_eval(head(tail(args)), lex, env, cons(vec![3, hd, head(args), tail(tail(args)), nlex], kstk))
                }
            } else if (hn == "lambda") {
                if (!pairp(args)) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    xal_let_ok((pr(xal_mod_rw_params(head(args), lex, env)))(), {
                        let nparams = head(pr);
                        let nlex = tail(pr);
                        xal_mod_rw_expr_list(tail(args), nlex, env, cons(vec![1, vec![hd, nparams]], kstk))
                    })
                }
            } else if (hn == "case") {
                if (!pairp(args)) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    xal_mod_rw_expr_eval(head(args), lex, env, cons(vec![4, hd, tail(args), lex], kstk))
                }
            } else if (hn == "cond") {
                xal_mod_rw_cond_step(args, None, lex, env, cons(vec![1, vec![hd]], kstk))
            } else if (hn == "match") {
                if (!pairp(args)) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    xal_mod_rw_expr_eval(head(args), lex, env, cons(vec![6, hd, tail(args), lex], kstk))
                }
            } else if ((hn == "if") ||
                (hn == "and") ||
                (hn == "or") ||
                (hn == "progn") ||
                (hn == "while") ||
                (hn == "with-arena") ||
                (hn == "values") ||
                (hn == "future") ||
                (hn == "->>")) {
                xal_mod_rw_expr_list(args, lex, env, cons(vec![1, vec![hd]], kstk))
            } else if ((hn == "setq") || (hn == "defvar")) {
                if (!pairp(args)) {
                    xal_mod_rw_expr_cont(cons(true, expr), lex, env, kstk)
                } else {
                    xal_let_ok((vr(xal_mod_rw_sym(head(args), lex, None, env)))(), xal_mod_rw_expr_list(tail(args), lex, env, cons(vec![1, vec![hd, vr]], kstk)))
                }
            } else {
                xal_let_ok((hr(xal_mod_rw_sym(hd, lex, None, env)))(), xal_mod_rw_expr_list(args, lex, env, cons(vec![1, vec![hr]], kstk)))
            }
        }
    }
}

/// CPS continuation machine reassembling rewritten expressions across list, `let`/`let*`, `bind`, `case`, `cond`, and `match` frames.
pub fn xal_mod_rw_expr_cont(res: Val, lex: Val, env: Val, kstk: Val) -> Val {
    if head(res).is_none() {
        res
    } else if kstk.is_none() {
        res
    } else {
        let val = tail(res);
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = al_at(fr, 0);
        match kind {
            0 => {
                let ndone = cons(val, al_at(fr, 1));
                let todo = al_at(fr, 2);
                let clex = al_at(fr, 3);
                if todo.is_none() {
                    xal_mod_rw_expr_cont(cons(true, reverse(ndone)), lex, env, rem)
                } else {
                    xal_mod_rw_expr_eval(head(todo), clex, env, cons(vec![0, ndone, tail(todo), clex], rem))
                }
            }
            1 => {
                xal_mod_rw_expr_cont(cons(true, xal_append_fast(al_at(fr, 1), val)), lex, env, rem)
            }
            2 => {
                let hd = al_at(fr, 1);
                let ndone = cons(vec![al_at(fr, 5), val], al_at(fr, 2));
                let btodo = al_at(fr, 3);
                let body = al_at(fr, 4);
                let curlex = al_at(fr, 6);
                let isstar = al_at(fr, 7);
                let baselex = al_at(fr, 8);
                let vn = xal_mod_bnd_var_name(al_at(fr, 5));
                let nextlex = if (al_truthy(isstar) && (!vn.is_none())) {
                    map_put((if curlex.is_none() { HashMap::new() } else { curlex }), vn, true)
                } else {
                    curlex
                };
                if btodo.is_none() {
                    let rbnds = reverse(ndone);
                    let flex = if al_truthy(isstar) {
                        nextlex
                    } else {
                        xal_mod_add_bnds_lex(rbnds, (if baselex.is_none() { HashMap::new() } else { baselex }))
                    };
                    xal_mod_rw_expr_list(body, flex, env, cons(vec![1, vec![hd, rbnds]], rem))
                } else {
                    let bn = head(btodo);
                    if (!(pairp(bn) && al_truthy(xal_proper_list_p(bn)) && (xal_proper_list_len(bn) == 2))) {
                        cons(None, "Module error: malformed let/let* binding")
                    } else {
                        xal_let_ok((lr(xal_mod_rw_bnd_pair(bn, None, env)))(), xal_mod_rw_expr_eval(head(tail(bn)), nextlex, env, cons(vec![2, hd, ndone, tail(btodo), body, lr, nextlex, isstar, baselex], rem)))
                    }
                }
            }
            3 => {
                xal_mod_rw_expr_list(al_at(fr, 3), al_at(fr, 4), env, cons(vec![1, vec![al_at(fr, 1), al_at(fr, 2), val]], rem))
            }
            4 => {
                xal_mod_rw_case_step(al_at(fr, 2), None, al_at(fr, 3), env, cons(vec![1, vec![al_at(fr, 1), val]], rem))
            }
            5 => {
                xal_mod_rw_cond_step(al_at(fr, 2), cons(val, al_at(fr, 1)), al_at(fr, 3), env, rem)
            }
            6 => {
                xal_mod_rw_match_step(al_at(fr, 2), None, al_at(fr, 3), env, cons(vec![1, vec![al_at(fr, 1), val]], rem))
            }
            7 => {
                let ncl = cons(al_at(fr, 3), val);
                xal_mod_rw_case_step(al_at(fr, 2), cons(ncl, al_at(fr, 1)), al_at(fr, 4), env, rem)
            }
            8 => {
                let npat = al_at(fr, 3);
                let hasg = al_at(fr, 4);
                let gval = al_at(fr, 5);
                let ncl = if al_truthy(hasg) {
                    cons(npat, cons(sym(":when"), cons(gval, val)))
                } else {
                    cons(npat, val)
                };
                xal_mod_rw_match_step(al_at(fr, 2), cons(ncl, al_at(fr, 1)), al_at(fr, 6), env, rem)
            }
            9 => {
                xal_mod_rw_expr_list(al_at(fr, 4), al_at(fr, 5), env, cons(vec![8, al_at(fr, 1), al_at(fr, 2), al_at(fr, 3), true, val, al_at(fr, 6)], rem))
            }
            _ => {
                xal_mod_rw_expr_cont(cons(true, apply(vec, val)), lex, env, rem)
            }
        }
    }
}

/// Entry point rewriting all module-qualified and imported references inside a single expression.
pub fn xal_mod_rw_expr(expr: Val, lex: Val, env: Val) -> Val {
    xal_mod_rw_expr_eval(expr, lex, env, None)
}

/// Rewrites a list of top-level or contract expressions sequentially under a lexical environment.
pub fn xal_mod_rw_exprs_loop(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        xal_let_ok((er(xal_mod_rw_expr(head(xs), lex, env)))(), xal_mod_rw_exprs_loop(tail(xs), lex, env, cons(er, acc)))
    }
}

/// Decides whether a 2-element module return spec `(t0 p0)` is a return refinement `(ty pred)` vs a compound type.
pub fn xal_mod_ret_is_refinement_p(rawret: Val, env: Val) -> Val {
    let t0 = head(rawret);
    let p0 = head(tail(rawret));
    let tpset = al_at(env, 7);
    let res_is_tp = ((!tpset.is_none()) && tpset.contains_key("result"));
    if (al_eq(p0, sym("result")) &&
        (!al_truthy(res_is_tp)) &&
        (!(al_truthy(xal_mod_type_expr_p_with(p0, env, None, true))))) {
        true
    } else if (!pairp(p0)) {
        None
    } else if symbolp(t0) {
        let ts = string_downcase(t0.to_string());
        let mres = (if (!al_truthy(res_is_tp)) { xal_ret_mentions_result_p(p0) } else { None });
        if ((ts == "values") || (ts == "fn") || (ts == "function") || (ts == "struct")) {
            None
        } else if ((ts == "list") ||
            (ts == "vec") ||
            (ts == "pvec") ||
            (ts == "!vec") ||
            (ts == "map") ||
            (ts == "!map") ||
            (ts == "pair")) {
            (if al_truthy(mres) { mres } else { xal_ret_pred_head_p(p0) })
        } else {
            let ar = xal_mod_type_arity_sym(t0, env);
            if ((!ar.is_none()) && (ar > 0)) {
                if ((ar == 1) && (!al_truthy(mres)) && al_truthy(xal_mod_type_expr_p_with(p0, env, None, true))) {
                    None
                } else if al_truthy(mres) {
                    true
                } else {
                    None
                }
            } else {
                true
            }
        }
    } else {
        true
    }
}

/// Rewrites a function's return type and optional `(ty pred)` refinement predicate (with `result` in lexical scope).
pub fn xal_mod_rw_ret_sig(rawret: Val, lex: Val, env: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(xal_proper_list_p(rawret)) &&
        (xal_proper_list_len(rawret) == 2) &&
        al_truthy(xal_mod_ret_is_refinement_p(rawret, env))) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        xal_let_ok((tr(xal_mod_rw_type(t0, None, env)))(), {
            let elex = map_put((if lex.is_none() { HashMap::new() } else { lex }), "result", true);
            xal_let_ok((pr(xal_mod_rw_expr(p0, elex, env)))(), cons(true, vec![tr, pr]))
        })
    } else {
        xal_mod_rw_type(rawret, None, env)
    }
}

/// Splits the tail of a `def`/`defun` after parameters into optional `-> ret`, optional `!cap`, and body forms.
pub fn xal_mod_split_defun_sig(rest: Val) -> Val {
    let hasret = if pairp(rest) {
        if al_truthy(xal_arrow_sym_p(head(rest))) {
            (pairp(tail(rest)) && pairp(tail(tail(rest))))
        } else {
            None
        }
    } else {
        None
    };
    let rawret = (if al_truthy(hasret) { head(tail(rest)) } else { None });
    let afterret = (if al_truthy(hasret) { tail(tail(rest)) } else { rest });
    let hascap = if pairp(afterret) {
        (if pairp(tail(afterret)) { xal_cap_form_p(head(afterret)) } else { None })
    } else {
        None
    };
    let rawcap = (if al_truthy(hascap) { head(afterret) } else { None });
    let bforms = (if al_truthy(hascap) { tail(afterret) } else { afterret });
    vec![hasret, rawret, hascap, rawcap, bforms]
}

/// Rewrites leading `requires`/`ensures`/`decreases` clauses (adding `result` for `ensures`) followed by body expressions.
pub fn xal_mod_rw_contracts_body(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(xs);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "ensures") {
                let elex = map_put((if lex.is_none() { HashMap::new() } else { lex }), "result", true);
                xal_let_ok((er(xal_mod_rw_exprs_loop(tail(f), elex, env, None)))(), xal_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), er), acc)))
            } else if ((hn == "requires") || (hn == "decreases")) {
                xal_let_ok((er(xal_mod_rw_exprs_loop(tail(f), lex, env, None)))(), xal_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), er), acc)))
            } else {
                xal_let_ok((er(xal_mod_rw_exprs_loop(xs, lex, env, None)))(), cons(true, xal_append_fast(reverse(acc), er)))
            }
        } else {
            xal_let_ok((er(xal_mod_rw_exprs_loop(xs, lex, env, None)))(), cons(true, xal_append_fast(reverse(acc), er)))
        }
    }
}

/// Rewrites field type annotations inside a `struct` or `data` variant definition under its generic type parameters.
pub fn xal_mod_rw_struct_fields(fields: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if fields.is_none() {
        cons(true, reverse(acc))
    } else {
        let sp = head(fields);
        if (pairp(sp) && pairp(tail(sp))) {
            xal_let_ok((tr(xal_mod_rw_type(head(tail(sp)), tpset, env)))(), xal_mod_rw_struct_fields(tail(fields), tpset, env, cons(vec![head(sp), tr], acc)))
        } else {
            xal_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))
        }
    }
}

/// Qualifies every variant constructor name of a module `data` declaration and rewrites its field types.
pub fn xal_mod_rw_data_vars(vars: Val, curmod: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if vars.is_none() {
        cons(true, reverse(acc))
    } else {
        let v = head(vars);
        if symbolp(v) {
            let nv = if curmod.is_none() {
                v
            } else {
                string_to_symbol(concat(curmod, "/", string_downcase(v.to_string())))
            };
            xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        } else if pairp(v) {
            let vn = string_downcase(head(v).to_string());
            let nv = (if curmod.is_none() { head(v) } else { string_to_symbol(concat(curmod, "/", vn)) });
            xal_let_ok((fr(xal_mod_rw_struct_fields(tail(v), tpset, env, None)))(), xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, fr), acc)))
        } else {
            xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))
        }
    }
}

/// Qualifies a `struct` or `data` header type name with `curmod/` while preserving generic type parameters.
pub fn xal_mod_rw_top_hdr(hdr: Val, curmod: Val) -> Val {
    if curmod.is_none() {
        hdr
    } else if symbolp(hdr) {
        string_to_symbol(concat(curmod, "/", string_downcase(hdr.to_string())))
    } else {
        cons(string_to_symbol(concat(curmod, "/", string_downcase(head(hdr).to_string()))), tail(hdr))
    }
}

/// Qualifies a module `def`/`defun` name (preserving explicit type parameters) and rewrites its parameters, return signature, contracts, and body.
pub fn xal_mod_rw_def_form(f: Val, env: Val) -> Val {
    if ((!al_truthy(xal_proper_list_p(f))) || (xal_proper_list_len(f) < 4)) {
        cons(true, f)
    } else {
        xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(), {
            let curmod = al_at(env, 0);
            let fnm = head(hr);
            let tparams = tail(hr);
            let nfnm = if curmod.is_none() {
                fnm
            } else {
                string_to_symbol(concat(curmod, "/", string_downcase(fnm.to_string())))
            };
            let nhdr = (if tparams.is_none() { nfnm } else { cons(nfnm, tparams) });
            let tpset = (if tparams.is_none() { None } else { xal_mod_str_list_to_map(tparams, HashMap::new()) });
            let env2 = if tpset.is_none() {
                env
            } else {
                vec![
                    al_at(env, 0),
                    al_at(env, 1),
                    al_at(env, 2),
                    al_at(env, 3),
                    al_at(env, 4),
                    al_at(env, 5),
                    al_at(env, 6),
                    tpset,
                    al_at(env, 8)
                ]
            };
            xal_let_ok((pr(xal_mod_rw_params(nth(2, f), None, env2)))(), {
                let nparams = head(pr);
                let lex0 = tail(pr);
                let sig = xal_mod_split_defun_sig(tail(tail(tail(f))));
                let hasret = al_at(sig, 0);
                xal_let_ok((rr(
                    if al_truthy(hasret) {
                        xal_mod_rw_ret_sig(al_at(sig, 1), lex0, env2)
                    } else {
                        cons(true, None)
                    }
                ))(), {
                    let hascap = al_at(sig, 2);
                    let rawcap = al_at(sig, 3);
                    xal_let_ok((br(xal_mod_rw_contracts_body(al_at(sig, 4), lex0, env2, None)))(), {
                        let withcap = (if al_truthy(hascap) { cons(rawcap, br) } else { br });
                        let nrest = (if al_truthy(hasret) { cons(sym("->"), cons(rr, withcap)) } else { withcap });
                        cons(true, cons(head(f), cons(nhdr, cons(nparams, nrest))))
                    })
                })
            })
        })
    }
}

/// Qualifies a module `law`/`bidi-law`/`verify-theorem` name and rewrites its LHS/RHS under its quantified vars.
pub fn xal_mod_rw_law_form(f: Val, env: Val) -> Val {
    if (!al_truthy(xal_law_form_valid_p(f))) {
        xal_malformed_law(f)
    } else {
        let curmod = al_at(env, 0);
        let lnm = head(tail(f));
        let nlnm = if curmod.is_none() {
            lnm
        } else {
            string_to_symbol(concat(curmod, "/", string_downcase(lnm.to_string())))
        };
        let vars = nth(2, f);
        let lex = xal_mod_sym_list_to_str_map(vars, HashMap::new());
        xal_let_ok((lr(xal_mod_rw_expr(nth(3, f), lex, env)))(rr(xal_mod_rw_expr(nth(4, f), lex, env))), cons(true, vec![head(f), nlnm, vars, lr, rr]))
    }
}

/// Flattens `(module ...)` blocks and `(import ...)` forms into qualified top-level forms matching compiler semantics.
pub fn xal_mod_rw_top_list(forms: Val, env: Val, stk: Val, acc: Val) -> Val {
    if forms.is_none() {
        if stk.is_none() {
            cons(true, reverse(acc))
        } else {
            let top = head(stk);
            xal_mod_rw_top_list(tail(top), head(top), tail(stk), acc)
        }
    } else {
        let f = head(forms);
        let curmod = al_at(env, 0);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                let mname = string_downcase(head(tail(f)).to_string());
                let mrec = (al_at(env, 6)).get(mname);
                let menv = vec![
                    mname,
                    al_at(mrec, 1),
                    al_at(mrec, 2),
                    al_at(mrec, 3),
                    HashMap::new(),
                    HashMap::new(),
                    al_at(env, 6),
                    None,
                    al_at(env, 8)
                ];
                xal_mod_rw_top_list(tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            } else if (hn == "import") {
                xal_let_ok((ir(xal_mod_process_import(f, curmod, al_at(env, 1), al_at(env, 4), al_at(env, 5), al_at(env, 6))))(), {
                    let nenv = vec![
                        curmod,
                        al_at(env, 1),
                        al_at(env, 2),
                        al_at(env, 3),
                        head(ir),
                        tail(ir),
                        al_at(env, 6),
                        None,
                        al_at(env, 8)
                    ];
                    xal_mod_rw_top_list(tail(forms), nenv, stk, acc)
                })
            } else if (hn == "export") {
                if curmod.is_none() {
                    xal_mod_rw_top_list(tail(forms), env, stk, cons(f, acc))
                } else {
                    xal_mod_rw_top_list(tail(forms), env, stk, acc)
                }
            } else if (hn == "type") {
                if (!(al_truthy(xal_proper_list_p(f)) && (xal_proper_list_len(f) == 3))) {
                    cons(None, "Type error: malformed type alias")
                } else {
                    xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(), {
                        let tpset = xal_mod_str_list_to_map(tail(hr), HashMap::new());
                        let nhdr = xal_mod_rw_top_hdr(head(tail(f)), curmod);
                        xal_let_ok((tr(xal_mod_rw_type(nth(2, f), tpset, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(vec![sym("type"), nhdr, tr], acc)))
                    })
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                xal_let_ok((dr(xal_mod_rw_def_form(f, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(dr, acc)))
            } else if ((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) {
                xal_let_ok((lr(xal_mod_rw_law_form(f, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(lr, acc)))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
                if hdr.is_none() {
                    cons(None, "Module error: invalid struct definition")
                } else {
                    let tpset = xal_mod_str_list_to_map(tail(hdr), HashMap::new());
                    let all_tm = xal_mod_all_types_env(env);
                    let sym_tm = xal_mod_to_sym_tmap(map_keys(all_tm), all_tm, HashMap::new());
                    let fields = xal_defstruct_raw_fields_with(tail(tail(f)), sym_tm, tail(hdr));
                    let nhdr = xal_mod_rw_top_hdr(head(tail(f)), curmod);
                    xal_let_ok((fr(xal_mod_rw_struct_fields(fields, tpset, env, None)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(cons(head(f), cons(nhdr, fr)), acc)))
                }
            } else if (hn == "data") {
                let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
                if hdr.is_none() {
                    cons(None, "Module error: invalid data definition")
                } else {
                    let tpset = xal_mod_str_list_to_map(tail(hdr), HashMap::new());
                    let nhdr = xal_mod_rw_top_hdr(head(tail(f)), curmod);
                    xal_let_ok((vr(xal_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, vr)), acc)))
                }
            } else if (hn == "defvar") {
                if (!(xal_proper_list_len(f) == 3)) {
                    xal_mod_rw_top_list(tail(forms), env, stk, cons(f, acc))
                } else {
                    let nv = if curmod.is_none() {
                        head(tail(f))
                    } else {
                        string_to_symbol(concat(curmod, "/", string_downcase(head(tail(f)).to_string())))
                    };
                    xal_let_ok((rr(xal_mod_rw_expr(nth(2, f), None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(vec![head(f), nv, rr], acc)))
                }
            } else {
                xal_let_ok((er(xal_mod_rw_expr(f, None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(er, acc)))
            }
        } else {
            xal_let_ok((er(xal_mod_rw_expr(f, None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(er, acc)))
        }
    }
}

/// Top-level module flattener: collects modules, checks import cycles, validates exports, and rewrites all forms.
pub fn xal_expand_modules(forms: Val) -> Val {
    if (!al_truthy(xal_mod_has_forms_p(forms))) {
        cons(true, forms)
    } else {
        let top_sym_tmap = xal_mod_collect_body_tnames(forms, HashMap::new());
        xal_let_ok((col(xal_mod_collect_loop(forms, top_sym_tmap, HashMap::new(), None, HashMap::new(), HashMap::new(), HashMap::new())))(_cyc(xal_mod_check_cycles(al_at(col, 1), al_at(col, 0)))), {
            let env0 = vec![
                None,
                al_at(col, 2),
                al_at(col, 3),
                al_at(col, 4),
                HashMap::new(),
                HashMap::new(),
                al_at(col, 0),
                None,
                al_at(col, 3)
            ];
            xal_mod_rw_top_list(forms, env0, None, None)
        })
    }
}

/// Rejects special forms and declarations from being used as thread-last (`->>`) pipeline steps.
pub fn xal_thread_bad_head_p(hn: Val) -> Val {
    (
        (hn == "quote") ||
        (
            (hn == "__xa_vec_lit") ||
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
                                                                                                    (hn == "type") ||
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
                                                                                                                                                                ((hn == "unquote-splicing") || ((hn == "defmacro") || ((hn == "nil") || (hn == "t"))))
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Fast scan checking whether any form in the program mentions the `->>` threading macro.
pub fn xal_has_thread_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if al_eq(e, sym("->>")) {
            true
        } else if pairp(e) {
            xal_has_thread_loop(cons(head(e), cons(tail(e), rem)))
        } else {
            xal_has_thread_loop(rem)
        }
    }
}

/// Collects every symbol appearing in the program so fresh `->>` temp bindings (`__th_N`) cannot capture user vars.
pub fn xal_thread_used_loop(stk: Val, used: Val) -> Val {
    if stk.is_none() {
        used
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xal_thread_used_loop(rem, map_put(used, string_downcase(e.to_string()), true))
        } else if pairp(e) {
            xal_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        } else {
            xal_thread_used_loop(rem, used)
        }
    }
}

/// Allocates the next hygienic `__th_N` temporary symbol not present in the program's used-symbol set.
pub fn xal_thread_fresh(n: Val, used: Val) -> Val {
    let nm = concat("__th_", n.to_string());
    if used.contains_key(nm) {
        xal_thread_fresh(al_wrap((n + 1)), used)
    } else {
        (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, true))
    }
}

/// Appends the threaded temporary symbol as the last argument of one `->>` step (bare fn or call list).
pub fn xal_thread_apply_step(st: Val, tsym: Val) -> Val {
    if symbolp(st) {
        if (st.is_none() ||
            al_eq(st, true) ||
            al_truthy(xal_thread_bad_head_p(string_downcase(st.to_string())))) {
            cons(None, concat("Invalid ->> step: ", format_sexp(st)))
        } else {
            cons(true, vec![st, tsym])
        }
    } else if (pairp(st) && al_truthy(xal_proper_list_p(st))) {
        let shd = head(st);
        if (pairp(shd) ||
            (symbolp(shd) &&
                (!shd.is_none()) &&
                (!(al_eq(shd, true))) &&
                (!al_truthy(xal_thread_bad_head_p(string_downcase(shd.to_string())))))) {
            cons(true, append(st, vec![tsym]))
        } else {
            cons(None, concat("Invalid ->> step: ", format_sexp(st)))
        }
    } else {
        cons(None, concat("Invalid ->> step: ", format_sexp(st)))
    }
}

/// Lowers a multi-step `->>` pipeline into a hygienic `let*` chain matching the compiler's `->>` expansion.
pub fn xal_thread_build_letstar(steps: Val, prev_sym: Val, n: Val, used: Val, acc: Val) -> Val {
    let ar = xal_thread_apply_step(head(steps), prev_sym);
    if head(ar).is_none() {
        (None, tail(ar), n, used)
    } else if tail(steps).is_none() {
        (true, vec![sym("let*"), reverse(acc), tail(ar)], n, used)
    } else {
        let (nsym, n1, u1) = xal_thread_fresh(n, used);
        xal_thread_build_letstar(tail(steps), nsym, n1, u1, cons(vec![nsym, tail(ar)], acc))
    }
}

/// Expands `->>` forms across a list of argument or body expressions while threading the hygiene counter.
pub fn xal_thread_expand_list(xs: Val, n: Val, used: Val, acc: Val) -> Val {
    if xs.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let (ok, v, n1, u1) = xal_thread_expand_expr(head(xs), n, used);
        if ok.is_none() {
            (None, v, n1, u1)
        } else {
            xal_thread_expand_list(tail(xs), n1, u1, cons(v, acc))
        }
    }
}

/// Expands `->>` forms inside `let`/`let*`/`par-let` initializer expressions.
pub fn xal_thread_expand_bnds(bnds: Val, n: Val, used: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let b = head(bnds);
        if (pairp(b) && al_truthy(xal_proper_list_p(b)) && (xal_proper_list_len(b) == 2)) {
            let (ok, rv, n1, u1) = xal_thread_expand_expr(head(tail(b)), n, used);
            if ok.is_none() {
                (None, rv, n1, u1)
            } else {
                xal_thread_expand_bnds(tail(bnds), n1, u1, cons(vec![head(b), rv], acc))
            }
        } else {
            xal_thread_expand_bnds(tail(bnds), n, used, cons(b, acc))
        }
    }
}

/// Expands `->>` forms across all test and body expressions of `cond` clauses.
pub fn xal_thread_expand_cond(cls: Val, n: Val, used: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl))) {
            let (ok, cl2, n1, u1) = xal_thread_expand_list(cl, n, used, None);
            if ok.is_none() {
                (None, cl2, n1, u1)
            } else {
                xal_thread_expand_cond(tail(cls), n1, u1, cons(cl2, acc))
            }
        } else {
            xal_thread_expand_cond(tail(cls), n, used, cons(cl, acc))
        }
    }
}

/// Expands `->>` forms inside `case` clause bodies without altering datum key lists.
pub fn xal_thread_expand_case(cls: Val, n: Val, used: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl))) {
            let (ok, b2, n1, u1) = xal_thread_expand_list(tail(cl), n, used, None);
            if ok.is_none() {
                (None, b2, n1, u1)
            } else {
                xal_thread_expand_case(tail(cls), n1, u1, cons(cons(head(cl), b2), acc))
            }
        } else {
            xal_thread_expand_case(tail(cls), n, used, cons(cl, acc))
        }
    }
}

/// Expands `->>` forms inside `match` `:when` guards and arm bodies while leaving patterns intact.
pub fn xal_thread_expand_match(cls: Val, n: Val, used: Val, acc: Val) -> Val {
    if cls.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xal_proper_list_p(cl)) && pairp(tail(cl))) {
            let pat = head(cl);
            let rest = tail(cl);
            if (symbolp(head(rest)) &&
                (string_downcase(head(rest).to_string()) == ":when") &&
                pairp(tail(rest)) &&
                pairp(tail(tail(rest)))) {
                let (ok, g2, n1, u1) = xal_thread_expand_expr(head(tail(rest)), n, used);
                if ok.is_none() {
                    (None, g2, n1, u1)
                } else {
                    let (ok2, b2, n2, u2) = xal_thread_expand_list(tail(tail(rest)), n1, u1, None);
                    if ok2.is_none() {
                        (None, b2, n2, u2)
                    } else {
                        xal_thread_expand_match(tail(cls), n2, u2, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc))
                    }
                }
            } else {
                let (ok, b2, n1, u1) = xal_thread_expand_list(rest, n, used, None);
                if ok.is_none() {
                    (None, b2, n1, u1)
                } else {
                    xal_thread_expand_match(tail(cls), n1, u1, cons(cons(pat, b2), acc))
                }
            }
        } else {
            xal_thread_expand_match(tail(cls), n, used, cons(cl, acc))
        }
    }
}

/// Recursively expands every `->>` expression into hygienic `let*` chains while skipping quoted datums.
pub fn xal_thread_expand_expr(expr: Val, n: Val, used: Val) -> Val {
    if (!pairp(expr)) {
        (true, expr, n, used)
    } else if (!al_truthy(xal_proper_list_p(expr))) {
        if (symbolp(head(expr)) && (string_downcase(head(expr).to_string()) == "->>")) {
            (None, "Malformed ->>: improper argument list", n, used)
        } else {
            (true, expr, n, used)
        }
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xal_thread_expand_list(expr, n, used, None)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                (true, expr, n, used)
            } else if (hn == "->>") {
                if args.is_none() {
                    (None, "Syntax error: ->> requires at least 1 argument", n, used)
                } else if tail(args).is_none() {
                    xal_thread_expand_expr(head(args), n, used)
                } else {
                    let (tsym, n1, u1) = xal_thread_fresh(n, used);
                    let (ok, built, n2, u2) = xal_thread_build_letstar(tail(args), tsym, n1, u1, vec![vec![tsym, head(args)]]);
                    if ok.is_none() {
                        (None, built, n2, u2)
                    } else {
                        xal_thread_expand_expr(built, n2, u2)
                    }
                }
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                pairp(args) &&
                al_truthy(xal_proper_list_p(head(args)))) {
                let (ok, b2, n1, u1) = xal_thread_expand_bnds(head(args), n, used, None);
                if ok.is_none() {
                    (None, b2, n1, u1)
                } else {
                    let (ok2, bd2, n2, u2) = xal_thread_expand_list(tail(args), n1, u1, None);
                    if ok2.is_none() {
                        (None, bd2, n2, u2)
                    } else {
                        (true, cons(hd, cons(b2, bd2)), n2, u2)
                    }
                }
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(args) && pairp(tail(args))) {
                let (ok, p2, n1, u1) = xal_thread_expand_expr(head(tail(args)), n, used);
                if ok.is_none() {
                    (None, p2, n1, u1)
                } else {
                    let (ok2, bd2, n2, u2) = xal_thread_expand_list(tail(tail(args)), n1, u1, None);
                    if ok2.is_none() {
                        (None, bd2, n2, u2)
                    } else {
                        (true, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2)
                    }
                }
            } else if ((hn == "lambda") && pairp(args)) {
                let (ok, bd2, n1, u1) = xal_thread_expand_list(tail(args), n, used, None);
                if ok.is_none() {
                    (None, bd2, n1, u1)
                } else {
                    (true, cons(hd, cons(head(args), bd2)), n1, u1)
                }
            } else if (hn == "cond") {
                let (ok, c2, n1, u1) = xal_thread_expand_cond(args, n, used, None);
                if ok.is_none() {
                    (None, c2, n1, u1)
                } else {
                    (true, cons(hd, c2), n1, u1)
                }
            } else if ((hn == "case") && pairp(args)) {
                let (ok, k2, n1, u1) = xal_thread_expand_expr(head(args), n, used);
                if ok.is_none() {
                    (None, k2, n1, u1)
                } else {
                    let (ok2, c2, n2, u2) = xal_thread_expand_case(tail(args), n1, u1, None);
                    if ok2.is_none() {
                        (None, c2, n2, u2)
                    } else {
                        (true, cons(hd, cons(k2, c2)), n2, u2)
                    }
                }
            } else if ((hn == "match") && pairp(args)) {
                let (ok, s2, n1, u1) = xal_thread_expand_expr(head(args), n, used);
                if ok.is_none() {
                    (None, s2, n1, u1)
                } else {
                    let (ok2, c2, n2, u2) = xal_thread_expand_match(tail(args), n1, u1, None);
                    if ok2.is_none() {
                        (None, c2, n2, u2)
                    } else {
                        (true, cons(hd, cons(s2, c2)), n2, u2)
                    }
                }
            } else {
                let (ok, a2, n1, u1) = xal_thread_expand_list(args, n, used, None);
                if ok.is_none() {
                    (None, a2, n1, u1)
                } else {
                    (true, cons(hd, a2), n1, u1)
                }
            }
        }
    }
}

/// Expands `->>` forms appearing inside parameter refinement predicates `(x ty pred)`.
pub fn xal_thread_expand_params(ps: Val, n: Val, used: Val, acc: Val) -> Val {
    if ps.is_none() {
        (true, reverse(acc), n, used)
    } else {
        let p = head(ps);
        if (pairp(p) && al_truthy(xal_proper_list_p(p)) && (xal_proper_list_len(p) == 3)) {
            let (ok, pr2, n1, u1) = xal_thread_expand_expr(nth(2, p), n, used);
            if ok.is_none() {
                (None, pr2, n1, u1)
            } else {
                xal_thread_expand_params(tail(ps), n1, u1, cons(vec![head(p), head(tail(p)), pr2], acc))
            }
        } else {
            xal_thread_expand_params(tail(ps), n, used, cons(p, acc))
        }
    }
}

/// Expands `->>` forms across a function's return refinement, contracts, and body after its parameter list.
pub fn xal_thread_expand_rest(rest: Val, n: Val, used: Val) -> Val {
    if (pairp(rest) &&
        symbolp(head(rest)) &&
        (string_downcase(head(rest).to_string()) == "->") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest)))) {
        let rt = head(tail(rest));
        let after = tail(tail(rest));
        let (ok, rt2, n1, u1) = if (pairp(rt) &&
        al_truthy(xal_proper_list_p(rt)) &&
        (xal_proper_list_len(rt) == 2) &&
        pairp(head(tail(rt)))) {
    {
        let (okp, pr2, np, up) = xal_thread_expand_expr(head(tail(rt)), n, used);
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
        } else if (pairp(after) && al_truthy(xal_cap_form_p(head(after))) && pairp(tail(after))) {
            let (ok2, b2, n2, u2) = xal_thread_expand_list(tail(after), n1, u1, None);
            if ok2.is_none() {
                (None, b2, n2, u2)
            } else {
                (true, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2)
            }
        } else {
            let (ok2, b2, n2, u2) = xal_thread_expand_list(after, n1, u1, None);
            if ok2.is_none() {
                (None, b2, n2, u2)
            } else {
                (true, cons(head(rest), cons(rt2, b2)), n2, u2)
            }
        }
    } else if (pairp(rest) && al_truthy(xal_cap_form_p(head(rest))) && pairp(tail(rest))) {
        let (ok, b2, n1, u1) = xal_thread_expand_list(tail(rest), n, used, None);
        if ok.is_none() {
            (None, b2, n1, u1)
        } else {
            (true, cons(head(rest), b2), n1, u1)
        }
    } else {
        xal_thread_expand_list(rest, n, used, None)
    }
}

/// Expands `->>` across all top-level functions, laws, and expressions while leaving type declarations untouched.
pub fn xal_thread_expand_top_loop(forms: Val, n: Val, used: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(true, reverse(acc))
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xal_proper_list_p(f)) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") ||
                (hn == "defstruct") ||
                (hn == "data") ||
                (hn == "type") ||
                (hn == "export")) {
                xal_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
            } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                al_truthy(xal_proper_list_p(nth(2, f)))) {
                let (ok, ps2, n1, u1) = xal_thread_expand_params(nth(2, f), n, used, None);
                if ok.is_none() {
                    cons(None, ps2)
                } else {
                    let (ok2, r2, n2, u2) = xal_thread_expand_rest(tail(tail(tail(f))), n1, u1);
                    if ok2.is_none() {
                        cons(None, r2)
                    } else {
                        xal_thread_expand_top_loop(tail(forms), n2, u2, cons(cons(head(f), cons(head(tail(f)), cons(ps2, r2))), acc))
                    }
                }
            } else if (((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) &&
                (xal_proper_list_len(f) >= 5) &&
                symbolp(head(tail(f))) &&
                al_truthy(xal_proper_list_p(nth(2, f)))) {
                let (ok1, l2, n1, u1) = xal_thread_expand_expr(nth(3, f), n, used);
                if ok1.is_none() {
                    cons(None, l2)
                } else {
                    let (ok2, r2, n2, u2) = xal_thread_expand_expr(nth(4, f), n1, u1);
                    if ok2.is_none() {
                        cons(None, r2)
                    } else {
                        xal_thread_expand_top_loop(tail(forms), n2, u2, cons(
                            cons(
                                head(f),
                                cons(head(tail(f)), cons(nth(2, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))
                            ),
                            acc
                        ))
                    }
                }
            } else {
                let (ok, f2, n1, u1) = xal_thread_expand_expr(f, n, used);
                if ok.is_none() {
                    cons(None, f2)
                } else {
                    xal_thread_expand_top_loop(tail(forms), n1, u1, cons(f2, acc))
                }
            }
        } else if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "->>")) {
            cons(None, "Malformed ->>: improper argument list")
        } else {
            xal_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
        }
    }
}

/// Top-level `->>` expansion pass running after module flattening so extractor and compiler desugar identically.
pub fn xal_expand_thread_forms(forms: Val) -> Val {
    if (!al_truthy(xal_has_thread_loop(vec![forms]))) {
        cons(true, forms)
    } else {
        let used = xal_thread_used_loop(vec![forms], HashMap::new());
        xal_thread_expand_top_loop(forms, 1, used, None)
    }
}

/// Returns a 4-value failure tuple `(nil msg 0 0)` for `xal-translate-program`.
pub fn xal_fail_mv4(msg: Val) -> Val {
    (None, msg, 0, 0)
}

/// Tests whether a pattern contains an `or` sub-pattern outside quoted data.
pub fn xal_pat_has_or_p(pat: Val) -> Val {
    if (!pairp(pat)) {
        None
    } else if (!al_truthy(xal_proper_list_p(pat))) {
        None
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        None
    } else if al_eq(head(pat), sym("or")) {
        true
    } else {
        xal_pats_have_or_p(tail(pat))
    }
}

/// Tests whether any pattern in a list contains an `or` sub-pattern.
pub fn xal_pats_have_or_p(pats: Val) -> Val {
    if (!pairp(pats)) {
        None
    } else if al_truthy(xal_pat_has_or_p(head(pats))) {
        true
    } else {
        xal_pats_have_or_p(tail(pats))
    }
}

/// Counts the or-free disjuncts of a pattern, saturating at 129 so huge products are never built.
pub fn xal_pat_disj_count(pat: Val) -> Val {
    if ((!pairp(pat)) ||
        (!al_truthy(xal_proper_list_p(pat))) ||
        al_eq(head(pat), sym("quote")) ||
        al_eq(head(pat), sym("__xa_vec_lit"))) {
        1
    } else if al_eq(head(pat), sym("or")) {
        xal_pat_disj_count_sum(tail(pat), 0)
    } else {
        xal_pat_disj_count_prod(tail(pat), 1)
    }
}

/// Saturating sum of the disjunct counts of `or` alternatives.
pub fn xal_pat_disj_count_sum(alts: Val, acc: Val) -> Val {
    if (acc > 128) {
        129
    } else if alts.is_none() {
        acc
    } else {
        xal_pat_disj_count_sum(tail(alts), al_wrap((acc + xal_pat_disj_count(head(alts)))))
    }
}

/// Saturating product of the disjunct counts of compound-pattern arguments (0 when an argument is an empty `or`).
pub fn xal_pat_disj_count_prod(args: Val, acc: Val) -> Val {
    if (acc == 0) {
        0
    } else if (acc > 128) {
        129
    } else if args.is_none() {
        acc
    } else {
        xal_pat_disj_count_prod(tail(args), al_wrap((acc * xal_pat_disj_count(head(args)))))
    }
}

/// Lists a pattern's or-free disjuncts, leftmost `or` varying slowest (the compiler's distribution order).
pub fn xal_pat_disjuncts(pat: Val) -> Val {
    if ((!pairp(pat)) ||
        (!al_truthy(xal_proper_list_p(pat))) ||
        al_eq(head(pat), sym("quote")) ||
        al_eq(head(pat), sym("__xa_vec_lit"))) {
        vec![pat]
    } else if al_eq(head(pat), sym("or")) {
        xal_pat_disjuncts_alts(tail(pat), None)
    } else {
        xal_cons_each(head(pat), xal_pat_combos(tail(pat)))
    }
}

/// Concatenates the disjuncts of each `or` alternative in order.
pub fn xal_pat_disjuncts_alts(alts: Val, racc: Val) -> Val {
    if alts.is_none() {
        reverse(racc)
    } else {
        xal_pat_disjuncts_alts(tail(alts), xal_rev_append(xal_pat_disjuncts(head(alts)), racc))
    }
}

/// Cartesian product of the arguments' disjunct lists, leftmost argument varying slowest.
pub fn xal_pat_combos(args: Val) -> Val {
    if args.is_none() {
        vec![None]
    } else {
        let rest = xal_pat_combos(tail(args));
        xal_pat_combos_each(xal_pat_disjuncts(head(args)), rest, None)
    }
}

/// Prefixes every combination in `rest` with each disjunct of the current argument, in order.
pub fn xal_pat_combos_each(ds: Val, rest: Val, racc: Val) -> Val {
    if ds.is_none() {
        reverse(racc)
    } else {
        xal_pat_combos_each(tail(ds), rest, xal_rev_append(xal_cons_each(head(ds), rest), racc))
    }
}

/// Conses `x` onto every list in `xss`.
pub fn xal_cons_each(x: Val, xss: Val) -> Val {
    if xss.is_none() {
        None
    } else {
        cons(cons(x, head(xss)), xal_cons_each(x, tail(xss)))
    }
}

/// Normalizes one match clause pattern: bare `else` -> `_`; nested `or`s distributed (empty `or`s are left for the
/// validator to reject; more than 128 disjuncts fails closed like the compiler).
pub fn xal_mnorm_pat(pat: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        cons(true, sym("_"))
    } else if (!al_truthy(xal_pat_has_or_p(pat))) {
        cons(true, pat)
    } else {
        let n = xal_pat_disj_count(pat);
        if (n == 0) {
            cons(true, pat)
        } else if (n > 128) {
            cons(None, "Match error: or-pattern expansion exceeds 128 branches")
        } else {
            let ds = xal_pat_disjuncts(pat);
            cons(true, (if tail(ds).is_none() { head(ds) } else { cons(sym("or"), ds) }))
        }
    }
}

/// Normalizes the pattern of every clause in a `match`/`recv-match` clause list (non-pattern entries kept).
pub fn xal_mnorm_clauses(cls: Val, racc: Val) -> Val {
    if cls.is_none() {
        cons(true, reverse(racc))
    } else if (!pairp(cls)) {
        cons(true, xal_rev_append(racc, cls))
    } else if (!pairp(head(cls))) {
        xal_mnorm_clauses(tail(cls), cons(head(cls), racc))
    } else if (pairp(head(head(cls))) &&
        symbolp(head(head(head(cls)))) &&
        (string_downcase(head(head(head(cls))).to_string()) == ":after")) {
        xal_mnorm_clauses(tail(cls), cons(head(cls), racc))
    } else {
        xal_let_ok(np(xal_mnorm_pat(head(head(cls))))(), xal_mnorm_clauses(tail(cls), cons(cons(np, tail(head(cls))), racc)))
    }
}

/// Normalizes the clause patterns of one `match`/`recv-match` form.
pub fn xal_mnorm_match_form(e: Val) -> Val {
    if al_eq(head(e), sym("recv-match")) {
        xal_let_ok((ncls(xal_mnorm_clauses(tail(e), None)))(), cons(true, cons(head(e), ncls)))
    } else if pairp(tail(e)) {
        xal_let_ok((ncls(xal_mnorm_clauses(tail(tail(e)), None)))(), cons(true, cons(head(e), cons(head(tail(e)), ncls))))
    } else {
        cons(true, e)
    }
}

/// Explicit-stack rewriter applying `xal-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
/// quoted data is left untouched. Returns `(t . expr)` or `(nil . err)`.
pub fn xal_mnorm_eval(e: Val, kstk: Val) -> Val {
    if ((!pairp(e)) ||
        (!al_truthy(xal_proper_list_p(e))) ||
        al_eq(head(e), sym("quote")) ||
        al_eq(head(e), sym("__xa_vec_lit")) ||
        al_eq(head(e), sym("quasiquote"))) {
        xal_mnorm_cont(cons(true, e), kstk)
    } else {
        let r = if (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match"))) {
            xal_mnorm_match_form(e)
        } else {
            cons(true, e)
        };
        if head(r).is_none() {
            r
        } else {
            xal_mnorm_eval(head(tail(r)), cons(vec![None, tail(tail(r))], kstk))
        }
    }
}

/// Continuation step of `xal-mnorm-eval` rebuilding normalized lists bottom-up.
pub fn xal_mnorm_cont(res: Val, kstk: Val) -> Val {
    if head(res).is_none() {
        res
    } else if kstk.is_none() {
        res
    } else {
        let fr = head(kstk);
        let done = cons(tail(res), al_at(fr, 0));
        let todo = al_at(fr, 1);
        if todo.is_none() {
            xal_mnorm_cont(cons(true, reverse(done)), tail(kstk))
        } else {
            xal_mnorm_eval(head(todo), cons(vec![done, tail(todo)], tail(kstk)))
        }
    }
}

/// Packs a 4-slot failure vector `(vec nil msg 0 0)` for arena-wrapped translation steps.
pub fn xal_fail_vec4(msg: Val) -> Val {
    vec![None, msg, 0, 0]
}

/// Push all defun bodies and `requires`/`ensures`/`decreases` clauses onto one flat worklist for shared static soundness gates.
pub fn xal_collect_stk_from_defuns(defuns: Val, acc: Val) -> Val {
    if defuns.is_none() {
        acc
    } else {
        let drec = head(defuns);
        xal_collect_stk_from_defuns(tail(defuns), xal_rev_append(al_at(drec, 6), xal_rev_append(al_at(drec, 7), xal_rev_append(al_at(drec, 8), xal_rev_append(al_at(drec, 2), acc)))))
    }
}

/// Push both sides of every parsed law onto the shared static-validation expression worklist.
pub fn xal_collect_stk_from_laws(laws: Val, acc: Val) -> Val {
    if laws.is_none() {
        acc
    } else {
        let f = head(laws);
        xal_collect_stk_from_laws(tail(laws), cons(nth(3, f), cons(nth(4, f), acc)))
    }
}

/// Runs all static soundness and hygiene gates (duplicates, collisions, matches, div0, typed-vecs, type topo-sort).
pub fn xal_translate_validate(tdecls: Val, defuns: Val, laws: Val, top_other: Val, tenv: Val) -> Val {
    let stk0 = xal_rev_append(top_other, None);
    let stk1 = xal_collect_stk_from_laws(laws, stk0);
    let stk2 = xal_collect_stk_from_defuns(defuns, stk1);
    xal_let_ok((_dup(xal_check_dup_tdecls_loop(tdecls, HashMap::new(), HashMap::new())))(
        _col(xal_check_lean_collisions(tdecls, defuns, laws, tenv)),
        _mat(xal_check_match_dups_loop(stk2, tenv)),
        _dz(xal_check_div0_loop(stk2)),
        _iv(xal_check_i64vec_parsed(defuns, laws, top_other, tenv))
    ), xal_topo_sort_tdecls(tdecls))
}

/// PROOF-2: a function with `requires` carries a proof obligation at every call site, which only the
/// typed extraction generates (_h_req).  An untyped function (extracted to the AVal model) that calls
/// or references such a function would silently skip the obligation, so fail closed (same rule as
/// alien-verify: "cannot call typed/contracted function ... from untyped function").
/// Collects the map of all functions carrying `requires` preconditions whose call sites must be statically checked.
pub fn xal_collect_req_names(defuns: Val, acc: Val) -> Val {
    if defuns.is_none() {
        acc
    } else if (!(al_at(head(defuns), 6)).is_none()) {
        xal_collect_req_names(tail(defuns), map_put(acc, al_at(head(defuns), 0), true))
    } else {
        xal_collect_req_names(tail(defuns), acc)
    }
}

/// Scans an untyped function body for any call or reference to a precondition-bearing function.
pub fn xal_find_req_mention(stk: Val, reqs: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        if e.is_none() {
            xal_find_req_mention(tail(stk), reqs)
        } else if symbolp(e) {
            if reqs.contains_key(e) {
                e
            } else {
                xal_find_req_mention(tail(stk), reqs)
            }
        } else if pairp(e) {
            xal_find_req_mention(cons(head(e), cons(tail(e), tail(stk))), reqs)
        } else if vecp(e) {
            xal_find_req_mention(tail(stk), reqs)
        } else {
            xal_find_req_mention(tail(stk), reqs)
        }
    }
}

/// Enforces PROOF-2 by rejecting untyped functions that call or mention functions with unchecked `requires` contracts.
pub fn xal_check_untyped_req_calls(defuns: Val, tsigs: Val, reqs: Val) -> Val {
    if defuns.is_none() {
        cons(true, None)
    } else if tsigs.contains_key(al_at(head(defuns), 0)) {
        xal_check_untyped_req_calls(tail(defuns), tsigs, reqs)
    } else {
        let hit = xal_find_req_mention(al_at(head(defuns), 2), reqs);
        if hit.is_none() {
            xal_check_untyped_req_calls(tail(defuns), tsigs, reqs)
        } else {
            cons(
                None,
                concat("Lean verify error: untyped function '", (al_at(head(defuns), 0)).to_string(), "' calls or references '", hit.to_string(), "' which has requires; add type annotations to the caller so the precondition is checked")
            )
        }
    }
}

/// Runs call-graph/SCC/fuel analysis and emits the Lean 4 namespace with either inline prelude or AlienPrelude .olean import.
pub fn xal_translate_emit_opts(mod_name: Val, defuns: Val, tdecls_ord: Val, laws: Val, def_map: Val, tenv: Val, use_pre: Val) -> Val {
    let cg = xal_build_callgraph_loop(defuns, def_map, HashMap::new());
    let cyc = xal_find_cycles(defuns, cg);
    let dcnt0 = xal_proper_list_len(defuns);
    let fp_lim = (if (dcnt0 > 256) { dcnt0 } else { 256 });
    let nf = (if (cyc.len() == 0) { cyc } else { xal_prop_fuel_loop(defuns, cg, cyc, fp_lim) });
    let mut_ = (if (cyc.len() == 0) { cyc } else { xal_mark_mutual_loop(defuns, cg, cyc, nf, fp_lim) });
    let (nonf, mutf, wrapf) = xal_split_defuns_loop(defuns, nf, mut_, None, None, None);
    let nonf_ord = xal_topo_sort(nonf, cg);
    let wrapf_ord = xal_topo_sort(wrapf, cg);
    let cg_noself = xal_build_noself_cg_loop(mutf, cg, HashMap::new());
    let mutf_ord = xal_topo_sort(mutf, cg_noself);
    let s_pre = if al_truthy(use_pre) {
        xal_emit_prelude_import(mod_name)
    } else {
        xal_emit_prelude(mod_name)
    };
    let s_types = xal_emit_type_decls_loop(tdecls_ord, xal_tenv_smap(tenv), xal_tenv_dmap(tenv), None);
    let nonf_res = xal_emit_nonfuel_defuns_loop(nonf_ord, nf, HashMap::new(), tenv, cg, None);
    if (al_at(nonf_res, 0)).is_none() {
        vec![None, al_at(nonf_res, 1), 0, 0]
    } else {
        let s_nonf = al_at(nonf_res, 1);
        let tsigs1 = al_at(nonf_res, 2);
        let s_mut = (if mutf.is_none() { "" } else { (if tail(mutf).is_none() { xal_emit_mutual_defun(head(mutf), nf, tenv) } else { concat("mutual\n", xal_emit_defuns_loop(mutf, 2, nf, tenv, None), "end\n\n") }) });
        let s_wrap = xal_emit_defuns_loop(wrapf_ord, 3, nf, tenv, None);
        let mut_t_res = xal_emit_rec_typed_loop(mutf_ord, cyc, cg, nf, tsigs1, tenv, None);
        if (al_at(mut_t_res, 0)).is_none() {
            vec![None, al_at(mut_t_res, 1), 0, 0]
        } else {
            let wrap_t_res = xal_emit_rec_typed_loop(wrapf_ord, cyc, cg, nf, al_at(mut_t_res, 2), tenv, None);
            if (al_at(wrap_t_res, 0)).is_none() {
                vec![None, al_at(wrap_t_res, 1), 0, 0]
            } else {
                let rq = xal_check_untyped_req_calls(defuns, al_at(wrap_t_res, 2), xal_collect_req_names(defuns, HashMap::new()));
                if head(rq).is_none() {
                    vec![None, tail(rq), 0, 0]
                } else {
                    let s_rec_t = concat(al_at(mut_t_res, 1), al_at(wrap_t_res, 1));
                    let s_laws = xal_emit_laws_loop(laws, nf, def_map, cg, tenv, None);
                    let out = bytes_concat(vec![s_pre, s_types, s_nonf, s_mut, s_wrap, s_rec_t, s_laws, "end ", mod_name, "\n"]);
                    let dcnt = xal_proper_list_len(defuns);
                    let lcnt = xal_count_lines(out);
                    vec![true, out, dcnt, lcnt]
                }
            }
        }
    }
}

/// Runs call-graph/SCC/fuel analysis and emits the standalone Lean 4 namespace with inline prelude.
pub fn xal_translate_emit(mod_name: Val, defuns: Val, tdecls_ord: Val, laws: Val, def_map: Val, tenv: Val) -> Val {
    xal_translate_emit_opts(mod_name, defuns, tdecls_ord, laws, def_map, tenv, None)
}

/// End-to-end AST-to-Lean 4 pipeline with optional precompiled AlienPrelude import (for --self-test).
pub fn xal_translate_program_opts(forms0: Val, mod_name: Val, use_pre: Val) -> Val {
    xal_let_ok_or(xal_fail_mv4, (nforms(xal_mnorm_eval(forms0, None)))(
        mforms(xal_expand_modules(nforms)),
        forms(xal_expand_thread_forms(mforms)),
        pinfo(xal_verify_purity_and_parse(forms))
    ), {
        let parsed = tail(pinfo);
        let (defuns, tdecls, laws, def_map, tenv, top_other) = xal_collect_parsed_loop(parsed, None, None, None, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
        let vres = xal_translate_validate(tdecls, defuns, laws, top_other, tenv);
        if head(vres).is_none() {
            (None, tail(vres), 0, 0)
        } else {
            let r = xal_translate_emit_opts(mod_name, defuns, tail(vres), laws, def_map, tenv, use_pre);
            (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
        }
    })
}

/// End-to-end AST-to-Lean 4 pipeline: module expansion, `->>` desugaring, purity/soundness audits, and standalone emission.
pub fn xal_translate_program(forms0: Val, mod_name: Val) -> Val {
    xal_translate_program_opts(forms0, mod_name, None)
}

/// Locates a trusted Lean 4 binary (explicit path, user-owned ~/.local|~/.elan dirs, PATH, or system bin).
// !caps: (!fs-ro !exec)
pub fn xal_resolve_lean(explicit: Val) -> Val {
    if ((!explicit.is_none()) && al_truthy(xal_executable_p(explicit))) {
        explicit
    } else {
        let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd], "");
        let found = (if (nth(0, ex) == 0) { xal_trim_right(nth(1, ex)) } else { "" });
        if ((found.len() > 0) && al_truthy(xal_executable_p(found))) {
            found
        } else if al_truthy(xal_executable_p("/usr/local/bin/lean")) {
            "/usr/local/bin/lean"
        } else if al_truthy(xal_executable_p("/usr/bin/lean")) {
            "/usr/bin/lean"
        } else {
            None
        }
    }
}

/// Executes the Lean 4 kernel on a generated self-test file with bounded worker threads and optional LEAN_PATH for precompiled AlienPrelude.olean.
// !caps: !exec
pub fn xal_st_run_lean_opts(lean_bin: Val, tmp_dir: Val, path: Val, threads: Val, use_pre: Val) -> Val {
    let tstr = threads.to_string();
    if al_truthy(use_pre) {
        sys_exec(
            vec![
                "/bin/sh",
                "-c",
                "LEAN_PATH=\"$1\" exec -- \"$2\" -j \"$3\" \"--root=$4\" \"$5\"",
                "_",
                tmp_dir,
                lean_bin,
                tstr,
                tmp_dir,
                path
            ],
            ""
        )
    } else {
        sys_exec(vec![lean_bin, "-j", tstr, concat("--root=", tmp_dir), path], "")
    }
}

/// Executes the Lean 4 kernel on a generated self-test file rooted in a private temp directory.
// !caps: !exec
pub fn xal_st_run_lean(lean_bin: Val, tmp_dir: Val, path: Val) -> Val {
    xal_st_run_lean_opts(lean_bin, tmp_dir, path, 4, None)
}

/// Precompiles the exact shared AlienPrelude body once into tmp-dir/AlienPrelude.olean with zero sorry and zero warnings.
// !caps: (!io !fs !exec)
pub fn xal_st_build_prelude(lean_bin: Val, tmp_dir: Val, threads: Val) -> Val {
    let pre_lean = concat(tmp_dir, "/AlienPrelude.lean");
    let pre_olean = concat(tmp_dir, "/AlienPrelude.olean");
    let src = bytes_concat(
        vec![
            "-- Precompiled Alien Lean 4 Core Prelude (for --self-test)\n",
            "namespace AlienPrelude\n\n",
            xal_emit_prelude_body(),
            "end AlienPrelude\n"
        ]
    );
    let _w = write_file(pre_lean, src);
    let ex = sys_exec(
        vec![lean_bin, "-j", threads.to_string(), concat("--root=", tmp_dir), "-o", pre_olean, pre_lean],
        ""
    );
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    let no_sorry = (
        (!(al_truthy(xal_str_contains_p(src, "sorry")))) &&
        (
            (!(al_truthy(xal_str_contains_p(out, "sorryAx")))) &&
            (
                (!(al_truthy(xal_str_contains_p(err, "sorryAx")))) &&
                (
                    (!(al_truthy(xal_str_contains_p(out, "uses 'sorry'")))) &&
                    (
                        (!(al_truthy(xal_str_contains_p(err, "uses 'sorry'")))) &&
                        (
                            (!(al_truthy(xal_str_contains_p(out, "uses `sorry`")))) &&
                            (!(al_truthy(xal_str_contains_p(err, "uses `sorry`"))))
                        )
                    )
                )
            )
        )
    );
    let no_warn = (
        (!(al_truthy(xal_str_contains_p(out, "warning:")))) &&
        (!(al_truthy(xal_str_contains_p(err, "warning:"))))
    );
    let has_olean = xal_regular_file_p(pre_olean);
    let ok = if (rc == 0) {
        (if al_truthy(no_sorry) { (if al_truthy(no_warn) { has_olean } else { None }) } else { None })
    } else {
        None
    };
    if al_truthy(ok) {
        true
    } else {
        print(concat("[FAIL] alien-prelude-olean -- rc=", rc.to_string(), " olean=", (if al_truthy(has_olean) { "t" } else { "nil" }), " no_sorry=", (if al_truthy(no_sorry) { "t" } else { "nil" }), " no_warn=", (if al_truthy(no_warn) { "t" } else { "nil" }), " err=", err, " out=", out));
        None
    }
}

/// Prints a standardized `[PASS]` or `[FAIL]` self-test line with optional diagnostic detail.
// !caps: !io
pub fn xal_st_report(name: Val, ok: Val, detail: Val) -> Val {
    print(concat((if al_truthy(ok) { "[PASS] " } else { "[FAIL] " }), name, (if (detail.len() == 0) { "" } else { concat(" -- ", detail) })));
    ok
}

/// Optional-tool preflight: a Lean-kernel check without a lean binary is an explicit [SKIP]
/// (counted as neither PASS nor FAIL), never silently omitted.
// !caps: !io
pub fn xal_st_skip(name: Val) -> Val {
    print(concat("[SKIP] ", name, ": lean not found"));
    true
}

/// Verifies that every negative test snippet in a list parses cleanly and is rejected by `xal-translate-program`.
pub fn xal_st_all_rejected_p(srcs: Val) -> Val {
    if srcs.is_none() {
        true
    } else {
        xal_let_ok_nil(p(xal_parse_lisp(head(srcs)))(), {
            let (ok, _msg, _dc, _lc) = xal_translate_program(p, "RejectTest");
            if ok.is_none() {
                xal_st_all_rejected_p(tail(srcs))
            } else {
                None
            }
        })
    }
}

/// Verifies that every invalid-literal snippet (such as f64 floats) fails closed in `xal-parse-lisp`.
pub fn xal_st_all_parse_fail_p(srcs: XalStrList) -> bool {
    xal_list_all_p((|s| {
        head(xal_parse_lisp(s)).is_none()
    }), srcs)
}

/// Self-test verifying rejection of impure ops, malformed bindings, builtin shadowing, arity errors, and f64 literals.
// !caps: !io
pub fn xal_st_purity_reject() -> Val {
    let bad_srcs = vec![
        "(def bad-map (make-map) (map))",
        "(def map-put (m k v) !io (print k)) (def bad-map () (map 'a 1))",
        "(def bad-key (m k) (get m k))",
        "(def bad-nested-key (v) (let ((k (map 'slot v))) (member k (list k))))",
        "(def bad-shadow (m k other) (if (symbolp k) (let ((k other)) (has m k)) nil))",
        "(def empty () nil) (def bad-ref () (if empty 1 2))",
        "(defvar g 42) (defun f (x) (+ x g))",
        "(defun bad (x) (progn (setq x 1) x))",
        "(defun bad-w (x) (while (> x 0) x))",
        "(defun bad-io (x) (print x))",
        "(defun bad-err (x) (print-err x))",
        "(defun bad-rf (p) (read-file p))",
        "(defun bad-wf (p s) (write-file p s))",
        "(defun bad-bwf (p s n) (bytes-write-file p s n))",
        "(defun bad-rl () (read-line))",
        "(defun bad-mm (p) (mmap-file p))",
        "(defun bad-sys () (sys-time-ns))",
        "(defun bad-exec () (sys-exec '(\"/bin/true\") \"\"))",
        "(defun bad-ux (p) (unix-listen p))",
        "(defun bad-sp (f a) (spawn f a))",
        "(defun bad-pm (f xs) (pmap f xs))",
        "(defun bad-snd (p m) (send p m))",
        "(defun bad-rcv () (recv))",
        "(defun bad-rt () (recv-timeout 10))",
        "(defun bad-mon (p) (monitor p))",
        "(defun bad-nd () (node-listen \"127.0.0.1\" 9000))",
        "(defun bad-jit () (xa-jit-sandbox-stats))",
        "(defun bad-elf (p b) (xa-write-elf-raw p b))",
        "(defun bad-try (f) (xa-try f))",
        "(defun bad-e () (error \"boom\"))",
        "(defun bad-rv () (return-val 1))",
        "(defun bad-cr () (catch-return 1))",
        "(defun bad-f64v () (f64-vec-axpy nil nil nil))",
        "(data A (Dup)) (data B (Dup (x i64)))",
        "(defstruct CycA (b CycB)) (defstruct CycB (a CycA))",
        "(defun bad-let1 () (let ((x 1 2)) x))",
        "(defun bad-let2 () (let (x . 1) 0))",
        "(defun bad-let3 () (let ((x 1 (setq y 2))) x))",
        "(defun bad-let4 () (let* ((1 2)) 0))",
        "(defun bad-fut () (future 1))",
        "(defun bad-frc (x) (force x))",
        "(defun bad-futp (x) (futurep x))",
        "(defun bad-pmv (f v) (pmap-vec f v))",
        "(defun bad-pfold (f c i v) (pfold f c i v))",
        "(def bad-bare-let () let)",
        "(def bad-bare-parlet () par-let)",
        "(def f ((x i64)) i64 (+ x 1))",
        "(def g ((x f64)) f64 x)",
        "(def if (a b c) !io a)",
        "(def bad-ar1 ((x int)) -> int (fx+ x 2 3))",
        "(def bad-ar2 () (/ 100 5 2))",
        "(def bad-ar3 () (< 1 2 3))",
        "(def bad-ar4 (x) (car x x))",
        "(def bad-ar5 () (-))",
        "(def bad-ar6 (x) (fx- x 1 2))",
        "(def bad-ar7 (x) (put x 1))",
        "(def bad-ar8 () (make-map 1))",
        "(def bad-case-vec ((v i64-vec) (k symbol)) -> i64 (case k (quote (i64-vec-ref v 999)) (else 0)))",
        "(def bad-let-veclit ((v i64-vec)) -> i64 (let ((__xa_vec_lit (i64-vec-ref v 999))) __xa_vec_lit))",
        "(def bad-match-vec ((v i64-vec) (k symbol)) -> i64 (match k (quote (i64-vec-ref v 999))))",
        "(def bad-cond-vec ((v i64-vec) (quote bool)) -> i64 (cond (quote (i64-vec-ref v 999)) (t 0)))",
        "(let ((__xa_vec_lit (i64-vec-ref (i64-vec-make 1 0) 999))) __xa_vec_lit)",
        "(def bad-mgo-key (m k d) (map-get-or m k d))",
        "(def bad-go-key (m k d) (get-or m k d))",
        "(def bad-mgo-ar (m) (map-get-or m 'a))",
        "(def bad-vgo-ar (v) (vec-get-or v 0))",
        "(def bad-lho-ar (xs) (list-head-or xs))",
        "(def bad-pgo (p) (pvec-get-or p 0 -1))",
        "(def bad-tpl (s) (try-parse-lisp s))",
        "(def bad-ty-vec ((v (vec i64 str))) v)",
        "(def bad-ty-map ((m (map i64))) m)",
        "(def bad-ty-pvec ((p (pvec i64 str))) p)",
        "(def bad-ty-uvec ((v (!vec i64 str))) v)",
        "(def bad-ty-umap ((m (!map i64))) m)",
        "(def bad-ty-ulist ((xs (!list i64))) xs)",
        "(struct BadS (v (vec i64 str)))",
        "(data BadD (C (m (map i64))))"
    ];
    let all_bad_rej = xal_st_all_rejected_p(bad_srcs);
    let p3 = xal_parse_lisp("(def ok-var (a) (list (+ a 1 2) (- a) (fx- a 1) (* a a a) (append a a a) (+) (list))) (def empty () nil) (def ok () (empty)) (def shadow (empty) empty) (defun ok-quote (op) (or (eq op 'defvar) (eq op 'setq))) (data (Opt a) (OEmpty) (OSome (v a))) (def unwrap-opt ((o (Opt a)) (d a)) -> a (match o ((OEmpty) d) ((OSome x) x))) (def ok-any ((x any) (v (vec any))) -> any x) (def ok-uniq ((v (!vec i64)) (m (!map str i64))) -> (!vec i64) v) (struct CBox (v (vec i64)) (m (map str i64)) (pv (pvec i64)) (pr (pair str i64)) (xs (list i64))) (def ok-ct ((v (!vec i64)) (m (!map str i64)) (pv (pvec i64)) (xs (list i64))) -> (pair str i64) (cons \"k\" (+ (map-get-or m \"a\" 0) (get-or m \"b\" 1) (vec-get-or v 0 2) (list-head-or xs 3))))");
    let r3 = (if al_truthy(head(p3)) { xal_verify_purity_loop(tail(p3)) } else { cons(None, "parse") });
    let t3 = if (al_truthy(head(p3)) && al_truthy(head(r3))) {
        {
            let (ok, lc, _dc, _lc) = xal_translate_program(tail(p3), "ContainerParity");
            if al_truthy(ok) {
                if al_truthy(xal_str_contains_p(lc, "aMapGetOr")) {
                    if al_truthy(xal_str_contains_p(lc, "aMapGetOrList_remove_ne")) {
                        if al_truthy(xal_str_contains_p(lc, "aVecGetOr")) {
                            xal_str_contains_p(lc, "aListHeadOr")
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
    };
    let fl_bad = vec![
        "(def bad-fl () 1.5)",
        "(def bad-fl () -0.0)",
        "(def bad-fl () '(a 1e5))",
        "(def bad-fl () (list 2E-3 +1.25 1.0e+22))"
    ];
    let fl_ok = xal_parse_lisp("(def ok-fl () (list 'a.b 'e5 '1e '1. '.5 '1.2.3 '1/2 '0x1f 12 -7))");
    let fl_rej = xal_st_all_parse_fail_p(fl_bad);
    let pass = if al_truthy(all_bad_rej) {
        if (!head(r3).is_none()) {
            if (!t3.is_none()) {
                (if al_truthy(fl_rej) { (!head(fl_ok).is_none()) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xal_st_report("purity-refuses-defvar-setq", pass, if al_truthy(pass) {
        concat("rejected ", bad_srcs.len().to_string(), " impure or unmodeled cases + float literals (fail closed); accepted quoted symbols")
    } else {
        "FAILED strict purity/validation check"
    })
}

/// Confirms Lean's `#print axioms` output contains no `sorryAx` dependency.
pub fn xal_st_no_sorry_ax_p(out: Val, err: Val) -> Val {
    (
        (!(al_truthy(xal_str_contains_p(out, "sorryAx")))) &&
        (!(al_truthy(xal_str_contains_p(err, "sorryAx"))))
    )
}

/// Confirms Lean kernel compilation produced zero `warning:` diagnostics on stdout or stderr.
pub fn xal_st_no_warn_p(out: Val, err: Val) -> Val {
    (
        (!(al_truthy(xal_str_contains_p(out, "warning:")))) &&
        (!(al_truthy(xal_str_contains_p(err, "warning:"))))
    )
}

/// Returns a precomputed Lean kernel result from the parallel pool map, or runs Lean serially with optional precompiled prelude.
// !caps: !exec
pub fn xal_st_get_lean_res(lean_bin: Val, tmp_dir: Val, res_map: Val, key: Val, path: Val, use_pre: Val) -> Val {
    if ((!res_map.is_none()) && res_map.contains_key(key)) {
        res_map.get(key)
    } else {
        xal_st_run_lean_opts(lean_bin, tmp_dir, path, 4, use_pre)
    }
}

/// Actor worker loop executing queued Lean kernel verification jobs under `xa-try` and replying to the pool coordinator.
// !caps: (!actors !exec !try)
pub fn xal_st_lean_worker(parent: Val, lean_bin: Val, tmp_dir: Val, threads: Val, use_pre: Val) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                let key = head(job);
                let path = head(tail(job));
                let tr = xa_try(
                    (|| {
                        xal_st_run_lean_opts(lean_bin, tmp_dir, path, threads, use_pre)
                    })
                );
                let ex = if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) {
                    al_at(tr, 1)
                } else {
                    vec![-1, "", concat("lean worker exception: ", (al_at(tr, 1)).to_string())]
                };
                send(parent, vec![self_(), key, ex]);
                true
            }
        }
    };
    if al_truthy(cont) {
        xal_st_lean_worker(parent, lean_bin, tmp_dir, threads, use_pre)
    } else {
        None
    }
}

/// Spawns and monitors a fixed pool of Lean kernel worker actors for parallel `--self-test` execution.
// !caps: (!actors !exec !try)
pub fn xal_st_spawn_lean_workers(parent: Val, lean_bin: Val, tmp_dir: Val, threads: Val, use_pre: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let pid = spawn(xal_st_lean_worker, vec![parent, lean_bin, tmp_dir, threads, use_pre]);
        monitor(pid);
        xal_st_spawn_lean_workers(parent, lean_bin, tmp_dir, threads, use_pre, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Deals the initial wave of Lean self-test jobs to worker actors, shutting down excess idle workers.
// !caps: !actors
pub fn xal_st_dispatch_init(pids: Val, jobs: Val, pending: Val, active: Val) -> Val {
    if pids.is_none() {
        (jobs, pending, active)
    } else if jobs.is_none() {
        send(head(pids), None);
        xal_st_dispatch_init(tail(pids), None, pending, active)
    } else {
        let wpid = head(pids);
        let job = head(jobs);
        let jkey = head(job);
        send(wpid, job);
        xal_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)), map_put(active, wpid, jkey))
    }
}

/// Marks remaining queued jobs as failed if all worker actors crash before the queue drains.
pub fn xal_st_fail_queued(rem_jobs: Val, reason: Val, res_map: Val) -> Val {
    if rem_jobs.is_none() {
        res_map
    } else {
        let jkey = head(head(rem_jobs));
        xal_st_fail_queued(tail(rem_jobs), reason, map_put(res_map, jkey, vec![-1, "", concat("lean worker crashed: ", reason.to_string())]))
    }
}

/// Builds the live-worker PID membership set used to filter monitor `down` notices in xal-st-pool-loop.
pub fn xal_st_init_live(pids: Val, m: Val) -> Val {
    if pids.is_none() {
        m
    } else {
        xal_st_init_live(tail(pids), map_put(m, head(pids), true))
    }
}

/// Coordinator loop collecting Lean worker results, dispatching queued jobs, and draining monitored actor `down` notices before exit.
// !caps: !actors
pub fn xal_st_pool_loop(rem_jobs: Val, pending: Val, alive: Val, res_map: Val, active: Val, live: Val) -> Val {
    if ((pending <= 0) && (alive <= 0)) {
        res_map
    } else {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let wpid = nth(1, msg);
            if (!live.contains_key(wpid)) {
                xal_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)
            } else {
                let reason = nth(2, msg);
                let jkey = active.get(wpid);
                let nlive = map_del(live, wpid);
                let nalive = al_wrap((alive - 1));
                if jkey.is_none() {
                    xal_st_pool_loop(rem_jobs, pending, nalive, res_map, active, nlive)
                } else {
                    let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
                    let nrmap = map_put(res_map, jkey, vec![-1, "", concat("lean worker crashed: ", reason.to_string())]);
                    let npend = al_wrap((pending - 1));
                    if ((npend <= 0) && pairp(rem_jobs)) {
                        xal_st_pool_loop(None, 0, nalive, xal_st_fail_queued(rem_jobs, reason, nrmap), nactive, nlive)
                    } else {
                        xal_st_pool_loop(rem_jobs, npend, nalive, nrmap, nactive, nlive)
                    }
                }
            }
        } else if (pairp(msg) && live.contains_key(nth(0, msg))) {
            let wpid = nth(0, msg);
            let jkey = nth(1, msg);
            let ex = nth(2, msg);
            let nactive = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            let nrmap = map_put(res_map, jkey, ex);
            if rem_jobs.is_none() {
                send(wpid, None);
                xal_st_pool_loop(None, al_wrap((pending - 1)), alive, nrmap, nactive, live)
            } else {
                let njob = head(rem_jobs);
                let njkey = head(njob);
                send(wpid, njob);
                xal_st_pool_loop(tail(rem_jobs), pending, alive, nrmap, map_put(nactive, wpid, njkey), live)
            }
        } else {
            xal_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)
        }
    }
}

/// Runs a batch of Lean kernel check files in parallel across up to `max-jobs` monitored worker actors.
// !caps: (!actors !exec !try)
pub fn xal_st_run_lean_pool(lean_bin: Val, tmp_dir: Val, jobs: Val, max_jobs: Val, threads: Val, use_pre: Val) -> Val {
    if jobs.is_none() {
        HashMap::new()
    } else {
        let nw = xal_min2(max_jobs, xal_proper_list_len(jobs));
        let pids = xal_st_spawn_lean_workers(self_(), lean_bin, tmp_dir, threads, use_pre, nw, None);
        let live0 = xal_st_init_live(pids, HashMap::new());
        let (rem, pend, active) = xal_st_dispatch_init(pids, jobs, 0, HashMap::new());
        xal_st_pool_loop(rem, pend, nw, HashMap::new(), active, live0)
    }
}

/// Gathers all `(key path)` Lean execution jobs from prepared self-test suites tagged `'run`.
pub fn xal_st_collect_jobs(preps: Val, acc: Val) -> Val {
    if preps.is_none() {
        reverse(acc)
    } else {
        let p = head(preps);
        if al_eq(al_at(p, 0), sym("run")) {
            xal_st_collect_jobs(tail(preps), xal_rev_append(al_at(p, 1), acc))
        } else {
            xal_st_collect_jobs(tail(preps), acc)
        }
    }
}

/// Prepares the core live-kernel self-test covering maps, pure-Int companions, mutual recursion, and algebraic laws.
// !caps: !fs
pub fn xal_st_prep_live(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(defun env-put (env k v) (if (symbolp k) (map-put env k v) env))\n", "(defun env-get (env k) (if (symbolp k) (map-get env k) nil))\n", "(defun poly-factored (a b c) (* a (+ b c)))\n", "(defun poly-expanded (a b c) (+ (* a b) (* a c)))\n", "(defun list-rev-acc (xs acc)\n", "  (if (null xs) acc (list-rev-acc (cdr xs) (cons (car xs) acc))))\n", "(defun list-rev (xs) (list-rev-acc xs nil))\n", "(defun even-p (n) (if (<= n 0) t (odd-p (- n 1))))\n", "(defun odd-p (n) (if (<= n 0) nil (even-p (- n 1))))\n", "(bidi-law mul-distrib (x y z) (* x (+ y z)) (+ (* x y) (* x z)))\n", "(law sub-add-cancel (x y) (- (+ x y) y) x)\n", "(law car-cons (a b) (car (cons a b)) a)\n", "(law cdr-cons (a b) (cdr (cons a b)) b)\n", "(law append-nil-l (xs) (append nil xs) xs)\n", "(law if-true (a b) (if t a b) a)\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "SelfTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/live.lean");
                let extra_checks = concat("\n-- Live kernel theorem checks on extracted defs\n", "theorem st_poly_eq (a b c : Int) : SelfTest.poly_expanded_int a b c = SelfTest.poly_factored_int a b c := by\n", "  simp [SelfTest.poly_expanded_int, SelfTest.poly_factored_int, Int.mul_add]\n", "theorem st_env_same (env v : SelfTest.AVal) (s : String) : SelfTest.env_get (SelfTest.env_put env (.sym s) v) (.sym s) = v := by\n", "  cases env <;> simp [SelfTest.env_get, SelfTest.env_put]\n", "theorem st_even_4 : SelfTest.even_p 10 (.int 4) = SelfTest.aTrue := by rfl\n", "theorem st_rev_123 : SelfTest.list_rev 10 (SelfTest.aList [.int 1, .int 2, .int 3]) = SelfTest.aList [.int 3, .int 2, .int 1] := by rfl\n", "#print axioms SelfTest.law_mul_distrib\n", "#print axioms SelfTest.law_sub_add_cancel\n", "#print axioms SelfTest.law_car_cons\n", "#print axioms st_poly_eq\n", "#print axioms st_env_same\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![sym("run"), vec![vec!["live", lpath]], vec![lpath, dcnt, lcnt, no_sorry_src]]
            }
        }
    }
}

/// Evaluates the Lean kernel output of the core live self-test and reports zero-sorry verification status.
// !caps: (!io !exec)
pub fn xal_st_finish_live(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("live-lean4-kernel")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("live-lean4-kernel", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let lcnt = al_at(st, 2);
        let no_sorry_src = al_at(st, 3);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "live", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let pass = (if (rc == 0) { (if al_truthy(no_sorry_src) { no_sorry_ax } else { None }) } else { None });
        xal_st_report("live-lean4-kernel", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string(), " bin=", lean_bin)
        } else {
            concat("rc=", rc.to_string(), " err=", err, " out=", out)
        })
    }
}

/// Prepares the typed self-test covering structs, `fdiv`/`fmod`, fixnum wrapping, UTF-8 indexing, and map equality.
// !caps: !fs
pub fn xal_st_prep_typed(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(defstruct tseg (a tfpt) (b tfpt))\n", "(defstruct tfpt (x f64) (y f64))\n", "(defstruct tpoint (x i64) (y i64))\n", "(defstruct tbox (val i64))\n", "(struct tpair (fst i64) (snd i64))\n", "(def nested-keys ()\n", "  (let* ((k (map 'a 1 'b 2)) (other (map 'b 2 'a 1))\n", "         (m (map k 7)) (updated (put m other 8)))\n", "    (list (get m other) (has m other) (len updated) (get updated k)\n", "          (len (del m other)) (length (member other (list k)))\n", "          (cdr (assoc other (list (cons k 7)))))))\n", "(defun tadd ((x i64) (y i64)) -> i64 (+ x y))\n", "(defun tdiv ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (/ a b))\n", "(defun tmod ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (mod a b))\n", "(defun safe-div ((a i64) (b i64)) -> i64 (if (= b 0) 0 (/ a b)))\n", "(defun tfxadd ((x i64) (y i64)) -> i64 (fx+ x y))\n", "(defun tplet (x) (let ((x 1) (y x)) (+ x y)))\n", "(defun tfpt-swap ((p tfpt)) -> tfpt (make-tfpt (tfpt-y p) (tfpt-x p)))\n", "(defun tclamp ((x i64) (lo i64) (hi i64)) -> i64 (if (< x lo) lo (if (> x hi) hi x)))\n", "(defun tin-range ((x i64) (lo i64) (hi i64)) -> bool (and (<= lo x) (<= x hi)))\n", "(defun-local tpt-sum ((p tpoint)) -> i64 (tadd (tpoint-x p) (tpoint-y p)))\n", "(def tpair-sum ((p tpair)) -> i64 (tadd (tpair-fst p) (tpair-snd p)))\n", "(def- short-demo (s xs)\n", "  (bind (a b) (values (len s) (byte s 0))\n", "    (let* ((m0 (map \"k\" a))\n", "           (m1 (put m0 \"b\" b))\n", "           (m2 (del m1 \"b\"))\n", "           (s1 (cat (sub s 0 2) (str (+ a (int 3))))))\n", "      (if (has m2 \"k\")\n", "        (list (get m2 \"k\") (at xs 0) (sym s1) (len (map)) (put xs 0 99))\n", "        nil))))\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "TypedTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/typed.lean");
                let has_doc = xal_str_contains_p(lean_code, "/-- Alien type: (x : Int) -> (y : Int) -> Int -/");
                let has_struct = xal_str_contains_p(lean_code, "structure Tpoint where");
                let has_box = xal_str_contains_p(lean_code, "structure Tbox where");
                let has_pair = xal_str_contains_p(lean_code, "structure Tpair where");
                let extra_checks = concat("\n-- Typed native Lean 4 kernel checks\n", "example : TypedTest.Tpoint := { x := 3, y := 4 }\n", "example : TypedTest.Tbox := { val := 42 }\n", "example : TypedTest.Tpair := { fst := 1, snd := 2 }\n", "theorem st_tadd_comm (x y : Int) : TypedTest.tadd_typed x y = TypedTest.tadd_typed y x := by\n", "  simp [TypedTest.tadd_typed]; omega\n", "theorem st_tclamp_bounds (x lo hi : Int) (h : lo <= hi) :\n", "    lo <= TypedTest.tclamp_typed x lo hi ∧ TypedTest.tclamp_typed x lo hi <= hi := by\n", "  simp [TypedTest.tclamp_typed]; split <;> (try split) <;> omega\n", "theorem st_tin_range (x lo hi : Int) : TypedTest.tin_range_typed x lo hi = true <-> (lo <= x ∧ x <= hi) := by\n", "  simp [TypedTest.tin_range_typed]\n", "theorem st_tpoint_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n", "    TypedTest.tpt_sum (TypedTest.make_tpoint (.int a) (.int b)) = .int (a + b) := by\n", "  have h1 : -9223372036854775808 ≤ a := by omega\n", "  have h2 : a ≤ 9223372036854775807 := by omega\n", "  have h3 : -9223372036854775808 ≤ b := by omega\n", "  have h4 : b ≤ 9223372036854775807 := by omega\n", "  simp [TypedTest.tpt_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n", "theorem st_tpair_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n", "    TypedTest.tpair_sum (TypedTest.make_tpair (.int a) (.int b)) = .int (a + b) := by\n", "  have h1 : -9223372036854775808 ≤ a := by omega\n", "  have h2 : a ≤ 9223372036854775807 := by omega\n", "  have h3 : -9223372036854775808 ≤ b := by omega\n", "  have h4 : b ≤ 9223372036854775807 := by omega\n", "  simp [TypedTest.tpair_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n", "theorem st_short_demo :\n", "    TypedTest.short_demo (.str \"ABC\") (.vec [.int 7]) =\n", "      TypedTest.aList [.int 3, .int 7, .sym \"ab6\", .int 0, .vec [.int 99]] := by\n", "  decide\n", "theorem st_fdiv_neg : TypedTest.tdiv_typed 7 (-2) = -4 ∧ TypedTest.tmod_typed 7 (-2) = -1 := by decide\n", "theorem st_safe_div : TypedTest.safe_div_typed 7 (-2) = -4 ∧ TypedTest.safe_div_typed 7 0 = 0 := by decide\n", "theorem st_div0_err : TypedTest.aDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aMod (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxMod (.int 7) (.int 0) = .err \"div0\" := by decide\n", "theorem st_i64vec_disjoint : TypedTest.aI64VecP (.vec [.str \"a\"]) = .nil ∧ TypedTest.aVecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = .nil ∧ TypedTest.aI64VecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = TypedTest.aTrue := by decide\n", "theorem st_neg_idx_set : TypedTest.aVecSet (.vec [.int 1, .int 2]) (.int (-1)) (.int 9) = .vec [.int 1, .int 9] ∧ TypedTest.aI64VecRef (TypedTest.aI64VecSet (TypedTest.aI64VecMake (.int 3) (.int 1)) (.int (-1)) (.int 7)) (.int (-1)) = .int 7 := by decide\n", "theorem st_i64vec_sum_exact : TypedTest.aI64VecSum (TypedTest.aI64VecFromList (TypedTest.aList [.int 1152921504606846975, .int 1])) = .int 1152921504606846976 := by decide\n", "open TypedTest in\n", "theorem st_f32_int_single_round :\n", "    aValToF32Bits (.int 9007199791611904) = 1509949440 ∧\n", "    aValToF32Bits (.int (-9007199791611905)) = 3657433089 ∧\n", "    aPut (aF32VecMake (.int 1) (.int 0)) (.int 0) (.int 9007199791611905) = .f32vec [1509949441] := by decide\n", "theorem st_utf8_bytes : TypedTest.aLen (.str \"\\u00e9\") = .int 2 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 0) = .int 195 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 1) = .int 169 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int (-1)) = .int 169 ∧ TypedTest.aSubstring (.str \"\\u00e9a\") (.int 0) (.int 2) = .str \"\\u00e9\" := by decide\n", "theorem st_eq_heap_err : TypedTest.aEq (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = .err \"eq-heap\" ∧ TypedTest.aEq (.int 1152921504606846976) (.int 1152921504606846976) = .err \"eq-bigint\" ∧ TypedTest.aEqual (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = TypedTest.aTrue := by simp\n", "theorem st_map_eq_order : TypedTest.aEqual (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"a\") (.int 1)) (.sym \"b\") (.int 2)) (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"b\") (.int 2)) (.sym \"a\") (.int 1)) = TypedTest.aTrue := by simp\n", "open TypedTest in\n", "theorem st_extracted_nested_keys : nested_keys = aList [.int 7, aTrue, .int 1, .int 8, .int 0, .int 1, .int 7] := by simp [nested_keys]\n", "#print axioms st_extracted_nested_keys\n", "theorem st_fx_bigint_err : TypedTest.aFxAdd (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" ∧ TypedTest.aFxLt (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" := by decide\n", "theorem st_fx_wrap : TypedTest.tfxadd_typed 1152921504606846975 1 = -1152921504606846976 := by decide\n", "theorem st_plet_par : TypedTest.tplet_int 10 = 11 := by rfl\n", "theorem st_at_str_byte : TypedTest.aAt (.str \"ABC\") (.int 0) = .int 65 ∧ TypedTest.aAt (.str \"ABC\") (.int (-1)) = .int 67 := by decide\n", "theorem st_map_overwrite_len : TypedTest.aMapLen (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.str \"k\") (.int 1)) (.str \"k\") (.int 2)) = .int 1 := by rfl\n", "#print axioms st_tadd_comm\n", "#print axioms st_tclamp_bounds\n", "#print axioms st_tpoint_sum\n", "#print axioms st_tpair_sum\n", "#print axioms st_short_demo\n", "#print axioms st_fdiv_neg\n", "#print axioms st_safe_div\n", "#print axioms st_div0_err\n", "#print axioms st_i64vec_disjoint\n", "#print axioms st_neg_idx_set\n", "#print axioms st_i64vec_sum_exact\n", "#print axioms st_f32_int_single_round\n", "#print axioms st_utf8_bytes\n", "#print axioms st_eq_heap_err\n", "#print axioms st_map_eq_order\n", "#print axioms st_fx_bigint_err\n", "#print axioms st_fx_wrap\n", "#print axioms st_plet_par\n", "#print axioms st_at_str_byte\n", "#print axioms st_map_overwrite_len\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["typed", lpath]],
                    vec![lpath, dcnt, lcnt, has_doc, has_struct, has_box, has_pair, no_sorry_src]
                ]
            }
        }
    }
}

/// Verifies Lean kernel acceptance, emitted doc/structure signatures, and zero-sorry status for the typed suite.
// !caps: (!io !exec)
pub fn xal_st_finish_typed(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("typed-lean4-kernel")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("typed-lean4-kernel", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let lcnt = al_at(st, 2);
        let has_doc = al_at(st, 3);
        let has_struct = al_at(st, 4);
        let has_box = al_at(st, 5);
        let has_pair = al_at(st, 6);
        let no_sorry_src = al_at(st, 7);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "typed", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(has_doc) {
                if al_truthy(has_struct) {
                    if al_truthy(has_box) {
                        if al_truthy(has_pair) {
                            (if al_truthy(no_sorry_src) { no_sorry_ax } else { None })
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
        xal_st_report("typed-lean4-kernel", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 typed_defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " has_doc=", (if al_truthy(has_doc) { "t" } else { "nil" }), " has_struct=", (if al_truthy(has_struct) { "t" } else { "nil" }), " has_box=", (if al_truthy(has_box) { "t" } else { "nil" }), " has_pair=", (if al_truthy(has_pair) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Prepares the contract auto-proof self-test covering 11 `requires`/`ensures` theorems over ints, lists, and `i64-vec`.
// !caps: !fs
pub fn xal_st_prep_contracts(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def abs-val ((x i64)) -> i64\n", "  (ensures (>= result 0))\n", "  (if (< x 0) (- 0 x) x))\n", "(def max2 ((a i64) (b i64)) -> i64\n", "  (ensures (and (>= result a) (>= result b)))\n", "  (if (>= a b) a b))\n", "(def half-nonneg ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 0))\n", "  (/ n 2))\n", "(def plet-contract ((x i64)) -> i64\n", "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n", "  (let ((x 1) (y x)) (+ x y)))\n", "(def sum-pos ((v i64-vec)) -> i64\n", "  (ensures (>= (i64-vec-len v) 0))\n", "  (i64-vec-sum v))\n", "(def make-len ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 33554432)))\n", "  (ensures (= result n))\n", "  (i64-vec-len (i64-vec-make n 7)))\n", "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n", "  (requires (and (>= i 0) (< i (i64-vec-len v))))\n", "  (ensures (= result (i64-vec-len v)))\n", "  (i64-vec-len (i64-vec-set v i x)))\n", "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n", "  (requires (> (i64-vec-len v) 0))\n", "  (ensures (= result x))\n", "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n", "(def list-nonneg ((xs (list i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (length xs))\n", "(def list-empty-len ((xs (list i64))) -> i64\n", "  (requires (null xs))\n", "  (ensures (= result 0))\n", "  (len xs))\n", "(def vec-smoke ((xs i64-vec) (_fv f64-vec)) -> i64\n", "  (+ (i64-vec-len xs) (i64-vec-sum xs)))\n", "(def vec-ops-smoke ()\n", "  (let* ((v0 (i64-vec-make 3 9223372036854775807))\n", "         (v1 (i64-vec-set v0 1 -9223372036854775808))\n", "         (v2 (i64-vec-from-list '(1 -9223372036854775808 9223372036854775807))))\n", "    (list (i64-vecp v1) (i64-vec-ref v1 1) (i64-vec-sum v2))))\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "ContractsTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/contracts.lean");
                let has_clamp = xal_str_contains_p(lean_code, "theorem clamp_spec");
                let has_abs = xal_str_contains_p(lean_code, "theorem abs_val_spec");
                let has_max2 = xal_str_contains_p(lean_code, "theorem max2_spec");
                let has_half = xal_str_contains_p(lean_code, "theorem half_nonneg_spec");
                let has_plet = xal_str_contains_p(lean_code, "theorem plet_contract_spec");
                let has_sumpos = xal_str_contains_p(lean_code, "theorem sum_pos_spec");
                let has_makelen = xal_str_contains_p(lean_code, "theorem make_len_spec");
                let has_setlen = xal_str_contains_p(lean_code, "theorem set_len_spec");
                let has_refset = xal_str_contains_p(lean_code, "theorem ref_set_same_spec");
                let has_listnn = xal_str_contains_p(lean_code, "theorem list_nonneg_spec");
                let has_listemp = xal_str_contains_p(lean_code, "theorem list_empty_len_spec");
                let has_axioms = xal_str_contains_p(lean_code, "#print axioms clamp_spec");
                let extra_checks = concat("\n-- Contract auto-proof axiom verification\n", "#print axioms ContractsTest.clamp_spec\n", "#print axioms ContractsTest.abs_val_spec\n", "#print axioms ContractsTest.max2_spec\n", "#print axioms ContractsTest.half_nonneg_spec\n", "#print axioms ContractsTest.plet_contract_spec\n", "#print axioms ContractsTest.sum_pos_spec\n", "#print axioms ContractsTest.make_len_spec\n", "#print axioms ContractsTest.set_len_spec\n", "#print axioms ContractsTest.ref_set_same_spec\n", "#print axioms ContractsTest.list_nonneg_spec\n", "#print axioms ContractsTest.list_empty_len_spec\n", "theorem st_vec_smoke : ContractsTest.vec_smoke (ContractsTest.aI64VecFromList (ContractsTest.aList [.int 1, .int 2, .int 3])) .nil = .int 9 := by rfl\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["contracts", lpath]],
                    vec![
                        lpath,
                        dcnt,
                        lcnt,
                        has_clamp,
                        has_abs,
                        has_max2,
                        has_half,
                        has_plet,
                        has_sumpos,
                        has_makelen,
                        has_setlen,
                        has_refset,
                        has_listnn,
                        has_listemp,
                        has_axioms,
                        no_sorry_src
                    ]
                ]
            }
        }
    }
}

/// Verifies all 11 auto-proved `_spec` theorems pass Lean with zero `sorryAx` and zero warnings.
// !caps: (!io !exec)
pub fn xal_st_finish_contracts(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("contracts-lean4-auto-proof")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("contracts-lean4-auto-proof", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let lcnt = al_at(st, 2);
        let has_clamp = al_at(st, 3);
        let has_abs = al_at(st, 4);
        let has_max2 = al_at(st, 5);
        let has_half = al_at(st, 6);
        let has_plet = al_at(st, 7);
        let has_sumpos = al_at(st, 8);
        let has_makelen = al_at(st, 9);
        let has_setlen = al_at(st, 10);
        let has_refset = al_at(st, 11);
        let has_listnn = al_at(st, 12);
        let has_listemp = al_at(st, 13);
        let has_axioms = al_at(st, 14);
        let no_sorry_src = al_at(st, 15);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "contracts", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(has_clamp) {
                if al_truthy(has_abs) {
                    if al_truthy(has_max2) {
                        if al_truthy(has_half) {
                            if al_truthy(has_plet) {
                                if al_truthy(has_sumpos) {
                                    if al_truthy(has_makelen) {
                                        if al_truthy(has_setlen) {
                                            if al_truthy(has_refset) {
                                                if al_truthy(has_listnn) {
                                                    if al_truthy(has_listemp) {
                                                        if al_truthy(has_axioms) {
                                                            if al_truthy(no_sorry_src) {
                                                                (if al_truthy(no_sorry_ax) { no_warn } else { None })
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
        xal_st_report("contracts-lean4-auto-proof", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 theorems=11 defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " clamp=", (if al_truthy(has_clamp) { "t" } else { "nil" }), " abs=", (if al_truthy(has_abs) { "t" } else { "nil" }), " max2=", (if al_truthy(has_max2) { "t" } else { "nil" }), " half=", (if al_truthy(has_half) { "t" } else { "nil" }), " plet=", (if al_truthy(has_plet) { "t" } else { "nil" }), " sumpos=", (if al_truthy(has_sumpos) { "t" } else { "nil" }), " makelen=", (if al_truthy(has_makelen) { "t" } else { "nil" }), " setlen=", (if al_truthy(has_setlen) { "t" } else { "nil" }), " refset=", (if al_truthy(has_refset) { "t" } else { "nil" }), " listnn=", (if al_truthy(has_listnn) { "t" } else { "nil" }), " listemp=", (if al_truthy(has_listemp) { "t" } else { "nil" }), " axioms=", (if al_truthy(has_axioms) { "t" } else { "nil" }), " no_sorry=", (if al_truthy(no_sorry_src) { "t" } else { "nil" }), " no_warn=", (if al_truthy(no_warn) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Prepares the inductive ADT self-test verifying `Expr` emission, structural recursion, `t`/`else` wildcards, and `_spec`.
// !caps: !fs
pub fn xal_st_prep_adt(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit n) n)\n", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n", "(def size-expr ((e Expr)) -> i64\n", "  (ensures (>= result 1))\n", "  (match e\n", "    ((Lit _) 1)\n", "    ((Add a b) (+ 1 (+ (size-expr a) (size-expr b))))))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit _) 1)\n", "    (t 0)))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e\n", "    ((Add _ _) 1)\n", "    (else 0)))\n", "(def sample-expr () -> Expr\n", "  (Add (Lit 2) (Lit 3)))\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "AdtTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/adt.lean");
                let has_ind = xal_str_contains_p(lean_code, "inductive Expr");
                let has_eval = xal_str_contains_p(lean_code, "def eval_expr_typed");
                let has_spec = xal_str_contains_p(lean_code, "theorem size_expr_spec");
                let extra_checks = concat("\n-- Live ADT inductive + structural induction kernel checks\n", "theorem st_eval_expr_typed : AdtTest.eval_expr_typed AdtTest.sample_expr_typed = 5 := by rfl\n", "theorem st_eval_expr_aval : AdtTest.eval_expr 10 AdtTest.sample_expr = .int 5 := by rfl\n", "theorem st_size_expr_typed : AdtTest.size_expr_typed (.add (.lit 1) (.add (.lit 2) (.lit 3))) = 5 := by rfl\n", "theorem st_wild_t : AdtTest.is_lit_typed AdtTest.sample_expr_typed = 0 ∧ AdtTest.is_lit AdtTest.sample_expr = .int 0 := by decide\n", "theorem st_wild_else : AdtTest.is_add_typed (.lit 9) = 0 ∧ AdtTest.is_add (.vec [.err \"__data_4:expr:lit\", .int 9]) = .int 0 := by decide\n", "#print axioms AdtTest.size_expr_spec\n", "#print axioms st_eval_expr_typed\n", "#print axioms st_eval_expr_aval\n", "#print axioms st_wild_t\n", "#print axioms st_wild_else\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["adt", lpath]],
                    vec![lpath, dcnt, lcnt, has_ind, has_eval, has_spec, no_sorry_src]
                ]
            }
        }
    }
}

/// Verifies Lean kernel acceptance and zero-sorry proofs for the inductive ADT self-test.
// !caps: (!io !exec)
pub fn xal_st_finish_adt(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("adt-inductive-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("adt-inductive-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let lcnt = al_at(st, 2);
        let has_ind = al_at(st, 3);
        let has_eval = al_at(st, 4);
        let has_spec = al_at(st, 5);
        let no_sorry_src = al_at(st, 6);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "adt", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(has_ind) {
                if al_truthy(has_eval) {
                    if al_truthy(has_spec) {
                        (if al_truthy(no_sorry_src) { no_sorry_ax } else { None })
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
        xal_st_report("adt-inductive-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 inductive=Expr defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " ind=", (if al_truthy(has_ind) { "t" } else { "nil" }), " eval=", (if al_truthy(has_eval) { "t" } else { "nil" }), " spec=", (if al_truthy(has_spec) { "t" } else { "nil" }), " no_sorry=", (if al_truthy(no_sorry_src) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Prepares the `decreases` self-test with valid `termination_by`/`fun_induction` proofs plus a non-terminating negative.
// !caps: !fs
pub fn xal_st_prep_decreases(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(def sum-to ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def double-down ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (= result (* 2 n)))\n", "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n", "(def fact ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 1))\n", "  (if (<= n 0) 1 (* n (fact (- n 1)))))\n");
        let buggy_src = concat("(def buggy-rec ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))\n");
        let pres = xal_parse_lisp(src);
        let bpres = xal_parse_lisp(buggy_src);
        if (head(pres).is_none() || head(bpres).is_none()) {
            vec![sym("done"), None, (if head(pres).is_none() { tail(pres) } else { tail(bpres) })]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "DecTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let (bok, blean_code, _bdc, _blc) = xal_translate_program_opts(tail(bpres), "BuggyTest", use_pre);
                if bok.is_none() {
                    vec![sym("done"), None, blean_code]
                } else {
                    let lpath = concat(tmp_dir, "/decreases.lean");
                    let bpath = concat(tmp_dir, "/decreases_invalid.lean");
                    let has_term = xal_str_contains_p(lean_code, "termination_by");
                    let has_sum = xal_str_contains_p(lean_code, "theorem sum_to_spec");
                    let has_dbl = xal_str_contains_p(lean_code, "theorem double_down_spec");
                    let has_fact = xal_str_contains_p(lean_code, "theorem fact_spec");
                    let extra_checks = concat("\n-- Live recursive termination_by + fun_induction kernel checks\n", "theorem st_sum_to_5 : DecTest.sum_to_typed 5 = 15 := by simp [DecTest.sum_to_typed]\n", "theorem st_double_down_4 : DecTest.double_down_typed 4 = 8 := by simp [DecTest.double_down_typed]\n", "theorem st_fact_5 : DecTest.fact_typed 5 = 120 := by simp [DecTest.fact_typed]\n", "#print axioms DecTest.sum_to_spec\n", "#print axioms DecTest.double_down_spec\n", "#print axioms DecTest.fact_spec\n");
                    let full_lean = concat(lean_code, extra_checks);
                    let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                    write_file(lpath, full_lean);
                    write_file(bpath, blean_code);
                    vec![
                        sym("run"),
                        vec![vec!["decreases", lpath], vec!["decreases_invalid", bpath]],
                        vec![lpath, bpath, dcnt, lcnt, has_term, has_sum, has_dbl, has_fact, no_sorry_src]
                    ]
                }
            }
        }
    }
}

/// Verifies that valid `decreases` proofs pass Lean and that the non-terminating negative is rejected by the kernel.
// !caps: (!io !exec)
pub fn xal_st_finish_decreases(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("recursive-decreases-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("recursive-decreases-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let bpath = al_at(st, 1);
        let dcnt = al_at(st, 2);
        let lcnt = al_at(st, 3);
        let has_term = al_at(st, 4);
        let has_sum = al_at(st, 5);
        let has_dbl = al_at(st, 6);
        let has_fact = al_at(st, 7);
        let no_sorry_src = al_at(st, 8);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "decreases", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let bex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "decreases_invalid", bpath, use_pre);
        let brc = nth(0, bex);
        let buggy_rejected = (!(brc == 0));
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(has_term) {
                if al_truthy(has_sum) {
                    if al_truthy(has_dbl) {
                        if al_truthy(has_fact) {
                            if al_truthy(no_sorry_src) {
                                (if al_truthy(no_sorry_ax) { buggy_rejected } else { None })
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
        xal_st_report("recursive-decreases-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 theorems=3 buggy_rejected=t defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " brc=", brc.to_string(), " term=", (if al_truthy(has_term) { "t" } else { "nil" }), " sum=", (if al_truthy(has_sum) { "t" } else { "nil" }), " dbl=", (if al_truthy(has_dbl) { "t" } else { "nil" }), " fact=", (if al_truthy(has_fact) { "t" } else { "nil" }), " no_sorry=", (if al_truthy(no_sorry_src) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Prepares the hardening self-test rejecting unsafe contracts/vectors/shadowing/collisions and proving hygiene positives.
// !caps: !fs
pub fn xal_st_prep_hardening(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let reject_srcs = vec![
            "(defun bad-ens (x) (ensures (= result x)) x)",
            "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
            "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
            "(def bad-req-untyped (x) (requires (> x 0)) x)",
            "(def bad-bool-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
            "(def bad-bool-eqt ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
            "(def bad-bool-eqt2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-g ((x bool)) -> i64 (bad-bool-eqt2 x))",
            "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
            "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
            "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
            "(def bad-bool-and ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
            "(def bad-bool-or ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
            "(struct bcfg (flag bool)) (def bad-bool-structeq ((a bcfg) (b bcfg)) -> bool (ensures (not result)) (equal a b))",
            "(def need-pos ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (>= result 1)) (+ x 1)) (def bad-untyped-caller () (need-pos -5))",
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
            "(defstruct My-Pt (x i64)) (defstruct My_Pt (y i64))",
            "(data Option (NoneV) (SomeV (x i64))) (data Option-Val (Ov))",
            "(data Foo (Var-A)) (data Bar (Var_A))",
            "(defun my-fn (x) x) (defun my_fn (y) y)",
            "(defun dup-p (a-b a_b) (+ a-b a_b))",
            "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
            "(defun match-san-dup (e) (match e ((cons a-b a_b) a-b) (_ 0)))",
            "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
            "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
            "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
            "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
            "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
            "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
            "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
            "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
            "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
            "(def bad-iv-list () (i64-vec-from-list '(-9223372036854775809)))",
            "(def bad-iv-quoted () (i64-vec-from-list '((+ 1 2))))",
            "(def bad-i32-quoted () -> i64 (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '((+ 1 2)))))",
            "(def bad-u8-quoted () -> i64 (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '((+ 1 2)))))",
            "(def bad-f32-quoted () -> i64 (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '((+ 1 2)))))",
            "(def bad-i32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '(x))))",
            "(def bad-u8-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '(x))))",
            "(def bad-f32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '(x))))",
            "(def proc-wait ((x i64)) -> i64 x) (def use-pw () -> i64 (proc-wait 1))",
            "(def use-pr ((h i64)) (proc-read-line h))",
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
            "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
            "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
            "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
            "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
            "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
            "(def bad-parlet1b ((v i32-vec) (w i32-vec)) -> i64 (let ((v w) (m (i32-vec-len v))) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
            "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
            "(def bad-parlet2b ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
            "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
            "(def bad-parlet1-par ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (par-let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
            "(def bad-parlet-typed ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x str) n)) 0))",
            "(def bad-parlet-unknown ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x BogusTy) n)) 0))",
            "(def bad-parlet-dup ((n i64)) -> i64 (par-let ((x 1) (x 2)) x))",
            "(def bad-let-dup ((n i64)) -> i64 (let ((x 1) (x 2)) x))",
            "(def bad-parlet-bogus-untyped () (par-let (((x BogusTy) 123)) (+ x 1)))",
            "(def bad-parlet-bang-i64 ((n i64)) -> i64 (par-let (((x !i64) n)) x))",
            "(def bad-parlet-bang-i64-c ((n i64)) -> i64 (ensures (= result 1)) (par-let (((y !i64) 1)) y))",
            "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
            "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-t2 ((x Opt4)) -> i64 (match x ((or None4 t) 1) ((Some4 v) v)))",
            "(data Opt5 (None5) (Some5 (v i64))) (def bad-or-else ((x Opt5)) -> i64 (match x ((or None5 else) 1)))",
            "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
            "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
            "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((x 1)) (match v ((Wr8c (or (A8 x) (B8 y))) x) (_ 1))))",
            "(def bad-or-empty (p) (match p ((cons (or) y) y) (_ 0)))"
        ];
        let all_rej = xal_st_all_rejected_p(reject_srcs);
        let rej_cnt = xal_proper_list_len(reject_srcs);
        let good_src = concat("(data Option (NoneV) (SomeV (x i64)))\n", "(def unwrap-or ((o Option) (d i64)) -> i64\n", "  (match o (NoneV d) ((SomeV v) v)))\n", "(def nonrec-inc ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 1))\n", "  (+ n 1))\n", "(def call-nonrec ((x i64)) -> i64\n", "  (if (>= x 0) (nonrec-inc x) 0))\n", "(def mb ((x i64)) -> i64\n", "  (ensures (>= result 0))\n", "  (match (< x 1) (nil 0) (t 1)))\n", "(def mb-aval (b)\n", "  (match b (t 1) (_ 0)))\n", "(def match-or ((x i64)) -> i64\n", "  (ensures (or (= result 10) (= result 0)))\n", "  (match x ((or 1 2) 10) (_ 0)))\n", "(def match-or-nested (p)\n", "  (match p ((cons (or 1 2) y) y) (_ 0)))\n", "(def hy-temp ((__xal_m i64)) -> i64\n", "  (match __xal_m (1 (+ __xal_m 10)) (_ __xal_m)))\n", "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n", "(def cond-else ((else bool)) -> i64\n", "  (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n", "(data WrapE (WrapElse (item i64)))\n", "(def else-pat ((w WrapE)) -> i64\n", "  (let ((else 1)) (match w ((WrapElse else) else))))\n", "(def else-pat-id ((n i64)) -> i64\n", "  (ensures (= result n)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n", "(def else-top ((n i64)) -> i64\n", "  (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n", "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n", "(data Wr10 (Wr10c (w W10)))\n", "(def or-nested-bind ((v Wr10)) -> i64\n", "  (let ((x 1)) (match v ((Wr10c (or (A10 x) (B10 x))) x) (_ 0))))\n", "(def or-direct-bind ((w W10)) -> i64\n", "  (let ((x 1)) (match w ((or (A10 x) (B10 x)) x) (C10 0))))\n", "(def guarded-or-disjoint ((e W10)) -> i64\n", "  (match e ((or (A10 x) (B10 x)) :when (> x 0) x) (_ 0)))\n", "(def hy-local ((x-y i64)) -> i64\n", "  (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n", "(def hy-contract ((a-b i64)) -> i64\n", "  (ensures (let ((a_b 16)) (= result a-b))) a-b)\n", "(def f-kw ((noncomputable i64) (exists i64) (forall i64)) -> i64\n", "  (ensures (= result (+ noncomputable (+ exists forall))))\n", "  (+ noncomputable (+ exists forall)))\n", "(def res-inc ((result i64)) -> i64\n", "  (requires (>= result 0))\n", "  (ensures (>= result 1))\n", "  (+ result 1))\n", "(def proc-item ((x i64)) -> i64\n", "  (requires (>= x 0))\n", "  (ensures (>= result 1))\n", "  (+ x 1))\n", "(def call-proc-item ((x i64)) -> i64\n", "  (if (>= x 0) (proc-item x) 1))\n", "(def ok-i32-quoted () -> i64\n", "  (ensures (= result 3)) (i32-vec-len (i32-vec-from-list '(1 2 3))))\n", "(def ok-u8-quoted () -> i64\n", "  (ensures (= result 2)) (u8-vec-len (u8-vec-from-list '(7 255))))\n");
        let pres = xal_parse_lisp(good_src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "HardTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/hardening.lean");
                let has_opt = xal_str_contains_p(lean_code, "inductive OptionVal");
                let has_bool_true = xal_str_contains_p(lean_code, "| true => 1");
                let has_res_binder = xal_str_contains_p(lean_code, "let __xal_result := res_inc_typed __xal_var_result");
                let extra_checks = concat("\n-- Hardening F1/F2/F5/F6/F7 + W4 checks\n", "theorem st_neg_vec_ref : HardTest.aVecRef (.vec [.int 10, .int 20]) (.int (-1)) = .int 20 ∧ HardTest.aVecRef (.vec [.int 10]) (.int (-2)) = .nil := by decide\n", "theorem st_mb_true : HardTest.mb_typed 0 = 1 ∧ HardTest.mb_typed 5 = 0 := by decide\n", "theorem st_mb_aval_strict : HardTest.mb_aval (.int 5) = .int 0 ∧ HardTest.mb_aval HardTest.aTrue = .int 1 := by decide\n", "theorem st_match_or : HardTest.match_or_typed 1 = 10 ∧ HardTest.match_or_typed 2 = 10 ∧ HardTest.match_or_typed 3 = 0 ∧ HardTest.match_or (.int 2) = .int 10 ∧ HardTest.match_or (.int 3) = .int 0 := by decide\n", "theorem st_match_or_nested : HardTest.match_or_nested (.pair (.int 2) (.int 42)) = .int 42 ∧ HardTest.match_or_nested (.pair (.int 9) (.int 42)) = .int 0 := by decide\n", "theorem st_hy_temp : HardTest.hy_temp_typed 1 = 11 ∧ HardTest.hy_temp (.int 1) = .int 11 := by decide\n", "theorem st_hy_local : HardTest.hy_local_typed 7 = 7 ∧ HardTest.hy_local (.int 7) = .int 7 ∧ HardTest.hy_local_int 7 = 7 := by decide\n", "#print axioms HardTest.hy_contract_spec\n", "#print axioms HardTest.string_identity_spec\n", "theorem st_cond_else : HardTest.cond_else_typed false = 0 ∧ HardTest.cond_else .nil = .int 0 := by decide\n", "theorem st_else_pat : HardTest.else_pat_typed (.wrapelse 99) = 99 ∧ HardTest.else_pat (.vec [.err \"__data_5:wrape:wrapelse\", .int 99]) = .int 99 := by decide\n", "#print axioms HardTest.else_pat_id_spec\n", "#print axioms HardTest.else_top_spec\n", "theorem st_or_nested_bind : HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:a10\", .int 5]]) = .int 5 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:b10\", .int 6]]) = .int 6 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:c10\"]]) = .int 0 := by decide\n", "theorem st_or_direct_bind : HardTest.or_direct_bind_typed (.a10 5) = 5 ∧ HardTest.or_direct_bind_typed (.b10 6) = 6 ∧ HardTest.or_direct_bind_typed .c10 = 0 := by decide\n", "theorem st_guarded_or_disjoint : HardTest.guarded_or_disjoint_typed (.a10 5) = 5 ∧ HardTest.guarded_or_disjoint_typed (.b10 (-2)) = 0 ∧ HardTest.guarded_or_disjoint_typed (.b10 3) = 3 := by decide\n", "#print axioms HardTest.cond_else_spec\n", "#print axioms HardTest.nonrec_inc_spec\n", "#print axioms HardTest.mb_spec\n", "#print axioms HardTest.match_or_spec\n", "#print axioms HardTest.f_kw_spec\n", "#print axioms HardTest.res_inc_spec\n", "#print axioms HardTest.proc_item_spec\n", "#print axioms HardTest.ok_i32_quoted_spec\n", "#print axioms HardTest.ok_u8_quoted_spec\n", "theorem st_proc_item : HardTest.call_proc_item_typed 4 = 5 ∧ HardTest.call_proc_item_typed (-3) = 1 := by decide\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["hardening", lpath]],
                    vec![lpath, dcnt, all_rej, rej_cnt, has_opt, has_bool_true, has_res_binder, no_sorry_src]
                ]
            }
        }
    }
}

/// Evaluates negative rejections and live Lean kernel proofs for the F1–F7/W4 hardening suite.
// !caps: (!io !exec)
pub fn xal_st_finish_hardening(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("hardening-f1-f7-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("hardening-f1-f7-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let all_rej = al_at(st, 2);
        let rej_cnt = al_at(st, 3);
        let has_opt = al_at(st, 4);
        let has_bool_true = al_at(st, 5);
        let has_res_binder = al_at(st, 6);
        let no_sorry_src = al_at(st, 7);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "hardening", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let pass = if al_truthy(all_rej) {
            if (rc == 0) {
                if al_truthy(has_opt) {
                    if al_truthy(has_bool_true) {
                        if al_truthy(has_res_binder) {
                            (if al_truthy(no_sorry_src) { no_sorry_ax } else { None })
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
        xal_st_report("hardening-f1-f7-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 rejected=", rej_cnt.to_string(), " defuns=", dcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " rej=", (if al_truthy(all_rej) { "t" } else { "nil" }), " opt=", (if al_truthy(has_opt) { "t" } else { "nil" }), " btrue=", (if al_truthy(has_bool_true) { "t" } else { "nil" }), " resb=", (if al_truthy(has_res_binder) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Prepares the Sprint 2–4 parity self-test covering modules, capabilities, generics, `:when` guards, and packed vectors.
// !caps: !fs
pub fn xal_st_prep_sprint234(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let reject_srcs = vec![
            "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
            "(def bad-dyn-caller ((x i64)) -> i64 (dyn-eff x)) (def dyn-eff ((x i64)) -> i64 !dyn (print x) x)",
            "(def bad-pure ((x i64)) -> i64 !pure x)",
            "(def bad-cap ((x i64)) -> i64 !bogus x)",
            "(def bad-mix ((x i64)) -> i64 (!pure !io) x)",
            "(def bad-when ((x i64)) -> i64 (match x (_ :when (> x 0)) (_ 0)))",
            "(def bad-dup-when ((p)) (match p ((cons x x) :when (> x 0) x) (_ 0)))",
            "(module ../evil (defun f (x) x))",
            "(module a (export ghost) (defun x () 1))",
            "(module a (import a) (defun x () 1))",
            "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
            "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
            "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
            "(module a (export f) (defun f () 1)) (def g () (a/f))",
            "(def bad-i32-oob ((v !i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 99))",
            "(def bad-u8-oob ((v !u8-vec)) -> i64 (u8-vec-ref v 0))",
            "(def bad-i32-add ((a !i32-vec) (b !i32-vec)) -> !i32-vec (i32-vec-add a b))",
            "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
            "(def bad-u8-find ((v !u8-vec)) -> i64 (u8-vec-find v 65 -1))",
            "(def eff (x) !io (print x)) (def leak-fn () eff)",
            "(def leak-bi () sys-exec)",
            "(def eff (x) !io (print x)) (def leak-let () (let ((eff 1)) eff) eff)",
            "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
            "(def eff (x) !io (print x)) (def leak-par2 () (par-let ((eff 1) (y eff)) y))",
            "(def bad-fut () (future 1))",
            "(def bad-frc (h) (force h))",
            "(def bad-futp (x) (futurep x))",
            "(def bad-pmv (f v) (pmap-vec f v))",
            "(def bad-pfold (f c i xs) (pfold f c i xs))",
            "(def leak-frc () force)",
            "(def leak-pmv () pmap-vec)"
        ];
        let all_rej = xal_st_all_rejected_p(reject_srcs);
        let rej_cnt = xal_proper_list_len(reject_srcs);
        let pure_err_ok = {
            let p1 = xal_parse_lisp("(def bad-pure ((x i64)) -> i64 !pure x)");
            let p2 = xal_parse_lisp("(def bad-mix ((x i64)) -> i64 (!pure !io) x)");
            if al_truthy(head(p1)) {
                if al_truthy(head(p2)) {
                    {
                        let (ok1, msg1, _dc1, _lc1) = xal_translate_program(tail(p1), "RejPure");
                        let (ok2, msg2, _dc2, _lc2) = xal_translate_program(tail(p2), "RejMix");
                        if ok1.is_none() {
                            if ok2.is_none() {
                                if al_truthy(xal_str_contains_p(msg1, "!pure is removed")) {
                                    xal_str_contains_p(msg2, "!pure is removed")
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
        };
        let val_leak_ok = {
            let p1 = xal_parse_lisp("(def eff (x) !io (print x)) (def leak-fn () eff)");
            let p2 = xal_parse_lisp("(def leak-bi () sys-exec)");
            let p3 = xal_parse_lisp(concat("(def eff (x) !io (print x))", " (def ok-q () 'eff)", " (def ok-vl () (__xa_vec_lit eff sys-exec))", " (def ok-c (k) (case k (eff 1) (sys-exec 2) (else 0)))", " (def ok-p (sys-exec) sys-exec)", " (def ok-l () (let ((eff 1)) eff))", " (def ok-ls () (let* ((eff 1) (y eff)) y))", " (def ok-b () (bind (eff) (values 1) eff))", " (def ok-m (v) (match v ((cons eff _) eff) (_ 0)))"));
            if al_truthy(head(p1)) {
                if al_truthy(head(p2)) {
                    if al_truthy(head(p3)) {
                        {
                            let r1 = xal_verify_purity_loop(tail(p1));
                            let r2 = xal_verify_purity_loop(tail(p2));
                            let r3 = xal_verify_purity_loop(tail(p3));
                            if head(r1).is_none() {
                                if head(r2).is_none() {
                                    if (!head(r3).is_none()) {
                                        if al_truthy(xal_str_contains_p(tail(r1), "effectful op/function cannot be used as value")) {
                                            xal_str_contains_p(tail(r2), "effectful op/function cannot be used as value")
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
            } else {
                None
            }
        };
        let good_src = concat("(module math\n", "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n", "  (struct (Box a) (val a))\n", "  (def add-pos ((a i64 (> a 0)) (b i64 (> b 0))) -> (i64 (> result 0))\n", "    (+ a b))\n", "  (def box-id ((b (Box i64))) -> (Box i64)\n", "    (make-Box (Box-val b)))\n", "  (law add-zero (x) (+ x 0) x)\n", "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n", "(module app\n", "  (import math :as m :only (add-pos))\n", "  (export bumped)\n", "  (def bumped ((x i64 (> x 0))) -> (i64 (>= result 2))\n", "    (m/add-pos x 1)))\n", "(import math)\n", "(import app :only (bumped))\n", "(def io-logger ((msg str)) -> i64 (!io !fs-ro)\n", "  (print msg)\n", "  0)\n", "(def dyn-wrapper ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n", "  (funcall f x))\n", "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "  (match o\n", "    (None d)\n", "    ((Some n) :when (> n 0) n)\n", "    ((Some _) 0)))\n", "(def nested-res ((flag bool) (x i64)) -> (Option (Box i64))\n", "  (if flag (Some (make-Box x)) (None)))\n", "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n", "  (match x\n", "    (v :when (> v 10) (* v 2))\n", "    (v :when (> v 0) v)\n", "    (_ 0)))\n", "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n", "  (match x\n", "    ((or 1 2) :when (> x 0) (+ x 10))\n", "    (_ 1)))\n", "(def arena-uniq-demo ((xs !i64-vec) (ys !i32-vec) (zs !u8-vec)) -> (i64 (>= result 0))\n", "  (requires (= (i64-vec-len xs) 2) (> (i64-vec-ref xs 0) 0) (> (i64-vec-ref xs 1) 0))\n", "  (with-arena\n", "    (let* ((a (i64-vec-ref xs 0))\n", "           (b (i64-vec-ref xs 1))\n", "           (d (+ (i32-vec-len ys) (u8-vec-len zs))))\n", "      (+ (+ a b) d))))\n", "(def str-len-ok ((s str)) -> (i64 (>= result 0)) (len s))\n", "(def box-str-len ((b (Box str))) -> (i64 (>= result 0))\n", "  (str-len-ok (Box-val b)))\n", "(def packed-aval-smoke (dummy)\n", "  (let* ((fv0 (f32-vec-make 2 3))\n", "         (fv1 (f32-vec-set fv0 1 4))\n", "         (iv0 (i32-vec-make 2 10))\n", "         (iv1 (i32-vec-add iv0 (i32-vec-from-list (list 5 7))))\n", "         (uv0 (u8-vec-from-list (list 10 65 20 65))))\n", "    (list (f32-vec-len fv1) (i32-vec-sum iv1) (u8-vec-find uv0 65 0) (u8-vec-sum uv0))))\n", "(def uniq-aval-smoke ((xs !vec) (m !map) (f !f32-vec) (i !i32-vec) (u !u8-vec) (iv !i64-vec) (fv !f64-vec))\n", "  (with-arena\n", "    (list (vecp xs) (mapp m) (f32-vecp f) (i32-vecp i) (u8-vecp u) (i64-vecp iv) (f64-vecp fv) (len fv))))\n", "(def f64v-len-nn ((fv f64-vec)) -> i64\n", "  (ensures (>= result 0))\n", "  (len fv))\n", "(def caller-bumped ((n i64 (> n 0))) -> (i64 (>= result 2))\n", "  (bumped n))\n", "(struct Point (x i64) (y i64))\n", "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0))\n", "  (make-Point x 0))\n", "(def list-ne ((xs list)) -> (list (not (null result)))\n", "  (requires (not (null xs)))\n", "  xs)\n", "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n", "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n", "  (ensures (= result (i32-vec-len a)))\n", "  (i32-vec-len (i32-vec-add a b)))\n", "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n", "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n", "  (u8-vec-find v 65 s))\n", "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n", "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n", "  (ensures (= result (f32-vec-len a)))\n", "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n", "(def req-pos ((x i64)) -> i64\n", "  (requires (> x 0))\n", "  (ensures (>= result 2))\n", "  (+ x 1))\n", "(def use-req-let ((a i64) (b i64)) -> i64\n", "  (requires (and (> a 0) (> b 0)))\n", "  (ensures (>= result 4))\n", "  (let ((p (req-pos a)) (q (req-pos b)))\n", "    (+ p q)))\n", "(def use-req-contract ((a i64)) -> i64\n", "  (ensures (= result (if (> a 0) (req-pos a) 1)))\n", "  (if (> a 0) (req-pos a) 1))\n", "(def par-let-shadow ((x i64) (y i64)) -> i64\n", "  (ensures (= result (+ (+ x 10) (+ x y))))\n", "  (par-let (((x i64) (+ x 10))\n", "            (y (+ x y)))\n", "    (+ x y)))\n", "(def par-let-aval (x)\n", "  (par-let ((x 10) (y x))\n", "    (list x y)))\n");
        let pres = xal_parse_lisp(good_src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "Sprint234Test", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/sprint234.lean");
                let skipped_io = (!(al_truthy(xal_str_contains_p(lean_code, "io_logger"))));
                let skipped_dyn = (!(al_truthy(xal_str_contains_p(lean_code, "dyn_wrapper"))));
                let has_gen_opt = xal_str_contains_p(lean_code, "inductive MathOption (a : Type)");
                let has_gen_res = xal_str_contains_p(lean_code, "inductive MathResult (o : Type) (e : Type)");
                let has_gen_box = xal_str_contains_p(lean_code, "structure MathBox (a : Type)");
                let has_add_spec = xal_str_contains_p(lean_code, "theorem math_add_pos_spec");
                let has_bump_spec = xal_str_contains_p(lean_code, "theorem app_bumped_spec");
                let has_opt_spec = xal_str_contains_p(lean_code, "theorem opt_positive_or_spec");
                let has_when_spec = xal_str_contains_p(lean_code, "theorem when_fallthrough_spec");
                let has_arena_spec = xal_str_contains_p(lean_code, "theorem arena_uniq_demo_spec");
                let extra_checks = concat("\n-- Sprint 2-4 Parity Lean 4 Kernel Verification\n", "#print axioms Sprint234Test.math_add_pos_spec\n", "#print axioms Sprint234Test.app_bumped_spec\n", "#print axioms Sprint234Test.caller_bumped_spec\n", "#print axioms Sprint234Test.opt_positive_or_spec\n", "#print axioms Sprint234Test.when_fallthrough_spec\n", "#print axioms Sprint234Test.when_or_test_spec\n", "#print axioms Sprint234Test.arena_uniq_demo_spec\n", "#print axioms Sprint234Test.box_str_len_spec\n", "#print axioms Sprint234Test.pt_pos_spec\n", "#print axioms Sprint234Test.list_ne_spec\n", "#print axioms Sprint234Test.i32_safe_add_len_spec\n", "#print axioms Sprint234Test.f32_safe_add_len_spec\n", "#print axioms Sprint234Test.req_pos_spec\n", "#print axioms Sprint234Test.use_req_let_spec\n", "#print axioms Sprint234Test.use_req_contract_spec\n", "#print axioms Sprint234Test.par_let_shadow_spec\n", "#print axioms Sprint234Test.law_math_add_zero\n", "theorem st_nested_res : Sprint234Test.nested_res_typed true 42 = .math_some ⟨42⟩ ∧ Sprint234Test.nested_res_typed false 42 = .math_none := by decide\n", "theorem st_when_fall : Sprint234Test.when_fallthrough_typed 12 = 24 ∧ Sprint234Test.when_fallthrough_typed 5 = 5 ∧ Sprint234Test.when_fallthrough_typed (-3) = 0 := by decide\n", "theorem st_when_or : Sprint234Test.when_or_test_typed 2 = 12 ∧ Sprint234Test.when_or_test_typed 9 = 1 := by decide\n", "theorem st_packed_smoke : Sprint234Test.packed_aval_smoke .nil = Sprint234Test.aList [.int 2, .int 32, .int 1, .int 160] := by decide\n", "theorem st_box_str : Sprint234Test.box_str_len_typed ⟨\"abcd\"⟩ = 4 := by decide\n", "theorem st_par_let_shadow : Sprint234Test.par_let_shadow_typed 5 3 = 23 ∧ Sprint234Test.par_let_shadow_int 5 3 = 23 := by decide\n", "theorem st_par_let_aval : Sprint234Test.par_let_aval (.int 5) = Sprint234Test.aList [.int 10, .int 5] := by decide\n", "#print axioms st_nested_res\n", "#print axioms st_when_fall\n", "#print axioms st_when_or\n", "#print axioms st_packed_smoke\n", "#print axioms st_box_str\n", "#print axioms st_par_let_shadow\n", "#print axioms st_par_let_aval\n");
                let full_lean = concat(lean_code, extra_checks);
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(full_lean, "sorry"))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["sprint234", lpath]],
                    vec![
                        lpath,
                        dcnt,
                        lcnt,
                        rej_cnt,
                        all_rej,
                        pure_err_ok,
                        val_leak_ok,
                        skipped_io,
                        skipped_dyn,
                        has_gen_opt,
                        has_gen_res,
                        has_gen_box,
                        has_add_spec,
                        has_bump_spec,
                        has_opt_spec,
                        has_when_spec,
                        has_arena_spec,
                        no_sorry_src
                    ]
                ]
            }
        }
    }
}

/// Evaluates rejections, capability skipping, generic ADT emission, and zero-warning Lean proofs for Sprint 2–4 parity.
// !caps: (!io !exec)
pub fn xal_st_finish_sprint234(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("sprint234-parity-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("sprint234-parity-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let lpath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let lcnt = al_at(st, 2);
        let rej_cnt = al_at(st, 3);
        let all_rej = al_at(st, 4);
        let pure_err_ok = al_at(st, 5);
        let val_leak_ok = al_at(st, 6);
        let skipped_io = al_at(st, 7);
        let skipped_dyn = al_at(st, 8);
        let has_gen_opt = al_at(st, 9);
        let has_gen_res = al_at(st, 10);
        let has_gen_box = al_at(st, 11);
        let has_add_spec = al_at(st, 12);
        let has_bump_spec = al_at(st, 13);
        let has_opt_spec = al_at(st, 14);
        let has_when_spec = al_at(st, 15);
        let has_arena_spec = al_at(st, 16);
        let no_sorry_src = al_at(st, 17);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sprint234", lpath, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let pass = if al_truthy(all_rej) {
            if al_truthy(pure_err_ok) {
                if al_truthy(val_leak_ok) {
                    if (rc == 0) {
                        if al_truthy(skipped_io) {
                            if al_truthy(skipped_dyn) {
                                if al_truthy(has_gen_opt) {
                                    if al_truthy(has_gen_res) {
                                        if al_truthy(has_gen_box) {
                                            if al_truthy(has_add_spec) {
                                                if al_truthy(has_bump_spec) {
                                                    if al_truthy(has_opt_spec) {
                                                        if al_truthy(has_when_spec) {
                                                            if al_truthy(has_arena_spec) {
                                                                if al_truthy(no_sorry_src) {
                                                                    (if al_truthy(no_sorry_ax) { no_warn } else { None })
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
        xal_st_report("sprint234-parity-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 warns=0 rejected=", rej_cnt.to_string(), " defuns=", dcnt.to_string(), " lean_lines=", lcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " rej=", (if al_truthy(all_rej) { "t" } else { "nil" }), " pure_err=", (if al_truthy(pure_err_ok) { "t" } else { "nil" }), " val_leak=", (if al_truthy(val_leak_ok) { "t" } else { "nil" }), " skip_io=", (if al_truthy(skipped_io) { "t" } else { "nil" }), " skip_dyn=", (if al_truthy(skipped_dyn) { "t" } else { "nil" }), " gen_opt=", (if al_truthy(has_gen_opt) { "t" } else { "nil" }), " gen_res=", (if al_truthy(has_gen_res) { "t" } else { "nil" }), " gen_box=", (if al_truthy(has_gen_box) { "t" } else { "nil" }), " add_spec=", (if al_truthy(has_add_spec) { "t" } else { "nil" }), " bump_spec=", (if al_truthy(has_bump_spec) { "t" } else { "nil" }), " opt_spec=", (if al_truthy(has_opt_spec) { "t" } else { "nil" }), " when_spec=", (if al_truthy(has_when_spec) { "t" } else { "nil" }), " arena_spec=", (if al_truthy(has_arena_spec) { "t" } else { "nil" }), " no_warn=", (if al_truthy(no_warn) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Model-fidelity regression: every expected value below was observed from the COMPILED runtime
/// (build/alien --run), then proven here by the kernel. The negative file asserts the OLD wrong model
/// values; the kernel must reject every one of them (and the opaque non-UTF-8 sub result).
/// Returns Lean kernel theorems pinning runtime-observed `sym`, `int`, `str`, UTF-8 `sub`, and compound map-key semantics.
pub fn xal_st_fid_pos_checks() -> Val {
    concat("\n-- Model-fidelity theorems (values observed from the compiled runtime)\n", "theorem st_fid_sym_fold : FidTest.aSym (.str \"Hello World\") = .sym \"hello world\" ∧ FidTest.aEqual (FidTest.aSym (.str \"ABC\")) (.sym \"abc\") = FidTest.aTrue ∧ FidTest.aSymToStr (FidTest.aSym (.str \"ABC\")) = .str \"abc\" ∧ FidTest.aStrToSym (.str \"Zz@[`{\") = .sym \"zz@[`{\" ∧ FidTest.aSym (.str \"\\u00c9\") = .sym \"\\u00c9\" ∧ FidTest.aSymToStr .nil = .str \"nil\" ∧ FidTest.aSymToStr FidTest.aTrue = .str \"t\" := by decide +kernel\n", "theorem st_fid_int_parse : FidTest.aInt (.str \"abc\") = .int 0 ∧ FidTest.aInt (.str \"\") = .int 0 ∧ FidTest.aInt (.str \"12abc\") = .int 12 ∧ FidTest.aInt (.str \" 12\") = .int 12 ∧ FidTest.aInt (.str \"-\") = .int 0 ∧ FidTest.aInt (.str \"1.5\") = .int 1 ∧ FidTest.aInt (.str \"+5\") = .int 5 ∧ FidTest.aInt (.str \"1e3\") = .int 1 ∧ FidTest.aInt (.str \"-007\") = .int (-7) ∧ FidTest.aInt (.str \"\\t\\n\\r  9\") = .int 9 ∧ FidTest.aInt (.str \"\\x0b5\") = .int 0 ∧ FidTest.aInt (.str \"- 5\") = .int 0 ∧ FidTest.aInt (.str \"--5\") = .int 0 ∧ FidTest.aInt (.str \"5-\") = .int 5 ∧ FidTest.aInt (.str \"99999999999999999999999\") = .int 99999999999999999999999 ∧ FidTest.aInt (.str \"-99999999999999999999999\") = .int (-99999999999999999999999) ∧ FidTest.aInt (.str \"0x10\") = .int 0 := by decide\n", "theorem st_fid_str_print : FidTest.aStr (FidTest.aList [.int 1, .int 2]) = .str \"(1 2)\" ∧ FidTest.aStr (.pair (.int 1) (.int 2)) = .str \"(1 . 2)\" ∧ FidTest.aStr (.pair (.int 1) (.pair (.int 2) (.int 3))) = .str \"(1 2 . 3)\" ∧ FidTest.aStr (FidTest.aList [.int 1, FidTest.aList [.int 2, .int 3], .nil]) = .str \"(1 (2 3) nil)\" ∧ FidTest.aStr (FidTest.aList [.str \"a\\nb\\\"c\\\\\", .sym \"q\", .int (-5)]) = .str \"(\\\"a\\\\nb\\\\\\\"c\\\\\\\\\\\" q -5)\" ∧ FidTest.aStr (.vec [.int 1, .str \"a\", .sym \"b\", .vec []]) = .str \"#(1 \\\"a\\\" b #())\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .sym \"a\"]) = .str \"'a\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .int 1, .int 2]) = .str \"(quote 1 2)\" ∧ FidTest.aStr (.map []) = .str \"#<map:0>\" ∧ FidTest.aStr (FidTest.aI64VecMake (.int 3) (.int 0)) = .str \"#<i64-vec:3>\" ∧ FidTest.aStr (FidTest.aList [FidTest.aTrue, .nil, .int 100000000000000000000]) = .str \"(t nil 100000000000000000000)\" ∧ FidTest.aStr (.str \"raw\") = .str \"raw\" ∧ FidTest.aNumToStr (.int (-12)) = .str \"-12\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "theorem st_fid_sub_valid : FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 3) = .str \"h\\u00e9\" ∧ FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 1) (.int 3) = .str \"\\u00e9\" := by decide\n", "theorem st_fid_sym_bar : FidTest.aStr (FidTest.aList [.sym \"a b\", .sym \"nil\", .sym \"12\", .sym \"\", .sym \"x|y\", .sym \"plain\"]) = .str \"(|a b| |nil| |12| || |x\\\\|y| plain)\" ∧ FidTest.aStr (FidTest.aList [.sym \"-3\", .sym \"-\", .sym \"#t\", .sym \"a.b\", .sym \"1.5\", .sym \"q)\"]) = .str \"(|-3| - |#t| a.b |1.5| |q)|)\" ∧ FidTest.aStr (.sym \"a b\") = .str \"a b\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "theorem st_fid_sym_float : FidTest.aStr (FidTest.aList [.sym \"1.5\", .sym \"-0.0\", .sym \"1e5\", .sym \"2E-3\", .sym \"+1.25\", .sym \"1.0e+22\", .sym \"1.\", .sym \".5\", .sym \"1e\", .sym \"e5\", .sym \"1e+\", .sym \"1.2.3\", .sym \"0x1f\", .sym \"1/2\", .sym \"inf\", .sym \"nan\"]) = .str \"(|1.5| |-0.0| |1e5| |2E-3| |+1.25| |1.0e+22| 1. .5 1e e5 1e+ 1.2.3 0x1f 1/2 inf nan)\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "#print axioms st_fid_sym_fold\n", "#print axioms st_fid_sym_float\n", "#print axioms st_fid_sym_bar\n", "#print axioms st_fid_int_parse\n", "#print axioms st_fid_str_print\n", "theorem st_fid_map_key_get : FidTest.mkey = .sym \"found\" := by simp [FidTest.mkey]\n", "theorem st_fid_map_key_len : FidTest.mlen = .int 1 := by simp [FidTest.mlen]\n", "theorem st_fid_map_key_assoc : FidTest.masc = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.sym \"v\") := by simp [FidTest.masc]\n", "theorem st_fid_map_key_has : FidTest.mhas = .sym \"yes\" := by simp [FidTest.mhas]\n", "theorem st_fid_map_key_member : FidTest.mmem = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.pair (.int 9) .nil) := by simp [FidTest.mmem]\n", "theorem st_fid_map_key_del : FidTest.mdel = .int 0 := by simp [FidTest.mdel]\n", "#print axioms st_fid_sub_valid\n", "#print axioms st_fid_map_key_get\n", "#print axioms st_fid_map_key_len\n", "#print axioms st_fid_map_key_assoc\n", "#print axioms st_fid_map_key_has\n", "#print axioms st_fid_map_key_member\n", "#print axioms st_fid_map_key_del\n")
}

/// (The old `neg_f32_neg0_diff` -- aEqual of two f32 vectors = nil -- is intentionally NOT in the table: it needs Float.beq, which the
/// kernel cannot evaluate, so neither it nor its true counterpart can be decided; a negative that cannot be paired with a
/// provable counterpart would be vacuous.)
/// Negative fidelity table: one entry per OLD (wrong) model value.  Each entry is
///   #(name lhs wrong-rhs right-rhs tactic)
/// and yields two theorems proved/refuted with the SAME tactic: `neg_<name>` (lhs = wrong) which the kernel must REFUSE
/// and `pos_<name>` (lhs = right) which it must ACCEPT.  The pair makes each negative non-vacuous: it can fail only
/// because the statement is false, not because the tactic is too weak for the term.
/// Shared Lean decision tactic used identically on paired positive and negative model-fidelity theorems.
pub fn xal_st_fid_tac_decide() -> Val {
    "first | rfl | decide +kernel | (simp <;> decide +kernel)"
}

/// Constructs a paired positive/negative model-fidelity test entry comparing an old wrong value against the true value.
pub fn xal_st_fid_entry(nm: Val, lhs: Val, wrong: Val, right: Val, tac: Val) -> Val {
    vec![nm, lhs, wrong, right, tac, None]
}

/// Entry whose TRUE counterpart is a custom proposition (`posfull`, text after "theorem pos_<name> : ") because the exact
/// right-hand value is not kernel-evaluable (Lean's Float arithmetic is irreducible): the counterpart states the
/// constructor shape instead, which is what refutes the old wrong value.
pub fn xal_st_fid_entry_shape(nm: Val, lhs: Val, wrong: Val, posfull: Val, tac: Val) -> Val {
    vec![nm, lhs, wrong, None, tac, posfull]
}

/// Table of paired runtime-fidelity assertions proving current semantics and refuting old erroneous model outputs.
pub fn xal_st_fid_table() -> Val {
    let td = xal_st_fid_tac_decide();
    let sub_ok = "FidTest.aUnmodelled \"non-utf8-sub\" (.pair (.str \"h\\u00e9llo\") (.pair (.int 0) (.int 2)))";
    let sub_lhs = "FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 2)";
    let mp = "(.map [(.int 3, .int 4), (.int 1, .int 2)])";
    vec![
        xal_st_fid_entry("sym_nofold", "FidTest.aSym (.str \"ABC\")", ".sym \"ABC\"", ".sym \"abc\"", td),
        xal_st_fid_entry("int_nil", "FidTest.aInt (.str \"abc\")", ".nil", ".int 0", td),
        xal_st_fid_entry("int_lenient", "FidTest.aInt (.str \"12abc\")", ".nil", ".int 12", td),
        xal_st_fid_entry("sym_bar_raw", "FidTest.aStr (FidTest.aList [.sym \"a b\"])", ".str \"(a b)\"", ".str \"(|a b|)\"", td),
        xal_st_fid_entry("str_empty", "FidTest.aStr (FidTest.aList [.int 1, .int 2])", ".str \"\"", ".str \"(1 2)\"", td),
        xal_st_fid_entry("sub_err", sub_lhs, ".err \"non-utf8-sub\"", sub_ok, td),
        xal_st_fid_entry("sub_str", sub_lhs, ".str \"h\"", sub_ok, td),
        xal_st_fid_entry("symstr_nil", "FidTest.aSymToStr .nil", ".nil", ".str \"nil\"", td),
        xal_st_fid_entry_shape("f32_add_nil", "FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0))", ".nil", "∃ b, FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0)) = FidTest.AVal.float b := ⟨_, rfl⟩", td),
        xal_st_fid_entry("map_key_get", "FidTest.mkey", ".nil", ".sym \"found\"", "simp [FidTest.mkey]"),
        xal_st_fid_entry("map_key_len", "FidTest.mlen", ".int 2", ".int 1", "simp [FidTest.mlen]"),
        xal_st_fid_entry("map_key_assoc", "FidTest.masc", ".nil", concat(".pair ", mp, " (.sym \"v\")"), "simp [FidTest.masc]"),
        xal_st_fid_entry("map_key_has", "FidTest.mhas", ".sym \"no\"", ".sym \"yes\"", "simp [FidTest.mhas]"),
        xal_st_fid_entry("map_key_member", "FidTest.mmem", ".nil", concat(".pair ", mp, " (.pair (.int 9) .nil)"), "simp [FidTest.mmem]"),
        xal_st_fid_entry("map_key_del", "FidTest.mdel", ".int 1", ".int 0", "simp [FidTest.mdel]")
    ]
}

/// Renders positive `theorem pos_<name>` lines from a fidelity table to confirm tactics prove the true values.
pub fn xal_st_fid_pos_lines(tab: Val) -> Val {
    if tab.is_none() {
        None
    } else {
        let e = head(tab);
        cons(
            if (al_at(e, 5)).is_none() {
                concat("theorem pos_", al_at(e, 0), " : ", al_at(e, 1), " = ", al_at(e, 3), " := by ", al_at(e, 4))
            } else {
                concat("theorem pos_", al_at(e, 0), " : ", al_at(e, 5))
            },
            xal_st_fid_pos_lines(tail(tab))
        )
    }
}

/// Renders negative `theorem neg_<name>` lines from a fidelity table that the Lean kernel must refute.
pub fn xal_st_fid_neg_lines(tab: Val) -> Val {
    if tab.is_none() {
        None
    } else {
        let e = head(tab);
        cons(
            concat("theorem neg_", al_at(e, 0), " : ", al_at(e, 1), " = ", al_at(e, 2), " := by ", al_at(e, 4)),
            xal_st_fid_neg_lines(tail(tab))
        )
    }
}

/// Counts newline bytes in a string prefix to compute exact 1-based line numbers for negative theorem files.
pub fn xal_st_count_nl(s: Val, i: Val, n: Val, acc: Val) -> Val {
    let j = bytes_find_byte(s, i, 10);
    if ((j < 0) || (j >= n)) {
        acc
    } else {
        xal_st_count_nl(s, al_wrap((j + 1)), n, al_wrap((acc + 1)))
    }
}

/// Line numbers (1-based) of every Lean ": error" diagnostic in `out` ("<file>:<line>:<col>: error: ...").
/// Tests whether a byte is an ASCII decimal digit (`0`..`9`) while parsing Lean diagnostic line numbers.
pub fn xal_st_digit_p(c: Val) -> Val {
    ((c >= 48) && (c <= 57))
}

/// Scans backwards over contiguous ASCII digits to locate the start of a line or column number in Lean diagnostics.
pub fn xal_st_digits_back(s: Val, j: Val) -> Val {
    if ((j >= 0) && al_truthy(xal_st_digit_p(al_at(s, j)))) {
        xal_st_digits_back(s, al_wrap((j - 1)))
    } else {
        j
    }
}

/// Parses every `<file>:<line>:<col>: error` diagnostic in Lean output into a list of 1-based error line numbers.
pub fn xal_st_err_lines_loop(out: Val, i: Val, n: Val, acc: Val) -> Val {
    if (al_wrap((i + 7)) > n) {
        reverse(acc)
    } else if ((&out[i..al_wrap((i + 7))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ": error") {
        let cend = al_wrap((i - 1));
        let cstart = xal_st_digits_back(out, cend);
        let lend = al_wrap((cstart - 1));
        let lstart = xal_st_digits_back(out, lend);
        let ok = (
            (cstart < cend) &&
            (
                (cstart >= 0) &&
                (
                    (al_at(out, cstart) == 58) &&
                    ((lstart < lend) && ((lstart >= 0) && (al_at(out, lstart) == 58)))
                )
            )
        );
        xal_st_err_lines_loop(out, al_wrap((i + 7)), n, cons(
            if al_truthy(ok) {
                ((&out[al_wrap((lstart + 1))..al_wrap((lend + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64)
            } else {
                -1
            },
            acc
        ))
    } else {
        xal_st_err_lines_loop(out, al_wrap((i + 1)), n, acc)
    }
}

/// Extracts all 1-based line numbers carrying `: error` diagnostics from Lean kernel output.
pub fn xal_st_err_lines(out: Val) -> Val {
    xal_st_err_lines_loop(out, 0, out.len(), None)
}

/// Checks whether every element of `xs` occurs in `ys` (used to verify exact line-set equality on negative tests).
pub fn xal_st_sublist_p(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(member(head(xs), ys)) {
        xal_st_sublist_p(tail(xs), ys)
    } else {
        None
    }
}

/// Builds the consecutive list of expected 1-based line numbers for a block of one-line negative theorems.
pub fn xal_st_seq_lines(start: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        reverse(acc)
    } else {
        xal_st_seq_lines(al_wrap((start + 1)), al_wrap((n - 1)), cons(start, acc))
    }
}

/// LOW-3: a negative theorem only counts as REFUTED when Lean reports a refutation-kind error (decide proved the
/// proposition false / rfl failed / simp left an unsolved goal), never an elaboration error (unknown identifier or
/// constructor, parse error, failed instance, ill-typed statement) -- those would "refute" the old value vacuously.
/// Finds the byte offset of the next `: error` marker in Lean output to slice per-diagnostic chunks.
pub fn xal_st_next_err(out: Val, i: Val, n: Val) -> Val {
    if (al_wrap((i + 7)) > n) {
        n
    } else if ((&out[i..al_wrap((i + 7))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ": error") {
        i
    } else {
        xal_st_next_err(out, al_wrap((i + 1)), n)
    }
}

/// Reports whether a diagnostic chunk contains any substring from a list of error-pattern markers.
pub fn xal_st_any_contains_p(hay: Val, needles: Val) -> Val {
    if needles.is_none() {
        None
    } else if al_truthy(xal_str_contains_p(hay, head(needles))) {
        true
    } else {
        xal_st_any_contains_p(hay, tail(needles))
    }
}

/// Ensures a Lean error is a genuine proof refutation rather than a vacuous parse, name, or type-elaboration failure.
pub fn xal_st_refutation_kind_p(chunk: Val) -> Val {
    if (!(al_truthy(xal_st_any_contains_p(chunk, vec![
            "nknown identifier",
            "nknown constant",
            "nknown constructor",
            "nknown namespace",
            "lean.unknown",
            "lean.invalid",
            "nexpected token",
            "failed to synthesize",
            "Invalid dotted",
            "Type mismatch",
            "application type mismatch"
        ])))) {
        xal_st_any_contains_p(chunk, vec![
            "proved that the proposition",
            "made no progress",
            "unsolved goals",
            "`rfl` failed",
            "rfl' failed",
            "decide` failed",
            "failed to reduce"
        ])
    } else {
        None
    }
}

/// Validates that every `: error` diagnostic chunk in Lean output satisfies `xal-st-refutation-kind-p`.
pub fn xal_st_kinds_loop(out: Val, i: Val, n: Val) -> Val {
    let j = xal_st_next_err(out, i, n);
    if (j >= n) {
        true
    } else {
        let k = xal_st_next_err(out, al_wrap((j + 7)), n);
        if al_truthy(xal_st_refutation_kind_p((&out[j..k] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
            xal_st_kinds_loop(out, al_wrap((j + 7)), n)
        } else {
            None
        }
    }
}

/// Verifies that all errors reported on a negative fidelity file are genuine proof refutations.
pub fn xal_st_err_kinds_ok(out: Val) -> Val {
    xal_st_kinds_loop(out, 0, out.len())
}

/// Prepares and writes the generated negative theorems (one per line, each starting at a known line)
/// and returns (vec neg-path want).
// !caps: !fs
pub fn xal_st_fid_prep_neg(tmp_dir: Val, name: Val, lean_code: Val, neg_lines: Val) -> Val {
    let prefix = concat(lean_code, "\n-- Old (wrong) model values: the kernel must refuse every one of these\n");
    let base = xal_st_count_nl(prefix, 0, prefix.len(), 0);
    let neg_path = concat(tmp_dir, "/", name, "_neg.lean");
    let txt = concat(prefix, xal_join(neg_lines, "\n"), "\n");
    let want = xal_st_seq_lines(al_wrap((base + 1)), xal_proper_list_len(neg_lines), None);
    write_file(neg_path, txt);
    vec![neg_path, want]
}

/// Evaluates a negative theorem run result `nx` against expected error lines `want`,
/// returning (vec ok detail): ok iff the kernel reports an error on EVERY negative line and on NO other line.
pub fn xal_st_fid_eval_neg(nx: Val, want: Val) -> Val {
    let nout = concat(nth(1, nx), nth(2, nx));
    let got = xal_st_err_lines(nout);
    let ok = if (!(head(nx) == 0)) {
        if al_truthy(xal_st_sublist_p(want, got)) {
            (if al_truthy(xal_st_sublist_p(got, want)) { xal_st_err_kinds_ok(nout) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    vec![
        ok,
        if al_truthy(ok) {
            concat("refused=", xal_proper_list_len(want).to_string())
        } else {
            concat("neg_rc=", head(nx).to_string(), " expected_error_lines=", want.to_string(), " got=", got.to_string(), " neg_out=", nout)
        }
    ]
}

/// Prepares the positive and paired-negative Lean files testing runtime-observed `sym`, `int`, `str`, `sub`, and map-key fidelity.
// !caps: !fs
pub fn xal_st_prep_model_fidelity(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(defun f-sym (s) (sym s))\n", "(defun f-int (s) (int s))\n", "(defun f-ston (s) (string-to-number s))\n", "(defun f-str (x) (str x))\n", "(defun f-sub (s i j) (sub s i j))\n", "(defun f-sym-eq () (equal (sym \"ABC\") 'abc))\n", "(defun f-symstr () (symbol-to-string (sym \"ABC\")))\n", "(defun f-pr () (str (list 1 2)))\n", "(def mkey () (map-get (map (map 1 2 3 4) 'found) (map 3 4 1 2)))\n", "(def mlen () (map-len (map-put (map-put (map) (map 1 2 3 4) 'a) (map 3 4 1 2) 'b)))\n", "(def masc () (assoc (map 3 4 1 2) (list (cons (map 1 2 3 4) 'v))))\n", "(def mhas () (if (map-has (map (map 1 2 3 4) 1) (map 3 4 1 2)) 'yes 'no))\n", "(def mmem () (member (map 3 4 1 2) (list 7 (map 1 2 3 4) 9)))\n", "(def mdel () (map-len (map-del (map (map 1 2 3 4) 'a) (map 3 4 1 2))))\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, _dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "FidTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let tab = xal_st_fid_table();
                let pos_path = concat(tmp_dir, "/fid_pos.lean");
                let pos_lean = concat(lean_code, "\ntheorem st_fid_ext : FidTest.f_sym_eq = FidTest.aTrue ∧ FidTest.f_symstr = .str \"abc\" ∧ FidTest.f_pr = .str \"(1 2)\" := by first | decide +kernel | (simp [FidTest.f_sym_eq, FidTest.f_symstr, FidTest.f_pr] <;> decide +kernel)\n", xal_st_fid_pos_checks(), "\n-- TRUE counterparts of every negative below (same tactic): the negatives fail only because they are false\n", xal_join(xal_st_fid_pos_lines(tab), "\n"), "\n");
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(pos_lean, "sorry"))));
                let neg_prep = xal_st_fid_prep_neg(tmp_dir, "fid", lean_code, xal_st_fid_neg_lines(tab));
                let neg_path = al_at(neg_prep, 0);
                let want = al_at(neg_prep, 1);
                write_file(pos_path, pos_lean);
                vec![
                    sym("run"),
                    vec![vec!["fid_pos", pos_path], vec!["fid_neg", neg_path]],
                    vec![pos_path, neg_path, want, no_sorry_src]
                ]
            }
        }
    }
}

/// Verifies positive fidelity proofs pass Lean and every old wrong assertion is refuted on its exact line.
// !caps: (!io !exec)
pub fn xal_st_finish_model_fidelity(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("model-fidelity-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("model-fidelity-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let pos_path = al_at(st, 0);
        let neg_path = al_at(st, 1);
        let want = al_at(st, 2);
        let no_sorry_src = al_at(st, 3);
        let px = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "fid_pos", pos_path, use_pre);
        let nx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "fid_neg", neg_path, use_pre);
        let nr = xal_st_fid_eval_neg(nx, want);
        let prc = nth(0, px);
        let pout = nth(1, px);
        let perr = nth(2, px);
        let no_sorry_ax = xal_st_no_sorry_ax_p(pout, perr);
        let no_warn = xal_st_no_warn_p(pout, perr);
        let pass = if (prc == 0) {
            if al_truthy(al_at(nr, 0)) {
                if al_truthy(no_sorry_src) {
                    (if al_truthy(no_sorry_ax) { no_warn } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report("model-fidelity-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 old_wrong_values_each_refused (true counterparts proved) ", al_at(nr, 1))
        } else {
            concat("pos_rc=", prc.to_string(), " pos_err=", perr, " pos_out=", pout, " ", al_at(nr, 1))
        })
    }
}

/// t iff the program translates and the emitted Lean contains `needle` ("" = any).
pub fn xal_st_translates_with_p(forms: Val, mod_: Val, needle: Val) -> Val {
    let (ok, lean_code, dcnt, lcnt) = xal_translate_program(forms, mod_);
    if ok.is_none() {
        None
    } else {
        xal_str_contains_p(lean_code, needle)
    }
}

/// Reader parity + fail-closed constructor forms (no lean needed).
/// Corpus of tricky Alien syntax (bar-escaped symbols, strings, dotted pairs, vectors, comments) for reader parity checks.
pub fn xal_st_reader_corpus() -> Val {
    vec![
        "(eq (quote |\"|) (quote |\"|))",
        "'|a b| '|a\\|b| |Mixed Case|",
        "\"x\\qy\\n\" \"tab\\there\" \"\"",
        "(a . b) (a b . c) (a |.| b)",
        "#(1 2 #(3)) '#(a)",
        "; comment with |bar and \"quote\n (x) ; trailing",
        "ABC aBc 'XyZ",
        "'''x ''(a)",
        "-5 +5 007 - -x 1/2 1e 1. .5 0x1f a.b e5",
        "'|1.5| '|-0.0| '|nil| '|| (quote |t|)"
    ]
}

/// Corpus of float literals (bare, quoted, nested in vectors/pairs) that `xal-parse-lisp` must reject.
pub fn xal_st_reader_float_bad() -> Val {
    vec!["1.5", "-0.0", "'(a 1e5)", "#(1 2.5e3)", "(f (list 2E-3 +1.25 1.0e+22))", "'(a . 1.5)"]
}

/// Verifies `xal-parse-lisp` returns ASTs `equal` to the compiler's builtin `parse-lisp` on every corpus snippet.
pub fn xal_st_reader_all_agree_p(srcs: XalStrList) -> bool {
    xal_list_all_p((|s| {
        let r = xal_parse_lisp(s);
        (if al_truthy(head(r)) { (tail(r) == parse_lisp(s)) } else { None })
    }), srcs)
}

/// Offline self-test verifying reader parity with `parse-lisp`, bar-escaped symbol extraction, and f64 literal rejection.
// !caps: !io
pub fn xal_st_reader_parity() -> Val {
    let agree = xal_st_reader_all_agree_p(xal_st_reader_corpus());
    let bad_rej = xal_st_all_parse_fail_p(xal_st_reader_float_bad());
    let r1 = xal_parse_lisp("(eq (quote |\"|) (quote |\"|))");
    let eq_form = head(tail(r1));
    let two_args = (xal_proper_list_len(tail(eq_form)) == 2);
    let qsym = head(tail(head(tail(eq_form))));
    let sym_ok = (qsym.to_string() == "\"");
    let r2 = xal_parse_lisp("'|a\\|b|");
    let esc_ok = (head(tail(head(tail(r2)))).to_string() == "a|b");
    let r3 = xal_parse_lisp("(def f (x) (if (eq (quote |\"|) (quote |\"|)) 111 222))");
    let lean_ok = if al_truthy(head(r3)) {
        xal_st_translates_with_p(tail(r3), "RdrTest", "(aEq (AVal.sym \"\\\"\") (AVal.sym \"\\\"\"))")
    } else {
        None
    };
    let pass = if al_truthy(agree) {
        if al_truthy(bad_rej) {
            if al_truthy(two_args) {
                (if al_truthy(sym_ok) { (if al_truthy(esc_ok) { lean_ok } else { None }) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xal_st_report("reader-parity-parse-lisp", pass, if al_truthy(pass) {
        concat("corpus=", xal_proper_list_len(xal_st_reader_corpus()).to_string(), " agrees with builtin parse-lisp; |\"| and |a\\|b| symbols; float literals rejected")
    } else {
        concat("agree=", (if al_truthy(agree) { "t" } else { "nil" }), " bad_rej=", (if al_truthy(bad_rej) { "t" } else { "nil" }), " two_args=", (if al_truthy(two_args) { "t" } else { "nil" }), " sym=", (if al_truthy(sym_ok) { "t" } else { "nil" }), " esc=", (if al_truthy(esc_ok) { "t" } else { "nil" }), " lean=", (if al_truthy(lean_ok) { "t" } else { "nil" }))
    })
}

/// Offline self-test confirming bare nullary ADT constructors fail closed in expression position while `(None)` works.
// !caps: !io
pub fn xal_st_bare_ctor_reject() -> Val {
    let bad = vec![
        "(data Opt (Some (v i64)) None) (def m () (str None))",
        "(data Opt (Some (v i64)) None) (def m () (match None ((Some z) z) (None 0)))",
        "(data Opt (Some (v i64)) None) (def m () (equal None None))",
        "(data Opt (Some (v i64)) None) (def m () (list None (Some 1)))"
    ];
    let good = xal_parse_lisp("(data Opt (Some (v i64)) None) (def m () (str (None))) (def n () (match (None) ((Some z) z) (None 0)))");
    let good_ok = if al_truthy(head(good)) {
        xal_st_translates_with_p(tail(good), "BareTest", "")
    } else {
        None
    };
    let rej = xal_st_all_rejected_p(bad);
    let pass = (if al_truthy(rej) { good_ok } else { None });
    xal_st_report("bare-nullary-ctor-fail-closed", pass, if al_truthy(pass) {
        "bare nullary constructor in expression position rejected (function value at runtime); (None) and the pattern None accepted"
    } else {
        concat("rejected=", (if al_truthy(rej) { "t" } else { "nil" }), " good=", (if al_truthy(good_ok) { "t" } else { "nil" }))
    })
}

/// Findings HIGH-1 (data-constructor representation), HIGH-2 (typed i64 range), LOW (bare nullary constructor).
/// Every expected value was observed from the COMPILED runtime (build/alien --run); the runtime's numeric ADT tag ids
/// (printed as numbers, compilation dependent) are unmodelled, and out-of-range typed i64 values trap (-> AVal.err).
/// Paired fidelity table pinning opaque ADT tags, 61/64-bit typed i64 overflow guards, injective tags, and bigint literal shifts.
pub fn xal_st_sound2_entries() -> Val {
    let td = xal_st_fid_tac_decide();
    let tagv = "Fid2.AVal.vec [.err \"__data_3:opt:some\", .int 5]";
    let ovf = "Fid2.aUnmodelled \"vec-ref-err\" (.pair (.err \"i64-range\") (.int 1))";
    vec![
        xal_st_fid_entry("data_str", "Fid2.dstr", ".str \"(#(__data_3:opt:some 5) #(__data_3:opt:none) #(__struct_pt 1 2))\"", concat("Fid2.aUnmodelled \"str\" (Fid2.aList [", tagv, ", .vec [.err \"__data_3:opt:none\"], .vec [.sym \"__struct_pt\", .int 1, .int 2]])"), td),
        xal_st_fid_entry("data_tag", "Fid2.dtag", ".sym \"__data_3:opt:some\"", concat("Fid2.aUnmodelled \"vec-ref-err\" (.pair (", tagv, ") (.int 0))"), td),
        xal_st_fid_entry("i64_ret_ovf", "Fid2.fovf", ".int 1152921504606846976", ".err \"i64-range\"", td),
        xal_st_fid_entry("i64_param_ovf", "Fid2.fnegovf", ".int (-1152921504606846977)", ".err \"i64-range\"", td),
        xal_st_fid_entry("raw_struct_ovf", "Fid2.prawovf", ".int 9223372036854775808", ovf, td),
        xal_st_fid_entry("mixed_struct_ovf", "Fid2.mixovf", ".int 1152921504606846976", ovf, td),
        xal_st_fid_entry("struct_with_ovf", "Fid2.mixwith", ".int 1152921504606846976", ovf, td),
        xal_st_fid_entry("data_ctor_ovf", "Fid2.optovf", ".int 0", ".err \"i64-range\"", td),
        xal_st_fid_entry("tag_collision_equal", "Fid2.tce", "Fid2.aTrue", ".nil", td),
        xal_st_fid_entry("tag_collision_match", "Fid2.tcm", ".int 1", ".int 0", td),
        xal_st_fid_entry("fxshl_big_equal", "Fid2.fsl", ".nil", "Fid2.aTrue", td),
        xal_st_fid_entry("fxshl_big_val", "Fid2.fsl2", ".err \"not-fixnum\"", ".int 2", td),
        xal_st_fid_entry("fxshr_big_val", "Fid2.fsr", ".err \"not-fixnum\"", ".int 4", td),
        xal_st_fid_entry("fxshl_negbig_val", "Fid2.fsn", ".err \"not-fixnum\"", ".int 0", td),
        xal_st_fid_entry("fxshl_big_if", "Fid2.fsb", ".int 8", ".int 7", td),
        xal_st_fid_entry("fxshl_big_null", "Fid2.fsnull", "Fid2.aTrue", ".nil", td),
        xal_st_fid_entry("match_fall_if", "(Fid2.mfall (.int 42))", ".int 100", ".int 200", td),
        xal_st_fid_entry("match_fall_null", "(Fid2.mfallnull (.int 42))", ".nil", "Fid2.aTrue", td),
        xal_st_fid_entry("equal_f64_nan", "(Fid2.aEqual (.float 0x7FF8000000000000) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.float 0x7FF8000000000000) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("equal_f32v_nan", "(Fid2.aEqual (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000]))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000])))", td),
        xal_st_fid_entry("map_get_nan", "(Fid2.aMapGet (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-get-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("map_has_nan", "(Fid2.aMapHas (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-has-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("assoc_nan", "(Fid2.aAssoc (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)]))", ".nil", "(Fid2.aUnmodelled \"assoc-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)])))", td),
        xal_st_fid_entry("member_nan", "(Fid2.aMember (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000]))", ".nil", "(Fid2.aUnmodelled \"member-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000])))", td),
        xal_st_fid_entry("vec_lit_quoted", "(Fid2.veclit (.int 5))", ".vec [.int 6, .int 2]", ".vec [Fid2.aList [.sym \"+\", .sym \"x\", .int 1], .int 2]", td)
    ]
}

/// Positive-only theorems confirming valid ADT equality/matching, in-range i64 values, raw structs, and `_` identifiers.
pub fn xal_st_sound2_plain() -> Val {
    let td = xal_st_fid_tac_decide();
    vec![
        vec!["data_eq", "Fid2.deq", "Fid2.aTrue", td],
        vec!["data_ne", "Fid2.dne", ".nil", td],
        vec!["data_len", "Fid2.dlen", "Fid2.aList [.int 2, .int 1, Fid2.aTrue]", td],
        vec!["data_match", "Fid2.dmatch", ".int 5", td],
        vec!["data_match_none", "Fid2.dmatch2", ".int 0", td],
        vec!["i64_ok", "Fid2.fok", ".int 6", td],
        vec!["tag_collision_match2", "Fid2.tcm2", ".int 1", td],
        vec!["underscore_ident", "Fid2.usc", ".int 7", td],
        vec!["i64_min_ok", "Fid2.fmin", ".int (-1152921504606846975)", td],
        vec!["no_ret_annot_no_ret_check", "Fid2.gnr", ".int 1152921504606846976", td],
        vec!["raw_struct_2p60_ok", "Fid2.praw", ".int 1152921504606846976", td],
        vec!["raw_struct_with_i64max_ok", "Fid2.ptwith", ".int 9223372036854775807", td],
        vec!["reader_bar_quote", "Fid2.rdr", "Fid2.aTrue", td]
    ]
}

/// Renders `theorem pos2_<name>` lines from the plain soundness2 positive theorem table.
pub fn xal_st_sound2_plain_lines(items: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let e = head(items);
        cons(
            concat("theorem pos2_", al_at(e, 0), " : ", al_at(e, 1), " = ", al_at(e, 2), " := by ", al_at(e, 3)),
            xal_st_sound2_plain_lines(tail(items))
        )
    }
}

/// Prepares the positive and negative Lean files testing ADT tag opacity, i64 range guards, and literal bigint shifts.
// !caps: !fs
pub fn xal_st_prep_soundness2(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let src = concat("(data Opt (Some (v i64)) None)\n", "(struct pt (x i64) (y i64))\n", "(struct mix (x i64) (s str))\n", "(def f ((x i64)) -> i64 (+ x 1))\n", "(def idf ((x i64)) -> i64 x)\n", "(def g ((x i64)) (+ x 1))\n", "(def dstr () (str (list (Some 5) (None) (make-pt 1 2))))\n", "(def dtag () (vec-ref (Some 5) 0))\n", "(def deq () (equal (Some 5) (Some 5)))\n", "(def dne () (equal (Some 5) (None)))\n", "(def dlen () (list (vec-len (Some 5)) (vec-len (None)) (vecp (Some 5))))\n", "(def dmatch () (match (Some 5) ((Some z) z) ((None) 0)))\n", "(def dmatch2 () (match (None) ((Some z) z) ((None) 0)))\n", "(def fovf () (f 1152921504606846975))\n", "(def fok () (f 5))\n", "(def fmin () (f -1152921504606846976))\n", "(def fnegovf () (idf -1152921504606846977))\n", "(def gnr () (g 1152921504606846975))\n", "(def praw () (pt-x (make-pt 1152921504606846976 1)))\n", "(def prawovf () (pt-x (make-pt 9223372036854775808 1)))\n", "(def mixovf () (mix-x (make-mix 1152921504606846976 \"a\")))\n", "(def mixwith () (mix-x (mix-with-x (make-mix 1 \"a\") 1152921504606846976)))\n", "(def ptwith () (pt-x (pt-with-x (make-pt 1 1) 9223372036854775807)))\n", "(def optovf () (match (Some 1152921504606846976) ((Some z) z) ((None) 0)))\n", "(def rdr () (eq (quote |\"|) (quote |\"|)))\n", "(data a_b (c))\n(data a (b_c))\n", "(def tce () (equal (c) (b_c)))\n(def isc (x) (match x ((c) 1) (_ 0)))\n(def tcm () (isc (b_c)))\n(def tcm2 () (isc (c)))\n", "(def fsl () (equal (fxshl 1 1152921504606846977) 2))\n(def fsl2 () (fxshl 1 1152921504606846977))\n", "(def fsr () (fxshr 8 1152921504606846977))\n(def fsn () (fxshl 1 -1152921504606846977))\n", "(def fsb () (if (fxshl 1 1152921504606846977) 7 8))\n(def fsnull () (null (fxshl 1 1152921504606846977)))\n", "(def _ (x) x)\n(def usc () (_ 7))\n", "(def mfall (x) (if (match x (1 10)) 100 200))\n", "(def mfallnull (x) (null (match x (1 10))))\n", "(def veclit (x) #((+ x 1) 2))\n");
        let pres = xal_parse_lisp(src);
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, _dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "Fid2", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let tab = xal_st_sound2_entries();
                let pos_path = concat(tmp_dir, "/sound2_pos.lean");
                let pos_lean = concat(lean_code, "\n-- TRUE statements (runtime-observed values), same tactic as the negatives\n", xal_join(xal_st_sound2_plain_lines(xal_st_sound2_plain()), "\n"), "\n", xal_join(xal_st_fid_pos_lines(tab), "\n"), "\n", "#print axioms pos_data_str\n#print axioms pos_i64_ret_ovf\n#print axioms pos2_data_match\n");
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(pos_lean, "sorry"))));
                let neg_prep = xal_st_fid_prep_neg(tmp_dir, "sound2", lean_code, xal_st_fid_neg_lines(tab));
                let neg_path = al_at(neg_prep, 0);
                let want = al_at(neg_prep, 1);
                write_file(pos_path, pos_lean);
                vec![
                    sym("run"),
                    vec![vec!["sound2_pos", pos_path], vec!["sound2_neg", neg_path]],
                    vec![pos_path, neg_path, want, no_sorry_src]
                ]
            }
        }
    }
}

/// Evaluates the Lean kernel results for the soundness2 positive proofs and paired negative refutations.
// !caps: (!io !exec)
pub fn xal_st_finish_soundness2(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("soundness-data-i64-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("soundness-data-i64-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let pos_path = al_at(st, 0);
        let neg_path = al_at(st, 1);
        let want = al_at(st, 2);
        let no_sorry_src = al_at(st, 3);
        let px = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sound2_pos", pos_path, use_pre);
        let nx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sound2_neg", neg_path, use_pre);
        let nr = xal_st_fid_eval_neg(nx, want);
        let prc = nth(0, px);
        let pout = nth(1, px);
        let perr = nth(2, px);
        let no_sorry_ax = xal_st_no_sorry_ax_p(pout, perr);
        let no_warn = xal_st_no_warn_p(pout, perr);
        let pass = if (prc == 0) {
            if al_truthy(al_at(nr, 0)) {
                if al_truthy(no_sorry_src) {
                    (if al_truthy(no_sorry_ax) { no_warn } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report("soundness-data-i64-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 true runtime values proved; old false statements each refused: ", al_at(nr, 1))
        } else {
            concat("pos_rc=", prc.to_string(), " pos_err=", perr, " pos_out=", pout, " ", al_at(nr, 1))
        })
    }
}

/// Prepares offline `->>` rejection checks and a live Lean kernel test verifying `->>` expansion and `cond` semantics.
// !caps: !fs
pub fn xal_st_prep_thread(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let bad_ok = xal_st_all_rejected_p(vec![
        "(def b1 () (->>))",
        "(def b2 () (->> 1 42))",
        "(def b3 () (->> 1 quote))",
        "(def b4 () (->> 1 (let ((x 2)) x)))",
        "(def b5 () (->> 1 (->> 2)))",
        "(def b6 () (->> 1 (nil 2)))",
        "(def b7 () (->> 1 (42 2)))",
        "(def b8 () (->> 1 (+ 2) . 3))",
        "(def b9 () (->> 1 t))",
        "(def b10 (x) (case x ((1 . 2) 1) (else 0)))"
    ]);
    let imp_res = {
        let pr = xal_parse_lisp("(def b8 () (->> 1 (+ 2) . 3))");
        if al_truthy(head(pr)) {
            let (ok, msg, _d, _l) = xal_translate_program(tail(pr), "ImpTest");
            (if ok.is_none() { xal_str_contains_p(msg, "Malformed ->>") } else { None })
        } else {
            None
        }
    };
    let cq_ok = {
        let pr = xal_parse_lisp("(def cq (x) (case x (quote (->> 1 (+ 2))) (else 0)))");
        if al_truthy(head(pr)) {
            let (ok, _lc, _d, _l) = xal_translate_program(tail(pr), "CaseQuoteThread");
            (!ok.is_none())
        } else {
            None
        }
    };
    let src = concat("(module mt (export run)\n", "  (def add1 ((n i64)) -> i64 (+ n 1))\n", "  (def run ((n i64)) -> i64 (->> n add1 (* 2))))\n", "(import mt)\n", "(def sub-from ((a i64) (b i64)) -> i64 (- a b))\n", "(def pipe-test ((x i64)) -> i64\n", "  (->> (->> x (+ 2)) (sub-from 20) mt/run))\n", "(def pipe-id ((x i64)) -> i64 (->> x))\n", "(def cond-t ((x i64)) -> i64 (cond ((= x 1) 10) (t 20)))\n", "(def cond-shadow-else () (let ((else nil)) (cond (else 1) (t 2))))\n");
    let pres = xal_parse_lisp(src);
    if (bad_ok.is_none() || imp_res.is_none() || cq_ok.is_none() || head(pres).is_none()) {
        vec![
            sym("done"),
            None,
            (if bad_ok.is_none() { "malformed ->> accepted" } else { (if imp_res.is_none() { "improper ->> wrong error" } else { (if cq_ok.is_none() { "case-quote ->> expansion skipped" } else { tail(pres) }) }) })
        ]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "ThreadTest", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, lean_code]
        } else {
            let p = concat(tmp_dir, "/thread_test.lean");
            let full = concat(lean_code, "\ntheorem st_thread_eval : ThreadTest.pipe_test_typed 5 = 28 ∧ ThreadTest.pipe_id_typed 42 = 42 ∧ ThreadTest.mt_run_typed 3 = 8 ∧ ThreadTest.cond_t_typed 2 = 20 ∧ ThreadTest.cond_shadow_else = .int 2 := by decide\n", "#print axioms st_thread_eval\n");
            let no_sorry_src = (!(al_truthy(xal_str_contains_p(full, "sorry"))));
            write_file(p, full);
            vec![sym("run"), vec![vec!["thread_test", p]], vec![p, dcnt, no_sorry_src]]
        }
    }
}

/// Evaluates the Lean kernel result for the `->>` thread-last expansion self-test.
// !caps: (!io !exec)
pub fn xal_st_finish_thread(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("thread-last-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("thread-last-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let p = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let no_sorry_src = al_at(st, 2);
        let rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "thread_test", p, use_pre);
        let rc = nth(0, rx);
        let out = nth(1, rx);
        let err = nth(2, rx);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(no_sorry_src) {
                (if al_truthy(no_sorry_ax) { no_warn } else { None })
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report("thread-last-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 bad_rejected=8 defuns=", dcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " err=", err, " out=", out)
        })
    }
}

/// Unit self-test verifying Gabow SCC cycle detection on diamonds, mutual recursion, and self-recursion in both orders.
// !caps: !io
pub fn xal_st_callgraph_cycles() -> Val {
    let diamond = vec![vec![sym("root")], vec![sym("left")], vec![sym("right")], vec![sym("leaf")]];
    let cg = map_put(map_put(map_put(HashMap::new(), sym("root"), vec![sym("left"), sym("right")]), sym("left"), vec![sym("leaf")]), sym("right"), vec![sym("leaf")]);
    let mixed = xal_append_fast(diamond, vec![vec![sym("wrapper")], vec![sym("first")], vec![sym("second")], vec![sym("self")]]);
    let mixed_cg = map_put(map_put(map_put(map_put(cg, sym("wrapper"), vec![sym("first"), sym("leaf")]), sym("first"), vec![sym("second")]), sym("second"), vec![sym("first")]), sym("self"), vec![sym("self")]);
    let forward = xal_find_cycles(mixed, mixed_cg);
    let backward = xal_find_cycles(reverse(mixed), mixed_cg);
    let pass = (
        ((xal_find_cycles(diamond, cg)).len() == 0) &&
        (
            ((xal_find_cycles(reverse(diamond), cg)).len() == 0) &&
            (
                (forward.len() == 3) &&
                (
                    al_eq(forward.get(sym("first")), sym("mutual")) &&
                    (
                        al_eq(forward.get(sym("second")), sym("mutual")) &&
                        (
                            al_eq(forward.get(sym("self")), sym("self")) &&
                            (
                                forward.get(sym("wrapper")).is_none() &&
                                (
                                    forward.get(sym("leaf")).is_none() &&
                                    (
                                        (backward.len() == 3) &&
                                        (
                                            al_eq(backward.get(sym("first")), sym("mutual")) &&
                                            (
                                                al_eq(backward.get(sym("second")), sym("mutual")) &&
                                                (
                                                    al_eq(backward.get(sym("self")), sym("self")) &&
                                                    (backward.get(sym("wrapper")).is_none() && backward.get(sym("leaf")).is_none())
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    );
    xal_st_report("callgraph-cycles", pass, if al_truthy(pass) {
        "diamond, mutual and self recursion in both declaration orders"
    } else {
        "incorrect cycle membership"
    })
}

/// Regression suite covering R5 soundness fixes (match nil fallthrough, NaN equal/map guards, quoted #(...) vecs, and ->> parity).
// !caps: !io
pub fn xal_st_r5_soundness() -> Val {
    let src1 = "(def match-fall (x) (if (match x (1 10)) 100 200)) (def match-fall-null (x) (null (match x (1 10))))";
    let p1 = xal_parse_lisp(src1);
    let r1 = if al_truthy(head(p1)) {
        {
            let (ok, lc, _dc, _lc) = xal_translate_program(tail(p1), "R5M");
            if al_truthy(ok) {
                if (!(al_truthy(xal_str_contains_p(lc, "AVal.err \"match-failure\"")))) {
                    xal_str_contains_p(lc, "then (AVal.int 10) else AVal.nil")
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    };
    let src2 = concat("(def nan-eq-self () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z))) (equal nan nan)))\n", "(def nan-f32v-eq () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z)) (v (f32-vec-from-list (list nan)))) (equal v v)))\n");
    let p2 = xal_parse_lisp(src2);
    let r2 = if al_truthy(head(p2)) {
        {
            let (ok, lc, _dc, _lc) = xal_translate_program(tail(p2), "R5N");
            if al_truthy(ok) {
                if al_truthy(xal_str_contains_p(lc, "aF64IsNaN")) {
                    if al_truthy(xal_str_contains_p(lc, "aF32IsNaN")) {
                        if al_truthy(xal_str_contains_p(lc, "aHasNaN")) {
                            if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"equal-nan\"")) {
                                if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-get-nan\"")) {
                                    if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-put-nan\"")) {
                                        if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-has-nan\"")) {
                                            if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-del-nan\"")) {
                                                if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"assoc-nan\"")) {
                                                    xal_str_contains_p(lc, "aUnmodelled \"member-nan\"")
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
        }
    } else {
        None
    };
    let src3 = "(def vec-eval-test (x) #((+ x 1) 2)) (def vec-div0 () #((/ 1 0))) (def vec-impure () #((print 1)))";
    let p3 = xal_parse_lisp(src3);
    let r3 = if al_truthy(head(p3)) {
        {
            let (ok, lc, _dc, _lc) = xal_translate_program(tail(p3), "R5V");
            if al_truthy(ok) {
                if (!(al_truthy(xal_str_contains_p(lc, "aAdd __xal_var_x")))) {
                    xal_str_contains_p(lc, "(AVal.vec [(AVal.pair (AVal.sym \"+\") (AVal.pair (AVal.sym \"x\") (AVal.pair (AVal.int 1) AVal.nil))), (AVal.int 2)])")
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    };
    let r4 = xal_st_all_rejected_p(vec![
        "(def f (x) (->> x t))",
        "(def f (x) (->> x (defmacro a)))",
        "(def f (x) (->> x (quasiquote a)))"
    ]);
    let pass = if al_truthy(r1) {
        (if al_truthy(r2) { (if al_truthy(r3) { r4 } else { None }) } else { None })
    } else {
        None
    };
    xal_st_report("r5-soundness-regression", pass, if al_truthy(pass) {
        "R5-1 match nil fallthrough, R5-2 NaN equal aUnmodelled, R5-3 quoted #(...) vec, R4-13 ->> parity"
    } else {
        concat("r1=", (if al_truthy(r1) { "t" } else { "nil" }), " r2=", (if al_truthy(r2) { "t" } else { "nil" }), " r3=", (if al_truthy(r3) { "t" } else { "nil" }), " r4=", (if al_truthy(r4) { "t" } else { "nil" }))
    })
}

/// Verifies that every negative test snippet parses and fails translation with an error containing `needle`.
pub fn xal_st_all_rejected_with_p(srcs: Val, needle: Val) -> Val {
    if srcs.is_none() {
        true
    } else {
        xal_let_ok_nil(p(xal_parse_lisp(head(srcs)))(), {
            let (ok, msg, _dc, _lc) = xal_translate_program(p, "RejectTest");
            if (ok.is_none() && al_truthy(xal_str_contains_p(msg, needle))) {
                xal_st_all_rejected_with_p(tail(srcs), needle)
            } else {
                None
            }
        })
    }
}

/// Prepares offline Wave 2 negative checks and a live Lean 4.36.0 kernel suite for polymorphic defs, type aliases, and fn types.
// !caps: !fs
pub fn xal_st_prep_wave2(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let cyc_ok = xal_st_all_rejected_with_p(vec![
        "(type A A) (def f ((x i64)) -> i64 x)",
        "(type A (list A)) (def f ((x i64)) -> i64 x)",
        "(type A B) (type B A) (def f ((x i64)) -> i64 x)",
        "(type (F a) (list (F a))) (def f ((x i64)) -> i64 x)",
        "(type (A x) (B x)) (type (B y) (list (A y))) (def f ((x i64)) -> i64 x)",
        "(type A (fn (A) i64)) (def f ((x i64)) -> i64 x)",
        "(module M (type A B) (type B A) (def f ((x i64)) -> i64 x))"
    ], "Type error: cyclic type alias");
    let dos_ok = xal_st_all_rejected_with_p(vec!["(type (D0 x) (pair x x)) (type (D1 x) (D0 (D0 x))) (type (D2 x) (D1 (D1 x))) (type (D3 x) (D2 (D2 x))) (type (D4 x) (D3 (D3 x))) (type (D5 x) (D4 (D4 x))) (def f ((x (D5 i64))) -> i64 0)"], "Type error: type alias expansion limit exceeded");
    let terr_ok = xal_st_all_rejected_with_p(vec![
        "(type (Table v) (map str v)) (def f ((x Table)) -> i64 0)",
        "(type (Table v) (map str v)) (def f ((x (Table i64 str))) -> i64 0)",
        "(type (Table v) (map str v)) (def f ((x (Table))) -> i64 0)",
        "(type Score i64) (def f ((x (Score i64))) -> i64 0)",
        "(type Score i64) (def f ((x (Score))) -> i64 0)",
        "(type Score) (def f ((x i64)) -> i64 x)",
        "(type Score i64 str) (def f ((x i64)) -> i64 x)",
        "(type (Bad) i64) (def f ((x i64)) -> i64 x)",
        "(type (Bad a a) (pair a a)) (def f ((x i64)) -> i64 x)",
        "(type i64 str) (def f ((x i64)) -> i64 x)",
        "(type Foo i64) (type Foo str) (def f ((x i64)) -> i64 x)",
        "(type Foo i64) (struct Foo (x i64))",
        "(type Bad UnknownType) (def f ((x i64)) -> i64 x)",
        "(type BadNil nil) (def f ((x i64)) -> i64 x)",
        "(type BadT t) (def f ((x i64)) -> i64 x)",
        "(type BadWc _) (def f ((x i64)) -> i64 x)",
        "(def (bad) ((x i64)) -> i64 x)",
        "(def (bad a a) ((x a)) -> a x)",
        "(def (bad i64) ((x i64)) -> i64 x)",
        "(def (bad !a) ((x i64)) -> i64 x)",
        "(def (bad a/b) ((x i64)) -> i64 x)",
        "(def (bad 123) ((x i64)) -> i64 x)",
        "(def (bad a . b) ((x a)) -> a x)",
        "(module M (def (bad) ((x i64)) -> i64 x))"
    ], "Type error:");
    let leak_ok = xal_st_all_rejected_p(vec![
        "(def (id q) ((x q)) -> q x) (def leaked ((x q)) -> q x)",
        "(def (id q) ((x q)) -> q x) (def leaked-let ((x i64)) -> i64 (let (((y q) x)) y))",
        "(type (Table v) (map str v)) (def leaked-tp ((x v)) -> v x)",
        "(def bad-fn1 ((f (fn i64 i64))) -> i64 0)",
        "(def bad-fn2 ((f (fn (i64)))) -> i64 0)",
        "(module M (export f) (type Secret i64) (def f ((x Secret)) -> Secret x)) (import M :as m) (def leak ((x m/Secret)) -> i64 x)",
        "(def bad-nb1 ((v (!vec (!map str i64)))) -> i64 0)",
        "(def bad-nb2 ((v (vec (!vec i64)))) -> i64 0)",
        "(def bad-nb3 ((v (vec !vec))) -> i64 0)",
        "(def bad-nb4 ((v (map str !map))) -> i64 0)",
        "(def bad-nb5 ((v (!list i64))) -> i64 0)",
        "(def bad-arg-nil ((v (vec nil))) -> i64 0)",
        "(def bad-arg-t ((v (list t))) -> i64 0)",
        "(def bad-arg-wc ((v (pair i64 _))) -> i64 0)",
        "(def bad-fn-nil ((f (fn (nil) i64))) -> i64 0)",
        "(struct BadBang1 (v (!vec i64)))",
        "(struct BadBang2 (m (!map str i64)))",
        "(struct BadBang3 (v !vec))",
        "(type UV (!vec i64)) (struct BadBangAlias (v UV))",
        "(struct Foo (a i64)) (def (id Foo) ((x Foo)) -> Foo (ensures (= (Foo-a result) (Foo-a x))) x)",
        "(data Foo (MkFoo (a i64))) (def (id Foo) ((x Foo)) -> Foo (ensures (equal result x)) x)",
        "(data BadDataBang1 (Mk (v (!vec i64))))",
        "(data BadDataBang2 (Mk (v !vec)))",
        "(type UV (!vec i64)) (data BadDataBangAlias (Mk (v UV)))",
        "(def bad-ret1 () -> (list (Bogus)) nil)",
        "(def bad-ret2 () -> (vec (Bogus)) (vec))",
        "(def bad-ret3 () -> (vec (!vec i64)) (vec))",
        "(def bad-ret4 () -> (map (Bogus)) (map))",
        "(type UV (!vec i64)) (def bad-ret5 () -> (vec UV) (vec))",
        "(module M (def bad-ret-mod () -> (vec (Bogus)) (vec)))",
        "(struct (Box a) (v a)) (def bad-ret6 () -> (Box (Bogus)) (make-Box 1))",
        "(def bad-val0 () -> (values) 0)",
        "(def bad-st1 ((x (struct (list i64)))) -> i64 0)",
        "(module M (def bad-val0-m () -> (values) 0))",
        "(module M (def bad-st1-m ((x (struct (list i64)))) -> i64 0))",
        "(data (Opt a) (OEmpty) (OSome (v a))) (def (f b) ((x a)) -> b x)"
    ]);
    let src = concat("(type TopScore i64)\n", "(module TopRefMod\n", "  (export WrapTop make-WrapTop WrapTop-v get-top)\n", "  (struct WrapTop (v TopScore))\n", "  (def get-top ((w WrapTop)) -> TopScore (WrapTop-v w)))\n", "(module ResMod\n", "  (export mod-res-tp)\n", "  (def (mod-res-tp result) ((xs (list result))) -> (list result) xs))\n", "(module M\n", "  (export MScore MTable mswap mbump)\n", "  (type MScore i64)\n", "  (type (MTable v) (map str v))\n", "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n", "    (cons (cdr p) (car p)))\n", "  (def mbump ((s MScore (> s 0))) -> (MScore (> result 1))\n", "    (+ s 1)))\n", "(module N\n", "  (import M :as mm)\n", "  (export use-m MBox make-MBox MBox-v)\n", "  (struct MBox (v mm/MScore))\n", "  (def use-m ((s mm/MScore (> s 0))) -> (mm/MScore (> result 1))\n", "    (mm/mbump s)))\n", "(import M)\n", "(import N :only (use-m))\n", "(import TopRefMod :as tr)\n", "(import ResMod :as rm)\n", "(type Score i64)\n", "(type Env (map str i64))\n", "(type (Table v) (map str v))\n", "(type ScoreTable (Table Score))\n", "(type (Pair2 x) (pair x x))\n", "(type (Quad x) (Pair2 (Pair2 x)))\n", "(type Thunk (fn () Score))\n", "(type BinOp (fn (Score Score) Score))\n", "(struct Player (name str) (score Score) (bag (Table Score)))\n", "(struct SingleScore (val Score))\n", "(struct Hook (run (fn () i64)) (prio Score))\n", "(struct ShadowT (a i64))\n", "(data Outcome (Win (pts Score)) (Lose (env Env)))\n", "(data (WOpt a) (WNone) (WSome (v a)))\n", "(type (WWrap x) (WOpt x))\n", "(def (id a) ((x a)) -> a x)\n", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", "(def (id-let a) ((x a)) -> a (let (((tmp a) x)) tmp))\n", "(def- (local-second a b) ((x a) (y b)) -> b y)\n", "(defun (dup a) ((x a)) -> (pair a a) (cons x x))\n", "(defun-local (snd-pair a b) ((p (pair a b))) -> b (cdr p))\n", "(def (quad-id a) ((q (Quad a))) -> (Quad a) q)\n", "(def (id-res-tp result) ((xs (list result))) -> (list result) xs)\n", "(def (len-shadow ShadowT) ((xs (list ShadowT))) -> (i64 (>= result 0)) (length xs))\n", "(def wrap-wopt ((w (WWrap a))) -> (WWrap (WOpt a)) (WSome w))\n", "(def is-nonempty ((xs list)) -> bool (not (null xs)))\n", "(def list-ref-pred ((xs list)) -> (list (is-nonempty result))\n", "  (requires (not (null xs)))\n", "  xs)\n", "(def add-scores ((a Score (> a 0)) (b Score (> b 0))) -> (Score (> result 0))\n", "  (let (((s Score) (+ a b))) s))\n", "(def outcome-pts ((o Outcome)) -> Score\n", "  (match o ((Win p) p) ((Lose _) 0)))\n", "(def env-get ((e Env)) -> Score (get-or e \"hp\" 0))\n", "(def tbl-get ((tb ScoreTable)) -> Score (get-or tb \"k\" 0))\n", "(def use-unqual ((s MScore) (tb (MTable MScore))) -> MScore (+ s (get-or tb \"x\" 0)))\n", "(def keep-thunk ((f (fn () i64))) -> (fn () i64) f)\n", "(def keep-binop ((f (fn (i64 i64) i64)) (x i64)) -> i64 (+ x 1))\n", "(def keep-alias-fn ((f Thunk) (g BinOp)) -> (pair Thunk BinOp) (cons f g))\n", "(def (keep-poly-fn a b) ((f (fn (a b) a))) -> (fn (a b) a) f)\n", "(def dyn-binop ((f (fn (i64 i64) i64)) (a i64) (b i64)) -> i64 !dyn (funcall f a b))\n", "(law id-self (x) (id x) x)\n", "(law swap-involutive (x y) (swap (swap (cons x y))) (cons x y))\n", "(law id-let-self (x) (id-let x) x)\n", "(law dup-swap (x) (swap (dup x)) (dup x))\n", "(law mod-swap-invol (x y) (mswap (mswap (cons x y))) (cons x y))\n");
    let pres = xal_parse_lisp(src);
    if (cyc_ok.is_none() ||
        dos_ok.is_none() ||
        terr_ok.is_none() ||
        leak_ok.is_none() ||
        head(pres).is_none()) {
        vec![
            sym("done"),
            None,
            (if cyc_ok.is_none() { "cyclic type alias not rejected with expected error" } else { (if dos_ok.is_none() { "exponential type alias bomb not rejected with limit error" } else { (if terr_ok.is_none() { "arity mismatch or malformed header not rejected with Type error" } else { (if leak_ok.is_none() { "leaked type param, nested !, bad data !, bad ret, or malformed fn type not rejected" } else { tail(pres) }) }) }) })
        ]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "Wave2Test", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, lean_code]
        } else {
            let p = concat(tmp_dir, "/wave2_test.lean");
            let full = concat(lean_code, "\ntheorem st_wave2_eval :\n", "    Wave2Test.id (.int 7) = .int 7 ∧\n", "    Wave2Test.swap (.pair (.int 1) (.str \"a\")) = .pair (.str \"a\") (.int 1) ∧\n", "    Wave2Test.add_scores_typed 3 4 (by omega) (by omega) = 7 ∧\n", "    Wave2Test.outcome_pts_typed (Wave2Test.Outcome.win 99) = 99 ∧\n", "    Wave2Test.m_mbump_typed 41 (by omega) = 42 ∧\n", "    Wave2Test.n_use_m_typed 41 (by omega) = 42 ∧\n", "    Wave2Test.toprefmod_get_top_typed (Wave2Test.ToprefmodWraptop.mk 77) = 77 ∧\n", "    Wave2Test.len_shadow_typed [.int 1, .str \"b\"] = 2 ∧\n", "    Wave2Test.m_mswap (.pair (.int 2) (.int 3)) = .pair (.int 3) (.int 2) ∧\n", "    Wave2Test.keep_thunk (.int 5) = .int 5 ∧\n", "    Wave2Test.keep_binop (.int 0) (.int 9) = .int 10 := by decide\n", "#print axioms st_wave2_eval\n");
            let no_sorry_src = (!(al_truthy(xal_str_contains_p(full, "sorry"))));
            let has_specs = if al_truthy(xal_str_contains_p(lean_code, "theorem add_scores_spec")) {
                if al_truthy(xal_str_contains_p(lean_code, "theorem m_mbump_spec")) {
                    if al_truthy(xal_str_contains_p(lean_code, "theorem n_use_m_spec")) {
                        if al_truthy(xal_str_contains_p(lean_code, "theorem len_shadow_spec")) {
                            if al_truthy(xal_str_contains_p(lean_code, "def len_shadow_typed (__xal_var_xs : List AVal) : Int")) {
                                if al_truthy(xal_str_contains_p(lean_code, "theorem law_swap_involutive")) {
                                    xal_str_contains_p(lean_code, "theorem law_mod_swap_invol")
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
            write_file(p, full);
            vec![sym("run"), vec![vec!["wave2_test", p]], vec![p, dcnt, no_sorry_src, has_specs]]
        }
    }
}

/// Evaluates the Lean 4.36.0 kernel result for the Wave 2 Haskell-style typing parity self-test.
// !caps: (!io !exec)
pub fn xal_st_finish_wave2(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("wave2-typing-parity-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("wave2-typing-parity-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let p = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let no_sorry_src = al_at(st, 2);
        let has_specs = al_at(st, 3);
        let rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "wave2_test", p, use_pre);
        let rc = nth(0, rx);
        let out = nth(1, rx);
        let err = nth(2, rx);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(no_sorry_src) {
                if al_truthy(no_sorry_ax) {
                    (if al_truthy(no_warn) { has_specs } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report("wave2-typing-parity-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 warns=0 neg_rejected=68 defuns=", dcnt.to_string())
        } else {
            concat("rc=", rc.to_string(), " has_specs=", (if al_truthy(has_specs) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Types-audit (V-01..V-10) sound positives: payload/field arithmetic with validated ints, guarded boundaries, bool
/// truthiness, explicit-ctor matches, non-negative decreases, inductive binder capture, double-paren structs.
pub fn xal_st_ta_pos_src() -> Val {
    concat("(data (Opt a) (ONone) (OSome (val a)))\n", "(struct (Bx a) (val a))\n", "(data Lst (Empty) (Link (h i64) (tl Lst)))\n", "(data Tk (TNum (n i64)) (TStr (s str)))\n", "(data (Res ok err) (ROk (val ok)) (RErr (err err)))\n", "(struct Pt2 ((x i64) (y i64)))\n", "(type (Wrap a) (list a))\n", "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n", "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n", "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n", "(def opt-add ((o (Opt i64)) (k i64 (and (>= k 0) (< k 10)))) -> (i64 (>= result 0))\n", "  (match o ((ONone) k) ((OSome n) (if (< n 0) k (+ n k)))))\n", "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (Bx-val b))) (if (< x 1) 1 x)))\n", "(def str-len-ok2 ((s str)) -> (i64 (>= result 0)) (len s))\n", "(def bx-str-len ((b (Bx str))) -> (i64 (>= result 0)) (str-len-ok2 (Bx-val b)))\n", "(def b-truth ((b bool) (x i64 (and (>= x 0) (< x 1000)))) -> (i64 (>= result 0)) (if b x (+ x 1)))\n", "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (+ 1 (lst-len tl)))))\n", "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n", "(def res-or ((r (Res i64 str))) -> (i64 (>= result 0)) (match r ((ROk v) (if (< v 0) 0 v)) ((RErr _) 0)))\n", "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n", "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n", "(def pt2-x0 ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0)) (pt2-x p))\n", "(def wrap-id ((xs (Wrap i64))) -> (Wrap i64) xs)\n", "(data P2or (Pr2 (a i64) (b i64)))\n", "(data Qor (QA (x i64) (y i64)) (QC))\n", "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n", "(def or-guard-multi () -> (i64 (= result 2))\n", "  (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n", "(def or-guard-g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0)))\n", "(law or-guard-g-59 () (or-guard-g (list 5 9)) 0)\n", "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n")
}

/// Types-audit negatives refused at extraction: equal/eq and two-unvalidated arithmetic on payloads/fields/bools,
/// catch-all arms and `len` on unvalidated values, compiler-split refinements mentioning `result` (V-03), literal
/// patterns (F1) and struct patterns (F3) on unvalidated values.
pub fn xal_st_ta_extract_negs() -> Val {
    vec![
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
        "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match v (0 1) (_ 1)))))",
        "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
        "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
        "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
        "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
        "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
        "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 1)) (if (equal (Bx-val b) (Bx-val b)) 1 0))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome n) (if (= n n) 1 0))))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64)) (p (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome a) (match p ((ONone) 1) ((OSome b) (if (= (+ a b) (+ b a)) 1 0))))))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
        "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
        "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
        "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
        "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
        "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
        "(struct (Bx a) (val a)) (def f ((b (Bx str))) -> (i64 (>= result 0)) (len (Bx-val b)))",
        "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
        "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
        "(data (Result o e) (Ok (v o)) (Err (e e))) (data (Opt a) (ONone) (OSome (val a))) (def f ((x i64)) -> (Opt (Result i64 str)) (ONone))"
    ]
}

/// Negatives that extract but whose spec theorem the Lean kernel must refute: no fix61 range on payloads or generic
/// fields (V-02/V-05), decreases measures that are not provably non-negative on entry (V-06), a guarded `or` clause
/// retried per alternative (F2, typed and AVal/law models), and no integer identity on two unvalidated ints (F1).
pub fn xal_st_ta_kernel_negs() -> Val {
    vec![
        "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
        "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
        "(def g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0))) (law g-59 () (g (list 5 9)) 9)",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 0)) (match o ((ONone) 0) ((OSome n) (if (> n 1152921504606846975) 1 0))))",
        "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 0)) (if (> (Bx-val b) 1152921504606846975) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
        "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
        "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
        "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
    ]
}

/// Writes one Lean file per kernel negative -> (cons jobs keys); a key is nil when the source failed to extract
/// (the finish step requires every kernel negative to reach, and be refuted by, the kernel).
// !caps: !fs
pub fn xal_st_ta_prep_negs(srcs: Val, tmp_dir: Val, idx: Val, use_pre: Val, jobs: Val, keys: Val) -> Val {
    if srcs.is_none() {
        cons(reverse(jobs), reverse(keys))
    } else {
        let pr = xal_parse_lisp(head(srcs));
        if head(pr).is_none() {
            xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, jobs, cons(None, keys))
        } else {
            let (ok, code, _dc, _lc) = xal_translate_program_opts(tail(pr), concat("TaNeg", idx.to_string()), use_pre);
            if ok.is_none() {
                xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, jobs, cons(None, keys))
            } else {
                let key = concat("types_audit_neg", idx.to_string());
                let path = concat(tmp_dir, "/", key, ".lean");
                write_file(path, code);
                xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, cons(vec![key, path], jobs), cons(cons(key, path), keys))
            }
        }
    }
}

/// Did the kernel refute every kernel negative with a genuine proof failure (not a parse or elaboration error)?
// !caps: !exec
pub fn xal_st_ta_negs_refuted_p(lean_bin: Val, tmp_dir: Val, res_map: Val, keys: Val, use_pre: Val) -> Val {
    if keys.is_none() {
        true
    } else if head(keys).is_none() {
        None
    } else {
        let kp = head(keys);
        let rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, head(kp), tail(kp), use_pre);
        let all = concat(nth(1, rx), "\n", nth(2, rx));
        if (!(nth(0, rx) == 0)) {
            if al_truthy(xal_str_contains_p(all, "error")) {
                if al_truthy(xal_st_err_kinds_ok(all)) {
                    xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, tail(keys), use_pre)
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

/// Prepares the types-audit soundness suite: the positive Lean file, one file per kernel negative, and the
/// extraction-time rejection check.
// !caps: !fs
pub fn xal_st_prep_types_audit(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let ex_rej = xal_st_all_rejected_p(xal_st_ta_extract_negs());
        let pres = xal_parse_lisp(xal_st_ta_pos_src());
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "TypesAuditTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, concat("positive suite failed to extract: ", lean_code)]
            } else {
                let ppath = concat(tmp_dir, "/types_audit.lean");
                let has_specs = if al_truthy(xal_str_contains_p(lean_code, "theorem opt_clamp_spec")) {
                    if al_truthy(xal_str_contains_p(lean_code, "theorem nr_dec_spec")) {
                        if al_truthy(xal_str_contains_p(lean_code, "theorem down_spec")) {
                            if al_truthy(xal_str_contains_p(lean_code, "theorem res_or_spec")) {
                                if al_truthy(xal_str_contains_p(lean_code, "theorem pt2_x0_spec")) {
                                    if al_truthy(xal_str_contains_p(lean_code, "theorem or_guard_twin_spec")) {
                                        if al_truthy(xal_str_contains_p(lean_code, "theorem or_guard_multi_spec")) {
                                            if al_truthy(xal_str_contains_p(lean_code, "theorem law_or_guard_g_59")) {
                                                xal_str_contains_p(lean_code, "theorem opt_diff_spec")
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
                let no_sorry_src = (!(al_truthy(xal_str_contains_p(lean_code, "sorry"))));
                let nr = {
                    write_file(ppath, lean_code);
                    xal_st_ta_prep_negs(xal_st_ta_kernel_negs(), tmp_dir, 0, use_pre, None, None)
                };
                vec![
                    sym("run"),
                    cons(vec!["types_audit", ppath], head(nr)),
                    vec![ppath, dcnt, no_sorry_src, has_specs, ex_rej, tail(nr)]
                ]
            }
        }
    }
}

/// Checks the types-audit suite: positive specs kernel-proved without sorry, every extraction negative refused, and
/// every kernel negative refuted by the Lean kernel.
// !caps: (!io !exec)
pub fn xal_st_finish_types_audit(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("types-audit-v01-v10-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("types-audit-v01-v10-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let ppath = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let no_sorry_src = al_at(st, 2);
        let has_specs = al_at(st, 3);
        let ex_rej = al_at(st, 4);
        let nkeys = al_at(st, 5);
        let rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "types_audit", ppath, use_pre);
        let rc = nth(0, rx);
        let out = nth(1, rx);
        let err = nth(2, rx);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, nkeys, use_pre);
        let pass = if (rc == 0) {
            if al_truthy(no_sorry_src) {
                if al_truthy(no_sorry_ax) {
                    (if al_truthy(has_specs) { (if al_truthy(ex_rej) { kern_ok } else { None }) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report("types-audit-v01-v10-lean4", pass, if al_truthy(pass) {
            concat("exit=0 sorry=0 defuns=", dcnt.to_string(), " extract_rejected=", xal_proper_list_len(xal_st_ta_extract_negs()).to_string(), " kernel_refuted=", xal_proper_list_len(nkeys).to_string())
        } else {
            concat("rc=", rc.to_string(), " has_specs=", (if al_truthy(has_specs) { "t" } else { "nil" }), " extract_rejected=", (if al_truthy(ex_rej) { "t" } else { "nil" }), " kernel_refuted=", (if al_truthy(kern_ok) { "t" } else { "nil" }), " err=", err, " out=", out)
        })
    }
}

/// Runs all offline and Lean-kernel self-test suites sequentially using the precompiled AlienPrelude .olean (when Lean is present).
// !caps: (!io !fs !exec)
pub fn xal_run_self_test_serial(lean_bin: Val, tmp_dir: Val) -> Val {
    let pre_ok = (if lean_bin.is_none() { true } else { xal_st_build_prelude(lean_bin, tmp_dir, 4) });
    let use_pre = (if (!lean_bin.is_none()) { pre_ok } else { None });
    if (!al_truthy(pre_ok)) {
        None
    } else {
        let k1 = xal_st_purity_reject();
        let k2 = xal_st_finish_live(lean_bin, tmp_dir, xal_st_prep_live(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k3 = xal_st_finish_typed(lean_bin, tmp_dir, xal_st_prep_typed(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k4 = xal_st_finish_contracts(lean_bin, tmp_dir, xal_st_prep_contracts(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k5 = xal_st_finish_adt(lean_bin, tmp_dir, xal_st_prep_adt(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k6 = xal_st_finish_decreases(lean_bin, tmp_dir, xal_st_prep_decreases(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k7 = xal_st_finish_hardening(lean_bin, tmp_dir, xal_st_prep_hardening(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k8 = xal_st_finish_sprint234(lean_bin, tmp_dir, xal_st_prep_sprint234(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k9 = xal_st_finish_model_fidelity(lean_bin, tmp_dir, xal_st_prep_model_fidelity(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k10 = xal_st_reader_parity();
        let k11 = xal_st_bare_ctor_reject();
        let k12 = xal_st_finish_soundness2(lean_bin, tmp_dir, xal_st_prep_soundness2(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k13 = xal_st_finish_thread(lean_bin, tmp_dir, xal_st_prep_thread(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k14 = xal_st_r5_soundness();
        let k15 = xal_st_finish_wave2(lean_bin, tmp_dir, xal_st_prep_wave2(lean_bin, tmp_dir, use_pre), None, use_pre);
        let k16 = xal_st_finish_types_audit(lean_bin, tmp_dir, xal_st_prep_types_audit(lean_bin, tmp_dir, use_pre), None, use_pre);
        if al_truthy(xal_st_callgraph_cycles()) {
            if al_truthy(k1) {
                if al_truthy(k2) {
                    if al_truthy(k3) {
                        if al_truthy(k4) {
                            if al_truthy(k5) {
                                if al_truthy(k6) {
                                    if al_truthy(k7) {
                                        if al_truthy(k8) {
                                            if al_truthy(k9) {
                                                if al_truthy(k10) {
                                                    if al_truthy(k11) {
                                                        if al_truthy(k12) {
                                                            if al_truthy(k13) {
                                                                (if al_truthy(k14) { (if al_truthy(k15) { k16 } else { None }) } else { None })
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
    }
}

/// Precompiles AlienPrelude.olean once, prepares all Lean self-test files, verifies them concurrently via bounded-thread workers, and reports in order.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_self_test_parallel(lean_bin: Val, tmp_dir: Val, njobs: Val) -> Val {
    let pre_ok = xal_st_build_prelude(lean_bin, tmp_dir, 4);
    let wthreads = (if (njobs <= 4) { 2 } else { 1 });
    if (!al_truthy(pre_ok)) {
        None
    } else {
        let k1 = xal_st_purity_reject();
        let p2 = xal_st_prep_live(lean_bin, tmp_dir, true);
        let p3 = xal_st_prep_typed(lean_bin, tmp_dir, true);
        let p4 = xal_st_prep_contracts(lean_bin, tmp_dir, true);
        let p5 = xal_st_prep_adt(lean_bin, tmp_dir, true);
        let p6 = xal_st_prep_decreases(lean_bin, tmp_dir, true);
        let p7 = xal_st_prep_hardening(lean_bin, tmp_dir, true);
        let p8 = xal_st_prep_sprint234(lean_bin, tmp_dir, true);
        let p9 = xal_st_prep_model_fidelity(lean_bin, tmp_dir, true);
        let p12 = xal_st_prep_soundness2(lean_bin, tmp_dir, true);
        let p13 = xal_st_prep_thread(lean_bin, tmp_dir, true);
        let p15 = xal_st_prep_wave2(lean_bin, tmp_dir, true);
        let p16 = xal_st_prep_types_audit(lean_bin, tmp_dir, true);
        let all_jobs = xal_st_collect_jobs(vec![p8, p15, p9, p12, p3, p4, p7, p16, p6, p2, p5, p13], None);
        let res_map = xal_st_run_lean_pool(lean_bin, tmp_dir, all_jobs, njobs, wthreads, true);
        let k2 = xal_st_finish_live(lean_bin, tmp_dir, p2, res_map, true);
        let k3 = xal_st_finish_typed(lean_bin, tmp_dir, p3, res_map, true);
        let k4 = xal_st_finish_contracts(lean_bin, tmp_dir, p4, res_map, true);
        let k5 = xal_st_finish_adt(lean_bin, tmp_dir, p5, res_map, true);
        let k6 = xal_st_finish_decreases(lean_bin, tmp_dir, p6, res_map, true);
        let k7 = xal_st_finish_hardening(lean_bin, tmp_dir, p7, res_map, true);
        let k8 = xal_st_finish_sprint234(lean_bin, tmp_dir, p8, res_map, true);
        let k9 = xal_st_finish_model_fidelity(lean_bin, tmp_dir, p9, res_map, true);
        let k10 = xal_st_reader_parity();
        let k11 = xal_st_bare_ctor_reject();
        let k12 = xal_st_finish_soundness2(lean_bin, tmp_dir, p12, res_map, true);
        let k13 = xal_st_finish_thread(lean_bin, tmp_dir, p13, res_map, true);
        let k14 = xal_st_r5_soundness();
        let k15 = xal_st_finish_wave2(lean_bin, tmp_dir, p15, res_map, true);
        let k16 = xal_st_finish_types_audit(lean_bin, tmp_dir, p16, res_map, true);
        if al_truthy(xal_st_callgraph_cycles()) {
            if al_truthy(k1) {
                if al_truthy(k2) {
                    if al_truthy(k3) {
                        if al_truthy(k4) {
                            if al_truthy(k5) {
                                if al_truthy(k6) {
                                    if al_truthy(k7) {
                                        if al_truthy(k8) {
                                            if al_truthy(k9) {
                                                if al_truthy(k10) {
                                                    if al_truthy(k11) {
                                                        if al_truthy(k12) {
                                                            if al_truthy(k13) {
                                                                (if al_truthy(k14) { (if al_truthy(k15) { k16 } else { None }) } else { None })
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
    }
}

/// Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_self_test_in(opts: HashMap<String, Val>, tmp_dir: String) -> i64 {
    let t0 = sys_time_ns();
    let lean_bin = xal_resolve_lean(al_map_get_or(opts, "lean", None));
    let njobs = al_map_get_or(opts, "jobs", 6);
    let all_ok = if (lean_bin.is_none() || (njobs <= 1)) {
        xal_run_self_test_serial(lean_bin, tmp_dir)
    } else {
        xal_run_self_test_parallel(lean_bin, tmp_dir, njobs)
    };
    let ms = xal_format_ms((sys_time_ns() - t0));
    print(
        concat("SELF-TEST ", if al_truthy(all_ok) {
            if lean_bin.is_none() {
                "PASSED WITH 12 SKIPPED CHECKS (lean not found)"
            } else {
                "ALL PASSED"
            }
        } else {
            "FAILED"
        }, " in ", ms, " ms", if lean_bin.is_none() {
            " (12 lean-dependent checks SKIPPED: lean not found; they are NOT counted as PASS)"
        } else {
            ""
        })
    );
    if al_truthy(all_ok) {
        0
    } else {
        1
    }
}

/// Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_self_test(opts: Val) -> Val {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-lean-test.XXXXXXXX"
        ],
        ""
    );
    let tmp_dir = xal_trim_right(nth(1, ex));
    if ((!(head(ex) == 0)) || (tmp_dir.len() == 0)) {
        xal_err("could not create private Lean self-test directory")
    } else {
        let result = xa_try(
            (|| {
                xal_run_self_test_in(opts, tmp_dir)
            })
        );
        let cleanup = sys_exec(vec!["/usr/bin/rm", "-rf", "--", tmp_dir], "");
        if (!(head(cleanup) == 0)) {
            xal_err("could not remove private Lean self-test directory")
        } else if al_eq(al_at(result, 0), sym("ok")) {
            al_at(result, 1)
        } else {
            xal_err(concat("Lean self-test failed: ", format_sexp(al_at(result, 1))))
        }
    }
}

/// Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0.
// !caps: !io
pub fn xal_print_help() -> Val {
    print("Alien -> Lean 4 Mechanized Pure AST Extractor");
    print("");
    print("Usage: alien-lean [options]");
    print("  --file <in.aln>      Input pure Alien source file to translate");
    print("  --out <out.lean>     Output Lean 4 file path (default: stdout)");
    print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)");
    print("  --lean <path>        Explicit lean4 binary path for --self-test");
    print("  --jobs <N>           Parallel lean workers for --self-test (1..16, default: 6)");
    print("  --stats              Print LEAN stats line");
    print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)");
    print("  --help, -h           Show this help message");
    0
}

/// Builds the default CLI options map (`module="AlienExtracted"`, `jobs=6`).
pub fn xal_default_opts() -> HashMap<String, Val> {
    map_put(map_put(HashMap::new(), "module", "AlienExtracted"), "jobs", 6)
}

/// Consumes a required string argument following a CLI flag and resumes argument parsing.
pub fn xal_take_str(flag: String, rest: XalStrList, opts: HashMap<String, Val>, key: String) -> XalResPair {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xal_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
pub fn xal_parse_jobs_str(s: String) -> Val {
    let n = s.len();
    if ((n == 0) || (!(al_truthy(xal_all_digits(s, 0, n))))) {
        None
    } else {
        let v = (s as i64);
        if ((v >= 1) && (v <= 16)) {
            al_wrap((0 + v))
        } else {
            None
        }
    }
}

/// Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values.
pub fn xal_take_jobs(rest: XalStrList, opts: HashMap<String, Val>) -> XalResPair {
    if rest.is_none() {
        cons(None, cons("missing value for --jobs", 2))
    } else {
        let v = xal_parse_jobs_str(head(rest));
        if v.is_none() {
            cons(None, cons(concat("invalid --jobs value (expected integer 1..16): ", head(rest)), 2))
        } else {
            xal_parse_args_loop(tail(rest), map_put(opts, "jobs", v))
        }
    }
}

/// Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic.
pub fn xal_parse_args_loop(args: XalStrList, opts: HashMap<String, Val>) -> XalResPair {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xal_parse_args_loop(rest, map_put(opts, "help", true))
        } else if (a == "--file") {
            xal_take_str(a, rest, opts, "file")
        } else if (a == "--out") {
            xal_take_str(a, rest, opts, "out")
        } else if (a == "--module") {
            xal_take_str(a, rest, opts, "module")
        } else if (a == "--lean") {
            xal_take_str(a, rest, opts, "lean")
        } else if (a == "--jobs") {
            xal_take_jobs(rest, opts)
        } else if (a == "--stats") {
            xal_parse_args_loop(rest, map_put(opts, "stats", true))
        } else if (a == "--self-test") {
            xal_parse_args_loop(rest, map_put(opts, "self-test", true))
        } else if (a == "--") {
            cons(true, opts)
        } else {
            cons(None, concat("unknown argument: ", a))
        }
    }
}

/// Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`.
pub fn xal_format_stats(dcnt: Val, pure_ok: Val, lcnt: Val, ms: Val) -> Val {
    concat("LEAN defuns=", dcnt.to_string(), " pure_ok=", (if al_truthy(pure_ok) { "t" } else { "nil" }), " lean_lines=", lcnt.to_string(), " ms=", ms.to_string())
}

/// Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
// !caps: (!io !fs)
pub fn xal_run_extract_file(opts: HashMap<String, Val>) -> i64 {
    let in_path = al_map_get_or(opts, "file", None);
    if in_path.is_none() {
        xal_err("missing --file <in.aln> (or pass --self-test / --help)")
    } else if (!al_truthy(xal_regular_file_p(in_path))) {
        xal_err(concat("input file not found: ", in_path))
    } else {
        let t0 = sys_time_ns();
        let pres = xal_parse_lisp_guarded(read_file(in_path));
        if head(pres).is_none() {
            xal_err(concat("parse error in ", in_path, ": ", tail(pres)))
        } else {
            let mod_name = al_map_get_or(opts, "module", "AlienExtracted");
            let out_path = al_map_get_or(opts, "out", None);
            let want_stats = al_map_get_or(opts, "stats", None);
            let (ok, res, dcnt, lcnt) = xal_translate_program(tail(pres), mod_name);
            if ok.is_none() {
                xal_err(res)
            } else {
                let ms = xal_ms_since(t0);
                let st_line = xal_format_stats(dcnt, true, lcnt, ms);
                if (!out_path.is_none()) {
                    write_file(out_path, res);
                    if al_truthy(want_stats) {
                        print(st_line);
                    }
                } else {
                    xal_write_stdout(res);
                    if al_truthy(want_stats) {
                        xal_write_stderr(concat(st_line, "\n"));
                    }
                }
                0
            }
        }
    }
}

/// Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, and single-file Lean 4 extraction.
// !caps: (!io !fs !exec !actors !try)
pub fn xa_cli_main() -> Val {
    let argv = sys_argv();
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xal_err("no arguments given (use --help for usage)")
    } else {
        let pres = xal_parse_args_loop(args, xal_default_opts());
        if head(pres).is_none() {
            if pairp(tail(pres)) {
                xal_err_code(head(tail(pres)), tail(tail(pres)))
            } else {
                xal_err(tail(pres))
            }
        } else {
            let opts = tail(pres);
            if al_truthy(opts.get("help")) {
                xal_print_help()
            } else if al_truthy(opts.get("self-test")) {
                xal_run_self_test(opts)
            } else {
                xal_run_extract_file(opts)
            }
        }
    }
}

