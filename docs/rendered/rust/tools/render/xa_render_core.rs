// [Alien pure view (rust) | 423 fns, 0 structs | 6 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust.
// macro
pub fn xar_lang_case(lang: Val, py_expr: Val, js_expr: Val, rs_expr: Val) -> Val {
    vec![sym("let"), vec![vec![sym("lang#"), lang]], vec![sym("if"), vec![sym("equal"), sym("lang#"), "py"], py_expr, vec![sym("if"), vec![sym("or"), vec![sym("equal"), sym("lang#"), "js"], vec![sym("equal"), sym("lang#"), "ts"]], js_expr, rs_expr]]]
}

/// Discovered pure macro (via alien-fmt --discover-macros)
/// Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
// macro
pub fn xar_str_eq2(x: Val, a: Val, b: Val) -> Val {
    vec![sym("or"), vec![sym("equal"), x, a], vec![sym("equal"), x, b]]
}

/// Flush the pending source span [seg, i) of a byte-slicing scanner onto its reversed output list.
// macro
pub fn xar_core_m_flush(s: Val, seg: Val, i: Val, acc: Val) -> Val {
    vec![sym("if"), vec![sym("fx>"), i, seg], vec![sym("cons"), vec![sym("sub"), s, seg, i], acc], acc]
}

/// Hygienic multi-substring assertion helper (evaluates hay once).
// macro
pub fn xar_has_all_in(h: Val, needles: Val) -> Val {
    if needles.is_none() {
        vec![sym("not"), None]
    } else if tail(needles).is_none() {
        vec![sym("xar-str-contains-p"), h, head(needles)]
    } else {
        vec![sym("and"), vec![sym("xar-str-contains-p"), h, head(needles)], vec![sym("xar-has-all-in"), h, unquote_splicing(tail(needles))]]
    }
}

/// Evaluate the haystack once and assert that every listed substring appears in it.
// macro
pub fn xar_has_all(hay: Val, needles: Val) -> Val {
    if needles.is_none() {
        vec![sym("progn"), hay, vec![sym("not"), None]]
    } else {
        vec![sym("let"), vec![vec![sym("h#"), hay]], vec![sym("xar-has-all-in"), sym("h#"), unquote_splicing(needles)]]
    }
}

/// Self-test parse-and-report wrapper (single-eval, 0-body safe).
// macro
pub fn xar_with_parsed(label: Val, forms_var: Val, src_expr: Val, body: Val) -> Val {
    let bforms = (if body.is_none() { vec![None] } else { body });
    vec![sym("let"), vec![vec![sym("lbl#"), label], vec![sym("pres#"), vec![sym("xar-parse-lisp"), src_expr]]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("pres#")]], vec![sym("xar-st-report"), sym("lbl#"), None, vec![sym("cdr"), sym("pres#")]], vec![sym("let"), vec![vec![forms_var, vec![sym("cdr"), sym("pres#")]]], unquote_splicing(bforms)]]]
}

/// Write rendered py/js to temp dir, validate with python3/node, unlink, run body.
// macro
pub fn xar_with_py_js_check(td: Val, stem: Val, py_out: Val, js_out: Val, py_ok: Val, py_err: Val, js_ok: Val, js_err: Val, body: Val) -> Val {
    let bforms = (if body.is_none() { vec![None] } else { body });
    vec![sym("let*"), vec![vec![sym("td#"), td], vec![sym("stem#"), stem], vec![sym("pyo#"), py_out], vec![sym("jso#"), js_out], vec![sym("pyp#"), vec![sym("xar-path-join"), sym("td#"), vec![sym("cat"), sym("stem#"), ".py"]]], vec![sym("jsp#"), vec![sym("xar-path-join"), sym("td#"), vec![sym("cat"), sym("stem#"), ".js"]]]], vec![sym("progn"), vec![sym("write-file"), sym("pyp#"), sym("pyo#")], vec![sym("write-file"), sym("jsp#"), sym("jso#")], vec![sym("bind"), vec![py_ok, py_err], vec![sym("xar-validate-py"), sym("pyp#")], vec![sym("bind"), vec![js_ok, js_err], vec![sym("xar-validate-js"), sym("jsp#")], vec![sym("progn"), vec![sym("xar-safe-unlink"), sym("pyp#")], vec![sym("xar-safe-unlink"), sym("jsp#")], unquote_splicing(bforms)]]]]]
}

/// Shared type aliases for common renderer containers and pure higher-order callbacks.
pub type XarStrList = Vec<String>;

pub type XarStrSet = HashMap<String, bool>;

pub type XarStrMap = HashMap<String, String>;

pub type XarParseRes = (bool, Val);

pub type XarMapFn<A, B> = Box<dyn Fn(A) -> B>;

pub type XarPred<A> = Box<dyn Fn(A) -> bool>;

/// Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
// !caps: !io
pub fn xar_write_stdout(s: String) -> Val {
    if (s.len() == 0) {
        None
    } else {
        write_stdout(s)
    }
}

/// Write a diagnostic directly to stderr (fd 2), never falling back to stdout.
// !caps: !io
pub fn xar_write_stderr(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, -1) == 10) {
        print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print_err(s)
    }
}

/// Emit a prefixed `alien-render: error:` message to stderr and return CLI exit code 1.
// !caps: (!io !fs)
pub fn xar_err(msg: String) -> i64 {
    xar_write_stderr(concat("alien-render: error: ", msg, "\n"));
    1
}

/// Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
/// growth.
pub fn xar_rev_append<A>(rxs: Vec<A>, tail_2: Val) -> Val {
    if rxs.is_none() {
        tail_2
    } else {
        xar_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety.
pub fn xar_append_fast<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xar_rev_append(reverse(xs), ys)
}

/// Tail-recursively apply a pure transform function to every element of a list.
pub fn xar_map_list_loop<A, B>(xs: Vec<A>, f: XarMapFn<A, B>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_map_list_loop(tail(xs), f, cons(f(head(xs)), acc))
    }
}

/// Map a pure checked function over a list preserving element order.
pub fn xar_map_list<A, B>(xs: Vec<A>, f: XarMapFn<A, B>) -> Vec<B> {
    xar_map_list_loop(xs, f, None)
}

/// Check whether a pure predicate holds for every element of a list.
pub fn xar_all_p<A>(xs: Vec<A>, pred: XarPred<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(pred(head(xs))) {
        xar_all_p(tail(xs), pred)
    } else {
        None
    }
}

/// Tail-recursive accumulator keeping only the list elements a pure predicate accepts.
pub fn xar_filter_loop<A>(xs: Vec<A>, pred: XarPred<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_filter_loop(tail(xs), pred, (if al_truthy(pred(head(xs))) { cons(head(xs), acc) } else { acc }))
    } else {
        reverse(acc)
    }
}

/// Keep the elements of a list a pure predicate accepts, preserving order and tolerating a dotted tail.
pub fn xar_filter<A>(xs: Vec<A>, pred: XarPred<A>) -> Vec<A> {
    xar_filter_loop(xs, pred, None)
}

/// Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
/// encountered.
pub fn xar_proper_list_len_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xar_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Return the length of a proper list, or -1 for improper/dotted lists.
pub fn xar_proper_list_len(xs: Val) -> Val {
    xar_proper_list_len_loop(xs, 0)
}

/// Predicate checking that a value is nil or a nil-terminated proper list.
pub fn xar_proper_list_p(xs: Val) -> Val {
    (xar_proper_list_len(xs) >= 0)
}

/// Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
// !caps: !io
pub fn xar_ms_since(t0: Val) -> Val {
    let dt = (sys_time_ns() - t0);
    if (dt < 0) {
        0
    } else {
        al_div(dt, 1000000)
    }
}

/// Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`).
pub fn xar_format_ms(dt_ns: Val) -> Val {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Return true if a path exists on disk and is not a directory.
// !caps: !fs-ro
pub fn xar_regular_file_p(path: Val) -> Val {
    let st = sys_stat(path);
    ((!st.is_none()) && (!(al_truthy(nth(3, st)))))
}

/// Unlink a temporary file only if the path is non-nil and refers to an existing regular file.
// !caps: !fs
pub fn xar_safe_unlink(path: Val) -> Val {
    if ((!path.is_none()) && al_truthy(xar_regular_file_p(path))) {
        sys_unlink(path)
    } else {
        None
    }
}

/// Join a directory prefix and child path with `/`, avoiding duplicate slashes.
pub fn xar_path_join(dir: String, name: String) -> String {
    if (dir.len() == 0) {
        name
    } else if (al_at(dir, al_wrap((dir.len() - 1))) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`.
pub fn xar_count_lines_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
    let hit = bytes_find_byte(s, i, 10);
    if (hit < 0) {
        acc
    } else {
        xar_count_lines_loop(s, al_wrap((hit + 1)), n, al_wrap((acc + 1)))
    }
}

/// Count logical lines in a rendered source string, counting a final unterminated line as one.
pub fn xar_count_lines(s: String) -> i64 {
    let n = s.len();
    if (n == 0) {
        0
    } else {
        let nls = xar_count_lines_loop(s, 0, n, 0);
        if (al_at(s, al_wrap((n - 1))) == 10) {
            nls
        } else {
            al_wrap((nls + 1))
        }
    }
}

/// Return true if a haystack byte string contains the given substring.
pub fn xar_str_contains_p(hay: String, needle: String) -> bool {
    if (needle.len() == 0) {
        true
    } else {
        (string_find(hay, needle, 0) >= 0)
    }
}

/// Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache.
pub fn xar_spaces_loop(n: i64, acc: XarStrList) -> String {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 8) {
        xar_spaces_loop(al_wrap((n - 8)), cons("        ", acc))
    } else {
        xar_spaces_loop(al_wrap((n - 1)), cons(" ", acc))
    }
}

/// Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6.
pub fn xar_indent(lvl: i64) -> String {
    match lvl {
        0 => {
            ""
        }
        1 => {
            "    "
        }
        2 => {
            "        "
        }
        3 => {
            "            "
        }
        4 => {
            "                "
        }
        5 => {
            "                    "
        }
        6 => {
            "                        "
        }
        _ => {
            xar_spaces_loop(al_wrap((lvl * 4)), None)
        }
    }
}

/// Return 2-space indentation for JS/TS output, fast-pathing nesting depths 0..6.
pub fn xar_indent2(lvl: i64) -> String {
    match lvl {
        0 => {
            ""
        }
        1 => {
            "  "
        }
        2 => {
            "    "
        }
        3 => {
            "      "
        }
        4 => {
            "        "
        }
        5 => {
            "          "
        }
        6 => {
            "            "
        }
        _ => {
            xar_spaces_loop(al_wrap((lvl * 2)), None)
        }
    }
}

/// Select 2-space indentation for JS/TS and 4-space indentation for Python/Rust.
pub fn xar_lang_indent(lang: String, lvl: i64) -> String {
    if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        xar_indent2(lvl)
    } else {
        xar_indent(lvl)
    }
}

/// Return one indentation step string for any supported human target language.
pub fn xar_lang_unit(lang: String) -> String {
    if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        "  "
    } else if (lang == "go") {
        "\t"
    } else {
        "    "
    }
}

/// Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline.
pub fn xar_indent_cont_loop(s: String, i: i64, n: i64, pad: String, seg: i64, acc: XarStrList) -> String {
    let pos = string_find(s, "\n", i);
    if (pos < 0) {
        bytes_concat(reverse(xar_core_m_flush(s, seg, n, acc)))
    } else {
        let nxt = al_wrap((pos + 1));
        if ((nxt >= n) || (al_at(s, nxt) == 10)) {
            xar_indent_cont_loop(s, nxt, n, pad, nxt, cons((&s[seg..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else {
            xar_indent_cont_loop(s, nxt, n, pad, nxt, cons(pad, cons((&s[seg..nxt] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Align continuation lines (lines 2..N) of a multi-line expression string S to indent prefix PAD.
pub fn xar_indent_cont(s: String, pad: String) -> String {
    if ((pad.len() == 0) || (string_find(s, "\n", 0) < 0)) {
        s
    } else {
        xar_indent_cont_loop(s, 0, s.len(), pad, 0, None)
    }
}

/// Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line.
pub fn xar_list_needs_wrap_p(items: XarStrList, total: i64, limit: i64) -> bool {
    if items.is_none() {
        (total > limit)
    } else {
        let it = head(items);
        if (string_find(it, "\n", 0) >= 0) {
            true
        } else {
            let next_tot = al_wrap((total + al_wrap((it.len() + (if tail(items).is_none() { 0 } else { 2 })))));
            if (next_tot > limit) {
                true
            } else {
                xar_list_needs_wrap_p(tail(items), next_tot, limit)
            }
        }
    }
}

/// Render wrapped delimited items one per indented line, optionally omitting the trailing comma on the last item.
pub fn xar_fmt_delim_items_loop(items: XarStrList, unit: String, trail: bool, acc: XarStrList) -> String {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = xar_indent_cont(head(items), unit);
        let rem = tail(items);
        let end_s = (if ((!rem.is_none()) || al_truthy(trail)) { ",\n" } else { "\n" });
        xar_fmt_delim_items_loop(rem, unit, trail, cons(concat(unit, it, end_s), acc))
    }
}

/// Format OPEN + ITEMS + CLOSE inline when short and single-line, or wrapped across indented lines when long.
pub fn xar_fmt_delim(open: String, close: String, items: XarStrList, unit: String, trail: bool, limit: i64) -> String {
    if items.is_none() {
        concat(open, close)
    } else if (tail(items).is_none() && (string_find(head(items), "\n", 0) < 0)) {
        concat(open, head(items), close)
    } else if al_truthy(xar_list_needs_wrap_p(items, al_wrap((open.len() + close.len())), limit)) {
        concat(open, "\n", xar_fmt_delim_items_loop(items, unit, trail, None), close)
    } else {
        concat(open, string_join(items, ", "), close)
    }
}

/// Render wrapped binary-operator operands with trailing OP and no newline before `)` so Go ASI, JS/TS, Rust, Python, and Erlang all parse cleanly.
pub fn xar_fmt_bin_chain_loop(parts: XarStrList, op: String, unit: String, first: bool, acc: XarStrList) -> String {
    if parts.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let it = xar_indent_cont(head(parts), unit);
        let rem = tail(parts);
        let pfx = (if al_truthy(first) { "(" } else { unit });
        let end_s = (if rem.is_none() { ")" } else { concat(" ", op, "\n") });
        xar_fmt_bin_chain_loop(rem, op, unit, None, cons(concat(pfx, it, end_s), acc))
    }
}

/// Format an n-ary logical operator chain inline when short, or wrapped inside parens with trailing operators when long.
pub fn xar_fmt_bin_chain(parts: XarStrList, op: String, unit: String, limit: i64) -> String {
    let sep = concat(" ", op, " ");
    let np = xar_proper_list_len(parts);
    let gaps = (if (np > 1) { al_wrap((np - 1)) } else { 0 });
    if (!(al_truthy(xar_list_needs_wrap_p(parts, al_wrap((2 + al_wrap((op.len() * gaps)))), limit)))) {
        concat("(", string_join(parts, sep), ")")
    } else {
        xar_fmt_bin_chain_loop(parts, op, unit, true, None)
    }
}

/// Scan string S for any newline occurring at delimiter depth 0 outside quoted string literals.
pub fn xar_has_depth0_nl_loop(s: String, i: i64, n: i64, depth: i64, in_str: i64, esc: bool) -> bool {
    if (i >= n) {
        None
    } else {
        let cc = al_at(s, i);
        if (!(in_str == 0)) {
            if al_truthy(esc) {
                xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, None)
            } else if (cc == 92) {
                xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, true)
            } else if (cc == in_str) {
                xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, 0, None)
            } else {
                xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, None)
            }
        } else if ((cc == 34) || (cc == 39)) {
            xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, cc, None)
        } else if ((cc == 40) || (cc == 91) || (cc == 123)) {
            xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0, None)
        } else if ((cc == 41) || (cc == 93) || (cc == 125)) {
            xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, (if (depth > 0) { al_wrap((depth - 1)) } else { 0 }), 0, None)
        } else if ((cc == 10) && (depth == 0)) {
            true
        } else {
            xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, 0, None)
        }
    }
}

/// Parenthesize a multi-line Python condition whenever a newline occurs at delimiter depth 0 so `if`/`elif`/`case` headers stay syntax-valid.
pub fn xar_wrap_py_cond(c: String) -> String {
    if (string_find(c, "\n", 0) < 0) {
        c
    } else if al_truthy(xar_has_depth0_nl_loop(c, 0, c.len(), 0, 0, None)) {
        concat("(\n    ", xar_indent_cont(c, "    "), "\n)")
    } else {
        c
    }
}

/// Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte.
pub fn xar_hex_nibble(v: i64) -> String {
    if (v < 10) {
        bytes_byte(al_wrap((48 + v)))
    } else {
        bytes_byte(al_wrap((87 + v)))
    }
}

/// Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals.
pub fn xar_escape_ctrl(cc: i64) -> String {
    match cc {
        10 => {
            "\\n"
        }
        13 => {
            "\\r"
        }
        9 => {
            "\\t"
        }
        34 => {
            "\\\""
        }
        92 => {
            "\\\\"
        }
        _ => {
            concat("\\x", xar_hex_nibble(((cc >> 4) & 15)), xar_hex_nibble((cc & 15)))
        }
    }
}

/// Tail-recursively slice and escape a byte string into a double-quoted host string literal.
pub fn xar_escape_str_loop(s: String, i: i64, n: i64, seg: i64, acc: XarStrList) -> String {
    if (i >= n) {
        let acc2 = xar_core_m_flush(s, seg, i, acc);
        bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    } else {
        let cc = al_at(s, i);
        if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_escape_ctrl(cc), acc2))
        } else {
            xar_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc)
        }
    }
}

/// Render an Alien string as a double-quoted literal with standard escapes for quotes, backslashes,
/// and control bytes.
pub fn xar_escape_str(s: String) -> String {
    xar_escape_str_loop(s, 0, s.len(), 0, None)
}

/// ---- non-UTF-8 string bytes -------------------------------------------------------------------------------------
/// Alien strings are byte strings. Python/JS/TS/Rust source must be valid UTF-8, so every byte of the rendered text that
/// is not part of a well-formed UTF-8 sequence is written as an escape: Python/JS/TS use the surrogateescape convention
/// the views' al_* helpers already assume (byte 0xB -> U+DC<B>, `\udcXX`); Rust (str literals cannot hold raw bytes)
/// uses U+FFFD (`\u{FFFD}`), a documented lossy view. Well-formed sequences pass through untouched.
/// Verify that a byte at the given index is in bounds and within an inclusive UTF-8 byte range.
pub fn xar_cont_p(s: Val, i: Val, n: Val, lo: Val, hi: Val) -> Val {
    ((i < n) && ((al_at(s, i) >= lo) && (al_at(s, i) <= hi)))
}

/// Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
/// ill-formed/surrogate/overlong bytes.
pub fn xar_utf8_seq_len(s: Val, i: Val, n: Val) -> Val {
    let c = al_at(s, i);
    if (c < 128) {
        1
    } else if ((c >= 194) && (c <= 223)) {
        if al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) {
            2
        } else {
            0
        }
    } else if (c == 224) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 160, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 237) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 159)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if ((c >= 225) && (c <= 239)) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 240) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 144, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if ((c >= 241) && (c <= 243)) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if (c == 244) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 143)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) &&
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else {
        0
    }
}

/// Format an isolated non-UTF-8 byte as `\udcXX` surrogateescape (Py/JS/TS) or `\u{FFFD}` (Rust).
pub fn xar_bad_byte_esc(c: Val, lang: Val) -> Val {
    if (lang == "rust") {
        "\\u{FFFD}"
    } else {
        concat("\\udc", xar_hex_nibble(((c >> 4) & 15)), xar_hex_nibble((c & 15)))
    }
}

/// SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals.
pub fn xar_ascii_scan4(s: Val, i: Val, lim: Val) -> Val {
    if (i > lim) {
        i
    } else if ((bytes_u32_at(s, i) & 2155905152) == 0) {
        xar_ascii_scan4(s, al_wrap((i + 4)), lim)
    } else {
        i
    }
}

/// Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan.
pub fn xar_find_non_ascii(s: Val, i: Val, n: Val) -> Val {
    let i0 = xar_ascii_scan4(s, i, al_wrap((n - 4)));
    xar_find_non_ascii_tail(s, i0, n)
}

/// Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes.
pub fn xar_find_non_ascii_tail(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if (al_at(s, i) >= 128) {
        i
    } else {
        xar_find_non_ascii_tail(s, al_wrap((i + 1)), n)
    }
}

/// Find the next NUL once per span; n is the sentinel when no more remain.
// local
fn xar_find_nul(s: String, i: i64, n: i64) -> i64 {
    let p = bytes_find_byte(s, i, 0);
    if (p < 0) {
        n
    } else {
        p
    }
}

/// Preserve valid UTF-8, escaping malformed bytes and replacing raw NULs without rescanning the suffix.
// local
fn xar_fix_bytes_loop(s: String, i: i64, n: i64, seg: i64, nul: i64, lang: String, acc: XarStrList) -> String {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(reverse(xar_core_m_flush(s, seg, n, acc)))
        }
    } else {
        let c = al_at(s, i);
        if (c == 0) {
            let next = al_wrap((i + 1));
            xar_fix_bytes_loop(s, next, n, next, xar_find_nul(s, next, n), lang, cons("?", xar_core_m_flush(s, seg, i, acc)))
        } else if (c < 128) {
            xar_fix_bytes_loop(s, xar_find_non_ascii(s, al_wrap((i + 1)), nul), n, seg, nul, lang, acc)
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_fix_bytes_loop(s, al_wrap((i + k)), n, seg, nul, lang, acc)
            } else {
                xar_fix_bytes_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), nul, lang, cons(xar_bad_byte_esc(c, lang), xar_core_m_flush(s, seg, i, acc)))
            }
        }
    }
}

/// Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence and
/// zero raw NUL bytes remain.
pub fn xar_fix_bytes(s: String, lang: String) -> String {
    let n = s.len();
    let nul = xar_find_nul(s, 0, n);
    let p = xar_find_non_ascii(s, 0, nul);
    if (p >= n) {
        s
    } else {
        xar_fix_bytes_loop(s, p, n, 0, nul, lang, None)
    }
}

/// Tail-recursively populate a unique map-backed membership set from a list of keys.
// !unique: m: (!map a bool), -> (!map a bool)
pub fn xar_list_to_set_loop<A>(xs: Vec<A>, m: HashMap<A, bool>) -> HashMap<A, bool> {
    if xs.is_none() {
        m
    } else {
        xar_list_to_set_loop(tail(xs), map_put(m, head(xs), true))
    }
}

/// Convert a list of keys into an O(1)-lookup map set.
pub fn xar_list_to_set<A>(xs: Vec<A>) -> HashMap<A, bool> {
    xar_list_to_set_loop(xs, HashMap::new())
}

/// Tail-recursively copy vector elements from back to front into a cons list.
pub fn xar_vec_to_list_loop<A>(v: Vec<A>, i: i64, acc: Vec<A>) -> Vec<A> {
    if (i < 0) {
        acc
    } else {
        xar_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))
    }
}

/// Convert a vector into a proper list preserving element order.
pub fn xar_vec_to_list<A>(v: Vec<A>) -> Vec<A> {
    xar_vec_to_list_loop(v, al_wrap((v.len() - 1)), None)
}

/// Detect the 3-byte UTF-8 U+2028/U+2029 line/paragraph separators (E2 80 A8/A9) that start at byte I.
// local
fn xar_core_m_ls_ps_p(s: Val, i: Val, n: Val, cc: Val) -> bool {
    (
        (cc == 226) &&
        (
            (al_wrap((i + 2)) < n) &&
            (
                (al_at(s, al_wrap((i + 1))) == 128) &&
                ((al_at(s, al_wrap((i + 2))) == 168) || (al_at(s, al_wrap((i + 2))) == 169))
            )
        )
    )
}

/// Collapse whitespace (including UTF-8 U+2028/U+2029), replace NUL and ill-formed UTF-8 bytes, and
/// truncate to 120 bytes for `--annotate` comments.
pub fn xar_compact_str_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val, last_ws: Val) -> Val {
    if ((i >= n) || (i >= 120)) {
        let acc2 = xar_core_m_flush(s, seg, i, acc);
        let out = (if (acc.is_none() && (seg == 0) && (i >= n)) { s } else { bytes_concat(reverse(acc2)) });
        if (i < n) {
            concat(out, "...")
        } else {
            out
        }
    } else {
        let cc = al_at(s, i);
        if (cc == 0) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", acc2), None)
        } else if al_truthy(xar_core_m_ls_ps_p(s, i, n, cc)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), (if al_truthy(last_ws) { acc2 } else { cons(" ", acc2) }), true)
        } else if ((cc == 10) || (cc == 13) || (cc == 9) || (cc == 32)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), (if al_truthy(last_ws) { acc2 } else { cons(" ", acc2) }), true)
        } else if (cc >= 128) {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_compact_str_loop(s, al_wrap((i + k)), n, seg, acc, None)
            } else {
                let acc2 = xar_core_m_flush(s, seg, i, acc);
                xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", acc2), None)
            }
        } else {
            xar_compact_str_loop(s, al_wrap((i + 1)), n, seg, acc, None)
        }
    }
}

/// Strip line breaks (including U+2028/U+2029), NUL bytes, and ill-formed UTF-8 bytes, and break `*/`
/// inside block comments so rendered comments stay syntactically safe across all targets.
pub fn xar_sanitize_comment_loop(s: Val, i: Val, n: Val, seg: Val, is_block: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(reverse(xar_core_m_flush(s, seg, i, acc)))
        }
    } else {
        let cc = al_at(s, i);
        if (cc == 0) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        } else if ((cc == 10) || (cc == 13)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        } else if al_truthy(xar_core_m_ls_ps_p(s, i, n, cc)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        } else if (al_truthy(is_block) &&
            (cc == 42) &&
            (al_wrap((i + 1)) < n) &&
            (al_at(s, al_wrap((i + 1))) == 47)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            xar_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
        } else if (cc >= 128) {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_sanitize_comment_loop(s, al_wrap((i + k)), n, seg, is_block, acc)
            } else {
                let acc2 = xar_core_m_flush(s, seg, i, acc);
                xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
            }
        } else {
            xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, seg, is_block, acc)
        }
    }
}

/// Make arbitrary text safe to embed inside a single-line or block comment in any target language.
pub fn xar_sanitize_comment(s: Val, is_block: Val) -> Val {
    xar_sanitize_comment_loop(s, 0, s.len(), 0, is_block, None)
}

/// Format a single-line source annotation comment showing the original Alien S-expression for
/// `--annotate`.
pub fn xar_annotate_line(form: Val, lang: Val) -> Val {
    let pfx = (if (lang == "py") { "# Alien: " } else { (if (lang == "erl") { "% Alien: " } else { (if (lang == "compact") { "; Alien: " } else { "// Alien: " }) }) });
    let raw = format_sexp(form);
    let cmp = xar_compact_str_loop(raw, 0, raw.len(), 0, None, None);
    concat(pfx, cmp, "\n")
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xar_skip_shebang(s: Val, n: Val) -> Val {
    if ((n >= 2) && (al_at(s, 0) == 35) && (al_at(s, 1) == 33)) {
        let nl = bytes_find_byte(s, 2, 10);
        if (nl < 0) {
            n
        } else {
            al_wrap((nl + 1))
        }
    } else {
        0
    }
}

/// Advance past ASCII whitespace and `;`-to-newline comments during raw-source scanning.
pub fn xar_skip_ws(s: Val, idx: Val, n: Val) -> Val {
    let p = bytes_skip_ws(s, idx);
    if (p >= n) {
        n
    } else if (al_at(s, p) == 59) {
        let nl = bytes_find_byte(s, al_wrap((p + 1)), 10);
        if (nl < 0) {
            n
        } else {
            xar_skip_ws(s, al_wrap((nl + 1)), n)
        }
    } else {
        p
    }
}

/// Locate the first backslash before a closing quote, or return -1 when the string needs no
/// unescaping.
pub fn xar_find_bs_before(s: Val, idx: Val, end: Val) -> Val {
    if (idx >= end) {
        -1
    } else if (al_at(s, idx) == 92) {
        idx
    } else {
        xar_find_bs_before(s, al_wrap((idx + 1)), end)
    }
}

/// |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
/// unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
pub fn xar_bar_end(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 92) {
            xar_bar_end(s, al_wrap((i + 2)), n)
        } else if (c == 124) {
            al_wrap((i + 1))
        } else {
            xar_bar_end(s, al_wrap((i + 1)), n)
        }
    }
}

/// Return the end offset of an atom token, matching `|...|` escaped symbols identically to the
/// compiler reader.
pub fn xar_atom_end(s: Val, i: Val, n: Val, from: Val) -> Val {
    if (al_at(s, i) == 124) {
        xar_bar_end(s, al_wrap((i + 1)), n)
    } else {
        bytes_scan_atom(s, from)
    }
}

/// Skip a balanced S-expression body (starting with `depth >= 1` inside `(`) using native scanners.
// local
fn xar_fast_skip_sexpr(src: String, idx: i64, n: i64, depth: i64) -> i64 {
    let p = bytes_skip_ws(src, idx);
    if (p >= n) {
        n
    } else {
        let cc = al_at(src, p);
        if (cc == 41) {
            if (depth <= 1) {
                al_wrap((p + 1))
            } else {
                xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, al_wrap((depth - 1)))
            }
        } else if (cc == 40) {
            xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, al_wrap((depth + 1)))
        } else if (cc == 59) {
            let nl = bytes_find_byte(src, al_wrap((p + 1)), 10);
            if (nl < 0) {
                n
            } else {
                xar_fast_skip_sexpr(src, al_wrap((nl + 1)), n, depth)
            }
        } else if (cc == 34) {
            xar_fast_skip_sexpr(src, xar_cs_skip_str(src, al_wrap((p + 1)), n), n, depth)
        } else if (cc == 124) {
            xar_fast_skip_sexpr(src, xar_bar_end(src, al_wrap((p + 1)), n), n, depth)
        } else if ((cc == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, al_wrap((depth + 1)))
        } else if ((cc == 39) || (cc == 96)) {
            xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, depth)
        } else if (cc == 44) {
            let step = (if ((al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
            xar_fast_skip_sexpr(src, al_wrap((p + step)), n, depth)
        } else {
            let end = bytes_scan_atom(src, al_wrap((p + 1)));
            xar_fast_skip_sexpr(src, (if (end <= p) { al_wrap((p + 1)) } else { end }), n, depth)
        }
    }
}

/// Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
/// vector literals: #(a b) is carried as (__xa_vec_lit a b).
/// Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
/// `(__xa_vec_lit ...)` forms.
pub fn xar_vl_list(x: Val, acc: Val) -> Val {
    if pairp(x) {
        xar_vl_list(tail(x), cons(xar_vl(head(x)), acc))
    } else {
        xar_rev_append(acc, xar_vl(x))
    }
}

/// Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation.
pub fn xar_vl_vec(v: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        cons(sym("__xa_vec_lit"), acc)
    } else {
        xar_vl_vec(v, al_wrap((i - 1)), cons(xar_vl(al_at(v, i)), acc))
    }
}

/// Recursively adapt `parse-lisp` output by converting vector literals into `(__xa_vec_lit ...)` AST
/// nodes.
pub fn xar_vl(x: Val) -> Val {
    if pairp(x) {
        xar_vl_list(x, None)
    } else if vecp(x) {
        xar_vl_vec(x, al_wrap((x.len() - 1)), None)
    } else {
        x
    }
}

/// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
pub fn xar_lc_first(msg: Val) -> Val {
    if (stringp(msg) && (msg.len() > 0)) {
        concat(string_downcase((&msg[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), (&msg[1..msg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        msg
    }
}

/// Zero-allocation check: does parsed AST contain any vector literal #( ... )?
pub fn xar_has_vec_loop(x: Val) -> Val {
    if pairp(x) {
        let a = head(x);
        if (vecp(a) || (pairp(a) && al_truthy(xar_has_vec_loop(a)))) {
            true
        } else {
            xar_has_vec_loop(tail(x))
        }
    } else if vecp(x) {
        true
    } else {
        None
    }
}

/// Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
/// lower-casing error text.
pub fn xar_parse_lisp(src: String) -> XarParseRes {
    let r = try_parse_lisp(src);
    if al_eq(al_at(r, 0), sym("ok")) {
        let ast = al_at(r, 1);
        cons(
            true,
            if ((string_find(src, "#(", 0) < 0) || (!al_truthy(xar_has_vec_loop(ast)))) {
                ast
            } else {
                xar_vl(ast)
            }
        )
    } else {
        cons(None, xar_lc_first(al_at(r, 1)))
    }
}

/// Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
/// as bare identifiers.
pub fn xar_kw_py() -> HashMap<Val, Val> {
    xar_list_to_set(vec![
        "False",
        "None",
        "True",
        "and",
        "as",
        "assert",
        "async",
        "await",
        "break",
        "class",
        "continue",
        "def",
        "del",
        "elif",
        "else",
        "except",
        "finally",
        "for",
        "from",
        "global",
        "if",
        "import",
        "in",
        "is",
        "lambda",
        "nonlocal",
        "not",
        "or",
        "pass",
        "raise",
        "return",
        "try",
        "while",
        "with",
        "yield",
        "match",
        "case",
        "type"
    ])
}

/// Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
pub fn xar_kw_js() -> HashMap<Val, Val> {
    xar_list_to_set(vec![
        "var",
        "let",
        "const",
        "function",
        "return",
        "class",
        "new",
        "delete",
        "in",
        "of",
        "default",
        "switch",
        "case",
        "break",
        "continue",
        "try",
        "catch",
        "finally",
        "throw",
        "typeof",
        "void",
        "this",
        "super",
        "import",
        "export",
        "null",
        "true",
        "false",
        "do",
        "while",
        "for",
        "if",
        "else",
        "with",
        "yield",
        "await",
        "async",
        "enum",
        "interface",
        "package",
        "private",
        "protected",
        "public",
        "static",
        "implements",
        "debugger",
        "arguments",
        "eval",
        "extends",
        "instanceof"
    ])
}

/// Reserved Rust keywords (including strict and reserved-for-future keywords).
pub fn xar_kw_rust() -> HashMap<Val, Val> {
    xar_list_to_set(vec![
        "fn",
        "let",
        "mut",
        "match",
        "if",
        "else",
        "loop",
        "while",
        "for",
        "in",
        "return",
        "struct",
        "enum",
        "impl",
        "trait",
        "pub",
        "use",
        "mod",
        "type",
        "const",
        "static",
        "ref",
        "move",
        "self",
        "Self",
        "super",
        "crate",
        "where",
        "as",
        "break",
        "continue",
        "true",
        "false",
        "async",
        "await",
        "dyn",
        "box",
        "extern",
        "unsafe",
        "abstract",
        "become",
        "do",
        "final",
        "macro",
        "override",
        "priv",
        "try",
        "typeof",
        "unsized",
        "virtual",
        "yield"
    ])
}

/// Return the reserved-keyword map for the selected target language.
pub fn xar_kw_map(lang: String) -> HashMap<Val, Val> {
    if (lang == "py") {
        xar_kw_py()
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        xar_kw_js()
    } else {
        xar_kw_rust()
    }
}

/// Test whether an ASCII byte is alphanumeric or an underscore.
pub fn xar_is_alnum_or_under(cc: Val) -> Val {
    (
        ((cc >= 97) && (cc <= 122)) ||
        (((cc >= 65) && (cc <= 90)) || (((cc >= 48) && (cc <= 57)) || (cc == 95)))
    )
}

/// Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged.
pub fn xar_cap_cc(cc: Val) -> Val {
    if ((cc >= 97) && (cc <= 122)) {
        bytes_byte(al_wrap((cc - 32)))
    } else {
        bytes_byte(cc)
    }
}

/// Return true for targets that use camelCase identifier sanitization (JS and TS).
pub fn xar_is_camel(lang: Val) -> Val {
    xar_str_eq2(lang, "js", "ts")
}

/// Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
/// camelCase identifier tokens.
pub fn xar_san_special(cc: Val, camel: Val, has_out: Val) -> Val {
    match cc {
        63 => {
            if al_truthy(camel) {
                "P"
            } else {
                "_p"
            }
        }
        33 => {
            if al_truthy(camel) {
                "Bang"
            } else {
                "_bang"
            }
        }
        43 => {
            if al_truthy(camel) {
                "Plus"
            } else {
                "_plus_"
            }
        }
        42 => {
            if al_truthy(camel) {
                "Star"
            } else {
                "_star_"
            }
        }
        47 => {
            if al_truthy(camel) {
                "Div"
            } else {
                "_div_"
            }
        }
        60 => {
            if al_truthy(camel) {
                "Lt"
            } else {
                "_lt_"
            }
        }
        62 => {
            if al_truthy(camel) {
                "Gt"
            } else {
                "_gt_"
            }
        }
        61 => {
            if al_truthy(camel) {
                "Eq"
            } else {
                "_eq_"
            }
        }
        46 => {
            if al_truthy(camel) {
                "Dot"
            } else {
                "_dot_"
            }
        }
        58 => {
            "_"
        }
        _ => {
            if al_truthy(has_out) {
                "_"
            } else {
                "_"
            }
        }
    }
}

/// Tail-recursively sanitize an Alien symbol into a valid snake_case or camelCase identifier, turning
/// `->` into `to`/`_to_`.
pub fn xar_san_loop(s: Val, i: Val, n: Val, seg: Val, camel: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(reverse(xar_core_m_flush(s, seg, i, acc)))
        }
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            let tok = (if al_truthy(camel) { (if acc2.is_none() { "to" } else { "To" }) } else { "_to_" });
            xar_san_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), camel, camel, cons(tok, acc2))
        } else if (cc == 45) {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            if al_truthy(camel) {
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, (!acc2.is_none()), (if acc2.is_none() { cons("_", acc2) } else { acc2 }))
            } else {
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons("_", acc2))
            }
        } else if al_truthy(xar_is_alnum_or_under(cc)) {
            if (al_truthy(cap_next) && (cc >= 97) && (cc <= 122)) {
                let acc2 = xar_core_m_flush(s, seg, i, acc);
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(xar_cap_cc(cc), acc2))
            } else {
                xar_san_loop(s, al_wrap((i + 1)), n, seg, camel, None, acc)
            }
        } else {
            let acc2 = xar_core_m_flush(s, seg, i, acc);
            let tok = xar_san_special(cc, camel, (!acc2.is_none()));
            xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(tok, acc2))
        }
    }
}

/// Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
/// a target keyword.
pub fn xar_fix_ident_head(s: Val, kw: Val) -> Val {
    let s1 = (if (s.len() == 0) { "_" } else { s });
    let c0 = al_at(s1, 0);
    let s2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("_", s1) } else { s1 });
    if kw.contains_key(s2) {
        concat(s2, "_")
    } else {
        s2
    }
}

/// Find the byte index of the last `/` in a symbol name, or -1 if none exists.
pub fn xar_last_slash_loop(s: Val, i: Val, n: Val, last: Val) -> Val {
    if (i >= n) {
        last
    } else {
        xar_last_slash_loop(s, al_wrap((i + 1)), n, (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Return the `mod/member` split index of a symbol name (its last `/`), or -1 for slash-free names and
/// the division operators `/`, `fx/` and `f64/`.
// local
fn xar_core_m_sym_slash(raw: Val, n: Val) -> Val {
    if ((raw == "/") || (raw == "fx/") || (raw == "f64/") || (bytes_find_byte(raw, 0, 47) < 0)) {
        -1
    } else {
        xar_last_slash_loop(raw, 0, n, -1)
    }
}

/// Split a dotted module path (e.g. `a.b.c`) into its component segment strings.
pub fn xar_split_dot_loop(s: String, i: i64, n: i64, start: i64, acc: XarStrList) -> XarStrList {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xar_split_dot_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xar_split_dot_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Sanitize each segment of a dotted module path into a target-valid identifier.
pub fn xar_fmt_mod_segs(segs: XarStrList, lang: String, kw: HashMap<Val, Val>, acc: XarStrList) -> XarStrList {
    if acc.is_none() {
        xar_map_list(segs, (|seg| {
            xar_sanitize_ident(seg, lang, kw)
        }))
    } else {
        xar_append_fast(reverse(acc), xar_map_list(segs, (|seg| {
            xar_sanitize_ident(seg, lang, kw)
        })))
    }
}

/// Render a dotted Alien module path using `::` in Rust and `.` in Python/JS/TS.
pub fn xar_fmt_mod_path(modraw: String, lang: String, kw: HashMap<Val, Val>) -> String {
    let sep = (if (lang == "rust") { "::" } else { "." });
    let segs = xar_split_dot_loop(modraw, 0, modraw.len(), 0, None);
    let fsegs = xar_fmt_mod_segs(segs, lang, kw, None);
    string_join(fsegs, sep)
}

/// Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map.
pub fn xar_kw_lang_from_map(kw: Val) -> Val {
    if kw.contains_key("mut") {
        "rust"
    } else if kw.contains_key("elif") {
        "py"
    } else {
        "ts"
    }
}

/// Sanitize a raw symbol using the precomputed injective mangling override (`mg:`) when available,
/// preserving `_`.
pub fn xar_sanitize_ident(raw: Val, lang: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let sc = kw.get(sym("scache"));
        let hit = (if sc.is_none() { None } else { sc.get(raw) });
        if (!hit.is_none()) {
            hit
        } else {
            let mg = kw.get(concat("mg: ", raw));
            if (!mg.is_none()) {
                mg
            } else {
                xar_sanitize_ident_base(raw, lang, kw)
            }
        }
    }
}

/// `p/m` is a module-qualified reference only when p names a module or import alias declared by the program
/// (the keyword map built by xar-build-mangle carries "qm: <lowercase name>") and the whole symbol is not itself
/// a top-level declaration or one of its helpers ("tl: <lowercase name>", e.g. accessor `|m/s-x|` of struct `|m/s|`).
/// Any other name containing `/` (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized
/// like every other special char, never turned into `a.b` / `a::b`. Without a mangling table the legacy rule applies.
pub fn xar_qual_prefix_ok(raw: Val, pfx: Val, kw: Val) -> Val {
    (
        (!(al_truthy(xar_top_slash_sym_p(raw, kw)))) &&
        ((!kw.contains_key("qm-on")) || kw.contains_key(concat("qm: ", string_downcase(pfx))))
    )
}

/// Test whether a whole symbol was marked as a top-level slash-bearing declaration (or a derived
/// helper of one), so splitting it at the slash would resolve it to the wrong entity.
pub fn xar_top_slash_sym_p(raw: Val, kw: Val) -> Val {
    ((!kw.is_none()) && kw.contains_key(concat("tl: ", string_downcase(raw))))
}

/// Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
/// Lisp names.
pub fn xar_sanitize_ident_base(raw: Val, lang: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let n = raw.len();
        let sl = xar_core_m_sym_slash(raw, n);
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            al_truthy(xar_qual_prefix_ok(raw, (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sep = (if (lang == "rust") { "::" } else { "." });
            concat(xar_fmt_mod_path(pfx, lang, kw), sep, xar_sanitize_ident(mem, lang, kw))
        } else {
            let camel = xar_is_camel(lang);
            let base = xar_san_loop(raw, 0, n, 0, camel, None, None);
            let fixed = xar_fix_ident_head(base, kw);
            if ((lang == "rust") && (fixed == "_")) {
                "_wild"
            } else {
                fixed
            }
        }
    }
}

/// Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`.
pub fn xar_pascal_loop(s: Val, i: Val, n: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xar_pascal_loop(s, al_wrap((i + 2)), n, true, cons("To", acc))
        } else if ((cc == 45) || (cc == 95)) {
            xar_pascal_loop(s, al_wrap((i + 1)), n, true, acc)
        } else if al_truthy(xar_is_alnum_or_under(cc)) {
            let ch = (if al_truthy(cap_next) { xar_cap_cc(cc) } else { bytes_byte(cc) });
            xar_pascal_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        } else {
            let tok = xar_san_special(cc, true, (!acc.is_none()));
            xar_pascal_loop(s, al_wrap((i + 1)), n, true, cons(tok, acc))
        }
    }
}

/// Sanitize a raw type or variant name into a keyword-safe PascalCase identifier.
pub fn xar_pascal_ident(raw: Val, kw: Val) -> Val {
    let base = xar_pascal_loop(raw, 0, raw.len(), true, None);
    xar_fix_ident_head(base, kw)
}

/// Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes.
pub fn xar_mod_flat_segs_loop(segs: XarStrList, lang: String, kw: HashMap<Val, Val>, acc: XarStrList) -> String {
    if segs.is_none() {
        string_join(reverse(acc), "_")
    } else {
        xar_mod_flat_segs_loop(tail(segs), lang, kw, cons(xar_sanitize_ident(head(segs), lang, kw), acc))
    }
}

/// Convert dotted module segments into concatenated PascalCase tokens for flattened Py/JS type
/// prefixes.
pub fn xar_mod_pascal_segs_loop(segs: XarStrList, kw: HashMap<Val, Val>, acc: XarStrList) -> String {
    if segs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let p = xar_pascal_loop(head(segs), 0, head(segs).len(), true, None);
        xar_mod_pascal_segs_loop(tail(segs), kw, cons(xar_fix_ident_head(p, kw), acc))
    }
}

