// [Alien pure view (rust) | 666 fns, 0 structs | 246 effectful]
// effects: sys-exec=66, io=3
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

/// Short-circuiting Result binder: (cons t val) binds val, (cons nil err) returns early.
// macro
pub fn xac_let_ok(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], sym("res#"), vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xac-let-ok"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Result binder with custom error handler (err-var err-expr) on (cons nil err).
// macro
pub fn xac_let_ok_with(err_spec: Val, bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        let evar = head(err_spec);
        let ebody = head(tail(err_spec));
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], vec![sym("let"), vec![vec![evar, vec![sym("cdr"), sym("res#")]]], ebody], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xac-let-ok-with"), err_spec, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Tagged-error binder with custom error handler (err-var err-expr) on ('err . msg).
// macro
pub fn xac_let_err_with(err_spec: Val, bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        let evar = head(err_spec);
        let ebody = head(tail(err_spec));
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("eq"), vec![sym("car"), sym("res#")], vec![sym("quote"), sym("err")]], vec![sym("let"), vec![vec![evar, vec![sym("cdr"), sym("res#")]]], ebody], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xac-let-err-with"), err_spec, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Tagged-pair binder for ('err . msg) | (pair-tag . (pair . val)) | (_ . val).
// macro
pub fn xac_let_tagged(err_spec: Val, pair_tag: Val, val_var: Val, pair_var: Val, expr: Val, body: Val) -> Val {
    let evar = head(err_spec);
    let ebody = head(tail(err_spec));
    let bforms = (if body.is_none() { vec![None] } else { body });
    vec![sym("let"), vec![vec![sym("res#"), expr]], vec![sym("if"), vec![sym("eq"), vec![sym("car"), sym("res#")], vec![sym("quote"), sym("err")]], vec![sym("let"), vec![vec![evar, vec![sym("cdr"), sym("res#")]]], ebody], vec![sym("let*"), vec![vec![sym("ptag#"), pair_tag], vec![sym("hit#"), vec![sym("eq"), vec![sym("car"), sym("res#")], sym("ptag#")]], vec![val_var, vec![sym("if"), sym("hit#"), vec![sym("cdr"), vec![sym("cdr"), sym("res#")]], vec![sym("cdr"), sym("res#")]]], vec![pair_var, vec![sym("if"), sym("hit#"), vec![sym("cdr"), sym("res#")], None]]], unquote_splicing(bforms)]]]
}

/// List of string tokens, paths, or lines.
pub type XacStrList = Vec<String>;

/// CLI options map keyed by option name.
pub type XacOpts = HashMap<String, Val>;

/// String set represented as a map from key to boolean presence.
pub type XacStrSet = HashMap<String, bool>;

/// Symbol set represented as a map from symbol to boolean presence.
pub type XacSymSet = HashMap<Symbol, bool>;

/// String-to-integer map (e.g., declared type arity table).
pub type XacStrIntMap = HashMap<String, i64>;

/// String-to-string map.
pub type XacStrMap = HashMap<String, String>;

/// Per-module exported type sets indexed by lowercased module name.
pub type XacModTypeMap = HashMap<String, XacStrSet>;

/// Duplicate-definition tracker mapping symbol name to (first-path . public-path-or-nil).
pub type XacDupSeenMap = HashMap<String, (String, Val)>;

/// Pair of strings (e.g., (tmpdir . filepath) or (path . source)).
pub type XacStrPair = (String, String);

/// Standard (ok-flag . value-or-error) result pair.
pub type XacResult<A> = (bool, A);

/// Tagged (tag . payload) result pair (e.g., 'ok/'err/'sec/'direct/'bundled/'expanded).
pub type XacTagged<A> = (Symbol, A);

/// Write non-empty text to stdout without duplicating a trailing newline.
// !caps: !io
pub fn xac_write_stdout(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (al_at(s, -1) == 10) {
        print((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print(s)
    }
}

/// print-err writes to fd 2 without truncating/seeking (unlike write-file on
/// /dev/stderr) and appends one newline; drop a trailing newline so the text
/// is emitted exactly once.
// !caps: !io
pub fn xac_print_err_raw(s: String, n: i64) -> Val {
    if (al_at(s, -1) == 10) {
        print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        print_err(s)
    }
}

/// Write text to stderr when /dev/stderr is present, falling back to stdout otherwise.
// !caps: (!io !fs)
pub fn xac_write_stderr(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (!sys_stat("/dev/stderr").is_none()) {
        xac_print_err_raw(s, n)
    } else {
        xac_write_stdout(s)
    }
}

/// Print a formatted xa_cli error line to stderr and return exit code 1.
// !caps: (!io !fs)
pub fn xac_err(msg: String) -> i64 {
    xac_write_stderr(concat("xa_cli: error: ", msg, "\n"));
    1
}

/// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
pub fn xac_norm_rc(rc: i64) -> i64 {
    if (rc < 0) {
        al_wrap((128 + al_wrap((0 - rc))))
    } else {
        rc
    }
}

/// Relay captured child stdout and stderr verbatim to the CLI's own streams.
// !caps: (!io !fs)
pub fn xac_forward_io(out: String, err: String) -> Val {
    xac_write_stdout(out);
    xac_write_stderr(err);
    None
}

/// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
pub fn xac_hex_nibble(v: i64) -> String {
    if (v < 10) {
        bytes_byte(al_wrap((48 + v)))
    } else {
        bytes_byte(al_wrap((87 + v)))
    }
}

/// Escape a single special or invalid byte into its JSON string escape sequence.
pub fn xac_json_esc_char(cc: i64) -> String {
    if (cc == 92) {
        "\\\\"
    } else if (cc == 34) {
        "\\\""
    } else if (cc == 10) {
        "\\n"
    } else if (cc == 13) {
        "\\r"
    } else if (cc == 9) {
        "\\t"
    } else {
        concat("\\u00", xac_hex_nibble(((cc >> 4) & 15)), xac_hex_nibble((cc & 15)))
    }
}

/// Check whether the byte at index i is in bounds and within the UTF-8 continuation range [lo, hi].
pub fn xac_cont_at_p(s: String, i: i64, n: i64, lo: i64, hi: i64) -> bool {
    ((i < n) && ((al_at(s, i) >= lo) && (al_at(s, i) <= hi)))
}

/// Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
/// byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
/// surrogate, > U+10FFFF, truncated, lone continuation).
pub fn xac_utf8_len(s: String, i: i64, n: i64) -> i64 {
    let c = al_at(s, i);
    if ((c >= 194) && (c <= 223)) {
        if al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191))) {
            2
        } else {
            0
        }
    } else if (c == 224) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 160, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)))) {
            3
        } else {
            0
        }
    } else if (c == 237) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 159))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)))) {
            3
        } else {
            0
        }
    } else if ((c >= 225) && (c <= 239)) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)))) {
            3
        } else {
            0
        }
    } else if (c == 240) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 144, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191)))) {
            4
        } else {
            0
        }
    } else if (c == 244) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 143))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191)))) {
            4
        } else {
            0
        }
    } else if ((c >= 241) && (c <= 243)) {
        if (al_truthy(&(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))) &&
            al_truthy(&(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191)))) {
            4
        } else {
            0
        }
    } else {
        0
    }
}

/// Valid UTF-8 passes through unchanged; every byte of an invalid sequence
/// becomes \u00XX; quote, backslash and controls are escaped.
pub fn xac_json_esc_loop(s: String, i: i64, n: i64, seg: i64, acc: XacStrList) -> String {
    if (i >= n) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if ((cc == 34) || (cc == 92) || (cc < 32)) {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xac_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xac_json_esc_char(cc), acc2))
            } else {
                xac_json_esc_loop(s, al_wrap((i + 1)), n, seg, acc)
            }
        } else {
            let ul = xac_utf8_len(s, i, n);
            if (ul > 0) {
                xac_json_esc_loop(s, al_wrap((i + ul)), n, seg, acc)
            } else {
                let acc2 = if (i > seg) {
                    cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                xac_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xac_json_esc_char(cc), acc2))
            }
        }
    }
}

/// Escape an arbitrary byte string for safe inclusion inside a JSON string literal.
pub fn xac_json_esc(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        if (n == 0) {
            ""
        } else {
            xac_json_esc_loop(s, 0, n, 0, None)
        }
    }
}

/// Wrap a JSON-escaped string in double quotes.
pub fn xac_json_str(s: Val) -> String {
    concat("\"", xac_json_esc(s), "\"")
}

/// Identify unsafe ASCII control bytes (NUL..US except tab/LF/CR, plus DEL) rejected in IPC/CLI inputs.
pub fn xac_bad_ctrl_byte_p(cc: i64) -> bool {
    ((cc == 127) || ((cc < 32) && (!((cc == 9) || (cc == 10) || (cc == 13)))))
}

/// Tail-recursively scan a string for disallowed ASCII control bytes.
pub fn xac_has_bad_ctrl_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if al_truthy(&(xac_bad_ctrl_byte_p(al_at(s, i)))) {
        true
    } else {
        xac_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a string contains any unsafe control byte that could corrupt IPC or generated code.
pub fn xac_has_bad_ctrl_p(s: Val) -> bool {
    if s.is_none() {
        None
    } else {
        xac_has_bad_ctrl_loop(s, 0, s.len())
    }
}

/// Identify any ASCII control byte (NUL..US including tab/LF/CR, plus DEL) forbidden in filesystem paths.
pub fn xac_bad_path_ctrl_byte_p(cc: i64) -> bool {
    ((cc < 32) || (cc == 127))
}

/// Tail-recursively scan a path string for disallowed ASCII control bytes (including tab/LF/CR).
pub fn xac_has_bad_path_ctrl_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if al_truthy(&(xac_bad_path_ctrl_byte_p(al_at(s, i)))) {
        true
    } else {
        xac_has_bad_path_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a filesystem path contains any ASCII control byte (NUL..US or DEL).
pub fn xac_has_bad_path_ctrl_p(s: Val) -> bool {
    if s.is_none() {
        None
    } else {
        xac_has_bad_path_ctrl_loop(s, 0, s.len())
    }
}

/// Map a special byte to its Alien string literal escape sequence, dropping raw control bytes.
pub fn xac_lisp_esc_char(cc: i64) -> String {
    if (cc == 92) {
        "\\\\"
    } else if (cc == 34) {
        "\\\""
    } else if (cc == 10) {
        "\\n"
    } else if (cc == 13) {
        "\\r"
    } else if (cc == 9) {
        "\\t"
    } else {
        ""
    }
}

/// Tail-recursively accumulate escaped chunks for an Alien string literal.
pub fn xac_lisp_esc_loop(s: String, i: i64, n: i64, seg: i64, acc: XacStrList) -> String {
    if (i >= n) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cc = al_at(s, i);
        if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
            let acc2 = if (i > seg) {
                cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            let rep = xac_lisp_esc_char(cc);
            let acc3 = (if (rep.len() > 0) { cons(rep, acc2) } else { acc2 });
            xac_lisp_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc3)
        } else {
            xac_lisp_esc_loop(s, al_wrap((i + 1)), n, seg, acc)
        }
    }
}

/// Escape quotes, backslashes, and control bytes for embedding a string inside generated Alien source.
pub fn xac_lisp_esc(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        if (n == 0) {
            ""
        } else {
            xac_lisp_esc_loop(s, 0, n, 0, None)
        }
    }
}

/// Format a string as a double-quoted Alien string literal.
pub fn xac_lisp_str(s: Val) -> String {
    concat("\"", xac_lisp_esc(s), "\"")
}

/// Tail-recursively escape embedded single quotes for POSIX single-quoted shell strings.
pub fn xac_sh_quote_loop(s: String, i: i64, n: i64, seg: i64, acc: XacStrList) -> String {
    if (i >= n) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else if (al_at(s, i) == 39) {
        let acc2 = if (i > seg) {
            cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        xac_sh_quote_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("'\\''", acc2))
    } else {
        xac_sh_quote_loop(s, al_wrap((i + 1)), n, seg, acc)
    }
}

/// Safely wrap a string in POSIX single quotes for shell commands and git textconv config.
pub fn xac_sh_quote(s: Val) -> String {
    if s.is_none() {
        "''"
    } else {
        concat("'", xac_sh_quote_loop(s, 0, s.len(), 0, None), "'")
    }
}

/// Test list membership by structural equality.
pub fn xac_list_contains_p<A>(xs: Vec<A>, target: A) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xac_list_contains_p(tail(xs), target)
    }
}

/// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
pub fn xac_ws_byte_p(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Advance past leading ASCII whitespace to find the first non-blank index.
pub fn xac_trim_left(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else if al_truthy(&(xac_ws_byte_p(al_at(s, i)))) {
        xac_trim_left(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
pub fn xac_trim_right(s: String, lo: i64, hi: i64) -> i64 {
    if (hi <= lo) {
        lo
    } else if al_truthy(&(xac_ws_byte_p(al_at(s, al_wrap((hi - 1)))))) {
        xac_trim_right(s, lo, al_wrap((hi - 1)))
    } else {
        hi
    }
}

/// Strip leading and trailing ASCII whitespace, returning empty string for nil.
pub fn xac_trim(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        let lo = xac_trim_left(s, 0, n);
        let hi = xac_trim_right(s, lo, n);
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Check whether a string begins with the given prefix.
pub fn xac_starts_with_p(s: Val, pfx: Val) -> bool {
    if (s.is_none() || pfx.is_none()) {
        None
    } else {
        let sn = s.len();
        let pn = pfx.len();
        (
            (sn >= pn) &&
            ((&s[0..pn] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
        )
    }
}

/// Compare needle bytes against haystack starting at pos.
pub fn xac_match_at_loop(hay: String, pos: i64, needle: String, j: i64, nlen: i64) -> bool {
    if (j >= nlen) {
        true
    } else if (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)) {
        xac_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    } else {
        None
    }
}

/// Linearly scan haystack positions for the first occurrence of needle.
pub fn xac_str_find_loop(hay: String, pos: i64, maxpos: i64, needle: String, nlen: i64) -> i64 {
    if (pos > maxpos) {
        -1
    } else if al_truthy(&(xac_match_at_loop(hay, pos, needle, 0, nlen))) {
        pos
    } else {
        xac_str_find_loop(hay, al_wrap((pos + 1)), maxpos, needle, nlen)
    }
}

/// Find the first index of needle in hay at or after start, returning -1 if absent.
pub fn xac_str_find_from(hay: Val, needle: Val, start: i64) -> i64 {
    if (hay.is_none() || needle.is_none()) {
        -1
    } else {
        let hlen = hay.len();
        let nlen = needle.len();
        if (nlen == 0) {
            start
        } else if ((start < 0) || (al_wrap((start + nlen)) > hlen)) {
            -1
        } else {
            xac_str_find_loop(hay, start, al_wrap((hlen - nlen)), needle, nlen)
        }
    }
}

/// Return true if needle occurs anywhere in hay.
pub fn xac_str_contains_p(hay: Val, needle: Val) -> bool {
    (xac_str_find_from(hay, needle, 0) >= 0)
}

/// Scan forward to the next LF or CR line break, or end of string.
pub fn xac_find_nl(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let cc = al_at(s, i);
        if ((cc == 10) || (cc == 13)) {
            i
        } else {
            xac_find_nl(s, al_wrap((i + 1)), n)
        }
    }
}

/// Advance past leading whitespace and blank lines before extracting an error summary.
pub fn xac_skip_ws_nl(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else if al_truthy(&(xac_ws_byte_p(al_at(s, i)))) {
        xac_skip_ws_nl(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Extract the headline diagnostic line before any Backtrace section, stripping a leading LispError prefix.
pub fn xac_first_err_line(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        let st = xac_skip_ws_nl(s, 0, n);
        let s1 = (&s[st..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let bt = xac_str_find_from(s1, "\nBacktrace:", 0);
        let s2 = if (bt >= 0) {
            (&s1[0..bt] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            s1
        };
        let nl = xac_find_nl(s2, 0, s2.len());
        let line = (&s2[0..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ln = line.len();
        if ((ln >= 11) &&
            ((&line[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "LispError: ")) {
            (&line[11..ln] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            line
        }
    }
}

/// Map a compiler or runtime error message to a structured JSON diagnostic error kind.
pub fn xac_classify_err(msg: String) -> String {
    if al_truthy(&(xac_str_contains_p(msg, "Security error"))) {
        "security_error"
    } else if al_truthy(&(xac_str_contains_p(msg, "Module error"))) {
        "module_error"
    } else if (al_truthy(&(xac_str_contains_p(msg, "Type error"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Strict type error"))) ||
        al_truthy(&(xac_str_contains_p(msg, "type error")))) {
        "type_error"
    } else if al_truthy(&(xac_str_contains_p(msg, "Capability error"))) {
        "capability_error"
    } else if (al_truthy(&(xac_str_contains_p(msg, "Pure error"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Pure mode forbids")))) {
        "pure_error"
    } else if al_truthy(&(xac_str_contains_p(msg, "Contract violation"))) {
        "contract_violation"
    } else if (al_truthy(&(xac_str_contains_p(msg, "Non-exhaustive match"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Match error")))) {
        "match_error"
    } else if (al_truthy(&(xac_str_contains_p(msg, "parse error"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Parse error")))) {
        "parse_error"
    } else if (al_truthy(&(xac_str_contains_p(msg, "Unbound variable"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Unbound function"))) ||
        al_truthy(&(xac_str_contains_p(msg, "Undefined function")))) {
        "name_error"
    } else {
        "runtime_error"
    }
}

/// Scan forward to the delimiter ending a function name inside an error diagnostic.
pub fn xac_fn_end_loop(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let cc = al_at(s, i);
        if ((cc == 58) || (cc == 32) || (cc == 9) || (cc == 10) || (cc == 13) || (cc == 41) || (cc == 44)) {
            i
        } else {
            xac_fn_end_loop(s, al_wrap((i + 1)), n)
        }
    }
}

/// Parse the failing function name following 'in ' in a compiler or runtime error headline.
pub fn xac_extract_err_fn(msg: Val) -> String {
    if msg.is_none() {
        ""
    } else {
        let p0 = xac_str_find_from(msg, " in ", 0);
        let start = (if (p0 >= 0) { al_wrap((p0 + 4)) } else { (if al_truthy(&(xac_starts_with_p(msg, "in "))) { 3 } else { -1 }) });
        if (start < 0) {
            ""
        } else {
            let end = xac_fn_end_loop(msg, start, msg.len());
            if (end > start) {
                (&msg[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                ""
            }
        }
    }
}

/// Print a single-line JSON error envelope with stage, kind, function name, exit code, and elapsed ms.
// !caps: !io
pub fn xac_emit_json_err_fn(stage: String, msg: String, default_fn: String, rc: i64, t0: i64) -> i64 {
    let core = xac_first_err_line(msg);
    let kind = (if (stage == "cli") { "cli_error" } else { xac_classify_err(core) });
    let efn = xac_extract_err_fn(core);
    let fn_ = (if (efn.len() > 0) { efn } else { default_fn });
    let ms = xac_format_ms((sys_time_ns() - t0));
    print(
        bytes_concat(
            vec![
                "{\"ok\":false,\"stage\":",
                xac_json_str(stage),
                ",\"kind\":",
                xac_json_str(kind),
                ",\"fn\":",
                xac_json_str(fn_),
                ",\"error\":",
                xac_json_str(core),
                ",\"rc\":",
                rc.to_string(),
                ",\"ms\":",
                ms,
                "}"
            ]
        )
    );
    rc
}

/// Emit a JSON error envelope without a default function name.
// !caps: !io
pub fn xac_emit_json_err(stage: String, msg: String, rc: i64, t0: i64) -> i64 {
    xac_emit_json_err_fn(stage, msg, "", rc, t0)
}

/// Report a CLI error as structured JSON when --json is set, or as a stderr message otherwise.
// !caps: (!io !fs)
pub fn xac_err_opts(opts: XacOpts, stage: String, msg: String, rc: i64, t0: i64) -> i64 {
    if al_truthy(&(opts.get("json"))) {
        xac_emit_json_err(stage, msg, rc, t0)
    } else {
        xac_write_stderr(concat("xa_cli: error: ", msg, "\n"));
        rc
    }
}

/// Choose the best available failure message, preferring non-empty stderr, then stdout, then a fallback.
pub fn xac_pick_err_msg(out: String, err: String, fallback: String) -> String {
    let te = xac_trim(err);
    if (te.len() > 0) {
        err
    } else {
        let to = xac_trim(out);
        if (to.len() > 0) {
            out
        } else {
            fallback
        }
    }
}

/// Scan newline-separated output for the first line matching a Lean diagnostic needle (`: error:`, `: warning:`, `sorryAx`).
pub fn xac_find_line_with(s: String, pos: i64, n: i64, needle: String) -> Val {
    if (pos >= n) {
        None
    } else {
        let nl = xac_find_nl(s, pos, n);
        let line = xac_trim((&s[pos..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let nxt = (if (nl < n) { al_wrap((nl + 1)) } else { n });
        if ((line.len() > 0) && al_truthy(&(xac_str_contains_p(line, needle)))) {
            line
        } else {
            xac_find_line_with(s, nxt, n, needle)
        }
    }
}

/// Pick the actual Lean 4 error/warning diagnostic line ahead of informational `#print axioms` stdout lines.
pub fn xac_pick_lean_err_msg(out: String, err: String, fallback: String) -> String {
    let full = concat(err, "\n", out);
    al_or(
        xac_find_line_with(full, 0, full.len(), ": error:"),
        || al_or(
            xac_find_line_with(full, 0, full.len(), "error:"),
            || al_or(
                xac_find_line_with(full, 0, full.len(), "sorryAx"),
                || al_or(
                    xac_find_line_with(full, 0, full.len(), ": warning:"),
                    || xac_pick_err_msg(out, err, fallback)
                )
            )
        )
    )
}

/// Format a nanosecond duration as milliseconds rounded to one decimal place.
pub fn xac_format_ms(dt_ns: i64) -> String {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
pub fn xac_parse_uint_loop(s: String, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xac_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        } else {
            None
        }
    }
}

/// Parse a non-empty unsigned decimal integer string for numeric CLI flags and PIDs.
pub fn xac_parse_uint(s: Val) -> Val {
    if (s.is_none() || (!stringp(s))) {
        None
    } else {
        let n = s.len();
        if (n == 0) {
            None
        } else {
            xac_parse_uint_loop(s, 0, n, 0)
        }
    }
}

/// Scan backward to find the last '/' separator in a path, or -1 if none.
pub fn xac_last_slash(s: String, i: i64) -> i64 {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xac_last_slash(s, al_wrap((i - 1)))
    }
}

/// Return the parent directory portion of a POSIX path.
pub fn xac_dirname(path: String) -> String {
    let n = path.len();
    let idx = xac_last_slash(path, al_wrap((n - 1)));
    if (idx < 0) {
        "."
    } else if (idx == 0) {
        "/"
    } else {
        (&path[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Join a directory and filename with a single slash separator.
pub fn xac_path_join(dir: String, name: String) -> String {
    let n = dir.len();
    if (n == 0) {
        name
    } else if (al_at(dir, -1) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Test whether a CLI token starts with '-', indicating an option flag.
pub fn xac_starts_with_dash(s: String) -> bool {
    ((s.len() > 0) && (al_at(s, 0) == 45))
}

/// Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so CLI file checks emit diagnostics.
// !caps: (!fs-ro !try)
pub fn xac_try_stat(path: String) -> Val {
    let r = xa_try(
        (|| {
            sys_stat(path)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
// !caps: (!fs-ro !try)
pub fn xac_try_lstat(path: String) -> Val {
    let r = xa_try(
        (|| {
            sys_lstat(path)
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Check via sys-stat that a path exists and is a regular file (S_IFREG).
// !caps: (!fs-ro !try)
pub fn xac_regular_file_p(path: String) -> bool {
    let st = xac_try_stat(path);
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && ((nth(2, st) & 61440) == 32768)))
}

/// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: (!fs-ro !try)
pub fn xac_executable_p(path: String) -> bool {
    let st = xac_try_stat(path);
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && (!((nth(2, st) & 73) == 0))))
}

/// Return a file's byte length from sys-stat, or 0 if stat fails.
// !caps: (!fs-ro !try)
pub fn xac_file_size(path: String) -> i64 {
    al_list_head_or(xac_try_stat(path), 0)
}

/// Check whether a path is non-empty and starts with '/'.
pub fn xac_abs_path_p(p: Val) -> bool {
    ((!p.is_none()) && ((p.len() > 0) && (al_at(p, 0) == 47)))
}

/// Check via a precomputed sys-stat tuple whether a path is a regular file (S_IFREG).
// local
fn xac_stat_regular_p(st: Val) -> bool {
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && ((nth(2, st) & 61440) == 32768)))
}

/// Check via a precomputed sys-stat tuple whether a path is an executable regular file (S_IFREG + x-bit).
// local
fn xac_stat_regular_exec_p(st: Val) -> bool {
    if (!st.is_none()) {
        if (!(al_truthy(&(nth(3, st))))) {
            {
                let mode = nth(2, st);
                (((mode & 61440) == 32768) && (!((mode & 73) == 0)))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check via a single sys-stat that a path exists, is a regular file (S_IFREG), and has an execute bit.
// !caps: (!fs-ro !try)
pub fn xac_regular_exec_p(path: String) -> bool {
    xac_stat_regular_exec_p(xac_try_stat(path))
}

/// Return (path . stat-tuple) for the first absolute, regular, executable path from a candidate list, or nil.
// local
// !caps: (!fs-ro !try)
fn xac_probe_exec_st(paths: XacStrList) -> Val {
    if paths.is_none() {
        None
    } else {
        let p = head(paths);
        if al_truthy(&(xac_abs_path_p(p))) {
            let st = xac_try_stat(p);
            if al_truthy(&(xac_stat_regular_exec_p(st))) {
                cons(p, st)
            } else {
                xac_probe_exec_st(tail(paths))
            }
        } else {
            xac_probe_exec_st(tail(paths))
        }
    }
}

/// Return the first absolute, regular, executable path from a candidate list.
// !caps: (!fs-ro !try)
pub fn xac_probe_exec(paths: XacStrList) -> Val {
    let hit = xac_probe_exec_st(paths);
    if hit.is_none() {
        None
    } else {
        head(hit)
    }
}

/// Security: only absolute $PATH entries without "."/".." segments are searched (never `command -v`, which in bash's
/// POSIX mode turns an empty or "." entry into "$PWD/./tool"), so a CWD-relative or repo-planted tool is never run.
// !caps: (!fs-ro !exec !try)
pub fn xac_which(name: String) -> Val {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "set -f; unset -f printf test 2>/dev/null; case \"$1\" in ''|*/*) exit 1;; esac; IFS=:; for _d in $PATH; do case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ]; then printf %s \"$_p\"; exit 0; fi; done; exit 1",
            "_",
            name
        ],
        ""
    );
    let rc = nth(0, ex);
    let out = xac_trim(nth(1, ex));
    if ((rc == 0) && al_truthy(&(xac_abs_path_p(out))) && al_truthy(&(xac_executable_p(out)))) {
        out
    } else {
        None
    }
}

/// POSIX shell trust predicates for tool discovery (the lib/exp/sh.aln policy): same-named shell functions are unset
/// and external tools run with PATH pinned; upg_ok/chk/anc_ok vet ownership and writability of every ancestor up to /,
/// chk_hit vets a hit and its readlink -f target, and path_hit prints the first vetted absolute-$PATH match.
pub fn xac_sh_trust_fns() -> String {
    "set -f; unset -f ls id getent readlink printf test 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_ww() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; esac; return 0; }; under_home() { case \"$HOME\" in /*) ;; *) return 1;; esac; h=\"$HOME\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || true); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || true); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_ww \"$hd\" && no_ww \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_ww \"$rhd\" && no_ww \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _ifs=\"$IFS\"; IFS=:; set -f; for _d in $PATH; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"
}

/// Strip trailing '/' characters from a non-root path so lstat inspects the link itself.
pub fn xac_strip_trailing_slashes_loop(p: String, hi: i64) -> String {
    if ((hi > 1) && (al_at(p, al_wrap((hi - 1))) == 47)) {
        xac_strip_trailing_slashes_loop(p, al_wrap((hi - 1)))
    } else {
        (&p[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return path with any redundant trailing slashes removed while preserving root "/".
pub fn xac_strip_trailing_slashes(p: String) -> String {
    let n = p.len();
    if (n <= 1) {
        p
    } else {
        xac_strip_trailing_slashes_loop(p, n)
    }
}

/// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK = 0120000).
// !caps: (!fs-ro !try)
pub fn xac_lstat_symlink_p(p: String) -> bool {
    let st = xac_try_lstat(p);
    ((!st.is_none()) && ((nth(2, st) & 61440) == 40960))
}

/// Check via sys-lstat whether a path entry itself is a non-symlink regular file (S_IFREG = 0100000).
// !caps: (!fs-ro !try)
pub fn xac_lstat_regular_p(p: String) -> bool {
    let st = xac_try_lstat(p);
    ((!st.is_none()) && ((nth(2, st) & 61440) == 32768))
}

/// Tail-recursively split a path string on '/' into non-empty path segments.
pub fn xac_split_path_segs_loop(s: String, i: i64, n: i64, start: i64, acc: XacStrList) -> XacStrList {
    if (i >= n) {
        reverse(
            if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            }
        )
    } else if (al_at(s, i) == 47) {
        let acc2 = if (i > start) {
            cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        xac_split_path_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    } else {
        xac_split_path_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a POSIX path into its non-empty '/' delimited segments.
pub fn xac_split_path_segs(s: String) -> XacStrList {
    xac_split_path_segs_loop(s, 0, s.len(), 0, None)
}

/// Pop the last component of a canonical absolute path, clamping at root "/".
pub fn xac_path_parent(cur: String) -> String {
    let n = cur.len();
    if (n <= 1) {
        "/"
    } else {
        let idx = xac_last_slash(cur, al_wrap((n - 1)));
        if (idx <= 0) {
            "/"
        } else {
            (&cur[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Walk canonical path segments via sys-lstat and sys-readlink (capped at 40 hops), matching readlink -f or -m.
// !caps: (!fs-ro !try)
pub fn xac_realpath_loop(cur: String, segs: XacStrList, hops: i64, allow_missing: bool, trail: bool) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        if ((!al_truthy(&(allow_missing))) && al_truthy(&(trail)) && (!(cur == "/"))) {
            let st = xac_try_lstat(cur);
            if ((!st.is_none()) && (nth(3, st)).is_none()) {
                None
            } else {
                cur
            }
        } else {
            cur
        }
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xac_realpath_loop(cur, rem, hops, allow_missing, trail)
        } else if (seg == "..") {
            xac_realpath_loop(xac_path_parent(cur), rem, hops, allow_missing, trail)
        } else {
            let next_p = (if (cur == "/") { concat("/", seg) } else { concat(cur, "/", seg) });
            let st = xac_try_lstat(next_p);
            if ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)) {
                let target = sys_readlink(next_p);
                if (target.is_none() || (target.len() == 0) || al_truthy(&(xac_has_bad_ctrl_p(target)))) {
                    None
                } else {
                    let ttrail = ((target.len() > 1) && (al_at(target, -1) == 47));
                    let tsegs = xac_split_path_segs(target);
                    let ntrail = (if rem.is_none() { (if al_truthy(&(trail)) { trail } else { ttrail }) } else { trail });
                    let base = (if al_truthy(&(xac_abs_path_p(target))) { "/" } else { cur });
                    xac_realpath_loop(base, append(tsegs, rem), al_wrap((hops + 1)), allow_missing, ntrail)
                }
            } else if al_truthy(&(allow_missing)) {
                xac_realpath_loop(next_p, rem, hops, true, trail)
            } else if rem.is_none() {
                xac_realpath_loop(next_p, None, hops, None, trail)
            } else if ((!st.is_none()) && (!(nth(3, st)).is_none())) {
                xac_realpath_loop(next_p, rem, hops, None, trail)
            } else {
                None
            }
        }
    }
}

/// Canonicalize path using native syscalls without forking; allow-missing selects readlink -m vs -f rules.
// !caps: (!fs-ro !try)
pub fn xac_realpath_core(path: Val, allow_missing: bool) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(&(xac_has_bad_ctrl_p(path)))) {
        None
    } else {
        let trail = ((path.len() > 1) && (al_at(path, -1) == 47));
        let abs_p = if al_truthy(&(xac_abs_path_p(path))) {
            path
        } else {
            {
                let cwd = xac_current_dir();
                if cwd.is_none() {
                    None
                } else {
                    xac_path_join(cwd, path)
                }
            }
        };
        if abs_p.is_none() {
            None
        } else {
            xac_realpath_loop("/", xac_split_path_segs(abs_p), 0, allow_missing, trail)
        }
    }
}

/// Canonical absolute path of PATH (symlinks resolved, matching readlink -f) or nil.
// !caps: (!fs-ro !try)
pub fn xac_realpath(path: Val) -> Val {
    xac_realpath_core(path, None)
}

/// Canonical absolute path of PATH allowing missing components (matching readlink -m) or nil.
// !caps: (!fs-ro !try)
pub fn xac_realpath_missing(path: Val) -> Val {
    xac_realpath_core(path, true)
}

/// Directory of the running binary, read from /proc/self/exe without forking (Linux, never argv[0]/CWD); without
/// /proc (macOS) an absolute argv[0], or a relative one containing '/' (`build/alien`) canonicalized against the CWD.
// !caps: (!fs-ro !try)
pub fn xac_real_self_dir(argv0: String) -> String {
    let out = sys_readlink("/proc/self/exe");
    if ((!out.is_none()) && (out.len() > 1) && al_truthy(&(xac_abs_path_p(out)))) {
        xac_dirname(out)
    } else if al_truthy(&(xac_abs_path_p(argv0))) {
        xac_dirname(argv0)
    } else if ((argv0.len() > 0) && (string_find(argv0, "/", 0) >= 0)) {
        let rp = xac_realpath(argv0);
        if (stringp(rp) && al_truthy(&(xac_abs_path_p(rp)))) {
            xac_dirname(rp)
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
/// every macOS install ships is a regular file, so every Linux code path stays unchanged.
// !caps: (!fs-ro !try)
pub fn xac_host_is_macos_p() -> bool {
    if xac_try_lstat("/proc/self").is_none() {
        xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist")
    } else {
        None
    }
}

/// Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
/// on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
// !caps: (!fs-ro !try)
pub fn xac_apple_os_symlink_target(p: String) -> Val {
    if (((p == "/tmp") || (p == "/var")) && al_truthy(&(xac_host_is_macos_p()))) {
        let r = xa_try(
            (|| {
                sys_readlink(p)
            })
        );
        let tg = (if al_eq(al_at(r, 0), sym("ok")) { al_at(r, 1) } else { None });
        let phys = concat("/private", p);
        if (stringp(tg) &&
            ((tg == concat("private", p)) || (tg == phys)) &&
            (!al_truthy(&(xac_lstat_symlink_p("/private")))) &&
            (!al_truthy(&(xac_lstat_symlink_p(phys)))) &&
            al_truthy(&(xac_dir_p(phys)))) {
            phys
        } else {
            None
        }
    } else {
        None
    }
}

/// POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
/// runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
/// clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
/// mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
pub fn xac_sh_portable_fns() -> String {
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

/// Join a candidate binary name onto dir only when dir is an absolute path.
pub fn xac_abs_join(dir: String, name: String) -> String {
    if al_truthy(&(xac_abs_path_p(dir))) {
        xac_path_join(dir, name)
    } else {
        ""
    }
}

/// Tail-recursively join candidate tool binary names onto an absolute directory path.
pub fn xac_join_all_loop(dir: String, names: XacStrList, acc: XacStrList) -> XacStrList {
    if names.is_none() {
        reverse(acc)
    } else {
        xac_join_all_loop(dir, tail(names), cons(xac_abs_join(dir, head(names)), acc))
    }
}

/// NOTE: the "self-dir" parameter threaded through the CLI is really argv[0]; the
/// real directory of the running binary is computed lazily via /proc/$PPID/exe.
/// Map candidate tool binary names onto an absolute directory path for sibling probing.
pub fn xac_join_all(dir: String, names: XacStrList) -> XacStrList {
    xac_join_all_loop(dir, names, None)
}

/// The real executable (kernel view, symlinks resolved) is always consulted first;
/// argv0 is only a fallback when /proc is unavailable.  Never trust a dir next to a symlink.
/// Returns (path . stat-tuple-or-nil), or nil if no tool is found.
// local
// !caps: (!fs-ro !exec !try)
fn xac_find_tool_st(argv0: String, names: XacStrList) -> Val {
    let d = xac_real_self_dir(argv0);
    let hit = xac_probe_exec_st(xac_join_all(d, names));
    if (!hit.is_none()) {
        hit
    } else {
        let w = xac_which_first(names);
        if w.is_none() {
            None
        } else {
            cons(w, None)
        }
    }
}

/// Resolve a sibling tool next to the running binary or via trusted PATH lookup.
// !caps: (!fs-ro !exec !try)
pub fn xac_find_tool(argv0: String, names: XacStrList) -> Val {
    let hit = xac_find_tool_st(argv0, names);
    if hit.is_none() {
        None
    } else {
        head(hit)
    }
}

/// Resolve the first candidate tool name available via trusted absolute PATH lookup.
// !caps: (!fs-ro !exec !try)
pub fn xac_which_first(names: XacStrList) -> Val {
    if names.is_none() {
        None
    } else {
        let hit = xac_which(head(names));
        if (!hit.is_none()) {
            hit
        } else {
            xac_which_first(tail(names))
        }
    }
}

/// Read $TMPDIR without forking via /proc/self/environ, defaulting to /tmp when unset or empty.
// local
// !caps: (!fs-ro !exec !try)
fn xac_tmp_base() -> String {
    let td = xac_getenv("TMPDIR");
    if (stringp(td) && (td.len() > 0)) {
        td
    } else {
        "/tmp"
    }
}

/// Create a mode-0700 private temporary directory under $TMPDIR or /tmp using a single mktemp exec when possible.
// !caps: (!fs-ro !exec !try)
pub fn xac_mktemp_dir(pfx: String) -> XacResult<String> {
    let template = xac_path_join(xac_tmp_base(), concat(pfx, ".XXXXXX"));
    let ex = sys_exec(vec!["mktemp", "-d", "--", template], "");
    let rc = nth(0, ex);
    let out = xac_trim(nth(1, ex));
    if ((rc == 0) && (out.len() > 0)) {
        let st = xac_try_lstat(out);
        if ((!st.is_none()) && ((nth(2, st) & 4095) == 448)) {
            cons(true, out)
        } else {
            let ch0 = sys_exec(vec!["chmod", "--", "00700", out], "");
            let ch = (if (nth(0, ch0) == 0) { ch0 } else { sys_exec(vec!["chmod", "--", "0700", out], "") });
            if (nth(0, ch) == 0) {
                cons(true, out)
            } else {
                xac_rm_temp_dir(out);
                cons(None, "failed to create private temporary directory")
            }
        }
    } else {
        cons(None, "failed to create private temporary directory")
    }
}

/// Recursively delete a temporary directory created by the CLI.
// !caps: !exec
pub fn xac_rm_temp_dir(dir: Val) -> Val {
    if ((!dir.is_none()) && (dir.len() > 0)) {
        let _ = sys_exec(vec!["/bin/rm", "-rf", "--", dir], "");
        None
    } else {
        None
    }
}

/// Return true when every byte of s is an ASCII hex digit or '-'.
// local
fn xac_uuid_chars_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70)) || (c == 45)) {
            xac_uuid_chars_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Read a 36-byte kernel CSPRNG UUID from /proc/sys/kernel/random/uuid without forking, or nil if unavailable.
// local
// !caps: (!fs-ro !try)
fn xac_read_proc_uuid() -> Val {
    let r = xa_try(
        (|| {
            read_file("/proc/sys/kernel/random/uuid")
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let s = xac_trim(al_at(r, 1));
        let n = s.len();
        if ((n >= 36) && (n <= 64) && al_truthy(&(xac_uuid_chars_p(s, 0, n)))) {
            s
        } else {
            None
        }
    }
}

/// Read the effective UID from procfs, or return nil if it cannot be established without a fork.
// local
// !caps: (!fs-ro !try)
fn xac_proc_euid() -> Val {
    let r = xa_try(
        (|| {
            read_file("/proc/self/status")
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let txt = al_at(r, 1);
        let n = txt.len();
        let pos = string_find(txt, "\nUid:\t", 0);
        if (pos < 0) {
            None
        } else {
            let p0 = al_wrap((pos + 6));
            let t1 = bytes_find_byte(txt, p0, 9);
            if ((t1 < 0) || (al_wrap((t1 + 1)) >= n)) {
                None
            } else {
                let p1 = al_wrap((t1 + 1));
                let t2 = bytes_find_byte(txt, p1, 9);
                let euid = if (t2 > p1) {
                    (&txt[p1..t2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ""
                };
                if ((euid.len() > 0) && al_truthy(&(xac_all_digits_p(euid)))) {
                    euid
                } else {
                    None
                }
            }
        }
    }
}

/// Restrict the pre-created staging-file path to callers proven not to be root.
// local
// !caps: (!fs-ro !try)
fn xac_proc_euid_nonzero_p() -> bool {
    let euid = xac_proc_euid();
    (if al_truthy(&(euid)) { (!(euid == "0")) } else { None })
}

/// Check whether Linux kernel fs.protected_symlinks is enabled ("1") via /proc without forking.
// local
// !caps: (!fs-ro !try)
fn xac_protected_symlinks_p() -> bool {
    let r = xa_try(
        (|| {
            read_file("/proc/sys/fs/protected_symlinks")
        })
    );
    (al_eq(al_at(r, 0), sym("ok")) && (xac_trim(al_at(r, 1)) == "1"))
}

/// Verify dir is safe for a pre-created mode-0600 CSPRNG staging file without a staging subdirectory:
/// standard root-owned sticky temp dirs (/tmp, /var/tmp, /dev/shm) verified via lstat (non-symlink + sticky bit)
/// under a non-root EUID with kernel protected_symlinks enabled, or a non-group/world-writable dir under a non-root EUID.
// local
// !caps: (!fs-ro !try)
fn xac_staging_dir_safe_for_file_p(dir: String) -> bool {
    if ((dir == "/tmp") || (dir == "/var/tmp") || (dir == "/dev/shm")) {
        let st = xac_try_lstat(dir);
        if (!st.is_none()) {
            if (!(nth(3, st)).is_none()) {
                {
                    let mode = nth(2, st);
                    if ((mode & 61440) == 16384) {
                        if (!((mode & 512) == 0)) {
                            (if al_truthy(&(xac_proc_euid_nonzero_p())) { xac_protected_symlinks_p() } else { None })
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
        let st = xac_try_stat(dir);
        if (!st.is_none()) {
            if (!(nth(3, st)).is_none()) {
                {
                    let mode = nth(2, st);
                    if ((mode & 61440) == 16384) {
                        (if ((mode & 18) == 0) { xac_proc_euid_nonzero_p() } else { None })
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

/// Write a private mode-0600 staging file with a kernel CSPRNG name, or return nil for directory staging.
// local
// !caps: (!fs !try)
fn xac_alloc_staging_file(dir: String, body: String) -> Val {
    if ((dir.len() == 0) || (!al_truthy(&(xac_staging_dir_safe_for_file_p(dir))))) {
        None
    } else {
        let uuid = xac_read_proc_uuid();
        if uuid.is_none() {
            None
        } else {
            let path = xac_path_join(dir, concat(".alien-build.", uuid));
            if (!xac_try_lstat(path).is_none()) {
                None
            } else {
                let w = xa_try(
                    (|| {
                        bytes_write_file(body, path, 384)
                    })
                );
                if (!(al_eq(al_at(w, 0), sym("ok")))) {
                    let st_fail = xac_try_lstat(path);
                    if ((!st_fail.is_none()) && (nth(3, st_fail)).is_none() && ((nth(2, st_fail) & 61440) == 32768)) {
                        let _ = xa_try(
                            (|| {
                                sys_unlink(path)
                            })
                        );
                        None
                    } else {
                        None
                    }
                } else {
                    let st = xac_try_lstat(path);
                    if ((!st.is_none()) &&
                        (nth(3, st)).is_none() &&
                        ((nth(2, st) & 61440) == 32768) &&
                        (nth(0, st) == body.len()) &&
                        ((nth(2, st) & 511) == 384)) {
                        cons(sym("file"), path)
                    } else {
                        if ((!st.is_none()) && (nth(3, st)).is_none() && ((nth(2, st) & 61440) == 32768)) {
                            let _ = xa_try(
                                (|| {
                                    sys_unlink(path)
                                })
                            );
                            None;
                        }
                        None
                    }
                }
            }
        }
    }
}

/// An explicit tool path without a slash is taken relative to the CWD ("./name"): the
/// runtime never execs a bare name from the CWD, so make the intent explicit.
pub fn xac_explicit_path(p: Val) -> Val {
    if (p.is_none() || (p.len() == 0) || (xac_last_slash(p, al_wrap((p.len() - 1))) >= 0)) {
        p
    } else {
        concat("./", p)
    }
}

/// Verify via kernel eaccess (test -x) that the current user can execute path, respecting noexec mounts and POSIX ACLs.
// !caps: (!fs-ro !exec !try)
pub fn xac_exec_ok_p(path: String) -> bool {
    let st = xac_try_stat(path);
    if (st.is_none() ||
        al_truthy(&(nth(3, st))) ||
        (!((nth(2, st) & 61440) == 32768)) ||
        ((nth(2, st) & 73) == 0)) {
        None
    } else {
        let rc = nth(0, sys_exec(vec!["test", "-x", path], ""));
        if (rc == 127) {
            (nth(0, sys_exec(vec!["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")) == 0)
        } else {
            (rc == 0)
        }
    }
}

/// Resolve a helper tool binary from an explicit CLI override, sibling executable dir, or trusted PATH.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_tool(opts: XacOpts, key: String, self_dir: String, names: XacStrList, label: String, flag: String) -> XacResult<String> {
    let explicit = xac_explicit_path(opts.get(key));
    if (!explicit.is_none()) {
        if (explicit.len() == 0) {
            cons(None, concat(label, " binary path cannot be empty"))
        } else if (!al_truthy(&(xac_regular_file_p(explicit)))) {
            cons(None, concat(label, " binary not found: ", explicit))
        } else if (!(al_truthy(&(xac_executable_p(explicit))) && al_truthy(&(xac_exec_ok_p(explicit))))) {
            cons(None, concat(label, " binary is not executable: ", explicit))
        } else {
            cons(true, explicit)
        }
    } else {
        let hit = xac_find_tool(self_dir, names);
        if (!hit.is_none()) {
            cons(true, hit)
        } else {
            cons(None, concat("no native ", head(names), " found (pass ", flag, " <path> or run 'make all')"))
        }
    }
}

/// Resolve the native Alien compiler binary along with its cached stat tuple (when probed), avoiding redundant stats.
// local
// !caps: (!fs-ro !exec !try)
fn xac_resolve_compiler_st(opts: XacOpts, self_dir: String) -> XacResult<Val> {
    let explicit = xac_explicit_path(opts.get("compiler"));
    if (!explicit.is_none()) {
        if (explicit.len() == 0) {
            cons(None, "compiler binary path cannot be empty")
        } else {
            let st = xac_try_stat(explicit);
            if (!al_truthy(&(xac_stat_regular_p(st)))) {
                cons(None, concat("compiler binary not found: ", explicit))
            } else if (!(al_truthy(&(xac_stat_regular_exec_p(st))) && al_truthy(&(xac_exec_ok_p(explicit))))) {
                cons(None, concat("compiler binary is not executable: ", explicit))
            } else {
                cons(true, cons(explicit, st))
            }
        }
    } else {
        let hit = xac_find_tool_st(self_dir, vec!["alien-compiler", "xa_stage2"]);
        if (!hit.is_none()) {
            cons(true, hit)
        } else {
            cons(None, "no native compiler found (pass --compiler <path> or run 'make all')")
        }
    }
}

/// Resolve the native Alien compiler binary (alien-compiler or xa_stage2) from --compiler, sibling dir, or PATH.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_compiler(opts: XacOpts, self_dir: String) -> XacResult<String> {
    let r = xac_resolve_compiler_st(opts, self_dir);
    if al_truthy(&(head(r))) {
        cons(true, head(tail(r)))
    } else {
        r
    }
}

/// Resolve the native incremental XAO linker binary (alien-link or xa_xao_linker).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_xao_linker(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "xao-linker", self_dir, vec!["alien-link", "xa_xao_linker"], "xao linker", "--xao-linker")
}

/// Resolve the native E-Graph optimizer binary (alien-opt).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_opt_bin(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "opt-bin", self_dir, vec!["alien-opt"], "optimizer", "--opt-bin")
}

/// Resolve the native Lean 4 extractor binary (alien-lean).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_lean_bin(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "lean-bin", self_dir, vec!["alien-lean"], "lean extractor", "--lean-bin")
}

/// Resolve the native zero-dependency certifying verifier binary (alien-verify).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_verify_bin(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "verify-bin", self_dir, vec!["alien-verify"], "native verifier", "--verify-bin")
}

/// Resolve the native Alien source renderer binary (alien-render).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_render_bin(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "render-bin", self_dir, vec!["alien-render"], "render", "--render-bin")
}

/// Resolve the native Alien formatter binary (alien-fmt).
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_fmt_bin(opts: XacOpts, self_dir: String) -> XacResult<String> {
    xac_resolve_tool(opts, "fmt-bin", self_dir, vec!["alien-fmt"], "formatter", "--fmt-bin")
}

/// Reverse-append a reversed prefix list onto a tail list in O(n) tail-recursive steps.
pub fn xac_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xac_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Unlink a path only if it exists as a regular file.
// !caps: (!fs !try)
pub fn xac_safe_unlink(path: Val) -> Val {
    if ((!path.is_none()) && al_truthy(&(xac_regular_file_p(path)))) {
        sys_unlink(path)
    } else {
        None
    }
}

/// Print complete CLI usage, mode flags, backend options, and execution flags.
// !caps: !io
pub fn xac_print_help() -> i64 {
    print(" .-- --.   Alien -- Agent Language: Immutable, Effect-safe, Native");
    print("(  \\ /  )  Pure-by-Default Native x86-64 / AArch64 / ELF64 Compiler CLI");
    print(" \\     /");
    print("  `- -'");
    print("");
    print("Usage: alien [options]");
    print("");
    print("Modes:");
    print(concat("  --assemble [dir]          Assemble ", xac_compiler_modules().len().to_string(), " compiler .aln modules -> <dir>/xa_compiler_all.aln"));
    print("  --file <path>             Input .aln source file to compile or extract");
    print("  --aln-manifest <path>     Manifest file listing .aln sources to compile");
    print("  --jit-aln <path>          Run in-process W^X JIT directly via native compiler");
    print("  --no-macro-cache          Bypass the private macro expansion cache");
    print("  --sandbox                 Run --jit-aln in Tier 1 hardened in-process sandbox");
    print("  --safe-jit                Run --jit-aln in Tier 2 OS-isolated seccomp-bpf sandbox (--caps none)");
    print("  --compile-daemon          Invoke native compiler --compile-daemon");
    print("  --daemon-input <file>     Batch stdin file for --compile-daemon");
    print("  --daemon-start            Start persistent background compile daemon in --daemon-dir");
    print("  --daemon-stop             Stop persistent background compile daemon");
    print("  --daemon-status           Report persistent compile daemon status");
    print("  --daemon-dir <dir>        Daemon socket/PID directory (default: private per-user 0700 dir)");
    print("  --eval-fast <code-str>    Evaluate Lisp snippet in warm daemon sandbox (with --run <fn>)");
    print("  --reader-self-test        Check the source readers against the compiler reader (tests/reader_corpus.aln)");
    print("  --verify                  Verify pure compilation + Lean 4 extraction + Lean 4 kernel");
    print("  --verify-native           Verify pure compilation + zero-dep native certifying verifier (alien-verify)");
    print("  --native                  Use native verifier backend with --verify (alias for --verify-native)");
    print("  --lean                    Extract pure Alien --file to Lean 4 via alien-lean");
    print("  --render <py|js|ts|rust|go|erl|cpp|compact>");
    print("                            Render Alien --file to human-readable or compact Alien syntax via alien-render");
    print("  --fmt                     Format/flatten Alien --file (let->let*, ->>, cond, and/or) via alien-fmt");
    print("  --fmt-in-place, -i        Format --file in place (implies --fmt; requires regular file)");
    print("  --fmt-check               Check if --file needs formatting (implies --fmt; exits non-zero on diff)");
    print("  --expand-macros           Expand pure defmacro forms in --file via native sandbox (stdout or --out <path>)");
    print("  --macroexpand             Alias for --expand-macros");
    print("  --emit-air                Emit verified AIR-H IR for --file (stdout or --out <path>)");
    print("  --emit-air-l              Emit verified AIR-L IR for --file (stdout or --out <path>)");
    print("  --setup-git-diff <py|js|ts|rust|go|erl>");
    print("                            Configure git diff.alien.textconv + .gitattributes for Alien files");
    print("");
    print("Target & Output:");
    print("  --acr                     Opt-in ACR M:N preemptive green-actor runtime (zero stock overhead)");
    print("  --runtime <stock|acr>     Actor runtime: stock (default) or acr (alias for --acr)");
    print("  --acr-coop                Cooperative ACR mode without preemption checkpoints (with --acr)");
    print("  --acr-rt-qos              Opt-in soft-real-time QoS build: stamps lib/acr_qos.aln enabled (with --acr)");
    print("  --acr-workers <N>         ACR worker thread count 1..64 (sets ALIEN_ACR_WORKERS=<N>)");
    print("  --no-actor-fastpath       Disable automatic stock delegation for actor-free programs under --acr");
    print("  --target <triple>         Target OS/arch (default: x86-64-linux; aarch64-apple-darwin on a macOS arm64 host)");
    print("  --a64-lse                 Enable ARMv8.1-A LSE atomics on Linux/Android AArch64 (auto-ON on Apple Silicon)");
    print("                            Supported: x86-64-linux (x86_64-linux, x86-64), aarch64-linux (arm64-linux, aarch64),");
    print("                            aarch64-apple-darwin (arm64-apple-darwin, arm64-macos),");
    print("                            aarch64-apple-ios (arm64-ios), aarch64-apple-ios-sim (arm64-ios-sim),");
    print("                            aarch64-linux-android (arm64-android, android-arm64),");
    print("                            x86-64-linux-android (x86_64-linux-android, android-x64),");
    print("                            x86-64-pc-windows-msvc (x86_64-pc-windows-msvc, x86-64-windows, win64),");
    print("                            wasm32-unknown-unknown (wasm32, wasm32-web), wasm32-wasi (wasm32-wasip1)");
    print("  --bin, --out-elf <path>   Output ELF64 path (x86-64-linux/aarch64-linux; a clang-linked Mach-O on a macOS host;");
    print("                            default: temp file cleaned up after run)");
    print("  --out-obj <path>          Emit a relocatable object: ELF64 .o (Linux/Android), Mach-O .o (Apple),");
    print("                            COFF .obj (Windows) or a .wasm module (wasm32); zero external tools");
    print("  --lib                     Library mode (valid with --out-obj/--link-*; required on iOS targets, implied there)");
    print("  --lib-prefix <ident>      ASCII C identifier prefix for the 5 library lifecycle exports");
    print("  --emit-header <path>      Emit deterministic C99/C++ header for exported C-ABI symbols");
    print("  --emit-modulemap <path>   Emit a Clang/Swift module.modulemap for the --emit-header header");
    print("  --android-api <N>         Android API level 21..99 for NDK linking (default: 26)");
    print("  --minos <ver>             Apple LC_BUILD_VERSION minos (major.minor[.patch], Apple targets only)");
    print("  --sdk-version <ver>       Apple LC_BUILD_VERSION sdk (major.minor[.patch], Apple targets only)");
    print("  --link-exe <path>         Emit temp .o and link native executable via host cc");
    print("  --link-shared <path>      Emit temp .o (--lib) and link shared library (.so/.dylib) via host cc");
    print("                            Android: <arch>-linux-android<N>-clang (NDK); Windows: lld-link or link.exe");
    print("                            with kernel32.lib ws2_32.lib bcrypt.lib; wasm32 has no link step (.wasm is final)");
    print("  --link-staticlib <path>   Emit temp .o (--lib) and archive static library (.a/.lib) via host ar");
    print("                            Apple: llvm-ar rcsD --format=darwin ($LLVM_AR or PATH; host ar only on macOS)");
    print("  --link-lib <name>         Repeatable library name (-l<name>) for --link-exe/--link-shared");
    print("  --link-dir <dir>          Repeatable library search dir (-L<dir>) for --link-exe/--link-shared");
    print("  --check-contracts         Enable runtime requires/ensures contract checks");
    print("  --no-typecheck            Skip offline static type checking for fast scripting/JIT iteration");
    print("                            (preserves runtime type/memory safety guards and capability checks)");
    print("  --strict-types            Require explicit type annotations on all top-level defs and reject implicit any");
    print("  --caps <list>             Restrict static capabilities: none, all, or a comma list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi");
    print("                            Valid names: io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi (unknown names are an error)");
    print("  --                        End of options; arguments after -- are rejected (use --args for function arguments)");
    print("  --fast                    Use warm background compile daemon when eligible (x86-64; falls back to cold)");
    print("  --json                    Emit machine-readable single-line JSON output and diagnostics");
    print("  --dry-run                 Preview --setup-git-diff changes without writing config or files");
    print("  --opt                     Run proof-carrying E-Graph AST optimizer (alien-opt) before compile");
    print("  --opt-laws <path>         Custom agent rewrite laws file for --opt");
    print("  --opt-stats               Pass --stats to alien-opt and print OPT summary before compile");
    print("  --opt-bin <path>          Path to native alien-opt binary");
    print("  --out, --lean-out, --render-out <path>");
    print("                            Output path for --lean, --render, --expand-macros, --emit-air* (default: stdout)");
    print("  --module, --lean-module <Name>");
    print("                            Lean 4 namespace name for --lean (default: AlienExtracted)");
    print("  --stats                   Print stats summary in --lean or --render mode");
    print("  --lean-bin <path>         Path to native alien-lean binary");
    print("  --verify-bin <path>       Path to native alien-verify binary");
    print("  --annotate                Include original Alien signature comments in --render output");
    print("  --render-bin <path>       Path to native alien-render binary");
    print("  --fmt-bin <path>          Path to native alien-fmt binary");
    print("  --no-letstar              Disable nested let -> let* in --fmt mode");
    print("  --no-thread               Disable linear let* -> ->> in --fmt mode");
    print("  --no-cond                 Disable else-if -> cond in --fmt mode");
    print("  --no-and                  Disable then-guard/and/or flattening in --fmt mode");
    print("  --shake                   Dead-code elimination (tree-shaken ELF64; the default)");
    print("  --no-shake                Disable dead-code elimination");
    print("  -O1, --O1                 Default fast optimization tier (~45 ms cold compile)");
    print("  -O2, --O2                 Release optimization tier (leaf loops, peel inline, escape, FBIP, O2 peephole)");
    print("  --profile                 Compile instrumented ELF64 and pass --profile on run");
    print("  --profile-json            Compile instrumented ELF64 and pass --profile-json on run");
    print("  --trace <fn>              Trace function calls (or \"*\") during compiled execution");
    print("  --max-bytes <N>           Sandbox heap limit in bytes (--eval-fast: 1048576, --sandbox/--safe-jit: 4194304)");
    print("  --max-steps <N>           Sandbox step limit (default: 1000000)");
    print("  --timeout-ms <N>          Wall-clock timeout in ms for --safe-jit (default: 5000)");
    print("  --xao-cache <dir>         Incremental .xao object cache via native alien-link (xa_xao_linker)");
    print("  --auto-xao                Auto incremental .xao cache in <entry_dir>/.alien_xao_cache");
    print("  --lib-dir <dir>           Additional trusted search root for (import ...) modules");
    print("  --xao-linker <path>       Path to native alien-link (xa_xao_linker) binary");
    print("  --workers <N>             Parallel compile workers for --xao-cache");
    print("  --compiler, --native-compiler <path>");
    print("                            Native stage-2 compiler binary (auto-probes alien-compiler, xa_stage2)");
    print("");
    print("Execution (--run / --call / --jit-aln):");
    print("  --run, --call <fn>        Exported function to invoke on compiled binary or JIT");
    print("  --args <sexp>             S-expression argument list for --run/--call");
    print("  --file-arg <path>         Pass file contents as string arg to --run/--call");
    print("  --aln-file-arg <path>     Pass parsed Alien forms from file as arg to --run/--call");
    print("  --raw                     Print raw string return value");
    print("  --format-program          Format returned Lisp forms as program");
    print("  --bench <N>               Run benchmark loop N iterations");
    print("  --gc-stats                Print GC statistics");
    print("  --gc-size <bytes>         Override the GC nursery size (1..4294967296 bytes; clamped to 64 KiB..1 GiB)");
    print("  --help, -h                Show this help message");
    0
}

/// Construct the initial (empty) CLI options map.
pub fn xac_default_opts() -> XacOpts {
    HashMap::new()
}

/// Consume a required string flag argument and continue parsing CLI options.
pub fn xac_take_str(flag: String, rest: XacStrList, opts: XacOpts, key: String) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xac_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Validates one proper argument list, preserving its spelling and treating whitespace or comments as no arguments.
pub fn xac_validate_args(raw: Val) -> XacResult<Val> {
    if raw.is_none() {
        cons(true, None)
    } else {
        let parsed = xac_parse_lisp(raw);
        let forms = tail(parsed);
        if head(parsed).is_none() {
            cons(None, concat("invalid --args: ", forms))
        } else if forms.is_none() {
            cons(true, None)
        } else if (pairp(forms) && tail(forms).is_none() && (xac_proper_list_len_loop(head(forms), 0) >= 0)) {
            cons(true, raw)
        } else {
            cons(None, "invalid --args: expected exactly one proper list")
        }
    }
}

/// Consume and validate a non-negative decimal integer flag argument and continue parsing.
pub fn xac_take_uint(flag: String, rest: XacStrList, opts: XacOpts, key: String) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing integer value for ", flag))
    } else {
        let raw = head(rest);
        let val = xac_parse_uint(raw);
        if val.is_none() {
            cons(None, concat("invalid non-negative integer for ", flag, ": ", raw))
        } else {
            xac_parse_args_loop(tail(rest), map_put(opts, key, raw))
        }
    }
}

/// Consume --gc-size: a positive byte count up to 4294967296, forwarded unchanged to every build and run mode, each
/// of which clamps it to the runtime's 64 KiB..1 GiB nursery range. 0 is rejected (it used to mean the default heap for
/// --file / --jit-aln runs but a 64 KiB nursery for --out-obj objects).
pub fn xac_take_gc_size(flag: String, rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing integer value for ", flag))
    } else {
        let raw = head(rest);
        let val = xac_parse_uint(raw);
        if (val.is_none() || (val < 1) || (val > 4294967296)) {
            cons(None, concat("invalid ", flag, " (expected a byte count from 1 to 4294967296): ", raw))
        } else {
            xac_parse_args_loop(tail(rest), map_put(opts, "gc-size", raw))
        }
    }
}

/// Validate and store a --runtime value ("stock" or "acr") into opts.
pub fn xac_set_runtime(val: String, rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if (val == "acr") {
        xac_parse_args_loop(rest, map_put(map_put(opts, "acr", true), "runtime-set", true))
    } else if (val == "stock") {
        xac_parse_args_loop(rest, map_put(map_put(opts, "acr", None), "runtime-set", true))
    } else {
        cons(None, concat("invalid --runtime value: ", val, " (expected stock or acr)"))
    }
}

/// Consume and validate the --runtime <stock|acr> flag.
pub fn xac_take_runtime(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --runtime (expected stock or acr)")
    } else {
        xac_set_runtime(head(rest), tail(rest), opts)
    }
}

/// Validate and store an --acr-workers integer in 1..64 into opts.
pub fn xac_set_acr_workers(raw: String, rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    let val = xac_parse_uint(raw);
    if (val.is_none() || (val < 1) || (val > 64)) {
        cons(None, concat("invalid --acr-workers value: ", raw, " (expected integer 1..64)"))
    } else {
        xac_parse_args_loop(rest, map_put(opts, "acr-workers", val.to_string()))
    }
}

/// Consume and validate the --acr-workers <1..64> flag.
pub fn xac_take_acr_workers(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing integer value for --acr-workers (expected 1..64)")
    } else {
        xac_set_acr_workers(head(rest), tail(rest), opts)
    }
}

/// Return the canonical target triple selected in opts (defaulting to x86-64-linux).
pub fn xac_target_name(opts: XacOpts) -> String {
    al_map_get_or(opts, "target", "x86-64-linux")
}

/// Check whether the parsed CLI options target aarch64-linux.
pub fn xac_a64_target_p(opts: XacOpts) -> bool {
    (opts.get("target") == "aarch64-linux")
}

/// Check whether the parsed CLI options target aarch64-apple-darwin.
pub fn xac_darwin_target_p(opts: XacOpts) -> bool {
    (opts.get("target") == "aarch64-apple-darwin")
}

/// Check whether the parsed CLI options target iOS or iOS Simulator.
pub fn xac_ios_target_p(opts: XacOpts) -> bool {
    ((opts.get("target") == "aarch64-apple-ios") || (opts.get("target") == "aarch64-apple-ios-sim"))
}

/// Check whether the parsed CLI options target any Apple Silicon platform (Darwin, iOS, or iOS Simulator).
pub fn xac_apple_target_p(opts: XacOpts) -> bool {
    al_or(xac_darwin_target_p(opts), || xac_ios_target_p(opts))
}

/// Check whether the parsed CLI options explicitly select a non-x86-64-linux target.
pub fn xac_non_x64_target_p(opts: XacOpts) -> bool {
    let tgt = opts.get("target");
    ((!tgt.is_none()) && (!(tgt == "x86-64-linux")))
}

/// Check whether any object-emission or host-linking output flag is active (including the native macOS temporary
/// link `darwin-tmp-link`).
pub fn xac_obj_mode_p(opts: XacOpts) -> bool {
    if (!opts.get("out-obj").is_none()) {
        true
    } else {
        al_or(
            opts.get("darwin-tmp-link"),
            || (
                (!opts.get("link-exe").is_none()) ||
                ((!opts.get("link-shared").is_none()) || (!opts.get("link-staticlib").is_none()))
            )
        )
    }
}

/// Check whether library mode is active (explicit --lib, iOS target, or --link-shared/--link-staticlib).
pub fn xac_effective_lib_p(opts: XacOpts) -> bool {
    if (!opts.get("lib").is_none()) {
        true
    } else {
        al_or(
            xac_ios_target_p(opts),
            || ((!opts.get("link-shared").is_none()) || (!opts.get("link-staticlib").is_none()))
        )
    }
}

/// Canonical --target triples paired with their accepted aliases (mirrors the compiler's xa-tgt-lookup table).
pub fn xac_target_table() -> Val {
    vec![
        vec!["x86-64-linux", "x86_64-linux", "x86-64"],
        vec!["aarch64-linux", "arm64-linux", "aarch64"],
        vec!["aarch64-apple-darwin", "arm64-apple-darwin", "arm64-macos"],
        vec!["aarch64-apple-ios", "arm64-ios"],
        vec!["aarch64-apple-ios-sim", "arm64-ios-sim"],
        vec!["aarch64-linux-android", "arm64-android", "android-arm64"],
        vec!["x86-64-linux-android", "x86_64-linux-android", "android-x64"],
        vec!["x86-64-pc-windows-msvc", "x86_64-pc-windows-msvc", "x86-64-windows", "win64"],
        vec!["wasm32-unknown-unknown", "wasm32", "wasm32-web"],
        vec!["wasm32-wasi", "wasm32-wasip1"]
    ]
}

/// Scan the target table for a row whose canonical name or alias equals tgt, returning the canonical triple or nil.
pub fn xac_normalize_target_loop(rows: Val, tgt: String) -> Val {
    if rows.is_none() {
        None
    } else if al_truthy(&(xac_list_contains_p(head(rows), tgt))) {
        head(head(rows))
    } else {
        xac_normalize_target_loop(tail(rows), tgt)
    }
}

/// Normalize a --target triple or accepted alias to its canonical triple, or nil if unsupported.
pub fn xac_normalize_target(tgt: String) -> Val {
    xac_normalize_target_loop(xac_target_table(), tgt)
}

/// Human-readable list of the 10 canonical --target triples for diagnostics.
pub fn xac_target_expected_msg() -> String {
    "expected x86-64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-linux-android, x86-64-linux-android, x86-64-pc-windows-msvc, wasm32-unknown-unknown, or wasm32-wasi"
}

/// Consume and normalize the --target flag against all supported canonical triples and aliases.
pub fn xac_take_target(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing value for --target (", xac_target_expected_msg(), ")"))
    } else {
        let tgt = head(rest);
        let canon = xac_normalize_target(tgt);
        if canon.is_none() {
            cons(None, concat("invalid --target value: ", tgt, " (", xac_target_expected_msg(), ")"))
        } else {
            xac_parse_args_loop(tail(rest), map_put(map_put(opts, "target", canon), "target-set", true))
        }
    }
}

/// Consume and validate --android-api <N> (Android API level 21..99; 64-bit NDK targets start at API 21).
pub fn xac_take_android_api(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --android-api (expected an integer API level 21..99)")
    } else {
        let n = xac_parse_uint(head(rest));
        if ((!n.is_none()) && (n >= 21) && (n <= 99) && (head(rest).len() <= 2)) {
            xac_parse_args_loop(tail(rest), map_put(opts, "android-api", head(rest)))
        } else {
            cons(
                None,
                concat("invalid --android-api value: ", head(rest), " (expected an integer API level 21..99)")
            )
        }
    }
}

/// Return the selected Android API level string (default 26, Android 8.0).
pub fn xac_android_api(opts: XacOpts) -> String {
    al_map_get_or(opts, "android-api", "26")
}

/// Check whether the parsed CLI options target Android (aarch64-linux-android or x86-64-linux-android).
pub fn xac_android_target_p(opts: XacOpts) -> bool {
    (
        (opts.get("target") == "aarch64-linux-android") ||
        (opts.get("target") == "x86-64-linux-android")
    )
}

/// Check whether the parsed CLI options target Windows x64 (x86-64-pc-windows-msvc).
pub fn xac_windows_target_p(opts: XacOpts) -> bool {
    (opts.get("target") == "x86-64-pc-windows-msvc")
}

/// Check whether the parsed CLI options target WebAssembly (wasm32-unknown-unknown or wasm32-wasi).
pub fn xac_wasm_target_p(opts: XacOpts) -> bool {
    ((opts.get("target") == "wasm32-unknown-unknown") || (opts.get("target") == "wasm32-wasi"))
}

/// Check whether the selected target can build a static --out-elf executable directly (Linux glibc-free ELF only).
pub fn xac_elf_exe_target_p(opts: XacOpts) -> bool {
    let tgt = xac_target_name(opts);
    ((tgt == "x86-64-linux") || (tgt == "aarch64-linux"))
}

/// Return the object-only artifact hint used when a target cannot emit --out-elf executables.
pub fn xac_obj_only_hint(opts: XacOpts) -> String {
    if al_truthy(&(xac_wasm_target_p(opts))) {
        "use --out-obj <path.wasm>"
    } else if al_truthy(&(xac_windows_target_p(opts))) {
        "use --out-obj <path.obj>, --link-exe, --link-shared, or --link-staticlib"
    } else if al_truthy(&(xac_android_target_p(opts))) {
        "use --out-obj <path.o>, --link-shared, --link-exe, or --link-staticlib"
    } else {
        "use --out-obj <path.o>"
    }
}

/// Return true if byte cc is an ASCII letter or underscore ([A-Za-z_]).
pub fn xac_c_ident_head_p(cc: i64) -> bool {
    (((cc >= 65) && (cc <= 90)) || (((cc >= 97) && (cc <= 122)) || (cc == 95)))
}

/// Return true if byte cc is an ASCII alphanumeric or underscore ([A-Za-z0-9_]).
pub fn xac_c_ident_body_p(cc: i64) -> bool {
    al_or(xac_c_ident_head_p(cc), || ((cc >= 48) && (cc <= 57)))
}

/// Tail-recursively verify all remaining bytes in a C identifier satisfy [A-Za-z0-9_].
pub fn xac_c_ident_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(&(xac_c_ident_body_p(al_at(s, i)))) {
        xac_c_ident_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Return true iff s matches the strict ASCII C identifier grammar ^[A-Za-z_][A-Za-z0-9_]*$.
pub fn xac_c_ident_p(s: String) -> bool {
    let n = s.len();
    if (n > 0) {
        (if al_truthy(&(xac_c_ident_head_p(al_at(s, 0)))) { xac_c_ident_loop(s, 1, n) } else { None })
    } else {
        None
    }
}

/// Consume and validate --lib-prefix <ident> against ^[A-Za-z_][A-Za-z0-9_]*$.
pub fn xac_take_lib_prefix(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --lib-prefix")
    } else {
        let pfx = head(rest);
        if al_truthy(&(xac_c_ident_p(pfx))) {
            xac_parse_args_loop(tail(rest), map_put(opts, "lib-prefix", pfx))
        } else {
            cons(None, concat("invalid --lib-prefix value: ", pfx, " (must match ^[A-Za-z_][A-Za-z0-9_]*$)"))
        }
    }
}

/// Split a dot-separated Apple version string into raw component strings without empty-segment loss.
pub fn xac_split_dots_loop(s: String, i: i64, n: i64, start: i64, acc: XacStrList) -> XacStrList {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xac_split_dots_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xac_split_dots_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Parse a numeric Apple version component and check that it lies within [0, maxv].
pub fn xac_apple_ver_part_ok_p(part: String, maxv: i64) -> bool {
    let v = xac_parse_uint(part);
    ((!v.is_none()) && ((v >= 0) && (v <= maxv)))
}

/// Validate an Apple version string major.minor[.patch] against Mach-O LC_BUILD_VERSION ranges.
pub fn xac_valid_apple_ver_p(s: String) -> bool {
    if ((s.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(s)))) {
        None
    } else {
        let parts = xac_split_dots_loop(s, 0, s.len(), 0, None);
        let cnt = parts.len();
        if (cnt == 2) {
            if al_truthy(&(xac_apple_ver_part_ok_p(nth(0, parts), 65535))) {
                xac_apple_ver_part_ok_p(nth(1, parts), 255)
            } else {
                None
            }
        } else if (cnt == 3) {
            if al_truthy(&(xac_apple_ver_part_ok_p(nth(0, parts), 65535))) {
                if al_truthy(&(xac_apple_ver_part_ok_p(nth(1, parts), 255))) {
                    xac_apple_ver_part_ok_p(nth(2, parts), 255)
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

/// Consume and validate --minos or --sdk-version as major.minor[.patch].
pub fn xac_take_apple_ver(flag: String, rest: XacStrList, opts: XacOpts, key: String) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag, " (expected major.minor[.patch])"))
    } else {
        let ver = head(rest);
        if al_truthy(&(xac_valid_apple_ver_p(ver))) {
            xac_parse_args_loop(tail(rest), map_put(opts, key, ver))
        } else {
            cons(None, concat("invalid ", flag, " value: ", ver, " (expected numeric major.minor[.patch])"))
        }
    }
}

/// Consume and validate repeatable --link-lib / --link-dir arguments, rejecting empty, control-char, or leading-dash values.
pub fn xac_take_link_arg(flag: String, rest: XacStrList, opts: XacOpts, key: String) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        let val = head(rest);
        if ((val.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(val)))) {
            cons(None, concat("invalid ", flag, " value (empty or contains control characters)"))
        } else if (al_at(val, 0) == 45) {
            cons(None, concat("invalid ", flag, " value: ", val, " (leading '-' is forbidden)"))
        } else {
            let prev = al_map_get_or(opts, key, None);
            xac_parse_args_loop(tail(rest), map_put(opts, key, cons(val, prev)))
        }
    }
}

/// Validate a --render target language alias (py, js, ts, rust, go, erl, cpp/c++/cxx, compact/alien).
pub fn xac_valid_render_lang_p(raw: String) -> bool {
    let low = string_downcase(raw);
    (
        (low == "py") ||
        (
            (low == "python") ||
            (
                (low == "js") ||
                (
                    (low == "javascript") ||
                    (
                        (low == "ts") ||
                        (
                            (low == "typescript") ||
                            (
                                (low == "rust") ||
                                (
                                    (low == "rs") ||
                                    (
                                        (low == "go") ||
                                        (
                                            (low == "golang") ||
                                            (
                                                (low == "erl") ||
                                                (
                                                    (low == "erlang") ||
                                                    (
                                                        (low == "cpp") ||
                                                        ((low == "c++") || ((low == "cxx") || ((low == "compact") || (low == "alien"))))
                                                    )
                                                )
                                            )
                                        )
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

/// Consume and validate the --render language option.
pub fn xac_take_render(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --render (expected py, js, ts, rust, go, erl, cpp, or compact)")
    } else {
        let lang = head(rest);
        if al_truthy(&(xac_valid_render_lang_p(lang))) {
            xac_parse_args_loop(tail(rest), map_put(opts, "render", lang))
        } else {
            cons(
                None,
                concat("invalid --render value: ", lang, " (expected py, js, ts, rust, go, erl, cpp, or compact)")
            )
        }
    }
}

/// Normalize a --setup-git-diff language alias to its canonical short name (py, js, ts, rust, go, erl).
pub fn xac_normalize_git_diff_lang(raw: String) -> Val {
    let low = string_downcase(raw);
    if ((low == "py") || (low == "python")) {
        "py"
    } else if ((low == "js") || (low == "javascript")) {
        "js"
    } else if ((low == "ts") || (low == "typescript")) {
        "ts"
    } else if ((low == "rust") || (low == "rs")) {
        "rust"
    } else if ((low == "go") || (low == "golang")) {
        "go"
    } else if ((low == "erl") || (low == "erlang")) {
        "erl"
    } else {
        None
    }
}

/// Consume and validate the --setup-git-diff language option.
pub fn xac_take_git_diff(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --setup-git-diff (expected py, js, ts, rust, go, or erl)")
    } else {
        let raw = head(rest);
        let norm = xac_normalize_git_diff_lang(raw);
        if norm.is_none() {
            cons(
                None,
                concat("invalid --setup-git-diff value: ", raw, " (expected py, js, ts, rust, go, or erl)")
            )
        } else {
            xac_parse_args_loop(tail(rest), map_put(opts, "setup-git-diff", norm))
        }
    }
}

/// Check whether a single capability token is one of the 10 supported static capability names.
pub fn xac_caps_flag_name_ok_p(s: String) -> bool {
    (
        (s == "io") ||
        (
            (s == "fs-ro") ||
            (
                (s == "fs-rw") ||
                (
                    (s == "fs") ||
                    (
                        (s == "net") ||
                        ((s == "exec") || ((s == "actors") || ((s == "jit") || ((s == "try") || (s == "ffi")))))
                    )
                )
            )
        )
    )
}

/// Validate each comma-separated capability name in a --caps list.
pub fn xac_caps_parts_valid_loop(s: String, n: i64, start: i64, i: i64) -> bool {
    if (i >= n) {
        xac_caps_flag_name_ok_p((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_at(s, i) == 44) {
        if al_truthy(&(xac_caps_flag_name_ok_p((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))) {
            xac_caps_parts_valid_loop(s, n, al_wrap((i + 1)), al_wrap((i + 1)))
        } else {
            None
        }
    } else {
        xac_caps_parts_valid_loop(s, n, start, al_wrap((i + 1)))
    }
}

/// "none" / "all" / "*" / "" stand alone; otherwise every comma-separated name must be a known capability.
pub fn xac_caps_valid_p(s: String) -> bool {
    if (s == "") {
        true
    } else {
        if (s == "none") {
            true
        } else {
            if (s == "all") {
                true
            } else {
                (if (s == "*") { true } else { xac_caps_parts_valid_loop(s, s.len(), 0, 0) })
            }
        }
    }
}

/// Consume, lowercase, and validate the --caps static capability specification.
pub fn xac_take_caps(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if rest.is_none() {
        cons(None, "missing value for --caps")
    } else {
        let v = string_downcase(head(rest));
        if al_truthy(&(xac_caps_valid_p(v))) {
            xac_parse_args_loop(tail(rest), map_put(opts, "caps", v))
        } else {
            cons(
                None,
                concat("invalid --caps value: ", head(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi)")
            )
        }
    }
}

/// Consume the --assemble flag and its optional directory argument (defaulting to '.').
pub fn xac_take_assemble(rest: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if ((!rest.is_none()) && (!al_truthy(&(xac_starts_with_dash(head(rest)))))) {
        xac_parse_args_loop(tail(rest), map_put(opts, "assemble", head(rest)))
    } else {
        xac_parse_args_loop(rest, map_put(opts, "assemble", "."))
    }
}

/// Parse all CLI argv tokens into a HAMT options map, rejecting unknown flags and post-'--' args.
pub fn xac_parse_args_loop(args: XacStrList, opts: XacOpts) -> XacResult<Val> {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xac_parse_args_loop(rest, map_put(opts, "help", true))
        } else if (a == "--assemble") {
            xac_take_assemble(rest, opts)
        } else if (a == "--file") {
            xac_take_str(a, rest, opts, "file")
        } else if (a == "--aln-manifest") {
            xac_take_str(a, rest, opts, "manifest")
        } else if (a == "--jit-aln") {
            xac_take_str(a, rest, opts, "jit-aln")
        } else if (a == "--no-macro-cache") {
            xac_parse_args_loop(rest, map_put(opts, "no-macro-cache", true))
        } else if (a == "--reader-self-test") {
            xac_parse_args_loop(rest, map_put(opts, "reader-self-test", true))
        } else if (a == "--sandbox") {
            xac_parse_args_loop(rest, map_put(opts, "sandbox", true))
        } else if (a == "--safe-jit") {
            xac_parse_args_loop(rest, map_put(opts, "safe-jit", true))
        } else if (a == "--timeout-ms") {
            xac_take_uint(a, rest, opts, "timeout-ms")
        } else if (a == "--compile-daemon") {
            xac_parse_args_loop(rest, map_put(opts, "compile-daemon", true))
        } else if (a == "--daemon-input") {
            xac_take_str(a, rest, opts, "daemon-input")
        } else if (a == "--daemon-start") {
            xac_parse_args_loop(rest, map_put(opts, "daemon-start", true))
        } else if (a == "--daemon-stop") {
            xac_parse_args_loop(rest, map_put(opts, "daemon-stop", true))
        } else if (a == "--daemon-status") {
            xac_parse_args_loop(rest, map_put(opts, "daemon-status", true))
        } else if (a == "--daemon-dir") {
            xac_take_str(a, rest, opts, "daemon-dir")
        } else if (a == "--fast") {
            xac_parse_args_loop(rest, map_put(opts, "fast", true))
        } else if (a == "--eval-fast") {
            xac_take_str(a, rest, opts, "eval-fast")
        } else if (a == "--max-bytes") {
            xac_take_uint(a, rest, opts, "max-bytes")
        } else if (a == "--max-steps") {
            xac_take_uint(a, rest, opts, "max-steps")
        } else if (a == "--verify") {
            xac_parse_args_loop(rest, map_put(opts, "verify", true))
        } else if (a == "--verify-native") {
            xac_parse_args_loop(rest, map_put(opts, "verify-native", true))
        } else if ((a == "--expand-macros") || (a == "--macroexpand")) {
            xac_parse_args_loop(rest, map_put(opts, "expand-macros", true))
        } else if (a == "--emit-air") {
            xac_parse_args_loop(rest, map_put(opts, "emit-air", true))
        } else if (a == "--emit-air-l") {
            xac_parse_args_loop(rest, map_put(opts, "emit-air-l", true))
        } else if (a == "--native") {
            xac_parse_args_loop(rest, map_put(opts, "native", true))
        } else if (a == "--verify-bin") {
            xac_take_str(a, rest, opts, "verify-bin")
        } else if (a == "--trace") {
            xac_take_str(a, rest, opts, "trace")
        } else if (a == "--json") {
            xac_parse_args_loop(rest, map_put(opts, "json", true))
        } else if (a == "--setup-git-diff") {
            xac_take_git_diff(rest, opts)
        } else if (a == "--dry-run") {
            xac_parse_args_loop(rest, map_put(opts, "dry-run", true))
        } else if (a == "--check-contracts") {
            xac_parse_args_loop(rest, map_put(opts, "check-contracts", true))
        } else if (a == "--no-typecheck") {
            xac_parse_args_loop(rest, map_put(opts, "no-typecheck", true))
        } else if (a == "--strict-types") {
            xac_parse_args_loop(rest, map_put(opts, "strict-types", true))
        } else if (a == "--caps") {
            xac_take_caps(rest, opts)
        } else if (a == "--acr") {
            xac_parse_args_loop(rest, map_put(map_put(opts, "acr", true), "runtime-set", true))
        } else if (a == "--runtime") {
            xac_take_runtime(rest, opts)
        } else if al_truthy(&(xac_starts_with_p(a, "--runtime="))) {
            xac_set_runtime((&a[10..a.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), rest, opts)
        } else if (a == "--acr-coop") {
            xac_parse_args_loop(rest, map_put(opts, "acr-coop", true))
        } else if (a == "--acr-rt-qos") {
            xac_parse_args_loop(rest, map_put(opts, "acr-rt-qos", true))
        } else if (a == "--acr-workers") {
            xac_take_acr_workers(rest, opts)
        } else if al_truthy(&(xac_starts_with_p(a, "--acr-workers="))) {
            xac_set_acr_workers((&a[14..a.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), rest, opts)
        } else if (a == "--no-actor-fastpath") {
            xac_parse_args_loop(rest, map_put(opts, "no-actor-fastpath", true))
        } else if (a == "--target") {
            xac_take_target(rest, opts)
        } else if (a == "--a64-lse") {
            xac_parse_args_loop(rest, map_put(opts, "a64-lse", true))
        } else if ((a == "--bin") || (a == "--out-elf")) {
            xac_take_str(a, rest, opts, "bin")
        } else if (a == "--out-obj") {
            xac_take_str(a, rest, opts, "out-obj")
        } else if (a == "--lib") {
            xac_parse_args_loop(rest, map_put(opts, "lib", true))
        } else if (a == "--lib-prefix") {
            xac_take_lib_prefix(rest, opts)
        } else if (a == "--emit-header") {
            xac_take_str(a, rest, opts, "emit-header")
        } else if (a == "--emit-modulemap") {
            xac_take_str(a, rest, opts, "emit-modulemap")
        } else if (a == "--android-api") {
            xac_take_android_api(rest, opts)
        } else if (a == "--minos") {
            xac_take_apple_ver(a, rest, opts, "minos")
        } else if (a == "--sdk-version") {
            xac_take_apple_ver(a, rest, opts, "sdk-version")
        } else if (a == "--link-exe") {
            xac_take_str(a, rest, opts, "link-exe")
        } else if (a == "--link-shared") {
            xac_take_str(a, rest, opts, "link-shared")
        } else if (a == "--link-staticlib") {
            xac_take_str(a, rest, opts, "link-staticlib")
        } else if (a == "--link-lib") {
            xac_take_link_arg(a, rest, opts, "link-libs-rev")
        } else if (a == "--link-dir") {
            xac_take_link_arg(a, rest, opts, "link-dirs-rev")
        } else if ((a == "--native-compiler") || (a == "--compiler")) {
            xac_take_str(a, rest, opts, "compiler")
        } else if (a == "--xao-cache") {
            xac_take_str(a, rest, opts, "xao-cache")
        } else if (a == "--auto-xao") {
            xac_parse_args_loop(rest, map_put(opts, "auto-xao", true))
        } else if (a == "--lib-dir") {
            xac_take_str(a, rest, opts, "lib-dir")
        } else if (a == "--xao-linker") {
            xac_take_str(a, rest, opts, "xao-linker")
        } else if (a == "--workers") {
            xac_take_uint(a, rest, opts, "workers")
        } else if ((a == "--run") || (a == "--call")) {
            xac_take_str(a, rest, opts, "run")
        } else if (a == "--args") {
            xac_take_str(a, rest, opts, "args")
        } else if (a == "--file-arg") {
            xac_take_str(a, rest, opts, "file-arg")
        } else if (a == "--aln-file-arg") {
            xac_take_str(a, rest, opts, "aln-file-arg")
        } else if (a == "--raw") {
            xac_parse_args_loop(rest, map_put(opts, "raw", true))
        } else if (a == "--format-program") {
            xac_parse_args_loop(rest, map_put(opts, "format-program", true))
        } else if (a == "--bench") {
            xac_take_uint(a, rest, opts, "bench")
        } else if (a == "--gc-stats") {
            xac_parse_args_loop(rest, map_put(opts, "gc-stats", true))
        } else if (a == "--gc-size") {
            xac_take_gc_size(a, rest, opts)
        } else if (a == "--opt") {
            xac_parse_args_loop(rest, map_put(opts, "opt", true))
        } else if (a == "--opt-laws") {
            xac_take_str(a, rest, opts, "opt-laws")
        } else if (a == "--opt-stats") {
            xac_parse_args_loop(rest, map_put(opts, "opt-stats", true))
        } else if (a == "--opt-bin") {
            xac_take_str(a, rest, opts, "opt-bin")
        } else if (a == "--lean") {
            xac_parse_args_loop(rest, map_put(opts, "lean", true))
        } else if ((a == "--lean-out") || (a == "--out")) {
            xac_take_str(a, rest, map_put(opts, "lean-out-flag", a), "lean-out")
        } else if ((a == "--lean-module") || (a == "--module")) {
            xac_take_str(a, rest, opts, "lean-module")
        } else if (a == "--lean-bin") {
            xac_take_str(a, rest, opts, "lean-bin")
        } else if (a == "--render") {
            xac_take_render(rest, opts)
        } else if (a == "--render-bin") {
            xac_take_str(a, rest, opts, "render-bin")
        } else if (a == "--annotate") {
            xac_parse_args_loop(rest, map_put(opts, "annotate", true))
        } else if (a == "--render-out") {
            xac_take_str(a, rest, map_put(opts, "lean-out-flag", a), "lean-out")
        } else if (a == "--fmt") {
            xac_parse_args_loop(rest, map_put(opts, "fmt", true))
        } else if ((a == "--fmt-in-place") || (a == "-i")) {
            xac_parse_args_loop(rest, map_put(map_put(opts, "fmt", true), "fmt-in-place", true))
        } else if (a == "--fmt-check") {
            xac_parse_args_loop(rest, map_put(map_put(opts, "fmt", true), "fmt-check", true))
        } else if (a == "--fmt-bin") {
            xac_take_str(a, rest, opts, "fmt-bin")
        } else if (a == "--no-letstar") {
            xac_parse_args_loop(rest, map_put(opts, "no-letstar", true))
        } else if (a == "--no-thread") {
            xac_parse_args_loop(rest, map_put(opts, "no-thread", true))
        } else if (a == "--no-cond") {
            xac_parse_args_loop(rest, map_put(opts, "no-cond", true))
        } else if (a == "--no-and") {
            xac_parse_args_loop(rest, map_put(opts, "no-and", true))
        } else if (a == "--stats") {
            xac_parse_args_loop(rest, map_put(opts, "stats", true))
        } else if (a == "--shake") {
            xac_parse_args_loop(rest, map_put(map_put(opts, "shake", true), "no-shake", None))
        } else if (a == "--no-shake") {
            xac_parse_args_loop(rest, map_put(map_put(opts, "shake", None), "no-shake", true))
        } else if ((a == "-O2") || (a == "--O2")) {
            xac_parse_args_loop(rest, map_put(opts, "o2", true))
        } else if ((a == "-O1") || (a == "--O1")) {
            xac_parse_args_loop(rest, map_put(map_put(opts, "o2", None), "o1-set", true))
        } else if (a == "--profile") {
            xac_parse_args_loop(rest, map_put(opts, "profile", true))
        } else if (a == "--profile-json") {
            xac_parse_args_loop(rest, map_put(map_put(opts, "profile", true), "profile-json", true))
        } else if (a == "--") {
            if rest.is_none() {
                cons(true, opts)
            } else {
                cons(
                    None,
                    concat("arguments after -- are not supported (they would be silently ignored): ", head(rest), " (use --args for function arguments)")
                )
            }
        } else {
            cons(None, concat("unknown argument: ", a))
        }
    }
}

/// Return true when a numeric option string parses to a strictly positive integer.
pub fn xac_pos_uint_str(s: Val) -> bool {
    if s.is_none() {
        None
    } else {
        let v = xac_parse_uint(s);
        ((!v.is_none()) && (v > 0))
    }
}

/// Prepend a flag/value pair onto a reversed argv accumulator when val is non-nil.
pub fn xac_push_opt_kv(rev: XacStrList, flag: String, val: Val) -> XacStrList {
    if val.is_none() {
        rev
    } else {
        cons(val, cons(flag, rev))
    }
}

/// Prepend a boolean flag onto a reversed argv accumulator when enabled.
pub fn xac_push_opt_flag(rev: XacStrList, flag: String, on: Val) -> XacStrList {
    if on.is_none() {
        rev
    } else {
        cons(flag, rev)
    }
}

/// Append execution-time flags (--args, --file-arg, --bench, GC, profiling) to a compiled binary command.
pub fn xac_append_run_flags(base_cmd: XacStrList, opts: XacOpts) -> XacStrList {
    let r0 = reverse(base_cmd);
    let r1 = xac_push_opt_kv(r0, "--args", opts.get("args"));
    let r2 = xac_push_opt_kv(r1, "--file-arg", opts.get("file-arg"));
    let r3 = xac_push_opt_kv(r2, "--aln-file-arg", opts.get("aln-file-arg"));
    let r4 = xac_push_opt_flag(r3, "--raw", opts.get("raw"));
    let r5 = xac_push_opt_flag(r4, "--format-program", opts.get("format-program"));
    let bench_s = opts.get("bench");
    let r6 = if al_truthy(&(xac_pos_uint_str(bench_s))) {
        xac_push_opt_kv(r5, "--bench", bench_s)
    } else {
        r5
    };
    let r7 = xac_push_opt_flag(r6, "--gc-stats", opts.get("gc-stats"));
    let gcsz_s = opts.get("gc-size");
    let r8 = if al_truthy(&(xac_pos_uint_str(gcsz_s))) {
        xac_push_opt_kv(r7, "--gc-size", gcsz_s)
    } else {
        r7
    };
    let r9 = (if al_truthy(&(opts.get("profile-json"))) { xac_push_opt_flag(r8, "--profile-json", true) } else { (if al_truthy(&(opts.get("profile"))) { xac_push_opt_flag(r8, "--profile", true) } else { r8 }) });
    reverse(r9)
}

/// Return the compiler module names in Makefile COMPILER_MODULES order for --assemble.
pub fn xac_compiler_modules() -> XacStrList {
    vec![
        "xa_ir_asm.aln",
        "xa_ir_asm_enc.aln",
        "xa_obj_elf.aln",
        "xa_obj_macho.aln",
        "xa_obj_coff.aln",
        "xa_obj_wasm.aln",
        "xa_stdlib.aln",
        "xa_stdlib_embed.aln",
        "xa_air.aln",
        "xa_air_fmt.aln",
        "xa_air_verify.aln",
        "xa_air_selftest.aln",
        "xa_air_lower.aln",
        "xa_ffi_abi.aln",
        "xa_air_rt.aln",
        "xa_air_rt_expand.aln",
        "xa_air_rt_core.aln",
        "xa_air_rt_core_str.aln",
        "xa_air_rt_link.aln",
        "xa_air_rt_pal.aln",
        "xa_air_rt_pal_ffi.aln",
        "xa_air_rt_pal_lib.aln",
        "xa_air_rt_pal_win.aln",
        "xa_air_rt_w1_num.aln",
        "xa_air_rt_w1_num_big.aln",
        "xa_air_rt_w1_data.aln",
        "xa_air_rt_w1_data_hamt_a.aln",
        "xa_air_rt_w1_data_hamt_b.aln",
        "xa_air_rt_w1_data_str.aln",
        "xa_air_rt_w1_data_pvec.aln",
        "xa_air_rt_w1_data_bytes.aln",
        "xa_air_rt_w1_data_poly.aln",
        "xa_air_rt_w1_sys.aln",
        "xa_air_rt_w1_fd.aln",
        "xa_air_rt_w2_sb.aln",
        "xa_air_rt_w2_sb_iso.aln",
        "xa_air_rt_w2_par.aln",
        "xa_air_rt_w2_par_lock.aln",
        "xa_air_rt_w2_par_pool.aln",
        "xa_air_rt_w2_par_tcp.aln",
        "xa_air_rt_x64_tmpl.aln",
        "xa_air_rt_x64_tmpl_core.aln",
        "xa_air_rt_x64_tmpl_num.aln",
        "xa_air_rt_x64_tmpl_data.aln",
        "xa_air_rt_x64_tmpl_sys.aln",
        "xa_air_rt_x64_tmpl_sb.aln",
        "xa_air_rt_x64_tmpl_par.aln",
        "xa_air_rt_x64_tmpl_pal.aln",
        "xa_air_opt.aln",
        "xa_air_opt_airh.aln",
        "xa_air_opt_airl_a.aln",
        "xa_air_opt_airl_b.aln",
        "xa_air_opt_selftest.aln",
        "xa_air_ra.aln",
        "xa_air_ra_live.aln",
        "xa_air_ra_alloc.aln",
        "xa_air_ra_emit.aln",
        "xa_be_x64.aln",
        "xa_be_a64.aln",
        "xa_be_a64_asm_a.aln",
        "xa_be_a64_asm_b.aln",
        "xa_be_a64_elf.aln",
        "xa_be_a64_abi.aln",
        "xa_be_a64_isel_a.aln",
        "xa_be_a64_isel_b.aln",
        "xa_be_a64_term.aln",
        "xa_be_a64_api_a.aln",
        "xa_be_a64_api_b.aln",
        "xa_be_a64_prog_a.aln",
        "xa_be_a64_prog_b.aln",
        "xa_be_a64_selftest_a.aln",
        "xa_be_a64_selftest_b.aln",
        "xa_be_wasm.aln",
        "xa_be_wasm_isel.aln",
        "xa_comp_mac.aln",
        "xa_comp_traits.aln",
        "xa_comp_types.aln",
        "xa_comp_o2.aln",
        "xa_comp_o2_rewrite.aln",
        "xa_comp_o2_fbip.aln",
        "xa_comp_o2_noalloc.aln",
        "xa_comp_caps.aln",
        "xa_comp_mod.aln",
        "xa_comp_modscope.aln",
        "xa_acr_driver.aln",
        "xa_acr_x64_switch.aln",
        "xa_acr_a64_switch.aln",
        "xa_acr_links.aln",
        "xa_acr_runtime.aln",
        "xa_acr_runtime_core.aln",
        "xa_acr_runtime_sched.aln",
        "xa_acr_dirty_io.aln",
        "xa_acr_dirty_io_pool.aln",
        "xa_acr_reactor.aln",
        "xa_acr_par.aln",
        "xa_acr_pass.aln",
        "xa_acr_compile.aln",
        "xa_acr_compile_a64.aln"
    ]
}

/// Read all compiler module files in order, inserting newline separators and verifying each exists.
// !caps: (!fs-ro !try)
pub fn xac_read_modules_loop(dir: String, mods: XacStrList, first: bool, acc_rev: XacStrList) -> XacResult<Val> {
    if mods.is_none() {
        cons(true, reverse(acc_rev))
    } else {
        let mfile = head(mods);
        let mpath = xac_path_join(dir, mfile);
        if (!al_truthy(&(xac_regular_file_p(mpath)))) {
            cons(None, concat("missing compiler module: ", mpath))
        } else {
            let txt = read_file(mpath);
            let acc1 = (if al_truthy(&(first)) { acc_rev } else { cons("\n", acc_rev) });
            let acc2 = cons(txt, acc1);
            let rem = tail(mods);
            if rem.is_none() {
                let n = txt.len();
                let acc3 = (if ((n > 0) && (al_at(txt, -1) == 10)) { acc2 } else { cons("\n", acc2) });
                cons(true, reverse(acc3))
            } else {
                xac_read_modules_loop(dir, rem, None, acc2)
            }
        }
    }
}

/// Concatenate modular compiler sources and atomically publish xa_compiler_all.aln via temp-file rename.
// !caps: (!io !fs !exec !try)
pub fn xac_do_assemble(dir: String, opts: XacOpts, emit_ok: bool, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "assemble", e, 1, t0)), (parts(xac_read_modules_loop(dir, xac_compiler_modules(), true, None)))(), {
        let prog = bytes_concat(parts);
        let out_path = xac_path_join(dir, "xa_compiler_all.aln");
        let script = concat("set -eu; PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "t=$(mktemp -- \"$1/.xa_compiler_all.XXXXXXXX\"); ", "trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; chmod -- 644 \"$t\"; ", "mv_t \"$t\" \"$2\"");
        let run = sys_exec(vec!["/bin/sh", "-c", script, "_", dir, out_path], prog);
        if (!(head(run) == 0)) {
            xac_err_opts(opts, "assemble", "failed to publish assembled compiler source", 1, t0)
        } else {
            if al_truthy(&(emit_ok)) {
                let t1 = sys_time_ns();
                let ms = xac_format_ms((t1 - t0));
                if al_truthy(&(opts.get("json"))) {
                    print(
                        bytes_concat(
                            vec![
                                "{\"ok\":true,\"stage\":\"assemble\",\"out\":",
                                xac_json_str(out_path),
                                ",\"bytes\":",
                                prog.len().to_string(),
                                ",\"ms\":",
                                ms,
                                "}"
                            ]
                        )
                    );
                } else {
                    print(concat("Assembled ", xac_compiler_modules().len().to_string(), " modules -> ", out_path, " (", prog.len().to_string(), " B) in ", ms, " ms"));
                }
            }
            0
        }
    })
}

/// Resolve and ownership/mode-verify (0700, non-symlink) the background compile daemon directory.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_daemon_dir(opts: XacOpts, create_p: bool) -> XacResult<String> {
    let d = opts.get("daemon-dir");
    let xdg = (if d.is_none() { xac_getenv("XDG_RUNTIME_DIR") } else { None });
    let xdg_ne = ((!xdg.is_none()) && (xdg.len() > 0));
    if ((!d.is_none()) && ((d.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(d))))) {
        cons(None, "invalid --daemon-dir path")
    } else if ((!d.is_none()) && (!xac_path_symlink_hit(d).is_none())) {
        cons(
            None,
            concat("Security error: refusing symlinked --daemon-dir path: ", xac_path_symlink_hit(d))
        )
    } else if (al_truthy(&(xdg_ne)) && al_truthy(&(xac_has_bad_path_ctrl_p(xdg)))) {
        cons(None, "invalid XDG_RUNTIME_DIR path")
    } else if (al_truthy(&(xdg_ne)) && (!xac_path_symlink_hit(xdg).is_none())) {
        cons(
            None,
            concat("Security error: refusing symlinked daemon runtime directory: ", xac_path_symlink_hit(xdg))
        )
    } else {
        let sh_pfx = concat(xac_sh_portable_fns(), "chk_pfx() { p=\"$1\"; ", "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; ", "while [ \"${#d}\" -gt 1 ]; do case \"$d\" in */) d=\"${d%/}\";; *) break;; esac; done; ", "chk_pfx \"$d\" || exit 1; ");
        let sh_def = "PATH=/usr/bin:/bin; d=\"${XDG_RUNTIME_DIR:-/tmp}/alien_daemon_$(id -u)\"";
        let sh_chk = if al_truthy(&(create_p)) {
            concat(sh_pfx, "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; [ \"$ow\" = \"$me\" ] || exit 1; else (umask 077 && mkdir -p -- \"$d\") || exit 1; chk_pfx \"$d\" || exit 1; [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; fi; cm_d 0700 \"$d\" || exit 1; [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$(id -u):700\" ] || exit 1; printf %s \"$d\"")
        } else {
            concat(sh_pfx, "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; fi; printf %s \"$d\"")
        };
        let ex = if d.is_none() {
            sys_exec(vec!["/bin/sh", "-c", concat(sh_def, "; ", sh_chk)], "")
        } else {
            sys_exec(
                vec![
                    "/bin/sh",
                    "-c",
                    concat("PATH=/usr/bin:/bin; d=\"$1\"; [ -n \"$d\" ] || exit 1; ", sh_chk),
                    "_",
                    d
                ],
                ""
            )
        };
        let rc = nth(0, ex);
        let out = nth(1, ex);
        if ((rc == 0) && (out.len() > 0)) {
            let cwd = (if al_truthy(&(xac_abs_path_p(out))) { None } else { xac_current_dir() });
            if (al_truthy(&(xac_abs_path_p(out))) || al_truthy(&(cwd))) {
                cons(true, xac_caller_path(cwd, out))
            } else {
                cons(None, "could not resolve daemon directory")
            }
        } else {
            cons(None, "untrusted or inaccessible daemon directory")
        }
    }
}

/// Classify the daemon AF_UNIX socket path as ok, missing, or untrusted based on owner and non-symlink checks.
// !caps: !exec
pub fn xac_check_daemon_sock(ddir: String, sock: String) -> String {
    let sh_cmd = concat("PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "if [ -e \"$2\" ] || [ -L \"$2\" ]; then [ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -S \"$2\" ] && [ ! -L \"$2\" ] || exit 2; me=$(id -u); owners=$(st '%u' -- \"$1\" \"$2\" 2>/dev/null) || exit 2; [ \"$owners\" = \"$me\n$me\" ] || exit 2; exit 0; fi; exit 1");
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", ddir, sock], "");
    let rc = nth(0, ex);
    if (rc == 0) {
        "ok"
    } else if (rc == 1) {
        "missing"
    } else {
        "untrusted"
    }
}

/// Resolve the client endpoint without a shell, keeping the managed start/stop path separate.
// local
// !caps: (!fs-ro !exec !try)
fn xac_daemon_client_dir(opts: XacOpts, uid: String) -> XacResult<String> {
    let explicit = opts.get("daemon-dir");
    let xdg = (if al_truthy(&(explicit)) { None } else { xac_getenv("XDG_RUNTIME_DIR") });
    let runtime = (if (al_truthy(&(xdg)) && (xdg.len() > 0)) { xdg } else { None });
    let raw = if al_truthy(&(explicit)) {
        explicit
    } else {
        xac_path_join((if al_truthy(&(runtime)) { runtime } else { "/tmp" }), concat("alien_daemon_", uid))
    };
    if (al_truthy(&(explicit)) &&
        ((explicit.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(explicit))))) {
        cons(None, "invalid --daemon-dir path")
    } else if (al_truthy(&(runtime)) && al_truthy(&(xac_has_bad_path_ctrl_p(runtime)))) {
        cons(None, "invalid XDG_RUNTIME_DIR path")
    } else {
        let xdg_link = (if al_truthy(&(runtime)) { xac_path_symlink_hit(runtime) } else { None });
        let link = (if al_truthy(&(xdg_link)) { None } else { xac_path_symlink_hit(raw) });
        let cwd = (if al_truthy(&(xac_abs_path_p(raw))) { None } else { xac_current_dir() });
        if al_truthy(&(xdg_link)) {
            cons(None, concat("Security error: refusing symlinked daemon runtime directory: ", xdg_link))
        } else if al_truthy(&(link)) {
            cons(
                None,
                if al_truthy(&(explicit)) {
                    concat("Security error: refusing symlinked --daemon-dir path: ", link)
                } else {
                    "untrusted or inaccessible daemon directory"
                }
            )
        } else if (al_truthy(&(cwd)) || al_truthy(&(xac_abs_path_p(raw)))) {
            cons(true, xac_caller_path(cwd, xac_strip_trailing_slashes(raw)))
        } else {
            cons(None, "could not resolve daemon directory")
        }
    }
}

/// Fetch ownership, socket mode and the compiler identity in one no-follow stat batch.
/// sys-lstat lacks uid/dev/ino; canonicalize only the compiler, never the endpoint entries.
// local
// !caps: (!fs-ro !exec !try)
fn xac_daemon_client_endpoint(opts: XacOpts, compiler: Val) -> XacResult<Val> {
    let uid = al_or(
        xac_proc_euid(),
        || {
            let r = sys_exec(vec!["/usr/bin/id", "-u"], "");
            if (head(r) == 0) {
                xac_trim(head(tail(r)))
            } else {
                None
            }
        }
    );
    let comp = (if al_truthy(&(compiler)) { xac_realpath(compiler) } else { None });
    if (uid.is_none() || (al_truthy(&(compiler)) && comp.is_none())) {
        cons(None, "could not determine daemon client identity")
    } else {
        xac_let_ok((dir(xac_daemon_client_dir(opts, uid)))(), {
            let sock = xac_path_join(dir, "alien.sock");
            let paths = (if al_truthy(&(comp)) { vec![dir, sock, comp] } else { vec![dir, sock] });
            let res = sys_exec(append(vec!["/usr/bin/stat", "-c", "%u:%f:%d:%i:%s:%Y", "--"], paths), "");
            let out = head(tail(res));
            let nl1 = bytes_find_byte(out, 0, 10);
            let nl2 = (if (nl1 < 0) { -1 } else { bytes_find_byte(out, al_wrap((nl1 + 1)), 10) });
            if ((nl1 < 0) || (!(al_truthy(&(string_eq_at(out, 0, concat(uid, ":41c0:"))))))) {
                cons(
                    None,
                    if xac_try_lstat(dir).is_none() {
                        "daemon not running"
                    } else {
                        "untrusted or inaccessible daemon directory"
                    }
                )
            } else if ((nl2 < 0) || (!(al_truthy(&(string_eq_at(out, al_wrap((nl1 + 1)), concat(uid, ":c180:"))))))) {
                cons(
                    None,
                    if xac_try_lstat(sock).is_none() {
                        "daemon not running"
                    } else {
                        "untrusted daemon socket ownership or symlink"
                    }
                )
            } else if (!(head(res) == 0)) {
                cons(None, "could not fingerprint compiler")
            } else if comp.is_none() {
                cons(true, cons(sock, None))
            } else {
                let owner_end = bytes_find_byte(out, al_wrap((nl2 + 1)), 58);
                let mode_end = (if (owner_end < 0) { -1 } else { bytes_find_byte(out, al_wrap((owner_end + 1)), 58) });
                let end = al_wrap((out.len() - 1));
                if ((owner_end >= 0) &&
                    (mode_end >= 0) &&
                    (al_wrap((mode_end + 1)) < end) &&
                    (al_at(out, end) == 10)) {
                    cons(
                        true,
                        cons(
                            sock,
                            (&out[al_wrap((mode_end + 1))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        )
                    )
                } else {
                    cons(None, "could not fingerprint compiler")
                }
            }
        })
    }
}

/// Read a numeric daemon PID only from a regular, non-symlink, user-owned pidfile.
// !caps: !exec
pub fn xac_read_trusted_pid(pidfile: String) -> String {
    let sh_cmd = concat("PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "[ -f \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u' \"$1\" 2>/dev/null)\" = \"$(id -u)\" ] && cat \"$1\"");
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", pidfile], "");
    let rc = nth(0, ex);
    let raw = xac_trim(nth(1, ex));
    let pv = xac_parse_uint(raw);
    if ((rc == 0) && (!pv.is_none())) {
        raw
    } else {
        "0"
    }
}

/// Invoke the native compiler's one-shot --compile-daemon mode with optional --daemon-input batch stdin.
// !caps: (!io !fs !exec !try)
pub fn xac_do_daemon(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "compile-daemon", e, 1, t0)), (compiler(xac_resolve_compiler(opts, self_dir)))(), {
        let din_path = opts.get("daemon-input");
        if ((!din_path.is_none()) && (!al_truthy(&(xac_regular_file_p(din_path))))) {
            xac_err_opts(opts, "compile-daemon", concat("daemon input file not found: ", din_path), 1, t0)
        } else {
            let in_str = (if din_path.is_none() { "" } else { read_file(din_path) });
            let r0 = vec!["--compile-daemon", compiler];
            let r1 = xac_push_opt_flag(r0, "--gc-stats", opts.get("gc-stats"));
            let gcsz_s = opts.get("gc-size");
            let r2 = if al_truthy(&(xac_pos_uint_str(gcsz_s))) {
                xac_push_opt_kv(r1, "--gc-size", gcsz_s)
            } else {
                r1
            };
            let r3 = xac_push_opt_flag(r2, "--no-typecheck", opts.get("no-typecheck"));
            let r4 = xac_push_opt_flag(r3, "--strict-types", opts.get("strict-types"));
            let cmd = reverse(r4);
            let ex = sys_exec(cmd, in_str);
            let rc = nth(0, ex);
            let out = nth(1, ex);
            let err = nth(2, ex);
            let nrc = xac_norm_rc(rc);
            if al_truthy(&(opts.get("json"))) {
                if (rc == 0) {
                    print(
                        bytes_concat(
                            vec![
                                "{\"ok\":true,\"stage\":\"compile-daemon\",\"stdout\":",
                                xac_json_str(out),
                                ",\"stderr\":",
                                xac_json_str(err),
                                ",\"rc\":0,\"ms\":",
                                xac_format_ms((sys_time_ns() - t0)),
                                "}"
                            ]
                        )
                    );
                    0
                } else {
                    xac_emit_json_err("compile-daemon", xac_pick_err_msg(out, err, "compile-daemon failed"), nrc, t0)
                }
            } else {
                xac_forward_io(out, err);
                if (din_path.is_none() && (rc == 0) && (out.len() == 0)) {
                    xac_write_stderr("Note: --compile-daemon invoked with empty stdin; pass --daemon-input <file> for batch requests.\n");
                }
                nrc
            }
        }
    })
}

/// Read the private pipe in chunks, avoiding one syscall per byte of RPC frame.
// local
// !caps: (!io !fs-ro !try)
fn xac_ux_rpc_read_request(pipe_p: bool) -> Val {
    if al_truthy(&(pipe_p)) {
        let r = xa_try(
            (|| {
                read_file("/proc/self/fd/0")
            })
        );
        if al_eq(al_at(r, 0), sym("ok")) {
            let frame = al_at(r, 1);
            let n = frame.len();
            if ((n > 0) && (n <= 65536) && (bytes_find_byte(frame, 0, 10) == al_wrap((n - 1)))) {
                frame
            } else {
                None
            }
        } else {
            None
        }
    } else {
        concat(read_line(), "\n")
    }
}

/// The watchdog covers connect, send and receive together. A full accept queue
/// can block unix-connect even before the bounded read and write operations.
// !caps: (!io !fs-ro !net !try)
pub fn xac_ux_rpc_worker(sock: String, wait_ms: i64, pipe_p: bool) -> i64 {
    let frame = xac_ux_rpc_read_request(pipe_p);
    let fd = (if al_truthy(&(frame)) { unix_connect(sock) } else { None });
    if fd.is_none() {
        2
    } else {
        let sent = unix_write_bounded(fd, frame, wait_ms);
        let reply = (if al_truthy(&(sent)) { unix_read_line_bounded(fd, 262144, wait_ms) } else { None });
        unix_close(fd);
        if reply.is_none() {
            3
        } else {
            print(reply);
            0
        }
    }
}

/// Keep the watchdog and the running executable, resolving its procfs path without a shell when possible.
// !caps: (!fs-ro !exec)
pub fn xac_ux_rpc(sock: String, req_str: String, deadline: String, wait_ms: String) -> XacResult<String> {
    if (al_truthy(&(xac_has_bad_ctrl_p(req_str))) ||
        al_truthy(&(xac_str_contains_p(req_str, "\n"))) ||
        al_truthy(&(xac_str_contains_p(req_str, "\r")))) {
        cons(None, "unsafe control character in daemon request")
    } else if (req_str.len() > 65535) {
        cons(None, "daemon request too large")
    } else {
        let self_ = sys_readlink("/proc/self");
        let ex = sys_exec(
            if (al_truthy(&(self_)) && al_truthy(&(xac_pos_uint_str(self_)))) {
                vec![
                    "/usr/bin/timeout",
                    "--kill-after=0.1s",
                    deadline,
                    concat("/proc/", self_, "/exe"),
                    "--internal-daemon-rpc",
                    sock,
                    wait_ms,
                    "pipe"
                ]
            } else {
                vec![
                    "/bin/sh",
                    "-c",
                    "exec /usr/bin/timeout --kill-after=0.1s \"$1\" \"/proc/$PPID/exe\" --internal-daemon-rpc \"$2\" \"$3\"",
                    "_",
                    deadline,
                    sock,
                    wait_ms
                ]
            },
            concat(req_str, "\n")
        );
        let rc = head(ex);
        if (rc == 0) {
            let out = head(tail(ex));
            cons(
                true,
                (&out[0..al_wrap((out.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else if (rc == 2) {
            cons(None, "daemon not running")
        } else if ((rc == 124) || (rc == 137)) {
            cons(None, "daemon RPC deadline exceeded")
        } else {
            cons(None, "daemon closed connection or timed out")
        }
    }
}

/// Send a short-timeout (0.5s) daemon control RPC such as (ping), (identity), or (quit).
// !caps: (!fs-ro !exec)
pub fn xac_ux_rpc_control(sock: String, req: String) -> XacResult<String> {
    xac_ux_rpc(sock, req, "0.5s", "500")
}

/// Fingerprint a compiler binary via stat device/inode/size/mtime to detect stale daemons.
// !caps: !exec
pub fn xac_compiler_fingerprint(compiler: String) -> Val {
    let ex = sys_exec(vec!["/usr/bin/stat", "-Lc", "%d:%i:%s:%Y", "--", compiler], "");
    let fingerprint = xac_trim(head(tail(ex)));
    if ((head(ex) == 0) && (fingerprint.len() > 0)) {
        fingerprint
    } else {
        None
    }
}

/// Compare an identity RPC reply with the selected compiler fingerprint.
pub fn xac_daemon_identity_matches_p(reply: XacResult<String>, fingerprint: String) -> bool {
    (if al_truthy(&(head(reply))) { (tail(reply) == concat("PONG ", fingerprint)) } else { None })
}

/// Confirm the selected compiler fingerprint before sending a build request.
// !caps: (!fs-ro !exec)
pub fn xac_daemon_matches_p(sock: String, fingerprint: String) -> bool {
    xac_daemon_identity_matches_p(xac_ux_rpc_control(sock, "(identity)"), fingerprint)
}

/// Poll briefly until a newly spawned compile daemon binds, listens, and reports the expected compiler identity.
// !caps: (!fs-ro !exec)
pub fn xac_wait_daemon_loop(ddir: String, sock: String, fingerprint: String, tries: i64) -> bool {
    let st = xac_check_daemon_sock(ddir, sock);
    if (st == "ok") {
        al_or(
            xac_daemon_matches_p(sock, fingerprint),
            || {
                sys_exec(vec!["/bin/sleep", "0.02"], "");
                xac_daemon_matches_p(sock, fingerprint)
            }
        )
    } else if ((st == "untrusted") || (tries <= 0)) {
        None
    } else {
        sys_exec(vec!["/bin/sleep", "0.02"], "");
        xac_wait_daemon_loop(ddir, sock, fingerprint, al_wrap((tries - 1)))
    }
}

/// Print the --daemon-start success summary in either JSON or human-readable format.
// !caps: !io
pub fn xac_emit_daemon_start_ok(opts: XacOpts, pid_val: String, sock: String, ddir: String, t0: i64) -> i64 {
    let ms = xac_format_ms((sys_time_ns() - t0));
    if al_truthy(&(opts.get("json"))) {
        print(
            bytes_concat(
                vec![
                    "{\"ok\":true,\"stage\":\"daemon-start\",\"pid\":",
                    pid_val,
                    ",\"sock\":",
                    xac_json_str(sock),
                    ",\"dir\":",
                    xac_json_str(ddir),
                    ",\"ms\":",
                    ms,
                    "}"
                ]
            )
        );
    } else {
        print(concat("Daemon started (pid=", pid_val, ", sock=", sock, ", dir=", ddir, ") in ", ms, " ms"));
    }
    0
}

/// Acquire an atomic mkdir lock directory for daemon start/stop, reaping locks stale for >= 10 seconds.
// !caps: !exec
pub fn xac_acquire_start_lock(lockdir: String, tries: i64) -> bool {
    let ex = sys_exec(vec!["/bin/mkdir", lockdir], "");
    let rc = nth(0, ex);
    if (rc == 0) {
        true
    } else if (tries <= 0) {
        let sh_stale = concat("PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "if [ -d \"$1\" ] && [ ! -L \"$1\" ]; then mt=$(st '%Y' \"$1\" 2>/dev/null || echo 0); now=$(date +%s 2>/dev/null || echo 0); if [ \"$((now - mt))\" -ge 10 ]; then rmdir \"$1\" 2>/dev/null || true; fi; fi; mkdir \"$1\" 2>/dev/null");
        let ex2 = sys_exec(vec!["/bin/sh", "-c", sh_stale, "_", lockdir], "");
        (nth(0, ex2) == 0)
    } else {
        let _ = sys_exec(vec!["/bin/sleep", "0.02"], "");
        xac_acquire_start_lock(lockdir, al_wrap((tries - 1)))
    }
}

/// Release the daemon start/stop mkdir lock directory.
// !caps: !exec
pub fn xac_release_start_lock(lockdir: String) -> Val {
    let _ = sys_exec(vec!["/bin/rmdir", lockdir], "");
    None
}

/// Compiler entry `--daemon-start` launches: the warm AIR x86-64 compile daemon.
pub fn xac_daemon_entry() -> String {
    "xa-unix-daemon-serve-air"
}

/// Start the compile daemon (`xac-daemon-entry`) detached in the background, record its PID, and await identity readiness.
// !caps: (!fs !exec)
pub fn xac_launch_daemon(ddir: String, sock: String, pidfile: String, compiler: String, fingerprint: String) -> XacResult<Val> {
    let sh_cmd = "\"$1\" --call \"$4\" --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; /bin/rm -f -- \"$3\" && printf '%s\\n' \"$pid\" > \"$3\"";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", compiler, sock, pidfile, xac_daemon_entry()], "");
    if (!(head(ex) == 0)) {
        cons(None, xac_pick_err_msg(head(tail(ex)), nth(2, ex), "failed to launch compile daemon"))
    } else if al_truthy(&(xac_wait_daemon_loop(ddir, sock, fingerprint, 40))) {
        cons(true, None)
    } else {
        cons(None, "compile daemon failed to report its compiler identity")
    }
}

/// The start lock serializes CLI writers. Recheck the socket inode before unlinking it.
// !caps: !exec
pub fn xac_daemon_socket_id(sock: String) -> Val {
    let r = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            concat("PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "st '%d:%i:%u:%f' -- \"$1\""),
            "_",
            sock
        ],
        ""
    );
    if (head(r) == 0) {
        head(tail(r))
    } else {
        None
    }
}

/// A failed unix-connect conflates several errors. Also require the trusted inode to have no
/// bound socket in the kernel table (including a daemon that has bound but not called listen).
// !caps: !exec
pub fn xac_reap_stale_daemon_sock(sock: String, socket_id: String) -> bool {
    let cmd = concat("set -eu; PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "[ -S \"$1\" ] && [ ! -L \"$1\" ] && [ -w \"$1\" ] || exit 1; ", "[ \"$(st '%u' -- \"$1\")\" = \"$(id -u)\" ] || exit 1; ", "paths=$(awk 'NR>1 && index($0,\"alien.sock\") && NF>=8 {for(i=0;i<7;i++) sub(/^[^[:space:]]+[[:space:]]+/,\"\"); print}' /proc/net/unix) || exit 1; ", "while IFS= read -r p; do case \"$p\" in ", "/*) if [ \"$p\" = \"$1\" ] || [ \"$p\" -ef \"$1\" ]; then exit 1; fi ;; ", "alien.sock|*/alien.sock) exit 1 ;; esac; done <<EOF\n$paths\nEOF\n", "[ \"$(st '%d:%i:%u:%f' -- \"$1\")\" = \"$2\" ] && [ ! -L \"$1\" ] && [ -S \"$1\" ] && rm -- \"$1\"");
    let ex = sys_exec(vec!["/bin/sh", "-c", cmd, "_", sock, xac_trim(socket_id)], "");
    (head(ex) == 0)
}

/// Under the start lock, reuse a matching daemon or replace only a confirmed stale socket.
// !caps: (!fs !exec)
pub fn xac_daemon_start_locked(ddir: String, sock: String, pidfile: String, compiler: String, fingerprint: String) -> XacResult<Val> {
    let sock_st = xac_check_daemon_sock(ddir, sock);
    if (sock_st == "untrusted") {
        cons(None, "untrusted daemon socket ownership or symlink")
    } else if (sock_st == "missing") {
        xac_launch_daemon(ddir, sock, pidfile, compiler, fingerprint)
    } else {
        let socket_id = xac_daemon_socket_id(sock);
        let reply = xac_ux_rpc_control(sock, "(identity)");
        if al_truthy(&(xac_daemon_identity_matches_p(reply, fingerprint))) {
            cons(true, None)
        } else if (head(reply).is_none() &&
            (tail(reply) == "daemon not running") &&
            al_truthy(&(socket_id)) &&
            al_truthy(&(xac_reap_stale_daemon_sock(sock, socket_id)))) {
            xac_launch_daemon(ddir, sock, pidfile, compiler, fingerprint)
        } else {
            cons(None, "daemon identity mismatch or daemon unresponsive (use --daemon-stop before retrying)")
        }
    }
}

/// Handle --daemon-start: validate AF_UNIX sun_path length, acquire start lock, launch daemon, and report status.
// !caps: (!io !fs !exec !try)
pub fn xac_do_daemon_start(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "daemon-start", e, 1, t0)), (compiler(xac_resolve_compiler(opts, self_dir)))(ddir(xac_resolve_daemon_dir(opts, true))), {
        let fingerprint = xac_compiler_fingerprint(compiler);
        let sock = xac_path_join(ddir, "alien.sock");
        let pidfile = xac_path_join(ddir, "daemon.pid");
        let lockdir = xac_path_join(ddir, "start.lock");
        if (sock.len() > 107) {
            xac_err_opts(opts, "daemon-start", concat("daemon socket path is ", sock.len().to_string(), " bytes, over the 107-byte AF_UNIX sun_path limit: ", sock, " -- pass a shorter --daemon-dir or a shorter XDG_RUNTIME_DIR"), 1, t0)
        } else if fingerprint.is_none() {
            xac_err_opts(opts, "daemon-start", "could not fingerprint compiler", 1, t0)
        } else if (!(al_truthy(&(xac_acquire_start_lock(lockdir, 100))))) {
            xac_err_opts(opts, "daemon-start", "timeout waiting for daemon start lock", 1, t0)
        } else {
            let res = xac_daemon_start_locked(ddir, sock, pidfile, compiler, fingerprint);
            xac_release_start_lock(lockdir);
            if al_truthy(&(head(res))) {
                xac_emit_daemon_start_ok(opts, xac_read_trusted_pid(pidfile), sock, ddir, t0)
            } else {
                xac_err_opts(opts, "daemon-start", tail(res), 1, t0)
            }
        }
    })
}

/// Confirm /proc/<pid>/cmdline is the managed daemon on this socket before waiting for exit or sending SIGTERM.
// !caps: !exec
pub fn xac_stop_managed_daemon(pid_str: String, sock: String) -> bool {
    let pid = xac_parse_uint(pid_str);
    if al_truthy(&(pid)) {
        if (pid > 1) {
            {
                let sh_cmd = concat("PATH=/usr/bin:/bin; ", "is_daemon() { ALIEN_DAEMON_SOCKET=\"$2\" awk 'BEGIN {RS=\"\\0\"} ", "NR==2 {a=$0} NR==3 {b=$0} NR==4 {c=$0} NR==5 {d=$0} ", "END {exit !(NR==5 && a==\"--call\" && b==\"xa-unix-daemon-serve-air\" && c==\"--arg\" && d==ENVIRON[\"ALIEN_DAEMON_SOCKET\"])}' \"/proc/$1/cmdline\" 2>/dev/null; }; ", "wait_daemon() { i=0; while is_daemon \"$1\" \"$2\"; do ", "[ \"$i\" -lt 15 ] || return 1; sleep 0.02; i=$((i+1)); done; }; ", "is_daemon \"$1\" \"$2\" || exit 1; ", "wait_daemon \"$1\" \"$2\" || { is_daemon \"$1\" \"$2\" && kill \"$1\" 2>/dev/null; wait_daemon \"$1\" \"$2\"; }");
                let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", pid_str, sock], "");
                (head(ex) == 0)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Under the start lock, send (quit), stop any managed daemon process, and unlink pidfile and socket.
// !caps: (!fs !exec)
pub fn xac_daemon_stop_locked(ddir: String, sock: String, pidfile: String) -> XacResult<Val> {
    let sock_st = xac_check_daemon_sock(ddir, sock);
    if (sock_st == "untrusted") {
        cons(None, "untrusted daemon socket ownership or symlink")
    } else {
        let pid = xac_read_trusted_pid(pidfile);
        let reply = (if (sock_st == "ok") { xac_ux_rpc_control(sock, "(quit)") } else { None });
        let managed_stopped = xac_stop_managed_daemon(pid, sock);
        if (al_truthy(&(managed_stopped)) ||
            (xac_check_daemon_sock(ddir, sock) == "missing") ||
            (al_truthy(&(reply)) && head(reply).is_none() && (tail(reply) == "daemon not running"))) {
            sys_unlink(pidfile);
            sys_unlink(sock);
            cons(true, None)
        } else {
            cons(None, "daemon did not stop before the RPC deadline")
        }
    }
}

/// Handle --daemon-stop: lock the daemon directory, shut down the managed daemon cleanly, and report result.
// !caps: (!io !fs !exec !try)
pub fn xac_do_daemon_stop(opts: XacOpts, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "daemon-stop", e, 1, t0)), (ddir(xac_resolve_daemon_dir(opts, None)))(), {
        let sock = xac_path_join(ddir, "alien.sock");
        let pidfile = xac_path_join(ddir, "daemon.pid");
        let lockdir = xac_path_join(ddir, "start.lock");
        let locked = (if al_truthy(&(xac_try_stat(ddir))) { xac_acquire_start_lock(lockdir, 100) } else { None });
        let res = (if al_truthy(&(locked)) { xac_daemon_stop_locked(ddir, sock, pidfile) } else { (if xac_try_stat(ddir).is_none() { cons(true, None) } else { cons(None, "timeout waiting for daemon start lock") }) });
        let ms = xac_format_ms((sys_time_ns() - t0));
        if al_truthy(&(locked)) {
            xac_release_start_lock(lockdir);
        }
        if head(res).is_none() {
            xac_err_opts(opts, "daemon-stop", tail(res), 1, t0)
        } else {
            if al_truthy(&(opts.get("json"))) {
                print(bytes_concat(vec!["{\"ok\":true,\"stage\":\"daemon-stop\",\"dir\":", xac_json_str(ddir), ",\"ms\":", ms, "}"]));
            } else {
                print(concat("Daemon stopped (dir=", ddir, ") in ", ms, " ms"));
            }
            0
        }
    })
}

/// Handle --daemon-status: verify socket ownership, probe (ping), and report running/stopped status.
// !caps: (!io !fs !net !exec !try)
pub fn xac_do_daemon_status(opts: XacOpts, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "daemon-status", e, 1, t0)), (ddir(xac_resolve_daemon_dir(opts, None)))(), {
        let sock = xac_path_join(ddir, "alien.sock");
        let sock_st = xac_check_daemon_sock(ddir, sock);
        if (sock_st == "untrusted") {
            xac_err_opts(opts, "daemon-status", "untrusted daemon socket ownership or symlink", 1, t0)
        } else {
            let r = (if (sock_st == "ok") { xac_ux_rpc_control(sock, "(ping)") } else { cons(None, "missing") });
            let running = (if al_truthy(&(head(r))) { (tail(r) == "PONG") } else { None });
            if al_truthy(&(opts.get("json"))) {
                print(
                    bytes_concat(
                        vec![
                            "{\"ok\":true,\"stage\":\"daemon-status\",\"running\":",
                            (if al_truthy(&(running)) { "true" } else { "false" }),
                            ",\"sock\":",
                            xac_json_str(sock),
                            ",\"dir\":",
                            xac_json_str(ddir),
                            "}"
                        ]
                    )
                );
            } else if al_truthy(&(running)) {
                print(concat("Daemon running (sock=", sock, ", dir=", ddir, ")"));
            } else {
                print(concat("Daemon stopped (dir=", ddir, ")"));
            }
            0
        }
    })
}

/// True when .gitattributes exists via lstat but is a symlink or not a regular file.
// !caps: (!fs-ro !try)
pub fn xac_gitattributes_unsafe_p() -> bool {
    let st = xac_try_lstat(".gitattributes");
    ((!st.is_none()) && (!((nth(2, st) & 61440) == 32768)))
}

/// The new content is built in a fresh O_EXCL temp file (mktemp) in the same directory and
/// rename(2)d over .gitattributes, so a symlink/hardlink swapped in at .gitattributes is
/// replaced, never written through.  Preserves the original mode; refuses a read-only file.
/// Returns the sys-exec result (rc out err); rc 0 = success.
// !caps: !exec
pub fn xac_ensure_gitattributes(attr_line: String) -> Vec<Val> {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            concat("PATH=/usr/bin:/bin; ", xac_sh_portable_fns(), "if [ -L .gitattributes ]; then exit 1; fi; if [ -e .gitattributes ] && grep -qxF -- \"$1\" .gitattributes 2>/dev/null; then exit 0; fi; if [ -e .gitattributes ] && [ ! -w .gitattributes ]; then echo \".gitattributes is not writable\" >&2; exit 1; fi; t=$(mktemp ./.gitattributes.XXXXXX) || exit 1; if [ -f .gitattributes ]; then cat .gitattributes > \"$t\" || { rm -f \"$t\"; exit 1; }; if [ -s \"$t\" ] && [ \"$(tail -c 1 \"$t\" | od -An -tx1 | tr -d ' ')\" != 0a ]; then printf '\\n' >> \"$t\"; fi; fi; printf '%s\\n' \"$1\" >> \"$t\" && { if [ -f .gitattributes ]; then cp_mode .gitattributes \"$t\"; else chmod -- 644 \"$t\"; fi; } && mv_t \"$t\" .gitattributes || { rm -f \"$t\"; exit 1; }"),
            "_",
            attr_line
        ],
        ""
    );
    ex
}

/// Check whether the current working directory is inside a Git work tree.
// !caps: !exec
pub fn xac_in_git_work_tree_p() -> bool {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; [ \"$(git rev-parse --is-inside-work-tree 2>/dev/null)\" = true ]"
        ],
        ""
    );
    (nth(0, ex) == 0)
}

/// Handle --setup-git-diff: configure diff.alien.textconv with a canonical render path and safely update .gitattributes.
// !caps: (!io !fs !exec !try)
pub fn xac_do_setup_git_diff(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "setup-git-diff", e, 1, t0)), (render_bin0(xac_resolve_render_bin(opts, self_dir)))(), {
        let render_bin = xac_realpath(render_bin0);
        let lang = opts.get("setup-git-diff");
        let textconv = concat(xac_sh_quote(render_bin), " --lang ", xac_sh_quote(lang), " --file");
        let attr_line = "*.aln diff=alien";
        let dry = (!opts.get("dry-run").is_none());
        if (render_bin.is_none() || (!al_truthy(&(xac_abs_path_p(render_bin))))) {
            xac_err_opts(opts, "setup-git-diff", concat("refusing to store a non-absolute render path in git config: ", render_bin0), 1, t0)
        } else if al_truthy(&(xac_gitattributes_unsafe_p())) {
            xac_err_opts(opts, "setup-git-diff", ".gitattributes is a symlink or not a regular file; refusing to modify it", 1, t0)
        } else if ((!al_truthy(&(dry))) && (!al_truthy(&(xac_in_git_work_tree_p())))) {
            xac_err_opts(opts, "setup-git-diff", "not inside a git work tree (run --setup-git-diff from within a git repository); nothing was written", 1, t0)
        } else if al_truthy(&(dry)) {
            let ms = xac_format_ms((sys_time_ns() - t0));
            if al_truthy(&(opts.get("json"))) {
                print(
                    bytes_concat(
                        vec![
                            "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":true,\"lang\":",
                            xac_json_str(lang),
                            ",\"config_key\":\"diff.alien.textconv\"",
                            ",\"textconv\":",
                            xac_json_str(textconv),
                            ",\"attr\":",
                            xac_json_str(attr_line),
                            ",\"ms\":",
                            ms,
                            "}"
                        ]
                    )
                );
            } else {
                print(concat("Would run: git config diff.alien.textconv \"", textconv, "\""));
                print(concat("Would ensure .gitattributes contains: ", attr_line));
            }
            0
        } else {
            let ga = xac_ensure_gitattributes(attr_line);
            if (!(nth(0, ga) == 0)) {
                xac_err_opts(opts, "setup-git-diff", xac_pick_err_msg(nth(1, ga), nth(2, ga), "failed to update .gitattributes"), 1, t0)
            } else {
                let ex = sys_exec(vec!["git", "config", "diff.alien.textconv", textconv], "");
                let rc = nth(0, ex);
                let out = nth(1, ex);
                let err = nth(2, ex);
                if (!(rc == 0)) {
                    xac_err_opts(opts, "setup-git-diff", xac_pick_err_msg(out, err, "git config diff.alien.textconv failed"), xac_norm_rc(rc), t0)
                } else {
                    let ms = xac_format_ms((sys_time_ns() - t0));
                    if al_truthy(&(opts.get("json"))) {
                        print(
                            bytes_concat(
                                vec![
                                    "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":false,\"lang\":",
                                    xac_json_str(lang),
                                    ",\"config_key\":\"diff.alien.textconv\"",
                                    ",\"textconv\":",
                                    xac_json_str(textconv),
                                    ",\"attr\":",
                                    xac_json_str(attr_line),
                                    ",\"ms\":",
                                    ms,
                                    "}"
                                ]
                            )
                        );
                    } else {
                        print(concat("Configured git diff.alien.textconv -> ", textconv));
                        print(concat("Ensured .gitattributes contains: ", attr_line));
                    }
                    0
                }
            }
        }
    })
}

/// Reject --caps and --check-contracts when invoked in a mode that does not enforce them.
pub fn xac_unsupported_sec_flags_err(opts: XacOpts, mode: String) -> Val {
    if (!opts.get("caps").is_none()) {
        concat(mode, " does not support --caps")
    } else if al_truthy(&(opts.get("check-contracts"))) {
        concat(mode, " does not support --check-contracts")
    } else {
        None
    }
}

/// Reject compiler flags (--caps, --check-contracts, --no-typecheck, -O2, --shake, --profile, --trace) unsupported by
/// XAO linker mode (AIR XAO7 objects for x86-64 or aarch64-linux).
pub fn xac_unsupported_xao_flags_err(opts: XacOpts, mode: String) -> Val {
    let sec_err = xac_unsupported_sec_flags_err(opts, mode);
    if (!sec_err.is_none()) {
        sec_err
    } else if al_truthy(&(opts.get("no-typecheck"))) {
        concat(mode, " does not support --no-typecheck")
    } else if al_truthy(&(opts.get("strict-types"))) {
        concat(mode, " does not support --strict-types")
    } else if al_truthy(&(opts.get("o2"))) {
        concat(mode, " does not support -O2")
    } else if al_truthy(&(opts.get("shake"))) {
        concat(mode, " does not support --shake")
    } else if al_truthy(&(opts.get("profile"))) {
        concat(mode, " does not support --profile / --profile-json")
    } else if (!opts.get("trace").is_none()) {
        concat(mode, " does not support --trace")
    } else {
        None
    }
}

/// Build the Alien expression that unpacks validated --args and appends optional --file-arg/--aln-file-arg values.
pub fn xac_sjit_args_expr(farg_snap: Val, has_lfarg: bool) -> String {
    let e0 = "(if (and (pairp raw-args) (null (cdr raw-args)) (let ((a0 (car raw-args))) (or (null a0) (and (pairp a0) (xac-proper-list-p a0))))) (car raw-args) (error \"invalid --args: expected single proper list\"))";
    let e1 = if farg_snap.is_none() {
        e0
    } else {
        concat("(append ", e0, " (list (read-file ", xac_lisp_str(farg_snap), ")))")
    };
    let e2 = (if has_lfarg.is_none() { e1 } else { concat("(append ", e1, " (list lfval))") });
    e2
}

/// Generate the temporary Alien driver module invoking xa-jit-sandbox or xa-jit-sandbox-isolated (Tier-2 seccomp).
pub fn xac_sjit_driver_src(farg_snap: Val, has_lfarg: bool, fn_name: String, caps_str: String, max_bytes: String, max_steps: String, timeout_ms: String, safe_jit: bool) -> String {
    let args_expr = xac_sjit_args_expr(farg_snap, has_lfarg);
    let hdr = (if (al_truthy(&(safe_jit)) && al_truthy(&(has_lfarg))) { "(xac-safe-jit-run b c r)" } else { (if al_truthy(&(safe_jit)) { "(xac-safe-jit-run b r)" } else { (if al_truthy(&(has_lfarg)) { "(xac-safe-jit-run a b c r)" } else { "(xac-safe-jit-run a b r)" }) }) });
    let prog_param = (if al_truthy(&(safe_jit)) { "(src-str str)" } else { "(forms (list a))" });
    let params = if al_truthy(&(has_lfarg)) {
        concat("(", prog_param, " (raw-args (list (list b))) (lfval (list c)))")
    } else {
        concat("(", prog_param, " (raw-args (list (list b))))")
    };
    let caps_ann = (if farg_snap.is_none() { "!jit" } else { "(!jit !fs-ro)" });
    let sb_call = if al_truthy(&(safe_jit)) {
        concat("(xa-jit-sandbox-isolated src-str ", xac_lisp_str(fn_name), " args \"none\" ", max_bytes, " ", max_steps, " ", timeout_ms, ")")
    } else {
        concat("(xa-jit-sandbox forms ", xac_lisp_str(fn_name), " args ", xac_lisp_str(caps_str), " ", max_bytes, " ", max_steps, ")")
    };
    bytes_concat(
        vec![
            "(def (xac-proper-list-p a) ((xs (list a))) -> bool\n",
            "  (if (null xs) t (let ((tl (cdr xs))) (if (null tl) t (if (pairp tl) (xac-proper-list-p tl) nil)))))\n",
            "(def ",
            hdr,
            " ",
            params,
            " -> r ",
            caps_ann,
            "\n",
            "  (let* ((args ",
            args_expr,
            ")\n",
            "         (res ",
            sb_call,
            "))\n",
            "    (if (and (vecp res) (fx>= (len res) 2) (eq (at res 0) 'ok))\n",
            "      (at res 1)\n",
            "      (let ((emsg (if (and (vecp res) (fx>= (len res) 2)) (at res 1) \"sandbox execution failed\")))\n",
            "        (error (if (stringp emsg) emsg (format-sexp emsg)))))))\n"
        ]
    )
}

/// Report whether the host kernel runs natively on AArch64 (`uname -m` is aarch64 or arm64).
// !caps: !exec
pub fn xac_jit_host_a64_p() -> bool {
    let ex = sys_exec(vec!["uname", "-m"], "");
    let m = (if (nth(0, ex) == 0) { xac_trim(nth(1, ex)) } else { "" });
    ((m == "aarch64") || (m == "arm64"))
}

/// Report whether the host OS kernel is Darwin (`uname -s` is Darwin).
// !caps: !exec
pub fn xac_host_darwin_p() -> bool {
    let ex = sys_exec(vec!["uname", "-s"], "");
    let s = (if (nth(0, ex) == 0) { xac_trim(nth(1, ex)) } else { "" });
    (s == "Darwin")
}

/// Report whether this CLI runs on a macOS Apple Silicon host: a zero-fork stat of the macOS SystemVersion.plist
/// gates the `uname -sm` check, so a Linux host only pays one failed stat and never forks.
// !caps: (!fs-ro !exec !try)
pub fn xac_host_macos_arm64_p() -> bool {
    if al_truthy(&(xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist"))) {
        {
            let ex = sys_exec(vec!["uname", "-sm"], "");
            ((nth(0, ex) == 0) && (xac_trim(nth(1, ex)) == "Darwin arm64"))
        }
    } else {
        None
    }
}

/// True when opts describe a source build (a --file/--aln-manifest input with no non-compile mode such as --fmt,
/// --lean, --verify, --emit-air or --jit-aln), the only invocations whose default target follows the host.
// local
fn xac_source_build_p(opts: XacOpts) -> bool {
    (
        ((!opts.get("file").is_none()) || (!opts.get("manifest").is_none())) &&
        (opts.get("help").is_none() && xac_active_non_compile_flag(opts).is_none())
    )
}

/// Native macOS Apple Silicon host defaults: a source build without --target targets aarch64-apple-darwin, and an
/// aarch64-apple-darwin build links through host clang: --bin/--out-elf <path> becomes --link-exe <path>, and a build
/// without any output flag links a private temporary executable (`darwin-tmp-link`; run under --run or --acr, then
/// removed). Linux hosts and explicit non-Darwin targets keep their options unchanged.
// !caps: (!fs-ro !exec !try)
pub fn xac_host_darwin_opts(opts: XacOpts) -> XacOpts {
    let tgt = opts.get("target");
    if ((!al_truthy(&(xac_source_build_p(opts)))) ||
        (!(tgt.is_none() || (tgt == "aarch64-apple-darwin"))) ||
        (!al_truthy(&(xac_host_macos_arm64_p())))) {
        opts
    } else {
        let o1 = (if tgt.is_none() { map_put(opts, "target", "aarch64-apple-darwin") } else { opts });
        if al_truthy(&(o1.get("lib"))) {
            o1
        } else if ((!o1.get("bin").is_none()) && (xac_output_mode_count(o1) == 1)) {
            map_put(map_del(o1, "bin"), "link-exe", o1.get("bin"))
        } else if (xac_output_mode_count(o1) == 0) {
            map_put(o1, "darwin-tmp-link", true)
        } else {
            o1
        }
    }
}

/// Apply `xac-host-darwin-opts` to a successful option parse, passing parse errors through unchanged.
// !caps: (!fs-ro !exec !try)
pub fn xac_host_darwin_result(r: XacResult<Val>) -> XacResult<Val> {
    if al_truthy(&(head(r))) {
        cons(true, xac_host_darwin_opts(tail(r)))
    } else {
        r
    }
}

/// Validate a PATH-discovered helper before exec: absolute, regular, executable and free of control characters, then
/// `chk_hit`: neither it nor its directory is world-writable, every ancestor of the path and of its readlink -f target
/// passes `anc_ok`, and entries under $HOME are owned by the current user.
// !caps: (!fs-ro !exec !try)
pub fn xac_jit_safe_exec_p(path: Val) -> bool {
    if ((!stringp(path)) ||
        (!al_truthy(&(xac_abs_path_p(path)))) ||
        (!al_truthy(&(xac_regular_file_p(path)))) ||
        (!al_truthy(&(xac_executable_p(path)))) ||
        al_truthy(&(xac_has_bad_path_ctrl_p(path)))) {
        None
    } else {
        (nth(
            0,
            sys_exec(vec!["/bin/sh", "-c", concat(xac_sh_trust_fns(), "; chk_hit \"$1\""), "_", path], "")
        ) == 0)
    }
}

/// Locate one qemu binary: a system bin dir or verified ~/.local/bin first, else the first vetted absolute-$PATH hit
/// (`path_hit`) that also passes `xac-jit-safe-exec-p`; nil when absent or unsafe.
// !caps: (!fs-ro !exec !try)
pub fn xac_jit_find_qemu_one(name: String) -> Val {
    let q1 = xac_resolve_ext_bin(name);
    if (al_truthy(&(xac_abs_path_p(q1))) &&
        al_truthy(&(xac_regular_file_p(q1))) &&
        al_truthy(&(xac_executable_p(q1)))) {
        q1
    } else {
        let ex = sys_exec(vec!["/bin/sh", "-c", concat(xac_sh_trust_fns(), "; path_hit \"$1\""), "_", name], "");
        let q2 = (if (nth(0, ex) == 0) { nth(1, ex) } else { None });
        if al_truthy(&(xac_jit_safe_exec_p(q2))) {
            q2
        } else {
            None
        }
    }
}

/// Locate qemu-aarch64 (or qemu-aarch64-static) used to run AArch64 compiler binaries on non-AArch64 hosts.
// !caps: (!fs-ro !exec !try)
pub fn xac_jit_find_qemu() -> Val {
    let q1 = xac_jit_find_qemu_one("qemu-aarch64");
    if (!q1.is_none()) {
        q1
    } else {
        xac_jit_find_qemu_one("qemu-aarch64-static")
    }
}

/// Read a little-endian u16 at `off` of a raw byte string.
pub fn xac_jit_u16_at(raw: Val, off: i64) -> i64 {
    (al_at(raw, off) | al_wrap((al_at(raw, al_wrap((off + 1))) << 8)))
}

/// Read a little-endian u64 at `off`, returning -1 for values >= 2^60 (never valid ELF offsets or sizes here).
pub fn xac_jit_u64_at(raw: Val, off: i64) -> i64 {
    let lo = bytes_u32_at(raw, off);
    let hi = bytes_u32_at(raw, al_wrap((off + 4)));
    if (hi < 268435456) {
        al_wrap((lo + al_wrap((hi << 32))))
    } else {
        -1
    }
}

/// Round a note field size up to the ELF 4-byte note alignment.
pub fn xac_jit_align4(n: i64) -> i64 {
    let r = (n & 3);
    if (r == 0) {
        n
    } else {
        al_wrap((n + al_wrap((4 - r))))
    }
}

/// Collect `(file-start . file-end)` ranges of non-empty PT_LOAD segments, or 'invalid when any PT_LOAD lies
/// outside the file or has memsz < filesz.
pub fn xac_jit_collect_loads(raw: Val, flen: i64, phoff: i64, i: i64, phnum: i64, acc: Val) -> Val {
    if (i >= phnum) {
        acc
    } else {
        let ph = al_wrap((phoff + al_wrap((i * 56))));
        let pty = bytes_u32_at(raw, ph);
        if (pty == 1) {
            let poff = xac_jit_u64_at(raw, al_wrap((ph + 8)));
            let pfsz = xac_jit_u64_at(raw, al_wrap((ph + 32)));
            let pmsz = xac_jit_u64_at(raw, al_wrap((ph + 40)));
            if ((poff < 0) || (pfsz < 0) || (pmsz < pfsz) || (poff > flen) || (pfsz > al_wrap((flen - poff)))) {
                sym("invalid")
            } else {
                xac_jit_collect_loads(raw, flen, phoff, al_wrap((i + 1)), phnum, (if (pfsz > 0) { cons(cons(poff, al_wrap((poff + pfsz))), acc) } else { acc }))
            }
        } else {
            xac_jit_collect_loads(raw, flen, phoff, al_wrap((i + 1)), phnum, acc)
        }
    }
}

/// True iff the file range [lo, hi) lies entirely inside one collected PT_LOAD range.
pub fn xac_jit_in_loads_p(lo: i64, hi: i64, loads: Val) -> bool {
    if loads.is_none() {
        None
    } else if ((lo >= head(head(loads))) && (hi <= tail(head(loads)))) {
        true
    } else {
        xac_jit_in_loads_p(lo, hi, tail(loads))
    }
}

/// Walk the ELF notes in [pos, end) for the `ALIEN_AIR_1` JIT capability note (type 0x41495201) whose descriptor
/// matches the ELF machine: 'm4b-x64-jit (EM_X86_64) or 'a64-air-jit (EM_AARCH64); nil if none is present.
pub fn xac_jit_scan_note_entries(raw: Val, pos: i64, end: i64, emach: i64) -> Val {
    if (al_wrap((pos + 12)) > end) {
        None
    } else {
        let nsz = bytes_u32_at(raw, pos);
        let dsz = bytes_u32_at(raw, al_wrap((pos + 4)));
        let nty = bytes_u32_at(raw, al_wrap((pos + 8)));
        if ((nsz > 1024) || (dsz > 4096)) {
            None
        } else {
            let npad = xac_jit_align4(nsz);
            let dpad = xac_jit_align4(dsz);
            let nxt = al_wrap((al_wrap((pos + 12)) + al_wrap((npad + dpad))));
            if ((nxt <= pos) || (nxt > end)) {
                None
            } else if ((nty == 1095324161) &&
                (nsz == 12) &&
                (dsz == 16) &&
                ((&raw[al_wrap((pos + 12))..al_wrap((pos + 24))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == concat("ALIEN_", "AIR_1", bytes_byte(0)))) {
                let desc = (&raw[al_wrap((pos + 24))..al_wrap((pos + 40))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if ((emach == 62) && (desc == concat("M4B_X64_", "JIT_V01", bytes_byte(0)))) {
                    sym("m4b-x64-jit")
                } else if ((emach == 183) && (desc == concat("A64_AIR_", "JIT_V01", bytes_byte(0)))) {
                    sym("a64-air-jit")
                } else {
                    xac_jit_scan_note_entries(raw, nxt, end, emach)
                }
            } else {
                xac_jit_scan_note_entries(raw, nxt, end, emach)
            }
        }
    }
}

/// Scan every PT_NOTE program header lying inside a PT_LOAD segment for the AIR JIT capability note.
pub fn xac_jit_scan_note_phdrs(raw: Val, flen: i64, phoff: i64, i: i64, phnum: i64, loads: Val, emach: i64) -> Val {
    if (i >= phnum) {
        None
    } else {
        let ph = al_wrap((phoff + al_wrap((i * 56))));
        let pty = bytes_u32_at(raw, ph);
        if (pty == 4) {
            let poff = xac_jit_u64_at(raw, al_wrap((ph + 8)));
            let pfsz = xac_jit_u64_at(raw, al_wrap((ph + 32)));
            let pmsz = xac_jit_u64_at(raw, al_wrap((ph + 40)));
            let hit = if ((poff >= 64) &&
                    (pfsz >= 12) &&
                    (pfsz <= 65536) &&
                    (pmsz >= pfsz) &&
                    (poff <= flen) &&
                    (pfsz <= al_wrap((flen - poff))) &&
                    al_truthy(&(xac_jit_in_loads_p(poff, al_wrap((poff + pfsz)), loads)))) {
                xac_jit_scan_note_entries(raw, poff, al_wrap((poff + pfsz)), emach)
            } else {
                None
            };
            if (!hit.is_none()) {
                hit
            } else {
                xac_jit_scan_note_phdrs(raw, flen, phoff, al_wrap((i + 1)), phnum, loads, emach)
            }
        } else {
            xac_jit_scan_note_phdrs(raw, flen, phoff, al_wrap((i + 1)), phnum, loads, emach)
        }
    }
}

/// Structurally inspect a static ELF64 LE executable (ET_EXEC, EV_CURRENT, 64-byte header) and return (e_machine .
/// note-kind) where note-kind is the AIR JIT capability found via PT_NOTE (or nil); (0 . nil) for unreadable, non-ELF
/// or malformed files. Marker bytes appended to a file or stored in user data never count: only a bounded PT_NOTE
/// inside a PT_LOAD does.
// !caps: (!fs-ro !try)
pub fn xac_jit_inspect_bin(path: String) -> (i64, Val) {
    if ((!al_truthy(&(xac_regular_file_p(path)))) || (xac_file_size(path) > 268435456)) {
        cons(0, None)
    } else {
        let tr = xa_try(
            (|| {
                mmap_file(path)
            })
        );
        if (vecp(tr) && (tr.len() >= 2) && al_eq(al_at(tr, 0), sym("ok"))) {
            let raw = al_at(tr, 1);
            let flen = (if stringp(raw) { raw.len() } else { 0 });
            if ((flen >= 64) &&
                (al_at(raw, 0) == 127) &&
                (al_at(raw, 1) == 69) &&
                (al_at(raw, 2) == 76) &&
                (al_at(raw, 3) == 70) &&
                (al_at(raw, 4) == 2) &&
                (al_at(raw, 5) == 1) &&
                (al_at(raw, 6) == 1)) {
                let etype = xac_jit_u16_at(raw, 16);
                let emach = xac_jit_u16_at(raw, 18);
                let phoff = xac_jit_u64_at(raw, 32);
                let phent = xac_jit_u16_at(raw, 54);
                let phnum = xac_jit_u16_at(raw, 56);
                if ((etype == 2) &&
                    (bytes_u32_at(raw, 20) == 1) &&
                    (xac_jit_u16_at(raw, 52) == 64) &&
                    (phent == 56) &&
                    (phnum >= 1) &&
                    (phnum <= 128) &&
                    (phoff >= 64) &&
                    (phoff <= flen) &&
                    (al_wrap((phnum * 56)) <= al_wrap((flen - phoff)))) {
                    let loads = xac_jit_collect_loads(raw, flen, phoff, 0, phnum, None);
                    if (al_eq(loads, sym("invalid")) || loads.is_none()) {
                        cons(0, None)
                    } else {
                        cons(emach, xac_jit_scan_note_phdrs(raw, flen, phoff, 0, phnum, loads, emach))
                    }
                } else {
                    cons(0, None)
                }
            } else {
                cons(0, None)
            }
        } else {
            cons(0, None)
        }
    }
}

/// Resolve the JIT compiler: an explicit --compiler wins; otherwise prefer an `alt-name` build (e.g.
/// alien-compiler-a64) next to the CLI's real executable, or on an absolute $PATH entry when it passes
/// `xac-jit-safe-exec-p`, before the default alien-compiler.
// !caps: (!fs-ro !exec !try)
pub fn xac_jit_resolve_comp_for(opts: XacOpts, self_dir: String, alt_name: Val) -> XacResult<String> {
    if (opts.get("compiler").is_none() && stringp(alt_name)) {
        let sib = xac_probe_exec(xac_join_all(xac_real_self_dir(self_dir), vec![alt_name]));
        let hit = if sib.is_none() {
            {
                let ph = xac_which(alt_name);
                if al_truthy(&(xac_jit_safe_exec_p(ph))) {
                    ph
                } else {
                    None
                }
            }
        } else {
            sib
        };
        if hit.is_none() {
            xac_resolve_compiler(opts, self_dir)
        } else {
            cons(true, hit)
        }
    } else {
        xac_resolve_compiler(opts, self_dir)
    }
}

/// Absolute, symlink-resolved form of a compiler path for running it under qemu-aarch64, whose option parser would
/// otherwise take a relative path such as `-x/comp` for a flag; the path itself when it cannot be resolved.
// !caps: (!fs-ro !try)
pub fn xac_jit_abs_comp(comp: String) -> String {
    let rp = xac_realpath(comp);
    if (stringp(rp) && al_truthy(&(xac_abs_path_p(rp)))) {
        rp
    } else {
        comp
    }
}

/// Resolve how to run a --jit-aln compiler as (exec-prefix . compiler): AArch64 targets need an AArch64 AIR binary
/// carrying the A64 JIT note (through qemu-aarch64 off-host); x86-64 needs a compiler carrying the M4B x86-64 JIT note.
// !caps: (!fs-ro !exec !try)
pub fn xac_jit_resolve_runner(opts: XacOpts, self_dir: String) -> XacResult<Val> {
    if al_truthy(&(xac_a64_target_p(opts))) {
        let host_a64 = xac_jit_host_a64_p();
        let qbin = (if al_truthy(&(host_a64)) { None } else { xac_jit_find_qemu() });
        if ((!al_truthy(&(host_a64))) && qbin.is_none()) {
            cons(None, "--jit-aln --target aarch64-linux requires qemu-aarch64 on this host (not found)")
        } else {
            let cr = xac_jit_resolve_comp_for(opts, self_dir, "alien-compiler-a64");
            if head(cr).is_none() {
                cr
            } else {
                let comp = tail(cr);
                let info = xac_jit_inspect_bin(comp);
                if al_eq(tail(info), sym("a64-air-jit")) {
                    if qbin.is_none() {
                        cons(true, cons(None, comp))
                    } else {
                        cons(true, cons(vec![qbin], xac_jit_abs_comp(comp)))
                    }
                } else if (head(info) == 183) {
                    cons(
                        None,
                        concat("--jit-aln --target aarch64-linux requires a JIT-capable AArch64 AIR compiler binary (missing A64 AIR JIT ELF note in: ", comp, ")")
                    )
                } else {
                    cons(
                        None,
                        concat("--jit-aln --target aarch64-linux requires an AArch64 AIR compiler binary (pass --compiler <aarch64-compiler>; got non-AArch64 binary: ", comp, ")")
                    )
                }
            }
        }
    } else {
        let cr = xac_resolve_compiler(opts, self_dir);
        if head(cr).is_none() {
            cr
        } else {
            let comp = tail(cr);
            if al_eq(tail(xac_jit_inspect_bin(comp)), sym("m4b-x64-jit")) {
                cons(true, cons(None, comp))
            } else {
                cons(
                    None,
                    concat("--jit-aln requires a JIT-capable x86-64 compiler binary (missing M4B x86-64 JIT ELF note in: ", comp, ")")
                )
            }
        }
    }
}

/// Snapshot inputs into a private temp dir, execute the generated Tier-1/Tier-2 JIT sandbox driver (behind `exec-pfx`,
/// e.g. qemu-aarch64, when non-nil), and format output.
// !caps: (!io !fs !exec !try)
pub fn xac_sjit_run_driver(opts: XacOpts, exec_pfx: XacStrList, compiler: String, jit_path: String, io_pack: Vec<Val>, fn_name: String, caps_str: String, max_bytes: String, max_steps: String, timeout_ms: String, safe_jit: bool, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), tmp_dir(xac_mktemp_dir("xa_cli_sjit"))(), {
        let input_path = xac_path_join(tmp_dir, "input.aln");
        let driver_path = xac_path_join(tmp_dir, "driver.aln");
        let src = nth(0, io_pack);
        let args_src = nth(1, io_pack);
        let args_body = if al_truthy(&(args_src)) {
            {
                let sb = xac_skip_shebang(args_src, args_src.len());
                if (sb > 0) {
                    (&args_src[sb..args_src.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    args_src
                }
            }
        } else {
            None
        };
        let farg_data = nth(2, io_pack);
        let lfarg_data = nth(3, io_pack);
        let wrapped_args = (if al_truthy(&(args_body)) { concat("((", args_body, "\n))") } else { "((nil))" });
        let has_farg = (!farg_data.is_none());
        let has_lfarg = (!lfarg_data.is_none());
        let farg_snap = (if al_truthy(&(has_farg)) { xac_path_join(tmp_dir, "file_arg.dat") } else { None });
        let lfarg_snap = (if al_truthy(&(has_lfarg)) { xac_path_join(tmp_dir, "aln_file_arg.aln") } else { None });
        let _w1 = write_file(input_path, src);
        let _w1b = (if al_truthy(&(has_farg)) { write_file(farg_snap, farg_data) } else { None });
        let _w1c = (if al_truthy(&(has_lfarg)) { write_file(lfarg_snap, lfarg_data) } else { None });
        let drv = xac_sjit_driver_src(farg_snap, has_lfarg, fn_name, caps_str, max_bytes, max_steps, timeout_ms, safe_jit);
        let _w3 = write_file(driver_path, drv);
        let in_flag = (if al_truthy(&(safe_jit)) { "--file-arg" } else { "--aln-file-arg" });
        let r0 = reverse(
            append(
                exec_pfx,
                vec![
                    compiler,
                    "--jit-aln",
                    driver_path,
                    "--call",
                    "xac-safe-jit-run",
                    in_flag,
                    input_path,
                    "--args",
                    wrapped_args
                ]
            )
        );
        let r0b = (if al_truthy(&(has_lfarg)) { xac_push_opt_kv(r0, "--aln-file-arg", lfarg_snap) } else { r0 });
        let r1 = xac_push_opt_flag(r0b, "--raw", opts.get("raw"));
        let r2 = xac_push_opt_flag(r1, "--format-program", opts.get("format-program"));
        let r3 = xac_push_opt_flag(r2, "--gc-stats", opts.get("gc-stats"));
        let gcsz_s = opts.get("gc-size");
        let r4 = if al_truthy(&(xac_pos_uint_str(gcsz_s))) {
            xac_push_opt_kv(r3, "--gc-size", gcsz_s)
        } else {
            r3
        };
        let r5 = xac_push_opt_flag(r4, "--no-typecheck", opts.get("no-typecheck"));
        let r6 = xac_push_opt_flag(r5, "--strict-types", opts.get("strict-types"));
        let cmd = reverse(r6);
        let ex = sys_exec(cmd, "");
        let _rm = xac_rm_temp_dir(tmp_dir);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let nrc = xac_norm_rc(rc);
        let mode_s = (if al_truthy(&(safe_jit)) { "safe-jit" } else { "sandbox" });
        if al_truthy(&(opts.get("json"))) {
            if (rc == 0) {
                print(
                    bytes_concat(
                        vec![
                            "{\"ok\":true,\"stage\":\"jit\",\"mode\":",
                            xac_json_str(mode_s),
                            ",\"file\":",
                            xac_json_str(jit_path),
                            ",\"fn\":",
                            xac_json_str(fn_name),
                            ",\"stdout\":",
                            xac_json_str(out),
                            ",\"stderr\":",
                            xac_json_str(err),
                            ",\"rc\":0,\"ms\":",
                            xac_format_ms((sys_time_ns() - t0)),
                            "}"
                        ]
                    )
                );
                0
            } else {
                xac_emit_json_err_fn("jit", xac_pick_err_msg(out, err, "JIT sandbox execution failed"), fn_name, nrc, t0)
            }
        } else {
            xac_forward_io(out, err);
            nrc
        }
    })
}

/// Handle --jit-aln with --sandbox or --safe-jit: enforce size/limit/caps guards, read inputs, and launch the sandbox driver.
// !caps: (!io !fs !exec !try)
pub fn xac_do_jit_sandboxed(opts: XacOpts, self_dir: String, safe_jit: bool, t0: i64) -> i64 {
    let caps_str = al_map_get_or(opts, "caps", "none");
    let max_bytes = al_map_get_or(opts, "max-bytes", "4194304");
    let max_steps = al_map_get_or(opts, "max-steps", "1000000");
    let timeout_ms = al_map_get_or(opts, "timeout-ms", "5000");
    let fn_name = al_map_get_or(opts, "run", "main");
    let jit_path = opts.get("jit-aln");
    let args_raw = opts.get("args");
    let farg = opts.get("file-arg");
    let lfarg = opts.get("aln-file-arg");
    if al_truthy(&(opts.get("check-contracts"))) {
        xac_err_opts(opts, "jit", "--jit-aln --sandbox/--safe-jit does not support --check-contracts", 1, t0)
    } else if (al_truthy(&(safe_jit)) && (!(caps_str == "none"))) {
        xac_err_opts(opts, "jit", "--safe-jit requires --caps none (fail closed)", 1, t0)
    } else if (!(al_truthy(&(xac_eval_limit_ok_p(max_bytes))) &&
        al_truthy(&(xac_eval_limit_ok_p(max_steps))) &&
        al_truthy(&(xac_eval_limit_ok_p(timeout_ms))))) {
        xac_err_opts(opts, "jit", "--max-bytes, --max-steps, and --timeout-ms must be positive decimal integers (at most 18 digits)", 1, t0)
    } else if ((fn_name.len() == 0) ||
        al_truthy(&(xac_has_bad_ctrl_p(fn_name))) ||
        al_truthy(&(xac_has_bad_ctrl_p(caps_str))) ||
        al_truthy(&(xac_has_bad_ctrl_p(jit_path))) ||
        al_truthy(&(xac_has_bad_ctrl_p(args_raw))) ||
        al_truthy(&(xac_has_bad_ctrl_p(farg))) ||
        al_truthy(&(xac_has_bad_ctrl_p(lfarg)))) {
        xac_err_opts(opts, "jit", "unsafe control character or empty function name in safe-jit input", 1, t0)
    } else if ((!args_raw.is_none()) && (args_raw.len() > 1048576)) {
        xac_err_opts(opts, "jit", "--args exceeds 1048576 byte limit", 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(jit_path)))) {
        xac_err_opts(opts, "jit", concat("JIT input file not found: ", jit_path), 1, t0)
    } else if (xac_file_size(jit_path) > 1048576) {
        xac_err_opts(opts, "jit", concat("JIT input file exceeds 1048576 byte limit: ", jit_path), 1, t0)
    } else if ((!farg.is_none()) &&
        ((!al_truthy(&(xac_regular_file_p(farg)))) || (xac_file_size(farg) > 1048576))) {
        xac_err_opts(opts, "jit", concat("--file-arg missing or exceeds 1048576 byte limit: ", farg), 1, t0)
    } else if ((!lfarg.is_none()) &&
        ((!al_truthy(&(xac_regular_file_p(lfarg)))) || (xac_file_size(lfarg) > 1048576))) {
        xac_err_opts(opts, "jit", concat("--aln-file-arg missing or exceeds 1048576 byte limit: ", lfarg), 1, t0)
    } else {
        xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), args_src(xac_validate_args(args_raw))(runner(xac_jit_resolve_runner(opts, self_dir))), {
            let src = read_file(jit_path);
            let farg_data = (if farg.is_none() { None } else { read_file(farg) });
            let lfarg_data = (if lfarg.is_none() { None } else { read_file(lfarg) });
            if (src.len() > 1048576) {
                xac_err_opts(opts, "jit", concat("JIT input file exceeds 1048576 byte limit: ", jit_path), 1, t0)
            } else if ((!farg_data.is_none()) && (farg_data.len() > 1048576)) {
                xac_err_opts(opts, "jit", concat("--file-arg exceeds 1048576 byte limit: ", farg), 1, t0)
            } else if ((!lfarg_data.is_none()) && (lfarg_data.len() > 1048576)) {
                xac_err_opts(opts, "jit", concat("--aln-file-arg exceeds 1048576 byte limit: ", lfarg), 1, t0)
            } else {
                xac_sjit_run_driver(opts, head(runner), tail(runner), jit_path, vec![src, args_src, farg_data, lfarg_data], fn_name, caps_str, max_bytes, max_steps, timeout_ms, safe_jit, t0)
            }
        })
    }
}

/// Handle --jit-aln: validate the target (x86-64, or aarch64-linux through qemu off-host), then route
/// --sandbox/--safe-jit to the sandboxed driver or bundle imports and invoke direct in-process JIT.
// !caps: (!io !fs !exec !try)
pub fn xac_do_jit(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let safe_jit = (!opts.get("safe-jit").is_none());
    let sandbox = (!opts.get("sandbox").is_none());
    let a64 = xac_a64_target_p(opts);
    if (!opts.get("bench").is_none()) {
        xac_err_opts(opts, "jit", "--jit-aln does not support --bench", 1, t0)
    } else if al_truthy(&(opts.get("profile"))) {
        xac_err_opts(opts, "jit", "--jit-aln does not support --profile / --profile-json", 1, t0)
    } else if (!opts.get("trace").is_none()) {
        xac_err_opts(opts, "jit", "--jit-aln does not support --trace", 1, t0)
    } else if al_truthy(&(opts.get("format-program"))) {
        xac_err_opts(opts, "jit", "--jit-aln does not support --format-program", 1, t0)
    } else if (al_truthy(&(a64)) && al_truthy(&(safe_jit)) && (!al_truthy(&(xac_jit_host_a64_p())))) {
        xac_err_opts(opts, "jit", "--jit-aln --target aarch64-linux --safe-jit requires a native aarch64 host (seccomp-bpf is unsupported under qemu-aarch64; use --sandbox for Tier-1 in-process sandboxing)", 1, t0)
    } else if (al_truthy(&(safe_jit)) || al_truthy(&(sandbox))) {
        xac_do_jit_sandboxed(opts, self_dir, safe_jit, t0)
    } else {
        let sec_err = xac_unsupported_sec_flags_err(opts, "--jit-aln");
        if (!sec_err.is_none()) {
            xac_err_opts(opts, "jit", sec_err, 1, t0)
        } else {
            let jit_path = opts.get("jit-aln");
            if (!al_truthy(&(xac_regular_file_p(jit_path)))) {
                xac_err_opts(opts, "jit", concat("JIT input file not found: ", jit_path), 1, t0)
            } else {
                xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), (runner(xac_jit_resolve_runner(opts, self_dir)))(), xac_let_tagged(e(xac_err_opts(opts, "jit", e, 1, t0)), sym("bundled"), bundled_path, bpair, xac_prepare_bundled_file_ex(opts, jit_path, None, self_dir, runner), {
                    let mac = xac_macro_compile_input(opts, runner, bundled_path, bpair);
                    let mpair = (if al_eq(head(mac), sym("expanded")) { tail(mac) } else { None });
                    let work_path = (if al_truthy(&(mpair)) { tail(mpair) } else { bundled_path });
                    let compiler = tail(runner);
                    let run_fn = opts.get("run");
                    let base0 = append(
                        head(runner),
                        (if al_truthy(&(opts.get("no-typecheck"))) { vec![compiler, "--no-typecheck", "--jit-aln", work_path] } else { (if al_truthy(&(opts.get("strict-types"))) { vec![compiler, "--strict-types", "--jit-aln", work_path] } else { vec![compiler, "--jit-aln", work_path] }) })
                    );
                    let base1 = (if run_fn.is_none() { base0 } else { append(base0, vec!["--call", run_fn]) });
                    let cmd = xac_append_run_flags(base1, opts);
                    let ex = sys_exec(cmd, "");
                    let rc = nth(0, ex);
                    let out = nth(1, ex);
                    let err = nth(2, ex);
                    let nrc = xac_norm_rc(rc);
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    if al_truthy(&(opts.get("json"))) {
                        if (rc == 0) {
                            print(
                                bytes_concat(
                                    vec![
                                        "{\"ok\":true,\"stage\":\"jit\",\"file\":",
                                        xac_json_str(jit_path),
                                        ",\"stdout\":",
                                        xac_json_str(out),
                                        ",\"stderr\":",
                                        xac_json_str(err),
                                        ",\"rc\":0,\"ms\":",
                                        xac_format_ms((sys_time_ns() - t0)),
                                        "}"
                                    ]
                                )
                            );
                            0
                        } else {
                            xac_emit_json_err("jit", xac_pick_err_msg(out, err, "JIT execution failed"), nrc, t0)
                        }
                    } else {
                        xac_forward_io(out, err);
                        nrc
                    }
                }))
            }
        }
    }
}

/// Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg.
pub fn xac_input_flags(opts: XacOpts) -> XacStrList {
    let man = opts.get("manifest");
    if (!man.is_none()) {
        vec!["--aln-manifest", man]
    } else {
        vec!["--aln-file-arg", opts.get("file")]
    }
}

/// Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output.
// local
// !caps: (!io !fs-ro !try)
fn xac_build_summary_sized(opts: XacOpts, bin_path: String, backend: String, t0: i64, known_sz: i64) -> Val {
    let t1 = sys_time_ns();
    let sz = (if (known_sz >= 0) { known_sz } else { xac_file_size(bin_path) });
    let ms = xac_format_ms((t1 - t0));
    let desc = if al_truthy(&(xac_non_x64_target_p(opts))) {
        concat("target=", opts.get("target"))
    } else {
        concat("backend=", backend)
    };
    print(concat("Built ", bin_path, " (", sz.to_string(), " B, ", desc, ") in ", ms, " ms"))
}

/// Print the human-readable build summary line with output size, backend/target, and elapsed ms.
// !caps: (!io !fs-ro !try)
pub fn xac_build_summary(opts: XacOpts, bin_path: String, backend: String, t0: i64) -> Val {
    xac_build_summary_sized(opts, bin_path, backend, t0, -1)
}

/// Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0.
// local
// !caps: (!io !fs !try)
fn xac_emit_build_ok_sized(opts: XacOpts, bin_path: String, backend: String, err: String, t0: i64, known_sz: i64) -> Val {
    if al_truthy(&(opts.get("json"))) {
        let t1 = sys_time_ns();
        let sz = (if (known_sz >= 0) { known_sz } else { xac_file_size(bin_path) });
        let ms = xac_format_ms((t1 - t0));
        let tgt_json = if al_truthy(&(xac_non_x64_target_p(opts))) {
            concat(",\"target\":", xac_json_str(opts.get("target")))
        } else {
            ""
        };
        print(
            bytes_concat(
                vec![
                    "{\"ok\":true,\"stage\":\"compile\",\"bin\":",
                    xac_json_str(bin_path),
                    ",\"bytes\":",
                    sz.to_string(),
                    ",\"backend\":",
                    xac_json_str(backend),
                    tgt_json,
                    ",\"ms\":",
                    ms,
                    "}"
                ]
            )
        )
    } else {
        xac_write_stderr(err);
        xac_build_summary_sized(opts, bin_path, backend, t0, known_sz)
    }
}

/// Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary.
// !caps: (!io !fs !try)
pub fn xac_emit_build_ok(opts: XacOpts, bin_path: String, backend: String, err: String, t0: i64) -> Val {
    xac_emit_build_ok_sized(opts, bin_path, backend, err, t0, -1)
}

/// Build next to the destination so publication is a same-filesystem rename.
// !caps: (!fs-ro !exec !try)
pub fn xac_build_staging_dir(destination: Val) -> XacResult<String> {
    if destination.is_none() {
        xac_mktemp_dir("xa_cli_bin")
    } else {
        let template = xac_path_join(xac_dirname(destination), ".alien-build.XXXXXX");
        let ex = sys_exec(vec!["mktemp", "-d", "--", template], "");
        let out = head(tail(ex));
        if ((head(ex) == 0) && (out.len() > 1)) {
            cons(
                true,
                (&out[0..al_wrap((out.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            cons(None, "failed to create private staging directory next to output")
        }
    }
}

/// Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size.
// local
// !caps: (!io !fs !try)
fn xac_finish_build_sized(opts: XacOpts, staged: String, backend: String, err: String, t0: i64, emit_ok: bool, known_sz: i64) -> i64 {
    let destination = opts.get("bin");
    if (al_truthy(&(destination)) && (!(al_truthy(&(sys_rename(staged, destination)))))) {
        xac_err_opts(opts, "compile", concat("could not publish output: ", destination), 1, t0)
    } else {
        if al_truthy(&(emit_ok)) {
            xac_emit_build_ok_sized(opts, (if al_truthy(&(destination)) { destination } else { staged }), backend, err, t0, known_sz);
        }
        0
    }
}

/// Atomically rename a staged binary into the requested --bin destination and emit build success output.
// !caps: (!io !fs !try)
pub fn xac_finish_build(opts: XacOpts, staged: String, backend: String, err: String, t0: i64, emit_ok: bool) -> i64 {
    xac_finish_build_sized(opts, staged, backend, err, t0, emit_ok, -1)
}

/// Report a compile-stage failure via structured JSON or forwarded child stdout/stderr.
// !caps: (!io !fs)
pub fn xac_emit_build_fail(opts: XacOpts, out: String, err: String, rc: i64, fallback: String, t0: i64) -> i64 {
    let nrc = xac_norm_rc(rc);
    if al_truthy(&(opts.get("json"))) {
        xac_emit_json_err("compile", xac_pick_err_msg(out, err, fallback), nrc, t0)
    } else {
        xac_forward_io(out, err);
        nrc
    }
}

/// Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files.
// !caps: (!io !fs !exec !try)
pub fn xac_build_xao(opts: XacOpts, compiler: String, self_dir: String, bin_path: String, t0: i64, emit_ok: bool) -> i64 {
    let sec_err = xac_unsupported_xao_flags_err(opts, "--xao-cache");
    let xao_dir = opts.get("xao-cache");
    let bad_xao = if (!xao_dir.is_none()) {
        (if (xao_dir.len() == 0) { true } else { xac_has_bad_path_ctrl_p(xao_dir) })
    } else {
        None
    };
    let xao_hit = if ((!sec_err.is_none()) || xao_dir.is_none() || al_truthy(&(bad_xao))) {
        None
    } else {
        xac_path_symlink_hit(xao_dir)
    };
    if (!sec_err.is_none()) {
        xac_err_opts(opts, "compile", sec_err, 1, t0)
    } else if al_truthy(&(bad_xao)) {
        xac_err_opts(opts, "compile", "invalid --xao-cache path", 1, t0)
    } else if (!xao_hit.is_none()) {
        xac_err_opts(opts, "compile", concat("Security error: refusing symlinked --xao-cache path: ", xao_hit), 1, t0)
    } else {
        xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (linker(xac_resolve_xao_linker(opts, self_dir)))(), if al_truthy(&(xac_output_alias_p(bin_path, linker))) {
            xac_err_opts(opts, "compile", "output aliases the XAO linker", 1, t0)
        } else {
            {
                let man_opt = opts.get("manifest");
                xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (tmp_dir((if man_opt.is_none() { xac_mktemp_dir("xa_cli_man") } else { cons(true, None) })))(), {
                    let tmp_man = (if man_opt.is_none() { xac_path_join(tmp_dir, "tmp.manifest") } else { None });
                    let man_path = (if man_opt.is_none() { tmp_man } else { man_opt });
                    if (!tmp_man.is_none()) {
                        let xfiles = opts.get("xao-files");
                        let mtxt = if xfiles.is_none() {
                            concat(opts.get("file"), "\n")
                        } else {
                            concat(string_join(xfiles, "\n"), "\n")
                        };
                        write_file(tmp_man, mtxt);
                    }
                    let workers_s = opts.get("workers");
                    let r0 = reverse(
                        vec![
                            linker,
                            "--manifest",
                            man_path,
                            "--out-elf",
                            bin_path,
                            "--compiler",
                            compiler,
                            "--cache-dir",
                            xao_dir
                        ]
                    );
                    let r1 = if al_truthy(&(xac_pos_uint_str(workers_s))) {
                        xac_push_opt_kv(r0, "--workers", workers_s)
                    } else {
                        r0
                    };
                    let r2 = if al_truthy(&(xac_a64_target_p(opts))) {
                        xac_push_opt_kv(r1, "--target", "aarch64-linux")
                    } else {
                        r1
                    };
                    let cmd = reverse(r2);
                    let ex = sys_exec(cmd, "");
                    let rc = nth(0, ex);
                    let out = nth(1, ex);
                    let err = nth(2, ex);
                    xac_rm_temp_dir(tmp_dir);
                    if ((!(rc == 0)) &&
                        al_truthy(&(opts.get("xao-nan-fallback"))) &&
                        man_opt.is_none() &&
                        (string_find(concat(out, err), "Cannot serialize f64 NaN as Alien source", 0) >= 0)) {
                        -2
                    } else if (!(rc == 0)) {
                        xac_emit_build_fail(opts, out, err, rc, "xao linker failed", t0)
                    } else if (!al_truthy(&(xac_regular_file_p(bin_path)))) {
                        if al_truthy(&(opts.get("json"))) {
                            xac_emit_json_err("compile", xac_pick_err_msg(out, err, concat("xao linker produced no output: ", bin_path)), 1, t0)
                        } else {
                            xac_forward_io(out, err);
                            xac_err(concat("xao linker produced no output: ", bin_path))
                        }
                    } else {
                        if al_truthy(&(emit_ok)) {
                            xac_emit_build_ok(opts, bin_path, "xao", err, t0);
                        }
                        0
                    }
                })
            }
        })
    }
}

/// Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
/// `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
pub fn xac_air_full_prof_args(opts: XacOpts) -> String {
    let trace_raw = opts.get("trace");
    let trace_enc = (if trace_raw.is_none() { "nil" } else { xac_lisp_str(trace_raw) });
    concat("(", xac_lisp_str(al_map_get_or(opts, "caps", "all")), " ", (if al_truthy(&(opts.get("no-shake"))) { "nil " } else { "t " }), (if al_truthy(&(opts.get("profile"))) { "t " } else { "nil " }), "t ", (if al_truthy(&(opts.get("o2"))) { "t " } else { "nil " }), (if al_truthy(&(opts.get("check-contracts"))) { "t " } else { "nil " }), trace_enc, ")")
}

/// Dispatch ELF compilation to the AIR x86-64 or AArch64 compiler entrypoint: the packed entry for default flags, else
/// the `*-full-prof` entry with the flag argument list.
// !caps: !exec
pub fn xac_run_elf_compile(opts: XacOpts, compiler: String, bin_path: String) -> Vec<Val> {
    if (al_truthy(&(xac_has_bad_ctrl_p(opts.get("caps")))) ||
        al_truthy(&(xac_has_bad_ctrl_p(opts.get("trace"))))) {
        vec![1, "", "unsafe control character in compiler option"]
    } else {
        let is_a64 = xac_a64_target_p(opts);
        let use_full = al_or(
            opts.get("profile"),
            || if (!opts.get("caps").is_none()) {
                true
            } else {
                if (!opts.get("check-contracts").is_none()) {
                    true
                } else {
                    (if (!opts.get("trace").is_none()) { true } else { opts.get("no-shake") })
                }
            }
        );
        let in_flags = xac_input_flags(opts);
        let gcsz_s = opts.get("gc-size");
        let tail0 = if al_truthy(&(xac_pos_uint_str(gcsz_s))) {
            vec!["--out-elf", bin_path, "--gc-size", gcsz_s]
        } else {
            vec!["--out-elf", bin_path]
        };
        let tail1 = (if al_truthy(&(opts.get("no-typecheck"))) { append(tail0, vec!["--no-typecheck"]) } else { (if al_truthy(&(opts.get("strict-types"))) { append(tail0, vec!["--strict-types"]) } else { tail0 }) });
        let tail_2 = if (al_truthy(&(is_a64)) && al_truthy(&(opts.get("a64-lse")))) {
            append(tail1, vec!["--", "--a64-lse"])
        } else {
            tail1
        };
        let cmd = (if (al_truthy(&(opts.get("acr"))) && opts.get("acr-fastpath").is_none()) { {
            let coop = opts.get("acr-coop");
            let o2 = opts.get("o2");
            let base = (if (al_truthy(&(is_a64)) && al_truthy(&(coop))) { "xa-acr-compile-a64-elf-coop-packed" } else { (if (al_truthy(&(is_a64)) && al_truthy(&(o2))) { "xa-acr-compile-a64-elf-o2-packed" } else { (if al_truthy(&(is_a64)) { "xa-acr-compile-a64-elf-packed" } else { (if al_truthy(&(coop)) { "xa-acr-compile-elf-coop-packed" } else { (if al_truthy(&(o2)) { "xa-acr-compile-elf-o2-packed" } else { "xa-acr-compile-elf-packed" }) }) }) }) });
            let entry = (if al_truthy(&(opts.get("acr-rt-qos"))) { xac_acr_rt_qos_entry(base) } else { base });
            append(vec![compiler, "--call", entry], in_flags, tail_2)
        } } else { (if al_truthy(&(use_full)) { append(
            vec![
                compiler,
                "--call",
                if al_truthy(&(is_a64)) {
                    "xa-compile-air-a64-to-elf-full-prof"
                } else {
                    "xa-compile-air-m4b-elf-full-prof"
                }
            ],
            in_flags,
            vec!["--args", xac_air_full_prof_args(opts)],
            tail_2
        ) } else { (if al_truthy(&(opts.get("o2"))) { append(
            vec![
                compiler,
                "--call",
                if al_truthy(&(is_a64)) {
                    "xa-compile-air-a64-to-elf-o2"
                } else {
                    "xa-compile-air-m4b-elf-o2"
                }
            ],
            in_flags,
            tail_2
        ) } else { append(
            vec![
                compiler,
                "--call",
                if al_truthy(&(is_a64)) {
                    "xa-compile-air-a64-to-elf-packed"
                } else {
                    "xa-compile-air-m4b-elf-packed"
                }
            ],
            in_flags,
            tail_2
        ) }) }) });
        sys_exec(cmd, "")
    }
}

/// Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size.
// !caps: (!io !fs !exec !try)
pub fn xac_build_elf_as(opts: XacOpts, compiler: String, bin_path: String, bname: String, t0: i64, emit_ok: bool) -> i64 {
    let ex = xac_run_elf_compile(opts, compiler, bin_path);
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    if (!(rc == 0)) {
        xac_emit_build_fail(opts, out, err, rc, "compiler failed", t0)
    } else {
        let st = xac_try_lstat(bin_path);
        if (st.is_none() ||
            al_truthy(&(nth(3, st))) ||
            (!((nth(2, st) & 61440) == 32768)) ||
            (nth(0, st) <= 0)) {
            if al_truthy(&(opts.get("json"))) {
                xac_emit_json_err("compile", xac_pick_err_msg(out, err, "compiler produced no output"), 1, t0)
            } else {
                xac_forward_io(out, err);
                xac_err("compiler produced no output")
            }
        } else {
            xac_finish_build_sized(opts, bin_path, bname, err, t0, emit_ok, nth(0, st))
        }
    }
}

/// Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label.
// !caps: (!io !fs !exec !try)
pub fn xac_build_elf(opts: XacOpts, compiler: String, bin_path: String, t0: i64, emit_ok: bool) -> i64 {
    xac_build_elf_as(opts, compiler, bin_path, "x86-64", t0, emit_ok)
}

/// Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
/// (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
pub fn xac_fast_eligible_p(opts: XacOpts) -> bool {
    (
        (!opts.get("fast").is_none()) &&
        (
            (!al_truthy(&(xac_non_x64_target_p(opts)))) &&
            (
                (!al_truthy(&(xac_obj_mode_p(opts)))) &&
                (
                    opts.get("emit-air").is_none() &&
                    (
                        opts.get("emit-air-l").is_none() &&
                        (
                            opts.get("xao-cache").is_none() &&
                            (opts.get("gc-size").is_none() && opts.get("profile").is_none())
                        )
                    )
                )
            )
        )
    )
}

/// Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
pub fn xac_current_dir() -> Val {
    let r = xa_try(
        (|| {
            sys_getcwd()
        })
    );
    if (al_eq(al_at(r, 0), sym("ok")) && al_truthy(&(xac_abs_path_p(al_at(r, 1))))) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Absolutize a relative path against the caller's working directory for daemon IPC requests.
pub fn xac_caller_path(cwd: Val, path: String) -> String {
    if al_truthy(&(xac_abs_path_p(path))) {
        path
    } else {
        xac_path_join(cwd, path)
    }
}

/// Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
/// Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
/// `xa-compile-air-m4b-*` entries.
// !caps: (!fs !exec !try)
pub fn xac_try_build_fast(opts: XacOpts, compiler: String, bin_path: String) -> bool {
    let man = opts.get("manifest");
    let src = (if al_truthy(&(man)) { man } else { opts.get("file") });
    let cwd = xac_current_dir();
    let caps = al_map_get_or(opts, "caps", "all");
    let trace = opts.get("trace");
    if (cwd.is_none() ||
        al_truthy(&(xac_has_bad_ctrl_p(src))) ||
        al_truthy(&(xac_has_bad_ctrl_p(cwd))) ||
        al_truthy(&(xac_has_bad_ctrl_p(bin_path))) ||
        al_truthy(&(xac_has_bad_ctrl_p(caps))) ||
        al_truthy(&(xac_has_bad_ctrl_p(trace)))) {
        None
    } else {
        let endpoint = xac_daemon_client_endpoint(opts, compiler);
        if head(endpoint).is_none() {
            None
        } else {
            let sock = head(tail(endpoint));
            let fingerprint = tail(tail(endpoint));
            if (!(al_truthy(&(xac_daemon_matches_p(sock, fingerprint))))) {
                None
            } else {
                let no_tc_part = (if al_truthy(&(opts.get("no-typecheck"))) { " t" } else { (if al_truthy(&(opts.get("strict-types"))) { " strict" } else { " nil" }) });
                let shk = opts.get("no-shake").is_none();
                let req = bytes_concat(
                    vec![
                        "(compile-v2 ",
                        xac_lisp_str(xac_caller_path(cwd, src)),
                        " ",
                        xac_lisp_str(xac_caller_path(cwd, bin_path)),
                        " ",
                        xac_lisp_str(caps),
                        " ",
                        (if al_truthy(&(shk)) { "t" } else { "nil" }),
                        " t ",
                        (if al_truthy(&(opts.get("o2"))) { "t" } else { "nil" }),
                        " ",
                        (if al_truthy(&(opts.get("check-contracts"))) { "t" } else { "nil" }),
                        " ",
                        (if al_truthy(&(trace)) { xac_lisp_str(trace) } else { "nil" }),
                        " ",
                        (if al_truthy(&(man)) { "t" } else { "nil" }),
                        " nil ",
                        xac_lisp_str(fingerprint),
                        " ",
                        xac_lisp_str(cwd),
                        no_tc_part,
                        ")"
                    ]
                );
                let res = xac_ux_rpc(sock, req, "30s", "30000");
                if al_truthy(&(head(res))) {
                    if al_truthy(&(xac_starts_with_p(tail(res), "OK "))) {
                        xac_regular_file_p(bin_path)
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

/// Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
/// ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
// !caps: !exec
pub fn xac_resolve_ext_bin(name: String) -> String {
    let sh_cmd = concat(xac_sh_trust_fns(), "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac");
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
    let p = (if (head(ex) == 0) { head(tail(ex)) } else { "" });
    if (p.len() > 0) {
        p
    } else {
        name
    }
}

/// Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
/// applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
// !caps: (!io !fs !exec !try)
pub fn xac_run_built(opts: XacOpts, bin_path: String, tmp_bin: bool, used_backend: String, t0: i64) -> i64 {
    let run_fn = opts.get("run");
    let acr_auto_run = if al_truthy(&(opts.get("acr"))) {
        (if al_truthy(&(tmp_bin)) { run_fn.is_none() } else { None })
    } else {
        None
    };
    if (run_fn.is_none() && (!al_truthy(&(acr_auto_run)))) {
        if al_truthy(&(tmp_bin)) {
            xac_safe_unlink(bin_path);
        }
        0
    } else {
        let need_qemu = if al_truthy(&(opts.get("acr"))) {
            if al_truthy(&(xac_a64_target_p(opts))) {
                (!al_truthy(&(xac_jit_host_a64_p())))
            } else {
                None
            }
        } else {
            None
        };
        let qbin = (if al_truthy(&(need_qemu)) { xac_jit_find_qemu() } else { None });
        if (al_truthy(&(need_qemu)) && qbin.is_none()) {
            if al_truthy(&(tmp_bin)) {
                xac_safe_unlink(bin_path);
            }
            xac_err_opts(opts, "run", "--acr --target aarch64-linux execution requires qemu-aarch64 (not found)", 1, t0)
        } else {
            let exe_path = (if al_truthy(&(need_qemu)) { xac_jit_abs_comp(bin_path) } else { xac_explicit_path(bin_path) });
            let base_cmd = (if run_fn.is_none() { vec![exe_path] } else { vec![exe_path, "--call", run_fn] });
            let cmd0 = xac_append_run_flags(base_cmd, opts);
            let cmd1 = (if al_truthy(&(need_qemu)) { cons(qbin, cmd0) } else { cmd0 });
            let acr_w = opts.get("acr-workers");
            let cmd = if (!acr_w.is_none()) {
                cons(
                    "/bin/sh",
                    cons(
                        "-c",
                        cons(
                            "ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"",
                            cons("alien-acr", cons(acr_w, cmd1))
                        )
                    )
                )
            } else {
                cmd1
            };
            let ex = sys_exec(cmd, "");
            let rc = nth(0, ex);
            let out = nth(1, ex);
            let err = nth(2, ex);
            let nrc = xac_norm_rc(rc);
            if al_truthy(&(opts.get("json"))) {
                if (rc == 0) {
                    print(
                        bytes_concat(
                            vec![
                                "{\"ok\":true,\"stage\":\"run\",\"bin\":",
                                xac_json_str((if al_truthy(&(tmp_bin)) { "" } else { bin_path })),
                                ",\"backend\":",
                                xac_json_str(used_backend),
                                ",\"stdout\":",
                                xac_json_str(out),
                                ",\"stderr\":",
                                xac_json_str(err),
                                ",\"rc\":0,\"ms\":",
                                xac_format_ms((sys_time_ns() - t0)),
                                "}"
                            ]
                        )
                    );
                } else {
                    xac_emit_json_err("run", xac_pick_err_msg(out, err, "program exited with non-zero status"), nrc, t0);
                }
            } else {
                xac_forward_io(out, err);
            }
            if al_truthy(&(tmp_bin)) {
                xac_safe_unlink(bin_path);
            }
            nrc
        }
    }
}

/// Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64.
pub fn xac_acr_obj_target_p(opts: XacOpts) -> bool {
    al_or(
        xac_apple_target_p(opts),
        || al_or(
            xac_android_target_p(opts),
            || if al_truthy(&(xac_effective_lib_p(opts))) {
                (if (xac_target_name(opts) == "x86-64-linux") { true } else { xac_a64_target_p(opts) })
            } else {
                None
            }
        )
    )
}

/// Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android).
pub fn xac_acr_obj_kind(opts: XacOpts) -> String {
    if al_truthy(&(xac_apple_target_p(opts))) {
        "a Mach-O"
    } else {
        "an ELF64"
    }
}

/// Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
/// Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
/// object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
pub fn xac_apple_acr_obj_argv(opts: XacOpts, compiler: String, obj_path: String) -> XacStrList {
    let entry = if ((xac_target_name(opts) == "x86-64-linux-android") || (xac_target_name(opts) == "x86-64-linux")) {
        "xa-acr-compile-x64-obj-cli"
    } else {
        "xa-acr-compile-a64-obj-cli"
    };
    let r0 = reverse(vec![compiler, "--call", entry, "--", "--target", xac_target_name(opts), "--out-obj", obj_path]);
    let r1 = xac_push_opt_flag(r0, "--lib", xac_effective_lib_p(opts));
    let r2 = xac_push_opt_kv(r1, "--lib-prefix", opts.get("lib-prefix"));
    let r2a = xac_push_opt_kv(r2, "--gc-size", opts.get("gc-size"));
    let r2b = xac_push_opt_kv(r2a, "--emit-header", opts.get("emit-header"));
    let r2c = xac_push_opt_kv(r2b, "--emit-modulemap", opts.get("emit-modulemap"));
    let r3 = cons((if al_truthy(&(opts.get("o2"))) { "-O2" } else { "-O1" }), r2c);
    let r4 = xac_push_opt_kv(r3, "--file", opts.get("file"));
    reverse(r4)
}

/// Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission).
pub fn xac_obj_compile_argv(opts: XacOpts, compiler: String, obj_path: String) -> XacStrList {
    if (al_truthy(&(opts.get("acr"))) && al_truthy(&(xac_acr_obj_target_p(opts)))) {
        xac_apple_acr_obj_argv(opts, compiler, obj_path)
    } else {
        xac_stock_obj_compile_argv(opts, compiler, obj_path)
    }
}

/// Build the stock-runtime compiler argv for --out-obj compilation.
pub fn xac_stock_obj_compile_argv(opts: XacOpts, compiler: String, obj_path: String) -> XacStrList {
    let r0 = reverse(
        vec![
            compiler,
            "--call",
            "xa-compile-air-obj-cli",
            "--",
            "--target",
            xac_target_name(opts),
            "--out-obj",
            obj_path
        ]
    );
    let r1 = xac_push_opt_flag(r0, "--lib", xac_effective_lib_p(opts));
    let r2 = xac_push_opt_kv(r1, "--lib-prefix", opts.get("lib-prefix"));
    let r3a = xac_push_opt_kv(r2, "--emit-header", opts.get("emit-header"));
    let r3 = xac_push_opt_kv(r3a, "--emit-modulemap", opts.get("emit-modulemap"));
    let r4 = xac_push_opt_kv(r3, "--minos", opts.get("minos"));
    let r5 = xac_push_opt_kv(r4, "--sdk-version", opts.get("sdk-version"));
    let r5a = xac_push_opt_kv(r5, "--gc-size", opts.get("gc-size"));
    let r6 = cons((if al_truthy(&(opts.get("o2"))) { "-O2" } else { "-O1" }), r5a);
    let r7 = xac_push_opt_kv(r6, "--caps", opts.get("caps"));
    let r8 = (if al_truthy(&(opts.get("no-typecheck"))) { cons("--no-typecheck", r7) } else { (if al_truthy(&(opts.get("strict-types"))) { cons("--strict-types", r7) } else { r7 }) });
    let r9 = cons((if al_truthy(&(opts.get("no-shake"))) { "--no-shake" } else { "--shake" }), r8);
    let r10 = xac_push_opt_flag(r9, "--check-contracts", opts.get("check-contracts"));
    let r10a = xac_push_opt_flag(r10, "--a64-lse", (!opts.get("a64-lse").is_none()));
    let man = opts.get("manifest");
    let r11 = if (!man.is_none()) {
        xac_push_opt_kv(r10a, "--aln-manifest", man)
    } else {
        xac_push_opt_kv(r10a, "--file", opts.get("file"))
    };
    reverse(r11)
}

/// Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l").
pub fn xac_prefix_link_args_loop(items: XacStrList, pfx: String, acc: XacStrList) -> XacStrList {
    if items.is_none() {
        acc
    } else {
        xac_prefix_link_args_loop(tail(items), pfx, cons(concat(pfx, head(items)), acc))
    }
}

/// Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil.
// !caps: (!fs-ro !exec !try)
pub fn xac_find_host_bin(name: String) -> Val {
    xac_jit_find_qemu_one(name)
}

/// Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang).
pub fn xac_android_clang_name(opts: XacOpts) -> String {
    let arch = (if (opts.get("target") == "x86-64-linux-android") { "x86_64" } else { "aarch64" });
    concat(arch, "-linux-android", xac_android_api(opts), "-clang")
}

/// Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil.
// !caps: (!fs-ro !exec !try)
pub fn xac_ndk_env_probe(var: String, name: String) -> Val {
    let root = xac_getenv(var);
    if (root.is_none() || (root.len() == 0) || (!al_truthy(&(xac_abs_path_p(root))))) {
        None
    } else {
        let p = xac_path_join(root, concat("toolchains/llvm/prebuilt/linux-x86_64/bin/", name));
        if (al_truthy(&(xac_regular_file_p(p))) && al_truthy(&(xac_executable_p(p)))) {
            p
        } else {
            None
        }
    }
}

/// Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs.
// !caps: (!fs-ro !exec !try)
pub fn xac_find_android_clang(opts: XacOpts) -> Val {
    let name = xac_android_clang_name(opts);
    let p1 = xac_ndk_env_probe("ANDROID_NDK_HOME", name);
    let p2 = (if p1.is_none() { xac_ndk_env_probe("ANDROID_NDK_ROOT", name) } else { p1 });
    let p3 = (if p2.is_none() { xac_ndk_env_probe("ANDROID_NDK", name) } else { p2 });
    if p3.is_none() {
        xac_find_host_bin(name)
    } else {
        p3
    }
}

/// Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil.
// !caps: (!fs-ro !exec !try)
pub fn xac_find_win_linker() -> Val {
    let l1 = xac_find_host_bin("lld-link");
    if l1.is_none() {
        xac_find_host_bin("link.exe")
    } else {
        l1
    }
}

/// Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table).
pub fn xac_llvm_ar_path_p(p: String) -> bool {
    (string_find(p, "llvm-ar", 0) >= 0)
}

/// Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
/// llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
// !caps: (!fs-ro !exec !try)
pub fn xac_find_apple_ar() -> Val {
    let ev = xac_getenv("LLVM_AR");
    let p1 = if (stringp(ev) &&
            al_truthy(&(xac_abs_path_p(ev))) &&
            al_truthy(&(xac_llvm_ar_path_p(ev))) &&
            al_truthy(&(xac_regular_file_p(ev))) &&
            al_truthy(&(xac_executable_p(ev)))) {
        ev
    } else {
        None
    };
    let p2 = (if p1.is_none() { xac_find_host_bin("llvm-ar") } else { p1 });
    if (p2.is_none() && al_truthy(&(xac_host_darwin_p()))) {
        xac_find_host_bin("ar")
    } else {
        p2
    }
}

/// Return the active link mode label (link-staticlib, link-shared, link-exe) or nil.
pub fn xac_link_mode(opts: XacOpts) -> Val {
    if (!opts.get("link-staticlib").is_none()) {
        "link-staticlib"
    } else if (!opts.get("link-shared").is_none()) {
        "link-shared"
    } else if (!opts.get("link-exe").is_none()) {
        "link-exe"
    } else {
        None
    }
}

/// Shell-quote each argv entry in order for a copy-pasteable diagnostic command line.
pub fn xac_argv_quote_loop(argv: XacStrList, acc: XacStrList) -> XacStrList {
    if argv.is_none() {
        reverse(acc)
    } else {
        xac_argv_quote_loop(tail(argv), cons(xac_sh_quote(head(argv)), acc))
    }
}

/// Render an argv list as a single shell-quoted command line for diagnostics.
pub fn xac_argv_to_cmdline(argv: XacStrList) -> String {
    string_join(xac_argv_quote_loop(argv, None), " ")
}

/// Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
/// Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
// !caps: (!fs-ro !exec !try)
pub fn xac_preflight_link_tool(opts: XacOpts) -> XacResult<Val> {
    let mode = xac_link_mode(opts);
    let tgt = xac_target_name(opts);
    let dest = al_or(opts.get("link-exe"), || al_or(opts.get("link-shared"), || opts.get("link-staticlib")));
    if mode.is_none() {
        cons(true, None)
    } else if ((mode == "link-staticlib") && al_truthy(&(xac_apple_target_p(opts)))) {
        let ar = xac_find_apple_ar();
        if ar.is_none() {
            cons(
                None,
                concat("--link-staticlib for ", tgt, " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):", " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: ", xac_argv_to_cmdline(xac_build_host_link_argv(opts, "llvm-ar", "<staged>/out.o", dest)))
            )
        } else {
            cons(true, ar)
        }
    } else if (mode == "link-staticlib") {
        let ar = xac_find_host_bin("ar");
        if ar.is_none() {
            cons(None, "--link-staticlib requires host archiver 'ar' (not found on PATH)")
        } else {
            cons(true, ar)
        }
    } else if al_truthy(&(xac_android_target_p(opts))) {
        let name = xac_android_clang_name(opts);
        let cl = xac_find_android_clang(opts);
        if cl.is_none() {
            cons(
                None,
                concat("--", mode, " for ", tgt, " requires Android NDK clang '", name, "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);", " exact command: ", xac_argv_to_cmdline(xac_build_host_link_argv(opts, name, "<staged>/out.o", dest)))
            )
        } else {
            cons(true, cl)
        }
    } else if al_truthy(&(xac_windows_target_p(opts))) {
        let ln = xac_find_win_linker();
        if ln.is_none() {
            cons(
                None,
                concat("--", mode, " for ", tgt, " requires lld-link or link.exe (not found on PATH);", " exact command: ", xac_argv_to_cmdline(xac_build_host_link_argv(opts, "lld-link", "<staged>/out.obj", dest)))
            )
        } else {
            cons(true, ln)
        }
    } else {
        let cc = if al_truthy(&(xac_apple_target_p(opts))) {
            xac_find_apple_cc()
        } else {
            xac_find_host_bin("cc")
        };
        if cc.is_none() {
            cons(None, concat("--", mode, " requires host C compiler 'cc' (not found on PATH)"))
        } else {
            cons(true, cc)
        }
    }
}

/// Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
/// `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
// local
// !caps: (!fs-ro !exec !try)
fn xac_find_apple_cc() -> Val {
    let ev = xac_getenv("CC");
    let hit = (if (ev.is_none() || (ev.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(ev)))) { None } else { (if al_truthy(&(xac_abs_path_p(ev))) { (if al_truthy(&(xac_jit_safe_exec_p(ev))) { ev } else { None }) } else { (if (string_find(ev, "/", 0) >= 0) { None } else { xac_find_host_bin(ev) }) }) });
    if hit.is_none() {
        xac_find_host_bin("cc")
    } else {
        hit
    }
}

/// Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib).
pub fn xac_wrap_link_args_loop(items: XacStrList, pfx: String, sfx: String, acc: XacStrList) -> XacStrList {
    if items.is_none() {
        acc
    } else {
        xac_wrap_link_args_loop(tail(items), pfx, sfx, cons(concat(pfx, head(items), sfx), acc))
    }
}

/// Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object.
pub fn xac_build_win_link_argv(opts: XacOpts, tool: String, obj_path: String, out_path: String) -> XacStrList {
    let dir_args = xac_wrap_link_args_loop(al_map_get_or(opts, "link-dirs-rev", None), "/libpath:", "", None);
    let lib_args = xac_wrap_link_args_loop(al_map_get_or(opts, "link-libs-rev", None), "", ".lib", None);
    let sys_libs = vec!["kernel32.lib", "ws2_32.lib", "bcrypt.lib"];
    let head_2 = if (!opts.get("link-shared").is_none()) {
        vec![tool, "/nologo", "/dll", "/noentry", concat("/out:", out_path), obj_path]
    } else {
        vec![tool, "/nologo", "/subsystem:console", concat("/out:", out_path), obj_path]
    };
    append(
        head_2,
        dir_args,
        lib_args,
        sys_libs,
        (if (!opts.get("link-shared").is_none()) { None } else { vec!["libcmt.lib"] })
    )
}

/// Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
/// (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
pub fn xac_build_host_link_argv(opts: XacOpts, tool: String, obj_path: String, out_path: String) -> XacStrList {
    let dir_args = xac_prefix_link_args_loop(al_map_get_or(opts, "link-dirs-rev", None), "-L", None);
    let lib_args = xac_prefix_link_args_loop(al_map_get_or(opts, "link-libs-rev", None), "-l", None);
    let apple = xac_apple_target_p(opts);
    let android = xac_android_target_p(opts);
    if ((!opts.get("link-staticlib").is_none()) &&
        al_truthy(&(apple)) &&
        al_truthy(&(xac_llvm_ar_path_p(tool)))) {
        vec![tool, "rcsD", "--format=darwin", out_path, obj_path]
    } else if (!opts.get("link-staticlib").is_none()) {
        vec![tool, "rcs", out_path, obj_path]
    } else if al_truthy(&(xac_windows_target_p(opts))) {
        xac_build_win_link_argv(opts, tool, obj_path, out_path)
    } else if (!opts.get("link-shared").is_none()) {
        let head_2 = (if al_truthy(&(apple)) { append(vec![tool, "-dynamiclib"], xac_darwin_link_arch_args(opts), vec![obj_path]) } else { (if al_truthy(&(android)) { vec![tool, "-shared", obj_path] } else { vec![tool, "-shared", obj_path, "-pthread"] }) });
        append(
            head_2,
            dir_args,
            lib_args,
            (if al_truthy(&(android)) { vec!["-llog", "-o", out_path] } else { vec!["-o", out_path] })
        )
    } else {
        let head_2 = (if al_truthy(&(apple)) { append(vec![tool], xac_darwin_link_arch_args(opts), vec![obj_path]) } else { (if al_truthy(&(android)) { vec![tool, obj_path] } else { vec![tool, obj_path, "-pthread"] }) });
        append(
            head_2,
            dir_args,
            lib_args,
            vec!["-o", out_path],
            (if al_truthy(&(xac_darwin_target_p(opts))) { vec!["-lpthread", "-lm"] } else { None })
        )
    }
}

/// clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
/// ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
// local
fn xac_darwin_link_arch_args(opts: XacOpts) -> XacStrList {
    if al_truthy(&(xac_darwin_target_p(opts))) {
        vec!["-arch", "arm64", concat("-mmacosx-version-min=", al_map_get_or(opts, "minos", "14.0"))]
    } else {
        None
    }
}

/// Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm).
pub fn xac_staged_obj_name(opts: XacOpts) -> String {
    if al_truthy(&(xac_windows_target_p(opts))) {
        "out.obj"
    } else if al_truthy(&(xac_wasm_target_p(opts))) {
        "out.wasm"
    } else {
        "out.o"
    }
}

/// Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json).
// !caps: (!io !fs)
pub fn xac_echo_cross_link_cmd(opts: XacOpts, argv: XacStrList) -> Val {
    if (opts.get("json").is_none() &&
        opts.get("link-staticlib").is_none() &&
        (al_truthy(&(xac_android_target_p(opts))) || al_truthy(&(xac_windows_target_p(opts))))) {
        xac_write_stderr(concat("xa_cli: link: ", xac_argv_to_cmdline(argv), "\n"))
    } else {
        None
    }
}

/// Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
/// A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
// !caps: (!io !fs !exec !try)
pub fn xac_do_compile_obj(opts: XacOpts, compiler: String, t0: i64) -> i64 {
    if al_truthy(&(opts.get("darwin-tmp-link"))) {
        xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), dir(xac_mktemp_dir("xa_cli_bin"))(), {
            let rc = xac_do_compile_obj_at(map_put(opts, "link-exe", xac_path_join(dir, "a.out")), compiler, t0);
            xac_rm_temp_dir(dir);
            rc
        })
    } else {
        xac_do_compile_obj_at(opts, compiler, t0)
    }
}

/// `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
/// Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
// local
// !caps: (!io !fs !exec !try)
fn xac_do_compile_obj_at(opts: XacOpts, compiler: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), link_tool(xac_preflight_link_tool(opts))(), {
        let out_obj = opts.get("out-obj");
        let link_exe = opts.get("link-exe");
        let link_shared = opts.get("link-shared");
        let link_static = opts.get("link-staticlib");
        let dest = if al_truthy(&(out_obj)) {
            out_obj
        } else {
            if al_truthy(&(link_exe)) {
                link_exe
            } else {
                (if al_truthy(&(link_shared)) { link_shared } else { link_static })
            }
        };
        let tmp_link = (!opts.get("darwin-tmp-link").is_none());
        let will_run = if (!link_exe.is_none()) {
            if (!opts.get("run").is_none()) {
                true
            } else {
                (if al_truthy(&(tmp_link)) { (!opts.get("acr").is_none()) } else { None })
            }
        } else {
            None
        };
        let emit_ok = (if al_truthy(&(opts.get("json"))) { (!al_truthy(&(will_run))) } else { (if al_truthy(&(tmp_link)) { None } else { true }) });
        xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), tmp_dir(xac_build_staging_dir(dest))(), {
            let staged_obj = xac_path_join(tmp_dir, xac_staged_obj_name(opts));
            let cmd = xac_obj_compile_argv(opts, compiler, staged_obj);
            let ex = sys_exec(cmd, "");
            let rc = nth(0, ex);
            let out = nth(1, ex);
            let err = nth(2, ex);
            if (!(rc == 0)) {
                xac_rm_temp_dir(tmp_dir);
                xac_emit_build_fail(opts, out, err, rc, "compiler failed", t0)
            } else if (!al_truthy(&(xac_regular_file_p(staged_obj)))) {
                xac_rm_temp_dir(tmp_dir);
                if al_truthy(&(opts.get("json"))) {
                    xac_emit_json_err("compile", xac_pick_err_msg(out, err, "compiler produced no object output"), 1, t0)
                } else {
                    xac_forward_io(out, err);
                    xac_err("compiler produced no object output")
                }
            } else if (!out_obj.is_none()) {
                let pub_ok = sys_rename(staged_obj, out_obj);
                xac_rm_temp_dir(tmp_dir);
                if (!al_truthy(&(pub_ok))) {
                    xac_err_opts(opts, "compile", concat("could not publish output: ", out_obj), 1, t0)
                } else {
                    if al_truthy(&(emit_ok)) {
                        xac_emit_build_ok(opts, out_obj, "obj", err, t0);
                    }
                    0
                }
            } else {
                let staged_link = xac_path_join(tmp_dir, "out_linked");
                let lcmd = xac_build_host_link_argv(opts, link_tool, staged_obj, staged_link);
                let _echo = xac_echo_cross_link_cmd(opts, lcmd);
                let lex = sys_exec(lcmd, "");
                let lrc = nth(0, lex);
                let lout = nth(1, lex);
                let lerr = nth(2, lex);
                let bname = (if (!link_static.is_none()) { "link-staticlib" } else { (if (!link_shared.is_none()) { "link-shared" } else { "link-exe" }) });
                xac_safe_unlink(staged_obj);
                if (!(lrc == 0)) {
                    xac_rm_temp_dir(tmp_dir);
                    xac_emit_build_fail(opts, lout, lerr, lrc, concat(bname, " failed"), t0)
                } else if (!al_truthy(&(xac_regular_file_p(staged_link)))) {
                    xac_rm_temp_dir(tmp_dir);
                    if al_truthy(&(opts.get("json"))) {
                        xac_emit_json_err("compile", xac_pick_err_msg(lout, lerr, concat(bname, " produced no output")), 1, t0)
                    } else {
                        xac_forward_io(lout, lerr);
                        xac_err(concat(bname, " produced no output"))
                    }
                } else if (!(al_truthy(&(sys_rename(staged_link, dest))))) {
                    xac_rm_temp_dir(tmp_dir);
                    xac_err_opts(opts, "compile", concat("could not publish output: ", dest), 1, t0)
                } else {
                    xac_rm_temp_dir(tmp_dir);
                    if al_truthy(&(emit_ok)) {
                        xac_emit_build_ok(opts, dest, bname, lerr, t0);
                    }
                    if al_truthy(&(will_run)) {
                        xac_run_built(opts, dest, tmp_link, bname, t0)
                    } else {
                        0
                    }
                }
            }
        })
    })
}

/// Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err).
// local
// !caps: (!fs !exec !try)
fn xac_alloc_build_stage(opts: XacOpts, destination: Val, xao_destination: Val) -> XacResult<Val> {
    if al_truthy(&(xao_destination)) {
        cons(true, vec![None, None])
    } else if ((!destination.is_none()) &&
        opts.get("xao-cache").is_none() &&
        (!al_truthy(&(xac_fast_eligible_p(opts))))) {
        let stage_dir = xac_dirname(destination);
        let sf = xac_alloc_staging_file(stage_dir, "");
        if (pairp(sf) && al_eq(head(sf), sym("file"))) {
            cons(true, vec![None, tail(sf)])
        } else {
            let dr = xac_build_staging_dir(destination);
            if al_truthy(&(head(dr))) {
                cons(true, vec![tail(dr), None])
            } else {
                dr
            }
        }
    } else {
        let dr = xac_build_staging_dir(destination);
        if al_truthy(&(head(dr))) {
            cons(true, vec![tail(dr), None])
        } else {
            dr
        }
    }
}

/// Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it.
// !caps: (!io !fs !net !exec !try)
pub fn xac_do_compile_with(opts: XacOpts, compiler: String, self_dir: String, t0: i64) -> i64 {
    if al_truthy(&(xac_obj_mode_p(opts))) {
        xac_do_compile_obj(opts, compiler, t0)
    } else {
        let destination = opts.get("bin");
        let xao_destination = (if al_truthy(&(opts.get("xao-cache"))) { destination } else { None });
        xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (stage(xac_alloc_build_stage(opts, destination, xao_destination)))(), {
            let tmp_dir = al_at(stage, 0);
            let staged_file = al_at(stage, 1);
            let staged = if al_truthy(&(xao_destination)) {
                xao_destination
            } else {
                (if al_truthy(&(staged_file)) { staged_file } else { xac_path_join(tmp_dir, "out_bin") })
            };
            let fast_staged = (if al_truthy(&(tmp_dir)) { xac_path_join(tmp_dir, "out_fast") } else { None });
            let will_run = if (!opts.get("run").is_none()) {
                true
            } else {
                (if al_truthy(&(opts.get("acr"))) { destination.is_none() } else { None })
            };
            let emit_ok = (if al_truthy(&(opts.get("json"))) { (!al_truthy(&(will_run))) } else { (if (al_truthy(&(opts.get("acr"))) && destination.is_none()) { None } else { true }) });
            let res = (if (al_truthy(&(opts.get("acr"))) && opts.get("acr-fastpath").is_none()) { {
                let bname = (if al_truthy(&(xac_a64_target_p(opts))) { "acr-a64" } else { "acr" });
                cons(xac_build_elf_as(opts, compiler, staged, bname, t0, emit_ok), bname)
            } } else { (if al_truthy(&(opts.get("xao-cache"))) { cons(xac_build_xao(opts, compiler, self_dir, staged, t0, emit_ok), "xao") } else { (if al_truthy(&(xac_a64_target_p(opts))) { cons(xac_build_elf_as(opts, compiler, staged, "aarch64", t0, emit_ok), "aarch64") } else { (if (al_truthy(&(xac_fast_eligible_p(opts))) &&
                al_truthy(&(xac_try_build_fast(opts, compiler, fast_staged)))) { cons(xac_finish_build(opts, fast_staged, "daemon", "", t0, emit_ok), "daemon") } else { cons(xac_build_elf(opts, compiler, staged, t0, emit_ok), "x86-64") }) }) }) });
            let brc = head(res);
            let used_backend = tail(res);
            if (brc == -2) {
                let xfiles = opts.get("xao-files");
                let fb_file = (if pairp(xfiles) { head(xfiles) } else { opts.get("file") });
                let fb_opts = map_put(map_del(map_del(map_del(map_del(opts, "xao-cache"), "auto-xao"), "xao-files"), "xao-nan-fallback"), "file", fb_file);
                if (!tmp_dir.is_none()) {
                    xac_rm_temp_dir(tmp_dir);
                } else if (!staged_file.is_none()) {
                    let _ = xa_try(
                        (|| {
                            sys_unlink(staged_file)
                        })
                    );
                    None;
                }
                xac_do_compile_with(fb_opts, compiler, self_dir, t0)
            } else {
                let run_path = if al_truthy(&(destination)) {
                    destination
                } else {
                    (if (used_backend == "daemon") { fast_staged } else { staged })
                };
                let rc = if (brc == 0) {
                    xac_run_built(opts, run_path, destination.is_none(), used_backend, t0)
                } else {
                    brc
                };
                if (!tmp_dir.is_none()) {
                    xac_rm_temp_dir(tmp_dir);
                } else if ((!staged_file.is_none()) && (!(brc == 0))) {
                    let _ = xa_try(
                        (|| {
                            sys_unlink(staged_file)
                        })
                    );
                    None;
                }
                rc
            }
        })
    }
}

/// Remove the temporary optimized source file and temp directory produced by alien-opt.
// !caps: (!fs !exec !try)
pub fn xac_cleanup_opt_pair(opt_pair: Val) -> Val {
    if (!opt_pair.is_none()) {
        xac_safe_unlink(tail(opt_pair));
        xac_rm_temp_dir(head(opt_pair))
    } else {
        None
    }
}

/// Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction.
// !caps: (!io !fs !exec !try)
pub fn xac_run_egraph_opt(opts: XacOpts, self_dir: String, src_path: String) -> XacResult<Val> {
    xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))), {
        let tmp_opt = xac_path_join(tmp_dir, "opt.aln");
        let laws_p = opts.get("opt-laws");
        let want_stats = opts.get("opt-stats");
        let r0 = reverse(vec![opt_bin, "--file", src_path, "--out", tmp_opt]);
        let r1 = (if want_stats.is_none() { r0 } else { xac_push_opt_flag(r0, "--stats", true) });
        let r2 = (if laws_p.is_none() { r1 } else { xac_push_opt_kv(r1, "--laws", laws_p) });
        let cmd = reverse(r2);
        let ex = sys_exec(cmd, "");
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        if (!(rc == 0)) {
            xac_rm_temp_dir(tmp_dir);
            if opts.get("json").is_none() {
                xac_forward_io(out, err);
            }
            cons(
                None,
                if al_truthy(&(opts.get("json"))) {
                    xac_pick_err_msg(out, err, "alien-opt failed")
                } else {
                    "alien-opt failed"
                }
            )
        } else {
            if opts.get("json").is_none() {
                if al_truthy(&(want_stats)) {
                    xac_write_stdout(out);
                }
                xac_write_stderr(err);
            }
            cons(true, cons(tmp_dir, tmp_opt))
        }
    })
}

/// Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags.
// !caps: (!io !fs !exec !try)
pub fn xac_run_lean_on(opts: XacOpts, self_dir: String, src_path: String, orig_path: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "lean", e, 1, t0)), (lean_bin(xac_resolve_lean_bin(opts, self_dir)))(), {
        let out_p = opts.get("lean-out");
        let mod_p = opts.get("lean-module");
        let stats_p = opts.get("stats");
        let r0 = reverse(vec![lean_bin, "--file", src_path]);
        let r1 = (if out_p.is_none() { r0 } else { xac_push_opt_kv(r0, "--out", out_p) });
        let r2 = (if mod_p.is_none() { r1 } else { xac_push_opt_kv(r1, "--module", mod_p) });
        let r3 = (if stats_p.is_none() { r2 } else { xac_push_opt_flag(r2, "--stats", true) });
        let cmd = reverse(r3);
        let ex = sys_exec(cmd, "");
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let nrc = xac_norm_rc(rc);
        if al_truthy(&(opts.get("json"))) {
            if (rc == 0) {
                print(
                    bytes_concat(
                        vec![
                            "{\"ok\":true,\"stage\":\"lean\",\"file\":",
                            xac_json_str(orig_path),
                            ",\"stdout\":",
                            xac_json_str(out),
                            ",\"stderr\":",
                            xac_json_str(err),
                            ",\"rc\":0,\"ms\":",
                            xac_format_ms((sys_time_ns() - t0)),
                            "}"
                        ]
                    )
                );
                0
            } else {
                xac_emit_json_err("lean", xac_pick_err_msg(out, err, "alien-lean failed"), nrc, t0)
            }
        } else {
            xac_forward_io(out, err);
            nrc
        }
    })
}

/// Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4.
// !caps: (!io !fs !exec !try)
pub fn xac_do_lean(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let file_p = opts.get("file");
    if al_truthy(&(opts.get("no-typecheck"))) {
        xac_err_opts(opts, "lean", "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)", 1, t0)
    } else if al_truthy(&(xac_non_x64_target_p(opts))) {
        xac_err_opts(opts, "lean", concat("--lean does not support --target ", opts.get("target")), 1, t0)
    } else if file_p.is_none() {
        xac_err_opts(opts, "lean", "--lean requires --file <path>", 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, "lean", concat("input file not found: ", file_p), 1, t0)
    } else {
        xac_let_tagged(e(xac_err_opts(opts, "lean", e, 1, t0)), sym("bundled"), work_path0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e(
            {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "lean", e, 1, t0)
            }
        ), sym("expanded"), work_path, mpair, xac_maybe_expand_macros(opts, self_dir, work_path0, bpair), if al_truthy(&(opts.get("opt"))) {
            xac_let_ok_with(e(
                {
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    xac_err_opts(opts, "opt", e, 1, t0)
                }
            ), (opt_pair(xac_run_egraph_opt(opts, self_dir, work_path)))(), {
                let rc = xac_run_lean_on(opts, self_dir, tail(opt_pair), file_p, t0);
                xac_cleanup_opt_pair(opt_pair);
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                rc
            })
        } else {
            {
                let rc = xac_run_lean_on(opts, self_dir, work_path, file_p, t0);
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                rc
            }
        }))
    }
}

/// Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax.
// !caps: (!io !fs !exec !try)
pub fn xac_run_render_on(opts: XacOpts, self_dir: String, src_path: String, orig_path: String, t0: i64) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "render", e, 1, t0)), (render_bin(xac_resolve_render_bin(opts, self_dir)))(), {
        let lang_p = opts.get("render");
        let out_p = opts.get("lean-out");
        let ann_p = opts.get("annotate");
        let stats_p = opts.get("stats");
        let r0 = reverse(vec![render_bin, "--file", src_path, "--lang", lang_p]);
        let r1 = (if out_p.is_none() { r0 } else { xac_push_opt_kv(r0, "--out", out_p) });
        let r2 = (if ann_p.is_none() { r1 } else { xac_push_opt_flag(r1, "--annotate", true) });
        let r3 = (if stats_p.is_none() { r2 } else { xac_push_opt_flag(r2, "--stats", true) });
        let cmd = reverse(r3);
        let ex = sys_exec(cmd, "");
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let nrc = xac_norm_rc(rc);
        if al_truthy(&(opts.get("json"))) {
            if (rc == 0) {
                print(
                    bytes_concat(
                        vec![
                            "{\"ok\":true,\"stage\":\"render\",\"file\":",
                            xac_json_str(orig_path),
                            ",\"lang\":",
                            xac_json_str(lang_p),
                            ",\"stdout\":",
                            xac_json_str(out),
                            ",\"stderr\":",
                            xac_json_str(err),
                            ",\"rc\":0,\"ms\":",
                            xac_format_ms((sys_time_ns() - t0)),
                            "}"
                        ]
                    )
                );
                0
            } else {
                xac_emit_json_err("render", xac_pick_err_msg(out, err, "alien-render failed"), nrc, t0)
            }
        } else {
            xac_forward_io(out, err);
            nrc
        }
    })
}

/// Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax.
// !caps: (!io !fs !exec !try)
pub fn xac_do_render(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let file_p = opts.get("file");
    if al_truthy(&(xac_non_x64_target_p(opts))) {
        xac_err_opts(opts, "render", concat("--render does not support --target ", opts.get("target")), 1, t0)
    } else if file_p.is_none() {
        xac_err_opts(opts, "render", "--render requires --file <path>", 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, "render", concat("input file not found: ", file_p), 1, t0)
    } else {
        xac_let_tagged(e(xac_err_opts(opts, "render", e, 1, t0)), sym("bundled"), work_path0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e(
            {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "render", e, 1, t0)
            }
        ), sym("expanded"), work_path, mpair, xac_maybe_expand_macros(opts, self_dir, work_path0, bpair), if al_truthy(&(opts.get("opt"))) {
            xac_let_ok_with(e(
                {
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    xac_err_opts(opts, "opt", e, 1, t0)
                }
            ), (opt_pair(xac_run_egraph_opt(opts, self_dir, work_path)))(), {
                let rc = xac_run_render_on(opts, self_dir, tail(opt_pair), file_p, t0);
                xac_cleanup_opt_pair(opt_pair);
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                rc
            })
        } else {
            {
                let rc = xac_run_render_on(opts, self_dir, work_path, file_p, t0);
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                rc
            }
        }))
    }
}

/// Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking).
// !caps: (!fs-ro !try)
pub fn xac_path_not_regular_p(path: Val) -> bool {
    if path.is_none() {
        true
    } else {
        if (path.len() == 0) {
            true
        } else {
            al_or(xac_has_bad_ctrl_p(path), || (!al_truthy(&(xac_lstat_regular_p(path)))))
        }
    }
}

/// Tail-recursively replace every occurrence of needle in text with repl.
pub fn xac_replace_all_loop(text: String, needle: String, repl: String, pos: i64, acc: XacStrList) -> String {
    let hit = string_find(text, needle, pos);
    if (hit < 0) {
        bytes_concat(reverse(cons((&text[pos..text.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else {
        xac_replace_all_loop(text, needle, repl, al_wrap((hit + needle.len())), cons(
            repl,
            cons((&text[pos..hit] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        ))
    }
}

/// Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics.
pub fn xac_replace_all(text: String, needle: String, repl: String) -> String {
    if ((needle.len() == 0) || (needle == repl)) {
        text
    } else {
        xac_replace_all_loop(text, needle, repl, 0, None)
    }
}

/// Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles.
// !caps: (!io !fs !exec !try)
pub fn xac_do_fmt(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let file_p = opts.get("file");
    let orig_p = xac_orig_label(opts, "file");
    let in_place = opts.get("fmt-in-place");
    let check_only = opts.get("fmt-check");
    if file_p.is_none() {
        xac_err_opts(opts, "fmt", "--fmt requires --file <path>", 1, t0)
    } else if (al_truthy(&(in_place)) && al_truthy(&(check_only))) {
        xac_err_opts(opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1, t0)
    } else if (al_truthy(&(in_place)) && (!opts.get("orig-file").is_none())) {
        xac_err_opts(opts, "fmt", "--fmt-in-place requires a regular file path (not a pipe/fd stream)", 1, t0)
    } else if (al_truthy(&(in_place)) && al_truthy(&(xac_path_not_regular_p(file_p)))) {
        xac_err_opts(opts, "fmt", concat("--fmt-in-place refuses to overwrite symlink or non-regular file: ", orig_p), 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, "fmt", concat("input file not found: ", orig_p), 1, t0)
    } else {
        let fres = xac_resolve_fmt_bin(opts, self_dir);
        if head(fres).is_none() {
            xac_err_opts(opts, "fmt", tail(fres), 1, t0)
        } else {
            let fmt_bin = tail(fres);
            let r0 = vec![fmt_bin];
            let r1 = (if al_truthy(&(in_place)) { cons("-i", r0) } else { r0 });
            let r2 = (if al_truthy(&(check_only)) { cons("--check", r1) } else { r1 });
            let r3 = (if al_truthy(&(opts.get("no-letstar"))) { cons("--no-letstar", r2) } else { r2 });
            let r4 = (if al_truthy(&(opts.get("no-thread"))) { cons("--no-thread", r3) } else { r3 });
            let r5 = (if al_truthy(&(opts.get("no-cond"))) { cons("--no-cond", r4) } else { r4 });
            let r6 = (if al_truthy(&(opts.get("no-and"))) { cons("--no-and", r5) } else { r5 });
            let cmd = reverse(cons(file_p, cons("--", r6)));
            let ex = sys_exec(cmd, "");
            let rc = nth(0, ex);
            let out = xac_replace_all(nth(1, ex), file_p, orig_p);
            let err = xac_replace_all(nth(2, ex), file_p, orig_p);
            let nrc = xac_norm_rc(rc);
            if al_truthy(&(opts.get("json"))) {
                if (rc == 0) {
                    print(
                        bytes_concat(
                            vec![
                                "{\"ok\":true,\"stage\":\"fmt\",\"file\":",
                                xac_json_str(orig_p),
                                ",\"in_place\":",
                                (if al_truthy(&(in_place)) { "true" } else { "false" }),
                                ",\"check\":",
                                (if al_truthy(&(check_only)) { "true" } else { "false" }),
                                ",\"stdout\":",
                                xac_json_str(out),
                                ",\"stderr\":",
                                xac_json_str(err),
                                ",\"rc\":0,\"ms\":",
                                xac_format_ms((sys_time_ns() - t0)),
                                "}"
                            ]
                        )
                    );
                    0
                } else {
                    xac_emit_json_err("fmt", xac_pick_err_msg(out, err, "alien-fmt failed"), nrc, t0)
                }
            } else {
                xac_forward_io(out, err);
                nrc
            }
        }
    }
}

/// Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects).
// !caps: (!fs-ro !exec !try)
pub fn xac_ensure_bundle_cached(xao_dir: Val, bundle_src: String) -> XacResult<String> {
    if (xao_dir.is_none() || (xao_dir.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(xao_dir)))) {
        cons(None, "invalid --xao-cache path")
    } else {
        let shit = xac_path_symlink_hit(xao_dir);
        if (!shit.is_none()) {
            cons(None, concat("Security error: refusing symlinked --xao-cache path: ", shit))
        } else {
            let script = concat("set -eu; PATH=/usr/bin:/bin; umask 077; ", xac_sh_portable_fns(), "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; ", "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); ", "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; ", "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; ", "parent=$directory; while :; do ", "if [ -e \"$parent\" ]; then ", "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; ", "mode=$(st %a -- \"$parent\"); ", "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; ", "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; ", "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; ", "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; ", "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; ", "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; ", "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\"");
            let phys = xac_realpath_missing(xao_dir);
            let ex = if stringp(phys) {
                sys_exec(vec!["/bin/sh", "-c", script, "_", xao_dir, phys], bundle_src)
            } else {
                vec![1, "", ""]
            };
            if (head(ex) == 0) {
                cons(true, head(tail(ex)))
            } else {
                cons(None, concat("Cannot prepare source bundle in private XAO cache: ", xao_dir))
            }
        }
    }
}

/// Return true iff source text src contains none of the conservative actor/import/socket needles.
pub fn xac_acr_no_needles_p(src: String, needles: XacStrList) -> bool {
    if needles.is_none() {
        true
    } else if (string_find(src, head(needles), 0) >= 0) {
        None
    } else {
        xac_acr_no_needles_p(src, tail(needles))
    }
}

/// Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
/// The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
/// lowercase needles are matched against an ASCII-lowercased copy of the source.
// !caps: (!fs-ro !try)
pub fn xac_acr_source_actor_free_p(path: String) -> bool {
    let r = xa_try(
        (|| {
            read_file(path)
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        xac_acr_no_needles_p(string_downcase(al_at(r, 1)), vec![
            "import",
            "load",
            "include",
            "require",
            "defmacro",
            "spawn",
            "self",
            "send",
            "recv",
            "receive",
            "monitor",
            "!actors",
            "supervisor",
            "link",
            "unlink",
            "trap-exit",
            "exit-actor",
            "epoll",
            "__acr",
            "acr-",
            "acr_",
            "unix-",
            "node-",
            "future",
            "pmap",
            "pfold",
            "par-run",
            "par-let",
            "proc-",
            "sys-exec",
            "read-line",
            "mmap-file",
            "xa-jit"
        ])
    }
}

/// Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
// local
// !caps: (!io !fs !net !exec !try)
fn xac_do_compile_file_ex(opts: XacOpts, file_p: String, compiler: String, self_dir: String, t0: i64, lib_ok: bool) -> i64 {
    let acr_fp = if al_truthy(&(opts.get("acr"))) {
        if opts.get("acr-coop").is_none() {
            if opts.get("acr-rt-qos").is_none() {
                if opts.get("acr-workers").is_none() {
                    if opts.get("no-actor-fastpath").is_none() {
                        if (!al_truthy(&(xac_a64_target_p(opts)))) {
                            if (!al_truthy(&(xac_apple_target_p(opts)))) {
                                xac_acr_source_actor_free_p(file_p)
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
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
    let opts0 = (if al_truthy(&(acr_fp)) { map_put(opts, "acr-fastpath", true) } else { opts });
    let eff_opts = if (al_truthy(&(opts0.get("auto-xao"))) && opts0.get("xao-cache").is_none()) {
        map_put(opts0, "xao-cache", xac_path_join(xac_dirname(file_p), ".alien_xao_cache"))
    } else {
        opts0
    };
    let xao_dir = eff_opts.get("xao-cache");
    let use_xao = ((!xao_dir.is_none()) && eff_opts.get("opt").is_none());
    if al_truthy(&(use_xao)) {
        let sec_err = xac_unsupported_xao_flags_err(eff_opts, (if al_truthy(&(eff_opts.get("auto-xao"))) { "--auto-xao" } else { "--xao-cache" }));
        if (!sec_err.is_none()) {
            xac_err_opts(eff_opts, "compile", sec_err, 1, t0)
        } else {
            let dres = xac_resolve_entry_deps_ex(eff_opts, file_p, lib_ok);
            if al_eq(head(dres), sym("err")) {
                xac_err_opts(eff_opts, "compile", tail(dres), 1, t0)
            } else if al_eq(head(dres), sym("direct")) {
                xac_do_compile_with(map_put(map_put(eff_opts, "xao-files", vec![file_p]), "xao-nan-fallback", true), compiler, self_dir, t0)
            } else {
                let bsrc = xac_concat_pair_contents_loop(tail(dres), None);
                xac_let_ok_with(e(xac_err_opts(eff_opts, "compile", e, 1, t0)), (cached(xac_ensure_bundle_cached(xao_dir, bsrc)))(), xac_do_compile_with(map_put(map_put(map_put(eff_opts, "orig-file", xac_orig_label(eff_opts, "file")), "xao-files", vec![cached]), "xao-nan-fallback", true), compiler, self_dir, t0))
            }
        }
    } else {
        xac_let_tagged(e(xac_err_opts(eff_opts, "compile", e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file_ex(eff_opts, file_p, lib_ok, self_dir, cons(None, compiler)), {
            let opts_w = map_put(map_put(eff_opts, "orig-file", xac_orig_label(eff_opts, "file")), "file", work_path);
            if al_truthy(&(opts_w.get("opt"))) {
                xac_let_tagged(e(
                    {
                        xac_cleanup_bundle(bpair);
                        xac_err_opts(opts_w, "opt", e, 1, t0)
                    }
                ), sym("expanded"), mac_path, mpair, xac_macro_source_input(opts_w, cons(None, compiler), work_path, bpair, true), xac_let_ok_with(e(
                    {
                        xac_cleanup_mac(mpair);
                        xac_cleanup_bundle(bpair);
                        xac_err_opts(opts_w, "opt", e, 1, t0)
                    }
                ), (opt_pair(xac_run_egraph_opt(opts_w, self_dir, mac_path)))(), {
                    let rc = xac_do_compile_with(map_put(opts_w, "file", tail(opt_pair)), compiler, self_dir, t0);
                    xac_cleanup_opt_pair(opt_pair);
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    rc
                }))
            } else {
                let mac = xac_macro_compile_input(opts_w, cons(None, compiler), work_path, bpair);
                let mpair = (if al_eq(head(mac), sym("expanded")) { tail(mac) } else { None });
                let run_opts = (if al_truthy(&(mpair)) { map_put(opts_w, "file", tail(mpair)) } else { opts_w });
                let rc = xac_do_compile_with(run_opts, compiler, self_dir, t0);
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                rc
            }
        })
    }
}

/// Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
// !caps: (!io !fs !net !exec !try)
pub fn xac_do_compile_file(opts: XacOpts, file_p: String, compiler: String, self_dir: String, t0: i64) -> i64 {
    xac_do_compile_file_ex(opts, file_p, compiler, self_dir, t0, None)
}

/// Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match.
// local
// !caps: (!fs-ro !exec !try)
fn xac_output_alias_sts_p(output: Val, out_st: Val, input: Val, in_st: Val) -> bool {
    if (output.is_none() || out_st.is_none() || input.is_none() || in_st.is_none()) {
        None
    } else if ((!(nth(0, out_st) == nth(0, in_st))) ||
        (!(nth(1, out_st) == nth(1, in_st))) ||
        (!(nth(2, out_st) == nth(2, in_st)))) {
        None
    } else {
        let ro = xac_realpath(output);
        let ri = xac_realpath(input);
        if (al_truthy(&(ro)) && al_truthy(&(ri)) && (ro == ri)) {
            true
        } else {
            (head(sys_exec(vec!["/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", output, input], "")) == 0)
        }
    }
}

/// Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links).
// !caps: (!fs-ro !exec !try)
pub fn xac_output_alias_st_p(output: Val, out_st: Val, input: Val) -> bool {
    if (output.is_none() || out_st.is_none() || input.is_none()) {
        None
    } else {
        xac_output_alias_sts_p(output, out_st, input, xac_try_stat(input))
    }
}

/// Check whether two existing paths refer to the same file without forking in the common non-hardlink case.
// !caps: (!fs-ro !exec !try)
pub fn xac_output_alias_p(output: Val, input: Val) -> bool {
    if (output.is_none() || input.is_none()) {
        None
    } else {
        xac_output_alias_st_p(output, xac_try_stat(output), input)
    }
}

/// Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file.
// !caps: (!exec !fs-ro !try)
pub fn xac_manifest_output_alias_loop(text: String, pos: i64, output: String, out_st: Val, man_dir: Val) -> bool {
    if (pos >= text.len()) {
        None
    } else {
        let nl = string_find(text, "\n", pos);
        let end = (if (nl < 0) { text.len() } else { nl });
        let entry = xac_trim((&text[pos..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if ((entry.len() > 0) &&
            (!(al_at(entry, 0) == 35)) &&
            al_truthy(&(xac_output_alias_st_p(output, out_st, if (al_truthy(&(man_dir)) &&
                    (!al_truthy(&(xac_abs_path_p(entry)))) &&
                    (!al_truthy(&(xac_regular_file_p(entry))))) {
                xac_path_join(man_dir, entry)
            } else {
                entry
            })))) {
            true
        } else {
            xac_manifest_output_alias_loop(text, al_wrap((end + 1)), output, out_st, man_dir)
        }
    }
}

/// Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples.
// local
// !caps: (!exec !fs-ro !try)
fn xac_build_output_alias_with_st_p(opts: XacOpts, output: Val, compiler: String, comp_st: Val, file_st: Val) -> bool {
    if output.is_none() {
        None
    } else {
        let out_st = xac_try_stat(output);
        if out_st.is_none() {
            None
        } else {
            let manifest = opts.get("manifest");
            let file_p = opts.get("file");
            al_or(
                if comp_st.is_none() {
                    xac_output_alias_st_p(output, out_st, compiler)
                } else {
                    xac_output_alias_sts_p(output, out_st, compiler, comp_st)
                },
                || al_or(
                    (if file_p.is_none() { None } else { (if file_st.is_none() { xac_output_alias_st_p(output, out_st, file_p) } else { xac_output_alias_sts_p(output, out_st, file_p, file_st) }) }),
                    || al_or(
                        xac_output_alias_st_p(output, out_st, manifest),
                        || if al_truthy(&(manifest)) {
                            xac_manifest_output_alias_loop(read_file(manifest), 0, output, out_st, (if al_truthy(&(opts.get("xao-cache"))) { xac_dirname(manifest) } else { None }))
                        } else {
                            None
                        }
                    )
                )
            )
        }
    }
}

/// Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member.
// !caps: (!exec !fs-ro !try)
pub fn xac_build_output_alias_p(opts: XacOpts, output: Val, compiler: String) -> bool {
    xac_build_output_alias_with_st_p(opts, output, compiler, None, None)
}

/// Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
/// `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
/// their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
/// `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
/// own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
/// two PUBLIC definitions of one name in different files are an error there.
/// Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
pub fn xac_dup_def_name(f: Val) -> Val {
    if (pairp(f) &&
        pairp(tail(f)) &&
        symbolp(head(f)) &&
        ((head(f).to_string() == "def") ||
            (head(f).to_string() == "defun") ||
            (head(f).to_string() == "def-") ||
            (head(f).to_string() == "defun-local"))) {
        let hdr = nth(1, f);
        let nm = (if symbolp(hdr) { hdr } else { (if (pairp(hdr) && symbolp(head(hdr))) { head(hdr) } else { None }) });
        if al_truthy(&(nm)) {
            cons(nm.to_string(), ((head(f).to_string() == "def") || (head(f).to_string() == "defun")))
        } else {
            None
        }
    } else {
        None
    }
}

/// Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
pub fn xac_dup_scan_forms(forms: Vec<Val>, path: String, seen: XacDupSeenMap, strict: bool) -> Val {
    if forms.is_none() {
        seen
    } else {
        let d = xac_dup_def_name(head(forms));
        let nm = (if al_truthy(&(d)) { head(d) } else { None });
        let prev = (if al_truthy(&(nm)) { seen.get(nm) } else { None });
        let pub_path = (if al_truthy(&(prev)) { tail(prev) } else { None });
        if nm.is_none() {
            xac_dup_scan_forms(tail(forms), path, seen, strict)
        } else if (al_truthy(&(strict)) && al_truthy(&(prev)) && (!(head(prev) == path))) {
            concat("Duplicate definition of ", nm, " (in ", head(prev), " and ", path, ")")
        } else if (al_truthy(&(tail(d))) && al_truthy(&(pub_path)) && (!(pub_path == path))) {
            concat("Duplicate definition of ", nm, " (in ", pub_path, " and ", path, ")")
        } else {
            xac_dup_scan_forms(tail(forms), path, map_put(seen, nm, cons(
                (if al_truthy(&(prev)) { head(prev) } else { path }),
                if al_truthy(&(tail(d))) {
                    (if al_truthy(&(pub_path)) { pub_path } else { path })
                } else {
                    pub_path
                }
            )), strict)
        }
    }
}

/// Parse and check a list of manifest files for duplicate top-level definitions across files.
// !caps: !fs-ro
pub fn xac_dup_scan_files(paths: XacStrList, seen: XacDupSeenMap, strict: bool) -> Val {
    if paths.is_none() {
        None
    } else {
        let pr = xac_parse_lisp(read_file(head(paths)));
        let r = if al_truthy(&(head(pr))) {
            xac_dup_scan_forms(tail(pr), head(paths), seen, strict)
        } else {
            seen
        };
        if stringp(r) {
            r
        } else {
            xac_dup_scan_files(tail(paths), r, strict)
        }
    }
}

/// Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking.
// !caps: (!fs-ro !try)
pub fn xac_manifest_dup_paths(text: String, pos: i64, man_dir: String, acc: XacStrList) -> XacStrList {
    if (pos >= text.len()) {
        reverse(acc)
    } else {
        let nl = string_find(text, "\n", pos);
        let end = (if (nl < 0) { text.len() } else { nl });
        let entry = xac_trim((&text[pos..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let p = if ((!al_truthy(&(xac_abs_path_p(entry)))) && (!al_truthy(&(xac_regular_file_p(entry))))) {
            xac_path_join(man_dir, entry)
        } else {
            entry
        };
        xac_manifest_dup_paths(text, al_wrap((end + 1)), man_dir, if ((entry.len() > 0) && (!(al_at(entry, 0) == 35)) && al_truthy(&(xac_regular_file_p(p)))) {
            cons(p, acc)
        } else {
            acc
        })
    }
}

/// Run cross-file duplicate definition validation over all files referenced by a manifest.
// !caps: (!fs-ro !try)
pub fn xac_manifest_dup_err(manifest: String, strict: bool) -> Val {
    xac_dup_scan_files(xac_manifest_dup_paths(read_file(manifest), 0, xac_dirname(manifest), None), HashMap::new(), strict)
}

/// Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil.
pub fn xac_top_def_name(f: Val) -> Val {
    if (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy(&(xac_str_list_contains_p(vec!["def", "defun", "def-", "defun-local"], head(f).to_string())))) {
        let nm = nth(1, f);
        if symbolp(nm) {
            nm.to_string()
        } else if (pairp(nm) && symbolp(head(nm)) && pairp(tail(nm))) {
            head(nm).to_string()
        } else {
            None
        }
    } else {
        None
    }
}

/// True when a top-level `(export ...)` form's symbol list names `nm`.
pub fn xac_export_names_p(syms: Val, nm: String) -> bool {
    if (!pairp(syms)) {
        None
    } else if (symbolp(head(syms)) && (head(syms).to_string() == nm)) {
        true
    } else {
        xac_export_names_p(tail(syms), nm)
    }
}

/// Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`.
pub fn xac_run_shadow_scan(forms: Val, fn_: String, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        let hd = (if (pairp(f) && symbolp(head(f))) { head(f).to_string() } else { "" });
        let nm = xac_top_def_name(f);
        xac_run_shadow_scan(tail(forms), fn_, (if (hd == "export") { vec![
            al_at(acc, 0),
            al_at(acc, 1),
            true,
            al_or(al_at(acc, 3), || xac_export_names_p(tail(f), "xa-cli-main"))
        ] } else { (if nm.is_none() { acc } else { vec![
            al_or(al_at(acc, 0), || ((nm == "xa-cli-main") && ((hd == "def") || (hd == "defun")))),
            al_or(al_at(acc, 1), || (nm == fn_)),
            al_at(acc, 2),
            al_at(acc, 3)
        ] }) }))
    }
}

/// A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
/// top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
// !caps: (!fs-ro !try)
pub fn xac_run_shadowed_p(path: String, fn_: Val) -> bool {
    if ((!stringp(fn_)) || (string_downcase(fn_) == "xa-cli-main")) {
        None
    } else {
        let r = xa_try(
            (|| {
                read_file(path)
            })
        );
        let txt = (if al_eq(al_at(r, 0), sym("ok")) { al_at(r, 1) } else { "" });
        if (string_find(string_downcase(txt), "xa-cli-main", 0) < 0) {
            None
        } else {
            let pr = try_parse_lisp(txt);
            if (!(al_eq(al_at(pr, 0), sym("ok")))) {
                None
            } else {
                let acc = xac_run_shadow_scan(al_at(pr, 1), string_downcase(fn_), vec![None, None, None, None]);
                if al_truthy(&(al_at(acc, 0))) {
                    if al_truthy(&(al_at(acc, 1))) {
                        (if (!(al_truthy(&(al_at(acc, 2))))) { true } else { al_at(acc, 3) })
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

/// Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories.
// !caps: (!fs-ro !exec !try)
pub fn xac_validate_out_path(opts: XacOpts, flag: String, out_p: Val, compiler: String) -> Val {
    if out_p.is_none() {
        None
    } else if ((out_p.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(out_p)))) {
        concat("invalid ", flag, " path: ", out_p)
    } else {
        let shit = xac_path_symlink_hit(out_p);
        if (!shit.is_none()) {
            concat("Security error: refusing symlinked ", flag, " path: ", shit)
        } else if al_truthy(&(xac_build_output_alias_p(opts, out_p, compiler))) {
            concat(flag, " aliases a compiler input")
        } else if al_truthy(&({
            let st = xac_try_stat(out_p);
            (if al_truthy(&(st)) { nth(3, st) } else { None })
        })) {
            concat(flag, " path is a directory: ", out_p)
        } else {
            None
        }
    }
}

/// Validate all active object/link/header output paths and check for output-to-header aliasing.
// !caps: (!fs-ro !exec !try)
pub fn xac_validate_obj_outputs(opts: XacOpts, compiler: String) -> Val {
    let out_obj = opts.get("out-obj");
    let link_exe = opts.get("link-exe");
    let link_shared = opts.get("link-shared");
    let link_static = opts.get("link-staticlib");
    let hdr = opts.get("emit-header");
    let primary = if al_truthy(&(out_obj)) {
        out_obj
    } else {
        if al_truthy(&(link_exe)) {
            link_exe
        } else {
            (if al_truthy(&(link_shared)) { link_shared } else { link_static })
        }
    };
    let e1 = xac_validate_out_path(opts, "--out-obj", out_obj, compiler);
    let e2 = if al_truthy(&(e1)) {
        e1
    } else {
        xac_validate_out_path(opts, "--link-exe", link_exe, compiler)
    };
    let e3 = if al_truthy(&(e2)) {
        e2
    } else {
        xac_validate_out_path(opts, "--link-shared", link_shared, compiler)
    };
    let e4 = if al_truthy(&(e3)) {
        e3
    } else {
        xac_validate_out_path(opts, "--link-staticlib", link_static, compiler)
    };
    let mm = opts.get("emit-modulemap");
    let e5 = if al_truthy(&(e4)) {
        e4
    } else {
        xac_validate_out_path(opts, "--emit-header", hdr, compiler)
    };
    let e6 = if al_truthy(&(e5)) {
        e5
    } else {
        xac_validate_out_path(opts, "--emit-modulemap", mm, compiler)
    };
    if (!e6.is_none()) {
        e6
    } else if ((!hdr.is_none()) &&
        (!primary.is_none()) &&
        ((hdr == primary) || al_truthy(&(xac_output_alias_p(hdr, primary))))) {
        "--emit-header path aliases the primary build output"
    } else if ((!mm.is_none()) &&
        (!primary.is_none()) &&
        ((mm == primary) || al_truthy(&(xac_output_alias_p(mm, primary))))) {
        "--emit-modulemap path aliases the primary build output"
    } else if ((!mm.is_none()) &&
        (!hdr.is_none()) &&
        ((mm == hdr) || al_truthy(&(xac_output_alias_p(mm, hdr))))) {
        "--emit-modulemap path aliases the --emit-header path"
    } else {
        None
    }
}

/// Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
fn xac_do_compile_st(opts: XacOpts, self_dir: String, t0: i64, cached_file_st: Val) -> i64 {
    let file_p = opts.get("file");
    let man_p = opts.get("manifest");
    let file_st = if file_p.is_none() {
        None
    } else {
        (if al_truthy(&(cached_file_st)) { cached_file_st } else { xac_try_stat(file_p) })
    };
    if (al_truthy(&(opts.get("sandbox"))) || al_truthy(&(opts.get("safe-jit")))) {
        xac_err_opts(opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1, t0)
    } else if (file_p.is_none() && man_p.is_none()) {
        xac_err_opts(opts, "cli", "provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>", 1, t0)
    } else if ((!file_p.is_none()) && (!al_truthy(&(xac_stat_regular_p(file_st))))) {
        xac_err_opts(opts, "cli", concat("input file not found: ", file_p), 1, t0)
    } else if ((!man_p.is_none()) && (!al_truthy(&(xac_regular_file_p(man_p))))) {
        xac_err_opts(opts, "cli", concat("manifest file not found: ", man_p), 1, t0)
    } else if ((!file_p.is_none()) && al_truthy(&(xac_run_shadowed_p(file_p, opts.get("run"))))) {
        xac_err_opts(opts, "run", concat("--run ", opts.get("run"), " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv", " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call ", opts.get("run"), ")"), 1, t0)
    } else {
        let dup_err = if man_p.is_none() {
            None
        } else {
            xac_manifest_dup_err(man_p, opts.get("xao-cache").is_none())
        };
        if stringp(dup_err) {
            xac_err_opts(opts, "compile", dup_err, 1, t0)
        } else {
            let lib_err = xac_validate_lib_dir(opts);
            if (!lib_err.is_none()) {
                xac_err_opts(opts, "cli", lib_err, 1, t0)
            } else {
                xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (comp_pair(xac_resolve_compiler_st(opts, self_dir)))(), {
                    let compiler = head(comp_pair);
                    let comp_st = tail(comp_pair);
                    let binary = opts.get("bin");
                    let obj_err = xac_validate_obj_outputs(opts, head(comp_pair));
                    if (!obj_err.is_none()) {
                        xac_err_opts(opts, "compile", obj_err, 1, t0)
                    } else if al_truthy(&(xac_build_output_alias_with_st_p(opts, binary, compiler, comp_st, file_st))) {
                        xac_err_opts(opts, "compile", "output aliases a compiler input", 1, t0)
                    } else if al_truthy(&(file_p)) {
                        xac_do_compile_file_ex(opts, file_p, compiler, self_dir, t0, true)
                    } else {
                        xac_do_compile_with(opts, compiler, self_dir, t0)
                    }
                })
            }
        }
    }
}

/// Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building.
// !caps: (!io !fs !net !exec !try)
pub fn xac_do_compile(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_do_compile_st(opts, self_dir, t0, None)
}

/// The limits are spliced unquoted into the daemon request: digits only, positive, no bignums.
pub fn xac_eval_limit_ok_p(s: Val) -> bool {
    (if al_truthy(&(xac_pos_uint_str(s))) { (s.len() <= 18) } else { None })
}

/// Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
/// sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
/// (`--fast` builds cold in that case).
// local
// !caps: (!fs-ro !exec !try)
fn xac_eval_rpc(opts: XacOpts, compiler: String, req: String) -> XacResult<String> {
    xac_let_ok((endpoint(xac_daemon_client_endpoint(opts, compiler)))(), {
        let sock = head(endpoint);
        let idr = xac_ux_rpc(sock, "(identity)", "7s", "7000");
        if head(idr).is_none() {
            idr
        } else if al_truthy(&(xac_daemon_identity_matches_p(idr, tail(endpoint)))) {
            xac_ux_rpc(sock, req, "7s", "7000")
        } else {
            cons(
                None,
                "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)"
            )
        }
    })
}

/// Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
/// eval RPC over AF_UNIX.
// !caps: (!io !fs !net !exec !try)
pub fn xac_do_eval_fast(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let fn_name = opts.get("run");
    if fn_name.is_none() {
        xac_err_opts(opts, "eval-fast", "--eval-fast requires --run <fn>", 1, t0)
    } else {
        let code_str = opts.get("eval-fast");
        let args_str = al_map_get_or(opts, "args", "()");
        let caps_str = al_map_get_or(opts, "caps", "none");
        let max_bytes = al_map_get_or(opts, "max-bytes", "1048576");
        let max_steps = al_map_get_or(opts, "max-steps", "1000000");
        if (code_str.len() > 1048576) {
            xac_err_opts(opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1, t0)
        } else if (args_str.len() > 1048576) {
            xac_err_opts(opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1, t0)
        } else if (!(al_truthy(&(xac_eval_limit_ok_p(max_bytes))) && al_truthy(&(xac_eval_limit_ok_p(max_steps))))) {
            xac_err_opts(opts, "eval-fast", "--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)", 1, t0)
        } else if (al_truthy(&(xac_has_bad_ctrl_p(code_str))) ||
            al_truthy(&(xac_has_bad_ctrl_p(fn_name))) ||
            al_truthy(&(xac_has_bad_ctrl_p(args_str))) ||
            al_truthy(&(xac_has_bad_ctrl_p(caps_str)))) {
            xac_err_opts(opts, "eval-fast", "unsafe control character in eval-fast input", 1, t0)
        } else {
            xac_let_ok_with(e(xac_err_opts(opts, "eval-fast", concat("parse error: ", e), 1, t0)), _pchk(xac_parse_lisp(code_str))(), {
                let no_tc_part = (if al_truthy(&(opts.get("no-typecheck"))) { " t" } else { (if al_truthy(&(opts.get("strict-types"))) { " strict" } else { "" }) });
                let req = bytes_concat(
                    vec![
                        "(eval ",
                        xac_lisp_str(code_str),
                        " ",
                        xac_lisp_str(fn_name),
                        " ",
                        xac_lisp_str(args_str),
                        " ",
                        xac_lisp_str(caps_str),
                        " ",
                        max_bytes,
                        " ",
                        max_steps,
                        no_tc_part,
                        ")"
                    ]
                );
                xac_let_ok_with(e(
                    xac_err_opts(opts, "eval-fast", if (e == "daemon not running") {
                        "eval-fast requires a running daemon (run --daemon-start first)"
                    } else {
                        e
                    }, 1, t0)
                ), (compiler(xac_resolve_compiler(opts, self_dir)))(rep(xac_eval_rpc(opts, compiler, req))), (if al_truthy(&(xac_starts_with_p(rep, "OK "))) { {
                    let val_s = (&rep[3..rep.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let ms = xac_format_ms((sys_time_ns() - t0));
                    if al_truthy(&(opts.get("json"))) {
                        print(
                            bytes_concat(
                                vec![
                                    "{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
                                    xac_json_str(fn_name),
                                    ",\"result\":",
                                    xac_json_str(val_s),
                                    ",\"ms\":",
                                    ms,
                                    "}"
                                ]
                            )
                        );
                    } else {
                        print(val_s);
                    }
                    0
                } } else { (if al_truthy(&(xac_starts_with_p(rep, "ERR "))) { {
                    let emsg = (&rep[4..rep.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    if al_truthy(&(opts.get("json"))) {
                        xac_emit_json_err_fn("eval-fast", emsg, fn_name, 1, t0)
                    } else {
                        xac_write_stderr(concat("xa_cli: error: ", emsg, "\n"));
                        1
                    }
                } } else { xac_err_opts(opts, "eval-fast", concat("unexpected daemon reply: ", rep), 1, t0) }) }))
            })
        }
    }
}

/// Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories.
// !caps: (!fs-ro !exec !try)
pub fn xac_probe_lean_exe() -> Val {
    let sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi";
    let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd], "");
    let out = xac_trim(nth(1, ex));
    if ((out.len() > 0) && al_truthy(&(xac_executable_p(out)))) {
        out
    } else {
        None
    }
}

/// Tail-recursively count occurrences of a single byte value in text using bytes-find-byte.
pub fn xac_count_byte_loop(text: String, b: i64, pos: i64, acc: i64) -> i64 {
    let hit = bytes_find_byte(text, pos, b);
    if (hit < 0) {
        acc
    } else {
        xac_count_byte_loop(text, b, al_wrap((hit + 1)), al_wrap((acc + 1)))
    }
}

/// Tail-recursively count non-overlapping occurrences of a multi-byte substring.
pub fn xac_count_substr_loop(text: String, needle: String, pos: i64, nlen: i64, acc: i64) -> i64 {
    let hit = string_find(text, needle, pos);
    if (hit < 0) {
        acc
    } else {
        xac_count_substr_loop(text, needle, (hit + nlen), nlen, (acc + 1))
    }
}

/// Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner.
pub fn xac_count_substr(text: Val, needle: Val) -> i64 {
    if (text.is_none() || needle.is_none() || (needle.len() == 0)) {
        0
    } else if (needle.len() == 1) {
        xac_count_byte_loop(text, al_at(needle, 0), 0, 0)
    } else {
        xac_count_substr_loop(text, needle, 0, needle.len(), 0)
    }
}

/// Count lines in a text buffer for verification summary metrics.
pub fn xac_count_lines(text: Val) -> i64 {
    if (text.is_none() || (text.len() == 0)) {
        0
    } else {
        let nls = xac_count_substr(text, "\n");
        if (al_at(text, -1) == 10) {
            nls
        } else {
            (nls + 1)
        }
    }
}

/// Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore).
pub fn xac_lean_ident_start_p(c: i64) -> bool {
    (((c >= 97) && (c <= 122)) || (((c >= 65) && (c <= 90)) || (c == 95)))
}

/// Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime).
pub fn xac_lean_ident_char_p(c: i64) -> bool {
    (
        ((c >= 97) && (c <= 122)) ||
        (((c >= 65) && (c <= 90)) || (((c >= 48) && (c <= 57)) || ((c == 95) || (c == 39))))
    )
}

/// Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source.
pub fn xac_lean_skip_char(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c == 39) || (c == 10) || (c == 13)) {
            i
        } else if (c == 92) {
            if (al_wrap((i + 1)) >= n) {
                i
            } else {
                let e1 = al_at(s, al_wrap((i + 1)));
                let close_pos = (if (e1 == 120) { al_wrap((i + 4)) } else { (if (e1 == 117) { al_wrap((i + 6)) } else { (if (e1 == 85) { al_wrap((i + 10)) } else { al_wrap((i + 2)) }) }) });
                if ((close_pos < n) && (al_at(s, close_pos) == 39)) {
                    al_wrap((close_pos + 1))
                } else {
                    i
                }
            }
        } else {
            let w = (if (c < 128) { 1 } else { (if ((c >= 192) && (c < 224)) { 2 } else { (if ((c >= 224) && (c < 240)) { 3 } else { (if (c >= 240) { 4 } else { 1 }) }) }) });
            let close_pos = al_wrap((i + w));
            if ((close_pos < n) && (al_at(s, close_pos) == 39)) {
                al_wrap((close_pos + 1))
            } else {
                i
            }
        }
    }
}

/// Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
/// Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
pub fn xac_lean_forbidden_tok_p(tok: String) -> bool {
    (
        (tok == "sorry") ||
        (
            (tok == "admit") ||
            (
                (tok == "sorryAx") ||
                (
                    (tok == "axiom") ||
                    (
                        (tok == "opaque") ||
                        (
                            (tok == "unsafe") ||
                            (
                                (tok == "implemented_by") ||
                                ((tok == "extern") || ((tok == "partial") || (tok == "native_decide")))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic.
pub fn xac_has_lean_warning_loop(text: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let nl = xac_find_nl(text, i, n);
        let line = string_downcase((&text[i..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let nxt = (if (nl < n) { al_wrap((nl + 1)) } else { n });
        if al_truthy(&(xac_str_contains_p(line, "warning:"))) {
            true
        } else {
            xac_has_lean_warning_loop(text, nxt, n)
        }
    }
}

/// Return true if Lean 4 kernel output contains any warning line.
pub fn xac_has_lean_warning_p(text: Val) -> bool {
    if text.is_none() {
        None
    } else {
        xac_has_lean_warning_loop(text, 0, text.len())
    }
}

/// Skip from '--' through the end of the current line in Lean 4 source.
pub fn xac_lean_skip_line_comment(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else if (al_at(s, i) == 10) {
        al_wrap((i + 1))
    } else {
        xac_lean_skip_line_comment(s, al_wrap((i + 1)), n)
    }
}

/// Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth.
pub fn xac_lean_skip_block_comment(s: String, i: i64, n: i64, depth: i64) -> i64 {
    if ((i >= n) || (depth <= 0)) {
        i
    } else {
        let c = al_at(s, i);
        if ((c == 47) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 45)) {
            xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, al_wrap((depth + 1)))
        } else if ((c == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 47)) {
            xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, al_wrap((depth - 1)))
        } else {
            xac_lean_skip_block_comment(s, al_wrap((i + 1)), n, depth)
        }
    }
}

/// Skip a double-quoted Lean 4 string literal, respecting backslash escapes.
pub fn xac_lean_skip_str(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            al_wrap((i + 1))
        } else if (c == 92) {
            xac_lean_skip_str(s, al_wrap((i + 2)), n)
        } else {
            xac_lean_skip_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression.
pub fn xac_lean_skip_interp_str(s: String, i: i64, n: i64) -> (bool, i64) {
    if (i >= n) {
        cons(None, n)
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            cons(None, al_wrap((i + 1)))
        } else if (c == 92) {
            xac_lean_skip_interp_str(s, al_wrap((i + 2)), n)
        } else if (c == 123) {
            cons(true, al_wrap((i + 1)))
        } else {
            xac_lean_skip_interp_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#.
pub fn xac_lean_count_hashes(s: String, i: i64, n: i64, cnt: i64) -> (i64, i64) {
    if ((i < n) && (al_at(s, i) == 35)) {
        xac_lean_count_hashes(s, al_wrap((i + 1)), n, al_wrap((cnt + 1)))
    } else {
        cons(cnt, i)
    }
}

/// Check whether the exact closing count of '#' characters immediately follows a raw string quote.
pub fn xac_lean_match_hashes_p(s: String, i: i64, n: i64, rem: i64) -> bool {
    if (rem <= 0) {
        true
    } else if (i >= n) {
        None
    } else if (al_at(s, i) == 35) {
        xac_lean_match_hashes_p(s, al_wrap((i + 1)), n, al_wrap((rem - 1)))
    } else {
        None
    }
}

/// Advance past a Lean 4 raw string literal matching its opening '#' count.
pub fn xac_lean_skip_raw_str(s: String, i: i64, n: i64, hashes: i64) -> i64 {
    if (i >= n) {
        n
    } else if ((al_at(s, i) == 34) && al_truthy(&(xac_lean_match_hashes_p(s, al_wrap((i + 1)), n, hashes)))) {
        al_wrap((al_wrap((i + 1)) + hashes))
    } else {
        xac_lean_skip_raw_str(s, al_wrap((i + 1)), n, hashes)
    }
}

/// Scan to the end of a Lean 4 identifier token starting at index i.
pub fn xac_lean_scan_ident_end(s: String, i: i64, n: i64) -> i64 {
    if ((i < n) && al_truthy(&(xac_lean_ident_char_p(al_at(s, i))))) {
        xac_lean_scan_ident_end(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
/// to the (ok-flag . forms-or-message) convention used here.
/// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
pub fn xac_lc_first(msg: Val) -> Val {
    if (stringp(msg) && (msg.len() > 0)) {
        concat(string_downcase((&msg[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), (&msg[1..msg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        msg
    }
}

/// Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try.
pub fn xac_parse_lisp(src: String) -> XacResult<Val> {
    let r = try_parse_lisp(src);
    if al_eq(al_at(r, 0), sym("ok")) {
        cons(true, al_at(r, 1))
    } else {
        cons(None, xac_lc_first(al_at(r, 1)))
    }
}

/// Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR).
pub fn xac_is_ws(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote).
pub fn xac_is_delim(cc: i64) -> bool {
    al_or(
        xac_is_ws(cc),
        || (
            (cc == 40) ||
            ((cc == 41) || ((cc == 59) || ((cc == 34) || ((cc == 39) || ((cc == 44) || (cc == 96))))))
        )
    )
}

/// Skip an Alien ';' line comment up to the next LF byte or end of buffer.
pub fn xac_skip_comment(s: String, idx: i64, n: i64) -> i64 {
    let nl = bytes_find_byte(s, idx, 10);
    if (nl < 0) {
        n
    } else {
        nl
    }
}

/// Skip an Alien double-quoted string literal, honoring backslash escapes.
pub fn xac_skip_str_bytes(s: String, idx: i64, n: i64) -> i64 {
    if (idx >= n) {
        n
    } else {
        let cc = al_at(s, idx);
        if (cc == 34) {
            al_wrap((idx + 1))
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            xac_skip_str_bytes(s, al_wrap((idx + 2)), n)
        } else {
            xac_skip_str_bytes(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
pub fn xac_ascii_tolower(c: i64) -> i64 {
    if ((c >= 65) && (c <= 90)) {
        al_wrap((c + 32))
    } else {
        c
    }
}

/// Test whether index i begins a case-insensitive delimiter-terminated 'defmacro' token.
pub fn xac_match_defmacro_at_p(s: String, i: i64, n: i64) -> bool {
    if (al_wrap((i + 8)) <= n) {
        if (xac_ascii_tolower(al_at(s, i)) == 100) {
            if (xac_ascii_tolower(al_at(s, al_wrap((i + 1)))) == 101) {
                if (xac_ascii_tolower(al_at(s, al_wrap((i + 2)))) == 102) {
                    if (xac_ascii_tolower(al_at(s, al_wrap((i + 3)))) == 109) {
                        if (xac_ascii_tolower(al_at(s, al_wrap((i + 4)))) == 97) {
                            if (xac_ascii_tolower(al_at(s, al_wrap((i + 5)))) == 99) {
                                if (xac_ascii_tolower(al_at(s, al_wrap((i + 6)))) == 114) {
                                    if (xac_ascii_tolower(al_at(s, al_wrap((i + 7)))) == 111) {
                                        (if (al_wrap((i + 8)) == n) { true } else { xac_is_delim(al_at(s, al_wrap((i + 8)))) })
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Decode a backslash escape character inside a '|...|' escaped Alien symbol.
pub fn xac_bar_unesc_char(c: i64) -> i64 {
    if (c == 110) {
        10
    } else if (c == 116) {
        9
    } else if (c == 114) {
        13
    } else if (c == 34) {
        34
    } else if (c == 92) {
        92
    } else {
        c
    }
}

/// Return the expected lowercase ASCII byte at position pos of the keyword 'defmacro'.
pub fn xac_defmacro_byte(pos: i64) -> i64 {
    if (pos == 0) {
        100
    } else if (pos == 1) {
        101
    } else if (pos == 2) {
        102
    } else if (pos == 3) {
        109
    } else if (pos == 4) {
        97
    } else if (pos == 5) {
        99
    } else if (pos == 6) {
        114
    } else if (pos == 7) {
        111
    } else {
        -1
    }
}

/// Scan a '|...|' escaped symbol to check whether its unescaped spelling is 'defmacro'.
pub fn xac_scan_bar_defmacro(s: String, idx: i64, n: i64, pos: i64, ok: bool) -> (bool, i64) {
    if (idx >= n) {
        cons(None, n)
    } else {
        let cc = al_at(s, idx);
        if (cc == 124) {
            cons((if al_truthy(&(ok)) { (pos == 8) } else { None }), al_wrap((idx + 1)))
        } else if (cc == 92) {
            if (al_wrap((idx + 1)) >= n) {
                cons(None, n)
            } else {
                let uc = xac_bar_unesc_char(al_at(s, al_wrap((idx + 1))));
                let nok = if al_truthy(&(ok)) {
                    ((pos < 8) && (xac_ascii_tolower(uc) == xac_defmacro_byte(pos)))
                } else {
                    None
                };
                xac_scan_bar_defmacro(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
            }
        } else {
            let nok = if al_truthy(&(ok)) {
                ((pos < 8) && (xac_ascii_tolower(cc) == xac_defmacro_byte(pos)))
            } else {
                None
            };
            xac_scan_bar_defmacro(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)
        }
    }
}

/// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro token.
pub fn xac_may_have_defmacro_loop(s: String, i: i64, n: i64, prev_delim: bool) -> bool {
    if (i >= n) {
        None
    } else {
        let cc = al_at(s, i);
        if (cc == 59) {
            xac_may_have_defmacro_loop(s, xac_skip_comment(s, al_wrap((i + 1)), n), n, true)
        } else if (cc == 34) {
            xac_may_have_defmacro_loop(s, xac_skip_str_bytes(s, al_wrap((i + 1)), n), n, true)
        } else if (al_truthy(&(prev_delim)) && (cc == 124)) {
            let res = xac_scan_bar_defmacro(s, al_wrap((i + 1)), n, 0, true);
            if al_truthy(&(head(res))) {
                true
            } else {
                xac_may_have_defmacro_loop(s, tail(res), n, true)
            }
        } else if al_truthy(&(xac_is_delim(cc))) {
            xac_may_have_defmacro_loop(s, al_wrap((i + 1)), n, true)
        } else if (al_truthy(&(prev_delim)) && al_truthy(&(xac_match_defmacro_at_p(s, i, n)))) {
            true
        } else {
            xac_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)
        }
    }
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xac_skip_shebang(s: String, n: i64) -> i64 {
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

/// Conservative fast check determining whether a source file may contain a defmacro form needing expansion.
pub fn xac_may_have_defmacro_p(s: Val) -> bool {
    if s.is_none() {
        None
    } else {
        let n = s.len();
        xac_may_have_defmacro_loop(s, xac_skip_shebang(s, n), n, true)
    }
}

/// Check the CLI and environment bypasses before looking at the cache filesystem.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_cache_enabled_p(opts: XacOpts) -> bool {
    (
        (!al_truthy(&(opts.get("no-macro-cache")))) &&
        (
            (!(xac_getenv("ALIEN_NO_MACRO_CACHE") == "1")) &&
            (
                (!(xac_getenv("ALIEN_NO_DERIVED_CACHE") == "1")) &&
                (!(xac_getenv("ALIEN_SCRIPT_NO_CACHE") == "1"))
            )
        )
    )
}

/// Treat an empty override as unset so cache directory precedence is unambiguous.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_cache_env(name: String) -> Val {
    let value = xac_getenv(name);
    if (al_truthy(&(value)) && (value.len() > 0)) {
        value
    } else {
        None
    }
}

/// Select an absolute cache path and whether its managed immediate parent may be created.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_cache_root() -> Val {
    let direct = xac_macro_cache_env("ALIEN_MACRO_CACHE");
    if al_truthy(&(direct)) {
        if al_truthy(&(xac_abs_path_p(direct))) {
            cons(direct, None)
        } else {
            None
        }
    } else {
        let derived = xac_macro_cache_env("ALIEN_DERIVED_CACHE");
        if al_truthy(&(derived)) {
            if al_truthy(&(xac_abs_path_p(derived))) {
                cons(xac_path_join(derived, "macros"), true)
            } else {
                None
            }
        } else {
            let xdg = xac_macro_cache_env("XDG_CACHE_HOME");
            if al_truthy(&(xac_abs_path_p(xdg))) {
                cons(xac_path_join(xdg, "alien-macros"), None)
            } else {
                let home = xac_macro_cache_env("HOME");
                if al_truthy(&(xac_abs_path_p(home))) {
                    cons(xac_path_join(home, ".cache/alien-macros"), true)
                } else {
                    None
                }
            }
        }
    }
}

/// Linux only exposes mode through sys-lstat. Without DAC bypass, successful search of
/// a mode-0700 directory proves ownership (POSIX ACL masks also exclude group/named users).
// local
// !caps: (!fs-ro !try)
fn xac_macro_cache_dac_p() -> bool {
    let r = xa_try(
        (|| {
            read_file("/proc/self/status")
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        let s = al_at(r, 1);
        let i = string_find(s, "\nCapEff:\t", 0);
        let end = (if (i < 0) { -1 } else { bytes_find_byte(s, al_wrap((i + 9)), 10) });
        if (end == al_wrap((i + 25))) {
            if (i >= 0) {
                {
                    let c = al_at(s, al_wrap((end - 1)));
                    ((c == 48) || ((c == 49) || ((c == 56) || (c == 57))))
                }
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

/// Verify every directory component, returning the first missing path if safe to create.
/// A standard sticky temp directory must be followed by a private, searchable directory.
// local
// !caps: (!fs-ro !try)
fn xac_macro_dir_state(parent: String, segs: XacStrList, sticky: bool) -> Val {
    let dir = xac_path_join(parent, head(segs));
    let st = xac_try_lstat(dir);
    if st.is_none() {
        dir
    } else {
        let mode = nth(2, st);
        if (!(al_truthy(&(nth(3, st))))) {
            sym("unsafe")
        } else if ((al_truthy(&(sticky)) || tail(segs).is_none()) &&
            (!(((mode & 4095) == 448) && al_truthy(&(xac_try_lstat(concat(dir, "/."))))))) {
            sym("unsafe")
        } else if tail(segs).is_none() {
            sym("ready")
        } else if ((mode & 18) == 0) {
            xac_macro_dir_state(dir, tail(segs), None)
        } else if (((dir == "/tmp") || (dir == "/var/tmp") || (dir == "/dev/shm")) &&
            (!((mode & 512) == 0)) &&
            al_truthy(&(xac_protected_symlinks_p()))) {
            xac_macro_dir_state(dir, tail(segs), true)
        } else {
            sym("unsafe")
        }
    }
}

/// Create one component at a time; never chmod or mark an existing user directory.
// local
// !caps: !exec
fn xac_macro_create_dir(dir: String, leaf: bool) -> Val {
    sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin:/usr/local/bin; unset -f mkdir chmod printf 2>/dev/null; umask 077; if mkdir -- \"$1\"; then chmod -- 00700 \"$1\" 2>/dev/null || chmod -- 0700 \"$1\" || exit; if [ \"$2\" = yes ]; then printf '%s\\n' 'Alien macro cache' > \"$1/.alien-cache-marker\"; fi; fi",
            "_",
            dir,
            (if al_truthy(&(leaf)) { "yes" } else { "no" })
        ],
        ""
    )
}

/// Only create the leaf and, for a managed path, its immediate parent. Recheck after each creation.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_ensure_dir(dir: String, segs: XacStrList, make_parent: bool) -> Val {
    let state = xac_macro_dir_state("/", segs, None);
    if al_eq(state, sym("ready")) {
        dir
    } else if (state == dir) {
        xa_try(
            (|| {
                xac_macro_create_dir(dir, true)
            })
        );
        if al_eq(xac_macro_dir_state("/", segs, None), sym("ready")) {
            dir
        } else {
            None
        }
    } else if (al_truthy(&(make_parent)) && (state == xac_path_parent(dir))) {
        xa_try(
            (|| {
                xac_macro_create_dir(state, None)
            })
        );
        xac_macro_ensure_dir(dir, segs, None)
    } else {
        None
    }
}

/// Return a private, searchable cache directory or nil. Unsafe and unsupported hosts miss silently.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_cache_dir(opts: XacOpts) -> Val {
    if (!al_truthy(&(xac_macro_cache_enabled_p(opts)))) {
        None
    } else {
        let root = xac_macro_cache_root();
        let abs_2 = (if al_truthy(&(root)) { head(root) } else { None });
        let segs = (if al_truthy(&(abs_2)) { xac_split_path_segs(abs_2) } else { None });
        if (al_truthy(&(segs)) &&
            (!al_truthy(&(xac_has_bad_path_ctrl_p(abs_2)))) &&
            (!al_truthy(&(xac_has_dot_seg_p(segs)))) &&
            al_truthy(&(xac_macro_cache_dac_p()))) {
            xac_macro_ensure_dir(concat("/", string_join(segs, "/")), segs, tail(root))
        } else {
            None
        }
    }
}

/// Encode a raw SHA-256 digest as 64 lowercase hexadecimal bytes for filenames and sidecars.
// local
fn xac_macro_hex_loop(raw: String, i: i64, acc: XacStrList) -> String {
    if (i == 32) {
        bytes_concat(reverse(acc))
    } else {
        let b = al_at(raw, i);
        xac_macro_hex_loop(raw, al_wrap((i + 1)), cons(xac_hex_nibble((b & 15)), cons(xac_hex_nibble((b >> 4)), acc)))
    }
}

/// Format the SHA-256 of source bytes without delegating to a subprocess.
// local
fn xac_macro_digest(src: String) -> String {
    xac_macro_hex_loop(sha256(src), 0, None)
}

/// Test whether `s` is exactly 64 lowercase hexadecimal digits (`0-9a-f`).
// local
fn xac_macro_hex64_loop(s: String, i: i64) -> bool {
    if (i == 64) {
        true
    } else {
        let c = al_at(s, i);
        if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102))) {
            xac_macro_hex64_loop(s, al_wrap((i + 1)))
        } else {
            None
        }
    }
}

/// Stat metadata for large (>256 KiB) compiler binaries capturing device, inode, size, mtime/ctime (ns on Linux), and mode.
// local
// !caps: (!fs-ro !exec !try)
fn xac_macro_compiler_stat_fp(path: String) -> Val {
    let ex = if al_truthy(&(xac_host_is_macos_p())) {
        sys_exec(vec!["/usr/bin/stat", "-L", "-f", "%d:%i:%z:%m:%c:%Xp", "--", path], "")
    } else {
        sys_exec(vec!["/usr/bin/stat", "-Lc", "%d:%i:%s:%y:%z:%f", "--", path], "")
    };
    let fp = xac_trim(nth(1, ex));
    if ((head(ex) == 0) && (fp.len() > 0)) {
        fp
    } else {
        None
    }
}

/// Read a verified private 64-hex cached compiler SHA-256 sidecar, or nil on miss/corruption.
// local
// !caps: (!fs-ro !try)
fn xac_macro_read_comp_sha(cf: String) -> Val {
    let st = xac_try_lstat(cf);
    if (al_truthy(&(st)) && (nth(2, st) == 33152) && (head(st) == 64)) {
        let r = xa_try(
            (|| {
                read_file(cf)
            })
        );
        if (al_eq(al_at(r, 0), sym("ok")) &&
            stringp(al_at(r, 1)) &&
            ((al_at(r, 1)).len() == 64) &&
            al_truthy(&(xac_macro_hex64_loop(al_at(r, 1), 0)))) {
            al_at(r, 1)
        } else {
            None
        }
    } else {
        None
    }
}

/// Collect `comp_<64hex>.sha256` sidecar filenames in the macro cache dir for bounded pruning.
// local
fn xac_macro_comp_files(names: XacStrList, acc: XacStrList) -> XacStrList {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let ok = if (name.len() == 76) {
            if al_truthy(&(xac_starts_with_p(name, "comp_"))) {
                if al_truthy(&(xac_str_ends_with_p(name, ".sha256"))) {
                    xac_macro_hex64_loop((&name[5..69] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xac_macro_comp_files(tail(names), (if al_truthy(&(ok)) { cons(name, acc) } else { acc }))
    }
}

/// Unlink excess `comp_*.sha256` sidecars beyond the small per-directory cap, never removing `keep`.
// local
// !caps: !fs
fn xac_macro_prune_comp_loop(dir: String, files: XacStrList, keep: String, excess: i64) -> Val {
    if (files.is_none() || (excess <= 0)) {
        None
    } else {
        let p = xac_path_join(dir, head(files));
        let rm = (if (p == keep) { 0 } else { (if al_truthy(&(sys_unlink(p))) { 1 } else { 0 }) });
        xac_macro_prune_comp_loop(dir, tail(files), keep, al_wrap((excess - rm)))
    }
}

/// Atomically publish a cached compiler SHA-256 sidecar (mode 0600) and cap total `comp_*.sha256` files at 16.
// local
// !caps: (!fs !try)
fn xac_macro_publish_comp_sha(dir: String, cf: String, digest: String) -> Val {
    let id = xac_read_proc_uuid();
    if al_truthy(&(id)) {
        let tmp = xac_path_join(dir, concat(".tmp.", id, ".sha256"));
        let _ = xa_try(
            (|| {
                if (al_truthy(&(bytes_write_file(digest, tmp, 384))) && al_truthy(&(sys_rename(tmp, cf)))) {
                    let cfs = xac_macro_comp_files(sys_readdir(dir), None);
                    let n = cfs.len();
                    if (n > 16) {
                        xac_macro_prune_comp_loop(dir, cfs, cf, al_wrap((n - 16)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            })
        );
        sys_unlink(tmp);
        None
    } else {
        None
    }
}

/// Hash small compilers/wrappers (<=256 KiB) directly in-process with zero forks; cache full SHA-256 of larger
/// binaries (<=64 MiB) in a private `comp_*.sha256` sidecar keyed by `(path, dev:ino:size:mtime_ns:ctime_ns:mode)`.
// local
// !caps: (!fs !exec !try)
fn xac_macro_compiler_digest(dir: String, path: String, size: i64) -> Val {
    let r = xa_try(
        (|| {
            if (size <= 262144) {
                let body = read_file(path);
                if (body.len() == size) {
                    xac_macro_digest(body)
                } else {
                    None
                }
            } else {
                let sfp = xac_macro_compiler_stat_fp(path);
                if sfp.is_none() {
                    None
                } else if (size > 67108864) {
                    concat("stat:", sfp)
                } else {
                    let cf = xac_path_join(dir, concat("comp_", xac_macro_digest(concat("comp-sha-v1\n", path, "\n", sfp)), ".sha256"));
                    let hit = xac_macro_read_comp_sha(cf);
                    if stringp(hit) {
                        hit
                    } else {
                        let body = read_file(path);
                        if ((body.len() == size) && (sfp == xac_macro_compiler_stat_fp(path))) {
                            let h = xac_macro_digest(body);
                            xac_macro_publish_comp_sha(dir, cf, h);
                            h
                        } else {
                            None
                        }
                    }
                }
            }
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Bind both tiers to the resolved compiler's stat tuple and full content fingerprint. Failed probes bypass caching.
// local
// !caps: (!fs !exec !try)
fn xac_macro_context(opts: XacOpts, compiler: String) -> Val {
    let dir = xac_macro_cache_dir(opts);
    let path = (if al_truthy(&(dir)) { xac_realpath(compiler) } else { None });
    let st = (if al_truthy(&(path)) { xac_try_stat(path) } else { None });
    let digest = if al_truthy(&(xac_stat_regular_p(st))) {
        xac_macro_compiler_digest(dir, path, head(st))
    } else {
        None
    };
    if (al_truthy(&(digest)) && (st == xac_try_stat(path))) {
        cons(dir, format_sexp(vec![path, st, digest]))
    } else {
        None
    }
}

/// Invalidate pre-fix cache entries while keeping whole-program and private-module namespaces distinct.
// local
fn xac_macro_key(ctx: Val, kind: String, src: String) -> String {
    xac_macro_digest(concat((if (kind == "prog") { "alien-macro-cache-v4\n" } else { "alien-macro-cache-v5\n" }), kind, "\n", tail(ctx), "\n", src))
}

/// Give an entry's payload and sidecar the same basename.
// local
fn xac_macro_entry(ctx: Val, kind: String, key: String) -> String {
    xac_path_join(head(ctx), concat(kind, "_", key))
}

/// Verify a private regular payload and its exact digest; return bytes, never an unchecked path.
// local
// !caps: (!fs-ro !try)
fn xac_macro_read(entry: String) -> Val {
    let src = concat(entry, ".aln");
    let sum_2 = concat(entry, ".sha256");
    let ss = xac_try_lstat(sum_2);
    let ps = if (al_truthy(&(ss)) && (nth(2, ss) == 33152) && (head(ss) == 64)) {
        xac_try_lstat(src)
    } else {
        None
    };
    if (al_truthy(&(ps)) && (nth(2, ps) == 33152) && (head(ps) <= 33554432)) {
        let r = xa_try(
            (|| {
                let body = read_file(src);
                if (read_file(sum_2) == xac_macro_digest(body)) {
                    body
                } else {
                    None
                }
            })
        );
        if al_eq(al_at(r, 0), sym("ok")) {
            al_at(r, 1)
        } else {
            None
        }
    } else {
        None
    }
}

/// Identify only entries in this cache's namespace for best-effort bounded pruning.
// local
fn xac_macro_prune_stems(names: XacStrList, acc: XacStrList) -> XacStrList {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let n = name.len();
        let suffix = (if al_truthy(&(xac_str_ends_with_p(name, ".aln"))) { 4 } else { (if al_truthy(&(xac_str_ends_with_p(name, ".sha256"))) { 7 } else { 0 }) });
        let stem = (&name[0..al_wrap((n - suffix))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let valid = if (suffix > 0) {
            if al_truthy(&(al_or(
                    (if (stem.len() == 68) { xac_starts_with_p(stem, "mod_") } else { None }),
                    || if (stem.len() == 69) {
                        al_or(xac_starts_with_p(stem, "skip_"), || xac_starts_with_p(stem, "prog_"))
                    } else {
                        None
                    }
                ))) {
                xac_uuid_chars_p(stem, al_wrap((stem.len() - 64)), stem.len())
            } else {
                None
            }
        } else {
            None
        };
        xac_macro_prune_stems(tail(names), (if al_truthy(&(valid)) { cons(stem, acc) } else { acc }))
    }
}

/// Remove cache pairs when the number of artifact files exceeds twice the entry budget.
// local
// !caps: !fs
fn xac_macro_prune_loop(dir: String, stems: XacStrList, keep: String, excess: i64) -> Val {
    if (stems.is_none() || (excess <= 0)) {
        None
    } else {
        let entry = xac_path_join(dir, head(stems));
        let removed = if (entry == keep) {
            0
        } else {
            al_wrap(((if al_truthy(&(sys_unlink(concat(entry, ".aln")))) { 1 } else { 0 }) + (if al_truthy(&(sys_unlink(concat(entry, ".sha256")))) { 1 } else { 0 })))
        };
        xac_macro_prune_loop(dir, tail(stems), keep, al_wrap((excess - removed)))
    }
}

/// Reap only regular staging files in our namespace that predate this publication by at least a day.
// local
// !caps: (!fs !try)
fn xac_macro_prune_temps(dir: String, names: XacStrList, cutoff: i64) -> Val {
    if names.is_none() {
        None
    } else {
        let name = head(names);
        let n = name.len();
        let end = (if al_truthy(&(xac_str_ends_with_p(name, ".aln"))) { al_wrap((n - 4)) } else { (if al_truthy(&(xac_str_ends_with_p(name, ".sha256"))) { al_wrap((n - 7)) } else { 0 }) });
        if ((end >= 41) &&
            (end <= 69) &&
            al_truthy(&(xac_starts_with_p(name, ".tmp."))) &&
            al_truthy(&(xac_uuid_chars_p(name, 5, end)))) {
            let path = xac_path_join(dir, name);
            let st = xac_try_lstat(path);
            if (al_truthy(&(xac_stat_regular_p(st))) && (nth(1, st) < cutoff)) {
                sys_unlink(path);
            }
        }
        xac_macro_prune_temps(dir, tail(names), cutoff)
    }
}

/// Publish checked pairs atomically. A corrupt pair is replaced, not unlinked by racing readers.
// local
// !caps: (!fs !try)
fn xac_macro_publish(ctx: Val, entry: String, body: String) -> Val {
    let id = (if (body.len() <= 33554432) { xac_read_proc_uuid() } else { None });
    if al_truthy(&(id)) {
        let dir = head(ctx);
        let tmp = xac_path_join(dir, concat(".tmp.", id));
        let s = concat(tmp, ".sha256");
        let p = concat(tmp, ".aln");
        let _ = xa_try(
            (|| {
                if (al_truthy(&(bytes_write_file(xac_macro_digest(body), s, 384))) &&
                    al_truthy(&(bytes_write_file(body, p, 384))) &&
                    al_truthy(&(sys_rename(s, concat(entry, ".sha256")))) &&
                    al_truthy(&(sys_rename(p, concat(entry, ".aln"))))) {
                    let names = sys_readdir(dir);
                    let published = xac_try_lstat(concat(entry, ".aln"));
                    let stems = xac_macro_prune_stems(names, None);
                    let n = stems.len();
                    if al_truthy(&(published)) {
                        xac_macro_prune_temps(dir, names, (nth(1, published) - 86400));
                    }
                    if (n > 1024) {
                        xac_macro_prune_loop(dir, stems, entry, al_wrap((n - 1024)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            })
        );
        sys_unlink(s);
        sys_unlink(p);
        None
    } else {
        None
    }
}

/// Delete only private staging files or directories. Cache entries are never passed to cleanup.
// local
// !caps: (!fs !exec !try)
fn xac_cleanup_source_stage(pair: Val) -> Val {
    if al_truthy(&(pair)) {
        let tok = head(pair);
        if al_eq(tok, sym("file")) {
            let _ = xa_try(
                (|| {
                    sys_unlink(tail(pair))
                })
            );
            None
        } else {
            xac_rm_temp_dir(tok)
        }
    } else {
        None
    }
}

/// Snapshot source in private staging so a later cache replacement or prune cannot change compiler input.
// local
// !caps: (!fs !exec !try)
fn xac_stage_source(src: String) -> XacResult<Val> {
    let sf = xac_alloc_staging_file(xac_tmp_base(), src);
    if al_truthy(&(sf)) {
        cons(true, sf)
    } else {
        xac_let_ok_with(e(cons(None, e)), dir(xac_mktemp_dir("xa_cli_src"))(), {
            let path = xac_path_join(dir, "source.aln");
            let r = xa_try(
                (|| {
                    bytes_write_file(src, path, 384)
                })
            );
            if al_eq(al_at(r, 0), sym("ok")) {
                cons(true, cons(dir, path))
            } else {
                xac_rm_temp_dir(dir);
                cons(None, "cannot write temporary source")
            }
        })
    }
}

/// Run the native pure macro expander, preserving the subprocess's status and diagnostics.
// local
// !caps: !exec
fn xac_macro_run(runner: Val, entry: String, path: String) -> Val {
    sys_exec(
        append(head(runner), vec![tail(runner), "--call", entry, "--aln-file-arg", path, "--raw"]),
        ""
    )
}

/// Expand the exact bytes used as the cache key, not an input path that may have changed.
// local
// !caps: (!fs !exec !try)
fn xac_macro_run_snapshot(runner: Val, entry: String, src: String) -> Val {
    let st = xac_stage_source(src);
    if al_truthy(&(head(st))) {
        let pair = tail(st);
        let r = xa_try(
            (|| {
                xac_macro_run(runner, entry, tail(pair))
            })
        );
        xac_cleanup_source_stage(pair);
        if al_eq(al_at(r, 0), sym("ok")) {
            al_at(r, 1)
        } else {
            vec![1, "", format_sexp(al_at(r, 1))]
        }
    } else {
        vec![1, "", tail(st)]
    }
}

/// Return the cached whole-program expansion or expand/publish an exact snapshot on a miss. An expansion the
/// compiler marked non-cacheable (a module program whose flattened text drops module privacy) is never published,
/// so a later build compiles the original source instead of reusing privacy-losing text.
// local
// !caps: (!fs !exec !try)
fn xac_macro_program(runner: Val, ctx: Val, path: String, src: String) -> Val {
    if ctx.is_none() {
        xac_macro_run(runner, "xa-expand-program-source", path)
    } else {
        let entry = xac_macro_entry(ctx, "prog", xac_macro_key(ctx, "prog", src));
        let hit = xac_macro_read(entry);
        if stringp(hit) {
            vec![0, hit, ""]
        } else {
            let r = xac_macro_run_snapshot(runner, "xa-expand-program-source", src);
            if ((nth(0, r) == 0) && (!(al_truthy(&(xac_macro_nocache_p(nth(1, r))))))) {
                xac_macro_publish(ctx, entry, nth(1, r));
            }
            r
        }
    }
}

/// Whether an expansion carries the compiler's non-cacheable marker line.
// local
fn xac_macro_nocache_p(txt: String) -> bool {
    string_eq_at(txt, 0, ";; xa-mod-flat:")
}

/// Release the staging snapshot of an expansion. It never points at a cache entry.
// !caps: (!fs !exec !try)
pub fn xac_cleanup_mac(mpair: Val) -> Val {
    xac_cleanup_source_stage(mpair)
}

/// Check whether any top-level form in `forms` is a surviving `(defmacro ...)`.
// local
fn xac_forms_have_defmacro_p(forms: Val) -> bool {
    if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "defmacro")) {
            true
        } else {
            xac_forms_have_defmacro_p(tail(forms))
        }
    }
}

/// Detect surviving top-level `defmacro` forms in an expanded payload so compile/JIT never runs a spurious second pass.
// local
fn xac_expanded_has_defmacro_p(txt: String) -> bool {
    if al_truthy(&(xac_may_have_defmacro_p(txt))) {
        {
            let r = xac_parse_lisp(txt);
            if al_truthy(&(head(r))) {
                xac_forms_have_defmacro_p(tail(r))
            } else {
                true
            }
        }
    } else {
        None
    }
}

/// For compile/JIT, only split out expansion when caching is available. Tooling must expand even without it.
// local
// !caps: (!fs !exec !try)
fn xac_expand_macro_input(opts: XacOpts, runner: Val, src_path: String, src: String, bundle: Val, required: bool) -> XacTagged<Val> {
    let ctx = if al_truthy(&(bundle)) {
        al_at(head(bundle), 1)
    } else {
        xac_macro_context(opts, tail(runner))
    };
    if (al_truthy(&(ctx)) || al_truthy(&(required))) {
        let r = xac_macro_program(runner, ctx, src_path, src);
        if (nth(0, r) == 0) {
            if ((!al_truthy(&(required))) &&
                (al_truthy(&(xac_expanded_has_defmacro_p(nth(1, r)))) ||
                    al_truthy(&(xac_macro_nocache_p(nth(1, r)))))) {
                cons(sym("direct"), src_path)
            } else {
                xac_let_ok_with(e((if al_truthy(&(required)) { cons(sym("err"), e) } else { cons(sym("direct"), src_path) })), (stage(xac_stage_source(nth(1, r))))(), cons(sym("expanded"), stage))
            }
        } else if al_truthy(&(required)) {
            cons(sym("err"), xac_pick_err_msg(nth(1, r), nth(2, r), "macro expansion failed"))
        } else {
            cons(sym("direct"), src_path)
        }
    } else {
        cons(sym("direct"), src_path)
    }
}

/// Reuse the validated compiler when the bundler already resolved it for Tier 1.
// local
// !caps: (!fs-ro !exec !try)
fn xac_bundle_compiler(opts: XacOpts, self_dir: String, bundle: Val) -> XacResult<String> {
    let runner = (if al_truthy(&(bundle)) { al_at(head(bundle), 2) } else { None });
    if al_truthy(&(runner)) {
        cons(true, tail(runner))
    } else {
        xac_resolve_compiler(opts, self_dir)
    }
}

/// Expand likely macro sources for tooling; return tagged read failures for the caller's bundle cleanup.
// !caps: (!fs !exec !try)
pub fn xac_maybe_expand_macros(opts: XacOpts, self_dir: String, src_path: String, bundle: Val) -> XacTagged<Val> {
    let r = xa_try(
        (|| {
            read_file(src_path)
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        cons(sym("err"), format_sexp(al_at(r, 1)))
    } else if (!(al_truthy(&(xac_may_have_defmacro_p(al_at(r, 1)))))) {
        cons(sym("direct"), src_path)
    } else {
        xac_let_ok_with(e(cons(sym("err"), e)), (compiler(xac_bundle_compiler(opts, self_dir, bundle)))(), xac_expand_macro_input(opts, cons(None, compiler), src_path, al_at(r, 1), bundle, true))
    }
}

/// Skip expansion when the source has no macro token. Report required reads as tagged errors so callers can clean up.
// local
// !caps: (!fs !exec !try)
fn xac_macro_source_input(opts: XacOpts, runner: Val, src_path: String, bundle: Val, required: bool) -> XacTagged<Val> {
    let r = xa_try(
        (|| {
            read_file(src_path)
        })
    );
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        if al_truthy(&(required)) {
            cons(sym("err"), format_sexp(al_at(r, 1)))
        } else {
            cons(sym("direct"), src_path)
        }
    } else if al_truthy(&(xac_may_have_defmacro_p(al_at(r, 1)))) {
        xac_expand_macro_input(opts, runner, src_path, al_at(r, 1), bundle, required)
    } else {
        cons(sym("direct"), src_path)
    }
}

/// Opportunistically expand for compile/JIT, falling back to the original compiler path after a failed cache probe.
// local
// !caps: (!fs !exec !try)
fn xac_macro_compile_input(opts: XacOpts, runner: Val, src_path: String, bundle: Val) -> XacTagged<Val> {
    if al_truthy(&(xac_macro_cache_enabled_p(opts))) {
        let r = xa_try(
            (|| {
                xac_macro_source_input(opts, runner, src_path, bundle, None)
            })
        );
        if al_eq(al_at(r, 0), sym("ok")) {
            al_at(r, 1)
        } else {
            cons(sym("direct"), src_path)
        }
    } else {
        cons(sym("direct"), src_path)
    }
}

/// Find the first active CLI option key in ks rejected by a mode's allowed-key predicate.
pub fn xac_find_bad_opt_key(ks: XacStrList, opts: XacOpts, allowed_p: impl Fn(String) -> bool) -> Val {
    if ks.is_none() {
        None
    } else {
        let k = head(ks);
        if ((!opts.get(k).is_none()) && (!al_truthy(&(allowed_p(k))))) {
            k
        } else {
            xac_find_bad_opt_key(tail(ks), opts, allowed_p)
        }
    }
}

/// Whitelist option keys permitted alongside --expand-macros.
pub fn xac_expand_macros_allowed_key_p(k: String) -> bool {
    (
        (k == "lean-out-flag") ||
        (
            (k == "expand-macros") ||
            (
                (k == "file") ||
                (
                    (k == "orig-file") ||
                    (
                        (k == "lean-out") ||
                        (
                            (k == "compiler") ||
                            ((k == "lib-dir") || ((k == "no-macro-cache") || ((k == "json") || (k == "assemble"))))
                        )
                    )
                )
            )
        )
    )
}

/// Find the first active CLI option key incompatible with --expand-macros.
pub fn xac_expand_macros_bad_key(ks: XacStrList, opts: XacOpts) -> Val {
    xac_find_bad_opt_key(ks, opts, xac_expand_macros_allowed_key_p)
}

/// Validate that --expand-macros is not combined with conflicting flags.
pub fn xac_expand_macros_conflict_err(opts: XacOpts) -> Val {
    let badk = xac_expand_macros_bad_key(map_keys(opts), opts);
    if badk.is_none() {
        None
    } else {
        concat("--expand-macros cannot be combined with ", xac_flag_for_key(opts, badk))
    }
}

/// Guard --out for --expand-macros/--emit-air against control chars, symlinks, input aliasing, and directories.
// !caps: (!fs-ro !exec !try)
pub fn xac_validate_expand_out(opts: XacOpts, out_p: Val, compiler: String) -> Val {
    if out_p.is_none() {
        None
    } else if ((out_p.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(out_p)))) {
        concat("invalid --out path: ", out_p)
    } else {
        let shit = xac_path_symlink_hit(out_p);
        if (!shit.is_none()) {
            concat("Security error: refusing symlinked --out path: ", shit)
        } else if al_truthy(&(xac_build_output_alias_p(opts, out_p, compiler))) {
            "output aliases a compiler input"
        } else if al_truthy(&({
            let st = xac_try_stat(out_p);
            (if al_truthy(&(st)) { nth(3, st) } else { None })
        })) {
            concat("--out path is a directory: ", out_p)
        } else {
            None
        }
    }
}

/// Handle --expand-macros: bundle imports, run xa-expand-program-source in the compiler, and emit to stdout or --out.
// !caps: (!io !fs !exec !try)
pub fn xac_do_expand_macros(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let file_p = opts.get("file");
    let conf_err = xac_expand_macros_conflict_err(opts);
    if (!conf_err.is_none()) {
        xac_err_opts(opts, "expand-macros", conf_err, 1, t0)
    } else if file_p.is_none() {
        xac_err_opts(opts, "expand-macros", "--expand-macros requires --file <path>", 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, "expand-macros", concat("input file not found: ", file_p), 1, t0)
    } else {
        xac_let_tagged(e(xac_err_opts(opts, "expand-macros", e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_ok_with(e(
            {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "expand-macros", e, 1, t0)
            }
        ), (compiler(xac_bundle_compiler(opts, self_dir, bpair)))(), {
            let out_p = opts.get("lean-out");
            let oerr = xac_validate_expand_out(opts, out_p, compiler);
            if (!oerr.is_none()) {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "expand-macros", oerr, 1, t0)
            } else {
                let probe = xa_try(
                    (|| {
                        let src = read_file(work_path);
                        let ctx = if al_truthy(&(bpair)) {
                            al_at(head(bpair), 1)
                        } else {
                            if al_truthy(&(xac_may_have_defmacro_p(src))) {
                                xac_macro_context(opts, compiler)
                            } else {
                                None
                            }
                        };
                        xac_macro_program(cons(None, compiler), ctx, work_path, src)
                    })
                );
                let ex = if al_eq(al_at(probe, 0), sym("ok")) {
                    al_at(probe, 1)
                } else {
                    vec![1, "", format_sexp(al_at(probe, 1))]
                };
                let rc = nth(0, ex);
                let out = nth(1, ex);
                let err = nth(2, ex);
                let nrc = xac_norm_rc(rc);
                xac_cleanup_bundle(bpair);
                if (!(rc == 0)) {
                    if al_truthy(&(opts.get("json"))) {
                        xac_emit_json_err("expand-macros", xac_pick_err_msg(out, err, "macro expansion failed"), nrc, t0)
                    } else {
                        xac_forward_io(out, err);
                        nrc
                    }
                } else {
                    let out_txt = (if ((out.len() > 0) && (!(al_at(out, -1) == 10))) { concat(out, "\n") } else { out });
                    let wres = if out_p.is_none() {
                        vec![sym("ok"), None]
                    } else {
                        xa_try(
                            (|| {
                                write_file(out_p, out_txt)
                            })
                        )
                    };
                    if (!(al_eq(al_at(wres, 0), sym("ok")))) {
                        xac_err_opts(opts, "expand-macros", concat("cannot write --out file ", out_p, ": ", (if stringp(al_at(wres, 1)) { al_at(wres, 1) } else { format_sexp(al_at(wres, 1)) })), 1, t0)
                    } else if al_truthy(&(opts.get("json"))) {
                        print(
                            bytes_concat(
                                vec![
                                    "{\"ok\":true,\"stage\":\"expand-macros\",\"file\":",
                                    xac_json_str(xac_orig_label(opts, "file")),
                                    if out_p.is_none() {
                                        concat(",\"stdout\":", xac_json_str(out))
                                    } else {
                                        concat(",\"out\":", xac_json_str(out_p))
                                    },
                                    ",\"rc\":0,\"ms\":",
                                    xac_format_ms((sys_time_ns() - t0)),
                                    "}"
                                ]
                            )
                        );
                        0
                    } else {
                        if out_p.is_none() {
                            xac_forward_io(out, err);
                        }
                        0
                    }
                }
            }
        }))
    }
}

/// Whitelist option keys permitted alongside --emit-air / --emit-air-l.
pub fn xac_emit_air_allowed_key_p(k: String) -> bool {
    (
        (k == "lean-out-flag") ||
        (
            (k == "lean-out") ||
            (
                (k == "emit-air") ||
                (
                    (k == "emit-air-l") ||
                    (
                        (k == "no-macro-cache") ||
                        (
                            (k == "file") ||
                            (
                                (k == "orig-file") ||
                                (
                                    (k == "compiler") ||
                                    (
                                        (k == "lib-dir") ||
                                        (
                                            (k == "caps") ||
                                            (
                                                (k == "shake") ||
                                                (
                                                    (k == "no-shake") ||
                                                    (
                                                        (k == "o2") ||
                                                        ((k == "o1-set") || ((k == "strict-types") || ((k == "json") || (k == "assemble"))))
                                                    )
                                                )
                                            )
                                        )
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

/// Find the first active CLI option key incompatible with --emit-air / --emit-air-l.
pub fn xac_emit_air_bad_key(ks: XacStrList, opts: XacOpts) -> Val {
    xac_find_bad_opt_key(ks, opts, xac_emit_air_allowed_key_p)
}

/// Reject mutually exclusive or unsupported flag combinations with --emit-air / --emit-air-l.
pub fn xac_emit_air_conflict_err(opts: XacOpts) -> Val {
    if (al_truthy(&(opts.get("emit-air"))) && al_truthy(&(opts.get("emit-air-l")))) {
        "--emit-air and --emit-air-l are mutually exclusive"
    } else if (!opts.get("manifest").is_none()) {
        "--emit-air/--emit-air-l does not support --aln-manifest (use --file <path>)"
    } else if al_truthy(&(xac_has_bad_ctrl_p(opts.get("caps")))) {
        "unsafe control character in --caps"
    } else {
        let badk = xac_emit_air_bad_key(map_keys(opts), opts);
        if badk.is_none() {
            None
        } else {
            concat((if al_truthy(&(opts.get("emit-air-l"))) { "--emit-air-l" } else { "--emit-air" }), " cannot be combined with ", xac_flag_for_key(opts, badk))
        }
    }
}

/// Serialize caps, shake, and O2 options into the S-expression arg list for AIR text emission.
pub fn xac_emit_air_args_str(opts: XacOpts) -> String {
    let caps_str = al_map_get_or(opts, "caps", "all");
    concat("(", xac_lisp_str(caps_str), " ", (if al_truthy(&(opts.get("shake"))) { "t " } else { "nil " }), (if al_truthy(&(opts.get("o2"))) { "t)" } else { "nil)" }))
}

/// Handle --emit-air and --emit-air-l: bundle imports, invoke the compiler's AIR text emitter, and write stdout or --out.
// !caps: (!io !fs !exec !try)
pub fn xac_do_emit_air(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let is_l = opts.get("emit-air-l");
    let stage = (if al_truthy(&(is_l)) { "emit-air-l" } else { "emit-air" });
    let file_p = opts.get("file");
    let conf_err = xac_emit_air_conflict_err(opts);
    if (!conf_err.is_none()) {
        xac_err_opts(opts, stage, conf_err, 1, t0)
    } else if file_p.is_none() {
        xac_err_opts(opts, stage, concat("--", stage, " requires --file <path>"), 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, stage, concat("input file not found: ", file_p), 1, t0)
    } else {
        xac_let_tagged(e(xac_err_opts(opts, stage, e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_ok_with(e(
            {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, stage, e, 1, t0)
            }
        ), (compiler(xac_bundle_compiler(opts, self_dir, bpair)))(), {
            let out_p = opts.get("lean-out");
            let oerr = xac_validate_expand_out(opts, out_p, compiler);
            if (!oerr.is_none()) {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, stage, oerr, 1, t0)
            } else {
                let entry = (if al_truthy(&(is_l)) { "xa-emit-air-l-text" } else { "xa-emit-air-text" });
                let cmd0 = vec![
                    compiler,
                    "--call",
                    entry,
                    "--aln-file-arg",
                    work_path,
                    "--args",
                    xac_emit_air_args_str(opts),
                    "--raw"
                ];
                let cmd = if al_truthy(&(opts.get("strict-types"))) {
                    append(cmd0, vec!["--strict-types"])
                } else {
                    cmd0
                };
                let ex = sys_exec(cmd, "");
                let rc = nth(0, ex);
                let out = nth(1, ex);
                let err = nth(2, ex);
                let nrc = xac_norm_rc(rc);
                xac_cleanup_bundle(bpair);
                if (!(rc == 0)) {
                    if al_truthy(&(opts.get("json"))) {
                        xac_emit_json_err(stage, xac_pick_err_msg(out, err, "AIR emission failed"), nrc, t0)
                    } else {
                        xac_forward_io(out, err);
                        nrc
                    }
                } else {
                    let out_txt = (if ((out.len() > 0) && (!(al_at(out, -1) == 10))) { concat(out, "\n") } else { out });
                    let wres = if out_p.is_none() {
                        vec![sym("ok"), None]
                    } else {
                        xa_try(
                            (|| {
                                write_file(out_p, out_txt)
                            })
                        )
                    };
                    if (!(al_eq(al_at(wres, 0), sym("ok")))) {
                        xac_err_opts(opts, stage, concat("cannot write --out file ", out_p, ": ", (if stringp(al_at(wres, 1)) { al_at(wres, 1) } else { format_sexp(al_at(wres, 1)) })), 1, t0)
                    } else if al_truthy(&(opts.get("json"))) {
                        print(
                            bytes_concat(
                                vec![
                                    "{\"ok\":true,\"stage\":",
                                    xac_json_str(stage),
                                    ",\"file\":",
                                    xac_json_str(xac_orig_label(opts, "file")),
                                    if out_p.is_none() {
                                        concat(",\"stdout\":", xac_json_str(out_txt))
                                    } else {
                                        concat(",\"out\":", xac_json_str(out_p))
                                    },
                                    ",\"rc\":0,\"ms\":",
                                    xac_format_ms((sys_time_ns() - t0)),
                                    "}"
                                ]
                            )
                        );
                        0
                    } else {
                        if out_p.is_none() {
                            xac_forward_io(out_txt, err);
                        }
                        0
                    }
                }
            }
        }))
    }
}

/// Return the smaller non-negative position of a and b, or -1 when both are negative.
// local
fn xac_min_pos(a: i64, b: i64) -> i64 {
    if ((a >= 0) && (b >= 0)) {
        if (a < b) {
            a
        } else {
            b
        }
    } else if (a >= 0) {
        a
    } else {
        b
    }
}

/// Find earliest index >= start where s[st..st+5] matches ASCII case-insensitive "import",
/// scanning on the rarer 'p'/'P' byte at offset +2 to minimize candidate probes.
// local
fn xac_find_import_ci_from(s: String, i: i64, last: i64, p_lo: i64, p_hi: i64) -> i64 {
    let p1 = (if ((p_lo == -2) || ((p_lo >= 0) && (p_lo < i))) { bytes_find_byte(s, i, 112) } else { p_lo });
    let p2 = (if ((p_hi == -2) || ((p_hi >= 0) && (p_hi < i))) { bytes_find_byte(s, i, 80) } else { p_hi });
    let hit = xac_min_pos(p1, p2);
    if ((hit < 0) || (hit > last)) {
        -1
    } else {
        let st = al_wrap((hit - 2));
        if (((bytes_u32_at(s, st) & 3755991007) == 1330662729) &&
            ((bytes_u32_at(s, hit) & 3755991007) == 1414680400)) {
            st
        } else {
            xac_find_import_ci_from(s, al_wrap((hit + 1)), last, p1, p2)
        }
    }
}

/// Return earliest index >= start where case-insensitive "import" occurs in s, or -1.
// local
fn xac_find_import_pos(s: String, start: i64, n: i64) -> i64 {
    if (al_wrap((start + 6)) > n) {
        -1
    } else {
        xac_find_import_ci_from(s, al_wrap((start + 2)), al_wrap((n - 4)), -2, -2)
    }
}

/// Search only at a candidate i/I. Folding bit 5 matches ASCII case pairs without copying the source.
pub fn xac_find_import_case(s: String, i: i64, last: i64, lead: i64) -> bool {
    let p = bytes_find_byte(s, i, lead);
    if (p >= 0) {
        if (p <= last) {
            if (((bytes_u32_at(s, p) & 3755991007) == 1330662729) &&
                    ((bytes_u32_at(s, al_wrap((p + 2))) & 3755991007) == 1414680400)) {
                true
            } else {
                xac_find_import_case(s, al_wrap((p + 1)), last, lead)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Strictly O(n) string-body skipper retaining the next '"' position across non-quote escapes (\n, \\, etc.).
// local
fn xac_skip_str_body_q(s: String, i: i64, n: i64, q: i64) -> i64 {
    if (i >= n) {
        -1
    } else {
        let q1 = (if ((q == -2) || ((q >= 0) && (q < i))) { bytes_find_byte(s, i, 34) } else { q });
        if (q1 < 0) {
            -1
        } else {
            let bs = bytes_find_byte(s, i, 92);
            if ((bs < 0) || (bs > q1)) {
                al_wrap((q1 + 1))
            } else if (al_wrap((bs + 1)) >= n) {
                -1
            } else {
                xac_skip_str_body_q(s, al_wrap((bs + 2)), n, q1)
            }
        }
    }
}

/// Advance past a double-quoted string literal body starting at i in O(n) time, returning index after closing '"' or -1 on EOF.
pub fn xac_skip_str_body(s: String, i: i64, n: i64) -> i64 {
    xac_skip_str_body_q(s, i, n, -2)
}

/// Jump-scan outside strings and ';' comments for '|' or case-insensitive "import" using cached native byte-search cursors.
// local
fn xac_scan_code_import_fast(s: String, i: i64, n: i64, nq: i64, ns: i64, nb: i64, ni: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let b1 = (if ((nb == -2) || ((nb >= 0) && (nb < i))) { bytes_find_byte(s, i, 124) } else { nb });
        let i1 = (if ((ni == -2) || ((ni >= 0) && (ni < i))) { xac_find_import_pos(s, i, n) } else { ni });
        let hit = xac_min_pos(b1, i1);
        if (hit < 0) {
            None
        } else {
            let q1 = (if ((nq == -2) || ((nq >= 0) && (nq < i))) { bytes_find_byte(s, i, 34) } else { nq });
            let s1 = (if ((ns == -2) || ((ns >= 0) && (ns < i))) { bytes_find_byte(s, i, 59) } else { ns });
            let delim = xac_min_pos(q1, s1);
            if ((delim < 0) || (hit < delim)) {
                true
            } else if (delim == q1) {
                let nxt = xac_skip_str_body(s, al_wrap((delim + 1)), n);
                if (nxt < 0) {
                    true
                } else {
                    xac_scan_code_import_fast(s, nxt, n, -2, s1, b1, i1)
                }
            } else {
                let nl = bytes_find_byte(s, al_wrap((delim + 1)), 10);
                if (nl < 0) {
                    None
                } else {
                    xac_scan_code_import_fast(s, al_wrap((nl + 1)), n, q1, -2, b1, i1)
                }
            }
        }
    }
}

/// Return nil when no '|' or case-insensitive "import" occurs outside strings and comments, skipping full AST parse.
pub fn xac_src_may_have_import_code_p(s: String) -> bool {
    let n = s.len();
    let st = xac_skip_shebang(s, n);
    xac_scan_code_import_fast(s, st, n, -2, -2, -2, -2)
}

/// Preserve the conservative reader gate: import text anywhere, bars, or backslashes trigger the full parse.
pub fn xac_may_have_import_p(s: Val) -> bool {
    (
        (!s.is_none()) &&
        (
            (bytes_find_byte(s, 0, 124) >= 0) ||
            ((bytes_find_byte(s, 0, 92) >= 0) || (xac_find_import_pos(s, 0, s.len()) >= 0))
        )
    )
}

/// Check whether a byte is a valid leading character of a dotted module path segment (letter or underscore).
pub fn xac_mod_seg_start_p(c: i64) -> bool {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Check whether a byte is valid inside a module path segment (alphanumeric, underscore, or hyphen).
pub fn xac_mod_seg_char_p(c: i64) -> bool {
    al_or(xac_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Validate dot-separated module segments (at most 8 segments, no empty segments, safe identifier charset).
pub fn xac_valid_mod_name_loop(s: String, i: i64, n: i64, seg_len: i64, seg_cnt: i64) -> bool {
    if (i >= n) {
        ((seg_len > 0) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((seg_len == 0) || (seg_cnt >= 8)) {
                None
            } else {
                xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
            }
        } else if (seg_len == 0) {
            if al_truthy(&(xac_mod_seg_start_p(c))) {
                xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(&(xac_mod_seg_char_p(c))) {
            xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        } else {
            None
        }
    }
}

/// Enforce module name syntax (1..64 bytes, safe dotted segments) to block path traversal in (import ...).
pub fn xac_valid_mod_name_p(name: Val) -> bool {
    if (name.is_none() || (!stringp(name))) {
        None
    } else {
        let n = name.len();
        if ((n == 0) || (n > 64)) {
            None
        } else {
            xac_valid_mod_name_loop(name, 0, n, 0, 1)
        }
    }
}

/// Tail-recursively split a validated dotted module name on '.' into path segments.
pub fn xac_split_mod_segs_loop(s: String, i: i64, n: i64, start: i64, acc: XacStrList) -> XacStrList {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xac_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xac_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a module name like 'a.b.c' into relative directory/file segments.
pub fn xac_split_mod_segs(name: String) -> XacStrList {
    xac_split_mod_segs_loop(name, 0, name.len(), 0, None)
}

/// Test via sys-lstat whether a path (with trailing slashes stripped) is itself a symbolic link.
// !caps: (!fs-ro !try)
pub fn xac_symlink_p(path: Val) -> bool {
    if (path.is_none() || (path.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(path)))) {
        None
    } else {
        xac_lstat_symlink_p(xac_strip_trailing_slashes(path))
    }
}

/// Check via sys-stat that a path exists and is a directory.
// !caps: (!fs-ro !try)
pub fn xac_dir_p(p: String) -> bool {
    let st = xac_try_stat(p);
    ((!st.is_none()) && (!(nth(3, st)).is_none()))
}

/// Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
pub fn xac_proc_env_find_loop(buf: String, pos: i64, n: i64, name: String, nlen: i64) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let elen = al_wrap((end - pos));
        if ((elen > nlen) &&
            (al_at(buf, al_wrap((pos + nlen))) == 61) &&
            al_truthy(&(xac_match_at_loop(buf, pos, name, 0, nlen)))) {
            cons(
                true,
                (&buf[al_wrap((pos + al_wrap((nlen + 1))))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            xac_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)
        }
    }
}

/// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
pub fn xac_getenv(name: String) -> Val {
    let pr = xa_try(
        (|| {
            read_file("/proc/self/environ")
        })
    );
    if al_eq(al_at(pr, 0), sym("ok")) {
        let buf = al_at(pr, 1);
        let hit = xac_proc_env_find_loop(buf, 0, buf.len(), name, name.len());
        if hit.is_none() {
            None
        } else {
            tail(hit)
        }
    } else {
        let sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
        if (nth(0, ex) == 0) {
            nth(1, ex)
        } else {
            None
        }
    }
}

/// Check whether a segment list contains "." or ".." traversal components.
pub fn xac_has_dot_seg_p(segs: XacStrList) -> bool {
    if segs.is_none() {
        None
    } else if ((head(segs) == ".") || (head(segs) == "..")) {
        true
    } else {
        xac_has_dot_seg_p(tail(segs))
    }
}

/// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else sys-getcwd) or nil on error.
// !caps: (!fs-ro !exec !try)
pub fn xac_logical_cwd() -> Val {
    let phys = xac_current_dir();
    if phys.is_none() {
        None
    } else {
        let pwd_raw = xac_getenv("PWD");
        if ((!pwd_raw.is_none()) &&
            al_truthy(&(xac_abs_path_p(pwd_raw))) &&
            (!al_truthy(&(xac_has_bad_path_ctrl_p(pwd_raw))))) {
            let pwd_clean = xac_strip_trailing_slashes(pwd_raw);
            if ((!al_truthy(&(xac_has_dot_seg_p(xac_split_path_segs(pwd_clean))))) &&
                al_truthy(&(xac_dir_p(pwd_clean))) &&
                (xac_realpath(pwd_clean) == phys)) {
                pwd_clean
            } else {
                phys
            }
        } else {
            phys
        }
    }
}

/// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !try)
pub fn xac_walk_abs_symlink_stack(segs: XacStrList, stk: XacStrList) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xac_walk_abs_symlink_stack(rem, stk)
        } else if (seg == "..") {
            xac_walk_abs_symlink_stack(rem, (if stk.is_none() { None } else { tail(stk) }))
        } else {
            let next_p = (if stk.is_none() { concat("/", seg) } else { concat(head(stk), "/", seg) });
            if al_truthy(&(xac_lstat_symlink_p(next_p))) {
                let os = (if stk.is_none() { xac_apple_os_symlink_target(next_p) } else { None });
                if os.is_none() {
                    next_p
                } else {
                    xac_walk_abs_symlink_stack(rem, vec![os, "/private"])
                }
            } else {
                xac_walk_abs_symlink_stack(rem, cons(next_p, stk))
            }
        }
    }
}

/// Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
// !caps: (!fs-ro !try)
pub fn xac_walk_rel_symlink_stack(segs: XacStrList, stk: Val) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xac_walk_rel_symlink_stack(rem, stk)
        } else if (seg == "..") {
            if ((!stk.is_none()) && (!(head(head(stk)) == ".."))) {
                xac_walk_rel_symlink_stack(rem, tail(stk))
            } else {
                let next_p = (if stk.is_none() { ".." } else { concat(tail(head(stk)), "/..") });
                xac_walk_rel_symlink_stack(rem, cons(cons("..", next_p), stk))
            }
        } else {
            let next_p = (if stk.is_none() { seg } else { concat(tail(head(stk)), "/", seg) });
            if al_truthy(&(xac_lstat_symlink_p(next_p))) {
                next_p
            } else {
                xac_walk_rel_symlink_stack(rem, cons(cons(seg, next_p), stk))
            }
        }
    }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
// !caps: (!fs-ro !try)
pub fn xac_check_abs_symlink_hit(abs_path: String) -> Val {
    xac_walk_abs_symlink_stack(xac_split_path_segs(abs_path), None)
}

/// Check every incrementally-pushed prefix of a relative path without prepending $PWD.
// !caps: (!fs-ro !try)
pub fn xac_check_rel_symlink_hit(rel_path: String) -> Val {
    xac_walk_rel_symlink_stack(xac_split_path_segs(rel_path), None)
}

/// Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
// !caps: (!fs-ro !try)
pub fn xac_mod_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(&(xac_has_bad_path_ctrl_p(path))) {
        path
    } else {
        let p = xac_strip_trailing_slashes(path);
        if al_truthy(&(xac_abs_path_p(p))) {
            xac_check_abs_symlink_hit(p)
        } else {
            xac_check_rel_symlink_hit(p)
        }
    }
}

/// Walk every prefix component of a writable path (expanding logical $PWD for relative paths and incrementally checking every segment) via sys-lstat.
// !caps: (!fs-ro !exec !try)
pub fn xac_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(&(xac_has_bad_path_ctrl_p(path))) {
        path
    } else {
        let p = xac_strip_trailing_slashes(path);
        if al_truthy(&(xac_abs_path_p(p))) {
            xac_check_abs_symlink_hit(p)
        } else {
            let lcwd = xac_logical_cwd();
            if lcwd.is_none() {
                path
            } else {
                xac_check_abs_symlink_hit(xac_path_join(lcwd, p))
            }
        }
    }
}

/// Validate that --lib-dir has no control chars, contains no symlinks along its path, and is an existing directory.
// !caps: (!fs-ro !try)
pub fn xac_validate_lib_dir(opts: XacOpts) -> Val {
    let ld = opts.get("lib-dir");
    if ld.is_none() {
        None
    } else if ((ld.len() == 0) || al_truthy(&(xac_has_bad_path_ctrl_p(ld)))) {
        concat("--lib-dir is invalid: ", ld)
    } else {
        let shit = xac_mod_path_symlink_hit(ld);
        if (!shit.is_none()) {
            concat("Security error: refusing symlinked --lib-dir path: ", shit)
        } else {
            let st = xac_try_stat(ld);
            if (st.is_none() || (nth(3, st)).is_none()) {
                concat("--lib-dir is not an existing directory: ", ld)
            } else {
                None
            }
        }
    }
}

/// Walk module segments under a verified root via sys-lstat, refusing symlinks and non-regular leaf files.
// !caps: (!fs-ro !try)
pub fn xac_probe_mod_segs_loop(cur: String, segs: XacStrList) -> XacTagged<Val> {
    if segs.is_none() {
        cons(sym("missing"), None)
    } else {
        let last_p = tail(segs).is_none();
        let seg = (if al_truthy(&(last_p)) { concat(head(segs), ".aln") } else { head(segs) });
        let next_p = (if (al_at(cur, -1) == 47) { concat(cur, seg) } else { concat(cur, "/", seg) });
        let st = xac_try_lstat(next_p);
        if st.is_none() {
            cons(sym("missing"), None)
        } else if ((nth(2, st) & 61440) == 40960) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", next_p))
        } else if al_truthy(&(last_p)) {
            if ((nth(2, st) & 61440) == 32768) {
                cons(sym("ok"), next_p)
            } else {
                cons(sym("sec"), concat("Security error: module path is not a regular file: ", next_p))
            }
        } else if (nth(3, st)).is_none() {
            cons(sym("missing"), None)
        } else {
            xac_probe_mod_segs_loop(next_p, tail(segs))
        }
    }
}

/// Safely resolve a module under a trusted root via native sys-lstat, refusing symlinks at any ancestor or leaf and requiring a regular file.
// !caps: (!fs-ro !try)
pub fn xac_probe_mod_in_root(root: String, segs: XacStrList) -> XacTagged<Val> {
    if al_truthy(&(xac_has_bad_path_ctrl_p(root))) {
        cons(sym("sec"), concat("Security error: invalid search root: ", root))
    } else {
        let r = xac_strip_trailing_slashes(root);
        if (r.len() == 0) {
            cons(sym("missing"), None)
        } else {
            let shit = xac_mod_path_symlink_hit(r);
            if (!shit.is_none()) {
                cons(sym("sec"), concat("Security error: refusing symlinked module path: ", shit))
            } else {
                let rst = xac_try_lstat(r);
                if (rst.is_none() || (nth(3, rst)).is_none()) {
                    cons(sym("missing"), None)
                } else {
                    xac_probe_mod_segs_loop(r, segs)
                }
            }
        }
    }
}

/// Locate an imported module file by probing the entry directory first and optional --lib-dir second.
// !caps: (!fs-ro !try)
pub fn xac_find_mod_file(mod_name: String, entry_dir: String, lib_dir: Val) -> XacTagged<String> {
    if (!al_truthy(&(xac_valid_mod_name_p(mod_name)))) {
        cons(sym("err"), concat("Security error: invalid module name: ", mod_name))
    } else {
        let segs = xac_split_mod_segs(mod_name);
        let r1 = xac_probe_mod_in_root(entry_dir, segs);
        if al_eq(head(r1), sym("ok")) {
            r1
        } else if al_eq(head(r1), sym("sec")) {
            cons(sym("err"), tail(r1))
        } else if (!lib_dir.is_none()) {
            let r2 = xac_probe_mod_in_root(lib_dir, segs);
            if al_eq(head(r2), sym("ok")) {
                r2
            } else if al_eq(head(r2), sym("sec")) {
                cons(sym("err"), tail(r2))
            } else {
                cons(
                    sym("err"),
                    concat("Module error: module '", mod_name, "' not found in ", entry_dir, " or ", lib_dir)
                )
            }
        } else {
            cons(sym("err"), concat("Module error: module '", mod_name, "' not found in ", entry_dir))
        }
    }
}

/// Format a non-symbol (import ...) argument for security error reporting.
pub fn xac_format_bad_mod_arg(arg: Val) -> String {
    if stringp(arg) {
        arg
    } else if arg.is_none() {
        "nil"
    } else if al_eq(arg, true) {
        "t"
    } else if symbolp(arg) {
        arg.to_string()
    } else {
        format_sexp(arg)
    }
}

/// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating seen imports.
pub fn xac_check_import_form(form: (Val, Val), cur_mod: Val, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult<Val> {
    if (!pairp(tail(form))) {
        cons(None, "Security error: invalid module name: ")
    } else {
        let arg = head(tail(form));
        if (!symbolp(arg)) {
            cons(None, concat("Security error: invalid module name: ", xac_format_bad_mod_arg(arg)))
        } else {
            let nm = arg.to_string();
            if (!al_truthy(&(xac_valid_mod_name_p(nm)))) {
                cons(None, concat("Security error: invalid module name: ", nm))
            } else if ((!cur_mod.is_none()) && (nm == cur_mod)) {
                cons(None, concat("Module error: circular import detected: ", cur_mod, " -> ", cur_mod))
            } else if seen_imps.contains_key(nm) {
                cons(true, cons(seen_imps, imps_rev))
            } else {
                cons(true, cons(map_put(seen_imps, nm, true), cons(nm, imps_rev)))
            }
        }
    }
}

/// Scan direct child forms inside a (module ...) block to collect and validate its (import ...) declarations.
pub fn xac_scan_mod_children(forms: Val, cur_mod: Val, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult<Val> {
    if (!pairp(forms)) {
        cons(true, cons(seen_imps, imps_rev))
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            xac_let_ok((ir(xac_check_import_form(f, cur_mod, seen_imps, imps_rev)))(), xac_scan_mod_children(tail(forms), cur_mod, head(ir), tail(ir)))
        } else {
            xac_scan_mod_children(tail(forms), cur_mod, seen_imps, imps_rev)
        }
    }
}

/// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) dependencies.
pub fn xac_scan_ast_mods_loop(forms: Val, inlines: XacStrSet, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult<Val> {
    if (!pairp(forms)) {
        cons(true, vec![inlines, reverse(imps_rev)])
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("module"))) {
            let mname = (if (pairp(tail(f)) && symbolp(head(tail(f)))) { head(tail(f)).to_string() } else { None });
            let in2 = (if (!mname.is_none()) { map_put(inlines, mname, true) } else { inlines });
            xac_let_ok((cr(
                if pairp(tail(f)) {
                    xac_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev)
                } else {
                    cons(true, cons(seen_imps, imps_rev))
                }
            ))(), xac_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        } else if (pairp(f) && al_eq(head(f), sym("import"))) {
            xac_let_ok((ir(xac_check_import_form(f, None, seen_imps, imps_rev)))(), xac_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        } else {
            xac_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)
        }
    }
}

/// Scan a parsed file's top-level forms for inline module declarations and imported module names.
pub fn xac_scan_ast_mods_imports(forms: Val) -> XacResult<Val> {
    xac_scan_ast_mods_loop(forms, HashMap::new(), HashMap::new(), None)
}

/// Filter out inline-defined modules from an import list, retaining only external file dependencies.
pub fn xac_filter_ext_imports_loop(imps: XacStrList, inlines: XacStrSet, acc: XacStrList) -> XacStrList {
    if imps.is_none() {
        reverse(acc)
    } else {
        let m = head(imps);
        if inlines.contains_key(m) {
            xac_filter_ext_imports_loop(tail(imps), inlines, acc)
        } else {
            xac_filter_ext_imports_loop(tail(imps), inlines, cons(m, acc))
        }
    }
}

/// Format a circular (import ...) chain from the active DFS stack for module error diagnostics.
pub fn xac_format_cycle_loop(active: XacStrList, target: String, acc: XacStrList) -> String {
    if active.is_none() {
        string_join(cons(target, acc), " -> ")
    } else {
        let m = head(active);
        if (m == target) {
            string_join(cons(m, acc), " -> ")
        } else {
            xac_format_cycle_loop(tail(active), target, cons(m, acc))
        }
    }
}

/// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
pub fn xac_push_visit_frames(imps: XacStrList, depth: i64, stack: Vec<Val>) -> Vec<Val> {
    if imps.is_none() {
        stack
    } else {
        xac_push_visit_frames(tail(imps), depth, cons(vec![sym("visit"), head(imps), depth], stack))
    }
}

/// Parse an Alien source file and extract its inline module names and external import list.
pub fn xac_scan_file_imports(path: String, txt: String) -> XacResult<Val> {
    xac_let_ok_with(e(cons(None, concat("parse error in ", path, ": ", e))), forms(xac_parse_lisp(txt))(), xac_let_ok(info(xac_scan_ast_mods_imports(forms))(), cons(
        true,
        vec![
            al_at(info, 0),
            al_at(info, 1),
            (
                pairp(forms) &&
                (tail(forms).is_none() && (pairp(head(forms)) && al_eq(head(head(forms)), sym("module"))))
            )
        ]
    )))
}

/// Resolve dependencies in topological order, retaining each file's name, imports and single-module flag for Tier 1.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_dfs_loop(stack: Vec<Val>, visiting: XacStrSet, active: XacStrList, visited: XacStrSet, cnt: i64, ordered_rev: Vec<Val>, entry_dir: String, lib_dir: Val) -> XacResult<Val> {
    if stack.is_none() {
        cons(true, reverse(ordered_rev))
    } else {
        let fr = head(stack);
        let rem = tail(stack);
        let tag = head(fr);
        let mname = nth(1, fr);
        if al_eq(tag, sym("finish")) {
            xac_resolve_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, true), cnt, cons(nth(2, fr), ordered_rev), entry_dir, lib_dir)
        } else {
            let depth = nth(2, fr);
            if visited.contains_key(mname) {
                xac_resolve_dfs_loop(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir)
            } else if visiting.contains_key(mname) {
                cons(
                    None,
                    concat("Module error: circular import detected: ", xac_format_cycle_loop(active, mname, vec![mname]))
                )
            } else if (depth > 64) {
                cons(None, "Module error: import recursion depth exceeds limit (64)")
            } else if (cnt >= 256) {
                cons(None, "Module error: resolved module count exceeds limit (256)")
            } else {
                xac_let_err_with(e(cons(None, e)), (mpath(xac_find_mod_file(mname, entry_dir, lib_dir)))(), {
                    let mtxt = read_file(mpath);
                    xac_let_ok((info(xac_scan_file_imports(mpath, mtxt)))(), {
                        let inlines = al_at(info, 0);
                        let imps = al_at(info, 1);
                        if (!inlines.contains_key(mname)) {
                            cons(None, concat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
                        } else if al_truthy(&(xac_str_list_contains_p(imps, mname))) {
                            cons(None, concat("Module error: circular import detected: ", mname, " -> ", mname))
                        } else {
                            let ext_imps = xac_filter_ext_imports_loop(imps, inlines, None);
                            let part = vec![cons(mpath, mtxt), mname, ext_imps, al_at(info, 2)];
                            let st1 = cons(vec![sym("finish"), mname, part], rem);
                            let st2 = xac_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1);
                            xac_resolve_dfs_loop(st2, map_put(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir)
                        }
                    })
                })
            }
        }
    }
}

/// Tail-recursively check whether output (with precomputed sys-stat tuple out-st) aliases any resolved module path.
// !caps: (!fs-ro !exec !try)
pub fn xac_module_output_alias_loop(output: Val, out_st: Val, modules: Val) -> Val {
    if modules.is_none() {
        None
    } else {
        al_or(
            xac_output_alias_st_p(output, out_st, head(head(modules))),
            || xac_module_output_alias_loop(output, out_st, tail(modules))
        )
    }
}

/// Check whether a build output path aliases any resolved imported module file.
// !caps: (!fs-ro !exec !try)
pub fn xac_module_output_alias_p(output: Val, modules: Vec<XacStrPair>) -> bool {
    if (output.is_none() || modules.is_none()) {
        None
    } else {
        let out_st = xac_try_stat(output);
        if out_st.is_none() {
            None
        } else {
            xac_module_output_alias_loop(output, out_st, modules)
        }
    }
}

/// Project resolved records back to source pairs for bundling and output-alias checks.
// local
fn xac_dep_source_pairs(parts: Vec<Val>, acc: Vec<XacStrPair>) -> Vec<XacStrPair> {
    if parts.is_none() {
        reverse(acc)
    } else {
        xac_dep_source_pairs(tail(parts), cons(al_at(head(parts), 0), acc))
    }
}

/// Resolve transitive imports and retain their metadata for macro expansion, with the entry record last.
// local
// !caps: (!fs-ro !exec !try)
fn xac_resolve_entry_deps_info(opts: XacOpts, entry_path: String, lib_ok: bool) -> XacTagged<Val> {
    let lib_err = (if al_truthy(&(lib_ok)) { None } else { xac_validate_lib_dir(opts) });
    if (!lib_err.is_none()) {
        cons(sym("err"), lib_err)
    } else {
        let src = read_file(entry_path);
        if (!al_truthy(&(xac_src_may_have_import_code_p(src)))) {
            cons(sym("direct"), cons(entry_path, src))
        } else {
            xac_let_ok_with(e(cons(sym("err"), e)), (info(xac_scan_file_imports(entry_path, src)))(), {
                let inlines = al_at(info, 0);
                let imps = al_at(info, 1);
                let ext_imps = xac_filter_ext_imports_loop(imps, inlines, None);
                if ext_imps.is_none() {
                    cons(sym("direct"), cons(entry_path, src))
                } else {
                    let entry_dir = xac_dirname(entry_path);
                    let lib_dir = opts.get("lib-dir");
                    let init_st = xac_push_visit_frames(reverse(ext_imps), 1, None);
                    xac_let_ok_with(e(cons(sym("err"), e)), (mods(xac_resolve_dfs_loop(init_st, HashMap::new(), None, HashMap::new(), 0, None, entry_dir, lib_dir)))(), {
                        let pairs = xac_dep_source_pairs(mods, None);
                        if (al_truthy(&(xac_module_output_alias_p(opts.get("bin"), pairs))) ||
                            (al_truthy(&(opts.get("expand-macros"))) &&
                                al_truthy(&(xac_module_output_alias_p(opts.get("lean-out"), pairs))))) {
                            cons(sym("err"), "output aliases an imported source")
                        } else {
                            cons(sym("mods"), append(mods, vec![vec![cons(entry_path, src), None, None, None]]))
                        }
                    })
                }
            })
        }
    }
}

/// Return the original source pairs to callers that do not need Tier 1 dependency metadata.
// local
// !caps: (!fs-ro !exec !try)
fn xac_resolve_entry_deps_ex(opts: XacOpts, entry_path: String, lib_ok: bool) -> XacTagged<Val> {
    let r = xac_resolve_entry_deps_info(opts, entry_path, lib_ok);
    if al_eq(head(r), sym("mods")) {
        cons(sym("mods"), xac_dep_source_pairs(tail(r), None))
    } else {
        r
    }
}

/// Resolve transitive external imports for an entry file, guarding --lib-dir and output aliasing.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_entry_deps(opts: XacOpts, entry_path: String) -> XacTagged<Val> {
    xac_resolve_entry_deps_ex(opts, entry_path, None)
}

/// Concatenate ordered (path . source) module pairs with trailing newlines into a single bundle string,
/// stripping any byte-0 `#!` shebang from each file (replacing with LF so line 2 cannot become a shebang).
pub fn xac_concat_pair_contents_loop(pairs: Vec<XacStrPair>, acc: XacStrList) -> String {
    if pairs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let raw = tail(head(pairs));
        let n = raw.len();
        let sb = xac_skip_shebang(raw, n);
        let txt = if (sb > 0) {
            concat("\n", (&raw[sb..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            raw
        };
        let tn = txt.len();
        let acc1 = cons(txt, acc);
        let acc2 = (if ((tn > 0) && (al_at(txt, -1) == 10)) { acc1 } else { cons("\n", acc1) });
        xac_concat_pair_contents_loop(tail(pairs), acc2)
    }
}

/// Check raw bundle parts so macro-free builds never resolve or hash a compiler for the cache.
// local
fn xac_macro_pairs_p(pairs: Vec<XacStrPair>) -> bool {
    if al_truthy(&(pairs)) {
        al_or(xac_may_have_defmacro_p(tail(head(pairs))), || xac_macro_pairs_p(tail(pairs)))
    } else {
        None
    }
}

/// Extract the lowercased declared name from a bare symbol or generic `(name ...)` header, or nil if invalid.
// local
fn xac_macro_hdr_name(hdr: Val) -> Val {
    let s = (if pairp(hdr) { head(hdr) } else { hdr });
    if (symbolp(s) && (!s.is_none())) {
        string_downcase(s.to_string())
    } else {
        None
    }
}

/// Record a lowercased ambient top-level name unless it is missing or collides with reserved `__mg_` gensyms.
// local
fn xac_macro_add_name(nm: Val, names: XacStrSet) -> Val {
    if (stringp(nm) && (nm.len() > 0) && (!(al_truthy(&(xac_starts_with_p(nm, "__mg_")))))) {
        map_put(names, nm, true)
    } else {
        None
    }
}

/// Record conservative `<struct>-<sym>` and `<struct>-with-<sym>` names for every symbol in a struct's field specs.
// local
fn xac_macro_add_struct_fields(sname: String, stk: Vec<Val>, names: XacStrSet) -> Val {
    if stk.is_none() {
        names
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xac_macro_add_struct_fields(sname, rem, names)
        } else if symbolp(x) {
            let fn_ = string_downcase(x.to_string());
            let a = xac_macro_add_name(concat(sname, "-", fn_), names);
            let b = (if al_truthy(&(a)) { xac_macro_add_name(concat(sname, "-with-", fn_), a) } else { None });
            if al_truthy(&(b)) {
                xac_macro_add_struct_fields(sname, rem, b)
            } else {
                None
            }
        } else if pairp(x) {
            xac_macro_add_struct_fields(sname, cons(head(x), cons(tail(x), rem)), names)
        } else {
            xac_macro_add_struct_fields(sname, rem, names)
        }
    }
}

/// Record `<variant>-<field>` accessor names for a top-level `data` variant's field list.
// local
fn xac_macro_add_data_fields(vname: String, fields: Val, names: XacStrSet) -> Val {
    if fields.is_none() {
        names
    } else if (!pairp(fields)) {
        None
    } else {
        let fl = head(fields);
        let fs = (if pairp(fl) { head(fl) } else { fl });
        let n1 = if (symbolp(fs) && (!fs.is_none())) {
            xac_macro_add_name(concat(vname, "-", string_downcase(fs.to_string())), names)
        } else {
            names
        };
        if al_truthy(&(n1)) {
            xac_macro_add_data_fields(vname, tail(fields), n1)
        } else {
            None
        }
    }
}

/// Record constructor, predicate, field-accessor, and nullary variant names for every variant of a top-level `data` form.
// local
fn xac_macro_add_data_vars_ex(vars: Val, names: XacStrSet, nulls: XacStrSet) -> Val {
    if vars.is_none() {
        cons(names, nulls)
    } else if (!pairp(vars)) {
        None
    } else {
        let v = head(vars);
        let vs = (if pairp(v) { head(v) } else { v });
        let vn = (if (symbolp(vs) && (!vs.is_none())) { string_downcase(vs.to_string()) } else { None });
        let n1 = (if al_truthy(&(vn)) { xac_macro_add_name(vn, names) } else { None });
        let n2 = (if al_truthy(&(n1)) { xac_macro_add_name(concat(vn, "-p"), n1) } else { None });
        let n3 = (if (al_truthy(&(n2)) && pairp(v)) { xac_macro_add_data_fields(vn, tail(v), n2) } else { n2 });
        let is_nullary = (symbolp(v) || (pairp(v) && tail(v).is_none()));
        let nu1 = if (al_truthy(&(n3)) && al_truthy(&(is_nullary)) && al_truthy(&(vn))) {
            map_put(nulls, vn, true)
        } else {
            nulls
        };
        if al_truthy(&(n3)) {
            xac_macro_add_data_vars_ex(tail(vars), n3, nu1)
        } else {
            None
        }
    }
}

/// Record method names declared by a top-level `trait` form.
// local
fn xac_macro_add_trait_methods(ms: Val, names: XacStrSet) -> Val {
    if ms.is_none() {
        names
    } else if (!pairp(ms)) {
        None
    } else {
        let m = head(ms);
        let mn = if (pairp(m) && symbolp(head(m)) && (!head(m).is_none())) {
            string_downcase(head(m).to_string())
        } else {
            None
        };
        let n1 = (if al_truthy(&(mn)) { xac_macro_add_name(mn, names) } else { None });
        if al_truthy(&(n1)) {
            xac_macro_add_trait_methods(tail(ms), n1)
        } else {
            None
        }
    }
}

/// Collect top-level `(vec all-names type-names nullary-variants)` outside `(module ...)` blocks; return nil on
/// top-level `defmacro`, `progn`, bare expressions, or malformed forms.
// local
fn xac_macro_ambient_forms(forms: Val, names: XacStrSet, typs: XacStrSet, nulls: XacStrSet) -> Val {
    if forms.is_none() {
        vec![names, typs, nulls]
    } else if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        if ((!pairp(f)) ||
            (!symbolp(head(f))) ||
            head(f).is_none() ||
            (xac_proper_list_len_loop(f, 0) < 2)) {
            None
        } else {
            let hn = string_downcase(head(f).to_string());
            let st = (if ((hn == "module") ||
                (hn == "import") ||
                (hn == "export") ||
                (hn == "impl") ||
                (hn == "export-c")) { vec![names, typs, nulls] } else { (if ((hn == "def") ||
                (hn == "def-") ||
                (hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "defvar") ||
                (hn == "extern-c")) { {
                let n1 = xac_macro_add_name(xac_macro_hdr_name(head(tail(f))), names);
                if al_truthy(&(n1)) {
                    vec![n1, typs, nulls]
                } else {
                    None
                }
            } } else { (if (hn == "type") { {
                let tn = xac_macro_hdr_name(head(tail(f)));
                let n1 = (if al_truthy(&(tn)) { xac_macro_add_name(tn, names) } else { None });
                if al_truthy(&(n1)) {
                    vec![n1, map_put(typs, tn, true), nulls]
                } else {
                    None
                }
            } } else { (if ((hn == "struct") || (hn == "defstruct")) { {
                let sn = xac_macro_hdr_name(head(tail(f)));
                let a = (if al_truthy(&(sn)) { xac_macro_add_name(sn, names) } else { None });
                let b = (if al_truthy(&(a)) { xac_macro_add_name(concat("make-", sn), a) } else { None });
                let c = (if al_truthy(&(b)) { xac_macro_add_name(concat(sn, "-p"), b) } else { None });
                let d = (if al_truthy(&(c)) { xac_macro_add_struct_fields(sn, tail(tail(f)), c) } else { None });
                if al_truthy(&(d)) {
                    vec![d, map_put(typs, sn, true), nulls]
                } else {
                    None
                }
            } } else { (if (hn == "data") { {
                let dn = xac_macro_hdr_name(head(tail(f)));
                let a = (if al_truthy(&(dn)) { xac_macro_add_name(dn, names) } else { None });
                let b = (if al_truthy(&(a)) { xac_macro_add_name(concat(dn, "-p"), a) } else { None });
                let pr = (if al_truthy(&(b)) { xac_macro_add_data_vars_ex(tail(tail(f)), b, nulls) } else { None });
                if al_truthy(&(pr)) {
                    vec![head(pr), map_put(typs, dn, true), tail(pr)]
                } else {
                    None
                }
            } } else { (if (hn == "trait") { {
                let tn = xac_macro_hdr_name(head(tail(f)));
                let a = (if al_truthy(&(tn)) { xac_macro_add_name(tn, names) } else { None });
                let b = (if al_truthy(&(a)) { xac_macro_add_trait_methods(tail(tail(f)), a) } else { None });
                if al_truthy(&(b)) {
                    vec![b, typs, nulls]
                } else {
                    None
                }
            } } else { None }) }) }) }) }) });
            if al_truthy(&(st)) {
                xac_macro_ambient_forms(tail(forms), al_at(st, 0), al_at(st, 1), al_at(st, 2))
            } else {
                None
            }
        }
    }
}

/// Scan all non-single-module bundle parts (entry file and multi-form files) for ambient top-level names;
/// return `(vec amb-all amb-types amb-nullaries)` or nil if any part is unparseable or holds a top-level macro/progn/expr.
// local
fn xac_macro_ambient_scope(parts: Vec<Val>, names: XacStrSet, typs: XacStrSet, nulls: XacStrSet) -> Val {
    if parts.is_none() {
        vec![names, typs, nulls]
    } else {
        let part = head(parts);
        if al_truthy(&(al_at(part, 3))) {
            xac_macro_ambient_scope(tail(parts), names, typs, nulls)
        } else {
            let r = xac_parse_lisp(tail(al_at(part, 0)));
            if al_truthy(&(head(r))) {
                let st = xac_macro_ambient_forms(tail(r), names, typs, nulls);
                if al_truthy(&(st)) {
                    xac_macro_ambient_scope(tail(parts), al_at(st, 0), al_at(st, 1), al_at(st, 2))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Push vector elements onto an iterative AST worklist.
// local
fn xac_macro_push_vec(v: Val, i: i64, n: i64, stk: Vec<Val>) -> Vec<Val> {
    if (i >= n) {
        stk
    } else {
        xac_macro_push_vec(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), stk))
    }
}

/// Collect all lowercased symbol names appearing anywhere in an AST worklist.
// local
fn xac_mac_all_syms(stk: Vec<Val>, out: XacStrList) -> XacStrList {
    if stk.is_none() {
        out
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            xac_mac_all_syms(rem, cons(string_downcase(x.to_string()), out))
        } else if pairp(x) {
            xac_mac_all_syms(cons(head(x), cons(tail(x), rem)), out)
        } else if vecp(x) {
            xac_mac_all_syms(xac_macro_push_vec(x, 0, x.len(), rem), out)
        } else {
            xac_mac_all_syms(rem, out)
        }
    }
}

/// Add one parameter or binder name (ignoring `&rest`) into a lexical-shadowing set.
// local
fn xac_mac_bind_one(p: Val, lex: XacStrSet) -> XacStrSet {
    let s = (if pairp(p) { head(p) } else { p });
    if (symbolp(s) && (!s.is_none())) {
        let sn = string_downcase(s.to_string());
        if (sn == "&rest") {
            lex
        } else {
            map_put(lex, sn, true)
        }
    } else {
        lex
    }
}

/// Add all parameter names from a proper or dotted parameter list into a lexical-shadowing set.
// local
fn xac_mac_bind_ps(ps: Val, lex: XacStrSet) -> XacStrSet {
    if ps.is_none() {
        lex
    } else if pairp(ps) {
        xac_mac_bind_ps(tail(ps), xac_mac_bind_one(head(ps), lex))
    } else {
        xac_mac_bind_one(ps, lex)
    }
}

/// Push proper or dotted list elements paired with lexical set `lex` onto the eval-symbol worklist.
// local
fn xac_mac_push_lex(xs: Val, lex: XacStrSet, stk: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xac_mac_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))
    } else {
        cons(cons(xs, lex), stk)
    }
}

/// Push all elements (including dotted tail) onto a plain AST worklist.
// local
fn xac_mac_push_any(xs: Val, stk: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xac_mac_push_any(tail(xs), cons(head(xs), stk))
    } else {
        cons(xs, stk)
    }
}

/// Push vector elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
// local
fn xac_mac_push_qq_vec(v: Val, i: i64, n: i64, d: i64, stk: Vec<Val>) -> Vec<Val> {
    if (i >= n) {
        stk
    } else {
        xac_mac_push_qq_vec(v, al_wrap((i + 1)), n, d, cons(cons(al_vec_ref(v, i), d), stk))
    }
}

/// Push list elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
// local
fn xac_mac_push_qq_list(xs: Val, d: i64, stk: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xac_mac_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    } else {
        cons(cons(xs, d), stk)
    }
}

/// Walk a quasiquote template (including `#(...)` vectors) and enqueue only depth-0 `unquote`/`unquote-splicing` expressions.
// local
fn xac_mac_push_qq_unq(stk: Vec<Val>, lex: XacStrSet, out: Vec<Val>) -> Vec<Val> {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if vecp(e) {
            xac_mac_push_qq_unq(xac_mac_push_qq_vec(e, 0, e.len(), d, rem), lex, out)
        } else if (!pairp(e)) {
            xac_mac_push_qq_unq(rem, lex, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xac_mac_push_qq_unq(xac_mac_push_qq_list(tl, d, rem), lex, out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xac_mac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                } else {
                    xac_mac_push_qq_unq(cons(cons(head(tl), al_wrap((d - 1))), rem), lex, out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xac_mac_push_qq_unq(cons(cons(head(tl), al_wrap((d + 1))), rem), lex, out)
            } else {
                xac_mac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)
            }
        }
    }
}

/// Collect pattern-bound variable names (excluding `_`) from a `match`/`recv-match` pattern.
// local
fn xac_mac_pat_lex(stk: Vec<Val>, lex: XacStrSet) -> XacStrSet {
    if stk.is_none() {
        lex
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || al_eq(p, true) || numberp(p) || f64p(p) || stringp(p)) {
            xac_mac_pat_lex(rem, lex)
        } else if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if (sn == "_") {
                xac_mac_pat_lex(rem, lex)
            } else {
                xac_mac_pat_lex(rem, map_put(lex, sn, true))
            }
        } else if pairp(p) {
            if (symbolp(head(p)) &&
                ((string_downcase(head(p).to_string()) == "quote") ||
                    (string_downcase(head(p).to_string()) == "__xa_vec_lit"))) {
                xac_mac_pat_lex(rem, lex)
            } else {
                xac_mac_pat_lex(xac_mac_push_any(tail(p), rem), lex)
            }
        } else {
            xac_mac_pat_lex(rem, lex)
        }
    }
}

/// Shadowing set of one `match` clause pattern (bare top-level `else` binds nothing).
// local
fn xac_mac_clause_pat_lex(pat: Val, lex: XacStrSet) -> XacStrSet {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        lex
    } else {
        xac_mac_pat_lex(vec![pat], lex)
    }
}

/// Enqueue constructor heads appearing inside `match` patterns so top-level/module ADTs are tracked.
// local
fn xac_mac_push_pat_ctors(pstk: Vec<Val>, lex: XacStrSet, stk: Vec<Val>) -> Vec<Val> {
    if pstk.is_none() {
        stk
    } else {
        let p = head(pstk);
        let rem = tail(pstk);
        if (!pairp(p)) {
            xac_mac_push_pat_ctors(rem, lex, stk)
        } else {
            let hd = head(p);
            if (!symbolp(hd)) {
                xac_mac_push_pat_ctors(rem, lex, stk)
            } else {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xac_mac_push_pat_ctors(rem, lex, stk)
                } else if ((hn == "or") ||
                    (hn == "cons") ||
                    (hn == "list") ||
                    (hn == "vec") ||
                    (hn == "and") ||
                    (hn == "as")) {
                    xac_mac_push_pat_ctors(xac_mac_push_any(tail(p), rem), lex, stk)
                } else {
                    xac_mac_push_pat_ctors(xac_mac_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))
                }
            }
        }
    }
}

/// Enqueue `let`/`let*`/`par-let` binding RHSs and typed-binder type annotations, returning `(vec stk blex out)`.
// local
fn xac_mac_scan_let_bnds(bnds: Val, lex: XacStrSet, blex: XacStrSet, is_st: bool, stk: Vec<Val>, out: XacStrList) -> Val {
    if (!pairp(bnds)) {
        vec![stk, blex, out]
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            let lhs = head(b);
            let s1 = cons(cons(head(tail(b)), (if al_truthy(&(is_st)) { blex } else { lex })), stk);
            let nb = xac_mac_bind_one(lhs, blex);
            let out1 = (if (pairp(lhs) && pairp(tail(lhs))) { xac_mac_all_syms(vec![tail(lhs)], out) } else { out });
            xac_mac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1, out1)
        } else {
            let nb = xac_mac_bind_one((if pairp(b) { head(b) } else { b }), blex);
            xac_mac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk, out)
        }
    }
}

/// Enqueue parameter type annotations and refinement predicates of a `def*` or `lambda` parameter list.
// local
fn xac_mac_scan_param_meta(ps: Val, lex: XacStrSet, stk: Vec<Val>, out: XacStrList) -> (Vec<Val>, XacStrList) {
    if (!pairp(ps)) {
        cons(stk, out)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))) {
            let out1 = xac_mac_all_syms(vec![head(tail(p))], out);
            let stk1 = (if pairp(tail(tail(p))) { cons(cons(nth(2, p), lex), stk) } else { stk });
            xac_mac_scan_param_meta(tail(ps), lex, stk1, out1)
        } else {
            xac_mac_scan_param_meta(tail(ps), lex, stk, out)
        }
    }
}

/// Enqueue `case` clause bodies (skipping datum keys) for free-symbol scanning.
// local
fn xac_mac_scan_case_cls(cls: Val, lex: XacStrSet, stk: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xac_mac_scan_case_cls(tail(cls), lex, xac_mac_push_lex(tail(cl), lex, stk))
        } else {
            xac_mac_scan_case_cls(tail(cls), lex, stk)
        }
    }
}

/// Enqueue `match`/`recv-match` pattern constructors, `:after` timeouts, and arm bodies with pattern vars shadowed.
// local
fn xac_mac_scan_match_cls(cls: Val, isrecv: bool, lex: XacStrSet, stk: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        if (!pairp(cl)) {
            xac_mac_scan_match_cls(tail(cls), isrecv, lex, stk)
        } else {
            let pat = head(cl);
            let crem = tail(cl);
            if (al_truthy(&(isrecv)) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                xac_mac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xac_mac_push_lex(crem, lex, stk)))
            } else {
                let nlex = xac_mac_clause_pat_lex(pat, lex);
                let stk1 = xac_mac_push_pat_ctors(vec![pat], lex, xac_mac_push_lex(crem, nlex, stk));
                xac_mac_scan_match_cls(tail(cls), isrecv, lex, stk1)
            }
        }
    }
}

/// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`, `case`).
// local
fn xac_mac_scan_eval_syms(stk: Vec<Val>, out: XacStrList) -> XacStrList {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let lex = tail(it);
        if symbolp(e) {
            let sn = string_downcase(e.to_string());
            if lex.contains_key(sn) {
                xac_mac_scan_eval_syms(rem, out)
            } else {
                xac_mac_scan_eval_syms(rem, cons(sn, out))
            }
        } else if (!pairp(e)) {
            xac_mac_scan_eval_syms(rem, out)
        } else if (!symbolp(head(e))) {
            xac_mac_scan_eval_syms(xac_mac_push_lex(e, lex, rem), out)
        } else {
            let hd = head(e);
            let args = tail(e);
            let hn = string_downcase(head(e).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xac_mac_scan_eval_syms(rem, out)
            } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
                xac_mac_scan_eval_syms(xac_mac_push_qq_unq(vec![cons(head(args), 0)], lex, rem), out)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(args)) {
                let pr = xac_mac_scan_let_bnds(head(args), lex, lex, (hn == "let*"), rem, out);
                xac_mac_scan_eval_syms(xac_mac_push_lex(tail(args), al_at(pr, 1), al_at(pr, 0)), al_at(pr, 2))
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(args) && pairp(tail(args))) {
                let nlex = xac_mac_bind_ps(head(args), lex);
                xac_mac_scan_eval_syms(cons(cons(head(tail(args)), lex), xac_mac_push_lex(tail(tail(args)), nlex, rem)), out)
            } else if ((hn == "lambda") && pairp(args)) {
                let nlex = xac_mac_bind_ps(head(args), lex);
                let pm = xac_mac_scan_param_meta(head(args), nlex, rem, out);
                let aft0 = tail(args);
                let has_ret = if pairp(aft0) {
                    (if al_truthy(&(xac_arrow_sym_p(head(aft0)))) { pairp(tail(aft0)) } else { None })
                } else {
                    None
                };
                let out1 = if al_truthy(&(has_ret)) {
                    xac_mac_all_syms(vec![head(tail(aft0))], tail(pm))
                } else {
                    tail(pm)
                };
                let stk1 = if (al_truthy(&(has_ret)) && pairp(head(tail(aft0))) && pairp(tail(head(tail(aft0))))) {
                    cons(cons(head(tail(head(tail(aft0)))), map_put(nlex, "result", true)), head(pm))
                } else {
                    head(pm)
                };
                let aft1 = (if al_truthy(&(has_ret)) { tail(tail(aft0)) } else { aft0 });
                let body = xac_skip_cap_spec(aft1);
                xac_mac_scan_eval_syms(xac_mac_push_lex(body, nlex, stk1), out1)
            } else if ((hn == "case") && pairp(args)) {
                xac_mac_scan_eval_syms(cons(cons(head(args), lex), xac_mac_scan_case_cls(tail(args), lex, rem)), out)
            } else if ((hn == "match") && pairp(args)) {
                xac_mac_scan_eval_syms(cons(cons(head(args), lex), xac_mac_scan_match_cls(tail(args), None, lex, rem)), out)
            } else if (hn == "recv-match") {
                xac_mac_scan_eval_syms(xac_mac_scan_match_cls(args, true, lex, rem), out)
            } else {
                xac_mac_scan_eval_syms(cons(cons(hd, lex), xac_mac_push_lex(args, lex, rem)), out)
            }
        }
    }
}

/// Add lowercased symbols from an `(export ...)` or `:only (...)` list into an `xac-StrSet`.
// local
fn xac_mac_add_sym_list(xs: Val, acc: XacStrSet) -> XacStrSet {
    if (!pairp(xs)) {
        acc
    } else {
        let s = head(xs);
        xac_mac_add_sym_list(tail(xs), if (symbolp(s) && (!s.is_none())) {
            map_put(acc, string_downcase(s.to_string()), true)
        } else {
            acc
        })
    }
}

/// Collect all names defined inside one module body (used for local def sets and `(export *)` resolution).
// local
fn xac_mac_mod_def_set(body: Val, defs: XacStrSet, typs: XacStrSet) -> (XacStrSet, XacStrSet) {
    if (!pairp(body)) {
        cons(defs, typs)
    } else {
        let f = head(body);
        if ((!pairp(f)) || (!symbolp(head(f))) || (!pairp(tail(f)))) {
            xac_mac_mod_def_set(tail(body), defs, typs)
        } else {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def") ||
                (hn == "def-") ||
                (hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "defmacro")) {
                let nm = xac_macro_hdr_name(head(tail(f)));
                xac_mac_mod_def_set(tail(body), (if al_truthy(&(nm)) { map_put(defs, nm, true) } else { defs }), typs)
            } else if (hn == "type") {
                let tn = xac_macro_hdr_name(head(tail(f)));
                xac_mac_mod_def_set(tail(body), (if al_truthy(&(tn)) { map_put(defs, tn, true) } else { defs }), (if al_truthy(&(tn)) { map_put(typs, tn, true) } else { typs }))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let sn = xac_macro_hdr_name(head(tail(f)));
                let d1 = if al_truthy(&(sn)) {
                    map_put(map_put(map_put(defs, sn, true), concat("make-", sn), true), concat(sn, "-p"), true)
                } else {
                    defs
                };
                let d2 = if al_truthy(&(sn)) {
                    al_or(xac_macro_add_struct_fields(sn, tail(tail(f)), d1), || d1)
                } else {
                    d1
                };
                xac_mac_mod_def_set(tail(body), d2, (if al_truthy(&(sn)) { map_put(typs, sn, true) } else { typs }))
            } else if (hn == "data") {
                let dn = xac_macro_hdr_name(head(tail(f)));
                let d1 = (if al_truthy(&(dn)) { map_put(map_put(defs, dn, true), concat(dn, "-p"), true) } else { defs });
                let pr = if al_truthy(&(dn)) {
                    xac_macro_add_data_vars_ex(tail(tail(f)), d1, HashMap::new())
                } else {
                    None
                };
                let d2 = (if al_truthy(&(pr)) { head(pr) } else { d1 });
                xac_mac_mod_def_set(tail(body), d2, (if al_truthy(&(dn)) { map_put(typs, dn, true) } else { typs }))
            } else if (hn == "trait") {
                let tn = xac_macro_hdr_name(head(tail(f)));
                let d1 = (if al_truthy(&(tn)) { map_put(defs, tn, true) } else { defs });
                let d2 = if al_truthy(&(tn)) {
                    al_or(xac_macro_add_trait_methods(tail(tail(f)), d1), || d1)
                } else {
                    d1
                };
                xac_mac_mod_def_set(tail(body), d2, typs)
            } else {
                xac_mac_mod_def_set(tail(body), defs, typs)
            }
        }
    }
}

/// Collect exported names of a dependency `(module dname ...)` form into an `xac-StrSet`.
// local
fn xac_mac_mod_exports(body: Val, all_defs: XacStrSet, exps: XacStrSet) -> XacStrSet {
    if (!pairp(body)) {
        exps
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "export")) {
            let syms = tail(f);
            if (pairp(syms) && symbolp(head(syms)) && (head(syms).to_string() == "*")) {
                all_defs
            } else {
                xac_mac_mod_exports(tail(body), all_defs, xac_mac_add_sym_list(syms, exps))
            }
        } else {
            xac_mac_mod_exports(tail(body), all_defs, exps)
        }
    }
}

/// Check whether an `(import mod ...)` clause is unqualified (no `:as`), returning `(cons t only-list-or-nil)` or `nil`.
// local
fn xac_mac_unqual_imp_opts(opts: Val, only: Val) -> Val {
    if opts.is_none() {
        cons(true, only)
    } else if (!pairp(opts)) {
        None
    } else if (!symbolp(head(opts))) {
        None
    } else {
        let k = string_downcase(head(opts).to_string());
        if (k == ":as") {
            None
        } else if ((k == ":only") && pairp(tail(opts))) {
            xac_mac_unqual_imp_opts(tail(tail(opts)), head(tail(opts)))
        } else {
            None
        }
    }
}

/// Put every key from `src` into `dst`.
// local
fn xac_mac_union_set(ks: XacStrList, dst: XacStrSet) -> XacStrSet {
    if ks.is_none() {
        dst
    } else {
        xac_mac_union_set(tail(ks), map_put(dst, head(ks), true))
    }
}

/// Index struct generated accessors/updaters into `vmap` pointing to the defining `struct` form.
// local
fn xac_mac_put_struct_vmap(sname: String, stk: Vec<Val>, f: Val, vmap: HashMap<String, Val>) -> HashMap<String, Val> {
    if stk.is_none() {
        vmap
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xac_mac_put_struct_vmap(sname, rem, f, vmap)
        } else if symbolp(x) {
            let fn_ = string_downcase(x.to_string());
            xac_mac_put_struct_vmap(sname, rem, f, map_put(map_put(vmap, concat(sname, "-", fn_), f), concat(sname, "-with-", fn_), f))
        } else if pairp(x) {
            xac_mac_put_struct_vmap(sname, cons(head(x), cons(tail(x), rem)), f, vmap)
        } else {
            xac_mac_put_struct_vmap(sname, rem, f, vmap)
        }
    }
}

/// Index data variant constructors/predicates into `vmap` pointing to the defining `data` form.
// local
fn xac_mac_put_data_vmap(vars: Val, f: Val, vmap: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(vars)) {
        vmap
    } else {
        let v = head(vars);
        let vs = (if pairp(v) { head(v) } else { v });
        let v1 = if (symbolp(vs) && (!vs.is_none())) {
            {
                let vn = string_downcase(vs.to_string());
                map_put(map_put(vmap, vn, f), concat(vn, "-p"), f)
            }
        } else {
            vmap
        };
        xac_mac_put_data_vmap(tail(vars), f, v1)
    }
}

/// Index target module macros, local+imported defs, pure helper value map, and type map in one body pass.
// local
fn xac_mac_index_target(body: Val, dep_exps: HashMap<String, XacStrSet>, macs: Vec<Val>, mset: XacStrSet, defs: XacStrSet, vmap: HashMap<String, Val>, tmap: HashMap<String, Val>) -> Val {
    if (!pairp(body)) {
        vec![reverse(macs), mset, defs, vmap, tmap]
    } else {
        let f = head(body);
        if ((!pairp(f)) || (!symbolp(head(f))) || (!pairp(tail(f)))) {
            xac_mac_index_target(tail(body), dep_exps, macs, mset, defs, vmap, tmap)
        } else {
            let hn = string_downcase(head(f).to_string());
            if (hn == "defmacro") {
                let mn = xac_macro_hdr_name(head(tail(f)));
                xac_mac_index_target(tail(body), dep_exps, cons(f, macs), (if al_truthy(&(mn)) { map_put(mset, mn, true) } else { mset }), (if al_truthy(&(mn)) { map_put(defs, mn, true) } else { defs }), vmap, tmap)
            } else if (hn == "import") {
                let dn = (if symbolp(head(tail(f))) { string_downcase(head(tail(f)).to_string()) } else { None });
                let uo = (if al_truthy(&(dn)) { xac_mac_unqual_imp_opts(tail(tail(f)), None) } else { None });
                let defs1 = (if uo.is_none() { defs } else { (if (!tail(uo).is_none()) { xac_mac_add_sym_list(tail(uo), defs) } else { (if (al_truthy(&(dn)) && dep_exps.contains_key(dn)) { xac_mac_union_set(map_keys(dep_exps.get(dn)), defs) } else { defs }) }) });
                xac_mac_index_target(tail(body), dep_exps, macs, mset, defs1, vmap, tmap)
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let nm = xac_macro_hdr_name(head(tail(f)));
                xac_mac_index_target(tail(body), dep_exps, macs, mset, (if al_truthy(&(nm)) { map_put(defs, nm, true) } else { defs }), if (al_truthy(&(nm)) && (xac_proper_list_len_loop(f, 0) >= 4)) {
                    map_put(vmap, nm, f)
                } else {
                    vmap
                }, tmap)
            } else if (hn == "type") {
                let tn = xac_macro_hdr_name(head(tail(f)));
                xac_mac_index_target(tail(body), dep_exps, macs, mset, (if al_truthy(&(tn)) { map_put(defs, tn, true) } else { defs }), vmap, (if al_truthy(&(tn)) { map_put(tmap, tn, f) } else { tmap }))
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let sn = xac_macro_hdr_name(head(tail(f)));
                let d1 = if al_truthy(&(sn)) {
                    map_put(map_put(map_put(defs, sn, true), concat("make-", sn), true), concat(sn, "-p"), true)
                } else {
                    defs
                };
                let d2 = if al_truthy(&(sn)) {
                    al_or(xac_macro_add_struct_fields(sn, tail(tail(f)), d1), || d1)
                } else {
                    d1
                };
                let v1 = if al_truthy(&(sn)) {
                    xac_mac_put_struct_vmap(sn, tail(tail(f)), f, map_put(map_put(vmap, concat("make-", sn), f), concat(sn, "-p"), f))
                } else {
                    vmap
                };
                xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, v1, (if al_truthy(&(sn)) { map_put(tmap, sn, f) } else { tmap }))
            } else if (hn == "data") {
                let dn = xac_macro_hdr_name(head(tail(f)));
                let d1 = (if al_truthy(&(dn)) { map_put(map_put(defs, dn, true), concat(dn, "-p"), true) } else { defs });
                let pr = if al_truthy(&(dn)) {
                    xac_macro_add_data_vars_ex(tail(tail(f)), d1, HashMap::new())
                } else {
                    None
                };
                let d2 = (if al_truthy(&(pr)) { head(pr) } else { d1 });
                let v1 = if al_truthy(&(dn)) {
                    xac_mac_put_data_vmap(tail(tail(f)), f, map_put(vmap, concat(dn, "-p"), f))
                } else {
                    vmap
                };
                xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, v1, (if al_truthy(&(dn)) { map_put(tmap, dn, f) } else { tmap }))
            } else if (hn == "trait") {
                let tn = xac_macro_hdr_name(head(tail(f)));
                let d1 = (if al_truthy(&(tn)) { map_put(defs, tn, true) } else { defs });
                let d2 = if al_truthy(&(tn)) {
                    al_or(xac_macro_add_trait_methods(tail(tail(f)), d1), || d1)
                } else {
                    d1
                };
                xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, vmap, tmap)
            } else {
                xac_mac_index_target(tail(body), dep_exps, macs, mset, defs, vmap, tmap)
            }
        }
    }
}

/// Collect symbols from `all-s` that appear in `vmap` (ADT constructors) or `tmap` (local types).
// local
fn xac_mac_filter_local_refs(all_s: XacStrList, vmap: HashMap<String, Val>, tmap: HashMap<String, Val>, acc: XacStrList) -> XacStrList {
    if all_s.is_none() {
        acc
    } else {
        let nm = head(all_s);
        if (tmap.contains_key(nm) ||
            (vmap.contains_key(nm) &&
                al_truthy(&({
                    let hf = vmap.get(nm);
                    (pairp(hf) && (symbolp(head(hf)) && (string_downcase(head(hf).to_string()) == "data")))
                })))) {
            xac_mac_filter_local_refs(tail(all_s), vmap, tmap, cons(nm, acc))
        } else {
            xac_mac_filter_local_refs(tail(all_s), vmap, tmap, acc)
        }
    }
}

/// Test whether any symbol in `xs` is present in `sset`.
// local
fn xac_mac_any_in_set_p(xs: XacStrList, sset: XacStrSet) -> bool {
    if xs.is_none() {
        None
    } else if sset.contains_key(head(xs)) {
        true
    } else {
        xac_mac_any_in_set_p(tail(xs), sset)
    }
}

/// Check whether any `defmacro` in `macs` is multi-wave (evaluates another module macro or mentions `defmacro`).
// local
fn xac_mac_any_multi_wave_p(macs: Vec<Val>, mset: XacStrSet) -> bool {
    if macs.is_none() {
        None
    } else {
        let mf = head(macs);
        if (xac_proper_list_len_loop(mf, 0) < 4) {
            true
        } else {
            let ps = nth(2, mf);
            let body = tail(tail(tail(mf)));
            let mlex = xac_mac_bind_ps(ps, HashMap::new());
            let esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(body, mlex, None), None);
            let all_s = xac_mac_all_syms(vec![body], None);
            if (al_truthy(&(xac_mac_any_in_set_p(esyms, mset))) ||
                al_truthy(&(xac_str_list_contains_p(all_s, "defmacro")))) {
                true
            } else {
                xac_mac_any_multi_wave_p(tail(macs), mset)
            }
        }
    }
}

/// Extract all compile-time referenced symbols (evaluated body, param/return types & refinements) of a module helper form.
/// When `multi-wave` is true, include all symbols in the helper body so quoted Wave-2 code cannot bypass conflict checks.
// local
fn xac_mac_helper_syms(hf: Val, vmap: HashMap<String, Val>, tmap: HashMap<String, Val>, multi_wave: bool) -> XacStrList {
    let hhd = string_downcase(head(hf).to_string());
    if ((hhd == "struct") || (hhd == "defstruct") || (hhd == "data") || (hhd == "type")) {
        xac_mac_all_syms(vec![tail(tail(hf))], None)
    } else if (((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local")) &&
        (xac_proper_list_len_loop(hf, 0) >= 4)) {
        let ps = nth(2, hf);
        let hlex = xac_mac_bind_ps(ps, HashMap::new());
        let pm = xac_mac_scan_param_meta(ps, hlex, None, None);
        let rest0 = tail(tail(tail(hf)));
        let has_ret = if pairp(rest0) {
            (if al_truthy(&(xac_arrow_sym_p(head(rest0)))) { pairp(tail(rest0)) } else { None })
        } else {
            None
        };
        let out1 = if al_truthy(&(has_ret)) {
            xac_mac_all_syms(vec![head(tail(rest0))], tail(pm))
        } else {
            tail(pm)
        };
        let stk1 = if (al_truthy(&(has_ret)) && pairp(head(tail(rest0))) && pairp(tail(head(tail(rest0))))) {
            cons(cons(head(tail(head(tail(rest0)))), map_put(hlex, "result", true)), head(pm))
        } else {
            head(pm)
        };
        let rest1 = (if al_truthy(&(has_ret)) { tail(tail(rest0)) } else { rest0 });
        let hbody = xac_skip_cap_spec(rest1);
        let es = xac_mac_scan_eval_syms(xac_mac_push_lex(hbody, hlex, stk1), out1);
        let all_b = xac_mac_all_syms(vec![hbody], None);
        if al_truthy(&(multi_wave)) {
            append(all_b, es)
        } else {
            xac_mac_filter_local_refs(all_b, vmap, tmap, es)
        }
    } else {
        None
    }
}

/// Collect initial compile-time symbol roots from all `defmacro` bodies in `macs`.
// local
fn xac_mac_macro_roots(macs: Vec<Val>, vmap: HashMap<String, Val>, tmap: HashMap<String, Val>, multi_wave: bool, acc: XacStrList) -> XacStrList {
    if macs.is_none() {
        acc
    } else {
        let mf = head(macs);
        if (xac_proper_list_len_loop(mf, 0) < 4) {
            xac_mac_macro_roots(tail(macs), vmap, tmap, multi_wave, xac_mac_all_syms(vec![mf], acc))
        } else {
            let ps = nth(2, mf);
            let body = tail(tail(tail(mf)));
            let mlex = xac_mac_bind_ps(ps, HashMap::new());
            let esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(body, mlex, None), None);
            let all_s = xac_mac_all_syms(vec![body], None);
            let acc1 = if al_truthy(&(multi_wave)) {
                append(all_s, acc)
            } else {
                xac_mac_filter_local_refs(all_s, vmap, tmap, append(esyms, acc))
            };
            xac_mac_macro_roots(tail(macs), vmap, tmap, multi_wave, acc1)
        }
    }
}

/// Follow reachable module-internal macro helpers and return true iff any genuinely free compile-time symbol hits
/// `amb-all`; if a reachable helper calls another module macro (indirect multi-wave), restart conservatively.
// local
fn xac_mac_reach_conflict_loop(todo: XacStrList, macs: Vec<Val>, mset: XacStrSet, m_defs: XacStrSet, vmap: HashMap<String, Val>, tmap: HashMap<String, Val>, amb_all: XacStrSet, multi_wave: bool, seen: XacStrSet) -> bool {
    if todo.is_none() {
        None
    } else {
        let nm = head(todo);
        let rem = tail(todo);
        if ((string_find(nm, "/", 0) >= 0) || seen.contains_key(nm)) {
            xac_mac_reach_conflict_loop(rem, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, seen)
        } else if ((!al_truthy(&(multi_wave))) && mset.contains_key(nm)) {
            xac_mac_reach_conflict_loop(xac_mac_macro_roots(macs, vmap, tmap, true, None), macs, mset, m_defs, vmap, tmap, amb_all, true, HashMap::new())
        } else if (!m_defs.contains_key(nm)) {
            if amb_all.contains_key(nm) {
                true
            } else {
                xac_mac_reach_conflict_loop(rem, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, map_put(seen, nm, true))
            }
        } else {
            let s1 = map_put(seen, nm, true);
            let t1 = if vmap.contains_key(nm) {
                append(xac_mac_helper_syms(vmap.get(nm), vmap, tmap, multi_wave), rem)
            } else {
                rem
            };
            let t2 = if tmap.contains_key(nm) {
                append(xac_mac_helper_syms(tmap.get(nm), vmap, tmap, multi_wave), t1)
            } else {
                t1
            };
            xac_mac_reach_conflict_loop(t2, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, s1)
        }
    }
}

/// Check whether any `(struct ...)`/`(defstruct ...)` field spec in `body` references an ambient type not defined locally.
// local
fn xac_mac_struct_type_conflict_p(body: Val, local_typs: XacStrSet, amb_typs: XacStrSet) -> bool {
    if (!pairp(body)) {
        None
    } else {
        let f = head(body);
        if (pairp(f) &&
            symbolp(head(f)) &&
            al_truthy(&({
                let hn = string_downcase(head(f).to_string());
                ((hn == "struct") || (hn == "defstruct"))
            })) &&
            pairp(tail(f))) {
            let syms = xac_mac_all_syms(vec![tail(tail(f))], None);
            if al_truthy(&(xac_mac_any_outside_p(syms, local_typs, amb_typs))) {
                true
            } else {
                xac_mac_struct_type_conflict_p(tail(body), local_typs, amb_typs)
            }
        } else {
            xac_mac_struct_type_conflict_p(tail(body), local_typs, amb_typs)
        }
    }
}

/// Return true iff any symbol in `syms` is in `target` and NOT in `local`.
// local
fn xac_mac_any_outside_p(syms: XacStrList, local: XacStrSet, target: XacStrSet) -> bool {
    if syms.is_none() {
        None
    } else {
        let s = head(syms);
        if (target.contains_key(s) && (!local.contains_key(s))) {
            true
        } else {
            xac_mac_any_outside_p(tail(syms), local, target)
        }
    }
}

/// Check whether any `match`/`recv-match` pattern in `stk` mentions an ambient nullary ADT variant not defined in `m-defs`.
// local
fn xac_mac_match_nullary_conflict_p(stk: Vec<Val>, m_defs: XacStrSet, amb_nulls: XacStrSet) -> bool {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (!pairp(x)) {
            xac_mac_match_nullary_conflict_p(rem, m_defs, amb_nulls)
        } else {
            let hd = head(x);
            if (symbolp(hd) &&
                al_truthy(&({
                    let hn = string_downcase(hd.to_string());
                    ((hn == "match") || (hn == "recv-match"))
                }))) {
                let cls = if (string_downcase(hd.to_string()) == "match") {
                    (if pairp(tail(x)) { tail(tail(x)) } else { None })
                } else {
                    tail(x)
                };
                if al_truthy(&(xac_mac_match_cls_nullary_p(cls, m_defs, amb_nulls))) {
                    true
                } else {
                    xac_mac_match_nullary_conflict_p(xac_mac_push_any(tail(x), rem), m_defs, amb_nulls)
                }
            } else {
                xac_mac_match_nullary_conflict_p(cons(hd, cons(tail(x), rem)), m_defs, amb_nulls)
            }
        }
    }
}

/// Check clause heads of one `match`/`recv-match` against `amb-nulls` (ignoring local defs).
// local
fn xac_mac_match_cls_nullary_p(cls: Val, m_defs: XacStrSet, amb_nulls: XacStrSet) -> bool {
    if (!pairp(cls)) {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl) &&
            al_truthy(&(xac_mac_any_outside_p(xac_mac_all_syms(vec![head(cl)], None), m_defs, amb_nulls)))) {
            true
        } else {
            xac_mac_match_cls_nullary_p(tail(cls), m_defs, amb_nulls)
        }
    }
}

/// Validate `(dep_1 ... dep_k target)`, check ambient type conflicts on deps, and collect `dep-exps`; returns `(cons target dep-exps)` or `nil`.
// local
fn xac_mac_scan_input_mods(forms: Val, amb_typs: XacStrSet, dep_exps: HashMap<String, XacStrSet>) -> Val {
    if (!pairp(forms)) {
        None
    } else {
        let m = head(forms);
        let rest = tail(forms);
        if ((!pairp(m)) ||
            (!symbolp(head(m))) ||
            (!(string_downcase(head(m).to_string()) == "module")) ||
            (!pairp(tail(m))) ||
            (!symbolp(head(tail(m))))) {
            None
        } else {
            let body = tail(tail(m));
            let dt = xac_mac_mod_def_set(body, HashMap::new(), HashMap::new());
            if ((amb_typs.len() > 0) && al_truthy(&(xac_mac_struct_type_conflict_p(body, tail(dt), amb_typs)))) {
                None
            } else if rest.is_none() {
                cons(m, dep_exps)
            } else {
                let dname = string_downcase(head(tail(m)).to_string());
                let exps = xac_mac_mod_exports(body, head(dt), HashMap::new());
                xac_mac_scan_input_mods(rest, amb_typs, map_put(dep_exps, dname, exps))
            }
        }
    }
}

/// Return true if `input` fails to parse or its compile-time macro scope, struct field types, or match patterns
/// can observe any ambient top-level declaration in `amb = (vec amb-all amb-types amb-nullaries)`.
// local
fn xac_macro_input_conflicts_p(input: String, amb: Val) -> bool {
    let amb_all = al_at(amb, 0);
    let amb_typs = al_at(amb, 1);
    let amb_nulls = al_at(amb, 2);
    if (amb_all.len() == 0) {
        None
    } else {
        let r = xac_parse_lisp(input);
        if (!al_truthy(&(head(r)))) {
            true
        } else {
            let scanned = xac_mac_scan_input_mods(tail(r), amb_typs, HashMap::new());
            if scanned.is_none() {
                true
            } else {
                let target = head(scanned);
                let dep_exps = tail(scanned);
                let body = tail(tail(target));
                let idx = xac_mac_index_target(body, dep_exps, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
                let macs = al_at(idx, 0);
                let mset = al_at(idx, 1);
                let m_defs = al_at(idx, 2);
                let vmap = al_at(idx, 3);
                let tmap = al_at(idx, 4);
                al_or(
                    if (amb_nulls.len() > 0) {
                        xac_mac_match_nullary_conflict_p(body, m_defs, amb_nulls)
                    } else {
                        None
                    },
                    || {
                        let mw = xac_mac_any_multi_wave_p(macs, mset);
                        let roots = xac_mac_macro_roots(macs, vmap, tmap, mw, None);
                        xac_mac_reach_conflict_loop(roots, macs, mset, m_defs, vmap, tmap, amb_all, mw, HashMap::new())
                    }
                )
            }
        }
    }
}

/// Order a target's clean dependency closure by its own imports, independent of the caller's DFS order.
/// Pending names visit dependencies; pending source pairs finish visits. Ambient-bypassed deps return `'conflict`.
// local
fn xac_macro_deps_loop(pending: Vec<Val>, clean_deps: HashMap<String, Val>, conflict_deps: XacStrSet, seen: XacStrSet, acc: Vec<XacStrPair>) -> XacTagged<Val> {
    if pending.is_none() {
        cons(sym("ok"), reverse(acc))
    } else {
        let item = head(pending);
        let rest = tail(pending);
        if pairp(item) {
            xac_macro_deps_loop(rest, clean_deps, conflict_deps, seen, cons(item, acc))
        } else if seen.contains_key(item) {
            xac_macro_deps_loop(rest, clean_deps, conflict_deps, seen, acc)
        } else if conflict_deps.contains_key(item) {
            cons(sym("conflict"), None)
        } else if clean_deps.contains_key(item) {
            let dep = clean_deps.get(item);
            xac_macro_deps_loop(append(al_at(dep, 1), cons(al_at(dep, 0), rest)), clean_deps, conflict_deps, map_put(seen, item, true), acc)
        } else {
            cons(sym("miss"), None)
        }
    }
}

/// Build the exact compiler input, return `'conflict` if a dependency was bypassed for caller shadowing, or `nil` if uncached.
// local
fn xac_macro_module_input(part: Val, clean_deps: HashMap<String, Val>, conflict_deps: XacStrSet) -> Val {
    if al_truthy(&(al_at(part, 3))) {
        let imports = al_at(part, 2);
        let pair = al_at(part, 0);
        if imports.is_none() {
            tail(pair)
        } else {
            let deps = xac_macro_deps_loop(imports, clean_deps, conflict_deps, HashMap::new(), None);
            if al_eq(head(deps), sym("ok")) {
                xac_concat_pair_contents_loop(append(tail(deps), vec![pair]), None)
            } else if al_eq(head(deps), sym("conflict")) {
                sym("conflict")
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Only a single macro-free module with the target name can replace one source pair in the bundle.
// local
fn xac_macro_module_output_p(out: String, name: String) -> bool {
    if (!al_truthy(&(xac_may_have_defmacro_p(out)))) {
        {
            let r = xac_parse_lisp(out);
            let forms = tail(r);
            let form = (if pairp(forms) { head(forms) } else { None });
            if al_truthy(&(head(r))) {
                (
                    pairp(form) &&
                    (
                        tail(forms).is_none() &&
                        (
                            al_eq(head(form), sym("module")) &&
                            (
                                pairp(tail(form)) &&
                                (
                                    symbolp(head(tail(form))) &&
                                    ((head(tail(form)).to_string() == name) && (xac_proper_list_len_loop(form, 0) >= 2))
                                )
                            )
                        )
                    )
                )
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Cache only the expanded target. Keep its raw text when the closure is incomplete or expansion is rejected.
// local
// !caps: (!fs !exec !try)
fn xac_macro_module(runner: Val, ctx: Val, src: String, input: Val, name: String) -> String {
    let entry = if al_truthy(&(input)) {
        xac_macro_entry(ctx, "mod", xac_macro_key(ctx, "mod", input))
    } else {
        None
    };
    let hit = (if al_truthy(&(entry)) { xac_macro_read(entry) } else { None });
    if stringp(hit) {
        hit
    } else {
        let skip = xac_macro_entry(ctx, "skip", xac_macro_key(ctx, "skip", (if al_truthy(&(input)) { input } else { src })));
        if (xac_macro_read(skip) == "skip") {
            src
        } else if input.is_none() {
            xac_macro_publish(ctx, skip, "skip");
            src
        } else {
            let r = xac_macro_run_snapshot(runner, "xa-expand-module-private-macros-source", input);
            let rc = nth(0, r);
            let out = nth(1, r);
            if ((rc == 0) && al_truthy(&(xac_macro_module_output_p(out, name)))) {
                xac_macro_publish(ctx, entry, out);
                out
            } else {
                let msg = concat(out, nth(2, r));
                if ((rc == 0) ||
                    (string_find(msg, "NOT_PRIVATE_MODULE:", 0) >= 0) ||
                    (string_find(msg, "Unknown exported function", 0) >= 0)) {
                    xac_macro_publish(ctx, skip, "skip");
                }
                src
            }
        }
    }
}

/// Preserve bundle order and index preceding macro-free modules, bypassing Tier 1 without publishing `skip_` when
/// caller top-level names overlap free compile-time references of the target's macros or its type/pattern scopes.
// local
// !caps: (!fs !exec !try)
fn xac_macro_modules_loop(runner: Val, ctx: Val, parts: Vec<Val>, amb: Val, clean_deps: HashMap<String, Val>, conflict_deps: XacStrSet, acc: Vec<XacStrPair>) -> Vec<XacStrPair> {
    let part = head(parts);
    let item = al_at(part, 0);
    if tail(parts).is_none() {
        reverse(cons(item, acc))
    } else {
        let src = tail(item);
        let has_mac = xac_may_have_defmacro_p(src);
        let input = if al_truthy(&(has_mac)) {
            xac_macro_module_input(part, clean_deps, conflict_deps)
        } else {
            None
        };
        let conflict = if al_truthy(&(has_mac)) {
            if al_eq(input, sym("conflict")) {
                true
            } else {
                (if stringp(input) { xac_macro_input_conflicts_p(input, amb) } else { None })
            }
        } else {
            None
        };
        let next = (if (!al_truthy(&(has_mac))) { item } else { (if al_truthy(&(conflict)) { item } else { cons(head(item), xac_macro_module(runner, ctx, src, input, al_at(part, 1))) }) });
        let cdeps = if (al_truthy(&(conflict)) && stringp(al_at(part, 1))) {
            map_put(conflict_deps, al_at(part, 1), true)
        } else {
            conflict_deps
        };
        let clean = if (al_truthy(&(al_at(part, 3))) && xac_may_have_defmacro_p(tail(next)).is_none()) {
            map_put(clean_deps, al_at(part, 1), vec![next, al_at(part, 2)])
        } else {
            clean_deps
        };
        xac_macro_modules_loop(runner, ctx, tail(parts), amb, clean, cdeps, cons(next, acc))
    }
}

/// Materialize imports and carry one cache context through both expansion tiers.
// local
// !caps: (!fs !exec !try)
fn xac_prepare_bundled_file_ex(opts: XacOpts, entry_path: String, lib_ok: bool, self_dir: String, runner: Val) -> XacTagged<Val> {
    let dres = xac_resolve_entry_deps_info(opts, entry_path, lib_ok);
    if al_eq(head(dres), sym("err")) {
        dres
    } else if al_eq(head(dres), sym("direct")) {
        cons(sym("direct"), entry_path)
    } else {
        let resolved = tail(dres);
        let pairs = xac_dep_source_pairs(resolved, None);
        let mac_runner = if (al_truthy(&(xac_macro_cache_enabled_p(opts))) && al_truthy(&(xac_macro_pairs_p(pairs)))) {
            if al_truthy(&(runner)) {
                runner
            } else {
                {
                    let r = xac_resolve_compiler(opts, self_dir);
                    if al_truthy(&(head(r))) {
                        cons(None, tail(r))
                    } else {
                        None
                    }
                }
            }
        } else {
            None
        };
        let ctx = (if al_truthy(&(mac_runner)) { xac_macro_context(opts, tail(mac_runner)) } else { None });
        let amb = if al_truthy(&(ctx)) {
            xac_macro_ambient_scope(resolved, HashMap::new(), HashMap::new(), HashMap::new())
        } else {
            None
        };
        let parts = if al_truthy(&(amb)) {
            xac_macro_modules_loop(mac_runner, ctx, resolved, amb, HashMap::new(), HashMap::new(), None)
        } else {
            pairs
        };
        let src = xac_concat_pair_contents_loop(parts, None);
        xac_let_ok_with(e(cons(sym("err"), e)), stage(xac_stage_source(src))(), cons(sym("bundled"), cons(vec![stage, ctx, mac_runner], tail(stage))))
    }
}

/// Return a self-contained entry directly or snapshot resolved imports for source tooling.
// !caps: (!fs !exec !try)
pub fn xac_prepare_bundled_file(opts: XacOpts, entry_path: String, self_dir: String) -> XacTagged<Val> {
    xac_prepare_bundled_file_ex(opts, entry_path, None, self_dir, None)
}

/// Release only the staging snapshot, not the cache context or any of its entries.
// !caps: (!fs !exec !try)
pub fn xac_cleanup_bundle(bpair: Val) -> Val {
    if al_truthy(&(bpair)) {
        xac_cleanup_source_stage(al_at(head(bpair), 0))
    } else {
        None
    }
}

/// Return the length of a proper list, or -1 if the list is dotted/improper.
pub fn xac_proper_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xac_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Test whether an AST node is a symbol beginning with '!' (capability annotation).
pub fn xac_bang_sym_p(x: Val) -> bool {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Lowercase a symbol name and strip a leading '!' if present.
pub fn xac_unbang_str(sym_2: Symbol) -> String {
    let s = string_downcase(sym_2.to_string());
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// Test whether an AST node is the return-type arrow symbol '->'.
pub fn xac_arrow_sym_p(x: Val) -> bool {
    (symbolp(x) && (string_downcase(x.to_string()) == "->"))
}

/// Check whether a lowercased capability name (including 'dyn') is recognized in function signatures.
pub fn xac_valid_cap_name_p(low: String) -> bool {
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

/// Check whether an AST node is a valid '!cap' capability symbol.
pub fn xac_valid_cap_sym_p(x: Val) -> bool {
    (if al_truthy(&(xac_bang_sym_p(x))) { xac_valid_cap_name_p(xac_unbang_str(x)) } else { None })
}

/// Check whether an AST node is a non-empty proper list of valid '!cap' capability symbols.
pub fn xac_valid_cap_list_p(xs: Val) -> bool {
    if (xs.is_none() || (!pairp(xs))) {
        None
    } else if tail(xs).is_none() {
        xac_valid_cap_sym_p(head(xs))
    } else {
        if al_truthy(&(xac_valid_cap_sym_p(head(xs)))) {
            xac_valid_cap_list_p(tail(xs))
        } else {
            None
        }
    }
}

/// Test whether an AST node is a valid capability annotation (single '!cap' or list of them).
pub fn xac_cap_form_p(x: Val) -> bool {
    al_or(xac_valid_cap_sym_p(x), || xac_valid_cap_list_p(x))
}

/// Skip an optional leading capability annotation before a function's contract/body forms.
pub fn xac_skip_cap_spec(forms: Val) -> Val {
    if (pairp(forms) && al_truthy(&(xac_cap_form_p(head(forms)))) && pairp(tail(forms))) {
        tail(forms)
    } else {
        forms
    }
}

/// Check whether a symbol names a built-in primitive or container type in contract/refinement scanning.
pub fn xac_known_prim_type_p(sym_2: Val) -> bool {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = xac_unbang_str(sym_2);
        (
            (s == "i64") ||
            (
                (s == "int") ||
                (
                    (s == "integer") ||
                    (
                        (s == "fixnum") ||
                        (
                            (s == "num") ||
                            (
                                (s == "number") ||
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
                                                                                                                    (
                                                                                                                        (s == "list") ||
                                                                                                                        (
                                                                                                                            (s == "pair") ||
                                                                                                                            (
                                                                                                                                (s == "fn") ||
                                                                                                                                ((s == "function") || ((s == "values") || ((s == "struct") || (s == "future"))))
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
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

/// Count the number of type parameters declared on a struct or ADT header form.
pub fn xac_tparam_cnt(hdr: Val) -> i64 {
    if symbolp(hdr) {
        0
    } else if (pairp(hdr) && symbolp(head(hdr)) && pairp(tail(hdr))) {
        let n = xac_proper_list_len_loop(tail(hdr), 0);
        if (n > 0) {
            n
        } else {
            0
        }
    } else {
        0
    }
}

/// Extract the lowercased type name from a struct/data header symbol or parameterized list.
pub fn xac_type_hdr_name(hdr: Val) -> Val {
    if symbolp(hdr) {
        string_downcase(hdr.to_string())
    } else if (pairp(hdr) && symbolp(head(hdr))) {
        string_downcase(head(hdr).to_string())
    } else {
        None
    }
}

/// Find the index of the final '/' byte in a string, scanning forward.
pub fn xac_last_slash_idx(s: String, i: i64, last: i64) -> i64 {
    if (i >= s.len()) {
        last
    } else {
        xac_last_slash_idx(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Parse optional :as alias and :only symbol-list clauses from an (import ...) form.
pub fn xac_parse_imp_alias_only(opts: Val, alias: Val, onlys: Vec<Val>, has_only: bool) -> Vec<Val> {
    if opts.is_none() {
        vec![alias, onlys, has_only]
    } else if (!pairp(opts)) {
        vec![alias, onlys, has_only]
    } else {
        let kw = head(opts);
        if (symbolp(kw) && pairp(tail(opts))) {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                let al = (if symbolp(head(tail(opts))) { string_downcase(head(tail(opts)).to_string()) } else { alias });
                xac_parse_imp_alias_only(tail(tail(opts)), al, onlys, has_only)
            } else if (ks == ":only") {
                let ol = (if (xac_proper_list_len_loop(head(tail(opts)), 0) >= 0) { head(tail(opts)) } else { onlys });
                xac_parse_imp_alias_only(tail(tail(opts)), alias, ol, true)
            } else {
                vec![alias, onlys, has_only]
            }
        } else {
            vec![alias, onlys, has_only]
        }
    }
}

/// Bind imported module type arities into the active type map under qualified and/or unqualified names.
pub fn xac_bind_imported_tkeys(keys: XacStrList, tm: String, pfx: Val, unqual: bool, tmap: XacStrIntMap) -> XacStrIntMap {
    if keys.is_none() {
        tmap
    } else {
        let k = head(keys);
        let ar = tmap.get(concat(tm, "/", k));
        if ar.is_none() {
            xac_bind_imported_tkeys(tail(keys), tm, pfx, unqual, tmap)
        } else {
            let t1 = (if (!pfx.is_none()) { map_put(tmap, concat(pfx, "/", k), ar) } else { tmap });
            let t2 = (if al_truthy(&(unqual)) { map_put(t1, k, ar) } else { t1 });
            xac_bind_imported_tkeys(tail(keys), tm, pfx, unqual, t2)
        }
    }
}

/// Collect lowercased string names from a list of symbol AST nodes.
pub fn xac_sym_names_loop(xs: Vec<Val>, acc: XacStrList) -> XacStrList {
    if xs.is_none() {
        reverse(acc)
    } else if symbolp(head(xs)) {
        xac_sym_names_loop(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    } else {
        xac_sym_names_loop(tail(xs), acc)
    }
}

/// Apply an (import ...) form's exported type declarations into the current scope's type map.
pub fn xac_apply_imp_types(f: (Val, Val), cur_mod: Val, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        tmap
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let parsed = xac_parse_imp_alias_only(tail(tail(f)), None, None, None);
        let al = al_at(parsed, 0);
        let onlys = al_at(parsed, 1);
        let hason = al_at(parsed, 2);
        let allkeys = {
            let mt = mtyps.get(tm);
            if mt.is_none() {
                None
            } else {
                map_keys(mt)
            }
        };
        let keys = (if al_truthy(&(hason)) { xac_sym_names_loop(onlys, None) } else { allkeys });
        let pfx = (if al.is_none() { tm } else { al });
        let t1 = xac_bind_imported_tkeys(allkeys, tm, pfx, None, tmap);
        if al.is_none() {
            xac_bind_imported_tkeys(keys, tm, None, true, t1)
        } else {
            t1
        }
    }
}

/// Collect struct/data/type-alias arities and imported type bindings across top-level and module forms.
pub fn xac_collect_tdecls_loop(forms: Vec<Val>, cur_mod: Val, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap {
    if forms.is_none() {
        tmap
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)
        } else {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                let mname = string_downcase(head(tail(f)).to_string());
                let in_tmap = xac_collect_tdecls_loop(tail(tail(f)), mname, tmap, mexps, mtyps);
                xac_collect_tdecls_loop(rem, cur_mod, in_tmap, mexps, mtyps)
            } else if (((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) &&
                pairp(tail(f))) {
                let nm = xac_type_hdr_name(head(tail(f)));
                if nm.is_none() {
                    xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)
                } else {
                    let ar = xac_tparam_cnt(head(tail(f)));
                    let t1 = if cur_mod.is_none() {
                        map_put(tmap, nm, ar)
                    } else {
                        map_put(tmap, concat(cur_mod, "/", nm), ar)
                    };
                    let mt1 = if cur_mod.is_none() {
                        mtyps
                    } else {
                        map_put(mtyps, cur_mod, map_put(al_map_get_or(mtyps, cur_mod, HashMap::new()), nm, true))
                    };
                    xac_collect_tdecls_loop(rem, cur_mod, t1, mexps, mt1)
                }
            } else if (hn == "import") {
                xac_collect_tdecls_loop(rem, cur_mod, xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps), mexps, mtyps)
            } else {
                xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)
            }
        }
    }
}

/// Apply top-level (import ...) type bindings to build the effective type map for a scope.
pub fn xac_resolve_imp_tmap_loop(forms: Vec<Val>, cur_mod: Val, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap {
    if forms.is_none() {
        tmap
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)
        } else {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                let mname = string_downcase(head(tail(f)).to_string());
                let mt = mtyps.get(mname);
                let mod_t = if mt.is_none() {
                    tmap
                } else {
                    xac_bind_imported_tkeys(map_keys(mt), mname, None, true, tmap)
                };
                let _sub = xac_resolve_imp_tmap_loop(tail(tail(f)), mname, mod_t, mexps, mtyps);
                xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)
            } else if (hn == "import") {
                xac_resolve_imp_tmap_loop(rem, cur_mod, xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps), mexps, mtyps)
            } else {
                xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)
            }
        }
    }
}

/// Check whether every element of a list is a well-formed Alien type expression under tmap.
pub fn xac_type_expr_list_p(xs: Val, tmap: XacStrIntMap) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(&(xac_type_expr_p(head(xs), tmap)))) {
        xac_type_expr_list_p(tail(xs), tmap)
    } else {
        None
    }
}

/// Check closed-union members, where the nullable `nil` member is legal beside ordinary type expressions.
pub fn xac_union_member_list_p(xs: Val, tmap: XacStrIntMap) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && (head(xs).is_none() || al_truthy(&(xac_type_expr_p(head(xs), tmap))))) {
        xac_union_member_list_p(tail(xs), tmap)
    } else {
        None
    }
}

/// Recognize a well-formed closed union so `(list (or i64 str))` is read as a type, never as a refinement predicate.
pub fn xac_or_type_expr_p(p0: Val, tmap: XacStrIntMap) -> bool {
    if pairp(p0) {
        if symbolp(head(p0)) {
            if (!head(p0).is_none()) {
                (if (string_downcase(head(p0).to_string()) == "or") { xac_type_expr_p(p0, tmap) } else { None })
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

/// Check whether an AST node is a syntactically valid `!cap` or `!e` effect symbol inside a 3-arg `fn` type.
pub fn xac_fn_eff_sym_p(x: Val, allow_pure: bool) -> bool {
    if (!symbolp(x)) {
        None
    } else {
        let raw = x.to_string();
        if (raw.len() > 1) {
            if (al_at(raw, 0) == 33) {
                if (bytes_find_byte(raw, 0, 47) < 0) {
                    {
                        let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                        if al_truthy(&((if al_truthy(&(allow_pure)) { allow_pure } else { (!(low == "pure")) }))) {
                            if (low == "pure") {
                                true
                            } else {
                                al_or(
                                    xac_valid_cap_name_p(low),
                                    || (!((low == "vec") ||
                                        (low == "map") ||
                                        (low == "i64-vec") ||
                                        (low == "f64-vec") ||
                                        (low == "f32-vec") ||
                                        (low == "i32-vec") ||
                                        (low == "u8-vec")))
                                )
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
}

/// Check whether a non-empty proper list contains only valid `!cap`/`!e` effect symbols (excluding `!pure`).
pub fn xac_fn_eff_list_p(xs: Val) -> bool {
    if (xs.is_none() || (!pairp(xs))) {
        None
    } else if tail(xs).is_none() {
        xac_fn_eff_sym_p(head(xs), None)
    } else {
        if al_truthy(&(xac_fn_eff_sym_p(head(xs), None))) {
            xac_fn_eff_list_p(tail(xs))
        } else {
            None
        }
    }
}

/// Check whether the 3rd argument of `(fn (A ...) R eff)` is a valid effect annotation (`()`, `!pure`, `!cap`/`!e`, or list).
pub fn xac_fn_eff_syntax_p(eff: Val) -> bool {
    if eff.is_none() {
        true
    } else if symbolp(eff) {
        xac_fn_eff_sym_p(eff, true)
    } else if pairp(eff) {
        xac_fn_eff_list_p(eff)
    } else {
        None
    }
}

/// Largest element count a length-indexed vector type may declare, matching the compiler's static bound.
pub fn xac_vec_len_max() -> i64 {
    1048576
}

/// Check whether an AST node is a usable length index of `(vec T N)` / `(f64-vec N)`: an integer in `0..1048576`.
pub fn xac_vec_len_ok_p(x: Val) -> bool {
    (numberp(x) && ((!f64p(x)) && ((x >= 0) && (x <= xac_vec_len_max()))))
}

/// Recognize the five unboxed typed-array heads that accept a length index, e.g. `(f64-vec 4)`.
pub fn xac_typed_vec_head_p(s: String) -> bool {
    (
        (s == "f64-vec") ||
        ((s == "i64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
    )
}

/// Check whether every argument of a user-declared parameterized type parses, allowing effect arguments
/// (`(Router !io)`, `(Router !pure)`, `(Router !e)`, `(Handler ())`, `(Handler (!io !fs))`) where bound.
pub fn xac_targ_list_p(xs: Val, tmap: XacStrIntMap) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) &&
        (al_truthy(&(xac_fn_eff_syntax_p(head(xs)))) || al_truthy(&(xac_type_expr_p(head(xs), tmap))))) {
        xac_targ_list_p(tail(xs), tmap)
    } else {
        None
    }
}

/// Validate whether an AST form is a recognized primitive, compound, or declared user type expression.
pub fn xac_type_expr_p(expr: Val, tmap: XacStrIntMap) -> bool {
    if symbolp(expr) {
        let ls = string_downcase(expr.to_string());
        al_or(xac_known_prim_type_p(expr), || (al_map_get_or(tmap, ls, -1) == 0))
    } else if (pairp(expr) &&
        (xac_proper_list_len_loop(expr, 0) >= 0) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_eq(head(expr), true)))) {
        let hd = head(expr);
        let args = tail(expr);
        let hs = string_downcase(hd.to_string());
        let s = xac_unbang_str(hd);
        let n = xac_proper_list_len_loop(args, 0);
        if (s == "vec") {
            if al_truthy(&(if (n == 1) {
                    true
                } else {
                    (if (n == 2) { xac_vec_len_ok_p(head(tail(args))) } else { None })
                })) {
                xac_type_expr_p(head(args), tmap)
            } else {
                None
            }
        } else if al_truthy(&(xac_typed_vec_head_p(s))) {
            (if (n == 1) { xac_vec_len_ok_p(head(args)) } else { None })
        } else if ((hs == "list") || (hs == "pvec") || (hs == "?") || (hs == "future")) {
            (if (n == 1) { xac_type_expr_p(head(args), tmap) } else { None })
        } else if ((hs == "pair") || (s == "map")) {
            (if (n == 2) { xac_type_expr_list_p(args, tmap) } else { None })
        } else if (hs == "pid") {
            (if (n == 1) { xac_type_expr_p(head(args), tmap) } else { None })
        } else if (hs == "or") {
            (if (n >= 2) { xac_union_member_list_p(args, tmap) } else { None })
        } else if (hs == "values") {
            xac_type_expr_list_p(args, tmap)
        } else if (hs == "tuple") {
            (if (n >= 1) { xac_type_expr_list_p(args, tmap) } else { None })
        } else if (hs == "struct") {
            (if (n == 1) { xac_type_expr_p(head(args), tmap) } else { None })
        } else if ((hs == "fn") || (hs == "function")) {
            if al_truthy(&(if (n == 2) {
                    true
                } else {
                    (if (n == 3) { xac_fn_eff_syntax_p(nth(2, args)) } else { None })
                })) {
                if (xac_proper_list_len_loop(head(args), 0) >= 0) {
                    if al_truthy(&(xac_type_expr_list_p(head(args), tmap))) {
                        xac_type_expr_p(head(tail(args)), tmap)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let nt = al_map_get_or(tmap, hs, 0);
            (if (nt > 0) { (if (n == nt) { xac_targ_list_p(args, tmap) } else { None }) } else { None })
        }
    } else {
        None
    }
}

/// Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: true when an unquoted `result`
/// symbol occurs anywhere in a form, call heads included (skips quote and __xa_vec_lit subforms).
pub fn xac_ret_mentions_result_loop(stk: Vec<Val>) -> bool {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if (string_downcase(e.to_string()) == "result") {
                true
            } else {
                xac_ret_mentions_result_loop(rem)
            }
        } else if pairp(e) {
            let hd = head(e);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
                xac_ret_mentions_result_loop(rem)
            } else {
                xac_ret_mentions_result_loop(cons(head(e), cons(tail(e), rem)))
            }
        } else {
            xac_ret_mentions_result_loop(rem)
        }
    }
}

/// Mirror of the compiler's xa-ret-pred-head-p: does a return spec's second item start with a refinement predicate?
pub fn xac_ret_pred_head_p(p0: Val) -> bool {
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
                                                                                                        (
                                                                                                            (s == "mapp") ||
                                                                                                            ((s == "numberp") || ((s == "stringp") || ((s == "symbolp") || (s == "futurep"))))
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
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

/// Mirror the compiler's return splitter (xa-split-ret-refinement-tp): is a 2-element return spec `(T0 P0)` a
/// refinement (runtime ensures P0)? Keeps the anti-skip contract count >= the contracts the compiler emits.
pub fn xac_ret_has_refinement_p(rawret: Val, tmap: XacStrIntMap, res_is_tp: bool) -> bool {
    if (pairp(rawret) && (xac_proper_list_len_loop(rawret, 0) == 2)) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        let ment = (if (!al_truthy(&(res_is_tp))) { xac_ret_mentions_result_loop(vec![p0]) } else { None });
        if (!pairp(p0)) {
            None
        } else if (!symbolp(t0)) {
            true
        } else {
            let ts = string_downcase(t0.to_string());
            let ar = al_map_get_or(tmap, ts, -1);
            if ((ts == "values") || (ts == "fn") || (ts == "struct") || (ts == "?") || (ts == "tuple")) {
                None
            } else if ((ts == "or") || (ts == "pid")) {
                (!(al_truthy(&(xac_type_expr_p(rawret, tmap)))))
            } else if (ar > 0) {
                ment
            } else if ((ts == "list") || (ts == "vec") || (ts == "pvec") || (ts == "!vec") || (ts == "future")) {
                if al_truthy(&(ment)) {
                    ment
                } else {
                    if al_truthy(&(xac_ret_pred_head_p(p0))) {
                        (!(al_truthy(&(xac_or_type_expr_p(p0, tmap)))))
                    } else {
                        None
                    }
                }
            } else {
                true
            }
        }
    } else {
        None
    }
}

/// Return true when a function header's type-parameter list declares a parameter named `result` (case-insensitive).
pub fn xac_hdr_result_tparam_p(hdr: Val) -> bool {
    (if pairp(hdr) { xac_sym_list_has_result_p(tail(hdr)) } else { None })
}

/// Scan a (possibly improper) list for a symbol spelled `result` in any letter case, looking inside Wave-T9C
/// `(a Trait ...)` constraint entries so a constrained type parameter named `result` is still seen.
pub fn xac_sym_list_has_result_p(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if (symbolp(head(xs)) && (string_downcase(head(xs).to_string()) == "result")) {
        true
    } else if (pairp(head(xs)) &&
        symbolp(head(head(xs))) &&
        (string_downcase(head(head(xs)).to_string()) == "result")) {
        true
    } else {
        xac_sym_list_has_result_p(tail(xs))
    }
}

/// Accept a plain `name` or polymorphic `(name tp ...)` function header (the compiler emits contracts for both).
pub fn xac_def_header_p(hdr: Val) -> bool {
    (symbolp(hdr) || (pairp(hdr) && symbolp(head(hdr))))
}

/// Scan leading requires/ensures/decreases contract clauses to check if any non-empty ensures clause is present.
pub fn xac_split_contracts_has_ens_p(forms: Val, has_ens: bool) -> bool {
    if (pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hd = string_downcase(head(head(forms)).to_string());
        if (hd == "ensures") {
            xac_split_contracts_has_ens_p(tail(forms), (if al_truthy(&(has_ens)) { has_ens } else { pairp(tail(head(forms))) }))
        } else if ((hd == "requires") || (hd == "decreases")) {
            xac_split_contracts_has_ens_p(tail(forms), has_ens)
        } else {
            has_ens
        }
    } else {
        has_ens
    }
}

/// Determine whether a top-level function definition (plain or polymorphic header) declares a return refinement or ensures postcondition.
pub fn xac_defun_has_ensures_with(f: Val, tmap: XacStrIntMap) -> bool {
    if (pairp(f) &&
        (al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("defun-local")) ||
            al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("def-"))) &&
        (xac_proper_list_len_loop(f, 0) >= 4) &&
        al_truthy(&(xac_def_header_p(head(tail(f)))))) {
        let after = tail(tail(tail(f)));
        let res_tp = xac_hdr_result_tparam_p(head(tail(f)));
        if (pairp(after) && al_truthy(&(xac_arrow_sym_p(head(after))))) {
            if (xac_proper_list_len_loop(after, 0) >= 3) {
                let rawret = head(tail(after));
                if al_truthy(&(xac_ret_has_refinement_p(rawret, tmap, res_tp))) {
                    true
                } else {
                    xac_split_contracts_has_ens_p(xac_skip_cap_spec(tail(tail(after))), None)
                }
            } else {
                None
            }
        } else {
            xac_split_contracts_has_ens_p(xac_skip_cap_spec(after), None)
        }
    } else {
        None
    }
}

/// Check whether a function definition declares an ensures contract using no extra user type map.
pub fn xac_defun_has_ensures_p(f: Val) -> bool {
    xac_defun_has_ensures_with(f, HashMap::new())
}

/// Test whether a top-level form is a Wave-T9C `(impl (Trait Type) (def m ...) ...)` declaration whose method
/// clauses hold ordinary def bodies the contract and spec scanners must still see.
pub fn xac_is_impl_form_p(f: Val) -> bool {
    (
        pairp(f) &&
        (
            symbolp(head(f)) &&
            ((string_downcase(head(f).to_string()) == "impl") && (pairp(tail(f)) && pairp(head(tail(f)))))
        )
    )
}

/// Test whether an impl declaration is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
/// whose first form is a constraint list (its head is itself a pair) rather than the `(Trait Type)` header.
pub fn xac_impl_constrained_p(f: Val) -> bool {
    (if al_truthy(&(xac_is_impl_form_p(f))) { pairp(head(head(tail(f)))) } else { None })
}

/// Method clauses of an impl declaration (its def forms), skipping a Wave-T11 leading constraint list, or nil
/// for any other form.
pub fn xac_impl_clauses(f: Val) -> Val {
    if (!al_truthy(&(xac_is_impl_form_p(f)))) {
        None
    } else if al_truthy(&(xac_impl_constrained_p(f))) {
        if pairp(tail(tail(f))) {
            tail(tail(tail(f)))
        } else {
            None
        }
    } else {
        tail(tail(f))
    }
}

/// Test whether a form introduces a trait default method: the `def` and `defun` heads a `(trait ...)` body may
/// use. The private `def-` and `defun-local` heads are not among them (`xa-tr-trait-def-head-p` in
/// `src/xa_comp_traits.aln` is the compiler's own answer), so a trait entry written with one is never scanned
/// here as a default method the compiler then rejects.
pub fn xac_def_clause_p(m: Val) -> bool {
    if pairp(m) {
        if symbolp(head(m)) {
            {
                let h = string_downcase(head(m).to_string());
                ((h == "def") || (h == "defun"))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
pub fn xac_super_kw_p(x: Val) -> bool {
    (symbolp(x) && ((!x.is_none()) && (string_downcase(x.to_string()) == ":super")))
}

/// Test whether a top-level form is a `(trait (Ord a) ...)` declaration, whose Wave-T11 body may carry default
/// `(def ...)` methods the contract and spec scanners must still see.
pub fn xac_is_trait_form_p(f: Val) -> bool {
    (
        pairp(f) &&
        (symbolp(head(f)) && ((string_downcase(head(f).to_string()) == "trait") && pairp(tail(f))))
    )
}

/// Collect the default `(def ...)` methods of a trait body, skipping bare method signatures and every
/// `:super <spec>` pair.
pub fn xac_trait_defs_loop(ms: Val, acc: Val) -> Val {
    if (!pairp(ms)) {
        reverse(acc)
    } else if al_truthy(&(xac_super_kw_p(head(ms)))) {
        xac_trait_defs_loop((if pairp(tail(ms)) { tail(tail(ms)) } else { None }), acc)
    } else if al_truthy(&(xac_def_clause_p(head(ms)))) {
        xac_trait_defs_loop(tail(ms), cons(head(ms), acc))
    } else {
        xac_trait_defs_loop(tail(ms), acc)
    }
}

/// Default method clauses of a trait declaration, or nil for any other form.
pub fn xac_trait_clauses(f: Val) -> Val {
    if al_truthy(&(xac_is_trait_form_p(f))) {
        xac_trait_defs_loop(tail(tail(f)), None)
    } else {
        None
    }
}

/// Count functions with ensures/refinement contracts across top-level and module forms to guard against silent proof skipping.
pub fn xac_count_contracts_loop(forms: Vec<Val>, acc: i64, cur_mod: Val, base_tmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> i64 {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            pairp(tail(tail(f)))) {
            let mname = string_downcase(head(tail(f)).to_string());
            let mt = mtyps.get(mname);
            let mod_t = if mt.is_none() {
                base_tmap
            } else {
                xac_bind_imported_tkeys(map_keys(mt), mname, None, true, base_tmap)
            };
            let sub_cnt = xac_count_contracts_loop(tail(tail(f)), 0, mname, mod_t, mod_t, mexps, mtyps);
            xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else if (pairp(f) && al_eq(head(f), sym("import"))) {
            let nt = xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps);
            xac_count_contracts_loop(rem, acc, cur_mod, base_tmap, nt, mexps, mtyps)
        } else if al_truthy(&(xac_is_impl_form_p(f))) {
            let sub_cnt = xac_count_contracts_loop(xac_impl_clauses(f), 0, cur_mod, base_tmap, tmap, mexps, mtyps);
            xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else if al_truthy(&(xac_is_trait_form_p(f))) {
            let sub_cnt = xac_count_contracts_loop(xac_trait_clauses(f), 0, cur_mod, base_tmap, tmap, mexps, mtyps);
            xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else {
            xac_count_contracts_loop(rem, (if al_truthy(&(xac_defun_has_ensures_with(f, tmap))) { (acc + 1) } else { acc }), cur_mod, base_tmap, tmap, mexps, mtyps)
        }
    }
}

/// Collect all declared struct/data/type-alias arities and per-module type sets across a parsed program.
pub fn xac_collect_mod_tdecls_state(forms: Vec<Val>, cur_mod: Val, tmap: XacStrIntMap, mtyps: XacModTypeMap) -> (XacStrIntMap, XacModTypeMap) {
    if forms.is_none() {
        cons(tmap, mtyps)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)
        } else {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") && pairp(tail(f)) && symbolp(head(tail(f)))) {
                let mname = string_downcase(head(tail(f)).to_string());
                let sub = xac_collect_mod_tdecls_state(tail(tail(f)), mname, tmap, mtyps);
                xac_collect_mod_tdecls_state(rem, cur_mod, head(sub), tail(sub))
            } else if (((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) &&
                pairp(tail(f))) {
                let nm = xac_type_hdr_name(head(tail(f)));
                if nm.is_none() {
                    xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)
                } else {
                    let ar = xac_tparam_cnt(head(tail(f)));
                    let t1 = if cur_mod.is_none() {
                        map_put(tmap, nm, ar)
                    } else {
                        map_put(tmap, concat(cur_mod, "/", nm), ar)
                    };
                    let mt1 = if cur_mod.is_none() {
                        mtyps
                    } else {
                        map_put(mtyps, cur_mod, map_put(al_map_get_or(mtyps, cur_mod, HashMap::new()), nm, true))
                    };
                    xac_collect_mod_tdecls_state(rem, cur_mod, t1, mt1)
                }
            } else {
                xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)
            }
        }
    }
}

/// Parse a source file and count its declared postcondition contracts for --verify completeness checking.
// !caps: !fs-ro
pub fn xac_count_contracts_file(path: String) -> XacResult<Val> {
    xac_let_ok_with(e(cons(None, concat("parse error in ", path, ": ", e))), forms(xac_parse_lisp(read_file(path)))(), {
        let st = xac_collect_mod_tdecls_state(forms, None, HashMap::new(), HashMap::new());
        let base_t = head(st);
        let mtyps = tail(st);
        cons(true, xac_count_contracts_loop(forms, 0, None, base_t, base_t, HashMap::new(), mtyps))
    })
}

/// Check whether any parameter binding in a function signature carries a refinement predicate.
pub fn xac_params_have_refinement_p(params: Val) -> bool {
    if (!pairp(params)) {
        None
    } else {
        let p = head(params);
        if (pairp(p) && (xac_proper_list_len_loop(p, 0) >= 3)) {
            true
        } else {
            xac_params_have_refinement_p(tail(params))
        }
    }
}

/// Scan leading contract clauses to check if any requires, ensures, or decreases specification is present.
pub fn xac_split_contracts_has_any_p(forms: Val, has_c: bool) -> bool {
    if (pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hd = string_downcase(head(head(forms)).to_string());
        if ((hd == "ensures") || (hd == "requires") || (hd == "decreases")) {
            xac_split_contracts_has_any_p(tail(forms), (if al_truthy(&(has_c)) { has_c } else { pairp(tail(head(forms))) }))
        } else {
            has_c
        }
    } else {
        has_c
    }
}

/// Determine whether a function definition (plain or polymorphic header) carries any parameter/return refinement or contract clause.
pub fn xac_defun_has_any_contract_with(f: Val, tmap: XacStrIntMap) -> bool {
    if (pairp(f) &&
        (al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("defun-local")) ||
            al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("def-"))) &&
        (xac_proper_list_len_loop(f, 0) >= 4) &&
        al_truthy(&(xac_def_header_p(head(tail(f)))))) {
        let params = nth(2, f);
        let after = tail(tail(tail(f)));
        let res_tp = xac_hdr_result_tparam_p(head(tail(f)));
        if al_truthy(&(xac_params_have_refinement_p(params))) {
            true
        } else if (pairp(after) && al_truthy(&(xac_arrow_sym_p(head(after))))) {
            if (xac_proper_list_len_loop(after, 0) >= 3) {
                let rawret = head(tail(after));
                if al_truthy(&(xac_ret_has_refinement_p(rawret, tmap, res_tp))) {
                    true
                } else {
                    xac_split_contracts_has_any_p(xac_skip_cap_spec(tail(tail(after))), None)
                }
            } else {
                None
            }
        } else {
            xac_split_contracts_has_any_p(xac_skip_cap_spec(after), None)
        }
    } else {
        None
    }
}

/// Test whether an AST form is a proof law declaration (law, bidi-law, or verify-theorem).
pub fn xac_is_law_form_p(f: Val) -> bool {
    (
        pairp(f) &&
        (
            symbolp(head(f)) &&
            (
                al_eq(head(f), sym("law")) ||
                (al_eq(head(f), sym("bidi-law")) || al_eq(head(f), sym("verify-theorem")))
            )
        )
    )
}

/// Validate that a law declaration's bound variable list consists of distinct non-boolean symbols.
pub fn xac_law_binders_valid_p(vars: Val, seen: XacSymSet) -> bool {
    if vars.is_none() {
        true
    } else {
        if pairp(vars) {
            {
                let v = head(vars);
                if symbolp(v) {
                    if (!v.is_none()) {
                        if (!(al_eq(v, true))) {
                            if (!seen.contains_key(v)) {
                                xac_law_binders_valid_p(tail(vars), map_put(seen, v, true))
                            } else {
                                None
                            }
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

/// Validate the 5-element shape, name, and distinct binder list of a law/bidi-law/verify-theorem form.
pub fn xac_law_form_valid_p(f: Val) -> bool {
    if (xac_proper_list_len_loop(f, 0) == 5) {
        if symbolp(head(tail(f))) {
            if (!head(tail(f)).is_none()) {
                if (!(al_eq(head(tail(f)), true))) {
                    xac_law_binders_valid_p(nth(2, f), HashMap::new())
                } else {
                    None
                }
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

/// Only verification treats top-level laws as proof declarations. Keep the
/// original source for the extractor, optimizer and source fingerprint.
pub fn xac_verify_project_forms(forms: Vec<Val>, acc: Vec<Val>, laws: i64, seen: XacSymSet) -> XacResult<Val> {
    if forms.is_none() {
        cons(true, cons(reverse(acc), laws))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if al_truthy(&(xac_is_law_form_p(f))) {
            if (!al_truthy(&(xac_law_form_valid_p(f)))) {
                cons(
                    None,
                    concat("Malformed ", head(f).to_string(), ": expected (name (vars...) lhs rhs) with valid, distinct variables")
                )
            } else if seen.contains_key(head(tail(f))) {
                cons(None, concat("Duplicate law name '", head(tail(f)).to_string(), "'"))
            } else {
                xac_verify_project_forms(rem, acc, al_wrap((laws + 1)), map_put(seen, head(tail(f)), true))
            }
        } else if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            (xac_proper_list_len_loop(f, 0) >= 2) &&
            symbolp(head(tail(f)))) {
            xac_let_ok((projected(xac_verify_project_forms(tail(tail(f)), None, 0, HashMap::new())))(), xac_verify_project_forms(rem, cons(cons(head(f), cons(head(tail(f)), head(projected))), acc), al_wrap((laws + tail(projected))), seen))
        } else {
            xac_verify_project_forms(rem, cons(f, acc), laws, seen)
        }
    }
}

/// Lowercased base name of a symbol after its last '/' module qualifier.
pub fn xac_sym_base_name(s: Val) -> String {
    let low = string_downcase(s.to_string());
    let i = xac_last_slash_idx(low, 0, -1);
    if (i < 0) {
        low
    } else {
        (&low[al_wrap((i + 1))..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Push every element of a vector literal onto an explicit scan stack.
pub fn xac_push_vec_elems(v: Val, i: i64, stk: Vec<Val>) -> Vec<Val> {
    if (i < 0) {
        stk
    } else {
        xac_push_vec_elems(v, al_wrap((i - 1)), cons(al_at(v, i), stk))
    }
}

/// Add the base name of every symbol occurring in a form (quoted data included, conservatively) to a set.
pub fn xac_prune_scan_syms(stk: Vec<Val>, acc: XacStrSet) -> XacStrSet {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xac_prune_scan_syms(rem, map_put(acc, xac_sym_base_name(e), true))
        } else if pairp(e) {
            xac_prune_scan_syms(cons(head(e), cons(tail(e), rem)), acc)
        } else if vecp(e) {
            xac_prune_scan_syms(xac_push_vec_elems(e, al_wrap((e.len() - 1)), rem), acc)
        } else {
            xac_prune_scan_syms(rem, acc)
        }
    }
}

/// Base name of a def/def-/defun/defun-local form's (plain or polymorphic) header, or nil for other forms.
pub fn xac_prune_def_name(f: Val) -> Val {
    if (pairp(f) &&
        (al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("def-")) ||
            al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("defun-local"))) &&
        (xac_proper_list_len_loop(f, 0) >= 4)) {
        let hdr = head(tail(f));
        if symbolp(hdr) {
            xac_sym_base_name(hdr)
        } else if (pairp(hdr) && symbolp(head(hdr))) {
            xac_sym_base_name(head(hdr))
        } else {
            None
        }
    } else {
        None
    }
}

/// Conservative test: could a def carry any contract (parameter refinement, return refinement, or a
/// requires/ensures/decreases clause)? Such defs are never pruned. The return check deliberately consults no user
/// type map: the compiler's splitter treats a `(type ...)` alias head, or a type its scope cannot see, as a
/// refinement head, so only builtin heads like `(? (list i64))` or `(tuple ...)` are ever judged contract-free.
pub fn xac_prune_maybe_contract_p(f: Val) -> bool {
    let after = tail(tail(tail(f)));
    let res_tp = xac_hdr_result_tparam_p(head(tail(f)));
    al_or(
        xac_params_have_refinement_p(nth(2, f)),
        || al_or(
            if pairp(after) {
                if al_truthy(&(xac_arrow_sym_p(head(after)))) {
                    if pairp(tail(after)) {
                        xac_ret_has_refinement_p(head(tail(after)), HashMap::new(), res_tp)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            },
            || xac_split_contracts_has_any_p(xac_skip_cap_spec(if (pairp(after) && al_truthy(&(xac_arrow_sym_p(head(after)))) && pairp(tail(after))) {
                tail(tail(after))
            } else {
                after
            }), None)
        )
    )
}

/// Is a module-body form a prunable candidate (a contract-free def)?
pub fn xac_prune_candidate_p(f: Val) -> bool {
    ((!xac_prune_def_name(f).is_none()) && (!al_truthy(&(xac_prune_maybe_contract_p(f)))))
}

/// Split top-level forms into (candidates . roots): candidates are contract-free defs directly inside
/// (module ...) forms; roots are every other form (module export lists excluded).
pub fn xac_prune_split_loop(forms: Vec<Val>, cands: Vec<Val>, roots: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    if forms.is_none() {
        cons(cands, roots)
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f))) {
            let sub = xac_prune_split_body(tail(tail(f)), cands, roots);
            xac_prune_split_loop(tail(forms), head(sub), tail(sub))
        } else {
            xac_prune_split_loop(tail(forms), cands, cons(f, roots))
        }
    }
}

/// Classify the forms of one module body for xac-prune-split-loop.
pub fn xac_prune_split_body(body: Val, cands: Vec<Val>, roots: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    if (!pairp(body)) {
        cons(cands, roots)
    } else if al_truthy(&(xac_prune_candidate_p(head(body)))) {
        xac_prune_split_body(tail(body), cons(head(body), cands), roots)
    } else if (pairp(head(body)) && al_eq(head(head(body)), sym("export"))) {
        xac_prune_split_body(tail(body), cands, roots)
    } else {
        xac_prune_split_body(tail(body), cands, cons(head(body), roots))
    }
}

/// One pass of the reachability fixpoint over indexed candidates: keep (and scan) every candidate whose base
/// name is referenced. Returns (changed kept-ids names).
pub fn xac_prune_pass(cands: Vec<Val>, idx: i64, kept_ids: HashMap<i64, bool>, names: XacStrSet, changed: bool) -> Vec<Val> {
    if cands.is_none() {
        vec![changed, kept_ids, names]
    } else {
        let f = head(cands);
        let nm = xac_prune_def_name(f);
        if (kept_ids.contains_key(idx) || (!names.contains_key(nm))) {
            xac_prune_pass(tail(cands), al_wrap((idx + 1)), kept_ids, names, changed)
        } else {
            xac_prune_pass(tail(cands), al_wrap((idx + 1)), map_put(kept_ids, idx, true), xac_prune_scan_syms(vec![f], names), true)
        }
    }
}

/// Iterate xac-prune-pass to a fixpoint; returns the final referenced-name set (kept candidates are exactly
/// those whose base name it contains).
pub fn xac_prune_fix(cands: Vec<Val>, kept_ids: HashMap<i64, bool>, names: XacStrSet) -> XacStrSet {
    let r = xac_prune_pass(cands, 0, kept_ids, names, None);
    if al_truthy(&(al_at(r, 0))) {
        xac_prune_fix(cands, al_at(r, 1), al_at(r, 2))
    } else {
        al_at(r, 2)
    }
}

/// Base names of all candidates (kept or not) for export-list filtering.
pub fn xac_prune_cand_names(cands: Vec<Val>, acc: XacStrSet) -> XacStrSet {
    if cands.is_none() {
        acc
    } else {
        xac_prune_cand_names(tail(cands), map_put(acc, xac_prune_def_name(head(cands)), true))
    }
}

/// Drop exported names that only refer to pruned defs.
pub fn xac_prune_export_syms(xs: Val, dropped: XacStrSet, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(xs)) {
        reverse(acc)
    } else if (symbolp(head(xs)) && dropped.contains_key(xac_sym_base_name(head(xs)))) {
        xac_prune_export_syms(tail(xs), dropped, acc)
    } else {
        xac_prune_export_syms(tail(xs), dropped, cons(head(xs), acc))
    }
}

/// Rewrite one module body, dropping pruned candidate defs and their export entries.
pub fn xac_prune_body(body: Val, kept: XacStrSet, dropped: XacStrSet, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(body)) {
        reverse(acc)
    } else if (al_truthy(&(xac_prune_candidate_p(head(body)))) &&
        (!kept.contains_key(xac_prune_def_name(head(body))))) {
        xac_prune_body(tail(body), kept, dropped, acc)
    } else if (pairp(head(body)) && al_eq(head(head(body)), sym("export"))) {
        xac_prune_body(tail(body), kept, dropped, cons(cons(sym("export"), xac_prune_export_syms(tail(head(body)), dropped, None)), acc))
    } else {
        xac_prune_body(tail(body), kept, dropped, cons(head(body), acc))
    }
}

/// Rewrite top-level forms with every module body pruned.
pub fn xac_prune_forms_loop(forms: Vec<Val>, kept: XacStrSet, dropped: XacStrSet, acc: Vec<Val>) -> Vec<Val> {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xac_prune_forms_loop(tail(forms), kept, dropped, cons(
            if (pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f))) {
                cons(sym("module"), cons(head(tail(f)), xac_prune_body(tail(tail(f)), kept, dropped, None)))
            } else {
                f
            },
            acc
        ))
    }
}

/// Names of pruned (unreachable) candidates that no kept candidate shares a base name with.
pub fn xac_prune_dropped(names: Vec<String>, kept: XacStrSet, acc: XacStrSet) -> XacStrSet {
    if names.is_none() {
        acc
    } else if kept.contains_key(head(names)) {
        xac_prune_dropped(tail(names), kept, acc)
    } else {
        xac_prune_dropped(tail(names), kept, map_put(acc, head(names), true))
    }
}

/// Prune a parsed program: returns (cons pruned-forms dropped-count).
pub fn xac_prune_verify_forms(forms: Vec<Val>) -> (Vec<Val>, i64) {
    let sp = xac_prune_split_loop(forms, None, None);
    let cands = head(sp);
    let names0 = xac_prune_scan_syms(tail(sp), HashMap::new());
    let kept = xac_prune_fix(cands, HashMap::new(), names0);
    let dropped = xac_prune_dropped(map_keys(xac_prune_cand_names(cands, HashMap::new())), kept, HashMap::new());
    if map_keys(dropped).is_none() {
        cons(forms, 0)
    } else {
        cons(xac_prune_forms_loop(forms, kept, dropped, None), map_keys(dropped).len())
    }
}

/// Write the pruned extractor input next to `src` (or return `src` unchanged when nothing is pruned),
/// failing closed unless the pruned program round-trips through the reader.
// !caps: !fs
pub fn xac_prune_verify_file(src: String, dir: String, tag: String) -> XacResult<Val> {
    xac_let_ok_with(e(cons(None, concat("parse error in ", src, ": ", e))), forms(xac_parse_lisp(read_file(src)))(), {
        let pr = xac_prune_verify_forms(forms);
        if (tail(pr) == 0) {
            cons(true, src)
        } else {
            let text = format_program(head(pr));
            let dest = xac_path_join(dir, concat(tag, "_pruned.aln"));
            xac_let_ok(roundtrip(xac_parse_lisp(text))(), if (roundtrip == head(pr)) {
                {
                    write_file(dest, text);
                    cons(true, dest)
                }
            } else {
                cons(None, "pruned verification source changed a kept form")
            })
        }
    })
}

/// Strip top-level proof law declarations into a verified round-trippable runtime source file for pure compilation.
// !caps: !fs
pub fn xac_verify_runtime_source(source: String, dir: String) -> XacResult<Val> {
    xac_let_ok_with(e(cons(None, concat("parse error in ", source, ": ", e))), forms(xac_parse_lisp(read_file(source)))(), xac_let_ok((projected(xac_verify_project_forms(forms, None, 0, HashMap::new())))(), {
        let laws = tail(projected);
        if (laws == 0) {
            cons(true, cons(source, laws))
        } else {
            let runtime_src = xac_path_join(dir, "runtime.aln");
            let runtime_forms = head(projected);
            let runtime_text = format_program(runtime_forms);
            xac_let_ok(roundtrip(xac_parse_lisp(runtime_text))(), if (roundtrip == runtime_forms) {
                {
                    write_file(runtime_src, runtime_text);
                    cons(true, cons(runtime_src, laws))
                }
            } else {
                cons(None, "runtime source projection changed an executable form")
            })
        }
    }))
}

/// Count functions with any contract/refinement and top-level law declarations across a parsed program.
pub fn xac_count_native_loop(forms: Vec<Val>, s_acc: i64, l_acc: i64, cur_mod: Val, base_tmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> (i64, i64) {
    if forms.is_none() {
        cons(s_acc, l_acc)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            al_eq(head(f), sym("module")) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            pairp(tail(tail(f)))) {
            let mname = string_downcase(head(tail(f)).to_string());
            let mt = mtyps.get(mname);
            let mod_t0 = if mt.is_none() {
                base_tmap
            } else {
                xac_bind_imported_tkeys(map_keys(mt), mname, None, true, base_tmap)
            };
            let mod_t = xac_resolve_imp_tmap_loop(tail(tail(f)), mname, mod_t0, mexps, mtyps);
            let sub = xac_count_native_loop(tail(tail(f)), 0, 0, mname, mod_t, mod_t, mexps, mtyps);
            xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else if (pairp(f) && al_eq(head(f), sym("import"))) {
            let nt = xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps);
            xac_count_native_loop(rem, s_acc, l_acc, cur_mod, base_tmap, nt, mexps, mtyps)
        } else if al_truthy(&(xac_is_law_form_p(f))) {
            xac_count_native_loop(rem, s_acc, (l_acc + 1), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else if al_truthy(&(xac_is_impl_form_p(f))) {
            let sub = xac_count_native_loop(xac_impl_clauses(f), 0, 0, cur_mod, base_tmap, tmap, mexps, mtyps);
            xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else if al_truthy(&(xac_is_trait_form_p(f))) {
            let sub = xac_count_native_loop(xac_trait_clauses(f), 0, 0, cur_mod, base_tmap, tmap, mexps, mtyps);
            xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        } else {
            xac_count_native_loop(rem, (if al_truthy(&(xac_defun_has_any_contract_with(f, tmap))) { (s_acc + 1) } else { s_acc }), l_acc, cur_mod, base_tmap, tmap, mexps, mtyps)
        }
    }
}

/// Parse a source file and count declared specs and laws for --verify-native completeness checks.
// !caps: !fs-ro
pub fn xac_count_native_specs_and_laws_file(path: String) -> XacResult<Val> {
    xac_let_ok_with(e(cons(None, concat("parse error in ", path, ": ", e))), forms(xac_parse_lisp(read_file(path)))(), {
        let st = xac_collect_mod_tdecls_state(forms, None, HashMap::new(), HashMap::new());
        let base_t = head(st);
        let mtyps = tail(st);
        let top_t = xac_resolve_imp_tmap_loop(forms, None, base_t, HashMap::new(), mtyps);
        cons(true, xac_count_native_loop(forms, 0, 0, None, base_t, top_t, HashMap::new(), mtyps))
    })
}

/// Advance past consecutive ASCII decimal digits starting at index i.
pub fn xac_scan_digits_end(s: String, i: i64, n: i64) -> i64 {
    if ((i < n) && (al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xac_scan_digits_end(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Find the first whitespace-delimited key=<uint> metric in tool output.
pub fn xac_extract_stat_uint_loop(text: String, key: String, klen: i64, start: i64) -> Val {
    let hit = xac_str_find_from(text, key, start);
    if (hit < 0) {
        None
    } else {
        let ok_bnd = (if (hit == 0) { true } else { xac_ws_byte_p(al_at(text, al_wrap((hit - 1)))) });
        let dstart = al_wrap((hit + klen));
        if al_truthy(&(ok_bnd)) {
            let dend = xac_scan_digits_end(text, dstart, text.len());
            let num_s = (&text[dstart..dend] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((dend > dstart) && ((dend == text.len()) || al_truthy(&(xac_ws_byte_p(al_at(text, dend)))))) {
                xac_parse_uint(num_s)
            } else {
                xac_extract_stat_uint_loop(text, key, klen, dstart)
            }
        } else {
            xac_extract_stat_uint_loop(text, key, klen, dstart)
        }
    }
}

/// Extract the first unsigned integer metric matching key from verifier or optimizer stats output.
pub fn xac_extract_stat_uint(text: String, key: String) -> Val {
    xac_extract_stat_uint_loop(text, key, key.len(), 0)
}

/// Scan tool output for the last whitespace-delimited key=<uint> metric to resist forged earlier lines.
pub fn xac_extract_stat_uint_last_loop(text: String, key: String, klen: i64, start: i64, last_v: Val) -> Val {
    let hit = xac_str_find_from(text, key, start);
    if (hit < 0) {
        last_v
    } else {
        let ok_bnd = (if (hit == 0) { true } else { xac_ws_byte_p(al_at(text, al_wrap((hit - 1)))) });
        let dstart = al_wrap((hit + klen));
        if al_truthy(&(ok_bnd)) {
            let dend = xac_scan_digits_end(text, dstart, text.len());
            let num_s = (&text[dstart..dend] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let v = if ((dend > dstart) && ((dend == text.len()) || al_truthy(&(xac_ws_byte_p(al_at(text, dend)))))) {
                xac_parse_uint(num_s)
            } else {
                None
            };
            xac_extract_stat_uint_last_loop(text, key, klen, (if v.is_none() { dstart } else { dend }), (if v.is_none() { last_v } else { v }))
        } else {
            xac_extract_stat_uint_last_loop(text, key, klen, dstart, last_v)
        }
    }
}

/// Extract the final unsigned integer metric matching key from verifier or optimizer stats output.
pub fn xac_extract_stat_uint_last(text: String, key: String) -> Val {
    xac_extract_stat_uint_last_loop(text, key, key.len(), 0, None)
}

/// Return the first existing regular file path from a candidate list.
// !caps: (!fs-ro !try)
pub fn xac_probe_regular(paths: XacStrList) -> Val {
    if paths.is_none() {
        None
    } else if al_truthy(&(xac_regular_file_p(head(paths)))) {
        head(paths)
    } else {
        xac_probe_regular(tail(paths))
    }
}

/// Locate bench/verify/alien_opt_rules.lean relative to the running binary for --verify --opt certification.
// !caps: (!fs-ro !exec !try)
pub fn xac_resolve_opt_rules_lean(self_dir: String) -> Val {
    let d = xac_real_self_dir(self_dir);
    if al_truthy(&(xac_abs_path_p(d))) {
        xac_probe_regular(vec![
            xac_path_join(d, "../bench/verify/alien_opt_rules.lean"),
            xac_path_join(d, "bench/verify/alien_opt_rules.lean")
        ])
    } else {
        None
    }
}

/// Check whether a list of strings contains an exact match for needle.
pub fn xac_str_list_contains_p(xs: XacStrList, needle: String) -> bool {
    xac_list_contains_p(xs, needle)
}

/// Check whether string s ends with suffix suf.
pub fn xac_str_ends_with_p(s: String, suf: String) -> bool {
    let slen = s.len();
    let suflen = suf.len();
    (
        (slen >= suflen) &&
        ((&s[al_wrap((slen - suflen))..slen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == suf)
    )
}

/// Check whether string s starts with prefix pfx.
pub fn xac_str_starts_with_p(s: String, pfx: String) -> bool {
    let slen = s.len();
    let plen = pfx.len();
    (
        (slen >= plen) &&
        ((&s[0..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
    )
}

/// Tail-recursively count elements of a list matching a pure predicate.
pub fn xac_list_count_p<A>(xs: Vec<A>, pred: impl Fn(A) -> bool, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        xac_list_count_p(tail(xs), pred, (if al_truthy(&(pred(head(xs)))) { (acc + 1) } else { acc }))
    }
}

/// Count optimizer soundness theorems matching the opt_*_sound naming convention.
pub fn xac_count_opt_sound_thms(thm_names: XacStrList, acc: i64) -> i64 {
    xac_list_count_p(thm_names, (|nm| {
        if al_truthy(&(xac_str_starts_with_p(nm, "opt_"))) {
            xac_str_ends_with_p(nm, "_sound")
        } else {
            None
        }
    }), acc)
}

/// Run alien-opt with --emit-lean-proof for --verify --opt, asserting rewritten == verified and disallowing --opt-laws.
// !caps: (!io !fs !exec !try)
pub fn xac_run_opt_for_verify(opts: XacOpts, self_dir: String, src_path: String) -> XacResult<Val> {
    if (!opts.get("opt-laws").is_none()) {
        cons(
            None,
            "--verify --opt does not allow --opt-laws (custom uncertified rewrite laws cannot be kernel-certified)"
        )
    } else {
        xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))), {
            let tmp_opt = xac_path_join(tmp_dir, "opt.aln");
            let tmp_cert = xac_path_join(tmp_dir, "opt_cert.lean");
            let want_stats = opts.get("opt-stats");
            let cmd = vec![opt_bin, "--file", src_path, "--out", tmp_opt, "--emit-lean-proof", tmp_cert, "--stats"];
            let ex = sys_exec(cmd, "");
            let rc = nth(0, ex);
            let out = nth(1, ex);
            let err = nth(2, ex);
            if ((!(rc == 0)) ||
                (!al_truthy(&(xac_regular_file_p(tmp_opt)))) ||
                (!al_truthy(&(xac_regular_file_p(tmp_cert))))) {
                xac_rm_temp_dir(tmp_dir);
                if opts.get("json").is_none() {
                    xac_forward_io(out, err);
                }
                cons(
                    None,
                    if al_truthy(&(opts.get("json"))) {
                        xac_pick_err_msg(out, err, "alien-opt proof-carrying optimization failed")
                    } else {
                        "alien-opt proof-carrying optimization failed"
                    }
                )
            } else {
                let combined = concat(out, "\n", err);
                let rw = xac_extract_stat_uint(combined, "rewritten=");
                let vf = xac_extract_stat_uint(combined, "verified=");
                if (rw.is_none() || vf.is_none() || (!(rw == vf))) {
                    xac_safe_unlink(tmp_opt);
                    xac_safe_unlink(tmp_cert);
                    xac_rm_temp_dir(tmp_dir);
                    cons(
                        None,
                        concat("alien-opt rewrite verification failed (rewritten=", (if rw.is_none() { "missing" } else { rw.to_string() }), ", verified=", (if vf.is_none() { "missing" } else { vf.to_string() }), ")")
                    )
                } else {
                    if (al_truthy(&(want_stats)) && opts.get("json").is_none()) {
                        xac_write_stdout(out);
                        xac_write_stderr(err);
                    }
                    cons(true, vec![cons(tmp_dir, tmp_opt), rw])
                }
            }
        })
    }
}

/// Lex Lean 4 source (handling comments, raw/interpolated strings, and guillemets) to collect public theorems, namespace, and forbidden tokens.
pub fn xac_lean_scan_loop(s: String, i: i64, n: i64, thm: i64, thm_names: XacStrList, forb: XacStrList, mod_name: String, expect: i64, istk: Vec<i64>) -> Vec<Val> {
    if (i >= n) {
        vec![
            thm,
            reverse(thm_names),
            reverse(forb),
            (if (mod_name.len() == 0) { "AlienExtracted" } else { mod_name })
        ]
    } else {
        let c = al_at(s, i);
        if ((c == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 45)) {
            xac_lean_scan_loop(s, xac_lean_skip_line_comment(s, al_wrap((i + 2)), n), n, thm, thm_names, forb, mod_name, expect, istk)
        } else if ((c == 47) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 45)) {
            xac_lean_scan_loop(s, xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, 1), n, thm, thm_names, forb, mod_name, expect, istk)
        } else if ((c == 194) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 171)) {
            xac_lean_scan_loop(s, al_wrap((i + 2)), n, thm, thm_names, forb, mod_name, expect, istk)
        } else if ((c == 194) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 187)) {
            xac_lean_scan_loop(s, al_wrap((i + 2)), n, thm, thm_names, forb, mod_name, 0, istk)
        } else if ((c == 123) && (!istk.is_none())) {
            xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, cons(al_wrap((head(istk) + 1)), tail(istk)))
        } else if ((c == 125) && (!istk.is_none())) {
            if (head(istk) == 0) {
                let ir = xac_lean_skip_interp_str(s, al_wrap((i + 1)), n);
                if al_truthy(&(head(ir))) {
                    xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, istk)
                } else {
                    xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, tail(istk))
                }
            } else {
                xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, cons(al_wrap((head(istk) - 1)), tail(istk)))
            }
        } else if ((c == 33) &&
            (al_wrap((i + 1)) < n) &&
            (al_at(s, al_wrap((i + 1))) == 34) &&
            (i > 0) &&
            al_truthy(&(xac_lean_ident_char_p(al_at(s, al_wrap((i - 1))))))) {
            let ir = xac_lean_skip_interp_str(s, al_wrap((i + 2)), n);
            if al_truthy(&(head(ir))) {
                xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, cons(0, istk))
            } else {
                xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, istk)
            }
        } else if ((c == 114) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 35)) {
            let hr = xac_lean_count_hashes(s, al_wrap((i + 1)), n, 0);
            let hashes = head(hr);
            let qpos = tail(hr);
            if ((hashes > 0) && (qpos < n) && (al_at(s, qpos) == 34)) {
                xac_lean_scan_loop(s, xac_lean_skip_raw_str(s, al_wrap((qpos + 1)), n, hashes), n, thm, thm_names, forb, mod_name, 0, istk)
            } else {
                let end = xac_lean_scan_ident_end(s, al_wrap((i + 1)), n);
                let tok = (&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let nforb = (if al_truthy(&(xac_lean_forbidden_tok_p(tok))) { cons(tok, forb) } else { forb });
                if (expect == 1) {
                    xac_lean_scan_loop(s, end, n, (thm + 1), cons(tok, thm_names), nforb, mod_name, 0, istk)
                } else if (expect == 2) {
                    let mn = (if (mod_name.len() == 0) { tok } else { mod_name });
                    xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mn, 0, istk)
                } else {
                    xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 0, istk)
                }
            }
        } else if (c == 34) {
            xac_lean_scan_loop(s, xac_lean_skip_str(s, al_wrap((i + 1)), n), n, thm, thm_names, forb, mod_name, 0, istk)
        } else if (c == 39) {
            xac_lean_scan_loop(s, xac_lean_skip_char(s, al_wrap((i + 1)), n), n, thm, thm_names, forb, mod_name, 0, istk)
        } else if al_truthy(&(xac_lean_ident_start_p(c))) {
            let end = xac_lean_scan_ident_end(s, al_wrap((i + 1)), n);
            let tok = (&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let nforb = (if al_truthy(&(xac_lean_forbidden_tok_p(tok))) { cons(tok, forb) } else { forb });
            if (expect == 1) {
                xac_lean_scan_loop(s, end, n, (thm + 1), cons(tok, thm_names), nforb, mod_name, 0, istk)
            } else if (expect == 2) {
                let mn = (if (mod_name.len() == 0) { tok } else { mod_name });
                xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mn, 0, istk)
            } else if (tok == "private") {
                xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 3, istk)
            } else if (tok == "theorem") {
                xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, (if (expect == 3) { 0 } else { 1 }), istk)
            } else if (tok == "namespace") {
                xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 2, istk)
            } else {
                xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 0, istk)
            }
        } else if al_truthy(&(xac_ws_byte_p(c))) {
            xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, expect, istk)
        } else {
            xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, istk)
        }
    }
}

/// A `<fn>_spec` theorem name: the extracted proof of a declared user contract. Such a theorem is never a
/// synthetic helper, whatever namespace its function lives in.
pub fn xac_spec_suffix_p(tname: String) -> bool {
    (if (tname.len() >= 6) { xac_str_ends_with_p(tname, "_spec") } else { None })
}

/// Identify built-in extracted Lean 4 prelude helper theorems, and the synthetic Wave-T9C `__xat_*`
/// monomorphized trait helpers, excluded from user theorem counts. A `*_spec` theorem is excluded from that
/// exclusion: `__xat_impl_<trait>_<ty>_<method>_spec` proves a contract the user declared on a trait impl
/// method, so dropping it would let the proof-count gate pass a program whose contract was never proved.
pub fn xac_prelude_thm_p(tname: String) -> bool {
    if (tname == "aTruth_aBool") {
        true
    } else {
        if (tname == "aTruth_if_true_nil") {
            true
        } else {
            al_or(
                xac_str_starts_with_p(tname, "__xal_vlen_"),
                || al_or(
                    if al_truthy(&(xac_str_starts_with_p(tname, "__xat_"))) {
                        (!al_truthy(&(xac_spec_suffix_p(tname))))
                    } else {
                        None
                    },
                    || (
                        (tname == "aMapGetList_remove_ne") ||
                        (
                            (tname == "aMapGetOrList_remove_ne") ||
                            (
                                (tname == "aMapAnyDataTagCmp_sym") ||
                                (
                                    (tname == "aMapAnyDataTagCmp_str") ||
                                    (
                                        (tname == "aMapAnyDataTagCmp_nil") ||
                                        (
                                            (tname == "aMapHasList_put_eq") ||
                                            (
                                                (tname == "aMapHasList_put_ne") ||
                                                (
                                                    (tname == "aMapHasList_remove_eq") ||
                                                    (
                                                        (tname == "aMapHasList_remove_ne") ||
                                                        (
                                                            (tname == "aI64VecLenTyped_set") ||
                                                            (
                                                                (tname == "aI32VecLenTyped_set") ||
                                                                (
                                                                    (tname == "aU8VecLenTyped_set") ||
                                                                    ((tname == "aF32VecLenTyped_set") || (tname == "aF32VecLenTyped_scale"))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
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

/// Identify non-prelude extracted Lean 4 contract specification theorems ending in '_spec'.
pub fn xac_spec_thm_p(tname: String) -> bool {
    if al_truthy(&(xac_spec_suffix_p(tname))) {
        (!al_truthy(&(xac_prelude_thm_p(tname))))
    } else {
        None
    }
}

/// Count extracted user *_spec contract theorems in a scanned Lean 4 file.
pub fn xac_count_spec_thms(thm_names: XacStrList, acc: i64) -> i64 {
    xac_list_count_p(thm_names, xac_spec_thm_p, acc)
}

/// Count non-prelude theorems in a scanned Lean 4 file.
pub fn xac_count_user_thms(thm_names: XacStrList, acc: i64) -> i64 {
    xac_list_count_p(thm_names, (|nm| {
        (!al_truthy(&(xac_prelude_thm_p(nm))))
    }), acc)
}

/// Count extracted law_* theorems in a scanned Lean 4 file.
pub fn xac_count_law_thms(thm_names: XacStrList, acc: i64) -> i64 {
    xac_list_count_p(thm_names, (|nm| {
        xac_str_starts_with_p(nm, "law_")
    }), acc)
}

/// Count theorems that are contract specs or laws, each ONCE (F4): a law named `foo-spec` (theorem `law_foo_spec`)
/// must not satisfy both counts and so mask a contract whose spec theorem the extractor dropped.
pub fn xac_count_spec_or_law_thms(thm_names: XacStrList, acc: i64) -> i64 {
    xac_list_count_p(thm_names, (|nm| {
        al_or(xac_spec_thm_p(nm), || xac_str_starts_with_p(nm, "law_"))
    }), acc)
}

/// Scan a Lean 4 source buffer inside a fresh arena and return theorem list, forbidden tokens, and namespace.
pub fn xac_lean_scan_tokens(s: Val) -> Vec<Val> {
    if s.is_none() {
        vec![0, None, None, "AlienExtracted"]
    } else {
        {
            // with-arena
            xac_lean_scan_loop(s, 0, s.len(), 0, None, None, "", 0, None)
        }
    }
}

/// Generate '#print axioms <mod>.<thm>' lines for every theorem to be checked by the Lean 4 kernel.
pub fn xac_build_print_axioms_loop(mod_name: String, thm_names: XacStrList, acc: XacStrList) -> String {
    if thm_names.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xac_build_print_axioms_loop(mod_name, tail(thm_names), cons(concat("#print axioms ", mod_name, ".", head(thm_names), "\n"), acc))
    }
}

/// Whitelist the three standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound).
pub fn xac_allowed_axiom_p(ax: String) -> bool {
    ((ax == "propext") || ((ax == "Classical.choice") || (ax == "Quot.sound")))
}

/// Advance past LF, CR, or CRLF at nl to the start index of the following line.
// local
fn xac_next_line_pos(s: String, nl: i64, n: i64) -> i64 {
    if (nl >= n) {
        n
    } else if ((al_at(s, nl) == 13) && (al_wrap((nl + 1)) < n) && (al_at(s, al_wrap((nl + 1))) == 10)) {
        al_wrap((nl + 2))
    } else {
        al_wrap((nl + 1))
    }
}

/// Verify every byte in a reported Lean theorem name is printable non-whitespace without brackets or double quotes.
// local
fn xac_axiom_thm_name_ok_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c <= 32) || (c == 127) || (c == 91) || (c == 93) || (c == 34)) {
            None
        } else {
            xac_axiom_thm_name_ok_loop(s, al_wrap((i + 1)), n)
        }
    }
}

/// Check whether a continuation line starts with horizontal whitespace and holds non-whitespace content.
// local
fn xac_axiom_cont_line_p(line: String) -> bool {
    (
        (line.len() > 0) &&
        (((al_at(line, 0) == 32) || (al_at(line, 0) == 9)) && (xac_trim(line).len() > 0))
    )
}

/// Join bounded indented continuation lines from the opening '[' tail through the closing ']', failing closed on malformed wraps.
// local
fn xac_collect_axiom_body(text: String, seg: String, pos: i64, n: i64, cont_rem: i64, tname: String, acc: XacStrList) -> XacResult<Val> {
    let nested_lb = xac_str_find_from(seg, "[", 0);
    let rb = xac_str_find_from(seg, "]", 0);
    if (nested_lb >= 0) {
        cons(None, concat("malformed Lean axiom report: nested '[' in ", tname))
    } else if (rb >= 0) {
        if (!(al_wrap((rb + 1)) == seg.len())) {
            cons(None, concat("malformed Lean axiom report: trailing text after ']' in ", tname))
        } else {
            let body = bytes_concat(reverse(cons((&seg[0..rb] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)));
            cons(true, cons(body, pos))
        }
    } else if (cont_rem <= 0) {
        cons(None, concat("malformed Lean axiom report: too many continuation lines in ", tname))
    } else if (pos >= n) {
        cons(None, concat("malformed Lean axiom report: unclosed '[' in ", tname))
    } else {
        let nl2 = xac_find_nl(text, pos, n);
        let cln = (&text[pos..nl2] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let nxt2 = xac_next_line_pos(text, nl2, n);
        if (!al_truthy(&(xac_axiom_cont_line_p(cln)))) {
            cons(None, concat("malformed Lean axiom report: unclosed '[' in ", tname))
        } else {
            xac_collect_axiom_body(text, cln, nxt2, n, al_wrap((cont_rem - 1)), tname, cons("\n", cons(seg, acc)))
        }
    }
}

/// Check whether a trimmed axiom token contains embedded ASCII whitespace (e.g. a missing comma).
// local
fn xac_has_ws_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if al_truthy(&(xac_ws_byte_p(al_at(s, i)))) {
        true
    } else {
        xac_has_ws_loop(s, al_wrap((i + 1)), n)
    }
}

/// Parse and validate a non-empty comma-separated Lean 4 axiom list against the allowed axiom whitelist.
pub fn xac_split_check_axioms_loop(s: String, i: i64, n: i64, acc_ok: bool) -> Val {
    if (i > n) {
        acc_ok
    } else {
        let comma = xac_str_find_from(s, ",", i);
        let end = (if (comma < 0) { n } else { comma });
        let item = xac_trim((&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let nxt = (if (comma < 0) { al_wrap((n + 1)) } else { al_wrap((comma + 1)) });
        if (item.len() == 0) {
            cons(None, "")
        } else if al_truthy(&(xac_has_ws_loop(item, 0, item.len()))) {
            cons(None, " ")
        } else if al_truthy(&(xac_allowed_axiom_p(item))) {
            xac_split_check_axioms_loop(s, nxt, n, true)
        } else {
            cons(None, item)
        }
    }
}

/// Extract the column-0 single-quoted theorem name ending at pos from a Lean 4 '#print axioms' output line.
pub fn xac_extract_quoted_thm(line: String, pos: i64) -> Val {
    if ((pos <= 1) || (pos >= line.len()) || (!(al_at(line, 0) == 39)) || (!(al_at(line, pos) == 39))) {
        None
    } else {
        let tname = (&line[1..pos] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if al_truthy(&(xac_axiom_thm_name_ok_loop(tname, 0, tname.len()))) {
            tname
        } else {
            None
        }
    }
}

/// Parse all '#print axioms' lines (including bounded multi-line wrapped lists) from Lean 4 output, rejecting malformed reports or forbidden axioms.
pub fn xac_scan_axiom_lines(text: String, i: i64, n: i64, reported: XacStrSet) -> XacResult<Val> {
    if (i >= n) {
        cons(true, reported)
    } else {
        let nl = xac_find_nl(text, i, n);
        let line = (&text[i..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let nxt = xac_next_line_pos(text, nl, n);
        let dep_pos = xac_str_find_from(line, "' depends on axioms: [", 0);
        let noax_pos = xac_str_find_from(line, "' does not depend on any axioms", 0);
        if (xac_trim(line).len() == 0) {
            xac_scan_axiom_lines(text, nxt, n, reported)
        } else if (dep_pos >= 0) {
            let tname = xac_extract_quoted_thm(line, dep_pos);
            if tname.is_none() {
                cons(None, concat("malformed Lean axiom report: ", line))
            } else {
                xac_let_ok((collected(xac_collect_axiom_body(text, (&line[al_wrap((dep_pos + 22))..line.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), nxt, n, 8, tname, None)))(), {
                    let ax_body = head(collected);
                    let next_i = tail(collected);
                    let chk = xac_split_check_axioms_loop(ax_body, 0, ax_body.len(), None);
                    if (!(al_eq(chk, true))) {
                        if (pairp(chk) && (tail(chk).len() == 0)) {
                            cons(None, concat("malformed Lean axiom report: empty axiom entry in ", tname))
                        } else if (pairp(chk) && (tail(chk) == " ")) {
                            cons(None, concat("malformed Lean axiom report: missing comma in ", tname))
                        } else {
                            cons(
                                None,
                                concat("forbidden Lean axiom in ", tname, ": ", (if pairp(chk) { tail(chk) } else { ax_body }))
                            )
                        }
                    } else {
                        xac_scan_axiom_lines(text, next_i, n, map_put(reported, tname, true))
                    }
                })
            }
        } else if (noax_pos >= 0) {
            let tname = xac_extract_quoted_thm(line, noax_pos);
            if (tname.is_none() || (!(al_wrap((noax_pos + 31)) == line.len()))) {
                cons(None, concat("malformed Lean axiom report: ", line))
            } else {
                xac_scan_axiom_lines(text, nxt, n, map_put(reported, tname, true))
            }
        } else {
            cons(None, concat("malformed Lean axiom report: ", line))
        }
    }
}

/// Verify that every expected theorem in mod-name appeared in Lean 4's '#print axioms' output.
pub fn xac_check_all_thms_reported(mod_name: String, thm_names: XacStrList, reported: XacStrSet) -> XacResult<Val> {
    if thm_names.is_none() {
        cons(true, None)
    } else {
        let full = concat(mod_name, ".", head(thm_names));
        if reported.contains_key(full) {
            xac_check_all_thms_reported(mod_name, tail(thm_names), reported)
        } else {
            cons(None, concat("missing Lean #print axioms verification for ", full))
        }
    }
}

/// Confirm Lean 4 reported axioms for every theorem and depended only on whitelisted kernel axioms.
pub fn xac_verify_axioms_output(full_k: String, mod_name: String, thm_names: XacStrList) -> XacResult<Val> {
    xac_let_ok((reported(xac_scan_axiom_lines(full_k, 0, full_k.len(), HashMap::new())))(), xac_check_all_thms_reported(mod_name, thm_names, reported))
}

/// Kernel-check alien_opt_rules.lean and the emitted AlienOptCert Lean certificate with zero sorry/warnings/forbidden axioms.
// !caps: (!fs-ro !exec !try)
pub fn xac_verify_opt_cert(lean_exe: String, opt_dir: String, self_dir: String, expected_rw: i64) -> XacResult<Val> {
    let cert_path = xac_path_join(opt_dir, "opt_cert.lean");
    if (!al_truthy(&(xac_regular_file_p(cert_path)))) {
        cons(None, "alien-opt did not emit Lean proof certificate")
    } else {
        let cert_txt = read_file(cert_path);
        let toks = xac_lean_scan_tokens(cert_txt);
        let thm_names = al_at(toks, 1);
        let thm_cnt = xac_proper_list_len_loop(thm_names, 0);
        let sound_cnt = xac_count_opt_sound_thms(thm_names, 0);
        let forb = al_at(toks, 2);
        let mod_name = al_at(toks, 3);
        if (!forb.is_none()) {
            cons(None, concat("alien-opt Lean certificate contains forbidden token (", head(forb), ")"))
        } else if (!(mod_name == "AlienOptCert")) {
            cons(None, concat("alien-opt Lean certificate has unexpected namespace: ", mod_name))
        } else if ((!(al_truthy(&(xac_str_list_contains_p(thm_names, "opt_cert_laws_certified"))))) ||
            (!(al_truthy(&(xac_str_list_contains_p(thm_names, "opt_cert_steps_certified")))))) {
            cons(None, "alien-opt Lean certificate missing opt_cert_laws_certified / opt_cert_steps_certified")
        } else if ((thm_cnt < (2 + expected_rw)) || (sound_cnt < expected_rw)) {
            cons(
                None,
                concat("alien-opt Lean certificate incomplete: opt_theorems=", thm_cnt.to_string(), " (opt_*_sound=", sound_cnt.to_string(), "), required >= ", (2 + expected_rw).to_string(), " for rewritten=", expected_rw.to_string())
            )
        } else {
            let rules_path = xac_resolve_opt_rules_lean(self_dir);
            if rules_path.is_none() {
                cons(None, "bench/verify/alien_opt_rules.lean not found (required for --verify --opt)")
            } else {
                let rules_toks = xac_lean_scan_tokens(read_file(rules_path));
                let rules_thms = al_at(rules_toks, 1);
                let rules_forb = al_at(rules_toks, 2);
                let rules_mod = al_at(rules_toks, 3);
                if (!rules_forb.is_none()) {
                    cons(None, concat("alien_opt_rules.lean contains forbidden token (", head(rules_forb), ")"))
                } else if ((!(rules_mod == "AlienOptRules")) || rules_thms.is_none()) {
                    cons(None, concat("alien_opt_rules.lean missing AlienOptRules theorems (mod=", rules_mod, ")"))
                } else {
                    let rules_dir = xac_dirname(rules_path);
                    let olean_path = xac_path_join(opt_dir, "alien_opt_rules.olean");
                    let ex_r = sys_exec(vec![lean_exe, "-R", rules_dir, "-o", olean_path, rules_path], "");
                    let rc_r = nth(0, ex_r);
                    let out_r = nth(1, ex_r);
                    let err_r = nth(2, ex_r);
                    let full_r = concat(out_r, "\n", err_r);
                    let bt_sorry = concat("uses ", bytes_byte(96), "sorry", bytes_byte(96));
                    if ((!(rc_r == 0)) || (!al_truthy(&(xac_regular_file_p(olean_path))))) {
                        cons(None, xac_pick_lean_err_msg(out_r, err_r, "Lean 4 compilation of alien_opt_rules.lean failed"))
                    } else if (al_truthy(&(xac_str_contains_p(full_r, "sorryAx"))) ||
                        al_truthy(&(xac_str_contains_p(full_r, "uses 'sorry'"))) ||
                        al_truthy(&(xac_str_contains_p(full_r, bt_sorry)))) {
                        cons(None, "alien_opt_rules.lean output references sorryAx/sorry")
                    } else if al_truthy(&(xac_has_lean_warning_p(full_r))) {
                        cons(None, xac_pick_lean_err_msg(out_r, err_r, "alien_opt_rules.lean emitted a Lean 4 warning"))
                    } else {
                        xac_let_ok_with(e(cons(None, concat("alien_opt_rules.lean axiom check failed: ", e))), (_rules(xac_verify_axioms_output(full_r, rules_mod, rules_thms)))(), {
                            let ex_c = sys_exec(vec!["/usr/bin/env", concat("LEAN_PATH=", opt_dir), lean_exe, cert_path], "");
                            let rc_c = nth(0, ex_c);
                            let out_c = nth(1, ex_c);
                            let err_c = nth(2, ex_c);
                            let full_c = concat(out_c, "\n", err_c);
                            if (!(rc_c == 0)) {
                                cons(
                                    None,
                                    xac_pick_lean_err_msg(out_c, err_c, "Lean 4 kernel verification of alien-opt certificate failed")
                                )
                            } else if (al_truthy(&(xac_str_contains_p(full_c, "sorryAx"))) ||
                                al_truthy(&(xac_str_contains_p(full_c, "uses 'sorry'"))) ||
                                al_truthy(&(xac_str_contains_p(full_c, bt_sorry)))) {
                                cons(None, "alien-opt Lean certificate output references sorryAx/sorry")
                            } else if al_truthy(&(xac_has_lean_warning_p(full_c))) {
                                cons(
                                    None,
                                    xac_pick_lean_err_msg(out_c, err_c, "alien-opt Lean certificate emitted a Lean 4 warning")
                                )
                            } else {
                                xac_let_ok_with(e(cons(None, concat("alien-opt certificate axiom check failed: ", e))), (_ax(xac_verify_axioms_output(full_c, mod_name, thm_names)))(), cons(true, thm_cnt))
                            }
                        })
                    }
                }
            }
        }
    }
}

/// Fingerprint the verified source with SHA-256 and print the --verify success report in JSON or text format.
// !caps: (!io !fs !exec)
pub fn xac_emit_verify_ok(opts: XacOpts, path: String, source: String, contracts: i64, theorems: i64, opt_thms: i64, lean_lines: i64, t0: i64) -> i64 {
    let hash_line = xac_macro_digest(read_file(source));
    let ms = xac_format_ms((sys_time_ns() - t0));
    if (hash_line.len() < 64) {
        xac_err_opts(opts, "verify", "could not fingerprint checked source", 1, t0)
    } else {
        let digest = (&hash_line[0..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if al_truthy(&(opts.get("json"))) {
            print(
                bytes_concat(
                    vec![
                        "{\"ok\":true,\"stage\":\"verify\",\"file\":",
                        xac_json_str(path),
                        ",\"source_sha256\":",
                        xac_json_str(digest),
                        ",\"optimized_contracts_checked\":",
                        (if al_truthy(&(opts.get("opt"))) { "true" } else { "false" }),
                        ",\"pure\":true,\"caps\":\"none\",\"lean_exit\":0,\"contracts\":",
                        contracts.to_string(),
                        ",\"theorems\":",
                        theorems.to_string(),
                        (if (opt_thms > 0) { concat(",\"opt_theorems\":", opt_thms.to_string()) } else { "" }),
                        ",\"sorry\":0,\"lean_lines\":",
                        lean_lines.to_string(),
                        ",\"ms\":",
                        ms,
                        "}"
                    ]
                )
            );
        } else {
            print(concat("[VERIFIED] ", path, " (SHA-256 ", digest, ")", ": pure --caps none OK, Lean 4 kernel exit=0", ", contracts=", contracts.to_string(), ", theorems=", theorems.to_string(), (if (opt_thms > 0) { concat(", opt_theorems=", opt_thms.to_string()) } else { "" }), ", sorry=0 (", lean_lines.to_string(), " lines) in ", ms, " ms"));
        }
        0
    }
}

/// Extract the (module-helper-pruned) source via alien-lean, check forbidden tokens and theorem counts, append #print axioms, and run the Lean 4 kernel.
// !caps: (!io !fs !exec !try)
pub fn xac_verify_lean_kernel(opts: XacOpts, file_p: String, lean_bin: String, lean_exe: String, work_src: String, contracts_cnt: i64, laws_cnt: i64, opt_thms: i64, t0: i64, emit_ok: bool) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), lean_dir(xac_mktemp_dir("xa_ver_lean"))(), {
        let tmp_lean = xac_path_join(lean_dir, "verify.lean");
        let pr = xac_prune_verify_file(work_src, lean_dir, "lean_input");
        let ex_gen = if al_truthy(&(head(pr))) {
            sys_exec(vec![lean_bin, "--file", tail(pr), "--out", tmp_lean, "--stats"], "")
        } else {
            vec![1, "", tail(pr)]
        };
        let rc_gen = nth(0, ex_gen);
        let out_gen = nth(1, ex_gen);
        let err_gen = nth(2, ex_gen);
        if ((!(rc_gen == 0)) || (!al_truthy(&(xac_regular_file_p(tmp_lean))))) {
            xac_rm_temp_dir(lean_dir);
            xac_err_opts(opts, "verify", xac_pick_err_msg(out_gen, err_gen, "alien-lean failed"), (if (rc_gen == 0) { 1 } else { xac_norm_rc(rc_gen) }), t0)
        } else {
            let lean_txt = read_file(tmp_lean);
            let toks = xac_lean_scan_tokens(lean_txt);
            let thm_names = al_at(toks, 1);
            let theorems = xac_count_user_thms(thm_names, 0);
            let spec_theorems = xac_count_spec_thms(thm_names, 0);
            let law_theorems = xac_count_law_thms(thm_names, 0);
            let spec_law_theorems = xac_count_spec_or_law_thms(thm_names, 0);
            let forb = al_at(toks, 2);
            let mod_name = al_at(toks, 3);
            let lean_lines = xac_count_lines(lean_txt);
            if (!forb.is_none()) {
                xac_rm_temp_dir(lean_dir);
                xac_err_opts(opts, "verify", concat("Lean proof contains forbidden construct (", head(forb), "): sorry/admit/sorryAx/axiom/opaque/unsafe/implemented_by/extern/partial/native_decide are disallowed"), 1, t0)
            } else if (spec_theorems < contracts_cnt) {
                xac_rm_temp_dir(lean_dir);
                xac_err_opts(opts, "verify", concat("Lean proof count (", spec_theorems.to_string(), ") < declared contracts (", contracts_cnt.to_string(), ")"), 1, t0)
            } else if (law_theorems < laws_cnt) {
                xac_rm_temp_dir(lean_dir);
                xac_err_opts(opts, "verify", concat("Lean law proof count (", law_theorems.to_string(), ") < declared laws (", laws_cnt.to_string(), ")"), 1, t0)
            } else if (spec_law_theorems < (contracts_cnt + laws_cnt)) {
                xac_rm_temp_dir(lean_dir);
                xac_err_opts(opts, "verify", concat("Lean spec+law proof count (", spec_law_theorems.to_string(), ") < declared contracts + laws (", (contracts_cnt + laws_cnt).to_string(), ")"), 1, t0)
            } else {
                if (!thm_names.is_none()) {
                    let ax_cmds = xac_build_print_axioms_loop(mod_name, thm_names, None);
                    write_file(tmp_lean, concat(lean_txt, "\n", ax_cmds));
                }
                let ex_k = sys_exec(vec![lean_exe, tmp_lean], "");
                let rc_k = nth(0, ex_k);
                let out_k = nth(1, ex_k);
                let err_k = nth(2, ex_k);
                xac_rm_temp_dir(lean_dir);
                if (!(rc_k == 0)) {
                    xac_err_opts(opts, "verify", xac_pick_lean_err_msg(out_k, err_k, "Lean 4 kernel verification failed"), xac_norm_rc(rc_k), t0)
                } else {
                    let bt_sorry = concat("uses ", bytes_byte(96), "sorry", bytes_byte(96));
                    let full_k = concat(out_k, "\n", err_k);
                    if (al_truthy(&(xac_str_contains_p(full_k, "sorryAx"))) ||
                        al_truthy(&(xac_str_contains_p(full_k, "uses 'sorry'"))) ||
                        al_truthy(&(xac_str_contains_p(full_k, bt_sorry)))) {
                        xac_err_opts(opts, "verify", "Lean 4 verification output references sorryAx/sorry", 1, t0)
                    } else if al_truthy(&(xac_has_lean_warning_p(full_k))) {
                        xac_err_opts(opts, "verify", xac_pick_lean_err_msg(out_k, err_k, "Lean 4 verification emitted a warning"), 1, t0)
                    } else {
                        xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (_ax(xac_verify_axioms_output(full_k, mod_name, thm_names)))(), if al_truthy(&(emit_ok)) {
                            xac_emit_verify_ok(opts, file_p, work_src, contracts_cnt, theorems, opt_thms, lean_lines, t0)
                        } else {
                            0
                        })
                    }
                }
            }
        }
    })
}

/// Project out proof laws, pure-compile with --caps none, and run Lean 4 kernel verification on a snapshot.
// !caps: (!io !fs !exec !try)
pub fn xac_verify_file(opts: XacOpts, compiler: String, lean_bin: String, lean_exe: String, source: String, label: String, dir: String, contracts_cnt: i64, opt_thms: i64, t0: i64, emit_ok: bool) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (runtime_source(xac_verify_runtime_source(source, dir)))(), {
        let tmp_bin = xac_path_join(dir, "verify_bin");
        let opts_pure = map_del(map_put(map_put(opts, "caps", "none"), "file", head(runtime_source)), "manifest");
        let _ = xac_safe_unlink(tmp_bin);
        let ex = xac_run_elf_compile(opts_pure, compiler, tmp_bin);
        let rc = head(ex);
        if ((!(rc == 0)) || (!al_truthy(&(xac_regular_file_p(tmp_bin))))) {
            xac_err_opts(opts, "verify", xac_pick_err_msg(head(tail(ex)), nth(2, ex), "pure compilation failed"), (if (rc == 0) { 1 } else { xac_norm_rc(rc) }), t0)
        } else {
            xac_verify_lean_kernel(opts, label, lean_bin, lean_exe, source, contracts_cnt, tail(runtime_source), opt_thms, t0, emit_ok)
        }
    })
}

/// Snapshot input source, count contracts, and run --verify (certifying alien-opt + both optimized and original snapshots if --opt).
// !caps: (!io !fs !exec !try)
pub fn xac_verify_snapshot(opts: XacOpts, self_dir: String, compiler: String, lean_bin: String, lean_exe: String, src_file: String, orig_label: String, dir: String, t0: i64) -> i64 {
    let source = xac_path_join(dir, "source.aln");
    let _ = write_file(source, read_file(src_file));
    xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), contracts_cnt(xac_count_contracts_file(source))(), if opts.get("opt").is_none() {
        xac_verify_file(opts, compiler, lean_bin, lean_exe, source, orig_label, dir, contracts_cnt, 0, t0, true)
    } else {
        xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (opt_info(xac_run_opt_for_verify(opts, self_dir, source)))(), {
            let opt_pair = al_at(opt_info, 0);
            let opt_rw = al_at(opt_info, 1);
            xac_let_ok_with(e(
                {
                    xac_cleanup_opt_pair(opt_pair);
                    xac_err_opts(opts, "verify", e, 1, t0)
                }
            ), (opt_thms(xac_verify_opt_cert(lean_exe, head(opt_pair), self_dir, opt_rw)))(), {
                let rc = xac_verify_file(opts, compiler, lean_bin, lean_exe, tail(opt_pair), orig_label, dir, contracts_cnt, opt_thms, t0, None);
                xac_cleanup_opt_pair(opt_pair);
                if (rc == 0) {
                    xac_verify_file(opts, compiler, lean_bin, lean_exe, source, orig_label, dir, contracts_cnt, opt_thms, t0, true)
                } else {
                    rc
                }
            })
        })
    })
}

/// Run alien-opt for --verify-native --opt and independently prove equivalence via alien-verify --equiv-orig.
// !caps: (!io !fs !exec !try)
pub fn xac_run_opt_for_verify_native(opts: XacOpts, self_dir: String, verify_bin: String, src_path: String) -> XacResult<Val> {
    if (!opts.get("opt-laws").is_none()) {
        cons(
            None,
            "--verify-native --opt does not allow --opt-laws (custom uncertified rewrite laws are disallowed)"
        )
    } else {
        xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_optn"))), {
            let tmp_opt = xac_path_join(tmp_dir, "opt.aln");
            let snap_opt = xac_path_join(tmp_dir, "opt_snap.aln");
            let want_stats = opts.get("opt-stats");
            let cmd = vec![opt_bin, "--file", src_path, "--out", tmp_opt, "--stats"];
            let ex = sys_exec(cmd, "");
            let rc = nth(0, ex);
            let out = nth(1, ex);
            let err = nth(2, ex);
            if ((!(rc == 0)) ||
                (!al_truthy(&(xac_regular_file_p(tmp_opt)))) ||
                al_truthy(&(xac_symlink_p(tmp_opt)))) {
                xac_rm_temp_dir(tmp_dir);
                if opts.get("json").is_none() {
                    xac_forward_io(out, err);
                }
                cons(
                    None,
                    if al_truthy(&(opts.get("json"))) {
                        xac_pick_err_msg(out, err, "alien-opt proof-carrying optimization failed")
                    } else {
                        "alien-opt proof-carrying optimization failed"
                    }
                )
            } else {
                let _snap = write_file(snap_opt, read_file(tmp_opt));
                let _unlk = xac_safe_unlink(tmp_opt);
                let combined = concat(out, "\n", err);
                let rw = xac_extract_stat_uint_last(combined, "rewritten=");
                let vf = xac_extract_stat_uint_last(combined, "verified=");
                if (rw.is_none() || vf.is_none() || (!(rw == vf))) {
                    xac_rm_temp_dir(tmp_dir);
                    cons(
                        None,
                        concat("alien-opt rewrite verification failed (rewritten=", (if rw.is_none() { "missing" } else { rw.to_string() }), ", verified=", (if vf.is_none() { "missing" } else { vf.to_string() }), ")")
                    )
                } else {
                    let ex_eq = sys_exec(vec![verify_bin, "--equiv-orig", src_path, "--file", snap_opt, "--stats"], "");
                    let rc_eq = nth(0, ex_eq);
                    let out_eq = nth(1, ex_eq);
                    let err_eq = nth(2, ex_eq);
                    let comb_eq = concat(out_eq, "\n", err_eq);
                    let eq_rw = xac_extract_stat_uint_last(comb_eq, "rewritten=");
                    let eq_certs = xac_extract_stat_uint_last(comb_eq, "kernel_certs=");
                    if ((!(rc_eq == 0)) || eq_rw.is_none() || eq_certs.is_none()) {
                        xac_rm_temp_dir(tmp_dir);
                        cons(None, xac_pick_err_msg(out_eq, err_eq, "alien-verify optimizer equivalence proof failed"))
                    } else if (!(rw == eq_rw)) {
                        xac_rm_temp_dir(tmp_dir);
                        cons(
                            None,
                            concat("alien-opt rewrite count mismatch (opt reported rewritten=", rw.to_string(), ", verifier observed rewritten=", eq_rw.to_string(), ")")
                        )
                    } else if ((eq_rw > 0) && (eq_certs == 0)) {
                        xac_rm_temp_dir(tmp_dir);
                        cons(None, "alien-verify optimizer equivalence produced 0 kernel certificates for rewritten defuns")
                    } else {
                        if (al_truthy(&(want_stats)) && opts.get("json").is_none()) {
                            xac_write_stdout(out);
                            xac_write_stderr(err);
                        }
                        cons(true, vec![cons(tmp_dir, snap_opt), eq_rw, eq_certs])
                    }
                }
            }
        })
    }
}

/// Fingerprint the verified source with SHA-256 and print the --verify-native success report in JSON or text format.
// !caps: (!io !fs !exec)
pub fn xac_emit_verify_native_ok(opts: XacOpts, path: String, source: String, contracts: i64, specs: i64, laws: i64, vcs: i64, certs: i64, opt_rw: i64, opt_certs: i64, t0: i64) -> i64 {
    let hash_line = xac_macro_digest(read_file(source));
    let ms = xac_format_ms((sys_time_ns() - t0));
    if (hash_line.len() < 64) {
        xac_err_opts(opts, "verify-native", "could not fingerprint checked source", 1, t0)
    } else {
        let digest = (&hash_line[0..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if al_truthy(&(opts.get("json"))) {
            print(
                bytes_concat(
                    vec![
                        "{\"ok\":true,\"stage\":\"verify-native\",\"backend\":\"native\",\"file\":",
                        xac_json_str(path),
                        ",\"source_sha256\":",
                        xac_json_str(digest),
                        ",\"optimized_contracts_checked\":",
                        (if al_truthy(&(opts.get("opt"))) { "true" } else { "false" }),
                        ",\"pure\":true,\"caps\":\"none\",\"contracts\":",
                        contracts.to_string(),
                        ",\"specs\":",
                        specs.to_string(),
                        ",\"laws\":",
                        laws.to_string(),
                        ",\"vcs\":",
                        vcs.to_string(),
                        ",\"kernel_certs\":",
                        certs.to_string(),
                        (if (opt_rw > 0) { concat(",\"opt_rewrites_verified\":", opt_rw.to_string()) } else { "" }),
                        if al_truthy(&(opts.get("opt"))) {
                            concat(",\"opt_equiv_verified\":true,\"opt_equiv_certs\":", opt_certs.to_string())
                        } else {
                            ""
                        },
                        ",\"ms\":",
                        ms,
                        "}"
                    ]
                )
            );
        } else {
            print(
                concat("[VERIFIED-NATIVE] ", path, " (SHA-256 ", digest, ")", ": pure --caps none OK, native kernel exit=0", ", contracts=", contracts.to_string(), ", specs=", specs.to_string(), ", laws=", laws.to_string(), ", vcs=", vcs.to_string(), ", kernel_certs=", certs.to_string(), (if (opt_rw > 0) { concat(", opt_verified=", opt_rw.to_string()) } else { "" }), if al_truthy(&(opts.get("opt"))) {
                    concat(", opt_equiv_certs=", opt_certs.to_string())
                } else {
                    ""
                }, " in ", ms, " ms")
            );
        }
        0
    }
}

/// Pure-compile projected runtime source with --caps none and invoke alien-verify on the module-helper-pruned source, checking spec/law/VC/cert counts.
// !caps: (!io !fs !exec !try)
pub fn xac_verify_native_file(opts: XacOpts, compiler: String, verify_bin: String, source: String, label: String, dir: String, contracts_cnt: i64, laws_cnt: i64, opt_rw: i64, opt_certs: i64, t0: i64, emit_ok: bool) -> i64 {
    xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), (runtime_source(xac_verify_runtime_source(source, dir)))(), {
        let tmp_bin = xac_path_join(dir, "verify_native_bin");
        let opts_pure = map_del(map_put(map_put(opts, "caps", "none"), "file", head(runtime_source)), "manifest");
        let _ = xac_safe_unlink(tmp_bin);
        let ex = xac_run_elf_compile(opts_pure, compiler, tmp_bin);
        let rc = head(ex);
        if ((!(rc == 0)) || (!al_truthy(&(xac_regular_file_p(tmp_bin))))) {
            xac_err_opts(opts, "verify-native", xac_pick_err_msg(head(tail(ex)), nth(2, ex), "pure compilation failed"), (if (rc == 0) { 1 } else { xac_norm_rc(rc) }), t0)
        } else {
            let pr = xac_prune_verify_file(source, dir, "native_input");
            let ex_v = if al_truthy(&(head(pr))) {
                sys_exec(vec![verify_bin, "--file", tail(pr), "--stats"], "")
            } else {
                vec![1, "", tail(pr)]
            };
            let rc_v = nth(0, ex_v);
            let out_v = nth(1, ex_v);
            let err_v = nth(2, ex_v);
            if (!(rc_v == 0)) {
                xac_err_opts(opts, "verify-native", xac_pick_err_msg(out_v, err_v, "alien-verify failed"), xac_norm_rc(rc_v), t0)
            } else {
                let combined = concat(out_v, "\n", err_v);
                let specs = xac_extract_stat_uint(combined, "specs=");
                let laws = xac_extract_stat_uint(combined, "laws=");
                let vcs = xac_extract_stat_uint(combined, "vcs=");
                let certs = xac_extract_stat_uint(combined, "kernel_certs=");
                if (specs.is_none() || laws.is_none() || vcs.is_none() || certs.is_none()) {
                    xac_err_opts(opts, "verify-native", "alien-verify did not emit verifiable stats", 1, t0)
                } else if (specs < contracts_cnt) {
                    xac_err_opts(opts, "verify-native", concat("native verifier spec count (", specs.to_string(), ") < declared contracts (", contracts_cnt.to_string(), ")"), 1, t0)
                } else if (laws < laws_cnt) {
                    xac_err_opts(opts, "verify-native", concat("native verifier law count (", laws.to_string(), ") < declared laws (", laws_cnt.to_string(), ")"), 1, t0)
                } else if al_truthy(&(emit_ok)) {
                    xac_emit_verify_native_ok(opts, label, source, contracts_cnt, specs, laws, vcs, certs, opt_rw, opt_certs, t0)
                } else {
                    0
                }
            }
        }
    })
}

/// Snapshot input source, count specs/laws, and run native certification (verifying both optimized and original when --opt is set).
// !caps: (!io !fs !exec !try)
pub fn xac_verify_native_snapshot(opts: XacOpts, self_dir: String, compiler: String, verify_bin: String, src_file: String, orig_label: String, dir: String, t0: i64) -> i64 {
    let source = xac_path_join(dir, "source.aln");
    let _ = write_file(source, read_file(src_file));
    xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), counts(xac_count_native_specs_and_laws_file(source))(), {
        let contracts_cnt = head(counts);
        let laws_cnt = tail(counts);
        if opts.get("opt").is_none() {
            xac_verify_native_file(opts, compiler, verify_bin, source, orig_label, dir, contracts_cnt, laws_cnt, 0, 0, t0, true)
        } else {
            xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), (opt_info(xac_run_opt_for_verify_native(opts, self_dir, verify_bin, source)))(), {
                let opt_pair = al_at(opt_info, 0);
                let opt_rw = al_at(opt_info, 1);
                let opt_certs = al_at(opt_info, 2);
                let rc = xac_verify_native_file(opts, compiler, verify_bin, tail(opt_pair), orig_label, dir, contracts_cnt, laws_cnt, opt_rw, opt_certs, t0, None);
                xac_cleanup_opt_pair(opt_pair);
                if (rc == 0) {
                    xac_verify_native_file(opts, compiler, verify_bin, source, orig_label, dir, contracts_cnt, laws_cnt, opt_rw, opt_certs, t0, true)
                } else {
                    rc
                }
            })
        }
    })
}

/// Whitelist option keys permitted alongside --verify-native.
pub fn xac_verify_native_allowed_key_p(k: String) -> bool {
    (
        (k == "lean-out-flag") ||
        (
            (k == "verify-native") ||
            (
                (k == "verify") ||
                (
                    (k == "native") ||
                    (
                        (k == "file") ||
                        (
                            (k == "orig-file") ||
                            (
                                (k == "caps") ||
                                (
                                    (k == "opt") ||
                                    (
                                        (k == "opt-bin") ||
                                        (
                                            (k == "opt-stats") ||
                                            (
                                                (k == "verify-bin") ||
                                                (
                                                    (k == "compiler") ||
                                                    (
                                                        (k == "lib-dir") ||
                                                        (
                                                            (k == "no-macro-cache") ||
                                                            ((k == "json") || ((k == "o2") || ((k == "o1-set") || (k == "strict-types"))))
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Find the first active CLI option key incompatible with --verify-native.
pub fn xac_verify_native_bad_key(ks: XacStrList, opts: XacOpts) -> Val {
    xac_find_bad_opt_key(ks, opts, xac_verify_native_allowed_key_p)
}

/// Validate that --verify-native is not combined with disallowed laws, manifests, capabilities, or flags.
pub fn xac_verify_native_conflict_err(opts: XacOpts) -> Val {
    if al_truthy(&(opts.get("no-typecheck"))) {
        "--verify-native cannot be combined with --no-typecheck (formal verification requires full static type checking)"
    } else if al_truthy(&(opts.get("opt-laws"))) {
        "--verify-native requires built-in optimizer laws"
    } else if (!opts.get("manifest").is_none()) {
        "--verify-native does not support --aln-manifest (use --file <path>)"
    } else if ((!opts.get("caps").is_none()) && (!(opts.get("caps") == "none"))) {
        "--verify-native requires --caps none (or omit --caps)"
    } else if (opts.get("opt").is_none() &&
        ((!opts.get("opt-bin").is_none()) || al_truthy(&(opts.get("opt-stats"))))) {
        "--verify-native: --opt-bin and --opt-stats require --opt"
    } else {
        let badk = xac_verify_native_bad_key(map_keys(opts), opts);
        if badk.is_none() {
            None
        } else {
            concat("--verify-native cannot be combined with ", xac_flag_for_key(opts, badk))
        }
    }
}

/// Handle --verify-native / --verify --native: bundle imports, expand macros, resolve tools, and verify in a temp dir.
// !caps: (!io !fs !exec !try)
pub fn xac_do_verify_native(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    let file_p = opts.get("file");
    let conf_err = xac_verify_native_conflict_err(opts);
    if (!conf_err.is_none()) {
        xac_err_opts(opts, "verify-native", conf_err, 1, t0)
    } else if file_p.is_none() {
        xac_err_opts(opts, "verify-native", "--verify-native requires --file <path>", 1, t0)
    } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
        xac_err_opts(opts, "verify-native", concat("input file not found: ", file_p), 1, t0)
    } else {
        xac_let_tagged(e(xac_err_opts(opts, "verify-native", e, 1, t0)), sym("bundled"), work_src0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e(
            {
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "verify-native", e, 1, t0)
            }
        ), sym("expanded"), work_src, mpair, xac_maybe_expand_macros(opts, self_dir, work_src0, bpair), xac_let_ok_with(e(
            {
                xac_cleanup_mac(mpair);
                xac_cleanup_bundle(bpair);
                xac_err_opts(opts, "verify-native", e, 1, t0)
            }
        ), (compiler(xac_resolve_compiler(opts, self_dir)))(
            verify_bin(xac_resolve_verify_bin(opts, self_dir)),
            td(xac_mktemp_dir("xa_verify_nat"))
        ), {
            let rc = xac_verify_native_snapshot(opts, self_dir, compiler, verify_bin, work_src, xac_orig_label(opts, "file"), td, t0);
            xac_rm_temp_dir(td);
            xac_cleanup_mac(mpair);
            xac_cleanup_bundle(bpair);
            rc
        })))
    }
}

/// Handle --verify: route --native to alien-verify, otherwise validate flags, locate Lean 4, and run full Lean kernel verification.
// !caps: (!io !fs !exec !try)
pub fn xac_do_verify(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    if al_truthy(&(opts.get("native"))) {
        xac_do_verify_native(opts, self_dir, t0)
    } else {
        let file_p = opts.get("file");
        if al_truthy(&(opts.get("no-typecheck"))) {
            xac_err_opts(opts, "verify", "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)", 1, t0)
        } else if (!opts.get("manifest").is_none()) {
            xac_err_opts(opts, "verify", "--verify does not support --aln-manifest (use --file <path>)", 1, t0)
        } else if file_p.is_none() {
            xac_err_opts(opts, "verify", "--verify requires --file <path>", 1, t0)
        } else if (!al_truthy(&(xac_regular_file_p(file_p)))) {
            xac_err_opts(opts, "verify", concat("input file not found: ", file_p), 1, t0)
        } else if al_truthy(&(xac_non_x64_target_p(opts))) {
            xac_err_opts(opts, "verify", concat("--verify does not support --target ", opts.get("target")), 1, t0)
        } else if (!opts.get("xao-cache").is_none()) {
            xac_err_opts(opts, "verify", "--verify does not support --xao-cache", 1, t0)
        } else if ((!opts.get("caps").is_none()) && (!(opts.get("caps") == "none"))) {
            xac_err_opts(opts, "verify", "--verify requires --caps none (or omit --caps)", 1, t0)
        } else if al_truthy(&(opts.get("opt-laws"))) {
            xac_err_opts(opts, "verify", "--verify requires built-in optimizer laws", 1, t0)
        } else {
            xac_let_tagged(e(xac_err_opts(opts, "verify", e, 1, t0)), sym("bundled"), work_src0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e(
                {
                    xac_cleanup_bundle(bpair);
                    xac_err_opts(opts, "verify", e, 1, t0)
                }
            ), sym("expanded"), work_src, mpair, xac_maybe_expand_macros(opts, self_dir, work_src0, bpair), xac_let_ok_with(e(
                {
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    xac_err_opts(opts, "verify", e, 1, t0)
                }
            ), (compiler(xac_resolve_compiler(opts, self_dir)))(lean_bin(xac_resolve_lean_bin(opts, self_dir))), {
                let lean_exe = xac_probe_lean_exe();
                if lean_exe.is_none() {
                    xac_cleanup_mac(mpair);
                    xac_cleanup_bundle(bpair);
                    xac_err_opts(opts, "verify", "Lean 4 binary not found on PATH or $HOME/.local/lean4/bin/lean", 1, t0)
                } else {
                    xac_let_ok_with(e(
                        {
                            xac_cleanup_mac(mpair);
                            xac_cleanup_bundle(bpair);
                            xac_err_opts(opts, "verify", e, 1, t0)
                        }
                    ), td(xac_mktemp_dir("xa_verify"))(), {
                        let rc = xac_verify_snapshot(opts, self_dir, compiler, lean_bin, lean_exe, work_src, xac_orig_label(opts, "file"), td, t0);
                        xac_rm_temp_dir(td);
                        xac_cleanup_mac(mpair);
                        xac_cleanup_bundle(bpair);
                        rc
                    })
                }
            })))
        }
    }
}

/// Return the 16 MiB cap enforced when snapshotting non-regular stream inputs (pipes, FIFOs, /dev/fd).
pub fn xac_input_cap() -> i64 {
    16777216
}

/// Check whether a string is a 1..9-digit ASCII decimal file descriptor number.
pub fn xac_all_digits_p(s: String) -> bool {
    if (s.len() > 0) {
        (if (s.len() <= 9) { xac_all_digits_loop(s, 0, s.len()) } else { None })
    } else {
        None
    }
}

/// Tail-recursively verify every byte in a string is an ASCII digit ('0'..'9').
pub fn xac_all_digits_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xac_all_digits_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Test whether string s starts with literal prefix pfx.
pub fn xac_has_prefix_p(s: String, pfx: String) -> bool {
    (
        (s.len() >= pfx.len()) &&
        ((&s[0..pfx.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
    )
}

/// Return (fd-or-nil . stat-or-nil) for p so callers can reuse the sys-stat tuple on ordinary regular files.
// local
// !caps: (!fs-ro !try)
fn xac_stream_fd_with_stat(p: String) -> (Val, Val) {
    if (p == "/dev/stdin") {
        cons("0", None)
    } else if (al_truthy(&(xac_has_prefix_p(p, "/dev/fd/"))) &&
        al_truthy(&(xac_all_digits_p((&p[8..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
        cons((&p[8..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    } else if (al_truthy(&(xac_has_prefix_p(p, "/proc/self/fd/"))) &&
        al_truthy(&(xac_all_digits_p((&p[14..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
        cons((&p[14..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    } else {
        let st = xac_try_stat(p);
        if ((!st.is_none()) &&
            (!(al_truthy(&(nth(3, st))))) &&
            al_truthy(&({
                let ty = (nth(2, st) & 61440);
                ((ty == 4096) || ((ty == 8192) || (ty == 49152)))
            }))) {
            cons("", st)
        } else {
            cons(None, st)
        }
    }
}

/// Returns the fd number string for fd-style paths, "" for other stream
/// paths (FIFO, char device, socket), nil for ordinary paths.
// !caps: (!fs-ro !try)
pub fn xac_stream_fd(p: String) -> Val {
    head(xac_stream_fd_with_stat(p))
}

/// fd paths are read through /proc/<our pid>/fd/N (the child sees its own fds
/// on /dev/fd), everything is capped with head -c.
// !caps: !exec
pub fn xac_read_stream(p: String, fdn: String) -> XacResult<String> {
    let cap = xac_input_cap();
    let script = if (fdn.len() > 0) {
        "exec /usr/bin/head -c \"$1\" \"/proc/$PPID/fd/$2\""
    } else {
        "exec /usr/bin/head -c \"$1\" -- \"$2\""
    };
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            script,
            "_",
            (al_wrap((cap + 1))).to_string(),
            (if (fdn.len() > 0) { fdn } else { p })
        ],
        ""
    );
    let out = nth(1, ex);
    if (!(nth(0, ex) == 0)) {
        cons(None, concat("cannot read input ", p, ": ", xac_trim(nth(2, ex))))
    } else if (out.len() > cap) {
        cons(None, concat("input ", p, " exceeds ", cap.to_string(), " byte limit"))
    } else {
        cons(true, out)
    }
}

/// -> (ok . #(opts tmpdir file-st)) | (nil . (msg . tmpdir))
/// Snapshot any non-regular stream inputs referenced by the listed CLI option keys into private temp files,
/// returning any cached stat tuple for ordinary --file paths separately so opts stays pure CLI flags.
// !caps: (!fs !exec !try)
pub fn xac_mat_keys(keys: XacStrList, opts: XacOpts, td: Val) -> XacResult<Val> {
    xac_mat_keys_seen(keys, opts, td, HashMap::new(), None)
}

/// seen: map from normalized stream key to snapshot path so each distinct stream is read once
/// and shared by every option that names it (a pipe cannot be read twice).
// !caps: (!fs !exec !try)
pub fn xac_mat_keys_seen(keys: XacStrList, opts: XacOpts, td: Val, seen: XacStrMap, file_st: Val) -> XacResult<Val> {
    if keys.is_none() {
        cons(true, vec![opts, td, file_st])
    } else {
        let k = head(keys);
        let p = opts.get(k);
        let sres = if ((!p.is_none()) && stringp(p) && (p.len() > 0)) {
            xac_stream_fd_with_stat(p)
        } else {
            cons(None, None)
        };
        let fdn = head(sres);
        let st = tail(sres);
        if fdn.is_none() {
            let fst1 = (if ((k == "file") && (!st.is_none())) { st } else { file_st });
            xac_mat_keys_seen(tail(keys), opts, td, seen, fst1)
        } else if seen.contains_key(xac_seen_key(p, fdn)) {
            xac_mat_keys_seen(tail(keys), xac_mat_note(k, p, map_put(opts, k, seen.get(xac_seen_key(p, fdn)))), td, seen, file_st)
        } else {
            xac_let_ok_with(e(cons(None, cons(e, td))), (bytes(xac_read_stream(p, fdn)))(dir((if td.is_none() { xac_mktemp_dir("xa_cli_in") } else { cons(true, td) }))), {
                let dest = xac_path_join(dir, concat(k, ".in"));
                let w = xa_try(
                    (|| {
                        bytes_write_file(bytes, dest, 384)
                    })
                );
                if al_eq(al_at(w, 0), sym("ok")) {
                    xac_mat_keys_seen(tail(keys), xac_mat_note(k, p, map_put(opts, k, dest)), dir, map_put(seen, xac_seen_key(p, fdn), dest), file_st)
                } else {
                    cons(None, cons(concat("cannot snapshot input ", p), dir))
                }
            })
        }
    }
}

/// Remember the path the user typed (snapshot paths are temp files).
/// Normalize a stream path or numeric fd into a deduplication key so pipes are never read twice.
pub fn xac_seen_key(p: String, fdn: String) -> String {
    if (fdn.len() > 0) {
        concat("fd:", fdn)
    } else {
        p
    }
}

/// Record the original user-supplied path under 'orig-<key>' before replacing it with a temp snapshot path.
pub fn xac_mat_note(k: String, p: String, opts: XacOpts) -> XacOpts {
    map_put(opts, concat("orig-", k), p)
}

/// Return the user's original path label for an option key, falling back to its current value.
pub fn xac_orig_label(opts: XacOpts, k: String) -> Val {
    al_map_get_or(opts, concat("orig-", k), opts.get(k))
}

/// Whitelist option keys permitted alongside --fmt / --fmt-in-place / --fmt-check.
pub fn xac_fmt_allowed_key_p(k: String) -> bool {
    (
        (k == "lean-out-flag") ||
        (
            (k == "fmt") ||
            (
                (k == "fmt-in-place") ||
                (
                    (k == "fmt-check") ||
                    (
                        (k == "fmt-bin") ||
                        (
                            (k == "no-letstar") ||
                            (
                                (k == "no-thread") ||
                                (
                                    (k == "no-cond") ||
                                    ((k == "no-and") || ((k == "file") || ((k == "orig-file") || (k == "json"))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Convert an internal options map key back into its user-facing '--flag' spelling for error messages.
pub fn xac_flag_for_key(opts: XacOpts, k: String) -> String {
    if (k == "lean-out") {
        al_map_get_or(opts, "lean-out-flag", "--lean-out")
    } else if (k == "aln-manifest") {
        "--aln-manifest"
    } else if (k == "link-libs-rev") {
        "--link-lib"
    } else if (k == "link-dirs-rev") {
        "--link-dir"
    } else {
        concat("--", k)
    }
}

/// Find the first active CLI option key incompatible with --fmt mode.
pub fn xac_fmt_bad_key(ks: XacStrList, opts: XacOpts) -> Val {
    xac_find_bad_opt_key(ks, opts, xac_fmt_allowed_key_p)
}

/// Reject formatter-only flags (--fmt-bin, --no-letstar/thread/cond/and) when --fmt is not enabled.
pub fn xac_fmt_only_opt_err(opts: XacOpts) -> Val {
    if al_truthy(&(opts.get("fmt"))) {
        None
    } else if (!opts.get("fmt-bin").is_none()) {
        "--fmt-bin is only valid with --fmt/--fmt-in-place/--fmt-check"
    } else if al_truthy(&(opts.get("no-letstar"))) {
        "--no-letstar is only valid with --fmt/--fmt-in-place/--fmt-check"
    } else if al_truthy(&(opts.get("no-thread"))) {
        "--no-thread is only valid with --fmt/--fmt-in-place/--fmt-check"
    } else if al_truthy(&(opts.get("no-cond"))) {
        "--no-cond is only valid with --fmt/--fmt-in-place/--fmt-check"
    } else if al_truthy(&(opts.get("no-and"))) {
        "--no-and is only valid with --fmt/--fmt-in-place/--fmt-check"
    } else {
        None
    }
}

/// Reject mutually exclusive or incompatible flag combinations with --fmt mode.
pub fn xac_fmt_conflict_err(opts: XacOpts) -> Val {
    if (al_truthy(&(opts.get("fmt-in-place"))) && al_truthy(&(opts.get("fmt-check")))) {
        "--fmt-in-place and --fmt-check are mutually exclusive"
    } else if al_truthy(&(opts.get("o1-set"))) {
        "--fmt cannot be combined with -O1"
    } else if (!opts.get("manifest").is_none()) {
        "--fmt cannot be combined with --aln-manifest (use --file <path>)"
    } else {
        let badk = xac_fmt_bad_key(map_keys(opts), opts);
        if badk.is_none() {
            None
        } else {
            concat("--fmt cannot be combined with ", xac_flag_for_key(opts, badk))
        }
    }
}

/// Check for tool modes that bypass AOT compilation, even if a source input is present.
pub fn xac_non_compile_mode_p(opts: XacOpts) -> bool {
    al_or(
        opts.get("reader-self-test"),
        || al_or(
            opts.get("verify"),
            || al_or(
                opts.get("verify-native"),
                || al_or(
                    opts.get("compile-daemon"),
                    || al_or(
                        opts.get("daemon-start"),
                        || al_or(
                            opts.get("daemon-stop"),
                            || al_or(
                                opts.get("daemon-status"),
                                || al_or(
                                    opts.get("eval-fast"),
                                    || al_or(
                                        opts.get("setup-git-diff"),
                                        || al_or(
                                            opts.get("jit-aln"),
                                            || al_or(
                                                opts.get("lean"),
                                                || al_or(
                                                    opts.get("expand-macros"),
                                                    || al_or(
                                                        opts.get("emit-air"),
                                                        || al_or(opts.get("emit-air-l"), || al_or(opts.get("render"), || opts.get("fmt")))
                                                    )
                                                )
                                            )
                                        )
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

/// Check whether assembly can chain into another mode or an AOT compile.
pub fn xac_has_action_after_assemble(opts: XacOpts) -> bool {
    al_or(xac_non_compile_mode_p(opts), || al_or(opts.get("file"), || opts.get("manifest")))
}

/// Reject incompatible source inputs before dispatch, stream reads, or other side effects.
pub fn xac_source_output_conflict_err(opts: XacOpts) -> Val {
    let file_p = opts.get("file");
    let man_p = opts.get("manifest");
    let auto_xao = opts.get("auto-xao");
    if (al_truthy(&(file_p)) && al_truthy(&(man_p))) {
        "--file and --aln-manifest are mutually exclusive"
    } else if (al_truthy(&(opts.get("jit-aln"))) && (al_truthy(&(file_p)) || al_truthy(&(man_p)))) {
        "--jit-aln is mutually exclusive with --file and --aln-manifest"
    } else if (al_truthy(&(auto_xao)) && al_truthy(&(man_p))) {
        "--auto-xao cannot be combined with --aln-manifest (use --file <path>)"
    } else {
        None
    }
}

/// Top-level mode dispatcher with optional cached sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
fn xac_dispatch_st(opts: XacOpts, self_dir: String, t0: i64, file_st: Val) -> i64 {
    if al_truthy(&(opts.get("help"))) {
        xac_print_help()
    } else if (al_truthy(&(opts.get("native"))) &&
        opts.get("verify").is_none() &&
        opts.get("verify-native").is_none()) {
        xac_err_opts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1, t0)
    } else if (al_truthy(&(opts.get("verify-native"))) ||
        (al_truthy(&(opts.get("verify"))) && al_truthy(&(opts.get("native"))))) {
        xac_do_verify_native(opts, self_dir, t0)
    } else {
        let asm_dir = opts.get("assemble");
        if (!asm_dir.is_none()) {
            let has_next = xac_has_action_after_assemble(opts);
            let emit_asm = (opts.get("json").is_none() || (!al_truthy(&(has_next))));
            let arc = xac_do_assemble(asm_dir, opts, emit_asm, t0);
            if ((!(arc == 0)) || (!al_truthy(&(has_next)))) {
                arc
            } else {
                xac_dispatch_build_st(opts, self_dir, t0, None)
            }
        } else {
            xac_dispatch_build_st(opts, self_dir, t0, file_st)
        }
    }
}

/// Top-level mode dispatcher handling --help, --verify-native, optional chained --assemble, and build/tool modes.
// !caps: (!io !fs !net !exec !try)
pub fn xac_dispatch(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_dispatch_st(opts, self_dir, t0, None)
}

/// Dispatch parsed CLI options with optional cached sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
fn xac_dispatch_build_st(opts: XacOpts, self_dir: String, t0: i64, file_st: Val) -> i64 {
    if al_truthy(&(opts.get("reader-self-test"))) {
        xac_reader_self_test()
    } else if (al_truthy(&(opts.get("native"))) &&
        opts.get("verify").is_none() &&
        opts.get("verify-native").is_none()) {
        xac_err_opts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1, t0)
    } else if al_truthy(&(opts.get("verify-native"))) {
        xac_do_verify_native(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("verify"))) {
        xac_do_verify(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("compile-daemon"))) {
        xac_do_daemon(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("daemon-start"))) {
        xac_do_daemon_start(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("daemon-stop"))) {
        xac_do_daemon_stop(opts, t0)
    } else if al_truthy(&(opts.get("daemon-status"))) {
        xac_do_daemon_status(opts, t0)
    } else if (!opts.get("eval-fast").is_none()) {
        xac_do_eval_fast(opts, self_dir, t0)
    } else if (!opts.get("setup-git-diff").is_none()) {
        xac_do_setup_git_diff(opts, self_dir, t0)
    } else if (!opts.get("jit-aln").is_none()) {
        xac_do_jit(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("lean"))) {
        xac_do_lean(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("expand-macros"))) {
        xac_do_expand_macros(opts, self_dir, t0)
    } else if (al_truthy(&(opts.get("emit-air"))) || al_truthy(&(opts.get("emit-air-l")))) {
        xac_do_emit_air(opts, self_dir, t0)
    } else if (!opts.get("render").is_none()) {
        xac_do_render(opts, self_dir, t0)
    } else if al_truthy(&(opts.get("fmt"))) {
        xac_do_fmt(opts, self_dir, t0)
    } else {
        xac_do_compile_st(opts, self_dir, t0, file_st)
    }
}

/// Dispatch parsed CLI options to the active tool, daemon, verification, JIT, formatting, or compilation handler.
// !caps: (!io !fs !net !exec !try)
pub fn xac_dispatch_build(opts: XacOpts, self_dir: String, t0: i64) -> i64 {
    xac_dispatch_build_st(opts, self_dir, t0, None)
}

/// Return embedded reader edge-case snippets (|...| escapes, quasiquote, BOM/NBSP/CR comments, shebang, malformed forms) for --reader-self-test.
pub fn xac_rc_snippets() -> XacStrList {
    vec![
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "; only a comment |\n",
        "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
        "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
        "#!/usr/bin/env alien-run\n(+ 1 2)",
        "#!/bin/sh",
        "#!/bin/sh\n; comment\n(list 1 2)",
        "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
        " #!/bin/sh\n(a)",
        "(a)\n#!/bin/sh",
        concat(bytes_byte(239), bytes_byte(187), bytes_byte(191), "#!/bin/sh\n(a)"),
        " #!/bin/sh (\n1",
        "(a)\n#!/bin/sh (\n",
        concat("(a", bytes_byte(12), "b", bytes_byte(11), "c ", bytes_byte(194), bytes_byte(160), "d ", bytes_byte(239), bytes_byte(187), bytes_byte(191), "e)"),
        concat(bytes_byte(239), bytes_byte(187), bytes_byte(191), "(a) (b)"),
        concat("(a) ; c", bytes_byte(13), "(b)", bytes_byte(10), "(d)"),
        concat("(a) ; c", bytes_byte(12), "(b)", bytes_byte(11), "(c)", bytes_byte(10), "(d)"),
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

/// Agreed behaviour (readers review): these must be ACCEPTED by the native reader (agreement alone would also
/// pass if every reader rejected them).  \f, \v, NBSP and the BOM are ordinary symbol bytes; `;` comments end only at \n;
/// `#!` at byte offset 0 skips to `\n` or EOF.
// !caps: !try
pub fn xac_rc_must_parse_p() -> bool {
    xac_rc_must_parse_loop(vec![
        "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
        "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
        "#!/usr/bin/env alien-run\n(+ 1 2)",
        "#!/bin/sh",
        "#!/bin/sh\n; comment\n(list 1 2)",
        "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
        concat("(a", bytes_byte(12), "b", bytes_byte(11), "c)"),
        concat("(", bytes_byte(194), bytes_byte(160), "d)"),
        concat(bytes_byte(239), bytes_byte(187), bytes_byte(191), "(a) (b)"),
        concat("(a) ; c", bytes_byte(13), "(b)", bytes_byte(10), "(d)")
    ])
}

/// Verify every snippet in the required-acceptance list parses cleanly under builtin parse-lisp.
// !caps: !try
pub fn xac_rc_must_parse_loop(items: XacStrList) -> bool {
    if items.is_none() {
        true
    } else if al_eq(al_at(xa_try(
        (|| {
            parse_lisp(head(items))
        })
    ), 0), sym("ok")) {
        xac_rc_must_parse_loop(tail(items))
    } else {
        None
    }
}

/// Assert exact parsed form counts for form-feed, CR-in-comment, comma-in-quoted-list, and line-0-only shebang edge cases.
// !caps: !try
pub fn xac_rc_form_count_ok_p() -> bool {
    let a = xa_try(
        (|| {
            parse_lisp(concat("(a", bytes_byte(12), "b)"))
        })
    );
    let c = xa_try(
        (|| {
            parse_lisp(concat("(a) ; c", bytes_byte(13), "(b)", bytes_byte(10), "(d)"))
        })
    );
    let q = xa_try(
        (|| {
            parse_lisp("'(a,b)")
        })
    );
    let sb1 = xa_try(
        (|| {
            parse_lisp("#!/usr/bin/env alien-run\n(+ 1 2)")
        })
    );
    let sb0 = xa_try(
        (|| {
            parse_lisp("#!/bin/sh")
        })
    );
    let sbs = xa_try(
        (|| {
            parse_lisp(" #!/bin/sh\n(a)")
        })
    );
    let sb2 = xa_try(
        (|| {
            parse_lisp("(a)\n#!/bin/sh")
        })
    );
    let sbb = xa_try(
        (|| {
            parse_lisp(concat(bytes_byte(239), bytes_byte(187), bytes_byte(191), "#!/bin/sh\n(a)"))
        })
    );
    let sbe1 = xa_try(
        (|| {
            parse_lisp(" #!/bin/sh (\n1")
        })
    );
    let sbe2 = xa_try(
        (|| {
            parse_lisp("(a)\n#!/bin/sh (\n")
        })
    );
    (
        al_eq(al_at(a, 0), sym("ok")) &&
        (
            al_eq(al_at(c, 0), sym("ok")) &&
            (
                al_eq(al_at(q, 0), sym("ok")) &&
                (
                    al_eq(al_at(sb1, 0), sym("ok")) &&
                    (
                        al_eq(al_at(sb0, 0), sym("ok")) &&
                        (
                            al_eq(al_at(sbs, 0), sym("ok")) &&
                            (
                                al_eq(al_at(sb2, 0), sym("ok")) &&
                                (
                                    al_eq(al_at(sbb, 0), sym("ok")) &&
                                    (
                                        (!(al_eq(al_at(sbe1, 0), sym("ok")))) &&
                                        (
                                            (!(al_eq(al_at(sbe2, 0), sym("ok")))) &&
                                            (
                                                ((head(al_at(a, 1))).len() == 1) &&
                                                (
                                                    ((al_at(c, 1)).len() == 2) &&
                                                    (
                                                        ((head(tail(head(al_at(q, 1))))).len() == 2) &&
                                                        (
                                                            ((al_at(sb1, 1)).len() == 1) &&
                                                            (
                                                                (head(al_at(sb1, 1)) == vec![sym("+"), 1, 2]) &&
                                                                (
                                                                    (al_at(sb0, 1)).is_none() &&
                                                                    (((al_at(sbs, 1)).len() == 2) && (((al_at(sb2, 1)).len() == 2) && ((al_at(sbb, 1)).len() == 2)))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Check that two parsed ASTs are structurally equal and format identically via format-program.
pub fn xac_rc_same(a: Val, b: Val) -> bool {
    ((a == b) && (format_program(a) == format_program(b)))
}

/// Compare xac-parse-lisp against builtin parse-lisp on one input, requiring matching accept/reject and AST.
// !caps: !try
pub fn xac_rc_check(txt: String) -> Val {
    let b = xa_try(
        (|| {
            parse_lisp(txt)
        })
    );
    let m = xac_parse_lisp(txt);
    if al_eq(al_at(b, 0), sym("ok")) {
        if head(m).is_none() {
            "tool rejects input the compiler accepts"
        } else if al_truthy(&(xac_rc_same(al_at(b, 1), tail(m)))) {
            None
        } else {
            "AST differs from the compiler's reader"
        }
    } else if al_truthy(&(head(m))) {
        "tool accepts input the compiler rejects"
    } else {
        None
    }
}

/// Run reader-parity checks over every embedded snippet, returning the first failure message or nil.
// !caps: !try
pub fn xac_rc_check_all(items: XacStrList, i: i64) -> Val {
    if items.is_none() {
        None
    } else {
        let e = xac_rc_check(head(items));
        if e.is_none() {
            xac_rc_check_all(tail(items), al_wrap((i + 1)))
        } else {
            concat("snippet ", i.to_string(), ": ", e)
        }
    }
}

/// Locate tests/reader_corpus.aln from the repo root or one directory below.
// !caps: (!fs-ro !try)
pub fn xac_rc_corpus_path() -> Val {
    if (!sys_stat("tests/reader_corpus.aln").is_none()) {
        "tests/reader_corpus.aln"
    } else if (!sys_stat("../tests/reader_corpus.aln").is_none()) {
        "../tests/reader_corpus.aln"
    } else {
        None
    }
}

/// Handle --reader-self-test: verify CLI reader parity and import prescan against the compiler's builtin reader.
// !caps: (!io !fs-ro !try)
pub fn xac_reader_self_test() -> i64 {
    let e1 = xac_rc_check_all(xac_rc_snippets(), 0);
    let imp_ok = if al_truthy(&(xac_may_have_import_p("(def a () '|\"|) (import m)"))) {
        if al_truthy(&(xac_may_have_import_p("(def a () '|;|) (IMPORT m)"))) {
            if al_truthy(&(xac_may_have_import_p("(ImPoRt m)"))) {
                if al_truthy(&(xac_may_have_import_p("(|i\\mport| m)"))) {
                    if al_truthy(&(xac_may_have_import_p("\\"))) {
                        (!(al_truthy(&(xac_may_have_import_p("(def a () 1)")))))
                    } else {
                        None
                    }
                } else {
                    None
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
    let args_ok = if al_truthy(&(head(xac_validate_args("")))) {
        if al_truthy(&(head(xac_validate_args("  ")))) {
            if al_truthy(&(head(xac_validate_args("; comment")))) {
                if al_truthy(&(head(xac_validate_args("()")))) {
                    if al_truthy(&(head(xac_validate_args("(|a b| 2.5) ; comment")))) {
                        (
                            (head(xac_validate_args("(42) (43)"))).is_none() &&
                            (
                                (head(xac_validate_args("(42) tail"))).is_none() &&
                                (head(xac_validate_args("(42 . 43)"))).is_none()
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
    let cp = xac_rc_corpus_path();
    let e2 = (if cp.is_none() { None } else { xac_rc_check(read_file(cp)) });
    let e3 = if (al_truthy(&(xac_rc_must_parse_p())) && al_truthy(&(xac_rc_form_count_ok_p()))) {
        None
    } else {
        "agreed reader syntax or whitespace bytes not accepted"
    };
    let b_ok = {
        let b1 = xac_concat_pair_contents_loop(vec![
            cons("a.aln", "(module a (export f) (def f () 1))"),
            cons("b.aln", "#!/usr/bin/env alien\n(import a)\n(def main () (a/f))")
        ], None);
        let p1 = xa_try(
            (|| {
                parse_lisp(b1)
            })
        );
        let b2 = xac_concat_pair_contents_loop(vec![cons("a.aln", "#!/bin/sh\n#!/not-a-shebang\n(a)")], None);
        let p2 = xa_try(
            (|| {
                parse_lisp(b2)
            })
        );
        (
            al_eq(al_at(p1, 0), sym("ok")) &&
            (((al_at(p1, 1)).len() == 3) && (al_eq(al_at(p2, 0), sym("ok")) && ((al_at(p2, 1)).len() == 2)))
        )
    };
    let dup_ok = {
        let f1 = tail(xac_parse_lisp("(def (gid a) ((x a)) -> a x)"));
        let f2 = tail(xac_parse_lisp("(def (gid a) ((x a)) -> a x)"));
        let s1 = xac_dup_scan_forms(f1, "a.aln", HashMap::new(), None);
        let r2 = (if mapp(s1) { xac_dup_scan_forms(f2, "b.aln", s1, None) } else { "" });
        (stringp(r2) && (string_find(r2, "Duplicate definition of gid", 0) >= 0))
    };
    if cp.is_none() {
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
    } else {
        print(concat((if e2.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-corpus ", cp, (if e2.is_none() { "" } else { concat(": ", e2) })));
    }
    print(concat((if e1.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-snippets", (if e1.is_none() { "" } else { concat(": ", e1) })));
    print(concat((if e3.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-agreed-syntax", (if e3.is_none() { "" } else { concat(": ", e3) })));
    print(concat((if al_truthy(&(imp_ok)) { "[PASS] " } else { "[FAIL] " }), "import-prescan sees import after |...| tokens"));
    print(concat((if al_truthy(&(b_ok)) { "[PASS] " } else { "[FAIL] " }), "bundle-concat strips per-file byte-0 shebangs safely"));
    print(concat((if al_truthy(&(args_ok)) { "[PASS] " } else { "[FAIL] " }), "--args accepts one proper list"));
    print(concat((if al_truthy(&(dup_ok)) { "[PASS] " } else { "[FAIL] " }), "dup-scan detects cross-file generic (def (f a) ...) duplicates"));
    if (e1.is_none() &&
        e2.is_none() &&
        e3.is_none() &&
        al_truthy(&(imp_ok)) &&
        al_truthy(&(b_ok)) &&
        al_truthy(&(args_ok)) &&
        al_truthy(&(dup_ok))) {
        0
    } else {
        1
    }
}

/// Reject --strict-types when combined with --no-typecheck or with non-compiling modes.
pub fn xac_strict_types_conflict_err(opts: XacOpts) -> Val {
    if opts.get("strict-types").is_none() {
        None
    } else if al_truthy(&(opts.get("no-typecheck"))) {
        cons("cli", "--strict-types cannot be combined with --no-typecheck")
    } else if al_truthy(&(opts.get("lean"))) {
        cons("lean", "--lean cannot be combined with --strict-types")
    } else if (!opts.get("render").is_none()) {
        cons("render", "--render cannot be combined with --strict-types")
    } else if al_truthy(&(opts.get("daemon-start"))) {
        cons(
            "daemon-start",
            "--daemon-start cannot be combined with --strict-types (pass --strict-types per request on --fast or --eval-fast)"
        )
    } else if al_truthy(&(opts.get("daemon-stop"))) {
        cons("daemon-stop", "--daemon-stop cannot be combined with --strict-types")
    } else if al_truthy(&(opts.get("daemon-status"))) {
        cons("daemon-status", "--daemon-status cannot be combined with --strict-types")
    } else if (!opts.get("setup-git-diff").is_none()) {
        cons("setup-git-diff", "--setup-git-diff cannot be combined with --strict-types")
    } else if al_truthy(&(opts.get("reader-self-test"))) {
        cons("cli", "--reader-self-test cannot be combined with --strict-types")
    } else if ((!opts.get("assemble").is_none()) && (!al_truthy(&(xac_has_action_after_assemble(opts))))) {
        cons("assemble", "--assemble cannot be combined with --strict-types")
    } else {
        None
    }
}

/// Map a stock ACR compile entry onto its `--acr-rt-qos` variant (mirrors xa-acr-rt-qos-entry in
/// src/xa_acr_driver.aln), so the flag swaps exactly the compiler `--call` target and nothing else.
pub fn xac_acr_rt_qos_entry(base: String) -> String {
    if (base == "xa-acr-compile-elf-packed") {
        "xa-acr-compile-elf-rt-qos-packed"
    } else if (base == "xa-acr-compile-elf-o2-packed") {
        "xa-acr-compile-elf-o2-rt-qos-packed"
    } else if (base == "xa-acr-compile-elf-coop-packed") {
        "xa-acr-compile-elf-coop-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-packed") {
        "xa-acr-compile-a64-elf-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-o2-packed") {
        "xa-acr-compile-a64-elf-o2-rt-qos-packed"
    } else if (base == "xa-acr-compile-a64-elf-coop-packed") {
        "xa-acr-compile-a64-elf-coop-rt-qos-packed"
    } else {
        panic!("{}", concat("--acr-rt-qos: no rt-qos variant of ", base));
    }
}

/// Reject invalid --acr option combinations and ACR-only flags used without --acr.
pub fn xac_acr_conflict_err(opts: XacOpts) -> Val {
    if opts.get("acr").is_none() {
        if al_truthy(&(opts.get("acr-coop"))) {
            cons("cli", "--acr-coop requires --acr (or --runtime acr)")
        } else if al_truthy(&(opts.get("acr-rt-qos"))) {
            cons("cli", "--acr-rt-qos requires --acr (or --runtime acr)")
        } else if (!opts.get("acr-workers").is_none()) {
            cons("cli", "--acr-workers requires --acr (or --runtime acr)")
        } else if al_truthy(&(opts.get("no-actor-fastpath"))) {
            cons("cli", "--no-actor-fastpath requires --acr (or --runtime acr)")
        } else {
            None
        }
    } else if (al_truthy(&(xac_acr_obj_target_p(opts))) && (!al_truthy(&(xac_obj_mode_p(opts))))) {
        cons(
            "compile",
            concat("--acr on ", opts.get("target"), " builds ", xac_acr_obj_kind(opts), " object: use --out-obj (or --link-*)")
        )
    } else if (al_truthy(&(xac_acr_obj_target_p(opts))) &&
        (al_truthy(&(opts.get("acr-coop"))) || al_truthy(&(opts.get("acr-rt-qos"))))) {
        cons(
            "compile",
            concat("--acr-coop and --acr-rt-qos are not supported for ", opts.get("target"), " ACR objects")
        )
    } else if (al_truthy(&(xac_acr_obj_target_p(opts))) &&
        ((!opts.get("acr-workers").is_none()) || al_truthy(&(opts.get("no-actor-fastpath"))))) {
        cons(
            "cli",
            "--acr-workers / --no-actor-fastpath apply to --acr runs; set ALIEN_ACR_WORKERS in the host process"
        )
    } else if (al_truthy(&(xac_acr_obj_target_p(opts))) &&
        ((!opts.get("manifest").is_none()) ||
            (!opts.get("minos").is_none()) ||
            (!opts.get("sdk-version").is_none()))) {
        cons(
            "compile",
            concat("--acr on ", opts.get("target"), " supports only --file, --lib, --lib-prefix, --emit-header, --emit-modulemap, --gc-size and", " -O2")
        )
    } else if (al_truthy(&(xac_acr_obj_target_p(opts))) &&
        (al_truthy(&(opts.get("strict-types"))) || al_truthy(&(opts.get("no-typecheck"))))) {
        cons(
            "compile",
            concat("--acr on ", opts.get("target"), " does not support --strict-types or --no-typecheck")
        )
    } else if ((!al_truthy(&(xac_acr_obj_target_p(opts)))) && (!al_truthy(&(xac_elf_exe_target_p(opts))))) {
        cons(
            "compile",
            concat("--acr is not supported on ", opts.get("target"), " (ACR targets: x86-64-linux, aarch64-linux, and Apple / Android --out-obj objects)")
        )
    } else if ((!al_truthy(&(xac_acr_obj_target_p(opts)))) &&
        (al_truthy(&(xac_obj_mode_p(opts))) || al_truthy(&(opts.get("lib"))))) {
        cons("compile", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
    } else if (al_truthy(&(opts.get("acr-coop"))) && al_truthy(&(opts.get("o2")))) {
        cons("compile", "--acr-coop cannot be combined with -O2")
    } else if (!opts.get("jit-aln").is_none()) {
        cons("cli", "--acr cannot be combined with --jit-aln")
    } else if (al_truthy(&(opts.get("sandbox"))) || al_truthy(&(opts.get("safe-jit")))) {
        cons("cli", "--acr cannot be combined with --sandbox or --safe-jit")
    } else if al_truthy(&(opts.get("fast"))) {
        cons("compile", "--acr cannot be combined with --fast")
    } else if (al_truthy(&(opts.get("xao-cache"))) || al_truthy(&(opts.get("auto-xao")))) {
        cons("compile", "--acr cannot be combined with --xao-cache or --auto-xao")
    } else if (!opts.get("eval-fast").is_none()) {
        cons("cli", "--acr cannot be combined with --eval-fast")
    } else if (al_truthy(&(opts.get("compile-daemon"))) ||
        al_truthy(&(opts.get("daemon-start"))) ||
        al_truthy(&(opts.get("daemon-stop"))) ||
        al_truthy(&(opts.get("daemon-status")))) {
        cons("cli", "--acr cannot be combined with daemon modes")
    } else if (al_truthy(&(opts.get("verify"))) ||
        al_truthy(&(opts.get("verify-native"))) ||
        al_truthy(&(opts.get("lean"))) ||
        (!opts.get("render").is_none()) ||
        al_truthy(&(opts.get("fmt"))) ||
        al_truthy(&(opts.get("expand-macros"))) ||
        al_truthy(&(opts.get("emit-air"))) ||
        al_truthy(&(opts.get("emit-air-l"))) ||
        (!opts.get("setup-git-diff").is_none()) ||
        al_truthy(&(opts.get("reader-self-test")))) {
        cons("cli", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
    } else if ((!opts.get("caps").is_none()) && (!(opts.get("caps") == "all"))) {
        cons(
            "compile",
            concat("--acr does not support --caps ", opts.get("caps"), " (ACR builds are not capability-restricted; omit --caps or use --caps all)")
        )
    } else if al_truthy(&(opts.get("check-contracts"))) {
        cons("compile", "--acr does not support --check-contracts")
    } else if (!opts.get("trace").is_none()) {
        cons("compile", "--acr does not support --trace")
    } else if al_truthy(&(opts.get("profile"))) {
        cons(
            "compile",
            if al_truthy(&(opts.get("profile-json"))) {
                "--acr does not support --profile-json"
            } else {
                "--acr does not support --profile"
            }
        )
    } else {
        None
    }
}

/// Name the batch-compile, daemon-control or warm-eval mode selected in opts (the CLI stage label), or nil.
pub fn xac_daemon_like_mode(opts: XacOpts) -> Val {
    if al_truthy(&(opts.get("compile-daemon"))) {
        "compile-daemon"
    } else if al_truthy(&(opts.get("daemon-start"))) {
        "daemon-start"
    } else if al_truthy(&(opts.get("daemon-stop"))) {
        "daemon-stop"
    } else if al_truthy(&(opts.get("daemon-status"))) {
        "daemon-status"
    } else if (!opts.get("eval-fast").is_none()) {
        "eval-fast"
    } else {
        None
    }
}

/// First per-build flag in opts that mode cannot honor, as it would be spelled on the command line, or nil:
/// `--compile-daemon` serves every batch request with the default packed x86-64 `-O1` shaken build and all capabilities,
/// the daemon controls build nothing, and `--eval-fast` runs in the daemon's sandboxed eval worker (which validates
/// `--caps` itself).
pub fn xac_daemon_dropped_flag(opts: XacOpts, mode: String) -> Val {
    let caps = opts.get("caps");
    if ((!caps.is_none()) && (!(mode == "eval-fast")) && (!(caps == "all"))) {
        concat("--caps ", caps)
    } else if al_truthy(&(opts.get("check-contracts"))) {
        "--check-contracts"
    } else if (!opts.get("trace").is_none()) {
        "--trace"
    } else if al_truthy(&(opts.get("profile"))) {
        if al_truthy(&(opts.get("profile-json"))) {
            "--profile-json"
        } else {
            "--profile"
        }
    } else if al_truthy(&(opts.get("o2"))) {
        "-O2"
    } else if al_truthy(&(xac_non_x64_target_p(opts))) {
        concat("--target ", opts.get("target"))
    } else if al_truthy(&(opts.get("no-shake"))) {
        "--no-shake"
    } else if (al_truthy(&(opts.get("shake"))) && (!(mode == "compile-daemon"))) {
        "--shake"
    } else {
        None
    }
}

/// Fail closed instead of silently dropping a capability restriction, contract checks, tracing, profiling, -O2, an
/// AArch64 target or a shake setting that the batch compile daemon, the daemon controls or `--eval-fast` cannot apply.
pub fn xac_daemon_flags_conflict_err(opts: XacOpts) -> Val {
    let mode = xac_daemon_like_mode(opts);
    let bad = (if mode.is_none() { None } else { xac_daemon_dropped_flag(opts, mode) });
    if bad.is_none() {
        None
    } else if (mode == "compile-daemon") {
        cons(
            mode,
            concat("--compile-daemon does not support ", bad, " (batch requests always build the default x86-64 -O1 binary with all capabilities)")
        )
    } else if (mode == "eval-fast") {
        cons(mode, concat("--eval-fast does not support ", bad))
    } else {
        cons(
            mode,
            concat("--", mode, " does not support ", bad, " (pass build flags per request on --fast)")
        )
    }
}

/// Reject --no-typecheck in verification, extraction, rendering, daemon-control, and non-compiling modes.
pub fn xac_no_typecheck_conflict_err(opts: XacOpts) -> Val {
    if opts.get("no-typecheck").is_none() {
        None
    } else if al_truthy(&(opts.get("verify"))) {
        cons(
            "verify",
            "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)"
        )
    } else if al_truthy(&(opts.get("lean"))) {
        cons(
            "lean",
            "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)"
        )
    } else if (!opts.get("render").is_none()) {
        cons("render", "--render cannot be combined with --no-typecheck")
    } else if al_truthy(&(opts.get("daemon-start"))) {
        cons(
            "daemon-start",
            "--daemon-start cannot be combined with --no-typecheck (pass --no-typecheck per request on --fast or --eval-fast)"
        )
    } else if al_truthy(&(opts.get("daemon-stop"))) {
        cons("daemon-stop", "--daemon-stop cannot be combined with --no-typecheck")
    } else if al_truthy(&(opts.get("daemon-status"))) {
        cons("daemon-status", "--daemon-status cannot be combined with --no-typecheck")
    } else if (!opts.get("setup-git-diff").is_none()) {
        cons("setup-git-diff", "--setup-git-diff cannot be combined with --no-typecheck")
    } else if al_truthy(&(opts.get("reader-self-test"))) {
        cons("cli", "--reader-self-test cannot be combined with --no-typecheck")
    } else if ((!opts.get("assemble").is_none()) && (!al_truthy(&(xac_has_action_after_assemble(opts))))) {
        cons("assemble", "--assemble cannot be combined with --no-typecheck")
    } else {
        None
    }
}

/// Count how many mutually exclusive primary build output flags are set in opts.
pub fn xac_output_mode_count(opts: XacOpts) -> i64 {
    al_wrap(((if (!opts.get("bin").is_none()) { 1 } else { 0 }) + al_wrap(((if (!opts.get("out-obj").is_none()) { 1 } else { 0 }) + al_wrap(((if (!opts.get("link-exe").is_none()) { 1 } else { 0 }) + al_wrap(((if (!opts.get("link-shared").is_none()) { 1 } else { 0 }) + (if (!opts.get("link-staticlib").is_none()) { 1 } else { 0 })))))))))
}

/// Return the first active multi-target/object/link flag name in opts, or nil if none is set.
pub fn xac_first_mt_flag(opts: XacOpts) -> Val {
    if (!opts.get("out-obj").is_none()) {
        "--out-obj"
    } else if (!opts.get("link-exe").is_none()) {
        "--link-exe"
    } else if (!opts.get("link-shared").is_none()) {
        "--link-shared"
    } else if (!opts.get("link-staticlib").is_none()) {
        "--link-staticlib"
    } else if al_truthy(&(opts.get("lib"))) {
        "--lib"
    } else if (!opts.get("lib-prefix").is_none()) {
        "--lib-prefix"
    } else if (!opts.get("emit-header").is_none()) {
        "--emit-header"
    } else if (!opts.get("emit-modulemap").is_none()) {
        "--emit-modulemap"
    } else if (!opts.get("android-api").is_none()) {
        "--android-api"
    } else if (!opts.get("minos").is_none()) {
        "--minos"
    } else if (!opts.get("sdk-version").is_none()) {
        "--sdk-version"
    } else if (!opts.get("link-libs-rev").is_none()) {
        "--link-lib"
    } else if (!opts.get("link-dirs-rev").is_none()) {
        "--link-dir"
    } else {
        None
    }
}

/// Return the active non-compile mode flag name for conflict diagnostics, or nil.
pub fn xac_active_non_compile_flag(opts: XacOpts) -> Val {
    if al_truthy(&(opts.get("emit-air"))) {
        "--emit-air"
    } else if al_truthy(&(opts.get("emit-air-l"))) {
        "--emit-air-l"
    } else if al_truthy(&(opts.get("lean"))) {
        "--lean"
    } else if (!opts.get("render").is_none()) {
        "--render"
    } else if al_truthy(&(opts.get("fmt"))) {
        "--fmt"
    } else if al_truthy(&(opts.get("verify"))) {
        "--verify"
    } else if al_truthy(&(opts.get("verify-native"))) {
        "--verify-native"
    } else if al_truthy(&(opts.get("expand-macros"))) {
        "--expand-macros"
    } else if (!opts.get("jit-aln").is_none()) {
        "--jit-aln"
    } else if al_truthy(&(opts.get("compile-daemon"))) {
        "--compile-daemon"
    } else if al_truthy(&(opts.get("daemon-start"))) {
        "--daemon-start"
    } else if al_truthy(&(opts.get("daemon-stop"))) {
        "--daemon-stop"
    } else if al_truthy(&(opts.get("daemon-status"))) {
        "--daemon-status"
    } else if (!opts.get("eval-fast").is_none()) {
        "--eval-fast"
    } else if (!opts.get("setup-git-diff").is_none()) {
        "--setup-git-diff"
    } else if al_truthy(&(opts.get("reader-self-test"))) {
        "--reader-self-test"
    } else {
        None
    }
}

/// Validate multi-target, --out-obj, --lib, Apple version, and --link-* flag combinations fail-closed.
// !caps: !exec
pub fn xac_mt_conflict_err(opts: XacOpts) -> Val {
    let apple = xac_apple_target_p(opts);
    let ios = xac_ios_target_p(opts);
    let tgt = xac_target_name(opts);
    let nc_flag = xac_active_non_compile_flag(opts);
    let mt_flag = xac_first_mt_flag(opts);
    let wasm = xac_wasm_target_p(opts);
    let xtgt = al_or(xac_android_target_p(opts), || al_or(xac_windows_target_p(opts), || wasm));
    if (al_truthy(&(apple)) && al_truthy(&(opts.get("safe-jit")))) {
        cons("jit", concat("--safe-jit is not supported on ", tgt))
    } else if (al_truthy(&(apple)) && al_truthy(&(opts.get("sandbox")))) {
        cons("jit", concat("--sandbox is not supported on ", tgt))
    } else if (al_truthy(&(apple)) && (!opts.get("jit-aln").is_none())) {
        cons("jit", concat("--jit-aln is not supported on ", tgt))
    } else if (al_truthy(&(xtgt)) && al_truthy(&(opts.get("safe-jit")))) {
        cons("jit", concat("--safe-jit is not supported on ", tgt))
    } else if (al_truthy(&(xtgt)) && al_truthy(&(opts.get("sandbox")))) {
        cons("jit", concat("--sandbox is not supported on ", tgt))
    } else if (al_truthy(&(xtgt)) && (!opts.get("jit-aln").is_none())) {
        cons("jit", concat("--jit-aln is not supported on ", tgt))
    } else if ((!nc_flag.is_none()) && (!mt_flag.is_none())) {
        cons("cli", concat(mt_flag, " cannot be combined with ", nc_flag))
    } else if ((!al_truthy(&(xac_elf_exe_target_p(opts)))) && (!opts.get("bin").is_none())) {
        cons("compile", concat("--out-elf is not supported on ", tgt, " (", xac_obj_only_hint(opts), ")"))
    } else if (al_truthy(&(wasm)) && (!xac_link_mode(opts).is_none())) {
        cons(
            "compile",
            concat("--", xac_link_mode(opts), " is not supported on ", tgt, " (wasm32 has no native link step; the --out-obj <path.wasm> module is the final artifact)")
        )
    } else if (al_truthy(&(xtgt)) && (!al_truthy(&(ios))) && (!opts.get("run").is_none())) {
        cons(
            "run",
            concat("--run is not supported on ", tgt, " (cross-compiled artifact; run it on the target host)")
        )
    } else if ((!opts.get("android-api").is_none()) && (!al_truthy(&(xac_android_target_p(opts))))) {
        cons(
            "cli",
            concat("--android-api is only supported on Android targets (aarch64-linux-android, x86-64-linux-android); got ", tgt)
        )
    } else if ((!opts.get("emit-modulemap").is_none()) && opts.get("emit-header").is_none()) {
        cons("cli", "--emit-modulemap requires --emit-header <path>")
    } else if (al_truthy(&(ios)) && (!opts.get("link-exe").is_none())) {
        cons(
            "compile",
            concat("--link-exe is not supported on ", tgt, " (iOS targets are library-only; use --out-obj or --link-staticlib)")
        )
    } else if (al_truthy(&(ios)) && (!opts.get("run").is_none())) {
        cons("run", concat("--run is not supported on ", tgt, " (iOS targets are library-only)"))
    } else if (al_truthy(&(xac_darwin_target_p(opts))) &&
        (!opts.get("run").is_none()) &&
        (!al_truthy(&(xac_host_darwin_p())))) {
        cons("run", "--run on aarch64-apple-darwin is not supported on a non-Darwin host")
    } else if ((!opts.get("minos").is_none()) && (!al_truthy(&(apple)))) {
        cons(
            "cli",
            concat("--minos is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got ", tgt)
        )
    } else if ((!opts.get("sdk-version").is_none()) && (!al_truthy(&(apple)))) {
        cons(
            "cli",
            concat("--sdk-version is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got ", tgt)
        )
    } else if ((!opts.get("out-obj").is_none()) && (!opts.get("bin").is_none())) {
        cons("cli", "--out-obj cannot be combined with --out-elf/--bin")
    } else if (xac_output_mode_count(opts) > 1) {
        cons(
            "cli",
            "--out-elf/--bin, --out-obj, --link-exe, --link-shared, and --link-staticlib are mutually exclusive"
        )
    } else if (al_truthy(&(opts.get("lib"))) && (!opts.get("bin").is_none())) {
        cons(
            "cli",
            "--lib cannot be combined with --out-elf (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
        )
    } else if (al_truthy(&(opts.get("lib"))) && (!opts.get("link-exe").is_none())) {
        cons(
            "cli",
            "--lib cannot be combined with --link-exe (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
        )
    } else if (al_truthy(&(opts.get("lib"))) && (!al_truthy(&(xac_obj_mode_p(opts))))) {
        cons("cli", "--lib requires --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>")
    } else if ((!opts.get("lib-prefix").is_none()) && (!al_truthy(&(xac_effective_lib_p(opts))))) {
        cons("cli", "--lib-prefix requires --lib (or --link-shared/--link-staticlib, or an iOS target)")
    } else if ((!opts.get("emit-header").is_none()) && (!al_truthy(&(xac_obj_mode_p(opts))))) {
        cons("cli", "--emit-header requires --out-obj, --link-exe, --link-shared, or --link-staticlib")
    } else if (((!opts.get("link-libs-rev").is_none()) || (!opts.get("link-dirs-rev").is_none())) &&
        opts.get("link-exe").is_none() &&
        opts.get("link-shared").is_none()) {
        cons("cli", "--link-lib and --link-dir require --link-exe or --link-shared")
    } else if ((!opts.get("run").is_none()) &&
        ((!opts.get("out-obj").is_none()) ||
            (!opts.get("link-shared").is_none()) ||
            (!opts.get("link-staticlib").is_none()) ||
            al_truthy(&(opts.get("lib"))))) {
        cons("cli", "--run cannot be combined with --out-obj, --lib, --link-shared, or --link-staticlib")
    } else if (((!opts.get("xao-cache").is_none()) || al_truthy(&(opts.get("auto-xao")))) &&
        (al_truthy(&(xac_obj_mode_p(opts))) || (!al_truthy(&(xac_elf_exe_target_p(opts)))))) {
        cons(
            "compile",
            "--xao-cache/--auto-xao only supports Linux ELF builds (not --out-obj, --link-*, or Apple/Android/Windows/wasm32 targets)"
        )
    } else if ((!al_truthy(&(xac_elf_exe_target_p(opts)))) &&
        nc_flag.is_none() &&
        (!al_truthy(&(xac_obj_mode_p(opts)))) &&
        ((!opts.get("file").is_none()) || (!opts.get("manifest").is_none()))) {
        cons("compile", concat("--out-elf is not supported on ", tgt, " (", xac_obj_only_hint(opts), ")"))
    } else {
        None
    }
}

/// Exported standalone xa_cli entrypoint: handle internal daemon RPC worker, parse/validate args, snapshot streams, and dispatch.
// !caps: (!io !fs !net !exec !try)
pub fn xa_cli_main() -> i64 {
    let t0 = sys_time_ns();
    let argv = sys_argv();
    let argv0 = al_list_head_or(argv, "");
    let args = (if argv.is_none() { None } else { tail(argv) });
    let self_dir = argv0;
    if (head(args) == "--internal-daemon-rpc") {
        let ms = xac_parse_uint(nth(2, args));
        if ((!head(tail(args)).is_none()) && al_truthy(&(ms)) && (ms >= 1) && (ms <= 60000)) {
            xac_ux_rpc_worker(head(tail(args)), ms, (al_list_head_or(tail(tail(tail(args))), None) == "pipe"))
        } else {
            1
        }
    } else if args.is_none() {
        xac_err("no arguments given (use --help for usage)")
    } else {
        xac_let_ok_with(e(
            if al_truthy(&(xac_list_contains_p(args, "--json"))) {
                xac_emit_json_err("cli", e, 1, t0)
            } else {
                xac_err(e)
            }
        ), (opts00(xac_host_darwin_result(xac_parse_args_loop(args, xac_default_opts()))))(_args(xac_validate_args(opts00.get("args")))), {
            let opts0 = if (opts00.get("a64-lse").is_none() && (xac_getenv("ALIEN_A64_LSE") == "1")) {
                map_put(opts00, "a64-lse", true)
            } else {
                opts00
            };
            let source_output_err = xac_source_output_conflict_err(opts0);
            let pre_err = (if al_truthy(&(opts0.get("help"))) { None } else { (if (al_truthy(&(opts0.get("strict-types"))) && al_truthy(&(opts0.get("no-typecheck")))) { cons("cli", "--strict-types cannot be combined with --no-typecheck") } else { (if al_truthy(&(source_output_err)) { cons("cli", source_output_err) } else { (if (al_truthy(&(opts0.get("native"))) &&
                opts0.get("verify").is_none() &&
                opts0.get("verify-native").is_none()) { cons("cli", "--native is only valid with --verify (use --verify --native or --verify-native)") } else { (if (al_truthy(&(opts0.get("verify-native"))) ||
                (al_truthy(&(opts0.get("verify"))) && al_truthy(&(opts0.get("native"))))) { {
                let ce = xac_verify_native_conflict_err(opts0);
                if ce.is_none() {
                    None
                } else {
                    cons("verify-native", ce)
                }
            } } else { (if (!xac_strict_types_conflict_err(opts0).is_none()) { xac_strict_types_conflict_err(opts0) } else { (if (!xac_acr_conflict_err(opts0).is_none()) { xac_acr_conflict_err(opts0) } else { (if (!xac_daemon_flags_conflict_err(opts0).is_none()) { xac_daemon_flags_conflict_err(opts0) } else { (if (!xac_no_typecheck_conflict_err(opts0).is_none()) { xac_no_typecheck_conflict_err(opts0) } else { (if (!xac_fmt_only_opt_err(opts0).is_none()) { cons("cli", xac_fmt_only_opt_err(opts0)) } else { (if al_truthy(&(opts0.get("fmt"))) { {
                let ce = xac_fmt_conflict_err(opts0);
                if ce.is_none() {
                    None
                } else {
                    cons("fmt", ce)
                }
            } } else { (if al_truthy(&(opts0.get("expand-macros"))) { {
                let ce = xac_expand_macros_conflict_err(opts0);
                if ce.is_none() {
                    None
                } else {
                    cons("expand-macros", ce)
                }
            } } else { (if (al_truthy(&(opts0.get("emit-air"))) || al_truthy(&(opts0.get("emit-air-l")))) { {
                let ce = xac_emit_air_conflict_err(opts0);
                if ce.is_none() {
                    None
                } else {
                    cons((if al_truthy(&(opts0.get("emit-air-l"))) { "emit-air-l" } else { "emit-air" }), ce)
                }
            } } else { (if (!xac_mt_conflict_err(opts0).is_none()) { xac_mt_conflict_err(opts0) } else { None }) }) }) }) }) }) }) }) }) }) }) }) }) });
            if (!pre_err.is_none()) {
                xac_err_opts(opts0, head(pre_err), tail(pre_err), 1, t0)
            } else {
                let mres = xac_mat_keys(if al_truthy(&(opts0.get("fmt-in-place"))) {
                    vec!["file-arg", "aln-file-arg", "jit-aln"]
                } else {
                    vec!["file", "file-arg", "aln-file-arg", "jit-aln"]
                }, opts0, None);
                if head(mres).is_none() {
                    let rc = xac_err_opts(opts0, "cli", head(tail(mres)), 1, t0);
                    xac_rm_temp_dir(tail(tail(mres)));
                    rc
                } else {
                    let mp = tail(mres);
                    let rc = xac_dispatch_st(al_at(mp, 0), self_dir, t0, al_at(mp, 2));
                    xac_rm_temp_dir(al_at(mp, 1));
                    rc
                }
            }
        })
    }
}

