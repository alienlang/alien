// [Alien pure view (rust) | 174 fns, 0 structs | 53 effectful]
// effects: sys-exec=7, io=6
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

/// Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
// macro
pub fn xar_let_ok(bnds: Val, body: Val) -> Val {
    if bnds.is_none() {
        if tail(body).is_none() {
            head(body)
        } else {
            vec![sym("progn"), unquote_splicing(body)]
        }
    } else {
        let b = head(bnds);
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], sym("res#"), vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xar-let-ok"), tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Result binder invoking custom error handler (evar ebody) on (nil . err).
// macro
pub fn xar_let_ok_with(err_spec: Val, bnds: Val, body: Val) -> Val {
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
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("null"), vec![sym("car"), sym("res#")]], vec![sym("let"), vec![vec![evar, vec![sym("cdr"), sym("res#")]]], ebody], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xar-let-ok-with"), err_spec, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
// macro
pub fn xar_let_err_with(err_spec: Val, bnds: Val, body: Val) -> Val {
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
        vec![sym("let"), vec![vec![sym("res#"), nth(1, b)]], vec![sym("if"), vec![sym("eq"), vec![sym("car"), sym("res#")], vec![sym("quote"), sym("err")]], vec![sym("let"), vec![vec![evar, vec![sym("cdr"), sym("res#")]]], ebody], vec![sym("let"), vec![vec![head(b), vec![sym("cdr"), sym("res#")]]], vec![sym("xar-let-err-with"), err_spec, tail(bnds), unquote_splicing(body)]]]]
    }
}

/// Run a child alien-run with the shared BASE command prefix followed by the given arguments.
// macro
pub fn xar_m_st_run(base: Val, args: Val) -> Val {
    vec![sym("xar-st-exec"), vec![sym("append"), base, vec![sym("list"), unquote_splicing(args)]]]
}

/// True when a child run exited 0.
// macro
pub fn xar_m_rc0(r: Val) -> Val {
    vec![sym("fx="), vec![sym("vec-get-or"), r, 0, 1], 0]
}

/// True when a child run exited 0 and printed exactly OUT on stdout.
// macro
pub fn xar_m_ok_out(r: Val, out: Val) -> Val {
    vec![sym("and"), vec![sym("fx="), vec![sym("vec-get-or"), r, 0, 1], 0], vec![sym("equal"), vec![sym("vec-get-or"), r, 1, ""], out]]
}

/// True when a child run failed with a nonzero exit and its stderr mentions SUB.
// macro
pub fn xar_m_fail_has(r: Val, sub: Val) -> Val {
    vec![sym("and"), vec![sym("not"), vec![sym("fx="), vec![sym("vec-get-or"), r, 0, 0], 0]], vec![sym("xar-str-contains-p"), vec![sym("vec-get-or"), r, 2, ""], sub]]
}

/// Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared).
// macro
pub fn xar_m_st_run_in(dir: Val, base: Val, args: Val) -> Val {
    vec![sym("xar-st-exec"), vec![sym("append"), vec![sym("list"), "/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", dir], base, vec![sym("list"), unquote_splicing(args)]]]
}

/// A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path).
// macro
pub fn xar_m_out1(r: Val) -> Val {
    vec![sym("xar-strip-one-nl"), vec![sym("vec-get-or"), r, 1, ""]]
}

/// True when every listed child run failed with a nonzero exit and mentions SUB on stderr.
// macro
pub fn xar_m_all_fail_has(sub: Val, rs: Val) -> Val {
    if tail(rs).is_none() {
        vec![sym("xar-m-fail-has"), head(rs), sub]
    } else {
        vec![sym("and"), vec![sym("xar-m-fail-has"), head(rs), sub], vec![sym("xar-m-all-fail-has"), sub, unquote_splicing(tail(rs))]]
    }
}

/// Render a child run's exit code (-1 when absent) for failure diagnostics.
// macro
pub fn xar_m_rc_str(r: Val) -> Val {
    vec![sym("str"), vec![sym("vec-get-or"), r, 0, -1]]
}

/// List of strings (CLI arguments, path segments, module names).
pub type XarStrList = Vec<String>;

/// CLI option map storing boolean flags, optional string paths, and forwarded arg lists.
pub type XarOpts = HashMap<String, Val>;

/// Set of string names backed by a bool-valued map.
pub type XarStrSet = HashMap<String, bool>;

/// Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure.
pub type XarResult = (bool, Val);

/// Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil).
pub type XarTagResult = (Symbol, Val);

/// Tagged tuple vector returned by compilation or self-test helpers.
pub type XarVecRes = Vec<Val>;

/// Build an internal shell command without inherited Bash options.
pub fn xar_shell_argv(args: XarStrList) -> XarStrList {
    append(vec!["env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"], args)
}

/// Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline.
// !caps: (!io !try)
pub fn xar_write_stdout(s: String) -> Val {
    if (s.len() == 0) {
        None
    } else {
        let _r = xa_try(
            (|| {
                write_stdout(s)
            })
        );
        None
    }
}

/// Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers.
pub fn xar_safe_sh_argv(script: String, args: XarStrList) -> XarStrList {
    cons(
        "/usr/bin/env",
        cons(
            "-u",
            cons("SHELLOPTS", cons("-u", cons("BASHOPTS", cons("/bin/sh", cons("-c", cons(script, args))))))
        )
    )
}

/// Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated).
// !caps: (!io !fs-ro !exec !try)
pub fn xar_print_err_raw(s: String, n: i64) -> Val {
    if (al_at(s, al_wrap((n - 1))) == 10) {
        print_err((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        let cat_bin = (if al_truthy(&(xar_executable_p("/usr/bin/cat"))) { "/usr/bin/cat" } else { "/bin/cat" });
        let cmd = xar_shell_argv(vec![concat("exec ", cat_bin, " >&2")]);
        let sp = xa_try(
            (|| {
                proc_spawn(cmd)
            })
        );
        if (!(al_eq(al_at(sp, 0), sym("ok")))) {
            print_err(s)
        } else {
            let h = al_at(sp, 1);
            let wr = xa_try(
                (|| {
                    proc_write(h, s);
                    proc_write(h, None);
                    true
                })
            );
            let _cl = if al_eq(al_at(wr, 0), sym("ok")) {
                None
            } else {
                xa_try(
                    (|| {
                        proc_write(h, None)
                    })
                )
            };
            let wt = xa_try(
                (|| {
                    proc_wait(h)
                })
            );
            if (al_eq(al_at(wr, 0), sym("ok")) && al_eq(al_at(wt, 0), sym("ok")) && (al_at(wt, 1) == 0)) {
                None
            } else {
                print_err(s)
            }
        }
    }
}

/// Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_write_stderr(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if (!xar_try_stat("/dev/stderr").is_none()) {
        xar_print_err_raw(s, n)
    } else {
        xar_write_stdout(s)
    }
}

/// Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_forward_io(out: String, err: String) -> Val {
    xar_write_stdout(out);
    xar_write_stderr(err);
    None
}

/// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
pub fn xar_norm_rc(rc: i64) -> i64 {
    if (rc < 0) {
        al_wrap((128 + al_wrap((0 - rc))))
    } else {
        rc
    }
}

/// Print an alien-run error line to stderr and return the requested process exit code.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_err(msg: String, code: i64) -> i64 {
    xar_write_stderr(concat("alien-run: error: ", msg, "\n"));
    code
}

/// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
pub fn xar_hex_nibble(v: i64) -> String {
    if (v < 10) {
        bytes_byte(al_wrap((48 + v)))
    } else {
        bytes_byte(al_wrap((87 + v)))
    }
}

/// Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid.
pub fn xar_hex_val(c: Val) -> Val {
    if ((c >= 48) && (c <= 57)) {
        al_wrap((c - 48))
    } else if ((c >= 97) && (c <= 102)) {
        al_wrap((c - 87))
    } else {
        -1
    }
}

/// Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
pub fn xar_bytes_to_hex_loop(b: String, i: i64, n: i64, acc: XarStrList) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(b, i);
        xar_bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(xar_hex_nibble((c & 15)), cons(xar_hex_nibble(((c >> 4) & 15)), acc)))
    }
}

/// Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
pub fn xar_sha256_hex(s: String) -> String {
    let raw = sha256(s);
    xar_bytes_to_hex_loop(raw, 0, raw.len(), None)
}

/// Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
pub fn xar_hex_char_p(c: i64) -> bool {
    (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)))
}

/// Test whether an ASCII byte code is a decimal digit ('0'-'9').
pub fn xar_digit_byte_p(c: i64) -> bool {
    ((c >= 48) && (c <= 57))
}

/// Tail-recursively verify that every byte of a string satisfies a checked byte predicate.
pub fn xar_str_all_bytes_loop(s: String, i: i64, n: i64, pred: impl Fn(i64) -> bool) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(&(pred(al_at(s, i)))) {
        xar_str_all_bytes_loop(s, al_wrap((i + 1)), n, pred)
    } else {
        None
    }
}

/// Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
pub fn xar_hex64_p(s: Val) -> bool {
    if stringp(s) {
        (if (s.len() == 64) { xar_str_all_bytes_loop(s, 0, 64, xar_hex_char_p) } else { None })
    } else {
        None
    }
}

/// Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
pub fn xar_bad_ctrl_byte_p(cc: i64) -> bool {
    ((cc < 32) || (cc == 127))
}

