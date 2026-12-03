// [Alien pure view (rust) | 996 fns, 0 structs | 83 effectful]
// effects: sys-exec=41, spawn=1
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
        let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
        bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    } else {
        let cc = al_at(s, i);
        if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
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
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 160, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 237) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 159)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if ((c >= 225) && (c <= 239)) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))) {
            3
        } else {
            0
        }
    } else if (c == 240) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 144, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if ((c >= 241) && (c <= 243)) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
            4
        } else {
            0
        }
    } else if (c == 244) {
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 143)) && al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) && al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))) {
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

/// Tail-recursively pass valid UTF-8 spans through verbatim while escaping every ill-formed byte.
pub fn xar_fix_bytes_loop(s: Val, i: Val, n: Val, seg: Val, lang: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(reverse((if (n > seg) { cons((&s[seg..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
        }
    } else {
        let c = al_at(s, i);
        if (c < 128) {
            xar_fix_bytes_loop(s, xar_find_non_ascii(s, al_wrap((i + 1)), n), n, seg, lang, acc)
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_fix_bytes_loop(s, al_wrap((i + k)), n, seg, lang, acc)
            } else {
                xar_fix_bytes_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), lang, cons(xar_bad_byte_esc(c, lang), (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
            }
        }
    }
}

/// Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence.
pub fn xar_fix_bytes(s: Val, lang: Val) -> Val {
    let n = s.len();
    let p = xar_find_non_ascii(s, 0, n);
    if (p >= n) {
        s
    } else {
        xar_fix_bytes_loop(s, p, n, 0, lang, None)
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

/// Collapse whitespace (including UTF-8 U+2028/U+2029) and truncate to 120 bytes for `--annotate`
/// comments.
pub fn xar_compact_str_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val, last_ws: Val) -> Val {
    if ((i >= n) || (i >= 120)) {
        let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
        let out = (if (acc.is_none() && (seg == 0) && (i >= n)) { s } else { bytes_concat(reverse(acc2)) });
        if (i < n) {
            concat(out, "...")
        } else {
            out
        }
    } else {
        let cc = al_at(s, i);
        if ((cc == 226) && (al_wrap((i + 2)) < n) && (al_at(s, al_wrap((i + 1))) == 128) && ((al_at(s, al_wrap((i + 2))) == 168) || (al_at(s, al_wrap((i + 2))) == 169))) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            if al_truthy(last_ws) {
                xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), acc2, true)
            } else {
                xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), cons(" ", acc2), true)
            }
        } else if ((cc == 10) || (cc == 13) || (cc == 9) || (cc == 32)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            if al_truthy(last_ws) {
                xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2, true)
            } else {
                xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(" ", acc2), true)
            }
        } else {
            xar_compact_str_loop(s, al_wrap((i + 1)), n, seg, acc, None)
        }
    }
}

/// Strip line breaks (including U+2028/U+2029) and break `*/` inside block comments so rendered
/// comments stay syntactically safe.
pub fn xar_sanitize_comment_loop(s: Val, i: Val, n: Val, seg: Val, is_block: Val, acc: Val) -> Val {
    if (i >= n) {
        if (acc.is_none() && (seg == 0)) {
            s
        } else {
            bytes_concat(reverse((if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
        }
    } else {
        let cc = al_at(s, i);
        if ((cc == 10) || (cc == 13)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        } else if ((cc == 226) && (al_wrap((i + 2)) < n) && (al_at(s, al_wrap((i + 1))) == 128) && ((al_at(s, al_wrap((i + 2))) == 168) || (al_at(s, al_wrap((i + 2))) == 169))) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            xar_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        } else if (al_truthy(is_block) && (cc == 42) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 47)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            xar_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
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

/// Decode a single backslash-escaped character inside an Alien string literal.
pub fn xar_unesc_char(ncc: Val, s: Val, idx1: Val) -> Val {
    match ncc {
        110 => {
            "\n"
        }
        116 => {
            "\t"
        }
        114 => {
            "\r"
        }
        34 => {
            "\""
        }
        92 => {
            "\\"
        }
        _ => {
            string_ref(s, idx1)
        }
    }
}

/// Slow-path string literal scanner handling backslash escapes after a `\` is encountered.
pub fn xar_scan_str_esc(s: Val, idx: Val, n: Val, seg_start: Val, acc: Val) -> Val {
    if (idx >= n) {
        cons(None, "unterminated string literal")
    } else {
        let cc = al_at(s, idx);
        if (cc == 34) {
            let acc2 = (if (idx > seg_start) { cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            cons(true, cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2))))
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            let acc2 = (if (idx > seg_start) { cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            let idx1 = al_wrap((idx + 1));
            let rep = xar_unesc_char(al_at(s, idx1), s, idx1);
            let nxt = al_wrap((idx + 2));
            xar_scan_str_esc(s, nxt, n, nxt, cons(rep, acc2))
        } else {
            xar_scan_str_esc(s, al_wrap((idx + 1)), n, seg_start, acc)
        }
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

/// Fast-path string literal scanner that slices directly when no backslash precedes the closing quote.
pub fn xar_scan_str_fast(s: Val, start: Val, n: Val) -> Val {
    let q = bytes_find_byte(s, start, 34);
    if (q < 0) {
        cons(None, "unterminated string literal")
    } else {
        let bs = xar_find_bs_before(s, start, q);
        if (bs < 0) {
            cons(true, cons(al_wrap((q + 1)), (&s[start..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
        } else {
            xar_scan_str_esc(s, bs, n, start, None)
        }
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
pub fn xar_has_vec_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if vecp(x) {
            true
        } else if pairp(x) {
            xar_has_vec_loop(cons(head(x), cons(tail(x), rem)))
        } else {
            xar_has_vec_loop(rem)
        }
    }
}

/// Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
/// lower-casing error text.
pub fn xar_parse_lisp(src: String) -> XarParseRes {
    let r = try_parse_lisp(src);
    if al_eq(al_at(r, 0), sym("ok")) {
        let ast = al_at(r, 1);
        cons(true, (if ((string_find(src, "#(", 0) < 0) || (!al_truthy(xar_has_vec_loop(vec![ast])))) { ast } else { xar_vl(ast) }))
    } else {
        cons(None, xar_lc_first(al_at(r, 1)))
    }
}

/// Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
/// as bare identifiers.
pub fn xar_kw_py() -> HashMap<Val, Val> {
    xar_list_to_set(vec!["False", "None", "True", "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield", "match", "case", "type"])
}

/// Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
pub fn xar_kw_js() -> HashMap<Val, Val> {
    xar_list_to_set(vec!["var", "let", "const", "function", "return", "class", "new", "delete", "in", "of", "default", "switch", "case", "break", "continue", "try", "catch", "finally", "throw", "typeof", "void", "this", "super", "import", "export", "null", "true", "false", "do", "while", "for", "if", "else", "with", "yield", "await", "async", "enum", "interface", "package", "private", "protected", "public", "static", "implements", "debugger", "arguments", "eval", "extends", "instanceof"])
}

/// Reserved Rust keywords (including strict and reserved-for-future keywords).
pub fn xar_kw_rust() -> HashMap<Val, Val> {
    xar_list_to_set(vec!["fn", "let", "mut", "match", "if", "else", "loop", "while", "for", "in", "return", "struct", "enum", "impl", "trait", "pub", "use", "mod", "type", "const", "static", "ref", "move", "self", "Self", "super", "crate", "where", "as", "break", "continue", "true", "false", "async", "await", "dyn", "box", "extern", "unsafe", "abstract", "become", "do", "final", "macro", "override", "priv", "try", "typeof", "unsized", "virtual", "yield"])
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
    (((cc >= 97) && (cc <= 122)) || (((cc >= 65) && (cc <= 90)) || (((cc >= 48) && (cc <= 57)) || (cc == 95))))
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
            bytes_concat(reverse((if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
        }
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            let tok = (if al_truthy(camel) { (if acc2.is_none() { "to" } else { "To" }) } else { "_to_" });
            xar_san_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), camel, camel, cons(tok, acc2))
        } else if (cc == 45) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            if al_truthy(camel) {
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, (!acc2.is_none()), (if acc2.is_none() { cons("_", acc2) } else { acc2 }))
            } else {
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons("_", acc2))
            }
        } else if al_truthy(xar_is_alnum_or_under(cc)) {
            if (al_truthy(cap_next) && (cc >= 97) && (cc <= 122)) {
                let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
                xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(xar_cap_cc(cc), acc2))
            } else {
                xar_san_loop(s, al_wrap((i + 1)), n, seg, camel, None, acc)
            }
        } else {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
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
/// (the keyword map built by xar-build-mangle carries "qm: <lowercase name>"). Any other name containing `/`
/// (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized like every other special char,
/// never turned into `a.b` / `a::b`. Without a mangling table (plain keyword map) the legacy rule applies.
pub fn xar_qual_prefix_ok(pfx: Val, kw: Val) -> Val {
    ((!kw.contains_key("qm-on")) || kw.contains_key(concat("qm: ", string_downcase(pfx))))
}

/// Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
/// Lisp names.
pub fn xar_sanitize_ident_base(raw: Val, lang: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let n = raw.len();
        let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/") || (bytes_find_byte(raw, 0, 47) < 0)) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n) && al_truthy(xar_qual_prefix_ok((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sep = (if (lang == "rust") { "::" } else { "." });
            concat(xar_fmt_mod_path(pfx, lang, kw), sep, xar_sanitize_ident(mem, lang, kw))
        } else {
            let camel = xar_is_camel(lang);
            let base = xar_san_loop(raw, 0, n, 0, camel, None, None);
            xar_fix_ident_head(base, kw)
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

/// Check whether an inline module defines a given value/function/accessor symbol.
pub fn xar_mod_has_def_p(mlow: Val, syml: Val, stbl: Val) -> Val {
    (if (!stbl.is_none()) { (if (!mlow.is_none()) { {
    let md = stbl.get(concat("__mod_defs_", mlow));
    ((!md.is_none()) && md.contains_key(syml))
} } else { None }) } else { None })
}

/// Check whether an inline module declares a given struct or algebraic data type.
pub fn xar_mod_has_type_p(mlow: Val, syml: Val, stbl: Val) -> Val {
    ((!stbl.is_none()) && ((!mlow.is_none()) && (stbl.contains_key(concat("__type_", mlow, "/", syml)) || (stbl.contains_key(concat("__adt_", mlow, "/", syml)) || stbl.contains_key(concat(mlow, "/", syml))))))
}

/// Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
/// bare member name.
pub fn xar_resolve_mod_sym(raw: Val, is_type: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        (None, None)
    } else {
        let n = raw.len();
        let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = xar_env_aliases(env);
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            if al_truthy(xar_inline_mod_p(tm, stbl)) {
                (tm, mem)
            } else {
                (None, None)
            }
        } else {
            let low = string_downcase(raw);
            let cm = xar_env_curmod(env);
            let hit_cm = (if al_truthy(is_type) { xar_mod_has_type_p(cm, low, stbl) } else { xar_mod_has_def_p(cm, low, stbl) });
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

/// Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
/// types in Py/JS and honoring module-local declaration casing in TS/Rust.
pub fn xar_lookup_pascal_in(raw: Val, env: Val, stbl: Val, kw: Val, lang: Val) -> Val {
    if al_truthy(xar_str_eq2(lang, "py", "js")) {
        let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
        if (!tmod.is_none()) {
            let qlow = concat(tmod, "/", string_downcase(mem));
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qlow)) });
            let mbase = (if hit.is_none() { xar_pascal_loop(mem, 0, mem.len(), true, None) } else { hit });
            xar_fix_ident_head(concat(xar_mod_pascal_pfx(tmod, kw), "__", mbase), kw)
        } else {
            xar_lookup_pascal(raw, stbl, kw)
        }
    } else {
        let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
        let sl = xar_last_slash_loop(raw, 0, raw.len(), -1);
        let hit_cm = (if ((!cm.is_none()) && (sl < 0) && (!stbl.is_none())) { stbl.get(concat("__pascal_", cm, "/", string_downcase(raw))) } else { None });
        if (!hit_cm.is_none()) {
            xar_fix_ident_head(hit_cm, kw)
        } else {
            xar_lookup_pascal(raw, stbl, kw)
        }
    }
}

/// Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
/// `mod/Type` paths.
pub fn xar_lookup_pascal(raw: Val, stbl: Val, kw: Val) -> Val {
    let n = raw.len();
    let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
    if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
        let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let lang = xar_kw_lang_from_map(kw);
        let sep = (if (lang == "rust") { "::" } else { "." });
        let low = string_downcase(raw);
        let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
        let mbase = (if hit.is_none() { xar_pascal_loop(mem, 0, mem.len(), true, None) } else { hit });
        concat(xar_fmt_mod_path(pfx, lang, kw), sep, xar_fix_ident_head(mbase, kw))
    } else {
        let low = string_downcase(raw);
        let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
        let base = (if hit.is_none() { xar_pascal_loop(raw, 0, raw.len(), true, None) } else { hit });
        xar_fix_ident_head(base, kw)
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
    vec![xar_env_rmap(env), used, xar_env_kw(env), xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]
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
    let need_fresh = al_or((if al_truthy(al_or(xar_is_camel(lang), || dedup_always)) { used.contains_key(base) } else { None }), || al_or((if al_truthy(dedup_always) { used.contains_key(base) } else { None }), || kw.contains_key(concat("int: ", base))));
    let chosen = (if al_truthy(need_fresh) { xar_env_fresh_loop(base, 2, used, kw) } else { base });
    let nrmap = map_put(rmap, raw, chosen);
    let nused = map_put(used, chosen, true);
    (chosen, vec![nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])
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

/// Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS),
/// then base sanitization.
pub fn xar_env_lookup_in(raw: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let hit = xar_env_rmap(env).get(raw);
    if al_truthy(hit) {
        hit
    } else if al_truthy(xar_str_eq2(lang, "py", "js")) {
        let (tmod, mem) = xar_resolve_mod_sym(raw, None, env, stbl);
        if (!tmod.is_none()) {
            let kw = xar_env_kw(env);
            xar_fix_ident_head(concat(xar_mod_flat_pfx(tmod, lang, kw), "__", xar_sanitize_ident(mem, lang, kw)), kw)
        } else {
            xar_sanitize_ident(raw, lang, xar_env_kw(env))
        }
    } else {
        xar_sanitize_ident(raw, lang, xar_env_kw(env))
    }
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

/// Depth-first worklist walk collecting every unique symbol in first-occurrence order for
/// deterministic injective mangling.
pub fn xar_collect_syms_loop(stk: Val, seen: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else {
        let x = head(stk);
        let rest = tail(stk);
        if x.is_none() {
            xar_collect_syms_loop(rest, seen, acc)
        } else if al_eq(x, true) {
            xar_collect_syms_loop(rest, seen, acc)
        } else if symbolp(x) {
            let nm = x.to_string();
            if seen.contains_key(nm) {
                xar_collect_syms_loop(rest, seen, acc)
            } else {
                xar_collect_syms_loop(rest, map_put(seen, nm, true), cons(nm, acc))
            }
        } else if pairp(x) {
            xar_collect_syms_loop(cons(head(x), cons(tail(x), rest)), seen, acc)
        } else if vecp(x) {
            xar_collect_syms_loop(xar_append_fast(xar_vec_to_list(x), rest), seen, acc)
        } else {
            xar_collect_syms_loop(rest, seen, acc)
        }
    }
}

/// Precompute the set of all base-sanitized identifiers so fresh `_N` suffixes never collide with
/// another symbol's base.
pub fn xar_mangle_bases(names: XarStrList, lang: String, kw: HashMap<Val, Val>, acc: XarStrSet) -> XarStrSet {
    if names.is_none() {
        acc
    } else {
        xar_mangle_bases(tail(names), lang, kw, map_put(acc, xar_sanitize_ident_base(head(names), lang, kw), true))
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

/// Legacy first-occurrence injective mangling pass assigning `_2`/`_3` overrides for colliding
/// sanitized names.
pub fn xar_mangle_assign(names: XarStrList, lang: String, kw: HashMap<Val, Val>, bases: XarStrSet, taken: HashMap<Val, Val>, ov: XarStrMap) -> Val {
    if names.is_none() {
        (taken, ov)
    } else {
        let raw = head(names);
        let b = xar_sanitize_ident_base(raw, lang, kw);
        if ((raw == "_") || (!taken.contains_key(b))) {
            xar_mangle_assign(tail(names), lang, kw, bases, map_put(taken, b, raw), ov)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_mangle_assign(tail(names), lang, kw, bases, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand))
        }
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
    xar_list_to_set(vec!["sym", "cons", "head", "tail", "concat", "apply", "isStruct", "raise_err", "catch_return", "return_val", "string_to_symbol", "map_put", "map_del", "force", "par_let", "parLet", "print", "str", "int", "list", "sum", "max", "min", "abs", "len", "isinstance", "float", "bool", "range", "dict", "set", "tuple", "String", "Number", "BigInt", "Math", "Array", "Map", "Error", "Object", "TextEncoder", "TextDecoder", "Float32Array", "Float64Array", "Int32Array", "Uint8Array", "Infinity", "NaN", "undefined", "vec", "Vec", "Some", "None", "Ok", "Err", "Box", "Val", "Option", "Result", "String", "f64", "i64"])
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
        } else if ((al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def-")) || al_eq(head(f), sym("defun-local"))) && pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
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
            xar_qual_mods_loop(rest, (if (al_truthy(has_al) && symbolp(alias)) { map_put(a1, concat("qm: ", string_downcase(alias.to_string())), true) } else { a1 }))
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

/// Build the per-target keyword + injective-mangling table (`qm:`, `int:`, `mg:`, `out:`) for an
/// entire parsed program.
pub fn xar_build_mangle(forms: Val, lang: String) -> HashMap<Val, Val> {
    let kw00 = map_put(xar_kw_map(lang), "qm-on", true);
    let kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new()));
    let names = xar_collect_syms_loop(vec![forms], HashMap::new(), None);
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
    ((k.len() > 9) && ((&k[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__pascal_"))
}

/// Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key.
pub fn xar_pascal_ulow(k: String) -> String {
    let low = (&k[9..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
    let sl = xar_last_slash_loop(low, 0, low.len(), -1);
    if ((sl >= 0) && (al_wrap((sl + 1)) < low.len())) {
        (&low[al_wrap((sl + 1))..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        low
    }
}

/// Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
/// collisions.
pub fn xar_pascal_collect(ks: XarStrList, stbl: HashMap<Val, Val>, bases: HashMap<Val, Val>, order: XarStrList) -> Val {
    if ks.is_none() {
        (bases, reverse(order))
    } else {
        let k = head(ks);
        if (al_truthy(xar_pascal_key_p(k)) && (!(bases.contains_key(concat("low: ", xar_pascal_ulow(k)))))) {
            xar_pascal_collect(tail(ks), stbl, map_put(map_put(bases, concat("low: ", xar_pascal_ulow(k)), stbl.get(k)), concat("all: ", stbl.get(k)), true), cons(xar_pascal_ulow(k), order))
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
        let hit = (if al_truthy(xar_pascal_key_p(k)) { final_.get(xar_pascal_ulow(k)) } else { None });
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

/// Strip a leading `!` from a unique type symbol or parameterized unique container to recover its underlying base type.
pub fn xar_ty_unique_base(ty: Val) -> Val {
    if (!al_truthy(xar_ty_is_unique_p(ty))) {
        ty
    } else if symbolp(ty) {
        let s = ty.to_string();
        string_to_symbol((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (pairp(ty) && symbolp(head(ty))) {
        let s = head(ty).to_string();
        cons(string_to_symbol((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), tail(ty))
    } else {
        ty
    }
}

/// Extract lowercased generic type parameter names from a parameterized type header.
pub fn xar_tparam_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_tparam_strs(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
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
    (if al_truthy(xar_proper_list_p(xs)) { xar_all_p(xs, (|x| {
    symbolp(x)
})) } else { None })
}

/// Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)` symbol list.
pub fn xar_fn_hdr_p(hdr: Val) -> Val {
    (if symbolp(hdr) { true } else { (if pairp(hdr) { (if al_truthy(xar_proper_list_p(hdr)) { (if symbolp(head(hdr)) { (if (!head(hdr).is_none()) { (if (!(al_eq(head(hdr), true))) { xar_all_syms_p(tail(hdr)) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) })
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

/// Convert a declaration's generic type parameters into collision-free target identifiers and a scoped lookup map.
pub fn xar_disambig_tparams(tps: Val, kw: Val, is_go: Val) -> Val {
    if tps.is_none() {
        (None, None)
    } else {
        xar_disambig_tparams_loop(tps, kw, is_go, HashMap::new(), None, HashMap::new())
    }
}

/// Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
/// sigil).
pub fn xar_known_prim_type_p(nm0: Val) -> Val {
    let (_ub, nm) = xar_strip_bang(nm0);
    ((nm == "i64") || ((nm == "int") || ((nm == "fixnum") || ((nm == "f64") || ((nm == "float") || ((nm == "bool") || ((nm == "boolean") || ((nm == "str") || ((nm == "string") || ((nm == "sym") || ((nm == "symbol") || ((nm == "slice") || ((nm == "f64-vec") || ((nm == "i64-vec") || ((nm == "f32-vec") || ((nm == "i32-vec") || ((nm == "u8-vec") || ((nm == "vec") || ((nm == "vector") || ((nm == "pvec") || ((nm == "map") || ((nm == "pid") || ((nm == "any") || ((nm == "val") || ((nm == "list") || ((nm == "pair") || ((nm == "fn") || ((nm == "function") || ((nm == "values") || (nm == "struct"))))))))))))))))))))))))))))))
}

/// Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
pub fn xar_all_tparams_has_p(nm: Val, stbl: Val) -> Val {
    (if (!stbl.is_none()) { {
    let atp = stbl.get("__all_tparams");
    ((!atp.is_none()) && atp.contains_key(nm))
} } else { None })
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
            let hit_cm = (if mod_ctx.is_none() { None } else { {
    let cm = mod_ctx.get("__curmod");
    if cm.is_none() {
        None
    } else {
        stbl.get(concat("__type_tparams_", cm, "/", hn))
    }
} });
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
            (stbl.contains_key(concat("__type_", tm, "/", mem)) && (stbl.get(concat("__type_tparams_", tm, "/", mem))).is_none())
        } else {
            let hit_cm = (if mod_ctx.is_none() { None } else { {
    let cm = mod_ctx.get("__curmod");
    ((!cm.is_none()) && (stbl.contains_key(concat("__type_", cm, "/", nm)) && (stbl.get(concat("__type_tparams_", cm, "/", nm))).is_none()))
} });
            if al_truthy(hit_cm) {
                true
            } else {
                let uq = (if mod_ctx.is_none() { None } else { mod_ctx.get(concat("__uq_", nm)) });
                if ((!uq.is_none()) && stbl.contains_key(concat("__type_", uq, "/", nm)) && (stbl.get(concat("__type_tparams_", uq, "/", nm))).is_none()) {
                    true
                } else {
                    ((stbl.contains_key(nm) || stbl.contains_key(concat("__type_", nm))) && (stbl.get(concat("__type_tparams_", nm))).is_none())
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
            al_or(xar_known_prim_type_p(nm), || (if ((!tpset.is_none()) && tpset.contains_key(nm)) { true } else { xar_all_tparams_has_p(nm, stbl) }))
        } else {
            al_or(xar_known_prim_type_p(nm), || (if ((!tpset.is_none()) && tpset.contains_key(nm)) { true } else { al_or(xar_all_tparams_has_p(nm, stbl), || xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx)) }))
        }
    } else if (pairp(ty) && al_truthy(xar_proper_list_p(ty)) && symbolp(head(ty)) && (!head(ty).is_none()) && (!(al_eq(head(ty), true)))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let n = xar_proper_list_len(args);
        if (al_truthy(isb) && (hn == "vec")) {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if (al_truthy(isb) && (hn == "map")) {
            (if (n == 2) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(isb) {
            None
        } else if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "map", "pair")) {
            (if (n == 2) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None })
        } else if (hn == "values") {
            xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx)
        } else if (hn == "struct") {
            (if (n == 1) { xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            (if (n == 2) { (if al_truthy(xar_proper_list_p(head(args))) { (if al_truthy(xar_is_type_expr_list_ctx_p(head(args), stbl, tpset, mod_ctx)) { xar_is_type_expr_ctx_p(head(tail(args)), stbl, tpset, mod_ctx) } else { None }) } else { None }) } else { None })
        } else {
            let tps = xar_resolve_type_tparams(string_downcase(head(ty).to_string()), stbl, mod_ctx);
            (if (!tps.is_none()) { (if (n == xar_proper_list_len(tps)) { xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) } else { None }) } else { None })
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

/// Translate an Alien type expression (primitives, typed arrays, containers, `values`, `fn`,
/// user/generic types) into Python, TS, or Rust syntax.
pub fn xar_render_type_in(ty: Val, lang: Val, kw: Val, env: Val, stbl: Val) -> Val {
    let is_js = xar_str_eq2(lang, "js", "ts");
    if symbolp(ty) {
        let (isb, nm0) = xar_strip_bang(string_downcase(ty.to_string()));
        let nm = nm0;
        let raw_sym = (if al_truthy(isb) { (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { ty.to_string() });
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
        } else if env.is_none() {
            xar_lookup_pascal(raw_sym, stbl, kw)
        } else {
            xar_lookup_pascal_in(raw_sym, env, stbl, kw, lang)
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let stbl_sub = xar_stbl_rust_dyn(stbl, lang);
        if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let elem = (if pairp(args) { xar_render_type_in(head(args), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            xar_lang_case(lang, concat("list[", elem, "]"), (if (al_truthy(xar_str_contains_p(elem, "=>")) || ((elem.len() >= 9) && ((&elem[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "readonly "))) { concat("readonly (", elem, ")[]") } else { concat("readonly ", elem, "[]") }), concat("Vec<", elem, ">"))
        } else if (hn == "map") {
            let kt = (if pairp(args) { xar_render_type_in(head(args), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            let vt = (if (pairp(args) && pairp(tail(args))) { xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            xar_lang_case(lang, concat("dict[", kt, ", ", vt, "]"), concat("ReadonlyMap<", kt, ", ", vt, ">"), concat("HashMap<", kt, ", ", vt, ">"))
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_render_type_in(head(args), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            let bt = (if (pairp(args) && pairp(tail(args))) { xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            xar_lang_case(lang, concat("tuple[", at, ", ", bt, "]"), concat("[", at, ", ", bt, "]"), concat("(", at, ", ", bt, ")"))
        } else if (hn == "values") {
            let ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None);
            xar_lang_case(lang, (if ts.is_none() { "tuple[()]" } else { concat("tuple[", string_join(ts, ", "), "]") }), concat("[", string_join(ts, ", "), "]"), concat("(", string_join(ts, ", "), ")"))
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let ps = (if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) { xar_render_type_list_in(head(args), lang, kw, env, stbl_sub, None) } else { None });
            let rt = (if (pairp(args) && pairp(tail(args))) { xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) } else { xar_render_type_in(sym("any"), lang, kw, env, stbl_sub) });
            let rs_dyn = ((lang == "rust") && ((!stbl.is_none()) && stbl.contains_key("__rust_dyn_fn")));
            xar_lang_case(lang, concat("Callable[[", string_join(ps, ", "), "], ", rt, "]"), concat("((", xar_ts_fn_args_loop(ps, 0, None), ") => ", rt, ")"), (if al_truthy(rs_dyn) { concat("Box<dyn Fn(", string_join(ps, ", "), ") -> ", rt, ">") } else { concat("impl Fn(", string_join(ps, ", "), ") -> ", rt) }))
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_render_type_in(head(args), lang, kw, env, stbl)
            } else {
                xar_render_type_in(sym("any"), lang, kw, env, stbl)
            }
        } else {
            let cname = (if env.is_none() { xar_lookup_pascal(head(ty).to_string(), stbl, kw) } else { xar_lookup_pascal_in(head(ty).to_string(), env, stbl, kw, lang) });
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

/// Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
/// Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
/// typed field `(x i64)` from a field list.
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
            if (symbolp(head(f0)) && pairp(tail(f0)) && tail(tail(f0)).is_none() && al_truthy(xar_is_type_expr_ctx_p(head(tail(f0)), stbl, tpset, mod_ctx))) {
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

/// Extract normalized struct field specs by deriving the type-parameter set directly from the struct
/// header.
pub fn xar_struct_fields(form: Val, stbl: Val) -> Val {
    let (_sym, _raw, tps) = xar_split_type_hdr(head(tail(form)));
    xar_struct_fields_with(form, stbl, xar_tparam_strs_to_set(tps, HashMap::new()))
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

/// Recognize the ten static capability names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
/// `jit`, `try`, `dyn`).
pub fn xar_cap_name_valid_p(low: Val) -> Val {
    ((low == "io") || ((low == "fs-ro") || ((low == "fs-rw") || ((low == "fs") || ((low == "net") || ((low == "exec") || ((low == "actors") || ((low == "jit") || ((low == "try") || (low == "dyn"))))))))))
}

/// Validate a single `!cap` capability annotation symbol.
pub fn xar_cap_sym_valid_p(x: Val) -> Val {
    (if symbolp(x) { {
    let s = x.to_string();
    (if (s.len() > 1) { (if (al_at(s, 0) == 33) { xar_cap_name_valid_p(string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) } else { None }) } else { None })
} } else { None })
}

/// Validate that every element of a capability list `(!io !fs ...)` is a valid capability symbol.
pub fn xar_cap_list_valid_p(xs: Val) -> bool {
    (if al_truthy(xar_proper_list_p(xs)) { xar_all_p(xs, xar_cap_sym_valid_p) } else { None })
}

/// Check whether a form is a valid capability spec (either a single `!cap` or a proper list of `!cap`
/// symbols).
pub fn xar_cap_spec_valid_p(c0: Val) -> Val {
    al_or(xar_cap_sym_valid_p(c0), || (if pairp(c0) { (if al_truthy(xar_proper_list_p(c0)) { (if pairp(c0) { xar_cap_list_valid_p(c0) } else { None }) } else { None }) } else { None }))
}

/// Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
/// followed by a body.
pub fn xar_split_defun_cap(rest: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let c0 = head(rest);
        if al_truthy(xar_cap_spec_valid_p(c0)) {
            (true, c0, tail(rest))
        } else {
            (None, None, rest)
        }
    } else {
        (None, None, rest)
    }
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
    if (pairp(rawret) && al_truthy(xar_proper_list_p(rawret)) && pairp(tail(rawret)) && tail(tail(rawret)).is_none()) {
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
    if (pairp(rest) && symbolp(head(rest)) && al_eq(head(rest), sym("->")) && pairp(tail(rest)) && pairp(tail(tail(rest)))) {
        (true, head(tail(rest)), tail(tail(rest)))
    } else {
        (None, None, (if rest.is_none() { vec![None] } else { rest }))
    }
}

/// Parse a function header's optional return type, capability spec, contract clauses
/// (`requires`/`ensures`/`decreases`), and body.
pub fn xar_split_defun_parts_ex(rest: Val) -> Val {
    let (has_ret, ret_ty, after_ret) = xar_split_defun_body(rest);
    let (has_cap, cap_spec, rem) = xar_split_defun_cap(after_ret);
    let (reqs, ens, decs, body) = xar_split_contracts_loop(rem, None, None, None);
    (has_ret, ret_ty, has_cap, cap_spec, reqs, ens, decs, body)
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
    ((hn == "mmap-file") || ((hn == "unix-listen") || ((hn == "unix-accept") || ((hn == "unix-connect") || ((hn == "unix-read-line") || ((hn == "unix-write") || ((hn == "unix-close") || ((hn == "proc-spawn") || ((hn == "proc-write") || ((hn == "proc-read-line") || (hn == "proc-wait")))))))))))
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
                    let njt = (if ((hn == "xa-jit-call") || (hn == "xa-jit-sandbox") || (hn == "xa-jit-sandbox-stats") || (hn == "xa-jit-sandbox-isolated")) { al_wrap((jt + 1)) } else { jt });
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
        let is_self = (if al_truthy(has_ty) { ((symbolp(ty) && (string_downcase(ty.to_string()) == tlow)) || (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == tlow)))) } else { None });
        xar_data_self_flags(tail(fields), tlow, cons(is_self, acc))
    }
}

/// Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
/// variant names before reader case-folding.
pub fn xar_scan_decl_cases_loop(src: Val, idx: Val, n: Val, depth: Val, kind: Val, inmod: Val, quoted: Val, cases: Val) -> Val {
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
            let sr = xar_scan_str_fast(src, al_wrap((p + 1)), n);
            if head(sr).is_none() {
                cases
            } else {
                let nkind = (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { kind });
                xar_scan_decl_cases_loop(src, head(tail(sr)), n, depth, nkind, inmod, None, cases)
            }
        } else if ((cc == 35) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 40)) {
            let nkind = (if (depth == 0) { 0 } else { (if ((depth == d_top) && (kind == 4)) { 6 } else { (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { kind }) }) });
            xar_scan_decl_cases_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
        } else if (cc == 40) {
            let nkind = (if (depth == 0) { (if al_truthy(quoted) { 0 } else { 1 }) } else { (if ((depth == 1) && (kind == 11)) { 1 } else { (if ((depth == d_top) && (kind == 2)) { 7 } else { (if ((depth == d_top) && (kind == 3)) { 8 } else { (if ((depth == d_top) && (kind == 4)) { 5 } else { (if ((depth == d_top) && ((kind == 1) || (kind == 2) || (kind == 3))) { 0 } else { (if ((depth == d_hdr) && (kind == 5)) { 6 } else { kind }) }) }) }) }) }) });
            xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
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
            let tok = (&src[p..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let low = string_downcase(tok);
            if ((depth == d_top) && (kind == 1)) {
                let nk = (if (low == "data") { 2 } else { (if ((low == "struct") || (low == "defstruct") || (low == "type")) { 3 } else { (if ((depth == 1) && (low == "module")) { 10 } else { 0 }) }) });
                xar_scan_decl_cases_loop(src, end, n, depth, nk, inmod, None, cases)
            } else if ((depth == 1) && (kind == 10)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 11, true, None, cases)
            } else if ((depth == d_top) && (kind == 2)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, map_put(cases, low, tok))
            } else if ((depth == d_top) && (kind == 3)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 0, inmod, None, map_put(cases, low, tok))
            } else if ((depth == d_hdr) && (kind == 7)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 9, inmod, None, map_put(cases, low, tok))
            } else if ((depth == d_hdr) && (kind == 8)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 0, inmod, None, map_put(cases, low, tok))
            } else if ((depth == d_top) && (kind == 4)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, map_put(cases, low, tok))
            } else if ((depth == d_hdr) && (kind == 5)) {
                xar_scan_decl_cases_loop(src, end, n, depth, 6, inmod, None, map_put(cases, low, tok))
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
    let (p, pend) = (if al_truthy(collect_p) { xar_doc_skip_ws(src, idx, n, at_bol, pending) } else { (xar_skip_ws(src, idx, n), None) });
    if (p >= n) {
        docmap
    } else {
        let cc = al_at(src, p);
        if ((cc == 39) || (cc == 96) || (cc == 44)) {
            let step = (if ((cc == 44) && (al_wrap((p + 1)) < n) && (al_at(src, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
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
            let nmod = (if (depth == 0) { 0 } else { (if ((depth == 1) && ((mod_st == 1) || (mod_st == 2))) { 0 } else { mod_st }) });
            xar_scan_docblocks_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
        } else if (cc == 40) {
            if (depth == 0) {
                let dm2 = (if al_truthy(quoted) { docmap } else { xar_doc_put(docmap, concat("t:", top_idx.to_string()), pend) });
                let nmod = (if al_truthy(quoted) { 0 } else { 1 });
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, nmod, top_idx, 0, None, None, None, dm2)
            } else if ((depth == 1) && (mod_st == 3)) {
                let dm2 = (if al_truthy(quoted) { docmap } else { xar_doc_put(docmap, concat("m:", top_idx.to_string(), ":", sub_idx.to_string()), pend) });
                xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 2, 3, top_idx, sub_idx, None, None, None, dm2)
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
                let nmod = (if ((low == "module") || (tok == "|module|")) { 2 } else { 0 });
                xar_scan_docblocks_loop(src, end, n, 1, nmod, top_idx, 0, None, None, None, docmap)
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

/// Record declared generic type parameters (and their disambiguated Python TypeVar names) in the symbol table.
pub fn xar_add_tparams_map(tps: Val, stbl: Val) -> Val {
    if tps.is_none() {
        stbl
    } else {
        let (tvars, _tpm) = xar_disambig_tparams(tps, xar_kw_py(), None);
        let old = stbl.get("__all_tparams");
        let m0 = (if old.is_none() { HashMap::new() } else { old });
        let m1 = xar_tparam_strs_to_set(tps, m0);
        let oldv = stbl.get("__all_tvar_names");
        let v0 = (if oldv.is_none() { HashMap::new() } else { oldv });
        let v1 = xar_tparam_strs_to_set(tvars, v0);
        map_put(map_put(map_put(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true)
    }
}

/// Register a list of value/function symbols as members defined inside an inline module.
pub fn xar_mod_add_defs_list(mdefs: Val, names: Val) -> Val {
    if names.is_none() {
        mdefs
    } else {
        xar_mod_add_defs_list(map_put(mdefs, string_downcase(head(names).to_string()), true), tail(names))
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
            let st0 = map_put(map_put(map_put(map_put(stbl, key, None), concat("__adt_", key), tlow), concat("__adt_self_", key), None), concat("__pascal_", key), pbase);
            xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        } else if (pairp(v) && symbolp(head(v))) {
            let vraw = head(v).to_string();
            let vlow = string_downcase(vraw);
            let pbase = xar_pascal_base_for(vraw, cases);
            let fnames = xar_field_names_loop(tail(v), None);
            let sflags = xar_data_self_flags(tail(v), tlow, None);
            let key = (if mod_pfx.is_none() { vlow } else { concat(mod_pfx, "/", vlow) });
            let st0 = map_put(map_put(map_put(map_put(stbl, key, fnames), concat("__adt_", key), tlow), concat("__adt_self_", key), sflags), concat("__pascal_", key), pbase);
            xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        } else {
            xar_prescan_data_variants(tlow, tail(variants), stbl, cases, mod_pfx)
        }
    }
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
                let s0 = map_put(stbl, concat("__inline_mod_", mpfx), true);
                let s1 = xar_prescan_type_hdrs_loop(tail(tail(f)), s0, cases, mpfx);
                xar_prescan_type_hdrs_loop(rem, s1, cases, mod_pfx)
            } else if ((hn == "export") && (!mod_pfx.is_none())) {
                xar_prescan_type_hdrs_loop(rem, xar_prescan_mod_exps(tail(f), stbl, mod_pfx), cases, mod_pfx)
            } else if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                xar_prescan_type_hdrs_loop(rem, xar_mod_put_def(stbl, mod_pfx, string_downcase(fraw)), cases, mod_pfx)
            } else if ((hn == "type") && pairp(tail(f)) && pairp(tail(tail(f))) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let tlow = string_downcase(traw);
                let tpbase = xar_pascal_base_for(traw, cases);
                let key = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
                let st0 = map_put(map_put(map_put(stbl, concat("__type_", key), true), concat("__pascal_", key), tpbase), "__has_type_alias", true);
                let st1 = (if tps.is_none() { st0 } else { map_put(st0, concat("__type_tparams_", key), tps) });
                let st2 = xar_mod_put_def(st1, mod_pfx, tlow);
                xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) && pairp(tail(f)) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_ssym, sname, tps) = xar_split_type_hdr(head(tail(f)));
                let slow = string_downcase(sname);
                let pbase = xar_pascal_base_for(sname, cases);
                let key = (if mod_pfx.is_none() { slow } else { concat(mod_pfx, "/", slow) });
                let st0 = map_put(map_put(stbl, concat("__type_", key), true), concat("__pascal_", key), pbase);
                let st1 = (if tps.is_none() { st0 } else { xar_add_tparams_map(tps, map_put(st0, concat("__type_tparams_", key), tps)) });
                let st2 = xar_mod_put_def(xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, slow), mod_pfx, concat("make-", slow)), mod_pfx, concat(slow, "-p"));
                xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            } else if ((hn == "data") && pairp(tail(f)) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let tlow = string_downcase(traw);
                let tpbase = xar_pascal_base_for(traw, cases);
                let dtag = xar_data_pick_dtag(tail(tail(f)));
                let key = (if mod_pfx.is_none() { tlow } else { concat(mod_pfx, "/", tlow) });
                let st0 = map_put(map_put(map_put(stbl, concat("__type_", key), true), concat("__adt_dtag_", key), dtag), concat("__pascal_", key), tpbase);
                let st1 = (if tps.is_none() { st0 } else { xar_add_tparams_map(tps, map_put(st0, concat("__type_tparams_", key), tps)) });
                let st2 = xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, tlow), mod_pfx, concat(tlow, "-p"));
                let md0 = (if mod_pfx.is_none() { HashMap::new() } else { al_map_get_or(st2, concat("__mod_defs_", mod_pfx), HashMap::new()) });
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
            } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) && pairp(tail(f)) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_ssym, sname, tps) = xar_split_type_hdr(head(tail(f)));
                let slow = string_downcase(sname);
                let tpset = xar_tparam_strs_to_set(tps, HashMap::new());
                let fields = xar_struct_fields_ctx(f, stbl, tpset, mod_ctx);
                let fnames = xar_field_names_loop(fields, None);
                let st0 = (if mod_pfx.is_none() { map_put(map_put(stbl, sname, fnames), slow, fnames) } else { {
    let qlow = concat(mod_pfx, "/", slow);
    let md0 = al_map_get_or(stbl, concat("__mod_defs_", mod_pfx), HashMap::new());
    map_put(map_put(map_put(stbl, concat(mod_pfx, "/", sname), fnames), qlow, fnames), concat("__mod_defs_", mod_pfx), xar_mod_add_struct_def_names(md0, slow, fnames))
} });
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
                    xar_prescan_top_loop_mod(rem, al_at(mres, 0), al_at(mres, 1), al_at(mres, 2), al_at(mres, 3), al_at(mres, 4), al_at(mres, 5), al_at(mres, 6), al_at(mres, 8), al_at(mres, 7), cases, mod_ctx, mod_pfx)
                } else if (hn == "import") {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
                } else if (hn == "export") {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                } else if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                    let tps = (if (pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) { {
    let (_fs, _fr, ts) = xar_split_fn_hdr(head(tail(f)));
    ts
} } else { None });
                    let tpset = (if tps.is_none() { None } else { xar_tparam_strs_to_set(tps, HashMap::new()) });
                    let rest = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { tail(tail(tail(f))) } else { None });
                    let ppreds = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { xar_prescan_param_preds(head(tail(tail(f))), None) } else { None });
                    let (hr, rty, hc, _cs, reqs, ens, decs, body) = xar_split_defun_parts_ex(rest);
                    let (_rbase, hrp, rpred) = (if al_truthy(hr) { xar_split_ret_refinement_tp(rty, stbl, tpset, mod_ctx) } else { (None, None, None) });
                    let e0 = xar_push_list_rev(ppreds, xar_push_list_rev(reqs, xar_push_list_rev(ens, xar_push_list_rev(decs, xar_push_list_rev(body, None)))));
                    let all_e = (if al_truthy(hrp) { cons(rpred, e0) } else { e0 });
                    let (nsx, njt, nsp, npm, nio) = xar_prescan_expr_loop(all_e, sx, jt, sp, pm, io);
                    xar_prescan_top_loop_mod(rem, al_wrap((df + 1)), st, (if al_truthy(hc) { al_wrap((ef + 1)) } else { ef }), nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
                } else if ((hn == "type") && pairp(tail(f)) && pairp(tail(tail(f)))) {
                    xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                } else if ((hn == "defstruct") || (hn == "struct") || (hn == "data")) {
                    if (pairp(tail(f)) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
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

/// Run the three-phase pre-scan (type headers, struct fields, effect/def counts) and return the
/// summary stats vector.
pub fn xar_prescan_top_loop(forms: Val, df: Val, st: Val, ef: Val, sx: Val, jt: Val, sp: Val, pm: Val, io: Val, stbl: Val, cases: Val) -> Val {
    let s1 = xar_prescan_type_hdrs_loop(forms, stbl, cases, None);
    let s1b = (if s1.contains_key("__has_adt") { s1 } else { map_put(s1, "__no_adt", true) });
    let s2 = xar_prescan_type_fields_loop(forms, s1b, HashMap::new(), None);
    xar_prescan_top_loop_mod(forms, df, st, ef, sx, jt, sp, pm, io, s2, cases, HashMap::new(), None)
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

/// Emit `T = TypeVar("T")` declarations for all generic type parameters used in a Python rendering.
pub fn xar_render_py_tvar_lines(ks: XarStrList, kw: HashMap<Val, Val>, acc: XarStrList) -> String {
    if ks.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let tv = xar_pascal_ident(head(ks), kw);
        xar_render_py_tvar_lines(tail(ks), kw, cons(concat(tv, " = TypeVar(\"", tv, "\")\n"), acc))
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
    let int_line = (if ((lang == "js") || (lang == "ts")) { concat(cmt, "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n", cmt, "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n") } else { "" });
    let py_dc = (if ((lang == "py") && (st > 0)) { "from __future__ import annotations\nfrom dataclasses import dataclass\n" } else { "" });
    let py_gen = (if ((lang == "py") && al_truthy(has_gen)) { {
    let atv = stbl.get("__all_tvar_names");
    let vs = (if atv.is_none() { None } else { map_keys(atv) });
    concat((if (st > 0) { "" } else { "from __future__ import annotations\n" }), "from typing import Generic, TypeVar\n", xar_render_py_tvar_names(vs, None))
} } else { "" });
    concat(head_2, eff_line, int_line, py_dc, py_gen)
}

/// Render Alien `nil` as `null` in JS/TS and `None` in Python/Rust.
pub fn xar_lit_nil(lang: Val) -> Val {
    if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        "null"
    } else {
        "None"
    }
}

/// Render Alien `t` as `True` in Python and `true` in JS/TS/Rust.
pub fn xar_lit_true(lang: Val) -> Val {
    if (lang == "py") {
        "True"
    } else {
        "true"
    }
}

/// Render boolean false as `False` in Python and `false` in JS/TS/Rust.
pub fn xar_lit_false(lang: Val) -> Val {
    if (lang == "py") {
        "False"
    } else {
        "false"
    }
}

/// Integer literal: exact in every target.  In JS/TS every Alien integer is a BigInt (`123n`) so arithmetic
/// never silently loses precision; beyond i64 (Rust) it is rendered as a bigint(...) call.
pub fn xar_render_int_lit(q: Val, lang: Val) -> Val {
    if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        concat(q.to_string(), "n")
    } else if (lang == "rust") {
        if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
            concat("bigint(\"", q.to_string(), "\")")
        } else {
            q.to_string()
        }
    } else {
        q.to_string()
    }
}

/// Identify Alien primitive heads guaranteed to yield booleans (`t`/`nil`) so `and`/`or` rendering can emit native boolean operators safely.
pub fn xar_bool_head_p(hn: Val) -> Val {
    let n = hn.len();
    if (n == 0) {
        None
    } else {
        match al_at(hn, 0) {
            60 => {
                ((hn == "<") || (hn == "<="))
            }
            62 => {
                ((hn == ">") || (hn == ">="))
            }
            61 => {
                (hn == "=")
            }
            102 => {
                ((hn == "fx<") || ((hn == "fx<=") || ((hn == "fx>") || ((hn == "fx>=") || ((hn == "fx=") || ((hn == "f64<") || ((hn == "f64>") || ((hn == "f64<=") || ((hn == "f64>=") || ((hn == "f64=") || ((hn == "f64p") || ((hn == "f64-vecp") || (hn == "f32-vecp")))))))))))))
            }
            101 => {
                ((hn == "eq") || (hn == "equal"))
            }
            110 => {
                ((hn == "null") || ((hn == "not") || (hn == "numberp")))
            }
            112 => {
                (hn == "pairp")
            }
            115 => {
                ((hn == "symbolp") || (hn == "stringp"))
            }
            118 => {
                (hn == "vecp")
            }
            109 => {
                ((hn == "mapp") || (hn == "map-has"))
            }
            104 => {
                (hn == "has")
            }
            105 => {
                ((hn == "i64-vecp") || (hn == "i32-vecp"))
            }
            117 => {
                (hn == "u8-vecp")
            }
            _ => {
                None
            }
        }
    }
}

/// True when EXPR statically yields t/nil only (so host truthiness is faithful).
pub fn xar_static_bool_p(expr: Val, env: Val) -> Val {
    if al_eq(expr, true) {
        true
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else {
        let hn = head(expr).to_string();
        if (!xar_env_rmap(env).get(hn).is_none()) {
            None
        } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
            (if al_truthy(xar_proper_list_p(tail(expr))) { xar_all_static_bool_p(tail(expr), env) } else { None })
        } else {
            xar_bool_head_p(hn)
        }
    }
}

/// Wrap a rendered expression in `al_truthy(...)` to enforce Alien truthiness (only `nil` is false;
/// `0`, `""`, `[]` are truthy).
pub fn xar_truthy_call(s: Val, lang: Val) -> Val {
    concat("al_truthy(", s, ")")
}

/// Negate a rendered boolean condition using Python `not` or JS/TS/Rust `!`.
pub fn xar_not_str(s: Val, lang: Val) -> Val {
    if (lang == "py") {
        concat("(not ", s, ")")
    } else {
        concat("(!", xar_wrap_recv(s), ")")
    }
}

/// Map logical `and`/`or` to `and`/`or` in Python and `&&`/`||` in JS/TS/Rust.
pub fn xar_cond_op(hn: Val, lang: Val) -> Val {
    if (hn == "and") {
        if (lang == "py") {
            "and"
        } else {
            "&&"
        }
    } else if (lang == "py") {
        "or"
    } else {
        "||"
    }
}

/// Render a list of operand expressions as host boolean conditions for short-circuit `and`/`or`.
pub fn xar_render_cond_list(xs: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_render_cond_list(tail(xs), env, stbl, lang, cons(xar_render_cond(head(xs), env, stbl, lang), acc))
    }
}

pub fn xar_cmp_head_p(hn: Val) -> Val {
    ((hn == "=") || ((hn == "fx=") || ((hn == "f64=") || ((hn == "<") || ((hn == "fx<") || ((hn == "f64<") || ((hn == "<=") || ((hn == "fx<=") || ((hn == "f64<=") || ((hn == ">") || ((hn == "fx>") || ((hn == "f64>") || ((hn == ">=") || ((hn == "fx>=") || (hn == "f64>=")))))))))))))))
}

pub fn xar_wrap_al_bool(s: Val, lang: Val) -> Val {
    if ((lang == "py") || al_truthy(xar_str_eq2(lang, "js", "ts"))) {
        concat("al_bool(", s, ")")
    } else {
        s
    }
}

pub fn xar_raw_bool_call_p(hn: Val, n: Val) -> Val {
    (if ((hn == "not") && (n == 1)) { true } else { (if ((hn == "null") && (n == 1)) { true } else { al_or((if al_truthy(xar_str_eq2(hn, "map-has", "has")) { (n == 2) } else { None }), || (if (((hn == "i64-vecp") || (hn == "f64-vecp") || (hn == "f32-vecp") || (hn == "i32-vecp") || (hn == "u8-vecp")) && (n == 1)) { true } else { (if al_truthy(xar_cmp_head_p(hn)) { (n >= 2) } else { None }) })) }) })
}

pub fn xar_py_num_eq_chain(vals: Val, acc: Val) -> Val {
    if (vals.is_none() || tail(vals).is_none()) {
        if acc.is_none() {
            "True"
        } else if tail(acc).is_none() {
            head(acc)
        } else {
            concat("(", string_join(reverse(acc), " and "), ")")
        }
    } else {
        xar_py_num_eq_chain(tail(vals), cons(concat("al_num_eq(", head(vals), ", ", head(tail(vals)), ")"), acc))
    }
}

/// Render host-boolean primitive calls without al_bool(...) wrapper (returns nil if not such a call).
/// Used directly in condition position (xar-render-cond) and wrapped with al_bool(...) in value position
/// for py/js/ts so predicates return True/None (py) or true/null (js/ts) instead of False/false.
pub fn xar_render_raw_bool_call(hn: Val, args: Val, n: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if ((hn == "not") && (n == 1)) {
        xar_not_str(xar_render_cond(head(args), env, stbl, lang), lang)
    } else if ((hn == "null") && (n == 1)) {
        let a0 = xar_render_expr(head(args), env, stbl, lang);
        if (lang == "py") {
            concat("(", a0, " is None)")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("(", a0, " === null)")
        } else {
            concat(xar_wrap_recv(a0), ".is_none()")
        }
    } else if (al_truthy(xar_str_eq2(hn, "map-has", "has")) && (n == 2)) {
        let m = xar_render_expr(head(args), env, stbl, lang);
        let k = xar_render_expr(head(tail(args)), env, stbl, lang);
        if (lang == "py") {
            concat("(", k, " in ", m, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat(xar_wrap_recv(m), ".has(", k, ")")
        } else {
            concat(xar_wrap_recv(m), ".contains_key(", k, ")")
        }
    } else if (((hn == "i64-vecp") || (hn == "f64-vecp") || (hn == "f32-vecp") || (hn == "i32-vecp") || (hn == "u8-vecp")) && (n == 1)) {
        let v = xar_render_expr(head(args), env, stbl, lang);
        let js_ctor = (if (hn == "f64-vecp") { "Float64Array" } else { (if (hn == "f32-vecp") { "Float32Array" } else { (if (hn == "i32-vecp") { "Int32Array" } else { (if (hn == "u8-vecp") { "Uint8Array" } else { None }) }) }) });
        if (lang == "py") {
            concat("isinstance(", v, ", list)")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            if js_ctor.is_none() {
                concat("Array.isArray(", v, ")")
            } else {
                concat("(", v, " instanceof ", js_ctor, ")")
            }
        } else {
            concat(xar_sanitize_ident(hn, "rust", xar_env_kw(env)), "(", v, ")")
        }
    } else if (((hn == "=") || (hn == "fx=") || (hn == "f64=")) && (n >= 2) && (lang == "py")) {
        xar_py_num_eq_chain(xar_render_expr_list(args, env, stbl, lang, None), None)
    } else if (al_truthy(xar_cmp_head_p(hn)) && (n >= 2)) {
        xar_render_infix_raw(hn, args, env, stbl, lang)
    } else {
        None
    }
}

/// Render EXPR as a host-language boolean condition with Alien truthiness.
pub fn xar_render_cond(expr: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(local)) && (hn == "not") && (n == 1)) {
        xar_not_str(xar_render_cond(head(args), env, stbl, lang), lang)
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n >= 2)) {
        concat("(", string_join(xar_render_cond_list(args, env, stbl, lang, None), concat(" ", xar_cond_op(hn, lang), " ")), ")")
    } else {
        let rb = (if ((!al_truthy(local)) && pairp(expr) && symbolp(head(expr))) { xar_render_raw_bool_call(hn, args, n, env, stbl, lang) } else { None });
        if (!rb.is_none()) {
            rb
        } else {
            let s = xar_render_expr(expr, env, stbl, lang);
            if al_truthy(xar_static_bool_p(expr, env)) {
                s
            } else {
                xar_truthy_call(s, lang)
            }
        }
    }
}

/// Return true for side-effect-free atomic expressions safe to duplicate in a conditional `or`
/// expression.
pub fn xar_atom_expr_p(e: Val) -> Val {
    (symbolp(e) || (numberp(e) || (f64p(e) || (stringp(e) || (e.is_none() || al_eq(e, true))))))
}

/// Check whether every operand of an `and`/`or` chain statically produces only `t`/`nil`.
pub fn xar_all_static_bool_p(xs: Val, env: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(xar_static_bool_p(head(xs), env)) {
        xar_all_static_bool_p(tail(xs), env)
    } else {
        None
    }
}

/// Lower value-position `and`/`or` into short-circuit ternaries or `al_or` thunks so the deciding
/// operand is returned without re-evaluation.
pub fn xar_andor_value_str(hn: Val, first: Val, rest_s: Val, first_s: Val, first_bool: Val, all_bool: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if al_truthy(all_bool) {
        concat("(", first_s, " ", xar_cond_op(hn, lang), " ", rest_s, ")")
    } else if (al_truthy(first_bool) && (hn == "and")) {
        let fc = xar_render_cond(first, env, stbl, lang);
        xar_lang_case(lang, concat("(", rest_s, " if ", fc, " else None)"), concat("(", fc, " ? ", rest_s, " : null)"), concat("(if ", fc, " { ", rest_s, " } else { None })"))
    } else if (al_truthy(first_bool) && (hn == "or")) {
        let fc = xar_render_cond(first, env, stbl, lang);
        xar_lang_case(lang, concat("(True if ", fc, " else ", rest_s, ")"), concat("(", fc, " ? true : ", rest_s, ")"), concat("(if ", fc, " { true } else { ", rest_s, " })"))
    } else if (hn == "and") {
        let c = xar_truthy_call(first_s, lang);
        xar_lang_case(lang, concat("(", rest_s, " if ", c, " else None)"), concat("(", c, " ? ", rest_s, " : null)"), concat("(if ", c, " { ", rest_s, " } else { None })"))
    } else if al_truthy(xar_atom_expr_p(first)) {
        let c = xar_truthy_call(first_s, lang);
        xar_lang_case(lang, concat("(", first_s, " if ", c, " else ", rest_s, ")"), concat("(", c, " ? ", first_s, " : ", rest_s, ")"), concat("(if ", c, " { ", first_s, " } else { ", rest_s, " })"))
    } else {
        xar_lang_case(lang, concat("al_or(", first_s, ", lambda: ", rest_s, ")"), concat("al_or(", first_s, ", () => ", rest_s, ")"), concat("al_or(", first_s, ", || ", rest_s, ")"))
    }
}

/// `and` / `or` in value position: Alien returns the deciding operand, nil is the only false.
pub fn xar_render_andor_tail(hn: Val, args: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let first = head(args);
    let rest = tail(args);
    if rest.is_none() {
        (xar_render_expr(first, env, stbl, lang), xar_static_bool_p(first, env))
    } else {
        let first_s = xar_render_expr(first, env, stbl, lang);
        let first_bool = xar_static_bool_p(first, env);
        let (rest_s, rest_bool) = xar_render_andor_tail(hn, rest, env, stbl, lang);
        let all_bool = (if al_truthy(first_bool) { rest_bool } else { None });
        (xar_andor_value_str(hn, first, rest_s, first_s, first_bool, all_bool, env, stbl, lang), all_bool)
    }
}

/// Render Alien `and`/`or` forms preserving short-circuiting and value-returning semantics for 0, 1, and multi-argument calls.
pub fn xar_render_andor(hn: Val, args: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if (hn == "and") {
            xar_lit_true(lang)
        } else {
            xar_lit_nil(lang)
        }
    } else if (n == 1) {
        xar_render_expr(head(args), env, stbl, lang)
    } else {
        let (s, _b) = xar_render_andor_tail(hn, args, env, stbl, lang);
        s
    }
}

/// Wrap a rendered integer expression to the 61-bit fixnum range.
pub fn xar_fx_wrap(s: Val) -> Val {
    concat("al_wrap(", s, ")")
}

/// Identify fixnum arithmetic/shift ops (`fx+`, `fx-`, `fx*`, `fx/`, `fxshl`) whose result must wrap
/// to signed 61-bit range.
pub fn xar_fx_wrap_op_p(hn: Val) -> Val {
    ((hn == "fx+") || ((hn == "fx-") || ((hn == "fx*") || ((hn == "fx/") || (hn == "fxshl")))))
}

/// Master list of `al_*` semantics helpers and `sym` whose calls trigger conditional prelude emission
/// and identifier reservation.
pub fn xar_helper_names() -> Val {
    vec!["al_truthy", "al_bool", "al_num_eq", "al_or", "al_eq", "al_equal", "al_at", "al_vec_ref", "al_map_get_or", "al_vec_get_or", "al_list_head_or", "al_div", "al_mod", "al_wrap", "al_len", "al_sub", "al_bytes", "al_int", "al_idx", "sym"]
}

/// Scan rendered output for `<helper>(` occurrences to emit only the prelude helpers actually
/// referenced.
pub fn xar_helpers_used_loop(hs: Val, body: Val, acc: Val) -> Val {
    if hs.is_none() {
        reverse(acc)
    } else {
        xar_helpers_used_loop(tail(hs), body, (if al_truthy(xar_str_contains_p(body, concat(head(hs), "("))) { cons(head(hs), acc) } else { acc }))
    }
}

/// Emit Python implementations of the referenced `al_*` and `sym` helpers preserving Alien truthiness,
/// byte strings, and 61-bit wrap.
pub fn xar_prelude_py(used: Val) -> Val {
    concat((if used.contains_key("sym") { concat("class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)\n", "    __slots__ = (\"name\",)\n", "    def __init__(self, name): self.name = name\n", "    def __repr__(self): return self.name\n", "_al_syms = {}\n", "def sym(s): return _al_syms.setdefault(s, _AlSym(s))\n") } else { "" }), (if used.contains_key("al_truthy") { "def al_truthy(x): return x is not None and x is not False  # only nil is false (0, \"\", [] are true)\n" } else { "" }), (if used.contains_key("al_bool") { "def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)\n" } else { "" }), (if used.contains_key("al_num_eq") { "def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)\n" } else { "" }), (if used.contains_key("al_or") { "def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand\n" } else { "" }), (if used.contains_key("al_eq") { concat("def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None\n", "    if a is b: return True\n", "    if (a is None or a is False) and (b is None or b is False): return True\n", "    return True if (type(a) is int and type(b) is int and a == b) else None\n") } else { "" }), (if used.contains_key("al_equal") { concat("def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None\n", "    if a is b: return True\n", "    if (a is None or a is False) and (b is None or b is False): return True\n", "    if type(a) is not type(b): return None\n", "    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None\n", "    if isinstance(a, dict):\n", "        if len(a) != len(b): return None\n", "        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}\n", "        for k, v in a.items():\n", "            hit = bm.get((type(k), k))\n", "            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None\n", "        return True\n", "    if hasattr(a, \"__dataclass_fields__\"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None\n", "    return True if a == b else None\n") } else { "" }), (if used.contains_key("al_div") { concat("def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error\n", "    if type(a) is int and type(b) is int: return a // b\n", "    if type(a) is float and type(b) is float:\n", "        if b == 0.0:\n", "            if a == 0.0 or a != a: return float(\"nan\")\n", "            return float(\"-inf\") if ((a < 0.0) != (str(b) == \"-0.0\")) else float(\"inf\")\n", "        return a / b\n", "    raise TypeError(\"Cannot mix integer and float operands\")\n") } else { "" }), (if used.contains_key("al_int") { concat("def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n", "    if type(x) is int: return x\n", "    if type(x) is float:\n", "        if x != x or x == float(\"inf\") or x == float(\"-inf\"): raise ValueError(\"int of a non-finite float\")\n", "        return int(x)\n", "    if type(x) is str:\n", "        i, n = 0, len(x)\n", "        while i < n and x[i] in \" \\t\\n\\r\": i += 1\n", "        j = i + 1 if i < n and x[i] in \"+-\" else i\n", "        k = j\n", "        while k < n and \"0\" <= x[k] <= \"9\": k += 1\n", "        return int(x[i:k]) if k > j else 0\n", "    raise TypeError(\"int: unsupported operand\")\n") } else { "" }), (if used.contains_key("al_at") { concat("def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n", "    if v is None: return None\n", "    return v.encode(\"utf-8\", \"surrogateescape\")[i] if isinstance(v, str) else v[i]\n") } else { "" }), (if used.contains_key("al_len") { concat("def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count\n", "    return len(v.encode(\"utf-8\", \"surrogateescape\")) if isinstance(v, str) else len(v)\n") } else { "" }), (if used.contains_key("al_sub") { concat("def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes\n", "    if not isinstance(s, str): return s[i:j]\n", "    return s.encode(\"utf-8\", \"surrogateescape\")[i:j].decode(\"utf-8\", \"surrogateescape\")\n") } else { "" }), (if used.contains_key("al_vec_ref") { "def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error\n" } else { "" }), (if used.contains_key("al_map_get_or") { concat("def al_map_get_or(m, k, d):  # preserves nil values when key is present\n", "    if not isinstance(m, dict): raise TypeError(\"map-get-or: expected map\")\n", "    return m[k] if k in m else d\n") } else { "" }), (if used.contains_key("al_vec_get_or") { concat("def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default\n", "    if not isinstance(v, list): raise TypeError(\"vec-get-or: expected vec\")\n", "    if type(i) is not int: raise TypeError(\"index must be an integer\")\n", "    k = i + len(v) if i < 0 else i\n", "    return v[k] if 0 <= k < len(v) else d\n") } else { "" }), (if used.contains_key("al_list_head_or") { concat("def al_list_head_or(xs, d):  # head of list or default when empty\n", "    if xs is None: return d\n", "    if not isinstance(xs, (list, tuple)): raise TypeError(\"list-head-or: expected list\")\n", "    return d if len(xs) == 0 else xs[0]\n") } else { "" }), (if used.contains_key("al_wrap") { "def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits\n" } else { "" }))
}

/// Emit JS or TypeScript implementations of the referenced `al_*` and `sym` helpers (BigInt
/// arithmetic, UTF-8 byte strings, structural `equal`).
pub fn xar_prelude_js(used: Val, ts: Val) -> Val {
    let a = (if al_truthy(ts) { ": any" } else { "" });
    let r = (if al_truthy(ts) { ": any" } else { "" });
    concat((if used.contains_key("sym") { concat("const sym = (s", (if al_truthy(ts) { ": string" } else { "" }), ")", (if al_truthy(ts) { ": symbol" } else { "" }), " => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name\n") } else { "" }), (if used.contains_key("al_truthy") { concat("const al_truthy = (x", a, ") => x !== null && x !== undefined && x !== false; // only nil is false (0, \"\", [] are true)\n") } else { "" }), (if used.contains_key("al_bool") { concat("const al_bool = (x", a, ")", r, " => (x ? true : null); // Alien predicates return true or null (nil)\n") } else { "" }), (if used.contains_key("al_or") { concat("const al_or = (a", a, ", b", a, ") => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand\n") } else { "" }), (if used.contains_key("al_eq") { concat("const al_eq = (a", a, ", b", a, ")", r, " => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)\n") } else { "" }), (if used.contains_key("al_equal") { concat("function al_equal(a", a, ", b", a, ")", r, " { // equal: structural; returns true or null\n", "  if (a === b) return true;\n", "  if (Array.isArray(a) !== Array.isArray(b)) return null;\n", "  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;\n", "  if (a && b && typeof a === \"object\" && typeof b === \"object\") {\n", "    if (a.constructor !== b.constructor) return null;\n", "    const ka = Object.keys(a), kb = Object.keys(b);\n", "    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;\n", "  }\n", "  return null;\n", "}\n") } else { "" }), (if (used.contains_key("al_at") || used.contains_key("al_len") || used.contains_key("al_sub")) { concat("function al_bytes(s", a, ")", r, " { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF\n", "  const out", (if al_truthy(ts) { ": number[]" } else { "" }), " = [];\n", "  for (const ch of s) {\n", "    const c = ch.codePointAt(0)", (if al_truthy(ts) { "!" } else { "" }), ";\n", "    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);\n", "    else for (const b of new TextEncoder().encode(ch)) out.push(b);\n", "  }\n", "  return Uint8Array.from(out);\n", "}\n") } else { "" }), (if (used.contains_key("al_idx") || used.contains_key("al_at") || used.contains_key("al_sub") || used.contains_key("al_vec_ref") || used.contains_key("al_vec_get_or")) { concat("function al_idx(i", a, ")", (if al_truthy(ts) { ": number" } else { "" }), " { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien\n", "  if (typeof i !== \"bigint\") throw new TypeError(\"index must be an integer\");\n", "  return Number(i);\n", "}\n") } else { "" }), (if used.contains_key("al_at") { concat("function al_at(v", a, ", i", a, ")", r, " { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n", "  if (v === null) return null;\n", "  const b = typeof v === \"string\" ? al_bytes(v) : v; // strings are byte strings (UTF-8)\n", "  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);\n", "  if (k < 0 || k >= b.length) throw new Error(\"Index out of bounds\");\n", "  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt\n", "}\n") } else { "" }), (if used.contains_key("al_len") { concat("function al_len(v", a, ")", r, " { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)\n", "  return BigInt(typeof v === \"string\" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));\n", "}\n") } else { "" }), (if used.contains_key("al_sub") { concat("function al_sub(s", a, ", i", a, ", j", a, ")", r, " { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)\n", "  if (typeof s !== \"string\") return s.slice(al_idx(i), al_idx(j));\n", "  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));\n", "}\n") } else { "" }), (if used.contains_key("al_vec_ref") { concat("function al_vec_ref(v", a, ", i", a, ")", r, " { // negative i counts from the end; out of range is an error\n", "  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);\n", "  if (k < 0 || k >= v.length) throw new Error(\"Index out of bounds\");\n", "  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt\n", "}\n") } else { "" }), (if used.contains_key("al_map_get_or") { concat("function al_map_get_or(m", a, ", k", a, ", d", a, ")", r, " { // preserves nil values when key is present\n", "  if (!(m instanceof Map)) throw new TypeError(\"map-get-or: expected map\");\n", "  return m.has(k) ? m.get(k) : d;\n", "}\n") } else { "" }), (if used.contains_key("al_vec_get_or") { concat("function al_vec_get_or(v", a, ", i", a, ", d", a, ")", r, " { // negative i counts from the end; out of range returns default\n", "  if (!Array.isArray(v)) throw new TypeError(\"vec-get-or: expected vec\");\n", "  const idx = al_idx(i);\n", "  const k = idx < 0 ? v.length + idx : idx;\n", "  return (k >= 0 && k < v.length) ? v[k] : d;\n", "}\n") } else { "" }), (if used.contains_key("al_list_head_or") { concat("function al_list_head_or(xs", a, ", d", a, ")", r, " { // head of list or default\n", "  if (xs === null || xs === undefined) return d;\n", "  if (!Array.isArray(xs)) throw new TypeError(\"list-head-or: expected list\");\n", "  return xs.length === 0 ? d : xs[0];\n", "}\n") } else { "" }), (if used.contains_key("al_int") { concat("function al_int(x", a, ")", r, " { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n", "  if (typeof x === \"bigint\") return x;\n", "  if (typeof x === \"number\") { if (!Number.isFinite(x)) throw new RangeError(\"int of a non-finite float\"); return BigInt(Math.trunc(x)); }\n", "  if (typeof x === \"string\") { const m = /^[ \\t\\n\\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }\n", "  throw new TypeError(\"int: unsupported operand\");\n", "}\n") } else { "" }), (if used.contains_key("al_div") { concat("function al_div(a", a, ", b", a, ")", r, " { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error\n", "  if (typeof a === \"bigint\" && typeof b === \"bigint\") {\n", "    if (b === 0n) throw new Error(\"division by zero\");\n", "    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;\n", "  }\n", "  if (typeof a === \"number\" && typeof b === \"number\") return a / b;\n", "  throw new TypeError(\"Cannot mix integer and float operands\");\n", "}\n") } else { "" }), (if used.contains_key("al_mod") { concat("function al_mod(a", a, ", b", a, ")", r, " { // integer floored modulo: result has the sign of b\n", "  if (typeof a !== \"bigint\" || typeof b !== \"bigint\") throw new TypeError(\"mod expects integer operands\");\n", "  if (b === 0n) throw new Error(\"division by zero\");\n", "  const m = a % b;\n", "  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;\n", "}\n") } else { "" }), (if used.contains_key("al_wrap") { concat("const al_wrap = (x", a, ")", r, " => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)\n") } else { "" }))
}

/// Emit Rust semantics comments and `al_div`/`al_mod`/`al_wrap` helpers for any `al_*` calls present
/// in the view.
pub fn xar_prelude_rust(used: Val) -> Val {
    concat((if (used.contains_key("al_truthy") || used.contains_key("al_or") || used.contains_key("al_eq") || used.contains_key("al_equal") || used.contains_key("al_at") || used.contains_key("al_vec_ref") || used.contains_key("al_map_get_or") || used.contains_key("al_vec_get_or") || used.contains_key("al_list_head_or")) { concat("// al_truthy(v): false only for nil (0, \"\", empty vec are true); al_or(a, f): first non-nil\n", "// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end\n", "// al_vec_ref(v, i): negative i counts from the end, out of range is an error\n", "// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default\n") } else { "" }), (if used.contains_key("al_div") { concat("fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored\n") } else { "" }), (if used.contains_key("al_mod") { concat("fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored\n") } else { "" }), (if used.contains_key("al_wrap") { concat("fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits\n") } else { "" }))
}

/// Definitions for exactly the al_* helpers that BODY calls (empty when none).
/// Remove a specific helper name from a used-helper list (used to omit `sym` from Rust preludes).
pub fn xar_drop_name(xs: Val, n: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == n) {
        xar_drop_name(tail(xs), n)
    } else {
        cons(head(xs), xar_drop_name(tail(xs), n))
    }
}

/// Emit the minimal prelude block defining every `al_*`/`sym` helper called in the rendered body,
/// including transitive dependencies.
pub fn xar_render_prelude(body: Val, lang: Val) -> Val {
    let names0 = xar_helpers_used_loop(xar_helper_names(), body, None);
    let names = (if (lang == "rust") { xar_drop_name(names0, "sym") } else { names0 });
    if names.is_none() {
        ""
    } else {
        let nset = xar_list_to_set(names);
        let used0 = (if nset.contains_key("al_or") { map_put(nset, "al_truthy", true) } else { nset });
        let used = (if (used0.contains_key("al_at") || used0.contains_key("al_sub") || used0.contains_key("al_vec_ref") || used0.contains_key("al_vec_get_or")) { map_put(used0, "al_idx", true) } else { used0 });
        let cmt = (if (lang == "py") { "# " } else { "// " });
        let code = (if (lang == "py") { xar_prelude_py(used) } else { (if (lang == "js") { xar_prelude_js(used, None) } else { (if (lang == "ts") { xar_prelude_js(used, true) } else { xar_prelude_rust(used) }) }) });
        concat(cmt, "Alien semantics helpers used below\n", code)
    }
}

/// Parenthesize negative literals or unbracketed compound expressions before attaching method/indexing
/// suffixes.
pub fn xar_wrap_recv(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        "()"
    } else {
        let c0 = al_at(s, 0);
        let c1 = al_at(s, -1);
        if ((c0 == 45) || (al_truthy(xar_str_contains_p(s, " ")) && (!((c0 == 40) && (c1 == 41))) && (!((c0 == 91) && (c1 == 93))))) {
            concat("(", s, ")")
        } else {
            s
        }
    }
}

/// Host literal for an f64: finite values print as their shortest round-trip text; +-inf (an overflowing literal such
/// as 1e999) and NaN have no bare-text form in any target language.
pub fn xar_f64_lit(x: Val, lang: Val) -> Val {
    let t0 = x.to_string();
    if (!(x == x)) {
        if (lang == "py") {
            "float('nan')"
        } else if (lang == "rust") {
            "f64::NAN"
        } else {
            "NaN"
        }
    } else if (t0 == "inf") {
        if (lang == "py") {
            "float('inf')"
        } else if (lang == "rust") {
            "f64::INFINITY"
        } else {
            "Infinity"
        }
    } else if (t0 == "-inf") {
        if (lang == "py") {
            "(-float('inf'))"
        } else if (lang == "rust") {
            "f64::NEG_INFINITY"
        } else {
            "(-Infinity)"
        }
    } else {
        t0
    }
}

/// Render an integer or f64 literal using BigInt `n` suffixes in JS/TS and finite/NaN/Inf host syntax
/// for floats.
pub fn xar_num_lit(x: Val, lang: Val) -> Val {
    if f64p(x) {
        xar_f64_lit(x, lang)
    } else if ((lang == "js") || (lang == "ts")) {
        xar_render_int_lit(x, lang)
    } else {
        x.to_string()
    }
}

/// Return true only for finite `f64` values (excluding NaN, `inf`, and `-inf`) that are valid in
/// native match/case patterns.
pub fn xar_finite_f64_p(x: Val) -> Val {
    (if f64p(x) { (if (x == x) { {
    let s = x.to_string();
    ((!(s == "inf")) && (!(s == "-inf")))
} } else { None }) } else { None })
}

/// Render a quoted proper list as a host list/vec literal, or fold an improper dotted tail into nested
/// `cons(...)` calls.
pub fn xar_render_quote_list(xs: Val, lang: Val, acc: Val) -> Val {
    if xs.is_none() {
        let inner = string_join(reverse(acc), ", ");
        if (lang == "rust") {
            concat("vec![", inner, "]")
        } else {
            concat("[", inner, "]")
        }
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_render_quote_list(tail(xs), lang, cons(xar_render_quote(head(xs), lang), acc))
    } else {
        let rhead = xar_render_quote(xs, lang);
        let rrev = acc;
        xar_fold_cons_pair(rrev, rhead)
    }
}

/// Fold reversed leading elements of a dotted pair onto a rendered tail string via nested `cons(head,
/// tail)`.
pub fn xar_fold_cons_pair(ritems: Val, tail_str: Val) -> Val {
    if ritems.is_none() {
        tail_str
    } else {
        xar_fold_cons_pair(tail(ritems), concat("cons(", head(ritems), ", ", tail_str, ")"))
    }
}

/// Render any quoted Alien datum (nil, bool, int, float, string, interned `sym(...)`, vector, list, or
/// dotted pair) into host syntax.
pub fn xar_render_quote(q: Val, lang: Val) -> Val {
    if q.is_none() {
        xar_lit_nil(lang)
    } else if al_eq(q, true) {
        xar_lit_true(lang)
    } else if numberp(q) {
        xar_render_int_lit(q, lang)
    } else if f64p(q) {
        xar_f64_lit(q, lang)
    } else if stringp(q) {
        xar_escape_str(q)
    } else if symbolp(q) {
        concat("sym(", xar_escape_str(q.to_string()), ")")
    } else if vecp(q) {
        xar_render_quote_list(xar_vec_to_list(q), lang, None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_render_quote_list(tail(q), lang, None)
        } else {
            xar_render_quote_list(q, lang, None)
        }
    } else {
        xar_escape_str(format_sexp(q))
    }
}

/// Render a quasiquoted list into host list/vec syntax, expanding top-level splices as `*expr`/`...expr`
/// in Py/JS/TS or `unquote_splicing(expr)` in Rust and improper tails via `cons(...)`.
pub fn xar_render_qq_list(xs: Val, env: Val, stbl: Val, lang: Val, depth: Val, proper: Val, acc: Val) -> Val {
    if xs.is_none() {
        let inner = string_join(reverse(acc), ", ");
        if (lang == "rust") {
            concat("vec![", inner, "]")
        } else {
            concat("[", inner, "]")
        }
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        let it = head(xs);
        let el = (if ((depth == 1) && al_truthy(proper) && pairp(it) && symbolp(head(it)) && al_eq(head(it), sym("unquote-splicing")) && pairp(tail(it))) { {
    let es = xar_render_expr(head(tail(it)), env, stbl, lang);
    if (lang == "py") {
        concat("*", xar_wrap_recv(es))
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        concat("...", xar_wrap_recv(es))
    } else {
        concat("unquote_splicing(", es, ")")
    }
} } else { xar_render_qq(it, env, stbl, lang, depth) });
        xar_render_qq_list(tail(xs), env, stbl, lang, depth, proper, cons(el, acc))
    } else {
        xar_fold_cons_pair(acc, xar_render_qq(xs, env, stbl, lang, depth))
    }
}

/// Render a quasiquoted template while tracking nesting depth so `unquote`/`unquote-splicing` evaluate
/// only at depth 1 and quoted data never gets misparsed as host code.
pub fn xar_render_qq(q: Val, env: Val, stbl: Val, lang: Val, depth: Val) -> Val {
    if (q.is_none() || al_eq(q, true) || numberp(q) || f64p(q) || stringp(q) || symbolp(q)) {
        xar_render_quote(q, lang)
    } else if vecp(q) {
        xar_render_qq_list(xar_vec_to_list(q), env, stbl, lang, depth, true, None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) {
            if (depth == 1) {
                xar_render_expr(head(tail(q)), env, stbl, lang)
            } else {
                let inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1)));
                if (lang == "rust") {
                    concat("vec![sym(\"unquote\"), ", inner, "]")
                } else {
                    concat("[sym(\"unquote\"), ", inner, "]")
                }
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) {
            if (depth == 1) {
                concat("unquote_splicing(", xar_render_expr(head(tail(q)), env, stbl, lang), ")")
            } else {
                let inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1)));
                if (lang == "rust") {
                    concat("vec![sym(\"unquote-splicing\"), ", inner, "]")
                } else {
                    concat("[sym(\"unquote-splicing\"), ", inner, "]")
                }
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q))) {
            let inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth + 1)));
            if (lang == "rust") {
                concat("vec![sym(\"quasiquote\"), ", inner, "]")
            } else {
                concat("[sym(\"quasiquote\"), ", inner, "]")
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_render_qq_list(tail(q), env, stbl, lang, depth, xar_proper_list_p(tail(q)), None)
        } else {
            xar_render_qq_list(q, env, stbl, lang, depth, xar_proper_list_p(q), None)
        }
    } else {
        xar_escape_str(format_sexp(q))
    }
}

/// Render a list of argument expressions into host syntax strings in evaluation order.
pub fn xar_render_expr_list(xs: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_render_expr_list(tail(xs), env, stbl, lang, cons(xar_render_expr(head(xs), env, stbl, lang), acc))
    } else {
        reverse(cons(xar_render_expr(xs, env, stbl, lang), acc))
    }
}

/// Map arithmetic, bitwise, comparison, and boolean builtins to their target-language infix operator
/// token.
pub fn xar_infix_op(hn: Val, lang: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if al_truthy(xar_str_eq2(hn, "/", "fx/")) {
        if (lang == "py") {
            "//"
        } else {
            "/"
        }
    } else if (hn == "f64/") {
        "/"
    } else if al_truthy(xar_str_eq2(hn, "mod", "fxmod")) {
        "%"
    } else if (hn == "fxand") {
        "&"
    } else if (hn == "fxor") {
        "|"
    } else if (hn == "fxxor") {
        "^"
    } else if (hn == "fxshl") {
        "<<"
    } else if (hn == "fxshr") {
        ">>"
    } else if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "<="
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "fx=") || (hn == "f64=") || (hn == "eq") || (hn == "equal")) {
        if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            "==="
        } else {
            "=="
        }
    } else if (hn == "and") {
        if (lang == "py") {
            "and"
        } else {
            "&&"
        }
    } else if (hn == "or") {
        if (lang == "py") {
            "or"
        } else {
            "||"
        }
    } else {
        None
    }
}

/// Render an infix operator expression and apply 61-bit `al_wrap` when the head is a wrapping fixnum
/// op.
pub fn xar_render_infix(hn: Val, args: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let s = xar_render_infix_raw(hn, args, env, stbl, lang);
    if (al_truthy(xar_fx_wrap_op_p(hn)) && (xar_proper_list_len(args) >= 1)) {
        xar_fx_wrap(s)
    } else {
        s
    }
}

/// Left-fold a floored helper call: (/ a b c) -> al_div(al_div(a, b), c)
pub fn xar_render_helper_fold(fn_: Val, vals: Val, acc: Val) -> Val {
    if vals.is_none() {
        acc
    } else {
        xar_render_helper_fold(fn_, tail(vals), concat(fn_, "(", acc, ", ", head(vals), ")"))
    }
}

/// Render 0-ary identity, unary negation/pass-through, or n-ary parenthesized infix chains for
/// operator builtins.
pub fn xar_render_infix_raw(hn: Val, args: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let op = xar_infix_op(hn, lang);
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if al_truthy(xar_str_eq2(hn, "+", "fx+")) {
            xar_render_int_lit(0, lang)
        } else if (hn == "f64+") {
            "0.0"
        } else if al_truthy(xar_str_eq2(hn, "*", "fx*")) {
            xar_render_int_lit(1, lang)
        } else if (hn == "f64*") {
            "1.0"
        } else if (hn == "and") {
            xar_lit_true(lang)
        } else if (hn == "or") {
            xar_lit_nil(lang)
        } else {
            concat(xar_sanitize_ident(hn, lang, xar_env_kw(env)), "()")
        }
    } else if (n == 1) {
        let a0 = xar_render_expr(head(args), env, stbl, lang);
        if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
            concat("(-", xar_wrap_recv(a0), ")")
        } else if ((hn == "+") || (hn == "fx+") || (hn == "f64+") || (hn == "*") || (hn == "fx*") || (hn == "f64*") || (hn == "and") || (hn == "or")) {
            a0
        } else {
            concat(xar_sanitize_ident(hn, lang, xar_env_kw(env)), "(", a0, ")")
        }
    } else if (al_truthy(xar_str_eq2(hn, "fxshl", "fxshr")) && (n == 2)) {
        let a0 = xar_render_expr(head(args), env, stbl, lang);
        let a1_ast = head(tail(args));
        let a1 = xar_render_expr(a1_ast, env, stbl, lang);
        let rhs = (if (numberp(a1_ast) && (a1_ast >= 0) && (a1_ast <= 63)) { a1 } else { concat("(", a1, " & ", xar_render_int_lit(63, lang), ")") });
        concat("(", a0, " ", op, " ", rhs, ")")
    } else {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat("(", string_join(vals, concat(" ", op, " ")), ")")
    }
}

/// Lower a value-position `(cond ...)` into nested host ternary/if-expressions with Alien truthiness.
pub fn xar_render_cond_expr_loop(clauses: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if clauses.is_none() {
        xar_lit_nil(lang)
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_cond_expr_loop(rem, env, stbl, lang)
        } else {
            let test = head(cl);
            let body = tail(cl);
            let bexpr = (if body.is_none() { xar_render_expr(test, env, stbl, lang) } else { (if tail(body).is_none() { xar_render_expr(head(body), env, stbl, lang) } else { xar_render_progn_expr(body, env, stbl, lang) }) });
            if (al_eq(test, true) || (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true))) {
                bexpr
            } else {
                let tc = xar_render_cond(test, env, stbl, lang);
                let rest_e = xar_render_cond_expr_loop(rem, env, stbl, lang);
                xar_lang_case(lang, concat("(", bexpr, " if ", tc, " else ", rest_e, ")"), concat("(", tc, " ? ", bexpr, " : ", rest_e, ")"), concat("(if ", tc, " { ", bexpr, " } else { ", rest_e, " })"))
            }
        }
    }
}

/// Lower a value-position `(progn ...)` into a Python tuple-slice `(...)[-1]`, JS IIFE, or Rust block
/// expression.
pub fn xar_render_progn_expr(exprs: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if exprs.is_none() {
        xar_lit_nil(lang)
    } else if tail(exprs).is_none() {
        xar_render_expr(head(exprs), env, stbl, lang)
    } else {
        xar_lang_case(lang, {
    let vals = xar_render_expr_list(exprs, env, stbl, lang, None);
    concat("(", string_join(vals, ", "), ")[-1]")
}, {
    let bstr = xar_render_stmts(exprs, "ret", 1, env, stbl, lang, None);
    concat("(() => {\n", bstr, "})()")
}, {
    let bstr = xar_render_stmts(exprs, "ret", 1, env, stbl, lang, None);
    concat("{\n", bstr, "}")
})
    }
}

/// Allocate unique Python lambda parameter names for `mv-let`/`bind` targets so duplicate binders stay
/// valid Python.
pub fn xar_py_bind_unique(syms: Val, env: Val, lang: Val, acc: Val) -> Val {
    if syms.is_none() {
        (reverse(acc), env)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(syms));
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        xar_py_bind_unique(tail(syms), env2, lang, cons(nm, acc))
    }
}

/// Evaluate `let` RHS expressions against the outer scope while allocating fresh Python lambda
/// parameters for parallel binding.
pub fn xar_py_let_expr_prep(bnds: Val, outer_env: Val, env: Val, stbl: Val, acc_ps: Val, acc_as: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_ps), reverse(acc_as), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_render_expr(rhs, outer_env, stbl, "py");
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, "py", true);
        xar_py_let_expr_prep(tail(bnds), outer_env, env2, stbl, cons(nm, acc_ps), cons(rstr, acc_as))
    }
}

/// Lower expression-position `(let ...)` in Python to an immediately invoked lambda preserving
/// parallel binding semantics.
pub fn xar_py_let_expr(bnds: Val, body: Val, env: Val, stbl: Val) -> Val {
    if (!al_truthy(xar_proper_list_p(bnds))) {
        xar_render_progn_expr(body, env, stbl, "py")
    } else if bnds.is_none() {
        xar_render_progn_expr(body, env, stbl, "py")
    } else {
        let (ps, as_, env2) = xar_py_let_expr_prep(bnds, env, env, stbl, None, None);
        let bstr = xar_render_progn_expr(body, env2, stbl, "py");
        concat("(lambda ", string_join(ps, ", "), ": ", bstr, ")(", string_join(as_, ", "), ")")
    }
}

/// Lower expression-position `(let* ...)` in Python to nested immediately invoked lambdas preserving
/// sequential scoping.
pub fn xar_py_letstar_expr(bnds: Val, body: Val, env: Val, stbl: Val) -> Val {
    if (bnds.is_none() || (!pairp(bnds))) {
        xar_render_progn_expr(body, env, stbl, "py")
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_render_expr(rhs, env, stbl, "py");
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, "py", true);
        let inner = xar_py_letstar_expr(tail(bnds), body, env2, stbl);
        concat("(lambda ", nm, ": ", inner, ")(", rstr, ")")
    }
}

/// Lower expression-position `(mv-let ...)`/`(bind ...)` in Python via starred tuple unpacking into a
/// lambda.
pub fn xar_py_mvlet_expr(vars: Val, prod: Val, body: Val, env: Val, stbl: Val) -> Val {
    let pstr = xar_render_expr(prod, env, stbl, "py");
    if (vars.is_none() || (!al_truthy(xar_proper_list_p(vars)))) {
        concat("(", pstr, ", ", xar_render_progn_expr(body, env, stbl, "py"), ")[-1]")
    } else {
        let (ps, env2) = xar_py_bind_unique(vars, env, "py", None);
        let bstr = xar_render_progn_expr(body, env2, stbl, "py");
        concat("(lambda ", string_join(ps, ", "), ": ", bstr, ")(*(", pstr, "))")
    }
}

/// The default clause of `case` is keyed `else` or `t` (`otherwise` is an ordinary key in Alien).
pub fn xar_case_default_p(kpat: Val) -> Val {
    (al_eq(kpat, sym("else")) || al_eq(kpat, true))
}

/// A clause key of nil is an empty key list: it never matches (Alien `case`).
pub fn xar_case_keys(kpat: Val) -> Val {
    if kpat.is_none() {
        None
    } else if pairp(kpat) {
        kpat
    } else {
        vec![kpat]
    }
}

/// Build a Python `or`-chain comparing a `case` key temporary against all keys in a clause (or `False`
/// for an empty key list).
pub fn xar_py_case_key_cond(kvar: Val, keys: Val, env: Val) -> Val {
    if keys.is_none() {
        "False"
    } else {
        let checks = xar_py_case_key_checks(kvar, keys, env, None);
        string_join(checks, " or ")
    }
}

/// Build individual `kvar == <quoted-key>` equality checks for a Python expression-mode `case` clause.
pub fn xar_py_case_key_checks(kvar: Val, keys: Val, env: Val, acc: Val) -> Val {
    if keys.is_none() {
        reverse(acc)
    } else {
        let kstr = xar_render_quote(head(keys), "py");
        xar_py_case_key_checks(kvar, tail(keys), env, cons(concat("al_equal(", kvar, ", ", kstr, ")"), acc))
    }
}

/// Lower expression-position `(case ...)` in Python to nested ternary expressions respecting
/// `else`/`t` defaults.
pub fn xar_py_case_expr_loop(kvar: Val, clauses: Val, env: Val, stbl: Val) -> Val {
    if clauses.is_none() {
        "None"
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_py_case_expr_loop(kvar, rem, env, stbl)
        } else {
            let kpat = head(cl);
            let body = tail(cl);
            let bstr = xar_render_progn_expr(body, env, stbl, "py");
            if al_truthy(xar_case_default_p(kpat)) {
                bstr
            } else {
                let keys = xar_case_keys(kpat);
                let cond_s = xar_py_case_key_cond(kvar, keys, env);
                let rest_s = xar_py_case_expr_loop(kvar, rem, env, stbl);
                concat("(", bstr, " if ", cond_s, " else ", rest_s, ")")
            }
        }
    }
}

/// Format untyped lambda parameters with target-native variadic prefixes (`*xs` in Py, `...xs` in JS/TS).
pub fn xar_fmt_untyped_params(ps: Val, has_rest: Val, lang: Val, acc: Val) -> Val {
    if ps.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(ps);
        let is_last = tail(ps).is_none();
        let entry = (if (al_truthy(has_rest) && al_truthy(is_last) && (lang == "py")) { concat("*", nm) } else { (if (al_truthy(has_rest) && al_truthy(is_last) && al_truthy(xar_str_eq2(lang, "js", "ts"))) { concat("...", nm) } else { nm }) });
        xar_fmt_untyped_params(tail(ps), has_rest, lang, cons(entry, acc))
    }
}

/// Render an anonymous `(lambda ...)` as a Python lambda, JS/TS arrow function block, or Rust closure.
pub fn xar_render_lambda_expr(params: Val, body: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (ps, has_rest, env2) = xar_bind_params(params, env, stbl, lang);
    let pstr = xar_fmt_untyped_params(ps, has_rest, lang, None);
    if (lang == "py") {
        let bstr = xar_render_progn_expr(body, env2, stbl, lang);
        concat("(lambda ", pstr, ": ", bstr, ")")
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        let b1 = (if body.is_none() { vec![None] } else { body });
        let bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, lang, None);
        concat("((", pstr, ") => {\n", bstr, "})")
    } else {
        let b1 = (if body.is_none() { vec![None] } else { body });
        let bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, lang, None);
        concat("(|", pstr, "| {\n", bstr, "})")
    }
}

/// Lower compound special forms (`let`, `let*`, `mv-let`, `case`, `match`, `recv-match`, `progn`,
/// `cond`, `lambda`, `error`, `catch-return`) in expression position.
pub fn xar_render_compound_expr(expr: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    if ((hn == "let") || (hn == "par-let") || (hn == "let*") || (hn == "mv-let") || (hn == "bind") || (hn == "case") || (hn == "match") || (hn == "recv-match")) {
        if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            let bstr = xar_render_stmts(vec![expr], "ret", 1, env, stbl, lang, None);
            concat("(() => {\n", bstr, "})()")
        } else if (lang == "rust") {
            let bstr = xar_render_stmts(vec![expr], "ret", 1, env, stbl, lang, None);
            concat("{\n", bstr, "}")
        } else if al_truthy(xar_str_eq2(hn, "let", "par-let")) {
            xar_py_let_expr(head(args), tail(args), env, stbl)
        } else if (hn == "let*") {
            xar_py_letstar_expr(head(args), tail(args), env, stbl)
        } else if al_truthy(xar_str_eq2(hn, "mv-let", "bind")) {
            xar_py_mvlet_expr(head(args), head(tail(args)), tail(tail(args)), env, stbl)
        } else if (hn == "case") {
            if args.is_none() {
                "None"
            } else {
                let (kv, env2) = xar_env_alloc(sym("__xar_k"), env, "py", true);
                let kstr = xar_render_expr(head(args), env, stbl, "py");
                let body_s = xar_py_case_expr_loop(kv, tail(args), env2, stbl);
                concat("(lambda ", kv, ": ", body_s, ")(", kstr, ")")
            }
        } else if (hn == "match") {
            if args.is_none() {
                "None"
            } else {
                let is_adt = xar_match_adt_in_p(tail(args), env, stbl);
                let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "py", true);
                let mstr = xar_render_expr(head(args), env, stbl, "py");
                let body_s = xar_py_match_expr_loop(mv, tail(args), env2, stbl, is_adt);
                concat("(lambda ", mv, ": ", body_s, ")(", mstr, ")")
            }
        } else {
            xar_py_recv_match_expr(args, env, stbl)
        }
    } else if al_truthy(xar_str_eq2(hn, "progn", "with-arena")) {
        xar_render_progn_expr(args, env, stbl, lang)
    } else if (hn == "cond") {
        xar_render_cond_expr_loop(args, env, stbl, lang)
    } else if (hn == "lambda") {
        if pairp(args) {
            xar_render_lambda_expr(head(args), tail(args), env, stbl, lang)
        } else {
            xar_render_lambda_expr(None, None, env, stbl, lang)
        }
    } else if (hn == "error") {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        let arg_s = (if vals.is_none() { "\"error\"" } else { string_join(vals, ", ") });
        if (lang == "py") {
            concat("raise_err(", arg_s, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("(() => { throw new Error(", arg_s, "); })()")
        } else {
            concat("panic!(\"{}\", ", al_list_head_or(vals, "\"error\""), ")")
        }
    } else if (hn == "catch-return") {
        if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            let bstr = xar_render_stmts(vec![expr], "ret", 1, env, stbl, lang, None);
            concat("(() => {\n", bstr, "})()")
        } else {
            let bstr = xar_render_progn_expr(args, env, stbl, lang);
            if (lang == "py") {
                concat("catch_return(lambda: ", bstr, ")")
            } else {
                concat("catch_return(|| ", bstr, ")")
            }
        }
    } else if (hn == "return-val") {
        let vstr = (if args.is_none() { xar_lit_nil(lang) } else { xar_render_expr(head(args), env, stbl, lang) });
        concat("return_val(", vstr, ")")
    } else {
        xar_lit_nil(lang)
    }
}

/// Group flat `(map k1 v1 k2 v2 ...)` arguments into Python `k: v`, JS `[k, v]`, or Rust `(k, v)` map
/// literal entries.
pub fn xar_render_map_pairs(vals: XarStrList, lang: String, acc: XarStrList) -> XarStrList {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), xar_lit_nil(lang));
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        let pair_s = xar_lang_case(lang, concat(k, ": ", v), concat("[", k, ", ", v, "]"), concat("(", k, ", ", v, ")"));
        xar_render_map_pairs(rem, lang, cons(pair_s, acc))
    }
}

/// Render a `(map ...)` constructor as a Python dict, JS/TS `new Map(...)`, or Rust
/// `HashMap::from(...)`.
pub fn xar_render_map_expr(args: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if args.is_none() {
        xar_lang_case(lang, "{}", "new Map()", "HashMap::new()")
    } else {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        let pairs = xar_render_map_pairs(vals, lang, None);
        let joined = string_join(pairs, ", ");
        xar_lang_case(lang, concat("{", joined, "}"), concat("new Map([", joined, "])"), concat("HashMap::from([", joined, "])"))
    }
}

/// Wrap recursive ADT constructor arguments in `Box::new(...)` for Rust enum variants that
/// self-reference.
pub fn xar_wrap_rust_box_args(vals: Val, self_flags: Val, acc: Val) -> Val {
    if vals.is_none() {
        reverse(acc)
    } else {
        let v = head(vals);
        let is_self = (if pairp(self_flags) { head(self_flags) } else { None });
        let nv = (if al_truthy(is_self) { concat("Box::new(", v, ")") } else { v });
        let rem_flags = (if pairp(self_flags) { tail(self_flags) } else { None });
        xar_wrap_rust_box_args(tail(vals), rem_flags, cons(nv, acc))
    }
}

/// Identify core special forms whose heads must never be intercepted as shadowed local calls.
pub fn xar_special_head_p(hn: Val) -> Val {
    ((hn == "quote") || ((hn == "quasiquote") || ((hn == "__xa_vec_lit") || ((hn == "if") || ((hn == "and") || ((hn == "or") || ((hn == "let") || ((hn == "par-let") || ((hn == "let*") || ((hn == "cond") || ((hn == "case") || ((hn == "match") || ((hn == "lambda") || ((hn == "progn") || ((hn == "setq") || ((hn == "while") || ((hn == "with-arena") || ((hn == "mv-let") || ((hn == "bind") || ((hn == "recv-match") || ((hn == "future") || (hn == "->>"))))))))))))))))))))))
}

/// Reject special forms and declarations as `->>` pipeline steps, matching the compiler's thread-last
/// expansion rules.
pub fn xar_thread_bad_head_p(hn: Val) -> Val {
    ((hn == "quote") || ((hn == "__xa_vec_lit") || ((hn == "if") || ((hn == "cond") || ((hn == "case") || ((hn == "match") || ((hn == "recv-match") || ((hn == "let") || ((hn == "let*") || ((hn == "par-let") || ((hn == "mv-let") || ((hn == "bind") || ((hn == "lambda") || ((hn == "progn") || ((hn == "and") || ((hn == "or") || ((hn == "def") || ((hn == "defun") || ((hn == "def-") || ((hn == "defun-local") || ((hn == "struct") || ((hn == "defstruct") || ((hn == "data") || ((hn == "module") || ((hn == "import") || ((hn == "export") || ((hn == "setq") || ((hn == "defvar") || ((hn == "while") || ((hn == "with-arena") || ((hn == "catch-return") || ((hn == "return-val") || ((hn == "values") || ((hn == "future") || ((hn == "map") || (hn == "->>"))))))))))))))))))))))))))))))))))))
}

/// Validate that a `->>` step is a callable symbol or proper call list whose head is not a disallowed
/// special form.
pub fn xar_thread_step_ok_p(st: Val) -> Val {
    if symbolp(st) {
        ((!st.is_none()) && ((!(al_eq(st, true))) && (!al_truthy(xar_thread_bad_head_p(string_downcase(st.to_string()))))))
    } else if (pairp(st) && al_truthy(xar_proper_list_p(st))) {
        let shd = head(st);
        (pairp(shd) || (symbolp(shd) && ((!shd.is_none()) && ((!(al_eq(shd, true))) && (!al_truthy(xar_thread_bad_head_p(string_downcase(shd.to_string()))))))))
    } else {
        None
    }
}

/// Collect all symbols occurring in a `->>` form so synthetic `__th_N` temporaries never capture user
/// variables.
pub fn xar_thread_used_loop(stk: Val, used: Val) -> Val {
    if stk.is_none() {
        used
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xar_thread_used_loop(rem, map_put(used, string_downcase(e.to_string()), true))
        } else if pairp(e) {
            xar_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        } else {
            xar_thread_used_loop(rem, used)
        }
    }
}

/// Generate a hygienic `__th_N` temporary symbol unused by both the `->>` AST and the current scope
/// rename map.
pub fn xar_thread_fresh(n: Val, used: Val, env: Val) -> Val {
    let nm = concat("__th_", n.to_string());
    if (used.contains_key(nm) || ((!env.is_none()) && (!xar_env_rmap(env).get(nm).is_none()))) {
        xar_thread_fresh(al_wrap((n + 1)), used, env)
    } else {
        (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, true))
    }
}

/// Append the threaded temporary as the last argument of one `->>` step, raising on invalid step
/// syntax.
pub fn xar_thread_apply_step(st: Val, tsym: Val) -> Val {
    if (!al_truthy(xar_thread_step_ok_p(st))) {
        panic!("{}", concat("Invalid ->> step: ", format_sexp(st)));
    } else if symbolp(st) {
        vec![st, tsym]
    } else {
        append(st, vec![tsym])
    }
}

/// Desugar `->>` steps into a sequential `let*` chain of hygienic `__th_N` bindings matching the
/// compiler.
pub fn xar_desugar_thread_steps(steps: Val, prev: Val, n: Val, used: Val, env: Val, acc: Val) -> Val {
    let applied = xar_thread_apply_step(head(steps), prev);
    if tail(steps).is_none() {
        vec![sym("let*"), reverse(acc), applied]
    } else {
        let (nsym, n1, u1) = xar_thread_fresh(n, used, env);
        xar_desugar_thread_steps(tail(steps), nsym, n1, u1, env, cons(vec![nsym, applied], acc))
    }
}

/// Expand a thread-last `(->> init step ...)` pipeline into an equivalent `let*` form before
/// rendering.
pub fn xar_desugar_thread(args: Val, env: Val) -> Val {
    if (args.is_none() || (!al_truthy(xar_proper_list_p(args)))) {
        panic!("{}", "Syntax error: ->> requires at least 1 argument");
    } else if tail(args).is_none() {
        head(args)
    } else {
        let used = xar_thread_used_loop(vec![args], HashMap::new());
        let (tsym, n1, u1) = xar_thread_fresh(1, used, env);
        xar_desugar_thread_steps(tail(args), tsym, n1, u1, env, vec![vec![tsym, head(args)]])
    }
}

/// Dispatch any symbol-headed S-expression through local shadowing, builtins, typed arrays, compound
/// forms, ADT constructors, or user calls.
pub fn xar_render_builtin_expr(expr: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    if ((!al_truthy(xar_special_head_p(hn))) && (!xar_env_rmap(env).get(hn).is_none())) {
        concat(xar_env_lookup_in(hn, env, stbl, lang), "(", string_join(xar_render_expr_list(args, env, stbl, lang, None), ", "), ")")
    } else if (hn == "quote") {
        if pairp(args) {
            xar_render_quote(head(args), lang)
        } else {
            xar_lit_nil(lang)
        }
    } else if (hn == "quasiquote") {
        if pairp(args) {
            xar_render_qq(head(args), env, stbl, lang, 1)
        } else {
            xar_lit_nil(lang)
        }
    } else if ((hn == "unquote") && (n == 1)) {
        concat("unquote(", xar_render_expr(head(args), env, stbl, lang), ")")
    } else if ((hn == "unquote-splicing") && (n == 1)) {
        concat("unquote_splicing(", xar_render_expr(head(args), env, stbl, lang), ")")
    } else if (hn == "->>") {
        xar_render_expr(xar_desugar_thread(args, env), env, stbl, lang)
    } else if (hn == "__xa_vec_lit") {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        if (lang == "rust") {
            concat("vec![", string_join(vals, ", "), "]")
        } else {
            concat("[", string_join(vals, ", "), "]")
        }
    } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
        xar_render_andor(hn, args, env, stbl, lang)
    } else if ((hn == "eq") && (n == 2)) {
        concat("al_eq(", string_join(xar_render_expr_list(args, env, stbl, lang, None), ", "), ")")
    } else if ((hn == "equal") && (n == 2) && ((lang == "py") || al_truthy(xar_str_eq2(lang, "js", "ts")))) {
        concat("al_equal(", string_join(xar_render_expr_list(args, env, stbl, lang, None), ", "), ")")
    } else if ((hn == "/") && (n >= 2)) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        xar_render_helper_fold("al_div", tail(vals), head(vals))
    } else if ((hn == "fx/") && (n >= 2) && (!(lang == "py"))) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        xar_fx_wrap(xar_render_helper_fold("al_div", tail(vals), head(vals)))
    } else if (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) && (n >= 2) && (!(lang == "py"))) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        xar_render_helper_fold("al_mod", tail(vals), head(vals))
    } else if al_truthy(xar_raw_bool_call_p(hn, n)) {
        xar_wrap_al_bool(xar_render_raw_bool_call(hn, args, n, env, stbl, lang), lang)
    } else if al_truthy(xar_infix_op(hn, lang)) {
        xar_render_infix(hn, args, env, stbl, lang)
    } else if ((hn == "if") && (n >= 2)) {
        let c = xar_render_cond(head(args), env, stbl, lang);
        let th = xar_render_expr(head(tail(args)), env, stbl, lang);
        let el = (if (n >= 3) { xar_render_expr(head(tail(tail(args))), env, stbl, lang) } else { xar_lit_nil(lang) });
        if (lang == "py") {
            concat("(", th, " if ", c, " else ", el, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("(", c, " ? ", th, " : ", el, ")")
        } else {
            concat("(if ", c, " { ", th, " } else { ", el, " })")
        }
    } else if (((hn == "vec-ref") || (hn == "at") || (hn == "i64-vec-ref") || (hn == "f32-vec-ref") || (hn == "i32-vec-ref") || (hn == "u8-vec-ref")) && (n == 2)) {
        let v0 = xar_render_expr(head(args), env, stbl, lang);
        let i = xar_render_expr(head(tail(args)), env, stbl, lang);
        let lit_ok = (if numberp(head(tail(args))) { (if (head(tail(args)) >= 0) { xar_str_eq2(lang, "py", "rust") } else { None }) } else { None });
        if (hn == "at") {
            concat("al_at(", v0, ", ", i, ")")
        } else if al_truthy(lit_ok) {
            concat(xar_wrap_recv(v0), "[", i, "]")
        } else {
            concat("al_vec_ref(", v0, ", ", i, ")")
        }
    } else if (((hn == "i64-vec-make") || (hn == "f32-vec-make") || (hn == "i32-vec-make") || (hn == "u8-vec-make")) && (n == 2)) {
        let cnt = xar_render_expr(head(args), env, stbl, lang);
        let fill = xar_render_expr(head(tail(args)), env, stbl, lang);
        let js_ctor = (if (hn == "f32-vec-make") { "Float32Array" } else { (if (hn == "i32-vec-make") { "Int32Array" } else { (if (hn == "u8-vec-make") { "Uint8Array" } else { None }) }) });
        if (lang == "py") {
            concat("([", fill, "] * ", xar_wrap_recv(cnt), ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            if js_ctor.is_none() {
                concat("new Array(al_idx(", cnt, ")).fill(", fill, ")")
            } else {
                concat("new ", js_ctor, "(al_idx(", cnt, ")).fill(", (if ((hn == "u8-vec-make") || (hn == "i32-vec-make")) { concat("Number(", fill, ")") } else { fill }), ")")
            }
        } else {
            concat("vec![", fill, "; (", cnt, ") as usize]")
        }
    } else if (((hn == "i64-vec-from-list") || (hn == "f32-vec-from-list") || (hn == "i32-vec-from-list") || (hn == "u8-vec-from-list")) && (n == 1)) {
        let xs = xar_render_expr(head(args), env, stbl, lang);
        let js_ctor = (if (hn == "f32-vec-from-list") { "Float32Array" } else { (if (hn == "i32-vec-from-list") { "Int32Array" } else { (if (hn == "u8-vec-from-list") { "Uint8Array" } else { None }) }) });
        if (lang == "py") {
            concat("list(", xs, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            if js_ctor.is_none() {
                concat("[...", xs, "]")
            } else if ((hn == "u8-vec-from-list") || (hn == "i32-vec-from-list")) {
                concat(js_ctor, ".from(", xs, ", Number)")
            } else {
                concat("new ", js_ctor, "(", xs, ")")
            }
        } else {
            concat(xar_wrap_recv(xs), ".clone()")
        }
    } else if (((hn == "i64-vec-sum") || (hn == "f64-vec-sum") || (hn == "f32-vec-sum") || (hn == "i32-vec-sum") || (hn == "u8-vec-sum")) && (n == 1)) {
        let v = xar_render_expr(head(args), env, stbl, lang);
        if (lang == "py") {
            concat("sum(", v, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            if (hn == "i64-vec-sum") {
                concat(xar_wrap_recv(v), ".reduce((a, b) => a + b, 0n)")
            } else if ((hn == "i32-vec-sum") || (hn == "u8-vec-sum")) {
                concat(xar_wrap_recv(v), ".reduce((a, b) => a + BigInt(b), 0n)")
            } else {
                concat(xar_wrap_recv(v), ".reduce((a, b) => a + b, 0)")
            }
        } else {
            concat(xar_wrap_recv(v), ".iter().sum()")
        }
    } else if (al_truthy(xar_str_eq2(hn, "map-get", "get")) && (n == 2)) {
        let m = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang));
        let k = xar_render_expr(head(tail(args)), env, stbl, lang);
        concat(m, ".get(", k, ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) && (n == 3)) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat("al_map_get_or(", string_join(vals, ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat("al_vec_get_or(", string_join(vals, ", "), ")")
    } else if ((hn == "list-head-or") && (n == 2)) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat("al_list_head_or(", string_join(vals, ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-put", "put")) && (n == 3)) {
        let fn_ = xar_env_lookup_str("map-put", env, lang);
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat(fn_, "(", string_join(vals, ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-del", "del")) && (n == 2)) {
        let fn_ = xar_env_lookup_str("map-del", env, lang);
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat(fn_, "(", string_join(vals, ", "), ")")
    } else if (((hn == "slice") || (hn == "substring") || (hn == "sub")) && (n == 3)) {
        let s = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang));
        let i = xar_render_expr(head(tail(args)), env, stbl, lang);
        let j = xar_render_expr(head(tail(tail(args))), env, stbl, lang);
        if ((lang == "py") || (lang == "js") || (lang == "ts")) {
            concat("al_sub(", s, ", ", i, ", ", j, ")")
        } else {
            concat("(&", s, "[", i, "..", j, "] /* approximate: byte-string sub, panics off a UTF-8 boundary */)")
        }
    } else if (al_truthy(xar_str_eq2(hn, "char-code-at", "byte")) && (n == 2)) {
        let s = xar_render_expr(head(args), env, stbl, lang);
        let i = xar_render_expr(head(tail(args)), env, stbl, lang);
        concat("al_at(", s, ", ", i, ")")
    } else if (((hn == "string-length") || (hn == "vec-len") || (hn == "map-len") || (hn == "length") || (hn == "slice-len") || (hn == "i64-vec-len") || (hn == "f32-vec-len") || (hn == "i32-vec-len") || (hn == "u8-vec-len") || (hn == "len")) && (n == 1)) {
        let x = xar_render_expr(head(args), env, stbl, lang);
        if ((lang == "py") || (lang == "js") || (lang == "ts")) {
            concat("al_len(", x, ")")
        } else {
            concat(xar_wrap_recv(x), ".len()")
        }
    } else if al_truthy(xar_str_eq2(hn, "string-append", "cat")) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        if (lang == "rust") {
            concat("concat(", string_join(vals, ", "), ")")
        } else if vals.is_none() {
            "\"\""
        } else if tail(vals).is_none() {
            head(vals)
        } else {
            concat("(", string_join(vals, " + "), ")")
        }
    } else if ((hn == "str") && (n == 1)) {
        let x = xar_render_expr(head(args), env, stbl, lang);
        if (lang == "py") {
            concat("str(", x, ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("String(", x, ")")
        } else {
            concat(xar_wrap_recv(x), ".to_string()")
        }
    } else if (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
        let fn_ = xar_env_lookup_str("string-to-symbol", env, lang);
        let x = xar_render_expr(head(args), env, stbl, lang);
        concat(fn_, "(", x, ")")
    } else if ((hn == "int") && (n == 1)) {
        let x = xar_render_expr(head(args), env, stbl, lang);
        if ((lang == "py") || al_truthy(xar_str_eq2(lang, "js", "ts"))) {
            concat("al_int(", x, ")")
        } else {
            concat("(", xar_wrap_recv(x), " as i64)")
        }
    } else if ((hn == "car") && (n == 1)) {
        concat("head(", xar_render_expr(head(args), env, stbl, lang), ")")
    } else if ((hn == "cdr") && (n == 1)) {
        concat("tail(", xar_render_expr(head(args), env, stbl, lang), ")")
    } else if ((hn == "cadr") && (n == 1)) {
        concat("head(tail(", xar_render_expr(head(args), env, stbl, lang), "))")
    } else if ((hn == "cddr") && (n == 1)) {
        concat("tail(tail(", xar_render_expr(head(args), env, stbl, lang), "))")
    } else if ((hn == "list") && (n == 0)) {
        xar_lit_nil(lang)
    } else if al_truthy(xar_str_eq2(hn, "list", "vec")) {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        if (lang == "rust") {
            concat("vec![", string_join(vals, ", "), "]")
        } else {
            concat("[", string_join(vals, ", "), "]")
        }
    } else if ((hn == "make-map") && (n == 0)) {
        if (lang == "py") {
            "{}"
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            "new Map()"
        } else {
            "Map::new()"
        }
    } else if (hn == "map") {
        xar_render_map_expr(args, env, stbl, lang)
    } else if ((hn == "funcall") && (n >= 1)) {
        let f = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang));
        let rest_vals = xar_render_expr_list(tail(args), env, stbl, lang, None);
        concat(f, "(", string_join(rest_vals, ", "), ")")
    } else if ((hn == "apply") && (n == 2)) {
        let f = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang));
        let a = xar_render_expr(head(tail(args)), env, stbl, lang);
        if (lang == "py") {
            concat(f, "(*", xar_wrap_recv(a), ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat(f, "(...", xar_wrap_recv(a), ")")
        } else {
            concat("apply(", f, ", ", a, ")")
        }
    } else if (hn == "values") {
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("[", string_join(vals, ", "), "]")
        } else if (xar_proper_list_len(vals) == 1) {
            head(vals)
        } else {
            concat("(", string_join(vals, ", "), ")")
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*") || (hn == "mv-let") || (hn == "bind") || (hn == "progn") || (hn == "with-arena") || (hn == "cond") || (hn == "case") || (hn == "match") || (hn == "recv-match") || (hn == "lambda") || (hn == "error") || (hn == "catch-return") || (hn == "return-val")) {
        xar_render_compound_expr(expr, env, stbl, lang)
    } else if ((hn == "mmap-file") || (hn == "f64-vec-axpy") || (hn == "f64-vec-set") || (hn == "f32-vec-set") || (hn == "f32-vec-dot") || (hn == "f32-vec-add") || (hn == "f32-vec-scale") || (hn == "i32-vec-set") || (hn == "i32-vec-add") || (hn == "i32-vec-dot") || (hn == "u8-vec-set") || (hn == "u8-vec-find") || (hn == "xa-jit-sandbox-stats") || (hn == "xa-jit-sandbox-isolated") || (hn == "unix-listen") || (hn == "unix-accept") || (hn == "unix-connect") || (hn == "unix-read-line") || (hn == "unix-write") || (hn == "unix-close")) {
        let fn_ = xar_env_lookup_str(hn, env, lang);
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat(fn_, "(", string_join(vals, ", "), ")")
    } else if al_truthy(xar_adt_ctor_head_p(hn, env, stbl)) {
        let (adt_key, base_key, vmem, tmod) = xar_resolve_adt_var(hn, env, stbl);
        let kw = xar_env_kw(env);
        let vname = xar_lookup_pascal_in(hn, env, stbl, kw, lang);
        let enum_raw = stbl.get(adt_key);
        let enum_key = (if tmod.is_none() { enum_raw } else { concat(tmod, "/", enum_raw) });
        let ctor = (if (lang == "rust") { concat(xar_lookup_pascal_in(enum_key, env, stbl, kw, lang), "::", vname) } else { vname });
        let vals0 = xar_render_expr_list(args, env, stbl, lang, None);
        let vals = (if (lang == "rust") { xar_wrap_rust_box_args(vals0, stbl.get(concat("__adt_self_", base_key)), None) } else { vals0 });
        if ((lang == "rust") && vals.is_none()) {
            ctor
        } else {
            concat(ctor, "(", string_join(vals, ", "), ")")
        }
    } else {
        let fn_ = xar_env_lookup_in(hd.to_string(), env, stbl, lang);
        let vals = xar_render_expr_list(args, env, stbl, lang, None);
        concat(fn_, "(", string_join(vals, ", "), ")")
    }
}

/// Resolve a variant constructor symbol across qualified, module-local, imported, and top-level ADT
/// entries in the symbol table.
pub fn xar_resolve_adt_var(raw: Val, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || stbl.contains_key("__no_adt") || (!stringp(raw))) {
        (None, None, raw, None)
    } else {
        let n = raw.len();
        let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let meml = string_downcase(mem);
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            let bk = concat(tm, "/", meml);
            let ak = concat("__adt_", bk);
            if stbl.contains_key(ak) {
                (ak, bk, mem, tm)
            } else {
                (None, None, raw, None)
            }
        } else {
            let low = string_downcase(raw);
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            if ((!cm.is_none()) && stbl.contains_key(concat("__adt_", cm, "/", low))) {
                let bk = concat(cm, "/", low);
                (concat("__adt_", bk), bk, raw, cm)
            } else {
                let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                if ((!tm.is_none()) && stbl.contains_key(concat("__adt_", tm, "/", low))) {
                    let bk = concat(tm, "/", low);
                    (concat("__adt_", bk), bk, raw, tm)
                } else {
                    let ak = concat("__adt_", low);
                    if stbl.contains_key(ak) {
                        (ak, low, raw, None)
                    } else {
                        (None, None, raw, None)
                    }
                }
            }
        }
    }
}

/// Test whether a call head resolves to a declared ADT variant constructor.
pub fn xar_adt_ctor_head_p(hn: Val, env: Val, stbl: Val) -> Val {
    let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    (!ak.is_none())
}

/// Test whether a bare symbol resolves to a 0-field (unit) ADT variant in the active module scope.
pub fn xar_adt_zero_field_in_p(pat: Val, env: Val, stbl: Val) -> Val {
    if (symbolp(pat) && (!stbl.is_none())) {
        let (ak, bk, _m, _tm) = xar_resolve_adt_var(pat.to_string(), env, stbl);
        ((!ak.is_none()) && stbl.get(bk).is_none())
    } else {
        None
    }
}

/// Test whether a bare symbol is a top-level 0-field ADT variant.
pub fn xar_adt_zero_field_p(pat: Val, stbl: Val) -> Val {
    xar_adt_zero_field_in_p(pat, None, stbl)
}

/// Resolve a struct or ADT variant name to its canonical symbol-table key across module aliases,
/// current module, and imports.
pub fn xar_stbl_resolve_key(hn: Val, env: Val, stbl: Val) -> Val {
    if stbl.is_none() {
        None
    } else {
        let n = hn.len();
        let sl = (if ((hn == "/") || (hn == "fx/") || (hn == "f64/")) { -1 } else { xar_last_slash_loop(hn, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&hn[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&hn[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            let qk = concat(tm, "/", meml);
            if stbl.contains_key(qk) {
                qk
            } else {
                None
            }
        } else {
            let low = string_downcase(hn);
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            if ((!cm.is_none()) && stbl.contains_key(concat(cm, "/", low))) {
                concat(cm, "/", low)
            } else {
                let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                if ((!tm.is_none()) && stbl.contains_key(concat(tm, "/", low))) {
                    concat(tm, "/", low)
                } else if stbl.contains_key(hn) {
                    hn
                } else if stbl.contains_key(low) {
                    low
                } else {
                    None
                }
            }
        }
    }
}

/// Return true if a struct or variant name is registered in the symbol table within the current scope.
pub fn xar_stbl_has_in_p(hn: Val, env: Val, stbl: Val) -> Val {
    (!(xar_stbl_resolve_key(hn, env, stbl)).is_none())
}

/// Fetch the ordered field-name list for a resolved struct or ADT variant from the symbol table.
pub fn xar_stbl_get_fields_in(hn: Val, env: Val, stbl: Val) -> Val {
    let k = xar_stbl_resolve_key(hn, env, stbl);
    if k.is_none() {
        None
    } else {
        stbl.get(k)
    }
}

/// Top-level convenience check testing whether a struct or variant name exists in the symbol table.
pub fn xar_stbl_has_p(hn: Val, stbl: Val) -> Val {
    xar_stbl_has_in_p(hn, None, stbl)
}

/// Top-level convenience lookup returning a struct or variant's field names from the symbol table.
pub fn xar_stbl_get_fields(hn: Val, stbl: Val) -> Val {
    xar_stbl_get_fields_in(hn, None, stbl)
}

/// Top-level expression renderer handling literals, symbols, zero-field ADT constructors, vectors,
/// builtin forms, and indirect calls.
pub fn xar_render_expr(expr: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if expr.is_none() {
        xar_lit_nil(lang)
    } else if al_eq(expr, true) {
        xar_lit_true(lang)
    } else if numberp(expr) {
        xar_render_int_lit(expr, lang)
    } else if f64p(expr) {
        xar_f64_lit(expr, lang)
    } else if stringp(expr) {
        xar_escape_str(expr)
    } else if symbolp(expr) {
        if (xar_env_rmap(env).get(expr.to_string()).is_none() && al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))) {
            let (ak, _bk, _m, tmod) = xar_resolve_adt_var(expr.to_string(), env, stbl);
            let kw = xar_env_kw(env);
            let vname = xar_lookup_pascal_in(expr.to_string(), env, stbl, kw, lang);
            if (lang == "rust") {
                let enum_raw = stbl.get(ak);
                let enum_key = (if tmod.is_none() { enum_raw } else { concat(tmod, "/", enum_raw) });
                concat(xar_lookup_pascal_in(enum_key, env, stbl, kw, lang), "::", vname)
            } else {
                concat(vname, "()")
            }
        } else {
            xar_env_lookup_in(expr.to_string(), env, stbl, lang)
        }
    } else if vecp(expr) {
        let vals = xar_render_expr_list(xar_vec_to_list(expr), env, stbl, lang, None);
        if (lang == "rust") {
            concat("vec![", string_join(vals, ", "), "]")
        } else {
            concat("[", string_join(vals, ", "), "]")
        }
    } else if pairp(expr) {
        let hd = head(expr);
        if symbolp(hd) {
            xar_render_builtin_expr(expr, env, stbl, lang)
        } else {
            let fn_ = xar_wrap_recv(xar_render_expr(hd, env, stbl, lang));
            let vals = xar_render_expr_list(tail(expr), env, stbl, lang, None);
            concat(fn_, "(", string_join(vals, ", "), ")")
        }
    } else {
        xar_lit_nil(lang)
    }
}

/// Expression-mode helper for (match ...) in Python
/// Compile an Alien match pattern into an inline Python boolean test expression for expression-mode
/// `(match ...)`.
pub fn xar_pat_expr_cond_in(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pat.is_none() {
        concat("(", scrut, " is None)")
    } else if al_eq(pat, true) {
        concat("(", scrut, " is True)")
    } else if (numberp(pat) || f64p(pat)) {
        concat("al_equal(", scrut, ", ", xar_num_lit(pat, "py"), ")")
    } else if stringp(pat) {
        concat("(", scrut, " == ", xar_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat("(", scrut, " is None)")
        } else if (nm == "t") {
            concat("(", scrut, " is True)")
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            concat("isinstance(", scrut, ", ", xar_lookup_pascal_in(nm, env, stbl, xar_stbl_kw(stbl, "py"), "py"), ")")
        } else {
            "True"
        }
    } else if (!pairp(pat)) {
        "True"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        concat("al_equal(", scrut, ", ", xar_render_quote(head(tail(pat)), "py"), ")")
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("al_equal(", scrut, ", ", xar_render_quote(pat, "py"), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_pat_or_cond_in(args, scrut, env, stbl, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                concat("(is_pair(", scrut, ") and ", xar_pat_expr_cond_in(head(args), concat("head(", scrut, ")"), env, stbl), " and ", xar_pat_expr_cond_in(head(tail(args)), concat("tail(", scrut, ")"), env, stbl), ")")
            } else {
                "False"
            }
        } else if (hn == "list") {
            xar_pat_list_cond_in(args, scrut, env, stbl)
        } else if (hn == "vec") {
            xar_pat_vec_cond_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            let sname = xar_lookup_pascal_in(hn, env, stbl, xar_stbl_kw(stbl, "py"), "py");
            xar_pat_struct_cond_in(sname, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        } else {
            "False"
        }
    } else {
        "False"
    }
}

/// Convenience wrapper compiling a Python expression-mode pattern test with no active module scope.
pub fn xar_pat_expr_cond(pat: Val, scrut: Val, stbl: Val) -> Val {
    xar_pat_expr_cond_in(pat, scrut, None, stbl)
}

/// Combine sub-pattern tests of an `(or p1 p2 ...)` match pattern into a Python disjunction.
pub fn xar_pat_or_cond_in(pats: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        if acc.is_none() {
            "False"
        } else {
            concat("(", string_join(reverse(acc), " or "), ")")
        }
    } else {
        xar_pat_or_cond_in(tail(pats), scrut, env, stbl, cons(xar_pat_expr_cond_in(head(pats), scrut, env, stbl), acc))
    }
}

/// Compile a `(list p1 ...)` pattern into nested Python `is_pair`/`head`/`tail` checks ending with `is
/// None`.
pub fn xar_pat_list_cond_in(pats: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pats.is_none() {
        concat("(", scrut, " is None)")
    } else {
        concat("(is_pair(", scrut, ") and ", xar_pat_expr_cond_in(head(pats), concat("head(", scrut, ")"), env, stbl), " and ", xar_pat_list_cond_in(tail(pats), concat("tail(", scrut, ")"), env, stbl), ")")
    }
}

/// Compile a `(vec p1 ...)` pattern into a Python `isinstance(..., list)` + length + element test
/// conjunction.
pub fn xar_pat_vec_cond_in(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("isinstance(", scrut, ", list) and len(", scrut, ") == ", n.to_string());
        concat("(", string_join(cons(hdr, reverse(acc)), " and "), ")")
    } else {
        xar_pat_vec_cond_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_pat_expr_cond_in(head(pats), concat(scrut, "[", idx.to_string(), "]"), env, stbl), acc))
    }
}

/// Build Python attribute sub-tests for each non-wildcard field pattern of a struct/variant match.
pub fn xar_pat_struct_fields_cond_in(fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_sanitize_ident(head(fields).to_string(), "py", xar_stbl_kw(stbl, "py"));
        let sub = xar_pat_expr_cond_in(head(args), concat(scrut, ".", f), env, stbl);
        xar_pat_struct_fields_cond_in(tail(fields), tail(args), scrut, env, stbl, (if (sub == "True") { acc } else { cons(sub, acc) }))
    }
}

/// Combine a Python `isinstance(scrut, Class)` check with all field sub-pattern checks.
pub fn xar_pat_struct_cond_in(sname: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let hdr = concat("isinstance(", scrut, ", ", sname, ")");
    let subs = xar_pat_struct_fields_cond_in(fields, args, scrut, env, stbl, None);
    if subs.is_none() {
        hdr
    } else {
        concat("(", string_join(cons(hdr, subs), " and "), ")")
    }
}

/// Extract `(var-sym . access-expr)` bindings from a pattern for expression-mode `match` or `if`-chain
/// lowering.
pub fn xar_pat_collect_binds_in(pat: Val, access: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") || (nm == "nil") || (nm == "t") || al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
            acc
        } else {
            cons(cons(pat, access), acc)
        }
    } else if (!pairp(pat)) {
        acc
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")) || al_eq(head(pat), sym("or")))) {
        acc
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            let hacc = concat("head(", access, ")");
            let tacc = concat("tail(", access, ")");
            xar_pat_collect_binds_in(head(tail(args)), tacc, env, stbl, lang, xar_pat_collect_binds_in(head(args), hacc, env, stbl, lang, acc))
        } else if (hn == "list") {
            xar_pat_collect_list_binds_in(args, access, env, stbl, lang, acc)
        } else if (hn == "vec") {
            xar_pat_collect_vec_binds_in(args, 0, access, env, stbl, lang, acc)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            xar_pat_collect_struct_binds_in(xar_stbl_get_fields_in(hn, env, stbl), args, access, env, stbl, lang, acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Recursively collect variable bindings from each element of a `(list ...)` pattern via `head`/`tail`
/// chains.
pub fn xar_pat_collect_list_binds_in(pats: Val, access: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_pat_collect_list_binds_in(tail(pats), concat("tail(", access, ")"), env, stbl, lang, xar_pat_collect_binds_in(head(pats), concat("head(", access, ")"), env, stbl, lang, acc))
    }
}

/// Recursively collect variable bindings from each indexed slot of a `(vec ...)` pattern.
pub fn xar_pat_collect_vec_binds_in(pats: Val, idx: Val, access: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_pat_collect_vec_binds_in(tail(pats), al_wrap((idx + 1)), access, env, stbl, lang, xar_pat_collect_binds_in(head(pats), concat(access, "[", idx.to_string(), "]"), env, stbl, lang, acc))
    }
}

/// Recursively collect variable bindings from each named field of a struct/variant pattern.
pub fn xar_pat_collect_struct_binds_in(fields: Val, args: Val, access: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        acc
    } else {
        let f = xar_sanitize_ident(head(fields).to_string(), lang, xar_stbl_kw(stbl, lang));
        let facc = concat(access, ".", f);
        xar_pat_collect_struct_binds_in(tail(fields), tail(args), access, env, stbl, lang, xar_pat_collect_binds_in(head(args), facc, env, stbl, lang, acc))
    }
}

/// Pattern variable set helpers (for `or`-pattern shared bindings & expansion)
pub fn xar_pat_bind_vars_in(pat: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") || (nm == "nil") || (nm == "t") || al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
            acc
        } else {
            map_put(acc, nm, true)
        }
    } else if (!pairp(pat)) {
        acc
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        acc
    } else if symbolp(head(pat)) {
        xar_pats_bind_vars_in(tail(pat), env, stbl, acc)
    } else {
        acc
    }
}

pub fn xar_pats_bind_vars_in(ps: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        xar_pats_bind_vars_in(tail(ps), env, stbl, xar_pat_bind_vars_in(head(ps), env, stbl, acc))
    }
}

pub fn xar_map_same_keys_loop(ks: Val, b: Val) -> Val {
    if ks.is_none() {
        true
    } else if (!b.contains_key(head(ks))) {
        None
    } else {
        xar_map_same_keys_loop(tail(ks), b)
    }
}

pub fn xar_map_same_keys_p(a: Val, b: Val) -> Val {
    (if (a.len() == b.len()) { xar_map_same_keys_loop(map_keys(a), b) } else { None })
}

pub fn xar_or_same_vars_loop(ps: Val, v0: Val, env: Val, stbl: Val) -> Val {
    if ps.is_none() {
        true
    } else if (!(al_truthy(xar_map_same_keys_p(v0, xar_pat_bind_vars_in(head(ps), env, stbl, HashMap::new()))))) {
        None
    } else {
        xar_or_same_vars_loop(tail(ps), v0, env, stbl)
    }
}

pub fn xar_or_same_vars_in_p(ps: Val, env: Val, stbl: Val) -> Val {
    if ps.is_none() {
        None
    } else {
        let v0 = xar_pat_bind_vars_in(head(ps), env, stbl, HashMap::new());
        xar_or_same_vars_loop(tail(ps), v0, env, stbl)
    }
}

pub fn xar_shared_add_vars(ks: Val, rmap: Val, shared: Val) -> Val {
    if ks.is_none() {
        shared
    } else {
        let k = head(ks);
        let v = rmap.get(k);
        xar_shared_add_vars(tail(ks), rmap, (if v.is_none() { shared } else { map_put(shared, k, v) }))
    }
}

pub fn xar_pat_has_or_binds_in_p(pat: Val, env: Val, stbl: Val) -> Val {
    if ((!pairp(pat)) || (!symbolp(head(pat)))) {
        None
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        None
    } else if (head(pat).to_string() == "or") {
        ((xar_pats_bind_vars_in(tail(pat), env, stbl, HashMap::new())).len() > 0)
    } else {
        xar_pats_has_or_binds_in_p(tail(pat), env, stbl)
    }
}

pub fn xar_pats_has_or_binds_in_p(ps: Val, env: Val, stbl: Val) -> Val {
    if ps.is_none() {
        None
    } else if al_truthy(xar_pat_has_or_binds_in_p(head(ps), env, stbl)) {
        true
    } else {
        xar_pats_has_or_binds_in_p(tail(ps), env, stbl)
    }
}

pub fn xar_pat_cart_prepend_one(h: Val, tails: Val, acc: Val) -> Val {
    if tails.is_none() {
        reverse(acc)
    } else {
        xar_pat_cart_prepend_one(h, tail(tails), cons(cons(h, head(tails)), acc))
    }
}

pub fn xar_pat_cart_prepend(heads: Val, tails: Val, acc: Val) -> Val {
    if heads.is_none() {
        acc
    } else {
        xar_pat_cart_prepend(tail(heads), tails, xar_append_fast(acc, xar_pat_cart_prepend_one(head(heads), tails, None)))
    }
}

pub fn xar_pat_expand_args(args: Val, env: Val, stbl: Val) -> Val {
    if args.is_none() {
        vec![None]
    } else {
        let h_alts = xar_pat_expand_ors_in(head(args), env, stbl);
        let t_alts = xar_pat_expand_args(tail(args), env, stbl);
        xar_pat_cart_prepend(h_alts, t_alts, None)
    }
}

pub fn xar_pat_wrap_head(hd: Val, combos: Val, acc: Val) -> Val {
    if combos.is_none() {
        reverse(acc)
    } else {
        xar_pat_wrap_head(hd, tail(combos), cons(cons(hd, head(combos)), acc))
    }
}

pub fn xar_pat_expand_or_list(ps: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        xar_pat_expand_or_list(tail(ps), env, stbl, xar_append_fast(acc, xar_pat_expand_ors_in(head(ps), env, stbl)))
    }
}

pub fn xar_pat_expand_ors_in(pat: Val, env: Val, stbl: Val) -> Val {
    if (!(al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)))) {
        vec![pat]
    } else if (head(pat).to_string() == "or") {
        xar_pat_expand_or_list(tail(pat), env, stbl, None)
    } else {
        xar_pat_wrap_head(head(pat), xar_pat_expand_args(tail(pat), env, stbl), None)
    }
}

pub fn xar_or_plain_clauses(alts: Val, body: Val, rem: Val) -> Val {
    if alts.is_none() {
        rem
    } else {
        cons(cons(head(alts), body), xar_or_plain_clauses(tail(alts), body, rem))
    }
}

pub fn xar_negate_cond_list(conds: Val, lang: Val, acc: Val) -> Val {
    if conds.is_none() {
        reverse(acc)
    } else {
        let c = head(conds);
        let nc = (if (lang == "py") { concat("(not ", c, ")") } else { concat("(!", xar_wrap_recv(c), ")") });
        xar_negate_cond_list(tail(conds), lang, cons(nc, acc))
    }
}

pub fn xar_prepend_prev_negs(prev_conds: Val, cond_s: Val, lang: Val) -> Val {
    if prev_conds.is_none() {
        cond_s
    } else {
        let negs = xar_negate_cond_list(reverse(prev_conds), lang, None);
        let sep = (if (lang == "py") { " and " } else { " && " });
        concat("(", string_join(xar_append_fast(negs, vec![cond_s]), sep), ")")
    }
}

/// Split a `match` clause into `(values pattern has-guard guard-expr body-forms)`, handling optional
/// `:when` guards.
pub fn xar_split_match_clause(cl: Val) -> Val {
    if (pairp(cl) && pairp(tail(cl)) && pairp(tail(tail(cl))) && symbolp(head(tail(cl))) && (string_downcase(head(tail(cl)).to_string()) == ":when") && pairp(tail(tail(tail(cl))))) {
        (head(cl), true, head(tail(tail(cl))), tail(tail(tail(cl))))
    } else {
        ((if pairp(cl) { head(cl) } else { sym("_") }), None, None, (if pairp(cl) { tail(cl) } else { vec![None] }))
    }
}

/// Separate a `recv-match` clause list into pattern clauses plus an optional `(:after timeout ...)`
/// fallback.
pub fn xar_split_recv_clauses(clauses: Val, acc_p: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc_p), None, None, None)
    } else {
        let cl = head(clauses);
        if (pairp(cl) && pairp(head(cl)) && symbolp(head(head(cl))) && (string_downcase(head(head(cl)).to_string()) == ":after")) {
            let a0 = head(cl);
            let to_e = (if pairp(tail(a0)) { head(tail(a0)) } else { 0 });
            let abody = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            (reverse(acc_p), true, to_e, abody)
        } else {
            xar_split_recv_clauses(tail(clauses), cons(cl, acc_p))
        }
    }
}

pub fn xar_pat_is_adt_in_p(pat: Val, env: Val, stbl: Val) -> Val {
    if (pairp(pat) && symbolp(head(pat)) && (head(pat).to_string() == "or")) {
        xar_pats_any_adt_in_p(tail(pat), env, stbl)
    } else if (pairp(pat) && symbolp(head(pat)) && al_truthy(xar_adt_ctor_head_p(head(pat).to_string(), env, stbl))) {
        true
    } else if (symbolp(pat) && al_truthy({
    let sn = string_downcase(pat.to_string());
    (if (!(sn == "_")) { (if (!(sn == "else")) { (if (!(sn == "t")) { (if (!(sn == "nil")) { xar_adt_ctor_head_p(pat.to_string(), env, stbl) } else { None }) } else { None }) } else { None }) } else { None })
})) {
        true
    } else {
        None
    }
}

pub fn xar_pats_any_adt_in_p(ps: Val, env: Val, stbl: Val) -> Val {
    if ps.is_none() {
        None
    } else if al_truthy(xar_pat_is_adt_in_p(head(ps), env, stbl)) {
        true
    } else {
        xar_pats_any_adt_in_p(tail(ps), env, stbl)
    }
}

/// Detect whether any clause in a `match` discriminates on an ADT variant (so bare `t` acts as a
/// wildcard fallback rather than boolean true).
pub fn xar_match_adt_in_p(clauses: Val, env: Val, stbl: Val) -> Val {
    if (clauses.is_none() || stbl.is_none()) {
        None
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xar_match_adt_in_p(tail(clauses), env, stbl)
        } else if al_truthy(xar_pat_is_adt_in_p(head(cl), env, stbl)) {
            true
        } else {
            xar_match_adt_in_p(tail(clauses), env, stbl)
        }
    }
}

/// Top-level wrapper checking whether a `match` clause list matches on ADT variants.
pub fn xar_match_adt_p(clauses: Val, stbl: Val) -> Val {
    xar_match_adt_in_p(clauses, None, stbl)
}

pub fn xar_py_wrap_pat_guard(bnds: Val, guard: Val, env: Val, stbl: Val) -> Val {
    if bnds.is_none() {
        xar_render_cond(guard, env, stbl, "py")
    } else {
        let (ps, as_, env2) = xar_py_pat_binds_prep(bnds, env, None, None);
        let gstr = xar_render_cond(guard, env2, stbl, "py");
        concat("(lambda ", string_join(ps, ", "), ": ", gstr, ")(", string_join(as_, ", "), ")")
    }
}

pub fn xar_py_match_expr_or_alts(mv: Val, alts: Val, guard: Val, body: Val, rem: Val, env: Val, stbl: Val, is_adt: Val, prev_conds: Val) -> Val {
    if alts.is_none() {
        xar_py_match_expr_loop(mv, rem, env, stbl, is_adt)
    } else {
        let pat = head(alts);
        let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
        let cond_s = (if al_truthy(is_wild) { "True" } else { xar_pat_expr_cond_in(pat, mv, env, stbl) });
        let bnds = (if al_truthy(is_wild) { None } else { reverse(xar_pat_collect_binds_in(pat, mv, env, stbl, "py", None)) });
        let b_expr = xar_py_wrap_pat_binds(bnds, body, env, stbl);
        let g_expr = xar_py_wrap_pat_guard(bnds, guard, env, stbl);
        let c1 = (if (cond_s == "True") { g_expr } else { concat("(", cond_s, " and ", g_expr, ")") });
        let full_cond = xar_prepend_prev_negs(prev_conds, c1, "py");
        concat("(", b_expr, " if ", full_cond, " else ", xar_py_match_expr_or_alts(mv, tail(alts), guard, body, rem, env, stbl, is_adt, cons(cond_s, prev_conds)), ")")
    }
}

/// Lower expression-position `(match ...)` in Python into nested ternary expressions with optional
/// `:when` guards and pattern bindings.
pub fn xar_py_match_expr_loop(mv: Val, clauses: Val, env: Val, stbl: Val, is_adt: Val) -> Val {
    if clauses.is_none() {
        "None"
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_py_match_expr_loop(mv, rem, env, stbl, is_adt)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)) {
                let alts = xar_pat_expand_ors_in(pat, env, stbl);
                if al_truthy(has_g) {
                    xar_py_match_expr_or_alts(mv, alts, guard, body, rem, env, stbl, is_adt, None)
                } else {
                    xar_py_match_expr_loop(mv, xar_or_plain_clauses(alts, body, rem), env, stbl, is_adt)
                }
            } else {
                let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
                let cond_s = (if al_truthy(is_wild) { "True" } else { xar_pat_expr_cond_in(pat, mv, env, stbl) });
                let bnds = (if al_truthy(is_wild) { None } else { reverse(xar_pat_collect_binds_in(pat, mv, env, stbl, "py", None)) });
                let b_expr = xar_py_wrap_pat_binds(bnds, body, env, stbl);
                let g_expr = (if al_truthy(has_g) { xar_py_wrap_pat_guard(bnds, guard, env, stbl) } else { None });
                let full_cond = (if (!al_truthy(has_g)) { cond_s } else { (if (cond_s == "True") { g_expr } else { concat("(", cond_s, " and ", g_expr, ")") }) });
                if ((!al_truthy(has_g)) && (cond_s == "True")) {
                    b_expr
                } else {
                    concat("(", b_expr, " if ", full_cond, " else ", xar_py_match_expr_loop(mv, rem, env, stbl, is_adt), ")")
                }
            }
        }
    }
}

/// Lower expression-position `(recv-match ...)` in Python using `recv()` or `recv_timeout(...)` with
/// an `:after` timeout branch.
pub fn xar_py_recv_match_expr(args: Val, env: Val, stbl: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(args, None);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    if (!al_truthy(has_after)) {
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "py", true);
        let body_s = xar_py_match_expr_loop(mv, pcls, env2, stbl, is_adt);
        concat("(lambda ", mv, ": ", body_s, ")(recv())")
    } else {
        let (msgv, env1) = xar_env_alloc(sym("__xar_msg"), env, "py", true);
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env1, "py", true);
        let tstr = xar_render_expr(to_e, env, stbl, "py");
        let a_expr = xar_render_progn_expr(abody, env1, stbl, "py");
        let m_expr = (if pcls.is_none() { "None" } else { xar_py_match_expr_loop(mv, pcls, env2, stbl, is_adt) });
        let val_expr = (if pcls.is_none() { "None" } else { concat("(lambda ", mv, ": ", m_expr, ")(", msgv, "[1])") });
        concat("(lambda ", msgv, ": (", a_expr, " if (", msgv, " is None) else ", val_expr, "))(recv_timeout(", tstr, "))")
    }
}

/// Wrap a Python expression-mode match body or guard in an immediately invoked lambda binding
/// extracted pattern variables.
pub fn xar_py_wrap_pat_binds(bnds: Val, body: Val, env: Val, stbl: Val) -> Val {
    if bnds.is_none() {
        xar_render_progn_expr(body, env, stbl, "py")
    } else {
        let (ps, as_, env2) = xar_py_pat_binds_prep(bnds, env, None, None);
        let bstr = xar_render_progn_expr(body, env2, stbl, "py");
        concat("(lambda ", string_join(ps, ", "), ": ", bstr, ")(", string_join(as_, ", "), ")")
    }
}

/// Allocate fresh Python parameter names for extracted `(sym . access-expr)` pattern bindings.
pub fn xar_py_pat_binds_prep(bnds: Val, env: Val, acc_ps: Val, acc_as: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_ps), reverse(acc_as), env)
    } else {
        let sym_2 = head(head(bnds));
        let aexpr = tail(head(bnds));
        let (nm, env2) = xar_env_alloc(sym_2, env, "py", true);
        xar_py_pat_binds_prep(tail(bnds), env2, cons(nm, acc_ps), cons(aexpr, acc_as))
    }
}

/// Python 3.10+ native `match` statement pattern compiler
/// Test whether a pattern symbol is a variable binder rather than `_`, `nil`, `t`, or a 0-field ADT variant (a
/// top-level `else` head was already normalized to `_`).
pub fn xar_py_pat_is_var_in_p(pat: Val, env: Val, stbl: Val) -> Val {
    (if symbolp(pat) { {
    let nm = pat.to_string();
    ((!(nm == "_")) && ((!(nm == "nil")) && ((!(nm == "t")) && (!(al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)))))))
} } else { None })
}

/// Check whether a pattern binds any variables (used to disallow binding inside Python `or`
/// sub-patterns).
pub fn xar_py_pat_has_binds_in_p(pat: Val, env: Val, stbl: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        None
    } else if symbolp(pat) {
        xar_py_pat_is_var_in_p(pat, env, stbl)
    } else if (!pairp(pat)) {
        None
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        None
    } else if symbolp(head(pat)) {
        xar_py_pats_any_bind_in_p(tail(pat), env, stbl)
    } else {
        None
    }
}

/// Return true if any pattern in a list binds a variable.
pub fn xar_py_pats_any_bind_in_p(ps: Val, env: Val, stbl: Val) -> Val {
    if ps.is_none() {
        None
    } else if al_truthy(xar_py_pat_has_binds_in_p(head(ps), env, stbl)) {
        true
    } else {
        xar_py_pats_any_bind_in_p(tail(ps), env, stbl)
    }
}

/// Flatten nested (cons p1 (cons p2 ... tail)) for Python PEP 634 sequence patterns.
/// Returns (values heads-list tail-pat ok-p). Valid PEP 634 tails: nil, 'nil, (list ...), _, else, or bare var.
pub fn xar_py_cons_flatten(pat: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (pairp(pat) && symbolp(head(pat)) && (head(pat).to_string() == "cons") && (xar_proper_list_len(tail(pat)) == 2)) {
        xar_py_cons_flatten(head(tail(tail(pat))), env, stbl, cons(head(tail(pat)), acc))
    } else if (pat.is_none() || (symbolp(pat) && (pat.to_string() == "nil")) || (pairp(pat) && symbolp(head(pat)) && al_eq(head(pat), sym("quote")) && head(tail(pat)).is_none())) {
        (reverse(acc), None, true)
    } else if (pairp(pat) && symbolp(head(pat)) && (head(pat).to_string() == "list") && al_truthy(xar_proper_list_p(tail(pat)))) {
        (xar_append_fast(reverse(acc), tail(pat)), None, true)
    } else if (symbolp(pat) && (pat.to_string() == "_")) {
        (reverse(acc), sym("_"), true)
    } else if al_truthy(xar_py_pat_is_var_in_p(pat, env, stbl)) {
        (reverse(acc), pat, true)
    } else {
        (None, None, None)
    }
}

/// Python PEP 634 `case 0:` / `case 1:` / `case 1.0:` uses `==`, conflating bool/int/float.
/// Reject bare and quoted numeric literals here so Python falls back to the `al_equal` if-chain!
/// Check whether a pattern can be compiled directly to a Python 3.10+ `match`/`case` pattern without
/// losing semantics or irrefutability rules.
pub fn xar_py_pat_can_match_in_p(pat: Val, env: Val, stbl: Val, is_last: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || stringp(pat)) {
        true
    } else if (numberp(pat) || f64p(pat)) {
        None
    } else if symbolp(pat) {
        let nm = pat.to_string();
        (if (nm == "_") { true } else { (if (nm == "nil") { true } else { (if (nm == "t") { true } else { al_or(xar_adt_zero_field_in_p(pat, env, stbl), || is_last) }) }) })
    } else if (!pairp(pat)) {
        None
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        (symbolp(head(tail(pat))) || (head(tail(pat)).is_none() || (al_eq(head(tail(pat)), true) || stringp(head(tail(pat))))))
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        None
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            (if al_truthy(xar_or_same_vars_in_p(args, env, stbl)) { (if al_truthy(xar_py_pats_no_quote_p(args)) { xar_py_pats_can_match_in_p(args, env, stbl, is_last) } else { None }) } else { None })
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                let (heads, _tail, ok_f) = xar_py_cons_flatten(pat, env, stbl, None);
                (if al_truthy(ok_f) { xar_py_pats_can_match_in_p(heads, env, stbl, true) } else { None })
            } else {
                None
            }
        } else if al_truthy(xar_str_eq2(hn, "list", "vec")) {
            xar_py_pats_can_match_in_p(args, env, stbl, true)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            (if (xar_proper_list_len(args) == xar_proper_list_len(xar_stbl_get_fields_in(hn, env, stbl))) { xar_py_pats_can_match_in_p(args, env, stbl, true) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify that every sub-pattern in a list is eligible for Python native `match`/`case` compilation.
pub fn xar_py_pats_can_match_in_p(ps: Val, env: Val, stbl: Val, is_last: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(xar_py_pat_can_match_in_p(head(ps), env, stbl, is_last)) {
        xar_py_pats_can_match_in_p(tail(ps), env, stbl, is_last)
    } else {
        None
    }
}

/// Reject quoted symbols inside Python `or` patterns since they require guard temporaries unsupported
/// across `|` alternatives.
pub fn xar_py_pats_no_quote_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else {
        let p = head(ps);
        if (pairp(p) && symbolp(head(p)) && al_eq(head(p), sym("quote")) && symbolp(head(tail(p)))) {
            None
        } else if pairp(p) {
            (if al_truthy(xar_py_pats_no_quote_p(p)) { xar_py_pats_no_quote_p(tail(ps)) } else { None })
        } else {
            xar_py_pats_no_quote_p(tail(ps))
        }
    }
}

/// Determine whether an entire `(match ...)` can use Python 3.10+ native `match`/`case`, falling back
/// to `if`/`elif` otherwise.
pub fn xar_py_match_all_ok_in_p(clauses: Val, env: Val, stbl: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let (pat, has_g, _g, _b) = xar_split_match_clause(cl);
            if al_truthy(xar_py_pat_can_match_in_p(pat, env, stbl, (if rem.is_none() { true } else { has_g }))) {
                xar_py_match_all_ok_in_p(rem, env, stbl)
            } else {
                None
            }
        }
    }
}

/// Allocate an unused `_xa_mN` temporary identifier for guarding quoted-symbol patterns in Python
/// `match`.
pub fn xar_py_fresh_temp(gid: Val, env: Val) -> Val {
    let used = xar_env_used(env);
    let cand = concat("_xa_m", gid.to_string());
    if used.contains_key(cand) {
        xar_py_fresh_temp(al_wrap((gid + 1)), env)
    } else {
        let nenv = vec![xar_env_rmap(env), map_put(used, cand, true), xar_env_kw(env), xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)];
        (cand, nenv, al_wrap((gid + 1)))
    }
}

pub fn xar_str_list_has_p(xs: Val, s: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == s) {
        true
    } else {
        xar_str_list_has_p(tail(xs), s)
    }
}

pub fn xar_py_star_norm_lines(svs: Val, lvl: Val, acc: Val) -> Val {
    if svs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(svs);
        xar_py_star_norm_lines(tail(svs), lvl, cons(concat(xar_indent(lvl), v, " = ", v, " or None\n"), acc))
    }
}

pub fn xar_py_star_guard_args(svs: Val, acc: Val) -> Val {
    if svs.is_none() {
        reverse(acc)
    } else {
        xar_py_star_guard_args(tail(svs), cons(concat("(", head(svs), " or None)"), acc))
    }
}

/// Compile Python `match` pattern -> (values pat-str guards-rev star-vars-rev env gid)
/// `shared` maps bound symbol names from earlier `or` alternatives to their already-allocated rendered names.
/// `stars` collects capture variable names bound via `*rest` so empty `[]` is normalized to `None` (Alien `nil`).
pub fn xar_py_compile_pat_in(pat: Val, env: Val, stbl: Val, guards: Val, stars: Val, gid: Val, shared: Val) -> Val {
    if pat.is_none() {
        ("None", guards, stars, env, gid)
    } else if al_eq(pat, true) {
        ("True", guards, stars, env, gid)
    } else if (numberp(pat) || f64p(pat)) {
        (xar_num_lit(pat, "py"), guards, stars, env, gid)
    } else if stringp(pat) {
        (xar_escape_str(pat), guards, stars, env, gid)
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "_") {
            ("_", guards, stars, env, gid)
        } else if (nm == "nil") {
            ("None", guards, stars, env, gid)
        } else if (nm == "t") {
            ("True", guards, stars, env, gid)
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            (concat(xar_lookup_pascal_in(nm, env, stbl, xar_stbl_kw(stbl, "py"), "py"), "()"), guards, stars, env, gid)
        } else if ((!shared.is_none()) && shared.contains_key(nm)) {
            (shared.get(nm), guards, stars, env, gid)
        } else {
            let (vn, env2) = xar_env_alloc(pat, env, "py", true);
            (vn, guards, stars, env2, gid)
        }
    } else if (pairp(pat) && symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        let qv = head(tail(pat));
        if qv.is_none() {
            ("None", guards, stars, env, gid)
        } else if al_eq(qv, true) {
            ("True", guards, stars, env, gid)
        } else if (numberp(qv) || f64p(qv)) {
            (xar_num_lit(qv, "py"), guards, stars, env, gid)
        } else if stringp(qv) {
            (xar_escape_str(qv), guards, stars, env, gid)
        } else {
            let (gv, env2, gid2) = xar_py_fresh_temp(gid, env);
            let gcond = concat(gv, " == ", xar_render_quote(qv, "py"));
            (gv, cons(gcond, guards), stars, env2, gid2)
        }
    } else if (pairp(pat) && symbolp(head(pat))) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            if args.is_none() {
                ("_", guards, stars, env, gid)
            } else {
                let (p0, g1, s1, env1, gid1) = xar_py_compile_pat_in(head(args), env, stbl, guards, stars, gid, shared);
                let v0 = xar_pat_bind_vars_in(head(args), env, stbl, HashMap::new());
                let or_sh = xar_shared_add_vars(map_keys(v0), xar_env_rmap(env1), (if shared.is_none() { HashMap::new() } else { shared }));
                let (ps, g2, s2, env2, gid2) = xar_py_compile_pat_list_in(tail(args), env1, stbl, g1, s1, gid1, or_sh, vec![p0]);
                (string_join(ps, " | "), g2, s2, env2, gid2)
            }
        } else if (hn == "cons") {
            let (heads, tail_pat, _ok) = xar_py_cons_flatten(pat, env, stbl, None);
            let (ps, g1, s1, env1, gid1) = xar_py_compile_pat_list_in(heads, env, stbl, guards, stars, gid, shared, None);
            if tail_pat.is_none() {
                (concat("[", string_join(ps, ", "), "]"), g1, s1, env1, gid1)
            } else {
                let (tstr, g2, s2, env2, gid2) = xar_py_compile_pat_in(tail_pat, env1, stbl, g1, s1, gid1, shared);
                let is_w = (tstr == "_");
                let rest_p = (if al_truthy(is_w) { "*_" } else { concat("*", tstr) });
                let s3 = (if (al_truthy(is_w) || al_truthy(xar_str_list_has_p(s2, tstr))) { s2 } else { cons(tstr, s2) });
                (concat("[", string_join(xar_append_fast(ps, vec![rest_p]), ", "), "]"), g2, s3, env2, gid2)
            }
        } else if (hn == "list") {
            if args.is_none() {
                ("None", guards, stars, env, gid)
            } else {
                let (ps, g2, s2, env2, gid2) = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None);
                (concat("[", string_join(ps, ", "), "]"), g2, s2, env2, gid2)
            }
        } else if (hn == "vec") {
            let (ps, g2, s2, env2, gid2) = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None);
            (concat("[", string_join(ps, ", "), "]"), g2, s2, env2, gid2)
        } else {
            let sname = xar_lookup_pascal_in(hn, env, stbl, xar_stbl_kw(stbl, "py"), "py");
            let (ps, g2, s2, env2, gid2) = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None);
            (concat(sname, "(", string_join(ps, ", "), ")"), g2, s2, env2, gid2)
        }
    } else {
        ("_", guards, stars, env, gid)
    }
}

/// Compile a list of sub-patterns for Python native `match`, threading guard expressions, lexical env,
/// and temp IDs.
pub fn xar_py_compile_pat_list_in(pats: Val, env: Val, stbl: Val, guards: Val, stars: Val, gid: Val, shared: Val, acc: Val) -> Val {
    if pats.is_none() {
        (reverse(acc), guards, stars, env, gid)
    } else {
        let (ps, g2, s2, env2, gid2) = xar_py_compile_pat_in(head(pats), env, stbl, guards, stars, gid, shared);
        xar_py_compile_pat_list_in(tail(pats), env2, stbl, g2, s2, gid2, shared, cons(ps, acc))
    }
}

pub fn xar_py_compile_pat(pat: Val, env: Val, stbl: Val, guards: Val, gid: Val) -> Val {
    xar_py_compile_pat_in(pat, env, stbl, guards, None, gid, None)
}

/// Emit Python 3.10+ `case <pat> [if <guards>]:` blocks for every clause of a native `match`
/// statement.
pub fn xar_render_py_match_clauses(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_adt: Val, acc: Val) -> Val {
    if clauses.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_py_match_clauses(rem, mode, lvl, env, stbl, is_adt, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
            let (pstr, guards0, stars0, env2, _gid) = (if al_truthy(is_wild) { ("_", None, None, env, 0) } else { xar_py_compile_pat(pat, env, stbl, None, 0) });
            let svs = reverse(stars0);
            let g0 = (if al_truthy(has_g) { xar_render_cond(guard, env2, stbl, "py") } else { None });
            let g1 = (if (al_truthy(has_g) && (!svs.is_none())) { concat("(lambda ", string_join(svs, ", "), ": ", g0, ")(", string_join(xar_py_star_guard_args(svs, None), ", "), ")") } else { g0 });
            let guards = (if al_truthy(has_g) { cons(g1, guards0) } else { guards0 });
            let pad = xar_indent(lvl);
            let gstr = (if guards.is_none() { "" } else { concat(" if ", string_join(reverse(guards), " and ")) });
            let hdr = concat(pad, "case ", pstr, gstr, ":\n");
            let norm_s = xar_py_star_norm_lines(svs, al_wrap((lvl + 1)), None);
            let b1 = (if raw_body.is_none() { vec![None] } else { raw_body });
            let bstr = concat(norm_s, xar_render_stmts(b1, mode, al_wrap((lvl + 1)), env2, stbl, "py", None));
            xar_render_py_match_clauses(rem, mode, lvl, env, stbl, is_adt, cons(bstr, cons(hdr, acc)))
        }
    }
}

/// JS/TS/Py-fallback `match` via clean if/else if/else chain
/// Compile an Alien match pattern into a JS/TS/Rust-fallback boolean condition expression against the
/// scrutinee.
pub fn xar_js_pat_cond_in(pat: Val, scrut: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if pat.is_none() {
        concat("(", scrut, " === null)")
    } else if al_eq(pat, true) {
        concat("(", scrut, " === true)")
    } else if (numberp(pat) || f64p(pat)) {
        concat("(", scrut, " === ", xar_num_lit(pat, lang), ")")
    } else if stringp(pat) {
        concat("(", scrut, " === ", xar_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat("(", scrut, " === null)")
        } else if (nm == "t") {
            concat("(", scrut, " === true)")
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            xar_js_pat_struct_in(nm, None, None, scrut, env, stbl, lang)
        } else {
            "true"
        }
    } else if (!pairp(pat)) {
        "true"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        concat("(", scrut, " === ", xar_render_quote(head(tail(pat)), lang), ")")
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("(", scrut, " === ", xar_render_quote(pat, lang), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_js_pat_or_in(args, scrut, env, stbl, lang, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                concat("(isPair(", scrut, ") && ", xar_js_pat_cond_in(head(args), concat("head(", scrut, ")"), env, stbl, lang), " && ", xar_js_pat_cond_in(head(tail(args)), concat("tail(", scrut, ")"), env, stbl, lang), ")")
            } else {
                "false"
            }
        } else if (hn == "list") {
            xar_js_pat_list_in(args, scrut, env, stbl, lang)
        } else if (hn == "vec") {
            xar_js_pat_vec_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, lang, None)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            xar_js_pat_struct_in(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl, lang)
        } else {
            "false"
        }
    } else {
        "false"
    }
}

/// Convenience wrapper compiling a JS/TS pattern condition without an active module scope.
pub fn xar_js_pat_cond(pat: Val, scrut: Val, stbl: Val, lang: Val) -> Val {
    xar_js_pat_cond_in(pat, scrut, None, stbl, lang)
}

/// Combine sub-pattern tests of an `(or ...)` pattern into a `||` disjunction for `if`-chain lowering.
pub fn xar_js_pat_or_in(pats: Val, scrut: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if pats.is_none() {
        if acc.is_none() {
            "false"
        } else {
            concat("(", string_join(reverse(acc), " || "), ")")
        }
    } else {
        xar_js_pat_or_in(tail(pats), scrut, env, stbl, lang, cons(xar_js_pat_cond_in(head(pats), scrut, env, stbl, lang), acc))
    }
}

/// Compile a `(list ...)` pattern into nested `isPair`/`head`/`tail` checks terminated by `=== null`.
pub fn xar_js_pat_list_in(pats: Val, scrut: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if pats.is_none() {
        concat("(", scrut, " === null)")
    } else {
        concat("(isPair(", scrut, ") && ", xar_js_pat_cond_in(head(pats), concat("head(", scrut, ")"), env, stbl, lang), " && ", xar_js_pat_list_in(tail(pats), concat("tail(", scrut, ")"), env, stbl, lang), ")")
    }
}

/// Compile a `(vec ...)` pattern into an `Array.isArray` + exact-length + per-index check conjunction.
pub fn xar_js_pat_vec_in(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("Array.isArray(", scrut, ") && ", scrut, ".length === ", n.to_string());
        concat("(", string_join(cons(hdr, reverse(acc)), " && "), ")")
    } else {
        xar_js_pat_vec_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, lang, cons(xar_js_pat_cond_in(head(pats), concat(scrut, "[", idx.to_string(), "]"), env, stbl, lang), acc))
    }
}

/// Build field-access sub-conditions for every non-trivial field pattern of a struct or ADT match in
/// JS/TS.
pub fn xar_js_pat_struct_fields_in(fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_sanitize_ident(head(fields).to_string(), lang, xar_stbl_kw(stbl, lang));
        let sub = xar_js_pat_cond_in(head(args), concat(scrut, ".", f), env, stbl, lang);
        xar_js_pat_struct_fields_in(tail(fields), tail(args), scrut, env, stbl, lang, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

/// Compile a struct or ADT variant test using the collision-free discriminant tag for ADTs or
/// `isStruct(...)` for structs.
pub fn xar_js_pat_struct_in(hn: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (adt_key, _bk, _m, tmod) = xar_resolve_adt_var(hn, env, stbl);
    let kw = xar_stbl_kw(stbl, lang);
    let hdr = (if (!adt_key.is_none()) { {
    let tlow = stbl.get(adt_key);
    let dkey = (if tmod.is_none() { tlow } else { concat(tmod, "/", tlow) });
    let dt = stbl.get(concat("__adt_dtag_", dkey));
    let dtag = (if dt.is_none() { "tag" } else { dt });
    let tag_s = xar_lookup_pascal_in(hn, env, stbl, kw, lang);
    concat("(", scrut, " !== null && typeof ", scrut, " === \"object\" && ", scrut, ".", dtag, " === ", xar_escape_str(tag_s), ")")
} } else { {
    let sname = xar_lookup_pascal_in(hn, env, stbl, kw, lang);
    concat("isStruct(", scrut, ", ", xar_escape_str(sname), ")")
} });
    let subs = xar_js_pat_struct_fields_in(fields, args, scrut, env, stbl, lang, None);
    if subs.is_none() {
        hdr
    } else {
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    }
}

/// Dedicated Rust predicate renderer for non-ADT `if`-chain match fallback (never emits JS syntax!)
pub fn xar_rust_and_parts(parts: Val) -> Val {
    if parts.is_none() {
        "true"
    } else if tail(parts).is_none() {
        head(parts)
    } else {
        concat("(", string_join(parts, " && "), ")")
    }
}

pub fn xar_rust_keep_nontrivial(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_rust_keep_nontrivial(tail(xs), (if (head(xs) == "true") { acc } else { cons(head(xs), acc) }))
    }
}

pub fn xar_rust_pat_cond_in(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pat.is_none() {
        concat(xar_wrap_recv(scrut), ".is_none()")
    } else if al_eq(pat, true) {
        concat("(", scrut, " == true)")
    } else if (numberp(pat) || f64p(pat)) {
        concat("(", scrut, " == ", xar_num_lit(pat, "rust"), ")")
    } else if stringp(pat) {
        concat("(", scrut, " == ", xar_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat(xar_wrap_recv(scrut), ".is_none()")
        } else if (nm == "t") {
            concat("(", scrut, " == true)")
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            xar_rust_pat_struct_in(nm, None, None, scrut, env, stbl)
        } else {
            "true"
        }
    } else if (!pairp(pat)) {
        "true"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        concat("(", scrut, " == ", xar_render_quote(head(tail(pat)), "rust"), ")")
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("(", scrut, " == ", xar_render_quote(pat, "rust"), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_rust_pat_or_in(args, scrut, env, stbl, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                let c0 = xar_rust_pat_cond_in(head(args), concat("head(", scrut, ")"), env, stbl);
                let c1 = xar_rust_pat_cond_in(head(tail(args)), concat("tail(", scrut, ")"), env, stbl);
                let ps = xar_rust_keep_nontrivial(vec![concat("is_pair(", scrut, ")"), c0, c1], None);
                xar_rust_and_parts(ps)
            } else {
                "false"
            }
        } else if (hn == "list") {
            xar_rust_pat_list_in(args, scrut, env, stbl)
        } else if (hn == "vec") {
            xar_rust_pat_vec_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            xar_rust_pat_struct_in(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        } else {
            "false"
        }
    } else {
        "false"
    }
}

pub fn xar_rust_pat_or_in(pats: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        if acc.is_none() {
            "false"
        } else {
            concat("(", string_join(reverse(acc), " || "), ")")
        }
    } else {
        xar_rust_pat_or_in(tail(pats), scrut, env, stbl, cons(xar_rust_pat_cond_in(head(pats), scrut, env, stbl), acc))
    }
}

pub fn xar_rust_pat_list_in(pats: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pats.is_none() {
        concat(xar_wrap_recv(scrut), ".is_none()")
    } else {
        let c0 = xar_rust_pat_cond_in(head(pats), concat("head(", scrut, ")"), env, stbl);
        let c1 = xar_rust_pat_list_in(tail(pats), concat("tail(", scrut, ")"), env, stbl);
        let ps = xar_rust_keep_nontrivial(vec![concat("is_pair(", scrut, ")"), c0, c1], None);
        xar_rust_and_parts(ps)
    }
}

pub fn xar_rust_pat_vec_in(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("is_vec(", scrut, ") && ", xar_wrap_recv(scrut), ".len() == ", n.to_string());
        let subs = xar_rust_keep_nontrivial(reverse(acc), None);
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    } else {
        xar_rust_pat_vec_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_rust_pat_cond_in(head(pats), concat(scrut, "[", idx.to_string(), "]"), env, stbl), acc))
    }
}

pub fn xar_rust_pat_struct_fields_in(fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_sanitize_ident(head(fields).to_string(), "rust", xar_stbl_kw(stbl, "rust"));
        let sub = xar_rust_pat_cond_in(head(args), concat(scrut, ".", f), env, stbl);
        xar_rust_pat_struct_fields_in(tail(fields), tail(args), scrut, env, stbl, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

pub fn xar_rust_pat_struct_in(hn: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let (adt_key, _bk, _m, tmod) = xar_resolve_adt_var(hn, env, stbl);
    let kw = xar_stbl_kw(stbl, "rust");
    let hdr = (if (!adt_key.is_none()) { {
    let enum_raw = stbl.get(adt_key);
    let enum_key = (if tmod.is_none() { enum_raw } else { concat(tmod, "/", enum_raw) });
    let vname = xar_lookup_pascal_in(hn, env, stbl, kw, "rust");
    let ename = xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust");
    if fields.is_none() {
        concat("matches!(", scrut, ", ", ename, "::", vname, ")")
    } else {
        concat("matches!(", scrut, ", ", ename, "::", vname, "(..))")
    }
} } else { {
    let sname = xar_lookup_pascal_in(hn, env, stbl, kw, "rust");
    concat("is_struct(", scrut, ", ", xar_escape_str(sname), ")")
} });
    let subs = xar_rust_pat_struct_fields_in(fields, args, scrut, env, stbl, None);
    if subs.is_none() {
        hdr
    } else {
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    }
}

/// Emit local variable binding statements (`nm = expr` / `const nm = expr` / `let nm = expr`) for a
/// matched branch's extracted fields.
pub fn xar_emit_pat_binds(bnds: Val, lvl: Val, env: Val, lang: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let sym_2 = head(head(bnds));
        let aexpr = tail(head(bnds));
        let pad = xar_lang_indent(lang, lvl);
        let (nm, env2) = xar_env_alloc(sym_2, env, lang, true);
        let line = (if (lang == "py") { concat(pad, nm, " = ", aexpr, "\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, "const ", nm, " = ", aexpr, ";\n") } else { concat(pad, "let ", nm, " = ", aexpr, ";\n") }) });
        xar_emit_pat_binds(tail(bnds), lvl, env2, lang, cons(line, acc))
    }
}

/// Pair bound guard parameter names with their scrutinee access expressions for inline guard
/// evaluation.
pub fn xar_collect_guard_bind_parts(bnds: Val, env2: Val, lang: Val, acc_p: Val, acc_a: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_p), reverse(acc_a))
    } else {
        let b = head(bnds);
        let nm = xar_env_lookup(head(b), env2, lang);
        let ax = tail(b);
        xar_collect_guard_bind_parts(tail(bnds), env2, lang, cons(nm, acc_p), cons(ax, acc_a))
    }
}

/// Render a `:when` guard expression, wrapping it in an immediately invoked lambda/closure when the
/// guard references pattern binders.
pub fn xar_render_guard_with_binds(guard: Val, bnds: Val, env2: Val, stbl: Val, lang: Val) -> Val {
    let gstr = xar_render_cond(guard, env2, stbl, lang);
    if bnds.is_none() {
        gstr
    } else {
        let (pnames, accs) = xar_collect_guard_bind_parts(bnds, env2, lang, None, None);
        if (lang == "py") {
            concat("(lambda ", string_join(pnames, ", "), ": ", gstr, ")(", string_join(accs, ", "), ")")
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat("((", string_join(pnames, ", "), ") => ", gstr, ")(", string_join(accs, ", "), ")")
        } else {
            concat("(|", string_join(pnames, ", "), "| ", gstr, ")(", string_join(accs, ", "), ")")
        }
    }
}

pub fn xar_if_pat_cond(pat: Val, scrut: Val, env: Val, stbl: Val, lang: Val, is_wild: Val) -> Val {
    if al_truthy(is_wild) {
        if (lang == "py") {
            "True"
        } else {
            "true"
        }
    } else if (lang == "py") {
        xar_pat_expr_cond_in(pat, scrut, env, stbl)
    } else if (lang == "rust") {
        xar_rust_pat_cond_in(pat, scrut, env, stbl)
    } else {
        xar_js_pat_cond_in(pat, scrut, env, stbl, lang)
    }
}

pub fn xar_render_if_match_or_guarded(scrut: Val, alts: Val, guard: Val, body: Val, rem: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, first: Val, is_adt: Val, prev_conds: Val, acc: Val) -> Val {
    if alts.is_none() {
        xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, first, is_adt, acc)
    } else {
        let pat = head(alts);
        let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
        let cond_base = xar_if_pat_cond(pat, scrut, env, stbl, lang, is_wild);
        let base_true = xar_str_eq2(cond_base, "True", "true");
        let pad = xar_lang_indent(lang, lvl);
        let bnds = (if al_truthy(is_wild) { None } else { reverse(xar_pat_collect_binds_in(pat, scrut, env, stbl, lang, None)) });
        let (env2, bnd_s) = xar_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, lang, None);
        let gstr = xar_render_guard_with_binds(guard, bnds, env2, stbl, lang);
        let c1 = (if al_truthy(base_true) { gstr } else { (if (lang == "py") { concat(cond_base, " and ", gstr) } else { concat(cond_base, " && ", gstr) }) });
        let cond_s = xar_prepend_prev_negs(prev_conds, c1, lang);
        let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, lang, None);
        let hdr = (if (lang == "py") { concat(pad, (if al_truthy(first) { "if " } else { "elif " }), cond_s, ":\n") } else { (if (lang == "rust") { concat(pad, (if al_truthy(first) { "if " } else { "} else if " }), cond_s, " {\n") } else { concat(pad, (if al_truthy(first) { "if (" } else { "} else if (" }), cond_s, ") {\n") }) });
        xar_render_if_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(cond_base, prev_conds), cons(bstr, cons(bnd_s, cons(hdr, acc))))
    }
}

/// Lower a `match` into an `if`/`elif`/`else` (or `if`/`else if`/`else`) statement chain across Python
/// fallback, JS/TS, and Rust fallback.
pub fn xar_render_if_match_clauses(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, first: Val, is_adt: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_lang_indent(lang, lvl);
            let ret_nil = (if (lang == "py") { (if al_truthy(first) { xar_emit_ret_str("None", mode, lvl, lang) } else { concat(pad, "else:\n", xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang)) }) } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { (if al_truthy(first) { concat(pad, "return null;\n") } else { concat(pad, "} else {\n", xar_lang_indent(lang, al_wrap((lvl + 1))), "return null;\n", pad, "}\n") }) } else { (if al_truthy(first) { concat(pad, "None\n") } else { concat(pad, "} else {\n", xar_lang_indent(lang, al_wrap((lvl + 1))), "None\n", pad, "}\n") }) }) });
            bytes_concat(reverse(cons(ret_nil, acc)))
        } else {
            let cls = (if ((!al_truthy(first)) && (!(lang == "py"))) { cons(concat(xar_lang_indent(lang, lvl), "}\n"), acc) } else { acc });
            bytes_concat(reverse(cls))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, first, is_adt, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)) {
                let alts = xar_pat_expand_ors_in(pat, env, stbl);
                if al_truthy(has_g) {
                    xar_render_if_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, is_adt, None, acc)
                } else {
                    xar_render_if_match_clauses(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, lang, first, is_adt, acc)
                }
            } else {
                let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
                let cond_base = xar_if_pat_cond(pat, scrut, env, stbl, lang, is_wild);
                let base_true = xar_str_eq2(cond_base, "True", "true");
                let is_else = (if (!al_truthy(has_g)) { base_true } else { None });
                let pad = xar_lang_indent(lang, lvl);
                let bnds = (if al_truthy(is_wild) { None } else { reverse(xar_pat_collect_binds_in(pat, scrut, env, stbl, lang, None)) });
                let (env2, bnd_s) = xar_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, lang, None);
                let gstr = (if al_truthy(has_g) { xar_render_guard_with_binds(guard, bnds, env2, stbl, lang) } else { None });
                let cond_s = (if (!al_truthy(has_g)) { cond_base } else { (if al_truthy(base_true) { gstr } else { (if (lang == "py") { concat(cond_base, " and ", gstr) } else { concat(cond_base, " && ", gstr) }) }) });
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, lang, None);
                if (lang == "py") {
                    let hdr = (if (al_truthy(first) && al_truthy(is_else)) { None } else { (if al_truthy(first) { concat(pad, "if ", cond_s, ":\n") } else { (if al_truthy(is_else) { concat(pad, "else:\n") } else { concat(pad, "elif ", cond_s, ":\n") }) }) });
                    if hdr.is_none() {
                        let b0 = xar_render_stmts(body, mode, lvl, env2, stbl, lang, None);
                        let (_e, bs0) = xar_emit_pat_binds(bnds, lvl, env, lang, None);
                        bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                    } else if al_truthy(is_else) {
                        bytes_concat(reverse(cons(bstr, cons(bnd_s, cons(hdr, acc)))))
                    } else {
                        xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(bstr, cons(bnd_s, cons(hdr, acc))))
                    }
                } else if (al_truthy(first) && al_truthy(is_else)) {
                    let (_e, bs0) = xar_emit_pat_binds(bnds, lvl, env, lang, None);
                    let b0 = xar_render_stmts(body, mode, lvl, env2, stbl, lang, None);
                    bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                } else {
                    let hdr = (if al_truthy(first) { concat(pad, (if (lang == "rust") { "if " } else { "if (" }), cond_s, (if (lang == "rust") { " {\n" } else { ") {\n" })) } else { (if al_truthy(is_else) { concat(pad, "} else {\n") } else { concat(pad, (if (lang == "rust") { "} else if " } else { "} else if (" }), cond_s, (if (lang == "rust") { " {\n" } else { ") {\n" })) }) });
                    if al_truthy(is_else) {
                        let endb = concat(pad, "}\n");
                        bytes_concat(reverse(cons(endb, cons(bstr, cons(bnd_s, cons(hdr, acc))))))
                    } else {
                        xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(bstr, cons(bnd_s, cons(hdr, acc))))
                    }
                }
            }
        }
    }
}

/// Rust native `match` pattern check & compiler
/// Check whether a pattern can be lowered to a native Rust `match` arm (literals, wildcards, `or`,
/// structs/ADT variants).
pub fn xar_rust_pat_ok_in_p(pat: Val, env: Val, stbl: Val, is_last: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || al_truthy(xar_finite_f64_p(pat)) || stringp(pat)) {
        true
    } else if symbolp(pat) {
        let nm = pat.to_string();
        (if (nm == "_") { true } else { (if (nm == "nil") { true } else { (if (nm == "t") { true } else { al_or(xar_adt_zero_field_in_p(pat, env, stbl), || is_last) }) }) })
    } else if (!pairp(pat)) {
        None
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        None
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            (if al_truthy(xar_or_same_vars_in_p(args, env, stbl)) { xar_rust_pats_ok_in_p(args, env, stbl, is_last) } else { None })
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            (if (xar_proper_list_len(args) == xar_proper_list_len(xar_stbl_get_fields_in(hn, env, stbl))) { xar_rust_pats_ok_in_p(args, env, stbl, true) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify that every sub-pattern in a list is eligible for native Rust `match` compilation.
pub fn xar_rust_pats_ok_in_p(ps: Val, env: Val, stbl: Val, is_last: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(xar_rust_pat_ok_in_p(head(ps), env, stbl, is_last)) {
        xar_rust_pats_ok_in_p(tail(ps), env, stbl, is_last)
    } else {
        None
    }
}

/// Determine whether all clauses of a `match` can use native Rust `match` syntax rather than an
/// `if`/`else if` fallback.
pub fn xar_rust_match_all_ok_in_p(clauses: Val, env: Val, stbl: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let (pat, has_g, _g, _b) = xar_split_match_clause(cl);
            if al_truthy(xar_rust_pat_ok_in_p(pat, env, stbl, (if rem.is_none() { true } else { has_g }))) {
                xar_rust_match_all_ok_in_p(rem, env, stbl)
            } else {
                None
            }
        }
    }
}

/// Compile a pattern into native Rust `match` pattern syntax, qualifying ADT variants with
/// `Enum::Variant`.
pub fn xar_rust_compile_pat_in(pat: Val, env: Val, stbl: Val, shared: Val) -> Val {
    if pat.is_none() {
        ("None", env)
    } else if al_eq(pat, true) {
        ("true", env)
    } else if (numberp(pat) || f64p(pat)) {
        (xar_num_lit(pat, "rust"), env)
    } else if stringp(pat) {
        (xar_escape_str(pat), env)
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "_") {
            ("_", env)
        } else if (nm == "nil") {
            ("None", env)
        } else if (nm == "t") {
            ("true", env)
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            let (ak, _bk, _m, tmod) = xar_resolve_adt_var(nm, env, stbl);
            let kw = xar_stbl_kw(stbl, "rust");
            let sname = xar_lookup_pascal_in(nm, env, stbl, kw, "rust");
            let enum_raw = stbl.get(ak);
            let enum_key = (if tmod.is_none() { enum_raw } else { concat(tmod, "/", enum_raw) });
            (concat(xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust"), "::", sname), env)
        } else if ((!shared.is_none()) && shared.contains_key(nm)) {
            (shared.get(nm), env)
        } else {
            let (vn, env2) = xar_env_alloc(pat, env, "rust", true);
            (vn, env2)
        }
    } else if (pairp(pat) && symbolp(head(pat))) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            if args.is_none() {
                ("_", env)
            } else {
                let (p0, env1) = xar_rust_compile_pat_in(head(args), env, stbl, shared);
                let v0 = xar_pat_bind_vars_in(head(args), env, stbl, HashMap::new());
                let or_sh = xar_shared_add_vars(map_keys(v0), xar_env_rmap(env1), (if shared.is_none() { HashMap::new() } else { shared }));
                let (ps, env2) = xar_rust_compile_pat_list_in(tail(args), env1, stbl, or_sh, vec![p0]);
                (string_join(ps, " | "), env2)
            }
        } else {
            let (ak, _bk, _m, tmod) = xar_resolve_adt_var(hn, env, stbl);
            let kw = xar_stbl_kw(stbl, "rust");
            let sname = xar_lookup_pascal_in(hn, env, stbl, kw, "rust");
            let ctor = (if (!ak.is_none()) { {
    let enum_raw = stbl.get(ak);
    let enum_key = (if tmod.is_none() { enum_raw } else { concat(tmod, "/", enum_raw) });
    concat(xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust"), "::", sname)
} } else { sname });
            let (ps, env2) = xar_rust_compile_pat_list_in(args, env, stbl, shared, None);
            if ((!ak.is_none()) && ps.is_none()) {
                (ctor, env2)
            } else {
                (concat(ctor, "(", string_join(ps, ", "), ")"), env2)
            }
        }
    } else {
        ("_", env)
    }
}

/// Compile a list of sub-patterns for Rust `match`, threading lexical variable allocations.
pub fn xar_rust_compile_pat_list_in(pats: Val, env: Val, stbl: Val, shared: Val, acc: Val) -> Val {
    if pats.is_none() {
        (reverse(acc), env)
    } else {
        let (ps, env2) = xar_rust_compile_pat_in(head(pats), env, stbl, shared);
        xar_rust_compile_pat_list_in(tail(pats), env2, stbl, shared, cons(ps, acc))
    }
}

pub fn xar_rust_compile_pat(pat: Val, env: Val, stbl: Val) -> Val {
    xar_rust_compile_pat_in(pat, env, stbl, None)
}

/// Emit Rust `match` arms with optional `if` guards and an exhaustive `_ => ...` fallback when the
/// last arm is guarded.
pub fn xar_render_rust_match_clauses(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_adt: Val, last_guarded: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if al_truthy(last_guarded) { cons(concat(xar_indent(lvl), "_ => ", (if (mode == "void") { "{}\n" } else { "None\n" })), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_rust_match_clauses(rem, mode, lvl, env, stbl, is_adt, last_guarded, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
            let (pstr, env2) = (if al_truthy(is_wild) { ("_", env) } else { xar_rust_compile_pat(pat, env, stbl) });
            let pad = xar_indent(lvl);
            let gpart = (if al_truthy(has_g) { concat(" if ", xar_render_cond(guard, env2, stbl, "rust")) } else { "" });
            let hdr = concat(pad, pstr, gpart, " => {\n");
            let b1 = (if raw_body.is_none() { vec![None] } else { raw_body });
            let bstr = xar_render_stmts(b1, mode, al_wrap((lvl + 1)), env2, stbl, "rust", None);
            let endb = concat(pad, "}\n");
            xar_render_rust_match_clauses(rem, mode, lvl, env, stbl, is_adt, has_g, cons(endb, cons(bstr, cons(hdr, acc))))
        }
    }
}

/// Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
/// return expression.
pub fn xar_emit_ret_str(s: Val, mode: Val, lvl: Val, lang: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    if (mode == "void") {
        if (lang == "py") {
            concat(pad, s, "\n")
        } else {
            concat(pad, s, ";\n")
        }
    } else if (mode == "result") {
        if (lang == "py") {
            concat(pad, "result = ", s, "\n")
        } else {
            concat(pad, "let result = ", s, ";\n")
        }
    } else if (lang == "py") {
        concat(pad, "return ", s, "\n")
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        concat(pad, "return ", s, ";\n")
    } else {
        concat(pad, s, "\n")
    }
}

/// Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
/// string in brace languages).
pub fn xar_emit_pass(mode: Val, lvl: Val, lang: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    if (!(mode == "void")) {
        xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
    } else if (lang == "py") {
        concat(pad, "pass\n")
    } else {
        ""
    }
}

/// Unwrap an Alien function type `(fn (P...) R)` (ignoring `!` or `(struct ...)` wrappers) into
/// `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
pub fn xar_unwrap_fn_type(ty: Val) -> Val {
    if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        if ((hn == "struct") && pairp(args) && tail(args).is_none()) {
            xar_unwrap_fn_type(head(args))
        } else if (al_truthy(xar_str_eq2(hn, "fn", "function")) && pairp(args) && al_truthy(xar_proper_list_p(head(args))) && pairp(tail(args)) && tail(tail(args)).is_none()) {
            (true, head(args), head(tail(args)))
        } else {
            (None, None, None)
        }
    } else {
        (None, None, None)
    }
}

/// Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
pub fn xar_fmt_rust_closure_params(ps: Val, ptys: Val, acc: Val) -> Val {
    if ps.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_fmt_rust_closure_params(tail(ps), tail(ptys), cons(concat(head(ps), ": ", head(ptys)), acc))
    }
}

/// Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
/// and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
pub fn xar_render_rust_typed_lambda(params: Val, body: Val, fn_ptys: Val, fn_rty: Val, env: Val, stbl: Val) -> Val {
    let (ps, has_rest, env2) = xar_bind_params(params, env, stbl, "rust");
    let kw = xar_env_kw(env);
    let stbl_dyn = xar_stbl_rust_dyn(stbl, "rust");
    let rptys = xar_render_type_list_in(fn_ptys, "rust", kw, env, stbl_dyn, None);
    if ((!al_truthy(has_rest)) && (xar_proper_list_len(ps) == xar_proper_list_len(rptys))) {
        let (r_is_fn, _rp, _rr) = xar_unwrap_fn_type(fn_rty);
        let pstr = xar_fmt_rust_closure_params(ps, rptys, None);
        let rstr = (if al_truthy(r_is_fn) { "" } else { concat(" -> ", xar_render_type_in(fn_rty, "rust", kw, env, stbl_dyn)) });
        let b1 = (if body.is_none() { vec![None] } else { body });
        let bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, "rust", None);
        concat("(|", pstr, "|", rstr, " {\n", bstr, "})")
    } else {
        xar_render_lambda_expr(params, body, env, stbl, "rust")
    }
}

/// Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
/// direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided.
pub fn xar_render_let_rhs(rhs: Val, has_ty: Val, ty: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if (al_truthy(has_ty) && (lang == "rust") && pairp(rhs) && symbolp(head(rhs)) && (head(rhs).to_string() == "lambda") && pairp(tail(rhs))) {
        let (is_fn, ptys, rty) = xar_unwrap_fn_type(ty);
        if al_truthy(is_fn) {
            xar_render_rust_typed_lambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl)
        } else {
            xar_render_expr(rhs, env, stbl, lang)
        }
    } else {
        xar_render_expr(rhs, env, stbl, lang)
    }
}

/// Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
/// types that `rustc` rejects with E0562 while preserving concrete and container types.
pub fn xar_render_let_type(ty: Val, lang: Val, kw: Val, env: Val, stbl: Val) -> Val {
    let ts = xar_render_type_in(ty, lang, kw, env, stbl);
    if ((lang == "rust") && (ts.len() >= 5) && ((&ts[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "impl ")) {
        None
    } else {
        ts
    }
}

/// Flatten `let` bindings into statements (parallel evaluation on outer-env!)
pub fn xar_let_prep_loop(bnds: Val, outer_env: Val, env: Val, stbl: Val, lang: Val, dedup: Val, acc_bnds: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_bnds), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let rstr = xar_render_let_rhs(rhs, has_ty, ty, outer_env, stbl, lang);
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, dedup);
        let ty_s = (if al_truthy(has_ty) { xar_render_let_type(ty, lang, xar_env_kw(env), outer_env, stbl) } else { None });
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        xar_let_prep_loop(tail(bnds), outer_env, env2, stbl, lang, dedup, cons(vec![nm, rstr, ty_s, is_u], acc_bnds))
    }
}

/// Format a single local binding line with optional gradual type annotation and `!unique` trailing
/// comment.
pub fn xar_emit_let_line(nm: Val, rstr: Val, ty_s: Val, is_u: Val, pad: Val, lang: Val) -> Val {
    let tann = (if ty_s.is_none() { "" } else { concat(": ", ty_s) });
    let ucmt = (if al_truthy(is_u) { (if (lang == "py") { "  # !unique" } else { " // !unique" }) } else { "" });
    if (lang == "py") {
        concat(pad, nm, tann, " = ", rstr, ucmt, "\n")
    } else if (lang == "js") {
        concat(pad, "const ", nm, " = ", rstr, ";", ucmt, "\n")
    } else if (lang == "ts") {
        concat(pad, "const ", nm, tann, " = ", rstr, ";", ucmt, "\n")
    } else {
        concat(pad, "let ", nm, tann, " = ", rstr, ";", ucmt, "\n")
    }
}

/// Render a prepared list of parallel `let` bindings into indented target-language declaration
/// statements.
pub fn xar_emit_let_bnds(pbnds: Val, lvl: Val, lang: Val, acc: Val) -> Val {
    if pbnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let b = head(pbnds);
        let nm = al_at(b, 0);
        let rstr = al_at(b, 1);
        let ty_s = al_at(b, 2);
        let is_u = al_vec_get_or(b, 3, None);
        let pad = xar_lang_indent(lang, lvl);
        let line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang);
        xar_emit_let_bnds(tail(pbnds), lvl, lang, cons(line, acc))
    }
}

/// Flatten `let*` bindings sequentially (tail-recursive!)
pub fn xar_letstar_emit_loop(bnds: Val, lvl: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let rstr = xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang);
        let ty_s = (if al_truthy(has_ty) { xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl) } else { None });
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        let pad = xar_lang_indent(lang, lvl);
        let line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang);
        xar_letstar_emit_loop(tail(bnds), lvl, env2, stbl, lang, cons(line, acc))
    }
}

/// Allocate fresh lexical binder names for each target variable of an `mv-let`/`bind` destructuring.
pub fn xar_mvlet_bind_loop(vars: Val, env: Val, lang: Val, acc: Val) -> Val {
    if vars.is_none() {
        (reverse(acc), env)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        xar_mvlet_bind_loop(tail(vars), env2, lang, cons(nm, acc))
    }
}

/// Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
/// destructuring, or Rust tuple destructuring.
pub fn xar_emit_mvlet(vars: Val, prod: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let pstr = xar_render_expr(prod, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    if (vars.is_none() || (!al_truthy(xar_proper_list_p(vars)))) {
        (env, xar_emit_ret_str(pstr, "void", lvl, lang))
    } else {
        let (nms, env2) = xar_mvlet_bind_loop(vars, env, lang, None);
        let line = (if (lang == "py") { (if tail(nms).is_none() { concat(pad, head(nms), " = ", pstr, "\n") } else { concat(pad, string_join(nms, ", "), " = ", pstr, "\n") }) } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, "const [", string_join(nms, ", "), "] = ", pstr, ";\n") } else { concat(pad, "let (", string_join(nms, ", "), ") = ", pstr, ";\n") }) });
        (env2, line)
    }
}

/// If / Cond statement renderer (with elif / else if flattening!)
/// Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
/// if`/`else`) chains.
pub fn xar_render_if_chain(tst: Val, thn: Val, els: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, is_first: Val, acc: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    let cstr = xar_render_cond(tst, env, stbl, lang);
    let hdr = (if (lang == "py") { concat(pad, (if al_truthy(is_first) { "if " } else { "elif " }), cstr, ":\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), cstr, ") {\n") } else { concat(pad, (if al_truthy(is_first) { "if " } else { "} else if " }), cstr, " {\n") }) });
    let thn_s = xar_render_stmts(vec![thn], mode, al_wrap((lvl + 1)), env, stbl, lang, None);
    let acc1 = cons(thn_s, cons(hdr, acc));
    if (pairp(els) && symbolp(head(els)) && al_eq(head(els), sym("if")) && (xar_proper_list_len(tail(els)) >= 2)) {
        let ea = tail(els);
        let et = head(ea);
        let eth = head(tail(ea));
        let eel = (if pairp(tail(tail(ea))) { head(tail(tail(ea))) } else { None });
        xar_render_if_chain(et, eth, eel, mode, lvl, env, stbl, lang, None, acc1)
    } else if (els.is_none() && (mode == "void")) {
        if (lang == "py") {
            bytes_concat(reverse(acc1))
        } else {
            bytes_concat(reverse(cons(concat(pad, "}\n"), acc1)))
        }
    } else {
        let ehdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
        let els_s = xar_render_stmts(vec![els], mode, al_wrap((lvl + 1)), env, stbl, lang, None);
        let acc2 = cons(els_s, cons(ehdr, acc1));
        if (lang == "py") {
            bytes_concat(reverse(acc2))
        } else {
            bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
        }
    }
}

/// Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
/// the final `else` branch.
pub fn xar_render_cond_chain(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, is_first: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_lang_indent(lang, lvl);
            let ret_s = xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang);
            let tail_2 = (if (lang == "py") { (if al_truthy(is_first) { xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) } else { concat(pad, "else:\n", ret_s) }) } else { (if al_truthy(is_first) { xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) } else { concat(pad, "} else {\n", ret_s, pad, "}\n") }) });
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if (al_truthy(is_first) || (lang == "py")) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_lang_indent(lang, lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, is_first, acc)
        } else {
            let tst = head(cl);
            let body = (if tail(cl).is_none() { vec![tst] } else { tail(cl) });
            let is_else = (al_eq(tst, true) || (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true))));
            let pad = xar_lang_indent(lang, lvl);
            if al_truthy(is_else) {
                if al_truthy(is_first) {
                    let b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None);
                    bytes_concat(reverse(cons(b0, acc)))
                } else {
                    let hdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
                    let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    let acc2 = cons(bstr, cons(hdr, acc));
                    if (lang == "py") {
                        bytes_concat(reverse(acc2))
                    } else {
                        bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
                    }
                }
            } else {
                let cstr = xar_render_cond(tst, env, stbl, lang);
                let hdr = (if (lang == "py") { concat(pad, (if al_truthy(is_first) { "if " } else { "elif " }), cstr, ":\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, (if al_truthy(is_first) { "if (" } else { "} else if (" }), cstr, ") {\n") } else { concat(pad, (if al_truthy(is_first) { "if " } else { "} else if " }), cstr, " {\n") }) });
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// `case` statement helpers
/// Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
/// expressible in Python/Rust native `match`.
pub fn xar_py_lit_key_p(k: Val) -> Val {
    (if k.is_none() { true } else { (if al_eq(k, true) { true } else { (if numberp(k) { true } else { al_or(xar_finite_f64_p(k), || stringp(k)) }) }) })
}

/// Check whether every key in a multi-key `case` clause is a native-matchable literal.
pub fn xar_py_lit_keys_p(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (pairp(ks) && al_truthy(xar_py_lit_key_p(head(ks)))) {
        xar_py_lit_keys_p(tail(ks))
    } else {
        None
    }
}

/// Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
/// lists, default only in last position).
pub fn xar_py_case_match_ok_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let kpat = head(cl);
            if al_truthy(xar_case_default_p(kpat)) {
                tail(clauses).is_none()
            } else if kpat.is_none() {
                None
            } else if pairp(kpat) {
                (if (!kpat.is_none()) { (if al_truthy(xar_py_lit_keys_p(kpat)) { xar_py_case_match_ok_p(tail(clauses)) } else { None }) } else { None })
            } else {
                (if al_truthy(xar_py_lit_key_p(kpat)) { xar_py_case_match_ok_p(tail(clauses)) } else { None })
            }
        }
    }
}

/// Render a single literal `case` key into a Python `match` pattern token.
pub fn xar_py_lit_pat_str(k: Val) -> Val {
    if k.is_none() {
        "None"
    } else if al_eq(k, true) {
        "True"
    } else if (numberp(k) || f64p(k)) {
        xar_num_lit(k, "py")
    } else if stringp(k) {
        xar_escape_str(k)
    } else {
        "_"
    }
}

/// Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
pub fn xar_py_lit_pat_list(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        string_join(reverse(acc), " | ")
    } else {
        xar_py_lit_pat_list(tail(ks), cons(xar_py_lit_pat_str(head(ks)), acc))
    }
}

/// Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
/// default in value modes.
pub fn xar_render_py_case_match(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_else: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if ((!al_truthy(has_else)) && (!(mode == "void"))) { cons(concat(xar_indent(lvl), "case _:\n", xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), "py")), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_py_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pstr = (if al_truthy(is_else) { "_" } else { xar_py_lit_pat_list(xar_case_keys(kpat), None) });
            let hdr = concat(xar_indent(lvl), "case ", pstr, ":\n");
            let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "py", None);
            xar_render_py_case_match(rem, mode, lvl, env, stbl, (if al_truthy(has_else) { has_else } else { is_else }), cons(bstr, cons(hdr, acc)))
        }
    }
}

/// Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
/// a non-final default clause.
pub fn xar_render_case_if(kvar: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, first: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_lang_indent(lang, lvl);
            if (lang == "py") {
                let tail_2 = (if al_truthy(first) { xar_emit_ret_str("None", mode, lvl, lang) } else { concat(pad, "else:\n", xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang)) });
                bytes_concat(reverse(cons(tail_2, acc)))
            } else {
                let tail_2 = (if al_truthy(first) { xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) } else { concat(pad, "} else {\n", xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang), pad, "}\n") });
                bytes_concat(reverse(cons(tail_2, acc)))
            }
        } else if (al_truthy(first) || (lang == "py")) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_lang_indent(lang, lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_lang_indent(lang, lvl);
            if al_truthy(is_else) {
                if al_truthy(first) {
                    let b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None);
                    bytes_concat(reverse(cons(b0, acc)))
                } else {
                    let hdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
                    let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    let acc2 = cons(bstr, cons(hdr, acc));
                    if (lang == "py") {
                        bytes_concat(reverse(acc2))
                    } else {
                        bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
                    }
                }
            } else {
                let keys = xar_case_keys(kpat);
                let eq_op = (if al_truthy(xar_str_eq2(lang, "js", "ts")) { " === " } else { " == " });
                let or_op = (if (lang == "py") { " or " } else { " || " });
                let cond_s = (if keys.is_none() { xar_lit_false(lang) } else { xar_case_if_cond(kvar, keys, eq_op, or_op, lang, None) });
                let hdr = (if (lang == "py") { concat(pad, (if al_truthy(first) { "if " } else { "elif " }), cond_s, ":\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, (if al_truthy(first) { "if (" } else { "} else if (" }), cond_s, ") {\n") } else { concat(pad, (if al_truthy(first) { "if " } else { "} else if " }), cond_s, " {\n") }) });
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
pub fn xar_case_if_cond(kvar: Val, keys: Val, eq_op: Val, or_op: Val, lang: Val, acc: Val) -> Val {
    if keys.is_none() {
        string_join(reverse(acc), or_op)
    } else {
        let chk = (if (lang == "py") { concat("al_equal(", kvar, ", ", xar_render_quote(head(keys), lang), ")") } else { concat(kvar, eq_op, xar_render_quote(head(keys), lang)) });
        xar_case_if_cond(kvar, tail(keys), eq_op, or_op, lang, cons(chk, acc))
    }
}

/// Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
pub fn xar_js_switch_labels(keys: Val, pad: Val, lang: Val, acc: Val) -> Val {
    if keys.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_js_switch_labels(tail(keys), pad, lang, cons(concat(pad, "case ", xar_render_quote(head(keys), lang), ":\n"), acc))
    }
}

/// Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
/// match Alien's ordered dispatch.
pub fn xar_render_js_switch(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, has_def: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if ((!al_truthy(has_def)) && (mode == "ret")) { cons(concat(xar_lang_indent(lang, lvl), "default: {\n", xar_lang_indent(lang, al_wrap((lvl + 1))), "return null;\n", xar_lang_indent(lang, lvl), "}\n"), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_lang_indent(lang, lvl);
            let keys = (if al_truthy(is_else) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(is_else)) && keys.is_none()) {
                xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
            } else if (al_truthy(is_else) && al_truthy(has_def)) {
                xar_render_js_switch(None, mode, lvl, env, stbl, lang, has_def, acc)
            } else {
                let lbls = (if al_truthy(is_else) { concat(pad, "default:\n") } else { xar_js_switch_labels(keys, pad, lang, None) });
                let open = concat(pad, "{\n");
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                let brk = (if ((mode == "void") && (!al_truthy(is_else))) { concat(xar_lang_indent(lang, al_wrap((lvl + 1))), "break;\n") } else { "" });
                let cls = concat(pad, "}\n");
                xar_render_js_switch((if al_truthy(is_else) { None } else { rem }), mode, lvl, env, stbl, lang, (if al_truthy(has_def) { has_def } else { is_else }), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))))
            }
        }
    }
}

/// Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
/// so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
pub fn xar_py_case_no_num_key_p(k: Val) -> Val {
    (k.is_none() || (al_eq(k, true) || stringp(k)))
}

pub fn xar_py_case_no_num_keys_p(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (pairp(ks) && al_truthy(xar_py_case_no_num_key_p(head(ks)))) {
        xar_py_case_no_num_keys_p(tail(ks))
    } else {
        None
    }
}

pub fn xar_py_case_match_safe_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let kpat = head(cl);
            if al_truthy(xar_case_default_p(kpat)) {
                tail(clauses).is_none()
            } else if kpat.is_none() {
                None
            } else if pairp(kpat) {
                (if al_truthy(xar_py_case_no_num_keys_p(kpat)) { xar_py_case_match_safe_p(tail(clauses)) } else { None })
            } else {
                (if al_truthy(xar_py_case_no_num_key_p(kpat)) { xar_py_case_match_safe_p(tail(clauses)) } else { None })
            }
        }
    }
}

/// Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
/// `if`/`elif` fallback.
pub fn xar_render_case_stmt(key: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let kstr = xar_render_expr(key, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    if (lang == "py") {
        if al_truthy(xar_py_case_match_safe_p(clauses)) {
            concat(pad, "match ", kstr, ":\n", xar_render_py_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None))
        } else {
            let (kv, env2) = xar_env_alloc(sym("__xar_case_k"), env, "py", true);
            concat(pad, kv, " = ", kstr, "\n", xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "py", true, None))
        }
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        concat(pad, "switch (", kstr, ") {\n", xar_render_js_switch(clauses, mode, al_wrap((lvl + 1)), env, stbl, lang, None, None), pad, "}\n")
    } else {
        if al_truthy(xar_py_case_match_ok_p(clauses)) {
            concat(pad, "match ", kstr, " {\n", xar_render_rust_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None), pad, "}\n")
        } else {
            let (kv, env2) = xar_env_alloc(sym("__xar_case_k"), env, "rust", true);
            concat(pad, "let ", kv, " = ", kstr, ";\n", xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "rust", true, None))
        }
    }
}

/// Render a single literal `case` key into a Rust `match` pattern token.
pub fn xar_rust_lit_pat_str(k: Val) -> Val {
    if k.is_none() {
        "None"
    } else if al_eq(k, true) {
        "true"
    } else if (numberp(k) || f64p(k)) {
        xar_num_lit(k, "rust")
    } else if stringp(k) {
        xar_escape_str(k)
    } else {
        "_"
    }
}

/// Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
pub fn xar_rust_lit_pat_list(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        string_join(reverse(acc), " | ")
    } else {
        xar_rust_lit_pat_list(tail(ks), cons(xar_rust_lit_pat_str(head(ks)), acc))
    }
}

/// Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
/// default clause exists.
pub fn xar_render_rust_case_match(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_else: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if (!al_truthy(has_else)) { cons(concat(xar_indent(lvl), "_ => ", (if (mode == "ret") { "None,\n" } else { "{},\n" })), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_rust_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pstr = (if al_truthy(is_else) { "_" } else { xar_rust_lit_pat_list(xar_case_keys(kpat), None) });
            let pad = xar_indent(lvl);
            let hdr = concat(pad, pstr, " => {\n");
            let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "rust", None);
            let cls = concat(pad, "}\n");
            xar_render_rust_case_match(rem, mode, lvl, env, stbl, (if al_truthy(has_else) { has_else } else { is_else }), cons(cls, cons(bstr, cons(hdr, acc))))
        }
    }
}

/// Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
/// `if`-chain per target.
pub fn xar_render_match_clauses_on_var(mv: Val, clauses: Val, mode: Val, lvl: Val, env2: Val, stbl: Val, lang: Val, is_adt: Val) -> Val {
    if (lang == "py") {
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env2, stbl)) {
            concat(xar_lang_indent(lang, lvl), "match ", mv, ":\n", xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None))
        } else {
            xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", true, is_adt, None)
        }
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, true, is_adt, None)
    } else if al_truthy(xar_rust_match_all_ok_in_p(clauses, env2, stbl)) {
        concat(xar_lang_indent(lang, lvl), "match ", mv, " {\n", xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None, None), xar_lang_indent(lang, lvl), "}\n")
    } else {
        xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, is_adt, None)
    }
}

/// Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
/// JS/TS/fallback `if`-chain.
pub fn xar_render_match_stmt(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let sstr = xar_render_expr(scrut, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    let is_adt = xar_match_adt_in_p(clauses, env, stbl);
    if (lang == "py") {
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env, stbl)) {
            concat(pad, "match ", sstr, ":\n", xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None))
        } else {
            let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "py", true);
            concat(pad, mv, " = ", sstr, "\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", true, is_adt, None))
        }
    } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, lang, true);
        concat(pad, "const ", mv, " = ", sstr, ";\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, true, is_adt, None))
    } else if al_truthy(xar_rust_match_all_ok_in_p(clauses, env, stbl)) {
        concat(pad, "match ", sstr, " {\n", xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None, None), pad, "}\n")
    } else {
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "rust", true);
        concat(pad, "let ", mv, " = ", sstr, ";\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, is_adt, None))
    }
}

/// Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
/// `:after` timeout handling.
pub fn xar_render_recv_match_stmt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(clauses, None);
    let pad = xar_lang_indent(lang, lvl);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    if (!al_truthy(has_after)) {
        let (mv, env2) = xar_env_alloc(sym("__xar_msg"), env, lang, true);
        if (lang == "py") {
            concat(pad, mv, " = recv()  # recv-match\n", (if pcls.is_none() { xar_emit_pass(mode, lvl, lang) } else { xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt) }))
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat(pad, "const ", mv, " = recv(); // recv-match\n", (if pcls.is_none() { xar_emit_pass(mode, lvl, lang) } else { xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt) }))
        } else {
            concat(pad, "let ", mv, " = recv(); // recv-match\n", (if pcls.is_none() { xar_emit_pass(mode, lvl, lang) } else { xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt) }))
        }
    } else {
        let (msgv, env1) = xar_env_alloc(sym("__xar_msg"), env, lang, true);
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env1, lang, true);
        let tstr = xar_render_expr(to_e, env, stbl, lang);
        let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
        let astr = xar_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, lang, None);
        let mstr = (if pcls.is_none() { xar_emit_pass(mode, al_wrap((lvl + 1)), lang) } else { xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, lang, is_adt) });
        if (lang == "py") {
            concat(pad, msgv, " = recv_timeout(", tstr, ")  # recv-match\n", pad, "if ", msgv, " is None:\n", astr, pad, "else:\n", (if pcls.is_none() { "" } else { concat(pad1, mv, " = ", msgv, "[1]\n") }), mstr)
        } else if al_truthy(xar_str_eq2(lang, "js", "ts")) {
            concat(pad, "const ", msgv, " = recvTimeout(", tstr, "); // recv-match\n", pad, "if (", msgv, " === null) {\n", astr, pad, "} else {\n", (if pcls.is_none() { "" } else { concat(pad1, "const ", mv, " = ", msgv, "[1];\n") }), mstr, pad, "}\n")
        } else {
            let astr2 = xar_render_stmts(abody, mode, al_wrap((lvl + 2)), env1, stbl, "rust", None);
            let mstr2 = (if pcls.is_none() { xar_emit_pass(mode, al_wrap((lvl + 2)), lang) } else { xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 2)), env2, stbl, "rust", is_adt) });
            let pad2 = xar_lang_indent(lang, al_wrap((lvl + 2)));
            concat(pad, "let ", msgv, " = recv_timeout(", tstr, "); // recv-match\n", pad, "match ", msgv, " {\n", pad1, "None => {\n", astr2, pad1, "}\n", pad1, "Some(", mv, ") => {\n", (if pcls.is_none() { pad2 } else { "" }), mstr2, pad1, "}\n", pad, "}\n")
        }
    }
}

/// Tail-recursive statement sequence renderer!
/// Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
pub fn xar_render_stmts(stmts: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if stmts.is_none() {
        bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
    } else {
        let cur = head(stmts);
        let rem = tail(stmts);
        if pairp(rem) {
            let s1 = xar_render_stmts(vec![cur], "void", lvl, env, stbl, lang, None);
            xar_render_stmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc))
        } else if (pairp(cur) && symbolp(head(cur))) {
            let hn = head(cur).to_string();
            let args = tail(cur);
            if (hn == "progn") {
                if args.is_none() {
                    bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                } else {
                    xar_render_stmts(args, mode, lvl, env, stbl, lang, acc)
                }
            } else if (hn == "with-arena") {
                let pad = xar_lang_indent(lang, lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                if (lang == "py") {
                    bytes_concat(reverse(cons(concat(pad, "# with-arena\n", xar_render_stmts(cbody, mode, lvl, env, stbl, "py", None)), acc)))
                } else if (al_truthy(xar_str_eq2(lang, "js", "ts")) && (!(mode == "result"))) {
                    let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
                    let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    bytes_concat(reverse(cons(concat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
                } else if (lang == "rust") {
                    let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
                    let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, "rust", None);
                    bytes_concat(reverse(cons(concat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
                } else {
                    bytes_concat(reverse(cons(concat(pad, "// with-arena\n", xar_render_stmts(cbody, mode, lvl, env, stbl, lang, None)), acc)))
                }
            } else if (al_truthy(xar_str_eq2(hn, "let", "par-let")) && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                let is_par = (hn == "par-let");
                let pad = xar_lang_indent(lang, lvl);
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                } else {
                    let dedup = true;
                    let (pbnds, env2) = xar_let_prep_loop(bnds, env, env, stbl, lang, dedup, None);
                    let cmt = (if al_truthy(is_par) { concat(pad, (if (lang == "py") { "# par-let\n" } else { "// par-let\n" })) } else { "" });
                    let bstr = concat(cmt, xar_emit_let_bnds(pbnds, lvl, lang, None));
                    xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
                }
            } else if ((hn == "let*") && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                } else {
                    let (env2, bstr) = xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, None);
                    xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
                }
            } else if (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod = head(tail(args));
                let body = (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) });
                let (env2, bstr) = xar_emit_mvlet(vars, prod, lvl, env, stbl, lang);
                xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
            } else if (hn == "if") {
                let n = xar_proper_list_len(args);
                if (n < 2) {
                    bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                } else {
                    let tst = head(args);
                    let thn = head(tail(args));
                    let els = (if (n >= 3) { head(tail(tail(args))) } else { None });
                    let s = xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, true, None);
                    bytes_concat(reverse(cons(s, acc)))
                }
            } else if (hn == "cond") {
                let s = xar_render_cond_chain(args, mode, lvl, env, stbl, lang, true, None);
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "->>") {
                xar_render_stmts(vec![xar_desugar_thread(args, env)], mode, lvl, env, stbl, lang, acc)
            } else if ((hn == "case") && pairp(args)) {
                let s = xar_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if ((hn == "match") && pairp(args)) {
                let s = xar_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if ((hn == "recv-match") && pairp(args)) {
                let s = xar_render_recv_match_stmt(args, mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "error") {
                let pad = xar_lang_indent(lang, lvl);
                let vals = xar_render_expr_list(args, env, stbl, lang, None);
                let arg_s = (if vals.is_none() { "\"error\"" } else { string_join(vals, ", ") });
                let line = (if (lang == "py") { concat(pad, "raise RuntimeError(", arg_s, ")\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, "throw new Error(", arg_s, ");\n") } else { concat(pad, "panic!(\"{}\", ", al_list_head_or(vals, "\"error\""), ");\n") }) });
                bytes_concat(reverse(cons(line, acc)))
            } else if (hn == "catch-return") {
                let pad = xar_lang_indent(lang, lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                let s = (if (lang == "py") { concat(pad, "try:\n", bstr, pad, "except ReturnVal as _rv:\n", xar_indent(al_wrap((lvl + 1))), (if (mode == "ret") { "return _rv.value\n" } else { (if (mode == "result") { "result = _rv.value\n" } else { "_rv.value\n" }) })) } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, "try {\n", bstr, pad, "} catch (_rv) {\n", xar_indent2(al_wrap((lvl + 1))), (if (mode == "ret") { "return _rv;\n" } else { "void _rv;\n" }), pad, "}\n") } else { concat(pad, "catch_return(|| {\n", bstr, pad, "})\n") }) });
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "return-val") {
                let pad = xar_lang_indent(lang, lvl);
                let vstr = (if args.is_none() { xar_lit_nil(lang) } else { xar_render_expr(head(args), env, stbl, lang) });
                let line = (if (lang == "py") { concat(pad, "raise ReturnVal(", vstr, ")\n") } else { (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat(pad, "throw ", vstr, ";\n") } else { concat(pad, "return ", vstr, ";\n") }) });
                bytes_concat(reverse(cons(line, acc)))
            } else if (hn == "values") {
                let vals = xar_render_expr_list(args, env, stbl, lang, None);
                let vstr = (if al_truthy(xar_str_eq2(lang, "js", "ts")) { concat("[", string_join(vals, ", "), "]") } else { (if (xar_proper_list_len(vals) == 0) { "()" } else { (if (xar_proper_list_len(vals) == 1) { head(vals) } else { concat("(", string_join(vals, ", "), ")") }) }) });
                bytes_concat(reverse(cons(xar_emit_ret_str(vstr, mode, lvl, lang), acc)))
            } else {
                let estr = xar_render_expr(cur, env, stbl, lang);
                bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
            }
        } else {
            let estr = xar_render_expr(cur, env, stbl, lang);
            bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
        }
    }
}

/// Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted variadic
/// flags, parameter refinement predicates, and `!unique` notes.
pub fn xar_bind_typed_params_rest(ps: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    let kw = xar_env_kw(env);
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(tail(ps)));
            let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
            let stbl_r = (if (lang == "rust") { xar_stbl_rust_dyn(stbl, lang) } else { stbl });
            let tys = (if al_truthy(has_ty) { xar_render_type_in(ty, lang, kw, env, stbl_r) } else { None });
            let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
            let nacc_u = (if (al_truthy(has_ty) && al_truthy(xar_ty_is_unique_p(ty))) { cons(concat(nm, ": ", ty.to_string()), acc_u) } else { acc_u });
            (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), true, reverse(nacc_p), reverse(nacc_u), env2)
        } else {
            (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
        }
    } else if pairp(ps) {
        let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        let tys = (if al_truthy(has_ty) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
        let nacc_u = (if (al_truthy(has_ty) && al_truthy(xar_ty_is_unique_p(ty))) { cons(concat(nm, ": ", ty.to_string()), acc_u) } else { acc_u });
        xar_bind_typed_params_rest(tail(ps), env2, stbl, lang, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    } else if symbolp(ps) {
        let (nm, env2) = xar_env_alloc_wild(ps, env, lang, true);
        (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), true, reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    }
}

/// Bind function parameters in lexical scope while collecting rendered types, parameter refinement
/// predicates, and `!unique` notes (discarding the variadic rest flag).
pub fn xar_bind_typed_params_ex(ps: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    let (nms, tys, _hr, preqs, uniqs, env2) = xar_bind_typed_params_rest(ps, env, stbl, lang, acc_n, acc_t, acc_p, acc_u);
    (nms, tys, preqs, uniqs, env2)
}

/// Bind function parameters and return `(values param-names param-types has-rest new-env)` without
/// refinement or uniqueness lists.
pub fn xar_bind_typed_params_loop(ps: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val) -> Val {
    let (nms, tys, has_rest, _ps, _us, env2) = xar_bind_typed_params_rest(ps, env, stbl, lang, acc_n, acc_t, None, None);
    (nms, tys, has_rest, env2)
}

/// Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
/// untyped lambdas).
pub fn xar_bind_params(ps: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (nms, _tys, has_rest, env2) = xar_bind_typed_params_loop(ps, env, stbl, lang, None, None);
    (nms, has_rest, env2)
}

/// Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
/// annotated.
pub fn xar_fmt_py_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let pfx = (if (al_truthy(has_rest) && tail(pnames).is_none()) { "*" } else { "" });
        let entry = (if ty.is_none() { concat(pfx, nm) } else { concat(pfx, nm, ": ", ty) });
        xar_fmt_py_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Format Python function parameters without a variadic rest parameter.
pub fn xar_fmt_py_params(pnames: Val, ptypes: Val, acc: Val) -> Val {
    xar_fmt_py_params_ex(pnames, ptypes, None, acc)
}

/// Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
pub fn xar_fmt_js_params(pnames: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let entry = (if (al_truthy(has_rest) && tail(pnames).is_none()) { concat("...", nm) } else { nm });
        xar_fmt_js_params(tail(pnames), has_rest, cons(entry, acc))
    }
}

/// Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
/// and defaulting untyped params to `unknown`.
pub fn xar_fmt_ts_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let et = (if ty.is_none() { "unknown" } else { ty });
        let is_rest = (if al_truthy(has_rest) { tail(pnames).is_none() } else { None });
        let entry = (if al_truthy(is_rest) { {
    let arr = (if (al_truthy(xar_str_contains_p(et, "=>")) || ((et.len() >= 9) && ((&et[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "readonly "))) { concat("readonly (", et, ")[]") } else { concat("readonly ", et, "[]") });
    concat("...", nm, ": ", arr)
} } else { concat(nm, ": ", et) });
        xar_fmt_ts_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
pub fn xar_fmt_ts_params(pnames: Val, ptypes: Val, acc: Val) -> Val {
    xar_fmt_ts_params_ex(pnames, ptypes, None, acc)
}

/// Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
/// parameters to `Val`.
pub fn xar_fmt_rust_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let is_rest = (if al_truthy(has_rest) { tail(pnames).is_none() } else { None });
        let rt = (if ty.is_none() { "Val" } else { (if al_truthy(is_rest) { concat("Vec<", ty, ">") } else { ty }) });
        xar_fmt_rust_params_ex(tail(pnames), tail(ptypes), has_rest, cons(concat(nm, ": ", rt), acc))
    }
}

/// Format Rust function parameters, defaulting untyped parameters to `Val`.
pub fn xar_fmt_rust_params(pnames: Val, ptypes: Val, acc: Val) -> Val {
    xar_fmt_rust_params_ex(pnames, ptypes, None, acc)
}

/// Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
/// reference the captured return value.
pub fn xar_make_ens_env(env: Val, lang: Val) -> Val {
    let rmap = xar_env_rmap(env);
    let used = xar_env_used(env);
    let kw = xar_env_kw(env);
    vec![map_put(rmap, "result", "result"), map_put(used, "result", true), kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]
}

/// Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
/// `__uq_`).
pub fn xar_ctx_add_kv_loop(m: Val, pfx: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xar_ctx_add_kv_loop(m, pfx, tail(ks), map_put(acc, concat(pfx, head(ks)), m.get(head(ks))))
    }
}

/// Project the module, alias, and unqualified-import fields of a render environment into the flat map
/// format expected by type-context lookups.
pub fn xar_env_to_mod_ctx(env: Val) -> Val {
    if env.is_none() {
        HashMap::new()
    } else {
        let cm = xar_env_curmod(env);
        let al = xar_env_aliases(env);
        let uq = xar_env_unqual(env);
        let c0 = (if cm.is_none() { HashMap::new() } else { map_put(HashMap::new(), "__curmod", cm) });
        let c1 = (if al.is_none() { c0 } else { xar_ctx_add_kv_loop(al, "__al_", map_keys(al), c0) });
        if uq.is_none() {
            c1
        } else {
            xar_ctx_add_kv_loop(uq, "__uq_", map_keys(uq), c1)
        }
    }
}

/// Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
/// map.
pub fn xar_env_add_only(uq: Val, tm: Val, xs: Val) -> Val {
    if xs.is_none() {
        uq
    } else if pairp(xs) {
        xar_env_add_only((if symbolp(head(xs)) { map_put(uq, string_downcase(head(xs).to_string()), tm) } else { uq }), tm, tail(xs))
    } else {
        uq
    }
}

/// Tail-recursively map a list of lowercased member names to their defining inline module.
pub fn xar_env_add_keys(uq: Val, tm: Val, ks: Val) -> Val {
    if ks.is_none() {
        uq
    } else {
        xar_env_add_keys(map_put(uq, head(ks), tm), tm, tail(ks))
    }
}

/// Reserve sanitized imported identifier names in the `used` set so local variables do not collide
/// with imported symbols.
pub fn xar_add_used_idents(ks: Val, lang: Val, kw: Val, used: Val) -> Val {
    if ks.is_none() {
        used
    } else {
        xar_add_used_idents(tail(ks), lang, kw, map_put(used, xar_sanitize_ident(head(ks), lang, kw), true))
    }
}

/// Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
/// imports, and reserved `used` names.
pub fn xar_env_apply_import(env: Val, f: Val, stbl: Val, lang: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(has_al) { string_downcase(alias.to_string()) } else { tm });
        let al0 = xar_env_aliases(env);
        let al1 = map_put((if al0.is_none() { HashMap::new() } else { al0 }), apfx, tm);
        let uq0 = {
    let m = xar_env_unqual(env);
    if m.is_none() {
        HashMap::new()
    } else {
        m
    }
};
        let uq1 = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(has_al) { uq0 } else { {
    let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
    let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
    if ((!al_truthy(exp_all)) && (!exps.is_none())) {
        xar_env_add_keys(uq0, tm, map_keys(exps))
    } else {
        let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
        if defs.is_none() {
            uq0
        } else {
            xar_env_add_keys(uq0, tm, map_keys(defs))
        }
    }
} }) });
        let kw = xar_env_kw(env);
        let u1 = xar_add_used_idents(map_keys(uq1), lang, kw, xar_env_used(env));
        let u2 = map_put(u1, xar_sanitize_ident(apfx, lang, kw), true);
        xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)
    }
}

/// Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
/// `debug_assert!` statements.
pub fn xar_render_contract_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_render_cond(head(exprs), env, stbl, lang);
        let line = (if (lang == "py") { concat("    assert ", es, ", \"", kind, "\"\n") } else { concat("    debug_assert!(", es, ");\n") });
        xar_render_contract_asserts(tail(exprs), kind, env, stbl, lang, cons(line, acc))
    }
}

/// Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
pub fn xar_jsdoc_contract_tags(exprs: Val, tag: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        let es = xar_sanitize_comment(xar_render_cond(head(exprs), env, stbl, lang), true);
        xar_jsdoc_contract_tags(tail(exprs), tag, env, stbl, lang, cons(concat("@", tag, " ", es), acc))
    }
}

/// Assemble a single-line JSDoc `/** ... */` block combining `@param`, `@returns`, `@caps`, `@unique`,
/// and contract tags.
pub fn xar_js_jsdoc_tags(pnames: Val, ptypes: Val, has_ret: Val, ret_ty: Val, extra_tags: Val, acc: Val) -> Val {
    if pnames.is_none() {
        let acc1 = xar_rev_append(extra_tags, acc);
        let acc2 = (if al_truthy(has_ret) { cons(concat("@returns {", ret_ty, "}"), acc1) } else { acc1 });
        if acc2.is_none() {
            ""
        } else {
            concat("/** ", xar_sanitize_comment(string_join(reverse(acc2), " "), true), " */\n")
        }
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        xar_js_jsdoc_tags(tail(pnames), tail(ptypes), has_ret, ret_ty, extra_tags, (if ty.is_none() { acc } else { cons(concat("@param {", ty, "} ", nm), acc) }))
    }
}

/// Render `(decreases ...)` termination measures as indented comments at the top of a function body.
pub fn xar_render_decreases_comments(decs: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if decs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_sanitize_comment(xar_render_expr(head(decs), env, stbl, lang), None);
        let pad = xar_lang_indent(lang, 1);
        let cmt = (if (lang == "py") { "# decreases: " } else { "// decreases: " });
        let line = concat(pad, cmt, es, "\n");
        xar_render_decreases_comments(tail(decs), env, stbl, lang, cons(line, acc))
    }
}

/// Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
/// Python and Rust.
pub fn xar_render_cap_comment(cap_s: Val, lang: Val) -> Val {
    if (cap_s.is_none() || (cap_s.len() == 0)) {
        ""
    } else {
        let cmt = (if (lang == "py") { "# " } else { "// " });
        let clean = xar_sanitize_comment(cap_s, None);
        concat(cmt, "!caps: ", clean, "\n")
    }
}

/// Render `!unique` ownership annotations on parameters and return types as a preceding header comment
/// for Python and Rust.
pub fn xar_render_uniq_comment(uniq_notes: Val, lang: Val) -> Val {
    if uniq_notes.is_none() {
        ""
    } else {
        let cmt = (if (lang == "py") { "# " } else { "// " });
        concat(cmt, "!unique: ", xar_sanitize_comment(string_join(uniq_notes, ", "), None), "\n")
    }
}

/// Allocate function parameters cleanly without colliding with top-level `used` names, then merge
/// top-level `used` back for the body.
pub fn xar_bind_defun_params_keep_used(params: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    let top_used = xar_env_used(env0);
    let param_env0 = xar_env_with_used(env0, HashMap::new());
    let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1_raw) = xar_bind_typed_params_rest(params, param_env0, stbl, lang, None, None, None, None);
    let env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(pnames, top_used));
    (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1)
}

/// Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
/// gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
pub fn xar_render_defun_env_ex(form: Val, is_local: Val, is_macro: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    let (_fn_sym, fn_raw, tparams) = xar_split_fn_hdr(head(tail(form)));
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let base_fn = xar_sanitize_ident(fn_raw, lang, kw);
    let fn_name = (if ((!cm.is_none()) && al_truthy(xar_str_eq2(lang, "py", "js"))) { xar_fix_ident_head(concat(xar_mod_flat_pfx(cm, lang, kw), "__", base_fn), kw) } else { base_fn });
    let mod_ctx = xar_env_to_mod_ctx(env0);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let tgen_py = (if tvars.is_none() { "" } else { concat("[", string_join(tvars, ", "), "]") });
    let tgen_br = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    let tmpl_acc = (if tvars.is_none() { None } else { vec![concat("@template ", string_join(tvars, ", "))] });
    let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ex(rest);
    let (ret_ty_expr, has_rpred, rpred) = (if al_truthy(has_ret) { xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) } else { (None, None, None) });
    let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1) = xar_bind_defun_params_keep_used(params, env0, stbl_tp, lang);
    let reqs = xar_append_fast(param_reqs, reqs0);
    let ens = (if al_truthy(has_rpred) { cons(rpred, ens0) } else { ens0 });
    let ret_ty = (if al_truthy(has_ret) { xar_render_type_in(ret_ty_expr, lang, kw, env1, stbl_tp) } else { None });
    let uniq_all = (if (al_truthy(has_ret) && al_truthy(xar_ty_is_unique_p(ret_ty_expr))) { xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())]) } else { uniq_ps });
    let cap_s = (if al_truthy(has_cap) { xar_fmt_cap_spec(cap_spec) } else { None });
    let cap_tag = (if cap_s.is_none() { None } else { vec![concat("@caps ", xar_sanitize_comment(cap_s, true))] });
    let uniq_tag = (if uniq_all.is_none() { None } else { vec![concat("@unique ", xar_sanitize_comment(string_join(uniq_all, ", "), true))] });
    let ens_env = xar_make_ens_env(env1, lang);
    let dec_s = xar_render_decreases_comments(decs, env1, stbl_tp, lang, None);
    let pstr = (if (lang == "py") { xar_fmt_py_params_ex(pnames, ptypes, has_rest, None) } else { (if (lang == "ts") { xar_fmt_ts_params_ex(pnames, ptypes, has_rest, None) } else { (if (lang == "rust") { xar_fmt_rust_params_ex(pnames, ptypes, has_rest, None) } else { xar_fmt_js_params(pnames, has_rest, None) }) }) });
    let loc_cmt = (if al_truthy(is_macro) { (if (lang == "py") { "# macro\n" } else { "// macro\n" }) } else { (if al_truthy(is_local) { (if (lang == "py") { "# local\n" } else { "// local\n" }) } else { "" }) });
    if (lang == "py") {
        let cap_cmt = xar_render_cap_comment(cap_s, "py");
        let uniq_cmt = xar_render_uniq_comment(uniq_all, "py");
        let ret_ann = (if al_truthy(has_ret) { concat(" -> ", ret_ty) } else { "" });
        let req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "py", None);
        let bstr = (if ens.is_none() { xar_render_stmts(body, "ret", 1, env1, stbl_tp, "py", None) } else { concat(xar_render_stmts(body, "result", 1, env1, stbl_tp, "py", None), xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "py", None), "    return result\n") });
        concat(loc_cmt, cap_cmt, uniq_cmt, "def ", fn_name, tgen_py, "(", pstr, ")", ret_ann, ":\n", dec_s, req_s, bstr, "\n")
    } else if (lang == "js") {
        let ctags = xar_append_fast(cap_tag, xar_append_fast(uniq_tag, xar_append_fast(xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "js", None), xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "js", None))));
        let jsdoc = xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, ctags, tmpl_acc);
        let bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None);
        concat(loc_cmt, jsdoc, "function ", fn_name, "(", pstr, ") {\n", dec_s, bstr, "}\n\n")
    } else if (lang == "ts") {
        let exp = (if al_truthy(is_local) { "" } else { "export " });
        let ret_ann = (if al_truthy(has_ret) { ret_ty } else { "unknown" });
        let ctags = xar_append_fast(cap_tag, xar_append_fast(uniq_tag, xar_append_fast(xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "ts", None), xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "ts", None))));
        let jsdoc = (if ctags.is_none() { "" } else { concat("/** ", xar_sanitize_comment(string_join(ctags, " "), true), " */\n") });
        let bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None);
        concat(loc_cmt, jsdoc, exp, "function ", fn_name, tgen_br, "(", pstr, "): ", ret_ann, " {\n", dec_s, bstr, "}\n\n")
    } else {
        let cap_cmt = xar_render_cap_comment(cap_s, "rust");
        let uniq_cmt = xar_render_uniq_comment(uniq_all, "rust");
        let pub_ = (if al_truthy(is_local) { "" } else { "pub " });
        let ret_ann = (if al_truthy(has_ret) { ret_ty } else { "Val" });
        let req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "rust", None);
        let bstr = (if ens.is_none() { xar_render_stmts(body, "ret", 1, env1, stbl_tp, "rust", None) } else { {
    let res_bind = (if tail(body).is_none() { concat("    let result = ", xar_render_expr(head(body), env1, stbl_tp, "rust"), ";\n") } else { concat("    let result = {\n", xar_render_stmts(body, "ret", 2, env1, stbl_tp, "rust", None), "    };\n") });
    concat(res_bind, xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "rust", None), "    result\n")
} });
        concat(loc_cmt, cap_cmt, uniq_cmt, pub_, "fn ", fn_name, tgen_br, "(", pstr, ") -> ", ret_ann, " {\n", dec_s, req_s, bstr, "}\n\n")
    }
}

/// Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
/// types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
pub fn xar_render_defun_env(form: Val, is_local: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    xar_render_defun_env_ex(form, is_local, None, env0, stbl, lang)
}

/// Render a top-level function definition using a fresh scope environment built from the symbol table.
pub fn xar_render_defun(form: Val, is_local: Val, stbl: Val, lang: Val) -> Val {
    xar_render_defun_env(form, is_local, xar_env_empty_s(lang, stbl), stbl, lang)
}

/// Sanitize struct/variant field names and render their optional gradual types within the active
/// scope.
pub fn xar_prep_struct_fields_in(fields: Val, env: Val, stbl: Val, lang: Val, kw: Val, acc_n: Val, acc_t: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_n), reverse(acc_t))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fnm = xar_sanitize_ident(fsym.to_string(), lang, kw);
        let fty = (if al_truthy(has_ty) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        xar_prep_struct_fields_in(tail(fields), env, stbl, lang, kw, cons(fnm, acc_n), cons(fty, acc_t))
    }
}

/// Sanitize struct/variant field names and render their optional types without an enclosing module
/// scope.
pub fn xar_prep_struct_fields(fields: Val, stbl: Val, lang: Val, kw: Val, acc_n: Val, acc_t: Val) -> Val {
    xar_prep_struct_fields_in(fields, None, stbl, lang, kw, acc_n, acc_t)
}

/// Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
pub fn xar_pascal_tparams(tparams: Val, kw: Val, acc: Val) -> Val {
    if tparams.is_none() {
        reverse(acc)
    } else {
        xar_pascal_tparams(tail(tparams), kw, cons(xar_pascal_ident(head(tparams), kw), acc))
    }
}

/// Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
/// interface, or Rust struct.
pub fn xar_render_defstruct_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(sname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang);
    let tgen_py = (if tvars.is_none() { "" } else { concat("(Generic[", string_join(tvars, ", "), "])") });
    let tgen_br = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    let fields = xar_struct_fields_ctx(form, stbl_tp, (if tpset.is_none() { HashMap::new() } else { tpset }), xar_env_to_mod_ctx(env));
    let (fnames, ftypes) = xar_prep_struct_fields_in(fields, env, stbl_tp, lang, kw, None, None);
    if (lang == "py") {
        let flines = (if fnames.is_none() { "    pass\n" } else { xar_py_struct_fields(fnames, ftypes, None) });
        concat("@dataclass(frozen=True)\nclass ", cname, tgen_py, ":\n", flines, "\n")
    } else if (lang == "js") {
        let tmpl = (if tvars.is_none() { "" } else { concat("/** @template ", string_join(tvars, ", "), " */\n") });
        let args = string_join(fnames, ", ");
        let assigns = xar_js_struct_assigns(fnames, None);
        concat(tmpl, "class ", cname, " {\n  constructor(", args, ") {\n", assigns, "    Object.freeze(this);\n  }\n}\n\n")
    } else if (lang == "ts") {
        let flines = xar_ts_struct_fields(fnames, ftypes, None);
        concat("export interface ", cname, tgen_br, " {\n", flines, "}\n\n")
    } else {
        let flines = xar_rust_struct_fields(fnames, ftypes, None);
        concat("pub struct ", cname, tgen_br, " {\n", flines, "}\n\n")
    }
}

/// Render a top-level struct declaration using an empty scope environment backed by the symbol table.
pub fn xar_render_defstruct(form: Val, stbl: Val, lang: Val) -> Val {
    xar_render_defstruct_env(form, xar_env_empty_s(lang, stbl), stbl, lang)
}

/// Format typed Python dataclass field lines, defaulting untyped fields to `object`.
pub fn xar_py_struct_fields(fs: Val, ts: Val, acc: Val) -> Val {
    if fs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let ty = (if head(ts).is_none() { "object" } else { head(ts) });
        xar_py_struct_fields(tail(fs), tail(ts), cons(concat("    ", head(fs), ": ", ty, "\n"), acc))
    }
}

/// Emit `this.field = field;` constructor assignments for a frozen JS struct class.
pub fn xar_js_struct_assigns(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_js_struct_assigns(tail(fs), cons(concat("    this.", head(fs), " = ", head(fs), ";\n"), acc))
    }
}

/// Format `readonly field: Type;` interface members for TypeScript structs, defaulting untyped fields
/// to `unknown`.
pub fn xar_ts_struct_fields(fs: Val, ts: Val, acc: Val) -> Val {
    if fs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let ty = (if head(ts).is_none() { "unknown" } else { head(ts) });
        xar_ts_struct_fields(tail(fs), tail(ts), cons(concat("  readonly ", head(fs), ": ", ty, ";\n"), acc))
    }
}

/// Format `pub field: Type,` struct fields for Rust, defaulting untyped fields to `Val`.
pub fn xar_rust_struct_fields(fs: Val, ts: Val, acc: Val) -> Val {
    if fs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let ty = (if head(ts).is_none() { "Val" } else { head(ts) });
        xar_rust_struct_fields(tail(fs), tail(ts), cons(concat("    pub ", head(fs), ": ", ty, ",\n"), acc))
    }
}

/// Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
pub fn xar_render_export(args: Val, lang: Val) -> Val {
    let cmt = (if (lang == "py") { "# export: " } else { "// export: " });
    let names = xar_export_names(args, None);
    concat(cmt, xar_sanitize_comment(string_join(names, ", "), None), "\n\n")
}

/// Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
pub fn xar_export_names(args: Val, acc: XarStrList) -> XarStrList {
    if pairp(args) {
        let a = head(args);
        let s = (if symbolp(a) { a.to_string() } else { format_sexp(a) });
        xar_export_names(tail(args), cons(s, acc))
    } else if args.is_none() {
        reverse(acc)
    } else {
        let s = (if symbolp(args) { args.to_string() } else { format_sexp(args) });
        reverse(cons(s, acc))
    }
}

/// Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
/// `Box<...>`.
pub fn xar_prep_data_fields_in(fields: Val, env: Val, stbl: Val, lang: Val, kw: Val, tlow: Val, acc_n: Val, acc_t: Val, acc_rt: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_n), reverse(acc_t), reverse(acc_rt))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fnm = xar_sanitize_ident(fsym.to_string(), lang, kw);
        let fty = (if al_truthy(has_ty) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        let is_self = (if al_truthy(has_ty) { ((symbolp(ty) && (string_downcase(ty.to_string()) == tlow)) || (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == tlow)))) } else { None });
        let base_r = (if fty.is_none() { "Val" } else { fty });
        let rty = (if al_truthy(is_self) { concat("Box<", base_r, ">") } else { base_r });
        xar_prep_data_fields_in(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, acc_n), cons(fty, acc_t), cons(rty, acc_rt))
    }
}

/// Prepare ADT variant fields without an enclosing module scope.
pub fn xar_prep_data_fields(fields: Val, stbl: Val, lang: Val, kw: Val, tlow: Val, acc_n: Val, acc_t: Val, acc_rt: Val) -> Val {
    xar_prep_data_fields_in(fields, None, stbl, lang, kw, tlow, acc_n, acc_t, acc_rt)
}

/// Format TypeScript variant payload fields (`field: Type; ...`) inside a tagged-union object type.
pub fn xar_ts_data_fields(fs: Val, ts: Val, acc: Val) -> Val {
    if fs.is_none() {
        string_join(reverse(acc), "; ")
    } else {
        let ty = (if head(ts).is_none() { "unknown" } else { head(ts) });
        xar_ts_data_fields(tail(fs), tail(ts), cons(concat(head(fs), ": ", ty), acc))
    }
}

/// Format JS JSDoc `@typedef` variant payload fields (`field: Type, ...`), defaulting untyped fields
/// to `*`.
pub fn xar_js_data_fields(fs: Val, ts: Val, acc: Val) -> Val {
    if fs.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let ty = (if head(ts).is_none() { "*" } else { head(ts) });
        xar_js_data_fields(tail(fs), tail(ts), cons(concat(head(fs), ": ", ty), acc))
    }
}

/// Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
pub fn xar_js_data_jsdoc(fs: Val, ts: Val, ret_ty: Val, tvars: Val, acc: Val) -> Val {
    if fs.is_none() {
        let acc1 = (if tvars.is_none() { acc } else { cons(concat("@template ", string_join(tvars, ", ")), acc) });
        let acc2 = cons(concat("@returns {", ret_ty, "}"), acc1);
        concat("/** ", xar_sanitize_comment(string_join(reverse(acc2), " "), true), " */\n")
    } else {
        let ty = (if head(ts).is_none() { "*" } else { head(ts) });
        xar_js_data_jsdoc(tail(fs), tail(ts), ret_ty, tvars, cons(concat("@param {", ty, "} ", head(fs)), acc))
    }
}

/// Render an ADT as frozen Python dataclasses for each variant followed by a union type alias.
pub fn xar_render_data_py_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc_cls: Val, acc_nm: Val) -> Val {
    let cls_gen = (if tvars.is_none() { "" } else { concat("(Generic[", string_join(tvars, ", "), "])") });
    let alias_gen = (if tvars.is_none() { "" } else { concat("[", string_join(tvars, ", "), "]") });
    if variants.is_none() {
        let alias = (if acc_nm.is_none() { concat(tname, " = object\n\n") } else { concat(tname, " = ", string_join(reverse(acc_nm), " | "), "\n\n") });
        concat(bytes_concat(reverse(acc_cls)), alias)
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "py");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rtypes) = xar_prep_data_fields_in(fields, env, stbl, "py", kw, tlow, None, None, None);
        let flines = (if fnames.is_none() { "    pass\n" } else { xar_py_struct_fields(fnames, ftypes, None) });
        let cls = concat("@dataclass(frozen=True)\nclass ", cname, cls_gen, ":\n", flines, "\n");
        xar_render_data_py_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, acc_cls), cons(concat(cname, alias_gen), acc_nm))
    }
}

/// Top-level wrapper rendering an ADT to Python dataclasses and union alias without a module scope.
pub fn xar_render_data_py(variants: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc_cls: Val, acc_nm: Val) -> Val {
    xar_render_data_py_in(variants, None, tname, tlow, tvars, stbl, kw, acc_cls, acc_nm)
}

/// Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
pub fn xar_render_data_rust_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        concat("#[derive(Debug, Clone, PartialEq)]\npub enum ", tname, tgen, " {\n", bytes_concat(reverse(acc)), "}\n\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "rust");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (_fn, _ft, rtypes) = xar_prep_data_fields_in(fields, env, stbl, "rust", kw, tlow, None, None, None);
        let line = (if rtypes.is_none() { concat("    ", cname, ",\n") } else { concat("    ", cname, "(", string_join(rtypes, ", "), "),\n") });
        xar_render_data_rust_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc))
    }
}

/// Top-level wrapper rendering an ADT to a Rust enum without a module scope.
pub fn xar_render_data_rust(variants: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    xar_render_data_rust_in(variants, None, tname, tlow, tvars, stbl, kw, acc)
}

/// Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
/// the collision-free tag.
pub fn xar_render_data_ts_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        let tline = concat("export type ", tname, tgen, " = ", (if acc_ty.is_none() { "never" } else { string_join(reverse(acc_ty), " | ") }), ";\n");
        concat(tline, bytes_concat(reverse(acc_fn)), "\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "ts");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rt) = xar_prep_data_fields_in(fields, env, stbl, "ts", kw, tlow, None, None, None);
        let vty = (if fnames.is_none() { concat("{ ", dtag, ": \"", cname, "\" }") } else { concat("{ ", dtag, ": \"", cname, "\"; ", xar_ts_data_fields(fnames, ftypes, None), " }") });
        let fparams = xar_fmt_ts_params(fnames, ftypes, None);
        let ret_obj = (if fnames.is_none() { concat("{ ", dtag, ": \"", cname, "\" }") } else { concat("{ ", dtag, ": \"", cname, "\", ", string_join(fnames, ", "), " }") });
        let fn_ = concat("export function ", cname, tgen, "(", fparams, "): ", tname, tgen, " { return ", ret_obj, "; }\n");
        xar_render_data_ts_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn_, acc_fn))
    }
}

/// Top-level wrapper rendering an ADT to TypeScript without a module scope.
pub fn xar_render_data_ts(variants: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    xar_render_data_ts_in(variants, None, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn)
}

/// Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
/// collision-free discriminant tag.
pub fn xar_render_data_js_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    let tmpl = (if tvars.is_none() { "" } else { concat("@template ", string_join(tvars, ", "), " ") });
    let ret_t = (if tvars.is_none() { tname } else { concat(tname, "<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        let tdef = concat("/** ", tmpl, "@typedef {", xar_sanitize_comment((if acc_ty.is_none() { "Object" } else { string_join(reverse(acc_ty), " | ") }), true), "} ", xar_sanitize_comment(tname, true), " */\n");
        concat(tdef, bytes_concat(reverse(acc_fn)), "\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "js");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rt) = xar_prep_data_fields_in(fields, env, stbl, "js", kw, tlow, None, None, None);
        let vty = (if fnames.is_none() { concat("{ ", dtag, ": \"", cname, "\" }") } else { concat("{ ", dtag, ": \"", cname, "\", ", xar_js_data_fields(fnames, ftypes, None), " }") });
        let jsdoc = xar_js_data_jsdoc(fnames, ftypes, ret_t, tvars, None);
        let fparams = string_join(fnames, ", ");
        let ret_obj = (if fnames.is_none() { concat("{ ", dtag, ": \"", cname, "\" }") } else { concat("{ ", dtag, ": \"", cname, "\", ", string_join(fnames, ", "), " }") });
        let fn_ = concat(jsdoc, "function ", cname, "(", fparams, ") { return ", ret_obj, "; }\n");
        xar_render_data_js_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn_, acc_fn))
    }
}

/// Top-level wrapper rendering an ADT to JavaScript without a module scope.
pub fn xar_render_data_js(variants: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    xar_render_data_js_in(variants, None, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn)
}

/// Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
/// discriminant tag and type params.
pub fn xar_render_data_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let tlow = string_downcase(tname_raw);
    let kw = xar_env_kw(env);
    let tname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang);
    let variants = tail(tail(form));
    let cm = xar_env_curmod(env);
    let dkey = (if cm.is_none() { tlow } else { concat(cm, "/", tlow) });
    let dt = (if stbl.is_none() { None } else { stbl.get(concat("__adt_dtag_", dkey)) });
    let dtag = (if dt.is_none() { "tag" } else { dt });
    if (lang == "py") {
        xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None, None)
    } else if (lang == "js") {
        xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    } else if (lang == "ts") {
        xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    } else {
        xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None)
    }
}

/// Top-level wrapper rendering a `(data ...)` declaration using a fresh scope environment.
pub fn xar_render_data(form: Val, stbl: Val, lang: Val) -> Val {
    xar_render_data_env(form, xar_env_empty_s(lang, stbl), stbl, lang)
}

/// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
/// Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
pub fn xar_render_type_alias_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let target_ty = head(tail(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang);
    let rhs = xar_render_type_in(target_ty, lang, kw, env, stbl_tp);
    if (lang == "py") {
        let tgen = (if tvars.is_none() { "" } else { concat("[", string_join(tvars, ", "), "]") });
        concat("type ", cname, tgen, " = ", rhs, "\n\n")
    } else if (lang == "js") {
        let tmpl = (if tvars.is_none() { "" } else { concat("@template ", string_join(tvars, ", "), " ") });
        concat("/** ", tmpl, "@typedef {", xar_sanitize_comment(rhs, true), "} ", xar_sanitize_comment(cname, true), " */\n\n")
    } else if (lang == "ts") {
        let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
        concat("export type ", cname, tgen, " = ", rhs, ";\n\n")
    } else {
        let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
        concat("pub type ", cname, tgen, " = ", rhs, ";\n\n")
    }
}

/// Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
/// block.
pub fn xar_indent_lines_loop(s: Val, i: Val, n: Val, pad: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        if (start < n) {
            bytes_concat(reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(pad, acc))))
        } else {
            bytes_concat(reverse(acc))
        }
    } else if (al_at(s, i) == 10) {
        let line = (&s[start..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (i == start) {
            xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons("\n", acc))
        } else {
            xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons(line, cons(pad, acc)))
        }
    } else {
        xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, start, acc)
    }
}

/// Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
/// mod` blocks).
pub fn xar_indent_block(s: Val, pad: Val) -> Val {
    xar_indent_lines_loop(s, 0, s.len(), pad, 0, None)
}

/// Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
pub fn xar_parse_import_opts(opts: Val, has_al: Val, alias: Val, has_on: Val, onlys: Val) -> Val {
    if opts.is_none() {
        (has_al, alias, has_on, onlys)
    } else {
        let kw = head(opts);
        if (symbolp(kw) && pairp(tail(opts))) {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                xar_parse_import_opts(tail(tail(opts)), true, head(tail(opts)), has_on, onlys)
            } else if (ks == ":only") {
                xar_parse_import_opts(tail(tail(opts)), has_al, alias, true, head(tail(opts)))
            } else {
                (has_al, alias, has_on, onlys)
            }
        } else {
            (has_al, alias, has_on, onlys)
        }
    }
}

/// Sanitize a list of imported symbol names into target-language identifiers.
pub fn xar_san_sym_list(xs: Val, lang: Val, kw: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_san_sym_list(tail(xs), lang, kw, cons(xar_sanitize_ident(head(xs).to_string(), lang, kw), acc))
    } else {
        reverse(acc)
    }
}

/// Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
/// emitting `use crate::...` in Rust, etc.).
pub fn xar_render_import_in(args: Val, lang: Val, stbl: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ""
    } else {
        let mraw = head(args).to_string();
        let mlow = string_downcase(mraw);
        if (al_truthy(xar_str_eq2(lang, "py", "js")) && al_truthy(xar_inline_mod_p(mlow, stbl))) {
            ""
        } else {
            let kw = xar_stbl_kw(stbl, lang);
            let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
            let only_l = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { xar_san_sym_list(onlys, lang, kw, None) } else { None });
            if (lang == "py") {
                let mp = xar_fmt_mod_path(mraw, "py", kw);
                if (!only_l.is_none()) {
                    let acmt = (if al_truthy(has_al) { concat("  # as ", xar_sanitize_comment(alias.to_string(), None)) } else { "" });
                    concat("from ", mp, " import ", string_join(only_l, ", "), acmt, "\n\n")
                } else if al_truthy(has_al) {
                    concat("import ", mp, " as ", xar_sanitize_ident(alias.to_string(), "py", kw), "\n\n")
                } else {
                    concat("import ", mp, "\n\n")
                }
            } else if (lang == "js") {
                let ap = (if al_truthy(has_al) { concat(" as ", alias.to_string()) } else { "" });
                let op = (if (!only_l.is_none()) { concat(" (", string_join(only_l, ", "), ")") } else { "" });
                concat("// import ", xar_sanitize_comment(concat(mraw, ap, op), None), "\n\n")
            } else if (lang == "ts") {
                if al_truthy(xar_inline_mod_p(mlow, stbl)) {
                    let mp = xar_fmt_mod_path(mraw, "ts", kw);
                    if (!only_l.is_none()) {
                        let acmt = (if al_truthy(has_al) { concat(" // as ", xar_sanitize_comment(alias.to_string(), None)) } else { "" });
                        concat("const { ", string_join(only_l, ", "), " } = ", mp, ";", acmt, "\n\n")
                    } else if al_truthy(has_al) {
                        concat("import ", xar_sanitize_ident(alias.to_string(), "ts", kw), " = ", mp, ";\n\n")
                    } else {
                        concat("// local namespace ", mp, "\n\n")
                    }
                } else {
                    let mpath = concat("./", string_join(xar_split_dot_loop(mraw, 0, mraw.len(), 0, None), "/"));
                    let msan = xar_sanitize_ident(mraw, "ts", kw);
                    if (!only_l.is_none()) {
                        let acmt = (if al_truthy(has_al) { concat(" // as ", xar_sanitize_comment(alias.to_string(), None)) } else { "" });
                        concat("import { ", string_join(only_l, ", "), " } from ", xar_escape_str(mpath), ";", acmt, "\n\n")
                    } else if al_truthy(has_al) {
                        concat("import * as ", xar_sanitize_ident(alias.to_string(), "ts", kw), " from ", xar_escape_str(mpath), ";\n\n")
                    } else {
                        concat("import * as ", msan, " from ", xar_escape_str(mpath), ";\n\n")
                    }
                }
            } else {
                let mp0 = xar_fmt_mod_path(mraw, "rust", kw);
                let mp = (if al_truthy(xar_inline_mod_p(mlow, stbl)) { concat("crate::", mp0) } else { mp0 });
                if (!only_l.is_none()) {
                    let acmt = (if al_truthy(has_al) { concat(" // as ", xar_sanitize_comment(alias.to_string(), None)) } else { "" });
                    concat("use ", mp, "::{", string_join(only_l, ", "), "};", acmt, "\n\n")
                } else if al_truthy(has_al) {
                    concat("use ", mp, " as ", xar_sanitize_ident(alias.to_string(), "rust", kw), ";\n\n")
                } else {
                    concat("use ", mp, "::*;\n\n")
                }
            }
        }
    }
}

/// Render an `(import ...)` form without an inline-module symbol table.
pub fn xar_render_import(args: Val, lang: Val) -> Val {
    xar_render_import_in(args, lang, None)
}

/// Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
pub fn xar_wrap_rust_mods(segs: Val, body: Val, kw: Val) -> Val {
    if segs.is_none() {
        body
    } else {
        let inner = xar_wrap_rust_mods(tail(segs), body, kw);
        let nm = xar_sanitize_ident(head(segs), "rust", kw);
        concat("pub mod ", nm, " {\n", xar_indent_block(inner, "    "), "}\n")
    }
}

/// Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
/// Py/JS.
pub fn xar_collect_mod_flat_defs(forms: Val, lang: Val, kw: Val, mlow: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f)) && (xar_proper_list_len(f) >= 3) && ((((head(f).to_string() == "defun") || (head(f).to_string() == "defun-local") || (head(f).to_string() == "def") || (head(f).to_string() == "def-")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((head(f).to_string() == "defmacro") && symbolp(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base_fn = xar_sanitize_ident(fraw, lang, kw);
            let flat_fn = xar_fix_ident_head(concat(xar_mod_flat_pfx(mlow, lang, kw), "__", base_fn), kw);
            xar_collect_mod_flat_defs(rem, lang, kw, mlow, map_put(used, flat_fn, true))
        } else {
            xar_collect_mod_flat_defs(rem, lang, kw, mlow, used)
        }
    }
}

/// Seed the `used` set with all top-level and flattened inline-module function names to prevent local
/// binder shadowing.
pub fn xar_collect_top_defs_loop(forms: Val, lang: Val, kw: Val, curmod: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((flen >= 3) && ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let base_fn = xar_sanitize_ident(fraw, lang, kw);
                let u1 = map_put(used, base_fn, true);
                let u2 = (if ((!curmod.is_none()) && al_truthy(xar_str_eq2(lang, "py", "js"))) { map_put(u1, xar_fix_ident_head(concat(xar_mod_flat_pfx(curmod, lang, kw), "__", base_fn), kw), true) } else { u1 });
                xar_collect_top_defs_loop(rem, lang, kw, curmod, u2)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f))) && al_truthy(xar_str_eq2(lang, "py", "js"))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let u1 = xar_collect_mod_flat_defs(tail(tail(f)), lang, kw, mlow, used);
                xar_collect_top_defs_loop(rem, lang, kw, curmod, u1)
            } else {
                xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
            }
        }
    }
}

/// Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
/// environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
pub fn xar_seed_def_names_loop(forms: Val, rmap: Val, lang: Val, kw: Val, curmod: Val) -> Val {
    if forms.is_none() {
        rmap
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (xar_proper_list_len(f) >= 3) && (((al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def-")) || al_eq(head(f), sym("defun-local"))) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base = xar_sanitize_ident(raw, lang, kw);
            let nm = (if ((!curmod.is_none()) && ((lang == "py") || (lang == "js"))) { xar_fix_ident_head(concat(xar_mod_flat_pfx(curmod, lang, kw), "__", base), kw) } else { base });
            xar_seed_def_names_loop(tail(forms), map_put(rmap, raw, nm), lang, kw, curmod)
        } else {
            xar_seed_def_names_loop(tail(forms), rmap, lang, kw, curmod)
        }
    }
}

/// Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
/// form list.
pub fn xar_env_seed_top_defs(forms: Val, env: Val, lang: Val) -> Val {
    let kw = xar_env_kw(env);
    let u1 = xar_collect_top_defs_loop(forms, lang, kw, xar_env_curmod(env), xar_env_used(env));
    let rm = xar_seed_def_names_loop(forms, xar_env_rmap(env), lang, kw, xar_env_curmod(env));
    vec![rm, u1, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]
}

/// Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
pub fn xar_docblock_form_p(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        ((hn == "def") || ((hn == "def-") || ((hn == "defun") || ((hn == "defun-local") || ((hn == "struct") || ((hn == "defstruct") || ((hn == "data") || ((hn == "type") || ((hn == "module") || (hn == "defmacro"))))))))))
    } else {
        None
    }
}

/// Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
pub fn xar_render_doc_prefix_loop(lines: Val, pfx: Val, empty_line: Val, acc: Val) -> Val {
    if lines.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let clean = xar_sanitize_comment(head(lines), None);
        let ln = (if al_truthy(xar_doc_blank_line_p(clean)) { empty_line } else { concat(pfx, clean, "\n") });
        xar_render_doc_prefix_loop(tail(lines), pfx, empty_line, cons(ln, acc))
    }
}

/// Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
pub fn xar_render_doc_jsdoc_body(lines: Val, acc: Val) -> Val {
    if lines.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let clean = xar_sanitize_comment(head(lines), true);
        let ln = (if al_truthy(xar_doc_blank_line_p(clean)) { " *\n" } else { concat(" * ", clean, "\n") });
        xar_render_doc_jsdoc_body(tail(lines), cons(ln, acc))
    }
}

/// Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust (`///`), Go (`//`), or Erlang (`%%`).
pub fn xar_render_docblock_lines(lines: Val, lang: Val) -> Val {
    if lines.is_none() {
        ""
    } else if (lang == "py") {
        xar_render_doc_prefix_loop(lines, "# ", "#\n", None)
    } else if ((lang == "js") || (lang == "ts")) {
        if tail(lines).is_none() {
            concat("/** ", xar_sanitize_comment(head(lines), true), " */\n")
        } else {
            concat("/**\n", xar_render_doc_jsdoc_body(lines, None), " */\n")
        }
    } else if (lang == "rust") {
        xar_render_doc_prefix_loop(lines, "/// ", "///\n", None)
    } else if (lang == "go") {
        xar_render_doc_prefix_loop(lines, "// ", "//\n", None)
    } else if (lang == "erl") {
        xar_render_doc_prefix_loop(lines, "%% ", "%%\n", None)
    } else {
        ""
    }
}

/// Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
pub fn xar_render_docblock_for(f: Val, docmap: Val, doc_pfx: Val, idx: Val, lang: Val) -> Val {
    if (docmap.is_none() || (doc_pfx.len() == 0) || (!al_truthy(xar_docblock_form_p(f)))) {
        ""
    } else {
        let lines = docmap.get(concat(doc_pfx, idx.to_string()));
        if lines.is_none() {
            ""
        } else {
            xar_render_docblock_lines(lines, lang)
        }
    }
}

/// Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
/// inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
pub fn xar_ts_ext_import_p(f: Val, stbl: Val) -> Val {
    (pairp(f) && (symbolp(head(f)) && ((head(f).to_string() == "import") && (pairp(tail(f)) && (symbolp(head(tail(f))) && (!(al_truthy(xar_inline_mod_p(string_downcase(head(tail(f)).to_string()), stbl)))))))))
}

/// Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
/// nested modules), deduplicating identical imports against `seen`.
pub fn xar_ts_hoist_mod_imports(forms: Val, stbl: Val, annotate: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        (bytes_concat(reverse(acc)), seen)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if al_truthy(xar_ts_ext_import_p(f, stbl)) {
            let code = xar_render_import_in(tail(f), "ts", stbl);
            if ((code.len() == 0) || seen.contains_key(code)) {
                xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)
            } else {
                let ann = (if al_truthy(annotate) { xar_annotate_line(f, "ts") } else { "" });
                xar_ts_hoist_mod_imports(rem, stbl, annotate, map_put(seen, code, true), cons(code, cons(ann, acc)))
            }
        } else if (pairp(f) && symbolp(head(f)) && (head(f).to_string() == "module") && (xar_proper_list_len(f) >= 2) && symbolp(head(tail(f)))) {
            let (nested, seen2) = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None);
            xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, (if (nested.len() == 0) { acc } else { cons(nested, acc) }))
        } else {
            xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)
        }
    }
}

/// Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
/// nested `pub mod` in Rust.
pub fn xar_render_module_env(form: Val, env: Val, stbl: Val, lang: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(xar_env_with_used(xar_env_empty_s(lang, stbl), xar_env_used(env)), mlow, HashMap::new(), HashMap::new());
    let menv = xar_env_seed_top_defs(body, menv0, lang);
    let bstr = xar_render_top_loop_env(body, stbl, lang, annotate, menv, docmap, doc_pfx, 0, None);
    if (lang == "py") {
        concat("# module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
    } else if (lang == "js") {
        concat("// module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
    } else if (lang == "ts") {
        concat("export namespace ", xar_fmt_mod_path(mname, "ts", xar_stbl_kw(stbl, "ts")), " {\n", xar_indent_block(bstr, "  "), "}\n\n")
    } else {
        concat(xar_wrap_rust_mods(xar_split_dot_loop(mname, 0, mname.len(), 0, None), bstr, xar_stbl_kw(stbl, "rust")), "\n")
    }
}

/// Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
/// external TypeScript ES imports above `export namespace`).
pub fn xar_render_module(form: Val, stbl: Val, lang: Val, annotate: Val) -> Val {
    let body = xar_render_module_env(form, xar_env_empty_s(lang, stbl), stbl, lang, annotate, HashMap::new(), "");
    if (lang == "ts") {
        let (hoisted, _seen) = xar_ts_hoist_mod_imports(tail(tail(form)), stbl, annotate, HashMap::new(), None);
        concat(hoisted, body)
    } else {
        body
    }
}

/// Dispatch a single top-level or module-level form
/// (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
pub fn xar_render_top_form_env(f: Val, env: Val, stbl: Val, lang: Val, annotate: Val, docmap: Val, doc_pfx: Val, idx: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && (flen >= 3) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            xar_render_defun_env(f, xar_str_eq2(hn, "defun-local", "def-"), env, stbl, lang)
        } else if ((hn == "defmacro") && (flen >= 3) && symbolp(head(tail(f)))) {
            xar_render_defun_env_ex(f, None, true, env, stbl, lang)
        } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_defstruct_env(f, env, stbl, lang)
        } else if ((hn == "data") && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_data_env(f, env, stbl, lang)
        } else if ((hn == "type") && (flen >= 3) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_type_alias_env(f, env, stbl, lang)
        } else if (hn == "export") {
            xar_render_export(tail(f), lang)
        } else if (hn == "import") {
            if ((lang == "ts") && (!xar_env_curmod(env).is_none()) && al_truthy(xar_ts_ext_import_p(f, stbl))) {
                ""
            } else {
                xar_render_import_in(tail(f), lang, stbl)
            }
        } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
            let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
            xar_render_module_env(f, env, stbl, lang, annotate, docmap, cpfx)
        } else {
            concat(xar_render_stmts(vec![f], "void", 0, env, stbl, lang, None), "\n")
        }
    } else {
        concat(xar_render_stmts(vec![f], "void", 0, env, stbl, lang, None), "\n")
    }
}

/// Render a single top-level form using a fresh scope environment backed by the symbol table.
pub fn xar_render_top_form(f: Val, stbl: Val, lang: Val) -> Val {
    xar_render_top_form_env(f, xar_env_empty_s(lang, stbl), stbl, lang, None, HashMap::new(), "", 0)
}

/// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
/// TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
pub fn xar_render_top_loop_env_seen(forms: Val, stbl: Val, lang: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(forms);
        let is_imp = (pairp(f) && (symbolp(head(f)) && (head(f).to_string() == "import")));
        let is_top_ts = ((lang == "ts") && xar_env_curmod(env).is_none());
        let is_top_ts_mod = (if al_truthy(is_top_ts) { (pairp(f) && (symbolp(head(f)) && ((head(f).to_string() == "module") && ((xar_proper_list_len(f) >= 2) && symbolp(head(tail(f))))))) } else { None });
        let env2 = (if al_truthy(is_imp) { xar_env_apply_import(env, f, stbl, lang) } else { env });
        let code = xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx);
        if (al_truthy(is_imp) && (code.len() == 0)) {
            xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, acc)
        } else if (al_truthy(is_top_ts) && al_truthy(is_imp) && al_truthy(xar_ts_ext_import_p(f, stbl)) && seen.contains_key(code)) {
            xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, acc)
        } else if al_truthy(is_top_ts_mod) {
            let (hoisted, seen2) = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None);
            let ann = (if al_truthy(annotate) { xar_annotate_line(f, lang) } else { "" });
            let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang);
            xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, cons(code, cons(doc, cons(ann, (if (hoisted.len() == 0) { acc } else { cons(hoisted, acc) })))))
        } else {
            let ann = (if al_truthy(annotate) { xar_annotate_line(f, lang) } else { "" });
            let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang);
            let seen2 = (if (al_truthy(is_top_ts) && al_truthy(is_imp) && al_truthy(xar_ts_ext_import_p(f, stbl))) { map_put(seen, code, true) } else { seen });
            xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, cons(code, cons(doc, cons(ann, acc))))
        }
    }
}

/// Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
/// `--annotate` comments.
pub fn xar_render_top_loop_env(forms: Val, stbl: Val, lang: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, acc: Val) -> Val {
    xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, HashMap::new(), acc)
}

/// Render a program's top-level forms after seeding top-level definition names into the initial scope.
pub fn xar_render_top_loop(forms: Val, stbl: Val, lang: Val, annotate: Val, acc: Val) -> Val {
    xar_render_top_loop_env(forms, stbl, lang, annotate, xar_env_seed_top_defs(forms, xar_env_empty_s(lang, stbl), lang), HashMap::new(), "", 0, acc)
}

/// Only aliases whose behaviour is identical for EVERY input (including ill-typed ones and
/// error messages) may be canonicalized: verified against the compiler.  The polymorphic
/// 1-token forms len/at/put/str/sym/int are NOT equivalent to the typed builtins
/// (string-length, vec-ref, vec-set, number-to-string, string-to-number, ...): the typed
/// ones raise on wrong types or differ on valid input (f64->str 5 = "5.0"), the polymorphic
/// ones silently accept, so rewriting one into the other would change behaviour.
pub fn xar_compact_rename_builtin(hn: Val) -> Val {
    if (hn == "string-append") {
        sym("cat")
    } else if (hn == "substring") {
        sym("sub")
    } else if (hn == "map-get") {
        sym("get")
    } else if (hn == "map-get-or") {
        sym("get-or")
    } else if (hn == "map-has") {
        sym("has")
    } else if (hn == "map-del") {
        sym("del")
    } else {
        None
    }
}

/// Record a non-wildcard bound symbol in the compact rewriter's lexical shadow set.
pub fn xar_compact_bind_sym(sym_2: Val, bound: Val) -> Val {
    if symbolp(sym_2) {
        let nm = sym_2.to_string();
        if (nm == "_") {
            bound
        } else {
            map_put(bound, nm, true)
        }
    } else {
        bound
    }
}

/// Extract the variable symbol from a possibly typed `let` binder and add it to the lexical shadow
/// set.
pub fn xar_compact_bind_lhs(lhs: Val, bound: Val) -> Val {
    let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
    xar_compact_bind_sym(sym_2, bound)
}

/// Add all parameter symbols (including rest parameters) of a `def`/`lambda` to the compact rewriter's
/// shadow set.
pub fn xar_compact_bind_params(ps: Val, bound: Val) -> Val {
    if ps.is_none() {
        bound
    } else if pairp(ps) {
        let (sym_2, _ht, _ty) = xar_split_typed_item(head(ps));
        xar_compact_bind_params(tail(ps), xar_compact_bind_sym(sym_2, bound))
    } else if symbolp(ps) {
        xar_compact_bind_sym(ps, bound)
    } else {
        bound
    }
}

/// Recursively compact refinement predicates inside typed parameter declarations while leaving plain
/// parameters untouched.
pub fn xar_compact_params_list_ctx(ps: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps) {
        let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
        if al_truthy(has_pred) {
            xar_compact_params_list_ctx(tail(ps), bound, stbl, mod_ctx, cons(vec![sym_2, ty, xar_compact_expr_ctx(pred, bound, stbl, mod_ctx)], acc))
        } else {
            xar_compact_params_list_ctx(tail(ps), bound, stbl, mod_ctx, cons(head(ps), acc))
        }
    } else {
        reverse(xar_rev_append(acc, ps))
    }
}

/// Convenience wrapper compacting parameter refinement predicates without symbol-table or module
/// context.
pub fn xar_compact_params_list(ps: Val, bound: Val, acc: Val) -> Val {
    xar_compact_params_list_ctx(ps, bound, None, None, acc)
}

/// Add all destructured binder variables of an `mv-let`/`bind` form to the compact rewriter's shadow
/// set.
pub fn xar_compact_bind_var_list(vars: Val, bound: Val) -> Val {
    if vars.is_none() {
        bound
    } else if pairp(vars) {
        xar_compact_bind_var_list(tail(vars), xar_compact_bind_lhs(head(vars), bound))
    } else if symbolp(vars) {
        xar_compact_bind_sym(vars, bound)
    } else {
        bound
    }
}

/// Collect lexical binders introduced by a list of match sub-patterns for the compact rewriter.
pub fn xar_compact_pat_bind_list(pats: Val, bound: Val) -> Val {
    if pats.is_none() {
        bound
    } else if pairp(pats) {
        xar_compact_pat_bind_list(tail(pats), xar_compact_pat_bind(head(pats), bound))
    } else {
        xar_compact_pat_bind(pats, bound)
    }
}

/// Record variable symbols bound by a `match` pattern (skipping literals, quotes, `_`, `nil`, `t`) so
/// body rewrites respect shadowing.
pub fn xar_compact_pat_bind(pat: Val, bound: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        bound
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") || (nm == "nil") || (nm == "t")) {
            bound
        } else {
            map_put(bound, nm, true)
        }
    } else if (!pairp(pat)) {
        bound
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        bound
    } else if symbolp(head(pat)) {
        xar_compact_pat_bind_list(tail(pat), bound)
    } else {
        bound
    }
}

/// Apply semantics-preserving compact canonicalization to every expression in a list.
pub fn xar_compact_expr_list_ctx(xs: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_compact_expr_list_ctx(tail(xs), bound, stbl, mod_ctx, cons(xar_compact_expr_ctx(head(xs), bound, stbl, mod_ctx), acc))
    }
}

/// Convenience wrapper compacting a list of expressions without symbol-table or module context.
pub fn xar_compact_expr_list(xs: Val, bound: Val, acc: Val) -> Val {
    xar_compact_expr_list_ctx(xs, bound, None, None, acc)
}

/// Compact parallel `let`/`par-let` binding RHS expressions under the outer shadow set while
/// accumulating newly bound names.
pub fn xar_compact_let_bnds_ctx(bnds: Val, outer_bound: Val, cur_bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), cur_bound)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let lhs = head(b);
            let rhs2 = xar_compact_expr_ctx(head(tail(b)), outer_bound, stbl, mod_ctx);
            let nb = cons(lhs, cons(rhs2, tail(tail(b))));
            let nbound = xar_compact_bind_lhs(lhs, cur_bound);
            xar_compact_let_bnds_ctx(tail(bnds), outer_bound, nbound, stbl, mod_ctx, cons(nb, acc))
        } else {
            xar_compact_let_bnds_ctx(tail(bnds), outer_bound, xar_compact_bind_lhs(b, cur_bound), stbl, mod_ctx, cons(b, acc))
        }
    }
}

/// Compact sequential `let*` bindings, extending the lexical shadow set after each binding.
pub fn xar_compact_letstar_bnds_ctx(bnds: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), bound)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            let lhs = head(b);
            let rhs2 = xar_compact_expr_ctx(head(tail(b)), bound, stbl, mod_ctx);
            let nb = cons(lhs, cons(rhs2, tail(tail(b))));
            let nbound = xar_compact_bind_lhs(lhs, bound);
            xar_compact_letstar_bnds_ctx(tail(bnds), nbound, stbl, mod_ctx, cons(nb, acc))
        } else {
            xar_compact_letstar_bnds_ctx(tail(bnds), xar_compact_bind_lhs(b, bound), stbl, mod_ctx, cons(b, acc))
        }
    }
}

/// Compact every test and body expression across all `(cond ...)` clauses.
pub fn xar_compact_cond_clauses_ctx(clauses: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xar_proper_list_p(cl))) {
            xar_compact_cond_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(xar_compact_expr_list_ctx(cl, bound, stbl, mod_ctx, None), acc))
        } else {
            xar_compact_cond_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))
        }
    }
}

/// Compact `case` clause bodies while leaving the literal key patterns in clause heads untouched.
pub fn xar_compact_case_clauses_ctx(clauses: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xar_proper_list_p(cl))) {
            let ncl = cons(head(cl), xar_compact_expr_list_ctx(tail(cl), bound, stbl, mod_ctx, None));
            xar_compact_case_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
        } else {
            xar_compact_case_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))
        }
    }
}

/// Compact `match` clause `:when` guards and bodies under each clause's pattern-extended shadow set.
pub fn xar_compact_match_clauses_ctx(clauses: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xar_proper_list_p(cl)) && pairp(tail(cl))) {
            let (pat, has_g, guard, body) = xar_split_match_clause(cl);
            let cbound = xar_compact_pat_bind(pat, bound);
            let body2 = xar_compact_expr_list_ctx(body, cbound, stbl, mod_ctx, None);
            let ncl = (if al_truthy(has_g) { cons(pat, cons(head(tail(cl)), cons(xar_compact_expr_ctx(guard, cbound, stbl, mod_ctx), body2))) } else { cons(pat, body2) });
            xar_compact_match_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
        } else {
            xar_compact_match_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))
        }
    }
}

/// Compact `recv-match` `:after` timeout clauses and pattern-guarded message clauses.
pub fn xar_compact_recv_clauses_ctx(clauses: Val, bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if clauses.is_none() {
        reverse(acc)
    } else {
        let cl = head(clauses);
        if (pairp(cl) && al_truthy(xar_proper_list_p(cl))) {
            if (pairp(head(cl)) && symbolp(head(head(cl))) && (string_downcase(head(head(cl)).to_string()) == ":after")) {
                let a0 = head(cl);
                let na0 = (if pairp(tail(a0)) { cons(head(a0), cons(xar_compact_expr_ctx(head(tail(a0)), bound, stbl, mod_ctx), tail(tail(a0)))) } else { a0 });
                let ncl = cons(na0, xar_compact_expr_list_ctx(tail(cl), bound, stbl, mod_ctx, None));
                xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
            } else {
                let (pat, has_g, guard, body) = xar_split_match_clause(cl);
                let cbound = xar_compact_pat_bind(pat, bound);
                let body2 = xar_compact_expr_list_ctx(body, cbound, stbl, mod_ctx, None);
                let ncl = (if al_truthy(has_g) { cons(pat, cons(head(tail(cl)), cons(xar_compact_expr_ctx(guard, cbound, stbl, mod_ctx), body2))) } else { cons(pat, body2) });
                xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
            }
        } else {
            xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))
        }
    }
}

/// Compact a function/lambda's optional return refinement predicate (with `result` bound and local
/// type parameters), capability header, and body forms.
pub fn xar_compact_ret_rest_tp(rest: Val, bound: Val, stbl: Val, tpset: Val, mod_ctx: Val) -> Val {
    let (has_ret, raw_ret, has_cap, cap_spec, reqs, ens, decs, body) = xar_split_defun_parts_ex(rest);
    let after_ret_list = (if al_truthy(has_ret) { {
    let r2 = tail(tail(rest));
    if al_truthy(has_cap) {
        tail(r2)
    } else {
        r2
    }
} } else { (if al_truthy(has_cap) { tail(rest) } else { rest }) });
    let comp_rest = (if (has_ret.is_none() && has_cap.is_none() && reqs.is_none() && ens.is_none() && decs.is_none()) { xar_compact_expr_list_ctx(rest, bound, stbl, mod_ctx, None) } else { xar_compact_expr_list_ctx(after_ret_list, bound, stbl, mod_ctx, None) });
    let with_cap = (if al_truthy(has_cap) { cons(cap_spec, comp_rest) } else { comp_rest });
    if (!al_truthy(has_ret)) {
        with_cap
    } else {
        let (rbase, has_rp, rpred) = xar_split_ret_refinement_tp(raw_ret, stbl, tpset, mod_ctx);
        let nret = (if al_truthy(has_rp) { vec![rbase, xar_compact_expr_ctx(rpred, map_put(bound, "result", true), stbl, mod_ctx)] } else { raw_ret });
        cons(sym("->"), cons(nret, with_cap))
    }
}

/// Compact a function/lambda's optional return refinement predicate (with `result` bound), capability
/// header, and body forms.
pub fn xar_compact_ret_rest_ctx(rest: Val, bound: Val, stbl: Val, mod_ctx: Val) -> Val {
    xar_compact_ret_rest_tp(rest, bound, stbl, None, mod_ctx)
}

/// Convenience wrapper compacting a function/lambda tail without symbol-table or module context.
pub fn xar_compact_ret_rest(rest: Val, bound: Val) -> Val {
    xar_compact_ret_rest_ctx(rest, bound, None, None)
}

/// Quasiquote depth-aware walker for AST compact rewriting (Sol-5):
/// never rewrites heads or keywords inside quasiquoted data; only rewrites active unquoted code at depth 1.
pub fn xar_compact_qq_ctx(expr: Val, depth: Val, bound: Val, stbl: Val, mod_ctx: Val) -> Val {
    if (!pairp(expr)) {
        expr
    } else if (symbolp(head(expr)) && al_truthy(xar_proper_list_p(expr)) && (xar_proper_list_len(expr) == 2)) {
        let hn = head(expr).to_string();
        if (hn == "quasiquote") {
            vec![head(expr), xar_compact_qq_ctx(head(tail(expr)), al_wrap((depth + 1)), bound, stbl, mod_ctx)]
        } else if ((hn == "unquote") || (hn == "unquote-splicing")) {
            if (depth == 1) {
                vec![head(expr), xar_compact_expr_ctx(head(tail(expr)), bound, stbl, mod_ctx)]
            } else {
                vec![head(expr), xar_compact_qq_ctx(head(tail(expr)), al_wrap((depth - 1)), bound, stbl, mod_ctx)]
            }
        } else {
            cons(xar_compact_qq_ctx(head(expr), depth, bound, stbl, mod_ctx), xar_compact_qq_ctx(tail(expr), depth, bound, stbl, mod_ctx))
        }
    } else {
        cons(xar_compact_qq_ctx(head(expr), depth, bound, stbl, mod_ctx), xar_compact_qq_ctx(tail(expr), depth, bound, stbl, mod_ctx))
    }
}

/// AST-level compact canonicalizer rewriting exact aliases (`mv-let`->`bind`, 0-arg `make-map`->`map`,
/// `string-append`->`cat`, etc.) while respecting lexical shadowing.
pub fn xar_compact_expr_ctx(expr: Val, bound: Val, stbl: Val, mod_ctx: Val) -> Val {
    if ((!pairp(expr)) || (!al_truthy(xar_proper_list_p(expr)))) {
        expr
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            cons(xar_compact_expr_ctx(hd, bound, stbl, mod_ctx), xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))
        } else {
            let hn = hd.to_string();
            if al_truthy(xar_str_eq2(hn, "quote", "__xa_vec_lit")) {
                expr
            } else if ((hn == "quasiquote") && (xar_proper_list_len(args) == 1)) {
                vec![hd, xar_compact_qq_ctx(head(args), 1, bound, stbl, mod_ctx)]
            } else if (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod2 = xar_compact_expr_ctx(head(tail(args)), bound, stbl, mod_ctx);
                let bound2 = xar_compact_bind_var_list(vars, bound);
                let body2 = xar_compact_expr_list_ctx(tail(tail(args)), bound2, stbl, mod_ctx, None);
                cons(sym("bind"), cons(vars, cons(prod2, body2)))
            } else if (al_truthy(xar_str_eq2(hn, "let", "par-let")) && pairp(args) && al_truthy(xar_proper_list_p(head(args)))) {
                let (bnds2, bound2) = xar_compact_let_bnds_ctx(head(args), bound, bound, stbl, mod_ctx, None);
                cons((if (hn == "par-let") { sym("par-let") } else { sym("let") }), cons(bnds2, xar_compact_expr_list_ctx(tail(args), bound2, stbl, mod_ctx, None)))
            } else if ((hn == "let*") && pairp(args) && al_truthy(xar_proper_list_p(head(args)))) {
                let (bnds2, bound2) = xar_compact_letstar_bnds_ctx(head(args), bound, stbl, mod_ctx, None);
                cons(sym("let*"), cons(bnds2, xar_compact_expr_list_ctx(tail(args), bound2, stbl, mod_ctx, None)))
            } else if ((hn == "lambda") && pairp(args)) {
                let params = head(args);
                let bound2 = xar_compact_bind_params(params, bound);
                let params2 = xar_compact_params_list_ctx(params, bound2, stbl, mod_ctx, None);
                let rest2 = xar_compact_ret_rest_ctx(tail(args), bound2, stbl, mod_ctx);
                cons(sym("lambda"), cons(params2, rest2))
            } else if (hn == "cond") {
                cons(sym("cond"), xar_compact_cond_clauses_ctx(args, bound, stbl, mod_ctx, None))
            } else if ((hn == "case") && pairp(args)) {
                cons(sym("case"), cons(xar_compact_expr_ctx(head(args), bound, stbl, mod_ctx), xar_compact_case_clauses_ctx(tail(args), bound, stbl, mod_ctx, None)))
            } else if ((hn == "match") && pairp(args)) {
                cons(sym("match"), cons(xar_compact_expr_ctx(head(args), bound, stbl, mod_ctx), xar_compact_match_clauses_ctx(tail(args), bound, stbl, mod_ctx, None)))
            } else if ((hn == "recv-match") && pairp(args)) {
                cons(sym("recv-match"), xar_compact_recv_clauses_ctx(args, bound, stbl, mod_ctx, None))
            } else if al_truthy(xar_str_eq2(hn, "with-arena", "->>")) {
                cons(hd, xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))
            } else if ((hn == "make-map") && args.is_none()) {
                if (bound.contains_key("make-map") || bound.contains_key("map")) {
                    expr
                } else {
                    vec![sym("map")]
                }
            } else {
                let ren = (if bound.contains_key(hn) { None } else { xar_compact_rename_builtin(hn) });
                let nhd = (if ((!ren.is_none()) && (!bound.contains_key(ren.to_string()))) { ren } else { hd });
                cons(nhd, xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))
            }
        }
    }
}

/// Convenience wrapper running AST-level compact canonicalization with no symbol-table or module
/// context.
pub fn xar_compact_expr(expr: Val, bound: Val) -> Val {
    xar_compact_expr_ctx(expr, bound, None, None)
}

/// Canonicalize top-level declarations (`defun`->`def`, `defun-local`->`def-`, `defstruct`->`struct`)
/// with top-level shadow bindings seeded in `top-bound`.
pub fn xar_compact_top_form_ctx_b(f: Val, top_bound: Val, stbl: Val, mod_ctx: Val) -> Val {
    if (!(pairp(f) && symbolp(head(f)) && al_truthy(xar_proper_list_p(f)))) {
        xar_compact_expr_ctx(f, top_bound, stbl, mod_ctx)
    } else {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && (flen >= 3) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, _fraw, tps) = xar_split_fn_hdr(head(tail(f)));
            let nhd = (if al_truthy(xar_str_eq2(hn, "defun", "def")) { sym("def") } else { sym("def-") });
            let fname = head(tail(f));
            let tpset = (if tps.is_none() { None } else { xar_tparam_strs_to_set(tps, HashMap::new()) });
            let params = head(tail(tail(f)));
            let rest = tail(tail(tail(f)));
            let bound = xar_compact_bind_params(params, top_bound);
            let params2 = xar_compact_params_list_ctx(params, bound, stbl, mod_ctx, None);
            let rest2 = xar_compact_ret_rest_tp(rest, bound, stbl, tpset, mod_ctx);
            cons(nhd, cons(fname, cons(params2, rest2)))
        } else if ((hn == "defmacro") && (flen >= 4) && symbolp(head(tail(f)))) {
            let params = head(tail(tail(f)));
            let body = tail(tail(tail(f)));
            let bound = xar_compact_bind_params(params, top_bound);
            cons(head(f), cons(head(tail(f)), cons(params, xar_compact_expr_list_ctx(body, bound, stbl, mod_ctx, None))))
        } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            cons(sym("struct"), tail(f))
        } else if ((hn == "data") && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            f
        } else if ((hn == "type") && (flen >= 3) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            f
        } else if al_truthy(xar_str_eq2(hn, "export", "import")) {
            f
        } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
            let mpfx = string_downcase(head(tail(f)).to_string());
            cons(sym("module"), cons(head(tail(f)), xar_compact_forms_ctx_loop(tail(tail(f)), top_bound, stbl, xar_mod_ctx_empty(mpfx), None)))
        } else {
            xar_compact_expr_ctx(f, top_bound, stbl, mod_ctx)
        }
    }
}

/// Canonicalize a top-level declaration without pre-seeded top-level shadow bindings.
pub fn xar_compact_top_form_ctx(f: Val, stbl: Val, mod_ctx: Val) -> Val {
    xar_compact_top_form_ctx_b(f, HashMap::new(), stbl, mod_ctx)
}

/// Convenience wrapper canonicalizing a single top-level form without symbol-table or module context.
pub fn xar_compact_top_form(f: Val) -> Val {
    xar_compact_top_form_ctx(f, None, None)
}

/// Inner loop for `xar-compact-forms-ctx` carrying top-level shadow bindings across forms.
pub fn xar_compact_forms_ctx_loop(forms: Val, top_bound: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let mctx2 = (if (pairp(f) && symbolp(head(f)) && (head(f).to_string() == "import")) { xar_mod_ctx_apply_import(mod_ctx, f, stbl) } else { mod_ctx });
        xar_compact_forms_ctx_loop(tail(forms), top_bound, stbl, mctx2, cons(xar_compact_top_form_ctx_b(f, top_bound, stbl, mod_ctx), acc))
    }
}

/// Canonicalize a sequence of top-level forms while propagating `(import ...)` context and
/// top-level user definitions (`def`/`defmacro`/`data`/`struct`) for shadow-safe renaming.
pub fn xar_compact_forms_ctx(forms: Val, stbl: Val, mod_ctx: Val, acc: Val) -> Val {
    xar_compact_forms_ctx_loop(forms, xar_cs_collect_topfns(forms), stbl, mod_ctx, acc)
}

/// Convenience wrapper canonicalizing a form list without symbol-table or module context.
pub fn xar_compact_forms(forms: Val, acc: Val) -> Val {
    xar_compact_forms_ctx(forms, None, None, acc)
}

/// Tail-recursive flat formatter (handles strings with escapes, 'quote, #(vec), dotted pairs)
/// Split a cons chain into its reversed proper elements and dotted tail, stopping before
/// `__xa_vec_lit` tails.
pub fn xar_fmt_collect_list(cur: Val, acc: Val) -> Val {
    if (pairp(cur) && (!(symbolp(head(cur)) && al_eq(head(cur), sym("__xa_vec_lit"))))) {
        xar_fmt_collect_list(tail(cur), cons(head(cur), acc))
    } else {
        cons(acc, cur)
    }
}

/// Push reversed list elements separated by spaces onto the flat formatter's explicit work stack.
pub fn xar_fmt_push_rev_elems(relems: Val, stk: Val) -> Val {
    if relems.is_none() {
        stk
    } else {
        let nxt = tail(relems);
        let s1 = cons(cons(1, head(relems)), stk);
        let s2 = (if nxt.is_none() { s1 } else { cons(cons(0, " "), s1) });
        xar_fmt_push_rev_elems(nxt, s2)
    }
}

/// Tail-recursive stack machine serializing an S-expression onto a single line with escaped strings,
/// `'quote`, `#(vec)`, and dotted pairs.
pub fn xar_fmt_compact_flat_loop(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        bytes_concat(reverse(out))
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let item = tail(top);
        if (tag == 0) {
            xar_fmt_compact_flat_loop(rem, cons(item, out))
        } else if item.is_none() {
            xar_fmt_compact_flat_loop(rem, cons("nil", out))
        } else if al_eq(item, true) {
            xar_fmt_compact_flat_loop(rem, cons("t", out))
        } else if symbolp(item) {
            xar_fmt_compact_flat_loop(rem, cons(item.to_string(), out))
        } else if numberp(item) {
            xar_fmt_compact_flat_loop(rem, cons(item.to_string(), out))
        } else if f64p(item) {
            xar_fmt_compact_flat_loop(rem, cons(item.to_string(), out))
        } else if stringp(item) {
            xar_fmt_compact_flat_loop(rem, cons(xar_escape_str(item), out))
        } else if vecp(item) {
            let relems = reverse(xar_vec_to_list(item));
            let s1 = cons(cons(0, ")"), rem);
            let s2 = xar_fmt_push_rev_elems(relems, s1);
            xar_fmt_compact_flat_loop(s2, cons("#(", out))
        } else if pairp(item) {
            if (symbolp(head(item)) && al_eq(head(item), sym("quote")) && pairp(tail(item)) && tail(tail(item)).is_none()) {
                xar_fmt_compact_flat_loop(cons(cons(1, head(tail(item))), rem), cons("'", out))
            } else if (symbolp(head(item)) && al_eq(head(item), sym("__xa_vec_lit")) && al_truthy(xar_proper_list_p(tail(item)))) {
                let relems = reverse(tail(item));
                let s1 = cons(cons(0, ")"), rem);
                let s2 = xar_fmt_push_rev_elems(relems, s1);
                xar_fmt_compact_flat_loop(s2, cons("#(", out))
            } else if (symbolp(head(item)) && (al_eq(head(item), sym("fn")) || al_eq(head(item), sym("function"))) && pairp(tail(item)) && head(tail(item)).is_none() && pairp(tail(tail(item))) && tail(tail(tail(item))).is_none()) {
                xar_fmt_compact_flat_loop(cons(cons(0, concat("(", head(item).to_string(), " () ")), cons(cons(1, head(tail(tail(item)))), cons(cons(0, ")"), rem))), out)
            } else {
                let col = xar_fmt_collect_list(item, None);
                let relems = head(col);
                let tail_2 = tail(col);
                let s1 = cons(cons(0, ")"), rem);
                let s2 = (if tail_2.is_none() { s1 } else { cons(cons(0, " . "), cons(cons(1, tail_2), s1)) });
                let s3 = xar_fmt_push_rev_elems(relems, s2);
                xar_fmt_compact_flat_loop(s3, cons("(", out))
            }
        } else {
            xar_fmt_compact_flat_loop(rem, cons(format_sexp(item), out))
        }
    }
}

/// Format an S-expression as a single flat canonical line.
pub fn xar_fmt_compact_flat(val: Val) -> Val {
    xar_fmt_compact_flat_loop(vec![cons(1, val)], None)
}

/// Prevent single-line collapsing when an empty parameter/binding list (`nil`) must print as `()` via
/// multi-line formatting.
pub fn xar_fmt_compact_has_empty_bindlist_p(node: Val) -> Val {
    if (pairp(node) && symbolp(head(node))) {
        let hn = head(node).to_string();
        if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
            (pairp(tail(node)) && (pairp(tail(tail(node))) && head(tail(tail(node))).is_none()))
        } else if ((hn == "lambda") || (hn == "let") || (hn == "par-let") || (hn == "let*") || (hn == "bind") || (hn == "mv-let")) {
            (pairp(tail(node)) && head(tail(node)).is_none())
        } else {
            None
        }
    } else {
        None
    }
}

/// Format a parameter or binder list, printing empty `nil` as `()` instead of `nil`.
pub fn xar_fmt_compact_params(ps: Val) -> Val {
    if ps.is_none() {
        "()"
    } else {
        xar_fmt_compact_flat(ps)
    }
}

/// Format a sequence of indented child forms separated by a precomputed newline-and-padding string.
pub fn xar_fmt_compact_items(items: Val, col: Val, sep: Val, acc: Val) -> Val {
    if items.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = xar_fmt_compact_node(head(items), col);
        xar_fmt_compact_items(tail(items), col, sep, cons(s, cons(sep, acc)))
    }
}

/// Pretty-print a `let`/`let*` binding pair on one line if it fits within column limits, or break
/// before its RHS.
pub fn xar_fmt_compact_binding(b: Val, bcol: Val) -> Val {
    let bflat = xar_fmt_compact_flat(b);
    if ((bflat.len() <= 72) && (al_wrap((bcol + bflat.len())) <= 96)) {
        bflat
    } else if (pairp(b) && al_truthy(xar_proper_list_p(b)) && (xar_proper_list_len(b) == 2)) {
        let lhs_s = xar_fmt_compact_flat(head(b));
        let rhs = head(tail(b));
        let rhs_col = al_wrap((bcol + al_wrap((lhs_s.len() + 2))));
        if (rhs_col <= 60) {
            concat("(", lhs_s, " ", xar_fmt_compact_node(rhs, rhs_col), ")")
        } else {
            concat("(", lhs_s, "\n", xar_spaces_loop(al_wrap((bcol + 2)), None), xar_fmt_compact_node(rhs, al_wrap((bcol + 2))), ")")
        }
    } else {
        bflat
    }
}

/// Pretty-print a `let`/`let*` binding list with each binding aligned at the opening binding column.
pub fn xar_fmt_compact_bindings(bnds: Val, bcol: Val, first: Val, acc: Val) -> Val {
    if bnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let bs = xar_fmt_compact_binding(head(bnds), bcol);
        let pfx = (if al_truthy(first) { "" } else { concat("\n", xar_spaces_loop(bcol, None)) });
        xar_fmt_compact_bindings(tail(bnds), bcol, None, cons(bs, cons(pfx, acc)))
    }
}

/// Pretty-print a `cond`/`case`/`match` clause flat when short, or with indented body lines when long.
pub fn xar_fmt_compact_clause(cl: Val, col: Val) -> Val {
    let cflat = xar_fmt_compact_flat(cl);
    if ((cflat.len() <= 72) && (al_wrap((col + cflat.len())) <= 96)) {
        cflat
    } else if (pairp(cl) && al_truthy(xar_proper_list_p(cl))) {
        let head_s = xar_fmt_compact_node(head(cl), al_wrap((col + 1)));
        let sep = concat("\n", xar_spaces_loop(al_wrap((col + 2)), None));
        let body_s = xar_fmt_compact_items(tail(cl), al_wrap((col + 2)), sep, None);
        concat("(", head_s, body_s, ")")
    } else {
        cflat
    }
}

/// Pretty-print a sequence of `cond`/`case`/`match` clauses separated by a newline and indentation.
pub fn xar_fmt_compact_clauses(clauses: Val, col: Val, sep: Val, acc: Val) -> Val {
    if clauses.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let cs = xar_fmt_compact_clause(head(clauses), col);
        xar_fmt_compact_clauses(tail(clauses), col, sep, cons(cs, cons(sep, acc)))
    }
}

/// Pretty-print `def`/`def-`/`defun`/`lambda` keeping name, params, optional `-> RetType`, and
/// capability spec on the header line.
pub fn xar_fmt_compact_defun(hn: Val, node: Val, col: Val) -> Val {
    let is_lam = (hn == "lambda");
    let params = (if al_truthy(is_lam) { head(tail(node)) } else { head(tail(tail(node))) });
    let pstr = xar_fmt_compact_params(params);
    let hdr0 = (if al_truthy(is_lam) { concat("(lambda ", pstr) } else { concat("(", hn, " ", xar_fmt_compact_flat(head(tail(node))), " ", pstr) });
    let rest = (if al_truthy(is_lam) { tail(tail(node)) } else { tail(tail(tail(node))) });
    let has_ret = (pairp(rest) && (symbolp(head(rest)) && (al_eq(head(rest), sym("->")) && (pairp(tail(rest)) && pairp(tail(tail(rest)))))));
    let hdr1 = (if al_truthy(has_ret) { concat(hdr0, " -> ", xar_fmt_compact_flat(head(tail(rest)))) } else { hdr0 });
    let rest1 = (if al_truthy(has_ret) { tail(tail(rest)) } else { rest });
    let has_cap = (if pairp(rest1) { (if al_truthy(xar_cap_spec_valid_p(head(rest1))) { pairp(tail(rest1)) } else { None }) } else { None });
    let hdr = (if al_truthy(has_cap) { concat(hdr1, " ", xar_fmt_compact_flat(head(rest1))) } else { hdr1 });
    let body = (if al_truthy(has_cap) { tail(rest1) } else { rest1 });
    let bcol = al_wrap((col + 2));
    let sep = concat("\n", xar_spaces_loop(bcol, None));
    concat(hdr, xar_fmt_compact_items(body, bcol, sep, None), ")")
}

/// Pretty-print `let`/`par-let`/`let*` with column-aligned bindings and 2-space indented body forms.
pub fn xar_fmt_compact_let(hn: Val, node: Val, col: Val) -> Val {
    let bnds = head(tail(node));
    let body = tail(tail(node));
    let bcol = al_wrap((col + (if (hn == "let") { 6 } else { (if (hn == "let*") { 7 } else { 10 }) })));
    let bnds_s = (if bnds.is_none() { "()" } else { concat("(", xar_fmt_compact_bindings(bnds, bcol, true, None), ")") });
    let body_col = al_wrap((col + 2));
    let sep = concat("\n", xar_spaces_loop(body_col, None));
    concat("(", hn, " ", bnds_s, xar_fmt_compact_items(body, body_col, sep, None), ")")
}

/// Pretty-print `bind`/`mv-let`, keeping short producer expressions on the header line and wrapping
/// long ones.
pub fn xar_fmt_compact_bind(hn: Val, node: Val, col: Val) -> Val {
    let vars_s = xar_fmt_compact_params(head(tail(node)));
    let prod = head(tail(tail(node)));
    let body = tail(tail(tail(node)));
    let pflat = xar_fmt_compact_flat(prod);
    let bcol = al_wrap((col + 2));
    let sep = concat("\n", xar_spaces_loop(bcol, None));
    let pfx_len = al_wrap((hn.len() + al_wrap((vars_s.len() + 3))));
    let prod_s = (if ((pflat.len() <= 64) && (al_wrap((col + al_wrap((pfx_len + pflat.len())))) <= 96)) { concat(" ", pflat) } else { concat(sep, xar_fmt_compact_node(prod, bcol)) });
    concat("(", hn, " ", vars_s, prod_s, xar_fmt_compact_items(body, bcol, sep, None), ")")
}

/// Pretty-print `(if test then else)` with the test on the header line and branches indented by 2
/// spaces.
pub fn xar_fmt_compact_if(node: Val, col: Val) -> Val {
    let tst = head(tail(node));
    let thn = head(tail(tail(node)));
    let els_rest = tail(tail(tail(node)));
    let tflat = xar_fmt_compact_flat(tst);
    let tst_s = (if (al_wrap((col + al_wrap((4 + tflat.len())))) <= 88) { tflat } else { xar_fmt_compact_node(tst, al_wrap((col + 4))) });
    let bcol = al_wrap((col + 2));
    let sep = concat("\n", xar_spaces_loop(bcol, None));
    let thn_s = concat(sep, xar_fmt_compact_node(thn, bcol));
    let els_s = (if els_rest.is_none() { "" } else { concat(sep, xar_fmt_compact_node(head(els_rest), bcol)) });
    concat("(if ", tst_s, thn_s, els_s, ")")
}

/// Pretty-print any compact S-expression node, keeping forms under 72 chars (and column 96) flat and
/// breaking special forms idiomatically.
pub fn xar_fmt_compact_node(node: Val, col: Val) -> Val {
    if ((!pairp(node)) || (!al_truthy(xar_proper_list_p(node)))) {
        xar_fmt_compact_flat(node)
    } else {
        let hd = head(node);
        if (symbolp(hd) && ((al_eq(hd, sym("quote")) && pairp(tail(node)) && tail(tail(node)).is_none()) || al_eq(hd, sym("__xa_vec_lit")))) {
            xar_fmt_compact_flat(node)
        } else {
            let flat = xar_fmt_compact_flat(node);
            let flen = flat.len();
            let short_ok = ((flen <= 72) && ((al_wrap((col + flen)) <= 96) && (!al_truthy(xar_fmt_compact_has_empty_bindlist_p(node)))));
            if al_truthy(short_ok) {
                flat
            } else if symbolp(hd) {
                let hn = hd.to_string();
                let len_2 = xar_proper_list_len(node);
                if (((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) && (len_2 >= 3)) {
                    xar_fmt_compact_defun(hn, node, col)
                } else if ((hn == "lambda") && (len_2 >= 2)) {
                    xar_fmt_compact_defun(hn, node, col)
                } else if (((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) && (len_2 >= 2)) {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(", hn, " ", xar_fmt_compact_flat(head(tail(node))), xar_fmt_compact_items(tail(tail(node)), bcol, sep, None), ")")
                } else if (al_truthy(xar_str_eq2(hn, "fn", "function")) && (len_2 == 3) && head(tail(node)).is_none()) {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(", hn, " ()", xar_fmt_compact_items(tail(tail(node)), bcol, sep, None), ")")
                } else if (((hn == "let") || (hn == "par-let") || (hn == "let*")) && (len_2 >= 2) && al_truthy(xar_proper_list_p(head(tail(node))))) {
                    xar_fmt_compact_let(hn, node, col)
                } else if (al_truthy(xar_str_eq2(hn, "bind", "mv-let")) && (len_2 >= 3)) {
                    xar_fmt_compact_bind(hn, node, col)
                } else if ((hn == "if") && ((len_2 == 3) || (len_2 == 4))) {
                    xar_fmt_compact_if(node, col)
                } else if (hn == "cond") {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(cond", xar_fmt_compact_clauses(tail(node), bcol, sep, None), ")")
                } else if (al_truthy(xar_str_eq2(hn, "case", "match")) && (len_2 >= 2)) {
                    let scrut = head(tail(node));
                    let sflat = xar_fmt_compact_flat(scrut);
                    let scol = al_wrap((col + al_wrap((hn.len() + 2))));
                    let scrut_s = (if (al_wrap((scol + sflat.len())) <= 88) { sflat } else { xar_fmt_compact_node(scrut, scol) });
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(", hn, " ", scrut_s, xar_fmt_compact_clauses(tail(tail(node)), bcol, sep, None), ")")
                } else if (hn == "progn") {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(progn", xar_fmt_compact_items(tail(node), bcol, sep, None), ")")
                } else if (hn == "with-arena") {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(with-arena", xar_fmt_compact_items(tail(node), bcol, sep, None), ")")
                } else if ((hn == "recv-match") && (len_2 >= 1)) {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(recv-match", xar_fmt_compact_clauses(tail(node), bcol, sep, None), ")")
                } else if ((hn == "module") && (len_2 >= 2)) {
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    concat("(module ", xar_fmt_compact_flat(head(tail(node))), xar_fmt_compact_items(tail(tail(node)), bcol, sep, None), ")")
                } else {
                    let args = tail(node);
                    let bcol = al_wrap((col + 2));
                    let sep = concat("\n", xar_spaces_loop(bcol, None));
                    if args.is_none() {
                        concat("(", hn, ")")
                    } else {
                        let a0flat = xar_fmt_compact_flat(head(args));
                        if (pairp(tail(args)) && (a0flat.len() <= 44) && (al_wrap((col + al_wrap((hn.len() + al_wrap((2 + a0flat.len())))))) <= 76)) {
                            concat("(", hn, " ", a0flat, xar_fmt_compact_items(tail(args), bcol, sep, None), ")")
                        } else {
                            concat("(", hn, xar_fmt_compact_items(args, bcol, sep, None), ")")
                        }
                    }
                }
            } else {
                let hd_s = xar_fmt_compact_node(hd, al_wrap((col + 1)));
                let bcol = al_wrap((col + 2));
                let sep = concat("\n", xar_spaces_loop(bcol, None));
                concat("(", hd_s, xar_fmt_compact_items(tail(node), bcol, sep, None), ")")
            }
        }
    }
}

/// Pretty-print all compacted top-level forms separated by blank lines with optional `; Alien:` source
/// annotations.
pub fn xar_fmt_compact_top_loop(raw_forms: Val, cmp_forms: Val, annotate: Val, acc: Val) -> Val {
    if cmp_forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let rf = head(raw_forms);
        let cf = head(cmp_forms);
        let ann = (if al_truthy(annotate) { xar_annotate_line(rf, "compact") } else { "" });
        let code = xar_fmt_compact_node(cf, 0);
        let tail_2 = (if tail(cmp_forms).is_none() { "\n" } else { "\n\n" });
        xar_fmt_compact_top_loop(tail(raw_forms), tail(cmp_forms), annotate, cons(tail_2, cons(code, cons(ann, acc))))
    }
}

/// Run AST-based compact canonicalization and pretty-printing (used when comments/layout do not need
/// to be preserved).
pub fn xar_render_compact(forms: Val, _path: Val, opts: Val) -> Val {
    let stats = xar_prescan(forms);
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let annotate = (if opts.is_none() { None } else { opts.get("annotate") });
    let cforms = xar_compact_forms_ctx(forms, al_at(stats, 7), HashMap::new(), None);
    let out = xar_fmt_compact_top_loop(forms, cforms, annotate, None);
    let lines = xar_count_lines(out);
    (out, df, st, ef, lines)
}

/// Source-preserving, comment-preserving, indentation-preserving lexical-scope-aware rewriter
/// Map exact 1:1 long builtin names to their short Alien aliases as strings for in-place source
/// rewriting.
pub fn xar_cs_rename_builtin(hn: Val) -> Val {
    if (hn == "string-append") {
        "cat"
    } else if (hn == "substring") {
        "sub"
    } else if (hn == "map-get") {
        "get"
    } else if (hn == "map-get-or") {
        "get-or"
    } else if (hn == "map-has") {
        "has"
    } else if (hn == "map-del") {
        "del"
    } else {
        None
    }
}

/// Collect top-level and inline-module user function names so the source rewriter never renames
/// shadowed builtins.
/// Record generated struct accessor (`S-field`) and updater (`S-with-field`) names in the top-level shadow map.
pub fn xar_cs_add_struct_fields(sn: Val, fnames: Val, acc: Val) -> Val {
    if fnames.is_none() {
        acc
    } else {
        let fn_ = string_downcase(head(fnames).to_string());
        xar_cs_add_struct_fields(sn, tail(fnames), map_put(map_put(acc, concat(sn, "-", fn_), true), concat(sn, "-with-", fn_), true))
    }
}

/// Record generated data variant field accessor (`V-field`) names in the top-level shadow map.
pub fn xar_cs_add_data_fields(vn: Val, fnames: Val, acc: Val) -> Val {
    if fnames.is_none() {
        acc
    } else {
        let fn_ = string_downcase(head(fnames).to_string());
        xar_cs_add_data_fields(vn, tail(fnames), map_put(acc, concat(vn, "-", fn_), true))
    }
}

/// Record generated data constructor, predicate (`V-p`), and field accessor names in the top-level shadow map.
pub fn xar_cs_add_data_variants(vs: Val, acc: Val) -> Val {
    if vs.is_none() {
        acc
    } else {
        let v = head(vs);
        if symbolp(v) {
            let vn = string_downcase(v.to_string());
            xar_cs_add_data_variants(tail(vs), map_put(map_put(acc, vn, true), concat(vn, "-p"), true))
        } else if (pairp(v) && symbolp(head(v))) {
            let vn = string_downcase(head(v).to_string());
            let __th_1 = true;
            let __th_2 = map_put(map_put(acc, vn, true), concat(vn, "-p"), __th_1);
            let __th_3 = xar_cs_add_data_fields(vn, xar_field_names_loop(tail(v), None), __th_2);
            xar_cs_add_data_variants(tail(vs), __th_3)
        } else {
            xar_cs_add_data_variants(tail(vs), acc)
        }
    }
}

/// Record a list of imported symbol names in the top-level shadow map.
pub fn xar_cs_add_sym_list(syms: Val, acc: Val) -> Val {
    if (!pairp(syms)) {
        acc
    } else {
        let s = head(syms);
        xar_cs_add_sym_list(tail(syms), (if symbolp(s) { map_put(acc, string_downcase(s.to_string()), true) } else { acc }))
    }
}

/// Collect all top-level and module-nested definition, macro, struct, data, and `:only`-imported names that shadow builtin aliases.
pub fn xar_cs_collect_topfns_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f))) {
            if ((al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun-local")) || al_eq(head(f), sym("def-"))) && pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                xar_cs_collect_topfns_loop(rem, map_put(acc, string_downcase(fraw), true))
            } else if (al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f)))) {
                xar_cs_collect_topfns_loop(rem, map_put(acc, string_downcase(head(tail(f)).to_string()), true))
            } else if ((al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) && pairp(tail(f))) {
                let (_ssym, sraw, _tps) = xar_split_type_hdr(head(tail(f)));
                if (sraw.len() == 0) {
                    xar_cs_collect_topfns_loop(rem, acc)
                } else {
                    let sn = string_downcase(sraw);
                    let a1 = map_put(map_put(map_put(acc, concat("make-", sn), true), concat(sn, "-p"), true), concat(sn, "?"), true);
                    let fnames = xar_field_names_loop(xar_struct_fields(f, None), None);
                    let a2 = xar_cs_add_struct_fields(sn, fnames, a1);
                    xar_cs_collect_topfns_loop(rem, a2)
                }
            } else if (al_eq(head(f), sym("data")) && pairp(tail(f))) {
                let (_dsym, draw, _tps) = xar_split_type_hdr(head(tail(f)));
                if (draw.len() == 0) {
                    xar_cs_collect_topfns_loop(rem, acc)
                } else {
                    let dn = string_downcase(draw);
                    let __th_1 = true;
                    let __th_2 = map_put(acc, concat(dn, "-p"), __th_1);
                    let __th_3 = xar_cs_add_data_variants(tail(tail(f)), __th_2);
                    xar_cs_collect_topfns_loop(rem, __th_3)
                }
            } else if (al_eq(head(f), sym("import")) && pairp(tail(f))) {
                let (has_al, _alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
                let a1 = (if ((!al_truthy(has_al)) && al_truthy(has_on) && pairp(onlys)) { xar_cs_add_sym_list(onlys, acc) } else { acc });
                xar_cs_collect_topfns_loop(rem, a1)
            } else if (al_eq(head(f), sym("module")) && pairp(tail(f)) && pairp(tail(tail(f)))) {
                xar_cs_collect_topfns_loop(rem, xar_cs_collect_topfns_loop(tail(tail(f)), acc))
            } else {
                xar_cs_collect_topfns_loop(rem, acc)
            }
        } else {
            xar_cs_collect_topfns_loop(rem, acc)
        }
    }
}

/// Build the set of user-defined top-level function names for shadowing checks in the
/// source-preserving compact rewriter.
pub fn xar_cs_collect_topfns(forms: Val) -> Val {
    xar_cs_collect_topfns_loop(forms, HashMap::new())
}

/// Advance past a backslash-escaped string literal during raw-source compact rewriting.
pub fn xar_cs_skip_str_esc(s: Val, idx: Val, n: Val) -> Val {
    if (idx >= n) {
        n
    } else {
        let cc = al_at(s, idx);
        if (cc == 34) {
            al_wrap((idx + 1))
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            xar_cs_skip_str_esc(s, al_wrap((idx + 2)), n)
        } else {
            xar_cs_skip_str_esc(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Skip over a string literal verbatim so comments and text inside strings are never rewritten.
pub fn xar_cs_skip_str(s: Val, start: Val, n: Val) -> Val {
    let q = bytes_find_byte(s, start, 34);
    if (q < 0) {
        n
    } else {
        let bs = xar_find_bs_before(s, start, q);
        if (bs < 0) {
            al_wrap((q + 1))
        } else {
            xar_cs_skip_str_esc(s, bs, n)
        }
    }
}

/// Decode a |...| pipe-escaped symbol token using Alien's One Reader rules (\n, \t, \r, \x -> x)
pub fn xar_cs_bar_name_loop(s: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        bytes_concat(reverse(acc))
    } else if ((al_at(s, i) == 92) && (al_wrap((i + 1)) < end)) {
        let e = al_at(s, al_wrap((i + 1)));
        xar_cs_bar_name_loop(s, al_wrap((i + 2)), end, cons((if (e == 110) { "\n" } else { (if (e == 116) { "\t" } else { (if (e == 114) { "\r" } else { (&s[al_wrap((i + 1))..al_wrap((i + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }), acc))
    } else {
        xar_cs_bar_name_loop(s, al_wrap((i + 1)), end, cons((&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    }
}

pub fn xar_cs_bar_tok_p(s: Val, i: Val, end: Val) -> Val {
    ((al_wrap((end - i)) >= 2) && ((al_at(s, i) == 124) && (al_at(s, al_wrap((end - 1))) == 124)))
}

pub fn xar_cs_decode_sym(s: Val, i: Val, end: Val) -> Val {
    if al_truthy(xar_cs_bar_tok_p(s, i, end)) {
        string_downcase(xar_cs_bar_name_loop(s, al_wrap((i + 1)), al_wrap((end - 1)), None))
    } else {
        string_downcase((&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Return the lowercased identifier name if a raw token can introduce a lexical binding (rejecting
/// numbers, `#`, `.`, `_`, `nil`, `t`).
pub fn xar_cs_bindable_sym(s: Val, i: Val, end: Val) -> Val {
    let len_2 = al_wrap((end - i));
    if (len_2 <= 0) {
        None
    } else if al_truthy(xar_cs_bar_tok_p(s, i, end)) {
        let low = string_downcase(xar_cs_bar_name_loop(s, al_wrap((i + 1)), al_wrap((end - 1)), None));
        if (low == "_") {
            None
        } else if (low == "nil") {
            "|nil"
        } else {
            low
        }
    } else {
        let c0 = al_at(s, i);
        if ((c0 >= 48) && (c0 <= 57)) {
            None
        } else if (c0 == 35) {
            None
        } else if ((c0 == 45) && (len_2 > 1) && al_truthy({
    let c1 = al_at(s, al_wrap((i + 1)));
    ((c1 >= 48) && (c1 <= 57))
})) {
            None
        } else if ((len_2 == 1) && ((c0 == 46) || (c0 == 95))) {
            None
        } else {
            let low = string_downcase((&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if al_truthy(xar_str_eq2(low, "nil", "t")) {
                None
            } else {
                low
            }
        }
    }
}

/// Apply pending reader prefixes ('q, 'qq, 'uq) in source order to parent (fq, qq) -> (values nfq nqq)
pub fn xar_cs_apply_pending_loop(ops: Val, fq: Val, qq: Val) -> Val {
    if ops.is_none() {
        (fq, qq)
    } else {
        let op = head(ops);
        if (fq > 0) {
            (1, qq)
        } else if al_eq(op, sym("q")) {
            (1, qq)
        } else if al_eq(op, sym("qq")) {
            xar_cs_apply_pending_loop(tail(ops), 0, al_wrap((qq + 1)))
        } else if al_eq(op, sym("uq")) {
            xar_cs_apply_pending_loop(tail(ops), 0, (if (qq > 0) { al_wrap((qq - 1)) } else { 0 }))
        } else {
            xar_cs_apply_pending_loop(tail(ops), fq, qq)
        }
    }
}

pub fn xar_cs_apply_pending(pending: Val, fq: Val, qq: Val) -> Val {
    if pending.is_none() {
        (fq, qq)
    } else {
        xar_cs_apply_pending_loop(reverse(pending), fq, qq)
    }
}

/// Increment a parser-stack frame's element index and clear transient `ret-ty` state after consuming
/// one form.
pub fn xar_cs_bump(fr: Val) -> Val {
    let ctx = al_at(fr, 5);
    vec![al_at(fr, 0), al_wrap((al_at(fr, 1) + 1)), al_at(fr, 2), al_at(fr, 3), al_at(fr, 4), (if al_eq(ctx, sym("ret-ty")) { None } else { ctx }), al_at(fr, 6)]
}

/// Pop a completed S-expression frame in the source rewriter and propagate bound variables (`params`,
/// `bnds`, `pat`) into its parent.
pub fn xar_cs_close_frame(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        if rem.is_none() {
            None
        } else {
            let fk = al_at(fr, 0);
            let fextra = al_at(fr, 4);
            let par = head(rem);
            let pk = al_at(par, 0);
            let pidx = al_wrap((al_at(par, 1) + 1));
            let pq = al_at(par, 2);
            let pbound = al_at(par, 3);
            let pextra = al_at(par, 4);
            let pctx = (if al_eq(al_at(par, 5), sym("ret-ty")) { None } else { al_at(par, 5) });
            let pqq = al_at(par, 6);
            let npar = (if al_eq(fk, sym("params")) { (if al_eq(pk, sym("bind")) { vec![pk, pidx, pq, pbound, fextra, pctx, pqq] } else { vec![pk, pidx, pq, fextra, pextra, pctx, pqq] }) } else { (if al_eq(fk, sym("param-pair")) { (if (al_eq(pk, sym("params")) || al_eq(pk, sym("bnd"))) { vec![pk, pidx, pq, pbound, fextra, pctx, pqq] } else { vec![pk, pidx, pq, pbound, pextra, pctx, pqq] }) } else { (if al_eq(fk, sym("bnd")) { (if al_eq(pk, sym("bnds")) { vec![pk, pidx, pq, pbound, fextra, pctx, pqq] } else { (if al_eq(pk, sym("bnds-star")) { vec![pk, pidx, pq, fextra, fextra, pctx, pqq] } else { vec![pk, pidx, pq, pbound, pextra, pctx, pqq] }) }) } else { (if (al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star"))) { (if (al_eq(pk, sym("let")) || al_eq(pk, sym("par-let")) || al_eq(pk, sym("let*"))) { vec![pk, pidx, pq, fextra, pextra, pctx, pqq] } else { vec![pk, pidx, pq, pbound, pextra, pctx, pqq] }) } else { (if al_eq(fk, sym("pat")) { (if al_eq(pk, sym("match-cl")) { vec![pk, pidx, pq, fextra, pextra, pctx, pqq] } else { (if al_eq(pk, sym("pat")) { vec![pk, pidx, pq, pbound, fextra, pctx, pqq] } else { vec![pk, pidx, pq, pbound, pextra, pctx, pqq] }) }) } else { vec![pk, pidx, pq, pbound, pextra, pctx, pqq] }) }) }) }) });
            cons(npar, tail(rem))
        }
    }
}

/// Push a context-typed frame (`expr`, `params`, `bnds`, `pat`, `raw`, etc.) on `(` to track lexical
/// scope and quote nesting.
pub fn xar_cs_push_open(stk: Val, pending: Val) -> Val {
    if stk.is_none() {
        let (nfq, nqq) = xar_cs_apply_pending(pending, 0, 0);
        cons(vec![(if (nfq > 0) { sym("raw") } else { sym("expr") }), 0, nfq, HashMap::new(), None, None, nqq], None)
    } else {
        let fr = head(stk);
        let fk = al_at(fr, 0);
        let fidx = al_at(fr, 1);
        let fq = al_at(fr, 2);
        let fbound = al_at(fr, 3);
        let fextra = al_at(fr, 4);
        let fctx = al_at(fr, 5);
        let fqq = al_at(fr, 6);
        let (nfq, nqq) = xar_cs_apply_pending(pending, fq, fqq);
        let child = (if ((!pending.is_none()) && (nfq > 0)) { vec![sym("raw"), 0, 1, fbound, None, None, 0] } else { (if (pending.is_none() && al_eq(fk, sym("params"))) { vec![sym("param-pair"), 0, 1, fbound, fextra, None, 0] } else { (if (pending.is_none() && (al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star")))) { vec![sym("bnd"), 0, 0, fbound, fextra, None, 0] } else { (if (pending.is_none() && al_eq(fk, sym("bnd")) && (fidx == 0)) { vec![sym("param-pair"), 0, 1, fbound, fextra, None, 0] } else { (if (pending.is_none() && al_eq(fk, sym("pat")) && (!(al_eq(fctx, sym("no-bind")))) && (fidx >= 1)) { vec![sym("pat"), 0, 1, fbound, fextra, None, 0] } else { (if (nfq > 0) { vec![sym("raw"), 0, 1, fbound, None, None, 0] } else { (if (nqq > 0) { vec![sym("expr"), 0, 0, fbound, None, None, nqq] } else { (if (al_eq(fk, sym("defun")) && (fidx == 1)) { vec![sym("raw"), 0, 1, fbound, None, None, 0] } else { (if ((al_eq(fk, sym("defun")) && (fidx == 2)) || (al_eq(fk, sym("lambda")) && (fidx == 1)) || (al_eq(fk, sym("bind")) && (fidx == 1))) { vec![sym("params"), 0, 1, fbound, fbound, None, 0] } else { (if ((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) && al_eq(fctx, sym("ret-ty"))) { vec![sym("raw"), 0, 1, fbound, None, None, 0] } else { (if ((al_eq(fk, sym("let")) || al_eq(fk, sym("par-let"))) && (fidx == 1)) { vec![sym("bnds"), 0, 1, fbound, fbound, None, 0] } else { (if (al_eq(fk, sym("let*")) && (fidx == 1)) { vec![sym("bnds-star"), 0, 1, fbound, fbound, None, 0] } else { (if (al_eq(fk, sym("case")) && (fidx >= 2)) { vec![sym("case-cl"), 0, 0, fbound, None, None, 0] } else { (if (al_eq(fk, sym("case-cl")) && (fidx == 0)) { vec![sym("raw"), 0, 1, fbound, None, None, 0] } else { (if (al_eq(fk, sym("match")) && (fidx >= 2)) { vec![sym("match-cl"), 0, 0, fbound, None, None, 0] } else { (if (al_eq(fk, sym("recv-match")) && (fidx >= 1)) { vec![sym("match-cl"), 0, 0, fbound, None, None, 0] } else { (if (al_eq(fk, sym("match-cl")) && (fidx == 0)) { vec![sym("pat"), 0, 1, fbound, fbound, None, 0] } else { {
    let ebound = (if (al_eq(fk, sym("bind")) && (fidx >= 3)) { fextra } else { fbound });
    vec![sym("expr"), 0, 0, ebound, None, None, 0]
} }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) });
        cons(child, stk)
    }
}

/// Flush the unmodified raw-source slice up to the current token and append its canonical replacement.
pub fn xar_cs_emit(src: Val, span_start: Val, i: Val, rep: Val, out: Val) -> Val {
    let out1 = (if (span_start < i) { cons((&src[span_start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), out) } else { out });
    cons(rep, out1)
}

/// Process one raw atom token: update binding frames, track `->` return types, and rewrite unshadowed
/// aliases (`defun`, `mv-let`, `string-append`, etc.).
pub fn xar_cs_handle_atom(src: Val, i: Val, end: Val, n: Val, topfns: Val, stk: Val, pending: Val, span_start: Val, out: Val) -> Val {
    if stk.is_none() {
        (None, span_start, out)
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        let fk = al_at(fr, 0);
        let fidx = al_at(fr, 1);
        let fq = al_at(fr, 2);
        let fbound = al_at(fr, 3);
        let fextra = al_at(fr, 4);
        let fctx = al_at(fr, 5);
        let fqq = al_at(fr, 6);
        let (afq, aqq) = xar_cs_apply_pending(pending, fq, fqq);
        if (!pending.is_none()) {
            (cons(xar_cs_bump(fr), rem), span_start, out)
        } else if (afq > 0) {
            if (al_eq(fk, sym("params")) || (al_eq(fk, sym("param-pair")) && (fidx == 0))) {
                let nm = xar_cs_bindable_sym(src, i, end);
                if nm.is_none() {
                    (cons(xar_cs_bump(fr), rem), span_start, out)
                } else {
                    (cons(vec![fk, al_wrap((fidx + 1)), fq, fbound, map_put(fextra, nm, true), fctx, fqq], rem), span_start, out)
                }
            } else if (al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star"))) {
                let nm = xar_cs_bindable_sym(src, i, end);
                if nm.is_none() {
                    (cons(xar_cs_bump(fr), rem), span_start, out)
                } else {
                    let nextra = map_put(fextra, nm, true);
                    let nbound = (if al_eq(fk, sym("bnds-star")) { nextra } else { fbound });
                    (cons(vec![fk, al_wrap((fidx + 1)), fq, nbound, nextra, fctx, fqq], rem), span_start, out)
                }
            } else if al_eq(fk, sym("pat")) {
                if (fidx == 0) {
                    let hn = xar_cs_decode_sym(src, i, end);
                    let nctx = (if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == ":after")) { sym("no-bind") } else { fctx });
                    (cons(vec![fk, 1, fq, fbound, fextra, nctx, fqq], rem), span_start, out)
                } else if (!(al_eq(fctx, sym("no-bind")))) {
                    let nm = xar_cs_bindable_sym(src, i, end);
                    if nm.is_none() {
                        (cons(xar_cs_bump(fr), rem), span_start, out)
                    } else {
                        (cons(vec![fk, al_wrap((fidx + 1)), fq, fbound, map_put(fextra, nm, true), fctx, fqq], rem), span_start, out)
                    }
                } else {
                    (cons(xar_cs_bump(fr), rem), span_start, out)
                }
            } else {
                (cons(xar_cs_bump(fr), rem), span_start, out)
            }
        } else if (aqq > 0) {
            if (al_eq(fk, sym("expr")) && (fidx == 0)) {
                let hn = xar_cs_decode_sym(src, i, end);
                if (hn == "quasiquote") {
                    (cons(vec![sym("qq"), 1, 0, fbound, fextra, None, al_wrap((fqq + 1))], rem), span_start, out)
                } else if ((hn == "unquote") || (hn == "unquote-splicing")) {
                    (cons(vec![sym("uq"), 1, 0, fbound, fextra, None, al_wrap((fqq - 1))], rem), span_start, out)
                } else {
                    (cons(xar_cs_bump(fr), rem), span_start, out)
                }
            } else {
                (cons(xar_cs_bump(fr), rem), span_start, out)
            }
        } else if (al_eq(fk, sym("bnd")) && (fidx == 0)) {
            let nm = xar_cs_bindable_sym(src, i, end);
            if nm.is_none() {
                (cons(xar_cs_bump(fr), rem), span_start, out)
            } else {
                (cons(vec![fk, 1, 0, fbound, map_put(fextra, nm, true), fctx, 0], rem), span_start, out)
            }
        } else if (al_eq(fk, sym("match-cl")) && (fidx == 0)) {
            let nm = xar_cs_bindable_sym(src, i, end);
            if nm.is_none() {
                (cons(xar_cs_bump(fr), rem), span_start, out)
            } else {
                (cons(vec![fk, 1, 0, map_put(fbound, nm, true), fextra, fctx, 0], rem), span_start, out)
            }
        } else if (al_eq(fk, sym("case-cl")) && (fidx == 0)) {
            (cons(xar_cs_bump(fr), rem), span_start, out)
        } else if ((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) && al_eq(fctx, sym("ret-ty"))) {
            (cons(vec![fk, al_wrap((fidx + 1)), 0, fbound, fextra, None, 0], rem), span_start, out)
        } else if ((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) && (fidx == (if al_eq(fk, sym("defun")) { 3 } else { 2 }))) {
            if ((al_wrap((end - i)) == 2) && (al_at(src, i) == 45) && (al_at(src, al_wrap((i + 1))) == 62)) {
                (cons(vec![fk, al_wrap((fidx + 1)), 0, fbound, fextra, sym("ret-ty"), 0], rem), span_start, out)
            } else {
                (cons(xar_cs_bump(fr), rem), span_start, out)
            }
        } else if (al_eq(fk, sym("expr")) && (fidx == 0)) {
            let hn = xar_cs_decode_sym(src, i, end);
            let is_bar = xar_cs_bar_tok_p(src, i, end);
            if ((hn == "quote") || (hn == "export") || (hn == "import")) {
                (cons(vec![fk, 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "quasiquote") {
                (cons(vec![sym("qq"), 1, 0, fbound, fextra, None, 1], rem), span_start, out)
            } else if al_truthy(xar_str_eq2(hn, "defun", "def")) {
                let nfr = vec![sym("defun"), 1, 0, fbound, fextra, None, 0];
                if ((!al_truthy(is_bar)) && (hn == "defun")) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "def", out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            } else if al_truthy(xar_str_eq2(hn, "defun-local", "def-")) {
                let nfr = vec![sym("defun"), 1, 0, fbound, fextra, None, 0];
                if ((!al_truthy(is_bar)) && (hn == "defun-local")) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "def-", out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            } else if (hn == "defmacro") {
                (cons(vec![sym("defun"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "lambda") {
                (cons(vec![sym("lambda"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "let") {
                (cons(vec![sym("let"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "par-let") {
                (cons(vec![sym("par-let"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "let*") {
                (cons(vec![sym("let*"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if al_truthy(xar_str_eq2(hn, "mv-let", "bind")) {
                let nfr = vec![sym("bind"), 1, 0, fbound, fbound, None, 0];
                if ((!al_truthy(is_bar)) && (hn == "mv-let")) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "bind", out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            } else if (hn == "case") {
                (cons(vec![sym("case"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "match") {
                (cons(vec![sym("match"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "recv-match") {
                (cons(vec![sym("recv-match"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            } else if al_truthy(xar_str_eq2(hn, "defstruct", "struct")) {
                let nfr = vec![sym("struct"), 1, 1, fbound, fextra, None, 0];
                if ((!al_truthy(is_bar)) && (hn == "defstruct")) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "struct", out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            } else if (hn == "data") {
                (cons(vec![sym("struct"), 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "type") {
                (cons(vec![sym("struct"), 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            } else if (hn == "make-map") {
                let nfr = vec![sym("expr"), 1, 0, fbound, fextra, None, 0];
                if ((!al_truthy(is_bar)) && (!fbound.contains_key("make-map")) && (!topfns.contains_key("make-map")) && (!fbound.contains_key("map")) && (!topfns.contains_key("map")) && al_truthy({
    let nxt = xar_skip_ws(src, end, n);
    ((nxt < n) && (al_at(src, nxt) == 41))
})) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "map", out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            } else {
                let nfr = vec![sym("expr"), 1, 0, fbound, fextra, None, 0];
                let rep = (if al_truthy(is_bar) { None } else { xar_cs_rename_builtin(hn) });
                if ((!rep.is_none()) && (!fbound.contains_key(hn)) && (!topfns.contains_key(hn)) && (!fbound.contains_key(rep)) && (!topfns.contains_key(rep))) {
                    (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, rep, out))
                } else {
                    (cons(nfr, rem), span_start, out)
                }
            }
        } else {
            (cons(xar_cs_bump(fr), rem), span_start, out)
        }
    }
}

/// Single-pass streaming source rewriter preserving comments, whitespace, and indentation while
/// canonicalizing exact aliases.
pub fn xar_cs_loop(src: Val, idx: Val, n: Val, topfns: Val, stk: Val, pending: Val, span_start: Val, out: Val) -> Val {
    let i = xar_skip_ws(src, idx, n);
    if (i >= n) {
        let final_out = (if (span_start < n) { cons((&src[span_start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), out) } else { out });
        bytes_concat(reverse(final_out))
    } else {
        let cc = al_at(src, i);
        if (cc == 39) {
            xar_cs_loop(src, al_wrap((i + 1)), n, topfns, stk, cons(sym("q"), pending), span_start, out)
        } else if (cc == 96) {
            xar_cs_loop(src, al_wrap((i + 1)), n, topfns, stk, cons(sym("qq"), pending), span_start, out)
        } else if (cc == 44) {
            let nxt = (if ((al_wrap((i + 1)) < n) && (al_at(src, al_wrap((i + 1))) == 64)) { al_wrap((i + 2)) } else { al_wrap((i + 1)) });
            xar_cs_loop(src, nxt, n, topfns, stk, cons(sym("uq"), pending), span_start, out)
        } else if (cc == 40) {
            xar_cs_loop(src, al_wrap((i + 1)), n, topfns, xar_cs_push_open(stk, pending), None, span_start, out)
        } else if ((cc == 35) && (al_wrap((i + 1)) < n) && (al_at(src, al_wrap((i + 1))) == 40)) {
            let b = (if stk.is_none() { HashMap::new() } else { al_at(head(stk), 3) });
            xar_cs_loop(src, al_wrap((i + 2)), n, topfns, cons(vec![sym("raw"), 0, 1, b, None, None, 0], stk), None, span_start, out)
        } else if (cc == 41) {
            xar_cs_loop(src, al_wrap((i + 1)), n, topfns, xar_cs_close_frame(stk), None, span_start, out)
        } else if (cc == 34) {
            let nidx = xar_cs_skip_str(src, al_wrap((i + 1)), n);
            let nstk = (if stk.is_none() { None } else { cons(xar_cs_bump(head(stk)), tail(stk)) });
            xar_cs_loop(src, nidx, n, topfns, nstk, None, span_start, out)
        } else {
            let end = xar_atom_end(src, i, n, al_wrap((i + 1)));
            let (nstk, nspan, nout) = xar_cs_handle_atom(src, i, end, n, topfns, stk, pending, span_start, out);
            xar_cs_loop(src, end, n, topfns, nstk, None, nspan, nout)
        }
    }
}

/// Entry point rewriting raw Alien source text in place with lexical-scope-aware compact alias
/// canonicalization.
pub fn xar_compact_src_rewrite(src: Val, forms: Val) -> Val {
    let n = src.len();
    xar_cs_loop(src, xar_skip_shebang(src, n), n, xar_cs_collect_topfns(forms), None, None, 0, None)
}

/// Render compact Alien by preserving original layout/comments via `xar-compact-src-rewrite` inside a
/// temporary arena.
pub fn xar_render_compact_src(src: Val, forms: Val, _opts: Val) -> Val {
    let r = {
    let stats = xar_prescan(forms);
    let out = xar_compact_src_rewrite(src, forms);
    vec![out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
};
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Collects every declared ADT variant name (lowercased), descending into module bodies.
pub fn xar_mnorm_variants(forms: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else if (pairp(head(forms)) && symbolp(head(head(forms))) && al_truthy(xar_proper_list_p(head(forms)))) {
        let f = head(forms);
        let hn = string_downcase(head(f).to_string());
        xar_mnorm_variants(tail(forms), (if ((hn == "data") && pairp(tail(f))) { xar_mnorm_variant_names(tail(tail(f)), acc) } else { (if ((hn == "module") && pairp(tail(f))) { xar_mnorm_variants(tail(tail(f)), acc) } else { acc }) }))
    } else {
        xar_mnorm_variants(tail(forms), acc)
    }
}

/// Adds the names of a `data` form's variant specs (bare symbols or `(Name fields...)`).
pub fn xar_mnorm_variant_names(vs: Val, acc: Val) -> Val {
    if (!pairp(vs)) {
        acc
    } else if (symbolp(head(vs)) && (!head(vs).is_none())) {
        xar_mnorm_variant_names(tail(vs), map_put(acc, string_downcase(head(vs).to_string()), true))
    } else if (pairp(head(vs)) && symbolp(head(head(vs))) && (!head(head(vs)).is_none())) {
        xar_mnorm_variant_names(tail(vs), map_put(acc, string_downcase(head(head(vs)).to_string()), true))
    } else {
        xar_mnorm_variant_names(tail(vs), acc)
    }
}

/// Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative).
pub fn xar_mnorm_alt_vars(pat: Val, vars: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = string_downcase(pat.to_string());
        if ((nm == "_") || (nm == "nil") || (nm == "t") || vars.contains_key(nm) || (string_find(nm, "/", 0) >= 0)) {
            acc
        } else {
            map_put(acc, nm, true)
        }
    } else if (pairp(pat) && al_truthy(xar_proper_list_p(pat)) && symbolp(head(pat))) {
        if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
            acc
        } else if al_eq(head(pat), sym("or")) {
            if pairp(tail(pat)) {
                xar_mnorm_alt_vars(head(tail(pat)), vars, acc)
            } else {
                acc
            }
        } else {
            xar_mnorm_alt_vars_list(tail(pat), vars, acc)
        }
    } else {
        acc
    }
}

/// Folds `xar-mnorm-alt-vars` over the sub-patterns of a compound pattern.
pub fn xar_mnorm_alt_vars_list(pats: Val, vars: Val, acc: Val) -> Val {
    if pairp(pats) {
        xar_mnorm_alt_vars_list(tail(pats), vars, xar_mnorm_alt_vars(head(pats), vars, acc))
    } else {
        acc
    }
}

/// Raises the compiler's error for an empty `or` or for `or` alternatives binding different variables, at any depth.
pub fn xar_mnorm_check_pat(pat: Val, vars: Val) -> Val {
    if (!(pairp(pat) && al_truthy(xar_proper_list_p(pat)) && symbolp(head(pat)))) {
        true
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        true
    } else if al_eq(head(pat), sym("or")) {
        if tail(pat).is_none() {
            panic!("{}", "Match error: invalid or-pattern");
        } else {
            let ref_ = xar_mnorm_alt_vars(head(tail(pat)), vars, HashMap::new());
            xar_mnorm_check_alts(tail(tail(pat)), vars, ref_);
            xar_mnorm_check_pats(tail(pat), vars)
        }
    } else {
        xar_mnorm_check_pats(tail(pat), vars)
    }
}

/// Checks every sub-pattern of a compound pattern.
pub fn xar_mnorm_check_pats(pats: Val, vars: Val) -> Val {
    if pairp(pats) {
        xar_mnorm_check_pat(head(pats), vars);
        xar_mnorm_check_pats(tail(pats), vars)
    } else {
        true
    }
}

/// Compares each remaining `or` alternative's bound-variable set with the first alternative's.
pub fn xar_mnorm_check_alts(alts: Val, vars: Val, ref_: Val) -> Val {
    if alts.is_none() {
        true
    } else {
        let vs = xar_mnorm_alt_vars(head(alts), vars, HashMap::new());
        if ((vs.len() == ref_.len()) && al_truthy(xar_map_same_keys_loop(map_keys(vs), ref_))) {
            xar_mnorm_check_alts(tail(alts), vars, ref_)
        } else {
            panic!("{}", "Match error: or-pattern alternatives must bind identical variables");
        }
    }
}

/// Returns the ADT constructor an alternative requires (a declared variant name), or nil.
pub fn xar_mnorm_ctor(pat: Val, vars: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && vars.contains_key(string_downcase(pat.to_string()))) {
        string_downcase(pat.to_string())
    } else if (pairp(pat) && symbolp(head(pat)) && (!head(pat).is_none()) && vars.contains_key(string_downcase(head(pat).to_string()))) {
        string_downcase(head(pat).to_string())
    } else {
        None
    }
}

/// Proves two patterns can never match the same value (different constructors, literals or vector arities at some
/// common position); nil means they may overlap.
pub fn xar_mnorm_disjoint_p(p1: Val, p2: Val, vars: Val) -> Val {
    let c1 = xar_mnorm_ctor(p1, vars);
    let c2 = xar_mnorm_ctor(p2, vars);
    if ((!c1.is_none()) && (!c2.is_none())) {
        if (c1 == c2) {
            (if pairp(p1) { (if pairp(p2) { xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars) } else { None }) } else { None })
        } else {
            true
        }
    } else if (numberp(p1) && numberp(p2)) {
        (!(p1 == p2))
    } else if (stringp(p1) && stringp(p2)) {
        (!(p1 == p2))
    } else if ((p1.is_none() && al_eq(p2, true)) || (al_eq(p1, true) && p2.is_none())) {
        true
    } else if (pairp(p1) && pairp(p2) && al_eq(head(p1), sym("cons")) && al_eq(head(p2), sym("cons")) && (xar_proper_list_len(p1) == 3) && (xar_proper_list_len(p2) == 3)) {
        xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
    } else if (pairp(p1) && pairp(p2) && al_eq(head(p1), sym("vec")) && al_eq(head(p2), sym("vec")) && al_truthy(xar_proper_list_p(p1)) && al_truthy(xar_proper_list_p(p2))) {
        if (xar_proper_list_len(p1) == xar_proper_list_len(p2)) {
            xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
        } else {
            true
        }
    } else if (pairp(p1) && pairp(p2) && al_eq(head(p1), sym("list")) && al_eq(head(p2), sym("list")) && al_truthy(xar_proper_list_p(p1)) && al_truthy(xar_proper_list_p(p2))) {
        if (xar_proper_list_len(p1) == xar_proper_list_len(p2)) {
            xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
        } else {
            true
        }
    } else if ((al_truthy(xar_mnorm_seq_kind_p(p1, sym("list"))) && al_truthy(xar_mnorm_seq_kind_p(p2, sym("vec")))) || (al_truthy(xar_mnorm_seq_kind_p(p1, sym("vec"))) && al_truthy(xar_mnorm_seq_kind_p(p2, sym("list"))))) {
        true
    } else {
        None
    }
}

/// Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
pub fn xar_mnorm_seq_kind_p(p: Val, kind: Val) -> Val {
    (if pairp(p) { (if symbolp(head(p)) { (if al_eq(kind, sym("vec")) { al_eq(head(p), sym("vec")) } else { (al_eq(head(p), sym("cons")) || al_eq(head(p), sym("list"))) }) } else { None }) } else { None })
}

/// Tests whether some pair of corresponding sub-patterns is disjoint.
pub fn xar_mnorm_disjoint_list_p(ps1: Val, ps2: Val, vars: Val) -> Val {
    if ((!pairp(ps1)) || (!pairp(ps2))) {
        None
    } else if al_truthy(xar_mnorm_disjoint_p(head(ps1), head(ps2), vars)) {
        true
    } else {
        xar_mnorm_disjoint_list_p(tail(ps1), tail(ps2), vars)
    }
}

/// Tests whether the alternatives of an `or` pattern are pairwise disjoint.
pub fn xar_mnorm_alts_disjoint_p(alts: Val, vars: Val) -> Val {
    if alts.is_none() {
        true
    } else if al_truthy(xar_mnorm_disjoint_all_p(head(alts), tail(alts), vars)) {
        xar_mnorm_alts_disjoint_p(tail(alts), vars)
    } else {
        None
    }
}

/// Tests whether an alternative is disjoint from every alternative in a list.
pub fn xar_mnorm_disjoint_all_p(p: Val, ps: Val, vars: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(xar_mnorm_disjoint_p(p, head(ps), vars)) {
        xar_mnorm_disjoint_all_p(p, tail(ps), vars)
    } else {
        None
    }
}

/// Finds a variable-binding `or` the target cannot render faithfully: any in Go (its if-chain drops `or` bindings), a
/// guarded overlapping one in Rust/Erlang (they re-run the guard per alternative, Alien runs it on the first match).
pub fn xar_mnorm_bad_or_p(pat: Val, vars: Val, lang: Val, hasg: Val) -> Val {
    if (!(pairp(pat) && al_truthy(xar_proper_list_p(pat)) && symbolp(head(pat)))) {
        None
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        None
    } else if (al_eq(head(pat), sym("or")) && ((xar_mnorm_alt_vars(pat, vars, HashMap::new())).len() > 0) && ((lang == "go") || (al_truthy(hasg) && ((lang == "rust") || (lang == "erl")) && (!(al_truthy(xar_mnorm_alts_disjoint_p(tail(pat), vars))))))) {
        true
    } else {
        xar_mnorm_bad_or_list_p(tail(pat), vars, lang, hasg)
    }
}

/// Tests whether any sub-pattern contains an unsupported binding `or`.
pub fn xar_mnorm_bad_or_list_p(pats: Val, vars: Val, lang: Val, hasg: Val) -> Val {
    if (!pairp(pats)) {
        None
    } else if al_truthy(xar_mnorm_bad_or_p(head(pats), vars, lang, hasg)) {
        true
    } else {
        xar_mnorm_bad_or_list_p(tail(pats), vars, lang, hasg)
    }
}

/// Normalizes and validates the clause patterns of a `match`/`recv-match` clause list (`:after` arms kept).
pub fn xar_mnorm_clauses(cls: Val, vars: Val, lang: Val, racc: Val) -> Val {
    if cls.is_none() {
        reverse(racc)
    } else if (!pairp(cls)) {
        xar_rev_append(racc, cls)
    } else if (!pairp(head(cls))) {
        xar_mnorm_clauses(tail(cls), vars, lang, cons(head(cls), racc))
    } else {
        let cl = head(cls);
        let pat = head(cl);
        let hasg = (pairp(tail(cl)) && (symbolp(head(tail(cl))) && ((!head(tail(cl)).is_none()) && (string_downcase(head(tail(cl)).to_string()) == ":when"))));
        if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
            xar_mnorm_clauses(tail(cls), vars, lang, cons(cl, racc))
        } else if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
            xar_mnorm_clauses(tail(cls), vars, lang, cons(cons(sym("_"), tail(cl)), racc))
        } else {
            xar_mnorm_check_pat(pat, vars);
            if al_truthy(xar_mnorm_bad_or_p(pat, vars, lang, hasg)) {
                panic!("{}", (if (lang == "go") { "Match error: go rendering does not support variable-binding or-patterns" } else { concat("Match error: ", lang, " rendering does not support a guarded variable-binding or-pattern", " with overlapping alternatives") }));
            }
            xar_mnorm_clauses(tail(cls), vars, lang, cons(cl, racc))
        }
    }
}

/// Normalizes the clause patterns of one `match`/`recv-match` form.
pub fn xar_mnorm_match_form(e: Val, vars: Val, lang: Val) -> Val {
    if al_eq(head(e), sym("recv-match")) {
        cons(head(e), xar_mnorm_clauses(tail(e), vars, lang, None))
    } else if pairp(tail(e)) {
        cons(head(e), cons(head(tail(e)), xar_mnorm_clauses(tail(tail(e)), vars, lang, None)))
    } else {
        e
    }
}

/// Explicit-stack rewriter applying `xar-mnorm-match-form` to every `match`/`recv-match`; quoted data untouched.
pub fn xar_mnorm_eval(e: Val, vars: Val, lang: Val, kstk: Val) -> Val {
    if ((!pairp(e)) || (!al_truthy(xar_proper_list_p(e))) || al_eq(head(e), sym("quote")) || al_eq(head(e), sym("__xa_vec_lit")) || al_eq(head(e), sym("quasiquote"))) {
        xar_mnorm_cont(e, vars, lang, kstk)
    } else {
        let e2 = (if (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match"))) { xar_mnorm_match_form(e, vars, lang) } else { e });
        xar_mnorm_eval(head(e2), vars, lang, cons(vec![None, tail(e2)], kstk))
    }
}

/// Continuation step of `xar-mnorm-eval` rebuilding normalized lists bottom-up.
pub fn xar_mnorm_cont(val: Val, vars: Val, lang: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let done = cons(val, al_at(fr, 0));
        let todo = al_at(fr, 1);
        if todo.is_none() {
            xar_mnorm_cont(reverse(done), vars, lang, tail(kstk))
        } else {
            xar_mnorm_eval(head(todo), vars, lang, cons(vec![done, tail(todo)], tail(kstk)))
        }
    }
}

/// Normalizes every match clause pattern of a program before rendering it in `lang`.
pub fn xar_mnorm_forms(forms: Val, lang: Val) -> Val {
    xar_mnorm_eval(forms, xar_mnorm_variants(forms, HashMap::new()), lang, None)
}

/// Full rendering pipeline: pre-scan, injective mangling, PascalCase collision fix, banner, body,
/// minimal `al_*` prelude, and UTF-8 byte escaping.
pub fn xar_render_program_with_cases(forms0: Val, lang: Val, annotate: Val, cases: Val, docmap: Val) -> Val {
    let forms = (if (lang == "compact") { forms0 } else { xar_mnorm_forms(forms0, lang) });
    xar_render_program_dispatch(forms, lang, annotate, cases, docmap)
}

/// Dispatches a (normalized) program to the compact, Go, Erlang or shared py/js/ts/rust renderer.
pub fn xar_render_program_dispatch(forms: Val, lang: Val, annotate: Val, cases: Val, docmap: Val) -> Val {
    if (lang == "compact") {
        xar_render_compact(forms, "", (if al_truthy(annotate) { map_put(HashMap::new(), "annotate", true) } else { HashMap::new() }))
    } else if (lang == "go") {
        xar_render_go_program_full(forms, annotate, cases, docmap)
    } else if (lang == "erl") {
        xar_render_erl_program_docs(forms, annotate, cases, docmap)
    } else {
        let r = {
    let stats = xar_prescan_with_cases(forms, cases);
    let stbl = xar_fix_pascal_collisions(map_put(al_at(stats, 7), concat("__kw_", lang), xar_build_mangle(forms, lang)));
    let banner0 = xar_render_banner(stats, lang);
    let body = xar_render_top_loop_env(forms, stbl, lang, annotate, xar_env_seed_top_defs(forms, xar_env_empty_s(lang, stbl), lang), docmap, "t:", 0, None);
    let banner = (if ((lang == "py") && (!(al_truthy(xar_str_contains_p(banner0, "from __future__ import annotations")))) && (stbl.contains_key("__has_type_alias") || al_truthy(xar_str_contains_p(body, "Callable[")))) { concat(banner0, "from __future__ import annotations\n") } else { banner0 });
    let prelude = xar_render_prelude(body, lang);
    let out = xar_fix_bytes((if (body.len() == 0) { banner } else { concat(banner, prelude, "\n", body) }), lang);
    vec![out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
};
        (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
    }
}

/// Render a parsed program while scanning raw source text first to preserve original type/variant
/// casing and positional docblocks across all rendered target languages.
pub fn xar_render_program_src(src: Val, forms: Val, lang: Val, annotate: Val) -> Val {
    let docmap = (if (lang == "compact") { HashMap::new() } else { xar_scan_docblocks(src) });
    xar_render_program_with_cases(forms, lang, annotate, xar_scan_decl_cases(src), docmap)
}

/// Render a parsed program without raw source casing metadata.
pub fn xar_render_program(forms: Val, lang: Val, annotate: Val) -> Val {
    xar_render_program_with_cases(forms, lang, annotate, HashMap::new(), HashMap::new())
}

/// Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache.
pub fn xar_go_tabs_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 4) {
        xar_go_tabs_loop(al_wrap((n - 4)), cons("\t\t\t\t", acc))
    } else {
        xar_go_tabs_loop(al_wrap((n - 1)), cons("\t", acc))
    }
}

/// Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6.
pub fn xar_go_indent(lvl: Val) -> Val {
    match lvl {
        0 => {
            ""
        }
        1 => {
            "\t"
        }
        2 => {
            "\t\t"
        }
        3 => {
            "\t\t\t"
        }
        4 => {
            "\t\t\t\t"
        }
        5 => {
            "\t\t\t\t\t"
        }
        6 => {
            "\t\t\t\t\t\t"
        }
        _ => {
            xar_go_tabs_loop(lvl, None)
        }
    }
}

/// Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences.
pub fn xar_go_hex_byte(cc: Val) -> Val {
    concat("\\x", xar_hex_nibble(((cc >> 4) & 15)), xar_hex_nibble((cc & 15)))
}

/// Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes.
pub fn xar_go_esc_ascii(cc: Val) -> Val {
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
            xar_go_hex_byte(cc)
        }
    }
}

/// Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
/// and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
pub fn xar_go_escape_str_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
        bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
                let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_esc_ascii(cc), acc2))
            } else {
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc)
            }
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_go_escape_str_loop(s, al_wrap((i + k)), n, seg, acc)
            } else {
                let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_hex_byte(cc), acc2))
            }
        }
    }
}

/// Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes.
pub fn xar_go_escape_str(s: Val) -> Val {
    xar_go_escape_str_loop(s, 0, s.len(), 0, None)
}

/// Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
/// (including comments/docblocks/annotations).
pub fn xar_go_fix_utf8_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse((if (n > seg) { cons((&s[seg..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
    } else {
        let cc = al_at(s, i);
        if (cc == 0) {
            xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
        } else if (cc < 128) {
            xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, seg, acc)
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_go_fix_utf8_loop(s, al_wrap((i + k)), n, seg, acc)
            } else {
                xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc })))
            }
        }
    }
}

/// Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations.
pub fn xar_go_fix_utf8(s: Val) -> Val {
    xar_go_fix_utf8_loop(s, 0, s.len(), 0, None)
}

/// Return the set of Go reserved keywords that mangled identifiers must avoid colliding with.
pub fn xar_go_kw_map() -> HashMap<Val, Val> {
    xar_list_to_set(vec!["break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var"])
}

/// List all `al*` runtime helper functions that the selective Go prelude can emit on demand.
pub fn xar_go_helper_names() -> XarStrList {
    vec!["alSym", "alTruthy", "alAnd", "alOr", "alEq", "alEqual", "alDiv", "alMod", "alWrap", "alAt", "alVecRef", "alVecGetOr", "alLen", "alSub", "alInt", "alStr", "alCat", "alCons", "alHead", "alListHeadOr", "alTail", "alIsPair", "alIsVec", "alList", "alGet", "alMapGetOr", "alPut", "alHas", "alDel", "alApply", "alAssert", "alBigInt", "alNaN", "alInf", "alCatchReturn", "alReturnVal", "alFuture", "alForce", "alRecv", "alRecvTimeout", "alQuasiquote", "alUnquote", "alUnquoteSplice", "alValues"]
}

/// Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow.
pub fn xar_go_internal_names() -> XarStrSet {
    xar_list_to_set(xar_append_fast(vec!["AlSym", "AlPid", "AlPair", "any", "bool", "byte", "comparable", "complex64", "complex128", "error", "float32", "float64", "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr", "true", "false", "iota", "nil", "append", "cap", "clear", "close", "complex", "copy", "delete", "imag", "len", "make", "max", "min", "new", "panic", "print", "println", "real", "recover"], xar_go_helper_names()))
}

/// Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers.
pub fn xar_go_san_special(cc: Val) -> Val {
    match cc {
        63 => {
            "P"
        }
        33 => {
            "Bang"
        }
        35 => {
            "Hash"
        }
        43 => {
            "Plus"
        }
        42 => {
            "Star"
        }
        47 => {
            "Div"
        }
        60 => {
            "Lt"
        }
        62 => {
            "Gt"
        }
        61 => {
            "Eq"
        }
        46 => {
            "Dot"
        }
        58 => {
            "_"
        }
        _ => {
            "_"
        }
    }
}

/// Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`.
pub fn xar_go_san_loop(s: Val, i: Val, n: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            let tok = (if acc.is_none() { "to" } else { "To" });
            xar_go_san_loop(s, al_wrap((i + 2)), n, true, cons(tok, acc))
        } else if (cc == 45) {
            xar_go_san_loop(s, al_wrap((i + 1)), n, (!acc.is_none()), (if acc.is_none() { cons("_", acc) } else { acc }))
        } else if al_truthy(xar_is_alnum_or_under(cc)) {
            let ch = (if (al_truthy(cap_next) && (cc >= 97) && (cc <= 122)) { xar_cap_cc(cc) } else { bytes_byte(cc) });
            xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        } else {
            xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(xar_go_san_special(cc), acc))
        }
    }
}

/// Check whether every byte of a Go identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
pub fn xar_go_all_under_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) == 95) {
        xar_go_all_under_p(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions.
pub fn xar_go_fix_head(s: Val, kw: Val) -> Val {
    let s1 = (if ((s.len() == 0) || al_truthy(xar_go_all_under_p(s, 0, s.len()))) { "v_" } else { s });
    let c0 = al_at(s1, 0);
    let s2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("_", s1) } else { s1 });
    if kw.contains_key(s2) {
        concat(s2, "_")
    } else {
        s2
    }
}

/// Sanitize each dot-separated segment of an Alien module path for Go selector formatting.
pub fn xar_go_fmt_mod_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        reverse(acc)
    } else {
        xar_go_fmt_mod_segs(tail(segs), kw, cons(xar_go_sanitize_ident(head(segs), kw), acc))
    }
}

/// Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers.
pub fn xar_go_fmt_mod_path(modraw: Val, kw: Val) -> Val {
    let segs = xar_split_dot_loop(modraw, 0, modraw.len(), 0, None);
    let fsegs = xar_go_fmt_mod_segs(segs, kw, None);
    string_join(fsegs, ".")
}

/// Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid.
pub fn xar_go_sanitize_ident_base(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let n = raw.len();
        let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n) && al_truthy(xar_qual_prefix_ok((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            concat(xar_go_fmt_mod_path(pfx, kw), ".", xar_go_sanitize_ident(mem, kw))
        } else {
            xar_go_fix_head(xar_go_san_loop(raw, 0, n, None, None), kw)
        }
    }
}

/// Look up the injective mangled Go identifier for a symbol, falling back to base sanitization when uncollided.
pub fn xar_go_sanitize_ident(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else if (!(kw.get(concat("mg: ", raw))).is_none()) {
        kw.get(concat("mg: ", raw))
    } else {
        xar_go_sanitize_ident_base(raw, kw)
    }
}

/// Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters.
pub fn xar_go_pascal_ident(raw: Val, kw: Val) -> Val {
    let base = xar_pascal_loop(raw, 0, raw.len(), true, None);
    xar_go_fix_head(base, kw)
}

/// Uppercase an ASCII leading lowercase letter so Go struct fields are exported.
pub fn xar_go_ucfirst(s: Val) -> Val {
    if (s.len() == 0) {
        "_"
    } else {
        let c0 = al_at(s, 0);
        if ((c0 >= 97) && (c0 <= 122)) {
            concat(bytes_byte(al_wrap((c0 - 32))), (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            s
        }
    }
}

/// Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier.
pub fn xar_go_field_name(raw: Val, kw: Val) -> Val {
    let base = xar_go_sanitize_ident(raw, kw);
    if (base == "_") {
        "_"
    } else {
        xar_go_fix_head(xar_go_ucfirst(base), kw)
    }
}

/// Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names.
pub fn xar_go_user_defs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_go_user_defs_loop(rest, acc)
        } else if ((al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def-")) || al_eq(head(f), sym("defun-local"))) && pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_go_user_defs_loop(rest, map_put(acc, fraw, true))
        } else if (al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f)))) {
            xar_go_user_defs_loop(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_go_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_go_user_defs_loop(rest, acc)
        }
    }
}

/// Precompute the set of base Go identifiers in a program so collision suffixes never clash with existing symbols.
pub fn xar_go_mangle_bases(names: Val, kw: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xar_go_mangle_bases(tail(names), kw, map_put(acc, xar_go_sanitize_ident_base(head(names), kw), true))
    }
}

/// Assign unique Go identifiers across all symbols, suffixing collisions while allowing unshadowed internal references.
pub fn xar_go_mangle_assign(names: Val, kw: Val, bases: Val, taken: Val, ov: Val, udefs: Val) -> Val {
    if names.is_none() {
        (taken, ov)
    } else {
        let raw = head(names);
        let b = xar_go_sanitize_ident_base(raw, kw);
        let owner_ok = ((taken.get(b) == sym("internal")) && udefs.get(raw).is_none());
        if ((raw == "_") || (!taken.contains_key(b)) || al_truthy(owner_ok)) {
            xar_go_mangle_assign(tail(names), kw, bases, map_put(taken, b, raw), ov, udefs)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_go_mangle_assign(tail(names), kw, bases, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand), udefs)
        }
    }
}

/// Build the per-program Go keyword and injective mangling map preventing symbol, builtin, and helper collisions.
pub fn xar_go_build_mangle(forms: Val) -> Val {
    let kw00 = map_put(xar_go_kw_map(), "qm-on", true);
    let kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new()));
    let names = xar_collect_syms_loop(vec![forms], HashMap::new(), None);
    let bases = xar_go_mangle_bases(names, kw0, HashMap::new());
    let udefs = xar_go_user_defs_loop(forms, HashMap::new());
    let inames = xar_go_internal_names();
    let res0 = map_put(xar_list_to_set(xar_go_helper_names()), "_", true);
    let taken0 = xar_mark_internal(map_keys(inames), res0);
    let kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0);
    let (taken, ov) = xar_go_mangle_assign(names, kw0, bases, taken0, HashMap::new(), udefs);
    xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov))
}

/// Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set.
pub fn xar_go_stbl_kw(stbl: Val) -> Val {
    let k = (if stbl.is_none() { None } else { stbl.get("__kw_go") });
    if k.is_none() {
        xar_go_kw_map()
    } else {
        k
    }
}

/// Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause.
pub fn xar_go_detect_sole_mod(forms: Val) -> Val {
    if (pairp(forms) && tail(forms).is_none() && pairp(head(forms)) && symbolp(head(head(forms))) && (head(head(forms)).to_string() == "module") && pairp(tail(head(forms))) && symbolp(head(tail(head(forms))))) {
        string_downcase(head(tail(head(forms))).to_string())
    } else {
        None
    }
}

/// Return the final segment of a dot-split module name list.
pub fn xar_go_last_dot_seg(segs: Val) -> Val {
    if tail(segs).is_none() {
        head(segs)
    } else {
        xar_go_last_dot_seg(tail(segs))
    }
}

/// Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name.
pub fn xar_go_pkg_clean_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc >= 97) && (cc <= 122)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if ((cc >= 65) && (cc <= 90)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(al_wrap((cc + 32))), acc))
        } else if ((cc >= 48) && (cc <= 57)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if ((cc == 95) || (cc == 45)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        } else {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, acc)
        }
    }
}

/// Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid.
pub fn xar_go_pkg_name(sole_mod: Val, kw: Val) -> Val {
    if sole_mod.is_none() {
        "alien"
    } else {
        let segs = xar_split_dot_loop(sole_mod, 0, sole_mod.len(), 0, None);
        let last = xar_go_last_dot_seg(segs);
        let clean = xar_go_pkg_clean_loop(last, 0, last.len(), None);
        if ((clean.len() == 0) || (clean == "_") || ((al_at(clean, 0) >= 48) && (al_at(clean, 0) <= 57)) || kw.contains_key(clean)) {
            "alien"
        } else {
            clean
        }
    }
}

/// Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes.
pub fn xar_go_sole_mod_p(mlow: Val, stbl: Val) -> Val {
    ((!mlow.is_none()) && ((!stbl.is_none()) && (mlow == stbl.get("__go_sole_mod"))))
}

/// Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes.
pub fn xar_go_mod_flat_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        string_join(reverse(acc), "_")
    } else {
        xar_go_mod_flat_segs(tail(segs), kw, cons(xar_go_sanitize_ident(head(segs), kw), acc))
    }
}

/// Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module.
pub fn xar_go_mod_flat_pfx(mlow: Val, kw: Val) -> Val {
    xar_go_mod_flat_segs(xar_split_dot_loop(mlow, 0, mlow.len(), 0, None), kw, None)
}

/// Concatenate PascalCase segments of a module path for flattened Go type prefixes.
pub fn xar_go_mod_pascal_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_go_mod_pascal_segs(tail(segs), kw, cons(xar_go_pascal_ident(head(segs), kw), acc))
    }
}

/// Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module.
pub fn xar_go_mod_pascal_pfx(mlow: Val, kw: Val) -> Val {
    xar_go_mod_pascal_segs(xar_split_dot_loop(mlow, 0, mlow.len(), 0, None), kw, None)
}

/// Create a fresh Go lexical scope environment backed by the symbol table's mangling map.
pub fn xar_go_env_empty(stbl: Val) -> Val {
    vec![HashMap::new(), HashMap::new(), xar_go_stbl_kw(stbl), None, HashMap::new(), HashMap::new()]
}

/// Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name.
pub fn xar_go_env_alloc(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_v" });
    let kw = xar_env_kw(env);
    let base = xar_go_sanitize_ident(raw, kw);
    let rmap = xar_env_rmap(env);
    let used = xar_env_used(env);
    let need_fresh = (used.contains_key(base) || kw.contains_key(concat("int: ", base)));
    let chosen = (if al_truthy(need_fresh) { xar_env_fresh_loop(base, 2, used, kw) } else { base });
    let nrmap = map_put(rmap, raw, chosen);
    let nused = map_put(used, chosen, true);
    (chosen, vec![nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])
}

/// Allocate a fresh Go local variable name while keeping `_` intact as Go's blank identifier.
pub fn xar_go_env_alloc_wild(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_" });
    if (raw == "_") {
        ("_", env)
    } else {
        xar_go_env_alloc(raw_sym, env)
    }
}

/// Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing.
pub fn xar_go_lookup_pascal(raw: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
    if (!tmod.is_none()) {
        let qlow = concat(tmod, "/", string_downcase(mem));
        let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qlow)) });
        let mbase = (if hit.is_none() { xar_pascal_loop(mem, 0, mem.len(), true, None) } else { hit });
        if al_truthy(xar_go_sole_mod_p(tmod, stbl)) {
            xar_go_fix_head(mbase, kw)
        } else {
            xar_go_fix_head(concat(xar_go_mod_pascal_pfx(tmod, kw), "__", mbase), kw)
        }
    } else {
        let n = raw.len();
        let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem_2 = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let mbase = (if hit.is_none() { xar_pascal_loop(mem_2, 0, mem_2.len(), true, None) } else { hit });
            concat(xar_go_fmt_mod_path(pfx, kw), ".", xar_go_fix_head(mbase, kw))
        } else {
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let base = (if hit.is_none() { xar_pascal_loop(raw, 0, raw.len(), true, None) } else { hit });
            xar_go_fix_head(base, kw)
        }
    }
}

/// Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order.
pub fn xar_go_env_lookup(raw: Val, env: Val, stbl: Val) -> Val {
    let hit = xar_env_rmap(env).get(raw);
    if al_truthy(hit) {
        hit
    } else {
        let kw = xar_env_kw(env);
        let (tmod, mem) = xar_resolve_mod_sym(raw, None, env, stbl);
        if (!tmod.is_none()) {
            if al_truthy(xar_go_sole_mod_p(tmod, stbl)) {
                xar_go_sanitize_ident(mem, kw)
            } else {
                xar_go_fix_head(concat(xar_go_mod_flat_pfx(tmod, kw), "__", xar_go_sanitize_ident(mem, kw)), kw)
            }
        } else {
            xar_go_sanitize_ident(raw, kw)
        }
    }
}

/// Mark sanitized imported symbol names as used in the Go scope environment to prevent local shadowing collisions.
pub fn xar_go_add_used_idents(ks: Val, kw: Val, used: Val) -> Val {
    if ks.is_none() {
        used
    } else {
        xar_go_add_used_idents(tail(ks), kw, map_put(used, xar_go_sanitize_ident(head(ks), kw), true))
    }
}

/// Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
pub fn xar_go_env_apply_import(env: Val, f: Val, stbl: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(has_al) { string_downcase(alias.to_string()) } else { tm });
        let al0 = xar_env_aliases(env);
        let al1 = map_put((if al0.is_none() { HashMap::new() } else { al0 }), apfx, tm);
        let uq0 = {
    let m = xar_env_unqual(env);
    if m.is_none() {
        HashMap::new()
    } else {
        m
    }
};
        let uq1 = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(has_al) { uq0 } else { {
    let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
    let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
    if ((!al_truthy(exp_all)) && (!exps.is_none())) {
        xar_env_add_keys(uq0, tm, map_keys(exps))
    } else {
        let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
        if defs.is_none() {
            uq0
        } else {
            xar_env_add_keys(uq0, tm, map_keys(defs))
        }
    }
} }) });
        let kw = xar_env_kw(env);
        let u1 = xar_go_add_used_idents(map_keys(uq1), kw, xar_env_used(env));
        let u2 = map_put(u1, xar_go_sanitize_ident(apfx, kw), true);
        xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)
    }
}

/// Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them.
pub fn xar_go_collect_mod_flat_defs(forms: Val, kw: Val, mlow: Val, stbl: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) && symbolp(head(f)) && (xar_proper_list_len(f) >= 3) && (((al_eq(head(f), sym("defun")) || al_eq(head(f), sym("defun-local")) || al_eq(head(f), sym("def")) || al_eq(head(f), sym("def-"))) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base_fn = xar_go_sanitize_ident(fraw, kw);
            let flat_fn = (if al_truthy(xar_go_sole_mod_p(mlow, stbl)) { base_fn } else { xar_go_fix_head(concat(xar_go_mod_flat_pfx(mlow, kw), "__", base_fn), kw) });
            xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, map_put(used, flat_fn, true))
        } else {
            xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, used)
        }
    }
}

/// Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies.
pub fn xar_go_collect_top_defs(forms: Val, kw: Val, curmod: Val, stbl: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_go_collect_top_defs(rem, kw, curmod, stbl, used)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((flen >= 3) && ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let base_fn = xar_go_sanitize_ident(fraw, kw);
                let u1 = map_put(used, base_fn, true);
                let u2 = (if ((!curmod.is_none()) && (!(al_truthy(xar_go_sole_mod_p(curmod, stbl))))) { map_put(u1, xar_go_fix_head(concat(xar_go_mod_flat_pfx(curmod, kw), "__", base_fn), kw), true) } else { u1 });
                xar_go_collect_top_defs(rem, kw, curmod, stbl, u2)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let u1 = xar_go_collect_mod_flat_defs(tail(tail(f)), kw, mlow, stbl, used);
                xar_go_collect_top_defs(rem, kw, curmod, stbl, u1)
            } else {
                xar_go_collect_top_defs(rem, kw, curmod, stbl, used)
            }
        }
    }
}

/// Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope.
pub fn xar_go_seed_def_names(forms: Val, rmap: Val, kw: Val, curmod: Val, stbl: Val) -> Val {
    if forms.is_none() {
        rmap
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (xar_proper_list_len(f) >= 3) && (((al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def-")) || al_eq(head(f), sym("defun-local"))) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base = xar_go_sanitize_ident(raw, kw);
            let nm = (if ((!curmod.is_none()) && (!(al_truthy(xar_go_sole_mod_p(curmod, stbl))))) { xar_go_fix_head(concat(xar_go_mod_flat_pfx(curmod, kw), "__", base), kw) } else { base });
            xar_go_seed_def_names(tail(forms), map_put(rmap, raw, nm), kw, curmod, stbl)
        } else {
            xar_go_seed_def_names(tail(forms), rmap, kw, curmod, stbl)
        }
    }
}

/// Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering.
pub fn xar_go_env_seed_top_defs(forms: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let u1 = xar_go_collect_top_defs(forms, kw, cm, stbl, xar_env_used(env));
    let rm = xar_go_seed_def_names(forms, xar_env_rmap(env), kw, cm, stbl);
    vec![rm, u1, kw, cm, xar_env_aliases(env), xar_env_unqual(env)]
}

/// Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope.
pub fn xar_go_render_type_list(tys: Val, kw: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_go_render_type_list(tail(tys), kw, env, stbl, tpset, cons(xar_go_render_type_tp(head(tys), kw, env, stbl, tpset), acc))
    }
}

/// Translate an Alien gradual type (primitives, slices, maps, pairs, funcs, generic ADTs) into Go type syntax.
pub fn xar_go_render_type_tp(ty: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let eff_tp = xar_eff_tpset(tpset, stbl);
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = (if al_truthy(isb) { (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { ty.to_string() });
        if ((!eff_tp.is_none()) && eff_tp.contains_key(nm)) {
            let hit = eff_tp.get(nm);
            if stringp(hit) {
                hit
            } else {
                xar_go_pascal_ident(nm, kw)
            }
        } else if ((nm == "i64") || (nm == "int") || (nm == "fixnum")) {
            "int64"
        } else if al_truthy(xar_str_eq2(nm, "f64", "float")) {
            "float64"
        } else if al_truthy(xar_str_eq2(nm, "bool", "boolean")) {
            "bool"
        } else if ((nm == "str") || (nm == "string") || (nm == "slice")) {
            "string"
        } else if al_truthy(xar_str_eq2(nm, "sym", "symbol")) {
            "AlSym"
        } else if (nm == "f64-vec") {
            "[]float64"
        } else if (nm == "i64-vec") {
            "[]int64"
        } else if (nm == "f32-vec") {
            "[]float32"
        } else if (nm == "i32-vec") {
            "[]int32"
        } else if (nm == "u8-vec") {
            "[]uint8"
        } else if (nm == "pid") {
            "AlPid"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            "any"
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            "[]any"
        } else if (nm == "map") {
            "map[any]any"
        } else if (nm == "pair") {
            "AlPair"
        } else {
            xar_go_lookup_pascal(raw_sym, env, stbl, kw)
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let elem = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            concat("[]", elem)
        } else if (hn == "map") {
            let kt = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            let vt = (if (pairp(args) && pairp(tail(args))) { xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset) } else { "any" });
            concat("map[", kt, "]", vt)
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            let bt = (if (pairp(args) && pairp(tail(args))) { xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset) } else { "any" });
            concat("struct{ Head ", at, "; Tail ", bt, " }")
        } else if (hn == "values") {
            "[]any"
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let ps = (if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) { xar_go_render_type_list(head(args), kw, env, stbl, tpset, None) } else { None });
            let rt = (if (pairp(args) && pairp(tail(args))) { xar_go_render_ret_type_tp(head(tail(args)), kw, env, stbl, tpset) } else { "any" });
            if (rt.len() == 0) {
                concat("func(", string_join(ps, ", "), ")")
            } else {
                concat("func(", string_join(ps, ", "), ") ", rt)
            }
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_go_render_type_tp(head(args), kw, env, stbl, tpset)
            } else {
                "any"
            }
        } else {
            let cname = xar_go_lookup_pascal(head(ty).to_string(), env, stbl, kw);
            let ts = xar_go_render_type_list(args, kw, env, stbl, eff_tp, None);
            if ts.is_none() {
                cname
            } else {
                concat(cname, "[", string_join(ts, ", "), "]")
            }
        }
    } else {
        "any"
    }
}

/// Translate an Alien type expression into Go syntax without active generic type parameters.
pub fn xar_go_render_type(ty: Val, kw: Val, env: Val, stbl: Val) -> Val {
    xar_go_render_type_tp(ty, kw, env, stbl, None)
}

/// Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax.
pub fn xar_go_render_ret_type_tp(ty: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    if (pairp(ty) && symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == "values")) {
        let ts = xar_go_render_type_list(tail(ty), kw, env, stbl, tpset, None);
        let n = xar_proper_list_len(ts);
        if (n == 0) {
            ""
        } else if (n == 1) {
            head(ts)
        } else {
            concat("(", string_join(ts, ", "), ")")
        }
    } else {
        xar_go_render_type_tp(ty, kw, env, stbl, tpset)
    }
}

/// Format a Go function return type without active generic type parameters.
pub fn xar_go_render_ret_type(ty: Val, kw: Val, env: Val, stbl: Val) -> Val {
    xar_go_render_ret_type_tp(ty, kw, env, stbl, None)
}

/// Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return.
pub fn xar_go_multi_ret_ty_p(ty: Val) -> Val {
    (pairp(ty) && (symbolp(head(ty)) && ((string_downcase(head(ty).to_string()) == "values") && (xar_proper_list_len(tail(ty)) >= 2))))
}

/// Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions.
pub fn xar_go_any_tuple(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        concat("(", string_join(acc, ", "), ")")
    } else {
        xar_go_any_tuple(al_wrap((n - 1)), cons("any", acc))
    }
}

/// Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return.
pub fn xar_go_expr_values_arity(e: Val) -> Val {
    if (!(pairp(e) && symbolp(head(e)))) {
        0
    } else {
        let hn = head(e).to_string();
        let args = tail(e);
        if (hn == "values") {
            let k = xar_proper_list_len(args);
            if (k >= 2) {
                k
            } else {
                0
            }
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            if (pairp(args) && pairp(tail(args))) {
                xar_go_body_values_arity(tail(args))
            } else {
                0
            }
        } else if ((hn == "mv-let") || (hn == "bind")) {
            if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                xar_go_body_values_arity(tail(tail(args)))
            } else {
                0
            }
        } else if ((hn == "progn") || (hn == "with-arena")) {
            xar_go_body_values_arity(args)
        } else if ((hn == "if") && (xar_proper_list_len(args) >= 2)) {
            let a1 = xar_go_expr_values_arity(head(tail(args)));
            if (a1 >= 2) {
                a1
            } else if pairp(tail(tail(args))) {
                xar_go_expr_values_arity(head(tail(tail(args))))
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
pub fn xar_go_body_values_arity(body: Val) -> Val {
    if body.is_none() {
        0
    } else if tail(body).is_none() {
        xar_go_expr_values_arity(head(body))
    } else {
        xar_go_body_values_arity(tail(body))
    }
}

/// Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`.
pub fn xar_go_int_lit(q: Val) -> Val {
    if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
        concat("alBigInt(\"", q.to_string(), "\")")
    } else {
        q.to_string()
    }
}

/// Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers.
pub fn xar_go_f64_lit(x: Val) -> Val {
    let t0 = x.to_string();
    if (!(x == x)) {
        "alNaN()"
    } else if (t0 == "inf") {
        "alInf(1)"
    } else if (t0 == "-inf") {
        "alInf(-1)"
    } else {
        t0
    }
}

/// Dispatch numeric literals to the Go integer or floating-point literal renderer.
pub fn xar_go_num_lit(x: Val) -> Val {
    if f64p(x) {
        xar_go_f64_lit(x)
    } else {
        xar_go_int_lit(x)
    }
}

/// Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go.
pub fn xar_go_fold_cons(ritems: Val, tail_str: Val) -> Val {
    if ritems.is_none() {
        tail_str
    } else {
        xar_go_fold_cons(tail(ritems), concat("alCons(", head(ritems), ", ", tail_str, ")"))
    }
}

/// Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails.
pub fn xar_go_render_quote_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat("[]any{", string_join(reverse(acc), ", "), "}")
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_go_render_quote_list(tail(xs), cons(xar_go_render_quote(head(xs)), acc))
    } else {
        xar_go_fold_cons(acc, xar_go_render_quote(xs))
    }
}

/// Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs).
pub fn xar_go_render_quote(q: Val) -> Val {
    if q.is_none() {
        "nil"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        xar_go_int_lit(q)
    } else if f64p(q) {
        xar_go_f64_lit(q)
    } else if stringp(q) {
        xar_go_escape_str(q)
    } else if symbolp(q) {
        concat("alSym(", xar_go_escape_str(q.to_string()), ")")
    } else if vecp(q) {
        xar_go_render_quote_list(xar_vec_to_list(q), None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_go_render_quote_list(tail(q), None)
        } else {
            xar_go_render_quote_list(q, None)
        }
    } else {
        xar_go_escape_str(format_sexp(q))
    }
}

/// Render a quasiquoted list via `alList(...)` or `alCons` chains so embedded unquotes evaluate dynamically.
pub fn xar_go_render_qq_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat("alList(", string_join(reverse(acc), ", "), ")")
    } else if pairp(xs) {
        xar_go_render_qq_list(tail(xs), env, stbl, cons(xar_go_render_qq(head(xs), env, stbl), acc))
    } else {
        xar_go_fold_cons(acc, xar_go_render_qq(xs, env, stbl))
    }
}

/// Render a quasiquoted template into Go expressions, translating unquote and splicing forms to `alUnquote*` helpers.
pub fn xar_go_render_qq(q: Val, env: Val, stbl: Val) -> Val {
    if q.is_none() {
        "nil"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        xar_go_int_lit(q)
    } else if f64p(q) {
        xar_go_f64_lit(q)
    } else if stringp(q) {
        xar_go_escape_str(q)
    } else if symbolp(q) {
        concat("alSym(", xar_go_escape_str(q.to_string()), ")")
    } else if vecp(q) {
        xar_go_render_qq_list(xar_vec_to_list(q), env, stbl, None)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) {
            concat("alUnquote(", xar_go_render_expr(head(tail(q)), env, stbl), ")")
        } else if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) {
            concat("alUnquoteSplice(", xar_go_render_expr(head(tail(q)), env, stbl), ")")
        } else if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_go_render_qq_list(tail(q), env, stbl, None)
        } else {
            xar_go_render_qq_list(q, env, stbl, None)
        }
    } else {
        xar_go_escape_str(format_sexp(q))
    }
}

/// Parenthesize a Go subexpression when needed so unary operators or calls bind safely.
pub fn xar_go_wrap_recv(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        "nil"
    } else {
        let c0 = al_at(s, 0);
        let c1 = al_at(s, -1);
        if ((c0 == 45) || (al_truthy(xar_str_contains_p(s, " ")) && (!((c0 == 40) && (c1 == 41))) && (!((c0 == 91) && (c1 == 93))))) {
            concat("(", s, ")")
        } else {
            s
        }
    }
}

/// Render each operand of a boolean `and`/`or` condition into Go boolean expressions.
pub fn xar_go_render_cond_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xar_go_render_cond_list(tail(xs), env, stbl, cons(xar_go_render_cond(head(xs), env, stbl), acc))
    }
}

/// Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`.
pub fn xar_go_render_cond(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(local)) && (hn == "not") && (n == 1)) {
        concat("(!", xar_go_wrap_recv(xar_go_render_cond(head(args), env, stbl)), ")")
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n >= 2)) {
        concat("(", string_join(xar_go_render_cond_list(args, env, stbl, None), (if (hn == "and") { " && " } else { " || " })), ")")
    } else {
        let s = xar_go_render_expr(expr, env, stbl);
        if al_truthy(xar_static_bool_p(expr, env)) {
            s
        } else {
            concat("alTruthy(", s, ")")
        }
    }
}

/// Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise.
pub fn xar_go_render_andor(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if (hn == "and") {
            "true"
        } else {
            "nil"
        }
    } else if (n == 1) {
        xar_go_render_expr(head(args), env, stbl)
    } else if al_truthy(xar_all_static_bool_p(args, env)) {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        concat("(", string_join(vals, (if (hn == "and") { " && " } else { " || " })), ")")
    } else {
        let first_s = xar_go_render_expr(head(args), env, stbl);
        let rest_s = xar_go_render_andor(hn, tail(args), env, stbl);
        concat((if (hn == "and") { "alAnd(" } else { "alOr(" }), first_s, ", func() any { return ", rest_s, " })")
    }
}

/// Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens.
pub fn xar_go_infix_op(hn: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if (hn == "f64/") {
        "/"
    } else if (hn == "fxand") {
        "&"
    } else if (hn == "fxor") {
        "|"
    } else if (hn == "fxxor") {
        "^"
    } else if (hn == "fxshl") {
        "<<"
    } else if (hn == "fxshr") {
        ">>"
    } else if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "<="
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "fx=") || (hn == "f64=")) {
        "=="
    } else {
        None
    }
}

/// Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
pub fn xar_go_cmp_op_p(op: Val) -> Val {
    ((op == "<") || ((op == "<=") || ((op == ">") || ((op == ">=") || (op == "==")))))
}

/// Expand variadic Alien comparisons into pairwise Go `&&` conjunctions.
pub fn xar_go_render_cmp_chain(op: Val, vals: Val, acc: Val) -> Val {
    if (vals.is_none() || tail(vals).is_none()) {
        concat("(", string_join(reverse(acc), " && "), ")")
    } else {
        xar_go_render_cmp_chain(op, tail(vals), cons(concat("(", head(vals), " ", op, " ", head(tail(vals)), ")"), acc))
    }
}

/// Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains.
pub fn xar_go_render_infix_raw(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let op = xar_go_infix_op(hn);
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
            "0"
        } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
            "1"
        } else {
            concat(xar_go_sanitize_ident(hn, xar_env_kw(env)), "()")
        }
    } else if (n == 1) {
        let a0 = xar_go_render_expr(head(args), env, stbl);
        if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
            concat("(-", xar_go_wrap_recv(a0), ")")
        } else if ((hn == "+") || (hn == "fx+") || (hn == "f64+") || (hn == "*") || (hn == "fx*") || (hn == "f64*")) {
            a0
        } else {
            concat(xar_go_sanitize_ident(hn, xar_env_kw(env)), "(", a0, ")")
        }
    } else if (al_truthy(xar_go_cmp_op_p(op)) && (n >= 3)) {
        xar_go_render_cmp_chain(op, xar_go_render_expr_list(args, env, stbl, None), None)
    } else {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        concat("(", string_join(vals, concat(" ", op, " ")), ")")
    }
}

/// Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics.
pub fn xar_go_render_infix(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let s = xar_go_render_infix_raw(hn, args, env, stbl);
    if (al_truthy(xar_fx_wrap_op_p(hn)) && (xar_proper_list_len(args) >= 1)) {
        concat("alWrap(", s, ")")
    } else {
        s
    }
}

/// Render a list of argument expressions into Go expression strings, tolerating improper tails.
pub fn xar_go_render_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_go_render_expr_list(tail(xs), env, stbl, cons(xar_go_render_expr(head(xs), env, stbl), acc))
    } else {
        reverse(cons(xar_go_render_expr(xs, env, stbl), acc))
    }
}

/// Pair alternating key/value Go expressions into `k: v` entries for a Go map literal.
pub fn xar_go_render_map_pairs(vals: XarStrList, acc: XarStrList) -> XarStrList {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), "nil");
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        xar_go_render_map_pairs(rem, cons(concat(k, ": ", v), acc))
    }
}

/// Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal.
pub fn xar_go_render_map_expr(args: Val, env: Val, stbl: Val) -> Val {
    if args.is_none() {
        "map[any]any{}"
    } else {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        let pairs = xar_go_render_map_pairs(vals, None);
        concat("map[any]any{", string_join(pairs, ", "), "}")
    }
}

/// Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries.
pub fn xar_go_struct_lit_fields(fnames: Val, vals: Val, kw: Val, acc: Val) -> Val {
    if (fnames.is_none() || vals.is_none()) {
        string_join(reverse(acc), ", ")
    } else {
        let fnm = xar_go_field_name(head(fnames).to_string(), kw);
        xar_go_struct_lit_fields(tail(fnames), tail(vals), kw, cons(concat(fnm, ": ", head(vals)), acc))
    }
}

/// Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches.
pub fn xar_go_render_adt_lit(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let (_ak, bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    let kw = xar_env_kw(env);
    let vname = xar_go_lookup_pascal(hn, env, stbl, kw);
    let fnames = (if bk.is_none() { None } else { stbl.get(bk) });
    let vals = xar_go_render_expr_list(args, env, stbl, None);
    let vn = xar_proper_list_len(vals);
    let fn_ = xar_proper_list_len(fnames);
    if (vn == 0) {
        concat(vname, "{}")
    } else if (vn == fn_) {
        concat(vname, "{", xar_go_struct_lit_fields(fnames, vals, kw, None), "}")
    } else {
        concat(vname, "{", string_join(vals, ", "), "}")
    }
}

/// Identify special form heads that local variables must not shadow as ordinary Go function calls.
pub fn xar_go_special_head_p(hn: Val) -> Val {
    al_or(xar_special_head_p(hn), || ((hn == "quasiquote") || ((hn == "unquote") || ((hn == "unquote-splicing") || ((hn == "catch-return") || ((hn == "return-val") || (hn == "values")))))))
}

/// Detect statement-like compound forms so postcondition wrappers know when to use an IIFE instead of a simple binding.
pub fn xar_go_compound_form_p(e: Val) -> Val {
    (if pairp(e) { (if symbolp(head(e)) { {
    let hn = head(e).to_string();
    ((hn == "let") || ((hn == "par-let") || ((hn == "let*") || ((hn == "mv-let") || ((hn == "bind") || ((hn == "progn") || ((hn == "with-arena") || ((hn == "if") || ((hn == "cond") || ((hn == "case") || ((hn == "match") || ((hn == "recv-match") || ((hn == "error") || ((hn == "catch-return") || ((hn == "return-val") || ((hn == "setq") || ((hn == "while") || (hn == "->>"))))))))))))))))))
} } else { None }) } else { None })
}

/// Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression.
pub fn xar_go_render_iife(expr: Val, env: Val, stbl: Val) -> Val {
    let bstr = xar_go_render_stmts(vec![expr], "ret", 1, env, stbl, None, None);
    concat("func() any {\n", bstr, "}()")
}

/// Render a `(lambda ...)` form as a Go anonymous `func(...) any { ... }` literal with freshly bound parameters.
pub fn xar_go_render_lambda_expr(params: Val, body: Val, env: Val, stbl: Val) -> Val {
    let (pnames, ptypes, has_rest, _preqs, _uniqs, env2) = xar_go_bind_params(params, env, stbl);
    let pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None);
    let b1 = (if body.is_none() { vec![None] } else { body });
    let bstr = xar_go_render_stmts(b1, "ret", 1, env2, stbl, None, None);
    concat("func(", pstr, ") any {\n", bstr, "}")
}

/// Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls.
pub fn xar_go_render_builtin_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    if ((!al_truthy(xar_go_special_head_p(hn))) && (!xar_env_rmap(env).get(hn).is_none())) {
        concat(xar_go_env_lookup(hn, env, stbl), "(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (hn == "quote") {
        if pairp(args) {
            xar_go_render_quote(head(args))
        } else {
            "nil"
        }
    } else if (hn == "quasiquote") {
        if pairp(args) {
            concat("alQuasiquote(", xar_go_render_qq(head(args), env, stbl), ")")
        } else {
            "nil"
        }
    } else if ((hn == "unquote") && (n == 1)) {
        concat("alUnquote(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "unquote-splicing") && (n == 1)) {
        concat("alUnquoteSplice(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if (hn == "->>") {
        xar_go_render_expr(xar_desugar_thread(args, env), env, stbl)
    } else if (hn == "__xa_vec_lit") {
        concat("[]any{", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), "}")
    } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
        xar_go_render_andor(hn, args, env, stbl)
    } else if ((hn == "eq") && (n == 2)) {
        concat("alEq(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "equal") && (n == 2)) {
        concat("alEqual(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "/", "fx/")) && (n >= 2)) {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        let folded = xar_render_helper_fold("alDiv", tail(vals), head(vals));
        if (hn == "fx/") {
            concat("alWrap(", folded, ")")
        } else {
            folded
        }
    } else if (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) && (n >= 2)) {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        xar_render_helper_fold("alMod", tail(vals), head(vals))
    } else if al_truthy(xar_go_infix_op(hn)) {
        xar_go_render_infix(hn, args, env, stbl)
    } else if ((hn == "not") && (n == 1)) {
        xar_go_render_cond(expr, env, stbl)
    } else if ((hn == "null") && (n == 1)) {
        concat("(", xar_go_render_expr(head(args), env, stbl), " == nil)")
    } else if ((hn == "if") && (n >= 2)) {
        let c = xar_go_render_cond(head(args), env, stbl);
        let th = xar_go_render_expr(head(tail(args)), env, stbl);
        let el = (if (n >= 3) { xar_go_render_expr(head(tail(tail(args))), env, stbl) } else { "nil" });
        if (al_truthy(xar_str_contains_p(c, "\n")) || al_truthy(xar_str_contains_p(th, "\n")) || al_truthy(xar_str_contains_p(el, "\n"))) {
            xar_go_render_iife(expr, env, stbl)
        } else {
            concat("func() any { if ", c, " { return ", th, " }; return ", el, " }()")
        }
    } else if (((hn == "at") || (hn == "char-code-at") || (hn == "byte")) && (n == 2)) {
        concat("alAt(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if (((hn == "vec-ref") || (hn == "i64-vec-ref") || (hn == "f32-vec-ref") || (hn == "i32-vec-ref") || (hn == "u8-vec-ref")) && (n == 2)) {
        concat("alVecRef(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-get", "get")) && (n == 2)) {
        concat("alGet(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) && (n == 3)) {
        concat("alMapGetOr(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
        concat("alVecGetOr(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if ((hn == "list-head-or") && (n == 2)) {
        concat("alListHeadOr(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-has", "has")) && (n == 2)) {
        concat("alHas(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-put", "put")) && (n == 3)) {
        concat("alPut(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (al_truthy(xar_str_eq2(hn, "map-del", "del")) && (n == 2)) {
        concat("alDel(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "slice") || (hn == "substring") || (hn == "sub")) && (n == 3)) {
        concat("alSub(", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), ")")
    } else if (((hn == "string-length") || (hn == "vec-len") || (hn == "map-len") || (hn == "length") || (hn == "slice-len") || (hn == "i64-vec-len") || (hn == "f32-vec-len") || (hn == "i32-vec-len") || (hn == "u8-vec-len") || (hn == "len")) && (n == 1)) {
        concat("alLen(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if al_truthy(xar_str_eq2(hn, "string-append", "cat")) {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        if vals.is_none() {
            "\"\""
        } else if tail(vals).is_none() {
            head(vals)
        } else {
            concat("alCat(", string_join(vals, ", "), ")")
        }
    } else if ((hn == "str") && (n == 1)) {
        concat("alStr(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
        concat("alSym(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "int") && (n == 1)) {
        concat("alInt(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cons") && (n == 2)) {
        concat("alCons(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if ((hn == "car") && (n == 1)) {
        concat("alHead(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cdr") && (n == 1)) {
        concat("alTail(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if ((hn == "cadr") && (n == 1)) {
        concat("alHead(alTail(", xar_go_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "cddr") && (n == 1)) {
        concat("alTail(alTail(", xar_go_render_expr(head(args), env, stbl), "))")
    } else if ((hn == "list") && (n == 0)) {
        "nil"
    } else if al_truthy(xar_str_eq2(hn, "list", "vec")) {
        concat("[]any{", string_join(xar_go_render_expr_list(args, env, stbl, None), ", "), "}")
    } else if ((hn == "make-map") && (n == 0)) {
        "map[any]any{}"
    } else if (hn == "map") {
        xar_go_render_map_expr(args, env, stbl)
    } else if ((hn == "funcall") && (n >= 1)) {
        let f = xar_go_wrap_recv(xar_go_render_expr(head(args), env, stbl));
        let rest_vals = xar_go_render_expr_list(tail(args), env, stbl, None);
        concat(f, "(", string_join(rest_vals, ", "), ")")
    } else if ((hn == "apply") && (n == 2)) {
        concat("alApply(", xar_go_render_expr(head(args), env, stbl), ", ", xar_go_render_expr(head(tail(args)), env, stbl), ")")
    } else if ((hn == "future") && (n >= 1)) {
        let bstr = xar_go_render_stmts(args, "ret", 1, env, stbl, None, None);
        concat("alFuture(func() any {\n", bstr, "})")
    } else if ((hn == "force") && (n == 1)) {
        concat("alForce(", xar_go_render_expr(head(args), env, stbl), ")")
    } else if (hn == "values") {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        if vals.is_none() {
            "nil"
        } else if tail(vals).is_none() {
            head(vals)
        } else {
            concat("alValues(", string_join(vals, ", "), ")")
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xar_go_render_lambda_expr(head(args), tail(args), env, stbl)
        } else {
            xar_go_render_lambda_expr(None, None, env, stbl)
        }
    } else if (hn == "catch-return") {
        let bstr = xar_go_render_stmts((if args.is_none() { vec![None] } else { args }), "ret", 1, env, stbl, None, None);
        concat("alCatchReturn(func() any {\n", bstr, "})")
    } else if (hn == "return-val") {
        concat("alReturnVal(", (if args.is_none() { "nil" } else { xar_go_render_expr(head(args), env, stbl) }), ")")
    } else if (hn == "error") {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        concat("func() any { panic(", al_list_head_or(vals, "\"error\""), ") }()")
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*") || (hn == "mv-let") || (hn == "bind") || (hn == "progn") || (hn == "with-arena") || (hn == "cond") || (hn == "case") || (hn == "match") || (hn == "recv-match") || (hn == "setq") || (hn == "while")) {
        xar_go_render_iife(expr, env, stbl)
    } else if al_truthy(xar_adt_ctor_head_p(hn, env, stbl)) {
        xar_go_render_adt_lit(hn, args, env, stbl)
    } else {
        let fn_ = xar_go_env_lookup(hn, env, stbl);
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        concat(fn_, "(", string_join(vals, ", "), ")")
    }
}

/// Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls.
pub fn xar_go_render_expr(expr: Val, env: Val, stbl: Val) -> Val {
    if expr.is_none() {
        "nil"
    } else if al_eq(expr, true) {
        "true"
    } else if numberp(expr) {
        xar_go_int_lit(expr)
    } else if f64p(expr) {
        xar_go_f64_lit(expr)
    } else if stringp(expr) {
        xar_go_escape_str(expr)
    } else if symbolp(expr) {
        if (xar_env_rmap(env).get(expr.to_string()).is_none() && al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))) {
            concat(xar_go_lookup_pascal(expr.to_string(), env, stbl, xar_env_kw(env)), "{}")
        } else {
            xar_go_env_lookup(expr.to_string(), env, stbl)
        }
    } else if vecp(expr) {
        concat("[]any{", string_join(xar_go_render_expr_list(xar_vec_to_list(expr), env, stbl, None), ", "), "}")
    } else if pairp(expr) {
        let hd = head(expr);
        if symbolp(hd) {
            xar_go_render_builtin_expr(expr, env, stbl)
        } else {
            let fn_ = xar_go_wrap_recv(xar_go_render_expr(hd, env, stbl));
            let vals = xar_go_render_expr_list(tail(expr), env, stbl, None);
            concat(fn_, "(", string_join(vals, ", "), ")")
        }
    } else {
        "nil"
    }
}

/// Compile an `(or p1 p2 ...)` match pattern into a parenthesized Go `||` disjunction of sub-pattern predicates.
pub fn xar_go_pat_or(pats: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        if acc.is_none() {
            "false"
        } else {
            concat("(", string_join(reverse(acc), " || "), ")")
        }
    } else {
        xar_go_pat_or(tail(pats), scrut, env, stbl, cons(xar_go_pat_cond(head(pats), scrut, env, stbl), acc))
    }
}

/// Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`.
pub fn xar_go_pat_list(pats: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pats.is_none() {
        concat("(", scrut, " == nil)")
    } else {
        concat("(alIsPair(", scrut, ") && ", xar_go_pat_cond(head(pats), concat("alHead(", scrut, ")"), env, stbl), " && ", xar_go_pat_list(tail(pats), concat("alTail(", scrut, ")"), env, stbl), ")")
    }
}

/// Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates.
pub fn xar_go_pat_vec(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("alIsVec(", scrut, ") && (alLen(", scrut, ") == ", n.to_string(), ")");
        concat("(", string_join(cons(hdr, reverse(acc)), " && "), ")")
    } else {
        xar_go_pat_vec(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_go_pat_cond(head(pats), concat("alAt(", scrut, ", ", idx.to_string(), ")"), env, stbl), acc))
    }
}

/// Compile struct or ADT pattern sub-patterns into type-asserted Go field predicates, eliding trivially true wildcards.
pub fn xar_go_pat_struct_fields(sname: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let sub = xar_go_pat_cond(head(args), concat(scrut, ".(", sname, ").", f), env, stbl);
        xar_go_pat_struct_fields(sname, tail(fields), tail(args), scrut, env, stbl, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

/// Compile a struct or ADT variant pattern into a zero-import Go type-assertion check conjoined with any non-trivial field predicates.
pub fn xar_go_pat_struct(hn: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_go_stbl_kw(stbl);
    let sname = xar_go_lookup_pascal(hn, env, stbl, kw);
    let hdr = concat("func() bool { _, ok := ", scrut, ".(", sname, "); return ok }()");
    let subs = xar_go_pat_struct_fields(sname, fields, args, scrut, env, stbl, None);
    if subs.is_none() {
        hdr
    } else {
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    }
}

/// Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values.
pub fn xar_go_pat_quote_eq(q: Val, scrut: Val) -> Val {
    if q.is_none() {
        concat("(", scrut, " == nil)")
    } else if al_eq(q, true) {
        concat("(", scrut, " == true)")
    } else if (numberp(q) || al_truthy(xar_finite_f64_p(q)) || stringp(q) || symbolp(q)) {
        concat("(", scrut, " == ", xar_go_render_quote(q), ")")
    } else {
        concat("alEqual(", scrut, ", ", xar_go_render_quote(q), ")")
    }
}

/// Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee.
pub fn xar_go_pat_cond(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pat.is_none() {
        concat("(", scrut, " == nil)")
    } else if al_eq(pat, true) {
        concat("(", scrut, " == true)")
    } else if numberp(pat) {
        concat("(", scrut, " == ", xar_go_int_lit(pat), ")")
    } else if f64p(pat) {
        if al_truthy(xar_finite_f64_p(pat)) {
            concat("(", scrut, " == ", xar_go_f64_lit(pat), ")")
        } else {
            concat("alEqual(", scrut, ", ", xar_go_f64_lit(pat), ")")
        }
    } else if stringp(pat) {
        concat("(", scrut, " == ", xar_go_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat("(", scrut, " == nil)")
        } else if (nm == "t") {
            concat("(", scrut, " == true)")
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            xar_go_pat_struct(nm, None, None, scrut, env, stbl)
        } else {
            "true"
        }
    } else if (!pairp(pat)) {
        "true"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        xar_go_pat_quote_eq(head(tail(pat)), scrut)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("alEqual(", scrut, ", ", xar_go_render_quote(pat), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_go_pat_or(args, scrut, env, stbl, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                concat("(alIsPair(", scrut, ") && ", xar_go_pat_cond(head(args), concat("alHead(", scrut, ")"), env, stbl), " && ", xar_go_pat_cond(head(tail(args)), concat("alTail(", scrut, ")"), env, stbl), ")")
            } else {
                "false"
            }
        } else if (hn == "list") {
            xar_go_pat_list(args, scrut, env, stbl)
        } else if (hn == "vec") {
            xar_go_pat_vec(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            xar_go_pat_struct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        } else {
            "false"
        }
    } else {
        "false"
    }
}

/// Collect pattern variable bindings from a `(list ...)` pattern by walking nested `alHead`/`alTail` accessors.
pub fn xar_go_pat_collect_list_binds(pats: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_go_pat_collect_list_binds(tail(pats), concat("alTail(", access, ")"), env, stbl, xar_go_pat_collect_binds(head(pats), concat("alHead(", access, ")"), env, stbl, acc))
    }
}

/// Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors.
pub fn xar_go_pat_collect_vec_binds(pats: Val, idx: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_go_pat_collect_vec_binds(tail(pats), al_wrap((idx + 1)), access, env, stbl, xar_go_pat_collect_binds(head(pats), concat("alAt(", access, ", ", idx.to_string(), ")"), env, stbl, acc))
    }
}

/// Collect pattern variable bindings from struct or ADT pattern fields via Go type-asserted field selectors.
pub fn xar_go_pat_collect_struct_binds(sname: Val, fields: Val, args: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        acc
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let facc = concat(access, ".(", sname, ").", f);
        xar_go_pat_collect_struct_binds(sname, tail(fields), tail(args), access, env, stbl, xar_go_pat_collect_binds(head(args), facc, env, stbl, acc))
    }
}

/// Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable.
pub fn xar_go_pat_collect_binds(pat: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") || (nm == "nil") || (nm == "t") || al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))) {
            acc
        } else {
            cons(cons(pat, access), acc)
        }
    } else if (!pairp(pat)) {
        acc
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")) || al_eq(head(pat), sym("or")))) {
        acc
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            xar_go_pat_collect_binds(head(tail(args)), concat("alTail(", access, ")"), env, stbl, xar_go_pat_collect_binds(head(args), concat("alHead(", access, ")"), env, stbl, acc))
        } else if (hn == "list") {
            xar_go_pat_collect_list_binds(args, access, env, stbl, acc)
        } else if (hn == "vec") {
            xar_go_pat_collect_vec_binds(args, 0, access, env, stbl, acc)
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            let sname = xar_go_lookup_pascal(hn, env, stbl, xar_go_stbl_kw(stbl));
            xar_go_pat_collect_struct_binds(sname, xar_stbl_get_fields_in(hn, env, stbl), args, access, env, stbl, acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Emit Go `:=` (or `_ =`) binding statements for collected pattern variables and return the extended lexical scope.
pub fn xar_go_emit_pat_binds(bnds: Val, lvl: Val, env: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let sym_2 = head(head(bnds));
        let aexpr = tail(head(bnds));
        let pad = xar_go_indent(lvl);
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let line = (if (nm == "_") { concat(pad, "_ = ", aexpr, "\n") } else { concat(pad, nm, " := ", aexpr, "\n") });
        xar_go_emit_pat_binds(tail(bnds), lvl, env2, cons(line, acc))
    }
}

/// Pair bound pattern variable names with their accessor expressions to build a Go guard closure's parameter and argument lists.
pub fn xar_go_guard_bind_parts(bnds: Val, env2: Val, acc_p: Val, acc_a: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_p), reverse(acc_a))
    } else {
        let b = head(bnds);
        let nm = xar_go_env_lookup(head(b).to_string(), env2, None);
        let ax = tail(b);
        xar_go_guard_bind_parts(tail(bnds), env2, cons(concat(nm, " any"), acc_p), cons(ax, acc_a))
    }
}

/// Render a `:when` match guard in Go, wrapping it in an inline `func(...) bool` closure when pattern variables are in scope.
pub fn xar_go_render_guard_with_binds(guard: Val, bnds: Val, env2: Val, stbl: Val) -> Val {
    let gstr = xar_go_render_cond(guard, env2, stbl);
    if bnds.is_none() {
        gstr
    } else {
        let (ps, as_) = xar_go_guard_bind_parts(bnds, env2, None, None);
        concat("func(", string_join(ps, ", "), ") bool { return ", gstr, " }(", string_join(as_, ", "), ")")
    }
}

/// Emit an `if` / `else if` / `else` chain for Alien `match` clauses with pattern predicates, bindings, and `:when` guards.
pub fn xar_go_render_match_clauses(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, first: Val, is_adt: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_go_indent(lvl);
            let ret_nil = (if al_truthy(first) { xar_go_emit_ret_str("nil", mode, lvl, multi_ret) } else { concat(pad, "} else {\n", xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret), pad, "}\n") });
            bytes_concat(reverse(cons(ret_nil, acc)))
        } else {
            let cls = (if (!al_truthy(first)) { cons(concat(xar_go_indent(lvl), "}\n"), acc) } else { acc });
            bytes_concat(reverse(cls))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            let is_wild = (if al_eq(pat, sym("_")) { true } else { (if al_truthy(is_adt) { al_eq(pat, true) } else { None }) });
            let cond_base = (if al_truthy(is_wild) { "true" } else { xar_go_pat_cond(pat, scrut, env, stbl) });
            let base_true = (cond_base == "true");
            let is_else = (if (!al_truthy(has_g)) { base_true } else { None });
            let pad = xar_go_indent(lvl);
            let bnds = (if al_truthy(is_wild) { None } else { reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None)) });
            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
            let gstr = (if al_truthy(has_g) { xar_go_render_guard_with_binds(guard, bnds, env2, stbl) } else { None });
            let cond_s = (if (!al_truthy(has_g)) { cond_base } else { (if al_truthy(base_true) { gstr } else { concat(cond_base, " && ", gstr) }) });
            let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret, None);
            if (al_truthy(first) && al_truthy(is_else)) {
                let (_e, bs0) = xar_go_emit_pat_binds(bnds, lvl, env, None);
                let b0 = xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, None);
                bytes_concat(reverse(cons(b0, cons(bs0, acc))))
            } else {
                let hdr = (if al_truthy(first) { concat(pad, "if ", cond_s, " {\n") } else { (if al_truthy(is_else) { concat(pad, "} else {\n") } else { concat(pad, "} else if ", cond_s, " {\n") }) });
                if al_truthy(is_else) {
                    bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(bnd_s, cons(hdr, acc))))))
                } else {
                    xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, cons(bstr, cons(bnd_s, cons(hdr, acc))))
                }
            }
        }
    }
}

/// True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops).
pub fn xar_go_call_stmt_p(s: Val) -> Val {
    let n = s.len();
    (if (n >= 3) { (if (al_at(s, al_wrap((n - 1))) == 41) { (if al_truthy({
    let c0 = al_at(s, 0);
    (((c0 >= 97) && (c0 <= 122)) || (((c0 >= 65) && (c0 <= 90)) || (c0 == 95)))
}) { {
    let p = string_find(s, "(", 0);
    ((p > 0) && (!(al_truthy(xar_str_contains_p((&s[0..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " ")))))
} } else { None }) } else { None }) } else { None })
}

/// Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode.
pub fn xar_go_emit_ret_str(s: Val, mode: Val, lvl: Val, _multi_ret: Val) -> Val {
    let pad = xar_go_indent(lvl);
    if (mode == "void") {
        if al_truthy(xar_go_call_stmt_p(s)) {
            concat(pad, s, "\n")
        } else {
            concat(pad, "_ = ", s, "\n")
        }
    } else {
        concat(pad, "return ", s, "\n")
    }
}

/// Emit a fallback `return nil` statement for empty return-mode blocks, or empty text in void mode.
pub fn xar_go_emit_pass(mode: Val, lvl: Val, multi_ret: Val) -> Val {
    if (mode == "void") {
        ""
    } else {
        xar_go_emit_ret_str("nil", mode, lvl, multi_ret)
    }
}

/// Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker.
pub fn xar_go_emit_let_line(nm: Val, rstr: Val, ty_s: Val, is_u: Val, pad: Val) -> Val {
    let ucmt = (if al_truthy(is_u) { " // !unique" } else { "" });
    if (nm == "_") {
        concat(pad, "_ = ", rstr, ucmt, "\n")
    } else if (!ty_s.is_none()) {
        concat(pad, "var ", nm, " ", ty_s, " = ", rstr, ucmt, "\n")
    } else {
        concat(pad, nm, " := ", rstr, ucmt, "\n")
    }
}

/// Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings.
pub fn xar_go_let_prep_loop(bnds: Val, outer_env: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_go_render_expr(rhs, outer_env, stbl);
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let ty_s = (if al_truthy(has_ty) { xar_go_render_type(ty, xar_env_kw(env), outer_env, stbl) } else { None });
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        xar_go_let_prep_loop(tail(bnds), outer_env, env2, stbl, cons(vec![nm, rstr, ty_s, is_u], acc))
    }
}

/// Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level.
pub fn xar_go_emit_let_bnds(pbnds: Val, lvl: Val, acc: Val) -> Val {
    if pbnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let b = head(pbnds);
        let line = xar_go_emit_let_line(al_at(b, 0), al_at(b, 1), al_at(b, 2), al_at(b, 3), xar_go_indent(lvl));
        xar_go_emit_let_bnds(tail(pbnds), lvl, cons(line, acc))
    }
}

/// Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names.
pub fn xar_go_letstar_emit_loop(bnds: Val, lvl: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_go_render_expr(rhs, env, stbl);
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ty_s = (if al_truthy(has_ty) { xar_go_render_type(ty, xar_env_kw(env), env, stbl) } else { None });
        let is_u = (if al_truthy(has_ty) { xar_ty_is_unique_p(ty) } else { None });
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let line = xar_go_emit_let_line(nm, rstr, ty_s, is_u, xar_go_indent(lvl));
        xar_go_letstar_emit_loop(tail(bnds), lvl, env2, stbl, cons(line, acc))
    }
}

/// Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`.
pub fn xar_go_mvlet_bind_loop(vars: Val, env: Val, acc: Val, has_nonwild: Val) -> Val {
    if vars.is_none() {
        (reverse(acc), env, has_nonwild)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        xar_go_mvlet_bind_loop(tail(vars), env2, cons(nm, acc), (if al_truthy(has_nonwild) { has_nonwild } else { (!(nm == "_")) }))
    }
}

/// Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly.
pub fn xar_go_emit_mvlet(vars: Val, prod: Val, lvl: Val, env: Val, stbl: Val) -> Val {
    let pad = xar_go_indent(lvl);
    if (vars.is_none() || (!al_truthy(xar_proper_list_p(vars)))) {
        (env, xar_go_emit_ret_str(xar_go_render_expr(prod, env, stbl), "void", lvl, None))
    } else {
        let (nms, env2, has_nw) = xar_go_mvlet_bind_loop(vars, env, None, None);
        let op = (if al_truthy(has_nw) { " := " } else { " = " });
        let rhs = (if (pairp(prod) && symbolp(head(prod)) && al_eq(head(prod), sym("values")) && (xar_proper_list_len(tail(prod)) == xar_proper_list_len(nms))) { string_join(xar_go_render_expr_list(tail(prod), env, stbl, None), ", ") } else { xar_go_render_expr(prod, env, stbl) });
        (env2, concat(pad, string_join(nms, ", "), op, rhs, "\n"))
    }
}

/// Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode.
pub fn xar_go_render_if_chain(tst: Val, thn: Val, els: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    let pad = xar_go_indent(lvl);
    let cstr = xar_go_render_cond(tst, env, stbl);
    let hdr = concat(pad, (if al_truthy(is_first) { "if " } else { "} else if " }), cstr, " {\n");
    let thn_s = xar_go_render_stmts(vec![thn], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
    let acc1 = cons(thn_s, cons(hdr, acc));
    if (pairp(els) && symbolp(head(els)) && al_eq(head(els), sym("if")) && (xar_proper_list_len(tail(els)) >= 2)) {
        let ea = tail(els);
        let et = head(ea);
        let eth = head(tail(ea));
        let eel = (if pairp(tail(tail(ea))) { head(tail(tail(ea))) } else { None });
        xar_go_render_if_chain(et, eth, eel, mode, lvl, env, stbl, None, multi_ret, acc1)
    } else if (els.is_none() && (mode == "void")) {
        bytes_concat(reverse(cons(concat(pad, "}\n"), acc1)))
    } else {
        let ehdr = concat(pad, "} else {\n");
        let els_s = xar_go_render_stmts(vec![els], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
        bytes_concat(reverse(cons(concat(pad, "}\n"), cons(els_s, cons(ehdr, acc1)))))
    }
}

/// Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses.
pub fn xar_go_render_cond_chain(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_go_indent(lvl);
            let tail_2 = (if al_truthy(is_first) { xar_go_emit_ret_str("nil", mode, lvl, multi_ret) } else { concat(pad, "} else {\n", xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret), pad, "}\n") });
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if al_truthy(is_first) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_go_indent(lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_cond_chain(rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        } else {
            let tst = head(cl);
            let no_body = tail(cl).is_none();
            let body = (if al_truthy(no_body) { vec![tst] } else { tail(cl) });
            let is_else = (al_eq(tst, true) || (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true))));
            let pad = xar_go_indent(lvl);
            if al_truthy(is_else) {
                if al_truthy(is_first) {
                    bytes_concat(reverse(cons(xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                } else {
                    let hdr = concat(pad, "} else {\n");
                    let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                    bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(hdr, acc)))))
                }
            } else if al_truthy(no_body) {
                let (cv, env2) = xar_go_env_alloc(sym("__xar_cond"), env);
                let tstr = xar_go_render_expr(tst, env, stbl);
                let hdr = concat(pad, (if al_truthy(is_first) { "if " } else { "} else if " }), cv, " := ", tstr, "; alTruthy(", cv, ") {\n");
                let bstr = xar_go_emit_ret_str(cv, mode, al_wrap((lvl + 1)), multi_ret);
                xar_go_render_cond_chain(rem, mode, lvl, env2, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            } else {
                let cstr = xar_go_render_cond(tst, env, stbl);
                let hdr = concat(pad, (if al_truthy(is_first) { "if " } else { "} else if " }), cstr, " {\n");
                let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_go_render_cond_chain(rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions.
pub fn xar_go_switch_keys_list(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_go_switch_keys_list(tail(ks), cons(xar_go_render_quote(head(ks)), acc))
    }
}

/// Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns.
pub fn xar_go_render_switch_clauses(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_def: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = (if ((!al_truthy(has_def)) && (!(mode == "void"))) { cons(concat(xar_go_indent(lvl), "default:\n", xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret)), acc) } else { acc });
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_go_indent(lvl);
            let keys = (if al_truthy(is_else) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(is_else)) && keys.is_none()) {
                xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
            } else if (al_truthy(is_else) && al_truthy(has_def)) {
                xar_go_render_switch_clauses(None, mode, lvl, env, stbl, has_def, multi_ret, acc)
            } else {
                let lbl = (if al_truthy(is_else) { concat(pad, "default:\n") } else { concat(pad, "case ", xar_go_switch_keys_list(keys, None), ":\n") });
                let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_go_render_switch_clauses((if al_truthy(is_else) { None } else { rem }), mode, lvl, env, stbl, (if al_truthy(has_def) { has_def } else { is_else }), multi_ret, cons(bstr, cons(lbl, acc)))
            }
        }
    }
}

/// Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`.
pub fn xar_go_render_case_stmt(key: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let kstr = xar_go_render_expr(key, env, stbl);
    let pad = xar_go_indent(lvl);
    let (kv, env2) = xar_go_env_alloc(sym("__xar_case_k"), env);
    concat(pad, kv, " := ", kstr, "\n", pad, "switch ", kv, " {\n", xar_go_render_switch_clauses(clauses, mode, lvl, env2, stbl, None, multi_ret, None), pad, "}\n")
}

/// Render `(match ...)` in Go by binding the scrutinee once and emitting the clause `if`/`else if` chain.
pub fn xar_go_render_match_stmt(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let sstr = xar_go_render_expr(scrut, env, stbl);
    let pad = xar_go_indent(lvl);
    let is_adt = xar_match_adt_in_p(clauses, env, stbl);
    let (mv, env2) = xar_go_env_alloc(sym("__xar_m"), env);
    concat(pad, mv, " := ", sstr, "\n", xar_go_render_match_clauses(mv, clauses, mode, lvl, env2, stbl, true, is_adt, multi_ret, None))
}

/// Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches.
pub fn xar_go_render_recv_match_stmt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(clauses, None);
    let pad = xar_go_indent(lvl);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    if (!al_truthy(has_after)) {
        let (mv, env2) = xar_go_env_alloc(sym("__xar_msg"), env);
        concat(pad, mv, " := alRecv() // recv-match\n", (if pcls.is_none() { xar_go_emit_pass(mode, lvl, multi_ret) } else { xar_go_render_match_clauses(mv, pcls, mode, lvl, env2, stbl, true, is_adt, multi_ret, None) }))
    } else {
        let (msgv, env1) = xar_go_env_alloc(sym("__xar_msg"), env);
        let (mv, env2) = xar_go_env_alloc(sym("__xar_m"), env1);
        let tstr = xar_go_render_expr(to_e, env, stbl);
        let pad1 = xar_go_indent(al_wrap((lvl + 1)));
        let astr = xar_go_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, multi_ret, None);
        let mstr = (if pcls.is_none() { xar_go_emit_pass(mode, al_wrap((lvl + 1)), multi_ret) } else { xar_go_render_match_clauses(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, true, is_adt, multi_ret, None) });
        concat(pad, msgv, " := alRecvTimeout(", tstr, ") // recv-match\n", pad, "if ", msgv, " == nil {\n", astr, pad, "} else {\n", (if pcls.is_none() { "" } else { concat(pad1, mv, " := alAt(", msgv, ", 1)\n") }), mstr, pad, "}\n")
    }
}

/// Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, handling all control and binding forms.
pub fn xar_go_render_stmts(stmts: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val, acc: Val) -> Val {
    if stmts.is_none() {
        bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
    } else {
        let cur = head(stmts);
        let rem = tail(stmts);
        if pairp(rem) {
            let s1 = xar_go_render_stmts(vec![cur], "void", lvl, env, stbl, None, None);
            xar_go_render_stmts(rem, mode, lvl, env, stbl, multi_ret, cons(s1, acc))
        } else if (pairp(cur) && symbolp(head(cur))) {
            let hn = head(cur).to_string();
            let args = tail(cur);
            if (hn == "progn") {
                if args.is_none() {
                    bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                } else {
                    xar_go_render_stmts(args, mode, lvl, env, stbl, multi_ret, acc)
                }
            } else if (hn == "with-arena") {
                let pad = xar_go_indent(lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                bytes_concat(reverse(cons(concat(pad, "// with-arena\n", xar_go_render_stmts(cbody, mode, lvl, env, stbl, multi_ret, None)), acc)))
            } else if (al_truthy(xar_str_eq2(hn, "let", "par-let")) && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                let is_par = (hn == "par-let");
                let pad = xar_go_indent(lvl);
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (pbnds, env2) = xar_go_let_prep_loop(bnds, env, env, stbl, None);
                    let cmt = (if al_truthy(is_par) { concat(pad, "// par-let\n") } else { "" });
                    let bstr = concat(cmt, xar_go_emit_let_bnds(pbnds, lvl, None));
                    xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
                }
            } else if ((hn == "let*") && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                if (!al_truthy(xar_proper_list_p(bnds))) {
                    xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (env2, bstr) = xar_go_letstar_emit_loop(bnds, lvl, env, stbl, None);
                    xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
                }
            } else if (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod = head(tail(args));
                let body = (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) });
                let (env2, bstr) = xar_go_emit_mvlet(vars, prod, lvl, env, stbl);
                xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
            } else if (hn == "if") {
                let n = xar_proper_list_len(args);
                if (n < 2) {
                    bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                } else {
                    let tst = head(args);
                    let thn = head(tail(args));
                    let els = (if (n >= 3) { head(tail(tail(args))) } else { None });
                    let s = xar_go_render_if_chain(tst, thn, els, mode, lvl, env, stbl, true, multi_ret, None);
                    bytes_concat(reverse(cons(s, acc)))
                }
            } else if (hn == "cond") {
                bytes_concat(reverse(cons(xar_go_render_cond_chain(args, mode, lvl, env, stbl, true, multi_ret, None), acc)))
            } else if (hn == "->>") {
                xar_go_render_stmts(vec![xar_desugar_thread(args, env)], mode, lvl, env, stbl, multi_ret, acc)
            } else if ((hn == "case") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "recv-match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_recv_match_stmt(args, mode, lvl, env, stbl, multi_ret), acc)))
            } else if (hn == "error") {
                let pad = xar_go_indent(lvl);
                let vals = xar_go_render_expr_list(args, env, stbl, None);
                let arg_s = al_list_head_or(vals, "\"error\"");
                bytes_concat(reverse(cons(concat(pad, "panic(", arg_s, ")\n"), acc)))
            } else if ((hn == "setq") && (xar_proper_list_len(args) == 2) && symbolp(head(args))) {
                let pad = xar_go_indent(lvl);
                let vnm = xar_go_env_lookup(head(args).to_string(), env, stbl);
                let val = xar_go_render_expr(head(tail(args)), env, stbl);
                let asgn = concat(pad, vnm, " = ", val, "\n");
                let tail_2 = (if (mode == "void") { "" } else { concat(pad, "return ", vnm, "\n") });
                bytes_concat(reverse(cons(concat(asgn, tail_2), acc)))
            } else if ((hn == "while") && pairp(args)) {
                let pad = xar_go_indent(lvl);
                let cstr = xar_go_render_cond(head(args), env, stbl);
                let bstr = xar_go_render_stmts(tail(args), "void", al_wrap((lvl + 1)), env, stbl, None, None);
                let loop_s = concat(pad, "for ", cstr, " {\n", bstr, pad, "}\n");
                let tail_2 = (if (mode == "void") { "" } else { xar_go_emit_ret_str("nil", mode, lvl, multi_ret) });
                bytes_concat(reverse(cons(concat(loop_s, tail_2), acc)))
            } else if (hn == "catch-return") {
                let pad = xar_go_indent(lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                let bstr = xar_go_render_stmts(cbody, "ret", al_wrap((lvl + 1)), env, stbl, None, None);
                let call = concat("alCatchReturn(func() any {\n", bstr, pad, "})");
                bytes_concat(reverse(cons(xar_go_emit_ret_str(call, mode, lvl, multi_ret), acc)))
            } else if (hn == "return-val") {
                let vstr = (if args.is_none() { "nil" } else { xar_go_render_expr(head(args), env, stbl) });
                let pad = xar_go_indent(lvl);
                bytes_concat(reverse(cons(concat(pad, "alReturnVal(", vstr, ")\n"), acc)))
            } else if (hn == "values") {
                let vals = xar_go_render_expr_list(args, env, stbl, None);
                let n = xar_proper_list_len(vals);
                let pad = xar_go_indent(lvl);
                if (mode == "void") {
                    bytes_concat(reverse(cons(concat(pad, "_ = alValues(", string_join(vals, ", "), ")\n"), acc)))
                } else if (n == 0) {
                    bytes_concat(reverse(cons(concat(pad, "return nil\n"), acc)))
                } else if (n == 1) {
                    bytes_concat(reverse(cons(concat(pad, "return ", head(vals), "\n"), acc)))
                } else if al_truthy(multi_ret) {
                    bytes_concat(reverse(cons(concat(pad, "return ", string_join(vals, ", "), "\n"), acc)))
                } else {
                    bytes_concat(reverse(cons(concat(pad, "return alValues(", string_join(vals, ", "), ")\n"), acc)))
                }
            } else {
                let estr = xar_go_render_expr(cur, env, stbl);
                bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
            }
        } else {
            let estr = xar_go_render_expr(cur, env, stbl);
            bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
        }
    }
}

/// Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted variadic flags, refinements, and `!unique` notes.
pub fn xar_go_bind_params_loop(ps: Val, env: Val, stbl: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    let kw = xar_env_kw(env);
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(tail(ps)));
            let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
            let tys = (if al_truthy(has_ty) { xar_go_render_type(ty, kw, env, stbl) } else { "any" });
            let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
            (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), true, reverse(nacc_p), reverse(acc_u), env2)
        } else {
            (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
        }
    } else if pairp(ps) {
        let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let tys = (if al_truthy(has_ty) { xar_go_render_type(ty, kw, env, stbl) } else { "any" });
        let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
        let nacc_u = (if (al_truthy(has_ty) && al_truthy(xar_ty_is_unique_p(ty))) { cons(concat(nm, ": ", ty.to_string()), acc_u) } else { acc_u });
        xar_go_bind_params_loop(tail(ps), env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    } else if symbolp(ps) {
        let (nm, env2) = xar_go_env_alloc_wild(ps, env);
        (reverse(cons(nm, acc_n)), reverse(cons("any", acc_t)), true, reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    }
}

/// Bind a parameter list in a fresh local used-set before merging top-level reservations so parameters shadow globals cleanly.
pub fn xar_go_bind_params(params: Val, env0: Val, stbl: Val) -> Val {
    let top_used = xar_env_used(env0);
    let param_env0 = xar_env_with_used(env0, HashMap::new());
    let (pnames, ptypes, has_rest, preqs, uniq_ps, env1_raw) = xar_go_bind_params_loop(params, param_env0, stbl, None, None, None, None);
    let env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(map_keys(top_used), xar_env_used(env1_raw)));
    (pnames, ptypes, has_rest, preqs, uniq_ps, env1)
}

/// Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters.
pub fn xar_go_fmt_params(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let is_last = tail(pnames).is_none();
        let entry = (if (al_truthy(has_rest) && al_truthy(is_last)) { concat(nm, " ...", ty) } else { concat(nm, " ", ty) });
        xar_go_fmt_params(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Emit `alAssert(..., kind)` statements for function `requires` preconditions or `ensures` postconditions in Go.
pub fn xar_go_render_contract_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_go_render_cond(head(exprs), env, stbl);
        let line = concat("\talAssert(", es, ", \"", kind, "\")\n");
        xar_go_render_contract_asserts(tail(exprs), kind, env, stbl, cons(line, acc))
    }
}

/// Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
pub fn xar_go_render_contract_comments(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_sanitize_comment(xar_go_render_expr(head(exprs), env, stbl), None);
        let line = concat("\t// ", kind, ": ", es, "\n");
        xar_go_render_contract_comments(tail(exprs), kind, env, stbl, cons(line, acc))
    }
}

/// Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant.
pub fn xar_go_render_defun_env(form: Val, kind_tag: Val, env0: Val, stbl: Val) -> Val {
    let (_fn_sym, fn_raw, tparams) = xar_split_fn_hdr(head(tail(form)));
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let base_fn = xar_go_sanitize_ident(fn_raw, kw);
    let fn_name = (if ((!cm.is_none()) && (!(al_truthy(xar_go_sole_mod_p(cm, stbl))))) { xar_go_fix_head(concat(xar_go_mod_flat_pfx(cm, kw), "__", base_fn), kw) } else { base_fn });
    let mod_ctx = xar_env_to_mod_ctx(env0);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    if (!(params.is_none() || pairp(params) || symbolp(params))) {
        concat("var ", fn_name, " = ", xar_go_render_expr(params, env0, stbl), "\n\n")
    } else {
        let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ex(rest);
        let (ret_ty_expr, has_rpred, rpred) = (if al_truthy(has_ret) { xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) } else { (None, None, None) });
        let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1) = xar_go_bind_params(params, env0, stbl_tp);
        let reqs = xar_append_fast(param_reqs, reqs0);
        let ens = (if al_truthy(has_rpred) { cons(rpred, ens0) } else { ens0 });
        let inferred_mv = (if al_truthy(has_ret) { 0 } else { xar_go_body_values_arity(body) });
        let multi_ret = al_or((if al_truthy(has_ret) { xar_go_multi_ret_ty_p(ret_ty_expr) } else { None }), || (inferred_mv >= 2));
        let ret_ann = (if al_truthy(has_ret) { xar_go_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_tp, tpset) } else { (if (inferred_mv >= 2) { xar_go_any_tuple(inferred_mv, None) } else { "any" }) });
        let ret_sp = (if (ret_ann.len() == 0) { "" } else { concat(" ", ret_ann) });
        let uniq_all = (if (al_truthy(has_ret) && al_truthy(xar_ty_is_unique_p(ret_ty_expr))) { xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())]) } else { uniq_ps });
        let cap_s = (if al_truthy(has_cap) { xar_fmt_cap_spec(cap_spec) } else { None });
        let kind_cmt = (if (kind_tag == "local") { "// local\n" } else { (if (kind_tag == "macro") { "// macro\n" } else { "" }) });
        let cap_cmt = (if cap_s.is_none() { "" } else { concat("// !caps: ", xar_sanitize_comment(cap_s, None), "\n") });
        let uniq_cmt = (if uniq_all.is_none() { "" } else { concat("// !unique: ", xar_sanitize_comment(string_join(uniq_all, ", "), None), "\n") });
        let dec_s = xar_go_render_contract_comments(decs, "decreases", env1, stbl_tp, None);
        let req_s = xar_go_render_contract_asserts(reqs, "requires", env1, stbl_tp, None);
        let pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None);
        let bstr = (if ens.is_none() { xar_go_render_stmts(body, "ret", 1, env1, stbl_tp, multi_ret, None) } else { (if al_truthy(multi_ret) { concat(xar_go_render_contract_comments(ens, "ensures", env1, stbl_tp, None), xar_go_render_stmts(body, "ret", 1, env1, stbl_tp, multi_ret, None)) } else { {
    let (res_nm, env_ens) = xar_go_env_alloc(sym("result"), env1);
    let res_bind = (if (tail(body).is_none() && (!al_truthy(xar_go_compound_form_p(head(body))))) { concat("\t", res_nm, " := ", xar_go_render_expr(head(body), env1, stbl_tp), "\n") } else { concat("\t", res_nm, " := func()", ret_sp, " {\n", xar_go_render_stmts(body, "ret", 2, env1, stbl_tp, None, None), "\t}()\n") });
    concat(res_bind, xar_go_render_contract_asserts(ens, "ensures", env_ens, stbl_tp, None), "\treturn ", res_nm, "\n")
} }) });
        concat(kind_cmt, cap_cmt, uniq_cmt, "func ", fn_name, tdecl, "(", pstr, ")", ret_sp, " {\n", dec_s, req_s, bstr, "}\n\n")
    }
}

/// Convert generic type parameter names to PascalCase Go type parameter identifiers.
pub fn xar_go_pascal_tparams(tparams: Val, kw: Val, acc: Val) -> Val {
    if tparams.is_none() {
        reverse(acc)
    } else {
        xar_go_pascal_tparams(tail(tparams), kw, cons(xar_go_pascal_ident(head(tparams), kw), acc))
    }
}

/// Format Go generic type parameter declarations as `[T any, U any]` when non-empty.
pub fn xar_go_fmt_tparams_decl(tvars: Val, acc: Val) -> Val {
    if tvars.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat("[", string_join(reverse(acc), ", "), "]")
        }
    } else {
        xar_go_fmt_tparams_decl(tail(tvars), cons(concat(head(tvars), " any"), acc))
    }
}

/// Format Go generic type argument applications as `[T, U]` when non-empty.
pub fn xar_go_fmt_tparams_use(tvars: Val) -> Val {
    if tvars.is_none() {
        ""
    } else {
        concat("[", string_join(tvars, ", "), "]")
    }
}

/// Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields.
pub fn xar_go_prep_struct_fields(fields: Val, env: Val, stbl: Val, kw: Val, slow: Val, tpset: Val, acc_fn: Val, acc_pn: Val, acc_t: Val, seen_f: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_fn), reverse(acc_pn), reverse(acc_t))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fbase = xar_go_field_name(fsym.to_string(), kw);
        let fnm = (if seen_f.contains_key(fbase) { xar_mangle_fresh(fbase, 2, seen_f, seen_f) } else { fbase });
        let pnm = xar_go_sanitize_ident(fsym.to_string(), kw);
        let fty0 = (if al_truthy(has_ty) { xar_go_render_type_tp(ty, kw, env, stbl, tpset) } else { "any" });
        let is_self = (if al_truthy(has_ty) { ((!slow.is_none()) && ((symbolp(ty) && (string_downcase(ty.to_string()) == slow)) || (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == slow))))) } else { None });
        let fty = (if al_truthy(is_self) { concat("*", fty0) } else { fty0 });
        xar_go_prep_struct_fields(tail(fields), env, stbl, kw, slow, tpset, cons(fnm, acc_fn), cons(pnm, acc_pn), cons(fty, acc_t), map_put(seen_f, fnm, true))
    }
}

/// Format Go struct field declarations as tab-indented `Field Type` lines.
pub fn xar_go_struct_field_lines(fnames: Val, ftypes: Val, acc: Val) -> Val {
    if fnames.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_go_struct_field_lines(tail(fnames), tail(ftypes), cons(concat("\t", head(fnames), " ", head(ftypes), "\n"), acc))
    }
}

/// Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers.
pub fn xar_go_ctor_params(pnames: Val, ftypes: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_go_ctor_params(tail(pnames), tail(ftypes), cons(concat(head(pnames), " ", head(ftypes)), acc))
    }
}

/// Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors.
pub fn xar_go_ctor_inits(fnames: Val, pnames: Val, acc: Val) -> Val {
    if fnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_go_ctor_inits(tail(fnames), tail(pnames), cons(concat(head(fnames), ": ", head(pnames)), acc))
    }
}

/// Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined.
pub fn xar_go_render_defstruct_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let slow = string_downcase(sname_raw);
    let cname = xar_go_lookup_pascal(sname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let tuse = xar_go_fmt_tparams_use(tvars);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let fields = xar_struct_fields_ctx(form, stbl_tp, (if tpset.is_none() { HashMap::new() } else { tpset }), xar_env_to_mod_ctx(env));
    let (fnames, pnames, ftypes) = xar_go_prep_struct_fields(fields, env, stbl_tp, kw, slow, tpset, None, None, None, HashMap::new());
    let tdef = (if fnames.is_none() { concat("type ", cname, tdecl, " struct{}\n\n") } else { concat("type ", cname, tdecl, " struct {\n", xar_go_struct_field_lines(fnames, ftypes, None), "}\n\n") });
    let make_raw = concat("make-", sname_raw);
    let user_has_make = (!xar_env_rmap(env).get(make_raw).is_none());
    let make_base = xar_go_sanitize_ident(make_raw, kw);
    let make_fn = (if ((!cm.is_none()) && (!(al_truthy(xar_go_sole_mod_p(cm, stbl))))) { xar_go_fix_head(concat(xar_go_mod_flat_pfx(cm, kw), "__", make_base), kw) } else { make_base });
    let ctor = (if al_truthy(user_has_make) { "" } else { concat("func ", make_fn, tdecl, "(", xar_go_ctor_params(pnames, ftypes, None), ") ", cname, tuse, " {\n", "\treturn ", cname, tuse, "{", xar_go_ctor_inits(fnames, pnames, None), "}\n", "}\n\n") });
    concat(tdef, ctor)
}

/// Render each `(data ...)` ADT variant as a Go struct type implementing the parent sum type's unexported marker method.
pub fn xar_go_render_data_variants(variants: Val, env: Val, tname: Val, tvars: Val, tpset: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    if variants.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname = xar_go_lookup_pascal(vraw, env, stbl, kw);
        let fields = (if pairp(v) { tail(v) } else { None });
        let tdecl = xar_go_fmt_tparams_decl(tvars, None);
        let tuse = xar_go_fmt_tparams_use(tvars);
        let marker = concat("is", tname, "()");
        let (fnames, _pnames, ftypes) = xar_go_prep_struct_fields(fields, env, stbl, kw, None, tpset, None, None, None, HashMap::new());
        let vdef = (if fnames.is_none() { concat("type ", vname, tdecl, " struct{}\n\n", "func (", vname, tuse, ") ", marker, " {}\n\n") } else { concat("type ", vname, tdecl, " struct {\n", xar_go_struct_field_lines(fnames, ftypes, None), "}\n\n", "func (", vname, tuse, ") ", marker, " {}\n\n") });
        xar_go_render_data_variants(tail(variants), env, tname, tvars, tpset, stbl, kw, cons(vdef, acc))
    }
}

/// Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant struct types.
pub fn xar_go_render_data_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let tname = xar_go_lookup_pascal(tname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let iface = concat("type ", tname, tdecl, " interface {\n\tis", tname, "()\n}\n\n");
    let vdefs = xar_go_render_data_variants(tail(tail(form)), env, tname, tvars, tpset, stbl_tp, kw, None);
    concat(iface, vdefs)
}

/// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias.
pub fn xar_go_render_type_alias_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_go_lookup_pascal(tname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let rhs = xar_go_render_type_tp(head(tail(tail(form))), kw, env, stbl_tp, tpset);
    concat("type ", cname, tdecl, " = ", rhs, "\n\n")
}

/// Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file.
pub fn xar_go_render_import(args: Val, stbl: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ""
    } else {
        let mraw = head(args).to_string();
        let mlow = string_downcase(mraw);
        if al_truthy(xar_inline_mod_p(mlow, stbl)) {
            ""
        } else {
            let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
            let ap = (if al_truthy(has_al) { concat(" as ", alias.to_string()) } else { "" });
            let op = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { concat(" (", string_join(xar_export_names(onlys, None), ", "), ")") } else { "" });
            concat("// import ", xar_sanitize_comment(concat(mraw, ap, op), None), "\n\n")
        }
    }
}

/// Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body.
pub fn xar_go_render_module_env(form: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(xar_env_with_used(xar_go_env_empty(stbl), xar_env_used(env)), mlow, HashMap::new(), HashMap::new());
    let menv = xar_go_env_seed_top_defs(body, menv0, stbl);
    let bstr = xar_go_render_top_loop(body, stbl, annotate, menv, docmap, doc_pfx, 0, None);
    concat("// module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
}

/// Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks.
pub fn xar_go_render_top_form(f: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val, idx: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        if ((flen >= 3) && ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((hn == "defmacro") && symbolp(head(tail(f)))))) {
            let ktag = (if al_truthy(xar_str_eq2(hn, "defun-local", "def-")) { "local" } else { (if (hn == "defmacro") { "macro" } else { "pub" }) });
            xar_go_render_defun_env(f, ktag, env, stbl)
        } else if (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_defstruct_env(f, env, stbl)
        } else if ((hn == "data") && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_data_env(f, env, stbl)
        } else if ((hn == "type") && (flen >= 3) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_type_alias_env(f, env, stbl)
        } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
            let vnm = xar_go_sanitize_ident(head(tail(f)).to_string(), xar_env_kw(env));
            let vval = (if (flen >= 3) { xar_go_render_expr(head(tail(tail(f))), env, stbl) } else { "nil" });
            concat("var ", vnm, " = ", vval, "\n\n")
        } else if (hn == "export") {
            concat("// export: ", xar_sanitize_comment(string_join(xar_export_names(tail(f), None), ", "), None), "\n\n")
        } else if (hn == "import") {
            xar_go_render_import(tail(f), stbl)
        } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
            let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
            xar_go_render_module_env(f, env, stbl, annotate, docmap, cpfx)
        } else {
            concat("func init() {\n", xar_go_render_stmts(vec![f], "void", 1, env, stbl, None, None), "}\n\n")
        }
    } else {
        concat("func init() {\n", xar_go_render_stmts(vec![f], "void", 1, env, stbl, None, None), "}\n\n")
    }
}

/// Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines.
pub fn xar_go_render_top_loop(forms: Val, stbl: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, acc: Val) -> Val {
    if forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(forms);
        let is_imp = (pairp(f) && (symbolp(head(f)) && (head(f).to_string() == "import")));
        let env2 = (if al_truthy(is_imp) { xar_go_env_apply_import(env, f, stbl) } else { env });
        let code = xar_go_render_top_form(f, env, stbl, annotate, docmap, doc_pfx, idx);
        if (al_truthy(is_imp) && (code.len() == 0)) {
            xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), acc)
        } else {
            let ann = (if al_truthy(annotate) { xar_annotate_line(f, "go") } else { "" });
            let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, "go");
            xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), cons(code, cons(doc, cons(ann, acc))))
        }
    }
}

/// Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set.
pub fn xar_go_prelude_code(used: Val) -> Val {
    concat((if (used.contains_key("AlSym") || used.contains_key("alSym")) { "type AlSym string\n\n" } else { "" }), (if used.contains_key("AlPid") { "type AlPid any\n\n" } else { "" }), (if (used.contains_key("AlPair") || used.contains_key("alCons") || used.contains_key("alHead") || used.contains_key("alTail") || used.contains_key("alIsPair")) { "type AlPair struct {\n\tHead any\n\tTail any\n}\n\n" } else { "" }), (if used.contains_key("alSym") { "func alSym(s string) AlSym { return AlSym(s) }\n" } else { "" }), (if used.contains_key("alTruthy") { "func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n" } else { "" }), (if used.contains_key("alAnd") { "func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n" } else { "" }), (if used.contains_key("alOr") { "func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n" } else { "" }), (if used.contains_key("alEq") { concat("func alEq(a, b any) (eq bool) {\n", "\tswitch a.(type) {\n", "\tcase []any, map[any]any:\n", "\t\treturn false\n", "\t}\n", "\tdefer func() {\n", "\t\tif recover() != nil {\n", "\t\t\teq = false\n", "\t\t}\n", "\t}()\n", "\treturn a == b\n", "}\n") } else { "" }), (if used.contains_key("alEqual") { concat("func alEqual(a, b any) bool { // structural equality\n", "\tswitch x := a.(type) {\n", "\tcase []any:\n", "\t\ty, ok := b.([]any)\n", "\t\tif !ok || len(x) != len(y) {\n", "\t\t\treturn false\n", "\t\t}\n", "\t\tfor i := range x {\n", "\t\t\tif !alEqual(x[i], y[i]) {\n", "\t\t\t\treturn false\n", "\t\t\t}\n", "\t\t}\n", "\t\treturn true\n", "\tcase map[any]any:\n", "\t\ty, ok := b.(map[any]any)\n", "\t\tif !ok || len(x) != len(y) {\n", "\t\t\treturn false\n", "\t\t}\n", "\t\tfor k, v := range x {\n", "\t\t\tyv, exists := y[k]\n", "\t\t\tif !exists || !alEqual(v, yv) {\n", "\t\t\t\treturn false\n", "\t\t\t}\n", "\t\t}\n", "\t\treturn true\n", "\tdefault:\n", "\t\treturn alEq(a, b)\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alDiv") { "func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n" } else { "" }), (if used.contains_key("alMod") { "func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n" } else { "" }), (if used.contains_key("alWrap") { "func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n" } else { "" }), (if used.contains_key("alAt") { concat("func alAt(v any, i int64) any {\n", "\tswitch x := v.(type) {\n", "\tcase string:\n", "\t\tif i < 0 { i += int64(len(x)) }\n", "\t\treturn int64(x[i])\n", "\tcase []any:\n", "\t\tif i < 0 { i += int64(len(x)) }\n", "\t\treturn x[i]\n", "\tdefault:\n", "\t\treturn nil\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alVecRef") { "func alVecRef(v any, i int64) any { return alAt(v, i) }\n" } else { "" }), (if used.contains_key("alVecGetOr") { concat("func alVecGetOr(v any, i any, d any) any {\n", "\txs, ok := v.([]any)\n", "\tif !ok {\n", "\t\tpanic(\"vec-get-or: expected vec\")\n", "\t}\n", "\tvar idx int64\n", "\tswitch iv := i.(type) {\n", "\tcase int64:\n", "\t\tidx = iv\n", "\tcase int:\n", "\t\tidx = int64(iv)\n", "\tdefault:\n", "\t\tpanic(\"vec-get-or: expected integer index\")\n", "\t}\n", "\tif idx < 0 {\n", "\t\tidx += int64(len(xs))\n", "\t}\n", "\tif idx < 0 || idx >= int64(len(xs)) {\n", "\t\treturn d\n", "\t}\n", "\treturn xs[idx]\n", "}\n") } else { "" }), (if used.contains_key("alLen") { concat("func alLen(v any) int64 {\n", "\tswitch x := v.(type) {\n", "\tcase string:\n", "\t\treturn int64(len(x))\n", "\tcase []any:\n", "\t\treturn int64(len(x))\n", "\tcase map[any]any:\n", "\t\treturn int64(len(x))\n", "\tdefault:\n", "\t\treturn 0\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alSub") { concat("func alSub(s any, i, j int64) any {\n", "\tswitch x := s.(type) {\n", "\tcase string:\n", "\t\treturn x[i:j]\n", "\tcase []any:\n", "\t\treturn x[i:j]\n", "\tdefault:\n", "\t\treturn nil\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alInt") { concat("func alInt(x any) int64 {\n", "\tswitch v := x.(type) {\n", "\tcase int64:\n", "\t\treturn v\n", "\tcase float64:\n", "\t\treturn int64(v)\n", "\tdefault:\n", "\t\treturn 0\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alStr") { "func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n" } else { "" }), (if used.contains_key("alCat") { "func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n" } else { "" }), (if used.contains_key("alCons") { "func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n" } else { "" }), (if used.contains_key("alHead") { "func alHead(x any) any { return x.(AlPair).Head }\n" } else { "" }), (if used.contains_key("alListHeadOr") { concat("func alListHeadOr(xs any, d any) any {\n", "\tif xs == nil {\n", "\t\treturn d\n", "\t}\n", "\tswitch v := xs.(type) {\n", "\tcase AlPair:\n", "\t\treturn v.Head\n", "\tcase []any:\n", "\t\tif len(v) == 0 {\n", "\t\t\treturn d\n", "\t\t}\n", "\t\treturn v[0]\n", "\tdefault:\n", "\t\tpanic(\"list-head-or: expected list\")\n", "\t}\n", "}\n") } else { "" }), (if used.contains_key("alTail") { "func alTail(x any) any { return x.(AlPair).Tail }\n" } else { "" }), (if used.contains_key("alIsPair") { "func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n" } else { "" }), (if used.contains_key("alIsVec") { "func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n" } else { "" }), (if used.contains_key("alList") { "func alList(xs ...any) []any { return xs }\n" } else { "" }), (if used.contains_key("alGet") { "func alGet(m map[any]any, k any) any { return m[k] }\n" } else { "" }), (if used.contains_key("alMapGetOr") { concat("func alMapGetOr(m any, k any, d any) any {\n", "\tmp, ok := m.(map[any]any)\n", "\tif !ok {\n", "\t\tpanic(\"map-get-or: expected map\")\n", "\t}\n", "\tif v, found := mp[k]; found {\n", "\t\treturn v\n", "\t}\n", "\treturn d\n", "}\n") } else { "" }), (if used.contains_key("alPut") { concat("func alPut(m any, k, v any) any {\n", "\tif mp, ok := m.(map[any]any); ok {\n", "\t\tout := make(map[any]any, len(mp)+1)\n", "\t\tfor mk, mv := range mp { out[mk] = mv }\n", "\t\tout[k] = v\n", "\t\treturn out\n", "\t}\n", "\treturn m\n", "}\n") } else { "" }), (if used.contains_key("alHas") { "func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n" } else { "" }), (if used.contains_key("alDel") { concat("func alDel(m map[any]any, k any) map[any]any {\n", "\tout := make(map[any]any, len(m))\n", "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n", "\treturn out\n", "}\n") } else { "" }), (if used.contains_key("alApply") { "func alApply(fn any, args any) any { _ = args; return fn }\n" } else { "" }), (if used.contains_key("alAssert") { "func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n" } else { "" }), (if used.contains_key("alBigInt") { "func alBigInt(s string) any { return s } // arbitrary-precision Alien integer\n" } else { "" }), (if used.contains_key("alNaN") { "func alNaN() float64 { var z float64; return z / z }\n" } else { "" }), (if used.contains_key("alInf") { "func alInf(sign float64) float64 { var z float64; return sign / z }\n" } else { "" }), (if used.contains_key("alCatchReturn") { concat("func alCatchReturn(fn func() any) (res any) {\n", "\tdefer func() {\n", "\t\tif r := recover(); r != nil {\n", "\t\t\tres = r\n", "\t\t}\n", "\t}()\n", "\treturn fn()\n", "}\n") } else { "" }), (if used.contains_key("alReturnVal") { "func alReturnVal(v any) any { panic(v) }\n" } else { "" }), (if used.contains_key("alFuture") { "func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n" } else { "" }), (if used.contains_key("alForce") { "func alForce(ch chan any) any { return <-ch }\n" } else { "" }), (if used.contains_key("alRecv") { "func alRecv() any { return nil }\n" } else { "" }), (if used.contains_key("alRecvTimeout") { "func alRecvTimeout(ms int64) any { _ = ms; return nil }\n" } else { "" }), (if used.contains_key("alQuasiquote") { "func alQuasiquote(x any) any { return x }\n" } else { "" }), (if used.contains_key("alUnquote") { "func alUnquote(x any) any { return x }\n" } else { "" }), (if used.contains_key("alUnquoteSplice") { "func alUnquoteSplice(x any) any { return x }\n" } else { "" }), (if used.contains_key("alValues") { "func alValues(xs ...any) []any { return xs }\n" } else { "" }))
}

/// Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude.
pub fn xar_go_render_prelude(body: Val) -> Val {
    let names = xar_helpers_used_loop(xar_go_helper_names(), body, None);
    let u0 = xar_list_to_set(names);
    let u1 = (if (u0.contains_key("alAnd") || u0.contains_key("alOr")) { map_put(u0, "alTruthy", true) } else { u0 });
    let u2 = (if u1.contains_key("alVecRef") { map_put(u1, "alAt", true) } else { u1 });
    let u2b = (if u2.contains_key("alEqual") { map_put(u2, "alEq", true) } else { u2 });
    let u3 = (if al_truthy(xar_str_contains_p(body, "AlSym")) { map_put(u2b, "AlSym", true) } else { u2b });
    let u4 = (if al_truthy(xar_str_contains_p(body, "AlPid")) { map_put(u3, "AlPid", true) } else { u3 });
    let u5 = (if (al_truthy(xar_str_contains_p(body, "AlPair")) || u4.contains_key("alListHeadOr")) { map_put(u4, "AlPair", true) } else { u4 });
    if (map_keys(u5).len() == 0) {
        ""
    } else {
        concat("// Alien semantics helpers used below\n", xar_go_prelude_code(u5), "\n")
    }
}

/// Emit the Go view summary header comment, optional effect list, and `package <name>` declaration.
pub fn xar_go_render_banner(stats: Val, pkg_name: Val) -> Val {
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let head_2 = concat("// [Alien pure view (go) | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n");
    let eff = xar_format_effects(stats);
    let eff_line = (if eff.is_none() { "" } else { concat("// effects: ", eff, "\n") });
    concat(head_2, eff_line, "package ", pkg_name, "\n\n")
}

/// Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization.
pub fn xar_render_go_program_full(forms: Val, annotate: Val, cases: Val, docs: Val) -> Val {
    let r = {
    let stats = xar_prescan_with_cases(forms, cases);
    let kw = xar_go_build_mangle(forms);
    let sole_mod = xar_go_detect_sole_mod(forms);
    let pkg_name = xar_go_pkg_name(sole_mod, kw);
    let stbl0 = xar_fix_pascal_collisions(map_put(al_at(stats, 7), "__kw_go", kw));
    let stbl = (if sole_mod.is_none() { stbl0 } else { map_put(stbl0, "__go_sole_mod", sole_mod) });
    let banner = xar_go_render_banner(stats, pkg_name);
    let env0 = xar_go_env_seed_top_defs(forms, xar_go_env_empty(stbl), stbl);
    let body = xar_go_render_top_loop(forms, stbl, annotate, env0, docs, "t:", 0, None);
    let prelude = xar_go_render_prelude(body);
    let out = xar_go_fix_utf8((if (body.len() == 0) { banner } else { concat(banner, prelude, body) }));
    vec![out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
};
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Render parsed Alien forms to Go without raw-source docblocks.
pub fn xar_render_go_program(forms: Val, annotate: Val, cases: Val) -> Val {
    xar_render_go_program_full(forms, annotate, cases, HashMap::new())
}

/// Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks.
pub fn xar_render_go_program_src(src: Val, forms: Val, annotate: Val) -> Val {
    xar_render_go_program_full(forms, annotate, xar_scan_decl_cases(src), xar_scan_docblocks(src))
}

/// Erlang reserved keywords (OTP 27+, including maybe/else)
pub fn xar_erl_kw() -> HashMap<Val, Val> {
    xar_list_to_set(vec!["after", "and", "andalso", "band", "begin", "bnot", "bor", "bsl", "bsr", "bxor", "case", "catch", "cond", "div", "end", "fun", "if", "let", "not", "of", "or", "orelse", "receive", "rem", "try", "when", "xor", "maybe", "else"])
}

/// Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
pub fn xar_erl_bifs() -> Val {
    xar_list_to_set(vec!["abs", "apply", "atom_to_binary", "atom_to_list", "binary_part", "binary_to_atom", "binary_to_existing_atom", "binary_to_float", "binary_to_integer", "binary_to_list", "binary_to_term", "bit_size", "bitstring_to_list", "byte_size", "ceil", "date", "demonitor", "element", "erase", "error", "exit", "float", "float_to_binary", "float_to_list", "floor", "garbage_collect", "get", "get_keys", "group_leader", "halt", "hd", "integer_to_binary", "integer_to_list", "iolist_size", "iolist_to_binary", "is_alive", "is_atom", "is_binary", "is_bitstring", "is_boolean", "is_float", "is_function", "is_integer", "is_list", "is_map", "is_map_key", "is_number", "is_pid", "is_port", "is_process_alive", "is_record", "is_reference", "is_tuple", "length", "link", "list_to_atom", "list_to_binary", "list_to_bitstring", "list_to_existing_atom", "list_to_float", "list_to_integer", "list_to_pid", "list_to_port", "list_to_ref", "list_to_tuple", "make_ref", "map_get", "map_size", "max", "min", "monitor", "monitor_node", "node", "nodes", "now", "open_port", "pid_to_list", "port_close", "port_command", "port_connect", "port_control", "pre_loaded", "process_flag", "process_info", "processes", "purge_module", "put", "register", "registered", "round", "self", "setelement", "size", "spawn", "spawn_link", "spawn_monitor", "spawn_opt", "split_binary", "statistics", "term_to_binary", "throw", "time", "tl", "trunc", "tuple_size", "tuple_to_list", "unlink", "unregister", "whereis"])
}

/// Reserved helper names emitted by this renderer
pub fn xar_erl_helper_names() -> Val {
    vec!["al_truthy", "al_assert", "al_div", "al_mod", "al_wrap", "al_equal", "al_eq", "al_vec", "al_at", "al_map_get_or", "al_vec_get_or", "al_list_head_or", "al_try_parse_lisp", "al_put", "al_len", "al_sub", "al_nth", "al_car", "al_cdr", "al_str", "al_int", "al_f64", "al_sym", "al_vec_sum", "al_apply", "al_future", "al_force", "al_try", "al_while", "al_pairp", "al_null", "al_vecp", "al_futurep", "al_toplevel"]
}

/// Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
pub fn xar_erl_is_lower(cc: Val) -> Val {
    ((cc >= 97) && (cc <= 122))
}

/// Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
pub fn xar_erl_is_upper(cc: Val) -> Val {
    ((cc >= 65) && (cc <= 90))
}

/// Check whether an ASCII byte is an ASCII digit `0`..`9`.
pub fn xar_erl_is_digit(cc: Val) -> Val {
    ((cc >= 48) && (cc <= 57))
}

/// Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
pub fn xar_erl_low_cc(cc: Val) -> Val {
    if al_truthy(xar_erl_is_upper(cc)) {
        bytes_byte(al_wrap((cc + 32)))
    } else {
        bytes_byte(cc)
    }
}

/// Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
pub fn xar_erl_hex_esc(cc: Val) -> Val {
    concat("\\x{", xar_hex_nibble(((cc >> 4) & 15)), xar_hex_nibble((cc & 15)), "}")
}

/// Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
pub fn xar_erl_escape_quoted_loop(s: Val, i: Val, n: Val, qcc: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
        let qstr = bytes_byte(qcc);
        bytes_concat(cons(qstr, reverse(cons(qstr, acc2))))
    } else {
        let cc = al_at(s, i);
        if ((cc == qcc) || (cc == 92) || (cc < 32) || (cc == 127)) {
            let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
            let rep = (if (cc == 10) { "\\n" } else { (if (cc == 13) { "\\r" } else { (if (cc == 9) { "\\t" } else { (if (cc == 92) { "\\\\" } else { (if (cc == 34) { "\\\"" } else { (if (cc == 39) { "\\'" } else { xar_erl_hex_esc(cc) }) }) }) }) }) });
            xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(rep, acc2))
        } else if (cc >= 128) {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_erl_escape_quoted_loop(s, al_wrap((i + k)), n, qcc, seg, acc)
            } else {
                let acc2 = (if (i > seg) { cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc) } else { acc });
                xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(xar_erl_hex_esc(cc), acc2))
            }
        } else {
            xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, seg, acc)
        }
    }
}

/// Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
pub fn xar_erl_escape_str(s: Val) -> Val {
    xar_erl_escape_quoted_loop(s, 0, s.len(), 34, 0, None)
}

/// Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
pub fn xar_erl_escape_atom_q(s: Val) -> Val {
    xar_erl_escape_quoted_loop(s, 0, s.len(), 39, 0, None)
}

/// Check if raw string is a valid bare unquoted Erlang atom
pub fn xar_erl_bare_atom_chars_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let cc = al_at(s, i);
        if (al_truthy(xar_erl_is_lower(cc)) || al_truthy(xar_erl_is_digit(cc)) || (cc == 95)) {
            xar_erl_bare_atom_chars_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
pub fn xar_erl_bare_atom_p(s: Val, kw: Val) -> Val {
    let n = s.len();
    (if (n > 0) { (if al_truthy(xar_erl_is_lower(al_at(s, 0))) { (if al_truthy(xar_erl_bare_atom_chars_p(s, 1, n)) { (!kw.contains_key(s)) } else { None }) } else { None }) } else { None })
}

/// Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise.
pub fn xar_erl_atom_lit(raw: Val, kw: Val) -> Val {
    if al_truthy(xar_erl_bare_atom_p(raw, kw)) {
        raw
    } else {
        xar_erl_escape_atom_q(raw)
    }
}

/// Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
pub fn xar_erl_san_atom_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xar_erl_san_atom_loop(s, al_wrap((i + 2)), n, cons("_to_", acc))
        } else if (cc == 45) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        } else if (al_truthy(xar_erl_is_lower(cc)) || al_truthy(xar_erl_is_digit(cc)) || (cc == 95)) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if al_truthy(xar_erl_is_upper(cc)) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(xar_erl_low_cc(cc), acc))
        } else {
            let tok = xar_san_special(cc, None, (!acc.is_none()));
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(tok, acc))
        }
    }
}

/// Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`) and avoids Erlang keywords by appending `_`.
pub fn xar_erl_fix_atom_head(s: Val, kw: Val) -> Val {
    let s1 = (if (s.len() == 0) { "a_sym" } else { s });
    let c0 = al_at(s1, 0);
    let s2 = (if al_truthy(xar_erl_is_lower(c0)) { s1 } else { concat("a_", s1) });
    if kw.contains_key(s2) {
        concat(s2, "_")
    } else {
        s2
    }
}

/// Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
pub fn xar_erl_san_atom_base(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "a_wild"
    } else {
        xar_erl_fix_atom_head(xar_erl_san_atom_loop(raw, 0, raw.len(), None), kw)
    }
}

/// Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
pub fn xar_erl_mod_segs_loop(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        xar_erl_fix_atom_head(string_join(reverse(acc), "_"), kw)
    } else {
        xar_erl_mod_segs_loop(tail(segs), kw, cons(xar_erl_san_atom_base(head(segs), kw), acc))
    }
}

/// Convert a dotted Alien module name into a valid unquoted Erlang module atom.
pub fn xar_erl_mod_atom(mraw: Val, kw: Val) -> Val {
    let segs = xar_split_dot_loop(mraw, 0, mraw.len(), 0, None);
    xar_erl_mod_segs_loop(segs, kw, None)
}

/// Injective Erlang identifier mangling: never collapses distinct symbols (foo-bar vs foo_bar)
pub fn xar_erl_mangle_bases(names: Val, kw: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xar_erl_mangle_bases(tail(names), kw, map_put(acc, xar_erl_san_atom_base(head(names), kw), true))
    }
}

/// Assign unique Erlang atom identifiers across all program symbols, suffixing collisions while leaving unshadowed BIFs intact.
pub fn xar_erl_mangle_assign(names: Val, kw: Val, bases: Val, taken: Val, ov: Val, udefs: Val) -> Val {
    if names.is_none() {
        (taken, ov)
    } else {
        let raw = head(names);
        let b = xar_erl_san_atom_base(raw, kw);
        let hit = taken.get(b);
        let bif_ok = ((hit == sym("bif")) && udefs.get(raw).is_none());
        if ((raw == "_") || hit.is_none() || al_truthy(bif_ok)) {
            xar_erl_mangle_assign(tail(names), kw, bases, map_put(taken, b, raw), ov, udefs)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_erl_mangle_assign(tail(names), kw, bases, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand), udefs)
        }
    }
}

/// Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
pub fn xar_erl_mark_bifs(ks: Val, taken: Val) -> Val {
    if ks.is_none() {
        taken
    } else {
        xar_erl_mark_bifs(tail(ks), map_put(taken, head(ks), sym("bif")))
    }
}

/// Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
pub fn xar_erl_collect_all_udefs(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_all_udefs(rest, acc)
        } else if ((al_eq(head(f), sym("def")) || al_eq(head(f), sym("defun")) || al_eq(head(f), sym("def-")) || al_eq(head(f), sym("defun-local"))) && pairp(tail(f)) && al_truthy(xar_fn_hdr_p(head(tail(f))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_erl_collect_all_udefs(rest, map_put(acc, fraw, true))
        } else if ((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) && pairp(tail(f)) && symbolp(head(tail(f)))) {
            xar_erl_collect_all_udefs(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_erl_collect_all_udefs(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_erl_collect_all_udefs(rest, acc)
        }
    }
}

/// Build the per-program Erlang keyword and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
pub fn xar_erl_build_mangle(forms: Val) -> Val {
    let kw00 = map_put(xar_erl_kw(), "qm-on", true);
    let kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new()));
    let names = xar_collect_syms_loop(vec![forms], HashMap::new(), None);
    let bases = xar_erl_mangle_bases(names, kw0, HashMap::new());
    let udefs = xar_erl_collect_all_udefs(forms, HashMap::new());
    let bifs = xar_erl_bifs();
    let taken0 = xar_erl_mark_bifs(map_keys(bifs), xar_list_to_set(xar_erl_helper_names()));
    let (taken, ov) = xar_erl_mangle_assign(names, kw0, bases, taken0, HashMap::new(), udefs);
    xar_mangle_marks(map_keys(taken), xar_merge_map(kw0, ov))
}

/// Look up the injective mangled Erlang atom for a symbol, falling back to base atom sanitization when uncollided.
pub fn xar_erl_atom_ident(raw: Val, kw: Val) -> Val {
    let hit = kw.get(concat("mg: ", raw));
    if (!hit.is_none()) {
        hit
    } else {
        xar_erl_san_atom_base(raw, kw)
    }
}

/// Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
pub fn xar_erl_var_loop(s: Val, i: Val, n: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xar_erl_var_loop(s, al_wrap((i + 2)), n, true, cons("To", acc))
        } else if ((cc == 45) || (cc == 95)) {
            xar_erl_var_loop(s, al_wrap((i + 1)), n, true, acc)
        } else if (al_truthy(xar_erl_is_lower(cc)) || al_truthy(xar_erl_is_upper(cc)) || al_truthy(xar_erl_is_digit(cc))) {
            let ch = (if (al_truthy(cap_next) && al_truthy(xar_erl_is_lower(cc))) { xar_cap_cc(cc) } else { bytes_byte(cc) });
            xar_erl_var_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        } else {
            let tok = xar_san_special(cc, true, (!acc.is_none()));
            xar_erl_var_loop(s, al_wrap((i + 1)), n, true, cons(tok, acc))
        }
    }
}

/// Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`.
pub fn xar_erl_var_base(raw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else if (raw.len() == 0) {
        "V"
    } else if (al_at(raw, 0) == 95) {
        let rest = xar_erl_var_loop(raw, 1, raw.len(), true, None);
        if (rest.len() == 0) {
            "_V"
        } else {
            concat("_", rest)
        }
    } else {
        let b = xar_erl_var_loop(raw, 0, raw.len(), true, None);
        if (b.len() == 0) {
            "V"
        } else if al_truthy(xar_erl_is_upper(al_at(b, 0))) {
            b
        } else if al_truthy(xar_erl_is_lower(al_at(b, 0))) {
            concat(xar_cap_cc(al_at(b, 0)), (&b[1..b.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            concat("V", b)
        }
    }
}

/// Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
pub fn xar_erl_env_make(rmap: Val, used: Val, kw: Val, curmod: Val, aliases: Val, unqual: Val, funs: Val, vars: Val) -> Val {
    vec![rmap, used, kw, curmod, aliases, unqual, funs, vars]
}

/// Read the local variable rename map slot from an Erlang renderer environment vector.
pub fn xar_erl_env_rmap(e: Val) -> Val {
    al_at(e, 0)
}

/// Read the set of already-allocated Erlang variable names from an Erlang environment vector.
pub fn xar_erl_env_used(e: Val) -> Val {
    al_at(e, 1)
}

/// Read the keyword and injective mangling map slot from an Erlang environment vector.
pub fn xar_erl_env_kw(e: Val) -> Val {
    al_at(e, 2)
}

/// Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
pub fn xar_erl_env_curmod(e: Val) -> Val {
    al_at(e, 3)
}

/// Read the imported module alias map slot from an Erlang environment vector.
pub fn xar_erl_env_aliases(e: Val) -> Val {
    al_at(e, 4)
}

/// Read the unqualified-import lookup map slot from an Erlang environment vector.
pub fn xar_erl_env_unqual(e: Val) -> Val {
    al_at(e, 5)
}

/// Read the prescanned function name/arity table slot from an Erlang environment vector.
pub fn xar_erl_env_funs(e: Val) -> Val {
    al_at(e, 6)
}

/// Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
pub fn xar_erl_env_vars(e: Val) -> Val {
    al_at(e, 7)
}

/// Return a copy of an Erlang environment with an updated set of allocated variable names.
pub fn xar_erl_env_with_used(e: Val, used: Val) -> Val {
    xar_erl_env_make(xar_erl_env_rmap(e), used, xar_erl_env_kw(e), xar_erl_env_curmod(e), xar_erl_env_aliases(e), xar_erl_env_unqual(e), xar_erl_env_funs(e), xar_erl_env_vars(e))
}

/// Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
pub fn xar_erl_env_with_mod(e: Val, curmod: Val, aliases: Val, unqual: Val) -> Val {
    xar_erl_env_make(xar_erl_env_rmap(e), xar_erl_env_used(e), xar_erl_env_kw(e), curmod, aliases, unqual, xar_erl_env_funs(e), xar_erl_env_vars(e))
}

/// Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
pub fn xar_erl_fresh_var_loop(base: Val, k: Val, used: Val) -> Val {
    let cand = concat(base, "_", k.to_string());
    if used.contains_key(cand) {
        xar_erl_fresh_var_loop(base, al_wrap((k + 1)), used)
    } else {
        cand
    }
}

/// Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
pub fn xar_erl_alloc_var(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_v" });
    if (raw == "_") {
        ("_", env)
    } else {
        let base = xar_erl_var_base(raw);
        let used = xar_erl_env_used(env);
        let chosen = (if used.contains_key(base) { xar_erl_fresh_var_loop(base, 1, used) } else { base });
        let nrmap = map_put(xar_erl_env_rmap(env), raw, chosen);
        let nused = map_put(used, chosen, true);
        (chosen, xar_erl_env_make(nrmap, nused, xar_erl_env_kw(env), xar_erl_env_curmod(env), xar_erl_env_aliases(env), xar_erl_env_unqual(env), xar_erl_env_funs(env), xar_erl_env_vars(env)))
    }
}

/// Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
pub fn xar_erl_fresh_tmp(pfx: Val, env: Val) -> Val {
    let used = xar_erl_env_used(env);
    let chosen = xar_erl_fresh_var_loop(pfx, 1, used);
    (chosen, xar_erl_env_with_used(env, map_put(used, chosen, true)))
}

/// Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
pub fn xar_erl_find_char_loop(s: Val, i: Val, n: Val, cc: Val) -> Val {
    if (i >= n) {
        -1
    } else if (al_at(s, i) == cc) {
        i
    } else {
        xar_erl_find_char_loop(s, al_wrap((i + 1)), n, cc)
    }
}

/// Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
pub fn xar_erl_fix_float_str(s: Val) -> Val {
    let n = s.len();
    let dot = xar_erl_find_char_loop(s, 0, n, 46);
    let el = xar_erl_find_char_loop(s, 0, n, 101);
    let eu = xar_erl_find_char_loop(s, 0, n, 69);
    let epos = (if (el >= 0) { el } else { eu });
    if ((dot < 0) && (epos >= 0)) {
        concat((&s[0..epos] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ".0", (&s[epos..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (dot < 0) {
        concat(s, ".0")
    } else if (dot == 0) {
        concat("0", s)
    } else if ((dot == 1) && (al_at(s, 0) == 45)) {
        concat("-0", (&s[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_wrap((dot + 1)) == n) {
        concat(s, "0")
    } else if ((epos >= 0) && (al_wrap((dot + 1)) == epos)) {
        concat((&s[0..al_wrap((dot + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "0", (&s[epos..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
pub fn xar_erl_f64_lit(x: Val) -> Val {
    let t0 = x.to_string();
    if (!(x == x)) {
        "al_nan"
    } else if (t0 == "inf") {
        "al_inf"
    } else if (t0 == "-inf") {
        "al_neg_inf"
    } else {
        xar_erl_fix_float_str(t0)
    }
}

/// Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
pub fn xar_erl_num_lit(x: Val) -> Val {
    if f64p(x) {
        xar_erl_f64_lit(x)
    } else {
        x.to_string()
    }
}

/// Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
pub fn xar_erl_annotate_line(form: Val) -> Val {
    let raw = format_sexp(form);
    let cmp = xar_compact_str_loop(raw, 0, raw.len(), 0, None, None);
    concat("% Alien: ", cmp, "\n")
}

/// Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
pub fn xar_erl_detect_single_mod_loop(forms: Val, found: Val) -> Val {
    if forms.is_none() {
        found
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && al_eq(head(f), sym("module")) && pairp(tail(f)) && symbolp(head(tail(f))) && found.is_none()) {
            xar_erl_detect_single_mod_loop(tail(forms), string_downcase(head(tail(f)).to_string()))
        } else {
            None
        }
    }
}

/// Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
pub fn xar_erl_single_mod(forms: Val) -> Val {
    xar_erl_detect_single_mod_loop(forms, None)
}

/// Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
pub fn xar_erl_is_single_mod_p(mlow: Val, stbl: Val) -> Val {
    ((!mlow.is_none()) && ((!stbl.is_none()) && (stbl.get("__erl_single_mod") == mlow)))
}

/// Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
pub fn xar_erl_flat_fn_name(raw: Val, curmod: Val, kw: Val, stbl: Val) -> Val {
    let base = xar_erl_atom_ident(raw, kw);
    if (curmod.is_none() || al_truthy(xar_erl_is_single_mod_p(curmod, stbl))) {
        base
    } else {
        xar_erl_fix_atom_head(concat(xar_erl_mod_atom(curmod, kw), "__", base), kw)
    }
}

/// Compute a function's Erlang arity from its parameter list, ignoring the `&rest` marker while counting rest/dotted params.
pub fn xar_erl_count_params_loop(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if pairp(ps) {
        if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
            xar_erl_count_params_loop(tail(ps), acc)
        } else {
            xar_erl_count_params_loop(tail(ps), al_wrap((acc + 1)))
        }
    } else if symbolp(ps) {
        al_wrap((acc + 1))
    } else {
        acc
    }
}

/// Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types, refinement predicates, and `!unique` notes.
pub fn xar_erl_bind_params_ex(ps: Val, env: Val, stbl: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)
    } else if pairp(ps) {
        if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
            xar_erl_bind_params_ex(tail(ps), env, stbl, acc_n, acc_t, acc_p, acc_u)
        } else {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
            let (nm, env2) = xar_erl_alloc_var(sym_2, env);
            let tys = (if al_truthy(has_ty) { xar_erl_render_type(ty, env, stbl, None) } else { None });
            let nacc_p = (if al_truthy(has_pred) { cons(pred, acc_p) } else { acc_p });
            let nacc_u = (if (al_truthy(has_ty) && al_truthy(xar_ty_is_unique_p(ty))) { cons(concat(nm, ": ", ty.to_string()), acc_u) } else { acc_u });
            xar_erl_bind_params_ex(tail(ps), env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
        }
    } else if symbolp(ps) {
        let (nm, env2) = xar_erl_alloc_var(ps, env);
        (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)
    }
}

/// Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
pub fn xar_erl_render_type_list(tys: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_erl_render_type_list(tail(tys), env, stbl, tpset, cons(xar_erl_render_type(head(tys), env, stbl, tpset), acc))
    }
}

/// Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
/// returning `(values rendered-name is-remote)`.
pub fn xar_erl_resolve_type_atom(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let n = raw.len();
    let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
    if ((sl > 0) && (al_wrap((sl + 1)) < n) && al_truthy(xar_qual_prefix_ok((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        if al_truthy(xar_inline_mod_p(tm, stbl)) {
            (xar_erl_flat_fn_name(mem, tm, kw, stbl), None)
        } else {
            (concat(xar_erl_mod_atom(tm, kw), ":", xar_erl_atom_ident(mem, kw)), true)
        }
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        if ((!cm.is_none()) && al_truthy(xar_mod_has_type_p(cm, low, stbl))) {
            (xar_erl_flat_fn_name(raw, cm, kw, stbl), None)
        } else if al_truthy({
    let uq = xar_erl_env_unqual(env);
    let tm = (if uq.is_none() { None } else { uq.get(low) });
    (if (!tm.is_none()) { (if al_truthy(xar_inline_mod_p(tm, stbl)) { xar_mod_has_type_p(tm, low, stbl) } else { None }) } else { None })
}) {
            (xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl), None)
        } else {
            (xar_erl_atom_ident(low, kw), None)
        }
    }
}

/// Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
pub fn xar_erl_tvar_name(tp: Val) -> Val {
    let v = xar_erl_var_base(tp);
    if (v == "_") {
        "_V"
    } else {
        v
    }
}

/// Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
pub fn xar_erl_render_type(ty: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let eff_tp = xar_eff_tpset(tpset, stbl);
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = (if al_truthy(isb) { (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { ty.to_string() });
        if ((!eff_tp.is_none()) && eff_tp.contains_key(nm)) {
            xar_erl_tvar_name(nm)
        } else if ((nm == "i64") || (nm == "int") || (nm == "fixnum")) {
            "integer()"
        } else if al_truthy(xar_str_eq2(nm, "f64", "float")) {
            "float()"
        } else if al_truthy(xar_str_eq2(nm, "bool", "boolean")) {
            "boolean()"
        } else if ((nm == "str") || (nm == "string") || (nm == "slice")) {
            "string()"
        } else if al_truthy(xar_str_eq2(nm, "sym", "symbol")) {
            "atom()"
        } else if (nm == "pid") {
            "pid()"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            "any()"
        } else if ((nm == "f64-vec") || (nm == "f32-vec")) {
            "list(float())"
        } else if ((nm == "i64-vec") || (nm == "i32-vec") || (nm == "u8-vec")) {
            "list(integer())"
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            "list()"
        } else if (nm == "map") {
            "map()"
        } else if (nm == "pair") {
            "{any(), any()}"
        } else {
            let (tatom, _rem) = xar_erl_resolve_type_atom(raw_sym, env, stbl);
            concat(tatom, "()")
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let raw_hd = (if al_truthy(isb) { (&head(ty).to_string()[1..head(ty).to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { head(ty).to_string() });
        if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let el = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            concat("list(", el, ")")
        } else if (hn == "map") {
            let kt = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            let vt = (if (pairp(args) && pairp(tail(args))) { xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) } else { "any()" });
            concat("#{", kt, " => ", vt, "}")
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            let bt = (if (pairp(args) && pairp(tail(args))) { xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) } else { "any()" });
            concat("{", at, ", ", bt, "}")
        } else if (hn == "values") {
            let ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None);
            if ts.is_none() {
                "{values}"
            } else {
                concat("{values, ", string_join(ts, ", "), "}")
            }
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            let ps = (if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) { xar_erl_render_type_list(head(args), env, stbl, eff_tp, None) } else { None });
            let rt = (if (pairp(args) && pairp(tail(args))) { xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) } else { "any()" });
            concat("fun((", string_join(ps, ", "), ") -> ", rt, ")")
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_erl_render_type(head(args), env, stbl, eff_tp)
            } else {
                "any()"
            }
        } else {
            let (tatom, _rem) = xar_erl_resolve_type_atom(raw_hd, env, stbl);
            let ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None);
            concat(tatom, "(", string_join(ts, ", "), ")")
        }
    } else {
        "any()"
    }
}

/// Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
pub fn xar_erl_collect_funs_loop(forms: Val, curmod: Val, kw: Val, stbl: Val, funs: Val, vars: Val, exps: Val, exp_seen: Val) -> Val {
    if forms.is_none() {
        (funs, vars, reverse(exps))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs, vars, exps, exp_seen)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let (f1, v1, e1) = xar_erl_collect_funs_loop(tail(tail(f)), mlow, kw, stbl, funs, vars, None, exp_seen);
                let exps2 = xar_rev_append(e1, exps);
                let seen2 = xar_erl_add_seen_list(e1, exp_seen);
                xar_erl_collect_funs_loop(rem, curmod, kw, stbl, f1, v1, exps2, seen2)
            } else if ((flen >= 3) && ((((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let low = string_downcase(raw);
                let arity = xar_erl_count_params_loop(head(tail(tail(f))), 0);
                let ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl);
                let key = (if curmod.is_none() { low } else { concat(curmod, "/", low) });
                let ea_key = concat(ename, "/", arity.to_string());
                let funs1 = map_put(map_put(funs, key, cons(ename, arity)), concat("__def_", ea_key), true);
                let is_pub = xar_str_eq2(hn, "def", "defun");
                let add_exp = (if al_truthy(is_pub) { (!exp_seen.contains_key(ea_key)) } else { None });
                xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs1, vars, (if al_truthy(add_exp) { cons(ea_key, exps) } else { exps }), (if al_truthy(add_exp) { map_put(exp_seen, ea_key, true) } else { exp_seen }))
            } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
                let raw = head(tail(f)).to_string();
                let low = string_downcase(raw);
                let ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl);
                let key = (if curmod.is_none() { low } else { concat(curmod, "/", low) });
                let ea_key = concat(ename, "/0");
                let funs1 = map_put(funs, concat("__def_", ea_key), true);
                let vars1 = map_put(vars, key, ename);
                xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs1, vars1, exps, exp_seen)
            } else {
                xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs, vars, exps, exp_seen)
            }
        }
    }
}

/// Insert a list of exported `name/arity` keys into the export deduplication map.
pub fn xar_erl_add_seen_list(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xar_erl_add_seen_list(tail(xs), map_put(m, head(xs), true))
    }
}

/// Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
pub fn xar_erl_resolve_call_target(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let n = raw.len();
    let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
    if ((sl > 0) && (al_wrap((sl + 1)) < n) && al_truthy(xar_qual_prefix_ok((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        if al_truthy(xar_inline_mod_p(tm, stbl)) {
            xar_erl_flat_fn_name(mem, tm, kw, stbl)
        } else {
            concat(xar_erl_mod_atom(tm, kw), ":", xar_erl_atom_ident(mem, kw))
        }
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        if ((!cm.is_none()) && al_truthy(xar_mod_has_def_p(cm, low, stbl))) {
            xar_erl_flat_fn_name(raw, cm, kw, stbl)
        } else if al_truthy({
    let uq = xar_erl_env_unqual(env);
    (if (!uq.is_none()) { (if (!uq.get(low).is_none()) { xar_inline_mod_p(uq.get(low), stbl) } else { None }) } else { None })
}) {
            xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl)
        } else {
            xar_erl_atom_ident(raw, kw)
        }
    }
}

/// Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
pub fn xar_erl_lookup_fun_entry(raw: Val, env: Val, stbl: Val) -> Val {
    let funs = xar_erl_env_funs(env);
    let kw = xar_erl_env_kw(env);
    let n = raw.len();
    let sl = (if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) { -1 } else { xar_last_slash_loop(raw, 0, n, -1) });
    if ((sl > 0) && (al_wrap((sl + 1)) < n) && al_truthy(xar_qual_prefix_ok((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let meml = string_downcase((&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        funs.get(concat(tm, "/", meml))
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        let hit_cm = (if cm.is_none() { None } else { funs.get(concat(cm, "/", low)) });
        if (!hit_cm.is_none()) {
            hit_cm
        } else {
            let uq = xar_erl_env_unqual(env);
            let tm = (if uq.is_none() { None } else { uq.get(low) });
            let hit_uq = (if tm.is_none() { None } else { funs.get(concat(tm, "/", low)) });
            if (!hit_uq.is_none()) {
                hit_uq
            } else {
                funs.get(low)
            }
        }
    }
}

/// Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
pub fn xar_erl_lookup_var_def(raw: Val, env: Val) -> Val {
    let vars = xar_erl_env_vars(env);
    let low = string_downcase(raw);
    let cm = xar_erl_env_curmod(env);
    let hit_cm = (if cm.is_none() { None } else { vars.get(concat(cm, "/", low)) });
    if (!hit_cm.is_none()) {
        hit_cm
    } else {
        vars.get(low)
    }
}

/// Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
pub fn xar_erl_adt_tag(vmem: Val, kw: Val) -> Val {
    xar_erl_atom_ident(vmem, kw)
}

/// Resolve struct record name atom
pub fn xar_erl_struct_rec_name(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let key = xar_stbl_resolve_key(raw, env, stbl);
    if key.is_none() {
        xar_erl_atom_ident(raw, kw)
    } else {
        let sl = xar_last_slash_loop(key, 0, key.len(), -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < key.len())) {
            let tm = (&key[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&key[al_wrap((sl + 1))..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            xar_erl_flat_fn_name(mem, tm, kw, stbl)
        } else {
            xar_erl_atom_ident(key, kw)
        }
    }
}

/// Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
pub fn xar_erl_quote_list(xs: Val, kw: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat("[", string_join(reverse(acc), ", "), "]")
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_erl_quote_list(tail(xs), kw, cons(xar_erl_render_quote(head(xs), kw), acc))
    } else {
        let tail_s = xar_erl_render_quote(xs, kw);
        concat("[", string_join(reverse(acc), ", "), " | ", tail_s, "]")
    }
}

/// Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
pub fn xar_erl_render_quote(q: Val, kw: Val) -> Val {
    if q.is_none() {
        "nil"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        q.to_string()
    } else if f64p(q) {
        xar_erl_f64_lit(q)
    } else if stringp(q) {
        xar_erl_escape_str(q)
    } else if symbolp(q) {
        xar_erl_atom_lit(q.to_string(), kw)
    } else if vecp(q) {
        concat("{al_vec, ", xar_erl_quote_list(xar_vec_to_list(q), kw, None), "}")
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            concat("{al_vec, ", xar_erl_quote_list(tail(q), kw, None), "}")
        } else {
            xar_erl_quote_list(q, kw, None)
        }
    } else {
        xar_erl_escape_str(format_sexp(q))
    }
}

/// Quasiquote renderer: handles (unquote x) and (unquote-splicing xs)
pub fn xar_erl_qq_list_has_splice_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (pairp(head(xs)) && symbolp(head(head(xs))) && al_eq(head(head(xs)), sym("unquote-splicing"))) {
        true
    } else {
        xar_erl_qq_list_has_splice_p(tail(xs))
    }
}

/// Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression.
pub fn xar_erl_qq_plain_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (concat("[", string_join(reverse(acc), ", "), "]"), xar_erl_env_used(env))
    } else if pairp(xs) {
        let (s, u1) = xar_erl_render_qq(head(xs), env, stbl);
        xar_erl_qq_plain_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    } else {
        let (ts, u1) = xar_erl_render_qq(xs, env, stbl);
        (concat("[", string_join(reverse(acc), ", "), " | ", ts, "]"), u1)
    }
}

/// Render a quasiquoted list containing `unquote-splicing` by concatenating singleton lists and spliced subexpressions with `++`.
pub fn xar_erl_qq_splice_parts(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (concat("(", string_join(reverse(acc), " ++ "), ")"), xar_erl_env_used(env))
    } else if pairp(xs) {
        let it = head(xs);
        if (pairp(it) && symbolp(head(it)) && al_eq(head(it), sym("unquote-splicing")) && pairp(tail(it))) {
            let (s, u1) = xar_erl_expr(head(tail(it)), env, stbl, None, 0);
            xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
        } else {
            let (s, u1) = xar_erl_render_qq(it, env, stbl);
            xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(concat("[", s, "]"), acc))
        }
    } else {
        let (ts, u1) = xar_erl_render_qq(xs, env, stbl);
        (concat("(", string_join(reverse(cons(ts, acc)), " ++ "), ")"), u1)
    }
}

/// Render a quasiquoted template into Erlang expressions, evaluating unquoted forms directly and splicing with `++`.
pub fn xar_erl_render_qq(q: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    if q.is_none() {
        ("nil", u)
    } else if al_eq(q, true) {
        ("true", u)
    } else if numberp(q) {
        (q.to_string(), u)
    } else if f64p(q) {
        (xar_erl_f64_lit(q), u)
    } else if stringp(q) {
        (xar_erl_escape_str(q), u)
    } else if symbolp(q) {
        (xar_erl_atom_lit(q.to_string(), kw), u)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) {
            xar_erl_expr(head(tail(q)), env, stbl, None, 0)
        } else if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) {
            xar_erl_expr(head(tail(q)), env, stbl, None, 0)
        } else if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            let (ls, u1) = xar_erl_qq_plain_list(tail(q), env, stbl, None);
            (concat("al_vec(", ls, ")"), u1)
        } else if al_truthy(xar_erl_qq_list_has_splice_p(q)) {
            xar_erl_qq_splice_parts(q, env, stbl, None)
        } else {
            xar_erl_qq_plain_list(q, env, stbl, None)
        }
    } else {
        (xar_erl_escape_str(format_sexp(q)), u)
    }
}

/// Return the set of Alien comparison and type-predicate heads guaranteed to evaluate to Erlang `true`/`false`.
pub fn xar_erl_bool_heads() -> Val {
    xar_list_to_set(vec!["<", "<=", ">", ">=", "=", "fx<", "fx<=", "fx>", "fx>=", "fx=", "f64<", "f64>", "f64<=", "f64>=", "f64=", "eq", "equal", "null", "not", "pairp", "symbolp", "numberp", "stringp", "vecp", "f64p", "mapp", "pidp", "has", "map-has", "futurep", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"])
}

/// Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
pub fn xar_erl_static_bool_p(expr: Val, env: Val) -> Val {
    if al_eq(expr, true) {
        true
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else {
        let hn = head(expr).to_string();
        if (!xar_erl_env_rmap(env).get(hn).is_none()) {
            None
        } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
            (if al_truthy(xar_proper_list_p(tail(expr))) { xar_erl_all_static_bool_p(tail(expr), env) } else { None })
        } else {
            xar_erl_bool_heads().contains_key(hn)
        }
    }
}

/// Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
pub fn xar_erl_all_static_bool_p(xs: Val, env: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(xar_erl_static_bool_p(head(xs), env)) {
        xar_erl_all_static_bool_p(tail(xs), env)
    } else {
        None
    }
}

/// Return the set of Alien operators and predicates that translate to legal Erlang `when` guard expressions.
pub fn xar_erl_guard_ops() -> Val {
    xar_list_to_set(vec!["<", "<=", ">", ">=", "=", "fx<", "fx<=", "fx>", "fx>=", "fx=", "f64<", "f64>", "f64<=", "f64>=", "f64=", "eq", "equal", "+", "-", "*", "f64+", "f64-", "f64*", "not", "and", "or", "null", "numberp", "f64p", "pairp", "symbolp", "mapp", "pidp", "vecp", "stringp"])
}

/// Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe.
pub fn xar_erl_guard_args_safe_p(xs: Val, env: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        (if al_truthy(xar_erl_guard_safe_p(head(xs), env)) { xar_erl_guard_args_safe_p(tail(xs), env) } else { None })
    } else {
        None
    }
}

/// Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without violating BEAM guard restrictions.
pub fn xar_erl_guard_safe_p(expr: Val, env: Val) -> Val {
    if (expr.is_none() || al_eq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr)) {
        true
    } else if symbolp(expr) {
        (!xar_erl_env_rmap(env).get(expr.to_string()).is_none())
    } else if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        let args = tail(expr);
        if (hn == "quote") {
            true
        } else if (!xar_erl_env_rmap(env).get(hn).is_none()) {
            None
        } else if ((hn == "null") || (hn == "pairp") || (hn == "vecp")) {
            (if (xar_proper_list_len(args) == 1) { (if al_truthy(xar_atom_expr_p(head(args))) { xar_erl_guard_safe_p(head(args), env) } else { None }) } else { None })
        } else if (xar_erl_guard_ops().contains_key(hn) && al_truthy(xar_proper_list_p(args))) {
            xar_erl_guard_args_safe_p(args, env)
        } else {
            None
        }
    } else {
        None
    }
}

/// Render a boolean condition expression (always evaluates to true/false)
pub fn xar_erl_cond_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (s, u1) = xar_erl_cond(head(xs), env, stbl);
        xar_erl_cond_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    }
}

/// Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
pub fn xar_erl_cond(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_erl_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(local)) && (hn == "not") && (n == 1)) {
        let (s, u1) = xar_erl_cond(head(args), env, stbl);
        (concat("(not ", s, ")"), u1)
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n >= 2)) {
        let (parts, u1) = xar_erl_cond_list(args, env, stbl, None);
        let op = (if (hn == "and") { " andalso " } else { " orelse " });
        (concat("(", string_join(parts, op), ")"), u1)
    } else {
        let (s, u1) = xar_erl_expr(expr, env, stbl, None, 0);
        if al_truthy(xar_erl_static_bool_p(expr, env)) {
            (s, u1)
        } else {
            (concat("al_truthy(", s, ")"), u1)
        }
    }
}

/// Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
pub fn xar_erl_guard_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (s, u1) = xar_erl_guard_expr(head(xs), env, stbl);
        xar_erl_guard_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    }
}

/// Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
/// using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
pub fn xar_erl_guard_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_erl_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(local)) && (hn == "not") && (n == 1)) {
        let (s, u1) = xar_erl_guard_expr(head(args), env, stbl);
        (concat("(not ", s, ")"), u1)
    } else if ((!al_truthy(local)) && (hn == "and") && (n == 0)) {
        ("true", xar_erl_env_used(env))
    } else if ((!al_truthy(local)) && (hn == "or") && (n == 0)) {
        ("false", xar_erl_env_used(env))
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n == 1)) {
        xar_erl_guard_expr(head(args), env, stbl)
    } else if ((!al_truthy(local)) && al_truthy(xar_str_eq2(hn, "and", "or")) && (n >= 2)) {
        let (parts, u1) = xar_erl_guard_expr_list(args, env, stbl, None);
        let op = (if (hn == "and") { " andalso " } else { " orelse " });
        (concat("(", string_join(parts, op), ")"), u1)
    } else {
        let (s, u1) = xar_erl_expr(expr, env, stbl, None, 0);
        if al_truthy(xar_erl_static_bool_p(expr, env)) {
            (s, u1)
        } else {
            (concat("((", s, " =/= nil) andalso (", s, " =/= false))"), u1)
        }
    }
}

/// Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
pub fn xar_erl_pat_expand_list(pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        vec![reverse(acc)]
    } else {
        let alts = xar_erl_expand_or_pat(head(pats));
        xar_erl_pat_expand_list_alts(alts, tail(pats), acc, None)
    }
}

/// Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
pub fn xar_erl_pat_expand_list_alts(alts: Val, rem: Val, acc: Val, out: Val) -> Val {
    if alts.is_none() {
        out
    } else {
        let sub = xar_erl_pat_expand_list(rem, cons(head(alts), acc));
        xar_erl_pat_expand_list_alts(tail(alts), rem, acc, xar_append_fast(out, sub))
    }
}

/// Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
pub fn xar_erl_expand_or_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xar_erl_expand_or_list(tail(xs), xar_append_fast(acc, xar_erl_expand_or_pat(head(xs))))
    }
}

/// Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
pub fn xar_erl_expand_or_pat(pat: Val) -> Val {
    if (!pairp(pat)) {
        vec![pat]
    } else if (symbolp(head(pat)) && (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        vec![pat]
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("or")) && al_truthy(xar_proper_list_p(tail(pat)))) {
        if tail(pat).is_none() {
            vec![sym("_")]
        } else {
            xar_erl_expand_or_list(tail(pat), None)
        }
    } else if (symbolp(head(pat)) && al_truthy(xar_proper_list_p(tail(pat)))) {
        let arg_lists = xar_erl_pat_expand_list(tail(pat), None);
        xar_erl_prepend_head(head(pat), arg_lists, None)
    } else {
        vec![pat]
    }
}

/// Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
pub fn xar_erl_prepend_head(hd: Val, arg_lists: Val, acc: Val) -> Val {
    if arg_lists.is_none() {
        reverse(acc)
    } else {
        xar_erl_prepend_head(hd, tail(arg_lists), cons(cons(hd, head(arg_lists)), acc))
    }
}

/// Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
pub fn xar_erl_pat_list(pats: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val, acc: Val) -> Val {
    if pats.is_none() {
        (reverse(acc), env, pvars)
    } else {
        let (ps, env1, pv1) = xar_erl_render_pat(head(pats), env, stbl, is_adt, pvars);
        xar_erl_pat_list(tail(pats), env1, stbl, is_adt, pv1, cons(ps, acc))
    }
}

/// Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
pub fn xar_erl_pat_struct_fields(fields: Val, args: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val, kw: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        (reverse(acc), env, pvars)
    } else {
        let fname = xar_erl_atom_ident(head(fields).to_string(), kw);
        let apat = head(args);
        if (symbolp(apat) && (apat.to_string() == "_")) {
            xar_erl_pat_struct_fields(tail(fields), tail(args), env, stbl, is_adt, pvars, kw, acc)
        } else {
            let (ps, env1, pv1) = xar_erl_render_pat(apat, env, stbl, is_adt, pvars);
            xar_erl_pat_struct_fields(tail(fields), tail(args), env1, stbl, is_adt, pv1, kw, cons(concat(fname, " = ", ps), acc))
        }
    }
}

/// Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
pub fn xar_erl_render_pat(pat: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    if pat.is_none() {
        ("nil", env, pvars)
    } else if al_eq(pat, true) {
        ((if al_truthy(is_adt) { "_" } else { "true" }), env, pvars)
    } else if numberp(pat) {
        (pat.to_string(), env, pvars)
    } else if f64p(pat) {
        (xar_erl_f64_lit(pat), env, pvars)
    } else if stringp(pat) {
        (xar_erl_escape_str(pat), env, pvars)
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "_") {
            ("_", env, pvars)
        } else if (nm == "nil") {
            ("nil", env, pvars)
        } else if (nm == "t") {
            ((if al_truthy(is_adt) { "_" } else { "true" }), env, pvars)
        } else if al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(nm, env, stbl);
            (concat("{", xar_erl_adt_tag(vmem, kw), "}"), env, pvars)
        } else if (!pvars.get(nm).is_none()) {
            (pvars.get(nm), env, pvars)
        } else {
            let (vnm, env1) = xar_erl_alloc_var(pat, env);
            (vnm, env1, map_put(pvars, nm, vnm))
        }
    } else if (!pairp(pat)) {
        ("_", env, pvars)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        (xar_erl_render_quote((if pairp(tail(pat)) { head(tail(pat)) } else { None }), kw), env, pvars)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        let (els, env1, pv1) = xar_erl_pat_list(tail(pat), env, stbl, is_adt, pvars, None);
        (concat("{al_vec, [", string_join(els, ", "), "]}"), env1, pv1)
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            let (hs, env1, pv1) = xar_erl_render_pat(head(args), env, stbl, is_adt, pvars);
            let (ts, env2, pv2) = xar_erl_render_pat(head(tail(args)), env1, stbl, is_adt, pv1);
            (concat("[", hs, " | ", ts, "]"), env2, pv2)
        } else if (hn == "list") {
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            (concat("[", string_join(els, ", "), "]"), env1, pv1)
        } else if (hn == "vec") {
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            (concat("{al_vec, [", string_join(els, ", "), "]}"), env1, pv1)
        } else if al_truthy(xar_adt_ctor_head_p(hn, env, stbl)) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(hn, env, stbl);
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            let tag = xar_erl_adt_tag(vmem, kw);
            if els.is_none() {
                (concat("{", tag, "}"), env1, pv1)
            } else {
                (concat("{", tag, ", ", string_join(els, ", "), "}"), env1, pv1)
            }
        } else if al_truthy(xar_stbl_has_in_p(hn, env, stbl)) {
            let rname = xar_erl_struct_rec_name(hn, env, stbl);
            let fields = xar_stbl_get_fields_in(hn, env, stbl);
            let (fls, env1, pv1) = xar_erl_pat_struct_fields(fields, args, env, stbl, is_adt, pvars, kw, None);
            (concat("#", rname, "{", string_join(fls, ", "), "}"), env1, pv1)
        } else {
            ("_", env, pvars)
        }
    } else {
        ("_", env, pvars)
    }
}

/// Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
pub fn xar_erl_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else if pairp(xs) {
        let (s, u1) = xar_erl_expr(head(xs), env, stbl, None, 0);
        xar_erl_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    } else {
        let (s, u1) = xar_erl_expr(xs, env, stbl, None, 0);
        (reverse(cons(s, acc)), u1)
    }
}

/// Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
pub fn xar_erl_fold_bin(op: Val, vals: Val, acc: Val) -> Val {
    if vals.is_none() {
        acc
    } else {
        xar_erl_fold_bin(op, tail(vals), concat("(", acc, " ", op, " ", head(vals), ")"))
    }
}

/// Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
pub fn xar_erl_fold_cmp(op: Val, vals: Val, acc: Val) -> Val {
    if (vals.is_none() || tail(vals).is_none()) {
        if acc.is_none() {
            "true"
        } else if tail(acc).is_none() {
            head(acc)
        } else {
            concat("(", string_join(reverse(acc), " andalso "), ")")
        }
    } else {
        xar_erl_fold_cmp(op, tail(vals), cons(concat("(", head(vals), " ", op, " ", head(tail(vals)), ")"), acc))
    }
}

/// Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
pub fn xar_erl_infix_op(hn: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if (hn == "f64/") {
        "/"
    } else if (hn == "fxand") {
        "band"
    } else if (hn == "fxor") {
        "bor"
    } else if (hn == "fxxor") {
        "bxor"
    } else if (hn == "fxshl") {
        "bsl"
    } else if (hn == "fxshr") {
        "bsr"
    } else {
        None
    }
}

/// Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
pub fn xar_erl_cmp_op(hn: Val) -> Val {
    if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "=<"
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "f64=")) {
        "=="
    } else if ((hn == "fx=") || (hn == "eq") || (hn == "equal")) {
        "=:="
    } else {
        None
    }
}

/// Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
pub fn xar_erl_render_seq_items(exprs: Val, env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let is_last = tail(exprs).is_none();
        let (s, u1) = xar_erl_expr(head(exprs), env, stbl, is_last, lvl);
        xar_erl_render_seq_items(tail(exprs), xar_erl_env_with_used(env, u1), stbl, lvl, cons(s, acc))
    }
}

/// Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
pub fn xar_erl_render_body(exprs: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let pad = xar_indent(lvl);
    if exprs.is_none() {
        ("nil", xar_erl_env_used(env))
    } else if tail(exprs).is_none() {
        xar_erl_expr(head(exprs), env, stbl, in_seq, lvl)
    } else {
        let (items, u1) = xar_erl_render_seq_items(exprs, env, stbl, (if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) }), None);
        let sep = concat(",\n", xar_indent((if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) })));
        if al_truthy(in_seq) {
            (string_join(items, sep), u1)
        } else {
            (concat("begin\n", xar_indent(al_wrap((lvl + 1))), string_join(items, sep), "\n", pad, "end"), u1)
        }
    }
}

/// let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
pub fn xar_erl_let_prep(bnds: Val, outer_env: Val, bind_env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), bind_env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (rstr, u1) = xar_erl_expr(rhs, xar_erl_env_with_used(outer_env, xar_erl_env_used(bind_env)), stbl, None, lvl);
        let benv1 = xar_erl_env_with_used(bind_env, u1);
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, benv2) = xar_erl_alloc_var(sym_2, benv1);
        xar_erl_let_prep(tail(bnds), outer_env, benv2, stbl, lvl, cons(concat(nm, " = ", rstr), acc))
    }
}

/// Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
pub fn xar_erl_render_let(bnds: Val, body: Val, is_par: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    if (bnds.is_none() || (!al_truthy(xar_proper_list_p(bnds)))) {
        xar_erl_render_body(body, env, stbl, in_seq, lvl)
    } else {
        let ilvl = (if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) });
        let (assigns, env2) = xar_erl_let_prep(bnds, env, env, stbl, ilvl, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let sep = concat(",\n", pad);
        let cmt = (if al_truthy(is_par) { concat("% par-let\n", pad) } else { "" });
        let seq = concat(cmt, string_join(assigns, sep), sep, bstr);
        if al_truthy(in_seq) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// let* (sequential bindings)
pub fn xar_erl_letstar_loop(bnds: Val, env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (rstr, u1) = xar_erl_expr(rhs, env, stbl, None, lvl);
        let env1 = xar_erl_env_with_used(env, u1);
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_erl_alloc_var(sym_2, env1);
        xar_erl_letstar_loop(tail(bnds), env2, stbl, lvl, cons(concat(nm, " = ", rstr), acc))
    }
}

/// Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
pub fn xar_erl_render_letstar(bnds: Val, body: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    if (bnds.is_none() || (!al_truthy(xar_proper_list_p(bnds)))) {
        xar_erl_render_body(body, env, stbl, in_seq, lvl)
    } else {
        let ilvl = (if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) });
        let (assigns, env2) = xar_erl_letstar_loop(bnds, env, stbl, ilvl, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let sep = concat(",\n", pad);
        let seq = concat(string_join(assigns, sep), sep, bstr);
        if al_truthy(in_seq) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// bind / mv-let (multiple values via {values, A, B, ...})
pub fn xar_erl_bind_vars_loop(vars: Val, env: Val, acc: Val) -> Val {
    if vars.is_none() {
        (reverse(acc), env)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let (nm, env1) = xar_erl_alloc_var(sym_2, env);
        xar_erl_bind_vars_loop(tail(vars), env1, cons(nm, acc))
    }
}

/// Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
pub fn xar_erl_render_mvlet(vars: Val, prod: Val, body: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let ilvl = (if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) });
    let (pstr, u1) = xar_erl_expr(prod, env, stbl, None, ilvl);
    let env1 = xar_erl_env_with_used(env, u1);
    if (vars.is_none() || (!al_truthy(xar_proper_list_p(vars)))) {
        let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let seq = concat("_ = ", pstr, ",\n", pad, bstr);
        if al_truthy(in_seq) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    } else {
        let (vnames, env2) = xar_erl_bind_vars_loop(vars, env1, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let lhs = (if tail(vnames).is_none() { head(vnames) } else { concat("{values, ", string_join(vnames, ", "), "}") });
        let seq = concat(lhs, " = ", pstr, ",\n", pad, bstr);
        if al_truthy(in_seq) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
pub fn xar_erl_fmt_branch(cpad: Val, head_2: Val, bstr: Val, blvl: Val) -> Val {
    if al_truthy(xar_str_contains_p(bstr, "\n")) {
        concat(cpad, head_2, " ->\n", xar_indent(blvl), bstr)
    } else {
        concat(cpad, head_2, " -> ", bstr)
    }
}

/// Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
pub fn xar_erl_render_if(tst: Val, thn: Val, els: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (cstr, u1) = xar_erl_cond(tst, env, stbl);
    let env1 = xar_erl_env_with_used(env, u1);
    let clvl = al_wrap((lvl + 1));
    let blvl = al_wrap((lvl + 2));
    let pad = xar_indent(lvl);
    let cpad = xar_indent(al_wrap((lvl + 1)));
    let (tstr, u2) = xar_erl_expr(thn, env1, stbl, true, blvl);
    let (estr, u3) = xar_erl_expr(els, xar_erl_env_with_used(env1, u2), stbl, true, blvl);
    (concat("case ", cstr, " of\n", xar_erl_fmt_branch(cpad, "true", tstr, blvl), ";\n", xar_erl_fmt_branch(cpad, "false", estr, blvl), "\n", pad, "end"), u3)
}

/// Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
pub fn xar_erl_render_cond_loop(clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    if clauses.is_none() {
        ("nil", xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_cond_loop(rem, env, stbl, lvl)
        } else {
            let test = head(cl);
            let body = tail(cl);
            if (al_eq(test, true) || al_eq(test, sym("else")) || (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true))) {
                if body.is_none() {
                    ("true", xar_erl_env_used(env))
                } else {
                    xar_erl_render_body(body, env, stbl, true, lvl)
                }
            } else if body.is_none() {
                let (ts, u1) = xar_erl_expr(test, env, stbl, None, 0);
                let (vnm, env1) = xar_erl_fresh_tmp("AlCond", xar_erl_env_with_used(env, u1));
                let (rest_s, u2) = xar_erl_render_cond_loop(rem, env1, stbl, al_wrap((lvl + 1)));
                let pad = xar_indent(lvl);
                let cpad = xar_indent(al_wrap((lvl + 1)));
                (concat("case ", ts, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ -> ", rest_s, "\n", pad, "end"), u2)
            } else {
                let (cstr, u1) = xar_erl_cond(test, env, stbl);
                let env1 = xar_erl_env_with_used(env, u1);
                let clvl = al_wrap((lvl + 1));
                let pad = xar_indent(lvl);
                let cpad = xar_indent(al_wrap((lvl + 1)));
                let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, clvl);
                let (rest_s, u3) = xar_erl_render_cond_loop(rem, xar_erl_env_with_used(env1, u2), stbl, clvl);
                (concat("case ", cstr, " of\n", cpad, "true -> ", bstr, ";\n", cpad, "false -> ", rest_s, "\n", pad, "end"), u3)
            }
        }
    }
}

/// and / or in value position (preserves Alien deciding-operand semantics)
pub fn xar_erl_render_andor(hn: Val, args: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        ((if (hn == "and") { "true" } else { "nil" }), xar_erl_env_used(env))
    } else if (n == 1) {
        xar_erl_expr(head(args), env, stbl, None, lvl)
    } else if al_truthy(xar_erl_all_static_bool_p(args, env)) {
        let (parts, u1) = xar_erl_expr_list(args, env, stbl, None);
        let op = (if (hn == "and") { " andalso " } else { " orelse " });
        (concat("(", string_join(parts, op), ")"), u1)
    } else if (hn == "and") {
        let (cstr, u1) = xar_erl_cond(head(args), env, stbl);
        let (rstr, u2) = xar_erl_render_andor(hn, tail(args), xar_erl_env_with_used(env, u1), stbl, lvl);
        (concat("case ", cstr, " of true -> ", rstr, "; false -> nil end"), u2)
    } else {
        let (fstr, u1) = xar_erl_expr(head(args), env, stbl, None, lvl);
        let (vnm, env1) = xar_erl_fresh_tmp("AlOr", xar_erl_env_with_used(env, u1));
        let (rstr, u2) = xar_erl_render_andor(hn, tail(args), env1, stbl, lvl);
        (concat("case ", fstr, " of ", vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, "; _ -> ", rstr, " end"), u2)
    }
}

/// case (Alien multi-key equality dispatch)
pub fn xar_erl_case_guard_list(vnm: Val, keys: Val, kw: Val, acc: Val) -> Val {
    if keys.is_none() {
        string_join(reverse(acc), "; ")
    } else {
        xar_erl_case_guard_list(vnm, tail(keys), kw, cons(concat(vnm, " =:= ", xar_erl_render_quote(head(keys), kw)), acc))
    }
}

/// Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
pub fn xar_erl_render_case_clauses(clauses: Val, env: Val, stbl: Val, lvl: Val, has_def: Val, acc: Val) -> Val {
    if (clauses.is_none() || al_truthy(has_def)) {
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let final_acc = (if al_truthy(has_def) { acc } else { cons(concat(cpad, "_ -> nil"), acc) });
        (reverse(final_acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_case_clauses(rem, env, stbl, lvl, has_def, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let cpad = xar_indent(al_wrap((lvl + 1)));
            let kw = xar_erl_env_kw(env);
            if al_truthy(xar_case_default_p(kpat)) {
                let (bstr, u1) = xar_erl_render_body(body, env, stbl, true, al_wrap((lvl + 1)));
                xar_erl_render_case_clauses(None, xar_erl_env_with_used(env, u1), stbl, lvl, true, cons(concat(cpad, "_ -> ", bstr), acc))
            } else if xar_case_keys(kpat).is_none() {
                xar_erl_render_case_clauses(rem, env, stbl, lvl, None, acc)
            } else {
                let keys = xar_case_keys(kpat);
                if tail(keys).is_none() {
                    let klit = xar_erl_render_quote(head(keys), kw);
                    let (bstr, u1) = xar_erl_render_body(body, env, stbl, true, al_wrap((lvl + 1)));
                    xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env, u1), stbl, lvl, None, cons(concat(cpad, klit, " -> ", bstr), acc))
                } else {
                    let (vnm, env1) = xar_erl_fresh_tmp("AlCase", env);
                    let grd = xar_erl_case_guard_list(vnm, keys, kw, None);
                    let (bstr, u1) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
                    xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env1, u1), stbl, lvl, None, cons(concat(cpad, vnm, " when ", grd, " -> ", bstr), acc))
                }
            }
        }
    }
}

/// Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
pub fn xar_erl_render_case(scrut: Val, clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (sstr, u1) = xar_erl_expr(scrut, env, stbl, None, 0);
    let env1 = xar_erl_env_with_used(env, u1);
    let pad = xar_indent(lvl);
    if clauses.is_none() {
        (concat("begin _ = ", sstr, ", nil end"), u1)
    } else {
        let (cls, u2) = xar_erl_render_case_clauses(clauses, env1, stbl, lvl, None, None);
        (concat("case ", sstr, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u2)
    }
}

/// match (Alien structural/ADT pattern matching with :when guards and or-patterns)
pub fn xar_erl_pat_is_wild_p(pat: Val, env: Val, stbl: Val, is_adt: Val) -> Val {
    if al_eq(pat, sym("_")) {
        true
    } else if al_eq(pat, sym("else")) {
        true
    } else if (al_truthy(is_adt) && al_eq(pat, true)) {
        true
    } else if symbolp(pat) {
        let nm = pat.to_string();
        ((!(nm == "nil")) && ((!(nm == "t")) && (!(al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))))))
    } else {
        None
    }
}

/// Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
pub fn xar_erl_render_match_alts(alts: Val, has_g: Val, guard: Val, body: Val, rem_clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if alts.is_none() {
        (acc, xar_erl_env_used(env))
    } else {
        let pat = head(alts);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (pstr, env1, _pv) = xar_erl_render_pat(pat, env, stbl, is_adt, HashMap::new());
        if (!al_truthy(has_g)) {
            let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons(concat(cpad, pstr, " -> ", bstr), acc))
        } else if al_truthy(xar_erl_guard_safe_p(guard, env1)) {
            let (gstr, u2) = xar_erl_guard_expr(guard, env1, stbl);
            let (bstr, u3) = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons(concat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
        } else {
            let (gstr, u2) = xar_erl_cond(guard, env1, stbl);
            let env2 = xar_erl_env_with_used(env1, u2);
            let (bstr, u3) = xar_erl_render_body(body, env2, stbl, true, al_wrap((lvl + 2)));
            let (vnm, env3) = xar_erl_fresh_tmp("AlVal", xar_erl_env_with_used(env, u3));
            let (fstr, u4) = (if rem_clauses.is_none() { ("nil", xar_erl_env_used(env3)) } else { xar_erl_render_match_on_var(vnm, rem_clauses, env3, stbl, is_adt, al_wrap((lvl + 2))) });
            let pbind = (if (pstr == "_") { vnm } else { concat(pstr, " = ", vnm) });
            let bpad = xar_indent(al_wrap((lvl + 2)));
            let cl_s = concat(cpad, pbind, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end");
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))
        }
    }
}

/// Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
pub fn xar_erl_render_match_clauses(clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, has_wild: Val, acc: Val) -> Val {
    if (clauses.is_none() || al_truthy(has_wild)) {
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let final_acc = (if al_truthy(has_wild) { acc } else { cons(concat(cpad, "_ -> nil"), acc) });
        (reverse(final_acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_match_clauses(rem, env, stbl, is_adt, lvl, has_wild, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            let alts = xar_erl_expand_or_pat(pat);
            let wild_now = (if (!al_truthy(has_g)) { xar_erl_pat_is_wild_p(pat, env, stbl, is_adt) } else { None });
            let (acc1, u1) = xar_erl_render_match_alts(alts, has_g, guard, body, rem, env, stbl, is_adt, lvl, acc);
            xar_erl_render_match_clauses((if al_truthy(wild_now) { None } else { rem }), xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, wild_now, acc1)
        }
    }
}

/// Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
pub fn xar_erl_render_match_on_var(vnm: Val, clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val) -> Val {
    let pad = xar_indent(lvl);
    let (cls, u1) = xar_erl_render_match_clauses(clauses, env, stbl, is_adt, lvl, None, None);
    (concat("case ", vnm, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u1)
}

/// Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
pub fn xar_erl_render_match(scrut: Val, clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (sstr, u1) = xar_erl_expr(scrut, env, stbl, None, 0);
    let env1 = xar_erl_env_with_used(env, u1);
    let pad = xar_indent(lvl);
    if clauses.is_none() {
        (concat("begin _ = ", sstr, ", nil end"), u1)
    } else {
        let is_adt = xar_match_adt_in_p(clauses, env1, stbl);
        let (cls, u2) = xar_erl_render_match_clauses(clauses, env1, stbl, is_adt, lvl, None, None);
        (concat("case ", sstr, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u2)
    }
}

/// recv-match -> native Erlang `receive ... after ... end`!
pub fn xar_erl_find_wild_clause(clauses: Val, env: Val, stbl: Val, is_adt: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let cl = head(clauses);
        if pairp(cl) {
            let (pat, has_g, _g, raw_body) = xar_split_match_clause(cl);
            if ((!al_truthy(has_g)) && al_truthy(xar_erl_pat_is_wild_p(pat, env, stbl, is_adt))) {
                if raw_body.is_none() {
                    vec![None]
                } else {
                    raw_body
                }
            } else {
                xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)
            }
        } else {
            xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)
        }
    }
}

/// Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
pub fn xar_erl_render_recv_alts(alts: Val, has_g: Val, guard: Val, body: Val, wild_body: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if alts.is_none() {
        (acc, xar_erl_env_used(env))
    } else {
        let pat = head(alts);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (pstr, env1, _pv) = xar_erl_render_pat(pat, env, stbl, is_adt, HashMap::new());
        if (!al_truthy(has_g)) {
            let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons(concat(cpad, pstr, " -> ", bstr), acc))
        } else if al_truthy(xar_erl_guard_safe_p(guard, env1)) {
            let (gstr, u2) = xar_erl_guard_expr(guard, env1, stbl);
            let (bstr, u3) = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons(concat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
        } else {
            let (gstr, u2) = xar_erl_cond(guard, env1, stbl);
            let env2 = xar_erl_env_with_used(env1, u2);
            let (bstr, u3) = xar_erl_render_body(body, env2, stbl, true, al_wrap((lvl + 2)));
            let (fstr, u4) = (if (!wild_body.is_none()) { xar_erl_render_body(wild_body, xar_erl_env_with_used(env, u3), stbl, true, al_wrap((lvl + 2))) } else { ("error(invalid_message)", u3) });
            let bpad = xar_indent(al_wrap((lvl + 2)));
            let cl_s = concat(cpad, pstr, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end");
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))
        }
    }
}

/// Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
pub fn xar_erl_render_recv_clauses(clauses: Val, wild_body: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_recv_clauses(rem, wild_body, env, stbl, is_adt, lvl, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            let alts = xar_erl_expand_or_pat(pat);
            let (acc1, u1) = xar_erl_render_recv_alts(alts, has_g, guard, body, wild_body, env, stbl, is_adt, lvl, acc);
            xar_erl_render_recv_clauses(rem, wild_body, xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, acc1)
        }
    }
}

/// Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
pub fn xar_erl_render_recv_match(args: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(args, None);
    if (pcls.is_none() && (!al_truthy(has_after))) {
        ("nil", xar_erl_env_used(env))
    } else {
        let is_adt = xar_match_adt_in_p(pcls, env, stbl);
        let wild_body = xar_erl_find_wild_clause(pcls, env, stbl, is_adt);
        let pad = xar_indent(lvl);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (cls, u1) = xar_erl_render_recv_clauses(pcls, wild_body, env, stbl, is_adt, lvl, None);
        let env1 = xar_erl_env_with_used(env, u1);
        let pstr = (if cls.is_none() { "" } else { concat("\n", string_join(cls, ";\n")) });
        if (!al_truthy(has_after)) {
            (concat("receive", pstr, "\n", pad, "end"), u1)
        } else {
            let (tstr, u2) = xar_erl_expr(to_e, env1, stbl, None, 0);
            let (astr, u3) = xar_erl_render_body(abody, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            (concat("receive", pstr, "\n", pad, "after ", tstr, " ->\n", cpad, astr, "\n", pad, "end"), u3)
        }
    }
}

/// Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
pub fn xar_erl_map_pairs(vals: XarStrList, acc: XarStrList) -> XarStrList {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), "nil");
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        xar_erl_map_pairs(rem, cons(concat(k, " => ", v), acc))
    }
}

/// Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
pub fn xar_erl_render_spawn(args: Val, env: Val, stbl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        ("spawn(fun() -> nil end)", xar_erl_env_used(env))
    } else if (n == 1) {
        let fn_e = head(args);
        if (symbolp(fn_e) && xar_erl_env_rmap(env).get(fn_e.to_string()).is_none()) {
            (concat("spawn(fun() -> ", xar_erl_resolve_call_target(fn_e.to_string(), env, stbl), "() end)"), xar_erl_env_used(env))
        } else {
            let (fs, u1) = xar_erl_expr(fn_e, env, stbl, None, 0);
            (concat("spawn(fun() -> (", fs, ")() end)"), u1)
        }
    } else {
        let fn_e = head(args);
        let alst = head(tail(args));
        if (pairp(alst) && symbolp(head(alst)) && al_eq(head(alst), sym("list")) && al_truthy(xar_proper_list_p(tail(alst)))) {
            let (avals, u1) = xar_erl_expr_list(tail(alst), env, stbl, None);
            if (symbolp(fn_e) && xar_erl_env_rmap(env).get(fn_e.to_string()).is_none()) {
                (concat("spawn(fun() -> ", xar_erl_resolve_call_target(fn_e.to_string(), env, stbl), "(", string_join(avals, ", "), ") end)"), u1)
            } else {
                let (fs, u2) = xar_erl_expr(fn_e, xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("spawn(fun() -> (", fs, ")(", string_join(avals, ", "), ") end)"), u2)
            }
        } else {
            let (fs, u1) = xar_erl_expr(fn_e, env, stbl, None, 0);
            let (as_, u2) = xar_erl_expr(alst, xar_erl_env_with_used(env, u1), stbl, None, 0);
            (concat("spawn(fun() -> al_apply(", fs, ", ", as_, ") end)"), u2)
        }
    }
}

/// Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
pub fn xar_erl_expr(expr: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    if expr.is_none() {
        ("nil", u)
    } else if al_eq(expr, true) {
        ("true", u)
    } else if numberp(expr) {
        (expr.to_string(), u)
    } else if f64p(expr) {
        (xar_erl_f64_lit(expr), u)
    } else if stringp(expr) {
        (xar_erl_escape_str(expr), u)
    } else if symbolp(expr) {
        let raw = expr.to_string();
        let lhit = xar_erl_env_rmap(env).get(raw);
        if (!lhit.is_none()) {
            (lhit, u)
        } else if (raw == "nil") {
            ("nil", u)
        } else if (raw == "t") {
            ("true", u)
        } else if al_truthy(xar_adt_zero_field_in_p(expr, env, stbl)) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(raw, env, stbl);
            (concat("{", xar_erl_adt_tag(vmem, kw), "}"), u)
        } else if (!(xar_erl_lookup_var_def(raw, env)).is_none()) {
            (concat(xar_erl_lookup_var_def(raw, env), "()"), u)
        } else if (!(xar_erl_lookup_fun_entry(raw, env, stbl)).is_none()) {
            let fe = xar_erl_lookup_fun_entry(raw, env, stbl);
            (concat("fun ", head(fe), "/", tail(fe).to_string()), u)
        } else {
            (xar_erl_atom_lit(raw, kw), u)
        }
    } else if (!pairp(expr)) {
        (xar_erl_escape_str(format_sexp(expr)), u)
    } else if (!symbolp(head(expr))) {
        let (fs, u1) = xar_erl_expr(head(expr), env, stbl, None, 0);
        let (avals, u2) = xar_erl_expr_list(tail(expr), xar_erl_env_with_used(env, u1), stbl, None);
        (concat("(", fs, ")(", string_join(avals, ", "), ")"), u2)
    } else {
        xar_erl_call_expr(expr, env, stbl, in_seq, lvl)
    }
}

/// Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
pub fn xar_erl_call_expr(expr: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    let lhit = xar_erl_env_rmap(env).get(hn);
    if ((!al_truthy(xar_special_head_p(hn))) && (!lhit.is_none())) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat(lhit, "(", string_join(avals, ", "), ")"), u1)
    } else if (hn == "quote") {
        ((if pairp(args) { xar_erl_render_quote(head(args), kw) } else { "nil" }), u)
    } else if (hn == "quasiquote") {
        if pairp(args) {
            xar_erl_render_qq(head(args), env, stbl)
        } else {
            ("nil", u)
        }
    } else if (hn == "__xa_vec_lit") {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_vec([", string_join(avals, ", "), "])"), u1)
    } else if (hn == "->>") {
        xar_erl_expr(xar_desugar_thread(args, env), env, stbl, in_seq, lvl)
    } else if (hn == "if") {
        if (n < 2) {
            ("nil", u)
        } else {
            xar_erl_render_if(head(args), head(tail(args)), (if (n >= 3) { head(tail(tail(args))) } else { None }), env, stbl, lvl)
        }
    } else if (hn == "cond") {
        xar_erl_render_cond_loop(args, env, stbl, lvl)
    } else if al_truthy(xar_str_eq2(hn, "and", "or")) {
        xar_erl_render_andor(hn, args, env, stbl, lvl)
    } else if ((hn == "not") && (n == 1)) {
        let (s, u1) = xar_erl_cond(head(args), env, stbl);
        (concat("(not ", s, ")"), u1)
    } else if al_truthy(xar_str_eq2(hn, "let", "par-let")) {
        if (!pairp(args)) {
            ("nil", u)
        } else {
            xar_erl_render_let(head(args), (if tail(args).is_none() { vec![None] } else { tail(args) }), (hn == "par-let"), env, stbl, in_seq, lvl)
        }
    } else if (hn == "let*") {
        if (!pairp(args)) {
            ("nil", u)
        } else {
            xar_erl_render_letstar(head(args), (if tail(args).is_none() { vec![None] } else { tail(args) }), env, stbl, in_seq, lvl)
        }
    } else if al_truthy(xar_str_eq2(hn, "bind", "mv-let")) {
        if (n < 2) {
            ("nil", u)
        } else {
            xar_erl_render_mvlet(head(args), head(tail(args)), (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) }), env, stbl, in_seq, lvl)
        }
    } else if (hn == "progn") {
        xar_erl_render_body(args, env, stbl, in_seq, lvl)
    } else if (hn == "with-arena") {
        let ilvl = (if al_truthy(in_seq) { lvl } else { al_wrap((lvl + 1)) });
        let (bstr, u1) = xar_erl_render_body(args, env, stbl, true, ilvl);
        if al_truthy(in_seq) {
            (concat("% with-arena\n", xar_indent(ilvl), bstr), u1)
        } else {
            (concat("begin\n", xar_indent(ilvl), "% with-arena\n", xar_indent(ilvl), bstr, "\n", xar_indent(lvl), "end"), u1)
        }
    } else if (hn == "case") {
        if (!pairp(args)) {
            ("nil", u)
        } else {
            xar_erl_render_case(head(args), tail(args), env, stbl, lvl)
        }
    } else if (hn == "match") {
        if (!pairp(args)) {
            ("nil", u)
        } else {
            xar_erl_render_match(head(args), tail(args), env, stbl, lvl)
        }
    } else if ((hn == "self") && (n == 0)) {
        ("self()", u)
    } else if (hn == "spawn") {
        xar_erl_render_spawn(args, env, stbl)
    } else if ((hn == "send") && (n == 2)) {
        let (p, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (m, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("(", p, " ! ", m, ")"), u2)
    } else if ((hn == "recv") && (n == 0)) {
        let (mv, env1) = xar_erl_fresh_tmp("AlMsg", env);
        (concat("receive ", mv, " -> ", mv, " end"), xar_erl_env_used(env1))
    } else if ((hn == "recv-timeout") && (n == 1)) {
        let (ms, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (mv, env1) = xar_erl_fresh_tmp("AlMsg", xar_erl_env_with_used(env, u1));
        (concat("receive ", mv, " -> ", mv, " after ", ms, " -> nil end"), xar_erl_env_used(env1))
    } else if (hn == "recv-match") {
        xar_erl_render_recv_match(args, env, stbl, lvl)
    } else if (hn == "lambda") {
        let params = (if pairp(args) { head(args) } else { None });
        let body = (if (pairp(args) && pairp(tail(args))) { tail(args) } else { vec![None] });
        let (pnames, _pt, _pr, _pu, env1) = xar_erl_bind_params_ex(params, env, stbl, None, None, None, None);
        let (bstr, u1) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
        (concat("fun(", string_join(pnames, ", "), ") -> ", bstr, " end"), u1)
    } else if ((hn == "funcall") && (n >= 1)) {
        let (fs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (avals, u2) = xar_erl_expr_list(tail(args), xar_erl_env_with_used(env, u1), stbl, None);
        let fcall = (if (symbolp(head(args)) && (!xar_erl_env_rmap(env).get(head(args).to_string()).is_none())) { fs } else { concat("(", fs, ")") });
        (concat(fcall, "(", string_join(avals, ", "), ")"), u2)
    } else if ((hn == "apply") && (n == 2)) {
        let (fs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (as_, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("al_apply(", fs, ", ", as_, ")"), u2)
    } else if (hn == "values") {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        if avals.is_none() {
            ("{values}", u1)
        } else if tail(avals).is_none() {
            (head(avals), u1)
        } else {
            (concat("{values, ", string_join(avals, ", "), "}"), u1)
        }
    } else if (hn == "error") {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        if avals.is_none() {
            ("error(alien_error)", u1)
        } else if tail(avals).is_none() {
            (concat("error(", head(avals), ")"), u1)
        } else {
            (concat("error({", string_join(avals, ", "), "})"), u1)
        }
    } else if (hn == "catch-return") {
        let cbody = (if args.is_none() { vec![None] } else { args });
        let (bstr, u1) = xar_erl_render_body(cbody, env, stbl, true, al_wrap((lvl + 1)));
        let (rv, env1) = xar_erl_fresh_tmp("AlRv", xar_erl_env_with_used(env, u1));
        let pad = xar_indent(lvl);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        (concat("try\n", cpad, bstr, "\n", pad, "catch\n", cpad, "throw:{al_return, ", rv, "} -> ", rv, "\n", pad, "end"), xar_erl_env_used(env1))
    } else if (hn == "return-val") {
        let (vstr, u1) = (if args.is_none() { ("nil", u) } else { xar_erl_expr(head(args), env, stbl, None, 0) });
        (concat("throw({al_return, ", vstr, "})"), u1)
    } else if ((hn == "future") && (n >= 1)) {
        let (bstr, u1) = xar_erl_render_body(args, env, stbl, true, al_wrap((lvl + 1)));
        (concat("al_future(fun() -> ", bstr, " end)"), u1)
    } else if ((hn == "force") && (n == 1)) {
        let (fs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_force(", fs, ")"), u1)
    } else if ((hn == "futurep") && (n == 1)) {
        let (xs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        if al_truthy(xar_atom_expr_p(head(args))) {
            (concat("(is_tuple(", xs, ") andalso element(1, ", xs, ") =:= al_future)"), u1)
        } else {
            (concat("al_futurep(", xs, ")"), u1)
        }
    } else if ((hn == "xa-try") && (n == 1)) {
        let (ts, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_try(", ts, ")"), u1)
    } else if ((hn == "setq") && (n == 2) && symbolp(head(args))) {
        let katom = xar_erl_atom_lit(head(args).to_string(), kw);
        let (vs, u1) = xar_erl_expr(head(tail(args)), env, stbl, None, 0);
        let (tv, env1) = xar_erl_fresh_tmp("AlSet", xar_erl_env_with_used(env, u1));
        (concat("begin ", tv, " = ", vs, ", _ = put(", katom, ", ", tv, "), ", tv, " end"), xar_erl_env_used(env1))
    } else if ((hn == "while") && (n >= 1)) {
        let (cs, u1) = xar_erl_cond(head(args), env, stbl);
        let (bs, u2) = xar_erl_render_body((if tail(args).is_none() { vec![None] } else { tail(args) }), xar_erl_env_with_used(env, u1), stbl, true, al_wrap((lvl + 1)));
        (concat("al_while(fun() -> ", cs, " end, fun() -> ", bs, " end)"), u2)
    } else if (al_truthy(xar_str_eq2(hn, "/", "fx/")) && (n >= 2)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        let res = xar_render_helper_fold("al_div", tail(avals), head(avals));
        ((if (hn == "fx/") { concat("al_wrap(", res, ")") } else { res }), u1)
    } else if (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) && (n >= 2)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (xar_render_helper_fold("al_mod", tail(avals), head(avals)), u1)
    } else if (!xar_erl_infix_op(hn).is_none()) {
        let op = xar_erl_infix_op(hn);
        let wrap = xar_fx_wrap_op_p(hn);
        if (n == 0) {
            if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
                ("0", u)
            } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
                ("1", u)
            } else {
                ("0", u)
            }
        } else if (n == 1) {
            let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
            if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
                let r = concat("(-", xar_wrap_recv(a0), ")");
                ((if al_truthy(wrap) { concat("al_wrap(", r, ")") } else { r }), u1)
            } else {
                (a0, u1)
            }
        } else {
            let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
            let r = xar_erl_fold_bin(op, tail(avals), head(avals));
            ((if al_truthy(wrap) { concat("al_wrap(", r, ")") } else { r }), u1)
        }
    } else if (!xar_erl_cmp_op(hn).is_none()) {
        let op = xar_erl_cmp_op(hn);
        if (n < 2) {
            ("true", u)
        } else {
            let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
            (xar_erl_fold_cmp(op, avals, None), u1)
        }
    } else if ((hn == "null") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        if al_truthy(xar_atom_expr_p(head(args))) {
            (concat("(", a0, " =:= nil orelse ", a0, " =:= [])"), u1)
        } else {
            (concat("al_null(", a0, ")"), u1)
        }
    } else if ((hn == "pairp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        if al_truthy(xar_atom_expr_p(head(args))) {
            (concat("(is_list(", a0, ") andalso ", a0, " =/= [])"), u1)
        } else {
            (concat("al_pairp(", a0, ")"), u1)
        }
    } else if ((hn == "numberp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_number(", a0, ")"), u1)
    } else if ((hn == "f64p") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_float(", a0, ")"), u1)
    } else if ((hn == "symbolp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_atom(", a0, ")"), u1)
    } else if ((hn == "stringp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_list(", a0, ")"), u1)
    } else if ((hn == "mapp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_map(", a0, ")"), u1)
    } else if ((hn == "pidp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("is_pid(", a0, ")"), u1)
    } else if ((hn == "pvecp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_vecp(", a0, ")"), u1)
    } else if (((hn == "vecp") || (hn == "i64-vecp") || (hn == "f64-vecp") || (hn == "f32-vecp") || (hn == "i32-vecp") || (hn == "u8-vecp")) && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        if al_truthy(xar_atom_expr_p(head(args))) {
            (concat("(is_tuple(", a0, ") andalso element(1, ", a0, ") =:= al_vec)"), u1)
        } else {
            (concat("al_vecp(", a0, ")"), u1)
        }
    } else if ((hn == "cons") && (n == 2)) {
        let (h, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        if head(tail(args)).is_none() {
            (concat("[", h, "]"), u1)
        } else {
            let (tl, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
            (concat("[", h, " | ", tl, "]"), u2)
        }
    } else if ((hn == "car") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_car(", a0, ")"), u1)
    } else if ((hn == "cdr") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_cdr(", a0, ")"), u1)
    } else if ((hn == "cadr") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_car(al_cdr(", a0, "))"), u1)
    } else if ((hn == "cddr") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_cdr(al_cdr(", a0, "))"), u1)
    } else if (hn == "list") {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("[", string_join(avals, ", "), "]"), u1)
    } else if (hn == "vec") {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_vec([", string_join(avals, ", "), "])"), u1)
    } else if ((hn == "nth") && (n == 2)) {
        let (i, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (xs, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("al_nth(", i, ", ", xs, ")"), u2)
    } else if ((hn == "reverse") && (n == 1)) {
        let (xs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("lists:reverse(", xs, ")"), u1)
    } else if ((hn == "append") && (n == 2)) {
        let (a, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (b, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("(", a, " ++ ", b, ")"), u2)
    } else if ((hn == "make-map") && (n == 0)) {
        ("#{}", u)
    } else if (hn == "map") {
        if args.is_none() {
            ("#{}", u)
        } else {
            let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
            (concat("#{", string_join(xar_erl_map_pairs(avals, None), ", "), "}"), u1)
        }
    } else if (al_truthy(xar_str_eq2(hn, "map-get", "get")) && (n == 2)) {
        let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("maps:get(", k, ", ", m, ", nil)"), u2)
    } else if (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) && (n == 3)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_map_get_or(", string_join(avals, ", "), ")"), u1)
    } else if (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_vec_get_or(", string_join(avals, ", "), ")"), u1)
    } else if ((hn == "list-head-or") && (n == 2)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_list_head_or(", string_join(avals, ", "), ")"), u1)
    } else if ((hn == "try-parse-lisp") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_try_parse_lisp(", a0, ")"), u1)
    } else if (al_truthy(xar_str_eq2(hn, "map-has", "has")) && (n == 2)) {
        let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("maps:is_key(", k, ", ", m, ")"), u2)
    } else if ((hn == "map-put") && (n == 3)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("maps:put(", head(tail(avals)), ", ", head(tail(tail(avals))), ", ", head(avals), ")"), u1)
    } else if ((hn == "put") && (n == 3)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_put(", string_join(avals, ", "), ")"), u1)
    } else if (al_truthy(xar_str_eq2(hn, "map-del", "del")) && (n == 2)) {
        let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("maps:remove(", k, ", ", m, ")"), u2)
    } else if ((hn == "map-keys") && (n == 1)) {
        let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("maps:keys(", m, ")"), u1)
    } else if al_truthy(xar_str_eq2(hn, "string-append", "cat")) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        if avals.is_none() {
            ("\"\"", u1)
        } else if tail(avals).is_none() {
            (head(avals), u1)
        } else {
            (concat("(", string_join(avals, " ++ "), ")"), u1)
        }
    } else if ((hn == "str") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_str(", a0, ")"), u1)
    } else if ((hn == "int") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_int(", a0, ")"), u1)
    } else if ((hn == "f64") && (n == 1)) {
        if numberp(head(args)) {
            (concat(head(args).to_string(), ".0"), u)
        } else {
            let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
            (concat("al_f64(", a0, ")"), u1)
        }
    } else if ((hn == "f64->int") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("trunc(", a0, ")"), u1)
    } else if (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_sym(", a0, ")"), u1)
    } else if ((hn == "string-downcase") && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("string:lowercase(", a0, ")"), u1)
    } else if (((hn == "string-length") || (hn == "vec-len") || (hn == "pvec-len") || (hn == "map-len") || (hn == "length") || (hn == "slice-len") || (hn == "i64-vec-len") || (hn == "f32-vec-len") || (hn == "i32-vec-len") || (hn == "u8-vec-len") || (hn == "len")) && (n == 1)) {
        let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_len(", a0, ")"), u1)
    } else if (((hn == "at") || (hn == "vec-ref") || (hn == "pvec-ref") || (hn == "char-code-at") || (hn == "byte") || (hn == "i64-vec-ref") || (hn == "f32-vec-ref") || (hn == "i32-vec-ref") || (hn == "u8-vec-ref")) && (n == 2)) {
        let (v, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (i, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("al_at(", v, ", ", i, ")"), u2)
    } else if (((hn == "sub") || (hn == "slice") || (hn == "substring")) && (n == 3)) {
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat("al_sub(", string_join(avals, ", "), ")"), u1)
    } else if (((hn == "i64-vec-from-list") || (hn == "f32-vec-from-list") || (hn == "i32-vec-from-list") || (hn == "u8-vec-from-list")) && (n == 1)) {
        let (xs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_vec(", xs, ")"), u1)
    } else if (((hn == "i64-vec-make") || (hn == "f32-vec-make") || (hn == "i32-vec-make") || (hn == "u8-vec-make")) && (n == 2)) {
        let (cnt, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        let (fill, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
        (concat("al_vec(lists:duplicate(", cnt, ", ", fill, "))"), u2)
    } else if (((hn == "i64-vec-sum") || (hn == "f64-vec-sum") || (hn == "f32-vec-sum") || (hn == "i32-vec-sum") || (hn == "u8-vec-sum")) && (n == 1)) {
        let (v, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
        (concat("al_vec_sum(", v, ")"), u1)
    } else if al_truthy(xar_adt_ctor_head_p(hn, env, stbl)) {
        let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(hn, env, stbl);
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        let tag = xar_erl_adt_tag(vmem, kw);
        if avals.is_none() {
            (concat("{", tag, "}"), u1)
        } else {
            (concat("{", tag, ", ", string_join(avals, ", "), "}"), u1)
        }
    } else {
        let target = xar_erl_resolve_call_target(hn, env, stbl);
        let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
        (concat(target, "(", string_join(avals, ", "), ")"), u1)
    }
}

/// Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
pub fn xar_erl_render_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (cs, u1) = xar_erl_cond(head(exprs), env, stbl);
        xar_erl_render_asserts(tail(exprs), kind, xar_erl_env_with_used(env, u1), stbl, cons(concat("    al_assert(", cs, ", \"", kind, "\")"), acc))
    }
}

/// Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
pub fn xar_erl_render_decreases(decs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if decs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (es, _u) = xar_erl_expr(head(decs), env, stbl, None, 0);
        xar_erl_render_decreases(tail(decs), env, stbl, cons(concat("    % decreases: ", xar_sanitize_comment(es, None), "\n"), acc))
    }
}

/// Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
pub fn xar_erl_fmt_spec_params(ptypes: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_erl_fmt_spec_params(tail(ptypes), cons((if head(ptypes).is_none() { "any()" } else { head(ptypes) }), acc))
    }
}

/// Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
pub fn xar_erl_has_any_type_p(ptypes: Val) -> Val {
    if ptypes.is_none() {
        None
    } else if (!head(ptypes).is_none()) {
        true
    } else {
        xar_erl_has_any_type_p(tail(ptypes))
    }
}

/// Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
pub fn xar_erl_render_defun(form: Val, is_local: Val, is_macro: Val, env0: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_fn_sym, raw_fn, tparams) = xar_split_fn_hdr(head(tail(form)));
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_erl_env_kw(env0);
    let cm = xar_erl_env_curmod(env0);
    let fn_name = xar_erl_flat_fn_name(raw_fn, cm, kw, stbl);
    let mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0)));
    let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let ann = (if al_truthy(annotate) { xar_erl_annotate_line(form) } else { "" });
    let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ex(rest);
    let (ret_ty_expr, has_rpred, rpred) = (if al_truthy(has_ret) { xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) } else { (None, None, None) });
    let fn_env0 = xar_erl_env_make(HashMap::new(), HashMap::new(), kw, cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0), xar_erl_env_funs(env0), xar_erl_env_vars(env0));
    let (pnames, ptypes, param_reqs, uniq_ps, env1) = xar_erl_bind_params_ex(params, fn_env0, stbl_tp, None, None, None, None);
    let reqs = xar_append_fast(param_reqs, reqs0);
    let ens = (if al_truthy(has_rpred) { cons(rpred, ens0) } else { ens0 });
    let ret_ty = (if al_truthy(has_ret) { xar_erl_render_type(ret_ty_expr, env1, stbl_tp, tpset) } else { None });
    let uniq_all = (if (al_truthy(has_ret) && al_truthy(xar_ty_is_unique_p(ret_ty_expr))) { xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())]) } else { uniq_ps });
    let spec_cmt = (if (al_truthy(has_ret) || al_truthy(xar_erl_has_any_type_p(ptypes))) { concat("% -spec ", fn_name, "(", xar_erl_fmt_spec_params(ptypes, None), ") -> ", (if al_truthy(has_ret) { ret_ty } else { "any()" }), ".\n") } else { "" });
    let loc_cmt = (if al_truthy(is_macro) { "% @macro\n" } else { (if al_truthy(is_local) { "% local\n" } else { "" }) });
    let cap_cmt = (if al_truthy(has_cap) { concat("% !caps: ", xar_sanitize_comment(xar_fmt_cap_spec(cap_spec), None), "\n") } else { "" });
    let uniq_cmt = (if uniq_all.is_none() { "" } else { concat("% !unique: ", xar_sanitize_comment(string_join(uniq_all, ", "), None), "\n") });
    let dec_s = xar_erl_render_decreases(decs, env1, stbl_tp, None);
    let (req_lines, u1) = xar_erl_render_asserts(reqs, "requires", env1, stbl_tp, None);
    let env2 = xar_erl_env_with_used(env1, u1);
    let req_pfx = (if req_lines.is_none() { "" } else { concat(string_join(req_lines, ",\n"), ",\n") });
    if ens.is_none() {
        let (bstr, _u2) = xar_erl_render_body(body, env2, stbl_tp, true, 1);
        concat(ann, doc, loc_cmt, cap_cmt, uniq_cmt, spec_cmt, fn_name, "(", string_join(pnames, ", "), ") ->\n", dec_s, req_pfx, "    ", bstr, ".\n\n")
    } else {
        let (rvar, env3) = xar_erl_fresh_tmp("Result", env2);
        let (bstr, u2) = xar_erl_render_body(body, env3, stbl_tp, None, 1);
        let ens_env = xar_erl_env_make(map_put(xar_erl_env_rmap(env3), "result", rvar), u2, kw, cm, xar_erl_env_aliases(env3), xar_erl_env_unqual(env3), xar_erl_env_funs(env3), xar_erl_env_vars(env3));
        let (ens_lines, _u3) = xar_erl_render_asserts(ens, "ensures", ens_env, stbl_tp, None);
        concat(ann, doc, loc_cmt, cap_cmt, uniq_cmt, spec_cmt, fn_name, "(", string_join(pnames, ", "), ") ->\n", dec_s, req_pfx, "    ", rvar, " = ", bstr, ",\n", string_join(ens_lines, ",\n"), ",\n", "    ", rvar, ".\n\n")
    }
}

/// Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
pub fn xar_erl_struct_field_atoms(fields: Val, kw: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (fsym, _ht, _ty) = xar_split_typed_item(head(fields));
        xar_erl_struct_field_atoms(tail(fields), kw, cons(xar_erl_atom_ident(fsym.to_string(), kw), acc))
    }
}

/// Build Erlang constructor variable names and `field = Var` record initializer pairs from a struct's field atoms.
pub fn xar_erl_struct_ctor_args(fatoms: Val, acc_v: Val, acc_p: Val) -> Val {
    if fatoms.is_none() {
        (reverse(acc_v), reverse(acc_p))
    } else {
        let fa = head(fatoms);
        let vn = xar_erl_var_base(fa);
        xar_erl_struct_ctor_args(tail(fatoms), cons(vn, acc_v), cons(concat(fa, " = ", vn), acc_p))
    }
}

/// Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an Erlang `-record`.
pub fn xar_erl_struct_field_helpers(rname: Val, sraw: Val, curmod: Val, fatoms: Val, kw: Val, stbl: Val, funs: Val, acc: Val) -> Val {
    if fatoms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let fa = head(fatoms);
        let gfn = xar_erl_flat_fn_name(concat(sraw, "-", fa), curmod, kw, stbl);
        let wfn = xar_erl_flat_fn_name(concat(sraw, "-with-", fa), curmod, kw, stbl);
        let gline = (if funs.contains_key(concat("__def_", gfn, "/1")) { "" } else { concat(gfn, "(#", rname, "{", fa, " = Val}) -> Val.\n") });
        let wline = (if funs.contains_key(concat("__def_", wfn, "/2")) { "" } else { concat(wfn, "(Rec, Val) -> Rec#", rname, "{", fa, " = Val}.\n") });
        xar_erl_struct_field_helpers(rname, sraw, curmod, tail(fatoms), kw, stbl, funs, cons(concat(gline, wline), acc))
    }
}

/// Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding `make_*`, `*_p`, getter, and updater helpers.
pub fn xar_erl_render_struct(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let rname = xar_erl_flat_fn_name(sname_raw, cm, kw, stbl);
    let mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env), xar_erl_env_unqual(env)));
    let fields = xar_struct_fields_ctx(form, stbl, xar_tparam_strs_to_set(tparams, HashMap::new()), mod_ctx);
    let fatoms = xar_erl_struct_field_atoms(fields, kw, None);
    let ann = (if al_truthy(annotate) { xar_erl_annotate_line(form) } else { "" });
    let rec_decl = concat(ann, doc, "-record(", rname, ", {", string_join(fatoms, ", "), "}).\n\n");
    let funs = xar_erl_env_funs(env);
    let nfields = xar_proper_list_len(fatoms);
    let mk_fn = xar_erl_flat_fn_name(concat("make-", sname_raw), cm, kw, stbl);
    let p_fn = xar_erl_flat_fn_name(concat(sname_raw, "-p"), cm, kw, stbl);
    let (vargs, fpairs) = xar_erl_struct_ctor_args(fatoms, None, None);
    let mk_line = (if funs.contains_key(concat("__def_", mk_fn, "/", nfields.to_string())) { "" } else { concat(mk_fn, "(", string_join(vargs, ", "), ") -> #", rname, "{", string_join(fpairs, ", "), "}.\n") });
    let p_line = (if funs.contains_key(concat("__def_", p_fn, "/1")) { "" } else { concat(p_fn, "(X) -> is_record(X, ", rname, ").\n") });
    let flines = xar_erl_struct_field_helpers(rname, sname_raw, cm, fatoms, kw, stbl, funs, None);
    let hblock = concat(mk_line, p_line, flines);
    (rec_decl, (if (hblock.len() == 0) { "" } else { concat(hblock, "\n") }))
}

/// Data ADT -> tagged tuple -type comment/spec
pub fn xar_erl_data_var_type(v: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    if symbolp(v) {
        concat("{", xar_erl_adt_tag(v.to_string(), kw), "}")
    } else {
        let vraw = head(v).to_string();
        let tag = xar_erl_adt_tag(vraw, kw);
        let ftys = xar_erl_data_field_types(tail(v), env, stbl, tpset, None);
        if ftys.is_none() {
            concat("{", tag, "}")
        } else {
            concat("{", tag, ", ", string_join(ftys, ", "), "}")
        }
    }
}

/// Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
pub fn xar_erl_data_field_types(fields: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (_fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        xar_erl_data_field_types(tail(fields), env, stbl, tpset, cons((if al_truthy(has_ty) { xar_erl_render_type(ty, env, stbl, tpset) } else { "any()" }), acc))
    }
}

/// Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
pub fn xar_erl_data_variants_types(vs: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if vs.is_none() {
        reverse(acc)
    } else {
        xar_erl_data_variants_types(tail(vs), env, stbl, tpset, cons(xar_erl_data_var_type(head(vs), env, stbl, tpset), acc))
    }
}

/// Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
pub fn xar_erl_tparams_vars(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        xar_erl_tparams_vars(tail(tps), cons(xar_erl_tvar_name(head(tps)), acc))
    }
}

/// Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
pub fn xar_erl_render_data(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl);
    let tpset = xar_tparam_strs_to_set(tparams, HashMap::new());
    let tvars = xar_erl_tparams_vars(tparams, None);
    let vstrs = xar_erl_data_variants_types(tail(tail(form)), env, stbl, tpset, None);
    let ann = (if al_truthy(annotate) { xar_erl_annotate_line(form) } else { "" });
    let rhs = (if vstrs.is_none() { "none()" } else { string_join(vstrs, " | ") });
    concat(ann, doc, "%% -type ", tatom, "(", string_join(tvars, ", "), ") :: ", rhs, ".\n\n")
}

/// Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
pub fn xar_erl_prim_type_p(nm: Val) -> Val {
    ((nm == "i64") || ((nm == "int") || ((nm == "fixnum") || ((nm == "f64") || ((nm == "float") || ((nm == "bool") || ((nm == "boolean") || ((nm == "str") || ((nm == "string") || ((nm == "slice") || ((nm == "sym") || ((nm == "symbol") || ((nm == "pid") || ((nm == "any") || ((nm == "val") || ((nm == "t") || ((nm == "f64-vec") || ((nm == "f32-vec") || ((nm == "i64-vec") || ((nm == "i32-vec") || ((nm == "u8-vec") || ((nm == "list") || ((nm == "vec") || ((nm == "vector") || ((nm == "pvec") || ((nm == "map") || (nm == "pair")))))))))))))))))))))))))))
}

/// Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
pub fn xar_erl_builtin_type_set() -> Val {
    xar_list_to_set(vec!["integer/0", "string/0", "list/0", "list/1", "map/0", "boolean/0", "term/0", "number/0", "node/0", "timeout/0", "byte/0", "char/0", "any/0", "none/0", "tuple/0", "atom/0", "float/0", "binary/0", "bitstring/0", "pid/0", "port/0", "reference/0", "function/0", "fun/0", "iolist/0", "iodata/0", "module/0", "mfa/0", "arity/0", "identifier/0", "no_return/0", "pos_integer/0", "neg_integer/0", "non_neg_integer/0", "nonempty_list/0", "nonempty_list/1", "maybe_improper_list/0", "maybe_improper_list/2", "nonempty_improper_list/2", "nonempty_maybe_improper_list/0", "nonempty_maybe_improper_list/2", "nonempty_string/0", "nonempty_binary/0", "nonempty_bitstring/0", "nil/0", "dynamic/0"])
}

/// Check whether a list of type parameter names contains duplicate Erlang variable spellings.
pub fn xar_erl_tparams_dup_p(tps: Val, seen: Val) -> Val {
    if tps.is_none() {
        None
    } else {
        let v = xar_erl_tvar_name(head(tps));
        if seen.contains_key(v) {
            true
        } else {
            xar_erl_tparams_dup_p(tail(tps), map_put(seen, v, true))
        }
    }
}

/// Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
pub fn xar_erl_tvar_used_list_p(tp: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if pairp(xs) {
        if al_truthy(xar_erl_tvar_used_p(tp, head(xs))) {
            true
        } else {
            xar_erl_tvar_used_list_p(tp, tail(xs))
        }
    } else {
        None
    }
}

/// Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
pub fn xar_erl_tvar_used_p(tp: Val, ty: Val) -> Val {
    if symbolp(ty) {
        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        (nm == tp)
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            (if pairp(args) { xar_erl_tvar_used_p(tp, head(args)) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "map", "pair")) {
            al_or((if pairp(args) { xar_erl_tvar_used_p(tp, head(args)) } else { None }), || (if pairp(args) { (if pairp(tail(args)) { xar_erl_tvar_used_p(tp, head(tail(args))) } else { None }) } else { None }))
        } else if (hn == "values") {
            (if al_truthy(xar_proper_list_p(args)) { xar_erl_tvar_used_list_p(tp, args) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            al_or((if pairp(args) { (if al_truthy(xar_proper_list_p(head(args))) { xar_erl_tvar_used_list_p(tp, head(args)) } else { None }) } else { None }), || (if pairp(args) { (if pairp(tail(args)) { xar_erl_tvar_used_p(tp, head(tail(args))) } else { None }) } else { None }))
        } else if (hn == "struct") {
            (if pairp(args) { (if tail(args).is_none() { xar_erl_tvar_used_p(tp, head(args)) } else { None }) } else { None })
        } else {
            (if al_truthy(xar_proper_list_p(args)) { xar_erl_tvar_used_list_p(tp, args) } else { None })
        }
    } else {
        None
    }
}

/// Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
pub fn xar_erl_alias_tparams_vars(tps: Val, ty: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let tp = head(tps);
        let v0 = xar_erl_tvar_name(tp);
        let v = (if (al_truthy(xar_erl_tvar_used_p(tp, ty)) || ((v0.len() > 0) && (al_at(v0, 0) == 95))) { v0 } else { concat("_", v0) });
        xar_erl_alias_tparams_vars(tail(tps), ty, cons(v, acc))
    }
}

/// Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
pub fn xar_erl_type_safe_list_p(xs: Val, env: Val, stbl: Val, tpset: Val, safe_set: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(xar_erl_type_safe_p(head(xs), env, stbl, tpset, safe_set)) {
            xar_erl_type_safe_list_p(tail(xs), env, stbl, tpset, safe_set)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
pub fn xar_erl_type_safe_p(ty: Val, env: Val, stbl: Val, tpset: Val, safe_set: Val) -> Val {
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = (if al_truthy(isb) { (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { ty.to_string() });
        if ((!tpset.is_none()) && tpset.contains_key(nm)) {
            true
        } else if al_truthy(xar_erl_prim_type_p(nm)) {
            true
        } else {
            let (tatom, is_rem) = xar_erl_resolve_type_atom(raw_sym, env, stbl);
            ((!al_truthy(is_rem)) && safe_set.contains_key(concat(tatom, "/0")))
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let raw_hd = (if al_truthy(isb) { (&head(ty).to_string()[1..head(ty).to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { head(ty).to_string() });
        if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            if pairp(args) {
                xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            } else {
                true
            }
        } else if al_truthy(xar_str_eq2(hn, "map", "pair")) {
            (if al_truthy((if pairp(args) { xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set) } else { true })) { (if (pairp(args) && pairp(tail(args))) { xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set) } else { true }) } else { None })
        } else if (hn == "values") {
            (if al_truthy(xar_proper_list_p(args)) { xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set) } else { None })
        } else if al_truthy(xar_str_eq2(hn, "fn", "function")) {
            (if al_truthy((if (pairp(args) && al_truthy(xar_proper_list_p(head(args)))) { xar_erl_type_safe_list_p(head(args), env, stbl, tpset, safe_set) } else { true })) { (if (pairp(args) && pairp(tail(args))) { xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set) } else { true }) } else { None })
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            } else {
                true
            }
        } else {
            let (tatom, is_rem) = xar_erl_resolve_type_atom(raw_hd, env, stbl);
            let n = xar_proper_list_len(args);
            (if (!al_truthy(is_rem)) { (if (n >= 0) { (if safe_set.contains_key(concat(tatom, "/", n.to_string())) { xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set) } else { None }) } else { None }) } else { None })
        }
    } else {
        true
    }
}

/// Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
pub fn xar_erl_collect_type_aliases_loop(forms: Val, env: Val, stbl: Val, pos_pfx: Val, idx: Val, builtins: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        (reverse(acc), seen)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let nidx = al_wrap((idx + 1));
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if (hn == "import") {
                xar_erl_collect_type_aliases_loop(rem, xar_erl_env_apply_import(env, f, stbl), stbl, pos_pfx, nidx, builtins, seen, acc)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let cpfx = (if (pos_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { concat(pos_pfx, idx.to_string(), ":") });
                let menv = xar_erl_env_with_mod(env, mlow, HashMap::new(), HashMap::new());
                let (sub_entries, seen1) = xar_erl_collect_type_aliases_loop(tail(tail(f)), menv, stbl, cpfx, 0, builtins, seen, None);
                xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen1, xar_rev_append(sub_entries, acc))
            } else if ((hn == "type") && (flen >= 3) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tparams) = xar_split_type_hdr(head(tail(f)));
                let kw = xar_erl_env_kw(env);
                let cm = xar_erl_env_curmod(env);
                let tatom = xar_erl_flat_fn_name(traw, cm, kw, stbl);
                let arity = xar_proper_list_len(tparams);
                let ta_key = concat(tatom, "/", arity.to_string());
                let pos_key = concat(pos_pfx, idx.to_string());
                let dup_tp = xar_erl_tparams_dup_p(tparams, HashMap::new());
                if (al_truthy(dup_tp) || seen.contains_key(ta_key) || builtins.contains_key(ta_key)) {
                    xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
                } else {
                    xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, map_put(seen, ta_key, true), cons(vec![ta_key, pos_key, tparams, head(tail(tail(f))), env], acc))
                }
            } else {
                xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
            }
        }
    }
}

/// Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
pub fn xar_erl_filter_safe_once(entries: Val, stbl: Val, safe_set: Val, next_set: Val, dropped: Val) -> Val {
    if entries.is_none() {
        (next_set, dropped)
    } else {
        let e = head(entries);
        let ta_key = al_at(e, 0);
        let tparams = al_at(e, 2);
        let target = al_at(e, 3);
        let eenv = al_at(e, 4);
        if (!safe_set.contains_key(ta_key)) {
            xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, dropped)
        } else {
            let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
            if al_truthy(xar_erl_type_safe_p(target, eenv, stbl, tpset, safe_set)) {
                xar_erl_filter_safe_once(tail(entries), stbl, safe_set, map_put(next_set, ta_key, true), dropped)
            } else {
                xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, true)
            }
        }
    }
}

/// Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
pub fn xar_erl_compute_safe_types(entries: Val, stbl: Val, safe_set: Val) -> Val {
    let (next_set, dropped) = xar_erl_filter_safe_once(entries, stbl, safe_set, HashMap::new(), None);
    if al_truthy(dropped) {
        xar_erl_compute_safe_types(entries, stbl, next_set)
    } else {
        next_set
    }
}

/// Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
pub fn xar_erl_finalize_safe_types(entries: Val, safe_set: Val, safe_pos: Val, exp_acc: Val) -> Val {
    if entries.is_none() {
        (safe_pos, reverse(exp_acc))
    } else {
        let e = head(entries);
        let ta_key = al_at(e, 0);
        let pos_key = al_at(e, 1);
        if safe_set.contains_key(ta_key) {
            xar_erl_finalize_safe_types(tail(entries), safe_set, map_put(safe_pos, pos_key, true), cons(ta_key, exp_acc))
        } else {
            xar_erl_finalize_safe_types(tail(entries), safe_set, safe_pos, exp_acc)
        }
    }
}

/// Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
pub fn xar_erl_render_type_alias(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val, pos_key: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let target_ty = head(tail(tail(form)));
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl);
    let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let tvars = xar_erl_alias_tparams_vars(tparams, target_ty, None);
    let rhs = xar_erl_render_type(target_ty, env, stbl_tp, tpset);
    let ann = (if al_truthy(annotate) { xar_erl_annotate_line(form) } else { "" });
    let spos = (if stbl.is_none() { None } else { stbl.get("__erl_safe_pos") });
    let pfx = (if ((!spos.is_none()) && spos.contains_key(pos_key)) { "-type " } else { "%% -type " });
    concat(ann, doc, pfx, tatom, "(", string_join(tvars, ", "), ") :: ", rhs, ".\n\n")
}

/// Apply (import ...) to Erlang env
pub fn xar_erl_env_apply_import(env: Val, f: Val, stbl: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(has_al) { string_downcase(alias.to_string()) } else { tm });
        let al1 = map_put(xar_erl_env_aliases(env), apfx, tm);
        let uq0 = xar_erl_env_unqual(env);
        let uq1 = (if (al_truthy(has_on) && al_truthy(xar_proper_list_p(onlys))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(has_al) { uq0 } else { {
    let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
    let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
    if ((!al_truthy(exp_all)) && (!exps.is_none())) {
        xar_env_add_keys(uq0, tm, map_keys(exps))
    } else {
        let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
        if defs.is_none() {
            uq0
        } else {
            xar_env_add_keys(uq0, tm, map_keys(defs))
        }
    }
} }) });
        xar_erl_env_with_mod(env, xar_erl_env_curmod(env), al1, uq1)
    }
}

/// Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
pub fn xar_erl_render_forms_loop(forms: Val, env: Val, stbl: Val, docs: Val, doc_pfx: Val, pos_pfx: Val, idx: Val, annotate: Val, rec_acc: Val, type_acc: Val, fn_acc: Val, top_acc: Val) -> Val {
    if forms.is_none() {
        (rec_acc, type_acc, fn_acc, top_acc)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let nidx = al_wrap((idx + 1));
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            let doc = xar_render_docblock_for(f, docs, doc_pfx, idx, "erl");
            if ((flen >= 3) && ((((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) && al_truthy(xar_fn_hdr_p(head(tail(f))))) || ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let code = xar_erl_render_defun(f, xar_str_eq2(hn, "def-", "defun-local"), (hn == "defmacro"), env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (al_truthy(xar_str_eq2(hn, "struct", "defstruct")) && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (rdecl, hcode) = xar_erl_render_struct(f, env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, cons(rdecl, rec_acc), type_acc, (if (hcode.len() == 0) { fn_acc } else { cons(hcode, fn_acc) }), top_acc)
            } else if ((hn == "data") && (flen >= 2) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let tdecl = xar_erl_render_data(f, env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            } else if ((hn == "type") && (flen >= 3) && (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let tdecl = xar_erl_render_type_alias(f, env, stbl, doc, annotate, concat(pos_pfx, idx.to_string()));
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
                let raw = head(tail(f)).to_string();
                let kw = xar_erl_env_kw(env);
                let cm = xar_erl_env_curmod(env);
                let vfn = xar_erl_flat_fn_name(raw, cm, kw, stbl);
                let init = (if (flen >= 3) { head(tail(tail(f))) } else { None });
                let ann = (if al_truthy(annotate) { xar_erl_annotate_line(f) } else { "" });
                let (istr, _u) = xar_erl_expr(init, env, stbl, true, 1);
                let code = concat(ann, vfn, "() ->\n    ", istr, ".\n\n");
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (hn == "export") {
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            } else if (hn == "import") {
                let env2 = xar_erl_env_apply_import(env, f, stbl);
                xar_erl_render_forms_loop(rem, env2, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mraw = head(tail(f)).to_string();
                let mlow = string_downcase(mraw);
                let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
                let pcpfx = (if (pos_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { concat(pos_pfx, idx.to_string(), ":") });
                let mhdr = concat(doc, "% module ", xar_sanitize_comment(mraw, None), "\n\n");
                let menv = xar_erl_env_with_mod(env, mlow, HashMap::new(), HashMap::new());
                let (r1, t1, f1, top1) = xar_erl_render_forms_loop(tail(tail(f)), menv, stbl, docs, cpfx, pcpfx, 0, annotate, rec_acc, type_acc, cons(mhdr, fn_acc), top_acc);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, r1, t1, f1, top1)
            } else {
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))
            }
        }
    }
}

/// Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
pub fn xar_erl_helpers_used(body: Val) -> Val {
    let u0 = xar_list_to_set(xar_helpers_used_loop(xar_erl_helper_names(), body, None));
    let u1 = (if u0.contains_key("al_assert") { map_put(u0, "al_truthy", true) } else { u0 });
    let u2 = (if u1.contains_key("al_f64") { map_put(u1, "al_int", true) } else { u1 });
    u2
}

/// Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
pub fn xar_erl_render_helpers(body: Val) -> Val {
    let used = xar_erl_helpers_used(body);
    if map_keys(used).is_none() {
        ""
    } else {
        concat("%% Alien semantics helpers\n\n", (if used.contains_key("al_truthy") { concat("al_truthy(nil) -> false;\n", "al_truthy(false) -> false;\n", "al_truthy(_) -> true.\n\n") } else { "" }), (if used.contains_key("al_assert") { concat("al_assert(Cond, Kind) ->\n", "    case al_truthy(Cond) of\n", "        true -> ok;\n", "        false -> erlang:error({contract_failed, Kind})\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_div") { concat("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    Q = A div B,\n", "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n", "        true -> Q - 1;\n", "        false -> Q\n", "    end;\n", "al_div(A, B) when is_float(A), is_float(B) ->\n", "    A / B.\n\n") } else { "" }), (if used.contains_key("al_mod") { concat("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    M = A rem B,\n", "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n", "        true -> M + B;\n", "        false -> M\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_wrap") { concat("al_wrap(X) when is_integer(X) ->\n", "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n") } else { "" }), (if used.contains_key("al_equal") { "al_equal(A, B) -> A =:= B.\n\n" } else { "" }), (if used.contains_key("al_eq") { "al_eq(A, B) -> A =:= B.\n\n" } else { "" }), (if used.contains_key("al_vec") { "al_vec(Xs) -> {al_vec, Xs}.\n\n" } else { "" }), (if used.contains_key("al_at") { concat("al_at(nil, _) -> nil;\n", "al_at({al_vec, L}, I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L);\n", "al_at(L, I) when is_list(L) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L).\n\n") } else { "" }), (if used.contains_key("al_map_get_or") { concat("al_map_get_or(M, K, D) when is_map(M) ->\n", "    case maps:find(K, M) of\n", "        {ok, V} -> V;\n", "        error -> D\n", "    end;\n", "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n") } else { "" }), (if used.contains_key("al_vec_get_or") { concat("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    case K >= 0 andalso K < Len of\n", "        true -> lists:nth(K + 1, L);\n", "        false -> D\n", "    end;\n", "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n") } else { "" }), (if used.contains_key("al_list_head_or") { concat("al_list_head_or(nil, D) -> D;\n", "al_list_head_or([], D) -> D;\n", "al_list_head_or([H | _], _) -> H;\n", "al_list_head_or(_, _) -> erlang:error(badarg).\n\n") } else { "" }), (if used.contains_key("al_try_parse_lisp") { concat("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n", "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n") } else { "" }), (if used.contains_key("al_put") { concat("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n", "al_put({al_vec, L}, I, V) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n", "    {al_vec, Prefix ++ [V | Suffix]}.\n\n") } else { "" }), (if used.contains_key("al_len") { concat("al_len(nil) -> 0;\n", "al_len({al_vec, L}) -> length(L);\n", "al_len(M) when is_map(M) -> map_size(M);\n", "al_len(L) when is_list(L) -> length(L);\n", "al_len(B) when is_binary(B) -> byte_size(B).\n\n") } else { "" }), (if used.contains_key("al_sub") { concat("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n", "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n") } else { "" }), (if used.contains_key("al_nth") { concat("al_nth(I, L) when is_list(L), I >= 0 ->\n", "    case I < length(L) of\n", "        true -> lists:nth(I + 1, L);\n", "        false -> nil\n", "    end;\n", "al_nth(_, _) -> nil.\n\n") } else { "" }), (if used.contains_key("al_car") { concat("al_car([H | _]) -> H;\n", "al_car(_) -> nil.\n\n") } else { "" }), (if used.contains_key("al_cdr") { concat("al_cdr([_ | T]) -> T;\n", "al_cdr(_) -> nil.\n\n") } else { "" }), (if used.contains_key("al_str") { concat("al_str(X) when is_integer(X) -> integer_to_list(X);\n", "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n", "al_str(X) when is_atom(X) -> atom_to_list(X);\n", "al_str(X) when is_list(X) -> X;\n", "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n") } else { "" }), (if used.contains_key("al_int") { concat("al_int(X) when is_integer(X) -> X;\n", "al_int(X) when is_float(X) -> trunc(X);\n", "al_int(S) when is_list(S) ->\n", "    case string:to_integer(string:trim(S, leading)) of\n", "        {N, _} when is_integer(N) -> N;\n", "        _ -> 0\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_f64") { concat("al_f64(X) when is_float(X) -> X;\n", "al_f64(X) when is_integer(X) -> float(X);\n", "al_f64(S) when is_list(S) ->\n", "    case string:to_float(S) of\n", "        {F, _} when is_float(F) -> F;\n", "        _ -> float(al_int(S))\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_sym") { concat("al_sym(S) when is_list(S) -> list_to_atom(S);\n", "al_sym(A) when is_atom(A) -> A.\n\n") } else { "" }), (if used.contains_key("al_vec_sum") { concat("al_vec_sum({al_vec, L}) -> lists:sum(L);\n", "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n") } else { "" }), (if used.contains_key("al_apply") { "al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n" } else { "" }), (if used.contains_key("al_future") { concat("al_future(Thunk) ->\n", "    Ref = make_ref(),\n", "    Parent = self(),\n", "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n", "    {al_future, Ref}.\n\n") } else { "" }), (if used.contains_key("al_force") { concat("al_force({al_future, Ref}) ->\n", "    receive {Ref, Val} -> Val end.\n\n") } else { "" }), (if used.contains_key("al_try") { concat("al_try(Thunk) ->\n", "    try {al_vec, [ok, Thunk()]}\n", "    catch _:Reason -> {al_vec, [err, Reason]}\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_while") { concat("al_while(Cond, Body) ->\n", "    case Cond() of\n", "        true -> Body(), al_while(Cond, Body);\n", "        false -> nil\n", "    end.\n\n") } else { "" }), (if used.contains_key("al_pairp") { concat("al_pairp([_ | _]) -> true;\n", "al_pairp(_) -> false.\n\n") } else { "" }), (if used.contains_key("al_null") { concat("al_null(nil) -> true;\n", "al_null([]) -> true;\n", "al_null(_) -> false.\n\n") } else { "" }), (if used.contains_key("al_vecp") { concat("al_vecp({al_vec, _}) -> true;\n", "al_vecp(_) -> false.\n\n") } else { "" }), (if used.contains_key("al_futurep") { concat("al_futurep({al_future, _}) -> true;\n", "al_futurep(_) -> false.\n\n") } else { "" }))
    }
}

/// Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming, records, functions, `al_toplevel/0`, and selective helpers.
pub fn xar_render_erl_program_docs(forms: Val, annotate: Val, cases: Val, docs: Val) -> Val {
    let r = {
    let stats = xar_prescan_with_cases(forms, cases);
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let kw = xar_erl_build_mangle(forms);
    let smod = xar_erl_single_mod(forms);
    let stbl0 = map_put(al_at(stats, 7), "__kw_erl", kw);
    let stbl = (if smod.is_none() { stbl0 } else { map_put(stbl0, "__erl_single_mod", smod) });
    let mod_name = (if smod.is_none() { "alien_mod" } else { xar_erl_mod_atom(smod, kw) });
    let eff = xar_format_effects(stats);
    let banner = concat("% [Alien pure view (erlang) | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n", (if eff.is_none() { "" } else { concat("% effects: ", eff, "\n") }));
    let (funs, vars, exps) = xar_erl_collect_funs_loop(forms, None, kw, stbl, HashMap::new(), HashMap::new(), None, HashMap::new());
    let env0 = xar_erl_env_make(HashMap::new(), HashMap::new(), kw, None, HashMap::new(), HashMap::new(), funs, vars);
    let (ta_entries, ta_seen) = xar_erl_collect_type_aliases_loop(forms, env0, stbl, "t:", 0, xar_erl_builtin_type_set(), HashMap::new(), None);
    let safe_keys = xar_erl_compute_safe_types(ta_entries, stbl, ta_seen);
    let (safe_pos, exp_types) = xar_erl_finalize_safe_types(ta_entries, safe_keys, HashMap::new(), None);
    let stbl2 = map_put(stbl, "__erl_safe_pos", safe_pos);
    let (rec_acc, type_acc, fn_acc, top_acc) = xar_erl_render_forms_loop(forms, env0, stbl2, docs, "t:", "t:", 0, annotate, None, None, None, None);
    let top_exprs = reverse(top_acc);
    let top_fn = (if top_exprs.is_none() { "" } else { {
    let (tb, _u) = xar_erl_render_body(top_exprs, env0, stbl2, true, 1);
    concat("al_toplevel() ->\n    ", tb, ".\n\n")
} });
    let exps_all = (if top_exprs.is_none() { exps } else { xar_append_fast(exps, vec!["al_toplevel/0"]) });
    let exp_type_line = (if exp_types.is_none() { "" } else { concat("-export_type([", string_join(exp_types, ", "), "]).\n") });
    let mod_hdr = concat("-module(", mod_name, ").\n", (if exps_all.is_none() { "-export([]).\n" } else { concat("-export([", string_join(exps_all, ", "), "]).\n") }), exp_type_line, "\n");
    let rec_str = bytes_concat(reverse(rec_acc));
    let type_str = bytes_concat(reverse(type_acc));
    let fn_str = concat(bytes_concat(reverse(fn_acc)), top_fn);
    let helper_str = xar_erl_render_helpers(fn_str);
    let out = concat(banner, mod_hdr, rec_str, type_str, fn_str, helper_str);
    vec![out, df, st, ef, xar_count_lines(out)]
};
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Render parsed Alien forms to Erlang without raw-source docblocks.
pub fn xar_render_erl_program(forms: Val, annotate: Val, cases: Val) -> Val {
    xar_render_erl_program_docs(forms, annotate, cases, HashMap::new())
}

/// Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
/// outcome.
// !caps: !io
pub fn xar_st_report(name: Val, ok: Val, detail: Val) -> Val {
    print(concat((if al_truthy(ok) { "[PASS] " } else { "[FAIL] " }), name, (if (detail.len() == 0) { "" } else { concat(" -- ", detail) })));
    ok
}

/// ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
/// sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
/// exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
/// $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
// !caps: !fs-ro
pub fn xar_exec_file_p(p: Val) -> Val {
    let st = sys_stat(p);
    ((!st.is_none()) && ((!(al_truthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))))
}

/// Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
/// (if group-writable) is owned by root or current user's group.
// !caps: !exec
pub fn xar_trusted_sys_path_p(p: Val) -> Val {
    let sh_cmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\"";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", p], "");
    (head(ex) == 0)
}

/// Probe a list of standard binary directories for an executable regular file matching the requested
/// tool name.
// !caps: !fs-ro
pub fn xar_which_loop(name: Val, dirs: Val) -> Val {
    if dirs.is_none() {
        ""
    } else {
        let p = concat(head(dirs), "/", name);
        if al_truthy(xar_exec_file_p(p)) {
            p
        } else {
            xar_which_loop(name, tail(dirs))
        }
    }
}

/// Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
/// and non-world-writable checks.
// !caps: !exec
pub fn xar_which_local(name: Val) -> Val {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
    if (head(ex) == 0) {
        head(tail(ex))
    } else {
        ""
    }
}

/// Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
// !caps: !exec
pub fn xar_py310_ok_p(p: Val) -> Val {
    let ex = sys_exec(vec![p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], "");
    (head(ex) == 0)
}

/// Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
// !caps: (!fs-ro !exec)
pub fn xar_which_py_loop(cands: Val, first_any: Val, check_trust: Val) -> Val {
    if cands.is_none() {
        (None, first_any)
    } else {
        let p = head(cands);
        if ((p.len() > 0) && al_truthy(xar_exec_file_p(p)) && ((!al_truthy(check_trust)) || (!(al_truthy(string_eq_at(p, 0, "/usr/local/")))) || al_truthy(xar_trusted_sys_path_p(p)))) {
            if al_truthy(xar_py310_ok_p(p)) {
                (true, p)
            } else {
                xar_which_py_loop(tail(cands), (if (first_any == "") { p } else { first_any }), check_trust)
            }
        } else {
            xar_which_py_loop(tail(cands), first_any, check_trust)
        }
    }
}

/// Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
// !caps: (!fs-ro !exec)
pub fn xar_which_py() -> Val {
    let (ok0, p0) = xar_which_py_loop(vec!["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", true);
    if al_truthy(ok0) {
        p0
    } else {
        let loc_cands = vec![xar_which_local("python3"), xar_which_local("python3.12"), xar_which_local("python3.11"), xar_which_local("python3.10")];
        let (_ok1, p1) = xar_which_py_loop(loc_cands, p0, None);
        p1
    }
}

/// Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
/// validated `$HOME/.local/bin`.
// !caps: (!fs-ro !exec)
pub fn xar_which(name: Val) -> Val {
    if (name == "python3") {
        xar_which_py()
    } else {
        let p = xar_which_loop(name, vec!["/usr/bin", "/bin", "/usr/local/bin"]);
        if (p == "") {
            xar_which_local(name)
        } else {
            p
        }
    }
}

/// Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
// !caps: (!fs-ro !exec)
pub fn xar_trusted_cached_tool_p(name: Val, p: Val) -> Val {
    if (p == "") {
        true
    } else if ((p == concat("/usr/bin/", name)) || (p == concat("/bin/", name))) {
        xar_exec_file_p(p)
    } else if (p == concat("/usr/local/bin/", name)) {
        (if al_truthy(xar_exec_file_p(p)) { xar_trusted_sys_path_p(p) } else { None })
    } else if (name == "python3") {
        ((p == xar_which_local("python3")) || ((p == xar_which_local("python3.12")) || ((p == xar_which_local("python3.11")) || (p == xar_which_local("python3.10")))))
    } else {
        (p == xar_which_local(name))
    }
}

/// Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
// !caps: !exec
pub fn xar_cache_dir_safe_p(td: Val) -> Val {
    let sh_cmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", td], "");
    (head(ex) == 0)
}

/// Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
// !caps: !exec
pub fn xar_write_tool_cache(td: Val, name: Val, p: Val) -> Val {
    let sh_cmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }";
    sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", td, name, p], "")
}

/// Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
/// spawning workers). Strictly validates both td ownership/mode and the cached executable against
/// the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
// !caps: (!fs !exec)
pub fn xar_which_cached(name: Val, ref_path: Val) -> Val {
    let td = xar_td_of(ref_path);
    let cf = (if (td == "") { "" } else { concat(td, "/tool_", name, ".path") });
    if ((cf.len() > 0) && (!sys_stat(cf).is_none()) && al_truthy(xar_cache_dir_safe_p(td))) {
        let p = read_file(cf);
        if al_truthy(xar_trusted_cached_tool_p(name, p)) {
            p
        } else {
            xar_which(name)
        }
    } else {
        xar_which(name)
    }
}

/// Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
/// logging.
pub fn xar_td_of(path: Val) -> Val {
    let pos = string_find(path, "xa_render_st_", 0);
    if (pos < 0) {
        ""
    } else {
        let sl = string_find(path, "/", pos);
        if (sl < 0) {
            path
        } else {
            (&path[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
pub fn xar_skip_td_of(path: Val) -> Val {
    let pos = string_find(path, "xa_render_st_", 0);
    if (pos < 0) {
        ""
    } else {
        let sl = string_find(path, "/", pos);
        if (sl < 0) {
            path
        } else {
            let nxt = al_wrap((sl + 1));
            if al_truthy(string_eq_at(path, nxt, "c_")) {
                let sl2 = string_find(path, "/", nxt);
                if (sl2 < 0) {
                    path
                } else {
                    (&path[0..sl2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                }
            } else {
                (&path[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            }
        }
    }
}

/// Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
/// `skips.log`.
// !caps: (!io !fs)
pub fn xar_skip(tool: Val, label: Val, ref_path: Val) -> Val {
    let td = xar_skip_td_of(ref_path);
    print(concat("[SKIP] ", label, ": ", tool, " not found"));
    if (td == "") {
        None;
    } else {
        let lp = concat(td, "/skips.log");
        let old = (if sys_stat(lp).is_none() { "" } else { read_file(lp) });
        write_file(lp, concat(old, tool, "|", label, "\n"));
    }
    None
}

/// Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
pub fn xar_count_nl(s: Val, idx: Val, acc: Val) -> Val {
    if (idx >= s.len()) {
        acc
    } else {
        xar_count_nl(s, al_wrap((idx + 1)), (if (al_at(s, idx) == 10) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Read `skips.log` from the self-test temp directory and return the total number of skipped
/// optional-tool checks.
// !caps: !fs
pub fn xar_skip_count(td: Val) -> Val {
    let lp = concat(td, "/skips.log");
    if sys_stat(lp).is_none() {
        0
    } else {
        xar_count_nl(read_file(lp), 0, 0)
    }
}

/// "t" / "nil" / "skip" for report details
pub fn xar_okstr(ok: Val, err: Val) -> Val {
    if (err == "SKIPPED") {
        "skip"
    } else if al_truthy(ok) {
        "t"
    } else {
        "nil"
    }
}

/// Run dependency preflight for optional `python3`/`node` tools, print availability, and cache resolved paths in `td` for parallel workers.
// !caps: (!io !fs !exec)
pub fn xar_preflight_td(td: Val) -> Val {
    print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---");
    let py = xar_which("python3");
    let nd = xar_which("node");
    let gf = xar_which("gofmt");
    let el = xar_which("erlc");
    let rs = xar_which("rustc");
    xar_write_tool_cache(td, "python3", py);
    xar_write_tool_cache(td, "node", nd);
    xar_write_tool_cache(td, "gofmt", gf);
    xar_write_tool_cache(td, "erlc", el);
    xar_write_tool_cache(td, "rustc", rs);
    print(concat("  python3: ", (if (py == "") { "MISSING" } else { py })));
    print(concat("  node: ", (if (nd == "") { "MISSING" } else { nd })));
    print(concat("  gofmt: ", (if (gf == "") { "MISSING" } else { gf })));
    print(concat("  erlc: ", (if (el == "") { "MISSING" } else { el })));
    print(concat("  rustc: ", (if (rs == "") { "MISSING" } else { rs })));
    print("--- end preflight ---")
}

/// Print the startup dependency preflight banner reporting whether optional `python3` and `node` tools
/// were found.
// !caps: (!io !fs-ro !exec)
pub fn xar_preflight() -> Val {
    print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---");
    let py = xar_which("python3");
    let nd = xar_which("node");
    let gf = xar_which("gofmt");
    let el = xar_which("erlc");
    print(concat("  python3: ", (if (py == "") { "MISSING" } else { py })));
    print(concat("  node: ", (if (nd == "") { "MISSING" } else { nd })));
    print(concat("  gofmt: ", (if (gf == "") { "MISSING" } else { gf })));
    print(concat("  erlc: ", (if (el == "") { "MISSING" } else { el })));
    print("--- end preflight ---")
}

/// Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
/// "SKIPPED")` if `python3` is absent.
// !caps: (!io !fs !exec)
pub fn xar_validate_py(path: Val) -> Val {
    let py = xar_which_cached("python3", path);
    if (py == "") {
        xar_skip("python3", concat("python syntax check ", path), path);
        (true, "SKIPPED")
    } else {
        let res = sys_exec(vec![py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path], "");
        ((head(res) == 0), nth(2, res))
    }
}

/// Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
/// absent.
// !caps: (!io !fs !exec)
pub fn xar_validate_js(path: Val) -> Val {
    let node = xar_which_cached("node", path);
    if (node == "") {
        xar_skip("node", concat("javascript syntax check ", path), path);
        (true, "SKIPPED")
    } else {
        let res = sys_exec(vec![node, "--check", path], "");
        ((head(res) == 0), nth(2, res))
    }
}

/// Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
/// `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
// !caps: (!io !fs !exec)
pub fn xar_validate_ts(path: Val) -> Val {
    let node = xar_which_cached("node", path);
    if (node == "") {
        xar_skip("node", concat("typescript syntax check ", path), path);
        (true, "SKIPPED")
    } else {
        let js_cmd = concat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}");
        let res = sys_exec(vec![node, "-e", js_cmd, path], "");
        if ((head(res) == 0) && (nth(1, res) == "NO_STRIP_TS")) {
            xar_skip("node(stripTypeScriptTypes)", concat("typescript syntax check ", path), path);
            (true, "SKIPPED")
        } else {
            ((head(res) == 0), nth(2, res))
        }
    }
}

/// Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
/// returning `(values t "SKIPPED")` if `rustc` is absent.
// !caps: (!io !fs !exec)
pub fn xar_validate_rust(path: Val, td: Val) -> Val {
    let rs = xar_which_cached("rustc", path);
    if (rs == "") {
        xar_skip("rustc", concat("rust syntax check ", path), path);
        (true, "SKIPPED")
    } else {
        let rmeta = xar_path_join(td, "check.rmeta");
        let res = sys_exec(vec![rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path], "");
        xar_safe_unlink(rmeta);
        ((head(res) == 0), nth(2, res))
    }
}

/// Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
// !caps: (!io !fs !exec)
pub fn xar_validate_go(path: Val) -> Val {
    let gf = xar_which_cached("gofmt", path);
    if (gf == "") {
        xar_skip("gofmt", "go syntax check", path);
        (true, "SKIPPED")
    } else {
        let res = sys_exec(vec![gf, "-e", path], "");
        ((head(res) == 0), nth(2, res))
    }
}

/// Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
// !caps: (!io !fs !exec)
pub fn xar_validate_erl(path: Val, td: Val) -> Val {
    let erlc = xar_which_cached("erlc", path);
    if (erlc == "") {
        xar_skip("erlc", "erlang erlc check", path);
        (true, "SKIPPED")
    } else {
        let res = sys_exec(vec![erlc, "-o", td, path], "");
        ((head(res) == 0), concat(nth(1, res), nth(2, res)))
    }
}

/// Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
/// `match`, f64, vectors, and quotes.
pub fn xar_st_synthetic_src() -> Val {
    concat("(export calc-pt)\n", "(defstruct pt x y)\n", "(defstruct box tag inner)\n", "(defun-local helper-inc (x)\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", "(defun match-stmt-demo (bx)\n", "  (match bx\n", "    ((box 'ok (pt px py)) (fx+ px py))\n", "    (_ 0)))\n", "(defun calc-pt (a b s m v)\n", "  (let ((pt1 (make-pt a b))\n", "        (a (fx+ a 10)))\n", "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n", "      (let* ((fn (lambda (k) (fx+ k q)))\n", "             (sub (slice s 0 2))\n", "             (ch (char-code-at sub 0))\n", "             (mv1 (map-put (make-map) 'k r))\n", "             (has (map-has mv1 'k))\n", "             (got (map-get mv1 'k))\n", "             (v0 (vec-ref v 0))\n", "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n", "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n", "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n", "             (m1 (match (make-box 'ok pt1)\n", "                   ((box 'ok (pt px py)) (fx+ px py))\n", "                   (_ (error \"bad box\")))))\n", "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n", "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n")
}

/// Strip trailing ASCII whitespace and newlines from a string.
pub fn xar_trim_ws_end(s: Val, i: Val) -> Val {
    if (i <= 0) {
        ""
    } else {
        let cc = al_at(s, al_wrap((i - 1)));
        if ((cc == 10) || (cc == 13) || (cc == 32) || (cc == 9)) {
            xar_trim_ws_end(s, al_wrap((i - 1)))
        } else {
            (&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
pub fn xar_trim(s: Val) -> Val {
    xar_trim_ws_end(s, s.len())
}

/// Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
/// execution checks.
// !caps: !exec
pub fn xar_make_temp_dir() -> Val {
    let res = sys_exec(vec!["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], "");
    if (head(res) == 0) {
        let raw = nth(1, res);
        let td = xar_trim_ws_end(raw, raw.len());
        if (td.len() > 0) {
            td
        } else {
            None
        }
    } else {
        None
    }
}

/// Remove `skips.log` and the self-test temporary directory once all checks complete.
// !caps: (!fs-rw !exec)
pub fn xar_rm_temp_dir(td: Val) -> Val {
    if (!td.is_none()) {
        sys_exec(vec!["/bin/rm", "-rf", "--", td], "")
    } else {
        None
    }
}

/// Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
/// syntax and idioms.
// !caps: (!io !fs !exec)
pub fn xar_st_synthetic(td: Val) -> Val {
    xar_with_parsed("synthetic-all-features", forms, xar_st_synthetic_src(), {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", true);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", true);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
    xar_with_py_js_check(td, "syn", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let has_pure = (if al_truthy(xar_has_all(py_out, "pure view (python)", "0 effectful")) { xar_has_all(js_out, "pure view (js)", "0 effectful") } else { None });
    let has_idioms = (if al_truthy(xar_has_all(py_out, "@dataclass(frozen=True)", "match ")) { (if al_truthy(xar_str_contains_p(js_out, "function ")) { (if al_truthy(xar_str_contains_p(ts_out, "export interface ")) { xar_str_contains_p(rs_out, "pub struct ") } else { None }) } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(has_pure) { has_idioms } else { None }) } else { None }) } else { None });
    xar_st_report("synthetic-all-features", ok, (if al_truthy(ok) { "py ast.parse=0, js node--check=0, ts/rust idioms ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " pure=", (if al_truthy(has_pure) { "t" } else { "nil" }), " idioms=", (if al_truthy(has_idioms) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
/// `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
// !caps: (!io !fs !exec)
pub fn xar_st_effects_pure_by_default(td: Val) -> Val {
    let src = concat("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n", "(def log-msg ((s str)) -> i64 !io (print s) 0)\n", "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n", "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n", "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n");
    xar_with_parsed("effects-pure-by-default", forms, src, {
    let (py_out, _d1, _s1, ef1, _l1) = xar_render_program(forms, "py", None);
    let (js_out, _d2, _s2, _e2, _l2) = xar_render_program(forms, "js", None);
    let (ts_out, _d3, _s3, _e3, _l3) = xar_render_program(forms, "ts", None);
    let (rs_out, _d4, _s4, _e4, _l4) = xar_render_program(forms, "rust", None);
    let (cmp_out, _d5, _s5, ef5, _l5) = xar_render_program(forms, "compact", None);
    xar_with_py_js_check(td, "eff", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let re_cmp = xar_parse_lisp(cmp_out);
    let no_legacy = ((!(al_truthy(xar_str_contains_p(py_out, "!IMPURE")))) && ((!(al_truthy(xar_str_contains_p(js_out, "!IMPURE")))) && ((!(al_truthy(xar_str_contains_p(py_out, "!pure")))) && (!(al_truthy(xar_str_contains_p(js_out, "@pure")))))));
    let has_banner = (if (ef1 == 4) { (if (ef5 == 4) { (if al_truthy(xar_has_all(py_out, "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]", "effects: sys-exec=1")) { xar_str_contains_p(js_out, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]") } else { None }) } else { None }) } else { None });
    let has_caps = (if al_truthy(xar_has_all(py_out, "# !caps: !io\n", "# !caps: (!io !fs-ro)\n", "# !caps: !dyn\n", "# !caps: !exec\n")) { (if al_truthy(xar_has_all(js_out, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn")) { (if al_truthy(xar_str_contains_p(ts_out, "@caps !dyn")) { (if al_truthy(xar_has_all(rs_out, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n")) { (if (!head(re_cmp).is_none()) { xar_has_all(cmp_out, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn") } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(no_legacy) { (if al_truthy(has_banner) { has_caps } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("effects-pure-by-default", ok, (if al_truthy(ok) { "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " leg=", (if al_truthy(no_legacy) { "t" } else { "nil" }), " bnr=", (if al_truthy(has_banner) { "t" } else { "nil" }), " caps=", (if al_truthy(has_caps) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
/// syntax-checking both.
// !caps: (!io !fs !exec)
pub fn xar_st_mini_alien(td: Val) -> Val {
    if (!al_truthy(xar_regular_file_p("bench/mini_alien.aln"))) {
        xar_st_report("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)")
    } else {
        let t0 = sys_time_ns();
        xar_with_parsed("stress-mini-alien", forms, read_file("bench/mini_alien.aln"), {
    let (py_out, df, _st, _imp, pyl) = xar_render_program(forms, "py", None);
    let (js_out, _df2, _st2, _imp2, jsl) = xar_render_program(forms, "js", None);
    let dt_ms = xar_format_ms((sys_time_ns() - t0));
    xar_with_py_js_check(td, "mini", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let ok = (if al_truthy(py_ok) { js_ok } else { None });
    xar_st_report("stress-mini-alien", ok, (if al_truthy(ok) { concat("defuns=", df.to_string(), " py_lines=", pyl.to_string(), " js_lines=", jsl.to_string(), " render_ms=", dt_ms) } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_err=", py_err, " js_err=", js_err) }))
})
})
    }
}

/// Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
/// and short alias ops across all 4 target languages.
// !caps: (!io !fs !exec)
pub fn xar_st_typed_hints(td: Val) -> Val {
    let src = concat("(defstruct point (x i64) (y i64))\n", "(defstruct box (val f64))\n", "(defstruct legacy-pt (x y))\n", "(defstruct node (tag sym) val (next any))\n", "(struct pair-box (a i64) (b str))\n", "(defun add-pts ((a point) (b point)) -> point\n", "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n", "        ((y i64) (fx+ (point-y a) (point-y b))))\n", "    (make-point x y)))\n", "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n", "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n", "         (v (f64-vec-ref fv 0)))\n", "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n", "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n", "  (bind (k c) (values (len xs) (byte s 0))\n", "    (let* ((m0 (map))\n", "           (m1 (map \"a\" k \"b\" c))\n", "           (m2 (put m1 \"c\" (int v)))\n", "           (m3 (del m2 \"b\"))\n", "           (ok (has m3 \"a\"))\n", "           (g (get m3 \"a\"))\n", "           (s1 (cat (sub s 0 1) (str g)))\n", "           (x0 (at xs 0))\n", "           (sy (sym s1)))\n", "      (values (if ok (+ x0 g) 0) (str sy)))))\n", "(def- local-inc ((x i64)) -> i64 (+ x 1))\n");
    xar_with_parsed("typed-hints-all-langs", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
    xar_with_py_js_check(td, "ty", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let py_chk = xar_has_all(py_out, "def add_pts(a: Point, b: Point) -> Point:", "x: int", "val: float", "list[int]", "dict[str, int]", "list[float]", "tuple[int, str]", "y: object", "class PairBox:", "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:", "al_at(s, 0)", "al_int(v)", "map_del(m2, \"b\")", "def local_inc(x: int) -> int:");
    let js_chk = xar_has_all(js_out, "@param {Point}", "@returns {Point}", "new Map([[\"a\", k], [\"b\", c]])", "al_at(s, 0n)", "al_int(v)");
    let ts_chk = xar_has_all(ts_out, "export function addPts(a: Point, b: Point): Point", "readonly x: bigint;", "readonly val: number;", "ReadonlyMap<string, bigint>", "Float64Array", "export interface PairBox", "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]", "new Map()", "al_len(xs)");
    let rs_chk = xar_has_all(rs_out, "pub fn add_pts(a: Point, b: Point) -> Point", "pub x: i64,", "pub val: f64,", "HashMap<String, i64>", "Vec<f64>", "pub struct PairBox", "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)", "HashMap::new()", "HashMap::from([(\"a\", k), (\"b\", c)])", "al_at(s, 0)", "(v as i64)", "g.to_string()");
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { rs_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("typed-hints-all-langs", ok, (if al_truthy(ok) { "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test verifying source-preserving compact rewriting: canonical renames, preserved
/// comments/quotes, shadowing safety, size shrink, and re-parse parity.
// !caps: !io
pub fn xar_st_compact() -> Val {
    let src = concat("; keep-this-comment!\n", "(defstruct pt (x i64) (y i64))\n", "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n", "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n", "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n", "    (let* ((m0 (make-map))\n", "           (m1 (map-put m0 \"k\" (number-to-string a)))\n", "           (g (map-get m1 \"k\"))\n", "           (c (char-code-at s i))\n", "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n", "           (q '(defun string-append map-get))\n", "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n", "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n", "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n", "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n", "                  (fx+ (string-length sub) (len msg)))))\n", "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n");
    xar_with_parsed("compact-rerender-roundtrip", forms, src, {
    let (cmp_out, _df, _st, _imp, _ln) = xar_render_compact_src(src, forms, HashMap::new());
    let has_renames = xar_has_all(cmp_out, "(def ", "(def- ", "(struct ", "(bind ", "(map)", "(cat ", "(get ", "(number-to-string a)", "(vec-ref v 0)", "(char-code-at s i)");
    let has_comment = xar_str_contains_p(cmp_out, "; keep-this-comment!");
    let has_quote = xar_str_contains_p(cmp_out, "'(defun string-append map-get)");
    let has_f64vec = xar_has_all(cmp_out, "(f64-vec-len fv)", "(f64-vec-ref fv 0)");
    let has_shadow = xar_has_all(cmp_out, "(number-to-string 5)", "(sub 1)", "(string-length sub)");
    let has_types = xar_str_contains_p(cmp_out, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64");
    let shrank_ok = ((cmp_out.len() < src.len()) && (xar_count_lines(cmp_out) == xar_count_lines(src)));
    let reparsed_std = xa_std_parse_lisp(cmp_out);
    let reparsed_fast = xar_parse_lisp(cmp_out);
    let parse_ok = ((!head(reparsed_fast).is_none()) && ((xar_proper_list_len(reparsed_std) == 3) && (xar_proper_list_len(tail(reparsed_fast)) == 3)));
    let ok = (if al_truthy(has_renames) { (if al_truthy(has_comment) { (if al_truthy(has_quote) { (if al_truthy(has_f64vec) { (if al_truthy(has_shadow) { (if al_truthy(has_types) { (if al_truthy(shrank_ok) { parse_ok } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("compact-rerender-roundtrip", ok, (if al_truthy(ok) { "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok" } else { concat("renames=", (if al_truthy(has_renames) { "t" } else { "nil" }), " comment=", (if al_truthy(has_comment) { "t" } else { "nil" }), " quote=", (if al_truthy(has_quote) { "t" } else { "nil" }), " f64vec=", (if al_truthy(has_f64vec) { "t" } else { "nil" }), " shadow=", (if al_truthy(has_shadow) { "t" } else { "nil" }), " types=", (if al_truthy(has_types) { "t" } else { "nil" }), " shrink=", (if al_truthy(shrank_ok) { "t" } else { "nil" }), " parse=", (if al_truthy(parse_ok) { "t" } else { "nil" })) }))
})
}

/// Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
/// and `xa-jit-sandbox` rendering across all 5 targets.
// !caps: (!io !fs !exec)
pub fn xar_st_contracts(td: Val) -> Val {
    let src = concat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n", "  (requires (> (vec-len xs) 0))\n", "  (ensures (>= result 0))\n", "  (let* ((v1 (i64-vec-make 3 1))\n", "         (v2 (i64-vec-from-list '(1 2 3)))\n", "         (v3 (i64-vec-set v1 0 9))\n", "         (s1 (i64-vec-sum v3))\n", "         (fv2 (f64-vec-set fv 0 (f64 1)))\n", "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n", "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n", "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n");
    xar_with_parsed("contracts-and-wave1", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
    let (cmp_out, _dc, _sc, _ic, _lc) = xar_render_compact_src(src, forms, HashMap::new());
    xar_with_py_js_check(td, "ctr", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let py_chk = xar_has_all(py_out, "assert (lo <= hi), \"requires\"", "assert ((result >= lo) and (result <= hi)), \"ensures\"", "return result", "xs: list[int]", "f64_vec_set(", "isinstance(fv, list)", "sum(");
    let js_chk = xar_has_all(js_out, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "(fv instanceof Float64Array)", "@param {bigint[]} xs");
    let ts_chk = xar_has_all(ts_out, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "xs: bigint[]");
    let rs_chk = xar_has_all(rs_out, "debug_assert!((lo <= hi));", "debug_assert!(((result >= lo) && (result <= hi)));", "xs: Vec<i64>", "f64_vec_set(", "let result =");
    let cmp_chk = xar_has_all(cmp_out, "(requires (<= lo hi))", "(requires (> (vec-len xs) 0))", "(f64-vec-set ", "(f64-vecp fv)", "(ensures (>= result 0))");
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { (if al_truthy(rs_chk) { cmp_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("contracts-and-wave1", ok, (if al_truthy(ok) { "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " cmp_chk=", (if al_truthy(cmp_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
/// `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
// !caps: (!io !fs !exec)
pub fn xar_st_adt_and_decreases(td: Val) -> Val {
    let src = concat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit n) n)\n", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n", "(def sample-expr () -> Expr\n", "  (Add (Lit 2) (Lit 3)))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit _) 1)\n", "    (t 0)))\n", "(def is-lit-expr ((e Expr)) -> i64\n", "  (+ 0 (match e\n", "         ((Lit _) 1)\n", "         (t 0))))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e\n", "    ((Add _ _) 1)\n", "    (else 0)))\n", "(def bool-t ((b bool)) -> i64\n", "  (match b\n", "    (t 1)\n", "    (else 0)))\n", "(def sum-to ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n", "  (let* ((raw (mmap-file p))\n", "         (ax (f64-vec-axpy a x y))\n", "         (st (xa-jit-sandbox-stats))\n", "         (srv (unix-listen \"/tmp/s\"))\n", "         (cli (unix-connect \"/tmp/s\"))\n", "         (acc (unix-accept srv))\n", "         (ln (unix-read-line acc))\n", "         (wr (unix-write cli \"ok\")))\n", "    (unix-close acc)\n", "    (unix-close cli)\n", "    (unix-close srv)\n", "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n");
    xar_with_parsed("adt-and-decreases", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
    let (cmp_out, _dc, _sc, _ic, _lc) = xar_render_compact_src(src, forms, HashMap::new());
    xar_with_py_js_check(td, "adt", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let py_chk = xar_has_all(py_out, "@dataclass(frozen=True)", "class Lit:", "class Add:", "Expr = Lit | Add", "case _:", "case True:", "(1 if isinstance(", "# decreases: n", "assert (n >= 0), \"requires\"", "assert (result >= 0), \"ensures\"", "mmap_file(", "f64_vec_axpy(", "xa_jit_sandbox_stats(", "unix_listen(", "effects: xa-jit-call=1, io=9");
    let js_chk = xar_has_all(js_out, "@typedef", "function Lit(n)", "function Add(a, b)", "} else {", "(__xar_m === true)", "// decreases: n", "mmapFile(", "f64VecAxpy(");
    let ts_chk = xar_has_all(ts_out, "export type Expr = ", "export function Lit(", "export function Add(", "} else {", "(__xar_m === true)", "// decreases: n");
    let rs_chk = xar_has_all(rs_out, "#[derive(Debug, Clone, PartialEq)]", "pub enum Expr", "Lit(i64),", "Add(Box<Expr>, Box<Expr>),", "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))", "_ => {", "true => {", "// decreases: n");
    let cmp_fast = xar_parse_lisp(cmp_out);
    let cmp_chk = (if (!head(cmp_fast).is_none()) { xar_has_all(cmp_out, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)") } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { (if al_truthy(rs_chk) { cmp_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("adt-and-decreases", ok, (if al_truthy(ok) { "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " cmp_chk=", (if al_truthy(cmp_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
/// JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
// !caps: (!io !fs !exec)
pub fn xar_st_security_fixes(td: Val) -> Val {
    let src = concat("(data Opt (None) (Some (val i64)))\n", "(data TagNode (Leaf (tag sym)) (EmptyVal))\n", "(def opt-or ((o Opt) (d i64)) -> i64\n", "  (match o (None d) ((Some v) v)))\n", "(def mk-none () -> Opt None)\n", "(def mk-empty-tag () -> TagNode EmptyVal)\n", "(def match-tag ((n TagNode)) -> sym\n", "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n", "(def cmt-safe ((s str) (n i64)) -> i64\n", "  (requires (equal s \"*/ alert(1) /*\"))\n", "  (decreases \"a\\nb\")\n", "  n)\n", "(def py-sym-match ((_g0 i64) (x any)) -> i64\n", "  (match x ('ok _g0) (_ 0)))\n");
    xar_with_parsed("security-fixes", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program_src(src, forms, "rust", None);
    xar_with_py_js_check(td, "sec", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let san_nl = (xar_sanitize_comment("a\nb*/c", true) == "a b* /c");
    let py_chk = (if al_truthy(san_nl) { xar_has_all(py_out, "return None_()", "case None_():", "class EmptyVal:", "TagNode = Leaf | EmptyVal", "return EmptyVal()", "case EmptyVal():", "_xa_m0", "# decreases: \"a\\nb\"") } else { None });
    let js_chk = (if al_truthy(xar_has_all(js_out, "return None();", "=== \"None\"", "_tag: \"Leaf\", tag", "return EmptyVal();", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)")) { (!(al_truthy(xar_str_contains_p(js_out, "*/ alert(1)")))) } else { None });
    let ts_chk = (if al_truthy(xar_has_all(ts_out, "return None();", "export type TagNode =", "return EmptyVal();", "{ _tag: \"Leaf\"; tag:", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)")) { (!(al_truthy(xar_str_contains_p(ts_out, "*/ alert(1)")))) } else { None });
    let rs_chk = xar_has_all(rs_out, "Opt::None", "pub enum TagNode", "TagNode::EmptyVal =>", "// decreases: \"a\\nb\"");
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { rs_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("security-fixes", ok, (if al_truthy(ok) { "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
/// `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
// !caps: (!io !fs !exec)
pub fn xar_st_sprint234(td: Val) -> Val {
    let src = concat("(data (Option a) (None) (Some (val a)))\n", "(data (Result a e) (Ok (val a)) (Err (err e)))\n", "(struct (Box a) (val a))\n", "(data Msg (Ping (n i64)))\n", "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n", "  (Some x))\n", "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (match o\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some v) 0)\n", "    (None 0)))\n", "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n", "  (funcall f x))\n", "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n", "  (with-arena\n", "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n", "      (let ((d (f32-vec-dot a tmp))\n", "            (s1 (i32-vec-sum b))\n", "            (idx (u8-vec-find c 65 0)))\n", "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n", "(def check-res ((r (Result i64 str))) -> i64\n", "  (match r\n", "    ((Ok v) :when (> v 10) v)\n", "    ((Ok v) (unwrap-pos (Some v)))\n", "    ((Err _) -1)))\n", "(def guard-fall ((x i64)) -> i64\n", "  (match x\n", "    (n :when (> n 5) n)\n", "    (_ 0)))\n", "(def wait-msg () -> i64\n", "  (recv-match\n", "    ((Ping v) :when (> v 0) v)\n", "    ((:after 50) 0)))\n", "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n", "  (par-let (((a i64) (force (future 10)))\n", "            (b (if (futurep (future 1)) 1 0)))\n", "    (let ((ys (pmap-vec f xs)))\n", "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n", "(module Geo\n", "  (export norm2)\n", "  (import Extra :only (helper) :as ex)\n", "  (def norm2 ((x i64)) -> i64\n", "    (+ (ex/helper x) 1)))\n");
    xar_with_parsed("sprint234", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program_src(src, forms, "rust", None);
    let (cmp_src, _d5, _s5, _i5, _l5) = xar_render_compact_src(src, forms, None);
    let (cmp_ast, _d6, _s6, _i6, _l6) = xar_render_program(forms, "compact", None);
    xar_with_py_js_check(td, "sp234", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let re_src = xar_parse_lisp(cmp_src);
    let re_ast = xar_parse_lisp(cmp_ast);
    let py_chk = (if al_truthy(xar_has_all(py_out, "Generic[A]", "Option[int]", "Result[int, str]", "f32_vec_dot", "if (v > 0):", "if (n > 5):", "# with-arena", "# par-let", "pmap_vec", "pfold", "futurep", "force(future(10))", "# recv-match", "pure view (python)", "2 effectful", "# !caps: (!io !fs-ro)", "# !caps: !dyn", "ex.helper", "!unique")) { (!(al_truthy(xar_str_contains_p(py_out, "!pure")))) } else { None });
    let js_chk = (if al_truthy(xar_has_all(js_out, "f32VecDot", "@caps (!io !fs-ro)", "@caps !dyn", "with-arena", "// par-let", "pmapVec", "pfold", "recv-match", "ex.helper", "&&")) { (!(al_truthy(xar_str_contains_p(js_out, "@pure")))) } else { None });
    let ts_chk = xar_has_all(ts_out, "type Option<A> =", "type Result<A, E> =", "interface Box<A>", "Option<bigint>", "Result<bigint, string>", "@caps !dyn", "namespace geo", "ex.helper", "// par-let", "pmapVec", "Float32Array");
    let rs_chk = xar_has_all(rs_out, "pub enum Option<A>", "pub struct Box<A>", "Option<i64>", "Result<i64, String>", "// !caps: !dyn", "if (v > 0) =>", "pub mod geo", "ex::helper", "// par-let", "pmap_vec", "Vec<f32>");
    let cmp_chk = (if (!head(re_src).is_none()) { (if (!head(re_ast).is_none()) { (if al_truthy(xar_has_all(cmp_src, "(Option a)", "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", "(x i64 (> x 0))", "-> (i64 (>= result 0))", ":when", "(with-arena", "(par-let", "(recv-match", "(module Geo")) { xar_has_all(cmp_ast, "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", ":when", "(with-arena", "(par-let", "(pmap-vec", "(pfold", "(recv-match", "(module geo") } else { None }) } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { (if al_truthy(rs_chk) { cmp_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("sprint234", ok, (if al_truthy(ok) { "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " cmp_chk=", (if al_truthy(cmp_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
/// truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
pub fn xar_st_fid_src() -> Val {
    concat("(def foo-bar (x) (+ x 1))\n", "(def foo_bar (x) (+ x 1000))\n", "(def a? (x) x)\n", "(def a-p (x) x)\n", "(def class (x) x)\n", "(def class_ (x) x)\n", "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n", "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n", "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n", "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n", "(def truthy (x) (if x 'yes 'no))\n", "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n", "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n", "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n", "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n", "(def big () 100000000000000000000)\n")
}

/// Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
/// parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
// !caps: (!io !fs !exec)
pub fn xar_st_fidelity(td: Val) -> Val {
    xar_with_parsed("render-fidelity", forms, xar_st_fid_src(), {
    let (py, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", None);
    let (js, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", None);
    let (ts, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
    let (rs, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
    xar_with_py_js_check(td, "fid", py, js, py_ok, py_err, js_ok, js_err, {
    let m_py = xar_has_all(py, "def foo_bar(x)", "def foo_bar_2(x)", "foo_bar_2(1)", "def a_p_2(x)", "def class__2(x)");
    let m_js = xar_has_all(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)");
    let m_rs = xar_has_all(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x");
    let d_py = xar_has_all(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))");
    let d_js = (if al_truthy(xar_has_all(js, "al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)")) { ((!(al_truthy(xar_str_contains_p(js, "(a / b)")))) && (!(al_truthy(xar_str_contains_p(js, "(a % b)"))))) } else { None });
    let d_ts = xar_has_all(ts, "al_div(a, b)", "function al_mod(a: any, b: any)");
    let d_rs = (if al_truthy(xar_has_all(rs, "al_div(a, b)", "al_mod(a, b)", "fn al_div(a: i64, b: i64)", "(if (a == 1) { 42 } else { None })")) { (!(al_truthy(xar_str_contains_p(rs, "(a / b)")))) } else { None });
    let l_rs = xar_has_all(rs, "let x_2 = y;", "let y_2 = x;");
    let l_py = xar_has_all(py, "x_2 = y", "y_2 = x", "x_2 = 2");
    let t_py = (if al_truthy(xar_has_all(py, "if al_truthy(x):", "def al_truthy(x)", "al_truthy(a)", "al_or(", "((a < 1) and al_truthy(g(b)))")) { (!(al_truthy(xar_str_contains_p(py, "if x:")))) } else { None });
    let t_js = (if al_truthy(xar_has_all(js, "if (al_truthy(x))", "const al_truthy =")) { (!(al_truthy(xar_str_contains_p(js, "if (x)")))) } else { None });
    let t_ts = xar_str_contains_p(ts, "al_truthy(x)");
    let e_js = xar_has_all(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)");
    let e_py = xar_has_all(py, "al_eq(a, b)", "def al_eq(a, b)");
    let i_all = (if al_truthy(xar_str_contains_p(py, "al_at(v, -1)")) { (if al_truthy(xar_str_contains_p(js, "al_at(v, -1n)")) { (if al_truthy(xar_str_contains_p(rs, "al_vec_ref(v, -2)")) { (if al_truthy(xar_str_contains_p(js, "al_vec_ref(v, 1n)")) { xar_str_contains_p(py, "v[1]") } else { None }) } else { None }) } else { None }) } else { None });
    let w_all = (if al_truthy(xar_has_all(py, "al_wrap((a + 1))", "def al_wrap(x)")) { (if al_truthy(xar_str_contains_p(js, "al_wrap((a * a))")) { (if al_truthy(xar_str_contains_p(rs, "al_wrap((a << 3))")) { xar_str_contains_p(ts, "al_wrap((-a))") } else { None }) } else { None }) } else { None });
    let b_all = (if al_truthy(xar_str_contains_p(js, "100000000000000000000n")) { (if al_truthy(xar_str_contains_p(py, "return 100000000000000000000")) { xar_str_contains_p(rs, "bigint(\"100000000000000000000\")") } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(m_py) { (if al_truthy(m_js) { (if al_truthy(m_rs) { (if al_truthy(d_py) { (if al_truthy(d_js) { (if al_truthy(d_ts) { (if al_truthy(d_rs) { (if al_truthy(l_rs) { (if al_truthy(l_py) { (if al_truthy(t_py) { (if al_truthy(t_js) { (if al_truthy(t_ts) { (if al_truthy(e_js) { (if al_truthy(e_py) { (if al_truthy(i_all) { (if al_truthy(w_all) { b_all } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("render-fidelity", ok, (if al_truthy(ok) { "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " mangle=", (if al_truthy(m_py) { "t" } else { "nil" }), (if al_truthy(m_js) { "t" } else { "nil" }), (if al_truthy(m_rs) { "t" } else { "nil" }), " div=", (if al_truthy(d_py) { "t" } else { "nil" }), (if al_truthy(d_js) { "t" } else { "nil" }), (if al_truthy(d_ts) { "t" } else { "nil" }), (if al_truthy(d_rs) { "t" } else { "nil" }), " let=", (if al_truthy(l_rs) { "t" } else { "nil" }), (if al_truthy(l_py) { "t" } else { "nil" }), " truthy=", (if al_truthy(t_py) { "t" } else { "nil" }), (if al_truthy(t_js) { "t" } else { "nil" }), (if al_truthy(t_ts) { "t" } else { "nil" }), " eq=", (if al_truthy(e_js) { "t" } else { "nil" }), (if al_truthy(e_py) { "t" } else { "nil" }), " at=", (if al_truthy(i_all) { "t" } else { "nil" }), " wrap=", (if al_truthy(w_all) { "t" } else { "nil" }), " big=", (if al_truthy(b_all) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
/// rewritten to non-equivalent polymorphic aliases.
pub fn xar_st_cf_kept(o: Val) -> Val {
    xar_has_all(o, "(number-to-string a)", "(symbol-to-string a)", "(string-length s)", "(vec-ref a 0)", "(char-code-at s 0)", "(map-put a b 1)", "(vec-set a 0 1)", "(string-to-number s)", "(f64->str a)", "(f64->int a)", "(string-to-symbol s)", "(map-len a)", "(vec-len a)")
}

/// Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
/// `map-get`/`has`/`del`) still canonicalize.
pub fn xar_st_cf_safe(o: Val) -> Val {
    xar_has_all(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)")
}

/// Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
/// exact aliases, and respect pattern-bound shadowing.
// !caps: !io
pub fn xar_st_compact_fidelity() -> Val {
    let src = concat("(def f (a b s)\n", "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n", "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n", "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n", "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n", "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n");
    xar_with_parsed("compact-fidelity", forms, src, {
    let (out, _d, _s, _i, _l) = xar_render_compact_src(src, forms, HashMap::new());
    let (out2, _d2, _s2, _i2, _l2) = xar_render_compact(forms, "", HashMap::new());
    let ok = (if al_truthy(xar_st_cf_kept(out)) { (if al_truthy(xar_st_cf_kept(out2)) { (if al_truthy(xar_st_cf_safe(out)) { (if al_truthy(xar_st_cf_safe(out2)) { (if al_truthy(xar_str_contains_p(out, "(substring \"ab\" 0 1)")) { xar_str_contains_p(out2, "(substring \"ab\" 0 1)") } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("compact-fidelity", ok, (if al_truthy(ok) { "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize" } else { concat("src-rewriter=", out, " ast-rewriter=", out2) }))
})
}

/// Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
/// generic-arity vs refinement return-type disambiguation.
// !caps: (!io !fs !exec)
pub fn xar_st_mod_scope_and_refinements(td: Val) -> Val {
    let src = concat("(struct Point (x i64) (y i64))\n", "(struct (Box a) (val a))\n", "(data (Option a) (None) (Some (val a)))\n", "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n", "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n", "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n", "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n", "(module Alpha\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 1))\n", "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n", "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n", "(module Beta\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 10))\n", "  (def use-beta ((x i64)) -> i64 (helper x)))\n", "(module foo-bar (export k) (def k () -> i64 1))\n", "(module foo_bar (export k) (def k () -> i64 2))\n", "(import Alpha :as al)\n", "(import Beta :only (helper))\n", "(import ExtMod :only (extfn))\n", "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n");
    xar_with_parsed("mod-scope-and-refinements", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program_src(src, forms, "rust", None);
    let (cmp_ast, _d5, _s5, _i5, _l5) = xar_render_program(forms, "compact", None);
    xar_with_py_js_check(td, "r3m2h1", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let py_chk = (if al_truthy(xar_has_all(py_out, "def use_box_opt(x: int) -> Box[Option[int]]:", "def use_box_ref(x: int) -> Box[int]:", "def use_point_ref(x: int) -> Point:", "assert (point_x(result) > 0), \"ensures\"", "assert (not (result is None)), \"ensures\"", "assert (box_val(result) > 0), \"ensures\"", "def alpha__helper(", "def beta__helper(", "class Alpha__Tag:", "class Beta__Tag:", "class Alpha__MakeTag:", "class Beta__MakeTag:", "alpha__helper(5)", "beta__helper(5)", "return beta__helper(x)", "from extmod import extfn")) { ((!(al_truthy(xar_str_contains_p(py_out, "import alpha")))) && (!(al_truthy(xar_str_contains_p(py_out, "from beta import"))))) } else { None });
    let js_chk = (if al_truthy(xar_has_all(js_out, "@returns {Box<Option<bigint>>}", "@ensures (pointX(result) > 0n)", "@ensures (!(result === null))", "function alpha__helper(", "function beta__helper(", "class Alpha__Tag", "class Beta__Tag", "alpha__helper(5n)", "beta__helper(5n)", "// import extmod (extfn)")) { ((!(al_truthy(xar_str_contains_p(js_out, "// import alpha")))) && (!(al_truthy(xar_str_contains_p(js_out, "// import beta"))))) } else { None });
    let ts_rs_cmp_chk = (if al_truthy(xar_has_all(ts_out, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;")) { (if al_truthy(xar_has_all(rs_out, "Box<Option<i64>>", "pub mod foo_bar", "pub mod foo_bar_2", "use crate::alpha as al;", "debug_assert!((point_x(result) > 0));")) { xar_has_all(cmp_ast, "-> (box (option i64))", "-> (point (> (point-x result) 0))", "-> (list (not (null result)))") } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { ts_rs_cmp_chk } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("mod-scope-and-refinements", ok, (if al_truthy(ok) { "inline module scoping (py/js) & generic-arity refinements ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " trc=", (if al_truthy(ts_rs_cmp_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
/// Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
/// match patterns, and non-literal symbol tokens.
pub fn xar_st_float_src() -> Val {
    concat("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n", "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n", "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n", "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n", "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n")
}

/// f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
/// literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
// !caps: (!io !fs !exec)
pub fn xar_st_float_literals(td: Val) -> Val {
    let pres = xar_parse_lisp(xar_st_float_src());
    if head(pres).is_none() {
        xar_st_report("float-literals", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _d1, _s1, _i1, _l1) = xar_render_program(forms, "py", None);
        let (js, _d2, _s2, _i2, _l2) = xar_render_program(forms, "js", None);
        let (ts, _d3, _s3, _i3, _l3) = xar_render_program(forms, "ts", None);
        let (rs, _d4, _s4, _i4, _l4) = xar_render_program(forms, "rust", None);
        xar_st_float_check(td, py, js, ts, rs)
    }
}

/// Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
/// literal rendering and non-literal symbol preservation.
// !caps: (!io !fs !exec)
pub fn xar_st_float_check(td: Val, py: Val, js: Val, ts: Val, rs: Val) -> Val {
    let pyp = xar_path_join(td, "fl.py");
    let jsp = xar_path_join(td, "fl.js");
    write_file(pyp, py);
    write_file(jsp, js);
    let (py_ok, py_err) = xar_validate_py(pyp);
    let (js_ok, js_err) = xar_validate_js(jsp);
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let pr = (if (pyb == "") { {
    xar_skip("python3", "float-literals python execution", pyp);
    vec![0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(plain())\n")) });
    let jr = (if (nodeb == "") { {
    xar_skip("node", "float-literals node execution", jsp);
    vec![0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(plain().join(\",\"));\n")) });
    let txt_ok = (if al_truthy(xar_str_contains_p(py, "(3.14159 * (r * r))")) { (if al_truthy(xar_str_contains_p(py, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]")) { (if al_truthy(xar_str_contains_p(py, "al_equal(__xar_m, 1.5)")) { (if al_truthy(xar_str_contains_p(py, "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")")) { (if al_truthy(xar_str_contains_p(js, "(3.14159 * (r * r))")) { (if al_truthy(xar_str_contains_p(js, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,")) { (if al_truthy(xar_str_contains_p(js, "(__xar_m === 1.5)")) { (if al_truthy(xar_str_contains_p(ts, "(3.14159 * (r * r))")) { (if al_truthy(xar_str_contains_p(ts, "-0.0")) { (if al_truthy(xar_str_contains_p(rs, "(3.14159 * (r * r))")) { (if al_truthy(xar_str_contains_p(rs, "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,")) { xar_str_contains_p(rs, "1.5 =>") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let run_ok = ((head(pr) == 0) && ((xar_trim(head(tail(pr))) == "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") && ((head(jr) == 0) && (xar_trim(head(tail(jr))) == "1.5,1e+22,5e-324,0.1,100000,0.25"))));
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(txt_ok) { run_ok } else { None }) } else { None }) } else { None });
    xar_safe_unlink(pyp);
    xar_safe_unlink(jsp);
    xar_st_report("float-literals", ok, (if al_truthy(ok) { "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols" } else { concat("txt=", (if al_truthy(txt_ok) { "t" } else { "nil" }), " run=", (if al_truthy(run_ok) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err, " py=", xar_trim(head(tail(pr))), " js=", xar_trim(head(tail(jr))), "\n", py) }))
}

/// JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
/// and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
// !caps: (!io !fs !exec)
pub fn xar_st_js_ints(td: Val) -> Val {
    let src = concat("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n", "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)", " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)", " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)", " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))", " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")", " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n", "(def bad () (+ 1 1.5))\n", "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("js-integers", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (js, _a, _b, _c, _d) = xar_render_program(forms, "js", None);
        let (ts, _a2, _b2, _c2, _d2) = xar_render_program(forms, "ts", None);
        let nodeb = xar_which_cached("node", td);
        let want = "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30";
        let jr = (if (nodeb == "") { {
    xar_skip("node", "js-integers execution", concat(td, "/x"));
    vec![0, want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n", "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")) });
        let ok = (if (head(jr) == 0) { (if (xar_trim(head(tail(jr))) == want) { (if al_truthy(xar_str_contains_p(js, "9007199254740993n")) { (if al_truthy(xar_str_contains_p(js, "integer model: every Alien integer is a BigInt")) { xar_str_contains_p(ts, "bigint") } else { None }) } else { None }) } else { None }) } else { None });
        xar_st_report("js-integers", ok, (if al_truthy(ok) { "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws" } else { concat("js=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr))) }))
    }
}

/// Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
/// confirming a `nil` `case` key never matches.
// !caps: (!io !fs !exec)
pub fn xar_st_bytes_case(td: Val) -> Val {
    let src = concat("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n", "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n", "(def cm (x) (case x (nil 0) (else 3)))\n");
    xar_with_parsed("bytes-and-nil-case", forms, src, {
    let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
    let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
    let (rs, _a3, _b3, _c3, _d3) = xar_render_program(forms, "rust", None);
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let pr = (if (pyb == "") { {
    xar_skip("python3", "bytes-and-nil-case python execution", concat(td, "/x"));
    vec![0, "[6, 195, 195, 3] 9 3 1 1 9", ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n")) });
    let jr = (if (nodeb == "") { {
    xar_skip("node", "bytes-and-nil-case javascript execution", concat(td, "/x"));
    vec![0, "6,195,195,3 9 3 1 1 9", ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")) });
    let ok = (if (head(pr) == 0) { (if (xar_trim(head(tail(pr))) == "[6, 195, 195, 3] 9 3 1 1 9") { (if (head(jr) == 0) { (if (xar_trim(head(tail(jr))) == "6,195,195,3 9 3 1 1 9") { (if (!(al_truthy(xar_str_contains_p(py, "case None")))) { (if (!(al_truthy(xar_str_contains_p(js, "case null")))) { (if (!(al_truthy(xar_str_contains_p(rs, "None =>")))) { xar_str_contains_p(rs, "approximate: byte-string sub") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("bytes-and-nil-case", ok, (if al_truthy(ok) { "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches" } else { concat("py=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr))) }))
})
}

/// Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
/// defs and deduplicate across all 4 targets.
// !caps: (!io !fs !exec)
pub fn xar_st_shadowing(td: Val) -> Val {
    let src = concat("(def g () 10)\n", "(def- h () 5)\n", "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n", "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n", "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n", "(def f3 (g) (+ g 1))\n", "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n", "(module ShMod\n", "  (export mg mf)\n", "  (def mg () 10)\n", "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n", "(import ShMod)\n", "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n");
    xar_with_parsed("shadowing-dedup", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program_src(src, forms, "rust", None);
    xar_with_py_js_check(td, "shad", py_out, js_out, py_ok, py_err, js_ok, js_err, {
    let py_chk = (if al_truthy(xar_has_all(py_out, "g_2 = 20", "y = (g() + 1)", "return (g_2 + y)", "h_2 = 20", "x_2 = 20", "def f3(g):", "def mf_imp():", "mg_2 = 20")) { (!(al_truthy(xar_str_contains_p(py_out, "par_let(x(")))) } else { None });
    let js_chk = (if al_truthy(xar_has_all(js_out, "const g_2 = 20n;", "const y = (g() + 1n);", "return (g_2 + y);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g)", "const mg_2 = 20n;")) { (!(al_truthy(xar_str_contains_p(js_out, "parLet(x(")))) } else { None });
    let ts_chk = (if al_truthy(xar_has_all(ts_out, "const g_2 = 20n;", "const y = (g() + 1n);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g: unknown)", "const mg_2 = 20n;")) { ((!(al_truthy(xar_str_contains_p(ts_out, "parLet(x(")))) && (!(al_truthy(xar_str_contains_p(ts_out, "const mg = 20n;"))))) } else { None });
    let rs_chk = (if al_truthy(xar_has_all(rs_out, "let g_2 = 20;", "let y = (g() + 1);", "(g_2 + y)", "let h_2 = 20;", "let x_2 = 20;", "let y = (x + 1);", "pub fn f3(g: Val)", "let mg_2 = 20;")) { ((!(al_truthy(xar_str_contains_p(rs_out, "par_let(x(")))) && (!(al_truthy(xar_str_contains_p(rs_out, "let mg = 20;"))))) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { rs_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("shadowing-dedup", ok, (if al_truthy(ok) { "top-level/module def shadowing & Rust let dedup ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
})
})
}

/// Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
/// in JS/Rust, compact preservation, and bad-step rejection.
// !caps: (!io !fs !exec)
pub fn xar_st_thread_last(td: Val) -> Val {
    let src = concat("(def inc (x) (+ x 1))\n", "(def g (a b) (+ a b))\n", "(def h (a b) (- a b))\n", "(def demo () (->> 5 inc (- 20) inc))\n", "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n", "(print (demo))\n", "(print (ord))\n");
    xar_with_parsed("thread-last-render", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (rs_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "rust", None);
    let cmp_out = xar_compact_src_rewrite(src, forms);
    let py_p = xar_path_join(td, "th.py");
    let _w = write_file(py_p, py_out);
    let pyb = xar_which_cached("python3", td);
    let pr = (if (pyb == "") { {
    xar_skip("python3", "thread-last-render python execution", concat(td, "/x"));
    vec![0, "15\n1\n2\n3\n85", ""]
} } else { sys_exec(vec![pyb, py_p], "") });
    let _u = xar_safe_unlink(py_p);
    let py_ok = ((head(pr) == 0) && (xar_trim(nth(1, pr)) == "15\n1\n2\n3\n85"));
    let js_chk = xar_has_all(js_out, "__th_1", "inc(");
    let rs_chk = xar_has_all(rs_out, "__th_1", "inc(");
    let cmp_chk = xar_str_contains_p(cmp_out, "(->> 5 inc (- 20) inc)");
    let bad_chk = ((!al_truthy(xar_thread_step_ok_p(42))) && ((!al_truthy(xar_thread_step_ok_p(true))) && ((!(al_truthy(xar_thread_step_ok_p(vec![true, 1])))) && ((!(al_truthy(xar_thread_step_ok_p(vec![None, 2])))) && ((!(al_truthy(xar_thread_step_ok_p(vec![42, 2])))) && (!(al_truthy(xar_thread_step_ok_p(vec![sym("let"), vec![vec![sym("x"), 1]], sym("x")])))))))));
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_chk) { (if al_truthy(rs_chk) { (if al_truthy(cmp_chk) { bad_chk } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("thread-last-render", ok, (if al_truthy(ok) { "py=15,1,2,3,85 js/rs/compact/bad-step ok" } else { concat("py=", xar_trim(nth(1, pr)), " js=", (if al_truthy(js_chk) { "t" } else { "nil" }), " rs=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " cmp=", (if al_truthy(cmp_chk) { "t" } else { "nil" }), " bad=", (if al_truthy(bad_chk) { "t" } else { "nil" })) }))
})
}

/// ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
/// renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
/// with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
/// Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
/// comments, and malformed inputs) for reader-parity testing.
pub fn xar_rc_snippets() -> Val {
    vec!["(def f (x) (+ x 1) '|;| (+ x 1000))", "(def zz () '|nil)|) (def y () 1)", "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5", "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q", "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)", "(a", "\"abc", "(a |b)", ")", "#(a . b)", "'", "(a '(", "|"]
}

/// Check that two parsed ASTs are structurally equal and format identically via `format-program`.
pub fn xar_rc_same(a: Val, b: Val) -> Val {
    ((a == b) && (format_program(a) == format_program(b)))
}

/// Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
/// yields the exact adapted AST.
// !caps: !try
pub fn xar_rc_check(txt: Val) -> Val {
    let b = xa_try((|| {
    parse_lisp(txt)
}));
    let m = xar_parse_lisp(txt);
    if al_eq(al_at(b, 0), sym("ok")) {
        if head(m).is_none() {
            "tool rejects input the compiler accepts"
        } else if al_truthy(xar_rc_same(xar_vl(al_at(b, 1)), tail(m))) {
            None
        } else {
            "AST differs from the compiler's reader"
        }
    } else if al_truthy(head(m)) {
        "tool accepts input the compiler rejects"
    } else {
        None
    }
}

/// Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
/// mismatch or nil.
// !caps: !try
pub fn xar_rc_check_all(items: Val, i: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let e = xar_rc_check(head(items));
        if e.is_none() {
            xar_rc_check_all(tail(items), al_wrap((i + 1)))
        } else {
            concat("snippet ", i.to_string(), ": ", e)
        }
    }
}

/// Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
// !caps: !fs-ro
pub fn xar_rc_corpus_path() -> Val {
    if (!sys_stat("tests/reader_corpus.aln").is_none()) {
        "tests/reader_corpus.aln"
    } else if (!sys_stat("../tests/reader_corpus.aln").is_none()) {
        "../tests/reader_corpus.aln"
    } else {
        None
    }
}

/// names defined by "def NAME(" lines of a python rendering
pub fn xar_rc_py_def_names(py: String, i: i64, n: i64, acc: XarStrList) -> XarStrList {
    let p = string_find(py, "\ndef ", i);
    if (p < 0) {
        reverse(acc)
    } else {
        let q = string_find(py, "(", al_wrap((p + 5)));
        if (q < 0) {
            reverse(acc)
        } else {
            xar_rc_py_def_names(py, q, n, cons((&py[al_wrap((p + 5))..q] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Return true when all rendered Python `def` names in a list are pairwise distinct.
pub fn xar_rc_distinct_p(names: XarStrList, seen: XarStrSet) -> bool {
    if names.is_none() {
        true
    } else if seen.contains_key(head(names)) {
        None
    } else {
        xar_rc_distinct_p(tail(names), map_put(seen, head(names), true))
    }
}

/// Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
/// `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
// !caps: (!io !fs !exec !try)
pub fn xar_st_reader_parity(td: Val) -> Val {
    let e1 = xar_rc_check_all(xar_rc_snippets(), 0);
    let cp = xar_rc_corpus_path();
    let src = (if cp.is_none() { None } else { read_file(cp) });
    let e2 = (if src.is_none() { None } else { xar_rc_check(src) });
    let pres = (if src.is_none() { cons(true, None) } else { xar_parse_lisp(src) });
    let forms = tail(pres);
    let clash_src = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n";
    let cres = xar_parse_lisp(clash_src);
    if cp.is_none() {
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
    } else {
        print(concat((if e2.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-corpus ", cp, (if e2.is_none() { "" } else { concat(": ", e2) })));
    }
    let ok1 = e1.is_none();
    let ok2 = e2.is_none();
    print(concat((if al_truthy(ok1) { "[PASS] " } else { "[FAIL] " }), "reader-snippets", (if al_truthy(ok1) { "" } else { concat(": ", e1) })));
    let (cpy, _a, _b, _c, _d) = xar_render_program(tail(cres), "py", None);
    let names = xar_rc_py_def_names(concat("\n", cpy), 0, cpy.len(), None);
    let ok3 = (if (names.len() == 5) { xar_rc_distinct_p(names, HashMap::new()) } else { None });
    print(concat((if al_truthy(ok3) { "[PASS] " } else { "[FAIL] " }), "mangled-names-distinct (|a b| a_b |a-b| |a;b|): ", format_sexp(names)));
    if src.is_none() {
        (if al_truthy(ok1) { ok3 } else { None })
    } else {
        let (py, _a1, _b1, _c1, _d1) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program(forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program(forms, "rust", None);
        let cmp = xar_compact_src_rewrite(src, forms);
        let cmp_ast = xar_parse_lisp(cmp);
        let ok4 = (if al_truthy(head(cmp_ast)) { xar_rc_same(tail(cmp_ast), forms) } else { None });
        let pyp = xar_path_join(td, "rc.py");
        let jsp = xar_path_join(td, "rc.js");
        write_file(pyp, py);
        write_file(jsp, js);
        let (py_ok, py_err) = xar_validate_py(pyp);
        let (js_ok, js_err) = xar_validate_js(jsp);
        let all = (if al_truthy(ok1) { (if al_truthy(ok2) { (if al_truthy(ok3) { (if al_truthy(ok4) { (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(xar_str_contains_p(py, "sym(\";\")")) { (if al_truthy(xar_str_contains_p(py, "sym(\"a b\")")) { (if al_truthy(xar_str_contains_p(py, "(x + 1000)")) { (if al_truthy(xar_str_contains_p(js, "(x + 1000n)")) { (if al_truthy(xar_str_contains_p(rs, "(x + 1000)")) { xar_str_contains_p(ts, "(x + 1000n)") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        xar_safe_unlink(pyp);
        xar_safe_unlink(jsp);
        xar_st_report("reader-render-corpus", all, (if al_truthy(all) { "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept" } else { concat("compact=", (if al_truthy(ok4) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err, "\n", py) }))
    }
}

/// Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
/// Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
// !caps: !io
pub fn xar_st_render_py(src: String) -> Val {
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        cons(None, tail(pres))
    } else {
        let (py, _a, _b, _c, _d) = xar_render_program(tail(pres), "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(tail(pres), "js", None);
        let (rs, _a3, _b3, _c3, _d3) = xar_render_program(tail(pres), "rust", None);
        cons(true, vec![py, js, rs])
    }
}

/// Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
/// compare stdout against expected output.
// !caps: (!io !fs !exec)
pub fn xar_st_run_py(td: Val, label: Val, py: Val, tail_2: Val, want: Val) -> Val {
    let pyb = xar_which_cached("python3", td);
    if (pyb == "") {
        xar_skip("python3", label, concat(td, "/x"));
        true
    } else {
        let r = sys_exec(vec![pyb, "-"], concat(py, "\n", tail_2, "\n"));
        ((head(r) == 0) && (xar_trim(head(tail(r))) == want))
    }
}

/// Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
/// literals, and non-UTF-8 byte escaping across Py/JS/Rust.
// !caps: (!io !fs !exec)
pub fn xar_st_fix3(td: Val) -> Val {
    let r1 = xar_st_render_py(concat("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n", "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"));
    let r2 = xar_st_render_py(concat("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n", "(def q () 'a)\n", "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"));
    let r3 = xar_st_render_py("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n");
    let r4 = xar_st_render_py(concat("(def main () (len \"a", bytes_byte(255), "b", bytes_byte(128), "\"))\n(def u () \"caf", bytes_byte(195), bytes_byte(169), "\")\n"));
    let ok1 = (if al_truthy(head(r1)) { (if (!(al_truthy(xar_str_contains_p(head(tail(r1)), "a.b")))) { (if (!(al_truthy(xar_str_contains_p(head(tail(r1)), "c.d")))) { (if (!(al_truthy(xar_str_contains_p(nth(2, r1), "a.b")))) { (if (!(al_truthy(xar_str_contains_p(nth(3, r1), "a::b")))) { xar_st_run_py(td, "slash-binders python execution", head(tail(r1)), "print(main())", "[6, 3, 100]") } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let ok2 = (if al_truthy(head(r2)) { (if al_truthy(xar_str_contains_p(head(tail(r2)), "sym_2(1)")) { (if (!(al_truthy(xar_str_contains_p(head(tail(r2)), "string_to_symbol")))) { (if al_truthy(xar_str_contains_p(head(tail(r2)), "return sym(\"a\")")) { (if al_truthy(xar_str_contains_p(nth(2, r2), "len_2(2n)")) { (if al_truthy(xar_str_contains_p(nth(3, r2), "len_2(2)")) { (if (!(al_truthy(xar_str_contains_p(head(tail(r2)), "al_len")))) { xar_st_run_py(td, "shadowed-builtins python execution", head(tail(r2)), "sym = lambda s: s\nprint(main())", "73") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let ok3 = (if al_truthy(head(r3)) { (if al_truthy(xar_str_contains_p(head(tail(r3)), "float('inf')")) { (if al_truthy(xar_str_contains_p(nth(2, r3), "Infinity")) { (if al_truthy(xar_str_contains_p(nth(3, r3), "f64::INFINITY")) { (if al_truthy(xar_str_contains_p(nth(3, r3), "f64::NEG_INFINITY")) { (if (!(al_truthy(xar_str_contains_p(head(tail(r3)), "case inf:")))) { (if (!(al_truthy(xar_str_contains_p(nth(3, r3), "inf =>")))) { xar_st_run_py(td, "inf-literals python execution", head(tail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let ok4 = (if al_truthy(head(r4)) { (if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udcff")) { (if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udc80")) { (if al_truthy(xar_str_contains_p(head(tail(r4)), concat("caf", bytes_byte(195), bytes_byte(169)))) { (if al_truthy(xar_str_contains_p(nth(2, r4), "\\udcff")) { (if al_truthy(xar_str_contains_p(nth(3, r4), "\\u{FFFD}")) { xar_st_run_py(td, "non-utf8-bytes python execution", head(tail(r4)), "print(main())", "4") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let ok = (if al_truthy(ok1) { (if al_truthy(ok2) { (if al_truthy(ok3) { ok4 } else { None }) } else { None }) } else { None });
    xar_st_report("fix3-slash-shadow-inf-bytes", ok, (if al_truthy(ok) { "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes" } else { concat("slash=", (if al_truthy(ok1) { "t" } else { "nil" }), " shadow=", (if al_truthy(ok2) { "t" } else { "nil" }), " inf=", (if al_truthy(ok3) { "t" } else { "nil" }), " bytes=", (if al_truthy(ok4) { "t" } else { "nil" })) }))
}

/// Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
/// The rendered code is executed under python3 / node and compared with what Alien itself returns.
// !caps: (!io !fs !exec)
pub fn xar_st_sym_case(td: Val) -> Val {
    let src = concat("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n", "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n", "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n", "(def cs (x) (case x (a 1) (b 2) (else 3)))\n", "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n", "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n", "(def ints () (list (int \"", bytes_byte(11), "12\") (int \"", bytes_byte(12), "12\") (int \"", bytes_byte(0), "12\") ", "(int \"12", bytes_byte(0), "5\") (int \" ", bytes_byte(11), "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n");
    let want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1";
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("symbol-case-keys", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program(forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program(forms, "rust", None);
        let pyb = xar_which_cached("python3", td);
        let nodeb = xar_which_cached("node", td);
        let pr = (if (pyb == "") { {
    xar_skip("python3", "symbol-case-keys python execution", concat(td, "/x"));
    vec![0, want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(\",\".join(map(str, main())))\n")) });
        let jr = (if (nodeb == "") { {
    xar_skip("node", "symbol-case-keys javascript execution", concat(td, "/x"));
    vec![0, concat(want, " 0,0,0,12,0,-7,5,0"), ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")) });
        let ok = (if (head(pr) == 0) { (if (xar_trim(head(tail(pr))) == want) { (if (head(jr) == 0) { (if (xar_trim(head(tail(jr))) == concat(want, " 0,0,0,12,0,-7,5,0")) { (if al_truthy(xar_str_contains_p(ts, "const sym = (s: string): symbol => Symbol.for(s)")) { (if al_truthy(xar_str_contains_p(ts, "case sym(\"a\"):")) { (if al_truthy(xar_str_contains_p(rs, "== sym(\"a\")")) { (!(al_truthy(xar_str_contains_p(rs, "const sym")))) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        xar_st_report("symbol-case-keys", ok, (if al_truthy(ok) { "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)" } else { concat("py=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr))) }))
    }
}

/// Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
// !caps: (!io !fs !exec)
pub fn xar_st_docblocks(td: Val) -> Val {
    let src = concat(";;; FILE-HEADER-MUST-NOT-ATTACH\n", ";;; Second file header line\n", "\n", ";;; ========\n", ";; --------\n", ";; Core math module.\r\n", "(module doc.math\n", "  (export Box make-box Val ok-p add-safe)\n", "  ;; Tagged value ADT.\n", "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n", "  (struct Box (x i64))\n", "\n", "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n", "  ;;\n", "  ;;   - preserves extra leading space\n", "  (def add-safe ((x i64) (y i64)) -> i64\n", "    (+ x y)))\n", "\n", "(import doc.math :as dm)\n", "\n", ";; Private helper after elided inline import.\n", "(def- helper-double ((n i64)) -> i64\n", "  (dm/add-safe n n))\n", "\n", ";;; ========\n", ";;; SECTION-BANNER-MUST-NOT-ATTACH\n", ";;; ========\n", "(def no-doc-after-divider ((n i64)) -> i64 n)\n", "\n", ";; Pipe-escaped function docblock.\n", "(def |pipe-fn| ((x i64)) -> i64 x)\n", "\n", ";; Macro docblock.\n", "(defmacro id-mac (x) x)\n");
    xar_with_parsed("docblocks", forms, src, {
    let (py_out, _d1, _s1, _i1, _l1) = xar_render_program_src(src, forms, "py", None);
    let (js_out, _d2, _s2, _i2, _l2) = xar_render_program_src(src, forms, "js", None);
    let (ts_out, _d3, _s3, _i3, _l3) = xar_render_program_src(src, forms, "ts", None);
    let (rs_out, _d4, _s4, _i4, _l4) = xar_render_program_src(src, forms, "rust", None);
    let (go_out, _dg, _sg, _ig, _lg) = xar_render_program_src(src, forms, "go", None);
    let (erl_out, _de, _se, _ie, _le) = xar_render_program_src(src, forms, "erl", None);
    let (py_ann, _d5, _s5, _i5, _l5) = xar_render_program_src(src, forms, "py", true);
    let (js_ann, _d6, _s6, _i6, _l6) = xar_render_program_src(src, forms, "js", true);
    let (rs_ann, _d7, _s7, _i7, _l7) = xar_render_program_src(src, forms, "rust", true);
    xar_with_py_js_check(td, "doc", py_out, js_out, py_ok, py_err, js_ok, js_err, xar_with_py_js_check(td, "docann", py_ann, js_ann, pya_ok, pya_err, jsa_ok, jsa_err, {
    let py_chk = (if al_truthy(xar_has_all(py_out, "# Core math module.\n# module doc.math", "# Tagged value ADT.\n", "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n", "# Private helper after elided inline import.\n# local\ndef helper_double", "# Pipe-escaped function docblock.\n", "# Macro docblock.\n")) { (if al_truthy(xar_has_all(py_ann, "# Alien: ", "# Private helper after elided inline import.")) { ((!(al_truthy(xar_str_contains_p(py_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(py_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(py_out, "TRAILING-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(py_out, "========")))) && ((!(al_truthy(xar_str_contains_p(py_out, "--------")))) && (!(al_truthy(xar_str_contains_p(py_out, "\r"))))))))) } else { None }) } else { None });
    let js_chk = (if al_truthy(xar_has_all(js_out, "/** Core math module. */\n// module doc.math", "/** Tagged value ADT. */\n", "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n", "/** Private helper after elided inline import. */\n// local\n", "/** Macro docblock. */\n")) { (if al_truthy(xar_has_all(js_ann, "// Alien: ", "/** Private helper after elided inline import. */")) { ((!(al_truthy(xar_str_contains_p(js_out, "*/ alert(1)")))) && ((!(al_truthy(xar_str_contains_p(js_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(js_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(js_out, "TRAILING-MUST-NOT-ATTACH")))) && (!(al_truthy(xar_str_contains_p(js_out, "========")))))))) } else { None }) } else { None });
    let ts_chk = (if al_truthy(xar_has_all(ts_out, "/** Core math module. */\nexport namespace doc.math", "  /** Tagged value ADT. */\n", "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n", "/** Private helper after elided inline import. */\n")) { ((!(al_truthy(xar_str_contains_p(ts_out, "*/ alert(1)")))) && ((!(al_truthy(xar_str_contains_p(ts_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(ts_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && (!(al_truthy(xar_str_contains_p(ts_out, "TRAILING-MUST-NOT-ATTACH"))))))) } else { None });
    let rs_chk = (if al_truthy(xar_has_all(rs_out, "/// Core math module.\npub mod doc {", "        /// Tagged value ADT.\n", "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe", "/// Private helper after elided inline import.\n// local\nfn helper_double", "/// Macro docblock.\n")) { (if al_truthy(xar_has_all(rs_ann, "// Alien: ", "/// Private helper after elided inline import.")) { ((!(al_truthy(xar_str_contains_p(rs_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(rs_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(rs_out, "TRAILING-MUST-NOT-ATTACH")))) && (!(al_truthy(xar_str_contains_p(rs_out, "========"))))))) } else { None }) } else { None });
    let go_chk = (if al_truthy(xar_has_all(go_out, "// Core math module.\n// module doc.math", "// Pipe-escaped function docblock.\nfunc pipeFn", "// Private helper after elided inline import.\n// local\nfunc helperDouble")) { ((!(al_truthy(xar_str_contains_p(go_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(go_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && (!(al_truthy(xar_str_contains_p(go_out, "TRAILING-MUST-NOT-ATTACH")))))) } else { None });
    let erl_chk = (if al_truthy(xar_has_all(erl_out, "%% Core math module.\n% module doc.math", "%% Pipe-escaped function docblock.\n% -spec pipe_fn(", "%% Private helper after elided inline import.\n% local\n")) { ((!(al_truthy(xar_str_contains_p(erl_out, "FILE-HEADER-MUST-NOT-ATTACH")))) && ((!(al_truthy(xar_str_contains_p(erl_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) && (!(al_truthy(xar_str_contains_p(erl_out, "TRAILING-MUST-NOT-ATTACH")))))) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(pya_ok) { (if al_truthy(jsa_ok) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { (if al_truthy(rs_chk) { (if al_truthy(go_chk) { erl_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("docblocks", ok, (if al_truthy(ok) { "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " pya_ok=", xar_okstr(pya_ok, pya_err), " jsa_ok=", xar_okstr(jsa_ok, jsa_err), " py_chk=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js_chk=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts_chk=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs_chk=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " go_chk=", (if al_truthy(go_chk) { "t" } else { "nil" }), " erl_chk=", (if al_truthy(erl_chk) { "t" } else { "nil" }), " py_err=", py_err, " js_err=", js_err) }))
}))
})
}

/// Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
// !caps: (!io !fs !exec)
pub fn xar_st_go_check_one(td: Val, stem: Val, src_go: Val) -> Val {
    let gp = xar_path_join(td, concat(stem, ".go"));
    write_file(gp, src_go);
    let (ok, err) = xar_validate_go(gp);
    xar_safe_unlink(gp);
    (ok, err)
}

/// Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
// !caps: (!io !fs !exec)
pub fn xar_st_go(td: Val) -> Val {
    let norm_ok = ((xar_norm_lang("go") == "go") && ((xar_norm_lang("golang") == "go") && (xar_norm_lang("GoLang") == "go")));
    let rich_src = concat(";;; ============================================================================\n", ";;; Section 1: Should NOT attach as docblock\n", ";;; ============================================================================\n", "(def no-banner-doc ((x i64)) -> i64 x)\n\n", ";; Detached comment before blank line.\n\n", "(def detached-doc ((x i64)) -> i64 x)\n\n", ";; Core ADT module.\n", "(module adt.core\n", "  ;; Generic option sum type.\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n", "  ;; Boxed value struct.\n", "  (struct (Box a) (val a))\n", "  ;; Unwraps positive option values.\n", "  ;; Falls back when None or non-positive.\n", "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n", "    (decreases fb)\n", "    (match opt\n", "      (None fb)\n", "      ((Some v) :when (> v 0) v)\n", "      ((Some _) fb)))\n", "  ;; Pure macro inside module.\n", "  (defmacro when-ok (c &rest body)\n", "    `(if ,c (progn ,@body) nil)))\n\n", "(import adt.core :as adt)\n\n", ";; Injective mangling + Go keywords + literals + actors.\n", "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n", "  (+ type func range select))\n", "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n", "  (let* ((big 1000000000000000000000000000000)\n", "         (inf 1e999)\n", "         (ninf -1e999)\n", "         (nan (f64/ (f64 0) (f64 0)))\n", "         (raw \"a\\nb\\t\\\"", bytes_byte(255), bytes_byte(128), "caf", bytes_byte(195), bytes_byte(169), "\")\n", "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n", "         (res (adt/unwrap-pos opt 0))\n", "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n", "         (rm (recv-match\n", "               ((or 'ping 'pong) 1)\n", "               ((:after 100) 0))))\n", "    (with-arena\n", "      (catch-return\n", "        (if (> res 0)\n", "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n", "          (foo-bar 1 2 3 4))))))\n", "(def punct-arg (|-|) (+ |-| 1))\n");
    let pres1 = xar_parse_lisp(xar_st_synthetic_src());
    let pres2 = xar_parse_lisp(rich_src);
    if (head(pres1).is_none() || head(pres2).is_none()) {
        xar_st_report("go-renderer", None, "failed to parse go self-test sources")
    } else {
        let (go_syn, _d1, _s1, _e1, _l1) = xar_render_program(tail(pres1), "go", true);
        let (go_rich, _d2, _s2, _e2, _l2) = xar_render_program_src(rich_src, tail(pres2), "go", None);
        let (go_rich_ann, _d3, _s3, _e3, _l3) = xar_render_program_src(rich_src, tail(pres2), "go", true);
        let (ok1, err1) = xar_st_go_check_one(td, "go_syn", go_syn);
        let (ok2, err2) = xar_st_go_check_one(td, "go_rich", go_rich);
        let (ok3, err3) = xar_st_go_check_one(td, "go_rich_ann", go_rich_ann);
        let syn_chk = xar_has_all(go_syn, "// [Alien pure view (go)", "package alien", "// Alien: ", "type Pt struct", "func makePt(", "switch ", "alSym(", "alWrap(");
        let rich_chk = (if al_truthy(xar_has_all(go_rich, "type AdtCore__Option[A any] interface", "type AdtCore__None[A any] struct{}", "type AdtCore__Some[A any] struct", "type AdtCore__Result[Ok any, Err any] interface", "\tVal Ok\n", "\tMsg Err\n", "type AdtCore__Box[A any] struct", "func adt_core__whenOk(c any, body ...any)", "func fooBar(", "func foo_bar(", "type_ int64", "func_ int64", "range_ int64", "select_ int64", "alBigInt(\"1000000000000000000000000000000\")", "alInf(1)", "alInf(-1)", "\\xff\\x80", "alAssert(", "// decreases: ", "// !caps: !actors", "alFuture(", "alRecvTimeout(", "alCatchReturn(", "alQuasiquote(", "_, ok := __xar_m.(AdtCore__None)", "_, ok := __xar_m.(AdtCore__Some)", "if r := recover(); r != nil")) { ((!(al_truthy(xar_str_contains_p(go_rich, "alIsStruct")))) && ((!(al_truthy(xar_str_contains_p(go_rich, "func punctArg(_ ")))) && (!(al_truthy(xar_str_contains_p(go_rich, "import \"")))))) } else { None });
        let doc_chk = (if al_truthy(xar_has_all(go_rich, "// Core ADT module.\n// module adt.core\n", "// Generic option sum type.\ntype AdtCore__Option", "// Boxed value struct.\ntype AdtCore__Box", "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos", "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar")) { (if (!(al_truthy(xar_str_contains_p(go_rich, "Should NOT attach")))) { (if (!(al_truthy(xar_str_contains_p(go_rich, "Detached comment")))) { xar_has_all(go_rich_ann, "// Alien: ", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar") } else { None }) } else { None }) } else { None });
        let ok = (if al_truthy(norm_ok) { (if al_truthy(ok1) { (if al_truthy(ok2) { (if al_truthy(ok3) { (if al_truthy(syn_chk) { (if al_truthy(rich_chk) { doc_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        xar_st_report("go-renderer", ok, (if al_truthy(ok) { concat("gofmt=", xar_okstr(ok1, err1), "/", xar_okstr(ok2, err2), "/", xar_okstr(ok3, err3), ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok") } else { concat("norm=", (if al_truthy(norm_ok) { "t" } else { "nil" }), " ok1=", xar_okstr(ok1, err1), " ok2=", xar_okstr(ok2, err2), " ok3=", xar_okstr(ok3, err3), " syn=", (if al_truthy(syn_chk) { "t" } else { "nil" }), " rich=", (if al_truthy(rich_chk) { "t" } else { "nil" }), " doc=", (if al_truthy(doc_chk) { "t" } else { "nil" }), " e1=", err1, " e2=", err2, " e3=", err3) }))
    }
}

/// Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
// !caps: (!io !fs !exec)
pub fn xar_st_erl(td: Val) -> Val {
    let src = concat(";;; ============================================================================\n", ";;; Section 1: Erlang self-test\n", ";;; ============================================================================\n", "\n", ";; Detached comment followed by blank line must NOT attach.\n", "\n", ";; Option ADT for testing tagged tuples.\n", "(data (Option a) (None) (Some (val a)))\n", ";; Point record.\n", "(defstruct pt x y)\n", ";; Helper with shadowed let* bindings.\n", "(def- helper-inc ((x i64))\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", ";; Actor demo with spawn, send, recv-match, and timeout.\n", "(def actor-demo ((opt (Option i64))) !actors\n", "  (let* ((me (self))\n", "         (_p (spawn helper-inc (list 5)))\n", "         (_s (send me (Some 42)))\n", "         (v (match opt\n", "              (None 0)\n", "              ((Some n) :when (> n 0) n)\n", "              ((Some _) 0)))\n", "         (r (recv-match\n", "              ((Some m) :when (> m 0) m)\n", "              ((:after 100) nil))))\n", "    (if (and r (> v 0))\n", "      (+ r v 1000000000000000000000000000000)\n", "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n", "(def foo-bar (x) x)\n", "(def foo_bar (x) (+ x 1))\n", "(def case (after) (if after 1 2))\n", "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n", "(def under-arg (__) (+ __ 1))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("erlang-renderer", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (out, df, st, ef, _lines) = xar_render_program_src(src, forms, "erl", None);
        let (out_ann, _df2, _st2, _ef2, _l2) = xar_render_program_src(src, forms, "erl", true);
        let (out_nodoc, _df3, _st3, _ef3, _l3) = xar_render_program(forms, "erl", None);
        let ep = xar_path_join(td, "alien_mod.erl");
        write_file(ep, out);
        let (erlc_ok, erlc_err) = xar_validate_erl(ep, td);
        xar_safe_unlink(ep);
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"));
        let ok_hdr = xar_has_all(out, "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]", "-module(alien_mod).", "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1]).");
        let ok_no_priv = (!(al_truthy(xar_str_contains_p(out, "helper_inc/1"))));
        let ok_structs = xar_has_all(out, "-record(pt, {x, y}).", "%% -type option(A) :: {none} | {some, A}.", "make_pt(X, Y) -> #pt{x = X, y = Y}.");
        let ok_shadow = xar_has_all(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))");
        let ok_actors = xar_has_all(out, "self()", "spawn(fun() -> helper_inc(5) end)", "(Me ! {some, 42})", "receive", "{some, M} when (M > 0) -> M", "after 100 ->");
        let ok_exprs = (if al_truthy(xar_has_all(out, "case ", "true -> ", "false -> ", "1000000000000000000000000000000", "al_vec([1, 2])", "#{k => 1}", "al_wrap(", "al_truthy(", "case_(After) ->", "when ((X =/= nil) andalso (X =/= false)) -> 1", "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2", "under_arg(_V) ->")) { ((!(al_truthy(xar_str_contains_p(out, "when al_truthy(")))) && ((!(al_truthy(xar_str_contains_p(out, "when (al_truthy(")))) && (!(al_truthy(xar_str_contains_p(out, "under_arg(_)")))))) } else { None });
        let ok_no_unused_helpers = (!(al_truthy(xar_str_contains_p(out, "al_div("))));
        let ok_docs = (if al_truthy(xar_has_all(out, "%% Option ADT for testing tagged tuples.\n%% -type option(A)", "%% Point record.\n-record(pt, {x, y}).", "%% Helper with shadowed let* bindings.\n% local\n", "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors")) { (if (!(al_truthy(xar_str_contains_p(out, "Detached comment")))) { (if (!(al_truthy(xar_str_contains_p(out, "Section 1: Erlang self-test")))) { (if al_truthy(xar_has_all(out_ann, "% Alien: (def actor-demo", "%% Actor demo with spawn")) { (if (!(al_truthy(xar_str_contains_p(out_nodoc, "%% Actor demo with spawn")))) { xar_str_contains_p(out_nodoc, "-module(alien_mod).") } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        let ok_counts = ((df == 7) && ((st == 2) && (ef == 1)));
        let ok = (if al_truthy(erlc_ok) { (if al_truthy(ok_hdr) { (if al_truthy(ok_no_priv) { (if al_truthy(ok_structs) { (if al_truthy(ok_shadow) { (if al_truthy(ok_actors) { (if al_truthy(ok_exprs) { (if al_truthy(ok_no_unused_helpers) { (if al_truthy(ok_docs) { ok_counts } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        xar_st_report("erlang-renderer", ok, (if al_truthy(ok) { concat("erlc=", xar_okstr(erlc_ok, erlc_err), " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok") } else { concat("erlc=", xar_okstr(erlc_ok, erlc_err), " err=", xar_trim(erlc_err), " hdr=", ok_hdr.to_string(), " nopriv=", ok_no_priv.to_string(), " structs=", ok_structs.to_string(), " shadow=", ok_shadow.to_string(), " actors=", ok_actors.to_string(), " exprs=", ok_exprs.to_string(), " unused=", ok_no_unused_helpers.to_string(), " docs=", ok_docs.to_string(), " counts=", ok_counts.to_string()) }))
    }
}

/// Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
pub fn xar_st_compact_shadow_kept_p(src: String) -> bool {
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        None
    } else {
        let forms = tail(pres);
        let (cmp, _a, _b, _c, _d) = xar_render_compact(forms, "", None);
        let (cs, _e, _f, _g, _h) = xar_render_compact_src(src, forms, None);
        (if al_truthy(xar_str_contains_p(cmp, "(map-get-or m")) { xar_str_contains_p(cs, "(map-get-or m") } else { None })
    }
}

/// Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
/// container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
/// and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
// !caps: (!io !fs !exec)
pub fn xar_st_containers_and_helpers(td: Val) -> Val {
    let src = concat("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n", "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n", "  (let* (((u (!vec i64)) v)\n", "         (a (map-get-or m \"a\" 99))\n", "         (b (get-or m \"nilk\" 99))\n", "         (c (map-get-or m \"missing\" 7))\n", "         (d (vec-get-or u -1 -1))\n", "         (e (vec-get-or u 9 -5))\n", "         (f (pvec-get-or p 0 -2))\n", "         (g (pvec-get-or p -9 -3))\n", "         (h (list-head-or xs 11))\n", "         (k (list-head-or nil 13)))\n", "    (list a b c d e f g h k)))\n", "(def parse-demo ((s str)) (try-parse-lisp s))\n", "(def run-demo ()\n", "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("containers-and-helpers", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a1, _b1, _c1, _d1) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program(forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program(forms, "rust", None);
        let (go_out, _a5, _b5, _c5, _d5) = xar_render_program(forms, "go", None);
        let (erl_out, _a6, _b6, _c6, _d6) = xar_render_program(forms, "erl", None);
        let (cmp, _a7, _b7, _c7, _d7) = xar_render_compact(forms, "", None);
        let gp = xar_path_join(td, "ct_helpers.go");
        let ep = xar_path_join(td, "alien_mod.erl");
        write_file(gp, go_out);
        write_file(ep, erl_out);
        let (go_fmt_ok, go_fmt_err) = xar_validate_go(gp);
        let (erlc_ok, erlc_err) = xar_validate_erl(ep, td);
        xar_safe_unlink(gp);
        xar_safe_unlink(ep);
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"));
        let pyb = xar_which_cached("python3", td);
        let nodeb = xar_which_cached("node", td);
        let py_want = "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
        let js_want = "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
        let py_drv = concat(py, "\ndef _chk(fn):\n", "    try:\n", "        fn()\n", "        return 'bad'\n", "    except TypeError:\n", "        return 'ok'\n", "print(\",\".join(map(str, run_demo()))", " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))", " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))", " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))", " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))", " + '|' + _chk(lambda: al_list_head_or('abc', -1))", " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n");
        let js_drv = concat(js, "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n", "console.log(runDemo().map(String).join(',')", " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))", " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))", " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))", " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))", " + '|' + _chk(() => al_list_head_or('abc', -1n))", " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n");
        let pr = (if (pyb == "") { {
    xar_skip("python3", "containers-and-helpers python", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], py_drv) });
        let jr = (if (nodeb == "") { {
    xar_skip("node", "containers-and-helpers node", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], js_drv) });
        let py_ok = (if (head(pr) == 0) { (if (xar_trim(head(tail(pr))) == py_want) { xar_has_all(py, "pv: list[int]", "uv: list[str]", "um: dict[str, int]", "pr: tuple[str, int]", "u: list[int] = v  # !unique", "try_parse_lisp(s)") } else { None }) } else { None });
        let js_ok = (if (head(jr) == 0) { (if (xar_trim(head(tail(jr))) == js_want) { xar_str_contains_p(js, "tryParseLisp(s)") } else { None }) } else { None });
        let ts_ok = xar_has_all(ts, "pv: readonly bigint[]", "uv: readonly string[]", "um: ReadonlyMap<string, bigint>", "pr: [string, bigint]", "nested: readonly (readonly bigint[])[]", "const u: readonly bigint[] = v; // !unique", "al_map_get_or", "al_vec_get_or", "al_list_head_or");
        let rs_ok = xar_has_all(rs, "pv: Vec<i64>", "uv: Vec<String>", "um: HashMap<String, i64>", "pr: (String, i64)", "let u: Vec<i64> = v; // !unique", "try_parse_lisp(s)");
        let go_ok = (if al_truthy(go_fmt_ok) { xar_has_all(go_out, "Pv []int64", "Uv []string", "Um map[string]int64", "Nested [][]int64", "alMapGetOr(", "alVecGetOr(", "alListHeadOr(", "tryParseLisp(s)") } else { None });
        let erl_ok = (if al_truthy(erlc_ok) { xar_has_all(erl_out, "list(integer())", "#{string() => integer()}", "al_map_get_or(", "al_vec_get_or(", "al_list_head_or(", "al_try_parse_lisp(S)") } else { None });
        let cmp_re = xar_parse_lisp(cmp);
        let sh_ok = (if al_truthy(xar_st_compact_shadow_kept_p("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n")) { (if al_truthy(xar_st_compact_shadow_kept_p("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n")) { (if al_truthy(xar_st_compact_shadow_kept_p("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n")) { xar_st_compact_shadow_kept_p("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n") } else { None }) } else { None }) } else { None });
        let cmp_ok = (if (!head(cmp_re).is_none()) { (if al_truthy(xar_has_all(cmp, "(pvec i64)", "(!vec i64)", "(!map str i64)", "(get-or m", "(vec-get-or u", "(pvec-get-or p", "(list-head-or xs", "(try-parse-lisp s)")) { sh_ok } else { None }) } else { None });
        let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(ts_ok) { (if al_truthy(rs_ok) { (if al_truthy(go_ok) { (if al_truthy(erl_ok) { cmp_ok } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        xar_st_report("containers-and-helpers", ok, (if al_truthy(ok) { "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok" } else { concat("py=", py_ok.to_string(), ":", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js=", js_ok.to_string(), ":", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr)), " ts=", ts_ok.to_string(), " rs=", rs_ok.to_string(), " go=", go_ok.to_string(), ":", go_fmt_err, " erl=", erl_ok.to_string(), ":", erlc_err, " cmp=", cmp_ok.to_string(), " sh=", sh_ok.to_string()) }))
    }
}

/// R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
// !caps: (!io !fs !exec)
pub fn xar_st_r4_10_match(td: Val) -> Val {
    let src = concat("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n", "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n", "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n", "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n", "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n", "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("r4-10-match-or-cons-rust", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program(forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program(forms, "rust", None);
        xar_with_py_js_check(td, "r410", py, js, py_ok, py_err, js_ok, js_err, {
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let py_want = "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope";
    let pr = (if (pyb == "") { {
    xar_skip("python3", "r4-10 python execution", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), ", "fexpr(A(10, 3)), fexpr(B(3, 10)), ", "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")) });
    let js_want = "7,7,7,0,8,8";
    let jr = (if (nodeb == "") { {
    xar_skip("node", "r4-10 node execution", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), ", "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")) });
    let py_run = ((head(pr) == 0) && (xar_trim(head(tail(pr))) == py_want));
    let js_run = ((head(jr) == 0) && (xar_trim(head(tail(jr))) == js_want));
    let rs_ok = (if al_truthy(xar_has_all(rs, "E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()")) { ((!(al_truthy(xar_str_contains_p(rs, "y_2")))) && ((!(al_truthy(xar_str_contains_p(rs, "x_2")))) && ((!(al_truthy(xar_str_contains_p(rs, "===")))) && (!(al_truthy(xar_str_contains_p(rs, "null"))))))) } else { None });
    let ts_ok = xar_has_all(ts, "const x = __xar_m.x;", "const y = __xar_m.y;");
    let py_txt = (if al_truthy(xar_has_all(py, "case A(x, y) | B(y, x):", "case [a, b, *rest]:")) { (!(al_truthy(xar_str_contains_p(py, "*[")))) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_run) { (if al_truthy(js_run) { (if al_truthy(rs_ok) { (if al_truthy(ts_ok) { py_txt } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("r4-10-match-or-cons-rust", ok, (if al_truthy(ok) { "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_run=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js_run=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr)), " rs=", (if al_truthy(rs_ok) { "t" } else { "nil" }), " ts=", (if al_truthy(ts_ok) { "t" } else { "nil" }), " py_txt=", (if al_truthy(py_txt) { "t" } else { "nil" })) }))
})
    }
}

/// Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
// !caps: !try
pub fn xar_st_render_raises_p(forms: Val, lang: Val) -> Val {
    let r = xa_try((|| {
    let (out, _d, _s, _e, _l) = xar_render_program(forms, lang, None);
    out
}));
    (!(al_eq(al_at(r, 0), sym("ok"))))
}

/// Tests whether rendering fails closed for every language in a list.
// !caps: !try
pub fn xar_st_render_raises_all_p(forms: Val, langs: Val) -> Val {
    if langs.is_none() {
        true
    } else if al_truthy(xar_st_render_raises_p(forms, head(langs))) {
        xar_st_render_raises_all_p(forms, tail(langs))
    } else {
        None
    }
}

/// Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
/// compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
// !caps: (!io !fs !exec !try)
pub fn xar_st_else_or_patterns(td: Val) -> Val {
    let src = concat("(data Wrapper (WrapElse (item any)))\n", "(data Pair2 (P2 (a any) (b any)))\n", "(def f ()\n", "  (let ((else 1))\n", "    (list (match (WrapElse 99) ((WrapElse else) else))\n", "          (match (P2 3 4) ((P2 _ else) else))\n", "          (match 7 (else else))\n", "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n", "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n", "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n");
    let nogo_src = concat("(data Wrapper (WrapElse (item any)))\n", "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n");
    let asym_src = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n";
    let pres = xar_parse_lisp(src);
    let gres = xar_parse_lisp(nogo_src);
    let ares = xar_parse_lisp(asym_src);
    if (head(pres).is_none() || head(gres).is_none() || head(ares).is_none()) {
        xar_st_report("else-or-pattern-semantics", None, "self-test source parse error")
    } else {
        let forms = tail(pres);
        let gforms = tail(gres);
        let aforms = tail(ares);
        let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (rs, _a3, _b3, _c3, _d3) = xar_render_program(gforms, "rust", None);
        let (er, _a4, _b4, _c4, _d4) = xar_render_program(gforms, "erl", None);
        let (go, _a5, _b5, _c5, _d5) = xar_render_program(gforms, "go", None);
        xar_with_py_js_check(td, "elsepat", py, js, py_ok, py_err, js_ok, js_err, {
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let py_want = "[99, 4, 1, 5, 8] 0 3 0";
    let pr = (if (pyb == "") { {
    xar_skip("python3", "else-pattern python execution", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n")) });
    let js_want = "99,4,1,5,8 0 3 0";
    let jr = (if (nodeb == "") { {
    xar_skip("node", "else-pattern node execution", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")) });
    let py_run = ((head(pr) == 0) && (xar_trim(head(tail(pr))) == py_want));
    let js_run = ((head(jr) == 0) && (xar_trim(head(tail(jr))) == js_want));
    let rs_ok = (!(al_truthy(xar_str_contains_p(rs, "WrapElse(_)"))));
    let er_ok = (!(al_truthy(xar_str_contains_p(er, "{wrapelse, _} -> Else"))));
    let go_ok = xar_has_all(go, "else__2 := __xar_m.", ".Item", "return else__2");
    let rej_asym = xar_st_render_raises_all_p(aforms, vec!["py", "js", "ts", "rust", "go", "erl"]);
    let rej_guard = xar_st_render_raises_all_p(forms, vec!["rust", "erl", "go"]);
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_run) { (if al_truthy(js_run) { (if al_truthy(rs_ok) { (if al_truthy(er_ok) { (if al_truthy(go_ok) { (if al_truthy(rej_asym) { rej_guard } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("else-or-pattern-semantics", ok, (if al_truthy(ok) { "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded/go binding ors fail closed" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py_run=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js_run=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr)), " rs=", (if al_truthy(rs_ok) { "t" } else { "nil" }), " erl=", (if al_truthy(er_ok) { "t" } else { "nil" }), " go=", (if al_truthy(go_ok) { "t" } else { "nil" }), " rej_asym=", (if al_truthy(rej_asym) { "t" } else { "nil" }), " rej_guard=", (if al_truthy(rej_guard) { "t" } else { "nil" })) }))
})
    }
}

/// R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
// !caps: (!io !fs !exec)
pub fn xar_st_r4_11_sem(td: Val) -> Val {
    let src = concat("(def f ()\n", "  (list (eq t 1) (equal 1 1.0)\n", "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n", "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n", "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n", "        (+ (+) 1) (* (*) 5)\n", "        (not t) (not nil)\n", "        (int \"12abc\") (int \"abc\") (int -3.7)\n", "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n", "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n", "        (case (= 1 1) (1 10) (else 20))\n", "        (case 1.0 (1 10) (else 30))))\n", "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("r4-11-sem-parity", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program(forms, "ts", None);
        xar_with_py_js_check(td, "r411", py, js, py_ok, py_err, js_ok, js_err, {
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let py_want = "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]";
    let pr = (if (pyb == "") { {
    xar_skip("python3", "r4-11 python execution", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n")) });
    let js_want = "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9";
    let jr = (if (nodeb == "") { {
    xar_skip("node", "r4-11 node execution", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")) });
    let py_run = ((head(pr) == 0) && (xar_trim(head(tail(pr))) == py_want));
    let js_run = ((head(jr) == 0) && (xar_trim(head(tail(jr))) == js_want));
    let ts_ok = xar_has_all(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n");
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_run) { (if al_truthy(js_run) { ts_ok } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("r4-11-sem-parity", ok, (if al_truthy(ok) { "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr)), " ts=", (if al_truthy(ts_ok) { "t" } else { "nil" })) }))
})
    }
}

/// Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
/// dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
// !caps: (!io !fs !exec)
pub fn xar_st_rev_parity(td: Val) -> Val {
    let src = concat("(data E (A (x any) (y any)) (B (y any) (x any)))\n", "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n", "(def mcons (xs)\n", "  (match xs\n", "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n", "    ((cons a (cons b rest)) (list a b rest))\n", "    (nil 'empty)\n", "    (_ 'other)))\n", "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n", "(def mguard-shadow (e)\n", "  (+ 10 (match e\n", "          ((or (A not _) (B _ not)) :when (not 1) 5)\n", "          (_ 0))))\n", "(def sem-extra ()\n", "  (list\n", "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n", "    (equal (map 1 10) (map t 10))\n", "    (equal (map 1 10) (map 1.0 10))\n", "    (equal (map 1 10) (map 1 10))\n", "    (mguard-shadow (A (lambda (z) 0) 99))\n", "    (mguard-shadow (B 99 (lambda (z) 0)))\n", "    (mguard-shadow (A (lambda (z) nil) 99))\n", "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n", "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n", "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("rev-h5-m1-m3-m4-l1-l2", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a, _b, _c, _d) = xar_render_program(forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program(forms, "js", None);
        xar_with_py_js_check(td, "revp", py, js, py_ok, py_err, js_ok, js_err, {
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let py_want = "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]";
    let pr = (if (pyb == "") { {
    xar_skip("python3", "rev-parity python execution", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")) });
    let js_want = "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null";
    let jr = (if (nodeb == "") { {
    xar_skip("node", "rev-parity node execution", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(semExtra().map(String).join(\",\"));\n")) });
    let py_run = ((head(pr) == 0) && (xar_trim(head(tail(pr))) == py_want));
    let js_run = ((head(jr) == 0) && (xar_trim(head(tail(jr))) == js_want));
    let py_txt = (if (!(al_truthy(xar_str_contains_p(py, "case 1:")))) { xar_has_all(py, "al_num_eq(", "rest = rest or None") } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(py_run) { (if al_truthy(js_run) { py_txt } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("rev-h5-m1-m3-m4-l1-l2", ok, (if al_truthy(ok) { "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok" } else { concat("py_ok=", xar_okstr(py_ok, py_err), " js_ok=", xar_okstr(js_ok, js_err), " py=", xar_trim(head(tail(pr))), " ", xar_trim(nth(2, pr)), " js=", xar_trim(head(tail(jr))), " ", xar_trim(nth(2, jr)), " txt=", (if al_truthy(py_txt) { "t" } else { "nil" })) }))
})
    }
}

/// Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
// !caps: !io
pub fn xar_st_sol_5_compact() -> Val {
    let src = concat("(def q () `(defun foo () (string-append \"a\" \"b\")))\n", "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n", "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n", "(def s (|cat|) (string-append \"a\" \"b\"))\n", "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def ok-act () (string-append \"a\" \"b\"))\n");
    xar_with_parsed("sol-5-compact-qq-bar", forms, src, {
    let (out_src, _d, _s, _i, _l) = xar_render_compact_src(src, forms, HashMap::new());
    let (out_ast, _d2, _s2, _i2, _l2) = xar_render_compact(forms, "", HashMap::new());
    let src_ok = (if al_truthy(xar_has_all(out_src, "`(defun foo () (string-append \"a\" \"b\"))", ",(cat x \"b\")", "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))", "(quasiquote (defun bar () (string-append \"x\" \"y\")))", "(def s (|cat|) (string-append \"a\" \"b\"))", "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act () (cat \"a\" \"b\"))")) { (!(al_truthy(xar_str_contains_p(out_src, "`(def foo")))) } else { None });
    let ast_ok = (if al_truthy(xar_has_all(out_ast, "(quasiquote (defun foo nil (string-append \"a\" \"b\")))", "(unquote (cat x \"b\"))", "(unquote (string-append \"c\" \"d\"))", "(unquote (cat x \"e\"))", "(def s (cat) (string-append \"a\" \"b\"))", "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act ()\n  (cat \"a\" \"b\"))")) { (!(al_truthy(xar_str_contains_p(out_ast, "(quasiquote (def foo")))) } else { None });
    let ok = (if al_truthy(src_ok) { ast_ok } else { None });
    xar_st_report("sol-5-compact-qq-bar", ok, (if al_truthy(ok) { "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders" } else { concat("src_ok=", (if al_truthy(src_ok) { "t" } else { "nil" }), " ast_ok=", (if al_truthy(ast_ok) { "t" } else { "nil" }), "\nSRC:\n", out_src, "\nAST:\n", out_ast) }))
})
}

/// Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
/// colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
// !caps: (!io !fs !exec)
pub fn xar_st_wave2_edge_checks(td: Val) -> Val {
    let src = concat("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n", "(type (ColAlias a-b a_b) (pair a-b a_b))\n", "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n", "(def (take-uniq a) ((x !a)) -> !a x)\n", "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n", "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n", "(module Outer (module Inner (type DeepAlias i64)))\n", "(type (UnderTp _) i64)\n", "(type (UnderUse _) _)\n", "(type (ExtraList a b) (list a b))\n", "(type (ExtraPair a b c) (pair a b c))\n", "(type (ExtraStruct a b) (struct a b))\n", "(type (BadHead a) ((i64 a) i64))\n", "(type (ImpFn a b) (fn (a . b) i64))\n", "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n", "(import ValOnly)\n", "(type foo i64)\n", "(type bar foo)\n", "(type node i64)\n", "(type (list a) a)\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        (None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a1, _b1, _c1, _d1) = xar_render_program_src(src, forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program_src(src, forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program_src(src, forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program_src(src, forms, "rust", None);
        let (go_out, _a5, _b5, _c5, _d5) = xar_render_go_program_src(src, forms, None);
        let (erl_out, _a6, _b6, _c6, _d6) = xar_render_program_src(src, forms, "erl", None);
        let (cmp_ast, _a7, _b7, _c7, _d7) = xar_render_compact(forms, "", HashMap::new());
        let pyp = xar_path_join(td, "w2_edge.py");
        let jsp = xar_path_join(td, "w2_edge.js");
        let gp = xar_path_join(td, "w2_edge.go");
        let ep = xar_path_join(td, "alien_mod.erl");
        write_file(pyp, py);
        write_file(jsp, js);
        write_file(gp, go_out);
        write_file(ep, erl_out);
        let (js_ok, js_err) = xar_validate_js(jsp);
        let (go_ok, go_err) = xar_validate_go(gp);
        let (erlc_ok, erlc_err) = xar_validate_erl(ep, td);
        let pyb = xar_which_cached("python3", td);
        let pyc_res = (if (pyb == "") { {
    xar_skip("python3", "wave2-edge python compile", concat(td, "/x"));
    vec![0, "", ""]
} } else { sys_exec(vec![pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp], "") });
        let py_ok = (head(pyc_res) == 0);
        let py_err = nth(2, pyc_res);
        xar_safe_unlink(pyp);
        xar_safe_unlink(jsp);
        xar_safe_unlink(gp);
        xar_safe_unlink(ep);
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"));
        let h2_ok = (if al_truthy(xar_has_all(py, "AB = TypeVar(\"AB\")", "AB2 = TypeVar(\"AB2\")", "class ColBox(Generic[AB, AB2]):", "type ColAlias[AB, AB2] = tuple[AB, AB2]", "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:")) { (if al_truthy(xar_has_all(ts, "export type ColAlias<AB, AB2> = [AB, AB2];", "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]")) { (if al_truthy(xar_has_all(rs, "pub type ColAlias<AB, AB2> = (AB, AB2);", "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)")) { xar_has_all(go_out, "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }", "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }") } else { None }) } else { None }) } else { None });
        let m4_ok = (if al_truthy(xar_str_contains_p(py, "def take_uniq[A](x: A) -> A:")) { (if al_truthy(xar_str_contains_p(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}")) { (if al_truthy(xar_str_contains_p(ts, "export function takeUniq<A>(x: A): A")) { (if al_truthy(xar_str_contains_p(rs, "pub fn take_uniq<A>(x: A) -> A")) { (if al_truthy(xar_str_contains_p(go_out, "func takeUniq[A any](x A) A")) { xar_str_contains_p(erl_out, "-spec take_uniq(A) -> A.") } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        let m6_ok = (if al_truthy(xar_str_contains_p(cmp_ast, "(fn ()")) { (!(al_truthy(xar_str_contains_p(cmp_ast, "(fn nil")))) } else { None });
        let m8_ok = xar_str_contains_p(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64");
        let erl_ok = (if al_truthy(erlc_ok) { (if (!(al_truthy(xar_str_contains_p(erlc_err, "local redefinition of built-in type")))) { (if al_truthy(xar_has_all(erl_out, "inner__deepalias/0", "-type inner__deepalias() :: integer().", "-type undertp(_V) :: integer().", "-type underuse(_V) :: _V.", "-type extralist(A, _B) :: list(A).", "-type extrapair(A, B, _C) :: {A, B}.", "-type extrastruct(_A, _B) :: any().", "-type badhead(_A) :: any().", "-type impfn(_A, _B) :: fun(() -> integer()).", "-type foo() :: integer().", "-type bar() :: foo().", "%% -type node() :: integer().", "%% -type list(A) :: A.")) { ((!(al_truthy(xar_str_contains_p(erl_out, "valonly__foo()")))) && ((!(al_truthy(xar_str_contains_p(erl_out, "node/0")))) && (!(al_truthy(xar_str_contains_p(erl_out, "list/1")))))) } else { None }) } else { None }) } else { None });
        let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(go_ok) { (if al_truthy(erl_ok) { (if al_truthy(h2_ok) { (if al_truthy(m4_ok) { (if al_truthy(m6_ok) { m8_ok } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
        (ok, (if al_truthy(ok) { "" } else { concat("edge[py=", xar_okstr(py_ok, py_err), " js=", xar_okstr(js_ok, js_err), " go=", xar_okstr(go_ok, go_err), " erlc=", xar_okstr(erlc_ok, erlc_err), " h2=", (if al_truthy(h2_ok) { "t" } else { "nil" }), " m4=", (if al_truthy(m4_ok) { "t" } else { "nil" }), " m6=", (if al_truthy(m6_ok) { "t" } else { "nil" }), " m8=", (if al_truthy(m8_ok) { "t" } else { "nil" }), " erl=", (if al_truthy(erl_ok) { "t" } else { "nil" }), "]") }))
    }
}

/// Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
/// and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
// !caps: (!io !fs !exec)
pub fn xar_st_wave2_typing(td: Val) -> Val {
    let src = concat(";; Integer score alias.\n", "(type Score i64)\n", ";; String-to-i64 environment map.\n", "(type Env (map str i64))\n", "(type (Table v) (map str v))\n", "(type Thunk (fn () i64))\n", "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n", "(type (Phantom v) i64)\n", ";; Swap the two elements of a pair.\n", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n", "  (cons (cdr p) (car p)))\n", "(def- (id t) ((x t)) -> t\n", "  (let (((y t) x)) y))\n", "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n", "  (f x))\n", "(defun-local (const-fn a b) ((x a) (y b)) -> a\n", "  x)\n", "(def run-thunk ((f (fn () i64))) -> Score\n", "  (f))\n", "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n", "  (f n s))\n", "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n", "  (list (f (car xs))))\n", "(def lookup-score ((e Env) (k str)) -> Score\n", "  (map-get-or e k 0))\n", "(def pvec-erl-ops ((p (pvec i64))) -> i64\n", "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n", "(module PolyMod\n", "  (export mswap mid BoxTable)\n", "  (type (BoxTable v) (map str v))\n", "  ;; Module-scoped generic swap.\n", "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n", "    (cons (cdr p) (car p)))\n", "  (def (mid a) ((x a)) -> a x))\n", "(def use-mod ()\n", "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n", "        (const-fn 7 \"ok\")\n", "        (run-thunk (lambda () 99))\n", "        (id 5)\n", "        (PolyMod/mid 20)))\n");
    let pres = xar_parse_lisp(src);
    if head(pres).is_none() {
        xar_st_report("wave2-typing-all-langs", None, tail(pres))
    } else {
        let forms = tail(pres);
        let (py, _a1, _b1, _c1, _d1) = xar_render_program_src(src, forms, "py", None);
        let (js, _a2, _b2, _c2, _d2) = xar_render_program_src(src, forms, "js", None);
        let (ts, _a3, _b3, _c3, _d3) = xar_render_program_src(src, forms, "ts", None);
        let (rs, _a4, _b4, _c4, _d4) = xar_render_program_src(src, forms, "rust", None);
        let (go_out, _a5, _b5, _c5, _d5) = xar_render_go_program_src(src, forms, None);
        let (erl_out, _a6, _b6, _c6, _d6) = xar_render_program_src(src, forms, "erl", None);
        let (cmp_src, _a7, _b7, _c7, _d7) = xar_render_compact_src(src, forms, HashMap::new());
        let (cmp_ast, _a8, _b8, _c8, _d8) = xar_render_compact(forms, "", HashMap::new());
        xar_with_py_js_check(td, "w2ty", py, js, py_syn_ok, py_syn_err, js_syn_ok, js_syn_err, {
    let gp = xar_path_join(td, "w2_typing.go");
    let ep = xar_path_join(td, "alien_mod.erl");
    write_file(gp, go_out);
    write_file(ep, erl_out);
    let (go_fmt_ok, go_fmt_err) = xar_validate_go(gp);
    let (erlc_ok, erlc_err) = xar_validate_erl(ep, td);
    xar_safe_unlink(gp);
    xar_safe_unlink(ep);
    xar_safe_unlink(xar_path_join(td, "alien_mod.beam"));
    let pyb = xar_which_cached("python3", td);
    let nodeb = xar_which_cached("node", td);
    let py_want = "[42, 7, 99, 5, 20]";
    let js_want = "42,7,99,5,20";
    let pr = (if (pyb == "") { {
    xar_skip("python3", "wave2-typing python", concat(td, "/x"));
    vec![0, py_want, ""]
} } else { sys_exec(vec![pyb, "-"], concat(py, "\nprint(use_mod())\n")) });
    let jr = (if (nodeb == "") { {
    xar_skip("node", "wave2-typing node", concat(td, "/x"));
    vec![0, js_want, ""]
} } else { sys_exec(vec![nodeb, "-"], concat(js, "\nconsole.log(useMod().map(String).join(','));\n")) });
    let py_run = ((head(pr) == 0) && (xar_trim(head(tail(pr))) == py_want));
    let js_run = ((head(jr) == 0) && (xar_trim(head(tail(jr))) == js_want));
    let py_chk = xar_has_all(py, "# Integer score alias.\ntype Score = int", "# String-to-i64 environment map.\ntype Env = dict[str, int]", "type Table[V] = dict[str, V]", "type Thunk = Callable[[], int]", "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]", "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "def id[T](x: T) -> T:", "y: T = x", "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:", "def run_thunk(f: Callable[[], int]) -> Score:", "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:", "type Polymod__BoxTable[V] = dict[str, V]", "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "polymod__mid(");
    let js_chk = xar_has_all(js, "/** @typedef {bigint} Score */", "/** @typedef {ReadonlyMap<string, bigint>} Env */", "/** @template V @typedef {ReadonlyMap<string, V>} Table */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)", "/** @template T @param {T} x @returns {T} */\nfunction id(x)", "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)");
    let ts_chk = xar_has_all(ts, "export type Score = bigint;", "export type Env = ReadonlyMap<string, bigint>;", "export type Table<V> = ReadonlyMap<string, V>;", "export type Thunk = (() => bigint);", "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);", "export function swap<A, B>(p: [A, B]): [B, A]", "function id<T>(x: T): T", "const y: T = x;", "export function runThunk(f: (() => bigint)): Score", "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean", "export namespace polymod", "export type BoxTable<V> = ReadonlyMap<string, V>;", "export function mswap<A, B>(p: [A, B]): [B, A]");
    let rs_chk = xar_has_all(rs, "pub type Score = i64;", "pub type Env = HashMap<String, i64>;", "pub type Table<V> = HashMap<String, V>;", "pub type Thunk = Box<dyn Fn() -> i64>;", "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;", "pub fn swap<A, B>(p: (A, B)) -> (B, A)", "fn id<T>(x: T) -> T", "let y: T = x;", "pub fn run_thunk(f: impl Fn() -> i64) -> Score", "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool", "pub mod polymod", "pub type BoxTable<V> = HashMap<String, V>;", "pub fn mswap<A, B>(p: (A, B)) -> (B, A)");
    let go_chk = xar_has_all(go_out, "type Score = int64", "type Env = map[string]int64", "type Table[V any] = map[string]V", "type Thunk = func() int64", "type Mapper[A any, B any] = func([]A, func(A) B) []B", "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }", "func id[T any](x T) T", "func runThunk(f func() int64) Score", "func combine2(f func(int64, string) bool, n int64, s string) bool", "type Polymod__BoxTable[V any] = map[string]V", "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }");
    let erl_chk = xar_has_all(erl_out, "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).", "-type score() :: integer().", "-type env() :: #{string() => integer()}.", "-type table(V) :: #{string() => V}.", "-type thunk() :: fun(() -> integer()).", "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).", "-type phantom(_V) :: integer().", "-type polymod__boxtable(V) :: #{string() => V}.", "-spec swap({A, B}) -> {B, A}.", "-spec id(T) -> T.", "-spec run_thunk(fun(() -> integer())) -> score().", "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().", "polymod__mswap/1", "-spec polymod__mswap({A, B}) -> {B, A}.", "al_vecp(P)", "al_len(P)", "al_at(P, 0)");
    let cmp_src_ok = (if (!head(xar_parse_lisp(cmp_src)).is_none()) { (if al_truthy(xar_has_all(cmp_src, "(type Score i64)", "(type Env (map str i64))", "(type (Table v) (map str v))", "(type Thunk (fn () i64))", "(def (swap a b) ((p (pair a b))) -> (pair b a)", "(def- (id t) ((x t)) -> t", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b", "(def- (const-fn a b) ((x a) (y b)) -> a")) { ((!(al_truthy(xar_str_contains_p(cmp_src, "(defun ")))) && (!(al_truthy(xar_str_contains_p(cmp_src, "(defun-local "))))) } else { None }) } else { None });
    let cmp_ast_ok = (if (!head(xar_parse_lisp(cmp_ast)).is_none()) { (if al_truthy(xar_has_all(cmp_ast, "(type score i64)", "(type env (map str i64))", "(type (table v) (map str v))", "(type thunk (fn () i64))", "(def (swap a b)", "(def- (id t)", "(def (apply-fn a b)", "(def- (const-fn a b)")) { ((!(al_truthy(xar_str_contains_p(cmp_ast, "(fn nil ")))) && ((!(al_truthy(xar_str_contains_p(cmp_ast, "(defun ")))) && (!(al_truthy(xar_str_contains_p(cmp_ast, "(defun-local ")))))) } else { None }) } else { None });
    let ok = (if al_truthy(py_syn_ok) { (if al_truthy(js_syn_ok) { (if al_truthy(go_fmt_ok) { (if al_truthy(erlc_ok) { (if al_truthy(py_run) { (if al_truthy(js_run) { (if al_truthy(py_chk) { (if al_truthy(js_chk) { (if al_truthy(ts_chk) { (if al_truthy(rs_chk) { (if al_truthy(go_chk) { (if al_truthy(erl_chk) { (if al_truthy(cmp_src_ok) { cmp_ast_ok } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let (edge_ok, edge_err) = xar_st_wave2_edge_checks(td);
    let all_ok = (if al_truthy(ok) { edge_ok } else { None });
    xar_st_report("wave2-typing-all-langs", all_ok, (if al_truthy(all_ok) { "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok" } else { concat("py_syn=", xar_okstr(py_syn_ok, py_syn_err), " js_syn=", xar_okstr(js_syn_ok, js_syn_err), " gofmt=", xar_okstr(go_fmt_ok, go_fmt_err), " erlc=", xar_okstr(erlc_ok, erlc_err), " py_run=", (if al_truthy(py_run) { "t" } else { concat("nil:", xar_trim(head(tail(pr))), "|", xar_trim(nth(2, pr))) }), " js_run=", (if al_truthy(js_run) { "t" } else { concat("nil:", xar_trim(head(tail(jr))), "|", xar_trim(nth(2, jr))) }), " py=", (if al_truthy(py_chk) { "t" } else { "nil" }), " js=", (if al_truthy(js_chk) { "t" } else { "nil" }), " ts=", (if al_truthy(ts_chk) { "t" } else { "nil" }), " rs=", (if al_truthy(rs_chk) { "t" } else { "nil" }), " go=", (if al_truthy(go_chk) { "t" } else { "nil" }), " erl=", (if al_truthy(erl_chk) { "t" } else { "nil" }), " cmp_src=", (if al_truthy(cmp_src_ok) { "t" } else { "nil" }), " cmp_ast=", (if al_truthy(cmp_ast_ok) { "t" } else { "nil" }), " ", edge_err) }))
})
    }
}

/// Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
// !caps: (!io !fs !exec !try)
pub fn xar_st_sol_1_shebang_eof(td: Val) -> Val {
    let self_r = xa_try((|| {
    sys_readlink("/proc/self/exe")
}));
    let self_exe = (if (al_eq(al_at(self_r, 0), sym("ok")) && stringp(al_at(self_r, 1)) && ((al_at(self_r, 1)).len() > 0)) { al_at(self_r, 1) } else { head(sys_argv()) });
    let f_sb = xar_path_join(td, "shebang.aln");
    let f_out = xar_path_join(td, "out.bin");
    let f_cmp = xar_path_join(td, "cmp.bin");
    let u_dir = xar_path_join(td, "u");
    let _w = write_file(f_sb, "#!");
    let _mu = sys_mkdir(u_dir);
    let r_pipe = sys_exec(vec![self_exe, "--lang", "compact", "--file", f_sb], "");
    let r_file = sys_exec(vec!["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", self_exe, f_sb, f_out], "");
    let file_bytes = (if (head(r_file) == 0) { read_file(f_out) } else { "" });
    let r_cmp = sys_exec(vec!["/bin/sh", "-c", "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", self_exe, f_sb, f_cmp], "");
    let cmp_bytes = (if (head(r_cmp) == 0) { read_file(f_cmp) } else { "" });
    let r_unlk = sys_exec(vec!["/bin/sh", "-c", "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-", "_", self_exe, f_sb, u_dir], "");
    let u_entries = sys_readdir(u_dir);
    let r_sock = sys_exec(vec!["/bin/sh", "-c", "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi", "_", self_exe, f_sb], "");
    let ok = ((head(r_pipe) == 0) && ((head(tail(r_pipe)) == "#!") && ((head(r_file) == 0) && ((file_bytes == "#!") && ((head(r_cmp) == 0) && ((cmp_bytes == "#!AFTER\n") && ((head(r_unlk) == 0) && ((head(tail(r_unlk)) == "#!") && (u_entries.is_none() && (head(r_sock) == 0))))))))));
    xar_st_report("sol-1-shebang-eof-stdout", ok, (if al_truthy(ok) { "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair" } else { concat("pipe=", format_sexp(head(tail(r_pipe))), " file=", format_sexp(file_bytes), " cmp=", format_sexp(cmp_bytes), " unlk=", format_sexp(head(tail(r_unlk))), " u-ent=", format_sexp(u_entries), " sock-rc=", head(r_sock).to_string()) }))
}

/// Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
/// `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
// !caps: (!io !fs !exec !try)
pub fn xar_st_neon_n23_n24_n25(td: Val) -> Val {
    let src_mac = concat(";; Top-level addition macro.\n", "(defmacro add-mac (a b) `(+ ,a ,b))\n", ";; Module with macros.\n", "(module m_mac\n", "  (import result)\n", "  (export try-it when-mac)\n", "  ;; Captures thunk error.\n", "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n", "  ;; Conditional sequence macro.\n", "  (defmacro when-mac (c &rest body)\n", "    (cond\n", "      ((null body) `(if ,c nil nil))\n", "      (t `(if ,c (progn ,@body) nil)))))\n");
    let src_mac_rs = concat(";; Typed top-level macro.\n", "(defmacro id-num ((x i64)) -> i64 x)\n", "(module m_typed\n", "  ;; Typed module macro.\n", "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n");
    let src_ts = concat(";; First module doc.\n", "(module mod_a\n", "  (import result)\n", "  (import exp.str :as s)\n", "  (import exp.path :only (join))\n", "  ;; Child doc after imports.\n", "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n", ";; Second module doc.\n", "(module mod_b\n", "  (import exp.str :as s)\n", "  (module inner_b\n", "    (import exp.json :as j)\n", "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n");
    let src_rs_let = concat("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let (((h (fn (i64) i64)) g)) h))\n", "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n", "(def fc () -> i64\n", "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n", "(def fc-ret () -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n", "(def fc-cap ((a i64)) -> i64\n", "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n", "(type F1 (fn (i64) i64))\n", "(def fc-ho ((cb F1)) -> i64\n", "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n", "    (funcall h cb 41)))\n", "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n", "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n", "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n", "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n", "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n", "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n");
    let p_mac = xar_parse_lisp(src_mac);
    let p_mrs = xar_parse_lisp(src_mac_rs);
    let p_ts = xar_parse_lisp(src_ts);
    let p_let = xar_parse_lisp(src_rs_let);
    if (head(p_mac).is_none() || head(p_mrs).is_none() || head(p_ts).is_none() || head(p_let).is_none()) {
        xar_st_report("neon-n23-n24-n25", None, "parse failure in regression test sources")
    } else {
        let (m_py, _a1, _b1, _c1, _d1) = xar_render_program_src(src_mac, tail(p_mac), "py", None);
        let (m_js, _a2, _b2, _c2, _d2) = xar_render_program_src(src_mac, tail(p_mac), "js", None);
        let (m_ts, _a3, _b3, _c3, _d3) = xar_render_program_src(src_mac, tail(p_mac), "ts", None);
        let (m_rs, _a4, _b4, _c4, _d4) = xar_render_program_src(src_mac, tail(p_mac), "rust", None);
        let (mrs_out, _a5, _b5, _c5, _d5) = xar_render_program_src(src_mac_rs, tail(p_mrs), "rust", None);
        let (ts_out, _a6, _b6, _c6, _d6) = xar_render_program_src(src_ts, tail(p_ts), "ts", None);
        let (let_rs, _a7, _b7, _c7, _d7) = xar_render_program_src(src_rs_let, tail(p_let), "rust", None);
        xar_with_py_js_check(td, "n23m", m_py, m_js, py_ok, py_err, js_ok, js_err, {
    let mts_p = xar_path_join(td, "n23_mac.ts");
    let ts_p = xar_path_join(td, "n24_hoist.ts");
    let mrs_p = xar_path_join(td, "n23_typed_mac.rs");
    let lrs_p = xar_path_join(td, "n25_let_fn.rs");
    write_file(mts_p, m_ts);
    write_file(ts_p, ts_out);
    write_file(mrs_p, mrs_out);
    write_file(lrs_p, let_rs);
    let (mts_ok, mts_err) = xar_validate_ts(mts_p);
    let (ts_ok, ts_err) = xar_validate_ts(ts_p);
    let (mrs_ok, mrs_err) = xar_validate_rust(mrs_p, td);
    let (lrs_ok, lrs_err) = xar_validate_rust(lrs_p, td);
    xar_safe_unlink(mts_p);
    xar_safe_unlink(ts_p);
    xar_safe_unlink(mrs_p);
    xar_safe_unlink(lrs_p);
    let n23_chk = (if (!(al_truthy(xar_str_contains_p(m_py, "defmacro(")))) { (if (!(al_truthy(xar_str_contains_p(m_js, "defmacro(")))) { (if (!(al_truthy(xar_str_contains_p(m_ts, "defmacro(")))) { (if (!(al_truthy(xar_str_contains_p(m_rs, "defmacro(")))) { (if al_truthy(xar_has_all(m_py, "# Top-level addition macro.\n# macro\ndef add_mac(a, b):", "# macro\ndef m_mac__try_it(thunk):", "# macro\ndef m_mac__when_mac(c, *body):")) { (if al_truthy(xar_has_all(m_js, "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)", "// macro\nfunction m_mac__whenMac(c, ...body)")) { (if al_truthy(xar_has_all(m_ts, "import * as result from \"./result\";", "// macro\nexport function addMac(a: unknown, b: unknown): unknown", "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown")) { xar_has_all(m_rs, "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val", "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val", "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let imp_s_pos = string_find(ts_out, "import * as s from \"./exp/str\";", 0);
    let imp_s_dup = (if (imp_s_pos < 0) { -1 } else { string_find(ts_out, "import * as s from \"./exp/str\";", al_wrap((imp_s_pos + 1))) });
    let ns_a_pos = string_find(ts_out, "/** First module doc. */\nexport namespace mod_a", 0);
    let imp_j_pos = string_find(ts_out, "import * as j from \"./exp/json\";", 0);
    let ns_b_pos = string_find(ts_out, "/** Second module doc. */\nexport namespace mod_b", 0);
    let n24_chk = (if (imp_s_pos >= 0) { (if (imp_s_dup < 0) { (if (ns_a_pos >= 0) { (if (imp_s_pos < ns_a_pos) { (if (imp_j_pos >= 0) { (if (ns_b_pos >= 0) { (if (imp_j_pos < ns_b_pos) { (if (!(al_truthy(xar_str_contains_p(ts_out, "  import ")))) { xar_has_all(ts_out, "import * as result from \"./result\";", "import { join } from \"./exp/path\";", "  /** Child doc after imports. */\n  export function fa(") } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    let n25_chk = (if (!(al_truthy(xar_str_contains_p(let_rs, "let h: impl Fn")))) { (if (!(al_truthy(xar_str_contains_p(let_rs, "let k: impl Fn")))) { xar_has_all(let_rs, "let h = g;", "let k = h;", "let h = (|x: i64| -> i64 {", "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;", "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;") } else { None }) } else { None });
    let ok = (if al_truthy(py_ok) { (if al_truthy(js_ok) { (if al_truthy(mts_ok) { (if al_truthy(ts_ok) { (if al_truthy(mrs_ok) { (if al_truthy(lrs_ok) { (if al_truthy(n23_chk) { (if al_truthy(n24_chk) { n25_chk } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None }) } else { None });
    xar_st_report("neon-n23-n24-n25", ok, (if al_truthy(ok) { "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings" } else { concat("py=", xar_okstr(py_ok, py_err), " js=", xar_okstr(js_ok, js_err), " mts=", xar_okstr(mts_ok, mts_err), " ts=", xar_okstr(ts_ok, ts_err), " mrs=", xar_okstr(mrs_ok, mrs_err), " lrs=", xar_okstr(lrs_ok, lrs_err), " n23=", (if al_truthy(n23_chk) { "t" } else { "nil" }), " n24=", (if al_truthy(n24_chk) { "t" } else { "nil" }), " n25=", (if al_truthy(n25_chk) { "t" } else { "nil" }), " errs=", py_err, "|", js_err, "|", mts_err, "|", ts_err, "|", mrs_err, "|", lrs_err) }))
})
    }
}

/// Dispatch one numbered self-test case (1..32) in an isolated temp directory for `--st-case` worker subprocesses.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_one(idx: Val, td: Val) -> Val {
    match idx {
        1 => {
            xar_st_synthetic(td)
        }
        2 => {
            xar_st_effects_pure_by_default(td)
        }
        3 => {
            xar_st_mini_alien(td)
        }
        4 => {
            xar_st_typed_hints(td)
        }
        5 => {
            xar_st_compact()
        }
        6 => {
            xar_st_contracts(td)
        }
        7 => {
            xar_st_adt_and_decreases(td)
        }
        8 => {
            xar_st_security_fixes(td)
        }
        9 => {
            xar_st_sprint234(td)
        }
        10 => {
            xar_st_fidelity(td)
        }
        11 => {
            xar_st_compact_fidelity()
        }
        12 => {
            xar_st_mod_scope_and_refinements(td)
        }
        13 => {
            xar_st_bytes_case(td)
        }
        14 => {
            xar_st_shadowing(td)
        }
        15 => {
            xar_st_float_literals(td)
        }
        16 => {
            xar_st_reader_parity(td)
        }
        17 => {
            xar_st_fix3(td)
        }
        18 => {
            xar_st_thread_last(td)
        }
        19 => {
            xar_st_js_ints(td)
        }
        20 => {
            xar_st_sym_case(td)
        }
        21 => {
            xar_st_docblocks(td)
        }
        22 => {
            xar_st_go(td)
        }
        23 => {
            xar_st_erl(td)
        }
        24 => {
            xar_st_r4_10_match(td)
        }
        25 => {
            xar_st_r4_11_sem(td)
        }
        26 => {
            xar_st_rev_parity(td)
        }
        27 => {
            xar_st_sol_5_compact()
        }
        28 => {
            xar_st_containers_and_helpers(td)
        }
        29 => {
            xar_st_wave2_typing(td)
        }
        30 => {
            xar_st_sol_1_shebang_eof(td)
        }
        31 => {
            xar_st_neon_n23_n24_n25(td)
        }
        32 => {
            xar_st_else_or_patterns(td)
        }
        _ => {
            None
        }
    }
}

/// Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
// !caps: (!actors !fs !exec !try)
pub fn xar_st_worker(parent: Val, self_exe: Val, td: Val) -> Val {
    let idx = recv();
    if idx.is_none() {
        None
    } else {
        let subd = concat(td, "/c_", idx.to_string());
        let _mk = sys_mkdir(subd);
        let tr = xa_try((|| {
    sys_exec(vec![self_exe, "--st-case", idx.to_string(), subd], "")
}));
        let res = (if (vecp(tr) && al_eq(al_at(tr, 0), sym("ok"))) { al_at(tr, 1) } else { vec![-1, "", concat("self-test worker exception: ", (al_at(tr, 1)).to_string())] });
        send(parent, vec![sym("ok"), self_(), idx, head(res), head(tail(res)), nth(2, res)]);
        xar_st_worker(parent, self_exe, td)
    }
}

/// Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
// !caps: (!actors !fs !exec !try)
pub fn xar_st_spawn_workers(parent: Val, self_exe: Val, td: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        let pid = spawn(xar_st_worker, vec![parent, self_exe, td]);
        monitor(pid);
        xar_st_spawn_workers(parent, self_exe, td, al_wrap((n - 1)), cons(pid, acc))
    }
}

/// Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
// !caps: !actors
pub fn xar_st_dispatch_init(pids: Val, jobs: Val, pend: Val, active: Val) -> Val {
    if pids.is_none() {
        (jobs, pend, active)
    } else if jobs.is_none() {
        send(head(pids), None);
        xar_st_dispatch_init(tail(pids), None, pend, active)
    } else {
        send(head(pids), head(jobs));
        xar_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, head(pids), head(jobs)))
    }
}

/// Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
// !caps: !actors
pub fn xar_st_pool_loop(rem: Val, pend: Val, alive: Val, rmap: Val, active: Val) -> Val {
    if ((pend <= 0) && (alive <= 0)) {
        rmap
    } else {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let wpid = nth(1, msg);
            let cur = active.get(wpid);
            let nalive = al_wrap((alive - 1));
            if cur.is_none() {
                xar_st_pool_loop(rem, pend, nalive, rmap, active)
            } else {
                xar_st_pool_loop(rem, al_wrap((pend - 1)), nalive, map_put(rmap, cur, vec![sym("ok"), None, cur, -1, "", concat("[FAIL] self-test case ", cur.to_string(), " crashed")]), map_del(active, wpid))
            }
        } else if (vecp(msg) && (msg.len() == 6) && al_eq(al_at(msg, 0), sym("ok"))) {
            let wpid = al_at(msg, 1);
            let idx = al_at(msg, 2);
            let nmap = map_put(rmap, idx, msg);
            let nact = (if active.contains_key(wpid) { map_del(active, wpid) } else { active });
            if rem.is_none() {
                send(wpid, None);
                xar_st_pool_loop(None, al_wrap((pend - 1)), alive, nmap, nact)
            } else {
                send(wpid, head(rem));
                xar_st_pool_loop(tail(rem), pend, alive, nmap, map_put(nact, wpid, head(rem)))
            }
        } else {
            xar_st_pool_loop(rem, pend, alive, rmap, active)
        }
    }
}

/// Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
pub fn xar_strip_nl1(s: String) -> String {
    let n = s.len();
    if ((n > 0) && (al_at(s, al_wrap((n - 1))) == 10)) {
        (&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
// !caps: (!io !fs)
pub fn xar_st_collect(i: Val, n: Val, td: Val, rmap: Val, all_ok: Val, nskip: Val) -> Val {
    if (i > n) {
        (all_ok, nskip)
    } else {
        let m = rmap.get(i);
        let subd = concat(td, "/c_", i.to_string());
        let skp = xar_skip_count(subd);
        if m.is_none() {
            print(concat("[FAIL] self-test case ", i.to_string(), " missing result"));
            xar_st_collect(al_wrap((i + 1)), n, td, rmap, None, al_wrap((nskip + skp)))
        } else {
            let rc = al_at(m, 3);
            let out = al_at(m, 4);
            let err = al_at(m, 5);
            if (out.len() > 0) {
                print(xar_strip_nl1(out));
            }
            if (err.len() > 0) {
                print(xar_strip_nl1(err));
            }
            if ((!(rc == 0)) && (out.len() == 0) && (err.len() == 0)) {
                print(concat("[FAIL] self-test case ", i.to_string(), " exited rc=", rc.to_string()));
            }
            xar_st_collect(al_wrap((i + 1)), n, td, rmap, (if al_truthy(all_ok) { (rc == 0) } else { None }), al_wrap((nskip + skp)))
        }
    }
}

/// Orchestrate all 20 built-in `--self-test` checks, report optional-tool skip counts and elapsed
/// time, clean up the temp dir, and return exit code 0 or 1.
// !caps: (!io !fs !exec !actors !try)
pub fn xar_run_self_test() -> Val {
    let td = xar_make_temp_dir();
    if td.is_none() {
        xar_preflight();
        xar_st_report("mktemp-dir", None, "failed to create private temp dir");
        1
    } else {
        let _pf = xar_preflight_td(td);
        let t0 = sys_time_ns();
        let argv0 = head(sys_argv());
        let self_exe = (if (stringp(argv0) && (string_find(argv0, "/", 0) >= 0)) { argv0 } else { "/proc/self/exe" });
        let order = vec![15, 6, 10, 12, 16, 21, 22, 28, 29, 30, 31, 32, 3, 2, 20, 14, 8, 9, 4, 19, 1, 7, 13, 17, 18, 23, 24, 25, 26, 27, 5, 11];
        let pids = xar_st_spawn_workers(self_(), self_exe, td, 6, None);
        let (rem, pend, active) = xar_st_dispatch_init(pids, order, 0, HashMap::new());
        let rmap = xar_st_pool_loop(rem, pend, 6, HashMap::new(), active);
        let (all_ok, nskip) = xar_st_collect(1, 32, td, rmap, true, 0);
        let ms = xar_format_ms((sys_time_ns() - t0));
        print(concat("SUMMARY: ", (if al_truthy(all_ok) { "all checks PASS" } else { "FAIL present" }), "; SKIP=", nskip.to_string(), " optional-tool checks skipped (not counted as PASS)"));
        xar_rm_temp_dir(td);
        print(concat("SELF-TEST ", (if al_truthy(all_ok) { "ALL PASSED" } else { "FAILED" }), " in ", ms, " ms"));
        if al_truthy(all_ok) {
            0
        } else {
            1
        }
    }
}

/// Print CLI usage and flag documentation for `alien-render --help` and return exit code 0.
// !caps: !io
pub fn xar_print_help() -> Val {
    print("Alien -> Python / JS / TS / Rust / Go / Erlang / Compact Alien Pure Code-Review Renderer");
    print("");
    print("Usage: alien-render [options] [<in.aln>]");
    print("  --file <in.aln>     Input Alien source file (or pass positional <in.aln>)");
    print("  --lang <L>           Target: py|python|js|javascript|ts|typescript|rust|rs|go|golang|erl|erlang|compact|alien (default: py)");
    print("  --out <out-file>     Output file path (default: stdout)");
    print("  --annotate           Emit # Alien: / // Alien: / % Alien: / ; Alien: comments above top-level defs");
    print("  --stats              Emit RENDER stats line (stderr if stdout, stdout if --out)");
    print("  --self-test          Run built-in Python ast.parse, Node --check, gofmt -e, Erlang & compact self-test suite");
    print("  --help, -h           Show this help message");
    0
}

/// Normalize CLI `--lang` target aliases (`python`->`py`, `javascript`->`js`, `typescript`->`ts`,
/// `rs`->`rust`, `alien`->`compact`).
pub fn xar_norm_lang(raw: Val) -> Val {
    let low = string_downcase(raw);
    if al_truthy(xar_str_eq2(low, "py", "python")) {
        "py"
    } else if al_truthy(xar_str_eq2(low, "js", "javascript")) {
        "js"
    } else if al_truthy(xar_str_eq2(low, "ts", "typescript")) {
        "ts"
    } else if al_truthy(xar_str_eq2(low, "rust", "rs")) {
        "rust"
    } else if al_truthy(xar_str_eq2(low, "go", "golang")) {
        "go"
    } else if al_truthy(xar_str_eq2(low, "erl", "erlang")) {
        "erl"
    } else if al_truthy(xar_str_eq2(low, "compact", "alien")) {
        "compact"
    } else {
        None
    }
}

/// Return the default CLI options map (`--lang py`).
pub fn xar_default_opts() -> Val {
    map_put(HashMap::new(), "lang", "py")
}

/// Consume a required string argument following a CLI flag or return a missing-value error.
pub fn xar_take_str(flag: String, rest: XarStrList, opts: HashMap<Val, Val>, key: String) -> XarParseRes {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Tail-recursive CLI argument parser supporting flags, `--` end-of-options, and a single positional
/// input path.
pub fn xar_parse_args_loop(args: XarStrList, opts: HashMap<Val, Val>) -> XarParseRes {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if al_truthy(xar_str_eq2(a, "--help", "-h")) {
            xar_parse_args_loop(rest, map_put(opts, "help", true))
        } else if (a == "--file") {
            xar_take_str(a, rest, opts, "file")
        } else if (a == "--lang") {
            if rest.is_none() {
                cons(None, "missing value for --lang")
            } else {
                let nl = xar_norm_lang(head(rest));
                if nl.is_none() {
                    cons(None, concat("unsupported --lang: ", head(rest)))
                } else {
                    xar_parse_args_loop(tail(rest), map_put(opts, "lang", nl))
                }
            }
        } else if (a == "--out") {
            xar_take_str(a, rest, opts, "out")
        } else if (a == "--annotate") {
            xar_parse_args_loop(rest, map_put(opts, "annotate", true))
        } else if (a == "--stats") {
            xar_parse_args_loop(rest, map_put(opts, "stats", true))
        } else if (a == "--self-test") {
            xar_parse_args_loop(rest, map_put(opts, "self-test", true))
        } else if (a == "--") {
            if rest.is_none() {
                cons(true, opts)
            } else if (tail(rest).is_none() && opts.get("file").is_none()) {
                cons(true, map_put(opts, "file", head(rest)))
            } else {
                cons(None, "unexpected extra positional arguments after --")
            }
        } else if ((a.len() > 0) && (al_at(a, 0) == 45)) {
            cons(None, concat("unknown option: ", a))
        } else {
            if opts.get("file").is_none() {
                xar_parse_args_loop(rest, map_put(opts, "file", a))
            } else {
                cons(None, concat("unexpected positional argument: ", a))
            }
        }
    }
}

/// Format the single-line `RENDER lang=... defuns=... structs=... effectful=... lines=... ms=...`
/// summary for `--stats`.
pub fn xar_format_stats(lang: String, df: i64, st: i64, ef: i64, lines: i64, ms: i64) -> String {
    concat("RENDER lang=", lang, " defuns=", df.to_string(), " structs=", st.to_string(), " effectful=", ef.to_string(), " lines=", lines.to_string(), " ms=", ms.to_string())
}

/// Read, parse, and render the input `.aln` file to stdout or `--out`, emitting optional `--stats` and
/// returning CLI exit code 0 or 1.
// !caps: (!io !fs)
pub fn xar_run_render_file(opts: HashMap<Val, Val>) -> i64 {
    let in_path = opts.get("file");
    if in_path.is_none() {
        xar_err("missing --file <in.aln> or <in.aln> (use --help for usage)")
    } else if (!al_truthy(xar_regular_file_p(in_path))) {
        xar_err(concat("input file not found: ", in_path))
    } else {
        let t0 = sys_time_ns();
        let src = read_file(in_path);
        let pres = xar_parse_lisp(src);
        if head(pres).is_none() {
            xar_err(concat("parse error in ", in_path, ": ", tail(pres)))
        } else {
            let lang = al_map_get_or(opts, "lang", "py");
            let out_path = opts.get("out");
            let want_ann = opts.get("annotate");
            let want_stats = opts.get("stats");
            let (out, df, st, ef, lines) = (if (lang == "compact") { xar_render_compact_src(src, tail(pres), opts) } else { xar_render_program_src(src, tail(pres), lang, want_ann) });
            let ms = xar_ms_since(t0);
            let st_line = xar_format_stats(lang, df, st, ef, lines, ms);
            if (!out_path.is_none()) {
                write_file(out_path, out);
                if al_truthy(want_stats) {
                    print(st_line);
                }
            } else {
                xar_write_stdout(out);
                if al_truthy(want_stats) {
                    xar_write_stderr(concat(st_line, "\n"));
                }
            }
            0
        }
    }
}

/// Check that a non-empty CLI argument contains only ASCII digits before converting it as a `--st-case` index.
pub fn xar_digits_only_p(s: String, i: i64, n: i64) -> bool {
    if (n == 0) {
        None
    } else if (i >= n) {
        true
    } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xar_digits_only_p(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Exported CLI entrypoint for `alien-render`: parse `sys-argv` and dispatch to `--help`,
/// `--self-test`, or single-file rendering.
// !caps: (!io !fs !exec !actors !try)
pub fn xa_cli_main() -> Val {
    let argv = sys_argv();
    let args = (if argv.is_none() { None } else { tail(argv) });
    if args.is_none() {
        xar_err("no arguments given (use --help for usage)")
    } else if ((head(args) == "--st-case") && pairp(tail(args)) && pairp(tail(tail(args)))) {
        let sidx = head(tail(args));
        if (!(al_truthy(xar_digits_only_p(sidx, 0, sidx.len())))) {
            xar_err(concat("invalid --st-case index: ", sidx))
        } else {
            let idx = (sidx as i64);
            if ((idx < 1) || (idx > 32)) {
                xar_err(concat("invalid --st-case index (expected 1..32): ", sidx))
            } else if al_truthy(xar_st_run_one(idx, nth(2, args))) {
                0
            } else {
                1
            }
        }
    } else {
        let pres = xar_parse_args_loop(args, xar_default_opts());
        if head(pres).is_none() {
            xar_err(tail(pres))
        } else {
            let opts = tail(pres);
            if al_truthy(opts.get("help")) {
                xar_print_help()
            } else if al_truthy(opts.get("self-test")) {
                xar_run_self_test()
            } else {
                xar_run_render_file(opts)
            }
        }
    }
}

