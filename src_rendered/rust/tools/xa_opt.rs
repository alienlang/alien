// [Alien pure view (rust) | 674 fns, 0 structs | 69 effectful]
// effects: sys-exec=26
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Hygienic Result short-circuiting binders for (cons t val) / (cons nil err).
// macro
pub fn xao_let_ok(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if body.is_none() {
            None
        } else if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], sym("res#"), vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xao-let-ok"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Hygienic Result short-circuiting binder that invokes a custom error handler on failure.
// macro
pub fn xao_let_ok_or(err_fn: Val, bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if body.is_none() {
            None
        } else if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], vec![err_fn, vec![sym("cdr"), sym("res#")]], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xao-let-ok-or"), err_fn, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Checked fixnum binary constant-folding helper (single-eval, zero capture).
// macro
pub fn xao_fold_fx_bin(op: Val, a: Val, b: Val) -> Val {
    vec![sym("let"), vec![vec![sym("a#"), a], vec![sym("b#"), b]], vec![sym("if"), vec![sym("and"), vec![sym("xao-fixnum-fits"), sym("a#")], vec![sym("xao-fixnum-fits"), sym("b#")]], vec![sym("xao-fold-fixnum-result"), vec![op, sym("a#"), sym("b#")]], vec![sym("cons"), None, None]]]
}

/// Concise law builder: quotes name, vars, lhs, rhs, fwd-pure, bwd-pure.
// macro
pub fn xao_def_law(name: Val, is_bidi: Val, vars: Val, lhs: Val, rhs: Val, opts: Val) -> Val {
    let fp = al_list_head_or(opts, None);
    let bp = (if (pairp(opts) && pairp(tail(opts))) { head(tail(opts)) } else { None });
    let fr = if (pairp(opts) && pairp(tail(opts)) && pairp(tail(tail(opts)))) {
        nth(2, opts)
    } else {
        None
    };
    let br = if (pairp(opts) && pairp(tail(opts)) && pairp(tail(tail(opts))) && pairp(tail(tail(tail(opts))))) {
        nth(3, opts)
    } else {
        None
    };
    vec![sym("xao-make-law-ex"), vec![sym("quote"), name], is_bidi, vec![sym("quote"), vars], vec![sym("quote"), lhs], vec![sym("quote"), rhs], vec![sym("quote"), fp], vec![sym("quote"), bp], fr, br]
}

/// Eager self-test runner (runs every form without short-circuiting) + kept check.
// macro
pub fn xao_all_pass(forms: Val) -> Val {
    if forms.is_none() {
        vec![sym("not"), None]
    } else if tail(forms).is_none() {
        head(forms)
    } else {
        vec![sym("let"), vec![vec![sym("ok#"), head(forms)], vec![sym("rest#"), vec![sym("xao-all-pass"), unquote_splicing(tail(forms))]]], vec![sym("and"), sym("ok#"), sym("rest#")]]
    }
}

/// Self-test helper asserting that an expression survives optimization unchanged.
// macro
pub fn xao_st_kept(name: Val, expr: Val, laws: Val) -> Val {
    vec![sym("let"), vec![vec![sym("e#"), expr]], vec![sym("xao-st-check-opt"), name, sym("e#"), sym("e#"), laws]]
}

/// Discovered pure macro (via alien-fmt --discover-macros)
/// Check that a form is a proper list of an exact length.
// macro
pub fn xao_list_len_eq(xs: Val, n: Val) -> Val {
    vec![sym("fx="), vec![sym("xao-proper-list-len"), xs], n]
}

/// List of strings.
pub type XaoStrList = Vec<String>;

/// List of symbols.
pub type XaoSymList = Vec<Symbol>;

/// List of integer e-node / e-class IDs.
pub type XaoIntList = Vec<i64>;

/// List of rewrite guard requirements ((var . kind) pairs).
pub type XaoReqList = Vec<(Symbol, Symbol)>;

/// Set of string keys (type parameter scopes, seen theorem/binder names, visited module paths).
pub type XaoStrSet = HashMap<String, bool>;

/// Unique linear builder for string sets.
pub type XaoUniqStrSet = HashMap<String, bool>;

/// Set of symbol keys (built-in law names, relevant ops, impure functions, macro names).
pub type XaoSymSet = HashMap<Symbol, bool>;

/// Unique linear builder for symbol sets.
pub type XaoUniqSymSet = HashMap<Symbol, bool>;

/// Lexical/top-level shadow set: key present means the name is not the builtin; value `t` marks a genuine value
/// binding, `'type` a struct/ADT type name that names no runtime value (referencing it traps).
pub type XaoShadowSet = HashMap<Val, Val>;

/// Unique linear builder for lexical/top-level shadow sets (same `t` vs `'type` value convention).
pub type XaoUniqShadowSet = HashMap<Val, Val>;

/// Set of integer node/class IDs (reduced markers, visited extraction classes).
pub type XaoIntSet = HashMap<i64, bool>;

/// Unique linear builder for integer ID sets.
pub type XaoUniqIntSet = HashMap<i64, bool>;

/// Union-find parent table mapping e-node/e-class IDs to parent IDs.
pub type XaoIntMap = HashMap<i64, i64>;

/// Unique linear builder for union-find parent tables.
pub type XaoUniqIntMap = HashMap<i64, i64>;

/// Substitution environment mapping pattern variable symbols to e-class/e-node IDs.
pub type XaoSymIntMap = HashMap<Symbol, i64>;

/// Unique linear builder for pattern-variable-to-ID environments.
pub type XaoUniqSymIntMap = HashMap<Symbol, i64>;

/// Symbol-keyed map to strings (Lean 4 certificate variable-to-term environment).
pub type XaoSymStrMap = HashMap<Symbol, String>;

/// Symbol-keyed map to arbitrary values (known int/fix/list var info, sexp substitution envs, pred envs).
pub type XaoSymAnyMap = HashMap<Symbol, Val>;

/// Name-indexed map of compiled rewrite law vectors.
pub type XaoLawMap = HashMap<Symbol, Vec<Val>>;

/// Unique linear builder for name-indexed law maps.
pub type XaoUniqLawMap = HashMap<Symbol, Vec<Val>>;

/// E-graph raw node table mapping e-node IDs to node-data vectors.
pub type XaoRawTable = HashMap<i64, Vec<Val>>;

/// E-graph hash-cons table mapping canonical e-nodes to canonical e-node IDs.
pub type XaoHconsMap = HashMap<Val, i64>;

/// Unique linear builder for e-graph hash-cons tables.
pub type XaoUniqHconsMap = HashMap<Val, i64>;

/// E-graph class membership table mapping root class IDs to member node ID lists.
pub type XaoClassMap = HashMap<i64, XaoIntList>;

/// Unique linear builder for e-graph class membership tables.
pub type XaoUniqClassMap = HashMap<i64, XaoIntList>;

/// Operator index mapping operator symbols to lists of canonical e-node IDs.
pub type XaoOpnidsMap = HashMap<Symbol, XaoIntList>;

/// Unique linear builder for operator-to-node-ID indices.
pub type XaoUniqOpnidsMap = HashMap<Symbol, XaoIntList>;

/// Operator index mapping operator symbols to lists of directed rewrite rule vectors.
pub type XaoOpRulesMap = HashMap<Symbol, Vec<Vec<Val>>>;

/// Sparse extraction costs for graphs too large for the packed table.
pub type XaoSparseCosts = HashMap<i64, (i64, i64)>;

/// Unique builder preserves the same cost and node tie-breaks beyond the packed capacity.
pub type XaoUniqSparseCosts = HashMap<i64, (i64, i64)>;

/// Proof-graph adjacency table mapping e-node IDs to incident edge records.
pub type XaoAdjMap = HashMap<i64, Vec<Vec<Val>>>;

/// Unique linear builder for proof-graph adjacency tables.
pub type XaoUniqAdjMap = HashMap<i64, Vec<Vec<Val>>>;

/// BFS parent table mapping visited e-node IDs to (parent-nid . (fwd-p . edge)) records.
pub type XaoBfsParMap = HashMap<i64, (i64, (bool, Vec<Val>))>;

/// Unique linear builder for BFS parent tables.
pub type XaoUniqBfsParMap = HashMap<i64, (i64, (bool, Vec<Val>))>;

/// Module export table mapping lowercased module names to exported shadow symbol sets.
pub type XaoModExports = HashMap<String, XaoShadowSet>;

/// CLI options map keyed by option name strings.
pub type XaoOptsMap = HashMap<String, Val>;

/// Write text to stdout without duplicating a trailing newline.
// !caps: !io
pub fn xao_write_stdout(s: String) -> Val {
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
// !caps: (!io !fs)
pub fn xao_write_stderr(s: String) -> Val {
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
        xao_write_stdout(s)
    }
}

/// Report a fatal xa_opt CLI error to stderr and return exit code 1.
// !caps: (!io !fs)
pub fn xao_err(msg: String) -> i64 {
    xao_write_stderr(concat("xa_opt: error: ", msg, "\n"));
    1
}

/// Tail-recursively prepend reversed list elements onto a tail (proper list or dotted atom) without stack growth.
pub fn xao_rev_append(rxs: Val, tail_2: Val) -> Val {
    if rxs.is_none() {
        tail_2
    } else {
        xao_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Concatenate two proper lists in O(n) via tail-recursive reverse-append.
pub fn xao_append_fast<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xao_rev_append(reverse(xs), ys)
}

/// Check that a value is a proper list whose every element satisfies a checked predicate.
pub fn xao_proper_list_all_p(xs: Val, pred: impl Fn(Val) -> bool) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(pred(head(xs)))) {
        xao_proper_list_all_p(tail(xs), pred)
    } else {
        None
    }
}

/// Tail-recursive proper-list length counter returning -1 on dotted lists.
pub fn xao_proper_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xao_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Return the length of a proper list, or -1 if the value is improper/dotted.
pub fn xao_proper_list_len(xs: Val) -> i64 {
    xao_proper_list_len_loop(xs, 0)
}

/// Return true if a value is a non-nil symbol.
pub fn xao_non_nil_sym_p(x: Val) -> bool {
    (symbolp(x) && (!x.is_none()))
}

/// Verify that every element of a proper list is a symbol (used for law variable lists).
pub fn xao_all_symbols_p(xs: Val) -> bool {
    xao_proper_list_all_p(xs, symbolp)
}

/// Verify that every element of a proper list is a non-nil symbol (for function and type parameter headers).
pub fn xao_all_non_nil_syms_p(xs: Val) -> bool {
    xao_proper_list_all_p(xs, xao_non_nil_sym_p)
}

/// Return true if a symbol is a valid effect parameter (!e, not a builtin cap, !pure, or unique base).
pub fn xao_eparam_sym_p(x: Val) -> bool {
    if al_truthy(xao_non_nil_sym_p(x)) {
        {
            let raw = x.to_string();
            if (raw.len() > 1) {
                if (al_at(raw, 0) == 33) {
                    {
                        let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                        (
                            (!al_truthy(xao_cap_name_valid_p(low))) &&
                            ((!(low == "pure")) && (!al_truthy(xao_type_fbip_base_p(low))))
                        )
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

/// Validate generic type and effect parameter symbols in a function header, rejecting empty, duplicate, and invalid ! names.
pub fn xao_fn_hdr_params_valid_loop(xs: Val, seen: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else {
        let p = head(xs);
        if (!al_truthy(xao_non_nil_sym_p(p))) {
            None
        } else {
            let low = string_downcase(p.to_string());
            if (low.len() == 0) {
                None
            } else if seen.contains_key(low) {
                None
            } else if ((al_at(low, 0) == 33) && (!al_truthy(xao_eparam_sym_p(p)))) {
                None
            } else {
                xao_fn_hdr_params_valid_loop(tail(xs), map_put(seen, low, true))
            }
        }
    }
}

/// Tail-recursively extract either value type params (want-eff=nil) or effect params (want-eff=t) from a header tail.
pub fn xao_fn_hdr_filter_params_loop(xs: Val, want_eff: bool, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let p = head(xs);
        let is_eff = xao_sym_bang_p(p);
        xao_fn_hdr_filter_params_loop(tail(xs), want_eff, (if al_eq(is_eff, want_eff) { cons(p, acc) } else { acc }))
    }
}

/// Validate a def/def-/defun/defun-local header: a non-empty symbol or (name p1 ...) of unique type/effect params.
pub fn xao_fn_hdr_valid_p(hdr: Val) -> Val {
    if (al_truthy(xao_non_nil_sym_p(hdr)) && (hdr.to_string().len() > 0)) {
        true
    } else if (pairp(hdr) &&
        al_truthy(xao_proper_list_p(hdr)) &&
        al_truthy(xao_non_nil_sym_p(head(hdr))) &&
        (head(hdr).to_string().len() > 0) &&
        pairp(tail(hdr)) &&
        al_truthy(xao_fn_hdr_params_valid_loop(tail(hdr), HashMap::new()))) {
        true
    } else {
        None
    }
}

/// Extract the function name symbol from a plain or parameterized (name p1 ...) function header, or nil if invalid.
pub fn xao_fn_hdr_name(hdr: Val) -> Val {
    if al_truthy(xao_fn_hdr_valid_p(hdr)) {
        if pairp(hdr) {
            head(hdr)
        } else {
            hdr
        }
    } else {
        None
    }
}

/// Extract value type parameters (excluding !e effect params) from a parameterized function header, or nil.
pub fn xao_fn_hdr_tparams(hdr: Val) -> Val {
    if (pairp(hdr) && al_truthy(xao_fn_hdr_valid_p(hdr))) {
        xao_fn_hdr_filter_params_loop(tail(hdr), None, None)
    } else {
        None
    }
}

/// Extract !e effect parameters from a parameterized function header, or nil.
pub fn xao_fn_hdr_eparams(hdr: Val) -> Val {
    if (pairp(hdr) && al_truthy(xao_fn_hdr_valid_p(hdr))) {
        xao_fn_hdr_filter_params_loop(tail(hdr), true, None)
    } else {
        None
    }
}

/// Prepend an element onto a list only if not already present (preserving membership uniqueness).
pub fn xao_add_uniq_elem<A>(x: A, xs: Vec<A>) -> Vec<A> {
    if al_truthy(member(x, xs)) {
        xs
    } else {
        cons(x, xs)
    }
}

/// Prepend a symbol onto a list only if not already present.
pub fn xao_add_uniq_sym(s: Symbol, xs: XaoSymList) -> XaoSymList {
    xao_add_uniq_elem(s, xs)
}

/// Check whether an integer falls within Alien's signed 61-bit tagged fixnum range.
pub fn xao_fixnum_fits(n: Val) -> Val {
    (numberp(n) && ((n >= -1152921504606846976) && (n <= 1152921504606846975)))
}

/// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// !caps: !io
pub fn xao_ms_since(t0: Val) -> Val {
    let dt = (sys_time_ns() - t0);
    if (dt < 0) {
        0
    } else {
        al_div(dt, 1000000)
    }
}

/// Format a nanosecond duration as milliseconds with one decimal place.
pub fn xao_format_ms(dt_ns: Val) -> Val {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Accumulate an unsigned decimal integer from ASCII digit bytes, returning nil on invalid bytes.
pub fn xao_parse_uint_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xao_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        } else {
            None
        }
    }
}

/// Parse a non-empty unsigned decimal string for CLI integer flags (--iters, --node-cap).
pub fn xao_parse_uint(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        xao_parse_uint_loop(s, 0, n, 0)
    }
}

/// Find the index of the final '/' byte in a path string, or -1 if none.
pub fn xao_last_slash(s: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xao_last_slash(s, al_wrap((i - 1)))
    }
}

/// Return the parent directory of a file path (used to locate sibling imported modules).
pub fn xao_dirname(path: Val) -> Val {
    let n = path.len();
    let idx = xao_last_slash(path, al_wrap((n - 1)));
    if (idx < 0) {
        "."
    } else if (idx == 0) {
        "/"
    } else {
        (&path[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Join a directory path and filename with a single slash separator.
pub fn xao_path_join(dir: Val, name: Val) -> Val {
    let n = dir.len();
    if (n == 0) {
        name
    } else if (al_at(dir, -1) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Return true if path exists and is not a directory according to sys-stat.
// !caps: !fs-ro
pub fn xao_regular_file_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && (!(al_truthy(nth(3, st)))))
}

/// Stat a path safely under xa-try, returning #(ok stat) on success or #(err msg) on I/O errors (EACCES/ELOOP).
// !caps: (!fs-ro !try)
pub fn xao_try_stat(path: String) -> Val {
    xa_try(
        (|| {
            sys_stat(path)
        })
    )
}

/// Probe whether path is an existing regular file, returning t, nil, or 'err on a stat I/O failure.
// !caps: (!fs-ro !try)
pub fn xao_mod_file_probe(path: String) -> Val {
    let r = xao_try_stat(path);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        sym("err")
    } else {
        let st = al_at(r, 1);
        ((!st.is_none()) && ((nth(2, st) & 61440) == 32768))
    }
}

/// Return true if path exists and is a regular file (S_IFREG) according to sys-stat.
// !caps: (!fs-ro !try)
pub fn xao_mod_file_p(path: String) -> bool {
    al_eq(xao_mod_file_probe(path), true)
}

/// Return true if path exists and is a directory according to sys-stat, failing closed on stat I/O errors.
// !caps: (!fs-ro !try)
pub fn xao_dir_p(path: String) -> bool {
    let r = xao_try_stat(path);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let st = al_at(r, 1);
        ((!st.is_none()) && (!(nth(3, st)).is_none()))
    }
}

/// Byte-scan loop checking for ASCII control bytes (< 32 or 127) in CLI paths.
pub fn xao_has_bad_path_ctrl_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if ((c < 32) || (c == 127)) {
            true
        } else {
            xao_has_bad_path_ctrl_loop(s, al_wrap((i + 1)), n)
        }
    }
}

/// Return true if a CLI path contains ASCII control bytes.
pub fn xao_has_bad_path_ctrl_p(s: String) -> bool {
    xao_has_bad_path_ctrl_loop(s, 0, s.len())
}

/// Validate every --lib-dir entry is non-empty, control-char-free, and an existing directory; return nil or an error message.
// !caps: (!fs-ro !try)
pub fn xao_validate_lib_dirs(dirs: XaoStrList) -> Val {
    if dirs.is_none() {
        None
    } else {
        let ld = head(dirs);
        if ((ld.len() == 0) || al_truthy(xao_has_bad_path_ctrl_p(ld))) {
            concat("--lib-dir is invalid: ", ld)
        } else if (!al_truthy(xao_dir_p(ld))) {
            concat("--lib-dir is not an existing directory: ", ld)
        } else {
            xao_validate_lib_dirs(tail(dirs))
        }
    }
}

/// Return true if path is a regular file with at least one execute permission bit set.
// !caps: !fs-ro
pub fn xao_executable_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
}

/// Push vector elements in reverse index order onto an explicit traversal stack.
pub fn xao_push_vec_elems<A>(v: Vec<A>, idx: i64, stk: Vec<A>) -> Vec<A> {
    if (idx < 0) {
        stk
    } else {
        xao_push_vec_elems(v, al_wrap((idx - 1)), cons(al_at(v, idx), stk))
    }
}

/// Count atom children directly and queue only nested lists, treating a dotted tail as another atom.
pub fn xao_ast_size_spine(xs: Val, stk: Val, acc: i64) -> i64 {
    if xs.is_none() {
        xao_ast_size_loop(stk, acc)
    } else if (!pairp(xs)) {
        xao_ast_size_loop(stk, al_wrap((acc + 1)))
    } else {
        let e = head(xs);
        if (pairp(e) && (!(al_eq(head(e), sym("quote"))))) {
            xao_ast_size_spine(tail(xs), cons(e, stk), acc)
        } else {
            xao_ast_size_spine(tail(xs), stk, al_wrap((acc + 1)))
        }
    }
}

/// Count queued, unquoted lists without allocating worklist cells for their atoms.
pub fn xao_ast_size_loop(stk: Val, acc: i64) -> i64 {
    if stk.is_none() {
        acc
    } else {
        xao_ast_size_spine(head(stk), tail(stk), acc)
    }
}

/// Compute the AST node count of a single expression for cost and stats reporting.
pub fn xao_ast_size(expr: Val) -> i64 {
    if (pairp(expr) && (!(al_eq(head(expr), sym("quote"))))) {
        xao_ast_size_spine(expr, None, 0)
    } else {
        1
    }
}

/// Sum AST node counts across a list of top-level forms.
pub fn xao_prog_ast_size_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        xao_prog_ast_size_loop(tail(forms), al_wrap((acc + xao_ast_size(head(forms)))))
    }
}

/// Compute total AST node count across an entire program for --stats.
pub fn xao_prog_ast_size(forms: Val) -> Val {
    xao_prog_ast_size_loop(forms, 0)
}

/// f64 literals. The e-graph hash-conses leaves with `equal`, which identifies 0.0 with -0.0 (and never matches NaN), so
/// a raw f64 atom would let two different literals share one e-class. Literals are therefore carried through the
/// optimizer as the pure private call (%f64 "<canonical text>") -- distinct text, distinct leaf -- and turned back into
/// f64 atoms by xao-fl-dec before anything is printed. No built-in law rewrites an f64 expression: every arithmetic law
/// demands a proven fixnum/integer operand, and the folder only folds integer literals.
pub fn xao_fl_enc(s: Val) -> Val {
    vec![sym("%f64"), f64_to_str(f64(s))]
}

/// Recognize the internal (%f64 "<text>") wrapper used to keep float leaves distinct in the e-graph.
pub fn xao_fl_form_p(x: Val) -> Val {
    (
        pairp(x) &&
        (
            al_eq(head(x), sym("%f64")) &&
            (pairp(tail(x)) && (stringp(head(tail(x))) && tail(tail(x)).is_none()))
        )
    )
}

/// The encoding must be unforgeable: user symbols whose name starts with "%f64" are escaped by inserting a "~" after that
/// prefix ("%f64" -> "%f64~", "%f64~" -> "%f64~~", "%f64x" -> "%f64~x"), so the bare symbol %f64 (and the print-time
/// sentinels %f64pinf / %f64ninf) can only ever come from the encoder itself. Escaping is injective and undone on decode.
pub fn xao_f64_pfx_p(n: Val, k: Val) -> Val {
    (
        stringp(n) &&
        (
            (n.len() >= k) &&
            (
                (al_at(n, 0) == 37) &&
                (
                    (al_at(n, 1) == 102) &&
                    ((al_at(n, 2) == 54) && ((al_at(n, 3) == 52) && ((k == 4) || (al_at(n, 4) == 126))))
                )
            )
        )
    )
}

/// Fast byte-scan helper looking for any `%f64` substring starting at `i` via `bytes-find-byte` on `'%'`.
pub fn xao_str_has_f64_pfx_loop(s: Val, i: Val, n: Val) -> Val {
    if (al_wrap((i + 4)) > n) {
        None
    } else {
        let hit = bytes_find_byte(s, i, 37);
        if ((hit < 0) || (al_wrap((hit + 4)) > n)) {
            None
        } else if ((al_at(s, al_wrap((hit + 1))) == 102) &&
            (al_at(s, al_wrap((hit + 2))) == 54) &&
            (al_at(s, al_wrap((hit + 3))) == 52)) {
            true
        } else {
            xao_str_has_f64_pfx_loop(s, al_wrap((hit + 1)), n)
        }
    }
}

/// Quick pre-check for whether serialized text contains `%f64` so the print-mode float fixup pass can be skipped when absent.
pub fn xao_str_has_f64_pfx_p(s: Val) -> Val {
    xao_str_has_f64_pfx_loop(s, 0, s.len())
}

/// Escape user symbols starting with "%f64" by inserting '~' so the internal float wrapper is unforgeable.
pub fn xao_esc_sym(x: Val) -> Val {
    let n = x.to_string();
    if al_truthy(xao_f64_pfx_p(n, 4)) {
        string_to_symbol(concat("%f64~", (&n[4..n.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
    } else {
        x
    }
}

/// Undo the "%f64~" escape on user symbols when decoding ASTs back to external form.
pub fn xao_unesc_sym(x: Val) -> Val {
    let n = x.to_string();
    if al_truthy(xao_f64_pfx_p(n, 5)) {
        string_to_symbol(concat("%f64", (&n[5..n.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
    } else {
        x
    }
}

/// Decoders. mode 1 ("compare"): real f64 atoms (inf included), symbols unescaped -- equals the compiler reader's output.
/// mode 0 ("print"): +-inf become the symbols %f64pinf / %f64ninf and escaped symbols stay escaped; xao-format-out then
/// prints and rewrites those tokens to the literals 1e999 / -1e999 (format-program would print a bare, unreadable inf).
pub fn xao_fl_lit(text: Val, mode: Val) -> Val {
    if ((mode == 0) && (text == "inf")) {
        sym("%f64pinf")
    } else if ((mode == 0) && (text == "-inf")) {
        sym("%f64ninf")
    } else {
        f64(text)
    }
}

/// Check whether any element of a vector AST node requires float-wrapper decoding or `%f64~` symbol unescaping.
pub fn xao_needs_dec_vec_p(v: Val, i: Val, mode: Val) -> Val {
    if (i < 0) {
        None
    } else if al_truthy(xao_needs_dec_loop(vec![al_at(v, i)], mode)) {
        true
    } else {
        xao_needs_dec_vec_p(v, al_wrap((i - 1)), mode)
    }
}

/// Worklist scan checking whether an AST contains any `%f64` float wrapper (or escaped `%f64~` symbol in compare mode) so unchanged trees avoid rebuilding.
pub fn xao_needs_dec_loop(stk: Val, mode: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if al_truthy(xao_fl_form_p(x)) {
            true
        } else if pairp(x) {
            xao_needs_dec_loop(cons(head(x), cons(tail(x), rem)), mode)
        } else if vecp(x) {
            if al_truthy(xao_needs_dec_vec_p(x, al_wrap((x.len() - 1)), mode)) {
                true
            } else {
                xao_needs_dec_loop(rem, mode)
            }
        } else if ((mode == 1) && symbolp(x) && al_truthy(xao_f64_pfx_p(x.to_string(), 5))) {
            true
        } else {
            xao_needs_dec_loop(rem, mode)
        }
    }
}

/// Decode (%f64 ...) wrappers and escaped symbols across a proper or dotted list.
pub fn xao_fl_dec_list(x: Val, acc: Val, mode: Val) -> Val {
    if al_truthy(xao_fl_form_p(x)) {
        xao_rev_append(acc, xao_fl_lit(head(tail(x)), mode))
    } else if pairp(x) {
        xao_fl_dec_list(tail(x), cons(xao_fl_dec_m_core(head(x), mode), acc), mode)
    } else {
        xao_rev_append(acc, xao_fl_dec_m_core(x, mode))
    }
}

/// Decode (%f64 ...) wrappers and escaped symbols across every element of a vector literal.
pub fn xao_fl_dec_vec(v: Val, i: Val, acc: Val, mode: Val) -> Val {
    if (i < 0) {
        apply(vec, acc)
    } else {
        xao_fl_dec_vec(v, al_wrap((i - 1)), cons(xao_fl_dec_m_core(al_at(v, i), mode), acc), mode)
    }
}

/// Recursively decode `(%f64 <text>)` wrappers back into `f64` literals (or print sentinels) and unescape `%f64~` symbols in compare mode.
pub fn xao_fl_dec_m_core(x: Val, mode: Val) -> Val {
    if al_truthy(xao_fl_form_p(x)) {
        xao_fl_lit(head(tail(x)), mode)
    } else if pairp(x) {
        xao_fl_dec_list(x, None, mode)
    } else if vecp(x) {
        xao_fl_dec_vec(x, al_wrap((x.len() - 1)), None, mode)
    } else if ((mode == 1) && symbolp(x)) {
        xao_unesc_sym(x)
    } else {
        x
    }
}

/// Recursively decode internal float wrappers and symbol escapes in compare (1) or print (0) mode.
pub fn xao_fl_dec_m(x: Val, mode: Val) -> Val {
    if al_truthy(xao_needs_dec_loop(vec![x], mode)) {
        xao_fl_dec_m_core(x, mode)
    } else {
        x
    }
}

/// Decode an optimizer AST back into compiler-equivalent S-expressions with real f64 atoms.
pub fn xao_fl_dec(x: Val) -> Val {
    xao_fl_dec_m(x, 1)
}

/// ---- print-back: format-program on the print-mode tree, then a string/|sym|-aware token rewrite ----
/// Return true if a byte delimits S-expression atoms during print-back token fixup.
pub fn xao_tok_delim_p(c: Val) -> Val {
    (
        (c == 32) ||
        (
            (c == 9) ||
            (
                (c == 10) ||
                (
                    (c == 13) ||
                    (
                        (c == 40) ||
                        ((c == 41) || ((c == 59) || ((c == 34) || ((c == 39) || ((c == 44) || (c == 96))))))
                    )
                )
            )
        )
    )
}

/// Advance past a line comment up to the terminating newline or end of text.
pub fn xao_skip_comment(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else if (al_at(s, i) == 10) {
        i
    } else {
        xao_skip_comment(s, al_wrap((i + 1)), n)
    }
}

/// Scan forward to the next delimiter byte to isolate one printed atom token.
pub fn xao_tok_end(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (!(al_truthy(xao_tok_delim_p(al_at(s, i)))))) {
        xao_tok_end(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Scan past a double-quoted string literal (honoring backslash escapes) during print-back fixup.
pub fn xao_str_end(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if (al_at(s, i) == 92) {
        xao_str_end(s, al_wrap((i + 2)), n)
    } else if (al_at(s, i) == 34) {
        al_wrap((i + 1))
    } else {
        xao_str_end(s, al_wrap((i + 1)), n)
    }
}

/// Scan past a |...| bar-quoted symbol (honoring backslash escapes), returning -1 if unterminated.
pub fn xao_bar_end(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        -1
    } else if (al_at(s, i) == 92) {
        xao_bar_end(s, al_wrap((i + 2)), n)
    } else if (al_at(s, i) == 124) {
        al_wrap((i + 1))
    } else {
        xao_bar_end(s, al_wrap((i + 1)), n)
    }
}

/// Rewrite print-mode inf sentinels to readable 1e999/-1e999 literals and unescape %f64~ atoms.
pub fn xao_rewrite_atom(tok: Val) -> Val {
    if (tok == "%f64pinf") {
        "1e999"
    } else if (tok == "%f64ninf") {
        "-1e999"
    } else if al_truthy(xao_f64_pfx_p(tok, 5)) {
        concat("%f64", (&tok[5..tok.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        tok
    }
}

/// Append the pending unmodified source slice followed by a rewritten token into the string-builder accumulator.
pub fn xao_fixup_flush(s: Val, start: Val, end: Val, repl: Val, acc: Val) -> Val {
    let acc1 = if (end > start) {
        cons((&s[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    };
    cons(repl, acc1)
}

/// String- and |sym|-aware post-pass rewriting print-mode float sentinels without altering literal text.
pub fn xao_fixup_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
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
        if (c == 34) {
            xao_fixup_loop(s, xao_str_end(s, al_wrap((i + 1)), n), n, start, acc)
        } else if (c == 59) {
            xao_fixup_loop(s, xao_skip_comment(s, al_wrap((i + 1)), n), n, start, acc)
        } else if (c == 124) {
            let e = xao_bar_end(s, al_wrap((i + 1)), n);
            if (e < 0) {
                xao_fixup_loop(s, n, n, start, acc)
            } else if ((al_wrap((e - i)) >= 7) &&
                (al_at(s, al_wrap((i + 1))) == 37) &&
                (al_at(s, al_wrap((i + 2))) == 102) &&
                (al_at(s, al_wrap((i + 3))) == 54) &&
                (al_at(s, al_wrap((i + 4))) == 52) &&
                (al_at(s, al_wrap((i + 5))) == 126)) {
                let repl = concat("|%f64", (&s[al_wrap((i + 6))..al_wrap((e - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "|");
                xao_fixup_loop(s, e, n, e, xao_fixup_flush(s, start, i, repl, acc))
            } else {
                xao_fixup_loop(s, e, n, start, acc)
            }
        } else if al_truthy(xao_tok_delim_p(c)) {
            xao_fixup_loop(s, al_wrap((i + 1)), n, start, acc)
        } else if (c == 37) {
            let e = xao_tok_end(s, i, n);
            let tok = (&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let rtok = xao_rewrite_atom(tok);
            if al_eq(rtok, tok) {
                xao_fixup_loop(s, e, n, start, acc)
            } else {
                xao_fixup_loop(s, e, n, e, xao_fixup_flush(s, start, i, rtok, acc))
            }
        } else {
            xao_fixup_loop(s, xao_tok_end(s, i, n), n, start, acc)
        }
    }
}

/// Render optimized AST forms to readable Alien source with exact f64 and escaped-symbol round-tripping.
pub fn xao_format_out(forms: Val) -> Val {
    let txt = format_program(xao_fl_dec_m(forms, 0));
    if al_truthy(xao_str_has_f64_pfx_p(txt)) {
        xao_fixup_loop(txt, 0, txt.len(), 0, None)
    } else {
        txt
    }
}

/// Reader: the compiler's own builtin parse-lisp (authoritative: |...| symbols, strings, comments, #( ), quotes, dots and
/// f64 literals all tokenize exactly as the compiler does). f64 atoms are then carried as (%f64 "text") leaves (see above).
pub fn xao_needs_enc_vec_p(v: Val, i: Val, check_sym: Val) -> Val {
    if (i < 0) {
        None
    } else if al_truthy(xao_needs_enc_loop(vec![al_at(v, i)], check_sym)) {
        true
    } else {
        xao_needs_enc_vec_p(v, al_wrap((i - 1)), check_sym)
    }
}

/// Worklist scan checking whether an AST contains any `f64` value (or `%f64`-prefixed symbol when `check-sym` is set) so float-free trees skip encoding.
pub fn xao_needs_enc_loop(stk: Val, check_sym: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x) {
            xao_needs_enc_loop(cons(head(x), cons(tail(x), rem)), check_sym)
        } else if f64p(x) {
            true
        } else if (al_truthy(check_sym) && symbolp(x)) {
            if al_truthy(xao_f64_pfx_p(x.to_string(), 4)) {
                true
            } else {
                xao_needs_enc_loop(rem, check_sym)
            }
        } else if vecp(x) {
            if al_truthy(xao_needs_enc_vec_p(x, al_wrap((x.len() - 1)), check_sym)) {
                true
            } else {
                xao_needs_enc_loop(rem, check_sym)
            }
        } else {
            xao_needs_enc_loop(rem, check_sym)
        }
    }
}

/// Encode raw f64 atoms and %f64-prefixed symbols across proper and dotted lists after parsing.
pub fn xao_enc_list(x: Val, acc: Val) -> Val {
    if pairp(x) {
        xao_enc_list(tail(x), cons(xao_enc_core(head(x)), acc))
    } else {
        xao_rev_append(acc, (if f64p(x) { xao_fl_enc(x) } else { xao_enc_core(x) }))
    }
}

/// Encode raw f64 atoms and %f64-prefixed symbols across every element of a parsed vector.
pub fn xao_enc_vec(v: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        apply(vec, acc)
    } else {
        xao_enc_vec(v, al_wrap((i - 1)), cons(xao_enc_core(al_at(v, i)), acc))
    }
}

/// Recursively wrap `f64` literals as `(%f64 <text>)` and escape `%f64`-prefixed user symbols so floats stay exact and unforgeable in the e-graph.
pub fn xao_enc_core(x: Val) -> Val {
    if pairp(x) {
        xao_enc_list(x, None)
    } else if vecp(x) {
        xao_enc_vec(x, al_wrap((x.len() - 1)), None)
    } else if f64p(x) {
        vec![sym("%f64"), f64_to_str(x)]
    } else if symbolp(x) {
        xao_esc_sym(x)
    } else {
        x
    }
}

/// Encode an AST for e-graph rewriting only when a fast pre-scan finds floats or (if `check-sym`) `%f64`-prefixed symbols.
pub fn xao_enc_with_hint(x: Val, check_sym: Val) -> Val {
    if al_truthy(xao_needs_enc_loop(vec![x], check_sym)) {
        xao_enc_core(x)
    } else {
        x
    }
}

/// Walk parsed S-expressions to wrap f64 atoms in (%f64 text) and escape colliding %f64 symbols.
pub fn xao_enc(x: Val) -> Val {
    xao_enc_with_hint(x, true)
}

/// Unquoted dotted code (a . b) is not a program the optimizer can walk: return the first offending form, else nil.
pub fn xao_proper_list_p(l: Val) -> Val {
    if l.is_none() {
        true
    } else if pairp(l) {
        xao_proper_list_p(tail(l))
    } else {
        None
    }
}

/// Push the elements of a list onto the improper-check worklist as (form . qq-depth) items.
pub fn xao_improper_push(xs: Val, d: i64, stk: Val) -> Val {
    if pairp(xs) {
        xao_improper_push(tail(xs), d, cons(cons(head(xs), d), stk))
    } else {
        stk
    }
}

/// Push the elements of a vector (quasiquote templates evaluate unquotes inside #(...)) at qq depth d.
pub fn xao_improper_push_vec(v: Val, i: i64, d: i64, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xao_improper_push_vec(v, al_wrap((i - 1)), d, cons(cons(al_at(v, i), d), stk))
    }
}

/// True when a code list spine is proper and does not end in an encoded dotted float tail (the reader's (a . 1.5)).
pub fn xao_code_spine_ok_p(l: Val) -> bool {
    if l.is_none() {
        true
    } else if (!pairp(l)) {
        None
    } else if al_truthy(xao_fl_form_p(l)) {
        None
    } else {
        xao_code_spine_ok_p(tail(l))
    }
}

/// Accept a defmacro parameter list that is proper or ends in a dotted rest symbol `(a . rest)`, as the compiler does
/// (an encoded dotted float tail `(a . 1.5)` is not a rest symbol).
pub fn xao_macro_params_ok_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(xao_fl_form_p(ps)) {
        None
    } else if pairp(ps) {
        xao_macro_params_ok_p(tail(ps))
    } else {
        (symbolp(ps) && (!(al_eq(ps, true))))
    }
}

/// Push case/match/recv-match clauses as code while skipping their data slots (case keys, match patterns); a
/// recv-match `((:after ms) ...)` head is code. Returns the new worklist, or (nil . clause) for a malformed clause.
pub fn xao_improper_push_clauses(cls: Val, kind: Symbol, stk: Val) -> Val {
    if (!pairp(cls)) {
        cons(true, stk)
    } else if (!pairp(head(cls))) {
        xao_improper_push_clauses(tail(cls), kind, stk)
    } else {
        let cl = head(cls);
        let after_p = (
            al_eq(kind, sym("recv-match")) &&
            (
                pairp(head(cl)) &&
                (symbolp(head(head(cl))) && (string_downcase(head(head(cl)).to_string()) == ":after"))
            )
        );
        if (!al_truthy(xao_code_spine_ok_p(cl))) {
            cons(None, cl)
        } else {
            xao_improper_push_clauses(tail(cls), kind, xao_improper_push((if al_truthy(after_p) { cl } else { tail(cl) }), 0, stk))
        }
    }
}

/// Check one quasiquote template node at depth d >= 1: dotted data is fine, (unquote x) at depth 1 is code again.
pub fn xao_improper_qq(x: Val, d: i64, rest: Val, macros: Val) -> Val {
    let hd = head(x);
    if al_eq(hd, sym("quasiquote")) {
        if al_truthy(xao_code_spine_ok_p(tail(x))) {
            xao_improper_loop(xao_improper_push(tail(x), al_wrap((d + 1)), rest), macros)
        } else {
            x
        }
    } else if (al_eq(hd, sym("unquote")) || al_eq(hd, sym("unquote-splicing"))) {
        if al_truthy(xao_code_spine_ok_p(tail(x))) {
            xao_improper_loop(xao_improper_push(tail(x), al_wrap((d - 1)), rest), macros)
        } else {
            x
        }
    } else {
        xao_improper_loop(cons(cons(head(x), d), cons(cons(tail(x), d), rest)), macros)
    }
}

/// Iterative worklist of (form . qq-depth) items: depth 0 is code where dotted lists are rejected, depth > 0 is
/// quasiquote template data (dotted allowed). Data slots are skipped: quote, case keys, match patterns, defmacro rest
/// params and the arguments of calls headed by a name in `macros`.
pub fn xao_improper_loop(stack: Val, macros: Val) -> Val {
    if stack.is_none() {
        None
    } else {
        let it = head(stack);
        let x = head(it);
        let d = tail(it);
        let rest = tail(stack);
        if vecp(x) {
            xao_improper_loop((if (d > 0) { xao_improper_push_vec(x, al_wrap((x.len() - 1)), d, rest) } else { rest }), macros)
        } else if (!pairp(x)) {
            xao_improper_loop(rest, macros)
        } else if al_truthy(xao_fl_form_p(x)) {
            xao_improper_loop(rest, macros)
        } else if (d > 0) {
            xao_improper_qq(x, d, rest, macros)
        } else if al_eq(head(x), sym("quote")) {
            if al_truthy(xao_code_spine_ok_p(tail(x))) {
                xao_improper_loop(rest, macros)
            } else {
                x
            }
        } else if al_eq(head(x), sym("quasiquote")) {
            xao_improper_qq(x, 0, rest, macros)
        } else if (al_eq(head(x), sym("defmacro")) &&
            al_truthy(xao_code_spine_ok_p(x)) &&
            pairp(tail(x)) &&
            pairp(tail(tail(x)))) {
            if al_truthy(xao_macro_params_ok_p(nth(2, x))) {
                xao_improper_loop(xao_improper_push(tail(tail(tail(x))), 0, rest), macros)
            } else {
                nth(2, x)
            }
        } else if (al_eq(head(x), sym("case")) ||
            al_eq(head(x), sym("match")) ||
            al_eq(head(x), sym("recv-match"))) {
            if (!al_truthy(xao_code_spine_ok_p(x))) {
                x
            } else {
                let recv = al_eq(head(x), sym("recv-match"));
                let stk1 = (if ((!al_truthy(recv)) && pairp(tail(x))) { cons(cons(head(tail(x)), 0), rest) } else { rest });
                let pc = xao_improper_push_clauses((if al_truthy(recv) { tail(x) } else { (if pairp(tail(x)) { tail(tail(x)) } else { None }) }), head(x), stk1);
                if al_truthy(head(pc)) {
                    xao_improper_loop(tail(pc), macros)
                } else {
                    tail(pc)
                }
            }
        } else if (symbolp(head(x)) && al_truthy(xao_reader_macro_p(head(x), macros))) {
            if al_truthy(xao_code_spine_ok_p(x)) {
                xao_improper_loop(rest, macros)
            } else {
                x
            }
        } else {
            xao_improper_walk(x, rest, x, macros)
        }
    }
}

/// Traverse one code list spine looking for a non-nil dotted tail outside quote.
pub fn xao_improper_walk(l: Val, rest: Val, whole: Val, macros: Val) -> Val {
    if pairp(l) {
        if al_truthy(xao_fl_form_p(l)) {
            whole
        } else {
            xao_improper_walk(tail(l), cons(cons(head(l), 0), rest), whole, macros)
        }
    } else if l.is_none() {
        xao_improper_loop(rest, macros)
    } else {
        whole
    }
}

/// Return the first improper (dotted) code form in a program treating calls to `macros` as data, or nil if none.
pub fn xao_improper_code_m(forms: Vec<Val>, macros: Val) -> Val {
    xao_improper_loop(xao_improper_push(forms, 0, None), macros)
}

/// Return the first unquoted improper (dotted) code form in a program (no macro knowledge), or nil if none.
pub fn xao_improper_code(forms: Val) -> Val {
    xao_improper_code_m(forms, HashMap::new())
}

/// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
pub fn xao_lc_first(msg: Val) -> Val {
    if (stringp(msg) && (msg.len() > 0)) {
        concat(string_downcase((&msg[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), (&msg[1..msg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        msg
    }
}

/// Parse Alien source via pure builtin try-parse-lisp and encode f64 leaves for the e-graph.
pub fn xao_parse_lisp(src: String) -> (bool, Val) {
    let r = try_parse_lisp(src);
    if al_eq(al_at(r, 0), sym("ok")) {
        cons(true, xao_enc_with_hint(al_at(r, 1), (bytes_find_byte(src, 0, 37) >= 0)))
    } else {
        cons(None, xao_lc_first(al_at(r, 1)))
    }
}

/// Thread-last (->>) step heads the compiler's xa-mac-thread-bad-head-p rejects (One Reader parity; a bound `t` is a
/// valid step, only `nil` is refused separately).
pub fn xao_thread_bad_head_p(hn: String) -> bool {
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
                                                                                                                                                        ((hn == "unquote") || ((hn == "unquote-splicing") || (hn == "defmacro")))
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Validate ->> steps across a list of expressions, returning the first error string or nil.
pub fn xao_check_thread_list(xs: Val, macros: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let err = xao_check_thread_expr(head(xs), macros);
        if err.is_none() {
            xao_check_thread_list(tail(xs), macros)
        } else {
            err
        }
    }
}

/// Validate ->> steps inside unquoted expressions nested within a quasiquoted vector literal.
pub fn xao_check_thread_qq_vec(v: Val, i: i64, n: i64, depth: i64, macros: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let err = xao_check_thread_qq(al_at(v, i), depth, macros);
        if err.is_none() {
            xao_check_thread_qq_vec(v, al_wrap((i + 1)), n, depth, macros)
        } else {
            err
        }
    }
}

/// Validate ->> steps inside unquoted expressions nested within a quasiquoted list.
pub fn xao_check_thread_qq_list(xs: Val, depth: i64, macros: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let err = xao_check_thread_qq(head(xs), depth, macros);
        if err.is_none() {
            xao_check_thread_qq_list(tail(xs), depth, macros)
        } else {
            err
        }
    }
}

/// Track quasiquote nesting depth and validate ->> forms only when unquoted back to depth 0.
pub fn xao_check_thread_qq(e: Val, depth: i64, macros: Val) -> Val {
    if vecp(e) {
        xao_check_thread_qq_vec(e, 0, e.len(), depth, macros)
    } else if (!pairp(e)) {
        None
    } else if al_truthy(xao_fl_form_p(e)) {
        None
    } else if (symbolp(head(e)) && al_eq(head(e), sym("quasiquote"))) {
        if al_truthy(xao_proper_list_p(tail(e))) {
            xao_check_thread_qq_list(tail(e), al_wrap((depth + 1)), macros)
        } else {
            None
        }
    } else if (symbolp(head(e)) &&
        (al_eq(head(e), sym("unquote")) || al_eq(head(e), sym("unquote-splicing")))) {
        if al_truthy(xao_proper_list_p(tail(e))) {
            if (depth <= 1) {
                xao_check_thread_list(tail(e), macros)
            } else {
                xao_check_thread_qq_list(tail(e), al_wrap((depth - 1)), macros)
            }
        } else {
            None
        }
    } else {
        let err = xao_check_thread_qq(head(e), depth, macros);
        if err.is_none() {
            xao_check_thread_qq(tail(e), depth, macros)
        } else {
            err
        }
    }
}

/// Validate every pipeline step of a ->> form against forbidden heads and malformed step shapes. The compiler never
/// macro-expands a step head, so step arguments are code even when the head names a macro.
pub fn xao_check_thread_steps(steps: Val, macros: Val) -> Val {
    if steps.is_none() {
        None
    } else {
        let st = head(steps);
        if symbolp(st) {
            if (st.is_none() || al_truthy(xao_thread_bad_head_p(string_downcase(st.to_string())))) {
                concat("Invalid ->> step: ", format_sexp(xao_fl_dec(st)))
            } else {
                xao_check_thread_steps(tail(steps), macros)
            }
        } else if (pairp(st) && (!al_truthy(xao_fl_form_p(st))) && al_truthy(xao_proper_list_p(st))) {
            let shd = head(st);
            if ((pairp(shd) && (!al_truthy(xao_fl_form_p(shd)))) ||
                (symbolp(shd) &&
                    (!shd.is_none()) &&
                    (!al_truthy(xao_thread_bad_head_p(string_downcase(shd.to_string())))))) {
                let err = xao_check_thread_list(st, macros);
                if err.is_none() {
                    xao_check_thread_steps(tail(steps), macros)
                } else {
                    err
                }
            } else {
                concat("Invalid ->> step: ", format_sexp(xao_fl_dec(st)))
            }
        } else {
            concat("Invalid ->> step: ", format_sexp(xao_fl_dec(st)))
        }
    }
}

/// Validate ->> steps in the RHS expressions of let/let*/par-let bindings.
pub fn xao_check_thread_bnds(bnds: Val, macros: Val) -> Val {
    if bnds.is_none() {
        None
    } else {
        let b = head(bnds);
        if (pairp(b) && al_truthy(xao_proper_list_p(b)) && (xao_proper_list_len(b) == 2)) {
            let err = xao_check_thread_expr(head(tail(b)), macros);
            if err.is_none() {
                xao_check_thread_bnds(tail(bnds), macros)
            } else {
                err
            }
        } else {
            xao_check_thread_bnds(tail(bnds), macros)
        }
    }
}

/// Validate ->> steps across all clauses of a cond form.
pub fn xao_check_thread_cond(cls: Val, macros: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            let err = xao_check_thread_list(cl, macros);
            if err.is_none() {
                xao_check_thread_cond(tail(cls), macros)
            } else {
                err
            }
        } else {
            xao_check_thread_cond(tail(cls), macros)
        }
    }
}

/// Validate ->> steps across case branch bodies while skipping match key lists.
pub fn xao_check_thread_case(cls: Val, macros: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            let err = xao_check_thread_list(tail(cl), macros);
            if err.is_none() {
                xao_check_thread_case(tail(cls), macros)
            } else {
                err
            }
        } else {
            xao_check_thread_case(tail(cls), macros)
        }
    }
}

/// Validate ->> steps across match :when guards and clause bodies while skipping patterns.
pub fn xao_check_thread_match(cls: Val, macros: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            let rest = tail(cl);
            if (symbolp(head(rest)) &&
                (string_downcase(head(rest).to_string()) == ":when") &&
                pairp(tail(rest)) &&
                pairp(tail(tail(rest)))) {
                let err = xao_check_thread_expr(head(tail(rest)), macros);
                if err.is_none() {
                    let err2 = xao_check_thread_list(tail(tail(rest)), macros);
                    if err2.is_none() {
                        xao_check_thread_match(tail(cls), macros)
                    } else {
                        err2
                    }
                } else {
                    err
                }
            } else {
                let err = xao_check_thread_list(rest, macros);
                if err.is_none() {
                    xao_check_thread_match(tail(cls), macros)
                } else {
                    err
                }
            }
        } else {
            xao_check_thread_match(tail(cls), macros)
        }
    }
}

/// Validate ->> steps across recv-match timeout expressions, :when guards, and branch bodies.
pub fn xao_check_thread_recv(cls: Val, macros: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && al_truthy(xao_proper_list_p(cl)))) {
            xao_check_thread_recv(tail(cls), macros)
        } else if (pairp(head(cl)) &&
            symbolp(head(head(cl))) &&
            al_truthy({
                let kw = string_downcase(head(head(cl)).to_string());
                ((kw == ":after") || (kw == ":timeout"))
            })) {
            let err = (if pairp(tail(head(cl))) { xao_check_thread_expr(head(tail(head(cl))), macros) } else { None });
            if err.is_none() {
                let err2 = xao_check_thread_list(tail(cl), macros);
                if err2.is_none() {
                    xao_check_thread_recv(tail(cls), macros)
                } else {
                    err2
                }
            } else {
                err
            }
        } else {
            let err = xao_check_thread_match(vec![cl], macros);
            if err.is_none() {
                xao_check_thread_recv(tail(cls), macros)
            } else {
                err
            }
        }
    }
}

/// Validate ->> forms recursively within an expression, respecting quoting and special binding forms; the
/// arguments of a known macro call are unevaluated syntax handed to the macro, so they are never checked.
pub fn xao_check_thread_expr(expr: Val, macros: Val) -> Val {
    if (!pairp(expr)) {
        None
    } else if al_truthy(xao_fl_form_p(expr)) {
        None
    } else if (!al_truthy(xao_proper_list_p(expr))) {
        None
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xao_check_thread_list(expr, macros)
        } else if al_truthy(xao_reader_macro_p(hd, macros)) {
            None
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                None
            } else if (hn == "quasiquote") {
                if pairp(args) {
                    xao_check_thread_qq(head(args), 1, macros)
                } else {
                    None
                }
            } else if (hn == "->>") {
                if args.is_none() {
                    "Syntax error: ->> requires at least 1 argument"
                } else {
                    let err = xao_check_thread_expr(head(args), macros);
                    if err.is_none() {
                        xao_check_thread_steps(tail(args), macros)
                    } else {
                        err
                    }
                }
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) &&
                pairp(args) &&
                al_truthy(xao_proper_list_p(head(args)))) {
                let err = xao_check_thread_bnds(head(args), macros);
                if err.is_none() {
                    xao_check_thread_list(tail(args), macros)
                } else {
                    err
                }
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(args) && pairp(tail(args))) {
                let err = xao_check_thread_expr(head(tail(args)), macros);
                if err.is_none() {
                    xao_check_thread_list(tail(tail(args)), macros)
                } else {
                    err
                }
            } else if ((hn == "lambda") && pairp(args)) {
                let rest = tail(args);
                if (pairp(rest) &&
                    symbolp(head(rest)) &&
                    (string_downcase(head(rest).to_string()) == "->") &&
                    pairp(tail(rest)) &&
                    pairp(tail(tail(rest)))) {
                    xao_check_thread_list(tail(tail(rest)), macros)
                } else {
                    xao_check_thread_list(rest, macros)
                }
            } else if (hn == "cond") {
                xao_check_thread_cond(args, macros)
            } else if ((hn == "case") && pairp(args)) {
                let err = xao_check_thread_expr(head(args), macros);
                if err.is_none() {
                    xao_check_thread_case(tail(args), macros)
                } else {
                    err
                }
            } else if ((hn == "match") && pairp(args)) {
                let err = xao_check_thread_expr(head(args), macros);
                if err.is_none() {
                    xao_check_thread_match(tail(args), macros)
                } else {
                    err
                }
            } else if (hn == "recv-match") {
                xao_check_thread_recv(args, macros)
            } else {
                xao_check_thread_list(args, macros)
            }
        }
    }
}

/// Validate ->> steps inside inline parameter refinement predicates.
pub fn xao_check_thread_params(ps: Val, macros: Val) -> Val {
    if ps.is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && al_truthy(xao_proper_list_p(p)) && (xao_proper_list_len(p) == 3)) {
            let err = xao_check_thread_expr(nth(2, p), macros);
            if err.is_none() {
                xao_check_thread_params(tail(ps), macros)
            } else {
                err
            }
        } else {
            xao_check_thread_params(tail(ps), macros)
        }
    }
}

/// Validate ->> steps in a defun tail with in-scope type/effect params: at most one `-> ret` (its refinement predicate
/// checked) and one capability slot are skipped exactly like xao-split-def-parts, then the whole remaining tail is code.
pub fn xao_check_thread_def_rest_with_eff(rest: Val, tpset: Val, epset: Val, macros: Val) -> Val {
    let has_ret = (
        pairp(rest) &&
        (
            symbolp(head(rest)) &&
            (
                (string_downcase(head(rest).to_string()) == "->") &&
                (pairp(tail(rest)) && pairp(tail(tail(rest))))
            )
        )
    );
    let pred = if al_truthy(has_ret) {
        tail(xao_split_ret_refinement_with_eff(head(tail(rest)), tpset, epset))
    } else {
        None
    };
    let err0 = (if pred.is_none() { None } else { xao_check_thread_expr(pred, macros) });
    let rem0 = (if al_truthy(has_ret) { tail(tail(rest)) } else { rest });
    let rem1 = if (pairp(rem0) && pairp(tail(rem0)) && al_truthy(xao_cap_slot_p(head(rem0)))) {
        tail(rem0)
    } else {
        rem0
    };
    if err0.is_none() {
        xao_check_thread_list(rem1, macros)
    } else {
        err0
    }
}

/// Validate ->> steps in a defun tail without enclosing effect parameters.
pub fn xao_check_thread_def_rest_with(rest: Val, tpset: Val, macros: Val) -> Val {
    xao_check_thread_def_rest_with_eff(rest, tpset, None, macros)
}

/// Validate ->> steps across all top-level and module forms, skipping type/struct/data/import/export declarations
/// and the unevaluated arguments of calls to the known macros in `macros`.
pub fn xao_check_thread_top(forms: Val, macros: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        let err = (if ((!pairp(f)) || (!al_truthy(xao_proper_list_p(f))) || (!symbolp(head(f)))) { xao_check_thread_expr(f, macros) } else { {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") ||
                (hn == "defstruct") ||
                (hn == "data") ||
                (hn == "type") ||
                (hn == "import") ||
                (hn == "export")) {
                None
            } else if ((hn == "module") && pairp(tail(f))) {
                xao_check_thread_top(tail(tail(f)), macros)
            } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (xao_proper_list_len(f) >= 4) &&
                al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) &&
                al_truthy(xao_proper_list_p(nth(2, f)))) {
                let tpset = xao_tparams_set(xao_fn_hdr_tparams(head(tail(f))), HashMap::new());
                let epset = xao_eparams_set(xao_fn_hdr_eparams(head(tail(f))), HashMap::new());
                let pe = xao_check_thread_params(nth(2, f), macros);
                if pe.is_none() {
                    xao_check_thread_def_rest_with_eff(tail(tail(tail(f))), tpset, epset, macros)
                } else {
                    pe
                }
            } else if ((hn == "defmacro") && (xao_proper_list_len(f) >= 4)) {
                xao_check_thread_list(tail(tail(tail(f))), macros)
            } else if (((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) &&
                (xao_proper_list_len(f) >= 5)) {
                xao_check_thread_list(tail(tail(tail(f))), macros)
            } else if ((hn == "defvar") && (xao_proper_list_len(f) == 3)) {
                xao_check_thread_expr(nth(2, f), macros)
            } else {
                xao_check_thread_expr(f, macros)
            }
        } });
        if err.is_none() {
            xao_check_thread_top(tail(forms), macros)
        } else {
            err
        }
    }
}

/// Clean error message for the first improper (dotted) code form found by xao-improper-code-m.
pub fn xao_improper_msg(bad: Val) -> String {
    if (pairp(bad) && al_eq(head(bad), sym("quote"))) {
        "malformed quote: improper argument list"
    } else {
        concat("improper (dotted) list outside quote: ", format_sexp(xao_fl_dec(bad)))
    }
}

/// The lenient reader treats every non-reserved symbol in the input as a possible macro head.
/// Check that case on demand rather than collecting, sorting and filtering the whole symbol set.
pub fn xao_reader_macro_p(hd: Val, macros: Val) -> bool {
    if macros.is_none() {
        ((!hd.is_none()) && (!al_truthy(xao_macro_reserved_p(hd))))
    } else {
        macros.contains_key(hd)
    }
}

/// Reader core: builtin parse plus a first, lenient dotted-code check (any non-reserved head may be a macro, so only
/// special-form structure is checked), enough for import resolution to walk the forms safely.
pub fn xao_parse_program_raw(src: String) -> (bool, Val) {
    let r = xao_parse_lisp(src);
    if head(r).is_none() {
        r
    } else {
        let bad = xao_improper_code_m(tail(r), None);
        if bad.is_none() {
            r
        } else {
            cons(None, xao_improper_msg(bad))
        }
    }
}

/// Names the compiler refuses as defmacro names (xa-umac-reserved-p), so a call headed by one is never a macro call.
pub fn xao_macro_reserved_p(s: Val) -> bool {
    let hn = string_downcase(s.to_string());
    let n = hn.len();
    (
        (hn == "nil") ||
        (
            (hn == "t") ||
            (
                (hn == "quote") ||
                (
                    (hn == "quasiquote") ||
                    (
                        (hn == "unquote") ||
                        (
                            (hn == "unquote-splicing") ||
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
                                                                                                        (hn == "defmacro") ||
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
                                                                                                                                    (hn == "law") ||
                                                                                                                                    (
                                                                                                                                        (hn == "bidi-law") ||
                                                                                                                                        (
                                                                                                                                            (hn == "verify-theorem") ||
                                                                                                                                            (
                                                                                                                                                (hn == "requires") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "ensures") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "decreases") ||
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
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (n >= 5) &&
                                                                                                                                                                                                        ((&hn[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
                                                                                                                                                                                                    ) ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (n >= 6) &&
                                                                                                                                                                                                            ((&hn[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
                                                                                                                                                                                                        ) ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (n >= 7) &&
                                                                                                                                                                                                            ((&hn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Post-resolution source checks (dotted code, then ->> shapes) outside macro-call arguments; returns an error or nil.
/// When the guard keeps the program verbatim (unresolved import, external or local strict mode) any non-reserved head
/// may be an unseen macro, so only special-form structure is checked.
pub fn xao_check_res(forms: Vec<Val>, src: String, res: Vec<Val>) -> Val {
    let sc = xao_mg_scan_toplevel(forms, None, al_at(res, 0));
    let fc = al_or(al_at(res, 1), || al_or(al_at(res, 4), || head(sc)));
    let macros = (if al_truthy(fc) { None } else { tail(sc) });
    let bad = (if al_truthy(fc) { None } else { xao_improper_code_m(forms, macros) });
    if (!bad.is_none()) {
        xao_improper_msg(bad)
    } else if (!(al_truthy(xao_str_contains_p(src, ">>")) || al_truthy(xao_str_contains_p(src, "|")))) {
        None
    } else {
        xao_check_thread_top(forms, macros)
    }
}

/// Program reader: like xao-parse-lisp, but unquoted dotted code and malformed ->> are clean errors. File-system
/// free: in-file macros are known and any import counts as unresolved (the CLI uses xao-parse-program-file).
pub fn xao_parse_program(src: String) -> (bool, Val) {
    let r = xao_parse_program_raw(src);
    if head(r).is_none() {
        r
    } else {
        let forms = tail(r);
        let res = vec![
            xao_mg_collect(forms, None, None, HashMap::new()),
            (!(xao_mg_imports(forms, None)).is_none()),
            None,
            None,
            None
        ];
        let err = xao_check_res(forms, src, res);
        if err.is_none() {
            r
        } else {
            cons(None, err)
        }
    }
}

/// Conservative pure (non-effectful) allowlist: ops with no side effects,
/// I/O, actor, JIT, or mutation. Totality / trap-freedom is tracked separately
/// by xao-total-expr-p so partial pure ops (car, f32-vec-ref, *-get-or,
/// list-head-or, try-parse-lisp, etc.) are never dropped or reordered across traps.
pub fn xao_pure_op_p(sym_2: Val) -> Val {
    let __xar_case_k = sym_2;
    if __xar_case_k == sym("+") {
        true
    } else if __xar_case_k == sym("-") {
        true
    } else if __xar_case_k == sym("*") {
        true
    } else if __xar_case_k == sym("fx+") {
        true
    } else if __xar_case_k == sym("fx-") {
        true
    } else if __xar_case_k == sym("fx*") {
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
    } else if __xar_case_k == sym("eq") {
        true
    } else if __xar_case_k == sym("equal") {
        true
    } else if __xar_case_k == sym("not") {
        true
    } else if __xar_case_k == sym("null") {
        true
    } else if __xar_case_k == sym("pairp") {
        true
    } else if __xar_case_k == sym("numberp") {
        true
    } else if __xar_case_k == sym("stringp") {
        true
    } else if __xar_case_k == sym("symbolp") {
        true
    } else if __xar_case_k == sym("vecp") {
        true
    } else if __xar_case_k == sym("mapp") {
        true
    } else if __xar_case_k == sym("cons") {
        true
    } else if __xar_case_k == sym("list") {
        true
    } else if __xar_case_k == sym("vec") {
        true
    } else if __xar_case_k == sym("car") {
        true
    } else if __xar_case_k == sym("cdr") {
        true
    } else if __xar_case_k == sym("len") {
        true
    } else if __xar_case_k == sym("length") {
        true
    } else if __xar_case_k == sym("string-length") {
        true
    } else if __xar_case_k == sym("vec-len") {
        true
    } else if __xar_case_k == sym("map-len") {
        true
    } else if __xar_case_k == sym("map-get-or") {
        true
    } else if __xar_case_k == sym("get-or") {
        true
    } else if __xar_case_k == sym("vec-get-or") {
        true
    } else if __xar_case_k == sym("pvec-get-or") {
        true
    } else if __xar_case_k == sym("list-head-or") {
        true
    } else if __xar_case_k == sym("try-parse-lisp") {
        true
    } else if __xar_case_k == sym("f64") {
        true
    } else if __xar_case_k == sym("%f64") {
        true
    } else if __xar_case_k == sym("f64+") {
        true
    } else if __xar_case_k == sym("f64-") {
        true
    } else if __xar_case_k == sym("f64*") {
        true
    } else if __xar_case_k == sym("f64<") {
        true
    } else if __xar_case_k == sym("f64>") {
        true
    } else if __xar_case_k == sym("f64=") {
        true
    } else if __xar_case_k == sym("f32-vec-make") {
        true
    } else if __xar_case_k == sym("f32-vec-from-list") {
        true
    } else if __xar_case_k == sym("f32-vecp") {
        true
    } else if __xar_case_k == sym("f64-vecp") {
        true
    } else if __xar_case_k == sym("f32-vec-len") {
        true
    } else if __xar_case_k == sym("f32-vec-ref") {
        true
    } else if __xar_case_k == sym("f32-vec-set") {
        true
    } else if __xar_case_k == sym("f32-vec-dot") {
        true
    } else if __xar_case_k == sym("f32-vec-add") {
        true
    } else if __xar_case_k == sym("f32-vec-scale") {
        true
    } else if __xar_case_k == sym("f32-vec-sum") {
        true
    } else if __xar_case_k == sym("i32-vec-make") {
        true
    } else if __xar_case_k == sym("i32-vec-from-list") {
        true
    } else if __xar_case_k == sym("i32-vecp") {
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
    } else if __xar_case_k == sym("u8-vecp") {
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
    } else {
        None
    }
}

/// Return true if a symbol starts with '!' (capability tag or linear type sigil).
pub fn xao_sym_bang_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Check whether a type annotation names an integer type (i64, int, or fixnum).
pub fn xao_int_type_p(ty: Val) -> Val {
    if symbolp(ty) {
        {
            let s = string_downcase(ty.to_string());
            ((s == "i64") || ((s == "int") || (s == "fixnum")))
        }
    } else {
        None
    }
}

/// Check whether a type annotation names a list type (bare list or parameterized (list T)).
pub fn xao_list_type_p(ty: Val) -> Val {
    (
        (symbolp(ty) && (string_downcase(ty.to_string()) == "list")) ||
        (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == "list")))
    )
}

/// Extract the bound variable symbol from an untyped or typed let/let* binding pair.
pub fn xao_bind_var_sym(b: Val) -> Val {
    if (!pairp(b)) {
        None
    } else if head(b).is_none() {
        sym("__xa_nil_sym")
    } else if symbolp(head(b)) {
        head(b)
    } else if (pairp(head(b)) && head(head(b)).is_none()) {
        sym("__xa_nil_sym")
    } else if (pairp(head(b)) && symbolp(head(head(b)))) {
        head(head(b))
    } else {
        None
    }
}

/// Extract the optional type annotation from a typed let/let* binding pair.
pub fn xao_bind_var_type(b: Val) -> Val {
    if (pairp(b) && pairp(head(b)) && pairp(tail(head(b))) && tail(tail(head(b))).is_none()) {
        head(tail(head(b)))
    } else {
        None
    }
}

/// Extract the parameter symbol from a bare, typed, or refined function parameter spec.
pub fn xao_param_sym(p: Val) -> Val {
    if p.is_none() {
        sym("__xa_nil_sym")
    } else if symbolp(p) {
        p
    } else if (pairp(p) &&
        (head(p).is_none() || symbolp(head(p))) &&
        pairp(tail(p)) &&
        (tail(tail(p)).is_none() || (pairp(tail(tail(p))) && tail(tail(tail(p))).is_none()))) {
        if head(p).is_none() {
            sym("__xa_nil_sym")
        } else {
            head(p)
        }
    } else {
        None
    }
}

/// Extract the optional type annotation from a typed or refined function parameter spec.
pub fn xao_param_type(p: Val) -> Val {
    if (pairp(p) &&
        (head(p).is_none() || symbolp(head(p))) &&
        pairp(tail(p)) &&
        (tail(tail(p)).is_none() || (pairp(tail(tail(p))) && tail(tail(tail(p))).is_none()))) {
        head(tail(p))
    } else {
        None
    }
}

/// Record all parameter names from a parameter list into the lexical shadow map.
pub fn xao_shadow_add_params(params: Vec<Val>, shadow: XaoShadowSet) -> XaoShadowSet {
    if params.is_none() {
        shadow
    } else {
        let ps = xao_param_sym(head(params));
        if ps.is_none() {
            xao_shadow_add_params(tail(params), shadow)
        } else {
            xao_shadow_add_params(tail(params), map_put(shadow, ps, true))
        }
    }
}

/// Record a list of bound variable symbols (including nil sentinel) into the lexical shadow map.
pub fn xao_shadow_add_syms(syms: Vec<Val>, shadow: XaoShadowSet) -> XaoShadowSet {
    if syms.is_none() {
        shadow
    } else {
        let s = head(syms);
        if s.is_none() {
            xao_shadow_add_syms(tail(syms), map_put(shadow, sym("__xa_nil_sym"), true))
        } else if symbolp(s) {
            xao_shadow_add_syms(tail(syms), map_put(shadow, s, true))
        } else {
            xao_shadow_add_syms(tail(syms), shadow)
        }
    }
}

/// Remove shadowed or setq-mutated symbols from the known integer/list type environment.
pub fn xao_intvars_del_syms(syms: Vec<Val>, iv: XaoSymAnyMap) -> XaoSymAnyMap {
    if syms.is_none() {
        iv
    } else {
        let s = head(syms);
        if symbolp(s) {
            xao_intvars_del_syms(tail(syms), map_del(iv, s))
        } else {
            xao_intvars_del_syms(tail(syms), iv)
        }
    }
}

/// Remove parameter names from the known integer/list type environment on inner binder entry.
pub fn xao_intvars_del_params(params: Vec<Val>, iv: XaoSymAnyMap) -> XaoSymAnyMap {
    if params.is_none() {
        iv
    } else {
        let ps = xao_param_sym(head(params));
        if ps.is_none() {
            xao_intvars_del_params(tail(params), iv)
        } else {
            xao_intvars_del_params(tail(params), map_del(iv, ps))
        }
    }
}

/// Collect variable symbols bound by a match/recv-match pattern, skipping wildcards and literals. A bare
/// top-level `else` clause head is the catch-all and binds nothing; an `else` nested in a pattern is a variable.
pub fn xao_collect_match_pat_vars(pat: Val, acc: Val) -> Val {
    if al_eq(pat, sym("else")) {
        acc
    } else {
        xao_collect_match_subpat_vars(pat, acc)
    }
}

/// Collect variable symbols bound by a (sub-)pattern, where every symbol except `_`, `nil` and `t` binds.
pub fn xao_collect_match_subpat_vars(pat: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        if al_eq(pat, sym("_")) {
            acc
        } else {
            cons(pat, acc)
        }
    } else if pairp(pat) {
        if (symbolp(head(pat)) &&
            (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
            acc
        } else {
            xao_collect_match_pat_vars_list(tail(pat), acc)
        }
    } else {
        acc
    }
}

/// Collect bound pattern variables across a proper or dotted list of sub-patterns.
pub fn xao_collect_match_pat_vars_list(pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else if pairp(pats) {
        xao_collect_match_pat_vars_list(tail(pats), xao_collect_match_subpat_vars(head(pats), acc))
    } else {
        xao_collect_match_subpat_vars(pats, acc)
    }
}

/// Iteratively scan expressions (skipping quote) for variables mutated by setq so type facts are invalidated.
pub fn xao_collect_setq_vars_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!pairp(e)) {
            xao_collect_setq_vars_loop(rem, acc)
        } else {
            let hd = head(e);
            if (!symbolp(hd)) {
                xao_collect_setq_vars_loop(xao_push_vec_or_pair(e, rem), acc)
            } else if (al_eq(hd, sym("setq")) && pairp(tail(e)) && symbolp(head(tail(e)))) {
                xao_collect_setq_vars_loop(xao_push_vec_or_pair(tail(tail(e)), rem), cons(head(tail(e)), acc))
            } else {
                xao_collect_setq_vars_loop(xao_push_vec_or_pair(tail(e), rem), acc)
            }
        }
    }
}

/// Push elements of a list or dotted pair onto an iterative traversal stack.
pub fn xao_push_vec_or_pair(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xao_push_vec_or_pair(tail(xs), cons(head(xs), stk))
    } else {
        cons(xs, stk)
    }
}

/// Collect all variable symbols targeted by setq anywhere within a single expression.
pub fn xao_collect_setq_vars(expr: Val, acc: Val) -> Val {
    xao_collect_setq_vars_loop(vec![expr], acc)
}

/// Collect all variable symbols targeted by setq across a sequence of expressions.
pub fn xao_collect_setq_vars_list(exprs: Val, acc: Val) -> Val {
    xao_collect_setq_vars_loop(xao_push_vec_or_pair(exprs, None), acc)
}

/// Recognize built-in Alien type names to distinguish them from user-defined structs.
pub fn xao_builtin_type_name_p(s: Val) -> Val {
    (
        (s == "any") ||
        (
            (s == "val") ||
            (
                (s == "t") ||
                (
                    (s == "nil") ||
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
                                                                                                                            ((s == "values") || ((s == "struct") || ((s == "future") || ((s == "tuple") || (s == "?")))))
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Recognize container base types eligible for the ! uniqueness prefix.
pub fn xao_type_fbip_base_p(s: Val) -> Val {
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

/// Recognize built-in parameterized type constructors (vec, !vec, list, pvec, map, !map, pair, values, fn, struct, ?, tuple, future).
pub fn xao_builtin_type_ctor_p(s: Val) -> Val {
    (
        (s == "vec") ||
        (
            (s == "!vec") ||
            (
                (s == "list") ||
                (
                    (s == "pvec") ||
                    (
                        (s == "map") ||
                        (
                            (s == "!map") ||
                            (
                                (s == "pair") ||
                                (
                                    (s == "values") ||
                                    ((s == "fn") || ((s == "struct") || ((s == "?") || ((s == "tuple") || (s == "future")))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Push type arguments onto an explicit validation worklist tagged with inner-argument context.
pub fn xao_push_targs_tag<A, B>(xs: Vec<A>, tag: B, stk: Vec<(A, B)>) -> Vec<(A, B)> {
    if xs.is_none() {
        stk
    } else {
        xao_push_targs_tag(tail(xs), tag, cons(cons(head(xs), tag), stk))
    }
}

/// Explicit-stack validator checking syntactic well-formedness, arity, and effect specs of surface type expressions.
pub fn xao_type_expr_loop_eff(stk: Val, tpset: Val, epset: Val, allow_user: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let expr = head(item);
        let intarg = tail(item);
        let rem = tail(stk);
        if (symbolp(expr) && (!expr.is_none())) {
            let s = string_downcase(expr.to_string());
            if ((s.len() >= 1) && (al_at(s, 0) == 33)) {
                if (intarg.is_none() &&
                    (s.len() > 1) &&
                    al_truthy(xao_type_fbip_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))) {
                    xao_type_expr_loop_eff(rem, tpset, epset, allow_user)
                } else {
                    None
                }
            } else if al_truthy(xao_builtin_type_name_p(s)) {
                if ((s == "values") ||
                    (s == "struct") ||
                    (s == "t") ||
                    (s == "nil") ||
                    (s == "?") ||
                    (s == "tuple")) {
                    None
                } else {
                    xao_type_expr_loop_eff(rem, tpset, epset, allow_user)
                }
            } else if ((!tpset.is_none()) && tpset.contains_key(s)) {
                xao_type_expr_loop_eff(rem, tpset, epset, allow_user)
            } else if (al_truthy(allow_user) &&
                (s.len() > 0) &&
                (!(s == "_")) &&
                (!(s == "data")) &&
                (!(s == "module")) &&
                (!(s == "import")) &&
                (!(s == "type"))) {
                xao_type_expr_loop_eff(rem, tpset, epset, allow_user)
            } else {
                None
            }
        } else if (pairp(expr) &&
            al_truthy(xao_proper_list_p(expr)) &&
            symbolp(head(expr)) &&
            (!head(expr).is_none())) {
            let hd = head(expr);
            let s = string_downcase(hd.to_string());
            let args = tail(expr);
            let argc = xao_proper_list_len(args);
            if (s == "!vec") {
                if (intarg.is_none() && (argc == 1)) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if (s == "!map") {
                if (intarg.is_none() && (argc == 2)) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if ((s == "vec") || (s == "list") || (s == "pvec") || (s == "?") || (s == "future")) {
                if (argc == 1) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if ((s == "map") || (s == "pair")) {
                if (argc == 2) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if ((s == "values") || (s == "tuple")) {
                if (argc >= 1) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if (s == "struct") {
                if ((argc == 1) &&
                    symbolp(head(args)) &&
                    (!head(args).is_none()) &&
                    (head(args).to_string().len() > 0) &&
                    (!al_truthy(xao_sym_bang_p(head(args))))) {
                    xao_type_expr_loop_eff(rem, tpset, epset, allow_user)
                } else {
                    None
                }
            } else if (s == "fn") {
                if ((argc == 2) && al_truthy(xao_proper_list_p(head(args)))) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(head(args)), true, cons(cons(head(tail(args)), true), rem)), tpset, epset, allow_user)
                } else if ((argc == 3) &&
                    al_truthy(xao_proper_list_p(head(args))) &&
                    al_truthy(xao_valid_fn_eff_spec_p(nth(2, args), epset))) {
                    xao_type_expr_loop_eff(xao_push_targs_tag(reverse(head(args)), true, cons(cons(head(tail(args)), true), rem)), tpset, epset, allow_user)
                } else {
                    None
                }
            } else if (al_truthy(allow_user) &&
                (argc >= 1) &&
                (s.len() > 0) &&
                (!(al_at(s, 0) == 33)) &&
                (!al_truthy(xao_builtin_type_name_p(s))) &&
                (!(s == "_")) &&
                (!(s == "data")) &&
                (!(s == "module")) &&
                (!(s == "import")) &&
                (!(s == "type")) &&
                (!al_truthy(xao_ret_pred_head_p(expr))) &&
                (!al_truthy(xao_pure_op_p(hd))) &&
                (!al_truthy(xao_special_opaque_head_p(hd))) &&
                (!al_truthy(xao_defun_head_p(hd))) &&
                (!(al_eq(hd, sym("if")))) &&
                (!al_truthy(xao_ret_mentions_result_p(expr)))) {
                xao_type_expr_loop_eff(xao_push_targs_tag(reverse(args), true, rem), tpset, epset, allow_user)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Explicit-stack validator checking syntactic well-formedness and arity of surface type expressions without effect vars.
pub fn xao_type_expr_loop(stk: Val, tpset: Val, allow_user: Val) -> Val {
    xao_type_expr_loop_eff(stk, tpset, None, allow_user)
}

/// Check whether an expression is a well-formed surface type within type-parameter scope `tpset` and effect scope `epset`.
pub fn xao_type_expr_p_with_eff(expr: Val, tpset: Val, epset: Val, allow_user: Val) -> Val {
    xao_type_expr_loop_eff(vec![cons(expr, None)], tpset, epset, allow_user)
}

/// Check whether an expression is a well-formed built-in/parameterized type within type-parameter scope `tpset`.
pub fn xao_type_expr_p_with(expr: Val, tpset: Val, allow_user: Val) -> Val {
    xao_type_expr_loop_eff(vec![cons(expr, None)], tpset, None, allow_user)
}

/// Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
pub fn xao_ret_mentions_result_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if (symbolp(expr) && (!expr.is_none())) {
            if (string_downcase(expr.to_string()) == "result") {
                true
            } else {
                xao_ret_mentions_result_loop(rem)
            }
        } else if pairp(expr) {
            let hd = head(expr);
            if (symbolp(hd) &&
                (!hd.is_none()) &&
                al_truthy({
                    let hs = string_downcase(hd.to_string());
                    ((hs == "quote") || ((hs == "__xa_vec_lit") || (hs == "%f64")))
                })) {
                xao_ret_mentions_result_loop(rem)
            } else {
                xao_ret_mentions_result_loop(cons(head(expr), cons(tail(expr), rem)))
            }
        } else {
            xao_ret_mentions_result_loop(rem)
        }
    }
}

/// Return true when a return-annotation subform mentions `result` unquoted (indicating a refinement predicate).
pub fn xao_ret_mentions_result_p(expr: Val) -> Val {
    xao_ret_mentions_result_loop(vec![expr])
}

/// Recognize known refinement predicate heads to distinguish refinements from nested parameterized types.
pub fn xao_ret_pred_head_p(p0: Val) -> Val {
    if pairp(p0) {
        if symbolp(head(p0)) {
            if (!head(p0).is_none()) {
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
                                                                                                            (
                                                                                                                (s == "mapp") ||
                                                                                                                ((s == "numberp") || ((s == "stringp") || ((s == "symbolp") || (s == "->>"))))
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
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
    } else {
        None
    }
}

/// Validate generic type parameters in a struct, data, or type header, rejecting empty, ! effect, and duplicate params.
pub fn xao_type_hdr_params_valid_loop(xs: Val, seen: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else {
        let p = head(xs);
        if (!(al_truthy(xao_non_nil_sym_p(p)) && (!al_truthy(xao_sym_bang_p(p))))) {
            None
        } else {
            let low = string_downcase(p.to_string());
            if ((low.len() == 0) || seen.contains_key(low)) {
                None
            } else {
                xao_type_hdr_params_valid_loop(tail(xs), map_put(seen, low, true))
            }
        }
    }
}

/// Validate a struct, data, or type declaration header (rejecting empty names and !e effect parameters).
pub fn xao_type_hdr_valid_p(hdr: Val) -> bool {
    if (al_truthy(xao_non_nil_sym_p(hdr)) &&
        (hdr.to_string().len() > 0) &&
        (!al_truthy(xao_sym_bang_p(hdr)))) {
        true
    } else if (pairp(hdr) &&
        al_truthy(xao_proper_list_p(hdr)) &&
        al_truthy(xao_non_nil_sym_p(head(hdr))) &&
        (head(hdr).to_string().len() > 0) &&
        (!al_truthy(xao_sym_bang_p(head(hdr)))) &&
        pairp(tail(hdr)) &&
        al_truthy(xao_type_hdr_params_valid_loop(tail(hdr), HashMap::new()))) {
        true
    } else {
        None
    }
}

/// Extract the type name symbol from a valid plain or generic struct/data/type header, or nil if invalid.
pub fn xao_type_hdr_name(hdr: Val) -> Val {
    if al_truthy(xao_type_hdr_valid_p(hdr)) {
        if pairp(hdr) {
            head(hdr)
        } else {
            hdr
        }
    } else {
        None
    }
}

/// Extract the list of generic type parameters from a valid parameterized struct/data/type header, or nil.
pub fn xao_type_hdr_tparams(hdr: Val) -> Val {
    if (pairp(hdr) && al_truthy(xao_type_hdr_valid_p(hdr))) {
        tail(hdr)
    } else {
        None
    }
}

/// Split a return spec into (base-type . pred-or-nil), respecting parameterized containers, type params, and effect params.
pub fn xao_split_ret_refinement_with_eff(rawret: Val, tpset: Val, epset: Val) -> Val {
    if (pairp(rawret) && al_truthy(xao_list_len_eq(rawret, 2)) && pairp(head(tail(rawret)))) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        if (symbolp(t0) && (!t0.is_none())) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                cons(rawret, None)
            } else if ((ts == "list") || (ts == "vec") || (ts == "pvec") || (ts == "!vec") || (ts == "future")) {
                if (al_truthy(xao_ret_mentions_result_p(p0)) || al_truthy(xao_ret_pred_head_p(p0))) {
                    cons(t0, p0)
                } else {
                    cons(rawret, None)
                }
            } else if (al_truthy(xao_sym_bang_p(t0)) ||
                al_truthy(xao_builtin_type_name_p(ts)) ||
                ((!tpset.is_none()) && tpset.contains_key(ts))) {
                cons(t0, p0)
            } else if (al_truthy(xao_ret_mentions_result_p(p0)) || al_truthy(xao_ret_pred_head_p(p0))) {
                cons(t0, p0)
            } else if al_truthy(xao_type_expr_loop_eff(vec![cons(p0, true)], tpset, epset, true)) {
                cons(rawret, None)
            } else {
                cons(t0, p0)
            }
        } else {
            cons(t0, p0)
        }
    } else {
        cons(rawret, None)
    }
}

/// Split a return spec into (base-type . pred-or-nil), respecting parameterized containers and in-scope type params.
pub fn xao_split_ret_refinement_with(rawret: Val, tpset: Val) -> Val {
    xao_split_ret_refinement_with_eff(rawret, tpset, None)
}

/// Strip a refinement predicate from a return-type spec within type- and effect-parameter scopes.
pub fn xao_split_ret_base_type_with_eff(rawret: Val, tpset: Val, epset: Val) -> Val {
    head(xao_split_ret_refinement_with_eff(rawret, tpset, epset))
}

/// Strip a refinement predicate from a return-type spec within type-parameter scope `tpset`.
pub fn xao_split_ret_base_type_with(rawret: Val, tpset: Val) -> Val {
    head(xao_split_ret_refinement_with_eff(rawret, tpset, None))
}

/// Strip a refinement predicate from a return-type spec to obtain its underlying base type.
pub fn xao_split_ret_base_type(rawret: Val) -> Val {
    head(xao_split_ret_refinement_with_eff(rawret, None, None))
}

/// Detect user-defined struct (or unresolved type-param) return types within type- and effect-parameter scopes.
pub fn xao_user_struct_ret_p_with_eff(ret_ty: Val, tpset: Val, epset: Val) -> Val {
    let base = xao_split_ret_base_type_with_eff(ret_ty, tpset, epset);
    if base.is_none() {
        None
    } else if al_truthy(xao_sym_bang_p(base)) {
        None
    } else if symbolp(base) {
        (!al_truthy(xao_builtin_type_name_p(string_downcase(base.to_string()))))
    } else if (pairp(base) && symbolp(head(base))) {
        let hs = string_downcase(head(base).to_string());
        ((hs == "struct") || (!al_truthy(xao_builtin_type_ctor_p(hs))))
    } else {
        None
    }
}

/// Detect user-defined struct (or unresolved type-param) return types whose i64 params may carry BigInts.
pub fn xao_user_struct_ret_p_with(ret_ty: Val, tpset: Val) -> Val {
    xao_user_struct_ret_p_with_eff(ret_ty, tpset, None)
}

/// Detect user-defined struct return types without enclosing function type parameters.
pub fn xao_user_struct_ret_p(ret_ty: Val) -> Val {
    xao_user_struct_ret_p_with_eff(ret_ty, None, None)
}

/// True when a def header prefix carries an (ensures ...) contract.
pub fn xao_prefix_has_ensures_p(prefix: Val) -> bool {
    if (!pairp(prefix)) {
        None
    } else if (pairp(head(prefix)) &&
        symbolp(head(head(prefix))) &&
        (string_downcase(head(head(prefix)).to_string()) == "ensures")) {
        true
    } else {
        xao_prefix_has_ensures_p(tail(prefix))
    }
}

/// Declared return class enabling the root exception: a plain i64/int/fixnum, str/string, f64/float or sym/symbol
/// return type on a non-generic def with a single body form and no ensures clause; nil otherwise.
pub fn xao_def_root_class(fhdr: Val, prefix: Val, body: Val) -> Val {
    let rt = xao_prefix_ret_type(prefix);
    if (rt.is_none() ||
        (!symbolp(rt)) ||
        pairp(fhdr) ||
        (!(al_truthy(xao_list_len_eq(body, 1)))) ||
        al_truthy(xao_prefix_has_ensures_p(prefix))) {
        None
    } else {
        let s = string_downcase(rt.to_string());
        if ((s == "i64") || (s == "int") || (s == "fixnum")) {
            sym("i64")
        } else if ((s == "str") || (s == "string")) {
            sym("str")
        } else if ((s == "f64") || (s == "float")) {
            sym("f64")
        } else if ((s == "sym") || (s == "symbol")) {
            sym("sym")
        } else {
            None
        }
    }
}

/// Optimize a single-form def body as the return-position root with declared class root-k; same result shape as
/// xao-opt-expr-list.
pub fn xao_opt_root_body(e: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, root_k: Val) -> Val {
    let (oe, _steps, ok, chg, pcert) = xao_optimize_expr_rec_k(e, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, root_k);
    (vec![oe], ok, chg, vec![pcert])
}

/// Extract the declared return type after '->' from a parsed def/defun header prefix.
pub fn xao_prefix_ret_type(prefix: Val) -> Val {
    if (pairp(prefix) &&
        symbolp(head(prefix)) &&
        (string_downcase(head(prefix).to_string()) == "->") &&
        pairp(tail(prefix))) {
        head(tail(prefix))
    } else {
        None
    }
}

/// Extend lexical shadow and known integer-type maps from a defun's parameter list.
pub fn xao_split_param_info(params: Val, shadow: Val, iv: Val, allow_big: Val) -> Val {
    if params.is_none() {
        (shadow, iv)
    } else {
        let p = head(params);
        let ps = xao_param_sym(p);
        let pt = xao_param_type(p);
        if ps.is_none() {
            xao_split_param_info(tail(params), shadow, iv, allow_big)
        } else {
            let sh1 = map_put(shadow, ps, true);
            let iv1 = if al_truthy(xao_int_type_p(pt)) {
                map_put(iv, ps, (if al_truthy(allow_big) { sym("int") } else { sym("fix") }))
            } else {
                map_del(iv, ps)
            };
            xao_split_param_info(tail(params), sh1, iv1, allow_big)
        }
    }
}

/// Return true if a form head introduces a top-level function definition (defun, defun-local, def, def-).
pub fn xao_defun_head_p(sym_2: Val) -> Val {
    (
        al_eq(sym_2, sym("defun")) ||
        (al_eq(sym_2, sym("defun-local")) || (al_eq(sym_2, sym("def")) || al_eq(sym_2, sym("def-"))))
    )
}

/// Separate leading (requires ...), (ensures ...), and (decreases ...) clauses from a function body.
pub fn xao_split_contracts_loop(rem: Val, prefix: Val) -> Val {
    if (pairp(rem) && pairp(tail(rem)) && pairp(head(rem)) && symbolp(head(head(rem)))) {
        let hn = string_downcase(head(head(rem)).to_string());
        if ((hn == "requires") || (hn == "ensures") || (hn == "decreases")) {
            xao_split_contracts_loop(tail(rem), cons(head(rem), prefix))
        } else {
            (reverse(prefix), rem)
        }
    } else {
        (reverse(prefix), rem)
    }
}

/// Check whether a lowercased capability name after '!' is a valid Alien effect capability.
pub fn xao_cap_name_valid_p(low: Val) -> Val {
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

/// Validate a single capability symbol such as !io, !fs-ro, or !dyn.
pub fn xao_valid_cap_sym_p(sym_2: Val) -> bool {
    if al_truthy(xao_sym_bang_p(sym_2)) {
        {
            let raw = sym_2.to_string();
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            xao_cap_name_valid_p(low)
        }
    } else {
        None
    }
}

/// Validate a capability symbol or an in-scope effect variable !e declared in `epset`.
pub fn xao_valid_cap_sym_with_p(sym_2: Val, epset: Val) -> bool {
    al_or(
        xao_valid_cap_sym_p(sym_2),
        || if al_truthy(xao_eparam_sym_p(sym_2)) {
            ((!epset.is_none()) && epset.contains_key(string_downcase(sym_2.to_string())))
        } else {
            None
        }
    )
}

/// Validate that every element in a parenthesized capability list is a valid builtin cap or in-scope effect variable.
pub fn xao_valid_cap_list_with_p(xs: Val, epset: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xao_valid_cap_sym_with_p(head(xs), epset))) {
        xao_valid_cap_list_with_p(tail(xs), epset)
    } else {
        None
    }
}

/// Validate that every element in a parenthesized capability list is a valid builtin capability symbol.
pub fn xao_valid_cap_list_p(xs: Val) -> bool {
    xao_proper_list_all_p(xs, xao_valid_cap_sym_p)
}

/// Recognize a valid def-header capability spec (single cap/!e or non-empty list of caps/!e) under effect scope `epset`.
pub fn xao_valid_cap_spec_with_p(c0: Val, epset: Val) -> bool {
    al_or(
        xao_valid_cap_sym_with_p(c0, epset),
        || (if pairp(c0) { xao_valid_cap_list_with_p(c0, epset) } else { None })
    )
}

/// Recognize a valid single capability symbol or list of capability symbols in a def header.
pub fn xao_valid_cap_spec_p(c0: Val) -> Val {
    xao_valid_cap_spec_with_p(c0, None)
}

/// Validate the 3rd-argument effect spec of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e).
pub fn xao_valid_fn_eff_spec_p(eff: Val, epset: Val) -> bool {
    if eff.is_none() {
        true
    } else if (symbolp(eff) && (string_downcase(eff.to_string()) == "!pure")) {
        true
    } else if al_truthy(xao_valid_cap_sym_with_p(eff, epset)) {
        true
    } else if (pairp(eff) && al_truthy(xao_valid_cap_list_with_p(eff, epset))) {
        true
    } else {
        None
    }
}

/// Capability slot exactly as the compiler's xa-defun-split-cap reads it: any `!` symbol or a list headed by one
/// (invalid names are its error to report, never body expressions to optimize).
pub fn xao_cap_slot_p(c0: Val) -> bool {
    al_or(xao_sym_bang_p(c0), || (if pairp(c0) { xao_sym_bang_p(head(c0)) } else { None }))
}

/// Return true if a parsed def header prefix includes a capability or effect-variable clause.
pub fn xao_prefix_has_cap_p(prefix: Val, epset: Val) -> bool {
    let rem = if (pairp(prefix) &&
            symbolp(head(prefix)) &&
            (string_downcase(head(prefix).to_string()) == "->") &&
            pairp(tail(prefix))) {
        tail(tail(prefix))
    } else {
        prefix
    };
    if pairp(rem) {
        al_or(xao_valid_cap_spec_with_p(head(rem), epset), || xao_cap_slot_p(head(rem)))
    } else {
        None
    }
}

/// Split optional return type, capability spec, and contract clauses from a defun's executable body, mirroring the
/// compiler's xa-split-defun-sig + xa-split-defun-contracts.
pub fn xao_split_def_parts(rest: Val) -> Val {
    let has_ret = (
        pairp(rest) &&
        (
            symbolp(head(rest)) &&
            (
                (string_downcase(head(rest).to_string()) == "->") &&
                (pairp(tail(rest)) && pairp(tail(tail(rest))))
            )
        )
    );
    let pre0 = (if al_truthy(has_ret) { vec![head(tail(rest)), head(rest)] } else { None });
    let rem0 = (if al_truthy(has_ret) { tail(tail(rest)) } else { rest });
    let has_cap = if pairp(rem0) {
        (if pairp(tail(rem0)) { xao_cap_slot_p(head(rem0)) } else { None })
    } else {
        None
    };
    let pre1 = (if al_truthy(has_cap) { cons(head(rem0), pre0) } else { pre0 });
    let rem1 = (if al_truthy(has_cap) { tail(rem0) } else { rem0 });
    xao_split_contracts_loop(rem1, pre1)
}

/// Split optional return type, capability/effect spec, and contract clauses from a defun's body under `epset`.
pub fn xao_split_def_parts_with(rest: Val, _epset: Val) -> Val {
    xao_split_def_parts(rest)
}

/// Def-tail item some compiler pass may read as header syntax: `->`, a capability slot, or a contract form. The module
/// rewriter (xa-mod-rw-contracts-body) peels a leading contract even when no body form follows it.
pub fn xao_hdr_like_p(x: Val) -> bool {
    if (symbolp(x) && (x.to_string() == "->")) {
        true
    } else {
        al_or(
            xao_cap_slot_p(x),
            || if pairp(x) {
                if symbolp(head(x)) {
                    {
                        let hn = string_downcase(head(x).to_string());
                        ((hn == "requires") || ((hn == "ensures") || (hn == "decreases")))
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

/// Keep a rewritten def tail parsing as before: a first body form newly turned into header-like syntax gets the original
/// first form back, and if the compiler's header split still differs the whole original body is kept.
pub fn xao_def_body_keep_header(prefix: Val, body: Val, obody: Val) -> Val {
    let n0 = xao_proper_list_len(prefix);
    let ob1 = if (pairp(obody) &&
            al_truthy(xao_hdr_like_p(head(obody))) &&
            (!al_truthy(xao_hdr_like_p(head(body))))) {
        cons(head(body), tail(obody))
    } else {
        obody
    };
    let (p1, _b1) = xao_split_def_parts(xao_append_fast(prefix, ob1));
    if (xao_proper_list_len(p1) == n0) {
        ob1
    } else {
        let ob2 = cons(head(body), tail(obody));
        let (p2, _b2) = xao_split_def_parts(xao_append_fast(prefix, ob2));
        if (xao_proper_list_len(p2) == n0) {
            ob2
        } else {
            body
        }
    }
}

/// Validate a type annotation appearing in a lambda param or bind/mv-let binder under effect scope `epset`, rejecting ! unique types.
pub fn xao_binder_type_ok_with_p(ty: Val, epset: Val) -> bool {
    xao_type_expr_loop_eff(vec![cons(ty, true)], None, epset, true)
}

/// Validate a type annotation appearing in a lambda param or bind/mv-let binder without effect params, rejecting ! unique types.
pub fn xao_binder_type_ok_p(ty: Val) -> bool {
    xao_binder_type_ok_with_p(ty, None)
}

/// Validate one bare or typed (sym T) binder for lambda or bind/mv-let under effect scope `epset` (rejecting ! unique types).
pub fn xao_valid_typed_binder_with_p(b: Val, epset: Val) -> bool {
    if (b.is_none() || symbolp(b)) {
        true
    } else if (pairp(b) && al_truthy(xao_list_len_eq(b, 2)) && (head(b).is_none() || symbolp(head(b)))) {
        xao_binder_type_ok_with_p(head(tail(b)), epset)
    } else {
        None
    }
}

/// Validate one bare or typed (sym T) binder for lambda or bind/mv-let without effect params (rejecting ! unique types).
pub fn xao_valid_typed_binder_p(b: Val) -> bool {
    xao_valid_typed_binder_with_p(b, None)
}

/// Validate a proper list of mixed bare and typed (sym T) binders under effect scope `epset`.
pub fn xao_valid_typed_binders_with_p(bs: Val, epset: Val) -> bool {
    if bs.is_none() {
        true
    } else if (pairp(bs) && al_truthy(xao_valid_typed_binder_with_p(head(bs), epset))) {
        xao_valid_typed_binders_with_p(tail(bs), epset)
    } else {
        None
    }
}

/// Validate a proper list of mixed bare and typed (sym T) binders for lambda or bind/mv-let without effect params.
pub fn xao_valid_typed_binders_p(bs: Val) -> bool {
    xao_valid_typed_binders_with_p(bs, None)
}

/// Split a lambda form into (values valid-p params ret-prefix body) under effect scope `epset`, validating typed params and optional -> RetType.
pub fn xao_split_lambda_parts_with(expr: Val, epset: Val) -> Val {
    if (!(pairp(expr) &&
        al_truthy(xao_proper_list_p(expr)) &&
        (xao_proper_list_len(expr) >= 3) &&
        al_truthy(xao_proper_list_p(head(tail(expr)))) &&
        al_truthy(xao_valid_typed_binders_with_p(head(tail(expr)), epset)))) {
        (None, None, None, None)
    } else {
        let params = head(tail(expr));
        let rest = tail(tail(expr));
        if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == "->")) {
            if (pairp(tail(rest)) &&
                pairp(tail(tail(rest))) &&
                al_truthy(xao_binder_type_ok_with_p(head(tail(rest)), epset))) {
                (true, params, vec![head(rest), head(tail(rest))], tail(tail(rest)))
            } else {
                (None, None, None, None)
            }
        } else {
            (true, params, None, rest)
        }
    }
}

/// Split a lambda form into (values valid-p params ret-prefix body) without enclosing effect params.
pub fn xao_split_lambda_parts(expr: Val) -> Val {
    xao_split_lambda_parts_with(expr, None)
}

/// Return true if a lambda form has valid (non-unique) typed/bare params and optional -> RetType under `epset`.
pub fn xao_valid_lambda_form_with_p(expr: Val, epset: Val) -> bool {
    let (ok, _ps, _rp, _body) = xao_split_lambda_parts_with(expr, epset);
    ok
}

/// Return true if a lambda form has valid (non-unique) typed/bare params and a valid optional -> RetType before a non-empty body.
pub fn xao_valid_lambda_form_p(expr: Val) -> bool {
    xao_valid_lambda_form_with_p(expr, None)
}

/// Push let/par-let binding RHS expressions with their enclosing shadow map onto the purity worklist.
pub fn xao_push_bind_vals_sh(binds: Val, sh: Val, stk: Val) -> Val {
    if binds.is_none() {
        stk
    } else {
        let b = head(binds);
        if (pairp(b) && pairp(tail(b))) {
            xao_push_bind_vals_sh(tail(binds), sh, cons(cons(head(tail(b)), sh), stk))
        } else {
            xao_push_bind_vals_sh(tail(binds), sh, stk)
        }
    }
}

/// Add all variable names bound by a let/par-let binding list to the shadow map.
pub fn xao_extend_bind_shadow(binds: Val, sh: Val) -> Val {
    if binds.is_none() {
        sh
    } else {
        let vs = xao_bind_var_sym(head(binds));
        if vs.is_none() {
            xao_extend_bind_shadow(tail(binds), sh)
        } else {
            xao_extend_bind_shadow(tail(binds), map_put(sh, vs, true))
        }
    }
}

/// Push let* binding RHSes and body onto the purity worklist while incrementally updating shadowing.
pub fn xao_push_letstar_sh(binds: Val, sh: Val, body: Val, stk: Val) -> Val {
    if binds.is_none() {
        xao_push_exprs_sh(body, sh, stk)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        let stk1 = (if (pairp(b) && pairp(tail(b))) { cons(cons(head(tail(b)), sh), stk) } else { stk });
        let sh1 = (if vs.is_none() { sh } else { map_put(sh, vs, true) });
        xao_push_letstar_sh(tail(binds), sh1, body, stk1)
    }
}

/// Push a list of expressions paired with a shared shadow map onto the purity worklist.
pub fn xao_push_exprs_sh<A, B>(exprs: Vec<A>, sh: B, stk: Vec<(A, B)>) -> Vec<(A, B)> {
    if exprs.is_none() {
        stk
    } else {
        xao_push_exprs_sh(tail(exprs), sh, cons(cons(head(exprs), sh), stk))
    }
}

/// Push all subexpressions of cond clauses onto the purity worklist.
pub fn xao_push_cond_clauses_sh(clauses: Val, sh: Val, stk: Val) -> Val {
    if clauses.is_none() {
        stk
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            xao_push_cond_clauses_sh(tail(clauses), sh, xao_push_exprs_sh(cl, sh, stk))
        } else {
            xao_push_cond_clauses_sh(tail(clauses), sh, stk)
        }
    }
}

/// Push case branch body expressions (skipping literal match keys) onto the purity worklist.
pub fn xao_push_case_clauses_sh(clauses: Val, sh: Val, stk: Val) -> Val {
    if clauses.is_none() {
        stk
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            xao_push_case_clauses_sh(tail(clauses), sh, xao_push_exprs_sh(tail(cl), sh, stk))
        } else {
            xao_push_case_clauses_sh(tail(clauses), sh, stk)
        }
    }
}

/// Return true if an expression is a non-zero integer literal (making / and mod safe from division by zero).
pub fn xao_nonzero_int_lit_p(x: Val) -> Val {
    (numberp(x) && ((!f64p(x)) && (!(x == 0))))
}

/// Verify that a let/let* binding list consists solely of well-formed 2-element (var rhs) entries.
pub fn xao_valid_let_binds_p(binds: Val) -> Val {
    if binds.is_none() {
        true
    } else if (!pairp(binds)) {
        None
    } else {
        let b = head(binds);
        if (pairp(b) && al_truthy(xao_list_len_eq(b, 2)) && (!xao_bind_var_sym(b).is_none())) {
            xao_valid_let_binds_p(tail(binds))
        } else {
            None
        }
    }
}

/// Verify that every cond clause is a non-empty proper list.
pub fn xao_valid_cond_clauses_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else if (!pairp(clauses)) {
        None
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            xao_valid_cond_clauses_p(tail(clauses))
        } else {
            None
        }
    }
}

/// Verify that every case clause is a proper list with at least a key and body expression.
pub fn xao_valid_case_clauses_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else if (!pairp(clauses)) {
        None
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            xao_valid_case_clauses_p(tail(clauses))
        } else {
            None
        }
    }
}

/// Split a match/recv-match clause into pattern, optional :when guard, and body expressions.
pub fn xao_split_match_clause(cl: Val) -> Val {
    let pat = head(cl);
    let crest = tail(cl);
    if (pairp(crest) &&
        symbolp(head(crest)) &&
        (string_downcase(head(crest).to_string()) == ":when") &&
        pairp(tail(crest)) &&
        pairp(tail(tail(crest)))) {
        (pat, true, head(tail(crest)), tail(tail(crest)), head(crest))
    } else {
        (pat, None, None, crest, None)
    }
}

/// Verify that every match clause is well-formed, including any :when guard and body.
pub fn xao_valid_match_clauses_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else if (!pairp(clauses)) {
        None
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            let crest = tail(cl);
            if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
                if (pairp(tail(crest)) && pairp(tail(tail(crest)))) {
                    xao_valid_match_clauses_p(tail(clauses))
                } else {
                    None
                }
            } else {
                xao_valid_match_clauses_p(tail(clauses))
            }
        } else {
            None
        }
    }
}

/// Push match guards and bodies onto the purity worklist with pattern-bound variables shadowed.
pub fn xao_push_match_clauses_sh(clauses: Val, sh: Val, stk: Val) -> Val {
    if clauses.is_none() {
        stk
    } else {
        let cl = head(clauses);
        let (pat, has_g, guard, body, _wkw) = xao_split_match_clause(cl);
        let pvars = xao_collect_match_pat_vars(pat, None);
        let csh = xao_shadow_add_syms(pvars, sh);
        let stk1 = xao_push_exprs_sh(body, csh, stk);
        let stk2 = (if al_truthy(has_g) { cons(cons(guard, csh), stk1) } else { stk1 });
        xao_push_match_clauses_sh(tail(clauses), sh, stk2)
    }
}

/// Iterative shadow- and impurity-aware classifier certifying expressions are non-effectful (totality is checked separately by xao-total-expr-p).
pub fn xao_pure_expr_loop(stk: Val, impure_fns: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let expr = head(item);
        let sh = tail(item);
        let rem = tail(stk);
        if (!pairp(expr)) {
            xao_pure_expr_loop(rem, impure_fns)
        } else {
            let hd = head(expr);
            if (!symbolp(hd)) {
                None
            } else if al_eq(hd, sym("quote")) {
                xao_pure_expr_loop(rem, impure_fns)
            } else if al_eq(hd, sym("lambda")) {
                if al_truthy(xao_valid_lambda_form_p(expr)) {
                    xao_pure_expr_loop(rem, impure_fns)
                } else {
                    None
                }
            } else if (al_eq(hd, sym("recv-match")) ||
                al_eq(hd, sym("module")) ||
                al_eq(hd, sym("import")) ||
                al_eq(hd, sym("future")) ||
                al_eq(hd, sym("->>"))) {
                None
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && pairp(tail(expr))) {
                let binds = head(tail(expr));
                let body = tail(tail(expr));
                if (al_truthy(xao_proper_list_p(binds)) &&
                    al_truthy(xao_proper_list_p(body)) &&
                    al_truthy(xao_valid_let_binds_p(binds))) {
                    let bsh = xao_extend_bind_shadow(binds, sh);
                    let stk1 = xao_push_exprs_sh(body, bsh, rem);
                    let stk2 = xao_push_bind_vals_sh(binds, sh, stk1);
                    xao_pure_expr_loop(stk2, impure_fns)
                } else {
                    None
                }
            } else if (al_eq(hd, sym("let*")) && pairp(tail(expr))) {
                let binds = head(tail(expr));
                let body = tail(tail(expr));
                if (al_truthy(xao_proper_list_p(binds)) &&
                    al_truthy(xao_proper_list_p(body)) &&
                    al_truthy(xao_valid_let_binds_p(binds))) {
                    xao_pure_expr_loop(xao_push_letstar_sh(binds, sh, body, rem), impure_fns)
                } else {
                    None
                }
            } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
                pairp(tail(expr)) &&
                pairp(tail(tail(expr)))) {
                let vars = head(tail(expr));
                let rhs = nth(2, expr);
                let body = tail(tail(tail(expr)));
                if (al_truthy(xao_proper_list_p(vars)) &&
                    al_truthy(xao_proper_list_p(body)) &&
                    pairp(body) &&
                    al_truthy(xao_valid_typed_binders_p(vars))) {
                    let bsh = xao_shadow_add_params(vars, sh);
                    let stk1 = xao_push_exprs_sh(body, bsh, rem);
                    xao_pure_expr_loop(cons(cons(rhs, sh), stk1), impure_fns)
                } else {
                    None
                }
            } else if al_eq(hd, sym("cond")) {
                if (al_truthy(xao_proper_list_p(tail(expr))) && al_truthy(xao_valid_cond_clauses_p(tail(expr)))) {
                    xao_pure_expr_loop(xao_push_cond_clauses_sh(tail(expr), sh, rem), impure_fns)
                } else {
                    None
                }
            } else if (al_eq(hd, sym("case")) && pairp(tail(expr))) {
                if (al_truthy(xao_proper_list_p(tail(tail(expr)))) &&
                    al_truthy(xao_valid_case_clauses_p(tail(tail(expr))))) {
                    let scrut = head(tail(expr));
                    let stk1 = xao_push_case_clauses_sh(tail(tail(expr)), sh, rem);
                    xao_pure_expr_loop(cons(cons(scrut, sh), stk1), impure_fns)
                } else {
                    None
                }
            } else if (al_eq(hd, sym("match")) && pairp(tail(expr))) {
                if (al_truthy(xao_proper_list_p(tail(tail(expr)))) &&
                    al_truthy(xao_valid_match_clauses_p(tail(tail(expr))))) {
                    let scrut = head(tail(expr));
                    let stk1 = xao_push_match_clauses_sh(tail(tail(expr)), sh, rem);
                    xao_pure_expr_loop(cons(cons(scrut, sh), stk1), impure_fns)
                } else {
                    None
                }
            } else if (al_eq(hd, sym("if")) ||
                al_eq(hd, sym("and")) ||
                al_eq(hd, sym("or")) ||
                al_eq(hd, sym("progn")) ||
                al_eq(hd, sym("with-arena"))) {
                if al_truthy(xao_proper_list_p(tail(expr))) {
                    xao_pure_expr_loop(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns)
                } else {
                    None
                }
            } else if (sh.contains_key(hd) || ((!impure_fns.is_none()) && impure_fns.contains_key(hd))) {
                None
            } else if ((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) &&
                al_truthy(xao_list_len_eq(tail(expr), 2)) &&
                al_truthy(xao_nonzero_int_lit_p(nth(2, expr)))) {
                xao_pure_expr_loop(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns)
            } else if al_truthy(xao_pure_op_p(hd)) {
                if al_truthy(xao_proper_list_p(tail(expr))) {
                    xao_pure_expr_loop(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Check expression purity under a given lexical shadow map and interprocedural impure-function set.
pub fn xao_pure_expr_sh_p(expr: Val, sh: Val, impure_fns: Val) -> Val {
    xao_pure_expr_loop(vec![cons(expr, sh)], impure_fns)
}

/// Check expression purity with an empty shadow map and a given interprocedural impure-function set.
pub fn xao_pure_expr_with_p(expr: Val, impure_fns: Val) -> Val {
    xao_pure_expr_loop(vec![cons(expr, HashMap::new())], impure_fns)
}

/// Check expression purity using only built-in pure operators and empty shadowing.
pub fn xao_pure_expr_p(expr: Val) -> Val {
    xao_pure_expr_loop(vec![cons(expr, HashMap::new())], None)
}

/// Inter-procedural impurity fixpoint across top-level def/defun forms in a program
pub fn xao_scan_defuns_impure_pass_mod(forms: Vec<Val>, mod_pfx: Val, imp: XaoSymSet, chg: bool) -> (bool, XaoSymSet) {
    if forms.is_none() {
        cons(chg, imp)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            (xao_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let mpfx = string_downcase(head(tail(f)).to_string());
            let sub = xao_scan_defuns_impure_pass_mod(tail(tail(f)), mpfx, imp, chg);
            xao_scan_defuns_impure_pass_mod(tail(forms), mod_pfx, tail(sub), (if al_truthy(chg) { chg } else { head(sub) }))
        } else if (pairp(f) &&
            al_truthy(xao_defun_head_p(head(f))) &&
            (xao_proper_list_len(f) >= 4) &&
            al_truthy(xao_fn_hdr_valid_p(head(tail(f))))) {
            let fhdr = head(tail(f));
            let fname = xao_fn_hdr_name(fhdr);
            let eparams = xao_fn_hdr_eparams(fhdr);
            let epset = xao_eparams_set(eparams, HashMap::new());
            let qsym = if mod_pfx.is_none() {
                fname
            } else {
                string_to_symbol(concat(mod_pfx, "/", string_downcase(fname.to_string())))
            };
            let params = nth(2, f);
            if (imp.contains_key(fname) && imp.contains_key(qsym)) {
                xao_scan_defuns_impure_pass_mod(tail(forms), mod_pfx, imp, chg)
            } else {
                let (pre, body) = xao_split_def_parts_with(tail(tail(tail(f))), epset);
                let sh = if al_truthy(xao_proper_list_p(params)) {
                    xao_shadow_add_params(params, HashMap::new())
                } else {
                    HashMap::new()
                };
                let has_eff = (if (!eparams.is_none()) { true } else { xao_prefix_has_cap_p(pre, epset) });
                if (has_eff.is_none() && al_truthy(xao_pure_expr_loop(xao_push_exprs_sh(body, sh, None), imp))) {
                    xao_scan_defuns_impure_pass_mod(tail(forms), mod_pfx, imp, chg)
                } else {
                    xao_scan_defuns_impure_pass_mod(tail(forms), mod_pfx, map_put(map_put(imp, fname, true), qsym, true), true)
                }
            }
        } else {
            xao_scan_defuns_impure_pass_mod(tail(forms), mod_pfx, imp, chg)
        }
    }
}

/// Run one top-level pass marking functions with impure bodies in the interprocedural impurity map.
pub fn xao_scan_defuns_impure_pass(forms: Vec<Val>, imp: XaoSymSet, chg: bool) -> (bool, XaoSymSet) {
    xao_scan_defuns_impure_pass_mod(forms, None, imp, chg)
}

/// Iterate the interprocedural impurity scan until fixed point or pass cap.
pub fn xao_find_impure_defuns_loop(forms: Vec<Val>, imp: XaoSymSet, lim: i64) -> XaoSymSet {
    if (lim <= 0) {
        imp
    } else {
        let res = xao_scan_defuns_impure_pass(forms, imp, None);
        if head(res).is_none() {
            tail(res)
        } else {
            xao_find_impure_defuns_loop(forms, tail(res), al_wrap((lim - 1)))
        }
    }
}

/// Compute the set of top-level and module-qualified functions that may have side effects.
pub fn xao_find_impure_defuns(forms: Vec<Val>) -> XaoSymSet {
    xao_find_impure_defuns_loop(forms, HashMap::new(), 16)
}

/// Recursively compile each argument pattern of an operator application pattern.
pub fn xao_compile_pat_args(args: Val, vars: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        xao_compile_pat_args(tail(args), vars, cons(xao_compile_pat(head(args), vars), acc))
    }
}

/// Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes.
pub fn xao_compile_pat(sexp: Val, vars: Val) -> Val {
    if (symbolp(sexp) && al_truthy(member(sexp, vars))) {
        cons(sym("pvar"), sexp)
    } else if (!pairp(sexp)) {
        cons(sym("plit"), sexp)
    } else if (symbolp(head(sexp)) && al_eq(head(sexp), sym("quote"))) {
        cons(sym("plit"), sexp)
    } else if (symbolp(head(sexp)) && al_truthy(xao_proper_list_p(sexp))) {
        vec![sym("papp"), head(sexp), xao_compile_pat_args(tail(sexp), vars, None)]
    } else {
        cons(sym("plit"), sexp)
    }
}

/// Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops.
pub fn xao_pat_var_seq_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else {
        let p = head(stk);
        let rem = tail(stk);
        let tag = head(p);
        if al_eq(tag, sym("pvar")) {
            xao_pat_var_seq_loop(rem, cons(tail(p), acc))
        } else if al_eq(tag, sym("papp")) {
            xao_pat_var_seq_loop(xao_append_fast(nth(2, p), rem), acc)
        } else {
            xao_pat_var_seq_loop(rem, acc)
        }
    }
}

/// Return the ordered sequence of pattern variable occurrences in a compiled pattern.
pub fn xao_pat_var_seq(pat: Val) -> Val {
    xao_pat_var_seq_loop(vec![pat], None)
}

/// Count total nodes in a compiled pattern using an explicit stack.
pub fn xao_pat_size_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if al_eq(head(p), sym("papp")) {
            xao_pat_size_loop(xao_append_fast(nth(2, p), rem), al_wrap((acc + 1)))
        } else {
            xao_pat_size_loop(rem, al_wrap((acc + 1)))
        }
    }
}

/// Return the AST node size of a compiled pattern for tiered rewrite scheduling.
pub fn xao_pat_size(pat: Val) -> Val {
    xao_pat_size_loop(vec![pat], 0)
}

/// Deduplicate a list of symbols while preserving first-occurrence order.
pub fn xao_uniq_syms_loop(xs: XaoSymList, acc: XaoSymList) -> XaoSymList {
    if xs.is_none() {
        reverse(acc)
    } else {
        xao_uniq_syms_loop(tail(xs), xao_add_uniq_sym(head(xs), acc))
    }
}

/// Check that every required element appears in a list of available elements.
pub fn xao_all_in_list_p<A>(need: Vec<A>, have: Vec<A>) -> bool {
    if need.is_none() {
        true
    } else if al_truthy(member(head(need), have)) {
        xao_all_in_list_p(tail(need), have)
    } else {
        None
    }
}

/// Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards.
pub fn xao_make_law_ex(name: Symbol, is_bidi: bool, vars: XaoSymList, lhs_sexp: Val, rhs_sexp: Val, fpure: XaoSymList, bpure: XaoSymList, fwd_reqs: XaoReqList, bwd_reqs: XaoReqList) -> Vec<Val> {
    let plhs = xao_compile_pat(lhs_sexp, vars);
    let prhs = xao_compile_pat(rhs_sexp, vars);
    let lseq = xao_pat_var_seq(plhs);
    let rseq = xao_pat_var_seq(prhs);
    let luniq = xao_uniq_syms_loop(lseq, None);
    let runiq = xao_uniq_syms_loop(rseq, None);
    let allv = xao_uniq_syms_loop(xao_append_fast(luniq, runiq), None);
    let lsz = xao_pat_size(plhs);
    let rsz = xao_pat_size(prhs);
    vec![name, is_bidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, fwd_reqs, bwd_reqs]
}

/// Build (var . total) guard requirements for every variable in `vars`.
pub fn xao_total_reqs_for_vars(vars: XaoSymList, acc: XaoReqList) -> XaoReqList {
    if vars.is_none() {
        reverse(acc)
    } else {
        xao_total_reqs_for_vars(tail(vars), cons(cons(head(vars), sym("total")), acc))
    }
}

/// Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated.
pub fn xao_make_law(name: Symbol, is_bidi: bool, vars: XaoSymList, lhs_sexp: Val, rhs_sexp: Val) -> Vec<Val> {
    let plhs = xao_compile_pat(lhs_sexp, vars);
    let prhs = xao_compile_pat(rhs_sexp, vars);
    let lseq = xao_pat_var_seq(plhs);
    let rseq = xao_pat_var_seq(prhs);
    let luniq = xao_uniq_syms_loop(lseq, None);
    let runiq = xao_uniq_syms_loop(rseq, None);
    let allv = xao_uniq_syms_loop(xao_append_fast(luniq, runiq), None);
    let same_seq = (lseq == rseq);
    let fpure = (if al_truthy(same_seq) { None } else { allv });
    let bpure = (if al_truthy(same_seq) { None } else { allv });
    let treqs = (if al_truthy(same_seq) { None } else { xao_total_reqs_for_vars(allv, None) });
    let lsz = xao_pat_size(plhs);
    let rsz = xao_pat_size(prhs);
    vec![name, is_bidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, treqs, treqs]
}

/// Return the symbol name of a compiled rewrite law.
pub fn xao_law_name(law: Vec<Val>) -> Symbol {
    al_at(law, 0)
}

/// Return true if a compiled rewrite law is bidirectional.
pub fn xao_law_bidi(law: Vec<Val>) -> bool {
    al_at(law, 1)
}

/// Return the deduplicated pattern variable list of a compiled law.
pub fn xao_law_vars(law: Vec<Val>) -> XaoSymList {
    al_at(law, 2)
}

/// Return the compiled LHS pattern of a rewrite law.
pub fn xao_law_lhs(law: Vec<Val>) -> Val {
    al_at(law, 3)
}

/// Return the compiled RHS pattern of a rewrite law.
pub fn xao_law_rhs(law: Vec<Val>) -> Val {
    al_at(law, 4)
}

/// Return the list of pattern variables that must be pure for forward (LHS->RHS) application.
pub fn xao_law_fwd_pure(law: Vec<Val>) -> XaoSymList {
    al_at(law, 5)
}

/// Return the list of pattern variables that must be pure for backward (RHS->LHS) application.
pub fn xao_law_bwd_pure(law: Vec<Val>) -> XaoSymList {
    al_at(law, 6)
}

/// Return the compiled LHS pattern node size.
pub fn xao_law_lhs_sz(law: Vec<Val>) -> i64 {
    al_at(law, 7)
}

/// Return the compiled RHS pattern node size.
pub fn xao_law_rhs_sz(law: Vec<Val>) -> i64 {
    al_at(law, 8)
}

/// Return type/totality guard requirements for forward (LHS->RHS) law application.
pub fn xao_law_fwd_reqs(law: Vec<Val>) -> XaoReqList {
    if (law.len() >= 11) {
        al_at(law, 9)
    } else {
        None
    }
}

/// Return type/totality guard requirements for backward (RHS->LHS) law application.
pub fn xao_law_bwd_reqs(law: Vec<Val>) -> XaoReqList {
    al_vec_get_or(law, 10, None)
}

/// Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables.
pub fn xao_dir_safe_p(pat: Val, repl: Val) -> bool {
    if al_eq(head(pat), sym("pvar")) {
        None
    } else {
        let lv = xao_pat_var_seq(pat);
        let rv = xao_pat_var_seq(repl);
        xao_all_in_list_p(rv, lv)
    }
}

/// Insert compiled laws into a linear HAMT map keyed by law name.
pub fn xao_build_law_map_loop(laws: Vec<Vec<Val>>, m: XaoUniqLawMap) -> XaoUniqLawMap {
    if laws.is_none() {
        m
    } else {
        let law = head(laws);
        xao_build_law_map_loop(tail(laws), map_put(m, xao_law_name(law), law))
    }
}

/// Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter.
pub fn xao_build_law_map(laws: Vec<Vec<Val>>) -> XaoLawMap {
    xao_build_law_map_loop(laws, HashMap::new())
}

/// Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression.
pub fn xao_parse_law_form(form: Val) -> Val {
    if (!(pairp(form) && al_truthy(xao_list_len_eq(form, 5)))) {
        cons(None, concat("invalid law form (expected 5 elements): ", format_sexp(form)))
    } else {
        let hd = nth(0, form);
        let name = nth(1, form);
        let vars = nth(2, form);
        let lhs = nth(3, form);
        let rhs = nth(4, form);
        if (!(al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")))) {
            cons(None, concat("expected law or bidi-law, got: ", format_sexp(hd)))
        } else if (!symbolp(name)) {
            cons(None, concat("law name must be symbol: ", format_sexp(name)))
        } else if (!(al_truthy(xao_proper_list_p(vars)) && al_truthy(xao_all_symbols_p(vars)))) {
            cons(None, concat("law vars must be symbol list: ", format_sexp(vars)))
        } else {
            let is_bidi = al_eq(hd, sym("bidi-law"));
            let law = xao_make_law(name, is_bidi, vars, lhs, rhs);
            if (!(al_truthy(xao_dir_safe_p(xao_law_lhs(law), xao_law_rhs(law))))) {
                cons(None, concat("unsafe law LHS->RHS (bare var or unbound RHS var): ", name.to_string()))
            } else if (al_truthy(is_bidi) && (!(al_truthy(xao_dir_safe_p(xao_law_rhs(law), xao_law_lhs(law)))))) {
                cons(None, concat("unsafe bidi-law RHS->LHS: ", name.to_string()))
            } else {
                cons(true, law)
            }
        }
    }
}

/// Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
/// with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
/// fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
/// from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
/// pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
/// operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
/// This is a sanity filter, NOT a proof.
/// Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
pub fn xao_ls_pow2(k: Val) -> Val {
    if (k <= 0) {
        1
    } else if (k < 60) {
        al_wrap((1 << (k & 63)))
    } else if (k == 60) {
        1152921504606846976
    } else if (k == 61) {
        2305843009213693952
    } else if (k == 62) {
        4611686018427387904
    } else {
        (2 * xao_ls_pow2(al_wrap((k - 1))))
    }
}

/// Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing.
pub fn xao_ls_fix_wrap(v: Val) -> Val {
    (al_mod((v + 1152921504606846976), 2305843009213693952) - 1152921504606846976)
}

/// Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker.
pub fn xao_ls_fix_op_p(op: Val) -> Val {
    (
        al_eq(op, sym("fx+")) ||
        (
            al_eq(op, sym("fx-")) ||
            (
                al_eq(op, sym("fx*")) ||
                (al_eq(op, sym("fxand")) || (al_eq(op, sym("fxor")) || al_eq(op, sym("fxxor"))))
            )
        )
    )
}

/// Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable.
pub fn xao_ls_eval_args(args: Val, env: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let r = xao_ls_eval(head(args), env);
        if r.is_none() {
            None
        } else {
            xao_ls_eval_args(tail(args), env, cons(tail(r), acc))
        }
    }
}

/// Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker.
pub fn xao_ls_fold(op: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if al_eq(op, sym("+")) {
        xao_ls_fold(op, tail(xs), (acc + head(xs)))
    } else if al_eq(op, sym("-")) {
        xao_ls_fold(op, tail(xs), (acc - head(xs)))
    } else if al_eq(op, sym("*")) {
        xao_ls_fold(op, tail(xs), (acc * head(xs)))
    } else {
        acc
    }
}

/// Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing.
pub fn xao_ls_apply(op: Val, vs: Val) -> Val {
    if vs.is_none() {
        None
    } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) && tail(vs).is_none()) {
        if al_eq(op, sym("-")) {
            cons(true, (0 - head(vs)))
        } else {
            cons(true, head(vs))
        }
    } else if (al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) {
        cons(true, xao_ls_fold(op, tail(vs), head(vs)))
    } else if al_truthy(xao_ls_fix_op_p(op)) {
        if (pairp(tail(vs)) && tail(tail(vs)).is_none()) {
            let a = xao_ls_fix_wrap(head(vs));
            let b = xao_ls_fix_wrap(head(tail(vs)));
            cons(
                true,
                (if al_eq(op, sym("fx+")) { xao_ls_fix_wrap((a + b)) } else { (if al_eq(op, sym("fx-")) { xao_ls_fix_wrap((a - b)) } else { (if al_eq(op, sym("fx*")) { xao_ls_fix_wrap((a * b)) } else { (if al_eq(op, sym("fxand")) { (a & b) } else { (if al_eq(op, sym("fxor")) { (a | b) } else { (a ^ b) }) }) }) }) })
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// pat: compiled pattern; returns (cons t int) or nil when not evaluable
pub fn xao_ls_eval(pat: Val, env: Val) -> Val {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        let v = env.get(tail(pat));
        if v.is_none() {
            None
        } else {
            cons(true, head(v))
        }
    } else if al_eq(tag, sym("plit")) {
        if al_truthy(xao_int_lit_p(tail(pat))) {
            cons(true, tail(pat))
        } else {
            None
        }
    } else if al_eq(tag, sym("papp")) {
        let vs = xao_ls_eval_args(nth(2, pat), env, None);
        if (vs.is_none() && (!(nth(2, pat)).is_none())) {
            None
        } else {
            xao_ls_apply(nth(1, pat), vs)
        }
    } else {
        None
    }
}

/// first thing in pat the evaluator cannot handle (operator name / literal text), or nil
pub fn xao_ls_unsupported_args(args: Val) -> Val {
    if args.is_none() {
        None
    } else {
        let r = xao_ls_unsupported(head(args));
        if al_truthy(r) {
            r
        } else {
            xao_ls_unsupported_args(tail(args))
        }
    }
}

/// Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate.
pub fn xao_ls_unsupported(pat: Val) -> Val {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        None
    } else if al_eq(tag, sym("plit")) {
        if al_truthy(xao_int_lit_p(tail(pat))) {
            None
        } else {
            format_sexp(tail(pat))
        }
    } else if al_eq(tag, sym("papp")) {
        let op = nth(1, pat);
        if (al_eq(op, sym("+")) ||
            al_eq(op, sym("-")) ||
            al_eq(op, sym("*")) ||
            al_truthy(xao_ls_fix_op_p(op))) {
            xao_ls_unsupported_args(nth(2, pat))
        } else {
            op.to_string()
        }
    } else {
        "?"
    }
}

/// value pool for sampling: index -> integer
pub fn xao_ls_special(k: Val) -> Val {
    let m = al_mod(k, 12);
    if (m == 0) {
        0
    } else if (m == 1) {
        1
    } else if (m == 2) {
        -1
    } else if (m == 3) {
        1152921504606846975
    } else if (m == 4) {
        -1152921504606846976
    } else if (m == 5) {
        1152921504606846974
    } else if (m == 6) {
        -1152921504606846975
    } else if (m == 7) {
        2305843009213693952
    } else if (m == 8) {
        4611686018427387904
    } else if (m == 9) {
        2
    } else if (m == 10) {
        -2
    } else {
        1073741824
    }
}

/// Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values.
pub fn xao_ls_sample(s2: Val, s3: Val) -> Val {
    let kind = al_mod(al_div(s2, 16), 5);
    let sel = al_mod(al_div(s2, 4096), 4096);
    if (kind == 0) {
        (al_mod(sel, 41) - 20)
    } else if (kind == 1) {
        xao_ls_special(sel)
    } else if (kind == 2) {
        let p = xao_ls_pow2(al_mod(sel, 63));
        let d = (al_mod(al_div(sel, 64), 3) - 1);
        let v = (p + d);
        if (al_mod(al_div(sel, 256), 2) == 0) {
            v
        } else {
            (0 - v)
        }
    } else if (kind == 3) {
        xao_ls_fix_wrap(((s3 * 1073741824) + s2))
    } else {
        (al_mod(sel, 9) - 4)
    }
}

/// Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law.
pub fn xao_ls_assign(vars: Val, seed: Val, env: Val) -> Val {
    if vars.is_none() {
        env
    } else {
        let s2 = al_mod(((seed * 1103515245) + 12345), 2147483648);
        let s3 = al_mod(((s2 * 1103515245) + 12345), 2147483648);
        let v = xao_ls_sample(s2, s3);
        xao_ls_assign(tail(vars), s3, map_put(env, head(vars), vec![v]))
    }
}

/// Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable).
pub fn xao_ls_trial(law: Val, i: Val) -> Val {
    let env = xao_ls_assign(xao_law_vars(law), (977 + (i * 7919)), HashMap::new());
    let l = xao_ls_eval(xao_law_lhs(law), env);
    let r = xao_ls_eval(xao_law_rhs(law), env);
    if (l.is_none() || r.is_none()) {
        0
    } else if (tail(l) == tail(r)) {
        1
    } else {
        -1
    }
}

/// returns nil when ok / not checkable, else an error string
pub fn xao_law_sanity_loop(law: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let r = xao_ls_trial(law, i);
        if (r == -1) {
            concat("custom law ", xao_law_name(law).to_string(), " rejected: its two sides differ on an integer assignment (randomised differential check)")
        } else if (r == 0) {
            None
        } else {
            xao_law_sanity_loop(law, al_wrap((i + 1)), n)
        }
    }
}

/// Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws.
pub fn xao_law_sanity(law: Val) -> Val {
    xao_law_sanity_loop(law, 0, 512)
}

/// stderr note for a law the check cannot evaluate (it stays trusted)
// !caps: (!io !fs)
pub fn xao_law_unchecked_note(law: Val) -> Val {
    let u = {
        let a = xao_ls_unsupported(xao_law_lhs(law));
        if al_truthy(a) {
            a
        } else {
            xao_ls_unsupported(xao_law_rhs(law))
        }
    };
    if u.is_none() {
        None
    } else {
        xao_write_stderr(concat("custom law ", xao_law_name(law).to_string(), ": not checked (uses unsupported operator ", u, "); trusted\n"))
    }
}

/// Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check.
pub fn xao_parse_law_forms_loop(forms: Vec<Val>, bmap: XaoSymSet, acc: Vec<Vec<Val>>) -> (bool, Val) {
    if forms.is_none() {
        cons(true, reverse(acc))
    } else {
        xao_let_ok(law(xao_parse_law_form(head(forms)))(), {
            let lname = xao_law_name(law);
            if (al_eq(lname, sym("const-fold")) || bmap.contains_key(lname)) {
                cons(None, concat("custom law name collides with built-in law: ", lname.to_string()))
            } else {
                let bad = xao_law_sanity(law);
                if bad.is_none() {
                    xao_parse_law_forms_loop(tail(forms), bmap, cons(law, acc))
                } else {
                    cons(None, bad)
                }
            }
        })
    }
}

/// Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists.
pub fn xao_parse_law_forms(forms: Vec<Val>) -> (bool, Val) {
    let bad = xao_improper_code(forms);
    if (!bad.is_none()) {
        cons(None, concat("invalid law form (improper/dotted list not allowed): ", format_sexp(bad)))
    } else {
        xao_parse_law_forms_loop(forms, xao_builtin_law_names_map(), None)
    }
}

/// Read, parse, and sanity-check a custom --laws file.
// !caps: (!fs-ro !try)
pub fn xao_load_laws_file(path: String) -> (bool, Val) {
    if (!al_truthy(xao_regular_file_p(path))) {
        cons(None, concat("laws file not found: ", path))
    } else {
        let rd = xa_try(
            (|| {
                read_file(path)
            })
        );
        if (!(al_eq(al_at(rd, 0), sym("ok")))) {
            cons(None, concat("cannot read file: ", path))
        } else {
            let pres = xao_parse_lisp(al_at(rd, 1));
            if head(pres).is_none() {
                cons(None, concat("failed to parse laws file ", path, ": ", tail(pres)))
            } else {
                xao_parse_law_forms(tail(pres))
            }
        }
    }
}

/// Emit the name-only view from the same declarations without expanding the law forms.
// macro
pub fn xao_law_suite_names(laws: Val) -> Val {
    if laws.is_none() {
        None
    } else {
        vec![sym("cons"), vec![sym("quote"), head(tail(head(laws)))], vec![sym("xao-law-suite-names"), unquote_splicing(tail(laws))]]
    }
}

/// Preserve the original law construction while deriving the name list from the same declarations.
// macro
pub fn xao_builtin_law_suite(bindings: Val, laws: Val) -> Val {
    vec![sym("progn"), vec![sym("def"), sym("xao-builtin-law-names"), None, vec![sym("xao-law-suite-names"), unquote_splicing(laws)]], vec![sym("def"), sym("xao-builtin-laws"), None, vec![sym("let"), bindings, vec![sym("list"), unquote_splicing(laws)]]]]
}

/// Return true if an operator supports constant folding in the e-graph and proof verifier: fixnum ops only, since the
/// compiler types generic + - * results as `any` and a folded i64 literal could expose a static type error.
pub fn xao_const_fold_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fx+") {
        true
    } else if __xar_case_k == sym("fx-") {
        true
    } else if __xar_case_k == sym("fx*") {
        true
    } else {
        None
    }
}

/// Folding to a boxed literal can change identity through constant pooling.
pub fn xao_fold_fixnum_result(r: Val) -> Val {
    if al_truthy(xao_fixnum_fits(r)) {
        cons(true, r)
    } else {
        cons(None, None)
    }
}

/// Evaluate a binary fixnum-op constant fold when both operands are integers and the result fits in a tagged fixnum
/// (generic + - * never fold: see xao-const-fold-op-p).
pub fn xao_eval_const_fold(op: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(xao_int_lit_p(a)) && al_truthy(xao_int_lit_p(b)))) {
        cons(None, None)
    } else {
        let __xar_case_k = op;
        if __xar_case_k == sym("fx+") {
            xao_fold_fx_bin(_plus_, a, b)
        } else if __xar_case_k == sym("fx-") {
            xao_fold_fx_bin(_wild, a, b)
        } else if __xar_case_k == sym("fx*") {
            xao_fold_fx_bin(_star_, a, b)
        } else {
            cons(None, None)
        }
    }
}

/// Generic + - * fold for the root exception and proof emission only (the compiler types generic arithmetic as `any`,
/// so a folded fixnum literal is safe only where the declared return type is i64).
pub fn xao_eval_generic_fold(op: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(xao_int_lit_p(a)) && al_truthy(xao_int_lit_p(b)))) {
        cons(None, None)
    } else {
        let __xar_case_k = op;
        if __xar_case_k == sym("+") {
            xao_fold_fixnum_result((a + b))
        } else if __xar_case_k == sym("-") {
            xao_fold_fixnum_result((a - b))
        } else if __xar_case_k == sym("*") {
            xao_fold_fixnum_result((a * b))
        } else {
            cons(None, None)
        }
    }
}

/// Match a list of compiled patterns pointwise against a list of S-expression arguments.
pub fn xao_match_sexp_list(pats: Val, exprs: Val, env: Val) -> Val {
    if (pats.is_none() && exprs.is_none()) {
        cons(true, env)
    } else if (pats.is_none() || exprs.is_none()) {
        None
    } else {
        let r1 = xao_match_sexp(head(pats), head(exprs), env);
        if r1.is_none() {
            None
        } else {
            xao_match_sexp_list(tail(pats), tail(exprs), tail(r1))
        }
    }
}

/// Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification.
pub fn xao_match_sexp(pat: Val, expr: Val, env: Val) -> Val {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        let v = tail(pat);
        if env.contains_key(v) {
            if (env.get(v) == expr) {
                cons(true, env)
            } else {
                None
            }
        } else {
            cons(true, map_put(env, v, expr))
        }
    } else if al_eq(tag, sym("plit")) {
        if (tail(pat) == expr) {
            cons(true, env)
        } else {
            None
        }
    } else if al_eq(tag, sym("papp")) {
        if (pairp(expr) &&
            symbolp(head(expr)) &&
            al_eq(head(expr), nth(1, pat)) &&
            al_truthy(xao_proper_list_p(tail(expr)))) {
            xao_match_sexp_list(nth(2, pat), tail(expr), env)
        } else {
            None
        }
    } else {
        None
    }
}

/// Instantiate a list of compiled argument patterns under a matched substitution environment.
pub fn xao_subst_sexp_list(pats: Val, env: Val, acc: Val) -> Val {
    if pats.is_none() {
        cons(true, reverse(acc))
    } else {
        xao_let_ok((v(xao_subst_sexp(head(pats), env)))(), xao_subst_sexp_list(tail(pats), env, cons(v, acc)))
    }
}

/// Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step.
pub fn xao_subst_sexp(pat: Val, env: Val) -> Val {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        let v = tail(pat);
        if env.contains_key(v) {
            cons(true, env.get(v))
        } else {
            cons(None, None)
        }
    } else if al_eq(tag, sym("plit")) {
        cons(true, tail(pat))
    } else if al_eq(tag, sym("papp")) {
        xao_let_ok((args(xao_subst_sexp_list(nth(2, pat), env, None)))(), cons(true, cons(nth(1, pat), args)))
    } else {
        cons(None, None)
    }
}

/// Return true if an expression is an exact integer literal (excluding f64 floats).
pub fn xao_int_lit_p(expr: Val) -> Val {
    (numberp(expr) && (!f64p(expr)))
}

/// Return true if a variable is statically known to hold a 61-bit fixnum.
pub fn xao_var_is_fix_p(s: Symbol, int_vars: XaoSymAnyMap) -> bool {
    let k = al_map_get_or(int_vars, s, None);
    (al_eq(k, sym("fix")) || al_eq(k, true))
}

/// Return true if a variable is statically known to hold an exact integer (fixnum or BigInt).
pub fn xao_var_is_int_p(s: Symbol, int_vars: XaoSymAnyMap) -> bool {
    let k = al_map_get_or(int_vars, s, None);
    (al_eq(k, sym("int")) || (al_eq(k, sym("fix")) || al_eq(k, true)))
}

/// Return true if a variable is statically known to hold a proper list.
pub fn xao_var_is_list_p(s: Symbol, int_vars: XaoSymAnyMap) -> bool {
    al_eq(al_map_get_or(int_vars, s, None), sym("list"))
}

/// Return the final element of a non-empty proper list.
pub fn xao_last_elem<A>(xs: Vec<A>) -> A {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xao_last_elem(tail(xs))
    }
}

/// Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops.
pub fn xao_fix_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fx+") {
        true
    } else if __xar_case_k == sym("fx-") {
        true
    } else if __xar_case_k == sym("fx*") {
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

/// Return true if a unary operator always returns an integer when it does not trap.
pub fn xao_int_ret1_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("len") {
        true
    } else if __xar_case_k == sym("length") {
        true
    } else if __xar_case_k == sym("string-length") {
        true
    } else if __xar_case_k == sym("vec-len") {
        true
    } else if __xar_case_k == sym("map-len") {
        true
    } else if __xar_case_k == sym("char-code") {
        true
    } else {
        None
    }
}

/// Verify that every argument expression produces an exact integer result.
pub fn xao_int_expr_list_p(args: Val, shadow: Val, int_vars: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_int_result_p(head(args), shadow, int_vars)) {
        xao_int_expr_list_p(tail(args), shadow, int_vars)
    } else {
        None
    }
}

/// Conservatively prove that an expression evaluates to an exact integer whenever it does not trap.
pub fn xao_int_result_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if al_truthy(xao_int_lit_p(expr)) {
        true
    } else if symbolp(expr) {
        xao_var_is_int_p(expr, int_vars)
    } else if (pairp(expr) && symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr))) {
        let op = head(expr);
        let alen = xao_proper_list_len(tail(expr));
        if shadow.contains_key(op) {
            None
        } else if al_truthy(xao_fix_op_p(op)) {
            ((alen == 2) || (al_eq(op, sym("fx-")) && (alen == 1)))
        } else if al_truthy(xao_int_ret1_op_p(op)) {
            (alen == 1)
        } else if (al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) {
            if ((alen == 2) || (al_eq(op, sym("-")) && (alen == 1))) {
                xao_int_expr_list_p(tail(expr), shadow, int_vars)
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

/// Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation).
pub fn xao_fix_result_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if al_truthy(xao_int_lit_p(expr)) {
        xao_fixnum_fits(expr)
    } else if symbolp(expr) {
        xao_var_is_fix_p(expr, int_vars)
    } else if (pairp(expr) && symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr))) {
        let op = head(expr);
        let alen = xao_proper_list_len(tail(expr));
        if (!shadow.contains_key(op)) {
            if al_truthy(xao_fix_op_p(op)) {
                ((alen == 2) || (al_eq(op, sym("fx-")) && (alen == 1)))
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

/// Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum.
pub fn xao_total_fix_list_p(args: Val, shadow: Val, int_vars: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_total_fix_p(head(args), shadow, int_vars)) {
        xao_total_fix_list_p(tail(args), shadow, int_vars)
    } else {
        None
    }
}

/// Prove that an expression evaluates without trapping to a 61-bit fixnum.
pub fn xao_total_fix_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if al_truthy(xao_int_lit_p(expr)) {
        xao_fixnum_fits(expr)
    } else if symbolp(expr) {
        xao_var_is_fix_p(expr, int_vars)
    } else if (pairp(expr) && symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr))) {
        let op = head(expr);
        let args = tail(expr);
        if (shadow.contains_key(op) || (!al_truthy(xao_fix_op_p(op)))) {
            None
        } else {
            let alen = xao_proper_list_len(args);
            if ((alen == 2) || (al_eq(op, sym("fx-")) && (alen == 1))) {
                xao_total_fix_list_p(args, shadow, int_vars)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Verify that every expression in a list is both total (trap-free) and produces an exact integer.
pub fn xao_total_int_list_p(args: Val, shadow: Val, int_vars: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_total_int_p(head(args), shadow, int_vars)) {
        xao_total_int_list_p(tail(args), shadow, int_vars)
    } else {
        None
    }
}

/// Prove that an expression evaluates without trapping to an exact integer.
pub fn xao_total_int_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if al_truthy(xao_int_lit_p(expr)) {
        true
    } else if symbolp(expr) {
        xao_var_is_int_p(expr, int_vars)
    } else if (pairp(expr) && symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr))) {
        let op = head(expr);
        let args = tail(expr);
        if shadow.contains_key(op) {
            None
        } else if (al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) {
            let alen = xao_proper_list_len(args);
            if ((alen == 2) || (al_eq(op, sym("-")) && (alen == 1))) {
                xao_total_int_list_p(args, shadow, int_vars)
            } else {
                None
            }
        } else if al_truthy(xao_fix_op_p(op)) {
            let alen = xao_proper_list_len(args);
            if ((alen == 2) || (al_eq(op, sym("fx-")) && (alen == 1))) {
                xao_total_fix_list_p(args, shadow, int_vars)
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

/// Conservatively prove that an expression produces a proper list whenever it does not trap.
pub fn xao_list_result_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if expr.is_none() {
        (!shadow.contains_key(sym("__xa_nil_sym")))
    } else if symbolp(expr) {
        xao_var_is_list_p(expr, int_vars)
    } else if (pairp(expr) && symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr))) {
        let op = head(expr);
        if al_eq(op, sym("quote")) {
            (if al_truthy(xao_list_len_eq(expr, 2)) { xao_proper_list_p(head(tail(expr))) } else { None })
        } else if shadow.contains_key(op) {
            None
        } else if al_eq(op, sym("list")) {
            true
        } else if al_eq(op, sym("reverse")) {
            xao_list_len_eq(tail(expr), 1)
        } else if al_eq(op, sym("cons")) {
            if al_truthy(xao_list_len_eq(tail(expr), 2)) {
                xao_list_result_p(nth(2, expr), shadow, int_vars)
            } else {
                None
            }
        } else if al_eq(op, sym("append")) {
            let args = tail(expr);
            if args.is_none() {
                true
            } else {
                xao_list_result_p(xao_last_elem(args), shadow, int_vars)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Return true if a unary type/boolean predicate never traps on any Alien value.
pub fn xao_total_pred1_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("not") {
        true
    } else if __xar_case_k == sym("null") {
        true
    } else if __xar_case_k == sym("pairp") {
        true
    } else if __xar_case_k == sym("numberp") {
        true
    } else if __xar_case_k == sym("stringp") {
        true
    } else if __xar_case_k == sym("symbolp") {
        true
    } else if __xar_case_k == sym("vecp") {
        true
    } else if __xar_case_k == sym("mapp") {
        true
    } else if __xar_case_k == sym("f64p") {
        true
    } else if __xar_case_k == sym("f32-vecp") {
        true
    } else if __xar_case_k == sym("f64-vecp") {
        true
    } else if __xar_case_k == sym("i32-vecp") {
        true
    } else if __xar_case_k == sym("u8-vecp") {
        true
    } else {
        None
    }
}

/// Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =).
pub fn xao_total_cmp_int_op_p(op: Val) -> Val {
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
    } else {
        None
    }
}

/// Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=).
pub fn xao_total_cmp_fix_op_p(op: Val) -> Val {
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

/// Verify that every expression in a list is guaranteed not to trap.
pub fn xao_total_expr_list_p(args: Val, shadow: Val, int_vars: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_total_expr_p(head(args), shadow, int_vars)) {
        xao_total_expr_list_p(tail(args), shadow, int_vars)
    } else {
        None
    }
}

/// Conservatively prove that an expression terminates without trapping and references only in-scope variables (safe to drop or reorder).
pub fn xao_total_expr_p(expr: Val, shadow: Val, int_vars: Val) -> Val {
    if (!pairp(expr)) {
        if (symbolp(expr) && (!(al_eq(expr, true))) && (!expr.is_none())) {
            (al_eq(al_map_get_or(shadow, expr, None), true) || int_vars.contains_key(expr))
        } else {
            true
        }
    } else if (!(symbolp(head(expr)) && al_truthy(xao_proper_list_p(expr)))) {
        None
    } else {
        let op = head(expr);
        let args = tail(expr);
        if al_eq(op, sym("quote")) {
            true
        } else if al_eq(op, sym("lambda")) {
            xao_valid_lambda_form_p(expr)
        } else if al_eq(op, sym("if")) {
            let alen = xao_proper_list_len(args);
            if ((alen == 2) || (alen == 3)) {
                xao_total_expr_list_p(args, shadow, int_vars)
            } else {
                None
            }
        } else if (al_eq(op, sym("and")) || al_eq(op, sym("or")) || al_eq(op, sym("progn"))) {
            xao_total_expr_list_p(args, shadow, int_vars)
        } else if shadow.contains_key(op) {
            None
        } else {
            let alen = xao_proper_list_len(args);
            if al_truthy(xao_total_pred1_op_p(op)) {
                (if (alen == 1) { xao_total_expr_list_p(args, shadow, int_vars) } else { None })
            } else if (al_eq(op, sym("eq")) ||
                al_eq(op, sym("equal")) ||
                al_eq(op, sym("cons")) ||
                al_eq(op, sym("append"))) {
                (if (alen == 2) { xao_total_expr_list_p(args, shadow, int_vars) } else { None })
            } else if al_eq(op, sym("reverse")) {
                (if (alen == 1) { xao_total_expr_list_p(args, shadow, int_vars) } else { None })
            } else if (al_eq(op, sym("list")) || al_eq(op, sym("vec"))) {
                xao_total_expr_list_p(args, shadow, int_vars)
            } else if (al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) {
                if ((alen == 2) || (al_eq(op, sym("-")) && (alen == 1))) {
                    xao_total_int_list_p(args, shadow, int_vars)
                } else {
                    None
                }
            } else if al_truthy(xao_total_cmp_int_op_p(op)) {
                (if (alen == 2) { xao_total_int_list_p(args, shadow, int_vars) } else { None })
            } else if al_truthy(xao_fix_op_p(op)) {
                if ((alen == 2) || (al_eq(op, sym("fx-")) && (alen == 1))) {
                    xao_total_fix_list_p(args, shadow, int_vars)
                } else {
                    None
                }
            } else if al_truthy(xao_total_cmp_fix_op_p(op)) {
                (if (alen == 2) { xao_total_fix_list_p(args, shadow, int_vars) } else { None })
            } else {
                None
            }
        }
    }
}

/// Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression.
pub fn xao_expr_satisfies_req_p(e: Val, kind: Val, shadow: Val, int_vars: Val) -> Val {
    if al_eq(kind, sym("int")) {
        xao_int_result_p(e, shadow, int_vars)
    } else if al_eq(kind, sym("fix")) {
        xao_fix_result_p(e, shadow, int_vars)
    } else if al_eq(kind, sym("total-int")) {
        xao_total_int_p(e, shadow, int_vars)
    } else if al_eq(kind, sym("total-fix")) {
        xao_total_fix_p(e, shadow, int_vars)
    } else if al_eq(kind, sym("list")) {
        xao_list_result_p(e, shadow, int_vars)
    } else if al_eq(kind, sym("total")) {
        xao_total_expr_p(e, shadow, int_vars)
    } else {
        None
    }
}

/// Return true if any pattern in a list references a lexically shadowed operator or literal symbol.
pub fn xao_pat_uses_shadow_list_p(pats: Val, shadow: Val) -> Val {
    if pats.is_none() {
        None
    } else if al_truthy(xao_pat_uses_shadow_p(head(pats), shadow)) {
        true
    } else {
        xao_pat_uses_shadow_list_p(tail(pats), shadow)
    }
}

/// Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding.
pub fn xao_pat_uses_shadow_p(pat: Val, shadow: Val) -> Val {
    if (shadow.is_none() || (shadow.len() == 0)) {
        None
    } else {
        let tag = head(pat);
        if al_eq(tag, sym("papp")) {
            if shadow.contains_key(nth(1, pat)) {
                true
            } else {
                xao_pat_uses_shadow_list_p(nth(2, pat), shadow)
            }
        } else if al_eq(tag, sym("plit")) {
            let v = tail(pat);
            if v.is_none() {
                shadow.contains_key(sym("__xa_nil_sym"))
            } else if symbolp(v) {
                shadow.contains_key(v)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Verify that every matched variable requiring purity bound a pure expression.
pub fn xao_check_env_pure(pvars: Val, env: Val, impure_fns: Val, shadow: Val) -> Val {
    if pvars.is_none() {
        true
    } else {
        let v = head(pvars);
        if (!env.contains_key(v)) {
            None
        } else if al_truthy(xao_pure_expr_sh_p(env.get(v), shadow, impure_fns)) {
            xao_check_env_pure(tail(pvars), env, impure_fns, shadow)
        } else {
            None
        }
    }
}

/// Verify that every matched variable satisfies its law's type and totality guard requirements.
pub fn xao_check_env_reqs(reqs: Val, env: Val, shadow: Val, int_vars: Val) -> Val {
    if reqs.is_none() {
        true
    } else {
        let rq = head(reqs);
        let v = head(rq);
        let kind = tail(rq);
        if (!env.contains_key(v)) {
            None
        } else if al_truthy(xao_expr_satisfies_req_p(env.get(v), kind, shadow, int_vars)) {
            xao_check_env_reqs(tail(reqs), env, shadow, int_vars)
        } else {
            None
        }
    }
}

/// Built-in laws whose result is statically narrower than the redex: the compiler types and/or forms, car/cdr of a
/// cons, (append nil x) and generic + - * results as `any`, while the result is a typed variable or literal, so the
/// rewrite could expose a static type error in typed or dead code.
pub fn xao_type_narrowing_law_p(rname: Val) -> bool {
    (
        al_eq(rname, sym("and-true")) ||
        (
            al_eq(rname, sym("and-false")) ||
            (
                al_eq(rname, sym("or-false")) ||
                (
                    al_eq(rname, sym("or-true")) ||
                    (
                        al_eq(rname, sym("append-nil-l")) ||
                        (
                            al_eq(rname, sym("car-cons")) ||
                            (
                                al_eq(rname, sym("cdr-cons")) ||
                                (
                                    al_eq(rname, sym("add-zero-r")) ||
                                    (
                                        al_eq(rname, sym("add-zero-l")) ||
                                        (
                                            al_eq(rname, sym("sub-zero-r")) ||
                                            (
                                                al_eq(rname, sym("sub-self")) ||
                                                (
                                                    al_eq(rname, sym("mul-one-r")) ||
                                                    (
                                                        al_eq(rname, sym("mul-one-l")) ||
                                                        (
                                                            al_eq(rname, sym("mul-zero-r")) ||
                                                            (
                                                                al_eq(rname, sym("mul-zero-l")) ||
                                                                (al_eq(rname, sym("add-sub-cancel")) || al_eq(rname, sym("sub-add-cancel")))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Static class the compiler certainly gives an if branch: fixnum literals, fixnum-kind variables (i64/int/fixnum
/// parameters, fixnum lets) and fixnum/length ops are i64, other literals have their own class; nil means unknown.
pub fn xao_branch_class(e: Val, shadow: Val, int_vars: XaoSymAnyMap) -> Val {
    if al_truthy(xao_int_lit_p(e)) {
        if al_truthy(xao_fixnum_fits(e)) {
            sym("i64")
        } else {
            sym("bigint")
        }
    } else if symbolp(e) {
        if al_eq(al_map_get_or(int_vars, e, None), sym("fix")) {
            sym("i64")
        } else {
            None
        }
    } else if numberp(e) {
        sym("f64")
    } else if stringp(e) {
        sym("str")
    } else if al_truthy(xao_fl_form_p(e)) {
        sym("f64")
    } else if (!(pairp(e) && symbolp(head(e)) && al_truthy(xao_proper_list_p(e)))) {
        None
    } else if al_eq(head(e), sym("quote")) {
        if (al_truthy(xao_list_len_eq(e, 2)) && symbolp(head(tail(e))) && (!head(tail(e)).is_none())) {
            sym("sym")
        } else {
            None
        }
    } else if shadow.contains_key(head(e)) {
        None
    } else if al_truthy(xao_fix_op_p(head(e))) {
        if (al_truthy(xao_list_len_eq(e, 3)) ||
            (al_eq(head(e), sym("fx-")) && al_truthy(xao_list_len_eq(e, 2)))) {
            sym("i64")
        } else {
            None
        }
    } else if al_truthy(xao_int_ret1_op_p(head(e))) {
        if al_truthy(xao_list_len_eq(e, 2)) {
            sym("i64")
        } else {
            None
        }
    } else {
        None
    }
}

/// An if-true/if-false rewrite keeps the static type only when both branches are equal or share a certain class
/// (the compiler types (if t a b) as the join of both branches, `any` when they differ).
pub fn xao_if_branches_same_class_p(a: Val, b: Val, shadow: Val, int_vars: XaoSymAnyMap) -> bool {
    if (a == b) {
        true
    } else {
        {
            let ca = xao_branch_class(a, shadow, int_vars);
            ((!ca.is_none()) && al_eq(ca, xao_branch_class(b, shadow, int_vars)))
        }
    }
}

/// Literal, quoted symbol or fixnum variable: statically valid and bound, so dropping it never hides an unbound name
/// or a bad call that made the original fail to compile.
pub fn xao_trivial_term_p(e: Val, shadow: Val, int_vars: XaoSymAnyMap) -> bool {
    if (!(xao_branch_class(e, shadow, int_vars)).is_none()) {
        (if (!pairp(e)) { true } else { al_or(xao_fl_form_p(e), || al_eq(head(e), sym("quote"))) })
    } else {
        None
    }
}

/// if-true/if-false: the kept and dropped branches must share a certain class (the compiler joins them) and the dropped
/// branch must be trivial, or both branches equal.
pub fn xao_if_drop_ok_p(kept: Val, dropped: Val, shadow: Val, int_vars: XaoSymAnyMap) -> bool {
    if (kept == dropped) {
        true
    } else {
        if al_truthy(xao_trivial_term_p(dropped, shadow, int_vars)) {
            xao_if_branches_same_class_p(kept, dropped, shadow, int_vars)
        } else {
            None
        }
    }
}

/// Root exception: at the root of a def body declaring a plain return type of class k, a narrowing rewrite whose result
/// certainly has class k passes the return check, and callers only see the declaration; car/cdr-cons drop trivially.
pub fn xao_root_narrow_ok_p(rname: Val, env: Val, res: Val, shadow: Val, int_vars: XaoSymAnyMap, k: Val) -> bool {
    if (!k.is_none()) {
        if al_eq(xao_branch_class(res, shadow, int_vars), k) {
            (if al_eq(rname, sym("car-cons")) { if env.contains_key(sym("b")) {
                xao_trivial_term_p(env.get(sym("b")), shadow, int_vars)
            } else {
                None
            } } else { (if al_eq(rname, sym("cdr-cons")) { if env.contains_key(sym("a")) {
                xao_trivial_term_p(env.get(sym("a")), shadow, int_vars)
            } else {
                None
            } } else { true }) })
        } else {
            None
        }
    } else {
        None
    }
}

/// Static-type guard for one law instance (env maps law variables to expressions, res is the rewritten result). k is
/// nil (no exception), the declared return class at a def body root, or 'untyped (proof emission of verified steps).
pub fn xao_law_type_ok_k_p(rname: Val, env: Val, res: Val, shadow: Val, int_vars: XaoSymAnyMap, k: Val) -> bool {
    if al_eq(k, sym("untyped")) {
        true
    } else if al_truthy(xao_type_narrowing_law_p(rname)) {
        xao_root_narrow_ok_p(rname, env, res, shadow, int_vars, k)
    } else if al_eq(rname, sym("if-true")) {
        if env.contains_key(sym("a")) {
            if env.contains_key(sym("b")) {
                xao_if_drop_ok_p(env.get(sym("a")), env.get(sym("b")), shadow, int_vars)
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rname, sym("if-false")) {
        if env.contains_key(sym("a")) {
            if env.contains_key(sym("b")) {
                xao_if_drop_ok_p(env.get(sym("b")), env.get(sym("a")), shadow, int_vars)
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

/// Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards.
pub fn xao_verify_root_step(sub_from: Val, sub_to: Val, rule_name: Val, dir: Val, law_map: Val, impure_fns: Val, shadow: Val, int_vars: Val) -> Val {
    xao_verify_root_step_k(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars, None)
}

/// Root step verifier under type mode k (see xao-law-type-ok-k-p); generic + - * folds verify only when k is 'i64
/// (a fixnum result at a declared-i64 def body root) or 'untyped.
pub fn xao_verify_root_step_k(sub_from: Val, sub_to: Val, rule_name: Val, dir: Val, law_map: Val, impure_fns: Val, shadow: Val, int_vars: Val, k: Val) -> Val {
    if al_eq(rule_name, sym("const-fold")) {
        if (al_eq(dir, sym("fwd")) &&
            pairp(sub_from) &&
            al_truthy(xao_list_len_eq(sub_from, 3)) &&
            symbolp(head(sub_from)) &&
            (!shadow.contains_key(head(sub_from)))) {
            let ev0 = xao_eval_const_fold(nth(0, sub_from), nth(1, sub_from), nth(2, sub_from));
            let ev = if (al_truthy(head(ev0)) || (!(al_eq(k, sym("i64")) || al_eq(k, sym("untyped"))))) {
                ev0
            } else {
                xao_eval_generic_fold(nth(0, sub_from), nth(1, sub_from), nth(2, sub_from))
            };
            (if al_truthy(head(ev)) { (numberp(sub_to) && (tail(ev) == sub_to)) } else { None })
        } else {
            None
        }
    } else if (!law_map.contains_key(rule_name)) {
        None
    } else {
        let law = law_map.get(rule_name);
        if (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(law), shadow)) ||
            al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(law), shadow))) {
            None
        } else if al_eq(dir, sym("fwd")) {
            let m = xao_match_sexp(xao_law_lhs(law), sub_from, HashMap::new());
            if m.is_none() {
                None
            } else {
                let env = tail(m);
                if (!(al_truthy(xao_check_env_pure(xao_law_fwd_pure(law), env, impure_fns, shadow)) &&
                    al_truthy(xao_check_env_reqs(xao_law_fwd_reqs(law), env, shadow, int_vars)) &&
                    al_truthy(xao_law_type_ok_k_p(rule_name, env, sub_to, shadow, int_vars, k)))) {
                    None
                } else {
                    let inst = xao_subst_sexp(xao_law_rhs(law), env);
                    (if al_truthy(head(inst)) { (tail(inst) == sub_to) } else { None })
                }
            }
        } else if (al_eq(dir, sym("bwd")) && al_truthy(xao_law_bidi(law))) {
            let m = xao_match_sexp(xao_law_rhs(law), sub_from, HashMap::new());
            if m.is_none() {
                None
            } else {
                let env = tail(m);
                if (!(al_truthy(xao_check_env_pure(xao_law_bwd_pure(law), env, impure_fns, shadow)) &&
                    al_truthy(xao_check_env_reqs(xao_law_bwd_reqs(law), env, shadow, int_vars)) &&
                    al_truthy(xao_law_type_ok_k_p(rule_name, env, sub_to, shadow, int_vars, k)))) {
                    None
                } else {
                    let inst = xao_subst_sexp(xao_law_lhs(law), env);
                    (if al_truthy(head(inst)) { (tail(inst) == sub_to) } else { None })
                }
            }
        } else {
            None
        }
    }
}

/// Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
/// or (cons t (cons a b)) if exactly 1 diff.
pub fn xao_find_single_diff_loop(xs: Val, ys: Val, found: Val) -> Val {
    if (xs.is_none() && ys.is_none()) {
        if found.is_none() {
            None
        } else {
            cons(true, found)
        }
    } else if ((!pairp(xs)) || (!pairp(ys))) {
        None
    } else if (head(xs) == head(ys)) {
        xao_find_single_diff_loop(tail(xs), tail(ys), found)
    } else if (!found.is_none()) {
        None
    } else {
        xao_find_single_diff_loop(tail(xs), tail(ys), cons(head(xs), head(ys)))
    }
}

/// Find the unique differing binding RHS between two structurally identical let binding lists.
pub fn xao_find_single_bind_diff(b1: Val, b2: Val, found: Val) -> Val {
    if (b1.is_none() && b2.is_none()) {
        if found.is_none() {
            None
        } else {
            cons(true, found)
        }
    } else if ((!pairp(b1)) || (!pairp(b2))) {
        None
    } else {
        let p1 = head(b1);
        let p2 = head(b2);
        if (!(pairp(p1) &&
            pairp(p2) &&
            al_truthy(xao_list_len_eq(p1, 2)) &&
            al_truthy(xao_list_len_eq(p2, 2)) &&
            (head(p1) == head(p2)))) {
            None
        } else if (head(tail(p1)) == head(tail(p2))) {
            xao_find_single_bind_diff(tail(b1), tail(b2), found)
        } else if (!found.is_none()) {
            None
        } else {
            xao_find_single_bind_diff(tail(b1), tail(b2), cons(head(tail(p1)), head(tail(p2))))
        }
    }
}

/// Infer fix/int/list type knowledge for a binding's RHS and store it into the target type map.
pub fn xao_bind_update_intvars_into(b: Val, shadow: Val, eval_iv: Val, target_iv: Val) -> Val {
    let vs = xao_bind_var_sym(b);
    if vs.is_none() {
        target_iv
    } else {
        let has_rhs = (if pairp(b) { xao_list_len_eq(b, 2) } else { None });
        if (al_truthy(has_rhs) && al_truthy(xao_fix_result_p(head(tail(b)), shadow, eval_iv))) {
            map_put(target_iv, vs, sym("fix"))
        } else if (al_truthy(has_rhs) && al_truthy(xao_int_result_p(head(tail(b)), shadow, eval_iv))) {
            map_put(target_iv, vs, sym("int"))
        } else if (al_truthy(has_rhs) && al_truthy(xao_list_result_p(head(tail(b)), shadow, eval_iv))) {
            map_put(target_iv, vs, sym("list"))
        } else {
            map_del(target_iv, vs)
        }
    }
}

/// Update an integer/list type environment in place from one let* binding.
pub fn xao_bind_update_intvars(b: Val, shadow: Val, iv: Val) -> Val {
    xao_bind_update_intvars_into(b, shadow, iv, iv)
}

/// Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope.
pub fn xao_let_update_envs(binds: Val, shadow: Val, iv: Val, bsh: Val, biv: Val) -> Val {
    if binds.is_none() {
        (bsh, biv)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        if vs.is_none() {
            xao_let_update_envs(tail(binds), shadow, iv, bsh, biv)
        } else {
            xao_let_update_envs(tail(binds), shadow, iv, map_put(bsh, vs, true), xao_bind_update_intvars_into(b, shadow, iv, biv))
        }
    }
}

/// Advance shadow and type environments through sequential let* bindings up to a target binding.
pub fn xao_letstar_step_envs(binds: Val, target_b: Val, shadow: Val, iv: Val) -> Val {
    if binds.is_none() {
        (shadow, iv)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        if (b == target_b) {
            (shadow, iv)
        } else {
            let sh1 = (if vs.is_none() { shadow } else { map_put(shadow, vs, true) });
            let iv1 = xao_bind_update_intvars(b, shadow, iv);
            xao_letstar_step_envs(tail(binds), target_b, sh1, iv1)
        }
    }
}

/// Find the single differing expression in two lists while invalidating type facts for preceding setq mutations.
pub fn xao_find_single_diff_prefix(xs: Val, ys: Val, iv: Val, found: Val) -> Val {
    if (xs.is_none() && ys.is_none()) {
        if found.is_none() {
            None
        } else {
            cons(true, found)
        }
    } else if ((!pairp(xs)) || (!pairp(ys))) {
        None
    } else if (head(xs) == head(ys)) {
        let iv1 = if found.is_none() {
            xao_intvars_del_syms(xao_collect_setq_vars(head(xs), None), iv)
        } else {
            iv
        };
        xao_find_single_diff_prefix(tail(xs), tail(ys), iv1, found)
    } else if (!found.is_none()) {
        None
    } else {
        xao_find_single_diff_prefix(tail(xs), tail(ys), iv, vec![head(xs), head(ys), iv])
    }
}

/// Find the single differing binding RHS while invalidating type facts for earlier binding setqs.
pub fn xao_find_single_bind_diff_iv(b1: Val, b2: Val, iv: Val, found: Val) -> Val {
    if (b1.is_none() && b2.is_none()) {
        if found.is_none() {
            None
        } else {
            cons(true, found)
        }
    } else if ((!pairp(b1)) || (!pairp(b2))) {
        None
    } else {
        let p1 = head(b1);
        let p2 = head(b2);
        if (!(pairp(p1) &&
            pairp(p2) &&
            al_truthy(xao_list_len_eq(p1, 2)) &&
            al_truthy(xao_list_len_eq(p2, 2)) &&
            (head(p1) == head(p2)))) {
            None
        } else if (head(tail(p1)) == head(tail(p2))) {
            let iv1 = if found.is_none() {
                xao_intvars_del_syms(xao_collect_setq_vars(head(tail(p1)), None), iv)
            } else {
                iv
            };
            xao_find_single_bind_diff_iv(tail(b1), tail(b2), iv1, found)
        } else if (!found.is_none()) {
            None
        } else {
            xao_find_single_bind_diff_iv(tail(b1), tail(b2), iv, vec![head(tail(p1)), head(tail(p2)), iv])
        }
    }
}

/// Find the single differing let* binding RHS while tracking sequential shadowing and setq invalidation.
pub fn xao_find_letstar_bind_diff(b1: Val, b2: Val, shadow: Val, iv: Val, muts: Val, found: Val) -> Val {
    if (b1.is_none() && b2.is_none()) {
        if found.is_none() {
            None
        } else {
            cons(true, found)
        }
    } else if ((!pairp(b1)) || (!pairp(b2))) {
        None
    } else {
        let p1 = head(b1);
        let p2 = head(b2);
        if (!(pairp(p1) &&
            pairp(p2) &&
            al_truthy(xao_list_len_eq(p1, 2)) &&
            al_truthy(xao_list_len_eq(p2, 2)) &&
            (head(p1) == head(p2)))) {
            None
        } else if (head(tail(p1)) == head(tail(p2))) {
            let vs = xao_bind_var_sym(p1);
            let sh1 = (if vs.is_none() { shadow } else { map_put(shadow, vs, true) });
            let iv0 = xao_intvars_del_syms(xao_collect_setq_vars(head(tail(p1)), None), iv);
            let iv1 = xao_intvars_del_syms(muts, xao_bind_update_intvars(p1, shadow, iv0));
            xao_find_letstar_bind_diff(tail(b1), tail(b2), sh1, iv1, muts, found)
        } else if (!found.is_none()) {
            None
        } else {
            let rec = vec![head(tail(p1)), head(tail(p2)), shadow, iv];
            xao_find_letstar_bind_diff(tail(b1), tail(b2), shadow, iv, muts, rec)
        }
    }
}

/// Compute the shadow and type environments active in a let* body after all sequential bindings.
pub fn xao_letstar_final_envs(binds: Val, shadow: Val, iv: Val, muts: Val) -> Val {
    if binds.is_none() {
        (shadow, iv)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        let sh1 = (if vs.is_none() { shadow } else { map_put(shadow, vs, true) });
        let iv0 = if (pairp(b) && pairp(tail(b))) {
            xao_intvars_del_syms(xao_collect_setq_vars(head(tail(b)), None), iv)
        } else {
            iv
        };
        let iv1 = xao_intvars_del_syms(muts, xao_bind_update_intvars(b, shadow, iv0));
        xao_letstar_final_envs(tail(binds), sh1, iv1, muts)
    }
}

/// Collect all variables mutated by setq inside the RHS expressions of a binding list.
pub fn xao_binds_rhs_setq_syms(binds: Val, acc: Val) -> Val {
    if binds.is_none() {
        acc
    } else {
        let b = head(binds);
        if (pairp(b) && pairp(tail(b))) {
            xao_binds_rhs_setq_syms(tail(binds), xao_collect_setq_vars(head(tail(b)), acc))
        } else {
            xao_binds_rhs_setq_syms(tail(binds), acc)
        }
    }
}

/// Zero-trust congruence step verifier locating the single rewritten subterm across scoping and control forms.
pub fn xao_verify_one_step_ctx(from: Val, to: Val, rule_name: Val, dir: Val, law_map: Val, impure_fns: Val, shadow: Val, int_vars: Val) -> Val {
    if (from == to) {
        None
    } else if al_truthy(xao_verify_root_step(from, to, rule_name, dir, law_map, impure_fns, shadow, int_vars)) {
        true
    } else if (!(pairp(from) &&
        pairp(to) &&
        al_truthy(xao_proper_list_p(from)) &&
        al_truthy(xao_proper_list_p(to)) &&
        symbolp(head(from)) &&
        al_eq(head(from), head(to)))) {
        None
    } else {
        let hd = head(from);
        if al_eq(hd, sym("quote")) {
            None
        } else if al_eq(hd, sym("defvar")) {
            None
        } else if al_eq(hd, sym("->>")) {
            None
        } else if (al_eq(hd, sym("future")) &&
            al_truthy(xao_list_len_eq(from, 2)) &&
            al_truthy(xao_list_len_eq(to, 2))) {
            xao_verify_one_step_ctx(head(tail(from)), head(tail(to)), rule_name, dir, law_map, impure_fns, shadow, int_vars)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) &&
            (xao_proper_list_len(from) >= 3) &&
            al_truthy(xao_list_len_eq(from, xao_proper_list_len(to)))) {
            let b1 = head(tail(from));
            let b2 = head(tail(to));
            let body1 = tail(tail(from));
            let body2 = tail(tail(to));
            if (b1 == b2) {
                if (!al_truthy(xao_proper_list_p(b1))) {
                    None
                } else {
                    let muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None));
                    let iv0 = xao_intvars_del_syms(muts, int_vars);
                    let (bsh, biv0) = xao_let_update_envs(b1, shadow, iv0, shadow, iv0);
                    let biv = xao_intvars_del_syms(muts, biv0);
                    let d = xao_find_single_diff_prefix(body1, body2, biv, None);
                    if (!d.is_none()) {
                        {
                            let rec = tail(d);
                            xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2))
                        }
                    } else {
                        None
                    }
                }
            } else if (body1 == body2) {
                let muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None));
                let iv0 = xao_intvars_del_syms(muts, int_vars);
                let d = xao_find_single_bind_diff_iv(b1, b2, iv0, None);
                if (!d.is_none()) {
                    {
                        let rec = tail(d);
                        xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (al_eq(hd, sym("let*")) &&
            (xao_proper_list_len(from) >= 3) &&
            al_truthy(xao_list_len_eq(from, xao_proper_list_len(to)))) {
            let b1 = head(tail(from));
            let b2 = head(tail(to));
            let body1 = tail(tail(from));
            let body2 = tail(tail(to));
            if (b1 == b2) {
                if (!al_truthy(xao_proper_list_p(b1))) {
                    None
                } else {
                    let muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None));
                    let iv0 = xao_intvars_del_syms(muts, int_vars);
                    let (bsh, biv) = xao_letstar_final_envs(b1, shadow, iv0, muts);
                    let d = xao_find_single_diff_prefix(body1, body2, biv, None);
                    if (!d.is_none()) {
                        {
                            let rec = tail(d);
                            xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2))
                        }
                    } else {
                        None
                    }
                }
            } else if (body1 == body2) {
                let muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None));
                let iv0 = xao_intvars_del_syms(muts, int_vars);
                let d = xao_find_letstar_bind_diff(b1, b2, shadow, iv0, muts, None);
                if (!d.is_none()) {
                    {
                        let rec = tail(d);
                        xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, al_at(rec, 2), al_at(rec, 3))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_eq(hd, sym("lambda")) {
            if (!((xao_proper_list_len(from) >= 3) && al_truthy(xao_list_len_eq(from, xao_proper_list_len(to))))) {
                None
            } else {
                let (ok1, ps1, rpre1, body1) = xao_split_lambda_parts(from);
                let (ok2, ps2, rpre2, body2) = xao_split_lambda_parts(to);
                if (!(al_truthy(ok1) && al_truthy(ok2) && (ps1 == ps2) && (rpre1 == rpre2))) {
                    None
                } else {
                    let psh = xao_shadow_add_params(ps1, shadow);
                    let muts = xao_collect_setq_vars_list(body1, None);
                    let piv = xao_intvars_del_syms(muts, xao_intvars_del_params(ps1, int_vars));
                    let d = xao_find_single_diff_prefix(body1, body2, piv, None);
                    if (!d.is_none()) {
                        {
                            let rec = tail(d);
                            xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, psh, al_at(rec, 2))
                        }
                    } else {
                        None
                    }
                }
            }
        } else if (al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) {
            if (!((xao_proper_list_len(from) >= 4) &&
                al_truthy(xao_list_len_eq(from, xao_proper_list_len(to))) &&
                (head(tail(from)) == head(tail(to))) &&
                al_truthy(xao_proper_list_p(head(tail(from)))) &&
                al_truthy(xao_valid_typed_binders_p(head(tail(from)))))) {
                None
            } else {
                let rhs1 = nth(2, from);
                let rhs2 = nth(2, to);
                let body1 = tail(tail(tail(from)));
                let body2 = tail(tail(tail(to)));
                if (body1 == body2) {
                    xao_verify_one_step_ctx(rhs1, rhs2, rule_name, dir, law_map, impure_fns, shadow, int_vars)
                } else if (rhs1 == rhs2) {
                    let bsh = xao_shadow_add_params(head(tail(from)), shadow);
                    let iv0 = xao_intvars_del_syms(xao_collect_setq_vars(rhs1, None), int_vars);
                    let biv = xao_intvars_del_params(head(tail(from)), iv0);
                    let d = xao_find_single_diff_prefix(body1, body2, biv, None);
                    if (!d.is_none()) {
                        {
                            let rec = tail(d);
                            xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2))
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        } else if (al_eq(hd, sym("case")) &&
            (xao_proper_list_len(from) >= 2) &&
            al_truthy(xao_list_len_eq(from, xao_proper_list_len(to)))) {
            let s1 = head(tail(from));
            let s2 = head(tail(to));
            let cs1 = tail(tail(from));
            let cs2 = tail(tail(to));
            if (cs1 == cs2) {
                xao_verify_one_step_ctx(s1, s2, rule_name, dir, law_map, impure_fns, shadow, int_vars)
            } else if (s1 == s2) {
                let d = xao_find_single_diff_loop(cs1, cs2, None);
                if d.is_none() {
                    None
                } else {
                    let c1 = head(tail(d));
                    let c2 = tail(tail(d));
                    if (!(pairp(c1) &&
                        pairp(c2) &&
                        al_truthy(xao_proper_list_p(c1)) &&
                        al_truthy(xao_proper_list_p(c2)) &&
                        pairp(tail(c1)) &&
                        pairp(tail(c2)) &&
                        (head(c1) == head(c2)))) {
                        None
                    } else {
                        let iv0 = xao_intvars_del_syms(xao_collect_setq_vars(s1, None), int_vars);
                        let db = xao_find_single_diff_prefix(tail(c1), tail(c2), iv0, None);
                        if (!db.is_none()) {
                            {
                                let rec = tail(db);
                                xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2))
                            }
                        } else {
                            None
                        }
                    }
                }
            } else {
                None
            }
        } else if ((al_eq(hd, sym("match")) || al_eq(hd, sym("recv-match"))) &&
            (xao_proper_list_len(from) >= (if al_eq(hd, sym("match")) { 2 } else { 1 })) &&
            al_truthy(xao_list_len_eq(from, xao_proper_list_len(to)))) {
            let is_m = al_eq(hd, sym("match"));
            let s1 = (if al_truthy(is_m) { head(tail(from)) } else { None });
            let s2 = (if al_truthy(is_m) { head(tail(to)) } else { None });
            let cs1 = (if al_truthy(is_m) { tail(tail(from)) } else { tail(from) });
            let cs2 = (if al_truthy(is_m) { tail(tail(to)) } else { tail(to) });
            if (al_truthy(is_m) && (cs1 == cs2)) {
                xao_verify_one_step_ctx(s1, s2, rule_name, dir, law_map, impure_fns, shadow, int_vars)
            } else if ((!al_truthy(is_m)) || (s1 == s2)) {
                let d = xao_find_single_diff_loop(cs1, cs2, None);
                if d.is_none() {
                    None
                } else {
                    let c1 = head(tail(d));
                    let c2 = tail(tail(d));
                    if (!(pairp(c1) &&
                        pairp(c2) &&
                        al_truthy(xao_proper_list_p(c1)) &&
                        al_truthy(xao_proper_list_p(c2)) &&
                        pairp(tail(c1)) &&
                        pairp(tail(c2)))) {
                        None
                    } else if ((!al_truthy(is_m)) &&
                        pairp(head(c1)) &&
                        pairp(head(c2)) &&
                        symbolp(head(head(c1))) &&
                        (string_downcase(head(head(c1)).to_string()) == ":after") &&
                        (head(head(c1)) == head(head(c2)))) {
                        let a1 = head(c1);
                        let a2 = head(c2);
                        if ((tail(c1) == tail(c2)) &&
                            pairp(tail(a1)) &&
                            pairp(tail(a2)) &&
                            (tail(tail(a1)) == tail(tail(a2)))) {
                            xao_verify_one_step_ctx(head(tail(a1)), head(tail(a2)), rule_name, dir, law_map, impure_fns, shadow, int_vars)
                        } else if (a1 == a2) {
                            let iv0 = xao_intvars_del_syms(xao_collect_setq_vars_list(tail(a1), None), int_vars);
                            let db = xao_find_single_diff_prefix(tail(c1), tail(c2), iv0, None);
                            if (!db.is_none()) {
                                {
                                    let rec = tail(db);
                                    xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2))
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else if (!(head(c1) == head(c2))) {
                        None
                    } else {
                        let pvars = xao_collect_match_pat_vars(head(c1), None);
                        let csh = xao_shadow_add_syms(pvars, shadow);
                        let iv0 = if al_truthy(is_m) {
                            xao_intvars_del_syms(xao_collect_setq_vars(s1, None), int_vars)
                        } else {
                            int_vars
                        };
                        let civ = xao_intvars_del_syms(pvars, iv0);
                        let db = xao_find_single_diff_prefix(tail(c1), tail(c2), civ, None);
                        if (!db.is_none()) {
                            if (!(symbolp(head(al_at(tail(db), 0))) &&
                                    (string_downcase((head(al_at(tail(db), 0))).to_string()) == ":when"))) {
                                {
                                    let rec = tail(db);
                                    xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, csh, al_at(rec, 2))
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                }
            } else {
                None
            }
        } else if (al_eq(hd, sym("cond")) && al_truthy(xao_list_len_eq(from, xao_proper_list_len(to)))) {
            let d = xao_find_single_diff_prefix(tail(from), tail(to), int_vars, None);
            if d.is_none() {
                None
            } else {
                let drec = tail(d);
                let c1 = al_at(drec, 0);
                let c2 = al_at(drec, 1);
                let iv0 = al_at(drec, 2);
                if (!(pairp(c1) &&
                    pairp(c2) &&
                    al_truthy(xao_proper_list_p(c1)) &&
                    al_truthy(xao_proper_list_p(c2)) &&
                    al_truthy(xao_list_len_eq(c1, xao_proper_list_len(c2))))) {
                    None
                } else {
                    let dc = xao_find_single_diff_prefix(c1, c2, iv0, None);
                    if dc.is_none() {
                        None
                    } else {
                        let crec = tail(dc);
                        if ((al_at(crec, 0) == head(c1)) && (al_eq(head(c1), sym("else")) || al_eq(head(c1), true))) {
                            None
                        } else {
                            xao_verify_one_step_ctx(al_at(crec, 0), al_at(crec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(crec, 2))
                        }
                    }
                }
            }
        } else if al_eq(hd, sym("while")) {
            let iv_w = xao_intvars_del_syms(xao_collect_setq_vars_list(tail(from), None), int_vars);
            let d = xao_find_single_diff_loop(tail(from), tail(to), None);
            if (!d.is_none()) {
                xao_verify_one_step_ctx(head(tail(d)), tail(tail(d)), rule_name, dir, law_map, impure_fns, shadow, iv_w)
            } else {
                None
            }
        } else if (al_eq(hd, sym("setq")) &&
            al_truthy(xao_list_len_eq(from, 3)) &&
            al_truthy(xao_list_len_eq(to, 3)) &&
            (head(tail(from)) == head(tail(to)))) {
            xao_verify_one_step_ctx(nth(2, from), nth(2, to), rule_name, dir, law_map, impure_fns, shadow, int_vars)
        } else {
            let d = xao_find_single_diff_prefix(tail(from), tail(to), int_vars, None);
            if (!d.is_none()) {
                {
                    let rec = tail(d);
                    xao_verify_one_step_ctx(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2))
                }
            } else {
                None
            }
        }
    }
}

/// Verify a single equational rewrite step under empty lexical shadow and type environments.
pub fn xao_verify_one_step(from: Val, to: Val, rule_name: Val, dir: Val, law_map: Val, impure_fns: Val) -> Val {
    xao_verify_one_step_ctx(from, to, rule_name, dir, law_map, impure_fns, HashMap::new(), HashMap::new())
}

/// Replay and verify a sequential chain of proof steps from source expression to target expression.
pub fn xao_verify_chain_loop(cur: Val, target: Val, steps: Val, law_map: Val, impure_fns: Val, shadow: Val, int_vars: Val) -> Val {
    xao_verify_chain_loop_k(cur, target, steps, law_map, impure_fns, shadow, int_vars, None)
}

/// Chain verifier for a def body root of declared class k: a step is accepted by the ordinary verifier, or (k set) as a
/// narrowing step on the whole expression under the root exception; nothing below the root may narrow.
pub fn xao_verify_chain_loop_k(cur: Val, target: Val, steps: Val, law_map: Val, impure_fns: Val, shadow: Val, int_vars: Val, k: Val) -> Val {
    if steps.is_none() {
        (cur == target)
    } else {
        let st = head(steps);
        let sfrom = nth(0, st);
        let sto = nth(1, st);
        let srule = nth(2, st);
        let sdir = nth(3, st);
        if (!(cur == sfrom)) {
            None
        } else if (!(al_truthy(xao_verify_one_step_ctx(sfrom, sto, srule, sdir, law_map, impure_fns, shadow, int_vars)) ||
            ((!k.is_none()) &&
                al_truthy(xao_verify_root_step_k(sfrom, sto, srule, sdir, law_map, impure_fns, shadow, int_vars, k))))) {
            None
        } else {
            xao_verify_chain_loop_k(sto, target, tail(steps), law_map, impure_fns, shadow, int_vars, k)
        }
    }
}

/// Independently verify an entire e-graph proof certificate under a lexical shadow and type context.
pub fn xao_verify_rewrite_ctx(orig_expr: Val, opt_expr: Val, proof_steps: Val, laws: Val, impure_fns: Val, shadow: Val, int_vars: Val) -> Val {
    if proof_steps.is_none() {
        (orig_expr == opt_expr)
    } else {
        let law_map = xao_build_law_map(laws);
        xao_verify_chain_loop(orig_expr, opt_expr, proof_steps, law_map, impure_fns, shadow, int_vars)
    }
}

/// Independently verify an equational proof certificate with an interprocedural impure-function map.
pub fn xao_verify_rewrite_with(orig_expr: Val, opt_expr: Val, proof_steps: Val, laws: Val, impure_fns: Val) -> Val {
    xao_verify_rewrite_ctx(orig_expr, opt_expr, proof_steps, laws, impure_fns, HashMap::new(), HashMap::new())
}

/// Independently verify an equational proof certificate under default empty environments.
pub fn xao_verify_rewrite(orig_expr: Val, opt_expr: Val, proof_steps: Val, laws: Val) -> Val {
    xao_verify_rewrite_ctx(orig_expr, opt_expr, proof_steps, laws, None, HashMap::new(), HashMap::new())
}

/// Construct an empty 8-slot HAMT-backed e-graph state vector.
pub fn xao_eg_empty() -> Val {
    vec![
        0,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        HashMap::new(),
        HashMap::new()
    ]
}

/// Return the next fresh e-node ID counter from an e-graph.
pub fn xao_eg_next(eg: Vec<Val>) -> i64 {
    al_at(eg, 0)
}

/// Return the union-find parent HAMT from an e-graph.
pub fn xao_eg_uf(eg: Vec<Val>) -> XaoIntMap {
    al_at(eg, 1)
}

/// Return the node-ID to node-data HAMT from an e-graph.
pub fn xao_eg_raw(eg: Vec<Val>) -> XaoRawTable {
    al_at(eg, 2)
}

/// Return the canonical e-node hash-consing HAMT from an e-graph.
pub fn xao_eg_hcons(eg: Vec<Val>) -> XaoHconsMap {
    al_at(eg, 3)
}

/// Return the root class-ID to member node-ID list HAMT from an e-graph.
pub fn xao_eg_classes(eg: Vec<Val>) -> XaoClassMap {
    al_at(eg, 4)
}

/// Return the accumulated proof-edge list recording every union and congruence merge.
pub fn xao_eg_pedges(eg: Vec<Val>) -> Vec<Vec<Val>> {
    al_at(eg, 5)
}

/// Return the HAMT of node IDs marked reduced by directional rewrites (for extraction tie-breaking).
pub fn xao_eg_reduced(eg: Vec<Val>) -> XaoIntSet {
    al_at(eg, 6)
}

/// Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
pub fn xao_eg_opnids(eg: Vec<Val>) -> XaoOpnidsMap {
    al_at(eg, 7)
}

/// Return the (leaf ...) or (app op args) e-node shape from a node-data record.
pub fn xao_nd_enode(nd: Vec<Val>) -> Val {
    al_at(nd, 0)
}

/// Return the concrete representative S-expression stored in a node-data record.
pub fn xao_nd_expr(nd: Vec<Val>) -> Val {
    al_at(nd, 1)
}

/// Return the cached AST size stored in a node-data record.
pub fn xao_nd_size(nd: Vec<Val>) -> i64 {
    al_at(nd, 2)
}

/// Return the cached purity flag stored in a node-data record.
pub fn xao_nd_pure(nd: Vec<Val>) -> Val {
    al_at(nd, 3)
}

/// Follow union-find parent links in the HAMT to find an e-class's canonical root ID.
pub fn xao_find(cid: i64, uf: XaoIntMap) -> i64 {
    let par = uf.get(cid);
    if par.is_none() {
        cid
    } else {
        xao_find(par, uf)
    }
}

/// Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
pub fn xao_list_len_eq_fast(xs: Val, n: i64) -> bool {
    if (n == 2) {
        (pairp(xs) && (pairp(tail(xs)) && tail(tail(xs)).is_none()))
    } else if (n == 1) {
        (pairp(xs) && tail(xs).is_none())
    } else if (n == 3) {
        (pairp(xs) && (pairp(tail(xs)) && (pairp(tail(tail(xs))) && tail(tail(tail(xs))).is_none())))
    } else if (n == 0) {
        xs.is_none()
    } else {
        xao_list_len_eq(xs, n)
    }
}

/// Return true when every e-class ID in `args` is already a union-find root, letting e-node canonicalization skip list allocation.
pub fn xao_canon_args_same_p(args: XaoIntList, uf: XaoIntMap) -> bool {
    if args.is_none() {
        true
    } else if (!uf.contains_key(head(args))) {
        xao_canon_args_same_p(tail(args), uf)
    } else {
        None
    }
}

/// Canonicalize a list of child e-node IDs via union-find lookup.
pub fn xao_canon_args_loop(args: XaoIntList, uf: XaoIntMap, acc: XaoIntList) -> XaoIntList {
    if args.is_none() {
        reverse(acc)
    } else {
        xao_canon_args_loop(tail(args), uf, cons(xao_find(head(args), uf), acc))
    }
}

/// Canonicalize common unary and binary nodes in one root pass; retain the original key if nothing changes.
pub fn xao_canon_enode(enode: Val, uf: XaoIntMap) -> Val {
    if (al_eq(head(enode), sym("leaf")) || (uf.len() == 0)) {
        enode
    } else {
        let args = head(tail(tail(enode)));
        if args.is_none() {
            enode
        } else if tail(args).is_none() {
            let a = head(args);
            let r = xao_find(a, uf);
            if (a == r) {
                enode
            } else {
                vec![sym("app"), head(tail(enode)), vec![r]]
            }
        } else if tail(tail(args)).is_none() {
            let a = head(args);
            let b = head(tail(args));
            let ra = xao_find(a, uf);
            let rb = xao_find(b, uf);
            if ((a == ra) && (b == rb)) {
                enode
            } else {
                vec![sym("app"), head(tail(enode)), vec![ra, rb]]
            }
        } else if al_truthy(xao_canon_args_same_p(args, uf)) {
            enode
        } else {
            vec![sym("app"), head(tail(enode)), xao_canon_args_loop(args, uf, None)]
        }
    }
}

/// Reconstruct argument expressions, total AST size, and combined purity from child node IDs.
pub fn xao_build_expr_args(cids: XaoIntList, rawtbl: XaoRawTable, acc_exprs: Vec<Val>, acc_sz: i64, all_pure: Val) -> (Vec<Val>, i64, Val) {
    if cids.is_none() {
        (reverse(acc_exprs), acc_sz, all_pure)
    } else {
        let nd = rawtbl.get(head(cids));
        let nsz = xao_nd_size(nd);
        let np = xao_nd_pure(nd);
        let next_sz = (if ((acc_sz < 0) || (nsz < 0)) { -1 } else { al_wrap((acc_sz + nsz)) });
        let next_p = (if (all_pure.is_none() || np.is_none()) { None } else { (if (al_eq(all_pure, sym("lazy")) || al_eq(np, sym("lazy"))) { sym("lazy") } else { true }) });
        xao_build_expr_args(tail(cids), rawtbl, cons(xao_nd_expr(nd), acc_exprs), next_sz, next_p)
    }
}

/// Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
pub fn xao_enode_to_ndata(enode: Val, rawtbl: XaoRawTable, impure_fns: Val, shadow: XaoShadowSet) -> Vec<Val> {
    if al_eq(head(enode), sym("leaf")) {
        let v = tail(enode);
        if (!pairp(v)) {
            vec![enode, v, 1, true]
        } else {
            vec![enode, v, -1, sym("lazy")]
        }
    } else {
        let op = nth(1, enode);
        let cids = nth(2, enode);
        let (aexprs, asz, apure) = xao_build_expr_args(cids, rawtbl, None, 1, true);
        let expr = cons(op, aexprs);
        let op_pure = if (!apure.is_none()) {
            if (!shadow.contains_key(op)) {
                if (!((!impure_fns.is_none()) && impure_fns.contains_key(op))) {
                    al_or(
                        xao_pure_op_p(op),
                        || if (al_eq(op, sym("/")) || al_eq(op, sym("mod"))) {
                            if al_truthy(xao_list_len_eq_fast(aexprs, 2)) {
                                xao_nonzero_int_lit_p(head(tail(aexprs)))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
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
        let pure = (if al_truthy(op_pure) { apure } else { None });
        vec![enode, expr, asz, pure]
    }
}

/// Register a newly interned operator application node ID in the op-indexed HAMT.
pub fn xao_add_opnid(op: Symbol, nid: i64, op_nids: XaoOpnidsMap) -> XaoOpnidsMap {
    let old = al_map_get_or(op_nids, op, None);
    map_put(op_nids, op, cons(nid, old))
}

/// Linear-map variant registering an operator node ID during congruence-closure rebuild.
pub fn xao_add_opnid_lin(op: Symbol, nid: i64, op_nids: XaoUniqOpnidsMap) -> XaoUniqOpnidsMap {
    let old = al_map_get_or(op_nids, op, None);
    map_put(op_nids, op, cons(nid, old))
}

/// Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
pub fn xao_intern_fresh(enode: Val, cn: Val, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    let nid = xao_eg_next(eg);
    let nd = xao_enode_to_ndata(enode, xao_eg_raw(eg), impure_fns, shadow);
    let nraw = map_put(xao_eg_raw(eg), nid, nd);
    let nhc = map_put(xao_eg_hcons(eg), cn, nid);
    let ncls = map_put(xao_eg_classes(eg), nid, vec![nid]);
    let nop = if al_eq(head(enode), sym("app")) {
        xao_add_opnid(nth(1, enode), nid, xao_eg_opnids(eg))
    } else {
        xao_eg_opnids(eg)
    };
    let neg = vec![al_wrap((nid + 1)), xao_eg_uf(eg), nraw, nhc, ncls, xao_eg_pedges(eg), xao_eg_reduced(eg), nop];
    (nid, neg)
}

/// Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
pub fn xao_intern_existing(enode: Val, oldnid: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    if al_eq(head(enode), sym("leaf")) {
        (oldnid, eg)
    } else {
        let rawtbl = xao_eg_raw(eg);
        let oldnd = rawtbl.get(oldnid);
        if (xao_nd_enode(oldnd) == enode) {
            (oldnid, eg)
        } else {
            let nd = xao_enode_to_ndata(enode, rawtbl, impure_fns, shadow);
            if (xao_nd_expr(oldnd) == xao_nd_expr(nd)) {
                (oldnid, eg)
            } else {
                let nid = xao_eg_next(eg);
                let uf = xao_eg_uf(eg);
                let root = xao_find(oldnid, uf);
                let nuf = map_put(uf, nid, root);
                let nraw = map_put(rawtbl, nid, nd);
                let edge = vec![nid, oldnid, sym("cong"), None, None];
                let npf = cons(edge, xao_eg_pedges(eg));
                let neg = vec![
                    al_wrap((nid + 1)),
                    nuf,
                    nraw,
                    xao_eg_hcons(eg),
                    xao_eg_classes(eg),
                    npf,
                    xao_eg_reduced(eg),
                    xao_eg_opnids(eg)
                ];
                (nid, neg)
            }
        }
    }
}

/// Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
pub fn xao_intern_raw(enode: Val, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    let cn = xao_canon_enode(enode, xao_eg_uf(eg));
    let hit = al_map_get_or(xao_eg_hcons(eg), cn, -1);
    if (hit >= 0) {
        xao_intern_existing(enode, hit, eg, impure_fns, shadow)
    } else {
        xao_intern_fresh(enode, cn, eg, impure_fns, shadow)
    }
}

/// Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
pub fn xao_special_opaque_head_p(sym_2: Val) -> Val {
    let __xar_case_k = sym_2;
    if __xar_case_k == sym("quote") {
        true
    } else if __xar_case_k == sym("quasiquote") {
        true
    } else if __xar_case_k == sym("unquote") {
        true
    } else if __xar_case_k == sym("unquote-splicing") {
        true
    } else if __xar_case_k == sym("let") {
        true
    } else if __xar_case_k == sym("par-let") {
        true
    } else if __xar_case_k == sym("let*") {
        true
    } else if __xar_case_k == sym("->>") {
        true
    } else if __xar_case_k == sym("future") {
        true
    } else if __xar_case_k == sym("lambda") {
        true
    } else if __xar_case_k == sym("mv-let") {
        true
    } else if __xar_case_k == sym("bind") {
        true
    } else if __xar_case_k == sym("match") {
        true
    } else if __xar_case_k == sym("recv-match") {
        true
    } else if __xar_case_k == sym("with-arena") {
        true
    } else if __xar_case_k == sym("module") {
        true
    } else if __xar_case_k == sym("import") {
        true
    } else if __xar_case_k == sym("cond") {
        true
    } else if __xar_case_k == sym("case") {
        true
    } else if __xar_case_k == sym("progn") {
        true
    } else if __xar_case_k == sym("while") {
        true
    } else if __xar_case_k == sym("catch-return") {
        true
    } else if __xar_case_k == sym("return-val") {
        true
    } else if __xar_case_k == sym("setq") {
        true
    } else if __xar_case_k == sym("defvar") {
        true
    } else {
        None
    }
}

/// Recursively intern a list of argument expressions into the e-graph.
pub fn xao_add_expr_list(args: Val, eg: Val, impure_fns: Val, shadow: Val, acc: Val) -> Val {
    if args.is_none() {
        (reverse(acc), eg)
    } else {
        let (cid, eg1) = xao_add_expr(head(args), eg, impure_fns, shadow);
        xao_add_expr_list(tail(args), eg1, impure_fns, shadow, cons(cid, acc))
    }
}

/// Lower a concrete S-expression bottom-up into e-nodes, stopping at opaque or shadowed heads.
pub fn xao_add_expr(expr: Val, eg: Val, impure_fns: Val, shadow: Val) -> Val {
    if ((!pairp(expr)) ||
        (!symbolp(head(expr))) ||
        (!al_truthy(xao_proper_list_p(expr))) ||
        al_truthy(xao_special_opaque_head_p(head(expr))) ||
        shadow.contains_key(head(expr))) {
        xao_intern_raw(cons(sym("leaf"), expr), eg, impure_fns, shadow)
    } else {
        let op = head(expr);
        let args = tail(expr);
        let (cids, eg1) = xao_add_expr_list(args, eg, impure_fns, shadow, None);
        xao_intern_raw(vec![sym("app"), op, cids], eg1, impure_fns, shadow)
    }
}

/// Link distinct, already resolved roots without repeating union-find lookups. Keep the lowest root ID.
pub fn xao_union_roots(r1: i64, r2: i64, edge: Val, eg: Vec<Val>) -> Vec<Val> {
    let uf = xao_eg_uf(eg);
    let nuf = (if (r1 < r2) { map_put(uf, r2, r1) } else { map_put(uf, r1, r2) });
    let npf = cons(edge, xao_eg_pedges(eg));
    vec![
        xao_eg_next(eg),
        nuf,
        xao_eg_raw(eg),
        xao_eg_hcons(eg),
        xao_eg_classes(eg),
        npf,
        xao_eg_reduced(eg),
        xao_eg_opnids(eg)
    ]
}

/// Merge congruent nodes unless an earlier merge in the same batch already linked their roots.
pub fn xao_union(u: i64, v: i64, edge: Val, eg: Vec<Val>) -> Vec<Val> {
    let uf = xao_eg_uf(eg);
    let r1 = xao_find(u, uf);
    let r2 = xao_find(v, uf);
    if (r1 == r2) {
        eg
    } else {
        xao_union_roots(r1, r2, edge, eg)
    }
}

/// Congruence closure rebuild (HAMT-accelerated, 100% tail-recursive)
/// Compress all union-find parent pointers directly to their canonical roots after congruence closure.
pub fn xao_flatten_uf_loop(keys: XaoIntList, uf: XaoIntMap, acc: XaoUniqIntMap) -> XaoUniqIntMap {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let r = xao_find(k, uf);
        if (k == r) {
            xao_flatten_uf_loop(tail(keys), uf, acc)
        } else {
            xao_flatten_uf_loop(tail(keys), uf, map_put(acc, k, r))
        }
    }
}

/// Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes.
pub fn xao_maybe_queue_merge(kept: i64, dup: i64, uf: XaoIntMap, merges: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
    let r1 = xao_find(kept, uf);
    let r2 = xao_find(dup, uf);
    if (r1 == r2) {
        merges
    } else {
        cons(cons(kept, dup), merges)
    }
}

/// Re-canonicalize old keys, propagating reduced flags and collecting collisions in the same order.
/// Resolving a previously resolved child is equivalent because unions only link roots.
pub fn xao_rebuild_scan_loop(keys: Vec<Val>, oldhc: XaoHconsMap, uf: XaoIntMap, newhc: XaoUniqHconsMap, merges: Vec<(i64, i64)>, red: XaoIntSet) -> (XaoHconsMap, Vec<(i64, i64)>, XaoIntSet) {
    if keys.is_none() {
        (newhc, merges, red)
    } else {
        let k = head(keys);
        let nid = oldhc.get(k);
        let cn = xao_canon_enode(k, uf);
        let hit = newhc.get(cn);
        if hit.is_none() {
            xao_rebuild_scan_loop(tail(keys), oldhc, uf, map_put(newhc, cn, nid), merges, red)
        } else if (nid < hit) {
            let newhc2: XaoUniqHconsMap = map_put(newhc, cn, nid);
            let nred = (if red.contains_key(hit) { map_put(red, nid, true) } else { red });
            let nmerges = xao_maybe_queue_merge(nid, hit, uf, merges);
            xao_rebuild_scan_loop(tail(keys), oldhc, uf, newhc2, nmerges, nred)
        } else {
            let nred = (if red.contains_key(nid) { map_put(red, hit, true) } else { red });
            let nmerges = xao_maybe_queue_merge(hit, nid, uf, merges);
            xao_rebuild_scan_loop(tail(keys), oldhc, uf, newhc, nmerges, nred)
        }
    }
}

/// Union every colliding node pair discovered during rebuild with an explicit 'cong proof edge.
pub fn xao_apply_cong_merges(merges: Vec<(i64, i64)>, eg: Vec<Val>) -> Vec<Val> {
    if merges.is_none() {
        eg
    } else {
        let mp = head(merges);
        let u = head(mp);
        let v = tail(mp);
        let edge = vec![u, v, sym("cong"), None, None];
        let eg1 = xao_union(u, v, edge, eg);
        xao_apply_cong_merges(tail(merges), eg1)
    }
}

/// Rebuild class and operator buckets directly from canonical keys, keeping their member order.
pub fn xao_build_classes_loop(keys: Vec<Val>, hc: XaoHconsMap, uf: XaoIntMap, cls: XaoUniqClassMap, opnids: XaoUniqOpnidsMap) -> (XaoClassMap, XaoOpnidsMap) {
    if keys.is_none() {
        (cls, opnids)
    } else {
        let k = head(keys);
        let nid = hc.get(k);
        let cid = xao_find(nid, uf);
        let old_c = cls.get(cid);
        let ncls: XaoUniqClassMap = map_put(cls, cid, cons(nid, old_c));
        let nop: XaoUniqOpnidsMap = if al_eq(head(k), sym("app")) {
            xao_add_opnid_lin(head(tail(k)), nid, opnids)
        } else {
            opnids
        };
        xao_build_classes_loop(tail(keys), hc, uf, ncls, nop)
    }
}

/// Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
pub fn xao_rebuild(eg: Vec<Val>) -> Vec<Val> {
    let uf = xao_eg_uf(eg);
    let hc = xao_eg_hcons(eg);
    let rawtbl = xao_eg_raw(eg);
    let (newhc, merges, nred) = xao_rebuild_scan_loop(map_keys(hc), hc, uf, HashMap::new(), None, xao_eg_reduced(eg));
    let eg1 = vec![
        xao_eg_next(eg),
        uf,
        rawtbl,
        newhc,
        xao_eg_classes(eg),
        xao_eg_pedges(eg),
        nred,
        xao_eg_opnids(eg)
    ];
    if (!merges.is_none()) {
        xao_rebuild(xao_apply_cong_merges(merges, eg1))
    } else {
        let flatuf = xao_flatten_uf_loop(map_keys(uf), uf, HashMap::new());
        let (ncls, nop) = xao_build_classes_loop(map_keys(newhc), newhc, flatuf, HashMap::new(), HashMap::new());
        vec![xao_eg_next(eg1), flatuf, rawtbl, newhc, ncls, xao_eg_pedges(eg1), nred, nop]
    }
}

/// E-matching (op-indexed via HAMT op-nids!)
/// Bind or unify a pattern variable against an e-class ID during e-matching.
pub fn xao_ematch_pvar(v: Symbol, cid: i64, env: XaoSymIntMap) -> Vec<XaoSymIntMap> {
    let hit = env.get(v);
    if hit.is_none() {
        vec![map_put(env, v, cid)]
    } else if (hit == cid) {
        vec![env]
    } else {
        None
    }
}

/// Match a literal leaf pattern against an e-class via hash-cons lookup.
pub fn xao_ematch_plit(val: Val, cid: i64, env: XaoSymIntMap, eg: Vec<Val>) -> Vec<XaoSymIntMap> {
    let hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), val), -1);
    if (hit < 0) {
        None
    } else if (xao_find(hit, xao_eg_uf(eg)) == cid) {
        vec![env]
    } else {
        None
    }
}

/// Extend a list of partial match environments against one argument pattern and child e-class.
pub fn xao_ematch_arg_envs(pat: Val, cid: i64, envs: Vec<XaoSymIntMap>, eg: Vec<Val>, acc: Vec<XaoSymIntMap>) -> Vec<XaoSymIntMap> {
    if envs.is_none() {
        acc
    } else {
        let hits = xao_ematch_pat(pat, cid, head(envs), eg);
        xao_ematch_arg_envs(pat, cid, tail(envs), eg, xao_rev_append(hits, acc))
    }
}

/// E-match a sequence of argument patterns against an e-node's child e-classes.
pub fn xao_ematch_args(pats: Vec<Val>, cids: XaoIntList, envs: Vec<XaoSymIntMap>, eg: Vec<Val>) -> Vec<XaoSymIntMap> {
    if (pats.is_none() && cids.is_none()) {
        envs
    } else if (pats.is_none() || cids.is_none() || envs.is_none()) {
        None
    } else if tail(envs).is_none() {
        let pat = head(pats);
        let tag = head(pat);
        let env = head(envs);
        let uf = xao_eg_uf(eg);
        let rc = xao_find(head(cids), uf);
        if al_eq(tag, sym("pvar")) {
            let v = tail(pat);
            let hit = env.get(v);
            if hit.is_none() {
                xao_ematch_args(tail(pats), tail(cids), vec![map_put(env, v, rc)], eg)
            } else if (hit == rc) {
                xao_ematch_args(tail(pats), tail(cids), envs, eg)
            } else {
                None
            }
        } else if al_eq(tag, sym("plit")) {
            let hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), tail(pat)), -1);
            if ((hit >= 0) && (xao_find(hit, uf) == rc)) {
                xao_ematch_args(tail(pats), tail(cids), envs, eg)
            } else {
                None
            }
        } else {
            let nenvs = xao_ematch_pat(pat, rc, env, eg);
            xao_ematch_args(tail(pats), tail(cids), nenvs, eg)
        }
    } else {
        let rc = xao_find(head(cids), xao_eg_uf(eg));
        let nenvs = xao_ematch_arg_envs(head(pats), rc, envs, eg, None);
        xao_ematch_args(tail(pats), tail(cids), nenvs, eg)
    }
}

/// Scan member e-nodes of an e-class matching a nested operator application pattern.
pub fn xao_ematch_app_nids(op: Symbol, pargs: Vec<Val>, parglen: i64, nids: XaoIntList, env: XaoSymIntMap, eg: Vec<Val>, acc: Vec<XaoSymIntMap>) -> Vec<XaoSymIntMap> {
    if nids.is_none() {
        acc
    } else {
        let nid = head(nids);
        let enode = xao_nd_enode(xao_eg_raw(eg).get(nid));
        if (al_eq(head(enode), sym("app")) &&
            al_eq(nth(1, enode), op) &&
            al_truthy(xao_list_len_eq_fast(nth(2, enode), parglen))) {
            let hits = xao_ematch_args(pargs, nth(2, enode), vec![env], eg);
            xao_ematch_app_nids(op, pargs, parglen, tail(nids), env, eg, xao_rev_append(hits, acc))
        } else {
            xao_ematch_app_nids(op, pargs, parglen, tail(nids), env, eg, acc)
        }
    }
}

/// E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
pub fn xao_ematch_pat(pat: Val, cid: i64, env: XaoSymIntMap, eg: Vec<Val>) -> Vec<XaoSymIntMap> {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        xao_ematch_pvar(tail(pat), cid, env)
    } else if al_eq(tag, sym("plit")) {
        xao_ematch_plit(tail(pat), cid, env, eg)
    } else if al_eq(tag, sym("papp")) {
        let op = head(tail(pat));
        let pargs = head(tail(tail(pat)));
        let nids = al_map_get_or(xao_eg_classes(eg), cid, None);
        if nids.is_none() {
            None
        } else {
            xao_ematch_app_nids(op, pargs, xao_proper_list_len(pargs), nids, env, eg, None)
        }
    } else {
        None
    }
}

/// Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
pub fn xao_rhs_resolve_args(pats: Vec<Val>, env: XaoSymIntMap, eg: Vec<Val>, acc: XaoIntList) -> (bool, XaoIntList) {
    if pats.is_none() {
        cons(true, reverse(acc))
    } else {
        let rc = xao_rhs_resolve(head(pats), env, eg);
        if rc.is_none() {
            cons(None, None)
        } else {
            xao_rhs_resolve_args(tail(pats), env, eg, cons(rc, acc))
        }
    }
}

/// Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
pub fn xao_rhs_resolve(repl: Val, env: XaoSymIntMap, eg: Vec<Val>) -> Val {
    let tag = head(repl);
    if al_eq(tag, sym("pvar")) {
        let c = al_map_get_or(env, tail(repl), -1);
        if (c < 0) {
            None
        } else {
            xao_find(c, xao_eg_uf(eg))
        }
    } else if al_eq(tag, sym("plit")) {
        let hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), tail(repl)), -1);
        if (hit < 0) {
            None
        } else {
            xao_find(hit, xao_eg_uf(eg))
        }
    } else if al_eq(tag, sym("papp")) {
        let ra = xao_rhs_resolve_args(nth(2, repl), env, eg, None);
        if head(ra).is_none() {
            None
        } else {
            let hit = al_map_get_or(xao_eg_hcons(eg), vec![sym("app"), nth(1, repl), tail(ra)], -1);
            if (hit < 0) {
                None
            } else {
                xao_find(hit, xao_eg_uf(eg))
            }
        }
    } else {
        None
    }
}

/// Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
pub fn xao_queue_envs(envs: Val, cid: Val, pat: Val, repl: Val, rname: Val, dir: Val, is_bidi: Val, pure_vars: Val, reqs: Val, eg: Val, acc: Val) -> Val {
    if envs.is_none() {
        acc
    } else {
        let env = head(envs);
        let rcid = xao_rhs_resolve(repl, env, eg);
        if ((!rcid.is_none()) && (rcid == cid)) {
            xao_queue_envs(tail(envs), cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, acc)
        } else {
            let m = vec![cid, env, pat, repl, rname, dir, is_bidi, pure_vars, reqs];
            xao_queue_envs(tail(envs), cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, cons(m, acc))
        }
    }
}

/// Run e-matching from every op-indexed root e-node matching a law's top-level operator.
pub fn xao_ematch_root_nids(nids: Val, pargs: Val, parglen: Val, pat: Val, repl: Val, rname: Val, dir: Val, is_bidi: Val, pure_vars: Val, reqs: Val, empty_env: Val, eg: Val, acc: Val) -> Val {
    if nids.is_none() {
        acc
    } else {
        let nid = head(nids);
        let enode = xao_nd_enode(xao_eg_raw(eg).get(nid));
        let args = head(tail(tail(enode)));
        if al_truthy(xao_list_len_eq_fast(args, parglen)) {
            let cid = xao_find(nid, xao_eg_uf(eg));
            let envs = xao_ematch_args(pargs, args, vec![empty_env], eg);
            let nacc = xao_queue_envs(envs, cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, acc);
            xao_ematch_root_nids(tail(nids), pargs, parglen, pat, repl, rname, dir, is_bidi, pure_vars, reqs, empty_env, eg, nacc)
        } else {
            xao_ematch_root_nids(tail(nids), pargs, parglen, pat, repl, rname, dir, is_bidi, pure_vars, reqs, empty_env, eg, acc)
        }
    }
}

/// Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
pub fn xao_ematch_rule_dir(dr: Vec<Val>, empty_env: XaoSymIntMap, eg: Vec<Val>, shadow: XaoShadowSet) -> Vec<Vec<Val>> {
    let pat = al_at(dr, 2);
    let tag = head(pat);
    let hc = xao_eg_hcons(eg);
    let repl = al_at(dr, 3);
    if al_eq(tag, sym("papp")) {
        let nids = xao_eg_opnids(eg).get(head(tail(pat)));
        if (nids.is_none() ||
            (!(al_truthy(xao_all_match_literals_p(al_at(dr, 10), hc)))) ||
            al_truthy(xao_pat_uses_shadow_p(pat, shadow)) ||
            al_truthy(xao_pat_uses_shadow_p(repl, shadow))) {
            None
        } else {
            xao_ematch_root_nids(nids, head(tail(tail(pat))), al_at(dr, 9), pat, repl, al_at(dr, 4), al_at(dr, 5), al_at(dr, 6), al_at(dr, 7), al_at(dr, 8), empty_env, eg, None)
        }
    } else if al_eq(tag, sym("plit")) {
        let hit = hc.get(cons(sym("leaf"), tail(pat)));
        if (hit.is_none() ||
            al_truthy(xao_pat_uses_shadow_p(pat, shadow)) ||
            al_truthy(xao_pat_uses_shadow_p(repl, shadow))) {
            None
        } else {
            let cid = xao_find(hit, xao_eg_uf(eg));
            xao_queue_envs(vec![empty_env], cid, pat, repl, al_at(dr, 4), al_at(dr, 5), al_at(dr, 6), al_at(dr, 7), al_at(dr, 8), eg, None)
        }
    } else {
        None
    }
}

/// Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
pub fn xao_comm_swap_p(lhs: Val, rhs: Val) -> bool {
    if (!(al_eq(head(lhs), sym("papp")) &&
        al_eq(head(rhs), sym("papp")) &&
        al_eq(nth(1, lhs), nth(1, rhs)))) {
        None
    } else {
        let la = nth(2, lhs);
        let ra = nth(2, rhs);
        if al_truthy(xao_list_len_eq_fast(la, 2)) {
            if al_truthy(xao_list_len_eq_fast(ra, 2)) {
                (
                    al_eq(head(nth(0, la)), sym("pvar")) &&
                    (
                        al_eq(head(nth(1, la)), sym("pvar")) &&
                        ((nth(0, la) == nth(1, ra)) && (nth(1, la) == nth(0, ra)))
                    )
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
/// eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
pub fn xao_rule_tier(is_bidi: bool, lsz: i64, rsz: i64) -> i64 {
    if (!al_truthy(is_bidi)) {
        1
    } else if (rsz <= lsz) {
        2
    } else {
        3
    }
}

/// Record cheap atomic literal keys that must exist before an application pattern can match.
/// Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
pub fn xao_dir_literal_keys(pats: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if pats.is_none() {
        acc
    } else {
        let p = head(pats);
        let __xar_case_k = head(p);
        if __xar_case_k == sym("plit") {
            let v = tail(p);
            xao_dir_literal_keys(tail(pats), if (symbolp(v) || numberp(v) || v.is_none() || al_eq(v, true)) {
                cons(cons(sym("leaf"), v), acc)
            } else {
                acc
            })
        } else if __xar_case_k == sym("papp") {
            xao_dir_literal_keys(tail(pats), xao_dir_literal_keys(head(tail(tail(p))), acc))
        } else {
            xao_dir_literal_keys(tail(pats), acc)
        }
    }
}

/// A missing literal prevents all matches; present literals still need the normal class and shadow checks.
pub fn xao_all_match_literals_p(keys: Vec<Val>, hc: XaoHconsMap) -> bool {
    if keys.is_none() {
        true
    } else {
        (if hc.contains_key(head(keys)) { xao_all_match_literals_p(tail(keys), hc) } else { None })
    }
}

/// Pack one directed rewrite rule with its precomputed arity and literal keys for fast dispatch.
pub fn xao_make_dir_rule(ridx: i64, tier: i64, pat: Val, repl: Val, rname: Symbol, dir: Symbol, is_bidi: bool, pure_vars: XaoSymList, reqs: XaoReqList) -> Vec<Val> {
    let pargs = (if al_eq(head(pat), sym("papp")) { head(tail(tail(pat))) } else { None });
    vec![
        ridx,
        tier,
        pat,
        repl,
        rname,
        dir,
        is_bidi,
        pure_vars,
        reqs,
        xao_proper_list_len(pargs),
        xao_dir_literal_keys(pargs, None)
    ]
}

/// Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
pub fn xao_index_add_dr(dr: Vec<Val>, op_rules: XaoOpRulesMap, lit_rules: Vec<Vec<Val>>, rel_ops: XaoSymSet) -> (XaoOpRulesMap, Vec<Vec<Val>>, XaoSymSet) {
    let pat = al_at(dr, 2);
    let tag = head(pat);
    if al_eq(tag, sym("papp")) {
        let op = nth(1, pat);
        let old = al_map_get_or(op_rules, op, None);
        (map_put(op_rules, op, cons(dr, old)), lit_rules, map_put(rel_ops, op, true))
    } else if al_eq(tag, sym("plit")) {
        (op_rules, cons(dr, lit_rules), rel_ops)
    } else {
        (op_rules, lit_rules, rel_ops)
    }
}

/// Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
// !unique: dst: (!map k (list v)), -> (!map k (list v))
pub fn xao_reverse_map_lists<K, V>(ks: Vec<K>, src: HashMap<K, Vec<V>>, dst: HashMap<K, Vec<V>>) -> HashMap<K, Vec<V>> {
    if ks.is_none() {
        dst
    } else {
        let key = head(ks);
        xao_reverse_map_lists(tail(ks), src, map_put(dst, key, reverse(al_map_get_or(src, key, None))))
    }
}

/// Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
/// arithmetic always enters the e-graph.
pub fn xao_add_cf_ops(m: XaoSymSet) -> XaoSymSet {
    map_put(map_put(map_put(m, sym("fx+"), true), sym("fx-"), true), sym("fx*"), true)
}

/// Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
pub fn xao_build_law_index_loop(laws: Vec<Vec<Val>>, ridx: i64, op_rules: XaoOpRulesMap, lit_rules: Vec<Vec<Val>>, rel_ops: XaoSymSet, law_map: XaoUniqLawMap) -> Vec<Val> {
    if laws.is_none() {
        let rev_op = xao_reverse_map_lists(map_keys(op_rules), op_rules, HashMap::new());
        vec![sym("law-idx"), rev_op, reverse(lit_rules), xao_add_cf_ops(rel_ops), law_map, HashMap::new()]
    } else {
        let law = head(laws);
        let rname = xao_law_name(law);
        let is_bidi = xao_law_bidi(law);
        let lhs = xao_law_lhs(law);
        let rhs = xao_law_rhs(law);
        let lsz = xao_law_lhs_sz(law);
        let rsz = xao_law_rhs_sz(law);
        let lm1: XaoUniqLawMap = map_put(law_map, rname, law);
        let dr_fwd = xao_make_dir_rule(ridx, xao_rule_tier(is_bidi, lsz, rsz), lhs, rhs, rname, sym("fwd"), is_bidi, xao_law_fwd_pure(law), xao_law_fwd_reqs(law));
        let (or1, lr1, ro1) = xao_index_add_dr(dr_fwd, op_rules, lit_rules, rel_ops);
        if (al_truthy(is_bidi) && (!(al_truthy(xao_comm_swap_p(lhs, rhs))))) {
            let dr_bwd = xao_make_dir_rule(al_wrap((ridx + 1)), xao_rule_tier(true, rsz, lsz), rhs, lhs, rname, sym("bwd"), true, xao_law_bwd_pure(law), xao_law_bwd_reqs(law));
            let (or2, lr2, ro2) = xao_index_add_dr(dr_bwd, or1, lr1, ro1);
            xao_build_law_index_loop(tail(laws), al_wrap((ridx + 2)), or2, lr2, ro2, lm1)
        } else {
            xao_build_law_index_loop(tail(laws), al_wrap((ridx + 2)), or1, lr1, ro1, lm1)
        }
    }
}

/// Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
pub fn xao_build_law_index(laws: Vec<Vec<Val>>) -> Vec<Val> {
    xao_build_law_index_loop(laws, 0, HashMap::new(), None, HashMap::new(), HashMap::new())
}

/// Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
pub fn xao_ensure_law_index(laws: Val) -> Vec<Val> {
    if (vecp(laws) && al_eq(al_at(laws, 0), sym("law-idx"))) {
        laws
    } else {
        xao_build_law_index(laws)
    }
}

/// Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
pub fn xao_merge_two_dr(a: Vec<Vec<Val>>, b: Vec<Vec<Val>>, acc: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    if a.is_none() {
        xao_rev_append(acc, b)
    } else if b.is_none() {
        xao_rev_append(acc, a)
    } else if (al_at(head(a), 0) < al_at(head(b), 0)) {
        xao_merge_two_dr(tail(a), b, cons(head(a), acc))
    } else {
        xao_merge_two_dr(a, tail(b), cons(head(b), acc))
    }
}

/// K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
pub fn xao_merge_dr_lists(lists: Vec<Vec<Vec<Val>>>, acc: Vec<Vec<Val>>) -> Vec<Vec<Val>> {
    if lists.is_none() {
        acc
    } else {
        xao_merge_dr_lists(tail(lists), xao_merge_two_dr(acc, head(lists), None))
    }
}

/// Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
pub fn xao_collect_active_dr_lists(ops: XaoSymList, op_rules: XaoOpRulesMap, shadow: XaoShadowSet, acc: Vec<Vec<Vec<Val>>>) -> Vec<Vec<Vec<Val>>> {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        if shadow.contains_key(op) {
            xao_collect_active_dr_lists(tail(ops), op_rules, shadow, acc)
        } else {
            let rs = al_map_get_or(op_rules, op, None);
            if rs.is_none() {
                xao_collect_active_dr_lists(tail(ops), op_rules, shadow, acc)
            } else {
                xao_collect_active_dr_lists(tail(ops), op_rules, shadow, cons(rs, acc))
            }
        }
    }
}

/// Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
pub fn xao_match_active_drs(drs: Val, empty_env: Val, eg: Val, shadow: Val, t1: Val, t2: Val, t3: Val) -> Val {
    if drs.is_none() {
        if (t1.is_none() && t2.is_none() && t3.is_none()) {
            None
        } else {
            xao_append_fast(reverse(t1), xao_append_fast(reverse(t2), reverse(t3)))
        }
    } else {
        let dr = head(drs);
        let tier = al_at(dr, 1);
        let hits = xao_ematch_rule_dir(dr, empty_env, eg, shadow);
        if hits.is_none() {
            xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, t2, t3)
        } else if (tier == 1) {
            xao_match_active_drs(tail(drs), empty_env, eg, shadow, xao_rev_append(hits, t1), t2, t3)
        } else if (tier == 2) {
            xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, xao_rev_append(hits, t2), t3)
        } else {
            xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, t2, xao_rev_append(hits, t3))
        }
    }
}

/// Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
pub fn xao_collect_matches_indexed(law_idx: Val, eg: Val, shadow: Val) -> Val {
    let op_rules = al_at(law_idx, 1);
    let lit_rules = al_at(law_idx, 2);
    let empty_env = al_at(law_idx, 5);
    let rlists0 = (if lit_rules.is_none() { None } else { vec![lit_rules] });
    let rlists = xao_collect_active_dr_lists(map_keys(xao_eg_opnids(eg)), op_rules, shadow, rlists0);
    if rlists.is_none() {
        None
    } else if tail(rlists).is_none() {
        xao_match_active_drs(head(rlists), empty_env, eg, shadow, None, None, None)
    } else {
        let merged = xao_merge_dr_lists(tail(rlists), head(rlists));
        xao_match_active_drs(merged, empty_env, eg, shadow, None, None, None)
    }
}

/// Concretize matched env vars -> smallest AST-size nid in each e-class
pub fn xao_nd_size_eval(nd: Val) -> Val {
    let sz = xao_nd_size(nd);
    if (sz >= 0) {
        sz
    } else {
        xao_ast_size(xao_nd_expr(nd))
    }
}

/// Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
pub fn xao_scan_min_nid(nids: XaoIntList, bnid: i64, bsz: i64, rawtbl: XaoRawTable) -> i64 {
    if nids.is_none() {
        bnid
    } else {
        let n = head(nids);
        let sz = xao_nd_size_eval(rawtbl.get(n));
        if ((sz < bsz) || ((sz == bsz) && (n < bnid))) {
            xao_scan_min_nid(tail(nids), n, sz, rawtbl)
        } else {
            xao_scan_min_nid(tail(nids), bnid, bsz, rawtbl)
        }
    }
}

/// Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
pub fn xao_pick_min_nid(cid: i64, eg: Vec<Val>) -> i64 {
    let rcid = xao_find(cid, xao_eg_uf(eg));
    let nids = al_map_get_or(xao_eg_classes(eg), rcid, None);
    if nids.is_none() {
        rcid
    } else if tail(nids).is_none() {
        head(nids)
    } else {
        let rawtbl = xao_eg_raw(eg);
        let n0 = head(nids);
        xao_scan_min_nid(tail(nids), n0, xao_nd_size_eval(rawtbl.get(n0)), rawtbl)
    }
}

/// Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
pub fn xao_concretize_env_loop(keys: XaoSymList, env: XaoSymIntMap, eg: Vec<Val>, acc: XaoUniqSymIntMap) -> XaoUniqSymIntMap {
    if keys.is_none() {
        acc
    } else {
        let v = head(keys);
        let cid = env.get(v);
        let nid = xao_pick_min_nid(cid, eg);
        xao_concretize_env_loop(tail(keys), env, eg, map_put(acc, v, nid))
    }
}

/// Verify cached purity of all concretized pattern variables required pure by a rewrite rule.
pub fn xao_check_cenv_pure(pvars: XaoSymList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, impure_fns: Val) -> bool {
    if pvars.is_none() {
        true
    } else {
        let v = head(pvars);
        let nid = al_map_get_or(cenv, v, -1);
        if (nid < 0) {
            None
        } else {
            let nd = rawtbl.get(nid);
            let p = xao_nd_pure(nd);
            if al_eq(p, true) {
                xao_check_cenv_pure(tail(pvars), cenv, rawtbl, shadow, impure_fns)
            } else if p.is_none() {
                None
            } else if al_truthy(xao_pure_expr_sh_p(xao_nd_expr(nd), shadow, impure_fns)) {
                xao_check_cenv_pure(tail(pvars), cenv, rawtbl, shadow, impure_fns)
            } else {
                None
            }
        }
    }
}

/// Verify type and totality guards on the concrete expressions chosen for a matched rewrite.
pub fn xao_check_cenv_reqs(reqs: XaoReqList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap) -> bool {
    if reqs.is_none() {
        true
    } else {
        let rq = head(reqs);
        let v = head(rq);
        let kind = tail(rq);
        let nid = al_map_get_or(cenv, v, -1);
        if (nid < 0) {
            None
        } else {
            let nd = rawtbl.get(nid);
            if nd.is_none() {
                None
            } else if al_truthy(xao_expr_satisfies_req_p(xao_nd_expr(nd), kind, shadow, int_vars)) {
                xao_check_cenv_reqs(tail(reqs), cenv, rawtbl, shadow, int_vars)
            } else {
                None
            }
        }
    }
}

/// Concrete expression of every bound law variable of a concretized e-match.
pub fn xao_cenv_exprs(ks: Val, cenv: XaoSymIntMap, rawtbl: XaoRawTable, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let nd = rawtbl.get(cenv.get(head(ks)));
        xao_cenv_exprs(tail(ks), cenv, rawtbl, (if nd.is_none() { acc } else { map_put(acc, head(ks), xao_nd_expr(nd)) }))
    }
}

/// E-graph form of xao-law-type-ok-k-p on the match's concrete expressions; k is the declared return class when the
/// matched class is the root e-class of a def body root, else nil.
pub fn xao_match_type_ok_p(rname: Val, repl: Val, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap, k: Val) -> bool {
    if (al_truthy(xao_type_narrowing_law_p(rname)) && k.is_none()) {
        None
    } else if (al_truthy(xao_type_narrowing_law_p(rname)) ||
        al_eq(rname, sym("if-true")) ||
        al_eq(rname, sym("if-false"))) {
        let xenv = xao_cenv_exprs(map_keys(cenv), cenv, rawtbl, HashMap::new());
        let res = xao_subst_sexp(repl, xenv);
        if al_truthy(head(res)) {
            xao_law_type_ok_k_p(rname, xenv, tail(res), shadow, int_vars, k)
        } else {
            None
        }
    } else {
        true
    }
}

/// Recursively intern substituted argument patterns into the e-graph.
pub fn xao_intern_subst_list(pats: Vec<Val>, cenv: XaoSymIntMap, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, acc: XaoIntList) -> (XaoIntList, Vec<Val>) {
    if pats.is_none() {
        (reverse(acc), eg)
    } else {
        let (cid, eg1) = xao_intern_subst(head(pats), cenv, eg, impure_fns, shadow);
        xao_intern_subst_list(tail(pats), cenv, eg1, impure_fns, shadow, cons(cid, acc))
    }
}

/// Instantiate and intern a compiled pattern under a concrete node-ID substitution.
pub fn xao_intern_subst(pat: Val, cenv: XaoSymIntMap, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    let tag = head(pat);
    if al_eq(tag, sym("pvar")) {
        (cenv.get(tail(pat)), eg)
    } else if al_eq(tag, sym("plit")) {
        xao_intern_raw(cons(sym("leaf"), tail(pat)), eg, impure_fns, shadow)
    } else if al_eq(tag, sym("papp")) {
        let (cids, eg1) = xao_intern_subst_list(nth(2, pat), cenv, eg, impure_fns, shadow, None);
        xao_intern_raw(vec![sym("app"), nth(1, pat), cids], eg1, impure_fns, shadow)
    } else {
        (0, eg)
    }
}

/// Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
pub fn xao_mark_reduced(nid: i64, eg: Vec<Val>) -> Vec<Val> {
    let nd = xao_eg_raw(eg).get(nid);
    let cn = xao_canon_enode(xao_nd_enode(nd), xao_eg_uf(eg));
    let target = al_map_get_or(xao_eg_hcons(eg), cn, nid);
    vec![
        xao_eg_next(eg),
        xao_eg_uf(eg),
        xao_eg_raw(eg),
        xao_eg_hcons(eg),
        xao_eg_classes(eg),
        xao_eg_pedges(eg),
        map_put(xao_eg_reduced(eg), target, true),
        xao_eg_opnids(eg)
    ]
}

/// Guard-check, concretize, intern, and union one e-match under the node cap, recording its rule proof edge (rctx is
/// (root-nid . k) for a def body root with declared return class k, else nil).
pub fn xao_apply_one_match(m: Val, node_cap: Val, eg: Val, impure_fns: Val, shadow: Val, int_vars: Val, rctx: Val) -> Val {
    let hardcap = al_wrap((node_cap * 4));
    if ((node_cap <= 0) || (xao_eg_next(eg) >= hardcap)) {
        (None, eg)
    } else {
        let cid = xao_find(al_at(m, 0), xao_eg_uf(eg));
        let env = al_at(m, 1);
        let pat = al_at(m, 2);
        let repl = al_at(m, 3);
        let rname = al_at(m, 4);
        let dir = al_at(m, 5);
        let is_bidi = al_at(m, 6);
        let pvars = al_at(m, 7);
        let reqs = al_at(m, 8);
        let rcid = xao_rhs_resolve(repl, env, eg);
        if ((!rcid.is_none()) && (rcid == cid)) {
            (None, eg)
        } else if (rcid.is_none() && (xao_eg_hcons(eg).len() >= node_cap)) {
            (None, eg)
        } else {
            let cenv = xao_concretize_env_loop(map_keys(env), env, eg, HashMap::new());
            if (!(al_truthy(xao_check_cenv_pure(pvars, cenv, xao_eg_raw(eg), shadow, impure_fns)) &&
                al_truthy(xao_check_cenv_reqs(reqs, cenv, xao_eg_raw(eg), shadow, int_vars)) &&
                al_truthy(xao_match_type_ok_p(rname, repl, cenv, xao_eg_raw(eg), shadow, int_vars, if ((!rctx.is_none()) && (cid == xao_find(head(rctx), xao_eg_uf(eg)))) {
                    tail(rctx)
                } else {
                    None
                })))) {
                (None, eg)
            } else {
                let (nidl, eg1) = xao_intern_subst(pat, cenv, eg, impure_fns, shadow);
                let (nidr, eg2) = xao_intern_subst(repl, cenv, eg1, impure_fns, shadow);
                let eg3 = (if al_truthy(is_bidi) { eg2 } else { xao_mark_reduced(nidl, eg2) });
                let rl = xao_find(nidl, xao_eg_uf(eg3));
                let rr = xao_find(nidr, xao_eg_uf(eg3));
                if (rl == rr) {
                    (None, eg3)
                } else {
                    let edge = vec![nidl, nidr, sym("rule"), rname, dir];
                    (true, xao_union_roots(rl, rr, edge, eg3))
                }
            }
        }
    }
}

/// Apply a batch of tiered e-matches to the e-graph and report whether any union occurred.
pub fn xao_apply_matches_loop(matches: Val, node_cap: Val, eg: Val, impure_fns: Val, shadow: Val, int_vars: Val, rctx: Val, chg: Val) -> Val {
    if matches.is_none() {
        (chg, eg)
    } else {
        let (schg, eg1) = xao_apply_one_match(head(matches), node_cap, eg, impure_fns, shadow, int_vars, rctx);
        xao_apply_matches_loop(tail(matches), node_cap, eg1, impure_fns, shadow, int_vars, rctx, (if al_truthy(chg) { chg } else { schg }))
    }
}

/// Safe constant folding pass inside e-graph saturation
/// Find an exact integer literal leaf node inside an e-class for constant folding.
pub fn xao_find_num_nid(nids: XaoIntList, rawtbl: XaoRawTable) -> Val {
    if nids.is_none() {
        None
    } else {
        let nid = head(nids);
        let enode = xao_nd_enode(rawtbl.get(nid));
        if (al_eq(head(enode), sym("leaf")) && al_truthy(xao_int_lit_p(tail(enode)))) {
            nid
        } else {
            xao_find_num_nid(tail(nids), rawtbl)
        }
    }
}

/// Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
pub fn xao_try_fold_nid(op: Symbol, nid: i64, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (bool, Vec<Val>) {
    xao_try_fold_nid_g(op, nid, node_cap, eg, impure_fns, shadow, None)
}

/// Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
pub fn xao_try_fold_nid_g(op: Symbol, nid: i64, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, gen: Val) -> (bool, Vec<Val>) {
    if ((node_cap <= 0) || shadow.contains_key(op) || (xao_eg_next(eg) >= al_wrap((node_cap * 4)))) {
        (None, eg)
    } else {
        let enode = xao_nd_enode(xao_eg_raw(eg).get(nid));
        let args = nth(2, enode);
        if (!(al_truthy(xao_list_len_eq(args, 2)))) {
            (None, eg)
        } else {
            let uf = xao_eg_uf(eg);
            let cls = xao_eg_classes(eg);
            let rawtbl = xao_eg_raw(eg);
            let c1 = xao_find(nth(0, args), uf);
            let c2 = xao_find(nth(1, args), uf);
            let n1 = xao_find_num_nid(al_map_get_or(cls, c1, None), rawtbl);
            let n2 = xao_find_num_nid(al_map_get_or(cls, c2, None), rawtbl);
            if (n1.is_none() || n2.is_none()) {
                (None, eg)
            } else {
                let v1 = xao_nd_expr(rawtbl.get(n1));
                let v2 = xao_nd_expr(rawtbl.get(n2));
                let ev = if al_truthy(gen) {
                    xao_eval_generic_fold(op, v1, v2)
                } else {
                    xao_eval_const_fold(op, v1, v2)
                };
                if head(ev).is_none() {
                    (None, eg)
                } else {
                    let res = tail(ev);
                    let rcid = xao_find(nid, uf);
                    let hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), res), -1);
                    if ((hit >= 0) && (xao_find(hit, uf) == rcid)) {
                        (None, eg)
                    } else if ((hit < 0) && (xao_eg_hcons(eg).len() >= node_cap)) {
                        (None, eg)
                    } else {
                        let (nidl, eg1) = xao_intern_raw(vec![sym("app"), op, vec![n1, n2]], eg, impure_fns, shadow);
                        let (nidr, eg2) = xao_intern_raw(cons(sym("leaf"), res), eg1, impure_fns, shadow);
                        let eg3 = xao_mark_reduced(nidl, eg2);
                        let rl = xao_find(nidl, xao_eg_uf(eg3));
                        let rr = xao_find(nidr, xao_eg_uf(eg3));
                        if (rl == rr) {
                            (None, eg3)
                        } else {
                            let edge = vec![nidl, nidr, sym("const-fold"), sym("const-fold"), sym("fwd")];
                            (true, xao_union_roots(rl, rr, edge, eg3))
                        }
                    }
                }
            }
        }
    }
}

/// Attempt constant folding across all e-nodes indexed under one arithmetic operator.
pub fn xao_fold_op_nids(op: Symbol, nids: XaoIntList, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, chg: bool) -> (bool, Vec<Val>) {
    if nids.is_none() {
        (chg, eg)
    } else {
        let (schg, eg1) = xao_try_fold_nid(op, head(nids), node_cap, eg, impure_fns, shadow);
        xao_fold_op_nids(op, tail(nids), node_cap, eg1, impure_fns, shadow, (if al_truthy(chg) { chg } else { schg }))
    }
}

/// Run constant folding across all foldable unshadowed arithmetic operators.
pub fn xao_const_fold_ops_loop(ops: XaoSymList, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, chg: bool) -> (bool, Vec<Val>) {
    if ops.is_none() {
        (chg, eg)
    } else {
        let op = head(ops);
        let nids = (if shadow.contains_key(op) { None } else { al_map_get_or(xao_eg_opnids(eg), op, None) });
        if nids.is_none() {
            xao_const_fold_ops_loop(tail(ops), node_cap, eg, impure_fns, shadow, chg)
        } else {
            let (schg, eg1) = xao_fold_op_nids(op, nids, node_cap, eg, impure_fns, shadow, None);
            xao_const_fold_ops_loop(tail(ops), node_cap, eg1, impure_fns, shadow, (if al_truthy(chg) { chg } else { schg }))
        }
    }
}

/// Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
pub fn xao_const_fold_pass(node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (bool, Vec<Val>) {
    xao_const_fold_ops_loop(vec![sym("fx+"), sym("fx-"), sym("fx*")], node_cap, eg, impure_fns, shadow, None)
}

/// Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
pub fn xao_root_fold_pass(rctx: Val, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (bool, Vec<Val>) {
    if (rctx.is_none() || (!(al_eq(tail(rctx), sym("i64"))))) {
        (None, eg)
    } else {
        xao_root_fold_ops(vec![sym("+"), sym("-"), sym("*")], head(rctx), node_cap, eg, impure_fns, shadow, None)
    }
}

/// Fold the root-class nodes of each unshadowed generic op in turn.
pub fn xao_root_fold_ops(ops: Val, root_nid: i64, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, chg: bool) -> (bool, Vec<Val>) {
    if ops.is_none() {
        (chg, eg)
    } else {
        let nids = if shadow.contains_key(head(ops)) {
            None
        } else {
            al_map_get_or(xao_eg_opnids(eg), head(ops), None)
        };
        let (schg, eg1) = xao_root_fold_nids(head(ops), nids, root_nid, node_cap, eg, impure_fns, shadow, None);
        xao_root_fold_ops(tail(ops), root_nid, node_cap, eg1, impure_fns, shadow, (if al_truthy(chg) { chg } else { schg }))
    }
}

/// Fold only those nodes of one generic op that sit in the root e-class.
pub fn xao_root_fold_nids(op: Symbol, nids: XaoIntList, root_nid: i64, node_cap: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet, chg: bool) -> (bool, Vec<Val>) {
    if nids.is_none() {
        (chg, eg)
    } else if (xao_find(head(nids), xao_eg_uf(eg)) == xao_find(root_nid, xao_eg_uf(eg))) {
        let (schg, eg1) = xao_try_fold_nid_g(op, head(nids), node_cap, eg, impure_fns, shadow, true);
        xao_root_fold_nids(op, tail(nids), root_nid, node_cap, eg1, impure_fns, shadow, (if al_truthy(chg) { chg } else { schg }))
    } else {
        xao_root_fold_nids(op, tail(nids), root_nid, node_cap, eg, impure_fns, shadow, chg)
    }
}

/// Check if an e-class already contains an unreduced leaf node (minimum possible cost).
pub fn xao_root_const_opt_loop(nids: XaoIntList, rawtbl: XaoRawTable, red: XaoIntSet) -> bool {
    if nids.is_none() {
        None
    } else {
        let nid = head(nids);
        let enode = xao_nd_enode(rawtbl.get(nid));
        if (al_eq(head(enode), sym("leaf")) && (!red.contains_key(nid))) {
            true
        } else {
            xao_root_const_opt_loop(tail(nids), rawtbl, red)
        }
    }
}

/// Short-circuit saturation early once the root e-class contains an irreducible leaf.
pub fn xao_root_optimal_p(root_nid: i64, eg: Vec<Val>) -> bool {
    let rcid = xao_find(root_nid, xao_eg_uf(eg));
    let nids = al_map_get_or(xao_eg_classes(eg), rcid, None);
    xao_root_const_opt_loop(nids, xao_eg_raw(eg), xao_eg_reduced(eg))
}

/// Drive equality saturation (e-match, constant fold, apply, rebuild) until fixed point, leaf optimality, or cap; rctx
/// is (root-nid . k) for a def body root with declared return class k (root exception), else nil.
pub fn xao_sat_loop(eg: Val, root_nid: Val, law_idx: Val, iter: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, rctx: Val) -> Val {
    if ((max_iters <= 0) || (node_cap <= 0) || (iter >= max_iters)) {
        (iter, eg)
    } else if al_truthy(xao_root_optimal_p(root_nid, eg)) {
        (iter, eg)
    } else {
        let matches = xao_collect_matches_indexed(law_idx, eg, shadow);
        let (fchg0, eg0) = xao_const_fold_pass(node_cap, eg, impure_fns, shadow);
        let (gchg, eg1) = xao_root_fold_pass(rctx, node_cap, eg0, impure_fns, shadow);
        let (mchg, eg2) = xao_apply_matches_loop(matches, node_cap, eg1, impure_fns, shadow, int_vars, rctx, None);
        if (!(al_truthy(fchg0) || al_truthy(gchg) || al_truthy(mchg))) {
            (iter, eg2)
        } else {
            let eg3 = xao_rebuild(eg2);
            xao_sat_loop(eg3, root_nid, law_idx, al_wrap((iter + 1)), max_iters, node_cap, impure_fns, shadow, int_vars, rctx)
        }
    }
}

/// Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
///   leaf/constants: 10 (1)
///   fxshl/fxshr:    10 (1)
///   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
///   general calls:  30 (3)
///   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
pub fn xao_op_cost(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("fxshl") {
        10
    } else if __xar_case_k == sym("fxshr") {
        10
    } else if __xar_case_k == sym("+") {
        20
    } else if __xar_case_k == sym("-") {
        20
    } else if __xar_case_k == sym("fx+") {
        20
    } else if __xar_case_k == sym("fx-") {
        20
    } else if __xar_case_k == sym("fxand") {
        20
    } else if __xar_case_k == sym("fxor") {
        20
    } else if __xar_case_k == sym("fxxor") {
        20
    } else if __xar_case_k == sym("not") {
        20
    } else if __xar_case_k == sym("car") {
        20
    } else if __xar_case_k == sym("cdr") {
        20
    } else if __xar_case_k == sym("fx*") {
        40
    } else if __xar_case_k == sym("*") {
        40
    } else if __xar_case_k == sym("/") {
        40
    } else if __xar_case_k == sym("mod") {
        40
    } else if __xar_case_k == sym("fx/") {
        40
    } else if __xar_case_k == sym("fxmod") {
        40
    } else if __xar_case_k == sym("reverse") {
        40
    } else if __xar_case_k == sym("append") {
        40
    } else {
        30
    }
}

/// Relax in the original class/member order, indexing each class's cost and chosen node in two packed slots.
// !unique: costs: !i64-vec, -> !i64-vec
pub fn xao_cost_relax_all(all_ckeys: XaoIntList, ckeys: XaoIntList, nids: XaoIntList, cid: i64, cur_nid: i64, cur_args: XaoIntList, cur_acc: i64, cls: XaoClassMap, costs: Vec<i64>, uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet, chg: bool, lim: i64) -> Vec<i64> {
    if (!cur_args.is_none()) {
        let rc = xao_find(head(cur_args), uf);
        let cost = al_at(costs, al_wrap((rc * 2)));
        let sum_2 = al_wrap((cur_acc + cost));
        if ((cost < 0) || (sum_2 < 0)) {
            xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        } else {
            xao_cost_relax_all(all_ckeys, ckeys, nids, cid, cur_nid, tail(cur_args), sum_2, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (cur_acc >= 0) {
        let slot = al_wrap((cid * 2));
        let cur = al_at(costs, slot);
        let best_slot = al_wrap((slot + 1));
        if ((cur < 0) || (cur_acc < cur) || ((cur_acc == cur) && (cur_nid < al_at(costs, best_slot)))) {
            let c1: Vec<i64> = map_put(costs, slot, cur_acc); // !unique
            xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, map_put(c1, best_slot, cur_nid), uf, rawtbl, red, true, lim)
        } else {
            xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (!nids.is_none()) {
        let nid = head(nids);
        let enode = xao_nd_enode(rawtbl.get(nid));
        let pen = (if red.contains_key(nid) { 1 } else { 0 });
        if al_eq(head(enode), sym("leaf")) {
            xao_cost_relax_all(all_ckeys, ckeys, tail(nids), cid, nid, None, al_wrap((10 + pen)), cls, costs, uf, rawtbl, red, chg, lim)
        } else {
            let base = al_wrap((xao_op_cost(head(tail(enode))) + pen));
            xao_cost_relax_all(all_ckeys, ckeys, tail(nids), cid, nid, head(tail(tail(enode))), base, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (!ckeys.is_none()) {
        let ncid = head(ckeys);
        xao_cost_relax_all(all_ckeys, tail(ckeys), cls.get(ncid), ncid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    } else if (chg.is_none() || (lim <= 1)) {
        costs
    } else {
        xao_cost_relax_all(all_ckeys, all_ckeys, None, 0, 0, None, -1, cls, costs, uf, rawtbl, red, None, al_wrap((lim - 1)))
    }
}

/// Relax extraction costs for very large graphs without requiring one contiguous vector.
pub fn xao_cost_relax_sparse(all_ckeys: XaoIntList, ckeys: XaoIntList, nids: XaoIntList, cid: i64, cur_nid: i64, cur_args: XaoIntList, cur_acc: i64, cls: XaoClassMap, costs: XaoUniqSparseCosts, uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet, chg: bool, lim: i64) -> XaoUniqSparseCosts {
    if (!cur_args.is_none()) {
        let rc = xao_find(head(cur_args), uf);
        let entry = costs.get(rc);
        let sum_2 = (if entry.is_none() { -1 } else { al_wrap((cur_acc + head(entry))) });
        if (sum_2 < 0) {
            xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        } else {
            xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, cur_nid, tail(cur_args), sum_2, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (cur_acc >= 0) {
        let cur = costs.get(cid);
        if (cur.is_none() || (cur_acc < head(cur)) || ((cur_acc == head(cur)) && (cur_nid < tail(cur)))) {
            xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, map_put(costs, cid, cons(cur_acc, cur_nid)), uf, rawtbl, red, true, lim)
        } else {
            xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (!nids.is_none()) {
        let nid = head(nids);
        let enode = xao_nd_enode(rawtbl.get(nid));
        let pen = (if red.contains_key(nid) { 1 } else { 0 });
        if al_eq(head(enode), sym("leaf")) {
            xao_cost_relax_sparse(all_ckeys, ckeys, tail(nids), cid, nid, None, al_wrap((10 + pen)), cls, costs, uf, rawtbl, red, chg, lim)
        } else {
            let base = al_wrap((xao_op_cost(head(tail(enode))) + pen));
            xao_cost_relax_sparse(all_ckeys, ckeys, tail(nids), cid, nid, head(tail(tail(enode))), base, cls, costs, uf, rawtbl, red, chg, lim)
        }
    } else if (!ckeys.is_none()) {
        let ncid = head(ckeys);
        xao_cost_relax_sparse(all_ckeys, tail(ckeys), cls.get(ncid), ncid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    } else if (chg.is_none() || (lim <= 1)) {
        costs
    } else {
        xao_cost_relax_sparse(all_ckeys, all_ckeys, None, 0, 0, None, -1, cls, costs, uf, rawtbl, red, None, al_wrap((lim - 1)))
    }
}

/// Use two packed slots per node ID for ordinary graphs; keep a sparse fallback for large inputs.
pub fn xao_compute_costs(eg: Vec<Val>) -> Val {
    let cls = xao_eg_classes(eg);
    let ckeys = map_keys(cls);
    let lim = al_wrap((cls.len() + 2));
    let n = xao_eg_next(eg);
    let uf = xao_eg_uf(eg);
    let raw = xao_eg_raw(eg);
    let red = xao_eg_reduced(eg);
    if (n > 65536) {
        xao_cost_relax_sparse(ckeys, ckeys, None, 0, 0, None, -1, cls, HashMap::new(), uf, raw, red, None, lim)
    } else {
        let costs: Vec<i64> = vec![-1; (al_wrap((n * 2))) as usize]; // !unique
        xao_cost_relax_all(ckeys, ckeys, None, 0, 0, None, -1, cls, costs, uf, raw, red, None, lim)
    }
}

/// Read the chosen node from either representation, or -1 when no candidate resolved.
pub fn xao_cost_best_nid(costs: Val, cid: i64) -> i64 {
    if i64_vecp(costs) {
        let slot = al_wrap((al_wrap((cid * 2)) + 1));
        if (slot < costs.len()) {
            al_at(costs, slot)
        } else {
            -1
        }
    } else {
        let entry = costs.get(cid);
        if entry.is_none() {
            -1
        } else {
            tail(entry)
        }
    }
}

/// Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
/// Recursively extract optimal concrete child node IDs for an extracted operator application.
pub fn xao_extract_args_loop(args: XaoIntList, costs: Val, eg: Vec<Val>, vis: XaoIntSet, impure_fns: Val, shadow: XaoShadowSet, acc: XaoIntList) -> (XaoIntList, Vec<Val>) {
    if args.is_none() {
        (reverse(acc), eg)
    } else {
        let (bcid, eg1) = xao_extract_best(head(args), costs, eg, vis, impure_fns, shadow);
        xao_extract_args_loop(tail(args), costs, eg1, vis, impure_fns, shadow, cons(bcid, acc))
    }
}

/// Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
pub fn xao_extract_best(cid: i64, costs: Val, eg: Vec<Val>, vis: XaoIntSet, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    let rcid = xao_find(cid, xao_eg_uf(eg));
    let bnid = xao_cost_best_nid(costs, rcid);
    if ((bnid < 0) || vis.contains_key(rcid)) {
        (xao_pick_min_nid(rcid, eg), eg)
    } else {
        let nd = xao_eg_raw(eg).get(bnid);
        if nd.is_none() {
            (xao_pick_min_nid(rcid, eg), eg)
        } else {
            let enode = xao_nd_enode(nd);
            if al_eq(head(enode), sym("leaf")) {
                (bnid, eg)
            } else {
                let vis2 = map_put(vis, rcid, true);
                let (bcids, eg1) = xao_extract_args_loop(nth(2, enode), costs, eg, vis2, impure_fns, shadow, None);
                xao_intern_raw(vec![sym("app"), nth(1, enode), bcids], eg1, impure_fns, shadow)
            }
        }
    }
}

/// Spanning-forest proof explanation (HAMT adjacency + BFS + general N-ary congruence lifting)
/// Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
pub fn xao_flip_dir(dir: Symbol) -> Symbol {
    if al_eq(dir, sym("fwd")) {
        sym("bwd")
    } else {
        sym("fwd")
    }
}

/// Add a directed edge entry to the proof-graph adjacency map.
pub fn xao_add_adj(u: i64, v: i64, fwd_p: bool, edge: Vec<Val>, adj: XaoAdjMap) -> XaoAdjMap {
    let old = al_map_get_or(adj, u, None);
    map_put(adj, u, cons(vec![v, fwd_p, edge], old))
}

/// Linear-map variant adding a directed edge entry while constructing the proof-graph adjacency table.
pub fn xao_add_adj_lin(u: i64, v: i64, fwd_p: bool, edge: Vec<Val>, adj: XaoUniqAdjMap) -> XaoUniqAdjMap {
    let old = al_map_get_or(adj, u, None);
    map_put(adj, u, cons(vec![v, fwd_p, edge], old))
}

/// Build an undirected adjacency HAMT from all recorded rule, const-fold, and congruence proof edges.
pub fn xao_build_adj_loop(pf: Vec<Vec<Val>>, adj: XaoUniqAdjMap) -> XaoUniqAdjMap {
    if pf.is_none() {
        adj
    } else {
        let edge = head(pf);
        let u = al_at(edge, 0);
        let v = al_at(edge, 1);
        let adj1: XaoUniqAdjMap = xao_add_adj_lin(u, v, true, edge, adj);
        let adj2: XaoUniqAdjMap = xao_add_adj_lin(v, u, None, edge, adj1);
        xao_build_adj_loop(tail(pf), adj2)
    }
}

/// Reconstruct the shortest proof-edge path from BFS parent pointers.
pub fn xao_trace_bfs(node: i64, par: XaoBfsParMap, acc: Vec<(bool, Vec<Val>)>) -> Vec<(bool, Vec<Val>)> {
    let hit = par.get(node);
    if hit.is_none() {
        acc
    } else {
        xao_trace_bfs(head(hit), par, cons(tail(hit), acc))
    }
}

/// Two-stack BFS loop over the e-graph proof adjacency graph to find a shortest rewrite witness path from source to extracted e-node.
pub fn xao_bfs_step(nbrs: Vec<Vec<Val>>, cur: i64, qfront: XaoIntList, qback: XaoIntList, dst: i64, adj: XaoAdjMap, vis: XaoUniqIntSet, par: XaoUniqBfsParMap) -> Vec<(bool, Vec<Val>)> {
    if (!nbrs.is_none()) {
        let rec = head(nbrs);
        let nb = al_at(rec, 0);
        if vis.contains_key(nb) {
            xao_bfs_step(tail(nbrs), cur, qfront, qback, dst, adj, vis, par)
        } else {
            let nvis: XaoUniqIntSet = map_put(vis, nb, true);
            let steprec = cons(cur, cons(al_at(rec, 1), al_at(rec, 2)));
            let npar: XaoUniqBfsParMap = map_put(par, nb, steprec);
            if (nb == dst) {
                xao_trace_bfs(dst, npar, None)
            } else {
                xao_bfs_step(tail(nbrs), cur, qfront, cons(nb, qback), dst, adj, nvis, npar)
            }
        }
    } else if (!qfront.is_none()) {
        let ncur = head(qfront);
        xao_bfs_step(al_map_get_or(adj, ncur, None), ncur, tail(qfront), qback, dst, adj, vis, par)
    } else if (!qback.is_none()) {
        let nf = reverse(qback);
        xao_bfs_step(al_map_get_or(adj, head(nf), None), head(nf), tail(nf), None, dst, adj, vis, par)
    } else {
        None
    }
}

/// Find a shortest sequence of proof edges connecting two node IDs in the proof forest.
pub fn xao_bfs_path(src: i64, dst: i64, adj: XaoAdjMap) -> Vec<(bool, Vec<Val>)> {
    if (src == dst) {
        None
    } else {
        let v0: XaoUniqIntSet = map_put(HashMap::new(), src, true);
        xao_bfs_step(al_map_get_or(adj, src, None), src, None, None, dst, adj, v0, HashMap::new())
    }
}

/// Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
pub fn xao_exprs_of_nids(nids: Val, rawtbl: Val, acc: Val) -> Val {
    if nids.is_none() {
        reverse(acc)
    } else {
        xao_exprs_of_nids(tail(nids), rawtbl, cons(xao_nd_expr(rawtbl.get(head(nids))), acc))
    }
}

/// Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
pub fn xao_lift_arg_steps(op: Val, rev_prefix: Val, suffix: Val, steps: Val, acc: Val) -> Val {
    if steps.is_none() {
        reverse(acc)
    } else {
        let st = head(steps);
        let sfrom = nth(0, st);
        let sto = nth(1, st);
        let srule = nth(2, st);
        let sdir = nth(3, st);
        let nfrom = cons(op, xao_rev_append(rev_prefix, cons(sfrom, suffix)));
        let nto = cons(op, xao_rev_append(rev_prefix, cons(sto, suffix)));
        xao_lift_arg_steps(op, rev_prefix, suffix, tail(steps), cons(vec![nfrom, nto, srule, sdir], acc))
    }
}

/// Lift only changed arguments, carrying a reversed output list so each lifted step is appended once.
pub fn xao_expand_cong_args(op: Val, a_rem: Val, b_rem: Val, rev_prefix: Val, adj: Val, rawtbl: Val, depth: Val, rev_steps: Val) -> Val {
    if (a_rem.is_none() || b_rem.is_none()) {
        reverse(rev_steps)
    } else {
        let ai = head(a_rem);
        let bi = head(b_rem);
        let tail_a = tail(a_rem);
        let tail_b = tail(b_rem);
        let sub = xao_explain_nodes(ai, bi, adj, rawtbl, al_wrap((depth - 1)));
        let next = if sub.is_none() {
            rev_steps
        } else {
            xao_rev_append(xao_lift_arg_steps(op, rev_prefix, xao_exprs_of_nids(tail_a, rawtbl, None), sub, None), rev_steps)
        };
        let bexpr = xao_nd_expr(rawtbl.get(bi));
        xao_expand_cong_args(op, tail_a, tail_b, cons(bexpr, rev_prefix), adj, rawtbl, depth, next)
    }
}

/// Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
pub fn xao_expand_one_edge(fwd_p: Val, edge: Val, adj: Val, rawtbl: Val, depth: Val) -> Val {
    let kind = al_at(edge, 2);
    let u = al_at(edge, 0);
    let v = al_at(edge, 1);
    if (al_eq(kind, sym("rule")) || al_eq(kind, sym("const-fold"))) {
        let src = (if al_truthy(fwd_p) { u } else { v });
        let dst = (if al_truthy(fwd_p) { v } else { u });
        let rname = al_at(edge, 3);
        let dir = (if al_truthy(fwd_p) { al_at(edge, 4) } else { xao_flip_dir(al_at(edge, 4)) });
        let tu = xao_nd_expr(rawtbl.get(src));
        let tv = xao_nd_expr(rawtbl.get(dst));
        if (tu == tv) {
            None
        } else {
            vec![vec![tu, tv, rname, dir]]
        }
    } else {
        let n1 = (if al_truthy(fwd_p) { u } else { v });
        let n2 = (if al_truthy(fwd_p) { v } else { u });
        let e1 = xao_nd_enode(rawtbl.get(n1));
        let e2 = xao_nd_enode(rawtbl.get(n2));
        if (al_eq(head(e1), sym("app")) && al_eq(head(e2), sym("app"))) {
            xao_expand_cong_args(nth(1, e1), nth(2, e1), nth(2, e2), None, adj, rawtbl, depth, None)
        } else {
            None
        }
    }
}

/// Flatten proof edges in order without re-copying the accumulated prefix on each edge.
pub fn xao_expand_path(path: Val, adj: Val, rawtbl: Val, depth: Val, rev_steps: Val) -> Val {
    if path.is_none() {
        reverse(rev_steps)
    } else {
        let rec = head(path);
        let sub = xao_expand_one_edge(head(rec), tail(rec), adj, rawtbl, depth);
        xao_expand_path(tail(path), adj, rawtbl, depth, xao_rev_append(sub, rev_steps))
    }
}

/// Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
pub fn xao_explain_nodes(u: Val, v: Val, adj: Val, rawtbl: Val, depth: Val) -> Val {
    if ((u == v) || (depth <= 0)) {
        None
    } else {
        let tu = xao_nd_expr(rawtbl.get(u));
        let tv = xao_nd_expr(rawtbl.get(v));
        if (tu == tv) {
            None
        } else {
            let path = xao_bfs_path(u, v, adj);
            xao_expand_path(path, adj, rawtbl, depth, None)
        }
    }
}

/// Locate a later proof step returning to an already-seen expression so redundant cycles can be cut.
pub fn xao_find_loop_tail(target: Val, steps: Val) -> Val {
    if steps.is_none() {
        None
    } else if (nth(1, head(steps)) == target) {
        cons(true, tail(steps))
    } else {
        xao_find_loop_tail(target, tail(steps))
    }
}

/// Excise redundant rewrite loops from a generated proof step chain.
pub fn xao_prune_steps(steps: Val, acc: Val) -> Val {
    if steps.is_none() {
        reverse(acc)
    } else {
        let st = head(steps);
        let loop_ = xao_find_loop_tail(nth(0, st), steps);
        if (!loop_.is_none()) {
            xao_prune_steps(tail(loop_), acc)
        } else {
            xao_prune_steps(tail(steps), cons(st, acc))
        }
    }
}

/// Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
pub fn xao_explain(src: Val, dst: Val, eg: Val) -> Val {
    let adj = xao_build_adj_loop(xao_eg_pedges(eg), HashMap::new());
    let rawsteps = xao_explain_nodes(src, dst, adj, xao_eg_raw(eg), 64);
    xao_prune_steps(rawsteps, None)
}

/// Drop laws referencing any lexically shadowed symbol before proof verification.
pub fn xao_filter_unshadowed_laws_loop(laws: Val, shadow: Val, acc: Val) -> Val {
    if laws.is_none() {
        reverse(acc)
    } else {
        let law = head(laws);
        if (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(law), shadow)) ||
            al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(law), shadow))) {
            xao_filter_unshadowed_laws_loop(tail(laws), shadow, acc)
        } else {
            xao_filter_unshadowed_laws_loop(tail(laws), shadow, cons(law, acc))
        }
    }
}

/// Filter the law list to only unshadowed laws, short-circuiting when the shadow map is empty.
pub fn xao_filter_unshadowed_laws(laws: Val, shadow: Val) -> Val {
    if (shadow.is_none() || (shadow.len() == 0)) {
        laws
    } else {
        xao_filter_unshadowed_laws_loop(laws, shadow, None)
    }
}

/// Iterative pre-scan checking whether an expression calls any unshadowed law-indexed or constant-foldable operator so irrelevant expressions bypass e-graph building.
pub fn xao_expr_has_relevant_op_loop(stk: Val, rel_ops: Val, shadow: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let cur = head(stk);
        let rem = tail(stk);
        if ((!pairp(cur)) ||
            (!symbolp(head(cur))) ||
            (!al_truthy(xao_proper_list_p(cur))) ||
            al_truthy(xao_special_opaque_head_p(head(cur))) ||
            shadow.contains_key(head(cur))) {
            xao_expr_has_relevant_op_loop(rem, rel_ops, shadow)
        } else if rel_ops.contains_key(head(cur)) {
            true
        } else {
            xao_expr_has_relevant_op_loop(xao_rev_append(tail(cur), rem), rel_ops, shadow)
        }
    }
}

/// Root-to-lambda operator paths in pre-order (quoted data skipped), one reversed head list per literal lambda.
pub fn xao_lambda_paths_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let it = head(stk);
        let e = head(it);
        let path = tail(it);
        let rem = tail(stk);
        if ((!pairp(e)) || al_truthy(xao_fl_form_p(e))) {
            xao_lambda_paths_loop(rem, acc)
        } else if (al_eq(head(e), sym("quote")) || al_eq(head(e), sym("quasiquote"))) {
            xao_lambda_paths_loop(rem, acc)
        } else {
            let p2 = cons((if symbolp(head(e)) { head(e) } else { sym("xao-call") }), path);
            xao_lambda_paths_loop(xao_push_path_items(e, p2, rem), (if al_eq(head(e), sym("lambda")) { cons(path, acc) } else { acc }))
        }
    }
}

/// Push every element of a (possibly dotted) list with the same parent path onto the lambda-path worklist.
pub fn xao_push_path_items(xs: Val, path: Val, stk: Val) -> Val {
    if pairp(xs) {
        xao_push_path_items(tail(xs), path, cons(cons(head(xs), path), stk))
    } else if xs.is_none() {
        stk
    } else {
        cons(cons(xs, path), stk)
    }
}

/// A rewrite must not move, duplicate, drop or create a literal `(lambda ...)`: the compiler checks literal lambdas
/// statically in call heads, typed bindings and fn-typed arguments (and xa-try exempts them), so that can change compilation.
pub fn xao_lambda_moved_p(expr: Val, cand: Val) -> bool {
    (!(xao_lambda_paths_loop(vec![cons(expr, None)], None) == xao_lambda_paths_loop(vec![cons(cand, None)], None)))
}

/// Heads whose slot 0 the compiler reads as a constructor tag: a quoted '__pvec / '__struct_* symbol or an ADT tag
/// number there makes the call a pvec, struct or data value statically.
pub fn xao_vec_like_head_p(h: Val) -> bool {
    (
        al_eq(h, sym("vec")) ||
        (al_eq(h, sym("__xa_raw_f64_struct")) || al_eq(h, sym("__xa_raw_i64_struct")))
    )
}

/// Literal that may act as a constructor tag (number, string, float or quoted form); variables and calls never do.
pub fn xao_tag_lit_p(x: Val) -> bool {
    if pairp(x) {
        (if al_eq(head(x), sym("quote")) { true } else { xao_fl_form_p(x) })
    } else {
        (!symbolp(x))
    }
}

/// Printed keys of the literal slot-0 tags of every vec-like call (quoted data skipped), one per call.
pub fn xao_vec_tags_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if ((!pairp(e)) || al_truthy(xao_fl_form_p(e))) {
            xao_vec_tags_loop(rem, acc)
        } else if (al_eq(head(e), sym("quote")) || al_eq(head(e), sym("quasiquote"))) {
            xao_vec_tags_loop(rem, acc)
        } else {
            xao_vec_tags_loop(xao_push_vec_or_pair(e, rem), if (al_truthy(xao_vec_like_head_p(head(e))) &&
                    pairp(tail(e)) &&
                    al_truthy(xao_tag_lit_p(head(tail(e))))) {
                cons(format_sexp(head(tail(e))), acc)
            } else {
                acc
            })
        }
    }
}

/// Count how many times each key occurs in a list of strings.
pub fn xao_count_keys(ks: Val, m: HashMap<String, i64>) -> Val {
    if ks.is_none() {
        m
    } else {
        xao_count_keys(tail(ks), map_put(m, head(ks), al_wrap((al_map_get_or(m, head(ks), 0) + 1))))
    }
}

/// True when a rewrite puts a literal into the tag slot of more vec-like calls than before (F1: a folded '__pvec,
/// '__struct_* or ADT number would retype a plain (vec ...) and can break compilation).
pub fn xao_vec_tag_created_p(expr: Val, cand: Val) -> bool {
    let kc = xao_vec_tags_loop(vec![cand], None);
    if (!kc.is_none()) {
        {
            let me = xao_count_keys(xao_vec_tags_loop(vec![expr], None), HashMap::new());
            let mc = xao_count_keys(kc, HashMap::new());
            xao_some_key_grew_p(map_keys(mc), mc, me)
        }
    } else {
        None
    }
}

/// True when some key has a larger count in `mc` than in `me`.
pub fn xao_some_key_grew_p(ks: Val, mc: Val, me: Val) -> bool {
    if ks.is_none() {
        None
    } else if (mc.get(head(ks)) > al_map_get_or(me, head(ks), 0)) {
        true
    } else {
        xao_some_key_grew_p(tail(ks), mc, me)
    }
}

/// Keep a vec-like call's original slot-0 argument when its separate optimization produced a new literal (F1).
pub fn xao_keep_vec_tag(hd: Val, args: Val, oargs: Val) -> Val {
    if (al_truthy(xao_vec_like_head_p(hd)) &&
        pairp(args) &&
        pairp(oargs) &&
        al_truthy(xao_tag_lit_p(head(oargs))) &&
        (!(head(oargs) == head(args)))) {
        cons(head(args), tail(oargs))
    } else {
        oargs
    }
}

/// Return the cheapest possible root member directly: only a leaf or zero-argument shift can cost 10.
/// The smallest node ID still wins ties, exactly as in extraction. All other candidates need relaxation.
// local
fn xao_cost10_member(nids: XaoIntList, raw: XaoRawTable, red: XaoIntSet, best: i64) -> i64 {
    if nids.is_none() {
        best
    } else {
        let nid = head(nids);
        if (((best >= 0) && (nid >= best)) || red.contains_key(nid)) {
            xao_cost10_member(tail(nids), raw, red, best)
        } else {
            let enode = xao_nd_enode(raw.get(nid));
            xao_cost10_member(tail(nids), raw, red, if (al_eq(head(enode), sym("leaf")) ||
                    (head(tail(tail(enode))).is_none() &&
                        (al_eq(head(tail(enode)), sym("fxshl")) || al_eq(head(tail(enode)), sym("fxshr"))))) {
                nid
            } else {
                best
            })
        }
    }
}

/// Resolve the known lower bound without a whole-graph table; otherwise use normal cycle-safe extraction.
// local
fn xao_extract_root(root_nid: i64, eg: Vec<Val>, impure_fns: Val, shadow: XaoShadowSet) -> (i64, Vec<Val>) {
    let cid = xao_find(root_nid, xao_eg_uf(eg));
    let best = xao_cost10_member(xao_eg_classes(eg).get(cid), xao_eg_raw(eg), xao_eg_reduced(eg), -1);
    if (best >= 0) {
        (best, eg)
    } else {
        xao_extract_best(cid, xao_compute_costs(eg), eg, HashMap::new(), impure_fns, shadow)
    }
}

/// Run proof-carrying e-graph saturation on a single expression (with opaque subforms already optimized)
/// Returns (values opt-expr steps verified-p changed-p)
pub fn xao_egraph_optimize_single(expr: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val) -> Val {
    xao_egraph_optimize_single_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, None)
}

/// E-graph optimization where k (nil or the declared return class) marks expr as a def body root for the root exception.
pub fn xao_egraph_optimize_single_k(expr: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, k: Val) -> Val {
    if ((!pairp(expr)) ||
        (!symbolp(head(expr))) ||
        (!al_truthy(xao_proper_list_p(expr))) ||
        al_truthy(xao_special_opaque_head_p(head(expr))) ||
        shadow.contains_key(head(expr))) {
        (expr, None, true, None)
    } else {
        let law_idx = xao_ensure_law_index(laws);
        let lit_rules = al_at(law_idx, 2);
        let rel_ops = al_at(law_idx, 3);
        if (lit_rules.is_none() &&
            (!(al_truthy(xao_expr_has_relevant_op_loop(vec![expr], rel_ops, shadow))))) {
            (expr, None, true, None)
        } else {
            let ares = {
                let (root_nid, eg1) = xao_add_expr(expr, xao_eg_empty(), impure_fns, shadow);
                let (_iters, eg2) = xao_sat_loop(eg1, root_nid, law_idx, 0, max_iters, node_cap, impure_fns, shadow, int_vars, (if k.is_none() { None } else { cons(root_nid, k) }));
                if xao_eg_pedges(eg2).is_none() {
                    None
                } else {
                    let (best_nid, eg3) = xao_extract_root(root_nid, eg2, impure_fns, shadow);
                    let nd = xao_eg_raw(eg3).get(best_nid);
                    if nd.is_none() {
                        None
                    } else {
                        let cand = xao_nd_expr(nd);
                        if ((cand == expr) ||
                            al_truthy(xao_lambda_moved_p(expr, cand)) ||
                            al_truthy(xao_vec_tag_created_p(expr, cand))) {
                            None
                        } else {
                            let steps = xao_explain(root_nid, best_nid, eg3);
                            let ok = if steps.is_none() {
                                (expr == cand)
                            } else {
                                xao_verify_chain_loop_k(expr, cand, steps, al_at(law_idx, 4), impure_fns, shadow, int_vars, k)
                            };
                            if al_truthy(ok) {
                                vec![cand, steps]
                            } else {
                                0
                            }
                        }
                    }
                }
            };
            if ares.is_none() {
                (expr, None, true, None)
            } else if vecp(ares) {
                (al_at(ares, 0), al_at(ares, 1), true, true)
            } else {
                (expr, None, None, None)
            }
        }
    }
}

/// Recursive bottom-up optimizer preserving quote, let/let* bindings, lambda params,
/// mv-let vars, case keys, setq target, etc., while tracking lexical shadowing, types & proof certs.
/// Extract non-nil per-binding proof certificates from a list of let/let* binding cert records.
pub fn xao_bcerts_pcerts(bcerts: Val, acc: Val) -> Val {
    if bcerts.is_none() {
        reverse(acc)
    } else {
        let bc = head(bcerts);
        if ((!bc.is_none()) && (!(al_at(bc, 3)).is_none())) {
            xao_bcerts_pcerts(tail(bcerts), cons(al_at(bc, 3), acc))
        } else {
            xao_bcerts_pcerts(tail(bcerts), acc)
        }
    }
}

/// Remove any variables mutated by `setq` inside `expr` from the known-integer-variable map so rewrite preconditions never assume stale types.
pub fn xao_drop_setq_iv(expr: Val, has_setq: Val, iv: Val) -> Val {
    if (has_setq.is_none() || (iv.len() == 0)) {
        iv
    } else {
        xao_intvars_del_syms(xao_collect_setq_vars(expr, None), iv)
    }
}

/// Remove variables mutated by `setq` across a list of expressions from the known-integer-variable map.
pub fn xao_drop_setq_iv_list(exprs: Val, has_setq: Val, iv: Val) -> Val {
    if (has_setq.is_none() || (iv.len() == 0)) {
        iv
    } else {
        xao_intvars_del_syms(xao_collect_setq_vars_list(exprs, None), iv)
    }
}

/// Optimize a sequence of expressions in order while invalidating type facts after any setq.
pub fn xao_opt_expr_list(exprs: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, certs: Val, all_ok: Val, any_chg: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), all_ok, any_chg, reverse(certs))
    } else {
        let (oe, steps, ok, chg, pcert) = xao_optimize_expr_rec(head(exprs), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
        let iv1 = xao_drop_setq_iv(head(exprs), has_setq, int_vars);
        xao_opt_expr_list(tail(exprs), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(oe, acc), cons(pcert, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
    }
}

/// Optimize parallel let/par-let binding RHS expressions and collect per-binding proof certs.
pub fn xao_opt_bindings(binds: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, bcerts: Val, all_ok: Val, any_chg: Val) -> Val {
    if binds.is_none() {
        (reverse(acc), all_ok, any_chg, reverse(bcerts))
    } else {
        let b = head(binds);
        if (pairp(b) && al_truthy(xao_list_len_eq_fast(b, 2))) {
            let (ov, steps, ok, chg, pcert) = xao_optimize_expr_rec(head(tail(b)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            let iv1 = xao_drop_setq_iv(head(tail(b)), has_setq, int_vars);
            let bc = vec![xao_bind_var_sym(b), head(tail(b)), ov, pcert];
            xao_opt_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(vec![head(b), ov], acc), cons(bc, bcerts), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
        } else {
            xao_opt_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(b, acc), cons(None, bcerts), all_ok, any_chg)
        }
    }
}

/// Optimize sequential let* binding RHSes while incrementally updating lexical shadow and type maps.
pub fn xao_opt_letstar_bindings(binds: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, muts: Val, acc: Val, bcerts: Val, all_ok: Val, any_chg: Val) -> Val {
    if binds.is_none() {
        (reverse(acc), shadow, int_vars, vec![all_ok, any_chg, reverse(bcerts)])
    } else {
        let b = head(binds);
        if (pairp(b) && al_truthy(xao_list_len_eq_fast(b, 2))) {
            let (ov, steps, ok, chg, pcert) = xao_optimize_expr_rec(head(tail(b)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            let nb = vec![head(b), ov];
            let vs = xao_bind_var_sym(nb);
            let sh1 = (if vs.is_none() { shadow } else { map_put(shadow, vs, true) });
            let iv0 = xao_drop_setq_iv(head(tail(b)), has_setq, int_vars);
            let iv1 = if muts.is_none() {
                xao_bind_update_intvars(nb, shadow, iv0)
            } else {
                xao_intvars_del_syms(muts, xao_bind_update_intvars(nb, shadow, iv0))
            };
            let bc = vec![vs, head(tail(b)), ov, pcert];
            xao_opt_letstar_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, sh1, iv1, has_setq, epset, muts, cons(nb, acc), cons(bc, bcerts), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
        } else {
            xao_opt_letstar_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, muts, cons(b, acc), cons(None, bcerts), all_ok, any_chg)
        }
    }
}

/// Symbols the compiler reads as a cond catch-all test (t, else, otherwise when not bound): a rewritten test must
/// never become one, since an unbound `else` is an error as an expression but a catch-all as a test.
pub fn xao_cond_marker_p(x: Val) -> bool {
    if symbolp(x) {
        {
            let s = string_downcase(x.to_string());
            ((s == "t") || ((s == "else") || (s == "otherwise")))
        }
    } else {
        None
    }
}

/// The match/recv-match guard marker (`:when`, compared case-insensitively like the compiler).
pub fn xao_when_kw_p(x: Val) -> bool {
    (symbolp(x) && (string_downcase(x.to_string()) == ":when"))
}

/// Guardless clause body after optimization: a first form rewritten into the `:when` marker would be re-read as a
/// guard, so the original first form (never `:when` in a valid guardless clause) is put back.
pub fn xao_guardless_body_fix(body: Val, obody: Val) -> Val {
    if (pairp(obody) &&
        al_truthy(xao_when_kw_p(head(obody))) &&
        (!al_truthy(xao_when_kw_p(head(body))))) {
        cons(head(body), tail(obody))
    } else {
        obody
    }
}

/// Optimize cond clause tests and bodies while preserving else/t markers and tracking setq mutations.
pub fn xao_opt_cond_clauses(clauses: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, certs: Val, all_ok: Val, any_chg: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), all_ok, any_chg, vec![sym("opaque"), certs])
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            let iv1 = xao_drop_setq_iv_list(cl, has_setq, int_vars);
            if (pairp(tail(cl)) && (al_eq(head(cl), sym("else")) || al_eq(head(cl), true))) {
                let (obody, ok, chg, bcerts) = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
                xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(cons(head(cl), obody), acc), xao_append_fast(bcerts, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
            } else {
                let (ocl0, ok, chg0, ccerts) = xao_opt_expr_list(cl, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
                let ocl = if ((!(head(ocl0) == head(cl))) && al_truthy(xao_cond_marker_p(head(ocl0)))) {
                    cons(head(cl), tail(ocl0))
                } else {
                    ocl0
                };
                let chg = (if al_truthy(chg0) { (al_eq(ocl, ocl0) || (!(ocl == cl))) } else { None });
                let ccerts1 = (if al_eq(ocl, ocl0) { ccerts } else { cons(None, tail(ccerts)) });
                xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(ocl, acc), xao_append_fast(ccerts1, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
            }
        } else {
            xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
        }
    }
}

/// Optimize case branch bodies while keeping literal dispatch keys untouched.
pub fn xao_opt_case_clauses(clauses: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, certs: Val, all_ok: Val, any_chg: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), all_ok, any_chg, vec![sym("opaque"), certs])
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            let (obody, ok, chg, bcerts) = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
            xao_opt_case_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(head(cl), obody), acc), xao_append_fast(bcerts, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
        } else {
            xao_opt_case_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
        }
    }
}

/// Optimize match :when guards and bodies with pattern-bound variables shadowed.
pub fn xao_opt_match_clauses(clauses: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, certs: Val, all_ok: Val, any_chg: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), all_ok, any_chg, vec![sym("opaque"), certs])
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl)) && pairp(tail(cl))) {
            let (pat, has_g, guard, body, wkw) = xao_split_match_clause(cl);
            let pvars = xao_collect_match_pat_vars(pat, None);
            let csh = xao_shadow_add_syms(pvars, shadow);
            let civ = xao_intvars_del_syms(pvars, int_vars);
            if al_truthy(has_g) {
                let (og, _gs, ok1, chg1, gpc) = xao_optimize_expr_rec(guard, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset);
                let civ1 = xao_drop_setq_iv(guard, has_setq, civ);
                let (obody, ok2, chg2, bcerts) = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ1, has_setq, epset, None, None, true, None);
                xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xao_append_fast(cons(gpc, bcerts), certs), (if al_truthy(all_ok) { (if al_truthy(ok1) { ok2 } else { None }) } else { None }), (if al_truthy(any_chg) { any_chg } else { (if al_truthy(chg1) { chg1 } else { chg2 }) }))
            } else {
                let (obody0, ok, chg0, bcerts) = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset, None, None, true, None);
                let obody = xao_guardless_body_fix(body, obody0);
                let chg = (if al_truthy(chg0) { (al_eq(obody, obody0) || (!(obody == body))) } else { None });
                let bcerts1 = (if al_eq(obody, obody0) { bcerts } else { cons(None, tail(bcerts)) });
                xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, obody), acc), xao_append_fast(bcerts1, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
            }
        } else {
            xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
        }
    }
}

/// Optimize recv-match timeout expressions, :when guards, and branch bodies while respecting pattern bindings.
pub fn xao_opt_recv_clauses(clauses: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, acc: Val, certs: Val, all_ok: Val, any_chg: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), all_ok, any_chg, vec![sym("opaque"), certs])
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xao_proper_list_p(cl))) {
            if (pairp(head(cl)) &&
                symbolp(head(head(cl))) &&
                (string_downcase(head(head(cl)).to_string()) == ":after")) {
                let a0 = head(cl);
                let has_to = pairp(tail(a0));
                if al_truthy(has_to) {
                    let (oto, _ts, ok1, chg1, tpc) = xao_optimize_expr_rec(head(tail(a0)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
                    let iv1 = xao_drop_setq_iv(head(tail(a0)), has_setq, int_vars);
                    let (obody, ok2, chg2, bcerts) = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, None, None, true, None);
                    let na0 = cons(head(a0), cons(oto, tail(tail(a0))));
                    xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(na0, obody), acc), xao_append_fast(cons(tpc, bcerts), certs), (if al_truthy(all_ok) { (if al_truthy(ok1) { ok2 } else { None }) } else { None }), (if al_truthy(any_chg) { any_chg } else { (if al_truthy(chg1) { chg1 } else { chg2 }) }))
                } else {
                    let (obody, ok, chg, bcerts) = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
                    xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(a0, obody), acc), xao_append_fast(bcerts, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
                }
            } else if pairp(tail(cl)) {
                let (pat, has_g, guard, body, wkw) = xao_split_match_clause(cl);
                let pvars = xao_collect_match_pat_vars(pat, None);
                let csh = xao_shadow_add_syms(pvars, shadow);
                let civ = xao_intvars_del_syms(pvars, int_vars);
                if al_truthy(has_g) {
                    let (og, _gs, ok1, chg1, gpc) = xao_optimize_expr_rec(guard, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset);
                    let civ1 = xao_drop_setq_iv(guard, has_setq, civ);
                    let (obody, ok2, chg2, bcerts) = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ1, has_setq, epset, None, None, true, None);
                    xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xao_append_fast(cons(gpc, bcerts), certs), (if al_truthy(all_ok) { (if al_truthy(ok1) { ok2 } else { None }) } else { None }), (if al_truthy(any_chg) { any_chg } else { (if al_truthy(chg1) { chg1 } else { chg2 }) }))
                } else {
                    let (obody0, ok, chg0, bcerts) = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset, None, None, true, None);
                    let obody = xao_guardless_body_fix(body, obody0);
                    let chg = (if al_truthy(chg0) { (al_eq(obody, obody0) || (!(obody == body))) } else { None });
                    let bcerts1 = (if al_eq(obody, obody0) { bcerts } else { cons(None, tail(bcerts)) });
                    xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, obody), acc), xao_append_fast(bcerts1, certs), (if al_truthy(all_ok) { ok } else { None }), (if al_truthy(any_chg) { any_chg } else { chg }))
                }
            } else {
                xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
            }
        } else {
            xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
        }
    }
}

/// Single-pass classification of a regular call's subexpressions:
///   0 = no special/shadowed descendant AND no relevant law/const-fold op (skip completely!)
///   1 = no special/shadowed descendant, HAS relevant op (run e-graph directly)
///   2 = HAS special/shadowed descendant (optimize children bottom-up first)
pub fn xao_classify_expr_loop(stk: Val, rel_ops: Val, shadow: Val, has_rel: Val) -> Val {
    if stk.is_none() {
        if al_truthy(has_rel) {
            1
        } else {
            0
        }
    } else {
        let cur = head(stk);
        let rem = tail(stk);
        if (!pairp(cur)) {
            xao_classify_expr_loop(rem, rel_ops, shadow, has_rel)
        } else {
            let hd = head(cur);
            if (!symbolp(hd)) {
                2
            } else if al_eq(hd, sym("quote")) {
                xao_classify_expr_loop(rem, rel_ops, shadow, has_rel)
            } else if (al_truthy(xao_special_opaque_head_p(hd)) || shadow.contains_key(hd)) {
                2
            } else if al_truthy(xao_proper_list_p(tail(cur))) {
                xao_classify_expr_loop(xao_rev_append(tail(cur), rem), rel_ops, shadow, (if al_truthy(has_rel) { has_rel } else { rel_ops.contains_key(hd) }))
            } else {
                2
            }
        }
    }
}

/// Bottom-up AST optimizer preserving special forms, lexical shadowing, setq invalidation, effect scope, and proof certs.
pub fn xao_optimize_expr_rec(expr: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val) -> Val {
    xao_optimize_expr_rec_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None)
}

/// xao-optimize-expr-rec where root-k (nil or a declared return class) applies the root exception to expr itself only;
/// every nested call goes through xao-optimize-expr-rec, so no subexpression can narrow.
pub fn xao_optimize_expr_rec_k(expr: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, shadow: Val, int_vars: Val, has_setq: Val, epset: Val, root_k: Val) -> Val {
    if ((!pairp(expr)) || (!al_truthy(xao_proper_list_p(expr)))) {
        (expr, None, true, None, None)
    } else {
        let hd = head(expr);
        if (!symbolp(hd)) {
            let iv1 = xao_drop_setq_iv(hd, has_setq, int_vars);
            let (oargs, ok2, chg2, acerts) = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, None, None, true, None);
            ((if al_truthy(chg2) { cons(hd, oargs) } else { expr }), None, ok2, chg2, (if al_truthy(chg2) { vec![sym("opaque"), cons(None, acerts)] } else { None }))
        } else if (al_eq(hd, sym("quote")) ||
            al_eq(hd, sym("quasiquote")) ||
            al_eq(hd, sym("unquote")) ||
            al_eq(hd, sym("unquote-splicing"))) {
            (expr, None, true, None, None)
        } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && (xao_proper_list_len(expr) >= 3)) {
            if (!al_truthy(xao_proper_list_p(head(tail(expr))))) {
                (expr, None, true, None, None)
            } else {
                let muts = if al_truthy(has_setq) {
                    xao_collect_setq_vars_list(tail(tail(expr)), xao_binds_rhs_setq_syms(head(tail(expr)), None))
                } else {
                    None
                };
                let iv0 = (if muts.is_none() { int_vars } else { xao_intvars_del_syms(muts, int_vars) });
                let (obinds, ok1, chg1, bcerts) = xao_opt_bindings(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, None, None, true, None);
                let (bsh, biv0) = xao_let_update_envs(obinds, shadow, iv0, shadow, iv0);
                let biv = (if muts.is_none() { biv0 } else { xao_intvars_del_syms(muts, biv0) });
                let (obody, ok2, chg2, body_certs) = xao_opt_expr_list(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, true, None);
                let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
                let pc = (if (!al_truthy(anyc)) { None } else { (if (al_eq(hd, sym("let")) &&
                    al_truthy(xao_list_len_eq_fast(obody, 1)) &&
                    al_truthy(xao_valid_let_binds_p(head(tail(expr))))) { vec![sym("let"), bcerts, head(body_certs)] } else { vec![sym("opaque"), xao_append_fast(xao_bcerts_pcerts(bcerts, None), body_certs)] }) });
                ((if al_truthy(anyc) { cons(hd, cons(obinds, obody)) } else { expr }), None, (if al_truthy(ok1) { ok2 } else { None }), anyc, pc)
            }
        } else if al_eq(hd, sym("par-let")) {
            (expr, None, true, None, None)
        } else if (al_eq(hd, sym("future")) && al_truthy(xao_list_len_eq_fast(expr, 2))) {
            let (obody, _fsteps, ok, chg, fpc) = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            ((if al_truthy(chg) { vec![sym("future"), obody] } else { expr }), None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), vec![fpc]] } else { None }))
        } else if al_eq(hd, sym("future")) {
            (expr, None, true, None, None)
        } else if al_eq(hd, sym("->>")) {
            (expr, None, true, None, None)
        } else if (al_eq(hd, sym("let*")) && (xao_proper_list_len(expr) >= 3)) {
            if (!al_truthy(xao_proper_list_p(head(tail(expr))))) {
                (expr, None, true, None, None)
            } else {
                let muts = if al_truthy(has_setq) {
                    xao_collect_setq_vars_list(tail(tail(expr)), xao_binds_rhs_setq_syms(head(tail(expr)), None))
                } else {
                    None
                };
                let iv0 = (if muts.is_none() { int_vars } else { xao_intvars_del_syms(muts, int_vars) });
                let (obinds, bsh, biv, binfo) = xao_opt_letstar_bindings(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, muts, None, None, true, None);
                let ok1 = al_at(binfo, 0);
                let chg1 = al_at(binfo, 1);
                let bcerts = al_at(binfo, 2);
                let (obody, ok2, chg2, body_certs) = xao_opt_expr_list(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, true, None);
                let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
                let pc = (if (!al_truthy(anyc)) { None } else { (if (al_truthy(xao_list_len_eq_fast(obody, 1)) &&
                    al_truthy(xao_valid_let_binds_p(head(tail(expr))))) { vec![sym("let*"), bcerts, head(body_certs)] } else { vec![sym("opaque"), xao_append_fast(xao_bcerts_pcerts(bcerts, None), body_certs)] }) });
                ((if al_truthy(anyc) { cons(sym("let*"), cons(obinds, obody)) } else { expr }), None, (if al_truthy(ok1) { ok2 } else { None }), anyc, pc)
            }
        } else if al_eq(hd, sym("lambda")) {
            let (lok, params, rpre, body) = xao_split_lambda_parts_with(expr, epset);
            if lok.is_none() {
                (expr, None, true, None, None)
            } else {
                let psh = xao_shadow_add_params(params, shadow);
                let piv0 = xao_intvars_del_params(params, int_vars);
                let piv = xao_drop_setq_iv_list(body, has_setq, piv0);
                let (obody0, ok, chg0, certs0) = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, epset, None, None, true, None);
                let hijack = if al_truthy(chg0) {
                    (
                        rpre.is_none() &&
                        (
                            pairp(obody0) &&
                            (
                                symbolp(head(obody0)) &&
                                (
                                    (string_downcase(head(obody0).to_string()) == "->") &&
                                    (!(symbolp(head(body)) && (string_downcase(head(body).to_string()) == "->")))
                                )
                            )
                        )
                    )
                } else {
                    None
                };
                let obody = (if al_truthy(hijack) { cons(head(body), tail(obody0)) } else { obody0 });
                let chg = (if al_truthy(chg0) { ((!al_truthy(hijack)) || (!(obody == body))) } else { None });
                let certs = if al_truthy(hijack) {
                    (if al_truthy(chg) { cons(None, tail(certs0)) } else { None })
                } else {
                    certs0
                };
                (if al_truthy(chg) {
                    cons(sym("lambda"), cons(params, xao_append_fast(rpre, obody)))
                } else {
                    expr
                }, None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), certs] } else { None }))
            }
        } else if (al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) {
            if (!((xao_proper_list_len(expr) >= 4) &&
                al_truthy(xao_proper_list_p(head(tail(expr)))) &&
                al_truthy(xao_valid_typed_binders_with_p(head(tail(expr)), epset)))) {
                (expr, None, true, None, None)
            } else {
                let (orhs, rsteps, ok1, chg1, rpc) = xao_optimize_expr_rec(nth(2, expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
                let bsh = xao_shadow_add_params(head(tail(expr)), shadow);
                let iv0 = xao_drop_setq_iv(nth(2, expr), has_setq, int_vars);
                let biv = xao_intvars_del_params(head(tail(expr)), iv0);
                let (obody, ok2, chg2, bcerts) = xao_opt_expr_list(tail(tail(tail(expr))), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, true, None);
                let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
                ((if al_truthy(anyc) { cons(hd, cons(head(tail(expr)), cons(orhs, obody))) } else { expr }), None, (if al_truthy(ok1) { ok2 } else { None }), anyc, (if al_truthy(anyc) { vec![sym("opaque"), cons(rpc, bcerts)] } else { None }))
            }
        } else if al_eq(hd, sym("cond")) {
            let (ocl, ok, chg, cpc) = xao_opt_cond_clauses(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
            ((if al_truthy(chg) { cons(sym("cond"), ocl) } else { expr }), None, ok, chg, (if al_truthy(chg) { cpc } else { None }))
        } else if (al_eq(hd, sym("case")) && (xao_proper_list_len(expr) >= 2)) {
            let (oscrut, ssteps, ok1, chg1, spc) = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            let civ = xao_drop_setq_iv(head(tail(expr)), has_setq, int_vars);
            let (ocl, ok2, chg2, cpc) = xao_opt_case_clauses(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, civ, has_setq, epset, None, None, true, None);
            let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
            ((if al_truthy(anyc) { cons(sym("case"), cons(oscrut, ocl)) } else { expr }), None, (if al_truthy(ok1) { ok2 } else { None }), anyc, (if al_truthy(anyc) { vec![sym("opaque"), vec![spc, cpc]] } else { None }))
        } else if (al_eq(hd, sym("match")) && (xao_proper_list_len(expr) >= 2)) {
            let (oscrut, ssteps, ok1, chg1, spc) = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            let iv0 = xao_drop_setq_iv(head(tail(expr)), has_setq, int_vars);
            let (ocl, ok2, chg2, cpc) = xao_opt_match_clauses(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, None, None, true, None);
            let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
            ((if al_truthy(anyc) { cons(sym("match"), cons(oscrut, ocl)) } else { expr }), None, (if al_truthy(ok1) { ok2 } else { None }), anyc, (if al_truthy(anyc) { vec![sym("opaque"), vec![spc, cpc]] } else { None }))
        } else if (al_eq(hd, sym("recv-match")) && (xao_proper_list_len(expr) >= 1)) {
            let (ocl, ok, chg, cpc) = xao_opt_recv_clauses(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
            ((if al_truthy(chg) { cons(sym("recv-match"), ocl) } else { expr }), None, ok, chg, (if al_truthy(chg) { cpc } else { None }))
        } else if (al_eq(hd, sym("module")) || al_eq(hd, sym("import"))) {
            (expr, None, true, None, None)
        } else if al_eq(hd, sym("while")) {
            let iv_w = xao_drop_setq_iv_list(tail(expr), has_setq, int_vars);
            let (oargs, ok, chg, certs) = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, iv_w, has_setq, epset, None, None, true, None);
            ((if al_truthy(chg) { cons(sym("while"), oargs) } else { expr }), None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), certs] } else { None }))
        } else if (al_eq(hd, sym("progn")) ||
            al_eq(hd, sym("with-arena")) ||
            al_eq(hd, sym("catch-return")) ||
            al_eq(hd, sym("return-val"))) {
            let (oargs, ok, chg, certs) = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
            ((if al_truthy(chg) { cons(hd, oargs) } else { expr }), None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), certs] } else { None }))
        } else if (al_eq(hd, sym("setq")) && al_truthy(xao_list_len_eq_fast(expr, 3))) {
            let (ov, vsteps, ok, chg, vpc) = xao_optimize_expr_rec(nth(2, expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset);
            ((if al_truthy(chg) { vec![sym("setq"), head(tail(expr)), ov] } else { expr }), None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), vec![vpc]] } else { None }))
        } else if al_eq(hd, sym("defvar")) {
            (expr, None, true, None, None)
        } else if shadow.contains_key(hd) {
            let (oargs0, ok, chg0, certs0) = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
            let oargs = xao_keep_vec_tag(hd, tail(expr), oargs0);
            let chg = (if al_truthy(chg0) { (!(oargs == tail(expr))) } else { None });
            let certs = (if al_eq(oargs, oargs0) { certs0 } else { cons(None, tail(certs0)) });
            ((if al_truthy(chg) { cons(hd, oargs) } else { expr }), None, ok, chg, (if al_truthy(chg) { vec![sym("opaque"), certs] } else { None }))
        } else {
            let law_idx = xao_ensure_law_index(laws);
            let lit_rules = al_at(law_idx, 2);
            let rel_ops = al_at(law_idx, 3);
            let cls = xao_classify_expr_loop(tail(expr), rel_ops, shadow, rel_ops.contains_key(hd));
            if ((cls == 0) && lit_rules.is_none()) {
                (expr, None, true, None, None)
            } else if (cls == 2) {
                let (oargs0, ok1, chg10, arg_certs0) = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, true, None);
                let oargs = xao_keep_vec_tag(hd, tail(expr), oargs0);
                let chg1 = (if al_truthy(chg10) { (!(oargs == tail(expr))) } else { None });
                let arg_certs = (if al_eq(oargs, oargs0) { arg_certs0 } else { cons(None, tail(arg_certs0)) });
                let rebuilt = (if al_truthy(chg1) { cons(hd, oargs) } else { expr });
                let iv_outer = xao_drop_setq_iv_list(oargs, has_setq, int_vars);
                let (opt2, steps2, ok2, chg2) = xao_egraph_optimize_single_k(rebuilt, law_idx, max_iters, node_cap, impure_fns, shadow, iv_outer, root_k);
                let anyc = (if al_truthy(chg1) { chg1 } else { chg2 });
                (opt2, steps2, (if al_truthy(ok1) { ok2 } else { None }), anyc, if al_truthy(anyc) {
                    vec![sym("app"), hd, tail(expr), oargs, arg_certs, steps2]
                } else {
                    None
                })
            } else {
                let (opt1, steps1, ok1, chg1) = xao_egraph_optimize_single_k(expr, law_idx, max_iters, node_cap, impure_fns, shadow, int_vars, root_k);
                (opt1, steps1, ok1, chg1, (if al_truthy(chg1) { vec![sym("steps"), steps1] } else { None }))
            }
        }
    }
}

/// Public single-expression entry returning (values opt-expr steps verified-p)
pub fn xao_optimize_expr(expr: Val, laws: Val, max_iters: Val, node_cap: Val) -> Val {
    let law_idx = xao_ensure_law_index(laws);
    let has_setq = (!(xao_collect_setq_vars(expr, None)).is_none());
    let (opt, steps, ok, chg, _pc) = xao_optimize_expr_rec(expr, law_idx, max_iters, node_cap, None, HashMap::new(), HashMap::new(), has_setq, None);
    (opt, steps, ok)
}

/// Insert both a symbol and its lowercased form into a linear top-level shadow map.
pub fn xao_put_sym_both(acc: XaoUniqShadowSet, s: Val) -> XaoUniqShadowSet {
    if (!symbolp(s)) {
        acc
    } else {
        let st = s.to_string();
        let low = string_downcase(st);
        map_put(map_put(acc, s, true), string_to_symbol(low), true)
    }
}

/// Insert a struct/ADT type name as a type-only shadow entry: it shadows the builtin op but names no runtime value,
/// so an existing value binding `t` (a def, defvar or variant of the same name) is never downgraded to `'type`.
pub fn xao_put_sym_type(acc: XaoUniqShadowSet, s: Val) -> XaoUniqShadowSet {
    if (!symbolp(s)) {
        acc
    } else {
        let low = string_to_symbol(string_downcase(s.to_string()));
        let sv = al_map_get_or(acc, s, None);
        let m1: XaoUniqShadowSet = (if al_eq(sv, true) { acc } else { map_put(acc, s, sym("type")) });
        let lv = al_map_get_or(m1, low, None);
        if al_eq(lv, true) {
            m1
        } else {
            map_put(m1, low, sym("type"))
        }
    }
}

/// Add auto-generated struct accessor (S-field) and updater (S-with-field) names to the top-level shadow map.
pub fn xao_shadow_struct_fields(sn: String, fields: Vec<Val>, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if fields.is_none() {
        acc
    } else {
        let fld = head(fields);
        let fsym = (if pairp(fld) { head(fld) } else { fld });
        if (!symbolp(fsym)) {
            xao_shadow_struct_fields(sn, tail(fields), acc)
        } else {
            let fstr = fsym.to_string();
            let m1: XaoUniqShadowSet = xao_put_sym_both(acc, string_to_symbol(concat(sn, "-", fstr)));
            let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat(sn, "-with-", fstr)));
            xao_shadow_struct_fields(sn, tail(fields), m2)
        }
    }
}

/// Add auto-generated ADT variant field accessor (V-field) names to the top-level shadow map.
pub fn xao_shadow_data_var_fields(vn: String, fields: Vec<Val>, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if fields.is_none() {
        acc
    } else {
        let fld = head(fields);
        let fsym = (if pairp(fld) { head(fld) } else { fld });
        if (!symbolp(fsym)) {
            xao_shadow_data_var_fields(vn, tail(fields), acc)
        } else {
            xao_shadow_data_var_fields(vn, tail(fields), xao_put_sym_both(acc, string_to_symbol(concat(vn, "-", fsym.to_string()))))
        }
    }
}

/// Add ADT variant constructors, predicates (V-p), and field accessors to the top-level shadow map.
pub fn xao_shadow_data_variants(vs: Vec<Val>, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if vs.is_none() {
        acc
    } else {
        let v = head(vs);
        if symbolp(v) {
            let vstr = v.to_string();
            let m1: XaoUniqShadowSet = xao_put_sym_both(acc, v);
            let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat(vstr, "-p")));
            xao_shadow_data_variants(tail(vs), m2)
        } else if (pairp(v) && symbolp(head(v))) {
            let vstr = head(v).to_string();
            let m1: XaoUniqShadowSet = xao_put_sym_both(acc, head(v));
            let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat(vstr, "-p")));
            let m3: XaoUniqShadowSet = if al_truthy(xao_proper_list_p(tail(v))) {
                xao_shadow_data_var_fields(vstr, tail(v), m2)
            } else {
                m2
            };
            xao_shadow_data_variants(tail(vs), m3)
        } else {
            xao_shadow_data_variants(tail(vs), acc)
        }
    }
}

/// Recognize built-in field type annotations to disambiguate single-field vs parenthesized struct definitions.
pub fn xao_known_field_type_p(x: Val) -> bool {
    al_or(
        xao_int_type_p(x),
        || al_or(
            xao_list_type_p(x),
            || al_or(
                xao_sym_bang_p(x),
                || al_or(
                    if symbolp(x) {
                        {
                            let s = string_downcase(x.to_string());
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
                                                                (s == "any") ||
                                                                (
                                                                    (s == "val") ||
                                                                    (
                                                                        (s == "map") ||
                                                                        (
                                                                            (s == "vec") ||
                                                                            (
                                                                                (s == "vector") ||
                                                                                (
                                                                                    (s == "pvec") ||
                                                                                    (
                                                                                        (s == "i64-vec") ||
                                                                                        (
                                                                                            (s == "f64-vec") ||
                                                                                            (
                                                                                                (s == "f32-vec") ||
                                                                                                (
                                                                                                    (s == "i32-vec") ||
                                                                                                    (
                                                                                                        (s == "u8-vec") ||
                                                                                                        (
                                                                                                            (s == "pid") ||
                                                                                                            ((s == "slice") || ((s == "pair") || ((s == "future") || ((s == "fn") || (s == "function")))))
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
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
                    },
                    || if pairp(x) {
                        if al_truthy(xao_proper_list_p(x)) {
                            (symbolp(head(x)) && (!head(x).is_none()))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                )
            )
        )
    )
}

/// Collect generic struct type parameter names into a lowercase set for field-list disambiguation.
pub fn xao_tparams_set(tps: Vec<Val>, acc: XaoUniqStrSet) -> XaoUniqStrSet {
    if tps.is_none() {
        acc
    } else if symbolp(head(tps)) {
        xao_tparams_set(tail(tps), map_put(acc, string_downcase(head(tps).to_string()), true))
    } else {
        xao_tparams_set(tail(tps), acc)
    }
}

/// Collect function effect parameter names (!e) into a lowercase string set for cap and fn-effect validation.
pub fn xao_eparams_set(eps: Vec<Val>, acc: XaoUniqStrSet) -> XaoUniqStrSet {
    xao_tparams_set(eps, acc)
}

/// Extract the field specification list from either flat or parenthesized struct/defstruct syntax.
pub fn xao_extract_struct_fields_with(r2: Val, tpset: XaoStrSet) -> Val {
    if r2.is_none() {
        None
    } else if (tail(r2).is_none() && pairp(head(r2))) {
        let f0 = head(r2);
        if pairp(head(f0)) {
            f0
        } else if (al_truthy(xao_list_len_eq(f0, 2)) &&
            (al_truthy(xao_known_field_type_p(head(tail(f0)))) ||
                (symbolp(head(tail(f0))) && tpset.contains_key(string_downcase(head(tail(f0)).to_string()))))) {
            r2
        } else {
            f0
        }
    } else {
        r2
    }
}

/// Extract struct field specifications with an empty generic type-parameter set.
pub fn xao_extract_struct_fields(r2: Val) -> Val {
    xao_extract_struct_fields_with(r2, HashMap::new())
}

/// Collect all top-level definitions (defuns, defvars, structs, ADTs, and module-qualified names) that shadow builtins.
pub fn xao_collect_top_shadow(forms: Vec<Val>, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (!(pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
            xao_collect_top_shadow(tail(forms), acc)
        } else {
            let hd = head(f);
            if (al_truthy(xao_defun_head_p(hd)) && al_truthy(xao_fn_hdr_valid_p(head(tail(f))))) {
                xao_collect_top_shadow(tail(forms), xao_put_sym_both(acc, xao_fn_hdr_name(head(tail(f)))))
            } else if (al_eq(hd, sym("defvar")) && symbolp(head(tail(f)))) {
                xao_collect_top_shadow(tail(forms), xao_put_sym_both(acc, head(tail(f))))
            } else if (al_eq(hd, sym("defstruct")) || al_eq(hd, sym("struct"))) {
                let sn_sym = xao_type_hdr_name(head(tail(f)));
                if sn_sym.is_none() {
                    xao_collect_top_shadow(tail(forms), acc)
                } else {
                    let sn = sn_sym.to_string();
                    let tpset = xao_tparams_set(xao_type_hdr_tparams(head(tail(f))), HashMap::new());
                    let fields = xao_extract_struct_fields_with(tail(tail(f)), tpset);
                    let m1: XaoUniqShadowSet = xao_put_sym_type(acc, sn_sym);
                    let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat("make-", sn)));
                    let m3: XaoUniqShadowSet = xao_put_sym_both(m2, string_to_symbol(concat(sn, "-p")));
                    let m4: XaoUniqShadowSet = xao_shadow_struct_fields(sn, fields, m3);
                    xao_collect_top_shadow(tail(forms), m4)
                }
            } else if al_eq(hd, sym("data")) {
                let tn_sym = xao_type_hdr_name(head(tail(f)));
                if tn_sym.is_none() {
                    xao_collect_top_shadow(tail(forms), acc)
                } else {
                    let tn = tn_sym.to_string();
                    let m1: XaoUniqShadowSet = xao_put_sym_type(acc, tn_sym);
                    let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat(tn, "-p")));
                    let m3: XaoUniqShadowSet = if al_truthy(xao_proper_list_p(tail(tail(f)))) {
                        xao_shadow_data_variants(tail(tail(f)), m2)
                    } else {
                        m2
                    };
                    xao_collect_top_shadow(tail(forms), m3)
                }
            } else if (al_eq(hd, sym("module")) && symbolp(head(tail(f)))) {
                let mpfx = string_downcase(head(tail(f)).to_string());
                let sub = xao_collect_top_shadow(tail(tail(f)), HashMap::new());
                let acc1: XaoUniqShadowSet = xao_shadow_prefix_all(map_keys(sub), sub, mpfx, acc);
                xao_collect_top_shadow(tail(forms), acc1)
            } else {
                xao_collect_top_shadow(tail(forms), acc)
            }
        }
    }
}

/// Add module-qualified (mod/sym) entries for every symbol exported or defined inside a module.
/// Each entry keeps its source kind, so a module's type names stay type-only rather than becoming value bindings.
pub fn xao_shadow_prefix_all(ks: Vec<Val>, sub: Val, mpfx: String, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if ks.is_none() {
        acc
    } else {
        let s = head(ks);
        let q = string_to_symbol(concat(mpfx, "/", string_downcase(s.to_string())));
        xao_shadow_prefix_all(tail(ks), sub, mpfx, map_put(acc, q, (if al_eq(al_map_get_or(sub, s, None), sym("type")) { sym("type") } else { true })))
    }
}

/// Copy all entries from one map into another over an explicit key list.
pub fn xao_shadow_merge_loop<K, V>(ks: Vec<K>, src: HashMap<K, V>, dst: HashMap<K, V>) -> HashMap<K, V> {
    if ks.is_none() {
        dst
    } else {
        xao_shadow_merge_loop(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))
    }
}

/// Merge two maps without mutating either input (entries in `b` override `a`).
pub fn xao_shadow_merge<K, V>(a: HashMap<K, V>, b: HashMap<K, V>) -> HashMap<K, V> {
    xao_shadow_merge_loop(map_keys(b), b, a)
}

/// Check whether a rewritten defun can emit a complete Lean 4 soundness theorem
pub fn xao_defun_certifiable_p(params: Val, allow_big: Val, orig_body: Val, opt_body: Val, body_certs: Val, chg: Val, ok: Val, psh: Val, bmap: Val) -> Val {
    if (chg.is_none() ||
        ok.is_none() ||
        (!(al_truthy(xao_list_len_eq(orig_body, 1)))) ||
        (!(al_truthy(xao_list_len_eq(opt_body, 1)))) ||
        (!(al_truthy(xao_list_len_eq(body_certs, 1))))) {
        None
    } else {
        let (pok, _binders, vmap, _pmap) = xao_build_param_cert_envs(params, allow_big, HashMap::new(), None, HashMap::new(), HashMap::new());
        if pok.is_none() {
            None
        } else {
            let e_orig = head(orig_body);
            let e_opt = head(opt_body);
            let pc = head(body_certs);
            if (!(e_orig == e_opt)) {
                xao_cert_pcert_ok_p(e_orig, e_opt, pc, vmap, psh, bmap)
            } else {
                None
            }
        }
    }
}

/// Gather explicitly exported symbol names from (export ...) forms inside a module body.
pub fn xao_collect_mod_body_exps(body: Vec<Val>, exps: XaoShadowSet, has_exp: bool) -> (bool, XaoShadowSet) {
    if body.is_none() {
        cons(has_exp, exps)
    } else {
        let f = head(body);
        if (pairp(f) && al_eq(head(f), sym("export")) && al_truthy(xao_proper_list_p(f))) {
            xao_collect_mod_body_exps(tail(body), xao_append_syms_to_map(tail(f), exps), true)
        } else {
            xao_collect_mod_body_exps(tail(body), exps, has_exp)
        }
    }
}

/// Shared-map variant inserting both a symbol and its lowercased spelling into a shadow/export map.
pub fn xao_put_sym_both_shared(acc: XaoShadowSet, s: Val) -> XaoShadowSet {
    if (!symbolp(s)) {
        acc
    } else {
        let st = s.to_string();
        let low = string_downcase(st);
        map_put(map_put(acc, s, true), string_to_symbol(low), true)
    }
}

/// Insert a list of symbol names (both exact and lowercased) into a shared shadow/export map.
pub fn xao_append_syms_to_map(xs: Vec<Val>, acc: XaoShadowSet) -> XaoShadowSet {
    if xs.is_none() {
        acc
    } else if symbolp(head(xs)) {
        xao_append_syms_to_map(tail(xs), xao_put_sym_both_shared(acc, head(xs)))
    } else {
        xao_append_syms_to_map(tail(xs), acc)
    }
}

/// Re-kind one explicit export/import name against the defining module's own shadow map, so a struct/ADT type name
/// stays type-only ('type) and everything else keeps its value binding (t).
pub fn xao_export_kind(s: Val, own: Val) -> Val {
    if (al_eq(al_map_get_or(own, s, None), sym("type")) ||
        al_eq(al_map_get_or(own, string_to_symbol(string_downcase(s.to_string())), None), sym("type"))) {
        sym("type")
    } else {
        true
    }
}

/// Carry each key of an explicit (export ...) map over at the kind the module body actually defines it with.
pub fn xao_rekind_exports_loop(ks: Vec<Val>, own: Val, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xao_rekind_exports_loop(tail(ks), own, map_put(acc, k, xao_export_kind(k, own)))
    }
}

/// Project an explicit module export map onto the module body's definition kinds: an exported struct/ADT type name
/// names no runtime value, so importers must not treat it as a bound value.
pub fn xao_rekind_exports(exps: Val, own: Val) -> XaoShadowSet {
    xao_rekind_exports_loop(map_keys(exps), own, HashMap::new())
}

/// Insert an (import ... :only (...)) name list into a shadow map, taking each name's kind from the module's export
/// table so a type-only export never becomes a bound value at the import site.
pub fn xao_append_only_syms(xs: Vec<Val>, emap: Val, acc: XaoShadowSet) -> XaoShadowSet {
    if xs.is_none() {
        acc
    } else if symbolp(head(xs)) {
        let s = head(xs);
        let kind = (if emap.is_none() { true } else { xao_export_kind(s, emap) });
        xao_append_only_syms(tail(xs), emap, map_put(map_put(acc, s, kind), string_to_symbol(string_downcase(s.to_string())), kind))
    } else {
        xao_append_only_syms(tail(xs), emap, acc)
    }
}

/// Collect per-module exported symbol sets while applying imports in modules without an explicit export list.
pub fn xao_collect_mod_exports_with_imps(forms: Vec<Val>, acc: XaoModExports) -> XaoModExports {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            (xao_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let mname = string_downcase(head(tail(f)).to_string());
            let er = xao_collect_mod_body_exps(tail(tail(f)), HashMap::new(), None);
            let emap = if al_truthy(head(er)) {
                xao_rekind_exports(tail(er), xao_collect_top_shadow(tail(tail(f)), HashMap::new()))
            } else {
                xao_apply_imports_in_body(tail(tail(f)), acc, xao_collect_top_shadow(tail(tail(f)), HashMap::new()))
            };
            xao_collect_mod_exports_with_imps(tail(forms), map_put(acc, mname, emap))
        } else {
            xao_collect_mod_exports_with_imps(tail(forms), acc)
        }
    }
}

/// Return true if `forms` contains a top-level `(module <mname> ...)` matching `mname` case-insensitively.
pub fn xao_has_top_module_p(forms: Vec<Val>, mname: String) -> bool {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) &&
        al_eq(head(head(forms)), sym("module")) &&
        (xao_proper_list_len(head(forms)) >= 2) &&
        symbolp(head(tail(head(forms)))) &&
        (string_downcase(head(tail(head(forms))).to_string()) == mname)) {
        true
    } else {
        xao_has_top_module_p(tail(forms), mname)
    }
}

/// Merge exported symbol tables from an externally imported module file (wrapped or bare) into `mod-exps`.
pub fn xao_collect_ext_mod_exports(ext_forms: Vec<Val>, mname: String, mod_exps: XaoModExports) -> XaoModExports {
    let me0 = xao_collect_mod_exports(ext_forms, mod_exps);
    let me1 = xao_collect_mod_exports_with_imps(ext_forms, me0);
    if al_truthy(xao_has_top_module_p(ext_forms, mname)) {
        me1
    } else {
        let er = xao_collect_mod_body_exps(ext_forms, HashMap::new(), None);
        let emap = if al_truthy(head(er)) {
            xao_rekind_exports(tail(er), xao_collect_top_shadow(ext_forms, HashMap::new()))
        } else {
            xao_apply_imports_in_body(ext_forms, me1, xao_collect_top_shadow(ext_forms, HashMap::new()))
        };
        map_put(me1, mname, emap)
    }
}

/// Map each in-file module name to its exported symbol table (defaulting to all module definitions if no export form).
pub fn xao_collect_mod_exports(forms: Vec<Val>, acc: XaoModExports) -> XaoModExports {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            (xao_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let mname = string_downcase(head(tail(f)).to_string());
            let er = xao_collect_mod_body_exps(tail(tail(f)), HashMap::new(), None);
            let own = xao_collect_top_shadow(tail(tail(f)), HashMap::new());
            let emap = (if al_truthy(head(er)) { xao_rekind_exports(tail(er), own) } else { own });
            xao_collect_mod_exports(tail(forms), map_put(acc, mname, emap))
        } else {
            xao_collect_mod_exports(tail(forms), acc)
        }
    }
}

/// Check whether a byte is a valid leading character of a module or alias segment (ASCII letter or underscore).
pub fn xao_mod_seg_start_p(c: i64) -> bool {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Check whether a byte is valid inside a module or alias segment (alphanumeric, underscore, or hyphen).
pub fn xao_mod_seg_char_p(c: i64) -> bool {
    al_or(xao_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Tail-recursively validate remaining bytes of a single module alias segment.
pub fn xao_valid_mod_seg_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(xao_mod_seg_char_p(al_at(s, i))) {
        xao_valid_mod_seg_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Validate a single module alias segment (1..64 bytes, leading letter/underscore, rest alphanumeric/_/-).
pub fn xao_valid_mod_seg_p(s: String) -> bool {
    let n = s.len();
    if (n >= 1) {
        if (n <= 64) {
            if al_truthy(xao_mod_seg_start_p(al_at(s, 0))) {
                xao_valid_mod_seg_loop(s, 1, n)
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

/// Tail-recursively validate 1..8 dot-separated module segments with safe identifier characters.
pub fn xao_valid_mod_name_loop(s: String, i: i64, n: i64, seg_len: i64, seg_cnt: i64) -> bool {
    if (i >= n) {
        ((seg_len > 0) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((seg_len == 0) || (seg_cnt >= 8)) {
                None
            } else {
                xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
            }
        } else if (seg_len == 0) {
            if al_truthy(xao_mod_seg_start_p(c)) {
                xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(xao_mod_seg_char_p(c)) {
            xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        } else {
            None
        }
    }
}

/// Enforce Alien module name syntax (1..64 bytes, 1..8 dotted identifier segments), blocking path traversal.
pub fn xao_valid_mod_name_p(s: String) -> bool {
    let n = s.len();
    if (n >= 1) {
        (if (n <= 64) { xao_valid_mod_name_loop(s, 0, n, 0, 1) } else { None })
    } else {
        None
    }
}

/// Tail-recursively split a validated dotted module name on '.' into relative path segments.
pub fn xao_split_mod_segs_loop(s: String, i: i64, n: i64, start: i64, acc: XaoStrList) -> XaoStrList {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xao_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xao_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Map a validated dotted module name like "sub.evil" to its relative file path "sub/evil.aln".
pub fn xao_mod_name_to_relpath(name: String) -> String {
    concat(xao_join(xao_split_mod_segs_loop(name, 0, name.len(), 0, None), "/"), ".aln")
}

/// Return true if every element of an :only symbol list is a symbol without a '/' separator.
pub fn xao_all_syms_no_slash_p(xs: Vec<Val>) -> bool {
    if xs.is_none() {
        true
    } else if (symbolp(head(xs)) && (!al_truthy(xao_str_has_slash(head(xs).to_string())))) {
        xao_all_syms_no_slash_p(tail(xs))
    } else {
        None
    }
}

/// Strictly parse Alien (import mod [:as alias] [:only (...)]) options, returning #(ok-p alias has-only only-list).
pub fn xao_parse_import_opts_strict(opts: Vec<Val>, alias: Val, has_only: bool, only_list: Vec<Val>) -> Vec<Val> {
    if opts.is_none() {
        vec![true, alias, has_only, only_list]
    } else {
        let k = head(opts);
        if (!symbolp(k)) {
            vec![None, None, None, None]
        } else {
            let ks = string_downcase(k.to_string());
            if (ks == ":as") {
                if ((!alias.is_none()) || (!pairp(tail(opts))) || (!symbolp(head(tail(opts))))) {
                    vec![None, None, None, None]
                } else {
                    let al = string_downcase(head(tail(opts)).to_string());
                    if al_truthy(xao_valid_mod_seg_p(al)) {
                        xao_parse_import_opts_strict(tail(tail(opts)), al, has_only, only_list)
                    } else {
                        vec![None, None, None, None]
                    }
                }
            } else if (ks == ":only") {
                if (al_truthy(has_only) ||
                    (!pairp(tail(opts))) ||
                    (!al_truthy(xao_proper_list_p(head(tail(opts))))) ||
                    (!al_truthy(xao_all_syms_no_slash_p(head(tail(opts)))))) {
                    vec![None, None, None, None]
                } else {
                    xao_parse_import_opts_strict(tail(tail(opts)), alias, true, head(tail(opts)))
                }
            } else {
                vec![None, None, None, None]
            }
        }
    }
}

/// Extend the lexical shadow map with any unqualified names brought into scope by an (import ...) form.
pub fn xao_apply_import_shadow(imp_form: Val, mod_exps: XaoModExports, shadow: XaoShadowSet) -> XaoShadowSet {
    if (!(pairp(imp_form) &&
        al_eq(head(imp_form), sym("import")) &&
        pairp(tail(imp_form)) &&
        symbolp(head(tail(imp_form))))) {
        shadow
    } else {
        let mname = string_downcase(head(tail(imp_form)).to_string());
        let opts = if al_truthy(xao_proper_list_p(tail(tail(imp_form)))) {
            xao_parse_import_opts_strict(tail(tail(imp_form)), None, None, None)
        } else {
            vec![None, None, None, None]
        };
        let opts_ok = al_at(opts, 0);
        let alias = al_at(opts, 1);
        let has_only = al_at(opts, 2);
        let only_list = al_at(opts, 3);
        if opts_ok.is_none() {
            shadow
        } else if (!alias.is_none()) {
            shadow
        } else if al_truthy(has_only) {
            xao_append_only_syms(only_list, mod_exps.get(mname), shadow)
        } else {
            let emap = mod_exps.get(mname);
            if emap.is_none() {
                shadow
            } else {
                xao_shadow_merge(shadow, emap)
            }
        }
    }
}

/// Apply all (import ...) forms inside a module body to build its effective shadow map.
pub fn xao_apply_imports_in_body(body: Vec<Val>, mod_exps: XaoModExports, shadow: XaoShadowSet) -> XaoShadowSet {
    if body.is_none() {
        shadow
    } else {
        let f = head(body);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            xao_apply_imports_in_body(tail(body), mod_exps, xao_apply_import_shadow(f, mod_exps, shadow))
        } else {
            xao_apply_imports_in_body(tail(body), mod_exps, shadow)
        }
    }
}

/// True when some used step names a law that is not a built-in (user-supplied, unchecked).
/// Verified counts carry custom-law defuns as 1000000 each; decoded in xao-optimize-program-cert-ex.
pub fn xao_any_custom_name_p(names: XaoStrList, bmap: XaoSymSet) -> bool {
    if names.is_none() {
        None
    } else if (!bmap.contains_key(string_to_symbol(head(names)))) {
        true
    } else {
        xao_any_custom_name_p(tail(names), bmap)
    }
}

/// Return true if any proof certificate in a function's body used a non-built-in custom law.
pub fn xao_certs_use_custom_p(certs: Vec<Val>, bmap: XaoSymSet) -> bool {
    let (lnames, _snames) = xao_pcert_list_collect_rules(certs, None, None);
    xao_any_custom_name_p(lnames, bmap)
}

/// Filter a shadow map to ONLY symbols that Lean cert validation/proof emission can ever consult
/// (the 34 ops in xao-cert-op-info plus list/let/let*/t/__xa_nil_sym and any builtin/law ops).
/// Avoids copying O(N_defuns) top-shadow entries inside every cert record across pmap-vec workers!
pub fn xao_cert_shadow_keys() -> Vec<Val> {
    vec![
        sym("+"),
        sym("-"),
        sym("*"),
        sym("fx+"),
        sym("fx-"),
        sym("fx*"),
        sym("fxand"),
        sym("fxor"),
        sym("fxxor"),
        sym("fxshl"),
        sym("fxshr"),
        sym("fx<"),
        sym("fx>"),
        sym("fx<="),
        sym("fx>="),
        sym("fx="),
        sym("<"),
        sym(">"),
        sym("<="),
        sym(">="),
        sym("="),
        sym("equal"),
        sym("not"),
        sym("null"),
        sym("pairp"),
        sym("numberp"),
        sym("car"),
        sym("cdr"),
        sym("reverse"),
        sym("cons"),
        sym("append"),
        sym("and"),
        sym("or"),
        sym("if"),
        sym("list"),
        sym("let"),
        sym("let*"),
        true,
        sym("__xa_nil_sym"),
        sym("/"),
        sym("mod"),
        sym("eq"),
        sym("stringp"),
        sym("symbolp"),
        sym("vecp"),
        sym("mapp"),
        sym("f64p"),
        sym("f32-vecp"),
        sym("f64-vecp"),
        sym("i32-vecp"),
        sym("u8-vecp"),
        sym("len"),
        sym("length"),
        sym("string-length"),
        sym("vec-len"),
        sym("map-len"),
        sym("char-code"),
        sym("vec"),
        sym("quote"),
        sym("lambda"),
        sym("progn")
    ]
}

/// Retain only keys from `ks` that appear in shadow map `sh` when building a minimal certificate shadow map,
/// carrying each key's kind (`t` value binding vs `'type`) across unchanged.
pub fn xao_narrow_cert_shadow_loop(ks: Vec<Val>, sh: XaoShadowSet, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if sh.contains_key(k) {
            xao_narrow_cert_shadow_loop(tail(ks), sh, map_put(acc, k, al_map_get_or(sh, k, true)))
        } else {
            xao_narrow_cert_shadow_loop(tail(ks), sh, acc)
        }
    }
}

/// Project a scope's shadow map onto the fixed set of certificate-relevant operator names so Lean proof certificates stay compact.
pub fn xao_narrow_cert_shadow(sh: Val) -> XaoShadowSet {
    if (sh.is_none() || (sh.len() == 0)) {
        HashMap::new()
    } else {
        xao_narrow_cert_shadow_loop(xao_cert_shadow_keys(), sh, HashMap::new())
    }
}

/// Pure per-defun optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
pub fn xao_opt_one_defun_form(f: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, top_shadow: Val, require_lean_cert: Val, bmap: Val) -> Val {
    let kw = nth(0, f);
    let fhdr = nth(1, f);
    let fname = xao_fn_hdr_name(fhdr);
    let tpset = xao_tparams_set(xao_fn_hdr_tparams(fhdr), HashMap::new());
    let epset = xao_eparams_set(xao_fn_hdr_eparams(fhdr), HashMap::new());
    let params = nth(2, f);
    let rest = tail(tail(tail(f)));
    let (prefix, body) = xao_split_def_parts_with(rest, epset);
    let allow_big = xao_user_struct_ret_p_with_eff(xao_prefix_ret_type(prefix), tpset, epset);
    let (psh, piv0) = xao_split_param_info(params, top_shadow, HashMap::new(), allow_big);
    let setq_vars = xao_collect_setq_vars_list(body, None);
    let has_setq = (!setq_vars.is_none());
    let piv = (if al_truthy(has_setq) { xao_intvars_del_syms(setq_vars, piv0) } else { piv0 });
    let (obody0, ok, chg0, body_certs0) = {
    let root_k = xao_def_root_class(fhdr, prefix, body);
    if root_k.is_none() {
        xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, epset, None, None, true, None)
    } else {
        xao_opt_root_body(head(body), laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, epset, root_k)
    }
};
    let obody = (if al_truthy(chg0) { xao_def_body_keep_header(prefix, body, obody0) } else { obody0 });
    let chg = (if al_truthy(chg0) { (al_eq(obody, obody0) || (!(obody == body))) } else { None });
    let body_certs = (if al_eq(obody, obody0) { body_certs0 } else { (if al_eq(obody, body) { None } else { cons(None, tail(body_certs0)) }) });
    let cert_psh = if (al_truthy(require_lean_cert) && al_truthy(chg)) {
        xao_narrow_cert_shadow(psh)
    } else {
        None
    };
    let revert_p = if al_truthy(require_lean_cert) {
        if al_truthy(chg) {
            (!(al_truthy(xao_defun_certifiable_p(params, allow_big, body, obody, body_certs, chg, ok, cert_psh, bmap))))
        } else {
            None
        }
    } else {
        None
    };
    let use_obody = (if al_truthy(revert_p) { body } else { obody });
    let use_certs = (if al_truthy(revert_p) { None } else { body_certs });
    let use_chg = (if al_truthy(revert_p) { None } else { chg });
    let use_ok = (if al_truthy(revert_p) { true } else { ok });
    let nf = if (al_truthy(revert_p) || chg.is_none()) {
        f
    } else {
        cons(kw, cons(fhdr, cons(params, xao_append_fast(prefix, use_obody))))
    };
    let nrcnt = (if al_truthy(use_chg) { 1 } else { 0 });
    let custom_p = if al_truthy(use_chg) {
        (if al_truthy(use_ok) { xao_certs_use_custom_p(body_certs, bmap) } else { None })
    } else {
        None
    };
    let nvcnt = (if (!(al_truthy(use_chg) && al_truthy(use_ok))) { 0 } else { (if al_truthy(custom_p) { 1000000 } else { 1 }) });
    let crecs = if (al_truthy(require_lean_cert) && al_truthy(use_chg) && al_truthy(use_ok)) {
        vec![vec![fname, params, allow_big, body, use_obody, use_certs, use_chg, use_ok, cert_psh, piv]]
    } else {
        None
    };
    (nf, 1, nrcnt, nvcnt, crecs)
}

/// Pure per-form optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
pub fn xao_opt_one_top_form(f: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, top_shadow: Val, mod_exps: Val, require_lean_cert: Val, bmap: Val, allow_par: Val) -> Val {
    if al_truthy(xao_opt_module_form_p(f)) {
        let mod_shadow0 = xao_shadow_merge(top_shadow, xao_collect_top_shadow(tail(tail(f)), HashMap::new()));
        let mod_shadow = xao_apply_imports_in_body(tail(tail(f)), mod_exps, mod_shadow0);
        let (mobody, mcnts, mcrecs) = xao_opt_program_loop_ex(tail(tail(f)), laws, max_iters, node_cap, impure_fns, mod_shadow, mod_exps, require_lean_cert, bmap, allow_par);
        (cons(sym("module"), cons(head(tail(f)), mobody)), al_at(mcnts, 0), al_at(mcnts, 1), al_at(mcnts, 2), mcrecs)
    } else if (pairp(f) &&
        al_truthy(xao_defun_head_p(head(f))) &&
        (xao_proper_list_len(f) >= 4) &&
        al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) &&
        al_truthy(xao_proper_list_p(nth(2, f)))) {
        xao_opt_one_defun_form(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap)
    } else {
        (f, 0, 0, 0, None)
    }
}

/// Packed single-form task wrapper returning (vec opt-form dcnt rcnt vcnt crecs-list)
pub fn xao_opt_one_form_task(f: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, top_shadow: Val, require_lean_cert: Val, bmap: Val) -> Val {
    let (nf, dd, dr, dv, fcrecs) = xao_opt_one_top_form(f, laws, max_iters, node_cap, impure_fns, top_shadow, HashMap::new(), require_lean_cert, bmap, None);
    vec![nf, dd, dr, dv, fcrecs]
}

/// Sequential program loop returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
pub fn xao_opt_program_seq_loop_m(forms: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, top_shadow: Val, mod_exps: Val, require_lean_cert: Val, bmap: Val, allow_par: Val, acc: Val, crecs: Val, dcnt: Val, rcnt: Val, vcnt: Val) -> Val {
    if forms.is_none() {
        (reverse(acc), vec![dcnt, rcnt, vcnt], reverse(crecs))
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            let nshadow = xao_apply_import_shadow(f, mod_exps, top_shadow);
            xao_opt_program_seq_loop_m(tail(forms), laws, max_iters, node_cap, impure_fns, nshadow, mod_exps, require_lean_cert, bmap, allow_par, cons(f, acc), crecs, dcnt, rcnt, vcnt)
        } else {
            let (nf, dd, dr, dv, fcrecs) = xao_opt_one_top_form(f, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par);
            xao_opt_program_seq_loop_m(tail(forms), laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, cons(nf, acc), (if fcrecs.is_none() { crecs } else { xao_rev_append(fcrecs, crecs) }), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)))
        }
    }
}

/// Sequential whole-program optimization driver collecting in-file module exports first.
pub fn xao_opt_program_seq_loop(forms: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, top_shadow: Val, require_lean_cert: Val, bmap: Val, allow_par: Val, acc: Val, crecs: Val, dcnt: Val, rcnt: Val, vcnt: Val) -> Val {
    xao_opt_program_seq_loop_m(forms, xao_ensure_law_index(laws), max_iters, node_cap, impure_fns, top_shadow, xao_collect_mod_exports(forms, HashMap::new()), require_lean_cert, bmap, allow_par, acc, crecs, dcnt, rcnt, vcnt)
}

/// Pre-tag each top-level form with its effective shadow map across sequential (import ...) forms
pub fn xao_pair_forms_with_shadow(forms: Val, shadow: Val, mod_exps: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            let nshadow = xao_apply_import_shadow(f, mod_exps, shadow);
            xao_pair_forms_with_shadow(tail(forms), nshadow, mod_exps, cons(cons(shadow, f), acc))
        } else {
            xao_pair_forms_with_shadow(tail(forms), shadow, mod_exps, cons(cons(shadow, f), acc))
        }
    }
}

/// Optimize a chunk of shadow-tagged top-level forms sequentially and accumulate counts and proof records.
pub fn xao_opt_pforms_seq_loop(pforms: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, mod_exps: Val, require_lean_cert: Val, bmap: Val, acc: Val, crecs: Val, dcnt: Val, rcnt: Val, vcnt: Val) -> Val {
    if pforms.is_none() {
        (reverse(acc), vec![dcnt, rcnt, vcnt], reverse(crecs))
    } else {
        let pf = head(pforms);
        let fshadow = head(pf);
        let f = tail(pf);
        let (nf, dd, dr, dv, fcrecs) = xao_opt_one_top_form(f, laws, max_iters, node_cap, impure_fns, fshadow, mod_exps, require_lean_cert, bmap, None);
        xao_opt_pforms_seq_loop(tail(pforms), laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, cons(nf, acc), (if fcrecs.is_none() { crecs } else { xao_rev_append(fcrecs, crecs) }), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)))
    }
}

/// Worker entrypoint optimizing one AST-weighted chunk of top-level forms for pmap-vec parallel execution.
pub fn xao_opt_program_chunk(pforms: Val, laws: Val, max_iters: Val, node_cap: Val, impure_fns: Val, mod_exps: Val, require_lean_cert: Val, bmap: Val) -> Val {
    let (oforms, cnts, crecs) = xao_opt_pforms_seq_loop(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, None, None, 0, 0, 0);
    vec![oforms, cnts, crecs]
}

/// AST-weighted 4-chunk deterministic splitter for balanced 4-core pmap-vec dispatch
/// Estimate optimization work weight for a top-level form using its AST size (defuns and modules weighted, others 1).
pub fn xao_form_opt_weight(f: Val) -> i64 {
    if (pairp(f) && (al_truthy(xao_defun_head_p(head(f))) || al_eq(head(f), sym("module")))) {
        al_wrap((xao_ast_size(f) + 1))
    } else {
        1
    }
}

/// Annotate each item with its integer optimization weight using a checked weight function and sum the total weight.
pub fn xao_weigh_items_loop<A>(items: Vec<A>, weight_fn: impl Fn(A) -> i64, tot: i64, acc: Vec<(i64, A)>) -> (i64, Vec<(i64, A)>) {
    if items.is_none() {
        (tot, reverse(acc))
    } else {
        let it = head(items);
        let w = weight_fn(it);
        xao_weigh_items_loop(tail(items), weight_fn, al_wrap((tot + w)), cons(cons(w, it), acc))
    }
}

/// Strip weight prefixes from a list of weighted items.
pub fn xao_unwrap_wforms_loop<A, B>(wforms: Vec<(A, B)>, acc: Vec<B>) -> Vec<B> {
    if wforms.is_none() {
        reverse(acc)
    } else {
        xao_unwrap_wforms_loop(tail(wforms), cons(tail(head(wforms)), acc))
    }
}

/// Greedily slice a prefix of weighted items closest to a target weight budget.
pub fn xao_take_weight_chunk<A>(wforms: Vec<(i64, A)>, target: i64, cur_w: i64, acc: Vec<A>) -> (Vec<A>, Vec<(i64, A)>, i64) {
    if wforms.is_none() {
        (reverse(acc), None, cur_w)
    } else {
        let item = head(wforms);
        let w = head(item);
        let f = tail(item);
        let nw = al_wrap((cur_w + w));
        if ((!acc.is_none()) && (nw > target) && (al_wrap((nw - target)) > al_wrap((target - cur_w)))) {
            (reverse(acc), wforms, cur_w)
        } else {
            xao_take_weight_chunk(tail(wforms), target, nw, cons(f, acc))
        }
    }
}

/// Partition items into 4 weight-balanced deterministic chunks using a checked weight function.
pub fn xao_split_4_chunks_by<A>(items: Vec<A>, weight_fn: impl Fn(A) -> i64) -> Vec<Vec<A>> {
    let (tot, wforms0) = xao_weigh_items_loop(items, weight_fn, 0, None);
    let t0 = al_div(tot, 4);
    let (ch0, rem1, w0) = xao_take_weight_chunk(wforms0, t0, 0, None);
    let remw1 = al_wrap((tot - w0));
    let t1 = al_div(remw1, 3);
    let (ch1, rem2, w1) = xao_take_weight_chunk(rem1, t1, 0, None);
    let remw2 = al_wrap((remw1 - w1));
    let t2 = al_div(remw2, 2);
    let (ch2, rem3, _w2) = xao_take_weight_chunk(rem2, t2, 0, None);
    let ch3 = xao_unwrap_wforms_loop(rem3, None);
    vec![ch0, ch1, ch2, ch3]
}

/// Partition shadow-tagged top-level forms into 4 AST-balanced deterministic chunks for 4-core pmap-vec optimization.
pub fn xao_split_4_chunks(pforms: Vec<(XaoShadowSet, Val)>) -> Vec<Vec<(XaoShadowSet, Val)>> {
    xao_split_4_chunks_by(pforms, (|pf| {
        xao_form_opt_weight(tail(pf))
    }))
}

/// Run a checked worker function across a vector of work chunks in parallel via pmap-vec.
pub fn xao_pmap_chunks<A, B>(worker: impl Fn(A) -> B, chunks: Vec<A>) -> Vec<B> {
    pmap_vec(worker, chunks)
}

/// Reassemble optimized forms, rewrite/verification counts, and Lean cert records from 4 parallel chunks in exact order.
pub fn xao_merge_chunk_results(res: Vec<Vec<Val>>) -> (Vec<Val>, Vec<Val>, Vec<Vec<Val>>) {
    let r0 = al_at(res, 0);
    let r1 = al_at(res, 1);
    let r2 = al_at(res, 2);
    let r3 = al_at(res, 3);
    let c0 = al_at(r0, 1);
    let c1 = al_at(r1, 1);
    let c2 = al_at(r2, 1);
    let c3 = al_at(r3, 1);
    let dcnt = al_wrap((al_wrap((al_at(c0, 0) + al_at(c1, 0))) + al_wrap((al_at(c2, 0) + al_at(c3, 0)))));
    let rcnt = al_wrap((al_wrap((al_at(c0, 1) + al_at(c1, 1))) + al_wrap((al_at(c2, 1) + al_at(c3, 1)))));
    let vcnt = al_wrap((al_wrap((al_at(c0, 2) + al_at(c1, 2))) + al_wrap((al_at(c2, 2) + al_at(c3, 2)))));
    let oforms = xao_append_fast(al_at(r0, 0), xao_append_fast(al_at(r1, 0), xao_append_fast(al_at(r2, 0), al_at(r3, 0))));
    let crecs = xao_append_fast(al_at(r0, 2), xao_append_fast(al_at(r1, 2), xao_append_fast(al_at(r2, 2), al_at(r3, 2))));
    (oforms, vec![dcnt, rcnt, vcnt], crecs)
}

/// Detect whether a program contains any top-level `import` form so parallel chunking knows whether per-form import shadowing must be precomputed.
pub fn xao_has_top_import_p(forms: Vec<Val>) -> bool {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && al_eq(head(head(forms)), sym("import"))) {
        true
    } else {
        xao_has_top_import_p(tail(forms))
    }
}

/// Optimize one chunk of top-level forms sharing a uniform `top-shadow` map (used when no top-level `import` alters shadowing mid-file).
pub fn xao_opt_forms_chunk_uniform(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, impure_fns: Val, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet) -> Vec<Val> {
    let (oforms, cnts, crecs) = xao_opt_program_seq_loop_m(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, None, None, None, 0, 0, 0);
    vec![oforms, cnts, crecs]
}

/// Partition plain top-level forms into 4 weight-balanced chunks for parallel optimization via `pmap-vec`.
pub fn xao_split_4_chunks_plain(forms: Vec<Val>) -> Vec<Vec<Val>> {
    xao_split_4_chunks_by(forms, xao_form_opt_weight)
}

/// Whole-program optimizer returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
pub fn xao_opt_program_loop_ex(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, impure_fns: Val, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet, allow_par: bool) -> Val {
    if (allow_par.is_none() || (xao_proper_list_len(forms) < 8)) {
        xao_opt_program_seq_loop_m(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, None, None, 0, 0, 0)
    } else if al_truthy(xao_has_top_import_p(forms)) {
        let __th_1 = None;
        let __th_2 = xao_pair_forms_with_shadow(forms, top_shadow, mod_exps, __th_1);
        let __th_3 = xao_split_4_chunks(__th_2);
        let __th_4 = xao_pmap_chunks((|ch| {
            xao_opt_program_chunk(ch, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap)
        }), __th_3);
        xao_merge_chunk_results(__th_4)
    } else {
        let __th_1 = forms;
        let __th_2 = xao_split_4_chunks_plain(__th_1);
        let __th_3 = xao_pmap_chunks((|ch| {
            xao_opt_forms_chunk_uniform(ch, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap)
        }), __th_2);
        xao_merge_chunk_results(__th_3)
    }
}

/// Top-level program optimization loop with module-export resolution and parallel dispatch enabled.
pub fn xao_opt_program_loop(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, impure_fns: Val, top_shadow: XaoShadowSet, require_lean_cert: bool, bmap: XaoSymSet) -> Val {
    xao_opt_program_loop_ex(forms, laws, max_iters, node_cap, impure_fns, top_shadow, xao_collect_mod_exports(forms, HashMap::new()), require_lean_cert, bmap, true)
}

/// Optimize a whole program under an initial `top-shadow` map and return rewritten forms, node/rewrite statistics, and Lean certificate records.
pub fn xao_optimize_program_cert_with_shadow_ex(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, require_lean_cert: bool, top_shadow: XaoShadowSet, mod_exps: XaoModExports) -> Val {
    let orig_nodes = xao_prog_ast_size(forms);
    let impure_fns = xao_find_impure_defuns(forms);
    let law_idx = xao_ensure_law_index(laws);
    let bmap = xao_builtin_law_names_map();
    let (oforms, cnts, crecs) = xao_opt_program_loop_ex(forms, law_idx, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, true);
    let rcnt = al_at(cnts, 1);
    let opt_nodes = (if (rcnt == 0) { orig_nodes } else { xao_prog_ast_size(oforms) });
    (oforms, vec![
        al_at(cnts, 0),
        rcnt,
        al_mod(al_at(cnts, 2), 1000000),
        orig_nodes,
        opt_nodes,
        al_div(al_at(cnts, 2), 1000000)
    ], crecs)
}

/// Optimize a whole program under a given `top-shadow` map while computing in-file module exports on demand.
pub fn xao_optimize_program_cert_with_shadow(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, require_lean_cert: bool, top_shadow: XaoShadowSet) -> Val {
    xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, top_shadow, xao_collect_mod_exports(forms, HashMap::new()))
}

/// Run whole-program optimization with impurity/shadow analysis, decoding verified vs unverified-custom rewrite counts.
pub fn xao_optimize_program_cert_ex(forms: Val, laws: Val, max_iters: Val, node_cap: Val, require_lean_cert: Val) -> Val {
    xao_optimize_program_cert_with_shadow(forms, laws, max_iters, node_cap, require_lean_cert, xao_collect_top_shadow(forms, HashMap::new()))
}

/// Optimize a program while enforcing Lean 4 certificateability (reverting uncertifiable rewrites).
pub fn xao_optimize_program_cert(forms: Val, laws: Val, max_iters: Val, node_cap: Val) -> Val {
    xao_optimize_program_cert_ex(forms, laws, max_iters, node_cap, true)
}

/// Optimize a program without requiring Lean 4 certificate emission, returning forms and summary counts.
pub fn xao_optimize_program(forms: Val, laws: Val, max_iters: Val, node_cap: Val) -> Val {
    let (oforms, sv, _crecs) = xao_optimize_program_cert_ex(forms, laws, max_iters, node_cap, None);
    (oforms, al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4))
}

/// Search byte strings with the native scanner rather than walking candidate offsets in Alien.
pub fn xao_str_contains_p(hay: String, needle: String) -> bool {
    ((needle.len() == 0) || (string_find(hay, needle, 0) >= 0))
}

/// Test a literal prefix without slicing or walking its bytes in Alien.
pub fn xao_str_starts_with_p(s: String, pfx: String) -> bool {
    string_eq_at(s, 0, pfx)
}

/// Concatenate certificate fragments with the native separator-aware builder.
pub fn xao_join(items: XaoStrList, sep: String) -> String {
    string_join(items, sep)
}

/// Identify Lean 4 reserved keywords and forbidden proof tokens (sorry, axiom, native_decide) for identifier escaping.
pub fn xao_lean_keyword_p(s: Val) -> Val {
    (
        (s == "def") ||
        (
            (s == "end") ||
            (
                (s == "if") ||
                (
                    (s == "then") ||
                    (
                        (s == "else") ||
                        (
                            (s == "match") ||
                            (
                                (s == "with") ||
                                (
                                    (s == "let") ||
                                    (
                                        (s == "in") ||
                                        (
                                            (s == "do") ||
                                            (
                                                (s == "fun") ||
                                                (
                                                    (s == "by") ||
                                                    (
                                                        (s == "where") ||
                                                        (
                                                            (s == "import") ||
                                                            (
                                                                (s == "namespace") ||
                                                                (
                                                                    (s == "theorem") ||
                                                                    (
                                                                        (s == "lemma") ||
                                                                        (
                                                                            (s == "inductive") ||
                                                                            (
                                                                                (s == "structure") ||
                                                                                (
                                                                                    (s == "class") ||
                                                                                    (
                                                                                        (s == "instance") ||
                                                                                        (
                                                                                            (s == "return") ||
                                                                                            (
                                                                                                (s == "for") ||
                                                                                                (
                                                                                                    (s == "partial") ||
                                                                                                    (
                                                                                                        (s == "mutual") ||
                                                                                                        (
                                                                                                            (s == "open") ||
                                                                                                            (
                                                                                                                (s == "variable") ||
                                                                                                                (
                                                                                                                    (s == "section") ||
                                                                                                                    (
                                                                                                                        (s == "private") ||
                                                                                                                        (
                                                                                                                            (s == "protected") ||
                                                                                                                            (
                                                                                                                                (s == "abbrev") ||
                                                                                                                                (
                                                                                                                                    (s == "axiom") ||
                                                                                                                                    (
                                                                                                                                        (s == "opaque") ||
                                                                                                                                        (
                                                                                                                                            (s == "example") ||
                                                                                                                                            (
                                                                                                                                                (s == "have") ||
                                                                                                                                                (
                                                                                                                                                    (s == "show") ||
                                                                                                                                                    (
                                                                                                                                                        (s == "from") ||
                                                                                                                                                        (
                                                                                                                                                            (s == "calc") ||
                                                                                                                                                            (
                                                                                                                                                                (s == "try") ||
                                                                                                                                                                (
                                                                                                                                                                    (s == "deriving") ||
                                                                                                                                                                    (
                                                                                                                                                                        (s == "extends") ||
                                                                                                                                                                        (
                                                                                                                                                                            (s == "true") ||
                                                                                                                                                                            (
                                                                                                                                                                                (s == "false") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (s == "type") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (s == "prop") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (s == "at") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (s == "of") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (s == "to") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (s == "is") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (s == "as") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (s == "noncomputable") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (s == "forall") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (s == "exists") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (s == "sorry") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (s == "admit") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (s == "sorryAx") ||
                                                                                                                                                                                                                                    ((s == "unsafe") || ((s == "extern") || ((s == "implemented_by") || (s == "native_decide"))))
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Check whether a byte is valid in an ASCII Lean 4 identifier (letter, digit, or underscore).
pub fn xao_lean_ident_char_p(c: Val) -> Val {
    (
        ((c >= 97) && (c <= 122)) ||
        (((c >= 65) && (c <= 90)) || (((c >= 48) && (c <= 57)) || (c == 95)))
    )
}

/// Map non-identifier Alien symbol punctuation to readable, injective Lean 4 identifier suffixes.
pub fn xao_lean_san_char(c: Val) -> Val {
    if (c == 45) {
        "_"
    } else if (c == 63) {
        "_p"
    } else if (c == 33) {
        "_bang"
    } else if (c == 43) {
        "_plus"
    } else if (c == 42) {
        "_star"
    } else if (c == 47) {
        "_slash"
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

/// Sanitize every character of an Alien symbol into valid Lean 4 identifier syntax.
pub fn xao_lean_san_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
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
        if al_truthy(xao_lean_ident_char_p(c)) {
            xao_lean_san_loop(s, al_wrap((i + 1)), n, start, acc)
        } else {
            let acc1 = if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xao_lean_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xao_lean_san_char(c), acc1))
        }
    }
}

/// Convert an Alien symbol into a hygienic Lean 4 identifier avoiding keywords and internal _lv_/_xa_ prefixes.
pub fn xao_lean_ident(sym_2: Val) -> Val {
    let raw = (if symbolp(sym_2) { sym_2.to_string() } else { sym_2 });
    let san = xao_lean_san_loop(raw, 0, raw.len(), 0, None);
    let san1 = (if (san.len() == 0) { "v_empty" } else { san });
    let c0 = al_at(san1, 0);
    let san2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("v_", san1) } else { san1 });
    let san3 = if (al_truthy(xao_str_starts_with_p(san2, "_lv_")) ||
            al_truthy(xao_str_starts_with_p(san2, "_hlv_")) ||
            al_truthy(xao_str_starts_with_p(san2, "_xa_"))) {
        concat("u", san2)
    } else {
        san2
    };
    if al_truthy(xao_lean_keyword_p(san3)) {
        concat(san3, "_v")
    } else {
        san3
    }
}

/// Sanitize a built-in law name to match its theorem name (law_<name>_sound) in alien_opt_rules.lean.
pub fn xao_lean_law_ident(sym_2: Val) -> Val {
    let s = sym_2.to_string();
    xao_lean_san_loop(s, 0, s.len(), 0, None)
}

/// Format an integer literal for Lean 4, parenthesizing negative values.
pub fn xao_lean_int(n: Val) -> Val {
    if (n < 0) {
        concat("(", n.to_string(), ")")
    } else {
        n.to_string()
    }
}

/// Escape quotes, backslashes, and control characters for Lean 4 string literals.
pub fn xao_lean_esc_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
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
            xao_lean_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        } else {
            let acc1 = if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xao_lean_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(esc, acc1))
        }
    }
}

/// Format a string as a double-quoted Lean 4 literal.
pub fn xao_lean_str(s: Val) -> Val {
    concat("\"", xao_lean_esc_loop(s, 0, s.len(), 0, None), "\"")
}

/// Prepend a string to a list only if not already present (preserving manifest uniqueness).
pub fn xao_add_uniq_str(s: String, xs: XaoStrList) -> XaoStrList {
    xao_add_uniq_elem(s, xs)
}

/// Collect distinct law names and step rule names referenced in a rewrite step chain.
pub fn xao_collect_steps_rules(steps: Val, laws_acc: Val, steps_acc: Val) -> Val {
    if steps.is_none() {
        (laws_acc, steps_acc)
    } else {
        let st = head(steps);
        let rname = nth(2, st);
        let rs = rname.to_string();
        let sacc1 = xao_add_uniq_str(rs, steps_acc);
        let lacc1 = (if al_eq(rname, sym("const-fold")) { laws_acc } else { xao_add_uniq_str(rs, laws_acc) });
        xao_collect_steps_rules(tail(steps), lacc1, sacc1)
    }
}

/// Collect used law and step names across a list of structured proof certificates.
pub fn xao_pcert_list_collect_rules(pcs: Val, laws_acc: Val, steps_acc: Val) -> Val {
    if pcs.is_none() {
        (laws_acc, steps_acc)
    } else {
        let (l1, s1) = xao_pcert_collect_rules(head(pcs), laws_acc, steps_acc);
        xao_pcert_list_collect_rules(tail(pcs), l1, s1)
    }
}

/// Collect used law and step names from per-binding proof certificates.
pub fn xao_bcerts_collect_rules(bcerts: Val, laws_acc: Val, steps_acc: Val) -> Val {
    if bcerts.is_none() {
        (laws_acc, steps_acc)
    } else {
        let bc = head(bcerts);
        if bc.is_none() {
            xao_bcerts_collect_rules(tail(bcerts), laws_acc, steps_acc)
        } else {
            let (l1, s1) = xao_pcert_collect_rules(al_at(bc, 3), laws_acc, steps_acc);
            xao_bcerts_collect_rules(tail(bcerts), l1, s1)
        }
    }
}

/// Recursively traverse a structured proof certificate (steps, let, let*, app, opaque) to list used rules.
pub fn xao_pcert_collect_rules(pc: Val, laws_acc: Val, steps_acc: Val) -> Val {
    if pc.is_none() {
        (laws_acc, steps_acc)
    } else {
        let tag = al_at(pc, 0);
        if al_eq(tag, sym("steps")) {
            xao_collect_steps_rules(al_at(pc, 1), laws_acc, steps_acc)
        } else if (al_eq(tag, sym("let*")) || al_eq(tag, sym("let"))) {
            let (l1, s1) = xao_bcerts_collect_rules(al_at(pc, 1), laws_acc, steps_acc);
            xao_pcert_collect_rules(al_at(pc, 2), l1, s1)
        } else if al_eq(tag, sym("app")) {
            let (l1, s1) = xao_pcert_list_collect_rules(al_at(pc, 4), laws_acc, steps_acc);
            xao_collect_steps_rules(al_at(pc, 5), l1, s1)
        } else if al_eq(tag, sym("opaque")) {
            xao_pcert_list_collect_rules(al_at(pc, 1), laws_acc, steps_acc)
        } else {
            (laws_acc, steps_acc)
        }
    }
}

/// Aggregate all law and step names used across every certified defun record for the Lean 4 manifest.
pub fn xao_collect_crecs_rules(crecs: Val, laws_acc: Val, steps_acc: Val) -> Val {
    if crecs.is_none() {
        (reverse(laws_acc), reverse(steps_acc))
    } else {
        let rec = head(crecs);
        let (l1, s1) = xao_pcert_list_collect_rules(al_at(rec, 5), laws_acc, steps_acc);
        xao_collect_crecs_rules(tail(crecs), l1, s1)
    }
}

/// Insert the declared built-in law names into a linear lookup map.
pub fn xao_builtin_law_names_map_loop(names: XaoSymList, m: XaoUniqSymSet) -> XaoUniqSymSet {
    if names.is_none() {
        m
    } else {
        xao_builtin_law_names_map_loop(tail(names), map_put(m, head(names), true))
    }
}

/// Build the membership map of kernel-certified built-in law names without recompiling the law suite.
pub fn xao_builtin_law_names_map() -> XaoSymSet {
    xao_builtin_law_names_map_loop(xao_builtin_law_names(), HashMap::new())
}

/// Map each Alien operator supported by AlienOptRules to its arity and Lean 4 evaluator function name.
pub fn xao_cert_op_info(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("+") {
        cons(2, "evalAdd")
    } else if __xar_case_k == sym("-") {
        cons(2, "evalSub")
    } else if __xar_case_k == sym("*") {
        cons(2, "evalMul")
    } else if __xar_case_k == sym("fx+") {
        cons(2, "evalFxAdd")
    } else if __xar_case_k == sym("fx-") {
        cons(2, "evalFxSub")
    } else if __xar_case_k == sym("fx*") {
        cons(2, "evalFxMul")
    } else if __xar_case_k == sym("fxand") {
        cons(2, "evalFxAnd")
    } else if __xar_case_k == sym("fxor") {
        cons(2, "evalFxOr")
    } else if __xar_case_k == sym("fxxor") {
        cons(2, "evalFxXor")
    } else if __xar_case_k == sym("fxshl") {
        cons(2, "evalFxShl")
    } else if __xar_case_k == sym("fxshr") {
        cons(2, "evalFxShr")
    } else if __xar_case_k == sym("fx<") {
        cons(2, "evalFxLt")
    } else if __xar_case_k == sym("fx>") {
        cons(2, "evalFxGt")
    } else if __xar_case_k == sym("fx<=") {
        cons(2, "evalFxLe")
    } else if __xar_case_k == sym("fx>=") {
        cons(2, "evalFxGe")
    } else if __xar_case_k == sym("fx=") {
        cons(2, "evalFxEq")
    } else if __xar_case_k == sym("<") {
        cons(2, "evalLt")
    } else if __xar_case_k == sym(">") {
        cons(2, "evalGt")
    } else if __xar_case_k == sym("<=") {
        cons(2, "evalLe")
    } else if __xar_case_k == sym(">=") {
        cons(2, "evalGe")
    } else if __xar_case_k == sym("=") {
        cons(2, "evalNumEq")
    } else if __xar_case_k == sym("equal") {
        cons(2, "evalEqual")
    } else if __xar_case_k == sym("not") {
        cons(1, "evalNot")
    } else if __xar_case_k == sym("null") {
        cons(1, "evalNull")
    } else if __xar_case_k == sym("pairp") {
        cons(1, "evalPairp")
    } else if __xar_case_k == sym("numberp") {
        cons(1, "evalNumberp")
    } else if __xar_case_k == sym("car") {
        cons(1, "evalCar")
    } else if __xar_case_k == sym("cdr") {
        cons(1, "evalCdr")
    } else if __xar_case_k == sym("reverse") {
        cons(1, "evalReverse")
    } else if __xar_case_k == sym("cons") {
        cons(2, "evalCons")
    } else if __xar_case_k == sym("append") {
        cons(2, "evalAppend")
    } else if __xar_case_k == sym("and") {
        cons(2, "evalAnd")
    } else if __xar_case_k == sym("or") {
        cons(2, "evalOr")
    } else if __xar_case_k == sym("if") {
        cons(3, "evalIf")
    } else {
        None
    }
}

/// Verify that every argument expression lies within the Lean 4 certificateable fragment.
pub fn xao_cert_expr_list_ok_p(args: Val, vmap: Val, shadow: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_cert_expr_ok_p(head(args), vmap, shadow)) {
        xao_cert_expr_list_ok_p(tail(args), vmap, shadow)
    } else {
        None
    }
}

/// Validate let/let* bindings for Lean 4 certificate emission while updating bound-variable and shadow maps.
pub fn xao_cert_let_binds_ok_p(binds: Val, vmap: Val, shadow: Val, seq_p: Val, vmap_out: Val, shadow_out: Val) -> Val {
    if binds.is_none() {
        (true, vmap_out, shadow_out)
    } else {
        let b = head(binds);
        if (!(pairp(b) && al_truthy(xao_list_len_eq(b, 2)))) {
            (None, vmap_out, shadow_out)
        } else {
            let vs = xao_bind_var_sym(b);
            if (vs.is_none() ||
                al_eq(vs, sym("__xa_nil_sym")) ||
                (!(al_truthy(xao_cert_expr_ok_p(head(tail(b)), vmap, shadow))))) {
                (None, vmap_out, shadow_out)
            } else {
                let vm1 = map_put(vmap_out, vs, true);
                let sh1 = map_put(shadow_out, vs, true);
                if al_truthy(seq_p) {
                    xao_cert_let_binds_ok_p(tail(binds), vm1, sh1, true, vm1, sh1)
                } else {
                    xao_cert_let_binds_ok_p(tail(binds), vmap, shadow, None, vm1, sh1)
                }
            }
        }
    }
}

/// Check whether an expression can be faithfully translated into AlienOptRules Lean 4 terms.
pub fn xao_cert_expr_ok_p(expr: Val, vmap: Val, shadow: Val) -> Val {
    if expr.is_none() {
        (!shadow.contains_key(sym("__xa_nil_sym")))
    } else if al_eq(expr, true) {
        (!shadow.contains_key(true))
    } else if al_truthy(xao_int_lit_p(expr)) {
        true
    } else if symbolp(expr) {
        vmap.contains_key(expr)
    } else if (!(pairp(expr) && al_truthy(xao_proper_list_p(expr)) && symbolp(head(expr)))) {
        None
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*"))) &&
            al_truthy(xao_list_len_eq(expr, 3)) &&
            al_truthy(xao_proper_list_p(head(tail(expr))))) {
            let (ok, vm2, sh2) = xao_cert_let_binds_ok_p(head(tail(expr)), vmap, shadow, al_eq(hd, sym("let*")), vmap, shadow);
            (if al_truthy(ok) { xao_cert_expr_ok_p(nth(2, expr), vm2, sh2) } else { None })
        } else if shadow.contains_key(hd) {
            None
        } else if al_eq(hd, sym("list")) {
            xao_cert_expr_list_ok_p(args, vmap, shadow)
        } else {
            let info = xao_cert_op_info(hd);
            if (!info.is_none()) {
                if al_truthy(xao_list_len_eq(args, head(info))) {
                    xao_cert_expr_list_ok_p(args, vmap, shadow)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Verify that every step in a proof chain uses only built-in/const-fold rules and certificateable terms.
pub fn xao_cert_steps_ok_p(steps: Val, vmap: Val, shadow: Val, bmap: Val) -> Val {
    if steps.is_none() {
        true
    } else {
        let st = head(steps);
        let sfrom = nth(0, st);
        let sto = nth(1, st);
        let srule = nth(2, st);
        if ((al_eq(srule, sym("const-fold")) || bmap.contains_key(srule)) &&
            al_truthy(xao_cert_expr_ok_p(sfrom, vmap, shadow)) &&
            al_truthy(xao_cert_expr_ok_p(sto, vmap, shadow))) {
            xao_cert_steps_ok_p(tail(steps), vmap, shadow, bmap)
        } else {
            None
        }
    }
}

/// Verify per-argument proof certificates for a bottom-up optimized operator application.
pub fn xao_cert_arg_pcerts_ok_p(origs: Val, opts: Val, pcs: Val, vmap: Val, shadow: Val, bmap: Val) -> Val {
    if (origs.is_none() && opts.is_none() && pcs.is_none()) {
        true
    } else if (origs.is_none() || opts.is_none() || pcs.is_none()) {
        None
    } else {
        if al_truthy(xao_cert_pcert_ok_p(head(origs), head(opts), head(pcs), vmap, shadow, bmap)) {
            xao_cert_arg_pcerts_ok_p(tail(origs), tail(opts), tail(pcs), vmap, shadow, bmap)
        } else {
            None
        }
    }
}

/// Verify binding RHS proof certificates for a let or let* form before Lean 4 emission.
pub fn xao_cert_bcerts_ok_p(bcerts: Val, vmap: Val, shadow: Val, seq_p: Val, vmap_out: Val, shadow_out: Val, bmap: Val) -> Val {
    if bcerts.is_none() {
        (true, vmap_out, shadow_out)
    } else {
        let bc = head(bcerts);
        if bc.is_none() {
            (None, vmap_out, shadow_out)
        } else {
            let vs = al_at(bc, 0);
            let ro = al_at(bc, 1);
            let rn = al_at(bc, 2);
            let rp = al_at(bc, 3);
            if (vs.is_none() ||
                al_eq(vs, sym("__xa_nil_sym")) ||
                (!(al_truthy(xao_cert_pcert_ok_p(ro, rn, rp, vmap, shadow, bmap))))) {
                (None, vmap_out, shadow_out)
            } else {
                let vm1 = map_put(vmap_out, vs, true);
                let sh1 = map_put(shadow_out, vs, true);
                if al_truthy(seq_p) {
                    xao_cert_bcerts_ok_p(tail(bcerts), vm1, sh1, true, vm1, sh1, bmap)
                } else {
                    xao_cert_bcerts_ok_p(tail(bcerts), vmap, shadow, None, vm1, sh1, bmap)
                }
            }
        }
    }
}

/// Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof.
pub fn xao_cert_pcert_ok_p(orig: Val, opt: Val, pcert: Val, vmap: Val, shadow: Val, bmap: Val) -> Val {
    if pcert.is_none() {
        (if (orig == opt) { xao_cert_expr_ok_p(orig, vmap, shadow) } else { None })
    } else {
        let tag = al_at(pcert, 0);
        if al_eq(tag, sym("steps")) {
            if al_truthy(xao_cert_expr_ok_p(orig, vmap, shadow)) {
                if al_truthy(xao_cert_expr_ok_p(opt, vmap, shadow)) {
                    xao_cert_steps_ok_p(al_at(pcert, 1), vmap, shadow, bmap)
                } else {
                    None
                }
            } else {
                None
            }
        } else if (al_eq(tag, sym("let*")) || al_eq(tag, sym("let"))) {
            if pairp(orig) {
                if pairp(opt) {
                    if al_truthy(xao_list_len_eq(orig, 3)) {
                        if al_truthy(xao_list_len_eq(opt, 3)) {
                            {
                                let (ok, vm2, sh2) = xao_cert_bcerts_ok_p(al_at(pcert, 1), vmap, shadow, al_eq(tag, sym("let*")), vmap, shadow, bmap);
                                if al_truthy(ok) {
                                    xao_cert_pcert_ok_p(nth(2, orig), nth(2, opt), al_at(pcert, 2), vm2, sh2, bmap)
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
            } else {
                None
            }
        } else if al_eq(tag, sym("app")) {
            if al_truthy(xao_cert_expr_ok_p(orig, vmap, shadow)) {
                if al_truthy(xao_cert_expr_ok_p(opt, vmap, shadow)) {
                    if al_truthy(xao_cert_arg_pcerts_ok_p(al_at(pcert, 2), al_at(pcert, 3), al_at(pcert, 4), vmap, shadow, bmap)) {
                        xao_cert_steps_ok_p(al_at(pcert, 5), vmap, shadow, bmap)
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

/// Return true if an inferred Lean 4 semantic predicate guarantees trap-free totality.
pub fn xao_pred_is_total_p(pk: Val) -> Val {
    (
        al_eq(pk, sym("tfix")) ||
        (al_eq(pk, sym("tint")) || (al_eq(pk, sym("tlist")) || al_eq(pk, sym("total"))))
    )
}

/// Return true if an inferred Lean 4 semantic predicate guarantees an integer result when ok.
pub fn xao_pred_is_int_p(pk: Val) -> Val {
    (
        al_eq(pk, sym("tfix")) ||
        (al_eq(pk, sym("tint")) || (al_eq(pk, sym("fix")) || al_eq(pk, sym("int"))))
    )
}

/// Return true if an inferred Lean 4 semantic predicate guarantees a total integer result.
pub fn xao_pred_is_tint_p(pk: Val) -> Val {
    (al_eq(pk, sym("tfix")) || al_eq(pk, sym("tint")))
}

/// Return true if an inferred Lean 4 semantic predicate guarantees a 61-bit fixnum result when ok.
pub fn xao_pred_is_fix_p(pk: Val) -> Val {
    (al_eq(pk, sym("tfix")) || al_eq(pk, sym("fix")))
}

/// Return true if an inferred Lean 4 semantic predicate guarantees a list result when ok.
pub fn xao_pred_is_list_p(pk: Val) -> Val {
    (al_eq(pk, sym("tlist")) || al_eq(pk, sym("list")))
}

/// Join two branch predicates across an if-expression, preserving totality only when condition and both branches are total.
pub fn xao_pred_join(p1: Val, p2: Val, c_total: Val) -> Val {
    if (al_truthy(c_total) && al_eq(p1, sym("tfix")) && al_eq(p2, sym("tfix"))) {
        sym("tfix")
    } else if (al_truthy(xao_pred_is_fix_p(p1)) && al_truthy(xao_pred_is_fix_p(p2))) {
        sym("fix")
    } else if (al_truthy(c_total) && al_truthy(xao_pred_is_tint_p(p1)) && al_truthy(xao_pred_is_tint_p(p2))) {
        sym("tint")
    } else if (al_truthy(xao_pred_is_int_p(p1)) && al_truthy(xao_pred_is_int_p(p2))) {
        sym("int")
    } else if (al_truthy(c_total) && al_eq(p1, sym("tlist")) && al_eq(p2, sym("tlist"))) {
        sym("tlist")
    } else if (al_truthy(xao_pred_is_list_p(p1)) && al_truthy(xao_pred_is_list_p(p2))) {
        sym("list")
    } else if (al_truthy(c_total) && al_truthy(xao_pred_is_total_p(p1)) && al_truthy(xao_pred_is_total_p(p2))) {
        sym("total")
    } else {
        None
    }
}

/// Check that every argument expression infers a total Lean 4 semantic predicate.
pub fn xao_cert_all_total_p(args: Val, pmap: Val, shadow: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(head(args), pmap, shadow))) {
        xao_cert_all_total_p(tail(args), pmap, shadow)
    } else {
        None
    }
}

/// Infer the strongest AlienOptRules result predicate (tfix/fix/tint/int/tlist/list/total) for let-binding proof hygiene.
pub fn xao_cert_infer_pred(expr: Val, pmap: XaoSymAnyMap, shadow: XaoShadowSet) -> Val {
    if expr.is_none() {
        if shadow.contains_key(sym("__xa_nil_sym")) {
            None
        } else {
            sym("tlist")
        }
    } else if al_eq(expr, true) {
        if shadow.contains_key(true) {
            None
        } else {
            sym("total")
        }
    } else if al_truthy(xao_int_lit_p(expr)) {
        if al_truthy(xao_fixnum_fits(expr)) {
            sym("tfix")
        } else {
            sym("tint")
        }
    } else if symbolp(expr) {
        al_map_get_or(pmap, expr, None)
    } else if (!(pairp(expr) && al_truthy(xao_proper_list_p(expr)) && symbolp(head(expr)))) {
        None
    } else {
        let op = head(expr);
        let args = tail(expr);
        if shadow.contains_key(op) {
            None
        } else if al_truthy(xao_fix_op_p(op)) {
            if al_truthy(xao_list_len_eq(args, 2)) {
                if (al_eq(xao_cert_infer_pred(nth(0, args), pmap, shadow), sym("tfix")) &&
                    al_eq(xao_cert_infer_pred(nth(1, args), pmap, shadow), sym("tfix"))) {
                    sym("tfix")
                } else {
                    sym("fix")
                }
            } else {
                None
            }
        } else if (al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) {
            if al_truthy(xao_list_len_eq(args, 2)) {
                if (al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) &&
                    al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(1, args), pmap, shadow)))) {
                    sym("tint")
                } else {
                    sym("int")
                }
            } else {
                None
            }
        } else if al_eq(op, sym("list")) {
            if al_truthy(xao_cert_all_total_p(args, pmap, shadow)) {
                sym("tlist")
            } else {
                sym("list")
            }
        } else if (al_eq(op, sym("cons")) && al_truthy(xao_list_len_eq(args, 2))) {
            let pa = xao_cert_infer_pred(nth(0, args), pmap, shadow);
            let pd = xao_cert_infer_pred(nth(1, args), pmap, shadow);
            if (al_truthy(xao_pred_is_total_p(pa)) && al_eq(pd, sym("tlist"))) {
                sym("tlist")
            } else if al_truthy(xao_pred_is_list_p(pd)) {
                sym("list")
            } else if (al_truthy(xao_pred_is_total_p(pa)) && al_truthy(xao_pred_is_total_p(pd))) {
                sym("total")
            } else {
                None
            }
        } else if (al_eq(op, sym("reverse")) && al_truthy(xao_list_len_eq(args, 1))) {
            if al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) {
                sym("tlist")
            } else {
                sym("list")
            }
        } else if (al_eq(op, sym("append")) && al_truthy(xao_list_len_eq(args, 2))) {
            let pa = xao_cert_infer_pred(nth(0, args), pmap, shadow);
            let pb = xao_cert_infer_pred(nth(1, args), pmap, shadow);
            if (al_truthy(xao_pred_is_total_p(pa)) && al_eq(pb, sym("tlist"))) {
                sym("tlist")
            } else if al_truthy(xao_pred_is_list_p(pb)) {
                sym("list")
            } else if (al_truthy(xao_pred_is_total_p(pa)) && al_truthy(xao_pred_is_total_p(pb))) {
                sym("total")
            } else {
                None
            }
        } else if (al_eq(op, sym("if")) && al_truthy(xao_list_len_eq(args, 3))) {
            xao_pred_join(xao_cert_infer_pred(nth(1, args), pmap, shadow), xao_cert_infer_pred(nth(2, args), pmap, shadow), xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow)))
        } else if ((al_eq(op, sym("not")) ||
                al_eq(op, sym("null")) ||
                al_eq(op, sym("pairp")) ||
                al_eq(op, sym("numberp"))) &&
            al_truthy(xao_list_len_eq(args, 1))) {
            if al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) {
                sym("total")
            } else {
                None
            }
        } else if ((al_eq(op, sym("and")) || al_eq(op, sym("or")) || al_eq(op, sym("equal"))) &&
            al_truthy(xao_list_len_eq(args, 2))) {
            if (al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) &&
                al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(1, args), pmap, shadow)))) {
                sym("total")
            } else {
                None
            }
        } else if (al_truthy(xao_total_cmp_fix_op_p(op)) && al_truthy(xao_list_len_eq(args, 2))) {
            if (al_eq(xao_cert_infer_pred(nth(0, args), pmap, shadow), sym("tfix")) &&
                al_eq(xao_cert_infer_pred(nth(1, args), pmap, shadow), sym("tfix"))) {
                sym("total")
            } else {
                None
            }
        } else if (al_truthy(xao_total_cmp_int_op_p(op)) && al_truthy(xao_list_len_eq(args, 2))) {
            if (al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) &&
                al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(1, args), pmap, shadow)))) {
                sym("total")
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Map an internal semantic predicate tag to its Lean 4 predicate name in AlienOptRules.
pub fn xao_cert_pred_lean_name(pk: Val) -> Val {
    let __xar_case_k = pk;
    if __xar_case_k == sym("tfix") {
        "isTotalFixRes"
    } else if __xar_case_k == sym("fix") {
        "isFixRes"
    } else if __xar_case_k == sym("tint") {
        "isTotalIntRes"
    } else if __xar_case_k == sym("int") {
        "isIntRes"
    } else if __xar_case_k == sym("tlist") {
        "isTotalListRes"
    } else if __xar_case_k == sym("list") {
        "isListRes"
    } else if __xar_case_k == sym("total") {
        "isTotalRes"
    } else {
        None
    }
}

/// Emit Lean 4 AlienOptRules evaluation terms for a list of call arguments.
pub fn xao_emit_cert_args(args: Vec<Val>, vmap: XaoSymStrMap, ctr: i64, acc: XaoStrList) -> (XaoStrList, i64) {
    if args.is_none() {
        (reverse(acc), ctr)
    } else {
        let (s, c1) = xao_emit_cert_expr(head(args), vmap, ctr);
        xao_emit_cert_args(tail(args), vmap, c1, cons(s, acc))
    }
}

/// Emit nested evalCons / (.ok .nil) Lean 4 terms for a (list ...) expression.
pub fn xao_emit_cert_list_elems(elems: Vec<Val>, vmap: XaoSymStrMap, ctr: i64) -> (String, i64) {
    if elems.is_none() {
        ("(.ok .nil)", ctr)
    } else {
        let (sh, c1) = xao_emit_cert_expr(head(elems), vmap, ctr);
        let (st, c2) = xao_emit_cert_list_elems(tail(elems), vmap, c1);
        (concat("(evalCons ", sh, " ", st, ")"), c2)
    }
}

/// Emit nested evalLet Lean 4 terms for sequential let* bindings with fresh _lv_ binders.
pub fn xao_emit_cert_letstar(binds: Vec<Val>, body: Val, vmap: XaoSymStrMap, ctr: i64) -> (String, i64) {
    if binds.is_none() {
        xao_emit_cert_expr(body, vmap, ctr)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        let lid = concat("_lv_", ctr.to_string());
        let (rs, c1) = xao_emit_cert_expr(head(tail(b)), vmap, al_wrap((ctr + 1)));
        let (bs, c2) = xao_emit_cert_letstar(tail(binds), body, map_put(vmap, vs, concat("(.ok ", lid, ")")), c1);
        (concat("(evalLet ", rs, " (fun ", lid, " => ", bs, "))"), c2)
    }
}

/// Emit nested evalLet Lean 4 terms for parallel let bindings evaluating all RHSes in the outer env.
pub fn xao_emit_cert_let(binds: Vec<Val>, body: Val, eval_vmap: XaoSymStrMap, body_vmap: XaoSymStrMap, ctr: i64) -> (String, i64) {
    if binds.is_none() {
        xao_emit_cert_expr(body, body_vmap, ctr)
    } else {
        let b = head(binds);
        let vs = xao_bind_var_sym(b);
        let lid = concat("_lv_", ctr.to_string());
        let (rs, c1) = xao_emit_cert_expr(head(tail(b)), eval_vmap, al_wrap((ctr + 1)));
        let (bs, c2) = xao_emit_cert_let(tail(binds), body, eval_vmap, map_put(body_vmap, vs, concat("(.ok ", lid, ")")), c1);
        (concat("(evalLet ", rs, " (fun ", lid, " => ", bs, "))"), c2)
    }
}

/// Translate a certificateable Alien expression into its AlienOptRules Lean 4 evaluation term.
pub fn xao_emit_cert_expr(expr: Val, vmap: XaoSymStrMap, ctr: i64) -> (String, i64) {
    if expr.is_none() {
        ("(.ok .nil)", ctr)
    } else if al_eq(expr, true) {
        ("(.ok .tVal)", ctr)
    } else if al_truthy(xao_int_lit_p(expr)) {
        if al_truthy(xao_fixnum_fits(expr)) {
            (concat("(.ok (ofFix ", xao_lean_int(expr), "))"), ctr)
        } else {
            (concat("(.ok (ofInt ", xao_lean_int(expr), "))"), ctr)
        }
    } else if symbolp(expr) {
        (vmap.get(expr), ctr)
    } else if pairp(expr) {
        let hd = head(expr);
        let args = tail(expr);
        if al_eq(hd, sym("let*")) {
            xao_emit_cert_letstar(head(args), head(tail(args)), vmap, ctr)
        } else if al_eq(hd, sym("let")) {
            xao_emit_cert_let(head(args), head(tail(args)), vmap, vmap, ctr)
        } else if al_eq(hd, sym("list")) {
            xao_emit_cert_list_elems(args, vmap, ctr)
        } else {
            let info = xao_cert_op_info(hd);
            let (astrs, c1) = xao_emit_cert_args(args, vmap, ctr, None);
            (concat("(", tail(info), " ", xao_join(astrs, " "), ")"), c1)
        }
    } else {
        ("(.ok .nil)", ctr)
    }
}

/// Emit the Lean 4 tactic proving one root rewrite step (decide for const-fold, or apply law_*_sound).
pub fn xao_emit_cert_root_step(srule: Symbol, sdir: Symbol, law_map: XaoLawMap) -> String {
    if al_eq(srule, sym("const-fold")) {
        "decide"
    } else {
        let law = law_map.get(srule);
        let thm = concat("law_", xao_lean_law_ident(srule), "_sound");
        let reqs = (if al_eq(sdir, sym("bwd")) { xao_law_bwd_reqs(law) } else { xao_law_fwd_reqs(law) });
        let pfx = (if al_eq(sdir, sym("bwd")) { "symm; apply " } else { "apply " });
        if reqs.is_none() {
            concat(pfx, thm)
        } else {
            concat(pfx, thm, " <;> opt_guard")
        }
    }
}

/// Return the 0-based index of the first differing element between two lists, or -1 if identical.
pub fn xao_find_diff_idx_loop<A>(xs: Vec<A>, ys: Vec<A>, idx: i64) -> i64 {
    if (xs.is_none() || ys.is_none()) {
        -1
    } else if (head(xs) == head(ys)) {
        xao_find_diff_idx_loop(tail(xs), tail(ys), al_wrap((idx + 1)))
    } else {
        idx
    }
}

/// Emit Lean 4 call arguments with a single argument slot replaced by a congruence hole variable.
pub fn xao_emit_cert_args_with_hole(args: Val, idx: Val, cur: Val, hole_str: Val, vmap: Val, ctr: Val, acc: Val) -> Val {
    if args.is_none() {
        (reverse(acc), ctr)
    } else if (cur == idx) {
        xao_emit_cert_args_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, ctr, cons(hole_str, acc))
    } else {
        let (s, c1) = xao_emit_cert_expr(head(args), vmap, ctr);
        xao_emit_cert_args_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, c1, cons(s, acc))
    }
}

/// Emit nested evalCons Lean 4 terms with one list element replaced by a congruence hole variable.
pub fn xao_emit_cert_list_with_hole(args: Val, idx: Val, cur: Val, hole_str: Val, vmap: Val, ctr: Val) -> Val {
    if args.is_none() {
        ("(.ok .nil)", ctr)
    } else if (cur == idx) {
        let (st, c1) = xao_emit_cert_list_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, ctr);
        (concat("(evalCons ", hole_str, " ", st, ")"), c1)
    } else {
        let (sh, c1) = xao_emit_cert_expr(head(args), vmap, ctr);
        let (st, c2) = xao_emit_cert_list_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, c1);
        (concat("(evalCons ", sh, " ", st, ")"), c2)
    }
}

/// Emit the single-hole Lean 4 context lambda body for congrArg congruence lifting.
pub fn xao_emit_cert_ctx_hole(op: Val, args: Val, idx: Val, vmap: Val, ctr: Val) -> Val {
    if al_eq(op, sym("list")) {
        xao_emit_cert_list_with_hole(args, idx, 0, "_xa_hole", vmap, ctr)
    } else {
        let info = xao_cert_op_info(op);
        let (astrs, c1) = xao_emit_cert_args_with_hole(args, idx, 0, "_xa_hole", vmap, ctr, None);
        (concat("(", tail(info), " ", xao_join(astrs, " "), ")"), c1)
    }
}

/// Emit a Lean 4 tactic proof for one equational rewrite step, wrapping nested edits in congrArg.
pub fn xao_emit_cert_one_step(sfrom: Val, sto: Val, srule: Val, sdir: Val, vmap: Val, shadow: Val, int_vars: Val, law_map: Val, ctr: Val) -> Val {
    let vshadow = xao_shadow_add_syms(map_keys(vmap), shadow);
    if (sfrom == sto) {
        ("rfl", ctr)
    } else if al_truthy(xao_verify_root_step_k(sfrom, sto, srule, sdir, law_map, None, vshadow, int_vars, sym("untyped"))) {
        (xao_emit_cert_root_step(srule, sdir, law_map), ctr)
    } else if (!(pairp(sfrom) && pairp(sto))) {
        ("rfl", ctr)
    } else {
        let op = head(sfrom);
        let a1 = tail(sfrom);
        let a2 = tail(sto);
        let didx = xao_find_diff_idx_loop(a1, a2, 0);
        if (didx < 0) {
            ("rfl", ctr)
        } else {
            let (ctx_s, c1) = xao_emit_cert_ctx_hole(op, a1, didx, vmap, ctr);
            let (sub_t, c2) = xao_emit_cert_one_step(nth(didx, a1), nth(didx, a2), srule, sdir, vmap, vshadow, int_vars, law_map, c1);
            (concat("exact congrArg (fun _xa_hole => ", ctx_s, ") (by ", sub_t, ")"), c2)
        }
    }
}

/// Accumulate Eq.trans prefixes in order, sharing one closing parenthesis per preceding step.
pub fn xao_emit_cert_step_chain_loop(steps: Val, vmap: Val, shadow: Val, int_vars: Val, law_map: Val, ctr: Val, prefix: XaoStrList, suffix: XaoStrList) -> Val {
    let st = head(steps);
    let from = head(st);
    let to = head(tail(st));
    let rule = head(tail(tail(st)));
    let dir = head(tail(tail(tail(st))));
    if tail(steps).is_none() {
        let (last, c1) = xao_emit_cert_one_step(from, to, rule, dir, vmap, shadow, int_vars, law_map, ctr);
        ((if prefix.is_none() { last } else { bytes_concat(xao_rev_append(prefix, cons(last, suffix))) }), c1)
    } else {
        let (mid_s, c1) = xao_emit_cert_expr(to, vmap, ctr);
        let (proof, c2) = xao_emit_cert_one_step(from, to, rule, dir, vmap, shadow, int_vars, law_map, c1);
        xao_emit_cert_step_chain_loop(tail(steps), vmap, shadow, int_vars, law_map, c2, cons(") (by ", cons(proof, cons(") (by ", cons(mid_s, cons("exact Eq.trans (b := ", prefix))))), cons(")", suffix))
    }
}

/// Chain Lean rewrite steps in one pass without repeatedly copying the remaining proof string.
pub fn xao_emit_cert_step_chain(steps: Val, vmap: Val, shadow: Val, int_vars: Val, law_map: Val, ctr: Val) -> Val {
    if steps.is_none() {
        ("rfl", ctr)
    } else {
        xao_emit_cert_step_chain_loop(steps, vmap, shadow, int_vars, law_map, ctr, None, None)
    }
}

/// Replace the nth element of a list (used to step arguments one by one during app congruence proof emission).
pub fn xao_replace_nth_loop<A>(xs: Vec<A>, idx: i64, val: A, cur: i64, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xao_replace_nth_loop(tail(xs), idx, val, al_wrap((cur + 1)), cons((if (cur == idx) { val } else { head(xs) }), acc))
    }
}

/// Emit sequential congrArg + Eq.trans proofs for optimized call arguments followed by outer e-graph steps.
pub fn xao_emit_cert_app_args(op: Val, cur_args: Val, arg_opts: Val, arg_pcs: Val, idx: Val, vmap: Val, pmap: Val, shadow: Val, int_vars: Val, law_map: Val, outer_steps: Val, ctr: Val) -> Val {
    if arg_pcs.is_none() {
        if outer_steps.is_none() {
            ("rfl", ctr)
        } else {
            xao_emit_cert_step_chain(outer_steps, vmap, shadow, int_vars, law_map, ctr)
        }
    } else {
        let a_old = nth(idx, cur_args);
        let a_new = head(arg_opts);
        let apc = head(arg_pcs);
        if (a_old == a_new) {
            xao_emit_cert_app_args(op, cur_args, tail(arg_opts), tail(arg_pcs), al_wrap((idx + 1)), vmap, pmap, shadow, int_vars, law_map, outer_steps, ctr)
        } else {
            let next_args = xao_replace_nth_loop(cur_args, idx, a_new, 0, None);
            let (ctx_s, c1) = xao_emit_cert_ctx_hole(op, cur_args, idx, vmap, ctr);
            let (sub_t, c2) = xao_emit_cert_proof(a_old, a_new, apc, vmap, pmap, shadow, int_vars, law_map, c1);
            let step_t = concat("exact congrArg (fun _xa_hole => ", ctx_s, ") (by ", sub_t, ")");
            let (rest_t, c3) = xao_emit_cert_app_args(op, next_args, tail(arg_opts), tail(arg_pcs), al_wrap((idx + 1)), vmap, pmap, shadow, int_vars, law_map, outer_steps, c2);
            if (rest_t == "rfl") {
                (step_t, c3)
            } else {
                let (mid_s, c4) = xao_emit_cert_expr(cons(op, next_args), vmap, c3);
                (concat("exact Eq.trans (b := ", mid_s, ") (by ", step_t, ") (by ", rest_t, ")"), c4)
            }
        }
    }
}

/// Unconditional AlienOptRules closure lemma for a partial fix (fx ops) or int (generic + - *) predicate, or nil.
pub fn xao_cert_closure_lemma(pk: Val, op: Val) -> Val {
    if al_eq(pk, sym("fix")) {
        let __xar_case_k = op;
        if __xar_case_k == sym("fx+") {
            "isFixRes_evalFxAdd"
        } else if __xar_case_k == sym("fx-") {
            "isFixRes_evalFxSub"
        } else if __xar_case_k == sym("fx*") {
            "isFixRes_evalFxMul"
        } else if __xar_case_k == sym("fxand") {
            "isFixRes_evalFxAnd"
        } else if __xar_case_k == sym("fxor") {
            "isFixRes_evalFxOr"
        } else if __xar_case_k == sym("fxxor") {
            "isFixRes_evalFxXor"
        } else if __xar_case_k == sym("fxshl") {
            "isFixRes_evalFxShl"
        } else if __xar_case_k == sym("fxshr") {
            "isFixRes_evalFxShr"
        } else {
            None
        }
    } else if al_eq(pk, sym("int")) {
        let __xar_case_k = op;
        if __xar_case_k == sym("+") {
            "isIntRes_evalAdd"
        } else if __xar_case_k == sym("-") {
            "isIntRes_evalSub"
        } else if __xar_case_k == sym("*") {
            "isIntRes_evalMul"
        } else {
            None
        }
    } else {
        None
    }
}

/// Tactic proving a let binding's predicate on its optimized RHS: a partial fix/int predicate of a binary fx or generic
/// op uses its unconditional closure lemma directly (opt_guard's depth-first search can time out there).
pub fn xao_cert_let_guard_tactic(pk: Val, rn: Val, shadow: Val) -> String {
    let lem = if (pairp(rn) &&
            symbolp(head(rn)) &&
            al_truthy(xao_list_len_eq(rn, 3)) &&
            (!shadow.contains_key(head(rn)))) {
        xao_cert_closure_lemma(pk, head(rn))
    } else {
        None
    };
    if lem.is_none() {
        "opt_guard"
    } else {
        concat("exact ", lem, " _ _")
    }
}

/// Promote a binding RHS predicate to its total counterpart inside evalLet_congr_pred once evaluation succeeds.
pub fn xao_cert_promote_let_pred(pk: Val) -> Val {
    let __xar_case_k = pk;
    if __xar_case_k == sym("tfix") {
        sym("tfix")
    } else if __xar_case_k == sym("fix") {
        sym("tfix")
    } else if __xar_case_k == sym("tint") {
        sym("tint")
    } else if __xar_case_k == sym("int") {
        sym("tint")
    } else if __xar_case_k == sym("tlist") {
        sym("tlist")
    } else if __xar_case_k == sym("list") {
        sym("tlist")
    } else {
        sym("total")
    }
}

/// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression.
pub fn xao_emit_cert_letstar_proof(bcerts: Val, orig_body: Val, opt_body: Val, body_pc: Val, vmap: Val, pmap: Val, shadow: Val, int_vars: Val, law_map: Val, ctr: Val) -> Val {
    if bcerts.is_none() {
        xao_emit_cert_proof(orig_body, opt_body, body_pc, vmap, pmap, shadow, int_vars, law_map, ctr)
    } else {
        let bc = head(bcerts);
        let vs = al_at(bc, 0);
        let ro = al_at(bc, 1);
        let rn = al_at(bc, 2);
        let rp = al_at(bc, 3);
        let lid = concat("_lv_", ctr.to_string());
        let hid = concat("_hlv_", ctr.to_string());
        let (rhs_t, c1) = xao_emit_cert_proof(ro, rn, rp, vmap, pmap, shadow, int_vars, law_map, al_wrap((ctr + 1)));
        let pk = xao_cert_infer_pred(rn, pmap, shadow);
        let pname = xao_cert_pred_lean_name(pk);
        let vm1 = map_put(vmap, vs, concat("(.ok ", lid, ")"));
        let pm1 = map_put(pmap, vs, xao_cert_promote_let_pred(pk));
        let sh1 = map_put(shadow, vs, true);
        let iv1 = xao_bind_update_intvars(vec![vs, rn], shadow, int_vars);
        let (rest_t, c2) = xao_emit_cert_letstar_proof(tail(bcerts), orig_body, opt_body, body_pc, vm1, pm1, sh1, iv1, law_map, c1);
        if (!pname.is_none()) {
            (concat("exact evalLet_congr_pred (P := ", pname, ") (by ", rhs_t, ") (by ", xao_cert_let_guard_tactic(pk, rn, shadow), ") (fun ", lid, " ", hid, " => by ", rest_t, ")"), c2)
        } else {
            (concat("exact evalLet_congr (by ", rhs_t, ") (fun ", lid, " => by ", rest_t, ")"), c2)
        }
    }
}

/// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression.
pub fn xao_emit_cert_let_proof(bcerts: Val, orig_body: Val, opt_body: Val, body_pc: Val, eval_vm: Val, eval_pm: Val, eval_sh: Val, eval_iv: Val, body_vm: Val, body_pm: Val, body_sh: Val, body_iv: Val, law_map: Val, ctr: Val) -> Val {
    if bcerts.is_none() {
        xao_emit_cert_proof(orig_body, opt_body, body_pc, body_vm, body_pm, body_sh, body_iv, law_map, ctr)
    } else {
        let bc = head(bcerts);
        let vs = al_at(bc, 0);
        let ro = al_at(bc, 1);
        let rn = al_at(bc, 2);
        let rp = al_at(bc, 3);
        let lid = concat("_lv_", ctr.to_string());
        let hid = concat("_hlv_", ctr.to_string());
        let (rhs_t, c1) = xao_emit_cert_proof(ro, rn, rp, eval_vm, eval_pm, eval_sh, eval_iv, law_map, al_wrap((ctr + 1)));
        let pk = xao_cert_infer_pred(rn, eval_pm, eval_sh);
        let pname = xao_cert_pred_lean_name(pk);
        let bvm1 = map_put(body_vm, vs, concat("(.ok ", lid, ")"));
        let bpm1 = map_put(body_pm, vs, xao_cert_promote_let_pred(pk));
        let bsh1 = map_put(body_sh, vs, true);
        let biv1 = xao_bind_update_intvars_into(vec![vs, rn], eval_sh, eval_iv, body_iv);
        let (rest_t, c2) = xao_emit_cert_let_proof(tail(bcerts), orig_body, opt_body, body_pc, eval_vm, eval_pm, eval_sh, eval_iv, bvm1, bpm1, bsh1, biv1, law_map, c1);
        if (!pname.is_none()) {
            (concat("exact evalLet_congr_pred (P := ", pname, ") (by ", rhs_t, ") (by ", xao_cert_let_guard_tactic(pk, rn, eval_sh), ") (fun ", lid, " ", hid, " => by ", rest_t, ")"), c2)
        } else {
            (concat("exact evalLet_congr (by ", rhs_t, ") (fun ", lid, " => by ", rest_t, ")"), c2)
        }
    }
}

/// Dispatch Lean 4 tactic proof generation over structured proof certificates (steps, let*, let, app).
pub fn xao_emit_cert_proof(orig: Val, opt: Val, pcert: Val, vmap: Val, pmap: Val, shadow: Val, int_vars: Val, law_map: Val, ctr: Val) -> Val {
    if ((orig == opt) || pcert.is_none()) {
        ("rfl", ctr)
    } else {
        let tag = al_at(pcert, 0);
        if al_eq(tag, sym("steps")) {
            xao_emit_cert_step_chain(al_at(pcert, 1), vmap, shadow, int_vars, law_map, ctr)
        } else if al_eq(tag, sym("let*")) {
            xao_emit_cert_letstar_proof(al_at(pcert, 1), nth(2, orig), nth(2, opt), al_at(pcert, 2), vmap, pmap, shadow, int_vars, law_map, ctr)
        } else if al_eq(tag, sym("let")) {
            xao_emit_cert_let_proof(al_at(pcert, 1), nth(2, orig), nth(2, opt), al_at(pcert, 2), vmap, pmap, shadow, int_vars, vmap, pmap, shadow, int_vars, law_map, ctr)
        } else if al_eq(tag, sym("app")) {
            xao_emit_cert_app_args(al_at(pcert, 1), al_at(pcert, 2), al_at(pcert, 3), al_at(pcert, 4), 0, vmap, pmap, shadow, int_vars, law_map, al_at(pcert, 5), ctr)
        } else {
            ("rfl", ctr)
        }
    }
}

/// Build Lean 4 theorem parameter binders, value mappings, and initial semantic predicates for a defun.
pub fn xao_build_param_cert_envs(params: Vec<Val>, allow_big: bool, seen_lids: XaoStrSet, binders: XaoStrList, vmap: XaoSymStrMap, pmap: XaoSymAnyMap) -> (bool, XaoStrList, XaoSymStrMap, XaoSymAnyMap) {
    if params.is_none() {
        (true, reverse(binders), vmap, pmap)
    } else {
        let p = head(params);
        let ps = xao_param_sym(p);
        let pt = xao_param_type(p);
        if (ps.is_none() || al_eq(ps, sym("__xa_nil_sym"))) {
            (None, None, vmap, pmap)
        } else {
            let lid = concat("p_", xao_lean_ident(ps));
            if (seen_lids.contains_key(lid) || vmap.contains_key(ps)) {
                (None, None, vmap, pmap)
            } else {
                let is_int = xao_int_type_p(pt);
                let bstr = (if (al_truthy(is_int) && allow_big.is_none()) { concat("(", lid, " : BitVec 61)") } else { (if al_truthy(is_int) { concat("(", lid, " : Int)") } else { concat("(", lid, " : OptVal)") }) });
                let vexpr = (if (al_truthy(is_int) && allow_big.is_none()) { concat("(.ok (.fix ", lid, "))") } else { (if al_truthy(is_int) { concat("(.ok (ofInt ", lid, "))") } else { concat("(.ok ", lid, ")") }) });
                let pk = (if (al_truthy(is_int) && allow_big.is_none()) { sym("tfix") } else { (if al_truthy(is_int) { sym("tint") } else { sym("total") }) });
                xao_build_param_cert_envs(tail(params), allow_big, map_put(seen_lids, lid, true), cons(bstr, binders), map_put(vmap, ps, vexpr), map_put(pmap, ps, pk))
            }
        }
    }
}

/// Disambiguate colliding Lean 4 theorem names by appending a numeric suffix.
pub fn xao_pick_unique_thm_name_loop(base: String, idx: i64, seen: XaoStrSet) -> String {
    let cand = (if (idx == 0) { base } else { concat(base, "_", idx.to_string()) });
    if seen.contains_key(cand) {
        xao_pick_unique_thm_name_loop(base, al_wrap((idx + 1)), seen)
    } else {
        cand
    }
}

/// Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena so temporary string/proof allocations stay bounded.
pub fn xao_emit_defun_cert_body(tname: String, bstr: String, e_orig: Val, e_opt: Val, pc: Val, vmap: XaoSymStrMap, pmap: XaoSymAnyMap, psh: XaoShadowSet, piv: XaoSymAnyMap, law_map: XaoLawMap) -> String {
    {
        // with-arena
        let (s_orig, _c1) = xao_emit_cert_expr(e_orig, vmap, 0);
        let (s_opt, _c2) = xao_emit_cert_expr(e_opt, vmap, 0);
        let (s_proof, _c3) = xao_emit_cert_proof(e_orig, e_opt, pc, vmap, pmap, psh, piv, law_map, 0);
        concat("theorem ", tname, bstr, " :\n", "    ", s_orig, " =\n", "    ", s_opt, " := by\n", "  ", s_proof, "\n", "#print axioms ", tname, "\n\n")
    }
}

/// Emit one complete Lean 4 soundness theorem and #print axioms check for a rewritten defun.
pub fn xao_emit_defun_cert(rec: Vec<Val>, law_map: XaoLawMap, bmap: XaoSymSet, seen_thms: XaoStrSet) -> (String, XaoStrSet) {
    let fname = al_at(rec, 0);
    let params = al_at(rec, 1);
    let allow_big = al_at(rec, 2);
    let orig_body = al_at(rec, 3);
    let opt_body = al_at(rec, 4);
    let body_certs = al_at(rec, 5);
    let chg = al_at(rec, 6);
    let ok = al_at(rec, 7);
    let psh = al_at(rec, 8);
    let piv = al_at(rec, 9);
    if (chg.is_none() ||
        ok.is_none() ||
        (!(al_truthy(xao_list_len_eq_fast(orig_body, 1)))) ||
        (!(al_truthy(xao_list_len_eq_fast(opt_body, 1)))) ||
        (!(al_truthy(xao_list_len_eq_fast(body_certs, 1))))) {
        ("", seen_thms)
    } else {
        let (pok, binders, vmap, pmap) = xao_build_param_cert_envs(params, allow_big, HashMap::new(), None, HashMap::new(), HashMap::new());
        if pok.is_none() {
            ("", seen_thms)
        } else {
            let e_orig = head(orig_body);
            let e_opt = head(opt_body);
            let pc = head(body_certs);
            if ((e_orig == e_opt) || (!(al_truthy(xao_cert_pcert_ok_p(e_orig, e_opt, pc, vmap, psh, bmap))))) {
                ("", seen_thms)
            } else {
                let base_thm = concat("opt_", xao_lean_ident(fname), "_sound");
                let tname = xao_pick_unique_thm_name_loop(base_thm, 0, seen_thms);
                let bstr = (if binders.is_none() { "" } else { concat(" ", xao_join(binders, " ")) });
                (xao_emit_defun_cert_body(tname, bstr, e_orig, e_opt, pc, vmap, pmap, psh, piv, law_map), map_put(seen_thms, tname, true))
            }
        }
    }
}

/// Emit Lean 4 soundness theorems for all certified defun records in a program.
pub fn xao_emit_defun_certs_loop(crecs: Vec<Vec<Val>>, law_map: XaoLawMap, bmap: XaoSymSet, seen_thms: XaoStrSet, acc: XaoStrList) -> String {
    if crecs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (txt, seen2) = xao_emit_defun_cert(head(crecs), law_map, bmap, seen_thms);
        xao_emit_defun_certs_loop(tail(crecs), law_map, bmap, seen2, (if (txt.len() == 0) { acc } else { cons(txt, acc) }))
    }
}

/// Format a list of strings as a Lean 4 list literal for the usedLaws / usedSteps manifest.
pub fn xao_lean_str_list(xs: XaoStrList, acc: XaoStrList) -> String {
    if xs.is_none() {
        concat("[", xao_join(reverse(acc), ", "), "]")
    } else {
        xao_lean_str_list(tail(xs), cons(xao_lean_str(head(xs)), acc))
    }
}

/// Assemble the full AlienOptCert Lean 4 certificate file with manifest decide-theorems and per-defun proofs.
pub fn xao_emit_lean_proof_text_core(crecs: Val, laws: Val) -> Val {
    let law_map = xao_build_law_map(laws);
    let bmap = xao_builtin_law_names_map();
    let (used_laws, used_steps) = xao_collect_crecs_rules(crecs, None, None);
    let init_seen = map_put(map_put(HashMap::new(), "opt_cert_laws_certified", true), "opt_cert_steps_certified", true);
    let thms_txt = xao_emit_defun_certs_loop(crecs, law_map, bmap, init_seen, None);
    bytes_concat(
        vec![
            "-- Mechanically generated proof-carrying optimization certificate by alien-opt\n",
            "-- Kernel-checked in Lean 4 against AlienOptRules (complete proof, Init only).\n",
            "import alien_opt_rules\n",
            "open AlienOptRules\n\n",
            "set_option linter.unusedVariables false\n\n",
            "namespace AlienOptCert\n\n",
            "def usedLaws : List String :=\n",
            "  ",
            xao_lean_str_list(used_laws, None),
            "\n\n",
            "def usedSteps : List String :=\n",
            "  ",
            xao_lean_str_list(used_steps, None),
            "\n\n",
            "theorem opt_cert_laws_certified : allLawsCertified usedLaws = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_laws_certified\n\n",
            "theorem opt_cert_steps_certified : allStepsCertified usedSteps = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_steps_certified\n\n",
            thms_txt,
            "end AlienOptCert\n"
        ]
    )
}

/// Generate the complete Lean 4 optimization certificate inside a temporary allocation arena.
pub fn xao_emit_lean_proof_text(crecs: Val, laws: Val) -> Val {
    xao_emit_lean_proof_text_core(crecs, laws)
}

/// Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
// !caps: !io
pub fn xao_st_report(name: Val, ok: Val, detail: Val) -> Val {
    print(concat((if al_truthy(ok) { "[PASS] " } else { "[FAIL] " }), name, (if (detail.len() == 0) { "" } else { concat(" -- ", detail) })));
    ok
}

/// Self-test assertion verifying an expression optimizes to expected output with a verified proof.
// !caps: !io
pub fn xao_st_check_opt(name: Val, expr: Val, expected: Val, laws: Val) -> Val {
    let (opt, steps, ok) = xao_optimize_expr(expr, laws, 4, 250);
    let pass = (if al_truthy(ok) { (opt == expected) } else { None });
    xao_st_report(name, pass, concat(format_sexp(expr), " => ", format_sexp(opt), " (expected ", format_sexp(expected), ", steps=", xao_proper_list_len(steps).to_string(), ", verified=", (if al_truthy(ok) { "t" } else { "nil" }), ")"))
}

/// Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
// !caps: (!io !fs !try)
pub fn xao_st_test_custom_laws(base_laws: Val, tmp_dir: Val) -> Val {
    let lpath = xao_path_join(tmp_dir, "custom-laws.aln");
    let lsrc = concat("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n", "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n", "(law comb-zero (x) (comb x zero) x)\n");
    write_file(lpath, lsrc);
    let lres = xao_load_laws_file(lpath);
    if head(lres).is_none() {
        xao_st_report("custom-laws-load", None, tail(lres))
    } else {
        let merged = xao_append_fast(base_laws, tail(lres));
        let ok1 = xao_st_check_opt("custom-law-dir", vec![
            sym("let"),
            vec![vec![sym("n"), 5]],
            vec![sym("+"), vec![sym("sq"), sym("n")], vec![sym("sq"), sym("n")]]
        ], vec![sym("let"), vec![vec![sym("n"), 5]], vec![sym("fxshl"), vec![sym("sq"), sym("n")], 1]], merged);
        let ok2 = xao_st_check_opt("custom-law-bidi", vec![sym("comb"), vec![sym("comb"), sym("a"), sym("zero")], sym("b")], vec![sym("comb"), sym("a"), sym("b")], merged);
        let sh_res = xao_parse_law_forms(vec![vec![sym("law"), sym("add-zero-r"), vec![sym("x")], vec![sym("+"), sym("x"), 0], 999]]);
        let cf_res = xao_parse_law_forms(vec![vec![sym("law"), sym("const-fold"), vec![sym("x")], vec![sym("+"), sym("x"), 0], 999]]);
        let ok3 = xao_st_report("custom-law-builtin-collision-rejected", (head(sh_res).is_none() && head(cf_res).is_none()), "rejected custom laws colliding with add-zero-r / const-fold");
        (if al_truthy(ok1) { (if al_truthy(ok2) { ok3 } else { None }) } else { None })
    }
}

/// Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
// !caps: !io
pub fn xao_st_test_tampered(laws: Val) -> Val {
    let r1 = xao_verify_rewrite(vec![sym("+"), sym("a"), 0], sym("b"), vec![vec![vec![sym("+"), sym("a"), 0], sym("b"), sym("add-zero-r"), sym("fwd")]], laws);
    let r2 = xao_verify_rewrite(sym("a"), vec![sym("+"), sym("a"), 0], vec![vec![sym("a"), vec![sym("+"), sym("a"), 0], sym("add-zero-r"), sym("bwd")]], laws);
    let r3 = xao_verify_rewrite(vec![sym("*"), vec![sym("print"), 1], 0], 0, vec![vec![vec![sym("*"), vec![sym("print"), 1], 0], 0, sym("mul-zero-r"), sym("fwd")]], laws);
    let r4 = xao_verify_rewrite(vec![sym("+"), 2, 3], 6, vec![vec![vec![sym("+"), 2, 3], 6, sym("const-fold"), sym("fwd")]], laws);
    let r5 = xao_verify_rewrite(vec![sym("+"), vec![sym("+"), sym("a"), 0], 0], sym("a"), vec![vec![vec![sym("+"), sym("a"), 0], sym("a"), sym("add-zero-r"), sym("fwd")]], laws);
    let pass = (r1.is_none() && (r2.is_none() && (r3.is_none() && (r4.is_none() && r5.is_none()))));
    xao_st_report("tampered-proof-rejection", pass, if al_truthy(pass) {
        "all 5 tampered proofs rejected"
    } else {
        "FAILURE: a tampered proof was accepted!"
    })
}

/// Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
// !caps: (!fs-ro !exec)
pub fn xao_resolve_compiler() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "");
    let path = nth(1, ex);
    let sib = if ((head(ex) == 0) && (path.len() > 0) && (al_at(path, 0) == 47)) {
        xao_path_join(xao_dirname(path), "alien-compiler")
    } else {
        None
    };
    if ((!sib.is_none()) && al_truthy(xao_executable_p(sib))) {
        sib
    } else if al_truthy(xao_executable_p("build/alien-compiler")) {
        "build/alien-compiler"
    } else {
        None
    }
}

/// Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
// !caps: (!io !fs !exec)
pub fn xao_st_e2e_parity(laws: Val, tmp_dir: Val) -> Val {
    let comp = xao_resolve_compiler();
    if comp.is_none() {
        xao_st_report("e2e-compile-parity", None, "alien-compiler binary not found")
    } else {
        let orig_src_p = xao_path_join(tmp_dir, "original.aln");
        let opt_src_p = xao_path_join(tmp_dir, "optimized.aln");
        let orig_bin_p = xao_path_join(tmp_dir, "original.elf");
        let opt_bin_p = xao_path_join(tmp_dir, "optimized.elf");
        let prog_txt = concat("(defun calc (a b c)\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n\n", "(defun list-id (x y z)\n", "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n", "(defun keep-effect (x) !io\n", "  (progn (* (print x) 0) (fx* x 4)))\n\n", "(defun bigint-id-run ()\n", "  (let ((x 1152921504606846976))\n", "    (eq x (+ x 0))))\n\n", "(defun main () !io\n", "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n");
        let pres = xao_parse_lisp(prog_txt);
        if head(pres).is_none() {
            xao_st_report("e2e-compile-parity", None, tail(pres))
        } else {
            let (oforms, dcnt, rcnt, vcnt, onodes, nnodes) = xao_optimize_program(tail(pres), laws, 4, 250);
            let opt_txt = format_program(oforms);
            write_file(orig_src_p, prog_txt);
            write_file(opt_src_p, opt_txt);
            let c1 = sys_exec(
                vec![
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    orig_src_p,
                    "--out-elf",
                    orig_bin_p
                ],
                ""
            );
            let c2 = sys_exec(
                vec![
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    opt_src_p,
                    "--out-elf",
                    opt_bin_p
                ],
                ""
            );
            let rc1 = nth(0, c1);
            let rc2 = nth(0, c2);
            if ((!(rc1 == 0)) || (!(rc2 == 0))) {
                xao_st_report("e2e-compile-parity", None, concat("compile failed rc1=", rc1.to_string(), " rc2=", rc2.to_string()))
            } else {
                let r1 = sys_exec(vec![orig_bin_p, "--call", "main"], "");
                let r2 = sys_exec(vec![opt_bin_p, "--call", "main"], "");
                let big1 = sys_exec(vec![orig_bin_p, "--call", "bigint-id-run"], "");
                let big2 = sys_exec(vec![opt_bin_p, "--call", "bigint-id-run"], "");
                let rrc1 = nth(0, r1);
                let rrc2 = nth(0, r2);
                let out1 = nth(1, r1);
                let out2 = nth(1, r2);
                let pass = (
                    (rrc1 == 0) &&
                    (
                        (rrc2 == 0) &&
                        (
                            (out1 == out2) &&
                            (
                                (head(big1) == 0) &&
                                (
                                    (head(big2) == 0) &&
                                    (
                                        (nth(1, big1) == "nil\n") &&
                                        ((big1 == big2) && ((rcnt == 2) && ((vcnt == 2) && (nnodes < onodes))))
                                    )
                                )
                            )
                        )
                    )
                );
                xao_st_report("e2e-compile-parity", pass, concat("defuns=", dcnt.to_string(), " rewritten=", rcnt.to_string(), " verified=", vcnt.to_string(), " nodes=", onodes.to_string(), "->", nnodes.to_string(), " parity=", (if (out1 == out2) { "EXACT" } else { "MISMATCH" })))
            }
        }
    }
}

/// Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
// !caps: !io
pub fn xao_st_check_prog(name: Val, src: Val, expected_forms: Val, laws: Val) -> Val {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, dcnt, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let pass = ((oforms == expected_forms) && (rcnt == vcnt));
        xao_st_report(name, pass, concat(format_program(oforms), " (expected ", format_program(expected_forms), ")"))
    }
}

/// Self-test assertion checking whole-program optimization and print-back text formatting.
// !caps: !io
pub fn xao_st_check_text(name: Val, src: Val, expected_text: Val, laws: Val) -> Val {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, dcnt, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let out = xao_format_out(oforms);
        let pass = ((out == expected_text) && (rcnt == vcnt));
        xao_st_report(name, pass, concat(out, " (expected ", expected_text, ")"))
    }
}

/// f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
/// 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
// !caps: !io
pub fn xao_st_test_float_literals(laws: Val) -> Val {
    let f1 = xao_st_check_text("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n", laws);
    let f2 = xao_st_check_text("float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n", laws);
    let f3 = xao_st_check_text("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n", laws);
    let f4 = xao_st_check_text("float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n", laws);
    let f5 = xao_st_check_text("float-var-laws-kept", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n", laws);
    let f6 = xao_st_check_text("float-signed-zero-distinct", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n", laws);
    let f7 = xao_st_check_text("float-quoted-signed-zero", "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))", "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n", laws);
    let f8 = xao_st_check_text("float-if-same-and-int-fold", "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))", "(def f (c) (list 1.5 5))\n", laws);
    if al_truthy(f1) {
        if al_truthy(f2) {
            if al_truthy(f3) {
                if al_truthy(f4) {
                    if al_truthy(f5) {
                        (if al_truthy(f6) { (if al_truthy(f7) { f8 } else { None }) } else { None })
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

/// Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
// !caps: !io
pub fn xao_st_test_soundness(laws: Val) -> Val {
    xao_all_pass(xao_st_kept("unsound-not-not-kept", vec![sym("not"), vec![sym("not"), sym("x")]], laws), xao_st_kept("unsound-and-x-t-kept", vec![sym("and"), sym("x"), true], laws), xao_st_kept("unsound-or-x-nil-kept", vec![sym("or"), sym("x"), None], laws), xao_st_kept("untyped-mul-zero-kept", vec![sym("*"), sym("x"), 0], laws), xao_st_kept("untyped-sub-self-kept", vec![sym("-"), sym("x"), sym("x")], laws), xao_st_kept("untyped-add-zero-kept", vec![sym("+"), sym("x"), 0], laws), xao_st_kept("untyped-mul-one-kept", vec![sym("*"), sym("x"), 1], laws), xao_st_kept("untyped-cancel-kept", vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")], laws), xao_st_kept("partial-vec-ref-if-same", vec![sym("if"), sym("c"), vec![sym("vec-ref"), sym("v"), 0], vec![sym("vec-ref"), sym("v"), 0]], laws), xao_st_kept("shadow-op-let", vec![
        sym("let"),
        vec![vec![sym("fx*"), vec![sym("lambda"), vec![sym("a"), sym("b")], vec![sym("+"), sym("a"), sym("b")]]]],
        vec![sym("fx*"), sym("x"), 8]
    ], laws), xao_st_kept("shadow-rhs-op-let", vec![
        sym("let"),
        vec![vec![sym("fxshl"), vec![sym("lambda"), vec![sym("a"), sym("b")], 0]]],
        vec![sym("fx*"), sym("x"), 8]
    ], laws), xao_st_check_prog("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))", vec![
        vec![
            sym("def"),
            sym("f1"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("requires"), vec![sym(">="), sym("x"), 0]],
            0
        ],
        vec![sym("def-"), sym("f2"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
    ], laws), {
        let (opt, _st, ok) = xao_optimize_expr(vec![sym("fx*"), sym("x"), 8], laws, 0, 0);
        xao_st_report("zero-cap-cutoff-safe", (if al_truthy(ok) { (opt == vec![sym("fx*"), sym("x"), 8]) } else { None }), "cutoff preserved expr")
    }, xao_st_kept("untyped-rev-rev-kept", vec![sym("reverse"), vec![sym("reverse"), sym("x")]], laws), xao_st_kept("untyped-append-nil-r-kept", vec![sym("append"), sym("x"), None], laws), xao_st_kept("improper-list-rev-rev-kept", vec![sym("reverse"), vec![sym("reverse"), vec![sym("quote"), cons(1, 2)]]], laws), xao_st_kept("improper-list-append-nil-r-kept", vec![sym("append"), vec![sym("quote"), cons(1, 2)], None], laws), xao_st_kept("proper-list-rev-rev-keeps-copy", vec![sym("reverse"), vec![sym("reverse"), vec![sym("list"), sym("a"), sym("b")]]], laws), xao_st_kept("proper-list-append-keeps-copy", vec![sym("append"), vec![sym("cons"), sym("a"), None], None], laws), xao_st_check_prog("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("a"), sym("b")],
            vec![
                sym("let"),
                vec![vec![sym("xs"), vec![sym("list"), sym("a"), sym("b")]]],
                vec![
                    sym("list"),
                    vec![sym("eq"), sym("xs"), vec![sym("append"), sym("xs"), None]],
                    vec![sym("eq"), sym("xs"), vec![sym("reverse"), vec![sym("reverse"), sym("xs")]]]
                ]
            ]
        ]
    ], laws), xao_st_kept("trapping-cond-if-same-kept", vec![sym("if"), vec![sym("car"), 42], 1, 1], laws), xao_st_kept("trapping-cdr-car-cons-kept", vec![sym("car"), vec![sym("cons"), 1, vec![sym("car"), 42]]], laws), xao_st_kept("trapping-car-cdr-cons-kept", vec![sym("cdr"), vec![sym("cons"), vec![sym("car"), 42], 1]], laws), xao_st_kept("impure-fxadd-assoc-kept", vec![sym("fx+"), vec![sym("fx+"), sym("a"), sym("b")], vec![sym("print"), 1]], laws), xao_st_check_prog("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            vec![sym("fx*"), vec![sym("+"), sym("x"), sym("y")], 0]
        ]
    ], laws), xao_st_check_prog("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")], vec![sym("c"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx*"), sym("a"), vec![sym("fx+"), sym("b"), sym("c")]]
        ]
    ], laws), xao_st_check_prog("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("bind"),
                vec![sym("x"), sym("y")],
                vec![sym("values"), "a", 1],
                vec![sym("fx+"), sym("x"), 0]
            ]
        ]
    ], laws), xao_st_check_prog("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("bind"), vec![sym("a"), sym("b")], vec![sym("values"), 1, 2], sym("x")]
        ]
    ], laws), xao_st_check_prog("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")], vec![sym("p"), sym("any")]],
            vec![
                sym("match"),
                sym("p"),
                vec![vec![sym("cons"), sym("x"), sym("y")], vec![sym("fx+"), sym("x"), 0]],
                vec![sym("_"), 0]
            ]
        ]
    ], laws), xao_st_check_prog("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            vec![sym("let"), vec![vec![sym("x"), "str"]], vec![sym("fx+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("!actors"),
            vec![sym("recv-match"), vec![sym("x"), vec![sym("fx+"), sym("x"), 0]]]
        ]
    ], laws), xao_all_pass(xao_st_check_prog("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("a"), sym("i64")]],
            vec![
                sym("let"),
                vec![vec![sym("y"), vec![sym("fx+"), sym("a"), 1, 2]]],
                vec![sym("fx*"), sym("y"), 0]
            ]
        ]
    ], laws), xao_st_check_prog("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("a"), sym("i64")]],
            vec![sym("let"), vec![vec![sym("y"), vec![sym("fx+"), sym("a"), 1]]], 0]
        ]
    ], laws)), xao_st_check_prog("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", vec![
        vec![sym("data"), sym("foo"), vec![sym("car"), vec![sym("x"), sym("i64")]]],
        vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
    ], laws), xao_st_check_prog("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("let*"), vec![vec![sym("a"), sym("x")], vec![sym("b"), sym("a")]], sym("b")]
        ]
    ], laws), xao_st_check_prog("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("xs"), sym("list")]],
            vec![sym("reverse"), vec![sym("reverse"), sym("xs")]]
        ]
    ], laws), xao_st_check_prog("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", vec![vec![sym("def"), sym("f"), vec![vec![sym("xs"), sym("list")]], vec![sym("append"), sym("xs"), None]]], laws), xao_st_check_prog("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (fx* x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("let"), vec![vec![vec![sym("x"), sym("i64")], "boom"]], vec![sym("fx*"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("let*"), vec![vec![vec![sym("x"), sym("i64")], "boom"]], vec![sym("fx+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (fx* x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], vec![sym("fx*"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            vec![sym("funcall"), vec![sym("lambda"), vec![sym("x")], vec![sym("fx+"), sym("x"), 0]], "s"]
        ]
    ], laws), xao_st_check_prog("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![sym("let*"), vec![vec![sym("x"), 1], vec![sym("x"), "s"]], vec![sym("fx+"), sym("x"), 0]]
        ]
    ], laws), {
        let t1 = xao_verify_rewrite(vec![sym("fx+"), vec![sym("fx/"), 1, 0], vec![sym("car"), 5]], vec![sym("fx+"), vec![sym("car"), 5], vec![sym("fx/"), 1, 0]], vec![
            vec![
                vec![sym("fx+"), vec![sym("fx/"), 1, 0], vec![sym("car"), 5]],
                vec![sym("fx+"), vec![sym("car"), 5], vec![sym("fx/"), 1, 0]],
                sym("fxadd-comm"),
                sym("fwd")
            ]
        ], laws);
        let t2 = xao_verify_rewrite(vec![sym("+"), vec![sym("len"), 5], vec![sym("car"), 5]], vec![sym("+"), vec![sym("car"), 5], vec![sym("len"), 5]], vec![
            vec![
                vec![sym("+"), vec![sym("len"), 5], vec![sym("car"), 5]],
                vec![sym("+"), vec![sym("car"), 5], vec![sym("len"), 5]],
                sym("add-comm"),
                sym("fwd")
            ]
        ], laws);
        let ok = (t1.is_none() && t2.is_none());
        xao_st_report("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands")
    }, xao_st_check_prog("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))", vec![
        vec![sym("defstruct"), sym("pair2"), vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
        vec![
            sym("def"),
            sym("mk"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            sym("pair2"),
            vec![sym("make-pair2"), vec![sym("fx+"), sym("x"), 0], vec![sym("fx*"), sym("y"), 0]]
        ]
    ], laws), xao_st_check_prog("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (fx+ y 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("x")],
            vec![sym("let"), vec![vec![sym("y"), vec![sym("len"), sym("x"), 1]]], vec![sym("fx+"), sym("y"), 0]]
        ]
    ], laws), {
        let imp_let = cons(sym("let"), cons(cons(vec![sym("x"), vec![sym("print"), 1]], sym("bad")), vec![1]));
        xao_st_report("improper-let-impure", xao_pure_expr_p(imp_let).is_none(), "improper let rejected as impure")
    }, xao_st_check_prog("match-pattern-preserved", "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("p")],
            vec![
                sym("match"),
                sym("p"),
                vec![vec![sym("cons"), vec![sym("fx+"), 1, 0], sym("y")], 5],
                vec![sym("_"), 0]
            ]
        ]
    ], laws), {
        let sh = xao_collect_top_shadow(vec![vec![sym("defstruct"), sym("mybox"), vec![sym("val"), sym("i64")]]], HashMap::new());
        let ok = (
            sh.contains_key(sym("mybox")) &&
            (
                sh.contains_key(sym("make-mybox")) &&
                (
                    sh.contains_key(sym("mybox-p")) &&
                    (sh.contains_key(sym("mybox-val")) && sh.contains_key(sym("mybox-with-val")))
                )
            )
        );
        xao_st_report("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed")
    }, xao_st_check_prog("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", vec![vec![sym("def"), sym("f"), vec![true], vec![sym("if"), true, 1, 2]]], laws), xao_st_check_prog("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", vec![vec![sym("def"), sym("f"), vec![None], vec![sym("append"), None, vec![sym("list"), 1]]]], laws))
}

/// t1: macro-call guard, custom-law honesty
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_macro_guard_and_laws(laws: Val) -> Val {
    let src1 = concat("(defmacro nm (x) (if (pairp x) (len x) -1))", "(defmacro qq (x) (quasiquote (quote (unquote x))))", "(def f ((x int)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))", "(def g ((x int)) (fx+ x 0))");
    let exp1 = vec![
        vec![
            sym("defmacro"),
            sym("nm"),
            vec![sym("x")],
            vec![sym("if"), vec![sym("pairp"), sym("x")], vec![sym("len"), sym("x")], -1]
        ],
        vec![
            sym("defmacro"),
            sym("qq"),
            vec![sym("x")],
            vec![sym("quasiquote"), vec![sym("quote"), vec![sym("unquote"), sym("x")]]]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![
                sym("list"),
                vec![sym("nm"), vec![sym("fx+"), 1, 2]],
                vec![sym("qq"), vec![sym("fx+"), sym("x"), 0]],
                vec![sym("fx+"), sym("x"), 0]
            ]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("int")]], sym("x")]
    ];
    let p1 = xao_parse_lisp(src1);
    let r1 = if head(p1).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p1), laws, 4, 250, None, ".");
            (of == exp1)
        }
    };
    let a1 = xao_st_report("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim");
    let src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))";
    let exp2 = vec![
        vec![sym("import"), sym("nosuchmod")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("mystery"), vec![sym("fx+"), 1, 2]]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("int")]], vec![sym("fx+"), sym("x"), 0]]
    ];
    let p2 = xao_parse_lisp(src2);
    let r2 = if head(p2).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p2), laws, 4, 250, None, ".");
            ((of == exp2) && ((al_at(sv, 1) == 0) && ((al_at(sv, 2) == 0) && cr.is_none())))
        }
    };
    let a2 = xao_st_report("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)");
    let bad = xao_parse_law_forms(vec![vec![sym("law"), sym("bad-inc"), vec![sym("x")], vec![sym("+"), sym("x"), 1], sym("x")]]);
    let a3 = xao_st_report("custom-law-differential-reject", head(bad).is_none(), "(law bad (x) (+ x 1) x) rejected");
    let good = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("dsq-t1"),
            vec![sym("x")],
            vec![sym("+"), vec![sym("*"), sym("x"), 2], vec![sym("*"), sym("x"), 2]],
            vec![sym("*"), sym("x"), 4]
        ]
    ]);
    let r4 = if head(good).is_none() {
        None
    } else {
        {
            let p4 = xao_parse_lisp("(def f ((x int)) -> int (+ (* x 2) (* x 2)))");
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p4), xao_append_fast(laws, tail(good)), 4, 250, None, ".");
            ((al_at(sv, 1) == 1) && ((al_at(sv, 2) == 0) && (al_at(sv, 5) == 1)))
        }
    };
    let a4 = xao_st_report("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1");
    let src5 = concat("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))", "(gen dm)", "(def f ((x int)) (dm (+ x 0)))", "(def g ((x int)) (+ x 0))");
    let exp5 = vec![
        vec![
            sym("defmacro"),
            sym("gen"),
            vec![sym("name")],
            vec![
                sym("quasiquote"),
                vec![
                    sym("defmacro"),
                    vec![sym("unquote"), sym("name")],
                    vec![sym("x")],
                    vec![sym("quasiquote"), vec![sym("quote"), vec![sym("unquote"), sym("x")]]]
                ]
            ]
        ],
        vec![sym("gen"), sym("dm")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("dm"), vec![sym("+"), sym("x"), 0]]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("int")]], vec![sym("+"), sym("x"), 0]]
    ];
    let p5 = xao_parse_lisp(src5);
    let r5 = if head(p5).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p5), laws, 4, 250, true, ".");
            (
                (of == exp5) &&
                ((al_at(sv, 0) == 2) && ((al_at(sv, 1) == 0) && ((al_at(sv, 2) == 0) && cr.is_none())))
            )
        }
    };
    let a5 = xao_st_report("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call fails closed: every def kept, no Lean records");
    let bigl = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("bigonly"),
            vec![sym("x")],
            vec![sym("fxand"), vec![sym("*"), sym("x"), sym("x")], 1024],
            0
        ]
    ]);
    let a6 = xao_st_report("custom-law-big-values-rejected", head(bigl).is_none(), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)");
    let fxw = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("fxwrap"),
            vec![sym("x")],
            vec![sym("fx*"), sym("x"), sym("x")],
            vec![sym("*"), sym("x"), sym("x")]
        ]
    ]);
    let a7 = xao_st_report("custom-law-fx-wrap-semantics", head(fxw).is_none(), "fx* wraps at 61 bits, * does not");
    let okl = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("fxcomm2"),
            vec![sym("x"), sym("y")],
            vec![sym("fx*"), sym("x"), sym("y")],
            vec![sym("fx*"), sym("y"), sym("x")]
        ],
        vec![
            sym("law"),
            sym("adist"),
            vec![sym("x"), sym("y"), sym("z")],
            vec![sym("*"), sym("x"), vec![sym("+"), sym("y"), sym("z")]],
            vec![sym("+"), vec![sym("*"), sym("x"), sym("y")], vec![sym("*"), sym("x"), sym("z")]]
        ]
    ]);
    let a8 = xao_st_report("custom-law-valid-accepted", (!head(okl).is_none()), "valid fx/generic laws accepted");
    let lenl = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("lenlaw"),
            vec![sym("x")],
            vec![sym("len"), sym("x")],
            vec![sym("len"), sym("x")]
        ]
    ]);
    let a9 = xao_st_report("custom-law-unsupported-op-noted", ((!head(lenl).is_none()) && (xao_ls_unsupported(xao_law_lhs(head(tail(lenl)))) == "len")), "laws with unevaluable operators are reported as unchecked");
    if al_truthy(a1) {
        if al_truthy(a2) {
            if al_truthy(a3) {
                if al_truthy(a4) {
                    if al_truthy(a5) {
                        if al_truthy(a6) {
                            if al_truthy(a7) {
                                if al_truthy(a8) {
                                    if al_truthy(a9) {
                                        xao_st_check_prog("quasiquote-template-kept", "(def f ((x int)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))", vec![
                                            vec![
                                                sym("def"),
                                                sym("f"),
                                                vec![vec![sym("x"), sym("int")]],
                                                vec![
                                                    sym("list"),
                                                    vec![
                                                        sym("quasiquote"),
                                                        vec![sym("a"), vec![sym("unquote"), vec![sym("fx+"), sym("x"), 0]], vec![sym("fx+"), 1, 2]]
                                                    ],
                                                    sym("x")
                                                ]
                                            ]
                                        ], laws)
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

/// Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
// local
fn xao_st_extraction_cost_overflow() -> bool {
    let max_cost = 1152921504606846975;
    let args = vec![0, 0];
    let slots: Vec<i64> = vec![-1; (4) as usize]; // !unique
    let slots_2: Vec<i64> = map_put(slots, 0, max_cost); // !unique
    let sparse: XaoUniqSparseCosts = map_put(HashMap::new(), 0, cons(max_cost, 0));
    let d = xao_cost_relax_all(None, None, None, 1, 1, args, 10, HashMap::new(), slots_2, HashMap::new(), HashMap::new(), HashMap::new(), None, 1);
    let s = xao_cost_relax_sparse(None, None, None, 1, 1, args, 10, HashMap::new(), sparse, HashMap::new(), HashMap::new(), HashMap::new(), None, 1);
    ((xao_cost_best_nid(d, 1) == -1) && (!s.contains_key(1)))
}

/// Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
// !caps: !io
pub fn xao_st_test_emit_lean_proof(laws: Val) -> Val {
    let src = concat("(def calc ((a i64) (b i64) (c i64)) -> i64\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n", "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def app-id ((x i64)) -> i64 (fx- x x))\n", "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n", "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n");
    let pres = xao_parse_lisp(src);
    let cond_src = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n";
    let pres_cond = xao_parse_lisp(cond_src);
    if (head(pres).is_none() || head(pres_cond).is_none()) {
        xao_st_report("emit-lean-proof-cert", None, "parse failed")
    } else {
        let (_oforms, sv, crecs) = xao_optimize_program_cert(tail(pres), laws, 4, 250);
        let (oforms_c, sv_c, _crecs_c) = xao_optimize_program_cert(tail(pres_cond), laws, 4, 250);
        let (_oforms_nc, _dc_nc, rcnt_nc, _vc_nc, _on_nc, _nn_nc) = xao_optimize_program(tail(pres_cond), laws, 4, 250);
        let rcnt = al_at(sv, 1);
        let vcnt = al_at(sv, 2);
        let lean_txt = xao_emit_lean_proof_text(crecs, laws);
        let has_imp = xao_str_contains_p(lean_txt, "import alien_opt_rules");
        let has_ns = xao_str_contains_p(lean_txt, "namespace AlienOptCert");
        let has_man = xao_str_contains_p(lean_txt, "theorem opt_cert_laws_certified");
        let has_calc = xao_str_contains_p(lean_txt, "theorem opt_calc_v_sound");
        let has_dead = xao_str_contains_p(lean_txt, "theorem opt_dead_br_sound");
        let has_app = xao_str_contains_p(lean_txt, "theorem opt_app_id_sound");
        let has_slet = if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_strict_let_sound (p_x : OptVal)")) {
            if al_truthy(xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)")) {
                xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
            } else {
                None
            }
        } else {
            None
        };
        let has_hy = xao_str_contains_p(lean_txt, "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)");
        let has_ax = xao_str_contains_p(lean_txt, "#print axioms opt_calc_v_sound");
        let no_sorry = (
            (!(al_truthy(xao_str_contains_p(lean_txt, "sorry")))) &&
            (
                (!(al_truthy(xao_str_contains_p(lean_txt, "admit")))) &&
                (!(al_truthy(xao_str_contains_p(lean_txt, "axiom "))))
            )
        );
        let cond_reverted = (
            (oforms_c == tail(pres_cond)) &&
            ((al_at(sv_c, 1) == 0) && ((al_at(sv_c, 2) == 0) && (rcnt_nc == 1)))
        );
        let pass = if (rcnt == 5) {
            if (vcnt == 5) {
                if al_truthy(has_imp) {
                    if al_truthy(has_ns) {
                        if al_truthy(has_man) {
                            if al_truthy(has_calc) {
                                if al_truthy(has_dead) {
                                    if al_truthy(has_app) {
                                        if al_truthy(has_slet) {
                                            if al_truthy(has_hy) {
                                                if al_truthy(has_ax) {
                                                    if al_truthy(no_sorry) {
                                                        (if al_truthy(cond_reverted) { xao_st_extraction_cost_overflow() } else { None })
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
        xao_st_report("emit-lean-proof-cert", pass, if al_truthy(pass) {
            concat("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, ", lean_txt.len().to_string(), " B)")
        } else {
            "FAILED Lean 4 certificate generation checks"
        })
    }
}

/// Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
// !caps: !io
pub fn xao_st_test_sprint234(laws: Val) -> Val {
    let vec_ops_ok = if al_truthy(xao_pure_op_p(sym("f32-vec-make"))) {
        if al_truthy(xao_pure_op_p(sym("f32-vec-from-list"))) {
            if al_truthy(xao_pure_op_p(sym("f32-vecp"))) {
                if al_truthy(xao_pure_op_p(sym("f32-vec-len"))) {
                    if al_truthy(xao_pure_op_p(sym("f32-vec-ref"))) {
                        if al_truthy(xao_pure_op_p(sym("f32-vec-set"))) {
                            if al_truthy(xao_pure_op_p(sym("f32-vec-dot"))) {
                                if al_truthy(xao_pure_op_p(sym("f32-vec-add"))) {
                                    if al_truthy(xao_pure_op_p(sym("f32-vec-scale"))) {
                                        if al_truthy(xao_pure_op_p(sym("f32-vec-sum"))) {
                                            if al_truthy(xao_pure_op_p(sym("i32-vec-make"))) {
                                                if al_truthy(xao_pure_op_p(sym("i32-vec-from-list"))) {
                                                    if al_truthy(xao_pure_op_p(sym("i32-vecp"))) {
                                                        if al_truthy(xao_pure_op_p(sym("i32-vec-len"))) {
                                                            if al_truthy(xao_pure_op_p(sym("i32-vec-ref"))) {
                                                                if al_truthy(xao_pure_op_p(sym("i32-vec-set"))) {
                                                                    if al_truthy(xao_pure_op_p(sym("i32-vec-add"))) {
                                                                        if al_truthy(xao_pure_op_p(sym("i32-vec-dot"))) {
                                                                            if al_truthy(xao_pure_op_p(sym("i32-vec-sum"))) {
                                                                                if al_truthy(xao_pure_op_p(sym("u8-vec-make"))) {
                                                                                    if al_truthy(xao_pure_op_p(sym("u8-vec-from-list"))) {
                                                                                        if al_truthy(xao_pure_op_p(sym("u8-vecp"))) {
                                                                                            if al_truthy(xao_pure_op_p(sym("u8-vec-len"))) {
                                                                                                if al_truthy(xao_pure_op_p(sym("u8-vec-ref"))) {
                                                                                                    if al_truthy(xao_pure_op_p(sym("u8-vec-set"))) {
                                                                                                        if al_truthy(xao_pure_op_p(sym("u8-vec-find"))) {
                                                                                                            if al_truthy(xao_pure_op_p(sym("u8-vec-sum"))) {
                                                                                                                if al_truthy(xao_pure_expr_p(vec![sym("f32-vec-dot"), sym("a"), sym("b")])) {
                                                                                                                    if al_truthy(xao_pure_expr_p(vec![sym("i32-vec-sum"), sym("v")])) {
                                                                                                                        if al_truthy(xao_pure_expr_p(vec![sym("u8-vec-find"), sym("buf"), 65, 0])) {
                                                                                                                            if al_truthy(xao_pure_expr_p(vec![sym("with-arena"), vec![sym("+"), sym("x"), 0]])) {
                                                                                                                                if (xao_pure_expr_p(vec![sym("with-arena"), vec![sym("print"), 1]])).is_none() {
                                                                                                                                    if (xao_pure_expr_p(vec![sym("recv-match"), vec![sym("_"), 1]])).is_none() {
                                                                                                                                        if (xao_pure_expr_p(vec![sym("module"), sym("m")])).is_none() {
                                                                                                                                            if (xao_pure_expr_p(vec![sym("import"), sym("m")])).is_none() {
                                                                                                                                                if (xao_pure_expr_p(vec![sym("defvar"), sym("g"), 1])).is_none() {
                                                                                                                                                    if (xao_pure_expr_p(vec![sym("setq"), sym("x"), 1])).is_none() {
                                                                                                                                                        if (xao_pure_expr_p(vec![sym("while"), None, 1])).is_none() {
                                                                                                                                                            if al_truthy(xao_valid_cap_spec_p(sym("!dyn"))) {
                                                                                                                                                                if al_truthy(xao_valid_cap_spec_p(vec![sym("!io"), sym("!dyn")])) {
                                                                                                                                                                    (
                                                                                                                                                                        xao_valid_cap_spec_p(sym("!pure")).is_none() &&
                                                                                                                                                                        (xao_valid_cap_spec_p(vec![sym("!pure"), sym("!io")])).is_none()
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
    let t1 = xao_st_report("sp234-27vecs-and-purity", vec_ops_ok, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok");
    let t2 = xao_st_check_opt("sp234-pred-if-same", vec![
        sym("let"),
        vec![vec![sym("c"), 1]],
        vec![sym("if"), sym("c"), vec![sym("f32-vecp"), sym("x")], vec![sym("f32-vecp"), sym("x")]]
    ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("f32-vecp"), sym("x")]], laws);
    let t3 = if al_truthy(xao_st_check_opt("sp234-partial-vec-cond-guarded", vec![sym("if"), vec![sym("f32-vec-ref"), sym("v"), 0], 1, 1], vec![sym("if"), vec![sym("f32-vec-ref"), sym("v"), 0], 1, 1], laws)) {
        if al_truthy(xao_st_check_opt("sp234-partial-vec-carcons-guarded", vec![sym("car"), vec![sym("cons"), 1, vec![sym("f32-vec-ref"), sym("v"), 0]]], vec![sym("car"), vec![sym("cons"), 1, vec![sym("f32-vec-ref"), sym("v"), 0]]], laws)) {
            xao_st_check_opt("sp234-partial-vec-ifsame-opt", vec![
                sym("let"),
                vec![vec![sym("c"), 1]],
                vec![
                    sym("if"),
                    sym("c"),
                    vec![sym("f32-vec-ref"), sym("v"), 0],
                    vec![sym("f32-vec-ref"), sym("v"), 0]
                ]
            ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("f32-vec-ref"), sym("v"), 0]], laws)
        } else {
            None
        }
    } else {
        None
    };
    let t4 = xao_st_check_opt("sp234-arena-recv-zero-guarded", vec![
        sym("list"),
        vec![sym("*"), vec![sym("with-arena"), vec![sym("print"), 1]], 0],
        vec![sym("*"), vec![sym("recv-match"), vec![sym("x"), sym("x")]], 0]
    ], vec![
        sym("list"),
        vec![sym("*"), vec![sym("with-arena"), vec![sym("print"), 1]], 0],
        vec![sym("*"), vec![sym("recv-match"), vec![sym("x"), sym("x")]], 0]
    ], laws);
    let prog_src = concat("(data (Option a) (None) (Some (val a)))\n", "(struct (Box a) (val a))\n", "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (with-arena\n", "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n", "      (fx+ x 0))))\n", "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n", "  (match o\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((Some v) (fx+ v 0))\n", "    (None 0)))\n", "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n", "  (funcall f (fx+ x 0)))\n", "(def recv-opt ((k i64)) -> i64 !actors\n", "  (recv-match\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((:after (fx+ 10 5)) (fx+ k 0))))\n", "(module Geo\n", "  (export norm2 Box make-box)\n", "  (import Extra :only (helper) :as ex)\n", "  (struct (Box a) (val a))\n", "  (def norm2 ((x i64)) -> i64\n", "    (fx+ x 0)))\n");
    let exp_forms = vec![
        vec![
            sym("data"),
            vec![sym("option"), sym("a")],
            vec![sym("none")],
            vec![sym("some"), vec![sym("val"), sym("a")]]
        ],
        vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
        vec![
            sym("def"),
            sym("ref-caps"),
            vec![vec![sym("x"), sym("i64"), vec![sym(">"), sym("x"), 0]], vec![sym("v"), sym("!f32-vec")]],
            sym("->"),
            vec![sym("i64"), vec![sym(">="), sym("result"), 0]],
            vec![sym("!io"), sym("!fs-ro")],
            vec![
                sym("with-arena"),
                vec![
                    sym("let"),
                    vec![vec![vec![sym("tmp"), sym("!i32-vec")], vec![sym("i32-vec-make"), 2, 0]]],
                    sym("x")
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("match-when-opt"),
            vec![vec![sym("o"), vec![sym("option"), sym("i64")]], vec![sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("match"),
                sym("o"),
                vec![vec![sym("some"), sym("v")], sym(":when"), vec![sym(">"), sym("k"), 0], sym("k")],
                vec![vec![sym("some"), sym("v")], vec![sym("fx+"), sym("v"), 0]],
                vec![sym("none"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("dyn-call"),
            vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64")]], vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("!io"), sym("!dyn")],
            vec![sym("funcall"), sym("f"), sym("x")]
        ],
        vec![
            sym("def"),
            sym("recv-opt"),
            vec![vec![sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!actors"),
            vec![
                sym("recv-match"),
                vec![vec![sym("some"), sym("v")], sym(":when"), vec![sym(">"), sym("k"), 0], sym("k")],
                vec![vec![sym(":after"), 15], sym("k")]
            ]
        ],
        vec![
            sym("module"),
            sym("geo"),
            vec![sym("export"), sym("norm2"), sym("box"), sym("make-box")],
            vec![sym("import"), sym("extra"), sym(":only"), vec![sym("helper")], sym(":as"), sym("ex")],
            vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
            vec![sym("def"), sym("norm2"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]
    ];
    let t5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", prog_src, exp_forms, laws);
    let mod_sh_src = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))";
    let mod_sh_exp = vec![
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("f"), sym("car")],
            vec![sym("def"), sym("car"), vec![sym("p")], sym("p")],
            vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
        ]
    ];
    let t6 = xao_st_check_prog("sp234-module-local-shadow", mod_sh_src, mod_sh_exp, laws);
    let imp_sh_src = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))";
    let imp_sh_exp = vec![
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("car")],
            vec![sym("def"), sym("car"), vec![sym("p")], sym("p")]
        ],
        vec![sym("import"), sym("m")],
        vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
    ];
    let t6b = xao_st_check_prog("sp234-import-shadow", imp_sh_src, imp_sh_exp, laws);
    let sh_gen = xao_collect_top_shadow(vec![
        vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
        vec![
            sym("data"),
            vec![sym("opt"), sym("a")],
            vec![sym("n")],
            vec![sym("s"), vec![sym("v"), sym("a")]]
        ],
        vec![sym("module"), sym("q"), vec![sym("def"), sym("h"), vec![sym("x")], sym("x")]]
    ], HashMap::new());
    let sh_ok = (
        sh_gen.contains_key(sym("box")) &&
        (
            sh_gen.contains_key(sym("make-box")) &&
            (
                sh_gen.contains_key(sym("box-val")) &&
                (
                    sh_gen.contains_key(sym("opt")) &&
                    (
                        sh_gen.contains_key(sym("opt-p")) &&
                        (sh_gen.contains_key(sym("s-v")) && sh_gen.contains_key(sym("q/h")))
                    )
                )
            )
        )
    );
    let t7 = xao_st_report("sp234-generic-and-mod-shadow", sh_ok, "generic Box/Opt and module shadows collected");
    let else_src = concat("(data Wrapper (WrapElse (item any)))\n", "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n");
    let else_exp = vec![
        vec![sym("data"), sym("wrapper"), vec![sym("wrapelse"), vec![sym("item"), sym("any")]]],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("else"), sym("i64")]],
            vec![
                sym("match"),
                vec![sym("wrapelse"), "s"],
                vec![vec![sym("wrapelse"), sym("else")], vec![sym("fx*"), sym("else"), 0]],
                vec![sym("else"), sym("else")]
            ]
        ]
    ];
    let t8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", else_src, else_exp, laws);
    if al_truthy(t1) {
        if al_truthy(t2) {
            if al_truthy(t3) {
                if al_truthy(t4) {
                    if al_truthy(t5) {
                        if al_truthy(t6) {
                            (if al_truthy(t6b) { (if al_truthy(t7) { t8 } else { None }) } else { None })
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

/// Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
// !caps: !io
pub fn xao_st_test_parallel_parity(laws: Val) -> Val {
    let top_src = concat("(struct (Pair2 a) (fst a) (snd a))\n", "(def p0 ((x i64)) -> i64 (fx+ x 0))\n", "(def- p1 ((x i64)) -> i64 (fx* x 1))\n", "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def p3 ((x i64)) -> i64 (fx* x 8))\n", "(def p4 ((x i64)) -> i64 (fx- x x))\n", "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n", "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n", "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n", "(module SubMod\n", "  (export m0 m1)\n", "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def m1 ((x i64)) -> i64 (fx* x 4))\n", "  (def m2 ((x i64)) -> i64 (fx- x x))\n", "  (def m3 ((x i64)) -> i64 (fx* x 0))\n", "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n", "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n", "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n", "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n", "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n");
    let mod_src = concat("(module BigMod\n", "  (export b0 b1)\n", "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def b1 ((x i64)) -> i64 (fx* x 1))\n", "  (def b2 ((x i64)) -> i64 (fx* x 8))\n", "  (def b3 ((x i64)) -> i64 (fx- x x))\n", "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n", "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n", "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n", "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n");
    let pres1 = xao_parse_lisp(top_src);
    let pres2 = xao_parse_lisp(mod_src);
    if (head(pres1).is_none() || head(pres2).is_none()) {
        xao_st_report("parallel-pmap-vec-parity", None, "parse failed")
    } else {
        let f1 = tail(pres1);
        let f2 = tail(pres2);
        let imp1 = xao_find_impure_defuns(f1);
        let sh1 = xao_collect_top_shadow(f1, HashMap::new());
        let imp2 = xao_find_impure_defuns(f2);
        let sh2 = xao_collect_top_shadow(f2, HashMap::new());
        let bmap = xao_builtin_law_names_map();
        let (par_of1, par_sv1, par_cr1) = xao_optimize_program_cert(f1, laws, 4, 250);
        let (seq_of1, seq_cnt1, seq_cr1) = xao_opt_program_seq_loop(f1, laws, 4, 250, imp1, sh1, true, bmap, None, None, None, 0, 0, 0);
        let (par_of2, par_sv2, par_cr2) = xao_optimize_program_cert(f2, laws, 4, 250);
        let (seq_of2, seq_cnt2, seq_cr2) = xao_opt_program_seq_loop(f2, laws, 4, 250, imp2, sh2, true, bmap, None, None, None, 0, 0, 0);
        let (par_of3, _dc3, rc3, vc3, on3, nn3) = xao_optimize_program(f1, laws, 4, 250);
        let lean_p1 = xao_emit_lean_proof_text(par_cr1, laws);
        let lean_s1 = xao_emit_lean_proof_text(seq_cr1, laws);
        let lean_p2 = xao_emit_lean_proof_text(par_cr2, laws);
        let lean_s2 = xao_emit_lean_proof_text(seq_cr2, laws);
        let task0 = xao_opt_one_form_task(vec![
            sym("def"),
            sym("t0"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("x"), 0]
        ], laws, 4, 250, None, HashMap::new(), true, bmap);
        let pass = (
            (par_of1 == seq_of1) &&
            (
                (al_at(par_sv1, 0) == al_at(seq_cnt1, 0)) &&
                (
                    (al_at(par_sv1, 1) == al_at(seq_cnt1, 1)) &&
                    (
                        (al_at(par_sv1, 2) == al_at(seq_cnt1, 2)) &&
                        (
                            (lean_p1 == lean_s1) &&
                            (
                                (par_of2 == seq_of2) &&
                                (
                                    (al_at(par_sv2, 0) == al_at(seq_cnt2, 0)) &&
                                    (
                                        (al_at(par_sv2, 1) == al_at(seq_cnt2, 1)) &&
                                        (
                                            (al_at(par_sv2, 2) == al_at(seq_cnt2, 2)) &&
                                            (
                                                (lean_p2 == lean_s2) &&
                                                (
                                                    (al_at(par_sv1, 0) == 17) &&
                                                    (
                                                        (al_at(par_sv1, 1) == 15) &&
                                                        (
                                                            (rc3 == 16) &&
                                                            (
                                                                (vc3 == 16) &&
                                                                ((nn3 < on3) && ((!(par_of3 == par_of1)) && ((al_at(task0, 1) == 1) && (al_at(task0, 2) == 1))))
                                                            )
                                                        )
                                                    )
                                                )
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
        xao_st_report("parallel-pmap-vec-parity", pass, if al_truthy(pass) {
            "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
        } else {
            "FAILED parallel pmap-vec parity"
        })
    }
}

/// Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
/// vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
// !caps: (!io !fs !exec)
pub fn xao_st_test_encoding(laws: Val) -> Val {
    let e1 = xao_st_check_text("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws);
    let e2 = xao_st_check_text("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws);
    let e3 = xao_st_check_text("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws);
    let e4 = xao_st_check_text("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws);
    let e5 = xao_st_check_text("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws);
    let e6 = xao_st_check_text("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws);
    let e7 = xao_st_check_text("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws);
    let e8 = xao_st_check_text("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws);
    let q1 = xao_parse_program("(def f (x) (quote . b))");
    let q2 = xao_parse_program("(def f (x) '(quote . b))");
    let q3 = xao_st_report("quote-improper-clean-error", if head(q1).is_none() {
        (if (tail(q1) == "malformed quote: improper argument list") { head(q2) } else { None })
    } else {
        None
    }, (if head(q1).is_none() { tail(q1) } else { "malformed quote accepted" }));
    let g1 = xao_st_report("self-test-in-dir-guard", (
        xao_self_test_dir_ok_p("/tmp").is_none() &&
        (
            xao_self_test_dir_ok_p("/nonexistent-xyz-dir").is_none() &&
            xao_self_test_dir_ok_p("").is_none()
        )
    ), "world-writable, missing and empty dirs refused");
    let r1 = xao_parse_program("(def f (x) (a . b))");
    let r2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))");
    let r3 = xao_parse_program("(def f (x) (a . 1.5))");
    let p1 = if head(r1).is_none() {
        (if al_truthy(head(r2)) { head(r3).is_none() } else { None })
    } else {
        None
    };
    let u1 = xao_st_report("dotted-code-clean-error", p1, (if head(r1).is_none() { tail(r1) } else { "dotted code accepted" }));
    if al_truthy(e1) {
        if al_truthy(e2) {
            if al_truthy(e3) {
                if al_truthy(e4) {
                    if al_truthy(e5) {
                        if al_truthy(e6) {
                            if al_truthy(e7) {
                                if al_truthy(e8) {
                                    (if al_truthy(q3) { (if al_truthy(g1) { u1 } else { None }) } else { None })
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

/// Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
/// print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
pub fn xao_rc_snippets() -> Val {
    vec![
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ]
}

/// Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
pub fn xao_rc_same(a: Val, b: Val) -> Val {
    ((a == b) && (format_program(a) == format_program(b)))
}

/// Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
// !caps: !try
pub fn xao_rc_check(txt: Val) -> Val {
    let b = xa_try(
        (|| {
            parse_lisp(txt)
        })
    );
    let m = xao_parse_lisp(txt);
    if al_eq(al_at(b, 0), sym("ok")) {
        if head(m).is_none() {
            "tool rejects input the compiler accepts"
        } else if al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m)))) {
            None
        } else if (!(al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m)))))) {
            "AST differs from the compiler's reader"
        } else {
            None
        }
    } else if al_truthy(head(m)) {
        "tool accepts input the compiler rejects"
    } else {
        None
    }
}

/// Run reader-parity checks across every snippet in the built-in edge-case corpus.
// !caps: !try
pub fn xao_rc_check_all(items: Val, i: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let e = xao_rc_check(head(items));
        if e.is_none() {
            xao_rc_check_all(tail(items), al_wrap((i + 1)))
        } else {
            concat("snippet ", i.to_string(), ": ", e)
        }
    }
}

/// Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
// !caps: !fs-ro
pub fn xao_rc_corpus_path() -> Val {
    if (!sys_stat("tests/reader_corpus.aln").is_none()) {
        "tests/reader_corpus.aln"
    } else if (!sys_stat("../tests/reader_corpus.aln").is_none()) {
        "../tests/reader_corpus.aln"
    } else {
        None
    }
}

/// Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_reader_parity(laws: Val) -> Val {
    let e1 = xao_rc_check_all(xao_rc_snippets(), 0);
    let cp = xao_rc_corpus_path();
    let e2 = (if cp.is_none() { None } else { xao_rc_check(read_file(cp)) });
    let r1 = xao_st_check_text("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws);
    let r2 = xao_st_check_text("bar-symbols-and-floats-with-opt", "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws);
    let ok = (e1.is_none() && e2.is_none());
    if cp.is_none() {
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
    } else {
        print(concat((if e2.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-corpus ", cp, (if e2.is_none() { "" } else { concat(": ", e2) })));
    }
    print(concat((if e1.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-snippets", (if e1.is_none() { "" } else { concat(": ", e1) })));
    (if al_truthy(ok) { (if al_truthy(r1) { r2 } else { None }) } else { None })
}

/// Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
// !caps: (!io !fs !try)
pub fn xao_st_test_r5_r4_soundness(laws: Val, tmp_dir: Val) -> Val {
    let mv_src = concat("(def ret2 () (values 10 20))\n", "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n", "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n", "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n", "(def f-tail () (append nil (ret2)))\n", "(def mv-vals () (append nil (values 1 2)))\n", "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n");
    let mv_exp = vec![
        vec![sym("def"), sym("ret2"), None, vec![sym("values"), 10, 20]],
        vec![
            sym("def"),
            sym("mv-append"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("append"), None, vec![sym("ret2")]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![
            sym("def"),
            sym("mv-car-cons"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("car"), vec![sym("cons"), vec![sym("ret2")], 1]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![
            sym("def"),
            sym("mv-cdr-cons"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("cdr"), vec![sym("cons"), 1, vec![sym("ret2")]]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![sym("def"), sym("f-tail"), None, vec![sym("append"), None, vec![sym("ret2")]]],
        vec![sym("def"), sym("mv-vals"), None, vec![sym("append"), None, vec![sym("values"), 1, 2]]],
        vec![
            sym("def"),
            sym("sv-ok"),
            vec![sym("xs")],
            vec![sym("car"), vec![sym("cons"), vec![sym("append"), None, sym("xs")], 1]]
        ]
    ];
    let r5_5 = xao_st_check_prog("r5-5-mv-truncation-safe", mv_src, mv_exp, laws);
    let mac_src = concat("(module mymac\n", "  (export quote-it)\n", "  (defmacro quote-it (e) (list 'quote e)))\n", "(import mymac :as m)\n", "(def f () (m/quote-it (fx+ 1 2)))\n", "(def g () (mymac/quote-it (fx+ 1 2)))\n", "(def h ((x i64)) -> i64 (fx+ x 0))\n");
    let pmac = xao_parse_program(mac_src);
    let r5_6_ok = if al_truthy(head(pmac)) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pmac), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![
                    sym("module"),
                    sym("mymac"),
                    vec![sym("export"), sym("quote-it")],
                    vec![
                        sym("defmacro"),
                        sym("quote-it"),
                        vec![sym("e")],
                        vec![sym("list"), vec![sym("quote"), sym("quote")], sym("e")]
                    ]
                ],
                vec![sym("import"), sym("mymac"), sym(":as"), sym("m")],
                vec![sym("def"), sym("f"), None, vec![sym("m/quote-it"), vec![sym("fx+"), 1, 2]]],
                vec![sym("def"), sym("g"), None, vec![sym("mymac/quote-it"), vec![sym("fx+"), 1, 2]]],
                vec![sym("def"), sym("h"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
            ])
        }
    } else {
        None
    };
    let r5_6 = xao_st_report("r5-6-inline-mod-macro-guard", r5_6_ok, if al_truthy(r5_6_ok) {
        "inline module defmacro via m/quote-it and mymac/quote-it protected"
    } else {
        "inline module macro call was rewritten"
    });
    let _w1 = write_file(
        xao_path_join(tmp_dir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    );
    let _w2 = write_file(
        xao_path_join(tmp_dir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    );
    let _w3 = write_file(xao_path_join(tmp_dir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n");
    let _w4 = write_file(xao_path_join(tmp_dir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n");
    let ext_src = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let mid_src = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let cyc_src = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let pext = xao_parse_program(ext_src);
    let pmid = xao_parse_program(mid_src);
    let pcyc = xao_parse_program(cyc_src);
    let r5_7_ok = if al_truthy(head(pext)) {
        if al_truthy(head(pmid)) {
            if al_truthy(head(pcyc)) {
                {
                    let (of1, _sv1, _cr1) = xao_optimize_program_guarded(tail(pext), laws, 4, 250, None, tmp_dir);
                    let (of2, _sv2, _cr2) = xao_optimize_program_guarded(tail(pmid), laws, 4, 250, None, tmp_dir);
                    let (of3, _sv3, _cr3) = xao_optimize_program_guarded(tail(pcyc), laws, 4, 250, None, tmp_dir);
                    (
                        (of1 == vec![
                            vec![sym("import"), sym("r5extmod")],
                            vec![
                                sym("def"),
                                sym("f"),
                                None,
                                vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                            ]
                        ]) &&
                        (
                            (of2 == vec![
                                vec![sym("import"), sym("r5midmod")],
                                vec![
                                    sym("def"),
                                    sym("g"),
                                    None,
                                    vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                                ]
                            ]) &&
                            (of3 == vec![
                                vec![sym("import"), sym("r5cyca")],
                                vec![
                                    sym("def"),
                                    sym("h"),
                                    None,
                                    vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                                ]
                            ])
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
    };
    let r5_7 = xao_st_report("r5-7-external-import-shadow", r5_7_ok, if al_truthy(r5_7_ok) {
        "direct, transitive, and cyclic bare external import exports shadow builtin tables"
    } else {
        "external import export failed to shadow char-code"
    });
    let c1 = concat("(def main () !io (print (str '|a", bytes_byte(1), "%f64pinf|)) (print (str '|a", bytes_byte(12), "%f64~x|)) (print (str '|", bytes_byte(31), "%f64ninf|)))");
    let pc1 = xao_parse_program(c1);
    let r4_5_ok = if al_truthy(head(pc1)) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pc1), laws, 4, 250, None, tmp_dir);
            let out = xao_format_out(of);
            let re = xao_parse_program(out);
            if al_truthy(head(re)) {
                ((tail(re) == tail(pc1)) && (!(al_truthy(xao_str_contains_p(out, "1e999")))))
            } else {
                None
            }
        }
    } else {
        None
    };
    let r4_5 = xao_st_report("r4-5-ctrl-byte-f64-symbol", r4_5_ok, if al_truthy(r4_5_ok) {
        "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
    } else {
        "control byte symbol was corrupted"
    });
    let t_bad = (
        (head(xao_parse_program("(def f () (->>))"))).is_none() &&
        (
            (head(xao_parse_program("(def f (x) (->> x (and t)))"))).is_none() &&
            (
                (head(xao_parse_program("(def f (x) (->> x nil))"))).is_none() &&
                (
                    (head(xao_parse_program("(def f (x) (->> x 1.5))"))).is_none() &&
                    (
                        (head(xao_parse_program("(def f (x) (->> x 42))"))).is_none() &&
                        (
                            (head(xao_parse_program("(def f (x) (->> x (nil 1)))"))).is_none() &&
                            (
                                (head(xao_parse_program("(def f () (|-\\>\\>|))"))).is_none() &&
                                (
                                    (head(xao_parse_program("(def f (x) (|-\\>\\>| x if))"))).is_none() &&
                                    (
                                        (head(xao_parse_program("(def f () `#(,(->>)))"))).is_none() &&
                                        (
                                            (head(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))"))).is_none() &&
                                            (
                                                (head(xao_parse_program("(def f () ``(a ,,(->>)))"))).is_none() &&
                                                (head(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))"))).is_none()
                                            )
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
    let t_good = if al_truthy(head(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))"))) {
        if al_truthy(head(xao_parse_program("(def f (x) (->> x))"))) {
            if al_truthy(head(xao_parse_program("(def f (t) (->> 1 t))"))) {
                if al_truthy(head(xao_parse_program("(def g (t) (->> 1 (t 2)))"))) {
                    if al_truthy(head(xao_parse_program("(def f () '(->>))"))) {
                        if al_truthy(head(xao_parse_program("(def f () '(->> x t))"))) {
                            if al_truthy(head(xao_parse_program("(def f () #((->>)))"))) {
                                if al_truthy(head(xao_parse_program("(def f () ``(a ,(->>)))"))) {
                                    if al_truthy(head(xao_parse_program("(def f () `#((->>)))"))) {
                                        head(xao_parse_program("(def f () ``#(,(->>)))"))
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
    let r4_13 = xao_st_report("r4-13-thread-shape-parity", (if al_truthy(t_bad) { t_good } else { None }), if (al_truthy(t_bad) && al_truthy(t_good)) {
        "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"
    } else {
        concat("t-bad=", (if al_truthy(t_bad) { "ok" } else { "FAIL" }), " t-good=", (if al_truthy(t_good) { "ok" } else { "FAIL" }))
    });
    if al_truthy(r5_5) {
        if al_truthy(r5_6) {
            (if al_truthy(r5_7) { (if al_truthy(r4_5) { r4_13 } else { None }) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
// !caps: (!io !fs !try)
pub fn xao_st_test_w2c(laws: Val, tmp_dir: Val) -> Val {
    let type_src = concat("(type IntVec (vec i64))\n", "(type (PairOf a b) (pair a b))\n", "(def use-type ((x i64)) -> i64 (fx+ x 0))\n", "(module TM\n", "  (type LocalPV (pvec i64))\n", "  (type (Res ok err) (pair ok err))\n", "  (def inner ((n i64)) -> i64 (fx* n 1)))\n");
    let type_exp = vec![
        vec![sym("type"), sym("intvec"), vec![sym("vec"), sym("i64")]],
        vec![sym("type"), vec![sym("pairof"), sym("a"), sym("b")], vec![sym("pair"), sym("a"), sym("b")]],
        vec![sym("def"), sym("use-type"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![
            sym("module"),
            sym("tm"),
            vec![sym("type"), sym("localpv"), vec![sym("pvec"), sym("i64")]],
            vec![sym("type"), vec![sym("res"), sym("ok"), sym("err")], vec![sym("pair"), sym("ok"), sym("err")]],
            vec![sym("def"), sym("inner"), vec![vec![sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
        ]
    ];
    let pt = xao_parse_program(type_src);
    let t_type_ok = if al_truthy(head(pt)) {
        if al_truthy({
                let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pt), laws, 4, 250, None, tmp_dir);
                (of == type_exp)
            }) {
            (!(head(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n"))).is_none())
        } else {
            None
        }
    } else {
        None
    };
    let r1 = xao_st_report("w2c-type-decls-passthrough", t_type_ok, if al_truthy(t_type_ok) {
        "top-level and module (type ...) passed through without strict-mode fallback"
    } else {
        "type decl passthrough or strict-mode check failed"
    });
    let gen_src = concat("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n", "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n", "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n", "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n", "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n", "(module GM\n", "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n");
    let gen_exp = vec![
        vec![
            sym("def"),
            vec![sym("swap"), sym("a"), sym("b")],
            vec![vec![sym("x"), sym("a")], vec![sym("y"), sym("b")]],
            sym("->"),
            vec![sym("pair"), sym("b"), sym("a")],
            vec![sym("cons"), sym("y"), vec![sym("if"), true, sym("x"), sym("y")]]
        ],
        vec![
            sym("def-"),
            vec![sym("id"), sym("a")],
            vec![vec![sym("x"), sym("a")]],
            sym("->"),
            vec![sym("a"), vec![sym("not"), vec![sym("null"), sym("result")]]],
            sym("x")
        ],
        vec![
            sym("def"),
            vec![sym("keep-big"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            vec![sym("fx+"), sym("n"), 0]
        ],
        vec![
            sym("def"),
            vec![sym("opt-i64"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        vec![
            sym("defun-local"),
            vec![sym("loc-id"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        vec![
            sym("module"),
            sym("gm"),
            vec![
                sym("def"),
                vec![sym("m-opt"), sym("a")],
                vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
                sym("->"),
                sym("i64"),
                sym("n")
            ]
        ]
    ];
    let pg = xao_parse_program(gen_src);
    let gen_opt_ok = if al_truthy(head(pg)) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pg), laws, 4, 250, None, tmp_dir);
            (of == gen_exp)
        }
    } else {
        None
    };
    let gen_sh_src = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n";
    let gen_sh_ok = xao_st_check_prog("w2c-gen-fn-shadow", gen_sh_src, vec![
        vec![
            sym("def"),
            vec![sym("car"), sym("a")],
            vec![vec![sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            sym("x")
        ],
        vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("car"), vec![sym("cons"), sym("x"), 1]]]
    ], laws);
    let gen_imp_forms = tail(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"));
    let gen_imp_map = xao_find_impure_defuns(gen_imp_forms);
    let gen_imp_ok = (gen_imp_map.contains_key(sym("imp")) && (!gen_imp_map.contains_key(sym("ok"))));
    let gen_mac_src = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n";
    let gen_mac_p = xao_parse_program(gen_mac_src);
    let gen_mac_ok = if al_truthy(head(gen_mac_p)) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(gen_mac_p), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![sym("defmacro"), sym("mym"), vec![sym("x")], sym("x")],
                vec![
                    sym("def"),
                    vec![sym("use-m"), sym("a")],
                    vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("mym"), vec![sym("fx+"), sym("n"), 0]]
                ]
            ])
        }
    } else {
        None
    };
    let gen_cert_p = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))");
    let gen_cert_ok = if al_truthy(head(gen_cert_p)) {
        {
            let (of, _sv, cr) = xao_optimize_program_cert_ex(tail(gen_cert_p), laws, 4, 250, true);
            if (of == vec![
                    vec![
                        sym("def"),
                        vec![sym("id-lean"), sym("a")],
                        vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("a")]],
                        sym("->"),
                        sym("i64"),
                        sym("x")
                    ]
                ]) {
                xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_id_lean_sound")
            } else {
                None
            }
        }
    } else {
        None
    };
    let gen_bad_p = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n");
    let gen_bad_ok = if al_truthy(head(gen_bad_p)) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(gen_bad_p), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![sym("def"), vec![sym("bad")], vec![sym("x")], vec![sym("+"), sym("x"), 0]],
                vec![sym("def"), vec![sym("bad2"), 1], vec![sym("x")], vec![sym("+"), sym("x"), 0]]
            ])
        }
    } else {
        None
    };
    let gen_thr_ok = (
        (head(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)"))).is_none() &&
        (!(head(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)"))).is_none())
    );
    let r2 = xao_st_report("w2c-gen-fn-headers", if al_truthy(gen_opt_ok) {
        if al_truthy(gen_sh_ok) {
            if al_truthy(gen_imp_ok) {
                if al_truthy(gen_mac_ok) {
                    if al_truthy(gen_cert_ok) {
                        (if al_truthy(gen_bad_ok) { gen_thr_ok } else { None })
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
    }, "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked");
    let tp_a = map_put(HashMap::new(), "a", true);
    let ctors_ok = if al_truthy(xao_builtin_type_ctor_p("pvec")) {
        if al_truthy(xao_builtin_type_ctor_p("!vec")) {
            if al_truthy(xao_builtin_type_ctor_p("!map")) {
                if al_truthy(xao_builtin_type_ctor_p("fn")) {
                    if al_truthy(xao_known_field_type_p(sym("pvec"))) {
                        if al_truthy(xao_known_field_type_p(sym("fn"))) {
                            if al_truthy(xao_known_field_type_p(vec![sym("!vec"), sym("i64")])) {
                                if al_truthy(xao_known_field_type_p(vec![sym("pvec"), vec![sym("vec"), sym("i64")]])) {
                                    if al_truthy(xao_known_field_type_p(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]])) {
                                        if al_truthy(xao_known_field_type_p(vec![sym("fn"), vec![sym("i64")], sym("i64")])) {
                                            if al_truthy(xao_type_expr_p_with(vec![sym("pvec"), sym("i64")], None, None)) {
                                                if al_truthy(xao_type_expr_p_with(vec![sym("!vec"), sym("i64")], None, None)) {
                                                    if al_truthy(xao_type_expr_p_with(vec![sym("!map"), sym("str"), sym("i64")], None, None)) {
                                                        if al_truthy(xao_type_expr_p_with(vec![sym("pvec"), vec![sym("vec"), sym("i64")]], None, None)) {
                                                            if al_truthy(xao_type_expr_p_with(vec![sym("!vec"), vec![sym("list"), sym("i64")]], None, None)) {
                                                                if al_truthy(xao_type_expr_p_with(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]], None, None)) {
                                                                    if al_truthy(xao_type_expr_p_with(vec![
                                                                            sym("fn"),
                                                                            vec![vec![sym("pvec"), sym("a")], sym("i64")],
                                                                            vec![sym("pair"), sym("a"), sym("bool")]
                                                                        ], tp_a, None)) {
                                                                        if (xao_type_expr_p_with(vec![sym("vec"), vec![sym("!vec"), sym("i64")]], None, None)).is_none() {
                                                                            if (xao_type_expr_p_with(vec![sym("!vec"), sym("i64"), sym("str")], None, None)).is_none() {
                                                                                if (xao_split_ret_base_type(vec![sym("pvec"), vec![sym("vec"), sym("i64")]]) == vec![sym("pvec"), vec![sym("vec"), sym("i64")]]) {
                                                                                    if (xao_split_ret_base_type(vec![sym("!vec"), vec![sym("list"), sym("i64")]]) == vec![sym("!vec"), vec![sym("list"), sym("i64")]]) {
                                                                                        if (xao_split_ret_base_type(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]]) == vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]]) {
                                                                                            if (xao_split_ret_base_type(vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]]) == vec![sym("!vec"), sym("i64")]) {
                                                                                                if (xao_split_ret_base_type(vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]]) == vec![sym("pvec"), sym("i64")]) {
                                                                                                    if (xao_split_ret_base_type(vec![
                                                                                                            vec![sym("!map"), sym("str"), sym("i64")],
                                                                                                            vec![sym(">"), vec![sym("map-len"), sym("result")], 0]
                                                                                                        ]) == vec![sym("!map"), sym("str"), sym("i64")]) {
                                                                                                        if (xao_split_ret_base_type(vec![
                                                                                                                vec![sym("fn"), vec![sym("i64")], sym("i64")],
                                                                                                                vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                            ]) == vec![sym("fn"), vec![sym("i64")], sym("i64")]) {
                                                                                                            if (xao_split_ret_base_type(vec![sym("pvec"), vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]]) == sym("pvec")) {
                                                                                                                if (xao_split_ret_base_type(vec![sym("!vec"), vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]]) == sym("!vec")) {
                                                                                                                    if (xao_split_ret_base_type_with(vec![sym("a"), vec![sym(">"), sym("result"), 0]], tp_a) == sym("a")) {
                                                                                                                        if (xao_split_ret_refinement_with(vec![sym("option"), vec![sym("box"), sym("i64")]], None) == cons(vec![sym("option"), vec![sym("box"), sym("i64")]], None)) {
                                                                                                                            if (xao_split_ret_refinement_with(vec![sym("option"), vec![sym("pairof"), sym("i64"), sym("str")]], None) == cons(vec![sym("option"), vec![sym("pairof"), sym("i64"), sym("str")]], None)) {
                                                                                                                                if (xao_split_ret_refinement_with(vec![sym("option"), vec![sym(">"), sym("result"), 0]], None) == cons(sym("option"), vec![sym(">"), sym("result"), 0])) {
                                                                                                                                    if (xao_split_ret_refinement_with(vec![sym("mybox"), vec![sym("!vec"), sym("i64")]], None) == cons(sym("mybox"), vec![sym("!vec"), sym("i64")])) {
                                                                                                                                        if (xao_type_expr_loop(vec![cons(vec![sym("!vec"), sym("i64")], true)], None, true)).is_none() {
                                                                                                                                            if (xao_type_expr_p_with(sym("!"), None, true)).is_none() {
                                                                                                                                                if (xao_user_struct_ret_p(vec![sym("pvec"), sym("i64")])).is_none() {
                                                                                                                                                    if (xao_user_struct_ret_p(vec![sym("!vec"), sym("i64")])).is_none() {
                                                                                                                                                        if (xao_user_struct_ret_p(vec![sym("!map"), sym("str"), sym("i64")])).is_none() {
                                                                                                                                                            if (xao_user_struct_ret_p(vec![sym("fn"), vec![sym("i64")], sym("i64")])).is_none() {
                                                                                                                                                                if (xao_user_struct_ret_p(vec![sym("pvec"), vec![sym("vec"), sym("i64")]])).is_none() {
                                                                                                                                                                    if (xao_user_struct_ret_p(vec![sym("!vec"), vec![sym("list"), sym("i64")]])).is_none() {
                                                                                                                                                                        if (xao_user_struct_ret_p(vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]])).is_none() {
                                                                                                                                                                            if (xao_user_struct_ret_p(vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]])).is_none() {
                                                                                                                                                                                if (xao_user_struct_ret_p(vec![
                                                                                                                                                                                        vec![sym("fn"), vec![sym("i64")], sym("i64")],
                                                                                                                                                                                        vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                    ])).is_none() {
                                                                                                                                                                                    if al_truthy(xao_user_struct_ret_p_with(sym("a"), tp_a)) {
                                                                                                                                                                                        if al_truthy(xao_user_struct_ret_p(vec![sym("option"), sym("i64")])) {
                                                                                                                                                                                            if al_truthy(xao_user_struct_ret_p(vec![sym("struct"), sym("foo")])) {
                                                                                                                                                                                                (
                                                                                                                                                                                                    (head(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)"))).is_none() &&
                                                                                                                                                                                                    (!(head(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))"))).is_none())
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
    let cont_src = concat("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n", "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n", "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n", "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n", "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n", "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n");
    let cont_exp = vec![
        vec![
            sym("def"),
            sym("c1"),
            vec![vec![sym("v"), vec![sym("!vec"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]],
            vec![sym("vec-set"), sym("v"), 0, sym("n")]
        ],
        vec![
            sym("def"),
            sym("c2"),
            vec![vec![sym("pv"), vec![sym("pvec"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]],
            vec![sym("pvec-push"), sym("pv"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("c3"),
            vec![vec![sym("m"), vec![sym("!map"), sym("str"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("!map"), sym("str"), sym("i64")],
            vec![sym("map-put"), sym("m"), "k", sym("n")]
        ],
        vec![
            sym("def"),
            sym("c4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![
                vec![sym("fn"), vec![sym("i64")], sym("i64")],
                vec![sym("not"), vec![sym("null"), sym("result")]]
            ],
            vec![sym("lambda"), vec![vec![sym("y"), sym("i64")]], vec![sym("+"), sym("y"), sym("n")]]
        ],
        vec![
            sym("def"),
            sym("c5"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("pvec"), vec![sym("vec"), sym("i64")]],
            vec![sym("pvec-push"), vec![sym("pvec-empty")], vec![sym("vec"), sym("n")]]
        ],
        vec![
            sym("def"),
            sym("c6"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("!vec"), vec![sym("list"), sym("i64")]],
            vec![sym("vec"), vec![sym("list"), sym("n")]]
        ]
    ];
    let cont_prog_ok = xao_st_check_prog("w2c-containers-prog", cont_src, cont_exp, laws);
    let r3 = xao_st_report("w2c-param-unique-containers", (if al_truthy(ctors_ok) { cont_prog_ok } else { None }), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled");
    let helpers_pure_ok = if al_truthy(xao_pure_op_p(sym("map-get-or"))) {
        if al_truthy(xao_pure_op_p(sym("get-or"))) {
            if al_truthy(xao_pure_op_p(sym("vec-get-or"))) {
                if al_truthy(xao_pure_op_p(sym("pvec-get-or"))) {
                    if al_truthy(xao_pure_op_p(sym("list-head-or"))) {
                        if al_truthy(xao_pure_op_p(sym("try-parse-lisp"))) {
                            if al_truthy(xao_pure_expr_p(vec![sym("map-get-or"), sym("m"), sym("k"), 0])) {
                                if al_truthy(xao_pure_expr_p(vec![sym("get-or"), sym("m"), sym("k"), 0])) {
                                    if al_truthy(xao_pure_expr_p(vec![sym("vec-get-or"), sym("v"), 0, 0])) {
                                        if al_truthy(xao_pure_expr_p(vec![sym("pvec-get-or"), sym("pv"), 0, 0])) {
                                            if al_truthy(xao_pure_expr_p(vec![sym("list-head-or"), sym("xs"), 0])) {
                                                if al_truthy(xao_pure_expr_p(vec![sym("try-parse-lisp"), sym("s")])) {
                                                    (
                                                        (xao_total_expr_p(vec![sym("map-get-or"), sym("m"), sym("k"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                        (
                                                            (xao_total_expr_p(vec![sym("get-or"), sym("m"), sym("k"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                            (
                                                                (xao_total_expr_p(vec![sym("vec-get-or"), sym("v"), 0, 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                (
                                                                    (xao_total_expr_p(vec![sym("pvec-get-or"), sym("pv"), 0, 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                    (
                                                                        (xao_total_expr_p(vec![sym("list-head-or"), sym("xs"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                        (xao_total_expr_p(vec![sym("try-parse-lisp"), sym("s")], HashMap::new(), HashMap::new())).is_none()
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
    let helpers_sound_ok = if al_truthy(xao_st_kept("w2c-map-get-or-cond-kept", vec![sym("if"), vec![sym("map-get-or"), sym("m"), sym("k"), 0], 1, 1], laws)) {
        if al_truthy(xao_st_kept("w2c-get-or-carcons-kept", vec![sym("car"), vec![sym("cons"), 1, vec![sym("get-or"), sym("m"), sym("k"), 0]]], laws)) {
            if al_truthy(xao_st_kept("w2c-vec-get-or-cdrcons-kept", vec![sym("cdr"), vec![sym("cons"), vec![sym("vec-get-or"), sym("v"), 0, 0], 1]], laws)) {
                if al_truthy(xao_st_kept("w2c-pvec-get-or-mul0-kept", vec![sym("*"), vec![sym("pvec-get-or"), sym("pv"), 0, 0], 0], laws)) {
                    if al_truthy(xao_st_kept("w2c-list-head-or-cond-kept", vec![sym("if"), vec![sym("list-head-or"), sym("xs"), 0], 1, 1], laws)) {
                        if al_truthy(xao_st_kept("w2c-try-parse-lisp-cond-kept", vec![sym("if"), vec![sym("try-parse-lisp"), sym("s")], 1, 1], laws)) {
                            if al_truthy(xao_st_kept("w2c-try-parse-lisp-carcons-kept", vec![sym("car"), vec![sym("cons"), 1, vec![sym("try-parse-lisp"), sym("s")]]], laws)) {
                                if al_truthy(xao_st_check_opt("w2c-map-get-or-ifsame", vec![
                                        sym("let"),
                                        vec![vec![sym("c"), 1]],
                                        vec![
                                            sym("if"),
                                            sym("c"),
                                            vec![sym("map-get-or"), sym("m"), sym("k"), 0],
                                            vec![sym("map-get-or"), sym("m"), sym("k"), 0]
                                        ]
                                    ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("map-get-or"), sym("m"), sym("k"), 0]], laws)) {
                                    if al_truthy(xao_st_check_opt("w2c-get-or-ifsame", vec![
                                            sym("let"),
                                            vec![vec![sym("c"), 1]],
                                            vec![
                                                sym("if"),
                                                sym("c"),
                                                vec![sym("get-or"), sym("m"), sym("k"), 0],
                                                vec![sym("get-or"), sym("m"), sym("k"), 0]
                                            ]
                                        ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("get-or"), sym("m"), sym("k"), 0]], laws)) {
                                        if al_truthy(xao_st_check_opt("w2c-vec-get-or-ifsame", vec![
                                                sym("let"),
                                                vec![vec![sym("c"), 1]],
                                                vec![
                                                    sym("if"),
                                                    sym("c"),
                                                    vec![sym("vec-get-or"), sym("v"), sym("i"), 0],
                                                    vec![sym("vec-get-or"), sym("v"), sym("i"), 0]
                                                ]
                                            ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("vec-get-or"), sym("v"), sym("i"), 0]], laws)) {
                                            if al_truthy(xao_st_check_opt("w2c-pvec-get-or-ifsame", vec![
                                                    sym("let"),
                                                    vec![vec![sym("c"), 1]],
                                                    vec![
                                                        sym("if"),
                                                        sym("c"),
                                                        vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0],
                                                        vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0]
                                                    ]
                                                ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0]], laws)) {
                                                if al_truthy(xao_st_check_opt("w2c-list-head-or-ifsame", vec![
                                                        sym("let"),
                                                        vec![vec![sym("c"), 1]],
                                                        vec![
                                                            sym("if"),
                                                            sym("c"),
                                                            vec![sym("list-head-or"), sym("xs"), 0],
                                                            vec![sym("list-head-or"), sym("xs"), 0]
                                                        ]
                                                    ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("list-head-or"), sym("xs"), 0]], laws)) {
                                                    if al_truthy(xao_st_check_opt("w2c-try-parse-lisp-ifsame", vec![
                                                            sym("let"),
                                                            vec![vec![sym("c"), 1]],
                                                            vec![
                                                                sym("if"),
                                                                sym("c"),
                                                                vec![sym("try-parse-lisp"), sym("s")],
                                                                vec![sym("try-parse-lisp"), sym("s")]
                                                            ]
                                                        ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("try-parse-lisp"), sym("s")]], laws)) {
                                                        if al_truthy(xao_st_kept("w2c-map-get-or-impure-arg", vec![
                                                                sym("if"),
                                                                sym("c"),
                                                                vec![sym("map-get-or"), vec![sym("print"), 1], sym("k"), 0],
                                                                vec![sym("map-get-or"), vec![sym("print"), 1], sym("k"), 0]
                                                            ], laws)) {
                                                            xao_st_check_prog("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", vec![
                                                                vec![
                                                                    sym("def"),
                                                                    sym("map-get-or"),
                                                                    vec![sym("m"), sym("k"), sym("d")],
                                                                    sym("!io"),
                                                                    vec![sym("print"), sym("k")],
                                                                    sym("d")
                                                                ],
                                                                vec![
                                                                    sym("def"),
                                                                    sym("f"),
                                                                    vec![sym("c"), sym("m"), sym("k")],
                                                                    vec![
                                                                        sym("if"),
                                                                        sym("c"),
                                                                        vec![sym("map-get-or"), sym("m"), sym("k"), 0],
                                                                        vec![sym("map-get-or"), sym("m"), sym("k"), 0]
                                                                    ]
                                                                ]
                                                            ], laws)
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
    let helpers_imp_forms = tail(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"));
    let helpers_imp_map = xao_find_impure_defuns(helpers_imp_forms);
    let helpers_imp_ok = ((!helpers_imp_map.contains_key(sym("lk"))) && (!helpers_imp_map.contains_key(sym("tp"))));
    let drop_lres = xao_parse_law_forms(vec![
        vec![
            sym("law"),
            sym("drop-snd"),
            vec![sym("x"), sym("y")],
            vec![sym("keep-first"), sym("x"), sym("y")],
            sym("x")
        ]
    ]);
    let drop_laws = (if al_truthy(head(drop_lres)) { xao_append_fast(laws, tail(drop_lres)) } else { laws });
    let m1_add_p = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))");
    let m1_add_ok = if al_truthy(head(m1_add_p)) {
        {
            let (of, sv, _cr) = xao_optimize_program_guarded(tail(m1_add_p), drop_laws, 4, 250, None, tmp_dir);
            (
                (of == vec![vec![sym("def"), sym("f"), vec![vec![sym("a"), sym("i64")], vec![sym("x"), sym("any")]], sym("x")]]) &&
                ((al_at(sv, 1) == 1) && ((al_at(sv, 2) == 0) && (al_at(sv, 5) == 1)))
            )
        }
    } else {
        None
    };
    let m1_custom_ok = if al_truthy(head(drop_lres)) {
        if al_truthy(xao_st_kept("w2c-m1-custom-drop-map-get-or-kept", vec![sym("keep-first"), sym("x"), vec![sym("map-get-or"), sym("m"), "k", 0]], drop_laws)) {
            if al_truthy(xao_st_kept("w2c-m1-custom-drop-try-parse-kept", vec![sym("keep-first"), sym("x"), vec![sym("try-parse-lisp"), sym("s")]], drop_laws)) {
                if al_truthy(xao_st_check_opt("w2c-m1-custom-drop-lit-ok", vec![sym("let"), vec![vec![sym("x"), 1]], vec![sym("keep-first"), sym("x"), 42]], vec![sym("let"), vec![vec![sym("x"), 1]], sym("x")], drop_laws)) {
                    xao_st_report("w2c-m1-custom-drop-total-add-ok", m1_add_ok, "custom dropping law drops provably total (+ a 1) on i64 param")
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
    let r4 = xao_st_report("w2c-pure-stdlib-helpers", if al_truthy(helpers_pure_ok) {
        if al_truthy(helpers_sound_ok) {
            (if al_truthy(helpers_imp_ok) { m1_custom_ok } else { None })
        } else {
            None
        }
    } else {
        None
    }, "6 pure stdlib helpers pure/non-total classification and soundness guards verified");
    if al_truthy(r1) {
        (if al_truthy(r2) { (if al_truthy(r3) { r4 } else { None }) } else { None })
    } else {
        None
    }
}

/// Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
// !caps: (!io !fs !try)
pub fn xao_st_test_n07_import_soundness(laws: Val, tmp_dir: Val) -> Val {
    let rel_root = xao_path_join(tmp_dir, "n07rel");
    let rel_sub = xao_path_join(rel_root, "sub");
    let lib1 = xao_path_join(tmp_dir, "n07lib1");
    let lib1_sub = xao_path_join(lib1, "sub");
    let lib2 = xao_path_join(tmp_dir, "n07lib2");
    let lib2_sub = xao_path_join(lib2, "sub");
    let empty_dir = xao_path_join(tmp_dir, "n07empty");
    let _m1 = sys_mkdir(rel_root);
    let _m2 = sys_mkdir(rel_sub);
    let _m3 = sys_mkdir(lib1);
    let _m4 = sys_mkdir(lib1_sub);
    let _m5 = sys_mkdir(lib2);
    let _m6 = sys_mkdir(lib2_sub);
    let _m7 = sys_mkdir(empty_dir);
    let evil_src = concat("(module sub.evil\n", "  (export fx+ fx-)\n", "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "  (def fx- (a b) 777))\n");
    let sneaky_src = concat("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "(module sub.sneaky\n", "  (export foo)\n", "  (def foo () 42))\n");
    let badmid_src = concat("(module sub.badmid\n", "  (import sub.doesnotexist)\n", "  (export ok)\n", "  (def ok () 1))\n");
    let _w1 = write_file(xao_path_join(rel_sub, "evil.aln"), evil_src);
    let _w2 = write_file(xao_path_join(rel_sub, "sneaky.aln"), sneaky_src);
    let _w3 = write_file(xao_path_join(rel_sub, "badmid.aln"), badmid_src);
    let _w4 = write_file(xao_path_join(lib1_sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n");
    let _w5 = write_file(xao_path_join(lib2_sub, "evil.aln"), evil_src);
    let body_src = concat("(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n");
    let p_bare = xao_parse_program(concat("(import nonexistent)\n", body_src));
    let p_dot = xao_parse_program(concat("(import sub.nonexistent)\n", body_src));
    let p_trav = xao_parse_program(concat("(import |../evil|)\n", body_src));
    let p_badopt = xao_parse_program(concat("(import sub.evil :hiding (+))\n", body_src));
    let p_trans = xao_parse_program(concat("(import sub.badmid)\n", body_src));
    let unres_ok = if al_truthy(head(p_bare)) {
        if al_truthy(head(p_dot)) {
            if al_truthy(head(p_trav)) {
                if al_truthy(head(p_badopt)) {
                    if al_truthy(head(p_trans)) {
                        if al_truthy({
                                let (of1, sv1, cr1) = xao_optimize_program_guarded_ex(tail(p_bare), laws, 4, 250, true, empty_dir, None);
                                let lean1 = xao_emit_lean_proof_text(cr1, laws);
                                if (of1 == tail(p_bare)) {
                                    if (al_at(sv1, 0) == 4) {
                                        if (al_at(sv1, 1) == 0) {
                                            if (al_at(sv1, 2) == 0) {
                                                if cr1.is_none() {
                                                    if al_truthy(xao_str_contains_p(lean1, "def usedLaws : List String :=\n  []")) {
                                                        (
                                                            (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_f_sound")))) &&
                                                            (
                                                                (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_g_sound")))) &&
                                                                (
                                                                    (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_h_sound")))) &&
                                                                    (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_k_sound"))))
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
                            }) {
                            if al_truthy({
                                    let (of2, sv2, cr2) = xao_optimize_program_guarded_ex(tail(p_dot), laws, 4, 250, true, empty_dir, None);
                                    ((of2 == tail(p_dot)) && ((al_at(sv2, 1) == 0) && ((al_at(sv2, 2) == 0) && cr2.is_none())))
                                }) {
                                if al_truthy({
                                        let (of3, sv3, cr3) = xao_optimize_program_guarded_ex(tail(p_trav), laws, 4, 250, true, rel_root, None);
                                        ((of3 == tail(p_trav)) && ((al_at(sv3, 1) == 0) && cr3.is_none()))
                                    }) {
                                    if al_truthy({
                                            let (of4, sv4, cr4) = xao_optimize_program_guarded_ex(tail(p_badopt), laws, 4, 250, true, rel_root, None);
                                            ((of4 == tail(p_badopt)) && ((al_at(sv4, 1) == 0) && cr4.is_none()))
                                        }) {
                                        {
                                            let (of5, sv5, cr5) = xao_optimize_program_guarded_ex(tail(p_trans), laws, 4, 250, true, rel_root, None);
                                            ((of5 == tail(p_trans)) && ((al_at(sv5, 1) == 0) && cr5.is_none()))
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
    let r1 = xao_st_report("n07-unresolved-imports-fail-closed", unres_ok, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0");
    let p_evil = xao_parse_program(concat("(import sub.evil)\n", body_src));
    let exp_evil = vec![
        vec![sym("import"), sym("sub.evil")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("x"), 0]
        ],
        vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
        vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), vec![sym("fx-"), 5, 5]],
        vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ];
    let res_rel_ok = if al_truthy(head(p_evil)) {
        {
            let (of, sv, cr) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, rel_root, None);
            let lean_txt = xao_emit_lean_proof_text(cr, laws);
            if (of == exp_evil) {
                if (al_at(sv, 1) == 1) {
                    if (al_at(sv, 2) == 1) {
                        if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_k_sound")) {
                            (
                                (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_f_sound")))) &&
                                (
                                    (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_g_sound")))) &&
                                    (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_h_sound"))))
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
        }
    } else {
        None
    };
    let res_libdir_ok = if al_truthy(head(p_evil)) {
        if al_truthy({
                let (of0, sv0, cr0) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, empty_dir, None);
                ((of0 == tail(p_evil)) && ((al_at(sv0, 1) == 0) && ((al_at(sv0, 2) == 0) && cr0.is_none())))
            }) {
            {
                let (of1, sv1, cr1) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, empty_dir, vec![lib1, lib2]);
                ((of1 == exp_evil) && ((al_at(sv1, 1) == 1) && ((al_at(sv1, 2) == 1) && (!cr1.is_none()))))
            }
        } else {
            None
        }
    } else {
        None
    };
    let r2 = xao_st_report("n07-dotted-import-rel-and-libdir", (if al_truthy(res_rel_ok) { res_libdir_ok } else { None }), "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)");
    let p_as_miss = xao_parse_program(concat("(import sub.missing :as m)\n", body_src));
    let p_as_res = xao_parse_program(concat("(import sub.evil :as e)\n", "(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (e/fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n"));
    let p_as_sneak = xao_parse_program(concat("(import sub.sneaky :as s)\n", "(def g () -> i64 (fx+ 10 3))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n"));
    let p_only_plus = xao_parse_program(concat("(import sub.evil :only (fx+))\n", body_src));
    let p_only_empty = xao_parse_program(concat("(import sub.evil :only ())\n", body_src));
    let as_only_ok = if al_truthy(head(p_as_miss)) {
        if al_truthy(head(p_as_res)) {
            if al_truthy(head(p_as_sneak)) {
                if al_truthy(head(p_only_plus)) {
                    if al_truthy(head(p_only_empty)) {
                        if al_truthy({
                                let (ofm, svm, crm) = xao_optimize_program_guarded_ex(tail(p_as_miss), laws, 4, 250, true, empty_dir, None);
                                ((ofm == tail(p_as_miss)) && ((al_at(svm, 1) == 0) && ((al_at(svm, 2) == 0) && crm.is_none())))
                            }) {
                            if al_truthy({
                                    let (ofr, svr, _crr) = xao_optimize_program_guarded_ex(tail(p_as_res), laws, 4, 250, None, rel_root, None);
                                    (
                                        (ofr == vec![
                                            vec![sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                            vec![sym("def"), sym("f"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                            vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("e/fx+"), 10, 3]],
                                            vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0]
                                        ]) &&
                                        (al_at(svr, 1) == 2)
                                    )
                                }) {
                                if al_truthy({
                                        let (ofs, svs, _crs) = xao_optimize_program_guarded_ex(tail(p_as_sneak), laws, 4, 250, None, rel_root, None);
                                        (
                                            (ofs == vec![
                                                vec![sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                                vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
                                                vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                            ]) &&
                                            (al_at(svs, 1) == 1)
                                        )
                                    }) {
                                    if al_truthy({
                                            let (ofo, svo, _cro) = xao_optimize_program_guarded_ex(tail(p_only_plus), laws, 4, 250, None, rel_root, None);
                                            (
                                                (ofo == vec![
                                                    vec![sym("import"), sym("sub.evil"), sym(":only"), vec![sym("fx+")]],
                                                    vec![
                                                        sym("def"),
                                                        sym("f"),
                                                        vec![vec![sym("x"), sym("i64")]],
                                                        sym("->"),
                                                        sym("i64"),
                                                        vec![sym("fx+"), sym("x"), 0]
                                                    ],
                                                    vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
                                                    vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                    vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) &&
                                                (al_at(svo, 1) == 2)
                                            )
                                        }) {
                                        {
                                            let (ofe, sve, _cre) = xao_optimize_program_guarded_ex(tail(p_only_empty), laws, 4, 250, None, rel_root, None);
                                            (
                                                (ofe == vec![
                                                    vec![sym("import"), sym("sub.evil"), sym(":only"), None],
                                                    vec![sym("def"), sym("f"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                    vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), 13],
                                                    vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                    vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) &&
                                                (al_at(sve, 1) == 4)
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
    let r3 = xao_st_report("n07-import-as-and-only-semantics", as_only_ok, "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics");
    let cli_res = xao_parse_args_loop(vec!["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"], xao_default_opts());
    let cli_miss = xao_parse_args_loop(vec!["--lib-dir"], xao_default_opts());
    let cli_ok = if al_truthy(head(cli_res)) {
        (
            (reverse(tail(cli_res).get("lib-dirs")) == vec![lib1, lib2]) &&
            (
                (xao_validate_lib_dirs(vec![lib1, lib2])).is_none() &&
                (
                    (!(xao_validate_lib_dirs(vec![xao_path_join(tmp_dir, "no-such-dir")])).is_none()) &&
                    head(cli_miss).is_none()
                )
            )
        )
    } else {
        None
    };
    let r4 = xao_st_report("n07-cli-lib-dir-flag", cli_ok, "repeatable --lib-dir preserves order and validates existing directories");
    if al_truthy(r1) {
        (if al_truthy(r2) { (if al_truthy(r3) { r4 } else { None }) } else { None })
    } else {
        None
    }
}

/// Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
// !caps: (!io !fs !try)
pub fn xao_st_test_t7(laws: Val, tmp_dir: Val) -> Val {
    let tp_a = map_put(HashMap::new(), "a", true);
    let ep_e = map_put(HashMap::new(), "!e", true);
    let val_types_ok = if al_truthy(xao_type_expr_p_with(vec![sym("values"), sym("i64")], None, None)) {
        if al_truthy(xao_type_expr_p_with(vec![sym("values"), sym("i64"), sym("str")], None, None)) {
            if al_truthy(xao_type_expr_p_with(vec![sym("values"), vec![sym("?"), sym("i64")], vec![sym("tuple"), sym("i64"), sym("str")]], None, None)) {
                if (xao_type_expr_p_with(sym("values"), None, true)).is_none() {
                    if (xao_type_expr_p_with(vec![sym("values")], None, true)).is_none() {
                        if (xao_type_expr_p_with(vec![sym("values"), sym("!vec")], None, true)).is_none() {
                            if (xao_type_expr_p_with(vec![sym("values"), sym("i64"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() {
                                if (xao_split_ret_refinement_with(vec![sym("values"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("values"), vec![sym("list"), sym("i64")]], None)) {
                                    if (xao_user_struct_ret_p(vec![sym("values"), sym("i64"), sym("str")])).is_none() {
                                        if al_truthy(xao_valid_typed_binders_p(vec![sym("a"), vec![sym("b"), sym("i64")], vec![sym("c"), vec![sym("?"), sym("str")]]])) {
                                            (
                                                (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!vec")], sym("b")])).is_none() &&
                                                (
                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("!vec"), sym("i64")]], sym("b")])).is_none() &&
                                                    (
                                                        (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!map")]])).is_none() &&
                                                        (
                                                            (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("!map"), sym("str"), sym("i64")]]])).is_none() &&
                                                            (
                                                                (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!i64-vec")]])).is_none() &&
                                                                (
                                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("?"), sym("!vec")]]])).is_none() &&
                                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("i64"), vec![sym(">"), sym("a"), 0]]])).is_none()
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
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let bind_src = concat("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n", "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n", "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n", "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n", "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n", "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n");
    let bind_exp = vec![
        vec![
            sym("def"),
            sym("b1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("values"), sym("i64"), sym("str")],
            vec![sym("values"), sym("n"), "ok"]
        ],
        vec![
            sym("def"),
            sym("b2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("i64")], sym("b"), vec![sym("c"), vec![sym("?"), sym("str")]]],
                vec![sym("values"), sym("n"), 2, None],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            sym("b3"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("mv-let"),
                vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("str")]],
                vec![sym("values"), sym("n"), "s"],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            sym("b4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("n"), sym("i64")], vec![sym("b"), sym("str")]],
                vec![sym("values"), "bad", "s"],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("b5"),
            None,
            vec![
                sym("bind"),
                vec![vec![sym("fx+"), sym("i64")], sym("b")],
                vec![sym("values"), 1, 2],
                vec![sym("fx+"), 1, 2]
            ]
        ],
        vec![
            sym("def"),
            sym("b6"),
            vec![vec![sym("n"), sym("i64")], vec![sym("v"), sym("vec")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("!vec")], vec![sym("b"), sym("i64")]],
                vec![sym("values"), sym("v"), vec![sym("fx+"), sym("n"), 0]],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ]
    ];
    let bind_prog_ok = xao_st_check_prog("t7-typed-bind-prog", bind_src, bind_exp, laws);
    let lmap = xao_build_law_map(laws);
    let iv_n = map_put(HashMap::new(), sym("n"), sym("fix"));
    let bind_ver_ok = if al_truthy(xao_verify_one_step_ctx(vec![
            sym("bind"),
            vec![vec![sym("a"), sym("i64")], sym("b")],
            vec![sym("values"), vec![sym("fx+"), sym("n"), 0], 1],
            vec![sym("fx+"), sym("n"), 0]
        ], vec![
            sym("bind"),
            vec![vec![sym("a"), sym("i64")], sym("b")],
            vec![sym("values"), sym("n"), 1],
            vec![sym("fx+"), sym("n"), 0]
        ], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)) {
        if al_truthy(xao_verify_one_step_ctx(vec![
                sym("mv-let"),
                vec![vec![sym("a"), sym("i64")], sym("b")],
                vec![sym("values"), 1, 2],
                vec![sym("fx+"), sym("n"), 0]
            ], vec![sym("mv-let"), vec![vec![sym("a"), sym("i64")], sym("b")], vec![sym("values"), 1, 2], sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)) {
            (
                (xao_verify_one_step_ctx(vec![
                    sym("bind"),
                    vec![vec![sym("a"), sym("!vec")], sym("b")],
                    vec![sym("values"), sym("v"), 1],
                    vec![sym("fx+"), sym("n"), 0]
                ], vec![
                    sym("bind"),
                    vec![vec![sym("a"), sym("!vec")], sym("b")],
                    vec![sym("values"), sym("v"), 1],
                    sym("n")
                ], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)).is_none() &&
                (xao_verify_one_step_ctx(vec![
                    sym("bind"),
                    vec![vec![sym("a"), vec![sym("fx+"), sym("n"), 0]], sym("b")],
                    vec![sym("values"), 1, 2],
                    sym("a")
                ], vec![sym("bind"), vec![vec![sym("a"), sym("n")], sym("b")], vec![sym("values"), 1, 2], sym("a")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)).is_none()
            )
        } else {
            None
        }
    } else {
        None
    };
    let r1 = xao_st_report("t7-values-and-typed-bind", if al_truthy(val_types_ok) {
        (if al_truthy(bind_prog_ok) { bind_ver_ok } else { None })
    } else {
        None
    }, if (al_truthy(val_types_ok) && al_truthy(bind_prog_ok) && al_truthy(bind_ver_ok)) {
        "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"
    } else {
        concat("val=", val_types_ok.to_string(), " prog=", bind_prog_ok.to_string(), " ver=", bind_ver_ok.to_string())
    });
    let opt_types_ok = if al_truthy(xao_builtin_type_ctor_p("?")) {
        if al_truthy(xao_type_expr_p_with(vec![sym("?"), sym("i64")], None, None)) {
            if al_truthy(xao_type_expr_p_with(vec![sym("?"), vec![sym("list"), sym("i64")]], None, None)) {
                if al_truthy(xao_type_expr_p_with(vec![sym("?"), vec![sym("?"), sym("i64")]], None, None)) {
                    if al_truthy(xao_type_expr_p_with(vec![sym("?"), sym("a")], tp_a, None)) {
                        (
                            (xao_type_expr_p_with(sym("?"), None, true)).is_none() &&
                            (
                                (xao_type_expr_p_with(vec![sym("?")], None, true)).is_none() &&
                                (
                                    (xao_type_expr_p_with(vec![sym("?"), sym("i64"), sym("str")], None, true)).is_none() &&
                                    (
                                        (xao_type_expr_p_with(vec![sym("?"), sym("!vec")], None, true)).is_none() &&
                                        (
                                            (xao_type_expr_p_with(vec![sym("?"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() &&
                                            (
                                                (xao_type_expr_p_with(vec![sym("?"), vec![sym("?"), sym("!vec")]], None, true)).is_none() &&
                                                (
                                                    (xao_split_ret_refinement_with(vec![sym("?"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("?"), vec![sym("list"), sym("i64")]], None)) &&
                                                    (
                                                        (xao_split_ret_refinement_with(vec![sym("?"), vec![sym("?"), sym("i64")]], None) == cons(vec![sym("?"), vec![sym("?"), sym("i64")]], None)) &&
                                                        (
                                                            (xao_split_ret_refinement_with(vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]], None) == cons(vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                            (
                                                                (xao_split_ret_refinement_with(vec![sym("option"), vec![sym("?"), sym("i64")]], None) == cons(vec![sym("option"), vec![sym("?"), sym("i64")]], None)) &&
                                                                (
                                                                    (xao_user_struct_ret_p(vec![sym("?"), sym("i64")])).is_none() &&
                                                                    (xao_user_struct_ret_p(vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]])).is_none()
                                                                )
                                                            )
                                                        )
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
    };
    let opt_src = concat("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n", "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n", "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n", "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n");
    let opt_exp = vec![
        vec![
            sym("def"),
            sym("q1"),
            vec![vec![sym("x"), vec![sym("?"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("?"), sym("i64")],
            vec![sym("if"), vec![sym("null"), sym("x")], None, sym("n")]
        ],
        vec![
            sym("def"),
            sym("q2"),
            vec![vec![sym("x"), vec![sym("?"), sym("i64")]]],
            sym("->"),
            vec![sym("?"), sym("i64")],
            vec![sym("fx+"), sym("x"), 0]
        ],
        vec![
            sym("def"),
            sym("q3"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
            sym("n")
        ],
        vec![
            sym("def"),
            sym("q4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("?"), vec![sym("?"), sym("i64")]],
            sym("n")
        ]
    ];
    let opt_prog_ok = xao_st_check_prog("t7-nullable-prog", opt_src, opt_exp, laws);
    let r2 = xao_st_report("t7-nullable-type", (if al_truthy(opt_types_ok) { opt_prog_ok } else { None }), "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected");
    let lam_val_ok = if al_truthy(xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], vec![sym("+"), sym("x"), sym("y")]])) {
        if al_truthy(xao_valid_lambda_form_p(vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("+"), sym("x"), sym("y")]
            ])) {
            if al_truthy(xao_valid_lambda_form_p(vec![sym("lambda"), None, sym("->"), vec![sym("?"), sym("i64")], None])) {
                if (xao_valid_lambda_form_p(vec![
                        sym("lambda"),
                        vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("funcall"), sym("f"), 1]
                    ])).is_none() {
                    if al_truthy(xao_valid_lambda_form_with_p(vec![
                            sym("lambda"),
                            vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("funcall"), sym("f"), 1]
                        ], ep_e)) {
                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")])).is_none() {
                            if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), vec![sym("!vec"), sym("i64")]]], sym("x")])).is_none() {
                                if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!i64-vec")]], sym("x")])).is_none() {
                                    if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")])).is_none() {
                                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), vec![sym("!vec"), sym("i64")], sym("x")])).is_none() {
                                            if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!i64-vec"), sym("x")])).is_none() {
                                                if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64")])).is_none() {
                                                    if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("?"), sym("x")])).is_none() {
                                                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), vec![sym("tuple")], sym("x")])).is_none() {
                                                            if al_truthy(xao_pure_expr_p(vec![
                                                                    sym("lambda"),
                                                                    vec![vec![sym("x"), sym("i64")], sym("y")],
                                                                    sym("->"),
                                                                    sym("i64"),
                                                                    vec![sym("+"), sym("x"), sym("y")]
                                                                ])) {
                                                                (
                                                                    (xao_pure_expr_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")])).is_none() &&
                                                                    (
                                                                        (xao_pure_expr_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")])).is_none() &&
                                                                        (
                                                                            (xao_total_expr_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")], HashMap::new(), HashMap::new())).is_none() &&
                                                                            (xao_total_expr_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")], HashMap::new(), HashMap::new())).is_none()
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
    let lam_src = concat("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n", "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n", "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n", "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n", "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n", "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n");
    let lam_exp = vec![
        vec![
            sym("def"),
            sym("l1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("fn"), vec![sym("i64"), sym("any")], sym("i64")],
            vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("l2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("fn"), vec![sym("i64")], vec![sym("tuple"), sym("i64"), sym("str")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("tuple"), sym("i64"), sym("str")],
                vec![sym("vec"), sym("n"), "a"]
            ]
        ],
        vec![
            sym("def"),
            sym("l3"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("x"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("l4"),
            None,
            vec![
                sym("lambda"),
                vec![vec![sym("fx+"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), 1, 2]
            ]
        ],
        vec![
            sym("def"),
            sym("l5"),
            vec![vec![sym("n"), sym("i64")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("!vec")]],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("l6"),
            vec![vec![sym("n"), sym("i64")]],
            vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), vec![sym("fx+"), sym("n"), 0]]
        ]
    ];
    let lam_prog_ok = xao_st_check_prog("t7-typed-lambda-prog", lam_src, lam_exp, laws);
    let lam_ver_ok = if al_truthy(xao_verify_one_step_ctx(vec![
            sym("lambda"),
            vec![vec![sym("x"), sym("i64")], sym("y")],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("n"), 0]
        ], vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)) {
        (
            (xao_verify_one_step_ctx(vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("tuple"), vec![sym("fx+"), sym("n"), 0], sym("str")],
                sym("x")
            ], vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("tuple"), sym("n"), sym("str")],
                sym("x")
            ], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)).is_none() &&
            (
                (xao_verify_one_step_ctx(vec![
                    sym("lambda"),
                    vec![vec![sym("x"), sym("!vec")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("fx+"), sym("n"), 0]
                ], vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("->"), sym("i64"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)).is_none() &&
                (
                    (xao_verify_one_step_ctx(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), vec![sym("fx+"), sym("n"), 0]], vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, HashMap::new(), iv_n)).is_none() &&
                    (
                        (!(head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))"))).is_none()) &&
                        (head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))"))).is_none()
                    )
                )
            )
        )
    } else {
        None
    };
    let r3 = xao_st_report("t7-typed-lambda", if al_truthy(lam_val_ok) {
        (if al_truthy(lam_prog_ok) { lam_ver_ok } else { None })
    } else {
        None
    }, "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected");
    let eff_hdr_ok = if al_truthy(xao_eparam_sym_p(sym("!e"))) {
        if al_truthy(xao_eparam_sym_p(sym("!eff1"))) {
            if xao_eparam_sym_p(sym("!")).is_none() {
                if xao_eparam_sym_p(sym("!io")).is_none() {
                    if xao_eparam_sym_p(sym("!fs-ro")).is_none() {
                        if xao_eparam_sym_p(sym("!pure")).is_none() {
                            if xao_eparam_sym_p(sym("!dyn")).is_none() {
                                if xao_eparam_sym_p(sym("!vec")).is_none() {
                                    if xao_eparam_sym_p(sym("!map")).is_none() {
                                        if xao_eparam_sym_p(sym("!i64-vec")).is_none() {
                                            if xao_eparam_sym_p(sym("!u8-vec")).is_none() {
                                                if xao_eparam_sym_p(sym("e")).is_none() {
                                                    if al_truthy(xao_fn_hdr_valid_p(vec![sym("f"), sym("!e")])) {
                                                        if (xao_fn_hdr_name(vec![sym("f"), sym("!e")]) == sym("f")) {
                                                            if (xao_fn_hdr_tparams(vec![sym("f"), sym("!e")])).is_none() {
                                                                if (xao_fn_hdr_eparams(vec![sym("f"), sym("!e")]) == vec![sym("!e")]) {
                                                                    if al_truthy(xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")])) {
                                                                        if (xao_fn_hdr_tparams(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]) == vec![sym("a"), sym("b")]) {
                                                                            if (xao_fn_hdr_eparams(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]) == vec![sym("!e1"), sym("!e2")]) {
                                                                                if (xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("a")])).is_none() {
                                                                                    if (xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("a")])).is_none() {
                                                                                        if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!e"), sym("!e")])).is_none() {
                                                                                            if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!e"), sym("!e")])).is_none() {
                                                                                                if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!io")])).is_none() {
                                                                                                    if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!pure")])).is_none() {
                                                                                                        if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!vec")])).is_none() {
                                                                                                            if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!")])).is_none() {
                                                                                                                if al_truthy(xao_type_hdr_valid_p(sym("box"))) {
                                                                                                                    if al_truthy(xao_type_hdr_valid_p(vec![sym("box"), sym("a")])) {
                                                                                                                        if (xao_type_hdr_valid_p(vec![sym("box"), sym("!e")])).is_none() {
                                                                                                                            if (xao_type_hdr_valid_p(vec![sym("box"), sym("a"), sym("!e")])).is_none() {
                                                                                                                                if (xao_type_hdr_valid_p(vec![sym("box"), sym("a"), sym("a")])).is_none() {
                                                                                                                                    if xao_type_hdr_valid_p(vec![sym("box")]).is_none() {
                                                                                                                                        if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), None], None, None, None)) {
                                                                                                                                            if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!pure")], None, None, None)) {
                                                                                                                                                if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!io")], None, None, None)) {
                                                                                                                                                    if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!io"), sym("!fs-ro")]], None, None, None)) {
                                                                                                                                                        if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("a")], sym("a"), sym("!e")], tp_a, ep_e, None)) {
                                                                                                                                                            if al_truthy(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("a")], sym("a"), vec![sym("!io"), sym("!e")]], tp_a, ep_e, None)) {
                                                                                                                                                                if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")], None, None, true)).is_none() {
                                                                                                                                                                    if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!io"), sym("!e")]], None, None, true)).is_none() {
                                                                                                                                                                        if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!pure"), sym("!io")]], None, ep_e, true)).is_none() {
                                                                                                                                                                            if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!vec")], None, ep_e, true)).is_none() {
                                                                                                                                                                                if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("foo")], None, ep_e, true)).is_none() {
                                                                                                                                                                                    if al_truthy(xao_valid_cap_spec_with_p(sym("!e"), ep_e)) {
                                                                                                                                                                                        if al_truthy(xao_valid_cap_spec_with_p(vec![sym("!io"), sym("!e")], ep_e)) {
                                                                                                                                                                                            (
                                                                                                                                                                                                (xao_valid_cap_spec_with_p(sym("!e"), None)).is_none() &&
                                                                                                                                                                                                (
                                                                                                                                                                                                    (xao_split_ret_refinement_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")], None, ep_e) == cons(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")], None)) &&
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (xao_split_ret_refinement_with_eff(vec![
                                                                                                                                                                                                            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                                                                                                                                                                                                            vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                                        ], None, ep_e) == cons(
                                                                                                                                                                                                            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                                                                                                                                                                                                            vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                                        )) &&
                                                                                                                                                                                                        (xao_split_ret_refinement_with_eff(vec![sym("option"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]], None, ep_e) == cons(vec![sym("option"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]], None))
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
    let eff_src = concat("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n", "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n", "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n", "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n");
    let eff_exp = vec![
        vec![
            sym("def"),
            vec![sym("apply1"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![sym("funcall"), sym("f"), sym("n")]
        ],
        vec![
            sym("def-"),
            vec![sym("apply2"), sym("a"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("a")], sym("a"), sym("!e")]],
                vec![sym("x"), sym("a")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("a"),
            vec![sym("!io"), sym("!e")],
            vec![sym("print"), vec![sym("fx+"), sym("n"), 0]],
            vec![sym("funcall"), sym("f"), sym("x")]
        ],
        vec![
            sym("defun"),
            vec![sym("make-fn"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("funcall"), sym("f"), sym("n")]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("bad-cap"), sym("!io")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("n"), 0]
        ],
        vec![
            sym("def"),
            vec![sym("bad-dup"), sym("!e"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("n"), 0]
        ]
    ];
    let eff_prog_ok = xao_st_check_prog("t7-effect-poly-prog", eff_src, eff_exp, laws);
    let eff_imp_forms = tail(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"));
    let eff_imp_map = xao_find_impure_defuns(eff_imp_forms);
    let eff_cert_p = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))");
    let eff_extra_ok = if eff_imp_map.contains_key(sym("poly-e")) {
        if (!eff_imp_map.contains_key(sym("pure-a"))) {
            if al_truthy(head(eff_cert_p)) {
                if al_truthy({
                        let (of, _sv, cr) = xao_optimize_program_cert_ex(tail(eff_cert_p), laws, 4, 250, true);
                        if (of == vec![
                                vec![
                                    sym("def"),
                                    vec![sym("poly-lean"), sym("!e")],
                                    vec![vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    sym("i64"),
                                    sym("!e"),
                                    sym("n")
                                ]
                            ]) {
                            xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_poly_lean_sound")
                        } else {
                            None
                        }
                    }) {
                    (
                        (!(head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))"))).is_none()) &&
                        (head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))"))).is_none()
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
    };
    let r4 = xao_st_report("t7-effect-fn-and-poly-headers", if al_truthy(eff_hdr_ok) {
        (if al_truthy(eff_prog_ok) { eff_extra_ok } else { None })
    } else {
        None
    }, "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and struct/data !e rejection verified");
    let ft_types_ok = if al_truthy(xao_builtin_type_ctor_p("future")) {
        if al_truthy(xao_builtin_type_ctor_p("tuple")) {
            if al_truthy(xao_known_field_type_p(sym("future"))) {
                if al_truthy(xao_type_expr_p_with(sym("future"), None, None)) {
                    if al_truthy(xao_type_expr_p_with(vec![sym("future"), sym("i64")], None, None)) {
                        if al_truthy(xao_type_expr_p_with(vec![sym("future"), vec![sym("list"), sym("i64")]], None, None)) {
                            if (xao_type_expr_p_with(vec![sym("future")], None, true)).is_none() {
                                if (xao_type_expr_p_with(vec![sym("future"), sym("i64"), sym("str")], None, true)).is_none() {
                                    if (xao_type_expr_p_with(vec![sym("future"), sym("!vec")], None, true)).is_none() {
                                        if (xao_type_expr_p_with(vec![sym("future"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() {
                                            if al_truthy(xao_type_expr_p_with(vec![sym("tuple"), sym("i64")], None, None)) {
                                                if al_truthy(xao_type_expr_p_with(vec![sym("tuple"), sym("i64"), sym("str"), sym("bool")], None, None)) {
                                                    if al_truthy(xao_type_expr_p_with(vec![sym("tuple"), vec![sym("?"), sym("i64")], vec![sym("future"), sym("str")]], None, None)) {
                                                        (
                                                            (xao_type_expr_p_with(sym("tuple"), None, true)).is_none() &&
                                                            (
                                                                (xao_type_expr_p_with(vec![sym("tuple")], None, true)).is_none() &&
                                                                (
                                                                    (xao_type_expr_p_with(vec![sym("tuple"), sym("!vec")], None, true)).is_none() &&
                                                                    (
                                                                        (xao_type_expr_p_with(vec![sym("tuple"), sym("i64"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() &&
                                                                        (
                                                                            (xao_split_ret_refinement_with(vec![sym("future"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("future"), vec![sym("list"), sym("i64")]], None)) &&
                                                                            (
                                                                                (xao_split_ret_refinement_with(vec![sym("future"), vec![sym("not"), vec![sym("null"), sym("result")]]], None) == cons(sym("future"), vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                (
                                                                                    (xao_split_ret_refinement_with(vec![vec![sym("future"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]], None) == cons(vec![sym("future"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                    (
                                                                                        (xao_split_ret_refinement_with(vec![sym("tuple"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("tuple"), vec![sym("list"), sym("i64")]], None)) &&
                                                                                        (
                                                                                            (xao_split_ret_refinement_with(vec![vec![sym("tuple"), sym("i64"), sym("str")], vec![sym("not"), vec![sym("null"), sym("result")]]], None) == cons(vec![sym("tuple"), sym("i64"), sym("str")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                            (
                                                                                                xao_user_struct_ret_p(sym("future")).is_none() &&
                                                                                                (
                                                                                                    (xao_user_struct_ret_p(vec![sym("future"), sym("i64")])).is_none() &&
                                                                                                    (
                                                                                                        (xao_user_struct_ret_p(vec![sym("tuple"), sym("i64"), sym("str")])).is_none() &&
                                                                                                        (
                                                                                                            (xao_pure_expr_p(vec![sym("future"), vec![sym("+"), 1, 2]])).is_none() &&
                                                                                                            (
                                                                                                                (xao_pure_expr_p(vec![sym("spawn-future"), vec![sym("+"), 1, 2]])).is_none() &&
                                                                                                                (xao_pure_expr_p(vec![sym("force"), sym("f")])).is_none()
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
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
    let ft_src = concat("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n", "(def f2 ((n i64)) -> future (future (fx* n 1)))\n", "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n", "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n");
    let ft_exp = vec![
        vec![
            sym("def"),
            sym("f1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("future"), sym("i64")],
            vec![sym("future"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("f2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("future"),
            vec![sym("future"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("f3"),
            vec![vec![sym("n"), sym("i64")], vec![sym("t1"), vec![sym("tuple"), sym("i64"), sym("str")]]],
            sym("->"),
            vec![sym("tuple"), sym("i64"), sym("str")],
            vec![sym("vec"), sym("n"), "x"]
        ],
        vec![
            sym("def"),
            sym("f4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("tuple"), sym("i64"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
            vec![sym("vec"), sym("n"), sym("n")]
        ]
    ];
    let ft_prog_ok = xao_st_check_prog("t7-future-tuple-prog", ft_src, ft_exp, laws);
    let r5 = xao_st_report("t7-future-and-tuple-types", (if al_truthy(ft_types_ok) { ft_prog_ok } else { None }), "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized");
    let empty_sym = string_to_symbol("");
    let h1_ok = if (xao_fn_hdr_valid_p(vec![sym("f"), empty_sym])).is_none() {
        if xao_fn_hdr_valid_p(empty_sym).is_none() {
            if (xao_fn_hdr_valid_p(vec![empty_sym, sym("a")])).is_none() {
                if xao_type_hdr_valid_p(empty_sym).is_none() {
                    if (xao_type_hdr_valid_p(vec![sym("box"), empty_sym])).is_none() {
                        if (xao_type_hdr_valid_p(vec![empty_sym, sym("a")])).is_none() {
                            {
                                let p_emp = xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n");
                                if al_truthy(head(p_emp)) {
                                    {
                                        let (of, _sv, _cr) = xao_optimize_program_guarded(tail(p_emp), laws, 4, 250, None, tmp_dir);
                                        (of == tail(p_emp))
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
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let m1_src = concat("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n", "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n", "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n", "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n", "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n");
    let m1_exp = vec![
        vec![
            sym("def"),
            sym("f1"),
            None,
            vec![
                sym("car"),
                vec![
                    sym("cons"),
                    42,
                    vec![
                        sym("lambda"),
                        vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                        sym("->"),
                        sym("i64"),
                        1
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("f2"),
            None,
            vec![
                sym("car"),
                vec![
                    sym("cons"),
                    42,
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("f3"),
            None,
            vec![
                sym("if"),
                vec![
                    sym("lambda"),
                    vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                    sym("->"),
                    sym("i64"),
                    1
                ],
                42,
                42
            ]
        ],
        vec![
            sym("def"),
            sym("f4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                vec![sym("values"), 1],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("f5"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![
                sym("bind"),
                vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                vec![sym("values"), 1],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("g-poly"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![
                sym("bind"),
                vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                vec![
                    sym("values"),
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("+"), sym("x"), 1]
                    ]
                ],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            vec![sym("h-poly"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![
                sym("fn"),
                vec![vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                sym("i64"),
                sym("!e")
            ],
            vec![
                sym("lambda"),
                vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                sym("->"),
                sym("i64"),
                vec![sym("funcall"), sym("f"), sym("n")]
            ]
        ]
    ];
    let m1_ok = if (xao_valid_typed_binders_p(vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]])).is_none() {
        if al_truthy(xao_valid_typed_binders_with_p(vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]], ep_e)) {
            if (xao_valid_lambda_form_p(vec![
                    sym("lambda"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")],
                    sym("x")
                ])).is_none() {
                if al_truthy(xao_valid_lambda_form_with_p(vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                        sym("x")
                    ], ep_e)) {
                    xao_st_check_prog("t7-m1-undeclared-eff-prog", m1_src, m1_exp, laws)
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
    let l1_ok = if al_truthy(xao_type_expr_p_with(vec![sym("struct"), sym("foo")], None, None)) {
        (
            (xao_type_expr_p_with(vec![sym("struct"), sym("!vec")], None, true)).is_none() &&
            (
                (xao_type_expr_p_with(vec![sym("struct"), sym("!e")], None, true)).is_none() &&
                (
                    (xao_type_expr_p_with_eff(vec![sym("struct"), sym("!e")], None, ep_e, true)).is_none() &&
                    (xao_type_expr_p_with(vec![sym("struct"), empty_sym], None, true)).is_none()
                )
            )
        )
    } else {
        None
    };
    let r6 = xao_st_report("t7-audit-regressions-h1-m1-l1", (if al_truthy(h1_ok) { (if al_truthy(m1_ok) { l1_ok } else { None }) } else { None }), if (al_truthy(h1_ok) && al_truthy(m1_ok) && al_truthy(l1_ok)) {
        "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"
    } else {
        concat("h1=", h1_ok.to_string(), " m1=", m1_ok.to_string(), " l1=", l1_ok.to_string())
    });
    if al_truthy(r1) {
        if al_truthy(r2) {
            if al_truthy(r3) {
                (if al_truthy(r4) { (if al_truthy(r5) { r6 } else { None }) } else { None })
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

/// Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
/// rewritten == verified == rcnt.
// !caps: (!io !fs-ro !try)
pub fn xao_st_check_guarded(name: Val, src: Val, expected_forms: Val, rcnt: i64, dir: Val, laws: Val) -> Val {
    let pres = xao_parse_program(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, sv, _cr) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir);
        xao_st_report(name, ((oforms == expected_forms) && ((al_at(sv, 1) == rcnt) && (al_at(sv, 2) == rcnt))), concat(format_program(xao_fl_dec(oforms)), " rewritten=", (al_at(sv, 1)).to_string(), " verified=", (al_at(sv, 2)).to_string()))
    }
}

/// Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
/// rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
// !caps: (!io !fs-ro !try)
pub fn xao_st_kept_guarded(name: Val, src: Val, dir: Val, laws: Val) -> Val {
    let pres = xao_parse_program(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (of1, sv1, _c1) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir);
        let (of2, sv2, cr2) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, true, dir);
        xao_st_report(name, (
            (of1 == tail(pres)) &&
            (
                (of2 == tail(pres)) &&
                ((al_at(sv1, 1) == 0) && ((al_at(sv1, 2) == 0) && ((al_at(sv2, 1) == 0) && cr2.is_none())))
            )
        ), concat(format_program(xao_fl_dec(of1)), " rewritten=", (al_at(sv1, 1)).to_string()))
    }
}

/// Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
/// def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_syntax_slots(laws: Val, tmp_dir: Val) -> Val {
    xao_all_pass(xao_st_kept_guarded("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-literals", "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-verbatim", "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))", tmp_dir, laws), xao_st_check_guarded("opt1-dyn-head-args-opt", "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("and"), vec![sym("y"), sym("i64")]],
            vec![vec![sym("if"), true, sym("and"), sym("and")], sym("y"), 20]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-requires", "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-after-ret-and-cap", "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-after-contract", "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)", tmp_dir, laws), xao_st_check_guarded("opt2-hdr-rest-still-opt", "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))", vec![
        vec![sym("def"), sym("requires"), vec![sym("s")], sym("!io"), vec![sym("print"), sym("s")], None],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("!io"),
            vec![sym("if"), true, vec![sym("requires"), "S"], vec![sym("requires"), "S"]],
            sym("x")
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))", tmp_dir, laws), xao_st_kept_guarded("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))", tmp_dir, laws), xao_st_kept_guarded("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))", tmp_dir, laws), xao_st_kept_guarded("opt3-recv-match-when", "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))", tmp_dir, laws), xao_st_check_guarded("opt3-match-rest-still-opt", "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym(":when"), vec![sym("x"), sym("i64")]],
            vec![
                sym("match"),
                1,
                vec![sym("_"), vec![sym("if"), true, sym(":when"), sym(":when")], sym("x"), 42]
            ]
        ]
    ], 1, tmp_dir, laws), xao_st_check_guarded("opt3-guarded-body-free", "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym(":when"), vec![sym("x"), sym("i64")]],
            vec![sym("match"), 1, vec![sym("_"), sym(":when"), true, sym(":when"), sym("x")]]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))", tmp_dir, laws), xao_st_kept_guarded("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))", tmp_dir, laws), xao_st_check_guarded("opt3-cond-test-still-opt", "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            vec![sym("cond"), vec![vec![sym(">"), sym("x"), 0], 1], vec![true, 2]]
        ]
    ], 1, tmp_dir, laws))
}

/// Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
/// clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
// !caps: (!io !fs !try)
pub fn xao_st_test_macro_guard_2(laws: Val, tmp_dir: Val) -> Val {
    let libd = xao_path_join(tmp_dir, "o4lib");
    let _m1 = sys_mkdir(libd);
    let _w1 = write_file(xao_path_join(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n");
    let _w2 = write_file(
        xao_path_join(tmp_dir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    );
    let _w3 = write_file(
        xao_path_join(tmp_dir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    );
    let _w4 = write_file(xao_path_join(tmp_dir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n");
    let _w5 = write_file(
        xao_path_join(tmp_dir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    );
    let _w6 = write_file(
        xao_path_join(tmp_dir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    );
    let o9_path = xao_path_join(tmp_dir, "o9main.aln");
    let _w7 = write_file(o9_path, "(import o9mq)\n(def main () (qi (->>)))\n");
    let o9b_path = xao_path_join(tmp_dir, "o9miss.aln");
    let _w8 = write_file(o9b_path, "(import o9nosuch)\n(def main () (foo (->>)))\n");
    let o4_src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))";
    let o4_p = xao_parse_program(o4_src);
    let o4_lean_ok = if al_truthy(head(o4_p)) {
        {
            let (_of, sv, cr) = xao_optimize_program_guarded(tail(o4_p), laws, 4, 250, true, tmp_dir);
            let lean = xao_emit_lean_proof_text(cr, laws);
            (
                (al_at(sv, 0) == 2) &&
                (
                    (al_at(sv, 1) == 0) &&
                    (
                        (al_at(sv, 2) == 0) &&
                        (cr.is_none() && (!(al_truthy(xao_str_contains_p(lean, "theorem opt_f_sound")))))
                    )
                )
            )
        }
    } else {
        None
    };
    let o4_lib_p = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))");
    let o4_lib_ok = if al_truthy(head(o4_lib_p)) {
        {
            let (of, sv, _cr) = xao_optimize_program_guarded_ex(tail(o4_lib_p), laws, 4, 250, None, tmp_dir, vec![libd]);
            (
                (of == vec![
                    vec![sym("import"), sym("o4ext")],
                    vec![
                        sym("def"),
                        sym("f"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("fx*"), sym("x"), 8]
                    ],
                    vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                ]) &&
                (al_at(sv, 1) == 1)
            )
        }
    } else {
        None
    };
    let o9_file = xao_parse_program_file(o9_path, None);
    let o9_miss = xao_parse_program_file(o9b_path, None);
    let big_src = concat("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))", " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))");
    xao_all_pass(xao_st_report("opt4-strict-lean-honest", o4_lean_ok, "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"), xao_st_kept_guarded("opt4-strict-car", o4_src, tmp_dir, laws), xao_st_kept_guarded("opt4-strict-plus", "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-fxmul", "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-in-module", "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))", tmp_dir, laws), xao_st_kept_guarded("opt4-unresolved-import", "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))", tmp_dir, laws), xao_st_report("opt4-lib-dir-import-shadows", o4_lib_ok, "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"), xao_st_kept_guarded("opt5-ext-module-macro-call", "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt6-case-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))", tmp_dir, laws), xao_st_kept_guarded("opt6-cond-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))", tmp_dir, laws), xao_st_kept_guarded("opt6-let-quote-binding", "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))", tmp_dir, laws), xao_st_check_guarded("opt6-other-defs-still-opt", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))", vec![
        vec![
            sym("defmacro"),
            sym("mym"),
            vec![sym("x")],
            vec![sym("list"), vec![sym("quote"), sym("quote")], sym("x")]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![sym("k")],
            vec![
                sym("case"),
                sym("k"),
                vec![sym("quote"), vec![sym("mym"), vec![sym("fx+"), 1, 2]]],
                vec![sym("else"), 0]
            ]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt7-kept-sentinel-swap", "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))", tmp_dir, laws), xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", big_src, tmp_dir, laws), xao_st_check_guarded("opt7-positional-restore", "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))", vec![
        vec![sym("defmacro"), sym("idm"), vec![sym("x")], sym("x")],
        vec![
            sym("module"),
            sym("a"),
            vec![sym("export"), sym("f"), sym("g")],
            vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("idm"), vec![sym("+"), sym("x"), 1]]],
            vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
        ],
        vec![
            sym("module"),
            sym("b"),
            vec![sym("export"), sym("f")],
            vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("idm"), sym("x")]],
            vec![sym("def"), sym("h"), vec![vec![sym("z"), sym("i64")]], sym("->"), sym("i64"), sym("z")]
        ]
    ], 2, tmp_dir, laws), xao_st_kept_guarded("opt8-dotted-qq", "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))", tmp_dir, laws), xao_st_kept_guarded("opt8-nested-dotted-qq", "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))", tmp_dir, laws), xao_st_kept_guarded("opt8-defmacro-dotted-rest", "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))", tmp_dir, laws), xao_st_report("opt8-improper-still-rejected", (
        (head(xao_parse_program("(def f (x) `(a ,(b . c)))"))).is_none() &&
        (
            (head(xao_parse_program("(def f () (quote a . 1.5))"))).is_none() &&
            (
                (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))).is_none() &&
                (
                    (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))).is_none() &&
                    (
                        (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))).is_none() &&
                        (
                            (head(xao_parse_program("(def f (x) `(a ,@(list . x)))"))).is_none() &&
                            (
                                (head(xao_parse_program("(defmacro m (a . 5) a)"))).is_none() &&
                                (
                                    (head(xao_parse_program("(def f (a . rest) a)"))).is_none() &&
                                    (
                                        (head(xao_parse_program("(def f (x) `(a (unquote . x)))"))).is_none() &&
                                        (
                                            (head(xao_parse_program("(def f (x) (quasiquote . x))"))).is_none() &&
                                            (
                                                (head(xao_parse_program("quote (a . b)"))).is_none() &&
                                                (head(xao_parse_program("quasiquote (def f (x) (a . b))"))).is_none()
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    ), "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"), xao_st_kept_guarded("opt9-thread-in-macro-arg", "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))", tmp_dir, laws), xao_st_kept_guarded("opt9-thread-macro-in-step-args", "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))", tmp_dir, laws), xao_st_report("opt9-thread-macro-step-head-is-code", (head(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))"))).is_none(), "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"), xao_st_kept_guarded("opt9-thread-in-module-macro", "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))", tmp_dir, laws), xao_st_report("opt9-thread-outside-macro-rejected", (
        (head(xao_parse_program("(def g (x) x) (def f () (g (->>)))"))).is_none() &&
        (head(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))"))).is_none()
    ), "malformed ->> in ordinary code still rejected"), xao_st_report("opt9-cli-imported-macro-and-fail-closed", if al_truthy(head(o9_file)) {
        if al_truthy(head(o9_miss)) {
            {
                let (of, _sv, _cr) = xao_optimize_program_guarded_res(al_at(tail(o9_miss), 0), laws, 4, 250, None, al_at(tail(o9_miss), 1));
                (of == al_at(tail(o9_miss), 0))
            }
        } else {
            None
        }
    } else {
        None
    }, "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"), xao_st_report("opt9-fail-closed-still-checks-code", if (head(xao_parse_program("(import o9nosuch) (def f () (->>))"))).is_none() {
        if (head(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))"))).is_none() {
            head(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
        } else {
            None
        }
    } else {
        None
    }, "under fail-closed guards ->> is still validated outside possible macro calls"))
}

/// Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
/// contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
/// reverted custom-law rewrites keep honest stats.
// !caps: (!io !fs !try)
pub fn xao_st_test_redteam_fixes(laws: Val, tmp_dir: Val) -> Val {
    let _w1 = write_file(
        xao_path_join(tmp_dir, "o10typ.aln"),
        concat("(module o10typ (export helper) (def helper () 1))\n", "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    );
    let _w2 = write_file(
        xao_path_join(tmp_dir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    );
    let o11_path = xao_path_join(tmp_dir, "o11main.aln");
    let _w3 = write_file(o11_path, "(import o11mq)\n(def main () (cp (1 . 2)))\n");
    let o11 = xao_parse_program_file(o11_path, None);
    let cl = xao_parse_law_forms(vec![
        vec![sym("law"), sym("to-else"), vec![sym("x")], vec![sym("cons"), sym("x"), 1], sym("else")],
        vec![sym("law"), sym("to-when"), vec![sym("x")], vec![sym("cons"), sym("x"), 2], sym(":when")]
    ]);
    let claws = (if al_truthy(head(cl)) { xao_append_fast(laws, tail(cl)) } else { laws });
    let cs_p = xao_parse_program(concat("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n", "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"));
    let cs_ok = if al_truthy(head(cl)) {
        if al_truthy(head(cs_p)) {
            {
                let (of, sv, _cr) = xao_optimize_program_guarded(tail(cs_p), claws, 4, 250, None, tmp_dir);
                (
                    (of == vec![
                        vec![
                            sym("def"),
                            sym("f"),
                            vec![vec![sym("x"), sym("i64")]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("cond"), vec![vec![sym("cons"), 0, 1], sym("x")], vec![true, 2]]
                        ],
                        vec![
                            sym("def"),
                            sym("g"),
                            vec![vec![sym("x"), sym("i64")]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("match"), 1, vec![sym("_"), vec![sym("cons"), 0, 2], sym("x"), 42], vec![sym("_"), 99]]
                        ]
                    ]) &&
                    ((al_at(sv, 1) == 2) && ((al_at(sv, 2) == 2) && (al_at(sv, 5) == 0)))
                )
            }
        } else {
            None
        }
    } else {
        None
    };
    xao_all_pass(xao_st_kept_guarded("rev1-type-macro-local", "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("rev1-type-macro-imported", "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("rev1-type-macro-generates-macro", "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))", tmp_dir, laws), xao_st_kept_guarded("rev2-single-form-contract-in-module", "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))", tmp_dir, laws), xao_st_kept_guarded("rev2-single-form-requires-decreases", "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-typed-let", "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-ho-arg", "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-pmap-xa-try", "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))", tmp_dir, laws), xao_st_check_guarded("rev3-lambda-unmoved-still-opt", "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("y"), sym("i64")]],
            vec![sym("list"), vec![sym("lambda"), vec![sym("x")], sym("x")], sym("y")]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-macro-arg", "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))", tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-toplevel-macro-arg", "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))", tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-case-key-and-pattern", "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))", tmp_dir, laws), xao_st_report("rev4-dotted-code-still-rejected", (
        (head(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))"))).is_none() &&
        (
            (head(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))"))).is_none() &&
            (
                (head(xao_parse_program("(def f (x) (match x (_ (a . b))))"))).is_none() &&
                (
                    (head(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))"))).is_none() &&
                    (
                        (head(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))"))).is_none() &&
                        (head(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))"))).is_none()
                    )
                )
            )
        )
    ), "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"), xao_st_report("rev4-cli-imported-macro-dotted-arg", head(o11), "a resolved imported macro may take dotted data"), xao_st_report("rev6-reverted-custom-law-stats", cs_ok, "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0"))
}

/// Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
/// macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_r2_fixes(laws: Val, tmp_dir: Val) -> Val {
    let _w1 = write_file(
        xao_path_join(tmp_dir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    );
    let secret = xao_path_join(tmp_dir, "o12secret.aln");
    let _w2 = write_file(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n");
    let _c1 = sys_exec(vec!["/bin/chmod", "000", secret], "");
    let rd_ok = al_eq(al_at(xa_try(
        (|| {
            read_file(secret)
        })
    ), 0), sym("ok"));
    let pf = xao_parse_program_file(secret, None);
    let lf = xao_load_laws_file(secret);
    let f7_ok = if al_truthy(rd_ok) {
        rd_ok
    } else {
        (
            head(pf).is_none() &&
            (
                (tail(pf) == concat("cannot read file: ", secret)) &&
                (head(lf).is_none() && (tail(lf) == concat("cannot read file: ", secret)))
            )
        )
    };
    let _c2 = sys_exec(vec!["/bin/chmod", "600", secret], "");
    let par_src = concat("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n", "(def a2 ((x i64)) -> i64 (fx* x 8))\n", "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n", "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n", "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n");
    let par_exp = vec![
        vec![sym("defmacro"), sym("idm"), vec![sym("x")], sym("x")],
        vec![sym("def"), sym("a1"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p1"), vec![sym("x")], vec![sym("idm"), vec![sym("fx+"), 1, 2]]],
        vec![
            sym("def"),
            sym("a2"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fxshl"), sym("x"), 3]
        ],
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("p2"), sym("a3")],
            vec![sym("def"), sym("p2"), vec![sym("x")], vec![sym("idm"), sym("x")]],
            vec![sym("def"), sym("a3"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), 0]
        ],
        vec![sym("def"), sym("a4"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p3"), None, vec![sym("idm"), 7]],
        vec![
            sym("def"),
            sym("a5"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("x"), 1]
        ],
        vec![sym("def"), sym("a6"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p4"), vec![sym("x")], vec![sym("idm"), vec![sym("fx*"), sym("x"), 4]]]
    ];
    let par_p = xao_parse_program(par_src);
    let par_ok = if al_truthy(head(par_p)) {
        if (tail(par_p).len() >= 8) {
            {
                let (of, sv, _cr) = xao_optimize_program_guarded(tail(par_p), laws, 4, 250, None, tmp_dir);
                ((of == par_exp) && ((al_at(sv, 1) == 6) && (al_at(sv, 2) == 6)))
            }
        } else {
            None
        }
    } else {
        None
    };
    let mm_forms = vec![
        vec![sym("defmacro"), sym("m"), vec![sym("x")], sym("x")],
        vec![sym("def"), sym("f"), None, vec![sym("m"), 1]],
        vec![
            sym("module"),
            sym("m"),
            vec![sym("def"), sym("g"), None, vec![sym("m"), 2]],
            vec![sym("def"), sym("h"), None, 3]
        ]
    ];
    let mm_macros = map_put(HashMap::new(), sym("m"), true);
    let mm_ok = {
        let (pforms, _n) = xao_mg_protect_loop(mm_forms, mm_macros, None, 0);
        if al_truthy(head(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None))) {
            if (tail(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)) == mm_forms) {
                if (head(xao_mg_restore_loop(mm_forms, tail(pforms), mm_macros, None))).is_none() {
                    if (head(xao_mg_restore_loop(mm_forms, vec![
                            head(pforms),
                            nth(1, pforms),
                            vec![sym("module"), sym("m"), vec![sym("def"), sym("g"), None, 1]]
                        ], mm_macros, None))).is_none() {
                        if (head(xao_mg_restore_loop(mm_forms, vec![
                                head(pforms),
                                nth(1, pforms),
                                vec![
                                    sym("module"),
                                    sym("n"),
                                    vec![sym("def"), sym("g"), None, 1],
                                    vec![sym("def"), sym("h"), None, 3]
                                ]
                            ], mm_macros, None))).is_none() {
                            if (head(xao_mg_restore_loop(mm_forms, xao_append_fast(pforms, vec![vec![sym("def"), sym("extra"), None, 1]]), mm_macros, None))).is_none() {
                                {
                                    let (kf, ksv, kcr) = xao_guard_keep_all(mm_forms);
                                    ((kf == mm_forms) && ((al_at(ksv, 1) == 0) && ((al_at(ksv, 2) == 0) && kcr.is_none())))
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
    };
    xao_all_pass(xao_st_kept_guarded("r2-f1-vec-pvec-tag", "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-struct-tag", "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-adt-tag-const-fold", "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))", tmp_dir, laws), xao_st_check_guarded("r2-f1-vec-other-slots-still-opt", "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("y"), sym("i64")]],
            vec![
                sym("list"),
                vec![sym("vec"), vec![sym("quote"), sym("__pvec")], sym("y"), 2, 3, 4],
                vec![sym("vec"), sym("y"), vec![sym("fxshl"), sym("y"), 1]]
            ]
        ]
    ], 1, tmp_dir, laws), xao_st_kept("r2-f2-and-true-kept", vec![sym("and"), true, sym("x")], laws), xao_st_kept("r2-f2-or-false-kept", vec![sym("or"), None, sym("x")], laws), xao_st_kept("r2-f2-and-false-kept", vec![sym("and"), None, sym("x")], laws), xao_st_kept("r2-f2-or-true-kept", vec![sym("or"), true, sym("x")], laws), xao_st_kept("r2-f2-car-cons-kept", vec![sym("car"), vec![sym("cons"), "bad", 0]], laws), xao_st_kept("r2-f2-cdr-cons-kept", vec![sym("cdr"), vec![sym("cons"), 0, "bad"]], laws), xao_st_kept("r2-f2-append-nil-kept", vec![sym("append"), None, vec![sym("list"), 1]], laws), xao_st_kept("r2-f2-generic-fold-kept", vec![sym("list"), vec![sym("+"), 1, 2], vec![sym("-"), 0, 5], vec![sym("*"), 62, 65536]], laws), xao_st_kept("r2-f2-if-mixed-kept", vec![
        sym("list"),
        vec![sym("if"), true, "s", 0],
        vec![sym("if"), true, true, 0],
        vec![sym("if"), None, 0, sym("two")],
        vec![sym("if"), true, bigint("99999999999999999999"), 1]
    ], laws), xao_st_check_opt("r2-f2-if-same-class-int", vec![sym("if"), true, 1, 2], 1, laws), xao_st_check_opt("r2-f2-if-same-class-str", vec![sym("if"), None, "a", "b"], "b", laws), xao_st_check_prog("r2-f2-typed-arith-kept", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("c"), vec![sym("y"), sym("i64")]],
            vec![
                sym("if"),
                sym("c"),
                vec![
                    sym("list"),
                    vec![sym("string-length"), vec![sym("+"), sym("y"), 0]],
                    vec![sym("string-length"), vec![sym("*"), sym("y"), 1]],
                    vec![sym("string-length"), vec![sym("-"), sym("y"), sym("y")]],
                    vec![sym("string-length"), vec![sym("-"), vec![sym("+"), sym("y"), 1], 1]]
                ],
                7
            ]
        ]
    ], laws), xao_st_check_prog("r2-f2-if-fix-vars", "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ],
        vec![
            sym("def"),
            sym("g"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("len"), "ab"]
        ],
        vec![
            sym("def"),
            sym("h"),
            vec![vec![sym("x"), sym("i64")], sym("z")],
            vec![sym("if"), true, sym("x"), sym("z")]
        ]
    ], laws), xao_st_report("r2-f2-verifier-rejects-narrowing", if (xao_verify_rewrite(vec![sym("car"), vec![sym("cons"), 1, 2]], 1, vec![vec![vec![sym("car"), vec![sym("cons"), 1, 2]], 1, sym("car-cons"), sym("fwd")]], laws)).is_none() {
        if (xao_verify_rewrite(vec![sym("+"), 1, 2], 3, vec![vec![vec![sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], laws)).is_none() {
            if (xao_verify_rewrite(vec![sym("if"), true, "s", 0], "s", vec![vec![vec![sym("if"), true, "s", 0], "s", sym("if-true"), sym("fwd")]], laws)).is_none() {
                if al_truthy(xao_verify_rewrite(vec![sym("if"), true, 1, 2], 1, vec![vec![vec![sym("if"), true, 1, 2], 1, sym("if-true"), sym("fwd")]], laws)) {
                    xao_verify_rewrite(vec![sym("fx+"), 1, 2], 3, vec![vec![vec![sym("fx+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], laws)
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
    }, "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"), xao_st_report("r2-f3-vector-macro-args", if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))"))) {
        if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))"))) {
            if al_truthy(head(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))"))) {
                (head(xao_parse_program("(def f () `#(,(foo (->>))))"))).is_none()
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }, "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"), xao_st_report("r2-f4-dotted-float-tails", if (head(xao_parse_program("(def f () (quote a . 1.5))"))).is_none() {
        if (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))).is_none() {
            if (head(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))"))).is_none() {
                if (head(xao_parse_program("(def f () (quasiquote a . 1.5))"))).is_none() {
                    if (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))).is_none() {
                        if (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))).is_none() {
                            if al_truthy(head(xao_parse_program("(def f () (quote (a . 1.5)))"))) {
                                head(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"))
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
    }, "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"), xao_st_kept_guarded("r2-f5-ext-vector-macro-generator", "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("r2-f5-local-vector-macro-generator", "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_report("r2-f6-single-cap-slot", if (head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)"))).is_none() {
        if (head(xao_parse_program("(def f () -> i64 !io (->>) 42)"))).is_none() {
            if al_truthy(head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)"))) {
                if al_truthy(head(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))"))) {
                    head(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"))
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
    }, "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"), xao_st_report("r2-f7-unreadable-inputs", f7_ok, if al_truthy(rd_ok) {
        "running as a user who can read mode-000 files; clean-error path not exercised"
    } else {
        "unreadable --file and --laws inputs give a clean cannot-read error"
    }), xao_st_report("r2-f8-parallel-lockstep-restore", par_ok, "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"), xao_st_report("r2-f8-restore-mismatch-fails-closed", mm_ok, "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms"))
}

/// Self-test review round 3: the declared-return root exception (cancel-demo in plain and Lean-cert mode, no exception
/// without a plain matching return type or below the root), trivial dropped if branches, and the run_verify live module.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_r3_root(laws: Val, tmp_dir: Val) -> Val {
    let cd_src = "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))";
    let cd_exp = vec![
        vec![
            sym("def"),
            sym("cancel-demo"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ]
    ];
    let cd_p = xao_parse_program(cd_src);
    let cd_lean_ok = if al_truthy(head(cd_p)) {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(cd_p), laws, 4, 250, true, tmp_dir);
            if (of == cd_exp) {
                if (al_at(sv, 1) == 1) {
                    if (al_at(sv, 2) == 1) {
                        xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_cancel_demo_sound")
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
    let oc_src = concat("(def factor-demo ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def strength-demo ((x i64)) -> i64 (fx* x 8))\n", "(def dead-branch-demo ((c bool) (x i64) (y i64)) -> i64 (+ (if t x y) (if c y y)))\n", "(def let-demo ((x i64) (y i64)) -> i64 (let* ((a (+ x 0)) (b (fx* a 4))) (- (+ b y) y)))\n", "(def strict-let-demo (x) (let ((a (car x))) (if a 1 1)))\n");
    let oc_p = xao_parse_program(oc_src);
    let oc_lean = if al_truthy(head(oc_p)) {
        {
            let (_of, sv, cr) = xao_optimize_program_guarded(tail(oc_p), laws, 4, 250, true, tmp_dir);
            if ((al_at(sv, 1) == 6) && (al_at(sv, 2) == 6)) {
                xao_emit_lean_proof_text(cr, laws)
            } else {
                ""
            }
        }
    } else {
        ""
    };
    let oc_thm_ok = if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cert_laws_certified")) {
        if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cert_steps_certified")) {
            if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_factor_demo_sound")) {
                if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cancel_demo_sound")) {
                    if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_strength_demo_sound")) {
                        if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_dead_branch_demo_sound")) {
                            if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_let_demo_sound")) {
                                if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_strict_let_demo_sound")) {
                                    xao_str_contains_p(oc_lean, "(by exact isFixRes_evalFxShl _ _)")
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
    let iv = map_put(map_put(HashMap::new(), sym("x"), sym("fix")), sym("y"), sym("fix"));
    let lm = xao_build_law_map(laws);
    let st1 = vec![
        vec![
            vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")],
            sym("x"),
            sym("sub-add-cancel"),
            sym("fwd")
        ]
    ];
    let st2 = vec![
        vec![
            vec![sym("list"), vec![sym("+"), sym("x"), 0]],
            vec![sym("list"), sym("x")],
            sym("add-zero-r"),
            sym("fwd")
        ]
    ];
    let vk_ok = if al_truthy(xao_verify_chain_loop_k(vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, HashMap::new(), iv, sym("i64"))) {
        if (xao_verify_chain_loop_k(vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, HashMap::new(), iv, None)).is_none() {
            if (xao_verify_chain_loop_k(vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, HashMap::new(), iv, sym("str"))).is_none() {
                if (xao_verify_chain_loop_k(vec![sym("list"), vec![sym("+"), sym("x"), 0]], vec![sym("list"), sym("x")], st2, lm, None, HashMap::new(), iv, sym("i64"))).is_none() {
                    if al_truthy(xao_verify_chain_loop_k(vec![sym("+"), 1, 2], 3, vec![vec![vec![sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], lm, None, HashMap::new(), iv, sym("i64"))) {
                        (xao_verify_chain_loop_k(vec![sym("+"), 1, 2], 3, vec![vec![vec![sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], lm, None, HashMap::new(), iv, sym("str"))).is_none()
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
    xao_all_pass(xao_st_check_guarded("r3-root-cancel-demo", cd_src, cd_exp, 1, tmp_dir, laws), xao_st_report("r3-root-cancel-demo-lean", cd_lean_ok, "cancel-demo rewritten and certified (opt_cancel_demo_sound) in Lean-cert mode"), xao_st_kept_guarded("r3-root-no-return-type", "(def cancel-demo ((x i64) (y i64)) (- (+ x y) y))", tmp_dir, laws), xao_st_kept_guarded("r3-root-mismatched-type", "(def cancel-demo ((x i64) (y i64)) -> str (- (+ x y) y))", tmp_dir, laws), xao_st_kept_guarded("r3-root-excluded-defs", concat("(def f1 ((x i64) (y i64)) -> i64 1 (- (+ x y) y)) (def (f2 a) ((x i64) (y i64) (z a)) -> i64 (- (+ x y) y))", " (def f3 ((x i64) (y i64)) -> i64 (ensures (> result 0)) (- (+ x y) y))", " (def f4 ((x i64) (y i64)) -> (i64 (> result 0)) (- (+ x y) y)) (def f5 ((x i64) (y i64)) -> bool (- (+ x y) y))"), tmp_dir, laws), xao_st_check_guarded("r3-root-forms", concat("(def a () -> i64 (+ 1 2)) (def b ((x i64)) -> int (car (cons x 0))) (def c () -> string (and t \"s\"))", " (def e () -> symbol (car (cons (quote q) 0))) (def g ((x i64)) -> fixnum (* x 1))"), vec![
        vec![sym("def"), sym("a"), None, sym("->"), sym("i64"), 3],
        vec![sym("def"), sym("b"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("int"), sym("x")],
        vec![sym("def"), sym("c"), None, sym("->"), sym("string"), "s"],
        vec![sym("def"), sym("e"), None, sym("->"), sym("symbol"), vec![sym("quote"), sym("q")]],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("fixnum"), sym("x")]
    ], 5, tmp_dir, laws), xao_st_check_text("r3-root-float", "(def d () -> float (or nil 1.5)) (def k () -> f64 (+ 1.5 0))", "(def d nil -> float 1.5)\n\n(def k nil -> f64 (+ 1.5 0))\n", laws), xao_st_kept_guarded("r3-root-kept-cases", concat("(def a () (+ 1 2)) (def b () -> str (+ 1 2)) (def c ((x i64) (y i64)) -> i64 (car (cons x (fx+ y 1))))", " (def d ((x i64)) -> i64 (if t x \"s\")) (def e ((x i64) (c bool)) -> i64 (if c (+ x 0) x))", " (def f ((x i64)) -> i64 (list (+ x 0))) (def g () -> i64 (car (cons 1 undefined-var)))"), tmp_dir, laws), xao_st_report("r3-root-verifier", vk_ok, "root narrowing and generic folds verify only on the whole expression with the declared class; nested narrowing never"), xao_st_kept_guarded("r3-if-drop-trivial", "(def f () (if t 1 (fx+ undefined 1))) (def g ((x i64)) (if nil (fx+ x 1) 5))", tmp_dir, laws), xao_st_report("r3-live-module-8-theorems", oc_thm_ok, "run_verify live module: rewritten=6 verified=6 with all 8 required theorems and a direct fx closure guard"), if (oc_lean.len() == 0) {
        xao_st_report("r3-live-module-lean-kernel", None, "no certificate emitted")
    } else {
        xao_st_lean_kernel_check_named("r3-live-module-lean-kernel", oc_lean, tmp_dir)
    })
}

/// Locate a trusted Lean 4 executable like alien-verify does (PATH hit, else an owner-verified ~/.local or ~/.elan
/// install); nil when absent.
// !caps: (!fs-ro !exec)
pub fn xao_st_probe_lean() -> Val {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd], "");
    let out = nth(1, ex);
    if ((out.len() > 0) && (al_at(out, 0) == 47) && al_truthy(xao_executable_p(out))) {
        out
    } else {
        None
    }
}

/// bench/verify/alien_opt_rules.lean of the checkout this binary was built in, or nil.
// !caps: (!fs-ro !exec)
pub fn xao_st_rules_file() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "");
    let path = nth(1, ex);
    let cand = if ((head(ex) == 0) && (path.len() > 0) && (al_at(path, 0) == 47)) {
        xao_path_join(xao_dirname(xao_dirname(path)), "bench/verify/alien_opt_rules.lean")
    } else {
        None
    };
    if ((!cand.is_none()) && al_truthy(xao_regular_file_p(cand))) {
        cand
    } else {
        None
    }
}

/// Kernel-check an emitted certificate with lean against the checkout's alien_opt_rules.lean ([SKIP] without lean or
/// the rules file): build the rules olean in tmp-dir, then require exit 0 and no sorry.
// !caps: (!io !fs !exec !try)
pub fn xao_st_lean_kernel_check(lean_txt: Val, tmp_dir: Val) -> Val {
    xao_st_lean_kernel_check_named("opt-e2e-lean-kernel", lean_txt, tmp_dir)
}

/// xao-st-lean-kernel-check reporting under a given test name (each call uses its own scratch subdirectory).
// !caps: (!io !fs !exec !try)
pub fn xao_st_lean_kernel_check_named(name: Val, lean_txt: Val, tmp_dir: Val) -> Val {
    let lean = xao_st_probe_lean();
    let rules = xao_st_rules_file();
    if lean.is_none() {
        print(concat("[SKIP] ", name, ": lean not found"));
        true
    } else if rules.is_none() {
        print(concat("[SKIP] ", name, ": bench/verify/alien_opt_rules.lean not found"));
        true
    } else {
        let ldir = xao_path_join(tmp_dir, concat("leanchk-", name));
        let _m = sys_mkdir(ldir);
        let rl = xao_path_join(ldir, "alien_opt_rules.lean");
        let _w1 = write_file(rl, read_file(rules));
        let c1 = sys_exec(vec![lean, "-R", ldir, "-o", xao_path_join(ldir, "alien_opt_rules.olean"), rl], "");
        let cp = xao_path_join(ldir, "cert.lean");
        let _w2 = write_file(cp, lean_txt);
        let c2 = if (head(c1) == 0) {
            sys_exec(vec!["/bin/sh", "-c", "LEAN_PATH=\"$1\" exec \"$2\" \"$3\"", "sh", ldir, lean, cp], "")
        } else {
            c1
        };
        let out = nth(1, c2);
        let ok = ((head(c1) == 0) && ((head(c2) == 0) && (!(al_truthy(xao_str_contains_p(out, "sorry"))))));
        xao_st_report(name, ok, if al_truthy(ok) {
            "Lean-mode certificate kernel-checked (exit 0, no sorry)"
        } else {
            concat("lean exit ", head(c1).to_string(), "/", head(c2).to_string(), " ", if (out.len() < 300) {
                out
            } else {
                (&out[0..300] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            })
        })
    }
}

/// E2E parity in Lean-certificate mode: the cert-mode output compiles and runs like the original, the type-narrowing
/// cases get no theorem, and the certificate kernel-checks with lean when it is installed.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_opt_e2e_lean(laws: Val, tmp_dir: Val) -> Val {
    let comp = xao_resolve_compiler();
    if comp.is_none() {
        xao_st_report("opt-e2e-lean-parity", None, "alien-compiler binary not found")
    } else {
        let src = concat("(def fold ((x i64)) -> i64 (fx+ (fx* x 8) (fx+ 2 3)))\n", "(def dead ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def fold3 () -> i64 (+ 1 2))\n", "(def n1 ((c bool)) (if c (+ (if t t 0) 1) 7))\n", "(def n2 (c) (if c (string-length (car (cons 5 0))) 7))\n", "(def n3 (c (y i64)) (if c (string-length (+ y 0)) 7))\n", "(def main () (list (fold 5) (dead 1 2) (cancel-demo 3 4) (fold3) (n1 nil) (n2 nil) (n3 nil 2)))\n");
        let pres = xao_parse_program(src);
        if head(pres).is_none() {
            xao_st_report("opt-e2e-lean-parity", None, tail(pres))
        } else {
            let (oforms, sv, cr) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, true, tmp_dir);
            let lean_txt = xao_emit_lean_proof_text(cr, laws);
            let sp = xao_path_join(tmp_dir, "lean-e2e-orig.aln");
            let op = xao_path_join(tmp_dir, "lean-e2e-opt.aln");
            let sb = xao_path_join(tmp_dir, "lean-e2e-orig.elf");
            let ob = xao_path_join(tmp_dir, "lean-e2e-opt.elf");
            let _w1 = write_file(sp, src);
            let _w2 = write_file(op, xao_format_out(oforms));
            let c1 = sys_exec(
                vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", sp, "--out-elf", sb],
                ""
            );
            let c2 = sys_exec(
                vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
                ""
            );
            let r1 = (if (head(c1) == 0) { sys_exec(vec![sb, "--call", "main"], "") } else { vec![1, ""] });
            let r2 = (if (head(c2) == 0) { sys_exec(vec![ob, "--call", "main"], "") } else { vec![1, ""] });
            let par = (
                (head(c1) == 0) &&
                ((head(c2) == 0) && ((head(r1) == 0) && ((head(r2) == 0) && (nth(1, r1) == nth(1, r2)))))
            );
            let thm = if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_fold_sound")) {
                if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_dead_sound")) {
                    if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_cancel_demo_sound")) {
                        if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_fold3_sound")) {
                            (
                                (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n1_sound")))) &&
                                (
                                    (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n2_sound")))) &&
                                    (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n3_sound"))))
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
            };
            let ok = if al_truthy(par) {
                (if al_truthy(thm) { ((al_at(sv, 1) == 4) && (al_at(sv, 2) == 4)) } else { None })
            } else {
                None
            };
            if al_truthy(xao_st_report("opt-e2e-lean-parity", ok, concat("cert-mode rewritten=", (al_at(sv, 1)).to_string(), " verified=", (al_at(sv, 2)).to_string(), (if al_truthy(par) { " parity=EXACT" } else { " parity=MISMATCH" }), (if al_truthy(thm) { "" } else { " theorems=WRONG" })))) {
                xao_st_lean_kernel_check(lean_txt, tmp_dir)
            } else {
                None
            }
        }
    }
}

/// E2E parity for one program: compile the source and its guarded-optimized print-back with the sibling compiler, run
/// main in both, and require the same compile and run exit codes and the same output.
// !caps: (!io !fs !exec !try)
pub fn xao_st_e2e_pair(comp: Val, tmp_dir: Val, tag: Val, src: Val, laws: Val) -> Val {
    let pres = xao_parse_program(src);
    if head(pres).is_none() {
        cons(None, concat(tag, ": ", tail(pres)))
    } else {
        let (oforms, sv, _cr) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, tmp_dir);
        let sp = xao_path_join(tmp_dir, concat(tag, "-orig.aln"));
        let op = xao_path_join(tmp_dir, concat(tag, "-opt.aln"));
        let sb = xao_path_join(tmp_dir, concat(tag, "-orig.elf"));
        let ob = xao_path_join(tmp_dir, concat(tag, "-opt.elf"));
        let _w1 = write_file(sp, src);
        let _w2 = write_file(op, xao_format_out(oforms));
        let c1 = sys_exec(
            vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", sp, "--out-elf", sb],
            ""
        );
        let c2 = sys_exec(
            vec![comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
            ""
        );
        if (!(head(c1) == 0)) {
            cons(None, concat(tag, ": original failed to compile"))
        } else if (!(head(c2) == 0)) {
            cons(None, concat(tag, ": optimized output failed to compile"))
        } else {
            let r1 = sys_exec(vec![sb, "--call", "main"], "");
            let r2 = sys_exec(vec![ob, "--call", "main"], "");
            if ((head(r1) == head(r2)) && (nth(1, r1) == nth(1, r2))) {
                cons(true, concat(tag, " rewritten=", (al_at(sv, 1)).to_string()))
            } else {
                cons(
                    None,
                    concat(tag, ": run mismatch ", head(r1).to_string(), "/", head(r2).to_string(), " ", format_sexp(nth(1, r1)), " vs ", format_sexp(nth(1, r2)))
                )
            }
        }
    }
}

/// Run every e2e parity program, stopping at the first mismatch; returns (ok . detail).
// !caps: (!io !fs !exec !try)
pub fn xao_st_e2e_pairs(comp: Val, tmp_dir: Val, items: Val, laws: Val) -> Val {
    if items.is_none() {
        cons(true, "")
    } else {
        let r = xao_st_e2e_pair(comp, tmp_dir, head(head(items)), tail(head(items)), laws);
        if al_truthy(head(r)) {
            xao_st_e2e_pairs(comp, tmp_dir, tail(items), laws)
        } else {
            r
        }
    }
}

/// E2E parity for the OPT-1..9 and review-round reproducers: original and optimized programs behave identically when
/// compiled.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_opt_e2e(laws: Val, tmp_dir: Val) -> Val {
    let comp = xao_resolve_compiler();
    if comp.is_none() {
        xao_st_report("opt-e2e-parity", None, "alien-compiler binary not found")
    } else {
        let main_src = concat("(defmacro mym (x) (list (quote quote) x))\n", "(defmacro idm (x) x)\n", "(defmacro mylist (a . rest) `(list ,a ,@rest))\n", "(defmacro quote-it (x) (list (quote quote) x))\n", "(def requires (s) !io (print s) nil)\n", "(def o1a (and) ((if t and and) 10 20))\n", "(def o1b (if) ((if t if if) 10 20))\n", "(def o1c (progn) ((if t progn progn) 10 20))\n", "(def o1d (or) ((if t or or) 10 20))\n", "(def o1e (values) ((if t values values) 10 20))\n", "(def o1f (let) ((if t let let) 10 20))\n", "(def o1g (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))\n", "(def o1i (if) ((car (cons if 0)) 10 20))\n", "(def o1h (c g h) ((if c (car (cons g 0)) h) 10 20))\n", "(def o2a () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)\n", "(def o2b (->) (if t -> ->))\n", "(def o3a (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))\n", "(def o3b (:when) !actors (progn (send (self) 1) (recv-match (_ (if t :when :when) nil 42) (_ 99))))\n", "(def o6a (k) (case k (quote (mym (fx+ 1 2))) (else 0)))\n", "(module A (export f) (def f (x) (idm (+ x 1))))\n", "(def __xao-kept (n) (+ n 100))\n", "(module B (export f) (def f (x) (__xao-kept 0)))\n", "(import B :as b)\n", "(def o8a (x) `(,x . 1))\n", "(def main () (!io !actors)\n", "  (list (o1a (lambda (a b) (+ a b))) (o1b (lambda (a b) (+ a b 30))) (o1c (lambda (a b) (+ a b)))\n", "        (o1d (lambda (a b) (+ a b))) (o1e (lambda (a b) (+ a b))) (o1f (lambda (a b) (+ a b)))\n", "        (o1g nil) (o1h t (lambda (a b) (- a b)) nil) (o1i (lambda (a b) (+ a b 30)))\n", "        (o2a) (o2b 5) (o3a 0) (o3b 0)\n", "        (o6a (quote quote)) (b/f 5) (o8a 42) (mylist 1 2 3) (quote-it (->>))))\n");
        let items = vec![
            cons("o-main", main_src),
            cons("o-cap", "(def !io () (/ 1 0))\n(def f () (if t (!io) (!io)) 42)\n(def main () (f))\n"),
            cons(
                "o-arrow",
                "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)\n(def main () (f (lambda (x) x) 5))\n"
            ),
            cons("o-arrow2", "(def f (-> i64 x) (if t -> ->) i64 x)\n(def main () (f 1 2 \"s\"))\n"),
            cons(
                "o-strict",
                "(defmacro gen-fx () (quote (def fx* (a b) 999)))\n(gen-fx)\n(def f ((x i64)) -> i64 (fx* x 8))\n(def main () (f 42))\n"
            ),
            cons("o-type", "(def type ((x i64)) -> i64 (fx* x 8))\n(def main () (type 42))\n"),
            cons(
                "o-modens",
                concat("(def ensures (x) (+ x 1000))\n(module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x))))\n", "(import M :as m)\n(def main () (m/f 5))\n")
            ),
            cons(
                "o-lambda",
                concat("(def apply2 ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n", "(def k (c) (let ((g (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n", "(def m (c) (let ((g (car (cons (lambda (x y) x) 0)))) (g 1 2)))\n", "(def h (c) (apply2 (if c (lambda (x y) x) (lambda (x y) x))))\n", "(def e (c) (let (((g (fn (i64 i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n", "(def q (c) (funcall (car (cons (lambda (x y) x) 0)) 1 2))\n", "(def p (c) !try (xa-try (if c (lambda () 1) (lambda () 1))))\n", "(def main () !try (list (k nil) (m nil) (h nil) (e nil) (q nil) (p nil)))\n")
            ),
            cons(
                "o-dotted",
                concat("(defmacro car-of-pair (p) (list (quote quote) (car p)))\n", "(def f (t) (->> 1 t))\n", "(def g (x) (match x ((quote (1 . 2)) 42) (_ 0)))\n", "(def main () (list (car-of-pair (1 . 2)) (case (quote (1 . 2)) (((1 . 2)) 42) (else 0)) (f (lambda (x) (+ x 10))) (g (cons 1 2))))\n")
            ),
            cons(
                "r2-vec",
                concat("(data myadt (mk (x i64)))\n(struct box (x str))\n(def take-vec ((v (vec any))) -> i64 (len v))\n", "(def f1 () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))\n", "(def f2 () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))\n", "(def f3 () (take-vec (vec (fx+ 4416359 1) 1)))\n", "(def main () (list (f1) (f2) (f3)))\n")
            ),
            cons("r2-narrow-a", "(def f ((c bool)) (if c (+ (if t t 0) 1) 7))\n(def main () (f nil))\n"),
            cons(
                "r2-narrow-b",
                "(def f ((c bool)) (if c (let ((tmp (if t t 0))) (let (((x i64) tmp)) (+ x 1))) 7))\n(def main () (f nil))\n"
            ),
            cons(
                "r2-narrow-c",
                concat("(def two ((x i64) (y i64)) -> i64 x)\n(def apply1 ((g (fn (i64) i64))) -> i64 (g 1))\n", "(def f (c) (if c (apply1 (if t two nil)) 7))\n(def main () (f nil))\n")
            ),
            cons(
                "r2-narrow-d",
                "(def apply1 ((x i64)) -> i64 (+ x 1))\n(def f (c) (if c (apply1 (car (cons \"bad\" 0))) 7))\n(def main () (f nil))\n"
            ),
            cons(
                "r2-narrow-e",
                "(def g ((x i64)) -> i64 x)\n(def f (c (x i64)) (if c ((if t (+ x 1) g) 1) 7))\n(def main () (f nil 5))\n"
            ),
            cons(
                "r2-narrow-arith",
                "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (- 0 5))) 7))\n(def main () (f nil 2))\n"
            ),
            cons(
                "r3-root",
                concat("(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def fold3 () -> i64 (+ 1 2))\n(def cc ((x i64)) -> int (car (cons x 0)))\n", "(def ss () -> string (or nil \"s\"))\n(def apply-o ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n", "(def no-ret ((y i64)) (+ y 0))\n", "(def main () (list (cancel-demo 5 7) (fold3) (cc 9) (ss) (apply-o cancel-demo) (no-ret 4)))\n")
            ),
            cons(
                "r3-root-untyped",
                concat("(def h ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def mism ((x i64) (y i64)) -> str (- (+ x y) y))\n", "(def f (c) (if c (string-length (no-ret 1)) (h 2 3)))\n(def no-ret ((y i64)) (+ y 0))\n", "(def main () (list (f nil) (h 4 5)))\n")
            ),
            cons(
                "r2-vecscan",
                concat("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x))))\n", "(gen-mac)\n(def f () `#(,(mym (->>))))\n(def main () (f))\n")
            )
        ];
        let r = xao_st_e2e_pairs(comp, tmp_dir, items, laws);
        xao_st_report("opt-e2e-parity", head(r), if al_truthy(head(r)) {
            "OPT-1..9 and review-round reproducers: identical exit codes and output after optimization"
        } else {
            tail(r)
        })
    }
}

/// Self-test W8 optimizer regressions: lambda arrow hijack guard, Lean unusedVariables option, unbound if-same
/// condition, and struct/ADT type names that shadow a builtin without naming any runtime value.
// !caps: (!io !fs !try)
pub fn xao_st_test_w8_fixes(laws: Val, tmp_dir: Val) -> Val {
    let lam_src1 = "(def f ((-> i64) (str i64)) (funcall (lambda () (if t -> ->) str 42)))";
    let lam_src2 = "(def f ((-> i64) (i64 i64)) (!io !dyn) (let ((list (lambda (v) (print v) (cons v nil)))) (funcall (lambda () (if t -> ->) (list i64) (list 1)))))";
    let lam_src3 = "(def f ((-> i64) (str i64) (n i64)) (funcall (lambda () (if t -> ->) str (fx+ n 0))))";
    let lam_exp3 = vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("->"), sym("i64")], vec![sym("str"), sym("i64")], vec![sym("n"), sym("i64")]],
            vec![
                sym("funcall"),
                vec![sym("lambda"), None, vec![sym("if"), true, sym("->"), sym("->")], sym("str"), sym("n")]
            ]
        ]
    ];
    let r1 = if al_truthy(xao_st_kept_guarded("w8-opt1-lambda-arrow-hijack", lam_src1, tmp_dir, laws)) {
        if al_truthy(xao_st_kept_guarded("w8-opt1-lambda-arrow-drop-call", lam_src2, tmp_dir, laws)) {
            xao_st_check_prog("w8-opt1-lambda-arrow-tail-opt", lam_src3, lam_exp3, laws)
        } else {
            None
        }
    } else {
        None
    };
    let unused_src = "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))\n(def f ((x (? i64)) (n i64)) -> i64 (fx+ n 0))\n";
    let unused_p = xao_parse_program(unused_src);
    let unused_lean = if al_truthy(head(unused_p)) {
        {
            let (_of, sv, cr) = xao_optimize_program_guarded(tail(unused_p), laws, 4, 250, true, tmp_dir);
            if ((al_at(sv, 1) == 2) && (al_at(sv, 2) == 2)) {
                xao_emit_lean_proof_text(cr, laws)
            } else {
                ""
            }
        }
    } else {
        ""
    };
    let r2 = xao_st_report("w8-opt2-lean-unused-vars-option", if al_truthy(xao_str_contains_p(unused_lean, "set_option linter.unusedVariables false")) {
        if al_truthy(xao_str_contains_p(unused_lean, "theorem opt_eff_f_sound")) {
            xao_str_contains_p(unused_lean, "theorem opt_f_sound")
        } else {
            None
        }
    } else {
        None
    }, "Lean cert emits set_option linter.unusedVariables false for unused params");
    let undef_src1 = "(def f () -> i64 (if undefined-var 42 42))";
    let undef_src2 = "(def f () -> i64 (if (numberp undefined-var) 42 42))";
    let bound_src = "(def f ((c bool)) -> i64 (if c 42 42))";
    let bound_exp = vec![vec![sym("def"), sym("f"), vec![vec![sym("c"), sym("bool")]], sym("->"), sym("i64"), 42]];
    let r3 = if al_truthy(xao_st_kept_guarded("w8-opt3-if-same-undef-var", undef_src1, tmp_dir, laws)) {
        if al_truthy(xao_st_kept_guarded("w8-opt3-if-same-undef-in-pred", undef_src2, tmp_dir, laws)) {
            xao_st_check_prog("w8-opt3-if-same-bound-var", bound_src, bound_exp, laws)
        } else {
            None
        }
    } else {
        None
    };
    let ty_src1 = "(struct Pt (x i64))\n(def f () -> i64 (if Pt 1 1))";
    let ty_src2 = "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if (numberp Opt) 1 1))";
    let ty_src3 = "(module Q (struct Pt (x i64)))\n(def f () -> i64 (if q/Pt 1 1))";
    let ty_src4 = "(module M (export Pt) (struct Pt (x i64)) (def h (x) x))\n(import M)\n(def f () -> i64 (if Pt 1 1))";
    let ty_src5 = "(module M (struct Pt (x i64)) (def h (x) x))\n(import M :only (Pt))\n(def f () -> i64 (if Pt 1 1))";
    let bnd_src1 = "(struct Pt (x i64))\n(def f (Pt) -> i64 (if Pt 1 1))";
    let bnd_exp1 = vec![
        vec![sym("struct"), sym("pt"), vec![sym("x"), sym("i64")]],
        vec![sym("def"), sym("f"), vec![sym("pt")], sym("->"), sym("i64"), 1]
    ];
    let bnd_src2 = "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if None 1 1))";
    let bnd_exp2 = vec![
        vec![sym("data"), sym("opt"), vec![sym("none")], vec![sym("some"), vec![sym("v"), sym("i64")]]],
        vec![sym("def"), sym("f"), None, sym("->"), sym("i64"), 1]
    ];
    let bnd_src3 = "(module M (export h) (def h () 1))\n(import M)\n(def f () -> i64 (if h 1 1))";
    let bnd_exp3 = vec![
        vec![sym("module"), sym("m"), vec![sym("export"), sym("h")], vec![sym("def"), sym("h"), None, 1]],
        vec![sym("import"), sym("m")],
        vec![sym("def"), sym("f"), None, sym("->"), sym("i64"), 1]
    ];
    let r4 = if al_truthy(xao_st_kept_guarded("w8-opt4-if-same-struct-type-name", ty_src1, tmp_dir, laws)) {
        if al_truthy(xao_st_kept_guarded("w8-opt4-if-same-data-type-name-in-pred", ty_src2, tmp_dir, laws)) {
            if al_truthy(xao_st_kept_guarded("w8-opt4-mod-qualified-type-name", ty_src3, tmp_dir, laws)) {
                if al_truthy(xao_st_kept_guarded("w8-opt4-exported-type-name", ty_src4, tmp_dir, laws)) {
                    if al_truthy(xao_st_kept_guarded("w8-opt4-only-imported-type-name", ty_src5, tmp_dir, laws)) {
                        if al_truthy(xao_st_check_prog("w8-opt4-struct-param-bound", bnd_src1, bnd_exp1, laws)) {
                            if al_truthy(xao_st_check_prog("w8-opt4-data-variant-bound", bnd_src2, bnd_exp2, laws)) {
                                xao_st_check_guarded("w8-opt4-exported-defun-bound", bnd_src3, bnd_exp3, 1, tmp_dir, laws)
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
    if al_truthy(r1) {
        (if al_truthy(r2) { (if al_truthy(r3) { r4 } else { None }) } else { None })
    } else {
        None
    }
}

/// Execute the full internal optimizer self-test suite inside a pre-validated private scratch directory.
// !caps: (!io !fs !exec !try)
pub fn xao_run_self_test_in(tmp_dir: Val) -> Val {
    let t0 = sys_time_ns();
    let laws = xao_builtin_laws();
    let all_ok = xao_all_pass(xao_st_check_prog("greedy-trap-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")], vec![sym("c"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("*"), sym("a"), vec![sym("+"), sym("b"), sym("c")]]
        ]
    ], laws), xao_st_check_prog("greedy-trap-cancel-r", "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) y))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ]
    ], laws), xao_st_check_prog("greedy-trap-cancel-comm", "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) x))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("y")
        ]
    ], laws), xao_st_check_opt("strength-reduce-8", vec![sym("fx*"), sym("x"), 8], vec![sym("fxshl"), sym("x"), 3], laws), xao_st_check_opt("strength-reduce-4-l", vec![sym("fx*"), 4, sym("x")], vec![sym("fxshl"), sym("x"), 2], laws), xao_st_check_opt("dead-branch-same", vec![
        sym("let"),
        vec![vec![sym("c"), 1]],
        vec![sym("if"), sym("c"), vec![sym("+"), sym("a"), sym("b")], vec![sym("+"), sym("a"), sym("b")]]
    ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("+"), sym("a"), sym("b")]], laws), xao_st_check_opt("dead-branch-const", vec![sym("if"), true, 1, vec![sym("if"), None, 2, 3]], 1, laws), xao_st_check_prog("keep-reverse-copies", "(def f (a b) (reverse (reverse (list a b))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![sym("a"), sym("b")],
            vec![sym("reverse"), vec![sym("reverse"), vec![sym("list"), sym("a"), sym("b")]]]
        ]
    ], laws), xao_st_kept("stream-fusion-car-cons-typed-any-kept", vec![sym("car"), vec![sym("cons"), vec![sym("append"), None, sym("xs")], sym("ys")]], laws), xao_st_check_opt("const-fold-fx", vec![sym("fx+"), vec![sym("fx*"), 3, 4], vec![sym("fx-"), 10, 5]], 17, laws), xao_st_kept("side-effect-mul-zero", vec![sym("*"), vec![sym("print"), 1], 0], laws), xao_st_kept("side-effect-if-same", vec![sym("if"), vec![sym("print"), 1], sym("a"), sym("a")], laws), xao_st_kept("side-effect-distrib", vec![
        sym("+"),
        vec![sym("*"), vec![sym("print"), 1], sym("b")],
        vec![sym("*"), vec![sym("print"), 1], sym("c")]
    ], laws), xao_st_test_custom_laws(laws, tmp_dir), xao_st_test_tampered(laws), xao_st_e2e_parity(laws, tmp_dir), xao_st_test_soundness(laws), xao_st_test_emit_lean_proof(laws), xao_st_test_sprint234(laws), xao_st_test_parallel_parity(laws), xao_st_check_prog("par-let-no-ast-corrupt", "(def f () (par-let ((car (cons 1 2))) (let ((y 1)) y)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![
                sym("par-let"),
                vec![vec![sym("car"), vec![sym("cons"), 1, 2]]],
                vec![sym("let"), vec![vec![sym("y"), 1]], sym("y")]
            ]
        ]
    ], laws), xao_st_check_prog("par-let-shadow-intvar", "(def f ((x i64)) -> i64 (par-let ((x \"str\")) (+ x 0)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("par-let"), vec![vec![sym("x"), "str"]], vec![sym("+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("par-let-shadow-plus", "(def f () (par-let ((+ (lambda (a b) 99))) (+ 1 2)))", vec![
        vec![
            sym("def"),
            sym("f"),
            None,
            vec![
                sym("par-let"),
                vec![vec![sym("+"), vec![sym("lambda"), vec![sym("a"), sym("b")], 99]]],
                vec![sym("+"), 1, 2]
            ]
        ]
    ], laws), xao_st_check_prog("future-opt-preserve", "(def f ((x i64)) -> i64 (let ((a (future (/ 1 0))) (b (future (fx+ x 0)))) (force b)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("a"), vec![sym("future"), vec![sym("/"), 1, 0]]],
                    vec![sym("b"), vec![sym("future"), sym("x")]]
                ],
                vec![sym("force"), sym("b")]
            ]
        ]
    ], laws), xao_st_test_float_literals(laws), xao_st_test_reader_parity(laws), xao_st_test_encoding(laws), xao_st_check_prog("thread-last-opt-preserve", "(def f ((x i64)) -> i64 (->> x (+ 1) (* 2)))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("->>"), sym("x"), vec![sym("+"), 1], vec![sym("*"), 2]]
        ]
    ], laws), xao_st_check_prog("thread-last-nested-opaque", "(def f ((x int)) (+ 1 (->> x (+ 2 0)))) (def g ((x int)) (+ 1 (->> 5 (- x 0))))", vec![
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("+"), 1, vec![sym("->>"), sym("x"), vec![sym("+"), 2, 0]]]
        ],
        vec![
            sym("def"),
            sym("g"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("+"), 1, vec![sym("->>"), 5, vec![sym("-"), sym("x"), 0]]]
        ]
    ], laws), xao_st_check_prog("setq-in-quote-clause-kept", "(def s1 ((x i64) (k symbol)) (case k (quote (setq x \"boom\") (+ x 0)) (else 0))) (def s2 ((x i64)) (let ((quote (setq x \"boom\"))) (+ x 0))) (def s3 ((x i64)) (cond (quote (setq x \"boom\") (+ x 0)) (t 0))) (def s4 ((x i64) (k symbol)) (match k (quote (setq x \"boom\") (+ x 0))))", vec![
        vec![
            sym("def"),
            sym("s1"),
            vec![vec![sym("x"), sym("i64")], vec![sym("k"), sym("symbol")]],
            vec![
                sym("case"),
                sym("k"),
                vec![sym("quote"), vec![sym("setq"), sym("x"), "boom"], vec![sym("+"), sym("x"), 0]],
                vec![sym("else"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("s2"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("let"),
                vec![vec![sym("quote"), vec![sym("setq"), sym("x"), "boom"]]],
                vec![sym("+"), sym("x"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("s3"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("cond"),
                vec![sym("quote"), vec![sym("setq"), sym("x"), "boom"], vec![sym("+"), sym("x"), 0]],
                vec![true, 0]
            ]
        ],
        vec![
            sym("def"),
            sym("s4"),
            vec![vec![sym("x"), sym("i64")], vec![sym("k"), sym("symbol")]],
            vec![
                sym("match"),
                sym("k"),
                vec![sym("quote"), vec![sym("setq"), sym("x"), "boom"], vec![sym("+"), sym("x"), 0]]
            ]
        ]
    ], laws), xao_st_test_macro_guard_and_laws(laws), xao_st_test_r5_r4_soundness(laws, tmp_dir), xao_st_test_w2c(laws, tmp_dir), xao_st_test_n07_import_soundness(laws, tmp_dir), xao_st_test_t7(laws, tmp_dir), xao_st_test_syntax_slots(laws, tmp_dir), xao_st_test_macro_guard_2(laws, tmp_dir), xao_st_test_redteam_fixes(laws, tmp_dir), xao_st_test_r2_fixes(laws, tmp_dir), xao_st_test_r3_root(laws, tmp_dir), xao_st_test_opt_e2e(laws, tmp_dir), xao_st_test_opt_e2e_lean(laws, tmp_dir), xao_st_test_w8_fixes(laws, tmp_dir), {
        let bad_ver = xao_verify_one_step_ctx(vec![sym("->>"), 5, vec![sym("-"), sym("x"), 0]], vec![sym("->>"), 5, sym("x")], "sub_zero_r", 0, xao_build_law_map(laws), HashMap::new(), HashMap::new(), map_put(HashMap::new(), sym("x"), true));
        print(concat("  [", (if bad_ver.is_none() { "PASS" } else { "FAIL" }), "] thread-last-verify-reject"));
        bad_ver.is_none()
    });
    let ms = xao_format_ms((sys_time_ns() - t0));
    print(concat("SELF-TEST ", (if al_truthy(all_ok) { "ALL PASSED" } else { "FAILED" }), " in ", ms, " ms"));
    if al_truthy(all_ok) {
        0
    } else {
        1
    }
}

/// --self-test-in is a hidden entry for the --self-test parent but is reachable by users, and the suite writes fixed file
/// names into <dir>. Refuse unless <dir> is a real directory (not a symlink, no trailing-slash trick), owned by the
/// invoking user, mode 0700 and empty; fail closed if the checking tools are unavailable. Contents are removed afterwards.
// !caps: !exec
pub fn xao_self_test_dir_ok_p(dir: String) -> bool {
    (
        stringp(dir) &&
        (
            (dir.len() > 0) &&
            (head(sys_exec(
                vec![
                    "/bin/sh",
                    "-c",
                    "d=$1; case $d in */) exit 1;; esac; [ ! -L \"$d\" ] && [ -d \"$d\" ] && [ \"$(/usr/bin/stat -c '%u %a' -- \"$d\")\" = \"$(/usr/bin/id -u) 700\" ] && [ -z \"$(/bin/ls -A -- \"$d\")\" ]",
                    "_",
                    dir
                ],
                ""
            )) == 0)
        )
    )
}

/// Validate the scratch directory passed to --self-test-in, run the suite, and delete all scratch contents.
// !caps: (!io !fs !exec !try)
pub fn xao_run_self_test_in_guarded(dir: String) -> i64 {
    if al_truthy(xao_self_test_dir_ok_p(dir)) {
        let rc = xao_run_self_test_in(dir);
        let cl = sys_exec(vec!["/usr/bin/find", dir, "-mindepth", "1", "-delete"], "");
        rc
    } else {
        xao_err("--self-test-in requires a fresh empty directory owned by you with mode 0700 (and not a symlink); use --self-test")
    }
}

/// Spawn an isolated child --self-test-in process with a private mktemp -d directory and always clean up.
// !caps: (!io !fs !exec)
pub fn xao_run_self_test() -> i64 {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-opt-test.XXXXXXXX"
        ],
        ""
    );
    let out = nth(1, ex);
    if ((!(head(ex) == 0)) || (out.len() == 0)) {
        xao_err("could not create private optimizer self-test directory")
    } else {
        let tmp_dir = if (al_at(out, -1) == 10) {
            (&out[0..al_wrap((out.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            out
        };
        let child = sys_exec(vec!["/proc/self/exe", "--self-test-in", tmp_dir], "");
        let cleanup = sys_exec(vec!["/usr/bin/rm", "-rf", "--", tmp_dir], "");
        if stringp(nth(1, child)) {
            xao_write_stdout(nth(1, child));
        }
        if (stringp(nth(2, child)) && ((nth(2, child)).len() > 0)) {
            xao_write_stderr(nth(2, child));
        }
        if (!(head(cleanup) == 0)) {
            xao_err("could not remove private optimizer self-test directory")
        } else if (head(child) == 0) {
            0
        } else {
            xao_err(concat("optimizer self-test failed (child exit ", head(child).to_string(), ")"))
        }
    }
}

/// Print CLI usage and option descriptions for alien-opt.
// !caps: !io
pub fn xao_print_help() -> Val {
    print("Alien Proof-Carrying E-Graph AST Optimizer");
    print("");
    print("Usage: alien-opt [options]");
    print("  --file <in.aln>                 Input Alien source file to optimize");
    print("  --out <out.aln>                 Output optimized Alien path (default: stdout)");
    print("  --lib-dir <dir>                 Module search root for (import ...) (repeatable)");
    print("  --emit-lean-proof <out.lean>    Emit kernel-checkable Lean 4 optimization certificate");
    print("  --laws <laws.aln>              Optional custom (law ...) / (bidi-law ...) file");
    print("  --iters <N>                     Max e-graph saturation iterations (default: 4)");
    print("  --node-cap <N>                  Max e-nodes per expression (default: 250)");
    print("  --stats                         Print OPT stats line");
    print("  --list-builtin-laws             List built-in rewrite law names (one per line)");
    print("  --list-builtin-law-definitions  List exact built-in law definitions");
    print("  --self-test                     Run built-in verification & parity test suite");
    print("  --help, -h                      Show this help message");
    0
}

/// Serialize a compiled built-in law's patterns and guards for --list-builtin-law-definitions.
pub fn xao_law_definition(law: Val) -> Val {
    vec![
        xao_law_name(law),
        xao_law_bidi(law),
        xao_law_vars(law),
        xao_law_lhs(law),
        xao_law_rhs(law),
        xao_law_fwd_pure(law),
        xao_law_bwd_pure(law),
        xao_law_fwd_reqs(law),
        xao_law_bwd_reqs(law)
    ]
}

/// Print each built-in rewrite law's name or full compiled definition.
// !caps: !io
pub fn xao_print_builtin_laws_loop(laws: Val, definitions: Val) -> Val {
    if laws.is_none() {
        0
    } else {
        let law = head(laws);
        print(
            if al_truthy(definitions) {
                format_sexp(xao_law_definition(law))
            } else {
                xao_law_name(law).to_string()
            }
        );
        xao_print_builtin_laws_loop(tail(laws), definitions)
    }
}

/// Entrypoint for --list-builtin-laws and --list-builtin-law-definitions.
// !caps: !io
pub fn xao_list_builtin_laws(definitions: Val) -> Val {
    xao_print_builtin_laws_loop(xao_builtin_laws(), definitions)
}

/// Construct the default CLI options map (iters=4, node-cap=250, lib-dirs=nil).
pub fn xao_default_opts() -> XaoOptsMap {
    map_put(map_put(map_put(HashMap::new(), "iters", 4), "node-cap", 250), "lib-dirs", None)
}

/// Consume a required string option value during CLI argument parsing.
pub fn xao_take_str(flag: String, rest: XaoStrList, opts: XaoOptsMap, key: String) -> (bool, Val) {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xao_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Consume a repeatable --lib-dir option value, preserving CLI order after reversing on use.
pub fn xao_take_lib_dir(flag: String, rest: XaoStrList, opts: XaoOptsMap) -> (bool, Val) {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        let prev = opts.get("lib-dirs");
        xao_parse_args_loop(tail(rest), map_put(opts, "lib-dirs", cons(head(rest), prev)))
    }
}

/// Consume, parse, and range-check a required non-negative integer option value (0..1000000) during CLI argument parsing.
pub fn xao_take_uint(flag: String, rest: XaoStrList, opts: XaoOptsMap, key: String) -> (bool, Val) {
    if rest.is_none() {
        cons(None, concat("missing integer value for ", flag))
    } else {
        let val = xao_parse_uint(head(rest));
        if (val.is_none() || (val > 1000000)) {
            cons(
                None,
                concat("invalid non-negative integer for ", flag, " (expected 0..1000000): ", head(rest))
            )
        } else {
            xao_parse_args_loop(tail(rest), map_put(opts, key, val))
        }
    }
}

/// Parse alien-opt CLI flags and option arguments into an options map.
pub fn xao_parse_args_loop(args: XaoStrList, opts: XaoOptsMap) -> (bool, Val) {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xao_parse_args_loop(rest, map_put(opts, "help", true))
        } else if (a == "--file") {
            xao_take_str(a, rest, opts, "file")
        } else if (a == "--out") {
            xao_take_str(a, rest, opts, "out")
        } else if (a == "--lib-dir") {
            xao_take_lib_dir(a, rest, opts)
        } else if (a == "--emit-lean-proof") {
            xao_take_str(a, rest, opts, "emit-lean-proof")
        } else if (a == "--laws") {
            xao_take_str(a, rest, opts, "laws")
        } else if (a == "--iters") {
            xao_take_uint(a, rest, opts, "iters")
        } else if (a == "--node-cap") {
            xao_take_uint(a, rest, opts, "node-cap")
        } else if (a == "--stats") {
            xao_parse_args_loop(rest, map_put(opts, "stats", true))
        } else if (a == "--list-builtin-laws") {
            xao_parse_args_loop(rest, map_put(opts, "list-builtin-laws", true))
        } else if (a == "--list-builtin-law-definitions") {
            xao_parse_args_loop(rest, map_put(opts, "list-builtin-law-definitions", true))
        } else if (a == "--self-test-in") {
            xao_take_str(a, rest, opts, "self-test-in")
        } else if (a == "--self-test") {
            xao_parse_args_loop(rest, map_put(opts, "self-test", true))
        } else if (a == "--") {
            cons(true, opts)
        } else {
            cons(None, concat("unknown argument: ", a))
        }
    }
}

/// Record a macro name in unqualified, module-qualified, and alias-qualified forms for the macro-call guard.
pub fn xao_mg_add_macro(name: Symbol, mname: Val, alias: Val, m: XaoSymSet) -> XaoSymSet {
    let m1 = map_put(m, name, true);
    let m2 = if mname.is_none() {
        m1
    } else {
        map_put(m1, string_to_symbol(concat(mname, "/", name.to_string())), true)
    };
    if alias.is_none() {
        m2
    } else {
        map_put(m2, string_to_symbol(concat(alias, "/", name.to_string())), true)
    }
}

/// Collect all defmacro names defined directly or inside nested (module ...) forms.
pub fn xao_mg_collect(forms: Vec<Val>, mname: Val, alias: Val, m: XaoSymSet) -> XaoSymSet {
    if forms.is_none() {
        m
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f)))) {
            xao_mg_collect(tail(forms), mname, alias, xao_mg_add_macro(head(tail(f)), mname, alias, m))
        } else if (pairp(f) && al_eq(head(f), sym("module")) && al_truthy(xao_proper_list_p(f))) {
            let subm = if (pairp(tail(f)) && symbolp(head(tail(f)))) {
                string_downcase(head(tail(f)).to_string())
            } else {
                mname
            };
            let sub_al = (if ((!mname.is_none()) && (subm == mname)) { alias } else { None });
            xao_mg_collect(tail(forms), mname, alias, xao_mg_collect(tail(tail(f)), subm, sub_al, m))
        } else {
            xao_mg_collect(tail(forms), mname, alias, m)
        }
    }
}

/// Collect defmacro names from an in-file `(module <target-mname> ...)` definition under both module and `:as` alias prefixes.
pub fn xao_mg_collect_in_file_mod(forms: Vec<Val>, target_mname: String, alias: Val, m: XaoSymSet) -> XaoSymSet {
    if forms.is_none() {
        m
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            al_truthy(xao_proper_list_p(f)) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f)))) {
            let subm = string_downcase(head(tail(f)).to_string());
            let m1 = if (subm == target_mname) {
                xao_mg_collect(tail(tail(f)), target_mname, alias, m)
            } else {
                xao_mg_collect_in_file_mod(tail(tail(f)), target_mname, alias, m)
            };
            xao_mg_collect_in_file_mod(tail(forms), target_mname, alias, m1)
        } else {
            xao_mg_collect_in_file_mod(tail(forms), target_mname, alias, m)
        }
    }
}

/// all (import ...) forms, recursing into (module ...) bodies
pub fn xao_mg_imports(forms: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            xao_mg_imports(tail(forms), cons(f, acc))
        } else if (pairp(f) && al_eq(head(f), sym("module")) && al_truthy(xao_proper_list_p(f))) {
            xao_mg_imports(tail(forms), xao_mg_imports(tail(tail(f)), acc))
        } else {
            xao_mg_imports(tail(forms), acc)
        }
    }
}

/// Check whether an imported module name is already defined inside the current source file.
pub fn xao_mg_in_file_module_p(forms: Vec<Val>, mname: String) -> bool {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            al_truthy(xao_proper_list_p(f)) &&
            symbolp(head(tail(f)))) {
            if (string_downcase(head(tail(f)).to_string()) == mname) {
                true
            } else {
                al_or(
                    xao_mg_in_file_module_p(tail(tail(f)), mname),
                    || xao_mg_in_file_module_p(tail(forms), mname)
                )
            }
        } else {
            xao_mg_in_file_module_p(tail(forms), mname)
        }
    }
}

/// Return true if a string contains a '/' separator byte.
pub fn xao_str_has_slash(s: String) -> bool {
    xao_str_has_slash_loop(s, 0)
}

/// Byte-scan loop testing whether a string contains '/'.
pub fn xao_str_has_slash_loop(s: String, i: i64) -> bool {
    if (i >= s.len()) {
        None
    } else if (al_at(s, i) == 47) {
        true
    } else {
        xao_str_has_slash_loop(s, al_wrap((i + 1)))
    }
}

/// Probe candidate search roots in order for a validated module relative path, failing closed on stat I/O errors.
// !caps: (!fs-ro !try)
pub fn xao_mg_find_mod_in_roots(roots: XaoStrList, rel1: String, rel2: Val) -> Val {
    if roots.is_none() {
        None
    } else {
        let root = head(roots);
        let p1 = xao_path_join(root, rel1);
        let r1 = xao_mod_file_probe(p1);
        if al_eq(r1, sym("err")) {
            sym("err")
        } else if al_eq(r1, true) {
            p1
        } else if (!rel2.is_none()) {
            let p2 = xao_path_join(root, rel2);
            let r2 = xao_mod_file_probe(p2);
            if al_eq(r2, sym("err")) {
                sym("err")
            } else if al_eq(r2, true) {
                p2
            } else {
                xao_mg_find_mod_in_roots(tail(roots), rel1, rel2)
            }
        } else {
            xao_mg_find_mod_in_roots(tail(roots), rel1, rel2)
        }
    }
}

/// Locate an external module file across entry-dir and --lib-dir roots using dotted-to-path mapping.
// !caps: (!fs-ro !try)
pub fn xao_mg_find_mod_file(roots: XaoStrList, raw_name: String, mname: String) -> Val {
    let rel1 = xao_mod_name_to_relpath(raw_name);
    let rel2 = (if (raw_name == mname) { None } else { xao_mod_name_to_relpath(mname) });
    xao_mg_find_mod_in_roots(roots, rel1, rel2)
}

/// Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, and visited paths.
// !caps: (!fs-ro !try)
pub fn xao_mg_import_loop(imps: Vec<Val>, forms: Vec<Val>, search_roots: XaoStrList, m: XaoSymSet, unres: bool, mod_exps: XaoModExports, ext_top: XaoShadowSet, ext_strict: bool, visited: XaoStrSet) -> (XaoSymSet, bool, XaoModExports, XaoShadowSet, bool, XaoStrSet) {
    if imps.is_none() {
        (m, unres, mod_exps, ext_top, ext_strict, visited)
    } else {
        let imp = head(imps);
        let raw_name = if (pairp(tail(imp)) && symbolp(head(tail(imp)))) {
            head(tail(imp)).to_string()
        } else {
            None
        };
        let mname = (if raw_name.is_none() { None } else { string_downcase(raw_name) });
        let opts = if ((!raw_name.is_none()) && al_truthy(xao_proper_list_p(imp))) {
            xao_parse_import_opts_strict(tail(tail(imp)), None, None, None)
        } else {
            vec![None, None, None, None]
        };
        let opts_ok = al_at(opts, 0);
        let alias = al_at(opts, 1);
        if (raw_name.is_none() || opts_ok.is_none() || (!al_truthy(xao_valid_mod_name_p(raw_name)))) {
            xao_mg_import_loop(tail(imps), forms, search_roots, m, true, mod_exps, ext_top, ext_strict, visited)
        } else if al_truthy(xao_mg_in_file_module_p(forms, mname)) {
            let m1 = xao_mg_collect_in_file_mod(forms, mname, alias, m);
            xao_mg_import_loop(tail(imps), forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, visited)
        } else {
            let path = xao_mg_find_mod_file(search_roots, raw_name, mname);
            if (path.is_none() || al_eq(path, sym("err"))) {
                xao_mg_import_loop(tail(imps), forms, search_roots, m, true, mod_exps, ext_top, ext_strict, visited)
            } else {
                let rd = xa_try(
                    (|| {
                        read_file(path)
                    })
                );
                if (!(al_eq(al_at(rd, 0), sym("ok")))) {
                    xao_mg_import_loop(tail(imps), forms, search_roots, m, true, mod_exps, ext_top, ext_strict, visited)
                } else {
                    let pr = xao_parse_program_raw(al_at(rd, 1));
                    if head(pr).is_none() {
                        xao_mg_import_loop(tail(imps), forms, search_roots, m, true, mod_exps, ext_top, ext_strict, visited)
                    } else {
                        let ext_forms = tail(pr);
                        let m1 = xao_mg_collect(ext_forms, mname, alias, m);
                        if visited.contains_key(path) {
                            xao_mg_import_loop(tail(imps), forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, visited)
                        } else if (visited.len() >= 256) {
                            xao_mg_import_loop(tail(imps), forms, search_roots, m1, true, mod_exps, ext_top, ext_strict, visited)
                        } else {
                            let vis1 = map_put(visited, path, true);
                            let sub_imps = xao_mg_imports(ext_forms, None);
                            let (m2, unres2, me2, et2, es2, vis2) = xao_mg_import_loop(sub_imps, ext_forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, vis1);
                            let me3 = xao_collect_ext_mod_exports(ext_forms, mname, me2);
                            let sc_ext = xao_mg_scan_toplevel(ext_forms, es2, m2);
                            let es3 = head(sc_ext);
                            let m3 = tail(sc_ext);
                            let et_local = xao_apply_imports_in_body(ext_forms, me3, xao_collect_top_shadow(ext_forms, HashMap::new()));
                            let et3 = xao_shadow_merge(et2, et_local);
                            xao_mg_import_loop(tail(imps), forms, search_roots, m3, unres2, me3, et3, es3, vis2)
                        }
                    }
                }
            }
        }
    }
}

/// Stack-walk an expression to detect any list headed by a known macro name. Quoted data is walked too: `(quote ...)`
/// is also a case/cond/match clause or a binding named quote, and over-approximating only keeps more defs verbatim.
pub fn xao_mg_walk(stk: Vec<Val>, macros: Val) -> bool {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        if (!pairp(e)) {
            xao_mg_walk(tail(stk), macros)
        } else if (symbolp(head(e)) && macros.contains_key(head(e))) {
            true
        } else {
            xao_mg_walk(xao_mg_push_elems(e, tail(stk)), macros)
        }
    }
}

/// Push proper list elements onto the macro-guard traversal stack.
pub fn xao_mg_push_elems(l: Val, stk: Vec<Val>) -> Vec<Val> {
    if pairp(l) {
        xao_mg_push_elems(tail(l), cons(head(l), stk))
    } else {
        stk
    }
}

/// Module form shape the optimizer recurses into (shared by the optimizer, the protect pass and the restore pass).
pub fn xao_opt_module_form_p(f: Val) -> bool {
    (
        pairp(f) &&
        (al_eq(head(f), sym("module")) && ((xao_proper_list_len(f) >= 2) && symbolp(head(tail(f)))))
    )
}

/// Def form the optimizer would rewrite whose tail mentions a known macro call, so it must be kept verbatim.
pub fn xao_mg_guarded_def_p(f: Val, macros: Val) -> bool {
    if pairp(f) {
        if al_truthy(xao_defun_head_p(head(f))) {
            if (xao_proper_list_len(f) >= 4) {
                if al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) {
                    if al_truthy(xao_proper_list_p(nth(2, f))) {
                        xao_mg_walk(tail(tail(tail(f))), macros)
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

/// Swap each guarded def for a same-header placeholder with an atom body (never rewritten, still shadows its name);
/// returns (values forms count). Nothing in-band marks it: the restore pass matches forms by position.
pub fn xao_mg_protect_loop(forms: Vec<Val>, macros: Val, acc: Vec<Val>, n: i64) -> (Vec<Val>, i64) {
    if forms.is_none() {
        (reverse(acc), n)
    } else {
        let f = head(forms);
        if al_truthy(xao_opt_module_form_p(f)) {
            let (sub, n2) = xao_mg_protect_loop(tail(tail(f)), macros, None, n);
            xao_mg_protect_loop(tail(forms), macros, cons(cons(sym("module"), cons(head(tail(f)), sub)), acc), n2)
        } else if al_truthy(xao_mg_guarded_def_p(f, macros)) {
            xao_mg_protect_loop(tail(forms), macros, cons(vec![head(f), head(tail(f)), nth(2, f), None], acc), al_wrap((n + 1)))
        } else {
            xao_mg_protect_loop(tail(forms), macros, cons(f, acc), n)
        }
    }
}

/// Walk original and optimized forms in lockstep (the optimizer keeps form count and order), putting every guarded
/// def back verbatim; returns (ok . forms), ok = nil on any shape mismatch so the caller can fail closed.
pub fn xao_mg_restore_loop(forms: Vec<Val>, oforms: Vec<Val>, macros: Val, acc: Vec<Val>) -> (bool, Val) {
    if forms.is_none() {
        if oforms.is_none() {
            cons(true, reverse(acc))
        } else {
            cons(None, None)
        }
    } else if (!pairp(oforms)) {
        cons(None, None)
    } else {
        let f = head(forms);
        let of = head(oforms);
        if al_truthy(xao_opt_module_form_p(f)) {
            if (pairp(of) &&
                al_eq(head(of), sym("module")) &&
                pairp(tail(of)) &&
                (head(tail(of)) == head(tail(f)))) {
                let sub = xao_mg_restore_loop(tail(tail(f)), tail(tail(of)), macros, None);
                if al_truthy(head(sub)) {
                    xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(cons(sym("module"), cons(head(tail(f)), tail(sub))), acc))
                } else {
                    sub
                }
            } else {
                cons(None, None)
            }
        } else if al_truthy(xao_mg_guarded_def_p(f, macros)) {
            xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(f, acc))
        } else {
            xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(of, acc))
        }
    }
}

/// Top-level forms that can only define/declare something by themselves.  ANY other top-level form is a
/// macro call (or unknown form) that may itself generate defmacro/def forms alien-opt cannot see, so the whole file
/// then falls back to strict mode (every call head must be a core form/builtin or defined by a literal def here).
pub fn xao_mg_decl_head_p(hd: Symbol) -> bool {
    al_or(
        xao_defun_head_p(hd),
        || (
            al_eq(hd, sym("defmacro")) ||
            (
                al_eq(hd, sym("defstruct")) ||
                (
                    al_eq(hd, sym("struct")) ||
                    (
                        al_eq(hd, sym("data")) ||
                        (
                            al_eq(hd, sym("type")) ||
                            (al_eq(hd, sym("module")) || (al_eq(hd, sym("import")) || al_eq(hd, sym("export"))))
                        )
                    )
                )
            )
        )
    )
}

/// Test whether a form mentions a given symbol anywhere in its tree, vectors included (used to spot macro-generating
/// macros).
pub fn xao_mg_mentions_p(stk: Vec<Val>, sym_2: Symbol) -> bool {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        if pairp(e) {
            xao_mg_mentions_p(cons(head(e), cons(tail(e), tail(stk))), sym_2)
        } else if vecp(e) {
            xao_mg_mentions_p(xao_push_vec_elems(e, al_wrap((e.len() - 1)), tail(stk)), sym_2)
        } else if al_eq(e, sym_2) {
            true
        } else {
            xao_mg_mentions_p(tail(stk), sym_2)
        }
    }
}

/// Every symbol atom under the forms, vectors included (an unquote inside a quasiquoted #(...) is code), is a possible
/// generated macro name.
pub fn xao_mg_add_atoms(stk: Vec<Val>, m: XaoSymSet) -> XaoSymSet {
    if stk.is_none() {
        m
    } else {
        let e = head(stk);
        if pairp(e) {
            xao_mg_add_atoms(cons(head(e), cons(tail(e), tail(stk))), m)
        } else if vecp(e) {
            xao_mg_add_atoms(xao_push_vec_elems(e, al_wrap((e.len() - 1)), tail(stk)), m)
        } else if (symbolp(e) && (!e.is_none())) {
            xao_mg_add_atoms(tail(stk), map_put(m, e, true))
        } else {
            xao_mg_add_atoms(tail(stk), m)
        }
    }
}

/// Returns (cons strict-p macro-map). A form headed by a known macro is a macro call even when its name is a declaration
/// keyword the compiler does not reserve for macros (`type`), so it makes the file strict.
pub fn xao_mg_scan_toplevel(forms: Vec<Val>, strict: bool, m: XaoSymSet) -> (bool, XaoSymSet) {
    if forms.is_none() {
        cons(strict, m)
    } else {
        let f = head(forms);
        if (!pairp(f)) {
            xao_mg_scan_toplevel(tail(forms), strict, m)
        } else if (symbolp(head(f)) && al_eq(head(f), sym("module")) && al_truthy(xao_proper_list_p(f))) {
            let r = xao_mg_scan_toplevel(tail(tail(f)), strict, m);
            xao_mg_scan_toplevel(tail(forms), head(r), tail(r))
        } else if (symbolp(head(f)) && al_truthy(xao_mg_decl_head_p(head(f))) && (!m.contains_key(head(f)))) {
            xao_mg_scan_toplevel(tail(forms), if al_truthy(strict) {
                strict
            } else {
                if al_eq(head(f), sym("defmacro")) {
                    xao_mg_mentions_p(vec![tail(f)], sym("defmacro"))
                } else {
                    None
                }
            }, m)
        } else {
            xao_mg_scan_toplevel(tail(forms), true, xao_mg_add_atoms(vec![f], m))
        }
    }
}

/// Count valid defun forms at top level and inside modules (for fail-closed stats when imports are unresolved).
pub fn xao_count_defuns(forms: Vec<Val>, acc: i64) -> i64 {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            (xao_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            xao_count_defuns(tail(forms), xao_count_defuns(tail(tail(f)), acc))
        } else if (pairp(f) &&
            al_truthy(xao_defun_head_p(head(f))) &&
            (xao_proper_list_len(f) >= 4) &&
            al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) &&
            al_truthy(xao_proper_list_p(nth(2, f)))) {
            xao_count_defuns(tail(forms), al_wrap((acc + 1)))
        } else {
            xao_count_defuns(tail(forms), acc)
        }
    }
}

/// Resolve imports across dir and repeatable lib-dirs once for the guard and the ->> check:
/// #(macros unresolved-p mod-exports ext-top-shadow ext-strict-p).
// !caps: (!fs-ro !try)
pub fn xao_mg_resolve(forms: Vec<Val>, dir: String, lib_dirs: XaoStrList) -> Vec<Val> {
    let m0 = xao_mg_collect(forms, None, None, HashMap::new());
    let me0 = xao_collect_mod_exports_with_imps(forms, xao_collect_mod_exports(forms, HashMap::new()));
    let (m1, unres, mod_exps, ext_top, ext_strict, _vis) = xao_mg_import_loop(xao_mg_imports(forms, None), forms, cons(dir, lib_dirs), m0, None, me0, HashMap::new(), None, HashMap::new());
    vec![m1, unres, mod_exps, ext_top, ext_strict]
}

/// Fail-closed result: every form kept verbatim, defuns counted, rewritten=0 verified=0, no Lean certificate records.
pub fn xao_guard_keep_all(forms: Vec<Val>) -> Val {
    let n = xao_prog_ast_size(forms);
    (forms, vec![xao_count_defuns(forms, 0), 0, 0, n, n, 0], None)
}

/// Guarded optimizer over a precomputed resolution. Fails closed (nothing rewritten) on an unresolved import or when a
/// top-level macro call or macro-generating macro (here or in an imported file) may define, or shadow, any built-in;
/// otherwise defs that call known macros are kept verbatim and restored by position.
pub fn xao_optimize_program_guarded_res(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, require_lean_cert: bool, res: Vec<Val>) -> Val {
    if (al_truthy(al_at(res, 1)) || al_truthy(al_at(res, 4))) {
        xao_guard_keep_all(forms)
    } else {
        let sc = xao_mg_scan_toplevel(forms, None, al_at(res, 0));
        let macros = tail(sc);
        if al_truthy(head(sc)) {
            xao_guard_keep_all(forms)
        } else {
            let mod_exps1 = xao_collect_mod_exports_with_imps(forms, al_at(res, 2));
            let top0 = xao_shadow_merge(al_at(res, 3), xao_collect_top_shadow(forms, HashMap::new()));
            let shadow = xao_apply_imports_in_body(forms, mod_exps1, top0);
            if (macros.len() == 0) {
                xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1)
            } else {
                let (pforms, n) = xao_mg_protect_loop(forms, macros, None, 0);
                if (n == 0) {
                    xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1)
                } else {
                    let (oforms, sv, crecs) = xao_optimize_program_cert_with_shadow_ex(pforms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1);
                    let rr = xao_mg_restore_loop(forms, oforms, macros, None);
                    if head(rr).is_none() {
                        xao_guard_keep_all(forms)
                    } else {
                        let rforms = tail(rr);
                        let onodes = xao_prog_ast_size(forms);
                        let nnodes = (if (al_at(sv, 1) == 0) { onodes } else { xao_prog_ast_size(rforms) });
                        (rforms, vec![al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), onodes, nnodes, al_at(sv, 5)], crecs)
                    }
                }
            }
        }
    }
}

/// Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import.
// !caps: (!fs-ro !try)
pub fn xao_optimize_program_guarded_ex(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, require_lean_cert: bool, dir: String, lib_dirs: XaoStrList) -> Val {
    xao_optimize_program_guarded_res(forms, laws, max_iters, node_cap, require_lean_cert, xao_mg_resolve(forms, dir, lib_dirs))
}

/// Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots.
// !caps: (!fs-ro !try)
pub fn xao_optimize_program_guarded(forms: Vec<Val>, laws: Val, max_iters: i64, node_cap: i64, require_lean_cert: bool, dir: String) -> Val {
    xao_optimize_program_guarded_ex(forms, laws, max_iters, node_cap, require_lean_cert, dir, None)
}

/// one stderr note per custom law (not a built-in) that the differential check cannot evaluate
// !caps: (!io !fs)
pub fn xao_law_notes_loop(laws: Vec<Vec<Val>>, bmap: XaoSymSet) -> Val {
    if laws.is_none() {
        None
    } else {
        if bmap.contains_key(xao_law_name(head(laws))) {
            None;
        } else {
            xao_law_unchecked_note(head(laws));
        }
        xao_law_notes_loop(tail(laws), bmap)
    }
}

/// Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats.
pub fn xao_format_stats(dcnt: i64, rcnt: i64, vcnt: i64, ucnt: i64, custom: bool, onodes: i64, nnodes: i64, ms: i64) -> String {
    concat("OPT defuns=", dcnt.to_string(), " rewritten=", rcnt.to_string(), " verified=", vcnt.to_string(), (if al_truthy(custom) { concat(" unverified_custom=", ucnt.to_string()) } else { "" }), " orig_nodes=", onodes.to_string(), " opt_nodes=", nnodes.to_string(), " ms=", ms.to_string())
}

/// CLI reader: parse a file, resolve its imports once, then reject dotted code and malformed ->> outside known
/// macro-call arguments (precise unless the guard keeps the program verbatim); returns (t . #(forms res)) or (nil . msg).
// !caps: (!fs-ro !try)
pub fn xao_parse_program_file(in_path: String, lib_dirs: XaoStrList) -> (bool, Val) {
    let rd = xa_try(
        (|| {
            read_file(in_path)
        })
    );
    if (!(al_eq(al_at(rd, 0), sym("ok")))) {
        cons(None, concat("cannot read file: ", in_path))
    } else {
        let src = al_at(rd, 1);
        let r = xao_parse_program_raw(src);
        if head(r).is_none() {
            cons(None, concat("parse error in ", in_path, ": ", tail(r)))
        } else {
            let forms = tail(r);
            let res = xao_mg_resolve(forms, xao_dirname(in_path), lib_dirs);
            let err = xao_check_res(forms, src, res);
            if err.is_none() {
                cons(true, vec![forms, res])
            } else {
                cons(None, concat("parse error in ", in_path, ": ", err))
            }
        }
    }
}

/// Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats.
// !caps: (!io !fs !try)
pub fn xao_run_optimize_file(opts: XaoOptsMap) -> i64 {
    let in_path = opts.get("file");
    let laws_path = opts.get("laws");
    let lean_proof_path = opts.get("emit-lean-proof");
    let lib_dirs = reverse(opts.get("lib-dirs"));
    let lib_err = xao_validate_lib_dirs(lib_dirs);
    if in_path.is_none() {
        xao_err("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)")
    } else if (!lib_err.is_none()) {
        xao_err(lib_err)
    } else if ((!laws_path.is_none()) && (!lean_proof_path.is_none())) {
        xao_err("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate")
    } else if (!al_truthy(xao_regular_file_p(in_path))) {
        xao_err(concat("input file not found: ", in_path))
    } else {
        let t0 = sys_time_ns();
        let base_laws = xao_builtin_laws();
        xao_let_ok_or(xao_err, (laws(
            if laws_path.is_none() {
                cons(true, base_laws)
            } else {
                xao_let_ok(claws(xao_load_laws_file(laws_path))(), cons(true, xao_append_fast(base_laws, claws)))
            }
        ))(pf(xao_parse_program_file(in_path, lib_dirs))), {
            let iters = opts.get("iters");
            let ncap = opts.get("node-cap");
            let out_path = opts.get("out");
            let want_stats = opts.get("stats");
            let (oforms, sv, crecs) = xao_optimize_program_guarded_res(al_at(pf, 0), laws, iters, ncap, (!lean_proof_path.is_none()), al_at(pf, 1));
            let dcnt = al_at(sv, 0);
            let rcnt = al_at(sv, 1);
            let vcnt = al_at(sv, 2);
            let onodes = al_at(sv, 3);
            let nnodes = al_at(sv, 4);
            let out_txt = xao_format_out(oforms);
            let ms = xao_ms_since(t0);
            let st_line = xao_format_stats(dcnt, rcnt, vcnt, al_at(sv, 5), (!laws_path.is_none()), onodes, nnodes, ms);
            if (!laws_path.is_none()) {
                xao_law_notes_loop(laws, xao_builtin_law_names_map());
            }
            if (!laws_path.is_none()) {
                xao_write_stderr(concat("alien-opt: warning: custom laws from ", laws_path, " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=", (al_at(sv, 5)).to_string(), ", not verified\n"));
            }
            if (!lean_proof_path.is_none()) {
                write_file(lean_proof_path, xao_emit_lean_proof_text(crecs, laws));
            }
            if (!out_path.is_none()) {
                write_file(out_path, out_txt);
                if al_truthy(want_stats) {
                    print(st_line);
                }
            } else {
                xao_write_stdout(out_txt);
                if al_truthy(want_stats) {
                    xao_write_stderr(concat(st_line, "\n"));
                }
            }
            0
        })
    }
}

/// Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes.
// !caps: (!io !fs !exec !try)
pub fn xa_cli_main() -> Val {
    let argv = sys_argv();
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xao_err("no arguments given (use --help for usage)")
    } else {
        xao_let_ok_or(xao_err, (opts(xao_parse_args_loop(args, xao_default_opts())))(), (if al_truthy(opts.get("help")) { xao_print_help() } else { (if al_truthy(opts.get("list-builtin-law-definitions")) { xao_list_builtin_laws(true) } else { (if al_truthy(opts.get("list-builtin-laws")) { xao_list_builtin_laws(None) } else { (if al_truthy(opts.get("self-test-in")) { xao_run_self_test_in_guarded(opts.get("self-test-in")) } else { (if al_truthy(opts.get("self-test")) { xao_run_self_test() } else { xao_run_optimize_file(opts) }) }) }) }) }))
    }
}

pub fn al_toplevel() {
    xao_builtin_law_suite((rx_fix(vec![cons(sym("x"), sym("fix"))]))(
        rx_tint(vec![cons(sym("x"), sym("total-int"))]),
        rx_tfix(vec![cons(sym("x"), sym("total-fix"))]),
        rxy_fix_int(vec![cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-int"))]),
        rxy_tint(vec![cons(sym("x"), sym("total-int")), cons(sym("y"), sym("total-int"))]),
        rxy_fix(vec![cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-fix"))]),
        rxy_tfix(vec![cons(sym("x"), sym("total-fix")), cons(sym("y"), sym("total-fix"))]),
        rxyz_tint(
            vec![
                cons(sym("x"), sym("total-int")),
                cons(sym("y"), sym("total-int")),
                cons(sym("z"), sym("total-int"))
            ]
        ),
        rxyz_tfix(
            vec![
                cons(sym("x"), sym("total-fix")),
                cons(sym("y"), sym("total-fix")),
                cons(sym("z"), sym("total-fix"))
            ]
        ),
        rc_total(vec![cons(sym("c"), sym("total"))]),
        rxs_total(vec![cons(sym("xs"), sym("total"))]),
        rab_total(vec![cons(sym("a"), sym("total")), cons(sym("b"), sym("total"))])
    ), xao_def_law(add_zero_r, None, x(), (x + 0), x, None, None, rx_fix), xao_def_law(add_zero_l, None, x(), (0 + x), x, None, None, rx_fix), xao_def_law(sub_zero_r, None, x(), (x - 0), x, None, None, rx_fix), xao_def_law(sub_self, None, x(), (x - x), 0, x(), None, rx_tint), xao_def_law(mul_one_r, None, x(), (x * 1), x, None, None, rx_fix), xao_def_law(mul_one_l, None, x(), (1 * x), x, None, None, rx_fix), xao_def_law(mul_zero_r, None, x(), (x * 0), 0, x(), None, rx_tint), xao_def_law(mul_zero_l, None, x(), (0 * x), 0, x(), None, rx_tint), xao_def_law(add_sub_cancel, None, x(y), ((x - y) + y), x, y(), None, rxy_fix_int), xao_def_law(sub_add_cancel, None, x(y), ((x + y) - y), x, y(), None, rxy_fix_int), xao_def_law(fxadd_zero_r, None, x(), al_wrap((x + 0)), x, None, None, rx_fix), xao_def_law(fxadd_zero_l, None, x(), al_wrap((0 + x)), x, None, None, rx_fix), xao_def_law(fxsub_zero_r, None, x(), al_wrap((x - 0)), x, None, None, rx_fix), xao_def_law(fxsub_self, None, x(), al_wrap((x - x)), 0, x(), None, rx_tfix), xao_def_law(fxadd_sub_cancel, None, x(y), al_wrap((al_wrap((x - y)) + y)), x, y(), None, rxy_fix), xao_def_law(fxsub_add_cancel, None, x(y), al_wrap((al_wrap((x + y)) - y)), x, y(), None, rxy_fix), xao_def_law(fxmul_one_r, None, x(), al_wrap((x * 1)), x, None, None, rx_fix), xao_def_law(fxmul_one_l, None, x(), al_wrap((1 * x)), x, None, None, rx_fix), xao_def_law(fxmul_zero_r, None, x(), al_wrap((x * 0)), 0, x(), None, rx_tfix), xao_def_law(fxmul_zero_l, None, x(), al_wrap((0 * x)), 0, x(), None, rx_tfix), xao_def_law(fxmul_2_r, None, x(), al_wrap((x * 2)), al_wrap((x << 1))), xao_def_law(fxmul_4_r, None, x(), al_wrap((x * 4)), al_wrap((x << 2))), xao_def_law(fxmul_8_r, None, x(), al_wrap((x * 8)), al_wrap((x << 3))), xao_def_law(fxmul_2_l, None, x(), al_wrap((2 * x)), al_wrap((x << 1))), xao_def_law(fxmul_4_l, None, x(), al_wrap((4 * x)), al_wrap((x << 2))), xao_def_law(fxmul_8_l, None, x(), al_wrap((8 * x)), al_wrap((x << 3))), xao_def_law(fxand_zero_r, None, x(), (x & 0), 0, x(), None, rx_tfix), xao_def_law(fxand_zero_l, None, x(), (0 & x), 0, x(), None, rx_tfix), xao_def_law(fxor_zero_r, None, x(), (x | 0), x, None, None, rx_fix), xao_def_law(fxor_zero_l, None, x(), (0 | x), x, None, None, rx_fix), xao_def_law(fxxor_zero_r, None, x(), (x ^ 0), x, None, None, rx_fix), xao_def_law(fxxor_zero_l, None, x(), (0 ^ x), x, None, None, rx_fix), xao_def_law(fxxor_self, None, x(), (x ^ x), 0, x(), None, rx_tfix), xao_def_law(fxshl_zero, None, x(), al_wrap((x << 0)), x, None, None, rx_fix), xao_def_law(fxshr_zero, None, x(), (x >> 0), x, None, None, rx_fix), xao_def_law(add_comm, true, x(y), (x + y), (y + x), x(y), x(y), rxy_tint, rxy_tint), xao_def_law(add_assoc, true, x(y, z), ((x + y) + z), (x + (y + z)), x(y, z), x(y, z), rxyz_tint, rxyz_tint), xao_def_law(mul_comm, true, x(y), (x * y), (y * x), x(y), x(y), rxy_tint, rxy_tint), xao_def_law(mul_distrib, true, x(y, z), (x * (y + z)), ((x * y) + (x * z)), x(y, z), x(y, z), rxyz_tint, rxyz_tint), xao_def_law(fxadd_comm, true, x(y), al_wrap((x + y)), al_wrap((y + x)), x(y), x(y), rxy_tfix, rxy_tfix), xao_def_law(fxadd_assoc, true, x(y, z), al_wrap((al_wrap((x + y)) + z)), al_wrap((x + al_wrap((y + z)))), x(y, z), x(y, z), rxyz_tfix, rxyz_tfix), xao_def_law(fxmul_comm, true, x(y), al_wrap((x * y)), al_wrap((y * x)), x(y), x(y), rxy_tfix, rxy_tfix), xao_def_law(fxmul_distrib, true, x(y, z), al_wrap((x * al_wrap((y + z)))), al_wrap((al_wrap((x * y)) + al_wrap((x * z)))), x(y, z), x(y, z), rxyz_tfix, rxyz_tfix), xao_def_law(if_true, None, a(b), (if true { a } else { b }), a), xao_def_law(if_false, None, a(b), (if al_truthy(None) { a } else { b }), b), xao_def_law(if_same, None, c(a), (if al_truthy(c) { a } else { a }), a, c(a), None, rc_total), xao_def_law(and_true, None, x(), (if true { x } else { None }), x), xao_def_law(and_false, None, x(), (if al_truthy(None) { x } else { None }), None), xao_def_law(or_false, None, x(), (if al_truthy(None) { None } else { x }), x), xao_def_law(or_true, None, x(), (if true { true } else { x }), true), xao_def_law(append_nil_l, None, xs(), append(None, xs), xs, None, None, rxs_total), xao_def_law(car_cons, None, a(b), head(cons(a, b)), a, b(), None, rab_total), xao_def_law(cdr_cons, None, a(b), tail(cons(a, b)), b, a(), None, rab_total));
}