/// Build the flattened `mod_sub` value prefix used when lowering inline modules into top-level Py/JS
/// code.
pub fn xar_mod_flat_pfx(mlow: String, lang: String, kw: HashMap<Val, Val>) -> String {
    let segs = xar_split_dot_loop(mlow, 0, mlow.len(), 0, None);
    xar_mod_flat_segs_loop(segs, lang, kw, None)
}

/// Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS.
pub fn xar_mod_pascal_pfx(mlow: String, kw: HashMap<Val, Val>) -> String {
    let segs = xar_split_dot_loop(mlow, 0, mlow.len(), 0, None);
    xar_mod_pascal_segs_loop(segs, kw, None)
}

/// Check whether a lowercased module name was declared inline in the current file's symbol table.
pub fn xar_inline_mod_p(mlow: Val, stbl: Val) -> Val {
    ((!stbl.is_none()) && ((!mlow.is_none()) && stbl.contains_key(concat("__inline_mod_", mlow))))
}

/// Check whether a lowercased alias name collides with the root namespace segment of any inline module.
pub fn xar_inline_mod_root_p(alow: Val, stbl: Val) -> Val {
    (
        (!stbl.is_none()) &&
        ((!alow.is_none()) && stbl.contains_key(concat("__inline_mod_root_", alow)))
    )
}

/// Resolve a TypeScript qualified `alias/member` reference to its effective prefix (`alias` rename for
/// disambiguated external ES imports, or full `a.b` namespace path when an inline alias collides with
/// an inline module root).
pub fn xar_ts_resolve_alias_pfx(raw: Val, env: Val, stbl: Val) -> Val {
    if (env.is_none() || stbl.is_none()) {
        (None, None)
    } else {
        let n = raw.len();
        let sl = xar_core_m_sym_slash(raw, n);
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            (!(al_truthy(xar_top_slash_sym_p(raw, xar_env_kw(env)))))) {
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = xar_env_aliases(env);
            let ts_al = (if al.is_none() { None } else { al.get(concat("__ts_alias_", pfx)) });
            if (!ts_al.is_none()) {
                (ts_al, mem)
            } else {
                let tm = (if al.is_none() { None } else { al.get(pfx) });
                if ((!tm.is_none()) &&
                    al_truthy(xar_inline_mod_p(tm, stbl)) &&
                    al_truthy(xar_inline_mod_root_p(pfx, stbl))) {
                    (xar_fmt_mod_path(tm, "ts", xar_env_kw(env)), mem)
                } else {
                    (None, None)
                }
            }
        } else {
            (None, None)
        }
    }
}

/// Check whether an inline module defines a given value/function/accessor symbol.
pub fn xar_mod_has_def_p(mlow: Val, syml: Val, stbl: Val) -> Val {
    if (!stbl.is_none()) {
        if (!mlow.is_none()) {
            {
                let md = stbl.get(concat("__mod_defs_", mlow));
                ((!md.is_none()) && md.contains_key(syml))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether an inline module declares a given struct, type alias, or algebraic data type/variant.
pub fn xar_mod_has_type_p(mlow: Val, syml: Val, stbl: Val) -> Val {
    (
        (!stbl.is_none()) &&
        ((!mlow.is_none()) && stbl.contains_key(concat("__mod_type_", mlow, "/", syml)))
    )
}

/// Return true when a raw type/variant name was declared directly at top level (never a module member).
pub fn xar_top_type_p(raw: Val, stbl: Val) -> Val {
    ((!stbl.is_none()) && stbl.contains_key(concat("__top_type_", string_downcase(raw))))
}

/// Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
/// bare member name.
pub fn xar_resolve_mod_sym(raw: Val, is_type: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        (None, None)
    } else {
        let low = string_downcase(raw);
        let cm = xar_env_curmod(env);
        if (al_truthy(is_type) && al_truthy(xar_mod_has_type_p(cm, low, stbl))) {
            (cm, raw)
        } else {
            let n = raw.len();
            let sl = xar_core_m_sym_slash(raw, n);
            if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
                let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let al = xar_env_aliases(env);
                let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
                if (al_truthy(xar_inline_mod_p(tm, stbl)) &&
                    (!(al_truthy(xar_top_slash_sym_p(raw, xar_env_kw(env))))) &&
                    (!(al_truthy(is_type) &&
                        (!(al_truthy(xar_mod_has_type_p(tm, string_downcase(mem), stbl)))) &&
                        al_truthy(xar_top_type_p(raw, stbl))))) {
                    (tm, mem)
                } else {
                    (None, None)
                }
            } else {
                let hit_cm = if al_truthy(is_type) {
                    xar_mod_has_type_p(cm, low, stbl)
                } else {
                    xar_mod_has_def_p(cm, low, stbl)
                };
                if al_truthy(hit_cm) {
                    (cm, raw)
                } else {
                    let uq = xar_env_unqual(env);
                    let tm = (if uq.is_none() { None } else { uq.get(low) });
                    if al_truthy(xar_inline_mod_p(tm, stbl)) {
                        (tm, raw)
                    } else {
                        (None, None)
                    }
                }
            }
        }
    }
}

/// Return the collision-resolved `__pascal_<key>` base recorded by the pre-scan, or NAME's plain
/// PascalCase spelling when the symbol table has no entry.
// local
fn xar_core_m_pascal_base(stbl: Val, key: Val, name: Val) -> Val {
    let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", key)) });
    if hit.is_none() {
        xar_pascal_loop(name, 0, name.len(), true, None)
    } else {
        hit
    }
}

/// Look up the PascalCase base the enclosing inline module declared for a type name, or nil outside a
/// module or when the module declares no such type.
// local
fn xar_core_m_curmod_pascal(raw: Val, env: Val, stbl: Val) -> Val {
    let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
    if ((!cm.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__pascal_", cm, "/", string_downcase(raw)))
    } else {
        None
    }
}

/// Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
/// types in Py/JS and honoring module-local declaration casing and colliding TS namespace aliases.
pub fn xar_lookup_pascal_in(raw: Val, env: Val, stbl: Val, kw: Val, lang: Val) -> Val {
    if al_truthy(xar_str_eq2(lang, "py", "js")) {
        let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
        if (!tmod.is_none()) {
            let mbase = xar_core_m_pascal_base(stbl, concat(tmod, "/", string_downcase(mem)), mem);
            xar_fix_ident_head(concat(xar_mod_pascal_pfx(tmod, kw), "__", mbase), kw)
        } else {
            xar_lookup_pascal(raw, stbl, kw)
        }
    } else if (lang == "ts") {
        let hit_cm = xar_core_m_curmod_pascal(raw, env, stbl);
        if (!hit_cm.is_none()) {
            xar_fix_ident_head(hit_cm, kw)
        } else if al_truthy(xar_top_type_p(raw, stbl)) {
            xar_lookup_pascal(raw, stbl, kw)
        } else {
            let (tpfx, mem) = xar_ts_resolve_alias_pfx(raw, env, stbl);
            if (!tpfx.is_none()) {
                let al = xar_env_aliases(env);
                let sl = xar_last_slash_loop(raw, 0, raw.len(), -1);
                let pfx_low = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let tm = (if al.is_none() { None } else { al.get(pfx_low) });
                let qlow = (if tm.is_none() { string_downcase(mem) } else { concat(tm, "/", string_downcase(mem)) });
                let mbase = xar_core_m_pascal_base(stbl, qlow, mem);
                concat(tpfx, ".", xar_fix_ident_head(mbase, kw))
            } else {
                xar_lookup_pascal(raw, stbl, kw)
            }
        }
    } else {
        let hit_cm = xar_core_m_curmod_pascal(raw, env, stbl);
        if (!hit_cm.is_none()) {
            xar_fix_ident_head(hit_cm, kw)
        } else {
            xar_lookup_pascal(raw, stbl, kw)
        }
    }
}

/// Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
/// `mod/Type` paths only when the prefix is a declared module/alias and the name is not a top-level bare type.
pub fn xar_lookup_pascal(raw: Val, stbl: Val, kw: Val) -> Val {
    let n = raw.len();
    let sl = xar_core_m_sym_slash(raw, n);
    if ((sl > 0) &&
        (al_wrap((sl + 1)) < n) &&
        al_truthy(xar_qual_prefix_ok(raw, (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw)) &&
        (!(al_truthy(xar_top_type_p(raw, stbl))))) {
        let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let lang = xar_kw_lang_from_map(kw);
        let sep = (if (lang == "rust") { "::" } else { "." });
        let mbase = xar_core_m_pascal_base(stbl, string_downcase(raw), mem);
        concat(xar_fmt_mod_path(pfx, lang, kw), sep, xar_fix_ident_head(mbase, kw))
    } else {
        xar_fix_ident_head(xar_core_m_pascal_base(stbl, string_downcase(raw), raw), kw)
    }
}

/// Scope env: (vec rmap used kw curmod aliases unqual)
/// Create a fresh scope environment initialized with the target language's plain keyword map.
pub fn xar_env_empty(lang: Val) -> Val {
    vec![HashMap::new(), HashMap::new(), xar_kw_map(lang), None, HashMap::new(), HashMap::new()]
}

/// Create a fresh scope environment initialized with the program's injective-mangled keyword map from
/// the symbol table.
pub fn xar_env_empty_s(lang: Val, stbl: Val) -> Val {
    vec![HashMap::new(), HashMap::new(), xar_stbl_kw(stbl, lang), None, HashMap::new(), HashMap::new()]
}

/// Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector.
pub fn xar_env_rmap(env: Vec<Val>) -> Val {
    al_at(env, 0)
}

/// Read the set of rendered identifiers already bound in the current lexical scope.
pub fn xar_env_used(env: Vec<Val>) -> Val {
    al_at(env, 1)
}

/// Read the keyword and injective-mangling table from a scope environment vector.
pub fn xar_env_kw(env: Vec<Val>) -> Val {
    al_at(env, 2)
}

/// Read the enclosing inline module name (or nil at top level) from a scope environment.
pub fn xar_env_curmod(env: Vec<Val>) -> Val {
    al_vec_get_or(env, 3, None)
}

/// Read the import-alias map (`alias -> module`) from a scope environment.
pub fn xar_env_aliases(env: Vec<Val>) -> Val {
    al_vec_get_or(env, 4, None)
}

/// Read the unqualified-import map (`member -> module`) from a scope environment.
pub fn xar_env_unqual(env: Vec<Val>) -> Val {
    al_vec_get_or(env, 5, None)
}

/// Return a copy of the scope environment updated with a new module context, import aliases, and
/// unqualified imports.
pub fn xar_env_with_mod(env: Vec<Val>, curmod: Val, aliases: Val, unqual: Val) -> Vec<Val> {
    vec![xar_env_rmap(env), xar_env_used(env), xar_env_kw(env), curmod, aliases, unqual]
}

/// Return a copy of the scope environment with an updated set of used rendered names.
pub fn xar_env_with_used(env: Vec<Val>, used: Val) -> Vec<Val> {
    vec![
        xar_env_rmap(env),
        used,
        xar_env_kw(env),
        xar_env_curmod(env),
        xar_env_aliases(env),
        xar_env_unqual(env)
    ]
}

/// Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions.
pub fn xar_merge_used_loop(ks: XarStrList, dst: XarStrSet) -> XarStrSet {
    if ks.is_none() {
        dst
    } else {
        xar_merge_used_loop(tail(ks), map_put(dst, head(ks), true))
    }
}

/// Pick the lowest unused `base_N` suffix that collides with neither local bindings nor program-wide
/// mangled names.
pub fn xar_env_fresh_loop(base: Val, k: Val, used: Val, kw: Val) -> Val {
    let cand = concat(base, "_", k.to_string());
    if (used.contains_key(cand) || kw.contains_key(concat("out: ", cand))) {
        xar_env_fresh_loop(base, al_wrap((k + 1)), used, kw)
    } else {
        cand
    }
}

/// Allocate a lexical binder in the scope environment, deduplicating shadows and renaming away from
/// renderer-internal names.
pub fn xar_env_alloc(raw_sym: Val, env: Val, lang: Val, dedup_always: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_v" });
    let kw = xar_env_kw(env);
    let base = xar_sanitize_ident(raw, lang, kw);
    let rmap = xar_env_rmap(env);
    let used = xar_env_used(env);
    let need_fresh = al_or(
        if al_truthy(al_or(xar_is_camel(lang), || dedup_always)) {
            used.contains_key(base)
        } else {
            None
        },
        || al_or(
            (if al_truthy(dedup_always) { used.contains_key(base) } else { None }),
            || kw.contains_key(concat("int: ", base))
        )
    );
    let chosen = (if al_truthy(need_fresh) { xar_env_fresh_loop(base, 2, used, kw) } else { base });
    let nrmap = map_put(rmap, raw, chosen);
    let nused = map_put(map_put(used, chosen, true), concat("__xar_loc_", raw), true);
    (chosen, vec![nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])
}

/// Collect the `__xar_loc_*` shadow markers from a `used` map so a rebuilt body scope keeps knowing
/// which raw names a binder masks.
pub fn xar_env_loc_marks_loop(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if ((head(ks).len() >= 10) &&
        ((&head(ks)[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xar_loc_")) {
        xar_env_loc_marks_loop(tail(ks), cons(head(ks), acc))
    } else {
        xar_env_loc_marks_loop(tail(ks), acc)
    }
}

/// Return the `__xar_loc_*` marker keys of a `used` map.
pub fn xar_env_loc_marks(used: Val) -> Val {
    if used.is_none() {
        None
    } else {
        xar_env_loc_marks_loop(map_keys(used), None)
    }
}

/// Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
/// forced.
pub fn xar_env_alloc_wild(raw_sym: Val, env: Val, lang: Val, dedup_always: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_" });
    if ((raw == "_") && (!al_truthy(dedup_always))) {
        ("_", env)
    } else {
        xar_env_alloc(raw_sym, env, lang, dedup_always)
    }
}

/// Resolve a symbol reference through lexical renames and module scoping, optionally qualifying a
/// bare Rust trait method with an unambiguous bound in scope.
pub fn xar_env_lookup_in_opt(raw: Val, env: Val, stbl: Val, lang: Val, qual_bound: bool) -> Val {
    let hit = xar_env_rmap(env).get(raw);
    if (al_truthy(hit) && (!((lang == "rust") && (hit == "_")))) {
        hit
    } else if al_truthy(xar_str_eq2(lang, "py", "js")) {
        let (tmod, mem) = xar_resolve_mod_sym(raw, None, env, stbl);
        if (!tmod.is_none()) {
            let kw = xar_env_kw(env);
            xar_fix_ident_head(concat(xar_mod_flat_pfx(tmod, lang, kw), "__", xar_sanitize_ident(mem, lang, kw)), kw)
        } else {
            xar_sanitize_ident(raw, lang, xar_env_kw(env))
        }
    } else if (lang == "ts") {
        let (tpfx, mem) = xar_ts_resolve_alias_pfx(raw, env, stbl);
        if (!tpfx.is_none()) {
            let kw = xar_env_kw(env);
            concat(tpfx, ".", xar_sanitize_ident(mem, "ts", kw))
        } else {
            let kw = xar_env_kw(env);
            let low = string_downcase(raw);
            let cm = xar_env_curmod(env);
            let uq = xar_env_unqual(env);
            let has_tr = ((!stbl.is_none()) && stbl.contains_key("__has_traits"));
            let tm = (if (uq.is_none() || (!al_truthy(has_tr))) { None } else { uq.get(low) });
            let cm_tkey = if (al_truthy(has_tr) && (!cm.is_none())) {
                xar_method_trait(concat(cm, "/", low), stbl)
            } else {
                None
            };
            let cm_ext_fwd = if (!cm_tkey.is_none()) {
                {
                    let recs = xar_trait_impl_recs(cm_tkey, stbl);
                    ((!recs.is_none()) && (!(xar_impl_rec_mod(xar_list_last(recs)) == cm)))
                }
            } else {
                None
            };
            if ((!tm.is_none()) && al_truthy(xar_inline_mod_p(tm, stbl))) {
                concat(xar_fmt_mod_path(tm, "ts", kw), ".", xar_sanitize_ident(raw, "ts", kw))
            } else if al_truthy(cm_ext_fwd) {
                concat(xar_fmt_mod_path(cm, "ts", kw), ".", xar_sanitize_ident(raw, "ts", kw))
            } else {
                xar_sanitize_ident(raw, lang, kw)
            }
        }
    } else if (lang == "rust") {
        let kw = xar_env_kw(env);
        let id = xar_sanitize_ident(raw, lang, kw);
        let tv = (if al_truthy(qual_bound) { xar_cur_bound_tv_in(raw, env, stbl) } else { None });
        let cm = xar_env_curmod(env);
        if (!tv.is_none()) {
            concat(tv, "::", xar_sanitize_ident(xar_key_base(raw), lang, kw))
        } else if (id == "_") {
            "_wild"
        } else if ((!cm.is_none()) &&
            (!stbl.is_none()) &&
            stbl.contains_key("__has_traits") &&
            (bytes_find_byte(raw, 0, 47) < 0) &&
            (!(al_truthy(xar_mod_has_def_p(cm, string_downcase(raw), stbl)))) &&
            al_truthy({
                let (tl, mlow) = xar_method_trait_in(raw, env, stbl);
                if (!tl.is_none()) {
                    (if xar_key_mod(tl).is_none() { xar_trait_owns_method_p(tl, mlow, stbl) } else { None })
                } else {
                    None
                }
            })) {
            concat("crate::", id)
        } else {
            id
        }
    } else {
        xar_sanitize_ident(raw, lang, xar_env_kw(env))
    }
}

/// Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS) or
/// colliding TS namespace alias expansion, then base sanitization.
pub fn xar_env_lookup_in(raw: Val, env: Val, stbl: Val, lang: Val) -> Val {
    xar_env_lookup_in_opt(raw, env, stbl, lang, true)
}

/// Look up a symbol's rendered identifier in the current lexical environment without inline-module
/// resolution.
pub fn xar_env_lookup(sym_2: Val, env: Val, lang: Val) -> Val {
    xar_env_lookup_in(sym_2.to_string(), env, None, lang)
}

/// Look up a raw symbol string's rendered identifier in the current lexical environment.
pub fn xar_env_lookup_str(raw: Val, env: Val, lang: Val) -> Val {
    xar_env_lookup_in(raw, env, None, lang)
}

/// Exclude the reader's two distinguished constants from identifier mangling.
// local
fn xar_mangle_symbol_p(x: Val) -> bool {
    (symbolp(x) && ((!x.is_none()) && (!(al_eq(x, true)))))
}

/// Walk list spines directly, saving a continuation only for a compound child with remaining siblings.
// local
// !unique: seen: (!map any bool)
fn xar_collect_syms(x: Val, stk: Vec<Val>, seen: HashMap<Val, bool>, acc: XarStrList) -> XarStrList {
    if pairp(x) {
        let head_2 = head(x);
        let tail_2 = tail(x);
        if (pairp(head_2) || vecp(head_2)) {
            xar_collect_syms(head_2, (if tail_2.is_none() { stk } else { cons(tail_2, stk) }), seen, acc)
        } else if (al_truthy(xar_mangle_symbol_p(head_2)) && (!seen.contains_key(head_2))) {
            xar_collect_syms(tail_2, stk, map_put(seen, head_2, true), cons(head_2.to_string(), acc))
        } else {
            xar_collect_syms(tail_2, stk, seen, acc)
        }
    } else if vecp(x) {
        xar_collect_syms(xar_vec_to_list(x), stk, seen, acc)
    } else {
        let found = (if al_truthy(xar_mangle_symbol_p(x)) { (!seen.contains_key(x)) } else { None });
        if stk.is_none() {
            reverse((if al_truthy(found) { cons(x.to_string(), acc) } else { acc }))
        } else if al_truthy(found) {
            xar_collect_syms(head(stk), tail(stk), map_put(seen, x, true), cons(x.to_string(), acc))
        } else {
            xar_collect_syms(head(stk), tail(stk), seen, acc)
        }
    }
}

/// Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
/// form.
pub fn xar_mangle_fresh(base: String, k: i64, taken: HashMap<Val, Val>, bases: XarStrSet) -> String {
    let cand = concat(base, "_", k.to_string());
    if (taken.contains_key(cand) || bases.contains_key(cand)) {
        xar_mangle_fresh(base, al_wrap((k + 1)), taken, bases)
    } else {
        cand
    }
}

/// Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
/// emitted helpers.
pub fn xar_mangle_reserved(lang: String) -> HashMap<Val, Val> {
    xar_list_to_set(xar_helper_names())
}

/// Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
/// name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
/// the builtin that legitimately owns the name (not defined by the program) keeps it.
pub fn xar_internal_names() -> XarStrSet {
    xar_list_to_set(vec![
        "sym",
        "cons",
        "head",
        "tail",
        "concat",
        "apply",
        "isStruct",
        "raise_err",
        "catch_return",
        "return_val",
        "string_to_symbol",
        "map_put",
        "map_del",
        "force",
        "par_let",
        "parLet",
        "print",
        "str",
        "int",
        "list",
        "sum",
        "max",
        "min",
        "abs",
        "len",
        "isinstance",
        "float",
        "bool",
        "range",
        "dict",
        "set",
        "tuple",
        "String",
        "Number",
        "BigInt",
        "Math",
        "Array",
        "Map",
        "Error",
        "Object",
        "TextEncoder",
        "TextDecoder",
        "Float32Array",
        "Float64Array",
        "Int32Array",
        "Uint8Array",
        "Infinity",
        "NaN",
        "undefined",
        "vec",
        "Vec",
        "Some",
        "None",
        "Ok",
        "Err",
        "Box",
        "Val",
        "Option",
        "Result",
        "String",
        "f64",
        "i64"
    ])
}

/// Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
/// allocation avoids them.
pub fn xar_mangle_marks(ks: XarStrList, kw: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        kw
    } else {
        xar_mangle_marks(tail(ks), map_put(kw, concat("out: ", head(ks)), true))
    }
}

/// Names of top-level defs (raw), anywhere in the program including module bodies.
pub fn xar_user_defs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_user_defs_loop(rest, acc)
        } else if ((al_eq(head(f), sym("def")) ||
                al_eq(head(f), sym("defun")) ||
                al_eq(head(f), sym("def-")) ||
                al_eq(head(f), sym("defun-local"))) &&
            pairp(tail(f)) &&
            al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_user_defs_loop(rest, map_put(acc, fraw, true))
        } else if (al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f)))) {
            xar_user_defs_loop(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_user_defs_loop(rest, acc)
        }
    }
}

/// Declared module names and import aliases (lowercase), for the `p/m` qualification rule.
pub fn xar_qual_mods_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)) && pairp(tail(f)) && symbolp(head(tail(f))))) {
            xar_qual_mods_loop(rest, acc)
        } else if al_eq(head(f), sym("module")) {
            xar_qual_mods_loop(xar_append_fast(tail(tail(f)), rest), map_put(acc, concat("qm: ", string_downcase(head(tail(f)).to_string())), true))
        } else if al_eq(head(f), sym("import")) {
            let (has_al, alias, _ho, _on) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
            let a1 = map_put(acc, concat("qm: ", string_downcase(head(tail(f)).to_string())), true);
            xar_qual_mods_loop(rest, if (al_truthy(has_al) && symbolp(alias)) {
                map_put(a1, concat("qm: ", string_downcase(alias.to_string())), true)
            } else {
                a1
            })
        } else {
            xar_qual_mods_loop(rest, acc)
        }
    }
}

/// Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names).
pub fn xar_mangle_marks_pfx(ks: XarStrList, pfx: String, kw: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        kw
    } else {
        xar_mangle_marks_pfx(tail(ks), pfx, map_put(kw, concat(pfx, head(ks)), true))
    }
}

/// Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance.
pub fn xar_mangle_bases_and_map(names: XarStrList, lang: String, kw: HashMap<Val, Val>, bases: XarStrSet, bmap: XarStrMap) -> Val {
    if names.is_none() {
        (bases, bmap)
    } else {
        let raw = head(names);
        let b = xar_sanitize_ident_base(raw, lang, kw);
        xar_mangle_bases_and_map(tail(names), lang, kw, map_put(bases, b, true), map_put(bmap, raw, b))
    }
}

/// Assign injective `mg:` renames across all program symbols while allowing non-redefined builtins to
/// keep internal host names.
pub fn xar_mangle_assign2(names: XarStrList, lang: String, kw: HashMap<Val, Val>, bases: XarStrSet, bmap: XarStrMap, taken: HashMap<Val, Val>, ov: XarStrMap, scache: XarStrMap, udefs: XarStrSet, inames: XarStrSet) -> Val {
    if names.is_none() {
        (taken, ov, scache)
    } else {
        let raw = head(names);
        let b = bmap.get(raw);
        let owner_ok = ((taken.get(b) == sym("internal")) && udefs.get(raw).is_none());
        let cacheable = (bytes_find_byte(raw, 0, 47) < 0);
        if ((raw == "_") || (!taken.contains_key(b)) || al_truthy(owner_ok)) {
            xar_mangle_assign2(tail(names), lang, kw, bases, bmap, map_put(taken, b, raw), ov, (if al_truthy(cacheable) { map_put(scache, raw, b) } else { scache }), udefs, inames)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_mangle_assign2(tail(names), lang, kw, bases, bmap, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand), (if al_truthy(cacheable) { map_put(scache, raw, cand) } else { scache }), udefs, inames)
        }
    }
}

/// Tag renderer-internal and host-builtin names in the taken map so user defs colliding with them get
/// renamed.
pub fn xar_mark_internal(ks: XarStrList, taken: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        taken
    } else {
        xar_mark_internal(tail(ks), map_put(taken, head(ks), sym("internal")))
    }
}

/// Record one `tl:` mark for a slash-bearing top-level name, unless the module its prefix names
/// defines that exact member itself, so genuine `module/member` references keep splitting.
pub fn xar_top_slash_mark_one(nm: Val, stbl: Val, kw: Val) -> Val {
    let low = string_downcase(nm);
    let n = low.len();
    let sl = xar_last_slash_loop(low, 0, n, -1);
    if ((sl > 0) &&
        (al_wrap((sl + 1)) < n) &&
        (!(al_truthy(xar_mod_has_def_p((&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&low[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), stbl)))) &&
        (!(al_truthy(xar_mod_has_type_p((&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&low[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), stbl))))) {
        map_put(kw, concat("tl: ", low), true)
    } else {
        kw
    }
}

/// Mark a top-level struct's field accessors and updaters (`X-field`, `X-with-field`) so they stay
/// whole names when the struct's own name contains a slash.
pub fn xar_top_slash_field_marks(base: Val, fields: Val, stbl: Val, kw: Val) -> Val {
    if fields.is_none() {
        kw
    } else {
        let f = string_downcase(head(fields).to_string());
        xar_top_slash_field_marks(base, tail(fields), stbl, xar_top_slash_mark_one(concat(base, "-with-", f), stbl, xar_top_slash_mark_one(concat(base, "-", f), stbl, kw)))
    }
}

/// Walk the symbol table and mark every slash-bearing top-level declaration plus its derived
/// `make-`/`-p`/field helpers, so `|m/s-x|` reads as an accessor of top-level `|m/s|`, not module `m`.
pub fn xar_top_slash_marks_loop(ks: Val, stbl: Val, kw: Val) -> Val {
    if ks.is_none() {
        kw
    } else {
        let k = head(ks);
        if ((k.len() > 11) &&
            ((&k[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__top_type_") &&
            (xar_last_slash_loop(k, 11, k.len(), -1) > 0)) {
            let base = (&k[11..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let kw1 = xar_top_slash_mark_one(base, stbl, kw);
            let kw2 = xar_top_slash_mark_one(concat("make-", base), stbl, kw1);
            let kw3 = xar_top_slash_mark_one(concat(base, "-p"), stbl, kw2);
            xar_top_slash_marks_loop(tail(ks), stbl, xar_top_slash_field_marks(base, stbl.get(base), stbl, kw3))
        } else {
            xar_top_slash_marks_loop(tail(ks), stbl, kw)
        }
    }
}

/// Seed a keyword table with the program's top-level slash-name marks before any identifier is
/// sanitized, so mangling and rendering agree on which names are module-qualified.
pub fn xar_top_slash_marks(stbl: Val, kw: Val) -> Val {
    if stbl.is_none() {
        kw
    } else {
        xar_top_slash_marks_loop(map_keys(stbl), stbl, kw)
    }
}

/// Collect the raw `make-<struct>` constructor names the Rust backend synthesizes. They never appear as symbols in
/// the source, so without them the mangling table is not injective over the names actually emitted: `(struct a-b ...)`
/// beside `(struct a_b ...)`, or `(struct point ...)` beside a user `make_point` def, would collide on one `pub fn`.
pub fn xar_synth_ctor_names(stk: Val, seen: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_synth_ctor_names(rest, seen, acc)
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_synth_ctor_names(xar_append_fast(tail(tail(f)), rest), seen, acc)
        } else if ((al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) && pairp(tail(f))) {
            let (_ssym, sraw, _tps) = xar_split_type_hdr(head(tail(f)));
            let nm = concat("make-", sraw);
            if ((sraw.len() == 0) || seen.contains_key(nm)) {
                xar_synth_ctor_names(rest, seen, acc)
            } else {
                xar_synth_ctor_names(rest, map_put(seen, nm, true), cons(nm, acc))
            }
        } else {
            xar_synth_ctor_names(rest, seen, acc)
        }
    }
}

/// Build the seen-set of already-collected program symbols so a synthesized constructor name is never mangled twice.
pub fn xar_name_set(names: XarStrList, acc: XarStrSet) -> XarStrSet {
    if names.is_none() {
        acc
    } else {
        xar_name_set(tail(names), map_put(acc, head(names), true))
    }
}

/// Build the per-target keyword + injective-mangling table (`qm:`, `tl:`, `int:`, `mg:`, `out:`) for
/// an entire parsed program.
pub fn xar_build_mangle(forms: Val, lang: String, stbl: Val) -> HashMap<Val, Val> {
    let kw00 = map_put(xar_kw_map(lang), "qm-on", true);
    let kw0 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new())));
    let names0 = xar_collect_syms(forms, None, HashMap::new(), None);
    let names = if (lang == "rust") {
        xar_append_fast(names0, xar_synth_ctor_names(forms, xar_name_set(names0, HashMap::new()), None))
    } else {
        names0
    };
    let udefs = xar_user_defs_loop(forms, HashMap::new());
    let inames = xar_internal_names();
    let taken0 = xar_mark_internal(map_keys(inames), xar_mangle_reserved(lang));
    let kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0);
    let (bases, bmap) = xar_mangle_bases_and_map(names, lang, kw0, HashMap::new(), HashMap::new());
    let (taken, ov, scache) = xar_mangle_assign2(names, lang, kw0, bases, bmap, taken0, HashMap::new(), HashMap::new(), udefs, inames);
    map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov)), sym("scache"), scache)
}

/// Return a map containing all entries of the base map overlaid with entries from an extra map.
pub fn xar_merge_map<K, V>(m: HashMap<K, V>, extra: HashMap<K, V>) -> HashMap<K, V> {
    xar_merge_keys(m, extra, map_keys(extra))
}

/// Tail-recursively copy a key list from an overlay map into a target map.
pub fn xar_merge_keys<K, V>(m: HashMap<K, V>, extra: HashMap<K, V>, ks: Vec<K>) -> HashMap<K, V> {
    if ks.is_none() {
        m
    } else {
        xar_merge_keys(map_put(m, head(ks), extra.get(head(ks))), extra, tail(ks))
    }
}

/// Keyword map for LANG that carries the program's mangling table (falls back to plain).
pub fn xar_stbl_kw(stbl: Val, lang: String) -> HashMap<Val, Val> {
    let k = (if stbl.is_none() { None } else { stbl.get(concat("__kw_", lang)) });
    if k.is_none() {
        xar_kw_map(lang)
    } else {
        k
    }
}