/// Reject ASCII control bytes without going through generic sequence indexing.
pub fn xar_has_bad_ctrl_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if al_truthy(&(xar_bad_ctrl_byte_p(al_at(s, i)))) {
        true
    } else {
        xar_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a string contains any unsafe control byte.
pub fn xar_has_bad_ctrl_p(s: Val) -> bool {
    if s.is_none() {
        None
    } else {
        xar_has_bad_ctrl_loop(s, 0, s.len())
    }
}

/// Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
pub fn xar_strip_one_nl(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        if ((n > 0) && (al_at(s, al_wrap((n - 1))) == 10)) {
            (&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            s
        }
    }
}

/// Validate that a string is a non-empty unsigned ASCII decimal integer.
pub fn xar_uint_str_p(s: Val) -> bool {
    if stringp(s) {
        (if (s.len() > 0) { xar_str_all_bytes_loop(s, 0, s.len(), xar_digit_byte_p) } else { None })
    } else {
        None
    }
}

/// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
pub fn xar_ws_byte_p(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
pub fn xar_trim_right(s: String, lo: i64, hi: i64) -> i64 {
    if (hi <= lo) {
        lo
    } else if al_truthy(&(xar_ws_byte_p(al_at(s, al_wrap((hi - 1)))))) {
        xar_trim_right(s, lo, al_wrap((hi - 1)))
    } else {
        hi
    }
}

/// Strip leading and trailing ASCII whitespace, returning empty string for nil.
pub fn xar_trim(s: Val) -> String {
    if s.is_none() {
        ""
    } else {
        let n = s.len();
        let lo = bytes_skip_ws(s, 0);
        let hi = xar_trim_right(s, lo, n);
        (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Scan backward to find the last '/' separator in a path, or -1 if none.
pub fn xar_last_slash(s: String, i: i64) -> i64 {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 47) {
        i
    } else {
        xar_last_slash(s, al_wrap((i - 1)))
    }
}

/// Strip trailing slashes from a POSIX path while preserving root "/".
pub fn xar_strip_trailing_slashes(path: String, hi: i64) -> String {
    if ((hi > 1) && (al_at(path, al_wrap((hi - 1))) == 47)) {
        xar_strip_trailing_slashes(path, al_wrap((hi - 1)))
    } else {
        (&path[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return the parent directory portion of a POSIX path.
pub fn xar_dirname(path: Val) -> String {
    if (path.is_none() || (path.len() == 0)) {
        "."
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        let n = clean.len();
        let idx = xar_last_slash(clean, al_wrap((n - 1)));
        if (idx < 0) {
            "."
        } else if (idx == 0) {
            "/"
        } else {
            (&clean[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Return the final path component of a POSIX path after stripping trailing slashes.
pub fn xar_basename(path: Val) -> String {
    if (path.is_none() || (path.len() == 0)) {
        ""
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        let n = clean.len();
        let idx = xar_last_slash(clean, al_wrap((n - 1)));
        if (idx < 0) {
            clean
        } else {
            (&clean[al_wrap((idx + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Join a directory and child entry name with a single slash separator.
pub fn xar_path_join(dir: String, name: String) -> String {
    let n = dir.len();
    if (n == 0) {
        name
    } else if (al_at(dir, -1) == 47) {
        concat(dir, name)
    } else {
        concat(dir, "/", name)
    }
}

/// Check whether a path is non-empty and starts with '/'.
pub fn xar_abs_path_p(p: Val) -> bool {
    ((!p.is_none()) && ((p.len() > 0) && (al_at(p, 0) == 47)))
}

/// Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
pub fn xar_explicit_path(p: Val) -> Val {
    if (p.is_none() || (p.len() == 0) || (xar_last_slash(p, al_wrap((p.len() - 1))) >= 0)) {
        p
    } else {
        concat("./", p)
    }
}

/// Test whether a CLI token begins with '-'.
pub fn xar_starts_with_dash_p(s: Val) -> bool {
    ((!s.is_none()) && ((s.len() > 0) && (al_at(s, 0) == 45)))
}

/// Compare needle bytes against haystack starting at pos.
pub fn xar_match_at_loop(hay: String, pos: i64, needle: String, j: i64, nlen: i64) -> bool {
    if (j >= nlen) {
        true
    } else if (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)) {
        xar_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    } else {
        None
    }
}

/// Return true if needle occurs anywhere inside haystack.
pub fn xar_str_contains_p(hay: Val, needle: Val) -> bool {
    ((!hay.is_none()) && ((!needle.is_none()) && (string_find(hay, needle, 0) >= 0)))
}

/// Test list membership by structural equality.
pub fn xar_str_list_contains_p<A>(xs: Vec<A>, target: A) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xar_str_list_contains_p(tail(xs), target)
    }
}

/// Format a nanosecond duration as milliseconds rounded to one decimal place.
pub fn xar_format_ms(dt_ns: i64) -> String {
    let safe_dt = (if (dt_ns < 0) { 0 } else { dt_ns });
    let tenths = al_div((safe_dt + 50000), 100000);
    let whole = al_div(tenths, 10);
    let frac = al_mod(tenths, 10);
    concat(whole.to_string(), ".", frac.to_string())
}

/// Lowercase the first character of a parse-lisp error message for consistent formatting.
pub fn xar_lc_first(msg: Val) -> Val {
    if (stringp(msg) && (msg.len() > 0)) {
        concat(string_downcase((&msg[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), (&msg[1..msg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        msg
    }
}

/// Split a path into non-empty segments without allocating for repeated slashes.
pub fn xar_split_slashes_loop(s: String, start: i64, n: i64, acc: XarStrList) -> XarStrList {
    if (start >= n) {
        reverse(acc)
    } else {
        let hit = bytes_find_byte(s, start, 47);
        if (hit < 0) {
            reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else if (hit == start) {
            xar_split_slashes_loop(s, al_wrap((start + 1)), n, acc)
        } else {
            xar_split_slashes_loop(s, al_wrap((hit + 1)), n, cons((&s[start..hit] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments.
pub fn xar_split_slashes(s: Val) -> Val {
    if s.is_none() {
        None
    } else {
        xar_split_slashes_loop(s, 0, s.len(), None)
    }
}

/// Check whether a segment list contains "." or ".." dot-traversal segments.
pub fn xar_has_dot_seg_p(segs: Val) -> Val {
    if segs.is_none() {
        None
    } else if ((head(segs) == ".") || (head(segs) == "..")) {
        true
    } else {
        xar_has_dot_seg_p(tail(segs))
    }
}

/// Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
// !caps: (!fs-ro !try)
pub fn xar_try_read_file(path: String) -> XarResult {
    let r = xa_try(
        (|| {
            read_file(path)
        })
    );
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) {
        cons(true, al_vec_get_or(r, 1, ""))
    } else {
        let ev = al_vec_get_or(r, 1, "read error");
        cons(None, concat("cannot read ", path, ": ", (if stringp(ev) { ev } else { format_sexp(ev) })))
    }
}

/// Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg).
// !caps: (!fs-ro !try)
pub fn xar_try_mmap_file(path: String) -> XarResult {
    let r = xa_try(
        (|| {
            mmap_file(path)
        })
    );
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) {
        cons(true, al_vec_get_or(r, 1, ""))
    } else {
        let ev = al_vec_get_or(r, 1, "read error");
        cons(None, concat("cannot read ", path, ": ", (if stringp(ev) { ev } else { format_sexp(ev) })))
    }
}

/// Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil.
// !caps: (!fs-ro !try)
pub fn xar_load_proc_env() -> Val {
    let r = xar_try_read_file("/proc/self/environ");
    if al_truthy(&(head(r))) {
        r
    } else {
        None
    }
}

/// Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
pub fn xar_proc_env_find_loop(buf: Val, pos: Val, n: Val, name: Val, nlen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let elen = al_wrap((end - pos));
        if ((elen > nlen) &&
            (al_at(buf, al_wrap((pos + nlen))) == 61) &&
            al_truthy(&(string_eq_at(buf, pos, name)))) {
            cons(
                true,
                (&buf[al_wrap((pos + al_wrap((nlen + 1))))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            xar_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)
        }
    }
}

/// Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent.
// !caps: !exec
pub fn xar_getenv(proc_env: Val, name: Val) -> Val {
    if (!proc_env.is_none()) {
        let buf = tail(proc_env);
        let hit = xar_proc_env_find_loop(buf, 0, buf.len(), name, name.len());
        if hit.is_none() {
            None
        } else {
            tail(hit)
        }
    } else {
        let sh_cmd = "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
        let ex = sys_exec(xar_safe_sh_argv(sh_cmd, vec!["_", name]), "");
        if (nth(0, ex) == 0) {
            nth(1, ex)
        } else {
            None
        }
    }
}

/// Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing.
pub fn xar_split_ws_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(
            if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            }
        )
    } else if ((al_at(s, i) == 32) || (al_at(s, i) == 9)) {
        xar_split_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), if (i > start) {
            cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        })
    } else {
        xar_split_ws_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities.
pub fn xar_parse_proc_status_loop(buf: Val, pos: Val, n: Val, uid_line: Val, cap_line: Val) -> Val {
    if ((pos >= n) || ((!uid_line.is_none()) && (!cap_line.is_none()))) {
        cons(uid_line, cap_line)
    } else {
        let nl = bytes_find_byte(buf, pos, 10);
        let end = (if (nl < 0) { n } else { nl });
        let llen = al_wrap((end - pos));
        let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
        if (uid_line.is_none() && (llen >= 4) && al_truthy(&(string_eq_at(buf, pos, "Uid:")))) {
            xar_parse_proc_status_loop(buf, nxt, n, (&buf[al_wrap((pos + 4))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cap_line)
        } else if (cap_line.is_none() && (llen >= 7) && al_truthy(&(string_eq_at(buf, pos, "CapEff:")))) {
            xar_parse_proc_status_loop(buf, nxt, n, uid_line, (&buf[al_wrap((pos + 7))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            xar_parse_proc_status_loop(buf, nxt, n, uid_line, cap_line)
        }
    }
}

/// Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership.
// !caps: (!fs-ro !try)
pub fn xar_load_proc_status() -> Val {
    let r = xar_try_read_file("/proc/self/status");
    if head(r).is_none() {
        vec![None, None, None]
    } else {
        let buf = tail(r);
        let parsed = xar_parse_proc_status_loop(buf, 0, buf.len(), None, None);
        let uid_raw = head(parsed);
        let cap_raw = tail(parsed);
        if (uid_raw.is_none() || cap_raw.is_none()) {
            vec![None, None, None]
        } else {
            let utoks = xar_split_ws_loop(uid_raw, 0, uid_raw.len(), 0, None);
            let cap_s = xar_trim(cap_raw);
            if ((utoks.len() < 4) ||
                (!(al_truthy(&(xar_uint_str_p(nth(0, utoks)))))) ||
                (!(al_truthy(&(xar_uint_str_p(nth(1, utoks)))))) ||
                (!(al_truthy(&(xar_uint_str_p(nth(3, utoks)))))) ||
                (!(cap_s.len() == 16)) ||
                (!(al_truthy(&(xar_str_all_bytes_loop(cap_s, 0, 16, xar_hex_char_p)))))) {
                vec![None, None, None]
            } else {
                let ruid = nth(0, utoks);
                let euid = nth(1, utoks);
                let fsuid = nth(3, utoks);
                let last_nib = xar_hex_val(al_at(cap_s, 15));
                let unpriv = (
                    (ruid == euid) &&
                    ((euid == fsuid) && ((!(euid == "0")) && ((last_nib >= 0) && ((last_nib & 6) == 0))))
                );
                vec![true, euid, unpriv]
            }
        }
    }
}

/// Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1.
pub fn xar_skip_spaces_loop(buf: Val, pos: Val, end: Val, k: Val) -> Val {
    if (k <= 0) {
        pos
    } else if (pos >= end) {
        -1
    } else {
        let sp = bytes_find_byte(buf, pos, 32);
        if ((sp < 0) || (sp >= end)) {
            -1
        } else {
            xar_skip_spaces_loop(buf, al_wrap((sp + 1)), end, al_wrap((k - 1)))
        }
    }
}

/// Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes.
pub fn xar_parse_uint_slice_loop(buf: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        acc
    } else {
        let c = al_at(buf, i);
        if ((c >= 48) && (c <= 57)) {
            xar_parse_uint_slice_loop(buf, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        } else {
            None
        }
    }
}

/// Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric.
pub fn xar_parse_uint_slice(buf: Val, pos: Val, end: Val) -> Val {
    let n = al_wrap((end - pos));
    if ((n <= 0) || (n > 15)) {
        None
    } else {
        xar_parse_uint_slice_loop(buf, pos, end, 0)
    }
}

/// Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p.
pub fn xar_mount_prefix_at_p(buf: Val, mp_s: Val, mp_e: Val, p: Val, plen: Val) -> Val {
    let mlen = al_wrap((mp_e - mp_s));
    if (mlen <= 0) {
        None
    } else if ((mlen == 1) && (al_at(buf, mp_s) == 47)) {
        xar_abs_path_p(p)
    } else if (mlen > plen) {
        None
    } else if (mlen == plen) {
        xar_match_at_loop(buf, mp_s, p, 0, mlen)
    } else {
        (if (al_at(p, mlen) == 47) { xar_match_at_loop(buf, mp_s, p, 0, mlen) } else { None })
    }
}

/// Locate the first matching mountinfo separator without accepting any hit past this line.
/// Extract (fstype . super-options) from the same line, or return nil if malformed.
pub fn xar_mountinfo_tail_in_line(buf: String, pos: i64, end: i64) -> Val {
    let dash = string_find(buf, " - ", pos);
    if ((dash < 0) || (dash > al_wrap((end - 3)))) {
        None
    } else {
        let ft_s = al_wrap((dash + 3));
        let sp1 = bytes_find_byte(buf, ft_s, 32);
        let ft_e = (if ((sp1 < 0) || (sp1 > end)) { end } else { sp1 });
        if (ft_e <= ft_s) {
            None
        } else {
            let ft = (&buf[ft_s..ft_e] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let src_s = (if (ft_e < end) { al_wrap((ft_e + 1)) } else { end });
            let sp2 = (if (src_s < end) { bytes_find_byte(buf, src_s, 32) } else { -1 });
            let sb_s = (if ((sp2 >= 0) && (sp2 < end)) { al_wrap((sp2 + 1)) } else { end });
            let sb_opts = if (sb_s < end) {
                (&buf[sb_s..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                ""
            };
            cons(ft, sb_opts)
        }
    }
}

/// Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
/// Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
pub fn xar_mount_collect_loop(buf: Val, pos: Val, n: Val, p: Val, plen: Val, acc: Val) -> Val {
    if (pos >= n) {
        cons(true, reverse(acc))
    } else {
        let nl = bytes_find_byte(buf, pos, 10);
        let end = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
        let mp_s = xar_skip_spaces_loop(buf, pos, end, 4);
        if (mp_s < 0) {
            xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
        } else {
            let mp_e = bytes_find_byte(buf, mp_s, 32);
            if ((mp_e < 0) || (mp_e >= end)) {
                xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
            } else if (!(al_truthy(&(xar_mount_prefix_at_p(buf, mp_s, mp_e, p, plen))))) {
                xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
            } else {
                let sp0 = bytes_find_byte(buf, pos, 32);
                let sp1 = (if ((sp0 >= 0) && (sp0 < end)) { bytes_find_byte(buf, al_wrap((sp0 + 1)), 32) } else { -1 });
                let mid = (if ((sp0 >= 0) && (sp0 < end)) { xar_parse_uint_slice(buf, pos, sp0) } else { None });
                let pid = if ((sp1 >= 0) && (sp1 < end)) {
                    xar_parse_uint_slice(buf, al_wrap((sp0 + 1)), sp1)
                } else {
                    None
                };
                let bs = bytes_find_byte(buf, mp_s, 92);
                let has_bs = ((bs >= 0) && (bs < mp_e));
                let opt_s = al_wrap((mp_e + 1));
                let opt_e0 = bytes_find_byte(buf, opt_s, 32);
                let opt_e = (if ((opt_e0 < 0) || (opt_e0 > end)) { end } else { opt_e0 });
                let tail_2 = xar_mountinfo_tail_in_line(buf, opt_e, end);
                if (mid.is_none() || pid.is_none() || tail_2.is_none() || al_truthy(&(has_bs))) {
                    cons(None, None)
                } else {
                    xar_mount_collect_loop(buf, nxt, n, p, plen, cons(
                        vec![
                            mid,
                            pid,
                            al_wrap((mp_e - mp_s)),
                            (&buf[opt_s..opt_e] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            head(tail_2),
                            tail(tail_2)
                        ],
                        acc
                    ))
                }
            }
        }
    }
}

/// Test whether any collected mount entry has mount ID equal to target-mid.
pub fn xar_mount_has_mid_p(cands: Val, target_mid: Val) -> Val {
    if cands.is_none() {
        None
    } else if (al_at(head(cands), 0) == target_mid) {
        true
    } else {
        xar_mount_has_mid_p(tail(cands), target_mid)
    }
}

/// Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous.
pub fn xar_mount_find_root_loop(xs: Val, cands: Val, root: Val) -> Val {
    if xs.is_none() {
        root
    } else {
        let m = head(xs);
        let mid = al_at(m, 0);
        let pid = al_at(m, 1);
        let mlen = al_at(m, 2);
        if ((mlen == 1) && ((pid == mid) || (!(al_truthy(&(xar_mount_has_mid_p(cands, pid))))))) {
            if (!root.is_none()) {
                None
            } else {
                xar_mount_find_root_loop(tail(xs), cands, m)
            }
        } else {
            xar_mount_find_root_loop(tail(xs), cands, root)
        }
    }
}

/// Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step).
pub fn xar_mount_find_same_child_loop(xs: Val, cur_mid: Val, cur_mlen: Val, hit: Val) -> Val {
    if xs.is_none() {
        if hit.is_none() {
            cons(sym("none"), None)
        } else {
            cons(sym("ok"), hit)
        }
    } else {
        let m = head(xs);
        if ((al_at(m, 1) == cur_mid) && (al_at(m, 2) == cur_mlen) && (!(al_at(m, 0) == cur_mid))) {
            if (!hit.is_none()) {
                cons(sym("ambig"), None)
            } else {
                xar_mount_find_same_child_loop(tail(xs), cur_mid, cur_mlen, m)
            }
        } else {
            xar_mount_find_same_child_loop(tail(xs), cur_mid, cur_mlen, hit)
        }
    }
}

/// Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup).
pub fn xar_mount_find_shallow_child_loop(xs: Val, cur_mid: Val, cur_mlen: Val, best: Val, best_mlen: Val, ambig: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(ambig)) {
            cons(sym("ambig"), None)
        } else if best.is_none() {
            cons(sym("none"), None)
        } else {
            cons(sym("ok"), best)
        }
    } else {
        let m = head(xs);
        let mlen = al_at(m, 2);
        if ((al_at(m, 1) == cur_mid) && (mlen > cur_mlen)) {
            if (mlen < best_mlen) {
                xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, m, mlen, None)
            } else if (mlen == best_mlen) {
                xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, true)
            } else {
                xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, ambig)
            }
        } else {
            xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, ambig)
        }
    }
}

/// Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles.
pub fn xar_mount_walk_loop(cur: Val, cands: Val, steps: Val) -> Val {
    if (steps > 256) {
        None
    } else {
        let same = xar_mount_find_same_child_loop(cands, al_at(cur, 0), al_at(cur, 2), None);
        if al_eq(head(same), sym("ambig")) {
            None
        } else if al_eq(head(same), sym("ok")) {
            xar_mount_walk_loop(tail(same), cands, al_wrap((steps + 1)))
        } else {
            let nxt = xar_mount_find_shallow_child_loop(cands, al_at(cur, 0), al_at(cur, 2), None, 2147483647, None);
            if al_eq(head(nxt), sym("ambig")) {
                None
            } else if al_eq(head(nxt), sym("none")) {
                cur
            } else {
                xar_mount_walk_loop(tail(nxt), cands, al_wrap((steps + 1)))
            }
        }
    }
}

/// Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error.
pub fn xar_mount_resolve(mnt_buf: Val, canon_path: Val) -> Val {
    if (mnt_buf.is_none() ||
        (!al_truthy(&(xar_abs_path_p(canon_path)))) ||
        al_truthy(&(xar_has_bad_ctrl_p(canon_path))) ||
        al_truthy(&(xar_str_contains_p(canon_path, " "))) ||
        al_truthy(&(xar_str_contains_p(canon_path, "\\")))) {
        None
    } else {
        let col = xar_mount_collect_loop(mnt_buf, 0, mnt_buf.len(), canon_path, canon_path.len(), None);
        if head(col).is_none() {
            None
        } else {
            let cands = tail(col);
            let root = xar_mount_find_root_loop(cands, cands, None);
            if root.is_none() {
                None
            } else {
                xar_mount_walk_loop(root, cands, 0)
            }
        }
    }
}

/// Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups.
// !caps: (!fs-ro !try)
pub fn xar_load_mountinfo() -> Val {
    let r = xar_try_read_file("/proc/self/mountinfo");
    if al_truthy(&(head(r))) {
        tail(r)
    } else {
        None
    }
}

/// Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec").
pub fn xar_mount_has_opt_loop(opts: Val, pos: Val, n: Val, target: Val, tlen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let comma = bytes_find_byte(opts, pos, 44);
        let end = (if (comma < 0) { n } else { comma });
        let olen = al_wrap((end - pos));
        let nxt = (if (comma < 0) { n } else { al_wrap((comma + 1)) });
        if ((olen == tlen) && al_truthy(&(xar_match_at_loop(opts, pos, target, 0, tlen)))) {
            true
        } else {
            xar_mount_has_opt_loop(opts, nxt, n, target, tlen)
        }
    }
}

/// Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership.
pub fn xar_posix_dac_fstype_p(ft: Val) -> Val {
    (
        (ft == "ext4") ||
        (
            (ft == "btrfs") ||
            (
                (ft == "xfs") ||
                (
                    (ft == "tmpfs") ||
                    (
                        (ft == "ext3") ||
                        (
                            (ft == "ext2") ||
                            (
                                (ft == "ramfs") ||
                                (
                                    (ft == "zfs") ||
                                    (
                                        (ft == "f2fs") ||
                                        ((ft == "jfs") || ((ft == "bcachefs") || ((ft == "reiserfs") || (ft == "overlay"))))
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

/// Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem.
pub fn xar_posix_dac_mount_p(mnt_buf: Val, canon_path: Val) -> Val {
    let hit = xar_mount_resolve(mnt_buf, canon_path);
    if hit.is_none() {
        None
    } else {
        xar_posix_dac_fstype_p(al_at(hit, 4))
    }
}

/// Return true only when mountinfo confirms path's active mount does not carry the noexec option.
pub fn xar_mount_exec_ok_p(mnt_buf: Val, canon_path: Val) -> Val {
    let hit = xar_mount_resolve(mnt_buf, canon_path);
    if hit.is_none() {
        None
    } else {
        let opts = al_at(hit, 3);
        let sb_opts = al_at(hit, 5);
        (
            (!(al_truthy(&(xar_mount_has_opt_loop(opts, 0, opts.len(), "noexec", 6))))) &&
            (!(al_truthy(&(xar_mount_has_opt_loop(sb_opts, 0, sb_opts.len(), "noexec", 6)))))
        )
    }
}

/// Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
pub fn xar_reg_stat_p(st: Val) -> Val {
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && ((nth(2, st) & 61440) == 32768)))
}

/// Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
pub fn xar_dir_stat_p(st: Val) -> Val {
    ((!st.is_none()) && ((!((nth(3, st)).is_none())) && ((nth(2, st) & 61440) == 16384)))
}

/// Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK).
pub fn xar_symlink_stat_p(st: Val) -> Val {
    ((!st.is_none()) && ((nth(2, st) & 61440) == 40960))
}

/// Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics.
// !caps: (!fs-ro !try)
pub fn xar_try_stat(path: String) -> Val {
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
pub fn xar_try_lstat(path: String) -> Val {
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
pub fn xar_regular_file_p(path: String) -> bool {
    xar_reg_stat_p(xar_try_stat(path))
}

/// Check via sys-stat that a path exists and is a directory.
// !caps: (!fs-ro !try)
pub fn xar_dir_p(path: String) -> bool {
    xar_dir_stat_p(xar_try_stat(path))
}

/// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: (!fs-ro !try)
pub fn xar_executable_p(path: String) -> bool {
    let st = xar_try_stat(path);
    ((!st.is_none()) && ((!(al_truthy(&(nth(3, st))))) && (!((nth(2, st) & 73) == 0))))
}

/// Verify via sanitized shell test -x that the current user actually has execute permission on path.
// !caps: !exec
pub fn xar_exec_ok_slow_p(path: String) -> bool {
    (nth(
        0,
        sys_exec(
            xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]", vec!["_", path]),
            ""
        )
    ) == 0)
}

/// Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount.
// !caps: (!fs-ro !exec !try)
pub fn xar_exec_ok_p(path: String, mnts: Val) -> bool {
    let st = xar_try_stat(path);
    if (!al_truthy(&(xar_reg_stat_p(st)))) {
        None
    } else if ((nth(2, st) & 73) == 0) {
        None
    } else if ((nth(2, st) & 73) == 73) {
        let rp = xar_realpath(path);
        if ((!rp.is_none()) && al_truthy(&(xar_mount_exec_ok_p(mnts, rp)))) {
            true
        } else {
            xar_exec_ok_slow_p(path)
        }
    } else {
        xar_exec_ok_slow_p(path)
    }
}

/// Read physical current working directory via sys-getcwd under xa-try, returning nil on error.
// !caps: (!fs-ro !try)
pub fn xar_try_getcwd() -> Val {
    let r = xa_try(
        (|| {
            sys_getcwd()
        })
    );
    if (al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) &&
        al_truthy(&(xar_abs_path_p(al_vec_get_or(r, 1, None))))) {
        al_vec_get_or(r, 1, None)
    } else {
        None
    }
}

/// Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops.
// !caps: (!fs-ro !try)
pub fn xar_realpath_loop(cur: String, segs: XarStrList, hops: i64, want_dir: bool) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        if (al_truthy(&(want_dir)) && (!al_truthy(&(xar_dir_stat_p(xar_try_lstat(cur)))))) {
            None
        } else {
            cur
        }
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xar_realpath_loop(cur, rem, hops, want_dir)
        } else if (seg == "..") {
            if (!al_truthy(&(xar_dir_stat_p(xar_try_lstat(cur))))) {
                None
            } else {
                xar_realpath_loop(xar_dirname(cur), rem, hops, want_dir)
            }
        } else {
            let next = xar_path_join(cur, seg);
            let st = xar_try_lstat(next);
            if al_truthy(&(xar_symlink_stat_p(st))) {
                let tgt = sys_readlink(next);
                if (tgt.is_none() || (tgt.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(tgt)))) {
                    None
                } else {
                    let ttrail = ((tgt.len() > 1) && (al_at(tgt, al_wrap((tgt.len() - 1))) == 47));
                    let nwant = if rem.is_none() {
                        (if al_truthy(&(want_dir)) { want_dir } else { ttrail })
                    } else {
                        want_dir
                    };
                    let tsegs = xar_split_slashes(tgt);
                    if al_truthy(&(xar_abs_path_p(tgt))) {
                        xar_realpath_loop("/", append(tsegs, rem), al_wrap((hops + 1)), nwant)
                    } else {
                        xar_realpath_loop(cur, append(tsegs, rem), al_wrap((hops + 1)), nwant)
                    }
                }
            } else if rem.is_none() {
                if (al_truthy(&(want_dir)) && (!al_truthy(&(xar_dir_stat_p(st))))) {
                    None
                } else {
                    next
                }
            } else if al_truthy(&(xar_dir_stat_p(st))) {
                xar_realpath_loop(next, rem, hops, want_dir)
            } else {
                None
            }
        }
    }
}

/// Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink.
// !caps: (!fs-ro !try)
pub fn xar_realpath(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(path)))) {
        None
    } else {
        let want_dir = ((path.len() > 1) && (al_at(path, al_wrap((path.len() - 1))) == 47));
        if al_truthy(&(xar_abs_path_p(path))) {
            xar_realpath_loop("/", xar_split_slashes(path), 0, want_dir)
        } else {
            let cwd = xar_try_getcwd();
            if cwd.is_none() {
                None
            } else {
                xar_realpath_loop("/", xar_split_slashes(xar_path_join(cwd, path)), 0, want_dir)
            }
        }
    }
}

/// Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks.
// !caps: (!fs-ro !exec !try)
pub fn xar_logical_cwd(proc_env: Val) -> Val {
    let phys = xar_try_getcwd();
    if phys.is_none() {
        None
    } else {
        let pwd_raw = xar_getenv(proc_env, "PWD");
        if ((!pwd_raw.is_none()) &&
            al_truthy(&(xar_abs_path_p(pwd_raw))) &&
            (!al_truthy(&(xar_has_bad_ctrl_p(pwd_raw))))) {
            let pwd_clean = xar_strip_trailing_slashes(pwd_raw, pwd_raw.len());
            if ((!al_truthy(&(xar_has_dot_seg_p(xar_split_slashes(pwd_clean))))) &&
                al_truthy(&(xar_dir_p(pwd_clean))) &&
                (xar_realpath(pwd_clean) == phys)) {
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
pub fn xar_walk_abs_symlink_stack(segs: XarStrList, stk: XarStrList) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xar_walk_abs_symlink_stack(rem, stk)
        } else if (seg == "..") {
            xar_walk_abs_symlink_stack(rem, (if stk.is_none() { None } else { tail(stk) }))
        } else {
            let next = (if stk.is_none() { concat("/", seg) } else { concat(head(stk), "/", seg) });
            let st = xar_try_lstat(next);
            if al_truthy(&(xar_symlink_stat_p(st))) {
                let os = (if stk.is_none() { xar_apple_os_symlink_target(next) } else { None });
                if os.is_none() {
                    next
                } else {
                    xar_walk_abs_symlink_stack(rem, vec![os, "/private"])
                }
            } else {
                xar_walk_abs_symlink_stack(rem, cons(next, stk))
            }
        }
    }
}

/// Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
// !caps: (!fs-ro !try)
pub fn xar_walk_rel_symlink_stack(segs: XarStrList, stk: Val) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xar_walk_rel_symlink_stack(rem, stk)
        } else if (seg == "..") {
            if ((!stk.is_none()) && (!(head(head(stk)) == ".."))) {
                xar_walk_rel_symlink_stack(rem, tail(stk))
            } else {
                let next = (if stk.is_none() { ".." } else { concat(tail(head(stk)), "/..") });
                xar_walk_rel_symlink_stack(rem, cons(cons("..", next), stk))
            }
        } else {
            let next = (if stk.is_none() { seg } else { concat(tail(head(stk)), "/", seg) });
            let st = xar_try_lstat(next);
            if al_truthy(&(xar_symlink_stat_p(st))) {
                next
            } else {
                xar_walk_rel_symlink_stack(rem, cons(cons(seg, next), stk))
            }
        }
    }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
// !caps: (!fs-ro !try)
pub fn xar_check_abs_symlink_hit(abs_path: String) -> Val {
    xar_walk_abs_symlink_stack(xar_split_slashes(abs_path), None)
}

/// Check every incrementally-pushed prefix of a relative path without prepending $PWD.
// !caps: (!fs-ro !try)
pub fn xar_check_rel_symlink_hit(rel_path: String) -> Val {
    xar_walk_rel_symlink_stack(xar_split_slashes(rel_path), None)
}

/// Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
// !caps: (!fs-ro !try)
pub fn xar_mod_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(&(xar_has_bad_ctrl_p(path))) {
        path
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        if al_truthy(&(xar_abs_path_p(clean))) {
            xar_check_abs_symlink_hit(clean)
        } else {
            xar_check_rel_symlink_hit(clean)
        }
    }
}

/// Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found.
// !caps: (!fs-ro !exec !try)
pub fn xar_path_symlink_hit(path: Val, proc_env: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(&(xar_has_bad_ctrl_p(path))) {
        path
    } else {
        let clean = xar_strip_trailing_slashes(path, path.len());
        if al_truthy(&(xar_abs_path_p(clean))) {
            xar_check_abs_symlink_hit(clean)
        } else {
            let lcwd = xar_logical_cwd(proc_env);
            if lcwd.is_none() {
                path
            } else {
                xar_check_abs_symlink_hit(xar_path_join(lcwd, clean))
            }
        }
    }
}

/// Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
/// (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
// !caps: (!fs-ro !try)
pub fn xar_real_self_exe(argv0: String) -> String {
    let lnk = sys_readlink("/proc/self/exe");
    if ((!lnk.is_none()) && (lnk.len() > 1) && al_truthy(&(xar_abs_path_p(lnk)))) {
        lnk
    } else if al_truthy(&(xar_abs_path_p(argv0))) {
        let rp = xar_realpath(argv0);
        if (!rp.is_none()) {
            rp
        } else {
            argv0
        }
    } else if ((argv0.len() > 0) && (string_find(argv0, "/", 0) >= 0)) {
        let rp = xar_realpath(argv0);
        if (stringp(rp) && al_truthy(&(xar_abs_path_p(rp)))) {
            rp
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
pub fn xar_host_is_macos_p() -> bool {
    if xar_try_lstat("/proc/self").is_none() {
        xar_regular_file_p("/System/Library/CoreServices/SystemVersion.plist")
    } else {
        None
    }
}

/// Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
/// on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
// !caps: (!fs-ro !try)
pub fn xar_apple_os_symlink_target(p: String) -> Val {
    if (((p == "/tmp") || (p == "/var")) && al_truthy(&(xar_host_is_macos_p()))) {
        let r = xa_try(
            (|| {
                sys_readlink(p)
            })
        );
        let tg = (if al_eq(al_at(r, 0), sym("ok")) { al_at(r, 1) } else { None });
        let phys = concat("/private", p);
        if (stringp(tg) &&
            ((tg == concat("private", p)) || (tg == phys)) &&
            (!al_truthy(&(xar_symlink_stat_p(xar_try_lstat("/private"))))) &&
            (!al_truthy(&(xar_symlink_stat_p(xar_try_lstat(phys))))) &&
            al_truthy(&(xar_dir_p(phys)))) {
            phys
        } else {
            None
        }
    } else {
        None
    }
}

/// POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
/// runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
/// clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
/// mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
pub fn xar_sh_portable_fns() -> String {
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

/// Return the canonical directory containing the running executable, or "" when unknown.
// !caps: (!fs-ro !try)
pub fn xar_real_self_dir(argv0: String) -> String {
    let exe = xar_real_self_exe(argv0);
    if al_truthy(&(xar_abs_path_p(exe))) {
        xar_dirname(exe)
    } else {
        ""
    }
}

/// POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
/// intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
/// verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
pub fn xar_sh_trust_fns() -> String {
    "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"
}

/// Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions.
// !caps: (!fs-ro !exec !try)
pub fn xar_which(name: String) -> Val {
    if ((name.len() == 0) ||
        (name == ".") ||
        (name == "..") ||
        (bytes_find_byte(name, 0, 47) >= 0) ||
        al_truthy(&(xar_has_bad_ctrl_p(name)))) {
        None
    } else {
        let ex = sys_exec(
            vec![
                "/usr/bin/env",
                "-u",
                "SHELLOPTS",
                "-u",
                "BASHOPTS",
                "/bin/sh",
                "-c",
                concat(xar_sh_trust_fns(), "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
                "_",
                name
            ],
            ""
        );
        let rc = nth(0, ex);
        let out = xar_strip_one_nl(nth(1, ex));
        if ((rc == 0) &&
            al_truthy(&(xar_abs_path_p(out))) &&
            (!al_truthy(&(xar_has_bad_ctrl_p(out)))) &&
            al_truthy(&(xar_regular_file_p(out))) &&
            al_truthy(&(xar_executable_p(out)))) {
            out
        } else {
            None
        }
    }
}

/// Join candidate binary names onto an absolute directory path for sibling probing.
pub fn xar_join_abs_all(dir: String, names: XarStrList, acc: XarStrList) -> XarStrList {
    if names.is_none() {
        reverse(acc)
    } else {
        let p = (if al_truthy(&(xar_abs_path_p(dir))) { xar_path_join(dir, head(names)) } else { "" });
        xar_join_abs_all(dir, tail(names), cons(p, acc))
    }
}

/// Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free).
// local
fn xar_abs_clean_p(p: String) -> bool {
    if al_truthy(&(xar_abs_path_p(p))) {
        (
            (string_find(p, "//", 0) < 0) &&
            (
                (string_find(p, "/./", 0) < 0) &&
                (
                    (string_find(p, "/../", 0) < 0) &&
                    (
                        (!((p.len() >= 2) &&
                            ((&p[al_wrap((p.len() - 2))..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "/."))) &&
                        (!((p.len() >= 3) &&
                            ((&p[al_wrap((p.len() - 3))..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "/..")))
                    )
                )
            )
        )
    } else {
        None
    }
}

/// Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`.
// !caps: (!fs-ro !exec !try)
pub fn xar_probe_exec(paths: XarStrList, mnts: Val) -> Val {
    if paths.is_none() {
        None
    } else {
        let p = head(paths);
        if ((!p.is_none()) && (p.len() > 0) && al_truthy(&(xar_exec_ok_p(p, mnts)))) {
            if (al_truthy(&(xar_abs_clean_p(p))) && al_truthy(&(xar_reg_stat_p(xar_try_lstat(p))))) {
                p
            } else {
                let rp = xar_realpath(p);
                if (!rp.is_none()) {
                    rp
                } else {
                    p
                }
            }
        } else {
            xar_probe_exec(tail(paths), mnts)
        }
    }
}

/// Search candidate binary names on trusted PATH and return the first hit.
// !caps: (!fs-ro !exec !try)
pub fn xar_which_first(names: XarStrList) -> Val {
    if names.is_none() {
        None
    } else {
        let hit = xar_which(head(names));
        if (!hit.is_none()) {
            hit
        } else {
            xar_which_first(tail(names))
        }
    }
}

/// Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD).
// !caps: (!fs-ro !exec !try)
pub fn xar_resolve_tool(explicit: Val, self_dir: String, names: XarStrList, label: String, flag: String, mnts: Val) -> XarResult {
    if (!explicit.is_none()) {
        if ((explicit.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(explicit)))) {
            cons(None, concat(label, " binary path is invalid"))
        } else {
            let ep = xar_explicit_path(explicit);
            if (!al_truthy(&(xar_regular_file_p(ep)))) {
                cons(None, concat(label, " binary not found: ", explicit))
            } else if (!(al_truthy(&(xar_exec_ok_p(ep, mnts))))) {
                cons(None, concat(label, " binary is not executable: ", explicit))
            } else {
                let rp = xar_realpath(ep);
                cons(true, (if (!rp.is_none()) { rp } else { ep }))
            }
        }
    } else {
        let sib = xar_probe_exec(xar_join_abs_all(self_dir, names, None), mnts);
        if (!sib.is_none()) {
            cons(true, sib)
        } else {
            let wh = xar_which_first(names);
            if (!wh.is_none()) {
                cons(true, wh)
            } else {
                cons(
                    None,
                    concat("no native ", al_list_head_or(names, label), " found (pass ", flag, " <path> or run 'make all')")
                )
            }
        }
    }
}

/// Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD).
// !caps: (!fs-ro !try)
pub fn xar_detect_repo_root(self_dir: String, cli_path: String) -> Val {
    let self_parent = if (al_truthy(&(xar_abs_path_p(self_dir))) && (xar_basename(self_dir) == "build")) {
        xar_dirname(self_dir)
    } else {
        None
    };
    let cli_dir = (if al_truthy(&(xar_abs_path_p(cli_path))) { xar_dirname(cli_path) } else { "" });
    let cli_parent = if (al_truthy(&(xar_abs_path_p(cli_dir))) && (xar_basename(cli_dir) == "build")) {
        xar_dirname(cli_dir)
    } else {
        None
    };
    if ((!self_parent.is_none()) && al_truthy(&(xar_dir_p(self_parent)))) {
        self_parent
    } else if ((!cli_parent.is_none()) && al_truthy(&(xar_dir_p(cli_parent)))) {
        cli_parent
    } else {
        None
    }
}

/// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// !caps: (!fs-ro !try)
pub fn xar_resolve_lib_dir(explicit: Val, repo_root: Val) -> XarResult {
    if (!explicit.is_none()) {
        if ((explicit.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(explicit)))) {
            cons(None, concat("--lib-dir is invalid: ", explicit))
        } else {
            let shit = xar_mod_path_symlink_hit(explicit);
            if (!shit.is_none()) {
                cons(None, concat("Security error: refusing symlinked --lib-dir path: ", shit))
            } else if (!al_truthy(&(xar_dir_p(explicit)))) {
                cons(None, concat("--lib-dir is not an existing directory: ", explicit))
            } else {
                cons(true, explicit)
            }
        }
    } else if repo_root.is_none() {
        cons(true, None)
    } else {
        let cand = xar_path_join(repo_root, "lib");
        if (al_truthy(&(xar_dir_p(cand))) && xar_mod_path_symlink_hit(cand).is_none()) {
            cons(true, cand)
        } else {
            cons(true, None)
        }
    }
}

/// Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
// !caps: !exec
pub fn xar_mktemp_dir(pfx: String) -> XarResult {
    let ex = sys_exec(
        xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", vec!["_", pfx]),
        ""
    );
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if ((rc == 0) && (out.len() > 0) && (!al_truthy(&(xar_has_bad_ctrl_p(out))))) {
        cons(true, out)
    } else {
        cons(None, "failed to create private temporary directory")
    }
}

/// Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
// !caps: !exec
pub fn xar_mktemp_dir_in(parent: String, pfx: String) -> XarResult {
    let ex = sys_exec(
        xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", vec!["_", parent, pfx]),
        ""
    );
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if ((rc == 0) && (out.len() > 0) && (!al_truthy(&(xar_has_bad_ctrl_p(out))))) {
        cons(true, out)
    } else {
        cons(None, "failed to create staging directory in cache")
    }
}

/// Recursively delete a temporary directory created by alien-run.
// !caps: !exec
pub fn xar_rm_temp_dir(dir: Val) -> Val {
    if ((!dir.is_none()) && (dir.len() > 0)) {
        let _ = sys_exec(vec!["rm", "-rf", "--", dir], "");
        None
    } else {
        None
    }
}

/// Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid.
pub fn xar_hex_val_ci(c: i64) -> i64 {
    if ((c >= 48) && (c <= 57)) {
        al_wrap((c - 48))
    } else if ((c >= 97) && (c <= 102)) {
        al_wrap((c - 87))
    } else if ((c >= 65) && (c <= 70)) {
        al_wrap((c - 55))
    } else {
        -1
    }
}

/// Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes.
pub fn xar_parse_hex_uint_loop(s: String, i: i64, n: i64, acc: i64) -> Val {
    if (i >= n) {
        acc
    } else {
        let v = xar_hex_val_ci(al_at(s, i));
        if (v < 0) {
            None
        } else {
            xar_parse_hex_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc << 4)) + v)))
        }
    }
}

/// Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input.
pub fn xar_parse_hex_uint(s: Val) -> Val {
    let n = (if stringp(s) { s.len() } else { 0 });
    if ((n == 0) || (n > 14)) {
        None
    } else {
        xar_parse_hex_uint_loop(s, 0, n, 0)
    }
}

/// Split on a single byte, preserving empty fields (or omitting the last empty field for lines).
pub fn xar_split_byte_loop(s: String, start: i64, n: i64, sep: i64, omit_final_empty: bool, acc: XarStrList) -> XarStrList {
    if (start >= n) {
        reverse((if al_truthy(&(omit_final_empty)) { acc } else { cons("", acc) }))
    } else {
        let hit = bytes_find_byte(s, start, sep);
        if (hit < 0) {
            reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else {
            xar_split_byte_loop(s, al_wrap((hit + 1)), n, sep, omit_final_empty, cons((&s[start..hit] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil.
pub fn xar_parse_stat_rec(line: String) -> Val {
    let fs = xar_split_byte_loop(line, 0, line.len(), 124, None, None);
    if (!(fs.len() == 10)) {
        None
    } else {
        let mode_s = nth(0, fs);
        let uid_s = nth(1, fs);
        let nlink_s = nth(2, fs);
        let dev_s = nth(3, fs);
        let ino_s = nth(4, fs);
        let sz_s = nth(5, fs);
        let mt_s = nth(6, fs);
        let ct_s = nth(7, fs);
        let mns_s = nth(8, fs);
        let cns_s = nth(9, fs);
        let mode_i = xar_parse_hex_uint(mode_s);
        if (mode_i.is_none() ||
            (!al_truthy(&(xar_uint_str_p(uid_s)))) ||
            (!al_truthy(&(xar_uint_str_p(nlink_s)))) ||
            (!al_truthy(&(xar_uint_str_p(dev_s)))) ||
            (!al_truthy(&(xar_uint_str_p(ino_s)))) ||
            (!al_truthy(&(xar_uint_str_p(sz_s)))) ||
            (mt_s.len() == 0) ||
            (ct_s.len() == 0) ||
            (mns_s.len() == 0) ||
            (cns_s.len() == 0)) {
            None
        } else {
            vec![
                mode_i,
                uid_s,
                nlink_s,
                concat(dev_s, ":", ino_s, ":", sz_s, ":", mt_s, ":", ct_s, ":", mns_s, ":", cns_s, ":", mode_s)
            ]
        }
    }
}

/// Parse a list of stat output lines into parsed records, returning nil if any line is malformed.
pub fn xar_parse_stat_lines_loop(lines: XarStrList, acc: Val) -> Val {
    if lines.is_none() {
        reverse(acc)
    } else {
        let rec = xar_parse_stat_rec(head(lines));
        if rec.is_none() {
            None
        } else {
            xar_parse_stat_lines_loop(tail(lines), cons(rec, acc))
        }
    }
}

/// Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
/// macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
// !caps: (!fs-ro !exec !try)
pub fn xar_stat_batch(follow_p: bool, paths: XarStrList) -> XarResult {
    let bsd = xar_host_is_macos_p();
    let flags = (if al_truthy(&(bsd)) { if al_truthy(&(follow_p)) {
        vec!["-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
    } else {
        vec!["-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
    } } else { vec![(if al_truthy(&(follow_p)) { "-Lc" } else { "-c" }), "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z"] });
    let cmd = cons("stat", append(flags, cons("--", paths)));
    let ex = sys_exec(cmd, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    if (!(rc == 0)) {
        cons(None, "stat failed")
    } else {
        let lines = xar_split_byte_loop(out, 0, out.len(), 10, true, None);
        let recs = (if (lines.len() == paths.len()) { xar_parse_stat_lines_loop(lines, None) } else { None });
        if recs.is_none() {
            cons(None, "unexpected stat output")
        } else {
            cons(true, recs)
        }
    }
}

/// Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str.
pub fn xar_stat_rec_dir_0700_p(rec: Val, uid_str: String) -> bool {
    (
        (!rec.is_none()) &&
        (
            ((al_at(rec, 0) & 61440) == 16384) &&
            (((al_at(rec, 0) & 4095) == 448) && (al_at(rec, 1) == uid_str))
        )
    )
}

/// Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1.
pub fn xar_stat_rec_reg_p(rec: Val, uid_str: String, want_mode: i64) -> bool {
    (
        (!rec.is_none()) &&
        (
            ((al_at(rec, 0) & 61440) == 32768) &&
            (
                ((al_at(rec, 0) & 4095) == want_mode) &&
                ((al_at(rec, 1) == uid_str) && (al_at(rec, 2) == "1"))
            )
        )
    )
}

/// Verify that a stat record is a non-symlink regular file (S_IFREG).
pub fn xar_stat_rec_any_reg_p(rec: Val) -> bool {
    ((!rec.is_none()) && ((al_at(rec, 0) & 61440) == 32768))
}

/// Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries.
// !caps: (!fs-ro !exec !try)
pub fn xar_stat_fingerprint(compiler: String, cli: String) -> XarResult {
    let rp1 = xar_realpath(compiler);
    let rp2 = xar_realpath(cli);
    let p1 = (if (!rp1.is_none()) { rp1 } else { compiler });
    let p2 = (if (!rp2.is_none()) { rp2 } else { cli });
    let sr = xar_stat_batch(true, vec![compiler, cli]);
    if head(sr).is_none() {
        cons(None, "failed to stat compiler/CLI binaries for cache fingerprint")
    } else {
        let recs = tail(sr);
        let r1 = nth(0, recs);
        let r2 = nth(1, recs);
        cons(true, concat(p1, ":", al_at(r1, 3), "\n", p2, ":", al_at(r2, 3)))
    }
}

/// Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg).
pub fn xar_parse_lisp(src: String) -> XarResult {
    let r = try_parse_lisp(src);
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) {
        cons(true, al_vec_get_or(r, 1, None))
    } else {
        cons(None, xar_lc_first(al_vec_get_or(r, 1, "")))
    }
}

/// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
pub fn xar_ascii_tolower(c: i64) -> i64 {
    if ((c >= 65) && (c <= 90)) {
        al_wrap((c + 32))
    } else {
        c
    }
}

/// Test whether the 6 bytes at index i spell 'import' case-insensitively.
pub fn xar_import_at_p(s: String, i: i64, n: i64) -> bool {
    (
        (al_wrap((i + 6)) <= n) &&
        (
            (xar_ascii_tolower(al_at(s, i)) == 105) &&
            (
                (xar_ascii_tolower(al_at(s, al_wrap((i + 1)))) == 109) &&
                (
                    (xar_ascii_tolower(al_at(s, al_wrap((i + 2)))) == 112) &&
                    (
                        (xar_ascii_tolower(al_at(s, al_wrap((i + 3)))) == 111) &&
                        (
                            (xar_ascii_tolower(al_at(s, al_wrap((i + 4)))) == 114) &&
                            (xar_ascii_tolower(al_at(s, al_wrap((i + 5)))) == 116)
                        )
                    )
                )
            )
        )
    )
}

/// Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively.
// local
fn xar_find_import_loop(s: String, i: i64, n: i64, initial: i64) -> bool {
    let p = bytes_find_byte(s, i, initial);
    if (p >= 0) {
        if (al_wrap((p + 6)) <= n) {
            al_or(xar_import_at_p(s, p, n), || xar_find_import_loop(s, al_wrap((p + 1)), n, initial))
        } else {
            None
        }
    } else {
        None
    }
}

/// Fall back to AST scanning on any case of `import` or a possible escaped symbol.
pub fn xar_may_have_import_p(s: Val) -> bool {
    if (!s.is_none()) {
        if (bytes_find_byte(s, 0, 124) >= 0) {
            true
        } else {
            if (bytes_find_byte(s, 0, 92) >= 0) {
                true
            } else {
                {
                    let n = s.len();
                    al_or(xar_find_import_loop(s, 0, n, 105), || xar_find_import_loop(s, 0, n, 73))
                }
            }
        }
    } else {
        None
    }
}

/// Check whether a byte is a valid leading character of a module segment (letter or underscore).
pub fn xar_mod_seg_start_p(c: i64) -> bool {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
pub fn xar_mod_seg_char_p(c: i64) -> bool {
    al_or(xar_mod_seg_start_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
pub fn xar_valid_mod_name_loop(s: String, i: i64, n: i64, seg_len: i64, seg_cnt: i64) -> bool {
    if (i >= n) {
        ((seg_len > 0) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((seg_len == 0) || (seg_cnt >= 8)) {
                None
            } else {
                xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
            }
        } else if (seg_len == 0) {
            if al_truthy(&(xar_mod_seg_start_p(c))) {
                xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(&(xar_mod_seg_char_p(c))) {
            xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        } else {
            None
        }
    }
}

/// Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
pub fn xar_valid_mod_name_p(name: Val) -> bool {
    if (name.is_none() || (!stringp(name))) {
        None
    } else {
        let n = name.len();
        if ((n == 0) || (n > 64)) {
            None
        } else {
            xar_valid_mod_name_loop(name, 0, n, 0, 1)
        }
    }
}

/// Tail-recursively split a validated dotted module name on '.' into relative path segments.
pub fn xar_split_mod_segs_loop(s: String, i: i64, n: i64, start: i64, acc: XarStrList) -> XarStrList {
    if (i >= n) {
        reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else if (al_at(s, i) == 46) {
        xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a module name like 'sh' into relative directory and filename segments.
pub fn xar_split_mod_segs(name: String) -> XarStrList {
    xar_split_mod_segs_loop(name, 0, name.len(), 0, None)
}

/// Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves.
// !caps: (!fs-ro !try)
pub fn xar_probe_mod_segs_loop(cur: String, segs: XarStrList) -> XarTagResult {
    if tail(segs).is_none() {
        let leaf = xar_path_join(cur, concat(head(segs), ".aln"));
        let st = xar_try_lstat(leaf);
        if st.is_none() {
            cons(sym("missing"), None)
        } else if al_truthy(&(xar_symlink_stat_p(st))) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", leaf))
        } else if (!al_truthy(&(xar_reg_stat_p(st)))) {
            cons(sym("sec"), concat("Security error: module path is not a regular file: ", leaf))
        } else {
            cons(sym("ok"), leaf)
        }
    } else {
        let next = xar_path_join(cur, head(segs));
        let st = xar_try_lstat(next);
        if st.is_none() {
            cons(sym("missing"), None)
        } else if al_truthy(&(xar_symlink_stat_p(st))) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", next))
        } else if (!al_truthy(&(xar_dir_stat_p(st)))) {
            cons(sym("missing"), None)
        } else {
            xar_probe_mod_segs_loop(next, tail(segs))
        }
    }
}

/// Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups.
// local
// !caps: (!fs-ro !try)
fn xar_prep_mod_root(root: Val) -> XarTagResult {
    if (root.is_none() || (root.len() == 0)) {
        cons(sym("missing"), None)
    } else if al_truthy(&(xar_has_bad_ctrl_p(root))) {
        cons(sym("sec"), concat("Security error: invalid search root: ", root))
    } else {
        let clean = xar_strip_trailing_slashes(root, root.len());
        let shit = xar_mod_path_symlink_hit(clean);
        if (!shit.is_none()) {
            cons(sym("sec"), concat("Security error: refusing symlinked module path: ", shit))
        } else {
            let st = xar_try_lstat(clean);
            if (!al_truthy(&(xar_dir_stat_p(st)))) {
                cons(sym("missing"), None)
            } else {
                cons(sym("ok"), clean)
            }
        }
    }
}

/// Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks.
// local
// !caps: (!fs-ro !try)
fn xar_probe_prepped_root(prep: XarTagResult, segs: XarStrList) -> XarTagResult {
    if al_eq(head(prep), sym("ok")) {
        xar_probe_mod_segs_loop(tail(prep), segs)
    } else {
        prep
    }
}

/// Locate an imported module file using pre-validated entry-dir and lib-dir descriptors.
// local
// !caps: (!fs-ro !try)
fn xar_find_mod_file_prepped(mod_name: String, entry_r: XarTagResult, lib_r: XarTagResult, entry_dir: String, lib_dir: Val) -> XarTagResult {
    if (!al_truthy(&(xar_valid_mod_name_p(mod_name)))) {
        cons(sym("err"), concat("Security error: invalid module name: ", mod_name))
    } else {
        let segs = xar_split_mod_segs(mod_name);
        let r1 = xar_probe_prepped_root(entry_r, segs);
        if al_eq(head(r1), sym("ok")) {
            r1
        } else if al_eq(head(r1), sym("sec")) {
            cons(sym("err"), tail(r1))
        } else if (!lib_dir.is_none()) {
            let r2 = xar_probe_prepped_root(lib_r, segs);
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

/// Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
// !caps: (!fs-ro !try)
pub fn xar_probe_one_mod_root(root: Val, segs: XarStrList) -> XarTagResult {
    xar_probe_prepped_root(xar_prep_mod_root(root), segs)
}

/// Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
// !caps: (!fs-ro !try)
pub fn xar_probe_mod_roots(entry_dir: String, lib_dir: Val, segs: XarStrList) -> XarTagResult {
    let r1 = xar_probe_one_mod_root(entry_dir, segs);
    if (!(al_eq(head(r1), sym("missing")))) {
        r1
    } else if (!lib_dir.is_none()) {
        xar_probe_one_mod_root(lib_dir, segs)
    } else {
        cons(sym("missing"), None)
    }
}

/// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: (!fs-ro !try)
pub fn xar_find_mod_file(mod_name: String, entry_dir: String, lib_dir: Val) -> XarTagResult {
    xar_find_mod_file_prepped(mod_name, xar_prep_mod_root(entry_dir), xar_prep_mod_root(lib_dir), entry_dir, lib_dir)
}

/// Format a non-symbol (import ...) argument for error diagnostics.
pub fn xar_format_bad_mod_arg(arg: Val) -> String {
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

/// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
pub fn xar_check_import_form(form: Val, cur_mod: Val, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult {
    if (!pairp(tail(form))) {
        cons(None, "Security error: invalid module name: ")
    } else {
        let arg = head(tail(form));
        if (!symbolp(arg)) {
            cons(None, concat("Security error: invalid module name: ", xar_format_bad_mod_arg(arg)))
        } else {
            let nm = arg.to_string();
            if (!al_truthy(&(xar_valid_mod_name_p(nm)))) {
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

/// Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
pub fn xar_scan_mod_children(forms: Val, cur_mod: Val, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult {
    if (!pairp(forms)) {
        cons(true, cons(seen_imps, imps_rev))
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("import"))) {
            xar_let_ok((ir(xar_check_import_form(f, cur_mod, seen_imps, imps_rev)))(), xar_scan_mod_children(tail(forms), cur_mod, head(ir), tail(ir)))
        } else {
            xar_scan_mod_children(tail(forms), cur_mod, seen_imps, imps_rev)
        }
    }
}

/// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
pub fn xar_scan_ast_mods_loop(forms: Val, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult {
    if (!pairp(forms)) {
        cons(true, vec![inlines, reverse(imps_rev)])
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("module"))) {
            let mname = (if (pairp(tail(f)) && symbolp(head(tail(f)))) { head(tail(f)).to_string() } else { None });
            let in2 = (if (!mname.is_none()) { map_put(inlines, mname, true) } else { inlines });
            xar_let_ok((cr(
                if pairp(tail(f)) {
                    xar_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev)
                } else {
                    cons(true, cons(seen_imps, imps_rev))
                }
            ))(), xar_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        } else if (pairp(f) && al_eq(head(f), sym("import"))) {
            xar_let_ok((ir(xar_check_import_form(f, None, seen_imps, imps_rev)))(), xar_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        } else {
            xar_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)
        }
    }
}

/// Extract inline module names and ordered external import names from parsed top-level AST forms.
pub fn xar_scan_ast_mods_imports(forms: Val) -> XarResult {
    xar_scan_ast_mods_loop(forms, HashMap::new(), HashMap::new(), None)
}

/// Filter out inline-defined modules from an import list so only external file dependencies remain.
pub fn xar_filter_ext_imports_loop(imps: XarStrList, inlines: XarStrSet, acc: XarStrList) -> XarStrList {
    if imps.is_none() {
        reverse(acc)
    } else {
        let m = head(imps);
        if inlines.contains_key(m) {
            xar_filter_ext_imports_loop(tail(imps), inlines, acc)
        } else {
            xar_filter_ext_imports_loop(tail(imps), inlines, cons(m, acc))
        }
    }
}

/// Format a circular import chain from the active DFS stack for diagnostics.
pub fn xar_format_cycle_loop(active: XarStrList, target: String, acc: XarStrList) -> String {
    if active.is_none() {
        string_join(cons(target, acc), " -> ")
    } else {
        let m = head(active);
        if (m == target) {
            string_join(cons(m, acc), " -> ")
        } else {
            xar_format_cycle_loop(tail(active), target, cons(m, acc))
        }
    }
}

/// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
pub fn xar_push_visit_frames(imps: XarStrList, depth: i64, stack: Vec<Val>) -> Vec<Val> {
    if imps.is_none() {
        stack
    } else {
        xar_push_visit_frames(tail(imps), depth, cons(vec![sym("visit"), head(imps), depth], stack))
    }
}

/// Test whether the 6 bytes at index i spell 'module' case-insensitively.
// local
fn xar_module_at_p(s: String, i: i64, n: i64) -> bool {
    (
        (al_wrap((i + 6)) <= n) &&
        (
            (xar_ascii_tolower(al_at(s, i)) == 109) &&
            (
                (xar_ascii_tolower(al_at(s, al_wrap((i + 1)))) == 111) &&
                (
                    (xar_ascii_tolower(al_at(s, al_wrap((i + 2)))) == 100) &&
                    (
                        (xar_ascii_tolower(al_at(s, al_wrap((i + 3)))) == 117) &&
                        (
                            (xar_ascii_tolower(al_at(s, al_wrap((i + 4)))) == 108) &&
                            (xar_ascii_tolower(al_at(s, al_wrap((i + 5)))) == 101)
                        )
                    )
                )
            )
        )
    )
}

/// Advance past optional line-0 `#!` shebang matching `try-parse-lisp`.
// local
fn xar_raw_skip_shebang(s: String, n: i64) -> i64 {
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

/// Skip ASCII whitespace and `;`-to-newline comments natively.
// local
fn xar_raw_skip_ws(s: String, i: i64, n: i64) -> i64 {
    let p = bytes_skip_ws(s, i);
    if (p >= n) {
        n
    } else if (al_at(s, p) == 59) {
        let nl = bytes_find_byte(s, al_wrap((p + 1)), 10);
        if (nl < 0) {
            n
        } else {
            xar_raw_skip_ws(s, al_wrap((nl + 1)), n)
        }
    } else {
        p
    }
}

/// Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes.
// local
fn xar_raw_skip_lit_loop(s: String, n: i64, term: i64, q: i64, bs: i64) -> i64 {
    if ((bs < 0) || (bs > q)) {
        al_wrap((q + 1))
    } else if (al_wrap((bs + 1)) == q) {
        let next = al_wrap((bs + 2));
        if (next >= n) {
            -1
        } else {
            let nq = bytes_find_byte(s, next, term);
            if (nq < 0) {
                -1
            } else {
                xar_raw_skip_lit_loop(s, n, term, nq, bytes_find_byte(s, next, 92))
            }
        }
    } else {
        let next = al_wrap((bs + 2));
        if (next >= n) {
            -1
        } else {
            xar_raw_skip_lit_loop(s, n, term, q, bytes_find_byte(s, next, 92))
        }
    }
}

/// Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated.
// local
fn xar_raw_skip_lit(s: String, i: i64, n: i64, term: i64) -> i64 {
    if (i >= n) {
        -1
    } else {
        let q = bytes_find_byte(s, i, term);
        if (q < 0) {
            -1
        } else {
            xar_raw_skip_lit_loop(s, n, term, q, bytes_find_byte(s, i, 92))
        }
    }
}

/// Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters.
// local
fn xar_raw_skip_balanced(s: String, i: i64, n: i64, depth: i64, dq: bool) -> i64 {
    let p = (if ((i < n) && (al_at(s, i) > 32)) { i } else { bytes_skip_ws(s, i) });
    if (p >= n) {
        -1
    } else {
        let c = al_at(s, p);
        if (c == 41) {
            if al_truthy(&(dq)) {
                -1
            } else if (depth <= 1) {
                al_wrap((p + 1))
            } else {
                xar_raw_skip_balanced(s, al_wrap((p + 1)), n, al_wrap((depth - 1)), None)
            }
        } else if (c == 40) {
            xar_raw_skip_balanced(s, al_wrap((p + 1)), n, al_wrap((depth + 1)), None)
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((p + 1)), 10);
            if (nl < 0) {
                -1
            } else {
                xar_raw_skip_balanced(s, al_wrap((nl + 1)), n, depth, dq)
            }
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(s, al_wrap((p + 1))) == 40)) {
            xar_raw_skip_balanced(s, al_wrap((p + 2)), n, al_wrap((depth + 1)), None)
        } else if ((c == 34) || (c == 124)) {
            let end = xar_raw_skip_lit(s, al_wrap((p + 1)), n, c);
            if (end < 0) {
                -1
            } else {
                xar_raw_skip_balanced(s, end, n, depth, None)
            }
        } else if ((c == 39) || (c == 96)) {
            xar_raw_skip_balanced(s, al_wrap((p + 1)), n, depth, true)
        } else if (c == 44) {
            let step = (if ((al_wrap((p + 1)) < n) && (al_at(s, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
            xar_raw_skip_balanced(s, al_wrap((p + step)), n, depth, true)
        } else {
            let end = bytes_scan_atom(s, al_wrap((p + 1)));
            if (end >= n) {
                -1
            } else {
                let c1 = al_at(s, end);
                if (c1 == 32) {
                    xar_raw_skip_balanced(s, al_wrap((end + 1)), n, depth, None)
                } else if (c1 == 41) {
                    if (depth <= 1) {
                        al_wrap((end + 1))
                    } else {
                        xar_raw_skip_balanced(s, al_wrap((end + 1)), n, al_wrap((depth - 1)), None)
                    }
                } else {
                    xar_raw_skip_balanced(s, end, n, depth, None)
                }
            }
        }
    }
}

/// Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error.
// local
fn xar_raw_skip_datum(s: String, i: i64, n: i64) -> i64 {
    let p = xar_raw_skip_ws(s, i, n);
    if (p >= n) {
        -1
    } else {
        let c = al_at(s, p);
        if (c == 41) {
            -1
        } else if (c == 40) {
            xar_raw_skip_balanced(s, al_wrap((p + 1)), n, 1, None)
        } else if ((c == 35) && (al_wrap((p + 1)) < n) && (al_at(s, al_wrap((p + 1))) == 40)) {
            xar_raw_skip_balanced(s, al_wrap((p + 2)), n, 1, None)
        } else if ((c == 34) || (c == 124)) {
            xar_raw_skip_lit(s, al_wrap((p + 1)), n, c)
        } else if ((c == 39) || (c == 96)) {
            xar_raw_skip_datum(s, al_wrap((p + 1)), n)
        } else if (c == 44) {
            let step = (if ((al_wrap((p + 1)) < n) && (al_at(s, al_wrap((p + 1))) == 64)) { 2 } else { 1 });
            xar_raw_skip_datum(s, al_wrap((p + step)), n)
        } else {
            let end = bytes_scan_atom(s, p);
            if (end <= p) {
                al_wrap((p + 1))
            } else {
                end
            }
        }
    }
}

/// Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`.
// local
fn xar_check_raw_import(txt: String, start: i64, end: i64, cur_mod: Val, seen_imps: XarStrSet, imps_rev: XarStrList) -> Val {
    let r = try_parse_lisp((&txt[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
    if (!(al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")))) {
        (sym("fallback"), None, None)
    } else {
        let fs = al_vec_get_or(r, 1, None);
        if (pairp(fs) && tail(fs).is_none() && pairp(head(fs))) {
            let ir = xar_check_import_form(head(fs), cur_mod, seen_imps, imps_rev);
            if al_truthy(&(head(ir))) {
                (sym("ok"), head(tail(ir)), tail(tail(ir)))
            } else {
                (sym("err"), tail(ir), None)
            }
        } else {
            (sym("fallback"), None, None)
        }
    }
}

/// Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity.
// local
fn xar_parse_one_sym(s: String, start: i64, end: i64) -> Val {
    let r = try_parse_lisp((&s[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) {
        let fs = al_vec_get_or(r, 1, None);
        if (pairp(fs) && tail(fs).is_none() && symbolp(head(fs))) {
            head(fs)
        } else {
            None
        }
    } else {
        None
    }
}

/// Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
/// resume the child scan after it.
// local
fn xar_m_scan_mod_form(txt: String, p: i64, hend: i64, is_imp: bool, n: i64, cur_mod: Val, seen_imps: XarStrSet, imps_rev: XarStrList) -> Val {
    let end = xar_raw_skip_balanced(txt, hend, n, 1, None);
    if (end < 0) {
        (sym("fallback"), n, seen_imps, imps_rev)
    } else if al_truthy(&(is_imp)) {
        let (st, a, b) = xar_check_raw_import(txt, p, end, cur_mod, seen_imps, imps_rev);
        if al_eq(st, sym("ok")) {
            xar_fast_scan_mod_children(txt, end, n, cur_mod, a, b)
        } else {
            (st, a, b, None)
        }
    } else {
        xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)
    }
}

/// Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms.
// local
fn xar_fast_scan_mod_children(txt: String, i: i64, n: i64, cur_mod: Val, seen_imps: XarStrSet, imps_rev: XarStrList) -> Val {
    let p = xar_raw_skip_ws(txt, i, n);
    if (p >= n) {
        (sym("fallback"), n, seen_imps, imps_rev)
    } else {
        let c = al_at(txt, p);
        if (c == 41) {
            (sym("ok"), al_wrap((p + 1)), seen_imps, imps_rev)
        } else if (c == 40) {
            let hp = xar_raw_skip_ws(txt, al_wrap((p + 1)), n);
            if (hp >= n) {
                (sym("fallback"), n, seen_imps, imps_rev)
            } else {
                let hc = al_at(txt, hp);
                if (hc == 41) {
                    xar_fast_scan_mod_children(txt, al_wrap((hp + 1)), n, cur_mod, seen_imps, imps_rev)
                } else if (hc == 124) {
                    let hend = xar_raw_skip_lit(txt, al_wrap((hp + 1)), n, 124);
                    if (hend < 0) {
                        (sym("fallback"), n, seen_imps, imps_rev)
                    } else {
                        xar_m_scan_mod_form(txt, p, hend, al_eq(xar_parse_one_sym(txt, hp, hend), sym("import")), n, cur_mod, seen_imps, imps_rev)
                    }
                } else if ((hc == 40) ||
                    (hc == 34) ||
                    (hc == 39) ||
                    (hc == 96) ||
                    (hc == 44) ||
                    ((hc == 35) && (al_wrap((hp + 1)) < n) && (al_at(txt, al_wrap((hp + 1))) == 40))) {
                    let end = xar_raw_skip_balanced(txt, hp, n, 1, None);
                    if (end < 0) {
                        (sym("fallback"), n, seen_imps, imps_rev)
                    } else {
                        xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)
                    }
                } else {
                    let hend = bytes_scan_atom(txt, hp);
                    xar_m_scan_mod_form(txt, p, hend, (if (al_wrap((hend - hp)) == 6) { xar_import_at_p(txt, hp, n) } else { None }), n, cur_mod, seen_imps, imps_rev)
                }
            }
        } else {
            let end = xar_raw_skip_datum(txt, p, n);
            if (end < 0) {
                (sym("fallback"), n, seen_imps, imps_rev)
            } else if ((al_wrap((end - p)) == 1) && (c == 46)) {
                (sym("fallback"), n, seen_imps, imps_rev)
            } else {
                xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)
            }
        }
    }
}

/// Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
/// `module` body, or skip any other form, then resume the top-level scan after it.
// local
fn xar_m_scan_top_form(txt: String, p: i64, hend: i64, kind: Val, n: i64, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList) -> Val {
    if al_eq(kind, sym("import")) {
        let end = xar_raw_skip_balanced(txt, hend, n, 1, None);
        if (end < 0) {
            (sym("fallback"), None, None)
        } else {
            let (st, a, b) = xar_check_raw_import(txt, p, end, None, seen_imps, imps_rev);
            if al_eq(st, sym("ok")) {
                xar_fast_scan_top(txt, end, n, inlines, a, b)
            } else {
                (st, a, None)
            }
        }
    } else if al_eq(kind, sym("module")) {
        let np = xar_raw_skip_ws(txt, hend, n);
        if (np >= n) {
            (sym("fallback"), None, None)
        } else if (al_at(txt, np) == 41) {
            xar_fast_scan_top(txt, al_wrap((np + 1)), n, inlines, seen_imps, imps_rev)
        } else {
            let nend = xar_raw_skip_datum(txt, np, n);
            let nc = al_at(txt, np);
            if ((nend < 0) || ((al_wrap((nend - np)) == 1) && (nc == 46))) {
                (sym("fallback"), None, None)
            } else {
                let msym = if ((nc == 40) || (nc == 34) || (nc == 39) || (nc == 96) || (nc == 44)) {
                    None
                } else {
                    xar_parse_one_sym(txt, np, nend)
                };
                let mname = (if msym.is_none() { None } else { msym.to_string() });
                let in2 = (if mname.is_none() { inlines } else { map_put(inlines, mname, true) });
                let (st, mend, s2, ir2) = xar_fast_scan_mod_children(txt, nend, n, mname, seen_imps, imps_rev);
                if al_eq(st, sym("ok")) {
                    xar_fast_scan_top(txt, mend, n, in2, s2, ir2)
                } else {
                    (st, mend, None)
                }
            }
        }
    } else {
        let end = xar_raw_skip_balanced(txt, hend, n, 1, None);
        if (end < 0) {
            (sym("fallback"), None, None)
        } else {
            xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)
        }
    }
}

/// Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers.
// local
fn xar_fast_scan_top(txt: String, i: i64, n: i64, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList) -> Val {
    let p = xar_raw_skip_ws(txt, i, n);
    if (p >= n) {
        (sym("ok"), inlines, reverse(imps_rev))
    } else {
        let c = al_at(txt, p);
        if (c == 41) {
            (sym("fallback"), None, None)
        } else if (c == 40) {
            let hp = xar_raw_skip_ws(txt, al_wrap((p + 1)), n);
            if (hp >= n) {
                (sym("fallback"), None, None)
            } else {
                let hc = al_at(txt, hp);
                if (hc == 41) {
                    xar_fast_scan_top(txt, al_wrap((hp + 1)), n, inlines, seen_imps, imps_rev)
                } else if (hc == 124) {
                    let hend = xar_raw_skip_lit(txt, al_wrap((hp + 1)), n, 124);
                    if (hend < 0) {
                        (sym("fallback"), None, None)
                    } else {
                        xar_m_scan_top_form(txt, p, hend, xar_parse_one_sym(txt, hp, hend), n, inlines, seen_imps, imps_rev)
                    }
                } else if ((hc == 40) ||
                    (hc == 34) ||
                    (hc == 39) ||
                    (hc == 96) ||
                    (hc == 44) ||
                    ((hc == 35) && (al_wrap((hp + 1)) < n) && (al_at(txt, al_wrap((hp + 1))) == 40))) {
                    let end = xar_raw_skip_balanced(txt, hp, n, 1, None);
                    if (end < 0) {
                        (sym("fallback"), None, None)
                    } else {
                        xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)
                    }
                } else {
                    let hend = bytes_scan_atom(txt, hp);
                    let hlen = al_wrap((hend - hp));
                    let kind = (if ((hlen == 6) && al_truthy(&(xar_import_at_p(txt, hp, n)))) { sym("import") } else { (if ((hlen == 6) && al_truthy(&(xar_module_at_p(txt, hp, n)))) { sym("module") } else { None }) });
                    xar_m_scan_top_form(txt, p, hend, kind, n, inlines, seen_imps, imps_rev)
                }
            }
        } else {
            let end = xar_raw_skip_datum(txt, p, n);
            if ((end < 0) || ((al_wrap((end - p)) == 1) && (c == 46))) {
                (sym("fallback"), None, None)
            } else {
                xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)
            }
        }
    }
}

/// Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors.
pub fn xar_scan_file_imports(path: String, txt: String) -> XarResult {
    let n = txt.len();
    let start = xar_raw_skip_shebang(txt, n);
    let (st, a, b) = xar_fast_scan_top(txt, start, n, HashMap::new(), HashMap::new(), None);
    if al_eq(st, sym("ok")) {
        cons(true, vec![a, b])
    } else if al_eq(st, sym("err")) {
        cons(None, a)
    } else {
        xar_let_ok_with(e(cons(None, concat("parse error in ", path, ": ", e))), forms(xar_parse_lisp(txt))(), xar_scan_ast_mods_imports(forms))
    }
}

/// Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots.
// local
// !caps: (!fs-ro !try)
fn xar_resolve_dfs_prepped(stack: Vec<Val>, visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: i64, ordered_rev: Vec<XarVecRes>, entry_dir: String, lib_dir: Val, entry_r: XarTagResult, lib_r: XarTagResult) -> XarResult {
    if stack.is_none() {
        cons(true, reverse(ordered_rev))
    } else {
        let fr = head(stack);
        let rem = tail(stack);
        let tag = head(fr);
        let mname = nth(1, fr);
        if al_eq(tag, sym("finish")) {
            let mpath = nth(2, fr);
            let mtxt = nth(3, fr);
            xar_resolve_dfs_prepped(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, true), cnt, cons(vec![mname, mpath, mtxt], ordered_rev), entry_dir, lib_dir, entry_r, lib_r)
        } else {
            let depth = nth(2, fr);
            if visited.contains_key(mname) {
                xar_resolve_dfs_prepped(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir, entry_r, lib_r)
            } else if visiting.contains_key(mname) {
                cons(
                    None,
                    concat("Module error: circular import detected: ", xar_format_cycle_loop(active, mname, vec![mname]))
                )
            } else if (depth > 64) {
                cons(None, "Module error: import recursion depth exceeds limit (64)")
            } else if (cnt >= 256) {
                cons(None, "Module error: resolved module count exceeds limit (256)")
            } else {
                xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file_prepped(mname, entry_r, lib_r, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), {
                    let inlines = al_vec_get_or(info, 0, HashMap::new());
                    let imps = al_vec_get_or(info, 1, None);
                    if (!inlines.contains_key(mname)) {
                        cons(None, concat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
                    } else if al_truthy(&(xar_str_list_contains_p(imps, mname))) {
                        cons(None, concat("Module error: circular import detected: ", mname, " -> ", mname))
                    } else {
                        let ext_imps = xar_filter_ext_imports_loop(imps, inlines, None);
                        let st1 = cons(vec![sym("finish"), mname, mpath, mtxt], rem);
                        let st2 = xar_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1);
                        xar_resolve_dfs_prepped(st2, map_put(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir, entry_r, lib_r)
                    }
                }))
            }
        }
    }
}

/// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !try)
pub fn xar_resolve_dfs_loop(stack: Vec<Val>, visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: i64, ordered_rev: Vec<XarVecRes>, entry_dir: String, lib_dir: Val) -> XarResult {
    xar_resolve_dfs_prepped(stack, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir, xar_prep_mod_root(entry_dir), xar_prep_mod_root(lib_dir))
}

/// Read the script source and resolve all transitive imported modules into (t . #(src mods)).
// !caps: (!fs-ro !try)
pub fn xar_collect_script_deps(script_path: String, lib_dir: Val) -> XarResult {
    xar_let_ok(src(xar_try_read_file(script_path))(), if (!al_truthy(&(xar_may_have_import_p(src)))) {
        cons(true, vec![src, None])
    } else {
        xar_let_ok((info(xar_scan_file_imports(script_path, src)))(), {
            let inlines = al_vec_get_or(info, 0, HashMap::new());
            let imps = al_vec_get_or(info, 1, None);
            let ext_imps = xar_filter_ext_imports_loop(imps, inlines, None);
            if ext_imps.is_none() {
                cons(true, vec![src, None])
            } else {
                let entry_dir = xar_dirname(script_path);
                let init_st = xar_push_visit_frames(reverse(ext_imps), 1, None);
                xar_let_ok((mods(xar_resolve_dfs_loop(init_st, HashMap::new(), None, HashMap::new(), 0, None, entry_dir, lib_dir)))(), cons(true, vec![src, mods]))
            }
        })
    })
}

/// Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head.
// local
fn xar_def_kind(hd: Val) -> Val {
    if (al_eq(hd, sym("def")) || al_eq(hd, sym("defun"))) {
        sym("pub")
    } else if (al_eq(hd, sym("def-")) || al_eq(hd, sym("defun-local"))) {
        sym("priv")
    } else {
        None
    }
}

/// Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none.
// local
fn xar_def_name(f: Val) -> Val {
    if (!pairp(tail(f))) {
        None
    } else {
        let h = head(tail(f));
        if symbolp(h) {
            h.to_string()
        } else if (pairp(h) && symbolp(head(h))) {
            head(h).to_string()
        } else {
            None
        }
    }
}

/// Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init.
// local
fn xar_inert_head_p(hd: Val) -> bool {
    (
        (!xar_def_kind(hd).is_none()) ||
        (
            al_eq(hd, sym("defmacro")) ||
            (
                al_eq(hd, sym("struct")) ||
                (
                    al_eq(hd, sym("data")) ||
                    (
                        al_eq(hd, sym("type")) ||
                        (al_eq(hd, sym("export")) || (al_eq(hd, sym("export-c")) || al_eq(hd, sym("extern-c"))))
                    )
                )
            )
        )
    )
}

/// True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code.
// local
fn xar_inert_forms_p(forms: Val) -> bool {
    if (!pairp(forms)) {
        forms.is_none()
    } else {
        let f = head(forms);
        if pairp(f) {
            if al_truthy(&(al_or(xar_inert_head_p(head(f)), || al_eq(head(f), sym("import"))))) {
                xar_inert_forms_p(tail(forms))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element).
// local
fn xar_export_names_loop(xs: Val, acc: XarStrList) -> XarStrList {
    if (!pairp(xs)) {
        acc
    } else {
        let x = head(xs);
        xar_export_names_loop(tail(xs), cons((if (symbolp(x) || stringp(x)) { x.to_string() } else { "" }), acc))
    }
}

/// True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported.
// local
fn xar_mod_defines_cli_p(forms: Val) -> bool {
    if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && (!xar_def_kind(head(f)).is_none()) && (xar_def_name(f) == "xa-cli-main")) {
            true
        } else {
            xar_mod_defines_cli_p(tail(forms))
        }
    }
}

/// Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
/// marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
// local
fn xar_entry_scan_loop(forms: Val, cli_kind: Val, cli_in_mod: bool, main_def: bool, exps: XarStrList, active: bool) -> XarVecRes {
    if (!pairp(forms)) {
        vec![cli_kind, cli_in_mod, main_def, exps, active]
    } else {
        let f = head(forms);
        let rest = tail(forms);
        let hd = (if pairp(f) { head(f) } else { None });
        let kind = xar_def_kind(hd);
        let nm = (if kind.is_none() { None } else { xar_def_name(f) });
        if (!pairp(f)) {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, true)
        } else if ((!kind.is_none()) && (nm == "xa-cli-main")) {
            xar_entry_scan_loop(rest, (if al_eq(cli_kind, sym("pub")) { sym("pub") } else { kind }), cli_in_mod, main_def, exps, active)
        } else if ((!kind.is_none()) && (nm == "main")) {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, true, exps, active)
        } else if al_eq(hd, sym("export")) {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, xar_export_names_loop(tail(f), exps), active)
        } else if al_eq(hd, sym("export-c")) {
            let afn = if (pairp(tail(f)) && pairp(tail(tail(f))) && symbolp(head(tail(tail(f))))) {
                head(tail(tail(f))).to_string()
            } else {
                ""
            };
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, cons(afn, exps), active)
        } else if (al_truthy(&(xar_inert_head_p(hd))) || al_eq(hd, sym("import"))) {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, active)
        } else if al_eq(hd, sym("module")) {
            let body = (if pairp(tail(f)) { tail(tail(f)) } else { None });
            xar_entry_scan_loop(rest, cli_kind, (if al_truthy(&(cli_in_mod)) { cli_in_mod } else { xar_mod_defines_cli_p(body) }), main_def, exps, (if al_truthy(&(active)) { active } else { (!al_truthy(&(xar_inert_forms_p(body)))) }))
        } else {
            xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, true)
        }
    }
}

/// True when every transitively imported module source parses to declarations only (no init-time code).
// local
fn xar_mods_inert_p(mods: Vec<XarVecRes>) -> bool {
    if mods.is_none() {
        true
    } else {
        let r = try_parse_lisp(al_vec_get_or(head(mods), 2, ""));
        if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) {
            if al_truthy(&(xar_mods_forms_inert_p(al_vec_get_or(r, 1, None)))) {
                xar_mods_inert_p(tail(mods))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
// local
fn xar_mods_forms_inert_p(forms: Val) -> bool {
    if (!pairp(forms)) {
        forms.is_none()
    } else {
        let f = head(forms);
        if pairp(f) {
            if al_truthy(&(al_or(
                    xar_inert_head_p(head(f)),
                    || if al_eq(head(f), sym("import")) {
                        true
                    } else {
                        if al_eq(head(f), sym("module")) {
                            (if pairp(tail(f)) { xar_inert_forms_p(tail(tail(f))) } else { None })
                        } else {
                            None
                        }
                    }
                ))) {
                xar_mods_forms_inert_p(tail(forms))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
/// runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
/// Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
/// (mods-known nil means the imported modules were not resolved, so they may hold init code).
pub fn xar_entry_diagnostic(label: String, src: String, mods: Vec<XarVecRes>, mods_known: bool) -> Val {
    let r = try_parse_lisp(src);
    if (!(al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")))) {
        None
    } else {
        let sc = xar_entry_scan_loop(al_vec_get_or(r, 1, None), None, None, None, None, None);
        let cli_kind = al_vec_get_or(sc, 0, None);
        let exps = al_vec_get_or(sc, 3, None);
        let active = al_vec_get_or(sc, 4, None);
        let listed = xar_str_list_contains_p(exps, "xa-cli-main");
        let pfx = concat(label, ": ");
        let hint = " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)";
        if (al_eq(cli_kind, sym("pub")) && (exps.is_none() || al_truthy(&(listed)))) {
            None
        } else if al_eq(cli_kind, sym("pub")) {
            concat(pfx, "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and", " the script would exit 0 without running it; add xa-cli-main to the export list")
        } else if al_eq(cli_kind, sym("priv")) {
            concat(pfx, "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would", " exit 0 without running it; define it with def")
        } else if al_truthy(&(al_vec_get_or(sc, 1, None))) {
            concat(pfx, "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;", " define it at top level")
        } else if (al_truthy(&(al_vec_get_or(sc, 2, None))) && (!al_truthy(&(active)))) {
            concat(pfx, "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;", " rename main to xa-cli-main", hint, ", or run: alien --file ", label, " --run main")
        } else if ((!al_truthy(&(active))) && al_truthy(&(mods_known)) && al_truthy(&(xar_mods_inert_p(mods)))) {
            concat(pfx, "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0", " without running anything; define (def xa-cli-main () ...)", hint)
        } else {
            None
        }
    }
}

/// Append length-framed module name and source byte entries onto the SHA-256 preimage list.
pub fn xar_key_append_mods(mods: Vec<XarVecRes>, acc: XarStrList) -> XarStrList {
    if mods.is_none() {
        reverse(acc)
    } else {
        let m = head(mods);
        let mname = al_vec_get_or(m, 0, "");
        let mtxt = al_vec_get_or(m, 2, "");
        let entry = bytes_concat(vec!["mod:", mname.len().to_string(), ":", mname, ":", mtxt.len().to_string(), ":", mtxt, "\n"]);
        xar_key_append_mods(tail(mods), cons(entry, acc))
    }
}

/// Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`.
// local
fn xar_key_push_mods_rev(mods: Vec<XarVecRes>, acc: XarStrList) -> XarStrList {
    if mods.is_none() {
        acc
    } else {
        let m = head(mods);
        let mname = al_vec_get_or(m, 0, "");
        let mtxt = al_vec_get_or(m, 2, "");
        xar_key_push_mods_rev(tail(mods), cons(
            "\n",
            cons(
                mtxt,
                cons(
                    ":",
                    cons(
                        mtxt.len().to_string(),
                        cons(":", cons(mname, cons(":", cons(mname.len().to_string(), cons("mod:", acc)))))
                    )
                )
            )
        ))
    }
}

/// Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`.
// local
fn xar_build_key_body_blob(src: String, mods: Vec<XarVecRes>) -> String {
    let acc0 = vec!["\n", src, ":", src.len().to_string(), "script:"];
    bytes_concat(reverse(xar_key_push_mods_rev(mods, acc0)))
}

/// Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice.
// local
fn xar_build_key_body_sha(src: String, mods: Vec<XarVecRes>) -> String {
    xar_sha256_hex(xar_build_key_body_blob(src, mods))
}

/// Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`.
// local
fn xar_compute_hint_key_sha(opts: XarOpts, rp1: String, st1: Val, rp2: String, st2: Val, body_sha: String) -> String {
    let fast_fp = concat(rp1, ":", (nth(0, st1)).to_string(), ":", (nth(1, st1)).to_string(), ":", (nth(2, st1)).to_string(), "\n", rp2, ":", (nth(0, st2)).to_string(), ":", (nth(1, st2)).to_string(), ":", (nth(2, st2)).to_string());
    let tier = (if al_truthy(&(al_map_get_or(opts, "o2", None))) { "O2" } else { "O1" });
    let tc = (if al_truthy(&(al_map_get_or(opts, "no-typecheck", None))) { "no-tc" } else { (if al_truthy(&(al_map_get_or(opts, "strict-types", None))) { "strict" } else { "tc" }) });
    let caps = al_map_get_or(opts, "caps", None);
    let caps_k = (if caps.is_none() { "-" } else { concat("=", caps) });
    let cc_k = (if al_truthy(&(al_map_get_or(opts, "check-contracts", None))) { "1" } else { "0" });
    let fast_k = (if al_truthy(&(al_map_get_or(opts, "fast", None))) { "1" } else { "0" });
    let shake_k = (if al_truthy(&(al_map_get_or(opts, "shake", None))) { "1" } else { "0" });
    let parts = vec![
        "alien-run-hint-v2\n",
        "tier:",
        tier.len().to_string(),
        ":",
        tier,
        "\n",
        "tc:",
        tc.len().to_string(),
        ":",
        tc,
        "\n",
        "caps:",
        caps_k.len().to_string(),
        ":",
        caps_k,
        "\n",
        "contracts:",
        cc_k.len().to_string(),
        ":",
        cc_k,
        "\n",
        "fast:",
        fast_k.len().to_string(),
        ":",
        fast_k,
        "\n",
        "shake:",
        shake_k.len().to_string(),
        ":",
        shake_k,
        "\n",
        "tools:",
        fast_fp.len().to_string(),
        ":",
        fast_fp,
        "\n",
        "body:",
        body_sha,
        "\n"
    ];
    xar_sha256_hex(bytes_concat(parts))
}

/// Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
pub fn xar_compute_hint_key(opts: XarOpts, rp1: String, st1: Val, rp2: String, st2: Val, src: String, mods: Vec<XarVecRes>) -> String {
    xar_compute_hint_key_sha(opts, rp1, st1, rp2, st2, xar_build_key_body_sha(src, mods))
}

/// Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits).
// local
fn xar_compute_cache_key_sha(opts: XarOpts, tool_fp: String, body_sha: String) -> String {
    let tier = (if al_truthy(&(al_map_get_or(opts, "o2", None))) { "O2" } else { "O1" });
    let tc = (if al_truthy(&(al_map_get_or(opts, "no-typecheck", None))) { "no-tc" } else { (if al_truthy(&(al_map_get_or(opts, "strict-types", None))) { "strict" } else { "tc" }) });
    let caps = al_map_get_or(opts, "caps", None);
    let caps_k = (if caps.is_none() { "-" } else { concat("=", caps) });
    let cc_k = (if al_truthy(&(al_map_get_or(opts, "check-contracts", None))) { "1" } else { "0" });
    let fast_k = (if al_truthy(&(al_map_get_or(opts, "fast", None))) { "1" } else { "0" });
    let shake_k = (if al_truthy(&(al_map_get_or(opts, "shake", None))) { "1" } else { "0" });
    let parts = vec![
        "alien-run-v4\n",
        "tier:",
        tier.len().to_string(),
        ":",
        tier,
        "\n",
        "tc:",
        tc.len().to_string(),
        ":",
        tc,
        "\n",
        "caps:",
        caps_k.len().to_string(),
        ":",
        caps_k,
        "\n",
        "contracts:",
        cc_k.len().to_string(),
        ":",
        cc_k,
        "\n",
        "fast:",
        fast_k.len().to_string(),
        ":",
        fast_k,
        "\n",
        "shake:",
        shake_k.len().to_string(),
        ":",
        shake_k,
        "\n",
        "tools:",
        tool_fp.len().to_string(),
        ":",
        tool_fp,
        "\n",
        "body:",
        body_sha,
        "\n"
    ];
    xar_sha256_hex(bytes_concat(parts))
}

/// Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
pub fn xar_compute_cache_key(opts: XarOpts, tool_fp: String, src: String, mods: Vec<XarVecRes>) -> String {
    xar_compute_cache_key_sha(opts, tool_fp, xar_build_key_body_sha(src, mods))
}