/// Type / variant names go through PascalCase, which is not injective either
/// (`foo-bar` and `foo_bar` -> FooBar).  Disambiguate with a numeric suffix.
/// Check whether a symbol-table key is a recorded PascalCase type or variant entry (`__pascal_*`).
pub fn xar_pascal_key_p(k: String) -> bool {
    (
        (k.len() > 9) &&
        ((&k[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__pascal_")
    )
}

/// Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key,
/// preserving slashes inside top-level bare symbols while stripping inline module prefixes.
pub fn xar_pascal_ulow(k: String, stbl: HashMap<Val, Val>) -> String {
    let low = (&k[9..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    if stbl.contains_key(concat("__top_type_", low)) {
        low
    } else {
        let sl = bytes_find_byte(low, 0, 47);
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < low.len()) &&
            al_truthy(xar_inline_mod_p((&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), stbl))) {
            (&low[al_wrap((sl + 1))..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            low
        }
    }
}

/// Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
/// collisions.
pub fn xar_pascal_collect(ks: XarStrList, stbl: HashMap<Val, Val>, bases: HashMap<Val, Val>, order: XarStrList) -> Val {
    if ks.is_none() {
        (bases, reverse(order))
    } else {
        let k = head(ks);
        if (al_truthy(xar_pascal_key_p(k)) &&
            (!(bases.contains_key(concat("low: ", xar_pascal_ulow(k, stbl)))))) {
            let ul = xar_pascal_ulow(k, stbl);
            xar_pascal_collect(tail(ks), stbl, map_put(map_put(bases, concat("low: ", ul), stbl.get(k)), concat("all: ", stbl.get(k)), true), cons(ul, order))
        } else {
            xar_pascal_collect(tail(ks), stbl, bases, order)
        }
    }
}

/// Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
/// PascalCase names.
pub fn xar_pascal_fresh(b: String, k: i64, taken: XarStrSet, all: HashMap<Val, Val>) -> String {
    let cand = concat(b, k.to_string());
    if (taken.contains_key(cand) || all.contains_key(concat("all: ", cand))) {
        xar_pascal_fresh(b, al_wrap((k + 1)), taken, all)
    } else {
        cand
    }
}

/// Assign disambiguated PascalCase names for any distinct Alien types/variants that collapse to the
/// same PascalCase spelling.
pub fn xar_pascal_assign(lows: XarStrList, bases: HashMap<Val, Val>, taken: XarStrSet, final_: XarStrMap) -> XarStrMap {
    if lows.is_none() {
        final_
    } else {
        let low = head(lows);
        let b = bases.get(concat("low: ", low));
        if taken.contains_key(b) {
            let cand = xar_pascal_fresh(b, 2, taken, bases);
            xar_pascal_assign(tail(lows), bases, map_put(taken, cand, true), map_put(final_, low, cand))
        } else {
            xar_pascal_assign(tail(lows), bases, map_put(taken, b, true), final_)
        }
    }
}

/// Rewrite colliding `__pascal_*` entries in the symbol table with their disambiguated names.
pub fn xar_pascal_apply(ks: XarStrList, stbl: HashMap<Val, Val>, final_: XarStrMap) -> HashMap<Val, Val> {
    if ks.is_none() {
        stbl
    } else {
        let k = head(ks);
        let hit = (if al_truthy(xar_pascal_key_p(k)) { final_.get(xar_pascal_ulow(k, stbl)) } else { None });
        xar_pascal_apply(tail(ks), (if hit.is_none() { stbl } else { map_put(stbl, k, hit) }), final_)
    }
}

/// Make PascalCase type and variant rendering injective across the whole file so distinct types never
/// share a class/enum name.
pub fn xar_fix_pascal_collisions(stbl: Val) -> Val {
    let ks = map_keys(stbl);
    let (bases, lows) = xar_pascal_collect(ks, stbl, HashMap::new(), None);
    let final_ = xar_pascal_assign(lows, bases, HashMap::new(), HashMap::new());
    xar_pascal_apply(ks, stbl, final_)
}

/// Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
/// base-name)`.
pub fn xar_strip_bang(s: Val) -> Val {
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        (true, (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        (None, s)
    }
}

/// Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil.
pub fn xar_ty_is_unique_p(ty: Val) -> Val {
    if symbolp(ty) {
        let s = ty.to_string();
        ((s.len() > 1) && (al_at(s, 0) == 33))
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        (if al_truthy(isb) { xar_str_eq2(hn, "vec", "map") } else { None })
    } else {
        None
    }
}

/// Lowercased parameter name of one generic header element: a bare type parameter, or the head of a
/// Wave-T9C constrained group `(a Ord Show)`.
pub fn xar_tparam_elt_name(x: Val) -> String {
    if (pairp(x) && symbolp(head(x))) {
        string_downcase(head(x).to_string())
    } else {
        string_downcase(x.to_string())
    }
}

/// Collect the raw (case-preserving) names of a proper symbol list, used for Wave-T9C constraint
/// names so targets can render `A: Ord` with the declaration's own spelling.
pub fn xar_sym_raw_strs(xs: Val, acc: XarStrList) -> XarStrList {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_sym_raw_strs(tail(xs), cons(head(xs).to_string(), acc))
    } else {
        reverse(acc)
    }
}

/// Constraint names declared on one generic header element, in source order, empty for an
/// unconstrained parameter.
pub fn xar_tparam_elt_constraints(x: Val) -> XarStrList {
    if (pairp(x) && al_truthy(xar_proper_list_p(x)) && symbolp(head(x))) {
        xar_sym_raw_strs(tail(x), None)
    } else {
        None
    }
}

/// Extract lowercased generic type parameter names from a parameterized type header, accepting the
/// Wave-T9C constrained form `(a Ord)` beside a bare `a`.
pub fn xar_tparam_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_tparam_strs(tail(xs), cons(xar_tparam_elt_name(head(xs)), acc))
    } else {
        reverse(acc)
    }
}

/// Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
/// tparams)`.
pub fn xar_split_type_hdr(hdr: Val) -> Val {
    if (pairp(hdr) && symbolp(head(hdr))) {
        (head(hdr), head(hdr).to_string(), xar_tparam_strs(tail(hdr), None))
    } else {
        (hdr, (if symbolp(hdr) { hdr.to_string() } else { "" }), None)
    }
}

/// Return true when every element of a proper list is a symbol (validating generic type parameter lists).
pub fn xar_all_syms_p(xs: Val) -> bool {
    if al_truthy(xar_proper_list_p(xs)) {
        xar_all_p(xs, (|x| {
            symbolp(x)
        }))
    } else {
        None
    }
}

/// Recognize a Wave-T9C constrained generic header element `(a Ord Show)`: a type-parameter symbol
/// followed by at least one trait-constraint name.
pub fn xar_tparam_constrained_p(x: Val) -> bool {
    if pairp(x) {
        if al_truthy(xar_proper_list_p(x)) {
            if symbolp(head(x)) {
                if (!head(x).is_none()) {
                    if (!(al_eq(head(x), true))) {
                        (if pairp(tail(x)) { xar_all_syms_p(tail(x)) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)`
/// list whose parameters are bare symbols or Wave-T9C constrained groups.
pub fn xar_fn_hdr_p(hdr: Val) -> Val {
    if symbolp(hdr) {
        true
    } else {
        if pairp(hdr) {
            if al_truthy(xar_proper_list_p(hdr)) {
                if symbolp(head(hdr)) {
                    if (!head(hdr).is_none()) {
                        if (!(al_eq(head(hdr), true))) {
                            xar_all_p(tail(hdr), (|x| {
                                (if symbolp(x) { true } else { xar_tparam_constrained_p(x) })
                            }))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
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

/// Build the `lowercased parameter -> constraint names` map of a generic header tail, the single
/// source every target renderer reads Wave-T9C bounds from.
pub fn xar_hdr_constraints_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        let cs = xar_tparam_elt_constraints(head(xs));
        xar_hdr_constraints_loop(tail(xs), (if cs.is_none() { acc } else { map_put(acc, xar_tparam_elt_name(head(xs)), cs) }))
    } else {
        acc
    }
}

/// Constraint map of a `def` header (empty when the declaration constrains nothing).
pub fn xar_hdr_constraints(hdr: Val) -> Val {
    if (pairp(hdr) && symbolp(head(hdr))) {
        xar_hdr_constraints_loop(tail(hdr), HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Constraint-name lists aligned with a declaration's value type parameters, so bound rendering
/// walks parameters and bounds in lockstep.
pub fn xar_tparam_bounds(tps: Val, cmap: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        xar_tparam_bounds(tail(tps), cmap, cons(al_map_get_or(cmap, head(tps), None), acc))
    }
}

/// True when at least one of a declaration's type parameters carries a Wave-T9C constraint.
pub fn xar_any_bounds_p(bounds: Val) -> bool {
    if bounds.is_none() {
        None
    } else if (!head(bounds).is_none()) {
        true
    } else {
        xar_any_bounds_p(tail(bounds))
    }
}

/// Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`.
pub fn xar_split_fn_hdr(hdr: Val) -> Val {
    if (pairp(hdr) && symbolp(head(hdr))) {
        (head(hdr), head(hdr).to_string(), xar_tparam_strs(tail(hdr), None))
    } else {
        (hdr, (if symbolp(hdr) { hdr.to_string() } else { "" }), None)
    }
}

/// Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering.
pub fn xar_stbl_with_tpset(stbl: Val, tpset: Val) -> Val {
    if tpset.is_none() {
        stbl
    } else {
        map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cur_tpset", tpset)
    }
}

/// Check whether a string already appears in a string list.
pub fn xar_str_in_list_p(s: String, xs: XarStrList) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == s) {
        true
    } else {
        xar_str_in_list_p(s, tail(xs))
    }
}

/// Index one parameter's constraints by canonical trait key, preserving every parameter that carries
/// the same trait in declaration order so multi-parameter Rust call sites can pick the matching bound.
pub fn xar_bounds_add_traits(cs: Val, tvname: String, env: Val, stbl: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        xar_bounds_add_traits(tail(cs), tvname, env, stbl, {
            let k = xar_resolve_trait_key_env(head(cs), env, stbl);
            let prev = al_map_get_or(acc, k, None);
            if al_truthy(xar_str_in_list_p(tvname, prev)) {
                acc
            } else {
                map_put(acc, k, xar_append_fast(prev, vec![tvname]))
            }
        })
    }
}

/// Walk a declaration's parameters and constraint lists in lockstep, building `trait-key -> rendered
/// parameter list`.
pub fn xar_stbl_bounds_map(tps: Val, bounds: Val, tpset: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        let tv = al_map_get_or(tpset, head(tps), head(tps));
        let cs = (if bounds.is_none() { None } else { head(bounds) });
        xar_stbl_bounds_map(tail(tps), (if bounds.is_none() { None } else { tail(bounds) }), tpset, env, stbl, (if cs.is_none() { acc } else { xar_bounds_add_traits(cs, tv, env, stbl, acc) }))
    }
}

/// Attach the enclosing declaration's Wave-T9C bounds to a symbol-table copy, resolving each trait
/// name in `env` so Rust call sites qualify module-scoped trait methods as `A::m(..)` too.
pub fn xar_stbl_with_bounds_in(stbl: Val, env: Val, tps: Val, bounds: Val, tpset: Val) -> Val {
    let m = xar_stbl_bounds_map(tps, bounds, tpset, env, stbl, HashMap::new());
    if (map_keys(m).len() == 0) {
        stbl
    } else {
        map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cur_bounds", m)
    }
}

/// Attach top-level Wave-T9C bounds to a symbol-table copy when no module scope is active.
pub fn xar_stbl_with_bounds(stbl: Val, tps: Val, bounds: Val, tpset: Val) -> Val {
    xar_stbl_with_bounds_in(stbl, None, tps, bounds, tpset)
}

/// All rendered type parameters in scope whose bound declares a trait method resolved in `env`, in declaration order.
pub fn xar_cur_bound_tvs_in(raw: String, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let bm = stbl.get("__cur_bounds");
        if bm.is_none() {
            None
        } else {
            let (tl, _mlow) = xar_method_trait_in(raw, env, stbl);
            if tl.is_none() {
                None
            } else {
                bm.get(tl)
            }
        }
    }
}

/// All rendered type parameters in scope whose bound declares a bare trait method, in declaration order.
pub fn xar_cur_bound_tvs(mlow: String, stbl: Val) -> Val {
    xar_cur_bound_tvs_in(mlow, None, stbl)
}

/// Unambiguous rendered type parameter whose bound declares a trait method resolved in `env`, or `nil`.
pub fn xar_cur_bound_tv_in(raw: String, env: Val, stbl: Val) -> Val {
    let tvs = xar_cur_bound_tvs_in(raw, env, stbl);
    if (pairp(tvs) && tail(tvs).is_none()) {
        head(tvs)
    } else {
        None
    }
}

/// Unambiguous rendered type parameter whose bound declares a bare trait method, or `nil`.
pub fn xar_cur_bound_tv(mlow: String, stbl: Val) -> Val {
    xar_cur_bound_tv_in(mlow, None, stbl)
}

/// Record typed parameter raw type expressions into `acc`, clearing untyped names so shadowing stays
/// accurate when Rust resolves trait dispatch arguments.
pub fn xar_stbl_put_param_tys_loop(params: Val, acc: Val) -> Val {
    if (!pairp(params)) {
        acc
    } else if (symbolp(head(params)) && (string_downcase(head(params).to_string()) == "&rest")) {
        xar_stbl_put_param_tys_loop(tail(params), acc)
    } else {
        let (psym, has_ty, ty, _hp, _pr) = xar_split_typed_param(head(params));
        let k = string_downcase(psym.to_string());
        xar_stbl_put_param_tys_loop(tail(params), (if al_truthy(has_ty) { map_put(acc, k, ty) } else { map_put(acc, k, None) }))
    }
}

/// Attach the enclosing function's parameter type expressions to `stbl` for Rust trait-call dispatch
/// and non-Clone function-argument handling.
pub fn xar_stbl_with_param_tys(stbl: Val, params: Val) -> Val {
    let prev = if stbl.is_none() {
        HashMap::new()
    } else {
        al_map_get_or(stbl, "__cur_var_tys", HashMap::new())
    };
    map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cur_var_tys", xar_stbl_put_param_tys_loop(params, prev))
}

/// Check whether a raw Alien type expression is a `(fn ...)` / `(function ...)` type (ignoring `!`).
pub fn xar_ty_is_fn_p(ty: Val) -> bool {
    if pairp(ty) {
        if symbolp(head(ty)) {
            {
                let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
                xar_str_eq2(hn, "fn", "function")
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the compile-time length of a sized vector type (`(f64-vec N)`, `(vec T N)`, `(pvec T N)`),
/// or `-1` when the type is not length-indexed.
pub fn xar_ty_sized_len(ty: Val) -> i64 {
    if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        if al_truthy(xar_prim_vec_head_p(hn)) {
            xar_prim_vec_len(tail(ty))
        } else if ((hn == "vec") || (hn == "pvec")) {
            xar_vec_tail_len(tail(ty))
        } else {
            -1
        }
    } else {
        -1
    }
}

/// Last element of a non-empty proper list, used to inspect the tail value of a `progn` expression.
pub fn xar_list_last(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (!pairp(tail(xs))) {
        head(xs)
    } else {
        xar_list_last(tail(xs))
    }
}

/// Best-effort inference of a call argument's raw Alien type expression from literals, tracked
/// parameter/local types, container indexing, primitive ops, and simple conditionals.
pub fn xar_infer_arg_ty(arg: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else if f64p(arg) {
        sym("f64")
    } else if numberp(arg) {
        sym("i64")
    } else if stringp(arg) {
        sym("str")
    } else if al_eq(arg, true) {
        sym("bool")
    } else if (symbolp(arg) && (!arg.is_none())) {
        let vt = stbl.get("__cur_var_tys");
        if vt.is_none() {
            None
        } else {
            vt.get(string_downcase(arg.to_string()))
        }
    } else if (pairp(arg) && symbolp(head(arg))) {
        let hn = string_downcase(head(arg).to_string());
        let args = tail(arg);
        if (((hn == "at") ||
                (hn == "vec-ref") ||
                (hn == "pvec-ref") ||
                (hn == "vec-get-or") ||
                (hn == "pvec-get-or") ||
                (hn == "car") ||
                (hn == "list-head-or")) &&
            pairp(args)) {
            let cty = xar_infer_arg_ty(head(args), stbl);
            if (pairp(cty) && symbolp(head(cty)) && pairp(tail(cty))) {
                let (_isb, chn) = xar_strip_bang(string_downcase(head(cty).to_string()));
                if ((chn == "vec") || (chn == "pvec") || (chn == "list")) {
                    head(tail(cty))
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((hn == "if") && pairp(args) && pairp(tail(args))) {
            let t1 = xar_infer_arg_ty(head(tail(args)), stbl);
            if (!t1.is_none()) {
                t1
            } else if pairp(tail(tail(args))) {
                xar_infer_arg_ty(head(tail(tail(args))), stbl)
            } else {
                None
            }
        } else if ((hn == "progn") && pairp(args)) {
            xar_infer_arg_ty(xar_list_last(args), stbl)
        } else if ((hn == "fx+") ||
            (hn == "fx-") ||
            (hn == "fx*") ||
            (hn == "fx/") ||
            (hn == "fxmod") ||
            (hn == "fxand") ||
            (hn == "fxor") ||
            (hn == "fxxor") ||
            (hn == "fxshl") ||
            (hn == "fxshr") ||
            (hn == "+") ||
            (hn == "-") ||
            (hn == "*") ||
            (hn == "/") ||
            (hn == "mod") ||
            (hn == "len") ||
            (hn == "str-len") ||
            (hn == "vec-len") ||
            (hn == "pvec-len") ||
            (hn == "int")) {
            sym("i64")
        } else if ((hn == "f64+") ||
            (hn == "f64-") ||
            (hn == "f64*") ||
            (hn == "f64/") ||
            (hn == "f64-sqrt") ||
            (hn == "f64")) {
            sym("f64")
        } else if ((hn == "cat") ||
            (hn == "str") ||
            (hn == "sub") ||
            (hn == "string-append") ||
            (hn == "substring")) {
            sym("str")
        } else if ((hn == "not") ||
            (hn == "=") ||
            (hn == "<") ||
            (hn == ">") ||
            (hn == "<=") ||
            (hn == ">=") ||
            (hn == "fx=") ||
            (hn == "fx<") ||
            (hn == "fx>") ||
            (hn == "fx<=") ||
            (hn == "fx>=") ||
            (hn == "f64=") ||
            (hn == "f64<") ||
            (hn == "f64>") ||
            (hn == "equal") ||
            (hn == "eq") ||
            (hn == "null")) {
            sym("bool")
        } else {
            None
        }
    } else {
        None
    }
}

/// Update `__cur_var_tys` for parallel `let`/`par-let` bindings so local aliases propagate type
/// parameters and shadowed names never leak outer types.
pub fn xar_stbl_let_tys_loop(bnds: Val, outer_stbl: Val, acc: Val) -> Val {
    if (!pairp(bnds)) {
        acc
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ity = (if al_truthy(has_ty) { ty } else { xar_infer_arg_ty(rhs, outer_stbl) });
        xar_stbl_let_tys_loop(tail(bnds), outer_stbl, map_put(acc, string_downcase(sym_2.to_string()), ity))
    }
}

/// Update `__cur_var_tys` sequentially for `let*` bindings.
pub fn xar_stbl_letstar_tys_loop(bnds: Val, stbl: Val) -> Val {
    if (!pairp(bnds)) {
        stbl
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ity = (if al_truthy(has_ty) { ty } else { xar_infer_arg_ty(rhs, stbl) });
        let vt = al_map_get_or(stbl, "__cur_var_tys", HashMap::new());
        let st2 = map_put(stbl, "__cur_var_tys", map_put(vt, string_downcase(sym_2.to_string()), ity));
        xar_stbl_letstar_tys_loop(tail(bnds), st2)
    }
}

/// Return an updated `stbl` carrying `let`/`par-let`/`let*` binding types when Rust trait bounds or
/// trait declarations are active, leaving `stbl` untouched otherwise.
pub fn xar_stbl_let_tys(stbl: Val, bnds: Val, is_star: bool, lang: String) -> Val {
    if ((lang == "rust") &&
        (!stbl.is_none()) &&
        (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits"))) {
        if al_truthy(is_star) {
            xar_stbl_letstar_tys_loop(bnds, stbl)
        } else {
            let vt = al_map_get_or(stbl, "__cur_var_tys", HashMap::new());
            map_put(stbl, "__cur_var_tys", xar_stbl_let_tys_loop(bnds, stbl, vt))
        }
    } else {
        stbl
    }
}

/// Return an updated `stbl` recording lambda parameter types when Rust trait bounds or traits are active.
pub fn xar_stbl_lambda_tys(stbl: Val, params: Val, lang: String) -> Val {
    if ((lang == "rust") &&
        (!stbl.is_none()) &&
        (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits"))) {
        xar_stbl_with_param_tys(stbl, params)
    } else {
        stbl
    }
}

/// Update `__cur_var_tys` for `mv-let`/`bind` binders: declared binder types win, then element types
/// inferred from a direct `(values ...)` (or single-value) producer, else `nil` to clear shadowed outer types.
pub fn xar_stbl_mvlet_tys_loop(vars: Val, vals: Val, outer_stbl: Val, acc: Val) -> Val {
    if (!pairp(vars)) {
        acc
    } else {
        let (sym_2, has_ty, ty) = xar_split_let_lhs(head(vars));
        let has_v = pairp(vals);
        let ity = (if al_truthy(has_ty) { ty } else { (if al_truthy(has_v) { xar_infer_arg_ty(head(vals), outer_stbl) } else { None }) });
        let acc2 = if (symbolp(sym_2) && (!(sym_2.to_string() == "_"))) {
            map_put(acc, string_downcase(sym_2.to_string()), ity)
        } else {
            acc
        };
        xar_stbl_mvlet_tys_loop(tail(vars), (if al_truthy(has_v) { tail(vals) } else { None }), outer_stbl, acc2)
    }
}

/// Return an updated `stbl` recording `mv-let`/`bind` binder types when Rust trait bounds or traits are active.
pub fn xar_stbl_mvlet_tys(stbl: Val, vars: Val, prod: Val, lang: String) -> Val {
    if ((lang == "rust") &&
        (!stbl.is_none()) &&
        (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits")) &&
        al_truthy(xar_proper_list_p(vars))) {
        let vals = (if (pairp(prod) && symbolp(head(prod)) && (string_downcase(head(prod).to_string()) == "values")) { tail(prod) } else { (if (pairp(vars) && tail(vars).is_none()) { vec![prod] } else { None }) });
        let vt = al_map_get_or(stbl, "__cur_var_tys", HashMap::new());
        map_put(stbl, "__cur_var_tys", xar_stbl_mvlet_tys_loop(vars, vals, stbl, vt))
    } else {
        stbl
    }
}

/// Propagate struct/ADT field types into constructor sub-patterns and clear/retype shadowed match binders.
pub fn xar_stbl_pat_tys_fields(args: Val, ftys: Val, env: Val, stbl: Val, vt: Val) -> Val {
    if (!pairp(args)) {
        vt
    } else {
        let ft = (if pairp(ftys) { head(ftys) } else { None });
        let frem = (if pairp(ftys) { tail(ftys) } else { None });
        xar_stbl_pat_tys_fields(tail(args), frem, env, stbl, xar_stbl_pat_tys_loop(head(args), ft, env, stbl, vt))
    }
}

/// Apply `xar-stbl-pat-tys-loop` across every branch of an `(or ...)` pattern.
pub fn xar_stbl_pat_tys_or(alts: Val, hint: Val, env: Val, stbl: Val, vt: Val) -> Val {
    if (!pairp(alts)) {
        vt
    } else {
        xar_stbl_pat_tys_or(tail(alts), hint, env, stbl, xar_stbl_pat_tys_loop(head(alts), hint, env, stbl, vt))
    }
}

/// Record every symbol bound by `pat` in `vt`, using `hint` or resolved struct/ADT field types so shadowed
/// names never retain an outer type-parameter binding inside match guards or bodies.
pub fn xar_stbl_pat_tys_loop(pat: Val, hint: Val, env: Val, stbl: Val, vt: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        vt
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") ||
            (nm == "nil") ||
            (nm == "t") ||
            al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
            vt
        } else {
            map_put(vt, string_downcase(nm), hint)
        }
    } else if (!pairp(pat)) {
        vt
    } else if (symbolp(head(pat)) &&
        (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        vt
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_stbl_pat_tys_or(args, hint, env, stbl, vt)
        } else {
            let ftys = xar_stbl_get_field_tys_in(hn, env, stbl);
            xar_stbl_pat_tys_fields(args, ftys, env, stbl, vt)
        }
    } else {
        vt
    }
}

/// Clear the transient match-scrutinee type hint on `stbl` before descending into an inner arm or `recv-match`.
pub fn xar_stbl_clear_match_scrut(stbl: Val) -> Val {
    if ((!stbl.is_none()) && stbl.contains_key("__cur_match_scrut_ty")) {
        map_put(stbl, "__cur_match_scrut_ty", None)
    } else {
        stbl
    }
}

/// Return an updated `stbl` carrying pattern binder types for a `match`/`recv-match` arm when Rust trait
/// bounds or traits are active.
pub fn xar_stbl_pat_tys(stbl: Val, pat: Val, env: Val, lang: String) -> Val {
    if ((lang == "rust") &&
        (!stbl.is_none()) &&
        (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits"))) {
        let hint = stbl.get("__cur_match_scrut_ty");
        let vt = al_map_get_or(stbl, "__cur_var_tys", HashMap::new());
        let st2 = map_put(stbl, "__cur_var_tys", xar_stbl_pat_tys_loop(pat, hint, env, stbl, vt));
        xar_stbl_clear_match_scrut(st2)
    } else {
        stbl
    }
}

/// Collect all parameter indices of a trait method whose declared type is the trait's type variable.
pub fn xar_trait_dispatch_idxs_loop(params: Val, tyvar: String, i: i64, acc: Val) -> Val {
    if (!pairp(params)) {
        reverse(acc)
    } else {
        let (_ps, has_ty, ty) = xar_split_typed_item(head(params));
        xar_trait_dispatch_idxs_loop(tail(params), tyvar, al_wrap((i + 1)), if (al_truthy(has_ty) && symbolp(ty) && (string_downcase(ty.to_string()) == tyvar)) {
            cons(i, acc)
        } else {
            acc
        })
    }
}

/// All parameter indices of trait method `mlow` declared with the trait's implementing type variable.
pub fn xar_trait_dispatch_idxs(mlow: String, tf: Val) -> Val {
    if tf.is_none() {
        vec![0]
    } else {
        let (_tr, tyvar) = xar_trait_hdr(tf);
        let decls = xar_filter(xar_trait_methods(tf), (|d| {
            (string_downcase(head(d).to_string()) == mlow)
        }));
        if (decls.is_none() || (tyvar == "")) {
            None
        } else {
            xar_trait_dispatch_idxs_loop(head(tail(head(decls))), tyvar, 0, None)
        }
    }
}

/// Resolve an inferred raw type expression to a matching rendered type parameter in `tvs`, or `nil`.
pub fn xar_ty_match_bound_tv(aty: Val, tpset: Val, tvs: XarStrList) -> Val {
    if (symbolp(aty) && (!tpset.is_none())) {
        let (_isb, nm) = xar_strip_bang(string_downcase(aty.to_string()));
        let tv = tpset.get(nm);
        if (stringp(tv) && al_truthy(xar_str_in_list_p(tv, tvs))) {
            tv
        } else {
            None
        }
    } else {
        None
    }
}

/// Pick the qualifying Rust type parameter by checking the trait method's dispatch argument indices.
pub fn xar_rust_pick_tv_from_idxs(idxs: Val, args: Val, nargs: i64, tpset: Val, tvs: XarStrList, stbl: Val) -> Val {
    if idxs.is_none() {
        None
    } else {
        let idx = head(idxs);
        if ((idx >= 0) && (idx < nargs)) {
            let hit = xar_ty_match_bound_tv(xar_infer_arg_ty(nth(idx, args), stbl), tpset, tvs);
            if (!hit.is_none()) {
                hit
            } else {
                xar_rust_pick_tv_from_idxs(tail(idxs), args, nargs, tpset, tvs, stbl)
            }
        } else {
            xar_rust_pick_tv_from_idxs(tail(idxs), args, nargs, tpset, tvs, stbl)
        }
    }
}

/// Fallback scan across all call arguments when no trait dispatch index matched.
pub fn xar_rust_pick_tv_from_args(args: Val, tpset: Val, tvs: XarStrList, stbl: Val) -> Val {
    if (!pairp(args)) {
        None
    } else {
        let hit = xar_ty_match_bound_tv(xar_infer_arg_ty(head(args), stbl), tpset, tvs);
        if (!hit.is_none()) {
            hit
        } else {
            xar_rust_pick_tv_from_args(tail(args), tpset, tvs, stbl)
        }
    }
}

/// True when a call argument is a concrete literal or carries a known non-type-parameter type.
pub fn xar_rust_arg_is_concrete_p(arg: Val, tpset: Val, stbl: Val) -> bool {
    if (numberp(arg) || f64p(arg) || stringp(arg) || arg.is_none() || al_eq(arg, true)) {
        true
    } else {
        let aty = xar_infer_arg_ty(arg, stbl);
        if aty.is_none() {
            None
        } else if symbolp(aty) {
            let (_isb, nm) = xar_strip_bang(string_downcase(aty.to_string()));
            (tpset.is_none() || (!tpset.contains_key(nm)))
        } else {
            true
        }
    }
}

/// True when any trait-dispatch argument at indices `idxs` is concrete rather than a type parameter.
pub fn xar_rust_any_idx_concrete_p(idxs: Val, args: Val, nargs: i64, tpset: Val, stbl: Val) -> bool {
    if idxs.is_none() {
        None
    } else {
        let idx = head(idxs);
        if ((idx >= 0) &&
            (idx < nargs) &&
            al_truthy(xar_rust_arg_is_concrete_p(nth(idx, args), tpset, stbl))) {
            true
        } else {
            xar_rust_any_idx_concrete_p(tail(idxs), args, nargs, tpset, stbl)
        }
    }
}

/// Pick the Rust type parameter (`A`, `B`, ...) that qualifies a trait-method call site resolved in `env`
/// from its actual dispatch arguments, or `nil` when the call should stay unqualified.
pub fn xar_rust_call_bound_tv_in(raw: String, args: Val, env: Val, stbl: Val) -> Val {
    let tvs = xar_cur_bound_tvs_in(raw, env, stbl);
    if tvs.is_none() {
        None
    } else {
        let (tl, mlow) = xar_method_trait_in(raw, env, stbl);
        let tpset = xar_eff_tpset(None, stbl);
        let tf = (if tl.is_none() { None } else { xar_trait_form_of(tl, stbl) });
        let idxs = xar_trait_dispatch_idxs(mlow, tf);
        let nargs = xar_proper_list_len(args);
        let hit = xar_rust_pick_tv_from_idxs(idxs, args, nargs, tpset, tvs, stbl);
        if (!hit.is_none()) {
            hit
        } else if tail(tvs).is_none() {
            if al_truthy(xar_rust_any_idx_concrete_p(idxs, args, nargs, tpset, stbl)) {
                None
            } else {
                head(tvs)
            }
        } else {
            xar_rust_pick_tv_from_args(args, tpset, tvs, stbl)
        }
    }
}

/// Pick the Rust type parameter qualifying a bare trait-method call site without module context.
pub fn xar_rust_call_bound_tv(raw: String, args: Val, stbl: Val) -> Val {
    xar_rust_call_bound_tv_in(raw, args, None, stbl)
}

/// Prepare arguments for a Rust bound-qualified trait call: borrow `(fn ...)`-typed identifiers with
/// `&` (since `impl Fn` is not `Clone` and `&F` implements `Fn`), and `.clone()` other identifiers.
pub fn xar_rust_clone_bound_args_typed(raw_args: Val, vals: Val, stbl: Val, acc: XarStrList) -> XarStrList {
    if vals.is_none() {
        reverse(acc)
    } else {
        let v = head(vals);
        let has_raw = pairp(raw_args);
        let r = (if al_truthy(has_raw) { head(raw_args) } else { None });
        let rrem = (if al_truthy(has_raw) { tail(raw_args) } else { None });
        let out = if al_truthy(xar_ident_like_p(v)) {
            if (al_truthy(has_raw) && al_truthy(xar_ty_is_fn_p(xar_infer_arg_ty(r, stbl)))) {
                concat("&", v)
            } else {
                concat(v, ".clone()")
            }
        } else {
            v
        };
        xar_rust_clone_bound_args_typed(rrem, tail(vals), stbl, cons(out, acc))
    }
}

/// Convert concrete `str` arguments to owned `String` (`.to_string()`) on unqualified Rust trait-method
/// forwarder calls, matching `impl Trait for String` when Alien string literals or locals render as `&str`.
pub fn xar_rust_coerce_trait_str_args(raw_args: Val, vals: Val, stbl: Val, acc: XarStrList) -> XarStrList {
    if vals.is_none() {
        reverse(acc)
    } else {
        let v = head(vals);
        let has_raw = pairp(raw_args);
        let r = (if al_truthy(has_raw) { head(raw_args) } else { None });
        let rrem = (if al_truthy(has_raw) { tail(raw_args) } else { None });
        let out = if (al_truthy(has_raw) && al_eq(xar_infer_arg_ty(r, stbl), sym("str"))) {
            concat(xar_wrap_recv(v), ".to_string()")
        } else {
            v
        };
        xar_rust_coerce_trait_str_args(rrem, tail(vals), stbl, cons(out, acc))
    }
}

/// Attach the enclosing function's declared `!e` effect-variable set to an immutable symbol table copy, so a type
/// application on an imported or otherwise unresolved constructor (`(ExtRouter !e)`) still erases its effect
/// argument instead of leaking an undeclared target type parameter.
pub fn xar_stbl_with_evset(stbl: Val, evset: Val) -> Val {
    if evset.is_none() {
        stbl
    } else {
        map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cur_evset", evset)
    }
}

/// Attach the enclosing declaration's value type-parameter set and `!e` effect-variable set to `stbl`.
pub fn xar_stbl_with_hdr_params(stbl: Val, tpset: Val, tparams: Val) -> Val {
    let (_vtps, evars) = xar_partition_tparams(tparams);
    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
    xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset)
}

/// Resolve the enclosing function's effect-variable set from the symbol table's scoped slot.
pub fn xar_cur_evset(stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        stbl.get("__cur_evset")
    }
}

/// Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot.
pub fn xar_eff_tpset(tpset: Val, stbl: Val) -> Val {
    if (!tpset.is_none()) {
        tpset
    } else if stbl.is_none() {
        None
    } else {
        stbl.get("__cur_tpset")
    }
}

/// Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`.
pub fn xar_stbl_rust_dyn(stbl: Val, lang: Val) -> Val {
    if (lang == "rust") {
        map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__rust_dyn_fn", true)
    } else {
        stbl
    }
}

/// Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters.
pub fn xar_tparam_fresh(base: String, k: i64, taken: XarStrSet) -> String {
    let cand = concat(base, k.to_string());
    if taken.contains_key(cand) {
        xar_tparam_fresh(base, al_wrap((k + 1)), taken)
    } else {
        cand
    }
}

/// Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map.
pub fn xar_disambig_tparams_loop(tps: Val, kw: Val, is_go: Val, taken: Val, acc_vs: Val, tpmap: Val) -> Val {
    if tps.is_none() {
        (reverse(acc_vs), tpmap)
    } else {
        let tp = head(tps);
        let base = (if al_truthy(is_go) { xar_go_pascal_ident(tp, kw) } else { xar_pascal_ident(tp, kw) });
        let chosen = (if taken.contains_key(base) { xar_tparam_fresh(base, 2, taken) } else { base });
        let ntaken = map_put(taken, chosen, true);
        let ntpmap = (if tpmap.contains_key(tp) { tpmap } else { map_put(tpmap, tp, chosen) });
        xar_disambig_tparams_loop(tail(tps), kw, is_go, ntaken, cons(chosen, acc_vs), ntpmap)
    }
}

/// Return true if a lowercased generic header parameter is a `!`-prefixed effect variable (e.g. `!e`).
pub fn xar_eff_var_str_p(s: String) -> bool {
    ((s.len() > 1) && (al_at(s, 0) == 33))
}

/// Tail-recursively partition generic header parameters into value type parameters and `!`-prefixed effect variables.
pub fn xar_partition_tparams_loop(tps: Val, acc_t: Val, acc_e: Val) -> Val {
    if tps.is_none() {
        (reverse(acc_t), reverse(acc_e))
    } else {
        let tp = head(tps);
        if al_truthy(xar_eff_var_str_p(tp)) {
            xar_partition_tparams_loop(tail(tps), acc_t, cons(tp, acc_e))
        } else {
            xar_partition_tparams_loop(tail(tps), cons(tp, acc_t), acc_e)
        }
    }
}

/// Split a generic header parameter list into `(values value-tparams effect-vars)` preserving declaration order.
pub fn xar_partition_tparams(tps: Val) -> Val {
    xar_partition_tparams_loop(tps, None, None)
}

/// Value (non-effect) parameters of a declared type header, the arity a target type application carries.
pub fn xar_value_tparams(tps: Val) -> Val {
    let (vtps, _evs) = xar_partition_tparams(tps);
    vtps
}

/// Recognize a `(trait (Ord a) (m (params) -> R) ...)` declaration, the Wave-T9C trait form whose
/// header names the trait and its single implementing type variable.
pub fn xar_trait_form_p(f: Val) -> bool {
    if pairp(f) {
        if symbolp(head(f)) {
            if (head(f).to_string() == "trait") {
                if (xar_proper_list_len(f) >= 2) {
                    if symbolp(head(tail(f))) {
                        true
                    } else {
                        if pairp(head(tail(f))) {
                            (if al_truthy(xar_proper_list_p(head(tail(f)))) { symbolp(head(head(tail(f)))) } else { None })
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
}

/// Split a trait header into `(values raw-name tyvar-low)`, where the type variable is `""` for the
/// bare `(trait Name ...)` spelling.
pub fn xar_trait_hdr(f: Val) -> Val {
    let h = head(tail(f));
    if symbolp(h) {
        (h.to_string(), "")
    } else {
        (head(h).to_string(), (if pairp(tail(h)) { string_downcase(head(tail(h)).to_string()) } else { "" }))
    }
}

/// Method declaration headers of a trait, keeping only well-formed `(name (params) ...)` entries so a
/// malformed member can never derail a rendering.
pub fn xar_trait_methods(f: Val) -> Val {
    xar_filter(tail(tail(f)), (|d| {
        if pairp(d) {
            if symbolp(head(d)) {
                (if al_truthy(xar_proper_list_p(d)) { (xar_proper_list_len(d) >= 2) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }))
}

/// Drop the `&rest` marker from a parameter list, keeping the typed tail parameter itself, so trait
/// signatures and generated forwarders never declare a phantom parameter for the marker.
pub fn xar_strip_rest_marker(params: Val, acc: Val) -> Val {
    if (!pairp(params)) {
        reverse(acc)
    } else if (symbolp(head(params)) && (string_downcase(head(params).to_string()) == "&rest")) {
        xar_strip_rest_marker(tail(params), acc)
    } else {
        xar_strip_rest_marker(tail(params), cons(head(params), acc))
    }
}

/// Split a trait method header into `(values raw-name params has-ret ret-expr)`, reading the `-> R`
/// marker the declaration shares with `def`.
pub fn xar_trait_method_parts(d: Val) -> Val {
    let raw = head(d).to_string();
    let params = xar_strip_rest_marker(head(tail(d)), None);
    let rest = tail(tail(d));
    let has_ret = if pairp(rest) {
        if symbolp(head(rest)) {
            if al_truthy(xar_str_eq2(head(rest).to_string(), "->", "|->|")) {
                pairp(tail(rest))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    (raw, params, has_ret, (if al_truthy(has_ret) { head(tail(rest)) } else { None }))
}

/// Recognize an `(impl (Ord i64) (def m ...) ...)` declaration, the Wave-T9C form binding one trait
/// to one concrete type.
pub fn xar_impl_form_p(f: Val) -> bool {
    if pairp(f) {
        if symbolp(head(f)) {
            if (head(f).to_string() == "impl") {
                if (xar_proper_list_len(f) >= 2) {
                    if pairp(head(tail(f))) {
                        if al_truthy(xar_proper_list_p(head(tail(f)))) {
                            (symbolp(head(head(tail(f)))) && pairp(tail(head(tail(f)))))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Split an impl header into `(values trait-raw type-expr)`.
pub fn xar_impl_hdr(f: Val) -> Val {
    (head(head(tail(f))).to_string(), head(tail(head(tail(f)))))
}

/// Member `def` forms of an impl, ignoring anything that is not a well-formed definition.
pub fn xar_impl_members(f: Val) -> Val {
    xar_filter(tail(tail(f)), (|d| {
        if pairp(d) {
            if symbolp(head(d)) {
                if al_truthy(al_or(
                        xar_str_eq2(head(d).to_string(), "def", "def-"),
                        || xar_str_eq2(head(d).to_string(), "defun", "defun-local")
                    )) {
                    (if (xar_proper_list_len(d) >= 3) { xar_fn_hdr_p(head(tail(d))) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }))
}

/// Flatten a type expression into a lowercase dashed label resolved in `env`/`stbl`, qualifying
/// any inline-module type with its owning module (`Pt` inside `module m` -> `"m-pt"`, `geo/Color`
/// -> `"geo-color"`) so impl-record labels never collide across modules defining same-named types.
pub fn xar_ty_expr_label_in(ty: Val, env: Val, stbl: Val) -> String {
    if symbolp(ty) {
        let raw = ty.to_string();
        if (env.is_none() || stbl.is_none()) {
            string_downcase(raw)
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
            if tmod.is_none() {
                string_downcase(raw)
            } else {
                concat(xar_slash_to_dash(tmod), "-", string_downcase(mem))
            }
        }
    } else if ty.is_none() {
        "nil"
    } else if pairp(ty) {
        string_join(
            xar_map_list(ty, (|x| {
                xar_ty_expr_label_in(x, env, stbl)
            })),
            "-"
        )
    } else {
        string_downcase(ty.to_string())
    }
}

/// Flatten a type expression into a lowercase dashed label (`i64`, `point`, `list-i64`) used to build
/// per-impl function and type names that stay injective across impls of one trait.
pub fn xar_ty_expr_label(ty: Val) -> String {
    if symbolp(ty) {
        string_downcase(ty.to_string())
    } else if ty.is_none() {
        "nil"
    } else if pairp(ty) {
        string_join(
            xar_map_list(ty, (|x| {
                xar_ty_expr_label(x)
            })),
            "-"
        )
    } else {
        string_downcase(ty.to_string())
    }
}

/// Map a label's bytes to identifier-safe characters, turning separators into `_` so impl labels are
/// legal names in every target.
pub fn xar_label_ident_loop(s: String, i: i64, n: i64, acc: XarStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(s, i);
        xar_label_ident_loop(s, al_wrap((i + 1)), n, cons(
            if (((c >= 48) && (c <= 57)) || ((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122))) {
                (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                "_"
            },
            acc
        ))
    }
}

/// Identifier-safe spelling of a label built from a type expression.
pub fn xar_label_ident(s: String) -> String {
    xar_label_ident_loop(s, 0, s.len(), None)
}

/// Module prefix of a canonical slash-qualified key (`"m/ord"` -> `"m"`), or `nil` for a bare key.
pub fn xar_key_mod(k: String) -> Val {
    let n = k.len();
    let sl = xar_last_slash_loop(k, 0, n, -1);
    if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
        (&k[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        None
    }
}

/// Unqualified base segment of a canonical key (`"m/ord"` -> `"ord"`, `"ord"` -> `"ord"`).
pub fn xar_key_base(k: String) -> String {
    let n = k.len();
    let sl = xar_last_slash_loop(k, 0, n, -1);
    if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
        (&k[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        k
    }
}

/// Replace `/` bytes with `-` in a canonical trait key so cross-module impl helper names stay bare identifiers.
pub fn xar_slash_to_dash_loop(s: String, i: i64, n: i64, acc: XarStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        xar_slash_to_dash_loop(s, al_wrap((i + 1)), n, cons(
            if (al_at(s, i) == 47) {
                "-"
            } else {
                (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            },
            acc
        ))
    }
}

/// Dash-separated spelling of a canonical trait key (`"m/ord"` -> `"m-ord"`).
pub fn xar_slash_to_dash(s: String) -> String {
    xar_slash_to_dash_loop(s, 0, s.len(), None)
}

/// Dashed base name of one impl (`ord-i64` in its declaring module, `m-ord-box` for cross-module impls),
/// the stem every target derives its impl function names from.
pub fn xar_impl_base_raw_in(tkey: String, impl_mod: Val, ty: Val) -> String {
    let tmod = xar_key_mod(tkey);
    let tbase = xar_key_base(tkey);
    let tstem = (if (tmod.is_none() || (tmod == impl_mod)) { tbase } else { xar_slash_to_dash(tkey) });
    concat(tstem, "-", xar_ty_expr_label(ty))
}

/// Dashed base name of one impl without module context (`ord-i64`).
pub fn xar_impl_base_raw(trait_raw: Val, ty: Val) -> String {
    concat(string_downcase(trait_raw), "-", xar_ty_expr_label(ty))
}

/// Rewrite one impl member into a uniquely named top-level `def` (`cmp` -> `ord-i64-cmp`) so the
/// ordinary function renderers emit its body and targets without overloading keep distinct names.
pub fn xar_impl_member_rename(base: Val, d: Val) -> Val {
    let hdr = head(tail(d));
    let mraw = (if symbolp(hdr) { hdr.to_string() } else { head(hdr).to_string() });
    let nsym = string_to_symbol(concat(base, "-", string_downcase(mraw)));
    let nhdr = (if symbolp(hdr) { nsym } else { cons(nsym, tail(hdr)) });
    cons(head(d), cons(nhdr, tail(tail(d))))
}

/// Method name of an impl member as written in the source.
pub fn xar_impl_member_name(d: Val) -> String {
    let hdr = head(tail(d));
    if symbolp(hdr) {
        hdr.to_string()
    } else {
        head(hdr).to_string()
    }
}

/// All renamed member definitions of an impl using canonical trait key `tkey` and enclosing module `impl-mod`.
pub fn xar_impl_renamed_members_in(f: Val, tkey: String, impl_mod: Val) -> Val {
    let (_traw, ty) = xar_impl_hdr(f);
    let base = xar_impl_base_raw_in(tkey, impl_mod, ty);
    xar_map_list(xar_impl_members(f), (|d| {
        xar_impl_member_rename(base, d)
    }))
}

/// All renamed member definitions of an impl without module context.
pub fn xar_impl_renamed_members(f: Val) -> Val {
    let (traw, ty) = xar_impl_hdr(f);
    let base = xar_impl_base_raw(traw, ty);
    xar_map_list(xar_impl_members(f), (|d| {
        xar_impl_member_rename(base, d)
    }))
}

/// Parameter symbols of a definition's parameter list, the argument names a synthesized forwarder
/// passes straight through.
pub fn xar_param_syms(params: Val, acc: Val) -> Val {
    if (!pairp(params)) {
        reverse(acc)
    } else {
        let (psym, _ht, _ty) = xar_split_typed_item(head(params));
        xar_param_syms(tail(params), cons(psym, acc))
    }
}

/// Build the synthesized `(def cmp (params) -> R (ord-i64-cmp x y))` forwarder for one trait method
/// with a single impl record, qualifying the callee with the impl's module when it differs from the trait's module.
pub fn xar_make_forwarder_def_in(mlow: String, tkey: String, rec: Val) -> Val {
    let impl_ = xar_impl_rec_form(rec);
    let imod = xar_impl_rec_mod(rec);
    let tmod = xar_key_mod(tkey);
    let (_traw, ty) = xar_impl_hdr(impl_);
    let d = head(xar_filter(xar_impl_members(impl_), (|m| {
        (string_downcase(xar_impl_member_name(m)) == mlow)
    })));
    let fn_base = concat(xar_impl_base_raw_in(tkey, imod, ty), "-", mlow);
    let fn_ = string_to_symbol((if ((!imod.is_none()) && (!(imod == tmod))) { concat(imod, "/", fn_base) } else { fn_base }));
    let (params, has_ret, ret) = xar_def_sig_parts(d);
    let call = cons(fn_, xar_param_syms(params, None));
    if al_truthy(has_ret) {
        vec![sym("def"), string_to_symbol(mlow), params, string_to_symbol("->"), ret, call]
    } else {
        vec![sym("def"), string_to_symbol(mlow), params, call]
    }
}

/// Build a synthesized forwarder definition for a bare impl form without module context.
pub fn xar_make_forwarder_def(mlow: String, impl_: Val) -> Val {
    xar_make_forwarder_def_in(mlow, {
        let (traw, _ty) = xar_impl_hdr(impl_);
        string_downcase(traw)
    }, vec![impl_, None, HashMap::new(), HashMap::new()])
}

/// Collect one synthesized forwarder per trait method that exactly one impl provides and that the
/// trait owns in its module.
pub fn xar_trait_fwd_defs_loop(mlows: Val, tkey: Val, recs: Val, stbl: Val, acc: Val) -> Val {
    if mlows.is_none() {
        reverse(acc)
    } else {
        let mlow = head(mlows);
        let defs = xar_filter(recs, (|r| {
            xar_impl_has_member_p(xar_impl_rec_form(r), mlow)
        }));
        xar_trait_fwd_defs_loop(tail(mlows), tkey, recs, stbl, if (defs.is_none() ||
                (!tail(defs).is_none()) ||
                (!(al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))))) {
            acc
        } else {
            cons(xar_make_forwarder_def_in(mlow, tkey, head(defs)), acc)
        })
    }
}

/// Synthesized monomorphic forwarder definitions of a trait.
pub fn xar_trait_forwarder_defs(tkey: String, stbl: Val) -> Val {
    let tf = xar_trait_form_of(tkey, stbl);
    let recs = xar_trait_impl_recs(tkey, stbl);
    xar_trait_fwd_defs_loop(xar_trait_method_lows(tf, xar_trait_impls(tkey, stbl)), tkey, recs, stbl, None)
}

/// Collect one synthesized definition per trait method that several impls provide, so the name and
/// arity of a dispatching forwarder are registered even where its clauses are emitted by hand.
pub fn xar_trait_disp_defs_loop(mlows: Val, tkey: Val, recs: Val, stbl: Val, acc: Val) -> Val {
    if mlows.is_none() {
        reverse(acc)
    } else {
        let mlow = head(mlows);
        let defs = xar_filter(recs, (|r| {
            xar_impl_has_member_p(xar_impl_rec_form(r), mlow)
        }));
        xar_trait_disp_defs_loop(tail(mlows), tkey, recs, stbl, if (defs.is_none() ||
                tail(defs).is_none() ||
                (!(al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))))) {
            acc
        } else {
            cons(xar_make_forwarder_def_in(mlow, tkey, head(defs)), acc)
        })
    }
}

/// Synthesized definitions standing in for a trait's multi-impl dispatchers.
pub fn xar_trait_dispatch_defs(tkey: String, stbl: Val) -> Val {
    let tf = xar_trait_form_of(tkey, stbl);
    let recs = xar_trait_impl_recs(tkey, stbl);
    xar_trait_disp_defs_loop(xar_trait_method_lows(tf, xar_trait_impls(tkey, stbl)), tkey, recs, stbl, None)
}

/// Return `(values impl-member-defs forwarder-defs)` for an impl resolved under canonical trait key `tkey`
/// and enclosing module `impl-mod`, so callers register impl helpers in `impl-mod` and forwarders in `tmod`.
pub fn xar_impl_expansion_parts_in(f: Val, tkey: String, impl_mod: Val, stbl: Val) -> Val {
    let mems = xar_impl_renamed_members_in(f, tkey, impl_mod);
    let recs = xar_trait_impl_recs(tkey, stbl);
    let fwds = if al_truthy(xar_impl_is_last_rec_p(f, impl_mod, recs)) {
        xar_append_fast(xar_trait_forwarder_defs(tkey, stbl), xar_trait_dispatch_defs(tkey, stbl))
    } else {
        None
    };
    (mems, fwds)
}

/// Definitions one impl contributes to a target without module context.
pub fn xar_impl_expansion_defs(f: Val, stbl: Val) -> Val {
    let (traw, _ty) = xar_impl_hdr(f);
    let (mems, fwds) = xar_impl_expansion_parts_in(f, string_downcase(traw), None, stbl);
    xar_append_fast(mems, fwds)
}

/// Replace every `impl` block by its canonical per-impl member definitions in `mod-ctx`/`stbl`,
/// tracking `(import ...)` forms in source order so aliased or unqualified trait impls resolve cleanly.
pub fn xar_expand_impl_forms_ctx(forms: Val, mod_ctx: Val, stbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (head(f).to_string() == "import") && (!stbl.is_none())) {
            xar_expand_impl_forms_ctx(tail(forms), xar_mod_ctx_apply_import(mod_ctx, f, stbl), stbl, cons(f, acc))
        } else if al_truthy(xar_impl_form_p(f)) {
            let (traw, _ty) = xar_impl_hdr(f);
            let cm = (if mod_ctx.is_none() { None } else { mod_ctx.get("__curmod") });
            let tkey = if stbl.is_none() {
                string_downcase(traw)
            } else {
                xar_resolve_trait_key_ctx(traw, mod_ctx, stbl)
            };
            xar_expand_impl_forms_ctx(tail(forms), mod_ctx, stbl, xar_rev_append(xar_impl_renamed_members_in(f, tkey, cm), acc))
        } else {
            xar_expand_impl_forms_ctx(tail(forms), mod_ctx, stbl, cons(f, acc))
        }
    }
}

/// Replace every `impl` block by its canonical per-impl member definitions in scope `env`/`stbl` for name collection.
pub fn xar_expand_impl_forms_in(forms: Val, env: Val, stbl: Val, acc: Val) -> Val {
    let mctx = (if env.is_none() { xar_mod_ctx_empty(None) } else { xar_env_to_mod_ctx(env) });
    xar_expand_impl_forms_ctx(forms, mctx, stbl, acc)
}

/// Replace every `impl` block by the per-impl definitions it expands to without module context.
pub fn xar_expand_impl_forms(forms: Val, acc: Val) -> Val {
    xar_expand_impl_forms_in(forms, None, None, acc)
}

/// Parameter list, return marker and return type of a definition, the pieces a generated forwarder or
/// interface method reuses verbatim.
pub fn xar_def_sig_parts(d: Val) -> Val {
    let params = xar_strip_rest_marker(head(tail(tail(d))), None);
    let rest = tail(tail(tail(d)));
    let (has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, _body) = xar_split_defun_parts_ev(rest, None);
    (params, has_ret, raw_ret)
}

/// Recognize a `!`-prefixed symbol in a type-argument position (a static capability `!io`, a declared
/// `!e` effect variable, or a `!Type` uniqueness sigil), which is the only shape an effect argument takes.
pub fn xar_bang_sym_p(x: Val) -> bool {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 1) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Lowercased name of a `!`-prefixed symbol with the sigil removed (`!fs-ro` -> `fs-ro`).
pub fn xar_bang_sym_name(x: Val) -> String {
    let s = x.to_string();
    string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Recognize a static capability argument (`!io`, `!fs-ro`, ...) applied to an effect-parameterized type.
pub fn xar_cap_type_arg_p(x: Val) -> bool {
    (if al_truthy(xar_bang_sym_p(x)) { xar_cap_name_valid_p(xar_bang_sym_name(x)) } else { None })
}

/// Recognize an effect argument filling a slot the applied header does not resolve: when the type constructor is
/// imported or otherwise unknown, a `!`-symbol naming one of the enclosing function's declared effect variables is
/// an effect argument, never a value type (a `!Node` uniqueness sigil names no effect variable and stays a value).
pub fn xar_evset_eff_arg_p(a: Val, tp: Val, evset: Val) -> bool {
    if (tp == "") {
        if (!evset.is_none()) {
            if al_truthy(xar_bang_sym_p(a)) {
                evset.contains_key(string_downcase(a.to_string()))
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

/// Recognize built-in Alien type constructors whose arguments must never be stripped as user effect arguments.
pub fn xar_builtin_type_ctor_p(hn: String) -> bool {
    if (hn == "?") {
        true
    } else {
        if (hn == "or") {
            true
        } else {
            if (hn == "tuple") {
                true
            } else {
                if (hn == "values") {
                    true
                } else {
                    if (hn == "future") {
                        true
                    } else {
                        if (hn == "pid") {
                            true
                        } else {
                            if (hn == "list") {
                                true
                            } else {
                                if (hn == "vec") {
                                    true
                                } else {
                                    if (hn == "pvec") {
                                        true
                                    } else {
                                        if (hn == "map") {
                                            true
                                        } else {
                                            if (hn == "pair") {
                                                true
                                            } else {
                                                if (hn == "fn") {
                                                    true
                                                } else {
                                                    if (hn == "function") {
                                                        true
                                                    } else {
                                                        (if (hn == "struct") { true } else { xar_prim_vec_head_p(hn) })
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

/// Recognize one erased effect argument of a type application: a capability (`!io`), a capability set
/// (`(!io !fs)`), the pure spec `()` (on declared effect slots or unresolved constructors), any `!`-symbol
/// filling a declared `!e` slot of the applied header, or a declared effect variable applied to an unresolved constructor.
pub fn xar_eff_type_arg_p(a: Val, tp: Val, evset: Val) -> bool {
    let tp_eff = (if stringp(tp) { xar_eff_var_str_p(tp) } else { None });
    if al_truthy(xar_bang_sym_p(a)) {
        al_or(
            xar_cap_type_arg_p(a),
            || (if al_truthy(tp_eff) { tp_eff } else { xar_evset_eff_arg_p(a, tp, evset) })
        )
    } else if a.is_none() {
        (if al_truthy(tp_eff) { tp_eff } else { (tp == "") })
    } else if (pairp(a) && al_truthy(xar_proper_list_p(a)) && al_truthy(xar_all_p(a, xar_eff_sym_valid_p))) {
        true
    } else {
        None
    }
}

/// Walk a type application's arguments against the applied declaration's header parameters in
/// lockstep, dropping every argument that fills an `!e` effect slot (or names a capability directly).
pub fn xar_strip_eff_args_loop(args: Val, tps: Val, evset: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let tp = (if pairp(tps) { head(tps) } else { "" });
        let rem_tps = (if pairp(tps) { tail(tps) } else { None });
        if al_truthy(xar_eff_type_arg_p(a, tp, evset)) {
            xar_strip_eff_args_loop(tail(args), rem_tps, evset, acc)
        } else {
            xar_strip_eff_args_loop(tail(args), rem_tps, evset, cons(a, acc))
        }
    }
}

/// Cheap guard: could any argument be an effect spec at all (so the applied header is resolved only
/// for the rare effect-parameterized application)?
pub fn xar_any_eff_shaped_arg_p(args: Val) -> bool {
    if (!pairp(args)) {
        None
    } else if (head(args).is_none() ||
        al_truthy(xar_bang_sym_p(head(args))) ||
        (pairp(head(args)) &&
            al_truthy(xar_proper_list_p(head(args))) &&
            al_truthy(xar_all_p(head(args), xar_eff_sym_valid_p)))) {
        true
    } else {
        xar_any_eff_shaped_arg_p(tail(args))
    }
}

/// Erase effect arguments from `(Router !io)` / `(Route str i64 !io)` / `(Router ())` so every target's
/// type parameter list carries value types only; built-in constructors, uniqueness sigils (`!vec`, `!Node`),
/// and the `compact` view are untouched.
pub fn xar_strip_eff_type_args(args: Val, hn: Val, stbl: Val, mod_ctx: Val) -> Val {
    if (al_truthy(xar_builtin_type_ctor_p(hn)) || (!al_truthy(xar_any_eff_shaped_arg_p(args)))) {
        args
    } else {
        xar_strip_eff_args_loop(args, xar_resolve_type_tparams(hn, stbl, mod_ctx), xar_cur_evset(stbl), None)
    }
}

/// Literal natural-number length of a length-indexed vector annotation, or -1 when the argument is
/// missing, is not an integer literal, is negative, or exceeds i64 (`(vec T n)` with a symbolic `n`
/// stays unindexed).
pub fn xar_vec_len_lit(x: Val) -> i64 {
    if (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 9223372036854775807)) {
        x
    } else {
        -1
    }
}

/// Declared length of `(vec T N)` / `(pvec T N)`, or -1 for a plain one-argument vector annotation.
pub fn xar_vec_tail_len(args: Val) -> i64 {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        xar_vec_len_lit(head(tail(args)))
    } else {
        -1
    }
}

/// Declared length of a primitive `(f64-vec N)`-style annotation, or -1 when it carries no literal length.
pub fn xar_prim_vec_len(args: Val) -> i64 {
    if (pairp(args) && tail(args).is_none()) {
        xar_vec_len_lit(head(args))
    } else {
        -1
    }
}

/// Recognize the five length-indexable primitive vector heads (`f64-vec`, `i64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
pub fn xar_prim_vec_head_p(nm: String) -> bool {
    (
        (nm == "f64-vec") ||
        ((nm == "i64-vec") || ((nm == "f32-vec") || ((nm == "i32-vec") || (nm == "u8-vec"))))
    )
}

/// `/* len=N */` provenance comment appended to targets whose type system cannot carry the length itself.
pub fn xar_len_cmt(n: i64) -> String {
    concat(" /* len=", n.to_string(), " */")
}

/// Element type of a primitive length-indexed vector in Python, JS/TS, or Rust (Rust uses it to build `[T; N]`).
pub fn xar_prim_vec_elem(nm: String, lang: String) -> String {
    if (nm == "f64-vec") {
        xar_lang_case(lang, "float", "number", "f64")
    } else if (nm == "f32-vec") {
        xar_lang_case(lang, "float", "number", "f32")
    } else if (nm == "i64-vec") {
        xar_lang_case(lang, "int", "bigint", "i64")
    } else if (nm == "i32-vec") {
        xar_lang_case(lang, "int", "number", "i32")
    } else {
        xar_lang_case(lang, "int", "number", "u8")
    }
}

/// Go element type of a primitive length-indexed vector, used to build `[]T /* len=N */`.
pub fn xar_go_prim_vec_elem(nm: String) -> String {
    if (nm == "f64-vec") {
        "float64"
    } else if (nm == "f32-vec") {
        "float32"
    } else if (nm == "i64-vec") {
        "int64"
    } else if (nm == "i32-vec") {
        "int32"
    } else {
        "uint8"
    }
}

/// C++20 element type of a primitive length-indexed vector, used to build `std::vector<T> /* len=N */`.
pub fn xar_cpp_prim_vec_elem(nm: String) -> String {
    if (nm == "f64-vec") {
        "double"
    } else if (nm == "f32-vec") {
        "float"
    } else if (nm == "i64-vec") {
        "int64_t"
    } else if (nm == "i32-vec") {
        "int32_t"
    } else {
        "uint8_t"
    }
}

/// Erlang element type of a primitive length-indexed vector: Erlang lists carry no length, so
/// `(f64-vec N)` is the same `list(float())` its unindexed spelling renders as.
pub fn xar_erl_prim_vec_elem(nm: String) -> String {
    if ((nm == "f64-vec") || (nm == "f32-vec")) {
        "float()"
    } else {
        "integer()"
    }
}

/// Convert a declaration's generic type parameters (excluding `!`-prefixed effect variables) into collision-free target identifiers and a scoped lookup map.
pub fn xar_disambig_tparams(tps: Val, kw: Val, is_go: Val) -> Val {
    let (vtps, _evs) = xar_partition_tparams(tps);
    if vtps.is_none() {
        (None, None)
    } else {
        xar_disambig_tparams_loop(vtps, kw, is_go, HashMap::new(), None, HashMap::new())
    }
}

/// Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
/// sigil).
pub fn xar_known_prim_type_p(nm0: Val) -> Val {
    let (_ub, nm) = xar_strip_bang(nm0);
    (
        (nm == "i64") ||
        (
            (nm == "int") ||
            (
                (nm == "fixnum") ||
                (
                    (nm == "f64") ||
                    (
                        (nm == "float") ||
                        (
                            (nm == "bool") ||
                            (
                                (nm == "boolean") ||
                                (
                                    (nm == "str") ||
                                    (
                                        (nm == "string") ||
                                        (
                                            (nm == "sym") ||
                                            (
                                                (nm == "symbol") ||
                                                (
                                                    (nm == "slice") ||
                                                    (
                                                        (nm == "f64-vec") ||
                                                        (
                                                            (nm == "i64-vec") ||
                                                            (
                                                                (nm == "f32-vec") ||
                                                                (
                                                                    (nm == "i32-vec") ||
                                                                    (
                                                                        (nm == "u8-vec") ||
                                                                        (
                                                                            (nm == "vec") ||
                                                                            (
                                                                                (nm == "vector") ||
                                                                                (
                                                                                    (nm == "pvec") ||
                                                                                    (
                                                                                        (nm == "map") ||
                                                                                        (
                                                                                            (nm == "pid") ||
                                                                                            (
                                                                                                (nm == "any") ||
                                                                                                (
                                                                                                    (nm == "val") ||
                                                                                                    (
                                                                                                        (nm == "list") ||
                                                                                                        (
                                                                                                            (nm == "pair") ||
                                                                                                            (
                                                                                                                (nm == "tuple") ||
                                                                                                                (
                                                                                                                    (nm == "future") ||
                                                                                                                    ((nm == "fn") || ((nm == "function") || ((nm == "values") || (nm == "struct"))))
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
pub fn xar_all_tparams_has_p(nm: Val, stbl: Val) -> Val {
    if (!stbl.is_none()) {
        {
            let atp = stbl.get("__all_tparams");
            ((!atp.is_none()) && atp.contains_key(nm))
        }
    } else {
        None
    }
}

/// Look up the declared type-parameter list for a generic type across qualified, module-local,
/// imported, and top-level scopes.
pub fn xar_resolve_type_tparams(hn: Val, stbl: Val, mod_ctx: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let sl = xar_last_slash_loop(hn, 0, hn.len(), -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < hn.len())) {
            let pfx = (&hn[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&hn[al_wrap((sl + 1))..hn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = (if mod_ctx.is_none() { None } else { mod_ctx.get(concat("__al_", pfx)) });
            let tm = (if al.is_none() { pfx } else { al });
            stbl.get(concat("__type_tparams_", tm, "/", mem))
        } else {
            let hit_cm = if mod_ctx.is_none() {
                None
            } else {
                {
                    let cm = mod_ctx.get("__curmod");
                    if cm.is_none() {
                        None
                    } else {
                        stbl.get(concat("__type_tparams_", cm, "/", hn))
                    }
                }
            };
            if (!hit_cm.is_none()) {
                hit_cm
            } else {
                let uq = (if mod_ctx.is_none() { None } else { mod_ctx.get(concat("__uq_", hn)) });
                let hit_uq = (if uq.is_none() { None } else { stbl.get(concat("__type_tparams_", uq, "/", hn)) });
                if (!hit_uq.is_none()) {
                    hit_uq
                } else {
                    stbl.get(concat("__type_tparams_", hn))
                }
            }
        }
    }
}

/// Check whether a type name resolves to a known non-generic (0-arity) struct or ADT in the current
/// module context.
pub fn xar_has_zero_type_in_ctx_p(nm: Val, stbl: Val, mod_ctx: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let sl = xar_last_slash_loop(nm, 0, nm.len(), -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < nm.len())) {
            let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&nm[al_wrap((sl + 1))..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = (if mod_ctx.is_none() { None } else { mod_ctx.get(concat("__al_", pfx)) });
            let tm = (if al.is_none() { pfx } else { al });
            (
                stbl.contains_key(concat("__type_", tm, "/", mem)) &&
                (stbl.get(concat("__type_tparams_", tm, "/", mem))).is_none()
            )
        } else {
            let hit_cm = if mod_ctx.is_none() {
                None
            } else {
                {
                    let cm = mod_ctx.get("__curmod");
                    (
                        (!cm.is_none()) &&
                        (
                            stbl.contains_key(concat("__type_", cm, "/", nm)) &&
                            (stbl.get(concat("__type_tparams_", cm, "/", nm))).is_none()
                        )
                    )
                }
            };
            if al_truthy(hit_cm) {
                true
            } else {
                let uq = (if mod_ctx.is_none() { None } else { mod_ctx.get(concat("__uq_", nm)) });
                if ((!uq.is_none()) &&
                    stbl.contains_key(concat("__type_", uq, "/", nm)) &&
                    (stbl.get(concat("__type_tparams_", uq, "/", nm))).is_none()) {
                    true
                } else {
                    (
                        (stbl.contains_key(nm) || stbl.contains_key(concat("__type_", nm))) &&
                        (stbl.get(concat("__type_tparams_", nm))).is_none()
                    )
                }
            }
        }
    }
}

/// Return true when every element of a list is a valid Alien type expression in the current module
/// context.
pub fn xar_is_type_expr_list_ctx_p(xs: Val, stbl: Val, tpset: Val, mod_ctx: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xar_is_type_expr_ctx_p(head(xs), stbl, tpset, mod_ctx))) {
        xar_is_type_expr_list_ctx_p(tail(xs), stbl, tpset, mod_ctx)
    } else {
        None
    }
}

/// Validate whether an S-expression is a well-formed Alien type annotation (primitive, generic param,
/// compound, or user type).
pub fn xar_is_type_expr_ctx_p(ty: Val, stbl: Val, tpset: Val, mod_ctx: Val) -> Val {
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        if al_truthy(isb) {
            al_or(
                xar_known_prim_type_p(nm),
                || if ((!tpset.is_none()) && tpset.contains_key(nm)) {
                    true
                } else {
                    xar_all_tparams_has_p(nm, stbl)
                }
            )
        } else {
            al_or(
                xar_known_prim_type_p(nm),
                || if ((!tpset.is_none()) && tpset.contains_key(nm)) {
                    true
                } else {
                    al_or(xar_all_tparams_has_p(nm, stbl), || xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx))
                }
            )
        }
    } else if (pairp(ty) &&
        al_truthy(xar_proper_list_p(ty)) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        (!(al_eq(head(ty), true)))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let n = xar_proper_list_len(args);
        if (al_truthy(isb) && (hn == "vec")) {
            if ((n == 1) || ((n == 2) && (xar_vec_tail_len(args) >= 0))) {
                xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx)
            } else {
                None
            }
        } else if (al_truthy(isb) && (hn == "map")) {
            (if (n == 2) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_prim_vec_head_p(hn)) {
            ((n == 1) && (xar_prim_vec_len(args) >= 0))
        } else if al_truthy(isb) {
            None
        } else if ((hn == "vec") || (hn == "pvec")) {
            if ((n == 1) || ((n == 2) && (xar_vec_tail_len(args) >= 0))) {
                xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx)
            } else {
                None
            }
        } else if ((hn == "list") || (hn == "?") || (hn == "future")) {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "map", "pair")) {
            (if (n == 2) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "values", "tuple")) {
            xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx)
        } else if (hn == "struct") {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if (hn == "or") {
            (if (n >= 2) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None })
        } else if (hn == "pid") {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            if al_truthy(if (n == 2) {
                    true
                } else {
                    (if (n == 3) { xar_eff_spec_valid_p(head(tail(tail(args)))) } else { None })
                }) {
                if al_truthy(xar_proper_list_p(head(args))) {
                    if al_truthy(xar_is_type_expr_list_ctx_p(head(args), stbl, tpset, mod_ctx)) {
                        xar_is_type_expr_ctx_p(head(tail(args)), stbl, tpset, mod_ctx)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let lowhd = string_downcase(head(ty).to_string());
            let tps = xar_resolve_type_tparams(lowhd, stbl, mod_ctx);
            let vargs = xar_strip_eff_type_args(args, lowhd, stbl, mod_ctx);
            if (!tps.is_none()) {
                if (xar_proper_list_len(vargs) == xar_proper_list_len(xar_value_tparams(tps))) {
                    xar_is_type_expr_list_ctx_p(vargs, stbl, tpset, mod_ctx)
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

/// Convenience wrapper validating a type expression with local type parameters and no module context.
pub fn xar_is_type_expr_in_p(ty: Val, stbl: Val, tpset: Val) -> Val {
    xar_is_type_expr_ctx_p(ty, stbl, tpset, None)
}

/// Convenience wrapper validating a type expression against the top-level symbol table.
pub fn xar_is_type_expr_p(ty: Val, stbl: Val) -> Val {
    xar_is_type_expr_ctx_p(ty, stbl, None, None)
}

/// Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
/// T)` and `(x T pred)` refinements.
pub fn xar_split_typed_param(item: Val) -> Val {
    if (pairp(item) && symbolp(head(item)) && pairp(tail(item))) {
        if tail(tail(item)).is_none() {
            (head(item), true, head(tail(item)), None, None)
        } else if tail(tail(tail(item))).is_none() {
            (head(item), true, head(tail(item)), true, head(tail(tail(item))))
        } else {
            (sym("_"), None, None, None, None)
        }
    } else if symbolp(item) {
        (item, None, None, None, None)
    } else {
        (sym("_"), None, None, None, None)
    }
}

/// Destructure a possibly typed field/parameter `(name Type)` into `(values sym has-ty ty)`.
pub fn xar_split_typed_item(item: Val) -> Val {
    let (sym_2, has_ty, ty, _hp, _p) = xar_split_typed_param(item);
    (sym_2, has_ty, ty)
}

/// Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
/// Type)`.
pub fn xar_split_let_lhs(lhs: Val) -> Val {
    if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
        (head(lhs), true, head(tail(lhs)))
    } else {
        (lhs, None, None)
    }
}

/// Find the index closing the parenthesis opened at index 0, or -1 when it is never closed.
pub fn xar_paren_close_idx(s: Val, i: Val, n: Val, depth: Val) -> Val {
    if (i >= n) {
        -1
    } else if (al_at(s, i) == 40) {
        xar_paren_close_idx(s, al_wrap((i + 1)), n, al_wrap((depth + 1)))
    } else if (al_at(s, i) == 41) {
        if (depth <= 1) {
            i
        } else {
            xar_paren_close_idx(s, al_wrap((i + 1)), n, al_wrap((depth - 1)))
        }
    } else {
        xar_paren_close_idx(s, al_wrap((i + 1)), n, depth)
    }
}

/// True only when a rendered type string is wrapped in ONE outer parenthesis pair, so a union of two
/// parenthesized function types is still parenthesized before `[]` or `| null` is appended.
pub fn xar_paren_wrapped_p(s: Val) -> Val {
    let n = s.len();
    ((n >= 2) && ((al_at(s, 0) == 40) && (xar_paren_close_idx(s, 0, n, 0) == al_wrap((n - 1)))))
}

/// Splice a nested closed union's members into its parent so `(or i64 (or str bool))` renders as one
/// flat set of alternatives on every target (unions are associative, and Go block comments cannot
/// nest).
pub fn xar_flatten_or_args_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(head(xs)) &&
        symbolp(head(head(xs))) &&
        al_truthy(xar_proper_list_p(head(xs))) &&
        (string_downcase(head(head(xs)).to_string()) == "or")) {
        xar_flatten_or_args_loop(tail(xs), xar_rev_append(xar_flatten_or_args(tail(head(xs))), acc))
    } else {
        xar_flatten_or_args_loop(tail(xs), cons(head(xs), acc))
    }
}

/// Flatten the member list of a closed union, recursively splicing nested `(or ...)` members.
pub fn xar_flatten_or_args(xs: Val) -> Val {
    if al_truthy(xar_proper_list_p(xs)) {
        xar_flatten_or_args_loop(xs, None)
    } else {
        xs
    }
}

/// Recognize the `nil` member of a closed union, written either as the empty list or as the bare
/// symbol `nil`, so `(or T nil)` can be hoisted into the nullable wrapper every target spells itself.
pub fn xar_ty_nil_member_p(x: Val) -> Val {
    (x.is_none() || (symbolp(x) && (string_downcase(x.to_string()) == "nil")))
}

/// Partition a flattened union member list into "saw a nil member" plus the surviving members.
pub fn xar_or_split_nil_loop(xs: Val, has: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        (has, reverse(acc))
    } else if al_truthy(xar_ty_nil_member_p(head(xs))) {
        xar_or_split_nil_loop(tail(xs), true, acc)
    } else {
        xar_or_split_nil_loop(tail(xs), has, cons(head(xs), acc))
    }
}

/// Recognize the nullable wrapper `(? T)` so a canonicalized union never nests two of them.
pub fn xar_ty_opt_p(ty: Val) -> Val {
    (
        pairp(ty) &&
        (
            symbolp(head(ty)) &&
            ((!head(ty).is_none()) && ((head(ty).to_string() == "?") && pairp(tail(ty))))
        )
    )
}

/// Canonicalize a closed union that lists `nil` among its members into the nullable wrapper `(? T)`,
/// so every target emits its own idiomatic nullable spelling instead of falling back to the dynamic
/// `Any`/`unknown`/`AlienVal`/`any` type that a literal `nil` alternative would otherwise force.
pub fn xar_canon_or_nil_ty(ty: Val) -> Val {
    if (!(pairp(ty) && symbolp(head(ty)) && (!head(ty).is_none()) && al_truthy(xar_proper_list_p(ty)))) {
        ty
    } else {
        let hn = string_downcase(head(ty).to_string());
        if (hn == "or") {
            let (has_nil, mems) = xar_or_split_nil_loop(xar_flatten_or_args(tail(ty)), None, None);
            if (!al_truthy(has_nil)) {
                ty
            } else {
                let base = (if mems.is_none() { None } else { (if tail(mems).is_none() { head(mems) } else { cons(sym("or"), mems) }) });
                if base.is_none() {
                    None
                } else {
                    vec![sym("?"), xar_canon_or_nil_ty(base)]
                }
            }
        } else if ((hn == "?") && pairp(tail(ty))) {
            let inner = xar_canon_or_nil_ty(head(tail(ty)));
            if al_truthy(xar_ty_opt_p(inner)) {
                inner
            } else if al_eq(inner, head(tail(ty))) {
                ty
            } else {
                vec![sym("?"), inner]
            }
        } else {
            ty
        }
    }
}

/// Resolve a bare, non-generic type-alias name to the type expression it was declared with, honoring
/// module-qualified names, the enclosing module, and unqualified imports; nil when it names no alias.
pub fn xar_type_alias_target(ty: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || ty.is_none() || (!symbolp(ty))) {
        None
    } else {
        let raw = ty.to_string();
        let n = raw.len();
        let sl = xar_last_slash_loop(raw, 0, n, -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            stbl.get(concat("__type_target_", tm, "/", meml))
        } else {
            let low = string_downcase(raw);
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            let hit_cm = (if cm.is_none() { None } else { stbl.get(concat("__type_target_", cm, "/", low)) });
            if (!hit_cm.is_none()) {
                hit_cm
            } else {
                let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                let hit_uq = (if tm.is_none() { None } else { stbl.get(concat("__type_target_", tm, "/", low)) });
                if (!hit_uq.is_none()) {
                    hit_uq
                } else {
                    stbl.get(concat("__type_target_", low))
                }
            }
        }
    }
}

/// Follow a chain of bare type aliases to the underlying type expression, bounded so a cyclic
/// declaration can never spin, and returning the original expression when nothing resolves.
pub fn xar_expand_ty_alias(ty: Val, env: Val, stbl: Val, depth: Val) -> Val {
    if (depth <= 0) {
        ty
    } else {
        let tgt = xar_type_alias_target(ty, env, stbl);
        if tgt.is_none() {
            ty
        } else {
            xar_expand_ty_alias(tgt, env, stbl, al_wrap((depth - 1)))
        }
    }
}

/// Drop duplicate rendered union alternatives, preserving first-occurrence order, so targets that
/// collapse several Alien types onto one spelling (`sym` and `str` both become `str` in Python) do
/// not print that spelling twice.
pub fn xar_dedup_strs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if seen.contains_key(head(xs)) {
        xar_dedup_strs_loop(tail(xs), seen, acc)
    } else {
        xar_dedup_strs_loop(tail(xs), map_put(seen, head(xs), true), cons(head(xs), acc))
    }
}

/// Deduplicate a list of rendered type strings in declaration order.
pub fn xar_dedup_strs(xs: Val) -> Val {
    xar_dedup_strs_loop(xs, HashMap::new(), None)
}

/// Remove `/* ... */` spans from a rendered type string so a nested union comment never lands inside
/// an enclosing union comment (block comments nest in neither Go nor C++).
pub fn xar_strip_blk_cmts(s: Val) -> Val {
    let i = string_find(s, "/*", 0);
    if (i < 0) {
        s
    } else {
        let e = string_find(s, "*/", al_wrap((i + 2)));
        if (e < 0) {
            s
        } else {
            xar_strip_blk_cmts(concat(xar_trim((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), (&s[al_wrap((e + 2))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
        }
    }
}

/// Strip embedded block comments from every rendered union alternative in order.
pub fn xar_strip_blk_cmts_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_strip_blk_cmts_list(tail(xs), cons(xar_strip_blk_cmts(head(xs)), acc))
    }
}

/// Render a list of Alien type expressions into target-language type strings in order.
pub fn xar_render_type_list_in(tys: Val, lang: Val, kw: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_render_type_list_in(tail(tys), lang, kw, env, stbl, cons(xar_render_type_in(head(tys), lang, kw, env, stbl), acc))
    }
}

/// Render a list of Alien type expressions without a lexical/module scope environment.
pub fn xar_render_type_list(tys: Val, lang: Val, kw: Val, stbl: Val, acc: Val) -> Val {
    xar_render_type_list_in(tys, lang, kw, None, stbl, acc)
}

/// Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`).
pub fn xar_ts_fn_args_loop(tys: Val, idx: Val, acc: Val) -> Val {
    if tys.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_ts_fn_args_loop(tail(tys), al_wrap((idx + 1)), cons(concat("a", idx.to_string(), ": ", head(tys)), acc))
    }
}

/// Translate an Alien type expression (primitives, typed arrays, containers, closed unions, typed
/// actor handles, `values`, `fn`, user/generic types) into Python, TS, or Rust syntax.
pub fn xar_render_type_in(ty0: Val, lang: Val, kw: Val, env: Val, stbl: Val) -> Val {
    let ty = xar_canon_or_nil_ty(ty0);
    let is_js = xar_str_eq2(lang, "js", "ts");
    if symbolp(ty) {
        let (isb, nm0) = xar_strip_bang(string_downcase(ty.to_string()));
        let nm = nm0;
        let raw_sym = if al_truthy(isb) {
            (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ty.to_string()
        };
        let eff_tp = xar_eff_tpset(None, stbl);
        if ((!eff_tp.is_none()) && eff_tp.contains_key(nm)) {
            let hit = eff_tp.get(nm);
            if stringp(hit) {
                hit
            } else {
                xar_pascal_ident(nm, kw)
            }
        } else if ((nm == "i64") || (nm == "int") || (nm == "fixnum")) {
            xar_lang_case(lang, "int", "bigint", "i64")
        } else if al_truthy(xar_str_eq2(nm, "f64", "float")) {
            xar_lang_case(lang, "float", "number", "f64")
        } else if al_truthy(xar_str_eq2(nm, "bool", "boolean")) {
            if al_truthy(is_js) {
                "boolean"
            } else {
                "bool"
            }
        } else if al_truthy(xar_str_eq2(nm, "str", "string")) {
            xar_lang_case(lang, "str", "string", "String")
        } else if al_truthy(xar_str_eq2(nm, "sym", "symbol")) {
            xar_lang_case(lang, "str", "string", "Symbol")
        } else if (nm == "slice") {
            xar_lang_case(lang, "str", "string", "&str")
        } else if (nm == "f64-vec") {
            xar_lang_case(lang, "list[float]", "Float64Array", "Vec<f64>")
        } else if (nm == "i64-vec") {
            xar_lang_case(lang, "list[int]", "bigint[]", "Vec<i64>")
        } else if (nm == "f32-vec") {
            xar_lang_case(lang, "list[float]", "Float32Array", "Vec<f32>")
        } else if (nm == "i32-vec") {
            xar_lang_case(lang, "list[int]", "Int32Array", "Vec<i32>")
        } else if (nm == "u8-vec") {
            xar_lang_case(lang, "list[int]", "Uint8Array", "Vec<u8>")
        } else if (nm == "pid") {
            "Pid"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            xar_lang_case(lang, "Any", "unknown", "Val")
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            xar_lang_case(lang, "list[Any]", "readonly unknown[]", "Vec<Val>")
        } else if (nm == "map") {
            xar_lang_case(lang, "dict[Any, Any]", "ReadonlyMap<unknown, unknown>", "HashMap<Val, Val>")
        } else if (nm == "pair") {
            xar_lang_case(lang, "tuple[Any, Any]", "[unknown, unknown]", "(Val, Val)")
        } else if (nm == "future") {
            xar_lang_case(lang, "Future[Any]", "Promise<any>", "Future<Value>")
        } else if (nm == "tuple") {
            xar_lang_case(lang, "tuple[Any, ...]", "readonly unknown[]", "Vec<Val>")
        } else if env.is_none() {
            xar_lookup_pascal(raw_sym, stbl, kw)
        } else {
            xar_lookup_pascal_in(raw_sym, env, stbl, kw, lang)
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env));
        let stbl_sub = xar_stbl_rust_dyn(stbl, lang);
        if (hn == "?") {
            let inner = if pairp(args) {
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            if (lang == "py") {
                concat(inner, " | None")
            } else if (lang == "js") {
                concat("(", inner, " | null)")
            } else if (lang == "ts") {
                if (al_truthy(xar_str_contains_p(inner, "=>")) && (!al_truthy(xar_paren_wrapped_p(inner)))) {
                    concat("(", inner, ") | null")
                } else {
                    concat(inner, " | null")
                }
            } else {
                concat("Option<", inner, ">")
            }
        } else if (hn == "tuple") {
            let ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None);
            xar_lang_case(lang, (if ts.is_none() { "tuple[()]" } else { concat("tuple[", string_join(ts, ", "), "]") }), concat("[", string_join(ts, ", "), "]"), (if ts.is_none() { "()" } else { (if tail(ts).is_none() { concat("(", head(ts), ",)") } else { concat("(", string_join(ts, ", "), ")") }) }))
        } else if (hn == "future") {
            let elem = if pairp(args) {
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
            } else {
                xar_lang_case(lang, "Any", "any", "Value")
            };
            xar_lang_case(lang, concat("Future[", elem, "]"), concat("Promise<", elem, ">"), concat("Future<", elem, ">"))
        } else if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let elem = if pairp(args) {
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            let vlen = (if (hn == "list") { -1 } else { xar_vec_tail_len(args) });
            let ts_arr = if ((al_truthy(xar_str_contains_p(elem, "=>")) ||
                        al_truthy(xar_str_contains_p(elem, " | ")) ||
                        al_truthy(xar_str_contains_p(elem, "/*")) ||
                        ((elem.len() >= 9) &&
                            ((&elem[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "readonly "))) &&
                    (!al_truthy(xar_paren_wrapped_p(elem)))) {
                concat("readonly (", elem, ")[]")
            } else {
                concat("readonly ", elem, "[]")
            };
            if (vlen < 0) {
                xar_lang_case(lang, concat("list[", elem, "]"), ts_arr, concat("Vec<", elem, ">"))
            } else if (lang == "py") {
                concat("Annotated[list[", elem, "], ", vlen.to_string(), "]")
            } else if (lang == "js") {
                concat("Array<", elem, ">")
            } else if (lang == "ts") {
                concat(ts_arr, xar_len_cmt(vlen))
            } else {
                concat("[", elem, "; ", vlen.to_string(), "]")
            }
        } else if al_truthy(xar_prim_vec_head_p(hn)) {
            let vlen = xar_prim_vec_len(args);
            let base = xar_render_type_in(head(ty), lang, kw, env, stbl);
            if (vlen < 0) {
                base
            } else if (lang == "py") {
                concat("Annotated[", base, ", ", vlen.to_string(), "]")
            } else if (lang == "js") {
                base
            } else if (lang == "ts") {
                concat(base, xar_len_cmt(vlen))
            } else {
                concat("[", xar_prim_vec_elem(hn, lang), "; ", vlen.to_string(), "]")
            }
        } else if (hn == "map") {
            let kt = if pairp(args) {
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            let vt = if (pairp(args) && pairp(tail(args))) {
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            xar_lang_case(lang, concat("dict[", kt, ", ", vt, "]"), concat("ReadonlyMap<", kt, ", ", vt, ">"), concat("HashMap<", kt, ", ", vt, ">"))
        } else if (hn == "pair") {
            let at = if pairp(args) {
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            let bt = if (pairp(args) && pairp(tail(args))) {
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            xar_lang_case(lang, concat("tuple[", at, ", ", bt, "]"), concat("[", at, ", ", bt, "]"), concat("(", at, ", ", bt, ")"))
        } else if (hn == "values") {
            let ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None);
            xar_lang_case(lang, (if ts.is_none() { "tuple[()]" } else { (if tail(ts).is_none() { head(ts) } else { concat("tuple[", string_join(ts, ", "), "]") }) }), if (pairp(ts) && tail(ts).is_none()) {
                head(ts)
            } else {
                concat("[", string_join(ts, ", "), "]")
            }, (if ts.is_none() { "()" } else { (if tail(ts).is_none() { head(ts) } else { concat("(", string_join(ts, ", "), ")") }) }))
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let ps = if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) {
                xar_render_type_list_in(head(args), lang, kw, env, stbl_sub, None)
            } else {
                None
            };
            let rt = if (pairp(args) && pairp(tail(args))) {
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            };
            let rs_dyn = ((lang == "rust") && ((!stbl.is_none()) && stbl.contains_key("__rust_dyn_fn")));
            xar_lang_case(lang, concat("Callable[[", string_join(ps, ", "), "], ", rt, "]"), concat("((", xar_ts_fn_args_loop(ps, 0, None), ") => ", rt, ")"), if al_truthy(rs_dyn) {
                concat("Box<dyn Fn(", string_join(ps, ", "), ") -> ", rt, ">")
            } else {
                concat("impl Fn(", string_join(ps, ", "), ") -> ", rt)
            })
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_render_type_in(head(args), lang, kw, env, stbl)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl)
            }
        } else if (hn == "or") {
            let ts = xar_dedup_strs(xar_render_type_list_in(xar_flatten_or_args(args), lang, kw, env, stbl_sub, None));
            if ts.is_none() {
                xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            } else if tail(ts).is_none() {
                head(ts)
            } else if (lang == "py") {
                string_join(ts, " | ")
            } else if (lang == "js") {
                concat("(", string_join(ts, " | "), ")")
            } else if (lang == "ts") {
                string_join(ts, " | ")
            } else {
                concat("AlienVal<(", string_join(ts, ", "), ")>")
            }
        } else if (hn == "pid") {
            if pairp(args) {
                let m = xar_render_type_in(head(args), lang, kw, env, stbl_sub);
                if (lang == "py") {
                    concat("Pid[", m, "]")
                } else {
                    concat("Pid<", m, ">")
                }
            } else {
                "Pid"
            }
        } else {
            let cname = if env.is_none() {
                xar_lookup_pascal(head(ty).to_string(), stbl, kw)
            } else {
                xar_lookup_pascal_in(head(ty).to_string(), env, stbl, kw, lang)
            };
            let ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None);
            if ts.is_none() {
                cname
            } else if (lang == "py") {
                concat(cname, "[", string_join(ts, ", "), "]")
            } else {
                concat(cname, "<", string_join(ts, ", "), ">")
            }
        }
    } else {
        xar_render_type_in(sym("any"), lang, kw, env, stbl)
    }
}

/// Translate an Alien type expression into target syntax without an active module scope.
pub fn xar_render_type(ty: Val, lang: Val, kw: Val, stbl: Val) -> Val {
    xar_render_type_in(ty, lang, kw, None, stbl)
}

/// Insert a list of generic type-parameter names into a lookup set.
pub fn xar_tparam_strs_to_set(tps: XarStrList, m: XarStrSet) -> XarStrSet {
    if tps.is_none() {
        m
    } else {
        xar_tparam_strs_to_set(tail(tps), map_put(m, head(tps), true))
    }
}

/// Check whether a compound type application carries a module-qualified constructor or an effect-shaped argument
/// (e.g. `(ExtRouter !e)`, `(ExtRouter !io)`, `(ExtRouter ())`, `(m/ExtBox i64)`) so single-field structs using
/// imported/external parameterized types are never split into two untyped fields.
pub fn xar_ext_type_app_p(ty: Val, evset: Val) -> bool {
    if pairp(ty) {
        if symbolp(head(ty)) {
            if (!head(ty).is_none()) {
                if (!(al_eq(head(ty), true))) {
                    if al_truthy(xar_proper_list_p(ty)) {
                        if pairp(tail(ty)) {
                            {
                                let hs = head(ty).to_string();
                                if (string_find(hs, "/", 0) >= 0) {
                                    true
                                } else {
                                    xar_any_eff_arg_for_evset_p(tail(ty), evset)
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
    }
}

/// True when any argument of a type application is a concrete capability, `()`, capability list, or active `!e`.
pub fn xar_any_eff_arg_for_evset_p(args: Val, evset: Val) -> bool {
    if (!pairp(args)) {
        None
    } else if al_truthy({
        let a = head(args);
        if a.is_none() {
            true
        } else {
            al_or(
                xar_cap_type_arg_p(a),
                || al_or(
                    xar_evset_eff_arg_p(a, "", evset),
                    || if pairp(a) {
                        (if al_truthy(xar_proper_list_p(a)) { xar_all_p(a, xar_eff_sym_valid_p) } else { None })
                    } else {
                        None
                    }
                )
            )
        }
    }) {
        true
    } else {
        xar_any_eff_arg_for_evset_p(tail(args), evset)
    }
}

/// Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
/// Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
/// typed field `(x i64)` (including imported effect-parameterized types) from a field list.
pub fn xar_struct_fields_ctx(form: Val, stbl: Val, tpset: Val, mod_ctx: Val) -> Val {
    let r2 = tail(tail(form));
    if r2.is_none() {
        None
    } else if pairp(tail(r2)) {
        r2
    } else {
        let f0 = head(r2);
        if f0.is_none() {
            None
        } else if symbolp(f0) {
            r2
        } else if pairp(f0) {
            if (symbolp(head(f0)) &&
                pairp(tail(f0)) &&
                tail(tail(f0)).is_none() &&
                (al_truthy(xar_is_type_expr_ctx_p(head(tail(f0)), stbl, tpset, mod_ctx)) ||
                    al_truthy(xar_ext_type_app_p(head(tail(f0)), xar_cur_evset(stbl))))) {
                r2
            } else {
                f0
            }
        } else {
            r2
        }
    }
}

/// Extract normalized struct field specs using a local type-parameter set and no module context.
pub fn xar_struct_fields_with(form: Val, stbl: Val, tpset: Val) -> Val {
    xar_struct_fields_ctx(form, stbl, tpset, None)
}

/// Extract normalized struct field specs by deriving the type- and effect-parameter sets from the struct header.
pub fn xar_struct_fields(form: Val, stbl: Val) -> Val {
    let (_sym, _raw, tps) = xar_split_type_hdr(head(tail(form)));
    let tpset = xar_tparam_strs_to_set(xar_value_tparams(tps), HashMap::new());
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tps);
    xar_struct_fields_with(form, stbl_tp, tpset)
}

/// Strip optional type annotations from struct/variant field specs, returning bare field name symbols.
pub fn xar_field_names_loop(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (fnm, _has, _ty) = xar_split_typed_item(head(fields));
        xar_field_names_loop(tail(fields), cons(fnm, acc))
    }
}

/// Extract raw field type expressions (`nil` for untyped or type-parameterized fields) from struct/variant specs.
pub fn xar_field_tys_loop(fields: Val, tpset: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (_fnm, has_ty, ty) = xar_split_typed_item(head(fields));
        let keep = if al_truthy(has_ty) {
            if (!symbolp(ty)) {
                true
            } else {
                if tpset.is_none() {
                    true
                } else {
                    {
                        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
                        (!tpset.contains_key(nm))
                    }
                }
            }
        } else {
            None
        };
        xar_field_tys_loop(tail(fields), tpset, cons((if al_truthy(keep) { ty } else { None }), acc))
    }
}

/// Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
/// function body.
pub fn xar_split_contracts_loop(forms: Val, reqs_rev: Val, ens_rev: Val, decs_rev: Val) -> Val {
    if (pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hn = string_downcase(head(head(forms)).to_string());
        if (hn == "requires") {
            xar_split_contracts_loop(tail(forms), xar_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        } else if (hn == "ensures") {
            xar_split_contracts_loop(tail(forms), reqs_rev, xar_rev_append(tail(head(forms)), ens_rev), decs_rev)
        } else if (hn == "decreases") {
            xar_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xar_rev_append(tail(head(forms)), decs_rev))
        } else {
            (reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms)
        }
    } else {
        (reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), (if forms.is_none() { vec![None] } else { forms }))
    }
}

/// Recognize the twelve static capability/effect names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`,
/// `actors`, `jit`, `try`, `dyn`, `ffi`, `pure`).
pub fn xar_cap_name_valid_p(low: Val) -> Val {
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
                            (
                                (low == "actors") ||
                                ((low == "jit") || ((low == "try") || ((low == "dyn") || ((low == "ffi") || (low == "pure")))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Validate a single static `!cap` capability annotation symbol.
pub fn xar_cap_sym_valid_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            if (s.len() > 1) {
                if (al_at(s, 0) == 33) {
                    xar_cap_name_valid_p(string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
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

/// Validate a single `!`-prefixed capability or declared effect-variable symbol in a `def` header.
pub fn xar_cap_sym_valid_ev_p(x: Val, evset: Val) -> Val {
    al_or(
        xar_cap_sym_valid_p(x),
        || ((!evset.is_none()) && (symbolp(x) && evset.contains_key(string_downcase(x.to_string()))))
    )
}

/// Validate that every element of a capability list `(!io !fs ...)` is a valid static capability symbol.
pub fn xar_cap_list_valid_p(xs: Val) -> bool {
    (if al_truthy(xar_proper_list_p(xs)) { xar_all_p(xs, xar_cap_sym_valid_p) } else { None })
}

/// Validate that every element of a capability/effect list is a static capability or declared effect variable.
pub fn xar_cap_list_valid_ev_p(xs: Val, evset: Val) -> bool {
    if al_truthy(xar_proper_list_p(xs)) {
        xar_all_p(xs, (|x| {
            xar_cap_sym_valid_ev_p(x, evset)
        }))
    } else {
        None
    }
}

/// Check whether a form is a valid static capability spec (`!cap` or non-empty proper list `(!cap ...)`).
pub fn xar_cap_spec_valid_p(c0: Val) -> Val {
    al_or(
        xar_cap_sym_valid_p(c0),
        || if pairp(c0) {
            (if al_truthy(xar_proper_list_p(c0)) { xar_cap_list_valid_p(c0) } else { None })
        } else {
            None
        }
    )
}

/// Check whether a form is a valid `def` capability/effect spec under the function's declared effect-variable set.
pub fn xar_cap_spec_valid_ev_p(c0: Val, evset: Val) -> Val {
    al_or(
        xar_cap_sym_valid_ev_p(c0, evset),
        || if pairp(c0) {
            (if al_truthy(xar_proper_list_p(c0)) { xar_cap_list_valid_ev_p(c0, evset) } else { None })
        } else {
            None
        }
    )
}

/// Validate a single `!`-prefixed effect/capability symbol in `(fn (A ...) R eff)` type position.
pub fn xar_eff_sym_valid_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 1) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Check whether a form is a valid 3rd-argument `(fn ...)` effect spec (`()`, `!pure`, `!cap`, `!e`, or `(!cap !e ...)`).
pub fn xar_eff_spec_valid_p(c0: Val) -> Val {
    if c0.is_none() {
        true
    } else {
        al_or(
            xar_eff_sym_valid_p(c0),
            || if pairp(c0) {
                (if al_truthy(xar_proper_list_p(c0)) { xar_all_p(c0, xar_eff_sym_valid_p) } else { None })
            } else {
                None
            }
        )
    }
}

/// Return true if a capability spec denotes pure-only (`!pure` or `(!pure ...)`).
pub fn xar_cap_spec_pure_p(c0: Val) -> Val {
    if symbolp(c0) {
        (string_downcase(c0.to_string()) == "!pure")
    } else if (pairp(c0) && al_truthy(xar_proper_list_p(c0))) {
        xar_all_p(c0, (|x| {
            (symbolp(x) && (string_downcase(x.to_string()) == "!pure"))
        }))
    } else {
        None
    }
}

/// Peel an optional static capability or declared effect-variable spec from a function header when followed by a body.
pub fn xar_split_defun_cap_ev(rest: Val, evset: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let c0 = head(rest);
        if al_truthy(xar_cap_spec_valid_ev_p(c0, evset)) {
            (true, c0, tail(rest))
        } else {
            (None, None, rest)
        }
    } else {
        (None, None, rest)
    }
}

/// Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
/// followed by a body.
pub fn xar_split_defun_cap(rest: Val) -> Val {
    xar_split_defun_cap_ev(rest, None)
}

/// Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments.
pub fn xar_fmt_cap_spec_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat("(", string_join(reverse(acc), " "), ")")
    } else {
        xar_fmt_cap_spec_list(tail(xs), cons(head(xs).to_string(), acc))
    }
}

/// Render a single or list capability spec as readable Alien text for header comments.
pub fn xar_fmt_cap_spec(c0: Val) -> Val {
    if symbolp(c0) {
        c0.to_string()
    } else if pairp(c0) {
        xar_fmt_cap_spec_list(c0, None)
    } else {
        ""
    }
}

/// Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters.
pub fn xar_split_ret_refinement_tp(rawret: Val, stbl: Val, tpset: Val, mod_ctx: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(xar_proper_list_p(rawret)) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none()) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        if al_eq(p0, sym("result")) {
            (t0, true, p0)
        } else if ((!pairp(p0)) || al_truthy(xar_is_type_expr_ctx_p(rawret, stbl, tpset, mod_ctx))) {
            (rawret, None, None)
        } else {
            (t0, true, p0)
        }
    } else {
        (rawret, None, None)
    }
}

/// Split a refined return type `(T pred)` from a compound type expression (such as `(list i64)`) in
/// function signatures.
pub fn xar_split_ret_refinement_ctx(rawret: Val, stbl: Val, mod_ctx: Val) -> Val {
    xar_split_ret_refinement_tp(rawret, stbl, None, mod_ctx)
}

/// Top-level wrapper splitting a refined return type `(T pred)` without a module context.
pub fn xar_split_ret_refinement(rawret: Val, stbl: Val) -> Val {
    xar_split_ret_refinement_ctx(rawret, stbl, None)
}

/// Peel an optional `-> RetType` annotation off the start of a function's body forms.
pub fn xar_split_defun_body(rest: Val) -> Val {
    if (pairp(rest) &&
        symbolp(head(rest)) &&
        al_eq(head(rest), sym("->")) &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest)))) {
        (true, head(tail(rest)), tail(tail(rest)))
    } else {
        (None, None, (if rest.is_none() { vec![None] } else { rest }))
    }
}

/// Parse a function header's optional return type, capability/effect spec (honoring declared `evset`), contract clauses, and body.
pub fn xar_split_defun_parts_ev(rest: Val, evset: Val) -> Val {
    let (has_ret, ret_ty, after_ret) = xar_split_defun_body(rest);
    let (has_cap, cap_spec, rem) = xar_split_defun_cap_ev(after_ret, evset);
    let (reqs, ens, decs, body) = xar_split_contracts_loop(rem, None, None, None);
    (has_ret, ret_ty, has_cap, cap_spec, reqs, ens, decs, body)
}

/// Parse a function header's optional return type, static capability spec, contract clauses
/// (`requires`/`ensures`/`decreases`), and body.
pub fn xar_split_defun_parts_ex(rest: Val) -> Val {
    xar_split_defun_parts_ev(rest, None)
}

/// Parse a function's return type, contracts, and body while ignoring its capability annotation.
pub fn xar_split_defun_parts(rest: Val) -> Val {
    let (has_ret, ret_ty, _hc, _cs, reqs, ens, decs, body) = xar_split_defun_parts_ex(rest);
    (has_ret, ret_ty, reqs, ens, decs, body)
}

/// Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
/// tail-recursive traversal.
pub fn xar_push_list_rev(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xar_push_list_rev(tail(xs), cons(head(xs), stk))
    } else {
        cons(xs, stk)
    }
}

/// Test whether a callee name is an mmap, Unix-socket, or streaming subprocess pipe I/O primitive
/// counted in the render summary banner.
pub fn xar_is_io_builtin_p(hn: Val) -> Val {
    (
        (hn == "mmap-file") ||
        (
            (hn == "unix-listen") ||
            (
                (hn == "unix-accept") ||
                (
                    (hn == "unix-connect") ||
                    (
                        (hn == "unix-read-line") ||
                        (
                            (hn == "unix-write") ||
                            (
                                (hn == "unix-close") ||
                                (
                                    (hn == "proc-spawn") ||
                                    ((hn == "proc-write") || ((hn == "proc-read-line") || (hn == "proc-wait")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Tail-recursive AST walk counting effectful primitives (`sys-exec`, JIT, `spawn`, `pmap`,
/// mmap/socket I/O) outside quotes.
pub fn xar_prescan_expr_loop(stk: Val, sx: Val, jt: Val, sp: Val, pm: Val, io: Val) -> Val {
    if stk.is_none() {
        (sx, jt, sp, pm, io)
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!pairp(e)) {
            xar_prescan_expr_loop(rem, sx, jt, sp, pm, io)
        } else {
            let hd = head(e);
            if (!symbolp(hd)) {
                xar_prescan_expr_loop(xar_push_list_rev(e, rem), sx, jt, sp, pm, io)
            } else {
                let hn = hd.to_string();
                if al_truthy(xar_str_eq2(hn, "quote", "__xa_vec_lit")) {
                    xar_prescan_expr_loop(rem, sx, jt, sp, pm, io)
                } else {
                    let nsx = (if (hn == "sys-exec") { al_wrap((sx + 1)) } else { sx });
                    let njt = if ((hn == "xa-jit-call") ||
                            (hn == "xa-jit-sandbox") ||
                            (hn == "xa-jit-sandbox-stats") ||
                            (hn == "xa-jit-sandbox-isolated")) {
                        al_wrap((jt + 1))
                    } else {
                        jt
                    };
                    let nsp = (if (hn == "spawn") { al_wrap((sp + 1)) } else { sp });
                    let npm = (if (hn == "pmap") { al_wrap((pm + 1)) } else { pm });
                    let nio = (if al_truthy(xar_is_io_builtin_p(hn)) { al_wrap((io + 1)) } else { io });
                    xar_prescan_expr_loop(xar_push_list_rev(tail(e), rem), nsx, njt, nsp, npm, nio)
                }
            }
        }
    }
}

/// Check whether any field of a `data` variant sanitizes to a candidate JS/TS discriminant property
/// name.
pub fn xar_data_fields_have_name_p(fields: Val, target: Val, kw: Val) -> Val {
    if fields.is_none() {
        None
    } else {
        let (fsym, _has, _ty) = xar_split_typed_item(head(fields));
        let fnm = xar_sanitize_ident(fsym.to_string(), "js", kw);
        if (fnm == target) {
            true
        } else {
            xar_data_fields_have_name_p(tail(fields), target, kw)
        }
    }
}

/// Check whether any variant of an ADT already uses a candidate discriminant property name.
pub fn xar_data_variants_have_field_p(variants: Val, target: Val, kw: Val) -> Val {
    if variants.is_none() {
        None
    } else {
        let v = head(variants);
        if (pairp(v) && al_truthy(xar_data_fields_have_name_p(tail(v), target, kw))) {
            true
        } else {
            xar_data_variants_have_field_p(tail(variants), target, kw)
        }
    }
}

/// Prepend `_` to the JS/TS ADT discriminant tag (`tag`, `_tag`, ...) until it avoids every variant
/// field name.
pub fn xar_data_pick_dtag_loop(variants: Val, cand: Val, kw: Val) -> Val {
    if al_truthy(xar_data_variants_have_field_p(variants, cand, kw)) {
        xar_data_pick_dtag_loop(variants, concat("_", cand), kw)
    } else {
        cand
    }
}

/// Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT.
pub fn xar_data_pick_dtag(variants: Val) -> Val {
    xar_data_pick_dtag_loop(variants, "tag", xar_kw_js())
}

/// Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
/// `Box<T>`.
pub fn xar_data_self_flags(fields: Val, tlow: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (_fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let is_self = if al_truthy(has_ty) {
            (
                (symbolp(ty) && (string_downcase(ty.to_string()) == tlow)) ||
                (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == tlow)))
            )
        } else {
            None
        };
        xar_data_self_flags(tail(fields), tlow, cons(is_self, acc))
    }
}

/// Record the original spelling only for tokens that contribute to the casing map.
// local
fn xar_decl_case_put(src: String, start: i64, end: i64, cases: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let tok = (&src[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    map_put(cases, string_downcase(tok), tok)
}

/// Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
/// variant names before reader case-folding.
// local
fn xar_scan_decl_cases_loop(src: String, idx: i64, n: i64, depth: i64, kind: i64, inmod: bool, quoted: bool, cases: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let p = xar_skip_ws(src, idx, n);
    if (p >= n) {
        cases
    } else {
        let cc = al_at(src, p);
        let d_top = (if al_truthy(inmod) { 2 } else { 1 });
        let d_hdr = (if al_truthy(inmod) { 3 } else { 2 });
        if (cc == 39) {
            xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, depth, kind, inmod, (if (depth == 0) { true } else { quoted }), cases)
        } else if (cc == 34) {
            let end = xar_cs_skip_str(src, al_wrap((p + 1)), n);
            let nkind = (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { kind });
            xar_scan_decl_cases_loop(src, end, n, depth, nkind, inmod, None, cases)
        } else if ((cc == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            if (depth == 0) {
                xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 0, 0, None, None, cases)
            } else {
                let nkind = (if ((depth == d_top) && (kind == 4)) { 6 } else { (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { kind }) });
                xar_scan_decl_cases_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
            }
        } else if (cc == 40) {
            if ((depth == 0) && al_truthy(quoted)) {
                xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 0, 0, None, None, cases)
            } else {
                let nkind = (if (depth == 0) { 1 } else { (if ((depth == 1) && (kind == 11)) { 1 } else { (if ((depth == d_top) && (kind == 2)) { 7 } else { (if ((depth == d_top) && (kind == 3)) { 8 } else { (if ((depth == d_top) && (kind == 4)) { 5 } else { (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { (if ((depth == d_hdr) && (kind == 5)) { 6 } else { kind }) }) }) }) }) }) });
                xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
            }
        } else if (cc == 41) {
            if (depth <= 0) {
                xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, 0, 0, None, None, cases)
            } else {
                let nd = al_wrap((depth - 1));
                let ninmod = (if (nd == 0) { None } else { inmod });
                let nd_top = (if al_truthy(ninmod) { 2 } else { 1 });
                let nkind = (if (nd == 0) { 0 } else { (if (al_truthy(ninmod) && (nd == 1)) { 11 } else { (if ((nd == nd_top) && ((kind == 5) || (kind == 6) || (kind == 7) || (kind == 9))) { 4 } else { kind }) }) });
                xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, nd, nkind, ninmod, None, cases)
            }
        } else {
            let end0 = xar_atom_end(src, p, n, p);
            let end = (if (end0 <= p) { al_wrap((p + 1)) } else { end0 });
            if ((depth == d_top) && (kind == 1)) {
                let low = string_downcase((&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let nk = (if (low == "data") { 2 } else { (if ((low == "struct") || (low == "defstruct") || (low == "type") || (low == "trait")) { 3 } else { (if ((depth == 1) && (low == "module")) { 10 } else { 0 }) }) });
                if (nk == 0) {
                    xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, (if al_truthy(inmod) { 1 } else { 0 }), (if al_truthy(inmod) { 11 } else { 0 }), inmod, None, cases)
                } else {
                    xar_scan_decl_cases_loop(src, end, n, depth, nk, inmod, None, cases)
                }
            } else if ((depth == 1) && (kind == 10)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 11, true, None, cases)
            } else if ((depth == d_top) && (kind == 2)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, xar_decl_case_put(src, p, end, cases))
            } else if ((depth == d_top) && (kind == 3)) {
                xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, (if al_truthy(inmod) { 1 } else { 0 }), (if al_truthy(inmod) { 11 } else { 0 }), inmod, None, xar_decl_case_put(src, p, end, cases))
            } else if ((depth == d_hdr) && (kind == 7)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 9, inmod, None, xar_decl_case_put(src, p, end, cases))
            } else if ((depth == d_hdr) && (kind == 8)) {
                xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 2), n, (if al_truthy(inmod) { 1 } else { 0 }), (if al_truthy(inmod) { 11 } else { 0 }), inmod, None, xar_decl_case_put(src, p, end, cases))
            } else if ((depth == d_top) && (kind == 4)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, xar_decl_case_put(src, p, end, cases))
            } else if ((depth == d_hdr) && (kind == 5)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 6, inmod, None, xar_decl_case_put(src, p, end, cases))
            } else {
                xar_scan_decl_cases_loop(src, end, n, depth, kind, inmod, None, cases)
            }
        }
    }
}

/// Build a lowercased-to-original-case map for type and variant declarations from raw Alien source
/// text.
pub fn xar_scan_decl_cases(src: Val) -> Val {
    if (src.is_none() || (!stringp(src))) {
        HashMap::new()
    } else {
        let n = src.len();
        xar_scan_decl_cases_loop(src, xar_skip_shebang(src, n), n, 0, 0, None, None, HashMap::new())
    }
}

/// Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body.
pub fn xar_doc_strip_semi(s: Val, i: Val, end: Val) -> Val {
    if ((i < end) && (al_at(s, i) == 59)) {
        xar_doc_strip_semi(s, al_wrap((i + 1)), end)
    } else {
        i
    }
}

/// Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized.
pub fn xar_doc_strip_cr(s: Val, i: Val, end: Val) -> Val {
    if ((end > i) && (al_at(s, al_wrap((end - 1))) == 13)) {
        xar_doc_strip_cr(s, i, al_wrap((end - 1)))
    } else {
        end
    }
}

/// Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks.
pub fn xar_doc_divider_loop(s: Val, i: Val, n: Val, cnt: Val) -> Val {
    if (i >= n) {
        (cnt >= 3)
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 9)) {
            xar_doc_divider_loop(s, al_wrap((i + 1)), n, cnt)
        } else if ((c == 61) || (c == 45) || (c == 95) || (c == 42) || (c == 126) || (c == 35)) {
            xar_doc_divider_loop(s, al_wrap((i + 1)), n, al_wrap((cnt + 1)))
        } else {
            None
        }
    }
}

/// Strip comment delimiters and one optional space from a comment line, resetting pending lines on divider banners.
pub fn xar_doc_add_comment_line(src: Val, i: Val, end: Val, pending: Val) -> Val {
    let e = xar_doc_strip_cr(src, i, end);
    let s0 = xar_doc_strip_semi(src, i, e);
    let s1 = (if ((s0 < e) && (al_at(src, s0) == 32)) { al_wrap((s0 + 1)) } else { s0 });
    let line = (&src[s1..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    if al_truthy(xar_doc_divider_loop(line, 0, line.len(), 0)) {
        None
    } else {
        cons(line, pending)
    }
}

/// Tail-recursively check whether a slice contains only spaces, tabs, or CR bytes for docblock trimming.
pub fn xar_doc_blank_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 9) || (c == 13)) {
            xar_doc_blank_loop(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Check whether a scanned docblock line is whitespace-only so outer blank lines can be stripped.
pub fn xar_doc_blank_line_p(s: Val) -> Val {
    xar_doc_blank_loop(s, 0, s.len())
}

/// Drop leading blank lines from an accumulated docblock line list before finalizing it.
pub fn xar_doc_trim_head(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xar_doc_blank_line_p(head(xs))) {
        xar_doc_trim_head(tail(xs))
    } else {
        xs
    }
}

/// Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty.
pub fn xar_doc_finalize(pending: Val) -> Val {
    let t1 = xar_doc_trim_head(pending);
    if t1.is_none() {
        None
    } else {
        xar_doc_trim_head(reverse(t1))
    }
}

/// Finalize pending docblock lines and store them under a form's positional key when non-empty.
pub fn xar_doc_put(docmap: Val, key: Val, pending: Val) -> Val {
    let lines = xar_doc_finalize(pending);
    if lines.is_none() {
        docmap
    } else {
        map_put(docmap, key, lines)
    }
}

/// Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines.
pub fn xar_doc_skip_ws(src: Val, i: Val, n: Val, at_bol: Val, pending: Val) -> Val {
    if (i >= n) {
        (n, pending)
    } else {
        let cc = al_at(src, i);
        if ((cc == 32) || (cc == 9) || (cc == 13) || (cc == 11) || (cc == 12)) {
            xar_doc_skip_ws(src, al_wrap((i + 1)), n, at_bol, pending)
        } else if (cc == 10) {
            xar_doc_skip_ws(src, al_wrap((i + 1)), n, true, (if al_truthy(at_bol) { None } else { pending }))
        } else if (cc == 59) {
            let nl = bytes_find_byte(src, al_wrap((i + 1)), 10);
            let end = (if (nl < 0) { n } else { nl });
            let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
            let npend = (if al_truthy(at_bol) { xar_doc_add_comment_line(src, i, end, pending) } else { pending });
            xar_doc_skip_ws(src, nxt, n, true, npend)
        } else {
            (i, pending)
        }
    }
}

/// Walk raw Alien source tracking paren depth and top-level `(module ...)` state to index contiguous docblocks
/// under `t:<idx>` (top-level) and `m:<mod>:<subidx>` (module-level) positional keys.
pub fn xar_scan_docblocks_loop(src: Val, idx: Val, n: Val, depth: Val, mod_st: Val, top_idx: Val, sub_idx: Val, quoted: Val, at_bol: Val, pending: Val, docmap: Val) -> Val {
    let collect_p = ((!al_truthy(quoted)) && ((depth == 0) || ((depth == 1) && (mod_st == 3))));
    let (p, pend) = if al_truthy(collect_p) {
    xar_doc_skip_ws(src, idx, n, at_bol, pending)
} else {
    (xar_skip_ws(src, idx, n), None)
};
    if (p >= n) {
        docmap
    } else {
        let cc = al_at(src, p);
        if ((cc == 39) || (cc == 96) || (cc == 44)) {
            let step = if ((cc == 44) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) {
                2
            } else {
                1
            };
            let nmod = (if ((depth == 1) && ((mod_st == 1) || (mod_st == 2))) { 0 } else { mod_st });
            let nq = (if ((depth == 0) || ((depth == 1) && (mod_st == 3))) { true } else { quoted });
            xar_scan_docblocks_loop(src, al_wrap((p + step)), n, depth, nmod, top_idx, sub_idx, nq, None, None, docmap)
        } else if (cc == 34) {
            let nxt = xar_cs_skip_str(src, al_wrap((p + 1)), n);
            let nmod = (if ((depth == 1) && ((mod_st == 1) || (mod_st == 2))) { 0 } else { mod_st });
            let ntop = (if (depth == 0) { al_wrap((top_idx + 1)) } else { top_idx });
            let nsub = (if ((depth == 1) && (mod_st == 3)) { al_wrap((sub_idx + 1)) } else { sub_idx });
            xar_scan_docblocks_loop(src, nxt, n, depth, nmod, ntop, nsub, None, None, None, docmap)
        } else if ((cc == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            if (depth == 0) {
                xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            } else if ((depth == 1) && (mod_st == 3)) {
                xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            } else {
                let nmod = (if ((depth == 1) && ((mod_st == 1) || (mod_st == 2))) { 0 } else { mod_st });
                xar_scan_docblocks_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
            }
        } else if (cc == 40) {
            if (depth == 0) {
                if al_truthy(quoted) {
                    xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
                } else {
                    let dm2 = xar_doc_put(docmap, concat("t:", top_idx.to_string()), pend);
                    xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, 1, top_idx, 0, None, None, None, dm2)
                }
            } else if ((depth == 1) && (mod_st == 3)) {
                let dm2 = if al_truthy(quoted) {
                    docmap
                } else {
                    xar_doc_put(docmap, concat("m:", top_idx.to_string(), ":", sub_idx.to_string()), pend)
                };
                xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, dm2)
            } else {
                let nmod = (if ((depth == 1) && ((mod_st == 1) || (mod_st == 2))) { 0 } else { mod_st });
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
            }
        } else if (cc == 41) {
            if (depth <= 0) {
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 0, 0, top_idx, 0, None, None, None, docmap)
            } else if (depth == 1) {
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            } else if ((depth == 2) && (mod_st == 3)) {
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            } else {
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, al_wrap((depth - 1)), mod_st, top_idx, sub_idx, None, None, None, docmap)
            }
        } else {
            let end0 = xar_atom_end(src, p, n, p);
            let end = (if (end0 <= p) { al_wrap((p + 1)) } else { end0 });
            if (depth == 0) {
                xar_scan_docblocks_loop(src, end, n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            } else if ((depth == 1) && (mod_st == 1)) {
                let tok = (&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let low = string_downcase(tok);
                if ((low == "module") || (tok == "|module|")) {
                    xar_scan_docblocks_loop(src, end, n, 1, 2, top_idx, 0, None, None, None, docmap)
                } else {
                    xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
                }
            } else if ((depth == 1) && (mod_st == 2)) {
                xar_scan_docblocks_loop(src, end, n, 1, 3, top_idx, 0, None, None, None, docmap)
            } else if ((depth == 1) && (mod_st == 3)) {
                xar_scan_docblocks_loop(src, end, n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            } else {
                xar_scan_docblocks_loop(src, end, n, depth, mod_st, top_idx, sub_idx, None, None, None, docmap)
            }
        }
    }
}

/// Build a positional docblock map from raw Alien source text, returning an empty map for non-string or nil input.
pub fn xar_scan_docblocks(src: Val) -> Val {
    if (src.is_none() || (!stringp(src))) {
        HashMap::new()
    } else {
        let n = src.len();
        xar_scan_docblocks_loop(src, xar_skip_shebang(src, n), n, 0, 0, 0, 0, None, true, None, HashMap::new())
    }
}

/// Compute the base PascalCase identifier for a type or variant, honoring original source casing when
/// scanned.
pub fn xar_pascal_base_for(raw: Val, cases: Val) -> Val {
    let low = string_downcase(raw);
    let orig = {
        let c = (if cases.is_none() { None } else { cases.get(low) });
        if c.is_none() {
            raw
        } else {
            c
        }
    };
    xar_pascal_loop(orig, 0, orig.len(), true, None)
}

/// Record declared generic value type parameters (excluding `!e` effect vars) and their Python TypeVar names in the symbol table.
pub fn xar_add_tparams_map(tps: Val, stbl: Val) -> Val {
    let (vtps, _evs) = xar_partition_tparams(tps);
    if vtps.is_none() {
        stbl
    } else {
        let (tvars, _tpm) = xar_disambig_tparams(vtps, xar_kw_py(), None);
        let old = stbl.get("__all_tparams");
        let m0 = (if old.is_none() { HashMap::new() } else { old });
        let m1 = xar_tparam_strs_to_set(vtps, m0);
        let oldv = stbl.get("__all_tvar_names");
        let v0 = (if oldv.is_none() { HashMap::new() } else { oldv });
        let v1 = xar_tparam_strs_to_set(tvars, v0);
        map_put(map_put(map_put(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true)
    }
}

/// Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
/// module's definition set.
pub fn xar_mod_add_struct_def_names(mdefs: Val, slow: Val, fnames: Val) -> Val {
    if fnames.is_none() {
        mdefs
    } else {
        let fn_ = string_downcase(head(fnames).to_string());
        let d1 = map_put(map_put(mdefs, concat(slow, "-", fn_), true), concat(slow, "-with-", fn_), true);
        xar_mod_add_struct_def_names(d1, slow, tail(fnames))
    }
}

/// Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
/// module's definition set.
pub fn xar_mod_add_data_var_defs(mdefs: Val, variants: Val) -> Val {
    if variants.is_none() {
        mdefs
    } else {
        let v = head(variants);
        if symbolp(v) {
            let vlow = string_downcase(v.to_string());
            xar_mod_add_data_var_defs(map_put(map_put(mdefs, vlow, true), concat(vlow, "-p"), true), tail(variants))
        } else if (pairp(v) && symbolp(head(v))) {
            let vlow = string_downcase(head(v).to_string());
            let fnames = xar_field_names_loop(tail(v), None);
            let d0 = map_put(map_put(mdefs, vlow, true), concat(vlow, "-p"), true);
            let d1 = xar_mod_add_variant_field_defs(d0, vlow, fnames);
            xar_mod_add_data_var_defs(d1, tail(variants))
        } else {
            xar_mod_add_data_var_defs(mdefs, tail(variants))
        }
    }
}

/// Register `<variant>-<field>` accessor names for one ADT variant in an inline module's definition
/// set.
pub fn xar_mod_add_variant_field_defs(mdefs: Val, vlow: Val, fnames: Val) -> Val {
    if fnames.is_none() {
        mdefs
    } else {
        let fn_ = string_downcase(head(fnames).to_string());
        xar_mod_add_variant_field_defs(map_put(mdefs, concat(vlow, "-", fn_), true), vlow, tail(fnames))
    }
}

/// Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
/// table.
pub fn xar_prescan_mod_exps(args: Val, stbl: Val, mlow: Val) -> Val {
    if args.is_none() {
        stbl
    } else {
        let a = head(args);
        if symbolp(a) {
            let low = string_downcase(a.to_string());
            if al_truthy(xar_str_eq2(low, "*", ":all")) {
                xar_prescan_mod_exps(tail(args), map_put(stbl, concat("__mod_exp_all_", mlow), true), mlow)
            } else {
                let cur = stbl.get(concat("__mod_exps_", mlow));
                let m1 = map_put((if cur.is_none() { HashMap::new() } else { cur }), low, true);
                xar_prescan_mod_exps(tail(args), map_put(stbl, concat("__mod_exps_", mlow), m1), mlow)
            }
        } else {
            xar_prescan_mod_exps(tail(args), stbl, mlow)
        }
    }
}

/// Add a lowercased value/function name to an inline module's `__mod_defs_<mod>` registry when inside
/// a module.
pub fn xar_mod_put_def(stbl: Val, mod_pfx: Val, sym_low: Val) -> Val {
    if mod_pfx.is_none() {
        stbl
    } else {
        let cur = stbl.get(concat("__mod_defs_", mod_pfx));
        map_put(stbl, concat("__mod_defs_", mod_pfx), map_put((if cur.is_none() { HashMap::new() } else { cur }), sym_low, true))
    }
}

/// Collect raw variant names of a `(data ...)` declaration in source order so renderers can emit
/// tag/class runtime dispatch checks across multi-impl trait forwarders.
pub fn xar_data_var_raws(vs: Val, acc: Val) -> Val {
    if (!pairp(vs)) {
        reverse(acc)
    } else {
        let v = head(vs);
        xar_data_var_raws(tail(vs), (if symbolp(v) { cons(v.to_string(), acc) } else { (if (pairp(v) && symbolp(head(v))) { cons(head(v).to_string(), acc) } else { acc }) }))
    }
}

/// Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
/// flags, and PascalCase base.
pub fn xar_prescan_data_variants(tlow: Val, variants: Val, stbl: Val, cases: Val, mod_pfx: Val) -> Val {
    if variants.is_none() {
        stbl
    } else {
        let v = head(variants);
        if symbolp(v) {
            let vraw = v.to_string();
            let vlow = string_downcase(vraw);
            let pbase = xar_pascal_base_for(vraw, cases);
            let key = (if mod_pfx.is_none() { vlow } else { concat(mod_pfx, "/", vlow) });
            let st00 = map_put(map_put(map_put(map_put(stbl, key, None), concat("__adt_", key), tlow), concat("__adt_self_", key), None), concat("__pascal_", key), pbase);
            let st0 = map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true);
            xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        } else if (pairp(v) && symbolp(head(v))) {
            let vraw = head(v).to_string();
            let vlow = string_downcase(vraw);
            let pbase = xar_pascal_base_for(vraw, cases);
            let fnames = xar_field_names_loop(tail(v), None);
            let tkey = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
            let ttps = stbl.get(concat("__type_tparams_", tkey));
            let ttpset = (if ttps.is_none() { None } else { xar_tparam_strs_to_set(ttps, HashMap::new()) });
            let ftys = xar_field_tys_loop(tail(v), ttpset, None);
            let sflags = xar_data_self_flags(tail(v), tlow, None);
            let key = (if mod_pfx.is_none() { vlow } else { concat(mod_pfx, "/", vlow) });
            let st00 = map_put(map_put(map_put(map_put(map_put(stbl, key, fnames), concat("__ftys_", key), ftys), concat("__adt_", key), tlow), concat("__adt_self_", key), sflags), concat("__pascal_", key), pbase);
            let st0 = map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true);
            xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        } else {
            xar_prescan_data_variants(tlow, tail(variants), stbl, cases, mod_pfx)
        }
    }
}

/// Extract the `(impl ...)` form from a prescanned impl record vector `#(form impl-mod aliases unqual)`.
pub fn xar_impl_rec_form(r: Val) -> Val {
    if vecp(r) {
        al_at(r, 0)
    } else {
        r
    }
}

/// Extract the enclosing inline module name (or `nil`) from a prescanned impl record.
pub fn xar_impl_rec_mod(r: Val) -> Val {
    if vecp(r) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Extract the import-alias map from a prescanned impl record.
pub fn xar_impl_rec_al(r: Val) -> Val {
    if vecp(r) {
        al_at(r, 2)
    } else {
        HashMap::new()
    }
}

/// Extract the unqualified-import map from a prescanned impl record.
pub fn xar_impl_rec_uq(r: Val) -> Val {
    if vecp(r) {
        al_at(r, 3)
    } else {
        HashMap::new()
    }
}

/// Rebuild a scope env matching the module and import scope where impl record `r` was written.
pub fn xar_impl_rec_env(r: Val, env: Val) -> Val {
    vec![
        HashMap::new(),
        HashMap::new(),
        xar_env_kw(env),
        xar_impl_rec_mod(r),
        xar_impl_rec_al(r),
        xar_impl_rec_uq(r)
    ]
}

/// Extract alias (`__al_*`) or unqualified-import (`__uq_*`) submaps from a prescan `mod-ctx` map.
pub fn xar_ctx_extract_pfx_loop(ks: Val, mod_ctx: Val, pfx: String, plen: i64, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xar_ctx_extract_pfx_loop(tail(ks), mod_ctx, pfx, plen, if ((k.len() > plen) &&
                ((&k[0..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)) {
            map_put(acc, (&k[plen..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), mod_ctx.get(k))
        } else {
            acc
        })
    }
}

/// Extract the alias map (`alias -> mod`) from a prescan `mod-ctx`.
pub fn xar_ctx_aliases(mod_ctx: Val) -> Val {
    if mod_ctx.is_none() {
        HashMap::new()
    } else {
        xar_ctx_extract_pfx_loop(map_keys(mod_ctx), mod_ctx, "__al_", 5, HashMap::new())
    }
}

/// Extract the unqualified-import map (`sym -> mod`) from a prescan `mod-ctx`.
pub fn xar_ctx_unqual(mod_ctx: Val) -> Val {
    if mod_ctx.is_none() {
        HashMap::new()
    } else {
        xar_ctx_extract_pfx_loop(map_keys(mod_ctx), mod_ctx, "__uq_", 5, HashMap::new())
    }
}

/// Resolve a surface trait name (`Ord`, `m/Ord`, `o/Ord`) to its canonical key (`"ord"` or `"m/ord"`).
pub fn xar_resolve_trait_key_raw(traw: String, curmod: Val, aliases: Val, unqual: Val, stbl: Val) -> String {
    let n = traw.len();
    let sl = xar_last_slash_loop(traw, 0, n, -1);
    if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
        let pfx = string_downcase((&traw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let mem = string_downcase((&traw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let tm = (if aliases.is_none() { pfx } else { al_map_get_or(aliases, pfx, pfx) });
        concat(tm, "/", mem)
    } else {
        let low = string_downcase(traw);
        let uq_m = (if unqual.is_none() { None } else { unqual.get(low) });
        if ((!curmod.is_none()) &&
            (!stbl.is_none()) &&
            stbl.contains_key(concat("__trait_", curmod, "/", low))) {
            concat(curmod, "/", low)
        } else if ((!uq_m.is_none()) &&
            (!stbl.is_none()) &&
            stbl.contains_key(concat("__trait_", uq_m, "/", low))) {
            concat(uq_m, "/", low)
        } else if ((!stbl.is_none()) && stbl.contains_key(concat("__trait_", low))) {
            low
        } else if ((!uq_m.is_none()) && (!stbl.is_none()) && al_truthy(xar_inline_mod_p(uq_m, stbl))) {
            concat(uq_m, "/", low)
        } else {
            low
        }
    }
}

/// Resolve a surface trait name in a rendering scope `env` to its canonical trait key.
pub fn xar_resolve_trait_key_env(traw: String, env: Val, stbl: Val) -> String {
    if env.is_none() {
        xar_resolve_trait_key_raw(traw, None, None, None, stbl)
    } else {
        xar_resolve_trait_key_raw(traw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env), stbl)
    }
}

/// Resolve a surface trait name in a prescan `mod-ctx` to its canonical trait key.
pub fn xar_resolve_trait_key_ctx(traw: String, mod_ctx: Val, stbl: Val) -> String {
    if mod_ctx.is_none() {
        xar_resolve_trait_key_raw(traw, None, None, None, stbl)
    } else {
        let n = traw.len();
        let sl = xar_last_slash_loop(traw, 0, n, -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&traw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = string_downcase((&traw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let tm = al_map_get_or(mod_ctx, concat("__al_", pfx), pfx);
            concat(tm, "/", mem)
        } else {
            let low = string_downcase(traw);
            let cm = mod_ctx.get("__curmod");
            let uq_m = mod_ctx.get(concat("__uq_", low));
            if ((!cm.is_none()) && (!stbl.is_none()) && stbl.contains_key(concat("__trait_", cm, "/", low))) {
                concat(cm, "/", low)
            } else if ((!uq_m.is_none()) &&
                (!stbl.is_none()) &&
                stbl.contains_key(concat("__trait_", uq_m, "/", low))) {
                concat(uq_m, "/", low)
            } else if ((!stbl.is_none()) && stbl.contains_key(concat("__trait_", low))) {
                low
            } else if ((!uq_m.is_none()) && (!stbl.is_none()) && al_truthy(xar_inline_mod_p(uq_m, stbl))) {
                concat(uq_m, "/", low)
            } else {
                low
            }
        }
    }
}

/// Resolve a surface method call head (`cmp`, `m/cmp`, `o/cmp`) in `env` to `(values canonical-trait-key bare-method-low)`.
pub fn xar_method_trait_in(raw: String, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        (None, string_downcase(raw))
    } else {
        let n = raw.len();
        let sl = if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) {
            -1
        } else {
            xar_last_slash_loop(raw, 0, n, -1)
        };
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = string_downcase((&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            (stbl.get(concat("__trait_of_", tm, "/", mem)), mem)
        } else {
            let low = string_downcase(raw);
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
            let tm = (if uq.is_none() { None } else { uq.get(low) });
            let hit_cm = (if cm.is_none() { None } else { stbl.get(concat("__trait_of_", cm, "/", low)) });
            let hit_uq = (if tm.is_none() { None } else { stbl.get(concat("__trait_of_", tm, "/", low)) });
            if (!hit_cm.is_none()) {
                (hit_cm, low)
            } else if (!hit_uq.is_none()) {
                (hit_uq, low)
            } else {
                (stbl.get(concat("__trait_of_", low)), low)
            }
        }
    }
}

/// Record each trait method's owning canonical trait key, module def entry, and lowercased name list.
pub fn xar_prescan_trait_methods(tkey: String, mod_pfx: Val, ms: Val, stbl: Val, macc: Val) -> Val {
    if ms.is_none() {
        map_put(stbl, concat("__trait_methods_", tkey), reverse(macc))
    } else {
        let mlow = string_downcase(head(head(ms)).to_string());
        let mkey = (if mod_pfx.is_none() { mlow } else { concat(mod_pfx, "/", mlow) });
        let k = concat("__trait_of_", mkey);
        let s1 = (if stbl.contains_key(k) { stbl } else { map_put(stbl, k, tkey) });
        let s2 = xar_mod_put_def(s1, mod_pfx, mlow);
        xar_prescan_trait_methods(tkey, mod_pfx, tail(ms), s2, cons(mlow, macc))
    }
}

/// Register a Wave-T9C `trait` declaration under its canonical key (`ord` or `m/ord`), its PascalCase
/// base, its method index, and its enclosing module's definition table.
pub fn xar_prescan_trait(f: Val, stbl: Val, cases: Val, mod_pfx: Val) -> Val {
    let (traw, _tv) = xar_trait_hdr(f);
    let tlow = string_downcase(traw);
    let tkey = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
    let s0 = map_put(map_put(map_put(map_put(xar_mod_put_def(stbl, mod_pfx, tlow), concat("__trait_", tkey), f), concat("__trait_pascal_", tkey), xar_pascal_base_for(traw, cases)), "__has_traits", true), "__has_trait_decl", true);
    xar_prescan_trait_methods(tkey, mod_pfx, xar_trait_methods(f), s0, None)
}

/// Add a list of lowercased method names into an inline module's export map `exps`.
pub fn xar_put_exp_list(ms: Val, exps: Val) -> Val {
    if ms.is_none() {
        exps
    } else {
        xar_put_exp_list(tail(ms), map_put(exps, head(ms), true))
    }
}

/// Extend `__mod_exps_<mpfx>` with the methods of every exported trait declared in `mpfx`, matching
/// the compiler rule that `(export Ord)` exports `Ord`'s methods with it.
pub fn xar_prescan_expand_trait_exps_loop(ks: Val, mpfx: String, stbl: Val, exps: Val) -> Val {
    if ks.is_none() {
        exps
    } else {
        let ms = stbl.get(concat("__trait_methods_", mpfx, "/", head(ks)));
        xar_prescan_expand_trait_exps_loop(tail(ks), mpfx, stbl, (if ms.is_none() { exps } else { xar_put_exp_list(ms, exps) }))
    }
}

/// Apply trait-method export expansion to `__mod_exps_<mpfx>` after a module body finishes Pass 1.
pub fn xar_prescan_expand_trait_exps(stbl: Val, mpfx: String) -> Val {
    let exps = stbl.get(concat("__mod_exps_", mpfx));
    if exps.is_none() {
        stbl
    } else {
        map_put(stbl, concat("__mod_exps_", mpfx), xar_prescan_expand_trait_exps_loop(map_keys(exps), mpfx, stbl, exps))
    }
}

/// Register the per-impl function names an impl expands into, so module-scope resolution and name
/// mangling treat them exactly like hand-written top-level definitions.
pub fn xar_prescan_impl_names(ds: Val, stbl: Val, mod_pfx: Val) -> Val {
    if ds.is_none() {
        stbl
    } else {
        let (_fs, fraw, _tps) = xar_split_fn_hdr(head(tail(head(ds))));
        xar_prescan_impl_names(tail(ds), xar_mod_put_def(stbl, mod_pfx, string_downcase(fraw)), mod_pfx)
    }
}

/// Append one `impl` record (carrying its source module and import context) to its canonical trait's
/// implementation list and register its expanded member names in `mod-pfx`.
pub fn xar_prescan_impl_ctx(f: Val, stbl: Val, mod_ctx: Val, mod_pfx: Val) -> Val {
    let (traw, _ty) = xar_impl_hdr(f);
    let tkey = xar_resolve_trait_key_ctx(traw, mod_ctx, stbl);
    let k = concat("__impls_", tkey);
    let prev = al_map_get_or(stbl, k, None);
    let rec = vec![f, mod_pfx, xar_ctx_aliases(mod_ctx), xar_ctx_unqual(mod_ctx)];
    let s0 = map_put(map_put(stbl, k, xar_append_fast(prev, vec![rec])), "__has_traits", true);
    xar_prescan_impl_names(xar_impl_renamed_members_in(f, tkey, mod_pfx), s0, mod_pfx)
}

/// Trait declaration form registered under a canonical trait key (`"ord"` or `"m/ord"`), or `nil`.
pub fn xar_trait_form_of(tkey: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        stbl.get(concat("__trait_", tkey))
    }
}

/// Impl records `#(form impl-mod aliases unqual)` registered for a canonical trait key, in source order.
pub fn xar_trait_impl_recs(tkey: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        al_map_get_or(stbl, concat("__impls_", tkey), None)
    }
}

/// Impl AST forms registered for a canonical trait key, in source order.
pub fn xar_trait_impls(tkey: Val, stbl: Val) -> Val {
    xar_map_list(xar_trait_impl_recs(tkey, stbl), (|r| {
        xar_impl_rec_form(r)
    }))
}

/// True when `(f, impl-mod)` is the last registered impl record in `recs`.
pub fn xar_impl_is_last_rec_p(f: Val, impl_mod: Val, recs: Val) -> bool {
    if recs.is_none() {
        true
    } else if tail(recs).is_none() {
        ((f == xar_impl_rec_form(head(recs))) && (impl_mod == xar_impl_rec_mod(head(recs))))
    } else {
        xar_impl_is_last_rec_p(f, impl_mod, tail(recs))
    }
}

/// Accept a `struct`/`type`/`data` header that is a bare name symbol or a `(Name tparam ...)` list.
// local
fn xar_core_m_type_hdr_p(hdr: Val) -> bool {
    (symbolp(hdr) || (pairp(hdr) && symbolp(head(hdr))))
}

/// True when `(f, impl-mod)` is the last impl record in `recs` that belongs to module `want-mod`.
pub fn xar_impl_is_last_in_mod_p(f: Val, impl_mod: Val, want_mod: Val, recs: Val) -> bool {
    let in_mod = xar_filter(recs, (|r| {
        (xar_impl_rec_mod(r) == want_mod)
    }));
    (if (!in_mod.is_none()) { xar_impl_is_last_rec_p(f, impl_mod, in_mod) } else { None })
}

/// True when `recs` contains at least one impl record written inside `want-mod`.
pub fn xar_trait_has_impl_in_mod_p(want_mod: Val, recs: Val) -> bool {
    (!(xar_filter(recs, (|r| {
        (xar_impl_rec_mod(r) == want_mod)
    }))).is_none())
}

/// Lowercased canonical trait key declaring a method key (`"cmp"` or `"m/cmp"`), or `nil`.
pub fn xar_method_trait(mkey: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        stbl.get(concat("__trait_of_", mkey))
    }
}

/// True when a trait `tkey` may own the monomorphic forwarder of method `mlow` in its declaring module:
/// that module must not define `mlow` as an ordinary function, and no earlier trait in that module
/// may declare the same method.
pub fn xar_trait_owns_method_p(tkey: String, mlow: String, stbl: Val) -> bool {
    let tmod = xar_key_mod(tkey);
    let mkey = (if tmod.is_none() { mlow } else { concat(tmod, "/", mlow) });
    if (!(stbl.contains_key(concat("__def_name_", mkey)))) {
        {
            let owner = xar_method_trait(mkey, stbl);
            (owner.is_none() || (owner == tkey))
        }
    } else {
        None
    }
}

/// Rendered trait name for a target identifier namespace, honoring module qualification in Py/JS
/// (`M__Ord`), TS (`Ord` / `m.Ord`), and Rust (`Ord` / `crate::m::Ord` / `crate::Ord`).
pub fn xar_trait_pascal_in(traw: String, env: Val, stbl: Val, kw: Val, lang: String) -> String {
    let tkey = xar_resolve_trait_key_env(traw, env, stbl);
    let tmod = xar_key_mod(tkey);
    let tbase = xar_key_base(tkey);
    let hit = (if stbl.is_none() { None } else { stbl.get(concat("__trait_pascal_", tkey)) });
    let pbase = xar_fix_ident_head((if hit.is_none() { xar_pascal_loop(tbase, 0, tbase.len(), true, None) } else { hit }), kw);
    let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
    if (tmod.is_none() && (lang == "rust") && (!cm.is_none())) {
        concat("crate::", pbase)
    } else if tmod.is_none() {
        pbase
    } else if al_truthy(xar_str_eq2(lang, "py", "js")) {
        xar_fix_ident_head(concat(xar_mod_pascal_pfx(tmod, kw), "__", pbase), kw)
    } else if (lang == "ts") {
        if (cm == tmod) {
            pbase
        } else {
            concat(xar_fmt_mod_path(tmod, "ts", kw), ".", pbase)
        }
    } else if (lang == "rust") {
        if (cm == tmod) {
            pbase
        } else {
            concat("crate::", xar_fmt_mod_path(tmod, "rust", kw), "::", pbase)
        }
    } else {
        pbase
    }
}

/// Rendered trait name without module scope (falls back to raw spelling for external traits).
pub fn xar_trait_pascal(traw: Val, stbl: Val, kw: Val) -> String {
    let tlow = string_downcase(traw);
    let hit = (if stbl.is_none() { None } else { stbl.get(concat("__trait_pascal_", tlow)) });
    xar_fix_ident_head((if hit.is_none() { xar_pascal_loop(traw, 0, traw.len(), true, None) } else { hit }), kw)
}

/// First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
/// parameters, and ADT variants.
pub fn xar_prescan_type_hdrs_loop(forms: Val, stbl: Val, cases: Val, mod_pfx: Val) -> Val {
    if forms.is_none() {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_prescan_type_hdrs_loop(rem, stbl, cases, mod_pfx)
        } else {
            let hn = head(f).to_string();
            if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                let mpfx = string_downcase(head(tail(f)).to_string());
                let mroot = head(xar_split_dot_loop(mpfx, 0, mpfx.len(), 0, None));
                let s0 = map_put(map_put(stbl, concat("__inline_mod_", mpfx), true), concat("__inline_mod_root_", mroot), true);
                let s1 = xar_prescan_type_hdrs_loop(tail(tail(f)), s0, cases, mpfx);
                let s2 = xar_prescan_expand_trait_exps(s1, mpfx);
                xar_prescan_type_hdrs_loop(rem, s2, cases, mod_pfx)
            } else if ((hn == "export") && (!mod_pfx.is_none())) {
                xar_prescan_type_hdrs_loop(rem, xar_prescan_mod_exps(tail(f), stbl, mod_pfx), cases, mod_pfx)
            } else if al_truthy(xar_trait_form_p(f)) {
                xar_prescan_type_hdrs_loop(rem, xar_prescan_trait(f, stbl, cases, mod_pfx), cases, mod_pfx)
            } else if al_truthy(xar_impl_form_p(f)) {
                xar_prescan_type_hdrs_loop(rem, map_put(stbl, "__has_traits", true), cases, mod_pfx)
            } else if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                pairp(tail(f)) &&
                al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let low = string_downcase(fraw);
                let dkey = (if mod_pfx.is_none() { low } else { concat(mod_pfx, "/", low) });
                xar_prescan_type_hdrs_loop(rem, map_put(xar_mod_put_def(stbl, mod_pfx, low), concat("__def_name_", dkey), true), cases, mod_pfx)
            } else if ((hn == "type") &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let tlow = string_downcase(traw);
                let tpbase = xar_pascal_base_for(traw, cases);
                let key = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
                let st00 = map_put(map_put(map_put(stbl, concat("__type_", key), true), concat("__pascal_", key), tpbase), "__has_type_alias", true);
                let st0a = map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true);
                let st0 = if tps.is_none() {
                    map_put(st0a, concat("__type_target_", key), head(tail(tail(f))))
                } else {
                    st0a
                };
                let st1 = (if tps.is_none() { st0 } else { map_put(st0, concat("__type_tparams_", key), tps) });
                let st2 = xar_mod_put_def(st1, mod_pfx, tlow);
                xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) &&
                pairp(tail(f)) &&
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))) {
                let (_ssym, sname, tps) = xar_split_type_hdr(head(tail(f)));
                let slow = string_downcase(sname);
                let pbase = xar_pascal_base_for(sname, cases);
                let key = (if mod_pfx.is_none() { slow } else { concat(mod_pfx, "/", slow) });
                let st00 = map_put(map_put(map_put(stbl, concat("__type_", key), true), concat("__is_struct_", key), true), concat("__pascal_", key), pbase);
                let st0 = map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true);
                let st1 = if tps.is_none() {
                    st0
                } else {
                    xar_add_tparams_map(tps, map_put(st0, concat("__type_tparams_", key), tps))
                };
                let st2 = xar_mod_put_def(xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, slow), mod_pfx, concat("make-", slow)), mod_pfx, concat(slow, "-p"));
                xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            } else if ((hn == "data") && pairp(tail(f)) && al_truthy(xar_core_m_type_hdr_p(head(tail(f))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let tlow = string_downcase(traw);
                let tpbase = xar_pascal_base_for(traw, cases);
                let dtag = xar_data_pick_dtag(tail(tail(f)));
                let vraws = xar_data_var_raws(tail(tail(f)), None);
                let key = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
                let st00 = map_put(map_put(map_put(map_put(stbl, concat("__type_", key), true), concat("__adt_dtag_", key), dtag), concat("__adt_vraws_", key), vraws), concat("__pascal_", key), tpbase);
                let st0 = map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true);
                let st1 = if tps.is_none() {
                    st0
                } else {
                    xar_add_tparams_map(tps, map_put(st0, concat("__type_tparams_", key), tps))
                };
                let st2 = xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, tlow), mod_pfx, concat(tlow, "-p"));
                let md0 = if mod_pfx.is_none() {
                    HashMap::new()
                } else {
                    al_map_get_or(st2, concat("__mod_defs_", mod_pfx), HashMap::new())
                };
                let md1 = xar_mod_add_data_var_defs(md0, tail(tail(f)));
                let st3 = (if mod_pfx.is_none() { st2 } else { map_put(st2, concat("__mod_defs_", mod_pfx), md1) });
                let st4 = xar_prescan_data_variants(tlow, tail(tail(f)), st3, cases, mod_pfx);
                xar_prescan_type_hdrs_loop(rem, map_put(st4, "__has_adt", true), cases, mod_pfx)
            } else {
                xar_prescan_type_hdrs_loop(rem, stbl, cases, mod_pfx)
            }
        }
    }
}

/// Create a module-resolution context map seeded with the current inline module name (if any).
pub fn xar_mod_ctx_empty(curmod: Val) -> Val {
    if curmod.is_none() {
        HashMap::new()
    } else {
        map_put(HashMap::new(), "__curmod", curmod)
    }
}

/// Bind explicitly listed `:only` imported symbols to their source module in a pre-scan module
/// context.
pub fn xar_mod_ctx_add_only(ctx: Val, tm: Val, xs: Val) -> Val {
    if xs.is_none() {
        ctx
    } else if pairp(xs) {
        xar_mod_ctx_add_only(map_put(ctx, concat("__uq_", string_downcase(head(xs).to_string())), tm), tm, tail(xs))
    } else {
        ctx
    }
}

/// Bind all exported or defined symbols of an imported inline module into a pre-scan module context.
pub fn xar_mod_ctx_add_all_mod(ctx: Val, tm: Val, mdefs: Val) -> Val {
    if mdefs.is_none() {
        ctx
    } else {
        xar_mod_ctx_add_only_keys(ctx, tm, map_keys(mdefs))
    }
}

/// Tail-recursively register a list of lowercased member keys as unqualified imports from a target
/// module.
pub fn xar_mod_ctx_add_only_keys(ctx: Val, tm: Val, ks: Val) -> Val {
    if ks.is_none() {
        ctx
    } else {
        xar_mod_ctx_add_only_keys(map_put(ctx, concat("__uq_", head(ks)), tm), tm, tail(ks))
    }
}

/// Update a pre-scan module context with an `(import ...)` form's alias (`:as`), `:only` filter, or
/// whole-module exports.
pub fn xar_mod_ctx_apply_import(ctx: Val, f: Val, stbl: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        ctx
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(has_al) { string_downcase(alias.to_string()) } else { tm });
        let c1 = map_put(ctx, concat("__al_", apfx), tm);
        if al_truthy(has_al) {
            c1
        } else if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) {
            xar_mod_ctx_add_only(c1, tm, onlys)
        } else {
            let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
            if (!exps.is_none()) {
                xar_mod_ctx_add_all_mod(c1, tm, exps)
            } else {
                xar_mod_ctx_add_all_mod(c1, tm, (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) }))
            }
        }
    }
}

/// Second pre-scan pass resolving `struct` field lists (now that all type headers are known) and
/// registering struct accessors.
pub fn xar_prescan_type_fields_loop(forms: Val, stbl: Val, mod_ctx: Val, mod_pfx: Val) -> Val {
    if forms.is_none() {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_prescan_type_fields_loop(rem, stbl, mod_ctx, mod_pfx)
        } else {
            let hn = head(f).to_string();
            if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                let mpfx = string_downcase(head(tail(f)).to_string());
                let s1 = xar_prescan_type_fields_loop(tail(tail(f)), stbl, xar_mod_ctx_empty(mpfx), mpfx);
                xar_prescan_type_fields_loop(rem, s1, mod_ctx, mod_pfx)
            } else if (hn == "import") {
                xar_prescan_type_fields_loop(rem, stbl, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
            } else if al_truthy(xar_impl_form_p(f)) {
                xar_prescan_type_fields_loop(rem, xar_prescan_impl_ctx(f, stbl, mod_ctx, mod_pfx), mod_ctx, mod_pfx)
            } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) &&
                pairp(tail(f)) &&
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))) {
                let (_ssym, sname, tps) = xar_split_type_hdr(head(tail(f)));
                let slow = string_downcase(sname);
                let tpset = xar_tparam_strs_to_set(xar_value_tparams(tps), HashMap::new());
                let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tps);
                let fields = xar_struct_fields_ctx(f, stbl_tp, tpset, mod_ctx);
                let fnames = xar_field_names_loop(fields, None);
                let ftys = xar_field_tys_loop(fields, tpset, None);
                let st0 = if mod_pfx.is_none() {
                    map_put(map_put(map_put(stbl, sname, fnames), slow, fnames), concat("__ftys_", slow), ftys)
                } else {
                    {
                        let qlow = concat(mod_pfx, "/", slow);
                        let md0 = al_map_get_or(stbl, concat("__mod_defs_", mod_pfx), HashMap::new());
                        map_put(map_put(map_put(map_put(stbl, concat(mod_pfx, "/", sname), fnames), qlow, fnames), concat("__ftys_", qlow), ftys), concat("__mod_defs_", mod_pfx), xar_mod_add_struct_def_names(md0, slow, fnames))
                    }
                };
                xar_prescan_type_fields_loop(rem, st0, mod_ctx, mod_pfx)
            } else {
                xar_prescan_type_fields_loop(rem, stbl, mod_ctx, mod_pfx)
            }
        }
    }
}

/// Extract refinement predicate expressions from typed function parameters so effect pre-scanning
/// inspects them too.
pub fn xar_prescan_param_preds(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps) {
        let (_sym, _ht, _ty, hp, pred) = xar_split_typed_param(head(ps));
        xar_prescan_param_preds(tail(ps), (if al_truthy(hp) { cons(pred, acc) } else { acc }))
    } else {
        reverse(acc)
    }
}

/// Third pre-scan pass counting functions, types, effectful definitions, and effectful primitives
/// across top-level and module bodies.
pub fn xar_prescan_top_loop_mod(forms: Val, df: Val, st: Val, ef: Val, sx: Val, jt: Val, sp: Val, pm: Val, io: Val, stbl: Val, cases: Val, mod_ctx: Val, mod_pfx: Val) -> Val {
    if forms.is_none() {
        vec![df, st, ef, sx, jt, sp, pm, stbl, io]
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!pairp(f)) {
            xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
        } else {
            let hd = head(f);
            if (!symbolp(hd)) {
                let (nsx, njt, nsp, npm, nio) = xar_prescan_expr_loop(vec![f], sx, jt, sp, pm, io);
                xar_prescan_top_loop_mod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
            } else {
                let hn = hd.to_string();
                if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                    let mpfx = string_downcase(head(tail(f)).to_string());
                    let mres = xar_prescan_top_loop_mod(tail(tail(f)), df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_empty(mpfx), mpfx);
                    xar_core_m_prescan_resume(rem, mres, cases, mod_ctx, mod_pfx)
                } else if (hn == "import") {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
                } else if (hn == "export") {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                } else if al_truthy(xar_trait_form_p(f)) {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                } else if al_truthy(xar_impl_form_p(f)) {
                    let (traw, _ty) = xar_impl_hdr(f);
                    let tkey = xar_resolve_trait_key_ctx(traw, mod_ctx, stbl);
                    let mres = xar_prescan_top_loop_mod(xar_impl_renamed_members_in(f, tkey, mod_pfx), df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx);
                    xar_core_m_prescan_resume(rem, mres, cases, mod_ctx, mod_pfx)
                } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                    let tps0 = if (pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                        {
                            let (_fs, _fr, ts) = xar_split_fn_hdr(head(tail(f)));
                            ts
                        }
                    } else {
                        None
                    };
                    let (tps, evars) = xar_partition_tparams(tps0);
                    let tpset = (if tps.is_none() { None } else { xar_tparam_strs_to_set(tps, HashMap::new()) });
                    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
                    let rest = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { tail(tail(tail(f))) } else { None });
                    let ppreds = if (pairp(tail(f)) && pairp(tail(tail(f)))) {
                        xar_prescan_param_preds(head(tail(tail(f))), None)
                    } else {
                        None
                    };
                    let (hr, rty, hc, cs, reqs, ens, decs, body) = xar_split_defun_parts_ev(rest, evset);
                    let (_rbase, hrp, rpred) = if al_truthy(hr) {
    xar_split_ret_refinement_tp(rty, stbl, tpset, mod_ctx)
} else {
    (None, None, None)
};
                    let e0 = xar_push_list_rev(ppreds, xar_push_list_rev(reqs, xar_push_list_rev(ens, xar_push_list_rev(decs, xar_push_list_rev(body, None)))));
                    let all_e = (if al_truthy(hrp) { cons(rpred, e0) } else { e0 });
                    let is_eff = (if al_truthy(hc) { (!al_truthy(xar_cap_spec_pure_p(cs))) } else { None });
                    let (nsx, njt, nsp, npm, nio) = xar_prescan_expr_loop(all_e, sx, jt, sp, pm, io);
                    xar_prescan_top_loop_mod(rem, al_wrap((df + 1)), st, (if al_truthy(is_eff) { al_wrap((ef + 1)) } else { ef }), nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
                } else if ((hn == "type") && pairp(tail(f)) && pairp(tail(tail(f)))) {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                } else if ((hn == "defstruct") || (hn == "struct") || (hn == "data")) {
                    if (pairp(tail(f)) && al_truthy(xar_core_m_type_hdr_p(head(tail(f))))) {
                        xar_prescan_top_loop_mod(rem, df, al_wrap((st + 1)), ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                    } else {
                        xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                    }
                } else {
                    let (nsx, njt, nsp, npm, nio) = xar_prescan_expr_loop(vec![f], sx, jt, sp, pm, io);
                    xar_prescan_top_loop_mod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
                }
            }
        }
    }
}

/// Continue the top-level pre-scan over REM from the counters and symbol table a nested module or
/// impl-body pre-scan returned as #(df st ef sx jt sp pm stbl io).
// local
fn xar_core_m_prescan_resume(rem: Val, mres: Val, cases: Val, mod_ctx: Val, mod_pfx: Val) -> Val {
    xar_prescan_top_loop_mod(rem, al_at(mres, 0), al_at(mres, 1), al_at(mres, 2), al_at(mres, 3), al_at(mres, 4), al_at(mres, 5), al_at(mres, 6), al_at(mres, 8), al_at(mres, 7), cases, mod_ctx, mod_pfx)
}

/// Record every variadic `&rest` function as `__varfn_<key>` -> fixed leading parameter count, so a
/// target without variadics (Rust) can pack a call's trailing arguments into the single tail argument
/// its rendered parameter list declares.
pub fn xar_prescan_varfns_loop(forms: Val, stbl: Val, mod_pfx: Val) -> Val {
    if (!pairp(forms)) {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_prescan_varfns_loop(rem, stbl, mod_pfx)
        } else {
            let hn = string_downcase(head(f).to_string());
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                xar_prescan_varfns_loop(rem, xar_prescan_varfns_loop(tail(tail(f)), stbl, string_downcase(head(tail(f)).to_string())), mod_pfx)
            } else if ((flen >= 3) &&
                ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let k = xar_fn_fixed_arity(head(tail(tail(f))), None, 0);
                let low = string_downcase(fraw);
                let key = (if mod_pfx.is_none() { low } else { concat(mod_pfx, "/", low) });
                xar_prescan_varfns_loop(rem, (if (k >= 0) { map_put(stbl, concat("__varfn_", key), k) } else { stbl }), mod_pfx)
            } else {
                xar_prescan_varfns_loop(rem, stbl, mod_pfx)
            }
        }
    }
}

/// Fixed leading parameter count of a `(lambda (... &rest tail) ...)` form, or -1 when the
/// expression is not a variadic lambda, so a target without variadic closures can pack its tail.
pub fn xar_lambda_rest_k(e: Val) -> Val {
    if (pairp(e) &&
        symbolp(head(e)) &&
        (!head(e).is_none()) &&
        (string_downcase(head(e).to_string()) == "lambda") &&
        pairp(tail(e)) &&
        pairp(head(tail(e)))) {
        xar_fn_fixed_arity(head(tail(e)), None, 0)
    } else {
        -1
    }
}

/// Record one local binder in the `__lamvar_` table, poisoning the entry to -1 as soon as the same
/// name is bound twice with different shapes so no call site is ever packed on a guess.
pub fn xar_prescan_lamvars_put(stbl: Val, nm: Val, k: Val) -> Val {
    let key = concat("__lamvar_", string_downcase(nm));
    let prev = stbl.get(key);
    if prev.is_none() {
        map_put(stbl, key, k)
    } else if (prev == k) {
        stbl
    } else {
        map_put(stbl, key, -1)
    }
}

/// Record every `let`/`let*`/`bind` binder, mapping a name bound to a variadic `&rest` lambda to its
/// fixed arity and poisoning every other binder of that name.
pub fn xar_prescan_lamvars_binds(bs: Val, stbl: Val) -> Val {
    if (!pairp(bs)) {
        stbl
    } else {
        let b = head(bs);
        let s1 = (if (pairp(b) && symbolp(head(b)) && (!head(b).is_none()) && pairp(tail(b))) { xar_prescan_lamvars_put(stbl, head(b).to_string(), xar_lambda_rest_k(head(tail(b)))) } else { (if (symbolp(b) && (!b.is_none())) { xar_prescan_lamvars_put(stbl, b.to_string(), -1) } else { stbl }) });
        xar_prescan_lamvars_binds(tail(bs), s1)
    }
}

/// Poison every function or lambda parameter name, since a parameter holding a closure carries no
/// statically known rest arity.
pub fn xar_prescan_lamvars_params(ps: Val, stbl: Val) -> Val {
    if (!pairp(ps)) {
        if (symbolp(ps) && (!ps.is_none())) {
            xar_prescan_lamvars_put(stbl, ps.to_string(), -1)
        } else {
            stbl
        }
    } else {
        let p = head(ps);
        let nm = (if (symbolp(p) && (!p.is_none())) { p.to_string() } else { (if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) { head(p).to_string() } else { None }) });
        let s1 = (if nm.is_none() { stbl } else { xar_prescan_lamvars_put(stbl, nm, -1) });
        xar_prescan_lamvars_params(tail(ps), s1)
    }
}

/// Push a form's children onto the pre-scan work list, skipping the improper lists the typed
/// append rejects (quoted dotted pairs reach this walk as ordinary data).
pub fn xar_prescan_lamvars_push(xs: Val, rem: Val) -> Val {
    if al_truthy(xar_proper_list_p(xs)) {
        xar_append_fast(xs, rem)
    } else {
        rem
    }
}

/// Walk every form recording which local names always hold a variadic `&rest` lambda, so Rust, C++20
/// and Erlang can pack the trailing arguments of a `funcall` on such a name into the single list or
/// vector parameter their rendered closure signature declares.
pub fn xar_prescan_lamvars_loop(stk: Val, stbl: Val) -> Val {
    if (!pairp(stk)) {
        stbl
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if (!pairp(f)) {
            xar_prescan_lamvars_loop(rem, stbl)
        } else if (!(symbolp(head(f)) && (!head(f).is_none()))) {
            xar_prescan_lamvars_loop(xar_prescan_lamvars_push(f, rem), stbl)
        } else {
            let hn = string_downcase(head(f).to_string());
            if (pairp(tail(f)) &&
                ((hn == "let") || (hn == "let*") || (hn == "par-let") || (hn == "bind") || (hn == "mv-let"))) {
                xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(f)), rem), xar_prescan_lamvars_binds(head(tail(f)), stbl))
            } else if ((hn == "lambda") && pairp(tail(f))) {
                xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(f)), rem), xar_prescan_lamvars_params(head(tail(f)), stbl))
            } else if (pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                ((hn == "def") ||
                    (hn == "def-") ||
                    (hn == "defun") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro"))) {
                xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(tail(f))), rem), xar_prescan_lamvars_params(head(tail(tail(f))), stbl))
            } else if al_truthy(xar_str_eq2(hn, "quote", "quasiquote")) {
                xar_prescan_lamvars_loop(rem, stbl)
            } else {
                xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(f), rem), stbl)
            }
        }
    }
}

/// Fixed leading parameter count of the variadic `&rest` lambda a `funcall` targets, whether written
/// inline or named by a local binding the pre-scan proved always holds one; -1 when neither applies.
pub fn xar_lamvar_call_k(callee: Val, stbl: Val) -> Val {
    let k = xar_lambda_rest_k(callee);
    if (k >= 0) {
        k
    } else if (stbl.is_none() || callee.is_none() || (!symbolp(callee))) {
        -1
    } else {
        let hit = stbl.get(concat("__lamvar_", string_downcase(callee.to_string())));
        if hit.is_none() {
            -1
        } else {
            hit
        }
    }
}

/// Push every element of a form onto the length-indexed-vector scan worklist paired with its active type-param set.
pub fn xar_sized_vec_push(f: Val, tpset: Val, stk: Val) -> Val {
    if (!pairp(f)) {
        stk
    } else {
        xar_sized_vec_push(tail(f), tpset, cons(cons(head(f), tpset), stk))
    }
}

/// Extract the enclosing declaration's value type-parameter set when a form introduces a generic header,
/// so `(vec a 4)` inside `(def (f a) ...)` / `(struct (S a) ...)` / `(data (D a) ...)` / `(type (T a) ...)`
/// is recognized as a length-indexed vector and emits Python's `from typing import Annotated`.
pub fn xar_sized_vec_child_tpset(f: Val, cur_tpset: Val) -> Val {
    if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        let hn = string_downcase(head(f).to_string());
        if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
            if al_truthy(xar_fn_hdr_p(head(tail(f)))) {
                let (_fs, _fr, tps) = xar_split_fn_hdr(head(tail(f)));
                let vtps = xar_value_tparams(tps);
                if vtps.is_none() {
                    cur_tpset
                } else {
                    xar_tparam_strs_to_set(vtps, (if cur_tpset.is_none() { HashMap::new() } else { cur_tpset }))
                }
            } else {
                cur_tpset
            }
        } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
            if pairp(head(tail(f))) {
                let (_ts, _tr, tps) = xar_split_type_hdr(head(tail(f)));
                let vtps = xar_value_tparams(tps);
                if vtps.is_none() {
                    cur_tpset
                } else {
                    xar_tparam_strs_to_set(vtps, (if cur_tpset.is_none() { HashMap::new() } else { cur_tpset }))
                }
            } else {
                cur_tpset
            }
        } else {
            cur_tpset
        }
    } else {
        cur_tpset
    }
}

/// Recognize a length-indexed vector annotation (`(vec T N)`, `(pvec T N)`, `(f64-vec N)`, ...), using
/// the element type (under the active generic `tpset`) to reject value forms such as `(vec 1 2)`.
pub fn xar_sized_vec_form_p(f: Val, stbl: Val, tpset: Val) -> Val {
    if pairp(f) {
        if symbolp(head(f)) {
            if (!head(f).is_none()) {
                if (!(al_eq(head(f), true))) {
                    if al_truthy(xar_proper_list_p(f)) {
                        {
                            let (_isb, hn) = xar_strip_bang(string_downcase(head(f).to_string()));
                            let args = tail(f);
                            if al_truthy(xar_prim_vec_head_p(hn)) {
                                (xar_prim_vec_len(args) >= 0)
                            } else if ((hn == "vec") || (hn == "pvec")) {
                                if (xar_vec_tail_len(args) >= 0) {
                                    xar_is_type_expr_ctx_p(head(args), stbl, (if tpset.is_none() { HashMap::new() } else { tpset }), None)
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Flag programs that annotate a length-indexed vector anywhere, so the Python view imports
/// `Annotated` exactly when its `Annotated[list[T], N]` annotations need the name.
pub fn xar_prescan_sized_vec_loop(stk: Val, stbl: Val) -> Val {
    if (!pairp(stk)) {
        stbl
    } else {
        let it = head(stk);
        let f = head(it);
        let tpset = tail(it);
        let rem = tail(stk);
        if (!pairp(f)) {
            xar_prescan_sized_vec_loop(rem, stbl)
        } else if al_truthy(xar_sized_vec_form_p(f, stbl, tpset)) {
            map_put(stbl, "__has_sized_vec", true)
        } else {
            xar_prescan_sized_vec_loop(xar_sized_vec_push(f, xar_sized_vec_child_tpset(f, tpset), rem), stbl)
        }
    }
}

/// Run the four-phase pre-scan (type headers, struct fields, variadic functions, effect/def counts)
/// and return the summary stats vector.
pub fn xar_prescan_top_loop(forms: Val, df: Val, st: Val, ef: Val, sx: Val, jt: Val, sp: Val, pm: Val, io: Val, stbl: Val, cases: Val) -> Val {
    let s1 = xar_prescan_type_hdrs_loop(forms, stbl, cases, None);
    let s1b = (if s1.contains_key("__has_adt") { s1 } else { map_put(s1, "__no_adt", true) });
    let s2 = xar_prescan_type_fields_loop(forms, s1b, HashMap::new(), None);
    let s3 = xar_prescan_varfns_loop(forms, s2, None);
    let s4 = xar_prescan_lamvars_loop(forms, s3);
    let s5 = xar_prescan_sized_vec_loop(vec![cons(forms, None)], s4);
    xar_prescan_top_loop_mod(forms, df, st, ef, sx, jt, sp, pm, io, s5, cases, HashMap::new(), None)
}

/// Pre-scan parsed forms using a pre-extracted raw-source declaration casing table.
pub fn xar_prescan_with_cases(forms: Val, cases: Val) -> Val {
    xar_prescan_top_loop(forms, 0, 0, 0, 0, 0, 0, 0, 0, HashMap::new(), cases)
}

/// Pre-scan parsed forms with an empty casing table when original source text is unavailable.
pub fn xar_prescan(forms: Val) -> Val {
    xar_prescan_with_cases(forms, HashMap::new())
}

/// Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
/// comma-separated banner summary.
pub fn xar_format_effects(stats: Vec<Val>) -> Val {
    let sx = al_at(stats, 3);
    let jt = al_at(stats, 4);
    let sp = al_at(stats, 5);
    let pm = al_at(stats, 6);
    let io = al_vec_get_or(stats, 8, 0);
    let p5 = (if (io > 0) { vec![concat("io=", io.to_string())] } else { None });
    let p4 = (if (pm > 0) { cons(concat("pmap=", pm.to_string()), p5) } else { p5 });
    let p3 = (if (sp > 0) { cons(concat("spawn=", sp.to_string()), p4) } else { p4 });
    let p2 = (if (jt > 0) { cons(concat("xa-jit-call=", jt.to_string()), p3) } else { p3 });
    let p1 = (if (sx > 0) { cons(concat("sys-exec=", sx.to_string()), p2) } else { p2 });
    if p1.is_none() {
        None
    } else {
        string_join(p1, ", ")
    }
}

/// Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering.
pub fn xar_render_py_tvar_names(vs: XarStrList, acc: XarStrList) -> String {
    if vs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let tv = head(vs);
        xar_render_py_tvar_names(tail(vs), cons(concat(tv, " = TypeVar(\"", tv, "\")\n"), acc))
    }
}

/// Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
/// dataclass/typing imports).
pub fn xar_render_banner(stats: Val, lang: Val) -> Val {
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let stbl = al_at(stats, 7);
    let has_gen = ((!stbl.is_none()) && stbl.contains_key("__has_generics"));
    let cmt = (if (lang == "py") { "# " } else { "// " });
    let lname = (if (lang == "py") { "python" } else { lang });
    let head_2 = concat(cmt, "[Alien pure view (", lname, ") | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n");
    let eff = xar_format_effects(stats);
    let eff_line = (if eff.is_none() { "" } else { concat(cmt, "effects: ", eff, "\n") });
    let int_line = if ((lang == "js") || (lang == "ts")) {
        concat(cmt, "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n", cmt, "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n")
    } else {
        ""
    };
    let py_dc = if ((lang == "py") && (st > 0)) {
        "from __future__ import annotations\nfrom dataclasses import dataclass\n"
    } else {
        ""
    };
    let py_gen = if ((lang == "py") && al_truthy(has_gen)) {
        {
            let atv = stbl.get("__all_tvar_names");
            let vs = (if atv.is_none() { None } else { map_keys(atv) });
            concat((if (st > 0) { "" } else { "from __future__ import annotations\n" }), "from typing import Generic, TypeVar\n", xar_render_py_tvar_names(vs, None))
        }
    } else {
        ""
    };
    let py_ann = if ((lang == "py") && (!stbl.is_none()) && stbl.contains_key("__has_sized_vec")) {
        concat((if ((st > 0) || al_truthy(has_gen)) { "" } else { "from __future__ import annotations\n" }), "from typing import Annotated\n")
    } else {
        ""
    };
    let py_tr = if ((lang == "py") && (!stbl.is_none()) && stbl.contains_key("__has_trait_decl")) {
        concat(if ((st > 0) || al_truthy(has_gen) || (py_ann.len() > 0)) {
            ""
        } else {
            "from __future__ import annotations\n"
        }, "from typing import Protocol\n")
    } else {
        ""
    };
    concat(head_2, eff_line, int_line, py_dc, py_gen, py_ann, py_tr)
}

